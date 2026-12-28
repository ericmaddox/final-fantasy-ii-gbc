#!/usr/bin/env python3
"""
Phase P7 Verification: Complete Story Event Scripting (4 Black Knights Intro -> Emperor Final & Ending).
Verifies:
1. 4 Black Knights unwinnable intro battle (scripted defeat, NOT Game Over, BGM_BOSS) + screenshot.
2. Keyword & Key Item gating: Guard refuses without Wild Rose; Minwu refuses without Scott's Ring;
   Dreadnought refuses without Sunfire; Mysidia refuses without Crystal Rod; each accepted once earned.
3. Full NES Main Quest checkpoints & Guest Party Slot 3 swaps:
   Minwu (3) -> Josef (4) -> Gordon (5) -> Leila (6) -> Ricard (7) -> Leon (8), verified vs NES Bank 0 stats.
4. World State Flags: Dreadnought spawn/destroy, Cid Airship unlock, Cyclone spawn/clear, Fynn liberated.
5. Mid-quest SRAM v2 save/mutate/load: 1,008/1,008 byte-exact restoration of party + P7 story state.
6. Persistent 64-bit Chests: first open succeeds, revisit returns ALREADY_DONE (no duplicate key items).
7. Multi-phase Pandaemonium Emperor Final -> Ending (NES Track 27) -> clean return to Title Screen.
8. Captures all 5 screenshots:
   build/p7_black_knights.png, build/p7_dreadnought.png, build/p7_cyclone.png,
   build/p7_emperor_final.png, build/p7_ending.png.
"""

import os
from pyboy import PyBoy

NES_ROM = "Final Fantasy II (English v2.2b)[Restored v1.0d].nes"
GBC_ROM = "build/ff2gbc.gbc"
SYM_FILE = "build/ff2gbc.sym"
SAV_FILE = GBC_ROM + ".ram"

# WRAM Bank 3 P7 Story Addresses
P7_STAGE        = 0xD1F0
P7_FLAGS_LO     = 0xD1F1
P7_FLAGS_HI     = 0xD1F2
P7_WORLD_FLAGS  = 0xD1F3
P7_KEY_LO       = 0xD1F4
P7_KEY_HI       = 0xD1F5
P7_KW_LO        = 0xD1F6
P7_KW_HI        = 0xD1F7
P7_CHEST_BITS   = 0xD1F8
P7_BOSS_PHASE   = 0xD200
P7_GIGAS_STAGE  = 0xD202
P7_ACTIVE_GUEST = 0xD201

# P3 Party Slot 3 (Guest Slot) in WRAM3: $D000 + 3 * 64 = $D0C0
P3_SLOT3_BASE   = 0xD0C0
P3C_HP_LO       = 0x08
P3C_MAXHP_LO    = 0x0A

# Event IDs
EV_INTRO_BK     = 1
EV_HILDA_WR     = 2
EV_GUARD_RING   = 3
EV_MINWU_JOIN   = 4
EV_SEMITT_MYTH  = 5
EV_SNOW_BELL    = 6
EV_KASHUAN_SUN  = 7
EV_DREAD_SPAWN  = 8
EV_DREAD_DESTR  = 9
EV_DEIST_WYV    = 10
EV_MYSIDIA_ULT  = 11
EV_CYCLONE_SPWN = 12
EV_CYCLONE_EMP1 = 13
EV_PANDA_EMP2   = 14
EV_OPEN_CHEST   = 15

# Scene IDs
SCENE_BK_INTRO  = 0
SCENE_DREAD     = 1
SCENE_CYCLONE   = 2
SCENE_EMP_FINAL = 3
SCENE_ENDING    = 4

STATE_TITLE     = 0
STATE_OVERWORLD = 1
STATE_P7_SCENE  = 14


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


def p7_cmd(pyboy, syms, ev_id, a0=0, a1=0, a2=0):
    pyboy.memory[syms["wP7CmdArg0"]] = a0
    pyboy.memory[syms["wP7CmdArg1"]] = a1
    pyboy.memory[syms["wP7CmdArg2"]] = a2
    pyboy.memory[syms["wP7CmdReq"]] = ev_id
    for _ in range(4):
        pyboy.tick()
    return (
        pyboy.memory[syms["wP7CmdRes0"]],
        pyboy.memory[syms["wP7CmdRes1"]],
    )


def tap(pyboy, btn, hold=3, wait=8):
    pyboy.button_press(btn)
    for _ in range(hold):
        pyboy.tick()
    pyboy.button_release(btn)
    for _ in range(wait):
        pyboy.tick()


