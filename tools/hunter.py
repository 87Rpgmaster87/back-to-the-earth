"""'Jäger' – player character at double pixel density (64x64 frames, shown at 0.5 scale).

Bone-plated jungle armour over a dark olive undersuit, teal visor, leather harness,
pouches, knife on the back (after M87's concept art).
player_frame64(direction, frame): direction down|up|side(right); frame 0 idle, 1-4 walk.
"""
import numpy as np

from gen_art import Canvas, hx
from hd import HDCanvas, ground_shadow

S = 64
FOOT = 60


def _plate(c, pid, x0, y0, x1, y1, notch=True):
    c.rect(pid, x0, y0, x1, y1)
    if notch and x1 - x0 > 3 and not isinstance(c, HDCanvas):
        c.lab[y0, x0] = 0 if c.lab[y0, x0] == pid else c.lab[y0, x0]
        c.lab[y0, x1] = 0 if c.lab[y0, x1] == pid else c.lab[y0, x1]


SLIM = 0.8


def player_frame64(direction, frame, hd=False):
    if hd:
        c = HDCanvas(S, S, 2.0, xmap=lambda x: 32 + (x - 32) * SLIM)
    else:
        c = Canvas(S, S)
    c.part(1, "#1c1e16", "#2b2d22", "#3b3d2f")   # undersuit
    c.part(2, "#77705a", "#a39a80", "#c9bfa3")   # bone plates
    c.part(3, "#161411", "#24201b", "#332e27")   # boots / gloves
    c.part(4, "#33241a", "#4e3828", "#6a4c36")   # leather
    c.part(5, "#173c3a", "#28605c", "#3f8a82")   # visor
    c.part(6, "#30301f", "#43432e", "#57573e")   # scarf / wraps
    c.part(7, "#454a4c", "#686e71", "#9aa0a2")   # metal (buckles, blade)
    c.part(8, "#2a2418", "#3a3224", "#4a4030")   # boot soles / grime band
    c.part(9, "#5e5644", "#7a7058", "#948a6e")   # darker plate (shadowed / under-layer)

    walking = frame > 0
    ph = (frame - 1) % 4 if walking else -1
    bob = 1 if ph in (0, 2) else 0
    b = bob
    lift_l = 3 if ph == 0 else 0
    lift_r = 3 if ph == 2 else 0
    arm_l = -2 if ph == 2 else (2 if ph == 0 else 0)
    arm_r = -arm_l

    if direction in ("down", "up"):
        front = direction == "down"
        # ---------------- legs
        for (x0, lift) in ((24, lift_l), (35, lift_r)):
            c.rect(1, x0, 42 + b, x0 + 5, 55 - lift)                 # trouser
            _plate(c, 2, x0, 45 + b - lift // 2, x0 + 5, 48 + b - lift // 2)   # knee
            c.rect(9, x0 + 1, 49 + b - lift // 2, x0 + 4, 49 + b - lift // 2)
            _plate(c, 2, x0, 51 - lift, x0 + 5, 55 - lift)          # shin guard
            c.rect(4, x0, 53 - lift, x0 + 5, 53 - lift)              # shin strap
            c.rect(3, x0 - 1, 56 - lift, x0 + 6, 58 - lift)          # boot
            c.rect(8, x0 - 1, 59 - lift, x0 + 6, 59 - lift)          # sole
            if front:
                c.rect(2, x0 + 1, 56 - lift, x0 + 4, 56 - lift)      # toe cap
        # ---------------- torso
        c.rect(1, 20, 25 + b, 43, 42 + b)
        if front:
            _plate(c, 2, 25, 27 + b, 38, 33 + b)                     # chest plate
            c.rect(9, 31, 28 + b, 32, 32 + b)                        # centre ridge
            _plate(c, 2, 26, 35 + b, 37, 37 + b)                     # abdomen plate
            for x in (22, 41):                                       # harness straps
                c.rect(4, x, 25 + b, x + 1, 38 + b)
            c.rect(7, 22, 31 + b, 23, 32 + b)
            c.rect(7, 40, 31 + b, 41, 32 + b)
            c.rect(4, 20, 38 + b, 43, 40 + b)                        # belt
            c.rect(7, 30, 38 + b, 33, 40 + b)                        # buckle
            for px0 in (21, 25, 37, 40):                             # pouches
                c.rect(4, px0, 40 + b, px0 + 2, 44 + b)
                c.rect(9, px0, 40 + b, px0 + 2, 40 + b)
            _plate(c, 2, 29, 41 + b, 34, 46 + b)                     # front tabard
            c.rect(9, 31, 44 + b, 32, 46 + b)
            c.rect(6, 23, 21 + b, 40, 25 + b)                        # scarf
            c.rect(6, 27, 25 + b, 30, 27 + b)                        # scarf tail
        else:
            c.rect(6, 23, 25 + b, 40, 34 + b)                        # wrapped back
            for i in range(10):                                      # diagonal strap
                c.rect(4, 21 + i * 2, 36 + b - i, 23 + i * 2, 36 + b - i)
            c.rect(4, 20, 37 + b, 43, 38 + b)                        # belt
            c.rect(4, 22, 36 + b, 26, 36 + b)                        # knife handle
            c.rect(7, 27, 36 + b, 40, 36 + b)                        # knife blade
            c.px(41, 36 + b, "#9aa0a2")
            for x0 in (21, 28, 35):                                  # armoured skirt plates
                _plate(c, 2, x0, 39 + b, x0 + 6, 46 + b)
                c.rect(9, x0, 46 + b, x0 + 6, 46 + b)
            c.rect(6, 23, 21 + b, 40, 25 + b)
        # ---------------- arms
        for (x0, off, side) in ((15, arm_l, -1), (43, arm_r, 1)):
            c.rect(1, x0, 29 + b + off, x0 + 4, 40 + b + off)       # sleeve
            _plate(c, 2, x0, 35 + b + off, x0 + 4, 38 + b + off)    # bracer
            c.rect(4, x0, 37 + b + off, x0 + 4, 37 + b + off)
            c.rect(3, x0, 41 + b + off, x0 + 4, 44 + b + off)       # glove
        # shoulder pads (layered)
        for (x0, x1) in ((14, 22), (41, 49)):
            _plate(c, 2, x0, 24 + b, x1, 28 + b)
            _plate(c, 9, x0 + 1, 29 + b, x1 - 1, 30 + b)
        # ---------------- helmet
        c.ellipse(2, 31.5, 16 + b, 7.0, 6.8)
        if front:
            c.rect(5, 26, 14 + b, 37, 17 + b)                        # visor band
            c.rect(9, 28, 19 + b, 35, 21 + b)                        # jaw guard
            c.rect(6, 29, 21 + b, 34, 22 + b)
            c.rect(9, 31, 9 + b, 32, 13 + b)                         # crest
        else:
            c.rect(9, 31, 10 + b, 32, 21 + b)                        # crest seam
            c.rect(9, 26, 19 + b, 37, 19 + b)                        # rear rim
    else:  # ---------------------------------------------------------- side (right)
        sw = {0: -4, 1: 0, 2: 4, 3: 0}.get(ph, 0)
        for (base, sgn, back) in ((28, -1, True), (30, 1, False)):
            x0 = base + sgn * sw
            pidb = 9 if back else 2
            c.rect(1, x0, 42 + b, x0 + 5, 55)
            _plate(c, pidb, x0 + 2, 45 + b, x0 + 6, 48 + b)          # knee (front side)
            _plate(c, pidb, x0 + 2, 50, x0 + 6, 54)                  # shin
            c.rect(4, x0 + 1, 53, x0 + 6, 53)
            c.rect(3, x0, 56, x0 + 7, 58)
            c.rect(8, x0, 59, x0 + 7, 59)
            c.rect(2 if not back else 9, x0 + 5, 56, x0 + 7, 56)
        c.rect(5 - 1, 21, 29 + b, 24, 40 + b)                        # back pouches (leather)
        c.rect(9, 21, 29 + b, 24, 29 + b)
        c.rect(1, 24, 25 + b, 39, 42 + b)                            # torso
        _plate(c, 2, 34, 27 + b, 39, 36 + b)                         # chest plate (profile)
        c.rect(4, 24, 38 + b, 39, 40 + b)                            # belt
        c.rect(7, 36, 38 + b, 37, 40 + b)
        _plate(c, 2, 22, 40 + b, 26, 47 + b)                         # rear tabard
        _plate(c, 2, 36, 41 + b, 38, 46 + b)                         # front tabard
        c.rect(6, 27, 21 + b, 39, 25 + b)                            # scarf
        # helmet
        c.ellipse(2, 32, 16 + b, 6.8, 6.8)
        c.rect(5, 35, 13 + b, 39, 17 + b)                            # visor
        c.rect(9, 34, 19 + b, 37, 21 + b)                            # jaw guard
        c.rect(9, 26, 12 + b, 33, 12 + b)                            # helmet seam
        # arm (near side) + shoulder pad
        sa = {0: 4, 1: 0, 2: -4, 3: 0}.get(ph, 0)
        ax = 29 + sa // 2
        c.rect(1, ax, 29 + b, ax + 4, 40 + b)
        _plate(c, 2, ax, 35 + b, ax + 4, 38 + b)
        c.rect(4, ax, 37 + b, ax + 4, 37 + b)
        c.rect(3, ax, 41 + b, ax + 4, 44 + b)
        c.rect(7, ax - 1, 31 + b, ax, 34 + b)                        # wrist device
        _plate(c, 2, 27, 24 + b, 35, 29 + b)
        _plate(c, 9, 28, 30 + b, 34, 31 + b)

    # visor glints + scan line (forced colours, design coords)
    if direction == "down":
        for (x, y) in [(28, 14), (29, 14), (34, 15)]:
            c.px(x, y + b, "#6fb2a8")
        c.px(27, 16 + b, "#22524e", w=10)
    elif direction == "side":
        c.px(37, 14 + b, "#6fb2a8", w=2)
        c.px(36, 16 + b, "#22524e", w=3)
    img = c.render()
    if hd:
        # fine detail at HD: stitches on leather, rivets on plates, visor scanlines
        L = c.lab
        Hh, Ww = L.shape
        yy, xx = np.mgrid[0:Hh, 0:Ww]
        st = (L == 4) & ((xx + yy) % 4 == 0)
        img[st] = hx("#7a5a40")
        vs = (L == 5) & (yy % 3 == 0)
        img[vs] = hx("#1e4846")
        rng = np.random.default_rng(len(direction) * 11 + frame)
        n = rng.random((Hh, Ww))
        img[(L == 2) & (n > 0.97)] = hx("#6e6650")
        img[(L == 2) & (n > 0.995)] = hx("#4e3828")
        return ground_shadow(img, Ww / 2 - 0.5, 119, 26, 7)
    # weathering on bone plates: scratches + grime
    rng = np.random.default_rng(len(direction) * 11 + frame)
    n = rng.random((S, S))
    img[(c.lab == 2) & (n > 0.93)] = hx("#857c63")
    img[(c.lab == 2) & (n > 0.985)] = hx("#4e3828")
    img[(c.lab == 1) & (n > 0.94)] = hx("#33362a")
    # soft ground shadow
    sh = np.zeros_like(img)
    for y in range(54, S):
        for x in range(S):
            if ((x - 31.5) / 15) ** 2 + ((y - 59.5) / 4) ** 2 <= 1:
                sh[y, x] = (10, 8, 6, 90)
    a = img[:, :, 3:4] > 0
    return np.where(a, img, sh)


def gen_player64(hd=True):
    Z = S * 2 if hd else S
    sheet = np.zeros((Z * 3, Z * 5, 4), np.uint8)
    for r, d in enumerate(("down", "up", "side")):
        for f in range(5):
            sheet[r * Z:(r + 1) * Z, f * Z:(f + 1) * Z] = player_frame64(d, f, hd)
    return sheet
