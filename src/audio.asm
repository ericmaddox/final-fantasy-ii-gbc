; Final Fantasy II GBC - P6 1:1 Transpiled NES Music & 14-SFX GBC APU Driver (Bank 11)
; Plays ALL 30 transpiled NES FF2 tracks (Bank 13 $9E0D -> build/assets/p6_music_data.inc):
;   CH1 (Pulse 1) : NES Square 1 melody (72-note concert-pitch period LUT)
;   CH2 (Pulse 2) : NES Square 2 harmony (72-note concert-pitch period LUT)
;   CH3 (Wave)    : NES Triangle bassline via 4-bit Triangle Wave RAM
;   CH4 (Noise)   : Percussion & all 14 UI/Battle/Event Sound Effects (non-destructive)

INCLUDE "hardware.inc"
INCLUDE "constants.inc"

SECTION "AudioDriver", ROMX, BANK[11]

; ---------------------------------------------------------------------------
; NES-Style 4-bit Triangle Waveform for GBC Wave Channel (CH3, 16 bytes)
; ---------------------------------------------------------------------------
TriangleWave:
    db $01, $23, $45, $67, $89, $AB, $CD, $EF
    db $FE, $DC, $BA, $98, $76, $54, $32, $10

; ---------------------------------------------------------------------------
; Game Context BGM ID (0..14) -> NES Track ID (1..30) Mapping Table
; ---------------------------------------------------------------------------
BGMToNESTrack:
    db 1   ;  0: BGM_TITLE     -> NES Track 1  (Prelude)
    db 11  ;  1: BGM_OVERWORLD -> NES Track 11 (Main Theme)
    db 4   ;  2: BGM_TOWN      -> NES Track 4  (Town)
    db 15  ;  3: BGM_BATTLE    -> NES Track 15 (Battle 1)
    db 2   ;  4: BGM_VICTORY   -> NES Track 2  (Victory Fanfare)
    db 13  ;  5: BGM_DUNGEON   -> NES Track 13 (Dungeon)
    db 16  ;  6: BGM_BOSS      -> NES Track 16 (Battle 2 / Boss)
    db 17  ;  7: BGM_SHIP      -> NES Track 17 (Ship)
    db 18  ;  8: BGM_AIRSHIP   -> NES Track 18 (Airship)
    db 3   ;  9: BGM_CHOCOBO   -> NES Track 3  (Chocobo)
    db 7   ; 10: BGM_CASTLE    -> NES Track 7  (Castle / Palace)
    db 14  ; 11: BGM_CAVE      -> NES Track 14 (Cave / Semitt Falls)
    db 19  ; 12: BGM_PANDA     -> NES Track 19 (Pandaemonium)
    db 27  ; 13: BGM_ENDING    -> NES Track 27 (Finale / Ending)
    db 10  ; 14: BGM_GAMEOVER  -> NES Track 10 (Game Over / Requiem)

; ---------------------------------------------------------------------------
; AudioInitImpl - powers on GBC APU, loads Triangle Wave RAM
; ---------------------------------------------------------------------------
AudioInitImpl::
    ld a, $80
    ldh [rNR52], a
    ld a, $77
    ldh [rNR50], a
    ld a, $FF
    ldh [rNR51], a

    xor a
    ldh [rNR30], a
    ld hl, TriangleWave
    ld de, _AUD3WAVERAM
    ld b, 16
.copyWave:
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .copyWave
    ld a, $80
    ldh [rNR30], a

    ld a, BGM_NONE
    ld [wCurrentBGM], a
    ld [wPriorBGM], a
    xor a
    ld [wSfxActive], a
    ld [wAudioTickCount], a
    ld [wCh1Timer], a
    ld [wCh2Timer], a
    ld [wCh3Timer], a
    ret

