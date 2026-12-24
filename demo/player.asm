; SPDX-FileCopyrightText: 2026 Olivier Parra
; SPDX-FileContributor: Claude (Anthropic)
; SPDX-License-Identifier: MIT
;
; Plays the music of music.asm on the sound chip of the Master System.
;
; The program that includes this file defines music_ram, the address of
; MUSIC_RAM_SIZE free bytes in RAM. It calls:
;   music_start  once: silence, and the music is ready;
;   music_frame  once per picture, 60 times per second;
;   music_skip   for a voice, instead of music_frame: jumps over the silence that has
;                just started, whose rows are in B. voice.asm does it.
; They change AF, BC, DE, HL and IX. The program may read these two bytes after
; music_frame, then put them back to 0:
;   music_cue    the number of a voice: a silence starts now, 8 rows (48 pictures)
;                for the voice 1, and 16 rows for the voice 2;
;   music_hit    the last drum: 1 kick, 2 snare, 3 closed hat, 4 open hat,
;                5 soft snare, 6 crash.
;
; The player only writes what changes. So a program that plays something else on
; the squares 1 and 2 leaves them silent when it ends.

music_port      = 0x7F

; --- The sounds with a role, and the rules of the bass ------------------------

M_ECHO          = 0
M_SLAP          = 1             ; a low bass that lasts one row, or comes back after a drum
M_BASS          = 2             ; the other ones
M_BASS_UP       = 3             ; the same, from C2 up
M_HIGH          = 8             ; from this sound on, the bass plays on the third square
M_UP_FROM       = 8             ; C2, for the bass
M_ECHO_LEVEL    = 5             ; an echo is softer than its note
M_DRUM_LIMIT    = 6             ; a low bass does not wait longer for a drum
M_LOW_PLACE     = 31            ; from a note of the bass to its place in the periods
M_HIGH_PLACE    = 256-17        ; the same, on the third square: 17 places down

; --- In RAM: the four tracks --------------------------------------------------

; What a track needs to read its codes
MT_KIND         = 0             ; 0: a square, 1: the bass, 2: the drums
MT_START        = 1
MT_AT           = 3             ; where its next code is
MT_LENGTH       = 5
MT_LEVEL        = 6
MT_SOUND        = 7
MT_BASE         = 8
MT_NOTE         = 9             ; the last two notes: an echo plays them again
MT_BEFORE       = 10
MT_BACK         = 11            ; where a shared pattern returns; 0: not in a pattern
MT_LOOP         = 13            ; where a loop starts...
MT_TIMES        = 15            ; ... and how many times are left
MT_CYCLE        = 16            ; a list of sounds, 0: none; then the next one
MT_CYCLE_AT     = 18
MT_ACCENT       = 20            ; a list of attenuations; then the next one
MT_ACCENT_AT    = 22

; What it has read: its next event
MT_ROWS         = 24            ; the rows before it starts, or before the next reading
MT_EVENT        = 25            ; 0: none, 1: a note or a drum, 2: silence
MT_NEXT         = 26            ; its place, its sound and its level; for a drum, its number first

; Its voice: the note that sounds
MV_PLACE        = 29            ; in the table of periods
MV_SOUND        = 30
MV_LEFT         = 31            ; the pictures before the next volume; m_volume reads this
MV_VOLUME_AT    = 32            ; field and the three next ones, in this order
MV_LEVEL        = 34
MV_VOLUME       = 35            ; the attenuation, with the level
MV_ON           = 36
MV_MOVES        = 37            ; 0: the arpeggio and the pitch are over
MV_ARP_AT       = 38            ; m_step reads a pointer, then the last value
MV_ARP          = 40
MV_PITCH_AT     = 41
MV_PITCH        = 43
MT_SIZE         = 44

music_track_1   = music_ram
music_track_2   = music_track_1+MT_SIZE
music_track_3   = music_track_2+MT_SIZE
music_track_4   = music_track_3+MT_SIZE

