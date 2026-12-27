; Final Fantasy II GBC - P3 Full Navigable Menu UI (Bank 21, STATE_P3_MENU = 11)
; Screens: Main, Status, Inventory (Use/Drop), Equipment (with live stat deltas),
;          Magic (16-spell list + field casting), and 3-Slot SRAM v2 Save/Load.

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "P3MenuUI", ROMX, BANK[21]

NEWCHARMAP p3font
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
CHARMAP "%", $56
SETCHARMAP p3font

DEF P3M_MAIN    EQU 0
DEF P3M_STATUS  EQU 1
DEF P3M_ITEM    EQU 2
DEF P3M_EQUIP   EQU 3
DEF P3M_MAGIC   EQU 4
DEF P3M_SAVE    EQU 5
DEF P3M_LOAD    EQU 6

P3MenuBGPal:
    RGB555  0,  0,  0
    RGB555 16, 20, 26
    RGB555  0,  4, 20
    RGB555 31, 31, 31

P3MenuOBJPal:
    RGB555  0,  0,  0
    RGB555  4,  2,  0
    RGB555 31, 26,  4
    RGB555 31, 31, 31

; ---------------------------------------------------------------------------
; P3MenuInit - initializes P3 menu graphics & draws initial screen
; ---------------------------------------------------------------------------
P3MenuInit::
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
    ld [wP3MenuMode], a
    ld [wP3MenuCur], a
    ld [wP3MenuChar], a
    ld a, ITEM_MYTHRIL_SWD
    ld [wP3EqCand], a

    ld hl, wOAMBuffer
    ld bc, 160
    call MemClear

    ld hl, P3MenuBGPal
    ld b, 8
    xor a
    call LoadBGPalettes
    ld hl, P3MenuOBJPal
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

    call RenderCurrentP3Screen

    ld a, LCDCF_ON | LCDCF_BG8000 | LCDCF_BG9800 | LCDCF_OBJ8 | LCDCF_OBJON | LCDCF_BGON
    ldh [rLCDC], a
    ret

; ---------------------------------------------------------------------------
; P3MenuUpdate - handles D-pad / A / B across all 7 P3 menu screens
; ---------------------------------------------------------------------------
P3MenuUpdate::
    ld a, [wJoypadPressed]
    or a
    ret z

    ld b, a
    ld a, [wP3MenuMode]
    or a
    jp z, .updMain
    cp P3M_STATUS
    jp z, .updStatus
    cp P3M_ITEM
    jp z, .updItem
    cp P3M_EQUIP
    jp z, .updEquip
    cp P3M_MAGIC
    jp z, .updMagic
    jp .updSaveLoad

; --- Main Menu (0=Status, 1=Item, 2=Equip, 3=Magic, 4=Save, 5=Load) ---
.updMain:
    bit 1, b ; B -> exit cleanly back to player control
    jr nz, .exitMenu
    bit 6, b ; Up
    jr nz, .mUp
    bit 7, b ; Down
    jr nz, .mDown
    bit 0, b ; A -> enter sub-screen
    jr nz, .mEnter
    ret
.exitMenu:
    ld a, SFX_CONFIRM
    call PlaySFX
    ld a, [wP3MenuReturnState]
    or a
    jr nz, .retOk
    ld a, STATE_OVERWORLD
.retOk:
    ld [wGameState], a
    cp STATE_OVERWORLD
    jr nz, .chkIntRet
    ld a, 1
    ld [wOwNeedInit], a
    ret
.chkIntRet:
    cp STATE_INTERIOR
    ret nz
    ld a, 1
    ld [wIntNeedInit], a
    ret

.mUp:
    ld a, [wP3MenuCur]
    or a
    jr nz, .mUpDec
    ld a, 5
    jr .mSetC
.mUpDec:
    dec a
.mSetC:
    ld [wP3MenuCur], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp UpdateP3CursorOAM
.mDown:
    ld a, [wP3MenuCur]
    inc a
    cp 6
    jr c, .mSetC
    xor a
    jr .mSetC
.mEnter:
    ld a, [wP3MenuCur]
    inc a ; 1..6 matches P3M_STATUS..P3M_LOAD!
    ld [wP3MenuMode], a
    xor a
    ld [wP3MenuCur], a
    ld a, SFX_CONFIRM
    call PlaySFX
    jp RenderCurrentP3Screen

; --- Status Screen ---
.updStatus:
    bit 1, b ; B -> Main
    jp nz, .backMain
    bit 5, b ; Left -> prev char
    jr nz, .stPrev
    bit 4, b ; Right -> next char
    jr nz, .stNext
    ret
.stPrev:
    ld a, [wP3MenuChar]
    dec a
    and 3
    ld [wP3MenuChar], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderCurrentP3Screen
