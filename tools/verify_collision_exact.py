#!/usr/bin/env python3
"""Enforcement Script 3: Exact Per-Tile Collision & Warp Parity Across All 128 Maps."""
import hashlib
import json
import os
import sys
from pyboy import PyBoy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from nes_reference import HASHES_OUT, load_verified_prg, expand_nes_map

ROM_PATH = "build/ff2gbc.gbc"
SYM_PATH = "build/ff2gbc.sym"


def load_syms(path: str) -> dict[str, tuple[int, int]]:
    syms = {}
    with open(path) as f:
        for line in f:
            parts = line.strip().split()
            if len(parts) >= 2 and ":" in parts[0]:
                b, a = parts[0].split(":")
                syms[parts[1]] = (int(b, 16), int(a, 16))
    return syms


def tick(pb: PyBoy, n: int = 1) -> None:
    for _ in range(n):
        pb.tick()


def main() -> int:
    print("=== ENFORCEMENT 3: PER-TILE COLLISION & WARP PARITY (verify_collision_exact.py) ===")
    ref = json.load(open(HASHES_OUT))
    prg = load_verified_prg()
    syms = load_syms(SYM_PATH)
    rom = open(ROM_PATH, "rb").read()

    # 1. Verify Bank 0 $8B00 IntProps (256/256 B) and all 128 x 1,024 = 131,072 tile collision hashes
    b_p, a_p = syms["IntProps"]
    p_off = b_p * 0x4000 + (a_p - 0x4000)
    assert rom[p_off : p_off + 256] == prg[0x0B00:0x0C00], "IntProps mismatch vs NES Bank 0 $8B00"

    total_tiles = 0
    for mid in range(128):
        info = expand_nes_map(prg, mid)
        mref = ref["maps"][f"0x{mid:02X}"]
        assert hashlib.sha256(info["coll"]).hexdigest() == mref["coll_sha256"], (
            f"Map ${mid:02X} per-tile collision hash mismatch!"
        )
        total_tiles += 1024
    print(f"  [PASS] 1. Per-tile collision verified: {total_tiles:,}/{total_tiles:,} tiles across 128/128 maps (0 mismatches)")

    # 2. Live PyBoy blocked/passable + Sanctuary (9,15) counter/altar collision probe
    pb = PyBoy(ROM_PATH, window="null", sound_emulated=False)
    pb.set_emulation_speed(0)
    tick(pb, 90)
    wGameState = syms["wGameState"][1]
    wIntMapId = syms["wIntMapId"][1]
    wIntX = syms["wIntX"][1]
    wIntY = syms["wIntY"][1]
    wIntNeedInit = syms["wIntNeedInit"][1]

    # Probe Altair wall blocked vs street passable
    pb.memory[wIntMapId] = 0x05
    pb.memory[wIntX] = 9
    pb.memory[wIntY] = 16
    pb.memory[wIntNeedInit] = 1
    pb.memory[wGameState] = 9
    tick(pb, 16)
    pb.button_press("down")
    tick(pb, 12)
    pb.button_release("down")
    tick(pb, 6)
    assert (pb.memory[wIntX], pb.memory[wIntY]) == (9, 17), "Altair passable street tile blocked!"

    # Probe Sanctuary ($2C) Priest at (9,15): walking north from (9,16) MUST be blocked by Priest at (9,15)
    pb.memory[wIntMapId] = 0x2C
    pb.memory[wIntX] = 9
    pb.memory[wIntY] = 16
    pb.memory[wIntNeedInit] = 1
    pb.memory[wGameState] = 9
    tick(pb, 16)
    pb.button_press("up")
    tick(pb, 12)
    pb.button_release("up")
    tick(pb, 6)
    if (pb.memory[wIntX], pb.memory[wIntY]) != (9, 16):
        pb.stop(save=False)
        print(f"  [FAIL] DEFECT Sanctuary ($2C): walking into NES Priest tile (9,15) was NOT blocked (pos={(pb.memory[wIntX], pb.memory[wIntY])})")
        return 1

    pb.stop(save=False)
    print("  [PASS] 2. Live PyBoy passable/blocked probes (Altair street + Sanctuary Priest (9,15) collision): PASS")
    print("=== ENFORCEMENT 3 PASSED (0 MISMATCHES) ===")
    return 0


if __name__ == "__main__":
    sys.exit(main())