music_cue       = music_track_4+MV_PLACE        ; the drums have no voice: this room is free
music_hit       = music_cue+1
m_next_cue      = music_cue+2
m_timer         = music_cue+3                   ; the pictures before the next row
m_odd           = music_cue+4                   ; 1: the next row is an odd one
m_speeds        = music_cue+5                   ; the pictures of the even rows, of the odd rows
m_low           = music_cue+7                   ; 1: the bass lives on the noise
m_held          = music_cue+8                   ; 1: a drum makes the bass wait
m_noise_is      = music_cue+9                   ; what the register of the noise holds
m_noise_at      = music_cue+10                  ; the noise of a drum; 0: none
m_noise_now     = music_cue+12                  ; its current byte...
m_noise_left    = music_cue+13                  ; ... and the pictures before the next one
m_tone_at       = music_cue+14                  ; the body of a drum, on the third square; 0: none
m_loud          = music_cue+16                  ; the level of the drum
m_age           = music_cue+17                  ; the pictures since it started

MUSIC_RAM_SIZE  = 3*MT_SIZE+MV_PLACE+18

; --- Starts the music from its beginning --------------------------------------

music_start:
        ld      a,#0x9F         ; silence on the four channels
1$:     out     (music_port),a
        add     a,#0x20
        jr      nc,1$
        ld      hl,#music_ram
        ld      de,#music_ram+1
        ld      bc,#MUSIC_RAM_SIZE-1
        ld      (hl),#0
        ldir
        ld      ix,#music_track_1
        ld      hl,#music_square_1
        ld      b,#0
        call    2$
        ld      hl,#music_square_2
        call    2$
        ld      hl,#music_bass
        inc     b
        call    2$
        ld      hl,#music_drums
        inc     b
        call    2$
        ld      a,#4            ; the four tracks read their first event
3$:     push    af
        call    m_ahead
        pop     af
        dec     a
        jr      nz,3$
        inc     a
        ld      (m_timer),a
        ld      (m_low),a
        ret
2$:     ld      MT_KIND(ix),b
        ld      MT_START(ix),l
        ld      MT_START+1(ix),h
        ld      MT_AT(ix),l
        ld      MT_AT+1(ix),h
        ld      MT_ROWS(ix),#1
        ld      de,#MT_SIZE
        add     ix,de
        ret

; --- Jumps over the rest of the silence of a voice, B rows in all --------------

; The music is then in the last picture of this silence: the next row is ready.
music_skip:
        dec     b
        ld      a,#0x9F         ; an echo may still sound there
        out     (music_port),a
        ld      a,#0xBF
        out     (music_port),a
        xor     a
        ld      (music_track_1+MV_ON),a
        ld      (music_track_2+MV_ON),a
        ld      (music_track_3+MV_ON),a
        ld      (m_noise_at+1),a        ; the last drum is over
        ld      (m_tone_at+1),a
        ld      (m_held),a
        inc     a
        ld      (m_timer),a
        ld      a,(m_odd)
        xor     b
        and     #1
        ld      (m_odd),a
        ld      ix,#music_track_1
        ld      c,#4
1$:     push    bc              ; each track jumps over B rows
2$:     ld      a,MT_ROWS(ix)
        dec     a
        sub     b
        jr      nc,3$
        cpl                     ; it reads before the end: another silence
        ld      b,a
        push    bc
        call    m_read
        pop     bc
        ld      MT_EVENT(ix),#0
        dec     MT_ROWS(ix)
        jr      2$
3$:     inc     a
        ld      MT_ROWS(ix),a
        dec     a
        call    z,m_read        ; its first event after the silence
        ld      de,#MT_SIZE
        add     ix,de
        pop     bc
        dec     c
        jr      nz,1$
        ret

; --- One picture --------------------------------------------------------------

; The next step of an arpeggio or of a pitch, in A. AT: its pointer, then its last
; value. B counts the ones that still move.
        .macro  m_step  at,?value,?last,?done
        ld      hl,(at)
        ld      a,(hl)
        cp      #0x80
        jr      c,value
        jr      z,last          ; 0x80: the last value, for ever
        cp      #0xC0
        jr      nc,value
        call    m_back          ; 0x81-0xBF: some bytes back
value:  inc     hl
        ld      (at),hl
        ld      (at+2),a
        inc     b
        jr      done
last:   ld      a,(at+2)
done:
        .endm

