#!/usr/bin/env python3
"""Deterministic fight-through boss winnability test (NO cmd 7 victory injection).

Plays real battle turns across all 8 gated NES story bosses using realistic,
stage-appropriate party stats:
  Early/mid: #15 Sergeant (300 HP), #11 Adamantoise (450 HP), #108 Red Soul (540 HP)
  Late:      #114 Fire Gigas (1800 HP), #115 Ice Gigas (2000 HP),
             #116 Thunder Gigas (2500 HP), #126 Emperor 1 (7000 HP),
             #127 Emperor 2 (10000 HP)

Each turn executes real engine RPCs:
  - Party actions: cmd 2 (P4ResolvePhysAttack), cmd 4 (P4CastBattleSpell: Cure/Barrier/Wall)
  - Enemy action:  cmd 3 (P4EnemyAttackChar -> real NES Bank 12 AI + PR #39 damage formula)
  - Status tick:   cmd 5 (P4TickStatuses)
  - Wipe check:    cmd 8 (P4CheckPartyWipe)

cmd 7 (P4FinalizeVictory) is invoked ONLY after actual enemy HP reaches 0
through combat damage, to confirm the genuine BRES_VICTORY transition.
"""
import os
import sys
from pyboy import PyBoy

ROM_PATH = os.path.join("build", "ff2gbc.gbc")
SYM_PATH = os.path.join("build", "ff2gbc.sym")

# Constants from src/constants.inc
P3_PARTY_BASE = 0xD000
P3_SPLV_BASE = 0xD100
P3C_SIZE = 64
P3C_ID_FLAGS = 0x00
P3C_STATUS = 0x01
P3C_HP_LO = 0x08
P3C_HP_HI = 0x09
P3C_MAXHP_LO = 0x0A
P3C_MAXHP_HI = 0x0B
P3C_MP_LO = 0x0C
P3C_MP_HI = 0x0D
P3C_MAXMP_LO = 0x0E
P3C_MAXMP_HI = 0x0F
P3C_STR = 0x10
P3C_AGI = 0x11
P3C_STA = 0x12
P3C_INT = 0x13
P3C_SPI = 0x14
P3C_MAG = 0x15
P3C_EVA_CNT = 0x16
P3C_EVA_PCT = 0x17
P3C_DEF = 0x18
P3C_ATK = 0x19
P3C_EQ_RHAND = 0x1D
P3C_EQ_LHAND = 0x1E
P3C_WPN_LV = 0x20
P3C_SPELLS = 0x30

EN_HP_LO = 1
EN_HP_HI = 2
BRES_VICTORY = 1
BRES_GAMEOVER = 3

# Spell IDs (GBC P4SpellDB)
SP_CURE = 1
SP_BARRIER = 19
SP_WALL = 20
SP_ULTIMA = 12

