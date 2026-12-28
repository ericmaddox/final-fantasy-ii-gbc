#!/usr/bin/env python3
"""
Milestone 8c Verification Harness (PyBoy headless CGB test).
Verifies:
  1. Fly Airship from Altair (91, 118) to Pandaemonium (Map ID $15 at 107, 43),
     disembark to Foot at (107, 44), step North into Pandaemonium B1F.
  2. Walk to Stairs Down (7, 3) -> descend to B2F Emperor's Throne.
  3. Walk up to Throne (7, 7 facing 7, 6) & press A -> challenge The Emperor
     (ENEMY_EMPEROR == 4, 120 HP); capture build/m8c_emperor_battle.png.
  4. Defeat The Emperor -> verifies STORYF_EMPEROR_DEFEATED ($08) + transitions
     cleanly to STATE_ENDING (8) with Prelude reprise; capture build/m8c_ending.png.
  5. Press Start on Ending Screen -> cleanly returns to STATE_TITLE (0)!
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


def press(pyboy, btn: str, hold: int = 3, wait: int = 6):
    pyboy.button_press(btn)
    for _ in range(hold):
        pyboy.tick()
    pyboy.button_release(btn)
    for _ in range(wait):
        pyboy.tick()


def main():
    syms = load_symbols(SYM_PATH)
    pb = PyBoy(ROM_PATH, window="null", cgb=True)
    pb.set_emulation_speed(0)

    for _ in range(180):
        pb.tick()
    pb.memory[syms["wDebugMode"]] = 1

    # Title -> Overworld (91, 118) -> Airship -> Fly to (107, 44) south of Pandaemonium (107, 43)
    for _ in range(5):
        press(pb, "start", hold=4, wait=12)
    pb.memory[syms["wDebugMode"]] = 1
    for _ in range(3):
        press(pb, "a") # Airship
    press(pb, "right", hold=16 * 8, wait=6) # 91 + 16 = 107
    press(pb, "up", hold=74 * 8, wait=6)    # 118 - 74 = 44
    assert (pb.memory[syms["wPlayerX"]], pb.memory[syms["wPlayerY"]]) == (107, 44)

    # Disembark -> enter Pandaemonium (Map ID $15 = 21)
    press(pb, "a")
    press(pb, "up", hold=8, wait=12)
    assert pb.memory[syms["wGameState"]] == 7, "Expected STATE_DUNGEON (7)"
    assert pb.memory[syms["wCurrentTownId"]] == 0x15, f"Expected Pandaemonium ($15), got ${pb.memory[syms['wCurrentTownId']]:02X}"
    print("[PASS] Entered Pandaemonium (Map ID $15)")

    # Walk straight up 11 tiles from (7, 14) -> (7, 3) Stairs Down to B2F!
    press(pb, "up", hold=11 * 8, wait=12)
    assert pb.memory[syms["wDungeonFloor"]] == 1, "Expected B2F (1)"

    # Walk up 6 tiles from (7, 13) -> (7, 7) facing The Emperor at (7, 6) & press A!
    press(pb, "up", hold=6 * 8, wait=6)
    press(pb, "a", hold=4, wait=12)
    assert pb.memory[syms["wGameState"]] == 4, "Expected STATE_BATTLE (4)"
    assert pb.memory[syms["wEnemyType"]] == 4, f"Expected ENEMY_EMPEROR (4), got {pb.memory[syms['wEnemyType']]}"
    assert pb.memory[syms["wEnemyHP"]] == 120, f"Expected Emperor 120 HP, got {pb.memory[syms['wEnemyHP']]}"
    pb.screen.image.save("build/m8c_emperor_battle.png")
    print("[PASS] Challenged The Emperor Final Boss (120 HP); captured build/m8c_emperor_battle.png")

    # Defeat The Emperor!
    for _ in range(60):
        if pb.memory[syms["wBattleState"]] == 2:
            break
        press(pb, "a", hold=3, wait=6)
    assert pb.memory[syms["wBattleState"]] == 2, "Expected Emperor Victory (2)"
    assert (pb.memory[syms["wStoryFlags"]] & 0x08) != 0, "Expected STORYF_EMPEROR_DEFEATED ($08)!"
    print("[PASS] Defeated The Emperor (STORYF_EMPEROR_DEFEATED=$08)!")

    # Dismiss Victory + Stat Up -> transitions automatically to STATE_ENDING (8)!
    press(pb, "a")
    press(pb, "a", hold=4, wait=16)
    assert pb.memory[syms["wGameState"]] == 8, f"Expected STATE_ENDING (8), got {pb.memory[syms['wGameState']]}"
    assert pb.memory[syms["wCurrentBGM"]] == 13, "Expected Ending Finale theme (BGM_ENDING=13 -> NES Track 27)"
    pb.screen.image.save("build/m8c_ending.png")
    print("[PASS] Reached Ending & Credits Screen (STATE_ENDING=8); captured build/m8c_ending.png")

    # Press Start -> cleanly returns to Title Screen (STATE_TITLE == 0)!
    press(pb, "start", hold=4, wait=12)
    assert pb.memory[syms["wGameState"]] == 0, f"Expected return to STATE_TITLE (0), got {pb.memory[syms['wGameState']]}"
    print("[PASS] Returned cleanly from Ending to Title Screen (STATE_TITLE=0)")

    pb.stop(save=False)
    print("\nALL M8c EMPEROR FINAL BOSS & ENDING VERIFICATION CHECKS PASSED!")


if __name__ == "__main__":
    main()
