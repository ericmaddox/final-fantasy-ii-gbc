; Final Fantasy II GBC - P7 Story Event Scenes & Full Ending (Bank 28, STATE_P7_SCENE = 14)
; Renders 5 key story beats:
;   0 = 4 Black Knights Unwinnable Intro Battle
;   1 = Dreadnought Engine Destruction
;   2 = Cyclone Throne / Emperor First Battle
;   3 = Pandaemonium Emperor Final Battle (Multi-Phase)
;   4 = Full FF2 Ending & Credits (with ReturnToTitleScreen + clear-save)

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "P7StoryScenes", ROMX, BANK[28]

NEWCHARMAP p7font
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
CHARMAP "'", $4E
CHARMAP ",", $4F
CHARMAP ".", $50
CHARMAP ":", $51
CHARMAP "-", $52
CHARMAP "!", $54
CHARMAP "?", $55
SETCHARMAP p7font

P7SceneBGPal:
    ; BGPAL 0: FF2 Blue Window
    RGB555  0,  0,  0
    RGB555 16, 20, 26
    RGB555  0,  4, 20
    RGB555 31, 31, 31
    ; BGPAL 1: Dark Knight Steel (deep midnight-slate Color 0 matched to arena floor!)
    RGB555  1,  2,  4
    RGB555  8,  8, 14
    RGB555 18, 18, 26
    RGB555 31, 31, 31
    ; BGPAL 2: Dreadnought Fire / Crimson (deep slate Color 0 matched to Dungeon backdrop!)
    RGB555  2,  2,  5
    RGB555 18,  2,  2
    RGB555 31, 14,  2
    RGB555 31, 30, 12
    ; BGPAL 3: Emperor Royal Violet & Gold (abyssal violet Color 0 matched to Pandaemonium backdrop!)
    RGB555  3,  0,  5
    RGB555 12,  2, 18
    RGB555 24,  8, 28
    RGB555 31, 26,  8
    ; BGPAL 4: Ending Gold
    RGB555  0,  0,  0
    RGB555 14, 10,  2
    RGB555 26, 20,  4
    RGB555 31, 30, 20
    ; BGPAL 5: P7 Dungeon/Dreadnought Backdrop (Color 0 matches BGPAL 2!)
    RGB555  2,  2,  5
    RGB555  6,  6, 10
    RGB555 14, 12, 18
    RGB555 26, 22, 14
    ; BGPAL 6: P7 Pandaemonium/Cyclone Backdrop (Color 0 matches BGPAL 3!)
    RGB555  3,  0,  5
    RGB555  9,  2, 14
    RGB555 20,  6, 24
    RGB555 30, 24, 14
    ; BGPAL 7: P7 Black Knights Midnight Field (Color 0 matches BGPAL 1!)
    RGB555  1,  2,  4
    RGB555  3,  5,  9
    RGB555  6,  9, 14
    RGB555 14, 18, 24

; All 9 distinct NES character OBJ palettes (Firion..Leon)
P7PartyCharPalTable:
    ; 0: Firion (crimson bandana/tunic)
    RGB555  0,  0,  0
    RGB555  2,  2,  4
    RGB555 28,  5,  5
    RGB555 31, 28, 22
    ; 1: Maria (purple hair & tunic)
    RGB555  0,  0,  0
    RGB555  3,  2,  5
    RGB555 24,  8, 24
    RGB555 31, 27, 22
    ; 2: Guy (forest green tunic, blond)
    RGB555  0,  0,  0
    RGB555  2,  4,  2
    RGB555  6, 22,  8
    RGB555 31, 27, 18
    ; 3: Minwu (white turban & teal-white robe)
    RGB555  0,  0,  0
    RGB555  2,  6, 10
    RGB555 12, 24, 28
    RGB555 31, 31, 31
    ; 4: Josef (warm amber/brown martial artist)
    RGB555  0,  0,  0
    RGB555  4,  2,  1
    RGB555 24, 14,  4
    RGB555 31, 26, 20
    ; 5: Gordon (royal rose-gold prince)
    RGB555  0,  0,  0
    RGB555  4,  2,  6
    RGB555 26, 10, 18
    RGB555 31, 28, 12
    ; 6: Leila (ocean blue/cyan pirate)
    RGB555  0,  0,  0
    RGB555  1,  3,  6
    RGB555  6, 18, 28
    RGB555 31, 28, 22
    ; 7: Ricard (dragoon violet-steel armor)
    RGB555  0,  0,  0
    RGB555  2,  2,  6
    RGB555 14, 12, 26
    RGB555 26, 28, 31
    ; 8: Leon (dark blue/purple dark knight)
    RGB555  0,  0,  0
    RGB555  2,  1,  4
    RGB555 10,  8, 24
    RGB555 26, 26, 31

