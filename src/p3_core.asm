; Final Fantasy II GBC - P3 Core Engine (Bank 20)
; 1:1 NES Party (4 slots + guests), Stackable Inventory, Equipment + 2H/Dual-Wield + Deltas,
; 16-Spell Magic + Tomes + Field Casting, and 3-Slot SRAM v2 (MBC3 SRAM Banks 1..3).

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "P3CoreEngine", ROMX, BANK[20]

; ---------------------------------------------------------------------------
; P3DispatchCmdImpl - unified command dispatcher for UI & tests
;   A = cmd:
;     1 = P3InitDefaults
;     2 = P3RecalcCharStats (arg0=char)
;     3 = P3CalcEquipDelta  (arg0=char, arg1=slot, arg2=item -> res0=dAtk, res1=dDef, res2=dEva)
;     4 = P3EquipItem       (arg0=char, arg1=slot, arg2=item -> res0=status)
;     5 = P3UnequipSlot     (arg0=char, arg1=slot -> res0=removed_item)
;     6 = P3InvAddItem      (arg0=item, arg1=qty -> res0=status)
;     7 = P3InvRemoveItem   (arg0=item, arg1=qty -> res0=status)
;     8 = P3UseConsumable   (arg0=char, arg1=item -> res0=status)
;     9 = P3LearnSpellTome  (arg0=char, arg1=tome_id -> res0=status)
;    10 = P3CastFieldSpell  (arg0=caster, arg1=spell_slot, arg2=target -> res0=status)
;    11 = P3SaveSlot        (arg0=slot 0..2 -> res0=status)
;    12 = P3LoadSlot        (arg0=slot 0..2 -> res0=status)
;    13 = P3CheckSlotStatus (arg0=slot 0..2 -> res0=SRAMV2_OK/EMPTY/CORRUPT)
;    14 = P3LoadGuestChar   (arg0=slot 0..3, arg1=nes_char_id 0..8)
; ---------------------------------------------------------------------------
P3DispatchCmdImpl::
    dec a
    cp 14
    ret nc
    add a
    ld hl, .jumpTbl
    add l
    ld l, a
    jr nc, .nc
    inc h
.nc:
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    jp hl

.jumpTbl:
    dw P3InitDefaultsImpl
    dw .cmdRecalc
    dw .cmdDelta
    dw .cmdEquip
    dw .cmdUnequip
    dw .cmdInvAdd
    dw .cmdInvRem
    dw .cmdUseItem
    dw .cmdLearnTome
    dw .cmdCastSpell
    dw .cmdSaveSlot
    dw .cmdLoadSlot
    dw .cmdCheckSlot
    dw .cmdLoadGuest

.cmdRecalc:
    ld a, [wP3CmdArg0]
    jp P3RecalcCharStatsImpl
.cmdDelta:
    jp P3CalcEquipDeltaImpl
.cmdEquip:
    jp P3EquipItemImpl
.cmdUnequip:
    jp P3UnequipSlotImpl
.cmdInvAdd:
    ld a, [wP3CmdArg0]
    ld b, a
    ld a, [wP3CmdArg1]
    ld c, a
    call P3InvAddItemImpl
    ld [wP3CmdRes0], a
    ret
.cmdInvRem:
    ld a, [wP3CmdArg0]
    ld b, a
    ld a, [wP3CmdArg1]
    ld c, a
    call P3InvRemoveItemImpl
    ld [wP3CmdRes0], a
    ret
.cmdUseItem:
    jp P3UseConsumableImpl
.cmdLearnTome:
    jp P3LearnSpellFromTomeImpl
.cmdCastSpell:
    jp P3CastFieldSpellImpl
.cmdSaveSlot:
    ld a, [wP3CmdArg0]
    call P3SaveSlotImpl
    ld [wP3CmdRes0], a
    ret
.cmdLoadSlot:
    ld a, [wP3CmdArg0]
    call P3LoadSlotImpl
    ld [wP3CmdRes0], a
    ret
.cmdCheckSlot:
    ld a, [wP3CmdArg0]
    call P3CheckSlotStatusImpl
    ld [wP3CmdRes0], a
    ret
.cmdLoadGuest:
    ld a, [wP3CmdArg0]
    ld b, a
    ld a, [wP3CmdArg1]
    jp P3LoadCharFromNES

; ---------------------------------------------------------------------------
; P3InitDefaultsImpl - initializes WRAM3 1 KB canonical state from NES Bank 0
; ---------------------------------------------------------------------------
P3InitDefaultsImpl::
    ; Clear entire WRAM Bank 3 $D000-$D3FF (1,024 bytes)
    ld hl, $D000
    ld bc, 1024
.clrLp:
    xor a
    call WriteWRAM3HL
    inc hl
    dec bc
    ld a, b
    or c
    jr nz, .clrLp

    ; Load 4 initial party members from NES Bank 0 $8F80 (Firion=0, Maria=1, Guy=2, Minwu=3)
    ld b, 0
    ld a, 0
    call P3LoadCharFromNES
    ld b, 1
    ld a, 1
    call P3LoadCharFromNES
    ld b, 2
    ld a, 2
    call P3LoadCharFromNES
    ld b, 3
    ld a, 3 ; Minwu (guest in slot 3!)
    call P3LoadCharFromNES

    ; Starter spells: Maria gets Fire (Lv1); Minwu gets Cure(Lv4), Life(Lv1), Esuna(Lv3), Teleport(Lv1), Warp(Lv1)
    ld hl, P3_PARTY_BASE + 1 * P3C_SIZE + P3C_SPELLS + 0
    ld a, SPELL_FIRE
    call WriteWRAM3HL
    ld hl, P3_SPLV_BASE + 1 * 16 + 0
    ld a, 1
    call WriteWRAM3HL

    ; Minwu's starter White Magic kit
    ld hl, P3_PARTY_BASE + 3 * P3C_SIZE + P3C_SPELLS
    ld a, SPELL_CURE
    call WriteWRAM3HL
    inc hl
    ld a, SPELL_LIFE
    call WriteWRAM3HL
    inc hl
    ld a, SPELL_ESUNA
    call WriteWRAM3HL
    inc hl
    ld a, SPELL_TELEPORT
    call WriteWRAM3HL
    inc hl
    ld a, SPELL_WARP
    call WriteWRAM3HL

    ld hl, P3_SPLV_BASE + 3 * 16
    ld a, 4 ; Cure Lv4
    call WriteWRAM3HL
    inc hl
    ld a, 1 ; Life Lv1
    call WriteWRAM3HL
    inc hl
    ld a, 3 ; Esuna Lv3
    call WriteWRAM3HL
    inc hl
    ld a, 1 ; Teleport Lv1
    call WriteWRAM3HL
    inc hl
    ld a, 1 ; Warp Lv1
    call WriteWRAM3HL

    ; Starter stackable inventory
    ld b, ITEM_POTION
    ld c, 3
    call P3InvAddItemImpl
    ld b, ITEM_ETHER
    ld c, 2
    call P3InvAddItemImpl
    ld b, ITEM_ANTIDOTE
    ld c, 2
    call P3InvAddItemImpl
    ld b, ITEM_MYTHRIL_SWD
    ld c, 1
    call P3InvAddItemImpl
    ld b, ITEM_LONGSWORD
    ld c, 1
    call P3InvAddItemImpl
    ld b, ITEM_BRONZE_SHLD
    ld c, 1
    call P3InvAddItemImpl
    ld b, ITEM_BOW
    ld c, 1
    call P3InvAddItemImpl
    ld b, ITEM_BRONZE_HELM
    ld c, 1
    call P3InvAddItemImpl
    ld b, ITEM_LEATHER_ARM
    ld c, 1
    call P3InvAddItemImpl
    ld b, ITEM_BRONZE_GLV
    ld c, 1
    call P3InvAddItemImpl
    ld b, TOME_CURE
    ld c, 2
    call P3InvAddItemImpl
    ld b, TOME_FIRE
    ld c, 1
    call P3InvAddItemImpl

    ; Initialize Gil = 500 ($01F4), Map = $05 (Altair), X=9, Y=16
    ld hl, P3_META_BASE
    ld a, $F4
    call WriteWRAM3HL
    inc hl
    ld a, $01
    call WriteWRAM3HL
    inc hl
    ld a, $05
    call WriteWRAM3HL
    inc hl
    ld a, 9
    call WriteWRAM3HL
    inc hl
    ld a, 16
    call WriteWRAM3HL
    ret

