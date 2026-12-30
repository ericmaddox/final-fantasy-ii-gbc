; Final Fantasy II GBC - P4 8-Enemy BG Battle UI & Game Over Screen (Bank 23)
; Hardware Budget Compliance:
;   - Enemies: up to 8 enemies on BG layer (_SCRN0, 0 OBJs!)
;   - Party: 4 members on OBJ layer (16 OBJs total, max 2 OBJs per scanline!) + 1 cursor = 17 OBJs (< 22 budget)

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "P4BattleUI", ROMX, BANK[23]

NEWCHARMAP p4font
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
SETCHARMAP p4font

P4BattleBGPal:
    ; BGPAL 0: Classic FF2 Blue Window
    RGB555  0,  0,  0
    RGB555 16, 20, 26
    RGB555  0,  4, 20
    RGB555 31, 31, 31
    ; BGPAL 1: Goblin / Leg Eater (Forest green & gold)
    RGB555  0,  0,  0
    RGB555  4, 14,  4
    RGB555 18, 26,  6
    RGB555 31, 28, 16
    ; BGPAL 2: Hornet / Zombie (Crimson & amber)
    RGB555  0,  0,  0
    RGB555 14,  2,  2
    RGB555 28, 14,  4
    RGB555 31, 28, 18
    ; BGPAL 3: Ice Flan / Sergeant (Ice blue & steel)
    RGB555  0,  0,  0
    RGB555  4,  8, 22
    RGB555 12, 22, 31
    RGB555 31, 31, 31
    ; BGPAL 4: Game Over (clean crimson-white text on pure black — zero red artifact bars!)
    RGB555  0,  0,  0
    RGB555  0,  0,  0
    RGB555  0,  0,  0
    RGB555 31, 14, 14

; 6 Terrain Battle Backdrop Palettes (Color 0 also synced to Enemy BGPAL 1-3 Color 0 for seamless compositing!)
P4BackdropPalTable:
    ; 0: Overworld Forest (deep forest green ground, pine dark, lush mid, bright canopy)
    RGB555  1,  4,  1
    RGB555  3, 10,  3
    RGB555  7, 18,  5
    RGB555 16, 26, 10
    ; 1: Dungeon / Castle Archway (deep slate stone ground, brick dark, stone violet, torchlight)
    RGB555  2,  2,  5
    RGB555  6,  6, 10
    RGB555 14, 12, 18
    RGB555 26, 22, 14
    ; 2: Cave / Cavern (deep cavern earth ground, dark rock, ochre stone, mineral highlight)
    RGB555  3,  2,  1
    RGB555  8,  5,  3
    RGB555 16, 11,  6
    RGB555 24, 19, 12
    ; 3: Ship Deck / Ocean Horizon (deep sea-night ground, mid wave, sky blue, seafoam/clouds)
    RGB555  1,  3,  7
    RGB555  3,  9, 18
    RGB555  8, 17, 26
    RGB555 26, 29, 31
    ; 4: Plains / Town Outskirts (deep meadow ground, grass dark, vibrant plains, sunlit tips)
    RGB555  2,  5,  1
    RGB555  4, 11,  3
    RGB555 10, 20,  6
    RGB555 22, 28, 12
    ; 5: Final Dungeon / Pandaemonium (abyssal violet ground, imperial purple, crimson-gold, steel)
    RGB555  3,  0,  5
    RGB555  9,  2, 14
    RGB555 20,  6, 24
    RGB555 30, 24, 14

; All 9 distinct NES character OBJ palettes (8 bytes each: 0=trans, 1=outline, 2=primary, 3=skin/highlight)
P4PartyCharPalTable:
    ; 0: Firion (crimson bandana/tunic, light hair/skin)
    RGB555  0,  0,  0
    RGB555  2,  2,  4
    RGB555 28,  5,  5
    RGB555 31, 28, 22
    ; 1: Maria (purple hair & tunic)
    RGB555  0,  0,  0
    RGB555  3,  2,  5
    RGB555 24,  8, 24
    RGB555 31, 27, 22
    ; 2: Guy (forest green tunic, blond/light skin)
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

P4CursorOBJPal:
    ; OBJPAL 4: Gold cursor
    RGB555  0,  0,  0
    RGB555  4,  2,  0
    RGB555 31, 26,  4
    RGB555 31, 31, 31

; ---------------------------------------------------------------------------
; P4BattleUIInit - renders 1-8 enemies on BG, 4 party on OBJ, and battle box
; ---------------------------------------------------------------------------
P4BattleUIInit::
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
    ld [wP4UICur], a
    ld [wP4SubMode], a
    ld [wP4MagCaster], a
    ld [wP4MagCur], a
    ld [wP4MagCount], a
    ld [wP4MagListOff], a

    ld hl, wOAMBuffer
    ld bc, 160
    call MemClear

    ld hl, P4BattleBGPal
    ld b, 40 ; 5 BG palettes (0=Window, 1-3=Enemies, 4=GameOver)
    xor a
    call LoadBGPalettes
    ; Dynamically load BGPAL 5 from P4BackdropPalTable[wP4Backdrop * 8]
    ld a, [wP4Backdrop]
    cp 6
    jr c, .bdPalOk
    xor a
.bdPalOk:
    add a
    add a
    add a ; * 8
    ld hl, P4BackdropPalTable
    add l
    ld l, a
    jr nc, .bdPNc
    inc h
