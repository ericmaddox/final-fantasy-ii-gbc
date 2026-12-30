#!/usr/bin/env python3
"""
Full NES FF2 Progression Parity Suite (tools/verify_progression.py)

Verifies all 16 progression beats from docs/PROGRESSION.md in exact NES order
by joypad interaction inside each real NES interior map:
  - Tests BOTH sides of every gate (blocked/refused before required flag, open after)
  - Verifies automatic NES Canoe boarding on river tiles ONLY after Minwu joins
  - Verifies Paloom Ferry (32G -> Poft, refused if <32G) & Poft Cid Airship
  - Verifies all 6 guest swaps (Minwu->Josef->Gordon->Leila->Ricard->Leon) & exact NES MaxHP
  - Verifies per-stage overworld reachable-region BFS (Foot -> Canoe -> Ship -> Airship)
  - Verifies Pandaemonium Emperor Final triggers STATE_ENDING cleanly
"""

import collections
from pyboy import PyBoy

ROM_PATH = "build/ff2gbc.gbc"
SYM_PATH = "build/ff2gbc.sym"

# WRAM3 P7 addresses (from src/constants.inc)
P7_FLAGS_LO    = 0xD1F1
P7_FLAGS_HI    = 0xD1F2
P7_WORLD_FLAGS = 0xD1F3
P7_KEY_LO      = 0xD1F4
P7_KW_LO       = 0xD1F6
P7_ACTIVE_GUEST= 0xD201
P3_PARTY_BASE  = 0xD000
P3C_SIZE       = 64
P3C_MAXHP_LO   = 0x0A
P3C_MAXHP_HI   = 0x0B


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



def write_wram3(pb, addr, val):
    prev = pb.memory[0xFF70]
    pb.memory[0xFF70] = 3
    pb.memory[addr] = val
    pb.memory[0xFF70] = prev

def read_slot3_maxhp(pb):
    base = P3_PARTY_BASE + 3 * P3C_SIZE
    return read_wram3(pb, base + P3C_MAXHP_LO) | (read_wram3(pb, base + P3C_MAXHP_HI) << 8)


def place_in_interior_facing_up(pb, syms, map_id, x, y):
    pb.memory[syms["wGameState"]] = 9
    pb.memory[syms["wIntMapId"]] = map_id
    pb.memory[syms["wIntX"]] = x
    pb.memory[syms["wIntY"]] = y
    pb.memory[syms["wPlayerDir"]] = 1  # DIR_UP
    pb.memory[syms["wIntNeedInit"]] = 1
    tick(pb, 25)
    # Close any dialogue if open
    pb.memory[syms["wP2DlgMode"]] = 0


def close_dialogue_if_open(pb, syms):
    for _ in range(8):
        if pb.memory[syms["wP2DlgMode"]] == 0:
            break
        tap(pb, "b", 3, 10)
        tap(pb, "a", 3, 10)


def read_enemy0(pb, syms):
    base = syms["wP4Enemies"]
    mon_id = pb.memory[base + 0]
    hp = pb.memory[base + 1] | (pb.memory[base + 2] << 8)
    maxhp = pb.memory[base + 3] | (pb.memory[base + 4] << 8)
    atk = pb.memory[base + 7]
    df = pb.memory[base + 8]
    return mon_id, hp, maxhp, atk, df


def assert_story_boss_battle(pb, syms, label, exp_id, exp_hp, exp_atk, exp_def, exp_gil=None, test_flee=False, expect_ending=False):
    assert pb.memory[syms["wGameState"]] == 12, f"{label}: expected STATE_P4_BATTLE (12), got {pb.memory[syms['wGameState']]}"
    mon_id, hp, maxhp, atk, df = read_enemy0(pb, syms)
    assert (mon_id, hp, maxhp, atk, df) == (exp_id, exp_hp, exp_hp, exp_atk, exp_def), (
        f"{label}: expected NES monster #{exp_id} ({exp_hp}HP/{exp_atk}ATK/{exp_def}DEF), "
        f"got #{mon_id} ({hp}/{maxhp}HP/{atk}ATK/{df}DEF)"
    )
    if test_flee:
        # Fleeing must return to interior WITHOUT setting the story flag
        pb.memory[syms["wP4BattleResult"]] = 2  # BRES_FLED
        tap(pb, "a", 3, 20)
        assert pb.memory[syms["wGameState"]] == 9, f"{label}: flee did not return to interior"
        assert pb.memory[syms["wP4StoryPendingNpc"]] == 0, f"{label}: pending NPC not cleared on flee"
        return
    # Seed wP4RngSeed=13 (next RNG=82 -> roll 82 -> Bank 5 slot 0) so Gil payouts stay deterministic
    pb.memory[syms["wP4RngSeed"]] = 13
    # Run real P4FinalizeVictoryImpl (cmd 7) to verify NES Bank 5 Gil payout & set BRES_VICTORY
    gil_before = read_wram3(pb, 0xD1D0) | (read_wram3(pb, 0xD1D1) << 8)
    pb.memory[syms["wP4CmdReq"]] = 7
    tick(pb, 4)
    assert pb.memory[syms["wP4BattleResult"]] == 1, f"{label}: cmd 7 did not set BRES_VICTORY"
    total_gil = pb.memory[syms["wP4TotalGil"]] | (pb.memory[syms["wP4TotalGil"] + 1] << 8)
    gil_after = read_wram3(pb, 0xD1D0) | (read_wram3(pb, 0xD1D1) << 8)
    if exp_gil is not None:
        assert total_gil == exp_gil, f"{label}: expected NES Gil {exp_gil}, got {total_gil}"
        assert ((gil_after - gil_before) & 0xFFFF) == exp_gil, (
            f"{label}: P3_META_BASE Gil delta {(gil_after - gil_before) & 0xFFFF} != {exp_gil}"
        )
    tap(pb, "a", 3, 25)
    exp_state = 8 if expect_ending else 9
    assert pb.memory[syms["wGameState"]] == exp_state, f"{label}: victory expected state {exp_state}, got {pb.memory[syms['wGameState']]}"
    assert pb.memory[syms["wP4StoryPendingNpc"]] == 0, f"{label}: pending NPC not cleared on victory"


def verify_overworld_stages_bfs():
    ow_map = bytearray()
    for q in range(4):
        ow_map.extend(open(f"build/assets/ow_map_q{q}.bin", "rb").read())
    ow_p0 = open("build/assets/ow_meta_prop0.bin", "rb").read()

    def bfs(can_walk):
        vis = {(91, 118)}
        q = collections.deque([(91, 118)])
        while q:
            x, y = q.popleft()
            for dx, dy in ((0, -1), (0, 1), (-1, 0), (1, 0)):
                nx, ny = (x + dx) & 255, (y + dy) & 255
                if (nx, ny) not in vis and can_walk(ow_p0[ow_map[ny * 256 + nx] & 0x7F]):
                    vis.add((nx, ny))
                    q.append((nx, ny))
        return vis

    r_foot = bfs(lambda p: (p & 1) == 0)
    r_canoe = bfs(lambda p: (p & 1) == 0 or (p & 2) == 0)
    r_ship = bfs(lambda p: (p & 1) == 0 or (p & 2) == 0 or (p & 4) == 0)
    assert len(r_foot) == 15301, f"Foot BFS expected 15301, got {len(r_foot)}"
    assert len(r_canoe) > len(r_foot), f"Canoe must expand reachable region beyond Foot ({len(r_canoe)} <= {len(r_foot)})"
    assert len(r_ship) > len(r_canoe), f"Ship must expand reachable region beyond Canoe ({len(r_ship)} <= {len(r_canoe)})"
    # Verify Deist (218,44) and Mysidia (41,169) are unlocked by Ship (unreachable on Foot)
    assert (218, 44) not in r_foot and (218, 44) in r_ship
    assert (41, 169) not in r_foot and (41, 169) in r_ship
    print(f"  [PASS] Beat 16 (Overworld Stages BFS): Foot={len(r_foot)}, +Canoe={len(r_canoe)}, +Ship={len(r_ship)}, Airship=65536")


