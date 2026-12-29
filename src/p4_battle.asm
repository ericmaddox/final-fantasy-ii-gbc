; Final Fantasy II GBC - P4 1:1 Battle Core Engine & Restored v1.0d Growth (Bank 22)
; Deterministic seedable PRNG, up to 8 enemies, all 48 NES spells, Dual-Wield/2H/Back-Row/
; Shield-Evade/Crit physical combat, 11 status effects + ticking/expiry, Flee, Drops,
; Game Over, and Restored v1.0d post-battle growth wired into WRAM3 P3 structs.

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "P4BattleCore", ROMX, BANK[22]

; Enemy Runtime Struct (16 bytes x 8 = 128 bytes at wP4Enemies)
DEF EN_SIZE     EQU 16
DEF EN_ID       EQU 0
DEF EN_HP_LO    EQU 1
DEF EN_HP_HI    EQU 2
DEF EN_MAXHP_LO EQU 3
DEF EN_MAXHP_HI EQU 4
DEF EN_STAT_LO  EQU 5
DEF EN_STAT_HI  EQU 6
DEF EN_ATK      EQU 7
DEF EN_DEF      EQU 8
DEF EN_EVA      EQU 9
DEF EN_MDEF     EQU 10
DEF EN_AGI      EQU 11
DEF EN_WEAK     EQU 12
DEF EN_RESIST   EQU 13
DEF EN_IMMUNE   EQU 14
DEF EN_BUFF     EQU 15

; Per-character action flags for Restored v1.0d growth
DEF ACT_PHYS     EQU %00000001
DEF ACT_MAGIC    EQU %00000010
DEF ACT_TOOK_DMG EQU %00000100
DEF ACT_EVADED   EQU %00001000

; Spell Effect Types
DEF EFF_DMG      EQU 0
DEF EFF_HEAL     EQU 1
DEF EFF_BUFF     EQU 2
DEF EFF_INSTANT  EQU 3
DEF EFF_DRAIN    EQU 4
DEF EFF_STATUS   EQU 5

; ---------------------------------------------------------------------------
; P4DispatchCmdImpl - unified P4 command dispatcher
;   A = cmd:
;     1 = P4InitFormation     (arg0 = formation_id)
;     2 = P4ResolvePhysAttack (arg0 = char 0..3, arg1 = enemy 0..7 -> res0=dmg, res1=crit, res2=hits)
;     3 = P4EnemyAttackChar   (arg0 = enemy 0..7, arg1 = char 0..3 -> res0=dmg, res1=evaded)
;     4 = P4CastBattleSpell   (arg0 = char, arg1 = spell_id 1..48, arg2 = target, arg3 = aoe -> res0=dmg/val, res1=total/flag)
;     5 = P4TickStatuses      (-> res0=poison_dmg, res1=expired_flag)
;     6 = P4TryFlee           (-> res0=1 fled / 0 failed)
;     7 = P4FinalizeVictory   (-> res0=gil_lo, res1=dropped_item)
;     8 = P4CheckPartyWipe    (-> res0=1 gameover / 0 alive)
; ---------------------------------------------------------------------------
P4DispatchCmdImpl::
    dec a
    cp 12
    ret nc
    add a
    ld hl, .tbl
    add l
    ld l, a
    jr nc, .nc
    inc h
.nc:
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    jp hl

.tbl:
    dw P4InitFormationImpl
    dw P4ResolvePhysAttackImpl
    dw P4EnemyAttackCharImpl
    dw P4CastBattleSpellImpl
    dw P4TickStatusesImpl
    dw P4TryFleeImpl
    dw P4FinalizeVictoryImpl
    dw P4CheckPartyWipeImpl
    dw P4InitNesBossImpl
    dw P4RollTurnOrderImpl
    dw P4NextTurnImpl
    dw P4RollInitiationImpl

; ---------------------------------------------------------------------------
; P4NextRng - Deterministic 8-bit LCG: seed = (seed * 5 + 17) & $FF
; ---------------------------------------------------------------------------
P4NextRng:
    push bc
    ld a, [wP4RngSeed]
    ld b, a
    add a
    add a
    add b
    add 17
    ld [wP4RngSeed], a
    pop bc
    ret

; Helper: Char slot A (0..3) -> HL = P3_PARTY_BASE ($D000) + A * 64
GetP3CharHL:
    and 3
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld a, h
    add HIGH(P3_PARTY_BASE)
    ld h, a
    ret

; Helper: Enemy index A (0..7) -> HL = wP4Enemies + A * 16
GetEnemyHL:
    and 7
    swap a
    ld hl, wP4Enemies
    add l
    ld l, a
    ret nc
    inc h
    ret

; ---------------------------------------------------------------------------
; 1. P4InitFormationImpl (arg0 = formation_id 0..4)
; ---------------------------------------------------------------------------
P4InitFormationImpl::
    ld a, [wP4CmdArg0]
    ld [wP4FormationId], a

    ; Unified NES DB path (always P4NesMonstersDecoded[0..127])
    ld a, 1
    ld [wP4UseNesDB], a

    ; Clear battle scratch
    xor a
    ld [wP4BattleResult], a
    ld [wP4DroppedItem], a
    ld [wP4TotalGil], a
    ld [wP4TotalGil + 1], a
    ld hl, wP4ActFlags
    ld bc, 8
    call MemClear
    call P4ResetPartyBattleMods
    ld hl, wP4Enemies
    ld bc, 128
    call MemClear
    ld hl, wP4ActWpnSlot
    ld bc, 8
    call MemClear
    call P4InitGrowthState
    xor a
    ld [wP4InitType], a
    ld [wP4NoRun], a
    ld [wP4TurnIdx], a
    inc a
    ld [wP4RoundNum], a

    ; Look up formation template (count, mon_id_0..7)
    ld a, [wP4FormationId]
    cp 5
    jr c, .fOk
    xor a
.fOk:
    ld b, a
    add a
    add a
    add a ; *8
    add b ; *9 bytes per formation (1 count + 8 monster IDs)
    ld hl, P4FormationTable
    add l
    ld l, a
    jr nc, .fNc
    inc h
.fNc:
    ld a, [hl+]
    ld [wP4EnemyCount], a
    ld [wP4TmpCnt], a
    xor a
    ld [wP4TmpIdx], a

.loadEnLp:
    ld a, [hl+] ; monster_id
    push hl
    call LoadMonsterIntoSlot
    pop hl
    ld a, [wP4TmpIdx]
    inc a
    ld [wP4TmpIdx], a
    ld b, a
    ld a, [wP4TmpCnt]
    cp b
    jr nz, .loadEnLp
    ret

; Load monster ID A into wP4Enemies[wP4TmpIdx]
LoadMonsterIntoSlot:
    ld c, a ; C = mon_id
    ; Monster DB entry = P4NesMonstersDecoded + mon_id * 16 (NES Bank 12 $87C3)
    swap a
    ld d, a
    and $0F
    ld h, a
    ld a, d
    and $F0
    ld l, a
    ld de, P4NesMonstersDecoded
    add hl, de
    ld d, h
    ld e, l ; DE = &P4NesMonstersDecoded[mon_id]

    ld a, [wP4TmpIdx]
    call GetEnemyHL ; HL = &wP4Enemies[idx]

    ld [hl], c ; EN_ID
    inc hl
    ; HP lo/hi -> cur & max
    ld a, [de] ; hp_lo
    ld b, a
    inc de
    ld a, [de] ; hp_hi
    inc de
    ld [hl], b ; EN_HP_LO
    inc hl
    ld [hl], a ; EN_HP_HI
    inc hl
    ld [hl], b ; EN_MAXHP_LO
    inc hl
    ld [hl], a ; EN_MAXHP_HI
    inc hl
    xor a
    ld [hl+], a ; EN_STAT_LO
    ld [hl+], a ; EN_STAT_HI
    ; Copy ATK, DEF, EVA, MDEF, AGI, WEAK, RESIST, IMMUNE (8 bytes)
    ld b, 8
.cpSt:
    ld a, [de]
    inc de
    ld [hl+], a
    dec b
    jr nz, .cpSt
    xor a
    ld [hl], a ; EN_BUFF
    ; Populate battle-only wP4EnEvaCnt[slot] (byte 11: eva_blk) & wP4EnMdefCnt[slot] (byte 12: mdef_blk)
    ; DE currently points to db_entry + 10 (acc_pct)
    inc de
    ld a, [de] ; byte 11: eva_blk
    ld b, a
    inc de
    ld a, [de] ; byte 12: mdef_blk
    ld c, a
.storeEvaCnt:
    ld a, [wP4TmpIdx]
    and 7
    ld hl, wP4EnEvaCnt
    add l
    ld l, a
    jr nc, .evcNc
    inc h
.evcNc:
    ld [hl], b
    ld a, [wP4TmpIdx]
    and 7
    ld hl, wP4EnMdefCnt
    add l
    ld l, a
    jr nc, .mdcNc
    inc h
.mdcNc:
    ld [hl], c
    ret

; ---------------------------------------------------------------------------
; 2. P4ResolvePhysAttackImpl (arg0=char, arg1=enemy -> res0=dmg, res1=crit, res2=hits)
; ---------------------------------------------------------------------------
P4ResolvePhysAttackImpl::
    xor a
    ld [wP4CmdRes0], a
    ld [wP4CmdRes1], a
    ld [wP4CmdRes2], a
    ld [wP4TmpTotal], a

    ld a, [wP4CmdArg0]
    call GetP3CharHL
    ld d, h
    ld e, l ; DE = WRAM3 char base

    ; Check incapacitating status (Sleep/Paralyze/Stone/KO)
    ld hl, P3C_STATUS
    add hl, de
    call ReadWRAM3HL
    and STAT_SLEEP | STAT_PARALYZE | STAT_STONE | STAT_KO
    ret nz

    ; Read STR/2, Row flag, R-Hand, L-Hand
    ld hl, P3C_STR
    add hl, de
    call ReadWRAM3HL
    srl a
    ld [wP4TmpBaseAtk], a

    ld hl, P3C_ID_FLAGS
    add hl, de
    call ReadWRAM3HL
    and $80
    ld [wP4TmpBackRow], a

    ld hl, P3C_EQ_RHAND
    add hl, de
    call ReadWRAM3HL
    ld [wP4TmpRH], a

    ld hl, P3C_EQ_LHAND
    add hl, de
    call ReadWRAM3HL
    ld [wP4TmpLH], a

    ; Determine hits: Dual-Wield (both hands >= $3A weapons) => 2 hits, else 1 hit!
    ld a, [wP4TmpRH]
    cp $3A
    jr c, .oneHit
    ld a, [wP4TmpLH]
    cp $3A
    jr c, .oneHit
    ld a, 2
    jr .setHits
.oneHit:
    ld a, 1
.setHits:
    ; Exact NES Bank 12 $AF89..$AFAF hit-count formula:
    ;   sum = raw_hits ($9F,$18) + wP4CharHitMod[attacker_slot] ($9F,$07, default $14 = 20)
    ;   if sum < 20 (underflow, carry set on sub 20): effective_hits = 1 (authentic $AFA9 floor)
    ;   else:                                        effective_hits = sum - 20
    ld b, a             ; B = raw_hits (1 or 2)
    ld a, [wP4CmdArg0]
    and 3
    ld hl, wP4CharHitMod
    add l
    ld l, a
    jr nc, .hmNc
    inc h
.hmNc:
    ld a, [hl]          ; A = hit_mod (0..255)
    add b               ; A = raw_hits + hit_mod
    jr c, .hmHiCap      ; 8-bit overflow (>255) -> keep raw_hits
    sub 20              ; NES $AF9D: SBC #$14
    jr nc, .hmSubOk     ; sum >= 20 -> effective_hits = sum - 20
    ld a, 1             ; NES $AFA9: sum < 20 -> floor = 1
.hmSubOk:
    ld b, a
    jr .hitModDone
.hmHiCap:
    ; Overflow implies Haste >> 20; keep raw_hits (max 2 strikes)
.hitModDone:
    ld a, b
    ld [wP4CmdRes2], a
    ld [wP4TmpHits], a
    or a
    jr z, .doneStrikes

    ; Strike 1: R-Hand (or unarmed)
    ld a, [wP4TmpRH]
    call .resolveOneStrike

    ; Strike 2 (if Dual-Wield): L-Hand!
    ld a, [wP4TmpHits]
    cp 2
    jr nz, .doneStrikes
    ld a, [wP4TmpLH]
    call .resolveOneStrike

.doneStrikes:
    ld a, [wP4TmpTotal]
    ld [wP4CmdRes0], a

    ; Record Restored v1.0d physical action flag for attacker
    ld a, [wP4CmdArg0]
    and 3
    ld hl, wP4ActFlags
    add l
    ld l, a
    jr nc, .afNc
    inc h
.afNc:
    ld a, [hl]
    or ACT_PHYS
    ld [hl], a
    ld a, [wP4CmdArg0]
    and 3
    ld hl, wP4GrAtkCnt
    add l
    ld l, a
    jr nc, .gaNc
    inc h
.gaNc:
    ld a, [hl]
    cp 128
    jr nc, .gaCap
    inc [hl]
.gaCap:

    ; Record actual weapon skill slot (0=Shield,1=Knife,2=Staff,3=Spear,4=Sword,5=Axe,6=Bow,7=Unarmed)
    ld a, [wP4TmpRH]
    cp $3A
    jr nc, .useRHSlot
    ld a, [wP4TmpLH]
    cp $3A
    jr nc, .useWpnSlot
    ld a, [wP4TmpRH]
    jr .useWpnSlot
.useRHSlot:
.useWpnSlot:
    call GetWeaponSkillSlot
    ld b, a
    ld a, [wP4CmdArg0]
    and 3
    ld hl, wP4ActWpnSlot
    add l
    ld l, a
    jr nc, .wsNc
    inc h
.wsNc:
    ld [hl], b
    ret

; Resolve 1 physical strike using weapon item ID in A against enemy wP4CmdArg1
.resolveOneStrike:
    ld [wP4TmpWpn], a
    ; Get enemy ptr
    ld a, [wP4CmdArg1]
    call GetEnemyHL
    ld d, h
    ld e, l ; DE = enemy ptr

    ; Skip if enemy already dead
    ld hl, EN_HP_LO
    add hl, de
    ld a, [hl+]
    or [hl]
    ret z

    ; 1) Evasion check: exact NES Bank 12 $BBBE split eva_cnt / eva_pct roll
    ;    (eva_blocks = P4RollAiSuccesses(wP4EnEvaCnt[slot], EN_EVA); >=1 block -> MISS)
    push de
    ld hl, EN_EVA
    add hl, de
    ld a, [hl]          ; A = eva_pct (0..100)
    ld [wP4TmpAiAcc], a
    ld a, [wP4CmdArg1]
    and 7
    ld hl, wP4EnEvaCnt
    add l
    ld l, a
    jr nc, .evIdxNc
    inc h
.evIdxNc:
    ld b, [hl]          ; B = eva_cnt (roll count)
    call P4RollAiSuccesses
    pop de
    or a
    ret nz              ; eva_blocks > 0 -> MISS!

    ; Compute weapon attack from lookup
    ld a, [wP4TmpWpn]
    call GetWeaponAtkFromID ; A = weapon atk (0 if shield/unarmed)
    ld b, a
    ld a, [wP4TmpBaseAtk]
    add b ; A = STR/2 + wpn_atk
    jr nc, .wpnAtkOk
    ld a, 255
.wpnAtkOk:
    ld b, a
    ld a, [wP4CmdArg0]
    and 3
    ld hl, wP4CharAtkMod
    add l
    ld l, a
    jr nc, .amNc
    inc h
.amNc:
    ld a, [hl]
    add b               ; add Berserk ATK bonus
    jr nc, .atkModOk
    ld a, 255
.atkModOk:

    ; Back Row melee penalty: if BackRow != 0 and NOT Bow ($68..$6E), halve ATK!
    ld b, a
    ld a, [wP4TmpBackRow]
    or a
    jr z, .noRowPen
    ld a, [wP4TmpWpn]
    cp $68
    jr c, .doHalf
    cp $6F
    jr c, .noRowPen
.doHalf:
    srl b
    ld a, b
    or a
    jr nz, .noRowPen
    inc b
.noRowPen:
    ; 2) Exact NES Bank 12 $BC2E..$BC94 per-hit damage pipeline:
    ;    - Variance ($BC2E..$BC56): hit_atk = atk + (((atk + 1) * rng) >> 8)  [atk .. 2*atk]
    ;    - Defense  ($BC57..$BC6B): hit_dmg = max(0, hit_atk - EN_DEF)        (no min-1 floor)
    ;    - Crit     ($BC79..$BC94): if (rng % 100) < 5: crit=1, hit_dmg += atk (raw, ignores DEF)
    ; Note: Evasion uses existing EN_EVA check above (GBC enemy struct lacks split eva_cnt/eva_pct).
    push de             ; save enemy ptr
    push bc             ; save B = raw atk (0..255)
    call P4NextRng      ; A = variance byte (0..255, matches NES $7A48,X)
    pop bc              ; B = raw atk
    push bc             ; preserve B = raw atk

    ; Compute 16-bit HL = (atk + 1) * A (max 256 * 255 = 65280, fits 16-bit)
    ld c, a             ; C = rng byte
    ld e, b
    ld d, 0
    inc de              ; DE = atk + 1 (1..256)
    ld hl, 0
    ld b, 8