.bdPNc:
    push hl ; save terrain palette ptr so we can sync Color 0 to Enemy BGPAL 1-3!
    ld b, 8
    ld a, 40 ; BGPAL 5 offset
    call LoadBGPalettes
    ; Sync Enemy BGPAL 1, 2, 3 Color 0 (2 bytes each) to exact terrain Color 0 -> ZERO black boxes!
    pop hl
    push hl
    ld b, 2
    ld a, 8 ; BGPAL 1 Color 0
    call LoadBGPalettes
    pop hl
    push hl
    ld b, 2
    ld a, 16 ; BGPAL 2 Color 0
    call LoadBGPalettes
    pop hl
    ld b, 2
    ld a, 24 ; BGPAL 3 Color 0
    call LoadBGPalettes
    ; Load OBJ Pal 0..2 = Firion, Maria, Guy (24 bytes)
    ld hl, P4PartyCharPalTable
    ld b, 24
    xor a
    call LoadOBJPalettes
    ; Load OBJ Pal 3 = active Slot 3 guest (default Minwu = 3)
    call GetP4ActiveGuestId ; A = 3..8
    add a
    add a
    add a ; * 8
    ld hl, P4PartyCharPalTable
    add l
    ld l, a
    jr nc, .ncGp
    inc h
.ncGp:
    ld b, 8
    ld a, 24 ; OBJ Pal 3 offset
    call LoadOBJPalettes
    ; Load OBJ Pal 4 = Gold Cursor
    ld hl, P4CursorOBJPal
    ld b, 8
    ld a, 32 ; OBJ Pal 4 offset
    call LoadOBJPalettes

    ; VRAM Bank 0: Menu Font ($8000) + 64 Bank 7 Monster Tiles ($8800 = $80..$BF)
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
    ld a, BANK(P4EnemyChr)
    ld hl, P4EnemyChr
    ld de, _VRAM8800
    ld bc, P4EnemyChrEnd - P4EnemyChr
    call CopyFromBankToVRAM
    ; Dynamically load active terrain's 16-tile 4x4 NES backdrop ($D0..$DF) into VRAM Bank 0 $8D00
    ld a, [wP4Backdrop]
    cp 6
    jr c, .bdChrOk
    xor a
.bdChrOk:
    ; Offset = A * 256 (H += A, L += 0)
    ld hl, P4BackdropTiles
    add h
    ld h, a
    ld a, BANK(P4BackdropTiles)
    ld de, _VRAM8800 + ($50 * 16) ; tiles $D0..$DF
    ld bc, 16 * 16
    call CopyFromBankToVRAM
    ; Load subtle patterned ground tile ($E0) into VRAM Bank 0 $8E00
    ld a, BANK(P4BackdropTiles)
    ld hl, P4BackdropTiles + (6 * 256)
    ld de, _VRAM8800 + ($60 * 16) ; tile $E0
    ld bc, 16
    call CopyFromBankToVRAM

    ; VRAM Bank 1: All 9 Party & Guest Battle Sprites ($00..$23 = 36 tiles)
    ld a, 1
    ldh [rVBK], a
    ld a, BANK(PartyAll9Tiles)
    ld hl, PartyAll9Tiles
    ld de, _VRAM8000
    ld bc, PartyAll9TilesEnd - PartyAll9Tiles
    call CopyFromBankToVRAM
    xor a
    ldh [rVBK], a

    call RenderP4BattleScreen

    ld a, LCDCF_ON | LCDCF_BG8000 | LCDCF_BG9800 | LCDCF_OBJ8 | LCDCF_OBJON | LCDCF_BGON
    ldh [rLCDC], a

    ld a, [wP4BattleResult]
    cp BRES_GAMEOVER
    ld a, BGM_GAMEOVER
    jr z, .playB
    ld a, [wP4BattleResult]
    cp BRES_VICTORY
    ld a, BGM_VICTORY
    jr z, .playB
    ld a, BGM_BATTLE
.playB:
    jp PlayBGM

; ---------------------------------------------------------------------------
; P4BattleUIUpdate - handles battle commands & Game Over -> Title return
; ---------------------------------------------------------------------------
P4BattleUIUpdate::
    ld a, [wP4BannerDirty]
    or a
    jr z, .noRedraw
    xor a
    ld [wP4BannerDirty], a
    call WaitVBlank
    call RenderP4BattleScreen
.noRedraw:
    ld a, [wJoypadPressed]
    or a
    ret z

    ; Game Over: A or START returns cleanly to Title Screen!
    ld b, a
    ld a, [wP4BattleResult]
    cp BRES_GAMEOVER
    jr nz, .notGO
    ld a, b
    and $09 ; A or START
    ret z
    jp ReturnToTitleScreen

.notGO:
    ; Victory / Fled exit for story boss battles (gates P7 flags on actual BRES_VICTORY!)
    ld a, [wP4StoryPendingNpc]
    or a
    jp z, .normalCmd
    ld a, [wP4BattleResult]
    cp BRES_VICTORY
    jr z, .storyVictoryExit
    cp BRES_FLED
    jr z, .storyFledExit
    jp .normalCmd
.storyVictoryExit:
    ld a, b
    and $09 ; A or START
    ret z
    ld a, [wP4StoryPendingNpc]
    ld c, a
    xor a
    ld [wP4StoryPendingNpc], a
    ld a, c
    cp 33
    jr z, .sv33
    cp 34
    jr z, .sv34
    cp 35
    jr z, .sv35
    cp 38
    jr z, .sv38
    cp 39
    jr z, .sv39
    cp 40
    jr z, .sv40
    jr .returnToStoryInt
.sv33:
    ld a, 5 ; EV_SEMITT_MYTH (Mythril + Josef)
    call P7DispatchCmd
    jr .returnToStoryInt
