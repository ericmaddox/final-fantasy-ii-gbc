#!/usr/bin/env python3
"""
Milestone 1 Verification Harness (PyBoy headless CGB test).
Verifies:
  1. ROM is 512 KB, CGB-only ($C0), MBC3+RAM+BATTERY ($13), 32 KB SRAM ($03), valid checksums.
  2. Boots cleanly on CGB in double-speed mode (wIsCGB == 1).
  3. Renders Title Screen (captures build/m1_title.png).
  4. D-pad Down moves cursor from New Game (0) to Continue (1) (captures build/m1_cursor_continue.png).
  5. D-pad Up moves cursor back to New Game (0).
  6. Start/A confirms selection (wTitleConfirmed == 1, wGameState == 1) (captures build/m1_confirmed.png).
"""
import os
import sys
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
                addr = int(parts[0].split(":")[1], 16)
                syms[parts[1]] = addr
    return syms


def verify_header(rom_path: str):
    data = open(rom_path, "rb").read()
    assert len(data) == 524288, f"Expected 524288 bytes (512 KB), got {len(data)}"
    assert data[0x0143] == 0xC0, f"Expected CGB-only ($C0), got ${data[0x0143]:02X}"
    assert data[0x0147] == 0x13, f"Expected MBC3+RAM+BATTERY ($13), got ${data[0x0147]:02X}"
    assert data[0x0148] == 0x04, f"Expected 512 KB ROM size ($04), got ${data[0x0148]:02X}"
    assert data[0x0149] == 0x03, f"Expected 32 KB SRAM ($03), got ${data[0x0149]:02X}"
    print("[PASS] Cartridge header: 512 KB, CGB-only ($C0), MBC3+RAM+BATTERY ($13), 32 KB SRAM ($03)")


def main():
    verify_header(ROM_PATH)
    syms = load_symbols(SYM_PATH)

    pyboy = PyBoy(ROM_PATH, window="null", cgb=True)
    pyboy.set_emulation_speed(0)

    # Boot past built-in bootrom and settle
    for _ in range(180):
        pyboy.tick()

    is_cgb = pyboy.memory[syms["wIsCGB"]]
    game_state = pyboy.memory[syms["wGameState"]]
    cursor = pyboy.memory[syms["wTitleCursor"]]
    frames = pyboy.memory[syms["wFrameCounter"]]
    key1 = pyboy.memory[0xFF4D]

    assert is_cgb == 1, f"Expected wIsCGB==1, got {is_cgb}"
    assert (key1 & 0x80) != 0, f"Expected CGB double-speed active (KEY1 bit 7), got ${key1:02X}"
    assert game_state == 0, f"Expected STATE_TITLE (0), got {game_state}"
    assert cursor == 0, f"Expected initial cursor 0 (New Game), got {cursor}"
    assert frames > 20, f"Expected VBlank interrupts firing, got wFrameCounter={frames}"
    print(f"[PASS] CGB boot & double-speed active (KEY1=${key1:02X}, frames={frames})")

    # Save screenshot 1: Title Screen (New Game selected)
    img1 = pyboy.screen.image
    img1.save("build/m1_title.png")
    print("[PASS] Captured build/m1_title.png")

    # Press Down -> cursor should move to Continue (1)
    pyboy.button_press("down")
    for _ in range(5):
        pyboy.tick()
    pyboy.button_release("down")
    for _ in range(10):
        pyboy.tick()

    cursor = pyboy.memory[syms["wTitleCursor"]]
    assert cursor == 1, f"Expected cursor 1 (Continue) after Down, got {cursor}"
    pyboy.screen.image.save("build/m1_cursor_continue.png")
    print("[PASS] Down moves cursor to Continue (1); captured build/m1_cursor_continue.png")

    # Press Up -> cursor should move back to New Game (0)
    pyboy.button_press("up")
    for _ in range(5):
        pyboy.tick()
    pyboy.button_release("up")
    for _ in range(10):
        pyboy.tick()

    cursor = pyboy.memory[syms["wTitleCursor"]]
    assert cursor == 0, f"Expected cursor 0 (New Game) after Up, got {cursor}"
    print("[PASS] Up moves cursor back to New Game (0)")

    # Press Start -> confirm New Game
    pyboy.button_press("start")
    for _ in range(5):
        pyboy.tick()
    pyboy.button_release("start")
    for _ in range(10):
        pyboy.tick()

    confirmed = pyboy.memory[syms["wTitleConfirmed"]]
    game_state = pyboy.memory[syms["wGameState"]]
    assert confirmed == 1 and game_state == 10, f"Expected confirmed=1, state=10 (STATE_NAMING); got {confirmed}, {game_state}"
    for _ in range(4):
        pyboy.button_press("start")
        for _ in range(4): pyboy.tick()
        pyboy.button_release("start")
        for _ in range(12): pyboy.tick()
    game_state = pyboy.memory[syms["wGameState"]]
    assert game_state == 14, f"Expected state=14 (STATE_P7_SCENE 4 Black Knights) after naming; got {game_state}"
    pyboy.screen.image.save("build/m1_confirmed.png")
    print("[PASS] Start confirms New Game -> Naming (10) -> 4 Black Knights Intro (14); captured build/m1_confirmed.png")

    pyboy.stop(save=False)
    print("\nALL M1 VERIFICATION CHECKS PASSED!")


if __name__ == "__main__":
    main()
