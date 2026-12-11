"""The playing set: goban, bowls, pieces, workshop board and parts trays. All procedural.

    blender -b --factory-startup -P blender/scripts/build_set.py -- [--only goban,pieces] [--no-render]

Scale: 1 unit = one grid spacing (2.2 cm). Blender Z up, front (player side) = -Y (Godot +Z).
Output: assets/models/<name>.gltf (+ .bin; textures shared in assets/textures), renders/set/<name>.png

Nodes the game relies on:
  goban:        board_top (material board_top: UV 0..1 = the whole top face, half-size HB), body, legs
  steel_board:  board_top (material board_top_steel), plate, bolts
  goke:         goke_bowl, goke_lid, empty FILL (heap centre, radius in its custom prop)
  tray:         tray, empty FILL
  pieces:       stone, nut, bolt, marble, gem, bezel  (pivot = centre of the contact point, z=0 on the board)
"""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
import lib_geo as G  # noqa: E402
import lib_render as R  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ONLY = set(ARGS[ARGS.index("--only") + 1].split(",")) if "--only" in ARGS else None
RENDER = "--no-render" not in ARGS

OUT = os.path.join(G.ROOT, "assets", "models")
REN = os.path.join(G.ROOT, "renders", "set")
os.makedirs(REN, exist_ok=True)

# board dimensions (shared with the game through assets/levels/set.json)
HB = 8.6          # half size of the board top
GRID = 7          # lines at -7..7
THICK = 7.4       # board body thickness
LEG_H = 4.2
TOP = LEG_H + THICK
STEEL_T = 1.1     # steel plate thickness


def mats():
    return {
        "board_top": G.mat("board_top", "kaya.png", rough=0.45),
        "kaya": G.mat("kaya", "kaya.png", (0.93, 0.88, 0.82, 1), rough=0.5),
        "keyaki": G.mat("keyaki", "keyaki.png", rough=0.32),
        "keyaki_in": G.mat("keyaki_in", "keyaki.png", (0.55, 0.5, 0.48, 1), rough=0.6),
        "slate": G.mat("slate", "slate.png", rough=0.32),
        "shell": G.mat("shell", "shell.png", rough=0.22),
        "brass": G.mat("brass", None, (0.86, 0.62, 0.28, 1), rough=0.28, metal=1.0),
        "steel_dark": G.mat("steel_dark", None, (0.2, 0.21, 0.23, 1), rough=0.35, metal=1.0),
        "steel": G.mat("steel", "steel.png", rough=0.35, metal=0.9),
        "board_top_steel": G.mat("board_top_steel", "steel.png", rough=0.32, metal=0.9),
        "glass": G.mat("glass", None, (0.1, 0.12, 0.2, 1), rough=0.05),
        "gem": G.mat("gem", None, (0.5, 0.2, 0.7, 1), rough=0.05),
        "gold": G.mat("gold", None, (0.95, 0.72, 0.3, 1), rough=0.22, metal=1.0),
        "rubber": G.mat("rubber", None, (0.05, 0.05, 0.05, 1), rough=0.9),
    }


def obj(name, bm, mat_list, parent=None, smooth=True, loc=(0, 0, 0)):
    o = G.mesh_obj(name, bm, mat_list, parent=parent, loc=loc, smooth=smooth)
    return o


# ------------------------------------------------------------------ goban
def leg_profile():
    """Gardenia-fruit leg (kuchinashi): a neck under the board, a ribbed bulb, a small foot."""
    pts = []
    for i in range(25):
        t = i / 24  # 0 = floor, 1 = under the board
        z = t * LEG_H
        if t < 0.08:
            r = 1.05 + t / 0.08 * 0.15
        elif t < 0.62:
            u = (t - 0.08) / 0.54
            r = 1.2 + 0.55 * math.sin(math.pi * u) ** 0.8
        elif t < 0.85:
            u = (t - 0.62) / 0.23
            r = 1.2 - 0.5 * math.sin(math.pi * u * 0.5)
        else:
            u = (t - 0.85) / 0.15
            r = 0.72 + 0.5 * u ** 1.5
        pts.append((r, z))
    return [(0, 0)] + pts + [(0, LEG_H)]


