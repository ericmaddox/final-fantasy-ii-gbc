; Game Boy Color (CGB) Hardware Register Definitions

IF !DEF(HARDWARE_INC)
DEF HARDWARE_INC EQU 1

; Memory Map
DEF _VRAM         EQU $8000
DEF _VRAM8000     EQU $8000
DEF _VRAM8800     EQU $8800
DEF _VRAM9000     EQU $9000
DEF _SCRN0        EQU $9800
DEF _SCRN1        EQU $9C00
DEF _SRAM         EQU $A000
DEF _RAM          EQU $C000
DEF _RAMBANK      EQU $D000
DEF _OAMRAM       EQU $FE00
DEF _IO           EQU $FF00
DEF _HRAM         EQU $FF80

; MBC3 Registers
DEF rRAMG         EQU $0000 ; $0A enable SRAM, $00 disable
DEF rROMB0        EQU $2000 ; 7-bit ROM bank ($01-$7F)
DEF rRAMB         EQU $4000 ; SRAM bank ($00-$03)

; I/O Registers
DEF rP1           EQU $FF00 ; Joypad
DEF rDIV          EQU $FF04
DEF rIF           EQU $FF0F ; Interrupt Flags

; Sound (APU Channels 1-4 + Master Control + Wave RAM)
DEF rNR10         EQU $FF10
DEF rNR11         EQU $FF11
DEF rNR12         EQU $FF12
DEF rNR13         EQU $FF13
DEF rNR14         EQU $FF14
DEF rNR21         EQU $FF16
DEF rNR22         EQU $FF17
DEF rNR23         EQU $FF18
DEF rNR24         EQU $FF19
DEF rNR30         EQU $FF1A
DEF rNR31         EQU $FF1B
DEF rNR32         EQU $FF1C
DEF rNR33         EQU $FF1D
DEF rNR34         EQU $FF1E
DEF rNR41         EQU $FF20
DEF rNR42         EQU $FF21
DEF rNR43         EQU $FF22
DEF rNR44         EQU $FF23
DEF rNR50         EQU $FF24
DEF rNR51         EQU $FF25
DEF rNR52         EQU $FF26
DEF _AUD3WAVERAM  EQU $FF30

; LCD / PPU
DEF rLCDC         EQU $FF40
DEF rSTAT         EQU $FF41
DEF rSCY          EQU $FF42
DEF rSCX          EQU $FF43
DEF rLY           EQU $FF44
DEF rLYC          EQU $FF45
DEF rDMA          EQU $FF46
DEF rBGP          EQU $FF47
DEF rOBP0         EQU $FF48
DEF rOBP1         EQU $FF49
DEF rWY           EQU $FF4A
DEF rWX           EQU $FF4B

; CGB Registers
DEF rKEY1         EQU $FF4D ; Prepare speed switch
DEF rVBK          EQU $FF4F ; VRAM Bank (0 or 1)
DEF rHDMA1        EQU $FF51
DEF rHDMA2        EQU $FF52
DEF rHDMA3        EQU $FF53
DEF rHDMA4        EQU $FF54
DEF rHDMA5        EQU $FF55
DEF rBCPS         EQU $FF68 ; BG Palette Spec (bit 7 = auto-increment)
DEF rBCPD         EQU $FF69 ; BG Palette Data
DEF rOCPS         EQU $FF6A ; OBJ Palette Spec (bit 7 = auto-increment)
DEF rOCPD         EQU $FF6B ; OBJ Palette Data
DEF rSVBK         EQU $FF70 ; WRAM Bank (1-7)
DEF rIE           EQU $FFFF ; Interrupt Enable

; LCDC Bits
DEF LCDCF_OFF     EQU %00000000
DEF LCDCF_ON      EQU %10000000
DEF LCDCF_WIN9C00 EQU %01000000
DEF LCDCF_WINON   EQU %00100000
DEF LCDCF_BG8000  EQU %00010000
DEF LCDCF_BG8800  EQU %00000000
DEF LCDCF_BG9C00  EQU %00001000
DEF LCDCF_BG9800  EQU %00000000
DEF LCDCF_OBJ16   EQU %00000100
DEF LCDCF_OBJ8    EQU %00000000
DEF LCDCF_OBJON   EQU %00000010
DEF LCDCF_BGON    EQU %00000001

; Interrupt Bits
DEF IEF_VBLANK    EQU %00000001
DEF IEF_LCDC      EQU %00000010
DEF IEF_TIMER     EQU %00000100
DEF IEF_SERIAL    EQU %00001000
DEF IEF_HILO      EQU %00010000

; Joypad Bits (active-high after our input reader normalizes them)
DEF PADF_A        EQU %00000001
DEF PADF_B        EQU %00000010
DEF PADF_SELECT   EQU %00000100
DEF PADF_START    EQU %00001000
DEF PADF_RIGHT    EQU %00010000
DEF PADF_LEFT     EQU %00100000
DEF PADF_UP       EQU %01000000
DEF PADF_DOWN     EQU %10000000

; RGB555 helper macro (0..31 per channel)
MACRO RGB555
    dw (\1) | ((\2) << 5) | ((\3) << 10)
ENDM

ENDC
