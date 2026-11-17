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
    variants = 4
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

    atlas = Image.new("RGBA", (32 * 8, 32 * 2), (0, 0, 0, 0))
    for i, cell in enumerate(cells[:16]):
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
    frames = []
    for f in range(2):
        im = img(48, 32)
        d = ImageDraw.Draw(im)
        wag = -2 if f == 0 else 2
        # Tail.
        d.polygon([(10, 16), (1, 8 + wag), (4, 16), (1, 24 + wag)], fill=(22, 25, 36, 255), outline=(4, 8, 14, 255))
        # Fins.
        d.polygon([(18, 9), (26, 1), (30, 9)], fill=(30, 36, 48, 255))
        d.polygon([(18, 23), (26, 31), (30, 23)], fill=(30, 36, 48, 255))
        # Body.
        body = [(40, 16), (34, 7), (24, 4), (12, 6), (8, 12), (8, 20), (12, 26), (24, 28), (34, 25)]
        d.polygon(body, fill=(26, 32, 44, 255), outline=(3, 6, 12, 255))
        d.line([(34, 8), (24, 5), (13, 7)], fill=(55, 66, 82, 255))
        # Jaw.
        d.line([(40, 16), (29, 11)], fill=(5, 8, 14, 255), width=2)
        d.line([(40, 16), (29, 21)], fill=(5, 8, 14, 255), width=2)
        for i in range(5):
            x = 37 - i * 3
            d.line([(x, 14 - i // 2), (x - 1, 16)], fill=(230, 232, 210, 255))
            d.line([(x, 18 + i // 2), (x - 1, 16)], fill=(230, 232, 210, 255))
        # Eye.
        d.ellipse([31, 9, 36, 14], fill=(240, 210, 120, 255))
        d.ellipse([33, 11, 35, 13], fill=(8, 8, 8, 255))
        # Lure.
        d.line([(22, 8), (25, 2), (32, 1), (37, 4)], fill=(60, 66, 74, 255))
        for yy in range(-4, 5):
            for xx in range(-4, 5):
                dist = math.hypot(xx, yy)
                if dist < 5:
                    im.putpixel((37 + xx, 4 + yy), (255, 247, 170, int(80 * (1 - dist / 5))))
        d.ellipse([35, 2, 39, 6], fill=(255, 250, 190, 255))
        px(d, 37, 4, WHITE)
        # Photophores.
        for i in range(4):
            px(d, 18 + i * 4, 22, (90, 236, 225, 200))
        frames.append(im)
    sheet = Image.new("RGBA", (48 * 2, 32), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, (i * 48, 0))
    save(sheet, "angler.png")


def build_jelly():
    frames = []
    for f in range(4):
        im = img(40, 48)
        d = ImageDraw.Draw(im)
        # Dome.
        dome = []
        for i in range(0, 181, 12):
            ang = math.radians(180 + i)
            dome.append((20 + int(math.cos(ang) * 15), 20 + int(math.sin(ang) * 14)))
        d.polygon(dome + [(35, 22), (5, 22)], fill=(92, 98, 200, 150), outline=(172, 178, 255, 200))
        d.arc([6, 6, 34, 30], 180, 360, fill=(200, 220, 255, 180))
        # Ribs.
        for i in range(4):
            x = 10 + i * 6
            d.line([(20, 8), (x, 22)], fill=(150, 160, 240, 80))
        # Glow spots.
        for i in range(4):
            px(d, 13 + i * 4, 15 + (i % 2) * 3, CYAN_HI)
        # Tentacles.
        for i in range(6):
            x = 9 + i * 4
            pts = []
            for y in range(22, 47):
                xx = x + int(math.sin(y * 0.4 + f * 1.3 + i) * 3)
                pts.append((xx, y))
            d.line(pts, fill=(130, 142, 235, 170))
        # Electric arcs on frames 1/3.
        if f in (1, 3):
            for i in range(5):
                a = f * 1.3 + i * 1.25
                x1 = 20 + int(math.cos(a) * 18)
                y1 = 20 + int(math.sin(a) * 16)
                d.line([(20, 20), (x1, y1)], fill=(150, 230, 255, 120))
        frames.append(im)
    sheet = Image.new("RGBA", (40 * 4, 48), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, (i * 40, 0))
    save(sheet, "jelly.png")


def build_eel():
    frames = []
    for f in range(4):
        im = img(64, 28)
        d = ImageDraw.Draw(im)
        pts = []
        for i in range(22):
            x = 60 - i * 3
            y = 14 + int(math.sin(i * 0.55 + f * 1.2) * (2 + i * 0.32))
            pts.append((x, y))
        d.line(pts, fill=(12, 48, 28, 255), width=7)
        d.line(pts, fill=(28, 104, 58, 255), width=4)
        # Head.
        d.polygon([(63, 14), (56, 7), (48, 8), (46, 14), (48, 20), (56, 21)], fill=(32, 112, 62, 255), outline=(3, 16, 8, 255))
        d.line([(63, 14), (51, 10)], fill=(2, 12, 6, 255), width=2)
        d.line([(63, 14), (51, 18)], fill=(2, 12, 6, 255), width=2)
        for i in range(4):
            px(d, 61 - i * 2, 13 - i // 2, (230, 255, 200, 255))
            px(d, 61 - i * 2, 15 + i // 2, (230, 255, 200, 255))
        # Eye.
        d.ellipse([55, 9, 59, 13], fill=(255, 220, 100, 255))
        d.ellipse([56, 10, 58, 12], fill=(8, 8, 4, 255))
        # Photophores.
        for i in range(6):
            x, y = pts[min(len(pts) - 1, 3 + i * 3)]
            px(d, x, y, (140, 255, 170, 230))
            for yy in range(-1, 2):
                for xx in range(-1, 2):
                    if abs(xx) + abs(yy) <= 2:
                        im.putpixel((x + xx, y + yy), (140, 255, 170, 25))
        frames.append(im)
    sheet = Image.new("RGBA", (64 * 4, 28), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, (i * 64, 0))
    save(sheet, "eel.png")


# Boss --------------------------------------------------------------------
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
    im = Image.new("RGBA", (24 * 3, 24), (0, 0, 0, 0))
    for kind in range(3):
        t = img(24, 24)
        d = ImageDraw.Draw(t)
        r = rng_for("ore", kind)
        pts = []
        for i in range(9):
            a = math.tau * i / 9
            rad = 9 + r.randint(-2, 2)
            pts.append((12 + int(math.cos(a) * rad), 12 + int(math.sin(a) * rad)))
        d.polygon(pts, fill=(22, 42, 46, 255), outline=(8, 18, 22, 255))
        d.line(pts[:4], fill=(54, 88, 90, 255))
        if kind == 0:
            for i in range(3):
                d.line([(5, 8 + i * 4), (18, 7 + i * 4)], fill=(152, 166, 170, 255))
                px(d, 16, 7 + i * 4, (220, 232, 232, 255))
        elif kind == 1:
            for i in range(3):
                x = 7 + i * 5
                d.polygon([(x, 16), (x + 2, 7), (x + 4, 16)], fill=(94, 206, 240, 255), outline=(160, 240, 255, 255))
        else:
            for i in range(4):
                x = 6 + (i % 2) * 9
                y = 7 + (i // 2) * 9
                d.ellipse([x, y, x + 5, y + 5], fill=(110, 235, 130, 255), outline=(200, 255, 200, 255))
        im.paste(t, (kind * 24, 0))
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
               build_leviathan, build_pickups, build_ore, build_shard, build_gate,
               build_icons, build_particles, build_menu_bg, build_vignette, build_snow, build_patches, build_glow]:
        print("START", fn.__name__, flush=True)
        fn()
        print("DONE", fn.__name__, flush=True)
    print("texture pack written to", os.path.abspath(OUT))
