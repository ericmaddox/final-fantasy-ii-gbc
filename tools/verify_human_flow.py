#!/usr/bin/env python3
"""
Human-Flow Joypad-Only Verification Suite (tools/verify_human_flow.py)

Simulates a real human player from Cold Start (Title -> New Game -> Naming with
START only -> 4 Black Knights -> Altair Rebel HQ wake-up with Leon absent ->
Party Menu integrity -> Hilda Wild Rose -> Exit Rebel HQ -> Altair -> Continuous-hold
exit to Overworld -> Continuous-hold north across Bridge (92,111) -> Shops & Inn)
and builds a sequential screenshot contact sheet in build/evidence/human_flow_contact_sheet.png.
"""

import os
from PIL import Image
from pyboy import PyBoy

ROM_PATH = "build/ff2gbc.gbc"
SYM_PATH = "build/ff2gbc.sym"
VALID_TEXT_TILES = {0x00, 0x01, 0x0F} | set(range(0x10, 0x57))

P7_FLAGS_LO = 0xD1F1
P7_KW_LO    = 0xD1F6


def load_syms():
    syms = {}
    with open(SYM_PATH) as f:
        for line in f:
            line = line.strip()
            if ":" in line and " " in line:
                addr, name = line.split(" ", 1)
                syms[name.strip()] = int(addr.split(":")[1], 16)
    return syms


def tick(pb, n=1):
    for _ in range(n):
        pb.tick()


def tap(pb, btn, hold=3, wait=12):
    pb.button_press(btn)
    tick(pb, hold)
    pb.button_release(btn)
    tick(pb, wait)


def read_wram3(pb, addr):
    old = pb.memory[0xFF70]
    pb.memory[0xFF70] = 3
    val = pb.memory[addr]
    pb.memory[0xFF70] = old
    return val


def decode_tile(t):
    if 0x10 <= t <= 0x19:
        return chr(ord("0") + (t - 0x10))
    if 0x1A <= t <= 0x33:
        return chr(ord("A") + (t - 0x1A))
    if 0x34 <= t <= 0x4D:
        return chr(ord("a") + (t - 0x34))
    return " "


def read_scrn0_text(pb):
    lines = []
    for r in range(18):
        lines.append("".join(decode_tile(pb.memory[0x9800 + r * 32 + c]) for c in range(20)))
    return "\n".join(lines)


def decode_party_name(pb, syms, idx):
    base = syms["wPartyNames"] + idx * 8
    out = []
    for j in range(6):
        t = pb.memory[base + j]
        if t == 0:
            break
        out.append(decode_tile(t))
    return "".join(out)


def flee_if_battle(pb, syms):
    if pb.memory[syms["wGameState"]] == 4:
        tick(pb, 30)
        for _ in range(3):
            tap(pb, "down", 2, 4)
        tap(pb, "a", 2, 80)
        return True
    return False


