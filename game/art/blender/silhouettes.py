"""Builds the game's scenery in Blender and renders each piece as a silhouette sprite.

Run from the repository root (Blender 4.2+):
    blender -b --factory-startup -P game/art/blender/silhouettes.py

Uses the modelling library from blender-object-bundle (lib/, MIT): every object is a
generator function (the script is the source, the image is output), built in one bmesh
per object with a seeded random, so each run gives the same scenery.

Output, in game/art/sprites/:
  <name>.png       front view, orthographic, flat shading, transparent background.
                   The object is white; window panes are grey. The game tints each
                   sprite to its layer's grey (white x tint = tint).
  manifest.gd      a GDScript constant with every sprite's size and ground point in
                   metres, and its window rectangles (so the game can light a few).
"""
import json
import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "lib"))
sys.path.insert(0, HERE)
import architecture as A  # noqa: E402
import plants as P  # noqa: E402
import workshop as W  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, "..", "sprites"))
PPM = 64            # Pixels per metre in the images (= the game's pixels per metre).
MATS = [("Ink", "#FFFFFF"), ("Pane", "#7A7A7A"),
        ("Stone", "#FFFFFF"), ("Iron", "#FFFFFF"), ("DarkWood", "#FFFFFF"), ("Cream", "#FFFFFF")]  # Names the library helpers use.
MANIFEST = {}


# ---- rendering ------------------------------------------------------------------------------------------------------------

def setup_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "BLENDER_WORKBENCH"
    s.display.shading.light = "FLAT"
    s.display.shading.color_type = "MATERIAL"
    s.display.render_aa = "16"
    s.render.film_transparent = True
    s.view_settings.view_transform = "Standard"
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    cam = bpy.data.cameras.new("Cam")
    cam.type = "ORTHO"
    o = bpy.data.objects.new("Cam", cam)
    s.collection.objects.link(o)
    s.camera = o
    o.rotation_euler = (math.radians(90), 0, 0)   # Looks along +Y: x right, z up.


def text(body, size, loc, mat="Pane", extrude=0.03):
    """Lettering (Cyrillic works) standing upright and facing the camera, as a mesh."""
    cu = bpy.data.curves.new("Text", "FONT")
    cu.body = body
    cu.size = size
    cu.extrude = extrude
    cu.align_x = "CENTER"
    cu.align_y = "BOTTOM"
    tmp = bpy.data.objects.new("TextCurve", cu)
    bpy.context.scene.collection.objects.link(tmp)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
    bpy.data.objects.remove(tmp)
    o = bpy.data.objects.new("Text_" + body, me)
    bpy.context.scene.collection.objects.link(o)
    o.rotation_euler = (math.radians(90), 0, 0)
    o.location = loc
    o.data.materials.append(W.material(mat, dict(MATS)[mat]))
    return o


def render(name, obj, windows=(), extra=(), ppm=PPM):
    """Renders `obj` (plus any `extra` objects) alone, front-on, and records its size and ground point."""
    s = bpy.context.scene
    show = [obj] + list(extra)
    for o in s.objects:
        if o.type == "MESH":
            o.hide_render = o not in show
    xs, zs = [], []
    for o in show:
        xs += [(o.matrix_world @ v.co).x for v in o.data.vertices]
        zs += [(o.matrix_world @ v.co).z for v in o.data.vertices]
    pad = 0.08
    x0, x1 = min(xs) - pad, max(xs) + pad
    z0, z1 = min(min(zs), 0.0) - pad, max(zs) + pad
    w, h = x1 - x0, z1 - z0
    cam = s.camera
    cam.location = ((x0 + x1) / 2, -200.0, (z0 + z1) / 2)
    cam.data.ortho_scale = max(w, h)
    cam.data.clip_end = 500.0
    s.render.resolution_x = max(4, math.ceil(w * ppm))
    s.render.resolution_y = max(4, math.ceil(h * ppm))
    s.render.resolution_percentage = 100
    s.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)
    MANIFEST[name] = {
        "w": round(s.render.resolution_x / ppm, 3), "h": round(s.render.resolution_y / ppm, 3),
        "ppm": ppm,                   # pixels per metre in this image
        "ox": round(-x0, 3),          # metres from the image's left edge to x = 0
        "oy": round(-z0, 3),          # metres from the image's bottom edge up to the ground (z = 0)
        "windows": [[round(a, 2) for a in win] for win in windows],
    }
    print("rendered", name, s.render.resolution_x, "x", s.render.resolution_y)


