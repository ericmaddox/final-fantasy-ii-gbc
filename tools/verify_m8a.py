#!/usr/bin/env python3
"""
Milestone 8a Verification Harness (PyBoy headless CGB test).
Verifies:
  1. Overworld Vehicle Cycling (A button: Foot -> Canoe -> Ship -> Airship).
  2. Airship flies freely across mountains, rivers, and oceans from Altair (91, 118)
     all the way to Gatrea (78, 86)! Captures build/m8a_airship.png.
  3. Disembark Airship -> Foot at (78, 87), step north into Gatrea (78, 86) -> enters
     STATE_TOWN with wCurrentTownId == 2 (Gatrea).
  4. Talk to Gatrea NPC -> displays Bank 6 Mythril dialogue & learns 'Mythril'
     (wLearnedKeywords bit 1 == 1). Captures build/m8a_gatrea_mythril.png.
  5. Exit Gatrea -> returns cleanly to Overworld outside Gatrea (78, 87).
  6. Walk 20 steps on foot -> triggers random encounter with Hornet (wEnemyType == 1, 38 HP)!
     Captures build/m8a_hornet_battle.png.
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

    # Title -> Overworld at (91, 118)
    for _ in range(5):
        press(pb, "start", hold=4, wait=12)
    assert pb.memory[syms["wGameState"]] == 1
    assert pb.memory[syms["wVehicleMode"]] == 0
    pb.memory[syms["wDebugMode"]] = 1

    # Cycle Vehicle 3 times via A: Foot(0) -> Canoe(1) -> Ship(2) -> Airship(3)
    for expected in (1, 2, 3):
        press(pb, "a")
        assert pb.memory[syms["wVehicleMode"]] == expected, f"Expected vehicle {expected}"
    print("[PASS] Cycled vehicles Foot -> Canoe -> Ship -> Airship (3)")

    # Fly Airship from (91, 118) -> (78, 87): Left 13 tiles (104 frames), Up 31 tiles (248 frames)!
    # Crosses rivers, mountains, and Altair walls effortlessly!
    press(pb, "left", hold=13 * 8, wait=6)
    pb.screen.image.save("build/m8a_airship.png")
    press(pb, "up", hold=31 * 8, wait=6)
    px, py = pb.memory[syms["wPlayerX"]], pb.memory[syms["wPlayerY"]]
    assert (px, py) == (78, 87), f"Expected Airship at (78, 87) south of Gatrea, got ({px}, {py})"
    print(f"[PASS] Flew Airship over terrain to ({px}, {py}) south of Gatrea; captured build/m8a_airship.png")

    # Disembark Airship -> Foot (press A once: 3 -> 0), walk North 1 tile into Gatrea (78, 86)!
    press(pb, "a")
    assert pb.memory[syms["wVehicleMode"]] == 0
    press(pb, "up", hold=8, wait=12)
    assert pb.memory[syms["wGameState"]] == 3, "Expected STATE_TOWN (3) for Gatrea"
    assert pb.memory[syms["wCurrentTownId"]] == 2, f"Expected wCurrentTownId==2 (Gatrea), got {pb.memory[syms['wCurrentTownId']]}"
    print("[PASS] Entered Gatrea (Map ID 2)")

    # Walk north 3 tiles to NPC 0 at (7, 10) and Talk -> learns 'Mythril' (bit 1)!
    press(pb, "up", hold=24, wait=6)
    press(pb, "a") # Action Menu
    press(pb, "a") # Talk -> DlgGatreaInfo + learns Mythril!
    kw = pb.memory[syms["wLearnedKeywords"]]
    assert (kw & 0x02) != 0, f"Expected KWF_MYTHRIL ($02) set, got ${kw:02X}"
    pb.screen.image.save("build/m8a_gatrea_mythril.png")
    print(f"[PASS] Gatrea NPC taught 'Mythril' (wLearnedKeywords=${kw:02X}); captured build/m8a_gatrea_mythril.png")
    while pb.memory[syms["wDlgMode"]] != 0:
        press(pb, "a") # advance all dialogue pages & close

    # Exit Gatrea south gate (Down 4 tiles from y=11 -> y=15) -> returns to Overworld at (78, 87)!
    press(pb, "down", hold=32, wait=12)
    assert pb.memory[syms["wGameState"]] == 1, "Expected return to Overworld"
    px, py = pb.memory[syms["wPlayerX"]], pb.memory[syms["wPlayerY"]]
    assert (px, py) == (78, 87), f"Expected return outside Gatrea (78, 87), got ({px}, {py})"
    print(f"[PASS] Exited Gatrea cleanly back to Overworld at ({px}, {py})")

    # Walk back and forth 20 steps on grass south of Gatrea to trigger random encounter (Hornet = Type 1, 38 HP)!
    for _ in range(10):
        press(pb, "down", hold=8, wait=2)
        if pb.memory[syms["wGameState"]] == 4:
            break
        press(pb, "up", hold=8, wait=2)
        if pb.memory[syms["wGameState"]] == 4:
            break

    # Wait a couple frames for BattleInit
    for _ in range(10):
        pb.tick()
    assert pb.memory[syms["wGameState"]] == 4, f"Expected random encounter STATE_BATTLE (4), got {pb.memory[syms['wGameState']]}"
    etype = pb.memory[syms["wEnemyType"]]
    ehp = pb.memory[syms["wEnemyHP"]]
    assert etype == 1 and ehp == 38, f"Expected Hornet (type=1, HP=38), got type={etype}, HP={ehp}"
    pb.screen.image.save("build/m8a_hornet_battle.png")
    print(f"[PASS] 20-step random encounter triggered Hornet battle (type={etype}, HP={ehp}); captured build/m8a_hornet_battle.png")

    pb.stop(save=False)
    print("\nALL M8a VERIFICATION CHECKS PASSED!")


if __name__ == "__main__":
    main()
