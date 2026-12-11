# Intellivision core — port plan

A large (IPROG) core for the TRX64 Ultimate, laid out like `cores/a2600`: its own git repository, cloned at `cores/intv` inside a TRX64U-MultiCore tree, untracked by that tree. The machine stays the Intellivision core from [Intv_DeMiSTified](https://github.com/robinsonb5/Intv_DeMiSTified) commit `2cfd1d1810225c78ad38586b8f169f19864e8a3f` (master, reviewed 2026-12-10). The board glue, the frame buffer, the clocks, and the core app are written here.

No ROM, BIOS, cartridge, or speech image is ever committed. The machine cannot boot without the user's own EXEC and GROM.

This file is the plan. It is not a TRX64U spec. If the core later becomes a tracked directory of TRX64U-MultiCore, that change gets a spec in that repository first.

## What the source actually is

The directory `~/projects/Intv_DeMiSTified` (on this machine: `/mnt/wsl/PHYSICALDRIVE1p1/projects/Intv_DeMiSTified`) is Alastair M. Robinson's MiST / DeMiSTify port of the Mattel Intellivision core by Grabulosaure ("DO", 2019) and Kitrinx. The README says the core was developed with the help of the jzintv emulator. jzintv itself is not in the tree and is not a file we copy.

The DeMiSTify and mist-modules submodules are not checked out. They are the board framework. The guest that actually runs is `mist/intv_mist.sv`, which instantiates `intv_core`.

| Path | Role | Take it? |
|---|---|---|
| `rtl/intv/intv.vhd` | Machine: CP1610, loader, Intellicart maps, hand controller, audio mix | Yes |
| `rtl/intv/stic.vhd` | STIC, system RAM, GRAM, GROM, address decode | Yes |
| `rtl/intv/cp1610.vhd`, `cp1610_pack.vhd` | CPU | Yes |
| `rtl/intv/snd.vhd` | AY-3-8914, two instances (console and ECS) | Yes |
| `rtl/intv/ivoice.vhd` | Intellivoice (SP0256-class) | Yes |
| `rtl/base/base_pack.vhd` | Types the machine uses | Yes |
| `mist/intv_mist.sv` | Reference for how ROM and cart SDRAM are wired | Read, do not vendor |
| `intv.sv` | MiSTer `emu` top. Header: GPL version 2 or any later version (SPDX `GPL-2.0-or-later`). Its `intv_core` port list is stale: it does not connect `cart_*`, `rom_*`, or `keypad` | Do not vendor. The header is the grant for the machine (decision below) |
| `rtl/sdram_amr.sv` | MiST SDRAM controller, GPL-3.0-or-later | No. The C64U has DDR2 |
| `sys/`, `rtl/pll*`, `mist/pll*`, scandoubler, `video_mixer`, `video_freak`, OSD, HPS, I2S, SPDIF | Altera board and scaler | No |
| `chameleon64/`, `chameleon64v2/`, `de10lite/`, `firmware/`, `releases/*.rbf` | Other boards and a bitstream | No |

`intv_core` clocks itself from `clksys`:

- NTSC `clksys` is 3.579545 MHz × 12 = 42.954545 MHz. PAL is 4 MHz × 12 = 48 MHz. The original retunes an Altera PLL to switch.
- The STIC pixel enable is `clksys / 12` (`vid_ce` when `cyc = 11`). NTSC raster is 228 × 262, of which 190 × 240 is the displayed window (`hdisp`, `vdisp`). PAL is 256 × 313, displayed 195 × 240.
- The CPU enable is `clksys / 48` (`clkdiv` counts to `12*4-1`). Sound is every fourth CPU tick. Voice is `clksys / 12`, with a sample divider of 358 (NTSC) or 400 (PAL).
- Audio out is a 16-bit signed mix of the PSG and, when enabled, the voice.

Memory, as `intv_mist.sv` wires it:

- System image `intv.rom` (ioctl index 0), 36 KiB: `exec.bin` 8 KiB, `grom.bin` 2 KiB, `sp0256-012.bin` 2 KiB, `ecs.bin` 24 KiB, concatenated in that order.
- EXEC fetches leave the chip through `rom_sel` / `rom_ar` / `rom_dr`. `rom_ar` for EXEC is the word address inside the 4K-word ROM (bytes 0x0000–0x1FFF of the image). ECS fetches are remapped into the same image at byte 0x3000, 0x5000, and 0x7000. GROM (2 KiB) and the voice ROM (2 KiB) are inferred inside `stic` and `ivoice` and filled by write strobes during the index-0 download.
- The cartridge is a 16-bit word address (`cart_addr` is 16 bits). The MiST top presents it to SDRAM as `{cart_addr,1'b0}`, so the window is 128 KiB. `cart_stb` is a request; the SDRAM replies with `cart_ack`. Intellicart parsing, the nine fixed maps, and a 36-entry CRC autodetection table all live in `intv.vhd`.
- Hand controller: 16-direction disc from the analog stick, 8-direction disc from the digital pad, three action buttons, and the 12-key pad (Clear, Enter, 0–9). `keypad[11:0]` is a direct pad input added for DeMiSTify. A PS/2 stream also drives the pad and the ECS keyboard. Status bits: swap, ECS, voice, map 0–9 or Auto, format Auto/Raw/Intellicart, PAL, reset.

The CPU file ends with an instruction trace (`--pragma synthesis_off` … `--pragma synthesis_on`) that uses `std.textio`, `wait`, and `writeline`. Quartus drops it. Vivado's usual pragma is `-- synthesis translate_off`. The first synthesis has to prove which form Vivado ignores. `snd.vhd` and `stic.vhd` also `USE std.textio` without calling it.

## Target shape

Match `cores/a2600`, and use ColecoVision where the 2600 has no equivalent (a system ROM the user supplies).

| Path | What |
|---|---|
| `rtl/intv/`, `rtl/base/` | Vendored machine, unmodified except what `rtl/NOTICE` records |
| `rtl/NOTICE`, `rtl/SHA256SUMS` | Commit, URL, file hashes, every edit |
| `trx/` | Glue written here: registers, cart/ROM BRAM, clock, pixel writer, audio sample, joystick and keypad |
| `layer2_intv.v` | Contract-2 partition shell, same port list as `cores/null/layer2_null.v` |
| `app/` | Own app: `desc.toml`, `gateware.toml`, `lib/intv.cc`. Loader code stays in C++ because the description record cannot express it |
| `mono/` | `core.toml` plus a copy of the host files `build_mono.tcl` reads. `mono/host/FROM` names the TRX64U commit |
| `sim/` | xsim smoke test. The program in the test is written for the test |
| `build.sh` | Same three entries as the 2600: bitstream, `--app`, `--pack-cor` |
| `logo/` | Placeholder 32×32 icon, shipped inside the `.cor` |

`mono/core.toml`: `id = "intv"`, `experimental = true`, `delivery = "cfw"`, `app = "blueprint"`, `contract = 2`. The four-character window id is `INTV`. This repository does not edit the TRX64U boot menu. The person running the board copies `intv.cor` onto the stick; that is what makes the core appear. If the descriptor reader requires `order`, use a provisional number and record that it does not register the core in the host menu.

The host copy is the 2600 snapshot, `d2c1aff7f081` (v0.3.0). A newer host reaches this core only by copying it in on purpose and updating `FROM`.

## Decided first version

Decided 2026-12-10. This is the cut the port builds.

1. NTSC clock only. One MMCM output, 42.954545 MHz, from the 50 MHz reference: multiply by 18.9, divide by 22, VCO 945 MHz. The `pal` input stays wired and held at 0. PAL is a later change of that MMCM, not a second clock (42.954545 MHz and 48 MHz do not share an integer VCO in range).
2. The machine runs on that clock. Registers, the pixel writer, and the audio sampler stay on the host clocks they already use (`sys_clk` 31.5278 MHz, `ui_clk`, `mclk`). Crossings are explicit. `sys_clk` is slower than the STIC clock, so a clock-enable on `sys_clk` cannot run this machine.
3. The free MMCM is the one `host/top.v` describes as left over after the MIG PLL was removed. `mmcm_sys`, `mmcm_ref`, `mmcm_pix`, and `mmcm_ddr` are the host's. Confirm that the pinned snapshot still leaves the fifth MMCM unused before instantiating it. `clk50` has to be brought to the partition; if the contract does not already have that net, taking it is a one-line host-copy edit recorded in `FROM`.
4. System ROM and cartridge are inferred BRAM behind `rom_*` and `cart_*`. The CPU holds the address for a bus phase (48 clksys) and samples the data later, so the RAM is read every clock from the address; there is no request/ack. No SDRAM controller.
5. System BRAM is 36 KiB, byte-addressed the way `sdram_amr` was, so EXEC and ECS fetches hit the same bytes the loader writes. GROM and the voice ROM stay in the arrays the VHDL already infers.
6. Cartridge BRAM is 64 KiB. Images larger than that are refused. The VHDL's 16-bit word address can see 128 KiB; the upper half is not implemented until a utilization report says the 50T has the extra 16 RAMB36. Retail titles and the maps in `intv.vhd` fit in 64 KiB. The Intellicart loader, the nine maps, and the CRC table stay in the vendored file.
7. ECS and Intellivoice stay in the netlist, because they are part of `intv_core`. ECS defaults off. Voice defaults on and is silent until its ROM is loaded. If the 50T does not close, the voice is the first block to remove, then the ECS ROM.
8. The app holds the machine in reset until EXEC (8192 bytes), GROM (2048 bytes), and a cartridge are loaded. ECS ROM (24576) and `sp0256-012.bin` (2048) are optional. A present `intv.rom` supplies those images and the separate files are not loaded.
9. Two system-ROM layouts. If `intv.rom` is on the stick, it wins: 36 KiB, `exec.bin` then `grom.bin` then `sp0256-012.bin` then `ecs.bin`. If it is absent, load `exec.bin` and `grom.bin` (required) and `ecs.bin` and `sp0256-012.bin` when those files are present. Cartridge extensions `.int`, `.bin`, `.rom`, and `.zip` (same behaviour as the a2600 core: one image loads at once, several ask which member).
10. Controllers use the host's existing joystick and the C64 key matrix (`c64_keys`). There is no PS/2 port on the partition. Drive `intv_core.keypad` and `joystick_0/1` from those. Leave `ps2_key` idle. Disc: 9-pin joystick and USB pad directions, analog stick when the pad service supplies it. Keypad: the C64 number keys, with two keys for Clear and Enter. Action buttons: the pad's face buttons, and three C64 keys while the menu is closed. Swap lives on F5.
11. Picture: the displayed window is 190 × 240. Store 192 × 240 RGB565 so a DDR beat stays eight pixels; the two clocks after hblank repeat the last visible pixel. Four DDR2 buffers, writer adapted from `a2600_pixw.v`. The app's aspect follows the MiSTer numbers for this core, 760:561. No scandoubler, HQ2x, gamma, or crop.
12. Sound: sample `audio_l`/`audio_r` onto the host's 48 kHz `audio_sample_en` and sign-extend to 24 bits. The console is mono; both channels carry the mix.

Settings in v1: ECS, Voice, Map (Auto and 0–9), Format (Auto, Raw, Intellicart), Joystick ports, Software Joystick, Pad map. Reset is the cold restart. Video standard appears only when the PAL clock exists.

## Steps

### 0. Decisions

Recorded below. The clock, memory, stream, picture, sound, keypad, and `intv_core` instantiation are in the tree. They have not been compiled.

### 1. Provenance

- Record `2cfd1d1810225c78ad38586b8f169f19864e8a3f` and `https://github.com/robinsonb5/Intv_DeMiSTified.git`.
- sha256 every vendored file into `rtl/SHA256SUMS`.
- Write `rtl/NOTICE`: what was taken, what was left, and each later edit (pragma text, a dropped `USE`, anything else). Do not edit copyright banners.
- The machine is distributed under the `intv.sv` header: GNU GPL version 2 or any later version (`GPL-2.0-or-later`). Copy that header into `NOTICE`. There is no GPL 2.1 text in the tree. Glue written here is GPL-3.0-or-later, which that grant allows, same as the 2600's `trx/`.

### 2. Repository skeleton

`LICENSE`, `README.md`, `.gitignore`, `mono/core.toml`, `build.sh`, `core_sources.tcl`, `mono/build_mono.tcl`. Copy the 2600 scripts and rename them; do not invent a second build flow. `build.sh` refuses to run unless it sits at `<TRX64U-MultiCore>/cores/intv`.

Copy `mono/host/` from the pinned TRX64U commit. Vivado's working directory remains that tree's `host/`. Products land in `host/build_mono_intv/`.

### 3. Vendor the machine

Copy only the seven VHDL files in the table above. Point `core_sources.tcl` at them. Read them with `vhdl2008`, as the 2600 recipe does.

First compile, before any glue:

- If Vivado synthesizes the CP1610 trace, change the two pragmas to the form Vivado honors and record it in `NOTICE`. The trace stays in the file.
- If a bare `USE std.textio` fails the compile, remove that clause and record it.

### 4. Memory

`trx/intv_mem.vhd` (or Verilog) replaces `sdram_amr`:

- 36 KiB system RAM, read continuously from `rom_addr` onto `rom_in`. `rom_stb` is unused.
- 64 KiB cartridge RAM. Download writes use `cart_dm` and `cart_out`. `cart_addr[15]` reads as `0xFFFF`. A CPU write into cartridge RAM does not leave `intv.vhd` (upstream leaves `cart_wrm` unconnected), so Intellicart RAM writes are not stored yet.

Keep `intv.vhd`'s `ReadRom` process. Feed it from the register window as `ioctl_download`, `ioctl_index`, `ioctl_wr`, `ioctl_addr`, `ioctl_dout`. Index 0 is the system image. Index 1 is the cartridge. That keeps Intellicart parsing, map CRC, and the GROM/voice write strobes where they are. The app streams bytes; it does not reimplement the format.

### 5. Clock, picture, sound, controls

- `trx/intv_clk.v`: the MMCM above, locked, reset with the host reset. Hold the CPU in reset until locked and until the app releases the machine.
- `trx/intv_pixw.v`: from `a2600_pixw.v`. Capture on `vid_ce`, pack the 8-bit palette channels to RGB565, write 192 × 240 (the STIC window is 190, padded to a multiple of 8). Cross from `intv_clk` into the DDR user clock the 2600 writer already uses.
- `trx/intv_audio.v`: resample the 16-bit mono mix to the host's 24-bit path (~48 kHz, scale x128 like neo_audio).
- `trx/intv_regs.v`: the 2600 register map, renamed. Identity `INTV`, contract 2, hold, cart window (address, data, size), system-ROM window (or one shared byte stream with an index register), ECS, voice, map, format, swap, frame-buffer base and stride. `gateware.toml` lists every property so `tools/rtl_check.py` can check it.
- `trx/intv_pad.v`: `c64_joy1/2` and the key matrix to `joystick_*` and `keypad`. The bit order is the one `intv.vhd` already decodes (direction nibble, then Action Up, Action Left, Action Right, Clear, Enter, 0–9).

`layer2_intv.v` ties every unused contract port to the idle value the null core uses, and instantiates a register load on every received clock (the 2600 file states why).

### 6. Build until it routes

Out-of-context synthesis of `layer2_intv` first, then `build.sh` through route. Read utilization before raising the cartridge cap or adding PAL.

Stop and report if:

- the fifth MMCM is already used in the pinned host,
- BRAM on the 50T does not fit 36 KiB + 64 KiB plus the machine's own arrays,
- setup slack is negative on `intv_clk` or on the crossings.

The voice block is the relief valve for LUTs. The cartridge cap is the relief valve for BRAM.

### 7. Application

Follow `cores/coleco/app` for the ROM slots and `cores/a2600/app` for the cartridge slot, the picture service, and the hotkeys.

- Look for `intv.rom` first. When it is present, stream that file as the system image and do not write `exec.bin`, `grom.bin`, `ecs.bin`, or `sp0256-012.bin`. When it is absent, `exec.bin` (8192) and `grom.bin` (2048) are required, and `ecs.bin` (24576) and `sp0256-012.bin` (2048) are loaded when present. The app concatenates the separate files in the `intv.rom` order before the stream, so the loader sees one index-0 image either way.
- Cartridge media slot, extensions `.int`, `.bin`, `.rom`. The machine stays held until Run.
- `desc.toml` video block: 192 × 240 stored (190 displayed), the aspect, four buffers, the register names from `gateware.toml`.
- F5 settings from the list above. Home Reset is `machine.cold_reset`.
- Hotkeys: the console map the 2600 uses (CTRL as modifier), plus whatever keypad keys this step assigns. Document them in `README.md` the way the 2600 README documents its keys.
- Tests: unit and happy path only, the ones this app adds. A BIOS or cartridge fixture in a test is bytes the test builds, never a dumped ROM.

`tools/check_d24.py` allows this C++ because it lives in `cores/intv/app`, not in `coreapp/` or `uicore/`.

### 8. Simulation

`sim/tb_intv.v` under xsim, same idea as `cores/a2600/sim`. One program of a few CP1610 words, written in the test, that sets a border colour through the STIC. The test checks a pixel in the frame writer. No `exec.bin`, no cartridge image, no speech ROM.

A second test streams a handful of Intellicart header bytes into the loader and checks that the map RAM changes. That is the loader, not a game.

### 9. Board

After the bitstream and `intv.cor` exist: copy the `.cor` to `/SD/cores/intv.cor`, boot it, load the user's EXEC, GROM, and one cartridge from the stick, and confirm a picture and sound. Say which title was run. Do not power-cycle the board.

## Out of this port

- JLP, LTO Flash, Bee3, Tutorvision, and any save RAM the VHDL does not already map.
- ECS keyboard as a full typing keyboard. The C64 matrix can cover the overlapping letters later; v1 does not promise ECS BASIC.
- PAL, scandoubler, scanlines, integer zoom beyond what the host scaler already does.
- Zip archives, until the raw cartridge path has been run.
- Save states, a printer, a cassette.
- Any file under `releases/`, and any ROM.

## Decisions (2026-12-10)

1. **Licence.** Vendor `rtl/intv` and `rtl/base` under the `intv.sv` grant: “GNU General Public License … either version 2 of the License, or any later version.” SPDX name: `GPL-2.0-or-later`. The file does not say 2.1. No separate author clearance.
2. **Host pin.** `mono/host` is copied from `d2c1aff7f081`, the same commit `cores/a2600/mono/host/FROM` names.
3. **First cut.** NTSC only, 64 KiB cartridges, ECS off by default, voice present and optional, Intellicart kept, keypad on the C64 number keys.
4. **Menu.** This repository does not add the core to the TRX64U-MultiCore boot menu. Installing `intv.cor` on the stick is the user’s step. `logo/` is a placeholder 32×32 icon inside that `.cor`.
5. **System ROM.** Accept `intv.rom` and the separate files. If `intv.rom` exists, it takes precedence and the separate files are not loaded.

## Started

The repository exists. `rtl/` is the machine at `2cfd1d18`, with one edit: the instruction trace in `cp1610.vhd` is wrapped in Vivado `translate_off` / `translate_on` (`rtl/NOTICE`). `mono/host/` is the `d2c1aff7f081` snapshot copied from the Atari 2600 core, with the overlay font paths pointed at this core.

`layer2_intv.v` instantiates `intv_core`. `trx/intv_clk.v` makes 42.954545 MHz from `cpu_clk` (100 MHz × 47.25 / 5 / 22). The clock keeps running while the machine is held, and stops when the menu pauses a machine that is not held. `trx/intv_mem.v` is 36 KiB of system ROM and 64 KiB of cartridge RAM. `trx/intv_stream.v` carries the register-window byte stream onto `ioctl_*`; index 0 also fills the system ROM. `trx/intv_pixw.v` stores 192 × 240. `trx/intv_audio.v` samples the mono mix. `trx/intv_pad.v` drives the disc, the three action buttons, and the keypad. `trx/intv_regs.v` is the window: ID `INTV`, hold, the stream, ECS, voice, map, format, swap, and the frame buffer.

`app/` is the core application. `intv.rom` is one set and `exec.bin`+`grom.bin` is the other, so either set boots. Voice and ECS are optional; a missing range is streamed as `0xFF` so the loader will accept a cartridge. The stored picture is 192×240. Pixel aspect in the app is 12:7 (T272: width:height per pixel; the MiSTer 760:561 figure is the display frame, not this field).

Out-of-context synthesis of `layer2_intv` completed with 0 errors (`host/build_intv_ooc/`, Vivado 2024.1). The report says 8121 slice LUTs (24.91% of the 50T) and 40.5 block RAM tiles (54%). `USE std.textio` did not stop the compile.

The first full route (`host/build_mono_intv/`, 2026-12-10) failed with WNS −9.211 ns. `mmcm_out` itself met +1.896 ns. The miss was `sys_clk` keypad bits combinationally into `i_snd` / `i_stic` (requirement 0.045 ns): the host `pins.xdc` clock groups do not name this MMCM, so Vivado timed it against `sys_clk` and `cpu_clk`. `core_timing.tcl` puts `mmcm_intv` in its own asynchronous group (same pattern as Neo Geo). The pad and the ECS/voice/map/format/swap bits are 2FF-synchronised onto `intv_clk`. A CPU write into cartridge RAM does not leave `intv.vhd`; only a download byte strobe writes the cart. Analog sticks are tied to 0, which the disc table treats as centre. PAL stays off. The simulation in step 8 is not written. The app's unit test is `app/tests/test_intv.cc`; it has not been run through the core-app harness. The app itself linked as `dist/intv.app` version `0.0.1-dev+12dee310`.
