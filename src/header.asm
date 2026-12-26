; Final Fantasy II GBC - Cartridge Header & Interrupt Vectors (Bank 0)

INCLUDE "hardware.inc"

SECTION "RST00", ROM0[$0000]
    ret

SECTION "VBlankIRQ", ROM0[$0040]
    jp VBlankHandler

SECTION "StatIRQ", ROM0[$0048]
    reti

SECTION "TimerIRQ", ROM0[$0050]
    reti

SECTION "SerialIRQ", ROM0[$0058]
    reti

SECTION "JoypadIRQ", ROM0[$0060]
    reti

SECTION "Header", ROM0[$0100]
    nop
    jp EntryPoint
    ; $0104-$014F filled in by rgbfix
    ds $0150 - @, 0
