"""Plant tools for toy low-poly trees and ground cover (on top of workshop.Workshop): smooth curves with
parallel-transport frames, faceted tubes (one ring per point), arched branches, grooved trunks, diamond leaves with a
folded midrib, leaf clouds lit like a ball, baked leaf pivots for in-engine wind, fruits and hanging clusters, grass
blades and tufts, half-buried rocks, canopy anchors (empties) for an engine foliage system, and a preview ground.

Usage:  import workshop as W, plants as P
        w = W.Workshop(MATS, seed=41)
        vs = P.tube_radii(w, [(0, 0, 0), (0.05, 0, 0.8), (0, 0.05, 1.5)], [0.3, 0.26, 0.22], "Bark")
"""
import math
import os
import sys

from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rings as R  # noqa: E402

LIGHT = Vector((-0.45, -0.55, 0.7)).normalized()      # preview sun (front-left, high): used by light_color


# ---- curves -------------------------------------------------------------------------------------------------------------
def curve(ctrl, step=0.1):
    """Catmull-Rom through the control points, sampled every ~step meters. Returns [(point, t)] with t from 0 to 1."""
    P = [Vector(c) for c in ctrl]
    Q = [P[0] + (P[0] - P[1])] + P + [P[-1] + (P[-1] - P[-2])]
    pts = []
    for i in range(1, len(Q) - 2):
        p0, p1, p2, p3 = Q[i - 1], Q[i], Q[i + 1], Q[i + 2]
        n = max(2, math.ceil((p2 - p1).length / step))
        for k in range(n):
            s = k / n
            pts.append(0.5 * (2 * p1 + (p2 - p0) * s + (2 * p0 - 5 * p1 + 4 * p2 - p3) * s * s +
                              (3 * p1 - p0 - 3 * p2 + p3) * s ** 3))
    pts.append(P[-1])
    length = [0.0]
    for a, b in zip(pts[:-1], pts[1:]):
        length.append(length[-1] + (b - a).length)
    return [(p, c / length[-1]) for p, c in zip(pts, length)]


def frames(pts):
    """A frame that travels along the curve without twisting (parallel transport): (tangent, u, w) per point."""
    T = [(pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]).normalized() for k in range(len(pts))]
    ref = Vector((0, 0, 1)) if abs(T[0].z) < 0.9 else Vector((1, 0, 0))
    u = T[0].cross(ref).normalized()
    out = []
    for k, t in enumerate(T):
        if k:
            axis = T[k - 1].cross(t)
            if axis.length > 1e-6:
                u = Quaternion(axis.normalized(), math.asin(min(1.0, axis.length))) @ u
                u = (u - t * u.dot(t)).normalized()
        out.append((t, u, t.cross(u).normalized()))
    return out


def point_at(samples, t):
    """Point of a sampled curve at t (0..1)."""
    for (p0, t0), (p1, t1) in zip(samples[:-1], samples[1:]):
        if t0 <= t <= t1:
            return p0.lerp(p1, (t - t0) / max(t1 - t0, 1e-9))
    return samples[-1][0]


# ---- trunks and branches ------------------------------------------------------------------------------------------------
def tube_radii(w, pts, radii, mat, sides=7, smooth=False):
    """THE toy trunk/branch: one ring at each given point (no extra curve), a radius per point, flat caps. Low poly:
    few sides (trunk 7, branch 6, twig 5) and flat shading (smooth=False). Never round."""
    Pts = [Vector(q) for q in pts]
    fr = frames(Pts)
    m = w.mark()
    rings = []
    for p, r, (_, u, v) in zip(Pts, radii, fr):
        rings.append([w.bm.verts.new(p + r * (math.cos(2 * math.pi * j / sides) * u + math.sin(2 * math.pi * j / sides) * v))
                      for j in range(sides)])
    for X, Y in zip(rings[:-1], rings[1:]):
        R.bridge(w.bm, X, Y)
    w.bm.faces.new(list(reversed(rings[0])))
    w.bm.faces.new(rings[-1])
    vs, fs = w.since(m)
    w.paint(fs, mat)
    for f in fs:
        f.smooth = smooth
    return vs


def branch_arc(w, base, tip, curl=0.25, steps=5):
    """Points of a toy branch: a straight line from base to tip with one sine arc sideways and up."""
    base, tip = Vector(base), Vector(tip)
    side = Vector((w.rand(-1, 1), w.rand(-1, 1), 0)) * curl
    return [base.lerp(tip, i / steps) + side * math.sin(math.pi * i / steps) +
            Vector((0, 0, curl * 0.6 * math.sin(math.pi * i / steps))) for i in range(steps + 1)]


