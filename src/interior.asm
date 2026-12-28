; Final Fantasy II GBC - Data-Driven 1:1 NES Interior Map Engine (Bank 16)
; Loads ANY of FF2's 128 real NES interior maps (160 RLE rooms across GBC Banks 14 & 15)
; into CGB WRAM Bank 2:
;   $D000-$D3FF : Expanded 32x32 metatile grid (1,024 B, with $39..$3F tagged)
;   $D400-$D4FF : Raw decompressed 16x16 super-metatile room (256 B, NES $7400)
;   $D500-$D5FF : Active 128 x 2B prop0/prop1 table (256 B, NES $0400)
;   $D600-$D60F : Active 16-byte Map Header (NES $0780)
;   $D610-$D68F : Active 128-entry CGB attribute table (BGPAL 1..4)
;   $D700-$D8FF : Active 128-entry TL/TR/BL/BR metatile tables (512 B)
; Composites authentic 110-tile Bank 3 CHR at runtime (NES Bank 15 $E528) from GBC Bank 17
; and converts real NES Bank 0 $8E00/$8E80/$8F00 palettes to CGB RGB555.

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "NESInteriorEngine", ROMX, BANK[16]

; ---------------------------------------------------------------------------
; Fixed Palettes (BGPAL 0 = FF2 Blue Window, BGPAL 4 = NES BG Pal 3, OBJPAL 0 = Firion)
; ---------------------------------------------------------------------------
IntWinPal0:
    RGB555  0,  0,  0
    RGB555 16, 20, 26
    RGB555  0,  4, 20
    RGB555 31, 31, 31

IntFixedPal4:
    ; NES BG Pal 3 ($0F, $00, $02, $30)
    RGB555  0,  0,  0
    RGB555 10, 10, 10
    RGB555  1,  2, 18
    RGB555 29, 29, 29

IntOBJPalettes:
    ; OBJ Pal 0: Firion (crimson)
    RGB555  0,  0,  0
    RGB555  2,  2,  4
    RGB555 28,  5,  5
    RGB555 31, 26, 20
    ; OBJ Pal 1: Princess Hilda / Minwu (white & gold)
    RGB555  0,  0,  0
    RGB555  4,  2,  8
    RGB555 28, 22,  8
    RGB555 31, 31, 31
    ; OBJ Pal 2: Rebel Guard / Townsperson (steel blue)
    RGB555  0,  0,  0
    RGB555  2,  2,  6
    RGB555  6, 14, 28
    RGB555 31, 26, 20

; ---------------------------------------------------------------------------
; InteriorInit - decompresses wIntMapId -> WRAM2, expands 32x32, composites CHR & palettes
; ---------------------------------------------------------------------------
InteriorInit::
    call WaitVBlankPoll
    xor a
    ldh [rLCDC], a

    ; Look up per-map Bank 0 tables ($B000, $B200, $B300)
    ; Ensure Altair ($05) always has a valid Overworld return coordinate (91, 118)
    ld a, [wIntMapId]
    cp $05
    jr nz, .notAltairInit
    ld a, [wP5OwRetX]
    or a
    jr nz, .notAltairInit
    ld a, 91
    ld [wP5OwRetX], a
    ld a, 118
    ld [wP5OwRetY], a
.notAltairInit:
    ld a, [wIntMapId]
    ld c, a
    ld b, 0
    ld hl, IntMapB0
    add hl, bc
    ld a, [hl]
    ld [wIntWFlags], a

    ld hl, IntMapB2
    add hl, bc
    ld a, [hl]
    ld [wIntRoomByte], a

    ld hl, IntMapB3
    add hl, bc
    ld a, [hl]
    ld [wIntTFlags], a

    ; 1. Decompress 16x16 raw super-metatiles into WRAM2 $D400-$D4FF
    ld a, [wIntRoomByte]
    call DecompressNESRoomToWRAM2

    ; 2. Load Map Header, Props ($8B00 + hdr[6] override), Metatiles, and Attrs into WRAM2
    call LoadActiveInteriorTables

    ; 3. Expand 16x16 super-metatiles ($D400) -> 32x32 metatiles ($D000) & tag $39..$3F warps
    call ExpandSuperMetatiles32x32
    call TagSpecialTiles32x32

    ; Reset movement & window state (respect wIntForceDir when exiting a building)
    ld a, [wIntForceDir]
    or a
    jr nz, .useForceDir
    ld a, DIR_UP
    jr .setInitDir
.useForceDir:
    dec a ; wIntForceDir stores (dir + 1) so DIR_DOWN (0) is encoded as 1!
    ld b, a
    xor a
    ld [wIntForceDir], a
    ld a, b
.setInitDir:
    ld [wPlayerDir], a
    xor a
    ld [wStepTimer], a
    ld [wStepDX], a
    ld [wStepDY], a
    ld [wStripCount], a
    ld a, [wJoypadHeld]
    and $F0
    jr z, .noIntWaitPad
    ld a, 1
.noIntWaitPad:
    ld [wIntWaitPadRelease], a ; Require D-pad release only if held across door warp
    ld a, 144
    ld [wWinY], a
    ldh [rWY], a

    ld hl, wOAMBuffer
    ld bc, 160
    call MemClear

    ; 4. Load real NES interior BG palettes (BGPAL 0..4) and OBJ palettes (0..2)
    call LoadNESInteriorPalettes
    ld hl, IntOBJPalettes
    ld b, 24
    xor a
    call LoadOBJPalettes

    ; 5. Load Menu Font ($8000) + Runtime 4-Slice Bank 3 CHR ($8800) + Firion Sprite (VBK1)
    call LoadNESInteriorCHR

    ; 6. Compute clamped 32x32 camera & render initial viewport to _SCRN0
    call ComputeInteriorCamera
    call RenderInteriorViewport

    ld a, [wIntCamX]
    swap a
    and $F0
    ld [wScrollX], a
    ldh [rSCX], a
    ld a, [wIntCamY]
    swap a
    and $F0
    ld [wScrollY], a
    ldh [rSCY], a
    call UpdateInteriorSprite

    ld a, LCDCF_ON | LCDCF_BG8000 | LCDCF_BG9800 | LCDCF_OBJ8 | LCDCF_OBJON | LCDCF_BGON
    ldh [rLCDC], a

    ; Play per-map NES music using existing BGM_* constants in src/audio.asm
    ; Verified map IDs from docs/PROGRESSION.md:
    ;   $5E (Rebel HQ), $40 (Kashuan Keep)  -> BGM_CASTLE (10, Track 7)
    ;   $2F (Semitt Falls), $32 (Snow Cav.) -> BGM_CAVE   (11, Track 14)
    ;   $E0 (Pandaemonium)                  -> BGM_PANDA  (12, Track 19)
    ld a, [wIntMapId]
    cp $5E
    jr z, .playCastle
    cp $40
    jr z, .playCastle
    cp $2F
    jr z, .playCave
    cp $32
    jr z, .playCave
    cp $E0
    jr z, .playPanda
    ld a, [wIntTFlags]
    bit 0, a
    ld a, BGM_TOWN
    jr z, .playM
    ld a, BGM_DUNGEON
    jr .playM
.playCastle:
    ld a, BGM_CASTLE
    jr .playM
.playCave:
    ld a, BGM_CAVE
    jr .playM
.playPanda:
    ld a, BGM_PANDA
.playM:
    jp PlayBGM

; ---------------------------------------------------------------------------
; LoadActiveInteriorTables - copies Header, Props, Metatiles, Attrs into WRAM2
; ---------------------------------------------------------------------------
LoadActiveInteriorTables:
    ; Header: IntHeaders + (wIntMapId & $7F) * 16 -> WRAM2 $D600 (16 B)
    ld a, [wIntMapId]
    and $7F
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, IntHeaders
    add hl, de
    ld de, $D600
    ld bc, 16
    call CopyToWRAM2

    ; Base Properties: IntProps (256 B) -> WRAM2 $D500
    ld hl, IntProps
    ld de, $D500
    ld bc, 256
    call CopyToWRAM2

    ; Exact NES Bank 0 $9F06 override: hdr[6] -> prop1 of tile $26 ($D54D) & tile $37 ($D56F)
    ld hl, $D606
    call ReadWRAM2HL
    ld hl, $D54D
    call WriteWRAM2HL
    ld hl, $D56F
    call WriteWRAM2HL

    ; Lower-64 Metatiles (Town if tflags bit 0 == 0, else Cave) -> $D700/$D780/$D800/$D880
    ld a, [wIntTFlags]
    bit 0, a
    jr nz, .metaCave
    ld hl, IntMetaTown
    jr .copyMetaLo
.metaCave:
    ld hl, IntMetaCave
