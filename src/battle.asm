; Final Fantasy II GBC - Battle & Use-Based Stat Growth Engine (Bank 9)
; 160x144 (20x18 tiles) layout:
;   Rows 0..2  : Top FF2 blue message banner
;   Rows 3..11 : Battle arena (Leg Eater 32x32 BG left, 4 Party OBJ right)
;   Rows 12..17: Bottom FF2 blue command menu + live 4-char HP readout

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "BattleEngine", ROMX, BANK[9]

; ---------------------------------------------------------------------------
; CGB Battle Palettes
; ---------------------------------------------------------------------------
BattleBGPalettes:
    ; Pal 0: Classic FF2 Blue Window + White Text
    RGB555  0,  0,  0 ; 0: Black arena bg & outer border
    RGB555 16, 20, 26 ; 1: Silver-blue trim
    RGB555  0,  4, 20 ; 2: FF2 Royal Blue interior
    RGB555 31, 31, 31 ; 3: Crisp White text

    ; Pal 1: Leg Eater Enemy (vibrant FF2 monster palette on dark arena)
    RGB555  0,  0,  0 ; 0: Dark arena background
    RGB555  8, 22,  8 ; 1: Venom green carapace
    RGB555 26, 12,  4 ; 2: Amber/crimson claws
    RGB555 31, 30, 20 ; 3: Ivory fangs & highlights

    ; Pal 2: Boss Palette (Royal Crimson & Gold Sergeant/Captain)
    RGB555  0,  0,  0 ; 0: Dark arena
    RGB555 24,  4,  4 ; 1: Crimson armor
    RGB555 28, 22,  6 ; 2: Royal gold trim
    RGB555 31, 30, 24 ; 3: Bright steel highlight

    ; Pal 3: Emperor Final Boss Palette (Royal Violet, Gold & Crimson)
    RGB555  0,  0,  0 ; 0: Dark throne arena
    RGB555 20,  4, 24 ; 1: Imperial violet aura
    RGB555 31, 24,  4 ; 2: Crown gold
    RGB555 31, 31, 31 ; 3: Blinding light

BattleOBJPalettes:
    ; OBJ Pal 0: Firion (crimson) + White Cursor
    RGB555  0,  0,  0
    RGB555  2,  2,  4
    RGB555 28,  5,  5
    RGB555 31, 28, 22

    ; OBJ Pal 1: Maria (rose/violet)
    RGB555  0,  0,  0
    RGB555  3,  2,  5
    RGB555 24,  8, 22
    RGB555 31, 27, 22

    ; OBJ Pal 2: Guy (forest green)
    RGB555  0,  0,  0
    RGB555  2,  4,  2
    RGB555  6, 22,  8
    RGB555 31, 26, 20

    ; OBJ Pal 3: Leon (royal indigo/steel)
    RGB555  0,  0,  0
    RGB555  2,  2,  5
    RGB555 12, 10, 26
    RGB555 28, 28, 31

; ---------------------------------------------------------------------------
; Initial Party Stats (4 chars x 16 bytes)
;   HP, MaxHP, MP, MaxMP, STR, INT, VIT, WpnLv, WpnXP, MagLv, MagXP, pad(5)
; ---------------------------------------------------------------------------
InitialPartyTable:
    db 30, 30, 10, 10,  8,  6,  6,  1,  0,  1,  0,  0, 0, 0, 0, 0 ; 0: Firion
    db 25, 25, 15, 15,  5, 10,  5,  1,  0,  1,  0,  0, 0, 0, 0, 0 ; 1: Maria
    db 40, 40,  5,  5, 10,  4,  8,  1,  0,  1,  0,  0, 0, 0, 0, 0 ; 2: Guy
    db 35, 35, 10, 10,  9,  7,  7,  1,  0,  1,  0,  0, 0, 0, 0, 0 ; 3: Leon

; ---------------------------------------------------------------------------
; BattleInit - initializes party (if first battle), VRAM, BG layout, sprites
; ---------------------------------------------------------------------------
BattleInit::
    call WaitVBlankPoll
    xor a
    ldh [rLCDC], a

    ; Initialize party stats once per new game
    ld a, [wPartyInited]
    or a
    jr nz, .partyReady
    ld hl, InitialPartyTable
    ld de, wParty
    ld bc, 64
    call MemCopy
    ld a, 100
    ld [wGil], a
    xor a
    ld [wGil + 1], a
    ld a, 1
    ld [wPartyInited], a