; Writes the period of the voice of a track in its channel, 0x80, 0xA0 or 0xC0, if it moves
        .macro  m_sing  track,channel,?plain,?still
        ld      a,(track+MV_MOVES)
        or      a
        jr      z,still
        ld      b,#0
        m_step  track+MV_ARP_AT
        ld      c,a
        m_step  track+MV_PITCH_AT
        ld      d,a
        ld      a,b
        ld      (track+MV_MOVES),a
        ld      a,(track+MV_PLACE)
        add     a,c
        ld      l,a
        ld      h,#0
        add     hl,hl
        ld      bc,#music_periods
        add     hl,bc
        ld      a,(hl)
        inc     hl
        ld      h,(hl)
        ld      l,a
        ld      a,d             ; the pitch has a sign
        or      a
        jr      z,plain
        ld      e,a
        rla
        sbc     a,a
        ld      d,a
        add     hl,de
plain:  ld      a,l
        and     #0x0F
        or      #channel
        out     (music_port),a
        ld      a,l
        and     #0xF0
        or      h
        rrca
        rrca
        rrca
        rrca
        out     (music_port),a
still:
        .endm

music_frame:
        ld      hl,#m_timer
        dec     (hl)
        jr      z,1$
        ld      a,(hl)          ; the last four pictures of a row: the tracks read ahead
        cp      #5
        call    c,m_ahead
        jr      2$
1$:     call    m_row

2$:     ld      a,(music_track_1+MV_ON)
        or      a
        jp      z,3$
        m_sing  music_track_1,0x80
        ld      hl,#music_track_1+MV_LEFT
        dec     (hl)
        jr      nz,3$
        call    m_volume
        or      #0x90
        out     (music_port),a

3$:     ld      a,(music_track_2+MV_ON)
        or      a
        jp      z,4$
        m_sing  music_track_2,0xA0
        ld      hl,#music_track_2+MV_LEFT
        dec     (hl)
        jr      nz,4$
        call    m_volume
        or      #0xB0
        out     (music_port),a
4$:

; The drums and the bass share the third square and the noise.
; D and E: the attenuations of these two channels

        ld      de,#0x0F0F
        ld      hl,(m_tone_at)  ; the body of a drum
        ld      a,h
        or      a
        jr      z,6$
        ld      a,(hl)
        inc     a
        jr      z,5$            ; 0xFF: its end
        dec     a
        inc     hl
        ld      (m_tone_at),hl
        ld      c,a
        and     #0x07
        call    m_louder
        ld      d,a
        ld      a,c
        rrca
        rrca
        and     #0x3E           ; twice its note
        ld      c,a
        ld      b,#0
        ld      hl,#music_periods
        add     hl,bc
        ld      c,(hl)
        inc     hl
        ld      b,(hl)
        call    m_third_square
        jr      6$
5$:     ld      (m_tone_at+1),a
        ld      a,(m_low)
        or      a
        call    z,m_release     ; a high bass comes back

6$:     ld      a,(m_noise_at+1)        ; the noise of a drum
        or      a
        jr      z,12$
        ld      a,(m_noise_left)
        or      a
        jr      nz,7$
        ld      hl,(m_noise_at)
        ld      a,(hl)
        inc     hl
        ld      (m_noise_at),hl
        ld      (m_noise_now),a
        and     #0x03
        inc     a
7$:     dec     a
        ld      (m_noise_left),a
        ld      a,(m_noise_now)
        ld      c,a
        inc     a
        jr      z,11$           ; 0xFF: its end
        ld      hl,#m_age
        ld      a,(hl)
        inc     (hl)
        cp      #M_DRUM_LIMIT
        jr      nz,8$
        ld      a,(music_track_3+MV_ON)
        ld      hl,#m_low
        and     (hl)
        jr      nz,11$          ; a low bass has waited enough
8$:     ld      a,c
        rrca
        rrca
        and     #0x03
        add     a,#4            ; white noise, at one of the three speeds...
        call    m_noise
        ld      a,c
        and     #0x0C
        cp      #0x0C
        jr      nz,9$
        push    bc
        ld      bc,#7           ; ... or at the pace of the third square
        call    m_third_square
        pop     bc
9$:     ld      a,c
        rrca
        rrca
        rrca
        rrca
        and     #0x0F
        call    m_louder
        ld      e,a
        jr      12$
