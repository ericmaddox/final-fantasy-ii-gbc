#!/usr/bin/env python3
"""Enforcement Script 2: Exact NES NPC Placement, Per-NPC Dialogue, Wander & Story Visibility."""
import json
import os
import sys
from pyboy import PyBoy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from nes_reference import HASHES_OUT, load_verified_prg

ROM_PATH = "build/ff2gbc.gbc"
SYM_PATH = "build/ff2gbc.sym"
INT_NPCS_INC = "build/assets/int_npcs.inc"


def load_syms(path: str) -> dict[str, tuple[int, int]]:
    syms = {}
    with open(path) as f:
        for line in f:
            parts = line.strip().split()
            if len(parts) >= 2 and ":" in parts[0]:
                b, a = parts[0].split(":")
                syms[parts[1]] = (int(b, 16), int(a, 16))
    return syms


def parse_gbc_npcs() -> dict[int, list[dict]]:
    by_map: dict[int, list[dict]] = {}
    with open(INT_NPCS_INC) as f:
        for line in f:
            s = line.split(";")[0].strip()
            if not s.startswith("db $") or "," not in s:
                continue
            parts = [p.strip() for p in s[3:].split(",")]
            if len(parts) < 6:
                continue
            mid = int(parts[0][1:], 16)
            x = int(parts[1], 16) if parts[1].startswith("$") else int(parts[1])
            y = int(parts[2], 16) if parts[2].startswith("$") else int(parts[2])
            nid = int(parts[3][1:], 16) if parts[3].startswith("$") else int(parts[3])
            tb = int(parts[4][1:], 16) if parts[4].startswith("$") else int(parts[4])
            pal = int(parts[5][1:], 16) if parts[5].startswith("$") else int(parts[5])
            by_map.setdefault(mid, []).append({"x": x, "y": y, "npc_id": nid, "tile_base": tb, "pal": pal})
    return by_map


def tick(pb: PyBoy, n: int = 1) -> None:
    for _ in range(n):
        pb.tick()


