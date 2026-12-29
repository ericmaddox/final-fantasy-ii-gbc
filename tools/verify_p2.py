#!/usr/bin/env python3
"""
Phase P2 Verification:
1. Runtime DTE expansion byte-exact in WRAM Bank 4 ($D000-$D3FF) against NES ROM
   across 3 different NES banks (Bank 6, Bank 10, Bank 13).
2. Full Altair opening flow walked in PyBoy:
   Altair -> Rebel HQ -> Hilda (learn Wild Rose) -> Guard (Ask Wild Rose -> Scott's Ring)
   -> Hilda (Item Scott's Ring -> Minwu joins party slot 3).
3. Refusal dialogue for unrelated keyword (Ask) and wrong key item (Item) — asserts exact
   refusal text in WRAM4, no crash, no blank box.
4. Multi-page pagination (Bank 10 Dreadnought speech > 1 page): advances cleanly page-by-page
   and closes back to player control on final page.
5. 4-character Naming Screen: names all 4 characters ("Ace", "Bia", "Cid", "Dan"), asserts
   stored names in wPartyNames AND verifies runtime $10 $02 substitution in WRAM4!
"""

from pyboy import PyBoy

NES_ROM = "Final Fantasy II (English v2.2b)[Restored v1.0d].nes"
GBC_ROM = "build/ff2gbc.gbc"
SYM_FILE = "build/ff2gbc.sym"

# Menu Font tile ID -> ASCII character
TILE_TO_CHAR = {0x01: " ", 0x4E: "'", 0x4F: ",", 0x50: ".", 0x51: ":", 0x52: "-", 0x53: "...", 0x54: "!", 0x55: "?", 0x56: "%"}
for i in range(10):
    TILE_TO_CHAR[0x10 + i] = chr(ord("0") + i)
for i in range(26):
    TILE_TO_CHAR[0x1A + i] = chr(ord("A") + i)
for i in range(26):
    TILE_TO_CHAR[0x34 + i] = chr(ord("a") + i)


def load_syms(path):
    syms = {}
    with open(path) as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith(";"):
                continue
            parts = line.split()
            if len(parts) >= 2 and ":" in parts[0]:
                syms[parts[1]] = int(parts[0].split(":")[1], 16)
    return syms


def read_wram4_str(pyboy):
    saved = pyboy.memory[0xFF70]
    pyboy.memory[0xFF70] = 4
    tiles = []
    for i in range(1024):
        b = pyboy.memory[0xD000 + i]
        if b == 0:
            break
        tiles.append(b)
    pyboy.memory[0xFF70] = saved
    return "".join(TILE_TO_CHAR.get(t, f"[{t:02X}]") for t in tiles)


def read_party_name(pyboy, syms, slot):
    base = syms["wPartyNames"] + slot * 8
    tiles = []
    for i in range(8):
        b = pyboy.memory[base + i]
        if b == 0:
            break
        tiles.append(b)
    return "".join(TILE_TO_CHAR.get(t, "?") for t in tiles)


