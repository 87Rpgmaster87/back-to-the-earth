"""'Jäger' HD – 128x128 frames (shown at 0.25 scale ≈ 32 world px).

Slim, anatomical build: bone-plate armour over olive undersuit, teal visor, leather
harness, pouches, knife (after M87's concept art). Rows: down, up, side(right); 5 frames
(idle + 4 walk).
"""
import math

import numpy as np

from gen_art import hx
from hd import HDCanvas, ground_shadow

S = 128
CX = 64
FOOT = 120

SUIT, PLATE, BOOT, LEATHER, VISOR, WRAP, METAL, PLATE2, SKIN = range(1, 10)


def _parts(c):
    c.part(SUIT, "#1c1e16", "#2d3023", "#40432f")
    c.part(PLATE, "#7a725c", "#a69d83", "#cbc1a5")
    c.part(BOOT, "#151310", "#25211c", "#363029")
    c.part(LEATHER, "#3a2a1d", "#56402d", "#73563d")
    c.part(VISOR, "#163a38", "#275e59", "#3f8a82")
    c.part(WRAP, "#2e2e1f", "#44442f", "#5a5a40")
    c.part(METAL, "#3e4446", "#62696c", "#959c9f")
    c.part(PLATE2, "#5e5644", "#7c725a", "#978d71")


def _leg_front(c, x, hip_y, lift, front=True):
    knee_y = 94 - lift * 0.6
    foot_y = FOOT - 4 - lift
    c.seg(SUIT, x, hip_y, x - 0.5, knee_y, 6.0, 5.0)              # thigh
    c.seg(SUIT, x - 0.5, knee_y, x - 0.5, foot_y - 3, 4.6, 3.8)   # shin
    c.disc(PLATE, x - 0.5, knee_y, 5.4, 4.4)                       # knee cap
    c.poly(PLATE, [(x - 5, knee_y + 6), (x + 4, knee_y + 6), (x + 3.5, foot_y - 4), (x - 4.5, foot_y - 4)])  # shin guard
    c.rect(LEATHER, x - 5, int(knee_y + 13), x + 3, int(knee_y + 14))
    c.disc(BOOT, x - 0.5, foot_y + 1, 6.2, 4.6)                    # boot
    c.rect(BOOT, x - 6, int(foot_y - 2), x + 5, int(foot_y + 1))
    if front:
        c.disc(PLATE2, x - 0.5, foot_y + 1.5, 3.4, 2.0)            # toe cap
    c.line("#0e0c0a", [(x - 6, foot_y + 5), (x + 5, foot_y + 5)])  # sole


def _arm_front(c, sx, sy, swing, side):
    ex, ey = sx + side * 1.5, sy + 17 + swing * 0.3
    hx_, hy = sx + side * 2.0 + swing * 0.2, sy + 33 + swing
    c.seg(SUIT, sx, sy, ex, ey, 4.6, 4.0)                           # upper arm
    c.seg(SUIT, ex, ey, hx_, hy, 4.0, 3.4)                          # forearm
    c.seg(PLATE, ex + side * 0.2, ey + 4, hx_, hy - 4, 4.4, 4.0)    # bracer
    c.rect(LEATHER, int(min(ex, hx_) - 4), int(ey + 8), int(max(ex, hx_) + 4), int(ey + 9))
    c.disc(BOOT, hx_, hy + 2, 4.0, 4.6)                             # glove


