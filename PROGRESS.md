# Final Fantasy II (NES) -> Game Boy Color Port Progress

## Source ROM
- **File:** `Final Fantasy II (English v2.2b)[Restored v1.0d].nes`
- **Size:** 262,160 bytes (`0x40010` = 16-byte iNES header + 256 KB PRG-ROM)
- **Mapper:** Mapper 1 (MMC1 / SNROM), 16×16 KB PRG, 8 KB CHR-RAM, Battery SRAM
- **PRG CRC32:** `42095c30` | **File CRC32:** `27a69ae7`

## Target Hardware & 1:1 Hardware Budgets
- **Cartridge:** 512 KB ROM (32 × 16 KB banks), **MBC3 + RAM + BATTERY** (`$13`), **32 KB SRAM** (`$03`), **CGB-only** (`$C0`), Double-Speed CPU (`8.388 MHz`)
- **Toolchain:** RGBDS (`rgbasm`, `rgblink`, `rgbfix`) + Python 3 asset extractor + PyBoy automated verification

### 1. OAM Sprite Budget (40 total sprites, 10 per scanline)
- **Overworld:** 4 OBJs player/vehicle + up to 8 OBJs docked vehicles + 1 OBJ cursor = ≤ 13 OBJs (max 4/scanline).
- **Town / Dungeon:** 4 OBJs player + 1 OBJ dialogue cursor + up to 8 visible 16×16 NPCs (32 OBJs) = 37/40 OBJs. **Crowded towns:** off-screen NPCs are viewport-culled before OAM write; when >5 NPCs (10 OBJs) share a scanline band, per-frame round-robin OAM slot rotation cycles sprite priority so sprites flicker cleanly instead of permanently disappearing.
- **Battle:** Enemies render on the **BG layer** (0 OBJs). The 4 party members are stacked vertically on the right (`2 OBJs/scanline` max) + up to 4 OBJs active weapon/spell FX + 2 OBJs cursors = **22 OBJs total, max 6–8 per scanline** (strictly within the 10/scanline hardware limit).
- **Menus / Title:** 1–4 OBJs (cursors / mini-icons); portraits render on BG.

### 2. VRAM Tile Budget (384 tiles per VRAM bank = 768 tiles across VBK 0 + VBK 1)
- **Overworld:** `VBK 0 $8000–$8FFF` = 256 NES Overworld BG tiles (1:1); `VBK 0 $9000–$956F` = 87 font/window tiles; `VBK 1 $8000–$81FF` = 32 OBJ tiles (Firion + Canoe/Ship/Airship/Snowcraft/Chocobo).
- **Town / Dungeon (unified for Altair, Fynn, Semitt Falls, Pandaemonium):**
  - `VBK 0 $8000–$856F` (`$00–$56`, 87 tiles): Menu/Dialogue Font + 8 FF2 Window Borders (Window Layer `_SCRN1`).
  - `VBK 0 $8800–$8FFF` (`$80–$FF`, 128 tiles): Active Interior Tileset from NES Bank 3 (each NES interior tileset is 64–128 tiles, fitting cleanly with zero overlap).
  - `VBK 1 $8000–$87FF` (`$00–$7F`, 128 OBJ tiles): Firion (16) + up to 6 distinct 16-tile NPC sprite sheets (96) + cursor/FX (16).
- **Battle:** `VBK 0 $8000–$856F` (87 font/window tiles) + `VBK 0 $8800–$97FF` (up to 192 BG tiles for enemy formation sprites + battle backdrop); `VBK 1 $8000–$85FF` (96 OBJ tiles: 4 party members + weapon/spell FX + cursors).
- **Menus / Title:** `VBK 0` ≤ 180 tiles (font, borders, item/spell icons, portraits, title serif); `VBK 1` ≤ 16 OBJ tiles.

