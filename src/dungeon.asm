; Final Fantasy II GBC - Multi-Floor Dungeon, Chests & Boss Engine (Bank 12)
; Floor 0 (B1F): Cavern with 2 persistent Treasure Chests + Stairs Down at (7, 3)
; Floor 1 (B2F): Boss Chamber with Imperial Sergeant Boss at (7, 6) + Mythril Chest at (7, 3)

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "DungeonEngine", ROMX, BANK[12]

; ---------------------------------------------------------------------------
; CGB Dungeon Palettes (dark cavern stone, glowing chests, crimson boss)
; ---------------------------------------------------------------------------
DungeonBGPalettes:
    ; Pal 0: Classic FF2 Blue Message Window + White Text
    RGB555  0,  0,  0
    RGB555 16, 20, 26
    RGB555  0,  4, 20
    RGB555 31, 31, 31

    ; Pal 1: Cavern Stone Walls & Floor
    RGB555  2,  2,  4 ; 0: Deep cavern shadow
    RGB555  8,  7, 10 ; 1: Dark slate
    RGB555 14, 12, 16 ; 2: Cavern floor stone
    RGB555 22, 20, 24 ; 3: Torchlight edge

    ; Pal 2: Golden Treasure Chests & Stairs
    RGB555  4,  2,  2 ; 0: Shadow
    RGB555 20, 12,  3 ; 1: Bronze wood
    RGB555 28, 22,  6 ; 2: Gold trim
    RGB555 31, 30, 20 ; 3: Bright gleam

    ; Pal 3: Cavern Water / Crystals
    RGB555  1,  2,  6
    RGB555  3,  8, 18
    RGB555  8, 16, 28
    RGB555 22, 28, 31

DungeonOBJPalettes:
    ; OBJ Pal 0: Firion (crimson)
    RGB555  0,  0,  0
    RGB555  2,  2,  4
    RGB555 28,  5,  5
    RGB555 31, 26, 20

    ; OBJ Pal 1: Imperial Sergeant Boss (royal crimson + gold armor)
    RGB555  0,  0,  0
    RGB555  3,  1,  2
    RGB555 26,  4,  4
    RGB555 31, 26,  8

; ---------------------------------------------------------------------------
; DungeonInit - loads cavern tiles, sprites, message window, draws active floor
; ---------------------------------------------------------------------------
DungeonInit::
    call WaitVBlankPoll
    xor a
    ldh [rLCDC], a

    ; If wDungeonX == 0 (fresh entry), spawn at (7, 14) facing Up
    ld a, [wDungeonX]
    or a
    jr nz, .keepPos
    ld a, 7
    ld [wDungeonX], a
    ld a, 14
    ld [wDungeonY], a
.keepPos:
    ld a, DIR_UP
    ld [wPlayerDir], a
    xor a
    ld [wStepTimer], a
    ld [wStepDX], a
    ld [wStepDY], a
    ld [wWalkAnimStep], a
    ld [wDlgMode], a
    ld [wStripCount], a

    ld a, 7
    ldh [rWX], a
    ld a, 144
    ld [wWinY], a
    ldh [rWY], a

    ld hl, wOAMBuffer
    ld bc, 160
    call MemClear

    ld hl, DungeonBGPalettes
    ld b, 32
    xor a
    call LoadBGPalettes

    ld hl, DungeonOBJPalettes
    ld b, 16
    xor a
    call LoadOBJPalettes

    ; VRAM Bank 0: Menu Font ($8000) + Town/Dungeon Tiles ($8800 = $80..$FF)
    xor a
    ldh [rVBK], a
    ld a, BANK(MenuFontTiles)
    ld hl, MenuFontTiles
    ld de, _VRAM8000
    ld bc, MenuFontTilesEnd - MenuFontTiles
    call CopyFromBankToVRAM

    ld a, BANK(TownTiles)
    ld hl, TownTiles
    ld de, _VRAM8800
    ld bc, TownTilesEnd - TownTiles
    call CopyFromBankToVRAM

    ; VRAM Bank 1: Firion ($00..$0F) + NPC/Boss Guard sprite ($10..$17)
    ld a, 1
    ldh [rVBK], a
    ld a, BANK(FirionOwTiles)
    ld hl, FirionOwTiles
    ld de, _VRAM8000
    ld bc, FirionOwTilesEnd - FirionOwTiles
    call CopyFromBankToVRAM

    ld a, BANK(NpcSpriteTiles)
    ld hl, NpcSpriteTiles
    ld de, _VRAM8000 + ($10 * 16)
    ld bc, NpcSpriteTilesEnd - NpcSpriteTiles
    call CopyFromBankToVRAM

    xor a
    ldh [rVBK], a

    call DrawDungeonFloorMap
    call InitDungeonMsgWindow
    call UpdateDungeonCamera
    ld a, [wScrollX]
    ldh [rSCX], a
    ld a, [wScrollY]
    ldh [rSCY], a
    call UpdateDungeonSprites

    ld a, LCDCF_ON | LCDCF_WIN9C00 | LCDCF_WINON | LCDCF_BG8000 | LCDCF_BG9800 | LCDCF_OBJ8 | LCDCF_OBJON | LCDCF_BGON
    ldh [rLCDC], a

    ld a, BGM_DUNGEON
    jp PlayBGM