; ---------------------------------------------------------------------------
; P3LoadCharFromNES - copies NES Bank 0 $8F80 character record A (0..8) into slot B (0..3)
; ---------------------------------------------------------------------------
P3LoadCharFromNES:
    ld [wP3TmpId], a
    ld a, b
    ld [wP3TmpSlot], a

    ; Compute src HL = P3NesChars + nes_id * 64
    ld a, [wP3TmpId]
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl ; *64
    ld de, P3NesChars
    add hl, de
    ld d, h
    ld e, l ; DE = NES char record

    ; Compute dst HL = P3_PARTY_BASE + slot * 64
    ld a, [wP3TmpSlot]
    call GetCharBaseHL ; HL = WRAM3 char base

    ; Copy $00..$18 directly (id_flags, status, name[6], HP cur/max, MP cur/max, STR..MAG, eva, def)
    push hl
    push de
    ld b, $19
.cpMain:
    ld a, [de]
    inc de
    call WriteWRAM3HL
    inc hl
    dec b
    jr nz, .cpMain
    pop de
    pop hl

    ; Copy default Menu Font name for slots 0..3 (or Minwu/Guest name)
    push hl
    ld a, [wP3TmpId]
    ld c, a
    add a
    add a
    add c ; *5? No, *6 bytes per static name!
    add c
    ld de, P3DefaultNames
    ld l, a
    ld h, 0
    add hl, de
    ld d, h
    ld e, l ; DE = 6-byte Menu Font name
    pop hl
    push hl
    ld bc, P3C_NAME
    add hl, bc
    ld b, 6
.cpNm:
    ld a, [de]
    inc de
    call WriteWRAM3HL
    inc hl
    dec b
    jr nz, .cpNm
    pop hl

    ; Copy NES equipment ($19=Head, $1A=Body, $1B=Arms, $1C=RHand, $1D=LHand) -> P3C_EQ_* ($1A..$1E)
    ; Recompute NES record ptr DE = P3NesChars + nes_id*64 + $19
    push hl
    ld a, [wP3TmpId]
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, P3NesChars + $19
    add hl, de
    ld d, h
    ld e, l
    pop hl
    push hl
    ld bc, P3C_EQ_HEAD
    add hl, bc
    ld b, 5
.cpEq:
    ld a, [de]
    inc de
    call WriteWRAM3HL
    inc hl
    dec b
    jr nz, .cpEq
    pop hl

    ; Initialize weapon/shield skill levels = 1, XP = 0
    push hl
    ld bc, P3C_WPN_LV
    add hl, bc
    ld b, 8
    ld a, 1
.initLv:
    call WriteWRAM3HL
    inc hl
    dec b
    jr nz, .initLv
    ld b, 8
    xor a
.initXp:
    call WriteWRAM3HL
    inc hl
    dec b
    jr nz, .initXp
    pop hl

    ; Recalculate derived ATK, DEF, EVA% from NES Bank 12 tables
    ld a, [wP3TmpSlot]
    jp P3RecalcCharStatsImpl

; Helper: Input A = char slot (0..3) -> Output HL = $D000 + A*64
GetCharBaseHL:
    and 3
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl ; *64
    ld a, h
    add HIGH(P3_PARTY_BASE)
    ld h, a
    ret

; ---------------------------------------------------------------------------
; P3RecalcCharStatsImpl - exact NES Bank 12 Attack, Defense, Evade% computation
;   Input: A = char slot (0..3)
; ---------------------------------------------------------------------------
P3RecalcCharStatsImpl::
    ld [wP3TmpSlot], a
    call GetCharBaseHL
    ld d, h
    ld e, l ; DE = char base in WRAM3

    ; Base ATK = STR / 2
    ld hl, P3C_STR
    add hl, de
    call ReadWRAM3HL
    srl a
    ld [wP3CalcAtk], a

    ; Base DEF = STA / 2
    ld hl, P3C_STA
    add hl, de
    call ReadWRAM3HL
    srl a
    ld [wP3CalcDef], a

    ; Base EVA = AGI
    ld hl, P3C_AGI
    add hl, de
    call ReadWRAM3HL
    ld [wP3CalcEva], a

    ; Process R-Hand and L-Hand (Shields $31..$39 & Weapons $3A..$6E)
    ld hl, P3C_EQ_RHAND
    add hl, de
    call ReadWRAM3HL
    call .applyHandItem

    ld hl, P3C_EQ_LHAND
    add hl, de
    call ReadWRAM3HL
    call .applyHandItem

    ; Process Head, Body, Arms Armor ($70..$98)
    ld hl, P3C_EQ_HEAD
    add hl, de
    call ReadWRAM3HL
    call .applyArmorItem

    ld hl, P3C_EQ_BODY
    add hl, de
    call ReadWRAM3HL
    call .applyArmorItem

    ld hl, P3C_EQ_ARMS
    add hl, de
    call ReadWRAM3HL
    call .applyArmorItem

    ; Clamp EVA to 0..99 (stored as signed check: if bit 7 set -> 0; if > 99 -> 99)
    ld a, [wP3CalcEva]
    bit 7, a
    jr z, .evaPos
    xor a
    jr .evaStore