.partyReady:

    ; Reset battle state & use-based growth counters
    xor a
    ld [wBattleState], a
    ld [wBattleCursor], a
    ld [wActiveChar], a
    ld [wBattleExit], a
    ld [wBattlePendEnemy], a
    ld [wGrowthFlags], a
    ld [wScrollX], a
    ld [wScrollY], a
    ldh [rSCX], a
    ldh [rSCY], a
    ld a, 144
    ld [wWinY], a
    ldh [rWY], a

    ld hl, wBattleAtkCount
    ld bc, 12 ; AtkCount(4) + MagCount(4) + HPLost(4)
    call MemClear

    ; Spawn Enemy based on wEnemyType (0=Leg Eater 45, 1=Hornet 38, 2=Goblin 55, 3=Sergeant 80, 4=Emperor 120)
    ld a, [wEnemyType]
    cp ENEMY_HORNET
    jr z, .hpHornet
    cp ENEMY_GOBLIN
    jr z, .hpGoblin
    cp ENEMY_BOSS
    jr z, .hpBoss
    cp ENEMY_EMPEROR
    jr z, .hpEmperor
    ld a, 45
    jr .setEHP
.hpHornet:
    ld a, 38
    jr .setEHP
.hpGoblin:
    ld a, 55
    jr .setEHP
.hpBoss:
    ld a, 80
    jr .setEHP
.hpEmperor:
    ld a, 120
.setEHP:
    ld [wEnemyHP], a
    ld [wEnemyMaxHP], a

    ; Clear OAM shadow
    ld hl, wOAMBuffer
    ld bc, 160
    call MemClear

    ; Load CGB Battle Palettes
    ld hl, BattleBGPalettes
    ld b, 32
    xor a
    call LoadBGPalettes

    ld hl, BattleOBJPalettes
    ld b, 32
    xor a
    call LoadOBJPalettes

    ; VRAM Bank 0: Menu Font ($8000) + Leg Eater 4x4 enemy ($8800 = tiles $80..$8F)
    xor a
    ldh [rVBK], a
    ld a, BANK(MenuFontTiles)
    ld hl, MenuFontTiles
    ld de, _VRAM8000
    ld bc, MenuFontTilesEnd - MenuFontTiles
    call CopyFromBankToVRAM

    ; Load selected Enemy 4x4 sprite ($8800 = tiles $80..$8F) based on wEnemyType
    ld a, [wEnemyType]
    cp ENEMY_HORNET
    jr z, .loadHornet
    cp ENEMY_GOBLIN
    jr z, .loadGoblin
    cp ENEMY_BOSS
    jr z, .loadGoblin ; Sergeant Boss uses Goblin warrior sprite with crimson/gold Pal 2
    cp ENEMY_EMPEROR
    jr z, .loadGoblin ; Emperor Final Boss uses royal violet/gold Pal 3
    ld a, BANK(EnemyLegEaterTiles)
    ld hl, EnemyLegEaterTiles
    jr .doLoadEnemy
.loadHornet:
    ld a, BANK(EnemyHornetTiles)
    ld hl, EnemyHornetTiles
    jr .doLoadEnemy
.loadGoblin:
    ld a, BANK(EnemyGoblinTiles)
    ld hl, EnemyGoblinTiles
.doLoadEnemy:
    ld de, _VRAM8800
    ld bc, 256
    call CopyFromBankToVRAM

    ; VRAM Bank 1: 4 Party Battle Sprites ($00..$0F) + Cursor ($10)
    ld a, 1
    ldh [rVBK], a
    ld a, BANK(PartyBattleTiles)
    ld hl, PartyBattleTiles
    ld de, _VRAM8000
    ld bc, PartyBattleTilesEnd - PartyBattleTiles
    call CopyFromBankToVRAM

    ; Clear _SCRN0 ($9800-$9BFF) in both VRAM Bank 0 and Bank 1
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

    ; Draw Top Message Banner (Rows 0..2, 20x3)
    ld hl, _SCRN0
    ld b, 20
    ld c, 3
    call DrawBattleWindow

    ; Draw Bottom Command & Party HP Window (Rows 12..17, 20x6)
    ld hl, _SCRN0 + (12 * 32)
    ld b, 20
    ld c, 6
    call DrawBattleWindow

    ; Draw 4x4 Leg Eater on BG at (col 3, row 5)
    call DrawLegEaterBG

    ; Draw initial banner message matching wEnemyType
    ld a, [wEnemyType]
    cp ENEMY_HORNET
    jr z, .msgHornet
    cp ENEMY_GOBLIN
    jr z, .msgGoblin
    cp ENEMY_BOSS
    jr z, .msgBoss
    cp ENEMY_EMPEROR
    jr z, .msgEmperor
    ld hl, MsgEnemyAppears
    jr .drawAppear
.msgHornet:
    ld hl, MsgHornetAppears
    jr .drawAppear
.msgGoblin:
    ld hl, MsgGoblinAppears
    jr .drawAppear
.msgBoss:
    ld hl, MsgBossAppears
    jr .drawAppear
.msgEmperor:
    ld hl, MsgEmperorAppears