; ---------------------------------------------------------------------------
; AudioPlayBGMImpl - starts BGM context ID A (0..14) or raw NES Track ($80|id)
; ---------------------------------------------------------------------------
AudioPlayBGMImpl::
    ld b, a
    ld a, [wCurrentBGM]
    cp b
    ret z ; already playing

    ; Save prior overworld/town/dungeon BGM before switching to Battle or Victory!
    ld c, a ; C = old BGM
    ld a, b
    cp BGM_BATTLE
    jr z, .savePrior
    cp BGM_VICTORY
    jr z, .savePrior
    cp BGM_BOSS
    jr nz, .noSavePrior
.savePrior:
    ld a, c
    cp BGM_BATTLE
    jr z, .noSavePrior
    cp BGM_VICTORY
    jr z, .noSavePrior
    cp BGM_BOSS
    jr z, .noSavePrior
    cp BGM_NONE
    jr z, .noSavePrior
    ld [wPriorBGM], a
.noSavePrior:

    ld a, b
    ld [wCurrentBGM], a
    cp BGM_NONE
    jp z, AudioSilenceAll

    ; Map BGM ID (0..14) -> NES Track ID (1..30); or if bit 7 set, raw NES Track (A & $7F)
    bit 7, a
    jr z, .mapCtx
    and $7F
    jr .haveNesTrack
.mapCtx:
    cp 15
    jr c, .ctxOk
    xor a
.ctxOk:
    ld hl, BGMToNESTrack
    add l
    ld l, a
    jr nc, .cNc
    inc h
.cNc:
    ld a, [hl] ; A = NES Track ID 1..30

.haveNesTrack:
    or a
    jr nz, .tOk
    inc a
.tOk:
    dec a ; 0..29
    ; Offset into P6TrackPtrTable = (tid - 1) * 6 = A*4 + A*2
    ld l, a
    ld h, 0
    add hl, hl ; *2
    ld d, h
    ld e, l
    add hl, hl ; *4
    add hl, de ; *6
    ld de, P6TrackPtrTable
    add hl, de

    ; Load CH1, CH2, CH3 base & active pointers
    ld a, [hl+]
    ld [wCh1Base], a
    ld [wCh1Ptr], a
    ld a, [hl+]
    ld [wCh1Base + 1], a
    ld [wCh1Ptr + 1], a

    ld a, [hl+]
    ld [wCh2Base], a
    ld [wCh2Ptr], a
    ld a, [hl+]
    ld [wCh2Base + 1], a
    ld [wCh2Ptr + 1], a

    ld a, [hl+]
    ld [wCh3Base], a
    ld [wCh3Ptr], a
    ld a, [hl]
    ld [wCh3Base + 1], a
    ld [wCh3Ptr + 1], a

    ld a, 1
    ld [wCh1Timer], a
    ld [wCh2Timer], a
    ld [wCh3Timer], a

    ; Configure GBC APU channel defaults (CH1 50% duty, CH2 25% duty, CH3 Wave ON)
    ld a, $80
    ldh [rNR11], a
    ld a, $40
    ldh [rNR21], a
    ld a, $80
    ldh [rNR30], a
    xor a ; silent keep-alive trigger on CH3 for 2-channel tracks (Prelude)
    ldh [rNR32], a
    ld a, $80
    ldh [rNR34], a
    ret

AudioSilenceAll:
    xor a
    ldh [rNR12], a
    ldh [rNR22], a
    ldh [rNR32], a
    ldh [rNR42], a
    ld [wCh1Timer], a
    ld [wCh2Timer], a
    ld [wCh3Timer], a
    ret

; ---------------------------------------------------------------------------
; AudioUpdateImpl - ticks CH1, CH2, CH3 every VBlank (60 Hz)
; ---------------------------------------------------------------------------
AudioUpdateImpl::
    ld a, [wCurrentBGM]
    cp BGM_NONE
    ret z

    ; --- CH1 (Pulse 1: NES Square 1) ---
    ld a, [wCh1Timer]
    or a
    jr z, .doCh2
    dec a
    ld [wCh1Timer], a
    jr nz, .doCh2
    call StepCh1

.doCh2:
    ; --- CH2 (Pulse 2: NES Square 2) ---
    ld a, [wCh2Timer]
    or a
    jr z, .doCh3
    dec a
    ld [wCh2Timer], a
    jr nz, .doCh3
    call StepCh2