.evaPos:
    cp 100
    jr c, .evaStore
    ld a, 99
.evaStore:
    ld hl, P3C_EVA_PCT
    add hl, de
    call WriteWRAM3HL

    ld a, [wP3CalcDef]
    ld hl, P3C_DEF
    add hl, de
    call WriteWRAM3HL

    ld a, [wP3CalcAtk]
    ld hl, P3C_ATK
    add hl, de
    call WriteWRAM3HL
    ret

; Apply hand item A ($31..$6E) from NES Bank 12 Weapon/Shield table (9 bytes/entry)
.applyHandItem:
    cp $31
    ret c
    cp $6F
    ret nc
    push de
    sub $31
    ; offset = A * 9 = A*8 + A
    ld l, a
    ld h, 0
    ld b, h
    ld c, l
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, bc
    ld bc, P3NesWeapons
    add hl, bc ; HL = &P3NesWeapons[id - $31]

    inc hl
    ld a, [hl+] ; byte 1 = type (1=Shield, 2..7=Weapon)
    ld b, a
    inc hl      ; skip byte 2 (acc)
    ld c, [hl]  ; byte 3 = atk (or shield def!)
    inc hl
    ld d, [hl]  ; byte 4 = eva

    ; Add EVA
    ld a, [wP3CalcEva]
    add d
    ld [wP3CalcEva], a

    ; Shield (type == 1) adds byte 3 to DEF; Weapon (type >= 2) adds byte 3 to ATK
    ld a, b
    cp 1
    jr nz, .isWpn
    ld a, [wP3CalcDef]
    add c
    ld [wP3CalcDef], a
    pop de
    ret
.isWpn:
    ld a, [wP3CalcAtk]
    add c
    ld [wP3CalcAtk], a
    pop de
    ret

; Apply armor item A ($70..$98) from NES Bank 12 Armor table (6 bytes/entry)
.applyArmorItem:
    cp $70
    ret c
    cp $99
    ret nc
    push de
    sub $70
    ; offset = A * 6 = A*4 + A*2
    ld l, a
    ld h, 0
    add hl, hl ; *2
    ld b, h
    ld c, l
    add hl, hl ; *4
    add hl, bc ; *6
    ld bc, P3NesArmor
    add hl, bc ; HL = &P3NesArmor[id - $70]

    inc hl
    inc hl
    ld c, [hl] ; byte 2 = def
    inc hl
    ld d, [hl] ; byte 3 = evaP (penalty)

    ld a, [wP3CalcDef]
    add c
    ld [wP3CalcDef], a

    ld a, [wP3CalcEva]
    sub d
    jr nc, .noUnd
    xor a
.noUnd:
    ld [wP3CalcEva], a
    pop de
    ret

; Helper: IsItemTwoHanded - returns Z if item A is a 2H Bow (NES type == 7, IDs $68..$6E)
IsItemTwoHanded:
    cp $68
    jr c, .no2H
    cp $6F
    jr nc, .no2H
    xor a ; Z = 1 (is 2H)
    ret
.no2H:
    or 1  ; Z = 0 (not 2H)
    ret

; Helper: Map equip slot (0=RHand, 1=LHand, 2=Head, 3=Body, 4=Arms) -> struct offset in A
EquipSlotToOffset:
    ld hl, .tbl
    add l
    ld l, a
    jr nc, .nc
    inc h
.nc:
    ld a, [hl]
    ret
.tbl:
    db P3C_EQ_RHAND, P3C_EQ_LHAND, P3C_EQ_HEAD, P3C_EQ_BODY, P3C_EQ_ARMS

; ---------------------------------------------------------------------------
; P3CalcEquipDeltaImpl - computes signed (dAtk, dDef, dEva) for equipping item
;   Inputs: wP3CmdArg0=char, wP3CmdArg1=slot(0..4), wP3CmdArg2=new_item
;   Outputs: wP3CmdRes0=dAtk, wP3CmdRes1=dDef, wP3CmdRes2=dEva (signed 8-bit)
; ---------------------------------------------------------------------------
P3CalcEquipDeltaImpl::
    ld a, [wP3CmdArg0]
    call P3RecalcCharStatsImpl
    ld a, [wP3CmdArg0]
    call GetCharBaseHL
    ld d, h
    ld e, l

    ; Save old ATK, DEF, EVA and old RHand, LHand, target slot
    ld hl, P3C_ATK
    add hl, de
    call ReadWRAM3HL
    ld [wP3OldAtk], a
    ld hl, P3C_DEF
    add hl, de
    call ReadWRAM3HL
    ld [wP3OldDef], a
    ld hl, P3C_EVA_PCT
    add hl, de
    call ReadWRAM3HL
    ld [wP3OldEva], a

    ld hl, P3C_EQ_RHAND
    add hl, de
    call ReadWRAM3HL
    ld [wP3SavRH], a
    ld hl, P3C_EQ_LHAND
    add hl, de
    call ReadWRAM3HL
    ld [wP3SavLH], a

    ld a, [wP3CmdArg1]
    call EquipSlotToOffset
    ld l, a
    ld h, 0
    add hl, de
    call ReadWRAM3HL
    ld [wP3SavSlot], a

    ; Apply temporary equip (including 2H rule!)
    ld a, [wP3CmdArg2]
    call WriteWRAM3HL
    ld a, [wP3CmdArg1]
    or a ; R-Hand?
    jr nz, .chkLH2H
    ld a, [wP3CmdArg2]
    call IsItemTwoHanded
    jr nz, .doRecalc
    ; 2H in R-Hand -> clear L-Hand temporarily
    ld hl, P3C_EQ_LHAND
    add hl, de
    xor a
    call WriteWRAM3HL
    jr .doRecalc
.chkLH2H:
    cp 1 ; L-Hand?
    jr nz, .doRecalc
    ld a, [wP3CmdArg2]
    or a
    jr z, .doRecalc
    ld a, [wP3SavRH]
    call IsItemTwoHanded
    jr nz, .doRecalc
    ; Equipping L-Hand while 2H in R-Hand -> clear R-Hand temporarily
    ld hl, P3C_EQ_RHAND
    add hl, de
    xor a
    call WriteWRAM3HL

