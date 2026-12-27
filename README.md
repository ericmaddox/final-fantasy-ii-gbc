# Final Fantasy II (NES) — Game Boy Color Port (`v1.0.7` + Unreleased Gate Hardening)

> **Work in progress.** This project is still a work in progress and is not production ready.

A native Game Boy Color (CGB-only) port of **Final Fantasy II (NES)** built in SM83 assembly with RGBDS, extracting graphics, maps, tables, dialogue, and music directly at build time from a user-supplied NES ROM. All vertical-slice milestones (**M0–M8c**) and 1:1 parity phases (**P1–P8**) are complete and verified across **23/23** automated PyBoy + mGBA + SameBoy test suites (`0` warnings, `0` dropped frames, `400,000` fuzz frames).

## Screenshots

| Title Screen | Overworld (Altair) | Altair Interior | Altair NPC Dialogue |
| :---: | :---: | :---: | :---: |
| ![Title Screen](docs/screenshots/title.png) | ![Overworld](docs/screenshots/overworld.png) | ![Altair Interior](docs/screenshots/altair_interior.png) | ![NPC Dialogue](docs/screenshots/npc_dialogue.png) |

| Party Menu | 8-Enemy Battle + Backdrop | 128×96 World Map | Ending |
| :---: | :---: | :---: | :---: |
| ![Party Menu](docs/screenshots/party_menu.png) | ![Battle](docs/screenshots/battle.png) | ![World Map](docs/screenshots/world_map.png) | ![Ending](docs/screenshots/ending.png) |

## How to Play
- **Hardware / Emulator:** CGB-only ROM (`build/ff2gbc.gbc`). Tested in **PyBoy 2.4.1**, **mGBA 0.10.5**, and **SameBoy v1.0.5** headless CGB.
- **Flash Cart Requirements:** **MBC3 + RAM + BATTERY** (`$13`) with **32 KB SRAM** (`$03`) on a Game Boy Color (or CGB-compatible FPGA/handheld). *Not yet tested on real GBC hardware.*
- **Source ROM Required:** No copyrighted ROM data is included in this repository — supply your own NES ROM (see below) and run `make` to build `build/ff2gbc.gbc`.

## Target Hardware Specs & Current Build ROM Hashes
- **Cartridge:** 512 KB ROM (`32 × 16 KB` banks), **MBC3 + RAM + BATTERY** (`$13`), **32 KB SRAM** (`$03`)
- **Mode:** **CGB-only** (`$0143 = $C0`), double-speed CPU (`8.388 MHz`), dual VRAM banks, 8 BG + 8 OBJ RGB555 palettes
- **Current `main` Build ROM (`build/ff2gbc.gbc`, 524,288 bytes, unreleased):**
  - **CRC32:** `DAD3C06D`
  - **SHA-1:** `4f19174cf4438d75ca628a407fc017ec122ca489`
  - **SHA-256:** `7e9982df918ef34ae53a61b53e3725c2a4ab3844282707382ec11ddf7683a10d`

## Prerequisites
- **RGBDS** (`rgbasm`, `rgblink`, `rgbfix`, `rgbgfx`) — e.g. `brew install rgbds`
- **Python 3** with `pyboy` and `Pillow` (listed in `requirements.txt`). The `Makefile` automatically detects a Python interpreter that has `pyboy` and `Pillow` installed (checking `.venv/bin/python3`, `/usr/local/bin/python3`, `/opt/homebrew/bin/python3`, Python.framework, and `python3`). On a fresh machine without global `pyboy`, run `make venv` once to create `.venv` and install `requirements.txt`.
- **Source ROM** placed in the project root (not included in this repository, git-ignored):
  - `Final Fantasy II (English v2.2b)[Restored v1.0d].nes` (`262,160` bytes, PRG CRC32 `42095c30`)
  - Both `tools/extract_assets.py` and `tools/transpile_music.py` enforce exact file size (`262,160` bytes) and PRG CRC32 (`42095c30`) and abort on any mismatch.
  - **Recreating the exact source ROM from scratch:**
    1. Start with a clean Japanese **Final Fantasy II (NES)** iNES ROM (`262,160` bytes).
    2. Apply the **Chaos Rush English v2.2b** translation patch (June 2020).
    3. Apply the **Final Fantasy II Restored v1.0d** patch (December 2022, Red Mage Joe).
    4. Verify the resulting PRG CRC32 is `42095c30` (run `make` — the build scripts verify it automatically).
    - *Note:* Both upstream projects are currently frozen at those versions (Restored is on hiatus), so the pinned versions are the latest available.