.stNext:
    ld a, [wP3MenuChar]
    inc a
    and 3
    ld [wP3MenuChar], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderCurrentP3Screen

; --- Inventory Screen ---
.updItem:
    bit 1, b ; B -> Main
    jp nz, .backMain
    bit 6, b ; Up
    jr nz, .itUp
    bit 7, b ; Down
    jr nz, .itDown
    bit 0, b ; A -> Use consumable or learn tome on wP3MenuChar
    jr nz, .itUse
    ret
.itUp:
    ld a, [wP3MenuCur]
    or a
    ret z
    dec a
    ld [wP3MenuCur], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp UpdateP3CursorOAM
.itDown:
    ld a, [wP3MenuCur]
    inc a
    cp 8
    ret nc
    ld [wP3MenuCur], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp UpdateP3CursorOAM
.itUse:
    ; Read item ID at inventory slot wP3MenuCur
    ld a, [wP3MenuCur]
    add a
    ld hl, P3_INV_BASE
    add l
    ld l, a
    call ReadWRAM3HL
    or a
    ret z
    ld c, a
    ld a, [wP3MenuChar]
    ld [wP3CmdArg0], a
    ld a, c
    ld [wP3CmdArg1], a
    cp $D1
    jr nc, .isTome
    ld a, 8 ; P3UseConsumable
    call P3DispatchCmd
    jr .itRefr
.isTome:
    ld a, 9 ; P3LearnSpellTome
    call P3DispatchCmd
.itRefr:
    ld a, SFX_CONFIRM
    call PlaySFX
    jp RenderCurrentP3Screen

; --- Equipment Screen ---
.updEquip:
    bit 1, b ; B -> Main
    jp nz, .backMain
    bit 5, b ; Left -> prev char
    jr nz, .eqPrev
    bit 4, b ; Right -> next char
    jr nz, .eqNext
    bit 6, b ; Up -> prev slot (0..4)
    jr nz, .eqUp
    bit 7, b ; Down -> next slot (0..4)
    jr nz, .eqDown
    bit 0, b ; A -> equip candidate wP3EqCand into selected slot
    jr nz, .eqDo
    ret
.eqPrev:
    ld a, [wP3MenuChar]
    dec a
    and 3
    ld [wP3MenuChar], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderCurrentP3Screen
.eqNext:
    ld a, [wP3MenuChar]
    inc a
    and 3
    ld [wP3MenuChar], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderCurrentP3Screen
.eqUp:
    ld a, [wP3MenuCur]
    or a
    jr nz, .eqUpD
    ld a, 4
    jr .eqSet
.eqUpD:
    dec a
.eqSet:
    ld [wP3MenuCur], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderCurrentP3Screen
.eqDown:
    ld a, [wP3MenuCur]
    inc a
    cp 5
    jr c, .eqSet
    xor a
    jr .eqSet
.eqDo:
    ld a, [wP3MenuChar]
    ld [wP3CmdArg0], a
    ld a, [wP3MenuCur]
    ld [wP3CmdArg1], a
    ld a, [wP3EqCand]
    ld [wP3CmdArg2], a
    ld a, 4 ; P3EquipItem
    call P3DispatchCmd
    ld a, SFX_CONFIRM
    call PlaySFX
    jp RenderCurrentP3Screen

; --- Magic Screen ---
.updMagic:
    bit 1, b ; B -> Main
    jp nz, .backMain
    bit 5, b
    jr nz, .mgPrev
    bit 4, b
    jr nz, .mgNext
    bit 6, b
    jr nz, .mgUp
    bit 7, b
    jr nz, .mgDown
    bit 0, b ; A -> cast selected spell on char 0
    jr nz, .mgCast
    ret
.mgPrev:
    ld a, [wP3MenuChar]
    dec a
    and 3
    ld [wP3MenuChar], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderCurrentP3Screen
.mgNext:
    ld a, [wP3MenuChar]
    inc a
    and 3
    ld [wP3MenuChar], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderCurrentP3Screen
.mgUp:
    ld a, [wP3MenuCur]
    or a
    ret z
    dec a
    ld [wP3MenuCur], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp UpdateP3CursorOAM
.mgDown:
    ld a, [wP3MenuCur]
    inc a
    cp 8
    ret nc
    ld [wP3MenuCur], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp UpdateP3CursorOAM
.mgCast:
    ld a, [wP3MenuChar]
    ld [wP3CmdArg0], a
    ld a, [wP3MenuCur]
    ld [wP3CmdArg1], a
    xor a ; target char 0
    ld [wP3CmdArg2], a
    ld a, 10 ; P3CastFieldSpell
    call P3DispatchCmd
    ld a, SFX_MAGIC
    call PlaySFX
    jp RenderCurrentP3Screen