### 3. Palette Strategy (8 BG + 8 OBJ RGB555 Palettes)
- **Overworld:** BG `0–3` = 4 NES Overworld palettes (Grass/Towns, Desert/Caves, Ocean/Snow, Forests); BG `4` = FF2 Blue UI Window; BG `5–7` = dynamic world landmarks (Cyclone/Palamecia). OBJ `0` = Firion, OBJ `1–3` = Vehicles.
- **Town / Dungeon:** BG `0` = FF2 Blue Dialogue/Window (fixed for `_SCRN1`); BG `1–4` = 4 NES Interior Map palettes (`NES attr 0..3 -> CGB BGPAL 1..4`); BG `5–7` = Chest/Torch/Crystal accents. OBJ `0` = Firion, OBJ `1–6` = distinct NPC/Boss palettes, OBJ `7` = White Cursor.
- **Battle:** BG `0` = FF2 Blue Battle Windows; BG `1–4` = up to 4 simultaneous enemy palettes; BG `5–6` = battle backdrop; OBJ `0–3` = 4 individual party member palettes; OBJ `4–6` = elemental/spell FX; OBJ `7` = Cursors.
- **Menus / Title:** BG `0` = FF2 Blue Window, BG `1–3` = Title accents, BG `4–7` = Character Portraits.

### 4. WRAM Bank Map (`SVBK`, 8 × 4 KB = 32 KB)
- `WRAM0 ($C000–$CFFF)`: Shadow OAM, core state, full 1:1 `wParty`, inventory, key items, keywords, 256-chest & story flags, audio state.
- `WRAM1 ($D000–$DFFF)`: Stack (`$DFFF` down) + VBlank transfer buffers.
- `WRAM2 ($D000–$DFFF)`: Active decompressed NES interior map (`16×16` to `64×64`, up to 4 KB) — keeps all 160 maps RLE-compressed in ~2 ROM banks.
- `WRAM3 ($D000–$DFFF)`: Active battle state (8 enemy structs, turn queue, buffs/statuses, growth counters).
- `WRAM4 ($D000–$DFFF)`: Active room NPCs (16 × 16 B) + 1,024-byte runtime dialogue pagination buffer.

### 5. Explicit 1:1 Design Decisions
- **Dialogue Strategy:** Keep FF2's DTE-compressed English dialogue in ROM (~16 KB = 1 bank) and **expand at runtime into WRAM4 (`$D000–$D3FF`, 1,024-byte pagination buffer)** wrapped to 18 chars/line (holds ~18 full 3×18 GBC pages per conversation).
- **Encounter Step Counter & RNG (for P5):** Extract FF2 NES's exact 256-byte RNG permutation table and per-tile/zone encounter rates (64×64 overworld encounter grid + per-dungeon-floor danger rates). Seed `wRngIndex` deterministically on boot for reproducible PyBoy tests while advancing per-frame/step in normal play.
- **SRAM v2 Invalidation (accepted):** Upgrading `SRAM_VERSION` from `$01` → `$02` in P3 (3 × 1 KB save slots for full 1:1 structs) intentionally invalidates M5 v1 test saves; old v1 `.ram` files are rejected cleanly and not treated as regressions.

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

## 1:1 Parity Phases (P1–P8)
- [x] **P1 – Full 1:1 NES Interior Map Engine (Checkpoints 1 & 2 Complete)**:
  - **Checkpoint 1**: Extracted all 160 raw RLE NES interior rooms (NES Banks 4 & 5 → GBC Banks 14 & 15), Bank 0 tables, and interrupt-safe `DecompressNESRoomToWRAM2` into CGB WRAM Bank 2.
  - **Checkpoint 2**: Implemented full 2-level **16×16 super-metatile → 32×32 metatile** expansion (`Bank 0 $8400–$8BFF`, `$9D52`, `$9E3B`, `$9F06/$9F0F` overrides, `$9DDB` `$39..$3F` door/stair/chest tagging) in WRAM Bank 2 (`$D000–$D8FF`), runtime **4-slice Bank 3 CHR compositor** (`Bank 15 $E528`) from full 16 KB `NESInteriorBank3CHR` in Bank 17, real **NES 2C02 → RGB555 interior palette LUTs** (`Bank 0 $8E00/$8E80/$8F00`), smooth 32×32 scrolling (`SCX`/`SCY` + VBlank edge-strip streaming), authentic `$8B00` collision, and `$A000`/`$B000`/`$B100`/`$B4C0` door/stair/overworld-exit warps.
  - **Verified in PyBoy (`make test-all`, 11/11 suites, 0 warnings)**: 256/256 raw + 1,024/1,024 expanded WRAM2 byte-exact match on Altair (`$05`), Map `$04` (Bank 5 cross-bank), and Semitt Falls B1F (`$2F`); walking collision tests (trees, buildings, walls, water, cavern walls, roads); ALL 7/7 Altair doors + ALL 2/2 Semitt Falls B1F warps (door + stairs) verified to exact NES destination Map ID & `(X, Y)`; clean Overworld exits to exact NES `(91, 116)` and `(171, 52)` (`build/p1_nes_altair.png`, `build/p1_nes_semitt.png`).
