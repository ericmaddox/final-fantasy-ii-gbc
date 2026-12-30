; Final Fantasy II GBC - Overworld Engine (Bank 3)
; Renders FF2's 256x256 overworld with smooth 16x16 metatile scrolling,
; authentic NES Bank 0 collision/entrances, and Firion's 4-direction sprite.

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "OverworldEngine", ROMX, BANK[3]

; ---------------------------------------------------------------------------
; Authentic NES Bank 0 $8380-$838F Overworld BG Palettes (via 2C02->RGB555 LUT)
;   Pal 0: $0F,$1A,$10,$30 (Black, Grass Green, Mountain Gray, White)
;   Pal 1: $0F,$1A,$27,$37 (Black, Grass Green, Desert Tan, Sand)
;   Pal 2: $0F,$1A,$31,$21 (Black, Grass Green, Light Blue, Ocean Blue - fixes coastline!)
;   Pal 3: $0F,$1A,$19,$29 (Black, Grass Green, Dark Forest, Light Forest)
; ---------------------------------------------------------------------------
OwBGPalettes::
    INCBIN "ow_bg_pal.bin"

OwOBJPalettes:
    ; OBJ Pal 0: Firion (crimson bandana/tunic + skin highlight)
    RGB555  0,  0,  0 ; 0: Transparent
    RGB555  2,  2,  4 ; 1: Dark outline
    RGB555 28,  5,  5 ; 2: Firion crimson
    RGB555 31, 26, 20 ; 3: Skin / bright trim

    ; OBJ Pal 1: Overworld Vehicles (Canoe / Ship / Airship warm wood & gold sails)
    RGB555  0,  0,  0 ; 0: Transparent
    RGB555  3,  2,  4 ; 1: Hull outline
    RGB555 22, 13,  5 ; 2: Timber / brass
    RGB555 31, 30, 24 ; 3: Bright sails / airship balloon

; ---------------------------------------------------------------------------
; OverworldInit - loads overworld tiles, palettes, initial 16x16 screen, sprite
; ---------------------------------------------------------------------------
OverworldInit::
    call WaitVBlankPoll
    xor a
    ldh [rLCDC], a

    ; Initialize player outside Altair south gate (91, 118) unless returning from battle
    ld a, [wReturnX]
    or a
    jr nz, .useReturnPos
    ld a, OW_SPAWN_X
    ld [wPlayerX], a
    ld a, OW_SPAWN_Y
    ld [wPlayerY], a
    jr .posDone
.useReturnPos:
    ld [wPlayerX], a
    ld a, [wReturnY]
    ld [wPlayerY], a
    xor a
    ld [wReturnX], a
    ld [wReturnY], a
.posDone:
    ; Ensure Window is hidden on Overworld
    ld a, 144
    ld [wWinY], a
    ldh [rWY], a
    ld a, DIR_DOWN
    ld [wPlayerDir], a
    xor a
    ld [wStepTimer], a
    ld [wStepDX], a
    ld [wStepDY], a
    ld [wWalkAnimStep], a
    ld [wEnteredTown], a
    ld [wStripCount], a
    ld a, [wJoypadHeld]
    and $F0
    jr z, .noOwWaitPad
    ld a, 1
