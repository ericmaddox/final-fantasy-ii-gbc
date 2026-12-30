; Final Fantasy II GBC - Core Engine (Bank 0)

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

; ---------------------------------------------------------------------------
; WRAM Variables (Bank 0: $C000-$CFFF)
; ---------------------------------------------------------------------------
SECTION "ShadowOAM", WRAM0[$C000]
wOAMBuffer:: ds 160

SECTION "CoreWRAM", WRAM0[$C100]
wIsCGB::           db ; 1 if booted on CGB hardware
wGameState::       db ; STATE_TITLE, STATE_OVERWORLD, ...
wVBlankFlag::      db ; set to 1 by VBlankHandler
wFrameCounter::    db ; increments every VBlank
wCurrentROMBank::  db ; active ROMX bank
wJoypadHeld::      db ; active-high current buttons
wJoypadPressed::   db ; active-high newly pressed buttons this frame
wTitleCursor::     db ; 0 = New Game, 1 = Continue
wTitleConfirmed::  db ; 0 = on title, 1 = New Game chosen, 2 = Continue chosen

; Overworld state variables
wPlayerX::         db ; 0..255 metatile X
wPlayerY::         db ; 0..255 metatile Y
wPlayerDir::       db ; DIR_DOWN, DIR_UP, DIR_LEFT, DIR_RIGHT
wStepTimer::       db ; 0 = idle, 1..8 = walking frames remaining
wStepDX::          db ; -1, 0, or +1
wStepDY::          db ; -1, 0, or +1
wScrollX::         db ; hardware SCX shadow
wScrollY::         db ; hardware SCY shadow
wWalkAnimStep::    db ; toggles 0/1 each step for 2-frame walk cycle
wEnteredTown::     db ; 0 = none, else FF2 map ID (1 = Altair)
wOwNeedInit::      db ; 1 = initialize overworld on next loop
wTownNeedInit::    db ; 1 = initialize town on next loop
wBattleNeedInit::  db ; 1 = initialize battle on next loop
wPartyInited::     db ; 1 = party stats initialized
wEncounterSteps::  db ; overworld step counter for random encounters

; Party Data (4 characters x 16 bytes = 64 bytes)
wParty::           ds 64
wGil::             dw ; 16-bit Gil

; Battle State & Use-Based Growth Counters
wBattleState::     db ; BSTATE_CMD, BSTATE_MSG, BSTATE_VICTORY, BSTATE_GROWTH
wBattleCursor::    db ; 0=Fight, 1=Magic, 2=Item, 3=Flee
wActiveChar::      db ; 0=Firion, 1=Maria, 2=Guy, 3=Leon
wEnemyHP::         db ; current enemy HP
wEnemyMaxHP::      db ; enemy max HP
wBattleExit::      db ; 1 = exit to overworld after current message
wBattlePendEnemy:: db ; 1 = enemy counter-attacks after current message
wGrowthFlags::     db ; bit0=STR up, bit1=INT/MP up, bit2=HP/VIT up
wBattleAtkCount::  ds 4 ; per-char Fight count this battle
wBattleMagCount::  ds 4 ; per-char Magic count this battle
wBattleHPLost::    ds 4 ; per-char HP lost this battle
wReturnX::         db ; saved Overworld X before battle / from SRAM
wReturnY::         db ; saved Overworld Y before battle / from SRAM
wSaveCount::       db ; increments each time SaveGameToSRAM succeeds

; Menu, Inventory & Shop State (M6)
wMenuNeedInit::    db ; 1 = init menu on next loop
wShopNeedInit::    db ; 1 = init shop on next loop
wMenuReturnState:: db ; STATE_OVERWORLD or STATE_TOWN
wMenuCursor::      db ; 0..5 (Item, Magic, Equip, Status, Order, Save)
wMenuSubMode::     db ; 0=Main, 1=Status view
wShopCursor::      db ; 0..3 (Inn, Potion, BroadSwd, Leave)
wItemPotions::     db ; owned Potion count (starts at 3)
wOwnedGear::       db ; bit0=Knife, bit1=BroadSwd, bit2=Buckler
wVehicleMode::     db ; VEH_FOOT(0), VEH_CANOE(1), VEH_SHIP(2), VEH_AIRSHIP(3)
wCurrentTownId::   db ; active town map ID (1=Altair, 2=Gatrea, 3=Paloom, 4=Poft)
wEnemyType::       db ; ENEMY_LEGEATER(0), ENEMY_HORNET(1), ENEMY_GOBLIN(2), ENEMY_BOSS(3)
wEncounterCount::  db ; cycles enemy variety on random encounters
wDungeonNeedInit:: db ; 1 = init dungeon on next loop
wDungeonFloor::    db ; 0 = B1F, 1 = B2F (Boss Chamber)
wDungeonX::        db ; 0..15 player X in dungeon
wDungeonY::        db ; 0..15 player Y in dungeon
wChestsOpened::    db ; bitfield of opened dungeon chests (persisted in SRAM)
wBattleReturnState:: db ; STATE_OVERWORLD (1) or STATE_DUNGEON (7)
wEndingNeedInit::  db ; 1 = init ending/credits on next loop
wEndingMusicPhase:: db ; 0=Track 27, 1=Track 28, 2=Track 29
wEndingMusicTimer:: dw ; 16-bit VBlank frame countdown to next ending track
wIntNeedInit::     db ; 1 = init real NES interior room on next loop
wIntMapId::        db ; NES Map ID (0..127) to load into WRAM Bank 2
wIntRoomByte::     db ; Bank0[$B200 + map_id] (bit7=Bank5, bits0..6=room idx)
wIntX::            db ; 0..31 player X in real NES interior
wIntY::            db ; 0..31 player Y in real NES interior
wIntCamX::         db ; 0..22 camera top-left metatile X
wIntCamY::         db ; 0..23 camera top-left metatile Y
wIntWFlags::       db ; Bank0[$B000 + map_id]
wIntTFlags::       db ; Bank0[$B300 + map_id]
wIntRetMap::       db ; saved parent town Map ID when entering a building door
wIntRetX::         db ; saved parent town X outside door
wIntRetY::         db ; saved parent town Y outside door
wIntForceDir::     db ; non-zero = override facing dir on InteriorInit
wShopReturnState:: db ; STATE_TOWN or STATE_INTERIOR
wOwWaitPadRelease:: db ; 1 = require D-pad release after town exit before stepping
wIntWaitPadRelease:: db ; 1 = require D-pad release after interior warp before stepping
wShopTownId::      db ; outdoor town map ID ($05..$0C) that opened current building
wActiveShopId::    db ; 0 = legacy M6 shop, 1..14 = authentic NES per-town shop ID
wShopMode::        db ; 0 = Buy, 1 = Sell

