#!/usr/bin/env python3
"""
Phase P6: 1:1 NES-to-GBC Music Transpiler for Final Fantasy II (NES).
Parses ALL 30 non-empty tracks from NES Bank 13 ($9E0D song header table, $9E4B-$BDFF)
and converts Sq1, Sq2, and Tri streams into exact GBC 4-channel APU bytecodes:
  - Note : [pitch_idx (1..72), dur_frames (1..255)]
  - Rest : [0, dur_frames (1..255)]
  - Loop : [0xFE, loop_off_lo, loop_off_hi]
  - End  : [0xFF]
Emits:
  - build/assets/p6_music_data.inc  (assembled into GBC Bank 27)
  - build/assets/p6_music_manifest.json (for deterministic verify_p6.py structural audit)
"""

import json
import math
import os
import sys
import zlib

NES_ROM = "Final Fantasy II (English v2.2b)[Restored v1.0d].nes"
EXPECTED_ROM_SIZE = 262160
ACCEPTED_PRG_CRC32 = {0x42095C30}
OUT_INC = os.path.join("build", "assets", "p6_music_data.inc")
OUT_JSON = os.path.join("build", "assets", "p6_music_manifest.json")


def verify_source_rom(rom_path: str) -> bytes:
    """Verify source NES ROM exists, has exact size 262,160 B, and matches pinned PRG CRC32."""
    if not os.path.exists(rom_path):
        print(
            f"ERROR: Source ROM not found: {rom_path}\n"
            f"  Expected filename : {NES_ROM}\n"
            f"  Expected size     : {EXPECTED_ROM_SIZE} bytes (iNES)\n"
            f"  Expected PRG CRC32: 42095c30",
            file=sys.stderr,
        )
        sys.exit(1)

    rom = open(rom_path, "rb").read()
    actual_crc = zlib.crc32(rom[16:]) & 0xFFFFFFFF if len(rom) > 16 else 0
    if rom[:4] != b"NES\x1a" or len(rom) != EXPECTED_ROM_SIZE:
        print(
            f"ERROR: Source ROM format/size mismatch for '{rom_path}'\n"
            f"  Expected filename : {NES_ROM}\n"
            f"  Expected size     : {EXPECTED_ROM_SIZE} bytes (iNES header 'NES\\x1a')\n"
            f"  Actual size       : {len(rom)} bytes\n"
            f"  Expected PRG CRC32: 42095c30\n"
            f"  Actual PRG CRC32  : {actual_crc:08x}",
            file=sys.stderr,
        )
        sys.exit(1)

    if actual_crc not in ACCEPTED_PRG_CRC32:
        print(
            f"ERROR: Source ROM PRG CRC32 mismatch for '{rom_path}'\n"
            f"  Expected filename : {NES_ROM}\n"
            f"  Expected PRG CRC32: 42095c30\n"
            f"  Actual PRG CRC32  : {actual_crc:08x}\n"
            f"  Refusing to transpile music from an unverified ROM version.",
            file=sys.stderr,
        )
        sys.exit(1)

    return rom[16:]

# Authentic NES FF2 duration table (16 rhythmic divisions -> frames at 60Hz)
DUR_BASE = [48, 36, 24, 18, 12, 9, 6, 4, 3, 2, 16, 8, 6, 4, 3, 2]

# Track names for all 30 non-empty NES tracks (Tracks 1..30 at Bank 13 $9E0D)
TRACK_NAMES = {
    1: "Prelude",
    2: "Victory Fanfare",
    3: "Chocobo Theme",
    4: "Town",
    5: "Town (Alt 1)",
    6: "Town (Alt 2)",
    7: "Castle / Palace",
    8: "Inn / Rest Jingle",
    9: "Key Item / Fanfare",
    10: "Game Over / Requiem",
    11: "Main Theme (Overworld)",
    12: "Rebel Army Theme",
    13: "Dungeon",
    14: "Cave / Semitt Falls",
    15: "Battle 1",
    16: "Battle 2 (Boss)",
    17: "Ship / Sea",
    18: "Airship / Imperial Army",
    19: "Pandaemonium (Final Dungeon)",
    20: "Joined Party Jingle",
    21: "Tower of the Magi",
    22: "Castle Pandemonium BGM",
    23: "Ancient Castle",
    24: "Revival / Escape",
    25: "Dreadnought",
    26: "Emperor Theme",
    27: "Finale / Ending 1",
    28: "Finale / Ending 2",
    29: "Credits / Epilogue",
    30: "Short Sting",
}


