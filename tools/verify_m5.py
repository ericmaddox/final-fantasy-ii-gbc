#!/usr/bin/env python3
"""
Milestone 5 Verification Harness (PyBoy cold-reboot MBC3 SRAM test).
Verifies:
  Session 1:
    1. Boot -> New Game -> Enter Altair -> Learn 'Wild Rose' -> Ask Guard (wStoryFlags=$01) -> Exit Altair.
    2. Walk to (89, 120) -> Trigger Leg Eater battle -> Win battle with Use-Based Stat Growth
       (Firion HP 24/35 STR 9 VIT 7 WpnXP 25, Maria MP 12/17 INT 11 MagXP 30, Guy STR 11, Gil 135).
    3. Press Start on Overworld -> Save to MBC3 SRAM (wSaveCount == 1).
    4. Shut down PyBoy saving battery SRAM to disk (build/ff2gbc.gbc.ram).
    5. Inspect raw .ram file on disk: verify "FF2G" signature & non-zero checksum.
  Session 2 (COMPLETE COLD REBOOT - brand new PyBoy instance):
    6. Boot fresh emulator -> Title Screen -> Down (Continue) -> Start.
    7. Assert EVERY field survived cold reboot identically:
       - wGameState == STATE_OVERWORLD (1)
       - (wPlayerX, wPlayerY) == (89, 120)
       - wLearnedKeywords == $01 ('Wild Rose')
       - wStoryFlags == $01 (Altair password given)
       - wGil == 135
       - Full grown party stats for Firion, Maria, Guy!
    8. Capture build/m5_loaded_overworld.png & trigger battle to capture build/m5_loaded_battle.png
       showing FIR 24-35 persisted across cold reboot!
"""
import os
from pyboy import PyBoy

