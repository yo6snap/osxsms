; SPDX-FileCopyrightText: 2026 Olivier Parra
; SPDX-FileContributor: Claude (Anthropic)
; SPDX-License-Identifier: MIT
;
; A sky whose color changes on every line, for the Master System. The dusk falls
; over a lake, the stars come out, then the sun comes back: 1536 pictures, about
; 26 seconds.
;
; The video chip has two palettes of 16 colors, too few for such a sky. So the
; program changes two colors between each line and the next one. An emulator
; that reads its palettes once per picture shows a flat sky instead.
;
; python3 tools/assemble.py makes sky.ihx from this file, for the bench.

        .module sky
        .area   CODE (ABS)

data    = 0xBE                  ; the video chip: its memory and its colors
control = 0xBF                  ; its addresses, its registers and its status
sound   = 0x7F

; In RAM
sky_colors  = 0xC000            ; 416 colors, from the night down to the dusk
lake_colors = 0xC200            ; the same sky in the water: darker, upside down
lines       = 0xC400            ; the color of each line of the next picture
sprite_y    = 0xC4C0            ; the sprites: 31 lines, and a mark for the end
sprite_x    = 0xC4E0            ; their columns and their tiles
position    = 0xC520            ; the hour: 0 = night, 0xFF00 = a high sun
step        = 0xC522            ; what each picture adds to it
clock       = 0xC524            ; one more at each picture

        .org    0x0000
        di
        im      1
        ld      sp,#0xDFF0
        jp      start

; The interrupt of the video chip: at the start of each line, or after the last
        .org    0x0038
        in      a,(control)     ; this read ends it
        ei
        ret

        .org    0x0066          ; the Pause button does nothing
        retn

; A value, then 0x80 and the number of its register
registers:
        .db     0x06,0x80       ; mode 4, the one of the Master System
        .db     0xA0,0x81       ; the screen off, an interrupt after the picture
        .db     0xFF,0x82       ; the map of the screen at 0x3800
        .db     0xFF,0x83
        .db     0xFF,0x84
        .db     0xFF,0x85       ; the sprites at 0x3F00
        .db     0xFB,0x86       ; their tiles at 0x0000
        .db     0x00,0x87       ; the backdrop: color 16, the one of the sky
        .db     0x00,0x88       ; no scrolling
        .db     0x00,0x89
        .db     0x00,0x8A       ; an interrupt on each line, not one out of n
registers_end:

; The sky is painted in three ways, and nobody must see where they meet: the
; backdrop alone, then tiles next to a hidden left column, then tiles alone.
top:
        .db     0xA0,0x81       ; lines 0 to 7: the screen off
        .db     0x36,0x80       ; the left column hidden, an interrupt per line
changes:                        ; a register, then for how many lines
        .db     0xE0,0x81,88    ; lines 8 to 95: the screen on
        .db     0x16,0x80,96    ; lines 96 to 191: the left column back
        .db     0x06,0x80,0     ; no more interrupts on the lines

start:  ld      a,#0x9F         ; silence on the four channels
1$:     out     (sound),a
        add     a,#0x20
        jr      nc,1$

        ld      hl,#registers
        ld      bc,#(registers_end-registers)*256+control
        otir
        ld      de,#0xC000
        call    address
        ld      hl,#palettes
        ld      bc,#32*256+data
        otir

        ld      ix,#pictures
2$:     ld      a,0(ix)         ; its first tile, or 0 after the last picture
        inc     ix
        or      a
        jr      z,3$
        ld      c,0(ix)
        inc     ix
        ld      b,0(ix)
        inc     ix
        call    draw
        jr      2$

3$:     ld      a,#0x80         ; the light on the water, in eight positions:
4$:     push    ix              ; each one starts a line lower in the drawing
        push    af
        ld      bc,#0x0103
        call    draw
        pop     af
        pop     ix
        ld      de,#24
        add     ix,de
        add     a,#3
        cp      #0x80+8*3
        jr      nz,4$

        ld      de,#0x7800
        call    address
        ld      hl,#map
        ld      bc,#32*24
5$:     ld      a,(hl)          ; the tile, whose number is the character
        inc     hl
        out     (data),a
        cp      #'_
        ld      a,#0x18         ; in front of the sprites, with their palette
        jr      nz,6$
        ld      a,#0x10         ; the water has the other palette