.noOwWaitPad:
    ld [wOwWaitPadRelease], a ; Require D-pad release if held across town exit (prevents auto-walk re-entry!)

    ; Clear shadow OAM
    ld hl, wOAMBuffer
    ld bc, 160
    call MemClear

    ; Load CGB Palettes
    ld hl, OwBGPalettes
    ld b, 32
    xor a
    call LoadBGPalettes

    ld hl, OwOBJPalettes
    ld b, 16
    xor a
    call LoadOBJPalettes

    ; Load 256 Overworld BG tiles into VRAM Bank 0 ($8000-$8FFF)
    xor a
    ldh [rVBK], a
    ld a, BANK(OwTiles)
    ld hl, OwTiles
    ld de, _VRAM8000
    ld bc, OwTilesEnd - OwTiles
    call CopyFromBankToVRAM

    ; Load Firion ($00..$0F) and Vehicles ($10..$1B: Canoe, Ship, Airship) into VRAM Bank 1
    ld a, 1
    ldh [rVBK], a
    ld a, BANK(FirionOwTiles)
    ld hl, FirionOwTiles
    ld de, _VRAM8000
    ld bc, FirionOwTilesEnd - FirionOwTiles
    call CopyFromBankToVRAM

    ld a, BANK(VehiclesOwTiles)
    ld hl, VehiclesOwTiles
    ld de, _VRAM8000 + ($10 * 16)
    ld bc, VehiclesOwTilesEnd - VehiclesOwTiles
    call CopyFromBankToVRAM

    xor a
    ldh [rVBK], a

    ; Compute initial SCX/SCY: ((player - 4) * 16) & 255
    ld a, [wPlayerX]
    sub 4
    swap a
    and $F0
    ld [wScrollX], a
    ldh [rSCX], a

    ld a, [wPlayerY]
    sub 4
    swap a
    and $F0
    ld [wScrollY], a
    ldh [rSCY], a

    ; Draw full 16x16 metatile neighborhood around camera
    call DrawFullOverworldScreen

    ; Place Firion sprite centered at (64, 64)
    call UpdateFirionSprite

    ; Turn LCD ON (BG8000 so all 256 BG tiles $00..$FF map 1:1)
    ld a, LCDCF_ON | LCDCF_BG8000 | LCDCF_BG9800 | LCDCF_OBJ8 | LCDCF_OBJON | LCDCF_BGON
    ldh [rLCDC], a

    ; Start Overworld Main Theme BGM
    ld a, BGM_OVERWORLD
    jp PlayBGM

; ---------------------------------------------------------------------------
; DrawFullOverworldScreen - draws 16x16 metatiles centered on camera (LCD OFF)
; ---------------------------------------------------------------------------
DrawFullOverworldScreen:
    ld a, [wPlayerY]
    sub 6
    ld b, a ; start world Y
    ld d, 16 ; 16 rows
.rowLoop:
    ld a, [wPlayerX]
    sub 6
    ld c, a ; start world X
    ld e, 16 ; 16 cols
.colLoop:
    push bc
    push de
    call DrawSingleMetatileDirect
    pop de
    pop bc
    inc c
    dec e
    jr nz, .colLoop
    inc b
    dec d
    jr nz, .rowLoop
    xor a
    ldh [rVBK], a
    ret

; ---------------------------------------------------------------------------
; DrawSingleMetatileDirect - LCD-off direct write of world (B=Y, C=X)
; ---------------------------------------------------------------------------
DrawSingleMetatileDirect:
    call ReadOverworldMap ; A = metatile ID (0..127)
    ld l, a
    ld h, 0
    push hl ; save metatile ID

    ; Compute VRAM addr in DE = $9800 + ((B & 15) * 64) + ((C & 15) * 2)
    call CalcMetatileVRAMAddr ; DE = VRAM addr

    pop hl ; L = metatile ID
    ld a, l
    ld [wTmpMeta], a

    ; Write VRAM Bank 0 tiles (TL, TR, BL, BR)
    xor a
    ldh [rVBK], a

    ld bc, OwMetaTL
    ld h, 0
    ld a, [wTmpMeta]
    ld l, a
    add hl, bc
    ld a, [hl]
    ld [de], a ; TL

    inc e
    ld bc, OwMetaTR
    ld h, 0
    ld a, [wTmpMeta]
    ld l, a
    add hl, bc
    ld a, [hl]
    ld [de], a ; TR

    ld a, e
    add 31
    ld e, a
    jr nc, .nc1
    inc d
.nc1:
    ld bc, OwMetaBL
    ld h, 0
    ld a, [wTmpMeta]
    ld l, a
    add hl, bc
    ld a, [hl]
    ld [de], a ; BL

    inc e
    ld bc, OwMetaBR
    ld h, 0
    ld a, [wTmpMeta]
    ld l, a
    add hl, bc
    ld a, [hl]
    ld [de], a ; BR

    ; Write VRAM Bank 1 CGB palette attr
    ld bc, OwMetaAttr
    ld h, 0
    ld a, [wTmpMeta]
    ld l, a
    add hl, bc
    ld c, [hl]

    ld a, 1
    ldh [rVBK], a
    ld a, c
    ld [de], a ; BR
    dec e
    ld [de], a ; BL
    ld a, e
    sub 32
    ld e, a
    jr nc, .nb1
    dec d
