; SPDX-FileCopyrightText: 2026 Olivier Parra
; SPDX-FileContributor: Claude (Anthropic)
; SPDX-License-Identifier: MIT
;
; Copper, a demo for the Master System: 32 KB, 60 pictures per second.
;
; The Amiga has a coprocessor, the copper, that can change a color on every
; line, while the beam goes down the screen. The Master System has none: here,
; the processor does this work. On each line of the sky, it writes two colors and
; a scrolling; on each line of the floor, four colors. It has the time of the
; vertical blanking, 70 lines, for all the rest.
;
; The colors:
;       0, 1    the squares of the floor
;       2, 3    the same squares, in the shadow
;       16      the sky and the bars, then the borders beside the floor and under it
;       17      the stars and the letters
;       18      the black around the letters
;       19      the light on the message
;       20-31   the ball
;
; configure and make build copper.sms.

        .module copper
        .area   CODE (ABS)

        .include "art.inc"

data    = 0xBE                  ; the video chip: its memory and its colors
control = 0xBF                  ; its addresses, its registers and its status
beam    = 0x7E                  ; the line that it draws

MAP     = 0x7800                ; where to write in its memory: the map of the screen
SPRITES = 0x7F00

; --- In RAM -------------------------------------------------------------------

squares = 0xC000                ; for the next voice: the colors 0 and 1 of the lines 129 to 191, then 128
squares_left = 0xC086           ; the last ones that must still change, or 0
intro   = 0xC088                ; the pictures to show before the music
word    = 0xC089                ; the voice that speaks
phase   = 0xC08A                ; 0 to 191: the turn of the bars, and half of the way of the ball
way     = 0xC08B                ; the half of this way: 0 on the right, 0xFF on the left
floor   = 0xC08C                ; how far the floor has come: 0 to 31, times 8
ball_x  = 0xC08D
height  = 0xC08E                ; the ball, above the floor
half    = 0xC08F                ; the ball turns every other picture
tile    = 0xC090                ; its first tile: 0, 72 or 144
turn    = 0xC091                ; its colors: 0, 12, 24 or 36
hop_left = 0xC092               ; the pictures before the end of a hop
hop_times = 0xC093              ; how many times it comes back
hop_at  = 0xC094                ; the next height
hop_entry = 0xC096              ; its place in the list
sky_wait = 0xC098               ; the pictures before a line of the sky changes
text_at = 0xC09A                ; what the message says next
sky_at  = 0xC09C                ; the change of the sky, its next line, and how many lines are left
sky_line = 0xC09E
sky_left = 0xC09F
text_x  = 0xC0A0                ; the scrolling of the message
text_half = 0xC0A1              ; the second column of a letter, or 0
text_hold = 0xC0A2              ; it stays there until the ball has landed so many times
text_swap = 0xC0A3              ; the next column of the word that takes the place of another one, or 0
glitch  = 0xC0A4                ; the pictures before its lines stand still
busy    = 0xC0A5                ; 1: a column of the message has taken the time of the bars
top_due = 0xC0A6                ; 1: the color of the top of the screen must still go out
blank   = 0xC0A7                ; the first line after the border under the picture
pair    = 0xC0A8                ; the shadow: the lines to look at,
shadow_x = 0xC0A9               ; its middle,
widths  = 0xC0AA                ; where its widths are,
line_low = 0xC0AB               ; and these lines in the memory of the chip
print_bytes = 0xC0AC
print_width = 0xC0AD
save_sp = 0xC0AE
star_at = 0xC0B0                ; the scrolling of the three planes, in 256ths of a pixel
edges   = 0xC0B8                ; the left and the right of the shadow, for each pair of lines
bar_ends = 0xC0C8               ; under the last line of each bar, in lines2
order   = 0xC0D8                ; the bars, from the farthest one
wave    = 0xC0E8                ; the scrolling of each line of the message,
scrolls = 0xC0F8                ; then of the 8 lines of a tile of stars, up to the end of the page

music_ram = 0xC100
sky2    = 0xC300                ; the two colors of each line of the sky: 16 and 17
shade   = 0xC400                ; the shadow, 32 bytes for each pair of lines
depths  = 0xC500                ; how near the bars are, at the low byte of their code
pages   = 0xC600                ; for each line, where a voice finds the colors of the next one: in lines2,
                                ; in squares or in sides
sides   = 0xCF00                ; the colors 15 and 16 of the line 128, then of the lines 193 to 255
lines2  = 0xD000                ; sky2 with the bars and the letters
stack   = 0xDFF0

; --- The start ----------------------------------------------------------------

        .org    0x0000
        di
        im      1
        ld      sp,#stack
        jp      start

; The interrupt of a line: only the first one of a picture gets here
        .org    0x0038
        in      a,(control)
        ret

        .org    0x0066          ; the Pause button does nothing
        retn

; A value, then 0x80 and the number of its register
registers:
        .db     0x16,0x80       ; mode 4, and the interrupts of the lines
        .db     0x82,0x81       ; the screen off, sprites of 8 x 16
        .db     0xFF,0x82       ; the map of the screen at 0x3800
        .db     0xFF,0x83
        .db     0xFF,0x84
        .db     0xFF,0x85       ; the sprites at 0x3F00
        .db     0xFB,0x86       ; their tiles at 0
        .db     0x00,0x87       ; the backdrop: color 16
        .db     0x00,0x88       ; no scrolling
        .db     0x00,0x89
        .db     0x00,0x8A       ; an interrupt on each line
        .db     0x00,0x40       ; then the address of the first tile
registers_end:

start:  ld      hl,#registers
        ld      bc,#(registers_end-registers)*256+control
        otir

        ; The tiles, in the order of their numbers. Those of the ball are complete
        ld      hl,#ball_tiles
        ld      bc,#216*32
