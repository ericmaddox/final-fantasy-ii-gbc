; Final Fantasy II GBC - P2 Runtime DTE Dialogue, 18-Char Pagination & Talk/Ask/Item/Leave (Bank 18)
; Expands verbatim compressed NES DTE strings (Banks 6, 10, 13) + Bank 10 tokens ($EF..$FE)
; + custom party names ($10..$13 $02) at runtime into WRAM Bank 4 ($D000-$D3FF, 1 KB buffer).

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "P2DialogueEngine", ROMX, BANK[18]

; Local Menu Font charmap for static UI labels (Talk/Ask/Item/Leave, refusals, key item names)
NEWCHARMAP p2font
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
SETCHARMAP p2font

; ---------------------------------------------------------------------------
; P2ExpandTestStringImpl - expands P2TestStringTable[A] into WRAM4 $D000
; ---------------------------------------------------------------------------
P2ExpandTestStringImpl::
    add a
    ld hl, P2TestStringTable
    add l
    ld l, a
    jr nc, .nc
    inc h
.nc:
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    jp ExpandNESTextToWRAM4

P2TestStringTable:
    dw NesDlg_B6_Locked       ; 0: Bank 6 #0
    dw NesDlg_B6_HildaWR      ; 1: Bank 6 #1
    dw NesDlg_B6_HildaRing    ; 2: Bank 6 #3
    dw NesDlg_B6_Minwu        ; 3: Bank 6 #5
    dw NesDlg_B6_Guard        ; 4: Bank 6 Guard
    dw NesDlg_B10_Mythril     ; 5: Bank 10 +$0942
    dw NesDlg_B10_Emperor     ; 6: Bank 10 +$0B01
    dw NesDlg_B10_DreadLong   ; 7: Bank 10 +$116C (multi-page)
    dw NesDlg_B13_EmperorEnd  ; 8: Bank 13 +$14E3

; ---------------------------------------------------------------------------
; ExpandNESTextToWRAM4 - runtime NES DTE + Token + Party Name expander
;   Input:  HL = compressed NES byte string in Bank 18
;   Output: Null-terminated Menu Font tile IDs in WRAM Bank 4 ($D000-$D3FF)
; ---------------------------------------------------------------------------
ExpandNESTextToWRAM4::
    ld de, $D000
.loop:
    ; Safety guard: stop before $D3FE
    ld a, d
    cp $D3
    jr nz, .noCap
    ld a, e
    cp $FA
    jp nc, .terminate
.noCap:
    ld a, [hl+]
    or a
    jp z, .terminate

    ; $01 = newline / space separator
    cp $01
    jr nz, .chkCtrl10
    ld a, $01 ; Menu Font space
    call .emitTile
    jr .loop

.chkCtrl10:
    ; $10..$13 followed by $02 = Party Member 0..3 custom name from wPartyNames!
    cp $10
    jr c, .chkToken18
    cp $14
    jr nc, .chkSkip16
    ld b, a
    ld a, [hl]
    cp $02
    jr nz, .loop
    inc hl ; consume $02
    ld a, b
    sub $10
    add a
    add a
    add a ; *8
    push hl
    ld hl, wPartyNames
    add l
    ld l, a
    jr nc, .pnNc
    inc h
.pnNc:
.pnLp:
    ld a, [hl+]
    or a
    jr z, .pnDone
    call .emitTile
    jr .pnLp
.pnDone:
    pop hl
    jr .loop

.chkSkip16:
    ; $16 / $0E = NES keyword highlight control -> skip
    cp $16
    jr z, .loop
.chkToken18:
    cp $0E
    jr z, .loop
    cp $18
    jr nz, .chkDTE

    ; $18 <tok>: expand Bank 10 keyword or special token
    ld a, [hl+]
    push hl
    cp $EF
    jr c, .specialTok
    cp $FF
    jr nc, .tokDone
    sub $EF
    add a
    ld hl, NesTokenPtrs
    add l
    ld l, a
    jr nc, .tkNc
    inc h
.tkNc:
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    call .expandSubStr
    jr .tokDone
.specialTok:
    cp $01
    jr nz, .stFynn
    ld hl, StaticTokRing
    call .emitTileStr
    jr .tokDone
.stFynn:
    cp $2F
    jr nz, .stGordon
    ld hl, StaticTokFynn
    call .emitTileStr
    jr .tokDone
.stGordon:
    cp $EB
    jr nz, .tokDone
    ld hl, StaticTokGordon
    call .emitTileStr
.tokDone:
    pop hl
    jp .loop

.chkDTE:
    ; $3C..$6E = 51-entry NES Bank 15 DTE pair!
    cp $3C
    jr c, .chkQuotes
    cp $6F
    jr nc, .chkQuotes
    sub $3C
    ld c, a
    ld b, 0
    push hl
    ld hl, NesDte1
    add hl, bc
    ld a, [hl]
    call NesByteToTile
    or a
    call nz, .emitTile
    ld hl, NesDte2
    add hl, bc
    ld a, [hl]
    call NesByteToTile
    or a
    call nz, .emitTile
    pop hl
    jp .loop

.chkQuotes:
    cp $78
    jr z, .emitApos
    cp $79
    jr z, .emitApos
    ; Contractions: $DE='s, $DF='l, $E0='t, $E3='r, $E4='v
    cp $DE
    jr nz, .chkDF
    ld a, TILE_APOS
    call .emitTile
    ld a, $46 ; 's'
    call .emitTile
    jp .loop
