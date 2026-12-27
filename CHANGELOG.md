# Changelog

All notable releases of **Final Fantasy II (NES) — Game Boy Color Port** are documented below. Every release targets a `524,288`-byte (`512 KB`) CGB-only (`$C0`), MBC3+RAM+BATTERY (`$13`), `32 KB` SRAM (`$03`) cartridge built from `Final Fantasy II (English v2.2b)[Restored v1.0d].nes` (PRG CRC32 `42095c30`).

---

## `[Unreleased]` — Phase 1–3 Verification & Playability Hardening (No Tag Yet)
- **Six `v1.0.7` Playtest Defects Fixed at Root (`98c0f0c`, see `docs/DEFECTS.md`):**
  - **D-01 (NPC Guard Mimic):** Fixed missing `jp DrawInteriorNPCs` on Down/Up/Left in `src/interior.asm` and anchored NPC sprites to world pixel scroll (`(npc*16 - wScroll)`).
  - **D-02 (Dialogue VRAM Safety):** Added `WaitVRAMReady` (`rSTAT & $02`) before `_SCRN1` writes in `src/dialogue.asm` and tile-by-tile `_SCRN1` verification across all Altair & Rebel HQ NPC dialogue pages.
  - **D-03 & D-04 (Interior Strip Corruption & Camera Desync):** Pre-queued 11-tile incoming columns/rows at step start before scrolling begins and unified `CalcClampedCamX/Y` so the camera never snaps at map edges and the player remains centered.
  - **D-05 (Interior `A` Routing):** Verified and guarded `A` input in interiors so pressing `A` never opens Party Menu or consumes items.
  - **D-06 (Party Menu Stray `"F"` Prefix):** Removed the stray Front/Back row prefix before character names in `src/menu.asm` `DrawPartyList`.
- **Upgraded 10-Gate Verification Harness (`2b6a9cc`, `0b8e98b`):**
  - **SameBoy v1.0.5 Headless Gate (`verify_gates.py`):** Built `sameboy_tester` from `LIJI32/SameBoy` with `clang` and wired live CGB verification (`0` warnings/errors, `(160, 144)` clean render).
  - **Full Subsystem Coverage Sweep (`verify_coverage.py`, `docs/COVERAGE.md`):** Verified `128/128` map headers, `160/160` RLE rooms, `22/22` overworld entrances, `128/128` monsters, `62/62` weapons, `41/41` armors, `48/48` spells, `16/16` keywords, `16/16` key items, and `64/64` persistent chests.
  - **Full Playthrough Bot & Save Migration (`verify_gates.py`):** Extended Gate 7 to a documented `15/15` segment New Game → Emperor Final & Ending route (plus Fight/Flee, optional town `Fynn`, keyword order, and `6/6` guest swaps), added `v1.0.7` SRAM migration check (`tests/fixtures/v1.0.7_save.ram`), and captured forward fixture `tests/fixtures/0b8e98b_save.ram`.
  - **Fuzz Stability & Tiered Runtime (`verify_fuzz.py`, `Makefile`):** Added `400,000`-frame random-input fuzz pass (`100,000` × 4 major states, `0` crashes/softlocks) and tiered `make test-fast` (`22` suites) / `make test-all` (`23` suites, `~50s`).
  - **Known Tooling/Hardware Limits Stated Plainly:** `fceux 2.8.1` macOS Qt6 SIGSEGVs under `QT_QPA_PLATFORM=offscreen` and stalls without GUI focus (logged as `O-02` in `docs/DEFECTS.md`); real GBC flash-cart hardware testing and human audio listening (`build/audio/ear_check/`) remain pending Eric's test (`O-03`).
- **Current Build ROM Hashes (`build/ff2gbc.gbc`, 524,288 bytes):**
  - CRC32: `DAD3C06D`
  - SHA-1: `4f19174cf4438d75ca628a407fc017ec122ca489`
  - SHA-256: `7e9982df918ef34ae53a61b53e3725c2a4ab3844282707382ec11ddf7683a10d`