.doRecalc:
    ld a, [wP3CmdArg0]
    call P3RecalcCharStatsImpl

    ; Compute signed deltas (new - old)
    ld a, [wP3CmdArg0]
    call GetCharBaseHL
    ld d, h
    ld e, l
    ld hl, P3C_ATK
    add hl, de
    call ReadWRAM3HL
    ld b, a
    ld a, [wP3OldAtk]
    ld c, a
    ld a, b
    sub c
    ld [wP3CmdRes0], a

    ld hl, P3C_DEF
    add hl, de
    call ReadWRAM3HL
    ld b, a
    ld a, [wP3OldDef]
    ld c, a
    ld a, b
    sub c
    ld [wP3CmdRes1], a

    ld hl, P3C_EVA_PCT
    add hl, de
    call ReadWRAM3HL
    ld b, a
    ld a, [wP3OldEva]
    ld c, a
    ld a, b
    sub c
    ld [wP3CmdRes2], a

    ; Restore saved equipment & recalculate back to original stats
    ld a, [wP3CmdArg1]
    call EquipSlotToOffset
    ld l, a
    ld h, 0
    add hl, de
    ld a, [wP3SavSlot]
    call WriteWRAM3HL
    ld hl, P3C_EQ_RHAND
    add hl, de
    ld a, [wP3SavRH]
    call WriteWRAM3HL
    ld hl, P3C_EQ_LHAND
    add hl, de
    ld a, [wP3SavLH]
    call WriteWRAM3HL
    ld a, [wP3CmdArg0]
    jp P3RecalcCharStatsImpl

; ---------------------------------------------------------------------------
; P3EquipItemImpl - equips item from inventory into slot (enforces 2H & Dual-Wield)
;   Inputs: wP3CmdArg0=char, wP3CmdArg1=slot(0..4), wP3CmdArg2=item_id
; ---------------------------------------------------------------------------
P3EquipItemImpl::
    ; Remove 1 of new item from inventory (if item_id != 0)
    ld a, [wP3CmdArg2]
    or a
    jr z, .noRem
    ld b, a
    ld c, 1
    call P3InvRemoveItemImpl
    or a
    jr z, .noRem
    ; Not in inventory!
    ld a, 1
    ld [wP3CmdRes0], a
    ret
.noRem:
    ld a, [wP3CmdArg0]
    call GetCharBaseHL
    ld d, h
    ld e, l

    ; Return old item in target slot to inventory
    ld a, [wP3CmdArg1]
    call EquipSlotToOffset
    ld l, a
    ld h, 0
    add hl, de
    call ReadWRAM3HL
    or a
    jr z, .putNew
    push hl
    push de
    ld b, a
    ld c, 1
    call P3InvAddItemImpl
    pop de
    pop hl
.putNew:
    ld a, [wP3CmdArg2]
    call WriteWRAM3HL

    ; Enforce NES Two-Handed rule!
    ld a, [wP3CmdArg1]
    or a ; R-Hand?
    jr nz, .chkLH
    ld a, [wP3CmdArg2]
    call IsItemTwoHanded
    jr nz, .doneEq
    ; Auto-unequip L-Hand!
    ld hl, P3C_EQ_LHAND
    add hl, de
    call ReadWRAM3HL
    or a
    jr z, .doneEq
    push hl
    ld b, a
    ld c, 1
    call P3InvAddItemImpl
    pop hl
    xor a
    call WriteWRAM3HL
    jr .doneEq
.chkLH:
    cp 1 ; L-Hand?
    jr nz, .doneEq
    ld a, [wP3CmdArg2]
    or a
    jr z, .doneEq
    ld hl, P3C_EQ_RHAND
    add hl, de
    call ReadWRAM3HL
    call IsItemTwoHanded
    jr nz, .doneEq
    ; Auto-unequip 2H R-Hand!
    push hl
    ld b, a
    ld c, 1
    call P3InvAddItemImpl
    pop hl
    xor a
    call WriteWRAM3HL

.doneEq:
    ld a, [wP3CmdArg0]
    call P3RecalcCharStatsImpl
    xor a
    ld [wP3CmdRes0], a
    ret

; ---------------------------------------------------------------------------
; P3UnequipSlotImpl - unequips slot and returns item to inventory
;   Inputs: wP3CmdArg0=char, wP3CmdArg1=slot(0..4); Output: wP3CmdRes0=old_item
; ---------------------------------------------------------------------------
P3UnequipSlotImpl::
    ld a, [wP3CmdArg0]
    call GetCharBaseHL
    ld d, h
    ld e, l
    ld a, [wP3CmdArg1]
    call EquipSlotToOffset
    ld l, a
    ld h, 0
    add hl, de
    call ReadWRAM3HL
    ld [wP3CmdRes0], a
    or a
    ret z
    push hl
    ld b, a
    ld c, 1
    call P3InvAddItemImpl
    pop hl
    xor a
    call WriteWRAM3HL
    ld a, [wP3CmdArg0]
    jp P3RecalcCharStatsImpl

; ---------------------------------------------------------------------------
; Stackable Inventory (32 slots x 2B [item_id, count] at WRAM3 $D180-$D1BF)
; ---------------------------------------------------------------------------
; P3InvAddItemImpl: Input B=item_id, C=qty; Output A=0(OK), 1(full)
P3InvAddItemImpl::
    ld a, b
    or a
    jr z, .ok
    ; Pass 1: look for existing stack of B
    ld hl, P3_INV_BASE
    ld d, 32
.findExist:
    call ReadWRAM3HL
    cp b
    jr nz, .nextEx
    inc hl
    call ReadWRAM3HL
    add c
    cp 100
    jr c, .noCap
    ld a, 99
.noCap:
    call WriteWRAM3HL
.ok:
    xor a
    ret
.nextEx:
    inc hl
    inc hl
    dec d
    jr nz, .findExist

    ; Pass 2: find first empty slot
    ld hl, P3_INV_BASE
    ld d, 32
.findEmpty:
    call ReadWRAM3HL
    or a
    jr nz, .nextEm
    ld a, b
    call WriteWRAM3HL
    inc hl
    ld a, c
    cp 100
    jr c, .noCap2
    ld a, 99
.noCap2:
    call WriteWRAM3HL
    xor a
    ret
.nextEm:
    inc hl
    inc hl
    dec d
    jr nz, .findEmpty
    ld a, 1 ; inventory full
    ret

; P3InvRemoveItemImpl: Input B=item_id, C=qty; Output A=0(OK), 1(not enough)
P3InvRemoveItemImpl::
    ld hl, P3_INV_BASE
    ld d, 32
.lp:
    call ReadWRAM3HL
    cp b
    jr nz, .next
    inc hl
    call ReadWRAM3HL
    cp c
    jr c, .notEnough
    sub c
    call WriteWRAM3HL
    or a
    jr nz, .ok
    ; Stack hit 0 -> clear item_id to 0
    dec hl
    xor a
    call WriteWRAM3HL
