#!/usr/bin/env python3
"""
NES-Exact Turn Order, Battle Initiation & Flee Differential Check.
Compares build/ff2gbc.gbc against exact rules disassembled from the pinned NES ROM
(PRG CRC32 42095c30):
  - Initiation roll: Bank 11 $983D-$986E + $8A20 (128B ambush threshold) + $8620 bit 3 ($7B4B no-run)
  - Turn order roll: Bank 12 $A5AF-$A62B (rand(1..40) + AGI mod 256, descending sort)
  - Turn skipping:   Bank 12 $A666-$A790 + $AB78 (ambush/preemptive cleared after round 1, KO/status skip)
  - Flee formula:    Bank 12 $A7B3-$A7CC (no-run -> fail, preemptive -> auto-flee, else rand(0..100) < AGI)
"""

import os
from pyboy import PyBoy
from verify_p4 import load_syms, p3_cmd, p4_cmd, next_rng, find_seed_for, write_wram3

GBC_ROM = "build/ff2gbc.gbc"
SYM_FILE = "build/ff2gbc.sym"
NES_ROM = "Final Fantasy II (English v2.2b)[Restored v1.0d].nes"
P3_PARTY_BASE = 0xD000
P3C_SIZE = 64
P3C_STATUS = 0x01
P3C_HP_LO = 0x08
P3C_HP_HI = 0x09
P3C_AGI = 0x11


def rand_inclusive(seed, max_val):
    s = next_rng(seed)
    if max_val == 0xFF:
        return s, s
    return s % (max_val + 1), s


def ref_roll_turn_order(seed, party_agi, enemy_agi):
    s = seed
    inits = []
    for c in range(12):
        r, s = rand_inclusive(s, 39)
        roll = r + 1
        agi = party_agi[c] if c < 4 else enemy_agi[c - 4]
        inits.append((roll + agi) & 0xFF)
    order = sorted(range(12), key=lambda c: (-inits[c], c))
    return order, inits, s


def ref_roll_initiation(seed, ambush_rate, leader_agi):
    r1, s = rand_inclusive(seed, 99)
    ambush = 1 if r1 < ambush_rate else 0
    r2, s = rand_inclusive(s, 99)
    preempt = 1 if r2 < leader_agi else 0
    init_type = 0 if ambush == preempt else ((preempt << 1) | ambush)
    return init_type, ambush, preempt, s


