# Final Fantasy II (NES) — Game Boy Color Port (`v1.0.3`)

A native Game Boy Color (CGB-only) port of **Final Fantasy II (NES)** built in SM83 assembly with RGBDS, extracting graphics, maps, tables, dialogue, and music directly at build time from a user-supplied NES ROM. All vertical-slice milestones (**M0–M8c**) and 1:1 parity phases (**P1–P8**) are complete and verified across **18/18** automated PyBoy + mGBA test suites (`0` warnings, `0` dropped frames).

## Target Hardware Specs & Final ROM Hashes
- **Cartridge:** 512 KB ROM (`32 × 16 KB` banks), **MBC3 + RAM + BATTERY** (`$13`), **32 KB SRAM** (`$03`)
- **Mode:** **CGB-only** (`$0143 = $C0`), double-speed CPU (`8.388 MHz`), dual VRAM banks, 8 BG + 8 OBJ RGB555 palettes
- **Final Release ROM (`build/ff2gbc.gbc`, 524,288 bytes, `v1.0.3`):**
  - **CRC32:** `307AFCC1`
  - **SHA-1:** `ebe08041109e73dc2c7ee75bac261872f28140a6`
  - **SHA-256:** `83e4cd157adb2a00fdc8d7905fb36d204250fadefb3bcdbc35f1125327d44637`

## Prerequisites
- **RGBDS** (`rgbasm`, `rgblink`, `rgbfix`, `rgbgfx`) — e.g. `brew install rgbds`
- **Python 3** with `pyboy` and `Pillow` (listed in `requirements.txt`). The `Makefile` automatically detects a Python interpreter that has `pyboy` and `Pillow` installed (checking `.venv/bin/python3`, `/usr/local/bin/python3`, `/opt/homebrew/bin/python3`, Python.framework, and `python3`). On a fresh machine without global `pyboy`, run `make venv` once to create `.venv` and install `requirements.txt`.
- **Source ROM** placed in the project root (not included in this repository, git-ignored):
  - `Final Fantasy II (English v2.2b)[Restored v1.0d].nes` (`262,160` bytes, PRG CRC32 `42095c30`)

## Build & Verify
```sh
# Optional: create project .venv with pyboy + Pillow on a fresh machine
make venv

# Extract assets, transpile NES music, and assemble build/ff2gbc.gbc
make

# Run all 18 automated PyBoy verification suites (M1–M8c + P1–P8)
make test-all

# Or run individual phase verifiers
make test-p1   # 1:1 NES 32x32 interiors, WRAM2 decompression, walking collision & warps
make test-p2   # Runtime WRAM4 DTE dialogue (3 NES banks), Altair flow, 4-char naming
make test-p3   # 1:1 party, inventory, equipment deltas, 16-spell magic & 3-slot SRAM v2
make test-p4   # 1:1 battle engine, 48 spells, 8-enemy BG formation, Restored growth, Game Over
make test-p5   # 256B NES RNG, 64 encounter zones, 5 vehicles, Warp/Teleport, B+Select World Map
make test-p6   # 30/30 transpiled NES tracks (4,376 notes), APU register traces & 14 SFX
make test-p7   # Full story scripting (4 Black Knights intro -> Emperor Final & Ending)
make test-p8   # Hardware/timing/audio audit, pure-joypad end-to-end playtest, 51-screen visual sweep

# Clean generated files
make clean
```

## Controls
- **D-Pad:** Move character / navigate menus & target cursors
- **A:** Confirm / Talk to NPC / Open Chest / Cycle Overworld Vehicle (`Foot → Canoe → Ship → Airship`)
- **B:** Cancel / Back out of menus / Open Party Menu on Overworld
- **B + SELECT (Overworld):** Open the authentic FF2 World Map with live position marker (`B` or `SELECT` to close)
- **START (Overworld):** Quick-save to battery-backed MBC3 SRAM
- **SELECT (Overworld):** Trigger immediate encounter

## Save Format Note (SRAM v2)
- The full parity engine uses **3-Slot SRAM v2** (`"FF2V"` header + 2-byte additive/XOR checksum per slot) stored across **MBC3 SRAM Banks 1–3** (`$A000–$A3FF`, 1 KB per slot mirroring WRAM Bank 3: party, stats, inventory, equipment, 16-spell magic, docked vehicles, P7 story flags, world state, and 64 persistent chest bits).
- **Important:** SRAM v2 intentionally invalidates earlier **M5 v1** (`"FF2G"`, Bank 0) test saves. Corrupted checksums and empty slots are detected and cleanly rejected on load.

## Known Limitations & Human Playtest Notes
- **Emulator Audits:** Verified live in **PyBoy 2.4.1** (18/18 suites, `<= 18/154` scanlines max, `0` dropped frames) and **mGBA 0.10.5** (`-l 255 -C logToStdout=1`, `0` GB/GBC hardware warnings, `0` invalid VRAM/OAM accesses), plus static SM83 audit (`14/14` LCD-OFF writes VBlank-gated, `0` active-display OAM writes, HRAM-only DMA). **SameBoy** is distributed as a GUI macOS cask (`SameBoy.app`) without a headless CLI runner and remains for manual interactive playtesting alongside real CGB hardware.
- **Audio Listening Pass:** All **30/30** transpiled NES tracks (`4,376/4,376` notes, `90/90` loop points) and **14/14** SFX were verified structurally and via live PyBoy APU register traces (`0` DAC-off click writes). Per-channel peak balance was measured and tuned across all 30 tracks (`CH1 = 0.67 / -3.5 dBFS`, `CH2 = 0.53 / -5.5 dBFS`, `CH3 = 0.50 / -6.0 dBFS`, rebalanced from CH3 `1.00 / 0.0 dBFS`). Because PyBoy 2.4.1 does not expose raw PCM WAV buffers, a human ear listening pass on speakers/real hardware remains the final step.
- **Playtest Architecture:** Both the M1–M8c vertical-slice states and the P1–P7 1:1 parity engines remain wired in the ROM so all `18/18` automated regression suites stay green.

## Project Layout
- `src/` — SM83 assembly source (`header.asm`, `main.asm`, `title.asm`, `overworld.asm`, `town.asm`, `dungeon.asm`, `battle.asm`, `menu.asm`, `save.asm`, `ending.asm`, `interior.asm`, `dialogue.asm`, `naming.asm`, `p3_core.asm`, `p3_menu.asm`, `p4_battle.asm`, `p4_ui.asm`, `p5_world.asm`, `p5_map.asm`, `audio.asm`, `p7_story.asm`, `p7_scenes.asm`, `assets.asm`)
- `tools/` — Build-time NES asset extractor (`extract_assets.py`), NES-to-GBC music transpiler (`transpile_music.py`), and PyBoy verifiers (`verify_m1.py`–`verify_m8c.py`, `verify_p1.py`–`verify_p8.py`)
- `build/` — Generated 2bpp/map/music assets, object files, `ff2gbc.gbc`, symbols, and verification screenshots (git-ignored)
- `PROGRESS.md` — Complete milestone checklist, hardware budgets, and decoded NES ROM map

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
- [x] **P8** – Hardware Polish, Timing/Audio Audits, Pure-Joypad Playtest, 51-Screen Visual Sweep & Release Packaging (`v1.0.0`)
