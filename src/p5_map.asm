; Final Fantasy II GBC - P5 B+SELECT World Map Screen (Bank 26, STATE_WORLDMAP = 13)
; Renders a 16x12 (128x96 px) downsampled map of FF2's real 256x256 overworld with
; color-coded Ocean/Plains/Mountain/Town tiles, live player marker OBJ, and location name.

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "P5WorldMapUI", ROMX, BANK[26]

NEWCHARMAP wmfont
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
SETCHARMAP wmfont

WorldMapBGPal:
    ; BGPAL 0: Classic FF2 Blue Window
    RGB555  0,  0,  0
    RGB555 16, 20, 26
    RGB555  0,  4, 20
    RGB555 31, 31, 31
    ; BGPAL 1: Ocean (deep blue)
    RGB555  0,  0,  0
    RGB555  2,  8, 22
    RGB555  3, 12, 26
    RGB555 10, 18, 30
    ; BGPAL 2: Plains / Grass (lush green)
    RGB555  0,  0,  0
    RGB555  4, 16,  4
    RGB555  8, 24,  6
    RGB555 16, 28, 10
    ; BGPAL 3: Mountains (brown/tan)
    RGB555  0,  0,  0
    RGB555 12,  8,  4
    RGB555 18, 12,  6
    RGB555 24, 18, 10
    ; BGPAL 4: Towns / Landmarks (bright gold)
    RGB555  0,  0,  0
    RGB555 26, 20,  2
    RGB555 31, 28,  6
    RGB555 31, 31, 20

WorldMapOBJPal:
    ; OBJPAL 0: Bright red/white player marker
    RGB555  0,  0,  0
    RGB555 31,  4,  4
    RGB555 31, 26,  4
    RGB555 31, 31, 31

; ---------------------------------------------------------------------------
; WorldMapInit - renders 16x12 real FF2 world map + player marker + region name
; ---------------------------------------------------------------------------
WorldMapInit::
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

    ld hl, wOAMBuffer
    ld bc, 160
    call MemClear

    ld hl, WorldMapBGPal
    ld b, 40 ; 5 BG palettes
    xor a
    call LoadBGPalettes
    ld hl, WorldMapOBJPal
    ld b, 8
    xor a
    call LoadOBJPalettes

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

    ; Draw outer FF2 Blue Window frame (20x18)
    call DrawWMFrame

    ; Title on row 1: "WORLD MAP"
    ld hl, StrWMTitle
    ld de, _SCRN0 + 32 * 1 + 5
    call WriteWMStr

    ; Render 16x12 downsampled real FF2 world map at rows 2..13, cols 2..17
    ld hl, P5WorldMapData
    ld b, 0 ; row 0..11
.rLp:
    push bc
    ld a, b
    add 2 ; screen row 2..13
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
    ld e, l ; DE = VRAM dest row start

    ; Recompute src ptr = P5WorldMapData + b * 16
    ld a, b
    swap a
    ld l, a
    and $0F
    ld h, a
    ld a, l
    and $F0
    ld l, a
    ld bc, P5WorldMapData
    add hl, bc

    ld c, 16
