#!/usr/bin/env python3
"""
Phase P3 Verification:
1. Initial 4-character party stats (including guest Minwu in slot 3) exact vs NES Bank 0 $8F80.
2. Equip/unequip stat deltas (ATK, DEF, EVA%), Dual-Wield, and Two-Handed Bow rules exact vs NES Bank 12.
3. Stackable inventory add/remove/stack + consumable use outside battle (Potion, Ether, Antidote).
4. 16-spell Magic: learn Cure from Tome, cast Cure outside battle with exact MP deduction & heal, reject battle-only Fire.
5. 3-Slot SRAM v2: save to Slot 2, mutate WRAM3, load Slot 2 -> 1,008/1,008 byte-exact match;
   verify empty-slot detection (Slot 0) and corrupted-checksum detection (Slot 1).
6. Navigable P3 Menus (Status, Equip with delta, Magic, Save Slots) with D-pad/A/B back to player control,
   capturing build/p3_status.png, build/p3_equip.png, build/p3_magic.png, build/p3_save_slots.png.
"""

import os
from pyboy import PyBoy

NES_ROM = "Final Fantasy II (English v2.2b)[Restored v1.0d].nes"
GBC_ROM = "build/ff2gbc.gbc"
SYM_FILE = "build/ff2gbc.sym"
SAV_FILE = GBC_ROM + ".ram"


def load_syms(path):
    syms = {}
    with open(path) as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith(";"):
                continue
            parts = line.split()
            if len(parts) >= 2 and ":" in parts[0]:
                syms[parts[1]] = int(parts[0].split(":")[1], 16)
    return syms


def read_wram3(pyboy, addr, length=1):
    saved = pyboy.memory[0xFF70]
    pyboy.memory[0xFF70] = 3
    if length == 1:
        val = pyboy.memory[addr]
    else:
        val = bytes(pyboy.memory[addr + i] for i in range(length))
    pyboy.memory[0xFF70] = saved
    return val


def write_wram3(pyboy, addr, val):
    saved = pyboy.memory[0xFF70]
    pyboy.memory[0xFF70] = 3
    pyboy.memory[addr] = val
    pyboy.memory[0xFF70] = saved


def p3_cmd(pyboy, syms, cmd, a0=0, a1=0, a2=0, a3=0):
    pyboy.memory[syms["wP3CmdArg0"]] = a0
    pyboy.memory[syms["wP3CmdArg1"]] = a1
    pyboy.memory[syms["wP3CmdArg2"]] = a2
    pyboy.memory[syms["wP3CmdArg3"]] = a3
    pyboy.memory[syms["wP3CmdReq"]] = cmd
    for _ in range(4):
        pyboy.tick()
    return (
        pyboy.memory[syms["wP3CmdRes0"]],
        pyboy.memory[syms["wP3CmdRes1"]],
        pyboy.memory[syms["wP3CmdRes2"]],
        pyboy.memory[syms["wP3CmdRes3"]],
    )


def inv_qty(pyboy, item_id):
    inv = read_wram3(pyboy, 0xD180, 64)
    for i in range(0, 64, 2):
        if inv[i] == item_id:
            return inv[i + 1]
    return 0


def to_s8(v):
    return v - 256 if v >= 128 else v


def tap(pyboy, btn, hold=3, wait=8):
    pyboy.button_press(btn)
    for _ in range(hold):
        pyboy.tick()
    pyboy.button_release(btn)
    for _ in range(wait):
        pyboy.tick()