# ---- trees ----------------------------------------------------------------------------------------------------------------

def gnarled_tree(name, seed, height, lean=0.0, spread=1.0, depth=3):
    """A dead, twisting tree: flared roots, a trunk that wanders, limbs that arch and
    split again and again into thin crooked twigs."""
    w = W.Workshop(MATS, seed=seed)
    rng = w.rng

    def limb(start, direction, length, radius, level):
        pts = [Vector(start)]
        d = Vector(direction).normalized()
        steps = 5
        for _ in range(steps):
            jitter = Vector((rng.uniform(-0.45, 0.45), rng.uniform(-0.35, 0.35), rng.uniform(-0.25, 0.35)))
            droop = Vector((0, 0, -0.12 if level <= 1 else 0.05))
            d = (d + jitter * 0.55 + droop).normalized()
            pts.append(pts[-1] + d * length / steps)
        samples = P.curve(pts, 0.06 if radius > 0.04 else 0.1)
        p = [q for q, _ in samples]
        radii = [max(0.006, radius * (1.0 - 0.72 * t) ** 1.1) for _, t in samples]
        P.tube_radii(w, p, radii, "Ink", sides=9 if radius > 0.06 else 6, smooth=True)
        if level <= 0:
            return
        kids = rng.randint(2, 3)
        for k in range(kids):
            t = rng.uniform(0.35, 0.95)
            base = P.point_at(samples, t)
            r_here = radius * (1.0 - 0.72 * t) ** 1.1
            ang = math.radians(rng.uniform(22, 58)) * (1 if k % 2 == 0 else -1)
            dd = Vector((d.x * math.cos(ang) - d.z * math.sin(ang), d.y + rng.uniform(-0.6, 0.6),
                         d.x * math.sin(ang) + d.z * math.cos(ang)))
            limb(base, dd, length * rng.uniform(0.5, 0.7), r_here * 0.8, level - 1)

    # Trunk.
    ctrl = [Vector((0, 0, -0.3))]
    x = 0.0
    for i in range(1, 6):
        x += rng.uniform(-0.28, 0.28) + lean * 0.12
        ctrl.append(Vector((x, rng.uniform(-0.15, 0.15), height * 0.5 * i / 5)))
    samples = P.curve(ctrl, 0.08)
    r0 = height * 0.035
    radii = [r0 * (1.0 - 0.5 * t) * (1.0 + 1.6 * max(0.0, 0.1 - t) / 0.1) for _, t in samples]
    P.tube_radii(w, [q for q, _ in samples], radii, "Ink", sides=12, smooth=True)
    # Roots clawing into the ground.
    for k in range(5):
        a = math.radians(rng.uniform(-70, 70) + (180 if k % 2 else 0))
        L = rng.uniform(0.6, 1.3) * height * 0.12
        limb((0, 0, 0.25), (math.cos(a), math.sin(a) * 0.5, -0.35), L, r0 * 0.55, 0)
    # Limbs from the upper trunk.
    top = ctrl[-1]
    for k in range(rng.randint(3, 5)):
        t = rng.uniform(0.55, 1.0)
        base = P.point_at(samples, t)
        side = -1 if k % 2 == 0 else 1
        dd = Vector((side * rng.uniform(0.4, 1.0) * spread, rng.uniform(-0.4, 0.4), rng.uniform(0.6, 1.2)))
        limb(base, dd, height * rng.uniform(0.32, 0.46), r0 * rng.uniform(0.45, 0.65), depth)
    limb(top, (lean * 0.3, 0, 1), height * 0.42, r0 * 0.5, depth)
    o, _ = w.build(name, "Trees")
    render(name, o)


def bush(name, seed, width, height):
    """A dense leafy bush: overlapping clouds of real leaves give a ragged, living edge."""
    w = W.Workshop(MATS, seed=seed)
    n = max(3, int(width / 0.45))
    for i in range(n):
        cx = -width / 2 + width * (i + 0.5) / n + w.rand(-0.12, 0.12)
        r = w.rand(0.38, 0.55) * height
        P.leaf_cloud(w, (cx, w.rand(-0.2, 0.2), r * 0.75), r, 170, length=0.2, squash=0.8, dry=0.0, core=True,
                     mats=("Ink", "Ink", "Ink"), dry_mat="Ink")
    for i in range(7):  # A few bare twigs poking out.
        a = math.radians(w.rand(-70, 70))
        base = Vector((w.rand(-width * 0.3, width * 0.3), 0, height * 0.45))
        tip = base + Vector((math.sin(a), 0, math.cos(a))) * height * w.rand(0.55, 0.8)
        P.tube_radii(w, P.branch_arc(w, base, tip, 0.12, 5), [0.025, 0.02, 0.016, 0.012, 0.009, 0.006], "Ink", sides=5)
    o, _ = w.build(name, "Bushes")
    render(name, o)


