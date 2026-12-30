; Final Fantasy II GBC - Party Menu & Altair Shop/Inn (Bank 10)
; 160x144 (20x18 tiles) FF2 Menu:
;   Left  (0..7,  0..11): Item / Magic / Equip / Status / Order / Save
;   Right (8..19, 0..11): 4-character Party HP + Front/Back Row indicator
;   Bottom(0..19,12..17): Live Status/Equip/Action detail + Gil & Potions
; Altair Shop & Inn:
;   Rest at Inn (15G), Buy Potion (20G), Buy BroadSwd (50G), Leave

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "MenuAndShop", ROMX, BANK[10]

; ---------------------------------------------------------------------------
; CGB Palettes (classic FF2 blue windows + white cursor)
; ---------------------------------------------------------------------------
MenuBGPalettes:
    RGB555  0,  0,  0 ; 0: Black border
    RGB555 16, 20, 26 ; 1: Silver-blue trim
    RGB555  0,  4, 20 ; 2: FF2 Royal Blue interior
    RGB555 31, 31, 31 ; 3: Crisp White text

MenuOBJPalettes:
    RGB555  0,  0,  0
    RGB555  2,  2,  6
    RGB555 24, 24, 28
    RGB555 31, 31, 31

; Fallback initial party if Menu/Shop opened before first battle
MenuInitPartyTable:
    db 30, 30, 10, 10,  8,  6,  6,  1,  0,  1,  0,  0, 0, 1, 0, 0 ; Firion (Knife + Buckler)
    db 25, 25, 15, 15,  5, 10,  5,  1,  0,  1,  0,  0, 0, 0, 0, 0 ; Maria
    db 40, 40,  5,  5, 10,  4,  8,  1,  0,  1,  0,  0, 0, 0, 0, 0 ; Guy
    db 35, 35, 10, 10,  9,  7,  7,  1,  0,  1,  0,  0, 0, 0, 0, 0 ; Leon

EnsurePartyInited::
    ld a, [wPartyInited]
    or a
    jr nz, .checkInv
    ld hl, MenuInitPartyTable
    ld de, wParty
    ld bc, 64
    call MemCopy
    ld a, 100
    ld [wGil], a
    xor a
    ld [wGil + 1], a
    ld a, 1
    ld [wPartyInited], a
.checkInv:
    ld a, [wItemPotions]
    or a
    jr nz, .checkGear
    ld a, 3
    ld [wItemPotions], a
.checkGear:
    ld a, [wOwnedGear]
    or a
    ret nz
    ld a, $05 ; Knife + Buckler
    ld [wOwnedGear], a
    ret

; ---------------------------------------------------------------------------
; Common Screen Init for Menu & Shop
; ---------------------------------------------------------------------------
CommonMenuVRAMInit:
    call WaitVBlankPoll
    xor a
    ldh [rLCDC], a

    call EnsurePartyInited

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

    ld hl, MenuBGPalettes
    ld b, 8
    xor a
    call LoadBGPalettes

    ld hl, MenuOBJPalettes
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

    ld a, 1
    ldh [rVBK], a
    ld a, BANK(CursorTile)
    ld hl, CursorTile
    ld de, _VRAM8000
    ld bc, CursorTileEnd - CursorTile
    call CopyFromBankToVRAM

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
    ret