; ---------------------------------------------------------------------------
; DungeonUpdate - movement, chests, stairs B1F<->B2F, Boss interaction
; ---------------------------------------------------------------------------
DungeonUpdate::
    ; If a chest/boss message window is open, A or B dismisses it
    ld a, [wDlgMode]
    or a
    jr z, .notMsg
    ld a, [wJoypadPressed]
    and PADF_A | PADF_B
    ret z
    xor a
    ld [wDlgMode], a
    ld a, 144
    ld [wWinY], a
    ret

.notMsg:
    ld a, [wStepTimer]
    or a
    jp nz, .continueStep

    ; Press A to open chest or challenge Sergeant Boss
    ld a, [wJoypadPressed]
    and PADF_A
    jr z, .checkPad
    call TryDungeonInteract
    ld a, [wGameState]
    cp STATE_DUNGEON
    ret nz
    ld a, [wDlgMode]
    or a
    ret nz

.checkPad:
    ld a, [wJoypadHeld]
    bit 7, a
    jr nz, .dDown
    bit 6, a
    jr nz, .dUp
    bit 5, a
    jr nz, .dLeft
    bit 4, a
    jr nz, .dRight
    call UpdateDungeonSprites
    ret

.dDown:
    ld a, DIR_DOWN
    ld d, 0
    ld e, 1
    jr .tryStep
.dUp:
    ld a, DIR_UP
    ld d, 0
    ld e, -1
    jr .tryStep
.dLeft:
    ld a, DIR_LEFT
    ld d, -1
    ld e, 0
    jr .tryStep
.dRight:
    ld a, DIR_RIGHT
    ld d, 1
    ld e, 0

.tryStep:
    ld [wPlayerDir], a
    ld a, [wDungeonX]
    add d
    ld c, a
    ld a, [wDungeonY]
    add e
    ld b, a
    cp 16
    jp nc, .blocked
    ld a, c
    cp 16
    jp nc, .blocked

    ; Check Boss sprite collision on B2F (7, 6) if Boss not yet defeated
    ld a, [wDungeonFloor]
    or a
    jr z, .chkTile
    ld a, [wStoryFlags]
    and STORYF_BOSS_DEFEATED
    jr nz, .chkTile
    ld a, c
    cp 7
    jr nz, .chkTile
    ld a, b
    cp 6
    jp z, .blocked

.chkTile:
    push de
    call GetDungeonTile ; A = metatile ID
    ld hl, DungeonMetaSolid
    add l
    ld l, a
    jr nc, .ncS
    inc h
.ncS:
    ld a, [hl]
    pop de
    or a
    jp nz, .blocked

    ; Start 8-frame step
    ld a, d
    ld [wStepDX], a
    ld a, e
    ld [wStepDY], a
    ld a, 8
    ld [wStepTimer], a
    ld a, [wWalkAnimStep]
    xor 1
    ld [wWalkAnimStep], a