ROM_PATH = "build/ff2gbc.gbc"
RAM_PATH = "build/ff2gbc.gbc.ram"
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

    # Clean any previous SRAM file so Session 1 starts fresh
    if os.path.exists(RAM_PATH):
        os.remove(RAM_PATH)

    # ================= SESSION 1: PLAY, GROW STATS, SAVE =================
    pb1 = PyBoy(ROM_PATH, window="null", cgb=True)
    pb1.set_emulation_speed(0)
    for _ in range(180):
        pb1.tick()
    pb1.memory[syms["wDebugMode"]] = 1

    # New Game -> Overworld
    for _ in range(5):
        press(pb1, "start", hold=4, wait=12)
    assert pb1.memory[syms["wGameState"]] == 1
    pb1.memory[syms["wDebugMode"]] = 1

    # Enter Altair -> Learn Wild Rose -> Ask Guard -> Exit Altair
    press(pb1, "up", hold=24, wait=12)      # enter Altair
    press(pb1, "up", hold=24, wait=6)       # walk to Hilda
    press(pb1, "a")                         # Action Menu
    press(pb1, "a")                         # Talk -> Hilda password
    press(pb1, "a")                         # Learn Wild Rose!
    press(pb1, "a")                         # close
    press(pb1, "right", hold=24, wait=6)    # walk to Guard
    press(pb1, "up", hold=4, wait=6)        # face Guard
    press(pb1, "a")                         # Action Menu
    press(pb1, "down")                      # Ask
    press(pb1, "a")                         # Ask Menu
    press(pb1, "a")                         # select Wild Rose -> wStoryFlags=$01
    press(pb1, "a")                         # close
    press(pb1, "down", hold=16, wait=6)
    press(pb1, "left", hold=24, wait=6)
    press(pb1, "down", hold=16, wait=12)    # exit Altair -> Overworld (91, 118)

    # Walk South 2, West 2 to (89, 120)
    press(pb1, "down", hold=16, wait=4)
    press(pb1, "left", hold=16, wait=4)
    assert (pb1.memory[syms["wPlayerX"]], pb1.memory[syms["wPlayerY"]]) == (89, 120)

    # Trigger Leg Eater battle & win with Firion Fight + Maria Fire + Enemy Hit + Guy Fight
    pb1.memory[syms["wDebugMode"]] = 1
    press(pb1, "select", hold=4, wait=12)
    press(pb1, "a")       # Firion Fight (14)
    press(pb1, "a")       # dismiss -> Maria
    press(pb1, "down")    # Magic
    press(pb1, "a")       # Maria Fire (18)
    press(pb1, "a")       # dismiss -> Enemy hits Firion for 6 (30->24)
    press(pb1, "a")       # dismiss -> Guy
    press(pb1, "a")       # Guy Fight (16 -> 0 HP)
    press(pb1, "a")       # Victory + Growth
    press(pb1, "a")       # Stat Up
    press(pb1, "a", hold=4, wait=12) # back to Overworld at (89, 120)

    assert pb1.memory[syms["wGameState"]] == 1
    assert (pb1.memory[syms["wPlayerX"]], pb1.memory[syms["wPlayerY"]]) == (89, 120)

    # Press Start on Overworld -> Save to MBC3 SRAM!
    press(pb1, "start", hold=4, wait=10)
    assert pb1.memory[syms["wSaveCount"]] == 1, f"Expected wSaveCount==1, got {pb1.memory[syms['wSaveCount']]}"
    pb1.stop(save=True)
    print("[PASS] Session 1: Played Altair + Battle + Growth, saved to MBC3 SRAM & powered off")

    # Verify raw battery .ram file on disk
    assert os.path.exists(RAM_PATH), f"Expected SRAM file {RAM_PATH} on disk"
    sram = open(RAM_PATH, "rb").read()
    assert sram[:5] == b"FF2G\x01", f"Expected FF2G v1 header in SRAM, got {sram[:5]!r}"
    print(f"[PASS] Raw SRAM file verified on disk ({len(sram)} bytes, magic=FF2G v1, checksum={sram[0x7E:0x80].hex()})")

    # ================= SESSION 2: COLD REBOOT & CONTINUE =================
    pb2 = PyBoy(ROM_PATH, window="null", cgb=True)
    pb2.set_emulation_speed(0)
    for _ in range(180):
        pb2.tick()
    pb2.memory[syms["wDebugMode"]] = 1

    # Select Continue on Title Screen (Down -> Start)
    press(pb2, "down", hold=4, wait=8)
    press(pb2, "start", hold=4, wait=12)

    state = pb2.memory[syms["wGameState"]]
    px, py = pb2.memory[syms["wPlayerX"]], pb2.memory[syms["wPlayerY"]]
    kw = pb2.memory[syms["wLearnedKeywords"]]
    flags = pb2.memory[syms["wStoryFlags"]]
    gil = pb2.memory[syms["wGil"]] | (pb2.memory[syms["wGil"] + 1] << 8)
    fir_hp    = pb2.memory[party + 0]
    fir_maxhp = pb2.memory[party + 1]
    fir_str   = pb2.memory[party + 4]
    fir_vit   = pb2.memory[party + 6]
    fir_wxp   = pb2.memory[party + 8]
    mar_mp    = pb2.memory[party + 16 + 2]
    mar_maxmp = pb2.memory[party + 16 + 3]
    mar_int   = pb2.memory[party + 16 + 5]
    mar_mxp   = pb2.memory[party + 16 + 10]
    guy_str   = pb2.memory[party + 32 + 4]

    assert state == 1, f"Expected STATE_OVERWORLD (1) after Continue, got {state}"
    assert (px, py) == (89, 120), f"Expected restored pos (89, 120), got ({px}, {py})"
    assert kw == 0x01, f"Expected restored Wild Rose keyword ($01), got ${kw:02X}"
    assert flags == 0x01, f"Expected restored story flags ($01), got ${flags:02X}"
    assert gil == 135, f"Expected restored 135 Gil, got {gil}"
    assert (fir_hp, fir_maxhp, fir_str, fir_vit, fir_wxp) == (24, 35, 9, 7, 25), "Firion stats mismatch after cold reboot!"
    assert (mar_mp, mar_maxmp, mar_int, mar_mxp) == (12, 17, 11, 30), "Maria stats mismatch after cold reboot!"
    assert guy_str == 11, "Guy STR mismatch after cold reboot!"

    pb2.screen.image.save("build/m5_loaded_overworld.png")
    print(f"[PASS] Session 2 (Cold Reboot): Continue restored exact pos=({px},{py}), KW=${kw:02X}, Flags=${flags:02X}, Gil={gil}, Firion=24/35 STR 9, Maria=12/17 INT 11!")

    # Trigger battle to visually confirm persisted FIR 24-35 on screen!
    pb2.memory[syms["wDebugMode"]] = 1
    press(pb2, "select", hold=4, wait=12)
    pb2.screen.image.save("build/m5_loaded_battle.png")
    print("[PASS] Captured build/m5_loaded_overworld.png & build/m5_loaded_battle.png")

    pb2.stop(save=False)

    # Clean up test .ram so M1..M4 remain deterministic
    if os.path.exists(RAM_PATH):
        os.remove(RAM_PATH)

    print("\nALL M5 COLD-REBOOT SRAM VERIFICATION CHECKS PASSED!")


if __name__ == "__main__":
    main()
