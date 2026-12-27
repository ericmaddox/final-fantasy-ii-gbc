# Final Fantasy II GBC — Verification Coverage Map

> Maintained for independent spot-checking by Dorothy and milestone playtesting by Eric. Every count includes its denominator.

## Summary by Subsystem

| Subsystem | Verified / Total | Coverage | Verifier Suite(s) | Notes |
| :--- | :---: | :---: | :--- | :--- |
| **Overworld Entrances (Foot-Reachable)** | 14 / 14 | 100.0% | `verify_play.py`, `verify_gates.py` | 22/22 total entrances audited vs NES Bank 0 `$8000`; 8/22 are authentic canoe/ship/airship-gated |
| **Starting Route Towns (Walk + Enter/Exit)** | 4 / 4 | 100.0% | `verify_play.py` | Altair `(91,116)`, Gatrea `(78,86)`, Paloom `(111,97)`, Poft `(147,60)` + optional Bafsk `(172,57)` |
| **Altair Building Doors & Shops** | 7 / 7 | 100.0% | `verify_play.py` | Sanctuary, Item Shop, Inn, Rebel HQ, Magic, Weapon, Armor — all joypad-walked, exact return tile facing South |
| **Route Town Inns (Gatrea/Paloom/Poft)** | 3 / 3 | 100.0% | `verify_play.py` | All 3 Inns entered, `STATE_SHOP` verified, exited facing South |
| **1:1 NES Interior WRAM2 Decompression** | 3 / 160 | 1.9% (sample) | `verify_p1.py` | Byte-exact 256/256 raw + 1,024/1,024 expanded on Altair (`$05`), Bank 5 cross-bank (`$04`), Semitt Falls (`$2F`) |
| **Text & Dialogue Completeness** | 190 / 190 | 100.0% | `verify_text.py`, `verify_play.py` | 10/10 town dialogues, 9/9 P2 runtime DTE (Banks 6/10/13), 171/171 UI/story strings + rendered `_SCRN1` tile-compare |
| **Party / Inventory / Equip / Magic / SRAM v2** | 13 / 13 | 100.0% | `verify_p3.py`, `verify_gates.py` | Includes release-to-release `v1.0.7` SRAM migration (`tests/fixtures/v1.0.7_save.ram`) |
| **Battle Engine (Formulas, 48 Spells, Growth)** | 14 / 14 | 100.0% | `verify_p4.py`, `verify_gates.py` | Fixed-seed exact damage, 8-enemy BG formation, OAM `17/22`, Fight + Flee branches |
| **Overworld Systems (RNG, Zones, 5 Vehicles)** | 256 / 256 B RNG | 100.0% | `verify_p5.py`, `verify_play.py` | 1,000-step starting-zone rate `132/1000` (`13.2%` vs NES P5 `12.5%`), safe-tile & vehicle suppression |
| **Music & SFX Parity** | 30 / 30 tracks, 14 / 14 SFX | 100.0% | `verify_p6.py`, `verify_gates.py` | 4,376/4,376 notes, 90/90 loops, `<15` cents pitch delta, WAV previews in `build/audio/`; human ear check pending |
| **Main Quest Story Checkpoints** | 10 / 10 | 100.0% | `verify_p7.py`, `verify_gates.py` | 4 Black Knights -> Emperor Final -> Ending; 4 gates + 6/6 guest swaps |
| **Fuzz Stability (Random Joypad)** | 400,000 / 400,000 frames | 100.0% | `verify_fuzz.py` | 100,000 frames × 4 major states (`Title/Naming`, `Overworld`, `Town/Interior`, `Battle/Menu`), 0 crashes/softlocks |
| **Emulator & Hardware Gates** | 2 / 4 | 50.0% | `verify_p8.py`, `verify_gates.py` | **PyBoy 2.4.1**: PASS; **mGBA 0.10.5**: PASS (0 warnings); **SameBoy headless**: NOT INSTALLED (macOS cask GUI-only); **Real GBC hardware**: NOT YET TESTED |

## Spot-Check Log
- Pending Dorothy's independent spot-check of Phase 1 fixes (`98c0f0c`) and Phase 2 harness.
