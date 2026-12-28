# Final Fantasy II GBC — Verification Coverage Map

> Maintained for independent spot-checking by Dorothy and milestone playtesting by Eric. Every count includes its denominator.

## Summary by Subsystem

| Subsystem | Verified / Total | Coverage | Verifier Suite(s) | Notes |
| :--- | :---: | :---: | :--- | :--- |
| **NES Interior Map Headers & RLE Rooms** | 128/128 headers, 160/160 rooms | 100.0% | `verify_coverage.py`, `verify_p1.py` | All 128 Bank 0 headers + 160 Bank 4/5 RLE rooms byte-exact vs NES; live WRAM2 32×32 expansion verified on Altair (`$05`), Bank 5 (`$04`), Semitt Falls (`$2F`) |
| **Overworld Entrances** | 22 / 22 | 100.0% | `verify_coverage.py`, `verify_play.py` | Byte-exact vs NES Bank 0 `$8000`/`$B400`; 14/14 foot-reachable + 8/8 canoe/ship/airship-gated |
| **Starting Route + Optional Towns (Walk + Enter/Exit)** | 5 / 5 | 100.0% | `verify_play.py`, `verify_gates.py` | Altair `(91,116)`, Gatrea `(78,86)`, Paloom `(111,97)`, Poft `(147,60)`, optional Fynn `(199,122)` |
| **Altair Building Doors & Route Inns** | 10 / 10 | 100.0% | `verify_play.py` | All 7/7 Altair buildings + Gatrea/Paloom/Poft Inns; exact return tile facing South + working `STATE_SHOP` |
| **Shop Counters with Visible NPC Behind `$0F` Counter** | 12 / 12 | 100.0% | `verify_shops.py`, `verify_parity.py` | All 12 shop/inn/sanctuary/pub NPCs verified in OAM (`>=8` sprites w/ player) + WRAM2 `$0F` counter directly in front of NPC + screenshots |
| **Per-Town Per-Shop NES Inventories, Prices & Zero Garbage Tiles** | 17 / 17 | 100.0% | `verify_shops.py`, `verify_parity.py` | Extracted from NES Bank 14 `$860D/$8000` + Bank 10 `$8200`; Buy, Insufficient Gil, half-price Sell, Rest-only Inns, Sanctuary + strict garbage-tile detector (`0` invalid tiles) |
| **Overworld Tiles Passability & Reachable Region vs NES** | 65,536 / 65,536 (15,301 BFS) | 100.0% | `verify_shops.py`, `verify_parity.py`, `verify_overworld_exact.py` | `0/65,536` bit-0 mismatches vs NES Bank 0 `$8000`; 32/32 Bank 0 `$8380` BG palette bytes exact; 12/12 Ocean/River tile types 100% blocked on Foot; coastline green+blue & ocean 0-green verified; per-frame legal-terrain invariant enforced |
| **Town Layouts Audited vs NES** | 8 / 8 (12/12 town+interior VRAM) | 100.0% | `verify_shops.py`, `verify_world_parity.py` | Altair, Gatrea, Paloom, Poft, Bafsk, Salamand, Mysidia, Occupied Fynn + 8 interiors (`0` mismatches; `buildings_contact_sheet.png`) |
| **NES Bank 0 `$B500` NPC Placement & Animation** | 78/78 slots (2,808/2,808 B; 399 NES NPCs) | 100.0% | `verify_world_parity.py`, `verify_npc_exact.py` | Byte-exact vs NES Bank 0 `$B500–$BFF7`; Rebel HQ 12/12 NES Slot `$01` NPCs; Sanctuary Priest `(9,15)`; distinct per-NPC townsfolk dialogues; Minwu story-state visibility |
| **Deterministic NES Structural Diff & Per-Tile Collision** | 128/128 maps (131,072/131,072 tiles) | 100.0% | `nes_reference.py`, `verify_nes_diff.py`, `verify_collision_exact.py` | Committed `tests/nes_ref_hashes.json` (128 maps, PRG CRC32 `42095c30`); side-by-side NES vs GBC `nes_vs_gbc_sheet.png`; 0 mismatches |
| **Per-NPC Dialogue, Per-Map Music & Interior Save/Load** | 3/3 Altair NPCs, 4/4 music, 7/7 bldg types | 100.0% | `verify_dialogue_exact.py`, `verify_flow_exact.py` | Distinct Bank 6/10 per-NPC dialogues; Rebel HQ `BGM_CASTLE`, Town `BGM_TOWN`, Dungeon `BGM_DUNGEON`; SRAM v2 save/load inside Town, Rebel HQ, Shop, Inn, Sanctuary, Pub, Dungeon |
| **4-Direction Walk Animation (Existing NES Sprites)** | 12 / 12 (4 dirs × 3 contexts) | 100.0% | `verify_world_parity.py` | Overworld, Altair Town (`$05`), Rebel HQ (`$5E`); existing NES Bank 2 sprites (`512/512 B` byte-exact); OAM/scanline budget proven (`walk_anim_frames_sheet.png`) |
| **Monsters, Weapons, Armors (NES Bank 12)** | 128/128, 62/62, 41/41 | 100.0% | `verify_coverage.py`, `verify_p3.py`, `verify_p4.py` | Exact NES Bank 12 sizes & formulas verified |
| **Spells (P3 Learn + P4 Battle DB)** | 48 / 48 | 100.0% | `verify_coverage.py`, `verify_p4.py` | All 48 spells learnable in P3 & modeled in `P4SpellDB` |
| **Keywords & Key Items** | 16/16, 16/16 | 100.0% | `verify_coverage.py`, `verify_p2.py`, `verify_p7.py` | Full 16-bit keyword & key item tables + refusal/gate checks |
| **Persistent Chests** | 64 / 64 | 100.0% | `verify_coverage.py`, `verify_p7.py` | All 64 chest bits verified (`first open=0`, `revisit=ALREADY_DONE`) |
| **Text & Dialogue Completeness** | 190 / 190 | 100.0% | `verify_text.py`, `verify_play.py` | 10/10 multi-page town dialogues, 9/9 P2 DTE (Banks 6/10/13), 171/171 UI/story strings + rendered `_SCRN1` tile-compare |
| **Vehicles, Guests, Battle Backdrops** | 5/5, 6/6, 6/6 | 100.0% | `verify_p5.py`, `verify_p7.py`, `verify_p8.py` | Canoe/Ship/Snowcraft/Chocobo/Airship; Minwu→Leon; 6 full-height NES backdrops |
| **Music & SFX Parity** | 30/30 tracks, 14/14 SFX | 100.0% | `verify_p6.py`, `verify_gates.py` | 4,376/4,376 notes, 90/90 loops, max `11.02` cents pitch delta (C3..C7), WAV previews in `build/audio/` |
| **New Game → Emperor Final & Ending Bot** | 15 / 15 segments | 100.0% | `verify_gates.py`, `verify_p7.py` | Full documented route from Title/Naming through Emperor Final & Ending + Fight/Flee & keyword branches |
| **Live Beat-by-Beat Story Progression & Gating** | 16 / 16 beats | 100.0% | `verify_progression.py` | All 16 NES beats (`docs/PROGRESSION.md`) wired to live interior NPCs/bosses/transports; both sides of every gate tested + auto-Canoe + Paloom Ferry + 4-stage overworld BFS |
| **Human-Flow Joypad-Only End-to-End & Contact Sheet** | 7 / 7 stages (8-shot sheet) | 100.0% | `verify_human_flow.py` | Cold start START-only naming (`Firion/Maria/Guy/Leon`), 4 Black Knights, Rebel HQ wake (Leon absent), START/B/A menu integrity, Hilda Wild Rose, continuous-hold Altair exit → North Bridge `(92,111)` |
| **Save Migration (`v1.0.7` & `0b8e98b` SRAM)** | 2 / 2 | 100.0% | `verify_gates.py`, `verify_parity.py` | Loads genuine `tests/fixtures/v1.0.7_save.ram` & `tests/fixtures/0b8e98b_save.ram` intact |
| **Fuzz Stability (Random Joypad)** | 400,000 / 400,000 frames | 100.0% | `verify_fuzz.py` | 100k × 4 states (`Title/Naming`, `Overworld`, `Town/Interior`, `Battle/Menu`), 0 crashes/softlocks |
| **Emulator & Hardware Gates** | 3 / 4 | 75.0% | `verify_p8.py`, `verify_gates.py` | **PyBoy 2.4.1**: PASS; **mGBA 0.10.5**: PASS (0 warnings); **SameBoy v1.0.5 headless**: PASS (0 warnings/errors); **Real GBC hardware**: NOT YET TESTED |

## Spot-Check Log
- Pending Dorothy's independent spot-check of Phase 1 (`98c0f0c`), Phase 2 (`2b6a9cc`), and this coverage/SameBoy/NES-differential expansion.