; P2 Dialogue, Keywords, Key Items & Party Naming State
wNamingNeedInit::    db
wP2DlgMode::         db ; P2DLG_NONE..P2DLG_TEXT
wP2DlgCursor::       db
wP2DlgNpcId::        db ; active NPC ID in interior
wP2DlgPageOff::      dw ; current byte offset in WRAM4 $D000-$D3FF
wP2DlgHasMore::      db ; 1 if more pages remain in WRAM4
wP2DlgTestId::       db ; test hook: index into P2TestStringTable
wP2DlgTestReq::      db ; test hook: 1 = expand wP2DlgTestId -> WRAM4 $D000
wLearnedKeywordsHi:: db ; upper 8 of 16 official FF2 keywords
wKeyItemsLo::        db ; lower 8 Key Items (matches P7_KEY_LO: Ring..Crystal Rod)
wKeyItemsHi::        db ; upper 8 Key Items (matches P7_KEY_HI: bit0=Ultima, bit1=Pass, bit2=Canoe)
wPartySlotIds::      ds 4 ; [0]=Firion(0), [1]=Maria(1), [2]=Guy(2), [3]=Leon(3)/Minwu(4)
wPartyNames::        ds 32 ; 4 x 8B null-terminated Menu Font tile IDs

; P3 Full Party / Inventory / Equipment / Magic / SRAM v2 State
wP3MenuNeedInit::    db
wP3MenuReturnState:: db ; State to return to when pressing B out of P3 Menu
wP3CmdReq::          db ; Command dispatch hook (0=none, 1..12=P3 core ops)
wP3CmdArg0::         db
wP3CmdArg1::         db
wP3CmdArg2::         db
wP3CmdArg3::         db
wP3CmdRes0::         db
wP3CmdRes1::         db
wP3CmdRes2::         db
wP3CmdRes3::         db

; P4 1:1 Battle Engine & Restored v1.0d Growth State
wP4BattleNeedInit::  db
wP4FormationId::     db ; 0=Leg Eater x2, 1=8-Enemy Swarm, 2=Fire-Weak Zombie, 3=Ice-Resist Flan, 4=Boss
wP4RngSeed::         db ; Deterministic seedable PRNG state
wP4BattleResult::    db ; BRES_ONGOING(0), VICTORY(1), FLED(2), GAMEOVER(3)
wP4CmdReq::          db ; P4 Battle command dispatch hook (1..12)
wP4CmdArg0::         db
wP4CmdArg1::         db
wP4CmdArg2::         db
wP4CmdArg3::         db
wP4CmdRes0::         db
wP4CmdRes1::         db
wP4CmdRes2::         db
wP4CmdRes3::         db
wP4UseNesDB::        db ; always 1 (unified on P4NesMonstersDecoded[0..127])
wP4StoryPendingNpc:: db ; 0=normal battle, 33..40=story boss awaiting BRES_VICTORY
wP4StoryReturnMap::  db
wP4StoryReturnX::    db
wP4StoryReturnY::    db

; P5 Overworld Systems: NES 256B RNG, 64x64 Zones, Vehicles, Teleport/Warp, World Map
wWorldMapNeedInit::  db
wP5RngIdx::          db ; Index 0..255 into exact NES Bank 15 $F900 RNG table
wP5StepCount::       db
wP5Vehicle::         db ; P5VEH_FOOT(0)..P5VEH_AIRSHIP(5)
wP5OwRetX::          db ; Saved Overworld X for Teleport/Warp/Exit
wP5OwRetY::          db ; Saved Overworld Y for Teleport/Warp/Exit
wP5FloorDepth::      db ; Dungeon floor stack depth (0..15)
wP5CmdReq::          db
wP5CmdArg0::         db
wP5CmdArg1::         db
wP5CmdArg2::         db
wP5CmdArg3::         db
wP5CmdRes0::         db
wP5CmdRes1::         db
wP5CmdRes2::         db
wP5CmdRes3::         db