.drawAppear:
    call DrawBannerText

    ; Draw Command Menu labels (Fight / Magic / Item / Flee)
    call DrawCommandLabels

    ; Draw live 4-character HP readout
    call RefreshPartyHPDisplay

    ; Draw 4 Party OBJ sprites + command cursor
    call UpdateBattleSprites

    ; Turn LCD ON (Window OFF, BG8000, BG9800, OBJ ON)
    ld a, LCDCF_ON | LCDCF_BG8000 | LCDCF_BG9800 | LCDCF_OBJ8 | LCDCF_OBJON | LCDCF_BGON
    ldh [rLCDC], a

    ; Start FF2 Battle Theme BGM
    ld a, BGM_BATTLE
    jp PlayBGM

; ---------------------------------------------------------------------------
; BattleUpdate - per-frame battle command & turn state machine
; ---------------------------------------------------------------------------
BattleUpdate::
    ld a, [wBattleState]
    cp BSTATE_CMD
    jp z, .doCmd
    cp BSTATE_MSG
    jp z, .doMsg
    cp BSTATE_VICTORY
    jp z, .doVictory
    ; else BSTATE_GROWTH
    ld a, [wJoypadPressed]
    and PADF_A | PADF_B | PADF_START
    ret z
    jp ExitBattleToOverworld

.doVictory:
    ld a, [wJoypadPressed]
    and PADF_A | PADF_B | PADF_START
    ret z
    ; Advance to Stat Growth report!
    ld a, BSTATE_GROWTH
    ld [wBattleState], a
    ld hl, MsgStatGrowth
    call DrawBannerText
    ret

.doMsg:
    ld a, [wJoypadPressed]
    and PADF_A | PADF_B | PADF_START
    ret z

    ; If Flee was chosen, exit battle now
    ld a, [wBattleExit]
    or a
    jp nz, ExitBattleToOverworld

    ; If enemy HP == 0 -> Victory + Use-Based Stat Growth!
    ld a, [wEnemyHP]
    or a
    jr nz, .notDeadYet
    call EraseLegEaterBG
    call ApplyUseBasedGrowth
    ; Award Gil (+35 normal, +150 Sergeant Boss, +250 Emperor) & story flags!
    ld a, [wEnemyType]
    cp ENEMY_EMPEROR
    jr z, .empGil
    cp ENEMY_BOSS
    jr nz, .normGil
    ld a, [wStoryFlags]
    or STORYF_BOSS_DEFEATED
    ld [wStoryFlags], a
    ld a, [wGil]
    add 150
    ld [wGil], a
    jr nc, .ncGil
    ld hl, wGil + 1
    inc [hl]
    jr .ncGil
.empGil:
    ld a, [wStoryFlags]
    or STORYF_EMPEROR_DEFEATED
    ld [wStoryFlags], a
    ld a, [wGil]
    add 250
    ld [wGil], a
    jr nc, .ncGil
    ld hl, wGil + 1
    inc [hl]
    jr .ncGil
.normGil:
    ld a, [wGil]
    add 35
    ld [wGil], a
    jr nc, .ncGil
    ld hl, wGil + 1
    inc [hl]
.ncGil:
    ld a, BSTATE_VICTORY
    ld [wBattleState], a
    ld a, BGM_VICTORY
    call PlayBGM
    ld hl, MsgVictoryGil
    call DrawBannerText
    call RefreshPartyHPDisplay
    ret

.notDeadYet:
    ; If enemy counter-attack is pending, execute enemy turn!
    ld a, [wBattlePendEnemy]
    or a
    jr z, .nextPartyChar
    xor a
    ld [wBattlePendEnemy], a
    call ExecuteEnemyAttack
    call RefreshPartyHPDisplay
    ret

.nextPartyChar:
    ; Advance to next party member (0->1->2->3->0)
    ld a, [wActiveChar]
    inc a
    and 3
    ld [wActiveChar], a
    xor a
    ld [wBattleCursor], a
    ld a, BSTATE_CMD
    ld [wBattleState], a
    ld hl, MsgSelectCmd
    call DrawBannerText
    call UpdateBattleSprites
    ret

.doCmd:
    ld a, [wJoypadPressed]
    ld b, a

    and PADF_DOWN
    jr z, .chkUp
    ld a, [wBattleCursor]
    inc a
    and 3
    ld [wBattleCursor], a
    call UpdateBattleSprites
    ret

.chkUp:
    ld a, b
    and PADF_UP
    jr z, .chkAct
    ld a, [wBattleCursor]
    dec a
    and 3
    ld [wBattleCursor], a
    call UpdateBattleSprites
    ret