.doCh3:
    ; --- CH3 (Wave: NES Triangle Bass) ---
    ld a, [wCh3Timer]
    or a
    ret z
    dec a
    ld [wCh3Timer], a
    ret nz
    jp StepCh3

; --- Step CH1 ---
StepCh1:
    ld a, [wCh1Ptr]
    ld l, a
    ld a, [wCh1Ptr + 1]
    ld h, a
.read:
    ld a, [hl+]
    cp $FF ; One-shot end
    jr z, .stop
    cp $FE ; Loop to base + offset16
    jr nz, .note
    ld e, [hl]
    inc hl
    ld d, [hl]
    ld a, [wCh1Base]
    add e
    ld l, a
    ld a, [wCh1Base + 1]
    adc d
    ld h, a
    jr .read
.note:
    ld b, a      ; pitch_idx (0=rest, 1..72)
    ld c, [hl]   ; dur_frames
    inc hl
    ld a, l
    ld [wCh1Ptr], a
    ld a, h
    ld [wCh1Ptr + 1], a
    ld a, c
    ld [wCh1Timer], a
    ld a, [wAudioTickCount]
    inc a
    ld [wAudioTickCount], a

    ld a, b
    or a
    jr z, .rest
    call LookupPulsePeriod ; DE = 11-bit period
    ld a, e
    ld [wCh1Freq], a
    ld a, d
    ld [wCh1Freq + 1], a
    ld a, $A0 ; vol 10, sustained NES square envelope
    ldh [rNR12], a
    ld a, e
    ldh [rNR13], a
    ld a, d
    or $80
    ldh [rNR14], a
    ret
.rest:
    ld a, $08 ; silent with DAC on (prevents real GBC DAC click!)
    ldh [rNR12], a
    ld a, $80
    ldh [rNR14], a
    ret
.stop:
    xor a
    ld [wCh1Timer], a
    ldh [rNR12], a
    ret

; --- Step CH2 ---
StepCh2:
    ld a, [wCh2Ptr]
    ld l, a
    ld a, [wCh2Ptr + 1]
    ld h, a
.read:
    ld a, [hl+]
    cp $FF
    jr z, .stop
    cp $FE
    jr nz, .note
    ld e, [hl]
    inc hl
    ld d, [hl]
    ld a, [wCh2Base]
    add e
    ld l, a
    ld a, [wCh2Base + 1]
    adc d
    ld h, a
    jr .read
.note:
    ld b, a
    ld c, [hl]
    inc hl
    ld a, l
    ld [wCh2Ptr], a
    ld a, h
    ld [wCh2Ptr + 1], a
    ld a, c
    ld [wCh2Timer], a

    ld a, b
    or a
    jr z, .rest
    call LookupPulsePeriod
    ld a, e
    ld [wCh2Freq], a
    ld a, d
    ld [wCh2Freq + 1], a
    ld a, $80 ; vol 8, sustained NES square envelope
    ldh [rNR22], a
    ld a, e
    ldh [rNR23], a
    ld a, d
    or $80
    ldh [rNR24], a
    ret
.rest:
    ld a, $08 ; silent with DAC on
    ldh [rNR22], a
    ld a, $80
    ldh [rNR24], a
    ret
.stop:
    xor a
    ld [wCh2Timer], a
    ldh [rNR22], a
    ret

; --- Step CH3 (Triangle Bass) ---
StepCh3:
    ld a, [wCh3Ptr]
    ld l, a
    ld a, [wCh3Ptr + 1]
    ld h, a
.read:
    ld a, [hl+]
    cp $FF
    jr z, .stop
    cp $FE
    jr nz, .note
    ld e, [hl]
    inc hl
    ld d, [hl]
    ld a, [wCh3Base]
    add e
    ld l, a
    ld a, [wCh3Base + 1]
    adc d
    ld h, a
    jr .read