6$:     out     (data),a
        dec     bc
        ld      a,b
        or      c
        jr      nz,5$

        ld      ix,#sky_colors
        ld      hl,#sky
        call    blend
        ld      ix,#lake_colors
        ld      hl,#lake
        call    blend

        ld      hl,#sprite_x    ; the sun: 4 rows of 4 sprites
        ld      b,#0xA0         ; its first tile
7$:     ld      a,b
        and     #3
        add     a,a
        add     a,a
        add     a,a
        add     a,#68
        ld      (hl),a
        inc     hl
        ld      (hl),b
        inc     hl
        inc     b
        ld      a,b
        cp      #0xB0
        jr      nz,7$

        ld      hl,#0xFF00      ; the sun is up, and goes down
        ld      (position),hl
        ld      hl,#-85         ; 768 pictures from one end to the other
        ld      (step),hl
        xor     a
        ld      (clock),a
        in      a,(control)     ; forget the interrupts of the past
        ei

; --- For each picture: first, all that moves ----------------------------------

picture:
        halt                    ; the chip has shown the last line
        di                      ; an interrupt would lose A
        ld      hl,#top
        ld      bc,#4*256+control
        otir

        ld      hl,#clock
        inc     (hl)
        ld      hl,(position)
        ld      de,(step)
        add     hl,de
        ld      (position),hl
        ld      a,h
        or      l
        jr      z,1$
        ld      a,h
        inc     a
        jr      nz,sky_and_lake
1$:     ld      hl,#0           ; at both ends, turn back
        or      a
        sbc     hl,de
        ld      (step),hl

sky_and_lake:
        ld      a,(position+1)
        ld      c,a
        ld      b,#0
        ld      hl,#sky_colors+8
        add     hl,bc
        ld      de,#lines
        ld      bc,#144
        ldir
        ld      c,a
        ld      hl,#lake_colors+264
        or      a
        sbc     hl,bc
        ld      bc,#48
        ldir

sun:    ld      hl,(position)   ; behind the mountains up to position 0x8C00
        ld      de,#-0x8C00
        add     hl,de
        jr      c,1$
        ld      hl,#0
1$:     srl     h               ; then 11/16 of it: 1/2 + 1/8 + 1/16
        rr      l
        ld      d,h
        ld      e,l
        srl     d
        rr      e
        srl     d
        rr      e
        add     hl,de
        srl     d
        rr      e
        add     hl,de
        ld      a,#135
        sub     h
        ld      hl,#sprite_y
        ld      c,#4            ; 4 rows of 4 sprites
2$:     ld      b,#4
3$:     ld      (hl),a
        inc     hl
        djnz    3$
        add     a,#8
        dec     c
        jr      nz,2$

night:  ld      ix,#sprite_x+2*16
        ld      de,#stars
        ld      bc,#15*256+107  ; the first star comes out under position 107
1$:     ld      a,(de)
        inc     de
        ld      0(ix),a
        inc     ix
        ld      a,(clock)       ; for 8 pictures out of 128, it shines less
        rrca
        rrca
        rrca
        add     a,b
        add     a,b
        add     a,b
        and     #15
        ld      a,#'*
        jr      nz,2$
        ld      a,#'+
2$:     ld      0(ix),a
        inc     ix
        ld      a,(position+1)
        cp      c
        ld      a,(de)
        inc     de
        jr      c,3$
        ld      a,#0xE0         ; not yet: under the screen
3$:     ld      (hl),a
        inc     hl
        ld      a,c
        sub     #5              ; the next star, a little later
        ld      c,a
        djnz    1$
        ld      (hl),#0xD0      ; no more sprites

; --- Then the memory of the chip, while it shows nothing ----------------------

        ld      de,#0x7F00
        call    address
        ld      hl,#sprite_y
        ld      bc,#32*256+data
        otir
        ld      de,#0x7F80
        call    address
        ld      bc,#62*256+data
        otir

mountains:
        ld      a,(position+1)
        ld      bc,#0x111E      ; color 30
        cp      #141
        jr      nc,1$
        ld      b,#0x10
        cp      #52
        jr      nc,1$
        ld      b,#0x00
1$:     call    color