; ===========================================================================
; PART 1: FF2 PARTY MENU (STATE_MENU)
; ===========================================================================
MenuInit::
    call CommonMenuVRAMInit

    xor a
    ld [wMenuCursor], a
    ld [wMenuSubMode], a

    ; Left Command Window (9x12 at col 0, row 0)
    ld hl, _SCRN0
    ld b, 9
    ld c, 12
    call DrawMenuBox

    ; Right Party Summary Window (11x12 at col 9, row 0)
    ld hl, _SCRN0 + 9
    ld b, 11
    ld c, 12
    call DrawMenuBox

    ; Bottom Detail & Gil Window (20x6 at col 0, row 12)
    ld hl, _SCRN0 + (12 * 32)
    ld b, 20
    ld c, 6
    call DrawMenuBox

    ; Draw 6 Command Labels in Left Window (rows 2, 3, 4, 5, 6, 7, col 2)
    xor a
    ldh [rVBK], a
    ld hl, StrCmdItem
    ld de, _SCRN0 + (2 * 32) + 2
    call Copy6M
    ld hl, StrCmdMagic
    ld de, _SCRN0 + (3 * 32) + 2
    call Copy6M
    ld hl, StrCmdEquip
    ld de, _SCRN0 + (4 * 32) + 2
    call Copy6M
    ld hl, StrCmdStatus
    ld de, _SCRN0 + (5 * 32) + 2
    call Copy6M
    ld hl, StrCmdOrder
    ld de, _SCRN0 + (6 * 32) + 2
    call Copy6M
    ld hl, StrCmdSave
    ld de, _SCRN0 + (7 * 32) + 2
    call Copy6M

    call RefreshMenuPartyPanel
    call DrawMenuFooterStats
    ld hl, StrMenuPrompt
    call DrawBottomLine1
    call UpdateMenuCursorSprite

    xor a
    ld [wMenuSubMode], a
    ld [wJoypadPressed], a
    ld a, LCDCF_ON | LCDCF_BG8000 | LCDCF_BG9800 | LCDCF_OBJ8 | LCDCF_OBJON | LCDCF_BGON
    ldh [rLCDC], a
    ret

MenuUpdate::
    ld a, [wJoypadPressed]
    ld b, a

    ; B (or START in release mode) cancels sub-confirm or exits Menu cleanly
    and PADF_B | PADF_START
    jr z, .chkDown
    ; If START was pressed in debug mode, let legacy M6/confirm handle it only if not B
    ld a, b
    and PADF_B
    jr nz, .doCancelOrExit
    ld a, [wDebugMode]
    or a
    jr nz, .chkDown
.doCancelOrExit:
    ld a, [wMenuSubMode]
    or a
    jr z, .exitMenu
    xor a
    ld [wMenuSubMode], a
    ld hl, StrMenuPrompt
    jp DrawBottomLine1
.exitMenu:
    xor a
    ld [wJoypadPressed], a
    ld a, [wMenuReturnState]
    ld [wGameState], a
    cp STATE_TOWN
    jr z, .retTown
    cp STATE_INTERIOR
    jr z, .retInt
    ld a, 1
    ld [wOwNeedInit], a
    ret
.retTown:
    ld a, 1
    ld [wTownNeedInit], a
    ret
.retInt:
    ld a, 1
    ld [wIntNeedInit], a
    ret

.chkDown:
    ld a, b
    and PADF_DOWN
    jr z, .chkUp
    xor a
    ld [wMenuSubMode], a
    ld a, [wMenuCursor]
    inc a
    cp 6
    jr c, .setC
    xor a
.setC:
    ld [wMenuCursor], a
    jp UpdateMenuCursorSprite

.chkUp:
    ld a, b
    and PADF_UP
    jr z, .chkConfirm
    xor a
    ld [wMenuSubMode], a
    ld a, [wMenuCursor]
    or a
    jr nz, .decC
    ld a, 6
.decC:
    dec a
    ld [wMenuCursor], a
    jp UpdateMenuCursorSprite

.chkConfirm:
    ; ONLY A confirms menu options (START never confirms Item/Save in release mode!)
    ld a, b
    and PADF_A
    ret z

    ld a, [wMenuCursor]
    cp 0
    jp z, .doItem
    cp 1
    jp z, .doMagic
    cp 2
    jp z, .doEquip
    cp 3
    jp z, .doStatus
    cp 4
    jp z, .doOrder
    ; 5 = Save (requires explicit 2-step confirmation in release mode)
    ld a, [wDebugMode]
    or a
    jr nz, .execSave
    ld a, [wMenuSubMode]
    cp 4
    jr z, .execSave
    ld a, 4
    ld [wMenuSubMode], a
    ld hl, StrConfirmSave
    jp DrawBottomLine1
.execSave:
    xor a
    ld [wMenuSubMode], a
    call SaveGameToSRAM
    ld hl, StrMenuSaved
    jp DrawBottomLine1