.note:
    ld b, a
    ld c, [hl]
    inc hl
    ld a, l
    ld [wCh3Ptr], a
    ld a, h
    ld [wCh3Ptr + 1], a
    ld a, c
    ld [wCh3Timer], a

    ld a, b
    or a
    jr z, .rest
    call LookupWavePeriod
    ld a, e
    ld [wCh3Freq], a
    ld a, d
    ld [wCh3Freq + 1], a
    ld a, $40 ; 50% CH3 Wave output (-6.0 dBFS) — balanced below CH1 (-3.5 dBFS) lead melody!
    ldh [rNR32], a
    ld a, e
    ldh [rNR33], a
    ld a, d
    or $80
    ldh [rNR34], a
    ret
.rest:
    xor a
    ldh [rNR32], a
    ret
.stop:
    xor a
    ld [wCh3Timer], a
    ldh [rNR32], a
    ret

; Lookup 11-bit period from P6PulsePeriodLUT[A] -> DE
LookupPulsePeriod:
    ld l, a
    ld h, 0
    add hl, hl
    ld de, P6PulsePeriodLUT
    add hl, de
    ld e, [hl]
    inc hl
    ld d, [hl]
    ret

; Lookup 11-bit period from P6WavePeriodLUT[A] -> DE
LookupWavePeriod:
    ld l, a
    ld h, 0
    add hl, hl
    ld de, P6WavePeriodLUT
    add hl, de
    ld e, [hl]
    inc hl
    ld d, [hl]
    ret

; ---------------------------------------------------------------------------
; AudioPlaySFXImpl - All 14 FF2 Sound Effects on CH4 Noise (non-destructive!)
; Leaves CH1/CH2/CH3 music pointers & timers 100% intact so music resumes cleanly!
; ---------------------------------------------------------------------------
AudioPlaySFXImpl::
    ld [wSfxActive], a
    or a
    ret z
    cp 15
    ret nc
    ; Look up 4-byte CH4 Noise recipe: NR41 (len), NR42 (env), NR43 (poly), NR44 (trigger)
    dec a
    add a
    add a ; *4
    ld hl, P6SfxTable
    add l
    ld l, a
    jr nc, .sNc
    inc h
.sNc:
    ld a, [hl+]
    ldh [rNR41], a
    ld a, [hl+]
    ldh [rNR42], a
    ld a, [hl+]
    ldh [rNR43], a
    ld a, [hl]
    ldh [rNR44], a
    ret

; 14 FF2 SFX Recipes (CH4 Noise: NR41, NR42, NR43, NR44)
P6SfxTable:
    db $38, $B1, $12, $C0 ;  1: SFX_CURSOR    (crisp high tick)
    db $30, $C2, $22, $C0 ;  2: SFX_CONFIRM   (confirm chime burst)
    db $20, $F2, $55, $C0 ;  3: SFX_HIT       (sword impact punch)
    db $10, $E3, $36, $C0 ;  4: SFX_MAGIC     (shimmering spell whoosh)
    db $18, $D4, $14, $C0 ;  5: SFX_SAVE      (bright crystalline save)
    db $18, $E3, $21, $C0 ;  6: SFX_KEYWORD   (keyword learned chime)
    db $34, $A1, $44, $C0 ;  7: SFX_CANCEL    (low cancel blip)
    db $10, $F3, $67, $C0 ;  8: SFX_CRIT      (heavy critical slash)
    db $14, $C4, $11, $C0 ;  9: SFX_HEAL      (soft sparkle heal)
    db $24, $C2, $52, $C0 ; 10: SFX_DOOR      (wooden door creak)
    db $18, $D3, $23, $C0 ; 11: SFX_CHEST     (treasure chest open)
    db $08, $F4, $47, $C0 ; 12: SFX_ENCOUNTER (battle encounter sting)
    db $20, $B2, $34, $C0 ; 13: SFX_FLEE      (quick dash flee)
    db $10, $E4, $13, $C0 ; 14: SFX_GROWTH    (stat growth jingle)

; ---------------------------------------------------------------------------
; All 30 Transpiled NES FF2 Bank 13 Tracks + Exact 72-Note GBC Period LUTs
; ---------------------------------------------------------------------------
INCLUDE "p6_music_data.inc"
