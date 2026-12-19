"""'Dornläufer' – armoured, spined jungle predator (after M87's concept art).

Double pixel density: 192x96 frames (shown at 0.5 scale in game). Side view facing right.
gen_dornlaeufer() -> sheet with 5 frames: idle + 4 walk.
"""
import math

import numpy as np

from gen_art import Canvas, hx

K = 2
W, H = 96 * K, 48 * K
GROUND = 44 * K


def _seg(c, pid, x0, y0, x1, y1, r0, r1):
    n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
    for i in range(n + 1):
        t = i / n
        x, y, r = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, r0 + (r1 - r0) * t
        _disc(c, pid, x, y, max(r, 0.6))


def _disc(c, pid, cx, cy, r, ry=None):
    ry = r if ry is None else ry
    x0, x1 = int(cx - r - 1), int(cx + r + 1)
    y0, y1 = int(cy - ry - 1), int(cy + ry + 1)
    for y in range(max(0, y0), min(c.h, y1 + 1)):
        for x in range(max(0, x0), min(c.w, x1 + 1)):
            if ((x - cx) / r) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                c.lab[y, x] = pid


def _leg(c, flesh, plate, claw, hip, knee, ankle, foot, th):
    _seg(c, plate, *hip, *knee, th + 1.6, th + 0.6)            # armoured thigh
    _seg(c, flesh, *knee, *ankle, th, th - 1.2)                 # shin
    _seg(c, flesh, *ankle, *foot, th - 1.4, 1.4)                # foot
    fx, fy = foot
    # three hooked claws
    for i, dx in enumerate((-3, 1, 5)):
        _seg(c, claw, fx + dx, fy - 1, fx + dx + 3, fy + 1, 1.2, 0.6)
    _disc(c, plate, knee[0], knee[1], th + 1.0, th + 0.4)       # knee cap


