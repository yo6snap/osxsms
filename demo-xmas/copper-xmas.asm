; SPDX-FileCopyrightText: 2026 Olivier Parra
; SPDX-FileContributor: Claude (Anthropic)
; SPDX-License-Identifier: MIT
;
; Copper Xmas, a demo for the Master System: 32 KB, 60 pictures per second.
;
; Like Copper, it does in software what the coprocessor of the Amiga does: on each
; line of the sky, the processor writes two colors and a scrolling, and on each line
; of the floor, four colors. It has the time of the vertical blanking, 70 lines, for
; all the rest: the music, the ball and its hat, the bars, the message, the snow.
;
; The colors:
;       0, 1    the squares of the floor
;       2, 3    the same squares, in the shadow
;       16      the sky and the bars, then the borders beside the floor and under it
;       17      the stars and the letters
;       18, 19  the snow, in the light and in the shade
;       20-31   the ball, and the red of its hat
;
; configure and make build copper-xmas.sms.

        .module copper_xmas
        .area   CODE (ABS)

        .include "art.inc"

data    = 0xBE                  ; the video chip: its memory and its colors
control = 0xBF                  ; its addresses, its registers and its status
beam    = 0x7E                  ; the line that it draws

MAP     = 0x7800                ; where to write in its memory: the map of the screen
SPRITES = 0x7F00
IN_FRONT = 0x10                 ; in the high byte of a cell of the map: before the sprites,
SECOND  = 0x08                  ; with the colors 16 to 31

; --- In RAM -------------------------------------------------------------------

squares = 0xC000                ; for the next voice: the colors 0 and 1 of the lines 129 to 191, then 128
intro   = 0xC088                ; the pictures to show before the music
phase   = 0xC089                ; 0 to 191: the turn of the bars, and half of the way of the ball
way     = 0xC08A                ; the half of this way: 0 on the right, 0xFF on the left
floor   = 0xC08B                ; how far the floor has come: 0 to 31, times 8
sixth   = 0xC08C                ; the ball turns: 0 to 5, then other colors
turn    = 0xC08D                ; these colors: 0, 12, 24 or 36
hop_left = 0xC08E               ; the pictures before the end of a hop
hop_times = 0xC08F              ; how many times it comes back
hop_at  = 0xC090                ; the next height
hop_entry = 0xC092              ; its place in the list
sky_wait = 0xC094               ; the pictures before a line of the sky changes
text_at = 0xC096                ; what the message says next
event_wait = 0xC098             ; the pictures before the next event,
event_at = 0xC099               ; and where it is
star_at = 0xC09B                ; the scrolling of the farthest stars, in 65536ths of a pixel,
star_speed = 0xC09E             ; what it loses on each picture,
star_gain = 0xC0A0              ; and what this speed gains
wave_loop = 0xC0A2              ; the scrolling of the sky: after 0xFF, the raster goes back here
wave_at = 0xC0A3                ; where it starts: at the 16 lines of the message
pom_at  = 0xC0A5                ; the pompom, in 256ths of a line,
pom_speed = 0xC0A7              ; and its speed
ball_was = 0xC0A9               ; where the ball was one picture before, then two
tiles_left = 0xC0AB             ; the big letters of the next voice: how many tiles are missing,
tiles_from = 0xC0AC             ; the next one, and its place
tiles_to = 0xC0AE
still_left = 0xC0B0             ; the floor of the next voice: how many lines are missing,
still_floor = 0xC0B1            ; how far it has come, and which colors it has
still_zones = 0xC0B2
                                ; up to here, "first" gives the values of the start
word    = 0xC0B3                ; the voice that speaks
ball_x  = 0xC0B4
height  = 0xC0B5                ; the ball, above the floor
sprites = 0xC0B6                ; the tiles of the sprites
sky_at  = 0xC0B8                ; the change of the sky, its next line, and how many lines are left
sky_line = 0xC0BA
sky_left = 0xC0BB
text_x  = 0xC0BC                ; the scrolling of the message
text_half = 0xC0BD              ; the second column of a letter, or 0
text_hold = 0xC0BE              ; it stays there until the ball has landed so many times
text_swap = 0xC0BF              ; the next column of the word that takes the place of another one, or 0
glitch  = 0xC0C0                ; the pictures before its lines stand still
column_is = 0xC0C1              ; its next column: 1 when it is ready, 2 when it is on the screen
depth   = 0xC0C2                ; the snow on the letters: 0 to 3
snowing = 0xC0C3                ; 1: the dots of the sky are flakes that fall
wind_at = 0xC0C4                ; the start of the wave, in 256ths of a line
wind_wait = 0xC0C6              ; the pictures before the next step,
wind_step = 0xC0C7              ; how many steps it has done,
wind_way = 0xC0C8               ; and 1 when it rises
top_due = 0xC0C9                ; the border above the screen must still get its color; this is the last line seen
blank   = 0xC0CA                ; the first line after the border under the picture
pair    = 0xC0CB                ; the shadow: the lines to look at,
shadow_x = 0xC0CC               ; its middle,
widths  = 0xC0CD                ; where its widths are,
line_low = 0xC0CE               ; and these lines in the memory of the chip
print_bytes = 0xC0CF
print_width = 0xC0D0
save_sp = 0xC0D1
fall_changes = 0xC0D3           ; 0: the speed of the snow stays the same
falls   = 0xC0D4                ; for each strip of snow: how far it has come, its speed, and what this gains
star_wave = 0xC0E8              ; the scrolling of each line: the message,
scrolls = 0xC0F8                ; then the 8 lines of a tile of stars, up to the end of the page

music_ram = 0xC100
edges   = 0xC200                ; the left and the right of the shadow, for each pair of lines
bar_ends = 0xC210               ; under the last line of each bar, in lines2
column  = 0xC220                ; two bytes for each line of the next column: the letter, then its snow