; P7 Complete Story Event Scripting State
wP7SceneNeedInit::   db
wP7SceneId::         db ; SCENE_BK_INTRO(0)..SCENE_ENDING(4)
wP7CmdReq::          db
wP7CmdArg0::         db
wP7CmdArg1::         db
wP7CmdArg2::         db
wP7CmdRes0::         db ; 0=OK, 1=GATE_REFUSED, 2=ALREADY_DONE
wP7CmdRes1::         db

; Audio Driver State (M7)
wCurrentBGM::      db
wBgmTempo::        db
wCh1Base::         dw
wCh1Ptr::          dw
wCh1Timer::        db
wCh2Base::         dw
wCh2Ptr::          dw
wCh2Timer::        db
wCh3Base::         dw
wCh3Ptr::          dw
wCh3Timer::        db
wSfxActive::       db
wAudioTickCount::  db
wPriorBGM::        db ; P6: saved prior BGM for Victory Fanfare -> resume!
wCh1Freq::         dw ; P6: exact 11-bit period shadow written to rNR13/rNR14
wCh2Freq::         dw ; P6: exact 11-bit period shadow written to rNR23/rNR24
wCh3Freq::         dw ; P6: exact 11-bit period shadow written to rNR33/rNR34
wP6AudioReq::      db ; P6 test hook: 1=PlayBGM(arg0), 2=PlaySFX(arg0), 3=RestorePriorBGM
wP6AudioArg::      db
wAudioSavedBank:   db

; Town & Keyword Dialogue state
wTownX::           db ; 0..15 metatile X inside town
wTownY::           db ; 0..15 metatile Y inside town
wDlgMode::         db ; DLG_NONE, DLG_ACTION_MENU, DLG_TEXT, DLG_ASK_MENU, DLG_LEARN_PEND
wDlgCursor::       db ; menu cursor inside dialogue window
wDlgNPC::          db ; active NPC index (0=Hilda, 1=Guard, 2=Minwu)
wLearnedKeywords:: db ; bitfield: bit0=Wild Rose, bit1=Mythril, bit2=Dreadnought
wStoryFlags::      db ; bitfield: bit0=Gave Wild Rose to Altair Rebel Guard
wWinY::            db ; hardware rWY shadow (144=hidden, 96=visible)

; VBlank strip update queue (up to 12 metatiles = 48 bytes of VRAM writes)
; Each entry: 2B VRAM addr (little-endian), 4B tile IDs (TL, TR, BL, BR), 1B CGB attr = 7 bytes
wStripCount::      db ; 0 = nothing queued, 1..12 = metatiles to flush in VBlank
wStripQueue::      ds 12 * 7

wSavedBank:        db
wP8LastEndLY::     db ; P8: rLY recorded at end of each frame before WaitVBlank
wDebugMode::       db ; 0 in release builds (debug shortcuts disabled); 1 only for M4-M8c harnesses

; ---------------------------------------------------------------------------
; HRAM ($FF80-$FFFE)
; ---------------------------------------------------------------------------
SECTION "HRAM", HRAM[$FF80]
hOAMDMA:: ds 10

; ---------------------------------------------------------------------------
; Bank 0 Code
; ---------------------------------------------------------------------------
SECTION "CoreCode", ROM0[$0150]

EntryPoint::
    di
    cp $11
    ld b, 0
    jr nz, .notCGB
    ld b, 1
.notCGB:
    ld sp, $DFFF
    push bc

    xor a
    ldh [rNR52], a

    call WaitVBlankPoll
    xor a
    ldh [rLCDC], a

    ld hl, $C000
    ld bc, $1000
    call MemClear

    ld hl, _OAMRAM
    ld bc, 160
    call MemClear

    pop bc
    ld a, b
    ld [wIsCGB], a

    ; Switch to CGB Double Speed
    or a
    jr z, .skipSpeed
    ldh a, [rKEY1]
    bit 7, a
    jr nz, .skipSpeed
    ld a, 1
    ldh [rKEY1], a
    stop
    nop
.skipSpeed:

    ld hl, OAMDMATemplate
    ld de, hOAMDMA
    ld bc, OAMDMATemplateEnd - OAMDMATemplate
    call MemCopy

    ld a, 1
    call SwitchROMBank

    xor a
    ldh [rSCX], a
    ldh [rSCY], a
    ldh [rIF], a

    ld a, IEF_VBLANK
    ldh [rIE], a
    call AudioInit
    call InitDefaultPartyNames
    call P3InitDefaults
    ei

    xor a
    ld [wGameState], a
    ld a, BANK(TitleScreenInit)
    call SwitchROMBank
    call TitleScreenInit

MainLoop::
    ldh a, [rLY]
    ld [wP8LastEndLY], a
    call WaitVBlank
    call ReadJoypad

    ; Optional P2 runtime DTE expansion hook (expands test string ID -> WRAM4 $D000)
    ld a, [wP2DlgTestReq]
    or a
    jr z, .noDteTest
    xor a
    ld [wP2DlgTestReq], a
    ld a, [wP2DlgTestId]
    call P2ExpandTestString