.nb1:
    ld a, c
    ld [de], a ; TL
    inc e
    ld [de], a ; TR
    ret

; ---------------------------------------------------------------------------
; CalcMetatileVRAMAddr - Input: B = world Y, C = world X -> Output: DE = $9800..
; Preserves: BC
; ---------------------------------------------------------------------------
CalcMetatileVRAMAddr:
    ; high/low of ((B & 15) * 64)
    ld a, b
    and $0F
    ; A * 64 = (A << 6)
    ; Low byte = (A & 3) << 6, High byte = $98 + (A >> 2)
    ld d, a
    srl d
    srl d
    ld a, d
    add $98
    ld d, a

    ld a, b
    and $03
    rrca
    rrca ; << 6
    ld e, a

    ld a, c
    and $0F
    add a ; * 2
    or e
    ld e, a
    ret

; ---------------------------------------------------------------------------
; OverworldUpdate - called once per frame in STATE_OVERWORLD
; ---------------------------------------------------------------------------
OverworldUpdate::
    ld a, [wStepTimer]
    or a
    jp nz, .continueStep

    ; Idle: A button vehicle handling
    ;   Release mode (wDebugMode == 0): authentic NES rules!
    ;     - NEVER morph into Canoe or Ship on land (Canoe auto-boards on river tiles!)
    ;     - If Airship unlocked (P7_WORLD_FLAGS bit 2): A boards/lands Airship ONLY on plain grass (prop0 & $0F == $06)!
    ;   Debug mode (wDebugMode != 0): cycles Foot->Canoe->Ship->Airship for legacy M8a/P8 tests.
    ld a, [wJoypadPressed]
    and PADF_A
    jr z, .checkB
    ld a, [wDebugMode]
    or a
    jr nz, .dbgCycleVeh
    ; Release mode: A dismounts Chocobo (NES Bank 15 $C1F6..$C224)
    ld a, [wP5Vehicle]
    cp P5VEH_CHOCOBO
    jr nz, .chkAirRelease
    xor a
    ld [wP5Vehicle], a
    ld a, SFX_CONFIRM
    call PlaySFX
    ret
.chkAirRelease:
    ; Only Airship takeoff/landing on plain grass when Cid's Airship is unlocked
    ld hl, P7_WORLD_FLAGS
    call ReadWRAM3HL
    bit 2, a
    jr z, .checkB ; Airship not unlocked -> A does nothing on overworld!
    ; Check current tile is plain grass (prop0 & $0F == $06) before taking off or landing
    ld a, [wPlayerY]
    ld b, a
    ld a, [wPlayerX]
    ld c, a
    call ReadOverworldMap
    ld hl, OwMetaProp0
    add l
    ld l, a
    jr nc, .ncAirP
    inc h
.ncAirP:
    ld a, [hl]
    and $0F
    cp $06
    jr nz, .checkB ; Cannot land/take off on water, mountains, or forests!
    ld a, [wVehicleMode]
    cp VEH_AIRSHIP
    ld b, VEH_FOOT
    jr z, .vehAllowed
    ld b, VEH_AIRSHIP
    jr .vehAllowed
.dbgCycleVeh:
    ld a, [wVehicleMode]
    inc a
    and 3
    ld b, a
.vehAllowed:
    ld a, [wVehicleMode]
    cp b
    ret z
    ld a, b
    ld [wVehicleMode], a
    ld a, SFX_CONFIRM
    call PlaySFX
    call UpdateFirionSprite
    ret

.checkB:
    ; P5: B + SELECT simultaneously opens the authentic FF2 World Map!
    ld a, [wJoypadHeld]
    and PADF_B | PADF_SELECT
    cp PADF_B | PADF_SELECT
    jr nz, .onlyB
    ld a, [wPlayerX]
    ld [wReturnX], a
    ld a, [wPlayerY]
    ld [wReturnY], a
    ld a, 1
    ld [wWorldMapNeedInit], a
    ld a, STATE_WORLDMAP
    ld [wGameState], a
    ret
