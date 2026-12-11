"""Environments around the board: a Japanese tea room and a workshop. Procedural, one static mesh per
room (multi-material) plus separate props, markers and light empties; writes the layout JSON.

    blender -b --factory-startup -P blender/scripts/build_room.py -- [--only tearoom,workshop] [--no-render]

Scale: 1 unit = 2.2 cm (one grid spacing), Z up, the player sits at -Y looking +Y (Godot: at +Z looking -Z).
The board stands at the origin (goban on the floor; steel board on the workbench).

Nodes the game relies on (assets/levels/<room>_layout.json lists them too):
  MARK_bowl_player / MARK_bowl_opponent   where the bowls / trays stand (z = surface height)
  MARK_board                              where the board stands
  LIGHT_<name>                            empties where the game creates lights (window/andon/lantern/desk/pendant)
  shoji_paper, andon_paper, lantern_paper, lamp_glass materials glow in the dark moods (game sets emission)
"""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(__file__))
import lib_geo as G  # noqa: E402
import lib_render as R  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ONLY = set(ARGS[ARGS.index("--only") + 1].split(",")) if "--only" in ARGS else None
RENDER = "--no-render" not in ARGS

OUT = os.path.join(G.ROOT, "assets", "models")
LEV = os.path.join(G.ROOT, "assets", "levels")
REN = os.path.join(G.ROOT, "renders", "rooms")
os.makedirs(REN, exist_ok=True)
os.makedirs(LEV, exist_ok=True)

M_PER_UNIT = 0.022
U = 1 / M_PER_UNIT   # units per metre (≈45.5)


class Builder:
    """Collects boxes/cylinders into one bmesh with a material list."""

    def __init__(self, mats):
        self.bm = bmesh.new()
        self.mats = mats
        self.names = list(mats.keys())

    def mi(self, name):
        return self.names.index(name)

    def box(self, mat, sx, sy, sz, c=(0, 0, 0), uv=25.0, rot_z=0.0):
        before = set(self.bm.faces)
        G.bm_box(self.bm, sx, sy, sz, center=c, mat_index=self.mi(mat))
        new = [f for f in self.bm.faces if f not in before]
        if rot_z:
            G.transform_faces(self.bm, new, Matrix.Translation(Vector(c)) @ Matrix.Rotation(rot_z, 4, "Z") @
                              Matrix.Translation(-Vector(c)))
        G.box_uv_faces(self.bm, new, uv)
        return new

    def cyl(self, mat, r, h, c=(0, 0, 0), segs=16, r_top=None, axis="Z", uv=25.0):
        before = set(self.bm.faces)
        G.bm_cyl(self.bm, r, h, center=c, segs=segs, r_top=r_top, axis=axis, mat_index=self.mi(mat))
        new = [f for f in self.bm.faces if f not in before]
        G.box_uv_faces(self.bm, new, uv)
        return new

    def finish(self, name, parent):
        ob = G.mesh_obj(name, self.bm, [self.mats[n] for n in self.names], parent=parent)
        return ob


def lathe_obj(name, prof, mat, parent, loc, segs=32, radial=None, uv_scale=10, uv_mode="cyl", rot=(0, 0, 0)):
    bm = bmesh.new()
    G.bm_lathe(bm, prof, segs=segs, radial=radial, uv_mode=uv_mode, uv_scale=uv_scale)
    ob = G.mesh_obj(name, bm, [mat], parent=parent, loc=loc, smooth=True)
    ob.rotation_euler = rot
    return ob


def light_empty(name, loc, parent, target=None, **props):
    e = G.empty(name, loc, parent)
    if target is not None:
        d = Vector(target) - Vector(loc)
        e.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    for k, v in props.items():
        e[k] = v
    return e