.copyMetaLo:
    ; TL (0..63) -> $D700
    push hl
    ld de, $D700
    ld bc, 64
    call CopyToWRAM2
    pop hl
    ld bc, 64
    add hl, bc
    ; TR (0..63) -> $D780
    push hl
    ld de, $D780
    ld bc, 64
    call CopyToWRAM2
    pop hl
    ld bc, 64
    add hl, bc
    ; BL (0..63) -> $D800
    push hl
    ld de, $D800
    ld bc, 64
    call CopyToWRAM2
    pop hl
    ld bc, 64
    add hl, bc
    ; BR (0..63) -> $D880
    ld de, $D880
    ld bc, 64
    call CopyToWRAM2

    ; Upper-64 Shared Metatiles (IntMetaHi) -> $D740/$D7C0/$D840/$D8C0
    ld hl, IntMetaHi
    ld de, $D740
    ld bc, 64
    call CopyToWRAM2
    ld hl, IntMetaHi + 64
    ld de, $D7C0
    ld bc, 64
    call CopyToWRAM2
    ld hl, IntMetaHi + 128
    ld de, $D840
    ld bc, 64
    call CopyToWRAM2
    ld hl, IntMetaHi + 192
    ld de, $D8C0
    ld bc, 64
    call CopyToWRAM2

    ; Attributes: lower-64 (Town or Cave) -> $D610, upper-64 -> $D650
    ld a, [wIntTFlags]
    bit 0, a
    jr nz, .attrCave
    ld hl, IntAttrTown
    jr .copyAttrLo
.attrCave:
    ld hl, IntAttrCave
.copyAttrLo:
    ld de, $D610
    ld bc, 64
    call CopyToWRAM2
    ld hl, IntAttrHi
    ld de, $D650
    ld bc, 64
    call CopyToWRAM2

    ; Exact NES Bank 0 $9F0F water attribute override -> attr[$16] & attr[$38]
    ld a, [wIntWFlags]
    rlca
    rlca
    rlca
    and $07
    ld hl, IntWaterAttr
    add l
    ld l, a
    jr nc, .waNc
    inc h
.waNc:
    ld a, [hl]
    ld hl, $D610 + $16
    call WriteWRAM2HL
    ld hl, $D610 + $38
    call WriteWRAM2HL
    ret

; ---------------------------------------------------------------------------
; ExpandSuperMetatiles32x32 - expands WRAM2 $D400 (16x16) -> $D000 (32x32)
; ---------------------------------------------------------------------------
ExpandSuperMetatiles32x32:
    xor a
    ld [wIntExpIdx], a ; 0..255 super-metatile index
.loop:
    ; Read super-metatile ID from WRAM2 $D400 + idx
    ld a, [wIntExpIdx]
    ld l, a
    ld h, $D4
    call ReadWRAM2HL
    and $7F
    ld [wIntTmpSM], a

    ; Compute destination top-left address in WRAM2 $D000..$D3FF:
    ; sy = idx >> 4 (0..15), sx = idx & $0F (0..15)
    ; offset = (sy * 64) + (sx * 2) = ((idx & $F0) << 2) + ((idx & $0F) << 1)
    ld a, [wIntExpIdx]
    and $F0
    ld l, a
    ld h, 0
    add hl, hl ; << 1
    add hl, hl ; << 2 -> sy * 64
    ld a, [wIntExpIdx]
    and $0F
    add a      ; sx * 2
    add l
    ld l, a
    ld a, h
    add $D0
    ld h, a    ; HL = dest TL in WRAM2
    ld d, h
    ld e, l    ; DE = dest TL

    ; Select Super-Metatile table base (IntSuperHi if sm >= 64, else Town/Cave)
    ld a, [wIntTmpSM]
    cp 64
    jr c, .smLo
    sub 64
    ld c, a
    ld b, 0
    ld hl, IntSuperHi
    jr .smWrite
.smLo:
    ld c, a
    ld b, 0
    ld a, [wIntTFlags]
    bit 0, a
    jr nz, .smCave
    ld hl, IntSuperTown
    jr .smWrite
.smCave:
    ld hl, IntSuperCave
.smWrite:
    add hl, bc ; HL = &super_tl[sm]
    ; Write TL -> [DE]
    ld a, [hl]
    push hl
    ld h, d
    ld l, e
    call WriteWRAM2HL
    pop hl
    ; Write TR -> [DE + 1]
    ld bc, 64
    add hl, bc
    ld a, [hl]
    push hl
    ld h, d
    ld l, e
    inc hl
    call WriteWRAM2HL
    pop hl
    ; Write BL -> [DE + 32]
    ld bc, 64
    add hl, bc
    ld a, [hl]
    push hl
    ld h, d
    ld l, e
    ld bc, 32
    add hl, bc
    call WriteWRAM2HL
    pop hl
    ; Write BR -> [DE + 33]
    ld bc, 64
    add hl, bc
    ld a, [hl]
    ld h, d
    ld l, e
    ld bc, 33
    add hl, bc
    call WriteWRAM2HL

    ld a, [wIntExpIdx]
    inc a
    ld [wIntExpIdx], a
    jp nz, .loop
    ret

; ---------------------------------------------------------------------------
; TagSpecialTiles32x32 - exact NES Bank 0 $9DDB scan over $D000-$D3FF
; Assigns unique tile IDs ($40..$7E) to $39..$3F and writes hdr[7+hidx] to prop1!
; ---------------------------------------------------------------------------
TagSpecialTiles32x32:
    ld a, $80
    ld [wIntTagCnt + 0], a ; $39 chests -> $40..$4F
    ld a, $A0
    ld [wIntTagCnt + 1], a ; $3A doors  -> $50..$57
    ld a, $B0
    ld [wIntTagCnt + 2], a ; $3B doors2 -> $58..$5F
    ld a, $C0
    ld [wIntTagCnt + 3], a ; $3C stairs -> $60..$67
    ld a, $D0
    ld [wIntTagCnt + 4], a ; $3D stairs -> $68..$6F
    ld a, $E0
    ld [wIntTagCnt + 5], a ; $3E stairs -> $70..$77
    ld a, $F0
    ld [wIntTagCnt + 6], a ; $3F stairs -> $78..$7F
    xor a
    ld [wIntTagHIdx], a

    ld hl, $D000
.scan:
    call ReadWRAM2HL
    cp $39
    jr c, .next
    cp $40
    jr nc, .next

    ; Special tile ($39..$3F) found!
    sub $39
    ld c, a ; kind = 0..6

    ; Read next header warp byte: dest = WRAM2[$D607 + wIntTagHIdx]
    push hl
    ld a, [wIntTagHIdx]
    ld b, a
    inc a
    ld [wIntTagHIdx], a
    ld a, $07
    add b
    ld l, a
    ld h, $D6
    call ReadWRAM2HL
    ld d, a ; D = dest map ID

    ; Fetch & advance counter for this kind (by 2)
    ld hl, wIntTagCnt
    ld a, l
    add c
    ld l, a
    jr nc, .cNc
    inc h
.cNc:
    ld e, [hl] ; E = prop byte index ($80, $A0, ...)
    ld a, e
    add 2
    ld [hl], a

    ; Write dest into WRAM2[$D500 + E + 1] (prop1 of tagged tile!)
    ld a, e
    inc a
    ld l, a
    ld h, $D5
    ld a, d
    call WriteWRAM2HL

    ; New tile ID = E >> 1; write back to WRAM2[grid HL]
    pop hl
    ld a, e
    srl a
    call WriteWRAM2HL

.next:
    inc hl
    ld a, h
    cp $D4
    jr nz, .scan
    ret

; ---------------------------------------------------------------------------
; LoadNESInteriorPalettes - builds BGPAL 0..4 from real NES Bank 0 $8E00/$8E80/$8F00
; ---------------------------------------------------------------------------
LoadNESInteriorPalettes:
    ; Copy BGPAL 0 (FF2 Blue Window) -> wIntPalBuf[0..7]
    ld hl, IntWinPal0
    ld de, wIntPalBuf
    ld bc, 8
    call MemCopy

    ; Build BGPAL 1..3 from hdr[1..3] (WRAM2 $D601..$D603)
    ld b, 0 ; pal index 0..2
    ld de, wIntPalBuf + 8
.palLp:
    push bc
    ; Color 0 = black ($0000)
    xor a
    ld [de], a
    inc de
    ld [de], a
    inc de

    ; Read palette idx from WRAM2[$D601 + B]
    ld a, b
    inc a
    ld l, a
    ld h, $D6
    call ReadWRAM2HL
    and $7F
    ld [wIntTmpPalIdx], a

    ; Color 1 = NesPalRGB555[IntPalC1[idx]]
    ld hl, IntPalC1
    call .appendNesColor
    ; Color 2 = NesPalRGB555[IntPalC2[idx]]
    ld hl, IntPalC2
    call .appendNesColor
    ; Color 3 = NesPalRGB555[IntPalC3[idx]]
    ld hl, IntPalC3
    call .appendNesColor

    pop bc
    inc b
    ld a, b
    cp 3
    jr nz, .palLp

    ; Copy BGPAL 4 (Fixed NES BG Pal 3) -> wIntPalBuf[32..39]
    ld hl, IntFixedPal4
    ld de, wIntPalBuf + 32
    ld bc, 8
    call MemCopy

    ; Upload all 5 BG palettes (40 bytes) to CGB hardware
    ld hl, wIntPalBuf
    ld b, 40
    xor a
    jp LoadBGPalettes