.onlyB:
    ; Release mode (wDebugMode == 0): START opens Party Menu (no instant quick-save on overworld);
    ; Debug mode (wDebugMode != 0): B opens Party Menu & START quick-saves for legacy M5/M6 tests.
    ld a, [wDebugMode]
    or a
    jr nz, .debugMenuCheck
    ld a, [wJoypadPressed]
    and PADF_START
    jr z, .checkSelect
    jr .openOwMenu
.debugMenuCheck:
    ld a, [wJoypadPressed]
    and PADF_B
    jr z, .checkStart
.openOwMenu:
    ld a, [wPlayerX]
    ld [wReturnX], a
    ld a, [wPlayerY]
    ld [wReturnY], a
    ld a, STATE_OVERWORLD
    ld [wMenuReturnState], a
    ld a, STATE_MENU
    ld [wGameState], a
    ld a, 1
    ld [wMenuNeedInit], a
    ret

.checkStart:
    ; Legacy M5 debug quick-save only (disabled in release mode!)
    ld a, [wJoypadPressed]
    and PADF_START
    jr z, .checkSelect
    call SaveGameToSRAM
    ret

.checkSelect:
    ; SELECT encounter shortcut is DISABLED in release builds (wDebugMode == 0)!
    ld a, [wDebugMode]
    or a
    jr z, .checkPad
    ld a, [wJoypadPressed]
    and PADF_SELECT
    jr z, .checkPad
    xor a ; ENEMY_LEGEATER (deterministic for M4-M7 tests)
    ld [wEnemyType], a
    ld a, STATE_OVERWORLD
    ld [wBattleReturnState], a
    ld a, [wPlayerX]
    ld [wReturnX], a
    ld a, [wPlayerY]
    ld [wReturnY], a
    ld a, STATE_BATTLE
    ld [wGameState], a
    ld a, 1
    ld [wBattleNeedInit], a
    ret

.checkPad:
    ; Wait until D-pad is released after a town exit/transition (fixes D-09 auto-walk!)
    ld a, [wOwWaitPadRelease]
    or a
    jr z, .padReady
    ld a, [wJoypadHeld]
    and $F0
    jr nz, .padWaitSprite
    xor a
    ld [wOwWaitPadRelease], a
.padReady:
    ; Idle: check D-pad held for movement
    ld a, [wJoypadHeld]
    bit 7, a ; Down
    jr nz, .tryDown
    bit 6, a ; Up
    jr nz, .tryUp
    bit 5, a ; Left
    jr nz, .tryLeft
    bit 4, a ; Right
    jr nz, .tryRight

.padWaitSprite:
    call UpdateFirionSprite
    ret

.tryDown:
    ld a, DIR_DOWN
    ld d, 0
    ld e, 1
    jr .attemptStep

.tryUp:
    ld a, DIR_UP
    ld d, 0
    ld e, -1
    jr .attemptStep

.tryLeft:
    ld a, DIR_LEFT
    ld d, -1
    ld e, 0
    jr .attemptStep

.tryRight:
    ld a, DIR_RIGHT
    ld d, 1
    ld e, 0

.attemptStep:
    ld [wPlayerDir], a

    ; Target world coords: B = wPlayerY + E, C = wPlayerX + D
    ld a, [wPlayerY]
    add e
    ld b, a
    ld a, [wPlayerX]
    add d
    ld c, a

    push de
    call ReadOverworldMap ; A = target metatile ID
    ld c, a ; save target metatile ID ($26 = snowfield)
    ld hl, OwMetaProp0
    add l
    ld l, a
    jr nc, .noCarryProp
    inc h
.noCarryProp:
    ld a, [hl]
    pop de

    ; Vehicle-aware FF2 collision using authentic NES Bank 0 OwMetaProp0 bits:
    ;   VEH_FOOT(0)    -> bit 0 ($01); auto-boards Canoe on river tiles (bit0=1, bit1=0) if Canoe owned!
    ;   VEH_CANOE(1)   -> bit 1 ($02); auto-disembarks to Foot on land tiles (bit0=0)!
    ;   VEH_SHIP(2)    -> bit 2 ($04) (sails ocean!)
    ;   VEH_AIRSHIP(3) -> flies over all terrain!
    ld b, a ; save OwMetaProp0
    ld a, [wVehicleMode]
    cp VEH_AIRSHIP
    jr z, .walkable
    cp VEH_SHIP
    jr z, .chkShip
    cp VEH_CANOE
    jr z, .chkCanoe
    ; Chocobo cannot enter towns/castles/caves (NES Bank 15 $C733..$C742)
    ld a, [wP5Vehicle]
    cp P5VEH_CHOCOBO
    jr nz, .chkFootCol
    bit 7, b
    jp nz, .blocked