.doItem:
    ; Release mode: refuse if HP already full, and require explicit 2-step confirmation!
    ld a, [wDebugMode]
    or a
    jr nz, .execItem
    ld a, [wParty + CHAR_HP]
    ld c, a
    ld a, [wParty + CHAR_MAXHP]
    cp c
    jr z, .hpFull
    ld a, [wMenuSubMode]
    cp 2
    jr z, .execItem
    ld a, 2
    ld [wMenuSubMode], a
    ld hl, StrConfirmPot
    jp DrawBottomLine1
.hpFull:
    xor a
    ld [wMenuSubMode], a
    ld hl, StrMenuHPFull
    jp DrawBottomLine1
.execItem:
    xor a
    ld [wMenuSubMode], a
    ; Use 1 Potion on Firion (+15 HP, capped at MaxHP)
    ld a, [wItemPotions]
    or a
    jr z, .noPot
    dec a
    ld [wItemPotions], a
    ld hl, wParty + CHAR_HP
    ld a, [hl]
    add 15
    inc hl
    ld b, [hl] ; MaxHP
    cp b
    jr c, .okP
    ld a, b
.okP:
    dec hl
    ld [hl], a
    call RefreshMenuPartyPanel
    call DrawMenuFooterStats
    ld hl, StrMenuUsedPot
    jp DrawBottomLine1
.noPot:
    ld hl, StrMenuNoPot
    jp DrawBottomLine1

.doMagic:
    ; Release mode: refuse if HP already full, and require explicit 2-step confirmation!
    ld a, [wDebugMode]
    or a
    jr nz, .execMagic
    ld a, [wParty + CHAR_HP]
    ld c, a
    ld a, [wParty + CHAR_MAXHP]
    cp c
    jr z, .hpFull
    ld a, [wMenuSubMode]
    cp 3
    jr z, .execMagic
    ld a, 3
    ld [wMenuSubMode], a
    ld hl, StrConfirmCure
    jp DrawBottomLine1
.execMagic:
    xor a
    ld [wMenuSubMode], a
    ; Maria casts field Cure (-3 MP, +20 HP to Firion)
    ld hl, wParty + 16 + CHAR_MP
    ld a, [hl]
    cp 3
    jr c, .noMP
    sub 3
    ld [hl], a
    ld hl, wParty + CHAR_HP
    ld a, [hl]
    add 20
    inc hl
    ld b, [hl]
    cp b
    jr c, .okC
    ld a, b
.okC:
    dec hl
    ld [hl], a
    call RefreshMenuPartyPanel
    ld hl, StrMenuCastCure
    jp DrawBottomLine1
.noMP:
    ld hl, StrMenuNoMP
    jp DrawBottomLine1

.doEquip:
    ; Toggle Firion's Right-Hand Weapon (0=Knife <-> 1=BroadSwd)
    ld hl, wParty + CHAR_RHAND
    ld a, [hl]
    xor 1
    ld [hl], a
    or a
    jr z, .eqKnife
    ld hl, StrEquipBroad
    jp DrawBottomLine1
.eqKnife:
    ld hl, StrEquipKnife
    jp DrawBottomLine1

.doStatus:
    ; Display Firion's detailed live stats in bottom window!
    ld a, 1
    ld [wMenuSubMode], a
    call DrawFirionStatusDetail
    ret

.doOrder:
    ; Toggle Firion's Row (Front 0 <-> Back 1)
    ld hl, wParty + CHAR_ROW
    ld a, [hl]
    xor 1
    ld [hl], a
    call RefreshMenuPartyPanel
    ld hl, StrRowToggled
    jp DrawBottomLine1

; ---------------------------------------------------------------------------
; Menu Display Helpers
; ---------------------------------------------------------------------------
RefreshMenuPartyPanel:
    xor a
    ldh [rVBK], a
    ld c, 0
    ld de, _SCRN0 + (2 * 32) + 10
.lp:
    push bc
    push de
    ; Skip empty slot (e.g., Leon absent at game start: wPartySlotIds[c] == $FF)
    ld hl, wPartySlotIds
    ld a, c
    add l
    ld l, a
    jr nc, .ncSlot
    inc h
