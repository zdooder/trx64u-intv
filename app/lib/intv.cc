// The Intellivision descriptor. The system image is one 36 KiB stream at index 0
// (exec, grom, voice, ecs). intv.rom is that image. Without it, exec.bin and grom.bin
// are required and the optional voice and ECS files fill their own ranges; a missing
// optional range is 0xFF, because the loader leaves the cartridge path only after
// every range has been written. A cartridge is index 1, up to 64 KiB, and the machine
// stays held until Run.
#include "hk_defaults.h"
#include "ctx.h"
#include "memops.h"
#include "boot.h"
#include "engines.h"
#include "intv_regs.h"
#include "intv_zip.h"
#include "cores.h"
#include "ops_glue.h"
#include "hotkeys.h"
#include "pad_api.h"
#include "pad.h"
#include "libtab.h"
#include <stdio.h>
#include <string.h>
#include <strings.h>

struct IntvState {
    bool whole;          // intv.rom was streamed; the separate files are not written
    bool sys_done;       // index 0 has been closed
    bool open;           // download is still set from a partial system image
    bool region[4];
    char name[56];
    char path[FS_PATH_MAX];       // the mount spec: a file, or "<zip>|<member>" once a cartridge was chosen from a zip of several
    char pending[FS_PATH_MAX];    // a zip whose member list is up; kept off the spec until one member is loaded
    IntvMember mem[INTV_MEMBERS];
    int nmem;
    char list[INTV_MEMBERS * 64];
};

static IntvState *intv_state(CoreCtx *c)
{
    if (!c->state) {
        c->state = new IntvState();
        memset(c->state, 0, sizeof(IntvState));
    }
    return (IntvState *)c->state;
}

static const struct {
    uint32_t off, n;
} k_region[4] = {
    { INTV_OFF_EXEC, INTV_EXEC_BYTES },
    { INTV_OFF_GROM, INTV_GROM_BYTES },
    { INTV_OFF_VOICE, INTV_VOICE_BYTES },
    { INTV_OFF_ECS, INTV_ECS_BYTES },
};

static void hold_machine(CoreCtx *c)
{
    c->io->wr(INTV_CTRL, INTV_CTRL_HOLD);
    c->io->mode_reset(true);
}

static int intv_init(CoreCtx *c, char *, int)
{
    hold_machine(c);
    IntvState *st = intv_state(c);
    st->whole = false;
    st->sys_done = false;
    st->open = false;
    memset(st->region, 0, sizeof(st->region));
    return 0;
}

static int intv_release(CoreCtx *c, char *, int)
{
    c->io->wr(INTV_CTRL, 0);
    c->io->mode_reset(false);
    return 0;
}

static bool ext_is(const char *path, const char *ext)
{
    const char *base = strrchr(path, '/');
    base = base ? base + 1 : path;
    const char *dot = strrchr(base, '.');
    return dot && !strcasecmp(dot, ext);
}

static const char *base_name(const char *path)
{
    const char *s = strrchr(path, '/');
    return s ? s + 1 : path;
}

static int stream_addr(CoreCtx *c, int index, uint32_t addr)
{
    c->io->wr(INTV_STR_ADDR, (uint8_t)addr);
    c->io->wr(INTV_STR_ADDR + 1, (uint8_t)(addr >> 8));
    c->io->wr(INTV_STR_ADDR + 2, (uint8_t)(addr >> 16));
    c->io->wr(INTV_STR_INDEX, (uint8_t)index);
    c->io->wr(INTV_STR_CTRL, INTV_STR_DOWN);
    return 0;
}

static int stream_bytes(CoreCtx *c, const uint8_t *p, uint32_t n, char *msg, int msglen)
{
    for (uint32_t i = 0; i < n; i++) {
        int spins = 0;
        while (c->io->rd(INTV_STR_STAT) & INTV_STR_FULL) {
            if (++spins > 1000000) {
                snprintf(msg, msglen, "the byte stream stalled");
                return 1;
            }
        }
        c->io->wr(INTV_STR_DATA, p ? p[i] : 0xFF);
    }
    return 0;
}

static int stream_end(CoreCtx *c, char *msg, int msglen)
{
    int spins = 0;
    while (c->io->rd(INTV_STR_STAT) & INTV_STR_QUEUED) {
        if (++spins > 1000000) {
            snprintf(msg, msglen, "the byte stream did not drain");
            return 1;
        }
    }
    c->io->wr(INTV_STR_CTRL, 0);
    intv_state(c)->open = false;
    return 0;
}

