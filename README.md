# Intellivision (experimental)

A large (IPROG) core for the TRX64 Ultimate. The machine is [Intv_DeMiSTified](https://github.com/robinsonb5/Intv_DeMiSTified) commit `2cfd1d1810225c78ad38586b8f169f19864e8a3f` (`rtl/`, recorded in `rtl/NOTICE`). The board glue and the core's own app are in `trx/` and `app/`.

It is experimental. NTSC only, 64 KiB cartridges. A first board cut boots, loads a cartridge, and shows a picture. No ROM is shipped, and none belongs in this repository. Do not add title lists. A report is welcome; a fix is not promised.

This file is the manual. Glue written here is GPL-3.0-or-later (`LICENSE`). The vendored machine is GPL-2.0-or-later, as `rtl/NOTICE` says. The plan for work still open is `PLAN.md`.

## Checkout and build

This repository is the core only. It builds when it is checked out at `cores/intv` inside a TRX64U-MultiCore tree, and that tree is the commit named in `mono/host/FROM`. The host HDL in the bitstream is the copy under `mono/host/`. The TRX64U checkout supplies `cores/common`, `vendor/gideon`, `vendor/icepi`, and `tools/`.

`build.sh` is bash. Run it with `bash`, not `sh`. When `vivado` is not already on `PATH`, the script sources `/opt/Xilinx/Vivado/2024.1/settings64.sh`. Vivado 2024.1 wants `libtinfo.so.5`; on Ubuntu 22.04 the script points that name at `libtinfo.so.6`.

```bash
git clone https://github.com/Jondalar/TRX64U-MultiCore.git
git clone <this-repo> TRX64U-MultiCore/cores/intv
cd TRX64U-MultiCore
bash cores/intv/build.sh --checkout-platform
```

`cores/intv` is untracked in the TRX64U clone. Without `--checkout-platform`, a HEAD other than the commit in `mono/host/FROM` is an error. Vivado writes its products under `host/build_mono_intv/` of the TRX64U tree.

`vendor/gideon` has to be present (`tools/vendor_gideon.sh` in the TRX64U tree). `--app` builds the SDK from that tree and links the Intellivision app from the package it just packed. `--sdk` names a tarball instead of building one.

```bash
bash cores/intv/build.sh --app
bash cores/intv/build.sh --pack-cor --bit host/build_mono_intv/intv_mono.bit --app-bin dist/intv.app
```

`--app` writes `dist/intv.app`. `--pack-cor` writes `dist/intv.cor`.

## Start

Copy `intv.cor` to the stick (`/SD/cores/intv.cor`). This repository does not add a row to the TRX64U boot menu; starting the `.cor` from the stick is what makes the core appear. **F8** → `Return to host menu` IPROGs the host back. `logo/icon.rgb565` is a placeholder 32×32 icon.

The machine stays held until a cartridge is loaded. Open **F3** Library, pick a `.int`, `.bin`, `.rom` or `.zip`, **RETURN**, `Run`. Home slot: `Cartridge`. A `.zip` holds one or more cartridge images (same extensions inside the archive); a single match loads at once, several ask which member. The image must be **64 KiB or smaller**. Larger files are refused.

### System ROM

If `intv.rom` (36864 bytes) is in the core's ROM folder it is the whole system image, and the separate files are not loaded. Otherwise `exec.bin` (8192) and `grom.bin` (2048) are both required. `ecs.bin` (24576) and `sp0256-012.bin` (2048) are loaded when present. A missing optional file is filled with `0xFF` so the loader will still accept a cartridge.

## Keys while the menu is closed

The Intellivision has no typing keyboard in this cut. The C64 keys are the left hand controller. They are read only while the core menu is closed.

### Left hand controller (player 1)

This is 9-pin port 1, plus the keys below. **Joystick ports** `Swapped` (F5 Input, or **CTRL**+**J**) exchanges the two ports, and the keys follow player 1.

| Key | Hand controller |
|---|---|
| **W A S D** | disc (OR'd with 9-pin port 1) |
| **0**–**9** | keypad |
| **Space** | Clear |
| **Return** | Enter |
| **Left Shift** | left action |
| **Right Shift** | right action |
| 9-pin fire | Action Up |

There is no analog disc. WASD stays live in the gateware in every Software Joystick mode.

### Right hand controller (player 2)

9-pin port 2 only: disc and fire. No keypad and no side action buttons on the C64 keyboard.

### Menu and hotkeys

The common core menu: **F1** Home, **F3** Library, **F5** machine, **F7** App, **F8** System. Open or close it with the board Menu button, **F10**, **Scroll Lock**, the USB **Menu** key, or the menu hotkey.

This core uses the console hotkey map: modifier **CTRL** (USB keyboards too). Ctrl is not a game button.

| Keys | Action |
|---|---|
| **CTRL**+**RESTORE** (USB: **CTRL**+**F12**) | open / close the menu |
| **CTRL**+**+** / **CTRL**+**-** | volume |
| **CTRL**+**R** | cold reset |
| **CTRL**+**J** | swap the hand controllers |
| **CTRL**+**P** | picture mode |

**F7** → `Hotkeys` can relearn them.

## Settings (F5)

| Setting | Values (default) | When |
|---|---|---|
| ECS | Off, On (Off) | live |
| Voice | On, Off (On) | live |
| Map | Auto, 0..9 (Auto) | live |
| Format | Auto, Raw, Intellicart (Auto) | live |
| Joystick ports (Input tab) | Normal, Swapped (Normal) | live |
| Software Joystick (Input tab) | USB Controller(s), Keyboard, None (Keyboard) | live |
| Pad map (Input tab) | Default, Custom (Default) | live |

`Software Joystick` chooses the software source written into the host joystick lines. The 9-pin joysticks are OR'd with that word. **Map buttons, pad 1** and **Map buttons, pad 2** on the Input tab learn a controller.

Leave ECS off unless you are loading an ECS cartridge. Voice needs `sp0256-012.bin` or `intv.rom`; without that file the voice range is `0xFF`.

## Picture and sound

NTSC master clock 42.954545 MHz. Stored frame 192 × 240 (the STIC window is 190, padded to a multiple of 8). The host pixel layer stretches each source pixel horizontally (12:7 width:height, matching the classic 760:561 frame on a 190×240 field). Scale 3 on the height, centred on 1080p.

## Not in this core

- Cartridges larger than 64 KiB
- PAL
- JLP, LTO Flash, Bee3, Tutorvision, save RAM the VHDL does not already map
- ECS as a typing keyboard
- Analog discs
- Save states, a printer, a cassette
- A keypad for the right hand controller

CPU writes into cartridge RAM do not leave `intv.vhd`; only a download byte strobe writes the cart (retail ROM loads work; Intellicart RAM writes are an upstream gap).

## Layout

| Path | What |
|---|---|
| `rtl/` | Intv_DeMiSTified machine (`rtl/NOTICE`; one synthesis pragma in `cp1610.vhd`) |
| `trx/` | clock, memory, byte stream, picture, audio, keypad, register window |
| `layer2_intv.v` | contract-2 shell, `intv_core` instantiated |
| `core_timing.tcl` | `mmcm_intv` as its own asynchronous clock group |
| `app/` | core application: system ROM, cartridge stream, settings |
| `mono/` | large-core host copy and `core.toml` |
| `logo/` | placeholder 32×32 icon |
| `PLAN.md` | the port plan |
