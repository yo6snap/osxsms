; SPDX-FileCopyrightText: 2026 Olivier Parra
; SPDX-FileContributor: Claude (Anthropic)
; SPDX-License-Identifier: MIT
;
; Copper bars behind a ball, for the Master System: a still picture.
;
; The Amiga has a coprocessor, the copper, that can change a color on every
; line, while the beam goes down the screen. The Master System has none: here,
; the processor does this work. The color that it changes is the one of the
; border too, so the bars cross the whole television.
;
; python3 tools/assemble.py makes copper.ihx from this file and from
; copper.png, for the bench.

        .module copper
        .area   CODE (ABS)

data    = 0xBE                  ; the video chip: its memory and its colors
control = 0xBF                  ; its addresses, its registers and its status
beam    = 0x7E                  ; the line that it draws
sound   = 0x7F

lines   = 0xC000                ; in RAM: the color behind each line

        .org    0x0000
        di
        im      1
        ld      sp,#0xDFF0
        jp      start

; The interrupt of the video chip, at the start of each line
        .org    0x0038
        in      a,(control)     ; this read ends it
        ei
        ret

        .org    0x0066          ; the Pause button does nothing
        retn

; A value, then 0x80 and the number of its register
registers:
        .db     0x16,0x80       ; mode 4, and the interrupts of the lines
        .db     0x80,0x81       ; the screen off
        .db     0xFF,0x82       ; the map of the screen at 0x3800
        .db     0xFF,0x83
        .db     0xFF,0x84
        .db     0xFF,0x85       ; the sprites at 0x3F00
        .db     0xFB,0x86
        .db     0x00,0x87       ; the backdrop: color 16
        .db     0x00,0x88       ; no scrolling
        .db     0x00,0x89
        .db     0x00,0x8A       ; an interrupt on each line, not one out of n
registers_end:

start:  ld      a,#0x9F         ; silence on the four channels
1$:     out     (sound),a
        add     a,#0x20
        jr      nc,1$

        ld      hl,#registers
        ld      bc,#(registers_end-registers)*256+control
        otir

        ld      hl,#colors
        ld      de,#0xC010
        ld      bc,#16
        call    copy
        ld      hl,#map
        ld      de,#0x7800
        ld      bc,#32*24*2
        call    copy
        ld      hl,#tiles
        ld      de,#0x4000
        ld      bc,#tiles_end-tiles
        call    copy
        ld      hl,#no_sprites
        ld      de,#0x7F00
        ld      bc,#1
        call    copy

        ld      hl,#lines       ; black behind all the lines
        ld      de,#lines+1
        ld      bc,#191
        ld      (hl),b
        ldir

        ld      hl,#bars
bar:    ld      e,(hl)          ; its first line
        inc     hl
        ld      d,#0xC0
        ld      bc,#8           ; its colors, down to the middle
        ldir
        dec     hl
        ld      b,#7            ; then the same ones, backwards
1$:     dec     hl
        ld      a,(hl)
        ld      (de),a
        inc     de
        djnz    1$
        ld      c,#8
        add     hl,bc
        ld      a,(hl)
        or      a
        jr      nz,bar

; --- For each picture ---------------------------------------------------------

picture:
        in      a,(beam)        ; wait for line 200, under the picture
        cp      #200
        jr      nz,picture
        ld      a,#0xC0         ; the screen on
        out     (control),a
        ld      a,#0x81
        out     (control),a
        in      a,(control)     ; forget the interrupts of the past
        ei
        ld      hl,#lines+1
        ld      bc,#191*256+data
        halt                    ; line 0 begins

; A line lasts 228 cycles. After its interrupt, the beam reaches the picture in
; 25 cycles, then crosses it in 171 (the timings of MAME). The color of the next
; line goes out at cycle 214, when the beam has left the screen.

1$:     ld      a,#16
        out     (control),a
        ld      a,#0xC0
        out     (control),a
        ld      a,#7
2$:     dec     a
        jr      nz,2$
        outi
        halt                    ; the next line begins
        jr      nz,1$
        di
        jr      picture

; Copies BC bytes from HL to the address DE of the chip, plus 0x4000 to write in
; its memory, or 0xC000 in its colors.
copy:   ld      a,e
        out     (control),a
        ld      a,d
        out     (control),a
1$:     ld      a,(hl)
        out     (data),a
        inc     hl
        dec     bc
        ld      a,b
        or      c
        jr      nz,1$
        ret

no_sprites:
        .db     0xD0

; The bars, from the farthest one to the nearest one: 15 lines tall, the first
; one, then the colors down to the middle, 0b00BBGGRR. 0 ends the list.
bars:   .db     15, 0x01,0x01,0x02,0x02,0x03,0x17,0x2B,0x3F     ; red, hidden
        .db     7,  0x01,0x01,0x06,0x06,0x07,0x1B,0x2B,0x3F     ; orange
        .db     95, 0x11,0x11,0x22,0x22,0x33,0x37,0x3B,0x3F     ; magenta
        .db     16, 0x05,0x05,0x0A,0x0A,0x0F,0x1F,0x2F,0x3F     ; yellow
        .db     86, 0x10,0x10,0x20,0x20,0x30,0x35,0x3A,0x3F     ; blue
        .db     37, 0x04,0x04,0x08,0x08,0x0C,0x1D,0x2E,0x3F     ; green
        .db     64, 0x14,0x14,0x28,0x28,0x3C,0x3D,0x3E,0x3F     ; cyan
        .db     0

; The ball, the floor and the stars, from copper.png
colors: .incbin "colors.bin"
map:    .incbin "map.bin"
tiles:  .incbin "tiles.bin"
tiles_end:

; The header that the American console looks for. The bench writes the checksum.
        .org    0x7FF0
        .ascii  "TMR SEGA"
        .db     0,0, 0,0, 0,0,0
        .db     0x4C            ; an export console, 32 KB