// A missing optional range is still written, or the loader never accepts a cartridge.
static int sys_finish(CoreCtx *c, char *msg, int msglen)
{
    IntvState *st = intv_state(c);
    if (st->sys_done) {
        return 0;
    }
    for (int i = 0; i < 4; i++) {
        if (st->region[i]) {
            continue;
        }
        if (!st->open) {
            stream_addr(c, 0, k_region[i].off);
            st->open = true;
        } else {
            c->io->wr(INTV_STR_ADDR, (uint8_t)k_region[i].off);
            c->io->wr(INTV_STR_ADDR + 1, (uint8_t)(k_region[i].off >> 8));
            c->io->wr(INTV_STR_ADDR + 2, (uint8_t)(k_region[i].off >> 16));
        }
        if (stream_bytes(c, 0, k_region[i].n, msg, msglen)) {
            return 1;
        }
        st->region[i] = true;
    }
    if (stream_end(c, msg, msglen)) {
        return 1;
    }
    c->io->delay_ms(20);          // let the loader see download fall before the cartridge
    st->sys_done = true;
    return 0;
}

static int put_range(CoreCtx *c, int region, const uint8_t *p, uint32_t n, uint32_t want, const char *role, char *msg, int msglen)
{
    if (n != want) {
        snprintf(msg, msglen, "%s: %u bytes, the machine takes %u", role, (unsigned)n, (unsigned)want);
        return 1;
    }
    IntvState *st = intv_state(c);
    if (st->whole || st->sys_done) {
        return 0;
    }
    if (!st->open) {
        stream_addr(c, 0, k_region[region].off);
        st->open = true;
    } else {
        c->io->wr(INTV_STR_ADDR, (uint8_t)k_region[region].off);
        c->io->wr(INTV_STR_ADDR + 1, (uint8_t)(k_region[region].off >> 8));
        c->io->wr(INTV_STR_ADDR + 2, (uint8_t)(k_region[region].off >> 16));
    }
    if (stream_bytes(c, p, n, msg, msglen)) {
        return 1;
    }
    st->region[region] = true;
    return 0;
}

static int op_put_system(CoreCtx *c, const OpArgs &a, OpOut &o)
{
    if (a.len(0) != INTV_SYS_BYTES) {
        snprintf(o.msg, o.msglen, "intv.rom: %u bytes, the machine takes %u", (unsigned)a.len(0), INTV_SYS_BYTES);
        return OPE_FAILED;
    }
    IntvState *st = intv_state(c);
    st->whole = false;
    st->sys_done = false;
    st->open = false;
    memset(st->region, 0, sizeof(st->region));
    stream_addr(c, 0, 0);
    st->open = true;
    if (stream_bytes(c, a.p(0), INTV_SYS_BYTES, o.msg, o.msglen) || stream_end(c, o.msg, o.msglen)) {
        return OPE_FAILED;
    }
    st->whole = true;
    st->sys_done = true;
    for (int i = 0; i < 4; i++) st->region[i] = true;
    printf("[intv] intv.rom: %u bytes\n", INTV_SYS_BYTES);
    return OPE_OK;
}

static int op_put_exec(CoreCtx *c, const OpArgs &a, OpOut &o)
{
    return put_range(c, 0, a.p(0), a.len(0), INTV_EXEC_BYTES, "exec.bin", o.msg, o.msglen) ? OPE_FAILED : OPE_OK;
}
static int op_put_grom(CoreCtx *c, const OpArgs &a, OpOut &o)
{
    return put_range(c, 1, a.p(0), a.len(0), INTV_GROM_BYTES, "grom.bin", o.msg, o.msglen) ? OPE_FAILED : OPE_OK;
}
static int op_put_voice(CoreCtx *c, const OpArgs &a, OpOut &o)
{
    return put_range(c, 2, a.p(0), a.len(0), INTV_VOICE_BYTES, "sp0256-012.bin", o.msg, o.msglen) ? OPE_FAILED : OPE_OK;
}
static int op_put_ecs(CoreCtx *c, const OpArgs &a, OpOut &o)
{
    return put_range(c, 3, a.p(0), a.len(0), INTV_ECS_BYTES, "ecs.bin", o.msg, o.msglen) ? OPE_FAILED : OPE_OK;
}
static const ArgSpec rom_arg[] = { ARG_BLOB("data") };