def build_goban(M):
    root = G.empty("goban")
    # body: box with a soft bevel; top face gets its own material/UV
    bm = bmesh.new()
    G.bm_box(bm, 2 * HB, 2 * HB, THICK, center=(0, 0, LEG_H), mat_index=1)
    G.box_uv(bm, scale=18.0)
    body = obj("body", bm, [M["board_top"], M["kaya"]], root, smooth=False)
    G.bevel_obj(body, width=0.22, segments=3, angle=60)
    G.weighted_normals(body)
    # top face: separate thin quad exactly at TOP with UV 0..1 (the grid shader relies on it)
    bm = bmesh.new()
    v = [bm.verts.new((x, y, TOP + 0.002)) for x, y in ((-HB + 0.2, -HB + 0.2), (HB - 0.2, -HB + 0.2),
                                                         (HB - 0.2, HB - 0.2), (-HB + 0.2, HB - 0.2))]
    f = bm.faces.new(v)
    uv = bm.loops.layers.uv.verify()
    for lp in f.loops:
        co = lp.vert.co
        lp[uv].uv = ((co.x + HB) / (2 * HB), (co.y + HB) / (2 * HB))
    obj("board_top", bm, [M["board_top"]], root, smooth=False)
    # legs
    for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        bm = bmesh.new()
        G.bm_lathe(bm, leg_profile(), segs=36, uv_mode="cyl", uv_scale=6,
                   radial=lambda th, i_, r, z: r * (1 + 0.07 * math.cos(6 * th) * math.sin(math.pi * min(z / (LEG_H * 0.62), 1))))
        obj("leg_%d" % i, bm, [M["kaya"]], root, loc=(sx * (HB - 2.6), sy * (HB - 2.6), 0))
    return root


# ------------------------------------------------------------------ steel board (workshop)
def build_steel_board(M):
    root = G.empty("steel_board")
    bm = bmesh.new()
    G.bm_box(bm, 2 * HB, 2 * HB, STEEL_T, center=(0, 0, 0.35), mat_index=0)
    G.box_uv(bm, scale=16.0)
    plate = obj("plate", bm, [M["steel"]], root, smooth=False)
    G.bevel_obj(plate, width=0.18, segments=2, angle=60)
    G.weighted_normals(plate)
    top = 0.35 + STEEL_T
    bm = bmesh.new()
    v = [bm.verts.new((x, y, top + 0.002)) for x, y in ((-HB + 0.15, -HB + 0.15), (HB - 0.15, -HB + 0.15),
                                                         (HB - 0.15, HB - 0.15), (-HB + 0.15, HB - 0.15))]
    f = bm.faces.new(v)
    uv = bm.loops.layers.uv.verify()
    for lp in f.loops:
        co = lp.vert.co
        lp[uv].uv = ((co.x + HB) / (2 * HB), (co.y + HB) / (2 * HB))
    obj("board_top", bm, [M["board_top_steel"]], root, smooth=False)
    # corner socket-head bolts and rubber feet
    for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        bm = bmesh.new()
        G.bm_lathe(bm, [(0, 0), (0.5, 0), (0.55, 0.05), (0.55, 0.22), (0.48, 0.3), (0.25, 0.3), (0.25, 0.18),
                        (0, 0.18)], segs=24, radial=lambda th, i_, r, z: (G.hex_radius(th, 0.42) if i_ >= 6 else r))
        obj("bolt_%d" % i, bm, [M["steel_dark"]], root, loc=(sx * (HB - 0.75), sy * (HB - 0.75), top - 0.02))
        bm = bmesh.new()
        G.bm_cyl(bm, 0.9, 0.36, center=(0, 0, 0), segs=20)
        obj("foot_%d" % i, bm, [M["rubber"]], root, loc=(sx * (HB - 1.6), sy * (HB - 1.6), 0))
    return root


# ------------------------------------------------------------------ bowls
def build_goke(M):
    root = G.empty("goke")
    # bowl: outside up, then inside down (one closed lathe)
    prof = [(0, 0.0), (2.05, 0.0), (2.35, 0.12), (2.9, 0.8), (3.2, 1.7), (3.15, 2.5), (2.85, 3.15), (2.7, 3.32),
            (2.55, 3.3), (2.62, 3.05), (2.85, 2.4), (2.85, 1.7), (2.5, 0.95), (1.6, 0.55), (0, 0.5)]
    bm = bmesh.new()
    G.bm_lathe(bm, prof, segs=48, uv_mode="cyl", uv_scale=8)
    bowl = obj("goke_bowl", bm, [M["keyaki"]], root)
    # lid: lies upside down next to the bowl (it holds captured stones in real games)
    lid = [(0, 0.0), (1.4, 0.0), (1.55, 0.18), (2.6, 0.55), (3.2, 1.05), (3.3, 1.25), (3.15, 1.28), (3.05, 1.12),
           (2.45, 0.7), (1.3, 0.38), (0, 0.33)]
    bm = bmesh.new()
    G.bm_lathe(bm, lid, segs=48, uv_mode="cyl", uv_scale=8)
    obj("goke_lid", bm, [M["keyaki"]], root, loc=(6.9, 1.2, 0))
    f = G.empty("FILL", (0, 0, 1.3), root)
    f["radius"] = 2.5
    f["height"] = 2.1
    return root


