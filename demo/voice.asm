; SPDX-FileCopyrightText: 2026 Olivier Parra
; SPDX-FileContributor: Claude (Anthropic)
; SPDX-License-Identifier: MIT
;
; Speaks with the sound chip of the Master System, during a silence of the music.
; On the shortest period, a square becomes a level that follows its volume: the
; three of them make a new level every two lines of the screen, 7,850 per second.
;
; The picture stays meanwhile: on each line, a voice also writes two colors of the
; next one. The table pages tells where they are.
;
;   voice_say    A: the number of the voice, the one that music_cue gave.
; It starts with a picture, and returns at the end of the one before the last of
; the silence. The program calls music_skip, and shows the last one itself.
;
; All the times are those of a console at 60 Hz: 262 lines of 228 cycles.

voice_port      = 0x7F

; A voice, part after part: where its samples are, and how many bytes. Or a level that
; holds, for a number of lines: the address is then 0, or a number for voice_action,
; which works while the beam is under the picture. The length 0 is the end.
voice_1:
        .dw     voice_rise,32
        .dw     0,175           ; so that the next two silences meet the end of a picture
        .dw     voice_copper_1,755
        .dw     1,120           ; COCO
        .dw     voice_copper_1,755
        .dw     2,120           ; COPPER
        .dw     voice_copper_1,755
        .dw     0,712
        .dw     voice_copper_2,436
        .dw     voice_fall,32
        .dw     0,0
voice_2:
        .dw     voice_rise,32
        .dw     0,58
        .dw     voice_access_1,634
        .dw     0,832
        .dw     voice_access_2,1424
        .dw     0,2104
        .dw     3,400           ; GRANTED
        .dw     voice_granted_1,1173
        .dw     0,628
        .dw     voice_granted_2,1048
        .dw     voice_fall,32
        .dw     4,3300          ; music_skip
        .dw     0,0

; --- Pieces whose time is known -----------------------------------------------

; Two colors of the next line, in 123 cycles. D' is the page of pages. AF stays as it is.
; The number of the page that it gives is also the first color to write, since the chip only
; reads 5 bits of it: 0xD0 for 16 and 17, the sky; 0xC0 for 0 and 1, the squares of the floor;
; 0xCF for 15, which nobody sees, and 16, the borders of the floor.
        .macro  v_line
        ex      af,af'
        exx
        in      a,(beam)
        ld      l,a
        ld      h,d
        ld      h,(hl)
        inc     a
        add     a,a
        ld      l,a
        ld      a,h
        nop
        out     (control),a
        ld      a,#0xC0
        out     (control),a
        outi
        outi
        exx
        ex      af,af'
        .endm

; Sends the level whose place is in A, in 66 cycles: a volume for each square
        .macro  v_level
        ld      e,a
        ld      a,(de)
        out     (voice_port),a
        inc     e
        ld      a,(de)
        out     (voice_port),a
        inc     e
        ld      a,(de)
        out     (voice_port),a
        .endm

; --- A voice ------------------------------------------------------------------

; Once it has started, this code has no free time: each path from one v_line to the
; next one lasts 105 cycles, and a line 228. So the samples and the colors never move.

voice_say:
        ld      ix,#voice_1
        cp      #1
        jr      z,1$
        ld      ix,#voice_2
1$:     exx
        ld      d,#>pages
        ld      c,#data
        exx
        ld      hl,#voice_start
        ld      bc,#6*256+voice_port
        otir
        ld      bc,#1
        jr      voice_wait

; Under the picture, there is no color to write: something else can happen. The beam
; draws the line 192, and the level holds. 38 cycles are over
voice_under:
        ld      a,l
        or      a
        jp      nz,1$
        wait    1               ; nothing: 35 cycles
        ld      a,#0
        jp      voice_held
1$:     push    bc
        push    ix
        call    voice_action
        pop     ix
        pop     hl
        ld      bc,#-71         ; the 70 lines under the picture, and the line 0
        add     hl,bc
        ld      b,h
        ld      c,l

voice_wait:
        ld      l,#0
        ld      d,#>voice_levels
        in      a,(control)     ; forget the interrupts of the past
        ei
        halt                    ; the line 0 started 34 cycles ago, or up to 38
        wait    5               ; 86: the colors go out from the cycle 203 on
        nop
        v_line
        jp      voice_hold

; The level holds, for BC lines. 10 cycles are over, like after each v_line
voice_hold:
        in      a,(beam)
        cp      #192
        jp      z,voice_under
        wait    2
        ld      a,#0
        jr      voice_held
voice_held:
        dec     bc
        ld      a,b
        or      c
        v_line
        jp      nz,voice_hold

; The next part of the voice, in two lines
voice_part:
        ld      l,0(ix)
        ld      h,1(ix)
        ld      c,2(ix)
        ld      b,3(ix)
        ld      a,#0
        jr      1$
1$:     v_line
        ld      a,b
        or      c
        jp      z,voice_end
        ld      de,#4
        add     ix,de
        ld      d,#>voice_levels
        wait    1
        ld      a,#0
        jr      2$
2$:     jp      3$
3$:     ld      a,h             ; not an address: the level holds
        or      a
        v_line
        jp      z,voice_hold

; A byte: two samples, in four lines
voice_byte:
        ld      a,(hl)
        and     #0xF0
        rrca
        rrca
        v_level
        ld      a,#0
        v_line
        wait    6
        ld      a,#0
        v_line
        jp      1$
1$:     ld      a,(hl)
        and     #0x0F
        rlca
        rlca
        v_level
        ld      a,#0
        v_line
        cpi                     ; the next byte
        jp      po,2$
        wait    4
        ld      a,(word)
        v_line
        jp      voice_byte
2$:     wait    4               ; that was the last one
        ld      a,(word)
        v_line
        jp      voice_part

; The end: silence, then the last lines of the picture. 18 cycles are over
voice_end:
        ld      a,#0x9F
        out     (voice_port),a
        ld      a,#0xBF
        out     (voice_port),a
        ld      a,#0xDF
        out     (voice_port),a
        wait    1
        ld      a,#0
        nop
        nop
        v_line
        jp      1$
1$:     wait    4
        ld      a,#0
        nop
        in      a,(beam)
        cp      #191
        v_line
        jp      nz,1$
        ret

voice_start:                    ; the period 1, on the three squares
        .db     0x81,0x00, 0xA1,0x00, 0xC1,0x00
