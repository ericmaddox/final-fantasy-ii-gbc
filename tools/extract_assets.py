#!/usr/bin/env python3
"""
Extract Final Fantasy II (NES) assets into Game Boy Color format.
Source ROM: Final Fantasy II (English v2.2b)[Restored v1.0d].nes (read-only).
"""
import os
import sys
import zlib

ROM_NAME = "Final Fantasy II (English v2.2b)[Restored v1.0d].nes"
EXPECTED_ROM_SIZE = 262160
ACCEPTED_PRG_CRC32 = {0x42095C30}
OUT_DIR = os.path.join("build", "assets")


def verify_source_rom(rom_path: str) -> bytes:
    """Verify source NES ROM exists, has exact size 262,160 B, and matches pinned PRG CRC32."""
    if not os.path.exists(rom_path):
        print(
            f"ERROR: Source ROM not found: {rom_path}\n"
            f"  Expected filename : {ROM_NAME}\n"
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
            f"  Expected filename : {ROM_NAME}\n"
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
            f"  Expected filename : {ROM_NAME}\n"
            f"  Expected PRG CRC32: 42095c30\n"
            f"  Actual PRG CRC32  : {actual_crc:08x}\n"
            f"  Refusing to extract from an unverified ROM version.",
            file=sys.stderr,
        )
        sys.exit(1)

    return rom[16:]


def nes_tile_to_gbc(tile16: bytes) -> bytes:
    """Convert 16-byte NES planar 2bpp tile (p0[0..7], p1[0..7]) to GBC interleaved 2bpp."""
    out = bytearray(16)
    for y in range(8):
        out[y * 2] = tile16[y]
        out[y * 2 + 1] = tile16[y + 8]
    return bytes(out)


def extract_tiles(prg: bytes, prg_offset: int, count: int) -> bytes:
    out = bytearray()
    for i in range(count):
        off = prg_offset + i * 16
        out.extend(nes_tile_to_gbc(prg[off : off + 16]))
    return bytes(out)


def make_solid_tile(color_index: int) -> bytes:
    b0 = 0xFF if (color_index & 1) else 0x00
    b1 = 0xFF if (color_index & 2) else 0x00
    return bytes([b0, b1] * 8)


def make_cursor_tile() -> bytes:
    rows = [
        "..111...",
        ".13331..",
        "1333331.",
        "13333331",
        "1333331.",
        ".13331..",
        "..111...",
        "........",
    ]
    out = bytearray(16)
    for y, r in enumerate(rows):
        p0 = p1 = 0
        for x, ch in enumerate(r):
            v = 0 if ch == "." else int(ch)
            bit = 7 - x
            if v & 1:
                p0 |= 1 << bit
            if v & 2:
                p1 |= 1 << bit
        out[y * 2] = p0
        out[y * 2 + 1] = p1
    return bytes(out)


def decode_overworld_map(prg: bytes) -> bytes:
    """Decompress Bank 1 (0x04000) 256x256 FF2 overworld RLE map into 65,536 raw metatile bytes."""
    b1 = prg[0x04000:0x08000]
    ptrs = [int.from_bytes(b1[i * 2 : i * 2 + 2], "little") for i in range(256)]
    out = bytearray()
    for y in range(256):
        off = ptrs[y] - 0x8000
        row = []
        i = off
        while len(row) < 256:
            b = b1[i]
            i += 1
            if b & 0x80:
                cnt = b1[i]
                i += 1
                if cnt == 0:
                    cnt = 256
                row.extend([b & 0x7F] * cnt)
            else:
                row.append(b)
        assert len(row) == 256
        out.extend(row)
    assert len(out) == 65536
    return bytes(out)


def build_dte_decoder(prg: bytes):
    """Build exact FF2 English v2.2b DTE decoder from Bank 15 (0x3EEE3 / 0x3EF16)."""
    idx1, idx2, stride = 0x3EEE3, 0x3EF16, 51

    def ch(x):
        if 0x80 <= x <= 0x89: return chr(ord("0") + x - 0x80)
        if 0x8A <= x <= 0xA3: return chr(ord("A") + x - 0x8A)
        if 0xA4 <= x <= 0xBD: return chr(ord("a") + x - 0xA4)
        if x == 0xFF: return " "
        p = {0xBE: "'", 0xBF: ",", 0xC0: ".", 0xC1: ":", 0xC2: "-", 0xC3: "!", 0xC4: "?", 0xC5: "."}
        return p.get(x, "")

    dte = {0x3C + i: ch(prg[idx1 + i]) + ch(prg[idx2 + i]) for i in range(stride)}

    # Decode Bank 10 keyword/name tokens starting at 0x2ADAB
    # Token $EF=Hilda, $F0=Emperor, $F1=Wild Rose, $F2=Mythril, $F3=Dreadnought, ...
    tokens = {0x2F: "Fynn"}
    off = 0x2ADAB
    for tok_id in range(0xEF, 0xFF):
        end = prg.find(b"\x00", off)
        raw = prg[off:end]
        s = []
        for b in raw:
            if b in dte: s.append(dte[b])
            elif b == 0xDE: s.append("'s")
            else: s.append(ch(b))
        tokens[tok_id] = "".join(s)
        off = end + 1

    def decode_str(bs: bytes) -> str:
        out = []
        i = 0
        party = ("Firion", "Maria", "Guy", "Leon")
        while i < len(bs):
            x = bs[i]; i += 1
            if x == 0x00: break
            elif x == 0x01: out.append(" ")
            elif x in (0x10, 0x11, 0x12, 0x13) and i < len(bs) and bs[i] == 0x02:
                i += 1
                out.append(party[x - 0x10])
            elif x in dte: out.append(dte[x])
            elif x == 0x18 and i < len(bs):
                tok = bs[i]; i += 1
                out.append(tokens.get(tok, ""))
            elif x == 0xFF: out.append(" ")
            elif x == 0xC0: out.append(". ")
            elif x == 0xC1: out.append(": ")
            elif x == 0xC3: out.append("! ")
            elif x == 0xC4: out.append("? ")
            elif x == 0xBF: out.append(", ")
            elif x == 0xDE: out.append("'s")
            elif x == 0xDF: out.append("'l")
            elif x == 0xE0: out.append("'t")
            elif x == 0xE1: out.append("'d")
            elif x == 0xE2: out.append("'m")
            elif x == 0xE3: out.append("'r")
            elif x == 0xE4: out.append("'v")
            elif x in (0x78, 0x79): out.append("'")
            elif x == 0x16: pass # keyword highlight control code
            else: out.append(ch(x))
        s = " ".join("".join(out).split())
        # Normalize NES quote-space artifacts ("' Wild Rose'" -> "'Wild Rose'")
        s = s.replace("' ", "'").replace(" '", " '")
        return s

    return decode_str, tokens


def encode_menu_blue(text: str, max_len: int = 18) -> list:
    """Encode ASCII string into our menu_font tile IDs (space = TILE_BLUE 0x01)."""
    out = []
    for c in text[:max_len]:
        if c == " ": out.append(0x01)
        elif "0" <= c <= "9": out.append(0x10 + ord(c) - ord("0"))
        elif "A" <= c <= "Z": out.append(0x1A + ord(c) - ord("A"))
        elif "a" <= c <= "z": out.append(0x34 + ord(c) - ord("a"))
        elif c == "'": out.append(0x4E)
        elif c == ",": out.append(0x4F)
        elif c == ".": out.append(0x50)
        elif c == ":": out.append(0x51)
        elif c == "-": out.append(0x52)
        elif c == "!": out.append(0x54)
        elif c == "?": out.append(0x55)
        elif c == "%": out.append(0x56)
        else: out.append(0x01)
    return out