def main():
    syms = load_syms(SYM_FILE)
    pb = PyBoy(GBC_ROM, window="null", sound_emulated=False)
    pb.set_emulation_speed(0)
    for _ in range(180):
        pb.tick()

    p3_cmd(pb, syms, 1)  # clean party
    p4_cmd(pb, syms, 1, 1)  # formation 1 (8 enemies)

    # 1. Exact ROM table check (if pinned NES ROM is present)
    if os.path.exists(NES_ROM):
        prg = open(NES_ROM, "rb").read()[16:]
        b11 = prg[11 * 0x4000 : 12 * 0x4000]
        exp_amb = b11[0x0A20:0x0AA0]
        exp_nr = bytes(1 if (b11[0x0620 + f * 8] & 0x08) else 0 for f in range(128))
        got_amb = open("build/assets/p4_nes_ambush_rate.bin", "rb").read()
        got_nr = open("build/assets/p4_nes_form_norun.bin", "rb").read()
        assert got_amb == exp_amb, "p4_nes_ambush_rate.bin mismatch vs Bank 11 $8A20"
        assert got_nr == exp_nr, "p4_nes_form_norun.bin mismatch vs Bank 11 $8620 bit 3"
        print("  [PASS] 1. Extracted Bank 11 ambush (128B) and no-run (128B) tables match pinned ROM byte-for-byte")
    else:
        print("  [SKIP] 1. Pinned NES ROM absent; skipping raw bin compare")

    # 2. Fixed-seed differential turn order checks (multiple AGI spreads & seeds)
    for seed, p_agi, e_agi, label in [
        (0x11, [10, 20, 5, 15], [1, 2, 3, 4, 5, 6, 7, 8], "mixed"),
        (0x42, [50, 40, 30, 20], [1, 1, 1, 1, 1, 1, 1, 1], "fast_party"),
        (0x77, [1, 1, 1, 1], [60, 55, 50, 45, 40, 35, 30, 25], "fast_enemy"),
        (0xA5, [10, 10, 10, 10], [10, 10, 10, 10, 10, 10, 10, 10], "all_ties"),
    ]:
        for c in range(4):
            write_wram3(pb, P3_PARTY_BASE + c * P3C_SIZE + P3C_AGI, p_agi[c])
        for e in range(8):
            pb.memory[syms["wP4Enemies"] + e * 16 + 11] = e_agi[e]
        pb.memory[syms["wP4RngSeed"]] = seed
        r0, r1, r2, _ = p4_cmd(pb, syms, 10)
        got_order = [pb.memory[syms["wP4TurnOrder"] + i] for i in range(12)]
        got_init = [pb.memory[syms["wP4TurnInit"] + i] for i in range(12)]
        exp_order, exp_init, _ = ref_roll_turn_order(seed, p_agi, e_agi)
        assert got_init == exp_init, f"{label}: init mismatch got={got_init} exp={exp_init}"
        assert got_order == exp_order, f"{label}: order mismatch got={got_order} exp={exp_order}"
        assert r0 == exp_order[0] and r1 == exp_init[exp_order[0]], f"{label}: return mismatch"
    print("  [PASS] 2. Fixed-seed turn order matches NES Bank 12 $A5AF-$A62B exactly (4 AGI spreads incl. ties)")

    # 3. Battle initiation: all 3 types + cancel-out (both=1 -> 0) + no-run flag
    p3_cmd(pb, syms, 1)  # Firion AGI=10
    write_wram3(pb, P3_PARTY_BASE + P3C_AGI, 30)  # easier to trigger preempt + cancel-out
    # enc 0 has ambush_rate=36, no_run=1; enc 32 is runnable (no_run=0)
    amb_32 = open("build/assets/p4_nes_ambush_rate.bin", "rb").read()[32]
    seen_types = {}
    for seed in range(256):
        exp_t, amb, pre, _ = ref_roll_initiation(seed, amb_32, 30)
        pb.memory[syms["wP4RngSeed"]] = seed
        r0, r1, r2, _ = p4_cmd(pb, syms, 12, 32)
        assert r0 == exp_t, f"seed {seed}: init_type got={r0} exp={exp_t}"
        assert r1 == 0, f"enc 32 should be runnable (no_run=0), got {r1}"
        assert r2 == ((pre << 1) | amb), f"seed {seed}: raw flags mismatch"
        seen_types[(amb, pre)] = seed
    assert set(seen_types.keys()) == {(0, 0), (1, 0), (0, 1), (1, 1)}, f"Missing cases: {seen_types.keys()}"
    # Also verify enc 0 has no_run=1
    pb.memory[syms["wP4RngSeed"]] = 0x10
    _, r1, _, _ = p4_cmd(pb, syms, 12, 0)
    assert r1 == 1, f"enc 0 should be no_run=1 per Bank 11 $8620 bit 3, got {r1}"
    # Rate check across all 256 seeds (ambush_rate=40%, preempt_rate=30%)
    counts = {0: 0, 1: 0, 2: 0}
    for seed in range(256):
        pb.memory[syms["wP4RngSeed"]] = seed
        t, _, _, _ = p4_cmd(pb, syms, 12, 32)
        counts[t] += 1
    p_a, p_p = amb_32 / 100.0, 0.30
    exp_1 = p_a * (1 - p_p)
    exp_2 = (1 - p_a) * p_p
    exp_0 = 1 - exp_1 - exp_2
    assert abs(counts[1] / 256 - exp_1) < 0.08, f"Ambush rate out of tolerance: {counts[1]}/256 vs {exp_1:.3f}"
    assert abs(counts[2] / 256 - exp_2) < 0.08, f"Preempt rate out of tolerance: {counts[2]}/256 vs {exp_2:.3f}"
    assert abs(counts[0] / 256 - exp_0) < 0.08, f"Normal rate out of tolerance: {counts[0]}/256 vs {exp_0:.3f}"
    print(f"  [PASS] 3. Battle initiation matches Bank 11 $983D-$986E across 256/256 seeds (enc32 amb={amb_32}%, normal={counts[0]}, ambush={counts[1]}, preempt={counts[2]})")

    # 4. Turn skipping per initiation type + round 2 clearing + KO/status skipping
    p3_cmd(pb, syms, 1)
    p4_cmd(pb, syms, 1, 0)  # 2 enemies (slots 4, 5), 4 party slots (0..3)
    pb.memory[syms["wP4RngSeed"]] = 0x22
    p4_cmd(pb, syms, 10)
    # Force ambush (1): ONLY enemies (4, 5) should act in round 1; round 2 clears wP4InitType=0
    pb.memory[syms["wP4InitType"]] = 1
    pb.memory[syms["wP4TurnIdx"]] = 0
    pb.memory[syms["wP4RoundNum"]] = 1
    r1_actors = []
    while True:
        c, _, _, _ = p4_cmd(pb, syms, 11)
        if c == 0xFF:
            break
        r1_actors.append(c)
    assert all(c in (4, 5) for c in r1_actors) and len(r1_actors) == 2, f"Ambush R1 actors wrong: {r1_actors}"
    assert pb.memory[syms["wP4InitType"]] == 0, "wP4InitType not cleared after round 1!"
    assert pb.memory[syms["wP4RoundNum"]] == 2, "wP4RoundNum not incremented!"

    # Force preemptive (2): ONLY party (0..3) should act in round 1
    pb.memory[syms["wP4InitType"]] = 2
    pb.memory[syms["wP4TurnIdx"]] = 0
    pb.memory[syms["wP4RoundNum"]] = 1
    r1_actors = []
    while True:
        c, _, _, _ = p4_cmd(pb, syms, 11)
        if c == 0xFF:
            break
        r1_actors.append(c)
    assert sorted(r1_actors) == [0, 1, 2, 3], f"Preemptive R1 actors wrong: {r1_actors}"
    assert pb.memory[syms["wP4InitType"]] == 0, "wP4InitType not cleared after preemptive R1!"

    # Death-before-turn & status skipping: KO char 1, Sleep char 2, kill enemy 0 (slot 4)
    write_wram3(pb, P3_PARTY_BASE + 1 * P3C_SIZE + P3C_HP_LO, 0)
    write_wram3(pb, P3_PARTY_BASE + 1 * P3C_SIZE + P3C_HP_HI, 0)
    write_wram3(pb, P3_PARTY_BASE + 2 * P3C_SIZE + P3C_STATUS, 0x10)  # STAT_SLEEP
    pb.memory[syms["wP4Enemies"] + 0 * 16 + 1] = 0
    pb.memory[syms["wP4Enemies"] + 0 * 16 + 2] = 0
    pb.memory[syms["wP4TurnIdx"]] = 0
    r2_actors = []
    while True:
        c, _, _, _ = p4_cmd(pb, syms, 11)
        if c == 0xFF:
            break
        r2_actors.append(c)
    assert sorted(r2_actors) == [0, 3, 5], f"KO/status/dead-enemy skip wrong: {r2_actors}"
    print("  [PASS] 4. Turn skipping verified: ambush (enemies only), preemptive (party only), R2 clears flag, KO/Sleep/dead skipped")

    # 5. Exact NES Bank 12 $A7B3-$A7CC flee formula
    p3_cmd(pb, syms, 1)  # Firion AGI=10
    p4_cmd(pb, syms, 1, 0)
    pb.memory[syms["wP4InitType"]] = 0
    pb.memory[syms["wP4NoRun"]] = 0
    # Repro case: rng=32, AGI=10 -> MUST FAIL (0)
    pb.memory[syms["wP4RngSeed"]] = find_seed_for(lambda s: next_rng(s) == 32)
    fled, _, _, _ = p4_cmd(pb, syms, 6, 0)
    assert fled == 0, f"Flee repro case rng=32 AGI=10 should fail, got {fled}"
    # Threshold pass: rng % 101 == 9 (< 10) -> MUST SUCCEED (1)
    pb.memory[syms["wP4RngSeed"]] = find_seed_for(lambda s: (next_rng(s) % 101) == 9)
    fled, _, _, _ = p4_cmd(pb, syms, 6, 0)
    assert fled == 1 and pb.memory[syms["wP4BattleResult"]] == 2
    # Threshold fail: rng % 101 == 10 (>= 10) -> MUST FAIL (0)
    pb.memory[syms["wP4BattleResult"]] = 0
    pb.memory[syms["wP4RngSeed"]] = find_seed_for(lambda s: (next_rng(s) % 101) == 10)
    fled, _, _, _ = p4_cmd(pb, syms, 6, 0)
    assert fled == 0 and pb.memory[syms["wP4BattleResult"]] == 0
    # Preemptive auto-flee (even when rng=99 >= 10)
    pb.memory[syms["wP4InitType"]] = 2
    pb.memory[syms["wP4RngSeed"]] = find_seed_for(lambda s: (next_rng(s) % 101) == 99)
    fled, _, _, _ = p4_cmd(pb, syms, 6, 0)
    assert fled == 1 and pb.memory[syms["wP4BattleResult"]] == 2
    # No-run blocks even preemptive!
    pb.memory[syms["wP4BattleResult"]] = 0
    pb.memory[syms["wP4NoRun"]] = 1
    fled, _, _, _ = p4_cmd(pb, syms, 6, 0)
    assert fled == 0 and pb.memory[syms["wP4BattleResult"]] == 0
    print("  [PASS] 5. NES Bank 12 $A7B3-$A7CC flee verified (rng=32 fails, 9 succeeds, 10 fails, preemptive auto-flee, no-run overrides)")

    pb.stop(save=False)
    print("ALL NES TURN ORDER & INITIATION CHECKS PASSED!")


if __name__ == "__main__":
    main()