def frame(phase):
    c = Canvas(W, H)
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

    # far legs
    _leg(c, 5, 6, 4, (124, 52 + bob), (140 - sw, 64), (134 - sw, 76), (138 - sw, GROUND - 2), 4.2)
    _leg(c, 5, 6, 4, (72, 52 + bob), (58 + sw, 64), (66 + sw, 76), (72 + sw, GROUND - 2), 4.2)

    # tail
    pts = []
    N = 60
    for i in range(N):
        t = i / (N - 1)
        x = 68 - t * 60
        y = 44 + bob - math.sin(t * math.pi * 0.9) * 22 - t * 8 + math.sin(t * 6 + wag) * 2.0 * (phase is not None)
        pts.append((x, y, 5.0 - t * 3.7))
    for x, y, r in pts:
        _disc(c, 1, x, y, r)
    for i, (x, y, r) in enumerate(pts):
        if i % 5 == 0:
            _disc(c, 2, x, y - r * 0.35, r * 0.95, r * 0.7)
    for i, (x, y, r) in enumerate(pts):            # small tail spines
        if i % 5 == 2 and i < N - 6:
            _seg(c, 3, x, y - r * 0.8, x + 2, y - r * 0.8 - 5 + i * 0.03, 1.4, 0.5)
    tx, ty, _ = pts[-1]
    _seg(c, 3, tx, ty, tx - 4, ty - 10, 3.0, 2.0)  # hooked stinger
    _seg(c, 3, tx - 4, ty - 10, tx + 2, ty - 18, 2.0, 0.8)
    _seg(c, 3, tx + 2, ty - 18, tx + 7, ty - 17, 0.9, 0.5)

    # torso: hunched
    for i in range(70):
        t = i / 69
        x = 64 + t * 62
        y = 44 + bob - math.sin(t * math.pi) * 6 - t * 3
        r = 12.5 - abs(t - 0.6) * 6
        _disc(c, 1, x, y, r + 2, r)
    # armour plates (overlapping, back highlight layer)
    for (px, py, rx, ry) in [(78, 36, 13, 8), (100, 33, 12, 8), (122, 35, 12, 9)]:
        _disc(c, 2, px, py + bob, rx, ry)
        _disc(c, 7, px - 2, py - 3 + bob, rx * 0.65, ry * 0.45)
    # belly plates
    for px in range(76, 128, 9):
        _disc(c, 2, px, 52 + bob, 4, 2.2)

    # neck + head: distinct armoured skull, low and forward
    _seg(c, 1, 124, 44 + bob, 150, 59 + bob, 8, 5.5)
    _disc(c, 1, 162, 61 + bob, 13, 8)
    _seg(c, 1, 170, 63 + bob, 184, 67 + bob, 5.5, 2.5)          # snout
    _seg(c, 2, 142, 47 + bob, 156, 54 + bob, 3, 5)               # crest root over neck
    _disc(c, 2, 162, 56 + bob, 14, 6)                            # skull plate
    _seg(c, 2, 170, 59 + bob, 184, 64 + bob, 3.5, 1.5)           # snout plate
    _disc(c, 7, 160, 54 + bob, 8, 2.5)
    _seg(c, 3, 148, 50 + bob, 136, 40 + bob, 2.2, 0.6)           # backswept horns
    _seg(c, 3, 154, 51 + bob, 144, 41 + bob, 2.0, 0.5)
    # lower jaw + hooked mandibles
    _seg(c, 4, 164, 68 + bob, 178, 70 + bob, 2.6, 1.6)
    _seg(c, 4, 180, 67 + bob, 187, 73 + bob, 1.8, 1.2)
    _seg(c, 4, 187, 73 + bob, 183, 79 + bob, 1.2, 0.6)
    _seg(c, 4, 174, 70 + bob, 178, 77 + bob, 1.5, 1.0)
    _seg(c, 4, 178, 77 + bob, 174, 81 + bob, 1.0, 0.5)

    # back spines (raked backwards, longer over the shoulders)
    for i, x in enumerate(range(70, 140, 7)):
        long = 1.0 + 0.8 * math.exp(-((x - 106) / 22.0) ** 2)
        hgt = (9 + (i % 3) * 3) * long
        base_y = 30 + bob - 3 * math.exp(-((x - 110) / 30.0) ** 2)
        _seg(c, 3, x, base_y + 3, x - hgt * 0.6, base_y - hgt, 2.0, 0.4)

    # near legs
    _leg(c, 1, 2, 4, (122, 50 + bob), (138 + sw, 62), (130 + sw, 76), (134 + sw, GROUND), 5.0)
    _leg(c, 1, 2, 4, (74, 50 + bob), (60 - sw, 64), (68 - sw, 76), (74 - sw, GROUND), 5.0)

    img = c.render()
    # plate seams / cracks
    rng = np.random.default_rng(5 + (phase or 0))
    n = rng.random((H, W))
    img[(c.lab == 2) & (n > 0.94)] = hx("#40451f")
    img[(c.lab == 7) & (n > 0.9)] = hx("#596031")
    img[(c.lab == 1) & (n > 0.9)] = hx("#3b2d24")
    # dim bioluminescent spots along flank, head and tail
    spots = [(90, 50), (96, 52), (102, 50), (108, 52), (114, 50), (160, 64), (165, 65), (154, 62), (52, 38), (40, 34), (28, 28), (18, 22)]
    for (x, y) in spots:
        yy = y + bob
        if c.lab[yy, x] in (1, 2):
            img[yy, x] = hx("#3f6f6a")
            img[yy, x + 1] = hx("#2e5450")
    img[59 + bob, 171:173] = hx("#5a8a84")   # eye
    img[60 + bob, 171] = hx("#2e5450")
    for tx_ in range(168, 180, 3):           # teeth
        img[67 + bob, tx_] = hx("#8a8270")
    # ground shadow
    sh = np.zeros_like(img)
    for y in range(GROUND - 6, H):
        for x in range(W):
            if ((x - 100) / 60) ** 2 + ((y - GROUND) / 5) ** 2 <= 1:
                sh[y, x] = (6, 6, 5, 90)
    a = img[:, :, 3:4] > 0
    return np.where(a, img, sh)


def gen_dornlaeufer():
    sheet = np.zeros((H, W * 5, 4), np.uint8)
    sheet[:, 0:W] = frame(None)
    for p in range(4):
        sheet[:, (p + 1) * W:(p + 2) * W] = frame(p)
    return sheet