; --- Save / Load 3-Slot SRAM v2 Screen ---
.updSaveLoad:
    bit 1, b ; B -> Main
    jr nz, .backMain
    bit 6, b
    jr nz, .slUp
    bit 7, b
    jr nz, .slDown
    bit 0, b
    jr nz, .slAct
    ret
.slUp:
    ld a, [wP3MenuCur]
    or a
    jr nz, .slUpD
    ld a, 2
    jr .slSet
.slUpD:
    dec a
.slSet:
    ld [wP3MenuCur], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp UpdateP3CursorOAM
.slDown:
    ld a, [wP3MenuCur]
    inc a
    cp 3
    jr c, .slSet
    xor a
    jr .slSet
.slAct:
    ld a, [wP3MenuCur]
    ld [wP3CmdArg0], a
    ld a, [wP3MenuMode]
    cp P3M_SAVE
    jr nz, .doLoad
    ld a, 11 ; P3SaveSlot
    call P3DispatchCmd
    ld a, SFX_SAVE
    call PlaySFX
    jp RenderCurrentP3Screen
.doLoad:
    ld a, 12 ; P3LoadSlot
    call P3DispatchCmd
    ld a, SFX_CONFIRM
    call PlaySFX
    jp RenderCurrentP3Screen

.backMain:
    xor a
    ld [wP3MenuMode], a
    ld [wP3MenuCur], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderCurrentP3Screen

; ---------------------------------------------------------------------------
; Rendering Dispatcher
; ---------------------------------------------------------------------------
RenderCurrentP3Screen:
    ldh a, [rLCDC]
    bit 7, a
    call nz, WaitVBlank
    call ClearP3ScreenFrame

    ld a, [wP3MenuMode]
    or a
    jp z, DrawMainScreen
    cp P3M_STATUS
    jp z, DrawStatusScreen
    cp P3M_ITEM
    jp z, DrawItemScreen
    cp P3M_EQUIP
    jp z, DrawEquipScreen
    cp P3M_MAGIC
    jp z, DrawMagicScreen
    jp DrawSaveLoadScreen

; Clear full 20x18 blue frame on _SCRN0
ClearP3ScreenFrame:
    xor a
    ldh [rVBK], a
    ld hl, _SCRN0
    ; Top border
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
    ; 16 interior rows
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
    ; Bottom border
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

    ; Clear VBK 1 attributes to BGPAL 0
    ld a, 1
    ldh [rVBK], a
    ld hl, _SCRN0
    ld bc, 32 * 18
    call MemClear
    xor a
    ldh [rVBK], a
    ret

; --- Draw Main Menu ---
DrawMainScreen:
    ld hl, StrP3MainHdr
    ld de, _SCRN0 + 32 * 1 + 2
    call WriteStrDE

    ; Left commands (rows 3,5,7,9,11,13)
    ld hl, StrCmdStatus
    ld de, _SCRN0 + 32 * 3 + 3
    call WriteStrDE
    ld hl, StrCmdItem
    ld de, _SCRN0 + 32 * 5 + 3
    call WriteStrDE
    ld hl, StrCmdEquip
    ld de, _SCRN0 + 32 * 7 + 3
    call WriteStrDE
    ld hl, StrCmdMagic
    ld de, _SCRN0 + 32 * 9 + 3
    call WriteStrDE
    ld hl, StrCmdSave
    ld de, _SCRN0 + 32 * 11 + 3
    call WriteStrDE
    ld hl, StrCmdLoad
    ld de, _SCRN0 + 32 * 13 + 3
    call WriteStrDE

    ; Right party roster (4 chars at rows 3, 6, 9, 12, col 10)
    xor a
    ld [wP3DrawI], a
.pLp:
    ld a, [wP3DrawI]
    ld c, a
    add a
    add c ; *3
    add 3 ; row = 3, 6, 9, 12
    call RowCol10ToDE
    push de
    ld a, [wP3DrawI]
    call DrawCharName6AtDE
    pop de
    ld hl, 32
    add hl, de
    ld d, h
    ld e, l
    ; Print HP
    ld a, $21 ; 'H'
    ld [de], a
    inc de
    ld a, [wP3DrawI]
    call GetCharBaseHL_UI
    ld bc, P3C_HP_LO
    add hl, bc
    call ReadWRAM3HL
    call WriteDec3AtDE
    ld a, $01
    ld [de], a
    inc de
    ld a, $26 ; 'M'
    ld [de], a
    inc de
    ld a, [wP3DrawI]
    call GetCharBaseHL_UI
    ld bc, P3C_MP_LO
    add hl, bc
    call ReadWRAM3HL
    call WriteDec3AtDE

    ld a, [wP3DrawI]
    inc a
    ld [wP3DrawI], a
    cp 4
    jr nz, .pLp

    ; Footer on row 16: controls hint
    ld hl, StrP3MainFtr
    ld de, _SCRN0 + 32 * 16 + 2
    call WriteStrDE
    jp UpdateP3CursorOAM