1$:     ld      a,(hl)
        inc     hl
        out     (data),a
        dec     bc
        ld      a,b
        or      c
        jr      nz,1$
        ld      hl,#floor_tiles ; the floor
        ld      bc,#FLOOR_BYTES
        call    plane
        ld      hl,#letter_tiles ; the letters of the voices
        ld      bc,#(2*LETTER_LINES&255)*256+data
        ld      e,#2*LETTER_LINES/256+1
2$:     call    planes
        dec     e
        jr      nz,2$
        ld      de,#64*32       ; the message: nothing yet
3$:     xor     a
        out     (data),a
        dec     de
        ld      a,d
        or      e
        jr      nz,3$
        ld      hl,#map
        ld      de,#MAP
        ld      a,#32*24*2/8
        call    copy
        ld      hl,#star_tiles  ; behind the map: the stars, and the last tiles of the floor. The
        ld      bc,#8*8         ; table of the sprites has room for three of them
        call    plane
        ld      de,#SPRITES+64
        ld      bc,#2*8
        call    plane_at
        ld      de,#SPRITES+224
        ld      bc,#8
        call    plane_at
        ld      de,#SPRITES+36  ; 36 sprites, then the end of the list
        call    address
        ld      a,#0xD0
        out     (data),a
        ld      de,#0xC000      ; black everywhere
        call    address
        ld      b,#32
        xor     a
4$:     out     (data),a
        nop
        djnz    4$
        ld      de,#0xC013      ; but the light on the message
        call    address
        ld      a,#0x3F
        out     (data),a

        ; The RAM: 0, then what does not start with 0
        ld      hl,#0xC000
        ld      de,#0xC001
        ld      bc,#0x1F00
        ld      (hl),c
        ldir
        ld      hl,#edges       ; where the ball will put the shadow
        ld      b,#16
5$:     ld      (hl),#126
        inc     l
        djnz    5$
        ld      hl,#first
        ld      de,#intro
        ld      bc,#first_end-first
        ldir
        ld      hl,#first_bars
        ld      de,#bar_ends
        ld      c,#first_bars_end-first_bars
        ldir
        ld      hl,#sky2+3      ; a black sky, and its stars
        ld      de,#lines2+3
        ld      c,#1
6$:     ld      a,c
        call    star_gray
        ld      (hl),a
        ld      (de),a
        inc     l
        inc     l
        inc     e
        inc     e
        inc     c
        ld      a,c
        cp      #126            ; the two lines above the floor stay black
        jr      nz,6$
        xor     a
        call    inks
        call    still
        call    sky_first
        call    hop_next
        call    music_start

        ld      c,#128          ; under the picture, the number of the line goes up to 0xDA, then jumps
        call    wait_line       ; back to 0xD5. At 50 Hz, it goes up to 0xF2, then back to 0xBA
7$:     ld      b,a
        in      a,(beam)
        cp      b
        jr      nc,7$
        dec     b
        dec     b
        ld      a,b
        ld      (blank),a
        ld      c,#192
        call    wait_line
        ld      a,#0xC2         ; the screen on
        out     (control),a
        ld      a,#0x81
        out     (control),a

; --- For each picture ---------------------------------------------------------

picture:
        ld      hl,#intro       ; the ball falls before the music starts, on its first drum
        ld      a,(hl)
        or      a
        jr      z,1$
        dec     (hl)
        jr      2$
1$:     call    music_frame
        ld      a,(music_cue)
        or      a
        jr      nz,speak
2$:     call    ball
        ld      hl,#floor
        ld      a,(hl)
        add     a,#8
        ld      (hl),a
        call    top_maybe
        call    message
        call    stars
        call    squares_change
        call    sky
        call    top_maybe
        call    bars
        call    top
        call    shadow
        call    raster
        jr      picture

; The music stops, and a voice takes the whole processor: nothing moves any more
speak:  ld      (word),a
        xor     a
        ld      (music_cue),a
        out     (control),a     ; the letters do not scroll
        ld      a,#0x88
        out     (control),a
        call    draw_bars       ; the raster has taken them away
        ld      de,#0xC000      ; the first line of the floor
        call    address
        ld      hl,(squares+128)
        ld      a,l
        out     (data),a
        ld      a,h
        out     (data),a
        ld      ix,#say_co
        ld      hl,#text
        ld      bc,#0x1100      ; then the shadow keeps the colors of its middle, the line 160
        ld      a,(word)
        dec     a
        jr      z,1$
        ld      ix,#say_access
        ld      hl,#text+TEXT_2
        ld      bc,#0x0011
1$:     ld      (text_at),hl    ; the message comes back after the voice
        ld      a,b
        out     (data),a
        xor     a
        ld      (text_x),a
        ld      a,c
        out     (data),a
        call    print
        ld      a,(word)
        call    voice_say
        ld      a,#128
        ld      (squares_left),a

        ; The picture before the music: the sky takes back the place of the word
        ld      a,(word)
        dec     a
        jr      nz,2$
        ld      hl,#map+64*5
        ld      de,#MAP+64*5
        ld      a,#64*7/8
        call    copy
        call    sky_top
        ld      b,#8
        call    music_skip
        jr      3$
2$:     ld      hl,#map+64*2
        ld      de,#MAP+64*2
        ld      a,#64*6/8
        call    copy
        push    hl
        call    sky_top
        pop     hl
        ld      de,#MAP+64*8
        ld      a,#64*6/8
        call    copy
        ld      hl,#star_noon   ; nobody sees the stars now: the next time that they pass behind a
        ld      de,#star_at     ; word, they will not have to jump
        ld      bc,#6
        ldir