# ---- buildings ----------------------------------------------------------------------------------------------------------

def arched_window(w, cx, cz, ww, wh, windows, y=-2.03):
    """A tall window with a round arch on the wall face at depth y (grey pane)."""
    w.box((cx, y, cz), (ww, 0.06, wh), "Pane")
    w.cylinder((cx, y, cz + wh / 2), ww / 2, 0.06, "Pane", sides=16, rot=(90, 0, 0))
    w.box((cx, y - 0.04, cz - wh / 2 - 0.08), (ww + 0.25, 0.14, 0.12), "Ink")     # Sill.
    windows.append((cx - ww / 2, cz - wh / 2, ww, wh + ww / 2))


def gable(w, x0, x1, z, rise, depth=4.0):
    """A steep gable facing the camera."""
    vs = w.prism([(x0, z), (x1, z), ((x0 + x1) / 2, z + rise)], -depth / 2, depth / 2, "Ink")
    w.move(vs, rot=(0, 0, 0))
    for v in vs:  # prism lays the outline in (y, z); turn it to face the camera (x, z).
        v.co = Vector((v.co.y, v.co.x, v.co.z))
    return vs


def hotel_wing(name, seed, width, floors, style):
    """A piece of the old hotel: storeys of arched windows, cornices, a steep roof with
    a gable, dormers or a turret, chimneys, a balcony, and a slight sag of age."""
    w = W.Workshop(MATS, seed=seed)
    rng = w.rng
    fh = 2.6
    height = floors * fh + 0.6
    windows = []
    w.box((0, 0, height / 2), (width, 4.0, height), "Ink")
    for f in range(floors + 1):                                                    # Cornices.
        w.box((0, -2.05, f * fh + 0.35), (width + 0.3, 0.25, 0.18), "Ink")
    cols = max(2, int(width / 2.2))
    for f in range(floors):
        for c in range(cols):
            if rng.random() < 0.12:
                continue
            cx = -width / 2 + width * (c + 0.5) / cols
            arched_window(w, cx, f * fh + 1.25, 0.9, 1.25, windows)
    if floors >= 2 and rng.random() < 0.8:                                          # Balcony with railings.
        bx = rng.uniform(-width * 0.25, width * 0.25)
        bz = fh + 0.35
        w.box((bx, -2.4, bz), (2.6, 0.8, 0.14), "Ink")
        for i in range(9):
            w.box((bx - 1.2 + i * 0.3, -2.75, bz + 0.45), (0.04, 0.04, 0.8), "Ink")
        w.box((bx, -2.75, bz + 0.86), (2.6, 0.08, 0.08), "Ink")
        for k in (-1, 1):
            A.scroll(w, bx + k * 1.05, bz - 0.35, 0.25, k, y=-2.4, mat="Ink", radius=0.03)
    roof_rise = rng.uniform(2.4, 3.6)
    # The main roof: a steep slab seen from the front (a trapezoid), crooked.
    w.box((0, 0, height + roof_rise / 2), (width + 0.4, 4.2, roof_rise), "Ink", taper=0.55)
    if style == "gable":
        gable(w, -width * 0.22, width * 0.22, height, roof_rise * 1.6)
        arched_window(w, 0, height + 1.0, 0.8, 1.0, windows)
    elif style == "turret":
        tx = width / 2 - 1.0
        w.cylinder((tx, -1.0, height + 1.5), 1.1, 3.0, "Ink", sides=16)
        w.cylinder((tx, -1.0, height + 3.0 + 1.6), 1.25, 3.2, "Ink", sides=16, top_radius=0.02)
        w.cylinder((tx, -1.0, height + 6.4), 0.03, 1.2, "Ink", sides=6)               # Spire rod.
        arched_window(w, tx, height + 1.6, 0.55, 0.9, windows, y=-2.13)
    else:  # Dormers.
        for dx in (-width * 0.25, width * 0.25):
            w.box((dx, -1.3, height + 0.9), (1.2, 1.0, 1.4), "Ink")
            gable(w, dx - 0.75, dx + 0.75, height + 1.55, 0.9, depth=1.0)
            arched_window(w, dx, height + 0.85, 0.55, 0.7, windows, y=-1.83)
    for k in range(rng.randint(1, 3)):                                              # Chimneys.
        cx = rng.uniform(-width * 0.4, width * 0.4)
        vs = A.chimney(w, rng.uniform(0.5, 0.75), height + roof_rise * 0.4, height + roof_rise + rng.uniform(0.6, 1.6),
                       mats=("Ink",))
        w.move(vs, pos=(cx, 0, 0))
    all_v = list(w.bm.verts)
    w.lean(all_v, 0.0, height + 7.0, dx=rng.uniform(-0.25, 0.25))                   # Age.
    o, _ = w.build(name, "Hotel")
    render(name, o, windows)


