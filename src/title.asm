; Final Fantasy II GBC - Title Screen (Bank 1)
; Renders the 160x144 (20x18 tiles) FF2 Title Screen using extracted NES Bank 9 assets.

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "TitleScreen", ROMX, BANK[1]

; ---------------------------------------------------------------------------
; CGB Palettes for Title Screen
; ---------------------------------------------------------------------------
TitleBGPalettes:
    ; Palette 0 (BGPAL_MENU): Classic FF2 blue window + white text
    RGB555  0,  0,  0 ; 0: Black (outside window)
    RGB555 16, 20, 26 ; 1: Silver-blue window trim
    RGB555  0,  4, 20 ; 2: FF2 Royal Blue interior
    RGB555 31, 31, 31 ; 3: Crisp White text & border highlight

    ; Palette 1 (BGPAL_TITLE_TXT): Black bg + gold/white accent text
    RGB555  0,  0,  0 ; 0: Black
    RGB555 20, 14,  4 ; 1: Warm Gold
    RGB555  0,  0,  0 ; 2: Black (replaces blue fill on black bg)
    RGB555 31, 28, 16 ; 3: Light Gold

    ; Palette 2 (BGPAL_LOGO): Serif Title Logo (Bank 9 serif uses color 2=bg, color 1=glyph)
    RGB555  0,  0,  0 ; 0: Black
    RGB555 31, 29, 16 ; 1: Bright Gold/White serif letters
    RGB555  0,  0,  0 ; 2: Black bg
    RGB555 28,  6,  6 ; 3: Crimson accent

    ; Palette 3 (BGPAL_SUBTITLE): Black bg + cool silver footer text
    RGB555  0,  0,  0 ; 0: Black
    RGB555 12, 16, 24 ; 1: Steel Blue
    RGB555  0,  0,  0 ; 2: Black
    RGB555 22, 24, 28 ; 3: Silver

TitleOBJPalettes:
    ; OBJ Palette 0 (OBJPAL_CURSOR): Transparent + dark outline + white pointer
    RGB555  0,  0,  0 ; 0: Transparent
    RGB555  2,  2,  6 ; 1: Dark outline
    RGB555 24, 24, 28 ; 2: Light gray
    RGB555 31, 31, 31 ; 3: Bright White

; ---------------------------------------------------------------------------
; TitleScreenInit
; ---------------------------------------------------------------------------
TitleScreenInit::
    call WaitVBlankPoll
    xor a
    ldh [rLCDC], a

    ; Reset cursor & confirmation state
    xor a
    ld [wTitleCursor], a
    ld [wTitleConfirmed], a

    ; Load CGB palettes
    ld hl, TitleBGPalettes
    ld b, 32
    xor a
    call LoadBGPalettes

    ld hl, TitleOBJPalettes
    ld b, 8
    xor a
    call LoadOBJPalettes

    ; Select VRAM Bank 0 for tile data & tile map
    xor a
    ldh [rVBK], a

    ; Load Menu Font + Window Borders to $8000 (tiles $00..$56)
    ld a, BANK(MenuFontTiles)
    ld hl, MenuFontTiles
    ld de, _VRAM8000
    ld bc, MenuFontTilesEnd - MenuFontTiles
    call CopyFromBankToVRAM

    ; Load Title Serif Font to $8600 (tiles $60..$82)
    ld a, BANK(TitleSerifTiles)
    ld hl, TitleSerifTiles
    ld de, _VRAM8000 + (TILE_SERIF_BASE * 16)
    ld bc, TitleSerifTilesEnd - TitleSerifTiles
    call CopyFromBankToVRAM

    ; Load Title Italic Logo to $8900 (tiles $90..$AF)
    ld a, BANK(TitleLogoTiles)
    ld hl, TitleLogoTiles
    ld de, _VRAM8000 + (TILE_LOGO_BASE * 16)
    ld bc, TitleLogoTilesEnd - TitleLogoTiles
    call CopyFromBankToVRAM

    ; Load Cursor OBJ tile to $8B00 (tile $B0)
    ld a, BANK(CursorTile)
    ld hl, CursorTile
    ld de, _VRAM8000 + (TILE_CURSOR * 16)
    ld bc, CursorTileEnd - CursorTile
    call CopyFromBankToVRAM

    ; Clear BG Tilemap ($9800-$9BFF) in VRAM Bank 0
    xor a
    ldh [rVBK], a
    ld hl, _SCRN0
    ld bc, $0400
    call MemClear

    ; Clear BG Attributes ($9800-$9BFF) in VRAM Bank 1
    ld a, 1
    ldh [rVBK], a
    ld hl, _SCRN0
    ld bc, $0400
    call MemClear

    ; --- Draw Title Screen onto $9800 (20x18 visible tiles) ---
    ; Row 2: "FINAL FANTASY" in extracted NES Bank 9 Serif Font (13 tiles, col 3..15)
    ld hl, _SCRN0 + (2 * 32) + 3
    ld de, StrFinalFantasySerif
    ld b, BGPAL_LOGO
    call DrawTileString

    ; Row 4: "-- II --" in Serif/Title palette (centered at col 6..13)
    ld hl, _SCRN0 + (4 * 32) + 6
    ld de, StrRomanTwo
    ld b, BGPAL_TITLE_TXT
    call DrawTileString

    ; Row 6: "GBC EDITION" subtitle (centered at col 4..14)
    ld hl, _SCRN0 + (6 * 32) + 4
    ld de, StrSubtitle
    ld b, BGPAL_SUBTITLE
    call DrawTileString

    ; Rows 8..13, Cols 4..15 (12x6): Classic FF2 Blue Rounded Window
    ld hl, _SCRN0 + (8 * 32) + 4
    ld b, 12 ; width
    ld c, 6  ; height
    call DrawBlueWindow

    ; Menu items inside window:
    ; Row 10, Col 7: "New Game"
    ld hl, _SCRN0 + (10 * 32) + 7
    ld de, StrNewGame
    ld b, BGPAL_MENU
    call DrawTileString

    ; Row 11, Col 7: "Continue"
    ld hl, _SCRN0 + (11 * 32) + 7
    ld de, StrContinue
    ld b, BGPAL_MENU
    call DrawTileString

    ; Footer Row 15: "1988 SQUARE" (col 4..14)
    ld hl, _SCRN0 + (15 * 32) + 4
    ld de, StrCopyright
    ld b, BGPAL_SUBTITLE
    call DrawTileString

    ; Footer Row 16: "RESTORED V1.0D" (col 3..16)
    ld hl, _SCRN0 + (16 * 32) + 3
    ld de, StrVersion
    ld b, BGPAL_SUBTITLE
    call DrawTileString

    ; Back to VRAM Bank 0
    xor a
    ldh [rVBK], a

    ; Place initial cursor sprite in OAM shadow buffer
    call UpdateTitleCursorSprite

    ; Turn LCD ON: BG ON, OBJ ON, BG tile data at $8000, BG map at $9800
    ld a, LCDCF_ON | LCDCF_BG8000 | LCDCF_BG9800 | LCDCF_OBJ8 | LCDCF_OBJON | LCDCF_BGON
    ldh [rLCDC], a

    ; Start Title Screen Prelude BGM
    ld a, BGM_TITLE
    jp PlayBGM