.chkDF:
    cp $DF
    jr nz, .chkE0
    ld a, TILE_APOS
    call .emitTile
    ld a, $3F ; 'l'
    call .emitTile
    jp .loop
.chkE0:
    cp $E0
    jr nz, .chkE1
    ld a, TILE_APOS
    call .emitTile
    ld a, $47 ; 't'
    call .emitTile
    jp .loop
.chkE1:
    cp $E1
    jr nz, .chkE2
    ld a, TILE_APOS
    call .emitTile
    ld a, $37 ; 'd'
    call .emitTile
    jp .loop
.chkE2:
    cp $E2
    jr nz, .chkE3
    ld a, TILE_APOS
    call .emitTile
    ld a, $40 ; 'm'
    call .emitTile
    jp .loop
.chkE3:
    cp $E3
    jr nz, .chkE4
    ld a, TILE_APOS
    call .emitTile
    ld a, $45 ; 'r'
    call .emitTile
    jp .loop
.chkE4:
    cp $E4
    jr nz, .plainChar
    ld a, TILE_APOS
    call .emitTile
    ld a, $49 ; 'v'
    call .emitTile
    jp .loop

.emitApos:
    ld a, TILE_APOS
    call .emitTile
    jp .loop

.plainChar:
    call NesByteToTile
    or a
    call nz, .emitTile
    jp .loop

.terminate:
    xor a
    push hl
    ld h, d
    ld l, e
    call WriteWRAM4HL
    pop hl
    ret

; Expand a null-terminated Bank 10 token (may contain DTE $3C..$6E and $DE)
.expandSubStr:
    ld a, [hl+]
    or a
    ret z
    cp $3C
    jr c, .esChkDE
    cp $6F
    jr nc, .esChkDE
    sub $3C
    ld c, a
    ld b, 0
    push hl
    ld hl, NesDte1
    add hl, bc
    ld a, [hl]
    call NesByteToTile
    or a
    call nz, .emitTile
    ld hl, NesDte2
    add hl, bc
    ld a, [hl]
    call NesByteToTile
    or a
    call nz, .emitTile
    pop hl
    jr .expandSubStr
.esChkDE:
    cp $DE
    jr nz, .esPlain
    ld a, TILE_APOS
    call .emitTile
    ld a, $46 ; 's'
    call .emitTile
    jr .expandSubStr
.esPlain:
    call NesByteToTile
    or a
    call nz, .emitTile
    jr .expandSubStr

; Emit pre-encoded Menu Font tile string (null-terminated) into WRAM4 at DE
.emitTileStr:
    ld a, [hl+]
    or a
    ret z
    call .emitTile
    jr .emitTileStr

; Emit single tile A into WRAM4[DE], increment DE
.emitTile:
    push hl
    ld h, d
    ld l, e
    call WriteWRAM4HL
    inc de
    pop hl
    ret

; Convert raw NES char byte A -> GBC Menu Font tile ID (0 = ignore)
NesByteToTile:
    cp $FF
    jr nz, .notSp
    ld a, $01 ; Menu Font blue space
    ret
.notSp:
    cp $80
    jr c, .ignore
    cp $BE
    jr nc, .punct
    ; $80..$BD maps linearly: $80->'0'($10), $8A->'A'($1A), $A4->'a'($34)!
    sub $70
    ret
.punct:
    cp $C7
    jr nc, .ignore
    ; $BE..$C6 -> $4E..$56 linearly!
    sub $70
    ret
.ignore:
    xor a
    ret

; Copy pre-encoded Menu Font tile string HL directly to WRAM4 $D000
LoadTileStrToWRAM4:
    ld de, $D000
.lp:
    ld a, [hl+]
    push hl
    ld h, d
    ld l, e
    call WriteWRAM4HL
    pop hl
    inc de
    or a
    jr nz, .lp
    ret

; ---------------------------------------------------------------------------
; P2DialogueOpenImpl - opens Talk/Ask/Item/Leave window for NPC ID in A
; ---------------------------------------------------------------------------
P2DialogueOpenImpl::
    ld [wP2DlgNpcId], a
    call SyncP7FlagsIntoP2
    xor a
    ld [wP2DlgCursor], a
    ld a, P2DLG_MENU
    ld [wP2DlgMode], a

    ; Show Window at bottom of screen (rWY = 96, rWX = 7)
    ld a, 7
    ldh [rWX], a
    ld a, 96
    ld [wWinY], a
    ldh [rWY], a
    ldh a, [rLCDC]
    or LCDCF_WINON | LCDCF_WIN9C00
    ldh [rLCDC], a

    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderActionMenu

; ---------------------------------------------------------------------------
; P2DialogueUpdateImpl - handles input in Talk/Ask/Item/Leave, Lists, and Text
; ---------------------------------------------------------------------------
P2DialogueUpdateImpl::
    ld a, [wP2DlgMode]
    cp P2DLG_MENU
    jp z, .updMenu
    cp P2DLG_ASK_LIST
    jp z, .updAskList
    cp P2DLG_ITEM_LIST
    jp z, .updItemList
    cp P2DLG_TEXT
    jp z, .updText
    ret