# ================================================================== tea room
def tearoom():
    mats = {
        "tatami": G.mat("tatami", "tatami.png", rough=0.85),
        "heri": G.mat("heri", "heri.png", rough=0.8),
        "cedar": G.mat("cedar", "cedar.png", rough=0.6),
        "cedar_dark": G.mat("cedar_dark", "cedar.png", (0.55, 0.42, 0.33, 1), rough=0.55),
        "plaster": G.mat("plaster", "plaster.png", rough=0.95),
        "shoji_paper": G.mat("shoji_paper", "paper.png", rough=0.9),
        "fusuma": G.mat("fusuma", "paper.png", (0.92, 0.84, 0.66, 1), rough=0.8),
        "keyaki": G.mat("keyaki", "keyaki.png", rough=0.35),
        "black": G.mat("lacquer", None, (0.03, 0.025, 0.02, 1), rough=0.2),
        "planks": G.mat("planks", "planks.png", rough=0.5),
    }
    root = G.empty("tearoom")
    B = Builder(mats)
    W2, D2, HGT = 61.5, 82.0, 109.0      # half width (x), half depth (y), ceiling height
    # ---- tatami: 3 × 2 mats of 41 × 82, top at z = 0, border cloth on the long sides
    for i in range(3):
        for j in range(2):
            cx = -W2 + 20.5 + i * 41
            cy = -D2 + 41 + j * 82
            B.box("tatami", 40.6, 81.6, 2.5, (cx, cy, -2.5), uv=20)
            for sx in (-1, 1):
                B.box("heri", 1.6, 81.6, 2.55, (cx + sx * 19.5, cy, -2.5), uv=6)
    # ---- posts, rails, beams
    post = 5.0
    for x in (-W2, -W2 / 3, W2 / 3, W2):
        for y in (-D2, D2):
            B.box("cedar", post, post, HGT, (x, y, -2.5), uv=30)
    for y in (-D2 / 2, 0, D2 / 2):
        for x in (-W2, W2):
            B.box("cedar", post, post, HGT, (x, y, -2.5), uv=30)
    for y in (-D2, D2):  # sill (shikii), head rail (kamoi), beam (nageshi)
        B.box("cedar", 2 * W2, 4.0, 1.4, (0, y, -0.4), uv=30)
        B.box("cedar", 2 * W2, 4.0, 3.0, (0, y, 80.0), uv=30)
        B.box("cedar_dark", 2 * W2, 5.4, 4.0, (0, y, 86.0), uv=30)
    for x in (-W2, W2):
        B.box("cedar", 4.0, 2 * D2, 1.4, (x, 0, -0.4), uv=30)
        B.box("cedar", 4.0, 2 * D2, 3.0, (x, 0, 80.0), uv=30)
        B.box("cedar_dark", 5.4, 2 * D2, 4.0, (x, 0, 86.0), uv=30)
    # transom plaster above the beams
    for y in (-D2 - 1.5, D2 + 1.5):
        B.box("plaster", 2 * W2, 2.0, HGT - 90, (0, y, 90), uv=60)
    for x in (-W2 - 1.5, W2 + 1.5):
        B.box("plaster", 2.0, 2 * D2, HGT - 90, (x, 0, 90), uv=60)
    # ceiling boards + battens
    B.box("cedar", 2 * W2 + 8, 2 * D2 + 8, 1.5, (0, 0, HGT), uv=40)
    for k in range(-6, 7):
        B.box("cedar_dark", 1.6, 2 * D2, 1.6, (k * 9.5, 0, HGT - 1.6), uv=30)

    # ---- left wall (-X): shoji screens with kumiko lattice, daylight comes through
    def shoji_wall(x_or_y, along, lo, hi, axis):
        n = max(2, int(round((hi - lo) / 41)))
        w = (hi - lo) / n
        for k in range(n):
            c = lo + w * (k + 0.5)
            pos = (x_or_y, c) if axis == "x" else (c, x_or_y)
            sx, sy = (0.6, w - 1.0) if axis == "x" else (w - 1.0, 0.6)
            off = 0.0
            B.box("shoji_paper", sx, sy, 79.0, (pos[0] + off, pos[1], 0.6), uv=40)
            # frame
            fx, fy = (2.0, w) if axis == "x" else (w, 2.0)
            B.box("cedar", fx, fy, 2.0, (pos[0], pos[1], 0.6), uv=30)
            B.box("cedar", fx, fy, 2.0, (pos[0], pos[1], 77.6), uv=30)
            for e in (-1, 1):
                ex = (pos[0], pos[1] + e * (w / 2 - 1.0)) if axis == "x" else (pos[0] + e * (w / 2 - 1.0), pos[1])
                B.box("cedar", 2.0, 2.0, 79.0, (ex[0], ex[1], 0.6), uv=30)
            # kumiko: 3 vertical, 7 horizontal bars on the room side
            inset = 0.6 if axis == "x" else 0.6
            for v in range(1, 4):
                t = -w / 2 + w * v / 4
                bx = (pos[0] + inset * (1 if x_or_y < 0 else -1), pos[1] + t) if axis == "x" else (pos[0] + t, pos[1] + inset * (1 if x_or_y < 0 else -1))
                B.box("cedar", 0.7, 0.7, 77.0, (bx[0], bx[1], 1.6), uv=30)
            for hgt in range(1, 8):
                z = 1.6 + 77.0 * hgt / 8
                if axis == "x":
                    B.box("cedar", 0.7, w - 2, 0.7, (pos[0] + inset * (1 if x_or_y < 0 else -1), pos[1], z), uv=30)
                else:
                    B.box("cedar", w - 2, 0.7, 0.7, (pos[0], pos[1] + inset * (1 if x_or_y < 0 else -1), z), uv=30)
    shoji_wall(-W2, "y", -D2 + 2.5, D2 - 2.5, "x")
    shoji_wall(-D2, "x", -W2 + 2.5, W2 - 2.5, "y")
    # ---- right wall (+X): plaster with a low wainscot
    B.box("plaster", 1.5, 2 * D2, 80.0, (W2 + 1.6, 0, 0), uv=60)
    B.box("planks", 1.0, 2 * D2, 10.0, (W2 + 0.6, 0, 0), uv=40)
    # ---- far wall (+Y): fusuma doors on the left, tokonoma alcove on the right
    fus_lo, fus_hi = -W2 + 2.5, -8.0
    nf = 2
    fw = (fus_hi - fus_lo) / nf
    for k in range(nf):
        cx = fus_lo + fw * (k + 0.5)
        B.box("fusuma", fw - 0.6, 1.4, 79.0, (cx, D2, 0.6), uv=60)
        B.box("black", fw, 1.8, 1.6, (cx, D2, 0.6), uv=30)
        B.box("black", fw, 1.8, 1.6, (cx, D2, 78.0), uv=30)
        for e in (-1, 1):
            B.box("black", 1.6, 1.8, 79.0, (cx + e * (fw / 2 - 0.8), D2, 0.6), uv=30)
        B.box("black", 1.2, 2.2, 3.0, (cx + (fw / 2 - 6) * (1 if k == 0 else -1), D2 - 0.4, 38), uv=10)  # pull
    # tokonoma: recess 30 deep, raised floor, tokobashira post, plaster walls, scroll
    tx0, tx1, tdepth = -8.0, W2, 30.0
    B.box("planks", tx1 - tx0, tdepth, 5.0, ((tx0 + tx1) / 2, D2 + tdepth / 2, -2.5), uv=40)
    B.box("black", tx1 - tx0, 1.6, 5.4, ((tx0 + tx1) / 2, D2 + 0.4, -2.6), uv=30)  # tokogamachi
    B.box("plaster", tx1 - tx0, 1.5, HGT - 2.5, ((tx0 + tx1) / 2, D2 + tdepth + 0.8, -2.5), uv=60)
    B.box("plaster", 1.5, tdepth, HGT - 2.5, (tx0 - 0.8, D2 + tdepth / 2, -2.5), uv=60)
    B.box("plaster", 1.5, tdepth, HGT - 2.5, (tx1 + 0.8, D2 + tdepth / 2, -2.5), uv=60)
    B.box("plaster", tx1 - tx0, tdepth, 1.5, ((tx0 + tx1) / 2, D2 + tdepth / 2, 92), uv=60)
    B.box("keyaki", 4.6, 4.6, HGT, (tx0 + 2.3, D2 + 1.0, -2.5), uv=30)   # tokobashira
    B.box("cedar_dark", tx1 - tx0, 3.0, 5.0, ((tx0 + tx1) / 2, D2 + 1.0, 70), uv=30)  # otoshigake
    room = B.finish("room", root)

    # scroll (kakejiku): rollers + painting
    sc = Builder({"scroll": G.mat("scroll", "scroll.png", rough=0.8),
                  "brocade": G.mat("brocade", "cushion.png", (0.75, 0.55, 0.35, 1), rough=0.7),
                  "black": mats["black"]})
    sx, sy = (tx0 + tx1) / 2 + 2, D2 + tdepth - 0.2
    sc.box("brocade", 21.0, 0.3, 50.0, (sx, sy, 22.0), uv=20)
    f = sc.box("scroll", 16.0, 0.5, 36.0, (sx, sy - 0.1, 29.0), uv=40)
    uvl = sc.bm.loops.layers.uv.verify()
    for face in f:
        for lp in face.loops:
            co = lp.vert.co
            lp[uvl].uv = ((co.x - (sx - 8)) / 16.0, (co.z - 29.0) / 36.0)
    sc.cyl("black", 0.7, 23.0, (sx - 11.5, sy - 0.6, 21.5), axis="X", segs=10)
    sc.cyl("black", 0.4, 21.5, (sx - 10.75, sy - 0.6, 72.5), axis="X", segs=8)
    sc.finish("scroll", root)

    # ikebana: celadon vase, a curved branch, blossoms
    vase_m = G.mat("celadon", None, (0.55, 0.68, 0.58, 1), rough=0.15)
    lathe_obj("vase", [(0, 0), (3.0, 0), (3.6, 1.0), (4.4, 5.0), (3.2, 10.0), (1.6, 12.5), (1.9, 14.0), (1.5, 14.0),
                       (1.2, 12.5), (0, 12.0)], vase_m, root, (sx + 18, D2 + 15, 2.5), segs=28)
    br = Builder({"bark": G.mat("bark", None, (0.18, 0.12, 0.08, 1), rough=0.9),
                  "blossom": G.mat("blossom", None, (0.98, 0.72, 0.8, 1), rough=0.6),
                  "leaf": G.mat("leaf", None, (0.25, 0.42, 0.16, 1), rough=0.7)})
    base = Vector((sx + 18, D2 + 15, 16.0))
    pts = [base]
    p = base.copy()
    d = Vector((-0.35, -0.1, 1.0)).normalized()
    for k in range(9):
        d = (d + Vector((-0.12, 0.0, -0.02))).normalized()
        p = p + d * 3.6
        pts.append(p.copy())
    for a, b in zip(pts[:-1], pts[1:]):
        mid = (a + b) / 2
        ln = (b - a).length
        bm2 = br.bm
        before = set(bm2.faces)
        G.bm_cyl(bm2, 0.35, ln, center=(0, 0, 0), segs=6, mat_index=br.mi("bark"))
        new = [f for f in bm2.faces if f not in before]
        rot = (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4()
        G.transform_faces(bm2, new, Matrix.Translation(a) @ rot)
    rng = __import__("random").Random(5)
    for q in pts[3:]:
        for _ in range(3):
            c = q + Vector((rng.uniform(-1.6, 1.6), rng.uniform(-1.6, 1.6), rng.uniform(-1, 1)))
            before = set(br.bm.faces)
            G.bm_sphere(br.bm, 0.9, center=c, segs=8, rings=5, mat_index=br.mi("blossom" if rng.random() < 0.7 else "leaf"))
    br.finish("ikebana", root)

    # ---- props on the floor
    # zabuton cushions (player's is under the camera; the opponent's behind the board)
    cus_m = G.mat("cushion", "cushion.png", rough=0.85)
    for name, y in (("zabuton_player", -26.0), ("zabuton_opponent", 26.0)):
        bm = bmesh.new()
        G.bm_box(bm, 23.0, 25.0, 3.6, center=(0, 0, 0))
        G.box_uv(bm, scale=12)
        ob = G.mesh_obj(name, bm, [cus_m], parent=root, loc=(0, y, 0))
        G.bevel_obj(ob, width=1.4, segments=4, angle=60)
    # andon floor lamp: wooden frame + paper, light inside
    an = Builder({"keyaki": mats["keyaki"], "andon_paper": G.mat("andon_paper", "paper.png", (1.0, 0.93, 0.8, 1), rough=0.9)})
    ax, ay = -40.0, 34.0
    for sxx in (-1, 1):
        for syy in (-1, 1):
            an.box("keyaki", 1.2, 1.2, 36.0, (ax + sxx * 6.0, ay + syy * 6.0, 0), uv=20)
    an.box("keyaki", 13.4, 13.4, 1.0, (ax, ay, 8.0), uv=20)
    an.box("keyaki", 13.4, 13.4, 0.8, (ax, ay, 35.2), uv=20)
    for sxx in (-1, 1):
        an.box("andon_paper", 0.3, 11.0, 25.0, (ax + sxx * 5.6, ay, 9.5), uv=20)
        an.box("andon_paper", 11.0, 0.3, 25.0, (ax, ay + sxx * 5.6, 9.5), uv=20)
    an.box("keyaki", 1.0, 16.0, 1.0, (ax, ay, 38.0), uv=20)
    an.finish("andon", root)
    # hanging paper lantern above the board (lit at night)
    lat = G.mat("lantern_paper", "paper.png", (1.0, 0.9, 0.75, 1), rough=0.9)
    lathe_obj("lantern", [(0, 0), (2.2, 0), (2.4, 0.6)] + [(2.6 + 4.2 * math.sin(math.pi * k / 10), 0.6 + 1.3 * k)
                                                              for k in range(11)] + [(2.4, 14.4), (2.2, 15.0), (0, 15.0)],
              lat, root, (0, 4.0, 72.0), segs=24, radial=lambda th, i, r, z: r * (1 - 0.03 * (math.cos(16 * th) > 0.8)))
    bm = bmesh.new()
    G.bm_cyl(bm, 0.12, HGT - 87, center=(0, 4.0, 87.0), segs=4)
    G.mesh_obj("lantern_cord", bm, [mats["black"]], parent=root)
    # tea tray with a cast-iron kettle and two cups
    tx, ty = 33.0, 24.0
    bm = bmesh.new()
    G.bm_box(bm, 20.0, 13.0, 1.2, center=(0, 0, 0))
    G.box_uv(bm, scale=25)
    tr = G.mesh_obj("tea_tray", bm, [mats["keyaki"]], parent=root, loc=(tx, ty, 0))
    G.bevel_obj(tr, width=0.4, segments=2, angle=60)
    iron = G.mat("cast_iron", "slate.png", (0.55, 0.5, 0.45, 1), rough=0.6, metal=0.6)
    lathe_obj("tetsubin", [(0, 0), (2.4, 0), (3.6, 0.8), (4.3, 2.6), (4.2, 4.2), (3.2, 5.6), (1.9, 6.1), (1.9, 6.6),
                           (0.6, 6.8), (0.6, 7.6), (0, 7.8)], iron, root, (tx - 4.0, ty, 1.2), segs=32,
              radial=lambda th, i, r, z: r * (1 + 0.025 * math.cos(14 * th) * math.cos(9 * z)))
    bm = bmesh.new()
    pts = [(math.cos(a) * 4.6, 0, 6.2 + math.sin(a) * 4.2) for a in [math.pi * k / 14 for k in range(15)]]
    for a, b in zip(pts[:-1], pts[1:]):
        before = set(bm.faces)
        G.bm_cyl(bm, 0.28, (Vector(b) - Vector(a)).length, segs=6)
        new = [f for f in bm.faces if f not in before]
        rot = (Vector(b) - Vector(a)).to_track_quat("Z", "Y").to_matrix().to_4x4()
        G.transform_faces(bm, new, Matrix.Translation(Vector(a)) @ rot)
    G.mesh_obj("tetsubin_handle", bm, [iron], parent=root, loc=(tx - 4.0, ty, 1.2))
    bm = bmesh.new()
    G.bm_cyl(bm, 0.55, 3.6, segs=8, r_top=0.35)
    sp = G.mesh_obj("tetsubin_spout", bm, [iron], parent=root, loc=(tx - 8.0, ty, 3.4))
    sp.rotation_euler = (0, math.radians(-55), 0)
    cup_m = G.mat("cup", None, (0.32, 0.36, 0.3, 1), rough=0.25)
    for k, cy in enumerate((ty - 3.2, ty + 3.4)):
        lathe_obj("yunomi_%d" % k, [(0, 0), (1.2, 0), (1.3, 0.3), (1.7, 3.8), (1.5, 3.9), (1.35, 0.8), (0, 0.7)],
                  cup_m, root, (tx + 5.5, cy, 1.2), segs=24)

    # ---- markers and lights
    G.empty("MARK_board", (0, 0, 0), root)
    G.empty("MARK_bowl_player", (14.0, -7.0, 0), root)
    G.empty("MARK_bowl_opponent", (-14.0, 7.0, 0), root)
    light_empty("LIGHT_window", (-W2 - 40, -10, 70), root, target=(0, 0, 0), kind="sun")
    light_empty("LIGHT_andon", (ax, ay, 22.0), root, kind="omni", range=90.0)
    light_empty("LIGHT_lantern", (0, 4.0, 76.0), root, kind="omni", range=140.0)
    layout = {
        "room": "tearoom", "board": "goban", "bowl": "goke", "surface": 0.0,
        "bounds": [-W2, -D2, 0, W2, D2 + tdepth, HGT],
        "cameras": {"title": {"pos": [-34, -46, 36], "target": [-5, 5, 4]},
                    "overview": {"pos": [0, -62, 64], "target": [0, 6, 0]}},
        "glow": ["shoji_paper", "andon_paper", "lantern_paper"],
    }
    return root, layout


# ================================================================== workshop
def wrench_bm(bm, length, jaw, mat_index, thick=0.6):
    """Flat open-end wrench outline extruded in Y (lies in the XZ plane, handle along Z)."""
    pts = []
    w = jaw * 0.42
    L = length / 2
    # handle as a slim stadium
    for k in range(9):
        a = math.pi + math.pi * k / 8
        pts.append((math.cos(a) * w * 0.55, -L + jaw * 0.6 + math.sin(a) * w * 0.55))
    pts += [(w * 0.5, L - jaw * 0.9)]
    # open jaw head
    for k in range(13):
        a = -math.pi * 0.25 + math.pi * 1.5 * k / 12
        r = jaw * 0.9
        pts.append((math.cos(a) * r, L - jaw * 0.2 + math.sin(a) * r))
    pts += [(-w * 0.5, L - jaw * 0.9)]
    vs_f = [bm.verts.new((x, -thick / 2, z)) for x, z in pts]
    vs_b = [bm.verts.new((x, thick / 2, z)) for x, z in pts]
    faces = [bm.faces.new(vs_f), bm.faces.new(list(reversed(vs_b)))]
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        faces.append(bm.faces.new([vs_f[i], vs_b[i], vs_b[j], vs_f[j]]))
    for f in faces:
        f.material_index = mat_index
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    return faces


def workshop():
    mats = {
        "concrete": G.mat("concrete", "concrete.png", rough=0.9),
        "brick": G.mat("brick", "brick.png", rough=0.85),
        "oak": G.mat("oak", "oak.png", rough=0.6),
        "pegboard": G.mat("pegboard", "pegboard.png", rough=0.8),
        "steel": G.mat("steel_w", "steel.png", rough=0.4, metal=0.85),
        "dark": G.mat("dark_steel", None, (0.12, 0.13, 0.14, 1), rough=0.45, metal=0.8),
        "red": G.mat("red_paint", "noise.png", (0.75, 0.1, 0.06, 1), rough=0.35, metal=0.3),
        "yellow": G.mat("yellow_paint", "noise.png", (0.95, 0.68, 0.1, 1), rough=0.4),
        "rubber": G.mat("rubber", None, (0.04, 0.04, 0.045, 1), rough=0.9),
        "planks": G.mat("planks", "planks.png", rough=0.6),
        "plaster": G.mat("wall_paint", "plaster.png", (0.75, 0.78, 0.78, 1), rough=0.9),
    }
    root = G.empty("workshop")
    B = Builder(mats)
    BENCH = 40.0                # bench top height
    W2, D2, HGT = 90.0, 70.0, 130.0
    B.box("concrete", 2 * W2, 2 * D2, 1.0, (0, 0, -1.0), uv=60)
    # walls: brick behind the bench, painted plaster left/right
    B.box("brick", 2 * W2, 2.0, HGT, (0, 46.0, -1.0), uv=50)
    B.box("plaster", 2.0, 2 * D2, HGT, (-W2, 0, -1.0), uv=80)
    B.box("plaster", 2.0, 2 * D2, HGT, (W2, 0, -1.0), uv=80)
    # window on the left wall (frame + glass panes) – daylight
    wx = -W2 + 1.2
    for (cy, cz) in [(-10.0, 75.0)]:
        B.box("dark", 1.6, 44.0, 2.0, (wx, cy, cz - 22), uv=20)
        B.box("dark", 1.6, 44.0, 2.0, (wx, cy, cz + 20), uv=20)
        B.box("dark", 1.6, 2.0, 44.0, (wx, cy - 21, cz - 22), uv=20)
        B.box("dark", 1.6, 2.0, 44.0, (wx, cy + 21, cz - 22), uv=20)
        B.box("dark", 1.6, 1.0, 44.0, (wx, cy, cz - 22), uv=20)
        B.box("dark", 1.6, 44.0, 1.0, (wx, cy, cz - 1), uv=20)
    # workbench: thick oak top, steel legs, lower shelf, drawers
    B.box("oak", 150.0, 64.0, 4.0, (0, 4.0, BENCH - 4.0), uv=40)
    for sx in (-1, 1):
        for sy in (-1, 1):
            B.box("dark", 3.0, 3.0, BENCH - 4.0, (sx * 71.0, 4.0 + sy * 28.0, 0), uv=20)
    B.box("planks", 146.0, 58.0, 1.5, (0, 4.0, 9.0), uv=40)
    B.box("dark", 146.0, 2.0, 3.0, (0, -27.0, BENCH - 7.0), uv=20)
    # pegboard and tools
    B.box("pegboard", 120.0, 1.0, 56.0, (0, 44.5, 52.0), uv=11.6)
    rngm = __import__("random").Random(11)
    tools = Builder({"steel": mats["steel"], "red": mats["red"], "yellow": mats["yellow"], "dark": mats["dark"],
                     "oak": mats["oak"], "rubber": mats["rubber"]})
    x = -52.0
    for k, (ln, jaw) in enumerate([(14, 1.5), (16, 1.8), (18, 2.1), (20, 2.4), (22, 2.8), (25, 3.2)]):
        faces = wrench_bm(tools.bm, ln, jaw, tools.mi("steel"))
        G.transform_faces(tools.bm, faces, Matrix.Translation(Vector((x + k * 5.0, 43.2, 78.0 - ln / 2))))
    # screwdrivers
    for k, col in enumerate(["red", "yellow", "red", "yellow"]):
        cx = 0.0 + k * 4.5
        tools.cyl(col, 1.1, 8.0, (cx, 42.6, 70.0), segs=8)
        tools.cyl("steel", 0.35, 9.0, (cx, 42.6, 61.0), segs=6)
    # hammer
    tools.cyl("oak", 0.9, 22.0, (26.0, 42.8, 54.0), segs=8)
    tools.box("dark", 9.0, 2.6, 2.8, (26.0, 42.8, 76.0), uv=10)
    # pliers (two crossed bars)
    for s in (-1, 1):
        f = tools.box("red", 1.2, 1.0, 16.0, (36.0, 42.8, 56.0), uv=10)
        G.transform_faces(tools.bm, f, Matrix.Translation(Vector((36.0, 42.8, 64.0))) @
                          Matrix.Rotation(math.radians(8 * s), 4, "Y") @ Matrix.Translation(Vector((-36.0, -42.8, -64.0))))
    # hand saw
    tools.box("steel", 26.0, 0.3, 7.0, (-20.0, 43.4, 86.0), uv=10)
    tools.box("oak", 6.0, 1.2, 8.0, (-36.0, 43.0, 85.5), uv=10)
    tools.finish("tools", root)
    # shelf with cans and jars of nuts above the pegboard
    B.box("oak", 70.0, 12.0, 1.6, (40.0, 39.0, 98.0), uv=30)
    shelf = Builder({"can": G.mat("can", "noise.png", (0.2, 0.35, 0.55, 1), rough=0.4, metal=0.6),
                     "can2": G.mat("can2", "noise.png", (0.7, 0.2, 0.1, 1), rough=0.4, metal=0.5),
                     "jar": G.mat("jar", None, (0.75, 0.82, 0.8, 1), rough=0.1),
                     "lid": mats["dark"], "brass": G.mat("brass_bits", None, (0.86, 0.62, 0.28, 1), rough=0.3, metal=1)})
    for k in range(7):
        cx = 12.0 + k * 9.0
        if k % 3 == 0:
            shelf.cyl("can" if k % 2 == 0 else "can2", 3.4, 8.0, (cx, 39.0, 99.6), segs=16)
        else:
            shelf.cyl("brass", 3.0, 4.0, (cx, 39.0, 99.8), segs=16)
            shelf.cyl("jar", 3.3, 8.6, (cx, 39.0, 99.6), segs=16)
            shelf.cyl("lid", 3.4, 1.2, (cx, 39.0, 108.2), segs=16)
    shelf.finish("shelf_items", root)
    room = B.finish("room", root)
    # vise at the right end of the bench
    vs = Builder({"blue": G.mat("vise_blue", "noise.png", (0.1, 0.25, 0.45, 1), rough=0.4, metal=0.4), "steel": mats["steel"]})
    vx = 58.0
    vs.box("blue", 10.0, 9.0, 3.0, (vx, -10.0, BENCH), uv=10)
    vs.box("blue", 6.0, 16.0, 6.0, (vx, -10.0, BENCH + 3.0), uv=10)
    vs.box("blue", 10.0, 3.0, 8.0, (vx, -2.5, BENCH + 3.0), uv=10)
    vs.box("blue", 10.0, 3.0, 8.0, (vx, -6.5, BENCH + 3.0), uv=10)
    vs.cyl("steel", 0.8, 14.0, (vx - 7.0, -20.0, BENCH + 6.0), axis="X", segs=8)
    vs.cyl("steel", 0.9, 10.0, (vx, -26.0, BENCH + 6.0), axis="Y", segs=8)
    vs.finish("vise", root)
    # red toolbox on the bench (far left)
    tb = Builder({"red": mats["red"], "dark": mats["dark"]})
    tb.box("red", 26.0, 13.0, 11.0, (-56.0, 24.0, BENCH), uv=20)
    tb.box("dark", 24.0, 1.0, 1.0, (-56.0, 17.4, BENCH + 8.0), uv=20)
    tb.box("dark", 1.0, 1.0, 5.0, (-66.0, 24.0, BENCH + 11.0), uv=20)
    tb.box("dark", 1.0, 1.0, 5.0, (-46.0, 24.0, BENCH + 11.0), uv=20)
    tb.box("dark", 21.0, 1.6, 1.6, (-56.0, 24.0, BENCH + 15.5), uv=20)
    tb.finish("toolbox", root)
    # coffee mug
    lathe_obj("mug", [(0, 0), (2.3, 0), (2.4, 5.8), (2.15, 5.8), (2.1, 0.5), (0, 0.5)],
              G.mat("mug", None, (0.9, 0.88, 0.82, 1), rough=0.2), root, (34.0, -12.0, BENCH), segs=24)
    # desk lamp (articulated) at the back-left, shining on the board
    lamp = Builder({"dark": mats["dark"], "yellow": mats["yellow"],
                    "lamp_glass": G.mat("lamp_glass", None, (1, 0.95, 0.85, 1), rough=0.1, emit=(1, 0.9, 0.7), emit_strength=0.0)})
    lx, ly = -34.0, 26.0
    lamp.cyl("dark", 4.0, 1.4, (lx, ly, BENCH), segs=20)
    a = Vector((lx, ly, BENCH + 1.4))
    b = Vector((lx + 4.0, ly - 2.0, BENCH + 26.0))
    c = Vector((lx + 16.0, ly - 10.0, BENCH + 32.0))
    for p0, p1 in ((a, b), (b, c)):
        before = set(lamp.bm.faces)
        G.bm_cyl(lamp.bm, 0.6, (p1 - p0).length, segs=8, mat_index=lamp.mi("yellow"))
        new = [f for f in lamp.bm.faces if f not in before]
        rot = (p1 - p0).to_track_quat("Z", "Y").to_matrix().to_4x4()
        G.transform_faces(lamp.bm, new, Matrix.Translation(p0) @ rot)
    lamp.finish("desk_lamp", root)
    shade_dir = (Vector((0, 0, BENCH)) - c).normalized()
    sh = lathe_obj("desk_lamp_shade", [(0, 0), (1.6, 0), (2.0, 1.2), (4.6, 6.0), (4.2, 6.0), (1.6, 1.4), (0, 1.0)],
                   mats["yellow"], root, tuple(c), segs=24)
    sh.rotation_euler = shade_dir.to_track_quat("Z", "Y").to_euler()
    bulb = lathe_obj("desk_lamp_bulb", [(0, 0), (1.4, 0.6), (1.6, 2.0), (1.2, 3.2), (0, 3.6)], lamp.mats["lamp_glass"],
                     root, tuple(c + shade_dir * 1.6), segs=16)
    bulb.rotation_euler = shade_dir.to_track_quat("Z", "Y").to_euler()
    # industrial pendant lamp above
    lathe_obj("pendant", [(0, 0), (1.0, 0), (1.2, 2.0), (9.0, 8.0), (8.6, 8.2), (1.0, 2.4), (0, 2.4)],
              mats["dark"], root, (0, 4.0, 108.0), segs=32, rot=(math.pi, 0, 0))
    lathe_obj("pendant_bulb", [(0, 0), (1.6, 0.8), (2.0, 2.4), (1.4, 3.8), (0, 4.2)], lamp.mats["lamp_glass"], root,
              (0, 4.0, 104.0), segs=16, rot=(math.pi, 0, 0))
    bm = bmesh.new()
    G.bm_cyl(bm, 0.15, HGT - 108, center=(0, 4.0, 108.0), segs=4)
    G.mesh_obj("pendant_cord", bm, [mats["rubber"]], parent=root)
    # stool on the player's side
    st = Builder({"oak": mats["oak"], "dark": mats["dark"]})
    st.cyl("oak", 9.0, 2.0, (0, -40.0, 28.0), segs=24)
    for k in range(4):
        aa = math.pi / 4 + k * math.pi / 2
        st.cyl("dark", 0.7, 28.0, (math.cos(aa) * 6.5, -40.0 + math.sin(aa) * 6.5, 0), segs=6)
    st.finish("stool", root)

    G.empty("MARK_board", (0, 0, BENCH), root)
    G.empty("MARK_bowl_player", (16.0, -8.0, BENCH), root)
    G.empty("MARK_bowl_opponent", (-16.0, 8.0, BENCH), root)
    light_empty("LIGHT_window", (-W2 - 60, -20, 120), root, target=(0, 0, BENCH), kind="sun")
    light_empty("LIGHT_desk", tuple(c + shade_dir * 2.5), root, target=(0, 0, BENCH), kind="spot", range=120.0, angle=50.0)
    light_empty("LIGHT_pendant", (0, 4.0, 102.0), root, kind="omni", range=160.0)
    layout = {
        "room": "workshop", "board": "steel_board", "bowl": "tray", "surface": BENCH,
        "bounds": [-W2, -D2, 0, W2, 46, HGT],
        "cameras": {"title": {"pos": [-22, -34, 66], "target": [-5, 8, 46]},
                    "overview": {"pos": [0, -62, 104], "target": [0, 6, BENCH]}},
        "glow": ["lamp_glass"],
    }
    return root, layout


def collect_markers(root):
    out = {}
    stack = [root]
    while stack:
        o = stack.pop()
        stack.extend(o.children)
        if o.name.startswith("MARK_") or o.name.startswith("LIGHT_"):
            m = o.matrix_world
            loc = m.to_translation()
            fwd = (m.to_3x3() @ Vector((0, 0, -1))).normalized()
            props = {k: o[k] for k in o.keys() if not k.startswith("_")}
            # Blender (x, y, z) -> Godot (x, z, -y)
            out[o.name] = {"pos": [loc.x, loc.z, -loc.y], "dir": [fwd.x, fwd.z, -fwd.y], **props}
    return out


def to_godot(v):
    return [v[0], v[2], -v[1]]


if __name__ == "__main__":
    for name, fn in (("tearoom", tearoom), ("workshop", workshop)):
        if ONLY and name not in ONLY:
            continue
        G.reset()
        root, layout = fn()
        bpy.context.view_layer.update()
        layout["markers"] = collect_markers(root)
        for cam in layout["cameras"].values():
            cam["pos"] = to_godot(cam["pos"])
            cam["target"] = to_godot(cam["target"])
        b = layout["bounds"]
        layout["bounds"] = [b[0], b[2], -b[4], b[3], b[5], -b[1]]
        with open(os.path.join(LEV, name + "_layout.json"), "w") as fh:
            json.dump(layout, fh, indent=1)
        G.export_gltf(root, os.path.join(OUT, name + ".gltf"))
        if RENDER:
            scene = bpy.context.scene
            R.setup(scene, res=(1280, 720))
            # a stand-in board so the render reads
            bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, (11.6 if name == "tearoom" else 41.0) / 2))
            cb = bpy.context.active_object
            cb.scale = (17.2, 17.2, 11.6 if name == "tearoom" else 2.0)
            if name == "workshop":
                cb.location.z = 40.0 + 0.8
            for lname, d in layout["markers"].items():
                if lname.startswith("LIGHT_") and d.get("kind") != "sun":
                    ld = bpy.data.lights.new(lname, "POINT")
                    ld.energy = 2.0e5
                    ld.color = (1.0, 0.8, 0.55)
                    lo = bpy.data.objects.new(lname + "_l", ld)
                    scene.collection.objects.link(lo)
                    p = d["pos"]
                    lo.location = (p[0], -p[2], p[1])
            cams = layout["cameras"]
            for cname in ("title", "overview"):
                c = cams[cname]
                R.render_cam(os.path.join(REN, "%s_%s.png" % (name, cname)), (c["pos"][0], -c["pos"][2], c["pos"][1]),
                             (c["target"][0], -c["target"][2], c["target"][1]), lens=24)
    print("DONE")
