#!/usr/bin/env python3
"""
Milestone 3 Verification Harness (PyBoy headless CGB test).
Verifies:
  1. Title -> Overworld -> Walk north into Altair -> enters STATE_TOWN (3).
  2. Captures Altair town screenshot with Firion & NPCs (build/m3_altair_town.png).
  3. Walks north to Princess Hilda (7, 11 facing Hilda at 7, 10), presses A -> Talk -> learns 'Wild Rose'
     (wLearnedKeywords bit 0 == 1); captures build/m3_learn_keyword.png.
  4. Walks east to Rebel Guard (10, 11 facing Guard at 10, 10), presses A -> selects Ask -> selects 'Wild Rose'
     -> confirms keyword-branched dialogue & story flag (wStoryFlags bit 0 == 1); captures build/m3_ask_keyword.png.
  5. Walks south out Altair's exit gate -> cleanly returns to STATE_OVERWORLD (1) at (91, 118).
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


def press(pyboy, btn: str, hold: int = 4, wait: int = 6):
    pyboy.button_press(btn)
    for _ in range(hold):
        pyboy.tick()
    pyboy.button_release(btn)
    for _ in range(wait):
        pyboy.tick()


def main():
    syms = load_symbols(SYM_PATH)
    pyboy = PyBoy(ROM_PATH, window="null", cgb=True)
    pyboy.set_emulation_speed(0)

    # 1. Boot -> Title -> New Game -> Overworld
    for _ in range(180):
        pyboy.tick()
    pyboy.memory[syms["wDebugMode"]] = 1
    for _ in range(5):
        press(pyboy, "start", hold=4, wait=12)
    assert pyboy.memory[syms["wGameState"]] == 1, "Failed to enter Overworld"
    pyboy.memory[syms["wDebugMode"]] = 1

    # Walk North 3 tiles from (91, 118) -> (91, 115) to enter Altair!
    press(pyboy, "up", hold=24, wait=12)
    state = pyboy.memory[syms["wGameState"]]
    tx = pyboy.memory[syms["wTownX"]]
    ty = pyboy.memory[syms["wTownY"]]
    assert state == 3, f"Expected STATE_TOWN (3), got {state}"
    assert (tx, ty) == (7, 14), f"Expected town spawn (7, 14), got ({tx}, {ty})"
    pyboy.screen.image.save("build/m3_altair_town.png")
    print(f"[PASS] Entered Altair interior at ({tx}, {ty}); captured build/m3_altair_town.png")

    # 2. Walk North 3 tiles to (7, 11), directly facing Princess Hilda at (7, 10)
    press(pyboy, "up", hold=24, wait=6)
    tx, ty = pyboy.memory[syms["wTownX"]], pyboy.memory[syms["wTownY"]]
    assert (tx, ty) == (7, 11), f"Expected (7, 11) in front of Hilda, got ({tx}, {ty})"

    # Press A -> opens Action Menu (Talk / Ask / Leave)
    press(pyboy, "a", hold=3, wait=8)
    assert pyboy.memory[syms["wDlgMode"]] == 1, "Expected DLG_ACTION_MENU (1)"

    # Press A on Talk -> Hilda says password is 'Wild Rose' (DLG_LEARN_PEND = 4)
    press(pyboy, "a", hold=3, wait=8)
    assert pyboy.memory[syms["wDlgMode"]] == 4, f"Expected DLG_LEARN_PEND (4), got {pyboy.memory[syms['wDlgMode']]}"
    pyboy.screen.image.save("build/m3_learn_keyword.png")

    # Press A -> learns Wild Rose (wLearnedKeywords bit 0 == 1)!
    press(pyboy, "a", hold=3, wait=8)
    kw = pyboy.memory[syms["wLearnedKeywords"]]
    assert (kw & 1) == 1, f"Expected Wild Rose bit 0 set in wLearnedKeywords, got ${kw:02X}"
    print(f"[PASS] Talked to Hilda & learned 'Wild Rose' (wLearnedKeywords=${kw:02X}); captured build/m3_learn_keyword.png")

    # Close confirmation box
    press(pyboy, "a", hold=3, wait=8)
    assert pyboy.memory[syms["wDlgMode"]] == 0, "Expected dialogue closed"

    # 3. Walk East 3 tiles to (10, 11) and face Up toward Rebel Guard at (10, 10)
    press(pyboy, "right", hold=24, wait=6)
    press(pyboy, "up", hold=4, wait=6) # face up (blocked by Guard at 10,10)
    tx, ty = pyboy.memory[syms["wTownX"]], pyboy.memory[syms["wTownY"]]
    assert (tx, ty) == (10, 11), f"Expected (10, 11) in front of Guard, got ({tx}, {ty})"

    # Press A -> Action Menu -> Down to Ask -> A -> Ask Keyword menu -> A on Wild Rose!
    press(pyboy, "a", hold=3, wait=8)      # open Action Menu
    press(pyboy, "down", hold=3, wait=6)   # cursor -> Ask (1)
    press(pyboy, "a", hold=3, wait=8)      # open Ask Menu (DLG_ASK_MENU = 3)
    assert pyboy.memory[syms["wDlgMode"]] == 3, f"Expected DLG_ASK_MENU (3), got {pyboy.memory[syms['wDlgMode']]}"
    press(pyboy, "a", hold=3, wait=8)      # select Wild Rose!

    flags = pyboy.memory[syms["wStoryFlags"]]
    assert (flags & 1) == 1, f"Expected STORYF_ALTAIR_PW bit 0 set, got ${flags:02X}"
    pyboy.screen.image.save("build/m3_ask_keyword.png")
    print(f"[PASS] Asked Rebel Guard 'Wild Rose' -> story flag set (wStoryFlags=${flags:02X}); captured build/m3_ask_keyword.png")

    # Close dialogue
    press(pyboy, "a", hold=3, wait=8)

    # 4. Walk back to south exit gate: Down 2 -> (10, 13), Left 3 -> (7, 13), Down 2 -> (7, 15) exits to Overworld!
    press(pyboy, "down", hold=16, wait=6)
    press(pyboy, "left", hold=24, wait=6)
    press(pyboy, "down", hold=16, wait=12)

    state = pyboy.memory[syms["wGameState"]]
    px, py = pyboy.memory[syms["wPlayerX"]], pyboy.memory[syms["wPlayerY"]]
    assert state == 1, f"Expected return to STATE_OVERWORLD (1), got {state}"
    assert (px, py) == (91, 118), f"Expected Overworld return at (91, 118), got ({px}, {py})"
    print(f"[PASS] Exited Altair south gate cleanly back to Overworld at ({px}, {py})")

    pyboy.stop(save=False)
    print("\nALL M3 VERIFICATION CHECKS PASSED!")


if __name__ == "__main__":
    main()