; ---------------------------------------------------------------------------
; P7SceneInit - renders story scene wP7SceneId (0..4)
; ---------------------------------------------------------------------------
P7SceneInit::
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

    ld hl, P7SceneBGPal
    ld b, 64 ; All 8 BG palettes (0-4 + 5=Dreadnought, 6=Pandaemonium, 7=Black Knights field)
    xor a
    call LoadBGPalettes
    ; Load OBJ Pal 0..2 = Firion, Maria, Guy
    ld hl, P7PartyCharPalTable
    ld b, 24
    xor a
    call LoadOBJPalettes
    ; Load OBJ Pal 3 = active Slot 3 guest (Leon=8 in intro/final if unset)
    call GetP7ActiveGuestId
    add a
    add a
    add a ; * 8
    ld hl, P7PartyCharPalTable
    add l
    ld l, a
    jr nc, .ncGp7
    inc h
.ncGp7:
    ld b, 8
    ld a, 24 ; OBJ Pal 3
    call LoadOBJPalettes

    ; Load Menu Font ($8000) + Bank 7 Enemy CHR ($8800) + All 9 Party Sprites (VBK 1)
    xor a
    ldh [rVBK], a
    ld a, BANK(MenuFontTiles)
    ld hl, MenuFontTiles
    ld de, _VRAM8000
    ld bc, MenuFontTilesEnd - MenuFontTiles
    call CopyFromBankToVRAM
    ld a, BANK(P4EnemyChr)
    ld hl, P4EnemyChr
    ld de, _VRAM8800
    ld bc, P4EnemyChrEnd - P4EnemyChr
    call CopyFromBankToVRAM
    ; Load Dungeon ($D0..$DF) or Pandaemonium ($D0..$DF) backdrop based on scene
    ld a, [wP7SceneId]
    cp SCENE_DREAD
    jr z, .ldBdDread
    ld hl, P4BackdropTiles + (5 * 256) ; Pandaemonium / Final Dungeon backdrop
    jr .ldBdGo
.ldBdDread:
    ld hl, P4BackdropTiles + (1 * 256) ; Dungeon / Castle archway backdrop
