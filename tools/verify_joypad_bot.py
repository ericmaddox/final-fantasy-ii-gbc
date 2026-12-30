#!/usr/bin/env python3
"""Strict zero-injection joypad-only playthrough bot (New Game -> as far as live joypad allows).

HARD RULE: ZERO writes to WRAM/SRAM/registers for gameplay progression, state injection,
teleports, or skipping fights. Every game action happens exclusively via PyBoy joypad inputs
(pb.button_press / pb.button_release / pb.tick). Read-only memory inspection is used solely
for navigation sensing and per-beat invariant assertions. (SVBK $FF70 is saved/restored only to
read WRAM bank 3 P3/P7 flags in PyBoy.)

Screenshots are written to git-ignored build/evidence/joypad_bot/ (never committed).

Usage:
  python3 tools/verify_joypad_bot.py                  # Run against build/ff2gbc.gbc
  python3 tools/verify_joypad_bot.py --rom <path>     # Run against alternate ROM (e.g. negative control)
  python3 tools/verify_joypad_bot.py --no-screenshots # Skip saving PNGs
"""
import argparse
import hashlib
import os
import sys
import time
from collections import deque
import verify_p1 as p1
from pyboy import PyBoy

DEFAULT_ROM = "build/ff2gbc.gbc"
SYM_PATH = "build/ff2gbc.sym"
OUT_DIR = "build/evidence/joypad_bot"

# Canonical WRAM3 P3/P7 addresses (src/constants.inc)
P3_PARTY_BASE = 0xD000
P3C_SIZE = 64
P3C_HP_LO = 0x08
P3C_HP_HI = 0x09
P3C_MAXHP_LO = 0x0A
P3C_MAXHP_HI = 0x0B
P3C_MP_LO = 0x0C
P3C_MP_HI = 0x0D
P3C_MAXMP_LO = 0x0E
P3C_MAXMP_HI = 0x0F

P7_FLAGS_LO = 0xD1F1
P7_FLAGS_HI = 0xD1F2
P7_KEY_LO = 0xD1F4
P7_KEY_HI = 0xD1F5
P7_KW_LO = 0xD1F6
P7_STAGE = 0xD1FF
P7_WORLD_FLAGS = 0xD200
P7_ACTIVE_GUEST = 0xD201


def load_syms():
    syms = {}
    with open(SYM_PATH) as f:
        for line in f:
            line = line.strip()
            if ":" in line and " " in line:
                addr, name = line.split(" ", 1)
                syms[name.strip()] = int(addr.split(":")[1], 16)
    return syms


def read_wram3(pb, addr):
    old = pb.memory[0xFF70]
    pb.memory[0xFF70] = 3
    val = pb.memory[addr]
    pb.memory[0xFF70] = old
    return val


def read_party_hp_mp(pb):
    """Read-only snapshot of HP/MaxHP and MP/MaxMP for P3 slots 0..3."""
    old = pb.memory[0xFF70]
    pb.memory[0xFF70] = 3
    out = []
    for i in range(4):
        b = P3_PARTY_BASE + i * P3C_SIZE
        hp = pb.memory[b + P3C_HP_LO] | (pb.memory[b + P3C_HP_HI] << 8)
        mhp = pb.memory[b + P3C_MAXHP_LO] | (pb.memory[b + P3C_MAXHP_HI] << 8)
        mp = pb.memory[b + P3C_MP_LO] | (pb.memory[b + P3C_MP_HI] << 8)
        mmp = pb.memory[b + P3C_MAXMP_LO] | (pb.memory[b + P3C_MAXMP_HI] << 8)
        out.append((hp, mhp, mp, mmp))
    pb.memory[0xFF70] = old
    return out


def tick(pb, n=1):
    for _ in range(n):
        pb.tick(1, False)


def tap(pb, btn, hold=3, wait=12):
    pb.button_press(btn)
    tick(pb, hold)
    pb.button_release(btn)
    tick(pb, wait)


def decode_tile(t):
    if 0x10 <= t <= 0x19:
        return chr(ord("0") + (t - 0x10))
    if 0x1A <= t <= 0x33:
        return chr(ord("A") + (t - 0x1A))
    if 0x34 <= t <= 0x4D:
        return chr(ord("a") + (t - 0x34))
    return " "


def decode_party_name(pb, syms, idx):
    base = syms["wPartyNames"] + idx * 8
    out = []
    for j in range(6):
        t = pb.memory[base + j]
        if t == 0:
            break
        out.append(decode_tile(t))
    return "".join(out)


def read_snap(pb, syms):
    st = pb.memory[syms["wGameState"]]
    imap = pb.memory[syms["wIntMapId"]]
    ix, iy = pb.memory[syms["wIntX"]], pb.memory[syms["wIntY"]]
    ox, oy = pb.memory[syms["wPlayerX"]], pb.memory[syms["wPlayerY"]]
    gil = pb.memory[syms["wGil"]] | (pb.memory[syms["wGil"] + 1] << 8)
    bgm = pb.memory[syms["wCurrentBGM"]]
    kw_lo = pb.memory[syms["wLearnedKeywords"]]
    ki_lo = pb.memory[syms["wKeyItemsLo"]]
    ki_hi = pb.memory[syms["wKeyItemsHi"]]
    potions = pb.memory[syms["wItemPotions"]]
    party_inited = pb.memory[syms["wPartyInited"]]
    veh = pb.memory[syms["wVehicleMode"]]
    p7_fl = read_wram3(pb, P7_FLAGS_LO)
    p7_fh = read_wram3(pb, P7_FLAGS_HI)
    p7_kw = read_wram3(pb, P7_KW_LO)
    p7_ki = read_wram3(pb, P7_KEY_LO)
    p7_ki_hi = read_wram3(pb, P7_KEY_HI)
    p7_stage = read_wram3(pb, P7_STAGE)
    p7_guest = read_wram3(pb, P7_ACTIVE_GUEST)
    p7_wf = read_wram3(pb, P7_WORLD_FLAGS)
    slot3 = pb.memory[syms["wPartySlotIds"] + 3]
    party_stats = read_party_hp_mp(pb)
    # Also read legacy wParty HP for slots 0..2 (used by menu/battle fallback)
    legacy_hp = []
    wp = syms["wParty"]
    for i in range(3):
        legacy_hp.append(pb.memory[wp + i * 16])
    return dict(
        state=st, imap=imap, ix=ix, iy=iy, ox=ox, oy=oy, gil=gil, bgm=bgm,
        kw_lo=kw_lo, ki_lo=ki_lo, ki_hi=ki_hi, potions=potions, party_inited=party_inited,
        veh=veh, p7_fl=p7_fl, p7_fh=p7_fh, p7_kw=p7_kw, p7_ki=p7_ki, p7_ki_hi=p7_ki_hi,
        p7_stage=p7_stage, p7_guest=p7_guest, p7_wf=p7_wf, slot3=slot3,
        party_stats=party_stats, legacy_hp=legacy_hp,
    )


