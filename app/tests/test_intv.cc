// System image and cartridge stream. intv.rom is one index-0 image. Without it, exec.bin
// and grom.bin are written and the missing voice and ECS ranges are 0xFF. A later intv.rom
// is not the case under test: a put of intv.rom makes the separate-file operations do nothing.
#include "check.h"
#include "fakes.h"
#include "boot.h"
#include "cores.h"
#include "intv_regs.h"
extern const CoreDesc intv_desc;
#include "ops_glue.h"
#include "desc_check.h"
#include <cstdio>
#include <cstring>
#include <vector>

static int run_file(CoreCtx *c, const char *path, char *msg, int n)
{
    const FileAction &a = intv_desc.filetypes[0].actions[0];
    OpResult r;
    int rc = ops_run_bound(c, a.op, a.bind, a.nbind, path, &r);
    snprintf(msg, n, "%s", r.msg);
    return rc;
}

static std::vector<uint8_t> read_file(const char *path)
{
    FILE *f = fopen(path, "rb");
    std::vector<uint8_t> v;
    if (!f) return v;
    int ch;
    while ((ch = fgetc(f)) != EOF) v.push_back((uint8_t)ch);
    fclose(f);
    return v;
}

static const char *mounted(CoreCtx *c)
{
    const char *s = intv_desc.mount_slots->spec(c, 0);
    return s ? s : "";
}

static bool cart_tail(const FakeIo &io, const std::vector<uint8_t> &image)
{
    std::vector<uint8_t> tail;
    for (const auto &w : io.log) {
        if (w.reg == INTV_STR_DATA) tail.push_back(w.v);
    }
    return tail.size() >= image.size() && !memcmp(tail.data() + tail.size() - image.size(), image.data(), image.size());
}

static int data_writes(const FakeIo &io)
{
    int n = 0;
    for (const auto &w : io.log) {
        if (w.reg == INTV_STR_DATA) n++;
    }
    return n;
}

static int put_blob(CoreCtx *c, const char *op, const std::vector<uint8_t> &b, char *msg, int n)
{
    OpIn in = in_blob("data", b.data(), (uint32_t)b.size());
    OpResult r;
    int rc = ops_call(c, op, &in, 1, &r);
    snprintf(msg, n, "%s", r.msg);
    return rc;
}