.ldBdGo:
    ld a, BANK(P4BackdropTiles)
    ld de, _VRAM8800 + ($50 * 16) ; tiles $D0..$DF
    ld bc, 16 * 16
    call CopyFromBankToVRAM
    ; Solid Color-0 terrain ground tile ($E0)
    ld a, BANK(P4BackdropTiles)
    ld hl, P4BackdropTiles + (6 * 256)
    ld de, _VRAM8800 + ($60 * 16) ; tile $E0
    ld bc, 16
    call CopyFromBankToVRAM

    ld a, 1
    ldh [rVBK], a
    ld a, BANK(PartyAll9Tiles)
    ld hl, PartyAll9Tiles
    ld de, _VRAM8000
    ld bc, PartyAll9TilesEnd - PartyAll9Tiles
    call CopyFromBankToVRAM
    xor a
    ldh [rVBK], a

    ; Clear screen to black
    ld hl, _SCRN0
    ld bc, 32 * 18
    call MemClear
    ld a, 1
    ldh [rVBK], a
    ld hl, _SCRN0
    ld bc, 32 * 18
    call MemClear
    xor a
    ldh [rVBK], a

    ld a, [wP7SceneId]
    cp SCENE_ENDING
    jp z, .drawEnding

    ; Draw story battle/cutscene arena + bottom dialogue box
    call DrawP7BottomBox
    call DrawP7PartyOAM

    ld a, [wP7SceneId]
    or a
    jr z, .scBK
    cp SCENE_DREAD
    jr z, .scDread
    cp SCENE_CYCLONE
    jr z, .scCyclone
    ; SCENE_EMP_FINAL (3) - Pandaemonium 4-row horizon + seamless 4x4 Emperor ($C0)
    ld c, 6 ; BGPAL 6 (Pandaemonium)
    call DrawP7HorizonBackdrop
    ld b, $C0 ; Complete 4x4 Emperor sprite
    ld c, 3   ; Emperor Violet/Gold Pal 3 (Color 0 matches BGPAL 6!)
    call DrawCenterBoss4x4
    ld hl, StrScEmp1
    ld de, _SCRN0 + 32 * 13 + 2
    call WriteP7Str
    ld hl, StrScEmp2
    ld de, _SCRN0 + 32 * 15 + 2
    call WriteP7Str
    jp .turnOn

.scBK:
    ; 4 Complete 4x4 Armored Black Knights on seamless midnight-slate field (BGPAL 7 matches BGPAL 1!)
    ld c, 7
    call FillP7ArenaFloor
    ld b, $B0
    ld c, 1 ; Steel Dark Knight Pal 1
    call Draw4KnightsBG
    ld hl, StrScBK1
    ld de, _SCRN0 + 32 * 13 + 2
    call WriteP7Str
    ld hl, StrScBK2
    ld de, _SCRN0 + 32 * 15 + 2
    call WriteP7Str
    jp .turnOn

.scDread:
    ld c, 5 ; BGPAL 5 (Dungeon/Dreadnought archway)
    call DrawP7HorizonBackdrop
    ld b, $A0
    ld c, 2 ; Crimson/Fire Pal 2 (Color 0 matches BGPAL 5!)
    call DrawCenterBoss4x4
    ld hl, StrScDread1
    ld de, _SCRN0 + 32 * 13 + 2
    call WriteP7Str
    ld hl, StrScDread2
    ld de, _SCRN0 + 32 * 15 + 2
    call WriteP7Str
    jp .turnOn

.scCyclone:
    ld c, 6 ; BGPAL 6 (Pandaemonium/Cyclone)
    call DrawP7HorizonBackdrop
    ld b, $C0 ; Complete 4x4 Emperor sprite ($C0 = Bank 8 $20200)
    ld c, 3 ; Violet/Gold Pal 3 (Color 0 matches BGPAL 6!)
    call DrawCenterBoss4x4
    ld hl, StrScCyc1
    ld de, _SCRN0 + 32 * 13 + 2
    call WriteP7Str
    ld hl, StrScCyc2
    ld de, _SCRN0 + 32 * 15 + 2
    call WriteP7Str
    jp .turnOn

.drawEnding:
    call DrawP7EndingBox
    ld hl, StrEndTitle
    ld de, _SCRN0 + 32 * 2 + 2
    call WriteP7Str
    ld hl, StrEndBody1
    ld de, _SCRN0 + 32 * 6 + 2
    call WriteP7Str
    ld hl, StrEndBody2
    ld de, _SCRN0 + 32 * 8 + 2
    call WriteP7Str
    ld hl, StrEndHeroes
    ld de, _SCRN0 + 32 * 11 + 2
    call WriteP7Str
    ld hl, StrEndFin
    ld de, _SCRN0 + 32 * 14 + 6
    call WriteP7Str

.turnOn:
    ld a, LCDCF_ON | LCDCF_BG8000 | LCDCF_BG9800 | LCDCF_OBJ8 | LCDCF_OBJON | LCDCF_BGON
    ldh [rLCDC], a
    ret

