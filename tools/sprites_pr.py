#!/usr/bin/env python3
"""Original GBC 2bpp Party Sprites in Final Fantasy II Pixel Remaster Style.

All sprites in this module are 100% original 16x16 pixel art authored for the
Game Boy Color's 4-color-per-OBJ hardware palette (Color 0 = transparent).
No assets are ripped from any commercial Pixel Remaster release.

Phase 0: Firion (Overworld / Town / Interior 4-direction walk + Battle pose).
"""

# ---------------------------------------------------------------------------
# FF2 Pixel Remaster Reference Colorways (Hex -> GBC RGB555)
# ---------------------------------------------------------------------------
# Formula: r5 = round(R * 31 / 255), g5 = round(G * 31 / 255), b5 = round(B * 31 / 255)
# Using floor(c / 8) for exact standard GBC 5-bit channel mapping:
#   #242034 -> (36>>3, 32>>3, 52>>3)   = RGB555( 4,  4,  6)  Deep Navy/Ink Outline & Boots
#   #C82838 -> (200>>3, 40>>3, 56>>3)  = RGB555(25,  5,  7)  Firion Crimson Bandana & Tunic
#   #F4D6B8 -> (244>>3, 214>>3, 184>>3)= RGB555(30, 26, 23)  Warm Skin / Silver-White Hair & Trim

FIRION_PR_PALETTE = {
    "name": "Firion",
    "reference": "FF2 Pixel Remaster (crimson bandana/tunic, silver-white hair, dark navy armor/boots)",
    "colors": [
        {"idx": 0, "role": "Transparent", "hex": "#000000", "rgb555": (0, 0, 0)},
        {"idx": 1, "role": "Outline / Boots / Shadow", "hex": "#242034", "rgb555": (4, 4, 6)},
        {"idx": 2, "role": "Crimson Bandana & Tunic", "hex": "#C82838", "rgb555": (25, 5, 7)},
        {"idx": 3, "role": "Skin / Silver Hair / Trim", "hex": "#F4D6B8", "rgb555": (30, 26, 23)},
    ],
}


def _grid_to_4tiles_2bpp(grid: list[str]) -> bytes:
    """Convert a 16x16 pixel grid ('.','1','2','3') into 4 GBC 8x8 2bpp tiles (TL, TR, BL, BR)."""
    assert len(grid) == 16, f"Expected 16 rows, got {len(grid)}"
    for i, row in enumerate(grid):
        assert len(row) == 16, f"Row {i} has length {len(row)}, expected 16"

    cmap = {".": 0, "1": 1, "2": 2, "3": 3}
    out = bytearray()
    for ty in (0, 8):
        for tx in (0, 8):
            for y in range(8):
                lo = 0
                hi = 0
                row = grid[ty + y]
                for x in range(8):
                    v = cmap[row[tx + x]]
                    bit = 7 - x
                    if v & 1:
                        lo |= 1 << bit
                    if v & 2:
                        hi |= 1 << bit
                out.append(lo)
                out.append(hi)
    return bytes(out)


# ---------------------------------------------------------------------------
# Firion 16x16 Original GBC 2bpp Art (Pixel Remaster Style)
#   '.' = 0 (transparent)
#   '1' = 1 (#242034 deep navy outline / eyes / belt / boots)
#   '2' = 2 (#C82838 crimson bandana / tunic / cape)
#   '3' = 3 (#F4D6B8 warm skin / silver hair / trim / blade)
# ---------------------------------------------------------------------------

# Tiles $00-$03: Down (front view, bandana knot on right, left foot slightly forward;
#                XFLIP creates smooth alternating right-foot stride!)
FIRION_DOWN = [
    "....11111111....",
    "...1222222221...",
    "..122222222221..",
    "..1223333332212.",
    "..1333333333312.",
    "..131333333131..",
    "..133333333331..",
    "...1133333311...",
    "..122133331221..",
    ".12222122122221.",
    ".13222222222231.",
    "..111111111111..",
    "...1222112221...",
    "...1111..1221...",
    "...1111..1111...",
    ".........1111...",
]

# Tiles $04-$07: Up (back view, crimson bandana with fluttering twin tails,
#                silver hair nape, crimson cape, alternating stride on XFLIP)
FIRION_UP = [
    "....11111111....",
    "...1222222221...",
    "..122222222221..",
    "..122221122221..",
    "..133322223331..",
    "..133322223331..",
    "...1312222131...",
    "...1122112211...",
    "..122222222221..",
    ".12222222222221.",
    ".12222222222221.",
    "..122211112221..",
    "...1221..1221...",
    "...1111..1221...",
    "...1111..1111...",
    ".........1111...",
]

# Tiles $08-$0B: Left Idle (standing side profile facing left; XFLIP = Right Idle)
FIRION_LEFT_IDLE = [
    "....1111111.....",
    "...122222221....",
    "..122222222211..",
    "..1223332222221.",
    "..1333333331221.",
    "..13133333311...",
    "..133333331.....",
    "...11333311.....",
    "...132222221....",
    "..13222222221...",
    "..13222112221...",
    "...111111111....",
    "....1222221.....",
    "....1111111.....",
    "....111.111.....",
    "....111.111.....",
]

# Tiles $0C-$0F: Left Walk Stride (1px bounce, arms & legs wide in stride, ribbon streaming;
#                XFLIP = Right Walk Stride)
FIRION_LEFT_WALK = [
    "................",
    "....1111111.....",
    "...12222222111..",
    "..1222222222221.",
    "..1223332221221.",
    "..13333333311...",
    "..1313333331....",
    "..133333331.....",
    "...11333311.....",
    "..13222222221...",
    ".1322222222221..",
    "..11111111111...",
    "...1221..1221...",
    "..1111....1111..",
    "..111......111..",
    "................",
]

# Battle Pose (16x16 left-facing Pixel Remaster combat stance: sword raised forward,
# red bandana + streaming ribbon, silver hair, crimson tunic + pauldron, wide stance)
FIRION_BATTLE = [
    ".1.....111111...",
    ".13...12222221..",
    "..13.1222222221.",
    "..13.12233322221",
    "...1313333331221",
    "...13131333311..",
    "....11333331....",
    "...133133311....",
    "..13122222221...",
    "...1.122222221..",
    ".....122112221..",
    ".....11111111...",
    "....1221..1221..",
    "...1111....1221.",
    "..1111.....1111.",
    "..111.......111.",
]


def build_firion_ow_2bpp() -> bytes:
    """Return 16-tile (256-byte) Firion overworld/town/interior walk sprite sheet."""
    out = bytearray()
    out.extend(_grid_to_4tiles_2bpp(FIRION_DOWN))
    out.extend(_grid_to_4tiles_2bpp(FIRION_UP))
    out.extend(_grid_to_4tiles_2bpp(FIRION_LEFT_IDLE))
    out.extend(_grid_to_4tiles_2bpp(FIRION_LEFT_WALK))
    assert len(out) == 256
    return bytes(out)


def build_firion_battle_2bpp() -> bytes:
    """Return 4-tile (64-byte) Firion Pixel Remaster battle sprite."""
    out = _grid_to_4tiles_2bpp(FIRION_BATTLE)
    assert len(out) == 64
    return out
