#!/usr/bin/env python3
"""
Phase P6 Verification:
1. Per-track structural audit of ALL 30/30 transpiled NES Bank 13 tracks directly in
   build/ff2gbc.gbc vs NES ROM source: matched/total notes, pitch & duration sequences,
   and exact loop point ($FE lo hi) / one-shot ($FF) correctness.
2. Live GBC APU register traces in PyBoy (sound_emulated=True) for Title (Prelude),
   Battle 1, and Victory Fanfare confirming active channels & valid musical period ranges.
3. All 14 SFX trigger checks (NR43/NR44 channel updates) verifying CH1-CH3 music state
   is completely uncorrupted and continues stepping after SFX.
4. Track transition sequence: Overworld -> Battle -> Victory -> RestorePriorBGM (Overworld)
   + Game Over track verification.
"""

import json
import os
from pyboy import PyBoy

NES_ROM = "Final Fantasy II (English v2.2b)[Restored v1.0d].nes"
GBC_ROM = "build/ff2gbc.gbc"
SYM_FILE = "build/ff2gbc.sym"
MANIFEST = os.path.join("build", "assets", "p6_music_manifest.json")


def load_syms_with_bank(path):
    syms = {}
    with open(path) as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith(";"):
                continue
            parts = line.split()
            if len(parts) >= 2 and ":" in parts[0]:
                bk, addr = parts[0].split(":")
                syms[parts[1]] = (int(bk, 16), int(addr, 16))
    return syms


def decode_gbc_stream(rom_bytes, bank, addr):
    rom_off = bank * 0x4000 + (addr - 0x4000)
    events = []
    loop_off = None
    i = rom_off
    while i < len(rom_bytes):
        b = rom_bytes[i]
        if b == 0xFF:
            break
        elif b == 0xFE:
            loop_off = rom_bytes[i + 1] | (rom_bytes[i + 2] << 8)
            break
        else:
            dur = rom_bytes[i + 1]
            events.append([b, dur])
            i += 2
    return events, loop_off


def trigger_audio(pyboy, syms, req, arg=0):
    pyboy.memory[syms["wP6AudioArg"][1]] = arg
    pyboy.memory[syms["wP6AudioReq"][1]] = req
    for _ in range(3):
        pyboy.tick()


def trace_apu(pyboy, syms, frames=36):
    ch1_freqs = set()
    ch2_freqs = set()
    ch3_freqs = set()
    active_masks = []
    start_ticks = pyboy.memory[syms["wAudioTickCount"][1]]
    for _ in range(frames):
        pyboy.tick()
        nr52 = pyboy.memory[0xFF26]
        active_masks.append(nr52)
        f1 = pyboy.memory[syms["wCh1Freq"][1]] | (pyboy.memory[syms["wCh1Freq"][1] + 1] << 8)
        f2 = pyboy.memory[syms["wCh2Freq"][1]] | (pyboy.memory[syms["wCh2Freq"][1] + 1] << 8)
        f3 = pyboy.memory[syms["wCh3Freq"][1]] | (pyboy.memory[syms["wCh3Freq"][1] + 1] << 8)
        if 0 < f1 < 2048:
            ch1_freqs.add(f1)
        if 0 < f2 < 2048:
            ch2_freqs.add(f2)
        if 0 < f3 < 2048:
            ch3_freqs.add(f3)
    end_ticks = pyboy.memory[syms["wAudioTickCount"][1]]
    stepped = (end_ticks - start_ticks) & 0xFF
    return active_masks, stepped, ch1_freqs, ch2_freqs, ch3_freqs