.ncSlot:
    ld a, [hl]
    cp $FF
    jr nz, .slotPresent
    pop de
    jr .nextChar
.slotPresent:
    ; Row indicator ('F' or 'B')
    ld a, c
    swap a
    and $F0
    ld hl, wParty
    add l
    ld l, a
    jr nc, .nc0
    inc h
.nc0:
    push hl
    ; Write up to 6-char custom name from wPartyNames[C * 8] (no stray 'F' prefix)
    ld a, c
    add a
    add a
    add a ; *8
    ld hl, wPartyNames
    add l
    ld l, a
    jr nc, .nc1
    inc h
.nc1:
    ld b, 6
.nmLp:
    ld a, [hl+]
    or a
    jr z, .nmPad
    ld [de], a
    inc de
    dec b
    jr nz, .nmLp
    jr .nmDone
.nmPad:
    ld a, TILE_BLUE
    ld [de], a
    inc de
    dec b
    jr nz, .nmPad
.nmDone:

    ; HP/MaxHP on next row (row + 1)
    pop hl
    pop de
    push de
    push hl
    ld hl, 32
    add hl, de
    ld d, h
    ld e, l
    ld a, TILE_A + 7 ; 'H'
    ld [de], a
    inc de
    ld a, TILE_A + 15 ; 'P'
    ld [de], a
    inc de
    ld a, TILE_BLUE
    ld [de], a
    inc de
    pop hl
    ld a, [hl+] ; HP
    push hl
    call Write2DigM
    ld a, TILE_DASH
    ld [de], a
    inc de
    pop hl
    ld a, [hl] ; MaxHP
    call Write2DigM

    pop de
.nextChar:
    ld hl, 64 ; 2 rows per character
    add hl, de
    ld d, h
    ld e, l
    pop bc
    inc c
    ld a, c
    cp 4
    jr nz, .lp
    ret

DrawMenuFooterStats:
    ; Row 15: "Gil: XXX  Pot: XX "
    xor a
    ldh [rVBK], a
    ld hl, StrFooterTemplate
    ld de, _SCRN0 + (15 * 32) + 1
    call Copy18M
    ; Write 3-digit Gil at col 6..8
    ld a, [wGil]
    ld de, _SCRN0 + (15 * 32) + 6
    call Write3DigM
    ; Write 2-digit Potions at col 16..17
    ld a, [wItemPotions]
    ld de, _SCRN0 + (15 * 32) + 16
    jp Write2DigM

DrawFirionStatusDetail:
    ; Row 13: "FIR STR:XX INT:XX "
    ; Row 14: "VIT:XX WPN:XX MP:XX"
    xor a
    ldh [rVBK], a
    ld hl, StrStatusLine1
    ld de, _SCRN0 + (13 * 32) + 1
    call Copy18M
    ld a, [wParty + CHAR_STR]
    ld de, _SCRN0 + (13 * 32) + 9
    call Write2DigM
    ld a, [wParty + CHAR_INT]
    ld de, _SCRN0 + (13 * 32) + 16
    call Write2DigM

    ld hl, StrStatusLine2
    ld de, _SCRN0 + (14 * 32) + 1
    call Copy18M
    ld a, [wParty + CHAR_VIT]
    ld de, _SCRN0 + (14 * 32) + 5
    call Write2DigM
    ld a, [wParty + CHAR_WPN_XP]
    ld de, _SCRN0 + (14 * 32) + 12
    call Write2DigM
    ld a, [wParty + CHAR_MP]
    ld de, _SCRN0 + (14 * 32) + 17
    jp Write2DigM

DrawBottomLine1:
    xor a
    ldh [rVBK], a
    ld de, _SCRN0 + (13 * 32) + 1
    jp Copy18M

UpdateMenuCursorSprite:
    ld a, [wMenuCursor]
    add a
    add a
    add a ; *8
    add 32 ; row 2 = Y 16 (+16 = 32)
    ld hl, wOAMBuffer
    ld [hl+], a ; Y
    ld a, 16    ; col 1 (+8 = 16)
    ld [hl+], a ; X
    xor a       ; tile $00 in VRAM Bank 1
    ld [hl+], a
    ld a, OAMF_BANK1
    ld [hl+], a
    ret