def grooved_tube(w, ctrl, radius, mat, sides=10, lobes=0, amp=None, twist=0.0, bark=0.025, tip=True, step=0.1,
                 turn=0.0, grooves=()):
    """Trunk or branch by floors along a smooth curve (stalks, blades, cords; or a detailed trunk when the project
    wants more realism). radius(t) and amp(t) are functions from 0 (foot) to 1 (tip); lobes = number of grooves (the
    ring waves r * (1 + amp * cos(lobes * theta + twist))), twist = turns of the grooves along the length; grooves =
    more layers [(n, amp, twist)]. tip=True closes in a point. Returns (vertices, samples)."""
    samples = curve(ctrl, step)
    pts = [p for p, _ in samples]
    fr = frames(pts)
    m = w.mark()
    rings = []
    for k, ((p, t), (tg, u, v)) in enumerate(zip(samples, fr)):
        if tip and k == len(pts) - 1:
            rings.append([w.bm.verts.new(p)])
            continue
        r = radius(t)
        a_l = amp(t) if amp else 0.0
        tw = turn + twist * 2 * math.pi * t
        ring = []
        for j in range(sides):
            th = 2 * math.pi * j / sides
            wave = a_l * math.cos(lobes * th + tw)
            for n2, a2, tw2 in grooves:
                wave += a2 * math.cos(n2 * th + turn * 1.7 + tw2 * 2 * math.pi * t)
            rr = r * (1 + wave) * (1 + w.rand(-bark, bark))
            ring.append(w.bm.verts.new(p + rr * (math.cos(th) * u + math.sin(th) * v)))
        rings.append(ring)
    for X, Y in zip(rings[:-1], rings[1:]):
        if len(Y) == 1:
            for j in range(len(X)):
                w.bm.faces.new((X[j], X[(j + 1) % len(X)], Y[0]))
        else:
            R.bridge(w.bm, X, Y)
    w.bm.faces.new(list(reversed(rings[0])))
    if len(rings[-1]) > 1:
        w.bm.faces.new(rings[-1])
    vs, fs = w.since(m)
    w.paint(fs, mat)
    return vs, samples


# ---- leaves ---------------------------------------------------------------------------------------------------------------
def leaf(w, c, normal, length, width, fold, mat, turn=None, thickness=0.012):
    """Diamond leaf with a folded midrib (the halves rise in a V), with thickness: 8 vertices, closed mesh.
    c = center, normal = where the face looks, turn = angle of the tip around the normal. Registers the leaf in
    w.leaves so bake_leaf_pivots() can store its center."""
    n = Vector(normal).normalized()
    ref = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))
    a = n.cross(ref).normalized()
    a = Quaternion(n, w.rand(0, 2 * math.pi) if turn is None else turn) @ a
    b = n.cross(a)
    c = Vector(c)
    tip, base = c + a * length * 0.55, c - a * length * 0.45
    left = c - b * width / 2 + a * length * 0.05 + n * fold
    right = c + b * width / 2 + a * length * 0.05 + n * fold
    top = [w.bm.verts.new(v) for v in (base, right, tip, left)]
    bottom = [w.bm.verts.new(v - n * thickness) for v in (base, right, tip, left)]
    fs = [w.bm.faces.new((top[0], top[1], top[2])), w.bm.faces.new((top[0], top[2], top[3])),
          w.bm.faces.new((bottom[2], bottom[1], bottom[0])), w.bm.faces.new((bottom[3], bottom[2], bottom[0]))]
    for k in range(4):
        fs.append(w.bm.faces.new((top[(k + 1) % 4], top[k], bottom[k], bottom[(k + 1) % 4])))
    w.paint(fs, mat)
    if not hasattr(w, "leaves"):
        w.leaves = []
    w.leaves.append(top + bottom)
    return set(top + bottom)


def bake_leaf_pivots(w):
    """Stores the center of each leaf in its vertices, in two UV maps: Pivot = (x, y) and PivotZ = (z, 1); everything
    else gets (0, 0). An engine shader can then flap each leaf around its own center (see engine/plant_wind.hlsl).
    Blender (x, y, z) usually arrives in a Y-up engine object space as (x, z, y): check once by reading the imported
    mesh. Call after any lean (the center moves too) and before w.build()."""
    uv = w.bm.loops.layers.uv.get("Pivot") or w.bm.loops.layers.uv.new("Pivot")
    uv2 = w.bm.loops.layers.uv.get("PivotZ") or w.bm.loops.layers.uv.new("PivotZ")
    for f in w.bm.faces:
        for lp in f.loops:
            lp[uv].uv = (0.0, 0.0)
            lp[uv2].uv = (0.0, 0.0)
    for vs in getattr(w, "leaves", []):
        alive = [v for v in vs if v.is_valid]
        if not alive:
            continue
        c = sum((v.co for v in alive), Vector()) / len(alive)
        for v in alive:
            for lp in v.link_loops:
                lp[uv].uv = (c.x, c.y)
                lp[uv2].uv = (c.z, 1.0)