.chkFootCol:
    ; Foot: bit 0 == 0 walkable on foot
    bit 0, b
    jr z, .walkable
    ; Blocked on foot: check bit 1 == 0 (prop0=$0D: snowfield $26 vs blue river tiles)
    bit 1, b
    jp nz, .blocked
    ld a, c
    cp $26
    jr z, .tryBoardSnowcraft
.tryBoardCanoe:
    ld a, [wKeyItemsHi]
    and KEYITEM_CANOE_HI
    jr nz, .autoBoardCanoe
    ld hl, P7_FLAGS_LO
    call ReadWRAM3HL
    bit 3, a
    jp z, .blocked
.autoBoardCanoe:
    ld a, VEH_CANOE
    ld [wVehicleMode], a
    ld a, P5VEH_CANOE
    ld [wP5Vehicle], a
    jr .walkable
.tryBoardSnowcraft:
    ld a, [wKeyItemsLo]
    and KEYITEM_SNOWCRAFT
    jr nz, .autoBoardSnowcraft
    ld hl, P7_KEY_LO
    call ReadWRAM3HL
    bit 2, a ; KEYITEM_SNOWCRAFT
    jp z, .blocked
.autoBoardSnowcraft:
    ld a, VEH_CANOE
    ld [wVehicleMode], a
    ld a, P5VEH_SNOWCRAFT
    ld [wP5Vehicle], a
    jr .walkable
.chkCanoe:
    ; On Canoe/Snowcraft: if stepping onto open land (bit 0 == 0), auto-disembark to Foot!
    bit 0, b
    jr nz, .chkCanoeOrSnow
    ld a, VEH_FOOT
    ld [wVehicleMode], a
    ld [wP5Vehicle], a
    jr .walkable
.chkCanoeOrSnow:
    bit 1, b
    jp nz, .blocked
    ld a, c
    cp $26
    jr z, .tryBoardSnowcraft
    jr .tryBoardCanoe
.chkShip:
    bit 2, b
    jp nz, .blocked
.walkable:

    ; Walkable! Start 8-frame step (2 px/frame = 16 px)
    ld a, d
    ld [wStepDX], a
    ld a, e
    ld [wStepDY], a
    ld a, 8
    ld [wStepTimer], a

    ; Toggle 2-frame walk animation
    ld a, [wWalkAnimStep]
    xor 1
    ld [wWalkAnimStep], a

    ; Queue leading edge metatile strip for VBlank
    call QueueEdgeStrip
    ; Fall through to advance first 2 pixels on this frame!

.continueStep:
    ; Advance scroll by 2*DX, 2*DY
    ld a, [wStepDX]
    add a
    ld hl, wScrollX
    add [hl]
    ld [hl], a

    ld a, [wStepDY]
    add a
    ld hl, wScrollY
    add [hl]
    ld [hl], a

    ld hl, wStepTimer
    dec [hl]
    jp nz, .doneFrame

    ; Step finished! Commit new world coordinates
    ld a, [wStepDX]
    ld hl, wPlayerX
    add [hl]
    ld [hl], a
    ld c, a

    ld a, [wStepDY]
    ld hl, wPlayerY
    add [hl]
    ld [hl], a
    ld b, a

    ; Check if we stepped onto a Town/Dungeon Entrance (Prop0 bit 7)
    call ReadOverworldMap ; A = metatile ID
    ld l, a
    ld h, 0
    ld de, OwMetaProp0
    add hl, de
    bit 7, [hl]
    jp z, .notEntrance
    ; Entrance! Load destination Map ID from OwMetaProp1
    ld hl, OwMetaProp1
    add l
    ld l, a
    jr nc, .ncEnt
    inc h