def build_tray(M):
    root = G.empty("tray")
    prof = [(0, 0), (2.9, 0), (3.2, 0.1), (3.35, 0.9), (3.45, 1.0), (3.25, 1.02), (3.05, 0.3), (2.8, 0.22), (0, 0.22)]
    bm = bmesh.new()
    G.bm_lathe(bm, prof, segs=48, uv_mode="planar", uv_scale=8)
    obj("tray_dish", bm, [M["steel"]], root)
    f = G.empty("FILL", (0, 0, 0.3), root)
    f["radius"] = 2.6
    f["height"] = 1.0
    return root


# ------------------------------------------------------------------ pieces
def stone_profile(R=0.47, H=0.2, n=14, e=1.75):
    pts = []
    for i in range(n + 1):
        z = -H + 2 * H * i / n
        u = abs(z) / H
        r = R * max(0.0, 1 - u ** e) ** (1 / e)
        pts.append((r, z + H))
    pts[0] = (0, 0)
    pts[-1] = (0, 2 * H)
    return pts


def hex_piece_radial(af, chamfer_r, chamfer_rows):
    def f(th, i, r, z):
        h = G.hex_radius(th, af)
        if i in chamfer_rows:
            return min(h, chamfer_r)
        return h if r > 0.3 else r
    return f


