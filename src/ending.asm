; Final Fantasy II GBC - Ending & Credits Screen (Bank 13)
; Triggered after defeating The Emperor in Pandaemonium.
; Displays classic FF2 epilogue & credits over Prelude reprise; Start/A returns to Title.

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "EndingScreen", ROMX, BANK[13]

EndingBGPalettes:
    ; Pal 0: Classic FF2 Blue Window + White Text
    RGB555  0,  0,  0
    RGB555 16, 20, 26
    RGB555  0,  4, 20
    RGB555 31, 31, 31

    ; Pal 1: Gold Banner on Black
    RGB555  0,  0,  0
    RGB555 20, 14,  4
    RGB555  0,  0,  0
    RGB555 31, 28, 14

    ; Pal 2: Serif Title Logo (color 1 = gold, color 2 = black)
    RGB555  0,  0,  0
    RGB555 31, 29, 16
    RGB555  0,  0,  0
    RGB555 28,  6,  6

    ; Pal 3: Silver Footer
    RGB555  0,  0,  0
    RGB555 12, 16, 24
    RGB555  0,  0,  0
    RGB555 24, 26, 30

EndingInit::
    call WaitVBlankPoll
    xor a
    ldh [rLCDC], a

    xor a
    ld [wScrollX], a
    ld [wScrollY], a
    ldh [rSCX], a
    ldh [rSCY], a
    ld a, 144
    ld [wWinY], a
    ldh [rWY], a

    ld hl, wOAMBuffer
    ld bc, 160
    call MemClear

    ld hl, EndingBGPalettes
    ld b, 32
    xor a
    call LoadBGPalettes

    ; Load Menu Font ($8000) & Title Serif Font ($8600) into VRAM Bank 0
    xor a
    ldh [rVBK], a
    ld a, BANK(MenuFontTiles)
    ld hl, MenuFontTiles
    ld de, _VRAM8000
    ld bc, MenuFontTilesEnd - MenuFontTiles
    call CopyFromBankToVRAM

    ld a, BANK(TitleSerifTiles)
    ld hl, TitleSerifTiles
    ld de, _VRAM8000 + (TILE_SERIF_BASE * 16)
    ld bc, TitleSerifTilesEnd - TitleSerifTiles
    call CopyFromBankToVRAM

    ; Clear _SCRN0 in both VRAM banks
    xor a
    ldh [rVBK], a
    ld hl, _SCRN0
    ld bc, $0400
    call MemClear
    ld a, 1
    ldh [rVBK], a
    ld hl, _SCRN0
    ld bc, $0400
    call MemClear
    xor a
    ldh [rVBK], a

    ; Row 1: "FINAL FANTASY" in Bank 9 Serif Font (Pal 2)
    ld hl, _SCRN0 + (1 * 32) + 3
    ld de, StrEndSerif
    ld b, 2
    call DrawEndStr

    ; Row 3: "THE EMPEROR FALLS!" (Pal 1 Gold)
    ld hl, _SCRN0 + (3 * 32) + 1
    ld de, StrEndLine1
    ld b, 1
    call DrawEndStr

    ; Rows 5..12: Classic FF2 Blue Epilogue & Credits Box (20x8)
    ld hl, _SCRN0 + (5 * 32)
    ld b, 20
    ld c, 8
    call DrawEndBox

    ld hl, _SCRN0 + (6 * 32) + 1
    ld de, StrEndBox1
    ld b, 0
    call DrawEndStr
    ld hl, _SCRN0 + (7 * 32) + 1
    ld de, StrEndBox2
    ld b, 0
    call DrawEndStr
    ld hl, _SCRN0 + (9 * 32) + 1
    ld de, StrEndCast1
    ld b, 0
    call DrawEndStr
    ld hl, _SCRN0 + (10 * 32) + 1
    ld de, StrEndCast2
    ld b, 0
    call DrawEndStr
    ld hl, _SCRN0 + (11 * 32) + 1
    ld de, StrEndFin
    ld b, 0
    call DrawEndStr

    ; Row 14: "1988 SQUARE - GBC" (Pal 3 Silver)
    ld hl, _SCRN0 + (14 * 32) + 2
    ld de, StrEndFooter
    ld b, 3
    call DrawEndStr

    ; Row 16: "PRESS START" (Pal 1 Gold)
    ld hl, _SCRN0 + (16 * 32) + 4
    ld de, StrEndPrompt
    ld b, 1
    call DrawEndStr

    xor a
    ldh [rVBK], a

    ld a, LCDCF_ON | LCDCF_BG8000 | LCDCF_BG9800 | LCDCF_BGON
    ldh [rLCDC], a

    ; Multi-part NES Ending sequence (Bank 13 $9E0D indices $1B/$1C/$1D = Tracks 27->28->29).
    ; Track 27 (638 frames, $B8A0) -> Track 28 (128 frames, $B980) -> Track 29 (loops, $B9E1).
    ; Note: no direct LDA #$5B/$5C/$5D; STA $E0 trigger exists in NES PRG; durations come
    ; from max(ch_frames) in build/assets/p6_music_manifest.json.
    xor a
    ld [wEndingMusicPhase], a
    ld a, LOW(END_TRACK1_FRAMES)
    ld [wEndingMusicTimer], a
    ld a, HIGH(END_TRACK1_FRAMES)
    ld [wEndingMusicTimer + 1], a
    ld a, $80 | 27
    jp PlayBGM