windows:
        ld      bc,#0x001F      ; color 31, dark by day
        ld      de,#0x5F00      ; and on the lake three tiles of water, '_
        ld      a,(position+1)
        cp      #158
        jr      nc,1$
        ld      a,(clock)       ; at night, the light of a television
        rrca
        rrca
        and     #31
        ld      hl,#television
        ld      c,a
        add     hl,bc
        ld      b,(hl)
        ld      c,#31
        ld      a,(clock)       ; and its reflection: 8 positions of 3 tiles
        rrca
        rrca
        rrca
        cpl
        and     #7
        ld      d,a
        add     a,a
        add     a,d
        add     a,#0x80
        ld      d,a
        inc     e
1$:     call    color
        ld      c,#13           ; the same light in the palette of the lake
        call    color
        ld      hl,#0x7CAC      ; row 18, column 22 of the map
        ld      c,#4
2$:     ld      a,l
        out     (control),a
        ld      a,h
        out     (control),a
        ld      a,d
        ld      b,#3
3$:     out     (data),a
        push    af
        ld      a,#0x10
        out     (data),a
        pop     af
        add     a,e
        djnz    3$
        ld      a,l
        add     a,#64
        ld      l,a
        jr      nc,4$
        inc     h
4$:     dec     c
        jr      nz,2$

; --- And the colors of the lines ----------------------------------------------

; A line lasts 228 cycles. After its interrupt, the beam reaches the picture in
; 25 cycles, then crosses it in 171 (the timings of MAME). Two colors change
; after that, at cycles 197 and 216: 15 is the water, 16 the sky, the backdrop
; and the border. Then the program waits for the next interrupt.

show:   ld      hl,#lines
        ld      c,#control
        ld      de,#0xC00F      ; to write at color 15
        ld      b,#8
        exx
        ld      hl,#changes
        exx
        ei
        jr      3$

1$:     ld      a,#5            ; wait 86 cycles, as long as a change takes
2$:     dec     a
        jr      nz,2$
        nop
3$:     out     (c),e
        out     (c),d
        ld      a,(hl)
        inc     hl
        nop
        nop
        nop
        out     (data),a
        nop
        nop
        out     (data),a
        halt
        djnz    1$
        exx
        ld      a,(hl)
        inc     hl
        out     (control),a
        ld      a,(hl)
        inc     hl
        out     (control),a
        ld      a,(hl)
        inc     hl
        exx
        ld      b,a
        or      a
        jr      nz,3$
        jp      picture

; --- Routines -----------------------------------------------------------------

; The next bytes go to the address DE of the chip, plus 0x4000 to write in its
; memory, or 0xC000 in its colors.
address:
        ld      a,e
        out     (control),a
        ld      a,d
        out     (control),a
        ret

; Gives the value B to the color C.
color:  ld      a,c
        out     (control),a
        ld      a,#0xC0
        out     (control),a
        ld      a,b
        out     (data),a
        ret

; Makes tiles from a drawing. IX: its text. A: the first tile. C and B: its
; width and its height, in tiles. IX ends after the text.
draw:   ld      l,a
        ld      h,#0x02         ; 0x4000 + 32 times the tile
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ex      de,hl
        call    address
        ld      a,c
        add     a,a
        add     a,a
        add     a,a
        ld      e,a             ; characters in a line of the drawing
        ld      d,#0
1$:     push    bc              ; a row of tiles
        push    ix
2$:     push    ix              ; a tile
        ld      b,#8
3$:     push    bc              ; a line of the tile
        push    de
        push    ix
        ld      b,#8
4$:     ld      a,0(ix)         ; one bit of each pixel to each of four bytes
        inc     ix
        rra
        rl      l
        rra
        rl      h
        rra
        rl      e
        rra
        rl      d
        djnz    4$
        ld      a,l
        out     (data),a
        ld      a,h
        out     (data),a
        ld      a,e
        out     (data),a
        ld      a,d
        out     (data),a
        pop     ix
        pop     de
        pop     bc
        add     ix,de
        djnz    3$
        pop     ix
        ld      b,#8
5$:     inc     ix
        djnz    5$
        dec     c
        jr      nz,2$
        pop     ix
        ld      b,#8
6$:     add     ix,de
        djnz    6$
        pop     bc
        djnz    1$
        ret

