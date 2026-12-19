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
    """32x32 survivor in a worn ochre EVA suit. direction: down|up|side(right)."""
    c = Canvas(32, 32)
    c.part(1, "#4a3e28", "#7d6a43", "#9c8758")   # suit
    c.part(2, "#2a2620", "#3d3830", "#524b40")   # boots / gloves
    c.part(3, "#5e5c55", "#87857a", "#a8a597")   # helmet shell
    c.part(4, "#172126", "#24343b", "#3d5560")   # visor
    c.part(5, "#2f3233", "#474b4c", "#5f6465")   # backpack / tanks
    c.part(6, "#3a3122", "#54472f", "#665739")   # belt / straps
    c.part(7, "#6b3d2a", "#7f4a33", "#93583c")   # faded red shoulder patch

    walking = frame > 0
    phase = (frame - 1) % 4 if walking else -1
    bob = 1 if phase in (0, 2) else 0
    # legs: phase 0 -> left forward, 2 -> right forward
    l_lift = 2 if phase == 0 else 0
    r_lift = 2 if phase == 2 else 0
    arm_l = -1 if phase == 2 else (1 if phase == 0 else 0)
    arm_r = -arm_l

    if direction in ("down", "up"):
        c.rect(1, 12, 21 + bob, 14, 27 - l_lift)
        c.rect(2, 12, 27 - l_lift, 14, 28 - l_lift)
        c.rect(1, 17, 21 + bob, 19, 27 - r_lift)
        c.rect(2, 17, 27 - r_lift, 19, 28 - r_lift)
        c.rect(1, 10, 13 + bob, 21, 22 + bob)  # torso
        c.rect(6, 10, 21 + bob, 21, 21 + bob)  # belt
        c.rect(1, 8, 14 + bob + arm_l, 9, 20 + bob + arm_l)
        c.rect(2, 8, 21 + bob + arm_l, 9, 21 + bob + arm_l)
        c.rect(1, 22, 14 + bob + arm_r, 23, 20 + bob + arm_r)
        c.rect(2, 22, 21 + bob + arm_r, 23, 21 + bob + arm_r)
        if direction == "up":
            c.rect(5, 11, 13 + bob, 20, 20 + bob)  # backpack
            c.rect(5, 12, 12 + bob, 14, 12 + bob)
            c.rect(5, 17, 12 + bob, 19, 12 + bob)
            c.ellipse(3, 15.5, 8.5 + bob, 5.6, 5.4)
            c.rect(6, 15, 14 + bob, 16, 19 + bob)
        else:
            c.rect(6, 12, 14 + bob, 12, 20 + bob)  # straps
            c.rect(6, 19, 14 + bob, 19, 20 + bob)
            c.rect(7, 10, 14 + bob, 10, 15 + bob)
            c.ellipse(3, 15.5, 8.5 + bob, 5.6, 5.4)
            c.ellipse(4, 15.5, 9.5 + bob, 3.8, 2.6)
            c.px(13, 8 + bob, "#6d8790")
            c.px(14, 8 + bob, "#56707a")
            c.px(18, 11 + bob, "#3d5560")
            # chest light (off – muted amber)
            c.px(15, 16 + bob, "#8a6a3a")
            c.px(16, 16 + bob, "#8a6a3a")
    else:  # side, facing right
        # back leg then front leg
        back_off = {0: -2, 1: 0, 2: 2, 3: 0}.get(phase, 0)
        c.rect(1, 14 - back_off, 21 + bob, 16 - back_off, 27)
        c.rect(2, 14 - back_off, 27, 17 - back_off, 28)
        c.rect(1, 15 + back_off, 21 + bob, 17 + back_off, 27)
        c.rect(2, 15 + back_off, 27, 18 + back_off, 28)
        c.rect(5, 10, 13 + bob, 12, 21 + bob)  # backpack
        c.rect(1, 13, 13 + bob, 19, 22 + bob)  # torso
        c.rect(6, 13, 21 + bob, 19, 21 + bob)
        c.ellipse(3, 16, 8.5 + bob, 5.4, 5.4)
        c.rect(4, 18, 7 + bob, 21, 11 + bob)  # visor
        c.px(19, 7 + bob, "#6d8790")
        c.px(18, 8 + bob, "#56707a")
        sw = {0: 2, 1: 0, 2: -2, 3: 0}.get(phase, 0)
        c.rect(1, 15 + sw // 2, 14 + bob, 17 + sw // 2, 20 + bob)  # arm
        c.rect(2, 15 + sw // 2, 21 + bob, 17 + sw // 2, 21 + bob)
        c.rect(7, 15, 14 + bob, 16, 14 + bob)
    img = c.render()
    # soft ground shadow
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


# ---------------------------------------------------------------- flora
def gen_tree(seed):
    rng = random.Random(seed)
    W, H = 80, 104
    c = Canvas(W, H)
    c.part(1, "#2a1f20", "#3d2e2c", "#54403a")   # trunk
    c.part(2, "#1d2b24", "#2b3d32", "#3d5242")   # canopy dark layer
    c.part(3, "#2b3d32", "#3a5040", "#4f664f")   # canopy light layer
    c.part(4, "#5e5236", "#7a6a45", "#958257")   # seed pods
    c.part(5, "#22302a", "#2e3f35", "#3c4f42")   # tendrils
    # roots + trunk (twisted)
    base_y = H - 6
    for i in range(3):
        rx = 40 + rng.randint(-10, 10)
        for t in range(10):
            x = int(40 + (rx - 40) * t / 9)
            y = base_y - 2 + t // 4
            c.rect(1, x - 1, y, x + 1, y + 1)
    for y in range(36, base_y + 1):
        sway = int(3 * math.sin((y + seed * 7) / 9.0))
        wdt = 4 + (base_y - y) // 30
        c.rect(1, 40 + sway - wdt, y, 40 + sway + wdt - 1, y)
    # canopy: overlapping blobs, drooping
    blobs = []
    for i in range(9):
        ang = rng.uniform(0, math.tau)
        rr = rng.uniform(4, 18)
        bx = 40 + math.cos(ang) * rr * 1.4
        by = 30 + math.sin(ang) * rr * 0.8
        rad = rng.uniform(10, 15)
        blobs.append((bx, by, rad))
    for bx, by, rad in blobs:
        c.ellipse(2, bx, by + 3, rad, rad * 0.8)
    # tendrils hanging from canopy rim
    for i in range(7):
        tx = rng.randint(14, 66)
        top = 36 + rng.randint(-3, 3)
        ln = rng.randint(6, 16)
        for y in range(top, top + ln):
            if c.lab[top - 4, tx] == 2:
                c.lab[y, tx] = 5 if c.lab[y, tx] in (0, 2) else c.lab[y, tx]
    for bx, by, rad in blobs:
        c.ellipse(3, bx - 2, by - 1, rad * 0.75, rad * 0.55)
    for i in range(rng.randint(3, 6)):
        bx, by, rad = rng.choice(blobs)
        c.ellipse(4, bx + rng.uniform(-6, 6), by + rad * 0.55, 1.6, 2.2)
    img = c.render()
    # dither speckle on canopy light layer for texture
    rs = np.random.default_rng(seed)
    noise = rs.random((H, W))
    m = (c.lab == 3) & (noise > 0.82)
    img[m] = hx("#2e4236")
    m = (c.lab == 2) & (noise > 0.9)
    img[m] = hx("#40564a")
    # ground shadow
    sh = np.zeros_like(img)
    for y in range(H - 12, H):
        for x in range(W):
            if ((x - 40) / 22) ** 2 + ((y - (H - 6)) / 5) ** 2 <= 1:
                sh[y, x] = (8, 8, 6, 100)
    a = img[:, :, 3:4] > 0
    return np.where(a, img, sh)


def gen_bush(seed):
    rng = random.Random(seed)
    W, H = 48, 36
    c = Canvas(W, H)
    c.part(1, "#2a2230", "#3b3042", "#4d4054")
    c.part(2, "#3b3042", "#4c3f52", "#5e4f63")
    c.part(3, "#4a4030", "#665838", "#7d6c47")
    blobs = [(24 + rng.uniform(-14, 14), 22 + rng.uniform(-6, 5), rng.uniform(6, 10)) for _ in range(7)]
    for bx, by, r in blobs:
        c.ellipse(1, bx, by, r, r * 0.8)
    for bx, by, r in blobs:
        c.ellipse(2, bx - 1.5, by - 2, r * 0.6, r * 0.45)
    for _ in range(4):
        bx, by, r = rng.choice(blobs)
        c.ellipse(3, bx + rng.uniform(-3, 3), by - r * 0.6, 1.2, 1.2)
    img = c.render()
    sh = np.zeros_like(img)
    for y in range(H - 8, H):
        for x in range(W):
            if ((x - 24) / 20) ** 2 + ((y - (H - 4)) / 4) ** 2 <= 1:
                sh[y, x] = (8, 8, 6, 90)
    a = img[:, :, 3:4] > 0
    return np.where(a, img, sh)


def gen_fern(seed):
    rng = random.Random(seed)
    c = Canvas(32, 32)
    c.part(1, "#26352b", "#33473a", "#47604c")
    for i in range(6):
        ang = -math.pi / 2 + rng.uniform(-1.2, 1.2)
        ln = rng.uniform(9, 14)
        for t in range(int(ln)):
            x = 16 + math.cos(ang) * t + (t * t * 0.03) * (1 if math.cos(ang) > 0 else -1)
            y = 28 + math.sin(ang) * t + t * t * 0.05
            c.lab[int(y), int(x)] = 1
            if t % 3 == 1 and t > 2:
                c.lab[int(y) + 1, int(x) + 1] = 1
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

    button(lamp_icon, "ui_btn_lamp.png")
    button(moon_icon, "ui_btn_cycle.png")


# ================================================================ MAP
TILE = 32
MW, MH = 64, 40  # tiles
PW, PH = MW * TILE, MH * TILE

# wreck geometry (pixels). Walls are rects (x0,y0,x1,y1) exclusive end.
T = 16  # wall thickness
HULL = (384, 480, 1024, 800)      # cargo + crew section
ENGINE = (256, 512, 384, 768)
COCKPIT = (1024, 528, 1168, 752)


def wall_rects():
    w = []
    hx0, hy0, hx1, hy1 = HULL
    # top wall with small breach at 880..928
    w += [(hx0, hy0, 880, hy0 + T), (928, hy0, hx1, hy0 + T)]
    # bottom wall with big breach 560..656
    w += [(hx0, hy1 - T, 560, hy1), (656, hy1 - T, hx1, hy1)]
    # engine section
    ex0, ey0, ex1, ey1 = ENGINE
    w += [(ex0, ey0, ex1, ey0 + T), (ex0, ey1 - T, ex1, ey1)]
    w += [(ex0, ey0, ex0 + T, 600), (ex0, 680, ex0 + T, ey1)]          # torn back wall
    # hull left wall (between engine & cargo) with door
    w += [(hx0, hy0, hx0 + T, 608), (hx0, 672, hx0 + T, hy1)]
    # interior wall cargo | crew with door
    w += [(768, hy0, 768 + T, 600), (768, 680, 768 + T, hy1)]
    # cockpit
    cx0, cy0, cx1, cy1 = COCKPIT
    w += [(hx1 - T, hy0, hx1, 608), (hx1 - T, 672, hx1, hy1)]          # bulkhead w/ door
    w += [(cx0, cy0, cx1, cy0 + T), (cx0, cy1 - T, cx1, cy1)]
    w += [(cx1 - T, cy0 + T, cx1, cy1 - T)]                            # nose
    return w


def inside_wreck(x, y, pad=0):
    for (a, b, c_, d) in (HULL, ENGINE, COCKPIT):
        if a - pad <= x < c_ + pad and b - pad <= y < d + pad:
            return True
    return False


def gen_ground(walls):
    h, w = PH, PW
    n1 = fbm(w, h, 11)
    n2 = fbm(w, h, 23, cells=(96, 32, 8), weights=(0.5, 0.3, 0.2))
    moss_idx = dither_ramp(np.clip((n1 - 0.25) * 1.6, 0, 1), MOSS)
    dirt_idx = dither_ramp(np.clip((n1 - 0.2) * 1.6, 0, 1), DIRT)
    moss = np.array(MOSS, np.uint8)[moss_idx]
    dirt = np.array(DIRT, np.uint8)[dirt_idx]
    th = np.tile(BAYER4, (h // 4 + 1, w // 4 + 1))[:h, :w]
    is_dirt = (n2 + (th - 0.5) * 0.12) > 0.56
    img = np.where(is_dirt[..., None], dirt, moss)

    yy, xx = np.mgrid[0:h, 0:w]
    # crash trench: from far left to engine, gently curving
    centre = 640 + 40 * np.sin(xx / 180.0)
    width = 70 + 30 * (xx / 256.0).clip(0, 1)
    tdist = np.abs(yy - centre) / width
    trench = (tdist < 1.0) & (xx < 300)
    ash_v = np.clip(1 - tdist + n2 * 0.4 - 0.3, 0, 1)
    ash = np.array(ASH, np.uint8)[dither_ramp(ash_v * 0.9, ASH)]
    edge = trench & ((tdist + (th - 0.5) * 0.25) > 0.8)
    img = np.where((trench & ~edge)[..., None], ash, img)
    img = np.where(edge[..., None], np.array(DIRT[1], np.uint8), img)
    # scorched halo around wreck
    halo = np.zeros((h, w), bool)
    for (a, b, c_, d) in (HULL, ENGINE, COCKPIT):
        dx = np.maximum(np.maximum(a - xx, xx - c_), 0)
        dy = np.maximum(np.maximum(b - yy, yy - d), 0)
        dd = np.sqrt(dx ** 2 + dy ** 2)
        halo |= (dd + n2 * 40 + (th - 0.5) * 10) < 46
    img = np.where(halo[..., None], np.array(ASH, np.uint8)[dither_ramp(n2 * 0.9, ASH)], img)

    rng = random.Random(5)
    # small ground details: pebbles, sprouts
    for _ in range(1400):
        x, y = rng.randrange(w - 2), rng.randrange(h - 3)
        if inside_wreck(x, y, 8):
            continue
        k = rng.random()
        if k < 0.45:  # pebble
            img[y, x] = hx("#544c41")
            img[y, x + 1] = hx("#3b352e")
            img[y + 1, x:x + 2] = hx("#1d1a16")
        elif k < 0.85:  # alien sprout
            col = hx("#4e6650") if rng.random() < 0.7 else hx("#5e4c5a")
            img[y, x] = col
            img[y + 1, x] = col
            img[y + 2, x] = hx("#1c251e")
            if rng.random() < 0.5:
                img[y, x + 1] = col
        else:  # muted spore cap
            img[y, x:x + 2] = hx("#7a6a4a")
            img[y + 1, x:x + 2] = hx("#2a241b")

    # ---- wreck floor
    metal = np.array(METAL, np.uint8)
    for (a, b, c_, d) in (ENGINE, HULL, COCKPIT):
        region = (xx >= a) & (xx < c_) & (yy >= b) & (yy < d)
        v = np.clip(0.55 + (n1 - 0.5) * 0.7, 0, 1)
        fl = metal[dither_ramp(v, METAL)]
        img = np.where(region[..., None], fl, img)
        # plate seams
        seam = region & (((xx - a) % 32 == 0) | ((yy - b) % 32 == 0))
        img[seam] = METAL[0]
        hl = region & (((xx - a) % 32 == 1) | ((yy - b) % 32 == 1))
        img[hl] = METAL[3]
        rivet = region & ((xx - a) % 32 == 4) & ((yy - b) % 32 == 4)
        img[rivet] = METAL[4]
    # rust / grime
    rust_v = fbm(w, h, 77, cells=(64, 16, 6))
    region_any = np.zeros((h, w), bool)
    for (a, b, c_, d) in (ENGINE, HULL, COCKPIT):
        region_any |= (xx >= a) & (xx < c_) & (yy >= b) & (yy < d)
    rust_m = region_any & ((rust_v + (th - 0.5) * 0.12) > 0.66)
    img = np.where(rust_m[..., None], np.array(RUST, np.uint8)[dither_ramp(np.clip((rust_v - 0.6) * 4, 0, 1), RUST)], img)
    # dirt washed in through breaches
    for (cx, cy, r) in [(608, 790, 70), (904, 490, 40), (270, 640, 60)]:
        m = region_any & (((xx - cx) ** 2 + (yy - cy) ** 2) < (r + n2 * 30 + (th - 0.5) * 12) ** 2)
        img = np.where(m[..., None], dirt, img)
    # cargo floor hazard stripes near door
    for i in range(0, 64, 8):
        m = (xx >= 700 + i) & (xx < 704 + i) & (yy >= 760) & (yy < 768)
        img[m] = hx("#6e5a33")

    # ---- walls
    for (a, b, c_, d) in walls:
        img[b:d, a:c_] = WALL[2]
        img[b:d, a:a + 1] = WALL[3]
        img[b:b + 1, a:c_] = WALL[4]
        img[b:d, c_ - 1:c_] = WALL[1]
        img[d - 1:d, a:c_] = WALL[0]
        # panel lines
        if c_ - a > d - b:
            for x in range(a + 12, c_ - 2, 24):
                img[b + 3:d - 3, x] = WALL[1]
        else:
            for y in range(b + 12, d - 2, 24):
                img[y, a + 3:c_ - 3] = WALL[1]
    # jagged breach edges (bent plates)
    rng = random.Random(9)
    for (bx0, bx1, by, up) in [(560, 656, 784, True), (880, 928, 480, False)]:
        for x in range(bx0 - 2, bx1 + 2, 3):
            ln = rng.randint(1, 6)
            for k in range(ln):
                yv = by + (k if up else T - 1 - k)
                if 0 <= yv < h:
                    img[yv, x:x + 2] = WALL[rng.choice([1, 2, 3])]
    # engine nozzles (dead) behind the ship
    for ny in (560, 680):
        for y in range(ny, ny + 48):
            for x in range(200, 256):
                r = abs(y - (ny + 24))
                if r < 10 + (256 - x) * 0.25:
                    img[y, x] = WALL[1] if r > 6 + (256 - x) * 0.25 else ASH[0]
    return img


def scatter_objects(walls, rng):
    objs = []  # (type, variant, x, y) – x,y = base (feet) position

    def free(x, y, r):
        if inside_wreck(x, y, 40):
            return False
        if x < 300 and abs(y - (640 + 40 * math.sin(x / 180.0))) < 110:
            return False
        for (_, _, ox, oy) in objs:
            if (ox - x) ** 2 + (oy - y) ** 2 < r * r:
                return False
        return True

    # dense border of trees
    for _ in range(4000):
        x, y = rng.uniform(16, PW - 16), rng.uniform(48, PH - 8)
        border = min(x, y, PW - x, PH - y)
        if border < 110 and free(x, y, 44):
            objs.append(("tree", rng.randrange(3), int(x), int(y)))
    # sparse interior trees
    for _ in range(600):
        x, y = rng.uniform(140, PW - 140), rng.uniform(160, PH - 120)
        if free(x, y, 150):
            objs.append(("tree", rng.randrange(3), int(x), int(y)))
    for _ in range(900):
        x, y = rng.uniform(120, PW - 120), rng.uniform(120, PH - 100)
        if free(x, y, 70):
            objs.append(("bush", rng.randrange(3), int(x), int(y)))
    for _ in range(700):
        x, y = rng.uniform(120, PW - 120), rng.uniform(120, PH - 100)
        if free(x, y, 46):
            objs.append(("fern", rng.randrange(3), int(x), int(y)))
    for _ in range(300):
        x, y = rng.uniform(120, PW - 120), rng.uniform(120, PH - 100)
        if free(x, y, 120):
            objs.append(("rock", rng.randrange(2), int(x), int(y)))
    # debris trail near wreck
    for (x, y) in [(330, 470), (420, 860), (700, 880), (1100, 470), (1240, 660), (200, 760), (980, 850), (520, 430)]:
        objs.append(("debris", rng.randrange(3), x, y))
    # interior props
    for (x, y) in [(424, 540), (424, 572), (456, 540), (424, 760), (720, 540), (688, 540), (720, 572), (520, 700)]:
        objs.append(("crate", 0, x, y))
    for (x, y) in [(1110, 580), (1110, 720), (1124, 650)]:
        objs.append(("console", 0, x, y))
    return objs


def write_map_data(walls, objs, lamps, spawn):
    lines = [
        "# AUTO-GENERATED by tools/gen_art.py – do not edit by hand.",
        "extends RefCounted",
        "",
        "const MAP_SIZE := Vector2(%d, %d)" % (PW, PH),
        "const SPAWN := Vector2(%d, %d)" % spawn,
        "",
        "## Wreck walls: Rect2(x, y, w, h) – collision + light occluders",
        "const WALLS := [",
    ]
    for (a, b, c_, d) in walls:
        lines.append("\tRect2(%d, %d, %d, %d)," % (a, b, c_ - a, d - b))
    lines += ["]", "", "## Areas: [name, Rect2]", "const AREAS := ["]
    lines.append('\t["Frachtraum", Rect2(%d, %d, %d, %d)],' % (400, 496, 368, 288))
    lines.append('\t["Quartiere", Rect2(%d, %d, %d, %d)],' % (784, 496, 224, 288))
    lines.append('\t["Cockpit", Rect2(%d, %d, %d, %d)],' % (1024, 544, 128, 192))
    lines.append('\t["Antrieb", Rect2(%d, %d, %d, %d)],' % (272, 528, 112, 224))
    lines += ["]", "", "## Props: [type, variant, x, y] (x,y = base position)", "const OBJECTS := ["]
    for (t, v, x, y) in objs:
        lines.append('\t["%s", %d, %d, %d],' % (t, v, x, y))
    lines += ["]", "", "## Emergency lamps: [x, y, flicker]", "const LAMPS := ["]
    for (x, y, f) in lamps:
        lines.append("\t[%d, %d, %s]," % (x, y, "true" if f else "false"))
    lines += ["]", ""]
    with open(os.path.join(ROOT, "scripts", "map_data.gd"), "w") as fh:
        fh.write("\n".join(lines))


def save(arr, name):
    Image.fromarray(arr.astype(np.uint8), "RGBA").save(os.path.join(ART, name))


def main():
    os.makedirs(os.path.join(ROOT, "scripts"), exist_ok=True)
    sheet = gen_player()
    trees = np.zeros((104, 80 * 3, 4), np.uint8)
    for i in range(3):
        trees[:, i * 80:(i + 1) * 80] = gen_tree(100 + i * 13)
    save(trees, "trees.png")
    bushes = np.zeros((36, 48 * 3, 4), np.uint8)
    for i in range(3):
        bushes[:, i * 48:(i + 1) * 48] = gen_bush(200 + i)
    save(bushes, "bushes.png")
    ferns = np.zeros((32, 32 * 3, 4), np.uint8)
    for i in range(3):
        ferns[:, i * 32:(i + 1) * 32] = gen_fern(300 + i)
    save(ferns, "ferns.png")
    rocks = np.zeros((28, 32 * 2, 4), np.uint8)
    for i in range(2):
        rocks[:, i * 32:(i + 1) * 32] = gen_rock(400 + i)
    save(rocks, "rocks.png")
    debris = np.zeros((28, 40 * 3, 4), np.uint8)
    for i in range(3):
        debris[:, i * 40:(i + 1) * 40] = gen_debris(500 + i)
    save(debris, "debris.png")
    save(gen_crate(), "crate.png")
    save(gen_console(), "console.png")
    save(gen_lamp(), "lamp.png")
    gen_lights()
    gen_ui()

    walls = wall_rects()
    ground = gen_ground(walls)
    Image.fromarray(ground.astype(np.uint8), "RGBA").convert("RGB").save(os.path.join(ART, "ground.png"))
    # walls overlay: drawn on top, never shadowed (so walls stay readable at night)
    ov = np.zeros_like(ground)
    for (a, b, c_, d) in walls:
        ov[b:d, a:c_] = ground[b:d, a:c_]
    Image.fromarray(ov.astype(np.uint8), "RGBA").save(os.path.join(ART, "walls.png"))
    objs = scatter_objects(walls, random.Random(42))
    lamps = [(470, 508, False), (700, 770, True), (840, 508, False), (1060, 558, False), (300, 542, True), (900, 770, False)]
    write_map_data(walls, objs, lamps, (1080, 640))
    # icon
    icon = Image.fromarray(sheet[0:32, 0:32], "RGBA").resize((128, 128), Image.NEAREST)
    bg = Image.new("RGBA", (128, 128), (21, 18, 15, 255))
    bg.alpha_composite(icon)
    bg.save(os.path.join(ROOT, "icon.png"))
    print("objects:", len(objs))


if __name__ == "__main__":
    main()
