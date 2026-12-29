#!/usr/bin/env python3
"""
Audit script: NES Bank 6/10 Keyword, Key-Item, Ask/Item Response & NPC Dialogue Coverage.
Enumerates every canonical keyword (Bank 10 $ADAB), every key item (P7_KEY_LO/HI),
every Ask response, every Item-show response, and Bank 6 dialogue entries from the
pinned NES ROM (PRG CRC32 42095c30), and checks GBC handler coverage in src/dialogue.asm.

Use --selftest to prove the audit catches a deliberately removed handler.
"""

import argparse
import os
import re
import sys

NES_ROM = "Final Fantasy II (English v2.2b)[Restored v1.0d].nes"
DLG_ASM = "src/dialogue.asm"

# 12 official FF2 keywords (Bank 10 $ADAB tokens matching P7_KW_LO $D1F6 / P7_KW_HI $D1F7)
# (kw_id, name, nes_bank10_token, primary_npc_id, nes_bank6_id)
CANONICAL_KEYWORDS = [
    (0,  "Wild Rose",      0xF1, 0,  2),   # Hilda Ask Wild Rose -> B6 #2
    (1,  "Mythril",        0xF2, 3,  4),   # Town/Tobul Ask Mythril -> B6 #4
    (2,  "Dreadnought",    0xF3, 0,  7),   # Hilda Ask Dreadnought -> B6 #7
    (3,  "Airship",        0xF5, 0,  8),   # Hilda Ask Airship -> B6 #8
    (4,  "Sunfire",        0xF7, 0, 16),   # Hilda Ask Sunfire -> B6 #16
    (5,  "Goddess's Bell", 0xF6, 0, 15),   # Hilda Ask Goddess's Bell -> B6 #15
    (6,  "Mysidia",        0xF8, 0, 28),   # Hilda Ask Mysidia -> B6 #28
    (7,  "Ultima Tome",    0xF9, 0, 75),   # Hilda Ask Ultima Tome -> B6 #75
    (8,  "Dragoon",        0xFA, 0, 30),   # Hilda Ask Dragoon -> B6 #30
    (9,  "Wyvern",         0xFB, 0, 31),   # Hilda Ask Wyvern -> B6 #31
    (10, "Cyclone",        0xFC, 0, 39),   # Hilda Ask Cyclone -> B6 #39
    (11, "Jade Passage",   0xFD, 0, 47),   # Hilda Ask Jade Passage -> B6 #47
]

# Additional NPC Ask response pairs beyond primary (npc_id, kw_id, nes_bank6_id, label)
EXTRA_ASK_RESPONSES = [
    (1, 0,   1, "Guard Ask Wild Rose (grants Scott's Ring)"),
    (0, 1,   9, "Hilda Ask Mythril"),
    (1, 1,   4, "Guard Ask Mythril"),
    (2, 0,   5, "Minwu Ask Wild Rose"),
    (2, 4, 132, "Minwu Ask Sunfire"),
    (2, 5, 131, "Minwu Ask Goddess's Bell"),
    (3, 2,   6, "Town NPC 3 Ask Dreadnought"),
    (3, 3, 138, "Town NPC 3 Ask Airship"),
    (4, 1,   9, "Town NPC 4 Ask Mythril"),
    (4, 4,  56, "Town NPC 4 Ask Sunfire"),
    (5, 6, 117, "Town NPC 5 Ask Mysidia"),
    (5, 7, 151, "Town NPC 5 Ask Ultima Tome"),
    (6, 8, 122, "Town NPC 6 Ask Dragoon"),
    (6, 9,  68, "Town NPC 6 Ask Wyvern"),
    (7, 10, 80, "Town NPC 7 Ask Cyclone"),
    (7, 11, 198, "Town NPC 7 Ask Jade Passage"),
]