3$:     call    raster
        jp      picture

; What a voice asks for while the beam is under the picture. voice.asm says when
voice_action:
        ld      ix,#say_coco
        dec     a
        jr      z,print
        ld      ix,#say_copper
        dec     a
        jr      z,print
        ld      ix,#say_granted
        dec     a
        jr      z,print
        ld      b,#16
        call    music_skip
        jp      sky_top

; --- The words ----------------------------------------------------------------

; IX: 0 the first line of its colors, in lines2;    1 the lines for each of them;
;     2 these 7 colors;                             4 its place in the map;
;     6 the code for a row of a letter;             8 the bytes of a letter, 9 of a row;
;     10 the letters, then 0. SKY_TOP: the beam is now between the two borders
SKY_TOP = 1
print:  ld      e,0(ix)
        ld      d,#>lines2
        ld      l,2(ix)
        ld      h,3(ix)
        ld      c,#7
1$:     ld      b,1(ix)
        ld      a,(hl)
        inc     hl
2$:     ld      (de),a
        inc     e
        inc     e
        djnz    2$
        dec     c
        jr      nz,1$
        ld      e,4(ix)
        ld      d,5(ix)
        ld      l,6(ix)
        ld      h,7(ix)
        push    hl
        pop     iy
        ld      l,8(ix)
        ld      h,9(ix)
        ld      (print_bytes),hl
        ld      c,#data
print_letter:
        ld      l,10(ix)
        ld      h,11(ix)
        inc     ix
        inc     ix
        ld      a,h
        or      a
        jr      nz,1$
        or      l
        ret     z
        push    de
        call    sky_top
        pop     de
        jr      print_letter
1$:     ld      a,(print_bytes)
        ld      b,a
        push    de
print_line:
        ld      a,e
        out     (control),a
        ld      a,d
        out     (control),a
        jp      (iy)
print_row:
        .rept   10              ; 5 tiles, or 4 from the third one of these
        outi
        .endm
        ld      a,e
        add     a,#64
        ld      e,a
        jr      nc,2$
        inc     d
2$:     ld      a,b
        or      a
        jr      nz,print_line
        pop     de
        ld      a,(print_width)
        add     a,e
        ld      e,a
        jr      print_letter

say_co: .db     2*47+1,6
        .dw     ink_copper,MAP+64*5+2*11,print_row
        .db     70,10
        .dw     cells+BIG_C,SKY_TOP,cells+BIG_O,0
say_coco:
        .db     2*47+1,6
        .dw     ink_copper,MAP+64*5+2*6,print_row
        .db     70,10
        .dw     cells+BIG_C,cells+BIG_O,cells+BIG_C,SKY_TOP,cells+BIG_O,0
say_copper:
        .db     2*47+1,6
        .dw     ink_copper,MAP+64*5+2*1,print_row
        .db     70,10
        .dw     cells+BIG_C,cells+BIG_O,cells+BIG_P,SKY_TOP,cells+BIG_P,cells+BIG_E,cells+BIG_R,0
say_access:
        .db     2*22+1,5
        .dw     ink_green,MAP+64*2+2*4,print_row+4
        .db     48,8
        .dw     cells+SMALL_A,SKY_TOP,cells+SMALL_C,cells+SMALL_C,cells+SMALL_E,cells+SMALL_S,cells+SMALL_S,0
say_granted:
        .db     2*70+1,5
        .dw     ink_green,MAP+64*8+2*2,print_row+4
        .db     48,8
        .dw     cells+SMALL_G,cells+SMALL_R,cells+SMALL_A,cells+SMALL_N,SKY_TOP,cells+SMALL_T,cells+SMALL_E,cells+SMALL_D,0

ink_copper:                     ; 0b00BBGGRR
        .db     0x2F,0x1F,0x1B,0x0B,0x07,0x06,0x01
ink_green:
        .db     0x3F,0x2E,0x1D,0x0C,0x08,0x08,0x04

; --- The ball -----------------------------------------------------------------

ball:   ld      hl,#phase       ; its way: 192 pictures on the right, then 192 on the left
        ld      a,(hl)
        inc     a
        cp      #192
        jr      nz,1$
        inc     hl
        ld      a,(hl)
        cpl
        ld      (hl),a
        dec     hl
        xor     a
1$:     ld      (hl),a
        add     a,#<ball_moves
        ld      l,a
        ld      h,#>ball_moves
        ld      a,(way)
        xor     (hl)            ; with 0xFF: -1 - its move
        add     a,#96
        ld      (ball_x),a

        ld      hl,#half        ; it turns: 5 degrees every two pictures
        ld      a,(hl)
        xor     #1
        ld      (hl),a
        jr      nz,4$
        ld      a,(tile)
        add     a,#72
        cp      #216
        jr      c,3$
        ld      a,(turn)        ; after 15 degrees, the tiles come back, and the colors move
        add     a,#12
        cp      #48
        jr      c,2$
        xor     a
2$:     ld      (turn),a
        add     a,#<ball_colors
        ld      l,a
        ld      h,#>ball_colors
        ld      de,#0xC014
        call    address
        ld      bc,#12*256+data
        otir
        xor     a
3$:     ld      (tile),a

4$:     ld      hl,(hop_at)     ; its height
        ld      a,(hl)
        inc     hl
        ld      (hop_at),hl
        ld      (height),a
        ld      c,a
        ld      a,#16           ; it flattens near the floor: its two upper rows go down, and a line
        sub     c               ; shows 8 sprites only, the first ones of the list
        jr      nc,5$
        xor     a