.ok:
    xor a
    ret
.next:
    inc hl
    inc hl
    dec d
    jr nz, .lp
.notEnough:
    ld a, 1
    ret

; ---------------------------------------------------------------------------
; P3UseConsumableImpl - uses field consumable on target character
;   Inputs: wP3CmdArg0=char(0..3), wP3CmdArg1=item_id($C0..$C7)
;   Output: wP3CmdRes0=0(OK), 1(not in inv / unusable)
; ---------------------------------------------------------------------------
P3UseConsumableImpl::
    ld a, [wP3CmdArg1]
    cp $C0
    jp c, .fail
    cp $C8
    jp nc, .fail

    ; Consume 1 from inventory
    ld b, a
    ld c, 1
    call P3InvRemoveItemImpl
    or a
    jp nz, .fail

    ld a, [wP3CmdArg0]
    call GetCharBaseHL
    ld d, h
    ld e, l

    ld a, [wP3CmdArg1]
    cp ITEM_POTION
    jr z, .usePotion
    cp ITEM_HIPOTION
    jr z, .useHiPotion
    cp ITEM_ETHER
    jr z, .useEther
    cp ITEM_ANTIDOTE
    jr z, .useAntidote
    cp ITEM_EYEDROPS
    jr z, .useEyeDrops
    cp ITEM_GOLDNEEDLE
    jr z, .useGoldNeedle
    cp ITEM_PHOENIX
    jr z, .usePhoenix
    ; ITEM_ELIXIR: full HP & MP!
    ld hl, P3C_MAXHP_LO
    add hl, de
    call ReadWRAM3HL
    ld b, a
    inc hl
    call ReadWRAM3HL
    ld c, a
    ld hl, P3C_HP_LO
    add hl, de
    ld a, b
    call WriteWRAM3HL
    inc hl
    ld a, c
    call WriteWRAM3HL
    ld hl, P3C_MAXMP_LO
    add hl, de
    call ReadWRAM3HL
    ld b, a
    inc hl
    call ReadWRAM3HL
    ld c, a
    ld hl, P3C_MP_LO
    add hl, de
    ld a, b
    call WriteWRAM3HL
    inc hl
    ld a, c
    call WriteWRAM3HL
    jr .ok

.usePotion:
    ld bc, 30
    call HealCharHPByBC
    jr .ok
.useHiPotion:
    ld bc, 150
    call HealCharHPByBC
    jr .ok
.useEther:
    ld bc, 20
    call HealCharMPByBC
    jr .ok
.useAntidote:
    ld a, ~%00000001
    jr .clrStat
.useEyeDrops:
    ld a, ~%00000010
    jr .clrStat
.useGoldNeedle:
    ld a, ~%00001000
    jr .clrStat
.usePhoenix:
    ld hl, P3C_STATUS
    add hl, de
    call ReadWRAM3HL
    and ~%10000000
    call WriteWRAM3HL
    ld bc, 10
    call HealCharHPByBC
    jr .ok
.clrStat:
    ld b, a
    ld hl, P3C_STATUS
    add hl, de
    call ReadWRAM3HL
    and b
    call WriteWRAM3HL
.ok:
    xor a
    ld [wP3CmdRes0], a
    ret
.fail:
    ld a, 1
    ld [wP3CmdRes0], a
    ret

; HealCharHPByBC - adds 16-bit BC to char DE's HP, clamped to MaxHP
HealCharHPByBC:
    push de
    ld hl, P3C_HP_LO
    add hl, de
    call ReadWRAM3HL
    add c
    ld c, a
    inc hl
    call ReadWRAM3HL
    adc b
    ld b, a ; BC = new HP

    ; Compare against MaxHP
    ld hl, P3C_MAXHP_HI
    add hl, de
    call ReadWRAM3HL
    cp b
    jr c, .clamp
    jr nz, .store
    dec hl
    call ReadWRAM3HL
    cp c
    jr nc, .store
.clamp:
    ld hl, P3C_MAXHP_LO
    add hl, de
    call ReadWRAM3HL
    ld c, a
    inc hl
    call ReadWRAM3HL
    ld b, a
.store:
    ld hl, P3C_HP_LO
    add hl, de
    ld a, c
    call WriteWRAM3HL
    inc hl
    ld a, b
    call WriteWRAM3HL
    pop de
    ret

; HealCharMPByBC - adds 16-bit BC to char DE's MP, clamped to MaxMP
HealCharMPByBC:
    push de
    ld hl, P3C_MP_LO
    add hl, de
    call ReadWRAM3HL
    add c
    ld c, a
    inc hl
    call ReadWRAM3HL
    adc b
    ld b, a

    ld hl, P3C_MAXMP_HI
    add hl, de
    call ReadWRAM3HL
    cp b
    jr c, .clamp
    jr nz, .store
    dec hl
    call ReadWRAM3HL
    cp c
    jr nc, .store
.clamp:
    ld hl, P3C_MAXMP_LO
    add hl, de
    call ReadWRAM3HL
    ld c, a
    inc hl
    call ReadWRAM3HL
    ld b, a
.store:
    ld hl, P3C_MP_LO
    add hl, de
    ld a, c
    call WriteWRAM3HL
    inc hl
    ld a, b
    call WriteWRAM3HL
    pop de
    ret

; ---------------------------------------------------------------------------
; 16-Spell Magic: Learn from Tome & Cast Outside Battle
; ---------------------------------------------------------------------------
; P3LearnSpellFromTomeImpl: arg0=char(0..3), arg1=tome_id($D1..$FF)
; Output: res0 = 0(OK), 1(already known/invalid), 2(16 slots full), 3(not in inv)
P3LearnSpellFromTomeImpl::
    ld a, [wP3CmdArg1]
    cp $D1
    jr c, .errInv
    sub $D0
    ld [wP3TmpSpId], a ; spell_id (1..47)

    ld a, [wP3CmdArg0]
    call GetCharBaseHL
    ld bc, P3C_SPELLS
    add hl, bc
    ld d, h
    ld e, l ; DE = &char.spells[0]

    ; Check duplicate & find first empty slot (0..15)
    ld b, 0
    ld c, $FF ; first empty slot
.scan:
    call ReadWRAM3HL
    ld [wP3TmpVal], a
    ld a, [wP3TmpSpId]
    ld l, a
    ld a, [wP3TmpVal]
    cp l
    jr z, .errDup
    or a
    jr nz, .next
    ld a, c
    cp $FF
    jr nz, .next
    ld c, b
