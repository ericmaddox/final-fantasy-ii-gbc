; Final Fantasy II GBC - Town Exploration & Keyword Dialogue Engine (Bank 8)
; Implements Altair interior (16x16 metatiles), 3 NPCs (Hilda, Rebel Guard, Minwu),
; GBC Window-layer dialogue box, and FF2's Talk / Ask / Learn keyword system.

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "TownEngine", ROMX, BANK[8]

; ---------------------------------------------------------------------------
; CGB Town Palettes
; ---------------------------------------------------------------------------
TownBGPalettes:
    ; Pal 0: Classic FF2 Blue Dialogue Window + White Text (used by Window layer)
    RGB555  0,  0,  0 ; 0: Black outer border
    RGB555 16, 20, 26 ; 1: Silver-blue trim
    RGB555  0,  4, 20 ; 2: FF2 Royal Blue interior
    RGB555 31, 31, 31 ; 3: White text & highlight

    ; Pal 1: Town Cobblestone / Stone Walls / Houses
    RGB555  4,  4,  6 ; 0: Deep mortar/shadow
    RGB555 18, 16, 14 ; 1: Mid stone
    RGB555 24, 22, 18 ; 2: Warm cobble / plaster
    RGB555 31, 30, 26 ; 3: Sunlit highlight

    ; Pal 2: Town Grass & Trees
    RGB555  2,  6,  4 ; 0: Tree shadow
    RGB555  5, 18,  6 ; 1: Grass green
    RGB555  2, 12,  4 ; 2: Deep foliage
    RGB555 16, 26, 10 ; 3: Bright leaf highlight

    ; Pal 3: Roofs / Doors / Rebel HQ Banners
    RGB555  4,  2,  2 ; 0: Dark shadow
    RGB555 20,  6,  5 ; 1: Crimson roof / wood
    RGB555 26, 16,  8 ; 2: Warm timber / gold
    RGB555 31, 28, 22 ; 3: Cream highlight