sky2    = 0xC300                ; the two colors of each line of the sky: 16 and 17
shade   = 0xC400                ; the shadow, 32 bytes for each pair of lines
winds   = 0xC500                ; the scrolling when it snows: a wave of 128 lines, almost twice,
snow_wave = 0xC5F0              ; then the message
pages   = 0xC600                ; for each line, where a voice finds the colors of the next one: in lines2,
                                ; in squares or in sides
zones   = 0xC700                ; the colors of the floor
sky_map = 0xC880                ; the sky, in the map of the screen: its low bytes are the same there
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

        ; The RAM: 0, then what does not start with 0
        ld      hl,#0xC000
        ld      de,#0xC001
        ld      bc,#0x1F00
        ld      (hl),c
        ldir
        ld      hl,#first
        ld      de,#intro
        ld      bc,#first_end-first
        ldir
        ld      hl,#still_colors
        ld      de,#zones
        ld      c,#24
        ldir
        ld      hl,#edges       ; where the ball will put the shadow
        ld      b,#16
1$:     ld      (hl),#126
        inc     l
        djnz    1$
        ld      hl,#bar_ends+1
        ld      b,#7
2$:     ld      (hl),#>lines2
        inc     l
        inc     l
        djnz    2$

        ; The tiles, in the order of their numbers. The ones of the ball and of the hat are complete
        ld      hl,#ball_tiles
        ld      bc,#(BALL_TILES+24)*32
3$:     ld      a,(hl)
        inc     hl
        out     (data),a
        dec     bc
        ld      a,b
        or      c
        jr      nz,3$
        ld      hl,#hat_tiles   ; the second hat: its reds are 2 colors further. The planes 2 and 3 tell
        ld      b,#24*8         ; where they are
4$:     ld      a,(hl)
        out     (data),a
        inc     hl
        ld      a,(hl)
        inc     hl
        or      (hl)
        inc     hl
        or      (hl)
        out     (data),a
        dec     hl
        ld      a,(hl)
        inc     hl
        out     (data),a
        ld      a,(hl)
        inc     hl
        out     (data),a
        djnz    4$
        ld      b,#0            ; the two ends of its edge, and the pompom: 256 bytes
5$:     ld      a,(hl)
        inc     hl
        out     (data),a
        nop
        djnz    5$
        ld      hl,#floor_tiles ; the floor
        ld      bc,#FLOOR_BYTES
        call    plane
6$:     call    word_tile       ; the letters of the first voice
        ld      a,(tiles_left)
        or      a
        jr      nz,6$
        ld      de,#0x4000+32*STRIP_TILES       ; the strips of the sky, and the message: nothing yet
        call    address
        ld      de,#(24+64)*32
7$:     xor     a
        out     (data),a
        dec     de
        ld      a,d
        or      e
        jr      nz,7$
        call    stars_0
        call    stars_1
        call    stars_2

        ; The map: the message, the sky, the floor. Each column of the sky shows the tiles of a strip,
        ; one after the other
        ld      de,#MAP
        call    address
        ld      hl,#(IN_FRONT+SECOND)*256+RING
        ld      bc,#2*256+32
8$:     ld      a,l
        out     (data),a
        inc     l
        inc     l
        ld      a,h
        out     (data),a
        dec     c
        jr      nz,8$
        ld      l,#RING-255     ; the second row
        ld      c,#32
        djnz    8$
        ld      hl,#sky_columns
        ld      de,#sky_map
        ld      bc,#64
        ldir
        ld      hl,#sky_map
        ld      bc,#13*32
9$:     ld      a,(hl)
        inc     hl
        bit     0,(hl)          ; the empty tile is not one of them
        jr      z,10$
        inc     a
        and     #7
        dec     hl
        push    bc
        ld      b,a
        ld      a,(hl)
        inc     hl
        and     #0xF8
        or      b
        pop     bc
10$:    ld      (de),a
        inc     de
        ld      a,(hl)
        inc     hl
        ld      (de),a
        inc     de
        dec     bc
        ld      a,b
        or      c
        jr      nz,9$
        ld      hl,#sky_map
        ld      de,#MAP+64*2
        ld      a,#64*14/8
        call    copy
        ld      hl,#floor_map
        ld      de,#MAP+64*16
        ld      a,#64*8/8
        call    copy
        ld      hl,#floor_tiles+FLOOR_BYTES     ; behind the map: the last tiles of the floor. The
        ld      bc,#8*8         ; table of the sprites has room for three of them
        call    plane
        ld      de,#SPRITES+64
        ld      bc,#2*8
        call    plane_at
        ld      de,#SPRITES+224
        ld      bc,#8
        call    plane_at
        ld      de,#SPRITES+46  ; 46 sprites, then the end of the list
        call    address
        ld      a,#0xD0
        out     (data),a
        ld      de,#0xC000      ; black everywhere
        call    address
        ld      b,#32
        xor     a
11$:    out     (data),a
        nop
        djnz    11$
        ld      de,#0xC012      ; but the snow
        call    address
        ld      a,#0x3F
        out     (data),a
        ld      a,#FROST
        out     (data),a

        ld      hl,#sky2+3      ; a black sky, and its stars
        ld      de,#lines2+3
        ld      c,#1
12$:    ld      a,c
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
        jr      nz,12$
        xor     a
        call    inks
        call    still
        call    sky_first
        call    hop_next
        call    music_start

        ld      c,#128          ; under the picture, the number of the line goes up to 0xDA, then jumps
        call    wait_line       ; back to 0xD5. At 50 Hz, it goes up to 0xF2, then back to 0xBA
13$:    ld      b,a
        in      a,(beam)
        cp      b
        jr      nc,13$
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

; The work starts with the line 192, and the raster must be there again for the line 0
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
        call    timeline
        call    message
        call    top_maybe
        call    sky_dots
        call    sky
        call    top_maybe
        call    bars
        call    top
        call    later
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
        ld      a,(word)
        dec     a
        jr      nz,1$
        ld      bc,#0x1100      ; then the shadow keeps the colors of its middle, the line 160
        call    speak_colors
        ld      ix,#say_co
        call    print
        jr      2$