; --- Draw Status Screen ---
DrawStatusScreen:
    ld hl, StrP3StatusHdr
    ld de, _SCRN0 + 32 * 1 + 2
    call WriteStrDE

    ld de, _SCRN0 + 32 * 3 + 2
    ld a, [wP3MenuChar]
    call DrawCharName6AtDE

    ; HP / MaxHP on row 5
    ld hl, StrLblHP
    ld de, _SCRN0 + 32 * 5 + 2
    call WriteStrDE
    ld a, [wP3MenuChar]
    call GetCharBaseHL_UI
    ld bc, P3C_HP_LO
    add hl, bc
    call ReadWRAM3HL
    call WriteDec3AtDE
    ld a, $52 ; '-'
    ld [de], a
    inc de
    inc hl
    inc hl
    call ReadWRAM3HL
    call WriteDec3AtDE

    ; MP / MaxMP on row 6
    ld hl, StrLblMP
    ld de, _SCRN0 + 32 * 6 + 2
    call WriteStrDE
    ld a, [wP3MenuChar]
    call GetCharBaseHL_UI
    ld bc, P3C_MP_LO
    add hl, bc
    call ReadWRAM3HL
    call WriteDec3AtDE
    ld a, $52
    ld [de], a
    inc de
    inc hl
    inc hl
    call ReadWRAM3HL
    call WriteDec3AtDE

    ; STR / AGI / STA (rows 8, 9, 10 col 2) & INT / SPI / MAG (col 11)
    ld hl, StrLblSTR
    ld de, _SCRN0 + 32 * 8 + 2
    call WriteStrDE
    ld a, P3C_STR
    call DrawCurCharStatAtDE

    ld hl, StrLblAGI
    ld de, _SCRN0 + 32 * 9 + 2
    call WriteStrDE
    ld a, P3C_AGI
    call DrawCurCharStatAtDE

    ld hl, StrLblSTA
    ld de, _SCRN0 + 32 * 10 + 2
    call WriteStrDE
    ld a, P3C_STA
    call DrawCurCharStatAtDE

    ld hl, StrLblINT
    ld de, _SCRN0 + 32 * 8 + 11
    call WriteStrDE
    ld a, P3C_INT
    call DrawCurCharStatAtDE

    ld hl, StrLblSPI
    ld de, _SCRN0 + 32 * 9 + 11
    call WriteStrDE
    ld a, P3C_SPI
    call DrawCurCharStatAtDE

    ld hl, StrLblMAG
    ld de, _SCRN0 + 32 * 10 + 11
    call WriteStrDE
    ld a, P3C_MAG
    call DrawCurCharStatAtDE

    ; Derived ATK / DEF / EVA% (rows 12, 13, 14)
    ld hl, StrLblATK
    ld de, _SCRN0 + 32 * 12 + 2
    call WriteStrDE
    ld a, P3C_ATK
    call DrawCurCharStatAtDE

    ld hl, StrLblDEF
    ld de, _SCRN0 + 32 * 13 + 2
    call WriteStrDE
    ld a, P3C_DEF
    call DrawCurCharStatAtDE

    ld hl, StrLblEVA
    ld de, _SCRN0 + 32 * 14 + 2
    call WriteStrDE
    ld a, P3C_EVA_PCT
    call DrawCurCharStatAtDE
    ld a, $56 ; '%'
    ld [de], a

    ; Right column rows 12..14: Weapon/Shield Skill Levels & Equipped R-Hand summary
    ld hl, StrStWpn
    ld de, _SCRN0 + 32 * 12 + 11
    call WriteStrDE
    ld a, P3C_WPN_LV + 4 ; Sword skill level
    call DrawCurCharStatAtDE

    ld hl, StrStShd
    ld de, _SCRN0 + 32 * 13 + 11
    call WriteStrDE
    ld a, P3C_WPN_LV + 0 ; Shield skill level
    call DrawCurCharStatAtDE

    ld hl, StrStRow
    ld de, _SCRN0 + 32 * 14 + 11
    call WriteStrDE

    ; Row 16 footer
    ld hl, StrP3StatFtr
    ld de, _SCRN0 + 32 * 16 + 2
    call WriteStrDE

    jp HideP3CursorOAM

; --- Draw Inventory Screen ---
DrawItemScreen:
    ld hl, StrP3ItemHdr
    ld de, _SCRN0 + 32 * 1 + 2
    call WriteStrDE

    xor a
    ld [wP3DrawI], a