; ===========================================================================
; PART 2: ALTAIR INN & ITEM SHOP (STATE_SHOP)
; ===========================================================================
ShopInit::
    call CommonMenuVRAMInit

    xor a
    ld [wShopCursor], a

    ; Top Header Box (20x3 at row 0)
    ld hl, _SCRN0
    ld b, 20
    ld c, 3
    call DrawMenuBox

    ; Middle Shop Menu Box (20x9 at row 3)
    ld hl, _SCRN0 + (3 * 32)
    ld b, 20
    ld c, 9
    call DrawMenuBox

    ; Bottom Status & Gil Box (20x6 at row 12)
    ld hl, _SCRN0 + (12 * 32)
    ld b, 20
    ld c, 6
    call DrawMenuBox

    ; Check if authentic NES per-town shop (wActiveShopId >= 1) or legacy M6 shop (0)
    ld a, [wActiveShopId]
    or a
    jr nz, .initNesShop

    xor a
    ldh [rVBK], a
    ld hl, StrShopHeader
    ld de, _SCRN0 + (1 * 32) + 1
    call Copy18M
    ld hl, StrShopItem0
    ld de, _SCRN0 + (5 * 32) + 2
    call Copy16M
    ld hl, StrShopItem1
    ld de, _SCRN0 + (6 * 32) + 2
    call Copy16M
    ld hl, StrShopItem2
    ld de, _SCRN0 + (7 * 32) + 2
    call Copy16M
    ld hl, StrShopItem3
    ld de, _SCRN0 + (8 * 32) + 2
    call Copy16M
    ld hl, StrShopWelcome
    call DrawBottomLine1
    jr .finishShopInit

.initNesShop:
    xor a
    ldh [rVBK], a
    call GetNesShopRecPtr ; HL = &NesShopTable[(wActiveShopId - 1) * 96]
    push hl
    ld de, _SCRN0 + (1 * 32) + 1
    call Copy18M ; 18-byte NES shop header
    pop hl
    ld bc, 20 ; skip 18B hdr + 1B type + 1B cnt -> row 0
    add hl, bc
    ld de, _SCRN0 + (5 * 32) + 2
    call Copy16M
    ld de, _SCRN0 + (6 * 32) + 2
    call Copy16M
    ld de, _SCRN0 + (7 * 32) + 2
    call Copy16M
    ld de, _SCRN0 + (8 * 32) + 2
    call Copy16M
    ; Show Buy/Sell hint for shops, or Welcome for Inn/Sanctuary
    call GetNesShopRecPtr
    ld bc, 18
    add hl, bc
    ld a, [hl] ; shop_type (0..3=Shop, 4=Inn, 5=Sanctuary)
    cp 4
    jr nc, .innMsg
    ld hl, StrShopBuyHint
    call DrawBottomLine1
    jr .finishShopInit
.innMsg:
    ld hl, StrShopInnWelcome
    call DrawBottomLine1

.finishShopInit:
    call DrawMenuFooterStats
    call UpdateShopCursorSprite

    ld a, LCDCF_ON | LCDCF_BG8000 | LCDCF_BG9800 | LCDCF_OBJ8 | LCDCF_OBJON | LCDCF_BGON
    ldh [rLCDC], a
    ret

; Returns HL = &NesShopTable[(wActiveShopId - 1) * 96]
GetNesShopRecPtr:
    ld a, [wActiveShopId]
    dec a
    ld l, a
    ld h, 0
    ; *96 = *64 + *32
    add hl, hl ; *2
    add hl, hl ; *4
    add hl, hl ; *8
    add hl, hl ; *16
    add hl, hl ; *32
    ld d, h
    ld e, l
    add hl, hl ; *64
    add hl, de ; *96
    ld de, NesShopTable
    add hl, de
    ret

ShopUpdate::
    ld a, [wJoypadPressed]
    ld b, a

    and PADF_B
    jr z, .sSelect
    jp ExitShopToTown