.cLp:
    ld a, [hl+] ; 0=Ocean, 1=Plains, 2=Mountain, 3=Town
    inc a       ; BGPAL 1..4
    ld b, a
    xor a
    ldh [rVBK], a
    ld a, TILE_BLUE ; solid color-index-2 tile colored by BGPAL 1..4!
    ld [de], a
    ld a, 1
    ldh [rVBK], a
    ld a, b
    ld [de], a
    inc de
    dec c
    jr nz, .cLp
    xor a
    ldh [rVBK], a

    pop bc
    inc b
    ld a, b
    cp 12
    jr nz, .rLp

    ; Draw region / nearest location name on row 15!
    call DrawWMRegionName

    ; Place Player Marker OBJ at exact scaled coordinates!
    ; Map occupies X = 16..144 (128 px for 256 tiles -> x/2), Y = 16..112 (96 px for 256 tiles -> y*3/8)
    ; OAM X = 8 + 16 + (wPlayerX >> 1) = 24 + (wPlayerX >> 1)
    ld a, [wPlayerX]
    srl a
    add 24
    ld [wWMMarkerX], a
    ld d, a

    ; OAM Y = 16 + 16 + ((wPlayerY * 3) >> 3) = 32 + (y>>2) + (y>>3)
    ld a, [wPlayerY]
    srl a
    srl a ; y >> 2
    ld b, a
    srl a ; y >> 3
    add b ; (y * 3) >> 3 (0..95)
    add 32
    ld [wWMMarkerY], a
    ld e, a

    ld hl, wOAMBuffer
    ld a, e
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, TILE_CURSOR
    ld [hl+], a
    xor a
    ld [hl], a

    ld a, LCDCF_ON | LCDCF_BG8000 | LCDCF_BG9800 | LCDCF_OBJ8 | LCDCF_OBJON | LCDCF_BGON
    ldh [rLCDC], a
    ret

; ---------------------------------------------------------------------------
; WorldMapUpdate - B or SELECT closes cleanly back to Overworld
; ---------------------------------------------------------------------------
WorldMapUpdate::
    ld a, [wJoypadPressed]
    and PADF_B | PADF_SELECT
    ret z
    ld a, SFX_CONFIRM
    call PlaySFX
    ld a, 1
    ld [wOwNeedInit], a
    ld a, STATE_OVERWORLD
    ld [wGameState], a
    ret

DrawWMRegionName:
    ; Pick authentic FF2 region name from (wPlayerX, wPlayerY)
    ld a, [wPlayerY]
    cp 70
    jr c, .regNorth
    cp 150
    jr c, .regCentral
    ld hl, StrRegSouth
    jr .put
.regNorth:
    ld hl, StrRegNorth
    jr .put
.regCentral:
    ld a, [wPlayerX]
    cp 120
    jr c, .regAltair
    ld hl, StrRegPoft
    jr .put
.regAltair:
    ld hl, StrRegAltair
.put:
    ld de, _SCRN0 + 32 * 15 + 2
    jp WriteWMStr

DrawWMFrame:
    xor a
    ldh [rVBK], a
    ld hl, _SCRN0
    ld a, TILE_WIN_TL
    ld [hl+], a
    ld b, 18
    ld a, TILE_WIN_T
.t:
    ld [hl+], a
    dec b
    jr nz, .t
    ld a, TILE_WIN_TR
    ld [hl], a
    ld bc, 13
    add hl, bc
    ld c, 16
.mid:
    ld a, TILE_WIN_L
    ld [hl+], a
    ld b, 18
    ld a, TILE_BLUE
.m:
    ld [hl+], a
    dec b
    jr nz, .m
    ld a, TILE_WIN_R
    ld [hl], a
    ld de, 13
    add hl, de
    dec c
    jr nz, .mid
    ld a, TILE_WIN_BL
    ld [hl+], a
    ld b, 18
    ld a, TILE_WIN_B
.bot:
    ld [hl+], a
    dec b
    jr nz, .bot
    ld a, TILE_WIN_BR
    ld [hl], a
    ld a, 1
    ldh [rVBK], a
    ld hl, _SCRN0
    ld bc, 32 * 18
    call MemClear
    xor a
    ldh [rVBK], a
    ret

WriteWMStr:
    ld a, [hl+]
    or a
    ret z
    ld [de], a
    inc de
    jr WriteWMStr

StrWMTitle:     db "WORLD MAP", 0
StrRegAltair:   db "ALTAIR - FYNN", 0
StrRegNorth:    db "SEMITT - SALAMAND", 0
StrRegPoft:     db "PALOOM - POFT", 0
StrRegSouth:    db "KASHUAN - MYSIDIA", 0

P5WorldMapData: INCBIN "p5_worldmap.bin" ; 16x12 = 192 B downsampled real FF2 overworld

SECTION "P5WorldMapWRAM", WRAM0
wWMMarkerX::    db
wWMMarkerY::    db