int main()
{
    const char *why = desc_check(&intv_desc);
    if (why) printf("desc_check: %s\n", why);
    CHECK(!why);
    CHECK(!memcmp(intv_desc.id, "INTV", 4));
    CHECK_EQ(intv_desc.video.w, 192u);
    CHECK_EQ(intv_desc.video.h, 240u);
    CHECK_EQ(intv_desc.video.aspect_x, 15);
    CHECK_EQ(intv_desc.video.aspect_y, 11);
    CHECK_EQ(intv_desc.nroms, 5);
    CHECK_EQ(intv_desc.freeze.mask, INTV_ST_HELD);

    FakeIo io;
    FakeFs fs;
    CoreCtx c;
    memset(&c, 0, sizeof(c));
    c.desc = &intv_desc;
    c.io = &io;
    c.fs = &fs;
    char msg[300];

    std::vector<uint8_t> whole(INTV_SYS_BYTES, 0x11);
    CHECK_EQ(put_blob(&c, "intv.put_system", whole, msg, sizeof(msg)), 0);
    CHECK_EQ(data_writes(io), (int)INTV_SYS_BYTES);
    CHECK_EQ(io.regs[INTV_STR_CTRL], 0);
    std::vector<uint8_t> exec(INTV_EXEC_BYTES, 0x22);
    size_t n = io.log.size();
    CHECK_EQ(put_blob(&c, "intv.put_exec", exec, msg, sizeof(msg)), 0);
    CHECK_EQ(io.log.size(), n);

    FakeIo io2;
    FakeFs fs2;
    CoreCtx c2;
    memset(&c2, 0, sizeof(c2));
    c2.desc = &intv_desc;
    c2.io = &io2;
    c2.fs = &fs2;
    Settings st(intv_desc.settings, intv_desc.nsettings, intv_desc.store, &fs2, "/sd/intv.cfg", 0);
    st.load();
    c2.settings = &st;
    intv_desc.init(&c2, msg, sizeof(msg));
    CHECK_EQ(put_blob(&c2, "intv.put_exec", exec, msg, sizeof(msg)), 0);
    std::vector<uint8_t> grom(INTV_GROM_BYTES, 0x33);
    CHECK_EQ(put_blob(&c2, "intv.put_grom", grom, msg, sizeof(msg)), 0);
    CHECK_EQ(data_writes(io2), (int)(INTV_EXEC_BYTES + INTV_GROM_BYTES));
    CHECK_EQ(io2.regs[INTV_STR_CTRL], INTV_STR_DOWN);

    std::vector<uint8_t> cart = { 0x01, 0x02, 0x03, 0x04 };
    fs2.put("/usb0/game.int", cart);
    const FileAction &a = intv_desc.filetypes[0].actions[0];
    OpResult r;
    CHECK_EQ(ops_run_bound(&c2, a.op, a.bind, a.nbind, "/usb0/game.int", &r), 0);
    CHECK(c2.program_loaded && c2.started);
    CHECK_EQ(data_writes(io2), (int)(INTV_SYS_BYTES + cart.size()));
    CHECK_EQ(io2.regs[INTV_CTRL], 0);
    CHECK_EQ(io2.regs[INTV_STR_CTRL], 0);
    std::vector<uint8_t> tail;
    for (const auto &w : io2.log) {
        if (w.reg == INTV_STR_DATA) tail.push_back(w.v);
    }
    CHECK(tail.size() >= cart.size());
    CHECK(!memcmp(tail.data() + tail.size() - cart.size(), cart.data(), cart.size()));
    CHECK_STR(ops_state(&c2, "intv.cartridge.image"), "game.int");

    std::vector<uint8_t> big(INTV_CART_MAX + 1, 0x11);
    fs2.put("/usb0/big.bin", big);
    int before = data_writes(io2);
    CHECK(ops_run_bound(&c2, a.op, a.bind, a.nbind, "/usb0/big.bin", &r) != 0);
    CHECK(strstr(r.msg, "64 KiB") != 0);
    CHECK_EQ(data_writes(io2), before);
    CHECK_STR(ops_state(&c2, "intv.cartridge.image"), "game.int");
    CHECK_STR(mounted(&c2), "/usb0/game.int");

    CHECK_EQ(system("python3 - <<'PY'\n"
                    "import zipfile\n"
                    "z=zipfile.ZipFile('/tmp/intv_one.zip','w',zipfile.ZIP_DEFLATED)\n"
                    "z.writestr('note.txt','hello')\n"
                    "z.writestr('carts/one.int', bytes(range(256)))\n"
                    "z.close()\n"
                    "z=zipfile.ZipFile('/tmp/intv_two.zip','w',zipfile.ZIP_STORED)\n"
                    "z.writestr('readme.txt','x')\n"
                    "z.writestr('a.int', b'AAA')\n"
                    "z.writestr('dir/b.bin', b'BBB')\n"
                    "z.close()\n"
                    "z=zipfile.ZipFile('/tmp/intv_none.zip','w')\n"
                    "z.writestr('readme.txt','x')\n"
                    "z.close()\n"
                    "PY"), 0);
    fs2.put("/usb0/one.zip", read_file("/tmp/intv_one.zip"));
    fs2.put("/usb0/two.zip", read_file("/tmp/intv_two.zip"));
    fs2.put("/usb0/none.zip", read_file("/tmp/intv_none.zip"));

    io2.log.clear();
    CHECK_EQ(run_file(&c2, "/usb0/one.zip", msg, sizeof(msg)), 0);
    std::vector<uint8_t> ramp;
    for (int i = 0; i < 256; i++) ramp.push_back((uint8_t)i);
    CHECK(cart_tail(io2, ramp));
    CHECK_STR(ops_state(&c2, "intv.cartridge.image"), "carts/one.int");
    CHECK_STR(mounted(&c2), "/usb0/one.zip");

    CHECK(run_file(&c2, "/usb0/none.zip", msg, sizeof(msg)) != 0);
    CHECK(strstr(msg, "no .int") != 0);
    CHECK_STR(ops_state(&c2, "intv.cartridge.image"), "carts/one.int");

    c2.want_prompt.kind = 0;
    CHECK_EQ(run_file(&c2, "/usb0/two.zip", msg, sizeof(msg)), 0);
    CHECK_EQ(c2.want_prompt.kind, 3);
    CHECK_STR(c2.want_prompt.op, "intv.pick");
    const char *rows = ops_state(&c2, "intv.zip.members");
    CHECK(rows && strstr(rows, "a.int") && strstr(rows, "dir/b.bin") && !strstr(rows, "readme"));
    OpIn bad[2] = { in_int("phase", 1), in_str("answer", "9") };
    OpResult rp;
    CHECK(ops_call(&c2, "intv.pick", bad, 2, &rp) != 0);
    OpIn in[2] = { in_int("phase", 1), in_str("answer", "1") };
    io2.log.clear();
    CHECK_EQ(ops_call(&c2, "intv.pick", in, 2, &rp), 0);
    CHECK(cart_tail(io2, std::vector<uint8_t>{'B', 'B', 'B'}));
    CHECK_STR(ops_state(&c2, "intv.cartridge.image"), "dir/b.bin");
    CHECK_STR(mounted(&c2), "/usb0/two.zip|dir/b.bin");

    printf("intv unit ok\n");
    return 0;
}