- [x] **P2 – Full NES Dialogue, Runtime DTE, Keywords, Key Items & Naming Screen**:
  - Implemented runtime NES DTE + Bank 10 token (`$EF..$FE`, `$01`, `$2F`, `$EB`) + custom party name (`$10..$13 $02`) + contraction (`$DE..$E4`) expander into **WRAM Bank 4 (`$D000–$D3FF`, 1 KB buffer)** (`src/dialogue.asm`, Bank 18) with **18-char/line word-wrapped pagination** (3 lines/page + `...` prompt, cleanly closing on final page).
  - Implemented full **`Talk / Ask / Item / Leave`** NPC menu with 16-bit keyword & Key Item support, authentic refusal dialogues for unknown keywords and wrong Key Items, and the Altair opening flow in real NES interiors (`Map $05` Altair → `Map $5E` Rebel HQ: Hilda → `Wild Rose` → Guard → `Scott's Ring` → Hilda → **Minwu joins party slot 3**).
  - Implemented **4-Character Naming Screen** (`src/naming.asm`, Bank 19, `STATE_NAMING = 10`) storing custom names in `wPartyNames` (4 × 8 B) and substituting them live via `$10..$13 $02`.
  - **Verified in PyBoy (`make test-all`, 12/12 suites, 0 warnings)**: 6/6 byte-exact runtime DTE expansions in WRAM4 across **NES Banks 6, 10, and 13**; full Altair opening flow walked with D-pad/A/B; refusal checks; 3-page pagination; 4-char naming (`Ace`, `Bia`, `Cid`, `Dan`) + live `$10 $02` substitution (`build/p2_hilda_wildrose.png`, `build/p2_guard_ring.png`, `build/p2_minwu_joins.png`, `build/p2_pagination.png`, `build/p2_naming.png`).
- [x] **P3 – Full 1:1 Party, Inventory, Equipment, 16-Spell Magic & 3-Slot SRAM v2**:
  - **Party & Guest System (`src/p3_core.asm`, Bank 20; WRAM Bank 3 `$D000–$D3FF` 1 KB canonical state)**: 4 active slots + guest slot handling (all 9 NES Bank 0 `$8F80` 128B-strided character records extracted: Firion, Maria, Guy, Minwu, Josef, Gordon, Leila, Ricard, Leon), exact NES HP/MP/STR/AGI/STA/INT/SPI/MAG/ATK/DEF/EVA% + weapon/shield & spell skill level/XP slots (growth hooks stubbed for P4).
  - **Inventory & Equipment**: 32 stackable item slots (`$D180–$D1BF`, max 99), Key Items separate (`$D1C0–$D1CF`), field consumables (`Potion`, `Hi-Potion`, `Ether`, `Antidote`, `Eye Drops`, `Gold Needle`, `Phoenix`, `Elixir`); 5 equipment slots (`R-Hand`, `L-Hand`, `Head`, `Body`, `Arms`) using extracted NES Bank 12 Weapon/Shield (`$00FE`, 62×9 B) and Armor (`$0004`, 41×6 B) tables with live signed stat deltas, Dual-Wield summing, and Two-Handed Bow auto-unequip.
  - **16-Spell Magic**: 16 spells/character max with levels & XP, learning from Tomes, field casting (`Cure`, `Life`, `Esuna`, `Teleport`, `Warp`) with NES `base_mp * level` deduction and battle-only spell rejection.
  - **3-Slot SRAM v2**: 3 × 1 KB slots in MBC3 SRAM Banks 1–3 (`$A000–$A3FF`), `"FF2V"` v2 header + 2-byte additive/XOR checksum, empty-slot & corrupted-checksum detection (intentionally invalidates M5 v1 format; M5 Bank 0 preserved for zero test regressions).
  - **Navigable Menus (`src/p3_menu.asm`, Bank 21, `STATE_P3_MENU = 11`)**: Main, Status, Item, Equip (with live deltas), Magic, and 3-Slot Save/Load menus navigable via D-pad/A/B.
  - **Verified in PyBoy (`make test-all`, 13/13 suites, 0 warnings)**: `verify_p3.py` verified 4/4 NES Bank 0 party stats, exact Bank 12 equip/unequip/Dual-Wield/2H deltas, inventory stack & consumables, Cure tome learn + field cast + Fire reject, Slot 2 save/mutate/load 1,008/1,008 byte-exact + Slot 0 EMPTY & Slot 1 CORRUPT handling, and menu navigation (`build/p3_status.png`, `build/p3_equip.png`, `build/p3_magic.png`, `build/p3_save_slots.png`).
