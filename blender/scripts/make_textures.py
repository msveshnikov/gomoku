"""Paint every texture of Gomoku with numpy (system Python: numpy + pillow).

    python blender/scripts/make_textures.py [--only kaya,tatami]

Writes PNGs into assets/textures/. All tileable textures wrap on both axes (noise is built
from periodic octaves). Palette: warm natural materials (kaya, keyaki, rush, paper, clay),
plus a workshop set (brushed steel, oak, pegboard, brick).
"""
import os
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "textures")
os.makedirs(OUT, exist_ok=True)
ONLY = None
if "--only" in sys.argv:
    ONLY = set(sys.argv[sys.argv.index("--only") + 1].split(","))


def periodic_noise(h, w, cells, octaves=4, seed=0, cells_y=None):
    """Tileable value noise in [0,1]: sum of upsampled random grids with wrap-around."""
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32)
    amp, total = 1.0, 0.0
    cy0 = cells_y if cells_y is not None else cells
    for o in range(octaves):
        cx = cells * (2 ** o)
        cy = cy0 * (2 ** o)
        grid = rng.random((cy, cx)).astype(np.float32)
        ys = np.linspace(0, cy, h, endpoint=False)
        xs = np.linspace(0, cx, w, endpoint=False)
        y0 = np.floor(ys).astype(int)
        x0 = np.floor(xs).astype(int)
        fy = ys - y0
        fx = xs - x0
        fy = fy * fy * (3 - 2 * fy)
        fx = fx * fx * (3 - 2 * fx)
        y1 = (y0 + 1) % cy
        x1 = (x0 + 1) % cx
        a = grid[y0][:, x0]
        b = grid[y0][:, x1]
        c = grid[y1][:, x0]
        d = grid[y1][:, x1]
        top = a + (b - a) * fx[None, :]
        bot = c + (d - c) * fx[None, :]
        out += amp * (top + (bot - top) * fy[:, None])
        total += amp
        amp *= 0.5
    return out / total