.appendNesColor:
    ld a, [wIntTmpPalIdx]
    add l
    ld l, a
    jr nc, .acNc1
    inc h
.acNc1:
    ld a, [hl] ; NES color index 0..63
    add a      ; *2 bytes per RGB555
    ld hl, NesPalRGB555
    add l
    ld l, a
    jr nc, .acNc2
    inc h
.acNc2:
    ld a, [hl+]
    ld [de], a
    inc de
    ld a, [hl]
    ld [de], a
    inc de
    ret

; ---------------------------------------------------------------------------
; LoadNESInteriorCHR - runtime exact NES Bank 15 $E528 4-slice compositor
; ---------------------------------------------------------------------------
LoadNESInteriorCHR:
    ; VRAM Bank 0: Menu Font ($8000)
    xor a
    ldh [rVBK], a
    ld a, BANK(MenuFontTiles)
    ld hl, MenuFontTiles
    ld de, _VRAM8000
    ld bc, MenuFontTilesEnd - MenuFontTiles
    call CopyFromBankToVRAM

    ; Slice 1 (2 tiles = $0020 B -> $8800): Bank 17 $4000 + $1EC0 + (wIntWFlags & $E0)
    ld a, [wIntWFlags]
    and $E0
    ld l, a
    ld h, 0
    ld de, $4000 + $1EC0
    add hl, de
    ld a, BANK(NESInteriorBank3CHR)
    ld de, _VRAM8800
    ld bc, $0020
    call CopyFromBankToVRAM

    ; Slice 2 (36 tiles = $0240 B -> $8820): Bank 17 $4000 + ($0240 if tflags&1 else 0)
    ld a, [wIntTFlags]
    bit 0, a
    ld hl, $4000
    jr z, .s2Town
    ld hl, $4000 + $0240
.s2Town:
    ld a, BANK(NESInteriorBank3CHR)
    ld de, _VRAM8800 + $0020
    ld bc, $0240
    call CopyFromBankToVRAM

    ; Slice 3 (12 tiles = $00C0 B -> $8A60): Bank 17 $4480 + IntChrS3Tbl[(tflags>>1)&$0F]*16
    ld a, [wIntTFlags]
    srl a
    and $0F
    ld hl, IntChrS3Tbl
    add l
    ld l, a
    jr nc, .s3Nc
    inc h
.s3Nc:
    ld l, [hl]
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl ; *16
    ld de, $4000 + $0480
    add hl, de
    ld a, BANK(NESInteriorBank3CHR)
    ld de, _VRAM8800 + $0260
    ld bc, $00C0
    call CopyFromBankToVRAM

    ; Slice 4 (60 tiles = $03C0 B -> $8B20): Bank 17 $4C00 + IntChrS4Tbl[(tflags>>5)&7]*16
    ld a, [wIntTFlags]
    rlca
    rlca
    rlca
    and $07
    ld hl, IntChrS4Tbl
    add l
    ld l, a
    jr nc, .s4Nc
    inc h
.s4Nc:
    ld l, [hl]
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl ; *16
    ld de, $4000 + $0C00
    add hl, de
    ld a, BANK(NESInteriorBank3CHR)
    ld de, _VRAM8800 + $0320
    ld bc, $03C0
    call CopyFromBankToVRAM

    ; VRAM Bank 1: Firion walking sprite ($00..$0F) + NPC sprites ($10..$1C)
    ld a, 1
    ldh [rVBK], a
    ld a, BANK(FirionOwTiles)
    ld hl, FirionOwTiles
    ld de, _VRAM8000
    ld bc, FirionOwTilesEnd - FirionOwTiles
    call CopyFromBankToVRAM
    ld a, BANK(NpcSpriteTiles)
    ld hl, NpcSpriteTiles
    ld de, _VRAM8000 + $0100
    ld bc, NpcSpriteTilesEnd - NpcSpriteTiles
    call CopyFromBankToVRAM
    xor a
    ldh [rVBK], a
    ret

; ---------------------------------------------------------------------------
; CalcClampedCamX / CalcClampedCamY - maps player coord A -> clamped camera
; ---------------------------------------------------------------------------
CalcClampedCamX:
    cp 4
    jr nc, .xMinOk
    xor a
    ret
.xMinOk:
    sub 4
    cp 23
    ret c
    ld a, 22
    ret

CalcClampedCamY:
    cp 4
    jr nc, .yMinOk
    xor a
    ret
.yMinOk:
    sub 4
    cp 24
    ret c
    ld a, 23
    ret

; ---------------------------------------------------------------------------
; ComputeInteriorCamera - clamps camera to [0..22] x [0..23] around (wIntX, wIntY)
; ---------------------------------------------------------------------------
ComputeInteriorCamera:
    ld a, [wIntX]
    call CalcClampedCamX
    ld [wIntCamX], a

    ld a, [wIntY]
    call CalcClampedCamY
    ld [wIntCamY], a
    ret

; ---------------------------------------------------------------------------
; RenderInteriorViewport - renders 12x11 metatiles around (wIntCamX, wIntCamY)
; LCD is OFF during InteriorInit so direct VRAM writes are 100% safe.
; ---------------------------------------------------------------------------
RenderInteriorViewport:
    ld a, [wIntCamY]
    ld [wIntDrawY], a
    ld b, 11 ; 11 rows (covers 9 visible + 2 margin)
.rowLp:
    push bc
    ld a, [wIntDrawY]
    cp 32
    jr nc, .skipRow
    ld a, [wIntCamX]
    ld [wIntDrawX], a
    ld c, 12 ; 12 cols (covers 10 visible + 2 margin)
.colLp:
    push bc
    ld a, [wIntDrawX]
    cp 32
    jr nc, .skipCol
    call DrawInteriorMetatileDirect
.skipCol:
    ld a, [wIntDrawX]
    inc a
    ld [wIntDrawX], a
    pop bc
    dec c
    jr nz, .colLp
.skipRow:
    ld a, [wIntDrawY]
    inc a
    ld [wIntDrawY], a
    pop bc
    dec b
    jr nz, .rowLp
    ret

; Draws metatile at (wIntDrawX, wIntDrawY) directly to _SCRN0 at ((x&15)*2, (y&15)*2)
DrawInteriorMetatileDirect:
    ; Read metatile ID from WRAM2 $D000 + y*32 + x
    ld a, [wIntDrawY]
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl ; y * 32
    ld a, [wIntDrawX]
    add l
    ld l, a
    ld a, h
    add $D0
    ld h, a
    call ReadWRAM2HL
    and $7F
    ld [wIntTmpMeta], a

    ; Compute _SCRN0 addr DE = $9800 + ((y & 15) * 64) + ((x & 15) * 2)
    ld a, [wIntDrawY]
    and $0F
    ld d, a
    srl d
    srl d
    ld a, d
    add $98
    ld d, a
    ld a, [wIntDrawY]
    and $03
    rrca
    rrca
    ld e, a
    ld a, [wIntDrawX]
    and $0F
    add a
    or e
    ld e, a

    ; Read TL, TR, BL, BR from WRAM2 $D700/$D780/$D800/$D880 and write to VBK 0
    xor a
    ldh [rVBK], a
    ld a, [wIntTmpMeta]
    ld l, a
    ld h, $D7
    call ReadWRAM2HL
    ld [de], a ; TL

    ld a, [wIntTmpMeta]
    add $80
    ld l, a
    ld h, $D7
    call ReadWRAM2HL
    inc de
    ld [de], a ; TR

    ld a, [wIntTmpMeta]
    ld l, a
    ld h, $D8
    call ReadWRAM2HL
    ld hl, 31
    add hl, de
    ld d, h
    ld e, l
    ld [de], a ; BL

    ld a, [wIntTmpMeta]
    add $80
    ld l, a
    ld h, $D8
    call ReadWRAM2HL
    inc de
    ld [de], a ; BR

    ; Rewind DE to TL (-33) and write CGB attr from WRAM2[$D610 + meta] to VBK 1
    ld hl, -33
    add hl, de
    ld d, h
    ld e, l
    ld a, [wIntTmpMeta]
    add $10
    ld l, a
    ld h, $D6
    call ReadWRAM2HL
    ld b, a
    ld a, 1
    ldh [rVBK], a
    ld a, b
    ld [de], a
    inc de
    ld [de], a
    ld hl, 31
    add hl, de
    ld [hl+], a
    ld [hl], a
    xor a
    ldh [rVBK], a
    ret

; ---------------------------------------------------------------------------
; QueueInteriorStrip - queues 1 row (C=0) or 1 col (C=1) into wStripQueue
; ---------------------------------------------------------------------------
QueueInteriorCol:
    ; Input: A = map column X (0..31)
    cp 32
    ret nc
    ld [wIntDrawX], a
    ld a, [wIntCamY]
    ld [wIntDrawY], a
    ld de, wStripQueue
    xor a
    ld [wStripCount], a
    ld b, 11 ; 11 metatiles tall (covers 9 visible + 2 margin, zero stale wrap!)
.lp:
    push bc
    ld a, [wIntDrawY]
    cp 32
    jr nc, .skip
    call AppendInteriorStripEntry