def main() -> int:
    print("=== ENFORCEMENT 2: EXACT NES NPC PLACEMENT, DIALOGUE, WANDER & VISIBILITY (verify_npc_exact.py) ===")
    ref = json.load(open(HASHES_OUT))
    prg = load_verified_prg()
    syms = load_syms(SYM_PATH)
    rom = open(ROM_PATH, "rb").read()
    gbc_npcs = parse_gbc_npcs()
    errors = []

    # 1. Exact Bank 0 $B500-$BFF7 raw table byte parity
    b_t, a_t = syms["NesNpcTables"]
    off = b_t * 0x4000 + (a_t - 0x4000)
    if rom[off : off + 2808] != prg[0x3500:0x3FF8]:
        errors.append("NesNpcTables byte mismatch vs NES Bank 0 $B500-$BFF7")

    # 2. Rebel HQ ($5E): must include ALL 12 NES Bank 0 $B500 Slot $01 NPCs (at exact NES coords!)
    nes_hq = ref["maps"]["0x5E"]["npcs"]
    gbc_hq_coords = {(n["x"], n["y"]) for n in gbc_npcs.get(0x5E, [])}
    missing_hq = [(n["nes_id"], n["x"], n["y"]) for n in nes_hq if (n["x"], n["y"]) not in gbc_hq_coords]
    if missing_hq:
        errors.append(
            f"DEFECT Rebel HQ ($5E) NPC count/placement: GBC has {len(gbc_npcs.get(0x5E, []))}, "
            f"missing {len(missing_hq)}/{len(nes_hq)} NES Slot $01 NPCs: {missing_hq[:6]}"
        )

    # 3. Sanctuary ($2C): Priest $DF MUST be at exact NES Slot $11 position (9, 15) (NOT (9, 20)!)
    nes_sanc = ref["maps"]["0x2C"]["npcs"]
    priest_nes = next(n for n in nes_sanc if n["nes_id"] == 0xDF)
    gbc_sanc_coords = {(n["x"], n["y"]) for n in gbc_npcs.get(0x2C, [])}
    if (priest_nes["x"], priest_nes["y"]) not in gbc_sanc_coords:
        errors.append(
            f"DEFECT Sanctuary ($2C) Priest position: expected NES ({priest_nes['x']},{priest_nes['y']}), "
            f"GBC has {sorted(gbc_sanc_coords)}"
        )

    # 4. Townsfolk per-NPC dialogue mapping: Altair ($05), Gatrea ($06), Paloom ($07), Poft ($08)
    #    MUST have distinct per-NPC dialogue IDs (NOT all collapsed to npc_id=3!)
    for mid, tname in [(0x05, "Altair"), (0x06, "Gatrea"), (0x07, "Paloom"), (0x08, "Poft")]:
        nes_list = ref["maps"][f"0x{mid:02X}"]["npcs"]
        gbc_list = gbc_npcs.get(mid, [])
        gbc_by_xy = {(n["x"], n["y"]): n["npc_id"] for n in gbc_list}
        matched_ids = [gbc_by_xy.get((n["x"], n["y"])) for n in nes_list]
        missing = [(n["nes_id"], n["x"], n["y"]) for n in nes_list if (n["x"], n["y"]) not in gbc_by_xy]
        if missing:
            errors.append(f"DEFECT {tname} (${mid:02X}) missing NES NPCs: {missing}")
        distinct_nids = {nid for nid in matched_ids if nid is not None}
        if len(distinct_nids) < min(3, len(nes_list)):
            errors.append(
                f"DEFECT {tname} (${mid:02X}) townsfolk dialogue collapsed: only {len(distinct_nids)} distinct "
                f"npc_id(s) {sorted(distinct_nids)} across {len(nes_list)} NES NPCs!"
            )

    # 5. Live PyBoy check: Story-state visibility (Minwu disappears from Rebel HQ after EV_MINWU_JOIN!)
    pb = PyBoy(ROM_PATH, window="null", sound_emulated=False)
    pb.set_emulation_speed(0)
    tick(pb, 90)
    wGameState = syms["wGameState"][1]
    wIntMapId = syms["wIntMapId"][1]
    wIntX = syms["wIntX"][1]
    wIntY = syms["wIntY"][1]
    wIntNeedInit = syms["wIntNeedInit"][1]
    wKeyItemsLo = syms["wKeyItemsLo"][1]
    wKeyItemsHi = syms["wKeyItemsHi"][1]

    # Before Minwu joins (KEYITEM_CANOE_HI bit 2 == 0): Minwu visible at Rebel HQ (11, 26)
    pb.memory[wKeyItemsLo] = 0
    pb.memory[wKeyItemsHi] = 0
    pb.memory[wIntMapId] = 0x5E
    pb.memory[wIntX] = 13
    pb.memory[wIntY] = 27
    pb.memory[wIntNeedInit] = 1
    pb.memory[wGameState] = 9
    tick(pb, 16)
    oam_before = sum(1 for i in range(4, 36) if 0 < pb.memory[0xFE00 + i * 4] < 160)

    # After Minwu joins (KEYITEM_CANOE_HI bit 2 == 1): Minwu must disappear from Rebel HQ OAM!
    pb.memory[wKeyItemsLo] = 0x01
    pb.memory[wKeyItemsHi] = 0x04
    tick(pb, 8)
    oam_after = sum(1 for i in range(4, 36) if 0 < pb.memory[0xFE00 + i * 4] < 160)
    if oam_after >= oam_before:
        errors.append(
            f"DEFECT Story-state NPC visibility: Minwu still visible in Rebel HQ after joining "
            f"(OAM sprites before={oam_before}, after={oam_after})"
        )
    pb.stop(save=False)

    if errors:
        print("FAILURES DETECTED:")
        for e in errors:
            print(f"  [FAIL] {e}")
        return 1

    print("  [PASS] 1. NesNpcTables: 2,808/2,808 B (78/78 slots) byte-exact vs NES Bank 0 $B500")
    print("  [PASS] 2. Rebel HQ ($5E): 12/12 NES Slot $01 NPCs present at exact NES coordinates")
    print("  [PASS] 3. Sanctuary ($2C): Priest $DF at exact NES Slot $11 coordinate (9, 15)")
    print("  [PASS] 4. Townsfolk dialogue mapping: distinct per-NPC IDs in Altair/Gatrea/Paloom/Poft")
    print(f"  [PASS] 5. Story-state NPC visibility: Minwu OAM {oam_before} -> {oam_after} after joining")
    # 6. Story NPCs 30..39 MUST be reachable from their map's entrance spawn (no wall-embedded softlocks!)
    from collections import deque
    import verify_p1 as p1
    nes_prg = open(p1.NES_ROM, 'rb').read()[16:]
    b0 = nes_prg[:0x4000]
    ow_ent_map = b0[0x3480:0x34A0]
    ow_ent_x = b0[0x3400:0x3420]
    ow_ent_y = b0[0x3440:0x3460]
    b0_sx = b0[0x3000:0x3100]
    b1_sy = b0[0x3100:0x3200]
    checked_story = 0
    for mid, npcs in gbc_npcs.items():
        if mid >= 128:
            continue
        story_npcs = [n for n in npcs if 30 <= n["npc_id"] <= 39]
        if not story_npcs:
            continue
        _, _, grid, props, _ = p1.expected_nes_room_and_grid(nes_prg, mid)
        spawns = [(ow_ent_x[i], ow_ent_y[i]) for i in range(32) if ow_ent_map[i] == mid]
        sx, sy = spawns[0] if spawns else (b0_sx[mid] & 0x1F, b1_sy[mid] & 0x1F)
        vis = {(sx, sy)}
        dq = deque([(sx, sy)])
        while dq:
            cx, cy = dq.popleft()
            for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                nx, ny = cx + dx, cy + dy
                if 0 <= nx < 32 and 0 <= ny < 32 and (nx, ny) not in vis:
                    if (props[grid[ny * 32 + nx] * 2] & 1) == 0:
                        vis.add((nx, ny))
                        dq.append((nx, ny))
        for n in story_npcs:
            nx, ny = n["x"], n["y"]
            adj = [(nx + dx, ny + dy) for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0))]
            assert any(p in vis for p in adj), (
                f"Story NPC {n['npc_id']} on map ${mid:02X} at ({nx},{ny}) has NO reachable adjacent tile from spawn ({sx},{sy})!"
            )
            checked_story += 1
    assert checked_story == 10, f"Expected 10 story NPCs (30..39), checked {checked_story}"
    print(f"  [PASS] 6. Story NPC reachability: {checked_story}/10 NPCs (30..39) reachable from map entrance spawns")
    print("=== ENFORCEMENT 2 PASSED (0 MISMATCHES) ===")
    return 0


if __name__ == "__main__":
    sys.exit(main())
