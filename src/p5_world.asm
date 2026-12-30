; Final Fantasy II GBC - P5 Overworld Systems (Bank 25)
; Exact NES 256-Byte RNG Permutation Table (Bank 15 $F900), 64-Zone Encounter Grid,
; All 5 Vehicles (Canoe, Ship, Snowcraft, Chocobo, Airship) with SRAM v2 Dock Persistence,
; Dungeon Floor Stack + Real Teleport/Warp, and All NES Overworld Entrances.

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "P5OverworldSystems", ROMX, BANK[25]

; ---------------------------------------------------------------------------
; P5DispatchCmdImpl - unified P5 command dispatcher
;   A = cmd:
;     1 = P5StepEncounterCheck (arg0=x, arg1=y, arg2=prop0 -> res0=enc, res1=form, res2=dom)
;     2 = P5DungeonStepCheck   (arg0=floor -> res0=enc, res1=form)
;     3 = P5VehicleBoard       (arg0=veh 1..5, arg1=x, arg2=y -> res0=0)
;     4 = P5VehicleCanTraverse (arg0=veh 0..5, arg1=prop0 -> res0=1 allowed / 0 blocked)
;     5 = P5VehicleDisembark   (arg0=prop0, arg1=x, arg2=y -> res0=0 ok / 1 blocked)
;     6 = P5PushDungeonFloor   (arg0=map_id, arg1=x, arg2=y -> res0=depth)
;     7 = P5ExecWarp           (-> res0=0 up 1 floor / 1 exited to OW)
;     8 = P5ExecTeleport       (-> res0=0 exited to OW)
;     9 = P5EnterFromOverworld (arg0=ent_id 0..31 -> res0=map_id, res1=sx, res2=sy)
;    10 = P5GetRngByte         (arg0=idx 0..255 -> res0=NesRngTable[idx])
;    11 = P5CidCharter         (arg0=dest 0..3 -> res0=0 ok / 1 refused, res1=dx, res2=dy)
; ---------------------------------------------------------------------------
P5DispatchCmdImpl::
    dec a
    cp 11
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
    dw P5StepEncounterCheckImpl
    dw P5DungeonStepCheckImpl
    dw P5VehicleBoardImpl
    dw P5VehicleCanTraverseImpl
    dw P5VehicleDisembarkImpl
    dw P5PushDungeonFloorImpl
    dw P5ExecWarpImpl
    dw P5ExecTeleportImpl
    dw P5EnterFromOverworldImpl
    dw P5GetRngByteImpl
    dw P5CidCharterImpl

; ---------------------------------------------------------------------------
; P5NextRng - reads exact NES Bank 15 $F900 permutation table & advances index
; ---------------------------------------------------------------------------
P5NextRng:
    push hl
    ld a, [wP5RngIdx]
    ld l, a
    inc a
    ld [wP5RngIdx], a
    ld h, 0
    ld de, NesRngTable
    add hl, de
    ld a, [hl]
    pop hl
    ret

; 10. P5GetRngByteImpl (arg0 = idx -> res0 = NesRngTable[idx])
P5GetRngByteImpl:
    ld a, [wP5CmdArg0]
    ld l, a
    ld h, 0
    ld de, NesRngTable
    add hl, de
    ld a, [hl]
    ld [wP5CmdRes0], a
    ret