static const RomSpec roms[] = {
    { "System", { "intv.rom", 0 }, { INTV_SYS_BYTES, 0 }, false, 0, "intv.put_system", 1, false, 0, 0 },
    { "EXEC", { "exec.bin", 0 }, { INTV_EXEC_BYTES, 0 }, false, 0, "intv.put_exec", 2, false, 0, 0 },
    { "GROM", { "grom.bin", 0 }, { INTV_GROM_BYTES, 0 }, false, 0, "intv.put_grom", 2, false, 0, 0 },
    { "Intellivoice", { "sp0256-012.bin", 0 }, { INTV_VOICE_BYTES, 0 }, false, 0, "intv.put_voice", 0, false, 0, 0 },
    { "ECS", { "ecs.bin", 0 }, { INTV_ECS_BYTES, 0 }, false, 0, "intv.put_ecs", 0, false, 0, 0 },
};

static int load_cart(CoreCtx *c, const uint8_t *image, uint32_t n, const char *shown, const char *path, char *msg, int msglen)
{
    if (n == 0 || n > INTV_CART_MAX) {
        snprintf(msg, msglen, "the image is empty or larger than 64 KiB");
        return 1;
    }
    IntvState *st = intv_state(c);
    if (sys_finish(c, msg, msglen)) {
        return 1;
    }
    hold_machine(c);
    c->program_loaded = false;
    st->path[0] = 0;
    st->pending[0] = 0;
    st->nmem = 0;
    stream_addr(c, 1, 0);
    st->open = true;
    if (stream_bytes(c, image, n, msg, msglen) || stream_end(c, msg, msglen)) {
        return 1;
    }
    fs_short_name(st->name, sizeof(st->name), shown);
    snprintf(st->path, sizeof(st->path), "%s", path);
    c->program_loaded = true;
    mount_notify(c, 0);
    printf("[intv] %s: %u bytes\n", st->name, (unsigned)n);
    return boot_finish(c, msg, msglen);
}

static int load_member(CoreCtx *c, CoreFile *f, const IntvMember *m, const char *path, char *msg, int msglen)
{
    uint8_t *image = new uint8_t[m->raw ? m->raw : 1];
    uint32_t got = 0;
    int rc = intv_zip_load(f, m, image, &got, msg, msglen);
    if (!rc) rc = load_cart(c, image, got, m->name, path, msg, msglen);
    delete[] image;
    return rc;
}

static void split_spec(const char *spec, char *path, int pathlen, const char **member)
{
    *member = 0;
    const char *bar = strchr(spec, '|');
    if (bar && (int)(bar - spec) < pathlen) {
        int n = (int)(bar - spec);
        memcpy(path, spec, (size_t)n);
        path[n] = 0;
        if (ext_is(path, ".zip")) {
            if (bar[1]) *member = bar + 1;
            return;
        }
    }
    snprintf(path, pathlen, "%s", spec);
}

static int remember(char *dst, int n, const char *zip, const char *member, char *msg, int msglen)
{
    int w = member && member[0] ? snprintf(dst, (size_t)n, "%s|%s", zip, member) : snprintf(dst, (size_t)n, "%s", zip);
    if (w < 0 || w >= n) {
        snprintf(msg, msglen, "the path of the chosen cartridge does not fit");
        return 1;
    }
    return 0;
}

static int find_member(const IntvState *st, int n, const char *name)
{
    for (int i = 0; i < n; i++) {
        if (!strcmp(st->mem[i].name, name)) return i;
    }
    return -1;
}

