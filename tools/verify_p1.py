#!/usr/bin/env python3
"""
Phase P1 Checkpoint 2 Verification:
1. Byte-exact WRAM Bank 2 verification against NES ROM:
   - 256/256 raw RLE super-metatiles ($D400-$D4FF)
   - 1,024/1,024 expanded & tagged 32x32 metatiles ($D000-$D3FF)
   for Altair (Map $05, Bank 4), Map $04 (Bank 5 cross-bank), and Semitt Falls B1F (Map $2F, Bank 4).
2. Walking collision tests via real D-pad input in PyBoy:
   - Altair: walls, trees, buildings, water (assert blocked), open road (assert moved).
   - Semitt Falls B1F: cavern walls left & right (assert blocked), corridor floor (assert moved).
3. Walking door & stair warp tests via real D-pad input in PyBoy:
   - Every door in Altair (7 doors) and every door/stair in Semitt Falls B1F (1 door + 1 stair)
     verified against exact NES destination Map ID and (spawnX, spawnY).
4. Clean exit back to Overworld from both Altair and Semitt Falls B1F verified against
   exact NES Bank 0 $B4C0/$B4E0 overworld exit coordinates.
5. Captures screenshots build/p1_nes_altair.png and build/p1_nes_semitt.png.
"""

import os
import sys
from pyboy import PyBoy

NES_ROM = "Final Fantasy II (English v2.2b)[Restored v1.0d].nes"
GBC_ROM = "build/ff2gbc.gbc"
SYM_FILE = "build/ff2gbc.sym"


def load_syms(path):
    syms = {}
    with open(path) as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith(";"):
                continue
            parts = line.split()
            if len(parts) >= 2 and ":" in parts[0]:
                syms[parts[1]] = int(parts[0].split(":")[1], 16)
    return syms