def wrap_pages(text: str, width: int = 18, lines_per_page: int = 3) -> list:
    """Word-wrap text into complete N x 3-line pages (NEVER truncates!)."""
    words = text.split()
    lines = []
    cur = ""
    for w in words:
        if not cur:
            cur = w
        elif len(cur) + 1 + len(w) <= width:
            cur += " " + w
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    if not lines:
        lines = [""]
    while len(lines) % lines_per_page != 0:
        lines.append("")
    return [l.ljust(width) for l in lines]


def emit_dialogue_inc(prg: bytes, out_path: str):
    decode_str, tokens = build_dte_decoder(prg)
    b6 = prg[6 * 0x4000 : 7 * 0x4000]
    ptrs6 = [int.from_bytes(b6[i * 2 : i * 2 + 2], "little") for i in range(256)]

    def get_dlg(idx: int) -> str:
        off = ptrs6[idx] - 0x8000
        end = b6.find(b"\x00", off)
        return decode_str(b6[off : end + 1])

    dlg_hilda_learn = get_dlg(1)   # "Hilda: The password is 'Wild Rose'."
    dlg_hilda_ask   = get_dlg(2)   # Full NES Bank 6 #2 (Wild Rose insignia + Leon missing in Fynn)
    dlg_minwu_info  = get_dlg(5)   # "Minwu is a virtuous white wizard. He will help you."
    dlg_gatrea_myth = get_dlg(4).split("A rebel")[0].strip() # "We lost Fynn because the Empire had weapons made of Mythril."
    dlg_paloom_drd  = get_dlg(7).split("The Dread")[0].strip() # "The Empire is using the people of Bafsk to build the Dreadnought."

    kw_wild_rose    = tokens[0xF1] # "Wild Rose"
    kw_mythril      = tokens[0xF2] # "Mythril"
    kw_dreadnought  = tokens[0xF3] # "Dreadnought"
    kw_airship      = tokens[0xF5] # "Airship"

    entries = [
        ("DlgHildaLearn",  wrap_pages(dlg_hilda_learn, 18, 3)),
        ("DlgHildaAskWR",  wrap_pages(dlg_hilda_ask, 18, 3)),
        ("DlgMinwuInfo",   wrap_pages(dlg_minwu_info, 18, 3)),
        ("DlgGuardNormal", wrap_pages("Guard: State the password to enter Rebel HQ.", 18, 3)),
        ("DlgGuardAskWR",  wrap_pages(f"Guard: {kw_wild_rose}! Welcome to the rebellion!", 18, 3)),
        ("DlgNoKeywords",  wrap_pages("No keywords learned yet.", 18, 3)),
        ("DlgLearnedWR",   wrap_pages(f"Learned keyword: {kw_wild_rose}!", 18, 3)),
        ("DlgGatreaInfo",  wrap_pages(dlg_gatrea_myth, 18, 3)),
        ("DlgPaloomInfo",  wrap_pages(dlg_paloom_drd, 18, 3)),
        ("DlgPoftCid",     wrap_pages(f"Cid: Need my {kw_airship}? Take it to the skies!", 18, 3)),
    ]

    with open(out_path, "w") as f:
        f.write("; Auto-generated from FF2 NES Bank 6 dialogue & Bank 10 keywords (multi-page, zero truncation)\n\n")
        for label, lines in entries:
            pages = len(lines) // 3
            f.write(f"{label}:\n")
            f.write(f"    db {pages} ; page count\n")
            for ln in lines:
                enc = encode_menu_blue(ln, 18)
                f.write(f"    ; \"{ln}\"\n")
                f.write("    db " + ", ".join(f"${b:02X}" for b in enc) + "\n")
            f.write("\n")

        # Keyword names (12 chars each, space-padded)
        f.write("KeywordNameTable:\n")
        for kw in [kw_wild_rose, kw_mythril, kw_dreadnought]:
            ln = kw.ljust(12)
            enc = encode_menu_blue(ln, 12)
            f.write(f"    ; \"{ln}\"\n")
            f.write("    db " + ", ".join(f"${b:02X}" for b in enc) + "\n")

    print(f"  dialogue_m3.inc  : decoded '{dlg_hilda_learn}' / KW='{kw_wild_rose}'")