def light_color(normal, height, mats=("LeafShadow", "Leaf", "LeafLight")):
    """Two-tone-by-light look in 3 materials: shadow, mid and lit, from the normal against the sun and the height in the
    blob."""
    v = 0.6 * Vector(normal).normalized().dot(LIGHT) + 0.4 * height
    return mats[0] if v < -0.05 else mats[1] if v < 0.38 else mats[2]


def leaf_cloud(w, center, r, n, length=0.3, squash=0.85, dry=0.04, core=False,
               mats=("LeafShadow", "Leaf", "LeafLight"), dry_mat="LeafDry"):
    """A canopy blob made of n leaves near the skin (more on top, few below, flattened bottom), the normal pulled 80 %
    outward (lights like a ball) and the color by light. core=True adds a dark inner blob (usually not needed)."""
    cx, cy, cz = center
    vs = set()
    if core:
        vs |= w.lathe([(-r * 0.4 * squash, 0.0), (-r * 0.28 * squash, r * 0.5), (0.0, r * 0.64),
                       (r * 0.36 * squash, r * 0.52), (r * 0.58 * squash, 0.0)], mats[0], sides=9,
                      pos=(cx, cy, cz), ring_turn=w.rand(0, 40))
    made = 0
    while made < n:
        d = Vector((w.rand(-1, 1), w.rand(-1, 1), w.rand(-1, 1)))
        if d.length > 1 or d.length < 0.2:
            continue
        d.normalize()
        if d.z < -0.45 and w.rand(0, 1) < 0.75:              # the bottom barely shows: few leaves
            continue
        rho = r * (0.66 + 0.36 * w.rand(0, 1) ** 0.6)        # a deep layer covers the inside
        sz = squash if d.z > 0 else squash * 0.6             # flattened bottom
        p = Vector((cx + d.x * rho, cy + d.y * rho, cz + d.z * rho * sz))
        rnd = Vector((w.rand(-1, 1), w.rand(-1, 1), w.rand(-1, 1)))
        nrm = (rnd.normalized() * 0.2 + d * 0.8).normalized()
        mat = dry_mat if w.rand(0, 1) < dry else light_color(nrm, d.z, mats)
        s = w.rand(0.8, 1.2)
        vs |= leaf(w, p, nrm, length * s, length * 0.52 * s, length * 0.1 * s, mat)
        made += 1
    return vs


# ---- fruits ---------------------------------------------------------------------------------------------------------------
def fruit(w, c, r, mat, crown_mat="BarkDark"):
    """Round fruit with 8 sides and a small dark crown on top."""
    c = Vector(c)
    vs = w.lathe([(-r, 0.0), (-r * 0.75, r * 0.68), (-r * 0.1, r), (r * 0.6, r * 0.82), (r * 0.92, r * 0.35),
                  (r, 0.0)], mat, sides=8, pos=tuple(c), ring_turn=w.rand(0, 45))
    vs |= w.lathe([(0, r * 0.28), (r * 0.18, 0.0)], crown_mat, sides=5, pos=tuple(c + Vector((0, 0, r * 0.93))))
    return vs


def fruit_cluster(w, base, outward, r_fruit, n, mats, stalk_mat="BarkDark"):
    """Hanging cluster: a stalk that leaves the canopy, curves down, and n fruits around its end. Each fruit stem starts
    2 cm inside the stalk at its own point (stems starting at the exact same point weld into non-manifold vertices)."""
    base, f = Vector(base), Vector(outward).normalized()
    mid = base + f * 0.22 + Vector((0, 0, -0.04))
    end = base + f * 0.3 + Vector((0, 0, -0.2))
    vs, _ = grooved_tube(w, [base, mid, end], lambda t: 0.016 * (1 - 0.4 * t), stalk_mat, sides=4, tip=False,
                         step=0.06, bark=0.0)
    for k in range(n):
        a = 2 * math.pi * k / n + w.rand(-0.4, 0.4)
        p = end + Vector((math.cos(a) * r_fruit * 1.1, math.sin(a) * r_fruit * 1.1, -r_fruit * w.rand(0.6, 1.3)))
        start = end + Vector((math.cos(a) * 0.004, math.sin(a) * 0.004, -0.02))
        vs |= w.tube([tuple(start), tuple(p + Vector((0, 0, r_fruit * 0.9)))], 0.008, stalk_mat, sides=4)
        vs |= fruit(w, p, r_fruit * w.rand(0.85, 1.1), w.rng.choice(mats), stalk_mat)
    return vs