.skip:
    ld a, [wIntDrawY]
    inc a
    ld [wIntDrawY], a
    pop bc
    dec b
    jr nz, .lp
    ret

QueueInteriorRow:
    ; Input: A = map row Y (0..31)
    cp 32
    ret nc
    ld [wIntDrawY], a
    ld a, [wIntCamX]
    ld [wIntDrawX], a
    ld de, wStripQueue
    xor a
    ld [wStripCount], a
    ld b, 11 ; 11 metatiles wide
.lp:
    push bc
    ld a, [wIntDrawX]
    cp 32
    jr nc, .skip
    call AppendInteriorStripEntry
.skip:
    ld a, [wIntDrawX]
    inc a
    ld [wIntDrawX], a
    pop bc
    dec b
    jr nz, .lp
    ret

; Appends 7-byte strip entry at [DE] for (wIntDrawX, wIntDrawY), advances DE & wStripCount
AppendInteriorStripEntry:
    ; Read metatile ID from WRAM2 $D000 + y*32 + x
    ld a, [wIntDrawY]
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld a, [wIntDrawX]
    add l
    ld l, a
    ld a, h
    add $D0
    ld h, a
    call ReadWRAM2HL
    and $7F
    ld [wIntTmpMeta], a

    ; Compute _SCRN0 addr BC = $9800 + ((y&15)*64) + ((x&15)*2)
    ld a, [wIntDrawY]
    and $0F
    ld b, a
    srl b
    srl b
    ld a, b
    add $98
    ld b, a
    ld a, [wIntDrawY]
    and $03
    rrca
    rrca
    ld c, a
    ld a, [wIntDrawX]
    and $0F
    add a
    or c
    ld c, a

    ; Write little-endian VRAM addr
    ld a, c
    ld [de], a
    inc de
    ld a, b
    ld [de], a
    inc de

    ; TL, TR, BL, BR
    ld a, [wIntTmpMeta]
    ld l, a
    ld h, $D7
    call ReadWRAM2HL
    ld [de], a
    inc de

    ld a, [wIntTmpMeta]
    add $80
    ld l, a
    ld h, $D7
    call ReadWRAM2HL
    ld [de], a
    inc de

    ld a, [wIntTmpMeta]
    ld l, a
    ld h, $D8
    call ReadWRAM2HL
    ld [de], a
    inc de

    ld a, [wIntTmpMeta]
    add $80
    ld l, a
    ld h, $D8
    call ReadWRAM2HL
    ld [de], a
    inc de

    ; CGB attr
    ld a, [wIntTmpMeta]
    add $10
    ld l, a
    ld h, $D6
    call ReadWRAM2HL
    ld [de], a
    inc de

    ld a, [wStripCount]
    inc a
    ld [wStripCount], a
    ret

; ---------------------------------------------------------------------------
; InteriorUpdate - smooth 32x32 walking + authentic Bank 0 $8B00 collision & warps
; ---------------------------------------------------------------------------
InteriorUpdate::
    ; If P2 Dialogue window is open, clip NPCs overlapping Window & delegate to Bank 18
    ld a, [wP2DlgMode]
    or a
    jr z, .notInDlg
    call DrawInteriorNPCs
    call P2DialogueUpdate
    ret
.notInDlg:
    ld a, [wStepTimer]
    or a
    jp z, .checkInput

    dec a
    ld [wStepTimer], a
    or a
    jr nz, .midStep

    ; Finish step: commit new (wIntX, wIntY) & stream newly entered camera edge
    ld a, [wIntCamX]
    ld [wIntOldCamX], a
    ld a, [wIntCamY]
    ld [wIntOldCamY], a

    ld a, [wStepDX]
    ld b, a
    ld a, [wIntX]
    add b
    ld [wIntX], a

    ld a, [wStepDY]
    ld b, a
    ld a, [wIntY]
    add b
    ld [wIntY], a

    xor a
    ld [wStepDX], a
    ld [wStepDY], a
    ; Alternate walk foot parity on every completed town/interior step
    ld a, [wWalkAnimStep]
    xor 1
    ld [wWalkAnimStep], a

    call ComputeInteriorCamera

.camDone:
    ld a, [wIntCamX]
    swap a
    and $F0
    ld [wScrollX], a
    ld a, [wIntCamY]
    swap a
    and $F0
    ld [wScrollY], a
    jp UpdateInteriorSprite

.midStep:
    ; Smoothly interpolate scroll & sprite during the 8-frame step
    call UpdateInteriorScrollAndSpriteMidStep
    ret

.checkInput:
    ; Keep interior NPCs animated on NES 16-frame cadence even while player stands idle
    call DrawInteriorNPCs
    ; Release mode: START opens Party Menu (B closes menus only; A NEVER opens menu!)
    ; Debug mode: B also opens Party Menu for legacy tests
    ld a, [wDebugMode]
    or a
    jr nz, .dbgMenuBtn
    ld a, [wJoypadPressed]
    and PADF_START
    jr z, .chkA
    jr .openIntMenu
.dbgMenuBtn:
    ld a, [wJoypadPressed]
    bit 1, a
    jr z, .chkA
.openIntMenu:
    ld a, STATE_INTERIOR
    ld [wMenuReturnState], a
    ld a, STATE_MENU
    ld [wGameState], a
    ld a, 1
    ld [wMenuNeedInit], a
    ret
.chkA:
    ; Check A button to talk to facing NPC or interact with Shop/Inn counter
    ld a, [wJoypadPressed]
    bit 0, a
    jr z, .chkDpad
    call TryInteractInteriorNPC
    ld a, [wP2DlgMode]
    or a
    ret nz
    call TryInteractInteriorShop
    ld a, [wGameState]
    cp STATE_SHOP
    ret z
.chkDpad:
    ld a, [wIntWaitPadRelease]
    or a
    jr z, .intPadReady
    ld a, [wJoypadHeld]
    and $F0
    jp nz, UpdateInteriorSprite
    xor a
    ld [wIntWaitPadRelease], a
.intPadReady:
    ld a, [wJoypadHeld]
    bit 6, a ; Up
    jr nz, .tryUp
    bit 7, a ; Down
    jr nz, .tryDown
    bit 5, a ; Left
    jr nz, .tryLeft
    bit 4, a ; Right
    jr nz, .tryRight
    jp UpdateInteriorSprite

.tryUp:
    ld a, DIR_UP
    ld [wPlayerDir], a
    ld b, 0
    ld c, -1
    jr .tryMove
.tryDown:
    ld a, DIR_DOWN
    ld [wPlayerDir], a
    ld b, 0
    ld c, 1
    jr .tryMove
.tryLeft:
    ld a, DIR_LEFT
    ld [wPlayerDir], a
    ld b, -1
    ld c, 0
    jr .tryMove
.tryRight:
    ld a, DIR_RIGHT
    ld [wPlayerDir], a
    ld b, 1
    ld c, 0

.tryMove:
    ; Compute target (D = X + B, E = Y + C)
    ld a, [wIntX]
    add b
    cp 32
    jr nc, .chkEdgeExit ; out of bounds -> exit outdoor town to Overworld!
    ld d, a

    ld a, [wIntY]
    add c
    cp 32
    jr nc, .chkEdgeExit ; out of bounds -> exit outdoor town to Overworld!
    ld e, a
    jr .readTargetTile

.chkEdgeExit:
    ; Outdoor town maps (tflags bit 0 == 0) entered from Overworld exit at 32x32 map edge!
    ld a, [wIntTFlags]
    bit 0, a
    jp nz, UpdateInteriorSprite
    ld a, [wP5OwRetX]
    or a
    jp z, UpdateInteriorSprite
    ld e, 0
    jp .doExitToOverworld

.readTargetTile:

    ; Look up target metatile in WRAM2 $D000 + E*32 + D
    push bc
    ld l, e
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl ; E * 32
    ld a, l
    add d
    ld l, a
    ld a, h
    add $D0
    ld h, a
    call ReadWRAM2HL
    and $7F

    ; Read prop0 = WRAM2[$D500 + tile*2], prop1 = WRAM2[$D501 + tile*2]
    add a
    ld l, a
    ld h, $D5
    call ReadWRAM2HL
    ld d, a ; D = prop0
    inc hl
    call ReadWRAM2HL
    ld e, a ; E = prop1
    pop bc

    ; Case 1: prop0 == $C0 -> Exit to Overworld at (OwExitX[prop1], OwExitY[prop1])!
    ld a, d
    cp $C0
    jp z, .doExitToOverworld

    ; Case 2: (prop0 & $A0) != 0 -> Door ($21/$31) or Stair ($81) Warp to map prop1!
    and $A0
    jp nz, .doInteriorWarp

    ; Case 3: Solid Wall/Tree/Building ($01), Chest ($11), or Water/Border ($40)
    ; Note: tile $36 has prop0=$46 (indoor doorway exit mat) and MUST remain walkable!
    bit 0, d
    jp nz, UpdateInteriorSprite ; BLOCKED!
    ld a, d
    cp $40
    jr nz, .notWater40
    ; On outdoor town maps entered from Overworld (wP5OwRetX != 0), tile $16 ($40)
    ; along the 2-tile outer perimeter (x<2, x>=30, y<2, y>=30) is the NES town exit!
    ld a, [wIntTFlags]
    bit 0, a
    jp nz, UpdateInteriorSprite
    ld a, [wP5OwRetX]
    or a
    jp z, UpdateInteriorSprite
    ; Check if target (wIntX+B, wIntY+C) is on the 2-tile perimeter
    ld a, [wIntX]
    add b
    cp 2
    jr c, .perimeterExit
    cp 30
    jr nc, .perimeterExit
    ld a, [wIntY]
    add c
    cp 2
    jr c, .perimeterExit
    cp 30
    jr nc, .perimeterExit
    jp UpdateInteriorSprite ; interior water/moat -> BLOCKED!