1$:     ld      bc,#0x2425
        call    speak_colors
        call    sky_top
2$:     ld      a,(word)
        call    voice_say

        ; The picture before the music: the sky takes back the place of the words, and everything
        ; that the next voice needs will come little by little
        ld      hl,#still_left
        ld      (hl),#64
        ld      de,#tiles_left
        ld      a,(word)
        dec     a
        jr      nz,3$
        inc     hl
        ld      (hl),#31*8
        inc     hl
        ld      (hl),#32
        ld      hl,#next_words_2
        ld      bc,#5
        ldir
        ld      hl,#sky_map+64*3
        ld      de,#MAP+64*5
        ld      a,#64*7/8
        call    copy
        call    sky_top
        ld      b,#8
        call    music_skip
        ld      hl,#text
        jr      4$
3$:     inc     hl
        ld      (hl),#15*8
        inc     hl
        ld      (hl),#0
        ld      hl,#next_words_1
        ld      bc,#5
        ldir
        ld      hl,#sky_map
        ld      de,#MAP+64*2
        ld      a,#64*6/8
        call    copy
        push    hl
        call    sky_top
        pop     hl
        ld      de,#MAP+64*8
        ld      a,#64*6/8
        call    copy
        ld      hl,#text+TEXT_2
4$:     ld      (text_at),hl    ; the message comes back
        xor     a
        ld      (text_x),a
        ld      (text_half),a
        ld      (column_is),a
        call    turn_colors
        call    raster
        jp      picture

next_words_1:                   ; tiles_left, tiles_from, tiles_to
        .db     WORDS_1
        .dw     words_1,0x4000+32*WORD_TILES
next_words_2:
        .db     WORDS_2
        .dw     words_2,0x4000+32*WORD_TILES

; The colors 2 and 3, in B and C. And the darkest red of the ball becomes black: it is the edge of
; the big letters
speak_colors:
        ld      a,b
        out     (data),a
        nop
        ld      a,c
        out     (data),a
        ld      de,#0xC01C
        call    1$
        ld      e,#0x1F
1$:     call    address
        xor     a
        out     (data),a
        ret

; What a voice asks for while the beam is under the picture. voice.asm says when
voice_action:
        ld      ix,#say_coco
        dec     a
        jr      z,print
        ld      ix,#say_copper
        dec     a
        jr      z,print
        ld      ix,#say_its
        dec     a
        jr      z,print
        ld      ix,#say_christmas
        dec     a
        jr      z,print
        ld      ix,#say_day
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
        ld      c,#data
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
        .rept   10              ; 5 tiles, or 3 from the fifth one of these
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
say_its:
        .db     2*18+1,4
        .dw     ink_green,MAP+64*2+2*16,print_row+8
        .db     24,6
        .dw     cells+SMALL_I,cells+SMALL_T,cells+SMALL_QUOTE,cells+SMALL_S,SKY_TOP,0
say_christmas:
        .db     2*50+1,4
        .dw     ink_red,MAP+64*6+2*2,print_row+8
        .db     24,6
        .dw     cells+SMALL_C,cells+SMALL_H,cells+SMALL_R,cells+SMALL_I,cells+SMALL_S,cells+SMALL_T,cells+SMALL_M,SKY_TOP
        .dw     cells+SMALL_A,cells+SMALL_S,0
say_day:
        .db     2*82+1,4
        .dw     ink_green,MAP+64*10+2*17,print_row+8
        .db     24,6
        .dw     cells+SMALL_D,cells+SMALL_A,cells+SMALL_Y,SKY_TOP,0

ink_copper:                     ; 0b00BBGGRR
        .db     0x0F,0x0B,0x0B,0x07,0x07,0x06,0x02
ink_green:
        .db     0x1D,0x1C,0x0C,0x0C,0x08,0x08,0x04
ink_red:
        .db     0x17,0x03,0x03,0x03,0x02,0x02,0x01

; Three planes for each line of a tile: the letter, its snow, and the black around it, twice
word_tile:
        ld      hl,#tiles_left
        ld      a,(hl)
        or      a
        ret     z
        dec     (hl)
        ld      hl,(tiles_to)
        ld      a,l
        out     (control),a
        ld      a,h
        out     (control),a
        ld      de,#32
        add     hl,de
        ld      (tiles_to),hl
        ld      hl,(tiles_from)
        ld      bc,#32*256+data
1$:     outi
        outi
        outi
        dec     hl
        outi
        jp      nz,1$
        ld      (tiles_from),hl
        ret

; --- The ball -----------------------------------------------------------------

; Above the screen, a sprite goes under it instead
        .macro  on_screen,?ok
        cp      #0x94
        jr      c,ok
        cp      #0xF0
        jr      nc,ok
        ld      a,#0xE0
ok:
        .endm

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

        ld      hl,#sixth       ; it turns: 5 degrees every two pictures
        ld      a,(hl)
        inc     a
        cp      #6
        jr      z,2$
        ld      (hl),a
        rra
        jr      c,4$
        ld      hl,(sprites)
        ld      de,#46
        jr      3$
2$:     ld      (hl),#0         ; after 15 degrees, the tiles come back, and the colors move
        inc     hl
        ld      a,(hl)
        add     a,#12
        cp      #48
        jr      nz,20$
        xor     a
20$:    ld      (hl),a
        call    turn_colors
        ld      hl,#sprite_lists
        ld      de,#3*46        ; the red of the hat is somewhere else for two of the four turns
        ld      a,(turn)
        cp      #24
        jr      nc,3$
        ld      e,d
3$:     add     hl,de
        ld      (sprites),hl

        ; The pompom: a mass at the end of a spring, that the air slows down