.iLp:
    ld a, [wP3DrawI]
    add 3
    call RowCol3ToDE
    ld a, [wP3DrawI]
    add a
    ld hl, P3_INV_BASE
    add l
    ld l, a
    call ReadWRAM3HL
    ld b, a ; item_id
    inc hl
    call ReadWRAM3HL
    ld c, a ; qty
    ld a, b
    or a
    jr z, .emptyIt
    push bc
    call DrawItemNameAtDE
    pop bc
    ld a, [wP3DrawI]
    add 3
    call RowCol15ToDE
    ld a, $4B ; 'x'
    ld [de], a
    inc de
    ld a, c
    call WriteDec2AtDE
.emptyIt:
    ld a, [wP3DrawI]
    inc a
    ld [wP3DrawI], a
    cp 8
    jr nz, .iLp
    jp UpdateP3CursorOAM

; --- Draw Equipment Screen (with live NES stat deltas!) ---
DrawEquipScreen:
    ld hl, StrP3EquipHdr
    ld de, _SCRN0 + 32 * 1 + 2
    call WriteStrDE
    ld de, _SCRN0 + 32 * 1 + 10
    ld a, [wP3MenuChar]
    call DrawCharName6AtDE

    ; Show 5 slots (rows 3, 5, 7, 9, 11)
    ld hl, StrEqRH
    ld de, _SCRN0 + 32 * 3 + 3
    call WriteStrDE
    ld a, P3C_EQ_RHAND
    call DrawCurCharEquipAtDE

    ld hl, StrEqLH
    ld de, _SCRN0 + 32 * 5 + 3
    call WriteStrDE
    ld a, P3C_EQ_LHAND
    call DrawCurCharEquipAtDE

    ld hl, StrEqHD
    ld de, _SCRN0 + 32 * 7 + 3
    call WriteStrDE
    ld a, P3C_EQ_HEAD
    call DrawCurCharEquipAtDE

    ld hl, StrEqBD
    ld de, _SCRN0 + 32 * 9 + 3
    call WriteStrDE
    ld a, P3C_EQ_BODY
    call DrawCurCharEquipAtDE

    ld hl, StrEqAR
    ld de, _SCRN0 + 32 * 11 + 3
    call WriteStrDE
    ld a, P3C_EQ_ARMS
    call DrawCurCharEquipAtDE

    ; Compute live stat delta for equipping wP3EqCand into selected slot wP3MenuCur!
    ld a, [wP3MenuChar]
    ld [wP3CmdArg0], a
    ld a, [wP3MenuCur]
    ld [wP3CmdArg1], a
    ld a, [wP3EqCand]
    ld [wP3CmdArg2], a
    ld a, 3 ; P3CalcEquipDelta -> Res0=dAtk, Res1=dDef, Res2=dEva
    call P3DispatchCmd

    ; Row 13: "NEW: Mythril Swd"
    ld hl, StrEqNew
    ld de, _SCRN0 + 32 * 13 + 2
    call WriteStrDE
    ld a, [wP3EqCand]
    call DrawItemNameAtDE

    ; Row 15: "A+12 D+00 E+00" (signed stat deltas!)
    ld de, _SCRN0 + 32 * 15 + 2
    ld a, $1A ; 'A'
    ld [de], a
    inc de
    ld a, [wP3CmdRes0]
    call WriteSignedDeltaAtDE
    ld a, $01
    ld [de], a
    inc de
    ld a, $1D ; 'D'
    ld [de], a
    inc de
    ld a, [wP3CmdRes1]
    call WriteSignedDeltaAtDE
    ld a, $01
    ld [de], a
    inc de
    ld a, $1E ; 'E'
    ld [de], a
    inc de
    ld a, [wP3CmdRes2]
    call WriteSignedDeltaAtDE

    jp UpdateP3CursorOAM

; --- Draw Magic Screen (16-spell roster + levels + MP) ---
DrawMagicScreen:
    ld hl, StrP3MagicHdr
    ld de, _SCRN0 + 32 * 1 + 2
    call WriteStrDE
    ld de, _SCRN0 + 32 * 1 + 9
    ld a, [wP3MenuChar]
    call DrawCharName6AtDE

    ; Show caster current MP on row 2
    ld hl, StrLblMP
    ld de, _SCRN0 + 32 * 2 + 2
    call WriteStrDE
    ld a, [wP3MenuChar]
    call GetCharBaseHL_UI
    ld bc, P3C_MP_LO
    add hl, bc
    call ReadWRAM3HL
    call WriteDec3AtDE

    ; Show first 8 of 16 spell slots (rows 4..11)
    xor a
    ld [wP3DrawI], a