def frame(direction, f):
    c = HDCanvas(S, S, 1.0)
    _parts(c)
    walk = f > 0
    ph = (f - 1) % 4 if walk else -1
    bob = 1.5 if ph in (0, 2) else 0.0
    lift_l = 6 if ph == 0 else 0
    lift_r = 6 if ph == 2 else 0
    sw = {0: 5, 2: -5}.get(ph, 0)

    if direction in ("down", "up"):
        front = direction == "down"
        _leg_front(c, CX - 8, 72 + bob, lift_l, front)
        _leg_front(c, CX + 8, 72 + bob, lift_r, front)
        # torso (tapered)
        c.poly(SUIT, [(CX - 17, 38 + bob), (CX + 17, 38 + bob), (CX + 13, 66 + bob), (CX + 12, 74 + bob),
                      (CX - 12, 74 + bob), (CX - 13, 66 + bob)])
        if front:
            c.poly(PLATE, [(CX - 12, 42 + bob), (CX + 12, 42 + bob), (CX + 13, 52 + bob), (CX, 59 + bob), (CX - 13, 52 + bob)])
            c.poly(PLATE2, [(CX - 9, 60 + bob), (CX + 9, 60 + bob), (CX + 8, 64 + bob), (CX - 8, 64 + bob)])
            c.line("#5e5644", [(CX, 43 + bob), (CX, 57 + bob)])
            for sx in (-15, 15):                                    # harness straps
                c.seg(LEATHER, CX + sx, 38 + bob, CX + sx * 0.8, 66 + bob, 1.6, 1.6)
                c.disc(METAL, CX + sx * 0.93, 50 + bob, 1.5)
            c.rect(LEATHER, CX - 14, int(66 + bob), CX + 14, int(70 + bob))          # belt
            c.rect(METAL, CX - 3, int(66 + bob), CX + 2, int(70 + bob))             # buckle
            for px0 in (-14, -8, 6, 11):                            # pouches
                c.rect(LEATHER, CX + px0, int(70 + bob), CX + px0 + 4, int(77 + bob))
                c.rect(PLATE2, CX + px0, int(70 + bob), CX + px0 + 4, int(71 + bob))
            c.poly(PLATE, [(CX - 5, 71 + bob), (CX + 5, 71 + bob), (CX + 4, 84 + bob), (CX, 87 + bob), (CX - 4, 84 + bob)])  # tabard
            c.disc(WRAP, CX, 34 + bob, 10, 5)                       # scarf
            c.poly(WRAP, [(CX - 4, 36 + bob), (CX + 2, 36 + bob), (CX - 1, 46 + bob), (CX - 5, 44 + bob)])
        else:
            c.poly(WRAP, [(CX - 13, 40 + bob), (CX + 13, 40 + bob), (CX + 11, 60 + bob), (CX - 11, 60 + bob)])
            c.seg(LEATHER, CX - 14, 62 + bob, CX + 13, 40 + bob, 2.0, 2.0)          # diagonal strap
            c.rect(LEATHER, CX - 14, int(64 + bob), CX + 14, int(67 + bob))          # belt
            c.seg(LEATHER, CX - 13, 63 + bob, CX - 5, 63 + bob, 1.8, 1.8)            # knife grip
            c.poly(METAL, [(CX - 5, 61.5 + bob), (CX + 12, 62 + bob), (CX + 15, 63 + bob), (CX - 5, 64.5 + bob)])  # blade
            for i, x0 in enumerate((-13, -4, 5)):                   # armoured skirt
                c.poly(PLATE, [(CX + x0, 68 + bob), (CX + x0 + 8, 68 + bob), (CX + x0 + 7.5, 82 + bob), (CX + x0 + 4, 85 + bob), (CX + x0 + 0.5, 82 + bob)])
            c.disc(WRAP, CX, 34 + bob, 10, 5)
        # arms + pauldrons
        _arm_front(c, CX - 19, 42 + bob, -sw if front else sw, -1)
        _arm_front(c, CX + 19, 42 + bob, sw if front else -sw, 1)
        for sx in (-1, 1):
            c.disc(PLATE, CX + sx * 18, 40 + bob, 7.0, 4.6)
            c.disc(PLATE2, CX + sx * 19, 45 + bob, 5.4, 2.6)
        # helmet
        c.disc(PLATE, CX, 21 + bob, 9.5, 10.5)
        if front:
            c.poly(VISOR, [(CX - 9, 17 + bob), (CX + 9, 17 + bob), (CX + 8, 23 + bob), (CX - 8, 23 + bob)])
            c.poly(PLATE2, [(CX - 6, 25 + bob), (CX + 6, 25 + bob), (CX + 4, 30 + bob), (CX - 4, 30 + bob)])  # jaw
            c.rect(PLATE2, CX - 1, int(11 + bob), CX, int(16 + bob))                 # crest
            c.hpx(CX - 6, int(18 + bob), "#7cc0b6")
            c.hpx(CX - 5, int(18 + bob), "#7cc0b6")
            c.hpx(CX + 4, int(19 + bob), "#6aa8a0")
            for yv in (19, 21):
                c.line("#1d4a46", [(CX - 8, yv + bob), (CX + 7, yv + bob)])
        else:
            c.line("#6e6650", [(CX, 12 + bob), (CX, 30 + bob)])
            c.line("#6e6650", [(CX - 8, 26 + bob), (CX + 8, 26 + bob)])
    else:  # side (facing right)
        st = {0: 7, 1: 0, 2: -7, 3: 0}.get(ph, 0)
        # far leg
        for (s_, pid_k) in ((-st, PLATE2), (st, PLATE)):
            hip = (CX - 1, 72 + bob)
            knee = (CX + 1 + s_ * 0.6, 94)
            foot = (CX - 1 + s_, FOOT - 4)
            c.seg(SUIT, *hip, *knee, 6.0, 5.0)
            c.seg(SUIT, *knee, *foot, 4.6, 3.8)
            c.disc(pid_k, knee[0] + 2, knee[1], 4.0, 4.6)
            c.seg(pid_k, knee[0] + 2.5, knee[1] + 6, foot[0] + 2.5, foot[1] - 4, 3.0, 2.6)
            c.disc(BOOT, foot[0] + 2, foot[1] + 1, 7.0, 4.4)
            c.line("#0e0c0a", [(foot[0] - 5, foot[1] + 5), (foot[0] + 8, foot[1] + 5)])
        # torso (profile)
        c.poly(SUIT, [(CX - 9, 38 + bob), (CX + 8, 38 + bob), (CX + 9, 60 + bob), (CX + 7, 74 + bob), (CX - 8, 74 + bob), (CX - 10, 60 + bob)])
        c.poly(PLATE, [(CX + 2, 42 + bob), (CX + 9, 43 + bob), (CX + 10, 56 + bob), (CX + 4, 59 + bob)])
        c.rect(LEATHER, CX - 15, int(46 + bob), CX - 9, int(64 + bob))               # back pack/pouches
        c.rect(PLATE2, CX - 15, int(46 + bob), CX - 9, int(47 + bob))
        c.rect(LEATHER, CX - 9, int(66 + bob), CX + 8, int(70 + bob))                # belt
        c.rect(METAL, CX + 5, int(66 + bob), CX + 7, int(70 + bob))
        c.poly(PLATE, [(CX - 11, 70 + bob), (CX - 4, 70 + bob), (CX - 5, 85 + bob), (CX - 11, 83 + bob)])  # rear tabard
        c.poly(PLATE, [(CX + 3, 71 + bob), (CX + 8, 71 + bob), (CX + 7, 83 + bob), (CX + 4, 84 + bob)])
        c.disc(WRAP, CX, 34 + bob, 7, 5)
        # helmet profile
        c.disc(PLATE, CX, 21 + bob, 9.5, 10.5)
        c.poly(VISOR, [(CX + 3, 16 + bob), (CX + 10, 17 + bob), (CX + 10, 23 + bob), (CX + 3, 23 + bob)])
        c.poly(PLATE2, [(CX + 2, 25 + bob), (CX + 8, 25 + bob), (CX + 6, 30 + bob), (CX + 1, 30 + bob)])
        c.line("#6e6650", [(CX - 8, 15 + bob), (CX + 2, 15 + bob)])
        c.hpx(CX + 7, int(18 + bob), "#7cc0b6")
        c.hpx(CX + 8, int(18 + bob), "#7cc0b6")
        # near arm
        sa = -st * 0.8
        sh = (CX - 1, 42 + bob)
        el = (CX + sa * 0.4, 59 + bob)
        hd_ = (CX + sa, 74 + bob)
        c.seg(SUIT, *sh, *el, 4.6, 4.0)
        c.seg(SUIT, *el, *hd_, 4.0, 3.4)
        c.seg(PLATE, el[0], el[1] + 4, hd_[0], hd_[1] - 4, 4.3, 3.9)
        c.disc(METAL, el[0] + 4, el[1] + 7, 2.2, 2.6)                                # wrist device
        c.disc(BOOT, hd_[0], hd_[1] + 2, 4.0, 4.4)
        c.disc(PLATE, CX - 1, 41 + bob, 6.6, 4.6)
        c.disc(PLATE2, CX - 1, 46 + bob, 5.0, 2.6)

    img = c.render(radius=4.0)
    L = c.lab
    yy, xx = np.mgrid[0:S, 0:S]
    img[(L == LEATHER) & ((xx * 2 + yy) % 5 == 0)] = hx("#7a5c42")       # stitching
    n = np.random.default_rng(len(direction) * 11 + f).random((S, S))
    img[(L == PLATE) & (n > 0.975)] = hx("#6e6650")                      # scratches
    img[(L == PLATE) & (n > 0.996)] = hx("#4e3828")
    img[(L == SUIT) & (n > 0.97)] = hx("#24261c")
    return ground_shadow(img, CX - 0.5, FOOT, 22, 5)


def gen_player_hd():
    sheet = np.zeros((S * 3, S * 5, 4), np.uint8)
    for r, d in enumerate(("down", "up", "side")):
        for f in range(5):
            sheet[r * S:(r + 1) * S, f * S:(f + 1) * S] = frame(d, f)
    return sheet
