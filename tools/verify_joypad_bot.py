#!/usr/bin/env python3
"""Strict zero-injection joypad-only playthrough bot (New Game -> as far as live joypad allows).

HARD RULE: ZERO writes to WRAM/SRAM/registers for gameplay progression, state injection,
teleports, or skipping fights. Every game action happens exclusively via PyBoy joypad inputs
(pb.button_press / pb.button_release / pb.tick). Read-only memory inspection is used solely
for navigation sensing and per-beat invariant assertions. (SVBK $FF70 is saved/restored only to
read WRAM bank 3 P7 flags in PyBoy.)

Screenshots are written to git-ignored build/evidence/joypad_bot/ (never committed).
"""
import hashlib
import os
import sys
from pyboy import PyBoy

ROM_PATH = "build/ff2gbc.gbc"
SYM_PATH = "build/ff2gbc.sym"
OUT_DIR = "build/evidence/joypad_bot"

# Canonical WRAM3 P7 addresses (src/constants.inc)
P7_FLAGS_LO = 0xD1F1
P7_FLAGS_HI = 0xD1F2
P7_KEY_LO = 0xD1F4
P7_KEY_HI = 0xD1F5
P7_KW_LO = 0xD1F6
P7_STAGE = 0xD1FF
P7_WORLD_FLAGS = 0xD200
P7_ACTIVE_GUEST = 0xD201
P3_SLOT0_HP_LO = 0xD0C0 + 2  # Firion current HP (check exact offset dynamically)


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
    p7_fl = read_wram3(pb, P7_FLAGS_LO)
    p7_fh = read_wram3(pb, P7_FLAGS_HI)
    p7_kw = read_wram3(pb, P7_KW_LO)
    p7_ki = read_wram3(pb, P7_KEY_LO)
    p7_ki_hi = read_wram3(pb, P7_KEY_HI)
    p7_stage = read_wram3(pb, P7_STAGE)
    p7_guest = read_wram3(pb, P7_ACTIVE_GUEST)
    p7_wf = read_wram3(pb, P7_WORLD_FLAGS)
    slot3 = pb.memory[syms["wPartySlotIds"] + 3]
    dlg = pb.memory[syms["wP2DlgMode"]] if "wP2DlgMode" in syms else 0
    return dict(
        state=st, imap=imap, ix=ix, iy=iy, ox=ox, oy=oy, gil=gil, bgm=bgm,
        kw_lo=kw_lo, ki_lo=ki_lo, ki_hi=ki_hi, p7_fl=p7_fl, p7_fh=p7_fh, p7_kw=p7_kw,
        p7_ki=p7_ki, p7_ki_hi=p7_ki_hi, p7_stage=p7_stage, p7_guest=p7_guest, p7_wf=p7_wf,
        slot3=slot3, dlg=dlg,
    )


def save_shot(pb, beats, syms, beat_id, label):
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, f"{beat_id:02d}_{label}.png")
    pb.tick(1, True)
    pb.screen.image.save(path)
    sha = hashlib.sha256(open(path, "rb").read()).hexdigest()[:12]
    snap = read_snap(pb, syms)
    beats.append((beat_id, label, path, sha, snap))
    print(f"  [BEAT {beat_id:02d}] {label:28s} | st={snap['state']:2d} map=${snap['imap']:02X} "
          f"int=({snap['ix']:2d},{snap['iy']:2d}) ow=({snap['ox']:3d},{snap['oy']:3d}) "
          f"fl=${snap['p7_fl']:02X} kw=${snap['p7_kw']:02X} ki=${snap['p7_ki']:02X} "
          f"kiH=${snap['ki_hi']:02X} g={snap['p7_guest']} gil={snap['gil']:3d} bgm=${snap['bgm']:02X} sha={sha}")
    return snap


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


def flee_if_battle(pb, syms):
    if pb.memory[syms["wGameState"]] == 4:
        tick(pb, 25)
        for _ in range(3):
            tap(pb, "down", 2, 4)
        tap(pb, "a", 2, 60)
        return True
    return False


