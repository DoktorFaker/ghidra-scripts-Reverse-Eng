"""The Soviet town, 1986: buildings, the power plant, vehicles, shops and the clutter
of a town left in a hurry. Built with the blender-object-bundle library (lib/) and
rendered as silhouettes by silhouettes.py (see build_all at the bottom).

Conventions: x right, z up, y depth (the camera looks from -y). Window panes and
lettering use the "Pane" material (grey); everything else is "Ink" (white).
"""
import math

from mathutils import Vector

G = None  # The silhouettes module (render, text, Workshop, MATS), set by build_all.


def _w(seed):
    return G.W.Workshop(G.MATS, seed=seed)


# Pixels per metre per sprite: distant giants need far fewer than a CRT on the ground.
PPM = {"reactor": 12, "cooling_tower": 12, "pylon": 18, "block_9a": 20, "block_9b": 20, "block_5": 20,
       "block_16": 20, "hotel_soviet": 22, "ferris_frame": 28, "ferris_wheel": 28, "helicopter": 28,
       "bus": 48, "shop_gastronom": 48, "shop_produkty": 48, "shop_apteka": 48, "shop_kino": 48,
       "crt_computer": 128, "crt_tv": 128, "typewriter": 128, "rotary_phone": 128, "radio": 128,
       "gas_mask": 128, "doll": 128, "barrel": 96, "fridge": 96, "rad_sign": 96}


def _done(w, name, windows=(), extra=()):
    o, _ = w.build(name, "Soviet")
    G.render(name, o, windows, extra, ppm=PPM.get(name, 64))


def _wheels(w, xs, r, y=0.0):
    for x in xs:
        w.cylinder((x, y - 0.6, r), r, 0.35, "Ink", sides=20, rot=(90, 0, 0))


# ---- the power plant, on the horizon ---------------------------------------------------------------------------

def reactor(name):
    """The reactor building, a turbine hall, and the tall striped ventilation stack
    held in its lattice frame."""
    w = _w(501)
    w.box((0, 0, 14), (34, 20, 28), "Ink")                  # Reactor block.
    w.box((-8, 0, 30), (12, 16, 5), "Ink")                  # Raised hall on top.
    w.box((32, 0, 9), (34, 18, 18), "Ink")                  # Turbine hall.
    for i in range(10):
        w.box((18 + i * 3.2, -9.05, 13), (1.6, 0.1, 6), "Pane")
    # The ventilation stack: bands of light and dark, and a lattice tower round it.
    sx = 6.0
    h = 75.0
    for k in range(10):
        z0 = 28 + k * (h - 28) / 10
        w.cylinder((sx, 0, z0 + (h - 28) / 20), 2.4 - k * 0.08, (h - 28) / 10, "Pane" if k % 2 else "Ink",
                   sides=18, top_radius=2.4 - (k + 1) * 0.08)
    for side in (-1, 1):
        for k in range(7):
            z = 28 + k * 6.5
            w.bar((sx + side * 4.5, 0, z), (sx + side * 3.8, 0, z + 6.5), (0.25, 0.25), "Ink")
            w.bar((sx + side * 4.5, 0, z), (sx - side * 3.8, 0, z + 6.5), (0.12, 0.12), "Ink")
        w.bar((sx + side * 4.6, 0, 28), (sx + side * 3.0, 0, 74), (0.35, 0.35), "Ink")
    _done(w, name)


def cooling_tower(name):
    w = _w(502)
    prof = []
    for i in range(21):
        z = i * 2.4
        t = i / 20.0
        prof.append((z, 22.0 - 13.0 * math.sin(t * math.pi * 0.62) + 2.0 * t * t))
    w.lathe(prof, "Ink", sides=40)
    for i in range(18):  # Scaffolding cranes on an unfinished tower.
        w.bar((-26 + i * 3, 0, 0), (-26 + i * 3, 0, 2.5), (0.2, 0.2), "Ink")
    _done(w, name)