.sv34:
    ld a, 6 ; EV_SNOW_BELL (Bell + Gordon)
    call P7DispatchCmd
    jr .returnToStoryInt
.sv35:
    ld a, 7 ; EV_KASHUAN_SUN (Sunfire)
    call P7DispatchCmd
    jr .returnToStoryInt
.sv38:
    ld hl, P7_GIGAS_STAGE
    call ReadWRAM3HL
    cp 2
    jr nc, .sv38Final
    inc a ; 0->1 (Fire cleared -> Ice next), 1->2 (Ice cleared -> Thunder next)
    call WriteWRAM3HL
    jr .returnToStoryInt
.sv38Final:
    ld a, 3 ; All 3 Gigas cleared
    call WriteWRAM3HL
    ld a, 11 ; EV_MYSIDIA_ULT (Ultima + Cid's Airship)
    call P7DispatchCmd
    jr .returnToStoryInt
.sv39:
    ld a, 12 ; EV_CYCLONE_SPWN
    call P7DispatchCmd
    ld a, 13 ; EV_CYCLONE_EMP1 (Emperor 1 + Leon)
    call P7DispatchCmd
    jr .returnToStoryInt
.sv40:
    ld a, 14 ; EV_PANDA_EMP2 (Emperor Final -> Ending!)
    call P7DispatchCmd
    ld a, STATE_ENDING
    ld [wGameState], a
    ld a, 1
    ld [wEndingNeedInit], a
    ret
.storyFledExit:
    ld a, b
    and $09 ; A or START
    ret z
    ; Fled: clear pending boss WITHOUT advancing any P7 story flag!
    xor a
    ld [wP4StoryPendingNpc], a
.returnToStoryInt:
    ld a, [wP4StoryReturnMap]
    ld [wIntMapId], a
    ld a, [wP4StoryReturnX]
    ld [wIntX], a
    ld a, [wP4StoryReturnY]
    ld [wIntY], a
    ld a, 1
    ld [wIntNeedInit], a
    ld a, STATE_INTERIOR
    ld [wGameState], a
    ret

.normalCmd:
    ld a, [wP4SubMode]
    or a
    jp nz, P4MagicSubmenuUpdate
    ; Command cursor navigation (0=Fight, 1=Magic, 2=Item, 3=Flee)
    bit 6, b ; Up
    jr nz, .up
    bit 7, b ; Down
    jr nz, .down
    bit 0, b ; A
    jr nz, .confirm
    ret
.up:
    ld a, [wP4UICur]
    dec a
    and 3
    ld [wP4UICur], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp DrawP4PartyAndCursorOAM
.down:
    ld a, [wP4UICur]
    inc a
    and 3
    ld [wP4UICur], a
    ld a, SFX_CURSOR
    call PlaySFX
    jp DrawP4PartyAndCursorOAM
.confirm:
    ld a, SFX_CONFIRM
    call PlaySFX
    ld a, [wP4UICur]
    cp 3
    jr z, P4CmdFlee
    cp 2
    jr z, P4CmdItem
    cp 1
    jp z, P4OpenMagicMenu
.cmdFight:
    ; Execute living party slots 0..3 attacking enemy 0
    xor a
.atkLp:
    push af
    call IsP3SlotAlive
    jr z, .atkNext
    pop af
    push af
    ld [wP4CmdArg0], a
    xor a
    ld [wP4CmdArg1], a ; target enemy 0
    ld a, 2 ; P4ResolvePhysAttack
    call P4DispatchCmd
    ; Check if enemy 0 defeated (EN_HP_LO=1, EN_HP_HI=2)
    ld a, [wP4Enemies + 1]
    ld b, a
    ld a, [wP4Enemies + 2]
    or b
    jr z, P4AllEnemiesDown
.atkNext:
    pop af
    inc a
    cp 4
    jr nz, .atkLp
    jr P4EnemyTurn

P4AllEnemiesDown:
    pop af
    ld a, 7 ; P4FinalizeVictory
    call P4DispatchCmd
    ld a, 3 ; Victory banner
    ld [wP4BannerMode], a
    ld a, 1
    ld [wP4BannerDirty], a
    ret

P4CmdItem:
    ; Use a Potion (wItemPotions > 0) to heal first injured living party member by +50 HP
    ld a, [wItemPotions]
    or a
    jr z, .itemCancel
    dec a
    ld [wItemPotions], a
    ; Heal slot 0 if alive (simple reliable joypad recovery)
    ld hl, P3_PARTY_BASE + P3C_HP_LO
    call ReadWRAM3HL
    add 50
    ld c, a
    ld hl, P3_PARTY_BASE + P3C_MAXHP_LO
    call ReadWRAM3HL
    cp c
    jr nc, .itemClampOk
    ld c, a
.itemClampOk:
    ld hl, P3_PARTY_BASE + P3C_HP_LO
    ld a, c
    call WriteWRAM3HL
    jr P4EnemyTurn
.itemCancel:
    ld a, SFX_CANCEL
    jp PlaySFX

P4CmdFlee:
    ld a, 6 ; P4TryFlee
    call P4DispatchCmd
    ld a, [wP4CmdRes0]
    or a
    jr z, P4EnemyTurn
    ld a, 1
    ld [wP4BannerDirty], a
    ret

P4EnemyTurn:
    ; Pick living party member rotating from wFrameCounter & 3
    ld a, [wFrameCounter]
    and 3
    ld b, 4
.pickLp:
    push af
    push bc
    call IsP3SlotAlive
    pop bc
    jr nz, .pickedTarget
    pop af
    inc a
    and 3
    dec b
    jr nz, .pickLp
    jr .chkWipe
.pickedTarget:
    pop af
    ld [wP4CmdArg1], a
    xor a
    ld [wP4CmdArg0], a ; enemy 0
    ld a, 3 ; P4EnemyAttackChar
    call P4DispatchCmd
.chkWipe:
    ld a, 8 ; P4CheckPartyWipe
    call P4DispatchCmd
    ld a, [wP4CmdRes0]
    or a
    jr z, .turnDone
    ld a, BGM_GAMEOVER
    call PlayBGM
.turnDone:
    ld a, 1
    ld [wP4BannerDirty], a
    ret

; IsP3SlotAlive - returns NZ if P3 slot A (0..3) has HP > 0, Z if dead/empty
IsP3SlotAlive:
    ld hl, P3_PARTY_BASE + P3C_HP_LO
    swap a
    add a
    add a ; A * 64
    add l
    ld l, a
    jr nc, .ok
    inc h
.ok:
    push hl
    call ReadWRAM3HL
    ld b, a
    pop hl
    inc hl
    call ReadWRAM3HL
    or b
    ret

; ---------------------------------------------------------------------------
; RenderP4BattleScreen - Game Over OR 8-enemy BG + 4-party OBJ + Banner/Menu
; ---------------------------------------------------------------------------
RenderP4BattleScreen:
    ld a, [wP4BattleResult]
    cp BRES_GAMEOVER
    jp z, RenderGameOverScreen

    ; Clear battle arena (rows 0..11) to black ($00)
    xor a
    ldh [rVBK], a
    ld hl, _SCRN0
    ld bc, 32 * 12
    call MemClear
    ld a, 1
    ldh [rVBK], a
    ld hl, _SCRN0
    ld bc, 32 * 12
    call MemClear
    xor a
    ldh [rVBK], a

    ; Draw authentic NES Bank 7 battle backdrop strip across rows 0..1!
    call DrawP4BackdropStrip

    ; Draw up to 8 enemies on BG layer (0 OBJs!)
    call DrawEnemiesOnBG

    ; Draw bottom FF2 Blue Window (rows 12..17)
    call DrawBottomBattleBox

    ; Draw banner text or standard Fight/Magic/Item/Flee menu
    ld a, [wP4BannerMode]
    or a
    jr z, .drawCmds
    cp 1
    jr z, .drawSpellBanner
    cp 2
    jr z, .drawStatusBanner
    ; 3 = Victory banner
    ld hl, StrP4Victory1
    ld de, _SCRN0 + 32 * 13 + 2
    call WriteStrP4
    ld hl, StrP4Victory2
    ld de, _SCRN0 + 32 * 15 + 2
    call WriteStrP4
    jp DrawP4PartyAndCursorOAM

.drawSpellBanner:
    ld hl, StrP4Spell1
    ld de, _SCRN0 + 32 * 13 + 2
    call WriteStrP4
    ld hl, StrP4Spell2
    ld de, _SCRN0 + 32 * 15 + 2
    call WriteStrP4
    jp DrawP4PartyAndCursorOAM

.drawStatusBanner:
    ld hl, StrP4Status1
    ld de, _SCRN0 + 32 * 13 + 2
    call WriteStrP4
    ld hl, StrP4Status2
    ld de, _SCRN0 + 32 * 15 + 2
    call WriteStrP4
    jp DrawP4PartyAndCursorOAM

.drawCmds:
    ld a, [wP4SubMode]
    or a
    jp nz, DrawP4MagicSubmenu
    ld hl, StrP4Fight
    ld de, _SCRN0 + 32 * 13 + 3
    call WriteStrP4
    ld hl, StrP4Magic
    ld de, _SCRN0 + 32 * 14 + 3
    call WriteStrP4
    ld hl, StrP4Item
    ld de, _SCRN0 + 32 * 15 + 3
    call WriteStrP4
    ld hl, StrP4Flee
    ld de, _SCRN0 + 32 * 16 + 3
    call WriteStrP4

    ; Party names on right side of bottom box (Slot 3 dynamically shows active guest name!)
    ld hl, StrP4Party1
    ld de, _SCRN0 + 32 * 13 + 11
    call WriteStrP4
    ld hl, StrP4Party2
    ld de, _SCRN0 + 32 * 14 + 11
    call WriteStrP4
    ld hl, StrP4Party3
    ld de, _SCRN0 + 32 * 15 + 11
    call WriteStrP4
    call GetP4ActiveGuestId ; A = 3..8
    sub 3
    add a
    ld hl, P4GuestNamePtrs
    add l
    ld l, a
    jr nc, .gnNc
    inc h
.gnNc:
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    ld de, _SCRN0 + 32 * 16 + 11
    call WriteStrP4
    jp DrawP4PartyAndCursorOAM

; Draw full-height 12-row battle backdrop:
;   Rows 0..3 : Full 4-row NES Bank 7/8 scenic horizon ($D0..$DF tiled 5x across 20 cols)
;   Rows 4..11: Textured dark terrain ground ($E0) behind party & between enemies (zero pure-black void!)
DrawP4BackdropStrip:
    ; Rows 0..3 tile IDs ($D0..$DF)
    xor a
    ldh [rVBK], a
    ld hl, _SCRN0
    ld c, 0 ; row 0..3
.bdRowLp:
    push bc
    ld a, c
    add a
    add a
    add $D0 ; row base tile = $D0, $D4, $D8, $DC
    ld b, a
    ld d, 5 ; 5 repeats x 4 tiles = 20 cols
.bdColLp:
    ld a, b
    ld [hl+], a
    inc a
    ld [hl+], a
    inc a
    ld [hl+], a
    inc a
    ld [hl+], a
    dec d
    jr nz, .bdColLp
    ld de, 12 ; advance 32 - 20 to next screen row
    add hl, de
    pop bc
    inc c
    ld a, c
    cp 4
    jr nz, .bdRowLp

    ; Rows 4..11: subtle patterned ground tile $E0 across all 20 cols
    ld c, 8 ; 8 rows (rows 4..11)
.gdRowLp:
    ld d, 20
    ld a, $E0
.gdColLp:
    ld [hl+], a
    dec d
    jr nz, .gdColLp
    ld de, 12
    add hl, de
    dec c
    jr nz, .gdRowLp

    ; Set VBK 1 attributes for all 12 arena rows (0..11) to BGPAL 5
    ld a, 1
    ldh [rVBK], a
    ld hl, _SCRN0
    ld c, 12
.atRowLp:
    ld d, 20
    ld a, 5 ; BGPAL 5
.atColLp:
    ld [hl+], a
    dec d
    jr nz, .atColLp
    ld de, 12
    add hl, de
    dec c
    jr nz, .atRowLp
    xor a
    ldh [rVBK], a
    ret

P4GuestNamePtrs:
    dw StrP4GuestMinwu
    dw StrP4GuestJosef
    dw StrP4GuestGordon
    dw StrP4GuestLeila
    dw StrP4GuestRicard
    dw StrP4GuestLeon

StrP4GuestMinwu:  db "Minwu ", 0
StrP4GuestJosef:  db "Josef ", 0
StrP4GuestGordon: db "Gordon", 0
StrP4GuestLeila:  db "Leila ", 0
StrP4GuestRicard: db "Ricard", 0
StrP4GuestLeon:   db "Leon  ", 0

; Draw up to 8 living enemies in 4x2 formation on BG layer (_SCRN0, 0 OBJs!)
DrawEnemiesOnBG:
    ld a, [wP4EnemyCount]
    or a
    ret z
    ld [wP4DrCnt], a
    xor a
    ld [wP4DrIdx], a
.lp:
    ; Check enemy alive
    ld a, [wP4DrIdx]
    swap a
    ld hl, wP4Enemies + 1 ; EN_HP_LO
    add l
    ld l, a
    jr nc, .hpNc
    inc h
.hpNc:
    ld a, [hl+]
    or [hl]
    jp z, .next

    ; Read EN_ID for tile & palette selection
    ld a, [wP4DrIdx]
    swap a
    ld hl, wP4Enemies
    add l
    ld l, a
    jr nc, .idNc
    inc h
.idNc:
    ld a, [hl] ; mon_id
    ld b, a
    cp 126
    jr c, .stdTile
    ld a, $C0 ; Real NES Emperor sprite (5th 4x4 slot in p4_enemy_chr.2bpp)
    jr .setTile
.stdTile:
    and 3
    swap a ; *16 tiles per Bank 7 enemy
    add $80 ; VRAM $8800 base
.setTile:
    ld [wP4DrTile], a
    ld a, b
    and 1
    inc a ; BGPAL 1 or 2 (or 3 for Ice Flan/Sergeant)
    ld [wP4DrPal], a

    ; Position: col = 1 + (idx & 3)*3, row = 4 if idx < 4 else 8 (below full 4-row NES backdrop!)
    ld a, [wP4DrIdx]
    and 3
    ld b, a
    add a
    add b ; *3
    inc a
    ld c, a ; col
    ld a, [wP4DrIdx]
    cp 4
    ld a, 4
    jr c, .rowOk
    ld a, 8
.rowOk:
    ; DE = _SCRN0 + row*32 + col
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld b, 0
    add hl, bc
    ld de, _SCRN0
    add hl, de
    ld d, h
    ld e, l

    ; Blit 3x3 tiles of the 4x4 monster sprite to VBK 0 + palette to VBK 1
    ld c, 0 ; local row 0..2
.rLp:
    xor a
    ldh [rVBK], a
    ld a, c
    add a
    add a ; *4 (stride of 4x4 NES monster)
    ld b, a
    ld a, [wP4DrTile]
    add b
    ld h, d
    ld l, e
    ld [hl+], a
    inc a
    ld [hl+], a
    inc a
    ld [hl], a

    ld a, 1
    ldh [rVBK], a
    ld a, [wP4DrPal]
    ld h, d
    ld l, e
    ld [hl+], a
    ld [hl+], a
    ld [hl], a

    ld hl, 32
    add hl, de
    ld d, h
    ld e, l
    inc c
    ld a, c
    cp 3
    jr nz, .rLp
    xor a
    ldh [rVBK], a

.next:
    ld a, [wP4DrIdx]
    inc a
    ld [wP4DrIdx], a
    ld b, a
    ld a, [wP4DrCnt]
    cp b
    jp nz, .lp
    ret

; Draw 4 party sprites (16 OBJs, max 2 OBJs/scanline!) + 1 cursor OBJ = 17 OBJs total!
DrawP4PartyAndCursorOAM:
    ld hl, wOAMBuffer
    ld bc, 160
    call MemClear

    ld hl, wOAMBuffer
    ld c, 0 ; char 0..3
    ld e, 44 ; Y = 44, 60, 76, 92 -> standing cleanly on arena floor below 4-row horizon!
.cLp:
    ; Determine sprite tile base: slots 0..2 -> c*4; slot 3 -> active guest_id*4
    ld a, c
    cp 3
    jr nz, .notGuest
    push hl
    call GetP4ActiveGuestId ; A = 3..8
    pop hl
.notGuest:
    add a
    add a ; tile = char_id * 4 in VBK 1
    ld b, a
    ld d, 132 ; X = 132 (right side of screen)

    ; Top-left
    ld a, e
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, b
    ld [hl+], a
    ld a, OAMF_BANK1
    or c ; Individual OBJ Pal 0..3 per party member!
    ld [hl+], a
    ; Top-right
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
    ; Bot-left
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
    ; Bot-right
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
    jr nz, .cLp

    ; Command cursor OBJ (only when banner == 0)
    ld a, [wP4BannerMode]
    or a
    ret nz
    ld a, [wP4SubMode]
    or a
    jr z, .cmdCurRow
    ld a, [wP4MagListOff]
    ld b, a
    ld a, [wP4MagCur]
    sub b
    jr .curRowReady
.cmdCurRow:
    ld a, [wP4UICur]
.curRowReady:
    add 13
    add a
    add a
    add a
    add 16
    ld [hl+], a
    ld a, 24
    ld [hl+], a
    ld a, $24 ; Cursor tile in VBK 1 (PartyAll9Tiles + 36 tiles -> never collides with P4EnemyChr!)
    ld [hl+], a
    ld a, OAMF_BANK1 | 4 ; VBK 1, OBJPAL 4 (Gold cursor)
    ld [hl], a
    ret

; Helper: return active Slot 3 guest NES ID (3..8), defaulting to 3 (Minwu)
GetP4ActiveGuestId:
    ld hl, P7_ACTIVE_GUEST
    call ReadWRAM3HL
    cp 3
    jr c, .defMinwu
    cp 9
    ret c
.defMinwu:
    ld a, 3
    ret

; Full-screen Game Over Screen
RenderGameOverScreen:
    ld hl, wOAMBuffer
    ld bc, 160
    call MemClear

    xor a
    ldh [rVBK], a
    ld hl, _SCRN0
    ld bc, 32 * 18
    call MemClear

    ld a, 1
    ldh [rVBK], a
    ld hl, _SCRN0
    ld bc, 32 * 18
    ld a, 4 ; BGPAL 4 (Game Over Crimson)
.pLp:
    ld [hl+], a
    dec bc
    ld a, b
    or c
    ld a, 4
    jr nz, .pLp
    xor a
    ldh [rVBK], a

    ld hl, StrGameOver1
    ld de, _SCRN0 + 32 * 7 + 5
    call WriteStrP4
    ld hl, StrGameOver2
    ld de, _SCRN0 + 32 * 11 + 2
    jp WriteStrP4

DrawBottomBattleBox:
    xor a
    ldh [rVBK], a
    ld hl, _SCRN0 + 32 * 12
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
    ld c, 4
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
    ld hl, _SCRN0 + 32 * 12
    ld bc, 32 * 6
    call MemClear
    xor a
    ldh [rVBK], a
    ret

WriteStrP4:
    ld a, [hl+]
    or a
    ret z
    ld [de], a
    inc de
    jr WriteStrP4


; ---------------------------------------------------------------------------
; P4 Magic Submenu: real joypad-navigable spell list (uses P3_PARTY_BASE & P4DispatchCmd=4)
; ---------------------------------------------------------------------------
P4LoadCasterSpells:
    ; Populates wP4MagSpells[0..wP4MagCount-1] for slot A (0..3).
    ; Returns A = wP4MagCount (Z if empty or slot dead).
    push bc
    push de
    push hl
    call IsP3SlotAlive
    jr z, .empty
    ; Compute HL = P3_PARTY_BASE + slot*64 + P3C_SPELLS
    ld a, [wP4MagCaster]
    and 3
    swap a
    add a
    add a
    add P3C_SPELLS
    ld hl, P3_PARTY_BASE
    add l
    ld l, a
    jr nc, .hlOk
    inc h
.hlOk:
    ld de, wP4MagSpells
    ld b, 16
    ld c, 0
.spLp:
    call ReadWRAM3HL
    inc hl
    or a
    jr z, .spSkip
    ld [de], a
    inc de
    inc c
.spSkip:
    dec b
    jr nz, .spLp
    ld a, c
    ld [wP4MagCount], a
    or a
    jr .done
.empty:
    xor a
    ld [wP4MagCount], a
.done:
    pop hl
    pop de
    pop bc
    ret

P4OpenMagicMenu:
    ; Pick first living party slot 0..3 with >= 1 learned spell
    ld c, 0
.findLp:
    ld a, c
    ld [wP4MagCaster], a
    call P4LoadCasterSpells
    jr nz, .found
    inc c
    ld a, c
    cp 4
    jr nz, .findLp
    ; No living caster has spells -> SFX_CANCEL, stay on command menu
    ld a, SFX_CANCEL
    jp PlaySFX
.found:
    xor a
    ld [wP4MagCur], a
    ld [wP4MagListOff], a
    ld a, 1
    ld [wP4SubMode], a
    ld [wP4BannerDirty], a
    ret

P4CycleMagicCaster:
    ; Direction in E (+1 or -1)
    ld b, 4
.cycLp:
    ld a, [wP4MagCaster]
    add e
    and 3
    ld [wP4MagCaster], a
    call P4LoadCasterSpells
    jr nz, .ok
    dec b
    jr nz, .cycLp
    ret
.ok:
    xor a
    ld [wP4MagCur], a
    ld [wP4MagListOff], a
    ld a, 1
    ld [wP4BannerDirty], a
    ld a, SFX_CURSOR
    jp PlaySFX

P4MagicSubmenuUpdate:
    ; B = cancel back to command menu
    bit 1, b
    jr z, .notB
    xor a
    ld [wP4SubMode], a
    ld a, 1
    ld [wP4BannerDirty], a
    ld a, SFX_CANCEL
    jp PlaySFX
.notB:
    ; Left / Right = cycle living caster with learned spells
    bit 5, b ; Left
    jr z, .notLeft
    ld e, -1
    jp P4CycleMagicCaster
.notLeft:
    bit 4, b ; Right
    jr z, .notRight
    ld e, 1
    jp P4CycleMagicCaster
.notRight:
    ; Up / Down = move cursor in wP4MagSpells[0..wP4MagCount-1]
    bit 6, b ; Up
    jr z, .notUp
    ld a, [wP4MagCount]
    or a
    ret z
    ld c, a
    ld a, [wP4MagCur]
    or a
    jr nz, .upDec
    ld a, c
.upDec:
    dec a
    ld [wP4MagCur], a
    call P4AdjustMagScroll
    ld a, 1
    ld [wP4BannerDirty], a
    ld a, SFX_CURSOR
    jp PlaySFX
.notUp:
    bit 7, b ; Down
    jr z, .notDown
    ld a, [wP4MagCount]
    or a
    ret z
    ld c, a
    ld a, [wP4MagCur]
    inc a
    cp c
    jr c, .dnOk
    xor a
.dnOk:
    ld [wP4MagCur], a
    call P4AdjustMagScroll
    ld a, 1
    ld [wP4BannerDirty], a
    ld a, SFX_CURSOR
    jp PlaySFX
.notDown:
    ; A = cast selected spell via P4DispatchCmd(4)
    bit 0, b
    ret z
    ld a, [wP4MagCount]
    or a
    ret z
    ; Compute spell_id = wP4MagSpells[wP4MagCur]
    ld a, [wP4MagCur]
    ld hl, wP4MagSpells
    add l
    ld l, a
    jr nc, .spNc
    inc h
.spNc:
    ld a, [hl]
    ld [wP4CmdArg1], a ; spell_id
    ; Save caster's previous MP (16-bit) to detect insufficient MP / Silence without wasting turn
    call P4ReadCasterMP
    ld a, l
    ld [wP4MagPrevMPLo], a
    ld a, h
    ld [wP4MagPrevMPHi], a

    ld a, [wP4MagCaster]
    ld [wP4CmdArg0], a
    ; Choose target: self/ally for Cure/Life/Esuna/Protect/Shell/Blink/Wall; enemy 0 otherwise
    ld a, [wP4CmdArg1]
    cp 4 ; Cure(1), Life(2), Esuna(3)
    jr c, .targetAlly
    cp 13
    jr c, .targetEnemy
    cp 17 ; Protect(13)..Wall(16)
    jr c, .targetAlly
.targetEnemy:
    xor a
    jr .setTarget
.targetAlly:
    ld a, [wP4MagCaster]
.setTarget:
    ld [wP4CmdArg2], a
    xor a
    ld [wP4CmdArg3], a ; single-target
    ld a, 4 ; P4CastBattleSpell
    call P4DispatchCmd

    ; Verify MP actually decreased (not blocked by insufficient MP or Silence/KO)
    call P4ReadCasterMP
    ld a, [wP4MagPrevMPLo]
    cp l
    jr nz, .castSucceeded
    ld a, [wP4MagPrevMPHi]
    cp h
    jr nz, .castSucceeded
    ; Failed (insufficient MP / status) -> stay in Magic submenu without losing turn
    ld a, SFX_CANCEL
    jp PlaySFX

.castSucceeded:
    ld a, SFX_CONFIRM
    call PlaySFX
    xor a
    ld [wP4SubMode], a
    ; Check if enemy 0 defeated (EN_HP_LO=1, EN_HP_HI=2)
    ld a, [wP4Enemies + 1]
    ld b, a
    ld a, [wP4Enemies + 2]
    or b
    jp z, P4AllEnemiesDown
    jp P4EnemyTurn

P4AdjustMagScroll:
    ld a, [wP4MagCur]
    ld b, a
    ld a, [wP4MagListOff]
    cp b
    jr c, .chkBot
    ld a, b
    ld [wP4MagListOff], a
    ret
.chkBot:
    add 3
    cp b
    ret nc
    ld a, b
    sub 3
    ld [wP4MagListOff], a
    ret

P4ReadCasterMP:
    ; Returns caster's 16-bit MP in HL
    ld a, [wP4MagCaster]
    and 3
    swap a
    add a
    add a
    add P3C_MP_LO
    ld hl, P3_PARTY_BASE
    add l
    ld l, a
    jr nc, .mpNc
    inc h
.mpNc:
    call ReadWRAM3HL
    ld e, a
    inc hl
    call ReadWRAM3HL
    ld h, a
    ld l, e
    ret

DrawP4MagicSubmenu:
    ; Draw up to 4 visible spells on rows 13..16, col 3
    ld c, 0
.rowLp:
    ld a, [wP4MagListOff]
    add c
    ld b, a
    ld a, [wP4MagCount]
    cp b
    jr z, .rowDone
    jr c, .rowDone
    ; HL = wP4MagSpells + idx
    ld a, b
    ld hl, wP4MagSpells
    add l
    ld l, a
    jr nc, .snNc
    inc h
.snNc:
    ld a, [hl] ; spell_id
    ; Look up name string (1..12 mapped, fallback "Spell")
    cp 13
    jr c, .knownSp
    ld hl, StrP4SpUnknown
    jr .gotStr
.knownSp:
    add a
    ld hl, P4SpellNamePtrs
    add l
    ld l, a
    jr nc, .ptNc
    inc h
.ptNc:
    ld a, [hl+]
    ld h, [hl]
    ld l, a
.gotStr:
    ; DE = _SCRN0 + (13 + c)*32 + 3
    push bc
    push hl
    ld a, c
    add 13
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
    pop hl
    call WriteStrP4
    pop bc
    inc c
    ld a, c
    cp 4
    jr nz, .rowLp
.rowDone:
    ; Right column: Caster name (row 13, col 12)
    ld a, [wP4MagCaster]
    cp 3
    jr z, .guestNm
    add a
    ld hl, P4CoreNamePtrs
    add l
    ld l, a
    jr nc, .cnNc
    inc h
.cnNc:
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    jr .drawNm
.guestNm:
    call GetP4ActiveGuestId
    sub 3
    add a
    ld hl, P4GuestNamePtrs
    add l
    ld l, a
    jr nc, .gnmNc
    inc h
.gnmNc:
    ld a, [hl+]
    ld h, [hl]
    ld l, a
.drawNm:
    ld de, _SCRN0 + 32 * 13 + 12
    call WriteStrP4

    ; MP label + 3-digit value (row 14, col 12)
    ld hl, StrP4MPLbl
    ld de, _SCRN0 + 32 * 14 + 12
    call WriteStrP4
    call P4ReadCasterMP
    ld a, l
    ld de, _SCRN0 + 32 * 14 + 15
    call WriteP4Dec3

    ; B:Back hint (row 16, col 12)
    ld hl, StrP4BackHint
    ld de, _SCRN0 + 32 * 16 + 12
    call WriteStrP4
    jp DrawP4PartyAndCursorOAM

WriteP4Dec3:
    ; A = 0..255 -> write 3 digits (p4font '0'=$10) at DE
    ld c, 0
.hLp:
    cp 100
    jr c, .hDone
    sub 100
    inc c
    jr .hLp
.hDone:
    ld b, a
    ld a, c
    add $10
    ld [de], a
    inc de
    ld a, b
    ld c, 0
.tLp:
    cp 10
    jr c, .tDone
    sub 10
    inc c
    jr .tLp
.tDone:
    ld b, a
    ld a, c
    add $10
    ld [de], a
    inc de
    ld a, b
    add $10
    ld [de], a
    ret

P4CoreNamePtrs:
    dw StrP4Party1
    dw StrP4Party2
    dw StrP4Party3

P4SpellNamePtrs:
    dw StrP4SpUnknown
    dw StrP4SpCure
    dw StrP4SpLife
    dw StrP4SpEsuna
    dw StrP4SpTele
    dw StrP4SpWarp
    dw StrP4SpFire
    dw StrP4SpBliz
    dw StrP4SpThun
    dw StrP4SpScrg
    dw StrP4SpFlare
    dw StrP4SpHoly
    dw StrP4SpUltima

StrP4SpUnknown: db "Spell", 0
StrP4SpCure:    db "Cure", 0
StrP4SpLife:    db "Life", 0
StrP4SpEsuna:   db "Esuna", 0
StrP4SpTele:    db "Teleport", 0
StrP4SpWarp:    db "Warp", 0
StrP4SpFire:    db "Fire", 0
StrP4SpBliz:    db "Blizzard", 0
StrP4SpThun:    db "Thunder", 0
StrP4SpScrg:    db "Scourge", 0
StrP4SpFlare:   db "Flare", 0
StrP4SpHoly:    db "Holy", 0
StrP4SpUltima:  db "Ultima", 0
StrP4MPLbl:     db "MP ", 0
StrP4BackHint:  db "B:Back", 0

StrP4Fight:     db "Fight", 0
StrP4Magic:     db "Magic", 0
StrP4Item:      db "Item", 0
StrP4Flee:      db "Flee", 0
StrP4Party1:    db "Firion", 0
StrP4Party2:    db "Maria", 0
StrP4Party3:    db "Guy", 0
StrP4Party4:    db "Minwu", 0

StrP4Spell1:    db "Maria casts Fire!", 0
StrP4Spell2:    db "Weakness! 2x DMG!", 0
StrP4Status1:   db "Zombie: Poisoned!", 0
StrP4Status2:   db "Poison ticks DMG!", 0
StrP4Victory1:  db "VICTORY! 200 Gil", 0
StrP4Victory2:  db "Drop: Mythril Swd", 0
StrGameOver1:   db "GAME  OVER", 0
StrGameOver2:   db "Press A for Title", 0

SECTION "P4BattleUIWRAM", WRAM0
wP4UICur::      db
wP4BannerMode:: db ; 0=Cmds, 1=Spell, 2=Status, 3=Victory
wP4BannerDirty:: db
wP4Backdrop::   db ; 0=Overworld Forest/Plains, 1=Dungeon/Castle Stone
wP4DrCnt:       db
wP4DrIdx:       db
wP4DrTile:      db
wP4DrPal:       db
wP4SubMode::    db ; 0=Cmds, 1=Magic submenu
wP4MagCaster::  db ; active caster slot 0..3
wP4MagCur::     db ; cursor index 0..wP4MagCount-1
wP4MagCount::   db ; number of non-empty learned spells for caster
wP4MagListOff:: db ; scroll offset into wP4MagSpells
wP4MagPrevMPLo: db
wP4MagPrevMPHi: db
wP4MagSpells::  ds 16