# ---- ground ---------------------------------------------------------------------------------------------------------------
def grass_blade(w, base, direction, length, width, mat, curl=0.35):
    """Grass blade: a triangular ribbon (3 sides) that thins and falls toward the direction."""
    b = Vector(base)
    d = Vector(direction).normalized()
    ctrl = [b, b + Vector((0, 0, length * 0.45)) + d * length * 0.12, b + Vector((0, 0, length * 0.8)) + d * length * curl,
            b + Vector((0, 0, length * 0.85)) + d * length * (curl + 0.3)]
    vs, _ = grooved_tube(w, ctrl, lambda t: width * (1 - t * 0.85), mat, sides=3, step=length / 4, bark=0.0)
    return vs


def grass_tuft(w, pos, n, height, mats):
    """Grass tuft: n blades opening like a fan, the outer ones lying lower."""
    vs = set()
    for k in range(n):
        a = 2 * math.pi * k / n + w.rand(-0.3, 0.3)
        out = w.rand(0.2, 1.0)
        base = Vector(pos) + Vector((math.cos(a), math.sin(a), 0)) * 0.05 * out
        vs |= grass_blade(w, base, (math.cos(a), math.sin(a), 0), height * w.rand(0.6, 1.1), w.rand(0.012, 0.018),
                          w.rng.choice(mats), curl=0.15 + 0.4 * out)
    return vs


def rock(w, pos, size, mat):
    """Faceted half-buried rock: a low 7-sided blob with shaken vertices."""
    s = size
    vs = w.lathe([(-s * 0.3, s * 0.55), (0.0, s * 0.62), (s * 0.28, s * 0.45), (s * 0.45, s * 0.15),
                  (s * 0.5, 0.0)], mat, sides=7, ring_turn=w.rand(0, 50))
    for v in sorted(vs, key=lambda v: tuple(v.co)):    # stable order: same seed, same rock
        v.co += Vector((w.rand(-1, 1), w.rand(-1, 1), w.rand(-0.5, 0.5))) * s * 0.08
    return w.move(vs, (w.rand(-8, 8), w.rand(-8, 8), w.rand(0, 90)), pos)


# ---- engine canopy and preview ----------------------------------------------------------------------------------------------
def canopy_anchors(tree_obj, anchors, lean=(0.0, 0.0, 0.0, 1.0), suffix="_Canopy"):
    """Empties <tree name><suffix><n> parented to the tree: position = blob center (with the same lean as the tree) and
    scale = cloud radius, for an engine that grows its own foliage cloud at each anchor.
    IMPORTANT: set the LOCAL position (e.location). Assigning matrix_world right after moving the parent uses the
    parent's stale matrix and adds the parent offset twice: the foliage ends up meters away from the branches."""
    import bpy
    dx, dy, z0, z1 = lean
    col = tree_obj.users_collection[0]
    made = []
    for i, (c, radius) in enumerate(anchors, 1):
        p = Vector(c).copy()
        if p.z > z0:                                      # the same lean as Workshop.lean
            t = min(1.0, (p.z - z0) / (z1 - z0))
            p.x += dx * math.sin(math.pi * 0.5 * t) ** 2
            p.y += dy * math.sin(math.pi * t)
        e = bpy.data.objects.new(f"{tree_obj.name}{suffix}{i}", None)
        col.objects.link(e)
        e.parent = tree_obj
        e.location = p
        e.scale = (radius, radius, radius)
        e.empty_display_type = "SPHERE"
        made.append(e)
    return made


def preview_ground(x0, x1, hexcolor="#E9AE7E", name="Preview_Ground", collection="Preview Ground"):
    """A flat ground plane only for renders (not part of the plant), so roots and buried rocks disappear like in game."""
    import bpy
    import workshop as W
    o = bpy.data.objects.get(name)
    if o is None:
        o = bpy.data.objects.new(name, bpy.data.meshes.new(name))
        col = bpy.data.collections.get(collection) or bpy.data.collections.new(collection)
        if col.name not in bpy.context.scene.collection.children:
            bpy.context.scene.collection.children.link(col)
        col.objects.link(o)
    me = o.data
    me.clear_geometry()
    me.from_pydata([(x0, -9, 0), (x1, -9, 0), (x1, 9, 0), (x0, 9, 0)], [], [(0, 1, 2, 3)])
    me.materials.clear()
    me.materials.append(W.material("PreviewGround", hexcolor))
    return o