# Stage-appropriate party presets:
# (label, max_hp, max_mp, str, agi, sta, spi, eva_cnt, eva_pct, def_, atk, wpn_lv, cure_lv, wall_lv, use_wall)
# Weapon IDs from GetWeaponAtkFromID (src/p4_battle.asm):
#   $53 ITEM_BROADSWORD (8 ATK), $54 ITEM_LONGSWORD (13 ATK), $55 ITEM_MYTHRIL_SWD (20 ATK)
BOSS_SCENARIOS = [
    # Early/mid bosses
    (15,  "Sergeant",      300,  "early", dict(hp=140, mp=40,  str=20, agi=14, sta=16, spi=16, eva_cnt=2, eva_pct=60, def_=18, atk=16, wpn=0x53, wpn_lv=2, cure_lv=2, wall_lv=0, use_wall=False, seed=0x11)),
    (11,  "Adamantoise",   450,  "early", dict(hp=190, mp=50,  str=24, agi=16, sta=20, spi=18, eva_cnt=2, eva_pct=65, def_=24, atk=22, wpn=0x54, wpn_lv=3, cure_lv=3, wall_lv=0, use_wall=False, seed=0x22)),
    (108, "Red Soul",      540,  "mid",   dict(hp=340, mp=140, str=34, agi=22, sta=28, spi=28, eva_cnt=3, eva_pct=70, def_=32, atk=34, wpn=0x55, wpn_lv=5, cure_lv=5, wall_lv=2, use_wall=True,  seed=0x33)),
    # Late bosses (Gigas trio + Emperor 1 & 2)
    (114, "Fire Gigas",    1800, "late",  dict(hp=520, mp=300, str=48, agi=32, sta=42, spi=38, eva_cnt=4, eva_pct=75, def_=45, atk=50, wpn=0x5C, wpn_lv=7, cure_lv=6, wall_lv=2, use_wall=True,  seed=0x44)),
    (115, "Ice Gigas",     2000, "late",  dict(hp=580, mp=320, str=52, agi=34, sta=46, spi=40, eva_cnt=4, eva_pct=75, def_=48, atk=55, wpn=0x5B, wpn_lv=7, cure_lv=6, wall_lv=4, use_wall=True,  seed=0x55)),
    (116, "Thunder Gigas", 2500, "late",  dict(hp=650, mp=400, str=58, agi=36, sta=50, spi=44, eva_cnt=4, eva_pct=75, def_=52, atk=62, wpn=0x5E, wpn_lv=8, cure_lv=7, wall_lv=4, use_wall=True,  seed=0x66)),
    (126, "Emperor 1",     7000, "end",   dict(hp=950, mp=999, str=78, agi=48, sta=68, spi=60, eva_cnt=6, eva_pct=80, def_=68, atk=85, wpn=0x5F, wpn_lv=10, cure_lv=8, wall_lv=6, use_wall=True,  seed=0x77)),
    (127, "Emperor 2",    10000, "final", dict(hp=1200, mp=4000, str=90, agi=55, sta=80, spi=70, eva_cnt=7, eva_pct=85, def_=78, atk=100, wpn=0x60, wpn_lv=12, cure_lv=10, wall_lv=8, use_wall=True, use_ultima_on_slow=True, seed=0x88)),
]

MAX_TURNS = 600


def load_syms(path):
    syms = {}
    with open(path) as f:
        for line in f:
            parts = line.strip().split()
            if len(parts) == 2 and ":" in parts[0]:
                syms[parts[1]] = int(parts[0].split(":")[1], 16)
    return syms


def tick(pb, n=2):
    for _ in range(n):
        pb.tick()


def read_wram3(pb, addr):
    old = pb.memory[0xFF70]
    pb.memory[0xFF70] = 3
    val = pb.memory[addr]
    pb.memory[0xFF70] = old
    return val


def write_wram3(pb, addr, val):
    old = pb.memory[0xFF70]
    pb.memory[0xFF70] = 3
    pb.memory[addr] = val & 0xFF
    pb.memory[0xFF70] = old


def p4_cmd(pb, syms, cmd, arg0=0, arg1=0, arg2=0, arg3=0):
    pb.memory[syms["wP4CmdArg0"]] = arg0 & 0xFF
    pb.memory[syms["wP4CmdArg1"]] = arg1 & 0xFF
    pb.memory[syms["wP4CmdArg2"]] = arg2 & 0xFF
    pb.memory[syms["wP4CmdArg3"]] = arg3 & 0xFF
    pb.memory[syms["wP4CmdReq"]] = cmd
    tick(pb, 4)
    assert pb.memory[syms["wP4CmdReq"]] == 0, f"cmd {cmd} hung (wP4CmdReq != 0)"
    return (
        pb.memory[syms["wP4CmdRes0"]],
        pb.memory[syms["wP4CmdRes1"]],
        pb.memory[syms["wP4CmdRes2"]],
        pb.memory[syms["wP4CmdRes3"]],
    )


def read_enemy_hp(pb, syms, slot=0):
    base = syms["wP4Enemies"] + slot * 16
    return pb.memory[base + EN_HP_LO] | (pb.memory[base + EN_HP_HI] << 8)


def read_char_hp(pb, slot):
    base = P3_PARTY_BASE + slot * P3C_SIZE
    return read_wram3(pb, base + P3C_HP_LO) | (read_wram3(pb, base + P3C_HP_HI) << 8)


def read_char_mp(pb, slot):
    base = P3_PARTY_BASE + slot * P3C_SIZE
    return read_wram3(pb, base + P3C_MP_LO) | (read_wram3(pb, base + P3C_MP_HI) << 8)


def read_char_status(pb, slot):
    return read_wram3(pb, P3_PARTY_BASE + slot * P3C_SIZE + P3C_STATUS)