4$:     ld      hl,(hop_at)
        ld      a,(hl)
        inc     hl
        ld      (hop_at),hl
        ld      (height),a
        neg
        ld      h,a
        ld      l,#0
        ld      de,(pom_at)
        or      a
        sbc     hl,de
        sra     h
        rr      l
        ld      bc,(pom_speed)
        add     hl,bc
        sra     h
        rr      l
        ld      (pom_speed),hl
        add     hl,de
        ld      (pom_at),hl

        ; The lines of the 46 sprites
        xor     a
        out     (control),a
        ld      a,#>SPRITES
        out     (control),a
        ld      a,(height)
        ld      e,a
        ld      a,#16           ; it flattens near the floor: the row 1 goes down, and the hat too
        sub     e
        jr      nc,5$
        xor     a
5$:     ld      d,a
        add     a,h
        add     a,#71
        on_screen
        out     (data),a
        ld      c,a
        ld      a,#83
        sub     e
        ld      e,a             ; the top of the ball
        ld      a,c
        out     (data),a
        ld      a,e
        add     a,d
        ld      h,a             ; the lower row of the hat
        sub     #16
        ld      l,a             ; its upper row
        add     a,#32
        ld      b,a             ; the rows 1, 3 and 4 of the ball
        ld      a,e
        add     a,#48
        ld      d,a
        add     a,#16
        ld      e,a
        ld      c,#data
        ld      a,(height)
        cp      #84
        call    nc,hide
        .rept   6               ; the columns 1 to 6
        out     (c),b
        nop
        out     (c),d
        nop
        out     (c),e
        nop
        out     (c),h
        nop
        out     (c),l
        nop
        .endm
        .rept   2               ; the columns 0 and 7
        out     (c),b
        nop
        out     (c),d
        nop
        .endm
        ld      a,(height)      ; the row 2
        neg
        add     a,#115
        on_screen
        .rept   8
        out     (data),a
        nop
        .endm
        out     (c),h
        nop
        out     (c),h

        ; Their columns and their tiles
        ld      a,#0x80
        out     (control),a
        ld      a,#>SPRITES
        out     (control),a
        ld      hl,(ball_was)   ; the pompom follows two pictures later
        ld      d,h
        ld      h,l
        ld      a,(ball_x)
        ld      l,a
        ld      (ball_was),hl
        ld      e,a
        ld      hl,(sprites)
        ld      a,d
        add     a,#48
        out     (data),a
        outi
        add     a,#8
        out     (data),a
        outi
        ld      a,e
        .rept   6
        add     a,#8
        out     (data),a
        outi
        .rept   4
        nop
        out     (data),a
        outi
        .endm
        .endm
        ld      a,e
        .rept   2
        out     (data),a
        outi
        nop
        .endm
        add     a,#56
        .rept   2
        out     (data),a
        outi
        nop
        .endm
        ld      a,e
        out     (data),a
        outi
        .rept   7
        add     a,#8
        out     (data),a
        outi
        .endm
        ld      a,e
        out     (data),a
        outi
        add     a,#56
        out     (data),a
        outi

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

hide:   ld      a,b
        on_screen
        ld      b,a
        ld      a,d
        on_screen
        ld      d,a
        ld      a,e
        on_screen
        ld      e,a
        ld      a,h
        on_screen
        ld      h,a
        ld      a,l
        on_screen
        ld      l,a
        ret

turn_colors:
        ld      a,(turn)
        add     a,#<ball_colors
        ld      l,a
        ld      h,#>ball_colors
        ld      de,#0xC014
        call    address
        ld      bc,#12*256+data
        otir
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

; --- What happens, and when ---------------------------------------------------

; art.py wrote timeline.inc: the pictures to wait, a routine and its bytes. The routine finds
; them at HL, and leaves HL after them
timeline:
        ld      hl,#event_wait
        dec     (hl)
        ret     nz
        ld      hl,(event_at)
1$:     ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      bc,#2$
        push    bc
        push    de
        ret
2$:     ld      a,(hl)
        inc     hl
        or      a               ; 0: another one, now
        jr      z,1$
        ld      (event_wait),a
        ld      (event_at),hl
        ret

timeline_again:
        ld      hl,#events
timeline_wait:
        ret

star_push:
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      (star_gain),de
        ret

letters_snow:
        ld      a,(hl)
        inc     hl
        ld      (depth),a
        ret

floor_step:                     ; a color comes back in the other half of its zone
        ld      c,(hl)          ; 8 times the zone, + 1 for the light squares
        inc     hl
        ld      b,#>zones
        ld      a,c
        xor     #5
        ld      e,a
        ld      d,b
        ld      a,(hl)          ; in the shadow
        inc     hl
        ld      (bc),a
        ld      (de),a
        inc     c
        inc     c
        inc     e
        inc     e
        ld      a,(hl)          ; outside
        inc     hl
        ld      (bc),a
        ld      (de),a
        ret

row_front:                      ; the strip 2 passes in front of the ball, or behind it again
        ld      a,(hl)
        inc     hl
        push    hl
        rrca                    ; 64 bytes for a row
        rrca
        ld      e,a
        and     #0xC0
        add     a,#<sky_map+2*2+1
        ld      l,a
        ld      a,e
        adc     a,#0            ; no carry from the line above but the one of the page
        and     #0x3F
        add     a,#>sky_map
        ld      h,a
        sub     #0xC8-0x78
        ld      d,a
        ld      b,#10
1$:     ld      a,l
        out     (control),a
        ld      a,d
        out     (control),a
        ld      a,(hl)
        xor     #IN_FRONT
        ld      (hl),a
        out     (data),a
        ld      a,l
        add     a,#6
        ld      l,a
        djnz    1$
        pop     hl
        ret

; --- The stars and the snow ---------------------------------------------------

sky_dots:
        ld      a,(snowing)
        or      a
        jp      nz,snow

; Each line of a tile belongs to one of three planes. They scroll once, twice and three times as
; fast as the farthest one
stars:  ld      hl,(star_speed)
        ld      de,(star_gain)
        add     hl,de
        ld      (star_speed),hl
        ex      de,hl
        ld      hl,(star_at)
        ld      a,(star_at+2)
        or      a
        sbc     hl,de
        sbc     a,#0
        ld      (star_at),hl
        ld      (star_at+2),a
        ld      (scrolls+1),a
        ld      (scrolls+3),a
        ld      (scrolls+6),a
        ld      b,a
        ld      d,h
        ld      e,l
        add     hl,hl
        adc     a,a
        ld      (scrolls+2),a
        ld      (scrolls+5),a
        ld      (scrolls+7),a
        add     hl,de
        adc     a,b
        ld      (scrolls),a
        ld      (scrolls+4),a
        ret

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