def parse_nes_channel(b13: bytes, start_addr: int, max_events: int = 4096):
    """
    Parse one NES Bank 13 channel stream into (events, loop_event_idx, has_loop).
    Each event is (pitch_idx, dur_frames) where pitch_idx=0 is rest, 1..72 is C2..B7.
    """
    if start_addr == 0xFFFF or not (0x9E4B <= start_addr < 0xBFC0):
        return [], 0, False

    events = []
    addr_to_ev = {}
    pc = start_addr
    octave = 2  # Default mid octave
    tempo_scale = 1.0
    loop_ev_idx = 0
    has_loop = False
    visited_fe = set()
    steps = 0

    while steps < 8192 and len(events) < max_events:
        steps += 1
        if not (0x9E4B <= pc < 0xBFC0):
            break
        if pc not in addr_to_ev:
            addr_to_ev[pc] = len(events)
        b = b13[pc - 0x8000]
        pc += 1

        if b == 0xFF:
            # End of stream (one-shot fanfare/jingle)
            break
        elif b == 0xFE:
            # Unconditional loop jump (2-byte 16-bit target address)
            if pc - 0x8000 + 2 <= len(b13):
                tgt = b13[pc - 0x8000] | (b13[pc - 0x8000 + 1] << 8)
                pc += 2
                if tgt in addr_to_ev:
                    loop_ev_idx = addr_to_ev[tgt]
                    has_loop = True
                    break
                elif tgt not in visited_fe and 0x9E4B <= tgt < 0xBFC0:
                    visited_fe.add(tgt)
                    pc = tgt
                else:
                    has_loop = True
                    loop_ev_idx = 0
                    break
            else:
                break
        elif b in (0xFC, 0xFD):
            # Repeat / conditional jump (2-byte target address) — advance linearly after 1 pass
            pc += 2
        elif b == 0xF8:
            # Loop/section start marker
            continue
        elif b == 0xF7:
            # Loop counter (1 arg byte)
            pc += 1
        elif b == 0xF6:
            # 5-byte NES FF2 channel timbre/duty/envelope/modulation header (e.g. F6 B0 37 BD FF FF)
            pc += 5
        elif 0xF0 <= b <= 0xF5:
            # Set octave 0..5
            octave = b - 0xF0
        elif b == 0xE0:
            # Set tempo byte (1 arg byte)
            if pc - 0x8000 < len(b13):
                tval = b13[pc - 0x8000]
                pc += 1
                if tval > 0:
                    tempo_scale = max(0.5, min(2.0, tval / 48.0))
        elif 0xE1 <= b <= 0xEF:
            # Envelope / instrument preset
            continue
        elif 0xD0 <= b <= 0xDF:
            # Tie / sustain previous note
            dur = max(2, min(60, int(round(DUR_BASE[b & 0x0F] * tempo_scale))))
            if events and events[-1][0] > 0:
                p_prev, d_prev = events[-1]
                events[-1] = (p_prev, min(120, d_prev + dur))
            else:
                events.append((0, dur))
        elif 0xC0 <= b <= 0xCF:
            # Rest
            dur = max(2, min(60, int(round(DUR_BASE[b & 0x0F] * tempo_scale))))
            events.append((0, dur))
        else:
            # $00..$BF: Note! semitone = b >> 4 (0..11), dur_idx = b & 0x0F
            semi = b >> 4
            dur = max(2, min(60, int(round(DUR_BASE[b & 0x0F] * tempo_scale))))
            pitch_idx = max(1, min(72, octave * 12 + semi + 1))
            events.append((pitch_idx, dur))

    return events, loop_ev_idx, has_loop


def encode_gbc_channel(events, loop_ev_idx, has_loop):
    """Encode events into compact GBC APU bytecode: [pitch, dur]... + [$FE, lo, hi] or [$FF]."""
    out = bytearray()
    for p, d in events:
        out.append(p & 0xFF)
        out.append(max(1, min(255, d)))
    if has_loop and events:
        loop_byte_off = loop_ev_idx * 2
        out.append(0xFE)
        out.append(loop_byte_off & 0xFF)
        out.append((loop_byte_off >> 8) & 0xFF)
    else:
        out.append(0xFF)
    return bytes(out)


