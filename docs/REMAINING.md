# Remaining Work & Release Readiness Checklist

Base `main` SHA: `b631606ebfba0603223d9d46073b822571e33c67` (after merging PR #78 `b631606`, ROM CRC32 `8F1BFA4C`).

## Completed & Proven by `make test-all`
- [x] Player spell formula unification + buff multipliers (PRs #52–#60; `742747a`)
- [x] Enemy evasion split (`eva_cnt`/`eva_pct` via battle-only `wP4EnEvaCnt`, PR #50; `4e762ff`)
- [x] Enemy magic-defense split for NES DB monsters (`mdef_blk`/`mdef_pct` via battle-only `wP4EnMdefCnt`, PR #62; `f3fef03`)
- [x] Armor magic interference (41-byte `P4NesArmorMagicPen`, `$8004` byte 4, PR #64; `43b2c5e`, ROM `5E8ED583`)
- [x] Weapon/shield magic interference (62-byte `P4NesWeaponMagicPen`, `$80FE` byte 5, PR #66; merged `9c0cc11`, ROM `E943DB4E`)
- [x] Full `$B52C` spell accuracy formula (`min(255, max(0, stat - pen) + base_acc)`) + `P4SpellDB` `base_acc` alignment to NES Bank 12 `$85D9` (PR #67; merged `8893c63`, ROM `E5DC36CB`)
- [x] Remaining-work checklist & `docs/COVERAGE.md` update after PR #66/#68 (PR #68 `b523721`, PR #70 `f24916a`)
- [x] Party-member magic-defense fields replacing `P3C_EVA_CNT`/`P3C_SPI` proxy in enemy AI spell damage (PR #69; merged `81e1f16`, ROM `EFAAE9BE`)
- [x] Legacy formations `0..4` unified on NES Bank 12 (`$87C3`) / Bank 5 (`$B780`/`$B800`/`$B9E0`) DB (PR #71; merged `f9d1099`, ROM `C1002B59`; `P4MonsterDB`, `P4DropTable`, `.legacyEva`, `.legacyMdef`, `.gilFromLegacy`, and legacy drop roll deleted)
- [x] NES-exact post-battle growth formulas (PR #72; merged `b48ef84`, ROM `9C3D277A`): Bank 5 (`$A480-$A4B1`, `$A526-$A8F8`, `$B700` rank table, `$AC35-$AC43` constants) + Bank 12 (`$AC94-$ACD4` HP/MP loss, `$BF8A-$BF92` atk count) in battle-only WRAM0 (zero SRAM struct changes; `eva_xp`/`mdef_xp`/`mdef_cnt` battle-local); stat-loss active as in pinned ROM `42095c30`; unconditional `+1`/`+5`/`+25`/`+30` growth removed

- [x] NES-exact turn order, battle initiation & flee (PR #73; merged `2d05eb5`, ROM `C902FE63`): Bank 11 `$983D-$986E` initiation (`$8A20` 128B ambush threshold, `$8620` bit 3 `$7B4B` no-run), Bank 12 `$A5AF-$A62B` initiative (`rand(1..40) + AGI` mod 256, descending), `$A666-$A790`/`$AB78` turn skipping + R2 flag clear + KO/status skip, and `$A7B3-$A7CC` flee (`no-run`, preemptive auto-flee, `rand(0..100) < char_agi`) in battle-only WRAM0 (zero SRAM changes); `P4RollTurnOrder` (cmd 10), `P4NextTurn` (cmd 11), `P4RollInitiation` (cmd 12); proven by `tools/verify_turn_order_nes.py`
- [x] NES keyword, key-item & dialogue handler coverage (PR #74; merged `5cd3f46`, ROM `7AB15233`): table-driven `AskResponseTable` (`28/28` NPC×KW pairs covering `12/12` Bank 10 `$ADAB` keywords) and `ItemResponseTable` (`11/11` key items), 36 verbatim compressed NES Bank 6 DTE dialogue entries extracted in `tools/extract_assets.py`, `SyncP7FlagsIntoP2`/`SyncP2FlagsToP7` mirroring WRAM0↔WRAM3 (SRAM v2, zero SRAM struct changes); `tools/audit_dialogue_nes.py` (`0` missing, `--selftest` PASS) + `tools/verify_dialogue_handlers.py` (`4/4` PASS)
- [x] NES-exact Snowcraft, Chocobo, Canoe, Ship & Cid Airship fare parity (PR #75; merged `c451c83`, ROM `A544DDC8`): Bank 14 `$86ED..$86FC` verbatim 16-byte `cid_airship.bin` (`Paloom 100G / (173,60)`, `Salamand 200G / (124,35)`, `Bafsk 300G / (108,44)`, `Kashuan Keep 400G / (199,112)`), Bank 14 `$8AF4 -> $9081` insufficient-Gil refusal, free-after-unlock (`P7_WORLD_FLAGS` bit 2), Bank 0 `$8FFC..$8FFD` Poft dock `(148,58)`, Bank 0 `$90F6..$90F9` verbatim `ow_veh_enc_rates.bin` (`Foot $0B / Chocobo $00 / Canoe $04 / Ship $02`), Bank 0 `$8000` / Bank 15 `$C4FA..$C541` real terrain polarity (bit=1 blocked), Bank 15 `$C733..$C742` Chocobo town-entry block, Bank 15 `$C78C..$C7A9` Airship plain-grass landing (`prop0 & $09 == 0`), Bank 15 `$C1F6..$C224` A-button Chocobo dismount; zero SRAM struct changes; proven by `tools/verify_vehicles_nes.py` (52/52 PASS)

- [x] NES-exact per-map music (128/128) & ending multi-part music Tracks 27–29 (PR #76; merged `71bfa94`, ROM `652CCC24`): `int_map_music.bin` (128 B from Bank 0 `$A000..$A7FF` byte `$0F`, Bank 15 `$D0CE..$D0D4` -> Bank 13 `$981A..$9876`/`$9E0D`, zero silent defaults), `src/ending.asm` Tracks `27->28->29` (`638` -> `128` -> loop frames from `p6_music_manifest.json`), proven by `tools/verify_music_nes.py` (`128/128` + `[(0,27),(638,28),(766,29)]`; audio ear check remains open)
- [x] Clean-clone source-only build check (PR #76; merged `71bfa94`, ROM `652CCC24`): `tools/verify_clean_clone.sh` verified zero tracked binaries, pinned NES ROM `42095C30`, and matching ROM CRC32 `652CCC24` (`524288` bytes)

## Remaining Work (Open)
- [ ] Inventory stacking deviation decision (`32×99` QoL vs NES non-stackable) — Eric's call, do not change unasked
- [ ] Joypad-only bot New Game to ending, no state injection, screenshots + invariants per beat (partial in `tools/verify_joypad_bot.py`, PR #78 merged `b631606`, extended in open PR #79: **13/13 beats `00..12` verified zero-injection in `1.4s`** incl. `InitStarterParty` `100G` wake fix, `wait_interior_ready` Beat 10 Gatrea `$90` settle fix, real overworld menu battle victory `100G -> 135G`, Gatrea `$06`, Canoe auto-boarding into Paloom `$07`; **hard blocker proven in NES `42095C30`:** Semitt Falls `$2F` `ent 11` `(171,52)` (`$80BC/$B48B`, Bank 1 RLE `y=55` `$9194`: `[168..172]=$08 x5`) is enclosed by `prop0=$0F` mountains (`foot=None, canoe=None, ship=None`); earlier PR #2 `(69,88)` is `ent 9` -> `$0D` Track 17 in `58` foot steps, NOT Semitt Falls `$2F`)
- [ ] Eric playthrough (final gate) + audio ear check
- [ ] Remove README WIP note only at tag; tag only with Eric approval

## Non-Blockers
- Flash cart hardware test: **NOT a blocker** (Eric will not test).
