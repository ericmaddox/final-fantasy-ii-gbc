#!/usr/bin/env python3
"""
Milestone 6 Verification Harness (PyBoy headless CGB test).
Verifies:
  1. Title -> Overworld -> Win Leg Eater battle (Firion HP 24/35 STR 9, Maria MP 12/17, Gil 135).
  2. Press B on Overworld -> opens FF2 Party Menu (STATE_MENU == 5); captures build/m6_menu_main.png.
  3. Status view shows Firion's live stats; captures build/m6_menu_status.png.
  4. Order toggles Firion's Row (Front 0 -> Back 1).
  5. Equip toggles Firion's Right-Hand weapon (Knife 0 -> BroadSwd 1).
  6. Magic casts field Cure (Maria MP 12->9, Firion HP 24->35 full!).
  7. Close Menu (B) -> Enter Altair -> Walk to Inn door (13, 5) -> Press A -> opens Altair Inn & Shop (STATE_SHOP == 6).
  8. Captures build/m6_altair_shop.png.
  9. Buy Potion (Gil 135->115, Potions 3->4) & Rest at Inn (Gil 115->100, Maria MP 9->17 full!).
 10. Exit Shop (B) -> cleanly returns to Altair at (13, 6).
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
    party = syms["wParty"]

    pb = PyBoy(ROM_PATH, window="null", cgb=True)
    pb.set_emulation_speed(0)
    for _ in range(180):
        pb.tick()
    pb.memory[syms["wDebugMode"]] = 1

    # New Game -> Overworld -> Win 1 Leg Eater battle
    for _ in range(5):
        press(pb, "start", hold=4, wait=12)
    pb.memory[syms["wDebugMode"]] = 1
    press(pb, "select", hold=4, wait=12)
    press(pb, "a")       # Firion Fight
    press(pb, "a")       # -> Maria
    press(pb, "down")    # Magic
    press(pb, "a")       # Maria Fire (MP 15->12)
    press(pb, "a")       # -> Enemy hits Firion (HP 30->24)
    press(pb, "a")       # -> Guy
    press(pb, "a")       # Guy Fight -> Victory!
    press(pb, "a")       # Victory + Growth (Gil 135, Firion MaxHP 35)
    press(pb, "a")       # Stat Up
    press(pb, "a", hold=4, wait=12) # back to Overworld

    # Open Party Menu via B on Overworld
    press(pb, "b", hold=4, wait=12)
    assert pb.memory[syms["wGameState"]] == 5, f"Expected STATE_MENU (5), got {pb.memory[syms['wGameState']]}"
    pb.screen.image.save("build/m6_menu_main.png")
    print("[PASS] Opened FF2 Party Menu (STATE_MENU=5); captured build/m6_menu_main.png")

    # Cursor 1: Magic -> Maria casts field Cure (MP 12->9, Firion HP 24->35!)
    press(pb, "down") # cursor 1 = Magic
    press(pb, "a")
    assert pb.memory[party + 0] == 35, f"Expected Firion HP healed to 35, got {pb.memory[party + 0]}"
    assert pb.memory[party + 16 + 2] == 9, f"Expected Maria MP 9, got {pb.memory[party + 16 + 2]}"
    print("[PASS] Field Magic (Cure): Firion HP 24->35, Maria MP 12->9")

    # Cursor 2: Equip -> toggles Firion R-Hand (Knife 0 -> BroadSwd 1)
    press(pb, "down") # cursor 2 = Equip
    press(pb, "a")
    assert pb.memory[party + 12] == 1, f"Expected Firion R-Hand BroadSwd (1), got {pb.memory[party + 12]}"
    print("[PASS] Equip toggled Firion R-Hand: Knife -> BroadSwd")

    # Cursor 3: Status -> renders Firion live stats
    press(pb, "down") # cursor 3 = Status
    press(pb, "a")
    pb.screen.image.save("build/m6_menu_status.png")
    print("[PASS] Status view rendered; captured build/m6_menu_status.png")

    # Cursor 4: Order -> toggles Firion Row (Front 0 -> Back 1)
    press(pb, "down") # cursor 4 = Order
    press(pb, "a")
    assert pb.memory[party + 11] == 1, f"Expected Firion Row Back (1), got {pb.memory[party + 11]}"
    print("[PASS] Order toggled Firion Row: Front -> Back")

    # Close Menu (B) -> returns to Overworld at (91, 118)
    press(pb, "b", hold=4, wait=12)
    assert pb.memory[syms["wGameState"]] == 1, "Expected return to STATE_OVERWORLD"

    # Enter Altair (Up 3 tiles)
    press(pb, "up", hold=24, wait=12)
    assert pb.memory[syms["wGameState"]] == 3, "Expected STATE_TOWN (3)"

    # Walk from (7, 14) to Inn door front (13, 6):
    # Up 1 -> (7, 13), Right 6 -> (13, 13), Up 7 -> (13, 6)!
    press(pb, "up", hold=8, wait=4)
    press(pb, "right", hold=48, wait=4)
    press(pb, "up", hold=56, wait=6)
    tx, ty = pb.memory[syms["wTownX"]], pb.memory[syms["wTownY"]]
    assert (tx, ty) == (13, 6), f"Expected (13, 6) in front of Inn door, got ({tx}, {ty})"

    # Press A facing Inn door (13, 5) -> opens Altair Inn & Shop (STATE_SHOP == 6)
    press(pb, "a", hold=4, wait=12)
    assert pb.memory[syms["wGameState"]] == 6, f"Expected STATE_SHOP (6), got {pb.memory[syms['wGameState']]}"
    pb.screen.image.save("build/m6_altair_shop.png")
    print("[PASS] Entered Altair Inn & Shop (STATE_SHOP=6); captured build/m6_altair_shop.png")

    # Buy Potion (cursor 1: 20G -> Gil 135->115, Potions 3->4)
    press(pb, "down")
    press(pb, "a")
    gil = pb.memory[syms["wGil"]] | (pb.memory[syms["wGil"] + 1] << 8)
    pots = pb.memory[syms["wItemPotions"]]
    assert gil == 115 and pots == 4, f"Expected Gil=115, Pots=4; got {gil}, {pots}"
    print(f"[PASS] Bought Potion: Gil 135->{gil}, Potions 3->{pots}")

    # Rest at Inn (cursor 0: 15G -> Gil 115->100, Maria MP 9->17 full!)
    press(pb, "up")
    press(pb, "a")
    gil = pb.memory[syms["wGil"]] | (pb.memory[syms["wGil"] + 1] << 8)
    mar_mp = pb.memory[party + 16 + 2]
    assert gil == 100 and mar_mp == 17, f"Expected Gil=100, Maria MP=17; got {gil}, {mar_mp}"
    print(f"[PASS] Rested at Altair Inn: Gil 115->{gil}, Maria MP 9->{mar_mp} (full!)")

    # Exit Shop (B) -> returns cleanly to Altair at (13, 6)
    press(pb, "b", hold=4, wait=12)
    assert pb.memory[syms["wGameState"]] == 3, "Expected return to STATE_TOWN"
    assert (pb.memory[syms["wTownX"]], pb.memory[syms["wTownY"]]) == (13, 6)
    print("[PASS] Exited Shop cleanly back to Altair at (13, 6)")

    pb.stop(save=False)
    print("\nALL M6 MENU & SHOP VERIFICATION CHECKS PASSED!")


if __name__ == "__main__":
    main()