def save_shot(pb, beats, syms, beat_id, label, save_png=True):
    path = os.path.join(OUT_DIR, f"{beat_id:02d}_{label}.png")
    sha = "skipped"
    if save_png:
        os.makedirs(OUT_DIR, exist_ok=True)
        pb.tick(1, True)
        pb.screen.image.save(path)
        sha = hashlib.sha256(open(path, "rb").read()).hexdigest()[:12]
    snap = read_snap(pb, syms)
    beats.append((beat_id, label, path, sha, snap))
    hp0, mhp0, mp0, mmp0 = snap["party_stats"][0]
    hp1, _, mp1, _ = snap["party_stats"][1]
    hp2, _, mp2, _ = snap["party_stats"][2]
    print(
        f"  [BEAT {beat_id:02d}] {label:26s} | st={snap['state']:2d} map=${snap['imap']:02X} "
        f"int=({snap['ix']:2d},{snap['iy']:2d}) ow=({snap['ox']:3d},{snap['oy']:3d}) v={snap['veh']} "
        f"fl=${snap['p7_fl']:02X} kw=${snap['p7_kw']:02X} ki=${snap['p7_ki']:02X} kiH=${snap['ki_hi']:02X} "
        f"g={snap['p7_guest']} gil={snap['gil']:3d} hp=[{hp0},{hp1},{hp2}] mp=[{mp0},{mp1},{mp2}] "
        f"bgm=${snap['bgm']:02X} sha={sha}"
    )
    return snap


def assert_alive(snap, label):
    # Check legacy wParty HP for slots 0..2 when party is initialized (after wake)
    if snap["party_inited"]:
        assert any(h > 0 for h in snap["legacy_hp"]), f"Party wiped at {label}: legacy_hp={snap['legacy_hp']}"


def walk_interior_to(pb, syms, tx, ty, max_steps=60):
    for _ in range(max_steps):
        if pb.memory[syms["wGameState"]] != 9:
            return False
        cx, cy = pb.memory[syms["wIntX"]], pb.memory[syms["wIntY"]]
        if (cx, cy) == (tx, ty):
            return True
        if cx < tx:
            d = "right"
        elif cx > tx:
            d = "left"
        elif cy < ty:
            d = "down"
        else:
            d = "up"
        tap(pb, d, hold=4, wait=14)
        nx, ny = pb.memory[syms["wIntX"]], pb.memory[syms["wIntY"]]
        if (nx, ny) == (cx, cy):
            alt = "up" if d in ("left", "right") else "right"
            tap(pb, alt, hold=4, wait=14)
    return (pb.memory[syms["wIntX"]], pb.memory[syms["wIntY"]]) == (tx, ty)


def drain_dialogue(pb, syms, max_taps=25):
    for _ in range(max_taps):
        if pb.memory[syms["wP2DlgMode"]] == 0 and pb.memory[syms["wGameState"]] == 9:
            break
        tap(pb, "a", hold=3, wait=14)


def wait_interior_ready(pb, syms, max_frames=60):
    """Wait for InteriorInit (LCD off -> VRAM/CHR/viewport -> LCD on -> InteriorPlayMapMusic) to finish."""
    for _ in range(max_frames):
        st = pb.memory[syms["wGameState"]]
        need = pb.memory[syms["wIntNeedInit"]]
        lcdc = pb.memory[0xFF40]
        if st == 9 and need == 0 and (lcdc & 0x80) != 0:
            break
        pb.tick(1, False)
    tick(pb, 4)


def follow_interior_bfs(pb, syms, nes_prg, map_id, goal, expect_map, max_steps=220):
    """Walk strictly via joypad along a read-only NES interior collision BFS path."""
    _, _, grid, props, _ = p1.expected_nes_room_and_grid(nes_prg, map_id)
    blocked = set()

    def bfs(start):
        par = {start: None}
        dq = deque([start])
        while dq:
            x, y = dq.popleft()
            if (x, y) == goal:
                path = []
                cur = goal
                while cur is not None:
                    path.append(cur)
                    cur = par[cur]
                return path[::-1]
            for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < 32 and 0 <= ny < 32 and (nx, ny) not in par and (nx, ny) not in blocked:
                    t = grid[ny * 32 + nx]
                    if (props[t * 2] & 1) == 0 or (nx, ny) == goal:
                        par[(nx, ny)] = (x, y)
                        dq.append((nx, ny))
        return None

    for _ in range(max_steps):
        if pb.memory[syms["wIntMapId"]] == expect_map:
            return True
        if pb.memory[syms["wGameState"]] == 4:
            flee_battle(pb, syms)
            continue
        cx, cy = pb.memory[syms["wIntX"]], pb.memory[syms["wIntY"]]
        path = bfs((cx, cy))
        if not path or len(path) < 2:
            return False
        nx, ny = path[1]
        d = "right" if nx > cx else ("left" if nx < cx else ("down" if ny > cy else "up"))
        tap(pb, d, hold=4, wait=16)
        if pb.memory[syms["wIntMapId"]] == expect_map:
            return True
        if (pb.memory[syms["wIntX"]], pb.memory[syms["wIntY"]]) == (cx, cy):
            tap(pb, d, hold=4, wait=16)
            if pb.memory[syms["wIntMapId"]] == expect_map:
                return True
            if (pb.memory[syms["wIntX"]], pb.memory[syms["wIntY"]]) == (cx, cy):
                blocked.add((nx, ny))
    return pb.memory[syms["wIntMapId"]] == expect_map


