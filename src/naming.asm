; Final Fantasy II GBC - P2 4-Character Naming Screen (Bank 19, STATE_NAMING = 10)
; Allows naming all 4 party characters (up to 6 chars each), storing null-terminated
; Menu Font tile IDs into wPartyNames (4 x 8 bytes) and showing live names on screen.

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "NamingScreenEngine", ROMX, BANK[19]

NEWCHARMAP nmfont
CHARMAP " ", $01
CHARMAP "0", $10
CHARMAP "1", $11
CHARMAP "2", $12
CHARMAP "3", $13
CHARMAP "4", $14
CHARMAP "5", $15
CHARMAP "6", $16
CHARMAP "7", $17
CHARMAP "8", $18
CHARMAP "9", $19
CHARMAP "A", $1A
CHARMAP "B", $1B
CHARMAP "C", $1C
CHARMAP "D", $1D
CHARMAP "E", $1E
CHARMAP "F", $1F
CHARMAP "G", $20
CHARMAP "H", $21
CHARMAP "I", $22
CHARMAP "J", $23
CHARMAP "K", $24
CHARMAP "L", $25
CHARMAP "M", $26
CHARMAP "N", $27
CHARMAP "O", $28
CHARMAP "P", $29
CHARMAP "Q", $2A
CHARMAP "R", $2B
CHARMAP "S", $2C
CHARMAP "T", $2D
CHARMAP "U", $2E
CHARMAP "V", $2F
CHARMAP "W", $30
CHARMAP "X", $31
CHARMAP "Y", $32
CHARMAP "Z", $33
CHARMAP "a", $34
CHARMAP "b", $35
CHARMAP "c", $36
CHARMAP "d", $37
CHARMAP "e", $38
CHARMAP "f", $39
CHARMAP "g", $3A
CHARMAP "h", $3B
CHARMAP "i", $3C
CHARMAP "j", $3D
CHARMAP "k", $3E
CHARMAP "l", $3F
CHARMAP "m", $40
CHARMAP "n", $41
CHARMAP "o", $42
CHARMAP "p", $43
CHARMAP "q", $44
CHARMAP "r", $45
CHARMAP "s", $46
CHARMAP "t", $47
CHARMAP "u", $48
CHARMAP "v", $49
CHARMAP "w", $4A
CHARMAP "x", $4B
CHARMAP "y", $4C
CHARMAP "z", $4D
CHARMAP ":", $51
CHARMAP "-", $52
SETCHARMAP nmfont

NamingBGPal:
    ; BGPAL 0: Classic FF2 Blue Menu Window
    RGB555  0,  0,  0
    RGB555 16, 20, 26
    RGB555  0,  4, 20
    RGB555 31, 31, 31

NamingOBJPal:
    ; OBJPAL 0: Gold cursor
    RGB555  0,  0,  0
    RGB555  4,  2,  0
    RGB555 31, 26,  4
    RGB555 31, 31, 31

; 9 cols x 6 rows = 54 entries (0..25='A'..'Z', 26..51='a'..'z', 52=DEL($FE), 53=END($FF))
NamingGridTable:
    db "ABCDEFGHI"
    db "JKLMNOPQR"
    db "STUVWXYZ "
    db "abcdefghi"
    db "jklmnopqr"
    db "stuvwxyz", $FF ; row 5 col 8 = END ($FF)