.noDteTest:

    ; Optional P3 core command hook (equip/inv/tome/cast/sram v2)
    ld a, [wP3CmdReq]
    or a
    jr z, .noP3Cmd
    ld b, a
    xor a
    ld [wP3CmdReq], a
    ld a, b
    call P3DispatchCmd
.noP3Cmd:

    ; Optional P4 battle command hook (deterministic combat/spell/status/growth/flee/drop)
    ld a, [wP4CmdReq]
    or a
    jr z, .noP4Cmd
    ld b, a
    xor a
    ld [wP4CmdReq], a
    ld a, b
    call P4DispatchCmd
.noP4Cmd:

    ; Optional P5 overworld systems command hook (RNG/zones/vehicles/Teleport/Warp/entrances)
    ld a, [wP5CmdReq]
    or a
    jr z, .noP5Cmd
    ld b, a
    xor a
    ld [wP5CmdReq], a
    ld a, b
    call P5DispatchCmd
.noP5Cmd:

    ; Optional P6 audio test hook (PlayBGM / PlaySFX / RestorePriorBGM)
    ld a, [wP6AudioReq]
    or a
    jr z, .noP6Aud
    ld b, a
    xor a
    ld [wP6AudioReq], a
    ld a, b
    cp 1
    jr nz, .chkP6Sfx
    ld a, [wP6AudioArg]
    call PlayBGM
    jr .noP6Aud
.chkP6Sfx:
    cp 2
    jr nz, .chkP6Rest
    ld a, [wP6AudioArg]
    call PlaySFX
    jr .noP6Aud
.chkP6Rest:
    call RestorePriorBGM
.noP6Aud:

    ; Optional P7 story event command hook
    ld a, [wP7CmdReq]
    or a
    jr z, .noP7Cmd
    ld b, a
    xor a
    ld [wP7CmdReq], a
    ld a, b
    call P7DispatchCmd
.noP7Cmd:

    ld a, [wGameState]
    cp STATE_TITLE
    jp z, .doTitle
    cp STATE_OVERWORLD
    jp z, .doOverworld
    cp STATE_TOWN
    jp z, .doTown
    cp STATE_BATTLE
    jp z, .doBattle
    cp STATE_MENU
    jp z, .doMenu
    cp STATE_SHOP
    jp z, .doShop
    cp STATE_DUNGEON
    jp z, .doDungeon
    cp STATE_ENDING
    jp z, .doEnding
    cp STATE_INTERIOR
    jp z, .doInterior
    cp STATE_NAMING
    jp z, .doNaming
    cp STATE_P3_MENU
    jp z, .doP3Menu
    cp STATE_P4_BATTLE
    jp z, .doP4Battle
    cp STATE_WORLDMAP
    jp z, .doWorldMap
    cp STATE_P7_SCENE
    jp z, .doP7Scene

    ; Continue placeholder
    ld a, BANK(TitlePostSelectUpdate)
    call SwitchROMBank
    call TitlePostSelectUpdate
    jp MainLoop

.doP7Scene:
    ld a, [wP7SceneNeedInit]
    or a
    jr z, .p7ScUpd
    xor a
    ld [wP7SceneNeedInit], a
    ld a, BANK(P7SceneInit)
    call SwitchROMBank
    call P7SceneInit
    jp MainLoop
.p7ScUpd:
    ld a, BANK(P7SceneUpdate)
    call SwitchROMBank
    call P7SceneUpdate
    jp MainLoop

.doWorldMap:
    ld a, [wWorldMapNeedInit]
    or a
    jr z, .wmUpdate
    xor a
    ld [wWorldMapNeedInit], a
    ld a, BANK(WorldMapInit)
    call SwitchROMBank
    call WorldMapInit
    jp MainLoop
.wmUpdate:
    ld a, BANK(WorldMapUpdate)
    call SwitchROMBank
    call WorldMapUpdate
    jp MainLoop

.doP4Battle:
    ld a, [wP4BattleNeedInit]
    or a
    jr z, .p4BattleUpdate
    xor a
    ld [wP4BattleNeedInit], a
    ld a, BANK(P4BattleUIInit)
    call SwitchROMBank
    call P4BattleUIInit
    jp MainLoop
.p4BattleUpdate:
    ld a, BANK(P4BattleUIUpdate)
    call SwitchROMBank
    call P4BattleUIUpdate
    jp MainLoop

.doP3Menu:
    ld a, [wP3MenuNeedInit]
    or a
    jr z, .p3MenuUpdate
    xor a
    ld [wP3MenuNeedInit], a
    ld a, BANK(P3MenuInit)
    call SwitchROMBank
    call P3MenuInit
    jp MainLoop
.p3MenuUpdate:
    ld a, BANK(P3MenuUpdate)
    call SwitchROMBank
    call P3MenuUpdate
    jp MainLoop

.doNaming:
    ld a, [wNamingNeedInit]
    or a
    jr z, .namingUpdate
    xor a
    ld [wNamingNeedInit], a
    ld a, BANK(NamingInit)
    call SwitchROMBank
    call NamingInit
    jp MainLoop