11$:    xor     a
        ld      (m_noise_at+1),a
        ld      a,(m_low)
        or      a
        call    nz,m_release    ; a low bass comes back

12$:    ld      a,(m_held)      ; the bass
        ld      hl,#music_track_3+MV_ON
        cp      (hl)
        jp      nc,15$          ; it is silent, or it waits
        push    de
        m_sing  music_track_3,0xC0
        ld      hl,#music_track_3+MV_LEFT
        dec     (hl)
        call    z,m_volume
        pop     de
        ld      a,(m_low)
        or      a
        jr      z,14$
        ld      a,#3            ; periodic noise, at the pace of the third square
        call    m_noise
        ld      a,(music_track_3+MV_VOLUME)
        ld      e,a
        jr      15$
14$:    ld      a,(music_track_3+MV_VOLUME)
        ld      d,a
15$:    ld      a,d
        or      #0xD0
        out     (music_port),a
        ld      a,e
        or      #0xF0
        out     (music_port),a
        ret

; --- Small steps of a picture

; The end of m_step: HL goes back by A-0x80 bytes. Returns the byte that is there.
m_back: sub     #0x80
        ld      e,a
        ld      a,l
        sub     e
        ld      l,a
        jr      nc,1$
        dec     h
1$:     ld      a,(hl)
        ret

; The next volume of a voice. HL: its MV_LEFT. Returns the attenuation in A.
m_volume:
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      a,(de)
        or      a
        jr      nz,2$
        inc     de              ; 0: some bytes back
        ld      a,(de)
        dec     de
        ld      c,a
        ld      a,e
        sub     c
        ld      e,a
        jr      nc,1$
        dec     d
1$:     ld      a,(de)
2$:     ld      c,a
        and     #0x0F           ; for how many pictures; 0: for ever
        jr      z,3$
        inc     de
        ld      (hl),d
        dec     hl
        ld      (hl),e
        dec     hl
        ld      (hl),a
        inc     hl
        inc     hl
3$:     ld      a,c
        rrca
        rrca
        rrca
        rrca
        and     #0x0F
        inc     hl
        add     a,(hl)          ; MV_LEVEL
        cp      #16
        jr      c,4$
        ld      a,#15
4$:     inc     hl
        ld      (hl),a          ; MV_VOLUME
        ret

; A drum is over: the note of the bass that was waiting starts again
m_release:
        ld      hl,#m_held
        ld      a,(hl)
        or      a
        ret     z
        ld      (hl),#0
        ld      ix,#music_track_3
        ld      a,(m_low)
        or      a
        ld      a,#M_SLAP
        jr      nz,m_macros
        ld      a,MV_SOUND(ix)

; Starts the volumes, the arpeggio and the pitch of the sound A, on the track IX.
; Leaves DE as it is.
m_macros:
        ld      l,a
        ld      h,#0
        ld      c,l
        ld      b,h
        add     hl,hl
        add     hl,bc
        ld      bc,#music_sounds
        add     hl,bc
        ld      MV_LEFT(ix),#1
        ld      MV_MOVES(ix),#1
        ld      a,(hl)
        inc     hl
        add     a,#<music_volumes
        ld      MV_VOLUME_AT(ix),a
        ld      a,#>music_volumes
        adc     a,#0
        ld      MV_VOLUME_AT+1(ix),a
        ld      a,(hl)
        inc     hl
        add     a,#<music_arpeggios
        ld      MV_ARP_AT(ix),a
        ld      a,#>music_arpeggios
        adc     a,#0
        ld      MV_ARP_AT+1(ix),a
        ld      a,(hl)
        add     a,#<music_pitches
        ld      MV_PITCH_AT(ix),a
        ld      a,#>music_pitches
        adc     a,#0
        ld      MV_PITCH_AT+1(ix),a
        ret

; Adds the level of the drum to the attenuation A
m_louder:
        ld      hl,#m_loud
        add     a,(hl)
        cp      #16
        ret     c
        ld      a,#15
        ret

; Writes A in the register of the noise, only when it changes: each write starts
; the noise again
m_noise:
        ld      hl,#m_noise_is
        cp      (hl)
        ret     z
        ld      (hl),a
        or      #0xE0
        out     (music_port),a
        ret