.chkAct:
    ld a, b
    and PADF_A | PADF_START
    ret z

    ; Hide cursor while displaying action result
    xor a
    ld [wOAMBuffer + 64], a

    ld a, [wBattleCursor]
    cp 0
    jp z, DoFightAction
    cp 1
    jp z, DoMagicAction
    cp 2
    jp z, DoItemAction
    ; 3 = Flee
    ld a, 1
    ld [wBattleExit], a
    ld a, BSTATE_MSG
    ld [wBattleState], a
    ld hl, MsgFled
    jp DrawBannerText

; ---------------------------------------------------------------------------
; Player Actions
; ---------------------------------------------------------------------------
DoFightAction:
    ; Increment wBattleAtkCount[wActiveChar]
    ld a, [wActiveChar]
    ld hl, wBattleAtkCount
    add l
    ld l, a
    jr nc, .ncA
    inc h
.ncA:
    inc [hl]

    ; Compute damage = STR + WeaponLv*2 + 4
    call GetActiveCharPtr ; HL = &wParty[wActiveChar * 16]
    push hl
    ld bc, CHAR_STR
    add hl, bc
    ld d, [hl] ; STR
    pop hl
    ld bc, CHAR_WPN_LV
    add hl, bc
    ld a, [hl] ; WeaponLv
    add a      ; *2
    add d
    add 4      ; total dmg (Firion=14, Guy=16, Leon=15)
    call ApplyEnemyDamage

    call ScheduleEnemyIfDue
    ld a, BSTATE_MSG
    ld [wBattleState], a
    ld a, SFX_HIT
    call PlaySFX
    ld hl, MsgPartyFight
    jp DrawBannerText

DoMagicAction:
    call GetActiveCharPtr ; HL = char struct
    push hl
    ld bc, CHAR_MP
    add hl, bc
    ld a, [hl]
    cp 3
    jr c, .noMP
    sub 3
    ld [hl], a ; spend 3 MP
    pop hl

    ; Increment wBattleMagCount[wActiveChar]
    push hl
    ld a, [wActiveChar]
    ld hl, wBattleMagCount
    add l
    ld l, a
    jr nc, .ncM
    inc h
.ncM:
    inc [hl]
    pop hl

    ; Fire spell damage = INT + MagicLv*3 + 5 (Maria=18, Firion=14)
    push hl
    ld bc, CHAR_INT
    add hl, bc
    ld d, [hl] ; INT
    pop hl
    ld bc, CHAR_MAG_LV
    add hl, bc
    ld a, [hl]
    ld b, a
    add a
    add b ; *3
    add d
    add 5
    call ApplyEnemyDamage

    call ScheduleEnemyIfDue
    ld a, BSTATE_MSG
    ld [wBattleState], a
    ld a, SFX_MAGIC
    call PlaySFX
    ld hl, MsgPartyFire
    jp DrawBannerText

.noMP:
    pop hl
    ld a, BSTATE_MSG
    ld [wBattleState], a
    ld hl, MsgNoMP
    jp DrawBannerText

DoItemAction:
    ; Potion: restore +15 HP (capped at MaxHP)
    call GetActiveCharPtr ; HL = &HP
    ld a, [hl] ; HP
    add 15
    inc hl
    ld b, [hl] ; MaxHP
    cp b
    jr c, .okHP
    ld a, b
.okHP:
    dec hl
    ld [hl], a
    call RefreshPartyHPDisplay
    call ScheduleEnemyIfDue
    ld a, BSTATE_MSG
    ld [wBattleState], a
    ld hl, MsgPartyPotion
    jp DrawBannerText

; Subtract A from wEnemyHP (clamped at 0)
ApplyEnemyDamage:
    ld b, a
    ld a, [wEnemyHP]
    sub b
    jr nc, .store
    xor a
.store:
    ld [wEnemyHP], a
    ret

; Enemy counter-attacks after Maria (char 1) and Leon (char 3) if still alive
ScheduleEnemyIfDue:
    ld a, [wEnemyHP]
    or a
    ret z
    ld a, [wActiveChar]
    and 1
    ret z ; only after odd chars (1 and 3)
    ld a, 1
    ld [wBattlePendEnemy], a
    ret

; Enemy deals 6 damage to Firion (char 0) and records wBattleHPLost[0]
ExecuteEnemyAttack:
    ld hl, wParty + CHAR_HP
    ld a, [hl]
    sub 6
    jr nc, .alive
    ld a, 1 ; keep alive at 1 HP in M4 slice
.alive:
    ld [hl], a
    ld hl, wBattleHPLost
    ld a, [hl]
    add 6
    ld [hl], a
    ld hl, MsgEnemyHit
    jp DrawBannerText