; ---------------------------------------------------------------------------
; NamingInit - initializes 4-character naming screen
; ---------------------------------------------------------------------------
NamingInit::
    call WaitVBlankPoll
    xor a
    ldh [rLCDC], a
    ld [wScrollX], a
    ldh [rSCX], a
    ld [wScrollY], a
    ldh [rSCY], a
    ld [wStripCount], a
    ld a, 144
    ld [wWinY], a
    ldh [rWY], a

    xor a
    ld [wNmCharIdx], a ; 0..3
    ld [wNmCurX], a    ; 0..8
    ld [wNmCurY], a    ; 0..5

    ; Clear OAM
    ld hl, wOAMBuffer
    ld bc, 160
    call MemClear

    ; Load Palettes
    ld hl, NamingBGPal
    ld b, 8
    xor a
    call LoadBGPalettes
    ld hl, NamingOBJPal
    ld b, 8
    xor a
    call LoadOBJPalettes

    ; Load MenuFontTiles -> VBK 0 $8000 and CursorTile -> VBK 0 $8B00 (tile $B0)
    xor a
    ldh [rVBK], a
    ld a, BANK(MenuFontTiles)
    ld hl, MenuFontTiles
    ld de, _VRAM8000
    ld bc, MenuFontTilesEnd - MenuFontTiles
    call CopyFromBankToVRAM
    ld a, BANK(CursorTile)
    ld hl, CursorTile
    ld de, _VRAM8000 + (TILE_CURSOR * 16)
    ld bc, 16
    call CopyFromBankToVRAM

    ; Clear _SCRN0 ($9800) to blue fill + BGPAL 0
    ld hl, _SCRN0
    ld bc, 32 * 18
    ld a, TILE_BLUE
.clrBg:
    ld [hl+], a
    dec bc
    ld a, b
    or c
    ld a, TILE_BLUE
    jr nz, .clrBg

    ld a, 1
    ldh [rVBK], a
    ld hl, _SCRN0
    ld bc, 32 * 18
    call MemClear
    xor a
    ldh [rVBK], a

    ; Draw Top Box (rows 0..4) and Grid Box (rows 5..17)
    ld hl, _SCRN0
    ld b, 5
    call DrawBoxRows
    ld hl, _SCRN0 + 32 * 5
    ld b, 13
    call DrawBoxRows

    ; Draw static character grid (6 rows at screen rows 7, 8, 9, 11, 12, 13, cols 2,4..18)
    call DrawNamingGrid

    ; Prepare character 0 name buffer (cleared so player types fresh, or keeps existing)
    call InitCurrentCharLen
    call RedrawNamingHeaderAndName
    call UpdateNamingCursorOAM

    ld a, LCDCF_ON | LCDCF_BG8000 | LCDCF_BG9800 | LCDCF_OBJ8 | LCDCF_OBJON | LCDCF_BGON
    ldh [rLCDC], a
    ld a, BGM_TITLE
    jp PlayBGM

; Draw a 20-col blue bordered box starting at HL with height B rows
DrawBoxRows:
    push bc
    ld a, TILE_WIN_TL
    ld [hl+], a
    ld c, 18
    ld a, TILE_WIN_T
.top:
    ld [hl+], a
    dec c
    jr nz, .top
    ld a, TILE_WIN_TR
    ld [hl], a
    ld bc, 13
    add hl, bc
    pop bc
    dec b
    dec b
.mid:
    push bc
    ld a, TILE_WIN_L
    ld [hl+], a
    ld c, 18
    ld a, TILE_BLUE
.mf:
    ld [hl+], a
    dec c
    jr nz, .mf
    ld a, TILE_WIN_R
    ld [hl], a
    ld bc, 13
    add hl, bc
    pop bc
    dec b
    jr nz, .mid
    ld a, TILE_WIN_BL
    ld [hl+], a
    ld c, 18
    ld a, TILE_WIN_B
.bot:
    ld [hl+], a
    dec c
    jr nz, .bot
    ld a, TILE_WIN_BR
    ld [hl], a
    ret

DrawNamingGrid:
    ld hl, NamingGridTable
    ld c, 0 ; grid row 0..5
.rowLp:
    push bc
    ; Screen row = 7 + C for uppercase (0..2 -> rows 7,8,9), 8 + C for lowercase (3..5 -> rows 11,12,13)
    ld a, c
    cp 3
    jr c, .upperRow
    inc a ; clean 1-row visual gap separating A-Z from a-z!
.upperRow:
    add 7
    ; DE = _SCRN0 + row*32 + 2
    push hl
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, _SCRN0 + 2
    add hl, de
    ld d, h
    ld e, l
    pop hl

    ld b, 9 ; 9 cols spaced by 2