; ---------------------------------------------------------------------------
; TitleScreenUpdate - called once per frame in STATE_TITLE
; ---------------------------------------------------------------------------
TitleScreenUpdate::
    ld a, [wJoypadPressed]
    ld b, a

    ; Up / Down / Select toggles between New Game (0) and Continue (1)
    and PADF_UP | PADF_DOWN | PADF_SELECT
    jr z, .checkConfirm
    ld a, [wTitleCursor]
    xor 1
    ld [wTitleCursor], a
    ld a, SFX_CURSOR
    call PlaySFX

.checkConfirm:
    ld a, b
    and PADF_A | PADF_START
    jr z, .updateSprite

    ; Confirm selection!
    ld a, [wTitleCursor]
    or a
    jr nz, .contSelect
    ; New Game -> route through authentic 4-character P2 Naming Screen!
    ld a, 1
    ld [wTitleConfirmed], a
    ld [wNamingNeedInit], a
    ld a, STATE_NAMING
    ld [wGameState], a
    ret

.contSelect:
    ld a, 2
    ld [wTitleConfirmed], a
    ld [wGameState], a
    ; Attempt to load battery SRAM save!
    call LoadGameFromSRAM
    or a
    jr z, .noSaveFound
    ; Valid save loaded! Jump straight into Overworld at saved coords!
    ld a, STATE_OVERWORLD
    ld [wGameState], a
    ld a, 1
    ld [wOwNeedInit], a
    ret

.noSaveFound:
    ; Draw "NO SAVE DATA" banner on row 14
    ld hl, _SCRN0 + (14 * 32) + 3
    ld de, StrStartContinue
    ld b, BGPAL_TITLE_TXT
    call DrawTileString
    ; Hide cursor sprite
    xor a
    ld [wOAMBuffer], a
    ret

.updateSprite:
    call UpdateTitleCursorSprite
    ret

; ---------------------------------------------------------------------------
; TitlePostSelectUpdate - waits in confirmed state (B returns to Title)
; ---------------------------------------------------------------------------
TitlePostSelectUpdate::
    ld a, [wJoypadPressed]
    and PADF_B
    ret z
    xor a
    ld [wGameState], a
    ld [wTitleConfirmed], a
    ; Clear row 14 confirmation banner
    ld hl, _SCRN0 + (14 * 32) + 3
    ld de, StrBlank14
    ld b, BGPAL_TITLE_TXT
    call DrawTileString
    call UpdateTitleCursorSprite
    ret

