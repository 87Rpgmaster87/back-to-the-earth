"""'Dornläufer' HD – 384x192 frames (shown at 0.25 scale ≈ 96x48 world px).

Six-legged, slim, armoured predator with violet spines and hooked tail (after M87's concept).
"""
import math

import numpy as np

from gen_art import hx
from hd import HDCanvas, ground_shadow

W, H = 192, 96
GROUND = 88


def _leg(c, flesh, plate, claw, hip, knee, ankle, foot, th):
    c.seg(plate, *hip, *knee, th + 1.4, th + 0.5)
    c.seg(flesh, *knee, *ankle, th, th - 1.0)
    c.seg(flesh, *ankle, *foot, th - 1.2, 1.2)
    fx, fy = foot
    for dx in (-3, 1, 5):
        c.seg(claw, fx + dx, fy - 1, fx + dx + 3, fy + 1, 1.0, 0.5)
    c.disc(plate, knee[0], knee[1], th + 0.8, th + 0.3)


def frame(phase):
    c = HDCanvas(W, H, 2.0)
    c.part(1, "#221a16", "#31251e", "#43342a")    # flesh
    c.part(2, "#40451f", "#596031", "#737c44")    # olive armour plates
    c.part(3, "#251d31", "#3a2b4d", "#54426a")    # violet spines
    c.part(4, "#141016", "#211923", "#2e2433")    # claws / mandibles
    c.part(5, "#16110e", "#1f1813", "#2a211a")    # far legs (shadow)
    c.part(6, "#33381b", "#434924", "#535b2e")    # far leg plates
    c.part(7, "#4c5228", "#666e38", "#838d4c")    # highlight plates (back)

    bob = 0 if phase is None else (2 if phase in (1, 3) else 0)
    sw = [0, 8, 0, -8][phase] if phase is not None else 0
    wag = phase if phase is not None else 0

    # far legs (front, middle, rear)
    _leg(c, 5, 6, 4, (122, 48 + bob), (138 - sw, 62), (132 - sw, 76), (136 - sw, GROUND - 2), 3.4)
    _leg(c, 5, 6, 4, (98, 48 + bob), (106 + sw, 62), (100 + sw, 76), (104 + sw, GROUND - 2), 3.2)
    _leg(c, 5, 6, 4, (74, 48 + bob), (60 + sw, 62), (68 + sw, 76), (74 + sw, GROUND - 2), 3.4)

    # tail
    pts = []
    N = 60
    for i in range(N):
        t = i / (N - 1)
        x = 68 - t * 60
        y = 44 + bob - math.sin(t * math.pi * 0.9) * 22 - t * 8 + math.sin(t * 6 + wag) * 2.0 * (phase is not None)
        pts.append((x, y, 5.0 - t * 3.7))
    for x, y, r in pts:
        c.disc(1, x, y, r)
    for i, (x, y, r) in enumerate(pts):
        if i % 5 == 0:
            c.disc(2, x, y - r * 0.35, r * 0.95, r * 0.7)
    for i, (x, y, r) in enumerate(pts):            # small tail spines
        if i % 5 == 2 and i < N - 6:
            c.seg(3, x, y - r * 0.8, x + 2, y - r * 0.8 - 5 + i * 0.03, 1.4, 0.5)
    tx, ty, _ = pts[-1]
    c.seg(3, tx, ty, tx - 4, ty - 10, 3.0, 2.0)  # hooked stinger
    c.seg(3, tx - 4, ty - 10, tx + 2, ty - 18, 2.0, 0.8)
    c.seg(3, tx + 2, ty - 18, tx + 7, ty - 17, 0.9, 0.5)

    # torso: hunched
    for i in range(70):
        t = i / 69
        x = 64 + t * 62
        y = 44 + bob - math.sin(t * math.pi) * 6 - t * 3
        r = (12.5 - abs(t - 0.6) * 6) * 0.78
        c.disc(1, x, y, r + 2, r)
    # armour plates (overlapping, back highlight layer)
    for (px, py, rx, ry) in [(78, 38, 12, 6), (100, 35, 11, 6), (121, 37, 11, 7)]:
        c.disc(2, px, py + bob, rx, ry)
        c.disc(7, px - 2, py - 3 + bob, rx * 0.65, ry * 0.45)
    # belly plates
    for px in range(76, 128, 9):
        c.disc(2, px, 49 + bob, 3.6, 1.8)

    # neck + head: distinct armoured skull, low and forward
    c.seg(1, 124, 44 + bob, 150, 59 + bob, 8, 5.5)
    c.disc(1, 162, 61 + bob, 13, 8)
    c.seg(1, 170, 63 + bob, 184, 67 + bob, 5.5, 2.5)          # snout
    c.seg(2, 142, 47 + bob, 156, 54 + bob, 3, 5)               # crest root over neck
    c.disc(2, 162, 56 + bob, 14, 6)                            # skull plate
    c.seg(2, 170, 59 + bob, 184, 64 + bob, 3.5, 1.5)           # snout plate
    c.disc(7, 160, 54 + bob, 8, 2.5)
    c.seg(3, 148, 50 + bob, 136, 40 + bob, 2.2, 0.6)           # backswept horns
    c.seg(3, 154, 51 + bob, 144, 41 + bob, 2.0, 0.5)
    # lower jaw + hooked mandibles
    c.seg(4, 164, 68 + bob, 178, 70 + bob, 2.6, 1.6)
    c.seg(4, 180, 67 + bob, 187, 73 + bob, 1.8, 1.2)
    c.seg(4, 187, 73 + bob, 183, 79 + bob, 1.2, 0.6)
    c.seg(4, 174, 70 + bob, 178, 77 + bob, 1.5, 1.0)
    c.seg(4, 178, 77 + bob, 174, 81 + bob, 1.0, 0.5)

    # back spines (raked backwards, longer over the shoulders)
    for i, x in enumerate(range(70, 140, 7)):
        long = 1.0 + 0.8 * math.exp(-((x - 106) / 22.0) ** 2)
        hgt = (9 + (i % 3) * 3) * long
        base_y = 30 + bob - 3 * math.exp(-((x - 110) / 30.0) ** 2)
        c.seg(3, x, base_y + 3, x - hgt * 0.6, base_y - hgt, 2.0, 0.4)

    # near legs (front, middle, rear) – alternating tripod gait
    _leg(c, 1, 2, 4, (120, 47 + bob), (136 + sw, 60), (128 + sw, 76), (132 + sw, GROUND), 4.0)
    _leg(c, 1, 2, 4, (98, 47 + bob), (108 - sw, 60), (100 - sw, 76), (104 - sw, GROUND), 3.8)
    _leg(c, 1, 2, 4, (76, 47 + bob), (62 + sw, 62), (70 + sw, 76), (76 + sw, GROUND), 4.0)

    spots = [(90, 46), (96, 48), (102, 46), (108, 48), (114, 46), (160, 64), (165, 65), (154, 62), (52, 38), (40, 34), (28, 28), (18, 22)]
    for (x, y) in spots:
        c.px(x, y + bob, "#3f6f6a")
    c.px(171, 59 + bob, "#5a8a84", w=2)
    for tx_ in range(168, 180, 3):
        c.px(tx_, 67 + bob, "#8a8270")
    img = c.render(radius=5.0)
    L = c.lab
    Hh, Ww = L.shape
    rng = np.random.default_rng(5 + (phase or 0))
    n = rng.random((Hh, Ww))
    yy, xx = np.mgrid[0:Hh, 0:Ww]
    img[(L == 2) & (n > 0.97)] = hx("#33381b")                       # plate pitting
    img[(L == 2) & (((xx + 3 * yy) % 23) == 0)] = hx("#40451f")      # plate cracks
    img[(L == 1) & (n > 0.94)] = hx("#3b2d24")
    img[(L == 3) & ((yy % 5) == 0)] = hx("#2e2340")                  # spine ridges
    return ground_shadow(img, 200, GROUND * 2, 120, 9)


def gen_dornlaeufer():
    sheet = np.zeros((H * 2, W * 2 * 5, 4), np.uint8)
    sheet[:, 0:W * 2] = frame(None)
    for p in range(4):
        sheet[:, (p + 1) * W * 2:(p + 2) * W * 2] = frame(p)
    return sheet