.namingUpdate:
    ld a, BANK(NamingUpdate)
    call SwitchROMBank
    call NamingUpdate
    jp MainLoop

.doInterior:
    ld a, [wIntNeedInit]
    or a
    jr z, .intUpdate
    xor a
    ld [wIntNeedInit], a
    ld a, BANK(InteriorInit)
    call SwitchROMBank
    call InteriorInit
    jp MainLoop
.intUpdate:
    ld a, BANK(InteriorUpdate)
    call SwitchROMBank
    call InteriorUpdate
    jp MainLoop

.doEnding:
    ld a, [wEndingNeedInit]
    or a
    jr z, .endingUpdate
    xor a
    ld [wEndingNeedInit], a
    ld a, BANK(EndingInit)
    call SwitchROMBank
    call EndingInit
    jp MainLoop
.endingUpdate:
    ld a, BANK(EndingUpdate)
    call SwitchROMBank
    call EndingUpdate
    jp MainLoop

.doDungeon:
    ld a, [wDungeonNeedInit]
    or a
    jr z, .dungeonUpdate
    xor a
    ld [wDungeonNeedInit], a
    ld a, BANK(DungeonInit)
    call SwitchROMBank
    call DungeonInit
    jp MainLoop
.dungeonUpdate:
    ld a, BANK(DungeonUpdate)
    call SwitchROMBank
    call DungeonUpdate
    jp MainLoop

.doMenu:
    ld a, [wMenuNeedInit]
    or a
    jr z, .menuUpdate
    xor a
    ld [wMenuNeedInit], a
    ld a, BANK(MenuInit)
    call SwitchROMBank
    call MenuInit
    jp MainLoop
.menuUpdate:
    ld a, BANK(MenuUpdate)
    call SwitchROMBank
    call MenuUpdate
    jp MainLoop

.doShop:
    ld a, [wShopNeedInit]
    or a
    jr z, .shopUpdate
    xor a
    ld [wShopNeedInit], a
    ld a, BANK(ShopInit)
    call SwitchROMBank
    call ShopInit
    jp MainLoop
.shopUpdate:
    ld a, BANK(ShopUpdate)
    call SwitchROMBank
    call ShopUpdate
    jp MainLoop

.doBattle:
    ld a, [wBattleNeedInit]
    or a
    jr z, .battleUpdate
    xor a
    ld [wBattleNeedInit], a
    ld a, BANK(BattleInit)
    call SwitchROMBank
    call BattleInit
    jp MainLoop

.battleUpdate:
    ld a, BANK(BattleUpdate)
    call SwitchROMBank
    call BattleUpdate
    jp MainLoop

.doTown:
    ld a, [wTownNeedInit]
    or a
    jr z, .townUpdate
    xor a
    ld [wTownNeedInit], a
    ld a, BANK(TownInit)
    call SwitchROMBank
    call TownInit
    jp MainLoop

.townUpdate:
    ld a, BANK(TownUpdate)
    call SwitchROMBank
    call TownUpdate
    jp MainLoop

.doTitle:
    ld a, BANK(TitleScreenUpdate)
    call SwitchROMBank
    call TitleScreenUpdate
    jp MainLoop

.doOverworld:
    ld a, [wOwNeedInit]
    or a
    jr z, .owUpdate
    xor a
    ld [wOwNeedInit], a
    ld a, BANK(OverworldInit)
    call SwitchROMBank
    call OverworldInit
    jp MainLoop

.owUpdate:
    ld a, BANK(OverworldUpdate)
    call SwitchROMBank
    call OverworldUpdate
    jp MainLoop

; ---------------------------------------------------------------------------
; VBlank Interrupt Handler
; ---------------------------------------------------------------------------
VBlankHandler::
    push af
    push bc
    push de
    push hl

    ; Apply scroll & window shadows
    ld a, [wScrollX]
    ldh [rSCX], a
    ld a, [wScrollY]
    ldh [rSCY], a
    ld a, [wWinY]
    ldh [rWY], a

    ; Flush queued overworld metatile strip (if any)
    ld a, [wStripCount]
    or a
    call nz, FlushStripQueue

    ; Run OAM DMA from wOAMBuffer ($C000)
    ld a, HIGH(wOAMBuffer)
    call hOAMDMA

    ; Tick GBC APU music sequencer (interrupt-safe bank save/restore)
    call AudioTickVBlank

    ld a, 1
    ld [wVBlankFlag], a
    ld hl, wFrameCounter
    inc [hl]

    pop hl
    pop de
    pop bc
    pop af
    reti

; ---------------------------------------------------------------------------
; FlushStripQueue - writes wStripCount metatiles (each 2x2 tiles + attr) to VRAM
; ---------------------------------------------------------------------------
FlushStripQueue:
    ld b, a
    xor a
    ld [wStripCount], a
    ld hl, wStripQueue
.entryLoop:
    ; Read VRAM addr into DE
    ld e, [hl]
    inc hl
    ld d, [hl]
    inc hl

    ; VRAM Bank 0: write TL, TR at DE, DE+1; BL, BR at DE+32, DE+33
    xor a
    ldh [rVBK], a
    ld a, [hl+] ; TL
    ld [de], a
    inc e
    ld a, [hl+] ; TR
    ld [de], a
    ld a, e
    add 31
    ld e, a
    jr nc, .noCarry1
    inc d
