; Final Fantasy II GBC - 4-Channel GBC APU Music & SFX Driver (Bank 11)
; CH1 (Pulse 1): Lead melody
; CH2 (Pulse 2): Harmony / arpeggio
; CH3 (Wave)   : NES-style 4-bit Triangle bassline
; CH4 (Noise)  : Percussion & Battle/UI Sound Effects

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

; Note indices into GBCFreqTable (0 = Rest, 1..36 = C3..B5)
DEF N_RST EQU 0
DEF N_C3  EQU 1
DEF N_CS3 EQU 2
DEF N_D3  EQU 3
DEF N_DS3 EQU 4
DEF N_E3  EQU 5
DEF N_F3  EQU 6
DEF N_FS3 EQU 7
DEF N_G3  EQU 8
DEF N_GS3 EQU 9
DEF N_A3  EQU 10
DEF N_AS3 EQU 11
DEF N_B3  EQU 12
DEF N_C4  EQU 13
DEF N_CS4 EQU 14
DEF N_D4  EQU 15
DEF N_DS4 EQU 16
DEF N_E4  EQU 17
DEF N_F4  EQU 18
DEF N_FS4 EQU 19
DEF N_G4  EQU 20
DEF N_GS4 EQU 21
DEF N_A4  EQU 22
DEF N_AS4 EQU 23
DEF N_B4  EQU 24
DEF N_C5  EQU 25
DEF N_CS5 EQU 26
DEF N_D5  EQU 27
DEF N_DS5 EQU 28
DEF N_E5  EQU 29
DEF N_F5  EQU 30
DEF N_FS5 EQU 31
DEF N_G5  EQU 32
DEF N_GS5 EQU 33
DEF N_A5  EQU 34
DEF N_AS5 EQU 35
DEF N_B5  EQU 36
DEF N_LOOP EQU $FF ; sequence terminator -> loop to start

SECTION "AudioDriver", ROMX, BANK[11]

; ---------------------------------------------------------------------------
; NES-Style 4-bit Triangle Waveform for GBC Wave Channel (CH3, 16 bytes)
; ---------------------------------------------------------------------------
TriangleWave:
    db $01, $23, $45, $67, $89, $AB, $CD, $EF
    db $FE, $DC, $BA, $98, $76, $54, $32, $10

; ---------------------------------------------------------------------------
; GBC 11-bit Frequency Table (f = 131072 / (2048 - x)), C3..B5 (A4 = 440Hz)
; ---------------------------------------------------------------------------
GBCFreqTable:
    dw 0    ; 0: Rest
    ; Octave 3 (C3..B3)
    dw 1046, 1102, 1155, 1205, 1253, 1297, 1339, 1379, 1417, 1452, 1486, 1517
    ; Octave 4 (C4..B4)
    dw 1546, 1575, 1602, 1627, 1650, 1673, 1694, 1714, 1732, 1750, 1767, 1783
    ; Octave 5 (C5..B5)
    dw 1798, 1812, 1825, 1837, 1849, 1860, 1871, 1881, 1890, 1899, 1907, 1915

; ---------------------------------------------------------------------------
; AudioInitImpl - powers on GBC APU and loads NES Triangle waveform
; ---------------------------------------------------------------------------
AudioInitImpl::
    ; Master sound ON
    ld a, $80
    ldh [rNR52], a
    ; Full volume both speakers, all 4 channels routed L+R
    ld a, $77
    ldh [rNR50], a
    ld a, $FF
    ldh [rNR51], a

    ; Disable CH3 while loading Wave RAM
    xor a
    ldh [rNR30], a
    ld hl, TriangleWave
    ld de, _AUD3WAVERAM
    ld bc, 16
    call MemCopy
    ld a, $80
    ldh [rNR30], a

    ld a, BGM_NONE
    ld [wCurrentBGM], a
    xor a
    ld [wSfxActive], a
    ld [wAudioTickCount], a
    ret

; ---------------------------------------------------------------------------
; AudioPlayBGMImpl - A = BGM track ID (0..4)
; ---------------------------------------------------------------------------
AudioPlayBGMImpl::
    ld b, a
    ld a, [wCurrentBGM]
    cp b
    ret z ; already playing this track

    ld a, b
    ld [wCurrentBGM], a

    ; Look up track descriptor (8 bytes per track: tempo, pad, ch1 ptr, ch2 ptr, ch3 ptr)
    ld a, b
    add a ; *2
    add a ; *4
    add a ; *8
    ld hl, BGMTrackTable
    add l
    ld l, a
    jr nc, .ncT
    inc h
