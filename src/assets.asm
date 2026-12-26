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

; Reserve Bank 31 so rgblink/rgbfix produces a 512 KB MBC3 cartridge
SECTION "ROMSize512KBMarker", ROMX, BANK[31]
    db "FF2GBC-512K"