.colLp:
    ld a, [hl+]
    cp $FF
    jr nz, .putCh
    ; Leave row 13 col 8 blank; readable "END" is drawn on row 14 cols 15..17!
    ld a, TILE_BLUE
.putCh:
    ld [de], a
    inc de
    inc de
    dec b
    jr nz, .colLp

    pop bc
    inc c
    ld a, c
    cp 6
    jr nz, .rowLp

    ; Readable "END" option on row 14, cols 15..17
    ld a, $1E ; 'E'
    ld [_SCRN0 + 32 * 14 + 15], a
    ld a, $27 ; 'N'
    ld [_SCRN0 + 32 * 14 + 16], a
    ld a, $1D ; 'D'
    ld [_SCRN0 + 32 * 14 + 17], a

    ; Footer hint on row 16: "A:Add B:Del ST:OK"
    ld hl, StrNamingHint
    ld de, _SCRN0 + 32 * 16 + 1
.hLp:
    ld a, [hl+]
    or a
    ret z
    ld [de], a
    inc de
    jr .hLp

; Compute length of current character's name in wPartyNames[wNmCharIdx * 8]
InitCurrentCharLen:
    call GetCurNamePtr ; HL = &wPartyNames[wNmCharIdx * 8]
    ld b, 0
.lp:
    ld a, [hl+]
    or a
    jr z, .done
    inc b
    ld a, b
    cp 6
    jr nz, .lp
.done:
    ld a, b
    ld [wNmCurLen], a
    ret

GetCurNamePtr:
    ld a, [wNmCharIdx]
    add a
    add a
    add a ; *8
    ld hl, wPartyNames
    add l
    ld l, a
    ret nc
    inc h
    ret

RedrawNamingHeaderAndName:
    ; Only WaitVBlank if LCD is currently enabled (LCDC bit 7 == 1)
    ldh a, [rLCDC]
    bit 7, a
    call nz, WaitVBlank
    xor a
    ldh [rVBK], a
    ; Row 1: "NAME CHAR X/4"
    ld hl, StrNameCharHdr
    ld de, _SCRN0 + 32 * 1 + 2
.hLp:
    ld a, [hl+]
    or a
    jr z, .hNum
    ld [de], a
    inc de
    jr .hLp
.hNum:
    ld a, [wNmCharIdx]
    add TILE_0 + 1 ; '1'..'4'
    ld [_SCRN0 + 32 * 1 + 12], a

    ; Row 3: Live current name (6 slots, '-' for empty)
    call GetCurNamePtr
    ld de, _SCRN0 + 32 * 3 + 6
    ld b, 6
.nLp:
    ld a, [hl+]
    or a
    jr nz, .putL
    ld a, TILE_DASH
.putL:
    ld [de], a
    inc de
    dec b
    jr nz, .nLp
    ret

UpdateNamingCursorOAM:
    ; Special case: (col 8, row 5) = readable "END" on row 14 col 15..17!
    ld a, [wNmCurY]
    cp 5
    jr nz, .normalCur
    ld a, [wNmCurX]
    cp 8
    jr nz, .normalCur
    ld d, 14 * 8 + 8  ; col 14 -> points directly at "END"
    ld e, 14 * 8 + 16 ; row 14
    jr .writeCur
.normalCur:
    ; Screen X = 16 + curX*16
    ld a, [wNmCurX]
    swap a
    and $F0
    add 16
    ld d, a
    ; Screen Y = (7 + rowOffset)*8 + 16 (with +1 row gap for lowercase rows 3..5)
    ld a, [wNmCurY]
    cp 3
    jr c, .uRowY
    inc a
.uRowY:
    add a
    add a
    add a
    add 72
    ld e, a
.writeCur:
    ld hl, wOAMBuffer
    ld a, e
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, TILE_CURSOR
    ld [hl+], a
    xor a ; VBK 0, OBJPAL 0
    ld [hl], a
    ret