; ---------------------------------------------------------------------------
; P7SceneUpdate - A or START exits scene (Ending -> Title Screen!)
; ---------------------------------------------------------------------------
P7SceneUpdate::
    ld a, [wJoypadPressed]
    and PADF_A | PADF_START
    ret z
    xor a
    ld [wJoypadPressed], a
    ld a, [wP7SceneId]
    cp SCENE_ENDING
    jp z, ReturnToTitleScreen
    cp SCENE_BK_INTRO
    jr z, .wakeInRebelHQ
    ; Non-ending cutscene returns to Overworld cleanly
    ld a, 1
    ld [wOwNeedInit], a
    ld a, STATE_OVERWORLD
    ld [wGameState], a
    ret
.wakeInRebelHQ:
    call InitStarterParty
    ; Authentic NES FF2: after 4 Black Knights defeat, wake up in Altair Rebel HQ ($5E)
    ; facing Princess Hilda (13, 26), with Leon ABSENT (slot 3 = $FF) & Altair exit (91,118)!
    ld a, $FF
    ld [wPartySlotIds + 3], a
    ld a, $05
    ld [wIntRetMap], a
    ld a, 13
    ld [wIntRetX], a
    ld a, 14
    ld [wIntRetY], a
    ld a, 91
    ld [wP5OwRetX], a
    ld a, 118
    ld [wP5OwRetY], a
    ld a, $5E ; Altair Rebel HQ
    ld [wIntMapId], a
    ld a, 13
    ld [wIntX], a
    ld a, 27
    ld [wIntY], a
    ld a, 1
    ld [wIntNeedInit], a
    ld a, STATE_INTERIOR
    ld [wGameState], a
    ret

; Draw 4 Black Knights (4 x 3x3 sprites on BG)
Draw4KnightsBG:
    ld de, _SCRN0 + 32 * 1 + 1
    call Blit4x4BG
    ld de, _SCRN0 + 32 * 1 + 6
    call Blit4x4BG
    ld de, _SCRN0 + 32 * 6 + 1
    call Blit4x4BG
    ld de, _SCRN0 + 32 * 6 + 6
    jp Blit4x4BG

; Fill all 12 arena rows (0..11) with seamless terrain floor $E0 using palette C
FillP7ArenaFloor:
    xor a
    ldh [rVBK], a
    ld hl, _SCRN0
    ld b, 12
.flR:
    ld d, 20
    ld a, $E0
.flC:
    ld [hl+], a
    dec d
    jr nz, .flC
    ld de, 12
    add hl, de
    dec b
    jr nz, .flR
    ld a, 1
    ldh [rVBK], a
    ld hl, _SCRN0
    ld b, 12
.faR:
    ld d, 20
    ld a, c
.faC:
    ld [hl+], a
    dec d
    jr nz, .faC
    ld de, 12
    add hl, de
    dec b
    jr nz, .faR
    xor a
    ldh [rVBK], a
    ret

; Draw 4-row NES scenic horizon ($D0..$DF) on rows 0..3 + seamless floor ($E0) on rows 4..11 using pal C
DrawP7HorizonBackdrop:
    call FillP7ArenaFloor
    xor a
    ldh [rVBK], a
    ld hl, _SCRN0
    ld e, 0 ; row 0..3
.hzR:
    ld a, e
    add a
    add a
    add $D0
    ld b, a
    ld d, 5
.hzC:
    ld a, b
    ld [hl+], a
    inc a
    ld [hl+], a
    inc a
    ld [hl+], a
    inc a
    ld [hl+], a
    dec d
    jr nz, .hzC
    push de
    ld de, 12
    add hl, de
    pop de
    inc e
    ld a, e
    cp 4
    jr nz, .hzR
    ret

; Draw large centered 4x4 Boss sprite on BG (B = tile base, C = pal) on rows 5..8 below horizon!
DrawCenterBoss4x4:
    ld de, _SCRN0 + 32 * 5 + 5