- [x] **P4 – Full 1:1 Battle Engine & Restored v1.0d Use-Based Growth**:
  - **Enemy Data & 8-Enemy BG Rendering (`src/p4_battle.asm`, Bank 22; `src/p4_ui.asm`, Bank 23; `P4EnemyChr`, Bank 24)**: Extracted NES Bank 12 `$0800` monster table (`p4_nes_monsters.bin`, 128 × 10 B) + Bank 7 monster tiles (`p4_enemy_chr.2bpp`); renders up to **8 enemies on BG (0 OBJs)** + 4 party members on OBJ (`17/22` OBJs total, `<=2` OBJs/scanline verified against hardware OAM `$FE00`).
  - **Combat Mechanics & All 48 Spells**: Deterministic seedable PRNG (`wP4RngSeed`), physical combat with Dual-Wield 2-hit resolution, Critical hits (`2×` ignoring DEF), Back-Row melee/defense halving, and Shield Evasion; full 48-spell table (`P4SpellDB`: damage with INT/SPI scaling, `2×` elemental weakness, `½×` resistance, `½×` AoE multi-target split, healing, buffs/debuffs, instant death/status, Drain/Aspir/Osmose); 11 status effects with Poison HP ticking and Sleep/Paralyze/Confuse expiry.
  - **Restored v1.0d Use-Based Growth, Drops, Flee & Game Over**: Wired directly into P3 WRAM Bank 3 hooks (`P3C_GROWTH_FLG`, `P3C_WPN_XP`, `P3_SPXP_BASE`) with anti-exploit idle/cancel gating; NES Gil + Drop Table rolls adding drops straight into P3 inventory; NES Flee formula; Victory fanfare hook (`BGM_VICTORY`); crimson **GAME OVER** screen on party wipe returning cleanly to `STATE_TITLE`.
  - **Verified in PyBoy (`make test-all`, 14/14 suites, 0 warnings)**: `verify_p4.py` verified exact fixed-seed Normal/Crit/Back-Row/Dual-Wield/Shield-Evade damage, Fire `2×` weakness (74) & Blizzard `½×` resistance (15), AoE Fire `½×` split across 8 enemies (18/140), Poison tick (3 HP) + Sleep expiry, Flee fail/success, Restored growth + Mythril Swd drop hit, OAM budget (`17/22`, `<=2/scanline`), and Game Over -> Title (`build/p4_8enemies.png`, `build/p4_spell.png`, `build/p4_status.png`, `build/p4_victory.png`, `build/p4_gameover.png`).
