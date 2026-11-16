"""The Workshop cover for ZeD Multi-Slot (Nov 16 2026).

The same pixel style as ZeD-GUI's own cover (ZeD.UI: ZeDUI/workshop/thumbnail/src_1993_dark.py): a 128 x 128
picture drawn pixel by pixel, the American flag desktop, the white menu bar, a ZeD Dark window, the tape across
the foot (BETA, as on ZeD-GUI's). Inside the window: a bag's grid with a rifle lying 1 x 4, an axe standing 2 x 4, a first aid kit 2 x 2
and small things in single squares, and a green outline where the next item fits (the place-mode outline).

Writes three files beside the mod (the game and Steam read them):
  preview.png  512 x 512, the Workshop listing picture (nearest-neighbour, no blur)
  poster.png   512 x 512, the picture in the game's Mods list
  icon.png      64 x 64, the small one in the game's Mods list

usage: python -I tools/make_cover.py <out-dir>
"""
import os
import sys

from PIL import Image, ImageDraw

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
G = 128
INK, WHT = (16, 16, 16), (255, 255, 255)
BASE, SURF1 = (0x1a, 0x1a, 0x1e), (0x22, 0x22, 0x26)
FRAME, STRIPE = (0x6a, 0x6a, 0x72), (0x44, 0x44, 0x4a)
TEXT, ACCENT = (0xd4, 0xd4, 0xd8), (0x47, 0xA1, 0x8C)
BAND, BANDD = (0x44, 0x88, 0xCC), (0x2F, 0x5F, 0x8E)
CELL, CELLLINE = (0x2c, 0x2c, 0x31), (0x3e, 0x3e, 0x45)
OK = (0x4a, 0xc0, 0x5a)
TAPE, INKT = (246, 206, 38), (20, 20, 20)
FLAG_R, FLAG_W, FLAG_B = (178, 34, 52), (236, 236, 236), (60, 59, 110)
WOOD, WOODD = (150, 96, 52), (104, 64, 34)
STEEL, STEELD, STEELL = (140, 144, 150), (84, 88, 94), (196, 200, 206)
KIT, KITD = (196, 48, 48), (140, 30, 34)
BRASS, BRASSD = (214, 170, 60), (150, 112, 34)
DISC = (180, 190, 220)

F35 = {'A': ["010", "101", "111", "101", "101"], 'D': ["110", "101", "101", "101", "110"], 'E': ["111", "100", "110", "100", "111"],
       'F': ["111", "100", "110", "100", "100"], 'G': ["011", "100", "101", "101", "011"], 'I': ["111", "010", "010", "010", "111"],
       'L': ["100", "100", "100", "100", "111"], 'N': ["1001", "1101", "1011", "1001", "1001"], 'O': ["010", "101", "101", "101", "010"],
       'P': ["110", "101", "110", "100", "100"], 'R': ["110", "101", "110", "101", "101"], 'S': ["011", "100", "010", "001", "110"],
       'T': ["111", "010", "010", "010", "010"], 'U': ["101", "101", "101", "101", "111"], 'V': ["101", "101", "101", "101", "010"],
       'W': ["10001", "10001", "10101", "10101", "01010"], 'C': ["011", "100", "100", "100", "011"], 'H': ["101", "101", "111", "101", "101"],
       'Z': ["111", "001", "010", "100", "111"], 'K': ["101", "101", "110", "101", "101"], 'M': ["10001", "11011", "10101", "10001", "10001"],
       '-': ["00", "00", "11", "00", "00"], ' ': ["00", "00", "00", "00", "00"]}
F57 = {'A': ["01110", "10001", "10001", "11111", "10001", "10001", "10001"], 'B': ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
       'D': ["11110", "10001", "10001", "10001", "10001", "10001", "11110"], 'E': ["11111", "10000", "11110", "10000", "10000", "10000", "11111"],
       'F': ["11111", "10000", "10000", "11110", "10000", "10000", "10000"], 'G': ["01111", "10000", "10000", "10011", "10001", "10001", "01111"],
       'H': ["10001", "10001", "11111", "10001", "10001", "10001", "10001"], 'I': ["111", "010", "010", "010", "010", "010", "111"],
       'K': ["10001", "10010", "10100", "11000", "10100", "10010", "10001"], 'L': ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
       'M': ["10001", "11011", "10101", "10001", "10001", "10001", "10001"], 'N': ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
       'O': ["01110", "10001", "10001", "10001", "10001", "10001", "01110"], 'P': ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
       'Q': ["01110", "10001", "10001", "10001", "10101", "10010", "01101"], 'R': ["11110", "10001", "10001", "11110", "10010", "10001", "10001"],
       'S': ["01111", "10000", "10000", "01110", "00001", "00001", "11110"], 'T': ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
       'U': ["10001", "10001", "10001", "10001", "10001", "10001", "01110"], 'Z': ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
       'Y': ["10001", "10001", "01010", "00100", "00100", "00100", "00100"], 'W': ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
       'C': ["01111", "10000", "10000", "10000", "10000", "10000", "01111"],
       '-': ["000", "000", "000", "111", "000", "000", "000"], '.': ["0", "0", "0", "0", "0", "0", "1"], ' ': ["000"] * 7}


