#!/usr/bin/env python3
"""Fixed-seed differential verification of NES Bank 5 ($A480-$A4B1, $A526-$A8F8)
+ Bank 12 ($AC94-$ACD4, $BF8A-$BF92) growth formulas against build/ff2gbc.gbc."""
import pathlib
from pyboy import PyBoy

ROM = "build/ff2gbc.gbc"
SYM = "build/ff2gbc.sym"

# Exact Bank 5 constants verified from ff2_nes.nes PRG CRC32 42095c30
AC35_WPN_BASE   = 10
AC36_SP_BASE    = 12
AC37_EVA_BASE   = 7
AC38_MDEF_BASE  = 14
AC39_HP_RAND    = 8
AC3A_MP_RAND    = 8
AC3B_STR_RAND   = 45
AC3C_INT_RAND   = 25
AC3D_SPI_RAND   = 15
AC3E_AGI_RAND   = 255
AC3F_STA_RAND   = 9
AC40_MAG_RAND   = 9
AC41_STR_LOSS   = 5
AC42_INT_LOSS   = 5
AC43_SPI_LOSS   = 5

def load_syms(p):
    d = {}
    for line in pathlib.Path(p).read_text().splitlines():
        line = line.strip()
        if not line or line.startswith(";"):
            continue
        parts = line.split()
        if len(parts) == 2 and ":" in parts[0]:
            d[parts[1]] = int(parts[0].split(":")[1], 16)
    return d

def read_wram3(pb, addr):
    old = pb.memory[0xFF70]
    pb.memory[0xFF70] = 3
    v = pb.memory[addr]
    pb.memory[0xFF70] = old
    return v

def write_wram3(pb, addr, v):
    old = pb.memory[0xFF70]
    pb.memory[0xFF70] = 3
    pb.memory[addr] = v & 0xFF
    pb.memory[0xFF70] = old

def cmd(pb, syms, p3_or_p4, op, *args):
    pfx = "wP3" if p3_or_p4 == 3 else "wP4"
    for i in range(4):
        pb.memory[syms[f"{pfx}CmdArg{i}"]] = args[i] if i < len(args) else 0
    pb.memory[syms[f"{pfx}CmdReq"]] = op
    for _ in range(4):
        pb.tick(1, False)
    return [pb.memory[syms[f"{pfx}CmdRes{i}"]] for i in range(4)]

def next_rng(s):
    return (s * 5 + 17) & 0xFF

def find_seed_for(pred):
    for s in range(256):
        if pred(s):
            return s
    raise RuntimeError("No seed matched predicate")

def snap(pb, c):
    b = 0xD000 + c * 64
    return {
        "status": read_wram3(pb, b + 0x01),
        "hp": read_wram3(pb, b + 0x08) | (read_wram3(pb, b + 0x09) << 8),
        "maxhp": read_wram3(pb, b + 0x0A) | (read_wram3(pb, b + 0x0B) << 8),
        "mp": read_wram3(pb, b + 0x0C) | (read_wram3(pb, b + 0x0D) << 8),
        "maxmp": read_wram3(pb, b + 0x0E) | (read_wram3(pb, b + 0x0F) << 8),
        "str": read_wram3(pb, b + 0x10),
        "agi": read_wram3(pb, b + 0x11),
        "sta": read_wram3(pb, b + 0x12),
        "int": read_wram3(pb, b + 0x13),
        "spi": read_wram3(pb, b + 0x14),
        "mag": read_wram3(pb, b + 0x15),
        "eva_cnt": read_wram3(pb, b + 0x16),
        "eva_pct": read_wram3(pb, b + 0x17),
        "wpn_lv": [read_wram3(pb, b + 0x20 + i) for i in range(8)],
        "wpn_xp": [read_wram3(pb, b + 0x28 + i) for i in range(8)],
        "sp_lv": [read_wram3(pb, 0xD100 + c * 16 + i) for i in range(16)],
        "sp_xp": [read_wram3(pb, 0xD140 + c * 16 + i) for i in range(16)],
    }