.mulLp:
    add hl, hl
    sla c
    jr nc, .mulNoAdd
    add hl, de
.mulNoAdd:
    dec b
    jr nz, .mulLp
    ld a, h             ; A = bonus = ((atk + 1) * rng) >> 8 (0..255)

    pop bc              ; B = raw atk
    pop de              ; DE = enemy ptr

    ; hit_atk (HL) = atk (B) + bonus (A)
    ld l, b
    ld h, 0
    ld c, a
    ld b, b             ; B still = raw atk
    push bc             ; save B = raw atk
    ld b, 0
    add hl, bc          ; HL = hit_atk (0..510)

    ; Subtract EN_DEF from 16-bit hit_atk; clamp at 0 on borrow (NES $BC57..$BC6B)
    push hl
    ld hl, EN_DEF
    add hl, de
    ld c, [hl]          ; C = enemy.def (0..255)
    pop hl
    ld a, l
    sub c
    ld l, a
    ld a, h
    sbc 0
    ld h, a
    jr nc, .defOk
    ld hl, 0
.defOk:
    pop bc              ; B = raw atk

    ; Critical hit check: (P4NextRng() % 100) < 5 -> add raw atk ignoring DEF (NES $BC79..$BC94)
    push de             ; save enemy ptr
    push hl             ; save 16-bit hit_dmg
    push bc             ; save B = raw atk
    call P4NextRng
.critMod100:
    cp 100
    jr c, .critModDone
    sub 100
    jr .critMod100
.critModDone:
    pop bc              ; B = raw atk
    pop hl              ; HL = 16-bit hit_dmg
    pop de              ; DE = enemy ptr
    cp 5
    jr nc, .noCrit
    ld a, 1
    ld [wP4CmdRes1], a
    ld c, b
    ld b, 0
    add hl, bc          ; hit_dmg += raw atk (ignoring DEF)
.noCrit:
    ; Clamp 8-bit RPC accumulator wP4TmpTotal to 255
    ld a, h
    or a
    jr nz, .totCap
    ld a, [wP4TmpTotal]
    add l
    jr nc, .totOk
.totCap:
    ld a, 255
.totOk:
    ld [wP4TmpTotal], a

    ; Subtract full 16-bit HL from 16-bit enemy HP (clamped at 0)
    push hl
    ld hl, EN_HP_LO
    add hl, de
    pop bc              ; BC = 16-bit damage
    ld a, [hl]
    sub c
    ld [hl+], a
    ld a, [hl]
    sbc b
    ld [hl], a
    jr nc, .hpOk
    ; Underflow -> clamp HP to 0!
    xor a
    ld [hl-], a
    ld [hl], a
.hpOk:
    ret

; Map weapon/shield item ID in A to P3C_WPN_LV/XP slot (0..7)
; Matches src/constants.inc:138,153-162 contiguous NES Bank 12 weapon ranges
GetWeaponSkillSlot:
    cp $31
    jr c, .unarmed
    cp $6F
    jr nc, .unarmed
    cp $3A
    jr c, .shield
    cp $41
    jr c, .knife
    cp $4A
    jr c, .staff
    cp $53
    jr c, .spear
    cp $61
    jr c, .sword
    cp $68
    jr c, .axe
    ld a, 6 ; Bow ($68..$6E)
    ret
.axe:
    ld a, 5
    ret
.sword:
    ld a, 4
    ret
.spear:
    ld a, 3
    ret
.staff:
    ld a, 2
    ret
.knife:
    ld a, 1
    ret
.shield:
    xor a
    ret
.unarmed:
    ld a, 7
    ret

; Weapon ATK lookup matching NES Bank 12 ($00FE + (id-$31)*9, byte 3)
GetWeaponAtkFromID:
    cp $3A ; < $3A is empty or shield -> 0 ATK
    jr c, .zero
    cp $6F
    jr nc, .zero
    sub $3A
    push hl
    ld hl, P4NesWeaponAtk
    add l
    ld l, a
    jr nc, .waNc
    inc h
.waNc:
    ld a, [hl]
    pop hl
    ret
.zero:
    xor a
    ret

; Exact NES Bank 12 weapon ATK values (b12[$00FE + (id-$31)*9 + 3]) for IDs $3A..$6E (53 bytes).
; Covers Knife $3A=3, Staff $41=4, Spear $4A=6, Broadsword $53=8, Longsword $54=13,
; Mythril Swd $55=20, Flame Swd $5B=63, Icebrand $5C=72, Sun Blade $5E=83,
; Excalibur $5F=100, Masamune $60=150, Axe $61=10, Bow $68=1.
P4NesWeaponAtk:
    db   3,   7,  14,  32,  50,  69,  86,   4 ; $3A..$41
    db   9,  16,  28,  40,  53,  64,  78,  90 ; $42..$49
    db   6,  11,  18,  30,  42,  54,  66,  78 ; $4A..$51
    db  90,   8,  13,  20,  25,  30,  42,   0 ; $52..$59
    db  52,  63,  72,  78,  83, 100, 150,  10 ; $5A..$61
    db  15,  22,  27,  58,  76,  95,   1,   5 ; $62..$69
    db  13,  25,  42,  56,   0 ; $6A..$6E

; Return NES Bank 12 armor magic interference penalty for ID A ($70..$98 -> 0..100, else 0).
GetArmorMagicPenFromID:
    cp $70
    jr c, .zero
    cp $99
    jr nc, .zero
    sub $70
    push hl
    ld hl, P4NesArmorMagicPen
    add l
    ld l, a
    jr nc, .mpNc
    inc h
.mpNc:
    ld a, [hl]
    pop hl
    ret
.zero:
    xor a
    ret

; Exact NES Bank 12 armor magic interference penalties (b12[$0004 + (id-$70)*6 + 4])
; for IDs $70..$98 (41 bytes). E.g. Leather Cap $70=2, Iron Helm $71=8, Ribbon $79=0,
; Iron Armor $7C=20, Diamond Armor $94=100, Genji Armor $95=100, Masque/Thief $98=0.
P4NesArmorMagicPen:
    db   2,   8,   8,  24,  26,  34,  60,   2 ; $70..$77
    db   0,   0,   2,   4,  20,  20,  30,  44 ; $78..$7F
    db  58,  72,  86,  50, 100,   1,   1,   1 ; $80..$87
    db   1,   1,   0,   0,   1,   1,   4,  24 ; $88..$8F
    db  24,  40,  60,  80, 100, 100,   0,   2 ; $90..$97
    db   0 ; $98..$98

; Return NES Bank 12 armor MDEF bonus for ID A ($70..$98 -> byte 1 of $8004, else 0).
GetArmorMdefFromID:
    cp $70
    jr c, .zero
    cp $99
    jr nc, .zero
    sub $70
    push hl
    ld hl, P4NesArmorMdef
    add l
    ld l, a
    jr nc, .amdNc
    inc h
.amdNc:
    ld a, [hl]
    pop hl
    ret
.zero:
    xor a
    ret

; Exact NES Bank 12 armor MDEF values (b12[$0004 + (id-$70)*6 + 1]) for IDs $70..$98 (41 bytes).
; Verified against PRG CRC32 42095c30. E.g. Leather Cap $70=5, Ribbon $79=15, White/Black Robe $8B/$8C=26.
P4NesArmorMdef:
    db   5,   5,   5,  10,  10,  10,  10,  15 ; $70..$77
    db  10,  15,  26,   5,   5,   5,  10,  10 ; $78..$7F
    db  10,  10,  10,  10,  10,  15,  10,  10 ; $80..$87
    db  10,  10,  10,  26,  26,  10,  10,   5 ; $88..$8F
    db   5,  10,  10,  10,  10,  10,  15,  26 ; $90..$97
    db  10 ; $98..$98

; Compute party member's NES MDEF% from WRAM3 char ptr HL.
; Formula: min(99, floor((STA + MAG) / 2) + 15 + sum(P4NesArmorMdef[HEAD, BODY, ARMS]))
; Matches NES Bank 0 $8F80+$2D base for starting characters (Firion 22, Maria 20, Guy 25, Josef 37)
; plus NES Bank 12 $8004 byte 1 equipped armor MDEF. Preserves HL; returns A = 0..99.
P4CalcCharMdefPct:
    push hl
    ld d, h
    ld e, l                ; DE = char base WRAM3 ptr
    ld hl, P3C_STA
    add hl, de
    call ReadWRAM3HL
    ld c, a
    ld b, 0
    ld hl, P3C_MAG
    add hl, de
    call ReadWRAM3HL
    add c
    ld c, a
    jr nc, .staMagNc
    inc b
.staMagNc:
    srl b
    rr c                   ; C = floor((STA + MAG) / 2)
    ld a, c
    add 15
    jr nc, .baseNc
    ld a, 99
.baseNc:
    ld c, a                ; C = floor((STA + MAG) / 2) + 15 (clamped)
    ld hl, P3C_EQ_HEAD
    add hl, de
    call ReadWRAM3HL
    call GetArmorMdefFromID
    add c
    jr nc, .armH
    ld a, 99
.armH:
    ld c, a
    ld hl, P3C_EQ_BODY
    add hl, de
    call ReadWRAM3HL
    call GetArmorMdefFromID
    add c
    jr nc, .armB
    ld a, 99
.armB:
    ld c, a
    ld hl, P3C_EQ_ARMS
    add hl, de
    call ReadWRAM3HL
    call GetArmorMdefFromID
    add c
    jr nc, .armA
    ld a, 99
.armA:
    cp 100
    jr c, .clampOk
    ld a, 99
.clampOk:
    pop hl
    ret

; Return NES Bank 12 weapon/shield magic interference penalty for ID A ($31..$6E -> 0..100, else 0).
GetWeaponMagicPenFromID:
    cp $31
    jr c, .zero
    cp $6F
    jr nc, .zero
    sub $31
    push hl
    ld hl, P4NesWeaponMagicPen
    add l
    ld l, a
    jr nc, .wmpNc
    inc h
.wmpNc:
    ld a, [hl]
    pop hl
    ret
.zero:
    xor a
    ret

; Exact NES Bank 12 weapon/shield magic interference penalties (b12[$00FE + (id-$31)*9 + 5])
; for IDs $31..$6E (62 bytes). Shields $31..$39=70, Masamune $60=0, Bows $68..$6E=70.
P4NesWeaponMagicPen:
    db  70,  70,  70,  70,  70,  70,  70,  70 ; $31..$38
    db  70,   5,   5,   5,   5,   5,   5,   5 ; $39..$40
    db   5,  20,  20,  20,   5,  20,   5,   5 ; $41..$48
    db   5,  40,  40,  40,  40,  40,  40,  40 ; $49..$50
    db  40,  40,  50,  50,  50,  50,  50,  50 ; $51..$58
    db 100,  50,  50,  50,  50,  50,  30,   0 ; $59..$60
    db  50,  50,  50,  50,  50,  50,  50,  70 ; $61..$68
    db  70,  70,  70,  70,  70,  70 ; $69..$6E

; 48-bit White Magic mask (bit = spell_id - 1): 1=SPI, 0=INT
; White: 1(Cure),2(Life),3(Esuna),4(Teleport),11(Holy),13(Protect),14(Shell),
;        15(Blink),19(Barrier),20(Wall),21(Dispel),33(Silence),39(Swap),
;        40(Basuna),41(Peep),42(Stona),46(Anti),47(Revive)
P4WhiteSpellMask:
    db %00001111 ; spells  1..8
    db %11110100 ; spells  9..16
    db %00011100 ; spells 17..24
    db %00000000 ; spells 25..32
    db %11000001 ; spells 33..40
    db %01100011 ; spells 41..48

; ---------------------------------------------------------------------------
; 3. P4EnemyAttackCharImpl (arg0=enemy, arg1=char -> res0=dmg, res1=evaded)
; ---------------------------------------------------------------------------
P4EnemyAttackCharImpl::
    xor a
    ld [wP4CmdRes0], a
    ld [wP4CmdRes1], a

    ld a, [wP4CmdArg0]
    call GetEnemyHL
    ld d, h
    ld e, l ; DE = enemy ptr

    ; Check enemy alive & not incapacitated
    ld hl, EN_HP_LO
    add hl, de
    ld a, [hl+]
    or [hl]
    ret z
    ld hl, EN_STAT_LO
    add hl, de
    ld a, [hl]
    and STAT_SLEEP | STAT_PARALYZE | STAT_STONE
    ret nz

    ; Check NES Enemy AI script ($A370: ai_id < 58 -> roll $A63D -> script[$8D73])
    xor a
    ld [wP4LastEnemyAct], a
    ld [wP4CmdRes2], a
    ld a, [wP4UseNesDB]
    or a
    jr z, .enPhysFallback
    ld a, [de] ; EN_ID (NES monster id 0..127)
    push de
    call P4TryNesEnemyAI
    pop de
    ret nz ; AI cast a spell/status action (result already in wP4CmdRes0..2)

.enPhysFallback:
    ld a, [wP4CmdArg1]
    and 3
    ld hl, wP4GrPhysTgt
    add l
    ld l, a
    jr nc, .gptNc
    inc h
.gptNc:
    ld a, [hl]
    inc a
    jr z, .gptCap
    ld [hl], a
.gptCap:
    ld hl, EN_ATK
    add hl, de
    ld a, [hl]
    ld [wP4TmpEnAtk], a

    ; Target character in WRAM3
    ld a, [wP4CmdArg1]
    call GetP3CharHL
    ld d, h
    ld e, l ; DE = char WRAM3 base

    ; Shield / Agility Evasion check: (P4NextRng() & $7F) < char.eva_pct -> EVADED!
    call P4NextRng
    and $7F
    ld b, a
    ld hl, P3C_EVA_PCT
    add hl, de
    call ReadWRAM3HL
    ld c, a ; C = char EVA%
    ld a, [wP4CmdArg1]
    and 3
    ld hl, wP4CharEvaMod
    add l
    ld l, a
    jr nc, .emNc
    inc h
.emNc:
    ld a, [hl]
    add c               ; add Blink EVA% bonus
    jr nc, .evaModOk
    ld a, 255
.evaModOk:
    ld c, a
    ld a, b
    cp c
    jr nc, .didHit

    ; EVADED!
    ld a, 1
    ld [wP4CmdRes1], a
    ld a, [wP4CmdArg1]
    and 3
    ld hl, wP4ActFlags
    add l
    ld l, a
    jr nc, .evNc
    inc h
.evNc:
    ld a, [hl]
    or ACT_EVADED
    ld [hl], a
    ret

.didHit:
    ld hl, P3C_DEF
    add hl, de
    call ReadWRAM3HL
    ld c, a ; C = char DEF
    ld a, [wP4CmdArg1]
    and 3
    ld hl, wP4CharDefMod
    add l
    ld l, a
    jr nc, .dmNc
    inc h
.dmNc:
    ld a, [hl]
    add c               ; add Protect DEF bonus
    jr nc, .defModOk
    ld a, 255
.defModOk:
    ld c, a
    ld a, [wP4TmpEnAtk]
    sub c
    jr c, .m1
    jr nz, .chkRow
.m1:
    ld a, 1
.chkRow:
    ld b, a
    ; Back Row halves incoming physical damage!
    ld hl, P3C_ID_FLAGS
    add hl, de
    call ReadWRAM3HL
    bit 7, a
    jr z, .doSubHP
    srl b
    ld a, b
    or a
    jr nz, .doSubHP
    inc b
.doSubHP:
    ld a, b
    ld [wP4CmdRes0], a

    ; Subtract B from 16-bit char HP in WRAM3
    ld hl, P3C_HP_LO
    add hl, de
    call ReadWRAM3HL
    sub b
    call WriteWRAM3HL
    jr nc, .cHpOk
    inc hl
    call ReadWRAM3HL
    sub 1
    call WriteWRAM3HL
    jr nc, .cHpOk
    xor a
    call WriteWRAM3HL
    dec hl
    call WriteWRAM3HL
.cHpOk:
    ; If HP == 0, set STAT_KO
    ld hl, P3C_HP_LO
    add hl, de
    call ReadWRAM3HL
    ld b, a
    inc hl
    call ReadWRAM3HL
    or b
    jr nz, .notKO
    ld hl, P3C_STATUS
    add hl, de
    call ReadWRAM3HL
    or STAT_KO
    call WriteWRAM3HL