.sSelect:
    ; SELECT toggles Buy / Sell mode in Weapon/Armor/Magic/Item shops (never Inn/Sanctuary!)
    ld a, [wActiveShopId]
    or a
    jr z, .sDown
    ld a, b
    and PADF_SELECT
    jr z, .sDown
    call GetNesShopRecPtr
    ld de, 18
    add hl, de
    ld a, [hl] ; shop_type
    cp 4
    jr nc, .sDown ; Inn/Sanctuary has no Sell mode!
    ld a, [wShopMode]
    xor 1
    ld [wShopMode], a
    or a
    ld hl, StrShopBuyHint
    jr z, .showMode
    ld hl, StrShopSellHint
.showMode:
    jp DrawBottomLine1

.sDown:
    ld a, b
    and PADF_DOWN
    jr z, .sUp
    ld a, [wShopCursor]
    inc a
    and 3
    ld [wShopCursor], a
    jp UpdateShopCursorSprite

.sUp:
    ld a, b
    and PADF_UP
    jr z, .sAct
    ld a, [wShopCursor]
    dec a
    and 3
    ld [wShopCursor], a
    jp UpdateShopCursorSprite

.sAct:
    ld a, b
    and PADF_A | PADF_START
    ret z

    ; Branch to authentic NES per-town shop handler if wActiveShopId >= 1!
    ld a, [wActiveShopId]
    or a
    jp nz, .actNesShop

    ld a, [wShopCursor]
    cp 0
    jp z, .buyInn
    cp 1
    jp z, .buyPotion
    cp 2
    jp z, .buySword
    jp ExitShopToTown

.actNesShop:
    call GetNesShopRecPtr
    push hl
    ld de, 18
    add hl, de
    ld a, [hl+] ; A = shop_type (0..5)
    ld c, a     ; C = shop_type
    ld b, [hl]  ; B = item_count (1 for Inn/Sanctuary, 4 for shops)
    pop hl

    ; If Inn/Sanctuary (type >= 4): row 0 = Rest/Revive, row 1+ = Leave
    ld a, c
    cp 4
    jr c, .nesItemShopAct
    ld a, [wShopCursor]
    or a
    jp nz, ExitShopToTown
    ; Read 16-bit Inn/Sanctuary price from rec + 84
    ld de, 84
    add hl, de
    ld e, [hl]
    inc hl
    ld d, [hl]
    call TrySpendGil16
    jp nc, .noGil
    ; Full party HP/MP restore!
    ld c, 4
    ld hl, wParty
.nesHealLp:
    inc hl
    ld a, [hl-]
    ld [hl+], a
    inc hl
    inc hl
    ld a, [hl-]
    ld [hl+], a
    ld de, 13
    add hl, de
    dec c
    jr nz, .nesHealLp
    call DrawMenuFooterStats
    ld hl, StrShopRested
    jp DrawBottomLine1

.nesItemShopAct:
    ; Read 16-bit price for row wShopCursor from rec + 84 + cursor*2
    push bc
    push hl
    ld de, 84
    add hl, de
    ld a, [wShopCursor]
    add a
    add l
    ld l, a
    jr nc, .pNc
    inc h
.pNc:
    ld e, [hl]
    inc hl
    ld d, [hl] ; DE = 16-bit Buy price
    pop hl
    pop bc

    ; Check Sell mode (wShopMode == 1): sell at exact NES Sell price = Buy / 2!
    ld a, [wShopMode]
    or a
    jr nz, .doNesSell

    ; Buy mode: deduct 16-bit Buy price DE
    call TrySpendGil16
    jp nc, .noGil
    ; Credit item/gear cleanly
    ld a, c ; shop_type (0=Wpn, 1=Arm, 2=Mag, 3=Item)
    cp 3
    jr nz, .gotGear
    ld hl, wItemPotions
    inc [hl]
    call DrawMenuFooterStats
    ld hl, StrShopBought
    jp DrawBottomLine1
.gotGear:
    ld a, [wOwnedGear]
    or $02
    ld [wOwnedGear], a
    call DrawMenuFooterStats
    ld hl, StrShopBought
    jp DrawBottomLine1