.continueStep:
    ld hl, wStepTimer
    dec [hl]
    jp nz, .updateView

    ld a, [wStepDX]
    ld hl, wDungeonX
    add [hl]
    ld [hl], a
    ld a, [wStepDY]
    ld hl, wDungeonY
    add [hl]
    ld [hl], a
    xor a
    ld [wStepDX], a
    ld [wStepDY], a

    ; Check Floor Transitions!
    ld a, [wDungeonFloor]
    or a
    jr nz, .onB2F

    ; B1F: y == 15 exits to Overworld; (7, 3) descends Stairs to B2F!
    ld a, [wDungeonY]
    cp 15
    jr z, .exitToOverworld
    cp 3
    jr nz, .updateView
    ld a, [wDungeonX]
    cp 7
    jr nz, .updateView
    ; Descend to B2F!
    ld a, 1
    ld [wDungeonFloor], a
    ld a, 7
    ld [wDungeonX], a
    ld a, 13
    ld [wDungeonY], a
    ld a, SFX_CONFIRM
    call PlaySFX
    ld a, 1
    ld [wDungeonNeedInit], a
    ret

.onB2F:
    ; B2F: y == 14 ascends Stairs back to B1F!
    ld a, [wDungeonY]
    cp 14
    jr nz, .updateView
    xor a
    ld [wDungeonFloor], a
    ld a, 7
    ld [wDungeonX], a
    ld a, 4
    ld [wDungeonY], a
    ld a, SFX_CONFIRM
    call PlaySFX
    ld a, 1
    ld [wDungeonNeedInit], a
    ret

.exitToOverworld:
    xor a
    ld [wEnteredTown], a
    ld [wDungeonX], a
    ld [wDungeonY], a
    ld a, 144
    ld [wWinY], a
    ld a, STATE_OVERWORLD
    ld [wGameState], a
    ld a, 1
    ld [wOwNeedInit], a
    ret

.blocked:
.updateView:
    call UpdateDungeonCamera
    call UpdateDungeonSprites
    ret

; ---------------------------------------------------------------------------
; TryDungeonInteract - handles Treasure Chests & Imperial Sergeant Boss
; ---------------------------------------------------------------------------
TryDungeonInteract:
    ; Tile in front of Firion -> (C=X, B=Y)
    ld a, [wDungeonX]
    ld c, a
    ld a, [wDungeonY]
    ld b, a
    ld a, [wPlayerDir]
    cp DIR_DOWN
    jr z, .id
    cp DIR_UP
    jr z, .iu
    cp DIR_LEFT
    jr z, .il
    inc c
    jr .chk
.id:
    inc b
    jr .chk
.iu:
    dec b
    jr .chk
.il:
    dec c
.chk:
    ld a, [wDungeonFloor]
    or a
    jr nz, .interactB2F

    ; B1F Chest 0 at (4, 9): +100 Gil!
    ld a, c
    cp 4
    jr nz, .chkChest1
    ld a, b
    cp 9
    jr nz, .chkChest1
    ld a, [wChestsOpened]
    and $01
    jp nz, .chestEmpty
    ld a, [wChestsOpened]
    or $01
    ld [wChestsOpened], a
    ld a, [wGil]
    add 100
    ld [wGil], a
    jr nc, .ncG
    ld hl, wGil + 1
    inc [hl]
.ncG:
    ld a, SFX_KEYWORD
    call PlaySFX
    ld hl, StrChestGil
    jp ShowDungeonMsg

.chkChest1:
    ; B1F Chest 1 at (11, 9): Mythril Sword!
    ld a, c
    cp 11
    ret nz
    ld a, b
    cp 9
    ret nz
    ld a, [wChestsOpened]
    and $02
    jr nz, .chestEmpty
    ld a, [wChestsOpened]
    or $02
    ld [wChestsOpened], a
    ld a, [wOwnedGear]
    or $08
    ld [wOwnedGear], a
    ld a, SFX_KEYWORD
    call PlaySFX
    ld hl, StrChestSword
    jp ShowDungeonMsg

.interactB2F:
    ; B2F Sergeant Boss at (7, 6)
    ld a, c
    cp 7
    ret nz
    ld a, b
    cp 6
    jr z, .tryBoss
    cp 3
    ret nz
    ; B2F Mythril Chest at (7, 3) (behind Boss!)
    ld a, [wStoryFlags]
    and STORYF_GOT_MYTHRIL
    jr nz, .chestEmpty
    ld a, [wStoryFlags]
    or STORYF_GOT_MYTHRIL
    ld [wStoryFlags], a
    ld a, SFX_KEYWORD
    call PlaySFX
    ld hl, StrChestMythril
    jp ShowDungeonMsg