def expected_nes_room_and_grid(prg, map_id):
    b0 = prg[0x0000:0x4000]
    hdr = b0[0x2000 + map_id * 16 : 0x2000 + map_id * 16 + 16]
    rb = b0[0x3200 + map_id]
    tf = b0[0x3300 + map_id]
    is_cave = (tf & 1) != 0

    bank_base = 0x14000 if (rb & 0x80) else 0x10000
    ridx = rb & 0x7F
    ptr = prg[bank_base + ridx * 2] | (prg[bank_base + ridx * 2 + 1] << 8)
    off = bank_base + (ptr - 0x8000)
    raw_sm = bytearray()
    while len(raw_sm) < 256:
        b = prg[off]
        off += 1
        if b == 0xFF:
            break
        if b & 0x80:
            cnt = prg[off]
            off += 1
            if cnt == 0:
                cnt = 256
            raw_sm.extend([b & 0x7F] * cnt)
        else:
            raw_sm.append(b)
    raw_sm = bytes(raw_sm[:256])

    sbase = 0x0800 if is_cave else 0x0700
    s_tl = list(b0[sbase : sbase + 64]) + list(b0[0x0900:0x0940])
    s_tr = list(b0[sbase + 0x40 : sbase + 0x80]) + list(b0[0x0940:0x0980])
    s_bl = list(b0[sbase + 0x80 : sbase + 0xC0]) + list(b0[0x0980:0x09C0])
    s_br = list(b0[sbase + 0xC0 : sbase + 0x100]) + list(b0[0x09C0:0x0A00])

    grid = bytearray(1024)
    for y in range(16):
        for x in range(16):
            s = raw_sm[y * 16 + x] & 0x7F
            grid[(y * 2) * 32 + x * 2] = s_tl[s]
            grid[(y * 2) * 32 + x * 2 + 1] = s_tr[s]
            grid[(y * 2 + 1) * 32 + x * 2] = s_bl[s]
            grid[(y * 2 + 1) * 32 + x * 2 + 1] = s_br[s]

    props = bytearray(b0[0x0B00:0x0C00])
    props[0x4D] = hdr[6]
    props[0x6F] = hdr[6]
    counters = [0x80, 0xA0, 0xB0, 0xC0, 0xD0, 0xE0, 0xF0]
    hidx = 0
    warps = []
    for i in range(1024):
        t = grid[i]
        if 0x39 <= t <= 0x3F:
            kind = t - 0x39
            dest = hdr[7 + hidx]
            hidx += 1
            x_idx = counters[kind]
            counters[kind] += 2
            new_t = x_idx >> 1
            props[x_idx + 1] = dest
            grid[i] = new_t
            if props[x_idx] & 0xA0:
                warps.append((i % 32, i // 32, new_t, props[x_idx], dest, b0[0x3000 + dest] & 0x1F, b0[0x3100 + dest]))
    return rb, raw_sm, bytes(grid), props, warps


def read_wram2_slice(pyboy, start_addr, length):
    saved_svbk = pyboy.memory[0xFF70]
    pyboy.memory[0xFF70] = 2
    data = bytes(pyboy.memory[start_addr + i] for i in range(length))
    pyboy.memory[0xFF70] = saved_svbk
    return data


def load_interior(pyboy, syms, map_id, x, y):
    pyboy.memory[syms["wIntMapId"]] = map_id
    pyboy.memory[syms["wIntX"]] = x
    pyboy.memory[syms["wIntY"]] = y
    pyboy.memory[syms["wIntNeedInit"]] = 1
    pyboy.memory[syms["wGameState"]] = 9  # STATE_INTERIOR
    for _ in range(15):
        pyboy.tick()
    assert pyboy.memory[syms["wIntNeedInit"]] == 0, f"Map ${map_id:02X} failed to init"


def walk_step(pyboy, direction, hold_frames=4, wait_frames=14):
    pyboy.button_press(direction)
    for _ in range(hold_frames):
        pyboy.tick()
    pyboy.button_release(direction)
    for _ in range(wait_frames):
        pyboy.tick()


def main():
    prg = open(NES_ROM, "rb").read()[16:]
    b0 = prg[0x0000:0x4000]
    syms = load_syms(SYM_FILE)

    pyboy = PyBoy(GBC_ROM, window="null", sound_emulated=False)
    pyboy.set_emulation_speed(0)
    for _ in range(180):
        pyboy.tick()
    assert pyboy.memory[syms["wIsCGB"]] == 1, "ROM must boot in CGB mode"

    # ------------------------------------------------------------------
    # 1. Byte-exact WRAM Bank 2 verification (raw 256 B + expanded 1024 B)
    # ------------------------------------------------------------------
    for map_id, label, sx, sy in [
        (0x05, "Altair (Bank 4)", 2, 19),
        (0x04, "Map $04 (Bank 5 cross-bank)", 9, 28),
        (0x2F, "Semitt Falls B1F (Bank 4)", 3, 3),
    ]:
        rb, exp_raw, exp_grid, _, _ = expected_nes_room_and_grid(prg, map_id)
        load_interior(pyboy, syms, map_id, sx, sy)
        got_raw = read_wram2_slice(pyboy, 0xD400, 256)
        got_grid = read_wram2_slice(pyboy, 0xD000, 1024)
        assert got_raw == exp_raw, f"Raw WRAM2 mismatch on {label} (room=${rb:02X})"
        assert got_grid == exp_grid, f"Expanded 32x32 WRAM2 mismatch on {label} (room=${rb:02X})"
        print(f"  [PASS] {label}: room=${rb:02X} -> 256/256 raw + 1,024/1,024 expanded WRAM2 bytes match NES ROM")

    # ------------------------------------------------------------------
    # 2. Altair (Map $05) Screenshot + Walking Collision Tests
    # ------------------------------------------------------------------
    _, _, alt_grid, alt_props, alt_warps = expected_nes_room_and_grid(prg, 0x05)
    # Capture Altair town square screenshot (near Inn, Rebel Base, fountain, river)
    load_interior(pyboy, syms, 0x05, 9, 16)
    for _ in range(5):
        pyboy.tick()
    pyboy.screen.image.save("build/p1_nes_altair.png")

    # Walking collision tests in Altair
    altair_collision_cases = [
        ("Tree (blocked)", 2, 18, "up", 2, 18),
        ("Inn building wall (blocked)", 5, 13, "up", 5, 13),
        ("Stone wall (blocked)", 3, 3, "left", 3, 3),
        ("River water (blocked)", 13, 19, "right", 13, 19),
        ("Open stone road (walkable)", 2, 19, "right", 3, 19),
    ]
    for desc, start_x, start_y, btn, exp_x, exp_y in altair_collision_cases:
        load_interior(pyboy, syms, 0x05, start_x, start_y)
        walk_step(pyboy, btn)
        gx, gy = pyboy.memory[syms["wIntX"]], pyboy.memory[syms["wIntY"]]
        assert (gx, gy) == (exp_x, exp_y), f"Altair collision failed ({desc}): got ({gx},{gy}), expected ({exp_x},{exp_y})"
    print(f"  [PASS] Altair walking collision: {len(altair_collision_cases)}/{len(altair_collision_cases)} cases verified (trees, buildings, walls, water, road)")

    # ------------------------------------------------------------------
    # 3. Altair (Map $05) Walking Warp Tests (ALL 7 doors!)
    # ------------------------------------------------------------------
    assert len(alt_warps) == 7, f"Expected 7 doors in Altair, got {len(alt_warps)}"
    for tx, ty, tid, p0, dest, d_sx, d_sy in alt_warps:
        # Step into door from the tile directly south (tx, ty+1) pressing UP
        load_interior(pyboy, syms, 0x05, tx, ty + 1)
        walk_step(pyboy, "up", hold_frames=4, wait_frames=20)
        got_map = pyboy.memory[syms["wIntMapId"]]
        got_x = pyboy.memory[syms["wIntX"]]
        got_y = pyboy.memory[syms["wIntY"]]
        assert (got_map, got_x, got_y) == (dest, d_sx, d_sy), (
            f"Altair door ({tx},{ty}) failed: got map=${got_map:02X} ({got_x},{got_y}), "
            f"expected map=${dest:02X} ({d_sx},{d_sy})"
        )
    print(f"  [PASS] Altair walking door warps: ALL {len(alt_warps)}/{len(alt_warps)} doors match exact NES destination map & (X,Y)")

    # Altair clean exit back to Overworld (walk left onto west border (0,19))
    load_interior(pyboy, syms, 0x05, 1, 19)
    walk_step(pyboy, "left", hold_frames=4, wait_frames=20)
    assert pyboy.memory[syms["wGameState"]] == 1, "Altair exit did not return to STATE_OVERWORLD"
    ow_x, ow_y = pyboy.memory[syms["wPlayerX"]], pyboy.memory[syms["wPlayerY"]]
    exp_ow_x, exp_ow_y = b0[0x34C0 + 0], b0[0x34E0 + 0]
    assert (ow_x, ow_y) == (exp_ow_x, exp_ow_y), f"Altair OW exit mismatch: got ({ow_x},{ow_y}), expected ({exp_ow_x},{exp_ow_y})"
    print(f"  [PASS] Altair exit to Overworld: STATE_OVERWORLD at exact NES ({ow_x},{ow_y})")

    # ------------------------------------------------------------------
    # 4. Semitt Falls B1F (Map $2F) Screenshot + Walking Collision + Warps + Exit
    # ------------------------------------------------------------------
    _, _, sf_grid, sf_props, sf_warps = expected_nes_room_and_grid(prg, 0x2F)
    load_interior(pyboy, syms, 0x2F, 3, 3)
    for _ in range(5):
        pyboy.tick()
    pyboy.screen.image.save("build/p1_nes_semitt.png")

    semitt_collision_cases = [
        ("Cavern wall left (blocked)", 3, 3, "left", 3, 3),
        ("Cavern wall right (blocked)", 3, 3, "right", 3, 3),
        ("Stone corridor down (walkable)", 3, 3, "down", 3, 4),
    ]
    for desc, start_x, start_y, btn, exp_x, exp_y in semitt_collision_cases:
        load_interior(pyboy, syms, 0x2F, start_x, start_y)
        walk_step(pyboy, btn)
        gx, gy = pyboy.memory[syms["wIntX"]], pyboy.memory[syms["wIntY"]]
        assert (gx, gy) == (exp_x, exp_y), f"Semitt collision failed ({desc}): got ({gx},{gy}), expected ({exp_x},{exp_y})"
    print(f"  [PASS] Semitt Falls B1F walking collision: {len(semitt_collision_cases)}/{len(semitt_collision_cases)} cases verified")

    assert len(sf_warps) == 2, f"Expected 2 warps in Semitt Falls B1F, got {len(sf_warps)}"
    for tx, ty, tid, p0, dest, d_sx, d_sy in sf_warps:
        # Door at (13,5) approached from (13,6) UP; Stairs at (13,28) approached from (13,27) DOWN
        if ty < 20:
            sx, sy, btn = tx, ty + 1, "up"
        else:
            sx, sy, btn = tx, ty - 1, "down"
        load_interior(pyboy, syms, 0x2F, sx, sy)
        walk_step(pyboy, btn, hold_frames=4, wait_frames=20)
        got_map = pyboy.memory[syms["wIntMapId"]]
        got_x = pyboy.memory[syms["wIntX"]]
        got_y = pyboy.memory[syms["wIntY"]]
        assert (got_map, got_x, got_y) == (dest, d_sx, d_sy), (
            f"Semitt warp ({tx},{ty}) failed: got map=${got_map:02X} ({got_x},{got_y}), "
            f"expected map=${dest:02X} ({d_sx},{d_sy})"
        )
    print(f"  [PASS] Semitt Falls B1F walking warps: ALL {len(sf_warps)}/{len(sf_warps)} (door + stairs) match exact NES destination map & (X,Y)")

    # Semitt Falls B1F clean exit back to Overworld (walk UP onto cave exit (3,2))
    load_interior(pyboy, syms, 0x2F, 3, 3)
    walk_step(pyboy, "up", hold_frames=4, wait_frames=20)
    assert pyboy.memory[syms["wGameState"]] == 1, "Semitt Falls exit did not return to STATE_OVERWORLD"
    ow_x, ow_y = pyboy.memory[syms["wPlayerX"]], pyboy.memory[syms["wPlayerY"]]
    exp_ow_x, exp_ow_y = b0[0x34C0 + 2], b0[0x34E0 + 2]
    assert (ow_x, ow_y) == (exp_ow_x, exp_ow_y), f"Semitt OW exit mismatch: got ({ow_x},{ow_y}), expected ({exp_ow_x},{exp_ow_y})"
    print(f"  [PASS] Semitt Falls B1F exit to Overworld: STATE_OVERWORLD at exact NES ({ow_x},{ow_y})")

    pyboy.stop()
    print("P1 CHECKPOINT 2 PASS: Byte-exact WRAM2, walking collision, all Altair & Semitt Falls warps, and Overworld exits verified!")


if __name__ == "__main__":
    main()