.notKO:
    ; Mark ACT_TOOK_DMG for Restored growth
    ld a, [wP4CmdArg1]
    and 3
    ld hl, wP4ActFlags
    add l
    ld l, a
    jr nc, .tdNc
    inc h
.tdNc:
    ld a, [hl]
    or ACT_TOOK_DMG
    ld [hl], a

    jp P4CheckPartyWipeImpl

; ---------------------------------------------------------------------------
; 4. P4CastBattleSpellImpl (arg0=char, arg1=spell_id 1..48, arg2=target, arg3=aoe)
; ---------------------------------------------------------------------------
P4CastBattleSpellImpl::
    xor a
    ld [wP4CmdRes0], a
    ld [wP4CmdRes1], a

    ld a, [wP4CmdArg1]
    or a
    ret z
    cp 49
    ret nc

    ; Look up P4SpellDB[(spell_id - 1) * 6]: base_mp, power, acc, elem, flags, eff_type
    dec a
    ld l, a
    ld h, 0
    add hl, hl ; *2
    ld b, h
    ld c, l
    add hl, hl ; *4
    add hl, bc ; *6
    ld bc, P4SpellDB
    add hl, bc
    ld a, [hl+]
    ld [wP4SpMP], a
    ld a, [hl+]
    ld [wP4SpPow], a
    ld a, [hl+]
    ld [wP4SpAcc], a
    ld a, [hl+]
    ld [wP4SpElem], a
    ld a, [hl+]
    ld [wP4SpFlags], a
    ld a, [hl]
    ld [wP4SpEff], a

    ; Read caster INT, SPI, check Silence/Amnesia, deduct MP
    ld a, [wP4CmdArg0]
    call GetP3CharHL
    ld d, h
    ld e, l
    ld hl, P3C_STATUS
    add hl, de
    call ReadWRAM3HL
    and STAT_SILENCE | STAT_SLEEP | STAT_PARALYZE | STAT_STONE | STAT_KO
    ret nz

    ld hl, P3C_INT
    add hl, de
    call ReadWRAM3HL
    ld [wP4SpInt], a
    ld hl, P3C_SPI
    add hl, de
    call ReadWRAM3HL
    ld [wP4SpSpi], a

    ; Deduct base_mp from caster MP (if enough)
    ld hl, P3C_MP_LO
    add hl, de
    call ReadWRAM3HL
    ld b, a
    ld a, [wP4SpMP]
    ld c, a
    ld a, b
    sub c
    jr nc, .mpOk
    inc hl
    call ReadWRAM3HL
    or a
    ret z ; Not enough MP!
    dec a
    call WriteWRAM3HL
    dec hl
    ld a, b
    sub c
.mpOk:
    call WriteWRAM3HL

    ; Mark ACT_MAGIC for Restored growth
    ld a, [wP4CmdArg0]
    and 3
    ld hl, wP4ActFlags
    add l
    ld l, a
    jr nc, .amNc
    inc h
.amNc:
    ld a, [hl]
    or ACT_MAGIC
    ld [hl], a

    ; Find cast spell_id (wP4CmdArg1) inside caster's P3C_SPELLS (0..15); default 0
    push de
    ld hl, P3C_SPELLS
    add hl, de
    ld a, [wP4CmdArg1]
    ld c, a ; C = spell_id
    ld b, 0 ; B = slot 0..15
.findSpSlot:
    call ReadWRAM3HL
    cp c
    jr z, .spSlotFound
    inc hl
    inc b
    ld a, b
    cp 16
    jr nz, .findSpSlot
    ld b, 0 ; fallback slot 0 if not in spell list
.spSlotFound:
    ld a, [wP4CmdArg0]
    and 3
    ld hl, wP4ActSpellSlot
    add l
    ld l, a
    jr nc, .ssNc
    inc h
.ssNc:
    ld [hl], b
    ; Increment NES Bank 5 per-slot spell cast count ($7CF7)
    ld a, [wP4CmdArg0]
    and 3
    swap a
    and $F0
    add b
    ld hl, wP4GrSpCnt
    add l
    ld l, a
    jr nc, .gscNc
    inc h
.gscNc:
    ld a, [hl]
    inc a
    jr z, .gscCap
    ld [hl], a
.gscCap:
    ; Increment White (SPI, $7D43) or Black (INT, $7D3F) cast count using P4WhiteSpellMask
    ld a, [wP4CmdArg1]
    dec a
    cp 48
    jr nc, .gwbDone
    ld c, a
    srl a
    srl a
    srl a
    ld hl, P4WhiteSpellMask
    add l
    ld l, a
    jr nc, .gwmNc
    inc h
.gwmNc:
    ld a, c
    and 7
    ld c, [hl]
    jr z, .gwmBit
.gwmSh:
    srl c
    dec a
    jr nz, .gwmSh
.gwmBit:
    ld a, [wP4CmdArg0]
    and 3
    bit 0, c
    jr z, .gIsBlk
    ld hl, wP4GrWhtCnt
    jr .gwbInc
.gIsBlk:
    ld hl, wP4GrBlkCnt
.gwbInc:
    add l
    ld l, a
    jr nc, .gwbNc
    inc h
.gwbNc:
    ld a, [hl]
    inc a
    jr z, .gwbDone
    ld [hl], a
.gwbDone:
    pop de

    ; Exact NES Bank 12 $B52C spell accuracy:
    ; accuracy = min(255, max(0, stat - pen) + base_acc)
    ; stat = SPI (White) or INT (Black); pen = Head+Body+Arms+RHand+LHand ($8004[4]+$80FE[5]);
    ; base_acc = P4SpellDB byte 2 aligned to NES Bank 12 $85D9 byte 1.
    call .applyEquipMagicPen

    ; Dispatch by effect type
    ld a, [wP4SpEff]
    cp EFF_DMG
    jp z, .doSpellDmg
    cp EFF_HEAL
    jp z, .doSpellHeal
    cp EFF_BUFF
    jp z, .doSpellBuff
    cp EFF_INSTANT
    jp z, .doSpellInstant
    cp EFF_DRAIN
    jp z, .doSpellDrain
    jp .doSpellStatus

.applyEquipMagicPen:
    push bc
    ld b, 0
    ld hl, P3C_EQ_HEAD
    add hl, de
    call ReadWRAM3HL
    call GetArmorMagicPenFromID
    add b
    jr nc, .amp1
    ld a, 255
.amp1:
    ld b, a
    ld hl, P3C_EQ_BODY
    add hl, de
    call ReadWRAM3HL
    call GetArmorMagicPenFromID
    add b
    jr nc, .amp2
    ld a, 255
.amp2:
    ld b, a
    ld hl, P3C_EQ_ARMS
    add hl, de
    call ReadWRAM3HL
    call GetArmorMagicPenFromID
    add b
    jr nc, .amp3
    ld a, 255
.amp3:
    ld b, a
    ld hl, P3C_EQ_RHAND
    add hl, de
    call ReadWRAM3HL
    call GetWeaponMagicPenFromID
    add b
    jr nc, .amp4
    ld a, 255
.amp4:
    ld b, a
    ld hl, P3C_EQ_LHAND
    add hl, de
    call ReadWRAM3HL
    call GetWeaponMagicPenFromID
    add b
    jr nc, .amp5
    ld a, 255
.amp5:
    ld b, a             ; B = total equipment magic-interference penalty (0..255)
    ; Select caster stat per NES Bank 12 $B3F6..$B40C: White -> SPI, Black -> INT
    ld a, [wP4CmdArg1]  ; spell_id (1..48)
    dec a               ; 0..47
    ld c, a
    srl a
    srl a
    srl a               ; byte index 0..5
    ld hl, P4WhiteSpellMask
    add l
    ld l, a
    jr nc, .wmNc
    inc h
.wmNc:
    ld a, c
    and 7               ; bit index 0..7
    ld c, [hl]
    jr z, .wmBitOk
.wmShift:
    srl c
    dec a
    jr nz, .wmShift
.wmBitOk:
    bit 0, c
    jr z, .useInt
    ld a, [wP4SpSpi]
    jr .gotStat
.useInt:
    ld a, [wP4SpInt]
.gotStat:
    sub b               ; max(0, stat - pen)
    jr nc, .statOk
    xor a
.statOk:
    ld c, a
    ld a, [wP4SpAcc]    ; base_acc from P4SpellDB (NES Bank 12 $85D9 b1)
    add c
    jr nc, .ampOk
    ld a, 255
.ampOk:
    ld [wP4SpAcc], a
    pop bc
    ret


.doSpellDmg:
    ; Exact NES Bank 12 $B54C / $BD11..$BD5B / $BC0F..$BC77 player spell-damage pipeline:
    ;   1) spell_lv = clamp(P3_SPLV_BASE[caster*16 + slot], 1, 16)
    ;   2) sp_pow = wP4SpPow (halved if AoE, min 1)
    ;   3) atk_hits = 0 if resist ($BDBC), spell_lv if weak ($BDCC),
    ;      else P4RollAiSuccesses(spell_lv, wP4SpAcc) ($BD7F)
    ;   4) mdef_blocks = P4RollAiSuccesses(EN_MDEF, 50) ($BD9C proxy for legacy 1-byte EN_MDEF)
    ;   5) total_hits = spell_lv + max(0, atk_hits - mdef_blocks) ($B5A1 / $BD1F..$BD2C)
    ;   6) dmg = sum_{i=1..total_hits} (sp_pow + ((rng * (sp_pow + 1)) >> 8)), clamped 255
    ;   7) Weak: dmg <<= 1 ($BD3F); Resist: dmg >>= 1 ($BD4D)
    ld a, [wP4CmdArg0]
    and 3
    ld b, a             ; B = caster (0..3)
    ld hl, wP4ActSpellSlot
    add l
    ld l, a
    jr nc, .dsSsNc
    inc h
.dsSsNc:
    ld c, [hl]          ; C = spell slot (0..15)
    ld a, b
    swap a
    add c
    ld hl, P3_SPLV_BASE
    add l
    ld l, a
    jr nc, .dsLvNc
    inc h
.dsLvNc:
    call ReadWRAM3HL    ; A = spell_lv (0..16)
    or a
    jr nz, .dsLvOk
    inc a               ; min lv 1
.dsLvOk:
    cp 16
    jr c, .dsLvCapOk
    ld a, 16
.dsLvCapOk:
    ld [wP4TmpAiLv], a
    ld a, [wP4SpAcc]
    ld [wP4TmpAiAcc], a
    ld a, [wP4SpPow]
    ld b, a
    ld a, [wP4CmdArg3]
    or a
    jr z, .singleDmg
    srl b               ; AoE multi-target penalty: halve per-hit power (min 1)
    ld a, b
    or a
    jr nz, .aoePowOk
    inc a
.aoePowOk:
    ld [wP4TmpAiPow], a

    ; Loop all enemies 0..wP4EnemyCount-1
    xor a
    ld [wP4TmpIdx], a
    ld [wP4TmpTotal], a
.aoeLp:
    ld a, [wP4TmpIdx]
    call .hitOneEnemyMagic
    ld b, a
    ld a, [wP4TmpIdx]
    or a
    jr nz, .notFirst
    ld a, b
    ld [wP4CmdRes0], a ; first target dmg
.notFirst:
    ld a, [wP4TmpTotal]
    add b
    jr nc, .aoeTotOk
    ld a, 255
.aoeTotOk:
    ld [wP4TmpTotal], a
    ld a, [wP4TmpIdx]
    inc a
    ld [wP4TmpIdx], a
    ld b, a
    ld a, [wP4EnemyCount]
    cp b
    jr nz, .aoeLp
    ld a, [wP4TmpTotal]
    ld [wP4CmdRes1], a
    ret

.singleDmg:
    ld a, b
    or a
    jr nz, .sPowOk
    inc a
.sPowOk:
    ld [wP4TmpAiPow], a
    ld a, [wP4CmdArg2]
    call .hitOneEnemyMagic
    ld [wP4CmdRes0], a
    ld [wP4CmdRes1], a
    ret

; Apply exact NES Bank 12 $BD11..$BD5B / $BC0F..$BC77 magic damage to enemy A
.hitOneEnemyMagic:
    call GetEnemyHL
    ld d, h
    ld e, l
    ld hl, EN_HP_LO
    add hl, de
    ld a, [hl+]
    or [hl]
    ret z

    ; Check resistance ($BDBC) and weakness ($BDCC)
    ld hl, EN_RESIST
    add hl, de
    ld a, [wP4SpElem]
    and [hl]
    jr nz, .dsResAtk    ; resist: atk_hits = 0
    ld hl, EN_WEAK
    add hl, de
    ld a, [wP4SpElem]
    and [hl]
    jr nz, .dsWeakAtk   ; weak: atk_hits = spell_lv
    push de
    ld a, [wP4TmpAiLv]
    ld b, a
    ld a, [wP4SpAcc]
    ld [wP4TmpAiAcc], a
    call P4RollAiSuccesses
    pop de
    jr .dsGotAtk
.dsResAtk:
    xor a
    jr .dsGotAtk
.dsWeakAtk:
    ld a, [wP4TmpAiLv]
.dsGotAtk:
    ld [wP4TmpAiHits], a

    ; mdef_blocks ($BD9C): exact split P4RollAiSuccesses(wP4EnMdefCnt[slot], EN_MDEF)
    push de
    ld hl, EN_MDEF
    add hl, de
    ld a, [hl]          ; A = mdef_pct (0..100)
    ld [wP4TmpAiAcc], a
    ld a, [wP4TmpIdx]
    ld c, a
    ld a, [wP4CmdArg3]
    or a
    jr nz, .mdefGotSlot ; AoE: use loop slot wP4TmpIdx
    ld a, [wP4CmdArg2]
    ld c, a             ; Single: use target slot wP4CmdArg2
.mdefGotSlot:
    ld a, c
    and 7
    ld hl, wP4EnMdefCnt
    add l
    ld l, a
    jr nc, .mdIdxNc
    inc h
.mdIdxNc:
    ld b, [hl]          ; B = mdef_blk (roll count)
    call P4RollAiSuccesses
    ld c, a
    pop de

    ; total_hits = spell_lv + max(0, atk_hits - mdef_blocks) ($B5A1 / $BD1F..$BD2C)
    ld a, [wP4TmpAiHits]
    sub c
    jr nc, .dsNetOk
    xor a
.dsNetOk:
    ld c, a
    ld a, [wP4TmpAiLv]
    add c
    jr nc, .dsTotHitsOk
    ld a, 255
.dsTotHitsOk:
    ld b, a             ; B = total_hits (guaranteed >= spell_lv)

    ; Accumulate per-hit damage ($BC0F..$BC77): sp_pow + ((rng * (sp_pow + 1)) >> 8)
    xor a
    ld c, a             ; C = total_dmg (clamped 0..255)
.dsHitLp:
    ld a, b
    or a
    jr z, .dsHitDone
    push bc
    push de
    call P4NextRng
    ld e, a
    ld a, [wP4TmpAiPow]
    cp 255
    jr z, .dsVarMax
    inc a
    call P4Mul8x8Hi
    jr .dsVarOk
.dsVarMax:
    ld a, e
.dsVarOk:
    ld d, a
    ld a, [wP4TmpAiPow]
    add d
    jr nc, .dsOneHitOk
    ld a, 255
.dsOneHitOk:
    pop de
    pop bc
    add c
    jr nc, .dsSumOk
    ld a, 255
.dsSumOk:
    ld c, a
    dec b
    jr .dsHitLp
.dsHitDone:
    ld b, c
    ; Weakness ($BD3F): 2x damage
    ld hl, EN_WEAK
    add hl, de
    ld a, [wP4SpElem]
    and [hl]
    jr z, .chkRes
    sla b
    jr nc, .dsElemDone
    ld b, 255
    jr .dsElemDone
.chkRes:
    ; Resistance ($BD4D): 0.5x damage
    ld hl, EN_RESIST
    add hl, de
    ld a, [wP4SpElem]
    and [hl]
    jr z, .dsElemDone
    srl b
.dsElemDone:
    ld a, b
.mSubHp:
    ld b, a
    ld hl, EN_HP_LO
    add hl, de
    ld a, [hl]
    sub b
    ld [hl+], a
    jr nc, .mHpOk
    ld a, [hl]
    sub 1
    ld [hl], a
    jr nc, .mHpOk
    xor a
    ld [hl-], a
    ld [hl], a
.mHpOk:
    ld a, b
    ret

.doSpellHeal:
    ; Saturating 8-bit heal amount: min(255, wP4SpPow + 16 + wP4SpSpi)
    ld a, [wP4SpPow]
    add 16
    jr nc, .hlPowOk
    ld a, 255
.hlPowOk:
    ld b, a
    ld a, [wP4SpSpi]
    add b
    jr nc, .hlAmtOk
    ld a, 255