def far_spire(name, seed, kind):
    """Distant town landmarks for the far layer: a church spire or a mill chimney."""
    w = W.Workshop(MATS, seed=seed)
    if kind == "church":
        w.box((0, 0, 5), (5, 4, 10), "Ink")
        w.box((0, 0, 12.5), (2.6, 2.6, 5), "Ink")
        w.cylinder((0, 0, 19), 1.7, 8, "Ink", sides=4, top_radius=0.02)
        w.box((0, 0, 23.6), (0.08, 0.08, 1.6), "Ink")
        w.box((0, 0, 23.4), (0.8, 0.08, 0.08), "Ink")                                 # A cross.
    else:
        w.box((-3, 0, 3), (8, 6, 6), "Ink")
        w.cylinder((1.5, 0, 9), 0.9, 18, "Ink", sides=12, top_radius=0.6)
        w.box((1.5, 0, 18.2), (1.6, 1.6, 0.4), "Ink")
    o, _ = w.build(name, "Far")
    render(name, o)


# ---- props --------------------------------------------------------------------------------------------------------------

def lamp_post(name):
    """A cast-iron garden lamp: stepped base, fluted column, scrolls and a lantern."""
    w = W.Workshop(MATS, seed=7)
    w.lathe([(0, 0.22), (0.12, 0.22), (0.16, 0.15), (0.45, 0.12), (0.5, 0.08)], "Ink", sides=12)
    w.cylinder((0, 0, 2.0), 0.06, 3.0, "Ink", sides=10, top_radius=0.045)
    w.lathe([(1.0, 0.0), (1.0, 0.09), (1.1, 0.09), (1.1, 0.0)], "Ink", sides=10)
    for k in (-1, 1):
        A.scroll(w, k * 0.16, 3.0, 0.16, k, mat="Ink", radius=0.022)
    w.lathe([(3.5, 0.12), (3.62, 0.2), (3.95, 0.16), (4.05, 0.25), (4.25, 0.0)], "Ink", sides=8)
    w.box((0, -0.05, 3.78), (0.22, 0.05, 0.28), "Pane")
    o, _ = w.build(name, "Props")
    render(name, o)


def fence(name, length):
    """Wrought iron: spear-tipped bars, two rails, scrolls between the bars at the bottom."""
    w = W.Workshop(MATS, seed=11)
    n = int(length / 0.26)
    for i in range(n + 1):
        x = -length / 2 + i * length / n
        top = 2.0 if i % 5 == 0 else 1.75
        w.box((x, 0, top / 2), (0.035, 0.035, top), "Ink")
        w.lathe([(top, 0.0), (top + 0.02, 0.05), (top + 0.18, 0.0)], "Ink", sides=4, pos=(x, 0, 0))
        if i < n and i % 2 == 0:
            A.scroll(w, x + length / n / 2, 0.3, 0.09, 1, mat="Ink", radius=0.012)
    for z in (0.18, 1.45):
        w.box((0, 0, z), (length, 0.05, 0.05), "Ink")
    o, _ = w.build(name, "Props")
    render(name, o)