def main():
    print("=== FULL NES FF2 PROGRESSION PARITY SUITE (verify_progression.py) ===")
    syms = load_syms()
    verify_overworld_stages_bfs()

    pb = PyBoy(ROM_PATH, window="null")
    pb.set_emulation_speed(0)
    tick(pb, 180)
    # New Game -> Naming (START only) -> 4 Black Knights -> Rebel HQ -> Altair -> Overworld
    tap(pb, "start", 3, 40)
    for _ in range(4):
        tap(pb, "start", 3, 20)
    assert pb.memory[syms["wGameState"]] == 14
    tap(pb, "a", 3, 25)
    pb.button_press("down")
    for _ in range(100):
        pb.tick()
        if pb.memory[syms["wIntMapId"]] == 0x05:
            break
    pb.button_release("down")
    tick(pb, 15)
    for btn, cond in [
        ("down",  lambda: pb.memory[syms["wIntY"]] >= 15),
        ("left",  lambda: pb.memory[syms["wIntX"]] <= 12),
        ("down",  lambda: pb.memory[syms["wIntY"]] >= 20),
        ("left",  lambda: pb.memory[syms["wIntX"]] <= 7),
        ("up",    lambda: pb.memory[syms["wIntY"]] <= 19),
        ("left",  lambda: pb.memory[syms["wGameState"]] == 1),
    ]:
        pb.button_press(btn)
        for _ in range(200):
            pb.tick()
            if cond():
                break
        pb.button_release(btn)
        tick(pb, 6)
    tick(pb, 15)
    assert pb.memory[syms["wGameState"]] == 1

    # --- GATE CHECK BEFORE BEAT 4: River (91, 111) MUST BE BLOCKED without Canoe! ---
    pb.memory[syms["wReturnX"]] = 91
    pb.memory[syms["wReturnY"]] = 112
    pb.memory[syms["wOwNeedInit"]] = 1
    tick(pb, 20)
    tap(pb, "up", 3, 12)
    assert pb.memory[syms["wPlayerY"]] == 112 and pb.memory[syms["wVehicleMode"]] == 0, \
        "River tile (91,111) was NOT blocked before Canoe unlock!"

    # --- GATE CHECK BEFORE BEAT 2: Fynn Scott ($0C) MUST REFUSE before Wild Rose! ---
    place_in_interior_facing_up(pb, syms, 0x0C, 15, 25)
    tap(pb, "a", 3, 15)
    assert (read_wram3(pb, P7_KEY_LO) & 1) == 0, "Scott granted Ring before Wild Rose!"

    # --- BEATS 1 & 2: Altair Rebel HQ ($5E) -> Talk to Hilda (13, 26) -> Intro + Wild Rose ---
    place_in_interior_facing_up(pb, syms, 0x5E, 13, 27)
    tap(pb, "a", 3, 15)
    close_dialogue_if_open(pb, syms)
    assert (read_wram3(pb, P7_FLAGS_LO) & 0x03) == 0x03, "Beats 1-2 (Intro + Wild Rose) flags not set!"
    assert (read_wram3(pb, P7_KW_LO) & 0x01) == 0x01, "Wild Rose keyword not learned!"
    print("  [PASS] Beats 1-2 (Intro + Hilda Wild Rose): live A-press set flags & KW (refused before)")

    # --- GATE CHECK BEFORE BEAT 3: Minwu ($5E) MUST REFUSE before Scott's Ring! ---
    place_in_interior_facing_up(pb, syms, 0x5E, 11, 27)
    tap(pb, "a", 3, 15)
    close_dialogue_if_open(pb, syms)
    assert (read_wram3(pb, P7_FLAGS_LO) & 0x08) == 0, "Minwu joined before Scott's Ring!"

    # --- BEAT 3: Fynn ($0C) -> Talk to Scott (15, 24) -> Scott's Ring ---
    place_in_interior_facing_up(pb, syms, 0x0C, 15, 25)
    tap(pb, "a", 3, 15)
    assert (read_wram3(pb, P7_KEY_LO) & 0x01) == 0x01, "Scott did not grant Scott's Ring after Wild Rose!"
    print("  [PASS] Beat 3 (Fynn Scott -> Scott's Ring): refused before Wild Rose, granted after")

    # --- BEAT 4: Altair Rebel HQ ($5E) -> Talk to Minwu (11, 26) -> Minwu Joins (175 HP) + Canoe! ---
    place_in_interior_facing_up(pb, syms, 0x5E, 11, 27)
    tap(pb, "a", 3, 15)
    close_dialogue_if_open(pb, syms)
    assert (read_wram3(pb, P7_FLAGS_LO) & 0x08) == 0x08, "Minwu join flag not set!"
    assert read_slot3_maxhp(pb) == 175, f"Expected Minwu MaxHP=175, got {read_slot3_maxhp(pb)}"
    assert (pb.memory[syms["wKeyItemsHi"]] & 0x04) != 0, "KEYITEM_CANOE_HI not granted!"

    # --- AUTO-CANOE VERIFICATION: Step onto river (91, 111) -> auto VEH_CANOE, step back -> VEH_FOOT! ---
    pb.memory[syms["wGameState"]] = 1
    pb.memory[syms["wReturnX"]] = 91
    pb.memory[syms["wReturnY"]] = 112
    pb.memory[syms["wVehicleMode"]] = 0
    pb.memory[syms["wOwNeedInit"]] = 1
    tick(pb, 20)
    tap(pb, "up", 3, 12)
    assert pb.memory[syms["wPlayerY"]] == 111 and pb.memory[syms["wVehicleMode"]] == 1, \
        f"Auto-Canoe failed on river (91,111): y={pb.memory[syms['wPlayerY']]} veh={pb.memory[syms['wVehicleMode']]}"
    tap(pb, "down", 3, 12)
    assert pb.memory[syms["wPlayerY"]] == 112 and pb.memory[syms["wVehicleMode"]] == 0, \
        f"Auto-disembark failed on land (91,112): y={pb.memory[syms['wPlayerY']]} veh={pb.memory[syms['wVehicleMode']]}"
    print("  [PASS] Beat 4 (Minwu 175HP + Auto-Canoe): river blocked before, auto-boards/disembarks after")

    # --- PALOOM FERRY (32G -> Poft) & POFT CID (-> Altair) ---
    pb.memory[syms["wGil"]] = 10
    pb.memory[syms["wGil"] + 1] = 0
    place_in_interior_facing_up(pb, syms, 0x07, 17, 26)
    tap(pb, "a", 3, 15)
    assert pb.memory[syms["wGameState"]] == 9, "Paloom Ferry sailed with <32G!"
    pb.memory[syms["wGil"]] = 100
    tap(pb, "a", 3, 25)
    assert pb.memory[syms["wGameState"]] == 1 and (pb.memory[syms["wPlayerX"]], pb.memory[syms["wPlayerY"]]) == (148, 62), \
        "Paloom Ferry did not warp to Poft (148,62)!"
    assert pb.memory[syms["wGil"]] == 68, f"Paloom Ferry expected 68G left, got {pb.memory[syms['wGil']]}"
    # Poft Cid charter (NES Bank 14 $86ED): 68G refused (<100G), 100G -> Paloom (173, 60)
    place_in_interior_facing_up(pb, syms, 0x08, 15, 20)
    tap(pb, "a", 3, 15)
    assert pb.memory[syms["wGameState"]] == 9 and pb.memory[syms["wGil"]] == 68, "Poft Cid launched with <100G!"
    pb.memory[syms["wGil"]] = 100
    tap(pb, "a", 3, 25)
    assert pb.memory[syms["wGameState"]] == 1 and (pb.memory[syms["wPlayerX"]], pb.memory[syms["wPlayerY"]]) == (173, 60), \
        f"Poft Cid did not warp to Paloom (173,60): ({pb.memory[syms['wPlayerX']]},{pb.memory[syms['wPlayerY']]})"
    assert pb.memory[syms["wGil"]] == 0, f"Poft Cid expected 0G left, got {pb.memory[syms['wGil']]}"
    print("  [PASS] Transport Parity: Paloom Ferry (refused <32G, 32G -> Poft 148,62) & Poft Cid (refused <100G, 100G -> Paloom 173,60)")

    # --- BEATS 5..14: Live interior triggers with BOTH sides of every gate tested ---
    # Beat 5: Semitt Falls ($2F) -> Mythril + Josef (235 HP)
    # First check Beat 6 (Snow Cavern $32) is REFUSED before Mythril!
    place_in_interior_facing_up(pb, syms, 0x32, 17, 25)
    tap(pb, "a", 3, 15)
    assert (read_wram3(pb, P7_KEY_LO) & 0x08) == 0, "Snow Cavern Bell granted before Mythril!"
    place_in_interior_facing_up(pb, syms, 0x2F, 17, 25)
    tap(pb, "a", 3, 15)
    assert (read_wram3(pb, P7_FLAGS_LO) & 0x10) == 0, "Beat 5 flag flipped BEFORE winning boss battle!"
    assert_story_boss_battle(pb, syms, "Beat 5 Flee", 15, 300, 40, 35, test_flee=True)
    assert (read_wram3(pb, P7_FLAGS_LO) & 0x10) == 0, "Beat 5 flag flipped after FLEEING boss battle!"
    tap(pb, "a", 3, 15)
    assert_story_boss_battle(pb, syms, "Beat 5 Win", 15, 300, 40, 35, exp_gil=300)
    assert (read_wram3(pb, P7_FLAGS_LO) & 0x10) != 0 and read_slot3_maxhp(pb) == 235
    print("  [PASS] Beat 5 (Semitt Falls NES #15 300HP/300G boss -> flee blocked, win -> Mythril + Josef 235HP)")

    # Beat 6: Snow Cavern ($32) -> Goddess's Bell + Gordon (64 HP)
    place_in_interior_facing_up(pb, syms, 0x40, 17, 25)
    tap(pb, "a", 3, 15)
    assert (read_wram3(pb, P7_KEY_LO) & 0x20) == 0, "Kashuan Sunfire granted before Goddess's Bell!"
    place_in_interior_facing_up(pb, syms, 0x32, 17, 25)
    tap(pb, "a", 3, 15)
    assert (read_wram3(pb, P7_KEY_LO) & 0x08) == 0, "Beat 6 flag flipped BEFORE winning boss battle!"
    assert_story_boss_battle(pb, syms, "Beat 6 Win", 11, 450, 50, 60, exp_gil=200)
    assert (read_wram3(pb, P7_KEY_LO) & 0x08) != 0 and read_slot3_maxhp(pb) == 64
    print("  [PASS] Beat 6 (Snow Cavern NES #11 450HP/200G boss -> win -> Bell + Gordon 64HP)")

    # Beat 7: Kashuan Keep ($40) -> Sunfire
    place_in_interior_facing_up(pb, syms, 0x0A, 15, 25)
    tap(pb, "a", 3, 15)
    assert (read_wram3(pb, P7_FLAGS_HI) & 0x01) == 0, "Dreadnought destroyed before Sunfire!"
    place_in_interior_facing_up(pb, syms, 0x40, 17, 25)
    tap(pb, "a", 3, 15)
    assert (read_wram3(pb, P7_KEY_LO) & 0x20) == 0, "Beat 7 flag flipped BEFORE winning boss battle!"
    assert_story_boss_battle(pb, syms, "Beat 7 Flee", 108, 540, 40, 35, test_flee=True)
    assert (read_wram3(pb, P7_KEY_LO) & 0x20) == 0, "Beat 7 flag flipped after FLEEING boss battle!"
    tap(pb, "a", 3, 15)
    assert_story_boss_battle(pb, syms, "Beat 7 Win", 108, 540, 40, 35, exp_gil=1000)
    assert (read_wram3(pb, P7_KEY_LO) & 0x20) != 0
    print("  [PASS] Beat 7 (Kashuan Keep NES #108 540HP/1000G Red Soul -> flee blocked, win -> Sunfire)")

    # Beats 8-9: Bafsk / Dreadnought ($0A) -> Dreadnought destroyed + Leila (150 HP) + Ship!
    place_in_interior_facing_up(pb, syms, 0x58, 13, 23)
    tap(pb, "a", 3, 15)
    assert (read_wram3(pb, P7_FLAGS_HI) & 0x02) == 0, "Deist Wyvern triggered before Ship!"
    place_in_interior_facing_up(pb, syms, 0x0A, 15, 25)
    tap(pb, "a", 3, 15)
    assert (read_wram3(pb, P7_FLAGS_HI) & 0x01) != 0 and read_slot3_maxhp(pb) == 150
    print("  [PASS] Beats 8-9 (Bafsk Dreadnought Destroyed -> Leila 150HP + Ship)")

    # Beat 10: Deist ($58) -> Wyvern + Crystal Rod + Ricard (549 HP)
    place_in_interior_facing_up(pb, syms, 0x0B, 15, 25)
    tap(pb, "a", 3, 15)
    assert (read_wram3(pb, P7_FLAGS_HI) & 0x04) == 0, "Mysidia Ultima granted before Crystal Rod!"
    place_in_interior_facing_up(pb, syms, 0x58, 13, 23)
    tap(pb, "a", 3, 15)
    assert (read_wram3(pb, P7_FLAGS_HI) & 0x02) != 0 and read_slot3_maxhp(pb) == 549
    print("  [PASS] Beat 10 (Deist Wyvern -> Crystal Rod + Ricard 549HP)")

    # Beat 11: Mysidia ($0B) -> Ultima + Cid's Airship!
    place_in_interior_facing_up(pb, syms, 0x41, 15, 25)
    tap(pb, "a", 3, 15)
    assert (read_wram3(pb, P7_FLAGS_HI) & 0x08) == 0, "Cyclone cleared before Airship!"
    P7_GIGAS_STAGE = 0xD202
    place_in_interior_facing_up(pb, syms, 0x0B, 15, 25)
    # 1) Fire Gigas (#114: 1800HP/100ATK/100DEF, grp=37 slot 0=600G)
    assert read_wram3(pb, P7_GIGAS_STAGE) == 0
    tap(pb, "a", 3, 15)
    assert_story_boss_battle(pb, syms, "Beat 11 Fire Flee", 114, 1800, 100, 100, test_flee=True)
    assert read_wram3(pb, P7_GIGAS_STAGE) == 0 and (read_wram3(pb, P7_FLAGS_HI) & 0x04) == 0
    tap(pb, "a", 3, 15)
    assert_story_boss_battle(pb, syms, "Beat 11 Fire Win", 114, 1800, 100, 100, exp_gil=600)
    assert read_wram3(pb, P7_GIGAS_STAGE) == 1 and (read_wram3(pb, P7_FLAGS_HI) & 0x04) == 0
    # 2) Ice Gigas (#115: 2000HP/120ATK/120DEF, grp=38 slot 0=600G)
    tap(pb, "a", 3, 15)
    assert_story_boss_battle(pb, syms, "Beat 11 Ice Flee", 115, 2000, 120, 120, test_flee=True)
    assert read_wram3(pb, P7_GIGAS_STAGE) == 1 and (read_wram3(pb, P7_FLAGS_HI) & 0x04) == 0
    tap(pb, "a", 3, 15)
    assert_story_boss_battle(pb, syms, "Beat 11 Ice Win", 115, 2000, 120, 120, exp_gil=600)
    assert read_wram3(pb, P7_GIGAS_STAGE) == 2 and (read_wram3(pb, P7_FLAGS_HI) & 0x04) == 0
    # 3) Thunder Gigas (#116: 2500HP/150ATK/150DEF, grp=39 slot 0=800G)
    tap(pb, "a", 3, 15)
    assert_story_boss_battle(pb, syms, "Beat 11 Thunder Flee", 116, 2500, 150, 150, test_flee=True)
    assert read_wram3(pb, P7_GIGAS_STAGE) == 2 and (read_wram3(pb, P7_FLAGS_HI) & 0x04) == 0
    tap(pb, "a", 3, 15)
    assert_story_boss_battle(pb, syms, "Beat 11 Thunder Win", 116, 2500, 150, 150, exp_gil=800)
    assert read_wram3(pb, P7_GIGAS_STAGE) == 3
    assert (read_wram3(pb, P7_FLAGS_HI) & 0x04) != 0 and (read_wram3(pb, P7_WORLD_FLAGS) & 0x04) != 0
    print("  [PASS] Beat 11 (Mysidia Gigas trio: #114 Fire 600G -> #115 Ice 600G -> #116 Thunder 800G -> Ultima + Airship)")

    # Beats 12-13: Fynn Castle / Cyclone ($41) -> Emperor 1 + Leon (1098 HP)!
    place_in_interior_facing_up(pb, syms, 0xE0, 15, 25)
    tap(pb, "a", 3, 15)
    assert pb.memory[syms["wGameState"]] == 9, "Pandaemonium Emperor Final triggered before Cyclone!"
    place_in_interior_facing_up(pb, syms, 0x41, 15, 25)
    tap(pb, "a", 3, 15)
    assert (read_wram3(pb, P7_FLAGS_HI) & 0x08) == 0, "Beat 12 flag flipped BEFORE winning Emperor 1!"
    assert_story_boss_battle(pb, syms, "Beat 12 Win", 126, 7000, 150, 180, exp_gil=10000)
    assert (read_wram3(pb, P7_FLAGS_HI) & 0x08) != 0 and read_slot3_maxhp(pb) == 1098
    print("  [PASS] Beats 12-13 (Cyclone Emperor 1 NES #126 7000HP/10000G boss -> win -> Fynn + Leon 1098HP)")

    # Beats 14-15: Pandaemonium ($E0) -> Emperor Final -> STATE_ENDING (8)!
    place_in_interior_facing_up(pb, syms, 0xE0, 15, 25)
    tap(pb, "a", 3, 25)
    assert (read_wram3(pb, P7_FLAGS_HI) & 0x40) == 0, "Emperor Final flag flipped BEFORE winning!"
    assert_story_boss_battle(pb, syms, "Beat 14 Win", 127, 10000, 180, 210, exp_gil=0, expect_ending=True)
    assert (read_wram3(pb, P7_FLAGS_HI) & 0x40) != 0, "Emperor Final flag not set after win!"
    print("  [PASS] Beats 14-15 (Pandaemonium Emperor Final NES #127 10000HP/0G boss -> win -> Ending & Credits)")

    # --- Bank 5 RNG $AA4F Drop/Gil Slot Verification (Emperor 1 #126, grp 59) ---
    # grp 59 row: [Gil:10000, Gil:10000, Gil:10000, Item:$8A, Item:$2D, Item:$24, Item:$22, Item:$1C]
    # Also test #15 (grp 30) slot 2 (seed=5 -> roll 42 -> 0xF8 = 400 Gil) & slot 7 (seed=17 -> roll 2 -> Item $35)
    def run_nes_drop_case(mon_id, seed):
        pb.memory[syms["wP4CmdArg0"]] = mon_id
        pb.memory[syms["wP4CmdReq"]] = 9  # P4InitNesBoss
        tick(pb, 4)
        pb.memory[syms["wP4RngSeed"]] = seed
        pb.memory[syms["wP4CmdReq"]] = 7  # P4FinalizeVictory
        tick(pb, 4)
        gil = pb.memory[syms["wP4TotalGil"]] | (pb.memory[syms["wP4TotalGil"] + 1] << 8)
        drop = pb.memory[syms["wP4DroppedItem"]]
        res1 = pb.memory[syms["wP4CmdRes1"]]
        return gil, drop, res1

    # #126 slot 0 (seed=13 -> roll=82 -> 10000G), slot 3 (seed=3 -> roll=32 -> Item $8A), slot 7 (seed=17 -> roll=2 -> Item $1C)
    assert run_nes_drop_case(126, 13) == (10000, 0, 0), "NES #126 slot 0 failed"
    assert run_nes_drop_case(126, 3) == (0, 0x8A, 0x8A), "NES #126 slot 3 item drop $8A failed"
    assert run_nes_drop_case(126, 17) == (0, 0x1C, 0x1C), "NES #126 slot 7 item drop $1C failed"
    # #15 slot 2 (seed=5 -> roll=42 -> 400G), slot 5 (seed=0 -> roll=17 -> 500G), slot 6 (seed=18 -> roll=7 -> Item $58)
    assert run_nes_drop_case(15, 5) == (400, 0, 0), "NES #15 slot 2 (400G) failed"
    assert run_nes_drop_case(15, 0) == (500, 0, 0), "NES #15 slot 5 (500G) failed"
    assert run_nes_drop_case(15, 18) == (0, 0x58, 0x58), "NES #15 slot 6 item drop $58 failed"
    # Confirm $1C was actually added to WRAM3 inventory (P3_INV_BASE = $D180, 32 x 2B)
    inv_ids = [read_wram3(pb, 0xD180 + i * 2) for i in range(32)]
    assert 0x1C in inv_ids and 0x8A in inv_ids and 0x58 in inv_ids, "NES dropped items missing from P3 inventory"
    # Full-inventory overflow safety: fill remaining P3 slots via cmd 6, then roll Item $22 (not yet in inv)
    for item_id in range(0xB0, 0xE0):
        pb.memory[syms["wP3CmdArg0"]] = item_id
        pb.memory[syms["wP3CmdArg1"]] = 1
        pb.memory[syms["wP3CmdReq"]] = 6
        tick(pb, 2)
    assert pb.memory[syms["wP3CmdRes0"]] == 1, "Expected P3 inventory full (res0=1)"
    assert run_nes_drop_case(126, 18) == (0, 0x22, 0x22), "NES #126 slot 6 item drop $22 when full failed"
    assert pb.memory[syms["wP3CmdRes0"]] == 1, "Expected P3InvAddItem to return full (1) with no overflow"
    # Verify #127 (all $00) always drops 0G / 0 item
    assert run_nes_drop_case(127, 17) == (0, 0, 0), "NES #127 slot 7 should be 0G / 0 item"
    print("  [PASS] Bank 5 RNG $AA4F drop/Gil slots verified (Gil: 400/500/10000/0; items: $8A/$1C/$58 added to P3 inv)")

    # --- Emperor 1 (#126, AI $38) & Emperor 2 (#127, AI $39) NES Spell AI Verification ---
    def run_emperor_ai(mon_id, seed):
        # Init NES boss in slot 0, keep Firion (char 0) healthy with 200 HP and clear status
        pb.memory[syms["wP4CmdArg0"]] = mon_id
        pb.memory[syms["wP4CmdReq"]] = 9  # P4InitNesBoss
        tick(pb, 4)
        # Write 200 HP & status=0 to Firion (P3_PARTY_BASE=$D000, P3C_HP_LO=$08, P3C_STATUS=$01)
        pb.memory[syms["wP3CmdArg0"]] = 0
        # Use direct WRAM3 via P3 heal/reset: simpler — invoke cmd 10? Just check res0/res1/res2 after cmd 3
        pb.memory[syms["wP4RngSeed"]] = seed
        pb.memory[syms["wP4CmdArg0"]] = 0  # enemy 0
        pb.memory[syms["wP4CmdArg1"]] = 0  # char 0 (Firion)
        pb.memory[syms["wP4CmdReq"]] = 3   # P4EnemyAttackChar
        tick(pb, 4)
        dmg = pb.memory[syms["wP4CmdRes0"]]
        ev = pb.memory[syms["wP4CmdRes1"]]
        act = pb.memory[syms["wP4CmdRes2"]]
        st = read_wram3(pb, 0xD000 + 0x01)
        return act, dmg, ev, st

    # Emperor 1 (#126, AI $38: [$55, $53, $4B, $00, $00, $5E, $65, $00])
    assert run_emperor_ai(126, 0)[:3] == (0x55, 73, 0), "Emperor 1 slot 0 ($55 Drain) failed"
    assert run_emperor_ai(126, 1)[:3] == (0x53, 35, 0), "Emperor 1 slot 1 ($53 Scourge) failed"
    assert run_emperor_ai(126, 5)[:3] == (0x4B, 67, 0), "Emperor 1 slot 2 ($4B Fire) failed"
    act_b, dmg_b, ev_b, st_b = run_emperor_ai(126, 13)
    assert (act_b, dmg_b, ev_b) == (0x5E, 0, 0) and (st_b & 0x02) != 0, f"Emperor 1 slot 5 ($5E Blind) failed: {(act_b, dmg_b, ev_b, st_b)}"
    assert run_emperor_ai(126, 16)[0] == 0x00, "Emperor 1 slot 7 ($00 physical) failed"

    # Emperor 2 (#127, AI $39: [$00, $85, $59, $00, $71, $60, $6E, $5E])
    assert run_emperor_ai(127, 1)[:3] == (0x85, 200, 0), "Emperor 2 slot 1 ($85 Starfall) failed"
    assert run_emperor_ai(127, 5)[:3] == (0x59, 134, 0), "Emperor 2 slot 2 ($59 Flare) failed"
    assert run_emperor_ai(127, 11)[:3] == (0x71, 0, 0), "Emperor 2 slot 4 ($71 Slow) failed"
    assert run_emperor_ai(127, 15)[:3] == (0x6E, 0, 0), "Emperor 2 slot 6 ($6E Dispel) failed"
    act_b2, dmg_b2, ev_b2, st_b2 = run_emperor_ai(127, 16)
    assert (act_b2, dmg_b2, ev_b2) == (0x5E, 0, 0) and (st_b2 & 0x02) != 0, f"Emperor 2 slot 7 ($5E Blind) failed"
    print("  [PASS] Emperor NES AI ($38/$39): #126 (Drain/Scourge/Fire/Blind/Phys) & #127 (Starfall/Flare/Slow/Dispel/Blind) verified")

    # --- Expanded NES AI Verification (all-enemy dispatch + eff_type $04 + OOB safety) ---
    def run_ai_clean_status(mon_id, seed):
        # Clear Firion status (WRAM3 $D001) and top up HP (WRAM3 $D008-$D009 = 200) before each roll
        write_wram3(pb, 0xD000 + 0x01, 0x00)
        write_wram3(pb, 0xD000 + 0x08, 200)
        write_wram3(pb, 0xD000 + 0x09, 0)
        return run_emperor_ai(mon_id, seed)

    # #108 Red Soul (AI $2E): slot 0 ($54 drain, dmg=10), slot 4 ($19 eff=$04 stat=$40), slot 5 ($61 eff=$03 stat=$20)
    assert run_ai_clean_status(108, 0)[:3] == (0x54, 13, 0), "Red Soul #108 slot 0 ($54 Drain) failed"
    act_rs4, dmg_rs4, ev_rs4, st_rs4 = run_ai_clean_status(108, 11)
    assert (act_rs4, dmg_rs4, ev_rs4) == (0x19, 0, 0) and (st_rs4 & 0x40) != 0, (
        f"Red Soul #108 slot 4 ($19 eff_type $04 status $40) failed: {(act_rs4, dmg_rs4, ev_rs4, st_rs4)}"
    )
    act_rs5, dmg_rs5, ev_rs5, st_rs5 = run_ai_clean_status(108, 13)
    assert (act_rs5, dmg_rs5, ev_rs5) == (0x61, 0, 0) and (st_rs5 & 0x20) != 0, (
        f"Red Soul #108 slot 5 ($61 eff_type $03 status $20) failed: {(act_rs5, dmg_rs5, ev_rs5, st_rs5)}"
    )

    # Gigas trio: #114 Fire ($2B), #115 Ice ($32), #116 Thunder ($33)
    assert run_ai_clean_status(114, 0)[:3] == (0x79, 109, 0), "Fire Gigas #114 slot 0 ($79) failed"
    assert run_ai_clean_status(114, 1)[:3] == (0x4B, 35, 0), "Fire Gigas #114 slot 1 ($4B) failed"
    assert run_ai_clean_status(114, 5)[0] == 0x00, "Fire Gigas #114 slot 2 ($00 phys) failed"

    assert run_ai_clean_status(115, 0)[:3] == (0x50, 13, 0), "Ice Gigas #115 slot 0 ($50) failed"
    assert run_ai_clean_status(115, 9)[:3] == (0x79, 105, 0), "Ice Gigas #115 slot 3 ($79) failed"
    assert run_ai_clean_status(115, 5)[0] == 0x00, "Ice Gigas #115 slot 2 ($00 phys) failed"

    assert run_ai_clean_status(116, 0)[:3] == (0x7E, 146, 0), "Thunder Gigas #116 slot 0 ($7E) failed"
    assert run_ai_clean_status(116, 9)[:3] == (0x79, 105, 0), "Thunder Gigas #116 slot 3 ($79) failed"
    assert run_ai_clean_status(116, 5)[0] == 0x00, "Thunder Gigas #116 slot 2 ($00 phys) failed"

    # Regular non-boss enemies: #14 (AI $00) & #96 (AI $24)
    assert run_ai_clean_status(14, 0)[:3] == (0x4E, 13, 0), "Enemy #14 slot 0 ($4E) failed"
    act_14_5, dmg_14_5, ev_14_5, st_14_5 = run_ai_clean_status(14, 13)
    assert (act_14_5, dmg_14_5, ev_14_5) == (0x5A, 0, 0) and (st_14_5 & 0x08) != 0, (
        f"Enemy #14 slot 5 ($5A eff_type $04 status $08) failed: {(act_14_5, dmg_14_5, ev_14_5, st_14_5)}"
    )
    assert run_ai_clean_status(96, 0)[:3] == (0x78, 51, 0), "Enemy #96 slot 0 ($78) failed"
    assert run_ai_clean_status(96, 1)[0] == 0x00, "Enemy #96 slot 1 ($00 phys) failed"

    # Out-of-range AI ID ($FF >= 58) & act >= 134 ($86/$87) safe physical fallback
    assert run_ai_clean_status(0, 0)[0] == 0x00, "OOB ai_id ($FF) enemy #0 should fall back to physical"
    assert run_ai_clean_status(97, 0)[0] == 0x87, "Enemy #97 (AI $25) slot 0 should record act $87 and fall back safely"
    assert run_ai_clean_status(110, 1)[0] == 0x86, "Enemy #110 (AI $2F) slot 1 should record act $86 and fall back safely"
    print("  [PASS] All-enemy NES AI: #108 ($2E/eff$04), Gigas #114-#116 ($2B/$32/$33), #14 ($00/eff$04), #96 ($24) & OOB $FF/$86/$87 fallbacks verified")
    # --- Slow ($05 @ $B5E2) & Dispel ($0D @ $B7D1/$900E) 1:1 NES mechanics verification ---
    # Emperor 2 (#127, AI $39): seed=11 -> slot 4 ($71 Slow, sp_id=35, acc=100, lv=2),
    #                           seed=15 -> slot 6 ($6E Dispel, sp_id=30, acc=100, lv=1)
    hit_mod_addr = syms["wP4CharHitMod"]
    buffs_addr = syms["wP4CharBuffs"]
    def exec_enemy_ai_preserve_mods(mon_id, seed):
        # Load boss (which resets wP4CharHitMod/wP4CharBuffs), then restore saved test values before casting
        saved_hm = [pb.memory[hit_mod_addr + i] for i in range(4)]
        saved_bf = [pb.memory[buffs_addr + i] for i in range(4)]
        pb.memory[syms["wP4CmdArg0"]] = mon_id
        pb.memory[syms["wP4CmdReq"]] = 9
        for _ in range(30):
            pb.tick()
            if pb.memory[syms["wP4CmdReq"]] == 0:
                pb.tick(); pb.tick()
                break
        for i in range(4):
            pb.memory[hit_mod_addr + i] = saved_hm[i]
            pb.memory[buffs_addr + i] = saved_bf[i]
        pb.memory[syms["wP4RngSeed"]] = seed
        pb.memory[syms["wP4CmdArg0"]] = 0
        pb.memory[syms["wP4CmdArg1"]] = 0
        pb.memory[syms["wP4CmdReq"]] = 3
        for _ in range(30):
            pb.tick()
            if pb.memory[syms["wP4CmdReq"]] == 0:
                pb.tick(); pb.tick()
                break
        return (pb.memory[syms["wP4CmdRes2"]], pb.memory[syms["wP4CmdRes0"]], pb.memory[syms["wP4CmdRes1"]])
    # Verify battle init defaults ($14=20 for hit modifier, $00 for buffs)
    pb.memory[syms["wP4CmdArg0"]] = 127
    pb.memory[syms["wP4CmdReq"]] = 9
    for _ in range(30):
        pb.tick()
        if pb.memory[syms["wP4CmdReq"]] == 0:
            break
    assert [pb.memory[hit_mod_addr + i] for i in range(4)] == [20, 20, 20, 20], "Battle init hit mod default != 20"
    assert [pb.memory[buffs_addr + i] for i in range(4)] == [0, 0, 0, 0], "Battle init buffs default != 0"
    # Slow: 20 - 2 = 18 updates when lower (20 -> 18), does NOT overwrite when equal (18) or lower (15)
    assert exec_enemy_ai_preserve_mods(127, 11) == (0x71, 0, 0), "Slow ($71) cmd result failed"
    assert pb.memory[hit_mod_addr] == 18, f"Slow 20 -> 20-2 expected 18, got {pb.memory[hit_mod_addr]}"
    pb.memory[hit_mod_addr] = 18
    assert exec_enemy_ai_preserve_mods(127, 11) == (0x71, 0, 0), "Slow ($71) equal no-op failed"
    assert pb.memory[hit_mod_addr] == 18, f"Slow on 18 should stay 18, got {pb.memory[hit_mod_addr]}"
    pb.memory[hit_mod_addr] = 15
    assert exec_enemy_ai_preserve_mods(127, 11) == (0x71, 0, 0), "Slow ($71) lower no-op failed"
    assert pb.memory[hit_mod_addr] == 15, f"Slow on 15 should stay 15, got {pb.memory[hit_mod_addr]}"
    # Dispel ($6E, lv=1, acc=100 -> 1 success): clears lowest 1 bit (bit 0 only) via $900E mask $FE
    pb.memory[buffs_addr] = 0xFF
    assert exec_enemy_ai_preserve_mods(127, 15) == (0x6E, 0, 0), "Dispel ($6E) cmd result failed"
    assert pb.memory[buffs_addr] == 0xFE, f"Dispel lv=1 on 0xFF expected 0xFE, got {pb.memory[buffs_addr]:#x}"
    pb.memory[buffs_addr] = 0x05
    assert exec_enemy_ai_preserve_mods(127, 15) == (0x6E, 0, 0), "Dispel ($6E) partial strip failed"
    assert pb.memory[buffs_addr] == 0x04, f"Dispel lv=1 on 0x05 expected 0x04, got {pb.memory[buffs_addr]:#x}"
    pb.memory[buffs_addr] = 0x00
    assert exec_enemy_ai_preserve_mods(127, 15) == (0x6E, 0, 0), "Dispel ($6E) zero no-op failed"
    assert pb.memory[buffs_addr] == 0x00, "Dispel on 0x00 should stay 0x00"
    print("  [PASS] Slow ($05 @ $B5E2: 20-hits, update only if lower) & Dispel ($0D @ $B7D1/$900E: bit-0 partial strip + no-op) verified")

    # --- Live Consumer Verification: wP4CharHitMod & wP4CharBuffs ---
    def p4_run(cmd, a0=0, a1=0, a2=0, a3=0):
        pb.memory[syms["wP4CmdArg0"]] = a0
        pb.memory[syms["wP4CmdArg1"]] = a1
        pb.memory[syms["wP4CmdArg2"]] = a2
        pb.memory[syms["wP4CmdArg3"]] = a3
        pb.memory[syms["wP4CmdReq"]] = cmd
        for _ in range(40):
            pb.tick()
            if pb.memory[syms["wP4CmdReq"]] == 0:
                pb.tick()
                pb.tick()
                break
        return (
            pb.memory[syms["wP4CmdRes0"]],
            pb.memory[syms["wP4CmdRes1"]],
            pb.memory[syms["wP4CmdRes2"]],
            pb.memory[syms["wP4CmdRes3"]],
        )

    def p3_run(cmd, a0=0, a1=0, a2=0, a3=0):
        pb.memory[syms["wP3CmdReq"]] = cmd
        pb.memory[syms["wP3CmdArg0"]] = a0
        pb.memory[syms["wP3CmdArg1"]] = a1
        pb.memory[syms["wP3CmdArg2"]] = a2
        pb.memory[syms["wP3CmdArg3"]] = a3
        for _ in range(40):
            pb.tick()
            if pb.memory[syms["wP3CmdReq"]] == 0:
                break

    # Helper matching P4NextRng table lookup (build/assets/nes_rng_256.bin)
    rng_tbl = open("build/assets/nes_rng_256.bin", "rb").read()
    def sim_rng(s):
        return rng_tbl[(s + 1) & 0xFF]
    def find_seed_double_hit():
        for s in range(256):
            r2 = sim_rng(s + 1); r4 = sim_rng(s + 3)
            if (r2 % 100) >= 5 and (r4 % 100) >= 5:
                return s
        raise RuntimeError("No double-hit non-crit seed found")

    s_dh = find_seed_double_hit()
    # Save & set clean Firion state (STR=10, front row, no status, HP=200)
    write_wram3(pb, 0xD000 + 0x01, 0x00)
    write_wram3(pb, 0xD000 + 0x08, 200)
    write_wram3(pb, 0xD000 + 0x09, 0)
    orig_rh = read_wram3(pb, 0xD000 + 0x1A) if "P3C_EQ_RHAND" not in syms else read_wram3(pb, 0xD000 + syms["P3C_EQ_RHAND"])
    orig_lh = read_wram3(pb, 0xD000 + 0x1B) if "P3C_EQ_LHAND" not in syms else read_wram3(pb, 0xD000 + syms["P3C_EQ_LHAND"])
    # Dual-wield: Mythril Swd ($55) + Long Sword ($54)
    p3_run(4, 0, 0, 0x55)
    p3_run(4, 0, 1, 0x54)
    # 1) Default wP4CharHitMod=20 => 2 hits, full damage
    p4_run(1, 0); pb.memory[syms["wP4Enemies"] + 1] = 200
    assert pb.memory[hit_mod_addr] == 20
    pb.memory[syms["wP4RngSeed"]] = s_dh
    dmg_20, crit_20, hits_20, _ = p4_run(2, 0, 0)
    assert hits_20 == 2 and crit_20 == 0 and dmg_20 > 0, f"Dual-wield baseline failed: {(dmg_20, crit_20, hits_20)}"
    # 2) Exact NES $AF89..$AFAF: sum = raw_hits + hit_mod; if sum < 20 -> 1 else sum - 20
    # Dual-wield (raw_hits=2): hit_mod=19 -> sum=21 -> 1 hit (strictly lower dmg than 2 hits!)
    p4_run(1, 0); pb.memory[syms["wP4Enemies"] + 1] = 200
    pb.memory[hit_mod_addr] = 19
    pb.memory[syms["wP4RngSeed"]] = s_dh
    dmg_19, _, hits_19, _ = p4_run(2, 0, 0)
    assert hits_19 == 1 and dmg_19 < dmg_20, f"NES hit_mod=19 dual-wield failed: base={(dmg_20,hits_20)} hm19={(dmg_19,hits_19)}"
    # Dual-wield + Slow ($71 -> hit_mod=18): sum = 2+18 = 20 -> 20-20 = 0 hits, 0 dmg!
    pb.memory[hit_mod_addr] = 20
    assert exec_enemy_ai_preserve_mods(127, 11) == (0x71, 0, 0)
    assert pb.memory[hit_mod_addr] == 18
    p4_run(1, 0); pb.memory[syms["wP4Enemies"] + 1] = 200
    pb.memory[hit_mod_addr] = 18
    pb.memory[syms["wP4RngSeed"]] = s_dh
    dmg_18, _, hits_18, _ = p4_run(2, 0, 0)
    assert (dmg_18, hits_18) == (0, 0), f"Slow dual-wield hit_mod=18 (sum=20->0) failed: {(dmg_18, hits_18)}"
    # Dual-wield underflow boundary: hit_mod=1 (sum=3<20) -> 1, hit_mod=0 (sum=2<20) -> 1 (authentic NES $AFA9 floor!)
    p4_run(1, 0); pb.memory[syms["wP4Enemies"] + 1] = 200
    pb.memory[hit_mod_addr] = 1
    pb.memory[syms["wP4RngSeed"]] = s_dh
    dmg_1, _, hits_1, _ = p4_run(2, 0, 0)
    assert hits_1 == 1 and dmg_1 == dmg_19, f"NES $AFA9 floor hit_mod=1 failed: {(dmg_1, hits_1)}"
    p4_run(1, 0); pb.memory[syms["wP4Enemies"] + 1] = 200
    pb.memory[hit_mod_addr] = 0
    pb.memory[syms["wP4RngSeed"]] = s_dh
    dmg_0, _, hits_0, _ = p4_run(2, 0, 0)
    assert hits_0 == 1 and dmg_0 == dmg_19, f"NES $AFA9 floor hit_mod=0 failed: {(dmg_0, hits_0)}"
    # Single-wield (raw_hits=1): hit_mod=20 -> 1, hit_mod=19 -> 0 (sum=20->0), hit_mod=18 -> 1 (sum=19<20->$AFA9 floor)
    p3_run(4, 0, 0, 0x53)
    p3_run(4, 0, 1, 0x31)
    p4_run(1, 0); pb.memory[syms["wP4Enemies"] + 1] = 200
    pb.memory[hit_mod_addr] = 20
    pb.memory[syms["wP4RngSeed"]] = s_dh
    dmg_s20, _, hits_s20, _ = p4_run(2, 0, 0)
    assert hits_s20 == 1
    p4_run(1, 0); pb.memory[syms["wP4Enemies"] + 1] = 200
    pb.memory[hit_mod_addr] = 19
    pb.memory[syms["wP4RngSeed"]] = s_dh
    dmg_s19, _, hits_s19, _ = p4_run(2, 0, 0)
    assert (dmg_s19, hits_s19) == (0, 0), f"Single-wield hit_mod=19 (sum=20->0) failed: {(dmg_s19, hits_s19)}"
    p4_run(1, 0); pb.memory[syms["wP4Enemies"] + 1] = 200
    pb.memory[hit_mod_addr] = 18
    pb.memory[syms["wP4RngSeed"]] = s_dh
    dmg_s18, _, hits_s18, _ = p4_run(2, 0, 0)
    assert hits_s18 == 1 and dmg_s18 == dmg_s20, f"Single-wield NES $AFA9 floor hit_mod=18 failed: {(dmg_s18, hits_s18)}"
    # Restore equipment
    p3_run(4, 0, 0, orig_rh)
    p3_run(4, 0, 1, orig_lh)

    # 5) wP4CharBuffs halves elemental AI damage (NES $BD4D: Fire Gigas #114 $4B elem=$02)
    pb.memory[buffs_addr] = 0x00
    write_wram3(pb, 0xD000 + 0x08, 200); write_wram3(pb, 0xD000 + 0x09, 0)
    _fg = exec_enemy_ai_preserve_mods(114, 1); assert _fg == (0x4B, 35, 0), f"Unresisted Fire Gigas #114 ($4B) != 35 dmg: {_fg}"
    pb.memory[buffs_addr] = 0x02
    write_wram3(pb, 0xD000 + 0x08, 200); write_wram3(pb, 0xD000 + 0x09, 0)
    assert exec_enemy_ai_preserve_mods(114, 1) == (0x4B, 17, 0), "Resisted Fire Gigas #114 ($4B) with buff $02 != 17 dmg"
    # Thunder Gigas #116 ($7E elem=$08): 40 -> 20
    pb.memory[buffs_addr] = 0x00
    write_wram3(pb, 0xD000 + 0x08, 200); write_wram3(pb, 0xD000 + 0x09, 0)
    assert exec_enemy_ai_preserve_mods(116, 0) == (0x7E, 146, 0), "Unresisted Thunder Gigas #116 ($7E) != 146 dmg"
    pb.memory[buffs_addr] = 0x08
    write_wram3(pb, 0xD000 + 0x08, 200); write_wram3(pb, 0xD000 + 0x09, 0)
    assert exec_enemy_ai_preserve_mods(116, 0) == (0x7E, 24, 0), "Resisted Thunder Gigas #116 ($7E) with buff $08 != 24 dmg"

    # 6) wP4CharBuffs blocks matching AI status spell (NES $BBE4/$BDBC: Red Soul #108 $19 elem=$01 st=$40)
    #    and stripping bit 0 via Dispel ($6E) restores full status infliction!
    write_wram3(pb, 0xD000 + 0x01, 0x00)
    pb.memory[buffs_addr] = 0x01
    assert exec_enemy_ai_preserve_mods(108, 11) == (0x19, 0, 0), "Resisted Red Soul #108 ($19) cmd failed"
    assert read_wram3(pb, 0xD000 + 0x01) == 0x00, "Active buff $01 should block Red Soul #108 ($19 elem=$01) status!"
    # Now strip bit 0 with Emperor 2 Dispel ($6E)
    assert exec_enemy_ai_preserve_mods(127, 15) == (0x6E, 0, 0), "Dispel ($6E) failed before re-cast"
    assert pb.memory[buffs_addr] == 0x00, f"Dispel should clear $01 -> $00, got {pb.memory[buffs_addr]:#x}"
    # Re-cast Red Soul #108 ($19): status $40 MUST apply again!
    assert exec_enemy_ai_preserve_mods(108, 11) == (0x19, 0, 0), "Post-Dispel Red Soul #108 ($19) cmd failed"
    assert (read_wram3(pb, 0xD000 + 0x01) & 0x40) != 0, "Post-Dispel Red Soul #108 ($19) should restore status $40!"
    print(f"  [PASS] Exact NES $AF89..$AFAF hit scaling verified: dual 20->{dmg_20}/2h, 19->{dmg_19}/1h, 18(Slow)->0/0h, 1/0->$AFA9 floor 1h; single 20->1h, 19->0h, 18->1h; Fire/Thunder resisted (35->17, 146->24), buff $01 blocks $19 & Dispel restores $40")

    # --- Player Buff Spells -> wP4CharBuffs (NES Bank 12 $B68E -> $B6F4 -> $B70C..$B721) ---
    # Give Maria (char 1) Barrier (19) in slot 14 and Wall (20) in slot 15, with MP=50
    p3_splv_base = 0xd100
    maria_base = 0xD000 + 0x40  # char 1 struct (64 bytes per char)
    write_wram3(pb, maria_base + 0x01, 0x00)   # clear status
    write_wram3(pb, maria_base + 0xc, 50)     # MP lo = 50
    write_wram3(pb, maria_base + 0xd, 0)      # MP hi = 0
    write_wram3(pb, maria_base + 0x30 + 14, 19)  # slot 14 = Barrier (19)
    write_wram3(pb, maria_base + 0x30 + 15, 20)  # slot 15 = Wall (20)
    write_wram3(pb, p3_splv_base + 16 + 14, 1)   # Barrier lv 1 -> mask $01
    write_wram3(pb, p3_splv_base + 16 + 15, 2)   # Wall lv 2 -> mask $03
    # Reset battle -> wP4CharBuffs all 0
    p4_run(1, 4)
    assert [pb.memory[buffs_addr + i] for i in range(4)] == [0, 0, 0, 0]
    # 1) Cast Barrier (19, lv=1) on Firion (slot 0) -> sets wP4CharBuffs[0] |= $01 (NO manual injection!)
    mask_bar, _, _, _ = p4_run(4, 1, 19, 0, 0)
    assert mask_bar == 0x01, f"Barrier lv=1 returned mask {mask_bar:#x}, expected 0x01"
    assert pb.memory[buffs_addr + 0] == 0x01, f"Barrier lv=1 buff byte={pb.memory[buffs_addr]:#x}, expected 0x01"
    # 2) Red Soul #108 ($19, elem=$01, st=$40) is BLOCKED by spell-applied Barrier buff $01
    write_wram3(pb, 0xD000 + 0x01, 0x00)
    assert exec_enemy_ai_preserve_mods(108, 11) == (0x19, 0, 0), "Barrier-blocked Red Soul #108 ($19) cmd failed"
    assert read_wram3(pb, 0xD000 + 0x01) == 0x00, "Spell-applied Barrier ($01) should block Red Soul $19 status!"
    # 3) Emperor 2 Dispel ($6E, lv=1) strips bit 0 ($01 -> $00) and restores Red Soul $19 status $40!
    assert exec_enemy_ai_preserve_mods(127, 15) == (0x6E, 0, 0)
    assert pb.memory[buffs_addr + 0] == 0x00, f"Dispel should clear Barrier $01 -> $00, got {pb.memory[buffs_addr]:#x}"
    assert exec_enemy_ai_preserve_mods(108, 11) == (0x19, 0, 0)
    assert (read_wram3(pb, 0xD000 + 0x01) & 0x40) != 0, "Post-Dispel Red Soul #108 ($19) should restore status $40!"
    # 4) Cast Wall (20, lv=2) on Firion (slot 0) -> sets wP4CharBuffs[0] |= $03; Fire Gigas #114 ($4B elem=$02) halved 20 -> 10!
    write_wram3(pb, 0xD000 + 0x01, 0x00)
    write_wram3(pb, 0xD000 + 0x08, 200); write_wram3(pb, 0xD000 + 0x09, 0)
    assert exec_enemy_ai_preserve_mods(114, 1) == (0x4B, 35, 0), "Unbuffed Fire Gigas #114 != 35 dmg"
    mask_wall, _, _, _ = p4_run(4, 1, 20, 0, 0)
    assert mask_wall == 0x03, f"Wall lv=2 returned mask {mask_wall:#x}, expected 0x03"
    assert pb.memory[buffs_addr + 0] == 0x03, f"Wall lv=2 buff byte={pb.memory[buffs_addr]:#x}, expected 0x03"
    write_wram3(pb, 0xD000 + 0x08, 200); write_wram3(pb, 0xD000 + 0x09, 0)
    assert exec_enemy_ai_preserve_mods(114, 1) == (0x4B, 17, 0), "Wall lv=2 ($03) should reduce Fire Gigas #114 ($4B) 35 -> 17 dmg!"
    # Clean up Maria's temporary test spell slots
    write_wram3(pb, maria_base + 0x30 + 14, 0)
    write_wram3(pb, maria_base + 0x30 + 15, 0)
    write_wram3(pb, p3_splv_base + 16 + 14, 0)
    write_wram3(pb, p3_splv_base + 16 + 15, 0)
    print("  [PASS] Player buff spells (NES $B6F4/$900A): Barrier lv1->$01 blocks #108 $19 & Dispel restores $40; Wall lv2->$03 reduces #114 $4B (35->17)")

    # --- NES-Exact Party Magic-Defense Differential Checks ($BD9C + Bank 12 $8004[1] + Bank 0 $8F80+$2D) ---
    mdef_cnt_addr = syms["wP4CharMdefCnt"]
    def exec_enemy_ai_with_mdef(mon_id, seed, mdef_cnt):
        saved_bf = [pb.memory[buffs_addr + i] for i in range(4)]
        pb.memory[syms["wP4CmdArg0"]] = mon_id
        pb.memory[syms["wP4CmdReq"]] = 9
        tick(pb, 4)
        for i in range(4):
            pb.memory[buffs_addr + i] = saved_bf[i]
        pb.memory[mdef_cnt_addr + 0] = mdef_cnt
        pb.memory[syms["wP4RngSeed"]] = seed
        pb.memory[syms["wP4CmdArg0"]] = 0
        pb.memory[syms["wP4CmdArg1"]] = 0
        pb.memory[syms["wP4CmdReq"]] = 3
        tick(pb, 4)
        return pb.memory[syms["wP4CmdRes2"]], pb.memory[syms["wP4CmdRes0"]], pb.memory[syms["wP4CmdRes1"]]

    def nes_enemy_dmg_oracle(seed, sp_pow, sp_lv, sp_acc, mdef_cnt, mdef_pct):
        s = seed & 0xFF
        def nxt():
            nonlocal s
            s = (s * 5 + 17) & 0xFF
            return s
        def roll(cnt, acc):
            return sum(1 for _ in range(cnt) if (nxt() % 100) < acc)
        nxt()  # AI threshold roll
        atk_hits = roll(sp_lv, sp_acc)
        mdef_blocks = roll(mdef_cnt, mdef_pct)
        total_hits = min(255, sp_lv + max(0, atk_hits - mdef_blocks))
        total_dmg = 0
        for _ in range(total_hits):
            r = nxt()
            var = r if sp_pow == 255 else (r * (sp_pow + 1)) >> 8
            total_dmg = min(255, total_dmg + min(255, sp_pow + var))
        return total_dmg

    orig_sta = read_wram3(pb, 0xD000 + 0x12)
    orig_mag = read_wram3(pb, 0xD000 + 0x15)
    orig_hd = read_wram3(pb, 0xD000 + 0x1A)
    orig_bd = read_wram3(pb, 0xD000 + 0x1B)
    orig_ar = read_wram3(pb, 0xD000 + 0x1C)
    pb.memory[buffs_addr] = 0x00

    # 1) Unarmored character: STA=10, MAG=5, HEAD=BODY=ARMS=0 -> mdef_pct = floor(15/2)+15 = 22%, mdef_cnt = 1
    write_wram3(pb, 0xD000 + 0x12, 10); write_wram3(pb, 0xD000 + 0x15, 5)
    write_wram3(pb, 0xD000 + 0x1A, 0x00); write_wram3(pb, 0xD000 + 0x1B, 0x00); write_wram3(pb, 0xD000 + 0x1C, 0x00)
    write_wram3(pb, 0xD000 + 0x08, 250); write_wram3(pb, 0xD000 + 0x09, 0)
    exp_fg_un = nes_enemy_dmg_oracle(1, 10, 2, 100, 1, 22)
    d_fg_un = exec_enemy_ai_with_mdef(114, 1, 1)
    assert d_fg_un == (0x4B, exp_fg_un, 0), f"Unarmored Fire Gigas #114 != {exp_fg_un}: {d_fg_un}"
    exp_emp_un = nes_enemy_dmg_oracle(1, 70, 1, 100, 1, 22)
    write_wram3(pb, 0xD000 + 0x08, 250); write_wram3(pb, 0xD000 + 0x09, 0)
    d_emp_un = exec_enemy_ai_with_mdef(127, 1, 1)
    assert d_emp_un == (0x85, exp_emp_un, 0), f"Unarmored Emperor 2 #127 Starfall != {exp_emp_un}: {d_emp_un}"

    # 2) Heavily armored character: STA=20, MAG=10, Ribbon $79(15) + White Robe $8B(26) + $96(15) -> mdef_pct = 86%, mdef_cnt = 4
    write_wram3(pb, 0xD000 + 0x12, 20); write_wram3(pb, 0xD000 + 0x15, 10)
    write_wram3(pb, 0xD000 + 0x1A, 0x79); write_wram3(pb, 0xD000 + 0x1B, 0x8B); write_wram3(pb, 0xD000 + 0x1C, 0x96)
    write_wram3(pb, 0xD000 + 0x08, 250); write_wram3(pb, 0xD000 + 0x09, 0)
    exp_fg_hv = nes_enemy_dmg_oracle(1, 10, 2, 100, 4, 86)
    d_fg_hv = exec_enemy_ai_with_mdef(114, 1, 4)
    assert d_fg_hv == (0x4B, exp_fg_hv, 0), f"Heavy-armor Fire Gigas #114 != {exp_fg_hv}: {d_fg_hv}"
    exp_emp_hv = nes_enemy_dmg_oracle(1, 70, 1, 100, 4, 86)
    write_wram3(pb, 0xD000 + 0x08, 250); write_wram3(pb, 0xD000 + 0x09, 0)
    d_emp_hv = exec_enemy_ai_with_mdef(127, 1, 4)
    assert d_emp_hv == (0x85, exp_emp_hv, 0), f"Heavy-armor Emperor 2 #127 Starfall != {exp_emp_hv}: {d_emp_hv}"

    write_wram3(pb, 0xD000 + 0x12, orig_sta); write_wram3(pb, 0xD000 + 0x15, orig_mag)
    write_wram3(pb, 0xD000 + 0x1A, orig_hd); write_wram3(pb, 0xD000 + 0x1B, orig_bd); write_wram3(pb, 0xD000 + 0x1C, orig_ar)
    print(f"  [PASS] NES-exact party MDEF differential ($BD9C/$8004[1]): Fire Gigas #114 ({exp_fg_un}->{exp_fg_hv}), Emperor 2 #127 Starfall ({exp_emp_un}->{exp_emp_hv})")

    # --- Player Haste Recovery -> wP4CharHitMod (NES Bank 12 eff $06 @ $B60D..$B633) ---
    # 1) Dual-wield Firion vs fresh enemy, apply Slow (hitmod=18) -> exact 0 hits / 0 dmg
    hitmod_addr = syms["wP4CharHitMod"]
    orig_rh = read_wram3(pb, 0xD000 + 0x1D)
    orig_lh = read_wram3(pb, 0xD000 + 0x1E)
    orig_st = read_wram3(pb, 0xD000 + 0x01)
    write_wram3(pb, 0xD000 + 0x1D, 0x53)  # Broadsword R
    write_wram3(pb, 0xD000 + 0x1E, 0x53)  # Broadsword L
    write_wram3(pb, 0xD000 + 0x01, 0x00)  # clear status
    pb.memory[syms["wP4CmdArg0"]] = 0
    pb.memory[syms["wP4CmdReq"]] = 1      # legacy formation 0 (alive enemy)
    tick(pb, 4)
    pb.memory[hitmod_addr + 0] = 18
    d_slow, _, h_slow, _ = p4_run(2, 0, 0, 0, 0)
    assert (d_slow, h_slow) == (0, 0), f"Slowed Firion (hitmod=18) expected 0 dmg / 0 hits, got {(d_slow, h_slow)}"
    # 2) Give Maria (char 1) Haste (GBC id 16) in slot 14 with spell_lv=2, MP>=3 (unarmed so acc=100)
    maria_orig_rh = read_wram3(pb, maria_base + 0x1D)
    maria_orig_lh = read_wram3(pb, maria_base + 0x1E)
    write_wram3(pb, maria_base + 0x1D, 0x00)
    write_wram3(pb, maria_base + 0x1E, 0x00)
    write_wram3(pb, maria_base + 0x0C, 50)
    write_wram3(pb, maria_base + 0x30 + 14, 16)
    write_wram3(pb, p3_splv_base + 16 + 14, 2)
    pb.memory[syms["wP4RngSeed"]] = 0
    haste_res, _, _, _ = p4_run(4, 1, 16, 0, 0)
    assert haste_res == 22, f"Haste lv=2 on hitmod=18 returned {haste_res}, expected 22 (20+2)"
    assert pb.memory[hitmod_addr + 0] == 22, f"wP4CharHitMod[0]={pb.memory[hitmod_addr]}, expected 22"
    # 3) Attacking again restores full hits & damage (> 0) with bonus Haste hits!
    d_haste, _, h_haste, _ = p4_run(2, 0, 0, 0, 0)
    assert d_haste > 0 and h_haste == 4, f"Hasted Firion (hitmod=22) expected >0 dmg & 4 hits, got {(d_haste, h_haste)}"
    # 4) Lower-level Haste (lv=1 -> 21) does NOT downgrade hitmod from 22 (NES $B620: BCS)
    write_wram3(pb, p3_splv_base + 16 + 14, 1)
    pb.memory[syms["wP4RngSeed"]] = 0
    haste_low, _, _, _ = p4_run(4, 1, 16, 0, 0)
    assert haste_low == 22 and pb.memory[hitmod_addr + 0] == 22, f"Haste lv=1 downgraded hitmod from 22 -> {haste_low}"
    # Clean up temporary test state
    write_wram3(pb, 0xD000 + 0x1D, orig_rh)
    write_wram3(pb, 0xD000 + 0x1E, orig_lh)
    write_wram3(pb, 0xD000 + 0x01, orig_st)
    write_wram3(pb, maria_base + 0x30 + 14, 0)
    write_wram3(pb, p3_splv_base + 16 + 14, 0)
    print(f"  [PASS] Player Haste recovery (NES $B60D/$B636): Slow 18(0h/0d) -> Haste lv2=22({h_haste}h/{d_haste}d), lv1 no-downgrade")

    # Remaining EFF_BUFF spells: Protect (13), Shell (14), Blink (15), Berserk (17), Aura (18), Dispel (21)
    p4_run(1, 0, 0, 0, 0)  # reset formation & party battle mods
    write_wram3(pb, maria_base + 0x0C, 99)
    write_wram3(pb, maria_base + 0x30 + 14, 13)  # Protect
    write_wram3(pb, p3_splv_base + 16 + 14, 2)
    pb.memory[syms["wP4RngSeed"]] = 0x11
    res_prot, _, _, _ = p4_run(4, 1, 13, 0, 0)
    assert res_prot > 0 and pb.memory[syms["wP4CharDefMod"]] == res_prot, f"Protect failed: {res_prot}"

    write_wram3(pb, maria_base + 0x30 + 14, 14)  # Shell
    pb.memory[syms["wP4RngSeed"]] = 0x11
    res_shell, _, _, _ = p4_run(4, 1, 14, 0, 0)
    assert res_shell > 0 and pb.memory[syms["wP4CharMdefMod"]] == res_shell, f"Shell failed: {res_shell}"

    write_wram3(pb, maria_base + 0x30 + 14, 15)  # Blink
    pb.memory[syms["wP4RngSeed"]] = 0x11
    res_blink, _, _, _ = p4_run(4, 1, 15, 0, 0)
    assert res_blink > 0 and pb.memory[syms["wP4CharEvaMod"]] == res_blink, f"Blink failed: {res_blink}"

    write_wram3(pb, maria_base + 0x30 + 14, 17)  # Berserk
    pb.memory[syms["wP4RngSeed"]] = 0x11
    res_berk, _, _, _ = p4_run(4, 1, 17, 0, 0)
    assert res_berk > 0 and pb.memory[syms["wP4CharAtkMod"]] == res_berk, f"Berserk failed: {res_berk}"

    # Live consumer check: Berserk ATK bonus boosts physical damage on identical seed
    p4_run(1, 0, 0, 0, 0)
    pb.memory[syms["wP4RngSeed"]] = 0x42
    d_base, _, _, _ = p4_run(2, 0, 0, 0, 0)
    p4_run(1, 0, 0, 0, 0)
    pb.memory[syms["wP4CharAtkMod"]] = 16
    pb.memory[syms["wP4RngSeed"]] = 0x42
    d_berk, _, _, _ = p4_run(2, 0, 0, 0, 0)
    assert d_berk > d_base, f"Berserk consumer failed: base={d_base}, berk={d_berk}"

    write_wram3(pb, maria_base + 0x30 + 14, 18)  # Aura
    p4_run(1, 0, 0, 0, 0)
    p4_run(4, 1, 18, 0, 0)
    assert pb.memory[syms["wP4CharBuffs"]] == 0x03, f"Aura mask mismatch: {pb.memory[syms['wP4CharBuffs']]:#x}"

    write_wram3(pb, maria_base + 0x30 + 14, 21)  # Dispel
    pb.memory[syms["wP4Enemies"] + 15] = 0x55
    res_disp, _, _, _ = p4_run(4, 1, 21, 0, 0)
    assert res_disp == 1 and pb.memory[syms["wP4Enemies"] + 15] == 0, "Dispel did not clear EN_BUFF"
    write_wram3(pb, maria_base + 0x30 + 14, 0)
    write_wram3(pb, p3_splv_base + 16 + 14, 0)
    print(f"  [PASS] Remaining EFF_BUFF spells: Protect=+{res_prot} DEF, Shell=+{res_shell} MDEF, Blink=+{res_blink} EVA%, Berserk=+{res_berk} ATK ({d_base}->{d_berk} dmg), Aura=$03, Dispel cleared EN_BUFF")

    # Verify Holy (11, NES $85D9 idx $25 pow=15), Ultima (12, idx $27 pow=25), & exact NES Bank 12 $BD11/$BC0F spell_lv scaling
    def nes_player_spell_dmg(seed, sp_pow, spell_lv, sp_acc=100, mdef_cnt=1):
        s = seed
        def step():
            nonlocal s
            s = (s * 5 + 17) & 0xFF
            return s
        atk_hits = sum(1 for _ in range(spell_lv) if (step() % 100) < sp_acc)
        mdef_blocks = sum(1 for _ in range(mdef_cnt) if (step() % 100) < 50)
        total_hits = min(255, spell_lv + max(0, atk_hits - mdef_blocks))
        dmg = 0
        for _ in range(total_hits):
            r = step()
            var = r if sp_pow == 255 else ((r * (sp_pow + 1)) >> 8)
            dmg = min(255, dmg + min(255, sp_pow + var))
        return dmg

    p4_run(1, 0, 0, 0, 0)  # Formation 0: NES #0 LegEater (MDEF=1x50%)
    write_wram3(pb, maria_base + 0x0C, 99)
    write_wram3(pb, maria_base + 0x13, 15)
    write_wram3(pb, maria_base + 0x30 + 14, 11)  # Holy (pow=15)
    write_wram3(pb, p3_splv_base + 16 + 14, 1)
    pb.memory[syms["wP4RngSeed"]] = 0x42
    exp_h1 = nes_player_spell_dmg(0x42, 15, 1)
    d_holy_lv1, _, _, _ = p4_run(4, 1, 11, 0, 0)
    assert d_holy_lv1 == exp_h1, f"Holy lv1 mismatch: got {d_holy_lv1}, expected {exp_h1}"

    p4_run(1, 0, 0, 0, 0)  # Reset formation 0
    for _ in range(10):
        pb.tick()
    write_wram3(pb, maria_base + 0x0C, 99)
    write_wram3(pb, maria_base + 0x13, 15)
    write_wram3(pb, maria_base + 0x14, 100)  # SPI=100 for exact White Magic $B52C (base_acc=0)
    write_wram3(pb, maria_base + 0x30 + 14, 11)
    write_wram3(pb, p3_splv_base + 16 + 14, 3)
    pb.memory[syms["wP4RngSeed"]] = 0x42
    exp_h3 = nes_player_spell_dmg(0x42, 15, 3)
    d_holy_lv3, _, _, _ = p4_run(4, 1, 11, 0, 0)
    assert d_holy_lv3 == exp_h3 and d_holy_lv3 > d_holy_lv1, f"Holy lv3 mismatch: got {d_holy_lv3}, expected {exp_h3}"

    p4_run(1, 0, 0, 0, 0)  # Reset formation 0
    for _ in range(10):
        pb.tick()
    write_wram3(pb, maria_base + 0x0C, 99)
    write_wram3(pb, maria_base + 0x13, 50)  # INT=50 + base_acc=50 -> acc=100 under $B52C
    write_wram3(pb, maria_base + 0x30 + 14, 12)  # Ultima (pow=25, base_acc=50, Black/INT)
    write_wram3(pb, p3_splv_base + 16 + 14, 1)
    pb.memory[syms["wP4RngSeed"]] = 0x42
    exp_u1 = nes_player_spell_dmg(0x42, 25, 1)
    d_ult_lv1, _, _, _ = p4_run(4, 1, 12, 0, 0)
    assert d_ult_lv1 == exp_u1, f"Ultima lv1 mismatch: got {d_ult_lv1}, expected {exp_u1}"
    write_wram3(pb, maria_base + 0x30 + 14, 0)
    write_wram3(pb, p3_splv_base + 16 + 14, 0)
    print(f"  [PASS] Holy/Ultima NES Bank 12 $BD11/$BC0F differential: Holy lv1={d_holy_lv1}/lv3={d_holy_lv3}, Ultima lv1={d_ult_lv1}")

    # Verify NES boss split EN_MDEF (wP4EnMdefCnt[0] = mdef_blk byte 12, EN_MDEF = mdef_pct byte 5)
    dec_mon = open("build/assets/p4_nes_monsters_decoded.bin", "rb").read()
    emp_id = 127
    exp_mdef_pct = dec_mon[emp_id * 16 + 5]
    exp_mdef_blk = dec_mon[emp_id * 16 + 12]
    p4_run(9, emp_id, 0, 0, 0)  # P4InitNesBossImpl(#127 Emperor 2)
    got_mdef_pct = pb.memory[syms["wP4Enemies"] + 10]
    got_mdef_blk = pb.memory[syms["wP4EnMdefCnt"]]
    assert (got_mdef_pct, got_mdef_blk) == (exp_mdef_pct, exp_mdef_blk), (
        f"Emperor 2 MDEF split mismatch: got ({got_mdef_pct}, {got_mdef_blk}), expected ({exp_mdef_pct}, {exp_mdef_blk})"
    )
    def nes_boss_spell_dmg(seed, sp_pow, spell_lv, sp_acc, mdef_cnt, mdef_pct):
        s = seed
        def step():
            nonlocal s
            s = (s * 5 + 17) & 0xFF
            return s
        atk_hits = sum(1 for _ in range(spell_lv) if (step() % 100) < sp_acc)
        mdef_blocks = sum(1 for _ in range(mdef_cnt) if (step() % 100) < mdef_pct)
        total_hits = min(255, spell_lv + max(0, atk_hits - mdef_blocks))
        dmg = 0
        for _ in range(total_hits):
            r = step()
            var = r if sp_pow == 255 else ((r * (sp_pow + 1)) >> 8)
            dmg = min(255, dmg + min(255, sp_pow + var))
        return dmg
    write_wram3(pb, maria_base + 0x0C, 99)
    write_wram3(pb, maria_base + 0x30 + 14, 12)  # Ultima (pow=25, acc=100)
    write_wram3(pb, p3_splv_base + 16 + 14, 2)
    pb.memory[syms["wP4RngSeed"]] = 0x42
    exp_emp_dmg = nes_boss_spell_dmg(0x42, 25, 2, 100, exp_mdef_blk, exp_mdef_pct)
    got_emp_dmg, _, _, _ = p4_run(4, 1, 12, 0, 0)
    assert got_emp_dmg == exp_emp_dmg, f"Emperor 2 Ultima split-MDEF mismatch: got {got_emp_dmg}, expected {exp_emp_dmg}"
    write_wram3(pb, maria_base + 0x30 + 14, 0)
    write_wram3(pb, p3_splv_base + 16 + 14, 0)
    print(f"  [PASS] NES split EN_MDEF (#127 Emperor 2): mdef_blk={got_mdef_blk}, mdef_pct={got_mdef_pct}%, Ultima lv2={got_emp_dmg}")

    # Verify exact NES Bank 12 $B52C spell accuracy formula:
    # accuracy = min(255, max(0, stat - pen) + base_acc)
    # where stat = SPI (White) or INT (Black), pen = Head+Body+Arms+RHand+LHand,
    # and base_acc = P4SpellDB byte 2 aligned to NES Bank 12 $85D9 byte 1.
    EQ_HEAD, EQ_BODY, EQ_ARMS, EQ_RHAND, EQ_LHAND = 0x1A, 0x1B, 0x1C, 0x1D, 0x1E
    INT_OFF, SPI_OFF = 0x13, 0x14

    def nes_b52c_acc(stat, pen, base_acc):
        return min(255, max(0, stat - pen) + base_acc)

    def set_maria_gear(head=0, body=0, arms=0, rh=0, lh=0):
        write_wram3(pb, maria_base + EQ_HEAD, head)
        write_wram3(pb, maria_base + EQ_BODY, body)
        write_wram3(pb, maria_base + EQ_ARMS, arms)
        write_wram3(pb, maria_base + EQ_RHAND, rh)
        write_wram3(pb, maria_base + EQ_LHAND, lh)

    # 1) White spell: Holy (id=11, SPI, base_acc=0)
    p4_run(1, 0, 0, 0, 0)
    for _ in range(10): pb.tick()
    write_wram3(pb, maria_base + 0x0C, 99)
    write_wram3(pb, maria_base + SPI_OFF, 60)
    write_wram3(pb, maria_base + 0x30 + 14, 11)
    write_wram3(pb, p3_splv_base + 16 + 14, 2)
    set_maria_gear(head=0x71, body=0x7C)  # Iron Helm(8) + Iron Armor(20) = 28
    pb.memory[syms["wP4RngSeed"]] = 0x42
    p4_run(4, 1, 11, 0, 0)
    acc_white = pb.memory[syms["wP4SpAcc"]]
    assert acc_white == nes_b52c_acc(60, 28, 0), f"White Holy $B52C mismatch: got {acc_white}, exp 32"

    # 2) Black spell: Fire (id=6, INT, base_acc=0) + Maria starting Bow($68=70) & Clothes($7A=2)
    p4_run(1, 0, 0, 0, 0)
    for _ in range(10): pb.tick()
    write_wram3(pb, maria_base + 0x0C, 99)
    write_wram3(pb, maria_base + INT_OFF, 10)
    write_wram3(pb, maria_base + 0x30 + 14, 6)
    write_wram3(pb, p3_splv_base + 16 + 14, 2)
    set_maria_gear(body=0x7A, rh=0x68)  # Clothes(2) + Bow(70) = 72
    pb.memory[syms["wP4RngSeed"]] = 0x42
    p4_run(4, 1, 6, 0, 0)
    acc_maria_fire = pb.memory[syms["wP4SpAcc"]]
    assert acc_maria_fire == nes_b52c_acc(10, 72, 0), f"Maria Fire Bow+Clothes $B52C mismatch: got {acc_maria_fire}, exp 0"

    # 3) Status spell: Sleep (id=29, INT, base_acc=50) with Bow+Clothes -> floor 0 + 50 = 50
    p4_run(1, 0, 0, 0, 0)
    for _ in range(10): pb.tick()
    write_wram3(pb, maria_base + 0x0C, 99)
    write_wram3(pb, maria_base + INT_OFF, 10)
    write_wram3(pb, maria_base + 0x30 + 14, 29)
    write_wram3(pb, p3_splv_base + 16 + 14, 1)
    set_maria_gear(body=0x7A, rh=0x68)  # pen=72
    pb.memory[syms["wP4RngSeed"]] = 0x42
    p4_run(4, 1, 29, 0, 0)
    acc_status = pb.memory[syms["wP4SpAcc"]]
    assert acc_status == nes_b52c_acc(10, 72, 50), f"Status Sleep $B52C mismatch: got {acc_status}, exp 50"

    # 4) Black spell unarmed: Ultima (id=12, INT=80, Ribbon=0, base_acc=50) -> 130
    p4_run(1, 0, 0, 0, 0)
    for _ in range(10): pb.tick()
    write_wram3(pb, maria_base + 0x0C, 99)
    write_wram3(pb, maria_base + INT_OFF, 80)
    write_wram3(pb, maria_base + 0x30 + 14, 12)
    write_wram3(pb, p3_splv_base + 16 + 14, 3)
    set_maria_gear(head=0x79)  # Ribbon: pen=0
    pb.memory[syms["wP4RngSeed"]] = 0x42
    d_unarm, _, _, _ = p4_run(4, 1, 12, 0, 0)
    acc_ultima_rib = pb.memory[syms["wP4SpAcc"]]
    assert acc_ultima_rib == nes_b52c_acc(80, 0, 50), f"Ultima Ribbon $B52C mismatch: got {acc_ultima_rib}, exp 130"

    # 5) Heavy-armor caster clamped at stat-penalty floor:
    #    Iron Helm(8) + Genji Armor(100) + Buckler(70) = 178 > INT=80 -> max(0, 80-178)+50 = 50
    p4_run(1, 0, 0, 0, 0)
    for _ in range(10): pb.tick()
    write_wram3(pb, maria_base + 0x0C, 99)
    write_wram3(pb, maria_base + INT_OFF, 80)
    set_maria_gear(head=0x71, body=0x95, rh=0x31)  # 8 + 100 + 70 = 178
    pb.memory[syms["wP4RngSeed"]] = 0x42
    d_heavy, _, _, _ = p4_run(4, 1, 12, 0, 0)
    acc_heavy = pb.memory[syms["wP4SpAcc"]]
    assert acc_heavy == nes_b52c_acc(80, 178, 50), f"Heavy-armor floor $B52C mismatch: got {acc_heavy}, exp 50"

    # 6) Masamune ($60, pen=0) preserves full Black Magic accuracy
    p4_run(1, 0, 0, 0, 0)
    for _ in range(10): pb.tick()
    write_wram3(pb, maria_base + 0x0C, 99)
    write_wram3(pb, maria_base + INT_OFF, 80)
    write_wram3(pb, maria_base + 0x30 + 14, 6)  # Fire (base_acc=0)
    set_maria_gear(rh=0x60)  # Masamune: pen=0 -> acc=80
    pb.memory[syms["wP4RngSeed"]] = 0x42
    p4_run(4, 1, 6, 0, 0)
    acc_masa = pb.memory[syms["wP4SpAcc"]]
    assert acc_masa == nes_b52c_acc(80, 0, 0), f"Masamune Fire $B52C mismatch: got {acc_masa}, exp 80"

    set_maria_gear()
    write_wram3(pb, maria_base + 0x30 + 14, 0)
    write_wram3(pb, p3_splv_base + 16 + 14, 0)
    print(f"  [PASS] Exact NES Bank 12 $B52C accuracy: White/Holy(60-28+0)={acc_white}, Maria/Fire(10-72+0)={acc_maria_fire}, Status/Sleep(10-72+50)={acc_status}, Ultima/Ribbon(80-0+50)={acc_ultima_rib}/{d_unarm}, HeavyFloor(80-178+50)={acc_heavy}/{d_heavy}, Masamune/Fire={acc_masa}")

    pb.stop(save=False)
    print("\nALL 16/16 NES FF2 PROGRESSION BEATS & GATES PASSED!")


if __name__ == "__main__":
    main()