def nes_reference_expand(prg, raw_bytes, party_names=("Firion", "Maria", "Guy", "Leon")):
    dte1 = prg[0x3EEE3 : 0x3EEE3 + 51]
    dte2 = prg[0x3EF16 : 0x3EF16 + 51]
    tok_off = 0x2ADAB
    tokens = {}
    for tid in range(0xEF, 0xFF):
        end = prg.find(b"\x00", tok_off)
        tokens[tid] = prg[tok_off:end]
        tok_off = end + 1

    def nes_byte(b):
        if b == 0xFF:
            return " "
        if 0x80 <= b <= 0xC6:
            return TILE_TO_CHAR.get(b - 0x70, "")
        return ""

    def exp_tok(bs):
        out = []
        for b in bs:
            if 0x3C <= b <= 0x6E:
                out.append(nes_byte(dte1[b - 0x3C]) + nes_byte(dte2[b - 0x3C]))
            elif b == 0xDE:
                out.append("'s")
            else:
                out.append(nes_byte(b))
        return "".join(out)

    out = []
    i = 0
    while i < len(raw_bytes):
        b = raw_bytes[i]
        i += 1
        if b == 0:
            break
        elif b == 0x01:
            out.append(" ")
        elif 0x10 <= b <= 0x13 and i < len(raw_bytes) and raw_bytes[i] == 0x02:
            i += 1
            out.append(party_names[b - 0x10])
        elif b in (0x16, 0x0E):
            continue
        elif b == 0x18 and i < len(raw_bytes):
            t = raw_bytes[i]
            i += 1
            if 0xEF <= t <= 0xFE:
                out.append(exp_tok(tokens[t]))
            elif t == 0x01:
                out.append("Ring")
            elif t == 0x2F:
                out.append("Fynn")
            elif t == 0xEB:
                out.append("Gordon")
        elif 0x3C <= b <= 0x6E:
            out.append(nes_byte(dte1[b - 0x3C]) + nes_byte(dte2[b - 0x3C]))
        elif b in (0x78, 0x79):
            out.append("'")
        elif b == 0xDE:
            out.append("'s")
        elif b == 0xDF:
            out.append("'l")
        elif b == 0xE0:
            out.append("'t")
        elif b == 0xE3:
            out.append("'r")
        elif b == 0xE4:
            out.append("'v")
        else:
            out.append(nes_byte(b))
    return "".join(out)


def tap(pyboy, btn, hold=3, wait=8):
    pyboy.button_press(btn)
    for _ in range(hold):
        pyboy.tick()
    pyboy.button_release(btn)
    for _ in range(wait):
        pyboy.tick()


def walk_steps(pyboy, direction, count):
    for _ in range(count):
        pyboy.button_press(direction)
        for _ in range(4):
            pyboy.tick()
        pyboy.button_release(direction)
        for _ in range(14):
            pyboy.tick()


def load_interior(pyboy, syms, map_id, x, y):
    pyboy.memory[syms["wIntMapId"]] = map_id
    pyboy.memory[syms["wIntX"]] = x
    pyboy.memory[syms["wIntY"]] = y
    pyboy.memory[syms["wIntNeedInit"]] = 1
    pyboy.memory[syms["wGameState"]] = 9
    for _ in range(15):
        pyboy.tick()