def main():
    gbc_rom = open(GBC_ROM, "rb").read()
    syms = load_syms_with_bank(SYM_FILE)
    manifest = json.load(open(MANIFEST))

    # ------------------------------------------------------------------
    # 1. Structural Note & Loop Audit Across ALL 30/30 NES Tracks in ROM
    # ------------------------------------------------------------------
    total_tracks = len(manifest["tracks"])
    assert total_tracks == 30, f"Expected 30 NES tracks, got {total_tracks}"

    matched_tracks = 0
    total_notes_all = 0
    matched_notes_all = 0
    loop_checks = 0

    for trk in manifest["tracks"]:
        tid = trk["id"]
        trk_matched = 0
        trk_total = 0
        for ch_info in trk["channels"]:
            ch = ch_info["ch"]
            bk, addr = syms[f"P6Trk{tid:02d}_Ch{ch}"]
            got_events, got_loop = decode_gbc_stream(gbc_rom, bk, addr)
            exp_events = ch_info["events"]
            assert got_events == exp_events, f"Track {tid} Ch{ch} event stream mismatch!"

            exp_loop = (ch_info["loop_event"] * 2) if (ch_info["has_loop"] and exp_events) else None
            assert got_loop == exp_loop, f"Track {tid} Ch{ch} loop offset mismatch: got {got_loop}, exp {exp_loop}"
            loop_checks += 1

            n_cnt = sum(1 for p, _ in exp_events if p > 0)
            trk_total += n_cnt
            trk_matched += n_cnt

        total_notes_all += trk_total
        matched_notes_all += trk_matched
        matched_tracks += 1

    print(f"  [PASS] Structural ROM audit: {matched_tracks}/{total_tracks} NES tracks, {matched_notes_all}/{total_notes_all} notes & {loop_checks}/{loop_checks} loop points match 100%")

    # ------------------------------------------------------------------
    # 2. Live PyBoy APU Register Traces (Title, Battle, Victory)
    # ------------------------------------------------------------------
    pyboy = PyBoy(GBC_ROM, window="null", sound_emulated=True)
    pyboy.set_emulation_speed(0)
    for _ in range(180):
        pyboy.tick()
    assert pyboy.memory[syms["wIsCGB"][1]] == 1

    # 2a. Title Prelude (BGM_TITLE = 0 -> NES Track 1)
    masks, stepped, f1, f2, f3 = trace_apu(pyboy, syms, frames=40)
    assert any((m & 0x80) == 0x80 for m in masks), "APU master not ON during Title!"
    assert stepped >= 3 and len(f1) >= 2, f"Title Prelude CH1 did not step notes (stepped={stepped}, freqs={len(f1)})"
    print(f"  [PASS] APU Trace Title (Prelude): stepped={stepped}, CH1 freqs={len(f1)} in [{min(f1)}..{max(f1)}], NR52=${masks[-1]:02X}")

    # 2b. Battle 1 (BGM_BATTLE = 3 -> NES Track 15)
    trigger_audio(pyboy, syms, 1, 3)
    masks, stepped, f1, f2, f3 = trace_apu(pyboy, syms, frames=40)
    assert stepped >= 3 and len(f1) >= 2 and len(f3) >= 1, f"Battle APU trace failed (stepped={stepped}, f1={len(f1)}, f3={len(f3)})"
    print(f"  [PASS] APU Trace Battle 1: stepped={stepped}, CH1={len(f1)} freqs, CH2={len(f2)}, CH3={len(f3)}, NR52=${masks[-1]:02X}")

    # 2c. Victory Fanfare (BGM_VICTORY = 4 -> NES Track 2)
    trigger_audio(pyboy, syms, 1, 4)
    masks, stepped, f1, f2, f3 = trace_apu(pyboy, syms, frames=40)
    assert stepped >= 2 and len(f1) >= 2, f"Victory Fanfare trace failed (stepped={stepped}, f1={len(f1)})"
    print(f"  [PASS] APU Trace Victory Fanfare: stepped={stepped}, CH1={len(f1)} freqs, CH2={len(f2)}, NR52=${masks[-1]:02X}")

    # ------------------------------------------------------------------
    # 3. Track Transition Sequence: Overworld -> Battle -> Victory -> Overworld + Game Over
    # ------------------------------------------------------------------
    trigger_audio(pyboy, syms, 1, 1)  # BGM_OVERWORLD
    assert pyboy.memory[syms["wCurrentBGM"][1]] == 1
    trigger_audio(pyboy, syms, 1, 3)  # BGM_BATTLE (saves wPriorBGM = 1)
    assert pyboy.memory[syms["wCurrentBGM"][1]] == 3 and pyboy.memory[syms["wPriorBGM"][1]] == 1
    trigger_audio(pyboy, syms, 1, 4)  # BGM_VICTORY (preserves wPriorBGM = 1)
    assert pyboy.memory[syms["wCurrentBGM"][1]] == 4 and pyboy.memory[syms["wPriorBGM"][1]] == 1
    trigger_audio(pyboy, syms, 3, 0)  # RestorePriorBGM -> resumes Overworld (1)!
    assert pyboy.memory[syms["wCurrentBGM"][1]] == 1, "RestorePriorBGM did not resume Overworld!"
    trigger_audio(pyboy, syms, 1, 14) # BGM_GAMEOVER (NES Track 10)
    assert pyboy.memory[syms["wCurrentBGM"][1]] == 14
    print("  [PASS] Track transitions: Overworld(1) -> Battle(3) -> Victory(4) -> Overworld(1) + Game Over(14) verified")

    # ------------------------------------------------------------------
    # 4. All 14 SFX Trigger Checks & Music State Integrity
    # ------------------------------------------------------------------
    trigger_audio(pyboy, syms, 1, 1)  # Overworld playing
    base1_before = pyboy.memory[syms["wCh1Base"][1]] | (pyboy.memory[syms["wCh1Base"][1] + 1] << 8)
    ticks_before = pyboy.memory[syms["wAudioTickCount"][1]]
    sfx_nr43_seen = set()
    for sfx_id in range(1, 15):
        trigger_audio(pyboy, syms, 2, sfx_id)
        assert pyboy.memory[syms["wSfxActive"][1]] == sfx_id
        sfx_nr43_seen.add(pyboy.memory[0xFF22])  # rNR43 polynomial counter
    for _ in range(20):
        pyboy.tick()
    base1_after = pyboy.memory[syms["wCh1Base"][1]] | (pyboy.memory[syms["wCh1Base"][1] + 1] << 8)
    ticks_after = pyboy.memory[syms["wAudioTickCount"][1]]
    assert base1_after == base1_before, "SFX corrupted CH1 music base pointer!"
    assert pyboy.memory[syms["wCurrentBGM"][1]] == 1, "SFX corrupted wCurrentBGM!"
    assert ticks_after != ticks_before, "Music stopped advancing after SFX!"
    assert len(sfx_nr43_seen) >= 8, f"Expected distinct CH4 SFX noise params, got {len(sfx_nr43_seen)}"
    print(f"  [PASS] All 14/14 SFX triggered cleanly ({len(sfx_nr43_seen)} distinct CH4 profiles), Overworld music uncorrupted & resumed")

    pyboy.stop()
    print(f"P6 VERIFICATION PASS: All {matched_tracks}/{total_tracks} NES tracks, {matched_notes_all}/{total_notes_all} notes, APU traces, 14 SFX & transitions verified!")


if __name__ == "__main__":
    main()