## `v1.0.7` — 2026-12-27 (`c7564a0`)
- **Live Playability Fixes (Joypad-Only Playtest Pass):**
  - **Overworld & Entrance Wiring (`src/overworld.asm`):** Wired release-mode (`wDebugMode == 0`) overworld town/dungeon entrances directly into `P5EnterFromOverworld` (`STATE_INTERIOR`, 1:1 32×32 NES interiors) instead of the M3 16×16 mock town; verified foot connectivity across all 22 NES overworld entrances (`15,301` foot-walkable tiles from Altair connecting Altair → Gatrea → Paloom → Poft → Bafsk → Salamand → Fynn).
  - **Building Entry, Exits & Shops (`src/interior.asm`, `src/menu.asm`):** Fixed three root interior bugs: (1) unblocked indoor doorway mat tile `$36` (`prop0 = $46`) which trapped players inside shops/inns; (2) persisted parent town return coordinates `(wIntRetMap, wIntRetX, wIntRetY)` with `DIR_DOWN` facing on building exit (`dest == $00` or parent town); (3) enabled 2-tile town perimeter exit (`$16`/`$40` & 32×32 edge) back to exact overworld coordinates for Gatrea, Paloom, Poft, and all outdoor towns; wired `A`-button Shop/Inn access inside all shop/inn/sanctuary rooms returning cleanly to `STATE_INTERIOR`, plus `B`-button Party Menu in interiors.
  - **New Game → Naming Flow (`src/title.asm`, `src/menu.asm`, `src/battle.asm`):** Routed New Game through the 4-character P2 Naming Screen (`STATE_NAMING = 10`) before entering the Overworld, and wired custom names from `wPartyNames` directly into Party Menu and live Battle UI VRAM.
  - **Authentic P5 Encounter Rate & Re-Entrant Bank Trampolines (`src/overworld.asm`, `src/main.asm`):** Replaced the hardcoded M4 20-step encounter stub with `P5StepEncounterCheck` (256-byte NES RNG + 64-zone `P5ZoneTable`, safe-tile & vehicle suppression) and converted `P4DispatchCmd` / `P5DispatchCmd` / `P7DispatchCmd` to stack-saved re-entrant bank trampolines (fixing nested cross-bank clobbering of `wSavedBank`).
- **Pure Joypad-Only Playability Verifier (`tools/verify_play.py`):** Wired `test-play` into `make test-all` (**20/20 suites**), zero state injection, proven to fail on `v1.0.6` and pass on `v1.0.7` (custom names in Menu & Battle UI, all 7 Altair buildings + Gatrea/Paloom/Poft Inns, full foot walk Altair → Gatrea → Paloom → Poft, `132/1000` = `13.2%` starting-zone rate).
- **ROM Hashes (`build/ff2gbc.gbc`):**
  - CRC32: `E128C524`
  - SHA-1: `bde24c98678caa78c7999503b6de7ce8fae78518`
  - SHA-256: `ccbb6baee743c5033ce5793d5a011cf65ac4cc708cc642e58268e4b9b7e8f80b`

## `v1.0.6` — 2026-12-27 (`b71318c`)
- **Text Accuracy & Multi-Page Town Dialogue Fix:** Fixed 4 truncated town dialogues (`DlgMinwuInfo`, `DlgHildaAskWR`, `DlgGatreaInfo`, `DlgPaloomInfo`) caused by single-page 3-line truncation in `extract_assets.py` / `src/town.asm`; upgraded `src/town.asm` to full multi-page word-wrapped pagination with `...` continuation prompt, completed all 7 NES English v2.2b contractions (`$DE–$E4`) in `src/dialogue.asm` and `extract_assets.py`, and fixed a `PlaySFX` `HL`-clobber bug on page advance.
- **Automated Text Verifier (`tools/verify_text.py`):** Wired `test-text` into `make test-all` (**19/19 suites**), verifying `190/190` strings (`10/10` multi-page town dialogues + live Altair Minwu 2-page walk, `9/9` P2 runtime DTE strings across Banks 6/10/13, and `171/171` menu/battle/dungeon/story/ending strings).
- **ROM Hashes (`build/ff2gbc.gbc`):**
  - CRC32: `A85B70ED`
  - SHA-1: `a061d5b9714ecd193c3ecd94b9019f9d45e5179a`
  - SHA-256: `369c5330da91c284b449d918e7bf2c8716f3200420836271b97e2d3fbd974f0a`

## `v1.0.5` — 2026-12-27 (`17233ee`)
- **Release-Mode Vehicle Gating & Debug Cutoff:** Disabled the overworld `SELECT` encounter shortcut in release builds (`wDebugMode = 0`) and gated overworld `A` vehicle boarding strictly behind story progression (Canoe after Minwu, Ship after Dreadnought/Leila, Airship after Cid); added automated release-mode gating assertions in `verify_p8.py`.
- **Documentation & Screenshots:** Committed 6 release screenshots into `docs/screenshots/` and embedded them in `README.md`, added How to Play, Architecture Note, Credits & Usage, and corrected the `58-screen` visual sweep count.
- **ROM Hashes (`build/ff2gbc.gbc`):**
  - CRC32: `0A1727FA`
  - SHA-1: `b344ed234951af3db0c21423be56381ddbb752f4`
  - SHA-256: `747ad41e17f2f0644e6bfc65e53e16a04366ef27463cc4a5f886795b4d03fa09`

## `v1.0.4` — 2026-12-26 (`950a9c4`)
- **Seamless BG Enemy Compositing:** Eliminated black rectangular boxes behind all BG-rendered enemies across P4 battles (1–8 enemies across all 6 terrains) and P7 story scenes (Black Knights, Dreadnought, Cyclone, Emperor Final) by dynamically syncing Enemy `BGPAL 1–3` Color 0 to the exact active terrain Color 0 over a smooth Color-0 arena floor (0 extra OBJs or VRAM tiles).
- **ROM Hashes (`build/ff2gbc.gbc`):**
  - CRC32: `5B6F6A81`
  - SHA-1: `280398c8dc4823d595d6c23dc0f8711177fd70e2`
  - SHA-256: `86a4c62f9b98b099429fa7acd586179bdf65502e81d67042e3a1cef899ce6bf2`