.hlAmtOk:
    ld [wP4CmdRes0], a
    ld b, a                ; B = heal amount (0..255)
    ld a, [wP4CmdArg2]
    call GetP3CharHL
    ld d, h
    ld e, l                ; DE = char base in WRAM3
    ; 16-bit add: cur_hp += B
    ld hl, P3C_HP_LO
    add hl, de
    call ReadWRAM3HL
    add b
    ld c, a                ; C = new_hp_lo
    inc hl
    call ReadWRAM3HL
    adc 0
    ld b, a                ; B = new_hp_hi
    jr nc, .hlNoOv
    ld b, $FF
    ld c, $FF
.hlNoOv:
    ; Clamp 16-bit new_hp <= max_hp
    ld hl, P3C_MAXHP_HI
    add hl, de
    call ReadWRAM3HL       ; A = max_hp_hi
    cp b
    jr c, .hlClampMax      ; max_hi < new_hi -> clamp
    jr nz, .hlStore        ; max_hi > new_hi -> ok
    ld hl, P3C_MAXHP_LO
    add hl, de
    call ReadWRAM3HL       ; A = max_hp_lo
    cp c
    jr nc, .hlStore        ; max_lo >= new_lo -> ok
.hlClampMax:
    ld hl, P3C_MAXHP_LO
    add hl, de
    call ReadWRAM3HL
    ld c, a
    inc hl
    call ReadWRAM3HL
    ld b, a
.hlStore:
    ld hl, P3C_HP_LO
    add hl, de
    ld a, c
    call WriteWRAM3HL
    inc hl
    ld a, b
    call WriteWRAM3HL
    ret

.doSpellBuff:
    ; NES Bank 12 $B68E -> $B6F4 -> $B70C..$B721:
    ; Barrier (GBC id 19, NES eff $0C) & Wall (GBC id 20, NES eff $0B) set the
    ; lowest clamp(spell_lv, 1, 8) bits (0..N-1) of wP4CharBuffs[target_slot]
    ; ($A1+$05) via $900A (ORA $9020,X). Exact mirror of Dispel ($B7D1 / $900E).
    ld a, [wP4CmdArg1]
    cp 13
    jp z, .doPartyProtectBuff
    cp 14
    jp z, .doPartyShellBuff
    cp 15
    jp z, .doPartyBlinkBuff
    cp 16
    jp z, .doPartyHasteBuff
    cp 17
    jp z, .doPartyBerserkBuff
    cp 18
    jp z, .doPartyResistBuff  ; Aura: elemental/status buff mask in wP4CharBuffs
    cp 19
    jp z, .doPartyResistBuff
    cp 20
    jp z, .doPartyResistBuff
    cp 21
    jp z, .doEnemyDispelBuff
    ld a, [wP4CmdArg2]
    call GetEnemyHL
    ld bc, EN_BUFF
    add hl, bc
    ld a, [wP4SpElem]
    ld [hl], a
    ld a, 1
    ld [wP4CmdRes0], a
    ret

; Shared helper for NES Bank 12 $B77F/$B789/$B64E/$B80A additive stat buffs:
;   HL = base array (wP4CharDefMod / MdefMod / EvaMod / AtkMod), C = per-success power
;   NES Bank 12 $85D9 (0-based indices) & $BE1E handlers verified from ROM:
;     - Blink   (GBC 15, NES idx $24, eff $07 @ $B64E): b2 (pow) = 20
;     - Berserk (GBC 17, NES idx $11, eff $15 @ $B789): b2 (pow) =  5
;     - Protect (GBC 13, NES idx $19, eff $0E @ $B80A): adds +1 * successes to target[$00] (DEF)
;       (note: idx $1A, eff $0A @ $B77F has pow=0 in $85D9; $B80A handles eff $0E/$0F)
;     - Shell   (GBC 14, NES idx $1B, eff $0F @ $B80A): adds +1 * successes to target[$03] (MDEF)
;   1) successes = P4RollAiSuccesses(spell_lv, wP4SpAcc) ($BD7F)
;   2) If successes == 0: miss (returns 0 in wP4CmdRes0)
;   3) target_mod = min(255, target_mod + C * successes)
.doPartyProtectBuff:
    ld hl, wP4CharDefMod
    ld c, 1             ; exact NES Bank 12 $B80A eff $0E (idx $19): target[$00] += successes
    jr .doPartyStatBuffCommon
.doPartyShellBuff:
    ld hl, wP4CharMdefMod
    ld c, 1             ; exact NES Bank 12 $B80A eff $0F (idx $1B): target[$03] += successes
    jr .doPartyStatBuffCommon
.doPartyBlinkBuff:
    ld hl, wP4CharEvaMod
    ld c, 20            ; exact NES Bank 12 $85D9 idx $25 (eff $07) pow=20
    jr .doPartyStatBuffCommon
.doPartyBerserkBuff:
    ld hl, wP4CharAtkMod
    ld c, 5             ; exact NES Bank 12 $85D9 idx $12 (eff $15) pow=5
.doPartyStatBuffCommon:
    push hl             ; save array base
    push bc             ; save C = per-success delta
    ld a, [wP4CmdArg0]
    and 3
    ld b, a             ; B = caster (0..3)
    ld hl, wP4ActSpellSlot
    add l
    ld l, a
    jr nc, .psbSsNc
    inc h
.psbSsNc:
    ld c, [hl]          ; C = spell slot (0..15)
    ld a, b
    swap a
    add c
    ld hl, P3_SPLV_BASE
    add l
    ld l, a
    jr nc, .psbLvNc
    inc h
.psbLvNc:
    call ReadWRAM3HL    ; A = spell_lv
    or a
    jr nz, .psbLvOk
    inc a
.psbLvOk:
    ld b, a
    ld a, [wP4SpAcc]
    ld [wP4TmpAiAcc], a
    call P4RollAiSuccesses ; A = successes
    pop bc              ; C = per-success delta
    pop hl              ; HL = array base
    or a
    jr nz, .psbHit
    xor a
    ld [wP4CmdRes0], a
    ret
.psbHit:
    ; Compute B = min(255, A * C)
    ld d, a             ; D = successes
    xor a
.psbMulLp:
    add c
    jr nc, .psbMulNc
    ld a, 255
    jr .psbMulDone
.psbMulNc:
    dec d
    jr nz, .psbMulLp
.psbMulDone:
    ld b, a             ; B = total bonus
    ld a, [wP4CmdArg2]
    and 3
    add l
    ld l, a
    jr nc, .psbIdxNc
    inc h
.psbIdxNc:
    ld a, [hl]
    add b
    jr nc, .psbSatOk
    ld a, 255
.psbSatOk:
    ld [hl], a
    ld [wP4CmdRes0], a
    ret

.doEnemyDispelBuff:
    ; Player Dispel (GBC id 21): clears EN_BUFF on target enemy
    ld a, [wP4CmdArg2]
    call GetEnemyHL
    ld bc, EN_BUFF
    add hl, bc
    xor a
    ld [hl], a
    ld a, 1
    ld [wP4CmdRes0], a
    ret
.doPartyHasteBuff:
    ; Exact NES Bank 12 Haste (eff $06 @ $B60D..$B633):
    ;   1) successes = P4RollAiSuccesses(spell_lv, wP4SpAcc) ($BD7F)
    ;   2) If successes == 0: miss (leave wP4CharHitMod unchanged)
    ;   3) new_mod = min(255, 20 + successes)
    ;   4) Update wP4CharHitMod[target_slot] ONLY if new_mod > current ($B636 / BCS)
    ld a, [wP4CmdArg0]
    and 3
    ld b, a             ; B = caster (0..3)
    ld hl, wP4ActSpellSlot
    add l
    ld l, a
    jr nc, .phbSsNc
    inc h
.phbSsNc:
    ld c, [hl]          ; C = spell slot (0..15)
    ld a, b
    swap a              ; caster * 16
    add c
    ld hl, P3_SPLV_BASE
    add l
    ld l, a
    jr nc, .phbLvNc
    inc h
.phbLvNc:
    call ReadWRAM3HL    ; A = spell_lv
    or a
    jr nz, .phbLvOk
    inc a               ; clamp min 1
.phbLvOk:
    ld b, a             ; B = spell_lv (roll count)
    ld a, [wP4SpAcc]
    ld [wP4TmpAiAcc], a
    call P4RollAiSuccesses ; A = successes (0..spell_lv)
    or a
    jr nz, .phbHit
    xor a
    ld [wP4CmdRes0], a
    ret
.phbHit:
    add 20              ; new_mod = 20 + successes
    jr nc, .phbCapOk
    ld a, 255
.phbCapOk:
    ld b, a             ; B = candidate new_mod
    ld a, [wP4CmdArg2]
    and 3
    ld hl, wP4CharHitMod
    add l
    ld l, a
    jr nc, .phbHmNc
    inc h
.phbHmNc:
    ld a, [hl]          ; A = current wP4CharHitMod[target]
    cp b
    jr nc, .phbDone     ; skip if current >= new_mod ($B620: BCS)
    ld [hl], b
    ld a, b
.phbDone:
    ld [wP4CmdRes0], a
    ret
.doPartyResistBuff:
    ; Read caster spell_lv from P3_SPLV_BASE + caster*16 + wP4ActSpellSlot[caster]
    ld a, [wP4CmdArg0]
    and 3
    ld b, a             ; B = caster (0..3)
    ld hl, wP4ActSpellSlot
    add l
    ld l, a
    jr nc, .prbSsNc
    inc h
.prbSsNc:
    ld c, [hl]          ; C = spell slot (0..15)
    ld a, b
    swap a              ; caster * 16
    add c
    ld hl, P3_SPLV_BASE
    add l
    ld l, a
    jr nc, .prbLvNc
    inc h
.prbLvNc:
    call ReadWRAM3HL    ; A = spell_lv (0..16)
    or a
    jr nz, .prbLvNz
    inc a               ; treat 0 as level 1 (1 bit)
.prbLvNz:
    cp 9
    jr c, .prbLvOk
    ld a, 8             ; NES $B713: clamp max 8 bits (0..7)
.prbLvOk:
    ld b, a             ; B = 1..8
    xor a               ; build mask = (1 << B) - 1 (exact $900A loop)
.prbMaskLp:
    scf
    rla
    dec b
    jr nz, .prbMaskLp
    ld c, a             ; C = bitmask to OR into wP4CharBuffs
    ld a, [wP4CmdArg3]
    or a
    jr z, .prbSingle
    ; AoE: apply to all 4 party slots
    ld hl, wP4CharBuffs
    ld b, 4
.prbAoeLp:
    ld a, [hl]
    or c
    ld [hl+], a
    dec b
    jr nz, .prbAoeLp
    jr .prbDone
.prbSingle:
    ld a, [wP4CmdArg2]
    and 3
    ld hl, wP4CharBuffs
    add l
    ld l, a
    jr nc, .prbTgtNc
    inc h
.prbTgtNc:
    ld a, [hl]
    or c
    ld [hl], a
.prbDone:
    ld a, c
    ld [wP4CmdRes0], a
    ret

.doSpellInstant:
    ld a, [wP4CmdArg2]
    call GetEnemyHL
    ld d, h
    ld e, l
    ld hl, EN_IMMUNE
    add hl, de
    ld a, [wP4SpElem]
    and [hl]
    ret nz ; Immune!
    call P4NextRng
    and $7F
    ld b, a
    ld a, [wP4SpAcc]
    cp b
    ret c ; Missed!
    ; Instant KO!
    ld hl, EN_HP_LO
    add hl, de
    xor a
    ld [hl+], a
    ld [hl], a
    ld a, 1
    ld [wP4CmdRes0], a
    ret

.doSpellDrain:
    ld a, [wP4SpPow]
    ld [wP4SpRaw], a
    ld a, [wP4CmdArg2]
    call .hitOneEnemyMagic
    ld [wP4CmdRes0], a
    ret

.doSpellStatus:
    ld a, [wP4CmdArg2]
    call GetEnemyHL
    ld d, h
    ld e, l
    call P4NextRng
    and $7F
    ld b, a
    ld a, [wP4SpAcc]
    cp b
    ret c ; Missed!
    ; Set status bit (wP4SpElem holds status mask for EFF_STATUS spells!)
    ld hl, EN_STAT_LO
    add hl, de
    ld a, [wP4SpElem]
    or [hl]
    ld [hl], a
    ld a, 1
    ld [wP4CmdRes0], a
    ret

; ---------------------------------------------------------------------------
; 5. P4TickStatusesImpl - ticks Poison damage & Sleep/Paralyze/Confuse expiry
; ---------------------------------------------------------------------------
P4TickStatusesImpl::
    xor a
    ld [wP4CmdRes0], a
    ld [wP4CmdRes1], a
    ld [wP4TmpIdx], a
.enLp:
    ld a, [wP4TmpIdx]
    call GetEnemyHL
    ld d, h
    ld e, l
    ld hl, EN_HP_LO
    add hl, de
    ld a, [hl+]
    or [hl]
    jr z, .nextEn

    ; Poison tick: max(1, maxHP >> 4)
    ld hl, EN_STAT_LO
    add hl, de
    ld a, [hl]
    bit 0, a ; STAT_POISON
    jr z, .chkExp
    ld hl, EN_MAXHP_LO
    add hl, de
    ld a, [hl]
    swap a
    and $0F
    or a
    jr nz, .pOk
    inc a
.pOk:
    ld b, a
    ld [wP4CmdRes0], a
    ld hl, EN_HP_LO
    add hl, de
    ld a, [hl]
    sub b
    ld [hl+], a
    jr nc, .chkExp
    ld a, [hl]
    sub 1
    ld [hl], a
    jr nc, .chkExp
    xor a
    ld [hl-], a
    ld [hl], a

.chkExp:
    ; Sleep/Paralyze/Confuse expiry check: (P4NextRng() & $03) == 0 -> expires!
    ld hl, EN_STAT_LO
    add hl, de
    ld a, [hl]
    and STAT_SLEEP | STAT_PARALYZE | STAT_CONFUSE
    jr z, .nextEn
    push hl
    call P4NextRng
    pop hl
    and $03
    jr nz, .nextEn
    ld a, [hl]
    and ~(STAT_SLEEP | STAT_PARALYZE | STAT_CONFUSE)
    ld [hl], a
    ld a, 1
    ld [wP4CmdRes1], a

.nextEn:
    ld a, [wP4TmpIdx]
    inc a
    ld [wP4TmpIdx], a
    ld b, a
    ld a, [wP4EnemyCount]
    cp b
    jr nz, .enLp
    ret

; ---------------------------------------------------------------------------
; 6. P4TryFleeImpl - exact NES Bank 12 $A7B3-$A7CC flee check
;   arg0 = fleeing char slot (0..3; default 0 = leader)
;   1) If wP4NoRun != 0 ($7B4B): fail (0)
;   2) If wP4InitType == 2 ($7B4A preemptive): auto-succeed (1)
;   3) Else: rand(0..100) < char.AGI -> succeed (1), else fail (0)
; ---------------------------------------------------------------------------
P4TryFleeImpl::
    ld a, [wP4NoRun]
    or a
    jr nz, .fail
    ld a, [wP4InitType]
    cp 2
    jr z, .fled
    ld a, [wP4CmdArg0]
    call GetP3CharHL
    ld de, P3C_AGI
    add hl, de
    call ReadWRAM3HL
    ld c, a ; C = fleeing char AGI (NES ($9F)+$01)
    ld a, 100
    call P4RandInclusive ; 0..100 inclusive (NES Bank 15 $FD11 X=0 A=$64)
    cp c
    jr c, .fled
.fail:
    xor a
    ld [wP4CmdRes0], a
    ret
.fled:
    ld a, BRES_FLED
    ld [wP4BattleResult], a
    ld a, 1
    ld [wP4CmdRes0], a
    ret

; ---------------------------------------------------------------------------
; 7. P4FinalizeVictoryImpl - Gil, Drop Table, Restored v1.0d Growth, Fanfare
; ---------------------------------------------------------------------------
P4FinalizeVictoryImpl::
    ; Sum 16-bit Gil across ALL defeated enemies in formation & read Enemy 0 drop table
    xor a
    ld [wP4TotalGil], a
    ld [wP4TotalGil + 1], a
    ld [wP4DroppedItem], a
    ld [wP4CmdRes1], a
    ld [wP4TmpIdx], a

    ld a, [wP4EnemyCount]
    or a
    jp z, .gilDone
    cp 9
    jr c, .gilCntOk
    ld a, 8
.gilCntOk:
    ld e, a ; E = clamped enemy count (1..8)