; Blends a list of colors, HL, into 32 lines from each one to the next, IX:
; the second color comes more and more often.
blend:  ld      d,(hl)
        inc     hl
        ld      e,(hl)
        ld      a,e
        inc     a
        ret     z               ; 0xFF ends the list
        ld      iy,#mixture
        ld      c,#4
1$:     ld      a,0(iy)
        inc     iy
        ld      b,#8
2$:     rlca
        ld      0(ix),d
        jr      nc,3$
        ld      0(ix),e
3$:     inc     ix
        djnz    2$
        dec     c
        jr      nz,1$
        jr      blend

mixture:
        .db     0b00000001
        .db     0b00010010
        .db     0b10110111
        .db     0b01111111

; --- Colors, 0b00BBGGRR -------------------------------------------------------

sky:    .db     0x00,0x00,0x00,0x10,0x10,0x20,0x21,0x22
        .db     0x13,0x17,0x07,0x0B,0x0F,0x1F,0xFF
lake:   .db     0x1A,0x0A,0x06,0x02,0x12,0x12,0x21,0x10
        .db     0x10,0x10,0x10,0x00,0x00,0x00,0xFF

palettes:
        .db     0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        .db     0,0,0,0,0,0,0,0,0x2F,0,0x3F,0x2A,0,0,0,0

television:
        .db     0x39,0x39,0x39,0x3A,0x3A,0x3A,0x3A,0x2A
        .db     0x3E,0x3E,0x35,0x35,0x35,0x35,0x35,0x39
        .db     0x3A,0x3E,0x3E,0x3E,0x3E,0x29,0x29,0x2A
        .db     0x35,0x35,0x3A,0x3A,0x3A,0x3E,0x39,0x39

; The column and the line of each star
stars:  .db     20,18, 52,44, 76,10, 100,60, 118,28, 140,72, 158,14, 180,50
        .db     203,30, 226,64, 244,20, 34,78, 88,88, 212,84, 168,96

; --- Drawings -----------------------------------------------------------------

; One character per pixel: its low four bits are the number of its color.
;       space    0      the sky                 8        8      the sun
;       #        3      the land, the house     *       10      a star
;       .       14      the mountains           +       11      a dim star
;       o       15      the windows
; and in the palette of the lake:
;       _       15      the water               =       13      the light on it
; Before each drawing: its first tile, its width and its height in tiles.