def pylon(name):
    """A lattice power pylon with three cross-arms."""
    w = _w(503)
    H = 32.0
    for side in (-1, 1):
        w.bar((side * 4.0, 0, 0), (side * 0.6, 0, H), (0.35, 0.35), "Ink")
    for k in range(9):
        z0 = k * H / 9
        z1 = (k + 1) * H / 9
        x0 = 4.0 - 3.4 * k / 9
        x1 = 4.0 - 3.4 * (k + 1) / 9
        w.bar((-x0, 0, z0), (x1, 0, z1), (0.12, 0.12), "Ink")
        w.bar((x0, 0, z0), (-x1, 0, z1), (0.12, 0.12), "Ink")
        w.bar((-x1, 0, z1), (x1, 0, z1), (0.15, 0.15), "Ink")
    for z, span in ((H * 0.62, 7.0), (H * 0.78, 9.0), (H * 0.94, 6.0)):
        w.bar((-span, 0, z), (span, 0, z), (0.3, 0.3), "Ink")
        w.bar((-span, 0, z), (-1.0, 0, z + 1.8), (0.15, 0.15), "Ink")
        w.bar((span, 0, z), (1.0, 0, z + 1.8), (0.15, 0.15), "Ink")
        for x in (-span, span):
            w.cylinder((x, 0, z - 0.6), 0.12, 1.2, "Ink", sides=6)
    _done(w, name)


# ---- the town ---------------------------------------------------------------------------------------------------------

def panel_block(name, seed, storeys, sections, slogan=None):
    """A prefabricated apartment block: a grid of windows, loggias on every other
    column, lift houses and aerials on the roof, maybe a slogan on a rooftop frame."""
    w = _w(seed)
    rng = w.rng
    width = sections * 12.0
    fh = 2.8
    H = storeys * fh + 1.0
    windows = []
    w.box((0, 0, H / 2), (width, 12, H), "Ink")
    cols = sections * 6
    for f in range(storeys):
        for c in range(cols):
            cx = -width / 2 + width * (c + 0.5) / cols
            cz = 1.6 + f * fh
            if c % 2 == 1 and f > 0:                         # Loggia: a slab with a dark opening.
                w.box((cx, -6.35, cz - 0.55), (1.9, 0.7, 0.9), "Ink")
                w.box((cx, -6.75, cz + 0.2), (1.6, 0.08, 0.9), "Pane")
            else:
                w.box((cx, -6.04, cz), (1.3, 0.1, 1.35), "Pane")
            windows.append((cx - 0.65, cz - 0.67, 1.3, 1.35))
    for k in range(sections):                                 # Lift houses and aerials.
        x = -width / 2 + 12 * (k + 0.5)
        w.box((x, 0, H + 1.4), (4, 4, 2.8), "Ink")
        for a in range(rng.randint(1, 3)):
            ax = x + rng.uniform(-5, 5)
            w.bar((ax, -2, H), (ax, -2, H + rng.uniform(2.5, 4.5)), (0.08, 0.08), "Ink")
            w.bar((ax - 0.7, -2, H + 2.4), (ax + 0.7, -2, H + 2.4), (0.06, 0.06), "Ink")
    extra = []
    if slogan:
        top = H + 0.4
        for i in range(9):
            x = -width * 0.35 + i * width * 0.7 / 8
            w.bar((x, -5, top), (x, -5, top + 3.4), (0.15, 0.15), "Ink")
        w.bar((-width * 0.36, -5, top + 3.4), (width * 0.36, -5, top + 3.4), (0.15, 0.15), "Ink")
        extra.append(G.text(slogan, 2.6, (0, -5.3, top + 0.5), mat="Ink", extrude=0.1))
    _done(w, name, windows, extra)


def hotel(name):
    """The town hotel: a long modernist slab with ribbon windows and its name in
    big letters on the roof."""
    w = _w(511)
    W_, H = 40.0, 17.0
    windows = []
    w.box((0, 0, H / 2), (W_, 14, H), "Ink")
    w.box((-W_ / 2 + 4, -2, 2.2), (14, 18, 4.4), "Ink")     # Lobby wing in front.
    for f in range(4):
        z = 5.6 + f * 2.9
        for c in range(14):
            x = -W_ / 2 + 1.5 + c * 2.8
            w.box((x, -7.04, z), (2.3, 0.1, 1.5), "Pane")
            windows.append((x - 1.15, z - 0.75, 2.3, 1.5))
    for i in range(8):
        x = -W_ * 0.3 + i * W_ * 0.6 / 7
        w.bar((x, -6, H), (x, -6, H + 3.6), (0.18, 0.18), "Ink")
    extra = [G.text("ГОСТИНИЦА", 3.0, (0, -6.3, H + 0.6), mat="Ink", extrude=0.12)]
    _done(w, name, windows, extra)