.gilSumLp:
    push de
    ld a, [wP4TmpIdx]
    call GetEnemyHL
    ; Unified NES Bank 5 drop & Gil lookup ($A9D3) for all enemies
    ; Real NES Bank 5 drop & Gil lookup ($A9D3):
    ;   drop_groups[$B780] -> drop_lists[$B800] (8 slots)
    ;   roll = RNG(0..99), scan Y = 7..0 against thresholds[$AA4F] = [100,80,60,40,30,20,10,5]
    ;   entry >= $F0 -> add gil_table[$B9E0 + (entry & $0F) * 2] to wP4TotalGil
    ;   entry <  $F0 -> if nonzero, record wP4DroppedItem/wP4CmdRes1 & call P3InvAddItem
    ld a, [hl] ; EN_ID (NES monster id 0..127)
    cp 128
    jp nc, .gilNext
    ld e, a
    ld d, 0
    ld hl, P4NesDropGroups
    add hl, de
    ld l, [hl] ; drop_group_id (0..59)
    ld h, 0
    add hl, hl ; * 2
    add hl, hl ; * 4
    add hl, hl ; * 8
    ld de, P4NesDropLists
    add hl, de
    push hl    ; save drop list base ptr

    ; roll = P4NextRng() % 100 (0..99)
    call P4NextRng
.nesMod100:
    cp 100
    jr c, .nesModDone
    sub 100
    jr .nesMod100
.nesModDone:
    ld c, a    ; C = roll (0..99)

    ; Scan Y = 7 down to 0 until thresholds[Y] >= roll
    ld b, 7
    ld hl, P4NesDropThresholds + 7
.nesThLp:
    ld a, [hl] ; threshold[B]
    cp c       ; threshold >= roll ? (carry clear)
    jr nc, .nesThHit
    dec hl
    dec b
    jr nz, .nesThLp
.nesThHit:
    pop hl     ; HL = drop list base
    ld e, b
    ld d, 0
    add hl, de
    ld a, [hl] ; entry = drop_list[B]
    cp $F0
    jr c, .nesItemDrop
    ; Gil drop (>= $F0)
    and $0F
    add a      ; * 2 (uint16 LE index)
    ld e, a
    ld d, 0
    ld hl, P4NesGilTable
    add hl, de
    ld a, [hl+]
    ld c, a
    ld b, [hl] ; BC = exact NES Gil payout
    ld a, [wP4TotalGil]
    add c
    ld [wP4TotalGil], a
    ld a, [wP4TotalGil + 1]
    adc b
    ld [wP4TotalGil + 1], a
    jr .gilNext
.nesItemDrop:
    ; Item drop (< $F0); $00 means no drop (e.g. Emperor 2 #127)
    or a
    jr z, .gilNext
    ld [wP4DroppedItem], a
    ld [wP4CmdRes1], a
    ld [wP3CmdArg0], a
    ld a, 1
    ld [wP3CmdArg1], a
    ld a, 6 ; P3InvAddItem (returns 1 safely if inventory full)
    call P3DispatchCmd
    jr .gilNext
.gilNext:
    pop de
    ld a, [wP4TmpIdx]
    inc a
    ld [wP4TmpIdx], a
    cp e
    jp nz, .gilSumLp
.gilDone:
    ld a, [wP4TotalGil]
    ld [wP4CmdRes0], a

    ; Add full 16-bit wP4TotalGil to WRAM3 P3_META_BASE
    ld hl, P3_META_BASE
    call ReadWRAM3HL
    ld b, a
    ld a, [wP4TotalGil]
    add b
    call WriteWRAM3HL
    push af
    inc hl
    call ReadWRAM3HL
    ld b, a
    pop af
    ld a, [wP4TotalGil + 1]
    adc b
    call WriteWRAM3HL

    ; Bank 5 drop/Gil already rolled per enemy inside .gilSumLp

    ; Apply exact NES Bank 5 ($A480-$A4B1, $A526-$A8F8) + Bank 12 ($AC94-$ACD4) growth
    call P4ApplyNesGrowth

    ld a, BRES_VICTORY
    ld [wP4BattleResult], a
    ld a, BGM_VICTORY
    jp PlayBGM

; ---------------------------------------------------------------------------
; 8. P4CheckPartyWipeImpl - checks if all 4 party members are KO/HP==0 -> GAME OVER
; ---------------------------------------------------------------------------
P4CheckPartyWipeImpl::
    ld b, 0 ; char 0..3
.lp:
    ld a, b
    call GetP3CharHL
    ld de, P3C_HP_LO
    add hl, de
    call ReadWRAM3HL
    ld c, a
    inc hl
    call ReadWRAM3HL
    or c
    jr nz, .alive
    inc b
    ld a, b
    cp 4
    jr nz, .lp
    ; All 4 party members wiped!
    ld a, BRES_GAMEOVER
    ld [wP4BattleResult], a
    ld a, 1
    ld [wP4CmdRes0], a
    ret
.alive:
    xor a
    ld [wP4CmdRes0], a
    ret

; ---------------------------------------------------------------------------
; Static Battle Databases (Formations, Monsters, Drops, All 48 NES Spells)
; ---------------------------------------------------------------------------
; Formations (9 bytes each: count, mon_id[0..7])
P4FormationTable:
    db 2,  0,  0,  0,  0,  0,  0,  0,  0 ; 0: 2 x LegEater (NES #0)
    db 8, 95, 95, 95, 95,  2,  2,  2,  2 ; 1: 8-Enemy Swarm (4 x Goblin #95 + 4 x Hornet #2)
    db 1, 22,  0,  0,  0,  0,  0,  0,  0 ; 2: Zombie (NES #22)
    db 1, 78,  0,  0,  0,  0,  0,  0,  0 ; 3: BlkFlan (NES #78)
    db 1,103,  0,  0,  0,  0,  0,  0,  0 ; 4: Sergeant (NES #103)

; All 48 FF2 NES Spells (6 bytes each: base_mp, power, acc, elem_or_stat, flags, effect_type)
P4SpellDB:
    db 1, 20,  50, 0,           3, EFF_HEAL    ;  1: Cure
    db 5,  0,  50, 0,           2, EFF_HEAL    ;  2: Life
    db 3,  0,  50, 0,           2, EFF_HEAL    ;  3: Esuna
    db 4,  0,    0, ELEM_DEATH,  0, EFF_INSTANT ;  4: Teleport
    db 4,  0,    0, ELEM_DEATH,  0, EFF_INSTANT ;  5: Warp
    ; Verified NES Bank 12 $85D9 power bytes (eff $01): Fire=$01(10), Blizzard=$02(10), Thunder=$03(10), Scourge=$04(10), Flare=$07(20)
    db 1, 10,   0, ELEM_FIRE,   1, EFF_DMG     ;  6: Fire
    db 1, 10,   0, ELEM_ICE,    1, EFF_DMG     ;  7: Blizzard
    db 1, 10,   0, ELEM_BOLT,   1, EFF_DMG     ;  8: Thunder
    db 2, 10,   0, ELEM_POISON, 1, EFF_DMG     ;  9: Scourge
    db 5, 20,   0, ELEM_NONE,   1, EFF_DMG     ; 10: Flare
    db 5, 15,   0, ELEM_NONE,   1, EFF_DMG     ; 11: Holy (NES $85D9 idx $26, eff $01, pow=15)
    db 8, 25,  50, ELEM_NONE,   1, EFF_DMG     ; 12: Ultima (NES $85D9 idx $28, eff $1C, pow=25)
    db 2,  0,  50, $01,         3, EFF_BUFF    ; 13: Protect
    db 2,  0,  50, $02,         3, EFF_BUFF    ; 14: Shell
    db 2,  0,  50, $04,         3, EFF_BUFF    ; 15: Blink
    db 3,  0,  50, $08,         3, EFF_BUFF    ; 16: Haste
    db 3,  0,  50, $10,         3, EFF_BUFF    ; 17: Berserk
    db 3,  0,  50, $20,         3, EFF_BUFF    ; 18: Aura
    db 3,  0,  50, $40,         3, EFF_BUFF    ; 19: Barrier
    db 4,  0,  50, $80,         3, EFF_BUFF    ; 20: Wall
    db 3,  0,  50, $00,         0, EFF_BUFF    ; 21: Dispel
    db 5,  0,   10, ELEM_DEATH,  0, EFF_INSTANT ; 22: Death
    db 5,  0,   10, ELEM_MATTER, 0, EFF_INSTANT ; 23: Break
    db 3,  0,   20, STAT2_MINI,  0, EFF_STATUS  ; 24: Mini
    db 3,  0,   30, STAT2_TOAD,  0, EFF_STATUS  ; 25: Toad
    db 4, 24,   0, ELEM_BODY,   0, EFF_DRAIN   ; 26: Drain
    db 3, 16,   0, ELEM_MIND,   0, EFF_DRAIN   ; 27: Aspir
    db 3, 16,   0, ELEM_MIND,   0, EFF_DRAIN   ; 28: Osmose
    db 2,  0,   50, STAT_SLEEP,  1, EFF_STATUS  ; 29: Sleep
    db 2,  0,   40, STAT_PARALYZE,0,EFF_STATUS  ; 30: Stun
    db 2,  0,   30, STAT_CONFUSE,1, EFF_STATUS  ; 31: Confuse
    db 1,  0,   50, STAT_BLIND,  1, EFF_STATUS  ; 32: Blind
    db 2,  0,   30, STAT_SILENCE,1, EFF_STATUS  ; 33: Silence
    db 2,  0,   40, STAT2_CURSE, 0, EFF_STATUS  ; 34: Curse
    db 2,  0,   20, STAT2_AMNESIA,0,EFF_STATUS  ; 35: Fog/Amnesia
    db 2,  0,   30, STAT_POISON, 1, EFF_STATUS  ; 36: Venom/Poison
    db 2,  0,   20, $01,         1, EFF_BUFF    ; 37: Slow
    db 2,  0,   30, $02,         1, EFF_BUFF    ; 38: Fear
    db 4,  0,   40, ELEM_MIND,   0, EFF_DRAIN   ; 39: Swap
    db 1,  0,  50, 0,           2, EFF_HEAL    ; 40: Basuna
    db 1,  0,  50, 0,           0, EFF_BUFF    ; 41: Peep
    db 3,  0,  50, 0,           2, EFF_HEAL    ; 42: Stona
    db 2, 18,   0, ELEM_NONE,   1, EFF_DMG     ; 43: Breeze
    db 2, 16,  40, ELEM_BODY,   0, EFF_DRAIN   ; 44: Sap
    db 3,  0,   30, STAT_PARALYZE,0,EFF_STATUS  ; 45: Stop
    db 2,  0,  50, 0,           0, EFF_BUFF    ; 46: Anti
    db 6,  0,  50, 0,           2, EFF_HEAL    ; 47: Revive
    db 6, 56,   0, ELEM_DEATH,  1, EFF_DMG     ; 48: Destroy

; Verbatim NES Bank 12 Monster Table (128 x 10 B = 1,280 B)
P4NesMonsters:: INCBIN "p4_nes_monsters.bin"
; Decoded NES Bank 12 Monster Table (128 x 16 B = 2,048 B, matching P4MonsterDB layout)
P4NesMonstersDecoded:: INCBIN "p4_nes_monsters_decoded.bin"
; Verified NES Bank 5 Monster Drop & Gil Reward Tables ($B780 / $B800 / $B9E0)
P4NesDropGroups:: INCBIN "p4_nes_drop_groups.bin"
P4NesDropLists:: INCBIN "p4_nes_drop_lists.bin"
P4NesGilTable:: INCBIN "p4_nes_gil_table.bin"
P4NesDropThresholds:: INCBIN "p4_nes_drop_thresholds.bin"
; Verified NES Bank 12 Enemy AI Scripts & Spell Descriptors ($8D73 / $A63D / $8336 / $85D9)
P4NesAiScripts:: INCBIN "p4_nes_ai_scripts.bin"
P4NesAiThresholds:: INCBIN "p4_nes_ai_thresholds.bin"
P4NesAiSpells:: INCBIN "p4_nes_ai_spells.bin"
P4NesSpellEffs:: INCBIN "p4_nes_spell_effs.bin"

; ---------------------------------------------------------------------------
; P4TryNesEnemyAI (A = nes_mon_id 0..127) -> Z=1 physical fallback, Z=0 handled
; Verified directly from NES Bank 12 $A370..$A405 ($38=Emperor1, $39=Emperor2)
; ---------------------------------------------------------------------------
P4TryNesEnemyAI:
    cp 128
    jp nc, .aiPhys
    ; Read ai_id = P4NesMonstersDecoded[mon_id * 16 + 13]
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl ; * 16
    ld bc, P4NesMonstersDecoded + 13
    add hl, bc
    ld a, [hl] ; ai_id
    cp 58      ; $00..$39 valid scripts; >= $3A / $FF = physical attack only
    jp nc, .aiPhys
    ; Compute script base = P4NesAiScripts + ai_id * 8
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    ld bc, P4NesAiScripts
    add hl, bc
    push hl    ; save script ptr
    ; roll = P4NextRng() % 100 (0..99)
    call P4NextRng
.aiMod100:
    cp 100
    jr c, .aiModDone
    sub 100
    jr .aiMod100
.aiModDone:
    ld c, a    ; C = roll
    ; Scan Y = 7..0 until roll >= threshold[Y] (matches NES $A3A6: CMP $A63D,Y; BCS)
    ld b, 7
    ld hl, P4NesAiThresholds + 7
.aiThLp:
    ld a, c
    cp [hl]
    jr nc, .aiThHit
    dec hl
    dec b
    jr nz, .aiThLp
.aiThHit:
    pop hl     ; HL = script ptr
    ld e, b
    ld d, 0
    add hl, de
    ld a, [hl] ; act byte
    ld [wP4LastEnemyAct], a
    ld [wP4CmdRes2], a
    or a
    jp z, .aiPhys ; $00 = physical attack
    cp 134
    jp nc, .aiPhys ; out of extracted range (1..133)
    ; desc = P4NesAiSpells[(act - 1) * 5]
    dec a
    ld l, a
    ld h, 0
    ld b, h
    ld c, l
    add hl, hl
    add hl, hl
    add hl, bc ; * 5
    ld bc, P4NesAiSpells
    add hl, bc
    ld a, [hl+] ; sp_id (1-based)
    inc hl      ; skip mp_cost
    push af
    ld a, [hl+] ; ai_spells acc (0..100)
    ld [wP4TmpAiAcc], a
    pop af
    ld b, [hl]  ; B = spell level
    or a
    jp z, .aiPhys
    cp 71
    jp nc, .aiPhys ; out of extracted range (1..70)
    push af
    ld a, [wP4CmdArg1]
    and 3
    ld hl, wP4GrMagTgt
    add l
    ld l, a
    jr nc, .gmtNc
    inc h
.gmtNc:
    ld a, [hl]
    inc a
    jr z, .gmtCap
    ld [hl], a
.gmtCap:
    pop af
    push bc     ; save B = spell level
    ; eff = P4NesSpellEffs[(sp_id - 1) * 7]
    dec a
    ld l, a
    ld h, 0
    ld b, h
    ld c, l
    add hl, hl
    add hl, hl
    add hl, hl ; * 8
    ld a, l
    sub c
    ld l, a
    ld a, h
    sbc b
    ld h, a    ; * 7
    ld bc, P4NesSpellEffs
    add hl, bc
    ld a, [hl+] ; eff_type
    ld c, a
    inc hl      ; skip sp_acc
    ld d, [hl]  ; D = sp_pow
    inc hl      ; +3 = elem (NES ($9F),$28)
    ld a, [hl+]
    ld [wP4TmpAiElem], a
    ld e, [hl]  ; +4 = status_byte
    ld a, c     ; preserve eff_type across pop bc
    pop bc      ; B = spell level
    ld c, a     ; restore C = eff_type
    ; Target character WRAM3 base -> HL
    push bc
    push de
    ld a, [wP4CmdArg1]
    call GetP3CharHL
    pop de
    pop bc
    ; Dispatch effect type: $01=dmg, $13=drain, $21=Starfall; $03/$04=status; else utility
    ld a, c
    cp $01
    jp z, .aiDmg
    cp $13
    jp z, .aiDmg
    cp $21
    jp z, .aiDmg
    cp $03
    jr z, .aiStatus
    cp $04
    jr z, .aiStatus
    cp $05
    jr z, .aiSlow
    cp $0D
    jr z, .aiDispel
    ; Remaining utility/buff spells recorded in wP4LastEnemyAct/wP4CmdRes2
    xor a
    ld [wP4CmdRes0], a
    ld [wP4CmdRes1], a
    or 1       ; Z=0 handled
    ret
.aiSlow:
    ; NES Bank 12 $B5E2: candidate = 20 - successes (floor 0); store into
    ; wP4CharHitMod[slot] ($A1+$07) strictly when candidate < current value.
    call P4RollAiSuccesses
    or a
    jr z, .aiSlowDone   ; 0 successes: miss / no-op
    ld c, a             ; C = successes
    ld a, 20            ; NES neutral hit-count modifier ($14)
    sub c
    jr nc, .aiSlowCandOk
    xor a               ; floor safely at 0
.aiSlowCandOk:
    ld c, a             ; C = candidate
    ld a, [wP4CmdArg1]
    and 3
    ld hl, wP4CharHitMod
    add l
    ld l, a
    jr nc, .aiSlowNc
    inc h
.aiSlowNc:
    ld a, c
    cp [hl]             ; compare candidate vs current
    jr nc, .aiSlowDone  ; do not overwrite if current <= candidate
    ld [hl], c
.aiSlowDone:
    xor a
    ld [wP4CmdRes0], a
    ld [wP4CmdRes1], a
    or 1                ; Z=0 handled
    ret
.aiDispel:
    ; NES Bank 12 $B7D1 / $900E: clear lowest clamp(successes, 1, 8) bits (0..N-1)
    ; of target wP4CharBuffs[slot] ($A1+$05); no-op if 0 successes or byte is 0.
    call P4RollAiSuccesses
    or a
    jr z, .aiDispelDone ; 0 successes: miss / no-op
    cp 9
    jr c, .aiDispelClampOk
    ld a, 8             ; NES $B7D9: CPX #8 / BCC +2 / LDX #7 -> max 8 bits
.aiDispelClampOk:
    ld b, a             ; B = 1..8 bits to clear
    xor a               ; build mask = (1 << B) - 1
.aiDispelMaskLp:
    scf
    rla
    dec b
    jr nz, .aiDispelMaskLp
    cpl                 ; A = ~mask (exact $900E clear mask)
    ld c, a
    ld a, [wP4CmdArg1]
    and 3
    ld hl, wP4CharBuffs
    add l
    ld l, a
    jr nc, .aiDispelNc
    inc h
.aiDispelNc:
    ld a, [hl]
    or a
    jr z, .aiDispelDone ; already 0: safe no-op
    and c
    ld [hl], a
.aiDispelDone:
    xor a
    ld [wP4CmdRes0], a
    ld [wP4CmdRes1], a
    or 1                ; Z=0 handled
    ret

.aiStatus:
    call P4CheckTargetBuffResist
    jr z, .aiStatusApply
    xor a
    ld [wP4CmdRes0], a
    ld [wP4CmdRes1], a
    or 1       ; Z=0 handled (resisted by active buff/resistance bit)
    ret
.aiStatusApply:
    push de
    ld bc, P3C_STATUS
    add hl, bc
    call ReadWRAM3HL
    pop de
    or e
    call WriteWRAM3HL
    xor a
    ld [wP4CmdRes0], a
    ld [wP4CmdRes1], a
    or 1       ; Z=0 handled
    ret
.aiDmg:
    ; Exact NES Bank 12 $BD11..$BD5B + $BC0F..$BC78 enemy spell-damage formula:
    ;   1) atk_hits = 0 if (elem & wP4CharBuffs[slot]) != 0 ($BDBC),
    ;      else P4RollAiSuccesses(spell_lv, wP4TmpAiAcc) ($BD7F -> $BBB3)
    ;   2) mdef_blocks = P4RollAiSuccesses(wP4CharMdefCnt[slot], mdef_pct + ShellMod) ($BD9C -> $BBB3)
    ;      (mdef_pct = min(99, floor((STA+MAG)/2)+15+armor_mdef(HEAD+BODY+ARMS)) from Bank 12 $8004[1])
    ;   3) net_hits = max(0, atk_hits - mdef_blocks) ($B5A1)
    ;      total_hits = spell_lv + net_hits ($BD1F..$BD2C)
    ;   4) For each hit: dmg += sp_pow + ((rng * (sp_pow + 1)) >> 8) ($BC0F..$BC78, clamped 255)
    ;   5) If (elem & wP4CharBuffs[slot]) != 0: dmg >>= 1 ($BD4D)
    ld a, b
    or a
    jr nz, .aiLvOk
    inc a
.aiLvOk:
    ld [wP4TmpAiLv], a     ; save spell_lv (1+)
    ld b, a
    ld a, d
    or a
    jr nz, .aiPowOk
    ld a, 10
.aiPowOk:
    ld [wP4TmpAiPow], a    ; save sp_pow (1..255)
    push hl                ; save char base WRAM3 ptr

    ; 1) Accuracy hit rolls ($BD7F / $BDBC)
    call P4CheckTargetBuffResist
    jr z, .aiDmgRollAtk
    xor a                  ; $BDBC: buff resist zeroes atk_hits
    jr .aiDmgGotAtk