def rgb(hexstr):
    hexstr = hexstr.lstrip("#")
    return np.array([int(hexstr[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)


def lerp(a, b, t):
    return a + (b - a) * t[..., None]


def save(name, img, alpha=None):
    img = np.clip(img, 0, 1)
    if img.ndim == 2:
        img = np.dstack([img] * 3)
    if alpha is not None:
        img = np.dstack([img, np.clip(alpha, 0, 1)])
    mode = "RGBA" if img.shape[2] == 4 else "RGB"
    Image.fromarray((img * 255 + 0.5).astype(np.uint8), mode).save(os.path.join(OUT, name))
    print("texture", name, img.shape)


def normal_from_height(hgt, strength=2.0):
    """Tangent-space normal map (OpenGL convention, +Y up) from a tileable height field."""
    dx = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * 0.5
    dy = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * 0.5
    nx = -dx * strength * hgt.shape[1] / 256
    ny = dy * strength * hgt.shape[0] / 256
    nz = np.ones_like(hgt)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.dstack([nx / ln * 0.5 + 0.5, ny / ln * 0.5 + 0.5, nz / ln * 0.5 + 0.5])


def want(name):
    return ONLY is None or name in ONLY


# ---------------------------------------------------------------- woods
def wood(h, w, base, dark, light, lines=60, wav=0.012, seed=1, figure=0.0, fine=0.5):
    """Straight-grain wood along V (rows = along the grain is vertical). Returns albedo, height."""
    y = np.arange(h)[:, None] / h
    x = np.arange(w)[None, :] / w
    n_big = periodic_noise(h, w, 3, 3, seed, cells_y=2)
    n_mid = periodic_noise(h, w, 8, 3, seed + 1, cells_y=3)
    warp = (n_big - 0.5) * wav * 6 + (n_mid - 0.5) * wav
    if figure > 0:
        warp += figure * np.sin(2 * np.pi * (y * 2 + n_big)) * 0.01
    u = (x + warp) * lines
    ring = u - np.floor(u)
    # latewood: a sharp dark band in each ring, plus a soft earlywood gradient
    late = np.exp(-((ring - 0.82) ** 2) / 0.004)
    early = ring ** 2
    rnd = periodic_noise(h, w, 64, 2, seed + 2, cells_y=4)
    pores = periodic_noise(h, w, 256, 1, seed + 3, cells_y=8)
    t = np.clip(0.18 * early + 0.7 * late * (0.6 + 0.4 * rnd), 0, 1)
    img = lerp(lerp(np.broadcast_to(light, (h, w, 3)), np.broadcast_to(base, (h, w, 3)), n_mid * 0.8 + 0.1),
               np.broadcast_to(dark, (h, w, 3)), t)
    img = img * (1 - fine * 0.08 * (pores[..., None] > 0.62))
    img = img * (0.94 + 0.1 * n_big[..., None])
    height = 1 - t * 0.7 - 0.15 * (pores > 0.62)
    return img.astype(np.float32), height.astype(np.float32)


def kaya():
    a, hgt = wood(1024, 1024, rgb("#e0b169"), rgb("#b47a35"), rgb("#f0cf8f"), lines=46, seed=11)
    save("kaya.png", a)
    save("kaya_n.png", normal_from_height(hgt, 0.8))


def keyaki():
    a, hgt = wood(1024, 1024, rgb("#7a3f22"), rgb("#3a1a0c"), rgb("#a2603a"), lines=22, wav=0.03,
                  seed=21, figure=1.0)
    save("keyaki.png", a)
    save("keyaki_n.png", normal_from_height(hgt, 1.0))


def cedar():
    """Pale hinoki/sugi for posts, lattice, ceiling."""
    a, hgt = wood(512, 512, rgb("#c99d6e"), rgb("#8d5d36"), rgb("#ddb88c"), lines=14, seed=31)
    save("cedar.png", a)


def oak():
    a, hgt = wood(1024, 1024, rgb("#a77a4b"), rgb("#5f3f22"), rgb("#c39a68"), lines=18, wav=0.02, seed=41)
    # workshop wear: dark stains, scratches across the grain
    h, w = 1024, 1024
    stains = periodic_noise(h, w, 4, 4, 42)
    a *= (1 - 0.35 * np.clip((stains - 0.6) * 4, 0, 1))[..., None]
    rng = np.random.default_rng(43)
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for _ in range(140):
        x0, y0 = rng.random() * w, rng.random() * h
        ang = rng.normal(0, 0.6) + np.pi / 2
        ln = rng.random() * 120 + 20
        col = tuple(int(c) for c in (rng.random() * 40 + 60, rng.random() * 30 + 40, 25))
        d.line([(x0, y0), (x0 + np.cos(ang) * ln, y0 + np.sin(ang) * ln)], fill=col, width=1)
    save("oak.png", np.asarray(im).astype(np.float32) / 255)
    save("oak_n.png", normal_from_height(hgt, 1.0))


def planks():
    """Dark floor boards, 4 planks across the tile, staggered butt joints."""
    h, w = 1024, 1024
    a, hgt = wood(h, w, rgb("#6b4428"), rgb("#2e1a0d"), rgb("#8a5d38"), lines=40, seed=51)
    x = np.arange(w)[None, :] / w
    y = np.arange(h)[:, None] / h
    plank = np.floor(x * 4)
    shade = periodic_noise(1, 64, 64, 1, 52)[0]
    tone = np.array([0.92, 1.05, 0.97, 1.08])[plank.astype(int) % 4]
    a *= tone[..., None]
    gap = np.minimum((x * 4) % 1, 1 - (x * 4) % 1)
    joint_y = (y + 0.37 * plank) % 1.0
    jgap = np.minimum(joint_y, 1 - joint_y)
    dark = np.clip(1 - gap / 0.006, 0, 1) + np.clip(1 - jgap / 0.003, 0, 1)
    a *= (1 - 0.75 * np.clip(dark, 0, 1))[..., None]
    save("planks.png", a)
    save("planks_n.png", normal_from_height(hgt - dark * 0.8, 1.2))


# ---------------------------------------------------------------- room
def tatami():
    """Woven rush: weft lines along U, warp threads every ~2.5 cm; tile = 0.45 m."""
    h, w = 1024, 1024
    y = np.arange(h)[:, None] / h
    x = np.arange(w)[None, :] / w
    rows = 72
    v = (y * rows) % 1.0
    bump = np.sin(np.pi * v) ** 0.6
    n = periodic_noise(h, w, 16, 4, 61, cells_y=72)
    straw = periodic_noise(h, w, 2, 3, 62, cells_y=36)
    col = lerp(np.broadcast_to(rgb("#9f9a55"), (h, w, 3)), np.broadcast_to(rgb("#cdbf7a"), (h, w, 3)),
               np.clip(straw * 1.2 - 0.1, 0, 1))
    warp = np.exp(-(((x * 18) % 1.0 - 0.5) ** 2) / 0.002)
    col = col * (0.7 + 0.3 * bump[..., None]) * (0.92 + 0.12 * n[..., None])
    col = col * (1 - 0.12 * warp[..., None])
    save("tatami.png", col)
    save("tatami_n.png", normal_from_height(bump * 0.8 + n * 0.2 - warp * 0.2, 1.5))


def heri():
    """Tatami border cloth: dark indigo-black with a fine weave."""
    h, w = 256, 256
    n = periodic_noise(h, w, 64, 2, 71)
    y = np.arange(h)[:, None]
    x = np.arange(w)[None, :]
    weave = ((x + y) % 4 < 2).astype(np.float32)
    col = np.broadcast_to(rgb("#1d2430"), (h, w, 3)) * (0.85 + 0.15 * weave[..., None] + 0.1 * n[..., None])
    save("heri.png", col)


def paper():
    """Washi: warm white with long fibres (shoji, andon)."""
    h, w = 512, 512
    n = periodic_noise(h, w, 8, 5, 81)
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(82)
    for _ in range(500):
        x0, y0 = rng.random() * w, rng.random() * h
        pts = [(x0, y0)]
        ang = rng.random() * 6.28
        for _k in range(6):
            ang += rng.normal(0, 0.5)
            x0 += np.cos(ang) * 8
            y0 += np.sin(ang) * 8
            pts.append((x0, y0))
        d.line(pts, fill=int(rng.random() * 120 + 60), width=1)
    fib = np.asarray(im.filter(ImageFilter.GaussianBlur(0.6))).astype(np.float32) / 255
    col = np.broadcast_to(rgb("#f3ecdc"), (h, w, 3)) * (0.93 + 0.07 * n[..., None]) * (1 - 0.06 * fib[..., None])
    save("paper.png", col)


def plaster():
    """Clay wall (tsuchikabe): ochre with fine straw flecks."""
    h, w = 1024, 1024
    n = periodic_noise(h, w, 6, 6, 91)
    n2 = periodic_noise(h, w, 64, 2, 92)
    col = lerp(np.broadcast_to(rgb("#a88a63"), (h, w, 3)), np.broadcast_to(rgb("#c6ab82"), (h, w, 3)), n)
    rng = np.random.default_rng(93)
    im = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for _ in range(1600):
        x0, y0 = rng.random() * w, rng.random() * h
        ang = rng.random() * 6.28
        ln = rng.random() * 9 + 3
        c = int(rng.random() * 60 + 150)
        d.line([(x0, y0), (x0 + np.cos(ang) * ln, y0 + np.sin(ang) * ln)], fill=(c, int(c * 0.85), int(c * 0.55)))
    col = np.asarray(im).astype(np.float32) / 255 * (0.95 + 0.08 * n2[..., None])
    save("plaster.png", col)
    save("plaster_n.png", normal_from_height(n * 0.6 + n2 * 0.4, 2.0))


def scroll():
    """Hanging scroll: ink-wash mountains, a pine, a red seal (non-tiling, 512×1024)."""
    h, w = 1024, 512
    x = np.arange(w)[None, :] / w
    y = np.arange(h)[:, None] / h
    n = periodic_noise(h, w, 6, 5, 101)
    col = np.broadcast_to(rgb("#efe4c8"), (h, w, 3)) * (0.94 + 0.06 * n[..., None])
    ink = np.zeros((h, w), np.float32)
    rng = np.random.default_rng(102)
    for layer, (base, amp, dens) in enumerate([(0.42, 0.16, 0.25), (0.55, 0.12, 0.45), (0.68, 0.08, 0.7)]):
        prof = periodic_noise(1, w, 3 + layer, 4, 103 + layer)[0]
        ridge = base + amp * (1.0 - prof * 2.2) + 0.05 * np.sin(x[0] * 7 + layer)
        mask = (y > ridge[None, :]).astype(np.float32)
        fade = np.clip(1 - (y - ridge[None, :]) * (5 - layer), 0, 1)
        ink = np.maximum(ink, mask * fade * dens * (0.7 + 0.3 * n))
    # mist band
    ink *= 1 - 0.8 * np.exp(-((y - 0.62) ** 2) / 0.002)
    # pine branch top-left
    im = Image.fromarray((ink * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    pts = [(30, 250), (120, 230), (190, 260), (250, 245)]
    d.line(pts, fill=230, width=7)
    for px, py in pts[1:]:
        for k in range(14):
            a = rng.random() * 6.28
            d.line([(px, py), (px + np.cos(a) * 26, py + np.sin(a) * 14 - 6)], fill=200, width=2)
    # calligraphy column on the right
    cx = 430
    for k in range(6):
        cy = 120 + k * 62
        for s in range(4):
            x0 = cx + rng.normal(0, 10)
            y0 = cy + rng.normal(0, 10)
            d.line([(x0 - 14, y0), (x0 + 14, y0 + rng.normal(0, 6))], fill=255, width=6)
            d.line([(x0, y0 - 16), (x0 + rng.normal(0, 5), y0 + 18)], fill=255, width=5)
    ink = np.asarray(im.filter(ImageFilter.GaussianBlur(1.0))).astype(np.float32) / 255
    col = col * (1 - 0.85 * ink[..., None])
    # red seal
    sx, sy = 420, 560
    seal = (np.abs(x * w - sx) < 22) & (np.abs(y * h - sy) < 22)
    col = np.where(seal[..., None], rgb("#b3261e") * (0.85 + 0.15 * n[..., None]), col)
    save("scroll.png", col)


def cushion():
    """Zabuton fabric: indigo with a white sashiko asanoha-like lattice."""
    h, w = 512, 512
    im = Image.new("RGB", (w, h), (34, 52, 92))
    d = ImageDraw.Draw(im)
    step = 64
    for i in range(-1, w // step + 2):
        for j in range(-1, h // step + 2):
            cx, cy = i * step, j * step
            for a in range(6):
                ang = a * np.pi / 3
                d.line([(cx, cy), (cx + np.cos(ang) * step * 0.58, cy + np.sin(ang) * step * 0.58)],
                       fill=(205, 210, 220), width=2)
    n = periodic_noise(h, w, 32, 3, 111)
    col = np.asarray(im.filter(ImageFilter.GaussianBlur(0.7))).astype(np.float32) / 255
    col *= (0.88 + 0.14 * n[..., None])
    save("cushion.png", col)


# ---------------------------------------------------------------- workshop
def steel():
    """Brushed steel plate with faint scratches."""
    h, w = 1024, 1024
    brush = periodic_noise(h, w, 1, 2, 121, cells_y=256)
    n = periodic_noise(h, w, 4, 5, 122)
    col = np.broadcast_to(rgb("#9aa0a6"), (h, w, 3)) * (0.86 + 0.14 * brush[..., None]) * (0.92 + 0.1 * n[..., None])
    rng = np.random.default_rng(123)
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    for _ in range(260):
        x0, y0 = rng.random() * w, rng.random() * h
        a = rng.random() * 6.28
        ln = rng.random() * 70 + 10
        d.line([(x0, y0), (x0 + np.cos(a) * ln, y0 + np.sin(a) * ln)], fill=int(rng.random() * 120 + 80))
    sc = np.asarray(im).astype(np.float32) / 255
    col = col * (1 + 0.12 * sc[..., None])
    save("steel.png", col)
    save("steel_n.png", normal_from_height(brush * 0.3 - sc * 0.3, 1.0))


def pegboard():
    h, w = 512, 512
    n = periodic_noise(h, w, 8, 4, 131)
    col = np.broadcast_to(rgb("#9b7752"), (h, w, 3)) * (0.9 + 0.12 * n[..., None])
    y = (np.arange(h)[:, None] % 64) - 32
    x = (np.arange(w)[None, :] % 64) - 32
    r = np.sqrt(x * x + y * y)
    hole = np.clip((7.5 - r) / 1.5, 0, 1)
    rim = np.clip(1 - np.abs(r - 8.5) / 1.2, 0, 1)
    col = col * (1 - 0.85 * hole[..., None]) * (1 - 0.1 * rim[..., None])
    save("pegboard.png", col)


def brick():
    """Old red brick, 4 courses per tile, running bond, light mortar."""
    h, w = 1024, 1024
    y = np.arange(h)[:, None] / h
    x = np.arange(w)[None, :] / w
    course = np.floor(y * 8)
    xs = (x * 4 + 0.5 * (course % 2)) % 1.0
    ys = (y * 8) % 1.0
    mortar = (np.minimum(xs, 1 - xs) < 0.025) | (np.minimum(ys, 1 - ys) < 0.06)
    bid = (np.floor(x * 4 + 0.5 * (course % 2)) * 7 + course * 13) % 9
    n = periodic_noise(h, w, 8, 5, 141)
    tone = 0.75 + bid / 9 * 0.35
    col = lerp(np.broadcast_to(rgb("#8a3b26"), (h, w, 3)), np.broadcast_to(rgb("#b4593a"), (h, w, 3)), n)
    col = col * tone[..., None]
    col = np.where(mortar[..., None], rgb("#b9ab95") * (0.8 + 0.2 * n[..., None]), col)
    save("brick.png", col)
    save("brick_n.png", normal_from_height(np.where(mortar, 0.0, 0.6 + 0.4 * n), 2.5))


def concrete():
    h, w = 512, 512
    n = periodic_noise(h, w, 4, 6, 151)
    n2 = periodic_noise(h, w, 64, 2, 152)
    col = np.broadcast_to(rgb("#6d6b66"), (h, w, 3)) * (0.8 + 0.25 * n[..., None]) * (0.95 + 0.08 * n2[..., None])
    save("concrete.png", col)


# ---------------------------------------------------------------- pieces
def shell():
    """White clamshell stone: fine curved growth stripes (planar UV over the stone, centre 0.5)."""
    h, w = 512, 512
    y = np.arange(h)[:, None] / h
    x = np.arange(w)[None, :] / w
    n = periodic_noise(h, w, 4, 4, 161)
    d = np.sqrt((x - 0.5) ** 2 + (y + 0.6) ** 2)  # arcs centred below the stone
    stripes = 0.5 + 0.5 * np.sin(d * 260 + n * 6)
    col = np.broadcast_to(rgb("#f4f1ea"), (h, w, 3)) * (0.96 + 0.04 * stripes[..., None])
    col = col * (0.985 + 0.02 * n[..., None])
    save("shell.png", col)


def slate():
    h, w = 512, 512
    n = periodic_noise(h, w, 16, 4, 171)
    col = np.broadcast_to(rgb("#1b1d1f"), (h, w, 3)) * (0.9 + 0.2 * n[..., None])
    save("slate.png", col)


def noise():
    h, w = 512, 512
    n = periodic_noise(h, w, 8, 6, 181)
    save("noise.png", n)


ALL = [kaya, keyaki, cedar, oak, planks, tatami, heri, paper, plaster, scroll, cushion, steel, pegboard,
       brick, concrete, shell, slate, noise]

if __name__ == "__main__":
    for f in ALL:
        if want(f.__name__):
            f()