; ---------------------------------------------------------------------------
; ApplyUseBasedGrowth - FF2 signature post-battle stat growth!
;   For each party member i = 0..3:
;     - If wBattleAtkCount[i] > 0  -> STR +1, WeaponXP +25 (wGrowthFlags |= $01)
;     - If wBattleMagCount[i] > 0  -> INT +1, MaxMP +2, MagicXP +30 (wGrowthFlags |= $02)
;     - If wBattleHPLost[i] >= 4   -> MaxHP +5, VIT +1 (wGrowthFlags |= $04)
; ---------------------------------------------------------------------------
ApplyUseBasedGrowth:
    ld c, 0 ; char index 0..3
.charLoop:
    ; Compute HL = &wParty[C * 16]
    ld a, c
    swap a
    and $F0
    ld hl, wParty
    add l
    ld l, a
    jr nc, .ncP
    inc h
.ncP:
    push hl ; save char struct base

    ; 1. Check Attack count
    ld hl, wBattleAtkCount
    ld a, l
    add c
    ld l, a
    jr nc, .nc1
    inc h
.nc1:
    ld a, [hl]
    or a
    jr z, .chkMag

    pop hl
    push hl
    ld de, CHAR_STR
    add hl, de
    inc [hl] ; STR + 1
    pop hl
    push hl
    ld de, CHAR_WPN_XP
    add hl, de
    ld a, [hl]
    add 25
    ld [hl], a ; WeaponXP + 25
    ld a, [wGrowthFlags]
    or $01
    ld [wGrowthFlags], a
    call P3MirrorAtkGrowth

.chkMag:
    ld hl, wBattleMagCount
    ld a, l
    add c
    ld l, a
    jr nc, .nc2
    inc h
.nc2:
    ld a, [hl]
    or a
    jr z, .chkHP

    pop hl
    push hl
    ld de, CHAR_INT
    add hl, de
    inc [hl] ; INT + 1
    pop hl
    push hl
    ld de, CHAR_MAXMP
    add hl, de
    ld a, [hl]
    add 2
    ld [hl], a ; MaxMP + 2
    pop hl
    push hl
    ld de, CHAR_MAG_XP
    add hl, de
    ld a, [hl]
    add 30
    ld [hl], a ; MagicXP + 30
    ld a, [wGrowthFlags]
    or $02
    ld [wGrowthFlags], a
    call P3MirrorMagGrowth

.chkHP:
    ld hl, wBattleHPLost
    ld a, l
    add c
    ld l, a
    jr nc, .nc3
    inc h
.nc3:
    ld a, [hl]
    cp 4
    jr c, .nextChar

    pop hl
    push hl
    ld de, CHAR_MAXHP
    add hl, de
    ld a, [hl]
    add 5
    ld [hl], a ; MaxHP + 5
    pop hl
    push hl
    ld de, CHAR_VIT
    add hl, de
    inc [hl] ; VIT + 1
    ld a, [wGrowthFlags]
    or $04
    ld [wGrowthFlags], a
    call P3MirrorHpGrowth

.nextChar:
    pop hl
    inc c
    ld a, c
    cp 4
    jp nz, .charLoop
    ret

; ---------------------------------------------------------------------------
; ; P3Mirror*Growth - unifies overworld battle (STATE_BATTLE) growth directly
; into WRAM Bank 3 P3_PARTY_BASE[C] so grinding raises the exact same party
; that fights STATE_P4_BATTLE story bosses. Preserves C.
; ---------------------------------------------------------------------------
GetP3CharBaseBC:
    ; Returns HL = P3_PARTY_BASE + C*64; Z set if MaxHP == 0 (uninitialized slot)
    ld a, c
    and 3
    swap a
    add a
    add a ; C * 64
    ld hl, P3_PARTY_BASE
    add l
    ld l, a
    jr nc, .gbNc
    inc h
.gbNc:
    push hl
    ld a, l
    add P3C_MAXHP_LO
    ld l, a
    jr nc, .nc1
    inc h
.nc1:
    call ReadWRAM3HL
    ld b, a
    inc hl
    call ReadWRAM3HL
    or b
    pop hl
    ret

; Helper: add A to 16-bit value at WRAM3 [HL] (lo, hi) with cap D:E (no DE clobber)
AddWRAM3U16Cap:
    push bc
    ld b, a ; B = delta
    call ReadWRAM3HL
    add b
    ld b, a ; B = new lo
    inc hl
    push af ; save carry
    call ReadWRAM3HL
    ld c, a
    pop af
    ld a, c
    adc 0
    ld c, a ; C = new hi
    ; Cap at D:E if C:B > D:E
    cp d
    jr c, .ok
    jr nz, .clamp
    ld a, b
    cp e
    jr c, .ok
    jr z, .ok
.clamp:
    ld c, d
    ld b, e
.ok:
    ld a, c
    call WriteWRAM3HL
    dec hl
    ld a, b
    call WriteWRAM3HL
    pop bc
    ret

