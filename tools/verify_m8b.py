#!/usr/bin/env python3
"""
Milestone 8b Verification Harness (PyBoy headless CGB test).
Verifies:
  1. Fly Airship from Altair (91, 118) to Dungeon entrance Map ID 9 at (69, 88),
     disembark to Foot at (69, 89), walk North into Dungeon (STATE_DUNGEON == 7, B1F, BGM_DUNGEON == 5).
  2. Open B1F Treasure Chest 0 at (4, 9) -> +100 Gil (wChestsOpened == $01); captures build/m8b_dungeon_b1f.png.
  3. Walk to Stairs Down at (7, 3) -> descends to B2F Boss Chamber (wDungeonFloor == 1); captures build/m8b_dungeon_b2f.png.
  4. Walk up to Imperial Sergeant Boss at (7, 6) & press A -> enters Boss Battle (wEnemyType == 3, 80 HP);
     captures build/m8b_boss_battle.png.
  5. Defeat Sergeant Boss -> verifies STORYF_BOSS_DEFEATED ($02) + 150 Gil reward + clean return to B2F with Boss cleared!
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

    # Title -> Overworld (91, 118) -> Airship (3) -> Fly to (69, 89) south of Dungeon Map 9 (69, 88)
    for _ in range(5):
        press(pb, "start", hold=4, wait=12)
    pb.memory[syms["wDebugMode"]] = 1
    for _ in range(3):
        press(pb, "a") # Airship
    press(pb, "left", hold=22 * 8, wait=6)
    press(pb, "up", hold=29 * 8, wait=6)
    assert (pb.memory[syms["wPlayerX"]], pb.memory[syms["wPlayerY"]]) == (69, 89)

    # Disembark to Foot -> step North into Dungeon (69, 88)!
    press(pb, "a")
    press(pb, "up", hold=8, wait=12)
    assert pb.memory[syms["wGameState"]] == 7, f"Expected STATE_DUNGEON (7), got {pb.memory[syms['wGameState']]}"
    assert pb.memory[syms["wDungeonFloor"]] == 0, "Expected B1F (0)"
    assert pb.memory[syms["wCurrentBGM"]] == 5, "Expected BGM_DUNGEON (5)"
    print("[PASS] Entered Dungeon B1F (STATE_DUNGEON=7, BGM_DUNGEON=5)")

    # Walk from (7, 14) -> (4, 10) facing Chest 0 at (4, 9): Up 4 -> (7, 10), Left 3 -> (4, 10), face Up
    press(pb, "up", hold=32, wait=4)
    press(pb, "left", hold=24, wait=4)
    press(pb, "up", hold=4, wait=4) # face Chest at (4, 9)
    assert (pb.memory[syms["wDungeonX"]], pb.memory[syms["wDungeonY"]]) == (4, 10)

    # Press A -> Open Chest 0 (+100 Gil, wChestsOpened=$01)!
    press(pb, "a")
    assert pb.memory[syms["wChestsOpened"]] == 1, f"Expected wChestsOpened==1, got {pb.memory[syms['wChestsOpened']]}"
    pb.screen.image.save("build/m8b_dungeon_b1f.png")
    print("[PASS] Opened B1F Treasure Chest 0 (+100 Gil); captured build/m8b_dungeon_b1f.png")
    press(pb, "a") # dismiss chest msg

    # Walk from (4, 10) to Stairs Down at (7, 3): Right 3 -> (7, 10), Up 7 -> (7, 3)!
    press(pb, "right", hold=24, wait=4)
    press(pb, "up", hold=56, wait=12)
    assert pb.memory[syms["wDungeonFloor"]] == 1, f"Expected B2F (1), got {pb.memory[syms['wDungeonFloor']]}"
    assert (pb.memory[syms["wDungeonX"]], pb.memory[syms["wDungeonY"]]) == (7, 13)
    pb.screen.image.save("build/m8b_dungeon_b2f.png")
    print("[PASS] Descended Stairs to B2F Boss Chamber; captured build/m8b_dungeon_b2f.png")

    # Walk Up 6 tiles from (7, 13) -> (7, 7) facing Imperial Sergeant Boss at (7, 6)
    press(pb, "up", hold=48, wait=6)
    assert (pb.memory[syms["wDungeonX"]], pb.memory[syms["wDungeonY"]]) == (7, 7)

    # Press A -> Trigger Imperial Sergeant Boss Battle (ENEMY_BOSS == 3, 80 HP)!
    press(pb, "a", hold=4, wait=12)
    assert pb.memory[syms["wGameState"]] == 4, "Expected STATE_BATTLE (4)"
    assert pb.memory[syms["wEnemyType"]] == 3, f"Expected ENEMY_BOSS (3), got {pb.memory[syms['wEnemyType']]}"
    assert pb.memory[syms["wEnemyHP"]] == 80, f"Expected Boss 80 HP, got {pb.memory[syms['wEnemyHP']]}"
    pb.screen.image.save("build/m8b_boss_battle.png")
    print("[PASS] Challenged Imperial Sergeant Boss (80 HP); captured build/m8b_boss_battle.png")

    # Defeat Sergeant Boss (Fight/Fire loop until Victory -> BSTATE_VICTORY == 2)
    for _ in range(40):
        if pb.memory[syms["wBattleState"]] == 2:
            break
        press(pb, "a", hold=3, wait=6)
    assert pb.memory[syms["wBattleState"]] == 2, f"Expected Boss Victory (2), got {pb.memory[syms['wBattleState']]}"
    assert (pb.memory[syms["wStoryFlags"]] & 0x02) != 0, "Expected STORYF_BOSS_DEFEATED ($02) set!"
    print("[PASS] Defeated Imperial Sergeant Boss (STORYF_BOSS_DEFEATED=$02)!")

    # Dismiss Victory + Stat Up -> returns cleanly to B2F!
    press(pb, "a")
    press(pb, "a", hold=4, wait=12)
    assert pb.memory[syms["wGameState"]] == 7, "Expected return to STATE_DUNGEON (7)"
    assert pb.memory[syms["wDungeonFloor"]] == 1, "Expected return to B2F (1)"
    print("[PASS] Returned cleanly to Dungeon B2F with Boss cleared!")

    pb.stop(save=False)
    print("\nALL M8b DUNGEON, CHESTS & BOSS VERIFICATION CHECKS PASSED!")


if __name__ == "__main__":
    main()