def setup_party(pb, cfg):
    for slot in range(4):
        base = P3_PARTY_BASE + slot * P3C_SIZE
        # Clear status / ensure alive & active
        write_wram3(pb, base + P3C_STATUS, 0x00)
        hp = cfg["hp"]
        mp = cfg["mp"]
        write_wram3(pb, base + P3C_HP_LO, hp & 0xFF)
        write_wram3(pb, base + P3C_HP_HI, (hp >> 8) & 0xFF)
        write_wram3(pb, base + P3C_MAXHP_LO, hp & 0xFF)
        write_wram3(pb, base + P3C_MAXHP_HI, (hp >> 8) & 0xFF)
        write_wram3(pb, base + P3C_MP_LO, mp & 0xFF)
        write_wram3(pb, base + P3C_MP_HI, (mp >> 8) & 0xFF)
        write_wram3(pb, base + P3C_MAXMP_LO, mp & 0xFF)
        write_wram3(pb, base + P3C_MAXMP_HI, (mp >> 8) & 0xFF)
        write_wram3(pb, base + P3C_STR, cfg["str"])
        write_wram3(pb, base + P3C_AGI, cfg["agi"])
        write_wram3(pb, base + P3C_STA, cfg["sta"])
        write_wram3(pb, base + P3C_INT, 20)
        write_wram3(pb, base + P3C_SPI, cfg["spi"])
        write_wram3(pb, base + P3C_MAG, 20)
        write_wram3(pb, base + P3C_EVA_CNT, cfg["eva_cnt"])
        write_wram3(pb, base + P3C_EVA_PCT, cfg["eva_pct"])
        write_wram3(pb, base + P3C_DEF, cfg["def_"])
        write_wram3(pb, base + P3C_ATK, cfg["atk"])
        # Dual-wielding weapon setup
        write_wram3(pb, base + P3C_EQ_RHAND, cfg["wpn"])
        write_wram3(pb, base + P3C_EQ_LHAND, cfg["wpn"])
        for w in range(8):
            write_wram3(pb, base + P3C_WPN_LV + w, cfg["wpn_lv"])
        # Give healer (slot 3) Cure & Wall
        for sp_i in range(16):
            write_wram3(pb, base + P3C_SPELLS + sp_i, 0)
            write_wram3(pb, P3_SPLV_BASE + slot * 16 + sp_i, 0)
        if slot in (2, 3):
            write_wram3(pb, base + P3C_SPELLS + 0, SP_CURE)
            write_wram3(pb, P3_SPLV_BASE + slot * 16 + 0, cfg["cure_lv"])
            if cfg["wall_lv"] > 0:
                write_wram3(pb, base + P3C_SPELLS + 1, SP_WALL)
                write_wram3(pb, P3_SPLV_BASE + slot * 16 + 1, cfg["wall_lv"])