; --- Mode 1: Talk / Ask / Item / Leave ---
.updMenu:
    ld a, [wJoypadPressed]
    bit 6, a ; Up
    jr nz, .mUp
    bit 7, a ; Down
    jr nz, .mDown
    bit 1, a ; B = Leave
    jp nz, CloseP2Dialogue
    bit 0, a ; A = Confirm
    jr nz, .mConfirm
    ret
.mUp:
    ld a, [wP2DlgCursor]
    dec a
    and 3
    ld [wP2DlgCursor], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderActionMenu
.mDown:
    ld a, [wP2DlgCursor]
    inc a
    and 3
    ld [wP2DlgCursor], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderActionMenu

.mConfirm:
    ld a, [wP2DlgCursor]
    or a
    jp z, HandleTalk
    cp 1
    jp z, OpenAskList
    cp 2
    jp z, OpenItemList
    jp CloseP2Dialogue

; --- Mode 2: Learned Keywords List ---
.updAskList:
    ld a, [wJoypadPressed]
    bit 6, a ; Up
    jr nz, .alUp
    bit 7, a ; Down
    jr nz, .alDown
    bit 1, a ; B -> back to Talk/Ask/Item/Leave
    jr nz, .backToMenu
    bit 0, a ; A -> ask selected keyword
    jp nz, HandleAskKeyword
    ret
.alUp:
    ld a, [wP2DlgCursor]
    or a
    ret z
    dec a
    ld [wP2DlgCursor], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderAskList
.alDown:
    ld a, [wP2ListCount]
    ld b, a
    ld a, [wP2DlgCursor]
    inc a
    cp b
    ret nc
    ld [wP2DlgCursor], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderAskList

; --- Mode 3: Owned Key Items List ---
.updItemList:
    ld a, [wJoypadPressed]
    bit 6, a ; Up
    jr nz, .ilUp
    bit 7, a ; Down
    jr nz, .ilDown
    bit 1, a ; B -> back to Talk/Ask/Item/Leave
    jr nz, .backToMenu
    bit 0, a ; A -> show selected key item
    jp nz, HandleShowKeyItem
    ret
.ilUp:
    ld a, [wP2DlgCursor]
    or a
    ret z
    dec a
    ld [wP2DlgCursor], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderItemList
.ilDown:
    ld a, [wP2ListCount]
    ld b, a
    ld a, [wP2DlgCursor]
    inc a
    cp b
    ret nc
    ld [wP2DlgCursor], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderItemList

.backToMenu:
    xor a
    ld [wP2DlgCursor], a
    ld a, P2DLG_MENU
    ld [wP2DlgMode], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderActionMenu

; --- Mode 4: Paginated WRAM4 Text ---
.updText:
    ld a, [wJoypadPressed]
    and $03 ; A or B
    ret z
    ld a, [wP2DlgHasMore]
    or a
    jr z, CloseP2Dialogue
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderWRAM4Page

CloseP2Dialogue:
    xor a
    ld [wP2DlgMode], a
    ld [wP2DlgHasMore], a
    ld a, 144
    ld [wWinY], a
    ldh [rWY], a
    ldh a, [rLCDC]
    and ~(LCDCF_WINON)
    ldh [rLCDC], a
    ld a, SFX_CONFIRM
    jp PlaySFX

; ---------------------------------------------------------------------------
; NPC Event Handlers (Altair Opening Flow + All Keywords & Key Items)
; ---------------------------------------------------------------------------
HandleTalk:
    ld a, [wP2DlgNpcId]
    or a
    jr z, .talkHilda
    cp 1
    jr z, .talkGuard
    cp 2
    jr z, .talkMinwu
    ; Distinct per-NPC NES Bank 6/10 dialogues (npc_id 3..9)
    sub 3
    cp 7
    jr c, .tblOk
    xor a
.tblOk:
    add a
    ld hl, .townTalkPtrs
    add l
    ld l, a
    jr nc, .tblNc
    inc h
.tblNc:
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    jp StartNESTextDialogue

.townTalkPtrs:
    dw NesDlg_B10_DreadLong  ; 3: Altair Dreadnought speech
    dw NesDlg_B10_Mythril    ; 4: Mythril hint
    dw NesDlg_B10_Emperor    ; 5: Overthrow the Emperor
    dw NesDlg_B6_Guard       ; 6: Rebel guard
    dw NesDlg_B6_Minwu       ; 7: Minwu lore
    dw NesDlg_B6_Locked      ; 8: Locked door / caution
    dw NesDlg_B6_HildaWR     ; 9: Wild Rose rumor