.ncEnt:
    ld a, [hl]
    ld [wEnteredTown], a
    ; Only enter towns when on foot (not flying overhead in Airship!)
    ld b, a
    ld a, [wVehicleMode]
    or a
    jp nz, .doneFrame
    ld a, b
    cp 1
    jp c, .doneFrame

    ; Release mode (wDebugMode == 0): enter authentic 1:1 P1 NES Interior via P5!
    ld a, [wDebugMode]
    or a
    jr nz, .legacyEntrance
    xor a
    ld [wIntRetMap], a
    ld [wIntForceDir], a
    ld a, b
    ld [wP5CmdArg0], a
    ld a, 9 ; P5EnterFromOverworld
    call P5DispatchCmd
    ; For Altair (prop1=1), return to open south grass (91, 118) with all 4 directions open
    ld a, [wEnteredTown]
    cp 1
    jr nz, .chkPoftRet
    ld a, 91
    ld [wP5OwRetX], a
    ld a, 118
    ld [wP5OwRetY], a
    jp .doneFrame
.chkPoftRet:
    ; For Poft (prop1=4), return to open south grass (148, 62) clear of wall tile (147, 61)
    cp 4
    jp nz, .doneFrame
    ld a, 148
    ld [wP5OwRetX], a
    ld a, 62
    ld [wP5OwRetY], a
    jp .doneFrame

.legacyEntrance:
    ld a, b
    ; Support Towns 1..4 (1=Altair, 2=Gatrea, 3=Paloom, 4=Poft) and Dungeons >= 5!
    cp 5
    jr nc, .goDungeon
    ld [wCurrentTownId], a
    ; Save return coordinates outside town (Altair keeps 91,118; others return 1 tile south)
    cp 1
    jr z, .altairRet
    ld a, [wPlayerX]
    ld [wReturnX], a
    ld a, [wPlayerY]
    inc a
    ld [wReturnY], a
    jr .goTown
.altairRet:
    xor a
    ld [wReturnX], a
    ld [wReturnY], a
.goTown:
    ld a, STATE_TOWN
    ld [wGameState], a
    ld a, 1
    ld [wTownNeedInit], a
    jp .doneFrame

.goDungeon:
    ; Any cave/dungeon entrance (prop1 >= 5) enters multi-floor Dungeon!
    ld [wCurrentTownId], a
    ld a, [wPlayerX]
    ld [wReturnX], a
    ld a, [wPlayerY]
    inc a
    ld [wReturnY], a
    xor a
    ld [wDungeonFloor], a
    ld [wDungeonX], a
    ld [wDungeonY], a
    ld a, STATE_DUNGEON
    ld [wGameState], a
    ld a, 1
    ld [wDungeonNeedInit], a
    jp .doneFrame

.notEntrance:
    xor a
    ld [wEnteredTown], a
    ; Vehicles suppress random encounters (Airship/Chocobo/Ship/Canoe)
    ld a, [wVehicleMode]
    or a
    jp nz, .doneFrame
    ; Authentic NES P5 256-byte RNG + 64-zone encounter check!
    ld a, [wPlayerX]
    ld [wP5CmdArg0], a
    ld a, [wPlayerY]
    ld [wP5CmdArg1], a
    ld a, [hl] ; prop0 of current metatile
    ld [wP5CmdArg2], a
    ld a, 1 ; P5StepEncounterCheck
    call P5DispatchCmd
    ld a, [wP5CmdRes0]
    or a
    jp z, .doneFrame
    ; Map P5 formation ID (0..4) into battle enemy type (0..2 for normal encounters)
    ld a, [wP5CmdRes1]
.mod3:
    cp 3
    jr c, .setEType
    sub 3
    jr .mod3
.setEType:
    ld [wEnemyType], a
    ld a, STATE_OVERWORLD
    ld [wBattleReturnState], a
    ld a, [wPlayerX]
    ld [wReturnX], a
    ld a, [wPlayerY]
    ld [wReturnY], a
    ld a, STATE_BATTLE
    ld [wGameState], a
    ld a, 1
    ld [wBattleNeedInit], a
    jr .doneFrame

.blocked:
    ; Still update facing sprite when bumping into wall
.doneFrame:
    call UpdateFirionSprite
    ret

; ---------------------------------------------------------------------------
; QueueEdgeStrip - queues leading-edge metatiles into wStripQueue for VBlank
; ---------------------------------------------------------------------------
QueueEdgeStrip:
    ld hl, wStripQueue
    ld a, [wStepDY]
    cp 1
    jr z, .stripDown
    cp -1
    jr z, .stripUp
    ld a, [wStepDX]
    cp 1
    jr z, .stripRight
    ; else stripLeft