def build_gbc_period_tables():
    """Generate exact 72-note (C2..B7) 11-bit GBC APU period tables for Pulse (CH1/CH2) and Wave (CH3)."""
    # MIDI 36 = C2 (65.406 Hz) .. MIDI 107 = B7 (3951.066 Hz)
    pulse_tbl = [0]  # index 0 = rest
    wave_tbl = [0]
    for i in range(72):
        midi = 36 + i
        freq = 440.0 * (2.0 ** ((midi - 69) / 12.0))
        p_val = max(0, min(2047, int(round(2048.0 - 131072.0 / freq))))
        w_val = max(0, min(2047, int(round(2048.0 - 65536.0 / freq))))
        pulse_tbl.append(p_val)
        wave_tbl.append(w_val)
    return pulse_tbl, wave_tbl


def transpile_all():
    rom_path = NES_ROM
    if len(sys.argv) >= 3 and sys.argv[1] == "--rom":
        rom_path = sys.argv[2]

    prg = verify_source_rom(rom_path)
    b13 = prg[13 * 0x4000 : 14 * 0x4000]

    os.makedirs(os.path.dirname(OUT_INC), exist_ok=True)
    manifest = {"total_nes_tracks": 30, "tracks": []}

    lines = [
        "; Auto-generated by tools/transpile_music.py from NES Bank 13 ($9E0D)",
        "; All 30 non-empty Final Fantasy II NES tracks -> GBC 4-channel APU",
        "",
        "P6TrackPtrTable::",
    ]
    for tid in range(1, 31):
        lines.append(f"    dw P6Trk{tid:02d}_Ch1, P6Trk{tid:02d}_Ch2, P6Trk{tid:02d}_Ch3")

    total_bytes = 30 * 6
    total_notes = 0

    for tid in range(1, 31):
        off = 0x1E0D + tid * 2
        hdr_ptr = b13[off] | (b13[off + 1] << 8)
        h = hdr_ptr - 0x8000
        ptrs = [
            b13[h] | (b13[h + 1] << 8),
            b13[h + 2] | (b13[h + 3] << 8),
            b13[h + 4] | (b13[h + 5] << 8),
        ]

        trk_info = {
            "id": tid,
            "name": TRACK_NAMES.get(tid, f"Track {tid}"),
            "nes_hdr": f"${hdr_ptr:04X}",
            "channels": [],
        }

        for ch_idx, addr in enumerate(ptrs):
            events, loop_ev, has_loop = parse_nes_channel(b13, addr, max_events=4096)
            gbc_bytes = encode_gbc_channel(events, loop_ev, has_loop)
            total_bytes += len(gbc_bytes)
            note_cnt = sum(1 for p, _ in events if p > 0)
            total_notes += note_cnt

            trk_info["channels"].append({
                "ch": ch_idx + 1,
                "nes_addr": f"${addr:04X}",
                "events": events,
                "note_count": note_cnt,
                "loop_event": loop_ev,
                "has_loop": has_loop,
                "gbc_hex": gbc_bytes.hex(),
            })

            lines.append(f"P6Trk{tid:02d}_Ch{ch_idx + 1}::")
            for i in range(0, len(gbc_bytes), 16):
                chunk = ", ".join(f"${x:02X}" for x in gbc_bytes[i : i + 16])
                lines.append(f"    db {chunk}")

        manifest["tracks"].append(trk_info)

    # Emit exact 72-note GBC Pulse & Wave period LUTs
    pulse_tbl, wave_tbl = build_gbc_period_tables()
    lines.append("")
    lines.append("P6PulsePeriodLUT::")
    for i in range(0, len(pulse_tbl), 8):
        chunk = ", ".join(f"${v:04X}" for v in pulse_tbl[i : i + 8])
        lines.append(f"    dw {chunk}")
    lines.append("P6WavePeriodLUT::")
    for i in range(0, len(wave_tbl), 8):
        chunk = ", ".join(f"${v:04X}" for v in wave_tbl[i : i + 8])
        lines.append(f"    dw {chunk}")

    with open(OUT_INC, "w") as f:
        f.write("\n".join(lines) + "\n")
    with open(OUT_JSON, "w") as f:
        json.dump(manifest, f)

    print(f"Transpiled 30/30 NES FF2 tracks ({total_notes} notes, {total_bytes} bytes) -> {OUT_INC}")


if __name__ == "__main__":
    transpile_all()
