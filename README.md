# Final Fantasy II (NES) — Game Boy Color Port WORK IN PROGRESS NOT GA

A native Game Boy Color (CGB-only) port of **Final Fantasy II (NES)** built in SM83 assembly with RGBDS, extracting graphics, maps, tables, and text directly at build time from the user-supplied NES ROM.

## Target Hardware Specs
- **Cartridge:** 512 KB ROM (`32 × 16 KB` banks), **MBC3 + RAM + BATTERY** (`$13`), **32 KB SRAM** (`$03`)
- **Mode:** **CGB-only** (`$0143 = $C0`), double-speed CPU (`8.388 MHz`), dual VRAM banks, 8 BG + 8 OBJ RGB555 palettes

## Prerequisites
- **RGBDS** (`rgbasm`, `rgblink`, `rgbfix`, `rgbgfx`) — e.g. `brew install rgbds`
- **Python 3** with `pyboy` and `Pillow` (for asset extraction and automated emulator verification)
- **Source ROM** placed in the project root (not included in this repository):
  - `Final Fantasy II (English v2.2b)[Restored v1.0d].nes` (`262,160` bytes, PRG CRC32 `42095c30`)

## Build & Verify
```sh
# Extract assets from the NES ROM and assemble build/ff2gbc.gbc
make

# Run automated PyBoy verification tests & generate screenshots
make test-m1   # Boot, CGB double-speed, Title Screen & menu cursor
make test-m2   # Overworld movement, scrolling, collision, Altair entrance

# Clean generated files
make clean
```

## Project Layout
- `src/` — SM83 assembly source (`header.asm`, `main.asm`, `title.asm`, `overworld.asm`, `assets.asm`)
- `tools/` — Build-time NES asset extractor (`extract_assets.py`) and PyBoy milestone verifiers (`verify_m1.py`, `verify_m2.py`)
- `build/` — Generated 2bpp/map assets, object files, `ff2gbc.gbc`, symbols, and verification screenshots (git-ignored)
- `PROGRESS.md` — Living milestone checklist and decoded NES ROM map

## Milestone Progress
See [PROGRESS.md](PROGRESS.md) for detailed status and decoded ROM offsets.

- [x] **M0** – Toolchain, ROM map & initial asset extractor
- [x] **M1** – Boot & Title Screen (512 KB MBC3 CGB-only, double-speed, verified in PyBoy)
- [x] **M2** – Overworld Movement (256×256 world map, smooth 160×144 scrolling, collision, Altair entrance)
- [x] **M3** – Town Exploration & Keyword Dialogue (Altair interior + Ask / Learn / Memorize)
- [x] **M4** – One Complete Battle & Use-Based Stat Growth
- [x] **M5** – Save / Load (Battery SRAM, verified across cold reboot)
- [x] **M6** – Full Menus & Shops (Party Menu, Field Magic, Equip, Status, Row/Order, Altair Inn & Shop)
- [x] **M7** – Music & SFX (4-channel GBC APU driver: Prelude, Overworld, Town, Battle, Victory + 6 SFX)
- [ ] **M8** – Full Game Content & Story Scripting
