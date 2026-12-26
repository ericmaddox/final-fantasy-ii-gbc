#!/usr/bin/env python3
"""
Extract Final Fantasy II (NES) assets into Game Boy Color format.
Source ROM: Final Fantasy II (English v2.2b)[Restored v1.0d].nes (read-only).
"""
import os
import sys

ROM_NAME = "Final Fantasy II (English v2.2b)[Restored v1.0d].nes"
OUT_DIR = os.path.join("build", "assets")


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
    """Clean 8x8 pointing cursor in GBC 2bpp (color 0=trans, 1=outline, 3=white)."""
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
        assert len(row) == 256, f"Row {y} decoded to {len(row)} tiles"
        out.extend(row)
    assert len(out) == 65536
    return bytes(out)


def main():
    if not os.path.exists(ROM_NAME):
        print(f"ERROR: Source ROM not found: {ROM_NAME}", file=sys.stderr)
        sys.exit(1)

    rom = open(ROM_NAME, "rb").read()
    if rom[:4] != b"NES\x1a" or len(rom) != 262160:
        print(f"ERROR: Unexpected ROM format/size ({len(rom)} bytes)", file=sys.stderr)
        sys.exit(1)

    prg = rom[16:]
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
    # 1. Overworld 256 BG tiles (Bank 2: PRG 0x08000..0x08FFF)
    ow_tiles = extract_tiles(prg, 0x08000, 256)
    open(os.path.join(OUT_DIR, "ow_tiles.2bpp"), "wb").write(ow_tiles)

    # 2. Firion overworld walking sprite (Bank 2: PRG 0x09B00, 16 tiles = 4 poses)
    firion_spr = extract_tiles(prg, 0x09B00, 16)
    open(os.path.join(OUT_DIR, "firion_ow.2bpp"), "wb").write(firion_spr)

    # 3. Overworld metatile tables (Bank 0: PRG 0x00000..0x0037F)
    #    TL/TR/BL/BR (4 x 128B), Attr (128B, masked to 0..3), Prop0 (128B), Prop1 (128B)
    ow_meta_tl = prg[0x0100:0x0180]
    ow_meta_tr = prg[0x0180:0x0200]
    ow_meta_bl = prg[0x0200:0x0280]
    ow_meta_br = prg[0x0280:0x0300]
    ow_meta_attr = bytes(b & 0x03 for b in prg[0x0300:0x0380])
    ow_meta_prop0 = bytes(prg[i * 2] for i in range(128))
    ow_meta_prop1 = bytes(prg[i * 2 + 1] for i in range(128))

    open(os.path.join(OUT_DIR, "ow_meta_tl.bin"), "wb").write(ow_meta_tl)
    open(os.path.join(OUT_DIR, "ow_meta_tr.bin"), "wb").write(ow_meta_tr)
    open(os.path.join(OUT_DIR, "ow_meta_bl.bin"), "wb").write(ow_meta_bl)
    open(os.path.join(OUT_DIR, "ow_meta_br.bin"), "wb").write(ow_meta_br)
    open(os.path.join(OUT_DIR, "ow_meta_attr.bin"), "wb").write(ow_meta_attr)
    open(os.path.join(OUT_DIR, "ow_meta_prop0.bin"), "wb").write(ow_meta_prop0)
    open(os.path.join(OUT_DIR, "ow_meta_prop1.bin"), "wb").write(ow_meta_prop1)

    # 4. Decompressed 256x256 Overworld Map split into 4 x 16 KB banks (rows 0-63, 64-127, 128-191, 192-255)
    ow_map = decode_overworld_map(prg)
    for q in range(4):
        open(os.path.join(OUT_DIR, f"ow_map_q{q}.bin"), "wb").write(ow_map[q * 16384 : (q + 1) * 16384])

    print(f"Extracted M0/M1/M2 assets to {OUT_DIR}:")
    print(f"  ow_tiles.2bpp    : {len(ow_tiles)} bytes (256 tiles)")
    print(f"  firion_ow.2bpp   : {len(firion_spr)} bytes (16 tiles)")
    print(f"  ow_map_q0..q3    : 4 x 16384 bytes (256x256 overworld)")


if __name__ == "__main__":
    main()
