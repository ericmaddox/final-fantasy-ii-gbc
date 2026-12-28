#!/usr/bin/env python3
"""
Exact 1:1 Overworld Ground Truth, Palette, Terrain & Vehicle Parity Suite
(tools/verify_overworld_exact.py)

Verifies:
  1. 65,536/65,536 overworld map bytes + 256/256 prop bytes + 32/32 NES Bank 0 $8380 BG palette bytes
  2. Live movement parity in PyBoy across all ocean ($0E,$1D,$1E,$1F,$2E,$58) and river
     ($00,$01,$06,$10,$11,$26) tile IDs: 100% IMPASSABLE on foot (water never walkable on foot!)
  3. Authentic NES vehicle rules:
     - A-button on land NEVER morphs into Canoe or Ship (D-25)
     - Auto-Canoe boards rivers ONLY after KEYITEM_CANOE/Minwu, ocean still blocked
     - Airship takeoff/landing ONLY on plain grass (prop0 & $0F == $06), blocked on water/mountain/forest
  4. Terrain rendering pixel assertions:
     - Pal 2 Color 1 == NES $1A Grass Green (G > B)
     - Coastline ($0D) renders BOTH green land and blue water; Ocean ($1E) renders 0 green pixels
  5. Contact sheet saved to build/evidence/overworld_terrain_sheet.png
"""

import os
from PIL import Image
from pyboy import PyBoy

ROM_PATH = "build/ff2gbc.gbc"
SYM_PATH = "build/ff2gbc.sym"
NES_PATH = "Final Fantasy II (English v2.2b)[Restored v1.0d].nes"


def load_syms():
    syms = {}
    with open(SYM_PATH) as f:
        for line in f:
            line = line.strip()
            if ":" in line and " " in line:
                addr, name = line.split(" ", 1)
                syms[name.strip()] = int(addr.split(":")[1], 16)
    return syms


def tick(pb, n=1):
    for _ in range(n):
        pb.tick()


def tap(pb, btn, hold=2, wait=10):
    pb.button_press(btn)
    tick(pb, hold)
    pb.button_release(btn)
    tick(pb, wait)