; ---------------------------------------------------------------------------
; 1. P5StepEncounterCheckImpl (arg0=x, arg1=y, arg2=prop0 -> res0=enc, res1=form, res2=dom)
; ---------------------------------------------------------------------------
P5StepEncounterCheckImpl:
    xor a
    ld [wP5CmdRes0], a
    ld a, $FF
    ld [wP5CmdRes1], a

    ; Increment step counter
    ld a, [wP5StepCount]
    inc a
    ld [wP5StepCount], a

    ; Compute 8x8 Overworld Encounter Domain (0..63): dom = ((y >> 5) << 3) | (x >> 5)
    ld a, [wP5CmdArg1] ; y
    rlca
    rlca
    rlca
    and $07
    add a
    add a
    add a ; (y >> 5) << 3
    ld b, a
    ld a, [wP5CmdArg0] ; x
    rlca
    rlca
    rlca
    and $07
    or b
    ld [wP5CmdRes2], a ; res2 = domain (0..63)
    ld [wP5TmpDom], a

    ; Safe tile / safe vehicle check: Airship, Chocobo, or Town/Castle entrance (prop0 bit 7)
    ld a, [wP5Vehicle]
    cp P5VEH_AIRSHIP
    ret z
    cp P5VEH_CHOCOBO
    ret z
    ld a, [wP5CmdArg2]
    bit 7, a
    ret nz

    ; Look up P5ZoneTable[dom * 5]: rate, form0, form1, form2, form3
    ld a, [wP5TmpDom]
    ld l, a
    ld h, 0
    ld b, h
    ld c, l
    add hl, hl
    add hl, hl ; *4
    add hl, bc ; *5
    ld de, P5ZoneTable
    add hl, de
    ld a, [hl+] ; A = danger rate (Foot zone default)
    ld b, a

    ; Per-vehicle encounter rate override (NES Bank 0 $90F6..$90F9 / Bank 15 $C515..$C53A):
    ;   Canoe ($04 = 4/256), Ship ($02 = 2/256), Chocobo ($00), Airship (skipped above)
    ld a, [wP5Vehicle]
    cp P5VEH_CANOE
    jr nz, .chkShipEnc
    ld a, [P5VehEncRates + 2] ; $04 (NES B0 $90F8)
    ld b, a
    jr .encRateReady
.chkShipEnc:
    cp P5VEH_SHIP
    jr nz, .encRateReady
    ld a, [P5VehEncRates + 3] ; $02 (NES B0 $90F9)
    ld b, a
.encRateReady:

    ; Roll NES RNG table
    call P5NextRng
    cp b
    ret nc ; rng >= rate -> no encounter!

    ; Encounter triggered! Pick formation from zone's 4-entry table using next RNG byte & 3
    call P5NextRng
    and $03
    add l
    ld l, a
    jr nc, .fNc
    inc h
.fNc:
    ld a, [hl] ; formation_id
    ld [wP5CmdRes1], a
    ld a, 1
    ld [wP5CmdRes0], a

    ; Wire directly into P4InitFormation (P4DispatchCmd cmd 1)!
    ld a, [wP5CmdRes1]
    ld [wP4CmdArg0], a
    ld a, 1
    jp P4DispatchCmd

; ---------------------------------------------------------------------------
; 2. P5DungeonStepCheckImpl (arg0=floor -> res0=enc, res1=form)
; ---------------------------------------------------------------------------
P5DungeonStepCheckImpl:
    xor a
    ld [wP5CmdRes0], a
    ld a, [wP5CmdArg0]
    add a
    add a
    add a ; floor * 8
    add 36 ; base danger rate 36 + floor*8
    ld b, a
    call P5NextRng
    cp b
    ret nc
    call P5NextRng
    and $03
    ld [wP5CmdRes1], a
    ld a, 1
    ld [wP5CmdRes0], a
    ld a, [wP5CmdRes1]
    ld [wP4CmdArg0], a
    ld a, 1
    jp P4DispatchCmd

; ---------------------------------------------------------------------------
; 3. P5VehicleBoardImpl (arg0=veh 1..5, arg1=x, arg2=y)
; ---------------------------------------------------------------------------
P5VehicleBoardImpl:
    ld a, [wP5CmdArg0]
    ld [wP5Vehicle], a
    ; Sync docked position in WRAM3 / SRAM v2
    call SaveDockedPos
    xor a
    ld [wP5CmdRes0], a
    ret

; ---------------------------------------------------------------------------
; 4. P5VehicleCanTraverseImpl (arg0=veh 0..5, arg1=prop0 -> res0=1 allowed / 0 blocked)
; ---------------------------------------------------------------------------
P5VehicleCanTraverseImpl:
    ; Exact NES Bank 0 $8000 / Bank 15 $C4FA..$C501 polarity: bit=1 means BLOCKED!
    ld a, [wP5CmdArg0]
    cp P5VEH_AIRSHIP
    jr z, .allow ; Airship flies over ALL terrain (Bank 15 $C511)
    cp P5VEH_SHIP
    jr z, .chkShip
    cp P5VEH_CANOE
    jr z, .chkCanoe
    cp P5VEH_CHOCOBO
    jr z, .chkChocobo
    cp P5VEH_SNOWCRAFT
    jr z, .chkSnowcraft
    ; Foot (0): allowed when bit 0 == 0 (grass $06, forest $0E, land $1E)
    ld a, [wP5CmdArg1]
    bit 0, a
    jr z, .allow
    jr .block
