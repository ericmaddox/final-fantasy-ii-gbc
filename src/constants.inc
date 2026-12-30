; Final Fantasy II GBC - Global Constants & Tile IDs

IF !DEF(CONSTANTS_INC)
DEF CONSTANTS_INC EQU 1

; Game States
DEF STATE_TITLE     EQU 0
DEF STATE_OVERWORLD EQU 1
DEF STATE_CONTINUE  EQU 2
DEF STATE_TOWN      EQU 3
DEF STATE_BATTLE    EQU 4
DEF STATE_MENU      EQU 5
DEF STATE_SHOP      EQU 6
DEF STATE_DUNGEON   EQU 7
DEF STATE_ENDING    EQU 8
DEF STATE_INTERIOR  EQU 9
DEF STATE_NAMING    EQU 10
DEF STATE_P3_MENU   EQU 11
DEF STATE_P4_BATTLE EQU 12
DEF STATE_WORLDMAP  EQU 13
DEF STATE_P7_SCENE  EQU 14

; P7 Story State Addresses inside WRAM Bank 3 / SRAM v2 ($D1F0-$D20F)
DEF P7_STAGE        EQU $D1F0 ; 0..11 canonical main quest stage
DEF P7_FLAGS_LO     EQU $D1F1 ; bit0=IntroDefeat, 1=WildRose, 2=Ring, 3=Minwu, 4=Mythril, 5=Josef, 6=Bell, 7=Sunfire
DEF P7_FLAGS_HI     EQU $D1F2 ; bit0=DreadDestr, 1=Wyvern, 2=Ultima, 3=CycloneClr, 4=LeonJoin, 5=Emp1Def, 6=EmpFinalDef, 7=EndingDone
DEF P7_WORLD_FLAGS  EQU $D1F3 ; bit0=DreadActive, 1=CycloneActive, 2=AirshipUnlocked, 3=FynnLiberated
DEF P7_KEY_LO       EQU $D1F4 ; bit0=Ring, 1=Mythril, 2=Snowcraft, 3=Bell, 4=Torch, 5=Sunfire, 6=Wyvern, 7=CrystalRod
DEF P7_KEY_HI       EQU $D1F5 ; bit0=UltimaTome, 1=Pass, 2=Canoe
DEF P7_KW_LO        EQU $D1F6 ; bit0=WildRose, 1=Mythril, 2=Dreadnought, 3=Airship, 4=Sunfire, 5=Bell, 6=Mysidia, 7=Ultima
DEF P7_KW_HI        EQU $D1F7 ; bit0=Dragoon, 1=Wyvern, 2=Cyclone, 3=Jade
DEF P7_CHEST_BITS   EQU $D1F8 ; 8 bytes = 64 persistent chest bits ($D1F8-$D1FF)
DEF P7_BOSS_PHASE   EQU $D200 ; Multi-phase boss AI phase (0, 1, 2)
DEF P7_ACTIVE_GUEST EQU $D201 ; NES char ID in slot 3 (3=Minwu,4=Josef,5=Gordon,6=Leila,7=Ricard,8=Leon)
DEF P7_GIGAS_STAGE  EQU $D202 ; Mysidia Tower Gigas sequence: 0=Fire(#114), 1=Ice(#115), 2=Thunder(#116), 3=cleared

; P7 Story Event IDs (for P7TriggerEvent)
DEF EV_INTRO_BK     EQU 1  ; 4 Black Knights unwinnable battle -> Altair wake-up
DEF EV_HILDA_WR     EQU 2  ; Learn Wild Rose from Hilda
DEF EV_GUARD_RING   EQU 3  ; Ask Wild Rose -> Scott's Ring (GATED by KW Wild Rose)
DEF EV_MINWU_JOIN   EQU 4  ; Show Scott's Ring -> Minwu joins slot 3 (GATED by Ring)
DEF EV_SEMITT_MYTH  EQU 5  ; Semitt Falls Mythril chest -> Josef joins, Minwu leaves
DEF EV_SNOW_BELL    EQU 6  ; Snow Cavern Goddess's Bell -> Josef leaves, Gordon joins
DEF EV_KASHUAN_SUN  EQU 7  ; Kashuan Keep Sunfire (GATED by Goddess's Bell!)
DEF EV_DREAD_SPAWN  EQU 8  ; Dreadnought appears on Overworld
DEF EV_DREAD_DESTR  EQU 9  ; Destroy Dreadnought (GATED by Sunfire!) -> Gordon leaves, Leila joins
DEF EV_DEIST_WYV    EQU 10 ; Deist Wyvern -> Leila leaves, Ricard joins
DEF EV_MYSIDIA_ULT  EQU 11 ; Mysidia Ultima Tome (GATED by Crystal Rod!) + Cid Airship unlock
DEF EV_CYCLONE_SPWN EQU 12 ; Cyclone appears on Overworld (map swap!)
DEF EV_CYCLONE_EMP1 EQU 13 ; Cyclone Emperor Battle 1 -> Cyclone cleared, Ricard leaves, Leon joins
DEF EV_PANDA_EMP2   EQU 14 ; Pandaemonium Emperor Final Battle (multi-phase) -> Ending!
DEF EV_OPEN_CHEST   EQU 15 ; Persistent chest open (arg1=chest_id, arg2=key_bit)

; P7 Scene Visual IDs (wP7SceneId)
DEF SCENE_BK_INTRO  EQU 0
DEF SCENE_DREAD     EQU 1
DEF SCENE_CYCLONE   EQU 2
DEF SCENE_EMP_FINAL EQU 3
DEF SCENE_ENDING    EQU 4

; P5 Vehicle IDs (wP5Vehicle)
DEF P5VEH_FOOT      EQU 0
DEF P5VEH_CANOE     EQU 1
DEF P5VEH_SHIP      EQU 2
DEF P5VEH_SNOWCRAFT EQU 3
DEF P5VEH_CHOCOBO   EQU 4
DEF P5VEH_AIRSHIP   EQU 5

; P5 Docked Vehicle Positions in WRAM3 / SRAM v2 ($D1E0-$D1EF)
DEF P5_DOCK_SHIP_X  EQU $D1E0
DEF P5_DOCK_SHIP_Y  EQU $D1E1
DEF P5_DOCK_SNOW_X  EQU $D1E2
DEF P5_DOCK_SNOW_Y  EQU $D1E3
DEF P5_DOCK_CHOC_X  EQU $D1E4
DEF P5_DOCK_CHOC_Y  EQU $D1E5
DEF P5_DOCK_AIR_X   EQU $D1E6
DEF P5_DOCK_AIR_Y   EQU $D1E7

; P4 Battle Results (wP4BattleResult)
DEF BRES_ONGOING    EQU 0
DEF BRES_VICTORY    EQU 1
DEF BRES_FLED       EQU 2
DEF BRES_GAMEOVER   EQU 3

; P4 Battle Status Flags (16-bit: lo byte + hi byte)
DEF STAT_POISON     EQU %00000001 ; lo
DEF STAT_BLIND      EQU %00000010 ; lo
DEF STAT_SILENCE    EQU %00000100 ; lo
DEF STAT_STONE      EQU %00001000 ; lo
DEF STAT_SLEEP      EQU %00010000 ; lo
DEF STAT_PARALYZE   EQU %00100000 ; lo
DEF STAT_CONFUSE    EQU %01000000 ; lo
DEF STAT_KO         EQU %10000000 ; lo
DEF STAT2_MINI      EQU %00000001 ; hi
DEF STAT2_TOAD      EQU %00000010 ; hi
DEF STAT2_CURSE     EQU %00000100 ; hi
DEF STAT2_AMNESIA   EQU %00001000 ; hi

; P4 Element Bitmask
DEF ELEM_NONE       EQU %00000000
DEF ELEM_FIRE       EQU %00000001
DEF ELEM_ICE        EQU %00000010
DEF ELEM_BOLT       EQU %00000100
DEF ELEM_POISON     EQU %00001000
DEF ELEM_MIND       EQU %00010000
DEF ELEM_DEATH      EQU %00100000
DEF ELEM_MATTER     EQU %01000000
DEF ELEM_BODY       EQU %10000000

; P3 Character Struct Offsets (64 bytes per char in WRAM Bank 3 $D000-$D0FF)
DEF P3C_SIZE        EQU 64
DEF P3C_ID_FLAGS    EQU $00
DEF P3C_STATUS      EQU $01
DEF P3C_NAME        EQU $02 ; 6 bytes
DEF P3C_HP_LO       EQU $08
DEF P3C_HP_HI       EQU $09
DEF P3C_MAXHP_LO    EQU $0A
DEF P3C_MAXHP_HI    EQU $0B
DEF P3C_MP_LO       EQU $0C
DEF P3C_MP_HI       EQU $0D
DEF P3C_MAXMP_LO    EQU $0E
DEF P3C_MAXMP_HI    EQU $0F
DEF P3C_STR         EQU $10
DEF P3C_AGI         EQU $11
DEF P3C_STA         EQU $12
DEF P3C_INT         EQU $13
DEF P3C_SPI         EQU $14
DEF P3C_MAG         EQU $15
DEF P3C_EVA_CNT     EQU $16
DEF P3C_EVA_PCT     EQU $17
DEF P3C_DEF         EQU $18
DEF P3C_ATK         EQU $19
DEF P3C_EQ_HEAD     EQU $1A
DEF P3C_EQ_BODY     EQU $1B
DEF P3C_EQ_ARMS     EQU $1C
DEF P3C_EQ_RHAND    EQU $1D
DEF P3C_EQ_LHAND    EQU $1E
DEF P3C_GROWTH_FLG  EQU $1F
DEF P3C_WPN_LV      EQU $20 ; 8 bytes (Shield, Knife, Staff, Spear, Sword, Axe, Bow, Unarmed)
DEF P3C_WPN_XP      EQU $28 ; 8 bytes
DEF P3C_SPELLS      EQU $30 ; 16 bytes (16 spell slots)

; P3 WRAM Bank 3 Region Bases ($D000-$D3FF = 1 KB SRAM v2 image)
DEF P3_PARTY_BASE   EQU $D000 ; 256 B (4 x 64 B)
DEF P3_SPLV_BASE    EQU $D100 ; 64 B  (4 x 16 B spell levels)
DEF P3_SPXP_BASE    EQU $D140 ; 64 B  (4 x 16 B spell XP)
DEF P3_INV_BASE     EQU $D180 ; 64 B  (32 x 2 B [item_id, count])
DEF P3_KEYITEM_BASE EQU $D1C0 ; 16 B  (Key items separate from consumables)
DEF P3_META_BASE    EQU $D1D0 ; 32 B  (Gil, map_id, x, y, keywords, flags)
DEF P3_HDR_BASE     EQU $D3F0 ; 16 B  (SRAM v2 header + 2-byte checksum)

; P3 Item IDs (authentic NES IDs)
DEF ITEM_NONE        EQU $00
DEF ITEM_BUCKLER     EQU $31
DEF ITEM_BRONZE_SHLD EQU $32
DEF ITEM_KNIFE       EQU $3A
DEF ITEM_STAFF       EQU $41
DEF ITEM_SPEAR       EQU $4A
DEF ITEM_BROADSWORD  EQU $53
DEF ITEM_LONGSWORD   EQU $54
DEF ITEM_MYTHRIL_SWD EQU $55
DEF ITEM_AXE         EQU $61
DEF ITEM_BOW         EQU $68 ; Two-handed!
DEF ITEM_LEATHER_CAP EQU $70
DEF ITEM_BRONZE_HELM EQU $71
DEF ITEM_ROBE        EQU $7A
DEF ITEM_CLOTHES     EQU $7B
DEF ITEM_LEATHER_ARM EQU $7C
DEF ITEM_WHITE_ROBE  EQU $85
DEF ITEM_BRONZE_GLV  EQU $8E
; Consumables ($C0..$C9)
DEF ITEM_POTION      EQU $C0
DEF ITEM_HIPOTION    EQU $C1
DEF ITEM_ETHER       EQU $C2
DEF ITEM_ANTIDOTE    EQU $C3
DEF ITEM_EYEDROPS    EQU $C4
DEF ITEM_GOLDNEEDLE  EQU $C5
DEF ITEM_PHOENIX     EQU $C6
DEF ITEM_ELIXIR      EQU $C7
; Spell Tomes ($D0 + spell_id)
DEF TOME_CURE        EQU $D1
DEF TOME_LIFE        EQU $D2
DEF TOME_ESUNA       EQU $D3
DEF TOME_TELEPORT    EQU $D4
DEF TOME_WARP        EQU $D5
DEF TOME_FIRE        EQU $D6
DEF TOME_BLIZZARD    EQU $D7
DEF TOME_THUNDER     EQU $D8

; P3 Spell IDs (1..48; 1..5 field-castable)
DEF SPELL_NONE       EQU 0
DEF SPELL_CURE       EQU 1
DEF SPELL_LIFE       EQU 2
DEF SPELL_ESUNA      EQU 3
DEF SPELL_TELEPORT   EQU 4
DEF SPELL_WARP       EQU 5
DEF SPELL_FIRE       EQU 6
DEF SPELL_BLIZZARD   EQU 7
DEF SPELL_THUNDER    EQU 8
DEF SPELL_BASUNA     EQU 40
DEF SPELL_STONA      EQU 42
DEF SPELL_REVIVE     EQU 47

; SRAM v2 Slot Status Codes
DEF SRAMV2_OK        EQU 0
DEF SRAMV2_EMPTY     EQU 1
DEF SRAMV2_CORRUPT   EQU 2

; P2 Dialogue Modes (wP2DlgMode)
DEF P2DLG_NONE      EQU 0
DEF P2DLG_MENU      EQU 1 ; Talk / Ask / Item / Leave
DEF P2DLG_ASK_LIST  EQU 2 ; Learned keywords list
DEF P2DLG_ITEM_LIST EQU 3 ; Owned key items list
DEF P2DLG_TEXT      EQU 4 ; Paginated WRAM4 text (18 chars x 3 lines)

; Key Items — unified canonical layout matching P7_KEY_LO ($D1F4) / P7_KEY_HI ($D1F5)
; Lower byte (wKeyItemsLo / P7_KEY_LO):
DEF KEYITEM_RING      EQU %00000001 ; bit 0: Scott's Ring
DEF KEYITEM_MYTHRIL   EQU %00000010 ; bit 1: Mythril
DEF KEYITEM_SNOWCRAFT EQU %00000100 ; bit 2: Snowcraft
DEF KEYITEM_BELL      EQU %00001000 ; bit 3: Goddess Bell
DEF KEYITEM_TORCH     EQU %00010000 ; bit 4: Egil's Torch
DEF KEYITEM_SUNFIRE   EQU %00100000 ; bit 5: Sunfire
DEF KEYITEM_WYVERN    EQU %01000000 ; bit 6: Wyvern
DEF KEYITEM_CRYSTAL   EQU %10000000 ; bit 7: Crystal Rod
; Upper byte (wKeyItemsHi / P7_KEY_HI):
DEF KEYITEM_ULTIMA_HI EQU %00000001 ; bit 8: Ultima Tome
DEF KEYITEM_PASS_HI   EQU %00000010 ; bit 9: Pass
DEF KEYITEM_CANOE_HI  EQU %00000100 ; bit 10: Canoe

; Party Character IDs (wPartySlotIds)
DEF CHAR_ID_FIRION  EQU 0
DEF CHAR_ID_MARIA   EQU 1
DEF CHAR_ID_GUY     EQU 2
DEF CHAR_ID_LEON    EQU 3
DEF CHAR_ID_MINWU   EQU 4

; Facing Directions
DEF DIR_DOWN        EQU 0
DEF DIR_UP          EQU 1
DEF DIR_LEFT        EQU 2
DEF DIR_RIGHT       EQU 3

; Overworld Spawn (right outside Altair south gate on FF2 world map)
DEF OW_SPAWN_X      EQU 91
DEF OW_SPAWN_Y      EQU 118

; OAM CGB Attribute Flags
DEF OAMF_XFLIP      EQU %00100000
DEF OAMF_YFLIP      EQU %01000000
DEF OAMF_BANK1      EQU %00001000

; Menu Font Tile Indices (Title Screen VRAM layout)
DEF TILE_BLACK      EQU $00
DEF TILE_BLUE       EQU $01
DEF TILE_WIN_TL     EQU $02
DEF TILE_WIN_T      EQU $03
DEF TILE_WIN_TR     EQU $04
DEF TILE_WIN_L      EQU $05
DEF TILE_WIN_R      EQU $06
DEF TILE_WIN_BL     EQU $07
DEF TILE_WIN_B      EQU $08
DEF TILE_WIN_BR     EQU $09

DEF TILE_0          EQU $10
DEF TILE_A          EQU $1A
DEF TILE_a          EQU $34
DEF TILE_APOS       EQU $4E
DEF TILE_COMMA      EQU $4F
DEF TILE_PERIOD     EQU $50
DEF TILE_COLON      EQU $51
DEF TILE_DASH       EQU $52
DEF TILE_ELLIPSIS   EQU $53
DEF TILE_EXCL       EQU $54
DEF TILE_QUEST      EQU $55
DEF TILE_PCT        EQU $56

DEF TILE_SERIF_BASE EQU $60 ; 35 tiles
DEF TILE_LOGO_BASE  EQU $90 ; 32 tiles
DEF TILE_CURSOR     EQU $B0 ; 1 tile

; Title Screen CGB Palettes
DEF BGPAL_MENU      EQU 0
DEF BGPAL_TITLE_TXT EQU 1
DEF BGPAL_LOGO      EQU 2
DEF BGPAL_SUBTITLE  EQU 3
DEF OBJPAL_CURSOR   EQU 0

; Keyword Bitfield Flags (wLearnedKeywords)
DEF KWF_WILD_ROSE   EQU %00000001
DEF KWF_MYTHRIL     EQU %00000010
DEF KWF_DREADNOUGHT EQU %00000100

; Story Flags (wStoryFlags)
DEF STORYF_ALTAIR_PW     EQU %00000001
DEF STORYF_BOSS_DEFEATED    EQU %00000010
DEF STORYF_GOT_MYTHRIL      EQU %00000100
DEF STORYF_EMPEROR_DEFEATED EQU %00001000

; Dialogue Modes (wDlgMode)
DEF DLG_NONE        EQU 0
DEF DLG_ACTION_MENU EQU 1
DEF DLG_TEXT        EQU 2
DEF DLG_ASK_MENU    EQU 3
DEF DLG_LEARN_PEND  EQU 4

; Party Struct Offsets (16 bytes per character x 4 = 64 bytes in wParty)
DEF CHAR_SIZE       EQU 16
DEF CHAR_HP         EQU 0
DEF CHAR_MAXHP      EQU 1
DEF CHAR_MP         EQU 2
DEF CHAR_MAXMP      EQU 3
DEF CHAR_STR        EQU 4
DEF CHAR_INT        EQU 5
DEF CHAR_VIT        EQU 6
DEF CHAR_WPN_LV     EQU 7
DEF CHAR_WPN_XP     EQU 8
DEF CHAR_MAG_LV     EQU 9
DEF CHAR_MAG_XP     EQU 10
DEF CHAR_ROW        EQU 11 ; 0=Front, 1=Back
DEF CHAR_RHAND      EQU 12 ; 0=Knife, 1=BroadSwd
DEF CHAR_LHAND      EQU 13 ; 0=None, 1=Buckler
DEF CHAR_ARMOR      EQU 14 ; 0=Cloth, 1=Leather

; Battle Sub-states (wBattleState)
DEF BSTATE_CMD      EQU 0
DEF BSTATE_MSG      EQU 1
DEF BSTATE_VICTORY  EQU 2
DEF BSTATE_GROWTH   EQU 3

; Audio Track IDs (BGM) & SFX IDs (P6: mapped 1:1 to transpiled NES Bank 13 tracks!)
DEF BGM_TITLE       EQU 0  ; NES Track 1  (Prelude)
DEF BGM_OVERWORLD   EQU 1  ; NES Track 11 (Main Theme)
DEF BGM_TOWN        EQU 2  ; NES Track 4  (Town)
DEF BGM_BATTLE      EQU 3  ; NES Track 15 (Battle 1)
DEF BGM_VICTORY     EQU 4  ; NES Track 2  (Victory Fanfare)
DEF BGM_DUNGEON     EQU 5  ; NES Track 13 (Dungeon)
DEF BGM_BOSS        EQU 6  ; NES Track 16 (Battle 2 / Boss)
DEF BGM_SHIP        EQU 7  ; NES Track 17 (Ship)
DEF BGM_AIRSHIP     EQU 8  ; NES Track 18 (Airship)
DEF BGM_CHOCOBO     EQU 9  ; NES Track 3  (Chocobo)
DEF BGM_CASTLE      EQU 10 ; NES Track 7  (Castle / Palace)
DEF BGM_CAVE        EQU 11 ; NES Track 14 (Cave / Semitt Falls)
DEF BGM_PANDA       EQU 12 ; NES Track 19 (Pandaemonium)
DEF BGM_ENDING      EQU 13 ; NES Track 27 (Finale / Ending)
DEF END_TRACK1_FRAMES EQU 638 ; NES Track 27 max(ch_frames) from p6_music_manifest.json
DEF END_TRACK2_FRAMES EQU 128 ; NES Track 28 max(ch_frames) from p6_music_manifest.json
DEF BGM_GAMEOVER    EQU 14 ; NES Track 10 (Game Over / Requiem)
DEF BGM_NONE        EQU $FF

DEF SFX_NONE        EQU 0
DEF SFX_CURSOR      EQU 1
DEF SFX_CONFIRM     EQU 2
DEF SFX_HIT         EQU 3
DEF SFX_MAGIC       EQU 4
DEF SFX_SAVE        EQU 5
DEF SFX_KEYWORD     EQU 6
DEF SFX_CANCEL      EQU 7
DEF SFX_CRIT        EQU 8
DEF SFX_HEAL        EQU 9
DEF SFX_DOOR        EQU 10
DEF SFX_CHEST       EQU 11
DEF SFX_ENCOUNTER   EQU 12
DEF SFX_FLEE        EQU 13
DEF SFX_GROWTH      EQU 14

; Overworld Vehicles (wVehicleMode)
DEF VEH_FOOT        EQU 0
DEF VEH_CANOE       EQU 1
DEF VEH_SHIP        EQU 2
DEF VEH_AIRSHIP     EQU 3

; Enemy Types (wEnemyType)
DEF ENEMY_LEGEATER  EQU 0
DEF ENEMY_HORNET    EQU 1
DEF ENEMY_GOBLIN    EQU 2
DEF ENEMY_BOSS      EQU 3
DEF ENEMY_EMPEROR   EQU 4

; OAM Shadow Buffer in WRAM
DEF wShadowOAM      EQU $C000

ENDC