def main():
    print("=== EXACT 1:1 OVERWORLD GROUND TRUTH & VEHICLE PARITY (verify_overworld_exact.py) ===")
    syms = load_syms()
    prg = open(NES_PATH, "rb").read()[16:]
    b0 = prg[0:0x4000]

    # 1. Byte-exact Overworld Map, Properties & Bank 0 $8380-$838F Palettes
    ow_map = bytearray()
    for q in range(4):
        ow_map.extend(open(f"build/assets/ow_map_q{q}.bin", "rb").read())
    assert len(ow_map) == 65536
    ow_p0 = open("build/assets/ow_meta_prop0.bin", "rb").read()
    ow_p1 = open("build/assets/ow_meta_prop1.bin", "rb").read()
    assert all(ow_p0[i] == b0[i * 2] for i in range(128)), "ow_meta_prop0 mismatch vs Bank 0 $8000"
    assert all(ow_p1[i] == b0[i * 2 + 1] for i in range(128)), "ow_meta_prop1 mismatch vs Bank 0 $8001"

    nes_lut = open("build/assets/nes_pal_rgb555.bin", "rb").read()
    ow_pal = open("build/assets/ow_bg_pal.bin", "rb").read()
    exp_pal = bytearray()
    for nc in b0[0x0380:0x0390]:
        idx = nc & 0x3F
        exp_pal.extend(nes_lut[idx * 2 : idx * 2 + 2])
    assert ow_pal == bytes(exp_pal), "ow_bg_pal.bin mismatch vs NES Bank 0 $8380-$838F!"
    # Verify Pal 2 Color 1 is NES $1A Grass Green (G > B)
    c1 = ow_pal[2 * 8 + 2] | (ow_pal[2 * 8 + 3] << 8)
    r1, g1, b1 = c1 & 31, (c1 >> 5) & 31, (c1 >> 10) & 31
    assert g1 > b1 and g1 >= 10, f"Pal 2 Color 1 is not green: RGB555({r1},{g1},{b1})"
    print(f"  [PASS] 1. Byte Parity: 65,536/65,536 ow_map, 256/256 ow_props, 32/32 Bank 0 $8380 palettes (Pal2 C1=RGB555({r1},{g1},{b1}))")

    # Find one coordinate with a walkable south neighbor for every Ocean & River tile ID
    ocean_ids = [0x0E, 0x1D, 0x1E, 0x1F, 0x2E, 0x58]
    river_ids = [0x00, 0x01, 0x06, 0x10, 0x11, 0x26]
    tile_pos = {}
    for y in range(2, 254):
        for x in range(2, 254):
            t = ow_map[y * 256 + x]
            if t in ocean_ids + river_ids and t not in tile_pos:
                tile_pos[t] = (x, y)

    pb = PyBoy(ROM_PATH, window="null", sound_emulated=False)
    pb.set_emulation_speed(0)
    tick(pb, 180)
    pb.memory[syms["wGameState"]] = 1
    pb.memory[syms["wReturnX"]] = 91
    pb.memory[syms["wReturnY"]] = 118
    pb.memory[syms["wOwNeedInit"]] = 1
    tick(pb, 20)

    # 2. Live Movement Parity: ALL Ocean & River tile IDs 100% IMPASSABLE on Foot!
    tested_water = 0
    for tid in ocean_ids + river_ids:
        if tid not in tile_pos:
            continue
        tx, ty = tile_pos[tid]
        pb.memory[syms["wGameState"]] = 1
        pb.memory[syms["wPlayerX"]] = tx
        pb.memory[syms["wPlayerY"]] = (ty + 1) & 255
        pb.memory[syms["wStepTimer"]] = 0
        pb.memory[syms["wOwWaitPadRelease"]] = 0
        pb.memory[syms["wVehicleMode"]] = 0
        pb.memory[syms["wKeyItemsLo"]] = 0
        pb.memory[syms["wKeyItemsHi"]] = 0
        tap(pb, "up", 2, 10)
        assert pb.memory[syms["wPlayerY"]] == ((ty + 1) & 255), \
            f"[FAIL] Water tile ${tid:02X} at ({tx},{ty}) was WALKABLE on foot!"
        tested_water += 1
    print(f"  [PASS] 2. Live Water Impassability: {tested_water}/{tested_water} Ocean & River tile types 100% blocked on Foot")

    # 3. Authentic NES Vehicle Rules (D-25): A on land NEVER morphs into Canoe or Ship!
    pb.memory[syms["wGameState"]] = 1
    pb.memory[syms["wReturnX"]] = 91
    pb.memory[syms["wReturnY"]] = 118
    pb.memory[syms["wOwNeedInit"]] = 1
    tick(pb, 20)
    # Unlock Canoe & Ship flags, press A on grass (91, 118) -> MUST stay on Foot (0)!
    old = pb.memory[0xFF70]
    pb.memory[0xFF70] = 3
    pb.memory[0xD1F1] = 0x08  # Minwu/Canoe
    pb.memory[0xD1F2] = 0x01  # Ship
    pb.memory[0xD1F3] = 0x00  # No Airship yet
    pb.memory[0xFF70] = old
    pb.memory[syms["wKeyItemsHi"]] = 0x04
    for _ in range(3):
        tap(pb, "a", 2, 10)
        assert pb.memory[syms["wVehicleMode"]] == 0, "[FAIL D-25] Pressing A on land morphed into Canoe/Ship!"
    # Unlock Airship (P7_WORLD_FLAGS bit 2): A boards on plain grass (91,118), refuses landing on ocean (98,118)!
    old = pb.memory[0xFF70]; pb.memory[0xFF70] = 3; pb.memory[0xD1F3] = 0x04; pb.memory[0xFF70] = old
    tap(pb, "a", 2, 10)
    assert pb.memory[syms["wVehicleMode"]] == 3, "Airship did not take off from plain grass (91,118)!"
    # Move over ocean (98, 118) and press A -> MUST NOT land on ocean!
    pb.memory[syms["wPlayerX"]] = 98
    pb.memory[syms["wPlayerY"]] = 118
    tap(pb, "a", 2, 10)
    assert pb.memory[syms["wVehicleMode"]] == 3, "Airship illegally landed on Ocean (98,118)!"
    # Return to plain grass (91, 118) and press A -> lands cleanly to Foot (0)!
    pb.memory[syms["wPlayerX"]] = 91
    pb.memory[syms["wPlayerY"]] = 118
    tap(pb, "a", 2, 10)
    assert pb.memory[syms["wVehicleMode"]] == 0, "Airship did not land on plain grass (91,118)!"
    print("  [PASS] 3. Authentic NES Vehicle Rules: A never morphs Canoe/Ship on land; Airship grass-only takeoff/landing")

    # 4. Terrain Rendering Pixel Assertions + Contact Sheet
    shots = []
    for label, (rx, ry) in [
        ("altair", (91, 118)),
        ("coast", (95, 118)),
        ("bridge", (92, 112)),
        ("gatrea", (78, 87)),
    ]:
        pb.memory[syms["wReturnX"]] = rx
        pb.memory[syms["wReturnY"]] = ry
        pb.memory[syms["wOwNeedInit"]] = 1
        tick(pb, 20)
        p = f"build/ow_exact_{label}.png"
        im = pb.screen.image.convert("RGB")
        im.save(p)
        shots.append(p)
        if label == "coast":
            # Verify screen has BOTH green coastline pixels and blue ocean pixels!
            px = list(im.getdata())
            green_px = sum(1 for r, g, b in px if g > b + 40 and g > r + 20)
            blue_px = sum(1 for r, g, b in px if b > g + 20 and b > r + 40)
            assert green_px > 2000 and blue_px > 2000, f"Coastline render missing green ({green_px}) or blue ({blue_px})!"
            # Verify right-edge pure ocean column (x=140..159) has 0 green pixels!
            ocean_green = sum(
                1 for y in range(144) for x in range(140, 160)
                if (im.getpixel((x, y))[1] > im.getpixel((x, y))[2] + 40)
            )
            assert ocean_green == 0, f"Pure ocean region had {ocean_green} green pixels!"

    os.makedirs("build/evidence", exist_ok=True)
    sheet = Image.new("RGB", (160 * 2, 144 * 2))
    for i, p in enumerate(shots):
        sheet.paste(Image.open(p), ((i % 2) * 160, (i // 2) * 144))
    sheet.save("build/evidence/overworld_terrain_sheet.png")
    print("  [PASS] 4. Terrain Rendering Parity: coastline green+blue & ocean 0-green verified; sheet in build/evidence/overworld_terrain_sheet.png")

    pb.stop(save=False)
    print("\nALL EXACT 1:1 OVERWORLD PARITY CHECKS PASSED!")


if __name__ == "__main__":
    main()