.tryBoss:
    ; If inside Pandaemonium / late-game castle (wCurrentTownId >= $10), challenge The Emperor!
    ld a, [wCurrentTownId]
    cp $10
    jr nc, .launchEmperor
    ld a, [wStoryFlags]
    and STORYF_BOSS_DEFEATED
    ret nz
    ; Launch Imperial Sergeant Boss Battle (ENEMY_BOSS = 3)!
    ld a, ENEMY_BOSS
    ld [wEnemyType], a
    ld a, STATE_DUNGEON
    ld [wBattleReturnState], a
    ld a, STATE_BATTLE
    ld [wGameState], a
    ld a, 1
    ld [wBattleNeedInit], a
    ret

.launchEmperor:
    ld a, ENEMY_EMPEROR
    ld [wEnemyType], a
    ld a, STATE_ENDING
    ld [wBattleReturnState], a
    ld a, STATE_BATTLE
    ld [wGameState], a
    ld a, 1
    ld [wBattleNeedInit], a
    ret

.chestEmpty:
    ld hl, StrChestEmpty
    jp ShowDungeonMsg

ShowDungeonMsg:
    ld a, 1
    ld [wDlgMode], a
    ld a, 112 ; bottom 4 tile rows
    ld [wWinY], a
    xor a
    ldh [rVBK], a
    ld de, _SCRN1 + (1 * 32) + 1
    ld b, 18
.lp:
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .lp
    ret

; ---------------------------------------------------------------------------
; Dungeon Camera, Sprites & Map Drawing
; ---------------------------------------------------------------------------
UpdateDungeonCamera:
    call GetPlayerDungeonPixel ; B=py, C=px
    ld a, c
    sub 72
    jr nc, .cmX
    xor a
    jr .sX
.cmX:
    cp 96
    jr c, .sX
    ld a, 96
.sX:
    ld [wScrollX], a
    ld a, b
    sub 64
    jr nc, .cmY
    xor a
    jr .sY
.cmY:
    cp 112
    jr c, .sY
    ld a, 112
.sY:
    ld [wScrollY], a
    ret

GetPlayerDungeonPixel:
    ld a, [wDungeonX]
    swap a
    and $F0
    ld c, a
    ld a, [wDungeonY]
    swap a
    and $F0
    ld b, a
    ld a, [wStepTimer]
    or a
    ret z
    ld d, a
    ld a, 8
    sub d
    add a
    ld e, a
    ld a, [wStepDX]
    or a
    jr z, .cY
    bit 7, a
    jr nz, .nX
    ld a, c
    add e
    ld c, a
    jr .cY
.nX:
    ld a, c
    sub e
    ld c, a
.cY:
    ld a, [wStepDY]
    or a
    ret z
    bit 7, a
    jr nz, .nY
    ld a, b
    add e
    ld b, a
    ret
.nY:
    ld a, b
    sub e
    ld b, a
    ret

UpdateDungeonSprites:
    call GetPlayerDungeonPixel ; B=py, C=px
    ld a, [wScrollX]
    ld d, a
    ld a, c
    sub d
    add 8
    ld [wDTmpX], a
    ld a, [wScrollY]
    ld d, a
    ld a, b
    sub d
    add 16
    ld [wDTmpY], a

    ld a, [wPlayerDir]
    cp DIR_UP
    ld d, $04
    jr z, .wF
    cp DIR_DOWN
    ld d, $00
    jr z, .wF
    ld d, $08
.wF:
    ld e, OAMF_BANK1
    ld a, [wPlayerDir]
    cp DIR_RIGHT
    jr nz, .noFlp
    ld e, OAMF_BANK1 | OAMF_XFLIP
