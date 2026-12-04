#!/usr/bin/env python3
"""Build the slice's pixel sprites, looping audio, and a still preview."""

import math
import random
import struct
import wave
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "assets" / "sprites"
AUDIO = ROOT / "assets" / "audio"
PREVIEW = ROOT / "preview"

CLEAR = (0, 0, 0, 0)
SNOW = (36, 74, 140, 255)
SNOW_LT = (52, 92, 164, 255)
SNOW_DK = (26, 56, 116, 255)
SNOW_DEEP = (16, 32, 72, 255)
SPECK = (214, 224, 242, 255)
TRUNK = (10, 14, 26, 255)
LIT = (214, 92, 42, 255)
LIT_HOT = (255, 150, 72, 255)
PINE = (14, 18, 32, 255)
PINE_SNOW = (206, 218, 238, 255)
CREAM = (255, 226, 186, 255)
PEACH = (253, 186, 112, 255)
ORANGE = (224, 104, 52, 255)
ROSE = (186, 82, 68, 255)
MAUVE = (122, 72, 96, 255)
INDIGO = (62, 64, 128, 255)
BARK = (96, 60, 40, 255)
BARK_DARK = (62, 38, 26, 255)
CHAR = (28, 22, 28, 255)
SCARF = (198, 62, 58, 255)
COAT = (32, 34, 48, 255)
HOOD = (42, 46, 62, 255)
SKIN = (228, 196, 170, 255)
ICON_BG = (28, 52, 108, 255)

SR = 22050


class Img:
    def __init__(self, w, h, fill=CLEAR):
        self.w = w
        self.h = h
        self.px = [fill] * (w * h)

    def set(self, x, y, color):
        if 0 <= x < self.w and 0 <= y < self.h and color[3]:
            self.px[y * self.w + x] = color

    def rect(self, x, y, w, h, color):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.set(xx, yy, color)

    def blend(self, x, y, color):
        if not (0 <= x < self.w and 0 <= y < self.h) or color[3] == 0:
            return
        dst = self.px[y * self.w + x]
        amount = color[3] / 255
        self.px[y * self.w + x] = tuple(int(dst[i] * (1 - amount) + color[i] * amount) for i in range(3)) + (255,)

    def blit(self, src, x, y, alpha=False):
        for yy in range(src.h):
            for xx in range(src.w):
                color = src.px[yy * src.w + xx]
                if color[3] == 0:
                    continue
                if alpha and color[3] < 255:
                    self.blend(x + xx, y + yy, color)
                else:
                    self.set(x + xx, y + yy, color)


def from_rows(rows, palette):
    img = Img(len(rows[0]), len(rows))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in palette:
                img.set(x, y, palette[ch])
    return img


def write_png(path: Path, img: Img):
    path.parent.mkdir(parents=True, exist_ok=True)
    raw = bytearray()
    for y in range(img.h):
        raw.append(0)
        for x in range(img.w):
            raw.extend(img.px[y * img.w + x])

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", img.w, img.h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    path.write_bytes(png)


def scale_nearest(img: Img, factor: int) -> Img:
    out = Img(img.w * factor, img.h * factor)
    for y in range(img.h):
        for x in range(img.w):
            color = img.px[y * img.w + x]
            for yy in range(factor):
                for xx in range(factor):
                    out.set(x * factor + xx, y * factor + yy, color)
    return out


def save_wav(path: Path, samples, loop=False):
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "w") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(SR)
        frames = bytearray()
        for sample in samples:
            value = max(-1.0, min(1.0, sample))
            frames += struct.pack("<h", int(value * 32767))
        handle.writeframes(frames)
    if loop:
        # Godot reads loop points from the wav smpl chunk when present.
        # The importer also honors loop_mode set beside the file; code sets it too.
        pass


def hash2(x, y):
    n = (int(x) * 374761393 + int(y) * 668265263) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 255) / 255.0