## Build & Verify
```sh
# Optional: create project .venv with pyboy + Pillow on a fresh machine
make venv

# Extract assets, transpile NES music, and assemble build/ff2gbc.gbc
make

# Run fast verification tier (22 suites: M1–M8c + P1–P8 + Text + Playability + Coverage + Gates, ~22s)
make test-fast

# Run full verification suite including 400,000-frame fuzz pass (23 suites, ~50s, <10m budget)
make test-all

# Run the 400,000-frame fuzz pass alone (100,000 random-input frames x 4 major states)
make test-fuzz

# Or run individual phase verifiers
make test-p1       # 1:1 NES 32x32 interiors, WRAM2 decompression, walking collision & warps
make test-p2       # Runtime WRAM4 DTE dialogue (3 NES banks), Altair flow, 4-char naming
make test-p3       # 1:1 party, inventory, equipment deltas, 16-spell magic & 3-slot SRAM v2
make test-p4       # 1:1 battle engine, 48 spells, 8-enemy BG formation, Restored growth, Game Over
make test-p5       # 256B NES RNG, 64 encounter zones, 5 vehicles, Warp/Teleport, B+Select World Map
make test-p6       # 30/30 transpiled NES tracks (4,376 notes), APU register traces & 14 SFX
make test-p7       # Full story scripting (4 Black Knights intro -> Emperor Final & Ending)
make test-p8       # Hardware/mGBA/timing/audio audit, playtest, release gating & visual sweep
make test-text     # Full text accuracy audit (190/190 dialogue/menu/story strings, 0 truncations)
make test-play     # Pure joypad-only playability suite (naming, 7 Altair buildings, 4-town walk, 1000-step rate)
make test-coverage # Full subsystem coverage sweep (128 maps, 160 rooms, 128 monsters, 48 spells, 64 chests)
make test-gates    # 10-gate harness (v1.0.7 SRAM migration, NES differential, audio parity, 15-seg bot, SameBoy)

# Clean generated files
make clean
```

### Optional Verification Tools (SameBoy Headless & FCEUX)
- **SameBoy Headless Tester (`sameboy_tester`, required for Gate 9 in `make test-gates`):** Homebrew's `sameboy` cask is GUI-only; build the headless CGB tester from source with `clang`:
  ```sh
  git clone --depth 1 https://github.com/LIJI32/SameBoy /tmp/sameboy-src
  make -C /tmp/sameboy-src tester -j8
  mkdir -p ~/.local/share/sameboy_tester
  cp -f /tmp/sameboy-src/build/bin/tester/* ~/.local/share/sameboy_tester/
  ```
- **FCEUX (`brew install fceux`):** Optional NES emulator for interactive NES comparison. Note that `fceux 2.8.1` on macOS Qt6 SIGSEGVs under `QT_QPA_PLATFORM=offscreen` and stalls without foreground GUI focus, so it is not invoked in unattended CI (logged as `O-02` in `docs/DEFECTS.md`).

## Controls
- **D-Pad:** Move character / navigate menus & target cursors
- **A:** Confirm / Talk to NPC / Open Chest / Board or disembark unlocked Overworld vehicles (Canoe after Minwu, Ship after Dreadnought/Leila, Airship after Cid — locked until their story beats)
- **B:** Cancel / Back out of menus / Open Party Menu on Overworld
- **B + SELECT (Overworld):** Open the authentic FF2 World Map with live position marker (`B` or `SELECT` to close)
- **START (Overworld):** Quick-save to battery-backed MBC3 SRAM

## Save Format Note (SRAM v2)
- The full parity engine uses **3-Slot SRAM v2** (`"FF2V"` header + 2-byte additive/XOR checksum per slot) stored across **MBC3 SRAM Banks 1–3** (`$A000–$A3FF`, 1 KB per slot mirroring WRAM Bank 3: party, stats, inventory, equipment, 16-spell magic, docked vehicles, P7 story flags, world state, and 64 persistent chest bits).
- **Important:** SRAM v2 intentionally invalidates earlier **M5 v1** (`"FF2G"`, Bank 0) test saves. Corrupted checksums and empty slots are detected and cleanly rejected on load.

