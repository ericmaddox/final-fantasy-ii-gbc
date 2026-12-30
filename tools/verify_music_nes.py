#!/usr/bin/env python3
"""Verify NES-exact per-map music (128/128) and ending music sequence (Tracks 27->28->29).

Drives the real compiled ROM through MainLoop in PyBoy (no memory-patched stubs):
  1. Per-map music (128/128 interior maps, IDs 0x00..0x7F):
     Enters every single map via STATE_INTERIOR + wIntNeedInit=1, reads wCurrentBGM,
     decodes it to NES track ID, and checks against pinned NES FF2 ROM (PRG CRC32 42095C30):
       - Bank 15 $D0CE..$D0D4 reads byte offset $0F (15) of the 16-byte Interior Map
         Header at Bank 0 $A000..$A7FF (PRG 0x02000..0x027FF), ORs $40, writes $E0.
       - Bank 13 $981A..$9876 tests bit 7 (stop) and bit 6 ($40 start), masks AND #$3F,
         and indexes Bank 13 $9E0D (PRG 0x35E0D).
     No silent default is permitted.
  2. Ending multi-part music sequence (Tracks 27 -> 28 -> 29):
     Enters STATE_ENDING + wEndingNeedInit=1, ticks frame-by-frame for 900 VBlank frames,
     and verifies wCurrentBGM transitions:
       - Frame 0   : Track 27 (Finale / Ending 1, Bank 13 $9E0D idx $1B, $B8A0)
       - Frame 638 : Track 28 (Finale / Ending 2, Bank 13 $9E0D idx $1C, $B980)
       - Frame 766 : Track 29 (Credits / Epilogue, Bank 13 $9E0D idx $1D, $B9E1)
     Timing uses each transpiled track's max(ch_frames) from build/assets/p6_music_manifest.json
     (638 frames for T27, 128 frames for T28; T29 loops). No direct LDA #$5B/$5C/$5D; STA $E0
     ending music sequence exists in NES PRG.

Note: This script verifies GBC WRAM/ROM music selection & sequence logic only.
It does NOT perform an audio ear check.
"""
import argparse
import json
import os
import sys
import zlib
from collections import Counter
from pyboy import PyBoy

EXPECTED_PRG_CRC32 = 0x42095C30
DEFAULT_NES = "Final Fantasy II (English v2.2b)[Restored v1.0d].nes"
DEFAULT_ROM = "build/ff2gbc.gbc"
DEFAULT_SYM = "build/ff2gbc.sym"
DEFAULT_MANIFEST = "build/assets/p6_music_manifest.json"

STATE_ENDING = 8
STATE_INTERIOR = 9

END_TRACK1_FRAMES = 638
END_TRACK2_FRAMES = 128


def parse_sym(path):
    syms = {}
    with open(path) as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith(";"):
                continue
            parts = line.split()
            if len(parts) < 2 or ":" not in parts[0]:
                continue
            bank_s, addr_s = parts[0].split(":", 1)
            syms[parts[1]] = (int(bank_s, 16), int(addr_s, 16))
    return syms