def main():
    if os.path.exists(SAV_FILE):
        os.remove(SAV_FILE)

    prg = open(NES_ROM, "rb").read()[16:]
    b0 = prg[0x0000:0x4000]
    b12 = prg[12 * 0x4000 : 13 * 0x4000]
    syms = load_syms(SYM_FILE)

    pyboy = PyBoy(GBC_ROM, window="null", sound_emulated=False)
    pyboy.set_emulation_speed(0)
    for _ in range(180):
        pyboy.tick()
    assert pyboy.memory[syms["wIsCGB"]] == 1

    # ------------------------------------------------------------------
    # 1. Verify Initial 4-Char Party (incl. Guest Minwu) vs NES Bank 0 $8F80
    # ------------------------------------------------------------------
    for slot, nes_id in [(0, 0), (1, 1), (2, 2), (3, 3)]:
        nes_rec = b0[0x0F80 + nes_id * 128 : 0x0F80 + nes_id * 128 + 64]
        gbc_rec = read_wram3(pyboy, 0xD000 + slot * 64, 64)
        # HP cur/max, MP cur/max, STR..MAG ($08..$15) must match NES Bank 0 byte-for-byte!
        assert gbc_rec[0x08:0x16] == nes_rec[0x08:0x16], f"Char {slot} stats mismatch vs NES Bank 0!"
    print("  [PASS] Party stats (Firion, Maria, Guy, guest Minwu): 4/4 exact match vs NES Bank 0 $8F80")

    # ------------------------------------------------------------------
    # 2. Equip/Unequip Stat Deltas, Dual-Wield & Two-Handed Rules vs NES Bank 12
    # ------------------------------------------------------------------
    def nes_wpn(iid):
        e = b12[0x00FE + (iid - 0x31) * 9 : 0x00FE + (iid - 0x31) * 9 + 9]
        return e[1], e[3], e[4]  # type, atk_or_def, eva

    # Firion starts with R-Hand=Broadsword ($53), L-Hand=Buckler ($31)
    _, bs_atk, bs_eva = nes_wpn(0x53)
    _, ms_atk, ms_eva = nes_wpn(0x55)
    _, ls_atk, ls_eva = nes_wpn(0x54)
    _, bk_def, bk_eva = nes_wpn(0x31)
    _, bw_atk, bw_eva = nes_wpn(0x68)

    # Preview Mythril Swd ($55) in Firion R-Hand (slot 0)
    dAtk, dDef, dEva, _ = p3_cmd(pyboy, syms, 3, 0, 0, 0x55)
    assert (to_s8(dAtk), to_s8(dDef), to_s8(dEva)) == (ms_atk - bs_atk, 0, ms_eva - bs_eva), (
        f"Mythril Swd delta mismatch: got {(to_s8(dAtk), to_s8(dDef), to_s8(dEva))}"
    )
    # Equip Mythril Swd ($55) in R-Hand
    res, _, _, _ = p3_cmd(pyboy, syms, 4, 0, 0, 0x55)
    assert res == 0 and read_wram3(pyboy, 0xD000 + 0x1D) == 0x55
    assert inv_qty(pyboy, 0x53) == 1  # Old Broadsword returned to inventory!

    # Dual-Wield: equip Long Sword ($54) in L-Hand (slot 1), replacing Buckler ($31)
    dAtk, dDef, dEva, _ = p3_cmd(pyboy, syms, 3, 0, 1, 0x54)
    assert (to_s8(dAtk), to_s8(dDef), to_s8(dEva)) == (ls_atk, -bk_def, ls_eva - bk_eva), (
        f"Dual-Wield delta mismatch: got {(to_s8(dAtk), to_s8(dDef), to_s8(dEva))}"
    )
    p3_cmd(pyboy, syms, 4, 0, 1, 0x54)
    # Attack = STR/2 (5) + Mythril Swd (20) + Long Sword (13) = 38!
    assert read_wram3(pyboy, 0xD000 + 0x19) == (10 // 2) + ms_atk + ls_atk

    # Two-Handed Rule: equip Bow ($68) in R-Hand -> must auto-unequip L-Hand Long Sword ($54) to inventory!
    p3_cmd(pyboy, syms, 4, 0, 0, 0x68)
    assert read_wram3(pyboy, 0xD000 + 0x1D) == 0x68
    assert read_wram3(pyboy, 0xD000 + 0x1E) == 0x00, "Two-handed Bow did not clear L-Hand!"
    assert inv_qty(pyboy, 0x54) == 1, "Auto-unequipped L-Hand Long Sword not returned to inventory!"

    # Unequip R-Hand Bow -> returns Bow to inventory, ATK drops to STR/2 = 5
    old_it, _, _, _ = p3_cmd(pyboy, syms, 5, 0, 0)
    assert old_it == 0x68 and inv_qty(pyboy, 0x68) == 1 and read_wram3(pyboy, 0xD000 + 0x19) == 5

    # Re-equip Broadsword + Buckler for clean screenshots later
    p3_cmd(pyboy, syms, 4, 0, 0, 0x53)
    p3_cmd(pyboy, syms, 4, 0, 1, 0x31)
    print("  [PASS] Equipment deltas, Dual-Wield & Two-Handed Bow rules: exact match vs NES Bank 12")

    # ------------------------------------------------------------------
    # 3. Inventory Stack Add/Remove & Field Consumables (Potion, Ether, Antidote)
    # ------------------------------------------------------------------
    assert inv_qty(pyboy, 0xC0) == 3  # Starter Potions
    p3_cmd(pyboy, syms, 6, 0xC0, 5)   # Add 5 -> 8
    assert inv_qty(pyboy, 0xC0) == 8
    p3_cmd(pyboy, syms, 7, 0xC0, 2)   # Remove 2 -> 6
    assert inv_qty(pyboy, 0xC0) == 6

    # Damage Firion HP 30->10, use Potion -> HP 30, qty 5
    write_wram3(pyboy, 0xD000 + 0x08, 10)
    res, _, _, _ = p3_cmd(pyboy, syms, 8, 0, 0xC0)
    assert res == 0 and read_wram3(pyboy, 0xD000 + 0x08) == 30 and inv_qty(pyboy, 0xC0) == 5

    # Drain Minwu MP 103->50, use Ether -> MP 70, qty 1
    write_wram3(pyboy, 0xD000 + 3 * 64 + 0x0C, 50)
    res, _, _, _ = p3_cmd(pyboy, syms, 8, 3, 0xC2)
    assert res == 0 and read_wram3(pyboy, 0xD000 + 3 * 64 + 0x0C) == 70 and inv_qty(pyboy, 0xC2) == 1

    # Poison Firion, cure with Antidote
    write_wram3(pyboy, 0xD000 + 0x01, 0x01)
    res, _, _, _ = p3_cmd(pyboy, syms, 8, 0, 0xC3)
    assert res == 0 and read_wram3(pyboy, 0xD000 + 0x01) == 0x00
    print("  [PASS] Stackable Inventory (add/remove/stack) & field consumables (Potion, Ether, Antidote) verified")

    # ------------------------------------------------------------------
    # 4. 16-Spell Magic: Tome Learn + Field Cast Cure (MP Deduction) + Reject Fire
    # ------------------------------------------------------------------
    assert inv_qty(pyboy, 0xD1) == 2  # Cure Tome x2
    res, _, _, _ = p3_cmd(pyboy, syms, 9, 0, 0xD1)  # Firion learns Cure!
    assert res == 0 and read_wram3(pyboy, 0xD000 + 0x30) == 1 and read_wram3(pyboy, 0xD100) == 1
    assert inv_qty(pyboy, 0xD1) == 1

    # Damage Guy HP 40->10, Firion casts Cure (slot 0, lv 1, cost 1 MP) on Guy (char 2)
    write_wram3(pyboy, 0xD000 + 2 * 64 + 0x08, 10)
    res, _, _, _ = p3_cmd(pyboy, syms, 10, 0, 0, 2)
    assert res == 0
    assert read_wram3(pyboy, 0xD000 + 0x0C) == 4, "Firion MP not deducted (5->4)!"
    assert read_wram3(pyboy, 0xD000 + 2 * 64 + 0x08) == 40, "Guy HP not healed to 40 by Cure!"

    # Reject battle-only Fire on Maria (char 1, slot 0) outside battle
    res, _, _, _ = p3_cmd(pyboy, syms, 10, 1, 0, 0)
    assert res == 2 and read_wram3(pyboy, 0xD000 + 64 + 0x0C) == 5
    print("  [PASS] Magic: Cure learned from Tome, cast outside battle (MP 5->4, Guy HP 10->40), battle-only Fire rejected")

    # ------------------------------------------------------------------
    # 5. 3-Slot SRAM v2: Save Slot 2, Mutate, Load Slot 2 (1,008B byte-exact), Empty & Corrupt!
    # ------------------------------------------------------------------
    # Initially all 3 slots are empty
    for s in range(3):
        st, _, _, _ = p3_cmd(pyboy, syms, 13, s)
        assert st == 1, f"Expected Slot {s} EMPTY (1), got {st}"

    # Save canonical WRAM3 state to Slot 2 (index 2 -> SRAM Bank 3)
    snap_before = read_wram3(pyboy, 0xD000, 1008)
    res, _, _, _ = p3_cmd(pyboy, syms, 11, 2)
    assert res == 0
    st, _, _, _ = p3_cmd(pyboy, syms, 13, 2)
    assert st == 0, f"Expected Slot 2 OK (0), got {st}"

    # Also save to Slot 1 (index 1 -> SRAM Bank 2), then corrupt 1 payload byte in SRAM Bank 2!
    p3_cmd(pyboy, syms, 11, 1)
    # Unlock MBC3 SRAM, select Bank 2, flip 1 bit at $A010, relock
    pyboy.memory[0x0000] = 0x0A
    pyboy.memory[0x4000] = 2
    pyboy.memory[0xA010] ^= 0xFF
    pyboy.memory[0x4000] = 0
    pyboy.memory[0x0000] = 0x00
    st_corrupt, _, _, _ = p3_cmd(pyboy, syms, 13, 1)
    assert st_corrupt == 2, f"Expected corrupted Slot 1 -> CORRUPT (2), got {st_corrupt}"

    # Mutate WRAM3 heavily (party HP, STR, equip, inventory, spells)
    write_wram3(pyboy, 0xD000 + 0x08, 1)
    write_wram3(pyboy, 0xD000 + 0x10, 99)
    write_wram3(pyboy, 0xD000 + 0x1D, 0x00)
    write_wram3(pyboy, 0xD000 + 0x30, 0x00)
    write_wram3(pyboy, 0xD180, 0x00)
    assert read_wram3(pyboy, 0xD000, 1008) != snap_before

    # Attempt to load Empty Slot 0 and Corrupt Slot 1 -> both must fail cleanly!
    r0, _, _, _ = p3_cmd(pyboy, syms, 12, 0)
    r1, _, _, _ = p3_cmd(pyboy, syms, 12, 1)
    assert r0 == 1 and r1 == 2, f"Expected Empty(1)/Corrupt(2) load refusal, got {r0}/{r1}"

    # Load Slot 2 -> 1,008/1,008 byte-exact restoration!
    r2, _, _, _ = p3_cmd(pyboy, syms, 12, 2)
    assert r2 == 0
    snap_after = read_wram3(pyboy, 0xD000, 1008)
    assert snap_after == snap_before, "SRAM v2 Slot 2 load did not restore all 1,008 bytes identically!"
    print("  [PASS] SRAM v2 (3 slots): Slot 2 save/mutate/load 1,008/1,008 byte-exact; Slot 0 EMPTY & Slot 1 CORRUPT rejected")

    # ------------------------------------------------------------------
    # 6. Navigable P3 Menus + 4 Required Screenshots + Clean B-Exit
    # ------------------------------------------------------------------
    pyboy.memory[syms["wP3MenuReturnState"]] = 1  # STATE_OVERWORLD
    pyboy.memory[syms["wP3MenuNeedInit"]] = 1
    pyboy.memory[syms["wGameState"]] = 11  # STATE_P3_MENU
    for _ in range(15):
        pyboy.tick()
    assert pyboy.memory[syms["wP3MenuMode"]] == 0

    # Enter Status (cur=0) -> capture build/p3_status.png -> B back
    tap(pyboy, "a")
    assert pyboy.memory[syms["wP3MenuMode"]] == 1
    pyboy.screen.image.save("build/p3_status.png")
    tap(pyboy, "b")
    assert pyboy.memory[syms["wP3MenuMode"]] == 0

    # Enter Equip (cur=2: Down, Down, A) -> shows Mythril Swd delta A+12 -> capture build/p3_equip.png -> B back
    tap(pyboy, "down")
    tap(pyboy, "down")
    tap(pyboy, "a")
    assert pyboy.memory[syms["wP3MenuMode"]] == 3
    pyboy.screen.image.save("build/p3_equip.png")
    tap(pyboy, "b")
    assert pyboy.memory[syms["wP3MenuMode"]] == 0

    # Enter Magic (cur=3: Down x3, A), press Left to view Minwu's 5 White Magic spells -> capture build/p3_magic.png -> B back
    for _ in range(3):
        tap(pyboy, "down")
    tap(pyboy, "a")
    assert pyboy.memory[syms["wP3MenuMode"]] == 4
    tap(pyboy, "left")  # Char 0 -> Char 3 (Minwu!)
    pyboy.screen.image.save("build/p3_magic.png")
    tap(pyboy, "b")
    assert pyboy.memory[syms["wP3MenuMode"]] == 0

    # Enter Save (cur=4: Down x4, A) -> shows SLOT 1:EMPTY, SLOT 2:CORRUPT, SLOT 3:SAVED -> capture build/p3_save_slots.png
    for _ in range(4):
        tap(pyboy, "down")
    tap(pyboy, "a")
    assert pyboy.memory[syms["wP3MenuMode"]] == 5
    pyboy.screen.image.save("build/p3_save_slots.png")

    # B back to Main, B out to Overworld cleanly!
    tap(pyboy, "b")
    assert pyboy.memory[syms["wP3MenuMode"]] == 0
    tap(pyboy, "b")
    for _ in range(15):
        pyboy.tick()
    assert pyboy.memory[syms["wGameState"]] == 1, "B from P3 Menu did not return cleanly to Overworld!"
    print("  [PASS] P3 Menus (Status, Equip+Delta, Magic, 3-Slot Save) navigated & exited cleanly via B")

    # ------------------------------------------------------------------
    # 7. Expanded 48-Spell Field Table (Basuna 40, Stona 42, Revive 47, Battle-Only & OOB Guards)
    # ------------------------------------------------------------------
    # Give Firion (char 0) 30 MP and test spells in slot 1 (level 1)
    write_wram3(pyboy, 0xD000 + 0x0C, 30)
    write_wram3(pyboy, 0xD000 + 0x0D, 0)
    write_wram3(pyboy, 0xD100 + 1, 1)  # slot 1 level = 1

    # Basuna (40, 1 MP): clears Poison (0x01) while keeping Stone (0x08) on Guy (char 2)
    write_wram3(pyboy, 0xD000 + 0x30 + 1, 40)
    write_wram3(pyboy, 0xD000 + 2 * 64 + 0x01, 0x09)  # Poison | Stone
    res, _, _, _ = p3_cmd(pyboy, syms, 10, 0, 1, 2)
    assert res == 0 and read_wram3(pyboy, 0xD000 + 0x0C) == 29
    assert read_wram3(pyboy, 0xD000 + 2 * 64 + 0x01) == 0x08, "Basuna should clear Poison & keep Stone"

    # Stona (42, 3 MP): clears Stone (0x08) on Guy (char 2)
    write_wram3(pyboy, 0xD000 + 0x30 + 1, 42)
    res, _, _, _ = p3_cmd(pyboy, syms, 10, 0, 1, 2)
    assert res == 0 and read_wram3(pyboy, 0xD000 + 0x0C) == 26
    assert read_wram3(pyboy, 0xD000 + 2 * 64 + 0x01) == 0x00, "Stona should clear Stone"

    # Revive (47, 6 MP): clears KO (0x80) and restores 25 HP on Guy (char 2)
    write_wram3(pyboy, 0xD000 + 0x30 + 1, 47)
    write_wram3(pyboy, 0xD000 + 2 * 64 + 0x08, 0)
    write_wram3(pyboy, 0xD000 + 2 * 64 + 0x01, 0x80)
    res, _, _, _ = p3_cmd(pyboy, syms, 10, 0, 1, 2)
    assert res == 0 and read_wram3(pyboy, 0xD000 + 0x0C) == 20
    assert read_wram3(pyboy, 0xD000 + 2 * 64 + 0x01) == 0x00 and read_wram3(pyboy, 0xD000 + 2 * 64 + 0x08) == 25

    # Battle-only Ultima (12) rejected in field (res == 2, MP unchanged)
    write_wram3(pyboy, 0xD000 + 0x30 + 1, 12)
    res, _, _, _ = p3_cmd(pyboy, syms, 10, 0, 1, 2)
    assert res == 2 and read_wram3(pyboy, 0xD000 + 0x0C) == 20, "Ultima (12) should be rejected in field"

    # Out-of-bounds spell IDs (49, 255) safely rejected (res == 2, MP unchanged)
    for bad_id in (49, 255):
        write_wram3(pyboy, 0xD000 + 0x30 + 1, bad_id)
        res, _, _, _ = p3_cmd(pyboy, syms, 10, 0, 1, 2)
        assert res == 2 and read_wram3(pyboy, 0xD000 + 0x0C) == 20, f"Bad spell ID {bad_id} not rejected"
    print("  [PASS] Expanded 48-spell P3SpellTable: Basuna(40), Stona(42), Revive(47), Ultima(12) & OOB(49/255) guards verified")

    pyboy.stop()
    if os.path.exists(SAV_FILE):
        os.remove(SAV_FILE)
    print("P3 VERIFICATION PASS: Party, Inventory, Equipment, 16-Spell Magic, 3-Slot SRAM v2 & Menus verified!")


if __name__ == "__main__":
    main()