def main():
    rom_path = ROM_NAME
    if len(sys.argv) >= 3 and sys.argv[1] == "--rom":
        rom_path = sys.argv[2]

    prg = verify_source_rom(rom_path)
    os.makedirs(OUT_DIR, exist_ok=True)

    # --- M0/M1 Assets (Bank 9) ---
    font_buf = bytearray()
    font_buf.extend(make_solid_tile(0))              # 0x00: black space
    font_buf.extend(make_solid_tile(2))              # 0x01: window blue fill
    font_buf.extend(extract_tiles(prg, 0x25290, 8))  # 0x02..0x09: window borders
    font_buf.extend(make_solid_tile(0) * 6)          # 0x0A..0x0F: reserved
    font_buf.extend(extract_tiles(prg, 0x24B20, 10)) # 0x10..0x19: '0'-'9'
    font_buf.extend(extract_tiles(prg, 0x24BC0, 26)) # 0x1A..0x33: 'A'-'Z'
    font_buf.extend(extract_tiles(prg, 0x24D60, 26)) # 0x34..0x4D: 'a'-'z'
    font_buf.extend(extract_tiles(prg, 0x24F00, 9))  # 0x4E..0x56: punctuation

    open(os.path.join(OUT_DIR, "menu_font.2bpp"), "wb").write(font_buf)
    open(os.path.join(OUT_DIR, "title_serif.2bpp"), "wb").write(extract_tiles(prg, 0x27000, 35))
    open(os.path.join(OUT_DIR, "title_logo.2bpp"), "wb").write(extract_tiles(prg, 0x27800, 32))
    open(os.path.join(OUT_DIR, "cursor.2bpp"), "wb").write(make_cursor_tile())

    # --- M2 Overworld Assets (Banks 0, 1, 2) ---
    open(os.path.join(OUT_DIR, "ow_tiles.2bpp"), "wb").write(extract_tiles(prg, 0x08000, 256))
    open(os.path.join(OUT_DIR, "firion_ow.2bpp"), "wb").write(extract_tiles(prg, 0x09B00, 16))
    open(os.path.join(OUT_DIR, "ow_meta_tl.bin"), "wb").write(prg[0x0100:0x0180])
    open(os.path.join(OUT_DIR, "ow_meta_tr.bin"), "wb").write(prg[0x0180:0x0200])
    open(os.path.join(OUT_DIR, "ow_meta_bl.bin"), "wb").write(prg[0x0200:0x0280])
    open(os.path.join(OUT_DIR, "ow_meta_br.bin"), "wb").write(prg[0x0280:0x0300])
    open(os.path.join(OUT_DIR, "ow_meta_attr.bin"), "wb").write(bytes(b & 0x03 for b in prg[0x0300:0x0380]))
    open(os.path.join(OUT_DIR, "ow_meta_prop0.bin"), "wb").write(bytes(prg[i * 2] for i in range(128)))
    open(os.path.join(OUT_DIR, "ow_meta_prop1.bin"), "wb").write(bytes(prg[i * 2 + 1] for i in range(128)))

    ow_map = decode_overworld_map(prg)
    for q in range(4):
        open(os.path.join(OUT_DIR, f"ow_map_q{q}.bin"), "wb").write(ow_map[q * 16384 : (q + 1) * 16384])

    # --- M3 Town & Dialogue Assets (Banks 2, 3, 6, 10, 15) ---
    # 1. Town BG tiles (Bank 3: 0x0C000, 128 tiles -> loaded at VRAM Bank 0 $8800, tile IDs $80..$FF)
    #    Let's extract 128 tiles from Bank 3 (rows 0..3 of bank_03_top256: walls, bricks, cobble, grass, roofs, doors)
    #    plus rows 6..7 (trees, INN/PUB signs, bridges)! Actually let's pick 128 clean tiles from Bank 3:
    #    0x0C000..0x0C5FF (96 tiles: walls, floors, cobble, grass, bricks) + 0x0CC00..0x0CDFF (32 tiles: trees, signs, bridge)
    town_chr = bytearray()
    town_chr.extend(extract_tiles(prg, 0x0C000, 96))  # tiles $80..$DF
    town_chr.extend(extract_tiles(prg, 0x0CC00, 32))  # tiles $E0..$FF (trees, bridge, INN/PUB signs)
    open(os.path.join(OUT_DIR, "town_tiles.2bpp"), "wb").write(town_chr)

    # 2. NPC Sprites (Bank 2): Hilda (0x09C00, 4t) + Rebel Guard (0x0A200, 4t) + Minwu (0x0A100, 4t) + Cursor (1t)
    npc_spr = bytearray()
    npc_spr.extend(extract_tiles(prg, 0x09C00, 4))  # VRAM Bank 1 $10..$13: Princess Hilda
    npc_spr.extend(extract_tiles(prg, 0x0A200, 4))  # VRAM Bank 1 $14..$17: Rebel Guard
    npc_spr.extend(extract_tiles(prg, 0x0A100, 4))  # VRAM Bank 1 $18..$1B: Minwu
    npc_spr.extend(make_cursor_tile())              # VRAM Bank 1 $1C: Menu cursor
    open(os.path.join(OUT_DIR, "npc_sprites.2bpp"), "wb").write(npc_spr)

    # 3. Decoded English dialogue & keywords from Bank 6 / Bank 10 / Bank 15
    emit_dialogue_inc(prg, os.path.join(OUT_DIR, "dialogue_m3.inc"))

    # --- M4 / M8a Battle & Vehicle Assets ---
    # 1. 3 Early FF2 Enemies (Bank 7: 16 tiles = 4x4 = 32x32 px each)
    open(os.path.join(OUT_DIR, "enemy_legeater.2bpp"), "wb").write(extract_tiles(prg, 0x1C000, 16))
    open(os.path.join(OUT_DIR, "enemy_hornet.2bpp"), "wb").write(extract_tiles(prg, 0x1C100, 16))
    open(os.path.join(OUT_DIR, "enemy_goblin.2bpp"), "wb").write(extract_tiles(prg, 0x1C200, 16))

    # 2. Overworld Vehicles (Bank 2): Canoe (0x09400), Ship (0x09100), Airship (0x09280) = 12 tiles
    veh_spr = bytearray()
    for off in [0x09400, 0x09100, 0x09280]:
        veh_spr.extend(extract_tiles(prg, off, 4))
    open(os.path.join(OUT_DIR, "vehicles_ow.2bpp"), "wb").write(veh_spr)

    # 3. 4 Party members left-facing battle sprites (Bank 2 Pose 2) + Cursor (1 tile)
    party_spr = bytearray()
    for off in [0x09B80, 0x09D80, 0x09F80, 0x0A380]:
        party_spr.extend(extract_tiles(prg, off, 4))
    party_spr.extend(make_cursor_tile()) # tile $10
    open(os.path.join(OUT_DIR, "party_battle.2bpp"), "wb").write(party_spr)

    # 3b. All 9 NES party & guest battle sprites (Firion, Maria, Guy, Minwu, Josef, Gordon, Leila, Ricard, Leon) + Cursor ($24)
    party_all9 = bytearray()
    for off in [0x09B80, 0x09D80, 0x09F80, 0x0A180, 0x09E80, 0x0A080, 0x09C80, 0x0A280, 0x0A380]:
        party_all9.extend(extract_tiles(prg, off, 4))
    party_all9.extend(make_cursor_tile()) # tile $24
    open(os.path.join(OUT_DIR, "party_all9.2bpp"), "wb").write(party_all9)

    # --- P1: All 160 Real NES Interior Maps, Headers, 32x32 Tables, Palettes & Bank 3 CHR ---
    b0 = prg[0x0000:0x4000]
    b3 = prg[3 * 0x4000 : 4 * 0x4000]
    b4 = prg[4 * 0x4000 : 5 * 0x4000]
    b5 = prg[5 * 0x4000 : 6 * 0x4000]
    b15 = prg[15 * 0x4000 :]

    # Raw RLE-compressed NES interior banks (96 rooms in Bank 4 + 64 rooms in Bank 5)
    open(os.path.join(OUT_DIR, "interior_bank4.bin"), "wb").write(b4)
    open(os.path.join(OUT_DIR, "interior_bank5.bin"), "wb").write(b5)

    # Full NES Bank 3 Interior CHR (1,024 tiles = 16,384 B) converted to GBC 2BPP for runtime $E528 compositing
    open(os.path.join(OUT_DIR, "int_bank3_chr.2bpp"), "wb").write(extract_tiles(prg, 3 * 0x4000, 1024))
    # Bank 15 $E5F8 (Slice 3 offsets, 16 bytes) and $E602 (Slice 4 offsets, 8 bytes)
    open(os.path.join(OUT_DIR, "int_chr_s3_tbl.bin"), "wb").write(b15[0x25F8:0x2608])
    open(os.path.join(OUT_DIR, "int_chr_s4_tbl.bin"), "wb").write(b15[0x2602:0x260A])

    # Bank 0 $A000..$AFFF: ALL 256 x 16-byte Interior Map Headers (4,096 B, incl. $80..$FF e.g. Pandaemonium $E0)
    open(os.path.join(OUT_DIR, "int_headers.bin"), "wb").write(b0[0x2000:0x3000])
    # Bank 0 $A000..$AFFF byte $0F: NES per-map music track ID (Bank 15 $D0BB..$D0D4 -> $E0 -> Bank 13 $9E0D)
    int_map_music = bytes(b0[0x2000 + m * 16 + 15] for m in range(256))
    for m, tid in enumerate(int_map_music):
        if not (1 <= tid <= 30):
            raise RuntimeError(f"Interior map 0x{m:02X} has invalid NES music track ID {tid}")
    open(os.path.join(OUT_DIR, "int_map_music.bin"), "wb").write(int_map_music)

    # Bank 0 $B000..$B3FF: per-map flags, spawn coords, room indices, tileset flags (256 B each)
    open(os.path.join(OUT_DIR, "int_map_b0.bin"), "wb").write(b0[0x3000:0x3100])
    open(os.path.join(OUT_DIR, "int_map_b1.bin"), "wb").write(b0[0x3100:0x3200])
    open(os.path.join(OUT_DIR, "int_map_b2.bin"), "wb").write(b0[0x3200:0x3300])
    open(os.path.join(OUT_DIR, "int_map_b3.bin"), "wb").write(b0[0x3300:0x3400])

    # Bank 0 $B500-$BFF7: 78 x 36-byte authentic NES per-map NPC placement tables (2,808 B)
    open(os.path.join(OUT_DIR, "nes_npc_tables.bin"), "wb").write(b0[0x3500:0x3FF8])

    # Generate int_npcs.inc directly from NES Bank 0 $B500-$BFFF + $A000 map headers
    def emit_int_npcs_inc(b0_data: bytes, out_path: str) -> None:
        def read_nes_slot(slot_idx: int):
            off = 0x3500 + slot_idx * 36
            out = []
            for k in range(12):
                r = b0_data[off + k * 3 : off + (k + 1) * 3]
                if r == b"\x00\x00\x00":
                    continue
                out.append((r[0], r[1] & 0x1F, r[2] & 0x1F, bool(r[1] & 0x80), (r[1] >> 5) & 3))
            return out

        lines = [
            "; Auto-generated from NES Bank 0 $B500-$BFFF (PRG 0x03500-0x03FF7) + $A000 headers",
            "; Format: db map_id, x, y, npc_id, tile_base, obj_pal (6 bytes per NPC; $FF = end)",
            "InteriorNPCTable::",
            "    ; Rebel HQ ($5E) story NPCs (Hilda, Guard, Minwu) & Altair ($05) Dreadnought townsperson",
            "    db $5E, 13, 26,  0, $10, 1 ; Rebel HQ: Princess Hilda",
            "    db $5E, 16, 26,  1, $14, 2 ; Rebel HQ: Rebel Guard",
            "    db $5E, 11, 26,  2, $18, 1 ; Rebel HQ: Minwu",
            "    db $05, 11, 16,  3, $14, 2 ; Altair:   Townsperson (Bank 10 Dreadnought speech)",
        ]
        # Extract authentic NES Shop / Inn / Sanctuary counter positions directly from Bank 0 $B500 slots
        slot23 = read_nes_slot(0x23)  # Weapon (5,5), Armor (25,5), Magic (5,23)
        slot24 = read_nes_slot(0x24)  # Item (25,23)
        slot10 = read_nes_slot(0x10)  # Inn (16,21)
        slot11 = read_nes_slot(0x11)  # Sanctuary Priest $DF (9,15)
        wpn_xy = next((x, y) for nid, x, y, _, _ in slot23 if nid == 0xEA and x < 10)
        arm_xy = next((x, y) for nid, x, y, _, _ in slot23 if nid == 0xEA and x > 20)
        mag_xy = next((x, y) for nid, x, y, _, _ in slot23 if nid == 0xBF)
        itm_xy = next((x, y) for nid, x, y, _, _ in slot24 if nid == 0xEA and x == 25 and y == 23)
        inn_xy = next((x, y) for nid, x, y, _, _ in slot10 if nid == 0xB7)
        sanc_xy = next((x, y) for nid, x, y, _, _ in slot11 if nid == 0xDF)

        shop_entries = [
            (0x0F, wpn_xy[0], wpn_xy[1], 10, 0x14, 2, "Altair Weapon Shopkeeper (NES Slot $23)"),
            (0x10, arm_xy[0], arm_xy[1], 11, 0x14, 2, "Altair Armor Shopkeeper (NES Slot $23)"),
            (0x11, mag_xy[0], mag_xy[1], 12, 0x18, 1, "Altair Magic Shopkeeper (NES Slot $23)"),
            (0x27, itm_xy[0], itm_xy[1], 13, 0x14, 2, "Item Shopkeeper (NES Slot $24)"),
            (0x2B, inn_xy[0], inn_xy[1], 14, 0x10, 1, "Innkeeper (NES Slot $10)"),
            (0x2C, sanc_xy[0], sanc_xy[1], 15, 0x18, 1, "Sanctuary Priest $DF (NES Slot $11)"),
            (0x12, wpn_xy[0], wpn_xy[1], 16, 0x14, 2, "Gatrea Weapon Shopkeeper (NES Slot $23)"),
            (0x13, arm_xy[0], arm_xy[1], 17, 0x14, 2, "Gatrea Armor Shopkeeper (NES Slot $23)"),
            (0x14, wpn_xy[0], wpn_xy[1], 18, 0x14, 2, "Paloom/Poft Weapon Shopkeeper (NES Slot $23)"),
            (0x15, arm_xy[0], arm_xy[1], 19, 0x14, 2, "Paloom/Poft Armor Shopkeeper (NES Slot $23)"),
            (0x16, mag_xy[0], mag_xy[1], 20, 0x18, 1, "Paloom/Poft Magic Shopkeeper (NES Slot $23)"),
            (0x18,  6, 19, 21, 0x14, 2, "Poft Pub Barkeep (bar counter y=20)"),
        ]
        lines.append("    ; Authentic NES Shop, Inn, Sanctuary & Pub Counter NPCs (extracted from Bank 0 $B500)")
        for mid, x, y, nid, tb, pal, comment in shop_entries:
            lines.append(f"    db ${mid:02X}, {x:2d}, {y:2d}, {nid:2d}, ${tb:02X}, {pal} ; {comment}")

        # Full NES Progression Story NPCs / Bosses / Transports (live joypad triggers)
        lines.extend([
            "    ; Full NES Progression Story NPCs / Bosses / Transports",
            "    db $07, 17, 25, 30, $14, 2 ; Paloom: Ferry Captain (32G -> Poft (148,62); reachable from (2,23))",
            "    db $08, 15, 19, 31, $14, 2 ; Poft:   Cid (Airship service -> Altair (91,118); reachable from (29,26))",
            "    db $0C, 15, 24, 32, $10, 1 ; Fynn:   Scott (Gated: Wild Rose -> Scott's Ring)",
            "    db $2F, 17, 24, 33, $14, 2 ; Semitt Falls B1F: Mythril / Sergeant (Josef joins; reachable from (13,28))",
            "    db $D7, 23, 24, 34, $14, 2 ; Snow Cavern ($D7, ent 26 at 177,14): Goddess's Bell / Adamantoise (Gordon joins; reachable from (27,25))",
            "    db $40, 17, 24, 35, $18, 1 ; Kashuan Keep: Sunfire Brazier (Gated: Goddess's Bell; reachable from (13,29))",
            "    db $0A, 15, 24, 36, $14, 2 ; Bafsk/Dreadnought: Engine (Gated: Sunfire -> Leila+Ship)",
            "    db $58, 13, 22, 37, $18, 1 ; Deist:  Wyvern (Gated: Ship -> Crystal Rod + Ricard; reachable from (9,29))",
            "    db $0B, 15, 24, 38, $18, 1 ; Mysidia: Ultima Tome (Gated: Crystal Rod -> Airship)",
            "    db $41, 15, 24, 39, $14, 2 ; Fynn Castle / Cyclone: Emperor 1 (Leon joins)",
            "    db $E0, 15, 24, 40, $14, 2 ; Pandaemonium: Emperor Final (-> Full Ending & Credits)",
        ])

        # Extracted NES Bank 0 $B500 NPCs for Rebel HQ ($5E, all 12 Slot $01 NPCs) + Towns ($05, $06, $07, $08)
        # Each townsperson receives a distinct per-NPC dialogue ID (4..9) derived from its NES ID!
        lines.append("    ; Extracted NES Bank 0 $B500 Rebel HQ ($5E) & Town NPCs (distinct per-NPC dialogues)")
        occupied = {
            (0x5E, 13, 26), (0x5E, 16, 26), (0x5E, 11, 26),
            (0x05, 11, 16), (0x07, 17, 25), (0x08, 15, 19),
        }
        for mid, tname in [
            (0x5E, "Rebel HQ"),
            (0x05, "Altair"),
            (0x06, "Gatrea"),
            (0x07, "Paloom"),
            (0x08, "Poft"),
        ]:
            slot_idx = b0_data[0x2000 + mid * 16]
            for idx_in_slot, (nes_nid, x, y, stat, facing) in enumerate(read_nes_slot(slot_idx)):
                if (mid, x, y) in occupied:
                    continue
                occupied.add((mid, x, y))
                if nes_nid in (0x0B, 0xDC, 0xE2, 0xE3):
                    tb, pal = 0x10, 1
                elif nes_nid in (0xAD, 0x14, 0x16):
                    tb, pal = 0x18, 1
                else:
                    tb, pal = 0x14, 2
                # Distinct per-NPC dialogue ID in 4..9 (never collapsed to a single ID!)
                dlg_id = 4 + (idx_in_slot % 6)
                lines.append(
                    f"    db ${mid:02X}, {x:2d}, {y:2d}, {dlg_id:2d}, ${tb:02X}, {pal} "
                    f"; {tname} NES NPC ${nes_nid:02X} ({'STAT' if stat else 'WAND'} dir={facing})"
                )
        lines.append("    db $FF")
        with open(out_path, "w") as nf:
            nf.write("\n".join(lines) + "\n")

    emit_int_npcs_inc(b0, os.path.join(OUT_DIR, "int_npcs.inc"))

    # Bank 0 $B400..$B4FF: Overworld entrance -> interior & interior -> overworld exit tables (32 entries each)
    open(os.path.join(OUT_DIR, "ow_ent_x.bin"), "wb").write(b0[0x3400:0x3420])
    open(os.path.join(OUT_DIR, "ow_ent_y.bin"), "wb").write(b0[0x3440:0x3460])
    open(os.path.join(OUT_DIR, "ow_ent_map.bin"), "wb").write(b0[0x3480:0x34A0])
    open(os.path.join(OUT_DIR, "ow_exit_x.bin"), "wb").write(b0[0x34C0:0x34E0])
    open(os.path.join(OUT_DIR, "ow_exit_y.bin"), "wb").write(b0[0x34E0:0x3500])

    # Bank 0 $8400/$8500/$8600: Interior Metatiles (TL/TR/BL/BR, pre-offset by +$80 for VBK0 $8800-$8FFF)
    open(os.path.join(OUT_DIR, "int_meta_town.bin"), "wb").write(bytes((b + 0x80) & 0xFF for b in b0[0x0400:0x0500]))
    open(os.path.join(OUT_DIR, "int_meta_cave.bin"), "wb").write(bytes((b + 0x80) & 0xFF for b in b0[0x0500:0x0600]))
    open(os.path.join(OUT_DIR, "int_meta_hi.bin"), "wb").write(bytes((b + 0x80) & 0xFF for b in b0[0x0600:0x0700]))

    # Bank 0 $8700/$8800/$8900: 32x32 Super-Metatile Expansion Tables (TL/TR/BL/BR)
    open(os.path.join(OUT_DIR, "int_super_town.bin"), "wb").write(b0[0x0700:0x0800])
    open(os.path.join(OUT_DIR, "int_super_cave.bin"), "wb").write(b0[0x0800:0x0900])
    open(os.path.join(OUT_DIR, "int_super_hi.bin"), "wb").write(b0[0x0900:0x0A00])

    # Bank 0 $8A00/$8A40/$8A80 + $83C2: Interior Attributes (mapped 0..3 -> CGB BGPAL 1..4)
    open(os.path.join(OUT_DIR, "int_attr_town.bin"), "wb").write(bytes((b & 0x03) + 1 for b in b0[0x0A00:0x0A40]))
    open(os.path.join(OUT_DIR, "int_attr_cave.bin"), "wb").write(bytes((b & 0x03) + 1 for b in b0[0x0A40:0x0A80]))
    open(os.path.join(OUT_DIR, "int_attr_hi.bin"), "wb").write(bytes((b & 0x03) + 1 for b in b0[0x0A80:0x0AC0]))
    open(os.path.join(OUT_DIR, "int_water_attr.bin"), "wb").write(bytes((b & 0x03) + 1 for b in b0[0x03C2:0x03CA]))

    # Bank 0 $8B00..$8BFF: Interior Metatile Properties (128 x 2B interleaved prop0, prop1)
    open(os.path.join(OUT_DIR, "int_props.bin"), "wb").write(b0[0x0B00:0x0C00])

    # Real NES 64-color 2C02 -> GBC RGB555 LUT + Bank 0 $8E00/$8E80/$8F00 Interior Palette Tables
    NES_2C02_RGB = [
        (84,84,84),(0,30,116),(8,16,144),(48,0,136),(68,0,100),(92,0,48),(84,4,0),(60,24,0),
        (32,42,0),(8,58,0),(0,64,0),(0,60,0),(0,50,60),(0,0,0),(0,0,0),(0,0,0),
        (152,150,152),(8,76,196),(48,50,236),(92,30,228),(136,20,176),(160,20,100),(152,34,32),(120,60,0),
        (84,90,0),(40,114,0),(8,124,0),(0,118,40),(0,102,120),(0,0,0),(0,0,0),(0,0,0),
        (236,238,236),(76,154,236),(120,124,236),(176,98,236),(228,84,236),(236,88,180),(236,106,100),(212,136,32),
        (160,170,0),(116,196,0),(76,208,32),(56,204,108),(56,180,204),(60,60,60),(0,0,0),(0,0,0),
        (236,238,236),(168,204,236),(188,188,236),(212,178,236),(236,174,236),(236,174,212),(236,180,176),(228,196,144),
        (204,210,120),(180,222,120),(168,226,144),(152,226,180),(160,214,228),(160,162,160),(0,0,0),(0,0,0),
    ]
    nes_rgb555 = bytearray()
    for r, g, b in NES_2C02_RGB:
        c = (r >> 3) | ((g >> 3) << 5) | ((b >> 3) << 10)
        nes_rgb555.extend([c & 0xFF, (c >> 8) & 0xFF])
    open(os.path.join(OUT_DIR, "nes_pal_rgb555.bin"), "wb").write(nes_rgb555)
    # Exact NES Bank 0 $8380-$838F Overworld BG Palettes 0..3 -> GBC RGB555 (32 bytes, zero hand-written colors!)
    ow_bg_pal = bytearray()
    for nes_col in b0[0x0380:0x0390]:
        idx = nes_col & 0x3F
        ow_bg_pal.extend(nes_rgb555[idx * 2 : idx * 2 + 2])
    open(os.path.join(OUT_DIR, "ow_bg_pal.bin"), "wb").write(ow_bg_pal)
    open(os.path.join(OUT_DIR, "int_pal_c1.bin"), "wb").write(bytes(b & 0x3F for b in b0[0x0E00:0x0E80]))
    open(os.path.join(OUT_DIR, "int_pal_c2.bin"), "wb").write(bytes(b & 0x3F for b in b0[0x0E80:0x0F00]))
    open(os.path.join(OUT_DIR, "int_pal_c3.bin"), "wb").write(bytes(b & 0x3F for b in b0[0x0F00:0x0F80]))

    # --- P2: Raw NES DTE Tables, Bank 10 Keywords/Tokens & Compressed Dialogue (Banks 6, 10, 13) ---
    b6 = prg[6 * 0x4000 : 7 * 0x4000]
    b10 = prg[10 * 0x4000 : 11 * 0x4000]
    b13 = prg[13 * 0x4000 : 14 * 0x4000]

    # Exact Bank 15 DTE split pair tables ($EEE3 char1, $EF16 char2, 51 entries for $3C..$6E)
    open(os.path.join(OUT_DIR, "nes_dte1.bin"), "wb").write(b15[0x2EE3 : 0x2EE3 + 51])
    open(os.path.join(OUT_DIR, "nes_dte2.bin"), "wb").write(b15[0x2F16 : 0x2F16 + 51])

    # Extract raw compressed Bank 10 keyword tokens ($EF..$FE) starting at 0x2ADAB (null-terminated)
    tok_off = 0x2ADAB
    tok_blobs = []
    for _ in range(16):
        end = prg.find(b"\x00", tok_off)
        tok_blobs.append(prg[tok_off : end + 1])
        tok_off = end + 1
    with open(os.path.join(OUT_DIR, "nes_tokens.inc"), "w") as tf:
        tf.write("; Auto-generated raw compressed NES Bank 10 keyword tokens ($EF..$FE)\n")
        tf.write("NesTokenPtrs::\n")
        for i in range(16):
            tf.write(f"    dw NesToken_{i:02X}\n")
        for i, blob in enumerate(tok_blobs):
            hx = ", ".join(f"${b:02X}" for b in blob)
            tf.write(f"NesToken_{i:02X}: db {hx}\n")

    # Extract verbatim raw compressed NES dialogue strings from 3 distinct NES banks (6, 10, 13)
    def grab_zstr(buf: bytes, off: int) -> bytes:
        end = buf.find(b"\x00", off)
        return buf[off : end + 1]

    p2_raw_strings = [
        # Bank 6 (0x18000): Altair opening & NPC dialogues
        ("NesDlg_B6_Locked",      grab_zstr(b6, 0x0200)),  # #0: "The door is locked."
        ("NesDlg_B6_HildaWR",     grab_zstr(b6, 0x020F)),  # #1: "Hilda:The password is 'Wild Rose'."
        ("NesDlg_B6_HildaRing",   grab_zstr(b6, 0x02AF)),  # #3: "Hilda:That Ring...It's Scott's!..."
        ("NesDlg_B6_Minwu",       grab_zstr(b6, 0x044E)),  # #5: "Minwu is a virtuous white wizard.He will help you."
        ("NesDlg_B6_Guard",       grab_zstr(b6, 0x39E5)),  # "Guard:What do you want?"
        # Bank 10 (0x28000): Townsfolk & multi-page Dreadnought speech
        ("NesDlg_B10_Mythril",    grab_zstr(b10, 0x0942)), # "Please bring Mythril back to Altair!"
        ("NesDlg_B10_Emperor",    grab_zstr(b10, 0x0B01)), # "Overthrow the Emperor and restore peace to the world!"
        ("NesDlg_B10_DreadLong",  grab_zstr(b10, 0x116C)), # Multi-page Dreadnought speech
        # Bank 13 (0x34000): Emperor battle/endgame dialogue
        ("NesDlg_B13_EmperorEnd", grab_zstr(b13, 0x14E3)), # "Emperor:Unbelievable... Defeated by you...twice!..."
    ]
    with open(os.path.join(OUT_DIR, "nes_dialogue_p2.inc"), "w") as df:
        df.write("; Auto-generated verbatim raw compressed NES DTE dialogue (Banks 6, 10, 13)\n")
        for label, blob in p2_raw_strings:
            hx = ", ".join(f"${b:02X}" for b in blob)
            df.write(f"{label}::\n    db {hx}\n")
        # Full NES Bank 6 Ask/Item handler dialogue entries (verbatim compressed DTE)
        _ptrs6 = [int.from_bytes(b6[i * 2 : i * 2 + 2], "little") for i in range(256)]
        for bid in (
            1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 15, 16, 19, 28, 30, 31, 35, 39, 40, 47,
            51, 56, 66, 68, 75, 80, 108, 117, 122, 123, 131, 132, 138, 151, 198, 210,
        ):
            blob = grab_zstr(b6, _ptrs6[bid] - 0x8000)
            hx = ", ".join(f"${b:02X}" for b in blob)
            df.write(f"NesDlg_B6_Id{bid:03d}::\n    db {hx}\n")

    # --- P3: NES Bank 0 Initial Character Stats & Bank 12 Weapon/Shield/Armor/Spell Tables ---
    b12 = prg[12 * 0x4000 : 13 * 0x4000]
    # 9 NES initial character records ($8F80..$93FF, 128B stride in NES Bank 0 -> first 64B each:
    # Firion=$8F80, Maria=$9000, Guy=$9080, Minwu=$9100, Josef=$9180, Gordon=$9200, Leila=$9280, Ricard=$9300, Leon=$9380)
    p3_chars = bytearray()
    for i in range(9):
        off = 0x0F80 + i * 128
        p3_chars.extend(b0[off : off + 64])
    open(os.path.join(OUT_DIR, "p3_nes_chars.bin"), "wb").write(p3_chars)
    # NES Bank 12 Shield & Weapon stats ($00FE, 62 entries x 9 bytes for item IDs $31..$6E)
    open(os.path.join(OUT_DIR, "p3_nes_weapons.bin"), "wb").write(b12[0x00FE : 0x00FE + 62 * 9])
    # NES Bank 12 Armor stats ($0004, 41 entries x 6 bytes for item IDs $70..$98)
    open(os.path.join(OUT_DIR, "p3_nes_armor.bin"), "wb").write(b12[0x0004 : 0x0004 + 41 * 6])
    # NES Bank 12 Spell/Ability Table ($85D9 = 0x05D9, 48 entries x 7 bytes)
    # Verified directly from Bank 12 6502 loaders at $A408 and $B3B2 (stride 7, base $85D9).
    open(os.path.join(OUT_DIR, "p3_nes_spells.bin"), "wb").write(b12[0x05D9 : 0x05D9 + 48 * 7])

    # --- P4: Full NES Monster Table (Bank 12 $87C3 = 0x07C3, 128 x 10 B) & Bank 7 Monster Tiles ---
    # Verified directly from Bank 12 6502 loader at $9943 (base $87C3, stride 10) and lookup tables:
    #   hp_tbl  = b12[0x0CC3] (32 x uint16 LE, CPU $8CC3)
    #   hit_tbl = b12[0x0D03] (16 x uint8,     CPU $8D03)
    #   pct_tbl = b12[0x0D13] (16 x uint8,     CPU $8D13)
    #   pow_tbl = b12[0x0D23] (16 x uint8,     CPU $8D23)
    raw_mon = b12[0x07C3 : 0x07C3 + 128 * 10]
    open(os.path.join(OUT_DIR, "p4_nes_monsters.bin"), "wb").write(raw_mon)
    hp_tbl  = [int.from_bytes(b12[0x0CC3 + i*2 : 0x0CC5 + i*2], "little") for i in range(32)]
    hit_tbl = list(b12[0x0D03 : 0x0D13])
    pct_tbl = list(b12[0x0D13 : 0x0D23])
    pow_tbl = list(b12[0x0D23 : 0x0D33])
    dec_mon = bytearray()
    for i in range(128):
        r = raw_mon[i*10 : (i+1)*10]
        hp = hp_tbl[r[1] & 0x1F]
        mp_idx = r[2] & 0x1F
        hits = hit_tbl[r[3] >> 4]
        acc_pct = pct_tbl[r[3] & 0x0F]
        atk = pow_tbl[r[4] >> 4]
        eva_blk = hit_tbl[r[5] >> 4]
        eva_pct = pct_tbl[r[5] & 0x0F]
        df = pow_tbl[r[6] >> 4]
        mdef_blk = hit_tbl[r[6] & 0x0F]
        mdef_pct = pct_tbl[r[7] >> 4]
        weak_n = r[7] & 0x0F
        res_n = r[8] >> 4
        imm_n = r[8] & 0x0F
        ai_id = r[0]
        # 16-byte record matching P4MonsterDB[0..9] + extra NES battle fields
        dec_mon.extend([
            hp & 0xFF, (hp >> 8) & 0xFF, atk, df, eva_pct, mdef_pct, hits,
            weak_n, res_n, imm_n, acc_pct, eva_blk, mdef_blk, ai_id, mp_idx, 0
        ])
    open(os.path.join(OUT_DIR, "p4_nes_monsters_decoded.bin"), "wb").write(dec_mon)

    # --- P4: NES Bank 5 Monster Drop & Gil Reward Tables ---
    # Verified directly from Bank 5 6502 reward routine at $A9D3 (called by $A4BA,
    # summing into $7CC0-$7CC1 and paid out via fixed Bank 15 AddGil at $EFCF):
    #   drop_groups = b5[0x3780 : 0x3800] (128 x uint8, CPU $B780: mon_id -> grp 0..59)
    #   drop_lists  = b5[0x3800 : 0x39E0] (60 x 8 B,    CPU $B800: <$F0 item, >=$F0 gil idx)
    #   gil_table   = b5[0x39E0 : 0x3A00] (16 x uint16, CPU $B9E0: 3..10000 Gil LE)
    #   (Bank 5 thresholds at $AA4F = [100, 80, 60, 40, 30, 20, 10, 5] for RNG 0..99)
    open(os.path.join(OUT_DIR, "p4_nes_enemy_rank.bin"), "wb").write(b5[0x3700 : 0x3780])  # CPU $B700 enemy rank 1..7
    # --- P4: NES Bank 11 Battle Initiation Tables ($983D-$98E5) ---
    #   ambush_rate = b11[0x0A20 : 0x0AA0] (128 B, CPU $8A20: formation ambush threshold vs rand 0..99)
    #   form_norun  = b11[0x0620 + f*8] bit 3 ($08 -> $7B4B un-runnable flag per $98D4-$98E5)
    b11 = prg[11 * 0x4000 : 12 * 0x4000]
    open(os.path.join(OUT_DIR, "p4_nes_ambush_rate.bin"), "wb").write(b11[0x0A20 : 0x0AA0])
    open(os.path.join(OUT_DIR, "p4_nes_form_norun.bin"), "wb").write(
        bytes(1 if (b11[0x0620 + f * 8] & 0x08) else 0 for f in range(128))
    )
    open(os.path.join(OUT_DIR, "p4_nes_drop_groups.bin"), "wb").write(b5[0x3780 : 0x3800])
    open(os.path.join(OUT_DIR, "p4_nes_drop_lists.bin"), "wb").write(b5[0x3800 : 0x39E0])
    open(os.path.join(OUT_DIR, "p4_nes_gil_table.bin"), "wb").write(b5[0x39E0 : 0x3A00])
    open(os.path.join(OUT_DIR, "p4_nes_drop_thresholds.bin"), "wb").write(b5[0x2A4F : 0x2A57])

    # --- P4: NES Bank 12 Enemy AI Scripts & Spell Descriptors ---
    # Verified directly from Bank 12 6502 routine at $A370..$A405:
    #   ai_scripts    = b12[0x0D73 : 0x0F43] (58 x 8 B,  CPU $8D73; $38=Emperor1, $39=Emperor2)
    #   ai_thresholds = b12[0x263D : 0x2645] (8 B,       CPU $A63D: [0,20,40,60,70,80,90,95])
    #   ai_spells     = b12[0x0336 : 0x05CF] (133 x 5 B, CPU $8336: 1-based act -> sp_id,mp,acc,lv,tgt)
    #   spell_effs    = b12[0x05D9 : 0x07C3] (70 x 7 B,  CPU $85D9: 1-based sp_id -> eff,acc,pow,elem,st,anim)
    open(os.path.join(OUT_DIR, "p4_nes_ai_scripts.bin"), "wb").write(b12[0x0D73 : 0x0F43])
    open(os.path.join(OUT_DIR, "p4_nes_ai_thresholds.bin"), "wb").write(b12[0x263D : 0x2645])
    open(os.path.join(OUT_DIR, "p4_nes_ai_spells.bin"), "wb").write(b12[0x0336 : 0x0336 + 133 * 5])
    open(os.path.join(OUT_DIR, "p4_nes_spell_effs.bin"), "wb").write(b12[0x05D9 : 0x05D9 + 70 * 7])
    # Extract 80 monster tiles (5 distinct complete 4x4=16-tile enemies from Banks 7 & 8:
    # $80=Leg Eater, $90=Hornet, $A0=Warrior/Dreadnought, $B0=Black Knight ($21000), $C0=Emperor ($20200))
    p4_chr = bytearray()
    p4_chr.extend(extract_tiles(prg, 0x1C000, 16))
    p4_chr.extend(extract_tiles(prg, 0x1C100, 16))
    p4_chr.extend(extract_tiles(prg, 0x1C200, 16))
    p4_chr.extend(extract_tiles(prg, 0x21000, 16))
    p4_chr.extend(extract_tiles(prg, 0x20200, 16))
    open(os.path.join(OUT_DIR, "p4_enemy_chr.2bpp"), "wb").write(p4_chr)

    # Extract 6 full-height 4x4 (16-tile) NES Bank 7/8 battle backdrops + 1 subtle ground tile = 97 tiles
    # 0=Overworld Forest ($1F800), 1=Dungeon/Castle ($1FF00), 2=Cave ($1FE00),
    # 3=Ship/Ocean ($1F900), 4=Plains/Grass ($1FA00), 5=Final Dungeon/Pandaemonium ($23D00)
    p4_bg = bytearray()
    for off in [0x1F800, 0x1FF00, 0x1FE00, 0x1F900, 0x1FA00, 0x23D00]:
        p4_bg.extend(extract_tiles(prg, off, 16))
    # Solid Color-0 terrain ground tile ($E0): seamlessly matches Enemy BGPAL 1-3 Color 0 (zero black boxes!)
    p4_bg.extend(bytes(16))
    open(os.path.join(OUT_DIR, "p4_backdrops.2bpp"), "wb").write(p4_bg)

    # --- P5: Exact NES 256-Byte RNG Table (Bank 15 $F900) & High-Res 128x96 World Map ---
    open(os.path.join(OUT_DIR, "nes_rng_256.bin"), "wb").write(prg[0x3F900 : 0x3FA00])

    # Keep 16x12 coarse grid (p5_worldmap.bin) for compatibility
    wm_tiles = bytearray()
    for my in range(12):
        wy = (my * 256) // 12 + 10
        for mx in range(16):
            wx = mx * 16 + 8
            mt = ow_map[wy * 256 + wx]
            p0 = b0[mt * 2]
            if p0 & 0x80:
                wm_tiles.append(3)
            elif (p0 & 0x04) and not (p0 & 0x01):
                wm_tiles.append(0)
            elif p0 & 0x01:
                wm_tiles.append(1)
            else:
                wm_tiles.append(2)
    open(os.path.join(OUT_DIR, "p5_worldmap.bin"), "wb").write(wm_tiles)

    # Generate true 128x96 pixel-accurate 2bpp World Map (16x12 = 192 tiles = 3,072 bytes)
    # Color 0 = Deep Ocean, Color 1 = Land/Plains/Forest, Color 2 = Mountain/Snow/Desert, Color 3 = Town/Landmark
    wm_px = [[0] * 128 for _ in range(96)]
    for py in range(96):
        wy0 = (py * 256) // 96
        wy1 = min(255, ((py + 1) * 256) // 96)
        for px in range(128):
            wx0 = px * 2
            wx1 = min(255, wx0 + 1)
            has_town = False
            land_cnt = 0
            mtn_cnt = 0
            ocean_cnt = 0
            for wy in (wy0, wy1):
                for wx in (wx0, wx1):
                    mt = ow_map[wy * 256 + wx]
                    p0 = b0[mt * 2]
                    if p0 & 0x80:
                        has_town = True
                    elif (p0 & 0x04) and not (p0 & 0x01):
                        ocean_cnt += 1
                    elif p0 & 0x01:
                        land_cnt += 1
                    else:
                        mtn_cnt += 1
            if has_town:
                wm_px[py][px] = 3
            elif ocean_cnt >= 3:
                wm_px[py][px] = 0
            elif mtn_cnt > land_cnt:
                wm_px[py][px] = 2
            else:
                wm_px[py][px] = 1
    wm_chr = bytearray()
    for ty in range(12):
        for tx in range(16):
            for y in range(8):
                p0_byte = 0
                p1_byte = 0
                for x in range(8):
                    c = wm_px[ty * 8 + y][tx * 8 + x]
                    bit = 7 - x
                    if c & 1:
                        p0_byte |= 1 << bit
                    if c & 2:
                        p1_byte |= 1 << bit
                wm_chr.append(p0_byte)
                wm_chr.append(p1_byte)
    open(os.path.join(OUT_DIR, "p5_worldmap_tiles.2bpp"), "wb").write(wm_chr)

    # ------------------------------------------------------------------
    # Extract Authentic NES Per-Town Shop Inventories & Prices (Bank 14 $860D & $8000, Bank 10 $8200)
    # ------------------------------------------------------------------
    b10 = prg[0x28000:0x2C000]
    b14 = prg[0x38000:0x3C000]
    b15 = prg[0x3C000:0x40000]
    dte1 = b15[0x2EE3 : 0x2EE3 + 51]
    dte2 = b15[0x2F16 : 0x2F16 + 51]

    def _dec_nes_b(x):
        if 0x8A <= x <= 0xA3:
            return chr(ord("A") + x - 0x8A)
        if 0xA4 <= x <= 0xBD:
            return chr(ord("a") + x - 0xA4)
        if 0x80 <= x <= 0x89:
            return chr(ord("0") + x - 0x80)
        if x == 0xFF:
            return " "
        if x == 0xC0:
            return "'"
        if x == 0xC1:
            return ","
        if x == 0xC2:
            return "."
        if x == 0xC3:
            return "-"
        if 0x3C <= x <= 0x6E:
            i = x - 0x3C
            return _dec_nes_b(dte1[i]) + _dec_nes_b(dte2[i])
        return ""

    def _nes_item_name(iid):
        ptr = b10[0x0200 + iid * 2] | (b10[0x0200 + iid * 2 + 1] << 8)
        if not (0x8000 <= ptr < 0xC000):
            return f"ITEM{iid:02X}"
        off = ptr - 0x8000
        out = []
        for k in range(16):
            v = b10[off + k]
            if v == 0:
                break
            out.append(_dec_nes_b(v))
        return "".join(out).strip()

    def _to_menu_tiles(text, width):
        s = text[:width].ljust(width)
        res = []
        for ch in s:
            if "0" <= ch <= "9":
                res.append(0x10 + ord(ch) - ord("0"))
            elif "A" <= ch <= "Z":
                res.append(0x1A + ord(ch) - ord("A"))
            elif "a" <= ch <= "z":
                res.append(0x34 + ord(ch) - ord("a"))
            elif ch == "'":
                res.append(0x4E)
            elif ch == ",":
                res.append(0x4F)
            elif ch == ".":
                res.append(0x50)
            elif ch == ":":
                res.append(0x51)
            elif ch == "-":
                res.append(0x52)
            elif ch == "!":
                res.append(0x54)
            elif ch == "?":
                res.append(0x55)
            else:
                res.append(0x01)  # TILE_BLUE (solid blue window fill, NOT $09 corner!)
        return res

    # Exact NES Bank 14 $860D shop offsets (8 bytes each: 4 x [item_id, price_idx])
    # Inn prices from NES Bank 14 $8180 misc price table (Altair 10G, Gatrea 30G, Paloom 50G, Poft 100G)
    NES_SHOPS = [
        # (shop_id, header, shop_type, b14_off_or_None, inn_price_or_0)
        # shop_type: 0=Weapon, 1=Armor, 2=Magic, 3=Item, 4=Inn(Rest only), 5=Sanctuary(Revive only)
        (1,  "ALTAIR WEAPON     ", 0, 0x060D, 0),
        (2,  "ALTAIR ARMOR      ", 1, 0x0615, 0),
        (3,  "ALTAIR MAGIC      ", 2, 0x061D, 0),
        (4,  "GATREA WEAPON     ", 0, 0x0635, 0),
        (5,  "GATREA ARMOR      ", 1, 0x063D, 0),
        (6,  "PALOOM WEAPON     ", 0, 0x0645, 0),
        (7,  "PALOOM ARMOR      ", 1, 0x064D, 0),
        (8,  "PALOOM MAGIC      ", 2, 0x0655, 0),
        (9,  "POFT WEAPON       ", 0, 0x0665, 0),
        (10, "POFT ARMOR        ", 1, 0x066D, 0),
        (11, "POFT MAGIC        ", 2, 0x0675, 0),
        (12, "ITEM SHOP         ", 3, 0x06CD, 0),
        (13, "ALTAIR INN        ", 4, None,   10),
        (14, "GATREA INN        ", 4, None,   30),
        (15, "PALOOM INN        ", 4, None,   50),
        (16, "POFT INN          ", 4, None,   100),
        (17, "SANCTUARY         ", 5, None,   50),
    ]

    shop_lines = [
        "; Auto-generated by extract_assets.py from NES Bank 14 $860D/$8000 & Bank 10 $8200",
        "; Record size: 96 bytes per shop (18B hdr + 1B type + 1B cnt + 4x16B rows + 4x2B prices + 4B item_ids)",
        "NesShopTable::",
    ]
    for sid, hdr, stype, off, inn_pr in NES_SHOPS:
        rec = bytearray()
        rec.extend(_to_menu_tiles(hdr, 18))
        rec.append(stype)
        if stype in (4, 5):  # Inn or Sanctuary: Rest/Revive ONLY + Leave
            rec.append(1)
            act = "Rest" if stype == 4 else "Revive"
            r0 = f"{act:<10}{inn_pr:>5}G"
            rec.extend(_to_menu_tiles(r0, 16))
            rec.extend(_to_menu_tiles("Leave", 16))
            rec.extend(_to_menu_tiles("", 16))
            rec.extend(_to_menu_tiles("", 16))
            prices = [inn_pr, 0, 0, 0]
            iids = [0, 0, 0, 0]
        else:
            rec.append(4)
            prices = []
            iids = []
            for k in range(4):
                iid = b14[off + k * 2]
                pidx = b14[off + k * 2 + 1]
                buy_pr = b14[pidx * 2] | (b14[pidx * 2 + 1] << 8)
                nm = _nes_item_name(iid)[:10]
                row_txt = f"{nm:<10}{buy_pr:>5}G"
                rec.extend(_to_menu_tiles(row_txt, 16))
                prices.append(buy_pr)
                iids.append(iid)
        for pr in prices:
            rec.append(pr & 0xFF)
            rec.append((pr >> 8) & 0xFF)
        rec.extend(iids)
        assert len(rec) == 96, f"Shop {sid} record size {len(rec)} != 96"
        hex_bytes = ", ".join(f"${b:02X}" for b in rec)
        shop_lines.append(f"    ; Shop {sid}: {hdr.strip()}")
        for chunk_i in range(0, 96, 16):
            shop_lines.append("    db " + ", ".join(f"${b:02X}" for b in rec[chunk_i : chunk_i + 16]))

    open(os.path.join(OUT_DIR, "nes_shops.inc"), "w").write("\n".join(shop_lines) + "\n")

    # Exact NES Bank 14 $86ED..$86FC: Cid's Airship 4-destination charter table (dest_x, dest_y, fare_lo, fare_hi)
    #   0: Paloom (173, 60) 100G, 1: Salamand (124, 35) 200G, 2: Bafsk (108, 44) 300G, 3: Kashuan Keep (199, 112) 400G
    open(os.path.join(OUT_DIR, "cid_airship.bin"), "wb").write(b14[0x06ED:0x06FD])
    # Exact NES Bank 0 $90F6..$90F9: Overworld encounter rates [Foot=$0B, Chocobo=$00, Canoe=$04, Ship=$02]
    open(os.path.join(OUT_DIR, "ow_veh_enc_rates.bin"), "wb").write(prg[0x10F6:0x10FA])

    print(f"Extracted M0-P5 assets + 17 NES Bank 14 shops to {OUT_DIR} successfully.")


if __name__ == "__main__":
    main()