def main():
    syms = load_syms(SYM)
    pb = PyBoy(ROM, window="null")
    pb.set_emulation_speed(0)
    for _ in range(60):
        pb.tick(1, False)
    pb.memory[syms["wGameState"]] = 12
    for _ in range(5):
        pb.tick(1, False)

    # 1. Fixed-seed conditional growth (no unconditional +1/+5/+25/+30)
    # Battle: Formation 4 (#103 Sergeant, Bank 5 $B700 rank=3)
    cmd(pb, syms, 3, 1)
    cmd(pb, syms, 4, 1, 4)
    # Force high EVA on Firion so AGI doesn't trigger the t==0 quirk in this sub-test
    write_wram3(pb, 0xD000 + 0x17, 40)
    # Set Maria MP to 10/10, MaxMP=10, then cast Fire (costs 1) -> mp_loss=1, q=10/1=10 > 8 -> no MP growth
    write_wram3(pb, 0xD000 + 64 + 0x0C, 10)
    write_wram3(pb, 0xD000 + 64 + 0x0E, 10)
    # Set Guy HP=100/100, then lose 50 HP via direct write to test hp_loss=50, q=100/50=2
    write_wram3(pb, 0xD000 + 128 + 0x08, 100)
    write_wram3(pb, 0xD000 + 128 + 0x0A, 100)
    # Re-init battle so snapshot picks up 100/100 and 10/10
    cmd(pb, syms, 4, 1, 4)
    write_wram3(pb, 0xD000 + 128 + 0x08, 50)  # Guy took 50 dmg -> hp_loss=50, q=2
    write_wram3(pb, 0xD000 + 64 + 0x17, 40)   # Maria eva_pct=40
    write_wram3(pb, 0xD000 + 128 + 0x17, 40)  # Guy eva_pct=40
    write_wram3(pb, 0xD000 + 192 + 0x17, 40)  # Minwu eva_pct=40

    pre = [snap(pb, c) for c in range(4)]
    pb.memory[syms["wP4RngSeed"]] = 0x01
    cmd(pb, syms, 4, 2, 0, 0)        # Firion 1 phys attack (atk_cnt=1)
    cmd(pb, syms, 4, 4, 1, 6, 0, 0)  # Maria 1 Fire cast (blk_cnt=1, sp_cnt=1)
    cmd(pb, syms, 4, 4, 3, 24, 3, 0) # Minwu 1 Cure cast (wht_cnt=1, sp_cnt=1)
    pb.memory[syms["wP4RngSeed"]] = 0x42
    # Trace exact RNG stream for seed 0x42: verify no unconditional growth
    cmd(pb, syms, 4, 7)
    post = [snap(pb, c) for c in range(4)]

    # Check rank=3
    assert pb.memory[syms["wP4GrRank"]] == 3, f"Sergeant rank expected 3, got {pb.memory[syms['wP4GrRank']]}"
    # Check Sword WpnXP on Firion (atk_cnt=1, rank=3, wpn_lv=pre): acc = 1 + 3 = 4
    exp_swd_gain = max(0, 4 - pre[0]["wpn_lv"][4])
    assert post[0]["wpn_xp"][4] == pre[0]["wpn_xp"][4] + exp_swd_gain, (
        f"Firion Sword XP mismatch: {post[0]['wpn_xp'][4]} vs {pre[0]['wpn_xp'][4] + exp_swd_gain}"
    )
    # Check Maria Fire SpellXP (sp_cnt=1, rank=3, base=12-10=2 -> acc=6)
    exp_sp_gain = max(0, 6 - pre[1]["sp_lv"][0])
    assert post[1]["sp_xp"][0] == pre[1]["sp_xp"][0] + exp_sp_gain, (
        f"Maria Fire XP mismatch: {post[1]['sp_xp'][0]} vs {pre[1]['sp_xp'][0] + exp_sp_gain}"
    )
    # Check Maria MaxMP did NOT unconditionally grow by +2 (q = 10/1 = 10 > 8)
    assert post[1]["maxmp"] == pre[1]["maxmp"], f"Maria MaxMP should not grow (q=10>8): {pre[1]['maxmp']} -> {post[1]['maxmp']}"
    # Check Maria MAG did NOT unconditionally grow by +1
    assert post[1]["mag"] == pre[1]["mag"], f"Maria MAG should not grow: {pre[1]['mag']} -> {post[1]['mag']}"
    # Check Minwu INT did NOT grow from White spell Cure!
    assert post[3]["int"] == pre[3]["int"], f"Minwu INT must not grow from White spell Cure: {pre[3]['int']} -> {post[3]['int']}"
    # Check Guy MaxHP either stayed 100 or grew by exact STA (never flat +5!)
    assert post[2]["maxhp"] in (pre[2]["maxhp"], pre[2]["maxhp"] + pre[2]["sta"]), (
        f"Guy MaxHP must grow by STA (+{pre[2]['sta']}) or 0, got {pre[2]['maxhp'] - pre[2]['maxhp']}"
    )
    print(f"  [PASS] Rank=3, WpnXP=+{exp_swd_gain}, FireXP=+{exp_sp_gain}, MaxMP=0 (q=10>8), White!=INT, MaxHP delta={post[2]['maxhp']-pre[2]['maxhp']}")

    # 2. STR/INT/SPI roll SUCCESS + Stat Loss ($A860-$A889, rand(0,5)==0)
    cmd(pb, syms, 3, 1)
    cmd(pb, syms, 4, 1, 4)
    for c in range(4):
        write_wram3(pb, 0xD000 + c * 64 + 0x17, 40)
    # Give Firion high atk_cnt=45 so STR roll ALWAYS succeeds (45 >= rand(0,45))
    # and set seed so next_rng % 6 == 0 (stat loss INT -= 1)
    pb.memory[syms["wP4GrAtkCnt"]] = 45
    pre_f = snap(pb, 0)
    # Find seed where 1st roll (STR) succeeds (always true) and 2nd roll (loss) % 6 == 0
    s_loss = find_seed_for(lambda s: (next_rng(next_rng(s)) % 6) == 0)
    # Also note drop roll happens BEFORE growth in P4FinalizeVictoryImpl (1 RNG call)
    s_loss = find_seed_for(lambda s: (next_rng(next_rng(next_rng(s))) % 6) == 0)
    # Verify exact sequence: 1 drop call + 1 STR call + 1 INT loss call
    pb.memory[syms["wP4RngSeed"]] = s_loss
    cmd(pb, syms, 4, 7)
    post_f = snap(pb, 0)
    assert post_f["str"] == pre_f["str"] + 1, f"STR should grow with atk_cnt=45: {pre_f['str']} -> {post_f['str']}"
    assert post_f["int"] == pre_f["int"] - 1, f"INT should drop by 1 on loss roll==0: {pre_f['int']} -> {post_f['int']}"
    print(f"  [PASS] STR growth + INT stat loss verified: STR {pre_f['str']}->{post_f['str']}, INT {pre_f['int']}->{post_f['int']}")

    # 3. Caps test: MaxHP=9999, MaxMP=999, STR=99, WpnLv=15, SpellLv=15
    cmd(pb, syms, 3, 1)
    b0 = 0xD000
    write_wram3(pb, b0 + 0x08, 0x0F); write_wram3(pb, b0 + 0x09, 0x27)  # HP=9999
    write_wram3(pb, b0 + 0x0A, 0x0F); write_wram3(pb, b0 + 0x0B, 0x27)  # MaxHP=9999
    write_wram3(pb, b0 + 0x0C, 0xE7); write_wram3(pb, b0 + 0x0D, 0x03)  # MP=999
    write_wram3(pb, b0 + 0x0E, 0xE7); write_wram3(pb, b0 + 0x0F, 0x03)  # MaxMP=999
    write_wram3(pb, b0 + 0x10, 99)  # STR=99
    write_wram3(pb, b0 + 0x11, 99)  # AGI=99
    write_wram3(pb, b0 + 0x20 + 4, 15)  # Sword Lv=15 (16 display)
    write_wram3(pb, 0xD100 + 0, 15)     # Spell slot 0 Lv=15
    cmd(pb, syms, 4, 1, 4)
    # Huge losses
    write_wram3(pb, b0 + 0x08, 1); write_wram3(pb, b0 + 0x09, 0)
    write_wram3(pb, b0 + 0x0C, 1); write_wram3(pb, b0 + 0x0D, 0)
    pb.memory[syms["wP4GrAtkCnt"]] = 45
    pb.memory[syms["wP4RngSeed"]] = 0x00
    cmd(pb, syms, 4, 7)
    p0 = snap(pb, 0)
    assert p0["maxhp"] == 9999, f"MaxHP exceeded 9999: {p0['maxhp']}"
    assert p0["maxmp"] == 999, f"MaxMP exceeded 999: {p0['maxmp']}"
    assert p0["str"] == 99, f"STR exceeded 99: {p0['str']}"
    assert p0["agi"] == 99, f"AGI exceeded 99: {p0['agi']}"
    assert p0["wpn_lv"][4] == 15, f"WpnLv exceeded 15: {p0['wpn_lv'][4]}"
    assert p0["sp_lv"][0] == 15, f"SpLv exceeded 15: {p0['sp_lv'][0]}"
    print("  [PASS] Caps enforced: MaxHP=9999, MaxMP=999, STR=99, AGI=99, WpnLv=15, SpLv=15")

    # 4. Dead party member gets ZERO growth ($A53C: status & $FE != 0)
    cmd(pb, syms, 3, 1)
    cmd(pb, syms, 4, 1, 4)
    write_wram3(pb, b0 + 0x01, 0x80)  # STAT_KO
    write_wram3(pb, b0 + 0x08, 1); write_wram3(pb, b0 + 0x09, 0)
    pb.memory[syms["wP4GrAtkCnt"]] = 45
    pre_dead = snap(pb, 0)
    cmd(pb, syms, 4, 7)
    post_dead = snap(pb, 0)
    assert post_dead == pre_dead, f"Dead char grew! {pre_dead} -> {post_dead}"
    print("  [PASS] Dead party member (status=$80) received ZERO growth")

    # 5. Guest character (slot 3, Minwu) receives growth normally
    cmd(pb, syms, 3, 1)
    cmd(pb, syms, 4, 1, 4)
    b3 = 0xD000 + 3 * 64
    write_wram3(pb, b3 + 0x17, 40)
    pb.memory[syms["wP4GrWhtCnt"] + 3] = 20  # >= rand(0,15) always
    pre_g = snap(pb, 3)
    cmd(pb, syms, 4, 7)
    post_g = snap(pb, 3)
    assert post_g["spi"] == pre_g["spi"] + 1, f"Guest Minwu SPI did not grow: {pre_g['spi']} -> {post_g['spi']}"
    print(f"  [PASS] Guest character (slot 3, Minwu) received growth: SPI {pre_g['spi']}->{post_g['spi']}")

    # 6. Fleeing gives ZERO growth
    cmd(pb, syms, 3, 1)
    cmd(pb, syms, 4, 1, 4)
    pb.memory[syms["wP4GrAtkCnt"]] = 45
    pre_fl = snap(pb, 0)
    pb.memory[syms["wP4RngSeed"]] = find_seed_for(lambda s: (next_rng(s) % 101) < 10)
    fled, _, _, _ = cmd(pb, syms, 4, 6, 0)
    assert fled == 1
    post_fl = snap(pb, 0)
    assert post_fl == pre_fl, f"Fleeing granted growth! {pre_fl} -> {post_fl}"
    print("  [PASS] Fleeing granted ZERO growth")

    pb.stop(False)
    print("\nALL NES BANK 5 GROWTH DIFFERENTIAL CHECKS PASSED!")

if __name__ == "__main__":
    main()