; Writes the period BC of the third square
m_third_square:
        ld      a,c
        and     #0x0F
        or      #0xC0
        out     (music_port),a
        ld      a,c
        and     #0xF0
        or      b
        rrca
        rrca
        rrca
        rrca
        out     (music_port),a
        ret

; --- A new row: the events that the tracks have read start --------------------

m_row:  ld      hl,#m_odd
        ld      a,(hl)
        xor     #1
        ld      (hl),a
        inc     hl              ; the speed of the even rows, then of the odd ones
        jr      nz,1$
        inc     hl
1$:     ld      a,(hl)
        ld      (m_timer),a
        ld      hl,#m_next_cue
        ld      a,(hl)
        or      a
        jr      z,2$
        ld      (hl),#0
        ld      (music_cue),a

2$:     ld      ix,#music_track_1
        call    m_event
        ld      a,#0x9F
        jr      nz,3$
        out     (music_port),a
3$:     ld      ix,#music_track_2
        call    m_event
        ld      a,#0xBF
        jr      nz,4$
        out     (music_port),a

4$:     ld      ix,#music_track_3
        call    m_event
        jr      z,6$
        jr      nc,8$           ; no event
        xor     a
        ld      (m_held),a
        ld      a,MV_SOUND(ix)
        cp      #M_HIGH
        ld      a,#0
        jr      nc,5$
        ld      (m_noise_at+1),a        ; a low bass takes the noise back
        inc     a
5$:     ld      (m_low),a
        jr      8$
6$:     ld      a,(m_low)               ; silence
        or      a
        jr      z,8$
        xor     a
        ld      (m_noise_at+1),a
        ld      (m_held),a

8$:     ld      ix,#music_track_4
        dec     MT_ROWS(ix)
        ld      a,MT_EVENT(ix)
        or      a
        ret     z
        ld      MT_EVENT(ix),#0
        ld      a,MT_NEXT+2(ix) ; a drum
        ld      (m_loud),a
        xor     a
        ld      (m_noise_left),a
        ld      (m_age),a
        ld      a,MT_NEXT(ix)
        inc     a
        ld      (music_hit),a
        dec     a
        ld      c,a
        add     a,a
        add     a,c
        ld      c,a
        ld      b,#0
        ld      hl,#music_kit
        add     hl,bc
        ld      a,(m_low)       ; two noises: over a low bass, over a high one
        ld      d,a
        or      a
        ld      c,(hl)
        inc     hl
        jr      nz,9$
        ld      c,(hl)
9$:     inc     hl
        ld      a,(hl)
        ld      hl,#music_kit_lists
        add     hl,bc
        ld      (m_noise_at),hl
        ld      c,a             ; its body, if it has one
        inc     a
        jr      z,10$
        ld      hl,#music_kit_lists
        add     hl,bc
        ld      (m_tone_at),hl
        ld      a,#1            ; the bass waits when it needs the same channel
        jr      11$
10$:    ld      (m_tone_at+1),a
        ld      a,d
11$:    ld      (m_held),a
        ret

; Starts the event of the track IX. Returns C for a note, Z for a silence, and
; neither when there is none.
m_event:
        dec     MT_ROWS(ix)
        ld      a,MT_EVENT(ix)
        dec     a
        jr      z,1$
        dec     a
        jr      nz,2$
        ld      MT_EVENT(ix),a
        ld      MV_ON(ix),a
        ret
1$:     ld      MT_EVENT(ix),a
        ld      a,MT_NEXT(ix)
        ld      MV_PLACE(ix),a
        ld      a,MT_NEXT+2(ix)
        ld      MV_LEVEL(ix),a
        ld      MV_ON(ix),#1
        ld      a,MT_NEXT+1(ix)
        ld      MV_SOUND(ix),a
        call    m_macros
        or      #1              ; not Z...
        scf                     ; ... and C
        ret
2$:     or      a               ; not Z, not C
        ret

; --- Reading ahead ------------------------------------------------------------

; The track A, from 1 to 4, reads its next event during the last row of the one
; that it plays
m_ahead:
        ld      ix,#music_track_1-MT_SIZE
        ld      de,#MT_SIZE