.perimeterExit:
    ld e, 0
    jp .doExitToOverworld
.notWater40:

    ; Case 3b: Check if an NPC occupies target (wIntX+B, wIntY+C)
    push bc
    ld a, [wIntX]
    add b
    ld d, a
    ld a, [wIntY]
    add c
    ld e, a
    call FindNPCAtDE
    pop bc
    jp nc, UpdateInteriorSprite ; BLOCKED by NPC!

    ; Case 4: Walkable! Start smooth 8-frame step & pre-stream incoming edge strip!
    ld a, b
    ld [wStepDX], a
    ld a, c
    ld [wStepDY], a
    ld a, 8
    ld [wStepTimer], a

    ; Pre-queue incoming column/row BEFORE it scrolls onto screen!
    ld a, [wStepDX]
    or a
    jr z, .preChkY
    ld a, [wIntX]
    ld b, a
    ld a, [wStepDX]
    add b
    call CalcClampedCamX
    ld b, a ; B = targetCamX
    ld a, [wIntCamX]
    cp b
    ret z
    jr c, .preRight
    ; Moving Left -> stream targetCamX
    ld a, b
    jp QueueInteriorCol
.preRight:
    ; Moving Right -> stream targetCamX + 9 (incoming rightmost visible col!)
    ld a, b
    add 9
    jp QueueInteriorCol
.preChkY:
    ld a, [wStepDY]
    or a
    ret z
    ld a, [wIntY]
    ld b, a
    ld a, [wStepDY]
    add b
    call CalcClampedCamY
    ld b, a ; B = targetCamY
    ld a, [wIntCamY]
    cp b
    ret z
    jr c, .preDown
    ; Moving Up -> stream targetCamY
    ld a, b
    jp QueueInteriorRow
.preDown:
    ; Moving Down -> stream targetCamY + 8 (incoming bottommost visible row!)
    ld a, b
    add 8
    jp QueueInteriorRow

.doExitToOverworld:
    ; If entered from Overworld via P5, return to exact saved (wP5OwRetX, wP5OwRetY)!
    ld a, [wP5OwRetX]
    or a
    jr z, .useOwExitTbl
    ld [wReturnX], a
    ld a, [wP5OwRetY]
    ld [wReturnY], a
    xor a
    ld [wP5OwRetX], a
    jr .finishOwExit
.useOwExitTbl:
    ; Look up authentic NES Overworld exit coordinates from Bank 0 $B4C0/$B4E0
    ld a, e
    and $1F
    ld c, a
    ld b, 0
    ld hl, OwExitX
    add hl, bc
    ld a, [hl]
    ld [wReturnX], a
    ld hl, OwExitY
    add hl, bc
    ld a, [hl]
    ld [wReturnY], a
.finishOwExit:
    ld a, SFX_CONFIRM
    call PlaySFX
    ld a, 1
    ld [wOwNeedInit], a
    ld a, STATE_OVERWORLD
    ld [wGameState], a
    ret

.doInteriorWarp:
    ; Destination Map ID = E (prop1)
    ; If dest == $00 (building exit) or dest == wIntRetMap (e.g. Rebel HQ -> Altair),
    ; return to exact saved parent town tile facing South (DIR_DOWN)!
    ld a, [wIntRetMap]
    or a
    jr z, .normalWarp
    ld a, e
    or a
    jr z, .returnToParentTown
    ld a, [wIntRetMap]
    cp e
    jr nz, .normalWarp
.returnToParentTown:
    ld a, [wIntRetMap]
    ld [wIntMapId], a
    ld a, [wIntRetX]
    ld [wIntX], a
    ld a, [wIntRetY]
    ld [wIntY], a
    xor a
    ld [wIntRetMap], a
    ld a, DIR_DOWN + 1
    ld [wIntForceDir], a
    ld a, SFX_CONFIRM
    call PlaySFX
    ld a, 1
    ld [wIntNeedInit], a
    ret

.normalWarp:
    ; Save parent town return position when entering a building from an outdoor town (tflags bit0==0)
    ld a, [wIntTFlags]
    bit 0, a
    jr nz, .doSetDest
    ld a, [wIntMapId]
    ld [wIntRetMap], a
    ld [wShopTownId], a
    ld a, [wIntX]
    ld [wIntRetX], a
    ld a, [wIntY]
    ld [wIntRetY], a
.doSetDest:
    ; Destination Spawn X = IntMapB0[dest] & $1F, Spawn Y = IntMapB1[dest]
    ld a, e
    ld [wIntMapId], a
    ld c, a
    ld b, 0
    ld hl, IntMapB0
    add hl, bc
    ld a, [hl]
    and $1F
    ld [wIntX], a
    ld hl, IntMapB1
    add hl, bc
    ld a, [hl]
    ld [wIntY], a
    ld a, SFX_CONFIRM
    call PlaySFX
    ld a, 1
    ld [wIntNeedInit], a
    ret

; ---------------------------------------------------------------------------
; UpdateInteriorScrollAndSpriteMidStep - smooth 2px/frame step interpolation
; ---------------------------------------------------------------------------
UpdateInteriorScrollAndSpriteMidStep:
    ; Progress pixels = (8 - wStepTimer) * 2
    ld a, [wStepTimer]
    ld b, a
    ld a, 8
    sub b
    add a
    ld c, a ; C = 2..14 px moved

    ; Scroll SCX by +-c IF AND ONLY IF targetCamX != wIntCamX (eliminates edge snap/desync!)
    ld a, [wIntCamX]
    swap a
    and $F0
    ld d, a ; base SCX
    ld a, [wStepDX]
    or a
    jr z, .noCamDX
    ld a, [wIntX]
    ld b, a
    ld a, [wStepDX]
    add b ; target X
    call CalcClampedCamX
    ld b, a
    ld a, [wIntCamX]
    cp b
    jr z, .noCamDX
    jr c, .scxAdd
    ld a, d
    sub c
    ld d, a
    jr .noCamDX
.scxAdd:
    ld a, d
    add c
    ld d, a
.noCamDX:
    ld a, d
    ld [wScrollX], a

    ; Scroll SCY by +-c IF AND ONLY IF targetCamY != wIntCamY
    ld a, [wIntCamY]
    swap a
    and $F0
    ld e, a ; base SCY
    ld a, [wStepDY]
    or a
    jr z, .noCamDY
    ld a, [wIntY]
    ld b, a
    ld a, [wStepDY]
    add b ; target Y
    call CalcClampedCamY
    ld b, a
    ld a, [wIntCamY]
    cp b
    jr z, .noCamDY
    jr c, .scyAdd
    ld a, e
    sub c
    ld e, a
    jr .noCamDY
.scyAdd:
    ld a, e
    add c
    ld e, a
.noCamDY:
    ld a, e
    ld [wScrollY], a

    ; Compute sprite screen pos = ((wIntX*16 + dx*c) - wScrollX) + 8
    ld a, [wIntX]
    swap a
    and $F0
    ld b, a
    ld a, [wStepDX]
    or a
    jr z, .sprXDone
    bit 7, a
    jr nz, .sprXSub
    ld a, b
    add c
    ld b, a
    jr .sprXDone
.sprXSub:
    ld a, b
    sub c
    ld b, a
.sprXDone:
    ld a, [wScrollX]
    ld d, a
    ld a, b
    sub d
    add 8
    ld d, a ; D = screen X

    ld a, [wIntY]
    swap a
    and $F0
    ld b, a
    ld a, [wStepDY]
    or a
    jr z, .sprYDone
    bit 7, a
    jr nz, .sprYSub
    ld a, b
    add c
    ld b, a
    jr .sprYDone
.sprYSub:
    ld a, b
    sub c
    ld b, a
.sprYDone:
    ld a, [wScrollY]
    ld e, a
    ld a, b
    sub e
    add 16
    ld e, a ; E = screen Y
    jp WriteFirionOAMAtDE

; ---------------------------------------------------------------------------
; UpdateInteriorSprite - places Firion 16x16 OAM sprite at grid (wIntX, wIntY)
; ---------------------------------------------------------------------------
UpdateInteriorSprite:
    ld a, [wIntX]
    ld b, a
    ld a, [wIntCamX]
    ld c, a
    ld a, b
    sub c
    swap a
    and $F0
    add 8
    ld d, a

    ld a, [wIntY]
    ld b, a
    ld a, [wIntCamY]
    ld c, a
    ld a, b
    sub c
    swap a
    and $F0
    add 16
    ld e, a