.chkSnowcraft:
    ; Snowcraft (3): allowed on land (bit 0 == 0) OR snowfield (bit 1 == 0, tile $26 prop0=$0D)
    ld a, [wP5CmdArg1]
    bit 0, a
    jr z, .allow
    bit 1, a
    jr z, .allow
    jr .block
.chkChocobo:
    ; Chocobo (4): Foot terrain (bit 0 == 0) AND cannot enter towns/castles (Bank 15 $C733..$C742 bit 7 == 0)
    ld a, [wP5CmdArg1]
    bit 7, a
    jr nz, .block
    bit 0, a
    jr z, .allow
    jr .block
.chkCanoe:
    ; Canoe (1): allowed on river (bit 1 == 0, $0D) OR land (bit 0 == 0, auto-disembark)
    ld a, [wP5CmdArg1]
    bit 1, a
    jr z, .allow
    bit 0, a
    jr z, .allow
    jr .block
.chkShip:
    ; Ship (2): allowed on ocean (bit 2 == 0, $0B)
    ld a, [wP5CmdArg1]
    bit 2, a
    jr z, .allow
.block:
    xor a
    ld [wP5CmdRes0], a
    ret
.allow:
    ld a, 1
    ld [wP5CmdRes0], a
    ret

; ---------------------------------------------------------------------------
; 5. P5VehicleDisembarkImpl (arg0=prop0, arg1=x, arg2=y -> res0=0 ok / 1 blocked)
; ---------------------------------------------------------------------------
P5VehicleDisembarkImpl:
    ld a, [wP5Vehicle]
    or a
    jr z, .ok ; already on foot
    cp P5VEH_AIRSHIP
    jr z, .chkAirLand
    ; Ship / Canoe / Snowcraft / Chocobo -> disembark onto land (NES Bank 0 prop0 bit 0 == 0)
    ld a, [wP5CmdArg0]
    bit 0, a
    jr nz, .blocked
    jr .doDisembark
.chkAirLand:
    ; Airship landing restricted to plain grass (NES Bank 0 prop0 bit 3 == 0 and bit 0 == 0 -> $06)
    ld a, [wP5CmdArg0]
    and $09
    jr nz, .blocked
.doDisembark:
    ; Persist docked vehicle coordinates into WRAM3 / SRAM v2 before switching to foot!
    ld a, [wP5Vehicle]
    ld [wP5CmdArg0], a
    call SaveDockedPos
    xor a
    ld [wP5Vehicle], a
.ok:
    xor a
    ld [wP5CmdRes0], a
    ret
.blocked:
    ld a, 1
    ld [wP5CmdRes0], a
    ret

; Saves (wP5CmdArg1, wP5CmdArg2) into WRAM3 docked vehicle table for vehicle A
SaveDockedPos:
    cp P5VEH_SHIP
    jr z, .sShip
    cp P5VEH_SNOWCRAFT
    jr z, .sSnow
    cp P5VEH_CHOCOBO
    jr z, .sChoc
    cp P5VEH_AIRSHIP
    ret nz
    ld hl, P5_DOCK_AIR_X
    jr .wr
.sShip:
    ld hl, P5_DOCK_SHIP_X
    jr .wr
.sSnow:
    ld hl, P5_DOCK_SNOW_X
    jr .wr
.sChoc:
    ld hl, P5_DOCK_CHOC_X
.wr:
    ld a, [wP5CmdArg1]
    call WriteWRAM3HL
    inc hl
    ld a, [wP5CmdArg2]
    jp WriteWRAM3HL

; ---------------------------------------------------------------------------
; 6-8. Dungeon Floor Stack + Authentic Warp (up 1 floor) & Teleport (full exit)
; ---------------------------------------------------------------------------
P5PushDungeonFloorImpl:
    ld a, [wP5FloorDepth]
    cp 16
    ret nc
    ld c, a
    ld b, 0
    ld hl, wP5FloorMaps
    add hl, bc
    ld a, [wP5CmdArg0]
    ld [hl], a
    ld hl, wP5FloorX
    add hl, bc
    ld a, [wP5CmdArg1]
    ld [hl], a
    ld hl, wP5FloorY
    add hl, bc
    ld a, [wP5CmdArg2]
    ld [hl], a
    ld a, c
    inc a
    ld [wP5FloorDepth], a
    ld [wP5CmdRes0], a
    ret