fall_push_0:
        ld      de,#falls+4
        jr      fall_push
fall_push_1:
        ld      de,#falls+6+4
        jr      fall_push
fall_push_2:
        ld      de,#falls+12+4
fall_push:
        ld      a,(hl)
        inc     hl
        ld      (de),a
        inc     e
        rla                     ; its sign
        sbc     a,a
        ld      (de),a
        ld      a,(falls+4)
        ld      b,a
        ld      a,(falls+6+4)
        or      b
        ld      b,a
        ld      a,(falls+12+4)
        or      b
        ld      (fall_changes),a
        ret

wind_way_to:
        ld      a,(hl)
        inc     hl
        ld      (wind_way),a
        ret

wind_on:
        ld      a,#1
        ld      (snowing),a
        ld      (wind_wait),a
        xor     a
        ld      (wave_loop),a
        ld      (wind_step),a
        ld      (wind_at),a
        ld      (wind_at+1),a
        ld      de,#snow_wave
        ld      (wave_at),de
        ld      bc,#star_wave
        jr      wave_copy
wind_off:
        xor     a
        ld      (snowing),a
        ld      a,#<scrolls
        ld      (wave_loop),a
        ld      de,#star_wave
        ld      (wave_at),de
        ld      bc,#snow_wave
wave_copy:                      ; the message may keep its scrolling for one more picture
        push    hl
        ld      h,b
        ld      l,c
        ld      bc,#16
        ldir
        pop     hl
        ret

; A strip is 8 tiles, or 64 lines, and 256 bytes in the memory of the chip: its addresses come back
; to its start alone. When it goes down by a line, only the bytes at the edges of its flakes change
        .macro  dot     line,pixels     ; on the second plane. C: 4 times the way of the strip
        ld      a,#(4*(line)+1)&255
        add     a,c
        out     (control),a
        ld      a,d
        out     (control),a
        ld      a,#pixels
        out     (data),a
        .endm
        .macro  faster  n
        ld      hl,(falls+6*n+2)
        ld      de,(falls+6*n+4)
        add     hl,de
        ld      (falls+6*n+2),hl
        .endm
        .macro  falling n
        ld      de,(falls+6*n+2)
        ld      hl,(falls+6*n)
        ld      a,h
        add     hl,de
        ld      (falls+6*n),hl
        xor     h
        and     #0xFC           ; the high 6 bits are the line
        .endm

snow:   ld      hl,(wind_at)    ; the wind: the wave moves up
        ld      de,#140
        add     hl,de
        res     7,h
        ld      (wind_at),hl
        ld      a,h
        ld      (wave_loop),a
        ld      hl,#wind_wait
        dec     (hl)
        call    z,wind_change
        ld      a,(fall_changes)
        or      a
        jr      z,3$
        faster  0
        faster  1
        faster  2

3$:
        falling 0               ; one pixel
        jr      z,1$
        ld      a,h
        and     #0xFC
        ld      c,a
        ld      d,#0x40+STRIP_TILES/8
        dot     STRIP_0_Y0-1,0
        dot     STRIP_0_Y0,0x80>>STRIP_0_X0
        dot     STRIP_0_Y1-1,0
        dot     STRIP_0_Y1,0x80>>STRIP_0_X1
        dot     STRIP_0_Y2-1,0
        dot     STRIP_0_Y2,0x80>>STRIP_0_X2
1$:     falling 1               ; 2 x 2 pixels
        jr      z,2$
        ld      a,h
        and     #0xFC
        ld      c,a
        ld      d,#0x40+STRIP_TILES/8+1
        dot     STRIP_1_Y0-1,0
        dot     STRIP_1_Y0+1,0xC0>>STRIP_1_X0
        dot     STRIP_1_Y1-1,0
        dot     STRIP_1_Y1+1,0xC0>>STRIP_1_X1
        dot     STRIP_1_Y2-1,0
        dot     STRIP_1_Y2+1,0xC0>>STRIP_1_X2
2$:     falling 2               ; a cross of 3 x 3
        ret     z
        ld      a,h
        and     #0xFC
        ld      c,a
        ld      d,#0x40+STRIP_TILES/8+2
        dot     STRIP_2_Y0-2,0
        dot     STRIP_2_Y0-1,0x80>>STRIP_2_X0
        dot     STRIP_2_Y0,0x1C0>>STRIP_2_X0
        dot     STRIP_2_Y0+1,0x80>>STRIP_2_X0
        dot     STRIP_2_Y1-2,0
        dot     STRIP_2_Y1-1,0x80>>STRIP_2_X1
        dot     STRIP_2_Y1,0x1C0>>STRIP_2_X1
        dot     STRIP_2_Y1+1,0x80>>STRIP_2_X1
        ret

; The wind rises or falls by one step: one pixel more or less on a line, and on the same line of the
; three other quarters of the wave. They have the same low bits, or the opposite ones
wind_change:
        ld      (hl),#4
        inc     hl
        ld      a,(wind_way)
        or      a
        jr      z,1$
        ld      a,(hl)
        cp      #WIND_STEPS
        ret     z
        inc     (hl)
        ld      b,#0
        jr      2$
1$:     ld      a,(hl)
        or      a
        ret     z
        dec     (hl)
        dec     a
        ld      b,#64           ; the other way: the quarters change places
2$:     add     a,#<wind_steps
        ld      l,a
        ld      h,#>wind_steps
        ld      a,(hl)
        xor     b
        ld      h,#>winds
        ld      l,a
        inc     (hl)
        xor     #63
        ld      l,a
        inc     (hl)
        xor     #128
        ld      l,a
        cp      #<snow_wave     ; the wave stops there
        jr      nc,3$
        inc     (hl)