static int intv_run(CoreCtx *c, const char *spec, char *msg, int msglen)
{
    IntvState *st = intv_state(c);
    char path[FS_PATH_MAX];
    const char *member = 0;
    split_spec(spec, path, (int)sizeof(path), &member);
    MediaLoading loading(c);
    CoreFile *f = c->fs->open(path, false);
    if (!f) {
        snprintf(msg, msglen, "cannot open %s", path);
        return 1;
    }
    if (ext_is(path, ".zip")) {
        int n = 0;
        int rc = intv_zip_list(f, st->mem, &n, msg, msglen);
        if (rc) { c->fs->close(f); return 1; }
        if (n == 0) {
            c->fs->close(f);
            snprintf(msg, msglen, "the zip has no .int, .bin or .rom image");
            return 1;
        }
        if (member) {
            int idx = find_member(st, n, member);
            if (idx < 0) {
                c->fs->close(f);
                snprintf(msg, msglen, "the zip has no cartridge \"%s\"", member);
                return 1;
            }
            char stored[FS_PATH_MAX];
            IntvMember chosen = st->mem[idx];
            if (remember(stored, (int)sizeof(stored), path, chosen.name, msg, msglen)) {
                c->fs->close(f);
                return 1;
            }
            rc = load_member(c, f, &chosen, stored, msg, msglen);
            c->fs->close(f);
            return rc;
        }
        if (n == 1) {
            char stored[FS_PATH_MAX];
            if (remember(stored, (int)sizeof(stored), path, 0, msg, msglen)) {
                c->fs->close(f);
                return 1;
            }
            rc = load_member(c, f, &st->mem[0], stored, msg, msglen);
            c->fs->close(f);
            return rc;
        }
        c->fs->close(f);
        if (c->media_restoring) {
            snprintf(msg, msglen, "the zip holds several cartridges and none was chosen");
            return 1;
        }
        st->nmem = n;
        snprintf(st->pending, sizeof(st->pending), "%s", path);
        ops_ask_list(c, "intv.pick", 1, "Cartridge", "intv.zip.members");
        return 0;
    }
    if (!ext_is(path, ".int") && !ext_is(path, ".bin") && !ext_is(path, ".rom")) {
        c->fs->close(f);
        snprintf(msg, msglen, "a cartridge is .int, .bin or .rom");
        return 1;
    }
    uint64_t sz = f->size();
    if (sz == 0 || sz > INTV_CART_MAX) {
        c->fs->close(f);
        snprintf(msg, msglen, "the image is empty or larger than 64 KiB");
        return 1;
    }
    uint32_t n = (uint32_t)sz;
    uint8_t *image = new uint8_t[n];
    bool ok = f->read(0, image, n);
    c->fs->close(f);
    int rc = 1;
    if (!ok) snprintf(msg, msglen, "cannot read %s", path);
    else rc = load_cart(c, image, n, base_name(path), path, msg, msglen);
    delete[] image;
    return rc;
}

static int intv_pick(CoreCtx *c, const char *answer, char *msg, int msglen)
{
    IntvState *st = intv_state(c);
    char *end = 0;
    long idx = answer ? strtol(answer, &end, 10) : -1;
    if (!answer || end == answer || *end || idx < 0 || idx >= st->nmem || !st->pending[0]) {
        snprintf(msg, msglen, "that is not one of the cartridges in the zip");
        return 1;
    }
    MediaLoading loading(c);
    CoreFile *f = c->fs->open(st->pending, false);
    if (!f) {
        snprintf(msg, msglen, "cannot open %s", st->pending);
        return 1;
    }
    IntvMember chosen = st->mem[idx];
    char stored[FS_PATH_MAX];
    if (remember(stored, (int)sizeof(stored), st->pending, chosen.name, msg, msglen)) {
        c->fs->close(f);
        return 1;
    }
    int rc = load_member(c, f, &chosen, stored, msg, msglen);
    c->fs->close(f);
    return rc;
}

static int op_run(CoreCtx *c, const OpArgs &a, OpOut &o)
{
    return intv_run(c, a.s(0), o.msg, o.msglen) ? OPE_FAILED : OPE_OK;
}
static const ArgSpec run_args[] = { ARG_PATH("path") };
static int op_pick(CoreCtx *c, const OpArgs &a, OpOut &o) { return intv_pick(c, a.s(1), o.msg, o.msglen) ? OPE_FAILED : OPE_OK; }
static const ArgSpec pick_args[] = { ARG_INT("phase", 0, 9), ARG_STRING("answer", 8) };