TownOBJPalettes:
    ; OBJ Pal 0: Firion (FF2 Pixel Remaster: #242034 outline, #C82838 crimson, #F4D6B8 skin/silver)
    RGB555  0,  0,  0
    RGB555  4,  4,  6
    RGB555 25,  5,  7
    RGB555 30, 26, 23

    ; OBJ Pal 1: Princess Hilda (royal violet/rose)
    RGB555  0,  0,  0
    RGB555  3,  2,  5
    RGB555 22,  8, 24
    RGB555 31, 27, 22

    ; OBJ Pal 2: Rebel Guard (steel blue armor)
    RGB555  0,  0,  0
    RGB555  2,  2,  5
    RGB555  6, 14, 26
    RGB555 30, 28, 24

    ; OBJ Pal 3: Minwu (white wizard robes + gold) & Menu Cursor
    RGB555  0,  0,  0
    RGB555  2,  2,  6
    RGB555 20, 22, 28
    RGB555 31, 31, 31

; ---------------------------------------------------------------------------
; TownInit - loads Altair tiles, NPC sprites, menu font, and draws Altair map
; ---------------------------------------------------------------------------
TownInit::
    call WaitVBlankPoll
    xor a
    ldh [rLCDC], a

    ; Spawn Firion at Altair south gate (7, 14) unless returning from Shop/Menu
    ld a, [wTownX]
    or a
    jr nz, .keepTownPos
    ld a, 7
    ld [wTownX], a
    ld a, 14
    ld [wTownY], a
.keepTownPos:
    ld a, DIR_UP
    ld [wPlayerDir], a
    xor a
    ld [wStepTimer], a
    ld [wStepDX], a
    ld [wStepDY], a
    ld [wWalkAnimStep], a
    ld [wDlgMode], a
    ld [wDlgCursor], a
    ld [wStripCount], a

    ; Hide GBC Window initially (WX=7, WY=144)
    ld a, 7
    ldh [rWX], a
    ld a, 144
    ld [wWinY], a
    ldh [rWY], a

    ; Clear OAM shadow
    ld hl, wOAMBuffer
    ld bc, 160
    call MemClear

    ; Load CGB Palettes
    ld hl, TownBGPalettes
    ld b, 32
    xor a
    call LoadBGPalettes

    ld hl, TownOBJPalettes
    ld b, 32
    xor a
    call LoadOBJPalettes

    ; VRAM Bank 0:
    ;   $8000..$856F = menu_font.2bpp (tiles $00..$56 for Dialogue Window)
    ;   $8800..$8FFF = town_tiles.2bpp (tiles $80..$FF for Altair BG)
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

    ; VRAM Bank 1 (OBJ sprites):
    ;   $8000..$80FF = Firion ($00..$0F)
    ;   $8100..$81CF = Hilda ($10..$13), Guard ($14..$17), Minwu ($18..$1B), Cursor ($1C)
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

    ; Draw 16x16 Altair interior map onto _SCRN0 ($9800)
    call DrawAltairMap

    ; Pre-draw empty 20x6 FF2 blue dialogue frame onto _SCRN1 ($9C00)
    call InitDialogueWindowFrame

    ; Compute initial clamped camera scroll for (wTownX, wTownY)
    call UpdateTownCamera
    ld a, [wScrollX]
    ldh [rSCX], a
    ld a, [wScrollY]
    ldh [rSCY], a

    ; Draw Firion + 3 NPCs into OAM shadow
    call UpdateTownSprites

    ; Turn LCD ON: BG ($9800), Window ($9C00), BG8000, OBJ ON
    ld a, LCDCF_ON | LCDCF_WIN9C00 | LCDCF_WINON | LCDCF_BG8000 | LCDCF_BG9800 | LCDCF_OBJ8 | LCDCF_OBJON | LCDCF_BGON
    ldh [rLCDC], a

    ; Start Altair Town BGM
    ld a, BGM_TOWN
    jp PlayBGM

; ---------------------------------------------------------------------------
; TownUpdate - per-frame town movement, NPC interaction, and Keyword UI
; ---------------------------------------------------------------------------
TownUpdate::
    ld a, [wDlgMode]
    or a
    jp nz, UpdateDialogueUI

    ; If mid-step, continue smooth 8-frame pixel step
    ld a, [wStepTimer]
    or a
    jp nz, .continueStep

    ; Check A button to talk to an adjacent NPC
    ld a, [wJoypadPressed]
    and PADF_A
    jr z, .checkMove
    call TryInteractNPC
    ld a, [wDlgMode]
    or a
    ret nz

.checkMove:
    ld a, [wJoypadHeld]
    bit 7, a ; Down
    jr nz, .tryDown
    bit 6, a ; Up
    jr nz, .tryUp
    bit 5, a ; Left
    jr nz, .tryLeft
    bit 4, a ; Right
    jr nz, .tryRight

    call UpdateTownSprites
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

    ; Target tile (C=X, B=Y)
    ld a, [wTownX]
    add d
    ld c, a
    ld a, [wTownY]
    add e
    ld b, a

    ; Bounds check (0..15)
    cp 16
    jr nc, .blocked
    ld a, c
    cp 16
    jr nc, .blocked

    ; Check NPC collision
    push bc
    push de
    call FindNPCAt
    pop de
    pop bc
    cp $FF
    jr nz, .blocked

    ; Check Altair tile collision (AltairMap[B*16 + C])
    push de
    call GetAltairTile ; A = metatile ID
    ld hl, TownMetaSolid
    add l
    ld l, a
    jr nc, .ncS
    inc h
.ncS:
    ld a, [hl]
    pop de
    or a
    jr nz, .blocked

    ; Start 8-frame smooth step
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
    jr nz, .updateView

    ; Commit new tile coords
    ld a, [wStepDX]
    ld hl, wTownX
    add [hl]
    ld [hl], a
    ld a, [wStepDY]
    ld hl, wTownY
    add [hl]
    ld [hl], a
    xor a
    ld [wStepDX], a
    ld [wStepDY], a

    ; Check south exit gate (wTownY == 15) -> return to Overworld!
    ld a, [wTownY]
    cp 15
    jr nz, .updateView
    xor a
    ld [wEnteredTown], a
    ld [wTownX], a
    ld [wTownY], a
    ld a, 144
    ld [wWinY], a
    ld a, STATE_OVERWORLD
    ld [wGameState], a
    ld a, 1
    ld [wOwNeedInit], a
    ret

.blocked:
.updateView:
    call UpdateTownCamera
    call UpdateTownSprites
    ret

; ---------------------------------------------------------------------------
; TryInteractNPC - checks tile in front of Firion for an NPC
; ---------------------------------------------------------------------------
TryInteractNPC:
    ld a, [wTownX]
    ld c, a
    ld a, [wTownY]
    ld b, a
    ld a, [wPlayerDir]
    cp DIR_DOWN
    jr z, .fDown
    cp DIR_UP
    jr z, .fUp
    cp DIR_LEFT
    jr z, .fLeft
    inc c ; Right
    jr .check
.fDown:
    inc b
    jr .check
.fUp:
    dec b
    jr .check
.fLeft:
    dec c
.check:
    call FindNPCAt
    cp $FF
    jr z, .checkInnDoor

    ; Found NPC A (0=Hilda, 1=Guard, 2=Minwu)! Open FF2 Action Menu (Talk / Ask / Leave)
    ld [wDlgNPC], a
    xor a
    ld [wDlgCursor], a
    ld a, DLG_ACTION_MENU
    ld [wDlgMode], a
    ld a, 96
    ld [wWinY], a
    call DrawActionMenu
    call UpdateDlgCursorSprite
    ret

.checkInnDoor:
    ; Check if facing Altair Inn door at (13, 5) -> open Altair Inn & Shop!
    ld a, c
    cp 13
    ret nz
    ld a, b
    cp 5
    ret nz
    xor a
    ld [wActiveShopId], a ; Legacy M6 Altair Inn & Shop
    ld a, STATE_TOWN
    ld [wShopReturnState], a
    ld a, STATE_SHOP
    ld [wGameState], a
    ld a, 1
    ld [wShopNeedInit], a
    ret

; ---------------------------------------------------------------------------
; FindNPCAt - Input: B=Y, C=X -> Output: A = NPC index (0..2) or $FF
; ---------------------------------------------------------------------------
FindNPCAt:
    ld hl, AltairNPCs
    ld d, 0
.loop:
    ld a, [hl+] ; npc X
    cp $FF
    jr z, .none
    cp c
    jr nz, .skip1
    ld a, [hl] ; npc Y
    cp b
    jr z, .found
.skip1:
    inc hl ; skip Y
    inc hl ; skip tile
    inc hl ; skip pal
    inc d
    jr .loop
.found:
    ld a, d
    ret
.none:
    ld a, $FF
    ret

; ---------------------------------------------------------------------------
; UpdateDialogueUI - handles DLG_ACTION_MENU, DLG_TEXT, DLG_ASK_MENU, DLG_LEARN_PEND
; ---------------------------------------------------------------------------
UpdateDialogueUI:
    ld a, [wDlgMode]
    cp DLG_ACTION_MENU
    jp z, .doActionMenu
    cp DLG_ASK_MENU
    jp z, .doAskMenu
    cp DLG_LEARN_PEND
    jp z, .doLearnPend
    ; else DLG_TEXT: press A or B to advance next page or close when final page done
    ld a, [wJoypadPressed]
    and PADF_A | PADF_B
    ret z
    ld a, [wTownDlgPagesLeft]
    or a
    jp z, CloseDialogue
    dec a
    ld [wTownDlgPagesLeft], a
    ld a, SFX_CURSOR
    call PlaySFX
    ld a, [wTownDlgNextPtr]
    ld l, a
    ld a, [wTownDlgNextPtr + 1]
    ld h, a
    jp ShowNextTownPage

.doLearnPend:
    ; After Hilda tells you the password, pressing A learns Wild Rose!
    ld a, [wJoypadPressed]
    and PADF_A | PADF_B
    ret z
    ld a, [wLearnedKeywords]
    or KWF_WILD_ROSE
    ld [wLearnedKeywords], a
    ld a, SFX_KEYWORD
    call PlaySFX
    ld a, DLG_TEXT
    ld [wDlgMode], a
    ld hl, DlgLearnedWR
    jp StartTownDialogue

.doActionMenu:
    ld a, [wJoypadPressed]
    ld b, a
    and PADF_B
    jp nz, CloseDialogue

    ld a, b
    and PADF_DOWN
    jr z, .amUp
    ld a, [wDlgCursor]
    inc a
    cp 3
    jr c, .amSetC
    xor a
.amSetC:
    ld [wDlgCursor], a
    jp UpdateDlgCursorSprite

.amUp:
    ld a, b
    and PADF_UP
    jr z, .amConfirm
    ld a, [wDlgCursor]
    or a
    jr nz, .amDec
    ld a, 3
.amDec:
    dec a
    ld [wDlgCursor], a
    jp UpdateDlgCursorSprite

.amConfirm:
    ld a, b
    and PADF_A
    ret z

    ; Hide cursor sprite before switching sub-mode
    call HideDlgCursorSprite

    ld a, [wDlgCursor]
    cp 0
    jp z, .chooseTalk
    cp 1
    jp z, .chooseAsk
    jp CloseDialogue ; 2 = Leave

.chooseTalk:
    ld a, [wDlgNPC]
    cp 0 ; Hilda
    jr z, .talkHilda
    cp 1 ; Rebel Guard
    jr z, .talkGuard
    ; Minwu
    ld a, DLG_TEXT
    ld [wDlgMode], a
    ld hl, DlgMinwuInfo
    jp StartTownDialogue

.talkGuard:
    ld a, DLG_TEXT
    ld [wDlgMode], a
    ld hl, DlgGuardNormal
    jp StartTownDialogue

.talkHilda:
    ; Branch NPC 0 dialogue & keyword teaching by wCurrentTownId (1=Altair, 2=Gatrea, 3=Paloom, 4=Poft)
    ld a, [wCurrentTownId]
    cp 2
    jr z, .talkGatrea
    cp 3
    jr z, .talkPaloom
    cp 4
    jr z, .talkPoft
    ; Town 1 (Altair): Hilda teaches Wild Rose!
    ld a, [wLearnedKeywords]
    and KWF_WILD_ROSE
    jr nz, .hildaAlreadyLearned
    ld a, DLG_LEARN_PEND
    ld [wDlgMode], a
    ld hl, DlgHildaLearn
    jp StartTownDialogue
.hildaAlreadyLearned:
    ld a, DLG_TEXT
    ld [wDlgMode], a
    ld hl, DlgHildaLearn
    jp StartTownDialogue

.talkGatrea:
    ld a, [wLearnedKeywords]
    or KWF_MYTHRIL
    ld [wLearnedKeywords], a
    ld a, SFX_KEYWORD
    call PlaySFX
    ld a, DLG_TEXT
    ld [wDlgMode], a
    ld hl, DlgGatreaInfo
    jp StartTownDialogue

.talkPaloom:
    ld a, [wLearnedKeywords]
    or KWF_DREADNOUGHT
    ld [wLearnedKeywords], a
    ld a, SFX_KEYWORD
    call PlaySFX
    ld a, DLG_TEXT
    ld [wDlgMode], a
    ld hl, DlgPaloomInfo
    jp StartTownDialogue

.talkPoft:
    ld a, SFX_KEYWORD
    call PlaySFX
    ld a, DLG_TEXT
    ld [wDlgMode], a
    ld hl, DlgPoftCid
    jp StartTownDialogue

.chooseAsk:
    ld a, [wLearnedKeywords]
    or a
    jr nz, .openAskList
    ld a, DLG_TEXT
    ld [wDlgMode], a
    ld hl, DlgNoKeywords
    jp StartTownDialogue

.openAskList:
    xor a
    ld [wDlgCursor], a
    ld a, DLG_ASK_MENU
    ld [wDlgMode], a
    call DrawAskMenu
    jp UpdateDlgCursorSprite

.doAskMenu:
    ld a, [wJoypadPressed]
    ld b, a
    and PADF_B
    jp nz, CloseDialogue

    ld a, b
    and PADF_A
    ret z

    call HideDlgCursorSprite
    ; Keyword 0 (Wild Rose) selected! Branch by NPC:
    ld a, DLG_TEXT
    ld [wDlgMode], a
    ld a, [wDlgNPC]
    cp 0 ; Hilda
    jr z, .askHildaWR
    cp 1 ; Rebel Guard -> sets STORYF_ALTAIR_PW!
    jr z, .askGuardWR
    ld hl, DlgMinwuInfo
    jp StartTownDialogue

.askHildaWR:
    ld hl, DlgHildaAskWR
    jp StartTownDialogue

.askGuardWR:
    ld a, [wStoryFlags]
    or STORYF_ALTAIR_PW
    ld [wStoryFlags], a
    ld hl, DlgGuardAskWR
    jp StartTownDialogue

CloseDialogue:
    xor a
    ld [wDlgMode], a
    ld a, 144
    ld [wWinY], a
    call HideDlgCursorSprite
    ret

; ---------------------------------------------------------------------------
; Window Drawing Helpers (writes to _SCRN1 $9C00, rows 1..3, cols 1..18)
; ---------------------------------------------------------------------------
InitDialogueWindowFrame:
    ; Draw 20x6 FF2 blue rounded border at _SCRN1 ($9C00)
    ; Row 0: TL, 18xT, TR
    ld hl, _SCRN1
    ld a, TILE_WIN_TL
    call PutWinTile
    ld b, 18
.tLoop:
    ld a, TILE_WIN_T
    call PutWinTile
    dec b
    jr nz, .tLoop
    ld a, TILE_WIN_TR
    call PutWinTile

    ; Rows 1..4: L, 18xBLUE, R
    ld hl, _SCRN1 + 32
    ld c, 4
.mRow:
    push hl
    ld a, TILE_WIN_L
    call PutWinTile
    ld b, 18
.mCol:
    ld a, TILE_BLUE
    call PutWinTile
    dec b
    jr nz, .mCol
    ld a, TILE_WIN_R
    call PutWinTile
    pop hl
    ld de, 32
    add hl, de
    dec c
    jr nz, .mRow

    ; Row 5: BL, 18xB, BR
    ld a, TILE_WIN_BL
    call PutWinTile
    ld b, 18
.bLoop:
    ld a, TILE_WIN_B
    call PutWinTile
    dec b
    jr nz, .bLoop
    ld a, TILE_WIN_BR
    call PutWinTile
    xor a
    ldh [rVBK], a
    ret

PutWinTile:
    push af
    xor a
    ldh [rVBK], a
    pop af
    ld [hl], a
    ld a, 1
    ldh [rVBK], a
    xor a ; BGPAL_MENU = 0
    ld [hl+], a
    ret

; StartTownDialogue - HL = pointer to [db page_count] followed by page_count * 54B pages
StartTownDialogue:
    ld a, [hl+]
    dec a ; remaining pages after page 1
    ld [wTownDlgPagesLeft], a
ShowNextTownPage:
    call DrawDialogue3Lines
    ld a, l
    ld [wTownDlgNextPtr], a
    ld a, h
    ld [wTownDlgNextPtr + 1], a
    ; Draw '...' continuation prompt on row 4 col 17 if more pages remain
    ld a, [wTownDlgPagesLeft]
    or a
    ret z
    xor a
    ldh [rVBK], a
    ld a, TILE_ELLIPSIS
    ld [_SCRN1 + (4 * 32) + 17], a
    ret

; DrawDialogue3Lines - HL = pointer to 3 x 18 bytes of menu_blue tile IDs
DrawDialogue3Lines:
    xor a
    ldh [rVBK], a
    ld de, _SCRN1 + (1 * 32) + 1
    call Copy18Tiles
    ld de, _SCRN1 + (2 * 32) + 1
    call Copy18Tiles
    ld de, _SCRN1 + (3 * 32) + 1
    call Copy18Tiles
    ; Clear row 4 interior
    ld de, _SCRN1 + (4 * 32) + 1
    ld b, 18
    ld a, TILE_BLUE
.clr4:
    ld [de], a
    inc de
    dec b
    jr nz, .clr4
    ret

Copy18Tiles:
    ld b, 18
.lp:
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .lp
    ret

DrawActionMenu:
    ld hl, ActionMenuLines
    jp DrawDialogue3Lines

DrawAskMenu:
    xor a
    ldh [rVBK], a
    ; Row 1: "Ask Keyword:      "
    ld hl, AskHeaderLine
    ld de, _SCRN1 + (1 * 32) + 1
    call Copy18Tiles
    ; Row 2: "  Wild Rose       "
    ld de, _SCRN1 + (2 * 32) + 1
    ld a, TILE_BLUE
    ld [de], a
    inc de
    ld [de], a
    inc de
    ld hl, KeywordNameTable ; 12 bytes ("Wild Rose   ")
    ld b, 12
.kwLp:
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .kwLp
    ld b, 4
    ld a, TILE_BLUE
.padLp:
    ld [de], a
    inc de
    dec b
    jr nz, .padLp
    ; Clear row 3 & 4
    ld de, _SCRN1 + (3 * 32) + 1
    ld b, 18
.c3:
    ld [de], a
    inc de
    dec b
    jr nz, .c3
    ret

UpdateDlgCursorSprite:
    ; Use OAM slot 16 (wOAMBuffer + 64) for dialogue menu cursor
    ; In DLG_ACTION_MENU: rows 1, 2, 3 of Window -> screen Y = 96 + (cursor+1)*8 -> OAM Y = 112 + (cursor+1)*8
    ; In DLG_ASK_MENU: row 2 of Window -> screen Y = 96 + 16 = 112 -> OAM Y = 128
    ld a, [wDlgMode]
    cp DLG_ASK_MENU
    jr z, .askY
    ld a, [wDlgCursor]
    inc a
    add a
    add a
    add a
    add 112
    jr .setPos
.askY:
    ld a, 128
.setPos:
    ld hl, wOAMBuffer + 64
    ld [hl+], a ; Y
    ld a, 22    ; X = col 1.75 inside window
    ld [hl+], a
    ld a, $1C   ; Cursor tile in VRAM Bank 1
    ld [hl+], a
    ld a, OAMF_BANK1 | 3 ; OBJ Palette 3 (white)
    ld [hl+], a
    ret

HideDlgCursorSprite:
    xor a
    ld [wOAMBuffer + 64], a
    ret

; ---------------------------------------------------------------------------
; Town Camera & Sprite Rendering
; ---------------------------------------------------------------------------
UpdateTownCamera:
    ; Player pixel pos in 256x256 town = (wTownX * 16 + stepOffX, wTownY * 16 + stepOffY)
    call GetPlayerTownPixel ; B = py, C = px
    ; Target camX = clamp(px - 72, 0, 96)
    ld a, c
    sub 72
    jr nc, .chkMaxX
    xor a
    jr .setCX
.chkMaxX:
    cp 96
    jr c, .setCX
    ld a, 96
.setCX:
    ld [wScrollX], a

    ; Target camY = clamp(py - 64, 0, 112)
    ld a, b
    sub 64
    jr nc, .chkMaxY
    xor a
    jr .setCY
.chkMaxY:
    cp 112
    jr c, .setCY
    ld a, 112
.setCY:
    ld [wScrollY], a
    ret

; Returns B = player pixel Y (0..240), C = player pixel X (0..240)
GetPlayerTownPixel:
    ld a, [wTownX]
    swap a
    and $F0
    ld c, a
    ld a, [wTownY]
    swap a
    and $F0
    ld b, a

    ld a, [wStepTimer]
    or a
    ret z
    ; pixels moved so far = (8 - wStepTimer) * 2
    ld d, a
    ld a, 8
    sub d
    add a ; * 2
    ld e, a ; offset magnitude (2..14)

    ld a, [wStepDX]
    or a
    jr z, .chkY
    bit 7, a
    jr nz, .negX
    ld a, c
    add e
    ld c, a
    jr .chkY
.negX:
    ld a, c
    sub e
    ld c, a
.chkY:
    ld a, [wStepDY]
    or a
    ret z
    bit 7, a
    jr nz, .negY
    ld a, b
    add e
    ld b, a
    ret
.negY:
    ld a, b
    sub e
    ld b, a
    ret

UpdateTownSprites:
    ; 1. Firion (OAM slots 0..3)
    call GetPlayerTownPixel ; B=py, C=px
    ld a, [wScrollX]
    ld d, a
    ld a, c
    sub d
    add 8 ; OAM X
    ld [wTmpSprX], a
    ld a, [wScrollY]
    ld d, a
    ld a, b
    sub d
    add 16 ; OAM Y
    ld [wTmpSprY], a

    ; Pick Firion pose tile (D) & attr (E)
    ld a, [wStepTimer]
    cp 3
    jr c, .fIdle
    ld a, [wWalkAnimStep]
    ld b, a
    jr .fPick
.fIdle:
    ld b, 0
.fPick:
    ld a, [wPlayerDir]
    cp DIR_DOWN
    jr z, .fd
    cp DIR_UP
    jr z, .fu
    cp DIR_LEFT
    jr z, .fl
    ; Right
    ld a, b
    or a
    ld d, $08
    jr z, .fr1
    ld d, $0C
.fr1:
    ld e, OAMF_BANK1 | OAMF_XFLIP
    jr .fWrite
.fl:
    ld a, b
    or a
    ld d, $08
    jr z, .fl1
    ld d, $0C
.fl1:
    ld e, OAMF_BANK1
    jr .fWrite
.fd:
    ld d, $00
    ld a, b
    or a
    ld e, OAMF_BANK1
    jr z, .fWrite
    ld e, OAMF_BANK1 | OAMF_XFLIP
    jr .fWrite
.fu:
    ld d, $04
    ld a, b
    or a
    ld e, OAMF_BANK1
    jr z, .fWrite
    ld e, OAMF_BANK1 | OAMF_XFLIP

.fWrite:
    ld hl, wOAMBuffer
    call Write16x16Sprite

    ; 2. Draw 3 Altair NPCs (OAM slots 4..15)
    ld de, AltairNPCs
    ld hl, wOAMBuffer + 16
.npcLoop:
    ld a, [de] ; npc X
    cp $FF
    ret z
    inc de
    swap a
    and $F0
    ld c, a
    ld a, [wScrollX]
    ld b, a
    ld a, c
    sub b
    add 8
    ld [wTmpSprX], a

    ld a, [de] ; npc Y
    inc de
    swap a
    and $F0
    ld c, a
    ld a, [wScrollY]
    ld b, a
    ld a, c
    sub b
    add 16
    ld [wTmpSprY], a

    ld a, [de] ; base tile
    inc de
    ld c, a
    ld a, [de] ; palette
    inc de
    or OAMF_BANK1

    push de
    ld d, c
    ld e, a
    call Write16x16Sprite
    pop de
    jr .npcLoop

; Write16x16Sprite - HL = OAM dest, D = base tile, E = attr, wTmpSprX/Y = OAM X/Y
Write16x16Sprite:
    bit 5, e ; XFLIP?
    jr nz, .flipped
    ld a, [wTmpSprY]
    ld [hl+], a
    ld a, [wTmpSprX]
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, e
    ld [hl+], a

    ld a, [wTmpSprY]
    ld [hl+], a
    ld a, [wTmpSprX]
    add 8
    ld [hl+], a
    ld a, d
    inc a
    ld [hl+], a
    ld a, e
    ld [hl+], a

    ld a, [wTmpSprY]
    add 8
    ld [hl+], a
    ld a, [wTmpSprX]
    ld [hl+], a
    ld a, d
    add 2
    ld [hl+], a
    ld a, e
    ld [hl+], a

    ld a, [wTmpSprY]
    add 8
    ld [hl+], a
    ld a, [wTmpSprX]
    add 8
    ld [hl+], a
    ld a, d
    add 3
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ret

.flipped:
    ld a, [wTmpSprY]
    ld [hl+], a
    ld a, [wTmpSprX]
    ld [hl+], a
    ld a, d
    inc a
    ld [hl+], a
    ld a, e
    ld [hl+], a

    ld a, [wTmpSprY]
    ld [hl+], a
    ld a, [wTmpSprX]
    add 8
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, e
    ld [hl+], a

    ld a, [wTmpSprY]
    add 8
    ld [hl+], a
    ld a, [wTmpSprX]
    ld [hl+], a
    ld a, d
    add 3
    ld [hl+], a
    ld a, e
    ld [hl+], a

    ld a, [wTmpSprY]
    add 8
    ld [hl+], a
    ld a, [wTmpSprX]
    add 8
    ld [hl+], a
    ld a, d
    add 2
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ret

; ---------------------------------------------------------------------------
; Altair Map Rendering (16x16 metatiles -> 32x32 tiles in _SCRN0)
; ---------------------------------------------------------------------------
DrawAltairMap:
    ld b, 0 ; Y
.rowLp:
    ld c, 0 ; X
.colLp:
    push bc
    call GetAltairTile ; A = metatile ID (0..7)
    ld [wTmpTownMeta], a

    ; VRAM addr = $9800 + (B * 64) + (C * 2)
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

    ; Look up 4 tiles + attr from TownMetatiles (5 bytes per metatile)
    ld a, [wTmpTownMeta]
    ld l, a
    add a
    add a
    add l ; * 5
    ld hl, TownMetatiles
    add l
    ld l, a
    jr nc, .ncM
    inc h
.ncM:
    xor a
    ldh [rVBK], a
    ld a, [hl+] ; TL
    ld [de], a
    inc e
    ld a, [hl+] ; TR
    ld [de], a
    ld a, e
    add 31
    ld e, a
    jr nc, .ncV
    inc d
.ncV:
    ld a, [hl+] ; BL
    ld [de], a
    inc e
    ld a, [hl+] ; BR
    ld [de], a

    ld c, [hl] ; CGB attr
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
    jr nz, .colLp
    inc b
    ld a, b
    cp 16
    jr nz, .rowLp
    xor a
    ldh [rVBK], a
    ret

; Input: B=Y (0..15), C=X (0..15) -> Output: A = metatile ID
GetAltairTile:
    ld a, b
    swap a
    and $F0
    or c
    ld hl, AltairMapData
    add l
    ld l, a
    jr nc, .nc
    inc h
.nc:
    ld a, [hl]
    ret

; ---------------------------------------------------------------------------
; Altair Town Data (using authentic Bank 3 tiles $80..$FF)
; Metatile IDs:
;   0 = Cobblestone path (walkable)
;   1 = Grass lawn (walkable)
;   2 = Stone perimeter wall (solid)
;   3 = Tree (solid)
;   4 = House Roof (solid)
;   5 = House Wall (solid)
;   6 = Door / Rebel HQ entrance (solid)
;   7 = INN sign wall (solid)
; ---------------------------------------------------------------------------
TownMetatiles:
    ; TL, TR, BL, BR, CGB_Pal
    db $99, $9A, $99, $9A, 1 ; 0: Cobblestone road
    db $96, $97, $96, $97, 2 ; 1: Grass lawn
    db $84, $85, $84, $85, 1 ; 2: Stone brick wall
    db $EA, $EB, $EA, $EB, 2 ; 3: Town tree
    db $86, $87, $86, $87, 3 ; 4: Crimson house roof
    db $88, $89, $88, $89, 1 ; 5: House wall
    db $8A, $8B, $8A, $8B, 3 ; 6: Wooden door
    db $F6, $F7, $88, $89, 3 ; 7: INN sign

TownMetaSolid:
    db 0, 0, 1, 1, 1, 1, 1, 1

; 16x16 Altair Town Square + Rebel HQ (north) + Inn (east) + South Exit Gate (y=15, x=7..8)
AltairMapData:
    db 2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2 ; y=0
    db 2,3,1,1,4,4,4,4,4,4,4,1,1,3,3,2 ; y=1  (Rebel HQ roof)
    db 2,1,1,1,5,5,5,6,5,5,5,1,1,1,1,2 ; y=2  (Rebel HQ wall + door)
    db 2,1,0,0,0,0,0,0,0,0,0,0,0,1,1,2 ; y=3
    db 2,1,0,1,1,1,0,0,0,1,1,4,4,4,1,2 ; y=4  (Inn roof)
    db 2,1,0,1,3,1,0,0,0,1,1,5,7,6,1,2 ; y=5  (Inn wall + INN sign + door)
    db 2,1,0,0,0,0,0,0,0,0,0,0,0,0,1,2 ; y=6
    db 2,1,0,1,1,0,0,0,0,0,0,1,1,0,1,2 ; y=7
    db 2,1,0,1,1,0,0,0,0,0,0,1,1,0,1,2 ; y=8
    db 2,1,0,0,0,0,0,0,0,0,0,0,0,0,1,2 ; y=9
    db 2,1,0,0,0,0,0,0,0,0,0,0,0,0,1,2 ; y=10 (NPCs: Minwu x=4, Hilda x=7, Guard x=10)
    db 2,1,0,1,3,1,0,0,0,0,1,3,1,0,1,2 ; y=11
    db 2,1,0,1,1,1,0,0,0,0,1,1,1,0,1,2 ; y=12
    db 2,1,0,0,0,0,0,0,0,0,0,0,0,0,1,2 ; y=13
    db 2,3,1,1,1,1,1,0,0,1,1,1,1,1,3,2 ; y=14 (Spawn at x=7, y=14)
    db 2,2,2,2,2,2,2,0,0,2,2,2,2,2,2,2 ; y=15 (South exit gate x=7..8)

; Altair NPCs: X, Y, BaseTile(VRAM Bank 1), OBJPal
AltairNPCs:
    db  7, 10, $10, 1 ; NPC 0: Princess Hilda
    db 10, 10, $14, 2 ; NPC 1: Rebel Guard
    db  4, 10, $18, 3 ; NPC 2: Minwu
    db $FF

; ---------------------------------------------------------------------------
; Extracted English Dialogue & Keyword Strings (Bank 6 / Bank 10 / Bank 15 DTE)
; ---------------------------------------------------------------------------
INCLUDE "dialogue_m3.inc"

; Action Menu & Ask Header (encoded in menu_blue tile IDs)
NEWCHARMAP town_blue
CHARMAP " ", TILE_BLUE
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
CHARMAP ":", TILE_COLON

SETCHARMAP town_blue
ActionMenuLines:
    db "  Talk            "
    db "  Ask             "
    db "  Leave           "

AskHeaderLine:
    db "Ask Keyword:      "

SECTION "TownScratchWRAM", WRAM0
wTmpSprX:          db
wTmpSprY:          db
wTmpTownMeta:      db
wTownDlgPagesLeft:: db
wTownDlgNextPtr::   dw