.ncT:
    ld a, [hl+] ; tempo (frames per step)
    ld [wBgmTempo], a
    inc hl      ; reserved

    ; CH1 base & current ptr
    ld a, [hl+]
    ld [wCh1Base], a
    ld [wCh1Ptr], a
    ld a, [hl+]
    ld [wCh1Base + 1], a
    ld [wCh1Ptr + 1], a

    ; CH2 base & current ptr
    ld a, [hl+]
    ld [wCh2Base], a
    ld [wCh2Ptr], a
    ld a, [hl+]
    ld [wCh2Base + 1], a
    ld [wCh2Ptr + 1], a

    ; CH3 base & current ptr
    ld a, [hl+]
    ld [wCh3Base], a
    ld [wCh3Ptr], a
    ld a, [hl]
    ld [wCh3Base + 1], a
    ld [wCh3Ptr + 1], a

    ; Trigger first note immediately on next tick
    ld a, 1
    ld [wCh1Timer], a
    ld [wCh2Timer], a
    ld [wCh3Timer], a
    ret

; ---------------------------------------------------------------------------
; AudioPlaySFXImpl - A = SFX ID (1..6)
; ---------------------------------------------------------------------------
AudioPlaySFXImpl::
    ld [wSfxActive], a
    cp SFX_CURSOR
    jr z, .sfxCursor
    cp SFX_CONFIRM
    jr z, .sfxConfirm
    cp SFX_HIT
    jr z, .sfxHit
    cp SFX_MAGIC
    jr z, .sfxMagic
    cp SFX_SAVE
    jr z, .sfxSave
    ; SFX_KEYWORD: bright rising arpeggio pulse on CH2 + chime
    ld a, $80 ; 50% duty
    ldh [rNR21], a
    ld a, $F3
    ldh [rNR22], a
    ld a, LOW(1849) ; E5
    ldh [rNR23], a
    ld a, HIGH(1849) | $80
    ldh [rNR24], a
    ret

.sfxCursor:
    ld a, $40
    ldh [rNR41], a
    ld a, $81
    ldh [rNR42], a
    ld a, $10 ; crisp high tick
    ldh [rNR43], a
    ld a, $C0
    ldh [rNR44], a
    ret

.sfxConfirm:
    ld a, $80
    ldh [rNR21], a
    ld a, $D2
    ldh [rNR22], a
    ld a, LOW(1798) ; C5
    ldh [rNR23], a
    ld a, HIGH(1798) | $80
    ldh [rNR24], a
    ret

.sfxHit:
    ld a, $20
    ldh [rNR41], a
    ld a, $F2
    ldh [rNR42], a
    ld a, $55 ; punchy low-mid noise crunch
    ldh [rNR43], a
    ld a, $80
    ldh [rNR44], a
    ret

.sfxMagic:
    ld a, $10
    ldh [rNR41], a
    ld a, $E3
    ldh [rNR42], a
    ld a, $22 ; shimmering whoosh
    ldh [rNR43], a
    ld a, $80
    ldh [rNR44], a
    ret

.sfxSave:
    ld a, $80
    ldh [rNR21], a
    ld a, $F3
    ldh [rNR22], a
    ld a, LOW(1881) ; G5
    ldh [rNR23], a
    ld a, HIGH(1881) | $80
    ldh [rNR24], a
    ret

; ---------------------------------------------------------------------------
; AudioUpdateImpl - called once per frame from VBlank
; ---------------------------------------------------------------------------
AudioUpdateImpl::
    ld a, [wCurrentBGM]
    cp BGM_NONE
    ret z

    ld hl, wAudioTickCount
    inc [hl]

    ; --- Channel 1 (Pulse 1 Lead) ---
    ld hl, wCh1Timer
    dec [hl]
    jr nz, .doCh2
    ld a, [wCh1Ptr]
    ld l, a
    ld a, [wCh1Ptr + 1]
    ld h, a
    ld a, [hl+]
    cp N_LOOP
    jr nz, .ch1Note
    ld a, [wCh1Base]
    ld l, a
    ld a, [wCh1Base + 1]
    ld h, a
    ld a, [hl+]
.ch1Note:
    ld b, a     ; note index
    ld a, [hl+] ; duration multiplier (steps)
    ld c, a
    ld a, l
    ld [wCh1Ptr], a
    ld a, h
    ld [wCh1Ptr + 1], a

    ; Timer = duration * wBgmTempo
    call MulTempo
    ld [wCh1Timer], a

    ld a, b
    or a
    jr z, .doCh2
    call LookupFreq ; DE = 11-bit freq
    xor a
    ldh [rNR10], a
    ld a, $80 ; 50% duty
    ldh [rNR11], a
    ld a, $B2 ; vol 11, smooth decay
    ldh [rNR12], a
    ld a, e
    ldh [rNR13], a
    ld a, d
    or $80
    ldh [rNR14], a