- [x] **P5 – Authentic Overworld Systems, 256B NES RNG, 64-Zone Encounters, 5 Vehicles, Teleport/Warp & `B+Select` World Map**:
  - **NES 256-Byte RNG Table (`src/p5_world.asm`, Bank 25)**: Extracted exact 256-byte permutation table verbatim from `Bank 15 $F900` (`nes_rng_256.bin`), isolated from `wP4RngSeed` so P4 fixed-seed battle tests have zero drift.
  - **64-Zone Overworld Encounter Grid & Dungeon Danger Rates**: 8×8 overworld domains (`0..63`) with per-zone danger rates and 4-formation tables wired directly into `P4InitFormation`, safe-tile/Airship/Chocobo encounter suppression, and per-floor dungeon danger scaling.
  - **All 5 Vehicles & SRAM v2 Persistence**: Canoe, Ship, Snowcraft, Chocobo, and Airship with authentic Bank 0 `OwMetaProp0` terrain traversal, Airship flat-plains landing restriction (`bit 3`), and docked coordinates persisted in WRAM3/SRAM v2 (`$D1E0–$D1E7`).
  - **Dungeon Floor Stack, Teleport/Warp & Overworld Entrances**: 16-entry floor stack (`Warp` pops 1 floor up; `Teleport` clears stack and exits directly to saved Overworld coordinates); all NES Bank 0 `$B400/$B440/$B480` entrances wired to P1 interior maps.
  - **`B+Select` World Map (`src/p5_map.asm`, Bank 26, `STATE_WORLDMAP = 13`)**: 16×12 downsampled real FF2 overworld (`p5_worldmap.bin`) with scaled player marker OBJ and region label; closes cleanly via `B`.
  - **Verified in PyBoy (`make test-all`, 15/15 suites, 0 warnings)**: `verify_p5.py` verified 256/256 byte-exact RNG table, 20-step deterministic encounter sequence `[(1,1),(5,0),(7,2),(13,0)]`, Domain 26 vs Domain 18 zone boundary, all 5 vehicles + SRAM v2 docking, Warp (B2F→B1F) & Teleport (B2F→Overworld `171,52`), 3 entrance round-trips (Altair, Semitt Falls, Kashuan Keep), and `B+Select` World Map (`build/p5_ship.png`, `build/p5_airship.png`, `build/p5_worldmap.png`, `build/p5_encounter.png`). Also fixed a latent ROMX self-bank-switch bug in `EndingUpdate`/`p4_ui` via Bank 0 `ReturnToTitleScreen`.
- [x] **P6 – 1:1 NES Music & SFX Transpiler**:
  - **NES-to-GBC Music Transpiler (`tools/transpile_music.py`)**: Parsed all **30/30** non-empty FF2 NES tracks from `Bank 13 $9E0D` (`$9E4B–$BDFF`, 5-byte `$F6` timbre headers, `$F0..$F5` octaves, `$E0` tempo, `$00..$BF` note pitch/duration, `$C0..$CF` rests, `$D0..$DF` ties, `$FE <lo> <hi>` loop points, `$FF` one-shot ends) into `build/assets/p6_music_data.inc` (`4,376` notes, `11,144` bytes) with exact 72-note concert-pitch GBC Pulse & Wave period LUTs.
  - **Upgraded GBC 4-Channel APU Driver (`src/audio.asm`, Bank 11)**: Replaced all M7 placeholder tracks with all 30 transpiled NES tracks mapped across all 15 game contexts (`BGM_TITLE`..`BGM_GAMEOVER`), click-free GBC DAC rest handling (`NRx2=$08`), `wPriorBGM` + `RestorePriorBGM` resume after Victory Fanfare, and all **14 SFX** (`SFX_CURSOR`..`SFX_GROWTH`) on CH4 Noise without corrupting CH1–CH3 music state.
  - **Verified in PyBoy (`make test-all`, 16/16 suites, 0 warnings)**: `verify_p6.py` audited **30/30** tracks, **4,376/4,376** notes, and **90/90** channel loop points in `build/ff2gbc.gbc`; verified live APU register traces (`NR52=$F7` / active CH1–CH3 frequencies) for Title, Battle 1, and Victory Fanfare; verified `Overworld → Battle → Victory → Overworld` + `Game Over` transitions; and verified all **14/14** SFX without corrupting music.