def show_scene(pyboy, syms, scene_id, png_path, exit_to_state=STATE_OVERWORLD):
    pyboy.memory[syms["wP7SceneId"]] = scene_id
    pyboy.memory[syms["wP7SceneNeedInit"]] = 1
    pyboy.memory[syms["wGameState"]] = STATE_P7_SCENE
    for _ in range(15):
        pyboy.tick()
    pyboy.screen.image.save(png_path)
    tap(pyboy, "a", hold=4, wait=12)
    state = pyboy.memory[syms["wGameState"]]
    assert state == exit_to_state, (
        f"Scene {scene_id} exit failed: expected state {exit_to_state}, got {state}"
    )


def nes_char_maxhp(b0, nes_char_id):
    # NES Bank 0 $8F80 + 128 * id; MaxHP is at offset +0x0A (16-bit LE)
    off = (0x8F80 - 0x8000) + nes_char_id * 128
    return b0[off + 0x0A] | (b0[off + 0x0B] << 8)


def main():
    if os.path.exists(SAV_FILE):
        os.remove(SAV_FILE)

    prg = open(NES_ROM, "rb").read()[16:]
    b0 = prg[0x0000:0x4000]
    syms = load_syms(SYM_FILE)

    pyboy = PyBoy(GBC_ROM, window="null", sound_emulated=False)
    pyboy.set_emulation_speed(0)
    for _ in range(180):
        pyboy.tick()
    pyboy.memory[syms["wDebugMode"]] = 1
    # Start New Game -> Naming (4 chars) -> Overworld
    tap(pyboy, "a", hold=4, wait=15)
    for _ in range(4):
        tap(pyboy, "start", hold=4, wait=15)
    assert pyboy.memory[syms["wGameState"]] == STATE_OVERWORLD, (
        f"Failed to enter Overworld, state={pyboy.memory[syms['wGameState']]}"
    )

    checkpoints_passed = 0
    total_checkpoints = 10

    # --- Checkpoint 1: 4 Black Knights Unwinnable Intro Battle ---
    res0, _ = p7_cmd(pyboy, syms, EV_INTRO_BK)
    assert res0 == 0, f"EV_INTRO_BK failed: {res0}"
    assert pyboy.memory[syms["wP4BattleResult"]] == 0, "Intro battle triggered Game Over!"
    assert read_wram3(pyboy, 0xD000 + P3C_HP_LO) == 1, "Firion should survive at 1 HP"
    assert read_wram3(pyboy, P7_FLAGS_LO) & 0x01, "Intro defeat flag not set"
    assert read_wram3(pyboy, P7_STAGE) == 1, "Stage should be 1 after intro"
    assert pyboy.memory[syms["wCurrentBGM"]] == 6, "Expected BGM_BOSS (6 -> NES Track 16)"
    show_scene(pyboy, syms, SCENE_BK_INTRO, "build/p7_black_knights.png", 9)  # Wakes in Altair Rebel HQ ($5E)!
    checkpoints_passed += 1
    print("[1/10] 4 Black Knights intro defeat (not Game Over) + build/p7_black_knights.png: PASS")

    # --- Checkpoint 2: Gate Check 1 (Wild Rose -> Scott's Ring -> Minwu Joins) ---
    # Refused without Wild Rose
    res0, _ = p7_cmd(pyboy, syms, EV_GUARD_RING)
    assert res0 == 1, f"Guard gate should refuse without Wild Rose, got {res0}"
    assert (read_wram3(pyboy, P7_KEY_LO) & 0x01) == 0, "Ring granted despite gate refusal"

    # Learn Wild Rose from Hilda
    res0, _ = p7_cmd(pyboy, syms, EV_HILDA_WR)
    assert res0 == 0
    assert read_wram3(pyboy, P7_KW_LO) & 0x01, "Wild Rose keyword not set"
    assert pyboy.memory[syms["wLearnedKeywords"]] & 0x01, "wLearnedKeywords not synced"

    # Minwu refused without Scott's Ring
    res0, _ = p7_cmd(pyboy, syms, EV_MINWU_JOIN)
    assert res0 == 1, f"Minwu gate should refuse without Scott's Ring, got {res0}"

    # Accepted with Wild Rose -> Scott's Ring -> Minwu joins Slot 3
    res0, _ = p7_cmd(pyboy, syms, EV_GUARD_RING)
    assert res0 == 0 and (read_wram3(pyboy, P7_KEY_LO) & 0x01), "Scott's Ring not granted"
    res0, _ = p7_cmd(pyboy, syms, EV_MINWU_JOIN)
    assert res0 == 0 and read_wram3(pyboy, P7_ACTIVE_GUEST) == 3, "Minwu did not join"
    slot3_maxhp = read_wram3(pyboy, P3_SLOT3_BASE + P3C_MAXHP_LO) | (
        read_wram3(pyboy, P3_SLOT3_BASE + P3C_MAXHP_LO + 1) << 8
    )
    assert slot3_maxhp == nes_char_maxhp(b0, 3), (
        f"Minwu MaxHP mismatch: got {slot3_maxhp}, NES={nes_char_maxhp(b0, 3)}"
    )
    checkpoints_passed += 1
    print(f"[2/10] Gate 1 (Wild Rose / Scott's Ring) + Minwu joins Slot 3 (MaxHP={slot3_maxhp}): PASS")

    # --- Checkpoint 3: Semitt Falls Mythril (Minwu -> Josef) & Snow Cavern (Josef -> Gordon) ---
    res0, _ = p7_cmd(pyboy, syms, EV_SEMITT_MYTH)
    assert res0 == 0 and (read_wram3(pyboy, P7_KEY_LO) & 0x02), "Mythril not obtained"
    assert read_wram3(pyboy, P7_ACTIVE_GUEST) == 4, "Josef did not replace Minwu"
    josef_maxhp = read_wram3(pyboy, P3_SLOT3_BASE + P3C_MAXHP_LO) | (
        read_wram3(pyboy, P3_SLOT3_BASE + P3C_MAXHP_LO + 1) << 8
    )
    assert josef_maxhp == nes_char_maxhp(b0, 4), f"Josef MaxHP mismatch: {josef_maxhp}"

    res0, _ = p7_cmd(pyboy, syms, EV_SNOW_BELL)
    assert res0 == 0 and (read_wram3(pyboy, P7_KEY_LO) & 0x08), "Goddess's Bell not obtained"
    assert read_wram3(pyboy, P7_ACTIVE_GUEST) == 5, "Gordon did not replace Josef"
    gordon_maxhp = read_wram3(pyboy, P3_SLOT3_BASE + P3C_MAXHP_LO) | (
        read_wram3(pyboy, P3_SLOT3_BASE + P3C_MAXHP_LO + 1) << 8
    )
    assert gordon_maxhp == nes_char_maxhp(b0, 5), f"Gordon MaxHP mismatch: {gordon_maxhp}"
    checkpoints_passed += 1
    print(f"[3/10] Semitt Falls (Josef HP={josef_maxhp}) -> Snow Cavern (Gordon HP={gordon_maxhp}): PASS")

    # --- Checkpoint 4: Gate Check 2 (Sunfire & Dreadnought Spawn/Destroy, Gordon -> Leila) ---
    res0, _ = p7_cmd(pyboy, syms, EV_DREAD_DESTR)
    assert res0 == 1, f"Dreadnought gate should refuse without Sunfire, got {res0}"

    res0, _ = p7_cmd(pyboy, syms, EV_KASHUAN_SUN)
    assert res0 == 0 and (read_wram3(pyboy, P7_KEY_LO) & 0x20), "Sunfire not obtained"

    res0, _ = p7_cmd(pyboy, syms, EV_DREAD_SPAWN)
    assert res0 == 0 and (read_wram3(pyboy, P7_WORLD_FLAGS) & 0x01), "Dreadnought world flag not set"
    assert pyboy.memory[syms["wCurrentBGM"]] == (0x80 | 25), "Expected NES Track 25 (Dreadnought)"

    res0, _ = p7_cmd(pyboy, syms, EV_DREAD_DESTR)
    assert res0 == 0
    assert (read_wram3(pyboy, P7_WORLD_FLAGS) & 0x01) == 0, "Dreadnought world flag not cleared"
    assert read_wram3(pyboy, P7_FLAGS_HI) & 0x01, "Dreadnought destroyed flag not set"
    assert read_wram3(pyboy, P7_ACTIVE_GUEST) == 6, "Leila did not replace Gordon"
    leila_maxhp = read_wram3(pyboy, P3_SLOT3_BASE + P3C_MAXHP_LO) | (
        read_wram3(pyboy, P3_SLOT3_BASE + P3C_MAXHP_LO + 1) << 8
    )
    assert leila_maxhp == nes_char_maxhp(b0, 6), f"Leila MaxHP mismatch: {leila_maxhp}"
    show_scene(pyboy, syms, SCENE_DREAD, "build/p7_dreadnought.png", STATE_OVERWORLD)
    checkpoints_passed += 1
    print(f"[4/10] Gate 2 (Sunfire) + Dreadnought spawn/destroy (Leila HP={leila_maxhp}) + build/p7_dreadnought.png: PASS")

    # --- Checkpoint 5: Mid-Quest SRAM v2 Save/Mutate/Load (1,008/1,008 Byte-Exact) ---
    snap_before = read_wram3(pyboy, 0xD000, 1008)
    r0, _, _, _ = p3_cmd(pyboy, syms, 11, 0)  # Save Slot 0
    assert r0 == 0, f"SRAM v2 save Slot 0 failed: {r0}"
    # Mutate P7 story state + guest slot
    for addr in range(P7_STAGE, P7_ACTIVE_GUEST + 1):
        write_wram3(pyboy, addr, 0xAA)
    write_wram3(pyboy, P3_SLOT3_BASE + P3C_MAXHP_LO, 0x00)
    r0, _, _, _ = p3_cmd(pyboy, syms, 12, 0)  # Load Slot 0
    assert r0 == 0, f"SRAM v2 load Slot 0 failed: {r0}"
    snap_after = read_wram3(pyboy, 0xD000, 1008)
    matched_bytes = sum(1 for a, b in zip(snap_before, snap_after) if a == b)
    assert matched_bytes == 1008, f"Mid-quest SRAM restore mismatch: {matched_bytes}/1008"
    checkpoints_passed += 1
    print(f"[5/10] Mid-quest SRAM v2 save/mutate/load: {matched_bytes}/1008 bytes identical: PASS")

    # Verify P7_GIGAS_STAGE ($D202) load clamp: 0/1/2/3 preserved (3=cleared), 4/$FF reset to 0
    for raw_val, expected in ((0, 0), (1, 1), (2, 2), (3, 3), (4, 0), (0xFF, 0)):
        write_wram3(pyboy, P7_GIGAS_STAGE, raw_val)
        r0, _, _, _ = p3_cmd(pyboy, syms, 11, 0)
        assert r0 == 0, f"SRAM v2 save Slot 0 failed for gigas_stage={raw_val:#x}: {r0}"
        write_wram3(pyboy, P7_GIGAS_STAGE, 0x55)
        r0, _, _, _ = p3_cmd(pyboy, syms, 12, 0)
        assert r0 == 0, f"SRAM v2 load Slot 0 failed for gigas_stage={raw_val:#x}: {r0}"
        got = read_wram3(pyboy, P7_GIGAS_STAGE)
        assert got == expected, f"P7_GIGAS_STAGE load clamp failed for {raw_val:#x}: got {got:#x}, expected {expected:#x}"
    print("  [5b] P7_GIGAS_STAGE load clamp (0/1/2/3 intact, 4/$FF -> 0): PASS")

    # --- Checkpoint 6: Persistent Chests (No Duplicate Key Items) ---
    res0, _ = p7_cmd(pyboy, syms, EV_OPEN_CHEST, a0=12, a1=0x10)  # Chest 12 -> Torch bit
    assert res0 == 0, f"First chest open failed: {res0}"
    assert read_wram3(pyboy, P7_KEY_LO) & 0x10, "Chest key item bit not granted"
    assert read_wram3(pyboy, P7_CHEST_BITS + 1) & (1 << 4), "Chest bit 12 not set"
    res0, _ = p7_cmd(pyboy, syms, EV_OPEN_CHEST, a0=12, a1=0x10)  # Revisit!
    assert res0 == 2, f"Duplicate chest open should return 2 (ALREADY_DONE), got {res0}"
    checkpoints_passed += 1
    print("[6/10] Persistent chest #12 first open=OK, revisit=ALREADY_DONE (no duplicate): PASS")

    # --- Checkpoint 7: Deist Wyvern (Leila -> Ricard) & Mysidia Ultima Gate + Airship Unlock ---
    res0, _ = p7_cmd(pyboy, syms, EV_MYSIDIA_ULT)
    assert res0 == 1, f"Mysidia gate should refuse without Crystal Rod, got {res0}"

    res0, _ = p7_cmd(pyboy, syms, EV_DEIST_WYV)
    assert res0 == 0 and (read_wram3(pyboy, P7_KEY_LO) & 0xC0) == 0xC0, "Wyvern/Crystal Rod not set"
    assert read_wram3(pyboy, P7_ACTIVE_GUEST) == 7, "Ricard did not replace Leila"
    ricard_maxhp = read_wram3(pyboy, P3_SLOT3_BASE + P3C_MAXHP_LO) | (
        read_wram3(pyboy, P3_SLOT3_BASE + P3C_MAXHP_LO + 1) << 8
    )
    assert ricard_maxhp == nes_char_maxhp(b0, 7), f"Ricard MaxHP mismatch: {ricard_maxhp}"

    res0, _ = p7_cmd(pyboy, syms, EV_MYSIDIA_ULT)
    assert res0 == 0
    assert read_wram3(pyboy, P7_KEY_HI) & 0x01, "Ultima Tome not obtained"
    assert read_wram3(pyboy, P7_WORLD_FLAGS) & 0x04, "Cid Airship unlock flag not set"
    checkpoints_passed += 1
    print(f"[7/10] Deist (Ricard HP={ricard_maxhp}) + Mysidia Ultima (gated) + Cid Airship unlock: PASS")

    # --- Checkpoint 8: Cyclone Spawn/Clear & Emperor 1 (Ricard -> Leon) ---
    res0, _ = p7_cmd(pyboy, syms, EV_CYCLONE_SPWN)
    assert res0 == 0 and (read_wram3(pyboy, P7_WORLD_FLAGS) & 0x02), "Cyclone world flag not set"
    assert pyboy.memory[syms["wCurrentBGM"]] == (0x80 | 26), "Expected NES Track 26 (Emperor)"

    res0, _ = p7_cmd(pyboy, syms, EV_CYCLONE_EMP1)
    assert res0 == 0
    assert (read_wram3(pyboy, P7_WORLD_FLAGS) & 0x02) == 0, "Cyclone world flag not cleared"
    assert read_wram3(pyboy, P7_WORLD_FLAGS) & 0x08, "Fynn liberated flag not set"
    assert read_wram3(pyboy, P7_BOSS_PHASE) == 1, "Boss phase 1 not recorded"
    assert read_wram3(pyboy, P7_ACTIVE_GUEST) == 8, "Leon did not join Slot 3"
    leon_maxhp = read_wram3(pyboy, P3_SLOT3_BASE + P3C_MAXHP_LO) | (
        read_wram3(pyboy, P3_SLOT3_BASE + P3C_MAXHP_LO + 1) << 8
    )
    assert leon_maxhp == nes_char_maxhp(b0, 8), f"Leon MaxHP mismatch: {leon_maxhp}"
    show_scene(pyboy, syms, SCENE_CYCLONE, "build/p7_cyclone.png", STATE_OVERWORLD)
    checkpoints_passed += 1
    print(f"[8/10] Cyclone cleared + Fynn liberated + Leon joins (HP={leon_maxhp}) + build/p7_cyclone.png: PASS")

    # --- Checkpoint 9: Pandaemonium Emperor Final Battle (Multi-Phase) ---
    show_scene(pyboy, syms, SCENE_EMP_FINAL, "build/p7_emperor_final.png", STATE_OVERWORLD)
    res0, _ = p7_cmd(pyboy, syms, EV_PANDA_EMP2)
    assert res0 == 0
    assert read_wram3(pyboy, P7_BOSS_PHASE) == 2, "Multi-phase Emperor final phase 2 not reached"
    assert (read_wram3(pyboy, P7_FLAGS_HI) & 0xC0) == 0xC0, "Emperor Final / Ending flags not set"
    assert read_wram3(pyboy, P7_STAGE) == 11, "Final stage 11 not reached"
    assert pyboy.memory[syms["wCurrentBGM"]] == 13, "Expected BGM_ENDING (13 -> NES Track 27)"
    checkpoints_passed += 1
    print("[9/10] Pandaemonium Emperor Final (multi-phase) + build/p7_emperor_final.png: PASS")

    # --- Checkpoint 10: Full Ending & Credits -> Clean Return to Title Screen ---
    show_scene(pyboy, syms, SCENE_ENDING, "build/p7_ending.png", STATE_TITLE)
    checkpoints_passed += 1
    print("[10/10] Full Ending & Credits -> Title Screen + build/p7_ending.png: PASS")

    pyboy.stop()
    if os.path.exists(SAV_FILE):
        os.remove(SAV_FILE)
    print(f"P7 ALL CHECKS PASSED! ({checkpoints_passed}/{total_checkpoints} checkpoints, 5/5 screenshots)")


if __name__ == "__main__":
    main()