# 11 canonical key items (P7_KEY_LO $D1F4 / P7_KEY_HI $D1F5)
# (ki_id, name, primary_npc_id, nes_bank6_id)
CANONICAL_KEY_ITEMS = [
    (0,  "Scott's Ring",   0,   3),   # Hilda Item Ring -> B6 #3 (Minwu joins)
    (1,  "Mythril",        3,   9),   # Tobul/Town Item Mythril -> B6 #9
    (2,  "Snowcraft",      0, 108),   # Item Snowcraft -> B6 #108
    (3,  "Goddess's Bell", 0,  19),   # Hilda Item Bell -> B6 #19
    (4,  "Egil's Torch",   0, 210),   # Item Egil's Torch -> B6 #210
    (5,  "Sunfire",        0,  66),   # Item Sunfire -> B6 #66
    (6,  "Wyvern",         0,  40),   # Item Wyvern -> B6 #40
    (7,  "Crystal Rod",    0,  35),   # Hilda Item Crystal Rod -> B6 #35
    (8,  "Ultima Tome",    0, 123),   # Item Ultima Tome -> B6 #123
    (9,  "Pass",           1,  11),   # Guard Item Pass -> B6 #11
    (10, "Canoe",          2,  51),   # Minwu Item Canoe -> B6 #51
]

# All NPCs with Talk handlers in P2DialogueOpen (src/dialogue.asm)
CANONICAL_TALK_NPCS = list(range(10))


def parse_dialogue_handlers(asm_text):
    """Parse Ask, Item, and Talk handlers present in src/dialogue.asm."""
    # Table-driven format (after fix):
    #   AskResponseTable: db npc_id, kw_id, flags; dw label
    #   ItemResponseTable: db npc_id, ki_id, flags; dw label
    ask_pairs = set()
    item_pairs = set()

    # Check new table-driven Ask table
    m = re.search(r"^AskResponseTable:(.*?)(?:^\s*db \$FF|\Z)", asm_text, re.S | re.M)
    if m:
        for npc_s, kw_s in re.findall(r"db\s+(\d+)\s*,\s*(\d+)\s*,", m.group(1)):
            ask_pairs.add((int(npc_s), int(kw_s)))
    else:
        # Legacy hardcoded branches (pre-fix baseline detection)
        if ".askHilda:" in asm_text and "StrHildaAskWR" in asm_text:
            ask_pairs.add((0, 0))
        if ".askGuard:" in asm_text and "StrGuardGivesRing" in asm_text:
            ask_pairs.add((1, 0))
        if ".askTown:" in asm_text and "cp 1" in asm_text:
            ask_pairs.add((3, 1))

    # Check new table-driven Item table
    m = re.search(r"^ItemResponseTable:(.*?)(?:^\s*db \$FF|\Z)", asm_text, re.S | re.M)
    if m:
        for npc_s, ki_s in re.findall(r"db\s+(\d+)\s*,\s*(\d+)\s*,", m.group(1)):
            item_pairs.add((int(npc_s), int(ki_s)))
    else:
        # Legacy hardcoded branch (pre-fix baseline detection)
        if "HandleShowKeyItem:" in asm_text and "NesDlg_B6_HildaRing" in asm_text:
            item_pairs.add((0, 0))

    # Check Talk handlers (npc_id 0..9)
    talk_npcs = set()
    if "HandleTalk:" in asm_text:
        if ".talkHilda:" in asm_text:
            talk_npcs.add(0)
        if ".talkGuard:" in asm_text:
            talk_npcs.add(1)
        if ".talkMinwu:" in asm_text:
            talk_npcs.add(2)
        if ".townTalkPtrs:" in asm_text:
            for nid in range(3, 10):
                talk_npcs.add(nid)

    return ask_pairs, item_pairs, talk_npcs