def ferris_frame(name):
    """The amusement-park wheel's legs and hub (the wheel turns separately)."""
    w = _w(521)
    R = 13.0
    hub = (0, 0, R + 2.5)
    for side in (-1, 1):
        w.bar((side * 7.5, -1.5, 0), hub, (0.5, 0.5), "Ink")
        w.bar((side * 7.5, 1.5, 0), hub, (0.5, 0.5), "Ink")
        w.bar((side * 5.2, 0, 5.0), (side * 1.8, 0, 12.0), (0.2, 0.2), "Ink")
    w.cylinder((0, -1.0, R + 2.5), 0.9, 3.4, "Ink", sides=16, rot=(90, 0, 0))
    w.box((0, 0, 0.4), (18, 4, 0.8), "Ink")
    _done(w, name)


def ferris_wheel(name):
    """The wheel itself: rims, spokes and cross-bracing, centred on its hub (z = 0
    is the hub height here, so the game can spin it about its middle)."""
    w = _w(522)
    R = 13.0
    n = 16
    for rim_r in (R, R - 1.2):
        pts = [(rim_r * math.cos(2 * math.pi * k / 64), -1.5, rim_r * math.sin(2 * math.pi * k / 64)) for k in range(65)]
        w.tube(pts, 0.16, "Ink", sides=6)
    for k in range(n):
        a = 2 * math.pi * k / n
        b = 2 * math.pi * (k + 1) / n
        w.bar((0, -1.5, 0), (R * math.cos(a), -1.5, R * math.sin(a)), (0.12, 0.12), "Ink")
        w.bar(((R - 1.2) * math.cos(a), -1.5, (R - 1.2) * math.sin(a)), (R * math.cos(b), -1.5, R * math.sin(b)),
              (0.08, 0.08), "Ink")
    w.cylinder((0, -1.6, 0), 1.0, 0.6, "Ink", sides=16, rot=(90, 0, 0))
    _done(w, name)


def ferris_cabin(name):
    w = _w(523)
    w.bar((0, 0, 0), (0, 0, -1.0), (0.08, 0.08), "Ink")
    w.box((0, 0, -1.15), (1.9, 1.5, 0.15), "Ink")
    w.box((0, 0, -2.3), (1.8, 1.5, 1.5), "Ink", taper=0.85)
    w.box((0, -0.8, -2.1), (1.2, 0.05, 0.6), "Pane")
    _done(w, name)


# ---- streets and shops -------------------------------------------------------------------------------------------------

def shopfront(name, label, seed, width=14.0):
    """A ground-floor shop under a two-storey building: big windows, a door, a sign."""
    w = _w(seed)
    H = 8.5
    w.box((0, 0, H / 2), (width, 8, H), "Ink")
    windows = []
    n = int(width / 3.2)
    for i in range(n):
        x = -width / 2 + width * (i + 0.5) / n
        if i == n // 2:
            w.box((x, -4.04, 1.2), (1.4, 0.1, 2.4), "Pane")             # Door.
        else:
            w.box((x, -4.04, 1.6), (2.4, 0.1, 2.4), "Pane")             # Shop window.
        w.box((x, -4.04, 6.1), (1.4, 0.1, 1.6), "Pane")
        windows.append((x - 0.7, 5.3, 1.4, 1.6))
    w.box((0, -4.3, 3.6), (width * 0.86, 0.5, 1.2), "Ink")              # Sign board.
    extra = [G.text(label, 0.85, (0, -4.62, 3.15), mat="Pane")]
    _done(w, name, windows, extra)


def kiosk(name):
    """A newspaper kiosk (Soyuzpechat): glass all round, papers clipped in the windows."""
    w = _w(531)
    w.box((0, 0, 0.5), (3.2, 2.4, 1.0), "Ink")
    w.box((0, 0, 1.75), (3.2, 2.4, 1.5), "Pane")
    for x in (-1.55, -0.52, 0.52, 1.55):
        w.box((x, -1.25, 1.75), (0.08, 0.1, 1.5), "Ink")
    for i in range(5):
        w.box((-1.2 + i * 0.6, -1.3, 2.05), (0.4, 0.04, 0.5), "Ink")    # Papers on display.
    w.box((0, 0, 2.75), (3.6, 2.8, 0.5), "Ink")
    w.box((0, 0, 3.15), (2.6, 0.3, 0.45), "Ink")
    extra = [G.text("СОЮЗПЕЧАТЬ", 0.3, (0, -0.2, 2.98), mat="Pane")]
    _done(w, name, (), extra)