1$:     add     ix,de
        dec     a
        jr      nz,1$
        ld      a,MT_ROWS(ix)
        dec     a
        ret     nz
m_read: ld      l,MT_AT(ix)
        ld      h,MT_AT+1(ix)

m_next: ld      a,(hl)          ; codes, until one that lasts
        inc     hl
        cp      #0x40
        jp      c,m_note
        cp      #0x50
        jr      c,m_length
        cp      #0x60
        jr      c,m_level
        cp      #0x90
        jr      c,m_sound
        cp      #0x98
        jp      c,m_rest
        cp      #0xA0
        jp      c,m_echo
        sub     #0xC0
        jr      c,m_pattern
        cp      #0x30
        jr      nc,m_command

        ld      MT_BASE(ix),a   ; C0-EF: the base of the notes; the lists start again
        ld      a,MT_CYCLE(ix)
        ld      MT_CYCLE_AT(ix),a
        ld      a,MT_CYCLE+1(ix)
        ld      MT_CYCLE_AT+1(ix),a
        ld      a,MT_ACCENT(ix)
        ld      MT_ACCENT_AT(ix),a
        ld      a,MT_ACCENT+1(ix)
        ld      MT_ACCENT_AT+1(ix),a
        jr      m_next

m_length:                       ; 40-4F
        sub     #0x3F
        ld      MT_LENGTH(ix),a
        jr      m_next

m_level:                        ; 50-5F
        sub     #0x50
        ld      MT_LEVEL(ix),a
        jr      m_next

m_sound:                        ; 60-8F: one sound, no more list
        sub     #0x60
        ld      MT_SOUND(ix),a
        ld      MT_CYCLE+1(ix),#0
        jr      m_next

m_pattern:                      ; A0-BF: goes to a shared pattern
        add     a,#0x20
        ld      MT_BACK(ix),l
        ld      MT_BACK+1(ix),h
        ld      hl,#music_patterns
        call    m_address
        ex      de,hl
        jr      m_next

m_command:
        sub     #0x30
        jr      z,m_end         ; F0
        dec     a
        jr      z,m_cycle       ; F1
        dec     a
        jr      z,m_accents     ; F2
        dec     a
        jr      z,m_loop        ; F3
        dec     a
        jr      z,m_again       ; F4
        dec     a
        jr      z,m_speed       ; F5
        dec     a
        jr      z,m_cue         ; F6
        ld      a,MT_LENGTH(ix) ; F7: the last note goes on
        jp      m_wait

m_end:  ld      a,MT_BACK+1(ix) ; the end of a pattern...
        or      a
        jr      z,1$
        ld      h,a
        ld      l,MT_BACK(ix)
        ld      MT_BACK+1(ix),#0
        jp      m_next
1$:     ld      l,MT_START(ix)  ; ... or of the song: it starts again
        ld      h,MT_START+1(ix)
        jp      m_next

m_cycle:
        call    m_list
        ld      MT_CYCLE(ix),e
        ld      MT_CYCLE+1(ix),d
        ld      MT_CYCLE_AT(ix),e
        ld      MT_CYCLE_AT+1(ix),d
        jp      m_next

m_accents:
        call    m_list
        ld      MT_ACCENT(ix),e
        ld      MT_ACCENT+1(ix),d
        ld      MT_ACCENT_AT(ix),e
        ld      MT_ACCENT_AT+1(ix),d
        jp      m_next

m_loop: ld      a,(hl)
        inc     hl
        ld      MT_TIMES(ix),a
        ld      MT_LOOP(ix),l
        ld      MT_LOOP+1(ix),h
        jp      m_next

m_again:
        dec     MT_TIMES(ix)
        jp      z,m_next
        ld      l,MT_LOOP(ix)
        ld      h,MT_LOOP+1(ix)
        jp      m_next

m_speed:
        ld      a,(hl)
        inc     hl
        ld      (m_speeds),a
        ld      a,(hl)
        inc     hl
        ld      (m_speeds+1),a
        xor     a
        ld      (m_odd),a
        jp      m_next

m_cue:  ld      a,(hl)
        inc     hl
        ld      (m_next_cue),a
        jp      m_next