.doCh2:
    ; --- Channel 2 (Pulse 2 Harmony) ---
    ld hl, wCh2Timer
    dec [hl]
    jr nz, .doCh3
    ld a, [wCh2Ptr]
    ld l, a
    ld a, [wCh2Ptr + 1]
    ld h, a
    ld a, [hl+]
    cp N_LOOP
    jr nz, .ch2Note
    ld a, [wCh2Base]
    ld l, a
    ld a, [wCh2Base + 1]
    ld h, a
    ld a, [hl+]
.ch2Note:
    ld b, a
    ld a, [hl+]
    ld c, a
    ld a, l
    ld [wCh2Ptr], a
    ld a, h
    ld [wCh2Ptr + 1], a

    call MulTempo
    ld [wCh2Timer], a

    ld a, b
    or a
    jr z, .doCh3
    call LookupFreq ; DE = 11-bit freq
    ld a, $40 ; 25% duty
    ldh [rNR21], a
    ld a, $82 ; vol 8, gentle decay
    ldh [rNR22], a
    ld a, e
    ldh [rNR23], a
    ld a, d
    or $80
    ldh [rNR24], a

.doCh3:
    ; --- Channel 3 (Wave Triangle Bass) ---
    ld hl, wCh3Timer
    dec [hl]
    ret nz
    ld a, [wCh3Ptr]
    ld l, a
    ld a, [wCh3Ptr + 1]
    ld h, a
    ld a, [hl+]
    cp N_LOOP
    jr nz, .ch3Note
    ld a, [wCh3Base]
    ld l, a
    ld a, [wCh3Base + 1]
    ld h, a
    ld a, [hl+]
.ch3Note:
    ld b, a
    ld a, [hl+]
    ld c, a
    ld a, l
    ld [wCh3Ptr], a
    ld a, h
    ld [wCh3Ptr + 1], a

    call MulTempo
    ld [wCh3Timer], a

    ld a, b
    or a
    jr z, .ch3Mute
    call LookupFreq ; DE = 11-bit freq
    ld a, $80
    ldh [rNR30], a
    ld a, $20 ; 100% wave volume
    ldh [rNR32], a
    ld a, e
    ldh [rNR33], a
    ld a, d
    or $80
    ldh [rNR34], a
    ret
.ch3Mute:
    xor a
    ldh [rNR32], a
    ret

; MulTempo: A = C * wBgmTempo (preserves B)
MulTempo:
    ld a, [wBgmTempo]
    ld d, a
    xor a
.lp:
    add d
    dec c
    jr nz, .lp
    ret

; LookupFreq: A = note index (0..36) -> DE = 11-bit GBC frequency
LookupFreq:
    add a
    ld hl, GBCFreqTable
    add l
    ld l, a
    jr nc, .nc
    inc h
.nc:
    ld e, [hl]
    inc hl
    ld d, [hl]
    ret

; ---------------------------------------------------------------------------
; Track Descriptor Table (5 FF2 GBC Tracks)
; ---------------------------------------------------------------------------
BGMTrackTable:
    ; 0: BGM_TITLE (Prelude harp arpeggios, fast 6 frames/step)
    db 6, 0
    dw TrackTitle_Ch1, TrackTitle_Ch2, TrackTitle_Ch3
    ; 1: BGM_OVERWORLD (FF2 Main Theme, melancholic 10 frames/step)
    db 10, 0
    dw TrackOw_Ch1, TrackOw_Ch2, TrackOw_Ch3
    ; 2: BGM_TOWN (Altair Town, gentle 10 frames/step)
    db 10, 0
    dw TrackTown_Ch1, TrackTown_Ch2, TrackTown_Ch3
    ; 3: BGM_BATTLE (FF2 Battle Scene 1, driving 6 frames/step)
    db 6, 0
    dw TrackBattle_Ch1, TrackBattle_Ch2, TrackBattle_Ch3
    ; 4: BGM_VICTORY (Victory Fanfare, upbeat 7 frames/step)
    db 7, 0
    dw TrackVictory_Ch1, TrackVictory_Ch2, TrackVictory_Ch3
    ; 5: BGM_DUNGEON (Cavern theme, moody 12 frames/step)
    db 12, 0
    dw TrackDungeon_Ch1, TrackDungeon_Ch2, TrackDungeon_Ch3

; --- Track 0: Title (FF Prelude Arpeggios) ---
TrackTitle_Ch1:
    db N_C4,1, N_D4,1, N_E4,1, N_G4,1, N_C5,1, N_D5,1, N_E5,1, N_G5,1
    db N_E5,1, N_D5,1, N_C5,1, N_G4,1, N_E4,1, N_D4,1, N_C4,1, N_D4,1
    db N_A3,1, N_B3,1, N_C4,1, N_E4,1, N_A4,1, N_B4,1, N_C5,1, N_E5,1
    db N_C5,1, N_B4,1, N_A4,1, N_E4,1, N_C4,1, N_B3,1, N_A3,1, N_B3,1
    db N_LOOP