.aiDmgRollAtk:
    ld a, [wP4TmpAiLv]
    ld b, a
    call P4RollAiSuccesses ; A = atk_hits (0..spell_lv)
.aiDmgGotAtk:
    ld [wP4TmpAiHits], a

    ; 2) Magic-defense block rolls ($BD9C -> $BBB3):
    ;    B = wP4CharMdefCnt[slot] (NES ($A1),$03; default 1 matching Bank 0 $8F80+$2C)
    ;    C = min(99, floor((STA + MAG) / 2) + 15 + armor_mdef(HEAD+BODY+ARMS)) + wP4CharMdefMod[slot]
    pop hl
    push hl
    call P4CalcCharMdefPct ; A = base MDEF% (0..99); preserves HL
    ld c, a
    ld a, [wP4CmdArg1]
    and 3
    push hl
    ld hl, wP4CharMdefCnt
    add l
    ld l, a
    jr nc, .mdCntNc
    inc h
.mdCntNc:
    ld b, [hl]             ; B = target MDEF block count
    pop hl
    ld a, [wP4CmdArg1]
    and 3
    push hl
    ld hl, wP4CharMdefMod
    add l
    ld l, a
    jr nc, .mdmNc
    inc h
.mdmNc:
    ld a, [hl]
    pop hl
    add c                  ; add Shell MDEF bonus
    jr nc, .mdmOk
    ld a, 255
.mdmOk:
    ld c, a
    ld a, [wP4TmpAiAcc]
    push af                ; save spell acc
    ld a, c
    ld [wP4TmpAiAcc], a
    call P4RollAiSuccesses ; A = mdef_blocks
    ld c, a
    pop af
    ld [wP4TmpAiAcc], a    ; restore spell acc

    ; 3) net_hits = max(0, atk_hits - mdef_blocks); total_hits = spell_lv + net_hits ($B5A1/$BD1F)
    ld a, [wP4TmpAiHits]
    sub c
    jr nc, .aiNetOk
    xor a
.aiNetOk:
    ld c, a
    ld a, [wP4TmpAiLv]
    add c
    jr nc, .aiTotHitsOk
    ld a, 255
.aiTotHitsOk:
    ld b, a                ; B = total_hits (guaranteed >= spell_lv)

    ; 4) Accumulate per-hit damage ($BC0F..$BC78): sp_pow + ((rng * (sp_pow + 1)) >> 8)
    xor a
    ld c, a                ; C = total_dmg (clamped 0..255)
.aiHitLp:
    ld a, b
    or a
    jr z, .aiHitDone
    push bc
    call P4NextRng         ; A = rng (0..255)
    ld e, a
    ld a, [wP4TmpAiPow]
    ld d, a                ; D = sp_pow
    cp 255
    jr z, .aiVarMax
    inc a                  ; sp_pow + 1
    call P4Mul8x8Hi        ; A = (rng * (sp_pow + 1)) >> 8
    jr .aiVarOk
.aiVarMax:
    ld a, e                ; 256 * rng >> 8 == rng
.aiVarOk:
    ld d, a
    ld a, [wP4TmpAiPow]
    add d
    jr nc, .aiOneHitOk
    ld a, 255
.aiOneHitOk:
    pop bc
    add c
    jr nc, .aiSumOk
    ld a, 255
.aiSumOk:
    ld c, a
    dec b
    jr .aiHitLp
.aiHitDone:
    pop hl                 ; restore char base WRAM3 ptr
    ld b, c                ; B = total_dmg
    ; 5) Elemental resistance halving ($BD4D)
    call P4CheckTargetBuffResist
    jr z, .aiDmgNoRes
    srl b                  ; NES $BD57: LSR $4B / ROR $4A
.aiDmgNoRes:
    ld a, b
    ld [wP4CmdRes0], a
    xor a
    ld [wP4CmdRes1], a
    push hl    ; save char base
    ld de, P3C_HP_LO
    add hl, de
    call ReadWRAM3HL
    sub b
    call WriteWRAM3HL
    jr nc, .aiHpOk
    inc hl
    call ReadWRAM3HL
    sub 1
    call WriteWRAM3HL
    jr nc, .aiHpOk
    xor a
    call WriteWRAM3HL
    dec hl
    call WriteWRAM3HL
.aiHpOk:
    pop hl
    ld de, P3C_HP_LO
    add hl, de
    call ReadWRAM3HL
    ld b, a
    inc hl
    call ReadWRAM3HL
    or b
    jr nz, .aiDone
    ld a, [wP4CmdArg1]
    call GetP3CharHL
    ld de, P3C_STATUS
    add hl, de
    call ReadWRAM3HL
    or STAT_KO
    call WriteWRAM3HL
.aiDone:
    ld a, 1
    or a       ; Z=0 handled
    ret
.aiPhys:
    xor a      ; Z=1 physical fallback
    ret

; Roll B = spell_lv hits against wP4TmpAiAcc (0..100). Returns A = successes.
; 8x8 unsigned multiply returning HIGH byte: A = (A * E) >> 8.
; Preserves nothing except returns result in A.
P4Mul8x8Hi:
    ld d, a
    ld hl, 0
    ld b, 8
.m8Lp:
    add hl, hl
    sla d
    jr nc, .m8NoAdd
    ld a, l
    add e
    ld l, a
    jr nc, .m8NoAdd
    inc h
.m8NoAdd:
    dec b
    jr nz, .m8Lp
    ld a, h
    ret

; Returns NZ if (wP4TmpAiElem & wP4CharBuffs[wP4CmdArg1 & 3]) != 0 (NES ($9F),$28 & ($A1),$05).
; Preserves BC, DE, HL.
P4CheckTargetBuffResist:
    push hl
    push bc
    ld a, [wP4TmpAiElem]
    or a
    jr z, .brNoRes
    ld c, a
    ld a, [wP4CmdArg1]
    and 3
    ld hl, wP4CharBuffs
    add l
    ld l, a
    jr nc, .brNc
    inc h
.brNc:
    ld a, [hl]
    and c
.brNoRes:
    pop bc
    pop hl
    ret

P4RollAiSuccesses:
    ld a, b
    or a
    jr nz, .rlCntOk
    xor a
    ret
.rlCntOk:
    ld b, a             ; B = remaining rolls
    ld c, 0             ; C = successes
.rlLp:
    push bc
    call P4NextRng
.rlMod100:
    cp 100
    jr c, .rlModDone
    sub 100
    jr .rlMod100
.rlModDone:
    pop bc
    ld hl, wP4TmpAiAcc
    cp [hl]
    jr nc, .rlMiss      ; roll >= acc -> miss
    inc c
.rlMiss:
    dec b
    jr nz, .rlLp
    ld a, c
    ret

; Initialize battle-only per-party NES ($A1)+$07 hit modifier ($14=20) & ($A1)+$05 buff byte ($00).
P4ResetPartyBattleMods:
    ld hl, wP4CharHitMod
    ld a, 20
    ld b, 4
.rhmLp:
    ld [hl+], a
    dec b
    jr nz, .rhmLp
    ld hl, wP4CharBuffs
    xor a
    ld b, 20            ; clears Buffs, AtkMod, DefMod, EvaMod, MdefMod (5 x 4 B)
.rcbLp:
    ld [hl+], a
    dec b
    jr nz, .rcbLp
    ld hl, wP4CharMdefCnt
    ld a, 1             ; default MDEF block count = 1 (NES Bank 0 $8F80+$2C starting value)
    ld b, 4
.rmcLp:
    ld [hl+], a
    dec b
    jr nz, .rmcLp
    ret

; ---------------------------------------------------------------------------
; 9. P4InitNesBossImpl (arg0 = nes_mon_id 0..127 -> loads real ROM boss into slot 0)
; ---------------------------------------------------------------------------
P4InitNesBossImpl::
    ld a, 1
    ld [wP4UseNesDB], a
    ld [wP4EnemyCount], a
    xor a
    ld [wP4BattleResult], a
    ld [wP4DroppedItem], a
    ld [wP4TotalGil], a
    ld [wP4TotalGil + 1], a
    ld [wP4TmpIdx], a
    ld hl, wP4ActFlags
    ld bc, 8
    call MemClear
    call P4ResetPartyBattleMods
    ld hl, wP4Enemies
    ld bc, 128
    call MemClear
    ld hl, wP4ActWpnSlot
    ld bc, 8
    call MemClear
    call P4InitGrowthState
    xor a
    ld [wP4InitType], a
    ld [wP4TurnIdx], a
    inc a
    ld [wP4NoRun], a
    ld [wP4RoundNum], a
    ld a, [wP4CmdArg0]
    and $7F ; clamp to 0..127
    jp LoadMonsterIntoSlot


; ---------------------------------------------------------------------------
; NES Bank 5 ($B700, 128 B) enemy rank table (1..7)
; ---------------------------------------------------------------------------
P4NesEnemyRank:: INCBIN "p4_nes_enemy_rank.bin"

; ---------------------------------------------------------------------------
; P4InitGrowthState - clear battle-only growth counters and snapshot HP/MP
; ---------------------------------------------------------------------------
P4InitGrowthState:
    ld hl, wP4GrAtkCnt
    ld bc, wP4GrEnd - wP4GrAtkCnt
    call MemClear
    xor a
    ld [wP4TmpIdx], a
.snapLp:
    ld a, [wP4TmpIdx]
    call GetP3CharHL
    ld d, h
    ld e, l
    ; Start HP -> wP4GrStartHP[idx*2]
    ld hl, P3C_HP_LO
    add hl, de
    call ReadWRAM3HL
    ld b, a
    inc hl
    call ReadWRAM3HL
    ld c, a
    ld a, [wP4TmpIdx]
    add a
    ld hl, wP4GrStartHP
    add l
    ld l, a
    jr nc, .shpNc
    inc h
.shpNc:
    ld [hl], b
    inc hl
    ld [hl], c
    ; Start MP -> wP4GrStartMP[idx*2]
    ld hl, P3C_MP_LO
    add hl, de
    call ReadWRAM3HL
    ld b, a
    inc hl
    call ReadWRAM3HL
    ld c, a
    ld a, [wP4TmpIdx]
    add a
    ld hl, wP4GrStartMP
    add l
    ld l, a
    jr nc, .smpNc
    inc h
.smpNc:
    ld [hl], b
    inc hl
    ld [hl], c
    ld a, [wP4TmpIdx]
    inc a
    ld [wP4TmpIdx], a
    cp 4
    jr nz, .snapLp
    xor a
    ld [wP4TmpIdx], a
    ret

; P4RandInclusive - returns random value in 0..A (A = max inclusive, 0..255)
; Input: A = max inclusive; Output: A = RNG() % (max + 1)
P4RandInclusive:
    cp $FF
    jp z, P4NextRng
    inc a
    ld b, a
    call P4NextRng
.modLp:
    cp b
    ret c
    sub b
    jr .modLp

; P4Div16By16 - unsigned integer quotient BC = HL / DE (0 if DE==0)
; Matches NES Bank 15 $FCC3. Output: BC = quotient
P4Div16By16:
    ld a, d
    or e
    jr nz, .divGo
    ld bc, 0
    ret
.divGo:
    ld bc, 0
.divLp:
    ld a, h
    cp d
    jr c, .divDone
    jr nz, .divSub
    ld a, l
    cp e
    jr c, .divDone
.divSub:
    ld a, l
    sub e
    ld l, a
    ld a, h
    sbc d
    ld h, a
    inc bc
    jr .divLp
.divDone:
    ret

; P4ComputeBattleRank - NES Bank 5 $A480-$A4B1: floor(sum($B700[mon_id]) / count)
P4ComputeBattleRank:
    ld a, [wP4EnemyCount]
    or a
    jr z, .rZero
    ld c, a         ; C = count
    ld b, 0         ; B = slot idx
    ld hl, 0        ; HL = sum
.rLp:
    push hl
    ld a, b
    swap a
    and $F0
    ld hl, wP4Enemies
    add l
    ld l, a
    jr nc, .rNc
    inc h
.rNc:
    ld a, [hl]      ; EN_ID (0..127)
    and $7F
    ld hl, P4NesEnemyRank
    add l
    ld l, a
    jr nc, .rkNc
    inc h
.rkNc:
    ld e, [hl]
    ld d, 0
    pop hl
    add hl, de
    inc b
    dec c
    jr nz, .rLp
    ld a, [wP4EnemyCount]
    ld e, a
    ld d, 0
    call P4Div16By16
    ld a, c
    ld [wP4GrRank], a
    ret
.rZero:
    xor a
    ld [wP4GrRank], a
    ret

