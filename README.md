# Final Fantasy II (NES) — Game Boy Color Port

> **Work in Progress:** This port is under active development and is not yet complete or generally available. Core systems through 1:1 Parity Phase P6 are implemented and verified in PyBoy (`16/16` automated test suites), with full story event scripting (P7) and hardware polish/playtesting (P8) still in progress.

A native Game Boy Color (CGB-only) port of **Final Fantasy II (NES)** built in SM83 assembly with RGBDS, extracting graphics, maps, tables, dialogue, and music directly at build time from a user-supplied NES ROM.

## Target Hardware Specs
- **Cartridge:** 512 KB ROM (`32 × 16 KB` banks), **MBC3 + RAM + BATTERY** (`$13`), **32 KB SRAM** (`$03`)
- **Mode:** **CGB-only** (`$0143 = $C0`), double-speed CPU (`8.388 MHz`), dual VRAM banks, 8 BG + 8 OBJ RGB555 palettes

## Prerequisites
- **RGBDS** (`rgbasm`, `rgblink`, `rgbfix`, `rgbgfx`) — e.g. `brew install rgbds`
- **Python 3** with `pyboy` and `Pillow` (for asset extraction, music transpilation, and automated emulator verification)
- **Source ROM** placed in the project root (not included in this repository, git-ignored):
  - `Final Fantasy II (English v2.2b)[Restored v1.0d].nes` (`262,160` bytes, PRG CRC32 `42095c30`)

## Build & Verify
```sh
# Extract assets, transpile NES music, and assemble build/ff2gbc.gbc
make

# Run all 16 automated PyBoy verification suites (M1–M8c + P1–P6)
make test-all

# Or run individual phase verifiers
make test-p1   # 1:1 NES 32x32 interiors, WRAM2 decompression, walking collision & warps
make test-p2   # Runtime WRAM4 DTE dialogue (3 NES banks), Altair flow, 4-char naming
make test-p3   # 1:1 party, inventory, equipment deltas, 16-spell magic & 3-slot SRAM v2
make test-p4   # 1:1 battle engine, 48 spells, 8-enemy BG formation, Restored growth, Game Over
make test-p5   # 256B NES RNG, 64 encounter zones, 5 vehicles, Warp/Teleport, B+Select World Map
make test-p6   # 30/30 transpiled NES tracks (4,376 notes), APU register traces & 14 SFX

# Clean generated files
make clean
```

## Project Layout
- `src/` — SM83 assembly source:
  - Core & Vertical Slice: `header.asm`, `main.asm`, `title.asm`, `overworld.asm`, `town.asm`, `dungeon.asm`, `battle.asm`, `menu.asm`, `save.asm`, `ending.asm`, `assets.asm`
  - 1:1 Parity Engine (P1–P6): `interior.asm`, `dialogue.asm`, `naming.asm`, `p3_core.asm`, `p3_menu.asm`, `p4_battle.asm`, `p4_ui.asm`, `p5_world.asm`, `p5_map.asm`, `audio.asm`
- `tools/` — Build-time NES asset extractor (`extract_assets.py`), NES-to-GBC music transpiler (`transpile_music.py`), and PyBoy verifiers (`verify_m1.py`–`verify_m8c.py`, `verify_p1.py`–`verify_p6.py`)
- `build/` — Generated 2bpp/map/music assets, object files, `ff2gbc.gbc`, symbols, and verification screenshots (git-ignored)
- `PROGRESS.md` — Living milestone checklist, hardware budgets, and decoded NES ROM map

## Progress
See [PROGRESS.md](PROGRESS.md) for detailed status, hardware budgets, and decoded NES ROM offsets.

### Vertical Slice (M0–M8c)
- [x] **M0–M2** – Toolchain, 512 KB CGB-only Title Screen & 256×256 Overworld movement/scrolling
- [x] **M3–M4** – Altair Keyword Dialogue (`Wild Rose`) & Leg Eater Battle with use-based stat growth
- [x] **M5–M7** – Battery SRAM Save/Load, Party Menu & Altair Inn/Shop, 4-channel GBC APU driver
- [x] **M8a–M8c** – Vehicles, multi-towns, multi-floor dungeon/chests/boss, Pandaemonium Emperor & Ending

### 1:1 NES Parity Phases (P1–P8)
- [x] **P1** – Full 1:1 NES 32×32 Interior Map Engine (160 RLE rooms, runtime Bank 3 CHR compositor, real NES palettes, walking collision & warps)
- [x] **P2** – Full NES Dialogue (runtime DTE → WRAM4 1 KB buffer across 3 NES banks, 18-char pagination, `Talk/Ask/Item/Leave`, Altair opening flow, 4-character Naming Screen)
- [x] **P3** – Full 1:1 Party, Stackable Inventory, Equipment (+ live stat deltas, Dual-Wield, 2H), 16-Spell Magic & 3-Slot SRAM v2
- [x] **P4** – Full 1:1 Battle Engine (8 enemies on BG, all 48 NES spells, Restored v1.0d growth, drops, flee, Game Over)
- [x] **P5** – Authentic Overworld Systems (256B NES RNG, 64 encounter zones, all 5 vehicles, Warp/Teleport floor stack, `B+Select` World Map)
- [x] **P6** – 1:1 NES Music & SFX Transpiler (all 30/30 NES Bank 13 tracks / 4,376 notes + 14 SFX)
- [ ] **P7** – Complete Story Event Scripting (4 Black Knights intro → Emperor & Full Ending)
- [ ] **P8** – Hardware Polish & Playtesting (SameBoy/mGBA strict timing & audio balance audit)