.doNesSell:
    ; Half-price sell (DE >>= 1) -> add to 16-bit wGil!
    srl d
    rr e
    ld a, [wGil]
    add e
    ld [wGil], a
    ld a, [wGil + 1]
    adc d
    ld [wGil + 1], a
    call DrawMenuFooterStats
    ld hl, StrShopSold
    jp DrawBottomLine1

.buyInn:
    ld a, 15
    call TrySpendGil
    jr nc, .noGil
    ; Restore ALL 4 party members to MaxHP & MaxMP!
    ld c, 4
    ld hl, wParty
.healLp:
    inc hl
    ld a, [hl-] ; MaxHP
    ld [hl+], a ; HP = MaxHP
    inc hl      ; -> MP
    inc hl
    ld a, [hl-] ; MaxMP
    ld [hl+], a ; MP = MaxMP
    ld de, 13
    add hl, de  ; next char (+16 total)
    dec c
    jr nz, .healLp
    call DrawMenuFooterStats
    ld hl, StrShopRested
    jp DrawBottomLine1

.buyPotion:
    ld a, 20
    call TrySpendGil
    jr nc, .noGil
    ld hl, wItemPotions
    inc [hl]
    call DrawMenuFooterStats
    ld hl, StrShopGotPot
    jp DrawBottomLine1

.buySword:
    ld a, 50
    call TrySpendGil
    jr nc, .noGil
    ld a, [wOwnedGear]
    or $02 ; BroadSwd
    ld [wOwnedGear], a
    call DrawMenuFooterStats
    ld hl, StrShopGotSwd
    jp DrawBottomLine1

.noGil:
    ld hl, StrShopNoGil
    jp DrawBottomLine1

; TrySpendGil16 - DE = 16-bit cost. Returns Carry=1 if spent, Carry=0 if insufficient.
TrySpendGil16:
    ld a, [wGil + 1]
    cp d
    jr c, .fail16
    jr nz, .doSub16
    ld a, [wGil]
    cp e
    jr c, .fail16
.doSub16:
    ld a, [wGil]
    sub e
    ld [wGil], a
    ld a, [wGil + 1]
    sbc d
    ld [wGil + 1], a
    scf
    ret
.fail16:
    and a
    ret

; TrySpendGil - A = cost (0..255). Returns Carry=1 if spent, Carry=0 if insufficient.
TrySpendGil:
    ld b, a
    ld a, [wGil + 1]
    or a
    jr nz, .canSpend
    ld a, [wGil]
    cp b
    jr c, .fail
.canSpend:
    ld a, [wGil]
    sub b
    ld [wGil], a
    jr nc, .ok
    ld hl, wGil + 1
    dec [hl]
.ok:
    scf
    ret
.fail:
    and a ; clear carry
    ret

ExitShopToTown:
    ld a, [wShopReturnState]
    cp STATE_INTERIOR
    jr z, .retInt
    ld a, STATE_TOWN
    ld [wGameState], a
    ld a, 1
    ld [wTownNeedInit], a
    ret
.retInt:
    ld a, STATE_INTERIOR
    ld [wGameState], a
    ld a, 1
    ld [wIntNeedInit], a
    ret

UpdateShopCursorSprite:
    ld a, [wShopCursor]
    add a
    add a
    add a
    add 56 ; row 5 = Y 40 (+16 = 56)
    ld hl, wOAMBuffer
    ld [hl+], a
    ld a, 16
    ld [hl+], a
    xor a
    ld [hl+], a
    ld a, OAMF_BANK1
    ld [hl+], a
    ret

; ---------------------------------------------------------------------------
; Shared Drawing & Decimal Utilities
; ---------------------------------------------------------------------------
Copy6M:
    ld b, 6
    jr CopyBM
Copy16M:
    ld b, 16
    jr CopyBM
Copy18M:
    ld b, 18
CopyBM:
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, CopyBM
    ret

Write2DigM:
    ld b, 0
.t:
    cp 10
    jr c, .dt
    sub 10
    inc b
    jr .t
.dt:
    push af
    ld a, b
    add TILE_0
    ld [de], a
    inc de
    pop af
    add TILE_0
    ld [de], a
    inc de
    ret