.noCarry1:
    ld a, [hl+] ; BL
    ld [de], a
    inc e
    ld a, [hl+] ; BR
    ld [de], a

    ; Read CGB attr byte into C
    ld c, [hl]
    inc hl

    ; VRAM Bank 1: write C to DE (BR), DE-1 (BL), DE-32 (TR), DE-33 (TL)
    ld a, 1
    ldh [rVBK], a
    ld a, c
    ld [de], a ; BR
    dec e
    ld [de], a ; BL
    ld a, e
    sub 32
    ld e, a
    jr nc, .noBorrow1
    dec d
.noBorrow1:
    ld a, c
    ld [de], a ; TL
    inc e
    ld [de], a ; TR

    dec b
    jr nz, .entryLoop

    xor a
    ldh [rVBK], a
    ret

; ---------------------------------------------------------------------------
; OAM DMA Template (copied to HRAM $FF80)
; ---------------------------------------------------------------------------
OAMDMATemplate:
    ldh [rDMA], a
    ld a, 40
.wait:
    dec a
    jr nz, .wait
    ret
OAMDMATemplateEnd:

; ---------------------------------------------------------------------------
; WaitVBlank / WaitVBlankPoll
; ---------------------------------------------------------------------------
WaitVBlank::
    xor a
    ld [wVBlankFlag], a
    ei ; Guarantee IME=1 before halt so WaitVBlank can never deadlock
.loop:
    halt
    nop
    ld a, [wVBlankFlag]
    or a
    jr z, .loop
    ret

WaitVBlankPoll::
    ldh a, [rLCDC]
    bit 7, a
    ret z
.wait:
    ldh a, [rLY]
    cp 144
    jr c, .wait
    ret

; ---------------------------------------------------------------------------
; SwitchROMBank - A = bank number (1..31)
; ---------------------------------------------------------------------------
SwitchROMBank::
    ld [wCurrentROMBank], a
    ld [rROMB0], a
    ret

; ---------------------------------------------------------------------------
; InitStarterParty - Bank 0 cross-bank wrapper for Menu's EnsurePartyInited
;   Ensures wParty, wGil=100, wItemPotions=3, wOwnedGear=$05 are initialized
;   immediately at New Game start rather than lazily on first menu/battle open.
; ---------------------------------------------------------------------------
InitStarterParty::
    ld a, [wCurrentROMBank]
    ld [wSavedBank], a
    ld a, BANK(EnsurePartyInited)
    call SwitchROMBank
    call EnsurePartyInited
    ld a, [wSavedBank]
    jp SwitchROMBank

; ---------------------------------------------------------------------------
; ReadOverworldMap - Bank 0 cross-bank O(1) lookup
;   Input:  B = world Y (0..255), C = world X (0..255)
;   Output: A = metatile ID (0..127)
;   Preserves: BC, DE
; ---------------------------------------------------------------------------
ReadOverworldMap::
    ld a, [wCurrentROMBank]
    ld [wSavedBank], a

    ; Bank = 4 + (B >> 6)
    ld a, b
    rlca
    rlca
    and $03
    add 4
    call SwitchROMBank

    ; Addr = $4000 + ((B & $3F) << 8) + C
    ld a, b
    and $3F
    add $40
    ld h, a
    ld l, c
    ld a, [hl]

    push af
    ld a, [wSavedBank]
    call SwitchROMBank
    pop af
    ret

; ---------------------------------------------------------------------------
; ReadJoypad
; ---------------------------------------------------------------------------
ReadJoypad::
    ld a, $20
    ldh [rP1], a
    ldh a, [rP1]
    ldh a, [rP1]
    cpl
    and $0F
    swap a
    ld b, a

    ld a, $10
    ldh [rP1], a
    ldh a, [rP1]
    ldh a, [rP1]
    ldh a, [rP1]
    ldh a, [rP1]
    cpl
    and $0F
    or b
    ld b, a

    ld a, $30
    ldh [rP1], a

    ld a, [wJoypadHeld]
    cpl
    and b
    ld [wJoypadPressed], a
    ld a, b
    ld [wJoypadHeld], a
    ret

; ---------------------------------------------------------------------------
; Utilities
; ---------------------------------------------------------------------------
MemClear::
.loop:
    xor a
    ld [hl+], a
    dec bc
    ld a, b
    or c
    jr nz, .loop
    ret

MemCopy::
.loop:
    ld a, [hl+]
    ld [de], a
    inc de
    dec bc
    ld a, b
    or c
    jr nz, .loop
    ret

LoadBGPalettes::
    or $80
    ldh [rBCPS], a
.loop:
    ld a, [hl+]
    ldh [rBCPD], a
    dec b
    jr nz, .loop
    ret

LoadOBJPalettes::
    or $80
    ldh [rOCPS], a
.loop:
    ld a, [hl+]
    ldh [rOCPD], a
    dec b
    jr nz, .loop
    ret

CopyFromBankToVRAM::
    push af
    ld a, [wCurrentROMBank]
    ld [wSavedBank], a
    pop af
    call SwitchROMBank
    call MemCopy
    ld a, [wSavedBank]
    jp SwitchROMBank