def statue(name):
    """A cloaked mourner with folded wings on a pedestal."""
    w = W.Workshop(MATS, seed=13)
    w.box((0, 0, 0.6), (1.2, 1.0, 1.2), "Ink", chamfer=0.05)
    w.box((0, 0, 1.25), (1.4, 1.1, 0.12), "Ink")
    w.lathe([(1.3, 0.42), (1.8, 0.36), (2.4, 0.26), (2.75, 0.2), (2.9, 0.12), (2.95, 0.0)], "Ink", sides=14)
    w.lathe([(2.92, 0.0), (2.98, 0.12), (3.2, 0.13), (3.32, 0.0)], "Ink", sides=12)  # Bowed head.
    for k in (-1, 1):
        vs = w.prism([(0.0, 2.75), (0.15, 2.2), (0.6, 1.6), (0.75, 2.4), (0.5, 3.1)], -0.04, 0.04, "Ink")
        for v in vs:
            v.co = Vector((k * (v.co.y + 0.1), 0.15, v.co.z))
    o, _ = w.build(name, "Props")
    render(name, o)


def urn(name):
    w = W.Workshop(MATS, seed=17)
    w.box((0, 0, 0.35), (0.7, 0.7, 0.7), "Ink")
    w.lathe([(0.7, 0.16), (0.85, 0.12), (1.1, 0.32), (1.4, 0.4), (1.6, 0.3), (1.7, 0.36), (1.76, 0.0)], "Ink", sides=16)
    for k in (-1, 1):
        A.scroll(w, k * 0.4, 1.45, 0.1, k, mat="Ink", radius=0.025)
    for i in range(6):  # Dead stalks.
        a = math.radians(w.rand(-35, 35))
        base = Vector((w.rand(-0.15, 0.15), 0, 1.7))
        tip = base + Vector((math.sin(a), 0, math.cos(a))) * w.rand(0.4, 0.8)
        P.tube_radii(w, P.branch_arc(w, base, tip, 0.06, 4), [0.018, 0.015, 0.012, 0.009, 0.006], "Ink", sides=5)
    o, _ = w.build(name, "Props")
    render(name, o)


def bench(name):
    w = W.Workshop(MATS, seed=19)
    for i in range(3):
        w.box((0, 0, 0.45 + i * 0.03), (1.6, 0.4, 0.05), "Ink")
    for i in range(3):
        w.box((0, 0.2, 0.62 + i * 0.12), (1.6, 0.04, 0.07), "Ink")
    for k in (-1, 1):
        w.box((k * 0.7, 0, 0.22), (0.07, 0.4, 0.45), "Ink")
        w.box((k * 0.7, 0.2, 0.6), (0.07, 0.06, 0.55), "Ink")
        A.scroll(w, k * 0.72, 0.3, 0.12, -k, mat="Ink", radius=0.02)
        w.box((k * 0.78, 0, 0.66), (0.06, 0.4, 0.04), "Ink")
    o, _ = w.build(name, "Props")
    render(name, o)


def write_manifest():
    lines = ['extends RefCounted', '## Generated by art/blender/silhouettes.py. Do not edit by hand.',
             '## Per sprite: image size (w, h) in metres, the ground point measured from the',
             '## image\'s left (ox) and bottom (oy) edges, and window rectangles [x, z, w, h].', '',
             'const SPRITES := ' + json.dumps(MANIFEST, indent="\t")]
    with open(os.path.join(OUT, "manifest.gd"), "w") as f:
        f.write("\n".join(lines) + "\n")


def main():
    os.makedirs(OUT, exist_ok=True)
    setup_scene()
    import soviet
    soviet.build_all(sys.modules[__name__])
    for i, (h, lean, spread) in enumerate([(8.0, 0.3, 1.0), (6.5, -0.4, 1.3), (9.0, 0.0, 0.8), (5.5, 0.6, 1.2)]):
        gnarled_tree("tree_%d" % (i + 1), 100 + i * 7, h, lean, spread)
    for i, (wd, ht) in enumerate([(1.9, 1.4), (1.7, 1.3), (2.0, 1.5)]):
        bush("bush_%d" % (i + 1), 200 + i, wd, ht)
    for i, (wd, fl, st) in enumerate([(10, 3, "gable"), (8, 2, "dormers"), (12, 3, "turret"), (9, 2, "gable"), (11, 2, "turret")]):
        hotel_wing("hotel_%d" % (i + 1), 300 + i * 3, wd, fl, st)
    far_spire("far_church", 401, "church")
    far_spire("far_mill", 402, "mill")
    lamp_post("lamp_post")
    fence("fence", 6.0)
    statue("statue")
    urn("urn")
    bench("bench")
    write_manifest()
    print("done:", len(MANIFEST), "sprites")


main()
