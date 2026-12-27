; Final Fantasy II GBC - Extracted Binary Assets (Bank 2+)

SECTION "MenuAndTitleAssets", ROMX, BANK[2]

MenuFontTiles::
    INCBIN "menu_font.2bpp"
MenuFontTilesEnd::

TitleSerifTiles::
    INCBIN "title_serif.2bpp"
TitleSerifTilesEnd::

TitleLogoTiles::
    INCBIN "title_logo.2bpp"
TitleLogoTilesEnd::

CursorTile::
    INCBIN "cursor.2bpp"
CursorTileEnd::

OwTiles::
    INCBIN "ow_tiles.2bpp"
OwTilesEnd::

FirionOwTiles::
    INCBIN "firion_ow.2bpp"
FirionOwTilesEnd::

TownTiles::
    INCBIN "town_tiles.2bpp"
TownTilesEnd::

NpcSpriteTiles::
    INCBIN "npc_sprites.2bpp"
NpcSpriteTilesEnd::

EnemyLegEaterTiles::
    INCBIN "enemy_legeater.2bpp"
EnemyLegEaterTilesEnd::

EnemyHornetTiles::
    INCBIN "enemy_hornet.2bpp"
EnemyHornetTilesEnd::

EnemyGoblinTiles::
    INCBIN "enemy_goblin.2bpp"
EnemyGoblinTilesEnd::

VehiclesOwTiles::
    INCBIN "vehicles_ow.2bpp"
VehiclesOwTilesEnd::

PartyBattleTiles::
    INCBIN "party_battle.2bpp"
PartyBattleTilesEnd::

; 256x256 Overworld Map (4 x 16 KB banks = 64 rows per bank)
SECTION "OverworldMapQ0", ROMX[$4000], BANK[4]
OwMapQ0::
    INCBIN "ow_map_q0.bin"

SECTION "OverworldMapQ1", ROMX[$4000], BANK[5]
OwMapQ1::
    INCBIN "ow_map_q1.bin"

SECTION "OverworldMapQ2", ROMX[$4000], BANK[6]
OwMapQ2::
    INCBIN "ow_map_q2.bin"

SECTION "OverworldMapQ3", ROMX[$4000], BANK[7]
OwMapQ3::
    INCBIN "ow_map_q3.bin"

; P1: All 160 RLE-compressed NES Interior Maps (Bank 14 = NES Bank 4 [96 rooms], Bank 15 = NES Bank 5 [64 rooms])
SECTION "NESInteriorBank4", ROMX[$4000], BANK[14]
NESInteriorBank4::
    INCBIN "interior_bank4.bin"

SECTION "NESInteriorBank5", ROMX[$4000], BANK[15]
NESInteriorBank5::
    INCBIN "interior_bank5.bin"

; P1: Full NES Bank 3 Interior CHR (1,024 tiles = 16 KB in Bank 17) for runtime $E528 compositing
SECTION "NESInteriorBank3CHR", ROMX[$4000], BANK[17]
NESInteriorBank3CHR::
    INCBIN "int_bank3_chr.2bpp"

; P4: Bank 7 Monster Tiles (64 tiles = 1 KB in Bank 24) + All 9 Party Battle Sprites
SECTION "P4MonsterCHR", ROMX, BANK[24]
P4EnemyChr::
    INCBIN "p4_enemy_chr.2bpp"
P4EnemyChrEnd::

PartyAll9Tiles::
    INCBIN "party_all9.2bpp"
PartyAll9TilesEnd::

P4BackdropTiles::
    INCBIN "p4_backdrops.2bpp"
P4BackdropTilesEnd::

; Reserve Bank 31 so rgblink/rgbfix produces a 512 KB MBC3 cartridge
SECTION "ROMSize512KBMarker", ROMX, BANK[31]
    db "FF2GBC-512K"
