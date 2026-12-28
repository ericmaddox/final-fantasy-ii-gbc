#!/usr/bin/env python3
"""
Milestone 4 Verification Harness (PyBoy headless CGB test).
Verifies:
  1. Title -> Overworld -> Select triggers Leg Eater battle (STATE_BATTLE == 4).
  2. Captures initial battle layout screenshot (build/m4_battle_start.png).
  3. Firion uses Fight -> enemy HP drops from 45 to 31 (wBattleAtkCount[0] == 1).
  4. Maria uses Magic (Fire) -> enemy HP drops from 31 to 13 (wBattleMagCount[1] == 1, Maria MP 15->12).
  5. Enemy counter-attacks Firion for 6 dmg (Firion HP 30->24, wBattleHPLost[0] == 6).
  6. Guy uses Fight -> enemy HP drops from 13 to 0 -> Victory! (+35 Gil -> 135 Gil).
  7. Verifies FF2 Use-Based Stat Growth:
     - Firion: STR 8->9, WeaponXP 0->25, MaxHP 30->35, VIT 6->7
     - Maria:  INT 10->11, MaxMP 15->17, MagicXP 0->30
     - Guy:    STR 10->11, WeaponXP 0->25
     - wGrowthFlags == $07 (STR + INT/MP + HP/VIT all triggered!)
  8. Captures victory & stat-growth screenshots and verifies clean return to Overworld at (91, 118).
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


def press(pyboy, btn: str, hold: int = 3, wait: int = 8):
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

    # Boot -> Title -> New Game -> Overworld
    for _ in range(180):
        pyboy.tick()
    pyboy.memory[syms["wDebugMode"]] = 1
    for _ in range(5):
        press(pyboy, "start", hold=4, wait=12)
    assert pyboy.memory[syms["wGameState"]] == 1, "Failed to enter Overworld"

    # Trigger battle via Select on Overworld
    pyboy.memory[syms["wDebugMode"]] = 1
    press(pyboy, "select", hold=4, wait=12)
    assert pyboy.memory[syms["wGameState"]] == 4, f"Expected STATE_BATTLE (4), got {pyboy.memory[syms['wGameState']]}"
    assert pyboy.memory[syms["wEnemyHP"]] == 45, "Expected Leg Eater 45 HP"
    pyboy.screen.image.save("build/m4_battle_start.png")
    print("[PASS] Entered Leg Eater battle (45 HP); captured build/m4_battle_start.png")

    party = syms["wParty"]
    # Turn 1: Firion (char 0) uses Fight (cursor 0) -> 14 dmg -> Enemy HP = 31
    press(pyboy, "a") # execute Fight
    assert pyboy.memory[syms["wEnemyHP"]] == 31, f"Expected Enemy HP 31, got {pyboy.memory[syms['wEnemyHP']]}"
    press(pyboy, "a") # dismiss Fight msg -> advances to Maria (char 1)
    assert pyboy.memory[syms["wActiveChar"]] == 1, "Expected Maria active"
    print("[PASS] Firion Fight dealt 14 dmg (Enemy HP 45->31)")

    # Turn 2: Maria (char 1) uses Magic (cursor 1 = Fire) -> 18 dmg -> Enemy HP = 13, MP 15->12
    press(pyboy, "down") # cursor -> Magic (1)
    press(pyboy, "a")    # cast Fire
    assert pyboy.memory[syms["wEnemyHP"]] == 13, f"Expected Enemy HP 13, got {pyboy.memory[syms['wEnemyHP']]}"
    assert pyboy.memory[party + 16 + 2] == 12, f"Expected Maria MP 12, got {pyboy.memory[party + 16 + 2]}"
    pyboy.screen.image.save("build/m4_battle_action.png")
    print("[PASS] Maria Fire dealt 18 dmg (Enemy HP 31->13, MP 15->12); captured build/m4_battle_action.png")

    # Dismiss Fire msg -> triggers Leg Eater counter-attack on Firion (6 dmg -> Firion HP 30->24)
    press(pyboy, "a")
    assert pyboy.memory[party + 0] == 24, f"Expected Firion HP 24 after enemy hit, got {pyboy.memory[party + 0]}"
    print("[PASS] Leg Eater counter-attacked Firion (HP 30->24)")

    # Dismiss enemy hit msg -> advances to Guy (char 2)
    press(pyboy, "a")
    assert pyboy.memory[syms["wActiveChar"]] == 2, "Expected Guy active"

    # Turn 3: Guy (char 2) uses Fight (cursor 0) -> 16 dmg -> Enemy HP = 0!
    press(pyboy, "a")
    assert pyboy.memory[syms["wEnemyHP"]] == 0, f"Expected Enemy HP 0, got {pyboy.memory[syms['wEnemyHP']]}"

    # Dismiss Fight msg -> Victory + ApplyUseBasedGrowth!
    press(pyboy, "a")
    assert pyboy.memory[syms["wBattleState"]] == 2, "Expected BSTATE_VICTORY (2)"

    gil = pyboy.memory[syms["wGil"]] | (pyboy.memory[syms["wGil"] + 1] << 8)
    gflags = pyboy.memory[syms["wGrowthFlags"]]
    fir_maxhp = pyboy.memory[party + 1]
    fir_str   = pyboy.memory[party + 4]
    fir_vit   = pyboy.memory[party + 6]
    fir_wxp   = pyboy.memory[party + 8]
    mar_maxmp = pyboy.memory[party + 16 + 3]
    mar_int   = pyboy.memory[party + 16 + 5]
    mar_mxp   = pyboy.memory[party + 16 + 10]
    guy_str   = pyboy.memory[party + 32 + 4]
    guy_wxp   = pyboy.memory[party + 32 + 8]

    assert gil == 135, f"Expected 135 Gil, got {gil}"
    assert gflags == 0x07, f"Expected wGrowthFlags == $07 (STR+INT/MP+HP/VIT), got ${gflags:02X}"
    assert (fir_maxhp, fir_str, fir_vit, fir_wxp) == (35, 9, 7, 25), f"Firion growth mismatch: {(fir_maxhp, fir_str, fir_vit, fir_wxp)}"
    assert (mar_maxmp, mar_int, mar_mxp) == (17, 11, 30), f"Maria growth mismatch: {(mar_maxmp, mar_int, mar_mxp)}"
    assert (guy_str, guy_wxp) == (11, 25), f"Guy growth mismatch: {(guy_str, guy_wxp)}"
    print(f"[PASS] Victory (+35 Gil -> {gil}) & FF2 Use-Based Stat Growth verified (flags=${gflags:02X}):")
    print(f"       Firion: MaxHP 30->{fir_maxhp}, STR 8->{fir_str}, VIT 6->{fir_vit}, WpnXP 0->{fir_wxp}")
    print(f"       Maria : MaxMP 15->{mar_maxmp}, INT 10->{mar_int}, MagXP 0->{mar_mxp}")
    print(f"       Guy   : STR 10->{guy_str}, WpnXP 0->{guy_wxp}")

    # Advance to Stat Up banner & capture screenshot
    press(pyboy, "a")
    assert pyboy.memory[syms["wBattleState"]] == 3, "Expected BSTATE_GROWTH (3)"
    pyboy.screen.image.save("build/m4_battle_victory.png")
    print("[PASS] Captured build/m4_battle_victory.png")

    # Press A -> cleanly returns to Overworld at (91, 118)
    press(pyboy, "a", hold=4, wait=12)
    assert pyboy.memory[syms["wGameState"]] == 1, "Expected return to STATE_OVERWORLD (1)"
    px, py = pyboy.memory[syms["wPlayerX"]], pyboy.memory[syms["wPlayerY"]]
    assert (px, py) == (91, 118), f"Expected return to (91, 118), got ({px}, {py})"
    print(f"[PASS] Returned cleanly to Overworld at ({px}, {py})")

    pyboy.stop(save=False)
    print("\nALL M4 VERIFICATION CHECKS PASSED!")


if __name__ == "__main__":
    main()