Blit4x4BG:
    push bc
    ld a, 0
    ld [wP7Row], a
.rLp:
    xor a
    ldh [rVBK], a
    ld a, [wP7Row]
    add a
    add a
    add b
    ld h, d
    ld l, e
    ld [hl+], a
    inc a
    ld [hl+], a
    inc a
    ld [hl+], a
    inc a
    ld [hl], a
    ld a, 1
    ldh [rVBK], a
    ld a, c
    ld h, d
    ld l, e
    ld [hl+], a
    ld [hl+], a
    ld [hl+], a
    ld [hl], a
    ld hl, 32
    add hl, de
    ld d, h
    ld e, l
    ld a, [wP7Row]
    inc a
    ld [wP7Row], a
    cp 4
    jr nz, .rLp
    xor a
    ldh [rVBK], a
    pop bc
    ret

DrawP7PartyOAM:
    ld hl, wOAMBuffer
    ld c, 0
    ld e, 44 ; Stand cleanly on arena ground below 4-row horizon (Y=44,60,76,92)
.lp:
    ld a, c
    cp 3
    jr nz, .notG7
    push hl
    call GetP7ActiveGuestId
    pop hl
.notG7:
    add a
    add a
    ld b, a
    ld d, 132
    ld a, e
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, b
    ld [hl+], a
    ld a, OAMF_BANK1
    or c ; Individual OBJ Pal 0..3 per party member!
    ld [hl+], a
    ld a, e
    ld [hl+], a
    ld a, d
    add 8
    ld [hl+], a
    ld a, b
    inc a
    ld [hl+], a
    ld a, OAMF_BANK1
    or c
    ld [hl+], a
    ld a, e
    add 8
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, b
    add 2
    ld [hl+], a
    ld a, OAMF_BANK1
    or c
    ld [hl+], a
    ld a, e
    add 8
    ld [hl+], a
    ld a, d
    add 8
    ld [hl+], a
    ld a, b
    add 3
    ld [hl+], a
    ld a, OAMF_BANK1
    or c
    ld [hl+], a
    ld a, e
    add 16
    ld e, a
    inc c
    ld a, c
    cp 4
    jr nz, .lp
    ret

; Helper: return active Slot 3 guest ID (3..8); defaults to Leon (8) in Intro/Final
GetP7ActiveGuestId:
    ld hl, P7_ACTIVE_GUEST
    call ReadWRAM3HL
    cp 3
    jr c, .defLeon
    cp 9
    ret c
.defLeon:
    ld a, 8 ; Leon (starting 4th member in 4 Black Knights intro!)
    ret

DrawP7BottomBox:
    ld hl, _SCRN0 + 32 * 12
    ld c, 4
    jr DrawBoxCommon

DrawP7EndingBox:
    ld hl, _SCRN0 + 32 * 0
    ld c, 16

DrawBoxCommon:
    xor a
    ldh [rVBK], a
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
    ld de, 13
    add hl, de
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
    ret

WriteP7Str:
    ld a, [hl+]
    or a
    ret z
    ld [de], a
    inc de
    jr WriteP7Str

StrScBK1:     db "4 Black Knights!", 0
StrScBK2:     db "Waking in Altair", 0
StrScDread1:  db "Sunfire in Engine", 0
StrScDread2:  db "Dreadnought falls", 0
StrScCyc1:    db "Cyclone Throne!", 0
StrScCyc2:    db "Emperor retreats!", 0
StrScEmp1:    db "Emperor:Starfall!", 0
StrScEmp2:    db "Final Phase!", 0

StrEndTitle:  db "FINAL FANTASY II", 0
StrEndBody1:  db "The Emperor falls", 0
StrEndBody2:  db "Peace returns!", 0
StrEndHeroes: db "Firion Maria Guy", 0
StrEndFin:    db "THE END", 0

SECTION "P7SceneWRAM", WRAM0
wP7Row:       db