.next:
    ; Recompute HL = DE + B + 1
    inc b
    ld l, b
    ld h, 0
    add hl, de
    ld a, b
    cp 16
    jr nz, .scan

    ld a, c
    cp $FF
    jr z, .errFull

    ; Consume Tome from inventory
    push bc
    push de
    ld a, [wP3CmdArg1]
    ld b, a
    ld c, 1
    call P3InvRemoveItemImpl
    pop de
    pop bc
    or a
    jr nz, .errNoItem

    ; Write spell_id into slot C, level = 1, XP = 0
    ld l, c
    ld h, 0
    add hl, de
    ld a, [wP3TmpSpId]
    call WriteWRAM3HL

    ; Level at P3_SPLV_BASE ($D100) + char*16 + C; XP at P3_SPXP_BASE ($D140) + char*16 + C
    ld a, [wP3CmdArg0]
    swap a
    and $F0
    add c
    ld l, a
    ld h, HIGH(P3_SPLV_BASE)
    ld a, 1
    call WriteWRAM3HL

    ld a, l
    add $40
    ld l, a
    xor a
    call WriteWRAM3HL

    xor a
    ld [wP3CmdRes0], a
    ret
.errDup:
.errInv:
    ld a, 1
    ld [wP3CmdRes0], a
    ret
.errFull:
    ld a, 2
    ld [wP3CmdRes0], a
    ret
.errNoItem:
    ld a, 3
    ld [wP3CmdRes0], a
    ret

; P3CastFieldSpellImpl: arg0=caster(0..3), arg1=spell_slot(0..15), arg2=target(0..3)
; Output: res0 = 0(OK), 1(not enough MP), 2(not field-castable / empty)
P3CastFieldSpellImpl::
    ld a, [wP3CmdArg0]
    call GetCharBaseHL
    ld d, h
    ld e, l ; DE = caster base

    ; Read spell_id = caster.spells[slot]
    ld a, [wP3CmdArg1]
    and $0F
    add P3C_SPELLS
    ld l, a
    ld h, 0
    add hl, de
    call ReadWRAM3HL
    or a
    jp z, .notField
    cp 49 ; Guard P3SpellTable bounds (entries 0..48) against reading past table
    jp nc, .notField
    ld [wP3TmpSpId], a

    ; Look up P3SpellTable[spell_id] (3 bytes: base_mp, field_ok, base_power)
    ld c, a
    add a
    add c ; *3
    ld hl, P3SpellTable
    add l
    ld l, a
    jr nc, .stNc
    inc h
.stNc:
    ld a, [hl+]
    ld [wP3TmpBaseMP], a
    ld a, [hl+]
    or a
    jp z, .notField ; field_ok == 0!
    ld a, [hl]
    ld [wP3TmpPower], a

    ; Read spell_lv = P3_SPLV_BASE[caster*16 + slot]
    ld a, [wP3CmdArg0]
    swap a
    and $F0
    ld b, a
    ld a, [wP3CmdArg1]
    and $0F
    add b
    ld l, a
    ld h, HIGH(P3_SPLV_BASE)
    call ReadWRAM3HL
    or a
    jr nz, .lvOk
    inc a
.lvOk:
    ld [wP3TmpSpLv], a

    ; MP cost = base_mp * spell_lv
    ld b, a
    ld a, [wP3TmpBaseMP]
    ld c, a
    xor a
.mulMP:
    add c
    dec b
    jr nz, .mulMP
    ld [wP3TmpMPCost], a

    ; Check caster MP >= MP cost (16-bit check: if hi > 0 always enough; else lo >= cost)
    ld hl, P3C_MP_HI
    add hl, de
    call ReadWRAM3HL
    or a
    jr nz, .deductMP
    dec hl
    call ReadWRAM3HL
    ld b, a
    ld a, [wP3TmpMPCost]
    cp b
    jr z, .deductMP
    jp nc, .noMP

.deductMP:
    ld hl, P3C_MP_LO
    add hl, de
    call ReadWRAM3HL
    ld b, a
    ld a, [wP3TmpMPCost]
    ld c, a
    ld a, b
    sub c
    call WriteWRAM3HL
    jr nc, .mpDone
    inc hl
    call ReadWRAM3HL
    dec a
    call WriteWRAM3HL
.mpDone:
    ; Read caster SPI for Cure scaling
    ld hl, P3C_SPI
    add hl, de
    call ReadWRAM3HL
    ld [wP3TmpSpi], a

    ; Switch DE to target character
    ld a, [wP3CmdArg2]
    call GetCharBaseHL
    ld d, h
    ld e, l

    ld a, [wP3TmpSpId]
    cp SPELL_CURE
    jr z, .doCure
    cp SPELL_LIFE
    jr z, .doLife
    cp SPELL_REVIVE
    jr z, .doLife
    cp SPELL_ESUNA
    jr z, .doEsuna
    cp SPELL_BASUNA
    jr z, .doBasuna
    cp SPELL_STONA
    jr z, .doStona
    ; SPELL_TELEPORT (4) / SPELL_WARP (5) -> set warp flag in res1
    ld a, 1
    ld [wP3CmdRes1], a
    jr .ok

.doCure:
    ; Heal = base_power + spell_lv * 16 + caster_spi
    ld a, [wP3TmpSpLv]
    swap a
    and $F0
    ld b, a
    ld a, [wP3TmpPower]
    add b
    ld c, a
    ld b, 0
    jr nc, .c1
    inc b
.c1:
    ld a, [wP3TmpSpi]
    add c
    ld c, a
    jr nc, .c2
    inc b
.c2:
    call HealCharHPByBC
    jr .ok

.doLife:
    ld hl, P3C_STATUS
    add hl, de
    call ReadWRAM3HL
    and ~%10000000
    call WriteWRAM3HL
    ld bc, 25
    call HealCharHPByBC
    jr .ok

.doEsuna:
    ld hl, P3C_STATUS
    add hl, de
    call ReadWRAM3HL
    and STAT_KO ; keep KO only, clear Poison/Dark/Silence/Stone
    call WriteWRAM3HL
    jr .ok

.doBasuna:
    ld hl, P3C_STATUS
    add hl, de
    call ReadWRAM3HL
    and STAT_KO | STAT_STONE ; keep KO & Stone, clear Poison/Blind/Silence/Sleep/Paralyze/Confuse
    call WriteWRAM3HL
    jr .ok

.doStona:
    ld hl, P3C_STATUS
    add hl, de
    call ReadWRAM3HL
    and ~STAT_STONE ; clear Stone
    call WriteWRAM3HL

.ok:
    xor a
    ld [wP3CmdRes0], a
    ret
.noMP:
    ld a, 1
    ld [wP3CmdRes0], a
    ret