static const char *const ecs_names[] = { "Off", "On" };
static const uint8_t ecs_bytes[] = { 0, 1 };
static const RegBind b_ecs = { INTV_ECS, 0, 0x01, ecs_bytes };
static const char *const voice_names[] = { "On", "Off" };
static const uint8_t voice_bytes[] = { 1, 0 };
static const RegBind b_voice = { INTV_VOICE, 0, 0x01, voice_bytes };
static const char *const map_names[] = { "Auto", "0", "1", "2", "3", "4", "5", "6", "7", "8", "9" };
static const RegBind b_map = { INTV_MAP, 0, 0x0F, 0 };
static const char *const fmt_names[] = { "Auto", "Raw", "Intellicart" };
static const RegBind b_fmt = { INTV_FORMAT, 0, 0x03, 0 };
static const char *const joy_names[] = { "Normal", "Swapped" };
static const RegBind b_joy = { INTV_SWAP, 0, 0x01, 0 };
static const char *const stick_names[] = { "USB Controller(s)", "Keyboard", "None" };
static const char *const padmap_names[] = { "Default", "Custom" };
static const Setting settings[] = {
    { "ECS", ecs_names, 2, 0, WHEN_LIVE, 0, &b_ecs },
    { "Voice", voice_names, 2, 0, WHEN_LIVE, 0, &b_voice },
    { "Map", map_names, 11, 0, WHEN_LIVE, 0, &b_map },
    { "Format", fmt_names, 3, 0, WHEN_LIVE, 0, &b_fmt },
    { "Joystick ports", joy_names, 2, 0, WHEN_LIVE, 0, &b_joy, 0, "input" },
    { "Software Joystick", stick_names, 3, 1, WHEN_LIVE, "intv.stick", 0, 0, "input" },
    { "Pad map", padmap_names, 2, 0, WHEN_LIVE, "pad.set_map", 0, 0, "input" },
};

static const Task tasks[] = {
    { "Reset", "machine.cold_reset", 0, 0, true },
    { "Map buttons, pad 1", "menu.pad_map_1", 0, 0, false, 0, 0, false, 0, "input" },
    { "Map buttons, pad 2", "menu.pad_map_2", 0, 0, false, 0, 0, false, 0, "input" },
};

static const OpBind run_bind[] = { B_FILE("path") };
static const FileAction actions[] = { { "Run", "intv.run", run_bind, 1, true } };
static const FileType filetypes[] = { { ".int", actions, 1 }, { ".bin", actions, 1 }, { ".rom", actions, 1 }, { ".zip", actions, 1 } };

static const char *cart_name(CoreCtx *c)
{
    IntvState *st = intv_state(c);
    return c->program_loaded ? st->name : 0;
}
static const MediaSlot media[] = { { "Cartridge", "intv.cartridge.image", 0, 0, 0, 0, ".int,.bin,.rom,.zip", "Run", 0, 0 } };

static const char *const slot_names[] = { "Cartridge" };
static const char *slot_spec(CoreCtx *c, int)
{
    IntvState *st = intv_state(c);
    return c->program_loaded && st->path[0] ? st->path : 0;
}
static int slot_mount(CoreCtx *c, int, const char *spec, char *msg, int msglen)
{
    return intv_run(c, spec, msg, msglen);
}
static int slot_eject(CoreCtx *c, int, char *, int)
{
    hold_machine(c);
    c->program_loaded = false;
    IntvState *st = intv_state(c);
    st->path[0] = 0;
    st->name[0] = 0;
    st->pending[0] = 0;
    st->nmem = 0;
    mount_notify(c, 0);
    return 0;
}
static const MountSlots mount_slots = { 1, slot_names, slot_spec, slot_mount, slot_eject };

static const char *zip_members(CoreCtx *c)
{
    IntvState *st = intv_state(c);
    char *w = st->list;
    int room = (int)sizeof(st->list);
    w[0] = 0;
    for (int i = 0; i < st->nmem && room > 1; i++) {
        int n = snprintf(w, room, "%d\t%s\n", i, st->mem[i].name);
        if (n < 0 || n >= room) break;
        w += n;
        room -= n;
    }
    return st->list;
}

static const int STICK_USB = 0, STICK_KEYS = 1;

static bool usb_present()
{
    uint32_t buttons = 0;
    uint8_t dpad = 0;
    return pad_state(0, &buttons, &dpad) || pad_state(1, &buttons, &dpad);
}

