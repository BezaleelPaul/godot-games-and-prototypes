#!/usr/bin/env python3
"""Generate Abyssal Frontier's pixel-art texture pack.

All assets are original, drawn procedurally with PIL at native pixel-art
resolution. Godot renders them with nearest-neighbour filtering.
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures")
SEED = 424242
TILE = 16

# Palette -----------------------------------------------------------------
VOID = (3, 8, 12, 255)
DEEP = (5, 14, 20, 255)
WATER = (10, 36, 46, 255)
FLOOR = (14, 46, 56, 255)
FLOOR_HI = (22, 62, 72, 255)
ROCK_DARK = (10, 24, 30, 255)
ROCK = (12, 31, 37, 255)
ROCK_MID = (17, 41, 48, 255)
ROCK_LIGHT = (47, 104, 112, 255)
ROCK_HI = (88, 168, 172, 255)
CYAN = (96, 236, 225, 255)
CYAN_DIM = (54, 158, 158, 255)
CYAN_HI = (186, 255, 247, 255)
AMBER = (255, 181, 74, 255)
AMBER_HI = (255, 232, 160, 255)
CORAL = (255, 108, 108, 255)
CORAL_DARK = (148, 40, 55, 255)
VIOLET = (168, 139, 255, 255)
VIOLET_DIM = (92, 66, 158, 255)
GREEN = (124, 255, 176, 255)
GREEN_DIM = (48, 140, 92, 255)
BONE = (188, 194, 172, 255)
WHITE = (232, 250, 246, 255)
BLACK = (0, 0, 0, 255)


def img(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def px(d, x, y, c):
    d.point((x, y), fill=c)


def rect(d, x, y, w, h, c):
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=c)


def save(im, name):
    os.makedirs(OUT, exist_ok=True)
    im.save(os.path.join(OUT, name))
    print("wrote", name, im.size)


def rng_for(*values):
    h = 2166136261 ^ SEED
    for v in values:
        for ch in str(v).encode("utf-8"):
            h = ((h ^ ch) * 16777619) & 0xFFFFFFFF
    return random.Random(h)


# Terrain tiles -----------------------------------------------------------
def floor_base(variant):
    r = rng_for("floor", variant)
    im = img(TILE, TILE)
    d = ImageDraw.Draw(im)
    rect(d, 0, 0, TILE, TILE, WATER)
    # Uniform base with very fine grain; variants only change the speckles.
    for y in range(TILE):
        for x in range(TILE):
            n = r.random()
            if n < 0.22:
                px(d, x, y, FLOOR)
            elif n < 0.30:
                px(d, x, y, (16, 51, 61, 255))
            elif n < 0.33:
                px(d, x, y, (8, 29, 37, 255))
    # A few soft sediment patches.
    for _ in range(r.randint(1, 3)):
        x = r.randrange(0, TILE - 5)
        y = r.randrange(2, TILE - 2)
        w = r.randint(3, 7)
        rect(d, x, y, w, 1, (17, 52, 62, 110))
        px(d, x + w // 2, y + 1, (21, 59, 69, 90))
    # Pebbles.
    for _ in range(r.randint(0, 2)):
        x = r.randrange(2, TILE - 2)
        y = r.randrange(2, TILE - 2)
        px(d, x, y, (27, 68, 76, 255))
        px(d, x + 1, y, (18, 50, 60, 255))
    return im


def wall_base(variant):
    r = rng_for("wall", variant)
    im = img(TILE, TILE)
    d = ImageDraw.Draw(im)
    rect(d, 0, 0, TILE, TILE, ROCK_DARK)
    # Broad, low-contrast stone plates (no bright tile borders).
    for _ in range(r.randint(2, 3)):
        x = r.randrange(-3, TILE - 4)
        y = r.randrange(-3, TILE - 4)
        w = r.randint(7, 14)
        h = r.randint(5, 10)
        rect(d, x, y, w, h, ROCK)
        if r.random() < 0.5:
            rect(d, x + 1, y + 1, max(1, w - 3), 1, (24, 60, 67, 255))
    # Fine grain.
    for _ in range(18):
        x = r.randrange(TILE)
        y = r.randrange(TILE)
        n = r.random()
        if n < 0.65:
            px(d, x, y, (8, 20, 26, 255))
        elif n < 0.92:
            px(d, x, y, (24, 59, 66, 255))
        else:
            px(d, x, y, (34, 80, 86, 255))
    # Hairline cracks.
    if r.random() < 0.35:
        x = r.randrange(2, TILE - 2)
        y = r.randrange(1, 5)
        for i in range(r.randint(3, 6)):
            px(d, x, y, (5, 15, 20, 255))
            x += r.choice([-1, 0, 1])
            y += 1
    return im


def wall_tile(mask, variant):
    im = wall_base(variant)
    d = ImageDraw.Draw(im)
    r = rng_for("wallmask", mask, variant)
    # Bit 1 north floor, 2 east, 4 south, 8 west.
    if mask & 1:
        rect(d, 0, 0, TILE, 2, ROCK_LIGHT)
        rect(d, 0, 0, TILE, 1, ROCK_HI)
        rect(d, 0, 3, TILE, 1, (9, 27, 33, 255))
    if mask & 4:
        rect(d, 0, TILE - 3, TILE, 3, (7, 20, 25, 255))
        rect(d, 0, TILE - 1, TILE, 1, ROCK)
    if mask & 8:
        rect(d, 0, 0, 2, TILE, ROCK_MID)
        rect(d, 0, 0, 1, TILE, ROCK_LIGHT)
    if mask & 2:
        rect(d, TILE - 3, 0, 3, TILE, (8, 23, 28, 255))
        rect(d, TILE - 1, 0, 1, TILE, ROCK)
    # Round the corners where two open sides meet.
    if (mask & 3) == 3:
        px(d, TILE - 1, 0, ROCK_DARK)
    if (mask & 5) == 5:
        px(d, 0, 0, ROCK_DARK)
    if (mask & 6) == 6:
        px(d, TILE - 1, TILE - 1, ROCK_DARK)
    if (mask & 12) == 12:
        px(d, 0, TILE - 1, ROCK_DARK)
    # Sparse bioluminescent moss on exposed edges.
    if (mask & 1) and r.random() < 0.55:
        for _ in range(r.randint(1, 3)):
            x = r.randrange(2, TILE - 2)
            px(d, x, 2, CYAN_DIM)
            px(d, x + 1, 2, (31, 92, 96, 255))
    if (mask & 4) and r.random() < 0.35:
        for _ in range(r.randint(1, 2)):
            x = r.randrange(2, TILE - 2)
            px(d, x, TILE - 4, (28, 83, 89, 255))
    return im


def floor_tile(mask, variant):
    im = floor_base(variant)
    d = ImageDraw.Draw(im)
    # Bit 1 wall north, 2 east, 4 south, 8 west: cast inner shadow.
    if mask & 1:
        rect(d, 0, 0, TILE, 2, (5, 20, 26, 255))
        rect(d, 0, 0, TILE, 1, (4, 15, 20, 255))
    if mask & 4:
        rect(d, 0, TILE - 2, TILE, 2, (5, 20, 26, 255))
    if mask & 8:
        rect(d, 0, 0, 2, TILE, (5, 20, 26, 255))
    if mask & 2:
        rect(d, TILE - 2, 0, 2, TILE, (5, 20, 26, 255))
    # A faint teal bounce light under overhangs.
    if mask & 1:
        for x in range(2, TILE - 2, 3):
            px(d, x, 2, (18, 57, 64, 255))
    return im


def build_tiles():
    variants = 8
    im = Image.new("RGBA", (TILE * 16, TILE * (variants * 2 + 1)), (0, 0, 0, 0))
    for variant in range(variants):
        for mask in range(16):
            im.paste(wall_tile(mask, variant), (mask * TILE, variant * TILE))
            im.paste(floor_tile(mask, variant), (mask * TILE, (variants + variant) * TILE))
    # Void/outer rock row.
    void_row = variants * 2
    for x in range(16):
        r = rng_for("void", x)
        t = wall_base(x % variants)
        d = ImageDraw.Draw(t)
        for _ in range(8):
            px(d, r.randrange(16), r.randrange(16), (7, 20, 25, 255))
        im.paste(t, (x * TILE, void_row * TILE))
    save(im, "cave_tiles.png")


# Decorations -------------------------------------------------------------
def decor_cell(draw_fn):
    im = img(32, 32)
    draw_fn(ImageDraw.Draw(im), im)
    return im


def build_decor():
    cells = []

    def kelp(d, im, tall=True):
        r = rng_for("kelp", tall)
        base_y = 29 if tall else 30
        for stem in range(3 if tall else 2):
            x = 10 + stem * 6 + r.randint(-1, 1)
            height = 20 if tall else 12
            for y in range(height):
                xx = x + int(math.sin(y * 0.45 + stem) * 2)
                px(d, xx, base_y - y, (28, 108, 70, 255))
                if y % 4 == 0:
                    px(d, xx + 1, base_y - y, (64, 176, 110, 255))
            px(d, x, base_y - height, (120, 255, 170, 255))

    cells.append(decor_cell(lambda d, im: kelp(d, im, True)))
    cells.append(decor_cell(lambda d, im: kelp(d, im, False)))

    def coral(color, variant):
        def fn(d, im):
            r = rng_for("coral", color, variant)
            base = (16, 29)
            for branch in range(4):
                x, y = base
                ang = -math.pi / 2 + (branch - 1.5) * 0.33
                length = r.randint(9, 15)
                for i in range(length):
                    xx = x + int(math.cos(ang) * i)
                    yy = y + int(math.sin(ang) * i)
                    px(d, xx, yy, color)
                    if i % 3 == 0:
                        px(d, xx + 1, yy, tuple(min(255, c + 40) for c in color[:3]) + (255,))
                px(d, x + int(math.cos(ang) * length), y + int(math.sin(ang) * length), WHITE)
        return fn

    cells.append(decor_cell(coral(CORAL, 0)))
    cells.append(decor_cell(coral(VIOLET, 1)))

    def bulb(color):
        def fn(d, im):
            for i in range(3):
                x = 9 + i * 7
                top = 10 + i % 2 * 4
                for y in range(top, 29):
                    px(d, x, y, (26, 68, 73, 255))
                px(d, x, top, color[:3] + (255,))
                px(d, x, top - 1, tuple(min(255, c + 70) for c in color[:3]) + (255,))
                # Glow.
                for yy in range(-3, 4):
                    for xx in range(-3, 4):
                        dist = math.hypot(xx, yy)
                        if dist < 3.2:
                            px(d, x + xx, top + yy, color[:3] + (int(20 * (1 - dist / 3.2)),))
        return fn

    cells.append(decor_cell(bulb(CYAN)))
    cells.append(decor_cell(bulb(GREEN)))

    def crystal(d, im):
        bands = [
            (16, 3, 12, 25), (16, 3, 15, 20), (16, 3, 9, 18)
        ]
        for cx, top, w, bottom in bands:
            d.polygon([(cx, top), (cx + w // 2, top + 6), (cx + w // 3, bottom), (cx - w // 3, bottom), (cx - w // 2, top + 6)],
                      fill=(54, 143, 170, 255), outline=(140, 235, 240, 255))
            px(d, cx, top + 3, WHITE)
        for yy in range(6, 24):
            for xx in range(8, 24):
                if (xx + yy) % 7 == 0:
                    px(d, xx, yy, (96, 236, 225, 30))

    cells.append(decor_cell(crystal))

    def vent(d, im):
        d.polygon([(6, 29), (26, 29), (21, 16), (11, 16)], fill=(34, 22, 22, 255), outline=(74, 36, 30, 255))
        d.rectangle([11, 14, 20, 17], fill=(92, 42, 28, 255))
        px(d, 15, 13, (255, 120, 40, 255))
        px(d, 16, 12, (255, 190, 90, 255))
        for r in range(3):
            for a in range(0, 360, 20):
                radius = 6 + r * 4
                x = 16 + int(math.cos(math.radians(a)) * radius)
                y = 13 + int(math.sin(math.radians(a)) * radius * 0.5)
                px(d, x, y, (255, 100, 40, 10))
    cells.append(decor_cell(vent))

    def bones(d, im):
        for i in range(4):
            d.arc([4 + i * 4, 14, 26 + i * 2, 31], 200, 340, fill=BONE)
        d.ellipse([3, 26, 7, 30], fill=BONE)
        d.ellipse([25, 26, 29, 30], fill=BONE)
    cells.append(decor_cell(bones))

    def lava(d, im):
        pts = [(4, 27), (9, 22), (13, 24), (18, 17), (22, 19), (28, 12)]
        d.line(pts, fill=(255, 93, 40, 255), width=2)
        d.line(pts, fill=(255, 200, 90, 140), width=1)
        for x, y in pts:
            for yy in range(-2, 3):
                for xx in range(-2, 3):
                    if abs(xx) + abs(yy) < 3:
                        px(d, x + xx, y + yy, (255, 70, 25, 18))
    cells.append(decor_cell(lava))

    def rocks(d, im):
        r = rng_for("rocks")
        for _ in range(3):
            x = r.randint(4, 20)
            y = r.randint(16, 26)
            w = r.randint(5, 10)
            h = r.randint(3, 6)
            d.rectangle([x, y, x + w, y + h], fill=ROCK)
            d.line([x, y, x + w, y], fill=ROCK_LIGHT)
    cells.append(decor_cell(rocks))

    def shell(d, im):
        d.arc([9, 14, 23, 28], 180, 360, fill=(232, 196, 150, 255), width=2)
        d.arc([12, 17, 20, 25], 180, 360, fill=(190, 140, 110, 255), width=1)
        px(d, 16, 27, (230, 200, 160, 255))
    cells.append(decor_cell(shell))

    def glow(color, radius):
        def fn(d, im):
            for y in range(32):
                for x in range(32):
                    dist = math.hypot(x - 16, y - 16)
                    if dist < radius:
                        a = int(90 * (1 - dist / radius) ** 2)
                        im.putpixel((x, y), color[:3] + (a,))
        return fn
    cells.append(decor_cell(glow(CYAN, 14)))
    cells.append(decor_cell(glow(AMBER, 16)))

    def ripples(d, im):
        for i in range(3):
            d.arc([2 + i * 4, 18 + i * 2, 28 - i * 2, 30], 200, 340, fill=(24, 64, 70, 255), width=1)
    cells.append(decor_cell(ripples))

    def eggs(d, im):
        for i in range(5):
            x = 8 + (i % 3) * 6
            y = 22 + (i // 3) * 4
            d.ellipse([x, y, x + 4, y + 4], fill=(72, 112, 92, 255), outline=(140, 255, 176, 200))
    cells.append(decor_cell(eggs))

    # --- second half: extra flora species for biome variety ------------
    def tube_worms(d, im):
        r = rng_for("tubeworms")
        for i in range(4):
            x = 6 + i * 6 + r.randint(-1, 1)
            top = 8 + r.randint(0, 6)
            for y in range(top, 29):
                px(d, x, y, (196, 74, 64, 255))
                if (y - top) % 4 == 0:
                    px(d, x, y, (250, 214, 198, 255))
            px(d, x, top - 1, (255, 240, 232, 255))
    cells.append(decor_cell(tube_worms))

    def anemone(d, im):
        r = rng_for("anemone")
        d.ellipse([9, 22, 23, 29], fill=(58, 30, 72, 255), outline=(120, 70, 140, 255))
        for i in range(9):
            x = 10 + i * 1.5
            ang = -math.pi / 2 + (i - 4) * 0.16
            length = r.randint(8, 15)
            for k in range(length):
                xx = int(x + math.cos(ang) * k)
                yy = 23 + int(math.sin(ang) * k)
                px(d, xx, yy, (208, 104, 196, 255))
                if k % 3 == 0:
                    px(d, xx, yy, (255, 176, 236, 255))
    cells.append(decor_cell(anemone))

    def fan_coral(color):
        def fn(d, im):
            r = rng_for("fan", color)
            base = (16, 29)
            for b in range(3):
                ang = -math.pi / 2 + (b - 1) * 0.45
                length = r.randint(10, 17)
                for i in range(length):
                    xx = base[0] + int(math.cos(ang) * i)
                    yy = base[1] + int(math.sin(ang) * i)
                    px(d, xx, yy, color)
                    if i % 2 == 0:
                        px(d, xx + 1, yy, tuple(min(255, c + 50) for c in color[:3]) + (255,))
        return fn
    cells.append(decor_cell(fan_coral((86, 150, 224, 255))))

    def kelp_gold(d, im):
        r = rng_for("kelpgold")
        for stem in range(3):
            x = 9 + stem * 7
            height = 19 + r.randint(-3, 4)
            for y in range(height):
                xx = x + int(math.sin(y * 0.4 + stem * 2) * 3)
                px(d, xx, 29 - y, (120, 118, 40, 255))
                if y % 3 == 0:
                    px(d, xx + 1, 29 - y, (196, 196, 76, 255))
            px(d, x, 29 - height, (240, 240, 150, 255))
    cells.append(decor_cell(kelp_gold))

    def nautilus(d, im):
        for i in range(26):
            a = i * 0.42
            rad = 2 + i * 0.55
            x = 16 + int(math.cos(a) * rad)
            y = 17 + int(math.sin(a * 1.02) * rad * 0.82)
            px(d, x, y, (226, 206, 168, 255))
            if i % 5 == 0:
                px(d, x + 1, y, (168, 140, 106, 255))
        d.arc([7, 8, 25, 26], 0, 320, fill=(246, 232, 204, 255), width=1)
    cells.append(decor_cell(nautilus))

    def mushrooms(d, im):
        for i in range(4):
            x = 7 + i * 6 + (i % 2) * 2
            top = 15 + (i % 3) * 4
            d.line([(x, top), (x, 28)], fill=(180, 200, 190, 255))
            d.ellipse([x - 4, top - 5, x + 4, top + 2], fill=(96, 200, 180, 255), outline=(180, 255, 230, 255))
            px(d, x - 1, top - 2, (240, 255, 240, 255))
    cells.append(decor_cell(mushrooms))

    def sea_grass(d, im):
        r = rng_for("seagrass")
        for i in range(9):
            x = 6 + i * 2.4
            h = r.randint(7, 16)
            for y in range(h):
                xx = int(x + math.sin(y * 0.5 + i) * 1.5)
                px(d, xx, 29 - y, (44, 138, 96, 255))
    cells.append(decor_cell(sea_grass))

    def coral_orange(d, im):
        r = rng_for("coralorange")
        for b in range(4):
            ang = -math.pi / 2 + (b - 1.5) * 0.42
            length = r.randint(8, 14)
            for i in range(length):
                xx = 16 + int(math.cos(ang) * i)
                yy = 29 + int(math.sin(ang) * i)
                px(d, xx, yy, (226, 118, 54, 255))
                if i % 3 == 0:
                    px(d, xx + 1, yy, (255, 190, 120, 255))
    cells.append(decor_cell(coral_orange))

    def barnacles(d, im):
        r = rng_for("barnacle")
        d.ellipse([4, 17, 27, 30], fill=(58, 72, 76, 255), outline=(96, 116, 120, 255))
        for i in range(10):
            x = r.randint(7, 24)
            y = r.randint(19, 28)
            px(d, x, y, (182, 196, 198, 255))
            px(d, x, y - 1, (214, 228, 228, 255))
    cells.append(decor_cell(barnacles))

    def sponge(d, im):
        d.ellipse([8, 16, 24, 30], fill=(196, 174, 62, 255), outline=(238, 216, 108, 255))
        for i in range(4):
            d.ellipse([10 + i * 3, 19 + (i % 2) * 3, 13 + i * 3, 23 + (i % 2) * 3], fill=(120, 100, 30, 255))
    cells.append(decor_cell(sponge))

    def tube_coral(d, im):
        r = rng_for("tubecoral")
        for i in range(4):
            x = 8 + i * 5
            top = 9 + r.randint(0, 5)
            for y in range(top, 29):
                px(d, x, y, (124, 86, 196, 255))
                px(d, x + 1, y, (158, 120, 226, 255))
            px(d, x, top, (228, 196, 255, 255))
            px(d, x + 1, top, (228, 196, 255, 255))
    cells.append(decor_cell(tube_coral))

    def urchin(d, im):
        for i in range(14):
            a = math.tau * i / 14
            d.line([(16, 24), (16 + int(math.cos(a) * 9), 24 + int(math.sin(a) * 7))],
                   fill=(64, 44, 92, 255))
        d.ellipse([11, 20, 21, 29], fill=(44, 30, 64, 255), outline=(104, 78, 140, 255))
    cells.append(decor_cell(urchin))

    def ammonites(d, im):
        for i in range(3):
            cx = 8 + i * 7
            cy = 24 + (i % 2) * 3
            for k in range(12):
                a = k * 0.5
                px(d, cx + int(math.cos(a) * (2 + k * 0.35)), cy + int(math.sin(a) * (2 + k * 0.35)),
                   (188, 176, 150, 255))
    cells.append(decor_cell(ammonites))

    def vents_small(d, im):
        d.polygon([(10, 29), (22, 29), (19, 22), (13, 22)], fill=(44, 28, 26, 255), outline=(86, 50, 40, 255))
        for i in range(4):
            for a in range(0, 360, 40):
                radius = 3 + i * 3
                x = 16 + int(math.cos(math.radians(a)) * radius)
                y = 19 - i * 2 + int(math.sin(math.radians(a)) * radius * 0.4)
                px(d, x, y, (255, 110, 50, 14))
    cells.append(decor_cell(vents_small))

    def crystal_violet(d, im):
        for i in range(3):
            x = 9 + i * 5
            d.polygon([(x, 28), (x + 2, 10 + i * 3), (x + 4, 28)], fill=(128, 96, 206, 255), outline=(196, 168, 255, 255))
        px(d, 13, 15, (240, 230, 255, 255))
    cells.append(decor_cell(crystal_violet))

    def shells_small(d, im):
        for i in range(4):
            x = 6 + i * 6
            y = 24 + (i % 2) * 3
            d.arc([x, y - 4, x + 6, y + 2], 180, 360, fill=(220, 190, 150, 255))
    cells.append(decor_cell(shells_small))

    atlas = Image.new("RGBA", (32 * 8, 32 * 4), (0, 0, 0, 0))
    for i, cell in enumerate(cells[:32]):
        atlas.paste(cell, ((i % 8) * 32, (i // 8) * 32))
    save(atlas, "decor.png")


# Player sprite -----------------------------------------------------------
def build_sub():
    frames = []
    for f in range(3):
        im = img(32, 20)
        d = ImageDraw.Draw(im)
        # Tail fins.
        d.polygon([(7, 10), (1, 2), (4, 10)], fill=(10, 88, 100, 255), outline=(4, 34, 40, 255))
        d.polygon([(7, 10), (1, 18), (4, 10)], fill=(10, 88, 100, 255), outline=(4, 34, 40, 255))
        # Hull.
        body = [(30, 10), (25, 5), (15, 4), (5, 5), (2, 8), (2, 12), (5, 15), (15, 16), (25, 15)]
        d.polygon(body, fill=(38, 174, 186, 255), outline=(3, 28, 34, 255))
        d.line([(26, 6), (16, 5), (6, 6)], fill=(132, 248, 238, 255))
        d.line([(27, 10), (24, 13), (16, 15)], fill=(15, 82, 94, 255))
        # Conning tower.
        d.rectangle([14, 2, 20, 5], fill=(18, 100, 112, 255), outline=(3, 28, 34, 255))
        d.line([(15, 3), (19, 3)], fill=(104, 230, 224, 255))
        # Panels.
        d.line([(10, 5), (10, 15)], fill=(15, 82, 94, 255))
        d.line([(14, 4), (14, 15)], fill=(15, 82, 94, 255))
        # Cockpit.
        d.ellipse([20, 7, 25, 12], fill=(255, 195, 80, 255), outline=(4, 30, 36, 255))
        px(d, 21, 8, (255, 250, 210, 255))
        px(d, 22, 8, (255, 250, 210, 255))
        px(d, 23, 10, (220, 140, 50, 255))
        # Lamp.
        px(d, 29, 10, WHITE)
        px(d, 28, 9, CYAN_HI)
        px(d, 28, 11, CYAN_HI)
        # Rear beacon.
        px(d, 8, 5, CORAL)
        # Propeller.
        if f == 0:
            d.line([(0, 7), (4, 10)], fill=(150, 220, 230, 255))
            d.line([(4, 10), (0, 13)], fill=(150, 220, 230, 255))
        elif f == 1:
            d.line([(1, 10), (5, 10)], fill=(150, 220, 230, 255))
        else:
            d.line([(0, 6), (4, 10)], fill=(150, 220, 230, 255))
            d.line([(0, 14), (4, 10)], fill=(150, 220, 230, 255))
        # Thruster glow.
        for x in range(0, 3):
            for y in range(7, 14):
                im.putpixel((x, y), (90, 220, 220, 40 + x * 25))
        frames.append(im)
    sheet = Image.new("RGBA", (32 * 3, 20), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, (i * 32, 0))
    save(sheet, "sub.png")


# Enemies -----------------------------------------------------------------
def build_angler():
    palettes = [
        {"body": (26, 32, 44, 255), "tail": (22, 25, 36, 255), "fin": (30, 36, 48, 255),
         "outline": (3, 6, 12, 255), "line": (55, 66, 82, 255), "lure": (255, 250, 190, 255),
         "glow": (255, 247, 170), "eye": (240, 210, 120, 255), "photo": (90, 236, 225, 200),
         "jaw": (5, 8, 14, 255), "tooth": (230, 232, 210, 255)},   # lantern
        {"body": (66, 58, 46, 255), "tail": (46, 38, 30, 255), "fin": (78, 66, 50, 255),
         "outline": (14, 10, 6, 255), "line": (104, 88, 66, 255), "lure": (255, 220, 120, 255),
         "glow": (255, 210, 110), "eye": (255, 240, 180, 255), "photo": (255, 200, 120, 200),
         "jaw": (18, 12, 6, 255), "tooth": (255, 250, 230, 255)},  # gulper
        {"body": (54, 24, 34, 255), "tail": (38, 14, 22, 255), "fin": (66, 30, 40, 255),
         "outline": (12, 4, 8, 255), "line": (92, 50, 58, 255), "lure": (255, 130, 96, 255),
         "glow": (255, 110, 80), "eye": (255, 140, 110, 255), "photo": (255, 110, 110, 200),
         "jaw": (12, 4, 6, 255), "tooth": (255, 220, 210, 255)},   # ember
    ]
    frames = 2
    sheet = Image.new("RGBA", (48 * frames * len(palettes), 32), (0, 0, 0, 0))
    for vi, p in enumerate(palettes):
        for f in range(frames):
            im = img(48, 32)
            d = ImageDraw.Draw(im)
            wag = -2 if f == 0 else 2
            d.polygon([(10, 16), (1, 8 + wag), (4, 16), (1, 24 + wag)], fill=p["tail"], outline=p["outline"])
            d.polygon([(18, 9), (26, 1), (30, 9)], fill=p["fin"])
            d.polygon([(18, 23), (26, 31), (30, 23)], fill=p["fin"])
            body = [(40, 16), (34, 7), (24, 4), (12, 6), (8, 12), (8, 20), (12, 26), (24, 28), (34, 25)]
            d.polygon(body, fill=p["body"], outline=p["outline"])
            d.line([(34, 8), (24, 5), (13, 7)], fill=p["line"])
            d.line([(40, 16), (29, 11)], fill=p["jaw"], width=2)
            d.line([(40, 16), (29, 21)], fill=p["jaw"], width=2)
            for i in range(5):
                x = 37 - i * 3
                d.line([(x, 14 - i // 2), (x - 1, 16)], fill=p["tooth"])
                d.line([(x, 18 + i // 2), (x - 1, 16)], fill=p["tooth"])
            d.ellipse([31, 9, 36, 14], fill=p["eye"])
            d.ellipse([33, 11, 35, 13], fill=(8, 8, 8, 255))
            d.line([(22, 8), (25, 2), (32, 1), (37, 4)], fill=p["line"])
            for yy in range(-4, 5):
                for xx in range(-4, 5):
                    if math.hypot(xx, yy) < 5:
                        im.putpixel((37 + xx, 4 + yy), p["glow"] + (int(80 * (1 - math.hypot(xx, yy) / 5)),))
            d.ellipse([35, 2, 39, 6], fill=p["lure"])
            px(d, 37, 4, WHITE)
            for i in range(4):
                px(d, 18 + i * 4, 22, p["photo"])
            sheet.paste(im, ((vi * frames + f) * 48, 0))
    save(sheet, "angler.png")


def build_jelly():
    palettes = [
        {"dome": (92, 98, 200, 150), "rim": (172, 178, 255, 200), "arc": (200, 220, 255, 180),
         "rib": (150, 160, 240, 80), "glow": (150, 250, 255, 255), "tent": (130, 142, 235, 170),
         "arc2": (150, 230, 255, 120)},                            # resonant
        {"dome": (196, 84, 110, 150), "rim": (255, 168, 188, 200), "arc": (255, 210, 220, 180),
         "rib": (240, 150, 170, 80), "glow": (255, 190, 200, 255), "tent": (225, 122, 150, 170),
         "arc2": (255, 170, 190, 120)},                            # blood
        {"dome": (110, 196, 150, 150), "rim": (190, 255, 210, 200), "arc": (220, 255, 235, 180),
         "rib": (160, 230, 180, 80), "glow": (200, 255, 220, 255), "tent": (140, 220, 170, 170),
         "arc2": (190, 255, 215, 120)},                            # ghost
    ]
    frames = 4
    sheet = Image.new("RGBA", (40 * frames * len(palettes), 48), (0, 0, 0, 0))
    for vi, p in enumerate(palettes):
        for f in range(frames):
            im = img(40, 48)
            d = ImageDraw.Draw(im)
            dome = []
            for i in range(0, 181, 12):
                ang = math.radians(180 + i)
                dome.append((20 + int(math.cos(ang) * 15), 20 + int(math.sin(ang) * 14)))
            d.polygon(dome + [(35, 22), (5, 22)], fill=p["dome"], outline=p["rim"])
            d.arc([6, 6, 34, 30], 180, 360, fill=p["arc"])
            for i in range(4):
                d.line([(20, 8), (10 + i * 6, 22)], fill=p["rib"])
            for i in range(4):
                px(d, 13 + i * 4, 15 + (i % 2) * 3, p["glow"])
            for i in range(6):
                x = 9 + i * 4
                pts = []
                for y in range(22, 47):
                    xx = x + int(math.sin(y * 0.4 + f * 1.3 + i) * 3)
                    pts.append((xx, y))
                d.line(pts, fill=p["tent"])
            if f in (1, 3):
                for i in range(5):
                    a = f * 1.3 + i * 1.25
                    x1 = 20 + int(math.cos(a) * 18)
                    y1 = 20 + int(math.sin(a) * 16)
                    d.line([(20, 20), (x1, y1)], fill=p["arc2"])
            sheet.paste(im, ((vi * frames + f) * 40, 0))
    save(sheet, "jelly.png")


def build_eel():
    palettes = [
        {"dark": (12, 48, 28, 255), "body": (28, 104, 58, 255), "outline": (3, 16, 8, 255),
         "head": (32, 112, 62, 255), "jaw": (2, 12, 6, 255), "eye": (255, 220, 100, 255),
         "tooth": (230, 255, 200, 255), "photo": (140, 255, 170, 230)},   # trench
        {"dark": (72, 58, 18, 255), "body": (140, 116, 32, 255), "outline": (30, 24, 6, 255),
         "head": (152, 126, 36, 255), "jaw": (26, 20, 4, 255), "eye": (255, 240, 160, 255),
         "tooth": (255, 250, 220, 255), "photo": (255, 226, 130, 230)},   # brine
        {"dark": (42, 20, 62, 255), "body": (84, 44, 128, 255), "outline": (14, 6, 24, 255),
         "head": (94, 52, 140, 255), "jaw": (12, 4, 20, 255), "eye": (210, 160, 255, 255),
         "tooth": (240, 226, 255, 255), "photo": (196, 150, 255, 230)},   # void
    ]
    frames = 4
    sheet = Image.new("RGBA", (64 * frames * len(palettes), 28), (0, 0, 0, 0))
    for vi, p in enumerate(palettes):
        for f in range(frames):
            im = img(64, 28)
            d = ImageDraw.Draw(im)
            pts = []
            for i in range(22):
                x = 60 - i * 3
                y = 14 + int(math.sin(i * 0.55 + f * 1.2) * (2 + i * 0.32))
                pts.append((x, y))
            d.line(pts, fill=p["dark"], width=7)
            d.line(pts, fill=p["body"], width=4)
            d.polygon([(63, 14), (56, 7), (48, 8), (46, 14), (48, 20), (56, 21)], fill=p["head"], outline=p["outline"])
            d.line([(63, 14), (51, 10)], fill=p["jaw"], width=2)
            d.line([(63, 14), (51, 18)], fill=p["jaw"], width=2)
            for i in range(4):
                px(d, 61 - i * 2, 13 - i // 2, p["tooth"])
                px(d, 61 - i * 2, 15 + i // 2, p["tooth"])
            d.ellipse([55, 9, 59, 13], fill=p["eye"])
            d.ellipse([56, 10, 58, 12], fill=(8, 8, 4, 255))
            for i in range(6):
                x, y = pts[min(len(pts) - 1, 3 + i * 3)]
                px(d, x, y, p["photo"])
                for yy in range(-1, 2):
                    for xx in range(-1, 2):
                        if abs(xx) + abs(yy) <= 2:
                            im.putpixel((x + xx, y + yy), p["photo"][:3] + (25,))
            sheet.paste(im, ((vi * frames + f) * 64, 0))
    save(sheet, "eel.png")


# Boss --------------------------------------------------------------------
def build_kaiju():
    """Pacific Rim-style abyssal kaiju: three skins, three frames each."""
    palettes = [
        {"body": (58, 34, 34, 255), "dark": (28, 14, 16, 255), "ridge": (96, 48, 42, 255),
         "vein": (255, 96, 56, 255), "eye": (255, 180, 90, 255), "tooth": (240, 228, 210, 255),
         "claw": (210, 200, 180, 255)},                                  # abyss demon
        {"body": (28, 58, 52, 255), "dark": (12, 28, 26, 255), "ridge": (52, 96, 78, 255),
         "vein": (110, 255, 180, 255), "eye": (180, 255, 220, 255), "tooth": (236, 255, 232, 255),
         "claw": (210, 255, 220, 255)},                                  # reef titan
        {"body": (46, 30, 66, 255), "dark": (20, 12, 32, 255), "ridge": (76, 52, 104, 255),
         "vein": (190, 120, 255, 255), "eye": (235, 170, 255, 255), "tooth": (240, 230, 255, 255),
         "claw": (225, 210, 255, 255)},                                  # void horror
    ]
    frames = 3
    sheet = Image.new("RGBA", (112 * frames * len(palettes), 72), (0, 0, 0, 0))
    for vi, p in enumerate(palettes):
        for f in range(frames):
            im = img(112, 72)
            d = ImageDraw.Draw(im)
            wag = [-4, 3, 7][f]
            # Tail.
            d.polygon([(36, 44), (16, 36 + wag), (2, 42 + wag), (12, 52), (34, 56)], fill=p["body"], outline=p["dark"])
            # Rear legs.
            d.polygon([(38, 56), (30, 70), (44, 70), (48, 58)], fill=p["dark"])
            d.polygon([(66, 58), (60, 71), (74, 71), (76, 58)], fill=p["dark"])
            # Body.
            body = [(32, 34), (48, 24), (76, 22), (94, 34), (92, 54), (70, 62), (44, 58), (32, 48)]
            d.polygon(body, fill=p["body"], outline=p["dark"])
            # Dorsal ridge/spines.
            for i in range(5):
                x = 44 + i * 10
                h = 10 + (i % 3) * 4
                d.polygon([(x, 26), (x + 5, 26 - h), (x + 9, 26)], fill=p["ridge"], outline=p["dark"])
            # Arms and claws.
            d.polygon([(58, 44), (52, 54), (58, 58), (62, 48)], fill=p["dark"])
            for k in range(3):
                d.line([(54, 55 + k), (48, 62 + k)], fill=p["claw"], width=2)
            # Head.
            d.polygon([(90, 30), (104, 34), (108, 42), (100, 50), (88, 46)], fill=p["body"], outline=p["dark"])
            d.line([(108, 42), (96, 38)], fill=p["dark"], width=2)
            d.line([(108, 42), (96, 46)], fill=p["dark"], width=2)
            for k in range(4):
                d.line([(104 - k * 3, 39 + k // 2), (103 - k * 3, 42)], fill=p["tooth"])
                d.line([(104 - k * 3, 45 - k // 2), (103 - k * 3, 42)], fill=p["tooth"])
            # Eye.
            d.ellipse([94, 34, 100, 39], fill=p["eye"])
            d.ellipse([96, 36, 98, 38], fill=(8, 4, 4, 255))
            # Glowing veins across the body.
            veins = [(38, 36, 62, 46), (48, 32, 72, 40), (60, 52, 84, 44), (44, 50, 58, 58)]
            for x1, y1, x2, y2 in veins:
                d.line([(x1, y1 + f), (x2, y2 - f)], fill=p["vein"], width=1)
            # Photophores along the flank.
            for i in range(5):
                px(d, 42 + i * 9, 50 + (i % 2) * 3, p["vein"])
            # Aura.
            for yy in range(-6, 8):
                for xx in range(-6, 8):
                    if math.hypot(xx, yy) < 7:
                        x = 98 + xx
                        y = 38 + yy
                        if 0 <= x < 112 and 0 <= y < 72:
                            im.putpixel((x, y), p["vein"][:3] + (18,))
            sheet.paste(im, ((vi * frames + f) * 112, 0))
    save(sheet, "kaiju.png")


def build_leviathan():
    frames = []
    for f in range(2):
        im = img(192, 128)
        d = ImageDraw.Draw(im)
        body = (62, 30, 54, 255)
        body_dark = (38, 15, 36, 255)
        edge = (8, 3, 10, 255)
        rim = (168, 54, 78, 255)
        # Body segments behind the head.
        for i in range(12, 0, -1):
            t = i / 12.0
            x = 88 - int(t * 70)
            y = 64 + int(math.sin(t * 5 + f * 0.8) * (10 + t * 6))
            r = int(22 * (1 - t * 0.55))
            d.ellipse([x - r, y - r, x + r, y + r], fill=body_dark if i % 2 else body, outline=edge)
            d.arc([x - r, y - r, x + r, y + r], 250, 340, fill=rim)
            # Spines.
            d.polygon([(x, y - r), (x - 3, y - r - 8), (x + 4, y - r + 1)], fill=(82, 30, 52, 255))
        # Tail fin.
        d.polygon([(5, 64), (24, 48), (28, 64), (24, 80)], fill=(44, 18, 38, 255), outline=edge)
        # Side fins.
        d.polygon([(86, 42), (62, 24), (56, 42), (74, 52)], fill=(50, 22, 44, 255), outline=edge)
        d.polygon([(86, 86), (62, 104), (56, 86), (74, 76)], fill=(50, 22, 44, 255), outline=edge)
        # Head.
        head = [(178, 64), (162, 46), (136, 36), (108, 40), (100, 64), (108, 88), (136, 92), (162, 82)]
        d.polygon(head, fill=body, outline=edge)
        d.line([(162, 46), (136, 36), (108, 40)], fill=rim, width=2)
        # Jaw.
        jaw = 8 if f == 0 else 13
        d.line([(178, 64), (146, 64 - jaw)], fill=edge, width=3)
        d.line([(178, 64), (146, 64 + jaw)], fill=edge, width=3)
        for i in range(7):
            x = 174 - i * 4
            d.line([(x, 60 - i), (x - 3, 64)], fill=(234, 228, 200, 255))
            d.line([(x, 68 + i), (x - 3, 64)], fill=(234, 228, 200, 255))
        # Eyes.
        for sy in (-1, 1):
            d.ellipse([148, 52 + sy * 6, 156, 60 + sy * 6], fill=(255, 92, 70, 255))
            d.ellipse([151, 55 + sy * 6, 154, 58 + sy * 6], fill=(255, 230, 140, 255))
            d.ellipse([152, 56 + sy * 6, 153, 57 + sy * 6], fill=(8, 2, 4, 255))
        # Scars / bioluminescence.
        for i in range(5):
            d.line([(116 + i * 8, 46), (120 + i * 8, 54)], fill=(180, 52, 74, 180))
        # Weak point glow on flank.
        for yy in range(-10, 11):
            for xx in range(-10, 11):
                if xx * xx + yy * yy < 100:
                    im.putpixel((100 + xx, 64 + yy), (255, 100, 80, 35))
        frames.append(im)
    sheet = Image.new("RGBA", (192 * 2, 128), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, (i * 192, 0))
    save(sheet, "leviathan.png")


# Pickups, ore, shard, gate, icons, particles ------------------------------
def build_pickups():
    im = Image.new("RGBA", (16 * 6, 16), (0, 0, 0, 0))
    kinds = []
    # Ferrite chunk.
    t = img(16, 16)
    d = ImageDraw.Draw(t)
    d.polygon([(3, 9), (6, 4), (12, 5), (14, 10), (9, 14), (4, 12)], fill=(144, 158, 164, 255), outline=(40, 48, 54, 255))
    d.line([(6, 4), (9, 9), (12, 5)], fill=(214, 228, 228, 255))
    kinds.append(t)
    # Crystal.
    t = img(16, 16)
    d = ImageDraw.Draw(t)
    d.polygon([(8, 1), (14, 8), (8, 15), (2, 8)], fill=(94, 206, 240, 255), outline=(20, 86, 120, 255))
    d.line([(8, 2), (8, 14)], fill=(220, 250, 255, 255))
    d.line([(3, 8), (13, 8)], fill=(150, 230, 250, 160))
    kinds.append(t)
    # Bio-gel.
    t = img(16, 16)
    d = ImageDraw.Draw(t)
    d.ellipse([3, 3, 13, 13], fill=(120, 230, 130, 210), outline=(30, 92, 50, 255))
    d.ellipse([5, 5, 9, 9], fill=(220, 255, 210, 255))
    px(d, 11, 10, (200, 255, 180, 255))
    kinds.append(t)
    # O2 tank.
    t = img(16, 16)
    d = ImageDraw.Draw(t)
    d.rectangle([4, 3, 11, 14], fill=(40, 128, 92, 255), outline=(12, 50, 38, 255))
    d.rectangle([6, 5, 9, 12], fill=(130, 255, 170, 255))
    d.rectangle([6, 1, 9, 3], fill=(80, 220, 130, 255))
    kinds.append(t)
    # Battery.
    t = img(16, 16)
    d = ImageDraw.Draw(t)
    d.rectangle([4, 3, 11, 14], fill=(120, 86, 28, 255), outline=(50, 32, 8, 255))
    d.rectangle([6, 5, 9, 12], fill=(255, 206, 90, 255))
    d.rectangle([6, 1, 9, 3], fill=(255, 181, 74, 255))
    d.line([(8, 5), (6, 9), (9, 9), (7, 13)], fill=(255, 250, 210, 255))
    kinds.append(t)
    # Repair kit.
    t = img(16, 16)
    d = ImageDraw.Draw(t)
    d.rectangle([2, 4, 13, 13], fill=(130, 55, 55, 255), outline=(50, 14, 18, 255))
    d.rectangle([7, 6, 9, 12], fill=(255, 210, 200, 255))
    d.rectangle([4, 8, 12, 10], fill=(255, 210, 200, 255))
    kinds.append(t)
    for i, k in enumerate(kinds):
        im.paste(k, (i * 16, 0))
    save(im, "pickups.png")


def build_ore():
    """Nine ore sprites: three silhouettes for each resource kind."""
    palettes = [
        {"rock": (22, 42, 46), "dark": (8, 18, 22), "mid": (54, 88, 90),
         "bit": (152, 166, 170), "hi": (220, 232, 232)},   # ferrite
        {"rock": (18, 34, 46), "dark": (6, 14, 24), "mid": (44, 92, 112),
         "bit": (94, 206, 240), "hi": (220, 250, 255)},    # crystal
        {"rock": (20, 38, 26), "dark": (6, 16, 10), "mid": (46, 92, 56),
         "bit": (110, 235, 130), "hi": (220, 255, 210)},   # bio
    ]
    im = Image.new("RGBA", (24 * 9, 24), (0, 0, 0, 0))
    for kind in range(3):
        p = palettes[kind]
        for variant in range(3):
            t = img(24, 24)
            d = ImageDraw.Draw(t)
            r = rng_for("ore", kind, variant)
            if variant == 0:
                # Rounded boulder.
                pts = []
                for i in range(9):
                    a = math.tau * i / 9
                    rad = 9 + r.randint(-2, 2)
                    pts.append((12 + int(math.cos(a) * rad), 12 + int(math.sin(a) * rad)))
                d.polygon(pts, fill=p["rock"], outline=p["dark"])
                d.line(pts[:4], fill=p["mid"])
                if kind == 0:
                    for i in range(3):
                        d.line([(5, 8 + i * 4), (18, 7 + i * 4)], fill=p["bit"])
                        px(d, 16, 7 + i * 4, p["hi"])
                elif kind == 1:
                    for i in range(3):
                        x = 6 + i * 5
                        d.polygon([(x, 17), (x + 2, 6), (x + 4, 17)], fill=p["bit"], outline=p["hi"])
                else:
                    for i in range(4):
                        x = 5 + (i % 2) * 9
                        y = 7 + (i // 2) * 8
                        d.ellipse([x, y, x + 5, y + 5], fill=p["bit"], outline=p["hi"])
            elif variant == 1:
                # Tall spire cluster on a low base.
                d.polygon([(3, 19), (7, 15), (17, 15), (21, 19)], fill=p["rock"], outline=p["dark"])
                for i in range(3):
                    x = 6 + i * 6 + r.randint(-1, 1)
                    top = 3 + r.randint(0, 4)
                    w = 2 + r.randint(0, 2)
                    if kind == 0:
                        d.polygon([(x - w, 16), (x - w, top + 3), (x, top), (x + w, 16)],
                                  fill=p["rock"], outline=p["dark"])
                        d.line([(x, top + 1), (x, 15)], fill=p["bit"])
                        px(d, x, top + 2, p["hi"])
                    elif kind == 1:
                        d.polygon([(x - w, 16), (x, top), (x + w, 16)], fill=p["bit"], outline=p["hi"])
                        d.line([(x, top + 1), (x, 15)], fill=p["hi"])
                    else:
                        d.line([(x, 15), (x, top + 4)], fill=(40, 110, 60, 255))
                        d.ellipse([x - 3, top, x + 3, top + 6], fill=p["bit"], outline=p["hi"])
                        px(d, x - 1, top + 2, p["hi"])
            else:
                # Flat, wide deposit half-buried in the floor.
                d.polygon([(1, 19), (4, 13), (10, 11), (18, 12), (23, 17), (22, 20), (3, 20)],
                          fill=p["rock"], outline=p["dark"])
                d.line([(4, 14), (12, 12), (21, 16)], fill=p["mid"])
                if kind == 0:
                    for i in range(4):
                        x = 4 + i * 4
                        d.line([(x, 13), (x + 2, 17)], fill=p["bit"])
                        px(d, x + 1, 14, p["hi"])
                elif kind == 1:
                    for i in range(4):
                        x = 4 + i * 4
                        d.polygon([(x, 17), (x + 2, 11), (x + 4, 17)], fill=p["bit"], outline=p["hi"])
                else:
                    for i in range(5):
                        x = 4 + i * 4
                        y = 14 + (i % 2) * 3
                        d.ellipse([x, y, x + 4, y + 4], fill=p["bit"], outline=p["hi"])
            im.paste(t, ((kind * 3 + variant) * 24, 0))
    save(im, "ore.png")


def build_shard():
    im = Image.new("RGBA", (20 * 4, 28), (0, 0, 0, 0))
    for f in range(4):
        t = img(20, 28)
        d = ImageDraw.Draw(t)
        cx = 10
        top = 3 + (f % 2)
        d.polygon([(cx, top), (16, 13), (cx, 24), (4, 13)], fill=(104, 236, 220, 235), outline=(190, 255, 245, 255))
        d.line([(cx, top + 1), (cx, 23)], fill=(240, 255, 250, 220))
        d.line([(5, 13), (15, 13)], fill=(200, 255, 245, 150))
        # Sparkles.
        for i in range(3):
            a = f * 1.4 + i * 2.1
            x = cx + int(math.cos(a) * 7)
            y = 13 + int(math.sin(a) * 9)
            px(d, x, y, WHITE)
        im.paste(t, (f * 20, 0))
    save(im, "shard.png")


def build_gate():
    im = Image.new("RGBA", (64 * 4, 64), (0, 0, 0, 0))
    for f in range(4):
        t = img(64, 64)
        d = ImageDraw.Draw(t)
        # Base.
        d.ellipse([8, 8, 56, 56], outline=(40, 92, 96, 255), width=3)
        d.ellipse([18, 18, 46, 46], outline=(70, 168, 172, 255), width=2)
        # Rotating arcs.
        for i in range(3):
            start = f * 25 + i * 120
            d.arc([14, 14, 50, 50], start, start + 60, fill=(110, 245, 230, 255), width=2)
        # Pylon.
        d.rectangle([28, 44, 36, 58], fill=(24, 52, 58, 255))
        d.rectangle([24, 58, 40, 62], fill=(38, 78, 84, 255))
        # Core.
        d.ellipse([27, 27, 37, 37], fill=(80, 230, 210, 200), outline=(220, 255, 245, 255))
        d.ellipse([30, 30, 34, 34], fill=WHITE)
        im.paste(t, (f * 64, 0))
    save(im, "gate.png")


def build_icons():
    im = Image.new("RGBA", (12 * 10, 12), (0, 0, 0, 0))
    icons = []
    # Hull shield.
    t = img(12, 12); d = ImageDraw.Draw(t)
    d.polygon([(6, 1), (10, 3), (10, 7), (6, 11), (2, 7), (2, 3)], fill=(80, 180, 190, 255), outline=(190, 250, 245, 255))
    d.line([(3, 5), (9, 5)], fill=(20, 60, 66, 255))
    icons.append(t)
    # Oxygen.
    t = img(12, 12); d = ImageDraw.Draw(t)
    d.rectangle([3, 3, 8, 11], fill=(70, 200, 120, 255), outline=(180, 255, 190, 255))
    d.rectangle([4, 1, 7, 3], fill=(110, 240, 150, 255))
    d.line([(5, 5), (7, 5)], fill=(220, 255, 220, 255))
    icons.append(t)
    # Power.
    t = img(12, 12); d = ImageDraw.Draw(t)
    d.polygon([(7, 1), (3, 7), (6, 7), (4, 11), (9, 5), (6, 5)], fill=(255, 190, 80, 255), outline=(255, 240, 180, 255))
    icons.append(t)
    # Ferrite.
    t = img(12, 12); d = ImageDraw.Draw(t)
    d.polygon([(2, 8), (4, 3), (9, 4), (10, 9), (6, 10)], fill=(140, 156, 162, 255), outline=(220, 232, 232, 255))
    icons.append(t)
    # Crystal.
    t = img(12, 12); d = ImageDraw.Draw(t)
    d.polygon([(6, 1), (10, 6), (6, 11), (2, 6)], fill=(90, 210, 245, 255), outline=(200, 250, 255, 255))
    icons.append(t)
    # Bio.
    t = img(12, 12); d = ImageDraw.Draw(t)
    d.ellipse([2, 2, 10, 10], fill=(110, 235, 130, 255), outline=(200, 255, 190, 255))
    d.ellipse([4, 4, 6, 6], fill=(240, 255, 230, 255))
    icons.append(t)
    # Sonar.
    t = img(12, 12); d = ImageDraw.Draw(t)
    for r in (2, 5):
        d.arc([6 - r, 6 - r, 6 + r, 6 + r], 300, 90, fill=(168, 139, 255, 255))
    px(d, 6, 6, (230, 220, 255, 255))
    icons.append(t)
    # Torpedo.
    t = img(12, 12); d = ImageDraw.Draw(t)
    d.rectangle([2, 5, 8, 7], fill=(210, 240, 240, 255))
    d.polygon([(8, 4), (11, 6), (8, 8)], fill=(110, 235, 230, 255))
    d.line([(1, 6), (2, 6)], fill=(255, 180, 80, 255))
    icons.append(t)
    # Skull.
    t = img(12, 12); d = ImageDraw.Draw(t)
    d.ellipse([2, 1, 10, 8], fill=(220, 224, 210, 255))
    px(d, 4, 4, BLACK); px(d, 8, 4, BLACK)
    d.rectangle([5, 8, 7, 10], fill=(220, 224, 210, 255))
    icons.append(t)
    # Clock.
    t = img(12, 12); d = ImageDraw.Draw(t)
    d.ellipse([1, 1, 11, 11], outline=(140, 220, 220, 255))
    d.line([(6, 3), (6, 6), (9, 8)], fill=(200, 255, 250, 255))
    icons.append(t)
    for i, ic in enumerate(icons):
        im.paste(ic, (i * 12, 0))
    save(im, "icons.png")


def build_particles():
    im = Image.new("RGBA", (16 * 6, 16), (0, 0, 0, 0))
    # Bubble.
    t = img(16, 16); d = ImageDraw.Draw(t)
    d.ellipse([3, 3, 12, 12], outline=(200, 255, 255, 255), width=1)
    d.ellipse([5, 5, 7, 7], fill=(255, 255, 255, 220))
    im.paste(t, (0, 0))
    # Spark.
    t = img(16, 16); d = ImageDraw.Draw(t)
    d.line([(8, 2), (8, 14)], fill=(255, 255, 255, 230))
    d.line([(2, 8), (14, 8)], fill=(255, 255, 255, 230))
    d.ellipse([6, 6, 10, 10], fill=(255, 255, 255, 255))
    im.paste(t, (16, 0))
    # Glow.
    t = img(16, 16)
    for y in range(16):
        for x in range(16):
            dist = math.hypot(x - 8, y - 8)
            if dist < 8:
                t.putpixel((x, y), (255, 255, 255, int(255 * (1 - dist / 8) ** 2)))
    im.paste(t, (32, 0))
    # Soft smoke.
    t = img(16, 16)
    for y in range(16):
        for x in range(16):
            dist = math.hypot(x - 8, y - 8)
            if dist < 7:
                t.putpixel((x, y), (220, 230, 230, int(130 * (1 - dist / 7) ** 1.5)))
    im.paste(t, (48, 0))
    # Star.
    t = img(16, 16); d = ImageDraw.Draw(t)
    d.line([(8, 1), (8, 15)], fill=(255, 255, 255, 180))
    d.line([(1, 8), (15, 8)], fill=(255, 255, 255, 180))
    d.line([(4, 4), (12, 12)], fill=(255, 255, 255, 100))
    d.line([(12, 4), (4, 12)], fill=(255, 255, 255, 100))
    im.paste(t, (64, 0))
    # Chunk.
    t = img(16, 16); d = ImageDraw.Draw(t)
    d.polygon([(4, 12), (7, 4), (13, 6), (11, 13)], fill=(180, 200, 200, 255), outline=(255, 255, 255, 255))
    im.paste(t, (80, 0))
    save(im, "particles.png")


# Menu background and vignette --------------------------------------------
def build_menu_bg():
    W, H = 640, 360
    im = Image.new("RGB", (W, H))
    pix = im.load()
    for y in range(H):
        f = y / H
        if f < 0.55:
            c = (
                int(10 + 16 * f),
                int(32 + 26 * f),
                int(45 + 20 * f),
            )
        else:
            c = (
                int(18 - 14 * (f - 0.55) / 0.45),
                int(58 - 44 * (f - 0.55) / 0.45),
                int(65 - 50 * (f - 0.55) / 0.45),
            )
        for x in range(W):
            pix[x, y] = c
    d = ImageDraw.Draw(im, "RGBA")
    # Light shafts.
    for i in range(6):
        x = 40 + i * 110
        d.polygon([(x, 0), (x + 45, 0), (x + 170, 300), (x + 60, 300)], fill=(110, 235, 235, 7))
    # Distant ridge silhouettes.
    ridge = [(0, H)]
    for i in range(33):
        x = W * i / 32
        y = H * 0.80 + math.sin(i * 0.62) * 12 + math.sin(i * 0.21 + 1.3) * 20
        ridge.append((int(x), int(y)))
    ridge.append((W, H))
    d.polygon(ridge, fill=(4, 14, 19, 255))
    ridge2 = [(0, H)]
    for i in range(41):
        x = W * i / 40
        y = H * 0.90 + math.sin(i * 0.5 + 2.3) * 8 + math.sin(i * 0.19) * 12
        ridge2.append((int(x), int(y)))
    ridge2.append((W, H))
    d.polygon(ridge2, fill=(2, 8, 12, 255))
    # Sonar rings.
    cx, cy = 468, 160
    for r in range(40, 200, 40):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(90, 240, 230, 18), width=1)
    d.arc([cx - 170, cy - 170, cx + 170, cy + 170], 300, 360, fill=(110, 250, 240, 40), width=2)
    for i in range(5):
        a = i * 1.7 + 0.4
        r = 50 + (i * 27) % 140
        bx, by = cx + math.cos(a) * r, cy + math.sin(a) * r
        d.ellipse([bx - 2, by - 2, bx + 2, by + 2], fill=(120, 255, 240, 160))
        d.ellipse([bx - 6, by - 6, bx + 6, by + 6], fill=(120, 255, 240, 20))
    # Distant submersible silhouette.
    sx, sy = 470, 280
    d.polygon([(sx - 26, sy), (sx - 16, sy - 8), (sx + 16, sy - 8), (sx + 26, sy), (sx + 16, sy + 8), (sx - 16, sy + 8)], fill=(3, 18, 24, 230))
    d.polygon([(sx - 18, sy), (sx - 32, sy - 12), (sx - 28, sy)], fill=(3, 18, 24, 230))
    d.polygon([(sx - 18, sy), (sx - 32, sy + 12), (sx - 28, sy)], fill=(3, 18, 24, 230))
    d.ellipse([sx + 1, sy - 4, sx + 8, sy + 3], fill=(255, 200, 100, 190))
    d.ellipse([sx + 24, sy - 2, sx + 29, sy + 2], fill=(160, 255, 240, 120))
    # Giant Leviathan shadow.
    for i in range(9):
        t = i / 8
        x = 560 - int(t * 130)
        y = 325 + int(math.sin(t * 4) * 12)
        r = int(42 * (1 - t * 0.55))
        d.ellipse([x - r, y - r, x + r, y + r], fill=(8, 6, 14, 120))
    d.ellipse([540, 300, 566, 318], fill=(90, 22, 32, 150))
    d.ellipse([548, 305, 554, 311], fill=(255, 90, 60, 180))
    # Marine snow.
    r = random.Random(SEED)
    for _ in range(500):
        x = r.randrange(W)
        y = r.randrange(H)
        a = r.randint(20, 130)
        c = r.choice([(120, 255, 240), (180, 220, 255), (90, 180, 200)])
        pix[x, y] = tuple(int(pix[x, y][i] * (1 - a / 255) + c[i] * (a / 255)) for i in range(3))
    # Bubbles.
    for _ in range(30):
        x = r.randrange(W)
        y = r.randrange(H)
        rad = r.randint(1, 4)
        d.ellipse([x - rad, y - rad, x + rad, y + rad], outline=(140, 240, 240, r.randint(25, 70)))
    # Vignette.
    vig = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    vd = ImageDraw.Draw(vig)
    for i in range(30):
        a = int(8 + i * 2.6)
        vd.rectangle([i * 2, i * 2, W - i * 2, H - i * 2], outline=(0, 3, 6, a))
    im = Image.alpha_composite(im.convert("RGBA"), vig)
    # Scanlines.
    d = ImageDraw.Draw(im, "RGBA")
    for y in range(0, H, 3):
        d.line([(0, y), (W, y)], fill=(0, 0, 0, 18))
    save(im.convert("RGB"), "menu_bg.png")


def build_vignette():
    W, H = 640, 360
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    pix = im.load()
    cx, cy = W / 2, H / 2
    for y in range(H):
        for x in range(W):
            dx = abs(x - cx) / cx
            dy = abs(y - cy) / cy
            v = max(dx ** 2.2, dy ** 2.2)
            a = int(max(0, (v - 0.18)) * 210)
            pix[x, y] = (0, 4, 7, min(200, a))
    save(im, "vignette.png")


def build_snow():
    W = H = 512
    im = img(W, H)
    r = random.Random(SEED + 17)
    for _ in range(170):
        x = r.randrange(W)
        y = r.randrange(H)
        rad = r.choice([0, 0, 0, 1, 1, 2, 3])
        a = r.randint(25, 170)
        col = r.choice([(180, 255, 250), (140, 220, 255), (220, 240, 255)])
        if rad == 0:
            im.putpixel((x, y), col + (a,))
        else:
            d = ImageDraw.Draw(im)
            d.ellipse([x - rad, y - rad, x + rad, y + rad], fill=col + (max(15, a // 2),), outline=col + (a,))
    for _ in range(28):
        x = r.randrange(W)
        y = r.randrange(H)
        rad = r.randint(2, 5)
        d = ImageDraw.Draw(im)
        d.ellipse([x - rad, y - rad, x + rad, y + rad], outline=(160, 230, 255, r.randint(25, 85)), width=1)
    save(im, "snow.png")


def build_patches():
    # Low-frequency rock variation, used to break up tile repetition.
    for name, color, strength in [("patch_dark.png", (0, 10, 14), 80), ("patch_light.png", (56, 128, 132), 34)]:
        im = img(128, 128)
        for y in range(128):
            for x in range(128):
                dx = (x - 64) / 64
                dy = (y - 64) / 64
                dist = math.sqrt(dx * dx + dy * dy)
                if dist < 1.0:
                    a = int(strength * (1 - dist) ** 2.2)
                    im.putpixel((x, y), color + (a,))
        save(im, name)


def build_glow():
    im = img(64, 64)
    for y in range(64):
        for x in range(64):
            dist = math.hypot(x - 32, y - 32) / 32
            if dist < 1:
                im.putpixel((x, y), (255, 255, 255, int(255 * (1 - dist) ** 2)))
    save(im, "glow.png")


if __name__ == "__main__":
    for fn in [build_tiles, build_decor, build_sub, build_angler, build_jelly, build_eel,
               build_kaiju, build_leviathan, build_pickups, build_ore, build_shard, build_gate,
               build_icons, build_particles, build_menu_bg, build_vignette, build_snow, build_patches, build_glow]:
        print("START", fn.__name__, flush=True)
        fn()
        print("DONE", fn.__name__, flush=True)
    print("texture pack written to", os.path.abspath(OUT))