.notField:
    ld a, 2
    ld [wP3CmdRes0], a
    ret

; ---------------------------------------------------------------------------
; 3-Slot SRAM v2 (MBC3 SRAM Banks 1, 2, 3 at $A000-$A3FF = 1,024 B per slot)
; Header at $D3F0/$A3F0: "FF2V", $02 (ver), $01 (valid), slot, $00, chk_lo, chk_hi
; ---------------------------------------------------------------------------
; ComputeWRAM3Checksum - returns B=additive sum, C=XOR^$5A over WRAM3 $D000-$D3EF
ComputeWRAM3Checksum:
    ld hl, $D000
    ld de, 1008 ; $03F0 bytes
    ld b, 0
    ld c, $5A
.lp:
    call ReadWRAM3HL
    ld [wP3TmpVal], a
    add b
    ld b, a
    ld a, [wP3TmpVal]
    xor c
    ld c, a
    inc hl
    dec de
    ld a, d
    or e
    jr nz, .lp
    ret

; P3SaveSlotImpl: Input A = slot (0, 1, 2); Output A = SRAMV2_OK (0)
P3SaveSlotImpl::
    cp 3
    jr c, .validSlot
    ld a, 1
    ret
.validSlot:
    ld [wP3TmpSlot], a
    call ComputeWRAM3Checksum ; B=sum, C=xor^$5A

    ; Write 16-byte SRAM v2 Header into WRAM3 $D3F0-$D3FF
    ld hl, P3_HDR_BASE
    ld a, $46 ; 'F'
    call WriteWRAM3HL
    inc hl
    ld a, $46 ; 'F'
    call WriteWRAM3HL
    inc hl
    ld a, $32 ; '2'
    call WriteWRAM3HL
    inc hl
    ld a, $56 ; 'V'
    call WriteWRAM3HL
    inc hl
    ld a, $02 ; Version 2
    call WriteWRAM3HL
    inc hl
    ld a, $01 ; Valid
    call WriteWRAM3HL
    inc hl
    ld a, [wP3TmpSlot]
    call WriteWRAM3HL
    inc hl
    xor a
    call WriteWRAM3HL
    inc hl
    ld a, b ; chk_lo
    call WriteWRAM3HL
    inc hl
    ld a, c ; chk_hi
    call WriteWRAM3HL
    ; Persist interior location in reserved header bytes $D3FA-$D3FD (backward-compatible w/ v1.0.7!)
    inc hl
    ld a, $A5 ; interior location marker
    call WriteWRAM3HL
    inc hl
    ld a, [wIntMapId]
    call WriteWRAM3HL
    inc hl
    ld a, [wIntX]
    call WriteWRAM3HL
    inc hl
    ld a, [wIntY]
    call WriteWRAM3HL

    ; Enable MBC3 SRAM & select SRAM Bank (slot + 1)
    ld a, $0A
    ld [$0000], a
    ld a, [wP3TmpSlot]
    inc a
    ld [$4000], a

    ; Copy 1,024 bytes WRAM3 $D000-$D3FF -> SRAM $A000-$A3FF
    ld hl, $D000
    ld de, $A000
    ld bc, 1024
.copyOut:
    call ReadWRAM3HL
    ld [de], a
    inc hl
    inc de
    dec bc
    ld a, b
    or c
    jr nz, .copyOut

    ; Lock SRAM & restore Bank 0
    xor a
    ld [$4000], a
    ld [$0000], a
    ; Restore interior location if marker $A5 is present at WRAM3 $D3FA
    ld hl, P3_HDR_BASE + 10
    call ReadWRAM3HL
    cp $A5
    jr nz, .noIntLoc
    inc hl
    call ReadWRAM3HL
    ld [wIntMapId], a
    inc hl
    call ReadWRAM3HL
    ld [wIntX], a
    inc hl
    call ReadWRAM3HL
    ld [wIntY], a
.noIntLoc:
    xor a ; SRAMV2_OK
    ret

; P3CheckSlotStatusImpl: Input A = slot (0..2); Output A = OK(0), EMPTY(1), CORRUPT(2)
P3CheckSlotStatusImpl::
    cp 3
    jr c, .okS
    ld a, SRAMV2_EMPTY
    ret
.okS:
    ld [wP3TmpSlot], a
    ld a, $0A
    ld [$0000], a
    ld a, [wP3TmpSlot]
    inc a
    ld [$4000], a

    ; Check magic "FF2V" + version $02 at $A3F0..$A3F4
    ld hl, $A3F0
    ld a, [hl+]
    cp $46
    jr nz, .isEmpty
    ld a, [hl+]
    cp $46
    jr nz, .isEmpty
    ld a, [hl+]
    cp $32
    jr nz, .isEmpty
    ld a, [hl+]
    cp $56
    jr nz, .isEmpty
    ld a, [hl+]
    cp $02
    jr nz, .isEmpty

    ; Recompute checksum over SRAM $A000-$A3EF (1,008 bytes)
    ld hl, $A000
    ld de, 1008
    ld b, 0
    ld c, $5A
.chkLp:
    ld a, [hl+]
    ld [wP3TmpVal], a
    add b
    ld b, a
    ld a, [wP3TmpVal]
    xor c
    ld c, a
    dec de
    ld a, d
    or e
    jr nz, .chkLp

    ld a, [$A3F8]
    cp b
    jr nz, .isCorrupt
    ld a, [$A3F9]
    cp c
    jr nz, .isCorrupt

    xor a
    ld [$4000], a
    ld [$0000], a
    ; Restore interior location if marker $A5 is present at WRAM3 $D3FA
    ld hl, P3_HDR_BASE + 10
    call ReadWRAM3HL
    cp $A5
    jr nz, .noIntLoc
    inc hl
    call ReadWRAM3HL
    ld [wIntMapId], a
    inc hl
    call ReadWRAM3HL
    ld [wIntX], a
    inc hl
    call ReadWRAM3HL
    ld [wIntY], a
.noIntLoc:
    xor a ; SRAMV2_OK
    ret

.isEmpty:
    xor a
    ld [$4000], a
    ld [$0000], a
    ld a, SRAMV2_EMPTY
    ret

.isCorrupt:
    xor a
    ld [$4000], a
    ld [$0000], a
    ld a, SRAMV2_CORRUPT
    ret

; P3LoadSlotImpl: Input A = slot (0..2); Output A = OK(0), EMPTY(1), CORRUPT(2)
P3LoadSlotImpl::
    ld [wP3TmpSlot], a
    call P3CheckSlotStatusImpl
    or a
    ret nz ; Refuse to load empty or corrupted slot!

    ld a, $0A
    ld [$0000], a
    ld a, [wP3TmpSlot]
    inc a
    ld [$4000], a

    ; Copy 1,024 bytes SRAM $A000-$A3FF -> WRAM3 $D000-$D3FF
    ld hl, $D000
    ld de, $A000
    ld bc, 1024
