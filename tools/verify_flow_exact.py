#!/usr/bin/env python3
"""Enforcement Script 5: Per-Map NES Music Triggers & Save/Load Inside Every Building Type."""
import json
import os
import sys
from pyboy import PyBoy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from nes_reference import HASHES_OUT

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
    print("=== ENFORCEMENT 5: PER-MAP NES MUSIC & BUILDING-TYPE SAVE/LOAD (verify_flow_exact.py) ===")
    ref = json.load(open(HASHES_OUT))
    syms = load_syms(SYM_PATH)
    pb = PyBoy(ROM_PATH, window="null", sound_emulated=False)
    pb.set_emulation_speed(0)
    tick(pb, 90)

    wGameState = syms["wGameState"][1]
    wIntMapId = syms["wIntMapId"][1]
    wIntX = syms["wIntX"][1]
    wIntY = syms["wIntY"][1]
    wIntNeedInit = syms["wIntNeedInit"][1]
    wCurrentBGM = syms["wCurrentBGM"][1]
    wP3CmdReq = syms["wP3CmdReq"][1]
    wP3CmdArg0 = syms["wP3CmdArg0"][1]

    errors = []

    # 1. Per-map NES music verification:
    #    Towns ($05 Altair, $06 Gatrea -> NES music $51) -> BGM_TOWN (2)
    #    Rebel HQ ($5E)                                  -> BGM_CASTLE (10, Track 7)
    #    Caves ($2F Semitt Falls)                        -> BGM_CAVE (11, Track 14)
    music_checks = [
        ("Altair Town ($05)", 0x05, 11, 17, 2),      # BGM_TOWN
        ("Gatrea Town ($06)", 0x06, 15, 15, 2),      # BGM_TOWN
        ("Rebel HQ ($5E)",    0x5E, 13, 27, 10),     # BGM_CASTLE (Rebel HQ interior)
        ("Semitt Falls ($2F)",0x2F, 13,  5, 11),     # BGM_CAVE
    ]
    for label, mid, sx, sy, exp_bgm in music_checks:
        pb.memory[wIntMapId] = mid
        pb.memory[wIntX] = sx
        pb.memory[wIntY] = sy
        pb.memory[wIntNeedInit] = 1
        pb.memory[wGameState] = 9
        tick(pb, 16)
        got_bgm = pb.memory[wCurrentBGM]
        if got_bgm != exp_bgm:
            errors.append(f"DEFECT Music {label}: expected BGM={exp_bgm}, got wCurrentBGM={got_bgm}")

    # 2. Save/Load inside every building type (Town, Rebel HQ, Shop, Inn, Sanctuary, Pub, Dungeon)
    bldg_types = [
        ("Town ($05)",      0x05, 11, 17),
        ("Rebel HQ ($5E)",  0x5E, 13, 27),
        ("Shop ($0F)",      0x0F,  5,  7),
        ("Inn ($2B)",       0x2B, 16, 23),
        ("Sanctuary ($2C)", 0x2C,  9, 17),
        ("Pub ($18)",       0x18,  6, 21),
        ("Dungeon ($2F)",   0x2F, 13,  5),
    ]
    for label, mid, sx, sy in bldg_types:
        pb.memory[wIntMapId] = mid
        pb.memory[wIntX] = sx
        pb.memory[wIntY] = sy
        pb.memory[wIntNeedInit] = 1
        pb.memory[wGameState] = 9
        tick(pb, 16)
        # Save to SRAM v2 slot 1 (P3SaveSlot = 11)
        pb.memory[wP3CmdArg0] = 1
        pb.memory[wP3CmdReq] = 11
        tick(pb, 12)
        # Mutate location
        pb.memory[wIntMapId] = 0x08
        pb.memory[wIntX] = 1
        pb.memory[wIntY] = 1
        # Reload from SRAM v2 slot 1 (P3LoadSlot = 12)
        pb.memory[wP3CmdArg0] = 1
        pb.memory[wP3CmdReq] = 12
        tick(pb, 12)
        got = (pb.memory[wIntMapId], pb.memory[wIntX], pb.memory[wIntY])
        if got != (mid, sx, sy):
            errors.append(f"DEFECT Save/Load in {label}: expected {(mid, sx, sy)}, restored {got}")

    pb.stop(save=False)

    if errors:
        print("FAILURES DETECTED:")
        for e in errors:
            print(f"  [FAIL] {e}")
        return 1

    print(f"  [PASS] 1. Per-map NES music triggers: {len(music_checks)}/{len(music_checks)} exact")
    print(f"  [PASS] 2. SRAM v2 Save/Load inside all {len(bldg_types)}/{len(bldg_types)} building types exact")
    print("=== ENFORCEMENT 5 PASSED (0 MISMATCHES) ===")
    return 0


if __name__ == "__main__":
    sys.exit(main())