5$:     ld      b,a
        ld      a,#83
        sub     c
        ld      e,a
        xor     a
        out     (control),a
        ld      a,#>SPRITES
        out     (control),a
        ld      c,#data
        ld      a,e
        add     a,b
        add     a,#16
        call    lines_8
        ld      a,e
        add     a,#48
        call    lines_8
        ld      a,e
        add     a,#32
        call    lines_8
        ld      a,e
        add     a,b
        call    lines_6
        ld      a,e
        add     a,#64
        call    lines_6

        ld      a,#0x80
        out     (control),a
        ld      a,#>SPRITES
        out     (control),a
        ld      a,(tile)
        ld      e,a
        ld      a,(ball_x)
        ld      b,a
        call    columns_8
        ld      a,b
        call    columns_8
        ld      a,b
        call    columns_8
        ld      a,b
        add     a,#8
        call    columns_6
        ld      a,b
        add     a,#8
        call    columns_6

        ld      hl,#hop_left
        dec     (hl)
        ret     nz

hop_next:                       ; the next hop: the same one, or the next one in the list
        ld      hl,#hop_times
        dec     (hl)
        ld      hl,(hop_entry)
        jr      nz,2$
        ld      de,#4
        add     hl,de
        ld      a,(hl)
        or      a
        jr      nz,1$
        ld      hl,#hops_loop
        ld      a,(hl)
1$:     ld      (hop_entry),hl
        ld      (hop_times),a
2$:     inc     hl
        ld      a,(hl)
        ld      (hop_left),a
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      (hop_at),de
        ret

; The line of 8 or 6 sprites. Above the screen, a sprite goes under it instead
        .macro  on_screen,?ok
        cp      #0x94
        jr      c,ok
        cp      #0xF0
        jr      nc,ok
        ld      a,#0xE0
ok:     ld      d,a
        .endm

lines_8:
        on_screen
        out     (c),d
        nop
        out     (c),d
        nop
        jr      lines
lines_6:
        on_screen
lines:  .rept   6
        out     (c),d
        nop
        .endm
        ret

; The column and the tile of 8 or 6 sprites
columns_8:
        .rept   2
        out     (data),a
        add     a,#8
        out     (c),e
        inc     e
        inc     e
        .endm
columns_6:
        .rept   6
        out     (data),a
        add     a,#8
        out     (c),e
        inc     e
        inc     e
        .endm
        ret

; Its hops: how many times, for how many pictures, and their heights. A beat of the
; music lasts 24 pictures, and the snare plays on the beats 2 and 4
hops:   .db     1,32
        .dw     drop            ; before the music
        .db     1,24
        .dw     hop24
hops_loop:
        .db     54,48           ; on the snare
        .dw     hop48
        .db     65,24           ; on each beat
        .dw     hop24
        .db     4,96            ; the drums stop
        .dw     hop96
        .db     6,24            ; they come back, faster and faster
        .dw     hop24
        .db     4,12
        .dw     hop12
        .db     2,24
        .dw     hop24
        .db     4,12
        .dw     hop12
        .db     1,48            ; up with the roll of the snare, and it stays there: a voice speaks
        .dw     hop96
        .db     1,24
        .dw     fall
        .db     32,48
        .dw     hop48
        .db     0

; --- The stars ----------------------------------------------------------------

        .macro  plane_of_stars  n
        ld      hl,(star_at+2*n)
        ld      de,#-STAR_SPEED_'n
        add     hl,de
        ld      (star_at+2*n),hl
        ld      a,h
        .endm

; Each line of a tile belongs to one of three planes. The farthest one is the slowest
stars:  plane_of_stars 0
        ld      (scrolls+1),a
        ld      (scrolls+3),a
        ld      (scrolls+6),a
        plane_of_stars 1
        ld      (scrolls+2),a
        ld      (scrolls+5),a
        ld      (scrolls+7),a
        plane_of_stars 2
        ld      (scrolls),a
        ld      (scrolls+4),a
        ret

star_noon:                      ; the scrolling is 0 when the first voice speaks
        .dw     1872*STAR_SPEED_0,1872*STAR_SPEED_1,1872*STAR_SPEED_2

; The gray of the stars on the line A
star_gray:
        push    hl
        and     #7
        add     a,#<star_grays
        ld      l,a
        ld      h,#>star_grays
        ld      a,(hl)
        pop     hl
        ret

; --- The sky ------------------------------------------------------------------

; It has four bands of a single color. From time to time, one of them takes another color, line
; after line. Seven bytes for each change: its first line, how many lines, the color, +1 or -1,
; the pictures before the next line, then before the next change
sky:    ld      hl,(sky_wait)
        dec     hl
        ld      (sky_wait),hl
        ld      a,h
        or      l
        ret     nz
        ld      ix,(sky_at)
        ld      hl,#sky_line
        ld      a,(hl)
        ld      c,a
        add     a,3(ix)
        ld      (hl),a
        ld      a,c
        add     a,a
        ld      e,a
        ld      d,#>sky2
        ld      a,2(ix)
        ld      (de),a          ; the backdrop
        ld      l,a
        ld      a,c
        cp      #16             ; the message has colors of its own
        jr      c,1$
        ld      a,l
        inc     e
        ld      (de),a          ; the stars: the same color hides them
        add     a,#<limits
        ld      l,a
        ld      h,#>limits
        ld      a,c
        call    star_gray
        cp      (hl)
        jr      c,1$
        ld      (de),a          ; their gray shows
1$:     ld      hl,#sky_left
        dec     (hl)
        ld      l,4(ix)
        ld      h,#0
        ld      (sky_wait),hl
        ret     nz
        ld      l,5(ix)
        ld      h,6(ix)
        ld      (sky_wait),hl
        ld      de,#7
        add     ix,de
        ld      a,0(ix)
        inc     a
        jr      nz,sky_change