def paint_flame(w, h, seed, lean):
    rng = random.Random(seed)
    img = Img(w, h)
    # Separate tongues, with gaps, so the fire is not one solid teardrop.
    tongues = (
        (0.50, 0.98, 0.22),
        (0.30, 0.62, 0.12),
        (0.72, 0.68, 0.13),
        (0.44, 0.84, 0.09),
        (0.62, 0.5, 0.08),
    )
    for y in range(h):
        t = (h - 1 - y) / max(h - 1, 1)
        for x in range(w):
            heat = 0.0
            for cx, reach, width in tongues:
                if t > reach:
                    continue
                spread = width * (1.15 - 0.75 * t)
                nx = abs((x + 0.5) - (cx * w + lean)) / max(w * spread, 0.001)
                if nx < 1.0:
                    heat = max(heat, (1.0 - nx * nx) * (1.0 - t / reach))
            heat += (hash2(x + seed, y) - 0.5) * 0.1
            if heat < 0.26:
                continue
            if hash2(y + seed, x) < 0.18 and heat < 0.48:
                continue
            if heat > 0.88:
                color = (255, 244, 214, 255)
            elif heat > 0.74:
                color = CREAM
            elif heat > 0.60:
                color = PEACH
            elif heat > 0.46:
                color = ORANGE
            elif heat > 0.34:
                color = (176, 68, 36, 255)
            else:
                color = (120, 48, 32, 255)
            img.set(x, y, color)
    for x in range(w):
        if hash2(x, seed) > 0.55 and img.px[(h - 1) * w + x][3]:
            img.set(x, h - 1, CHAR)
            img.set(x, h - 2, (70, 36, 32, 255))
    for _ in range(6):
        ex = rng.randrange(w)
        ey = rng.randrange(max(1, h // 5))
        if img.px[ey * w + ex][3] == 0:
            img.set(ex, ey, CREAM if rng.random() < 0.5 else PEACH)
    return img


def _stroke(img, x0, y0, x1, y1, color, dark):
    steps = max(abs(x1 - x0), abs(y1 - y0), 1)
    for i in range(steps + 1):
        x = x0 + (x1 - x0) * i // steps
        y = y0 + (y1 - y0) * i // steps
        img.set(x, y, color if i % 3 else dark)
        img.set(x, y + 1, dark)


def paint_bed():
    img = Img(48, 20)
    logs = (
        (6, 15, 16, 17, BARK, BARK_DARK),
        (30, 15, 42, 18, BARK_DARK, CHAR),
        (18, 17, 28, 19, (110, 68, 44, 255), BARK_DARK),
        (10, 13, 14, 15, CHAR, (24, 18, 20, 255)),
        (34, 13, 40, 15, BARK, CHAR),
    )
    for x0, y0, x1, y1, color, dark in logs:
        _stroke(img, x0, y0, x1, y1, color, dark)
    ash = (58, 52, 56, 255)
    for x, y in ((16, 9), (22, 10), (27, 9), (33, 11), (19, 11), (24, 8), (30, 10), (14, 10), (36, 8)):
        img.set(x, y, ash if hash2(x, y) > 0.4 else (36, 32, 34, 255))
    img.set(23, 9, (255, 186, 90, 255))
    img.set(26, 10, (220, 110, 48, 255))
    img.set(21, 10, (255, 150, 70, 255))
    return img


def draw_bare(w, h, seed, lit_side=0):
    """lit_side: -1 warms the left edge, 1 the right, 0 stays a cold silhouette."""
    rng = random.Random(seed)
    img = Img(w, h)

    def twig(x, y, dx, dy, length, depth):
        px, py = x, y
        for i in range(length):
            if abs(dx) >= abs(dy):
                px += 1 if dx > 0 else -1
                if dy and i % 2 == 0:
                    py += 1 if dy > 0 else -1
            else:
                py += 1 if dy > 0 else -1
                if dx and i % 2 == 0:
                    px += 1 if dx > 0 else -1
            if rng.random() < 0.22:
                px += rng.choice([-1, 0, 1])
            if px < 0 or py < 0 or px >= w or py >= h:
                return
            color = TRUNK
            if lit_side and (px - x) * lit_side > 1 and depth < 2 and rng.random() < 0.7:
                color = LIT_HOT if rng.random() < 0.25 else LIT
            img.set(px, py, color)
            if rng.random() < 0.22:
                img.set(px, py - 1, PINE_SNOW)
            if depth < 2 and i > 2 and rng.random() < 0.34:
                fork = rng.choice([-2, -1, 1, 2])
                twig(px, py, fork, -1 if rng.random() < 0.8 else 0, rng.randint(2, 6), depth + 1)

    x = w // 2 + rng.choice([-1, 0, 0, 1])
    trunk_top = int(h * rng.uniform(0.14, 0.26))
    for i, y in enumerate(range(h - 1, trunk_top, -1)):
        if i % 7 == 0:
            x += rng.choice([-1, 0, 0, 1])
            x = max(2, min(w - 3, x))
        thick = 3 if i < 5 else 2 if i < int(h * 0.2) else 1
        for t in range(thick):
            col = TRUNK
            if lit_side == -1 and t == 0 and i < h * 0.32 and hash2(i, seed) > 0.4:
                col = LIT_HOT if i < 6 else LIT
            if lit_side == 1 and t == thick - 1 and i < h * 0.32 and hash2(i, seed + 3) > 0.4:
                col = LIT_HOT if i < 6 else LIT
            img.set(x + t - thick // 2, y, col)
        if i > 6 and rng.random() < 0.34:
            direction = rng.choice([-2, -1, -1, 1, 1, 2])
            if lit_side and rng.random() < 0.55:
                direction = lit_side * rng.choice([1, 2])
            length = rng.randint(max(4, w // 8), max(6, int(w * 0.46)))
            twig(x, y, direction, -1, length, 0)
    return img


def draw_pine(w, h, seed, lit_side=0):
    rng = random.Random(seed)
    img = Img(w, h)
    cx = w // 2
    top = int(h * 0.58)
    for y in range(top, h):
        img.set(cx, y, TRUNK)
        if y > h - 9 or hash2(seed, y) > 0.45:
            img.set(cx - 1, y, TRUNK)
    y = rng.randint(0, 2)
    tier = 0
    while y < h - 8 and tier < 7:
        tier_h = rng.randint(max(5, h // 14), max(7, h // 8))
        base_half = min(w // 2 - 1, int(w * (0.16 + 0.09 * tier)))
        for row in range(tier_h):
            yy = y + row
            if yy >= h:
                break
            grow = row / max(tier_h - 1, 1)
            half = int(1 + base_half * (0.28 + 0.72 * grow))
            half += rng.choice([-1, 0, 0, 1])
            half = max(1, min(half, w // 2 - 1))
            for dx in range(-half, half + 1):
                edge = abs(dx) >= half - 1
                if edge and hash2(dx + seed * 3, yy) < 0.42:
                    continue
                if not edge and hash2(yy + seed, dx) < 0.05:
                    continue
                col = PINE
                if lit_side and dx * lit_side > half * 0.45 and hash2(dx, yy + seed) > 0.62:
                    col = LIT
                img.set(cx + dx, yy, col)
            if row <= 1:
                cap = max(1, half - 2)
                for dx in range(-cap, cap + 1):
                    if hash2(dx * 5 + seed, yy) > 0.48:
                        img.set(cx + dx, yy, PINE_SNOW)
        y += max(3, tier_h - rng.randint(2, 4))
        tier += 1
    return img


def draw_figure():
    rows = (
        "...hhhh....",
        "..hhhhhh...",
        "..hhhhhh...",
        "...ssss....",
        "...rrrr....",
        "..rrrrrr...",
        "..rrrrrr...",
        "..cccccc...",
        ".cccccccc..",
        ".cccccccc..",
        ".cccccccc..",
        ".ccc..ccc..",
        ".cc....cc..",
        ".bb....bb..",
        ".bb....bb..",
    )
    pal = {"h": HOOD, "s": SKIN, "r": SCARF, "c": COAT, "b": (20, 22, 32, 255)}
    return from_rows(rows, pal)


def draw_bird():
    img = Img(5, 3)
    img.set(0, 1, TRUNK)
    img.set(1, 0, TRUNK)
    img.set(2, 1, TRUNK)
    img.set(3, 0, TRUNK)
    img.set(4, 1, TRUNK)
    return img


def draw_log():
    img = Img(16, 7)
    for x in range(2, 15):
        img.set(x, 1, (150, 104, 68, 255))
        img.set(x, 2, BARK)
        img.set(x, 3, BARK if x % 5 else BARK_DARK)
        img.set(x, 4, BARK_DARK)
        img.set(x, 5, (48, 30, 20, 255))
    img.set(1, 2, (176, 124, 82, 255))
    img.set(1, 3, (120, 78, 48, 255))
    img.set(1, 4, BARK_DARK)
    img.set(0, 3, (86, 54, 36, 255))
    img.set(15, 2, BARK_DARK)
    img.set(15, 3, (70, 44, 30, 255))
    img.set(6, 2, (210, 164, 112, 255))
    img.set(11, 3, BARK_DARK)
    img.set(8, 1, (186, 132, 86, 255))
    return img


def draw_twig():
    img = Img(11, 4)
    for x in range(9):
        img.set(x, 2, TRUNK)
    img.set(2, 1, TRUNK)
    img.set(3, 1, TRUNK)
    img.set(6, 1, TRUNK)
    img.set(7, 0, TRUNK)
    img.set(4, 2, PINE_SNOW)
    return img


def _noise(x, y, cell):
    gx, gy = int(x) // cell, int(y) // cell
    fx = (int(x) % cell) / cell
    fy = (int(y) % cell) / cell
    a = hash2(gx, gy)
    b = hash2(gx + 1, gy)
    c = hash2(gx, gy + 1)
    d = hash2(gx + 1, gy + 1)
    ab = a + (b - a) * fx
    cd = c + (d - c) * fx
    return ab + (cd - ab) * fy


def paint_ground():
    w, h = 480, 280
    img = Img(w, h, SNOW)
    snows = (SNOW_DEEP, SNOW_DK, SNOW, SNOW_LT, (68, 104, 170, 255))
    for y in range(h):
        for x in range(w):
            n = _noise(x, y, 18) * 0.72 + _noise(x, y, 7) * 0.28
            n += (hash2(x, y) - 0.5) * 0.1
            band = int(max(0.0, min(0.999, n)) * len(snows))
            img.px[y * w + x] = snows[band]
            if hash2(x * 3, y) > 0.997:
                img.set(x, y, SPECK)
    for wx, wy in (
        (-118, 16), (-84, 78), (78, 8), (124, 72), (140, -28), (-24, -58),
        (-152, 28), (156, 18), (-46, -24), (108, -46), (-72, -34), (48, -60),
        (-138, -44), (92, 80),
    ):
        gx, gy = wx + 240, wy + 140
        for y in range(gy - 2, gy + 3):
            for x in range(gx - 6, gx + 7):
                if ((x - gx) / 6) ** 2 + ((y - gy) / 2.2) ** 2 < 1 and hash2(x, y) > 0.25:
                    img.set(x, y, SNOW_DEEP)
    return img


def paint_light():
    """Stepped warm patches in view space. Alpha stores how inner the pixel is."""
    w, h = 320, 180
    img = Img(w, h)
    blobs = (
        (190, 108, 84, 56, 1.0),
        (150, 96, 62, 44, 0.7),
        (220, 124, 54, 38, 0.66),
        (128, 128, 40, 26, 0.48),
        (236, 82, 36, 24, 0.46),
        (170, 146, 34, 18, 0.42),
    )
    # Broken shadow lanes, so the pool is patches of snow rather than one disc.
    lanes = (-2.4, -1.15, -0.15, 0.95, 2.05, 2.85)
    bands = (
        (0.93, (255, 244, 220, 255), 250),
        (0.82, (255, 214, 150, 255), 230),
        (0.70, (255, 176, 96, 255), 205),
        (0.56, PEACH, 185),
        (0.46, (232, 124, 64, 255), 160),
        (0.38, ORANGE, 140),
        (0.30, (196, 90, 64, 255), 132),
        (0.22, ROSE, 118),
        (0.15, MAUVE, 108),
    )

    def heat_at(x, y):
        heat = 0.0
        for cx, cy, rx, ry, amp in blobs:
            dx = (x - cx) / rx
            dy = (y - cy) / ry
            d = dx * dx + dy * dy
            if d < 1.0:
                heat = max(heat, amp * (1.0 - d) ** 1.25)
        dx, dy = x - 188, y - 98
        dist = math.hypot(dx, dy)
        if dist > 16 and heat > 0:
            ang = math.atan2(dy, dx)
            for lane in lanes:
                diff = abs((ang - lane + math.pi) % (2 * math.pi) - math.pi)
                width = 0.08 + 0.06 * hash2(int(dist) // 7, int(lane * 8))
                if diff < width and hash2(x // 4, y // 4) > 0.45:
                    heat *= 0.78
                    break
        return heat

    for y in range(h):
        for x in range(w):
            heat = heat_at(x, y)
            if heat < 0.15:
                continue
            chosen = bands[-1]
            for i, band in enumerate(bands):
                edge = band[0]
                # Dither the step so a band is not a flat slab.
                jitter = (hash2(x, y + 17) - 0.5) * 0.045
                if heat + jitter >= edge:
                    chosen = band
                    break
            color, alpha = chosen[1], chosen[2]
            img.px[y * w + x] = color[:3] + (alpha,)
    return img


def paint_icon():
    img = Img(32, 32, ICON_BG)
    for x, y in ((4, 6), (10, 4), (22, 8), (27, 14), (8, 18)):
        img.set(x, y, SPECK)
    flame = paint_flame(16, 18, 3, 0)
    img.blit(flame, 8, 8)
    img.rect(6, 26, 20, 3, CHAR)
    return img


def build_sprites():
    write_png(ART / "flame_small_0.png", paint_flame(18, 20, 1, -1))
    write_png(ART / "flame_small_1.png", paint_flame(18, 20, 2, 1))
    write_png(ART / "flame_mid_0.png", paint_flame(26, 30, 3, -1))
    write_png(ART / "flame_mid_1.png", paint_flame(26, 30, 4, 2))
    write_png(ART / "flame_tall_0.png", paint_flame(32, 40, 5, -2))
    write_png(ART / "flame_tall_1.png", paint_flame(32, 40, 6, 2))
    write_png(ART / "bed.png", paint_bed())
    write_png(ART / "tree_bare.png", draw_bare(42, 136, 11))
    write_png(ART / "tree_bare_thin.png", draw_bare(30, 104, 21))
    write_png(ART / "tree_wide.png", draw_bare(60, 86, 61))
    write_png(ART / "tree_sapling.png", draw_bare(18, 52, 71))
    write_png(ART / "tree_lit.png", draw_bare(46, 132, 31, -1))
    write_png(ART / "tree_lit_slim.png", draw_bare(28, 96, 81, 1))
    write_png(ART / "tree_pine.png", draw_pine(50, 124, 41))
    write_png(ART / "tree_pine_small.png", draw_pine(34, 82, 51, 1))
    write_png(ART / "tree_pine_tall.png", draw_pine(44, 140, 91))
    write_png(ART / "figure.png", draw_figure())
    write_png(ART / "bird.png", draw_bird())
    write_png(ART / "twig.png", draw_twig())
    write_png(ART / "ground.png", paint_ground())
    write_png(ART / "light.png", paint_light())
    write_png(ART / "flake.png", Img(1, 1, SPECK))

    write_png(ART / "log.png", draw_log())

    write_png(ART / "spark.png", Img(1, 1, CREAM))
    write_png(ART / "ash.png", Img(1, 1, (62, 56, 60, 255)))
    rock = Img(5, 3)
    rock.set(1, 1, (28, 26, 34, 255))
    rock.set(2, 1, (42, 38, 46, 255))
    rock.set(3, 1, (24, 22, 30, 255))
    rock.set(2, 0, (36, 32, 40, 255))
    rock.set(2, 2, (18, 16, 22, 255))
    write_png(ART / "rock.png", rock)

    def icon(muted):
        img = Img(8, 8)
        img.rect(1, 3, 2, 2, SPECK)
        img.set(3, 2, SPECK)
        img.set(3, 3, SPECK)
        img.set(3, 4, SPECK)
        img.set(3, 5, SPECK)
        img.set(4, 2, SPECK)
        img.set(4, 5, SPECK)
        img.set(5, 3, SPECK)
        img.set(5, 4, SPECK)
        if muted:
            for px, py in ((6, 1), (7, 2), (6, 3), (6, 4), (7, 5), (6, 6)):
                img.set(px, py, ORANGE)
        else:
            img.set(6, 2, SPECK)
            img.set(7, 3, SPECK)
            img.set(7, 4, SPECK)
            img.set(6, 5, SPECK)
        return img

    write_png(ART / "sound.png", icon(False))
    write_png(ART / "muted.png", icon(True))
    write_png(ROOT / "icon.png", paint_icon())
    write_png(ART / "white.png", Img(4, 4, (255, 255, 255, 255)))


def compose_preview():
    ground = paint_ground()
    light = paint_light()
    view = Img(320, 180, SNOW)
    view.blit(ground, -80, -50)
    for y in range(180):
        for x in range(320):
            color = light.px[y * 320 + x]
            if color[3] >= 110:
                view.px[y * 320 + x] = (color[0], color[1], color[2], 255)
    sprites = {
        "tree_pine": draw_pine(50, 124, 41),
        "tree_pine_tall": draw_pine(44, 140, 91),
        "tree_bare": draw_bare(42, 136, 11),
        "tree_lit": draw_bare(46, 132, 31, -1),
        "tree_lit_slim": draw_bare(28, 96, 81, 1),
        "tree_pine_small": draw_pine(34, 82, 51, 1),
        "tree_bare_thin": draw_bare(30, 104, 21),
        "tree_wide": draw_bare(60, 86, 61),
        "tree_sapling": draw_bare(18, 52, 71),
        "figure": draw_figure(),
        "bed": paint_bed(),
        "flame": paint_flame(26, 30, 3, -1),
        "log": draw_log(),
        "bird": draw_bird(),
        "twig": draw_twig(),
    }

    def stamp(name, wx, wy, flip=False):
        src = sprites[name]
        px = wx + 160 - src.w // 2
        py = wy + 90 - src.h
        if not flip:
            view.blit(src, px, py)
            return
        flipped = Img(src.w, src.h)
        for y in range(src.h):
            for x in range(src.w):
                flipped.set(src.w - 1 - x, y, src.px[y * src.w + x])
        view.blit(flipped, px, py)

    for name, wx, wy, flip in (
        ("tree_pine", -118, 16, False),
        ("tree_pine_tall", -156, 8, False),
        ("tree_lit_slim", -28, -36, False),
        ("tree_sapling", -72, -34, False),
        ("tree_pine_small", -46, -24, False),
        ("tree_wide", 112, -44, False),
        ("tree_bare_thin", 146, -22, False),
        ("tree_pine", -148, 36, True),
        ("tree_bare", 158, 22, True),
        ("tree_sapling", 52, -58, True),
        ("tree_lit", 78, 8, False),
        ("bed", 28, 14, False),
        ("flame", 28, 6, False),
        ("figure", -16, 12, False),
        ("tree_bare", -88, 82, False),
        ("tree_pine_small", 128, 76, True),
        ("tree_sapling", 96, 84, False),
    ):
        stamp(name, wx, wy, flip)
    for wx, wy in ((-36, 36), (-14, 44), (6, 34), (46, 42), (62, 30)):
        stamp("log", wx, wy)
    for wx, wy in ((-50, 44), (96, 48)):
        stamp("twig", wx, wy)
    for wx, wy in ((-100, -68), (48, -74), (112, -58), (-36, -78)):
        stamp("bird", wx, wy)
    rng = random.Random(7)
    for _ in range(22):
        view.set(rng.randrange(320), rng.randrange(180), SPECK)
    write_png(Path("/tmp/sit-preview.png"), scale_nearest(view, 3))
    write_png(Path("/tmp/sit-preview-1x.png"), view)


def loop_tone(seconds):
    count = int(SR * seconds)
    samples = []
    for i in range(count):
        t = i / SR
        trem = 0.82 + 0.18 * math.sin(2 * math.pi * t / seconds)
        tone = (
            0.055 * math.sin(2 * math.pi * 147 * t)
            + 0.035 * math.sin(2 * math.pi * 220 * t)
            + 0.018 * math.sin(2 * math.pi * 294 * t)
        )
        samples.append(tone * trem)
    return samples


def lowpass(samples, cutoff):
    out = []
    state = 0.0
    coeff = min(1.0, cutoff / (SR * 0.5))
    for sample in samples:
        state += (sample - state) * coeff
        out.append(state)
    return out


def seamless(samples, fade_seconds=0.08):
    fade = int(SR * fade_seconds)
    head = samples[:fade]
    tail = samples[-fade:]
    body = samples[fade:]
    mixed = []
    for i in range(fade):
        weight = i / fade
        mixed.append(head[i] * weight + tail[i] * (1.0 - weight))
    return mixed + body


def crackle(seconds, pops, brightness):
    rng = random.Random(pops * 17 + int(brightness * 10))
    count = int(SR * seconds)
    noise = [rng.uniform(-1, 1) for _ in range(count)]
    bed = lowpass(noise, 400 + brightness * 900)
    samples = [sample * (0.015 + brightness * 0.01) for sample in bed]
    for _ in range(pops):
        at = rng.randrange(count)
        amp = rng.uniform(0.08, 0.28)
        length = rng.randint(int(SR * 0.008), int(SR * 0.04))
        for i in range(length):
            if at + i >= count:
                break
            env = (1.0 - i / length) ** 2
            samples[at + i] += amp * env * rng.uniform(0.4, 1.0)
    return seamless([max(-1.0, min(1.0, sample)) for sample in samples])


def burst(seconds, freq, noise_amt, decay):
    count = int(SR * seconds)
    rng = random.Random(int(freq))
    samples = []
    for i in range(count):
        t = i / SR
        env = math.exp(-t * decay)
        samples.append(env * (math.sin(2 * math.pi * freq * t) * (1.0 - noise_amt) + rng.uniform(-1, 1) * noise_amt))
    return samples


def breath(seconds):
    rng = random.Random(3)
    noise = [rng.uniform(-1, 1) for _ in range(int(SR * seconds))]
    soft = lowpass(noise, 500)
    return seamless([sample * 0.03 for sample in soft], 0.15)


def build_audio():
    save_wav(AUDIO / "bgm.wav", loop_tone(12))
    save_wav(AUDIO / "fire_low.wav", crackle(4, 18, 0.15))
    save_wav(AUDIO / "fire_mid.wav", crackle(4, 36, 0.45))
    save_wav(AUDIO / "fire_high.wav", crackle(4, 58, 0.8))
    save_wav(AUDIO / "land.wav", burst(0.18, 90, 0.35, 16))
    save_wav(AUDIO / "stir.wav", burst(0.12, 180, 0.7, 22))
    save_wav(AUDIO / "spark.wav", burst(0.05, 1400, 0.2, 40))
    save_wav(AUDIO / "breath.wav", breath(3))


def main():
    build_sprites()
    build_audio()
    compose_preview()
    print("assets ready", ART, AUDIO)


if __name__ == "__main__":
    main()