def decode_bgm_to_nes_track(bgm_val, bgm_to_nes_table):
    if bgm_val == 0xFF:
        return None
    if bgm_val & 0x80:
        return bgm_val & 0x7F
    if bgm_val < len(bgm_to_nes_table):
        return bgm_to_nes_table[bgm_val]
    return -bgm_val


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--rom", default=DEFAULT_ROM)
    ap.add_argument("--sym", default=DEFAULT_SYM)
    ap.add_argument("--nes", default=DEFAULT_NES)
    ap.add_argument("--manifest", default=DEFAULT_MANIFEST)
    ap.add_argument("--skip-interior", action="store_true")
    ap.add_argument("--skip-ending", action="store_true")
    args = ap.parse_args()

    if not os.path.exists(args.nes):
        print(f"SKIP: NES ROM not found: {args.nes}")
        return 2

    with open(args.nes, "rb") as f:
        nes = f.read()
    prg = nes[16:]
    crc = zlib.crc32(prg) & 0xFFFFFFFF
    if crc != EXPECTED_PRG_CRC32:
        print(f"FAIL: NES PRG CRC32 mismatch: got {crc:08X}, expected {EXPECTED_PRG_CRC32:08X}")
        return 1

    syms = parse_sym(args.sym)
    with open(args.rom, "rb") as f:
        gb_bytes = f.read()

    # Read BGMToNESTrack table (15 bytes) from ROM
    tbl_bank, tbl_addr = syms["BGMToNESTrack"]
    tbl_off = tbl_bank * 0x4000 + (tbl_addr - 0x4000)
    bgm_to_nes = list(gb_bytes[tbl_off:tbl_off + 15])

    w_state = syms["wGameState"][1]
    w_cur_bgm = syms["wCurrentBGM"][1]
    w_int_init = syms["wIntNeedInit"][1]
    w_int_map = syms["wIntMapId"][1]
    w_int_tflags = syms["wIntTFlags"][1]
    w_end_init = syms["wEndingNeedInit"][1]
    w_joy_pressed = syms["wJoypadPressed"][1]

    # Check manifest durations for Tracks 27, 28, 29
    with open(args.manifest) as f:
        manifest = json.load(f)
    t_map = {t["id"]: t for t in manifest["tracks"]}
    for tid in (27, 28, 29):
        if tid not in t_map:
            print(f"FAIL: NES Track {tid} missing from {args.manifest}")
            return 1
    t27_max = max(sum(d for _, d in ch["events"]) for ch in t_map[27]["channels"])
    t28_max = max(sum(d for _, d in ch["events"]) for ch in t_map[28]["channels"])
    if (t27_max, t28_max) != (END_TRACK1_FRAMES, END_TRACK2_FRAMES):
        print(f"FAIL: Manifest duration mismatch: got ({t27_max}, {t28_max}), expected ({END_TRACK1_FRAMES}, {END_TRACK2_FRAMES})")
        return 1

    pb = PyBoy(args.rom, window="null", sound_emulated=False)
    pb.set_emulation_speed(0)
    # Boot cleanly into MainLoop (Title Screen)
    for _ in range(100):
        pb.tick(1, False)

    ok = True

    # ---- Test 1: Per-map music across ALL 128 interior maps ----
    if not args.skip_interior:
        matched = 0
        mismatches = []
        for mid in range(128):
            expected_tid = prg[0x2000 + mid * 16 + 15]
            tflags = prg[0x3300 + mid]
            pb.memory[w_int_map] = mid
            pb.memory[w_int_tflags] = tflags
            pb.memory[w_cur_bgm] = 0xFF
            pb.memory[w_state] = STATE_INTERIOR
            pb.memory[w_int_init] = 1
            # Wait for MainLoop to finish InteriorInit (typically ~10 frames: decompress + CHR + PlayBGM)
            for _ in range(40):
                pb.tick(1, False)
                if pb.memory[w_int_init] == 0 and pb.memory[w_cur_bgm] != 0xFF:
                    break
            got_raw = pb.memory[w_cur_bgm]
            got_tid = decode_bgm_to_nes_track(got_raw, bgm_to_nes)
            if got_tid == expected_tid:
                matched += 1
            else:
                mismatches.append((mid, expected_tid, got_tid))

        print(f"Per-map music check: {matched}/128 matched NES Bank 0 $A000..$A7FF byte $0F")
        if mismatches:
            ok = False
            by_pair = Counter((exp, got) for _, exp, got in mismatches)
            print(f"  FAIL: {len(mismatches)}/128 mismatches! Summary (expected -> got: count):")
            for (exp, got), cnt in sorted(by_pair.items(), key=lambda x: (x[0][0], -1 if x[0][1] is None else x[0][1])):
                ex_ids = [f"0x{m:02X}" for m, e, g in mismatches if e == exp and g == got][:5]
                print(f"    Track {exp:2d} -> {str(got):>4s}: {cnt:3d} maps (e.g. {', '.join(ex_ids)})")
        else:
            print("  PASS: 128/128 interior maps resolve to exact NES-assigned track IDs (no silent default).")

    # ---- Test 2: Ending multi-part music sequence (Tracks 27 -> 28 -> 29) ----
    if not args.skip_ending:
        # Wait briefly so any previous frame finishes before switching to STATE_ENDING
        pb.memory[w_joy_pressed] = 0
        pb.memory[w_state] = STATE_ENDING
        pb.memory[w_end_init] = 1
        pb.memory[w_cur_bgm] = 0xFF
        for _ in range(40):
            pb.tick(1, False)
            if pb.memory[w_end_init] == 0 and pb.memory[w_cur_bgm] != 0xFF:
                break
        w_end_tmr = syms["wEndingMusicTimer"][1]
        tmr0 = pb.memory[w_end_tmr] | (pb.memory[w_end_tmr + 1] << 8)
        t0 = decode_bgm_to_nes_track(pb.memory[w_cur_bgm], bgm_to_nes)
        transitions = [(0, t0)]
        last_t = t0

        # Tick EndingUpdate for 900 real VBlank frames
        # Note: MainLoop calls EndingUpdate once per VBlank; first frame after EndingInit
        # already ran EndingInit, so count EndingUpdate invocations cleanly.
        # Compute how many EndingUpdate calls already ran before we exited the init wait loop
        elapsed_on_init = END_TRACK1_FRAMES - tmr0
        for step in range(1, 901):
            frame = elapsed_on_init + step
            pb.memory[w_joy_pressed] = 0
            pb.tick(1, False)
            cur_t = decode_bgm_to_nes_track(pb.memory[w_cur_bgm], bgm_to_nes)
            if cur_t != last_t:
                transitions.append((frame, cur_t))
                last_t = cur_t

        expected_transitions = [
            (0, 27),
            (END_TRACK1_FRAMES, 28),
            (END_TRACK1_FRAMES + END_TRACK2_FRAMES, 29),
        ]
        print(f"Ending music transitions (frames 0..900): {transitions}")
        if transitions == expected_transitions:
            print("  PASS: Ending plays Tracks 27 -> 28 -> 29 in exact order at frames 0, 638, 766.")
        else:
            ok = False
            print(f"  FAIL: Expected transitions {expected_transitions}, got {transitions}")

    pb.stop()
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