; DE: the list whose number is at (HL)
m_list: ld      a,(hl)
        inc     hl
        push    hl
        ld      hl,#music_cycles
        call    m_address
        pop     hl
        ret

; DE: the word A of the table HL
m_address:
        add     a,a
        ld      e,a
        ld      d,#0
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ret

m_note: ld      c,a             ; 00-3F: a note, or a drum
        ld      a,MT_KIND(ix)
        cp      #2
        jp      z,m_drum
        ld      a,MT_NOTE(ix)
        ld      MT_BEFORE(ix),a
        ld      a,MT_BASE(ix)
        add     a,c
        ld      MT_NOTE(ix),a
        ld      a,MT_LENGTH(ix)
        call    m_wait
        ld      a,MT_CYCLE+1(ix)        ; the next sound of a list
        or      a
        jr      z,2$
        ld      h,a
        ld      l,MT_CYCLE_AT(ix)
        ld      h,MT_CYCLE_AT+1(ix)
        ld      a,(hl)
        ld      MT_SOUND(ix),a
        inc     hl
        ld      a,(hl)
        inc     a
        jr      nz,1$
        ld      l,MT_CYCLE(ix)
        ld      h,MT_CYCLE+1(ix)
1$:     ld      MT_CYCLE_AT(ix),l
        ld      MT_CYCLE_AT+1(ix),h
2$:     ld      l,MT_ACCENT_AT(ix)      ; its accent: there is always a list
        ld      h,MT_ACCENT_AT+1(ix)
        ld      a,(hl)
        add     a,MT_LEVEL(ix)
        ld      b,a
        inc     hl
        ld      a,(hl)
        inc     a
        jr      nz,3$
        ld      l,MT_ACCENT(ix)
        ld      h,MT_ACCENT+1(ix)
3$:     ld      MT_ACCENT_AT(ix),l
        ld      MT_ACCENT_AT+1(ix),h
        ld      c,MT_NOTE(ix)
        ld      a,MT_SOUND(ix)
        cp      #M_BASS
        jr      nz,m_event_is
        ld      a,MT_LENGTH(ix)         ; the low bass chooses its attack
        dec     a
        ld      a,#M_SLAP
        jr      z,m_event_is
        ld      a,c
        cp      #M_UP_FROM
        ld      a,#M_BASS
        jr      c,m_event_is
        ld      a,#M_BASS_UP

; The next event is the note C, with the sound A and the attenuation B
m_event_is:
        ld      MT_EVENT(ix),#1
        ld      MT_NEXT+1(ix),a
        ld      MT_NEXT+2(ix),b
        cp      #M_HIGH
        ld      a,MT_KIND(ix)
        dec     a
        ld      a,c
        jr      nz,2$           ; a square
        jr      nc,1$
        add     a,#M_LOW_PLACE
        jr      2$
1$:     add     a,#M_HIGH_PLACE
2$:     ld      MT_NEXT(ix),a
        ret

m_echo: ld      c,a             ; 98-9F: the last note again, or the one before
        and     #0x03
        inc     a
        call    m_wait
        ld      a,MT_LEVEL(ix)
        add     a,#M_ECHO_LEVEL
        ld      b,a
        bit     2,c
        ld      c,MT_NOTE(ix)
        jr      z,1$
        ld      c,MT_BEFORE(ix)
1$:     xor     a               ; M_ECHO
        jr      m_event_is

m_rest: sub     #0x8F           ; 90-97: silence; after a drum, it rings
        ld      c,a
        ld      a,MT_KIND(ix)
        cp      #2
        ld      a,c
        jr      z,m_wait
        ld      MT_EVENT(ix),#2

; The track sleeps A rows, after the one that is not over
m_wait: inc     a
        ld      MT_ROWS(ix),a
        ld      MT_AT(ix),l
        ld      MT_AT+1(ix),h
        ret

m_drum: ld      a,c             ; a drum: its number and its rows
        and     #0x07
        inc     a
        call    m_wait
        ld      MT_EVENT(ix),#1
        ld      a,c
        rrca
        rrca
        rrca
        and     #0x07
        ld      MT_NEXT(ix),a
        ld      a,MT_LEVEL(ix)
        ld      MT_NEXT+2(ix),a
        ret