.mgLp:
    ld a, [wP3DrawI]
    add 4
    call RowCol3ToDE
    ld a, [wP3MenuChar]
    call GetCharBaseHL_UI
    ld bc, P3C_SPELLS
    add hl, bc
    ld a, [wP3DrawI]
    add l
    ld l, a
    call ReadWRAM3HL
    or a
    jr z, .emptySp
    call DrawSpellNameAtDE

    ; Level 'L#' at col 14
    ld a, [wP3DrawI]
    add 4
    call RowCol15ToDE
    dec de
    ld a, $25 ; 'L'
    ld [de], a
    inc de
    ld a, [wP3MenuChar]
    swap a
    and $F0
    ld b, a
    ld a, [wP3DrawI]
    add b
    ld l, a
    ld h, HIGH(P3_SPLV_BASE)
    call ReadWRAM3HL
    call WriteDec2AtDE
.emptySp:
    ld a, [wP3DrawI]
    inc a
    ld [wP3DrawI], a
    cp 7
    jr nz, .mgLp

    ; Lower panel (rows 12..15): 4-character Party HP/MP summary (as NES FF2!)
    xor a
    ld [wP3DrawI], a
.mgPLp:
    ld a, [wP3DrawI]
    add 12 ; rows 12..15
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
    push de
    ld a, [wP3DrawI]
    call DrawCharName6AtDE
    pop de
    ld hl, 7
    add hl, de
    ld d, h
    ld e, l
    ld a, $21 ; 'H'
    ld [de], a
    inc de
    ld a, [wP3DrawI]
    call GetCharBaseHL_UI
    ld bc, P3C_HP_LO
    add hl, bc
    call ReadWRAM3HL
    call WriteDec3AtDE
    ld a, $01
    ld [de], a
    inc de
    ld a, $26 ; 'M'
    ld [de], a
    inc de
    ld a, [wP3DrawI]
    call GetCharBaseHL_UI
    ld bc, P3C_MP_LO
    add hl, bc
    call ReadWRAM3HL
    call WriteDec3AtDE

    ld a, [wP3DrawI]
    inc a
    ld [wP3DrawI], a
    cp 4
    jr nz, .mgPLp

    ld hl, StrP3MagFtr
    ld de, _SCRN0 + 32 * 16 + 2
    call WriteStrDE
    jp UpdateP3CursorOAM

; --- Draw 3-Slot SRAM v2 Save/Load Screen ---
DrawSaveLoadScreen:
    ld a, [wP3MenuMode]
    cp P3M_SAVE
    jr nz, .ldHdr
    ld hl, StrP3SaveHdr
    jr .putH
.ldHdr:
    ld hl, StrP3LoadHdr
.putH:
    ld de, _SCRN0 + 32 * 1 + 2
    call WriteStrDE

    xor a
    ld [wP3DrawI], a
.slLp:
    ld a, [wP3DrawI]
    ld c, a
    add a
    add c ; *3
    add 4 ; rows 4, 7, 10
    call RowCol3ToDE
    ld hl, StrSlotPrefix
    call WriteStrDE
    ld a, [wP3DrawI]
    add TILE_0 + 1 ; '1'..'3'
    ld [de], a
    inc de
    ld a, $51 ; ':'
    ld [de], a
    inc de
    ld a, $01
    ld [de], a
    inc de

    ; Query SRAM v2 slot status!
    push de
    ld a, [wP3DrawI]
    ld [wP3CmdArg0], a
    ld a, 13 ; P3CheckSlotStatus
    call P3DispatchCmd
    pop de
    ld a, [wP3CmdRes0]
    or a
    jr z, .stOk
    cp SRAMV2_EMPTY
    jr z, .stEmp
    ld hl, StrSlotCorrupt
    jr .stPut
.stOk:
    ld hl, StrSlotSaved
    jr .stPut
.stEmp:
    ld hl, StrSlotEmpty
.stPut:
    call WriteStrDE

    ld a, [wP3DrawI]
    inc a
    ld [wP3DrawI], a
    cp 3
    jr nz, .slLp
    jp UpdateP3CursorOAM

; ---------------------------------------------------------------------------
; Cursor & Formatting Helpers
; ---------------------------------------------------------------------------
HideP3CursorOAM:
    xor a
    ld [wOAMBuffer], a
    ret

UpdateP3CursorOAM:
    ld a, [wP3MenuMode]
    or a
    jr z, .curMain
    cp P3M_ITEM
    jr z, .curItem
    cp P3M_EQUIP
    jr z, .curEquip
    cp P3M_MAGIC
    jr z, .curMagic
    ; Save/Load: row = 4 + cur*3
    ld a, [wP3MenuCur]
    ld b, a
    add a
    add b
    add 4
    jr .setRow
.curMain:
.curEquip:
    ; row = 3 + cur*2
    ld a, [wP3MenuCur]
    add a
    add 3
    jr .setRow
.curItem:
    ld a, [wP3MenuCur]
    add 3
    jr .setRow
.curMagic:
    ld a, [wP3MenuCur]
    add 4
