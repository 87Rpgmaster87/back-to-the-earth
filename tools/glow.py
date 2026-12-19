"""Night bioluminescence masks for flora (after M87's neon references):
flora_<key>_glow.png = additive emissive layer, same frame layout as flora_<key>.png."""
import os
import numpy as np
from PIL import Image, ImageFilter

# species -> list of (neon colour, which pixels: 'hi' bright leaf tips, 'dark' trunk/stems, 'all')
GLOW = {
    "tree": [("#2ee6c8", "hi"), ("#a04cff", "dark")],
    "palm": [("#ff4fc8", "hi"), ("#38d6ff", "dark")],
    "treefern": [("#7dff4a", "hi"), ("#b84cff", "dark")],
    "stilt": [("#3fd0ff", "hi"), ("#3f7bff", "dark")],
    "bamboo": [("#5cff7a", "all")],
    "fig": [("#2ee6a8", "hi"), ("#c04cff", "dark")],
    "bush": [("#ff3fb4", "hi"), ("#9a4cff", "dark")],
    "leafy": [("#9dff3a", "hi"), ("#ff4fa8", "dark")],
    "fern": [("#4f8bff", "all")],
    "elephant": [("#38c8ff", "all")],
    "heliconia": [("#ff6a2e", "hi"), ("#c03cff", "dark")],
    "bromeliad": [("#ff3f9a", "all")],
    "pitcher": [("#b6ff3a", "all")],
    "fungus": [("#45e0ff", "hi"), ("#ff5ad0", "dark")],
    "horsetail": [("#5cff6a", "all")],
    "orchid": [("#a85cff", "all")],
    "boulder": [("#6aff8a", "hi")],
    "log": [("#3ff0ff", "hi")],
    "grass": [("#58ff80", "hi")],
    "pods": [("#ffd23a", "hi")],
    "spores": [("#3ff6ff", "all")],
    "splitleaf": [("#2ee6c8", "all")],
    "stump": [("#6aff6a", "hi")],
    "creeper": [("#ff4fc8", "hi"), ("#58ff80", "dark")],
    "liana": [("#3fd8ff", "all")],
    "x_titan": [("#2ee6c8", "hi"), ("#3f7bff", "dark")],
    "x_heliconia": [("#ff5a2e", "hi"), ("#c03cff", "dark")],
    "x_bromelie": [("#b04cff", "all")],
    "x_busch": [("#a85cff", "hi"), ("#ff4fc8", "dark")],
    "x_kapsel": [("#b6ff3a", "hi")],
    "x_schlund": [("#7dff4a", "hi"), ("#ff3f6a", "dark")],
    "x_nebel": [("#d8ffe0", "hi")],
    "x_knolle": [("#ffb23a", "hi"), ("#3fd8ff", "dark")],
    "x_tentakel": [("#ff4fe0", "all")],
    "x_koralle": [("#3ff6ff", "all")],
}


def hexrgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


def make_glow(src, dst, spec):
    im = np.asarray(Image.open(src).convert("RGBA")).astype(np.float32)
    a = im[..., 3] / 255.0
    lum = (im[..., 0] * 0.3 + im[..., 1] * 0.59 + im[..., 2] * 0.11) / 255.0
    solid = a > 0.5
    if not solid.any():
        Image.fromarray(np.zeros(im.shape, np.uint8)).save(dst)
        return
    lo, hi = np.percentile(lum[solid], 72), np.percentile(lum[solid], 97)
    rng = np.random.default_rng(len(src))
    dots = (rng.random(lum.shape) < 0.035) & solid & (lum > np.percentile(lum[solid], 50))
    out = np.zeros(im.shape[:2] + (3,), np.float32)
    for col, mode in spec:
        c = hexrgb(col)
        if mode == "hi":
            w = np.clip((lum - lo) / max(hi - lo, 1e-3), 0, 1) ** 1.3 * 0.8 + dots * 0.9
        elif mode == "dark":
            d0 = np.percentile(lum[solid], 25)
            w = np.clip((d0 - lum) / max(d0, 1e-3), 0, 1) * 0.35
        else:
            w = 0.12 + 0.75 * np.clip((lum - lo) / max(hi - lo, 1e-3), 0, 1) + dots * 0.6
        w = w * solid
        out += w[..., None] * c
    out = np.clip(out, 0, 255)
    core = Image.fromarray(out.astype(np.uint8), "RGB")
    halo = core.filter(ImageFilter.GaussianBlur(2.2))
    res = np.clip(np.asarray(core, np.float32) * 0.85 + np.asarray(halo, np.float32) * 1.1, 0, 255)
    alpha = np.clip(res.max(axis=2), 0, 255)
    rgba = np.dstack([res, alpha]).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(dst)


def gen_all(art_dir):
    for key, spec in GLOW.items():
        src = os.path.join(art_dir, "flora_%s.png" % key)
        if os.path.exists(src):
            make_glow(src, os.path.join(art_dir, "flora_%s_glow.png" % key), spec)
