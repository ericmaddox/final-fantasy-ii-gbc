# Remaining Work & Release Readiness Checklist

Base `main` SHA: `f9d1099b2c4ef26ba2cf3a8b5648291162399564` (after merging PR #71 `f9d1099`, ROM CRC32 `C1002B59`).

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
- [x] NES-exact post-battle growth formulas (this PR, ROM `9C3D277A`): Bank 5 (`$A480-$A4B1`, `$A526-$A8F8`, `$B700` rank table, `$AC35-$AC43` constants) + Bank 12 (`$AC94-$ACD4` HP/MP loss, `$BF8A-$BF92` atk count) in battle-only WRAM0 (zero SRAM struct changes; `eva_xp`/`mdef_xp`/`mdef_cnt` battle-local); stat-loss active as in pinned ROM `42095c30`; unconditional `+1`/`+5`/`+25`/`+30` growth removed

## Remaining Work (Open)
- [ ] Turn order, preemptive/ambush/back attack NES-exact (growth formulas closed above; `eva_xp`/`mdef_xp` remain battle-only WRAM0 to avoid an SRAM struct bump)
- [ ] Inventory stacking deviation decision (`32×99` QoL vs NES non-stackable) — Eric's call, do not change unasked
- [ ] Ending multi-part music Tracks 27–29; per-map music across all 128 maps
- [ ] Snowcraft / Chocobo / Cid fare parity
- [ ] Keyword / key-item / dialogue handler full coverage (currently mainly Altair Rebel HQ)
- [ ] Joypad-only bot New Game to ending, no state injection, screenshots + invariants per beat
- [ ] Clean-clone source-only build check
- [ ] Eric playthrough (final gate) + audio ear check
- [ ] Remove README WIP note only at tag; tag only with Eric approval

## Non-Blockers
- Flash cart hardware test: **NOT a blocker** (Eric will not test).