pictures:
        .db     0x20,1,1        ; the sky, for the spaces of the map
        .ascii  "        "
        .ascii  "        "
        .ascii  "        "
        .ascii  "        "
        .ascii  "        "
        .ascii  "        "
        .ascii  "        "
        .ascii  "        "

        .db     '_,1,1
        .ascii  "________"
        .ascii  "________"
        .ascii  "________"
        .ascii  "________"
        .ascii  "________"
        .ascii  "________"
        .ascii  "________"
        .ascii  "________"

        .db     'a,4,1          ; a, b, c and d: the top of a mountain
        .ascii  "              ....              "
        .ascii  "            ........            "
        .ascii  "          ............          "
        .ascii  "        ................        "
        .ascii  "      ....................      "
        .ascii  "    ........................    "
        .ascii  "  ............................  "
        .ascii  "................................"

        .db     'e,2,1          ; e: the mountain, f: its foot by the lake
        .ascii  "................"
        .ascii  "................"
        .ascii  "................"
        .ascii  "................"
        .ascii  "................"
        .ascii  "........########"
        .ascii  "........########"
        .ascii  "........########"

        .db     'g,1,2          ; g and h: a fir
        .ascii  "...#...."
        .ascii  "..###..."
        .ascii  ".#####.."
        .ascii  "..###..."
        .ascii  ".#####.."
        .ascii  "#######."
        .ascii  "..###..."
        .ascii  ".#####.."
        .ascii  "#######."
        .ascii  ".#####.."
        .ascii  "#######."
        .ascii  "...#...."
        .ascii  "...#...."
        .ascii  "########"
        .ascii  "########"
        .ascii  "########"

        .db     'A,3,3          ; A to I: the house
        .ascii  "........................"
        .ascii  "........#..#..#........."
        .ascii  "........#..#..#........."
        .ascii  "........#######........."
        .ascii  "........#..#..#........."
        .ascii  "...........#............"
        .ascii  "...........#.....##....."
        .ascii  "...........#..##.##....."
        .ascii  "...........#..##.##....."
        .ascii  "....################...."
        .ascii  "...##################..."
        .ascii  "..####################.."
        .ascii  ".######################."
        .ascii  "########################"
        .ascii  "..####################.."
        .ascii  "..####################.."
        .ascii  "..###ooooo####ooooo###.."
        .ascii  "..###ooooo####ooooo###.."
        .ascii  "..###ooooo####ooooo###.."
        .ascii  "..###ooooo####ooooo###.."
        .ascii  "..####################.."
        .ascii  "########################"
        .ascii  "########################"
        .ascii  "########################"

        .db     '*,1,1
        .ascii  "*       "
        .ascii  "        "
        .ascii  "        "
        .ascii  "        "
        .ascii  "        "
        .ascii  "        "
        .ascii  "        "
        .ascii  "        "

        .db     '+,1,1
        .ascii  "+       "
        .ascii  "        "
        .ascii  "        "
        .ascii  "        "
        .ascii  "        "
        .ascii  "        "
        .ascii  "        "
        .ascii  "        "

        .db     0xA0,4,4        ; the sun
        .ascii  "                                "
        .ascii  "                                "
        .ascii  "             8888888            "
        .ascii  "          8888888888888         "
        .ascii  "        88888888888888888       "
        .ascii  "       8888888888888888888      "
        .ascii  "      888888888888888888888     "
        .ascii  "     88888888888888888888888    "
        .ascii  "    8888888888888888888888888   "
        .ascii  "    8888888888888888888888888   "
        .ascii  "   888888888888888888888888888  "
        .ascii  "   888888888888888888888888888  "
        .ascii  "   888888888888888888888888888  "
        .ascii  "  88888888888888888888888888888 "
        .ascii  "  88888888888888888888888888888 "
        .ascii  "  88888888888888888888888888888 "
        .ascii  "  88888888888888888888888888888 "
        .ascii  "  88888888888888888888888888888 "
        .ascii  "  88888888888888888888888888888 "
        .ascii  "  88888888888888888888888888888 "
        .ascii  "   888888888888888888888888888  "
        .ascii  "   888888888888888888888888888  "
        .ascii  "   888888888888888888888888888  "
        .ascii  "    8888888888888888888888888   "
        .ascii  "    8888888888888888888888888   "
        .ascii  "     88888888888888888888888    "
        .ascii  "      888888888888888888888     "
        .ascii  "       8888888888888888888      "
        .ascii  "        88888888888888888       "
        .ascii  "          8888888888888         "
        .ascii  "             8888888            "
        .ascii  "                                "

        .db     0               ; the end, but for the light on the water
        .ascii  "_____=====____=====_____"
        .ascii  "________________________"
        .ascii  "_____=====____=====_____"
        .ascii  "________________________"
        .ascii  "________________________"
        .ascii  "_____=====____=====_____"
        .ascii  "________________________"
        .ascii  "________________________"
        .ascii  "_____=====____=====_____"
        .ascii  "________________________"
        .ascii  "_____=====____=====_____"
        .ascii  "________________________"
        .ascii  "________________________"
        .ascii  "_____=====____=====_____"
        .ascii  "________________________"

; The screen: each character is the number of its tile.
map:
        .ascii  "                                "
        .ascii  "                                "
        .ascii  "                                "
        .ascii  "                                "
        .ascii  "                                "
        .ascii  "                                "
        .ascii  "                                "
        .ascii  "                                "
        .ascii  "                                "
        .ascii  "                                "
        .ascii  "                                "
        .ascii  "                                "
        .ascii  "            abcd                "
        .ascii  "          abeeeecd      abcd    "
        .ascii  "  abcd  abeeeeeeeecd  abeeeecbcd"
        .ascii  "abeeeecbeeeeeeeeeeeecbABCeeeeeee"
        .ascii  "eeegegegeeeeeeeeegeeeeDEFeegegee"
        .ascii  "fffhfhfhfffffffffhffffGHIffhfhff"
        .ascii  "________________________________"
        .ascii  "________________________________"
        .ascii  "________________________________"
        .ascii  "________________________________"
        .ascii  "________________________________"
        .ascii  "________________________________"

; The header that the American console looks for. The bench writes the checksum.
        .org    0x7FF0
        .ascii  "TMR SEGA"
        .db     0,0, 0,0, 0,0,0
        .db     0x4C            ; an export console, 32 KB