; ---------------------------------------------------------------------------
; UpdateTitleCursorSprite - positions OAM sprite 0 next to New Game / Continue
; ---------------------------------------------------------------------------
UpdateTitleCursorSprite:
    ; Row 10 = Y 80 (+16 OAM offset = 96), Row 11 = Y 88 (+16 = 104)
    ld a, [wTitleCursor]
    or a
    ld a, 96
    jr z, .setY
    ld a, 104
.setY:
    ld [wOAMBuffer + 0], a ; Y

    ; Subtle 1-px horizontal bob every 16 frames (col 5.5 -> X = 44 + 8 = 52)
    ld a, [wFrameCounter]
    bit 4, a
    ld a, 54
    jr z, .setX
    ld a, 56
.setX:
    ld [wOAMBuffer + 1], a ; X
    ld a, TILE_CURSOR
    ld [wOAMBuffer + 2], a ; Tile ID
    ld a, OBJPAL_CURSOR
    ld [wOAMBuffer + 3], a ; CGB Attr (OBJ palette 0)
    ret

; ---------------------------------------------------------------------------
; DrawTileString - writes $FF-terminated tile ID string to VRAM
;   HL = BG map dest ($9800..), DE = string ptr, B = CGB BG palette index
; ---------------------------------------------------------------------------
DrawTileString:
.loop:
    ld a, [de]
    cp $FF
    ret z
    inc de

    ; Write tile index in VRAM Bank 0
    push af
    xor a
    ldh [rVBK], a
    pop af
    ld [hl], a

    ; Write CGB palette attribute in VRAM Bank 1
    ld a, 1
    ldh [rVBK], a
    ld a, b
    ld [hl+], a
    jr .loop

; ---------------------------------------------------------------------------
; DrawBlueWindow - draws classic FF2 rounded window (B = width, C = height, HL = top-left)
; ---------------------------------------------------------------------------
DrawBlueWindow:
    ; Save width in D, height in E
    ld d, b
    ld e, c

    ; Top row: TL, (width-2)xT, TR
    push hl
    ld a, TILE_WIN_TL
    call PutMenuTile
    ld b, d
    dec b
    dec b
.topLoop:
    ld a, TILE_WIN_T
    call PutMenuTile
    dec b
    jr nz, .topLoop
    ld a, TILE_WIN_TR
    call PutMenuTile
    pop hl

    ; Advance HL by 32 (1 tilemap row)
    ld bc, 32
    add hl, bc

    ; Middle rows: (height - 2) rows of L, (width-2)xBLUE, R
    dec e
    dec e
.midRowLoop:
    push hl
    ld a, TILE_WIN_L
    call PutMenuTile
    ld b, d
    dec b
    dec b
.midColLoop:
    ld a, TILE_BLUE
    call PutMenuTile
    dec b
    jr nz, .midColLoop
    ld a, TILE_WIN_R
    call PutMenuTile
    pop hl
    ld bc, 32
    add hl, bc
    dec e
    jr nz, .midRowLoop

    ; Bottom row: BL, (width-2)xB, BR
    ld a, TILE_WIN_BL
    call PutMenuTile
    ld b, d
    dec b
    dec b
.botLoop:
    ld a, TILE_WIN_B
    call PutMenuTile
    dec b
    jr nz, .botLoop
    ld a, TILE_WIN_BR
    call PutMenuTile
    ret

; Helper: write tile A with BGPAL_MENU at [HL++]
PutMenuTile:
    push af
    xor a
    ldh [rVBK], a
    pop af
    ld [hl], a
    ld a, 1
    ldh [rVBK], a
    ld a, BGPAL_MENU
    ld [hl+], a
    ret

; ---------------------------------------------------------------------------
; Encoded Tile Strings ($FF terminated) using RGBDS CHARMAP (zero warnings)
; ---------------------------------------------------------------------------
NEWCHARMAP menu_black
CHARMAP " ", TILE_BLACK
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
CHARMAP "'", TILE_APOS
CHARMAP ",", TILE_COMMA
CHARMAP ".", TILE_PERIOD
CHARMAP ":", TILE_COLON
CHARMAP "-", TILE_DASH
CHARMAP "!", TILE_EXCL
CHARMAP "?", TILE_QUEST
CHARMAP "%", TILE_PCT

NEWCHARMAP menu_blue, menu_black
CHARMAP " ", TILE_BLUE

; Serif font mapping: $60=' ', $61='A' .. $7A='Z'
StrFinalFantasySerif:
    db $66, $69, $6E, $61, $6C, $60 ; "FINAL "
    db $66, $61, $6E, $74, $61, $73, $79 ; "FANTASY"
    db $FF

SETCHARMAP menu_black
StrRomanTwo:      db "-- II --", $FF
StrSubtitle:      db "GBC EDITION", $FF
StrCopyright:     db "1988 SQUARE", $FF
StrVersion:       db "RESTORED V1.0D", $FF
StrStartNewGame:  db "NEW GAME READY", $FF
StrStartContinue: db "CONTINUE READY", $FF
StrBlank14:       db "              ", $FF

SETCHARMAP menu_blue
StrNewGame:       db "New Game", $FF
StrContinue:      db "Continue", $FF