.stripLeft:
    ; Column wx = playerX - 5, wy = playerY - 5 .. playerY + 5 (11 metatiles)
    ld a, [wPlayerX]
    sub 5
    ld c, a
    ld a, [wPlayerY]
    sub 5
    ld b, a
    ld d, 11
    jr .fillVert

.stripRight:
    ; Column wx = playerX + 6, wy = playerY - 5 .. playerY + 5 (11 metatiles)
    ld a, [wPlayerX]
    add 6
    ld c, a
    ld a, [wPlayerY]
    sub 5
    ld b, a
    ld d, 11
.fillVert:
    ld a, d
    ld [wStripCount], a
.vLoop:
    push bc
    push de
    call AppendMetatileToQueue
    pop de
    pop bc
    inc b
    dec d
    jr nz, .vLoop
    ret

.stripUp:
    ; Row wy = playerY - 5, wx = playerX - 5 .. playerX + 6 (12 metatiles)
    ld a, [wPlayerY]
    sub 5
    ld b, a
    ld a, [wPlayerX]
    sub 5
    ld c, a
    ld d, 12
    jr .fillHoriz

.stripDown:
    ; Row wy = playerY + 5, wx = playerX - 5 .. playerX + 6 (12 metatiles)
    ld a, [wPlayerY]
    add 5
    ld b, a
    ld a, [wPlayerX]
    sub 5
    ld c, a
    ld d, 12
.fillHoriz:
    ld a, d
    ld [wStripCount], a
.hLoop:
    push bc
    push de
    call AppendMetatileToQueue
    pop de
    pop bc
    inc c
    dec d
    jr nz, .hLoop
    ret

; ---------------------------------------------------------------------------
; AppendMetatileToQueue - writes 7-byte entry at [HL++] for world (B=Y, C=X)
; ---------------------------------------------------------------------------
AppendMetatileToQueue:
    push hl
    call ReadOverworldMap ; A = metatile ID
    ld [wTmpMeta], a
    call CalcMetatileVRAMAddr ; DE = VRAM addr
    pop hl

    ; Store VRAM addr (LE)
    ld a, e
    ld [hl+], a
    ld a, d
    ld [hl+], a

    ; Look up TL, TR, BL, BR, Attr
    ld a, [wTmpMeta]
    ld c, a
    ld b, 0

    push hl
    ld hl, OwMetaTL
    add hl, bc
    ld a, [hl]
    pop hl
    ld [hl+], a

    push hl
    ld hl, OwMetaTR
    add hl, bc
    ld a, [hl]
    pop hl
    ld [hl+], a

    push hl
    ld hl, OwMetaBL
    add hl, bc
    ld a, [hl]
    pop hl
    ld [hl+], a

    push hl
    ld hl, OwMetaBR
    add hl, bc
    ld a, [hl]
    pop hl
    ld [hl+], a

    push hl
    ld hl, OwMetaAttr
    add hl, bc
    ld a, [hl]
    pop hl
    ld [hl+], a
    ret

; ---------------------------------------------------------------------------
; UpdateFirionSprite - writes 4 OAM sprites (16x16) centered at (64, 64)
; Firion tiles in VRAM Bank 1:
;   $00-$03: Down  (TL, TR, BL, BR) -> flip X on odd step
;   $04-$07: Up    (TL, TR, BL, BR) -> flip X on odd step
;   $08-$0B: Left1 (TL, TR, BL, BR)
;   $0C-$0F: Left2 (TL, TR, BL, BR)
;   Right = X-flipped Left1 / Left2
; ---------------------------------------------------------------------------
UpdateFirionSprite:
    ; If riding a vehicle (Canoe/Ship/Airship), render vehicle sprite ($10/$14/$18) in OBJ Pal 1!
    ld a, [wVehicleMode]
    or a
    jr z, .onFoot
    dec a ; 0=Canoe, 1=Ship, 2=Airship
    add a
    add a ; *4
    add $10
    ld d, a
    ld e, OAMF_BANK1 | 1 ; OBJ Palette 1 (vehicles)
    ld a, [wPlayerDir]
    cp DIR_RIGHT
    jp nz, .writeOAM
    ld e, OAMF_BANK1 | OAMF_XFLIP | 1
    jp .writeOAM