def build_pieces(M):
    root = G.empty("pieces")
    # stone (one mesh for both colours; the game swaps the material)
    bm = bmesh.new()
    G.bm_lathe(bm, stone_profile(), segs=40, uv_mode="planar", uv_scale=0.94)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        for lp in f.loops:
            lp[uv].uv = (lp[uv].uv.x + 0.5, lp[uv].uv.y + 0.5)
    obj("stone", bm, [M["shell"]], root, loc=(0, 0, 0))
    # hex nut (brass), chamfered both sides
    af, t, hole = 0.8, 0.34, 0.2
    outer = [(0.40, 0.0), (0.46, 0.05), (0.46, t - 0.05), (0.40, t)]
    inner = [(hole + 0.03, t), (hole, t - 0.04), (hole, 0.04), (hole + 0.03, 0.0)]
    bm = bmesh.new()
    prof = outer + inner + [outer[0]]
    rings = prof[:-1]
    # build manually: a closed ring loop -> lathe with the first point repeated
    G.bm_lathe(bm, prof, segs=48, uv_mode="planar", uv_scale=1.0,
               radial=lambda th, i, r, z: (min(G.hex_radius(th, af), 0.42) if i in (0, 3, 8) else
                                           (G.hex_radius(th, af) if i in (1, 2) else r)))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    nut = obj("nut", bm, [M["brass"]], root, loc=(1.3, 0, 0), smooth=False)
    G.shade_flat_smooth(nut, 30)
    # bolt standing on its head (blackened steel): washer face, hex head, threaded shaft, chamfered tip
    prof = [(0, 0), (0.36, 0.0), (0.38, 0.03), (0.4, 0.06), (0.4, 0.27), (0.36, 0.31), (0.19, 0.31)]
    zz = 0.31
    k = 0
    while zz < 1.0:
        prof.append((0.19 if k % 2 == 0 else 0.165, zz))
        zz += 0.045
        k += 1
    prof += [(0.165, 1.04), (0.12, 1.08), (0, 1.08)]
    bm = bmesh.new()
    G.bm_lathe(bm, prof, segs=36, uv_mode="cyl", uv_scale=1,
               radial=lambda th, i, r, z: (min(G.hex_radius(th, 0.74), r + 0.06) if i in (3, 4, 5) else r))
    bolt = obj("bolt", bm, [M["steel_dark"]], root, loc=(2.6, 0, 0), smooth=False)
    G.shade_flat_smooth(bolt, 35)
    # glass marble
    bm = bmesh.new()
    prof = [(0.43 * math.sin(math.pi * i / 16), 0.43 - 0.43 * math.cos(math.pi * i / 16)) for i in range(17)]
    prof[0] = (0, 0)
    prof[-1] = (0, 0.86)
    G.bm_lathe(bm, prof, segs=32, uv_mode="planar", uv_scale=0.86)
    obj("marble", bm, [M["glass"]], root, loc=(3.9, 0, 0))
    # gem in a gold bezel cup
    gz = 0.3
    bm = bmesh.new()
    rings = [
        [(0, gz + 0.17)],
        [(0.24, gz + 0.17, 8, 0)],
        [(0.36, gz + 0.08, 16, 0.5)],
        [(0.44, gz + 0.01, 16, 0)],
        [(0.44, gz - 0.02, 16, 0)],
        [(0.24, gz - 0.2, 8, 0.5)],
        [(0, gz - 0.32)],
    ]
    vs = []
    for rg in rings:
        r, z = rg[0][0], rg[0][1]
        if r == 0:
            vs.append([bm.verts.new((0, 0, z))])
            continue
        n, ph = rg[0][2], rg[0][3]
        vs.append([bm.verts.new((math.cos(2 * math.pi * (s + ph) / n) * r, math.sin(2 * math.pi * (s + ph) / n) * r, z))
                   for s in range(n)])

    def tri(a, b, c):
        try:
            bm.faces.new([a, b, c])
        except ValueError:
            pass

    def bridge(a, b):
        # connect rings with different vertex counts by nearest angle
        if len(a) == 1:
            for s in range(len(b)):
                tri(a[0], b[s], b[(s + 1) % len(b)])
            return
        if len(b) == 1:
            for s in range(len(a)):
                tri(a[s], a[(s + 1) % len(a)], b[0])
            return
        allv = [(math.atan2(v.co.y, v.co.x) % (2 * math.pi), 0, v) for v in a] + \
               [(math.atan2(v.co.y, v.co.x) % (2 * math.pi), 1, v) for v in b]
        allv.sort(key=lambda t: t[0])
        ia = sorted(a, key=lambda v: math.atan2(v.co.y, v.co.x) % (2 * math.pi))
        ib = sorted(b, key=lambda v: math.atan2(v.co.y, v.co.x) % (2 * math.pi))
        i = j = 0
        na, nb = len(ia), len(ib)
        while i < na or j < nb:
            a0, a1 = ia[i % na], ia[(i + 1) % na]
            b0, b1 = ib[j % nb], ib[(j + 1) % nb]
            ang_a = (math.atan2(a1.co.y, a1.co.x) % (2 * math.pi)) + (2 * math.pi if i + 1 >= na else 0)
            ang_b = (math.atan2(b1.co.y, b1.co.x) % (2 * math.pi)) + (2 * math.pi if j + 1 >= nb else 0)
            if (ang_a <= ang_b and i < na) or j >= nb:
                tri(a0, a1, b0)
                i += 1
            else:
                tri(a0, b1, b0)
                j += 1

    for a, b in zip(vs[:-1], vs[1:]):
        bridge(a, b)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    gem = obj("gem", bm, [M["gem"]], root, loc=(5.2, 0, 0), smooth=False)
    bm = bmesh.new()
    G.bm_lathe(bm, [(0, 0), (0.3, 0), (0.33, 0.03), (0.42, 0.26), (0.46, 0.3), (0.41, 0.31), (0.33, 0.12),
                    (0, 0.1)], segs=32)
    obj("bezel", bm, [M["gold"]], root, loc=(5.2, 0, 0))
    return root


def set_info():
    """Dimensions the game needs (written to assets/levels/set.json)."""
    return {"half": HB, "grid": GRID, "goban_top": TOP, "steel_top": 0.35 + STEEL_T, "spacing": 1.0,
            "goke_fill": [0, 1.3, 0], "goke_radius": 2.5}


BUILDERS = {"goban": build_goban, "steel_board": build_steel_board, "goke": build_goke, "tray": build_tray,
            "pieces": build_pieces}

if __name__ == "__main__":
    os.makedirs(os.path.join(G.ROOT, "assets", "levels"), exist_ok=True)
    with open(os.path.join(G.ROOT, "assets", "levels", "set.json"), "w") as fh:
        json.dump(set_info(), fh, indent=1)
    for name, fn in BUILDERS.items():
        if ONLY and name not in ONLY:
            continue
        G.reset()
        M = mats()
        root = fn(M)
        G.export_gltf(root, os.path.join(OUT, name + ".gltf"))
        if RENDER:
            R.render_object(root, os.path.join(REN, name + ".png"), water=False, yaw=-30, pitch=35)
    print("DONE")