EndingUpdate::
    ld a, [wJoypadPressed]
    and PADF_START | PADF_A
    jr z, .tickMusic
    ; Return cleanly to Title Screen via Bank 0 trampoline!
    jp ReturnToTitleScreen
.tickMusic:
    ld a, [wEndingMusicPhase]
    cp 2
    ret nc ; Track 29 (Credits / Epilogue) loops indefinitely
    ; Decrement 16-bit wEndingMusicTimer
    ld a, [wEndingMusicTimer]
    ld l, a
    ld a, [wEndingMusicTimer + 1]
    ld h, a
    dec hl
    ld a, l
    ld [wEndingMusicTimer], a
    ld a, h
    ld [wEndingMusicTimer + 1], a
    or l
    ret nz
    ; Timer hit zero: advance to next ending track
    ld a, [wEndingMusicPhase]
    or a
    jr nz, .toTrack29
    ; Phase 0 -> 1: Track 28 (Finale / Ending 2)
    ld a, 1
    ld [wEndingMusicPhase], a
    ld a, LOW(END_TRACK2_FRAMES)
    ld [wEndingMusicTimer], a
    ld a, HIGH(END_TRACK2_FRAMES)
    ld [wEndingMusicTimer + 1], a
    ld a, $80 | 28
    jp PlayBGM
.toTrack29:
    ; Phase 1 -> 2: Track 29 (Credits / Epilogue)
    ld a, 2
    ld [wEndingMusicPhase], a
    ld a, $80 | 29
    jp PlayBGM

; DrawEndStr: HL = _SCRN0 dest, DE = $FF-terminated string, B = CGB BG palette
DrawEndStr:
.lp:
    ld a, [de]
    cp $FF
    ret z
    inc de
    push af
    xor a
    ldh [rVBK], a
    pop af
    ld [hl], a
    ld a, 1
    ldh [rVBK], a
    ld a, b
    ld [hl+], a
    jr .lp

DrawEndBox:
    ld d, b
    ld e, c
    push hl
    ld a, TILE_WIN_TL
    call PutEndTile
    ld b, d
    dec b
    dec b
.t:
    ld a, TILE_WIN_T
    call PutEndTile
    dec b
    jr nz, .t
    ld a, TILE_WIN_TR
    call PutEndTile
    pop hl
    ld bc, 32
    add hl, bc
    dec e
    dec e
.mr:
    push hl
    ld a, TILE_WIN_L
    call PutEndTile
    ld b, d
    dec b
    dec b
.mc:
    ld a, TILE_BLUE
    call PutEndTile
    dec b
    jr nz, .mc
    ld a, TILE_WIN_R
    call PutEndTile
    pop hl
    ld bc, 32
    add hl, bc
    dec e
    jr nz, .mr
    ld a, TILE_WIN_BL
    call PutEndTile
    ld b, d
    dec b
    dec b
.b:
    ld a, TILE_WIN_B
    call PutEndTile
    dec b
    jr nz, .b
    ld a, TILE_WIN_BR
    call PutEndTile
    xor a
    ldh [rVBK], a
    ret

PutEndTile:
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

; ---------------------------------------------------------------------------
; Ending Strings
; ---------------------------------------------------------------------------
NEWCHARMAP end_black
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
CHARMAP "!", TILE_EXCL
CHARMAP "-", TILE_DASH
CHARMAP ".", TILE_PERIOD

NEWCHARMAP end_blue, end_black
CHARMAP " ", TILE_BLUE

StrEndSerif:
    db $66, $69, $6E, $61, $6C, $60
    db $66, $61, $6E, $74, $61, $73, $79, $FF

SETCHARMAP end_black
StrEndLine1:  db "THE EMPEROR FALLS!", $FF
StrEndFooter: db "1988 SQUARE - GBC", $FF
StrEndPrompt: db "PRESS START!", $FF

SETCHARMAP end_blue
StrEndBox1:   db "PEACE RETURNS TO  ", $FF
StrEndBox2:   db "THE WORLD OF FF2! ", $FF
StrEndCast1:  db "FIRION MARIA  GUY ", $FF
StrEndCast2:  db "LEON   HILDA MINWU", $FF
StrEndFin:    db "   -- THE END --  ", $FF