WriteFirionOAMAtDE:
    ; Unified 4-direction walk animation in Towns & Buildings (existing NES Firion $00-$0F):
    ;   Idle (wStepTimer == 0): clean neutral facing pose
    ;   Left/Right walking: wStepTimer in 2..6 -> stride ($0C..$0F), else idle ($08..$0B)
    ;   Down/Up walking: wStepTimer >= 4 -> wWalkAnimStep; wStepTimer < 4 -> wWalkAnimStep ^ 1
    ld a, [wPlayerDir]
    cp DIR_DOWN
    jr z, .dirDown
    cp DIR_UP
    jr z, .dirUp
    cp DIR_LEFT
    jr z, .dirLeft

    ; DIR_RIGHT: Left1/Left2 with XFLIP
    ld a, [wStepTimer]
    cp 2
    jr c, .rIdle
    cp 7
    jr nc, .rIdle
    ld a, $0C
    jr .rDone
.rIdle:
    ld a, $08
.rDone:
    ld c, OAMF_BANK1 | OAMF_XFLIP
    jr .drawOAM

.dirLeft:
    ld a, [wStepTimer]
    cp 2
    jr c, .lIdle
    cp 7
    jr nc, .lIdle
    ld a, $0C
    jr .lDone
.lIdle:
    ld a, $08
.lDone:
    ld c, OAMF_BANK1
    jr .drawOAM

.dirDown:
    ld b, $00
    jr .vertAnim

.dirUp:
    ld b, $04
.vertAnim:
    ld a, [wStepTimer]
    or a
    jr z, .vertNormal
    push bc
    ld b, a
    ld a, [wWalkAnimStep]
    ld c, a
    ld a, b
    cp 4
    jr nc, .vertUseC
    ld a, c
    xor 1
    ld c, a
.vertUseC:
    ld a, c
    pop bc
    or a
    jr nz, .vertFlip
.vertNormal:
    ld a, b
    ld c, OAMF_BANK1
    jr .drawOAM
.vertFlip:
    ld a, b
    ld c, OAMF_BANK1 | OAMF_XFLIP

.drawOAM:
    ld b, a
    ld hl, wOAMBuffer
    bit 5, c
    jr nz, .flipped

    ld a, e
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, b
    ld [hl+], a
    ld a, c
    ld [hl+], a

    ld a, e
    ld [hl+], a
    ld a, d
    add 8
    ld [hl+], a
    ld a, b
    inc a
    ld [hl+], a
    ld a, c
    ld [hl+], a

    ld a, e
    add 8
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, b
    add 2
    ld [hl+], a
    ld a, c
    ld [hl+], a

    ld a, e
    add 8
    ld [hl+], a
    ld a, d
    add 8
    ld [hl+], a
    ld a, b
    add 3
    ld [hl+], a
    ld a, c
    ld [hl+], a
    jp DrawInteriorNPCs

.flipped:
    ld a, e
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, b
    inc a
    ld [hl+], a
    ld a, c
    ld [hl+], a

    ld a, e
    ld [hl+], a
    ld a, d
    add 8
    ld [hl+], a
    ld a, b
    ld [hl+], a
    ld a, c
    ld [hl+], a

    ld a, e
    add 8
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ld a, b
    add 3
    ld [hl+], a
    ld a, c
    ld [hl+], a

    ld a, e
    add 8
    ld [hl+], a
    ld a, d
    add 8
    ld [hl+], a
    ld a, b
    add 2
    ld [hl+], a
    ld a, c
    ld [hl+], a
    jp DrawInteriorNPCs

; ---------------------------------------------------------------------------
; Extracted NES Bank 0 $B500-$BFFF Interior NPC Table (zero hand-wired table!)
; ---------------------------------------------------------------------------
INCLUDE "int_npcs.inc"

; FindNPCAtDE - checks if any NPC on wIntMapId is at (D, E)
; Returns Carry CLEAR and A = npc_id if found; Carry SET if not found.
FindNPCAtDE:
    ld hl, InteriorNPCTable
    ; Ensure Altair ($05) always has a valid Overworld return coordinate (91, 118)
    ld a, [wIntMapId]
    cp $05
    jr nz, .notAltairInit
    ld a, [wP5OwRetX]
    or a
    jr nz, .notAltairInit
    ld a, 91
    ld [wP5OwRetX], a
    ld a, 118
    ld [wP5OwRetY], a
.notAltairInit:
    ld a, [wIntMapId]
    ld c, a
.lp:
    ld a, [hl]
    cp $FF
    jr z, .notFound
    cp c
    jr nz, .next
    inc hl
    ld a, [hl+] ; npc X
    cp d
    jr nz, .skip4
    ld a, [hl+] ; npc Y
    cp e
    jr nz, .skip3
    ld a, [hl]  ; npc_id!
    and a       ; clear carry
    ret
.skip4:
    inc hl
.skip3:
    inc hl
    inc hl
    inc hl
    jr .lp
.next:
    ld a, l
    add 6
    ld l, a
    jr nc, .lp
    inc h
    jr .lp
.notFound:
    scf
    ret

TryInteractInteriorNPC:
    ld a, [wIntX]
    ld d, a
    ld a, [wIntY]
    ld e, a
    ld a, [wPlayerDir]
    cp DIR_UP
    jr nz, .chkDn
    dec e
    jr .doFind
.chkDn:
    cp DIR_DOWN
    jr nz, .chkLt
    inc e
    jr .doFind
.chkLt:
    cp DIR_LEFT
    jr nz, .chkRt
    dec d
    jr .doFind
.chkRt:
    inc d
.doFind:
    call FindNPCAtDE
    ret c
    cp 30
    jr nc, HandleLiveProgressionNPC
    ; Sync Rebel HQ P2 NPCs (0=Hilda, 1=Guard, 2=Minwu) with P7 story flags too!
    push af
    or a
    jr z, .syncHilda
    cp 1
    jr z, .syncGuard
    cp 2
    jr z, .syncMinwu
    jr .openP2Dlg
.syncHilda:
    ; Ensure Beat 1 (Intro) + Beat 2 (Wild Rose) recorded in P7 flags
    ld a, 1 ; EV_INTRO_BK
    call P7DispatchCmd
    ld a, 2 ; EV_HILDA_WR
    call P7DispatchCmd
    jr .openP2Dlg
.syncGuard:
    ld a, 3 ; EV_GUARD_RING (gated by Wild Rose)
    call P7DispatchCmd
    jr .openP2Dlg