3$:     xor     #63
        ld      l,a
        inc     (hl)
        xor     #64
        ld      l,a
        dec     (hl)
        xor     #63
        ld      l,a
        cp      #<snow_wave
        jr      nc,4$
        dec     (hl)
4$:     xor     #128
        ld      l,a
        dec     (hl)
        xor     #63
        ld      l,a
        dec     (hl)
        ret

; A strip of stars becomes a strip of flakes, and back: places in its 256 bytes, and what they get
        .macro  strip_is n,table,count
        push    hl
        ld      hl,#table
        ld      d,#0x40+STRIP_TILES/8+n
        ld      b,#count
        jr      strip_put
        .endm
flakes_0:
        strip_is 0,flakes_0_bytes,6
flakes_1:
        strip_is 1,flakes_1_bytes,9
flakes_2:
        strip_is 2,flakes_2_bytes,8
stars_0:
        strip_is 0,stars_0_bytes,6
stars_1:
        strip_is 1,stars_1_bytes,9
stars_2:
        strip_is 2,stars_2_bytes,8
strip_put:
        ld      a,(hl)
        inc     hl
        out     (control),a
        ld      a,d
        out     (control),a
        ld      a,(hl)
        inc     hl
        out     (data),a
        djnz    strip_put
        pop     hl
        ret

        .macro  star_bytes x,y
        .db     (4*(y))&255,0x80>>x, (4*(y)+1)&255,0
        .endm
        .macro  flake_0 x,y
        .db     (4*(y))&255,0, (4*(y)+1)&255,0x80>>x
        .endm
        .macro  flake_1 x,y
        .db     (4*(y))&255,0, (4*(y)+1)&255,0xC0>>x, (4*(y)+5)&255,0xC0>>x
        .endm
        .macro  flake_2 x,y
        .db     (4*(y))&255,0, (4*(y)-3)&255,0x80>>x, (4*(y)+1)&255,0x1C0>>x, (4*(y)+5)&255,0x80>>x
        .endm
stars_0_bytes:
        star_bytes STRIP_0_X0,STRIP_0_Y0
        star_bytes STRIP_0_X1,STRIP_0_Y1
        star_bytes STRIP_0_X2,STRIP_0_Y2
stars_1_bytes:
        star_bytes STRIP_1_X0,STRIP_1_Y0
        star_bytes STRIP_1_X1,STRIP_1_Y1
        star_bytes STRIP_1_X2,STRIP_1_Y2
        .db     (4*STRIP_1_Y0+5)&255,0, (4*STRIP_1_Y1+5)&255,0, (4*STRIP_1_Y2+5)&255,0
stars_2_bytes:
        star_bytes STRIP_2_X0,STRIP_2_Y0
        star_bytes STRIP_2_X1,STRIP_2_Y1
        .db     (4*STRIP_2_Y0-3)&255,0, (4*STRIP_2_Y0+5)&255,0, (4*STRIP_2_Y1-3)&255,0, (4*STRIP_2_Y1+5)&255,0
flakes_0_bytes:
        flake_0 STRIP_0_X0,STRIP_0_Y0
        flake_0 STRIP_0_X1,STRIP_0_Y1
        flake_0 STRIP_0_X2,STRIP_0_Y2
flakes_1_bytes:
        flake_1 STRIP_1_X0,STRIP_1_Y0
        flake_1 STRIP_1_X1,STRIP_1_Y1
        flake_1 STRIP_1_X2,STRIP_1_Y2
flakes_2_bytes:
        flake_2 STRIP_2_X0,STRIP_2_Y0
        flake_2 STRIP_2_X1,STRIP_2_Y1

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
; 19 lines, and the black of the top of the screen goes out. The time of the work varies: the main
; loop asks several times. The number of the line jumps back meanwhile
top_maybe:
        ld      hl,#top_due
        ld      a,(hl)
        or      a
        ret     z
        in      a,(beam)
        cp      (hl)
        jr      c,top_now
        ld      (hl),a
        inc     hl
        cp      (hl)            ; too early
        ret     c
top_now:
        xor     a
        ld      (top_due),a
top_black:
        ld      de,#0xC010
        call    address
        xor     a
        out     (data),a
        ret
top:    call    top_maybe
        ld      a,(top_due)
        or      a
        jr      nz,top
        ret
sky_top:
        ld      hl,#blank
1$:     in      a,(beam)
        cp      (hl)
        jr      c,1$
        jr      top_black

; --- The message --------------------------------------------------------------

; Its letters go from the right to the left, in the 32 columns of the first two rows. When one of
; them leaves the screen, it takes the next column of the text: for this, the first column of the
; screen never shows. art.py makes the text from message.txt:
;       00-5F   a column of the letters;        80-DF   the same, and the next one
;       E0-EF   stays until the ball has landed so many times
;       F0      the text that follows takes the place of the word on the screen, from the
;               column that comes next;         F1      the end of this
;       F2      other colors: 0 or 16;          FF      the end
; "later" prepares the next column, and most often shows it: it is then behind the first column.
message:
        ld      hl,#text_hold
        ld      a,(height)      ; the ball lands
        or      a
        jr      nz,1$
        or      (hl)
        jr      z,1$
        dec     (hl)
1$:     ld      a,(text_swap)
        or      a
        jr      nz,4$
        or      (hl)
        jr      nz,message_wave
        ld      a,(text_x)
        and     #7
        jr      nz,3$
        ld      a,(column_is)
        dec     a
        jr      z,2$
        jp      p,20$
        call    next_column
        jp      c,message_wave
        call    prepare
2$:     xor     a
        call    show_column
20$:    xor     a
        ld      (column_is),a
3$:     ld      hl,#text_x      ; 2 pixels to the left
        dec     (hl)
        dec     (hl)
        jr      message_wave
4$:     ld      a,(glitch)      ; every other picture, a column of the new word
        rra
        jr      c,message_wave
        ld      a,(column_is)
        or      a
        jr      nz,5$
        call    next_column
        jr      c,message_wave
        call    prepare
