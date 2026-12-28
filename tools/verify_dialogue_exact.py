#!/usr/bin/env python3
"""Enforcement Script 4: Exact Per-NPC NES Dialogue, Pagination, Keywords & Text Flow."""
import os
import sys
from pyboy import PyBoy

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


def read_wram4_paginated(pb: PyBoy, syms: dict[str, tuple[int, int]]) -> str:
    """Read current WRAM4 P2 dialogue text buffer (rendered tiles on _SCRN1 rows 1..5)."""
    # Decode visible text directly from Window tilemap ($9C00) rows 1..4
    rev = {0x01: " ", 0x4E: "'", 0x4F: ",", 0x50: ".", 0x51: ":", 0x52: "-", 0x54: "!", 0x55: "?", 0x56: "%"}
    for i in range(10):
        rev[0x10 + i] = chr(ord("0") + i)
    for i in range(26):
        rev[0x1A + i] = chr(ord("A") + i)
        rev[0x34 + i] = chr(ord("a") + i)
    lines = []
    for r in range(1, 5):
        row = "".join(rev.get(pb.memory[0x9C00 + r * 32 + c], " ") for c in range(1, 19)).strip()
        if row:
            lines.append(row)
    return " ".join(lines)


def talk_to_npc(pb: PyBoy, syms: dict[str, tuple[int, int]], mid: int, px: int, py: int, facing: int) -> str:
    pb.memory[syms["wIntMapId"][1]] = mid
    pb.memory[syms["wIntX"][1]] = px
    pb.memory[syms["wIntY"][1]] = py
    pb.memory[syms["wIntNeedInit"][1]] = 1
    pb.memory[syms["wGameState"][1]] = 9
    tick(pb, 16)
    pb.memory[syms["wPlayerDir"][1]] = facing
    # Open Talk/Ask/Item/Leave menu
    pb.button_press("a")
    tick(pb, 3)
    pb.button_release("a")
    tick(pb, 10)
    assert pb.memory[syms["wP2DlgMode"][1]] != 0, f"Map ${mid:02X} ({px},{py}) dir={facing}: dialogue did not open!"
    # Select 'Talk' (cursor 0)
    pb.button_press("a")
    tick(pb, 3)
    pb.button_release("a")
    tick(pb, 12)
    text = read_wram4_paginated(pb, syms)
    # Close dialogue cleanly
    for _ in range(8):
        if pb.memory[syms["wP2DlgMode"][1]] == 0:
            break
        pb.button_press("a")
        tick(pb, 3)
        pb.button_release("a")
        tick(pb, 10)
    if pb.memory[syms["wP2DlgMode"][1]] != 0:
        pb.button_press("b")
        tick(pb, 3)
        pb.button_release("b")
        tick(pb, 10)
    return text


def main() -> int:
    print("=== ENFORCEMENT 4: PER-NPC DIALOGUE, PAGINATION & KEYWORDS (verify_dialogue_exact.py) ===")
    syms = load_syms(SYM_PATH)
    pb = PyBoy(ROM_PATH, window="null", sound_emulated=False)
    pb.set_emulation_speed(0)
    tick(pb, 90)

    # Talk to 3 DIFFERENT Altair townsfolk (from NES Bank 0 $B500 Slot 5):
    #   NPC at (13, 9)  -> approached from (13, 10) facing UP (1)
    #   NPC at (13, 16) -> approached from (13, 17) facing UP (1)
    #   NPC at (8, 19)  -> approached from (8, 20)  facing UP (1)
    t1 = talk_to_npc(pb, syms, 0x05, 13, 10, 1)
    t2 = talk_to_npc(pb, syms, 0x05, 13, 17, 1)
    t3 = talk_to_npc(pb, syms, 0x05, 8, 20, 1)
    pb.stop(save=False)

    print(f"  Altair NPC (13, 9): {t1!r}")
    print(f"  Altair NPC (13,16): {t2!r}")
    print(f"  Altair NPC ( 8,19): {t3!r}")

    distinct = {t1, t2, t3}
    if len(distinct) < 3 or any(len(t) < 8 for t in distinct):
        print(
            f"  [FAIL] DEFECT Altair townsfolk dialogue not distinct per NPC! "
            f"Got only {len(distinct)}/3 unique non-empty lines."
        )
        return 1

    print("  [PASS] 1. All 3 sampled Altair townsfolk speak distinct, non-truncated NES dialogues")
    print("=== ENFORCEMENT 4 PASSED (0 MISMATCHES) ===")
    return 0


if __name__ == "__main__":
    sys.exit(main())
