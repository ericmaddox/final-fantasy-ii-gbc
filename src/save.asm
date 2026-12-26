; Final Fantasy II GBC - Battery-Backed MBC3 SRAM Save/Load (Bank 0)
; SRAM Bank 0 ($A000-$A07F, 128 bytes):
;   $A000-$A003 : "FF2G" signature
;   $A004       : version ($01)
;   $A005       : wPlayerX
;   $A006       : wPlayerY
;   $A007       : wPlayerDir
;   $A008       : wLearnedKeywords
;   $A009       : wStoryFlags
;   $A00A-$A00B : wGil (16-bit LE)
;   $A00C       : wPartyInited
;   $A00D-$A04C : wParty (64 bytes)
;   $A04D-$A07D : reserved (0)
;   $A07E       : additive checksum (sum of $A000..$A07D mod 256)
;   $A07F       : XOR checksum (XOR of $A000..$A07D ^ $A5)

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

DEF SRAM_BASE     EQU $A000
DEF SRAM_PAYLOAD  EQU $7E ; 126 bytes ($A000..$A07D)
DEF SRAM_VERSION  EQU $01

SECTION "SaveSystem", ROM0

; ---------------------------------------------------------------------------
; SaveGameToSRAM - serializes full game state to MBC3 SRAM Bank 0 + checksum
; ---------------------------------------------------------------------------
SaveGameToSRAM::
    ; Unlock MBC3 SRAM & select SRAM Bank 0
    ld a, $0A
    ld [rRAMG], a
    xor a
    ld [rRAMB], a

    ; Clear entire 128-byte save slot first
    ld hl, SRAM_BASE
    ld bc, 128
    call MemClear

    ; Write header: "FF2G" ($46,$46,$32,$47) + version
    ld hl, SRAM_BASE
    ld a, $46 ; 'F'
    ld [hl+], a
    ld a, $46 ; 'F'
    ld [hl+], a
    ld a, $32 ; '2'
    ld [hl+], a
    ld a, $47 ; 'G'
    ld [hl+], a
    ld a, SRAM_VERSION
    ld [hl+], a

    ; Write Overworld position, keywords, story flags, Gil, party flag
    ld a, [wPlayerX]
    ld [hl+], a
    ld a, [wPlayerY]
    ld [hl+], a
    ld a, [wPlayerDir]
    ld [hl+], a
    ld a, [wLearnedKeywords]
    ld [hl+], a
    ld a, [wStoryFlags]
    ld [hl+], a
    ld a, [wGil]
    ld [hl+], a
    ld a, [wGil + 1]
    ld [hl+], a
    ld a, [wPartyInited]
    ld [hl+], a

    ; Copy 64-byte party struct (wParty -> $A00D)
    ld d, h
    ld e, l
    ld hl, wParty
    ld bc, 64
    call MemCopy

    ; Save M6/M8a/M8b inventory, vehicle & chests state at $A04D..$A050
    ld hl, SRAM_BASE + $4D
    ld a, [wItemPotions]
    ld [hl+], a
    ld a, [wOwnedGear]
    ld [hl+], a
    ld a, [wVehicleMode]
    ld [hl+], a
    ld a, [wChestsOpened]
    ld [hl+], a

    ; Compute and write 2-byte checksum at $A07E-$A07F
    call ComputeSRAMChecksum ; B = sum, C = xor^$A5
    ld hl, SRAM_BASE + SRAM_PAYLOAD
    ld a, b
    ld [hl+], a
    ld a, c
    ld [hl], a

    ; Lock MBC3 SRAM immediately
    xor a
    ld [rRAMG], a

    ; Increment save counter & play save chime SFX
    ld hl, wSaveCount
    inc [hl]
    ld a, SFX_SAVE
    jp PlaySFX

; ---------------------------------------------------------------------------
; LoadGameFromSRAM - validates signature & checksum, restores state
;   Output: A = 1 if valid save loaded, 0 if empty/corrupt
; ---------------------------------------------------------------------------
LoadGameFromSRAM::
    ; Unlock MBC3 SRAM & select SRAM Bank 0
    ld a, $0A
    ld [rRAMG], a
    xor a
    ld [rRAMB], a

    ; Verify "FF2G" ($46,$46,$32,$47) + version
    ld hl, SRAM_BASE
    ld a, [hl+]
    cp $46
    jr nz, .invalid
    ld a, [hl+]
    cp $46
    jr nz, .invalid
    ld a, [hl+]
    cp $32
    jr nz, .invalid
    ld a, [hl+]
    cp $47
    jr nz, .invalid
    ld a, [hl+]
    cp SRAM_VERSION
    jr nz, .invalid

    ; Verify 2-byte checksum
    call ComputeSRAMChecksum ; B = sum, C = xor^$A5
    ld hl, SRAM_BASE + SRAM_PAYLOAD
    ld a, [hl+]
    cp b
    jr nz, .invalid
    ld a, [hl]
    cp c
    jr nz, .invalid

    ; Valid save! Restore all game state from $A005..$A04C
    ld hl, SRAM_BASE + 5
    ld a, [hl+]
    ld [wReturnX], a ; OverworldInit will spawn at wReturnX/wReturnY!
    ld [wPlayerX], a
    ld a, [hl+]
    ld [wReturnY], a
    ld [wPlayerY], a
    ld a, [hl+]
    ld [wPlayerDir], a
    ld a, [hl+]
    ld [wLearnedKeywords], a
    ld a, [hl+]
    ld [wStoryFlags], a
    ld a, [hl+]
    ld [wGil], a
    ld a, [hl+]
    ld [wGil + 1], a
    ld a, [hl+]
    ld [wPartyInited], a

    ; Copy 64-byte party struct ($A00D -> wParty)
    ld de, wParty
    ld bc, 64
    call MemCopy

    ; Restore M6/M8a/M8b inventory, vehicle & chests state from $A04D..$A050
    ld hl, SRAM_BASE + $4D
    ld a, [hl+]
    ld [wItemPotions], a
    ld a, [hl+]
    ld [wOwnedGear], a
    ld a, [hl+]
    ld [wVehicleMode], a
    ld a, [hl+]
    ld [wChestsOpened], a

    ; Lock MBC3 SRAM and return 1 (success)
    xor a
    ld [rRAMG], a
    ld a, 1
    ret

.invalid:
    xor a
    ld [rRAMG], a
    xor a
    ret

; ---------------------------------------------------------------------------
; ComputeSRAMChecksum - computes additive sum (B) & XOR^$A5 (C) over $A000..$A07D
; ---------------------------------------------------------------------------
ComputeSRAMChecksum:
    ld hl, SRAM_BASE
    ld d, SRAM_PAYLOAD
    ld b, 0    ; additive sum
    ld c, $A5  ; XOR seed
.lp:
    ld a, [hl+]
    ld e, a
    add b
    ld b, a
    ld a, e
    xor c
    ld c, a
    dec d
    jr nz, .lp
    ret
