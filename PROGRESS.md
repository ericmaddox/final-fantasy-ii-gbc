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
- **Bank 04–05 (`0x10000–0x17FFF`)**: Interior RLE maps (96 maps in Bank 4, 64 in Bank 5)
- **Bank 06 (`0x18000–0x1BFFF`)**: English dialogue pointer table (`$8000`, 256 entries) + DTE-compressed dialogue (`Dlg 01` = Hilda Wild Rose password, `Dlg 02` = Wild Rose explanation, `Dlg 05` = Minwu)
- **Bank 07 (`0x1C000–0x1FFFF`)**: Monster / battle graphics
- **Bank 10 (`0x28000–0x2BFFF`)**: Keyword & name token table (`0x2ADAB`: `Hilda`, `Emperor`, `Wild Rose`, `Mythril`, `Dreadnought`, `Palamecia`, `Airship`, ...)
- **Bank 15 (`0x3C000–0x3FFFF`)**: Split DTE lookup table (`0x3EEE3` char1, `0x3EF16` char2, 51 pairs for bytes `$3C..$6E`)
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
- [x] **M3 – Town Exploration & Keyword Dialogue**: Altair interior (`src/town.asm`, Bank 8) with Bank 3 town tiles, Bank 2 NPC sprites (Princess Hilda, Rebel Guard, Minwu), GBC Window-layer FF2 dialogue box, Bank 6/10/15 DTE text decoder, working **Talk / Ask / Learn** keyword system (`Wild Rose` -> `wLearnedKeywords=$01`, Rebel Guard Ask -> `wStoryFlags=$01`), and seamless Overworld <-> Altair transitions, verified in PyBoy (`build/m3_altair_town.png`, `build/m3_learn_keyword.png`, `build/m3_ask_keyword.png`)
- [x] **M4 – One Complete Battle**: 160×144 battle UI (`src/battle.asm`, Bank 9) with Bank 7 Leg Eater 32×32 BG sprite + 4 Bank 2 party OBJ sprites (Firion/Maria/Guy/Leon stepping forward when active), Fight/Magic/Item/Flee commands, enemy counter-attack, live 4-char HP display, +35 Gil reward, and authentic **FF2 use-based stat growth** (`STR`, `INT`, `MaxMP`, `MaxHP`, `VIT`, `WeaponXP`, `MagicXP`), verified end-to-end in PyBoy (`build/m4_battle_start.png`, `build/m4_battle_action.png`, `build/m4_battle_victory.png`)
- [x] **M5 – Save / Load (Battery SRAM)**: MBC3 SRAM Bank 0 (`$A000–$A07F`) serialization (`src/save.asm`) with `"FF2G"` header, 2-byte additive+XOR checksum, strict SRAM lock/unlock, Overworld **Start** quick-save, and Title Screen **Continue** restore; verified across full cold reboot in PyBoy (`build/m5_loaded_overworld.png`, `build/m5_loaded_battle.png`)
- [x] **M6 – Full Menus & Shops**: 160×144 FF2 Party Menu (`src/menu.asm`, Bank 10: Item, field Magic Cure, L/R Equip, Status, Front/Back Order, Save, Gil/Potions footer) + Altair Inn & Shop (Inn Rest 15G, Potion 20G, BroadSwd 50G), verified end-to-end in PyBoy (`build/m6_menu_main.png`, `build/m6_menu_status.png`, `build/m6_altair_shop.png`)
- [x] **M7 – Music & SFX**: 4-channel GBC APU driver (`src/audio.asm`, Bank 11 + interrupt-safe Bank 0 trampolines): CH1/CH2 Pulse melody & harmony, CH3 NES-style 4-bit Triangle Wave bass, CH4 Noise SFX; 5 looping tracks (`Title Prelude`, `Overworld`, `Altair Town`, `Battle`, `Victory Fanfare`) + 6 SFX (`Cursor`, `Confirm`, `Hit`, `Magic`, `Save`, `Keyword`), verified in PyBoy (`NR52=$F7`, `tools/verify_m7.py`)
- [x] **M8 – Full Game Content & Event Scripting**:
  - [x] **M8a – Vehicles, Multi-Town Exploration & Enemy Variety**: Canoe/Ship/Airship sprites (Bank 2) with authentic Bank 0 `OwMetaProp0` vehicle traversal bits, multi-town support (Altair, Gatrea/`Mythril`, Paloom/`Dreadnought`, Poft/Cid `Airship`), 3-enemy variety (Leg Eater, Hornet, Goblin) + 20-step random encounters, verified in PyBoy (`build/m8a_airship.png`, `build/m8a_gatrea_mythril.png`, `build/m8a_hornet_battle.png`)
  - [x] **M8b – Multi-Floor Dungeons, Chests & Boss Battle**: Dungeon engine (`src/dungeon.asm`, Bank 12) entered from any Overworld cave/dungeon (`prop1 >= 5`), B1F cavern with persistent SRAM-backed Treasure Chests (`+100 Gil`, `Mythril Swd`), Stairs Down/Up to B2F Boss Chamber, moody `BGM_DUNGEON`, and Imperial Sergeant Boss (`80 HP`, crimson/gold Pal 2, `+150 Gil`, `STORYF_BOSS_DEFEATED`), verified in PyBoy (`build/m8b_dungeon_b1f.png`, `build/m8b_dungeon_b2f.png`, `build/m8b_boss_battle.png`)
  - [x] **M8c – Pandaemonium, Emperor Final Boss & Ending/Credits**: Pandaemonium (`Map ID $15` at `(107, 43)`) B2F Emperor Final Boss (`120 HP`, royal violet/gold Pal 3, `STORYF_EMPEROR_DEFEATED`), automatic transition to Ending & Credits (`src/ending.asm`, Bank 13) over Prelude reprise, and clean return to Title Screen, verified in PyBoy (`build/m8c_emperor_battle.png`, `build/m8c_ending.png`)

## Build & Verify
```sh
make          # Extract assets from NES ROM and assemble build/ff2gbc.gbc
make test-m1  # Run PyBoy M1 verification & capture screenshot
```