def bus_stop(name):
    w = _w(532)
    w.box((0, 0.6, 1.3), (5.0, 0.15, 2.6), "Ink")                        # Mosaic back wall.
    for k in range(6):
        w.box((-2.0 + k * 0.8, 0.5, 1.3 + (k % 2) * 0.4), (0.5, 0.05, 0.5), "Pane")
    w.box((0, 0, 2.7), (5.6, 2.0, 0.18), "Ink")
    for x in (-2.4, 2.4):
        w.box((x, 0, 1.3), (0.15, 1.6, 2.6), "Ink")
    w.box((0, 0.2, 0.5), (4.0, 0.5, 0.08), "Ink")
    _done(w, name)


def phone_box(name):
    w = _w(533)
    w.box((0, 0, 1.15), (1.0, 1.0, 2.3), "Ink")
    w.box((0, -0.52, 1.3), (0.7, 0.04, 1.4), "Pane")
    for z in (0.95, 1.4, 1.85):
        w.box((0, -0.55, z), (0.7, 0.03, 0.05), "Ink")
    w.box((0, 0, 2.4), (1.15, 1.15, 0.18), "Ink")
    _done(w, name)


def street_lamp(name):
    """A tall concrete street lamp with a curved arm, the Soviet kind."""
    w = _w(534)
    w.cylinder((0, 0, 4.5), 0.16, 9.0, "Ink", sides=8, top_radius=0.09)
    pts = [(0, 0, 8.6), (0.5, 0, 9.3), (1.4, 0, 9.55), (2.2, 0, 9.4)]
    w.tube(pts, 0.07, "Ink", sides=6, smooth=4)
    w.box((2.35, 0, 9.3), (0.9, 0.35, 0.22), "Ink", taper=0.7)
    _done(w, name)


def concrete_fence(name):
    """The standard concrete fence panel with its diamond pattern."""
    w = _w(535)
    w.box((0, 0, 1.25), (4.0, 0.15, 2.5), "Ink")
    for row in range(4):
        for col in range(7):
            x = -1.7 + col * 0.56 + (0.28 if row % 2 else 0)
            z = 0.45 + row * 0.55
            if x < 1.8:
                # Built at the origin, turned 45 degrees, then moved into place.
                vs = w.box((0, 0, 0), (0.28, 0.04, 0.28), "Pane")
                w.move(vs, rot=(0, 45, 0), pos=(x, -0.09, z))
    for x in (-2.0, 2.0):
        w.box((x, 0, 1.35), (0.25, 0.3, 2.7), "Ink")
    _done(w, name)


def barbed_fence(name):
    w = _w(536)
    for i in range(4):
        x = -4.5 + i * 3.0
        w.bar((x, 0, 0), (x, 0, 2.4), (0.1, 0.1), "Ink")
        w.bar((x, 0, 2.4), (x + 0.4, 0, 2.8), (0.06, 0.06), "Ink")
    for z in (0.5, 1.0, 1.5, 2.0, 2.5):
        pts = [(-4.6 + k * 0.3, 0, z + 0.05 * math.sin(k * 1.7)) for k in range(31)]
        w.tube(pts, 0.015, "Ink", sides=4)
        for k in range(0, 30, 2):                                          # Barbs.
            x = -4.5 + k * 0.3
            w.bar((x - 0.06, 0, z - 0.06), (x + 0.06, 0, z + 0.06), (0.012, 0.012), "Ink")
    _done(w, name)


def watchtower(name):
    w = _w(537)
    for side in (-1, 1):
        w.bar((side * 1.6, 0, 0), (side * 1.0, 0, 6.0), (0.18, 0.18), "Ink")
        for k in range(3):
            w.bar((side * (1.6 - 0.2 * k), 0, k * 2), (-side * (1.6 - 0.2 * (k + 1)), 0, (k + 1) * 2), (0.08, 0.08), "Ink")
    w.box((0, 0, 6.6), (2.8, 2.8, 1.2), "Ink")
    w.box((0, -1.45, 6.8), (2.2, 0.05, 0.5), "Pane")
    w.box((0, 0, 7.6), (3.4, 3.4, 0.25), "Ink", taper=0.3)
    _done(w, name)