P3MirrorAtkGrowth:
    push bc
    call GetP3CharBaseBC
    jr z, .done
    ; P3C_STR += 1 (cap 99)
    push hl
    ld a, l
    add P3C_STR
    ld l, a
    jr nc, .nc1
    inc h
.nc1:
    call ReadWRAM3HL
    cp 99
    jr nc, .strOk
    inc a
    call WriteWRAM3HL
.strOk:
    pop hl
    ; P3C_ATK += 1 (cap 255)
    ld a, l
    add P3C_ATK
    ld l, a
    jr nc, .nc2
    inc h
.nc2:
    call ReadWRAM3HL
    cp 255
    jr nc, .done
    inc a
    call WriteWRAM3HL
.done:
    pop bc
    ret

P3MirrorMagGrowth:
    push bc
    call GetP3CharBaseBC
    jr z, .done
    ; P3C_INT += 1 (cap 99)
    push hl
    ld a, l
    add P3C_INT
    ld l, a
    jr nc, .nc1
    inc h
.nc1:
    call ReadWRAM3HL
    cp 99
    jr nc, .intOk
    inc a
    call WriteWRAM3HL
.intOk:
    pop hl
    ; P3C_MAXMP += 2 (cap 999 = $03E7)
    push hl
    ld a, l
    add P3C_MAXMP_LO
    ld l, a
    jr nc, .nc2
    inc h
.nc2:
    ld d, $03
    ld e, $E7
    ld a, 2
    call AddWRAM3U16Cap
    pop hl
    ; P3C_MP += 2 (cap 999 = $03E7)
    ld a, l
    add P3C_MP_LO
    ld l, a
    jr nc, .nc3
    inc h
.nc3:
    ld d, $03
    ld e, $E7
    ld a, 2
    call AddWRAM3U16Cap
.done:
    pop bc
    ret

P3MirrorHpGrowth:
    push bc
    call GetP3CharBaseBC
    jr z, .done
    ; P3C_MAXHP += 5 (cap 9999 = $270F)
    push hl
    ld a, l
    add P3C_MAXHP_LO
    ld l, a
    jr nc, .nc1
    inc h
.nc1:
    ld d, $27
    ld e, $0F
    ld a, 5
    call AddWRAM3U16Cap
    pop hl
    ; P3C_HP += 5 (cap 9999 = $270F)
    push hl
    ld a, l
    add P3C_HP_LO
    ld l, a
    jr nc, .nc2
    inc h
.nc2:
    ld d, $27
    ld e, $0F
    ld a, 5
    call AddWRAM3U16Cap
    pop hl
    ; P3C_STA += 1 (cap 99)
    push hl
    ld a, l
    add P3C_STA
    ld l, a
    jr nc, .nc3
    inc h
.nc3:
    call ReadWRAM3HL
    cp 99
    jr nc, .staOk
    inc a
    call WriteWRAM3HL
.staOk:
    pop hl
    ; P3C_DEF += 1 (cap 255)
    ld a, l
    add P3C_DEF
    ld l, a
    jr nc, .nc4
    inc h
.nc4:
    call ReadWRAM3HL
    cp 255
    jr nc, .done
    inc a
    call WriteWRAM3HL
.done:
    pop bc
    ret

ExitBattleToOverworld:
    xor a
    ld [wBattleExit], a
    ld a, [wBattleReturnState]
    cp STATE_ENDING
    jr z, .goEnding
    cp STATE_DUNGEON
    jr z, .retDungeon
    ld a, STATE_OVERWORLD
    ld [wGameState], a
    ld a, 1
    ld [wOwNeedInit], a
    ret
.retDungeon:
    ld a, STATE_DUNGEON
    ld [wGameState], a
    ld a, 1
    ld [wDungeonNeedInit], a
    ret
.goEnding:
    ld a, STATE_ENDING
    ld [wGameState], a
    ld a, 1
    ld [wEndingNeedInit], a
    ret

; Returns HL = &wParty[wActiveChar * 16]
GetActiveCharPtr:
    ld a, [wActiveChar]
    swap a
    and $F0
    ld hl, wParty
    add l
    ld l, a
    ret nc
    inc h
    ret

; ---------------------------------------------------------------------------
; Battle Rendering Helpers
; ---------------------------------------------------------------------------
DrawLegEaterBG:
    ; 4x4 tiles ($80..$8F) at _SCRN0 + (5*32) + 3, BG Palette 1
    ld hl, _SCRN0 + (5 * 32) + 3
    ld d, $80
    ld c, 4 ; 4 rows
.rLp:
    push hl
    ld b, 4 ; 4 cols