- [x] **P7 – Complete Story Event Scripting (4 Black Knights Intro → Emperor Final & Full Ending)**:
  - **Story Engine (`src/p7_story.asm`, Bank 27; WRAM3/SRAM v2 `$D1F0–$D201`)**: Implemented all 15 main-quest story events in exact NES order: 4 Black Knights unwinnable intro battle (scripted survival at 1 HP, NOT Game Over) → Altair wake-up → Hilda `Wild Rose` → Rebel HQ `Scott's Ring` (gated) → Minwu joins Slot 3 (gated) → Semitt Falls Mythril (Minwu→Josef) → Snow Cavern Goddess's Bell (Josef→Gordon) → Kashuan Keep Sunfire (gated by Bell) → Dreadnought spawn & destruction (gated by Sunfire, Gordon→Leila) → Deist Wyvern & Crystal Rod (Leila→Ricard) → Mysidia Ultima Tome (gated by Crystal Rod) + Cid Airship unlock → Cyclone spawn & Emperor 1 (Cyclone cleared, Fynn liberated, Ricard→Leon) → Pandaemonium Emperor Final (multi-phase AI) → Full Ending & Credits (`BGM_ENDING`, NES Track 27) → clean return to Title Screen.
  - **Persistent World State & 64-Bit Chests**: All story flags, world state flags (Dreadnought active/removed, Cyclone active/cleared, Airship unlocked, Fynn liberated), keywords, key items, active guest ID, boss phase, and 64 persistent chest bits (`$D1F8–$D1FF`, preventing duplicate key items on revisit) live inside WRAM3 (`$D000–$D3FF`) and persist automatically across 3-slot SRAM v2 save/load.
  - **Story Scenes (`src/p7_scenes.asm`, Bank 28, `STATE_P7_SCENE = 14`)**: Dedicated scene renderer for 4 Black Knights 2×2 intro, Dreadnought destruction, Cyclone throne, Emperor Final Phase, and Ending/Credits.
  - **Verified in PyBoy (`make test-all`, 17/17 suites, 0 warnings)**: `verify_p7.py` verified **10/10** main-quest checkpoints including 4 gate checks (Wild Rose, Scott's Ring, Sunfire, Crystal Rod refused without prerequisite & accepted with it), all 6 guest swaps (`Minwu→Josef→Gordon→Leila→Ricard→Leon`) with exact NES Bank 0 MaxHP, mid-quest SRAM v2 save/mutate/load (**1,008/1,008** bytes identical), persistent chest revisit rejection (`ALREADY_DONE`), world state toggles, multi-phase Emperor Final, and Ending → Title Screen (`build/p7_black_knights.png`, `build/p7_dreadnought.png`, `build/p7_cyclone.png`, `build/p7_emperor_final.png`, `build/p7_ending.png`).
- [x] **P8 – Hardware Polish, Playtesting & Release Packaging (`v1.0.0`)**:
  - **Strict Hardware & Header Audit**: Static audit confirmed `14/14` LCD-OFF writes VBlank-gated, `0` active-display `_OAMRAM` writes, HRAM-only OAM DMA, valid CGB double-speed `KEY1` switch, and valid cartridge header/checksums (`512 KB`, CGB-only `$C0`, MBC3+RAM+BATTERY `$13`, `32 KB` SRAM `$03`). SameBoy and mGBA were not installed on the build host (documented honestly in `README.md`).
  - **Frame Budget & Timing Audit (`wP8LastEndLY` hardware scanline telemetry)**: Overworld scrolling `max 18/154` lines (`1.96/16.74 ms`, `11.7%`), Altair Town + NPCs `max 4/154` lines (`0.43 ms`, `2.6%`), Dialogue Pagination `max 4/154` lines (`0.43 ms`, `2.6%`), 8-Enemy Battle `max 4/154` lines (`0.43 ms`, `2.6%`); **0 dropped frames** across all scenes.
  - **Audio APU & Envelope Audit**: All `30/30` transpiled NES tracks active on APU with `0` DAC-off click writes; all `14/14` SFX clean on CH4 without corrupting CH1–CH3 music (headless host: live speaker listening deferred to human playtest).
  - **Pure-Joypad End-to-End Playtest (ZERO State Injection)**: Walked `7/7` beats alive from cold boot using joypad input only (`New Game → Altair Wild Rose/Guard → Gatrea Mythril → Paloom Dreadnought → Overworld Battle + Menu + Save → Dungeon B1F Chest + B2F Sergeant Boss → Pandaemonium Emperor Final → Ending → Title Screen`).
  - **Visual Polish Sweep**: `51/51` screenshots verified (`160×144`, non-blank, multi-color palettes); caught and fixed `m2_altair_gate.png` being captured on the 1-frame LCD-OFF transition.
  - **Final ROM Hashes (`build/ff2gbc.gbc`, `v1.0.6` text accuracy release)**: CRC32 `A85B70ED`, SHA-1 `a061d5b9714ecd193c3ecd94b9019f9d45e5179a`, SHA-256 `369c5330da91c284b449d918e7bf2c8716f3200420836271b97e2d3fbd974f0a`. Fixed 4 truncated town dialogues (`DlgMinwuInfo`, `DlgHildaAskWR`, `DlgGatreaInfo`, `DlgPaloomInfo`) via full multi-page word-wrapped pagination in `src/town.asm` + `extract_assets.py`, added missing `$E1`/`$E2` contractions in `src/dialogue.asm`, and added `tools/verify_text.py` (`190/190` strings verified, `19/19` suites in `make test-all`). Tagged `v1.0.6`.

- [x] **Unreleased Gate Hardening (Phases 1–3, Commits `98c0f0c`, `2b6a9cc`, `0b8e98b`, No Tag Yet)**:
  - Fixed all 6 `v1.0.7` playtest defects (`D-01`..`D-06` in `docs/DEFECTS.md`), built & wired **SameBoy v1.0.5 headless** (`0` warnings/errors), expanded coverage sweep (`verify_coverage.py`, `docs/COVERAGE.md`), added `v1.0.7` SRAM migration (`tests/fixtures/v1.0.7_save.ram`) + forward fixture (`tests/fixtures/0b8e98b_save.ram`), `400,000`-frame fuzz pass (`verify_fuzz.py`), and `15/15` New Game → Emperor Final & Ending bot (`23/23` suites in `~50s`). Current build ROM: CRC32 `DAD3C06D`, SHA-1 `4f19174cf4438d75ca628a407fc017ec122ca489`.

## Adopted 1:1 Verification Gates (Binding Process Standard)
1. **State-matched differential checkpoints:** Match NES vs GBC by game state (same town, same tile, same dialogue page), never raw frame counts; document RNG seeding or encounter suppression per route segment.
2. **Structural visual equivalence:** Compare layout, rendered text content, sprite positions, and entity counts via reusable per-screen rules in the harness; intentional GBC palette/resolution differences are not defects.
3. **Rendered audio parity:** Compare rendered note onset, pitch, and duration for all 30 tracks and 14 SFX against NES renders, ahead of human listening sign-off.
4. **Release-to-release save migration:** Every release loads the previous release's SRAM fixture (starting from `v1.0.7`) and asserts party, inventory, position, and flags remain intact.
5. **Performance budget asserts:** Enforce frame-time / dropped-frame budgets across towns, battles, and overworld in PyBoy and mGBA.
6. **Fuzz pass:** Run 100,000 random-input frames per major state; assert no crash, no softlock, and valid state invariants throughout.
7. **Playthrough bot + branch checks:** Verify optional towns/content, flee vs fight, keyword order variations, and guest swap timing with documented routes for fast failure localization.
8. **Coverage map & defect ledger:** Maintain `docs/COVERAGE.md` (with denominators, independently spot-checked by Dorothy) and `docs/DEFECTS.md`.
9. **SameBoy in the gate & hardware honesty:** Include SameBoy in the verification gate (or report headless build status plainly with build-from-source options); state real-hardware status plainly in every report until tested on a flash cart.
10. **10-minute `test-all` budget:** Keep full `make test-all` under 10 minutes (tiering `test-fast` / `test-full` or parallelizing as needed).

## Build & Verify
```sh
make          # Extract assets from NES ROM and assemble build/ff2gbc.gbc
make test-all # Run all automated PyBoy + mGBA verification suites
```