class Art:
    def __init__(s):
        s.im = Image.new("RGB", (G, G), BASE); s.px = s.im.load(); s.d = ImageDraw.Draw(s.im)
    def P(s, x, y, c):
        if 0 <= x < G and 0 <= y < G: s.px[x, y] = c
    def R(s, x0, y0, x1, y1, c): s.d.rectangle([x0, y0, x1, y1], fill=c)
    def text(s, t, x, y, c, font=F35, gap=1):
        for ch in t:
            g = font.get(ch, font[' '])
            for j, row in enumerate(g):
                for i, b in enumerate(row):
                    if b == '1': s.P(x + i, y + j, c)
            x += len(g[0]) + gap
        return x
    @staticmethod
    def tw(t, font=F35, gap=1): return sum(len(font.get(ch, font[' '])[0]) + gap for ch in t) - gap
    def bold(s, t, cx, y, c, gap=2):
        w = s.tw(t, F57, gap) + 1
        x = cx - w // 2
        s.text(t, x, y, c, F57, gap); s.text(t, x + 1, y, c, F57, gap)
    def desktop(s):
        for y in range(G):
            for x in range(G):
                st = max(0, min(12, (y - 11) * 13 // 105))
                if x < 52 and st < 7:
                    star = (y - 11) % 4 == 1 and (x + (2 if ((y - 11) // 4) % 2 else 0)) % 4 == 1
                    s.px[x, y] = FLAG_W if star else FLAG_B
                else:
                    s.px[x, y] = FLAG_R if st % 2 == 0 else FLAG_W
    def menubar(s, items):
        s.R(0, 0, G - 1, 9, WHT); s.R(0, 10, G - 1, 10, INK)
        x = 4
        s.R(x, 2, x + 5, 2, INK); s.P(x + 4, 3, INK); s.P(x + 3, 4, INK); s.P(x + 2, 5, INK); s.P(x + 1, 6, INK); s.R(x, 7, x + 5, 7, INK)
        x += 12
        for it in items: x = s.text(it, x, 3, INK) + 6
    def window(s, x0, y0, x1, y1, title):
        s.R(x0 + 1, y0 + 1, x1 + 1, y1 + 1, INK)
        s.R(x0, y0, x1, y1, SURF1); s.d.rectangle([x0, y0, x1, y1], outline=FRAME)
        ty = y0 + 1
        for y in range(ty + 1, ty + 9, 2): s.R(x0 + 2, y, x1 - 2, y, STRIPE)
        s.R(x0, ty + 10, x1, ty + 10, FRAME)
        s.R(x0 + 7, ty + 1, x0 + 15, ty + 9, SURF1); s.d.rectangle([x0 + 8, ty + 2, x0 + 14, ty + 8], outline=FRAME)
        w = s.tw(title) + 8; cx = (x0 + x1) // 2
        s.R(cx - w // 2, ty + 1, cx + w // 2, ty + 9, SURF1)
        s.text(title, cx - s.tw(title) // 2, ty + 3, ACCENT)
        return y0 + 12


# ---- the bag's grid: 12 x 5 squares of 8 px ----
CS, COLS, ROWS = 8, 12, 5
GX, GY = 16, 44


def cell(c, r): return GX + c * CS, GY + r * CS


def grid(A):
    A.R(GX - 1, GY - 1, GX + COLS * CS, GY + ROWS * CS, CELLLINE)
    for r in range(ROWS):
        for c in range(COLS):
            x, y = cell(c, r)
            A.R(x, y, x + CS - 2, y + CS - 2, CELL)


def slot(A, c, r, w, h):
    """an item's space: one block over w x h squares, inner grid lines gone, a 1 px frame in the accent"""
    x0, y0 = cell(c, r)
    x1, y1 = x0 + w * CS - 2, y0 + h * CS - 2
    A.R(x0, y0, x1, y1, (0x30, 0x3a, 0x38))
    A.d.rectangle([x0, y0, x1, y1], outline=ACCENT)
    return x0, y0, x1, y1


def rifle(A, c, r):
    x0, y0, x1, y1 = slot(A, c, r, 4, 1)
    m = y0 + 3
    A.R(x0 + 2, m - 1, x0 + 10, m + 1, WOOD); A.R(x0 + 2, m + 1, x0 + 5, m + 2, WOODD)     # the stock
    A.R(x0 + 11, m - 1, x0 + 16, m, STEELD); A.P(x0 + 13, m + 1, STEELD)                   # the action, the trigger guard
    A.R(x0 + 12, m - 2, x0 + 15, m - 2, STEEL)                                             # the scope
    A.R(x0 + 17, m - 1, x1 - 2, m - 1, STEEL); A.R(x0 + 17, m, x0 + 22, m, WOOD)           # the barrel, the fore-end


def axe(A, c, r):
    x0, y0, x1, y1 = slot(A, c, r, 2, 4)
    hx = x0 + 9
    A.R(hx, y0 + 3, hx + 1, y1 - 2, WOOD); A.R(hx + 1, y0 + 5, hx + 1, y1 - 2, WOODD)       # the handle
    A.R(hx - 5, y0 + 2, hx - 1, y0 + 8, STEEL); A.R(hx - 6, y0 + 3, hx - 6, y0 + 7, STEELL)  # the blade
    A.R(hx + 2, y0 + 3, hx + 3, y0 + 6, STEELD)                                             # the poll


def kit(A, c, r):
    x0, y0, x1, y1 = slot(A, c, r, 2, 2)
    A.R(x0 + 2, y0 + 3, x1 - 2, y1 - 2, KIT); A.R(x0 + 2, y1 - 2, x1 - 2, y1 - 2, KITD)
    A.R(x0 + 6, y0 + 1, x0 + 8, y0 + 2, KITD)                                               # the handle
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2 + 1
    A.R(cx - 1, cy - 3, cx + 1, cy + 3, WHT); A.R(cx - 3, cy - 1, cx + 3, cy + 1, WHT)


def shells(A, c, r):
    x0, y0, _, _ = slot(A, c, r, 1, 1)
    for i in range(3):
        A.R(x0 + 1 + i * 2, y0 + 2, x0 + 1 + i * 2, y0 + 4, KIT); A.P(x0 + 1 + i * 2, y0 + 5, BRASS)


def disc(A, c, r):
    x0, y0, _, _ = slot(A, c, r, 1, 1)
    A.d.ellipse([x0 + 1, y0 + 1, x0 + 5, y0 + 5], fill=DISC); A.P(x0 + 3, y0 + 3, SURF1)


def hammer(A, c, r):
    x0, y0, x1, y1 = slot(A, c, r, 1, 2)
    A.R(x0 + 3, y0 + 4, x0 + 3, y1 - 2, WOOD)
    A.R(x0 + 1, y0 + 2, x0 + 5, y0 + 3, STEEL); A.P(x0 + 1, y0 + 4, STEELD)


def ghost(A, c, r, w, h):
    """place mode: a dashed green outline where the item being moved would go"""
    x0, y0 = cell(c, r)
    x1, y1 = x0 + w * CS - 2, y0 + h * CS - 2
    for x in range(x0, x1 + 1):
        if (x - x0) % 3 != 2: A.P(x, y0, OK); A.P(x, y1, OK)
    for y in range(y0, y1 + 1):
        if (y - y0) % 3 != 2: A.P(x0, y, OK); A.P(x1, y, OK)


def cover():
    A = Art(); A.desktop(); A.menubar(["FILE", "EDIT", "VIEW", "SPECIAL"])
    top = A.window(6, 15, 120, 121, "ZED-GUI ADD-ON")
    A.R(7, top, 119, 120, BASE)
    A.R(7, top, 119, top + 12, BAND); A.R(7, top + 12, 119, top + 12, BANDD)
    A.bold("MULTI-SLOT", 63, top + 3, WHT, gap=3)
    grid(A)
    rifle(A, 0, 0); axe(A, 4, 0); kit(A, 6, 0); hammer(A, 8, 0)
    shells(A, 9, 0); disc(A, 10, 0); shells(A, 9, 1)
    rifle(A, 0, 2)
    ghost(A, 6, 3, 4, 1)
    A.bold("BIG THINGS TAKE", 63, 90, WHT)
    A.bold("MORE SQUARES.", 63, 101, OK)
    ty0, ty1 = 116, 127
    A.R(0, ty0, 127, ty1, TAPE)
    for y in range(ty0 + 1, ty1):
        for x in range(128):
            if ((x + y) // 4) % 2 == 0: A.P(x, y, INKT)
    A.R(0, ty0, 127, ty0, INKT); A.R(0, ty1, 127, ty1, INKT); A.R(0, ty0 + 1, 127, ty0 + 1, (255, 232, 120))
    for cx in (32, 96):                     # BETA twice on the tape, as on ZeD-GUI's cover
        w = A.tw("BETA", F57) + 1
        x = cx - w // 2 - 5
        A.R(x, ty0 + 2, x + w + 9, ty1 - 1, TAPE)
        A.text("BETA", x + 5, ty0 + 3, INKT, F57)
    return A.im


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    im = cover()
    big = im.resize((512, 512), Image.NEAREST)
    big.save(os.path.join(OUT, "preview.png"))
    big.save(os.path.join(OUT, "poster.png"))
    im.resize((64, 64), Image.LANCZOS).save(os.path.join(OUT, "icon.png"))
    print("wrote preview.png, poster.png (512) and icon.png (64) to", OUT)