def monument(name):
    """A plinth and a figure holding a torch high: the town's monument."""
    w = _w(538)
    w.box((0, 0, 1.6), (2.2, 2.2, 3.2), "Ink", chamfer=0.1)
    w.box((0, 0, 3.3), (2.6, 2.6, 0.2), "Ink")
    w.lathe([(3.4, 0.45), (4.2, 0.38), (5.2, 0.42), (5.9, 0.3), (6.15, 0.14), (6.3, 0.0)], "Ink", sides=12)
    w.lathe([(6.2, 0.0), (6.3, 0.18), (6.6, 0.18), (6.72, 0.0)], "Ink", sides=10)
    w.bar((0.25, 0, 5.8), (0.9, 0, 7.4), (0.13, 0.13), "Ink")                # Arm up.
    w.lathe([(7.3, 0.08), (7.6, 0.16), (8.0, 0.0)], "Ink", sides=8, pos=(0.95, 0, 0))  # Torch flame.
    w.bar((-0.3, 0, 5.8), (-0.8, 0, 4.6), (0.12, 0.12), "Ink")
    _done(w, name)


# ---- vehicles ------------------------------------------------------------------------------------------------------------

def lada(name):
    w = _w(541)
    w.box((0, 0, 0.75), (4.1, 1.6, 0.7), "Ink", chamfer=0.1)
    w.box((-0.2, 0, 1.35), (2.2, 1.4, 0.6), "Ink", taper=0.78)
    w.box((-0.75, -0.72, 1.33), (0.8, 0.04, 0.42), "Pane")
    w.box((0.25, -0.72, 1.33), (0.8, 0.04, 0.42), "Pane")
    _wheels(w, (-1.3, 1.3), 0.33)
    w.box((2.05, -0.5, 0.75), (0.1, 0.3, 0.2), "Pane")
    _done(w, name)


def bus(name):
    """An old city bus, windows out, tyres flat."""
    w = _w(542)
    w.box((0, 0, 1.75), (11.0, 2.5, 2.7), "Ink", chamfer=0.2)
    for i in range(8):
        x = -4.6 + i * 1.3
        w.box((x, -1.27, 2.3), (1.05, 0.04, 0.9), "Pane")
    w.box((5.35, -1.27, 1.7), (0.6, 0.04, 1.8), "Pane")
    _wheels(w, (-3.4, 3.6), 0.5)
    _done(w, name)


def helicopter(name):
    """A big transport helicopter, side on (the rotor is drawn by the game)."""
    w = _w(543)
    w.lathe([(-9, 0.0), (-8.6, 0.9), (-6, 1.35), (-1, 1.45), (1.5, 1.2), (2.5, 0.0)], "Ink", sides=16,
            rot=(0, 90, 0), pos=(0, 0, 3))
    w.tube([(2.0, 0, 3.4), (7.0, 0, 3.6), (11.5, 0, 4.0)], 0.35, "Ink", sides=8)
    w.box((11.6, 0, 4.8), (0.8, 0.2, 1.8), "Ink", rot=(0, -15, 0))
    w.box((-3, 0, 4.85), (4, 1.6, 0.7), "Ink")
    w.cylinder((-3, 0, 5.5), 0.25, 0.8, "Ink", sides=8)
    for x in (-6.5, -1.0):
        w.bar((x, 0, 1.6), (x, 0, 0.9), (0.12, 0.12), "Ink")
        w.cylinder((x, -0.6, 0.6), 0.35, 0.25, "Ink", sides=12, rot=(90, 0, 0))
    for i in range(4):
        w.cylinder((-7 + i * 1.3, -1.4, 3.3), 0.3, 0.05, "Pane", sides=12, rot=(90, 0, 0))
    _done(w, name)


def kvass_tank(name):
    """The yellow kvass barrel-trailer from every 80s street corner."""
    w = _w(544)
    w.lathe([(-1.8, 0.0), (-1.75, 0.7), (1.75, 0.7), (1.8, 0.0)], "Ink", sides=20, rot=(0, 90, 0), pos=(0, 0, 1.25))
    _wheels(w, (0.0,), 0.38)
    w.bar((1.8, 0, 0.9), (3.0, 0, 0.4), (0.1, 0.1), "Ink")
    w.box((-1.9, 0, 0.55), (0.15, 0.15, 1.1), "Ink")
    extra = [G.text("КВАС", 0.42, (0, -0.75, 1.1), mat="Pane")]
    _done(w, name, (), extra)