.cLp:
    xor a
    ldh [rVBK], a
    ld a, d
    ld [hl], a
    inc d
    ld a, 1
    ldh [rVBK], a
    ld a, [wEnemyType]
    cp ENEMY_EMPEROR
    jr z, .palEmp
    cp ENEMY_BOSS
    ld a, 1 ; BG Palette 1 (normal enemies)
    jr nz, .setEPal
    ld a, 2 ; BG Palette 2 (crimson/gold Sergeant Boss)
    jr .setEPal
.palEmp:
    ld a, 3 ; BG Palette 3 (royal violet/gold Emperor)
.setEPal:
    ld [hl+], a
    dec b
    jr nz, .cLp
    pop hl
    ld a, l
    add 32
    ld l, a
    jr nc, .ncR
    inc h
.ncR:
    dec c
    jr nz, .rLp
    xor a
    ldh [rVBK], a
    ret

EraseLegEaterBG:
    ld hl, _SCRN0 + (5 * 32) + 3
    ld c, 4
.rLp:
    push hl
    ld b, 4
    xor a
    ldh [rVBK], a
.cLp:
    xor a ; TILE_BLACK
    ld [hl+], a
    dec b
    jr nz, .cLp
    pop hl
    ld a, l
    add 32
    ld l, a
    jr nc, .ncR
    inc h
.ncR:
    dec c
    jr nz, .rLp
    ret

; DrawBannerText - HL = 18-byte menu_blue string -> _SCRN0 row 1, col 1..18
DrawBannerText:
    xor a
    ldh [rVBK], a
    ld de, _SCRN0 + (1 * 32) + 1
    ld b, 18
.lp:
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .lp
    ret

DrawCommandLabels:
    xor a
    ldh [rVBK], a
    ld hl, CmdLabelFight
    ld de, _SCRN0 + (13 * 32) + 2
    call Copy6
    ld hl, CmdLabelMagic
    ld de, _SCRN0 + (14 * 32) + 2
    call Copy6
    ld hl, CmdLabelItem
    ld de, _SCRN0 + (15 * 32) + 2
    call Copy6
    ld hl, CmdLabelFlee
    ld de, _SCRN0 + (16 * 32) + 2
    jp Copy6

Copy6:
    ld b, 6
.lp:
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .lp
    ret

; RefreshPartyHPDisplay - writes "FIR 30/30" .. "LEO 35/35" on rows 13..16, cols 10..18
RefreshPartyHPDisplay:
    xor a
    ldh [rVBK], a
    ld c, 0
    ld de, _SCRN0 + (13 * 32) + 10
.lp:
    push bc
    push de
    ; Write 3-char custom name prefix from wPartyNames[C * 8]
    ld a, c
    add a
    add a
    add a ; *8
    ld hl, wPartyNames
    add l
    ld l, a
    jr nc, .ncN
    inc h
.ncN:
    ld b, 3
.bnLp:
    ld a, [hl+]
    or a
    jr z, .bnPad
    ld [de], a
    inc de
    dec b
    jr nz, .bnLp
    jr .bnDone
.bnPad:
    ld a, TILE_BLUE
    ld [de], a
    inc de
    dec b
    jr nz, .bnPad
.bnDone:
    ld a, TILE_BLUE
    ld [de], a
    inc de

    ; Load HP & MaxHP for char C
    ld a, c
    swap a
    and $F0
    ld hl, wParty
    add l
    ld l, a
    jr nc, .ncH
    inc h
.ncH:
    ld a, [hl+] ; HP
    push hl
    call Write2Digits
    ld a, TILE_DASH ; separator '-' (cleanly in menu_font)
    ld [de], a
    inc de
    pop hl
    ld a, [hl] ; MaxHP
    call Write2Digits

    pop de
    ld hl, 32
    add hl, de
    ld d, h
    ld e, l
    pop bc
    inc c
    ld a, c
    cp 4
    jr nz, .lp
    ret

; Write2Digits - A = 0..99 -> writes 2 menu_font digit tiles to [DE++]
Write2Digits:
    ld b, 0
.tens:
    cp 10
    jr c, .doneTens
    sub 10
    inc b
    jr .tens
.doneTens:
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

; DrawBattleWindow - draws B x C FF2 blue window at HL in _SCRN0
DrawBattleWindow:
    ld d, b
    ld e, c
    push hl
    ld a, TILE_WIN_TL
    call PutBattleWinTile
    ld b, d
    dec b
    dec b
.tLp:
    ld a, TILE_WIN_T
    call PutBattleWinTile
    dec b
    jr nz, .tLp
    ld a, TILE_WIN_TR
    call PutBattleWinTile
    pop hl
    ld bc, 32
    add hl, bc
    dec e
    dec e
.mRow:
    push hl
    ld a, TILE_WIN_L
    call PutBattleWinTile
    ld b, d
    dec b
    dec b