sky_first:
        ld      ix,#sky_changes
sky_change:
        ld      (sky_at),ix
        ld      l,0(ix)
        ld      h,1(ix)
        ld      (sky_line),hl   ; and sky_left
        ret

; Under the picture, the border keeps the color of the floor. Then the beam shows nothing for
; 19 lines, and the color of the top of the screen goes out, for the border and for the line 0.
; The time of the work varies: the main loop asks three times.
top_maybe:
        in      a,(beam)
        cp      #0xD5           ; too early
        ret     c
top:    ld      hl,#top_due
        ld      a,(hl)
        or      a
        ret     z
        ld      (hl),#0
sky_top:
        ld      hl,#blank
1$:     in      a,(beam)
        cp      (hl)
        jr      c,1$
        ld      de,#0xC010
        call    address
        ld      a,(lines2)
        out     (data),a
        ret

; --- The message --------------------------------------------------------------

; Its letters go from the right to the left, in the 32 columns of the first two rows. When one of
; them leaves the screen, it takes the next column of the text: for this, the first column of the
; screen never shows. art.py makes the text from message.txt:
;       00-5F   a column of the letters;        80-DF   the same, and the next one
;       E0-EF   stays until the ball has landed so many times
;       F0      the text that follows takes the place of the word on the screen, from the
;               column that comes next;         F1      the end of this
;       F2      other colors: 0 or 16;          FF      the end

message:
        xor     a
        ld      (busy),a
        ld      hl,#text_hold
        ld      a,(height)      ; the ball lands
        or      a
        jr      nz,1$
        or      (hl)
        jr      z,1$
        dec     (hl)
1$:     ld      a,(text_x)      ; the column that nobody sees
        neg
        rrca
        rrca
        rrca
        and     #31
        ld      c,a
        ld      a,(text_swap)
        or      a
        jr      nz,3$
        or      (hl)
        jr      nz,4$
        ld      a,(text_x)
        and     #7
        jr      nz,2$
        call    next_column
        jr      c,4$
        call    show_column
2$:     ld      hl,#text_x      ; 2 pixels to the left
        dec     (hl)
        dec     (hl)
        jr      4$
3$:     ld      b,a             ; every other picture, a column of the new word
        ld      a,(glitch)
        rra
        jr      c,4$
        ld      a,b
        add     a,c
        and     #31
        ld      c,a
        call    next_column
        jr      c,4$
        call    show_column
        ld      hl,#text_swap
        inc     (hl)

        ; The scrolling of its 16 lines: the same, or while a word changes, noise around it
4$:     ld      a,(text_x)
        ld      c,a
        ld      de,#wave
        ld      hl,#glitch
        ld      a,(hl)
        or      a
        jr      z,5$
        dec     (hl)
        jr      nz,6$
5$:     ld      a,c
        .rept   16
        ld      (de),a
        inc     e
        .endm
        ret
6$:     bit     0,a             ; the same noise for two pictures
        ret     z
        ld      b,#0x3F         ; how far: 32 pixels, then less and less
        cp      #17
        jr      nc,7$
        srl     b
        cp      #9
        jr      nc,7$
        srl     b
        cp      #5
        jr      nc,7$
        srl     b
7$:     ld      l,(hl)          ; the noise is the start of a voice
        ld      h,#0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        push    de
        ld      de,#voice_copper_1
        add     hl,de
        pop     de
        ld      a,b
        srl     a
        neg
        add     a,c
        ld      c,a
8$:     ld      a,(hl)
        inc     hl
        and     b
        add     a,c
        ld      (de),a
        inc     e
        ld      a,e
        cp      #<scrolls
        jr      nz,8$
        ret

; The next column of the text, in A. Carry: none, the message stops. C stays as it is
next_column:
        ld      hl,#text_half
        ld      a,(hl)
        ld      (hl),#0
        or      a
        ret     nz
        ld      hl,(text_at)
1$:     ld      a,(hl)
        inc     hl
        cp      #0xE0
        jr      c,5$
        cp      #0xF0
        jr      c,3$
        jr      z,4$
        cp      #0xF2
        jr      z,2$
        ld      a,#0
        ret     nc              ; the end: nothing more
        ld      (text_swap),a
        jr      1$
2$:     ld      a,(hl)
        inc     hl
        push    bc
        call    inks
        pop     bc
        jr      1$
3$:     and     #15
        ld      (text_hold),a
        jr      6$
4$:     ld      a,(hl)
        inc     hl
        ld      (text_swap),a
        ld      a,#49           ; up to the next beat
        ld      (glitch),a
6$:     ld      (text_at),hl
        scf
        ret
5$:     ld      (text_at),hl
        or      a
        ret     p
        and     #0x7F
        ld      hl,#text_half
        ld      (hl),a
        inc     (hl)
        ret

; Writes the column A of the letters in the column C of the screen: two tiles
show_column:
        ld      hl,#busy
        ld      (hl),#1
        ld      l,a
        ld      h,#0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,#font
        add     hl,de
        ld      a,c
        rrca
        rrca
        ld      e,a
        and     #7
        or      #0x40+RING/8
        ld      d,a
        ld      a,e
        and     #0xC0
        ld      e,a
        call    address
        ld      bc,#32*256+data
        jp      planes

; Its colors, line by line: 0 copper, 16 red
inks:   push    hl
        ld      hl,#text_inks
        add     a,l
        ld      l,a
        ld      de,#sky2
        ld      bc,#16
1$:     inc     e
        ldi
        jp      pe,1$
        pop     hl
        ret