.noFlp:
    ld hl, wOAMBuffer
    call WriteD16x16

    ; On B2F, draw Imperial Sergeant Boss sprite at (7, 6) if not defeated!
    ld a, [wDungeonFloor]
    or a
    jr z, .hideBoss
    ld a, [wStoryFlags]
    and STORYF_BOSS_DEFEATED
    jr nz, .hideBoss

    ld a, 7 * 16
    ld hl, wScrollX
    sub [hl]
    add 8
    ld [wDTmpX], a
    ld a, 6 * 16
    ld hl, wScrollY
    sub [hl]
    add 16
    ld [wDTmpY], a
    ld d, $14 ; Guard/Sergeant sprite in VRAM Bank 1
    ld e, OAMF_BANK1 | 1 ; OBJ Pal 1 (crimson/gold Boss)
    ld hl, wOAMBuffer + 16
    jp WriteD16x16

.hideBoss:
    ld hl, wOAMBuffer + 16
    ld bc, 16
    jp MemClear

WriteD16x16:
    ld a, [wDTmpY]
    ld [hl+], a
    ld a, [wDTmpX]
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ld a, [wDTmpY]
    ld [hl+], a
    ld a, [wDTmpX]
    add 8
    ld [hl+], a
    ld a, d
    inc a
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ld a, [wDTmpY]
    add 8
    ld [hl+], a
    ld a, [wDTmpX]
    ld [hl+], a
    ld a, d
    add 2
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ld a, [wDTmpY]
    add 8
    ld [hl+], a
    ld a, [wDTmpX]
    add 8
    ld [hl+], a
    ld a, d
    add 3
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ret

InitDungeonMsgWindow:
    ; 20x4 FF2 blue banner at _SCRN1 ($9C00)
    ld hl, _SCRN1
    ld a, TILE_WIN_TL
    call PutDWinTile
    ld b, 18
.t:
    ld a, TILE_WIN_T
    call PutDWinTile
    dec b
    jr nz, .t
    ld a, TILE_WIN_TR
    call PutDWinTile
    ld hl, _SCRN1 + 32
    ld c, 2
.mr:
    push hl
    ld a, TILE_WIN_L
    call PutDWinTile
    ld b, 18
.mc:
    ld a, TILE_BLUE
    call PutDWinTile
    dec b
    jr nz, .mc
    ld a, TILE_WIN_R
    call PutDWinTile
    pop hl
    ld de, 32
    add hl, de
    dec c
    jr nz, .mr
    ld a, TILE_WIN_BL
    call PutDWinTile
    ld b, 18
.b:
    ld a, TILE_WIN_B
    call PutDWinTile
    dec b
    jr nz, .b
    ld a, TILE_WIN_BR
    call PutDWinTile
    xor a
    ldh [rVBK], a
    ret

PutDWinTile:
    push af
    xor a
    ldh [rVBK], a
    pop af
    ld [hl], a
    ld a, 1
    ldh [rVBK], a
    xor a
    ld [hl+], a
    ret

DrawDungeonFloorMap:
    ld b, 0
.rLp:
    ld c, 0
.cLp:
    push bc
    call GetDungeonTile
    ld [wDTmpMeta], a

    ld a, b
    ld d, a
    srl d
    srl d
    ld a, d
    add $98
    ld d, a
    ld a, b
    and 3
    rrca
    rrca
    ld e, a
    ld a, c
    add a
    or e
    ld e, a

    ld a, [wDTmpMeta]
    ld l, a
    add a
    add a
    add l ; *5
    ld hl, DungeonMetatiles
    add l
    ld l, a
    jr nc, .ncM
    inc h
.ncM:
    xor a
    ldh [rVBK], a
    ld a, [hl+]
    ld [de], a
    inc e
    ld a, [hl+]
    ld [de], a
    ld a, e
    add 31
    ld e, a
    jr nc, .ncV
    inc d
.ncV:
    ld a, [hl+]
    ld [de], a
    inc e
    ld a, [hl+]
    ld [de], a

    ld c, [hl]
    ld a, 1
    ldh [rVBK], a
    ld a, c
    ld [de], a
    dec e
    ld [de], a
    ld a, e
    sub 32
    ld e, a
    jr nc, .nbV
    dec d
.nbV:
    ld a, c
    ld [de], a
    inc e
    ld [de], a

    pop bc
    inc c
    ld a, c
    cp 16
    jr nz, .cLp
    inc b
    ld a, b
    cp 16
    jr nz, .rLp
    xor a
    ldh [rVBK], a
    ret

