# Final Fantasy II (NES) -> Game Boy Color Port Progress

## Source ROM
- **File:** `Final Fantasy II (English v2.2b)[Restored v1.0d].nes`
- **Size:** 262,160 bytes (`0x40010` = 16-byte iNES header + 256 KB PRG-ROM)
- **Mapper:** Mapper 1 (MMC1 / SNROM), 16×16 KB PRG, 8 KB CHR-RAM, Battery SRAM
- **PRG CRC32:** `42095c30` | **File CRC32:** `27a69ae7`

## Target Hardware
- **Cartridge:** 512 KB ROM (32 × 16 KB banks), **MBC3 + RAM + BATTERY** (`$13`), **32 KB SRAM** (`$03`), **CGB-only** (`$C0`)
- **Toolchain:** RGBDS (`rgbasm`, `rgblink`, `rgbfix`) + Python 3 asset extractor + PyBoy automated verification

## Discovered NES PRG Offsets (PRG-only, subtract `0x10` from iNES file offset)
- **Bank 00 (`0x00000–0x03FFF`)**:
  - `0x00000–0x000FF`: Overworld metatile properties (128 × 2 bytes: `prop0` bit 0 = foot blocked, bit 7 = entrance; `prop1` = dest map ID)
  - `0x00100–0x002FF`: Overworld metatile 2×2 tile IDs (`TL`, `TR`, `BL`, `BR`, 128 bytes each)
  - `0x00300–0x0037F`: Overworld metatile attributes/palettes (128 bytes)
- **Bank 01 (`0x04000–0x07FFF`)**: 256×256 Overworld map (256 row pointers at `$8000` + RLE-compressed rows, 256/256 decoded)
- **Bank 02 (`0x08000–0x0BFFF`)**:
  - `0x08000–0x08FFF`: Overworld BG tileset (256 tiles, 2bpp NES planar)
  - `0x09000–0x0BFFF`: Overworld vehicles & character/NPC walking sprites (`0x09B00` = Firion 16 tiles)
- **Bank 03 (`0x0C000–0x0FFFF`)**: Town/dungeon BG tilesets (rows 0–15)
- **Bank 07 (`0x1C000–0x1FFFF`)**: Monster / battle graphics
- **Bank 08 (`0x20000–0x23FFF`)**: Overworld / monster graphics
- **Bank 09 (`0x24000–0x27FFF`)**:
  - `0x24000–0x247FF`: Character portraits & UI arrows/cursors
  - `0x24B20–0x24BBF`: Menu font digits `'0'–'9'` (10 tiles, 2bpp NES planar)
  - `0x24BC0–0x24D5F`: Menu font uppercase `'A'–'Z'` (26 tiles)
  - `0x24D60–0x24EFF`: Menu font lowercase `'a'–'z'` (26 tiles)
  - `0x24F00–0x24FBF`: Punctuation (`' , . : - ... ! ? %` etc.)
  - `0x25290–0x2530F`: Window border tiles (8 tiles: TL, T, TR, L, R, BL, B, BR)
  - `0x25E00–0x26FFF`: Party battle sprites (Firion, Maria, Guy, Leon, guests)
  - `0x27000–0x2722F`: Title screen serif font (` `, `A–Z`, `:`, `.`, `(c)`, `1`, `9`, `8`)
  - `0x27800–0x279FF`: Title screen italic `FINAL FANTASY` logo tiles

## Milestones
- [x] **M0 – Toolchain, ROM Map & Asset Extractor**: RGBDS v1.0.4 installed, Bank 9 font/border/title extractor (`tools/extract_assets.py`), 512 KB MBC3+RAM+BATTERY CGB-only ROM skeleton
- [x] **M1 – Boot & Title Screen**: CGB init (double-speed `KEY1=$80`, palettes, VRAM banks, OAM DMA), FF2 Title Screen + New Game / Continue cursor & confirmation, verified in PyBoy (`build/m1_title.png`, `build/m1_cursor_continue.png`, `build/m1_confirmed.png`)
- [x] **M2 – Overworld Movement**: Full 256×256 FF2 overworld decompressed across Banks 4–7 (O(1) lookup), 256 BG tiles in VRAM Bank 0 + Firion 16-tile walking sprite in VRAM Bank 1, smooth 60 FPS scrolling (`SCX`/`SCY` + VBlank edge-strip streaming), Bank 0 collision + Altair town entrance trigger (`wEnteredTown=1`), verified in PyBoy (`build/m2_overworld_start.png`, `build/m2_overworld_moved.png`, `build/m2_altair_gate.png`)
- [ ] **M3 – Town Exploration & Keyword Dialogue**: Altair map, NPCs, dialogue box, Ask/Learn/Memorize keyword flow
- [ ] **M4 – One Complete Battle**: 160×144 battle UI, 1 formation + 4 party members, commands, damage/evasion, use-based stat growth
- [ ] **M5 – Save / Load (Battery SRAM)**: MBC3 SRAM save/load with checksum, verified across cold reboot
- [ ] **M6 – Full Menus & Shops**: Equip L/R, Magic, Items, Status, Row/Order, Shops, 4th-member swaps
- [ ] **M7 – Music & SFX**: NES APU -> GBC APU soundtrack & SFX conversion
- [ ] **M8 – Full Game Content & Event Scripting**: Vehicles, all towns/dungeons, full story scripts, bosses, ending

## Build & Verify
```sh
make          # Extract assets from NES ROM and assemble build/ff2gbc.gbc
make test-m1  # Run PyBoy M1 verification & capture screenshot
```