static int stick_mode(CoreCtx *c)
{
    if (!c->settings) {
        return STICK_KEYS;
    }
    int i = c->settings->find("Software Joystick");
    if (i < 0) {
        return STICK_KEYS;
    }
    if (c->settings->layer(i) == Settings::L_DEFAULT) {
        int want = usb_present() ? STICK_USB : STICK_KEYS;
        if (c->settings->value(i) != want) {
            c->settings->override_value(i, want);
        }
    }
    int v = c->settings->value(i);
    return v < 0 || v > 2 ? STICK_KEYS : v;
}

static int op_stick(CoreCtx *c, const OpArgs &, OpOut &)
{
    stick_mode(c);
    return OPE_OK;
}
static const ArgSpec stick_arg[] = { ARG_INT("value", 0, 2) };

// WASD, the disc and the keypad are in the gateware. This poll only paces a USB pad.
static int op_picture(CoreCtx *c, const OpArgs &, OpOut &)
{
    if (!c->io) {
        return OPE_OK;
    }
    static int mode_was = -1;
    int mode = stick_mode(c);
    if (mode != mode_was) {
        c->io->joy_lines(0, 0);
        c->io->joy_lines(1, 0);
        mode_was = mode;
    }
    if (mode == STICK_USB) {
        if (const PadApi *p = (const PadApi *)libtab_export("pad", 1)) {
            if (p->size >= sizeof(PadApi) && p->pace) {
                p->pace(c);
            }
        }
    }
    return OPE_OK;
}

static const MemMap intv_mem = { 0, 0, false, "The Intellivision memory is written through the stream while the machine is held, not read back" };

static void intv_register(OpRegistry &r)
{
    r.contributor("intv");
    MEM_OPS(r, intv_mem, 0xFFFF);
    r.add_op("intv.put_system", rom_arg, 1, op_put_system);
    r.add_op("intv.put_exec", rom_arg, 1, op_put_exec);
    r.add_op("intv.put_grom", rom_arg, 1, op_put_grom);
    r.add_op("intv.put_voice", rom_arg, 1, op_put_voice);
    r.add_op("intv.put_ecs", rom_arg, 1, op_put_ecs);
    r.add_op("intv.run", run_args, 1, op_run);
    r.add_op("intv.pick", pick_args, 2, op_pick);
    r.add_op("intv.picture", 0, 0, op_picture);
    r.add_op("intv.stick", stick_arg, 1, op_stick);
    r.add_state("intv.cartridge.image", cart_name);
    r.add_state("intv.zip.members", zip_members);
}

static const char *const caps[] = { "cartridge", "pad" };
static const char *const pad_names[5] = { "Up", "Down", "Left", "Right", "Fire" };
static const uint8_t pad_def[5] = { PAD_SRC_UP, PAD_SRC_DOWN, PAD_SRC_LEFT, PAD_SRC_RIGHT, PAD_ROLE_BOTTOM };
static const PadSpec pad_spec = { { 0, 1 }, 5, pad_names, pad_def, 0, 0, PAD_OUT_JOY };

static const ReportReg report_regs[] = {
    { "CTRL", INTV_CTRL, 1 },
    { "STATUS", INTV_STATUS, 1 },
    { "ECS", INTV_ECS, 1 },
    { "VOICE", INTV_VOICE, 1 },
    { "MAP", INTV_MAP, 1 },
    { "FORMAT", INTV_FORMAT, 1 },
};

extern const CoreDesc intv_desc;
const CoreDesc intv_desc = {
    { 'I', 'N', 'T', 'V' },
    "Intellivision",
    "Intellivision",
    "INTV",
    "intv",
    "Intellivision Settings",
    2,
    roms, 5,
    settings, 7,
    tasks, 3,
    filetypes, 4,
    media, 1,
    { 192, 240, 3, 672, 180, INTV_FB_ADDR, INTV_FB_STRIDE_BYTES, 4, INTV_FB_LATEST, INTV_FRAME_SEQ, INTV_FB_BASE, INTV_FB_STRIDE, 0, 0, 0, 15, 11 },
    { INTV_STATUS, INTV_ST_HELD, 200 },
    intv_init, intv_release, 0, 20,
    "intv.picture", 20, false,
    "Choose a cartridge (.int, .bin, .rom or .zip) in Library (F3)", ".int",
    intv_register,
    caps, 2,
    false, false, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0,
    0, 0,
    0,
    report_regs, 6,
    0, false, &pad_spec, 0, false,
    0, 0,
    &mount_slots,
    &hk_console,
};
