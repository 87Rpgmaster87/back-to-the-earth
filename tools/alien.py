"""'Dornläufer' – armoured, spined jungle predator (after M87's concept art).

Side view facing right, 96x48 frames. gen_dornlaeufer() -> sheet (rows: walk side, 5 frames: idle + 4 walk).
"""
import math

import numpy as np

from gen_art import Canvas, hx

W, H = 96, 48
GROUND = 44


def _seg(c, pid, x0, y0, x1, y1, r0, r1):
    n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
    for i in range(n + 1):
        t = i / n
        x, y, r = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, r0 + (r1 - r0) * t
        c.ellipse(pid, x, y, max(r, 0.6), max(r, 0.6))


def _leg(c, pid_flesh, pid_plate, pid_claw, hip, knee, foot, thick=2.2):
    _seg(c, pid_plate, hip[0], hip[1], knee[0], knee[1], thick + 0.8, thick)
    _seg(c, pid_flesh, knee[0], knee[1], foot[0], foot[1], thick - 0.6, 1.0)
    fx, fy = foot
    c.rect(pid_claw, int(fx) - 1, int(fy), int(fx) + 3, int(fy))
    c.rect(pid_claw, int(fx) + 3, int(fy) - 1, int(fx) + 3, int(fy) - 1)


def frame(phase):
    """phase: None = idle, 0..3 walk."""
    c = Canvas(W, H)
    c.part(1, "#241c18", "#33271f", "#45362b")    # flesh
    c.part(2, "#454a26", "#5e6436", "#787f48")    # olive armour plates
    c.part(3, "#2a2036", "#3e2e52", "#56446c")    # violet spines
    c.part(4, "#17121a", "#231b28", "#2f2536")    # claws / mandibles
    c.part(5, "#18130f", "#211a15", "#2c231c")    # far legs (in shadow)
    c.part(6, "#3a3e20", "#4a5029", "#5c6434")    # far leg plates

    bob = 0 if phase is None else (1 if phase in (1, 3) else 0)
    sw = [0, 4, 0, -4][phase] if phase is not None else 0

    # far legs first (behind body)
    _leg(c, 5, 6, 4, (62, 26 + bob), (70 - sw, 33), (66 - sw, GROUND - 1))
    _leg(c, 5, 6, 4, (36, 26 + bob), (30 + sw, 33), (38 + sw, GROUND - 1))

    # tail: rises from the hips, long and segmented, hooked tip
    pts = []
    for i in range(28):
        t = i / 27
        x = 34 - t * 30
        y = 22 + bob - math.sin(t * math.pi * 0.9) * 10 - t * 4 + (math.sin(t * 6 + (phase or 0)) * 1.2 if phase is not None else 0)
        pts.append((x, y, 4.0 - t * 2.8))
    for x, y, r in pts:
        c.ellipse(1, x, y, r, r)
    for i, (x, y, r) in enumerate(pts):
        if i % 3 == 0:
            c.ellipse(2, x, y - r * 0.4, r * 0.9, r * 0.6)
    tx, ty, _ = pts[-1]
    _seg(c, 3, tx, ty, tx - 2, ty - 5, 1.6, 0.9)
    _seg(c, 3, tx - 2, ty - 5, tx + 2, ty - 9, 0.9, 0.6)

    # torso (hunched, shoulders high)
    for i in range(30):
        t = i / 29
        x = 32 + t * 34
        y = 22 + bob - math.sin(t * math.pi) * 3 - t * 1.5
        r = 6.2 - abs(t - 0.6) * 3
        c.ellipse(1, x, y, r + 1, r)
    # armour plates
    c.ellipse(2, 40, 18 + bob, 7, 4)
    c.ellipse(2, 52, 17 + bob, 6, 4)
    c.ellipse(2, 62, 18 + bob, 6, 4.5)
    # head: low wedge with crest
    _seg(c, 1, 66, 21 + bob, 80, 25 + bob, 4.5, 3.0)
    _seg(c, 2, 66, 19 + bob, 82, 23 + bob, 3.5, 2.2)
    # mandibles (hooked)
    _seg(c, 4, 80, 26 + bob, 84, 31 + bob, 1.2, 0.8)
    _seg(c, 4, 84, 31 + bob, 82, 34 + bob, 0.8, 0.6)
    _seg(c, 4, 77, 27 + bob, 79, 32 + bob, 1.0, 0.7)

    # back spines (raked backwards)
    for i, x in enumerate(range(36, 68, 4)):
        hgt = 5 + (3 if 44 <= x <= 60 else 0) + (i % 2)
        base_y = 15 + bob - (1 if 44 <= x <= 62 else 0)
        for k in range(hgt):
            w = max(0, 1.6 - k * 0.3)
            c.rect(3, int(x - k * 0.7 - w), base_y - k, int(x - k * 0.7 + w), base_y - k)
    # near legs
    _leg(c, 1, 2, 4, (60, 24 + bob), (68 + sw, 32), (62 + sw, GROUND))
    _leg(c, 1, 2, 4, (38, 24 + bob), (32 - sw, 33), (40 - sw, GROUND))

    img = c.render()
    # dim bioluminescent spots (muted teal – visible only up close)
    for (x, y) in [(44, 24), (48, 25), (52, 24), (56, 25), (73, 22), (75, 23), (26, 20), (20, 18), (14, 15)]:
        yy = y + bob
        if c.lab[yy, x] in (1, 2):
            img[yy, x] = hx("#3f6f6a")
    img[22 + bob, 78] = hx("#5a8a84")     # eye
    # ground shadow
    sh = np.zeros_like(img)
    for y in range(GROUND - 3, H):
        for x in range(W):
            if ((x - 50) / 30) ** 2 + ((y - GROUND) / 2.5) ** 2 <= 1:
                sh[y, x] = (6, 6, 5, 90)
    a = img[:, :, 3:4] > 0
    return np.where(a, img, sh)


def gen_dornlaeufer():
    sheet = np.zeros((H, W * 5, 4), np.uint8)
    sheet[:, 0:W] = frame(None)
    for p in range(4):
        sheet[:, (p + 1) * W:(p + 2) * W] = frame(p)
    return sheet