.mCol:
    ld a, TILE_BLUE
    call PutBattleWinTile
    dec b
    jr nz, .mCol
    ld a, TILE_WIN_R
    call PutBattleWinTile
    pop hl
    ld bc, 32
    add hl, bc
    dec e
    jr nz, .mRow
    ld a, TILE_WIN_BL
    call PutBattleWinTile
    ld b, d
    dec b
    dec b
.bLp:
    ld a, TILE_WIN_B
    call PutBattleWinTile
    dec b
    jr nz, .bLp
    ld a, TILE_WIN_BR
    call PutBattleWinTile
    xor a
    ldh [rVBK], a
    ret

PutBattleWinTile:
    push af
    xor a
    ldh [rVBK], a
    pop af
    ld [hl], a
    ld a, 1
    ldh [rVBK], a
    xor a ; BG Palette 0 (FF2 blue window)
    ld [hl+], a
    ret

; UpdateBattleSprites - renders 4 Party Members (OAM 0..15) + Command Cursor (OAM 16)
UpdateBattleSprites:
    ld hl, wOAMBuffer
    ld c, 0 ; char 0..3
.charLp:
    ; Y = 42 + C*18 (screen Y = 26, 44, 62, 80 -> fits cleanly in rows 3..11!)
    ld a, c
    add a ; *2
    ld b, a
    add a ; *4
    add a ; *8
    add a ; *16
    add b ; *18
    add 42
    ld [wBTmpY], a

    ; X = 136 (active char steps forward 8 px to 128!)
    ld a, [wActiveChar]
    cp c
    ld a, 136
    jr nz, .setX
    ld a, 128
.setX:
    ld [wBTmpX], a

    ; Base tile = C*4, Attr = OAMF_BANK1 | C (each char has own OBJ palette 0..3!)
    ld a, c
    add a
    add a
    ld d, a
    ld a, c
    or OAMF_BANK1
    ld e, a

    ; Write 2x2 OBJ tiles
    ld a, [wBTmpY]
    ld [hl+], a
    ld a, [wBTmpX]
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, e
    ld [hl+], a

    ld a, [wBTmpY]
    ld [hl+], a
    ld a, [wBTmpX]
    add 8
    ld [hl+], a
    ld a, d
    inc a
    ld [hl+], a
    ld a, e
    ld [hl+], a

    ld a, [wBTmpY]
    add 8
    ld [hl+], a
    ld a, [wBTmpX]
    ld [hl+], a
    ld a, d
    add 2
    ld [hl+], a
    ld a, e
    ld [hl+], a

    ld a, [wBTmpY]
    add 8
    ld [hl+], a
    ld a, [wBTmpX]
    add 8
    ld [hl+], a
    ld a, d
    add 3
    ld [hl+], a
    ld a, e
    ld [hl+], a

    inc c
    ld a, c
    cp 4
    jr nz, .charLp

    ; Command Cursor (OAM slot 16 at wOAMBuffer + 64)
    ld a, [wBattleState]
    cp BSTATE_CMD
    jr nz, .hideCur
    ld a, [wBattleCursor]
    add a
    add a
    add a ; *8
    add 120 ; row 13 = Y 104 (+16 = 120)
    ld [hl+], a
    ld a, 16 ; col 1 (+8 = 16)
    ld [hl+], a
    ld a, $10 ; Cursor tile in VRAM Bank 1
    ld [hl+], a
    ld a, OAMF_BANK1 | 0
    ld [hl+], a
    ret
.hideCur:
    xor a
    ld [hl], a
    ret

; ---------------------------------------------------------------------------
; Battle Text Strings (menu_blue charmap)
; ---------------------------------------------------------------------------
NEWCHARMAP battle_blue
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

SETCHARMAP battle_blue

MsgEnemyAppears:  db "Leg Eater appears!"
MsgHornetAppears: db "Hornet appears!   "
MsgGoblinAppears: db "Goblin appears!   "
MsgBossAppears:    db "Sergeant appears! "
MsgEmperorAppears: db "Emperor appears!  "
MsgSelectCmd:    db "Select command:   "
MsgPartyFight:   db "Attack hits enemy!"
MsgPartyFire:    db "Fire burns enemy! "
MsgPartyPotion:  db "Potion heals 15HP!"
MsgNoMP:         db "Not enough MP!    "
MsgEnemyHit:     db "Leg Eater hits 6! "
MsgFled:         db "Escaped safely!   "
MsgVictoryGil:   db "Victory!  35 Gil! "
MsgStatGrowth:   db "Stat Up! STR INT! "

CmdLabelFight:   db "Fight "
CmdLabelMagic:   db "Magic "
CmdLabelItem:    db "Item  "
CmdLabelFlee:    db "Flee  "

PartyShortNames:
    db "FIR"
    db "MAR"
    db "GUY"
    db "LEO"

SECTION "BattleScratchWRAM", WRAM0
wBTmpX: db
wBTmpY: db