# ---- things left lying around -------------------------------------------------------------------------------------------

def crt_computer(name):
    """A home computer of the time: a boxy monitor on a keyboard unit."""
    w = _w(551)
    w.box((0, 0, 0.09), (0.62, 0.3, 0.09), "Ink", taper=0.9)
    for i in range(9):
        w.box((-0.25 + i * 0.062, -0.16, 0.13), (0.045, 0.02, 0.02), "Pane")
    w.box((0, 0.05, 0.44), (0.5, 0.42, 0.42), "Ink", chamfer=0.03)
    w.box((0, -0.17, 0.45), (0.38, 0.02, 0.3), "Pane")
    w.box((0.18, 0.05, 0.75), (0.02, 0.02, 0.2), "Ink", rot=(0, 20, 0))
    _done(w, name)


def crt_tv(name):
    w = _w(552)
    w.box((0, 0, 0.75), (0.75, 0.55, 0.6), "Ink", chamfer=0.05)
    w.box((-0.08, -0.29, 0.75), (0.48, 0.02, 0.42), "Pane")
    for x in (0.25, 0.3):
        w.cylinder((x, -0.29, 0.85 - (x - 0.25) * 4), 0.035, 0.04, "Pane", sides=8, rot=(90, 0, 0))
    for x in (-0.28, 0.28):
        w.bar((x, 0, 0.45), (x * 1.2, 0, 0.0), (0.03, 0.03), "Ink")
    w.bar((0.0, 0.1, 1.05), (-0.3, 0.1, 1.45), (0.012, 0.012), "Ink")
    w.bar((0.0, 0.1, 1.05), (0.25, 0.1, 1.5), (0.012, 0.012), "Ink")
    _done(w, name)


def typewriter(name):
    w = _w(553)
    w.box((0, 0, 0.08), (0.5, 0.4, 0.16), "Ink", taper=0.85)
    w.cylinder((0, 0.1, 0.22), 0.05, 0.6, "Ink", sides=10, rot=(0, 90, 0))
    w.box((0, 0.12, 0.38), (0.36, 0.01, 0.3), "Pane")
    _done(w, name)


def rotary_phone(name):
    w = _w(554)
    w.box((0, 0, 0.07), (0.24, 0.22, 0.14), "Ink", taper=0.75)
    w.tube([(-0.12, 0, 0.17), (-0.06, 0, 0.21), (0.06, 0, 0.21), (0.12, 0, 0.17)], 0.025, "Ink", sides=6, smooth=3)
    w.cylinder((0, -0.12, 0.08), 0.055, 0.01, "Pane", sides=14, rot=(90, 0, 0))
    _done(w, name)


def radio(name):
    w = _w(555)
    w.box((0, 0, 0.15), (0.55, 0.15, 0.3), "Ink", chamfer=0.02)
    for x in (-0.15, 0.15):
        w.cylinder((x, -0.08, 0.14), 0.08, 0.01, "Pane", sides=14, rot=(90, 0, 0))
    w.bar((0.2, 0, 0.3), (0.38, 0, 0.75), (0.01, 0.01), "Ink")
    w.bar((-0.2, 0, 0.3), (-0.2, 0, 0.34), (0.08, 0.02), "Ink")
    _done(w, name)


def gas_mask(name):
    w = _w(556)
    w.lathe([(0.0, 0.0), (0.03, 0.1), (0.15, 0.13), (0.27, 0.1), (0.32, 0.0)], "Ink", sides=14, rot=(0, 90, 0),
            pos=(0, 0, 0.13))
    for x in (-0.07, 0.08):
        w.cylinder((x, -0.12, 0.17), 0.035, 0.02, "Pane", sides=12, rot=(90, 0, 0))
    w.tube([(0.0, -0.08, 0.06), (0.1, -0.12, 0.02), (0.25, -0.1, 0.02), (0.38, -0.05, 0.04)], 0.025, "Ink", sides=6,
           smooth=3)
    w.cylinder((0.43, -0.05, 0.06), 0.06, 0.12, "Ink", sides=10, rot=(0, 90, 0))
    _done(w, name)