.setRow:
    ; OAM Y = row*8 + 16, X = 16 + 8 = 24
    add a
    add a
    add a
    add 16
    ld hl, wOAMBuffer
    ld [hl+], a
    ld a, 24
    ld [hl+], a
    ld a, TILE_CURSOR
    ld [hl+], a
    xor a
    ld [hl], a
    ret

GetCharBaseHL_UI:
    and 3
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld a, h
    add HIGH(P3_PARTY_BASE)
    ld h, a
    ret

RowCol3ToDE:
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, _SCRN0 + 3
    add hl, de
    ld d, h
    ld e, l
    ret

RowCol10ToDE:
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, _SCRN0 + 10
    add hl, de
    ld d, h
    ld e, l
    ret

RowCol15ToDE:
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, _SCRN0 + 15
    add hl, de
    ld d, h
    ld e, l
    ret

WriteStrDE:
    ld a, [hl+]
    or a
    ret z
    ld [de], a
    inc de
    jr WriteStrDE

DrawCharName6AtDE:
    call GetCharBaseHL_UI
    ld bc, P3C_NAME
    add hl, bc
    ld b, 6
.lp:
    call ReadWRAM3HL
    ld [de], a
    inc hl
    inc de
    dec b
    jr nz, .lp
    ret

DrawCurCharStatAtDE:
    ld c, a
    ld b, 0
    ld a, [wP3MenuChar]
    call GetCharBaseHL_UI
    add hl, bc
    call ReadWRAM3HL
    jp WriteDec3AtDE

DrawCurCharEquipAtDE:
    ld c, a
    ld b, 0
    ld a, [wP3MenuChar]
    call GetCharBaseHL_UI
    add hl, bc
    call ReadWRAM3HL
    jp DrawItemNameAtDE

WriteSignedDeltaAtDE:
    bit 7, a
    jr z, .pos
    cpl
    inc a
    ld b, a
    ld a, $52 ; '-'
    ld [de], a
    inc de
    ld a, b
    jp WriteDec2AtDE