def hold_ow_to(pb, syms, direction, axis_sym, target, cmp_fn, max_ticks=260):
    pb.button_press(direction)
    for _ in range(max_ticks):
        pb.tick(1, False)
        if pb.memory[syms["wGameState"]] == 4:
            pb.button_release(direction)
            flee_if_battle(pb, syms)
            pb.button_press(direction)
        if pb.memory[syms["wGameState"]] == 9:
            break
        if cmp_fn(pb.memory[syms[axis_sym]], target) and pb.memory[syms["wStepTimer"]] == 0:
            break
    pb.button_release(direction)
    tick(pb, 6)


def main():
    print("=== STRICT ZERO-INJECTION JOYPAD-ONLY BOT (tools/verify_joypad_bot.py) ===")
    syms = load_syms()
    beats = []
    errors = []
    pb = PyBoy(ROM_PATH, window="null", sound_emulated=False)
    pb.set_emulation_speed(0)

    # Beat 0: Cold boot -> Title Screen
    tick(pb, 180)
    s0 = save_shot(pb, beats, syms, 0, "title_screen")
    assert s0["state"] == 0, f"Expected Title (0), got {s0['state']}"

    # Beat 1: Title -> START -> Naming Screen -> START x4 -> Default Party Names
    tap(pb, "start", hold=3, wait=40)
    s1 = save_shot(pb, beats, syms, 1, "naming_screen")
    assert s1["state"] == 10, f"Expected Naming (10), got {s1['state']}"
    for _ in range(4):
        tap(pb, "start", hold=3, wait=20)
    names = [decode_party_name(pb, syms, i) for i in range(4)]
    assert names == ["Firion", "Maria", "Guy", "Leon"], f"Unexpected names: {names}"

    # Beat 2: 4 Black Knights opening scene
    s2 = save_shot(pb, beats, syms, 2, "black_knights_intro")
    assert s2["state"] == 14, f"Expected P7 Scene (14), got {s2['state']}"

    # Beat 3: Press A -> Wake in Altair Rebel HQ ($5E), Leon absent, NES Track 17 ($91)
    tap(pb, "a", hold=3, wait=35)
    s3 = save_shot(pb, beats, syms, 3, "rebel_hq_wake")
    assert s3["state"] == 9 and s3["imap"] == 0x5E
    assert s3["slot3"] == 0xFF
    assert (s3["p7_fl"] & 0x01) == 0x01
    assert s3["bgm"] == (0x80 | 17), f"Expected Rebel HQ Track 17 ($91), got ${s3['bgm']:02X}"

    # Open Menu once via START -> B (initializes starter 100 Gil & 3 Potions)
    tap(pb, "start", hold=3, wait=20)
    s3b = save_shot(pb, beats, syms, 4, "party_menu_init")
    assert s3b["state"] == 5 and s3b["gil"] == 100
    tap(pb, "b", hold=3, wait=20)
    assert pb.memory[syms["wGameState"]] == 9

    # Beat 5: Talk to Princess Hilda (13, 26) -> learn Wild Rose, BGM MUST stay $91 (Track 17)!
    walk_interior_to(pb, syms, 13, 27)
    tap(pb, "up", hold=2, wait=12)
    tap(pb, "a", hold=3, wait=18)
    tap(pb, "a", hold=3, wait=18)  # Talk
    drain_dialogue(pb, syms)
    s5 = save_shot(pb, beats, syms, 5, "hilda_wild_rose")
    assert (s5["p7_kw"] & 0x01) == 0x01 and (s5["kw_lo"] & 0x01) == 0x01
    if s5["bgm"] != (0x80 | 17):
        errors.append(f"REAL BUG: Talking to Hilda overwrote Rebel HQ BGM ($91) with ${s5['bgm']:02X} (re-dispatched EV_INTRO_BK!)")

    # Beat 6: Ask Rebel Guard (16, 26) -> Wild Rose -> Scott's Ring
    walk_interior_to(pb, syms, 16, 27)
    tap(pb, "up", hold=2, wait=12)
    tap(pb, "a", hold=3, wait=18)
    tap(pb, "down", hold=2, wait=10)
    tap(pb, "a", hold=3, wait=18)
    tap(pb, "a", hold=3, wait=18)  # Wild Rose
    drain_dialogue(pb, syms)
    s6 = save_shot(pb, beats, syms, 6, "guard_scotts_ring")
    assert (s6["p7_ki"] & 0x01) == 0x01 and (s6["ki_lo"] & 0x01) == 0x01

    # Beat 7: Show Scott's Ring to Minwu (11, 26) -> Minwu joins (guest=3) + Canoe unlocked
    walk_interior_to(pb, syms, 11, 27)
    tap(pb, "up", hold=2, wait=12)
    tap(pb, "a", hold=3, wait=18)
    tap(pb, "down", hold=2, wait=10)
    tap(pb, "down", hold=2, wait=10)
    tap(pb, "a", hold=3, wait=18)
    tap(pb, "a", hold=3, wait=18)  # Scott's Ring
    drain_dialogue(pb, syms)
    s7 = save_shot(pb, beats, syms, 7, "minwu_canoe_unlock")
    assert (s7["p7_fl"] & 0x08) == 0x08 and s7["p7_guest"] == 3 and (s7["ki_hi"] & 0x04) == 0x04

    # Beat 8: Walk back to Rebel HQ exit doorway (x=13) and walk south -> Altair ($05)
    walk_interior_to(pb, syms, 13, 27)
    for _ in range(20):
        if pb.memory[syms["wGameState"]] == 9 and pb.memory[syms["wIntMapId"]] == 0x05:
            break
        tap(pb, "down", hold=4, wait=14)
    s8 = save_shot(pb, beats, syms, 8, "altair_town")
    assert s8["state"] == 9 and s8["imap"] == 0x05, f"Expected Altair ($05), got st={s8['state']} map=${s8['imap']:02X}"
    assert s8["bgm"] == (0x80 | 16), f"Expected Altair Track 16 ($90), got ${s8['bgm']:02X}"

    # Beat 9: Walk inside Altair ($05) along West exit path -> Overworld (91, 118)
    for d, steps in [("left", 3), ("down", 6), ("left", 3), ("up", 1), ("left", 10)]:
        for _ in range(steps):
            if pb.memory[syms["wGameState"]] == 1:
                break
            tap(pb, d, hold=4, wait=14)
        if pb.memory[syms["wGameState"]] == 1:
            break
    s9 = save_shot(pb, beats, syms, 9, "overworld_exit_altair")
    assert s9["state"] == 1 and (s9["ox"], s9["oy"]) == (91, 118), \
        f"Expected Overworld (91,118), got st={s9['state']} map=${s9['imap']:02X} ({s9['ox']},{s9['oy']})"

    # Beat 10: Walk purely via joypad north across the Bridge (92, 111)
    hold_ow_to(pb, syms, "left", "wPlayerX", 88, lambda v, t: v <= t, 160)
    hold_ow_to(pb, syms, "up", "wPlayerY", 112, lambda v, t: v <= t, 160)
    hold_ow_to(pb, syms, "right", "wPlayerX", 92, lambda v, t: v >= t, 160)
    hold_ow_to(pb, syms, "up", "wPlayerY", 109, lambda v, t: v <= t, 160)
    s10 = save_shot(pb, beats, syms, 10, "overworld_north_bridge")
    assert s10["oy"] <= 110, f"Expected north of bridge (y<=110), got y={s10['oy']}"

    # Beat 11: Continue north & west to Gatrea entrance (78, 86) -> enter Gatrea ($06)
    hold_ow_to(pb, syms, "up", "wPlayerY", 90, lambda v, t: v <= t, 360)
    hold_ow_to(pb, syms, "left", "wPlayerX", 78, lambda v, t: v <= t, 360)
    hold_ow_to(pb, syms, "up", "wPlayerY", 86, lambda v, t: v <= t, 260)
    s11 = save_shot(pb, beats, syms, 11, "gatrea_approach_or_entry")
    print(f"    Reached after Gatrea walk: st={s11['state']} map=${s11['imap']:02X} ow=({s11['ox']},{s11['oy']})")

    pb.stop(save=False)
    print(f"\nCaptured {len(beats)} zero-injection beat screenshots in {OUT_DIR}/")
    if errors:
        print("ERRORS FOUND:")
        for e in errors:
            print(f"  - {e}")
        return 1
    print("ALL REACHED JOYPAD-ONLY BEATS PASSED (0 ERRORS)!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