; ---------------------------------------------------------------------------
; Bank 0 Audio Trampolines (safe across ROM banks & VBlank)
; ---------------------------------------------------------------------------
AudioInit::
    ld a, [wCurrentROMBank]
    ld [wAudioSavedBank], a
    ld a, BANK(AudioInitImpl)
    call SwitchROMBank
    call AudioInitImpl
    ld a, [wAudioSavedBank]
    jp SwitchROMBank

PlayBGM::
    push af
    ld a, [wCurrentROMBank]
    ld [wAudioSavedBank], a
    ld a, BANK(AudioPlayBGMImpl)
    call SwitchROMBank
    pop af
    call AudioPlayBGMImpl
    ld a, [wAudioSavedBank]
    jp SwitchROMBank

PlaySFX::
    push af
    ld a, [wCurrentROMBank]
    ld [wAudioSavedBank], a
    ld a, BANK(AudioPlaySFXImpl)
    call SwitchROMBank
    pop af
    call AudioPlaySFXImpl
    ld a, [wAudioSavedBank]
    jp SwitchROMBank

AudioTickVBlank::
    ld a, [wCurrentROMBank]
    ld [wAudioSavedBank], a
    ld a, BANK(AudioUpdateImpl)
    call SwitchROMBank
    call AudioUpdateImpl
    ld a, [wAudioSavedBank]
    jp SwitchROMBank

RestorePriorBGM::
    ld a, [wPriorBGM]
    cp BGM_NONE
    ret z
    jp PlayBGM

; ---------------------------------------------------------------------------
; DecompressNESRoomToWRAM2 (Bank 0 cross-bank RLE decompressor)
;   Input: A = room_byte (bit 7 = Bank 15 vs Bank 14, bits 0..6 = room index)
;   Output: 256 raw super-metatile bytes in WRAM Bank 2 ($D400-$D4FF, matching NES $7400-$74FF)
; ---------------------------------------------------------------------------
DecompressNESRoomToWRAM2::
    ld b, a ; save room_byte
    ld a, [wCurrentROMBank]
    ld [wSavedBank], a

    ; Select ROM bank: 14 (NES Bank 4) if bit 7 == 0, else 15 (NES Bank 5)
    ld a, b
    bit 7, a
    ld a, 14
    jr z, .selBank
    ld a, 15
.selBank:
    call SwitchROMBank

    ; Read 16-bit NES pointer from $4000 + (room_idx * 2)
    ld a, b
    and $7F
    add a ; *2
    ld l, a
    ld h, $40
    ld e, [hl]
    inc hl
    ld a, [hl]
    sub $40 ; convert NES $80xx-$BFxx -> GBC $40xx-$7Fxx
    ld d, a
    ld h, d
    ld l, e ; HL = RLE stream source in ROMX

    ; Switch WRAM Bank to 2 ($D400-$D4FF) — disable IRQ so Stack ($DFFF in WRAM1) isn't touched!
    di
    ld a, 2
    ldh [rSVBK], a
    ld de, $D400
.rleLoop:
    ld a, [hl+]
    cp $FF
    jr z, .rleDone
    bit 7, a
    jr nz, .rleRun
    ; Literal byte
    ld [de], a
    inc de
    ld a, d
    cp $D5
    jr nz, .rleLoop
    jr .rleDone
.rleRun:
    and $7F
    ld b, a      ; tile value
    ld c, [hl]   ; run count (0 = 256)
    inc hl
.runFill:
    ld a, b
    ld [de], a
    inc de
    ld a, d
    cp $D5
    jr z, .rleDone
    dec c
    jr nz, .runFill
    jr .rleLoop

.rleDone:
    ld a, 1
    ldh [rSVBK], a
    ei
    ld a, [wSavedBank]
    jp SwitchROMBank

; ReadWRAM2HL - reads [WRAM2:HL] into A safely (preserves BC, DE, HL)
ReadWRAM2HL::
    push bc
    di
    ld a, 2
    ldh [rSVBK], a
    ld b, [hl]
    ld a, 1
    ldh [rSVBK], a
    ei
    ld a, b
    pop bc
    ret

; WriteWRAM2HL - writes A into [WRAM2:HL] safely (preserves A, BC, DE, HL)
WriteWRAM2HL::
    push bc
    ld b, a
    di
    ld a, 2
    ldh [rSVBK], a
    ld [hl], b
    ld a, 1
    ldh [rSVBK], a
    ei
    ld a, b
    pop bc
    ret

; CopyToWRAM2 - copies BC bytes from HL (current ROMX/WRAM0) to DE (WRAM Bank 2)
CopyToWRAM2::
    di
    ld a, 2
    ldh [rSVBK], a
.lp:
    ld a, [hl+]
    ld [de], a
    inc de
    dec bc
    ld a, b
    or c
    jr nz, .lp
    ld a, 1
    ldh [rSVBK], a
    ei
    ret

; ---------------------------------------------------------------------------
; WRAM Bank 3 ($D000-$D3FF 1 KB P3 Canonical State / SRAM v2 Mirror) Accessors
; ---------------------------------------------------------------------------
ReadWRAM3HL::
    push bc
    di
    ld a, 3
    ldh [rSVBK], a
    ld b, [hl]
    ld a, 1
    ldh [rSVBK], a
    ei
    ld a, b
    pop bc
    ret

