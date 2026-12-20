#!/usr/bin/env python3
"""Generates all pixel art + map data for Back to the Earth (M1).

Run:  python3 tools/gen_art.py
Writes PNGs to art/ and scripts/map_data.gd.
Deterministic (fixed seeds).
"""
import math
import os
import random

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "art")
os.makedirs(ART, exist_ok=True)


def hx(c):
    c = c.lstrip("#")
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), 255)


OUTLINE = hx("#15120f")
BAYER4 = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0

# ---------------------------------------------------------------- palettes
MOSS = [hx(c) for c in ["#1c251e", "#243127", "#2d3c2f", "#374635", "#45523e"]]
DIRT = [hx(c) for c in ["#261f18", "#30281f", "#3c3226", "#4a3e2f", "#574937"]]
ASH = [hx(c) for c in ["#161412", "#1f1c19", "#292520", "#35302a"]]
METAL = [hx(c) for c in ["#24272a", "#2f3336", "#3b4043", "#4a5053", "#5b6265"]]
RUST = [hx(c) for c in ["#30261f", "#3e3128", "#4c3b2e"]]
WALL = [hx(c) for c in ["#1d2022", "#3a3f42", "#525a5d", "#6b7376", "#848b8c"]]


def value_noise(w, h, cell, seed):
    rng = np.random.default_rng(seed)
    gw, gh = w // cell + 2, h // cell + 2
    g = (rng.random((gh, gw)) * 255).astype(np.uint8)
    img = Image.fromarray(g, "L").resize((gw * cell, gh * cell), Image.BICUBIC)
    return np.asarray(img, dtype=np.float32)[:h, :w] / 255.0


def fbm(w, h, seed, cells=(128, 48, 16), weights=(0.55, 0.3, 0.15)):
    out = np.zeros((h, w), np.float32)
    for i, (c, wt) in enumerate(zip(cells, weights)):
        out += value_noise(w, h, c, seed + i * 17) * wt
    return out