## Known Limitations & Human Playtest Notes
- **Emulator Audits:** Verified live in **PyBoy 2.4.1** (`23/23` suites, `<= 18/154` scanlines max, `0` dropped frames, `400,000` fuzz frames), **mGBA 0.10.5** (`-l 255 -C logToStdout=1`, `0` GB/GBC hardware warnings, `0` invalid VRAM/OAM accesses), and **SameBoy v1.0.5 headless** (`sameboy_tester --cgb --length 6`, `0` warnings/errors), plus static SM83 audit (`14/14` LCD-OFF writes VBlank-gated, `0` active-display OAM writes, HRAM-only DMA). **Real GBC hardware (flash cart) has not been tested yet** and remains Eric's final hardware check.
- **Audio Listening Pass:** All **30/30** transpiled NES tracks (`4,376/4,376` notes, `90/90` loop points, max `11.02` cents pitch delta in C3..C7) and **14/14** SFX were verified structurally and via live PyBoy APU register traces (`0` DAC-off click writes). Per-channel peak balance was tuned across all 30 tracks (`CH1 = 0.67 / -3.5 dBFS`, `CH2 = 0.53 / -5.5 dBFS`, `CH3 = 0.50 / -6.0 dBFS`). WAV previews for all 30 tracks and 14 SFX can be generated into git-ignored `build/audio/ear_check/` for human listening on speakers/real hardware.
- **Architecture Note:** The player experience uses the full P1–P7 1:1 parity engine; the earlier M1–M8c vertical-slice states remain wired behind regression hooks (with `wDebugMode = 0` in release builds) solely to keep all `23/23` automated test suites green. See [docs/COVERAGE.md](docs/COVERAGE.md) and [docs/DEFECTS.md](docs/DEFECTS.md) for full subsystem coverage denominators and defect tracking.

## Credits & Usage
- **Source Works:** Built against **Final Fantasy II (NES)** with the **English v2.2b** translation and **Restored v1.0d** bug-fix/balance patch. Port architecture inspired by theadamrippon's *Final Fantasy GBC* port.
- **Usage:** Personal non-commercial preservation/porting project. No copyrighted NES ROMs, graphics, or audio assets are distributed in this repository — bring your own legally obtained source ROM to build.

## Project Layout
- `src/` — SM83 assembly source (`header.asm`, `main.asm`, `title.asm`, `overworld.asm`, `town.asm`, `dungeon.asm`, `battle.asm`, `menu.asm`, `save.asm`, `ending.asm`, `interior.asm`, `dialogue.asm`, `naming.asm`, `p3_core.asm`, `p3_menu.asm`, `p4_battle.asm`, `p4_ui.asm`, `p5_world.asm`, `p5_map.asm`, `audio.asm`, `p7_story.asm`, `p7_scenes.asm`, `assets.asm`)
- `tools/` — Build-time NES asset extractor (`extract_assets.py`), NES-to-GBC music transpiler (`transpile_music.py`), and PyBoy/mGBA verifiers (`verify_m1.py`–`verify_m8c.py`, `verify_p1.py`–`verify_p8.py`)
- `docs/screenshots/` — Committed release screenshots embedded in this README
- `build/` — Generated 2bpp/map/music assets, object files, `ff2gbc.gbc`, symbols, and verification screenshots (git-ignored)
- `PROGRESS.md` — Complete milestone checklist, hardware budgets, and decoded NES ROM map
- `CHANGELOG.md` — Release history (`v1.0.0` through `v1.0.7`) with ROM hashes

## Progress
See [PROGRESS.md](PROGRESS.md) for detailed status, hardware budgets, and decoded NES ROM offsets.

### Vertical Slice (M0–M8c) & 1:1 NES Parity Phases (P1–P8)
- [x] **M0–M8c** – Complete playable vertical slice (Title, Overworld, Altair, Battle, SRAM v1, Menus/Shop, Audio, Vehicles, Multi-floor Dungeon, Emperor & Ending)
- [x] **P1** – Full 1:1 NES 32×32 Interior Map Engine (160 RLE rooms, runtime Bank 3 CHR compositor, real NES palettes, walking collision & warps)
- [x] **P2** – Full NES Dialogue (runtime DTE → WRAM4 1 KB buffer across 3 NES banks, 18-char pagination, `Talk/Ask/Item/Leave`, Altair opening flow, 4-character Naming Screen)
- [x] **P3** – Full 1:1 Party, Stackable Inventory, Equipment (+ live stat deltas, Dual-Wield, 2H), 16-Spell Magic & 3-Slot SRAM v2
- [x] **P4** – Full 1:1 Battle Engine (8 enemies on BG, all 48 NES spells, Restored v1.0d growth, drops, flee, Game Over)
- [x] **P5** – Authentic Overworld Systems (256B NES RNG, 64 encounter zones, all 5 vehicles, Warp/Teleport floor stack, `B+Select` World Map)
- [x] **P6** – 1:1 NES Music & SFX Transpiler (all 30/30 NES Bank 13 tracks / 4,376 notes + 14 SFX)
- [x] **P7** – Complete Story Event Scripting (4 Black Knights intro → Emperor Final & Full Ending)
- [x] **P8** – Hardware Polish, mGBA/Timing/Audio Audits, Playtest, Release Gating, Text Accuracy Audit, 58-Screen Visual Sweep & Release Packaging (`v1.0.6`)