5$:     ld      a,(text_swap)
        call    show_column
        ld      hl,#text_swap
        inc     (hl)
        xor     a
        ld      (column_is),a

        ; The scrolling of its 16 lines: the same, or while a word changes, noise around it
message_wave:
        ld      a,(text_x)
        ld      c,a
        ld      de,(wave_at)
        ld      hl,#glitch
        ld      a,(hl)
        or      a
        jr      z,1$
        dec     (hl)
        jr      nz,2$
1$:     ld      a,c
        .rept   16
        ld      (de),a
        inc     e
        .endm
        ret
2$:     bit     0,a             ; the same noise for two pictures
        ret     z
        ld      b,#0x3F         ; how far: 32 pixels, then less and less
        cp      #17
        jr      nc,3$
        srl     b
        cp      #9
        jr      nc,3$
        srl     b
        cp      #5
        jr      nc,3$
        srl     b
3$:     ld      l,(hl)          ; the noise is the start of a voice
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
        .rept   16
        ld      a,(hl)
        inc     hl
        and     b
        add     a,c
        ld      (de),a
        inc     e
        .endm
        ret

; The next column of the text, in A. Carry: none, the message stops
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
        call    inks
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

; Prepares the column A of the letters: the letter in the even bytes, its snow in the odd ones
prepare:
        ld      e,a
        ld      d,#0
        ld      l,a
        ld      h,d
        add     hl,hl
        add     hl,de
        push    hl
        add     hl,hl
        add     hl,hl
        add     hl,de           ; 13 lines, from the line 2 on
        ld      de,#font
        add     hl,de
        ld      de,#column+4
        xor     a
        .rept   13
        ldi
        ld      (de),a
        inc     e
        .endm
        ld      (column+1),a
        ld      (column+3),a
        ld      (column+31),a
        pop     hl
        ld      a,(depth)
        or      a
        ret     z
        dec     a
        ld      e,a
        ld      d,#0
        add     hl,de
        add     hl,hl
        ld      de,#snow_places
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      hl,#snow_runs
        add     hl,de
        ld      b,#0
1$:     ld      c,(hl)          ; how many lines, the first one, then their bytes. 0: the end
        inc     hl
        ld      a,c
        or      a
        ret     z
        ld      a,(hl)
        inc     hl
        add     a,a
        add     a,#<column
        ld      e,a
        ld      d,#>column
2$:     inc     e
        ldi
        jp      pe,2$
        jr      1$

; Writes it on the screen, A columns after the one that is behind the first one: two tiles
show_column:
        ld      b,a
        ld      a,(text_x)
        neg
        rrca
        rrca
        rrca
        add     a,b
        and     #31
        rrca
        rrca
        ld      e,a
        and     #7
        or      #0x40+RING/8
        ld      d,a
        ld      a,e
        and     #0xC0
        out     (control),a
        ld      a,d
        out     (control),a
        ld      hl,#column
        ld      bc,#32*256+data
        xor     a
1$:     .rept   4
        outi
        outi
        nop
        out     (data),a
        nop
        out     (data),a
        .endm
        jp      nz,1$
        ret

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

; What can wait until a picture leaves some time: the next column of the message, then what the next
; voice needs, the tiles of its letters and the colors of its floor. The beam says how much is left
later:  in      a,(beam)
        cp      #0xF6
        ret     nc
        ld      a,(column_is)
        dec     a
        jr      z,2$
        jp      p,3$
        ld      a,(text_half)
        or      a
        jr      nz,1$
        ld      hl,(text_at)
        ld      a,(hl)
        inc     a
        jr      z,1$
        cp      #0xE1           ; the message will stop there first
        jr      nc,3$
1$:     call    next_column
        call    prepare
        ld      a,#1
        ld      (column_is),a
        in      a,(beam)
        cp      #0xF6
        ret     nc
2$:     ld      a,(text_x)
        and     #7
        ld      hl,(text_hold)  ; and text_swap
        or      l
        or      h
        jr      nz,3$
        call    show_column
        ld      a,#2
        ld      (column_is),a
3$:     in      a,(beam)
        cp      #0xF8
        ret     nc
        call    word_tile
        in      a,(beam)
        cp      #0xFA
        ret     nc
        jp      still_more

; --- The copper bars ----------------------------------------------------------

        .macro  bar_end n
        ld      a,(hl)
        ld      (bar_ends+2*n),a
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

; The nearest ones hide the others. The stack writes them, from their last line up
draw_bars:
        ld      a,(phase)
        ld      l,a
        ld      h,#>bar_orders
        ld      l,(hl)
        ld      h,#>bar_lists
        push    hl
        pop     ix
        ld      (save_sp),sp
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
        ld      ix,#wave_loop
        ld      de,(wave_at)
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
        nop
        nop
        nop
        jr      2$

        ; The sky, 125 lines
1$:     ld      a,(de)          ; 36: the scrolling of the next line
        out     (control),a
        ld      a,#0x88
        out     (control),a
        inc     e               ; 46: after the end of the page, the stars again, or the wind
        ld      a,e
        cp      #1
        sbc     a,a
        and     0(ix)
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
        .rept   7               ; 28
        nop
        .endm
        outi                    ; 42
        outi
        jp      nz,1$

        ; Two black lines at the horizon: only the flakes show there
        exx                     ; 40
        ldi
        ldi
        exx
        ld      a,(de)          ; 40: the scrolling of the first one
        out     (control),a
        ld      a,#0x88
        out     (control),a
        inc     e
        ld      a,#16           ; 36
        out     (control),a
        ld      a,#0xC0
        out     (control),a
        ld      hl,#zones       ; 45
        exx
        ld      hl,#floor_rows
        ld      a,(floor)
        ld      b,a
        exx
        wait    1               ; 25
        ld      a,#0
        out     (data),a        ; 26
        nop
        out     (data),a
        ld      a,(de)          ; 36: the scrolling of the second one
        out     (control),a
        ld      a,#0x88
        out     (control),a
        ld      d,#0xC0         ; 7
        call    floor_line      ; 218: the line 128. The sky does not use these colors
        xor     a               ; 33: no more scrolling
        out     (control),a
        ld      a,#0x88
        out     (control),a
        ld      a,#0x16         ; 36: the floor has all its columns
        out     (control),a
        ld      a,#0x80
        out     (control),a
        wait    3               ; 54
        nop
        ld      a,#16           ; 46
        out     (control),a
        ld      a,d
        out     (control),a
        ld      a,(zones+18)    ; the dark squares, in front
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