TrackTitle_Ch2:
    db N_C3,8, N_G3,8, N_A3,8, N_E3,8
    db N_LOOP
TrackTitle_Ch3:
    db N_C3,16, N_A3,16
    db N_LOOP

; --- Track 1: Overworld (FF2 Main Theme) ---
TrackOw_Ch1:
    db N_A4,3, N_B4,1, N_C5,2, N_B4,2, N_A4,2, N_G4,2, N_E4,4
    db N_F4,3, N_G4,1, N_A4,2, N_G4,2, N_F4,2, N_E4,2, N_D4,4
    db N_E4,2, N_F4,2, N_G4,2, N_A4,2, N_B4,4, N_G4,4
    db N_A4,6, N_RST,2
    db N_LOOP
TrackOw_Ch2:
    db N_E4,4, N_C4,4, N_C4,4, N_B3,4
    db N_A3,4, N_C4,4, N_A3,4, N_A3,4
    db N_B3,4, N_D4,4, N_D4,4, N_B3,4
    db N_C4,6, N_RST,2
    db N_LOOP
TrackOw_Ch3:
    db N_A3,4, N_E3,4, N_A3,4, N_G3,4
    db N_F3,4, N_C3,4, N_D3,4, N_A3,4
    db N_E3,4, N_G3,4, N_G3,4, N_E3,4
    db N_A3,6, N_RST,2
    db N_LOOP

; --- Track 2: Town (Altair) ---
TrackTown_Ch1:
    db N_G4,2, N_A4,2, N_B4,4, N_D5,2, N_C5,2, N_B4,4
    db N_A4,2, N_B4,2, N_C5,4, N_B4,2, N_A4,2, N_G4,4
    db N_LOOP
TrackTown_Ch2:
    db N_D4,4, N_G4,4, N_G4,4, N_D4,4
    db N_E4,4, N_G4,4, N_F4,4, N_D4,4
    db N_LOOP
TrackTown_Ch3:
    db N_G3,8, N_E3,8, N_C3,8, N_D3,8
    db N_LOOP

; --- Track 3: Battle (FF2 Battle Scene 1) ---
TrackBattle_Ch1:
    db N_E4,1, N_E4,1, N_G4,2, N_E4,1, N_E4,1, N_A4,2
    db N_E4,1, N_E4,1, N_B4,2, N_A4,1, N_G4,1, N_FS4,2
    db N_G4,2, N_A4,2, N_B4,2, N_D5,2, N_C5,2, N_B4,2, N_A4,2, N_G4,2
    db N_LOOP
TrackBattle_Ch2:
    db N_B3,2, N_E4,2, N_B3,2, N_E4,2
    db N_B3,2, N_G4,2, N_FS4,2, N_D4,2
    db N_E4,4, N_G4,4, N_A4,4, N_B4,4
    db N_LOOP
TrackBattle_Ch3:
    db N_E3,1, N_E3,1, N_G3,1, N_E3,1, N_A3,1, N_E3,1, N_G3,1, N_E3,1
    db N_E3,1, N_E3,1, N_B3,1, N_E3,1, N_A3,1, N_G3,1, N_FS3,1, N_D3,1
    db N_LOOP

; --- Track 4: Victory Fanfare ---
TrackVictory_Ch1:
    db N_C5,1, N_C5,1, N_C5,1, N_C5,3, N_GS4,3, N_AS4,3
    db N_C5,2, N_AS4,1, N_C5,5, N_RST,4
    db N_LOOP
TrackVictory_Ch2:
    db N_G4,1, N_G4,1, N_G4,1, N_G4,3, N_DS4,3, N_F4,3
    db N_G4,2, N_F4,1, N_G4,5, N_RST,4
    db N_LOOP
TrackVictory_Ch3:
    db N_C3,3, N_C3,3, N_GS3,3, N_AS3,3, N_C4,8, N_RST,4
    db N_LOOP

; --- Track 5: Dungeon Cavern ---
TrackDungeon_Ch1:
    db N_D4,3, N_F4,1, N_E4,2, N_D4,2, N_CS4,4, N_A3,4
    db N_D4,3, N_G4,1, N_F4,2, N_E4,2, N_D4,6, N_RST,2
    db N_LOOP
TrackDungeon_Ch2:
    db N_A3,4, N_AS3,4, N_A3,4, N_G3,4
    db N_F3,4, N_G3,4, N_F3,6, N_RST,2
    db N_LOOP
TrackDungeon_Ch3:
    db N_D3,4, N_A3,4, N_A3,4, N_E3,4
    db N_D3,4, N_G3,4, N_D3,6, N_RST,2
    db N_LOOP