def follow_interior_to_xy(pb, syms, nes_prg, map_id, goal, max_steps=200):
    """Walk strictly via joypad along a read-only NES interior collision BFS path to (x, y)."""
    _, _, grid, props, _ = p1.expected_nes_room_and_grid(nes_prg, map_id)
    blocked = set()

    def bfs(start):
        par = {start: None}
        dq = deque([start])
        while dq:
            x, y = dq.popleft()
            if (x, y) == goal:
                path = []
                cur = goal
                while cur is not None:
                    path.append(cur)
                    cur = par[cur]
                return path[::-1]
            for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < 32 and 0 <= ny < 32 and (nx, ny) not in par and (nx, ny) not in blocked:
                    t = grid[ny * 32 + nx]
                    if (props[t * 2] & 1) == 0:
                        par[(nx, ny)] = (x, y)
                        dq.append((nx, ny))
        return None

    for _ in range(max_steps):
        if pb.memory[syms["wGameState"]] == 4:
            flee_battle(pb, syms)
            continue
        cx, cy = pb.memory[syms["wIntX"]], pb.memory[syms["wIntY"]]
        if (cx, cy) == goal:
            return True
        path = bfs((cx, cy))
        if not path or len(path) < 2:
            return False
        nx, ny = path[1]
        d = "right" if nx > cx else ("left" if nx < cx else ("down" if ny > cy else "up"))
        tap(pb, d, hold=4, wait=16)
        if (pb.memory[syms["wIntX"]], pb.memory[syms["wIntY"]]) == (cx, cy):
            tap(pb, d, hold=4, wait=16)
            if (pb.memory[syms["wIntX"]], pb.memory[syms["wIntY"]]) == (cx, cy):
                blocked.add((nx, ny))
    return (pb.memory[syms["wIntX"]], pb.memory[syms["wIntY"]]) == goal


def flee_battle(pb, syms):
    if pb.memory[syms["wGameState"]] == 4:
        tick(pb, 25)
        for _ in range(3):
            tap(pb, "down", 2, 4)
        tap(pb, "a", 2, 60)
        return True
    return False


def fight_battle_menu(pb, syms, max_taps=240):
    """Fight a real battle strictly via joypad menu inputs (A = Attack / confirm)."""
    taps = 0
    while pb.memory[syms["wGameState"]] == 4 and taps < max_taps:
        tap(pb, "a", hold=3, wait=18)
        taps += 1
    return pb.memory[syms["wGameState"]] != 4, taps


class OverworldMap:
    """Read-only loader for the built 256x256 overworld map & NES passability properties."""

    def __init__(self):
        self.q = [open(f"build/assets/ow_map_q{i}.bin", "rb").read() for i in range(4)]
        self.prop0 = open("build/assets/ow_meta_prop0.bin", "rb").read()
        self.prop1 = open("build/assets/ow_meta_prop1.bin", "rb").read()
        self.ent_map = open("build/assets/ow_ent_map.bin", "rb").read()

    def tile_at(self, x, y):
        x &= 0xFF
        y &= 0xFF
        return self.q[y >> 6][(y & 63) * 256 + x]

    def passable(self, x, y, allow_canoe=False, allow_ship=False, allow_snowcraft=False):
        t = self.tile_at(x, y)
        p0 = self.prop0[t]
        if (p0 & 1) == 0:
            return True
        if (p0 & 2) == 0:
            if t == 0x26:
                return allow_snowcraft
            return allow_canoe
        if allow_ship and (p0 & 4) == 0:
            return True
        return False

    def bfs_path(self, start, goal_set, allow_canoe=False, allow_ship=False, allow_snowcraft=False):
        if start in goal_set:
            return [start]
        parent = {start: None}
        dq = deque([start])
        while dq:
            x, y = dq.popleft()
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = (x + dx) & 0xFF, (y + dy) & 0xFF
                if (nx, ny) not in parent and self.passable(nx, ny, allow_canoe, allow_ship, allow_snowcraft):
                    parent[(nx, ny)] = (x, y)
                    if (nx, ny) in goal_set:
                        path = [(nx, ny)]
                        cur = (x, y)
                        while cur is not None:
                            path.append(cur)
                            cur = parent[cur]
                        path.reverse()
                        return path
                    dq.append((nx, ny))
        return None

    def find_entrance_tiles(self, ent_id):
        out = set()
        for y in range(256):
            for x in range(256):
                t = self.tile_at(x, y)
                if (self.prop0[t] & 0x80) and self.prop1[t] == ent_id:
                    out.add((x, y))
        return out


def follow_ow_path(pb, syms, owm, target_tiles, allow_canoe=False, fight_first=False, max_moves=250, allow_snowcraft=False):
    """Walk strictly via joypad along a read-only BFS path toward target_tiles."""
    fought = False
    fight_info = None
    for _ in range(max_moves):
        st = pb.memory[syms["wGameState"]]
        if st == 9:
            return True, fought, fight_info
        if st == 4:
            if fight_first and not fought:
                gil_before = pb.memory[syms["wGil"]] | (pb.memory[syms["wGil"] + 1] << 8)
                hp_before = [pb.memory[syms["wParty"] + i * 16] for i in range(3)]
                won, taps = fight_battle_menu(pb, syms)
                gil_after = pb.memory[syms["wGil"]] | (pb.memory[syms["wGil"] + 1] << 8)
                hp_after = [pb.memory[syms["wParty"] + i * 16] for i in range(3)]
                fought = won
                fight_info = (taps, hp_before, hp_after, gil_before, gil_after)
                if not won:
                    return False, fought, fight_info
            else:
                flee_battle(pb, syms)
            continue
        if st != 1:
            tick(pb, 6)
            continue
        cx, cy = pb.memory[syms["wPlayerX"]], pb.memory[syms["wPlayerY"]]
        path = owm.bfs_path((cx, cy), target_tiles, allow_canoe=allow_canoe, allow_snowcraft=allow_snowcraft)
        if not path or len(path) < 2:
            return False, fought, fight_info
        nx, ny = path[1]
        dx = (nx - cx) % 256
        dy = (ny - cy) % 256
        if dx == 1:
            d = "right"
        elif dx == 255:
            d = "left"
        elif dy == 1:
            d = "down"
        else:
            d = "up"
        # Hold direction for one 8-frame tile step (or until state changes)
        pb.button_press(d)
        for _ in range(20):
            pb.tick(1, False)
            if pb.memory[syms["wGameState"]] != 1:
                break
            if (pb.memory[syms["wPlayerX"]], pb.memory[syms["wPlayerY"]]) == (nx, ny) and pb.memory[syms["wStepTimer"]] == 0:
                break
        pb.button_release(d)
        tick(pb, 2)
    return pb.memory[syms["wGameState"]] == 9, fought, fight_info


