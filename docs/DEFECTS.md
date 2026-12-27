# Final Fantasy II GBC — Defect Ledger

Tracks all defects surfaced during human playtesting, independent audits, and automated verification, with reproduction evidence, root cause, fix commit, and regression guard.

## Phase 1 (`v1.0.7` Playtest Defects)

| ID | Defect | Reproduction Evidence (on `v1.0.7` `c7564a0`) | Root Cause | Status & Fix | Regression Guard |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **D-01** | NPC guard mimics player movement | Altair NPC OAM Y stayed `64` instead of `32` after walking down 2 tiles | `src/interior.asm` `WriteFirionOAMAtDE` non-flipped path ended with `ret` instead of `jp DrawInteriorNPCs`, so NPC OAM never updated on Down/Up/Left; NPC coords also used integer `wIntCamX/Y` instead of pixel `wScrollX/Y` | **FIXED** (`98c0f0c`): `jp DrawInteriorNPCs` on all 4 directions + pixel-locked `(npc*16 - wScroll)` | `tools/verify_play.py` (Gate 2a: asserts exact `-32 px` NPC OAM delta) |
| **D-02** | Guard / NPC dialogue renders garbled | `_SCRN1` (`$9C00`) writes in `DrawBlueWindowFrame` / `RenderWRAM4Page` spilled past VBlank into Mode 3 active display on strict emulators/hardware | Missing `rSTAT` Mode 0/1 ready wait before VRAM writes in `src/dialogue.asm` | **FIXED** (`98c0f0c`): added `WaitVRAMReady` (`rSTAT & $02`) on `WriteWinStr`, `RenderWRAM4Page`, and ellipsis write | `tools/verify_play.py` (tile-by-tile `_SCRN1` decode across all Altair NPC pages + Rebel HQ Guard) |
| **D-03** | Altair / town map corruption (stale wrapped tiles, repeating walls) | Walking right/down/left in Altair revealed stale wrapped `_SCRN0` columns from 16 metatiles away | `InteriorUpdate` queued incoming col/row at step **END** instead of step **START**, and `QueueInteriorCol` only wrote 10 rows instead of 11 | **FIXED** (`98c0f0c`): pre-queue 11-tile incoming col/row at step START before scroll begins | `tools/verify_play.py` (`verify_interior_vram_matches_wram2`: 90/90 visible metatiles verified in Altair, Gatrea, Paloom, Poft) |
| **D-04** | Town camera / coordinate desync | Walking across `x=3->4` or `y=3->4` scrolled `SCX/SCY` by `+16 px` then snapped back to `0` at step end | `UpdateInteriorScrollAndSpriteMidStep` checked `target >= 4` instead of `targetCam != wIntCam` | **FIXED** (`98c0f0c`): shared `CalcClampedCamX/Y`; scroll mid-step iff `targetCam != wIntCam` | `tools/verify_play.py` (asserts player OAM strictly centered at `(80, 72)` away from edges) |
| **D-05** | Interior `A` input routing | Pressing `A` in interior must talk only, never open Party Menu or consume items | Verified `InteriorUpdate` routes `A` strictly to `TryInteractInteriorNPC` (and `TryInteractInteriorShop` inside shop map IDs only); added explicit regression guard | **FIXED / GUARDED** (`98c0f0c`) | `tools/verify_play.py` (presses `A` 3× on empty Altair tile; asserts `state==9`, `dlg==0`, `wItemPotions` unchanged) |
| **D-06** | Party menu stray `"F"` prefix before names | `build/repro_party_menu.png` rendered `F Firion`, `F Maria`, `F Guy`, `F Leon` | `src/menu.asm` `DrawPartyList` prepended Front/Back row char (`'F'`/`'B'`) directly before each name | **FIXED** (`98c0f0c`): removed stray prefix in `src/menu.asm`; verified clean `HERO`/`ARIA`/`BRAD`/`KAIN` | `tools/verify_play.py` & `tools/verify_gates.py` (asserts `"F <name>"` forbidden in `_SCRN0`) |

## Open / External Items

| ID | Item | Status | Blocker / Next Action |
| :--- | :--- | :--- | :--- |
| **O-01** | SameBoy headless gate | **OPEN (tooling)** | Homebrew `sameboy` (`1.0.5`) is GUI-only macOS cask; requires building headless `tester` from source (`git clone https://github.com/LIJI32/SameBoy && make tester` with `clang`). |
| **O-02** | Headless NES emulator differential WAV render | **OPEN (tooling)** | `fceux 2.8.1` is bottled in Homebrew (`brew install fceux`) if Eric wants live NES WAV capture alongside our mathematical Bank 13 `$9E0D` vs GBC APU parity check. |
| **O-03** | Real GBC flash-cart hardware playtest & human audio listening | **OPEN (Eric)** | Pending Eric's flash-cart test and ear check on speakers / `build/audio/*.wav`. |