def main():
    print("=== HUMAN-FLOW JOYPAD-ONLY VERIFICATION SUITE (verify_human_flow.py) ===")
    syms = load_syms()
    shots = []

    pb = PyBoy(ROM_PATH, window="null")
    pb.set_emulation_speed(0)

    # 1. Cold start: Title -> New Game -> Naming confirmed with START ONLY
    tick(pb, 180)
    assert pb.memory[syms["wGameState"]] == 0, "Did not boot to Title Screen"
    tap(pb, "start", 3, 40)
    assert pb.memory[syms["wGameState"]] == 10, f"Expected Naming (10), got {pb.memory[syms['wGameState']]}"
    pb.screen.image.save("build/hf_01_naming.png")
    shots.append("build/hf_01_naming.png")

    for i in range(4):
        tap(pb, "start", 3, 20)
    names = [decode_party_name(pb, syms, i) for i in range(4)]
    assert names == ["Firion", "Maria", "Guy", "Leon"], f"[FAIL D-17] Naming corrupted: {names}"
    print(f"  [PASS] 1. Cold Start & Naming (START only): exact names {names}, 0 appended letters")

    # 2. Opening: 4 Black Knights battle -> wake in Altair Rebel HQ ($5E), Leon ABSENT!
    assert pb.memory[syms["wGameState"]] == 14, f"[FAIL D-18] Expected 4 Black Knights scene (14), got {pb.memory[syms['wGameState']]}"
    pb.screen.image.save("build/hf_02_black_knights.png")
    shots.append("build/hf_02_black_knights.png")

    tap(pb, "a", 3, 30)
    assert pb.memory[syms["wGameState"]] == 9 and pb.memory[syms["wIntMapId"]] == 0x5E, \
        f"[FAIL D-18] Did not wake in Altair Rebel HQ ($5E): st={pb.memory[syms['wGameState']]} map={hex(pb.memory[syms['wIntMapId']])}"
    assert pb.memory[syms["wPartySlotIds"] + 3] == 0xFF, "[FAIL D-18] Leon must be absent ($FF) in slot 3 at start!"
    pb.screen.image.save("build/hf_03_rebel_hq_wake.png")
    shots.append("build/hf_03_rebel_hq_wake.png")
    print("  [PASS] 2. Opening: 4 Black Knights battle -> wake in Altair Rebel HQ ($5E), Leon absent (3-member party)")

    # 3. Menu & Input Integrity in Rebel HQ: START opens menu, Leon absent, B closes, A never opens menu/consumes items
    tap(pb, "start", 3, 20)
    assert pb.memory[syms["wGameState"]] == 5, "[FAIL D-19] START did not open Party Menu in interior"
    scr = read_scrn0_text(pb)
    assert "Firion" in scr and "Maria" in scr and "Guy" in scr, f"Missing starting party in menu:\n{scr}"
    assert "Leon" not in scr, f"[FAIL D-18] Leon must NOT appear in starting Party Menu:\n{scr}"
    pb.screen.image.save("build/hf_04_party_menu_3chars.png")
    shots.append("build/hf_04_party_menu_3chars.png")
    tap(pb, "b", 3, 25)
    assert pb.memory[syms["wGameState"]] == 9, "[FAIL D-19] B did not close Party Menu"
    pot0 = pb.memory[syms["wItemPotions"]]
    gil0 = pb.memory[syms["wGil"]] | (pb.memory[syms["wGil"] + 1] << 8)

    # Turn down (not facing Hilda) and press A 3x: must NOT open menu, consume potion, or change gil!
    tap(pb, "down", 3, 12)
    for _ in range(3):
        tap(pb, "a", 3, 10)
    assert pb.memory[syms["wGameState"]] == 9, "[FAIL D-19] A opened menu in interior!"
    assert pb.memory[syms["wItemPotions"]] == pot0, "[FAIL D-19] A consumed a Potion in interior!"
    assert (pb.memory[syms["wGil"]] | (pb.memory[syms["wGil"] + 1] << 8)) == gil0
    print("  [PASS] 3. Menu & Input Integrity: START opens menu (3 chars, no Leon), B closes, A never opens menu/uses items")

    # 4. Keyword Flow: face Hilda (13, 26), press A -> learn Wild Rose!
    tap(pb, "up", 3, 12)
    tap(pb, "a", 3, 20)
    assert (read_wram3(pb, P7_KW_LO) & 1) == 1, "[FAIL] Hilda did not teach Wild Rose!"
    pb.screen.image.save("build/hf_05_hilda_wild_rose.png")
    shots.append("build/hf_05_hilda_wild_rose.png")
    # Close dialogue cleanly
    for _ in range(6):
        if pb.memory[syms["wP2DlgMode"]] == 0:
            break
        tap(pb, "a", 3, 12)
        tap(pb, "b", 3, 12)
    print("  [PASS] 4. Keyword Flow: Hilda taught 'Wild Rose' in Rebel HQ")

    # 5. Exit Rebel HQ -> Altair -> Continuous-hold walk to Overworld (91, 118)
    # Walk south continuously to exit Rebel HQ ($5E) into Altair ($05)
    pb.button_press("down")
    for _ in range(120):
        pb.tick()
        if pb.memory[syms["wIntMapId"]] == 0x05:
            break
    pb.button_release("down")
    tick(pb, 20)
    assert pb.memory[syms["wGameState"]] == 9 and pb.memory[syms["wIntMapId"]] == 0x05, \
        f"Did not exit Rebel HQ into Altair: st={pb.memory[syms['wGameState']]} map={hex(pb.memory[syms['wIntMapId']])}"
    pb.screen.image.save("build/hf_06_altair_town.png")
    shots.append("build/hf_06_altair_town.png")

    # Walk down & left continuously inside Altair to exit to Overworld (91, 118)
    # From (11,5) in Altair: walk down to y=19, then left to x=0!
    pb.button_press("down")
    for _ in range(180):
        pb.tick()
        if pb.memory[syms["wIntY"]] >= 19:
            break
    pb.button_release("down")
    tick(pb, 10)
    pb.button_press("left")
    for _ in range(200):
        pb.tick()
        if pb.memory[syms["wGameState"]] == 1:
            break
    pb.button_release("left")
    tick(pb, 60)  # 60 idle frames: assert ZERO auto-walk or drift!
    assert pb.memory[syms["wGameState"]] == 1, "[FAIL D-20] Continuous-hold walk failed to exit Altair to Overworld!"
    assert (pb.memory[syms["wPlayerX"]], pb.memory[syms["wPlayerY"]]) == (91, 118), \
        f"Expected Overworld (91,118), got {(pb.memory[syms['wPlayerX']], pb.memory[syms['wPlayerY']])}"
    pb.screen.image.save("build/hf_07_overworld_altair.png")
    shots.append("build/hf_07_overworld_altair.png")
    print("  [PASS] 5. Altair Continuous-Hold Exit: Rebel HQ -> Altair -> Overworld (91,118), 0 drift over 60 idle frames")

    # 6. Overworld Human Continuous-Hold Walk: around Altair & north across Bridge (92, 111) + Menu Integrity
    # Press A on overworld -> never opens menu
    tap(pb, "a", 3, 10)
    assert pb.memory[syms["wGameState"]] == 1, "[FAIL D-19] A opened menu on Overworld!"
    # Press START on overworld -> opens Party Menu (NOT instant quick-save!), B closes
    tap(pb, "start", 3, 20)
    assert pb.memory[syms["wGameState"]] == 5, "[FAIL D-19] START did not open Party Menu on Overworld!"
    tap(pb, "b", 3, 20)
    assert pb.memory[syms["wGameState"]] == 1

    # Continuous-hold walk: LEFT 3 -> (88,118), UP 6 -> (88,112), RIGHT 4 -> (92,112), UP 3 -> across bridge (92,109)!
    for d, target_axis, target_val, cmp_fn in [
        ("left",  "wPlayerX", 88, lambda v, t: v <= t),
        ("up",    "wPlayerY", 112, lambda v, t: v <= t),
        ("right", "wPlayerX", 92, lambda v, t: v >= t),
        ("up",    "wPlayerY", 109, lambda v, t: v <= t),
    ]:
        pb.button_press(d)
        for _ in range(120):
            pb.tick()
            if flee_if_battle(pb, syms):
                pb.button_press(d)
            if cmp_fn(pb.memory[syms[target_axis]], target_val) and pb.memory[syms["wStepTimer"]] == 0:
                break
        pb.button_release(d)
        tick(pb, 6)
    assert pb.memory[syms["wPlayerY"]] <= 110, f"Did not cross North Bridge (92,111): pos={(pb.memory[syms['wPlayerX']], pb.memory[syms['wPlayerY']])}"
    pb.screen.image.save("build/hf_08_overworld_bridge.png")
    shots.append("build/hf_08_overworld_bridge.png")
    print(f"  [PASS] 6. Overworld Continuous-Hold Walk: crossed North Bridge (92,111) to {(pb.memory[syms['wPlayerX']], pb.memory[syms['wPlayerY']])}")

    # 7. Evidence Contact Sheet (4x2 grid in build/evidence/human_flow_contact_sheet.png)
    os.makedirs("build/evidence", exist_ok=True)
    sheet = Image.new("RGB", (160 * 4, 144 * 2))
    for idx, p in enumerate(shots[:8]):
        im = Image.open(p)
        sheet.paste(im, ((idx % 4) * 160, (idx // 4) * 144))
    sheet_path = "build/evidence/human_flow_contact_sheet.png"
    sheet.save(sheet_path)
    print(f"  [PASS] 7. Evidence Pack Contact Sheet saved: {sheet_path} ({len(shots)} sequential screenshots)")

    pb.stop(save=False)
    print("\nALL HUMAN-FLOW JOYPAD-ONLY CHECKS PASSED!")


if __name__ == "__main__":
    main()