## `v1.0.3` — 2026-12-26 (`5f1dc3f`)
- **Full-Height 6-Terrain NES Battle Backdrops:** Dynamically loaded full 4-row NES Bank 7/8 scenic horizons + arena ground across all 12 battle rows for Overworld Forest, Dungeon/Castle, Cave, Ship/Ocean, Plains, and Final Dungeon/Pandaemonium (`17` VBK0 tiles total).
- **mGBA 0.10.5 Strict Hardware Audit:** Installed mGBA 0.10.5 and wired live `-l 255` hardware auditing into `verify_p8.py` (0 GB/GBC warnings, 0 invalid VRAM/OAM accesses).
- **Audio Balance Data Pass:** Measured per-channel APU peaks across all 30/30 tracks and rebalanced CH3 Wave bass from `100%` (`0.0 dBFS`) to `50%` (`-6.0 dBFS`) below CH1 lead (`-3.5 dBFS`) and CH2 harmony (`-5.5 dBFS`).
- **ROM Hashes (`build/ff2gbc.gbc`):**
  - CRC32: `307AFCC1`
  - SHA-1: `ebe08041109e73dc2c7ee75bac261872f28140a6`
  - SHA-256: `83e4cd157adb2a00fdc8d7905fb36d204250fadefb3bcdbc35f1125327d44637`

## `v1.0.2` — 2026-12-26 (`227db26`)
- **Build Reproducibility:** Added `Makefile` auto-detection for Python interpreters with `pyboy` + `Pillow`, `requirements.txt`, and `make venv` so plain `make && make test-all` works out of the box.
- **Dynamic Guest Name in P4 Battle UI:** Fixed hardcoded `"Minwu"` Slot 3 label in `src/p4_ui.asm` to dynamically display the active guest (`Minwu`, `Josef`, `Gordon`, `Leila`, `Ricard`, `Leon`).
- **World Map & Menu Polish:** Upgraded the `B+SELECT` World Map to a 128×96 pixel-accurate 2bpp coastline map (`192` VBK1 tiles), added initial NES battle backdrops, and filled Menu empty space (Status `WPN`/`SHD`/`ROW`, Magic 4-char Party HP/MP summary).
- **ROM Hashes (`build/ff2gbc.gbc`):**
  - CRC32: `6D3F5A71`
  - SHA-1: `e1d1399441a46be689aadc44b84c6e65d693453a`
  - SHA-256: `995e88884ad184de7246423d7782a54bcc0ffe2e010fba609cfda8ee1a0c49cc`

## `v1.0.1` — 2026-12-26 (`b633855`)
- **Visual Fix Pass (6 Defects):** Extracted all 9 distinct NES party/guest battle sprites (`PartyAll9Tiles`) with individual OBJ Palettes `0–3` and verified all 6/6 guests; replaced fragmented boss sprites with complete 4×4 Bank 8 Black Knight (`$21000`) and Emperor (`$20200`) sprites; eliminated Game Over red artifact bars; fixed Altair overworld stone mortar palette; replaced B1F chest with authentic NES Bank 3 Treasure Chest tiles (`$90–$93`); separated Naming Screen uppercase/lowercase rows with a readable `END` button.
- **ROM Hashes (`build/ff2gbc.gbc`):**
  - CRC32: `15F83E37`
  - SHA-1: `f164a91dca12879a45fbe7cbf23919cf6dc4ebb7`
  - SHA-256: `fb853d4c89d794246ff72ffddb705d6012dbdda8248f4ec6d5ddc24db191aafe`

## `v1.0.0` — 2026-12-26 (`0a7f0f4`)
- **Initial Feature-Complete Release (M0–M8c + P1–P8):** Complete 1:1 NES interior engine (160 RLE rooms, runtime Bank 3 CHR compositor), runtime WRAM4 DTE dialogue + keywords + 4-character naming, full party/inventory/equipment/16-spell magic + 3-slot SRAM v2, 8-enemy BG battle engine + 48 spells + Restored v1.0d growth, 256-byte NES RNG + 64 encounter zones + 5 vehicles + `B+SELECT` world map, 30/30 transpiled NES Bank 13 tracks (`4,376` notes) + 14 SFX, full story scripting (4 Black Knights intro through Emperor Final & Ending), and hardware/timing/playtest verification (`18/18` suites).
- **ROM Hashes (`build/ff2gbc.gbc`):**
  - CRC32: `6BDB730A`
  - SHA-1: `a504ee3af8353151d4949884fbc0de45f13b8213`
  - SHA-256: `86ac4032eaf4035e9a19498b510c71dadc37c8569f85b3160740081e65f533ab`