; P4StatUpAndLoss - NES Bank 5 $A831-$A88A
; Input: DE = char base, wP4GrTmpA = count, wP4GrTmpB = rand max, B = gain offset, C = loss offset
; Always uses loss chance $AC41/$AC42/$AC43 = 5 (rand(0,5) == 0).
P4StatUpAndLoss:
    ld a, [wP4GrTmpA]
    or a
    ret z
    push bc
    ld a, [wP4GrTmpB]
    call P4RandInclusive
    ld c, a
    ld a, [wP4GrTmpA]
    cp c
    pop bc
    ret c ; count < rand -> no gain
    ; Gain stat if < 99 ($63)
    push bc
    ld l, b
    ld h, 0
    add hl, de
    call ReadWRAM3HL
    cp 99
    pop bc
    ret nc
    push bc
    inc a
    call WriteWRAM3HL
    ; Loss roll: rand(0, 5) == 0 -> loss stat -= 1 if >= 2
    ld a, 5
    call P4RandInclusive
    pop bc
    or a
    ret nz
    ld l, c
    ld h, 0
    add hl, de
    call ReadWRAM3HL
    cp 2
    ret c
    dec a
    jp WriteWRAM3HL

; P4ApplyNesGrowth - exact NES Bank 5 ($A526-$A8F8) + Bank 12 ($AC94-$ACD4)
P4ApplyNesGrowth:
    call P4ComputeBattleRank
    xor a
    ld [wP4TmpIdx], a
.charLp:
    xor a
    ld [wP4GrHpQ], a
    ld [wP4GrMpQ], a
    ld a, [wP4TmpIdx]
    call GetP3CharHL
    ld d, h
    ld e, l

    ; Bank 5 $A538: skip if (status & $FE) != 0 (dead/petrified/etc.)
    ld hl, P3C_STATUS
    add hl, de
    call ReadWRAM3HL
    and $FE
    jp nz, .nextChar

    ; Record P3C_GROWTH_FLG from wP4ActFlags for menu/status display compatibility
    ld a, [wP4TmpIdx]
    ld hl, wP4ActFlags
    add l
    ld l, a
    jr nc, .gfNc
    inc h
.gfNc:
    ld a, [hl]
    ld hl, P3C_GROWTH_FLG
    add hl, de
    call WriteWRAM3HL

    ; --- 1. Weapon Skill XP (Bank 5 $A562-$A588, $A8C5-$A8F8, $AC35=10) ---
    ld hl, P3C_EQ_RHAND
    add hl, de
    call ReadWRAM3HL
    call GetWeaponSkillSlot
    ld [wP4GrTmpRH], a
    ld hl, P3C_EQ_LHAND
    add hl, de
    call ReadWRAM3HL
    call GetWeaponSkillSlot
    ld [wP4GrTmpLH], a

    ld a, [wP4TmpIdx]
    ld hl, wP4GrAtkCnt
    add l
    ld l, a
    jr nc, .gacNc
    inc h
.gacNc:
    ld a, [hl]
    ld [wP4GrTmpA], a ; atk_cnt (0..128)

    xor a
    ld [wP4GrTmpSlot], a
.wpnLp:
    ld a, 10            ; $AC35 = 10
    ld c, a
    ld a, [wP4GrTmpSlot]
    ld b, a
    ld a, [wP4GrTmpRH]
    cp b
    jr nz, .wNoR
    ld a, [wP4GrTmpA]
    add c
    ld c, a
.wNoR:
    ld a, [wP4GrTmpLH]
    cp b
    jr nz, .wNoL
    ld a, [wP4GrTmpA]
    add c
    jr nc, .wNoOv
    ld a, 128
.wNoOv:
    bit 7, a
    jr z, .wLdone
    ld a, 128
.wLdone:
    ld c, a
.wNoL:
    ; Bank 5 $A8C5: acc = C + battle_rank - 10
    ld a, [wP4GrRank]
    add c
    sub 10
    jr c, .nextWpn
    ld c, a             ; C = acc
    ; Read wpn_lv (cap 15 -> 16 display)
    ld a, [wP4GrTmpSlot]
    ld l, a
    ld h, 0
    add hl, de
    push bc
    ld bc, P3C_WPN_LV
    add hl, bc
    call ReadWRAM3HL
    pop bc
    cp 15
    jr nc, .nextWpn
    ld b, a             ; B = wpn_lv
    ld a, c
    sub b               ; acc - wpn_lv
    jr c, .nextWpn
    ld c, a             ; C = gain
    ; wpn_xp += gain; if >= 100 -> wpn_lv++, wpn_xp = 0
    ld a, [wP4GrTmpSlot]
    ld l, a
    ld h, 0
    add hl, de
    push bc
    ld bc, P3C_WPN_XP
    add hl, bc
    call ReadWRAM3HL
    pop bc
    add c
    cp 100
    jr c, .wSaveXp
    ; Level up!
    push hl
    ld bc, P3C_WPN_LV - P3C_WPN_XP
    add hl, bc
    call ReadWRAM3HL
    cp 15
    jr nc, .wSkipLv
    inc a
    call WriteWRAM3HL
.wSkipLv:
    pop hl
    xor a
.wSaveXp:
    call WriteWRAM3HL
.nextWpn:
    ld a, [wP4GrTmpSlot]
    inc a
    ld [wP4GrTmpSlot], a
    cp 8
    jr nz, .wpnLp

    ; --- 2. Spell Skill XP (Bank 5 $A593-$A5B5, $A8C5-$A8F8, $AC36=12) ---
    xor a
    ld [wP4GrTmpSlot], a
.spLp:
    ; Check P3C_SPELLS[slot] != 0
    ld a, [wP4GrTmpSlot]
    ld l, a
    ld h, 0
    add hl, de
    ld bc, P3C_SPELLS
    add hl, bc
    call ReadWRAM3HL
    or a
    jr z, .nextSp
    ; Read sp_cnt = wP4GrSpCnt[char*16 + slot]
    ld a, [wP4TmpIdx]
    swap a
    and $F0
    ld b, a
    ld a, [wP4GrTmpSlot]
    add b
    ld hl, wP4GrSpCnt
    add l
    ld l, a
    jr nc, .spCNc
    inc h
.spCNc:
    ld a, [hl]
    add 12              ; $AC36 = 12
    ld c, a
    ld a, [wP4GrRank]
    add c
    sub 10
    jr c, .nextSp
    ld c, a             ; C = acc
    ; Read spell_lv at P3_SPLV_BASE + char*16 + slot
    ld a, [wP4TmpIdx]
    swap a
    and $F0
    ld l, a
    ld a, [wP4GrTmpSlot]
    add l
    ld l, a
    ld h, HIGH(P3_SPLV_BASE)
    call ReadWRAM3HL
    cp 15
    jr nc, .nextSp
    ld b, a
    ld a, c
    sub b
    jr c, .nextSp
    ld c, a             ; C = gain
    ; P3_SPXP_BASE ($D140) + char*16 + slot
    ld a, l
    add $40
    ld l, a
    ld h, HIGH(P3_SPXP_BASE)
    call ReadWRAM3HL
    add c
    cp 100
    jr c, .sSaveXp
    push hl
    ld a, l
    sub $40
    ld l, a
    ld h, HIGH(P3_SPLV_BASE)
    call ReadWRAM3HL
    cp 15
    jr nc, .sSkipLv
    inc a
    call WriteWRAM3HL
.sSkipLv:
    pop hl
    xor a
.sSaveXp:
    call WriteWRAM3HL
.nextSp:
    ld a, [wP4GrTmpSlot]
    inc a
    ld [wP4GrTmpSlot], a
    cp 16
    jr nz, .spLp

    ; --- 3. Evasion Count XP (Bank 5 $A5B6-$A5C9, $A800, $AC37=7) ---
    ld a, [wP4TmpIdx]
    ld hl, wP4GrPhysTgt
    add l
    ld l, a
    jr nc, .eptNc
    inc h
.eptNc:
    ld a, [hl]
    or a
    jr z, .doMdefXp
    ld c, a
    ld a, [wP4GrRank]
    add c
    add 7               ; $AC37 = 7
    ld c, a
    ld hl, P3C_EVA_CNT
    add hl, de
    call ReadWRAM3HL
    ld b, a
    ld a, c
    sub b
    jr c, .doMdefXp
    sub 10
    jr c, .doMdefXp
    ld c, a             ; C = gain
    ld a, [wP4TmpIdx]
    ld hl, wP4GrEvaXP
    add l
    ld l, a
    jr nc, .exNc
    inc h
.exNc:
    ld a, [hl]
    add c
    cp 100
    jr c, .eSaveXp
    xor a
    ld [hl], a
    ld hl, P3C_EVA_CNT
    add hl, de
    call ReadWRAM3HL
    cp 15
    jr nc, .doMdefXp
    inc a
    call WriteWRAM3HL
    jr .doMdefXp
.eSaveXp:
    ld [hl], a

.doMdefXp:
    ; --- 4. MDEF Count XP (Bank 5 $A5CA-$A5DD, $A800, $AC38=14) ---
    ld a, [wP4TmpIdx]
    ld hl, wP4GrMagTgt
    add l
    ld l, a
    jr nc, .emtNc
    inc h
.emtNc:
    ld a, [hl]
    or a
    jr z, .doHpGr
    ld c, a
    ld a, [wP4GrRank]
    add c
    add 14              ; $AC38 = 14
    ld c, a
    ld a, [wP4TmpIdx]
    ld hl, wP4CharMdefCnt
    add l
    ld l, a
    jr nc, .mcNc
    inc h
.mcNc:
    ld b, [hl]
    ld a, c
    sub b
    jr c, .doHpGr
    sub 10
    jr c, .doHpGr
    ld c, a
    ld a, [wP4TmpIdx]
    ld hl, wP4GrMdefXP
    add l
    ld l, a
    jr nc, .mxNc
    inc h
.mxNc:
    ld a, [hl]
    add c
    cp 100
    jr c, .mSaveXp
    xor a
    ld [hl], a
    ld a, [wP4TmpIdx]
    ld hl, wP4CharMdefCnt
    add l
    ld l, a
    jr nc, .mc2Nc
    inc h
.mc2Nc:
    ld a, [hl]
    cp 15
    jr nc, .doHpGr
    inc [hl]
    jr .doHpGr
.mSaveXp:
    ld [hl], a

.doHpGr:
    ; --- 5. MaxHP Growth (Bank 5 $A5DE-$A609, $A7AC, $AC39=8, Bank 12 $AC94) ---
    ld a, [wP4TmpIdx]
    add a
    ld hl, wP4GrStartHP
    add l
    ld l, a
    jr nc, .gshNc
    inc h
.gshNc:
    ld b, [hl]
    inc hl
    ld c, [hl]          ; BC = start_hp
    ld hl, P3C_HP_LO
    add hl, de
    call ReadWRAM3HL
    ld l, a
    push hl
    ld hl, P3C_HP_HI
    add hl, de
    call ReadWRAM3HL
    ld h, a
    pop af
    ld l, a             ; HL = cur_hp
    ; hp_loss = BC - HL (clamp 0 if cur_hp >= start_hp)
    ld a, b
    sub l
    ld l, a
    ld a, c
    sbc h
    ld h, a
    jr c, .doMpGr
    ld a, h
    or l
    jr z, .doMpGr
    ; DE_div = hp_loss, HL_div = MaxHP
    push de
    push hl             ; save hp_loss
    ld hl, P3C_MAXHP_LO
    add hl, de
    call ReadWRAM3HL
    ld c, a
    inc hl
    call ReadWRAM3HL
    ld h, a
    ld l, c             ; HL = MaxHP
    pop de              ; DE = hp_loss
    call P4Div16By16    ; BC = MaxHP / hp_loss
    pop de              ; DE = char base
    ld a, b
    or a
    jr nz, .doMpGr      ; q >= 256 -> skip
    ld a, c
    ld [wP4GrHpQ], a    ; save $52
    push bc
    ld a, 8             ; $AC39 = 8
    call P4RandInclusive
    pop bc
    cp c
    jr c, .doMpGr       ; rand < q -> skip (and clear hp_q? Bank 5 $A608 saves $4C even after $A7AC)
    ; Grow MaxHP by STA, clamp 9999 ($270F)
    ld hl, P3C_MAXHP_LO
    add hl, de
    call ReadWRAM3HL
    ld b, a
    inc hl
    call ReadWRAM3HL
    ld c, a
    ; Check >= 9999
    ld a, c
    cp $27
    jr c, .hpAdd
    jr nz, .doMpGr
    ld a, b
    cp $0F
    jr nc, .doMpGr
.hpAdd:
    ld hl, P3C_STA
    add hl, de
    call ReadWRAM3HL
    add b
    ld b, a
    ld a, c
    adc 0
    ld c, a
    ; Clamp 9999 ($270F)
    cp $27
    jr c, .hpSave
    jr nz, .hpClamp
    ld a, b
    cp $10
    jr c, .hpSave
.hpClamp:
    ld b, $0F
    ld c, $27
.hpSave:
    ld hl, P3C_MAXHP_LO
    add hl, de
    ld a, b
    call WriteWRAM3HL
    inc hl
    ld a, c
    call WriteWRAM3HL

.doMpGr:
    ; --- 6. MaxMP Growth (Bank 5 $A60A-$A62F, $A7AC, $AC3A=8, Bank 12 $ACB5) ---
    ld a, [wP4TmpIdx]
    add a
    ld hl, wP4GrStartMP
    add l
    ld l, a
    jr nc, .gsmNc
    inc h
.gsmNc:
    ld b, [hl]
    inc hl
    ld c, [hl]          ; BC = start_mp
    ld hl, P3C_MP_LO
    add hl, de
    call ReadWRAM3HL
    ld l, a
    push hl
    ld hl, P3C_MP_HI
    add hl, de
    call ReadWRAM3HL
    ld h, a
    pop af
    ld l, a             ; HL = cur_mp
    ld a, b
    sub l
    ld l, a
    ld a, c
    sbc h
    ld h, a
    jr c, .doStrIntSpi
    ld a, h
    or l
    jr z, .doStrIntSpi
    push de
    push hl
    ld hl, P3C_MAXMP_LO
    add hl, de
    call ReadWRAM3HL
    ld c, a
    inc hl
    call ReadWRAM3HL
    ld h, a
    ld l, c
    pop de
    call P4Div16By16
    pop de
    ld a, b
    or a
    jr nz, .doStrIntSpi
    ld a, c
    ld [wP4GrMpQ], a    ; save $53
    push bc
    ld a, 8             ; $AC3A = 8
    call P4RandInclusive
    pop bc
    cp c
    jr c, .doStrIntSpi
    ld hl, P3C_MAXMP_LO
    add hl, de
    call ReadWRAM3HL
    ld b, a
    inc hl
    call ReadWRAM3HL
    ld c, a
    ; Check >= 999 ($03E7)
    ld a, c
    cp $03
    jr c, .mpAdd
    jr nz, .doStrIntSpi
    ld a, b
    cp $E7
    jr nc, .doStrIntSpi
.mpAdd:
    ld hl, P3C_MAG
    add hl, de
    call ReadWRAM3HL
    add b
    ld b, a
    ld a, c
    adc 0
    ld c, a
    cp $03
    jr c, .mpSave
    jr nz, .mpClamp
    ld a, b
    cp $E8
    jr c, .mpSave
.mpClamp:
    ld b, $E7
    ld c, $03
.mpSave:
    ld hl, P3C_MAXMP_LO
    add hl, de
    ld a, b
    call WriteWRAM3HL
    inc hl
    ld a, c
    call WriteWRAM3HL

.doStrIntSpi:
    ; --- 7. STR / INT / SPI + Stat Loss (Bank 5 $A630-$A686, $A831, $AC3B-$AC3D, $AC41-$AC43) ---
    ; STR ($AC3B=45, loss INT, $AC41=5)
    ld a, [wP4TmpIdx]
    ld hl, wP4GrAtkCnt
    add l
    ld l, a
    jr nc, .gs1Nc
    inc h
.gs1Nc:
    ld a, [hl]
    ld [wP4GrTmpA], a
    ld a, 45
    ld [wP4GrTmpB], a
    ld b, P3C_STR
    ld c, P3C_INT
    call P4StatUpAndLoss

    ; INT ($AC3C=25, loss STA, $AC42=5)
    ld a, [wP4TmpIdx]
    ld hl, wP4GrBlkCnt
    add l
    ld l, a
    jr nc, .gs2Nc
    inc h
.gs2Nc:
    ld a, [hl]
    ld [wP4GrTmpA], a
    ld a, 25
    ld [wP4GrTmpB], a
    ld b, P3C_INT
    ld c, P3C_STA
    call P4StatUpAndLoss

    ; SPI ($AC3D=15, loss STR, $AC43=5)
    ld a, [wP4TmpIdx]
    ld hl, wP4GrWhtCnt
    add l
    ld l, a
    jr nc, .gs3Nc
    inc h