def main():
    prg = open(NES_ROM, "rb").read()[16:]
    syms = load_syms(SYM_FILE)

    pyboy = PyBoy(GBC_ROM, window="null", sound_emulated=False)
    pyboy.set_emulation_speed(0)
    for _ in range(180):
        pyboy.tick()
    assert pyboy.memory[syms["wIsCGB"]] == 1

    # ------------------------------------------------------------------
    # 1. Byte-exact Runtime DTE Expansion in WRAM4 across 3 NES Banks!
    # ------------------------------------------------------------------
    b6 = prg[6 * 0x4000 : 7 * 0x4000]
    b10 = prg[10 * 0x4000 : 11 * 0x4000]
    b13 = prg[13 * 0x4000 : 14 * 0x4000]

    def zslice(buf, off):
        return buf[off : buf.find(b"\x00", off) + 1]

    dte_tests = [
        (0, "Bank 6 #0 (Locked)",        zslice(b6, 0x0200)),
        (1, "Bank 6 #1 (Hilda WR)",      zslice(b6, 0x020F)),
        (3, "Bank 6 #5 (Minwu)",         zslice(b6, 0x044E)),
        (5, "Bank 10 +$0942 (Mythril)",  zslice(b10, 0x0942)),
        (6, "Bank 10 +$0B01 (Emperor)",  zslice(b10, 0x0B01)),
        (8, "Bank 13 +$14E3 (Emperor)",  zslice(b13, 0x14E3)),
    ]
    for tid, label, raw in dte_tests:
        pyboy.memory[syms["wP2DlgTestId"]] = tid
        pyboy.memory[syms["wP2DlgTestReq"]] = 1
        for _ in range(4):
            pyboy.tick()
        got = read_wram4_str(pyboy)
        exp = nes_reference_expand(prg, raw)
        assert got == exp, f"DTE mismatch on {label}:\n  got={repr(got)}\n  exp={repr(exp)}"
    print(f"  [PASS] Runtime DTE -> WRAM4: {len(dte_tests)}/{len(dte_tests)} byte-exact across NES Banks 6, 10, and 13!")

    # ------------------------------------------------------------------
    # 2. Full Altair Opening Flow Walked in PyBoy
    # ------------------------------------------------------------------
    # Start in Altair (Map $05) right outside Rebel HQ door (13, 13) -> walk UP into Rebel HQ ($5E)
    load_interior(pyboy, syms, 0x05, 13, 14)
    walk_steps(pyboy, "up", 1)
    for _ in range(15):
        pyboy.tick()
    assert pyboy.memory[syms["wIntMapId"]] == 0x5E, f"Expected Rebel HQ ($5E), got ${pyboy.memory[syms['wIntMapId']]:02X}"
    assert (pyboy.memory[syms["wIntX"]], pyboy.memory[syms["wIntY"]]) == (13, 28)

    # Walk UP 1 step to (13, 27) facing Princess Hilda (13, 26), Talk -> Learn 'Wild Rose'
    walk_steps(pyboy, "up", 1)
    assert (pyboy.memory[syms["wIntX"]], pyboy.memory[syms["wIntY"]]) == (13, 27)
    tap(pyboy, "a")  # Open Talk/Ask/Item/Leave menu
    assert pyboy.memory[syms["wP2DlgMode"]] == 1
    tap(pyboy, "a")  # Select Talk -> Hilda teaches Wild Rose
    assert pyboy.memory[syms["wP2DlgMode"]] == 4
    assert (pyboy.memory[syms["wLearnedKeywords"]] & 0x01) == 0x01, "Wild Rose keyword not learned!"
    pyboy.screen.image.save("build/p2_hilda_wildrose.png")
    tap(pyboy, "a")  # Close Hilda dialogue
    assert pyboy.memory[syms["wP2DlgMode"]] == 0
    print("  [PASS] Altair -> Rebel HQ -> Hilda Talk: learned 'Wild Rose' (wLearnedKeywords=$01)")

    # Walk RIGHT 3 steps to (16, 27), face UP toward Rebel Guard (16, 26), Ask 'Wild Rose' -> Scott's Ring!
    walk_steps(pyboy, "right", 3)
    walk_steps(pyboy, "up", 1)  # Blocked by Guard (16,26), leaves Firion facing UP at (16,27)!
    assert (pyboy.memory[syms["wIntX"]], pyboy.memory[syms["wIntY"]]) == (16, 27), f"got=({pyboy.memory[syms['wIntX']]}, {pyboy.memory[syms['wIntY']]}) mode={pyboy.memory[syms['wP2DlgMode']]}"
    tap(pyboy, "a")     # Open menu
    tap(pyboy, "down")  # Cursor -> Ask (1)
    tap(pyboy, "a")     # Open Ask keyword list
    assert pyboy.memory[syms["wP2DlgMode"]] == 2
    tap(pyboy, "a")     # Select Wild Rose
    assert (pyboy.memory[syms["wStoryFlags"]] & 0x01) == 0x01, "Altair password story flag not set!"
    assert (pyboy.memory[syms["wKeyItemsLo"]] & 0x01) == 0x01, "Scott's Ring key item not received!"
    pyboy.screen.image.save("build/p2_guard_ring.png")
    # Advance/close dialogue
    for _ in range(4):
        if pyboy.memory[syms["wP2DlgMode"]] == 0:
            break
        tap(pyboy, "a")
    assert pyboy.memory[syms["wP2DlgMode"]] == 0
    print("  [PASS] Rebel HQ Guard Ask 'Wild Rose': received Scott's Ring (wKeyItemsLo=$01)")

    # ------------------------------------------------------------------
    # 3. Refusal Dialogue Tests (Wrong Keyword + Wrong Key Item)
    # ------------------------------------------------------------------
    # Grant Mythril keyword (bit 1) & Mythril key item (bit 1) to test wrong Ask & wrong Item at Guard
    pyboy.memory[syms["wLearnedKeywords"]] |= 0x02
    pyboy.memory[syms["wKeyItemsLo"]] |= 0x02

    # Ask 'Mythril' at Guard -> now returns verbatim NES Bank 6 #4!
    tap(pyboy, "a")     # Open menu
    tap(pyboy, "down")  # Ask
    tap(pyboy, "a")     # Keyword list (0=Wild Rose, 1=Mythril)
    tap(pyboy, "down")  # Select Mythril
    tap(pyboy, "a")
    mythril_ask = read_wram4_str(pyboy)
    assert mythril_ask.startswith("We lost Fynn because the Empire had weapons made of Mythril."), f"Guard Ask Mythril mismatch: {repr(mythril_ask)}"
    # Close multi-page dialogue cleanly
    for _ in range(12):
        if pyboy.memory[syms["wP2DlgMode"]] == 0:
            break
        tap(pyboy, "a")
    assert pyboy.memory[syms["wP2DlgMode"]] == 0

    # Ask truly unhandled keyword ('Dreadnought', bit 2) at Guard -> refusal
    pyboy.memory[syms["wLearnedKeywords"]] |= 0x04
    tap(pyboy, "a")     # Open menu
    tap(pyboy, "down")  # Ask
    tap(pyboy, "a")     # Keyword list (0=Wild Rose, 1=Mythril, 2=Dreadnought)
    tap(pyboy, "down")  # Mythril
    tap(pyboy, "down")  # Dreadnought
    tap(pyboy, "a")
    refuse_ask = read_wram4_str(pyboy)
    assert refuse_ask == "I don't know anything about that.", f"Wrong Ask refusal mismatch: {repr(refuse_ask)}"
    tap(pyboy, "a")
    assert pyboy.memory[syms["wP2DlgMode"]] == 0

    # Show wrong key item ('Mythril') at Guard
    tap(pyboy, "a")     # Open menu
    tap(pyboy, "down")  # Ask
    tap(pyboy, "down")  # Item
    tap(pyboy, "a")     # Key item list (0=Scott's Ring, 1=Mythril)
    tap(pyboy, "down")  # Select Mythril
    tap(pyboy, "a")
    refuse_item = read_wram4_str(pyboy)
    assert refuse_item == "I have no use for that.", f"Wrong Item refusal mismatch: {repr(refuse_item)}"
    tap(pyboy, "a")
    assert pyboy.memory[syms["wP2DlgMode"]] == 0
    print("  [PASS] Refusal dialogues verified: wrong Ask & wrong Item show exact refusals and close cleanly")

    # Walk LEFT 3 steps back to (13, 27), face UP toward Hilda (13, 26), Item -> Scott's Ring -> Minwu joins!
    walk_steps(pyboy, "left", 3)
    walk_steps(pyboy, "up", 1)  # Blocked by Hilda, faces UP at (13,27)
    tap(pyboy, "a")     # Open menu
    tap(pyboy, "down")  # Ask
    tap(pyboy, "down")  # Item
    tap(pyboy, "a")     # Key item list (0=Scott's Ring)
    tap(pyboy, "a")     # Show Scott's Ring to Hilda!
    assert pyboy.memory[syms["wPartySlotIds"] + 3] == 4, "Minwu did not join Party Slot 3!"
    assert read_party_name(pyboy, syms, 3) == "Minwu", f"Slot 3 name mismatch: {read_party_name(pyboy, syms, 3)}"
    pyboy.screen.image.save("build/p2_minwu_joins.png")
    # Advance through all pages of Hilda's Scott's Ring dialogue
    pages = 1
    while pyboy.memory[syms["wP2DlgMode"]] != 0 and pages < 12:
        tap(pyboy, "a")
        pages += 1
    assert pyboy.memory[syms["wP2DlgMode"]] == 0
    print(f"  [PASS] Hilda Item 'Scott's Ring': Minwu joined party slot 3 (id=4, name='Minwu', {pages-1} pages advanced cleanly)")

    # ------------------------------------------------------------------
    # 4. Multi-Page Pagination Verification (Bank 10 Dreadnought Speech)
    # ------------------------------------------------------------------
    load_interior(pyboy, syms, 0x05, 11, 17)
    walk_steps(pyboy, "up", 1)  # Blocked by Townsperson (11,16), facing UP
    tap(pyboy, "a")  # Menu
    tap(pyboy, "a")  # Talk -> Bank 10 +$116C multi-page Dreadnought speech
    assert pyboy.memory[syms["wP2DlgMode"]] == 4
    assert pyboy.memory[syms["wP2DlgHasMore"]] == 1, "Expected multi-page dialogue (wP2DlgHasMore=1)!"
    pyboy.screen.image.save("build/p2_pagination.png")
    prev_off = pyboy.memory[syms["wP2DlgPageOff"]] | (pyboy.memory[syms["wP2DlgPageOff"] + 1] << 8)
    page_count = 1
    while pyboy.memory[syms["wP2DlgHasMore"]] == 1 and page_count < 10:
        tap(pyboy, "a")
        cur_off = pyboy.memory[syms["wP2DlgPageOff"]] | (pyboy.memory[syms["wP2DlgPageOff"] + 1] << 8)
        assert cur_off > prev_off, f"Page offset did not advance: {prev_off} -> {cur_off}"
        prev_off = cur_off
        page_count += 1
    assert page_count >= 2, f"Expected >=2 pages, got {page_count}"
    tap(pyboy, "a")  # Final page closes back to player control!
    assert pyboy.memory[syms["wP2DlgMode"]] == 0, "Final page did not close dialogue!"
    assert pyboy.memory[syms["wWinY"]] == 144, "Window not hidden after final page!"
    print(f"  [PASS] Pagination: {page_count} pages at 18 chars/line advanced cleanly and returned to player control")

    # ------------------------------------------------------------------
    # 5. 4-Character Naming Screen Verification
    # ------------------------------------------------------------------
    pyboy.memory[syms["wNamingNeedInit"]] = 1
    pyboy.memory[syms["wGameState"]] = 10  # STATE_NAMING
    for _ in range(15):
        pyboy.tick()
    assert pyboy.memory[syms["wNmCharIdx"]] == 0

    # Grid is 9 cols x 6 rows: row0=ABCDEFGHI, row1=JKLMNOPQR, row2=STUVWXYZ , row3=abcdefghi, row4=jklmnopqr, row5=stuvwxyzE
    GRID = "ABCDEFGHIJKLMNOPQRSTUVWXYZ abcdefghijklmnopqrstuvwxyz"

    def type_name(target):
        # Clear existing default name with B x6
        for _ in range(6):
            tap(pyboy, "b", hold=2, wait=5)
        for ch in target:
            idx = GRID.index(ch)
            tx, ty = idx % 9, idx // 9
            for _ in range(12):
                if pyboy.memory[syms["wNmCurX"]] == tx:
                    break
                tap(pyboy, "right", hold=2, wait=4)
            assert pyboy.memory[syms["wNmCurX"]] == tx, f"Cursor X failed to reach {tx}"
            for _ in range(12):
                if pyboy.memory[syms["wNmCurY"]] == ty:
                    break
                tap(pyboy, "down", hold=2, wait=4)
            assert pyboy.memory[syms["wNmCurY"]] == ty, f"Cursor Y failed to reach {ty}"
            tap(pyboy, "a", hold=2, wait=5)

    custom_names = ["Ace", "Bia", "Cid", "Dan"]
    for slot, name in enumerate(custom_names):
        assert pyboy.memory[syms["wNmCharIdx"]] == slot
        type_name(name)
        if slot == 0:
            pyboy.screen.image.save("build/p2_naming.png")
        tap(pyboy, "start", hold=3, wait=12)

    assert pyboy.memory[syms["wGameState"]] == 14, "Naming screen did not enter 4 Black Knights intro (14) after 4th char!"
    got_names = [read_party_name(pyboy, syms, i) for i in range(4)]
    assert got_names == custom_names, f"Stored party names mismatch: got {got_names}, expected {custom_names}"

    # Verify custom name 'Ace' is substituted dynamically into NES Bank 6 #3 ($10 $02)!
    pyboy.memory[syms["wP2DlgTestId"]] = 2  # NesDlg_B6_HildaRing (uses $10 $02!)
    pyboy.memory[syms["wP2DlgTestReq"]] = 1
    for _ in range(4):
        pyboy.tick()
    expanded_with_custom = read_wram4_str(pyboy)
    assert "Ace:He gave us this Ring" in expanded_with_custom, f"Custom name not substituted: {repr(expanded_with_custom[:100])}"
    print(f"  [PASS] 4-Character Naming Screen: stored {got_names} & verified dynamic $10 $02 substitution ('Ace')")

    # ------------------------------------------------------------------
    # 6. 16-bit Ask/Item List Scrolling (>4 visible rows) Verification
    # ------------------------------------------------------------------
    def read_scrn1_row(row):
        base = 0x9C00 + (row + 1) * 32
        cursor = pyboy.memory[base + 1]
        text = "".join(TILE_TO_CHAR.get(pyboy.memory[base + 3 + i], "") for i in range(16)).strip()
        return cursor, text

    load_interior(pyboy, syms, 0x05, 11, 17)
    walk_steps(pyboy, "up", 1)  # Facing Townsperson (11,16)
    pyboy.memory[syms["wLearnedKeywords"]] = 0xFF
    pyboy.memory[syms["wLearnedKeywordsHi"]] = 0x03  # 10 keywords (0..9, bit 9 = Wyvern)
    pyboy.memory[syms["wKeyItemsLo"]] = 0x3F         # 6 key items (0..5, bit 5 = Sunfire)
    pyboy.memory[syms["wKeyItemsHi"]] = 0x00

    # Open Ask list and scroll down to index 9 ('Wyvern')
    tap(pyboy, "a")     # Menu
    tap(pyboy, "down")  # Ask
    tap(pyboy, "a")     # Open Ask list
    assert pyboy.memory[syms["wP2DlgMode"]] == 2
    assert pyboy.memory[syms["wP2ListCount"]] == 10
    for _ in range(9):
        tap(pyboy, "down")
    assert pyboy.memory[syms["wP2DlgCursor"]] == 9
    cur3, row3 = read_scrn1_row(3)
    assert cur3 == 0x52, f"Expected cursor on visible row 3, got ${cur3:02X}"
    assert row3.startswith("Wyvern"), f"Expected scrolled row 3 'Wyvern', got {repr(row3)}"
    tap(pyboy, "b")  # Back to Talk/Ask/Item/Leave menu (cursor resets to 0 = Talk)

    # Open Item list and scroll down to index 5 ('Sunfire')
    tap(pyboy, "down")  # Ask
    tap(pyboy, "down")  # Item
    tap(pyboy, "a")     # Open Item list
    assert pyboy.memory[syms["wP2DlgMode"]] == 3
    assert pyboy.memory[syms["wP2ListCount"]] == 6
    for _ in range(5):
        tap(pyboy, "down")
    assert pyboy.memory[syms["wP2DlgCursor"]] == 5
    cur3, row3 = read_scrn1_row(3)
    assert cur3 == 0x52, f"Expected cursor on visible row 3, got ${cur3:02X}"
    assert row3.startswith("Sunfire"), f"Expected scrolled row 3 'Sunfire', got {repr(row3)}"
    tap(pyboy, "b")  # Close Item list
    print("  [PASS] 16-bit Ask/Item scrolling: >4 entries scroll cleanly (Wyvern #9 & Sunfire #5 visible)")

    pyboy.stop()
    print("P2 VERIFICATION PASS: Runtime DTE (3 NES banks), Altair opening flow, refusals, pagination, 4-char naming & list scrolling verified!")


if __name__ == "__main__":
    main()