WriteWRAM3HL::
    push bc
    ld b, a
    di
    ld a, 3
    ldh [rSVBK], a
    ld [hl], b
    ld a, 1
    ldh [rSVBK], a
    ei
    ld a, b
    pop bc
    ret

; Bank 0 Trampolines for P3 Core Engine (Bank 20)
P3InitDefaults::
    ld a, [wCurrentROMBank]
    ld [wSavedBank], a
    ld a, BANK(P3InitDefaultsImpl)
    call SwitchROMBank
    call P3InitDefaultsImpl
    ld a, [wSavedBank]
    jp SwitchROMBank

P3DispatchCmd::
    push af
    ld a, [wCurrentROMBank]
    ld [wSavedBank], a
    ld a, BANK(P3DispatchCmdImpl)
    call SwitchROMBank
    pop af
    call P3DispatchCmdImpl
    ld a, [wSavedBank]
    jp SwitchROMBank

; Bank 0 Trampoline for P4 Battle Core Engine (Bank 22)
P4DispatchCmd::
    ld c, a
    ld a, [wCurrentROMBank]
    push af
    ld a, BANK(P4DispatchCmdImpl)
    call SwitchROMBank
    ld a, c
    call P4DispatchCmdImpl
    pop af
    jp SwitchROMBank

; Bank 0 Trampoline for returning safely to Title Screen from any ROMX bank
ReturnToTitleScreen::
    xor a
    ld [wGameState], a
    ld a, BANK(TitleScreenInit)
    call SwitchROMBank
    jp TitleScreenInit

; Bank 0 Trampoline for P5 Overworld Systems (Bank 25)
P5DispatchCmd::
    ld c, a
    ld a, [wCurrentROMBank]
    push af
    ld a, BANK(P5DispatchCmdImpl)
    call SwitchROMBank
    ld a, c
    call P5DispatchCmdImpl
    pop af
    jp SwitchROMBank

; Bank 0 Trampoline for P7 Story Event Engine (Bank 27)
P7DispatchCmd::
    ld c, a
    ld a, [wCurrentROMBank]
    push af
    ld a, BANK(P7DispatchCmdImpl)
    call SwitchROMBank
    ld a, c
    call P7DispatchCmdImpl
    pop af
    jp SwitchROMBank

; ---------------------------------------------------------------------------
; WRAM Bank 4 ($D000-$D3FF 1 KB Dialogue Buffer) Safe Accessors
; ---------------------------------------------------------------------------
ReadWRAM4HL::
    push bc
    di
    ld a, 4
    ldh [rSVBK], a
    ld b, [hl]
    ld a, 1
    ldh [rSVBK], a
    ei
    ld a, b
    pop bc
    ret

WriteWRAM4HL::
    push bc
    ld b, a
    di
    ld a, 4
    ldh [rSVBK], a
    ld [hl], b
    ld a, 1
    ldh [rSVBK], a
    ei
    ld a, b
    pop bc
    ret

; ---------------------------------------------------------------------------
; Bank 0 Trampolines for P2 Dialogue Engine (Bank 18)
; ---------------------------------------------------------------------------
P2DialogueOpen::
    push af
    ld a, [wCurrentROMBank]
    ld [wSavedBank], a
    ld a, BANK(P2DialogueOpenImpl)
    call SwitchROMBank
    pop af
    call P2DialogueOpenImpl
    ld a, [wSavedBank]
    jp SwitchROMBank

P2DialogueUpdate::
    ld a, [wCurrentROMBank]
    ld [wSavedBank], a
    ld a, BANK(P2DialogueUpdateImpl)
    call SwitchROMBank
    call P2DialogueUpdateImpl
    ld a, [wSavedBank]
    jp SwitchROMBank

P2ExpandTestString::
    push af
    ld a, [wCurrentROMBank]
    ld [wSavedBank], a
    ld a, BANK(P2ExpandTestStringImpl)
    call SwitchROMBank
    pop af
    call P2ExpandTestStringImpl
    ld a, [wSavedBank]
    jp SwitchROMBank

InitDefaultPartyNames:
    ld a, 16
    ld [wP5RngIdx], a
    xor a
    ld [wPartySlotIds + 0], a ; Firion
    inc a
    ld [wPartySlotIds + 1], a ; Maria
    inc a
    ld [wPartySlotIds + 2], a ; Guy
    inc a
    ld [wPartySlotIds + 3], a ; Leon
    ld hl, DefaultPartyNamesData
    ld de, wPartyNames
    ld bc, 32
    jp MemCopy

DefaultPartyNamesData:
    ; "Firion", "Maria", "Guy", "Leon" in Menu Font tile IDs (8 bytes each, null-padded)
    db $1F, $3C, $45, $3C, $42, $41, $00, $00 ; Firion
    db $26, $34, $45, $3C, $34, $00, $00, $00 ; Maria
    db $20, $48, $4C, $00, $00, $00, $00, $00 ; Guy
    db $25, $38, $42, $41, $00, $00, $00, $00 ; Leon