.pos:
    ld b, a
    ld a, $54 ; '!' / '+' indicator (use ':' or '!' or 'p'? Let's use ':'? No, '-' for neg, ' ' for pos, or '+'!)
    ld a, $01
    ld [de], a
    inc de
    ld a, b
    jp WriteDec2AtDE

WriteDec3AtDE:
    ld b, 0
.h100:
    cp 100
    jr c, .d100
    sub 100
    inc b
    jr .h100
.d100:
    ld c, a
    ld a, b
    or a
    jr nz, .p100
    ld a, $01
    jr .w100
.p100:
    add TILE_0
.w100:
    ld [de], a
    inc de
    ld a, c
WriteDec2AtDE:
    ld b, 0
.h10:
    cp 10
    jr c, .d10
    sub 10
    inc b
    jr .h10
.d10:
    ld c, a
    ld a, b
    add TILE_0
    ld [de], a
    inc de
    ld a, c
    add TILE_0
    ld [de], a
    inc de
    ret

; Clean item name lookup (Input: A = item_id, DE = VRAM dest)
DrawItemNameAtDE:
    ld b, a
    ld hl, ItemNameLookup
.lp:
    ld a, [hl+]
    cp $FF
    jr z, .none
    cp b
    jr z, .found
    inc hl
    inc hl
    jr .lp
.found:
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    jp WriteStrDE
.none:
    ld hl, StrNone
    jp WriteStrDE

DrawSpellNameAtDE:
    ld hl, SpellNamePtrs
    add a
    add l
    ld l, a
    jr nc, .nc
    inc h
.nc:
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    jp WriteStrDE

; ---------------------------------------------------------------------------
; Static Strings & Name Tables
; ---------------------------------------------------------------------------
StrP3MainHdr:   db "FF2 PARTY MENU", 0
StrP3StatusHdr: db "STATUS  L-R:CHAR", 0
StrP3ItemHdr:   db "ITEMS   A:USE", 0
StrP3EquipHdr:  db "EQUIP:", 0
StrP3MagicHdr:  db "MAGIC:", 0
StrP3SaveHdr:   db "SAVE SRAM V2", 0
StrP3LoadHdr:   db "LOAD SRAM V2", 0

StrCmdStatus:   db "Status", 0
StrCmdItem:     db "Item", 0
StrCmdEquip:    db "Equip", 0
StrCmdMagic:    db "Magic", 0
StrCmdSave:     db "Save", 0
StrCmdLoad:     db "Load", 0

StrLblHP:       db "HP:", 0
StrLblMP:       db "MP:", 0
StrLblSTR:      db "STR:", 0
StrLblAGI:      db "AGI:", 0
StrLblSTA:      db "STA:", 0
StrLblINT:      db "INT:", 0
StrLblSPI:      db "SPI:", 0
StrLblMAG:      db "MAG:", 0
StrLblATK:      db "ATK:", 0
StrLblDEF:      db "DEF:", 0
StrLblEVA:      db "EVA:", 0

StrEqRH:        db "R:", 0
StrEqLH:        db "L:", 0
StrEqHD:        db "H:", 0
StrEqBD:        db "B:", 0
StrEqAR:        db "A:", 0
StrEqNew:       db "NEW:", 0

StrSlotPrefix:  db "SLOT ", 0
StrSlotSaved:   db "SAVED", 0
StrSlotEmpty:   db "EMPTY", 0
StrSlotCorrupt: db "CORRUPT", 0
StrNone:        db "None", 0

ItemNameLookup:
    db ITEM_BUCKLER
    dw StrItBuckler
    db ITEM_BRONZE_SHLD
    dw StrItBrzShld
    db ITEM_KNIFE
    dw StrItKnife
    db ITEM_STAFF
    dw StrItStaff
    db ITEM_SPEAR
    dw StrItSpear
    db ITEM_BROADSWORD
    dw StrItBroadSwd
    db ITEM_LONGSWORD
    dw StrItLongSwd
    db ITEM_MYTHRIL_SWD
    dw StrItMythSwd
    db ITEM_AXE
    dw StrItAxe
    db ITEM_BOW
    dw StrItBow
    db ITEM_LEATHER_CAP
    dw StrItLthCap
    db ITEM_BRONZE_HELM
    dw StrItBrzHlm
    db ITEM_ROBE
    dw StrItRobe
    db ITEM_CLOTHES
    dw StrItClothes
    db ITEM_LEATHER_ARM
    dw StrItLthArm
    db ITEM_WHITE_ROBE
    dw StrItWhtRobe
    db ITEM_BRONZE_GLV
    dw StrItBrzGlv
    db ITEM_POTION
    dw StrItPotion
    db ITEM_HIPOTION
    dw StrItHiPot
    db ITEM_ETHER
    dw StrItEther
    db ITEM_ANTIDOTE
    dw StrItAnti
    db ITEM_EYEDROPS
    dw StrItEyeDrp
    db ITEM_GOLDNEEDLE
    dw StrItGoldNdl
    db ITEM_PHOENIX
    dw StrItPhoenix
    db ITEM_ELIXIR
    dw StrItElixir
    db TOME_CURE
    dw StrItTomeCure
    db TOME_FIRE
    dw StrItTomeFire
    db $FF

StrItBuckler:   db "Buckler", 0
StrItBrzShld:   db "Bronze Shld", 0
StrItKnife:     db "Knife", 0
StrItStaff:     db "Staff", 0
StrItSpear:     db "Spear", 0
StrItBroadSwd:  db "Broadsword", 0
StrItLongSwd:   db "Long Sword", 0
StrItMythSwd:   db "Mythril Swd", 0
StrItAxe:       db "Axe", 0
StrItBow:       db "Bow", 0
StrItLthCap:    db "Leather Cap", 0
StrItBrzHlm:    db "Bronze Helm", 0
StrItRobe:      db "Robe", 0
StrItClothes:   db "Clothes", 0
StrItLthArm:    db "Leather Arm", 0
StrItWhtRobe:   db "White Robe", 0
StrItBrzGlv:    db "Bronze Glv", 0
StrItPotion:    db "Potion", 0
StrItHiPot:     db "Hi-Potion", 0
StrItEther:     db "Ether", 0
StrItAnti:      db "Antidote", 0
StrItEyeDrp:    db "Eye Drops", 0
StrItGoldNdl:   db "Gold Needle", 0
StrItPhoenix:   db "Phoenix", 0
StrItElixir:    db "Elixir", 0
StrItTomeCure:  db "Cure Tome", 0
StrItTomeFire:  db "Fire Tome", 0

SpellNamePtrs:
    dw StrNone, StrSpCure, StrSpLife, StrSpEsuna, StrSpTele, StrSpWarp, StrSpFire, StrSpBliz, StrSpThun
StrSpCure: db "Cure", 0
StrSpLife: db "Life", 0
StrSpEsuna: db "Esuna", 0
StrSpTele: db "Teleport", 0
StrSpWarp: db "Warp", 0
StrSpFire: db "Fire", 0
StrSpBliz: db "Blizzard", 0
StrSpThun: db "Thunder", 0
StrP3MainFtr: db "A:Open  B:Exit", 0
StrStWpn:     db "WPN: ", 0
StrStShd:     db "SHD: ", 0
StrStRow:     db "ROW:  F", 0
StrP3StatFtr: db "L-R:Char  B:Back", 0
StrP3MagFtr:  db "A:Cast  B:Back", 0

SECTION "P3MenuWRAMScratch", WRAM0
wP3MenuMode::   db
wP3MenuCur::    db
wP3MenuChar::   db
wP3EqCand::     db
wP3DrawI:       db