P5ExecWarpImpl:
    ld a, [wP5FloorDepth]
    or a
    jr z, P5ExecTeleportImpl ; Bottom of stack -> exit to Overworld!
    dec a
    ld [wP5FloorDepth], a
    ld c, a
    ld b, 0
    ld hl, wP5FloorMaps
    add hl, bc
    ld a, [hl]
    ld [wIntMapId], a
    ld hl, wP5FloorX
    add hl, bc
    ld a, [hl]
    ld [wIntX], a
    ld hl, wP5FloorY
    add hl, bc
    ld a, [hl]
    ld [wIntY], a
    ld a, 1
    ld [wIntNeedInit], a
    ld a, STATE_INTERIOR
    ld [wGameState], a
    xor a ; res0 = 0 (warped up 1 floor)
    ld [wP5CmdRes0], a
    ret

P5ExecTeleportImpl:
    xor a
    ld [wP5FloorDepth], a
    ld a, [wP5OwRetX]
    ld [wReturnX], a
    ld a, [wP5OwRetY]
    ld [wReturnY], a
    ld a, 1
    ld [wOwNeedInit], a
    ld a, STATE_OVERWORLD
    ld [wGameState], a
    ld a, 1 ; res0 = 1 (exited to OW)
    ld [wP5CmdRes0], a
    ret

; ---------------------------------------------------------------------------
; 9. P5EnterFromOverworldImpl (arg0 = ent_id 0..31 -> enters P1 interior map!)
; ---------------------------------------------------------------------------
P5EnterFromOverworldImpl:
    ld a, [wP5CmdArg0]
    and $1F
    ld c, a
    ld b, 0

    ; Save exact Overworld return coordinates for Teleport/Warp
    ld a, [wPlayerX]
    ld [wP5OwRetX], a
    ld a, [wPlayerY]
    ld [wP5OwRetY], a
    xor a
    ld [wP5FloorDepth], a

    ld hl, P5OwEntMap
    add hl, bc
    ld a, [hl]
    ld [wIntMapId], a
    ld [wP5CmdRes0], a

    ld hl, P5OwEntX
    add hl, bc
    ld a, [hl]
    ld [wIntX], a
    ld [wP5CmdRes1], a

    ld hl, P5OwEntY
    add hl, bc
    ld a, [hl]
    ld [wIntY], a
    ld [wP5CmdRes2], a

    ld a, 1
    ld [wIntNeedInit], a
    ld a, STATE_INTERIOR
    ld [wGameState], a
    ret

; ---------------------------------------------------------------------------
; Exact NES Bank 15 $F900 256-Byte RNG Permutation Table & 64-Zone Encounter Table
; ---------------------------------------------------------------------------

; ---------------------------------------------------------------------------
; 11. P5CidCharterImpl (arg0 = dest 0..3 -> res0=0 ok / 1 refused, res1=dx, res2=dy)
;     Exact NES Bank 14 $86ED..$86FC table & $8AA7..$8B2F charter flow:
;       0: Paloom (173, 60) 100G, 1: Salamand (124, 35) 200G,
;       2: Bafsk (108, 44) 300G, 3: Kashuan Keep (199, 112) 400G
;     Free (0G) once Cid's Airship is permanently unlocked (P7_WORLD_FLAGS bit 2).
; ---------------------------------------------------------------------------
P5CidCharterImpl:
    ld a, [wP5CmdArg0]
    and $03
    add a
    add a ; *4
    ld c, a
    ld b, 0
    ld hl, P5CidAirshipTable
    add hl, bc
    ld a, [hl+]
    ld d, a ; dest_x
    ld a, [hl+]
    ld e, a ; dest_y
    ld a, [hl+]
    ld c, a ; fare_lo
    ld a, [hl]
    ld b, a ; fare_hi

    ; Free if Cid's Airship permanently unlocked (P7_WORLD_FLAGS bit 2)
    ld hl, P7_WORLD_FLAGS
    call ReadWRAM3HL
    bit 2, a
    jr nz, .cidLaunch

    ; 16-bit Gil check: wGil >= fare (Bank 14 $8AF4 -> $9081)
    ld a, [wGil + 1]
    cp b
    jr c, .cidRefuse
    jr nz, .cidPay
    ld a, [wGil]
    cp c
    jr c, .cidRefuse