.onFoot:
    ; Unified 4-direction walk cycle (existing NES Firion sprite $00-$0F):
    ;   Idle (wStepTimer == 0): clean neutral facing pose
    ;   Left/Right walking: wStepTimer in 2..6 -> stride ($0C..$0F), else idle ($08..$0B)
    ;   Down/Up walking: wStepTimer >= 4 -> wWalkAnimStep; wStepTimer < 4 -> wWalkAnimStep ^ 1
    ld a, [wPlayerDir]
    cp DIR_DOWN
    jr z, .dirDown
    cp DIR_UP
    jr z, .dirUp
    cp DIR_LEFT
    jr z, .dirLeft

    ; DIR_RIGHT: Left1/Left2 with XFLIP
    ld a, [wStepTimer]
    cp 2
    jr c, .rIdle
    cp 7
    jr nc, .rIdle
    ld d, $0C
    jr .rDone
.rIdle:
    ld d, $08
.rDone:
    ld e, OAMF_BANK1 | OAMF_XFLIP
    jr .writeOAM

.dirLeft:
    ld a, [wStepTimer]
    cp 2
    jr c, .lIdle
    cp 7
    jr nc, .lIdle
    ld d, $0C
    jr .lDone
.lIdle:
    ld d, $08
.lDone:
    ld e, OAMF_BANK1
    jr .writeOAM

.dirDown:
    ld d, $00
    jr .vertAnim

.dirUp:
    ld d, $04
.vertAnim:
    ld a, [wStepTimer]
    or a
    jr z, .vertNormal
    ld b, a
    ld a, [wWalkAnimStep]
    ld c, a
    ld a, b
    cp 4
    jr nc, .vertUseC
    ld a, c
    xor 1
    ld c, a
.vertUseC:
    ld a, c
    or a
    jr nz, .vertFlip
.vertNormal:
    ld e, OAMF_BANK1
    jr .writeOAM
.vertFlip:
    ld e, OAMF_BANK1 | OAMF_XFLIP

.writeOAM:
    ; Screen pos: X=64 (+8=72), Y=64 (+16=80)
    ; If XFLIP is set, swap left/right tiles so 16x16 flips cleanly!
    bit 5, e ; OAMF_XFLIP
    jr nz, .writeFlipped

    ld hl, wOAMBuffer
    ; TL
    ld a, 80
    ld [hl+], a
    ld a, 72
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ; TR
    ld a, 80
    ld [hl+], a
    ld a, 80
    ld [hl+], a
    ld a, d
    inc a
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ; BL
    ld a, 88
    ld [hl+], a
    ld a, 72
    ld [hl+], a
    ld a, d
    add 2
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ; BR
    ld a, 88
    ld [hl+], a
    ld a, 80
    ld [hl+], a
    ld a, d
    add 3
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ret

.writeFlipped:
    ld hl, wOAMBuffer
    ; TL gets TR tile
    ld a, 80
    ld [hl+], a
    ld a, 72
    ld [hl+], a
    ld a, d
    inc a
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ; TR gets TL tile
    ld a, 80
    ld [hl+], a
    ld a, 80
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ; BL gets BR tile
    ld a, 88
    ld [hl+], a
    ld a, 72
    ld [hl+], a
    ld a, d
    add 3
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ; BR gets BL tile
    ld a, 88
    ld [hl+], a
    ld a, 80
    ld [hl+], a
    ld a, d
    add 2
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ret

; ---------------------------------------------------------------------------
; Extracted Overworld Metatile & Collision Tables (Bank 3)
; ---------------------------------------------------------------------------
OwMetaTL:    INCBIN "ow_meta_tl.bin"
OwMetaTR:    INCBIN "ow_meta_tr.bin"
OwMetaBL:    INCBIN "ow_meta_bl.bin"
OwMetaBR:    INCBIN "ow_meta_br.bin"
OwMetaAttr:  INCBIN "ow_meta_attr.bin"
OwMetaProp0: INCBIN "ow_meta_prop0.bin"
OwMetaProp1: INCBIN "ow_meta_prop1.bin"

SECTION "OverworldScratchWRAM", WRAM0
wTmpMeta: db
