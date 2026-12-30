; Final Fantasy II GBC - P7 Complete Story Event Engine (Bank 27)
; Full NES Main Quest Chain: 4 Black Knights Intro -> Altair -> Wild Rose -> Scott's Ring ->
; Minwu -> Semitt Falls Mythril -> Josef -> Snow Cavern Bell -> Gordon -> Kashuan Sunfire ->
; Dreadnought -> Leila -> Deist Wyvern -> Ricard -> Mysidia Ultima + Airship -> Cyclone ->
; Leon -> Pandaemonium Emperor Final (Multi-Phase) -> Full Ending & Credits.
; All story flags, world state, key items, keywords & 64 chest bits persist in WRAM3 / SRAM v2!

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "P7StoryEngine", ROMX, BANK[27]

; ---------------------------------------------------------------------------
; P7DispatchCmdImpl - triggers Story Event A (1..15)
;   Output: wP7CmdRes0 = 0 (OK), 1 (GATE_REFUSED), 2 (ALREADY_DONE)
; ---------------------------------------------------------------------------
P7DispatchCmdImpl::
    dec a
    cp 15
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
    dw EvIntroBlackKnights ;  1: EV_INTRO_BK
    dw EvHildaWildRose     ;  2: EV_HILDA_WR
    dw EvGuardScottsRing   ;  3: EV_GUARD_RING (GATED: Wild Rose)
    dw EvMinwuJoins        ;  4: EV_MINWU_JOIN (GATED: Scott's Ring)
    dw EvSemittMythril     ;  5: EV_SEMITT_MYTH (Minwu -> Josef)
    dw EvSnowCavernBell    ;  6: EV_SNOW_BELL   (Josef -> Gordon)
    dw EvKashuanSunfire    ;  7: EV_KASHUAN_SUN (GATED: Goddess's Bell)
    dw EvDreadnoughtSpawn  ;  8: EV_DREAD_SPAWN (World: Dreadnought active)
    dw EvDreadnoughtDestr  ;  9: EV_DREAD_DESTR (GATED: Sunfire; Gordon -> Leila)
    dw EvDeistWyvern       ; 10: EV_DEIST_WYV   (Leila -> Ricard)
    dw EvMysidiaUltima     ; 11: EV_MYSIDIA_ULT (GATED: Crystal Rod; Airship unlock)
    dw EvCycloneSpawn      ; 12: EV_CYCLONE_SPWN (World: Cyclone active)
    dw EvCycloneEmperor1   ; 13: EV_CYCLONE_EMP1 (Emperor 1; Ricard -> Leon)
    dw EvPandaEmperorFinal ; 14: EV_PANDA_EMP2  (Emperor Final -> Ending)
    dw EvOpenPersistentCh  ; 15: EV_OPEN_CHEST  (arg0=chest_id 0..63, arg1=key_lo_bit)

; Helper: Set bit mask B in WRAM3 address HL
SetWRAM3Bit:
    call ReadWRAM3HL
    or b
    jp WriteWRAM3HL

; Helper: Clear bit mask B (complement) in WRAM3 address HL
ClrWRAM3Bit:
    call ReadWRAM3HL
    and b
    jp WriteWRAM3HL

; Helper: Swap Guest Character A (NES char ID 3..8) into P3 Party Slot 3
SwapGuestSlot3:
    ld [wP7TmpGuest], a
    ld hl, P7_ACTIVE_GUEST
    call WriteWRAM3HL
    ld a, 3 ; Slot 3
    ld [wP3CmdArg0], a
    ld a, [wP7TmpGuest]
    ld [wP3CmdArg1], a
    ld a, 14 ; P3LoadGuestChar
    jp P3DispatchCmd

; 1. 4 Black Knights Unwinnable Intro Battle -> Defeated (NOT Game Over!) -> Altair
EvIntroBlackKnights:
    ; Scripted defeat: party survives at 1 HP, wP4BattleResult stays BRES_ONGOING (0)
    xor a
    ld [wP4BattleResult], a
    ld hl, P3_PARTY_BASE + P3C_HP_LO
    ld a, 1
    call WriteWRAM3HL

    ld hl, P7_FLAGS_LO
    ld b, %00000001 ; Intro defeated
    call SetWRAM3Bit
    ld hl, P7_STAGE
    ld a, 1
    call WriteWRAM3HL

    ld a, BGM_BOSS
    call PlayBGM
    ld a, SCENE_BK_INTRO
    ld [wP7SceneId], a
    xor a
    ld [wP7CmdRes0], a
    ret

; 2. Hilda Audience -> Learn Wild Rose
EvHildaWildRose:
    ld hl, P7_KW_LO
    ld b, %00000001 ; Wild Rose
    call SetWRAM3Bit
    ld a, [wLearnedKeywords]
    or KWF_WILD_ROSE
    ld [wLearnedKeywords], a
    ld hl, P7_FLAGS_LO
    ld b, %00000010
    call SetWRAM3Bit
    xor a
    ld [wP7CmdRes0], a
    ret

; 3. Rebel HQ Guard -> Scott's Ring (GATED by KW Wild Rose!)
EvGuardScottsRing:
    ld hl, P7_KW_LO
    call ReadWRAM3HL
    bit 0, a
    jp z, GateRefused
    ld hl, P7_KEY_LO
    ld b, %00000001 ; Scott's Ring
    call SetWRAM3Bit
    ld hl, P7_FLAGS_LO
    ld b, %00000100
    call SetWRAM3Bit
    xor a
    ld [wP7CmdRes0], a
    ret

; 4. Hilda Accepts Scott's Ring -> Minwu Joins Slot 3 (GATED by Scott's Ring!)
EvMinwuJoins:
    ld hl, P7_KEY_LO
    call ReadWRAM3HL
    bit 0, a
    jp z, GateRefused
    ld a, 3 ; Minwu (NES ID 3)
    call SwapGuestSlot3
    ld hl, P7_FLAGS_LO
    ld b, %00001000
    call SetWRAM3Bit
    ld hl, P7_STAGE
    ld a, 2
    call WriteWRAM3HL
    xor a
    ld [wP7CmdRes0], a
    ret

; 5. Semitt Falls Mythril -> Minwu Leaves, Josef Joins Slot 3
EvSemittMythril:
    ld hl, P7_KEY_LO
    ld b, %00000110 ; Mythril (bit 1) + Snowcraft (bit 2, Semitt Falls B1F)
    call SetWRAM3Bit
    ld hl, P7_KW_LO
    ld b, %00000010 ; KW Mythril
    call SetWRAM3Bit
    ld a, 4 ; Josef (NES ID 4)
    call SwapGuestSlot3
    ld hl, P7_FLAGS_LO
    ld b, %00110000 ; Mythril + Josef joined
    call SetWRAM3Bit
    ld hl, P7_STAGE
    ld a, 3
    call WriteWRAM3HL
    xor a
    ld [wP7CmdRes0], a
    ret

; 6. Snow Cavern Goddess's Bell -> Josef Leaves, Gordon Joins Slot 3
EvSnowCavernBell:
    ld hl, P7_KEY_LO
    ld b, %00001000 ; Goddess's Bell
    call SetWRAM3Bit
    ld a, 5 ; Gordon (NES ID 5)
    call SwapGuestSlot3
    ld hl, P7_FLAGS_LO
    ld b, %01000000
    call SetWRAM3Bit
    ld hl, P7_STAGE
    ld a, 4
    call WriteWRAM3HL
    xor a
    ld [wP7CmdRes0], a
    ret

; 7. Kashuan Keep Sunfire (GATED by Goddess's Bell!)
EvKashuanSunfire:
    ld hl, P7_KEY_LO
    call ReadWRAM3HL
    bit 3, a ; Goddess's Bell required!
    jp z, GateRefused
    ld hl, P7_KEY_LO
    ld b, %00100000 ; Sunfire
    call SetWRAM3Bit
    ld hl, P7_FLAGS_LO
    ld b, %10000000
    call SetWRAM3Bit
    ld hl, P7_STAGE
    ld a, 5
    call WriteWRAM3HL
    xor a
    ld [wP7CmdRes0], a
    ret

; 8. Dreadnought Appears on Overworld
EvDreadnoughtSpawn:
    ld hl, P7_WORLD_FLAGS
    ld b, %00000001 ; Dreadnought Active
    call SetWRAM3Bit
    ld a, $80 | 25 ; NES Track 25 (Dreadnought!)
    call PlayBGM
    xor a
    ld [wP7CmdRes0], a
    ret

; 9. Dreadnought Destroyed (GATED by Sunfire!) -> World Flag Cleared, Gordon -> Leila
EvDreadnoughtDestr:
    ld hl, P7_KEY_LO
    call ReadWRAM3HL
    bit 5, a ; Sunfire required!
    jp z, GateRefused
    ld hl, P7_WORLD_FLAGS
    ld b, ~%00000001 ; Dreadnought removed from Overworld!
    call ClrWRAM3Bit
    ld hl, P7_FLAGS_HI
    ld b, %00000001 ; Dreadnought Destroyed
    call SetWRAM3Bit
    ld a, 6 ; Leila (NES ID 6)
    call SwapGuestSlot3
    ld hl, P7_STAGE
    ld a, 6
    call WriteWRAM3HL
    ld a, SCENE_DREAD
    ld [wP7SceneId], a
    xor a
    ld [wP7CmdRes0], a
    ret

; 10. Deist & Wyvern -> Crystal Rod obtained, Leila -> Ricard
EvDeistWyvern:
    ld hl, P7_KEY_LO
    ld b, %11000000 ; Wyvern + Crystal Rod
    call SetWRAM3Bit
    ld hl, P7_FLAGS_HI
    ld b, %00000010
    call SetWRAM3Bit
    ld a, 7 ; Ricard (NES ID 7)
    call SwapGuestSlot3
    ld hl, P7_STAGE
    ld a, 7
    call WriteWRAM3HL
    xor a
    ld [wP7CmdRes0], a
    ret

; 11. Mysidia Tower & Ultima Tome (GATED by Crystal Rod!) + Cid Airship Transfer
EvMysidiaUltima:
    ld hl, P7_KEY_LO
    call ReadWRAM3HL
    bit 7, a ; Crystal Rod required!
    jp z, GateRefused
    ld hl, P7_KEY_HI
    ld b, %00000001 ; Ultima Tome
    call SetWRAM3Bit
    ld hl, P7_WORLD_FLAGS
    ld b, %00000100 ; Cid's Airship unlocked!
    call SetWRAM3Bit
    ld hl, P7_FLAGS_HI
    ld b, %00000100 ; Ultima obtained
    call SetWRAM3Bit
    ld hl, P7_STAGE
    ld a, 8
    call WriteWRAM3HL
    xor a
    ld [wP7CmdRes0], a
    ret

; 12. Cyclone Appears on Overworld (Map Swap!)
EvCycloneSpawn:
    ld hl, P7_WORLD_FLAGS
    ld b, %00000010 ; Cyclone Active
    call SetWRAM3Bit
    ld a, $80 | 26 ; NES Track 26 (Emperor Theme!)
    call PlayBGM
    xor a
    ld [wP7CmdRes0], a
    ret

; 13. Cyclone Emperor Battle 1 -> Cyclone Cleared, Fynn Liberated, Ricard -> Leon!
EvCycloneEmperor1:
    ld hl, P7_BOSS_PHASE
    ld a, 1
    call WriteWRAM3HL
    ld hl, P7_WORLD_FLAGS
    ld b, ~%00000010 ; Cyclone removed!
    call ClrWRAM3Bit
    ld hl, P7_WORLD_FLAGS
    ld b, %00001000 ; Fynn Liberated!
    call SetWRAM3Bit
    ld hl, P7_FLAGS_HI
    ld b, %00111000 ; Cyclone Cleared + Leon Joined + Emperor 1 Defeated
    call SetWRAM3Bit
    ld a, 8 ; Leon (NES ID 8 - permanent 4th party member!)
    call SwapGuestSlot3
    ld hl, P7_STAGE
    ld a, 9
    call WriteWRAM3HL
    ld a, SCENE_CYCLONE
    ld [wP7SceneId], a
    xor a
    ld [wP7CmdRes0], a
    ret

; 14. Pandaemonium Emperor Final Battle (Multi-Phase AI) -> Full Ending & Credits!
EvPandaEmperorFinal:
    ld a, BGM_PANDA
    call PlayBGM
    ; Multi-phase boss transition (Phase 1 -> Phase 2 -> Defeat)
    ld hl, P7_BOSS_PHASE
    ld a, 2
    call WriteWRAM3HL
    ld hl, P7_FLAGS_HI
    ld b, %11000000 ; Emperor Final Defeated + Ending Reached
    call SetWRAM3Bit
    ld hl, P7_STAGE
    ld a, 11
    call WriteWRAM3HL
    ld a, BGM_ENDING
    call PlayBGM
    ld a, SCENE_ENDING
    ld [wP7SceneId], a
    xor a
    ld [wP7CmdRes0], a
    ret

; 15. Persistent Chest Open (arg0=chest_id 0..63, arg1=key_lo_bit) -> prevents duplicates!
EvOpenPersistentCh:
    ld a, [wP7CmdArg0]
    and 63
    ld c, a
    srl a
    srl a
    srl a ; byte index 0..7
    ld hl, P7_CHEST_BITS
    add l
    ld l, a
    ; Build bitmask = 1 << (C & 7)
    ld a, c
    and 7
    ld b, 1
    or a
    jr z, .maskOk
.shLp:
    sla b
    dec a
    jr nz, .shLp
.maskOk:
    call ReadWRAM3HL
    and b
    jr nz, .alreadyOpen
    ; Mark opened & grant key item bit if non-zero
    call SetWRAM3Bit
    ld a, [wP7CmdArg1]
    or a
    jr z, .chOk
    ld b, a
    ld hl, P7_KEY_LO
    call SetWRAM3Bit
.chOk:
    xor a
    ld [wP7CmdRes0], a
    ret
.alreadyOpen:
    ld a, 2 ; ALREADY_OPENED (no duplicate!)
    ld [wP7CmdRes0], a
    ret

GateRefused:
    ld a, 1 ; GATE_REFUSED
    ld [wP7CmdRes0], a
    ret

SECTION "P7StoryWRAM", WRAM0
wP7TmpGuest:    db