; ---------------------------------------------------------------------------
; NamingUpdate - handles D-pad grid navigation, A (add/END), B (del), START (next)
; ---------------------------------------------------------------------------
NamingUpdate::
    ld a, [wJoypadPressed]
    or a
    ret z

    bit 6, a ; Up
    jr nz, .up
    bit 7, a ; Down
    jr nz, .down
    bit 5, a ; Left
    jr nz, .left
    bit 4, a ; Right
    jr nz, .right
    bit 1, a ; B = Delete
    jp nz, .delChar
    bit 3, a ; START = Confirm character
    jp nz, .confirmChar
    bit 0, a ; A = Add char or END
    jp nz, .pressA
    ret

.up:
    ld a, [wNmCurY]
    or a
    jr nz, .upDec
    ld a, 5
    jr .setY
.upDec:
    dec a
.setY:
    ld [wNmCurY], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp UpdateNamingCursorOAM

.down:
    ld a, [wNmCurY]
    inc a
    cp 6
    jr c, .setY
    xor a
    jr .setY

.left:
    ld a, [wNmCurX]
    or a
    jr nz, .ltDec
    ld a, 8
    jr .setX
.ltDec:
    dec a
.setX:
    ld [wNmCurX], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp UpdateNamingCursorOAM

.right:
    ld a, [wNmCurX]
    inc a
    cp 9
    jr c, .setX
    xor a
    jr .setX

.pressA:
    ; Look up NamingGridTable[wNmCurY * 9 + wNmCurX]
    ld a, [wNmCurY]
    ld b, a
    add a
    add a
    add a ; *8
    add b ; *9
    ld b, a
    ld a, [wNmCurX]
    add b
    ld hl, NamingGridTable
    add l
    ld l, a
    jr nc, .gNc
    inc h
.gNc:
    ld a, [hl]
    cp $FF ; END cell
    jr z, .confirmChar

    ; Append tile A if wNmCurLen < 6
    ld b, a
    ld a, [wNmCurLen]
    cp 6
    ret nc
    ld c, a
    inc a
    ld [wNmCurLen], a
    call GetCurNamePtr
    ld a, l
    add c
    ld l, a
    jr nc, .aNc
    inc h
.aNc:
    ld [hl], b
    inc hl
    xor a
    ld [hl], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RedrawNamingHeaderAndName

.delChar:
    ld a, [wNmCurLen]
    or a
    ret z
    dec a
    ld [wNmCurLen], a
    ld c, a
    call GetCurNamePtr
    ld a, l
    add c
    ld l, a
    jr nc, .dNc
    inc h
.dNc:
    xor a
    ld [hl], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RedrawNamingHeaderAndName

.confirmChar:
    ld a, SFX_CONFIRM
    call PlaySFX
    xor a
    ld [wJoypadPressed], a ; Prevent A/START edge from leaking into next character
    ld a, [wNmCharIdx]
    inc a
    cp 4
    jr z, .allDone
    ld [wNmCharIdx], a
    call InitCurrentCharLen
    call RedrawNamingHeaderAndName
    jp UpdateNamingCursorOAM

.allDone:
    ; Release mode (wDebugMode == 0): authentic NES FF2 opening -> 4 Black Knights battle!
    ld a, [wDebugMode]
    or a
    jr nz, .debugOw
    ld a, 1 ; EV_INTRO_BK (4 Black Knights unwinnable battle)
    call P7DispatchCmd
    ld a, SCENE_BK_INTRO
    ld [wP7SceneId], a
    ld a, 1
    ld [wP7SceneNeedInit], a
    ld a, STATE_P7_SCENE
    ld [wGameState], a
    ret
.debugOw:
    ld a, 1
    ld [wOwNeedInit], a
    ld a, STATE_OVERWORLD
    ld [wGameState], a
    ret

StrNameCharHdr: db "NAME CHAR 1 OF 4", 0
StrNamingHint:  db "A:Add B:Del ST:OK", 0

SECTION "NamingWRAMScratch", WRAM0
wNmCharIdx::    db ; 0..3
wNmCurX::       db ; 0..8
wNmCurY::       db ; 0..5
wNmCurLen::     db ; 0..6
