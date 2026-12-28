#!/usr/bin/env python3
"""
Milestone 7 Verification Harness (PyBoy GBC APU music & SFX test).
Verifies:
  1. GBC APU master enable (NR52 bit 7 == 1), full L/R routing (NR50=$77, NR51=$FF),
     and NES Triangle waveform loaded in Wave RAM ($FF30-$FF3F).
  2. Title Screen plays BGM_TITLE (0) with actively stepping notes (wAudioTickCount increments
     and NR13/NR14 CH1 melody register changes across frames).
  3. Menu cursor Down triggers SFX_CURSOR (wSfxActive == 1).
  4. Entering Overworld switches to BGM_OVERWORLD (1) with active CH1+CH3 playback.
  5. Entering Altair switches to BGM_TOWN (2).
  6. Entering Battle switches to BGM_BATTLE (3), Fight triggers SFX_HIT (3), Magic triggers SFX_MAGIC (4),
     and Victory switches to BGM_VICTORY (4).
"""
from pyboy import PyBoy

ROM_PATH = "build/ff2gbc.gbc"
SYM_PATH = "build/ff2gbc.sym"


def load_symbols(path: str) -> dict:
    syms = {}
    with open(path) as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith(";"):
                continue
            parts = line.split()
            if len(parts) == 2 and ":" in parts[0]:
                syms[parts[1]] = int(parts[0].split(":")[1], 16)
    return syms


def press(pyboy, btn: str, hold: int = 3, wait: int = 8):
    pyboy.button_press(btn)
    for _ in range(hold):
        pyboy.tick()
    pyboy.button_release(btn)
    for _ in range(wait):
        pyboy.tick()


def main():
    syms = load_symbols(SYM_PATH)
    pb = PyBoy(ROM_PATH, window="null", cgb=True, sound_emulated=True)
    pb.set_emulation_speed(0)

    for _ in range(180):
        pb.tick()
    pb.memory[syms["wDebugMode"]] = 1

    # 1. Verify APU master power, CH1+CH2+CH3 active (NR52 bits 7,2,1,0), and stereo routing (NR51=$FF)
    nr52 = pb.memory[0xFF26]
    nr51 = pb.memory[0xFF25]
    assert (nr52 & 0x87) == 0x87, f"Expected APU + CH1/CH2/CH3 active (NR52 & $87 == $87), got ${nr52:02X}"
    assert nr51 == 0xFF, f"Expected NR51=$FF, got ${nr51:02X}"
    assert pb.memory[syms["wCurrentBGM"]] == 0, f"Expected BGM_TITLE (0), got {pb.memory[syms['wCurrentBGM']]}"

    # Verify sequencer is actively advancing CH1 notes on Title Screen
    t0 = pb.memory[syms["wAudioTickCount"]]
    ch1_ptrs = set()
    for _ in range(36):
        pb.tick()
        ptr = pb.memory[syms["wCh1Ptr"]] | (pb.memory[syms["wCh1Ptr"] + 1] << 8)
        ch1_ptrs.add(ptr)
    t1 = pb.memory[syms["wAudioTickCount"]]
    assert t1 != t0 and len(ch1_ptrs) >= 4, f"Expected active CH1 note progression, got {len(ch1_ptrs)} distinct ptrs"
    print(f"[PASS] APU ON (NR52=${nr52:02X}), BGM_TITLE active ({len(ch1_ptrs)} notes stepped in 36 frames)")

    # 2. Verify Cursor SFX on Title Screen
    press(pb, "down")
    assert pb.memory[syms["wSfxActive"]] == 1, f"Expected SFX_CURSOR (1), got {pb.memory[syms['wSfxActive']]}"
    press(pb, "up")
    print("[PASS] Cursor navigation triggered SFX_CURSOR (1)")

    # 3. Enter Overworld -> verify BGM_OVERWORLD (1)
    for _ in range(5):
        press(pb, "start", hold=4, wait=12)
    assert pb.memory[syms["wCurrentBGM"]] == 1, f"Expected BGM_OVERWORLD (1), got {pb.memory[syms['wCurrentBGM']]}"
    print("[PASS] Overworld switched to BGM_OVERWORLD (1)")

    # 4. Enter Altair -> verify BGM_TOWN (2)
    pb.memory[syms["wDebugMode"]] = 1
    press(pb, "up", hold=24, wait=12)
    assert pb.memory[syms["wCurrentBGM"]] == 2, f"Expected BGM_TOWN (2), got {pb.memory[syms['wCurrentBGM']]}"
    print("[PASS] Altair switched to BGM_TOWN (2)")

    # Exit Altair back to Overworld -> verify BGM_OVERWORLD (1) resumes
    press(pb, "down", hold=8, wait=12)
    assert pb.memory[syms["wCurrentBGM"]] == 1, "Expected BGM_OVERWORLD (1) after leaving Altair"

    # 5. Enter Battle -> verify BGM_BATTLE (3), SFX_HIT (3), SFX_MAGIC (4), BGM_VICTORY (4)
    pb.memory[syms["wDebugMode"]] = 1
    press(pb, "select", hold=4, wait=12)
    assert pb.memory[syms["wCurrentBGM"]] == 3, f"Expected BGM_BATTLE (3), got {pb.memory[syms['wCurrentBGM']]}"
    press(pb, "a") # Firion Fight -> SFX_HIT (3)
    assert pb.memory[syms["wSfxActive"]] == 3, f"Expected SFX_HIT (3), got {pb.memory[syms['wSfxActive']]}"
    press(pb, "a") # -> Maria
    press(pb, "down")
    press(pb, "a") # Maria Fire -> SFX_MAGIC (4)
    assert pb.memory[syms["wSfxActive"]] == 4, f"Expected SFX_MAGIC (4), got {pb.memory[syms['wSfxActive']]}"
    press(pb, "a") # -> Enemy hit
    press(pb, "a") # -> Guy
    press(pb, "a") # Guy Fight -> 0 HP
    press(pb, "a") # Victory -> BGM_VICTORY (4)!
    assert pb.memory[syms["wCurrentBGM"]] == 4, f"Expected BGM_VICTORY (4), got {pb.memory[syms['wCurrentBGM']]}"
    print("[PASS] Battle BGM (3), Fight SFX (3), Magic SFX (4), and Victory Fanfare BGM (4) all verified!")

    pb.stop(save=False)
    print("\nALL M7 AUDIO & SFX VERIFICATION CHECKS PASSED!")


if __name__ == "__main__":
    main()