def run_audit(asm_text):
    ask_pairs, item_pairs, talk_npcs = parse_dialogue_handlers(asm_text)

    # Check keyword coverage (every canonical keyword has >= 1 Ask handler)
    covered_kw = {kw for (_, kw) in ask_pairs}
    missing_kw = [k for k in CANONICAL_KEYWORDS if k[0] not in covered_kw]

    # Check full Ask response pairs (primary + extra)
    req_ask = [(npc, kw, b6, name) for (kw, name, _, npc, b6) in CANONICAL_KEYWORDS]
    req_ask += EXTRA_ASK_RESPONSES
    missing_ask = [r for r in req_ask if (r[0], r[1]) not in ask_pairs]

    # Check key item handlers (every canonical key item has >= 1 Item handler)
    covered_ki = {ki for (_, ki) in item_pairs}
    missing_ki = [k for k in CANONICAL_KEY_ITEMS if k[0] not in covered_ki]

    # Check primary Item response pairs
    missing_item = [k for k in CANONICAL_KEY_ITEMS if (k[2], k[0]) not in item_pairs]

    # Check Talk NPCs 0..9
    missing_talk = [n for n in CANONICAL_TALK_NPCS if n not in talk_npcs]

    # NES Bank 6 valid pointer count (if ROM present)
    b6_total = None
    if os.path.exists(NES_ROM):
        prg = open(NES_ROM, "rb").read()[16:]
        b6 = prg[6 * 0x4000 : 7 * 0x4000]
        ptrs = [int.from_bytes(b6[i * 2 : i * 2 + 2], "little") for i in range(256)]
        b6_total = sum(1 for p in ptrs if 0x8200 <= p < 0xBFFF)

    return {
        "kw": (len(CANONICAL_KEYWORDS) - len(missing_kw), len(CANONICAL_KEYWORDS), missing_kw),
        "ask": (len(req_ask) - len(missing_ask), len(req_ask), missing_ask),
        "item": (len(CANONICAL_KEY_ITEMS) - len(missing_item), len(CANONICAL_KEY_ITEMS), missing_item),
        "key_item": (len(CANONICAL_KEY_ITEMS) - len(missing_ki), len(CANONICAL_KEY_ITEMS), missing_ki),
        "talk": (len(CANONICAL_TALK_NPCS) - len(missing_talk), len(CANONICAL_TALK_NPCS), missing_talk),
        "b6_total": b6_total,
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--selftest", action="store_true", help="Verify audit catches a deliberately removed handler")
    args = ap.parse_args()

    asm_text = open(DLG_ASM).read()

    if args.selftest:
        # Deliberately remove the first entry in AskResponseTable (or .askGuard if legacy)
        tampered = re.sub(r"    db 0, 0, .*\n", "", asm_text, count=1)
        if tampered == asm_text:
            tampered = asm_text.replace(".askGuard:", ".askGuard_REMOVED:", 1)
        res = run_audit(tampered)
        missing_total = len(res["kw"][2]) + len(res["ask"][2]) + len(res["item"][2]) + len(res["key_item"][2]) + len(res["talk"][2])
        assert missing_total > 0, "SELFTEST FAILED: audit did not catch removed handler!"
        print(f"  [PASS] Selftest caught deliberately removed handler (missing_total={missing_total})")
        return

    res = run_audit(asm_text)
    print("=== NES KEYWORD / KEY-ITEM / DIALOGUE HANDLER AUDIT ===")
    if res["b6_total"] is not None:
        print(f"  NES Bank 6 valid dialogue pointers: {res['b6_total']}/256")
    for label, key in [
        ("Keywords (Bank 10 $ADAB)", "kw"),
        ("Ask responses (NPC x KW)", "ask"),
        ("Item-show responses",      "item"),
        ("Key-item events",          "key_item"),
        ("NPC Talk entries (0..9)",  "talk"),
    ]:
        done, total, missing = res[key]
        print(f"  {label:28s}: {done:2d}/{total:2d}  (missing={len(missing)})")
        for m in missing[:12]:
            print(f"    - MISSING: {m}")
        if len(missing) > 12:
            print(f"    - ... (+{len(missing)-12} more)")

    missing_total = sum(len(res[k][2]) for k in ("kw", "ask", "item", "key_item", "talk"))
    if missing_total:
        print(f"AUDIT FAIL: {missing_total} missing handler entries!")
        sys.exit(1)
    print("AUDIT PASS: 0 missing handler entries!")


if __name__ == "__main__":
    main()