def barrel(name):
    """An oil drum with a radiation trefoil."""
    w = _w(557)
    w.cylinder((0, 0, 0.45), 0.3, 0.9, "Ink", sides=18)
    for z in (0.3, 0.6):
        w.cylinder((0, 0, z), 0.31, 0.03, "Ink", sides=18)
    _trefoil(w, (0, -0.31, 0.45), 0.13)
    _done(w, name)


def _trefoil(w, c, r):
    cx, cy, cz = c
    w.cylinder((cx, cy - 0.01, cz), r * 0.18, 0.02, "Pane", sides=10, rot=(90, 0, 0))
    for k in range(3):
        a0 = math.radians(90 + k * 120 - 30)
        pts = [(0.0, 0.0)]
        for i in range(7):
            a = a0 + math.radians(60) * i / 6
            pts.append((r * math.cos(a), r * math.sin(a)))
        inner = [(r * 0.3 * math.cos(a0 + math.radians(60) * i / 6), r * 0.3 * math.sin(a0 + math.radians(60) * i / 6))
                 for i in range(6, -1, -1)]
        outline = [p for p in pts[1:]] + inner
        vs = w.prism([(x, z) for x, z in outline], -0.01, 0.01, "Pane")
        for v in vs:
            v.co = Vector((cx + v.co.y, cy - 0.015 + v.co.x, cz + v.co.z))


def rad_sign(name):
    w = _w(558)
    w.bar((0, 0, 0), (0, 0, 1.6), (0.05, 0.05), "Ink")
    w.box((0, 0, 1.8), (0.7, 0.04, 0.6), "Ink")
    _trefoil(w, (0, -0.03, 1.8), 0.2)
    _done(w, name)


def fridge(name):
    w = _w(559)
    w.box((0, 0, 0.75), (0.62, 0.6, 1.5), "Ink", chamfer=0.08)
    w.box((0.26, -0.31, 0.95), (0.03, 0.03, 0.3), "Pane")
    w.box((0, -0.31, 1.25), (0.5, 0.01, 0.015), "Pane")
    _done(w, name)


def doll(name):
    """A child's doll left sitting on the ground."""
    w = _w(560)
    w.lathe([(0.0, 0.11), (0.12, 0.1), (0.22, 0.06), (0.26, 0.0)], "Ink", sides=10)
    w.lathe([(0.24, 0.0), (0.27, 0.07), (0.36, 0.075), (0.42, 0.0)], "Ink", sides=10)
    for s in (-1, 1):
        w.bar((s * 0.08, -0.05, 0.03), (s * 0.12, -0.25, 0.03), (0.04, 0.04), "Ink")
        w.bar((s * 0.1, 0, 0.2), (s * 0.2, -0.05, 0.08), (0.03, 0.03), "Ink")
    _done(w, name)


def build_all(g):
    global G
    G = g
    reactor("reactor")
    cooling_tower("cooling_tower")
    pylon("pylon")
    panel_block("block_9a", 601, 9, 3)
    panel_block("block_9b", 602, 9, 2, slogan="СЛАВА ТРУДУ")
    panel_block("block_5", 603, 5, 3)
    panel_block("block_16", 604, 16, 2, slogan="МИР")
    hotel("hotel_soviet")
    ferris_frame("ferris_frame")
    ferris_wheel("ferris_wheel")
    ferris_cabin("ferris_cabin")
    shopfront("shop_gastronom", "ГАСТРОНОМ", 611)
    shopfront("shop_produkty", "ПРОДУКТЫ", 612, 11.0)
    shopfront("shop_apteka", "АПТЕКА", 613, 9.0)
    shopfront("shop_kino", "КИНО", 614, 12.0)
    kiosk("kiosk")
    bus_stop("bus_stop")
    phone_box("phone_box")
    street_lamp("street_lamp")
    concrete_fence("concrete_fence")
    barbed_fence("barbed_fence")
    watchtower("watchtower")
    monument("monument")
    lada("lada")
    bus("bus")
    helicopter("helicopter")
    kvass_tank("kvass_tank")
    crt_computer("crt_computer")
    crt_tv("crt_tv")
    typewriter("typewriter")
    rotary_phone("rotary_phone")
    radio("radio")
    gas_mask("gas_mask")
    barrel("barrel")
    rad_sign("rad_sign")
    fridge("fridge")
    doll("doll")