.talkHilda:
    ; Hilda teaches 'Wild Rose' (Bank 6 #1) and sets KWF_WILD_ROSE!
    ld a, [wLearnedKeywords]
    or KWF_WILD_ROSE
    ld [wLearnedKeywords], a
    call SyncP2FlagsToP7
    ld a, SFX_KEYWORD
    call PlaySFX
    ld hl, NesDlg_B6_HildaWR
    jp StartNESTextDialogue

.talkGuard:
    ld hl, NesDlg_B6_Guard
    jp StartNESTextDialogue

.talkMinwu:
    ld hl, NesDlg_B6_Minwu
    jp StartNESTextDialogue

; --- Ask Keyword ---
OpenAskList:
    ; Populate wP2ListIds from wLearnedKeywords (0..7) and wLearnedKeywordsHi (8..15)
    ld hl, wP2ListIds
    xor a
    ld [wP2ListCount], a
    ld b, 0 ; bit index 0..15
    ld a, [wLearnedKeywords]
    call .scanAskByte
    ld a, [wLearnedKeywordsHi]
    call .scanAskByte
    jr .doneAskScan

.scanAskByte:
    ld c, a
    ld d, 8
.scanAskLp:
    srl c
    jr nc, .nextAskBit
    ld [hl], b
    inc hl
    ld a, [wP2ListCount]
    inc a
    ld [wP2ListCount], a
.nextAskBit:
    inc b
    dec d
    jr nz, .scanAskLp
    ret

.doneAskScan:

    ld a, [wP2ListCount]
    or a
    jr nz, .hasKw
    ld hl, StrNoKeywords
    jp StartTileTextDialogue
.hasKw:
    xor a
    ld [wP2DlgCursor], a
    ld a, P2DLG_ASK_LIST
    ld [wP2DlgMode], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderAskList

HandleAskKeyword:
    ; Look up selected keyword ID = wP2ListIds[wP2DlgCursor]
    ld a, [wP2DlgCursor]
    ld hl, wP2ListIds
    add l
    ld l, a
    jr nc, .kwNc
    inc h
.kwNc:
    ld b, [hl] ; B = keyword index (0..11)
    ld a, [wP2DlgNpcId]
    ld c, a    ; C = npc_id

    ; Search AskResponseTable: (db npc_id, kw_id, flags; dw ptr), terminated by $FF
    ld hl, AskResponseTable
.askScan:
    ld a, [hl]
    cp $FF
    jr z, .refuseAsk
    cp c
    jr nz, .askNext
    inc hl
    ld a, [hl]
    cp b
    jr nz, .askSkip3
    inc hl
    ld a, [hl+] ; flags: bit0=grant Scott's Ring, bit1=tile string
    push af
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    pop af
    bit 0, a
    jr z, .askNoRing
    push hl
    ld a, [wStoryFlags]
    or STORYF_ALTAIR_PW
    ld [wStoryFlags], a
    ld a, [wKeyItemsLo]
    or KEYITEM_RING
    ld [wKeyItemsLo], a
    call SyncP2FlagsToP7
    ld a, SFX_KEYWORD
    call PlaySFX
    pop hl
    jp StartTileTextDialogue
.askNoRing:
    bit 1, a
    jp nz, StartTileTextDialogue
    jp StartNESTextDialogue
.askNext:
    inc hl
.askSkip3:
    inc hl
    inc hl
    inc hl
    inc hl
    jr .askScan

.refuseAsk:
    ld hl, StrRefuseAsk
    jp StartTileTextDialogue

; Table-driven NES Bank 6 Ask responses (db npc_id, kw_id, flags; dw text_ptr)
; flags: bit0=Guard gives Scott's Ring + tile string, bit1=tile string, 0=NES Bank 6 DTE
AskResponseTable:
    db 0, 0, 2 ; Hilda Ask Wild Rose -> B6 #2
    dw StrHildaAskWR
    db 1, 0, 1 ; Guard Ask Wild Rose -> grants Scott's Ring
    dw StrGuardGivesRing
    db 3, 1, 0 ; Town NPC 3 Ask Mythril -> B6 #4
    dw NesDlg_B6_Id004
    db 0, 2, 0 ; Hilda Ask Dreadnought -> B6 #7
    dw NesDlg_B6_Id007
    db 0, 3, 0 ; Hilda Ask Airship -> B6 #8
    dw NesDlg_B6_Id008
    db 0, 4, 0 ; Hilda Ask Sunfire -> B6 #16
    dw NesDlg_B6_Id016
    db 0, 5, 0 ; Hilda Ask Goddess's Bell -> B6 #15
    dw NesDlg_B6_Id015
    db 0, 6, 0 ; Hilda Ask Mysidia -> B6 #28
    dw NesDlg_B6_Id028
    db 0, 7, 0 ; Hilda Ask Ultima Tome -> B6 #75
    dw NesDlg_B6_Id075
    db 0, 8, 0 ; Hilda Ask Dragoon -> B6 #30
    dw NesDlg_B6_Id030
    db 0, 9, 0 ; Hilda Ask Wyvern -> B6 #31
    dw NesDlg_B6_Id031
    db 0, 10, 0 ; Hilda Ask Cyclone -> B6 #39
    dw NesDlg_B6_Id039
    db 0, 11, 0 ; Hilda Ask Jade Passage -> B6 #47
    dw NesDlg_B6_Id047
    db 0, 1, 0 ; Hilda Ask Mythril -> B6 #9
    dw NesDlg_B6_Id009
    db 1, 1, 0 ; Guard Ask Mythril -> B6 #4
    dw NesDlg_B6_Id004
    db 2, 0, 0 ; Minwu Ask Wild Rose -> B6 #5
    dw NesDlg_B6_Id005
    db 2, 4, 0 ; Minwu Ask Sunfire -> B6 #132
    dw NesDlg_B6_Id132
    db 2, 5, 0 ; Minwu Ask Goddess's Bell -> B6 #131
    dw NesDlg_B6_Id131
    db 3, 2, 0 ; Town NPC 3 Ask Dreadnought -> B6 #6
    dw NesDlg_B6_Id006
    db 3, 3, 0 ; Town NPC 3 Ask Airship -> B6 #138
    dw NesDlg_B6_Id138
    db 4, 1, 0 ; Town NPC 4 Ask Mythril -> B6 #9
    dw NesDlg_B6_Id009
    db 4, 4, 0 ; Town NPC 4 Ask Sunfire -> B6 #56
    dw NesDlg_B6_Id056
    db 5, 6, 0 ; Town NPC 5 Ask Mysidia -> B6 #117
    dw NesDlg_B6_Id117
    db 5, 7, 0 ; Town NPC 5 Ask Ultima Tome -> B6 #151
    dw NesDlg_B6_Id151
    db 6, 8, 0 ; Town NPC 6 Ask Dragoon -> B6 #122
    dw NesDlg_B6_Id122
    db 6, 9, 0 ; Town NPC 6 Ask Wyvern -> B6 #68
    dw NesDlg_B6_Id068
    db 7, 10, 0 ; Town NPC 7 Ask Cyclone -> B6 #80
    dw NesDlg_B6_Id080
    db 7, 11, 0 ; Town NPC 7 Ask Jade Passage -> B6 #198
    dw NesDlg_B6_Id198
    db $FF

; --- Show Key Item ---
OpenItemList:
    ; Populate wP2ListIds from wKeyItemsLo (0..7) and wKeyItemsHi (8..15)
    ld hl, wP2ListIds
    xor a
    ld [wP2ListCount], a
    ld b, 0 ; bit index 0..15
    ld a, [wKeyItemsLo]
    call .scanKiByte
    ld a, [wKeyItemsHi]
    call .scanKiByte
    jr .doneKiScan

.scanKiByte:
    ld c, a
    ld d, 8
.scanKiLp:
    srl c
    jr nc, .nextKiBit
    ld [hl], b
    inc hl
    ld a, [wP2ListCount]
    inc a
    ld [wP2ListCount], a
.nextKiBit:
    inc b
    dec d
    jr nz, .scanKiLp
    ret

.doneKiScan:

    ld a, [wP2ListCount]
    or a
    jr nz, .hasKi
    ld hl, StrNoKeyItems
    jp StartTileTextDialogue
.hasKi:
    xor a
    ld [wP2DlgCursor], a
    ld a, P2DLG_ITEM_LIST
    ld [wP2DlgMode], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp RenderItemList

HandleShowKeyItem:
    ld a, [wP2DlgCursor]
    ld hl, wP2ListIds
    add l
    ld l, a
    jr nc, .kiNc
    inc h
.kiNc:
    ld b, [hl] ; B = key item index (0..10)
    ld a, [wP2DlgNpcId]
    ld c, a    ; C = npc_id

    ; Search ItemResponseTable: (db npc_id, ki_id, flags; dw ptr), terminated by $FF
    ld hl, ItemResponseTable
.itemScan:
    ld a, [hl]
    cp $FF
    jr z, .refuseItem
    cp c
    jr nz, .itemNext
    inc hl
    ld a, [hl]
    cp b
    jr nz, .itemSkip3
    inc hl
    ld a, [hl+] ; flags: bit0=Minwu joins slot 3
    push af
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    pop af
    bit 0, a
    jr z, .itemNoJoin
    push hl
    ld a, CHAR_ID_MINWU
    ld [wPartySlotIds + 3], a
    ld hl, StrNameMinwu
    ld de, wPartyNames + 24
    ld bc, 8
    call MemCopy
    call SyncP2FlagsToP7
    ld a, SFX_KEYWORD
    call PlaySFX
    pop hl
.itemNoJoin:
    jp StartNESTextDialogue
.itemNext:
    inc hl
.itemSkip3:
    inc hl
    inc hl
    inc hl
    inc hl
    jr .itemScan

.refuseItem:
    ld hl, StrRefuseItem
    jp StartTileTextDialogue

; Table-driven NES Bank 6 Item-show responses (db npc_id, ki_id, flags; dw text_ptr)
; flags: bit0=Minwu joins slot 3 + sync P7
ItemResponseTable:
    db 0, 0, 1 ; Hilda Item Scott's Ring -> B6 #3 (Minwu joins)
    dw NesDlg_B6_HildaRing
    db 3, 1, 0 ; Town/Tobul Item Mythril -> B6 #9
    dw NesDlg_B6_Id009
    db 0, 2, 0 ; Hilda Item Snowcraft -> B6 #108
    dw NesDlg_B6_Id108
    db 0, 3, 0 ; Hilda Item Goddess's Bell -> B6 #19
    dw NesDlg_B6_Id019
    db 0, 4, 0 ; Hilda Item Egil's Torch -> B6 #210
    dw NesDlg_B6_Id210
    db 0, 5, 0 ; Hilda Item Sunfire -> B6 #66
    dw NesDlg_B6_Id066
    db 0, 6, 0 ; Hilda Item Wyvern -> B6 #40
    dw NesDlg_B6_Id040
    db 0, 7, 0 ; Hilda Item Crystal Rod -> B6 #35
    dw NesDlg_B6_Id035
    db 0, 8, 0 ; Hilda Item Ultima Tome -> B6 #123
    dw NesDlg_B6_Id123
    db 1, 9, 0 ; Guard Item Pass -> B6 #11
    dw NesDlg_B6_Id011
    db 2, 10, 0 ; Minwu Item Canoe -> B6 #51
    dw NesDlg_B6_Id051
    db $FF

; ---------------------------------------------------------------------------
; SyncP7FlagsIntoP2 / SyncP2FlagsToP7 - keep WRAM0 P2 mirrors synced with WRAM3 P7 (SRAM v2)
; ---------------------------------------------------------------------------
SyncP7FlagsIntoP2:
    ld hl, P7_KW_LO
    call ReadWRAM3HL
    ld b, a
    ld a, [wLearnedKeywords]
    or b
    ld [wLearnedKeywords], a
    ld hl, P7_KW_HI
    call ReadWRAM3HL
    ld b, a
    ld a, [wLearnedKeywordsHi]
    or b
    ld [wLearnedKeywordsHi], a
    ld hl, P7_KEY_LO
    call ReadWRAM3HL
    ld b, a
    ld a, [wKeyItemsLo]
    or b
    ld [wKeyItemsLo], a
    ld hl, P7_KEY_HI
    call ReadWRAM3HL
    ld b, a
    ld a, [wKeyItemsHi]
    or b
    ld [wKeyItemsHi], a
    ret

SyncP2FlagsToP7:
    ld hl, P7_KW_LO
    call ReadWRAM3HL
    ld b, a
    ld a, [wLearnedKeywords]
    or b
    call WriteWRAM3HL
    ld hl, P7_KW_HI
    call ReadWRAM3HL
    ld b, a
    ld a, [wLearnedKeywordsHi]
    or b
    call WriteWRAM3HL
    ld hl, P7_KEY_LO
    call ReadWRAM3HL
    ld b, a
    ld a, [wKeyItemsLo]
    or b
    call WriteWRAM3HL
    ld hl, P7_KEY_HI
    call ReadWRAM3HL
    ld b, a
    ld a, [wKeyItemsHi]
    or b
    call WriteWRAM3HL
    ret

; ---------------------------------------------------------------------------
; StartNESTextDialogue / StartTileTextDialogue - begin paginated WRAM4 text
; ---------------------------------------------------------------------------
StartNESTextDialogue:
    call ExpandNESTextToWRAM4
    jr StartPaginationCommon

StartTileTextDialogue:
    call LoadTileStrToWRAM4

StartPaginationCommon:
    xor a
    ld [wP2DlgPageOff], a
    ld [wP2DlgPageOff + 1], a
    ld a, P2DLG_TEXT
    ld [wP2DlgMode], a
    jp RenderWRAM4Page

; ---------------------------------------------------------------------------
; Window Rendering Helpers (_SCRN1 $9C00, 20x6 FF2 Blue Box)
; ---------------------------------------------------------------------------
DrawBlueWindowFrame:
    call WaitVBlank
    xor a
    ldh [rVBK], a

    ; Row 0: TL + 18*T + TR
    ld hl, _SCRN1
    ld a, TILE_WIN_TL
    ld [hl+], a
    ld b, 18
    ld a, TILE_WIN_T
.r0:
    ld [hl+], a
    dec b
    jr nz, .r0
    ld a, TILE_WIN_TR
    ld [hl], a

    ; Rows 1..4: L + 18*BLUE + R
    ld c, 4
    ld de, _SCRN1 + 32
.midRows:
    ld h, d
    ld l, e
    ld a, TILE_WIN_L
    ld [hl+], a
    ld b, 18
    ld a, TILE_BLUE
.mr:
    ld [hl+], a
    dec b
    jr nz, .mr
    ld a, TILE_WIN_R
    ld [hl], a
    ld hl, 32
    add hl, de
    ld d, h
    ld e, l
    dec c
    jr nz, .midRows

    ; Row 5: BL + 18*B + BR
    ld h, d
    ld l, e
    ld a, TILE_WIN_BL
    ld [hl+], a
    ld b, 18
    ld a, TILE_WIN_B
.r5:
    ld [hl+], a
    dec b
    jr nz, .r5
    ld a, TILE_WIN_BR
    ld [hl], a

    ; Set CGB attribute BGPAL 0 for all 6x20 window tiles
    ld a, 1
    ldh [rVBK], a
    ld c, 6
    ld de, _SCRN1
.attrRow:
    ld h, d
    ld l, e
    ld b, 20
    xor a
.attrCol:
    ld [hl+], a
    dec b
    jr nz, .attrCol
    ld hl, 32
    add hl, de
    ld d, h
    ld e, l
    dec c
    jr nz, .attrRow
    xor a
    ldh [rVBK], a
    ret

; Wait for LCD Mode 0 (HBlank) or Mode 1 (VBlank) so VRAM writes never drop
WaitVRAMReady:
    ldh a, [rSTAT]
    and $02 ; bit 1 set during Mode 2 (OAM) / Mode 3 (VRAM locked)
    jr nz, WaitVRAMReady
    ret

; Write null-terminated tile string HL to _SCRN1 at DE (VBK 0, VRAM-safe)
WriteWinStr:
    ld a, [hl+]
    or a
    ret z
    ld c, a
    call WaitVRAMReady
    ld a, c
    ld [de], a
    inc de
    jr WriteWinStr

RenderActionMenu:
    call DrawBlueWindowFrame
    ld de, _SCRN1 + 32 * 1 + 3
    ld hl, StrMenuTalk
    call WriteWinStr
    ld de, _SCRN1 + 32 * 2 + 3
    ld hl, StrMenuAsk
    call WriteWinStr
    ld de, _SCRN1 + 32 * 3 + 3
    ld hl, StrMenuItem
    call WriteWinStr
    ld de, _SCRN1 + 32 * 4 + 3
    ld hl, StrMenuLeave
    call WriteWinStr

    ; Draw '>' cursor at row (1 + wP2DlgCursor), col 1
    ld a, [wP2DlgCursor]
    inc a
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl ; *32
    ld de, _SCRN1 + 1
    add hl, de
    ld a, $52 ; '-' / arrow marker (or TILE_EXCL)
    ld [hl], a
    ret

RenderAskList:
    call DrawBlueWindowFrame
    ; 4-row sliding scroll window: if cursor >= 4, first visible = cursor - 3
    ld a, [wP2DlgCursor]
    cp 4
    jr c, .noScroll
    sub 3
    jr .setScroll
.noScroll:
    xor a
.setScroll:
    ld [wP2TmpRow], a
    xor a
    ld [wP2TmpIdx], a
.lp:
    ld a, [wP2TmpIdx]
    cp 4
    ret nc
    ld b, a             ; b = visible row (0..3)
    ld a, [wP2TmpRow]
    add b
    ld c, a             ; c = entry index (scroll + row)
    ld a, [wP2ListCount]
    cp c
    ret c
    ret z

    ; Compute row addr = _SCRN1 + (visible_row+1)*32 + 3
    ld a, b
    inc a
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, _SCRN1 + 3
    add hl, de
    ld d, h
    ld e, l

    ; Cursor check against entry index c
    ld a, [wP2DlgCursor]
    cp c
    jr nz, .noCur
    dec de
    dec de
    call WaitVRAMReady
    ld a, $52
    ld [de], a
    inc de
    inc de
.noCur:
    ; Look up keyword label string via wP2ListIds[c]
    ld hl, wP2ListIds
    ld a, l
    add c
    ld l, a
    jr nc, .lNc
    inc h
.lNc:
    ld a, [hl]
    add a
    ld hl, KeywordLabelPtrs
    add l
    ld l, a
    jr nc, .pNc
    inc h
.pNc:
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    call WriteWinStr

    ld a, [wP2TmpIdx]
    inc a
    ld [wP2TmpIdx], a
    jr .lp

RenderItemList:
    call DrawBlueWindowFrame
    ; 4-row sliding scroll window: if cursor >= 4, first visible = cursor - 3
    ld a, [wP2DlgCursor]
    cp 4
    jr c, .noScroll
    sub 3
    jr .setScroll
.noScroll:
    xor a
.setScroll:
    ld [wP2TmpRow], a
    xor a
    ld [wP2TmpIdx], a
.lp:
    ld a, [wP2TmpIdx]
    cp 4
    ret nc
    ld b, a             ; b = visible row (0..3)
    ld a, [wP2TmpRow]
    add b
    ld c, a             ; c = entry index (scroll + row)
    ld a, [wP2ListCount]
    cp c
    ret c
    ret z

    ld a, b
    inc a
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, _SCRN1 + 3
    add hl, de
    ld d, h
    ld e, l

    ld a, [wP2DlgCursor]
    cp c
    jr nz, .noCur
    dec de
    dec de
    call WaitVRAMReady
    ld a, $52
    ld [de], a
    inc de
    inc de
.noCur:
    ld hl, wP2ListIds
    ld a, l
    add c
    ld l, a
    jr nc, .lNc
    inc h
.lNc:
    ld a, [hl]
    add a
    ld hl, KeyItemLabelPtrs
    add l
    ld l, a
    jr nc, .pNc
    inc h
.pNc:
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    call WriteWinStr

    ld a, [wP2TmpIdx]
    inc a
    ld [wP2TmpIdx], a
    jr .lp

; ---------------------------------------------------------------------------
; RenderWRAM4Page - renders 3 lines x 18 chars word-wrapped from WRAM4 $D000+off
; ---------------------------------------------------------------------------
RenderWRAM4Page:
    call DrawBlueWindowFrame

    ; HL = $D000 + wP2DlgPageOff
    ld a, [wP2DlgPageOff]
    ld l, a
    ld a, [wP2DlgPageOff + 1]
    add $D0
    ld h, a

    ld a, 0
    ld [wP2TmpRow], a ; 0, 1, 2 (3 lines per page)
.lineLoop:
    ; Skip leading spaces on each line
.skipSp:
    call ReadWRAM4HL
    or a
    jp z, .pageDone
    cp $01
    jr nz, .measureLine
    inc hl
    jr .skipSp

.measureLine:
    ; Scan up to 18 chars; track last space offset in C (0 = none)
    push hl
    ld b, 0 ; chars scanned (0..18)
    ld c, 0 ; last space index (1..18)
.scan18:
    call ReadWRAM4HL
    or a
    jr z, .scanEnd
    cp $01
    jr nz, .notSp
    ld c, b
.notSp:
    inc hl
    inc b
    ld a, b
    cp 18
    jr nz, .scan18

    ; Reached 18 chars: check if 19th char is end or space
    call ReadWRAM4HL
    or a
    jr z, .scanEnd
    cp $01
    jr z, .scanEnd
    ; Mid-word! Wrap at last space if C > 0
    ld a, c
    or a
    jr z, .scanEnd
    ld b, c
.scanEnd:
    pop hl ; HL = start of this line in WRAM4; B = line length (1..18)

    ; Compute VRAM dest DE = _SCRN1 + (wP2TmpRow + 1)*32 + 1
    push hl
    ld a, [wP2TmpRow]
    inc a
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, _SCRN1 + 1
    add hl, de
    ld d, h
    ld e, l
    pop hl

    ; Blit B tiles from WRAM4[HL] to _SCRN1[DE] (VRAM-safe on strict hardware/mGBA!)
.blitLp:
    ld a, b
    or a
    jr z, .lineNext
    call ReadWRAM4HL
    ld c, a
    call WaitVRAMReady
    ld a, c
    ld [de], a
    inc hl
    inc de
    dec b
    jr .blitLp

.lineNext:
    ld a, [wP2TmpRow]
    inc a
    ld [wP2TmpRow], a
    cp 3
    jp nz, .lineLoop

.pageDone:
    ; Skip trailing spaces before checking if more text remains
.skipTrail:
    call ReadWRAM4HL
    cp $01
    jr nz, .chkMore
    inc hl
    jr .skipTrail
.chkMore:
    ; Save updated page offset = HL - $D000
    ld a, l
    ld [wP2DlgPageOff], a
    ld a, h
    sub $D0
    ld [wP2DlgPageOff + 1], a

    call ReadWRAM4HL
    or a
    jr z, .noMore
    ld a, 1
    ld [wP2DlgHasMore], a
    ; Draw '...' continuation prompt at (18, 4) (VRAM-safe)
    call WaitVRAMReady
    ld a, TILE_ELLIPSIS
    ld [_SCRN1 + 32 * 4 + 18], a
    ret
.noMore:
    xor a
    ld [wP2DlgHasMore], a
    ret

; ---------------------------------------------------------------------------
; Static Labels, Refusals & Extracted Verbatim NES DTE Data
; ---------------------------------------------------------------------------
StrMenuTalk:        db "Talk", 0
StrMenuAsk:         db "Ask", 0
StrMenuItem:        db "Item", 0
StrMenuLeave:       db "Leave", 0
StrNoKeywords:      db "No keywords yet.", 0
StrNoKeyItems:      db "No key items.", 0
StrRefuseAsk:       db "I don't know anything about that.", 0
StrRefuseItem:      db "I have no use for that.", 0
StrHildaAskWR:      db "Hilda:Give the password to our Rebel HQ guard for Scott's Ring.", 0
StrGuardGivesRing:  db "Guard:Wild Rose! Take Scott's Ring to Princess Hilda!", 0
StrNameMinwu:       db "Minwu", 0, 0, 0

StaticTokRing:      db "Ring", 0
StaticTokFynn:      db "Fynn", 0
StaticTokGordon:    db "Gordon", 0

KeywordLabelPtrs:
    dw KwLbl0, KwLbl1, KwLbl2, KwLbl3, KwLbl4, KwLbl5, KwLbl6, KwLbl7
    dw KwLbl8, KwLbl9, KwLbl10, KwLbl11, KwLblRsv, KwLblRsv, KwLblRsv, KwLblRsv
KwLbl0: db "Wild Rose", 0
KwLbl1: db "Mythril", 0
KwLbl2: db "Dreadnought", 0
KwLbl3: db "Airship", 0
KwLbl4: db "Sunfire", 0
KwLbl5: db "Goddess Bell", 0
KwLbl6: db "Mysidia", 0
KwLbl7: db "Ultima Tome", 0
; Bits 8..11 match P7_KW_HI ($D1F7) in src/constants.inc:31; bits 12..15 unused
KwLbl8: db "Dragoon", 0
KwLbl9: db "Wyvern", 0
KwLbl10: db "Cyclone", 0
KwLbl11: db "Jade", 0
KwLblRsv: db "Unused", 0

KeyItemLabelPtrs:
    dw KiLbl0, KiLbl1, KiLbl2, KiLbl3, KiLbl4, KiLbl5, KiLbl6, KiLbl7
    dw KiLbl8, KiLbl9, KiLbl10, KiLblRsv, KiLblRsv, KiLblRsv, KiLblRsv, KiLblRsv
; Unified canonical order matching P7_KEY_LO ($D1F4) / P7_KEY_HI ($D1F5)
KiLbl0:  db "Scott's Ring", 0
KiLbl1:  db "Mythril", 0
KiLbl2:  db "Snowcraft", 0
KiLbl3:  db "Goddess Bell", 0
KiLbl4:  db "Egil's Torch", 0
KiLbl5:  db "Sunfire", 0
KiLbl6:  db "Wyvern", 0
KiLbl7:  db "Crystal Rod", 0
KiLbl8:  db "Ultima Tome", 0
KiLbl9:  db "Pass", 0
KiLbl10: db "Canoe", 0
KiLblRsv: db "Unused", 0

; Verbatim NES Bank 15 DTE tables, Bank 10 tokens, and Banks 6/10/13 compressed dialogue!
NesDte1::           INCBIN "nes_dte1.bin"
NesDte2::           INCBIN "nes_dte2.bin"
INCLUDE "nes_tokens.inc"
INCLUDE "nes_dialogue_p2.inc"

SECTION "P2DialogueWRAMScratch", WRAM0
wP2ListCount:       db
wP2ListIds:         ds 16
wP2TmpIdx:          db
wP2TmpRow:          db