Write3DigM:
    ld b, 0
.h:
    cp 100
    jr c, .dh
    sub 100
    inc b
    jr .h
.dh:
    push af
    ld a, b
    add TILE_0
    ld [de], a
    inc de
    pop af
    jp Write2DigM

DrawMenuBox:
    ld d, b
    ld e, c
    push hl
    ld a, TILE_WIN_TL
    call PutMBoxTile
    ld b, d
    dec b
    dec b
.tLp:
    ld a, TILE_WIN_T
    call PutMBoxTile
    dec b
    jr nz, .tLp
    ld a, TILE_WIN_TR
    call PutMBoxTile
    pop hl
    ld bc, 32
    add hl, bc
    dec e
    dec e
.mRow:
    push hl
    ld a, TILE_WIN_L
    call PutMBoxTile
    ld b, d
    dec b
    dec b
.mCol:
    ld a, TILE_BLUE
    call PutMBoxTile
    dec b
    jr nz, .mCol
    ld a, TILE_WIN_R
    call PutMBoxTile
    pop hl
    ld bc, 32
    add hl, bc
    dec e
    jr nz, .mRow
    ld a, TILE_WIN_BL
    call PutMBoxTile
    ld b, d
    dec b
    dec b
.bLp:
    ld a, TILE_WIN_B
    call PutMBoxTile
    dec b
    jr nz, .bLp
    ld a, TILE_WIN_BR
    call PutMBoxTile
    xor a
    ldh [rVBK], a
    ret

PutMBoxTile:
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
; Menu & Shop Strings
; ---------------------------------------------------------------------------
NEWCHARMAP menu_m6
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
CHARMAP "-", TILE_DASH
CHARMAP ".", TILE_PERIOD
CHARMAP ":", TILE_COLON
CHARMAP "?", $55

SETCHARMAP menu_m6

StrCmdItem:        db "Item  "
StrCmdMagic:       db "Magic "
StrCmdEquip:       db "Equip "
StrCmdStatus:      db "Status"
StrCmdOrder:       db "Order "
StrCmdSave:        db "Save  "

MenuPartyNames:    db "FIRMARGUYLEO"

StrMenuPrompt:     db "Select menu option"
StrMenuHPFull:     db "HP already full!  "
StrConfirmPot:     db "Use Potion? A:Yes "
StrConfirmCure:    db "Cast Cure?  A:Yes "
StrConfirmSave:    db "Save game?  A:Yes "
StrMenuSaved:      db "Saved to SRAM!    "
StrMenuUsedPot:    db "Potion healed 15! "
StrMenuNoPot:      db "No Potions left!  "
StrMenuCastCure:   db "Maria cast Cure!  "
StrMenuNoMP:       db "Not enough MP!    "
StrEquipBroad:     db "R-Hand: BroadSwd  "
StrEquipKnife:     db "R-Hand: Knife     "
StrRowToggled:     db "Toggled Party Row!"
StrFooterTemplate: db "Gil: 000  Pot: 00 "
StrStatusLine1:    db "FIR STR:00 INT:00 "
StrStatusLine2:    db "VIT:00 WXP:00 M:00"

StrShopHeader:     db "Altair Inn - Shop "
StrShopItem0:      db "Rest Inn    15G "
StrShopItem1:      db "Buy Potion  20G "
StrShopItem2:      db "BroadSwd    50G "
StrShopItem3:      db "Leave           "
StrShopWelcome:    db "Welcome traveler! "
StrShopRested:     db "Rested! Full HPMP!"
StrShopGotPot:     db "Bought a Potion!  "
StrShopGotSwd:     db "Bought BroadSwd!  "
StrShopNoGil:      db "Not enough Gil!   "
StrShopBuyHint:    db "BUY  A:Buy SL:Sell"
StrShopSellHint:   db "SELL A:Sell SL:Buy"
StrShopInnWelcome: db "Stay the night?   "
StrShopBought:     db "Purchased item!   "
StrShopSold:       db "Sold for half Gil!"

INCLUDE "nes_shops.inc"