; While a voice speaks, the floor stands still: 15 sixteenths of a square for the first one, then
; an odd number of squares more. The second one finds the snow on it. This prepares the first one
still:  call    still_more
        ld      a,(still_left)
        or      a
        jr      nz,still
        ld      hl,#pages
        ld      de,#page_runs
1$:     ld      a,(de)
        inc     de
        ld      b,a
        ld      a,(de)
        inc     de
2$:     ld      (hl),a
        inc     l
        djnz    2$
        jr      nz,1$           ; L is 0 again
        ret

page_runs:                      ; for the lines 0 to 126, 127, 128 to 191, 192 to 254, 255
        .db     127,>lines2, 1,>sides, 64,>squares, 63,>sides, 1,>lines2

; One more line of the floor, from the last one, and one more line of the borders: beside the floor and
; under it, up to the line 215. The border above the sky is black
still_more:
        ld      hl,#still_left
        ld      a,(hl)
        or      a
        ret     z
        dec     (hl)
        ld      b,(hl)
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      e,(hl)
        ld      a,b
        add     a,#<floor_rows
        ld      l,a
        ld      h,#>floor_rows
        ld      a,(hl)
        add     a,c
        and     #0x87
        rlca
        add     a,a
        add     a,a
        add     a,#2
        or      e
        ld      l,a
        ld      h,#>still_colors
        ld      a,b
        add     a,a
        jr      nz,1$
        ld      a,#128          ; the line 128 goes out last, in the place of a line that nobody sees
1$:     push    de
        ld      e,a
        ld      d,#>squares
        ldi
        ldi
        pop     de
        ld      a,e
        add     a,#18
        ld      l,a
        ld      c,(hl)          ; the dark squares, in front
        inc     b               ; ldi has not changed it: BC was more than 2
        ld      a,b
        ld      hl,#sides+1
        ld      (hl),c
        cp      #24
        ret     nc
        add     a,a
        add     a,#129
        ld      l,a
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

first:  .db     32              ; intro
        .db     191,0xFF        ; phase, way
        .db     0xF8            ; floor
        .db     5,36            ; sixth, turn
        .db     0,1             ; hop_left, hop_times
        .dw     0,hops-4        ; hop_at, hop_entry
        .dw     32+SKY_START+1  ; sky_wait
        .dw     text_end        ; text_at
        .db     32+EVENT_FIRST+1 ; event_wait
        .dw     events+1        ; event_at
        .db     STAR_WHERE&255,STAR_WHERE/256&255,STAR_WHERE/65536      ; star_at
        .dw     STAR_SPEED,STAR_PUSH    ; star_speed, star_gain
        .db     <scrolls        ; wave_loop
        .dw     star_wave       ; wave_at
        .dw     (256-170)*256,0 ; pom_at, pom_speed
        .db     96,96           ; ball_was
        .db     WORDS_1         ; tiles_left, tiles_from, tiles_to
        .dw     words_1,0x4000+32*WORD_TILES
        .db     64,15*8,0       ; still_left, still_floor, still_zones
first_end:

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

still_colors:                   ; 24 bytes for the violet, 8 for nothing, 24 for the snow: a page starts here
        .incbin "zones.bin"
ball_moves:
        .incbin "moves.bin"     ; 192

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
        .macro  bar_red n
        bar     n,0x01,0x02,0x03,0x17,0x2B,0x3F
        .endm
        .macro  bar_white n
        bar     n,0x10,0x25,0x3A,0x3E,0x3F,0x3F
        .endm

        .bndry  0x100
bar_0:  bar_red 0               ; a candy cane
        bar_white 1
        bar_red 2
        bar_white 3
        bar_red 4
        bar_white 5
        bar_red 6
        ld      sp,(save_sp)
        ret
wind_steps:
        .incbin "wind.bin"      ; 68

        .bndry  0x100
bar_orders:
        .incbin "barorder.bin"  ; 192
hop48:  .incbin "hop48.bin"
hop12:  .incbin "hop12.bin"

        .bndry  0x100
bar_lists:
        .incbin "barlists.bin"  ; 176
hop24:  .incbin "hop24.bin"
fall:   .incbin "fall.bin"
drop:   .incbin "drop.bin"

        .bndry  0x100
shadow_widths:
        .incbin "shadow.bin"    ; 192
text_inks:
        .incbin "inks.bin"      ; 32
bar_moves:
        .incbin "bars.bin"
hop96:  .incbin "hop96.bin"
sky_changes:
        .incbin "sky.bin"
sky_columns:
        .incbin "columns.bin"
floor_map:
        .incbin "map.bin"
cells:  .incbin "cells.bin"
floor_tiles:
        .incbin "floor.bin"
        .incbin "behind.bin"
words_1:
        .incbin "words1.bin"
words_2:
        .incbin "words2.bin"
sprite_lists:
        .incbin "sprites.bin"
font:   .incbin "font.bin"
snow_places:
        .incbin "snowat.bin"
snow_runs:
        .incbin "snow.bin"
text:   .incbin "text.bin"
text_end = . - 1
events:
        .include "timeline.inc"
ball_tiles:
        .incbin "ball.bin"
hat_tiles:
        .incbin "hat.bin"
        .include "music.asm"
        .include "voices.asm"

; The header that the American console looks for. rom.py writes the checksum
        .org    0x7FF0
        .ascii  "TMR SEGA"
        .db     0,0, 0,0, 0,0,0
        .db     0x4C            ; an export console, 32 KB