.copyIn:
    ld a, [de]
    call WriteWRAM3HL
    inc hl
    inc de
    dec bc
    ld a, b
    or c
    jr nz, .copyIn

    xor a
    ld [$4000], a
    ld [$0000], a
    ; Restore interior location if marker $A5 is present at WRAM3 $D3FA
    ld hl, P3_HDR_BASE + 10
    call ReadWRAM3HL
    cp $A5
    jr nz, .noIntLoc
    inc hl
    call ReadWRAM3HL
    ld [wIntMapId], a
    inc hl
    call ReadWRAM3HL
    ld [wIntX], a
    inc hl
    call ReadWRAM3HL
    ld [wIntY], a
.noIntLoc:
    ; Clamp P7_GIGAS_STAGE ($D202): valid values are 0..3 (3=cleared); reset any >= 4 to 0
    ld hl, P7_GIGAS_STAGE
    call ReadWRAM3HL
    cp 4
    jr c, .gigasStageOk
    xor a
    call WriteWRAM3HL
.gigasStageOk:
    xor a ; SRAMV2_OK
    ret

; ---------------------------------------------------------------------------
; Authentic NES Tables (Extracted 1:1 from Bank 0 & Bank 12) + Spell Table
; ---------------------------------------------------------------------------
; Spell Table: db base_mp, field_ok(1=yes), base_power (indexed by spell_id 0..48; aligned with P4SpellDB)
P3SpellTable::
    db 0, 0,  0 ;  0: None
    db 1, 1, 20 ;  1: Cure     (1 MP/lv, field OK)
    db 5, 1,  0 ;  2: Life     (5 MP/lv, field OK)
    db 3, 1,  0 ;  3: Esuna    (3 MP/lv, field OK)
    db 4, 1,  0 ;  4: Teleport (4 MP/lv, field OK)
    db 4, 1,  0 ;  5: Warp     (4 MP/lv, field OK)
    db 1, 0, 24 ;  6: Fire     (1 MP/lv, battle only)
    db 1, 0, 24 ;  7: Blizzard (1 MP/lv, battle only)
    db 1, 0, 24 ;  8: Thunder  (1 MP/lv, battle only)
    db 2, 0, 20 ;  9: Scourge
    db 5, 0, 48 ; 10: Flare
    db 5, 0, 44 ; 11: Holy
    db 8, 0, 64 ; 12: Ultima
    db 2, 0,  0 ; 13: Protect
    db 2, 0,  0 ; 14: Shell
    db 2, 0,  0 ; 15: Blink
    db 3, 0,  0 ; 16: Haste
    db 3, 0,  0 ; 17: Berserk
    db 3, 0,  0 ; 18: Aura
    db 3, 0,  0 ; 19: Barrier
    db 4, 0,  0 ; 20: Wall
    db 3, 0,  0 ; 21: Dispel
    db 5, 0,  0 ; 22: Death
    db 5, 0,  0 ; 23: Break
    db 3, 0,  0 ; 24: Mini
    db 3, 0,  0 ; 25: Toad
    db 4, 0, 24 ; 26: Drain
    db 3, 0, 16 ; 27: Aspir
    db 3, 0, 16 ; 28: Osmose
    db 2, 0,  0 ; 29: Sleep
    db 2, 0,  0 ; 30: Stun
    db 2, 0,  0 ; 31: Confuse
    db 1, 0,  0 ; 32: Blind
    db 2, 0,  0 ; 33: Silence
    db 2, 0,  0 ; 34: Curse
    db 2, 0,  0 ; 35: Fog/Amnesia
    db 2, 0,  0 ; 36: Venom/Poison
    db 2, 0,  0 ; 37: Slow
    db 2, 0,  0 ; 38: Fear
    db 4, 0,  0 ; 39: Swap
    db 1, 1,  0 ; 40: Basuna   (1 MP/lv, field OK: clears Poison/Blind/Silence/Sleep/Paralyze/Confuse)
    db 1, 0,  0 ; 41: Peep
    db 3, 1,  0 ; 42: Stona    (3 MP/lv, field OK: clears Stone)
    db 2, 0, 18 ; 43: Breeze
    db 2, 0, 16 ; 44: Sap
    db 3, 0,  0 ; 45: Stop
    db 2, 0,  0 ; 46: Anti
    db 6, 1,  0 ; 47: Revive   (6 MP/lv, field OK: revives KO to 25 HP)
    db 6, 0, 56 ; 48: Destroy

; Verbatim NES Bank 12 Spell/Ability Table ($85D9, 48 x 7 B = 336 B)
P3NesSpells:: INCBIN "p3_nes_spells.bin"

; Default 6-byte Menu Font names for NES char IDs 0..8
P3DefaultNames:
    db $1F,$3C,$45,$3C,$42,$41 ; 0: Firion
    db $26,$34,$45,$3C,$34,$01 ; 1: Maria
    db $20,$48,$4C,$01,$01,$01 ; 2: Guy
    db $26,$3C,$41,$4A,$48,$01 ; 3: Minwu
    db $23,$42,$46,$38,$39,$01 ; 4: Josef
    db $20,$42,$45,$37,$42,$41 ; 5: Gordon
    db $25,$38,$3C,$3F,$34,$01 ; 6: Leila
    db $2B,$3C,$36,$34,$45,$37 ; 7: Ricard
    db $25,$38,$42,$41,$01,$01 ; 8: Leon

P3NesChars::    INCBIN "p3_nes_chars.bin"    ; 9 x 64 B = 576 B (Bank 0 $8F80)
P3NesWeapons::  INCBIN "p3_nes_weapons.bin"  ; 62 x 9 B = 558 B (Bank 12 $00FE)
P3NesArmor::    INCBIN "p3_nes_armor.bin"    ; 41 x 6 B = 246 B (Bank 12 $0004)

SECTION "P3CoreWRAMScratch", WRAM0
wP3TmpId:       db
wP3TmpSlot:     db
wP3TmpVal:      db
wP3CalcAtk:     db
wP3CalcDef:     db
wP3CalcEva:     db
wP3OldAtk:      db
wP3OldDef:      db
wP3OldEva:      db
wP3SavRH:       db
wP3SavLH:       db
wP3SavSlot:     db
wP3TmpSpId:     db
wP3TmpSpLv:     db
wP3TmpBaseMP:   db
wP3TmpPower:    db
wP3TmpMPCost:   db
wP3TmpSpi:      db