GetDungeonTile:
    ld a, b
    swap a
    and $F0
    or c
    ld d, a
    ld a, [wDungeonFloor]
    or a
    jr nz, .b2f
    ld hl, DungeonMapB1F
    jr .idx
.b2f:
    ld hl, DungeonMapB2F
.idx:
    ld a, d
    add l
    ld l, a
    jr nc, .nc
    inc h
.nc:
    ld a, [hl]
    ret

; ---------------------------------------------------------------------------
; Dungeon Metatiles (Bank 3 tiles $80..$FF)
;   0 = Cavern stone floor (walkable)
;   1 = Cavern rock wall (solid)
;   2 = Treasure chest (solid, interact with A!)
;   3 = Stairs Down/Up (walkable, triggers floor transition!)
;   4 = Underground water/pool (solid)
; ---------------------------------------------------------------------------
DungeonMetatiles:
    db $99, $9A, $99, $9A, 1 ; 0: Cavern stone floor
    db $84, $85, $84, $85, 1 ; 1: Cavern rock wall
    db $90, $91, $92, $93, 2 ; 2: Golden Treasure Chest (authentic NES Bank 3 chest!)
    db $86, $87, $86, $87, 2 ; 3: Stairs Down/Up
    db $96, $97, $96, $97, 3 ; 4: Underground pool

DungeonMetaSolid:
    db 0, 1, 1, 0, 1

; B1F (16x16): Entrance (7,14..15), Chests at (4,9) & (11,9), Stairs Down at (7,3)
DungeonMapB1F:
    db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1 ; y=0
    db 1,1,1,4,4,1,0,0,0,1,4,4,1,1,1,1 ; y=1
    db 1,1,4,4,1,1,0,0,0,1,1,4,4,1,1,1 ; y=2
    db 1,1,1,1,1,0,0,3,0,0,1,1,1,1,1,1 ; y=3  (Stairs Down at x=7, y=3)
    db 1,1,0,0,0,0,0,0,0,0,0,0,0,0,1,1 ; y=4
    db 1,1,0,1,1,1,0,0,0,1,1,1,0,0,1,1 ; y=5
    db 1,1,0,1,4,1,0,0,0,1,4,1,0,0,1,1 ; y=6
    db 1,1,0,0,0,0,0,0,0,0,0,0,0,0,1,1 ; y=7
    db 1,1,0,0,0,0,0,0,0,0,0,0,0,0,1,1 ; y=8
    db 1,1,0,0,2,0,0,0,0,0,0,2,0,0,1,1 ; y=9  (Chests at x=4, y=9 and x=11, y=9)
    db 1,1,0,0,0,0,0,0,0,0,0,0,0,0,1,1 ; y=10
    db 1,1,0,1,1,0,0,0,0,0,1,1,0,0,1,1 ; y=11
    db 1,1,0,0,0,0,0,0,0,0,0,0,0,0,1,1 ; y=12
    db 1,1,1,1,0,0,0,0,0,0,0,1,1,1,1,1 ; y=13
    db 1,1,1,1,1,1,0,0,0,1,1,1,1,1,1,1 ; y=14 (Spawn 7,14)
    db 1,1,1,1,1,1,1,0,1,1,1,1,1,1,1,1 ; y=15 (Exit to Overworld 7,15)

