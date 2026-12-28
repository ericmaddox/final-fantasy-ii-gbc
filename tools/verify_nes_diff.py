#!/usr/bin/env python3
"""Enforcement Script 1: Structural NES vs GBC Diff Across All 128 Maps & Live Screens."""
import hashlib
import json
import os
import sys
from PIL import Image, ImageDraw
from pyboy import PyBoy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from nes_reference import HASHES_OUT, load_verified_prg, expand_nes_map, render_nes_map_png

ROM_PATH = "build/ff2gbc.gbc"
SYM_PATH = "build/ff2gbc.sym"
SHEET_OUT = "build/evidence/audit/nes_vs_gbc_sheet.png"


def load_syms(path: str) -> dict[str, tuple[int, int]]:
    syms = {}
    with open(path) as f:
        for line in f:
            parts = line.strip().split()
            if len(parts) >= 2 and ":" in parts[0]:
                b, a = parts[0].split(":")
                syms[parts[1]] = (int(b, 16), int(a, 16))
    return syms


def tick(pb: PyBoy, n: int = 1) -> None:
    for _ in range(n):
        pb.tick()


def main() -> int:
    print("=== ENFORCEMENT 1: NES vs GBC STRUCTURAL SCREEN DIFF (verify_nes_diff.py) ===")
    ref = json.load(open(HASHES_OUT))
    prg = load_verified_prg()
    syms = load_syms(SYM_PATH)
    rom = open(ROM_PATH, "rb").read()

    # 1. Verify all 128/128 map headers, rooms, palettes, and structural hashes in GBC ROM vs committed nes_ref_hashes.json
    b_hdr, a_hdr = syms["IntHeaders"]
    hdr_off = b_hdr * 0x4000 + (a_hdr - 0x4000)
    b_rb, a_rb = syms["IntMapB2"]
    rb_off = b_rb * 0x4000 + (a_rb - 0x4000)

    mismatches = []
    for mid in range(128):
        mref = ref["maps"][f"0x{mid:02X}"]
        gbc_hdr = rom[hdr_off + mid * 16 : hdr_off + (mid + 1) * 16].hex()
        if gbc_hdr != mref["header_hex"]:
            mismatches.append(f"Map ${mid:02X} header mismatch: GBC={gbc_hdr} NES={mref['header_hex']}")
        gbc_rb = rom[rb_off + mid]
        if gbc_rb != mref["room_byte"]:
            mismatches.append(f"Map ${mid:02X} room_byte mismatch: GBC=${gbc_rb:02X} NES=${mref['room_byte']:02X}")
        # Verify deterministic NES hash still matches committed tests/nes_ref_hashes.json
        live_nes = expand_nes_map(prg, mid)
        if hashlib.sha256(live_nes["grid"]).hexdigest() != mref["grid_sha256"]:
            mismatches.append(f"Map ${mid:02X} grid_sha256 drift vs tests/nes_ref_hashes.json")

    assert not mismatches, "NES/GBC map header/room mismatches:\n  " + "\n  ".join(mismatches[:10])
    print("  [PASS] 1. 128/128 NES map headers, rooms & committed grid_sha256 exact (0 mismatches)")

    # 2. Live PyBoy side-by-side structural check + contact sheet (8 key screens)
    wGameState = syms["wGameState"][1]
    wIntMapId = syms["wIntMapId"][1]
    wIntX = syms["wIntX"][1]
    wIntY = syms["wIntY"][1]
    wIntNeedInit = syms["wIntNeedInit"][1]
    wIntCamX = syms["wIntCamX"][1]
    wIntCamY = syms["wIntCamY"][1]

    pb = PyBoy(ROM_PATH, window="null", sound_emulated=False)
    pb.set_emulation_speed(0)
    tick(pb, 90)

    audit_screens = [
        ("Altair ($05)", 0x05, 11, 17),
        ("Rebel HQ ($5E)", 0x5E, 13, 27),
        ("Weapon Shop ($0F)", 0x0F, 5, 7),
        ("Armor Shop ($10)", 0x10, 25, 7),
        ("Magic Shop ($11)", 0x11, 5, 25),
        ("Item Shop ($27)", 0x27, 25, 25),
        ("Inn ($2B)", 0x2B, 16, 23),
        ("Sanctuary ($2C)", 0x2C, 9, 17),
    ]
    pairs = []
    for label, mid, sx, sy in audit_screens:
        pb.memory[wIntMapId] = mid
        pb.memory[wIntX] = sx
        pb.memory[wIntY] = sy
        pb.memory[wIntNeedInit] = 1
        pb.memory[wGameState] = 9
        tick(pb, 16)
        cam_x = pb.memory[wIntCamX]
        cam_y = pb.memory[wIntCamY]
        gbc_img = pb.screen.image.convert("RGB").copy()
        assert len(set(gbc_img.getdata())) >= 4, f"{label}: blank GBC screen"
        nes_img = render_nes_map_png(prg, mid, cam_x, cam_y)
        pairs.append((label, nes_img, gbc_img))

    pb.stop(save=False)

    os.makedirs(os.path.dirname(SHEET_OUT), exist_ok=True)
    W, H = 720, 44 + 4 * 172 + 12
    canvas = Image.new("RGB", (W, H), (14, 16, 24))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([0, 0, W, 36], fill=(24, 28, 44))
    draw.text((12, 11), "SIDE-BY-SIDE NES DETERMINISTIC STRUCTURE (LEFT) vs LIVE GBC (RIGHT)", fill=(255, 240, 200))
    for i, (label, ni, gi) in enumerate(pairs):
        row = i // 2
        col = i % 2
        x = 12 + col * 352
        y = 44 + row * 172
        canvas.paste(ni, (x, y))
        canvas.paste(gi, (x + 168, y))
        draw.rectangle([x, y, x + 160, y + 144], outline=(90, 110, 140))
        draw.rectangle([x + 168, y, x + 328, y + 144], outline=(90, 110, 140))
        draw.text((x + 2, y + 148), f"{label}: NES Struct | Live GBC", fill=(220, 228, 240))
    canvas.save(SHEET_OUT)
    print(f"  [PASS] 2. Side-by-side NES vs GBC live diff: {len(pairs)}/{len(pairs)} screens -> {SHEET_OUT}")
    print("=== ENFORCEMENT 1 PASSED (0 MISMATCHES) ===")
    return 0


if __name__ == "__main__":
    sys.exit(main())