def fight_boss(pb, syms, mon_id, name, expected_hp, tier, cfg):
    setup_party(pb, cfg)
    pb.memory[syms["wP4RngSeed"]] = cfg["seed"]
    p4_cmd(pb, syms, 9, mon_id)  # P4InitNesBossImpl
    init_hp = read_enemy_hp(pb, syms, 0)
    assert init_hp == expected_hp, f"{name} #{mon_id}: init HP={init_hp} != {expected_hp}"

    max_enemy_spell_dmg = 0
    max_enemy_spell_act = 0
    max_enemy_phys_dmg = 0
    total_player_dmg = 0
    heals_cast = 0
    buffs_cast = 0
    buffs_addr = syms["wP4CharBuffs"]
    hitmod_addr = syms["wP4CharHitMod"]
    turns = 0

    for turn in range(1, MAX_TURNS + 1):
        turns = turn
        # Party actions (0..3)
        for slot in range(4):
            if read_enemy_hp(pb, syms, 0) == 0:
                break
            if read_char_hp(pb, slot) == 0:
                continue
            acted = False
            # Healer logic (slots 2 & 3 on late/end/final, slot 3 on early/mid):
            # keep Wall up on all living allies, cast Cure when lowest injured ally < 75% HP
            is_healer = (slot == 3) or (slot == 2 and tier in ("mid", "late", "end", "final"))
            if is_healer:
                injured = [i for i in range(4) if 0 < read_char_hp(pb, i) < int(cfg["hp"] * 0.80)]
                if injured and read_char_mp(pb, slot) >= cfg["cure_lv"]:
                    target_ally = min(injured, key=lambda i: read_char_hp(pb, i))
                    p4_cmd(pb, syms, 4, slot, SP_CURE, target_ally, 0)
                    heals_cast += 1
                    acted = True
                elif cfg["use_wall"] and slot == 3 and read_char_mp(pb, slot) >= 4:
                    unbuffed = [i for i in range(4) if read_char_hp(pb, i) > 0 and pb.memory[buffs_addr + i] == 0]
                    if unbuffed:
                        p4_cmd(pb, syms, 4, slot, SP_WALL, unbuffed[0], 0)
                        buffs_cast += 1
                        acted = True
            if not acted:
                if cfg.get("use_ultima_on_slow") and pb.memory[hitmod_addr + slot] < 20 and read_char_mp(pb, slot) >= 8:
                    udmg, _, _, _ = p4_cmd(pb, syms, 4, slot, SP_ULTIMA, 0, 0)
                    total_player_dmg += udmg
                else:
                    dmg, crit, hits, _ = p4_cmd(pb, syms, 2, slot, 0)
                    total_player_dmg += dmg

        if read_enemy_hp(pb, syms, 0) == 0:
            break

        # Enemy turn: target living party member rotating deterministically
        living = [i for i in range(4) if read_char_hp(pb, i) > 0]
        assert living, f"{name} #{mon_id}: unexpected empty living list"
        target = living[(turn - 1) % len(living)]
        edmg, eev, eact, _ = p4_cmd(pb, syms, 3, 0, target)
        if eact != 0:
            if edmg > max_enemy_spell_dmg:
                max_enemy_spell_dmg = edmg
                max_enemy_spell_act = eact
        else:
            if edmg > max_enemy_phys_dmg:
                max_enemy_phys_dmg = edmg

        # Status tick + wipe check
        p4_cmd(pb, syms, 5)
        wiped, _, _, _ = p4_cmd(pb, syms, 8)
        if wiped:
            rem = [read_char_hp(pb, i) for i in range(4)]
            return dict(
                won=False, turns=turns, init_hp=init_hp, enemy_hp=read_enemy_hp(pb, syms, 0),
                party_hp=rem, max_spell=max_enemy_spell_dmg, max_spell_id=max_enemy_spell_act,
                max_phys=max_enemy_phys_dmg, heals=heals_cast, buffs=buffs_cast,
                bres=pb.memory[syms["wP4BattleResult"]],
                hitmods=[pb.memory[hitmod_addr + i] for i in range(4)],
                buffs_end=[pb.memory[buffs_addr + i] for i in range(4)],
            )

    en_hp_end = read_enemy_hp(pb, syms, 0)
    assert en_hp_end == 0, f"{name} #{mon_id}: did not defeat within {MAX_TURNS} turns (enemy HP={en_hp_end})"

    # Invoke cmd 7 ONLY after genuine enemy HP == 0
    gil_lo, drop_item, _, _ = p4_cmd(pb, syms, 7)
    bres = pb.memory[syms["wP4BattleResult"]]
    assert bres == BRES_VICTORY, f"{name} #{mon_id}: expected BRES_VICTORY, got {bres}"

    return dict(
        won=True, turns=turns, init_hp=init_hp, enemy_hp=en_hp_end,
        party_hp=[read_char_hp(pb, i) for i in range(4)],
        max_spell=max_enemy_spell_dmg, max_spell_id=max_enemy_spell_act,
        max_phys=max_enemy_phys_dmg, heals=heals_cast, buffs=buffs_cast,
        gil_lo=gil_lo, drop=drop_item, bres=bres,
        hitmods=[pb.memory[hitmod_addr + i] for i in range(4)],
        buffs_end=[pb.memory[buffs_addr + i] for i in range(4)],
    )