; B2F (16x16): Boss Chamber! Stairs Up at (7,14), Sergeant Boss at (7,6), Mythril Chest at (7,3)
DungeonMapB2F:
    db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1 ; y=0
    db 1,4,4,1,1,1,1,1,1,1,1,1,4,4,1,1 ; y=1
    db 1,4,1,1,1,0,0,0,0,0,1,1,1,4,1,1 ; y=2
    db 1,1,1,1,0,0,0,2,0,0,0,1,1,1,1,1 ; y=3  (Mythril Chest at x=7, y=3)
    db 1,1,1,0,0,0,0,0,0,0,0,0,1,1,1,1 ; y=4
    db 1,1,1,0,0,1,0,0,0,1,0,0,1,1,1,1 ; y=5
    db 1,1,1,0,0,0,0,0,0,0,0,0,1,1,1,1 ; y=6  (Imperial Sergeant Boss at x=7, y=6)
    db 1,1,1,0,0,0,0,0,0,0,0,0,1,1,1,1 ; y=7
    db 1,1,1,0,0,1,0,0,0,1,0,0,1,1,1,1 ; y=8
    db 1,1,1,0,0,0,0,0,0,0,0,0,1,1,1,1 ; y=9
    db 1,1,1,1,0,0,0,0,0,0,0,1,1,1,1,1 ; y=10
    db 1,1,1,1,1,0,0,0,0,0,1,1,1,1,1,1 ; y=11
    db 1,1,1,1,1,1,0,0,0,1,1,1,1,1,1,1 ; y=12
    db 1,1,1,1,1,1,0,0,0,1,1,1,1,1,1,1 ; y=13 (Spawn from B1F at 7,13)
    db 1,1,1,1,1,1,1,3,1,1,1,1,1,1,1,1 ; y=14 (Stairs Up to B1F at 7,14)
    db 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1 ; y=15

; ---------------------------------------------------------------------------
; Dungeon Message Strings (18 chars each)
; ---------------------------------------------------------------------------
NEWCHARMAP dng_blue
CHARMAP " ", TILE_BLUE
FOR n, 10
    CHARMAP STRCAT("{d:n}"), TILE_0 + n
ENDR
CHARMAP "A", TILE_A + 0
CHARMAP "B", TILE_A + 1
CHARMAP "C", TILE_A + 2
CHARMAP "D", TILE_A + 3
CHARMAP "E", TILE_A + 4
CHARMAP "F", TILE_A + 5
CHARMAP "G", TILE_A + 6
CHARMAP "H", TILE_A + 7
CHARMAP "I", TILE_A + 8
CHARMAP "J", TILE_A + 9
CHARMAP "K", TILE_A + 10
CHARMAP "L", TILE_A + 11
CHARMAP "M", TILE_A + 12
CHARMAP "N", TILE_A + 13
CHARMAP "O", TILE_A + 14
CHARMAP "P", TILE_A + 15
CHARMAP "Q", TILE_A + 16
CHARMAP "R", TILE_A + 17
CHARMAP "S", TILE_A + 18
CHARMAP "T", TILE_A + 19
CHARMAP "U", TILE_A + 20
CHARMAP "V", TILE_A + 21
CHARMAP "W", TILE_A + 22
CHARMAP "X", TILE_A + 23
CHARMAP "Y", TILE_A + 24
CHARMAP "Z", TILE_A + 25
CHARMAP "a", TILE_a + 0
CHARMAP "b", TILE_a + 1
CHARMAP "c", TILE_a + 2
CHARMAP "d", TILE_a + 3
CHARMAP "e", TILE_a + 4
CHARMAP "f", TILE_a + 5
CHARMAP "g", TILE_a + 6
CHARMAP "h", TILE_a + 7
CHARMAP "i", TILE_a + 8
CHARMAP "j", TILE_a + 9
CHARMAP "k", TILE_a + 10
CHARMAP "l", TILE_a + 11
CHARMAP "m", TILE_a + 12
CHARMAP "n", TILE_a + 13
CHARMAP "o", TILE_a + 14
CHARMAP "p", TILE_a + 15
CHARMAP "q", TILE_a + 16
CHARMAP "r", TILE_a + 17
CHARMAP "s", TILE_a + 18
CHARMAP "t", TILE_a + 19
CHARMAP "u", TILE_a + 20
CHARMAP "v", TILE_a + 21
CHARMAP "w", TILE_a + 22
CHARMAP "x", TILE_a + 23
CHARMAP "y", TILE_a + 24
CHARMAP "z", TILE_a + 25
CHARMAP "!", TILE_EXCL
CHARMAP ".", TILE_PERIOD

SETCHARMAP dng_blue

StrChestGil:     db "Found 100 Gil!    "
StrChestSword:   db "Found Mythril Swd!"
StrChestMythril: db "Obtained Mythril! "
StrChestEmpty:   db "Chest is empty.   "

SECTION "DungeonScratchWRAM", WRAM0
wDTmpX:    db
wDTmpY:    db
wDTmpMeta: db