def dither_ramp(values, ramp):
    """values in 0..1 -> ramp index with ordered dither."""
    h, w = values.shape
    th = np.tile(BAYER4, (h // 4 + 1, w // 4 + 1))[:h, :w]
    n = len(ramp)
    idx = np.clip((values * (n - 1) + th - 0.5).round(), 0, n - 1).astype(int)
    return idx


# ================================================================ SPRITES
class Canvas:
    """Labelled pixel canvas: each pixel holds a part id; parts have ramps."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.lab = np.zeros((h, w), np.int32)
        self.parts = {0: None}
        self.forced = {}

    def part(self, pid, dark, base, light):
        self.parts[pid] = (hx(dark), hx(base), hx(light))

    def rect(self, pid, x0, y0, x1, y1):
        for y in range(max(0, y0), min(self.h, y1 + 1)):
            for x in range(max(0, x0), min(self.w, x1 + 1)):
                self.lab[y, x] = pid

    def ellipse(self, pid, cx, cy, rx, ry):
        for y in range(self.h):
            for x in range(self.w):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                    self.lab[y, x] = pid

    def px(self, x, y, color):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.forced[(x, y)] = hx(color)

    def render(self, outline=True, shade=True):
        img = np.zeros((self.h, self.w, 4), np.uint8)
        L = self.lab
        for y in range(self.h):
            for x in range(self.w):
                p = L[y, x]
                if p == 0:
                    continue
                dark, base, light = self.parts[p]
                c = base
                if shade:
                    up = L[y - 1, x] if y > 0 else 0
                    lf = L[y, x - 1] if x > 0 else 0
                    dn = L[y + 1, x] if y < self.h - 1 else 0
                    rt = L[y, x + 1] if x < self.w - 1 else 0
                    if dn != p or rt != p:
                        c = dark
                    elif up != p or lf != p:
                        c = light
                img[y, x] = c
        for (x, y), c in self.forced.items():
            if L[y, x] != 0:
                img[y, x] = c
        if outline:
            a = img[:, :, 3] > 0
            o = np.zeros_like(a)
            o[1:, :] |= a[:-1, :]
            o[:-1, :] |= a[1:, :]
            o[:, 1:] |= a[:, :-1]
            o[:, :-1] |= a[:, 1:]
            o &= ~a
            img[o] = OUTLINE
        return img


def player_frame(direction, frame):
    """32x32 'Jäger' – bone-plated jungle armour, teal visor (after M87's concept).
    direction: down|up|side(right)."""
    c = Canvas(32, 32)
    c.part(1, "#22241a", "#33352a", "#45473a")   # dark olive undersuit
    c.part(2, "#6e6650", "#9a907a", "#bdb398")   # bone armour plates
    c.part(3, "#1d1a16", "#2b2721", "#3a352d")   # boots / gloves
    c.part(4, "#3c2a1e", "#5a4030", "#74563f")   # leather belts / pouches
    c.part(5, "#1e4a48", "#2f6a66", "#4e948c")   # visor (muted teal)
    c.part(6, "#3a3a2a", "#4e4e38", "#62624a")   # scarf / wraps
    c.part(7, "#4a4e50", "#6a6f72", "#8c9294")   # knife blade

    walking = frame > 0
    phase = (frame - 1) % 4 if walking else -1
    bob = 1 if phase in (0, 2) else 0
    l_lift = 2 if phase == 0 else 0
    r_lift = 2 if phase == 2 else 0
    arm_l = -1 if phase == 2 else (1 if phase == 0 else 0)
    arm_r = -arm_l
    b = bob

    if direction in ("down", "up"):
        for (x0, lift) in ((12, l_lift), (17, r_lift)):
            c.rect(1, x0, 21 + b, x0 + 2, 27 - lift)
            c.rect(2, x0, 23 + b - (1 if lift else 0), x0 + 2, 23 + b - (1 if lift else 0))  # knee
            c.rect(2, x0, 25 - lift, x0 + 2, 26 - lift)                         # shin plate
            c.rect(3, x0, 27 - lift, x0 + 2, 28 - lift)
        c.rect(1, 10, 13 + b, 21, 21 + b)            # torso
        for (x0, off) in ((8, arm_l), (22, arm_r)):
            c.rect(1, x0, 15 + b + off, x0 + 1, 20 + b + off)
            c.rect(2, x0, 18 + b + off, x0 + 1, 19 + b + off)                   # bracer
            c.rect(3, x0, 21 + b + off, x0 + 1, 21 + b + off)
        c.rect(2, 8, 13 + b, 10, 14 + b)             # shoulder pads
        c.rect(2, 21, 13 + b, 23, 14 + b)
        if direction == "down":
            c.rect(2, 13, 14 + b, 18, 16 + b)        # chest plate
            c.rect(4, 11, 13 + b, 11, 18 + b)        # harness straps
            c.rect(4, 20, 13 + b, 20, 18 + b)
            c.rect(4, 10, 19 + b, 21, 20 + b)        # belt
            c.rect(4, 11, 20 + b, 12, 21 + b)        # pouches
            c.rect(4, 19, 20 + b, 20, 21 + b)
            c.rect(2, 15, 21 + b, 16, 22 + b)        # front tabard plate
            c.rect(6, 12, 11 + b, 19, 12 + b)        # scarf
            c.ellipse(2, 15.5, 7.5 + b, 4.8, 4.6)    # helmet
            c.rect(6, 13, 10 + b, 18, 11 + b)        # face wrap
            c.rect(5, 11, 6 + b, 20, 8 + b)          # visor band
            c.px(13, 6 + b, "#7ab8b0")
            c.px(16, 7 + b, "#4e948c")
            c.px(18, 6 + b, "#7ab8b0")
            c.px(15, 11 + b, "#4e4e38")
        else:
            c.rect(6, 12, 13 + b, 19, 17 + b)        # wrapped back
            for i in range(6):                       # diagonal strap
                c.rect(4, 11 + i * 2, 18 + b - i, 12 + i * 2, 18 + b - i)
            c.rect(4, 10, 19 + b, 21, 19 + b)        # belt
            c.rect(7, 13, 18 + b, 20, 18 + b)        # knife
            c.rect(4, 11, 18 + b, 12, 18 + b)
            c.rect(2, 12, 20 + b, 14, 23 + b)        # armoured skirt plates
            c.rect(2, 17, 20 + b, 19, 23 + b)
            c.rect(6, 12, 11 + b, 19, 12 + b)
            c.ellipse(2, 15.5, 7.5 + b, 4.8, 4.6)
            c.px(15, 4 + b, "#6e6650")
            c.px(15, 6 + b, "#6e6650")
            c.px(15, 8 + b, "#6e6650")
    else:  # side, facing right
        back_off = {0: -2, 1: 0, 2: 2, 3: 0}.get(phase, 0)
        for (x0, sgn, pid_knee) in ((14, -1, 2), (15, 1, 2)):
            xo = x0 + sgn * back_off
            c.rect(1, xo, 21 + b, xo + 2, 27)
            c.rect(2, xo + 2, 23 + b, xo + 3, 23 + b)
            c.rect(2, xo + 1, 25, xo + 2, 26)
            c.rect(3, xo, 27, xo + 3, 28)
        c.rect(1, 12, 13 + b, 19, 21 + b)            # torso
        c.rect(2, 18, 14 + b, 19, 16 + b)            # chest plate edge
        c.rect(4, 11, 15 + b, 12, 20 + b)            # back pouches
        c.rect(4, 12, 19 + b, 19, 20 + b)            # belt
        c.rect(2, 11, 20 + b, 12, 23 + b)            # rear tabard plates
        c.rect(2, 18, 21 + b, 18, 22 + b)            # front tabard
        c.rect(6, 14, 11 + b, 19, 12 + b)            # scarf
        c.ellipse(2, 16, 7.5 + b, 4.7, 4.6)          # helmet
        c.rect(6, 17, 10 + b, 19, 11 + b)            # face wrap
        c.rect(5, 18, 6 + b, 21, 8 + b)              # visor
        c.px(20, 6 + b, "#7ab8b0")
        sw = {0: 2, 1: 0, 2: -2, 3: 0}.get(phase, 0)
        c.rect(2, 14, 13 + b, 16, 14 + b)            # shoulder pad
        c.rect(1, 15 + sw // 2, 15 + b, 16 + sw // 2, 20 + b)   # arm
        c.rect(2, 15 + sw // 2, 18 + b, 16 + sw // 2, 19 + b)
        c.rect(3, 15 + sw // 2, 21 + b, 16 + sw // 2, 21 + b)
    img = c.render()
    # weathering: grime specks on bone plates
    n = np.random.default_rng(direction.__len__() * 7 + frame).random((32, 32))
    img[(c.lab == 2) & (n > 0.9)] = hx("#7a6e56")
    sh = np.zeros_like(img)
    for y in range(27, 32):
        for x in range(32):
            if ((x - 15.5) / 7.5) ** 2 + ((y - 29.5) / 2.2) ** 2 <= 1:
                sh[y, x] = (10, 8, 6, 90)
    a = img[:, :, 3:4] > 0
    return np.where(a, img, sh)



def gen_player():
    rows = ["down", "up", "side"]
    sheet = np.zeros((32 * 3, 32 * 5, 4), np.uint8)
    for r, d in enumerate(rows):
        for f in range(5):
            sheet[r * 32:(r + 1) * 32, f * 32:(f + 1) * 32] = player_frame(d, f)
    Image.fromarray(sheet, "RGBA").save(os.path.join(ART, "player.png"))
    return sheet


# ---------------------------------------------------------------- flora (subtropical)
def _shadow(img, cx, cy, rx, ry, alpha=100):
    sh = np.zeros_like(img)
    H, W = img.shape[:2]
    for y in range(max(0, int(cy - ry)), min(H, int(cy + ry) + 1)):
        for x in range(W):
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1:
                sh[y, x] = (6, 8, 5, alpha)
    a = img[:, :, 3:4] > 0
    return np.where(a, img, sh)


def gen_tree(seed):
    """Broadleaf jungle giant: heavy layered canopy + lianas."""
    rng = random.Random(seed)
    W, H = 96, 112
    c = Canvas(W, H)
    c.part(1, "#2a2119", "#3b2f23", "#4f3f2e")   # trunk
    c.part(2, "#142219", "#1c2e21", "#28402c")   # canopy deep
    c.part(3, "#1f3324", "#2b4630", "#3a5a3c")   # canopy mid
    c.part(4, "#2b4630", "#3a5a3c", "#4d6e48")   # canopy top light
    c.part(5, "#1a2a1d", "#24392a", "#304a34")   # lianas
    base_y = H - 6
    for i in range(4):  # buttress roots
        rx = 48 + rng.choice([-1, 1]) * rng.randint(8, 16)
        for t in range(12):
            x = int(48 + (rx - 48) * t / 11)
            y = base_y - 6 + t // 2
            c.rect(1, x - 1, y, x + 1, y + 1)
    for y in range(40, base_y + 1):
        sway = int(2 * math.sin((y + seed * 7) / 11.0))
        wdt = 4 + (base_y - y) // 28
        c.rect(1, 48 + sway - wdt, y, 48 + sway + wdt - 1, y)
    blobs = []
    for i in range(12):
        ang = rng.uniform(0, math.tau)
        rr = rng.uniform(0, 22)
        blobs.append((48 + math.cos(ang) * rr * 1.3, 32 + math.sin(ang) * rr * 0.7, rng.uniform(10, 16)))
    for bx, by, r in blobs:
        c.ellipse(2, bx, by + 4, r, r * 0.8)
    for i in range(9):  # lianas
        tx = rng.randint(16, 80)
        top = 40 + rng.randint(-4, 4)
        if c.lab[top - 4, tx] != 2:
            continue
        for y in range(top, top + rng.randint(10, 28)):
            xx = tx + int(math.sin(y / 4.0 + i) * 0.8)
            if c.lab[y, xx] in (0, 2):
                c.lab[y, xx] = 5
    for bx, by, r in blobs:
        c.ellipse(3, bx - 1, by, r * 0.8, r * 0.6)
    for bx, by, r in blobs[:7]:
        c.ellipse(4, bx - 3, by - 3, r * 0.45, r * 0.3)
    img = c.render()
    rs = np.random.default_rng(seed)
    noise = rs.random((H, W))
    img[(c.lab == 3) & (noise > 0.8)] = hx("#213826")
    img[(c.lab == 4) & (noise > 0.85)] = hx("#2f4a33")
    img[(c.lab == 2) & (noise > 0.88)] = hx("#2b4630")
    # leaf-tip highlights
    for _ in range(40):
        x, y = rs.integers(4, W - 4), rs.integers(4, 60)
        if c.lab[y, x] in (3, 4):
            img[y, x] = hx("#587a50")
    return _shadow(img, 48, H - 6, 26, 6)


def gen_palm(seed):
    rng = random.Random(seed)
    W, H = 96, 112
    c = Canvas(W, H)
    c.part(1, "#3a2e22", "#53432f", "#6a573d")   # trunk
    c.part(2, "#1b2e1f", "#28432c", "#38593a")   # fronds
    c.part(3, "#28432c", "#38593a", "#4c6f48")   # frond highlight
    base_y = H - 6
    lean = rng.uniform(-10, 10)
    top_x, top_y = 48 + lean, 34
    pts = []
    for y in range(top_y, base_y + 1):
        t = (y - top_y) / (base_y - top_y)
        x = top_x + (48 - top_x) * (t ** 1.5)
        pts.append((x, y))
        c.rect(1, int(x) - 2, y, int(x) + 2, y)
    img_rings = [(int(x), y) for (x, y) in pts if y % 5 == 0]
    for i in range(9):
        ang = -math.pi / 2 + (i - 4) * 0.62 + rng.uniform(-0.15, 0.15)
        ln = rng.uniform(26, 38)
        for t in range(int(ln)):
            droop = (t / ln) ** 2 * 18
            x = top_x + math.cos(ang) * t * 1.1
            y = top_y + math.sin(ang) * t * 0.55 + droop
            w = max(1, int(3 * math.sin(math.pi * t / ln)) + 1)
            for k in range(-w, w + 1):
                yy = int(y + k * 0.6)
                xx = int(x)
                if 0 <= yy < H and 0 <= xx < W:
                    c.lab[yy, xx] = 3 if k < 0 else 2
    c.ellipse(2, top_x, top_y + 1, 4, 3)
    img = c.render()
    for (x, y) in img_rings:
        if c.lab[y, x] == 1:
            img[y, x - 2:x + 3] = hx("#3a2e22")
    rs = np.random.default_rng(seed)
    noise = rs.random((H, W))
    img[(c.lab == 2) & (noise > 0.75)] = hx("#1f3524")
    return _shadow(img, 48, H - 6, 20, 5)


def gen_bush(seed):
    """Dense undergrowth clump (later: hiding spot)."""
    rng = random.Random(seed)
    W, H = 56, 40
    c = Canvas(W, H)
    c.part(1, "#16251a", "#203424", "#2c4630")
    c.part(2, "#203424", "#2e4a33", "#3e6040")
    c.part(3, "#5a3a2a", "#74503a", "#8a6248")   # muted rust flowers
    blobs = [(28 + rng.uniform(-17, 17), 25 + rng.uniform(-7, 6), rng.uniform(7, 11)) for _ in range(9)]
    for bx, by, r in blobs:
        c.ellipse(1, bx, by, r, r * 0.8)
    for bx, by, r in blobs:
        c.ellipse(2, bx - 1.5, by - 2.5, r * 0.6, r * 0.4)
    if rng.random() < 0.5:
        for _ in range(3):
            bx, by, r = rng.choice(blobs)
            c.ellipse(3, bx + rng.uniform(-3, 3), by - r * 0.5, 1.2, 1.2)
    img = c.render()
    noise = np.random.default_rng(seed).random((H, W))
    img[(c.lab == 1) & (noise > 0.85)] = hx("#2c4630")
    return _shadow(img, 28, H - 4, 24, 4, 90)


def gen_leafy(seed):
    """Big-leaf plant (banana/monstera-like)."""
    rng = random.Random(seed)
    W, H = 56, 48
    c = Canvas(W, H)
    c.part(1, "#1c3020", "#2a4630", "#3b5f40")
    c.part(2, "#2a4630", "#3b5f40", "#507850")
    c.part(3, "#2a2a1c", "#3c3a26", "#4d4a31")    # stems
    for i in range(6):
        ang = -math.pi / 2 + rng.uniform(-1.3, 1.3)
        ln = rng.uniform(14, 22)
        ex = 28 + math.cos(ang) * ln
        ey = 42 + math.sin(ang) * ln * 0.9
        for t in range(int(ln * 0.6)):
            x = 28 + math.cos(ang) * t
            y = 42 + math.sin(ang) * t * 0.9
            c.lab[int(y), int(x)] = 3
        c.ellipse(1, ex, ey, 8, 4.5)
        c.ellipse(2, ex - 1, ey - 1.5, 5, 2.2)
    img = c.render()
    # midribs
    return _shadow(img, 28, H - 4, 18, 4, 80)


def gen_fern(seed):
    rng = random.Random(seed)
    c = Canvas(40, 36)
    c.part(1, "#1f3424", "#2d4a33", "#416445")
    for i in range(8):
        ang = -math.pi / 2 + rng.uniform(-1.4, 1.4)
        ln = rng.uniform(11, 17)
        for t in range(int(ln)):
            x = 20 + math.cos(ang) * t + (t * t * 0.03) * (1 if math.cos(ang) > 0 else -1)
            y = 32 + math.sin(ang) * t + t * t * 0.05
            if 0 <= int(y) < 35 and 0 <= int(x) < 39:
                c.lab[int(y), int(x)] = 1
                if t % 2 == 1 and t > 2:
                    c.lab[int(y) + 1, int(x) + (1 if math.cos(ang) > 0 else -1)] = 1
    return c.render()



def gen_rock(seed):
    rng = random.Random(seed)
    c = Canvas(32, 28)
    c.part(1, "#2c2925", "#433e37", "#5b544a")
    c.part(2, "#433e37", "#5b544a", "#6f675b")
    c.ellipse(1, 16, 17, 12 + rng.uniform(-2, 1), 8)
    c.ellipse(2, 14, 14, 7, 4)
    c.px(20, 13, "#6f675b")
    c.px(10, 19, "#2c2925")
    return c.render()


def gen_crate():
    c = Canvas(32, 32)
    c.part(1, "#2a2c2b", "#454a47", "#5a605c")
    c.part(2, "#5c4526", "#7a5d33", "#8e6d3d")
    c.rect(1, 3, 6, 28, 29)
    c.rect(2, 5, 8, 26, 10)
    c.rect(2, 5, 25, 26, 27)
    img = c.render()
    for x in range(7, 26, 4):
        img[17, x] = hx("#2a2c2b")
    return img


def gen_console():
    c = Canvas(32, 32)
    c.part(1, "#232627", "#373c3e", "#4c5254")
    c.part(2, "#151b1c", "#1f2a2b", "#2c3b3c")
    c.rect(1, 2, 10, 29, 28)
    c.rect(2, 5, 13, 26, 20)
    img = c.render()
    # dead screen with one faint amber readout
    img[16, 8:14] = hx("#6b5430")
    img[18, 8:11] = hx("#4d3e26")
    img[24, 6] = hx("#7a3b2b")
    img[24, 9] = hx("#3e4a3f")
    return img


def gen_debris(seed):
    rng = random.Random(seed)
    c = Canvas(40, 28)
    c.part(1, "#26292b", "#41474a", "#5a6164")
    c.part(2, "#3d2a20", "#4f3627", "#62432d")
    pts = [(rng.randint(4, 36), rng.randint(6, 24)) for _ in range(5)]
    for (x, y) in pts:
        c.rect(1, x - rng.randint(3, 7), y - 2, x + rng.randint(3, 7), y + rng.randint(0, 3))
    x, y = pts[0]
    c.rect(2, x - 2, y - 1, x + 2, y)
    return c.render()


def gen_lamp():
    c = Canvas(16, 16)
    c.part(1, "#1f2223", "#353a3c", "#4a5153")
    c.part(2, "#6b4a24", "#a0702f", "#c08a45")
    c.rect(1, 3, 3, 12, 12)
    c.rect(2, 5, 5, 10, 10)
    return c.render()


# ---------------------------------------------------------------- light textures
def gen_lights():
    S = 256
    y, x = np.mgrid[0:S, 0:S].astype(np.float32)
    d = np.sqrt((x - S / 2 + 0.5) ** 2 + (y - S / 2 + 0.5) ** 2) / (S / 2)
    a = np.clip(1 - d, 0, 1) ** 1.6
    # posterize for pixel-ish rings
    a = np.round(a * 24) / 24
    img = np.zeros((S, S, 4), np.uint8)
    img[..., :3] = 255
    img[..., 3] = (a * 255).astype(np.uint8)
    Image.fromarray(img, "RGBA").save(os.path.join(ART, "light_radial.png"))
    # flashlight cone: origin at left-centre, pointing right
    W, H = 320, 192
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    dx = x
    dy = y - H / 2 + 0.5
    ang = np.abs(np.arctan2(dy, np.maximum(dx, 0.01)))
    half = math.radians(24)
    ang_f = np.clip(1 - (ang / half) ** 3, 0, 1)
    dist = np.sqrt(dx ** 2 + dy ** 2) / W
    dist_f = np.clip(1 - dist, 0, 1) ** 1.2
    near = np.clip(dist * 14, 0, 1)
    a = ang_f * dist_f * near
    a = np.round(a * 24) / 24
    img = np.zeros((H, W, 4), np.uint8)
    img[..., :3] = 255
    img[..., 3] = (a * 255).astype(np.uint8)
    Image.fromarray(img, "RGBA").save(os.path.join(ART, "light_cone.png"))


# ---------------------------------------------------------------- UI
def gen_ui():
    def ring(size, r_out, r_in, col, alpha):
        img = np.zeros((size, size, 4), np.uint8)
        cc = size / 2 - 0.5
        for y in range(size):
            for x in range(size):
                d = math.hypot(x - cc, y - cc)
                if r_in <= d <= r_out:
                    img[y, x] = (*hx(col)[:3], alpha)
        return img

    base = ring(96, 46, 0, "#1a1714", 90)
    base = np.maximum(base, ring(96, 46, 43, "#8c8370", 160))
    Image.fromarray(base, "RGBA").save(os.path.join(ART, "ui_stick_base.png"))
    knob = ring(40, 19, 0, "#6e6656", 200)
    knob = np.maximum(knob, ring(40, 19, 16, "#a39a84", 230))
    Image.fromarray(knob, "RGBA").save(os.path.join(ART, "ui_stick_knob.png"))

    def button(icon_fn, name):
        img = ring(56, 27, 0, "#1a1714", 150)
        img = np.maximum(img, ring(56, 27, 25, "#8c8370", 190))
        icon_fn(img)
        Image.fromarray(img, "RGBA").save(os.path.join(ART, name))

    def lamp_icon(img):
        col = (*hx("#c9bd9f")[:3], 255)
        img[24:33, 15:27] = col           # body
        img[21:36, 27:31] = col           # head
        for i in range(4):                # beam
            img[22 - i * 2:24 - i * 2, 33 + i * 2:35 + i * 2] = (*hx("#d6b56c")[:3], 220)
            img[28:30, 33 + i * 2:36 + i * 2] = (*hx("#d6b56c")[:3], 220)
            img[33 + i * 2:35 + i * 2, 33 + i * 2:35 + i * 2] = (*hx("#d6b56c")[:3], 220)

    def moon_icon(img):
        col = (*hx("#c9bd9f")[:3], 255)
        for y in range(56):
            for x in range(56):
                if math.hypot(x - 27.5, y - 27.5) <= 12 and math.hypot(x - 33, y - 23) > 10:
                    img[y, x] = col

    def hand_icon(img):
        col = (*hx("#c9bd9f")[:3], 255)
        img[27:38, 19:35] = col                  # palm
        for i, (x, top) in enumerate([(19, 22), (23, 18), (27, 17), (31, 19)]):
            img[top:28, x:x + 3] = col           # fingers
        img[30:35, 15:19] = col                  # thumb
        img[38:41, 21:33] = col                  # wrist

    button(lamp_icon, "ui_btn_lamp.png")
    button(moon_icon, "ui_btn_cycle.png")
    button(hand_icon, "ui_btn_action.png")

    def axe_icon(img):
        col = (*hx("#c9bd9f")[:3], 255)
        wood = (*hx("#8f7249")[:3], 255)
        for i in range(22):                      # handle, diagonal
            x, y = 17 + i, 39 - i
            img[y:y + 3, x:x + 3] = wood
        img[14:26, 30:36] = col                  # blade
        img[12:28, 36:40] = col
        img[13:27, 40:42] = col
    button(axe_icon, "ui_btn_axe.png")


def gen_leaf_pile(w=30, h=20, seed=11):
    """Mound of fallen leaves the player hides under (1:1 world px)."""
    rng = random.Random(seed)
    img = np.zeros((h, w, 4), np.uint8)
    cols = ["#2f3a22", "#3c4a2a", "#4d5a30", "#5e5a32", "#6b5530", "#4a3a24", "#55632f"]
    cx, cy = w / 2, h - 5
    for i in range(70):
        x = cx + rng.uniform(-1, 1) * (w / 2 - 4)
        top = cy - (h - 9) * math.sqrt(max(0.0, 1 - ((x - cx) / (w / 2 - 2)) ** 2))
        y = rng.uniform(top, cy + 1) if i < 55 else rng.uniform(top, top + 3)
        ang = rng.uniform(0, math.pi)
        ln, wd = rng.uniform(2.5, 4.5), rng.uniform(1.0, 1.8)
        col = np.array(hx(rng.choice(cols))[:3])
        shade = 0.75 + 0.45 * (1 - (y / h))
        for yy in range(int(y - 5), int(y + 6)):
            for xx in range(int(x - 5), int(x + 6)):
                if 0 <= xx < w and 0 <= yy < h:
                    dx, dy = xx - x, yy - y
                    u = dx * math.cos(ang) + dy * math.sin(ang)
                    v = -dx * math.sin(ang) + dy * math.cos(ang)
                    if (u / ln) ** 2 + (v / wd) ** 2 <= 1:
                        c = col * shade * (1.12 if v < 0 else 0.85)
                        img[yy, xx, :3] = np.clip(c, 0, 255)
                        img[yy, xx, 3] = 255
    a = img[:, :, 3] > 0
    edge = np.zeros_like(a)
    edge[1:, :] |= a[:-1, :] & ~a[1:, :]
    edge[:, 1:] |= a[:, :-1] & ~a[:, 1:]
    edge[:, :-1] |= a[:, 1:] & ~a[:, :-1]
    img[edge] = (16, 14, 10, 255)
    return img


def gen_barricade(w, h=18, seed=3):
    """Scrap plates + crossbars, welded over a hull opening (drawn 1:1 world px)."""
    rng = random.Random(seed)
    img = np.zeros((h, w, 4), np.uint8)
    plates = ["#4a4d48", "#5a5c54", "#6b5a3e", "#3f4441"]
    x = 0
    while x < w:
        pw = rng.randint(7, 12)
        col = np.array(hx(rng.choice(plates))[:3])
        y0 = rng.randint(0, 3)
        y1 = h - rng.randint(0, 2)
        img[y0:y1, x:x + pw, :3] = col
        img[y0:y1, x:x + pw, 3] = 255
        img[y0, x:x + pw, :3] = np.minimum(col + 28, 255)
        img[y1 - 1, x:x + pw, :3] = col * 0.55
        img[y0:y1, min(x + pw - 1, w - 1), :3] = col * 0.5
        for ry in (y0 + 2, y1 - 3):
            if x + 2 < w:
                img[ry, x + 2, :3] = hx("#2a2a26")[:3]
        if rng.random() < 0.5:              # rust streak
            rx = x + rng.randint(2, max(2, pw - 3))
            if rx < w:
                img[y0 + 3:y1 - 2, rx, :3] = hx("#6e4a2c")[:3]
        x += pw - 1
    for (yy, col) in ((5, "#7a6a4a"), (h - 7, "#7a6a4a")):    # crossbars
        img[yy:yy + 2, :, :3] = hx(col)[:3]
        img[yy:yy + 2, :, 3] = 255
        img[yy + 2, :, :3] = hx("#2a2622")[:3]
        img[yy + 2, :, 3] = 255
    for xx in range(3, w - 2, 9):                              # welds
        img[5, xx, :3] = hx("#b89a5c")[:3]
    return img


# ================================================================ MAP
TILE = 32
MW, MH = 64, 40  # tiles
PW, PH = MW * TILE, MH * TILE
T = 8  # wall thickness

# Small scout ship, crew of 4 barely fits. Rooms = floor rects (outer bounds).
MAIN = (926, 564, 1094, 716)
COCKPIT = (1094, 572, 1210, 708)
REAR = (846, 572, 926, 708)
ROOMS = (REAR, MAIN, COCKPIT)
HATCH = (976, 1008)    # bottom wall gap (main hatch)
BREACH = (944, 968)    # top wall gap (hull breach)

# Trails through the jungle: polylines starting at the hatch / breach.
TRAILS = [
    [(992, 700), (980, 780), (930, 860), (900, 960), (960, 1060), (1080, 1140), (1180, 1260)],
    [(992, 760), (1120, 800), (1260, 780), (1400, 840), (1540, 820), (1700, 900)],
    [(956, 580), (930, 500), (860, 420), (760, 380), (620, 300), (520, 180)],
    [(900, 900), (760, 920), (600, 860), (440, 900), (300, 820)],
]
CLEARING = (1010, 640, 150)  # cx, cy, radius around ship


_LAYOUT = None


def ship_layout():
    global _LAYOUT
    if _LAYOUT is None:
        from ship import hull_layout
        _LAYOUT = hull_layout(PW, PH)
    return _LAYOUT


def wall_rects():
    from ship import band_rects, INTERIOR_SOLIDS
    return band_rects(ship_layout()[1]) + list(INTERIOR_SOLIDS)


def inside_wreck(x, y, pad=0):
    for (a, b, c_, d) in ROOMS:
        if a - pad <= x < c_ + pad and b - pad <= y < d + pad:
            return True
    return False


def seg_dist(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / float(dx * dx + dy * dy)))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def trail_dist(x, y):
    best = 1e9
    for tr in TRAILS:
        for (a, b) in zip(tr, tr[1:]):
            best = min(best, seg_dist(x, y, a[0], a[1], b[0], b[1]))
    return best


def trail_field(w, h):
    """Distance-to-trail field at 1/4 resolution, upscaled."""
    s = 4
    hw, hh = w // s, h // s
    yy, xx = np.mgrid[0:hh, 0:hw].astype(np.float32) * s
    d = np.full((hh, hw), 1e9, np.float32)
    for tr in TRAILS:
        for (a, b) in zip(tr, tr[1:]):
            ax, ay, bx, by = a[0], a[1], b[0], b[1]
            dx, dy = bx - ax, by - ay
            t = np.clip(((xx - ax) * dx + (yy - ay) * dy) / float(dx * dx + dy * dy), 0, 1)
            d = np.minimum(d, np.hypot(xx - (ax + t * dx), yy - (ay + t * dy)))
    img = Image.fromarray(d).resize((w, h), Image.BILINEAR)
    return np.asarray(img, np.float32)


MOSS = [hx(c) for c in ["#152019", "#1b291f", "#223326", "#2a3e2d", "#344a35"]]
LITTER = [hx(c) for c in ["#1f1d14", "#2a2719", "#36321f", "#423c26"]]
PATH = [hx(c) for c in ["#1e1a14", "#28221a", "#332b20", "#3d3426"]]


def gen_ground(walls):
    h, w = PH, PW
    n1 = fbm(w, h, 11, cells=(96, 32, 8), weights=(0.45, 0.35, 0.2))
    n2 = fbm(w, h, 23, cells=(64, 24, 6), weights=(0.45, 0.35, 0.2))
    th = np.tile(BAYER4, (h // 4 + 1, w // 4 + 1))[:h, :w]
    yy, xx = np.mgrid[0:h, 0:w]
    # --- terrain height: rolling hummocks + hollows, flattened under the ship
    hgt = fbm(w, h, 51, cells=(220, 90, 34), weights=(0.5, 0.33, 0.17))
    cx, cy, cr = CLEARING
    flat = np.clip((np.sqrt(((xx - cx) / 1.3) ** 2 + (yy - cy) ** 2) - cr * 0.6) / 120.0, 0, 1)
    hgt = 0.5 + (hgt - 0.5) * flat
    # hillshade, light from top-left
    gx = np.zeros_like(hgt)
    gy = np.zeros_like(hgt)
    gx[:, 2:-2] = hgt[:, 4:] - hgt[:, :-4]
    gy[2:-2, :] = hgt[4:, :] - hgt[:-4, :]
    shade = np.clip(-(gx * 0.8 + gy * 1.0) * 45.0, -1, 1)
    self_v = np.clip(0.45 + (n1 - 0.5) * 0.45 + shade * 0.6 + (hgt - 0.5) * 0.6, 0, 1)
    moss = np.array(MOSS, np.uint8)[dither_ramp(self_v, MOSS)]
    litter = np.array(LITTER, np.uint8)[dither_ramp(self_v, LITTER)]
    is_litter = (n2 + (th - 0.5) * 0.15) > 0.58
    img = np.where(is_litter[..., None], litter, moss)

    td = trail_field(w, h)
    wob = (n2 - 0.5) * 14
    path_m = (td + wob + (th - 0.5) * 4) < 15
    pathc = np.array(PATH, np.uint8)[dither_ramp(np.clip(self_v * 1.1 - 0.05, 0, 1), PATH)]
    img = np.where(path_m[..., None], pathc, img)
    # --- puddles in the hollows (dark water, pale rim, a muted sky glint)
    low = (hgt + (th - 0.5) * 0.01) < 0.255
    rim = low & ~((np.roll(low, 1, 0) & np.roll(low, -1, 0) & np.roll(low, 1, 1) & np.roll(low, -1, 1)))
    water = np.array([hx("#0e1412"), hx("#131b18"), hx("#1a2420")], np.uint8)[dither_ramp(np.clip((0.3 - hgt) * 12, 0, 1)[..., ] * 0 + n2, [0, 1, 2])]
    img = np.where(low[..., None], water, img)
    shallow = ((hgt + (th - 0.5) * 0.01) < 0.275) & ~low
    img[shallow] = hx("#1d211a")
    img[rim] = hx("#2c2a1e")
    glint = low & ((xx + yy * 2) % 23 == 0) & (n1 > 0.55)
    img[glint] = hx("#3a4a46")
    # --- rock ledges on steep crests
    ledge = (hgt > 0.64) & (shade < -0.3) & ((n2 + (th - 0.5) * 0.2) > 0.45)
    img[ledge] = hx("#2a2722")
    ledge_hi = (hgt > 0.64) & (shade > 0.35) & ((n2 + (th - 0.5) * 0.2) > 0.45)
    img[ledge_hi] = hx("#4a463c")
    # --- surface roots snaking over the ground
    rrng = random.Random(17)
    for _ in range(140):
        x, y = rrng.uniform(0, w), rrng.uniform(0, h)
        ang = rrng.uniform(0, math.tau)
        for t in range(rrng.randint(20, 70)):
            ang += rrng.uniform(-0.25, 0.25)
            x += math.cos(ang)
            y += math.sin(ang) * 0.8
            ix, iy = int(x), int(y)
            if 1 <= ix < w - 1 and 1 <= iy < h - 2 and not low[iy, ix]:
                img[iy, ix] = hx("#3b2f23")
                img[iy + 1, ix] = hx("#1a140f")
                if t % 9 == 0:
                    img[iy - 1, ix] = hx("#54432f")
    rng = random.Random(5)
    # leaf litter + sprouts everywhere (dense)
    leaf_cols = [hx("#3d4a2c"), hx("#4a4a2c"), hx("#2f4430"), hx("#54482f")]
    for _ in range(9000):
        x, y = rng.randrange(2, w - 4), rng.randrange(2, h - 4)
        if inside_wreck(x, y, 2) or low[y, x] or low[y + 2, x + 2]:
            continue
        k = rng.random()
        if k < 0.55:   # fallen leaf
            col = rng.choice(leaf_cols)
            img[y, x:x + 3] = col
            img[y + 1, x + 1] = col
            img[y + 1, x + 2] = hx("#141a12")
        elif k < 0.9:  # sprout / grass blade
            col = hx("#3a5a3c") if rng.random() < 0.7 else hx("#2c4630")
            img[y, x] = col
            img[y + 1, x] = col
            img[y + 1, x + 1] = col
            img[y + 2, x] = hx("#121a13")
        else:          # pebble / root
            img[y, x:x + 4] = hx("#3a2f22")
            img[y + 1, x + 1:x + 4] = hx("#1a1510")

    # ---- ship floor (old, overgrown) – follows the hull contour
    hull_m, band_m, floor_m = ship_layout()
    metal = np.array(METAL, np.uint8)
    region_any = floor_m
    v = np.clip(0.5 + (n1 - 0.5) * 0.7, 0, 1)
    fl = metal[dither_ramp(v, METAL)]
    img = np.where(floor_m[..., None], fl, img)
    img[floor_m & (((xx - 846) % 16 == 0) | ((yy - 640) % 16 == 0))] = METAL[0]
    img[floor_m & (((xx - 846) % 16 == 1) | ((yy - 640) % 16 == 1))] = METAL[3]
    rust_v = fbm(w, h, 77, cells=(48, 16, 6))
    rust_m = region_any & ((rust_v + (th - 0.5) * 0.12) > 0.64)
    img = np.where(rust_m[..., None], np.array(RUST, np.uint8)[dither_ramp(np.clip((rust_v - 0.6) * 4, 0, 1), RUST)], img)
    for (cx_, cy_, r) in [(992, 706, 34), (956, 574, 26), (870, 640, 18)]:
        m = region_any & (((xx - cx_) ** 2 + (yy - cy_) ** 2) < (r + n2 * 22 + (th - 0.5) * 10) ** 2)
        img = np.where(m[..., None], moss, img)
    # ---- curved hull wall: bevelled band (outer dark, inner light), conduit along it
    from ship import hull_profile
    prof = hull_profile(xx.astype(np.float32))
    edge = prof - np.abs(yy - 640)                 # distance inside the hull edge
    wall_col = np.array(WALL, np.uint8)
    widx = np.clip(np.round(edge / 1.4), 0, 4).astype(int)
    img = np.where(band_m[..., None], wall_col[widx], img)
    img[band_m & (np.abs(edge - 2.5) < 0.5)] = hx("#5c686a")    # conduit
    img[band_m & (np.abs(edge - 2.5) < 0.5) & (xx % 10 == 0)] = WALL[1]
    # bulkheads (vertical)
    bulk = band_m & (edge > 6)
    img[bulk] = WALL[2]
    img[bulk & ((xx == 926) | (xx == 1094))] = WALL[4]
    img[bulk & ((xx == 929) | (xx == 1097))] = WALL[0]
    # inner shadow on the floor next to walls
    sh = floor_m & (np.roll(band_m, 1, 0) | np.roll(band_m, -1, 0) | np.roll(band_m, 2, 0))
    img[sh] = (img[sh].astype(np.int32) * 0.7).astype(np.uint8)
    # hatch threshold (faded hazard stripes)
    for x in range(976, 1008, 6):
        img[710:713, x:x + 3] = hx("#6a5a35")
    return img


def vine_overlay(walls, ground):
    """Walls + creeping vines / moss on top of hull (never shadowed)."""
    band_m = ship_layout()[1]
    ov = np.zeros_like(ground)
    ov[band_m] = ground[band_m]
    walls = [r for r in walls]
    rng = random.Random(31)
    vine = [hx("#1c3020"), hx("#2a4630"), hx("#3b5f40")]
    for _ in range(26):
        a, b, c_, d = rng.choice(walls)
        x, y = rng.randint(a, c_ - 1), rng.randint(b, d - 1)
        for step in range(rng.randint(12, 40)):
            x += rng.choice([-1, 0, 1, 1])
            y += rng.choice([-1, 0, 1])
            if 0 <= x < PW - 1 and 0 <= y < PH - 1:
                ov[y, x] = vine[1]
                if rng.random() < 0.35:
                    ov[y, x + 1] = vine[2]
                    if y + 1 < PH:
                        ov[y + 1, x] = vine[0]
    return ov


def scatter_objects(walls, rng):
    objs = []
    occ = []  # (x, y, r) for colliding things

    def clear_of(x, y, r, lst):
        for (ox, oy, orr) in lst:
            if (ox - x) ** 2 + (oy - y) ** 2 < (r + orr) ** 2:
                return False
        return True

    cx, cy, cr = CLEARING

    def in_clearing(x, y, extra=0):
        return (x - cx) ** 2 / 1.6 + (y - cy) ** 2 < (cr + extra) ** 2 / 1.6

    big = [("tree", 4), ("palm", 3), ("fig", 2), ("stilt", 2), ("treefern", 3), ("bamboo", 1), ("x_titan", 1)]
    big_keys = [k for k, w in big for _ in range(w)]
    for _ in range(9000):
        x, y = rng.uniform(16, PW - 16), rng.uniform(40, PH - 6)
        if in_clearing(x, y) or inside_wreck(x, y, 40) or trail_dist(x, y) < 38:
            continue
        if clear_of(x, y, 24, occ):
            objs.append((rng.choice(big_keys), rng.randrange(3), int(x), int(y)))
            occ.append((x, y, 24))
    for (x, y, k) in [(860, 520, "palm"), (1190, 560, "treefern"), (1160, 770, "palm"), (840, 760, "fig")]:
        objs.append((k, rng.randrange(3), x, y))
    # mid-size solids
    for k, n in (("boulder", 60), ("log", 40), ("stump", 50)):
        for _ in range(n * 10):
            if n <= 0:
                break
            x, y = rng.uniform(40, PW - 40), rng.uniform(40, PH - 10)
            if in_clearing(x, y, 30) or inside_wreck(x, y, 40) or trail_dist(x, y) < 42:
                continue
            if clear_of(x, y, 30, occ):
                objs.append((k, rng.randrange(3), int(x), int(y)))
                occ.append((x, y, 26))
                n -= 1
    soft = []
    under = [("bush", 6, 20), ("leafy", 4, 18), ("fern", 7, 14), ("elephant", 4, 20), ("heliconia", 3, 14),
             ("bromeliad", 3, 10), ("pitcher", 2, 12), ("fungus", 2, 14), ("horsetail", 3, 10), ("orchid", 3, 16),
             ("grass", 5, 14), ("pods", 2, 14), ("spores", 2, 10), ("splitleaf", 4, 18), ("creeper", 4, 18),
             ("x_heliconia", 1, 14), ("x_bromelie", 1, 10), ("x_busch", 2, 18), ("x_kapsel", 1, 14), ("x_schlund", 1, 12),
             ("x_nebel", 1, 16), ("x_knolle", 1, 12), ("x_tentakel", 1, 16), ("x_koralle", 1, 14)]
    under_keys = [(k, r) for k, w, r in under for _ in range(w)]
    for _ in range(16000):
        k, r = rng.choice(under_keys)
        x, y = rng.uniform(10, PW - 10), rng.uniform(20, PH - 4)
        if inside_wreck(x, y, 18) or trail_dist(x, y) < r + 4:
            continue
        if in_clearing(x, y, -40) and rng.random() < 0.85:
            continue
        if clear_of(x, y, r, soft) and clear_of(x, y, 8, occ):
            objs.append((k, rng.randrange(3), int(x), int(y)))
            soft.append((x, y, r))
    # lianas hanging next to big trees
    for (x, y, _) in occ[:: 7]:
        objs.append(("liana", rng.randrange(3), int(x + rng.choice([-26, 26])), int(y - 30)))
    # ferns + leafy growing in the hull breach / around hatch
    for (x, y, k) in [(1012, 722, "fern"), (962, 728, "leafy"), (1230, 690, "elephant"), (1226, 600, "bush"), (1030, 726, "grass"), (900, 724, "creeper")]:
        objs.append((k, rng.randrange(3), x, y))
    # rocks + old debris in the clearing
    for (x, y) in [(1100, 760), (890, 548), (1220, 650)]:
        objs.append(("boulder", rng.randrange(3), x, y))
    for (x, y) in [(860, 700), (1150, 540)]:
        objs.append(("debris", rng.randrange(3), x, y))
    # interior props – cramped
    # interior furniture comes from the paint-over (ship_interior.png + INTERIOR_SOLIDS)
    return objs


def write_map_data(walls, objs, lamps, spawn):
    lines = [
        "# AUTO-GENERATED by tools/gen_art.py – do not edit by hand.",
        "extends RefCounted",
        "",
        "const MAP_SIZE := Vector2(%d, %d)" % (PW, PH),
        "const SPAWN := Vector2(%d, %d)" % spawn,
        "## Ship bounds (for 'inside' checks)",
        "const SHIP_RECT := Rect2(%d, %d, %d, %d)" % (REAR[0], MAIN[1], COCKPIT[2] - REAR[0], MAIN[3] - MAIN[1]),
        "",
        "## Ship walls: Rect2(x, y, w, h) – collision + light occluders",
        "const WALLS := [",
    ]
    from ship import INTERIOR_SOLIDS
    furn = [tuple(r) for r in INTERIOR_SOLIDS]
    for (a, b, c_, d) in walls:
        if tuple((a, b, c_, d)) in furn:
            continue
        lines.append("\tRect2(%d, %d, %d, %d)," % (a, b, c_ - a, d - b))
    lines += ["]", "", "## Interior furniture: collision only, no light occluder", "const FURNITURE := ["]
    for (a, b, c_, d) in furn:
        lines.append("\tRect2(%d, %d, %d, %d)," % (a, b, c_ - a, d - b))
    lines += ["]", "", "## Areas: [name, Rect2]", "const AREAS := ["]
    lines.append('\t["Hauptraum", Rect2(932, 576, 160, 128)],')
    lines.append('\t["Cockpit", Rect2(1100, 590, 100, 100)],')
    lines.append('\t["Lager", Rect2(856, 590, 68, 100)],')
    lines += ["]", "", "## Props: [type, variant, x, y] (x,y = base position)", "const OBJECTS := ["]
    objs = sorted(objs, key=lambda o: o[3])
    for (t, v, x, y) in objs:
        lines.append('\t["%s", %d, %d, %d],' % (t, v, x, y))
    lines += ["]", "", "## Flora species: key -> [frame_w, frame_h, base_pad, collider (radius | Vector2 | null)]", "const FLORA := {"]
    from flora import SPECIES, XENO
    for (key, name, fn, (fw, fh), pad, col) in SPECIES + XENO:
        if col is None:
            cs = "null"
        elif isinstance(col, tuple):
            cs = "Vector2(%g, %g)" % col
        else:
            cs = "%.1f" % col
        lines.append('\t"%s": [%d, %d, %d, %s],' % (key, fw, fh, pad, cs))
    lines += ["}", "", "## Emergency lamps: [x, y, flicker]", "const LAMPS := ["]
    for (x, y, f) in lamps:
        lines.append("\t[%d, %d, %s]," % (x, y, "true" if f else "false"))
    lines += ["]", ""]
    with open(os.path.join(ROOT, "scripts", "map_data.gd"), "w") as fh:
        fh.write("\n".join(lines))


def save(arr, name):
    Image.fromarray(arr.astype(np.uint8), "RGBA").save(os.path.join(ART, name))


def strip(fn, n, w, h, seed0):
    out = np.zeros((h, w * n, 4), np.uint8)
    for i in range(n):
        out[:, i * w:(i + 1) * w] = fn(seed0 + i * 13)
    return out


def main():
    os.makedirs(os.path.join(ROOT, "scripts"), exist_ok=True)
    sheet = gen_player()
    from flora import SPECIES
    from import_flora import import_all
    if not import_all(ART, save):
        for i, (key, name, fn, (fw, fh), pad, col) in enumerate(SPECIES):
            save(strip(fn, 3, fw, fh, 1000 + i * 31), "flora_%s.png" % key)
    from ship import gen_roof, gen_interior
    roof, roof_pos = gen_roof()
    save(roof, "ship_roof.png")
    interior, _ = gen_interior(os.path.join(ROOT, "art_src", "ship_interior_ref.jpg"))
    save(interior, "ship_interior.png")
    # player: M87's painted sheet (falls back to the procedural HD hunter)
    ref = os.path.join(ROOT, "art_src", "jaeger_sheet_ref.jpg")
    if os.path.exists(ref):
        from import_sheet import build
        build(ref, os.path.join(ART, "player.png"))
    else:
        from hunter_hd import gen_player_hd
        save(gen_player_hd(), "player.png")
    aref = os.path.join(ROOT, "art_src", "dornlaeufer_ref.jpg")
    if os.path.exists(aref):
        from import_sheet import build_alien
        build_alien(aref, os.path.join(ART, "dornlaeufer.png"))
    else:
        from alien_hd import gen_dornlaeufer
        save(gen_dornlaeufer(), "dornlaeufer.png")
    from alien_glow import build as build_alien_glow
    build_alien_glow(os.path.join(ART, "dornlaeufer.png"), os.path.join(ART, "dornlaeufer_glow.png"))
    save(strip(gen_rock, 2, 32, 28, 400), "rocks.png")
    save(strip(gen_debris, 3, 40, 28, 500), "debris.png")
    save(gen_crate(), "crate.png")
    save(gen_console(), "console.png")
    save(gen_lamp(), "lamp.png")
    gen_lights()
    gen_ui()
    save(gen_barricade(36), "barricade_hatch.png")
    save(gen_leaf_pile(), "leaf_pile.png")
    iref = os.path.join(ROOT, "art_src", "items_ref.jpg")
    if os.path.exists(iref):
        from import_items import build as build_items
        build_items(iref, os.path.join(ART, "items.png"))
    from glow import gen_all
    gen_all(ART)
    # hurt vignette: blurred dark red screen edge (stretched over the viewport)
    yy, xx = np.mgrid[0:180, 0:320]
    dx = np.abs(xx - 159.5) / 159.5
    dy = np.abs(yy - 89.5) / 89.5
    e = np.clip((np.maximum(dx ** 1.6 + dy ** 2.2 * 0.6, np.maximum(dx, dy) ** 6) - 0.35) / 0.65, 0, 1) ** 1.4
    vig = np.zeros((180, 320, 4), np.uint8)
    vig[..., 0], vig[..., 1], vig[..., 2] = 96, 8, 10
    vig[..., 3] = (e * 235).astype(np.uint8)
    save(vig, "ui_hurt_vignette.png")
    from robot import gen_robot
    save(gen_robot(), "robot.png")
    save(gen_barricade(68, seed=7), "barricade_breach.png")

    walls = wall_rects()
    ground = gen_ground(walls)
    Image.fromarray(ground.astype(np.uint8), "RGBA").convert("RGB").save(os.path.join(ART, "ground.png"))
    save(vine_overlay(walls, ground), "walls.png")
    objs = scatter_objects(walls, random.Random(42))
    lamps = [(1079, 582, False), (900, 586, True), (862, 622, False), (1090, 700, True)]
    write_map_data(walls, objs, lamps, (1000, 650))
    icon = Image.open(os.path.join(ART, "player.png")).crop((0, 0, 128, 128))
    bg = Image.new("RGBA", (128, 128), (21, 18, 15, 255))
    bg.alpha_composite(icon)
    bg.save(os.path.join(ROOT, "icon.png"))
    print("objects:", len(objs))


if __name__ == "__main__":
    main()