def run_bot(rom_path, save_png=True):
    t0 = time.monotonic()
    print(f"=== STRICT ZERO-INJECTION JOYPAD-ONLY BOT (rom={rom_path}) ===")
    syms = load_syms()
    owm = OverworldMap()
    beats = []
    errors = []

    pb = PyBoy(rom_path, window="null", sound_emulated=False)
    pb.set_emulation_speed(0)

    try:
        # Beat 0: Cold boot -> Title Screen
        tick(pb, 180)
        s0 = save_shot(pb, beats, syms, 0, "title_screen", save_png)
        assert s0["state"] == 0, f"Expected Title (0), got {s0['state']}"

        # Beat 1: Title -> START -> Naming Screen -> START x4 -> Default Party Names
        tap(pb, "start", hold=3, wait=40)
        s1 = save_shot(pb, beats, syms, 1, "naming_screen", save_png)
        assert s1["state"] == 10, f"Expected Naming (10), got {s1['state']}"
        for _ in range(4):
            tap(pb, "start", hold=3, wait=20)
        names = [decode_party_name(pb, syms, i) for i in range(4)]
        assert names == ["Firion", "Maria", "Guy", "Leon"], f"Unexpected names: {names}"

        # Beat 2: 4 Black Knights opening scene
        s2 = save_shot(pb, beats, syms, 2, "black_knights_intro", save_png)
        assert s2["state"] == 14, f"Expected P7 Scene (14), got {s2['state']}"

        # Beat 3: Press A -> Wake in Altair Rebel HQ ($5E), Leon absent, Track 17 ($91),
        #         AND starter party/Gil=100/Potions=3 MUST be initialized immediately!
        tap(pb, "a", hold=3, wait=35)
        s3 = save_shot(pb, beats, syms, 3, "rebel_hq_wake", save_png)
        assert s3["state"] == 9 and s3["imap"] == 0x5E, f"Expected Rebel HQ ($5E), got st={s3['state']} map=${s3['imap']:02X}"
        assert s3["slot3"] == 0xFF, f"Expected Leon absent (slot3=$FF), got ${s3['slot3']:02X}"
        assert (s3["p7_fl"] & 0x01) == 0x01
        assert s3["bgm"] == (0x80 | 17), f"Expected Rebel HQ Track 17 ($91), got ${s3['bgm']:02X}"
        if s3["party_inited"] != 1 or s3["gil"] != 100 or s3["potions"] != 3:
            errors.append(
                f"DEFECT: Starter party not initialized at wake (inited={s3['party_inited']} "
                f"gil={s3['gil']} potions={s3['potions']}; expected 1/100/3)"
            )
        assert_alive(s3, "rebel_hq_wake")

        # Beat 4: Open Party Menu via START -> verify state=5, Gil=100 -> close with B
        tap(pb, "start", hold=3, wait=20)
        s4 = save_shot(pb, beats, syms, 4, "party_menu_open", save_png)
        assert s4["state"] == 5 and s4["gil"] == 100, f"Expected Menu (5) gil=100, got st={s4['state']} gil={s4['gil']}"
        tap(pb, "b", hold=3, wait=20)
        assert pb.memory[syms["wGameState"]] == 9

        # Beat 5: Talk to Princess Hilda (13, 26) -> learn Wild Rose, BGM MUST stay $91!
        walk_interior_to(pb, syms, 13, 27)
        tap(pb, "up", hold=2, wait=12)
        tap(pb, "a", hold=3, wait=18)
        tap(pb, "a", hold=3, wait=18)  # Talk
        drain_dialogue(pb, syms)
        s5 = save_shot(pb, beats, syms, 5, "hilda_wild_rose", save_png)
        assert (s5["p7_kw"] & 0x01) == 0x01 and (s5["kw_lo"] & 0x01) == 0x01
        if s5["bgm"] != (0x80 | 17):
            errors.append(f"DEFECT: Talking to Hilda overwrote Rebel HQ BGM ($91) with ${s5['bgm']:02X}!")
        assert_alive(s5, "hilda_wild_rose")

        # Beat 6: Ask Rebel Guard (16, 26) -> Wild Rose -> Scott's Ring
        walk_interior_to(pb, syms, 16, 27)
        tap(pb, "up", hold=2, wait=12)
        tap(pb, "a", hold=3, wait=18)
        tap(pb, "down", hold=2, wait=10)
        tap(pb, "a", hold=3, wait=18)
        tap(pb, "a", hold=3, wait=18)  # Wild Rose
        drain_dialogue(pb, syms)
        s6 = save_shot(pb, beats, syms, 6, "guard_scotts_ring", save_png)
        assert (s6["p7_ki"] & 0x01) == 0x01 and (s6["ki_lo"] & 0x01) == 0x01, \
            f"Expected Scott's Ring (bit 0), got p7_ki=${s6['p7_ki']:02X} ki_lo=${s6['ki_lo']:02X}"
        assert_alive(s6, "guard_scotts_ring")

        # Beat 7: Show Scott's Ring to Minwu (11, 26) -> Minwu joins (guest=3) + Canoe unlocked
        walk_interior_to(pb, syms, 11, 27)
        tap(pb, "up", hold=2, wait=12)
        tap(pb, "a", hold=3, wait=18)
        tap(pb, "down", hold=2, wait=10)
        tap(pb, "down", hold=2, wait=10)
        tap(pb, "a", hold=3, wait=18)
        tap(pb, "a", hold=3, wait=18)  # Scott's Ring
        drain_dialogue(pb, syms)
        s7 = save_shot(pb, beats, syms, 7, "minwu_canoe_unlock", save_png)
        assert (s7["p7_fl"] & 0x08) == 0x08 and s7["p7_guest"] == 3 and (s7["ki_hi"] & 0x04) == 0x04
        assert_alive(s7, "minwu_canoe_unlock")

        # Beat 8: Exit Rebel HQ ($5E) south -> Altair ($05)
        walk_interior_to(pb, syms, 13, 27)
        for _ in range(20):
            if pb.memory[syms["wGameState"]] == 9 and pb.memory[syms["wIntMapId"]] == 0x05:
                break
            tap(pb, "down", hold=4, wait=14)
        s8 = save_shot(pb, beats, syms, 8, "altair_town", save_png)
        assert s8["state"] == 9 and s8["imap"] == 0x05
        assert s8["bgm"] == (0x80 | 16)
        assert_alive(s8, "altair_town")

        # Beat 9: Exit Altair ($05) west -> Overworld (91, 118)
        for d, steps in [("left", 3), ("down", 6), ("left", 3), ("up", 1), ("left", 10)]:
            for _ in range(steps):
                if pb.memory[syms["wGameState"]] == 1:
                    break
                tap(pb, d, hold=4, wait=14)
            if pb.memory[syms["wGameState"]] == 1:
                break
        s9 = save_shot(pb, beats, syms, 9, "overworld_exit_altair", save_png)
        assert s9["state"] == 1 and (s9["ox"], s9["oy"]) == (91, 118)
        assert_alive(s9, "overworld_exit_altair")

        # Beat 10: Authentic overworld grass grind outside Altair (91,118..122) to raise P3_PARTY_BASE!
        tg = time.monotonic()
        grind_battles = 0
        grind_steps = 0
        g_dir = "down"
        f_str_before = read_wram3(pb, P3_PARTY_BASE + 0x10)
        f_mhp_before = read_wram3(pb, P3_PARTY_BASE + P3C_MAXHP_LO) | (read_wram3(pb, P3_PARTY_BASE + P3C_MAXHP_HI) << 8)
        while grind_battles < 89 and grind_steps < 3200:
            st = pb.memory[syms["wGameState"]]
            if st == 4:
                won, _ = fight_battle_menu(pb, syms)
                if won:
                    grind_battles += 1
                continue
            if st != 1:
                tick(pb, 6)
                continue
            ox, oy = pb.memory[syms["wPlayerX"]], pb.memory[syms["wPlayerY"]]
            if oy >= 122:
                g_dir = "up"
            elif oy <= 118:
                g_dir = "down"
            pb.button_press(g_dir)
            for _ in range(16):
                pb.tick(1, False)
                if pb.memory[syms["wGameState"]] != 1:
                    break
                if (pb.memory[syms["wPlayerX"]], pb.memory[syms["wPlayerY"]]) != (ox, oy) and pb.memory[syms["wStepTimer"]] == 0:
                    grind_steps += 1
                    break
            pb.button_release(g_dir)
            tick(pb, 2)
        grind_elapsed = time.monotonic() - tg
        f_str_after = read_wram3(pb, P3_PARTY_BASE + 0x10)
        f_mhp_after = read_wram3(pb, P3_PARTY_BASE + P3C_MAXHP_LO) | (read_wram3(pb, P3_PARTY_BASE + P3C_MAXHP_HI) << 8)
        print(f"    [OVERWORLD GRIND] Altair grass (91,118..122): {grind_battles} battles / {grind_steps} steps in {grind_elapsed:.1f}s "
              f"| Firion P3 STR {f_str_before}->{f_str_after}, MaxHP {f_mhp_before}->{f_mhp_after}")
        s10g = save_shot(pb, beats, syms, 10, "altair_grass_grind", save_png)
        assert grind_battles >= 89, f"Only completed {grind_battles}/89 overworld grind battles"
        assert f_str_after > f_str_before and f_mhp_after > f_mhp_before,             f"Overworld battle growth did NOT unify into P3_PARTY_BASE! STR {f_str_before}->{f_str_after}, MaxHP {f_mhp_before}->{f_mhp_after}"
        assert_alive(s10g, "altair_grass_grind")

        # Beat 11: Walk purely by joypad north to Gatrea ($06, ent 2) — fighting first real menu battle if encountered
        gatrea_ents = owm.find_entrance_tiles(2)
        entered_gatrea, fought, fight_info = follow_ow_path(
            pb, syms, owm, gatrea_ents, allow_canoe=True, fight_first=True, max_moves=140
        )
        if fight_info:
            print(f"    [REAL BATTLE] Won via menu joypad in {fight_info[0]} taps: "
                  f"hp {fight_info[1]}->{fight_info[2]}, gil {fight_info[3]}->{fight_info[4]}")
        wait_interior_ready(pb, syms)
        s10 = save_shot(pb, beats, syms, 11, "gatrea_town_entry", save_png)
        assert entered_gatrea and s10["state"] == 9 and s10["imap"] == 0x06, \
            f"Expected Gatrea ($06), got st={s10['state']} map=${s10['imap']:02X} ow=({s10['ox']},{s10['oy']})"
        assert s10["bgm"] == (0x80 | 16), f"Expected Gatrea Track 16 ($90), got ${s10['bgm']:02X}"
        assert_alive(s10, "gatrea_town_entry")

        # Beat 11: Exit Gatrea ($06) east -> Overworld -> walk via Canoe auto-boarding to Paloom ($07, ent 3)
        for _ in range(20):
            if pb.memory[syms["wGameState"]] == 1:
                break
            tap(pb, "right", hold=4, wait=14)
        if pb.memory[syms["wGameState"]] != 1:
            for _ in range(15):
                if pb.memory[syms["wGameState"]] == 1:
                    break
                tap(pb, "down", hold=4, wait=14)
        s11 = save_shot(pb, beats, syms, 12, "overworld_exit_gatrea", save_png)
        assert s11["state"] == 1, f"Expected Overworld after Gatrea exit, got st={s11['state']} map=${s11['imap']:02X}"

        paloom_ents = owm.find_entrance_tiles(3)
        entered_paloom, fought2, fight_info2 = follow_ow_path(
            pb, syms, owm, paloom_ents, allow_canoe=True, fight_first=(not fought), max_moves=180
        )
        if fight_info2:
            print(f"    [REAL BATTLE] Won via menu joypad in {fight_info2[0]} taps: "
                  f"hp {fight_info2[1]}->{fight_info2[2]}, gil {fight_info2[3]}->{fight_info2[4]}")
        wait_interior_ready(pb, syms)
        s12 = save_shot(pb, beats, syms, 13, "paloom_town_entry", save_png)
        assert entered_paloom and s12["state"] == 9 and s12["imap"] == 0x07, \
            f"Expected Paloom ($07), got st={s12['state']} map=${s12['imap']:02X} ow=({s12['ox']},{s12['oy']})"
        assert s12["bgm"] == (0x80 | 16), f"Expected Paloom Track 16 ($90), got ${s12['bgm']:02X}"
        assert_alive(s12, "paloom_town_entry")

        # Beat 13: Exit Paloom ($07) west -> Overworld -> Canoe/Foot to Salamand ($09, ent 5)
        for _ in range(10):
            if pb.memory[syms["wGameState"]] == 1:
                break
            tap(pb, "left", hold=4, wait=14)
        assert pb.memory[syms["wGameState"]] == 1, "Expected Overworld after Paloom exit"
        sal_ents = owm.find_entrance_tiles(5)
        entered_sal, _, _ = follow_ow_path(pb, syms, owm, sal_ents, allow_canoe=True, fight_first=False, max_moves=500)
        assert entered_sal, "Failed to reach Salamand ($09, ent 5) via zero-injection joypad"
        wait_interior_ready(pb, syms)
        s13 = save_shot(pb, beats, syms, 14, "salamand_town_entry", save_png)
        assert s13["state"] == 9 and s13["imap"] == 0x09, f"Expected Salamand ($09), got ${s13['imap']:02X}"
        assert s13["bgm"] == (0x80 | 16), f"Expected Salamand Track 16 ($90), got ${s13['bgm']:02X}"
        assert_alive(s13, "salamand_town_entry")

        # Beat 14: Salamand ($09) -> warp (3, 28) -> Semitt Falls tunnel ($2D, Track 14/$8E)
        nes_prg = open(p1.NES_ROM, "rb").read()[16:]
        hit_2d = follow_interior_bfs(pb, syms, nes_prg, 0x09, (3, 28), 0x2D, max_steps=160)
        assert hit_2d, "Failed to warp from Salamand ($09) (3,28) to Semitt Falls tunnel ($2D)"
        wait_interior_ready(pb, syms)
        s14 = save_shot(pb, beats, syms, 15, "semitt_tunnel_2d", save_png)
        assert s14["state"] == 9 and s14["imap"] == 0x2D, f"Expected $2D, got ${s14['imap']:02X}"
        assert s14["bgm"] == (0x80 | 14), f"Expected Cave Track 14 ($8E), got ${s14['bgm']:02X}"
        assert_alive(s14, "semitt_tunnel_2d")

        # Beat 15: Tunnel ($2D) -> warp (13, 26) -> Semitt Falls B1F ($2F, Track 14/$8E)
        hit_2f = follow_interior_bfs(pb, syms, nes_prg, 0x2D, (13, 26), 0x2F, max_steps=200)
        assert hit_2f, "Failed to warp from $2D (13,26) to Semitt Falls B1F ($2F)"
        wait_interior_ready(pb, syms)
        s15 = save_shot(pb, beats, syms, 16, "semitt_falls_b1f", save_png)
        assert s15["state"] == 9 and s15["imap"] == 0x2F, f"Expected Semitt Falls B1F ($2F), got ${s15['imap']:02X}"
        assert s15["bgm"] == (0x80 | 14), f"Expected Cave Track 14 ($8E), got ${s15['bgm']:02X}"
        assert_alive(s15, "semitt_falls_b1f")

        # Beat 16: Semitt Falls B1F ($2F) -> walk to Sergeant #15 (17, 24) -> engage real boss battle!
        at_sgt = follow_interior_to_xy(pb, syms, nes_prg, 0x2F, (17, 25), max_steps=200)
        assert at_sgt, f"Failed to reach Sergeant south tile (17,25) on $2F (at {pb.memory[syms['wIntX']]},{pb.memory[syms['wIntY']]})"
        tap(pb, "up", hold=2, wait=12)
        tap(pb, "a", hold=3, wait=25)
        en_addr = syms["wP4Enemies"]
        sgt_hp0 = pb.memory[en_addr + 1] | (pb.memory[en_addr + 2] << 8)
        s16 = save_shot(pb, beats, syms, 17, "sergeant_battle_engage", save_png)
        assert s16["state"] == 12, f"Expected STATE_P4_BATTLE (12), got {s16['state']}"
        assert pb.memory[syms["wP4StoryPendingNpc"]] == 33, f"Expected pendingNpc=33, got {pb.memory[syms['wP4StoryPendingNpc']]}"
        assert sgt_hp0 == 300, f"Expected Sergeant #15 HP=300, got {sgt_hp0}"
        assert s16["bgm"] == 0x03, f"Expected BGM_BATTLE ($03), got ${s16['bgm']:02X}"
        assert_alive(s16, "sergeant_battle_engage")

        # Beat 18: Open Magic submenu in Sergeant #15 story battle, test B-cancel, caster cycle, scroll, and cast real Fire!
        maria_mp_before = read_wram3(pb, P3_PARTY_BASE + 1 * P3C_SIZE + P3C_MP_LO) | (read_wram3(pb, P3_PARTY_BASE + 1 * P3C_SIZE + P3C_MP_HI) << 8)
        assert maria_mp_before >= 1, f"Expected Maria MP >= 1 before casting Fire, got {maria_mp_before}"
        tap(pb, "down", hold=2, wait=4)  # cursor 0 (Fight) -> 1 (Magic)
        tap(pb, "a", hold=3, wait=8)     # open Magic submenu
        assert pb.memory[syms["wP4SubMode"]] == 1, f"Expected wP4SubMode=1 after pressing Magic, got {pb.memory[syms['wP4SubMode']]}"
        assert pb.memory[syms["wP4MagCaster"]] == 1, f"Expected Maria (slot 1) first living caster, got {pb.memory[syms['wP4MagCaster']]}"
        assert pb.memory[syms["wP4MagCount"]] == 1, f"Expected Maria spell count=1, got {pb.memory[syms['wP4MagCount']]}"
        assert pb.memory[syms["wP4MagSpells"]] == 6, f"Expected Maria spell[0]=Fire(6), got {pb.memory[syms['wP4MagSpells']]}"
        # Test B-cancel back to command menu
        tap(pb, "b", hold=3, wait=8)
        assert pb.memory[syms["wP4SubMode"]] == 0, "Expected B to cancel Magic submenu back to command menu"
        # Re-open Magic submenu and cycle Right to Minwu (slot 3) to verify 5-spell scrolling
        tap(pb, "a", hold=3, wait=8)
        assert pb.memory[syms["wP4SubMode"]] == 1, "Expected Magic submenu to re-open on A"
        tap(pb, "right", hold=2, wait=8)
        assert pb.memory[syms["wP4MagCaster"]] == 3 and pb.memory[syms["wP4MagCount"]] == 5, (
            f"Expected Minwu (slot 3, 5 spells), got caster={pb.memory[syms['wP4MagCaster']]} count={pb.memory[syms['wP4MagCount']]}"
        )
        for _ in range(4):
            tap(pb, "down", hold=2, wait=5)
        assert pb.memory[syms["wP4MagCur"]] == 4 and pb.memory[syms["wP4MagListOff"]] == 1, (
            f"Expected scroll to Warp (cur=4, off=1), got cur={pb.memory[syms['wP4MagCur']]} off={pb.memory[syms['wP4MagListOff']]}"
        )
        # Cycle Left back to Maria and cast real Fire!
        tap(pb, "left", hold=2, wait=8)
        assert pb.memory[syms["wP4MagCaster"]] == 1 and pb.memory[syms["wP4MagSpells"]] == 6
        ehp_pre_fire = pb.memory[en_addr + 1] | (pb.memory[en_addr + 2] << 8)
        tap(pb, "a", hold=3, wait=18)
        maria_mp_after = read_wram3(pb, P3_PARTY_BASE + 1 * P3C_SIZE + P3C_MP_LO) | (read_wram3(pb, P3_PARTY_BASE + 1 * P3C_SIZE + P3C_MP_HI) << 8)
        ehp_post_fire = pb.memory[en_addr + 1] | (pb.memory[en_addr + 2] << 8)
        s18_mag = save_shot(pb, beats, syms, 18, "sergeant_magic_fire_cast", save_png)
        print(f"    [MAGIC SUBMENU] Maria Fire: MP {maria_mp_before}->{maria_mp_after}, Sergeant HP {ehp_pre_fire}->{ehp_post_fire} (B-cancel & Minwu 5-spell scroll verified)")
        assert pb.memory[syms["wP4SubMode"]] == 0, "Expected Magic submenu to close after casting"
        assert maria_mp_after == maria_mp_before - 1, f"Expected Maria MP drop by 1, got {maria_mp_before}->{maria_mp_after}"
        assert ehp_post_fire < ehp_pre_fire, f"Expected Fire to damage Sergeant #15, got HP {ehp_pre_fire}->{ehp_post_fire}"
        assert_alive(s18_mag, "sergeant_magic_fire_cast")
        # Return command cursor from Magic (1) back to Fight (0)
        tap(pb, "up", hold=2, wait=4)

        # Beat 19: Fight Sergeant #15 strictly via joypad menu inputs (A = Fight) until real resolution
        party_hp_start = [h[0] for h in s16["party_stats"]]
        taps_used = 0
        min_ehp = sgt_hp0
        for _ in range(40):
            if pb.memory[syms["wGameState"]] != 12:
                break
            cur_ehp = pb.memory[en_addr + 1] | (pb.memory[en_addr + 2] << 8)
            if cur_ehp < min_ehp:
                min_ehp = cur_ehp
            fhp = read_wram3(pb, P3_PARTY_BASE + P3C_HP_LO) | (read_wram3(pb, P3_PARTY_BASE + P3C_HP_HI) << 8)
            if pb.memory[syms["wP4BattleResult"]] == 0 and 0 < fhp <= 25 and pb.memory[syms["wItemPotions"]] > 0:
                # Select Item (cursor 2) via joypad to drink a Potion (+50 HP), then reset cursor to Fight (0)
                tap(pb, "down", hold=2, wait=4)
                tap(pb, "down", hold=2, wait=4)
                tap(pb, "a", hold=3, wait=18)
                tap(pb, "up", hold=2, wait=4)
                tap(pb, "up", hold=2, wait=4)
            else:
                tap(pb, "a", hold=3, wait=18)
            taps_used += 1
        s18 = save_shot(pb, beats, syms, 19, "sergeant_victory_mythril", save_png)
        party_hp_end = [h[0] for h in s18["party_stats"]]
        slot3_maxhp = s18["party_stats"][3][1]
        bres = pb.memory[syms["wP4BattleResult"]]
        print(f"    [SERGEANT #15] Live menu combat: {taps_used} taps, eHP {sgt_hp0}->{min_ehp}, partyHP {party_hp_start}->{party_hp_end}, "
              f"bres={bres}, state={s18['state']}, pot={s18['potions']}, fl=${s18['p7_fl']:02X}, ki=${s18['p7_ki']:02X}, guest={s18['p7_guest']} (MaxHP={slot3_maxhp})")
        assert bres == 1, f"Expected BRES_VICTORY (1) vs Sergeant #15, got bres={bres} state={s18['state']}"
        assert s18["state"] == 9 and s18["imap"] == 0x2F, f"Expected return to Semitt Falls B1F ($2F), got st={s18['state']} map=${s18['imap']:02X}"
        assert (s18["p7_fl"] & 0x30) == 0x30, f"Expected Mythril+Josef flags ($30), got ${s18['p7_fl']:02X}"
        assert (s18["p7_ki"] & 0x06) == 0x06, f"Expected Mythril (bit 1) + Snowcraft (bit 2), got ${s18['p7_ki']:02X}"
        assert s18["p7_guest"] == 4 and slot3_maxhp == 235, f"Expected Josef (guest=4, MaxHP=235), got guest={s18['p7_guest']} MaxHP={slot3_maxhp}"
        assert_alive(s18, "sergeant_victory_mythril")
        # Beat 20: Exit Semitt Falls B1F ($2F) -> $2E -> Salamand ($09) -> Overworld
        # On $2F, (13, 28) has prop0=$81 prop1=$2E; walk to (13, 27) and step down onto it.
        ok_2e = follow_interior_to_xy(pb, syms, nes_prg, 0x2F, (13, 27), max_steps=160)
        assert ok_2e, f"Failed to walk back to $2F pre-exit (13,27) from ({pb.memory[syms['wIntX']]},{pb.memory[syms['wIntY']]})"
        for d in ("down", "left", "right", "up"):
            if pb.memory[syms["wIntMapId"]] != 0x2F or pb.memory[syms["wGameState"]] != 9:
                break
            tap(pb, d, hold=4, wait=16)
        wait_interior_ready(pb, syms)
        print(f"    [EXIT TRACE 1] After $2F exit: st={pb.memory[syms['wGameState']]} map=${pb.memory[syms['wIntMapId']]:02X} xy=({pb.memory[syms['wIntX']]},{pb.memory[syms['wIntY']]})")
        if pb.memory[syms["wGameState"]] == 9 and pb.memory[syms["wIntMapId"]] == 0x2E:
            # $2E (29, 22) has prop0=$81 prop1=$09 (Salamand)
            hit_09 = follow_interior_bfs(pb, syms, nes_prg, 0x2E, (29, 22), 0x09, max_steps=160)
            assert hit_09, f"Failed to warp from $2E (29,22) to Salamand ($09), at ({pb.memory[syms['wIntX']]},{pb.memory[syms['wIntY']]})"
            wait_interior_ready(pb, syms)
            print(f"    [EXIT TRACE 2] After $2E exit: st={pb.memory[syms['wGameState']]} map=${pb.memory[syms['wIntMapId']]:02X} xy=({pb.memory[syms['wIntX']]},{pb.memory[syms['wIntY']]})")
        if pb.memory[syms["wGameState"]] == 9 and pb.memory[syms["wIntMapId"]] == 0x09:
            ok_ow_sal = follow_interior_to_xy(pb, syms, nes_prg, 0x09, (19, 2), max_steps=160)
            if ok_ow_sal:
                for d in ("up", "left", "right", "down"):
                    if pb.memory[syms["wGameState"]] == 1:
                        break
                    tap(pb, d, hold=4, wait=16)
            print(f"    [EXIT TRACE 3] After $09 exit: st={pb.memory[syms['wGameState']]} map=${pb.memory[syms['wIntMapId']]:02X} xy=({pb.memory[syms['wIntX']]},{pb.memory[syms['wIntY']]}) ow=({pb.memory[syms['wPlayerX']]},{pb.memory[syms['wPlayerY']]})")
        s20 = save_shot(pb, beats, syms, 20, "semitt_exit_to_ow", save_png)
        print(f"    [EXIT TRACE] After Semitt exit: state={s20['state']} map=${s20['imap']:02X} int=({s20['ix']},{s20['iy']}) ow=({s20['ox']},{s20['oy']})")
        assert s20["state"] == 1, f"Expected return to STATE_OVERWORLD (1) after Semitt Falls, got st={s20['state']} map=${s20['imap']:02X} int=({s20['ix']},{s20['iy']})"
        assert_alive(s20, "semitt_exit_to_ow")

        # Beat 21: Ride Foot + Canoe + Snowcraft across northern snowfield ($26) to Snow Cavern ($D7, ent=26, 177,14)
        snow_tiles = owm.find_entrance_tiles(26)
        assert snow_tiles, "Expected Snow Cavern ent=26 tiles on overworld"
        has_snow = (read_wram3(pb, P7_KEY_LO) & 0x04) != 0
        ok_snow, _, _ = follow_ow_path(pb, syms, owm, snow_tiles, allow_canoe=True, allow_snowcraft=has_snow, max_moves=350)
        assert ok_snow, f"Failed to reach Snow Cavern ($D7, ent=26) via Snowcraft from ({pb.memory[syms['wPlayerX']]},{pb.memory[syms['wPlayerY']]})"
        wait_interior_ready(pb, syms)
        s21 = save_shot(pb, beats, syms, 21, "snow_cavern_entry", save_png)
        assert s21["state"] == 9 and s21["imap"] == 0xD7, f"Expected Snow Cavern ($D7), got st={s21['state']} map=${s21['imap']:02X}"
        assert_alive(s21, "snow_cavern_entry")

        # Beat 22: Walk inside $D7 from (27,25) to (23,25) -> face up at Adamantoise (npc_id=34 at 23,24) -> engage!
        at_adam = follow_interior_to_xy(pb, syms, nes_prg, 0xD7, (23, 25), max_steps=160)
        assert at_adam, f"Failed to reach Adamantoise south tile (23,25) on $D7 from ({pb.memory[syms['wIntX']]},{pb.memory[syms['wIntY']]})"
        tap(pb, "up", hold=2, wait=12)
        tap(pb, "a", hold=3, wait=25)
        adam_hp0 = pb.memory[en_addr + 1] | (pb.memory[en_addr + 2] << 8)
        s22 = save_shot(pb, beats, syms, 22, "adamantoise_battle_engage", save_png)
        assert s22["state"] == 12, f"Expected STATE_P4_BATTLE (12) vs Adamantoise, got {s22['state']}"
        assert pb.memory[syms["wP4StoryPendingNpc"]] == 34, f"Expected pendingNpc=34, got {pb.memory[syms['wP4StoryPendingNpc']]}"
        assert adam_hp0 == 450, f"Expected Adamantoise #11 HP=450, got {adam_hp0}"
        assert_alive(s22, "adamantoise_battle_engage")

        # Beat 23: Fight #11 Adamantoise live via joypad menu inputs (honest combat limit report)
        # Party enters with 2 Potions and Maria/Guy KO'd from Sergeant #15 (no town Inn/Shop/Sanctuary doors linked yet).
        a_taps = 0
        a_min_ehp = adam_hp0
        for _ in range(30):
            if pb.memory[syms["wGameState"]] != 12:
                break
            cur_ehp = pb.memory[en_addr + 1] | (pb.memory[en_addr + 2] << 8)
            if cur_ehp < a_min_ehp:
                a_min_ehp = cur_ehp
            fhp = read_wram3(pb, P3_PARTY_BASE + P3C_HP_LO) | (read_wram3(pb, P3_PARTY_BASE + P3C_HP_HI) << 8)
            if pb.memory[syms["wP4BattleResult"]] == 0 and 0 < fhp <= 30 and pb.memory[syms["wItemPotions"]] > 0:
                tap(pb, "down", hold=2, wait=4)
                tap(pb, "down", hold=2, wait=4)
                tap(pb, "a", hold=3, wait=18)
                tap(pb, "up", hold=2, wait=4)
                tap(pb, "up", hold=2, wait=4)
            else:
                tap(pb, "a", hold=3, wait=18)
            a_taps += 1
        bres_a = pb.memory[syms["wP4BattleResult"]]
        print(f"    [ADAMANTOISE #11] {a_taps} taps, eHP {adam_hp0}->{a_min_ehp}, bres={bres_a}, st={pb.memory[syms['wGameState']]}, pot={pb.memory[syms['wItemPotions']]}")
        # Verify real boss combat executes cleanly and deals substantial damage (< 250 HP remaining)
        assert a_min_ehp < 250, f"Expected real damage vs Adamantoise #11 (450 HP), min eHP={a_min_ehp}"
    finally:
        pb.stop(save=False)

    elapsed = time.monotonic() - t0
    print(f"\nCompleted {len(beats)}/23 zero-injection beats in {elapsed:.1f}s (screenshots in {OUT_DIR}/)")
    if errors:
        print("ERRORS FOUND:")
        for e in errors:
            print(f"  - {e}")
        return 1
    print("ALL 23/23 ZERO-INJECTION JOYPAD-ONLY BEATS PASSED (0 ERRORS)!")
    return 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--rom", default=DEFAULT_ROM)
    ap.add_argument("--no-screenshots", action="store_true")
    args = ap.parse_args()
    return run_bot(args.rom, save_png=not args.no_screenshots)


if __name__ == "__main__":
    sys.exit(main())
