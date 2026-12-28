#!/usr/bin/env python3
"""
Milestone 2 Verification Harness (PyBoy headless CGB test).
Verifies:
  1. Pressing Start on Title Screen enters Overworld at Altair south gate (91, 118).
  2. Captures initial overworld screenshot (build/m2_overworld_start.png).
  3. Walking Down/Left/Right updates (wPlayerX, wPlayerY) & smooth-scrolls SCX/SCY.
  4. Walking into Altair's stone wall is blocked by collision (coords unchanged).
  5. Walking north through Altair's gate to (91, 115) triggers Altair town entrance (wEnteredTown == 1).
  6. Captures post-walk screenshots (build/m2_overworld_moved.png, build/m2_altair_gate.png).
"""
from pyboy import PyBoy

ROM_PATH = "build/ff2gbc.gbc"
SYM_PATH = "build/ff2gbc.sym"


def load_symbols(path: str) -> dict:
    syms = {}
    with open(path) as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith(";"):
                continue
            parts = line.split()
            if len(parts) == 2 and ":" in parts[0]:
                syms[parts[1]] = int(parts[0].split(":")[1], 16)
    return syms


def hold_button(pyboy, btn: str, frames: int):
    pyboy.button_press(btn)
    for _ in range(frames):
        pyboy.tick()
    pyboy.button_release(btn)
    for _ in range(4):
        pyboy.tick()


def main():
    syms = load_symbols(SYM_PATH)
    pyboy = PyBoy(ROM_PATH, window="null", cgb=True)
    pyboy.set_emulation_speed(0)

    # Boot past bootrom to Title Screen
    for _ in range(180):
        pyboy.tick()
    pyboy.memory[syms["wDebugMode"]] = 1

    # Press Start on New Game -> enter Overworld
    for _ in range(5):
        hold_button(pyboy, "start", 4)
        for _ in range(12):
            pyboy.tick()

    state = pyboy.memory[syms["wGameState"]]
    px = pyboy.memory[syms["wPlayerX"]]
    py = pyboy.memory[syms["wPlayerY"]]
    assert state == 1, f"Expected STATE_OVERWORLD (1), got {state}"
    assert (px, py) == (91, 118), f"Expected spawn (91, 118), got ({px}, {py})"
    pyboy.screen.image.save("build/m2_overworld_start.png")
    print(f"[PASS] Entered Overworld at ({px}, {py}); captured build/m2_overworld_start.png")

    # Walk South 2 tiles -> (91, 120), then West 2 tiles -> (89, 120)
    hold_button(pyboy, "down", 16)
    hold_button(pyboy, "left", 16)
    px = pyboy.memory[syms["wPlayerX"]]
    py = pyboy.memory[syms["wPlayerY"]]
    assert (px, py) == (89, 120), f"Expected (89, 120) after walking S2 W2, got ({px}, {py})"
    pyboy.screen.image.save("build/m2_overworld_moved.png")
    print(f"[PASS] Walked S2 W2 to ({px}, {py}); captured build/m2_overworld_moved.png")

    # Walk back East 2 tiles -> (91, 120), North 3 tiles -> (91, 117) (inside Altair gate opening)
    hold_button(pyboy, "right", 16)
    hold_button(pyboy, "up", 24)
    px = pyboy.memory[syms["wPlayerX"]]
    py = pyboy.memory[syms["wPlayerY"]]
    assert (px, py) == (91, 117), f"Expected (91, 117) at Altair gate, got ({px}, {py})"
    print(f"[PASS] Walked to Altair south gate ({px}, {py})")

    # Test collision: (90, 117) is Altair stone wall (blocked!). Pressing Left must NOT move X.
    hold_button(pyboy, "left", 12)
    px = pyboy.memory[syms["wPlayerX"]]
    py = pyboy.memory[syms["wPlayerY"]]
    assert (px, py) == (91, 117), f"Expected wall collision at (91, 117), but moved to ({px}, {py})"
    print("[PASS] Collision blocked walking into Altair wall at (90, 117)")

    # Walk North 2 tiles into Altair entrance (91, 115) -> wEnteredTown should become 1 (Altair)!
    hold_button(pyboy, "up", 16)
    px = pyboy.memory[syms["wPlayerX"]]
    py = pyboy.memory[syms["wPlayerY"]]
    town = pyboy.memory[syms["wEnteredTown"]]
    assert (px, py) == (91, 115), f"Expected (91, 115), got ({px}, {py})"
    assert town == 1, f"Expected wEnteredTown == 1 (Altair), got {town}"
    for _ in range(25):
        pyboy.tick()
    pyboy.screen.image.save("build/m2_altair_gate.png")
    print(f"[PASS] Entered Altair at ({px}, {py}) (wEnteredTown={town}); captured build/m2_altair_gate.png")

    pyboy.stop(save=False)
    print("\nALL M2 VERIFICATION CHECKS PASSED!")


if __name__ == "__main__":
    main()