.syncMinwu:
    ld a, 4 ; EV_MINWU_JOIN (gated by Scott's Ring -> unlocks KEYITEM_CANOE!)
    call P7DispatchCmd
    ld a, [wP7CmdRes0]
    or a
    jr nz, .openP2Dlg
    ld a, [wKeyItemsHi]
    or KEYITEM_CANOE_HI
    ld [wKeyItemsHi], a
.openP2Dlg:
    pop af
    jp P2DialogueOpen

; HandleLiveProgressionNPC - live joypad story/transport triggers (npc_id 30..40)
HandleLiveProgressionNPC:
    cp 30
    jp z, .ferryPaloomToPoft
    cp 31
    jp z, .cidPoftToAltair
    cp 32
    jp z, .evFynnScott
    cp 33
    jp z, .evSemittMythril
    cp 34
    jp z, .evSnowBell
    cp 35
    jp z, .evKashuanSunfire
    cp 36
    jp z, .evBafskDreadnought
    cp 37
    jp z, .evDeistWyvern
    cp 38
    jp z, .evMysidiaUltima
    cp 39
    jp z, .evCycloneEmp1
    cp 40
    jp z, .evPandaFinal
    ret

.ferryPaloomToPoft:
    ; Paloom Ferry: 32 Gil -> warps player to Poft open grass (148, 62)
    ld a, [wGil + 1]
    or a
    jr nz, .ferryPay
    ld a, [wGil]
    cp 32
    jp c, .gateRefuseSFX
.ferryPay:
    ld a, [wGil]
    sub 32
    ld [wGil], a
    jr nc, .ferryWarp
    ld a, [wGil + 1]
    dec a
    ld [wGil + 1], a
.ferryWarp:
    ld a, SFX_CONFIRM
    call PlaySFX
    ld a, 148
    ld [wReturnX], a
    ld a, 62
    ld [wReturnY], a
    ld a, STATE_OVERWORLD
    ld [wGameState], a
    ld a, 1
    ld [wOwNeedInit], a
    ret

.cidPoftToAltair:
    ; Poft Cid Airship: warps player back to Altair open grass (91, 118)
    ld a, SFX_CONFIRM
    call PlaySFX
    ld a, 91
    ld [wReturnX], a
    ld a, 118
    ld [wReturnY], a
    ld a, STATE_OVERWORLD
    ld [wGameState], a
    ld a, 1
    ld [wOwNeedInit], a
    ret

.evFynnScott:
    ld a, 3 ; EV_GUARD_RING (Gated: Wild Rose -> Scott's Ring)
    jp .runP7
.evSemittMythril:
    ; Gated by Minwu/Canoe (P7_FLAGS_LO bit 3); real NES boss battle before Mythril/Josef!
    ld hl, P7_FLAGS_LO
    call ReadWRAM3HL
    bit 3, a
    jp z, .gateRefuseSFX
    ; NES Bank 12 #15 ($0F): HP=300, ATK=40, DEF=35, HITS=3, ACC=70%, EVA=1x40%
    ld a, 15
    ld b, 33
    ld c, 2 ; Cave backdrop
    jp LaunchStoryBossBattle
.evSnowBell:
    ; Gated by Mythril (P7_FLAGS_LO bit 4); real NES boss battle before Bell/Gordon!
    ld hl, P7_FLAGS_LO
    call ReadWRAM3HL
    bit 4, a
    jp z, .gateRefuseSFX
    ; NES Bank 12 #11 ($0B): HP=450, ATK=50, DEF=60, HITS=2, ACC=75%, EVA=0x0%
    ld a, 11
    ld b, 34
    ld c, 2 ; Cave backdrop
    jp LaunchStoryBossBattle
.evKashuanSunfire:
    ; Gated by Goddess's Bell (P7_KEY_LO bit 3); real NES Red Soul (#108) boss battle before Sunfire!
    ld hl, P7_KEY_LO
    call ReadWRAM3HL
    bit 3, a
    jr z, .gateRefuseSFX
    ; NES Bank 12 #108 ($6C): HP=540, ATK=40, DEF=35, HITS=1, ACC=70%, AI=$2E, grp=43 (slot 0=1000G)
    ld a, 108
    ld b, 35
    ld c, 1 ; Dungeon/Castle backdrop
    jp LaunchStoryBossBattle
.evBafskDreadnought:
    ld a, 8 ; EV_DREAD_SPAWN
    call P7DispatchCmd
    ld a, 9 ; EV_DREAD_DESTR (Gated: Sunfire -> Leila + Ship!)
    jr .runP7
.evDeistWyvern:
    ; Gated by Ship (P7_FLAGS_HI bit 0)
    ld hl, P7_FLAGS_HI
    call ReadWRAM3HL
    bit 0, a
    jr z, .gateRefuseSFX
    ld a, 10 ; EV_DEIST_WYV (Crystal Rod + Ricard)
    jr .runP7
.evMysidiaUltima:
    ; Gated by Crystal Rod (P7_KEY_LO bit 7); sequential NES Gigas trio (#114 Fire -> #115 Ice -> #116 Thunder)
    ld hl, P7_KEY_LO
    call ReadWRAM3HL
    bit 7, a
    jp z, .gateRefuseSFX
    ld hl, P7_GIGAS_STAGE
    call ReadWRAM3HL
    cp 1
    jr z, .gigasIce
    cp 2
    jr nc, .gigasThunder
    ; Stage 0: NES Bank 12 #114 ($72) Fire Gigas: HP=1800, ATK=100, DEF=100, HITS=6, AI=$2B, grp=37 (slot 0=600G)
    ld a, 114
    jr .launchGigas
.gigasIce:
    ; Stage 1: NES Bank 12 #115 ($73) Ice Gigas: HP=2000, ATK=120, DEF=120, HITS=7, AI=$32, grp=38 (slot 0=600G)
    ld a, 115
    jr .launchGigas
.gigasThunder:
    ; Stage 2+: NES Bank 12 #116 ($74) Thunder Gigas: HP=2500, ATK=150, DEF=150, HITS=8, AI=$33, grp=39 (slot 0=800G)
    ld a, 116
.launchGigas:
    ld b, 38
    ld c, 1 ; Dungeon/Castle backdrop
    jp LaunchStoryBossBattle
.evCycloneEmp1:
    ; Gated by Airship (P7_WORLD_FLAGS bit 2); real NES Emperor 1 battle before Fynn/Leon!
    ld hl, P7_WORLD_FLAGS
    call ReadWRAM3HL
    bit 2, a
    jr z, .gateRefuseSFX
    ; NES Bank 12 #126 ($7E): HP=7000, MP=540, ATK=150, DEF=180, HITS=8, ACC=100%, AI=$38
    ld a, 126
    ld b, 39
    ld c, 1 ; Dungeon/Castle backdrop
    jp LaunchStoryBossBattle
.evPandaFinal:
    ; Gated by Cyclone cleared (P7_FLAGS_HI bit 3); real NES Emperor Final battle before Ending!
    ld hl, P7_FLAGS_HI
    call ReadWRAM3HL
    bit 3, a
    jr z, .gateRefuseSFX
    ; NES Bank 12 #127 ($7F): HP=10000, MP=540, ATK=180, DEF=210, HITS=8, ACC=100%, AI=$39
    ld a, 127
    ld b, 40
    ld c, 5 ; Pandaemonium backdrop
    jp LaunchStoryBossBattle

.runP7:
    call P7DispatchCmd
    ld a, [wP7CmdRes0]
    or a
    jr nz, .gateRefuseSFX
    ld a, SFX_CONFIRM
    jp PlaySFX
.gateRefuseSFX:
    ld a, SFX_CANCEL
    jp PlaySFX

; LaunchStoryBossBattle - launches a real STATE_P4_BATTLE backed by P4NesMonstersDecoded
; Input: A = NES monster ID (0..127), B = story npc_id (33/34/39/40), C = backdrop (0..5)
LaunchStoryBossBattle:
    push af
    ld a, b
    ld [wP4StoryPendingNpc], a
    ld a, c
    ld [wP4Backdrop], a
    ld a, [wIntMapId]
    ld [wP4StoryReturnMap], a
    ld a, [wIntX]
    ld [wP4StoryReturnX], a
    ld a, [wIntY]
    ld [wP4StoryReturnY], a
    pop af
    ld [wP4CmdArg0], a
    ld a, 9 ; P4_CMD_INIT_NES_BOSS
    call P4DispatchCmd
    ld a, 1
    ld [wP4BattleNeedInit], a
    ld a, STATE_P4_BATTLE
    ld [wGameState], a
    ld a, SFX_CONFIRM
    jp PlaySFX

; TryInteractInteriorShop - maps (wIntMapId, wShopTownId) -> authentic NES Bank 14 shop ID (1..17)
TryInteractInteriorShop:
    ld a, [wIntMapId]
    cp $0F
    ld b, 1  ; Altair Weapon
    jr z, .openShop
    cp $10
    ld b, 2  ; Altair Armor
    jr z, .openShop
    cp $11
    ld b, 3  ; Altair Magic
    jr z, .openShop
    cp $12
    ld b, 4  ; Gatrea Weapon
    jr z, .openShop
    cp $13
    ld b, 5  ; Gatrea Armor
    jr z, .openShop
    cp $14
    jr z, .chkPalPoftWpn
    cp $15
    jr z, .chkPalPoftArm
    cp $16
    jr z, .chkPalPoftMag
    cp $27
    ld b, 12 ; Item Shop (NES Bank 14 $86CD)
    jr z, .openShop
    cp $2B
    jr z, .chkInnTown
    cp $2C
    ld b, 17 ; Sanctuary
    jr z, .openShop
    cp $18
    ld b, 12 ; Poft Pub / Supplies
    jr z, .openShop
    ret

.chkPalPoftWpn:
    ld a, [wShopTownId]
    cp $08
    ld b, 9  ; Poft Weapon
    jr z, .openShop
    ld b, 6  ; Paloom Weapon
    jr .openShop
.chkPalPoftArm:
    ld a, [wShopTownId]
    cp $08
    ld b, 10 ; Poft Armor
    jr z, .openShop
    ld b, 7  ; Paloom Armor
    jr .openShop
.chkPalPoftMag:
    ld a, [wShopTownId]
    cp $08
    ld b, 11 ; Poft Magic
    jr z, .openShop
    ld b, 8  ; Paloom Magic
    jr .openShop
.chkInnTown:
    ld a, [wShopTownId]
    cp $06
    ld b, 14 ; Gatrea Inn (30G)
    jr z, .openShop
    cp $07
    ld b, 15 ; Paloom Inn (50G)
    jr z, .openShop
    cp $08
    ld b, 16 ; Poft Inn (100G)
    jr z, .openShop
    ld b, 13 ; Altair Inn (10G)

.openShop:
    ld a, b
    ld [wActiveShopId], a
    xor a
    ld [wShopMode], a ; Buy mode
    ld a, STATE_INTERIOR
    ld [wShopReturnState], a
    ld a, STATE_SHOP
    ld [wGameState], a
    ld a, 1
    ld [wShopNeedInit], a
    ld a, SFX_CONFIRM
    jp PlaySFX

; DrawInteriorNPCs - renders up to 8 visible NPCs on wIntMapId into OAM slots 4..35
; Includes authentic NES 16-frame 2-pose walk animation (paused during dialogue).
DrawInteriorNPCs:
    ; Clear OAM slots 4..35 (128 bytes starting at wOAMBuffer + 16; <= 36/40 OAM budget)
    ld hl, wOAMBuffer + 16
    ld bc, 128
    call MemClear

    ; Compute NPC animation flip bit: (wFrameCounter & $10) ? OAMF_XFLIP : 0 (paused if wP2DlgMode != 0)
    xor a
    ld [wIntNpcAnimFlip], a
    ld a, [wP2DlgMode]
    or a
    jr nz, .animDone
    ld a, [wFrameCounter]
    and $10
    jr z, .animDone
    ld a, OAMF_XFLIP
    ld [wIntNpcAnimFlip], a
.animDone:
    ld hl, InteriorNPCTable
    ld de, wOAMBuffer + 16
.lp:
    ; Stop if OAM buffer reached slot 36 (wOAMBuffer + 144) to stay within 36/40 OAM budget
    ld a, e
    cp LOW(wOAMBuffer + 144)
    ret z
    ld a, [hl]
    cp $FF
    ret z
    ld b, a
    ld a, [wIntMapId]
    cp b
    jp nz, .skipEntry

    ; Read npcX, npcY -> anchor smoothly to world pixels ((npcX*16 - wScrollX) + 8)
    inc hl
    ld a, [hl+] ; npcX (0..31)
    ld b, a
    ld a, [wIntCamX]
    ld c, a
    ld a, b
    sub c
    cp 11
    jp nc, .skip4 ; off-screen horizontally
    ld a, b
    swap a
    and $F0 ; (npcX * 16) & $FF
    ld c, a
    ld a, [wScrollX]
    ld b, a
    ld a, c
    sub b
    add 8
    ld [wIntNpcScrX], a

    ld a, [hl+] ; npcY (0..31)
    ld b, a
    ld a, [wIntCamY]
    ld c, a
    ld a, b
    sub c
    cp 10
    jp nc, .skip3 ; off-screen vertically
    ld a, b
    swap a
    and $F0 ; (npcY * 16) & $FF
    ld c, a
    ld a, [wScrollY]
    ld b, a
    ld a, c
    sub b
    add 16
    ld [wIntNpcScrY], a

    ; If dialogue window is open (wP2DlgMode != 0), hide NPCs overlapping the Window layer
    ; so OBJ sprites never bleed over dialogue text! (OAM Y = screen_y + 16, height = 16 -> clip if Y >= wWinY)
    ld a, [wP2DlgMode]
    or a
    jr z, .npcVisOk
    ld a, [wWinY]
    ld b, a
    ld a, [wIntNpcScrY]
    cp b
    jp nc, .skip3
.npcVisOk:

    ld a, [hl+] ; npc_id
    ; Story-state NPC visibility: Minwu (npc_id == 2) leaves Rebel HQ after joining (KEYITEM_CANOE set)
    cp 2
    jr nz, .visNpcOk
    ld a, [wKeyItemsHi]
    and KEYITEM_CANOE_HI
    jr z, .visNpcOk
    inc hl
    inc hl
    jp .lp
.visNpcOk:
    ld a, [hl+] ; tile_base
    ld b, a
    ld a, [hl+] ; obj_pal
    or OAMF_BANK1
    ld c, a
    ld a, [wIntNpcAnimFlip]
    or c
    ld c, a

    ; Emit 2x2 OAM sprite at [DE] (cleanly swapping L/R tiles when XFLIP active!)
    push hl
    ld h, d
    ld l, e
    bit 5, c
    jr nz, .npcFlipped

    ld a, [wIntNpcScrY]
    ld [hl+], a
    ld a, [wIntNpcScrX]
    ld [hl+], a
    ld a, b
    ld [hl+], a
    ld a, c
    ld [hl+], a

    ld a, [wIntNpcScrY]
    ld [hl+], a
    ld a, [wIntNpcScrX]
    add 8
    ld [hl+], a
    ld a, b
    inc a
    ld [hl+], a
    ld a, c
    ld [hl+], a

    ld a, [wIntNpcScrY]
    add 8
    ld [hl+], a
    ld a, [wIntNpcScrX]
    ld [hl+], a
    ld a, b
    add 2
    ld [hl+], a
    ld a, c
    ld [hl+], a

    ld a, [wIntNpcScrY]
    add 8
    ld [hl+], a
    ld a, [wIntNpcScrX]
    add 8
    ld [hl+], a
    ld a, b
    add 3
    ld [hl+], a
    ld a, c
    ld [hl+], a
    jr .npcEmitDone

.npcFlipped:
    ld a, [wIntNpcScrY]
    ld [hl+], a
    ld a, [wIntNpcScrX]
    ld [hl+], a
    ld a, b
    inc a
    ld [hl+], a
    ld a, c
    ld [hl+], a

    ld a, [wIntNpcScrY]
    ld [hl+], a
    ld a, [wIntNpcScrX]
    add 8
    ld [hl+], a
    ld a, b
    ld [hl+], a
    ld a, c
    ld [hl+], a

    ld a, [wIntNpcScrY]
    add 8
    ld [hl+], a
    ld a, [wIntNpcScrX]
    ld [hl+], a
    ld a, b
    add 3
    ld [hl+], a
    ld a, c
    ld [hl+], a

    ld a, [wIntNpcScrY]
    add 8
    ld [hl+], a
    ld a, [wIntNpcScrX]
    add 8
    ld [hl+], a
    ld a, b
    add 2
    ld [hl+], a
    ld a, c
    ld [hl+], a

.npcEmitDone:
    ld d, h
    ld e, l
    pop hl
    jp .lp

.skip4:
    inc hl
.skip3:
    inc hl
    inc hl
    inc hl
    jp .lp
.skipEntry:
    ld a, l
    add 6
    ld l, a
    jp nc, .lp
    inc h
    jp .lp

; ---------------------------------------------------------------------------
; Authentic NES Bank 0 Interior Tables (Extracted 1:1 from Source ROM)
; ---------------------------------------------------------------------------
IntHeaders::    INCBIN "int_headers.bin"     ; 2,048 B ($A000: 128 x 16 B)
IntMapB0::      INCBIN "int_map_b0.bin"      ; 256 B ($B000: wflags + spawnX)
IntMapB1::      INCBIN "int_map_b1.bin"      ; 256 B ($B100: spawnY)
IntMapB2::      INCBIN "int_map_b2.bin"      ; 256 B ($B200: room_byte)
IntMapB3::      INCBIN "int_map_b3.bin"      ; 256 B ($B300: tflags)

OwEntX::        INCBIN "ow_ent_x.bin"        ; 32 B ($B400)
OwEntY::        INCBIN "ow_ent_y.bin"        ; 32 B ($B440)
OwEntMap::      INCBIN "ow_ent_map.bin"      ; 32 B ($B480)
OwExitX::       INCBIN "ow_exit_x.bin"       ; 32 B ($B4C0)
OwExitY::       INCBIN "ow_exit_y.bin"       ; 32 B ($B4E0)

IntMetaTown::   INCBIN "int_meta_town.bin"   ; 256 B ($8400)
IntMetaCave::   INCBIN "int_meta_cave.bin"   ; 256 B ($8500)
IntMetaHi::     INCBIN "int_meta_hi.bin"     ; 256 B ($8600)
IntSuperTown::  INCBIN "int_super_town.bin"  ; 256 B ($8700)
IntSuperCave::  INCBIN "int_super_cave.bin"  ; 256 B ($8800)
IntSuperHi::    INCBIN "int_super_hi.bin"    ; 256 B ($8900)
IntAttrTown::   INCBIN "int_attr_town.bin"   ; 64 B  ($8A00)
IntAttrCave::   INCBIN "int_attr_cave.bin"   ; 64 B  ($8A40)
IntAttrHi::     INCBIN "int_attr_hi.bin"     ; 64 B  ($8A80)
IntWaterAttr::  INCBIN "int_water_attr.bin"  ; 8 B   ($83C2)
IntProps::      INCBIN "int_props.bin"       ; 256 B ($8B00)

NesPalRGB555::  INCBIN "nes_pal_rgb555.bin"  ; 128 B (64 NES colors -> RGB555)
IntPalC1::      INCBIN "int_pal_c1.bin"      ; 128 B ($8E00)
IntPalC2::      INCBIN "int_pal_c2.bin"      ; 128 B ($8E80)
IntPalC3::      INCBIN "int_pal_c3.bin"      ; 128 B ($8F00)

IntChrS3Tbl::   INCBIN "int_chr_s3_tbl.bin"  ; 16 B  (Bank 15 $E5F8)
IntChrS4Tbl::   INCBIN "int_chr_s4_tbl.bin"  ; 8 B   (Bank 15 $E602)
NesNpcTables::  INCBIN "nes_npc_tables.bin"  ; 2,808 B (Bank 0 $B500-$BFF7: 78 x 36 B)

SECTION "NESInteriorWRAMScratch", WRAM0
wIntTmpMeta:    db
wIntTmpSM:      db
wIntExpIdx:     db
wIntTagHIdx:    db
wIntTagCnt:     ds 7
wIntTmpPalIdx:  db
wIntPalBuf:     ds 40
wIntDrawX:      db
wIntDrawY:      db
wIntOldCamX:    db
wIntOldCamY:    db
wIntNpcScrX:    db
wIntNpcScrY:    db
wIntNpcAnimFlip: db