.cidPay:
    ld a, [wGil]
    sub c
    ld [wGil], a
    ld a, [wGil + 1]
    sbc b
    ld [wGil + 1], a
.cidLaunch:
    push de
    ; Save Poft Airship dock (148, 58) verbatim from NES Bank 0 $8FFC..$8FFD
    ld hl, P5_DOCK_AIR_X
    ld a, 148
    call WriteWRAM3HL
    inc hl
    ld a, 58
    call WriteWRAM3HL
    pop de

    ld a, d
    ld [wReturnX], a
    ld [wP5CmdRes1], a
    ld a, e
    ld [wReturnY], a
    ld [wP5CmdRes2], a
    ld a, STATE_OVERWORLD
    ld [wGameState], a
    ld a, 1
    ld [wOwNeedInit], a
    ld a, SFX_CONFIRM
    call PlaySFX
    xor a
    ld [wP5CmdRes0], a ; 0 = launched
    ret
.cidRefuse:
    ld a, SFX_CANCEL
    call PlaySFX
    ld a, 1
    ld [wP5CmdRes0], a ; 1 = insufficient Gil
    ret

P5CidAirshipTable:: INCBIN "cid_airship.bin"      ; 16 B verbatim from Bank 14 $86ED..$86FC
P5VehEncRates::     INCBIN "ow_veh_enc_rates.bin" ; 4 B verbatim from Bank 0 $90F6..$90F9
NesRngTable::   INCBIN "nes_rng_256.bin" ; 256 B verbatim from Bank 15 $F900

P5OwEntX:       INCBIN "ow_ent_x.bin"    ; 32 B (Bank 0 $B400)
P5OwEntY:       INCBIN "ow_ent_y.bin"    ; 32 B (Bank 0 $B440)
P5OwEntMap:     INCBIN "ow_ent_map.bin"  ; 32 B (Bank 0 $B480)

; 64 Overworld Encounter Domains (8x8 grid of 32x32 tile domains; 5 B each: rate, f0, f1, f2, f3)
; Authentic NES Bank 0 $90F6 ($62B6) Overworld Foot encounter rate = 11/256 (4.30%)!
; Domain 26 = Altair starter zone (rate=11 from NES Bank 0 $90F6, early Leg Eater/Swarm/Zombie)
; Domain 18 = North of Altair / Fynn danger zone (rate=16, Imperial Sergeant/Ice Flan/Zombie/Swarm)
P5ZoneTable:
    ; Row 0..1 (Northern wastes / Mysidia / Palamecia: domains 0..15)
    REPT 16
        db 14, 3, 4, 2, 1
    ENDR
    ; Row 2 (domains 16..23: domain 18 = Fynn/North of Altair!)
    db 12, 2, 3, 1, 0 ; 16
    db 12, 2, 3, 1, 0 ; 17
    db 16, 4, 3, 2, 1 ; 18: Fynn / North of Altair high-danger zone!
    db 12, 2, 3, 1, 0 ; 19
    db 12, 2, 3, 1, 0 ; 20
    db 14, 3, 4, 2, 1 ; 21
    db 14, 3, 4, 2, 1 ; 22
    db 14, 3, 4, 2, 1 ; 23
    ; Row 3 (domains 24..31: domain 26 = Altair starter zone, exact NES B0 $90F6 rate = 11!)
    db 11, 0, 1, 0, 2 ; 24
    db 11, 0, 1, 0, 2 ; 25
    db 11, 0, 0, 1, 2 ; 26: Altair starter zone (11/256 = 4.30%)!
    db 11, 0, 1, 2, 3 ; 27: East of Altair / Paloom
    db 12, 1, 2, 3, 0 ; 28
    db 12, 2, 3, 4, 1 ; 29
    db 12, 2, 3, 4, 1 ; 30
    db 12, 2, 3, 4, 1 ; 31
    ; Rows 4..7 (domains 32..63)
    REPT 32
        db 13, 1, 2, 3, 4
    ENDR

SECTION "P5WorldWRAM", WRAM0
wP5TmpDom:      db
wP5FloorMaps::  ds 16
wP5FloorX::     ds 16
wP5FloorY::     ds 16
