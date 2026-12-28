# Final Fantasy II GBC — Verification Coverage Map

> Maintained for independent spot-checking by Dorothy and milestone playtesting by Eric. Every count includes its denominator and distinguishes **data/hash extraction** from **live 1:1 gameplay parity**.

## 1. Data, Table & Structural Extraction Verified (vs. NES ROM `PRG CRC32 42095c30`)

| Subsystem | Verified / Total | Coverage | Verifier Suite(s) | Scope / Honest Limit |
| :--- | :---: | :---: | :--- | :--- |
| **NES Interior Map Headers & RLE Rooms** | 128/128 headers, 160/160 rooms | 100.0% | `verify_coverage.py`, `verify_p1.py` | Byte-exact vs NES Bank 0/4/5; live WRAM2 expansion spot-checked on Altair (`$05`), Bank 5 (`$04`), Semitt Falls (`$2F`) |
| **Deterministic NES Structural Diff & Per-Tile Collision** | 128/128 maps (131,072/131,072 tiles) | 100.0% | `nes_reference.py`, `verify_nes_diff.py`, `verify_collision_exact.py` | Structural hashes committed in `tests/nes_ref_hashes.json`; full 128-map visual CHR/attribute audit still partial |
| **Overworld Tiles Passability & Bank 0 `$8380` Palettes** | 65,536/65,536 (15,301 Foot BFS) | 100.0% | `verify_overworld_exact.py`, `verify_parity.py` | `0/65,536` bit-0 mismatches; 32/32 palette bytes exact; 12/12 water types blocked on Foot; legal-terrain invariant enforced |
| **Overworld Entrances** | 22 / 22 | 100.0% | `verify_coverage.py`, `verify_play.py` | Byte-exact vs NES Bank 0 `$8000`/`$B400`; 14/14 foot-reachable + 8/8 gated |
| **NES Bank 0 `$B500` NPC Placement & Animation** | 78/78 slots (2,808 B; 399 NPCs) | 100.0% | `verify_world_parity.py`, `verify_npc_exact.py` | Byte-exact placement; Rebel HQ 12/12 Slot `$01`; Sanctuary Priest `(9,15)`; Minwu hides after `KEYITEM_CANOE` |
| **Town Layouts Audited vs NES** | 8 / 8 (12/12 VRAM checks) | 100.0% | `verify_shops.py`, `verify_world_parity.py` | Altair, Gatrea, Paloom, Poft, Bafsk, Salamand, Mysidia, Occupied Fynn + 8 interiors |
| **Monsters, Weapons, Armors (NES Bank 12 Tables)** | 128/128, 62/62, 41/41 | 100.0% | `verify_coverage.py` | **Extraction/size check only.** Live battle engine (`src/p4_battle.asm`) still uses a hardcoded 6-monster / 5-formation DB rather than `P4NesMonsters` |
| **Spells (P3 Slot Write + P4 DB Entries)** | 48 / 48 | 100.0% | `verify_coverage.py` | **Slot/DB check only.** Field-casting `P3SpellTable` (`src/p3_core.asm`) only defines IDs `0..8` (now bounds-guarded against reading `P3DefaultNames`, PR #8); live combat formulas are simplified |
| **Music & SFX Data** | 30/30 tracks (4,556/4,556 notes), 14/14 SFX | 100.0% | `verify_p6.py`, `verify_parity.py`, `verify_gates.py` | `transpile_music.py` cap raised to `max_events=4096` (PR #9, yielding 4,556 notes / 11,568 bytes). 3 GBC music channels (CH1–CH3); CH4 is SFX-only (no NES 2A03 DPCM channel or drum track) |
| **Text & Dialogue Strings** | 190 / 190 | 100.0% | `verify_text.py`, `verify_play.py` | Rendered `_SCRN1` tile-compare on extracted subset; townsfolk still share a 7-line `HandleTalk` table (`npc_id 3..9`) |

## 2. Live Gameplay & Verification Suites (With Honest Limits)

| Subsystem | Current Live Parity | Verifier Suite(s) | Notes & Known Limits |
| :--- | :---: | :--- | :--- |
| **Starting Route, Town Doors & Inns** | 5/5 towns, 10/10 doors/inns | `verify_play.py`, `verify_gates.py` | Altair, Gatrea, Paloom, Poft, optional Fynn |
| **Shops (Counters, Inventories & Prices)** | 12/12 counters, 17/17 shops | `verify_shops.py`, `verify_parity.py` | Buy, insufficient Gil, half-price sell, rest-only Inns, Sanctuary; `0` garbage padding tiles |
| **4-Direction Walk Animation (NES Sprites)** | 12/12 (4 dirs × 3 contexts) | `verify_world_parity.py` | Overworld, Altair (`$05`), Rebel HQ (`$5E`); authentic NES Bank 2 sprites (`512/512 B`) |
| **Human-Flow Joypad-Only End-to-End** | 7/7 stages (opening only) | `verify_human_flow.py` | Naming → Black Knights intro → Rebel HQ wake (Leon absent) → START/B/A menu safety → Hilda Wild Rose → Altair exit → North Bridge `(92,111)` |
| **Story Progression & Gating (Beats 1–16)** | **Flag-gated only (no live bosses)** | `verify_progression.py` | `verify_progression.py` teleports into interiors via RAM writes (`place_in_interior_facing_up`) and asserts P7 flags/MaxHP. Story NPCs (`npc_id 32..40`) flip flags directly without launching battles or cutscenes |
| **Keywords & Key Items (Ask / Show Item)** | **16-bit scan + 4-row scroll window** | `verify_p2.py`, `verify_coverage.py` | `OpenAskList`/`OpenItemList` (`src/dialogue.asm`) scan all 16 bits with `ds 16` buffer and 4-row sliding scroll window (PR #11; verified with `>4` entries in `verify_p2.py`). Undefined upper key-item bits stay `Unused`. `HandleAskKeyword`/`HandleShowKeyItem` still only handle Altair Rebel HQ (Hilda/Guard/NPC 3); other NPCs refuse |
| **Battle Engine & Growth Math** | **Simplified slice (Gil sum + real slots fixed)** | `verify_p4.py` | `verify_p4.py` invokes `wP4CmdReq` RPCs with seeded RNG against the GBC port's own formulas — not differential vs. NES combat math. Victory Gil sums all defeated enemies (PR #8) and XP credits actual equipped weapon type & cast spell slot (PR #13). Still uses 5 formations / 6 monsters, unconditional `+1`/`+5` growth, flat `1/32` crit, and no spell-level/armor-interference scaling |
| **Persistent Chests** | 64 / 64 bit flags | `verify_coverage.py`, `verify_p7.py` | Verified via `wP7CmdReq` flag toggling (first open vs. revisit); not live-walked inside dungeons |
| **Per-Map Music & Interior Save/Load** | 5-map BGM list, 7/7 building types | `verify_flow_exact.py` | `InteriorInit` maps 5 specific interiors including `BGM_CASTLE`, `BGM_TOWN`, and `BGM_CAVE` (PR #12; not yet full 128-map NES header music parity); `src/ending.asm` now plays `BGM_ENDING` (PR #9). SRAM v2 persists `(wIntMapId, wIntX, wIntY)` in `$D3FA–$D3FD` |
| **Save Migration (`v1.0.7` & `0b8e98b` SRAM)** | 2 / 2 fixtures | `verify_gates.py`, `verify_parity.py` | Legacy single-slot `src/save.asm` (v1, Bank 0) also remains alongside 3-slot SRAM v2 |
| **Fuzz Stability (Random Joypad)** | 400,000 / 400,000 frames | `verify_fuzz.py` | 100k × 4 states; 0 crashes/softlocks/illegal-terrain violations |
| **Emulator & Hardware Gates** | 3 / 4 | `verify_p8.py`, `verify_gates.py` | **PyBoy 2.4.1** (macOS) / **PyBoy 2.9.1** (Linux; note `walk_overworld_to` checks in `test-play`/`test-shops`/`test-gates` sensitive to PyBoy timing); **mGBA 0.10.5**: PASS; **SameBoy v1.0.5 headless**: PASS; **Real GBC hardware (`O-03`)**: NOT YET TESTED; **Headless `fceux` NES WAV (`O-02`)**: BLOCKED |

## 3. Known 1:1 Parity Backlog (Prioritized)

- **P0 — Real story boss battles & cutscenes:** Wire `HandleLiveProgressionNPC` and `src/p7_story.asm` to real `p4_battle.asm` encounters backed by `P4NesMonsters` (128 monsters) instead of instant flag flips.
- **P0 — Per-map Ask/Item dialogue handlers & upper key-item names:** Replace Altair-only `HandleTalk`/`HandleAskKeyword`/`HandleShowKeyItem` switches with per-map NES Bank 6/10 dialogue tables and define upper `wKeyItemsHi` bits once WRAM0/WRAM3 stores unify.
- **P1 — Authentic NES FF2 battle & growth formulas:** Replace unconditional `+1`/`+5` growth in `src/p4_battle.asm` with true use-based probabilistic formulas; wire spell level (`P3_SPLV_BASE`), magic accuracy, armor weight/magic interference, enemy AI scripts, preemptive/ambush/back-attack, and agility-sorted turn order.
- **P1 — Complete `P3SpellTable` & inventory decision:** Expand `P3SpellTable` (`src/p3_core.asm`) from 9 bounds-guarded entries (`0..8`) to all 48 spells; decide whether `32×99` stacking stays as QoL or reverts to NES's 32 non-stackable slots.
- **P2 — Full 128-map music headers & multi-part ending:** Replace the 5-map hardcoded BGM list in `src/interior.asm` with per-map NES header music parity for all 128 maps, expand `src/ending.asm` to multi-part ending/credits (Tracks 27–29), and keep the GBC CH4 SFX-only / no-DPCM limitation documented.
- **P2 — Unify story flag stores & vehicle parity:** Consolidate duplicate WRAM0 (`wLearnedKeywords`, `wKeyItemsLo`, `wStoryFlags`) and WRAM3 (`P7_*`) flags; add Snowcraft snow-terrain rules, Chocobo forest/fee mechanics, and authentic Poft Cid Airship fares.

## Spot-Check Log
- Read-only code-level 1:1 parity audit completed at `f3b41b7` (distinguishing extraction/hash checks from live gameplay parity).
- Merged parity fixes #8 (Gil sum + spell bounds), #12 (5-map BGM step), #9 (`max_events=4096` / 4,556 notes + `BGM_ENDING`), #11 (16-bit Ask/Item scan + 4-row scroll window), and #13 (actual weapon type & spell slot XP).
- Pending Eric's real GBC flash-cart test and ear check (`O-03`), plus local macOS `make test-all` confirmation on final `main`.