.gs3Nc:
    ld a, [hl]
    ld [wP4GrTmpA], a
    ld a, 15
    ld [wP4GrTmpB], a
    ld b, P3C_SPI
    ld c, P3C_STR
    call P4StatUpAndLoss

    ; --- 8. AGI (Bank 5 $A687-$A69C, $A88B, $AC3E=255) ---
    ld hl, P3C_EVA_PCT
    add hl, de
    call ReadWRAM3HL
    srl a
    srl a               ; t = eva_pct >> 2
    or a
    jr z, .agiGrow      ; NES $A897/$A8BE quirk: t==0 grows AGI
    ld c, a
    push bc
    ld a, 255
    call P4RandInclusive
    pop bc
    cp c
    jr z, .agiGrow
    jr nc, .doStaGr     ; r > t -> skip
.agiGrow:
    ld hl, P3C_AGI
    add hl, de
    call ReadWRAM3HL
    cp 99
    jr nc, .doStaGr
    inc a
    call WriteWRAM3HL

.doStaGr:
    ; --- 9. STA (Bank 5 $A69D-$A6AE, $A88B, $AC3F=9) ---
    ld a, [wP4GrHpQ]
    or a
    jr z, .doMagGr
    ld c, a
    push bc
    ld a, 9
    call P4RandInclusive
    pop bc
    cp c
    jr z, .doMagGr
    jr c, .doMagGr      ; grows only when rand > hp_q
    ld hl, P3C_STA
    add hl, de
    call ReadWRAM3HL
    cp 99
    jr nc, .doMagGr
    inc a
    call WriteWRAM3HL

.doMagGr:
    ; --- 10. MAG (Bank 5 $A6AF-$A6C0, $A88B, $AC40=9) ---
    ld a, [wP4GrMpQ]
    or a
    jr z, .nextChar
    ld c, a
    push bc
    ld a, 9
    call P4RandInclusive
    pop bc
    cp c
    jr z, .nextChar
    jr c, .nextChar     ; grows only when rand > mp_q
    ld hl, P3C_MAG
    add hl, de
    call ReadWRAM3HL
    cp 99
    jr nc, .nextChar
    inc a
    call WriteWRAM3HL

.nextChar:
    ld a, [wP4TmpIdx]
    inc a
    ld [wP4TmpIdx], a
    cp 4
    jp nz, .charLp
    ret

; ---------------------------------------------------------------------------
; NES Bank 11 ($8A20, 128 B) formation ambush threshold & ($8620 bit 3) no-run flag
; ---------------------------------------------------------------------------
P4NesAmbushRate:: INCBIN "p4_nes_ambush_rate.bin"
P4NesFormNoRun::  INCBIN "p4_nes_form_norun.bin"

; ---------------------------------------------------------------------------
; 12. P4RollInitiationImpl - exact NES Bank 11 $983D-$986E & $98D4-$98E5
;   arg0 = NES encounter/formation ID (0..127)
;   ambush  = 1 if rand(0..99) < Bank11[$8A20 + (enc_id & $7F)] else 0
;   preempt = 1 if rand(0..99) < leader.AGI ($6121) else 0
;   If ambush == preempt -> wP4InitType = 0 (normal)
;   Else wP4InitType = (preempt << 1) | ambush (1=ambush/back, 2=preemptive)
;   wP4NoRun = Bank11[$8620 + (enc_id & $7F)*8] bit 3 ($08 -> $7B4B)
;   Returns: res0 = wP4InitType, res1 = wP4NoRun, res2 = (preempt<<1)|ambush
; ---------------------------------------------------------------------------
P4RollInitiationImpl::
    ld a, [wP4CmdArg0]
    and $7F
    ld c, a ; C = enc_id 0..127
    ; Read ambush rate from P4NesAmbushRate[C]
    ld hl, P4NesAmbushRate
    ld b, 0
    add hl, bc
    ld d, [hl] ; D = ambush threshold
    ; Roll 1: rand(0..99) < ambush_rate
    ld a, 99
    call P4RandInclusive
    ld e, 0 ; E = ambush flag
    cp d
    jr nc, .noAmb
    inc e
.noAmb:
    push bc
    push de
    ; Read leader AGI (P3_PARTY_BASE + P3C_AGI == NES $6121)
    ld hl, P3_PARTY_BASE + P3C_AGI
    call ReadWRAM3HL
    ld d, a ; D = leader AGI
    ; Roll 2: rand(0..99) < leader AGI
    ld a, 99
    call P4RandInclusive
    ld b, 0 ; B = preempt flag
    cp d
    jr nc, .noPre
    inc b
.noPre:
    pop de
    ld a, b ; A = preempt (0/1)
    sla a
    or e    ; A = (preempt<<1) | ambush
    ld [wP4CmdRes2], a
    ld a, b
    xor e   ; 0 if ambush == preempt
    jr z, .initDone
    ld a, [wP4CmdRes2]
.initDone:
    ld [wP4InitType], a
    ld [wP4CmdRes0], a
    pop bc
    ; Read un-runnable flag from P4NesFormNoRun[C]
    ld hl, P4NesFormNoRun
    ld b, 0
    add hl, bc
    ld a, [hl]
    ld [wP4NoRun], a
    ld [wP4CmdRes1], a
    ret

; ---------------------------------------------------------------------------
; 10. P4RollTurnOrderImpl - exact NES Bank 12 $A5AF-$A62B + $8F5E descending sort
;   For each combatant c in 0..11 (0..3 party, 4..11 enemies 0..7):
;     init[c] = (rand(1..40) + AGI[c]) & $FF
;     order[c] = c
;   Sort order[0..11] by init[c] descending (stable insertion sort on ties).
;   Returns: res0 = order[0], res1 = init[order[0]], res2 = wP4InitType
; ---------------------------------------------------------------------------
P4RollTurnOrderImpl::
    xor a
    ld [wP4TurnIdx], a
    ld [wP4TmpIdx], a
.initLp:
    ld a, [wP4TmpIdx]
    ld c, a ; C = combatant 0..11
    ; Roll 1..40 inclusive (NES Bank 12 $A5C9: X=1, A=$28 -> $FD11)
    push bc
    ld a, 39
    call P4RandInclusive
    inc a ; 1..40
    pop bc
    ld d, a ; D = roll
    ; Read AGI[c]
    ld a, c
    cp 4
    jr nc, .enAgi
    push bc
    push de
    call GetP3CharHL
    ld de, P3C_AGI
    add hl, de
    call ReadWRAM3HL
    pop de
    pop bc
    jr .haveAgi
.enAgi:
    sub 4
    push bc
    push de
    call GetEnemyHL
    ld de, EN_AGI
    add hl, de
    ld a, [hl]
    pop de
    pop bc
.haveAgi:
    add d ; (roll + AGI) & $FF (matches 8-bit ADC at NES $A5DF/$A5FA)
    ld e, a
    ; Store wP4TurnInit[c] = E, wP4TurnOrder[c] = C
    ld b, 0
    ld hl, wP4TurnInit
    add hl, bc
    ld [hl], e
    ld hl, wP4TurnOrder
    add hl, bc
    ld [hl], c
    ld a, c
    inc a
    ld [wP4TmpIdx], a
    cp 12
    jr nz, .initLp

    ; Stable descending insertion sort on wP4TurnOrder[0..11] by wP4TurnInit[order[i]]
    ld c, 1 ; i = 1..11
.sortOuter:
    ld b, 0
    ld hl, wP4TurnOrder
    add hl, bc
    ld d, [hl] ; D = key_id = order[i]
    push bc
    ld e, d
    ld d, 0
    ld hl, wP4TurnInit
    add hl, de
    ld a, [hl] ; A = key_init = init[key_id]
    ld d, e    ; restore D = key_id
    pop bc
    ld e, a    ; E = key_init
    ld a, c    ; j = i
.sortInner:
    or a
    jr z, .sortInsert
    push af    ; save j
    push bc    ; save i
    push de    ; save D=key_id, E=key_init
    ; Compare init[order[j-1]] < key_init (shift right if strictly less)
    dec a
    ld c, a
    ld b, 0
    ld hl, wP4TurnOrder
    add hl, bc
    ld l, [hl]
    ld h, 0
    ld bc, wP4TurnInit
    add hl, bc
    ld a, [hl] ; A = init[order[j-1]]
    pop de     ; D=key_id, E=key_init
    pop bc     ; C=i
    cp e
    jr nc, .sortStop
    pop af     ; A=j
    push af    ; save j
    push bc    ; save i
    push de    ; save D=key_id, E=key_init
    ; order[j] = order[j-1]
    ld c, a
    ld b, 0
    ld hl, wP4TurnOrder
    add hl, bc
    ld d, h
    ld e, l
    dec hl
    ld a, [hl]
    ld [de], a
    pop de
    pop bc
    pop af     ; A=j
    dec a
    jr .sortInner
.sortStop:
    pop af     ; restore j
.sortInsert:
    push bc
    ld c, a
    ld b, 0
    ld hl, wP4TurnOrder
    add hl, bc
    ld [hl], d
    pop bc
    inc c
    ld a, c
    cp 12
    jr nz, .sortOuter

    ; Return first combatant, its init value, and current wP4InitType
    ld a, [wP4TurnOrder]
    ld [wP4CmdRes0], a
    ld c, a
    ld b, 0
    ld hl, wP4TurnInit
    add hl, bc
    ld a, [hl]
    ld [wP4CmdRes1], a
    ld a, [wP4InitType]
    ld [wP4CmdRes2], a
    ret

; ---------------------------------------------------------------------------
; 11. P4NextTurnImpl - exact NES Bank 12 $A666-$A790 + $AB76-$AB78
;   Walks wP4TurnOrder[wP4TurnIdx..11] skipping:
;     - Party (0..3) during ambush (wP4InitType == 1) or KO/Stone/Sleep/Paralyze or HP==0
;     - Enemy (4..11) during preemptive (wP4InitType == 2) or >= wP4EnemyCount or HP==0
;   Returns: res0 = combatant (0..11) or $FF at end of round,
;            res1 = wP4InitType, res2 = wP4RoundNum
;   At end of round: clears wP4InitType=0 ($AB78), increments wP4RoundNum, resets wP4TurnIdx=0.
; ---------------------------------------------------------------------------
P4NextTurnImpl::
.scanLp:
    ld a, [wP4TurnIdx]
    cp 12
    jr nc, .endRound
    ld c, a
    ld b, 0
    ld hl, wP4TurnOrder
    add hl, bc
    ld d, [hl] ; D = combatant 0..11
    inc a
    ld [wP4TurnIdx], a
    ld a, d
    cp 4
    jr nc, .chkEnemy
    ; Party slot 0..3
    ld a, [wP4InitType]
    cp 1
    jr z, .scanLp ; ambush/back attack: party skips round 1 ($A732)
    push de
    ld a, d
    call GetP3CharHL
    push hl
    ld de, P3C_HP_LO
    add hl, de
    call ReadWRAM3HL
    ld b, a
    inc hl
    call ReadWRAM3HL
    or b
    pop hl
    pop de
    jr z, .scanLp ; KO (HP == 0)
    push de
    ld de, P3C_STATUS
    add hl, de
    call ReadWRAM3HL
    pop de
    and (STAT_KO | STAT_PARALYZE | STAT_SLEEP | STAT_STONE)
    jr nz, .scanLp
    jr .found
.chkEnemy:
    ; Enemy slot 4..11
    ld a, [wP4InitType]
    cp 2
    jr z, .scanLp ; preemptive: enemies skip round 1 ($A6AB)
    ld a, d
    sub 4
    ld c, a
    ld a, [wP4EnemyCount]
    cp c
    jr z, .scanLp
    jr c, .scanLp
    push de
    ld a, c
    call GetEnemyHL
    ld de, EN_HP_LO
    add hl, de
    ld a, [hl+]
    or [hl]
    pop de
    jr z, .scanLp ; dead enemy
.found:
    ld a, d
    ld [wP4CmdRes0], a
    ld a, [wP4InitType]
    ld [wP4CmdRes1], a
    ld a, [wP4RoundNum]
    ld [wP4CmdRes2], a
    ret
.endRound:
    xor a
    ld [wP4InitType], a ; NES Bank 12 $AB78: clear ambush/preemptive after round 1
    ld [wP4TurnIdx], a
    ld a, [wP4RoundNum]
    inc a
    ld [wP4RoundNum], a
    ld [wP4CmdRes2], a
    xor a
    ld [wP4CmdRes1], a
    ld a, $FF
    ld [wP4CmdRes0], a
    ret

SECTION "P4BattleWRAM", WRAM0
wP4EnemyCount::  db
wP4Enemies::     ds 128 ; 8 x 16 bytes
wP4EnEvaCnt::    ds 8   ; Battle-only NES Bank 12 eva_blk count per enemy slot (0..7)
wP4EnMdefCnt::   ds 8   ; Battle-only NES Bank 12 mdef_blk count per enemy slot (0..7)
wP4ActFlags::    ds 4   ; Per-char battle action flags
wP4TotalGil::    dw
wP4DroppedItem:: db
wP4TmpCnt:       db
wP4TmpIdx:       db
wP4TmpBaseAtk:   db
wP4TmpBackRow:   db
wP4TmpRH:        db
wP4TmpLH:        db
wP4TmpHits:      db
wP4TmpWpn:       db
wP4TmpTotal:     db
wP4TmpEnAtk:     db
wP4SpMP:         db
wP4SpPow:        db
wP4SpAcc:        db
wP4SpElem:       db
wP4SpFlags:      db
wP4SpEff:        db
wP4SpInt:        db
wP4SpSpi:        db
wP4SpRaw:        db
wP4TmpAct:       db
wP4ActWpnSlot::  ds 4   ; Per-char last-used weapon skill slot (0..7)
wP4ActSpellSlot:: ds 4  ; Per-char last-cast spell slot (0..15)
wP4LastEnemyAct:: db    ; Last NES Bank 12 AI action byte ($00 = physical)
wP4CharHitMod::  ds 4   ; Per-char NES ($A1),$07 hit-count modifier (default $14 = 20)
wP4CharBuffs::   ds 4   ; Per-char NES ($A1),$05 battle buff/resistance bitfield (default $00)
wP4CharAtkMod::  ds 4   ; Per-char Berserk ($B789) ATK bonus (default 0, battle-only)
wP4CharDefMod::  ds 4   ; Per-char Protect ($B77F) DEF bonus (default 0, battle-only)
wP4CharEvaMod::  ds 4   ; Per-char Blink ($B64E) EVA% bonus (default 0, battle-only)
wP4CharMdefMod:: ds 4   ; Per-char Shell MDEF bonus (default 0, battle-only)
wP4CharMdefCnt:: ds 4   ; Per-char NES ($A1),$03 MDEF block count (default 1, battle-only)
wP4TmpAiAcc:     db     ; Current NES AI spell accuracy (0..100)
wP4TmpAiElem:    db     ; Current NES AI spell element mask (($9F),$28)
wP4TmpAiLv:      db     ; Current NES AI spell level
wP4TmpAiPow:     db     ; Current NES AI spell base power
wP4TmpAiHits:    db     ; Current NES AI spell hit successes

wP4GrAtkCnt::    ds 4   ; $7CF3 physical attack count per char (0..128)
wP4GrBlkCnt::    ds 4   ; $7D3F Black spell cast count per char
wP4GrWhtCnt::    ds 4   ; $7D43 White spell cast count per char
wP4GrPhysTgt::   ds 4   ; $7D37 enemy physical target count per char
wP4GrMagTgt::    ds 4   ; $7D3B enemy spell target count per char
wP4GrSpCnt::     ds 64  ; $7CF7 per-char spell slot cast count (4 x 16)
wP4GrStartHP::   ds 8   ; Pre-battle HP (4 x uint16 LE)
wP4GrStartMP::   ds 8   ; Pre-battle MP (4 x uint16 LE)
wP4GrRank::      db     ; Bank 5 $A480-$A4B1 battle rank (1..7)
wP4GrEvaXP::     ds 4   ; Battle-only evasion XP (0..99)
wP4GrMdefXP::    ds 4   ; Battle-only MDEF XP (0..99)
wP4GrHpQ:        db     ; $52 saved HP quotient for STA growth
wP4GrMpQ:        db     ; $53 saved MP quotient for MAG growth
wP4GrTmpSlot:    db
wP4GrTmpRH:      db
wP4GrTmpLH:      db
wP4GrTmpA:       db
wP4GrTmpB:       db
wP4GrEnd:

wP4InitType::    db     ; NES $7B4A: 0=normal, 1=ambush/back attack, 2=preemptive strike
wP4NoRun::       db     ; NES $7B4B: 0=runnable, 1=un-runnable
wP4RoundNum::    db     ; Current battle round (1-based)
wP4TurnIdx::     db     ; Current index into wP4TurnOrder (0..11)
wP4TurnOrder::   ds 12  ; NES $7D5E..$7D69: sorted combatant IDs (0..3 party, 4..11 enemy)
wP4TurnInit::    ds 12  ; NES $48..$53: (rand(1..40) + AGI) & $FF per combatant