; --- The copper bars ----------------------------------------------------------

        .macro  bar_end n
        ld      a,(hl)
        ld      (bar_ends+2*n),a
        add     hl,de
        .endm
        .macro  bar_depth n
        ld      a,(hl)
        ld      (depths+bar_'n-bar_0),a
        add     hl,de
        .endm

; They turn around a line, one behind the other
bars:   ld      a,(phase)
        ld      l,a
        ld      h,#0
        ld      de,#bar_moves
        add     hl,de
        ld      de,#BAR_STEP
        bar_end 0
        bar_end 1
        bar_end 2
        bar_end 3
        bar_end 4
        bar_end 5
        bar_end 6
        ld      a,(busy)        ; their order can wait
        or      a
        jr      nz,draw_bars
        ld      de,#48-7*BAR_STEP       ; a quarter of a turn further: how near they are
        add     hl,de
        ld      de,#BAR_STEP
        bar_depth 0
        bar_depth 1
        bar_depth 2
        bar_depth 3
        bar_depth 4
        bar_depth 5
        bar_depth 6

        ld      hl,#order       ; two neighbors change places when the order is wrong
        ld      d,#>depths
        ld      e,(hl)
        ld      a,(de)
        ld      c,a
        ld      b,#6
1$:     inc     l
        ld      e,(hl)
        ld      a,(de)
        cp      c
        jr      nc,2$
        dec     l
        ld      a,(hl)
        ld      (hl),e
        inc     l
        ld      (hl),a
        djnz    1$
        jr      draw_bars
2$:     ld      c,a
        djnz    1$

; The nearest ones hide the others. The stack writes them, from their last line up
draw_bars:
        ld      (save_sp),sp
        ld      ix,#order
        ld      l,0(ix)
        ld      h,#>bar_0
        jp      (hl)

; A bar: 15 lines, and the same color for the backdrop and for the stars
bar_push:
        push    bc
        push    bc
        push    de
        push    de
        push    hl
        exx
        push    bc
        push    de
        push    hl
        push    de
        push    bc
        exx
        push    hl
        push    de
        push    de
        push    bc
        push    bc
        inc     ix
        ld      l,0(ix)
        ld      h,#>bar_0
        jp      (hl)

; --- The shadow ---------------------------------------------------------------

; The shadow goes from the line 152 to the line 167, and its two halves are the same:
; the lines go by pairs, from the middle. Only the bytes at its edges change. This
; work comes last: if the time is short, some pairs wait for the next picture.
shadow: ld      a,(height)
        srl     a
        srl     a
        ld      b,a             ; the light comes from the left
        ld      a,(ball_x)
        sub     #12
        add     a,b
        ld      (shadow_x),a
        ld      a,b
        cp      #23
        jr      c,1$
        ld      a,#23
1$:     add     a,a
        add     a,a
        add     a,a
        add     a,#<shadow_widths
        ld      (widths),a
        ld      b,#8
2$:     in      a,(beam)
        cp      #0xF4           ; 12 lines before the picture
        ret     nc
        push    bc
        ld      hl,#pair
        ld      a,(hl)
        inc     a
        and     #7
        ld      (hl),a
        ld      e,a
        add     a,a
        add     a,a
        ld      c,a
        ld      a,#29           ; its upper line in a tile, and the second plane
        sub     c
        ld      (line_low),a
        ld      a,(widths)
        add     a,e
        ld      l,a
        ld      h,#>shadow_widths
        ld      b,(hl)
        ld      a,e
        add     a,a
        add     a,#<edges
        ld      l,a
        ld      h,#>edges
        ld      a,(shadow_x)
        sub     b
        ld      c,(hl)
        ld      (hl),a
        inc     l
        push    hl
        push    bc
        cp      c
        call    nz,edge
        pop     bc
        pop     hl
        ld      a,(shadow_x)
        add     a,b
        ld      c,(hl)
        ld      (hl),a
        cp      c
        call    nz,edge
        pop     bc
        djnz    2$
        ret

; An edge moves from C to A, or from A to C: the pixels between them change
edge:   jr      c,1$
        ld      b,a
        ld      a,c
        ld      c,b
1$:     ld      b,a
        ld      a,c
        and     #7
        add     a,#<masks
        ld      l,a
        ld      h,#>masks
        ld      a,(hl)
        cpl
        ld      e,a             ; the pixels of the last byte
        ld      a,c
        rrca
        rrca
        rrca
        and     #31
        ld      c,a             ; its column
        ld      a,b
        rrca
        rrca
        rrca
        and     #31
        ld      d,a             ; the column of the first byte
        ld      a,b
        and     #7
        add     a,#<masks
        ld      l,a
        ld      a,(hl)          ; its pixels
        ex      af,af'
        ld      a,c
        sub     d
        ld      b,a
        ld      c,e
        ld      a,(pair)        ; HL: this byte in shade
        rrca
        rrca
        rrca
        or      d
        ld      l,a
        ld      h,#>shade
        ld      a,d             ; DE: in the memory of the chip. The next column is 64 bytes further
        rrca
        rrca
        ld      e,a
        and     #15
        add     a,#0x40+SHADOW_TILES/8
        ld      d,a
        ld      a,e
        and     #0xC0
        ld      e,a
        ld      a,(line_low)
        or      e
        ld      e,a
        ex      af,af'
2$:     inc     b
        dec     b
        jr      nz,3$
        and     c
        ret     z
3$:     xor     (hl)
        ld      (hl),a
        ld      a,e
        out     (control),a
        ld      a,d
        out     (control),a
        ld      a,(hl)
        out     (data),a
        ld      a,e
        xor     #0x3C           ; the other line of the pair
        out     (control),a
        ld      a,d
        out     (control),a
        ld      a,(hl)
        out     (data),a
        dec     b
        ret     m
        inc     l
        ld      a,e
        add     a,#64
        ld      e,a
        jr      nc,4$
        inc     d
4$:     ld      a,#0xFF
        jr      2$

; --- The raster ---------------------------------------------------------------

; 2 + 16 * times cycles
        .macro  wait    times,?loop
        ld      a,#times
loop:   dec     a
        jr      nz,loop
        .endm

; A line lasts 228 cycles. After its interrupt, the beam reaches the picture in 25
; cycles, then crosses it in 171 (the timings of MAME). The colors of the next line
; go out from the cycle 203 on. One interrupt starts the picture; after that, each
; path through this code takes 228 cycles per line.
raster: ld      hl,#top_due
        ld      (hl),#1
        exx
        ld      hl,#sky2        ; the bars never reach the line 0
        ld      de,#lines2
        ldi
        ldi
        exx
        ld      hl,#lines2+2
        ld      bc,#2*125*256+data
        ld      de,#wave
        ld      a,(de)
        out     (control),a
        ld      a,#0x88
        out     (control),a
        inc     e
        ld      a,#0x36         ; when the lines scroll, the chip has nothing for their first pixels:
        out     (control),a     ; the backdrop hides the first column of tiles
        ld      a,#0x80
        out     (control),a
        in      a,(control)     ; forget the interrupts of the past
        ei
        halt                    ; the line 0 started 34 cycles ago, or up to 38
        ld      a,(de)
        out     (control),a
        ld      a,#0x88
        out     (control),a
        inc     e
        wait    2
        ld      a,#0
        jr      2$

        ; The sky, 125 lines
1$:     ld      a,(de)          ; 36: the scrolling of the next line
        out     (control),a
        ld      a,#0x88
        out     (control),a
        inc     e               ; 34: after the end of the page, the stars again
        ld      a,e
        cp      #1
        sbc     a,a
        and     #<scrolls
        or      e
        ld      e,a
        exx                     ; 40: the bars leave this line, for the next picture
        ldi
        ldi
        exx
2$:     ld      a,#16           ; 36
        out     (control),a
        ld      a,#0xC0
        out     (control),a
        .rept   10              ; 40
        nop
        .endm
        outi                    ; 42
        outi
        jp      nz,1$

        ; Two black lines at the horizon
        exx                     ; 40
        ldi
        ldi
        exx
        ld      a,#16           ; 40
        out     (control),a
        ld      a,#0xC0
        out     (control),a
        ld      d,a
        ld      hl,#zones       ; 45
        exx
        ld      hl,#floor_rows
        ld      a,(floor)
        ld      b,a
        exx
        wait    3               ; 61
        nop
        ld      a,#0
        out     (data),a        ; 26
        nop
        out     (data),a
        out     (control),a     ; 29: no scrolling
        ld      a,#0x88
        out     (control),a
        ld      a,#0x16         ; 36: the floor has all its columns
        out     (control),a
        ld      a,#0x80
        out     (control),a
        call    floor_line      ; 218: the line 128. The sky does not use these colors
        wait    5               ; 107
        ld      a,#0
        ld      a,#0
        ld      a,#0
        nop
        ld      a,#16           ; 40
        out     (control),a
        ld      a,d
        out     (control),a
        ld      a,#DARK
        out     (data),a        ; 11: the borders of the floor, down to the next picture
        wait    2               ; 41
        ld      a,#0

        ; The rest of the floor, 63 lines
3$:     call    floor_line      ; 218
        jp      nz,3$           ; 10
        ret

; The colors of the next line of the floor, in 218 cycles. The squares do not move: their colors do.
; B is 0 for the first line, and after the last one
floor_line:
        exx                     ; 46: which square starts this line, and how far it is
        ld      a,(hl)
        inc     l
        add     a,b
        exx
        and     #0x87
        rlca
        add     a,a
        add     a,a
        ld      l,a
        nop                     ; 15
        nop
        ld      a,#0
        ld      a,#2            ; 40: in the shadow. The beam has already passed it
        out     (control),a
        ld      a,d
        out     (control),a
        ld      a,#0
        outi                    ; 32
        outi
        out     (control),a     ; 26: in the light
        ld      a,d
        out     (control),a
        outi                    ; 32
        outi
        ret

; --- What the voices show -----------------------------------------------------

; While a voice speaks, the floor stands still. This prepares the first voice: the floor will
; have come 15 sixteenths of a square
still:  ld      hl,#floor_rows
        ld      de,#squares+128 ; the line 128 goes out last, in the place of a line that nobody sees
1$:     push    hl
        ld      a,(hl)
        add     a,#15*8
        and     #0x87
        rlca
        add     a,a
        add     a,a
        add     a,#2
        ld      l,a
        ld      h,#>zones
        ld      a,(hl)
        ld      (de),a
        inc     l
        inc     e
        ld      a,(hl)
        ld      (de),a
        pop     hl
        inc     l
        ld      a,e
        and     #0x7F
        inc     a
        ld      e,a
        jp      p,1$

        ld      bc,#23*256+DARK ; the borders: beside the floor and under it, up to the line 215. The
        ld      hl,#sides+1     ; border above the sky is black
        ld      (hl),c
        ld      l,#2*193+1-256
2$:     ld      (hl),c
        inc     l
        inc     l
        djnz    2$

        ld      hl,#pages
        ld      de,#page_runs
3$:     ld      a,(de)
        inc     de
        ld      b,a
        ld      a,(de)
        inc     de
4$:     ld      (hl),a
        inc     l
        djnz    4$
        jr      nz,3$           ; L is 0 again
        ret

page_runs:                      ; for the lines 0 to 126, 127, 128 to 191, 192 to 254, 255
        .db     127,>lines2, 1,>sides, 64,>squares, 63,>sides, 1,>lines2

; From a voice to the next one, the floor comes a whole number of squares further, and this number
; is odd: the dark ones are the light ones. Two colors change places on each picture
squares_change:
        ld      hl,#squares_left
        ld      a,(hl)
        or      a
        ret     z
        dec     (hl)
        dec     (hl)
        ld      l,a
        ld      a,(hl)
        inc     l
        ld      c,(hl)
        ld      (hl),a
        dec     l
        ld      (hl),c
        ret

wait_line:
        in      a,(beam)
        cp      c
        jr      nz,wait_line
        ret

; --- The memory of the video chip ---------------------------------------------

address:
        ld      a,e
        out     (control),a
        ld      a,d
        out     (control),a
        ret

; Copies A times 8 bytes from HL to the address DE
copy:   ld      c,a
        call    address
        ld      a,c
        ld      c,#data
1$:     .rept   8
        outi
        .endm
        dec     a
        jp      nz,1$
        ret

; B bytes, two for each line of a tile: the others are 0
planes: xor     a
1$:     outi
        outi
        nop
        out     (data),a
        nop
        out     (data),a
        jp      nz,1$
        ret

; BC bytes, one for each line of a tile, at the address DE or at the next one
plane_at:
        call    address
plane:  ld      a,(hl)
        inc     hl
        out     (data),a
        xor     a
        nop
        out     (data),a
        nop
        out     (data),a
        dec     bc
        out     (data),a
        ld      a,b
        or      c
        jr      nz,plane
        ret

; --- What starts with another value than 0 ------------------------------------

first:  .db     32,0            ; intro, word
        .db     191,0xFF        ; phase, way
        .db     0xF8,0,0        ; floor, ball_x, height
        .db     1,144,36        ; half, tile, turn
        .db     0,1             ; hop_left, hop_times
        .dw     0,hops-4        ; hop_at, hop_entry
        .dw     32+SKY_START+1  ; sky_wait
        .dw     text_end        ; text_at
        .ds     20
        .dw     368*STAR_SPEED_0,368*STAR_SPEED_1,368*STAR_SPEED_2      ; star_at
first_end:

first_bars:
        .dw     lines2,lines2,lines2,lines2,lines2,lines2,lines2        ; bar_ends
        .dw     0
        .db     0,bar_1-bar_0,bar_2-bar_0,bar_3-bar_0,bar_4-bar_0,bar_5-bar_0,bar_6-bar_0,bars_end-bar_0
first_bars_end:

        .include "player.asm"
        .include "voice.asm"

; --- The data -----------------------------------------------------------------

; Each of these pages holds tables that do not cross it
        .bndry  0x100
        .include "levels.asm"   ; 64 bytes, at the start of a page
limits: .incbin "limits.bin"    ; 64
floor_rows:
        .incbin "rows.bin"      ; 64
ball_colors:
        .incbin "ballcolors.bin" ; 48
masks:  .db     0xFF,0x7F,0x3F,0x1F,0x0F,0x07,0x03,0x01
star_grays:                     ; for each line of a tile
        .db     0x3F,0x15,0x2A,0x15,0x3F,0x2A,0x15,0x2A

zones:  .incbin "zones.bin"     ; 24 bytes, at the start of a page
ball_moves:
        .incbin "moves.bin"     ; 192
hop24:  .incbin "hop24.bin"
hop12:  .incbin "hop12.bin"

; Each bar: under its last line, then its colors, from the edge to the middle
        .macro  bar     n,c0,c1,c2,c3,c4,c5
        ld      sp,(bar_ends+2*n)
        ld      bc,#c3*257
        ld      de,#c4*257
        ld      hl,#c5*257
        exx
        ld      bc,#c0*257
        ld      de,#c1*257
        ld      hl,#c2*257
        jp      bar_push
        .endm

        .bndry  0x100
bar_0:  bar     0,0x01,0x02,0x03,0x17,0x2B,0x3F         ; red
bar_1:  bar     1,0x01,0x06,0x07,0x1B,0x2B,0x3F         ; orange
bar_2:  bar     2,0x05,0x0A,0x0F,0x1F,0x2F,0x3F         ; yellow
bar_3:  bar     3,0x04,0x08,0x0C,0x1D,0x2E,0x3F         ; green
bar_4:  bar     4,0x14,0x28,0x3C,0x3D,0x3E,0x3F         ; cyan
bar_5:  bar     5,0x10,0x20,0x30,0x35,0x3A,0x3F         ; blue
bar_6:  bar     6,0x11,0x22,0x33,0x37,0x3B,0x3F         ; magenta
bars_end:
        ld      sp,(save_sp)
        ret
hop48:  .incbin "hop48.bin"

        .bndry  0x100
shadow_widths:
        .incbin "shadow.bin"    ; 192
text_inks:
        .incbin "inks.bin"      ; 32
bar_moves:
        .incbin "bars.bin"
hop96:  .incbin "hop96.bin"
fall:   .incbin "fall.bin"
drop:   .incbin "drop.bin"
sky_changes:
        .incbin "sky.bin"
map:    .incbin "map.bin"
cells:  .incbin "cells.bin"
floor_tiles:
        .incbin "floor.bin"
letter_tiles:
        .incbin "letters.bin"
star_tiles:
        .incbin "stars.bin"
font:   .incbin "font.bin"
text:   .incbin "text.bin"
text_end = . - 1
ball_tiles:
        .incbin "ball.bin"
        .include "music.asm"
        .include "voices.asm"

; The header that the American console looks for. rom.py writes the checksum
        .org    0x7FF0
        .ascii  "TMR SEGA"
        .db     0,0, 0,0, 0,0,0
        .db     0x4C            ; an export console, 32 KB