def main():
    if not os.path.exists(ROM_PATH):
        sys.exit(f"Missing ROM: {ROM_PATH}")
    syms = load_syms(SYM_PATH)
    pb = PyBoy(ROM_PATH, window="null")
    pb.set_emulation_speed(0)
    tick(pb, 180)
    # Boot into active New Game so MainLoop dispatches P4 RPC commands
    for _ in range(5):
        pb.button_press("start")
        tick(pb, 3)
        pb.button_release("start")
        tick(pb, 20)
    pb.button_press("a")
    tick(pb, 3)
    pb.button_release("a")
    tick(pb, 25)
    print("=== FIGHT-THROUGH BOSS WINNABILITY SUITE (verify_winnability.py) ===")
    # Regression check for .doSpellHeal 16-bit carry & MaxHP clamp fix
    test_base = P3_PARTY_BASE
    write_wram3(pb, test_base + P3C_HP_LO, 230)
    write_wram3(pb, test_base + P3C_HP_HI, 0)
    write_wram3(pb, test_base + P3C_MAXHP_LO, 400 & 0xFF)
    write_wram3(pb, test_base + P3C_MAXHP_HI, (400 >> 8) & 0xFF)
    write_wram3(pb, test_base + P3C_SPI, 20)
    write_wram3(pb, test_base + P3C_MP_LO, 50)
    write_wram3(pb, test_base + P3C_MP_HI, 0)
    p4_cmd(pb, syms, 4, 0, SP_CURE, 0, 0)
    hp_after_wrap = read_char_hp(pb, 0)
    assert 230 < hp_after_wrap <= 400, f".doSpellHeal 8-bit wrap bug! 230 -> {hp_after_wrap}"
    # Clamp check near MaxHP
    write_wram3(pb, test_base + P3C_HP_LO, 390 & 0xFF)
    write_wram3(pb, test_base + P3C_HP_HI, (390 >> 8) & 0xFF)
    p4_cmd(pb, syms, 4, 0, SP_CURE, 0, 0)
    hp_after_clamp = read_char_hp(pb, 0)
    assert hp_after_clamp == 400, f".doSpellHeal MaxHP clamp bug! 390/400 -> {hp_after_clamp}"
    print(f"  [PASS] .doSpellHeal 16-bit carry & MaxHP clamp: 230->{hp_after_wrap}/400, 390->{hp_after_clamp}/400")
    # Deterministic late-game NES weapon ATK check: Masamune ($60, ATK=150) vs Mythril Swd ($55, ATK=20)
    # Against Fire Gigas (#114, DEF=100) with STR=50 (base=25), Mythril hits 1-dmg floor; Masamune deals > 20!
    p4_cmd(pb, syms, 9, 114)
    write_wram3(pb, test_base + P3C_STR, 50)
    write_wram3(pb, test_base + P3C_WPN_LV + 4, 4)
    write_wram3(pb, test_base + P3C_EQ_RHAND, 0x55)
    write_wram3(pb, test_base + P3C_EQ_LHAND, 0x00)
    pb.memory[syms["wP4RngSeed"]] = 0x10
    d_myth, c_myth, _, _ = p4_cmd(pb, syms, 2, 0, 0)
    write_wram3(pb, test_base + P3C_EQ_RHAND, 0x60)
    pb.memory[syms["wP4RngSeed"]] = 0x10
    d_masa, c_masa, _, _ = p4_cmd(pb, syms, 2, 0, 0)
    assert d_masa > 20 and d_masa > d_myth, f"Expected Masamune ($60) > 20 & > Mythril ($55), got {d_masa} vs {d_myth}"
    print(f"  [PASS] NES weapon ATK table ($3A..$6E): #114 (DEF=100) Mythril $55->{d_myth} dmg vs Masamune $60->{d_masa} dmg")
    all_ok = True
    for mon_id, name, expected_hp, tier, cfg in BOSS_SCENARIOS:
        res = fight_boss(pb, syms, mon_id, name, expected_hp, tier, cfg)
        hp_sum = sum(res["party_hp"])
        max_hp_sum = cfg["hp"] * 4
        status = "PASS" if res["won"] else "FAIL"
        print(
            f"  [{status}] #{mon_id:3d} {name:13s} ({tier:5s}, {res['init_hp']:5d} HP): "
            f"turns={res['turns']:2d}, party_HP={hp_sum}/{max_hp_sum} {res['party_hp']}, "
            f"max_spell={res['max_spell']:3d} (${res['max_spell_id']:02X}), "
            f"max_phys={res['max_phys']:3d}, heals={res['heals']}, buffs={res['buffs']}"
        )
        if not res["won"]:
            all_ok = False
    pb.stop(save=False)
    if not all_ok:
        sys.exit(1)
    print("\nALL 8/8 GATED NES BOSSES DEFEATED VIA REAL FIGHT-THROUGH COMBAT (NO cmd 7 SKIP)!")


if __name__ == "__main__":
    main()
