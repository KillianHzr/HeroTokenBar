"""The guild's citadel, built from nothing: terraces inside their ramparts, eight buildings, a light for each.

blender -b --factory-startup -P citadel.py -- OUT.exr [--size W H] [--samples N] [--tiers forge=2,library=0,...]

Everything is grey on purpose. Each building lights the stone with its own group of lights, kept apart in the picture, and
paint.py turns light into color afterwards, the way the game's painted places do.
"""
import math
import random
import sys

import bpy
from mathutils import Matrix, Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = ARGS[0]


def option(name, count=1, default=None):
    if name not in ARGS:
        return default
    i = ARGS.index(name)
    return ARGS[i + 1:i + 1 + count]


WIDTH, HEIGHT = (int(v) for v in option("--size", 2, ["440", "720"]))
SAMPLES = int(option("--samples", 1, ["48"])[0])
BUILDINGS = ["summon", "library", "maps", "chapel", "reliquary", "forge", "infirmary", "vault"]
TIERS = {name: 3 for name in BUILDINGS}
for pair in (option("--tiers", 1, [""])[0]).split(","):
    if "=" in pair:
        key, value = pair.split("=")
        for name in BUILDINGS if key == "all" else [key]:
            TIERS[name] = int(value)
random.seed(11)

# ------------------------------------------------------------------ clay

buckets = {}
stack = [Matrix.Identity(4)]
owner = "base"


class at:
    """Work in a place of one's own: at(x, y, z, turn)."""

    def __init__(self, x=0, y=0, z=0, turn=0, size=1):
        self.matrix = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Scale(size, 4)

    def __enter__(self):
        stack.append(stack[-1] @ self.matrix)

    def __exit__(self, *_):
        stack.pop()


def add(points, faces, stuff):
    verts, polys = buckets.setdefault((owner, stuff), ([], []))
    start = len(verts)
    verts.extend(stack[-1] @ Vector(p) for p in points)
    polys.extend([start + i for i in face] for face in faces)


def loft(rings, stuff="stone", closed=True):
    """Rings of points, one above the other, skinned and capped."""
    n = len(rings[0])
    points = [p for ring in rings for p in ring]
    faces = [[r * n + i, r * n + (i + 1) % n, (r + 1) * n + (i + 1) % n, (r + 1) * n + i] for r in range(len(rings) - 1) for i in range(n)]
    if closed:
        faces += [list(range(n))[::-1], [(len(rings) - 1) * n + i for i in range(n)]]
    add(points, faces, stuff)


def box(x, y, z, w, d, h, stuff="stone", taper=1.0, lean=(0, 0)):
    def ring(level, s):
        return [(x + a * w / 2 * s + lean[0] * level, y + b * d / 2 * s + lean[1] * level, z + h * level) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    loft([ring(0, 1), ring(1, taper)], stuff)


def turned(x, y, z, profile, n=28, stuff="stone", phase=0.0):
    """A profile of (radius, height) turned on the wheel."""
    loft([[(x + r * math.cos(phase + i * math.tau / n), y + r * math.sin(phase + i * math.tau / n), z + h) for i in range(n)] for r, h in profile], stuff)


def dome(x, y, z, r, h, stuff="roof", bands=3, n=28, finial=True):
    """A cupola in bands, each a little smaller than the one it sits on."""
    profile = []
    for b in range(bands):
        a0, a1 = b / bands * math.pi / 2, (b + 1) / bands * math.pi / 2
        for k in range(4):
            a = a0 + (a1 - a0) * k / 3 * 0.94
            profile.append((r * math.cos(a) * (1 - 0.05 * b) + 0.001, h * math.sin(a)))
        profile.append((r * math.cos(a0 + (a1 - a0) * 0.94) * (1 - 0.05 * b) * 0.93 + 0.001, h * math.sin(a0 + (a1 - a0) * 0.97)))
    turned(x, y, z, profile, n, stuff)
    if finial:
        turned(x, y, z + h * 0.97, [(r * 0.16, 0), (r * 0.16, h * 0.16), (r * 0.09, h * 0.2), (r * 0.11, h * 0.3), (0.01, h * 0.62)], 12, "trim")


def arch(w, h, seg=9):
    r = w / 2
    return [(-r, 0)] + [(-r * math.cos(i * math.pi / seg), h - r + r * math.sin(i * math.pi / seg)) for i in range(seg + 1)] + [(r, 0)]


def window(x, y, z, w, h, turn=0, glow="glow", frame=0.12, deep=0.1):
    """An arched opening full of light, in its molding, facing -y before the turn."""
    with at(x, y, z, turn):
        shape = arch(w, h)
        add([(a, -0.02, b) for a, b in shape], [list(range(len(shape)))], glow)
        outer = arch(w + frame * 2, h + frame)
        n = len(shape)
        points = [(a, -deep, b) for a, b in shape] + [(a, -deep, b) for a, b in outer] + [(a, 0.05, b) for a, b in shape] + [(a, 0.05, b) for a, b in outer]
        faces = []
        for i in range(n - 1):
            faces += [[i, i + 1, n + i + 1, n + i], [n + i, n + i + 1, 3 * n + i + 1, 3 * n + i], [i + 1, i, 2 * n + i, 2 * n + i + 1]]
        add(points, faces, "trim")


def slit(x, y, z, w, h, turn=0, glow="glow"):
    with at(x, y, z, turn):
        box(0, -0.02, 0, w, 0.06, h, glow)


def lamp(x, y, z, power, size=0.25, group=None):
    """Light without a body: what a window throws on the stone before it."""
    data = bpy.data.lights.new("lamp", "POINT")
    data.energy, data.shadow_soft_size = power, size
    body = bpy.data.objects.new("lamp", data)
    body.location = stack[-1] @ Vector((x, y, z))
    body.lightgroup = group or owner
    bpy.context.scene.collection.objects.link(body)


def crenels(x0, y0, x1, y1, z, size=0.34, gap=0.36, deep=0.3, high=0.42, stuff="stone"):
    length = math.hypot(x1 - x0, y1 - y0)
    count = max(1, int(length / (size + gap)))
    turn = math.degrees(math.atan2(y1 - y0, x1 - x0))
    for i in range(count):
        t = (i + 0.5) / count
        with at(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, z, turn):
            box(0, 0, 0, size, deep, high, stuff, 0.92)


def stairs(x, y, z, w, d, h, steps, stuff="stone"):
    """Going up along +y."""
    for i in range(steps):
        box(x, y + d * (i + 0.5) / steps + d * (1 - (i + 0.5) / steps) / 2, z + h * i / steps, w, d * (1 - i / steps), h / steps + 0.002, stuff)


def monolith(x, y, z, w, d, h, turn=0, line=True, taper=0.62):
    """A slender tapered tower with a line of light running down it."""
    with at(x, y, z, turn):
        box(0, 0, 0, w, d, h, "stone", taper)
        box(0, 0, h, w * taper * 1.08, d * taper * 1.08, h * 0.02, "trim")
        box(0, 0, h * 1.02, w * taper * 0.8, d * taper * 0.8, h * 0.035, "stone")
        if line:
            def face(level):
                return -d / 2 * (1 - (1 - taper) * level) - 0.03
            a, b, c = 0.93, 0.6, 0.5
            for lo, hi, x0, x1 in ((b, a, w * 0.1, w * 0.1), (c, b, -w * 0.12, w * 0.1), (0.2, c, -w * 0.12, -w * 0.12)):
                t = w * 0.028
                add([(x0 - t, face(lo), h * lo), (x0 + t, face(lo), h * lo), (x1 + t, face(hi), h * hi), (x1 - t, face(hi), h * hi)], [[0, 1, 2, 3]], "line")


def cord(a, b, sag=0.6, r=0.035, stuff="dark", steps=12):
    a, b = Vector(a), Vector(b)
    side = (b - a).cross(Vector((0, 0, 1))).normalized() * r
    up = Vector((0, 0, r))
    rings = []
    for i in range(steps + 1):
        t = i / steps
        p = a.lerp(b, t) - Vector((0, 0, sag * 4 * t * (1 - t)))
        rings.append([tuple(p + side), tuple(p + up), tuple(p - side), tuple(p - up)])
    loft(rings, stuff)


def awning(points, stuff="cloth"):
    """A sail stretched between four corners, hanging in the middle."""
    a, b, c, d = (Vector(p) for p in points)
    n = 6
    grid = []
    for i in range(n + 1):
        for j in range(n + 1):
            u, v = i / n, j / n
            p = a.lerp(b, u).lerp(d.lerp(c, u), v)
            p.z -= 0.5 * 16 * u * (1 - u) * v * (1 - v) * 0.5
            grid.append(tuple(p))
    add(grid, [[i * (n + 1) + j, (i + 1) * (n + 1) + j, (i + 1) * (n + 1) + j + 1, i * (n + 1) + j + 1] for i in range(n) for j in range(n)], stuff)


def tree(x, y, z, h, spread=0.9, leaves=46):
    turned(x, y, z, [(h * 0.05, 0), (h * 0.032, h * 0.3), (h * 0.02, h * 0.75)], 7, "dark")
    for _ in range(leaves):
        a, u = random.random() * math.tau, random.random()
        r = spread * (0.35 + 0.65 * random.random()) * math.sin(math.pi * (0.12 + 0.82 * u))
        with at(x + r * math.cos(a), y + r * math.sin(a), z + h * (0.38 + 0.66 * u), random.random() * 360, 0.16 + 0.2 * random.random()):
            add([(-1, 0, -0.35), (0, -0.9, 0), (1, 0, 0.3), (0, 0.8, 0.5)], [[0, 1, 2, 3]], "leaf")


def house(x, y, z, w, d, h, turn=0, lights=2):
    """One of the many: a block, a smaller block, a few small windows."""
    with at(x, y, z, turn):
        box(0, 0, 0, w, d, h, "stone", 0.94)
        box(0, 0, h, w * 1.04, d * 1.04, 0.1, "trim")
        if random.random() < 0.7:
            box(w * 0.12, d * 0.1, h + 0.1, w * 0.55, d * 0.6, h * 0.4, "stone", 0.9)
        for _ in range(lights):
            a = (random.random() - 0.5) * w * 0.7
            slit(a, -d / 2 + 0.0, h * (0.25 + 0.5 * random.random()), 0.1 + 0.08 * random.random(), 0.16 + 0.14 * random.random())


# ------------------------------------------------------------------ the citadel

def turret(x, y, z, r, h, cap=True, lit=True):
    """A round tower of the ramparts."""
    turned(x, y, z, [(r * 1.18, 0), (r, h * 0.16), (r * 0.92, h * 0.78), (r * 1.2, h * 0.84), (r * 1.2, h * 0.92)], 26)
    turned(x, y, z + h * 0.84, [(r * 1.26, 0), (r * 1.26, 0.12)], 26, "trim")
    if cap:
        turned(x, y, z + h * 0.92, [(r * 0.86, 0), (r * 0.8, h * 0.12)], 20)
        dome(x, y, z + h * 1.04, r * 0.98, r * 0.95, "roof", 3, 24)
        if lit:
            for a in range(-70, 71, 35):
                slit(x + r * 0.84 * math.sin(math.radians(a)), y - r * 0.84 * math.cos(math.radians(a)), z + h * 0.94, 0.14, h * 0.08, a)
    if lit:
        for k, a in enumerate((-30, 25, -5)):
            slit(x + r * 0.97 * math.sin(math.radians(a)), y - r * 0.97 * math.cos(math.radians(a)), z + h * (0.3 + 0.16 * k), 0.1, 0.42, a)


def rampart(x0, y0, x1, y1, z, h, thick=1.1):
    """A wall seen from inside: battered, ribbed, with its walk on top."""
    length, turn = math.hypot(x1 - x0, y1 - y0), math.degrees(math.atan2(y1 - y0, x1 - x0))
    with at(x0, y0, z, turn):
        box(length / 2, 0, 0, length, thick * 1.25, h, "stone", 0.94)
        box(length / 2, 0, h, length, thick * 1.35, 0.16, "trim")
        for side in (-1, 1):
            for i in range(int(length / 1.7) + 1):
                box(0.3 + i * 1.7, side * thick * 0.66, 0, 0.36, 0.5, h * 0.92, "stone", 0.7)
            crenels(0, side * thick * 0.52, length, side * thick * 0.52, h + 0.16)


def terrace(y0, y1, z, half, front=True, arches=True):
    box(0, (y0 + y1) / 2, 0 if z > 0 else -0.6, half * 2, y1 - y0, z if z > 0 else 0.6, "floor")
    if z > 0:
        box(0, y0 - 0.06, z - 0.22, half * 2, 0.3, 0.22, "trim")


def citadel():
    global owner
    owner = "base"
    # the ground and the three levels
    box(0, 4, -0.7, 24, 14, 0.7, "floor")
    box(0, 13.4, 0, 22, 7.2, 3.2, "floor")
    box(0, 20.4, 0, 19, 7.4, 7.0, "floor")
    box(0, 26.6, 0, 13, 6.4, 10.6, "floor")
    for y, z, half in ((9.8, 3.2, 11), (16.7, 7.0, 9.5), (23.4, 10.6, 6.5)):
        box(0, y - 0.05, z - 0.02, half * 2, 0.34, 0.2, "trim")
        crenels(-half, y + 0.1, -2.3, y + 0.1, z + 0.18, 0.12, 0.3, 0.12, 0.5)
        crenels(2.3, y + 0.1, half, y + 0.1, z + 0.18, 0.12, 0.3, 0.12, 0.5)
        box(-(half + 2.3) / 2, y + 0.1, z + 0.66, half - 2.3, 0.16, 0.08, "trim")
        box((half + 2.3) / 2, y + 0.1, z + 0.66, half - 2.3, 0.16, 0.08, "trim")
    # lit arcades in the faces of the levels
    for y, z0, high, spans in ((9.78, 0.15, 2.3, (3.9, 10.2)), (16.68, 3.35, 2.9, (2.9, 8.9)), (23.38, 7.15, 2.6, (2.6, 6.0))):
        for side in (-1, 1):
            x = spans[0]
            while x < spans[1]:
                window(side * x, y, z0, 0.62, high * 0.78, 0, "glow", 0.11)
                box(side * (x + 0.5), y - 0.12, z0, 0.2, 0.26, high, "stone", 0.85)
                x += 1.0
    # stairs: two arms around the vault, then straight up to the keep
    for side in (-1, 1):
        with at(side * 2.95, 6.6, 0):
            stairs(0, 0, 0, 1.15, 3.3, 3.2, 11)
            box(side * 0.68, 1.65, 0, 0.22, 3.5, 3.4, "stone", 0.96)
    stairs(0, 13.4, 3.2, 3.2, 3.4, 3.8, 13)
    stairs(0, 20.3, 7.0, 2.9, 3.2, 3.6, 12)
    for side in (-1, 1):
        for y, z in ((13.3, 3.2), (20.2, 7.0)):
            box(side * 1.9, y, z, 0.5, 0.5, 1.5, "stone", 0.8)
            turned(side * 1.9, y, z + 1.5, [(0.1, 0), (0.3, 0.16), (0.34, 0.3)], 14, "trim")
            turned(side * 1.9, y, z + 1.72, [(0.24, 0), (0.2, 0.22), (0.02, 0.6)], 10, "glow")
            lamp(side * 1.9, y - 0.3, z + 2.3, 26)
    # the great round of the courtyard
    turned(0, 4.2, 0, [(3.5, 0), (3.5, 0.1), (3.3, 0.14)], 60, "stone")
    for r in (3.06, 2.2, 1.0):
        turned(0, 4.2, 0.13, [(r, 0), (r, 0.02)], 60, "trim")
        turned(0, 4.2, 0.14, [(r - 0.09, 0), (r - 0.09, 0.02)], 60, "floor")
    for i in range(12):
        a = i * math.tau / 12
        with at(0, 4.2, 0.165, math.degrees(a)):
            add([(1.06, -0.035, 0), (2.1, -0.2, 0), (2.16, 0, 0), (2.1, 0.2, 0), (1.06, 0.035, 0)], [[0, 1, 2, 3, 4]], "line" if i % 3 == 0 else "trim")
    # ramparts climbing with the levels, and their towers
    for side in (-1, 1):
        rampart(side * 11.2, -1.5, side * 11.6, 9.6, -0.6, 5.2)
        rampart(side * 11.4, 9.6, side * 10.6, 16.6, 2.6, 5.4)
        rampart(side * 10.2, 16.6, side * 8.0, 24.0, 6.4, 5.4)
        turret(side * 11.5, 9.8, -0.5, 1.5, 11.2)
        turret(side * 10.5, 16.9, 2.6, 1.35, 12.4)
        turret(side * 7.7, 24.4, 6.4, 1.3, 13.0)
    rampart(-7.6, 29.6, 7.6, 29.6, 8.0, 7.0)
    # the small town between the great houses
    spots = []
    for side in (-1, 1):
        for y, z, xs in ((8.9, 0, (9.4, 8.2)), (6.9, 0, (10.1,)), (15.6, 3.2, (9.7, 8.4, 3.4)), (12.2, 3.2, (9.9,)), (22.6, 7.0, (8.0, 3.2)), (19.0, 7.0, (8.7,))):
            for x in xs:
                spots.append((side * x, y, z))
    for x, y, z in spots:
        house(x, y, z, 1.1 + random.random() * 0.8, 1.0 + random.random() * 0.5, 1.1 + random.random() * 1.5, (random.random() - 0.5) * 24, 3)
    for side in (-1, 1):
        for x, y, z in ((9.2, 7.6, 0), (4.1, 8.6, 0), (9.0, 14.6, 3.2), (3.6, 12.0, 3.2), (7.9, 21.6, 7.0), (3.4, 19.2, 7.0), (9.6, 2.2, 0), (4.6, 1.2, 0)):
            turned(side * x, y, z, [(0.05, 0), (0.04, 1.3)], 6, "dark")
            turned(side * x, y, z + 1.3, [(0.02, 0), (0.15, 0.12), (0.13, 0.32), (0.02, 0.42)], 8, "glow")
            lamp(side * x, y - 0.35, z + 1.35, 60, 0.2)
    # monoliths behind it all
    for x, y, w, h, t in ((-4.9, 28.0, 1.9, 13.5, 14), (5.2, 28.4, 1.7, 10.6, -16), (-9.2, 33, 2.4, 14, 10), (9.8, 34, 2.6, 18, -12), (-13.5, 38, 2.8, 12, 4), (3.2, 36, 2.2, 15, 8)):
        monolith(x, y, 8.0, w, w * 0.8, h, t)
    # in front: the gate's own wall, in the shade, between us and the town
    box(0, -4.4, -14.2, 30, 1.9, 14.0, "dark", 0.99)
    for side in (-1, 1):
        box(side * 2.5, -5.3, -14, 1.1, 1.2, 14.6, "dark", 0.97)
        box(side * 2.5, -5.3, 0.6, 1.4, 1.5, 0.3, "dark")
        turned(side * 2.5, -5.6, 0.9, [(0.14, 0), (0.34, 0.2), (0.38, 0.36)], 12, "dark")
        turned(side * 2.5, -5.6, 1.16, [(0.27, 0), (0.22, 0.3), (0.02, 0.85)], 10, "glow")
        lamp(side * 2.5, -6.5, 1.0, 90)
        lamp(side * 2.5, -3.9, 1.8, 60)
    window(0, -5.4, -6.6, 3.2, 5.2, 0, "glow", 0.3, 0.4)
    for k in range(6):
        box(-1.35 + 0.54 * k, -5.55, -6.6, 0.1, 0.1, 4.9, "dark")
    for k in range(4):
        box(0, -5.56, -6.0 + 1.15 * k, 3.1, 0.1, 0.1, "dark")
    lamp(0, -7.6, -4.4, 160)
    box(0, -4.4, -0.2, 30, 2.2, 0.2, "dark")
    crenels(-15, -5.1, 15, -5.1, 0, 0.62, 0.5, 0.5, 0.72, "dark")
    for side in (-1, 1):
        turned(side * 9.6, -4.6, -14, [(2.6, 0), (2.1, 14.2), (2.6, 14.9), (2.6, 15.7)], 30, "dark")
        slit(side * 9.6 - side * 0.7, -6.72, -2.6, 0.16, 0.9)
        slit(side * 9.6 - side * 1.1, -6.6, -5.6, 0.16, 0.9)
        for i in range(16):
            a = i * math.tau / 16
            with at(side * 9.6 + 2.35 * math.cos(a), -4.6 + 2.35 * math.sin(a), 1.7, math.degrees(a) + 90):
                box(0, 0, 0, 0.55, 0.4, 0.7, "dark", 0.94)
        turned(side * 9.6, -4.6, 1.7, [(0.16, 0), (0.07, 4.6)], 8, "dark")
        awning([(side * 9.6, -4.6, 6.2), (side * 9.6, -4.6, 4.6), (side * 7.0, -4.2, 4.9), (side * 7.4, -4.2, 5.9)], "dark")
    for a, b, s in (((-9.6, -4.6, 6.1), (-7.7, 9.6, 9.6), 1.0), ((9.6, -4.6, 6.1), (8.0, 9.6, 8.8), 1.1), ((-11.5, 9.6, 10.6), (-6.2, 19, 13.2), 0.9), ((11.5, 9.6, 10.6), (6.3, 19, 12.0), 0.9)):
        cord(a, b, s)


# ------------------------------------------------------------------ the eight

def ruin(w, d):
    """Before anything stands: an outline of stones, a heap, a post."""
    for i in range(14):
        a = i * math.tau / 14
        box(w / 2 * math.cos(a) * (0.9 + 0.2 * random.random()), d / 2 * math.sin(a), 0, 0.3 + 0.35 * random.random(), 0.3, 0.16 + 0.42 * random.random() ** 2, "stone", 0.86)
    for _ in range(5):
        with at((random.random() - 0.5) * w * 0.6, (random.random() - 0.5) * d * 0.5, 0, random.random() * 90):
            box(0, 0, 0, 0.42, 0.34, 0.26, "stone", 0.9)


def summon(t):
    if t == 0:
        return ruin(4.6, 3.6)
    k = {1: 0.62, 2: 0.82, 3: 1.0}[t]
    h = 9.4 * k
    n, phase = 8, math.pi / 8
    turned(0, 0, 0, [(3.5, 0), (3.2, 0.9), (2.9, 1.0), (2.45, h * 0.55), (2.7, h * 0.58), (2.7, h * 0.63), (2.2, h * 0.64), (1.95, h)], n, "stone", phase)
    for z, r in ((1.0, 3.0), (h * 0.58, 2.78), (h * 0.97, 2.06)):
        turned(0, 0, z, [(r, 0), (r, 0.16)], n, "trim", phase)
    window(0, -2.78, 0.2, 1.5, 2.5, 0, "glow", 0.2, 0.3)
    for i, a in enumerate((-45, 0, 45)):
        x, y = 2.36 * math.sin(math.radians(a)), -2.36 * math.cos(math.radians(a))
        window(x, y, h * 0.36, 0.46, h * 0.15, a)
        window(x * 0.86, y * 0.86, h * 0.7, 0.4, h * 0.2, a)
    # the bowl, its petals, the flame
    turned(0, 0, h, [(1.9, 0), (2.5, 0.5 * k), (3.3, 1.25 * k), (3.5, 1.5 * k), (3.2, 1.5 * k), (2.3, 0.75 * k), (0.2, 0.7 * k)], 32, "trim")
    if t > 1:
        for i in range(8):
            with at(0, 0, h + 0.5, i * 45 + 22.5):
                add([(2.5, -0.34, 0), (2.5, 0.34, 0), (3.9, 0.26, 1.5 * k), (4.0, 0, 2.5 * k), (3.9, -0.26, 1.5 * k), (2.75, -0.3, -0.1), (2.75, 0.3, -0.1)], [[0, 1, 2, 3, 4], [5, 4, 3, 2, 6]], "stone")
    f = {1: 0.55, 2: 0.8, 3: 1.15}[t]
    # tongues of fire: each a body that thins and sways, tall in the middle, short and leaning at the sides
    for dx, dy, high, wide, lean, sway in ((0.0, 0.1, 5.6, 1.15, 0.25, 0.5), (-0.85, 0.0, 3.9, 0.8, -0.5, -0.45), (0.9, 0.05, 4.3, 0.78, 0.55, 0.4), (-1.55, -0.1, 2.3, 0.55, -0.75, 0.3),
                                           (1.6, -0.1, 2.6, 0.5, 0.8, -0.3), (0.35, -0.55, 3.0, 0.7, -0.15, -0.5), (-0.4, -0.6, 2.4, 0.62, 0.1, 0.45)):
        rings = []
        for j in range(18):
            u = j / 17
            r = f * wide * (math.sin(math.pi * min(1, 0.22 + u * 0.78)) ** 1.5 * (1 - u) ** 0.35 + 0.015)
            ox = dx * f + lean * f * u * u + sway * f * math.sin(u * math.pi * 1.7) * u
            rings.append([(ox + r * math.cos(i * math.tau / 14), dy * f + r * 0.7 * math.sin(i * math.tau / 14), h + 0.55 + f * high * u) for i in range(14)])
        loft(rings, "flame")
    # sparks that left it
    for k in range(9):
        with at((random.random() - 0.4) * 3.4 * f, 0, h + f * (3.4 + 3.6 * random.random()), random.random() * 90, 0.07 + 0.09 * random.random()):
            add([(0, 0, -1.8), (1, 0, 0), (0, 1, 0), (-1, 0, 0), (0, -1, 0), (0, 0, 1.8)], [[0, 2, 1], [0, 3, 2], [0, 4, 3], [0, 1, 4], [5, 1, 2], [5, 2, 3], [5, 3, 4], [5, 4, 1]], "flame")
    lamp(0, -2.2, h + 2.2 * f + 0.8, 4200 * f, 1.2)
    lamp(0, -5.4, h * 0.45, 760 * f, 0.9)
    if t == 3:
        for side in (-1, 1):
            monolith(side * 3.9, 1.4, 0, 1.25, 1.0, 8.6, side * -12)
            monolith(side * 4.0, -1.6, 0, 0.8, 0.7, 4.2, side * 8)


def library(t):
    if t == 0:
        return ruin(3.6, 3.2)
    floors, r = t, 1.85
    z = 0
    turned(0, 0, 0, [(r * 1.3, 0), (r * 1.22, 0.5), (r * 1.06, 0.62)], 32)
    z = 0.6
    for f in range(floors):
        rr, h = r * (1 - 0.12 * f), 2.5 - 0.15 * f
        turned(0, 0, z, [(rr, 0), (rr * 0.97, h), (rr * 1.12, h + 0.16), (rr * 1.12, h + 0.34)], 32)
        turned(0, 0, z + h + 0.12, [(rr * 1.17, 0), (rr * 1.17, 0.1)], 32, "trim")
        for a in range(-75, 76, 25):
            x, y = rr * math.sin(math.radians(a)), -rr * math.cos(math.radians(a))
            window(x * 0.995, y * 0.995, z + 0.35, 0.42 * (1 - 0.1 * f), h * 0.72, a, "glow", 0.08, 0.12)
        lamp(0, -rr - 1.6, z + h * 0.5, 320)
        z += h + 0.34
    rr = r * (1 - 0.12 * floors)
    turned(0, 0, z, [(rr, 0), (rr, 0.4)], 28)
    dome(0, 0, z + 0.4, rr * 1.12, rr * 1.2, "roof", 4)
    if t > 1:
        with at(-2.3, 0.5, 0):
            turned(0, 0, 0, [(1.1, 0), (1.0, 2.3), (1.14, 2.4), (1.14, 2.6)], 24)
            dome(0, 0, 2.6, 1.06, 0.95, "roof", 3, 24)
            for a in (-40, 0, 40):
                window(1.02 * math.sin(math.radians(a)), -1.02 * math.cos(math.radians(a)), 0.5, 0.34, 1.35, a, "glow", 0.07)
    if t > 2:
        with at(2.1, 0.9, 0):
            turned(0, 0, 0, [(0.8, 0), (0.72, 4.4), (0.86, 4.5), (0.86, 4.7)], 20)
            dome(0, 0, 4.7, 0.8, 0.8, "roof", 3, 20)
            for k in range(3):
                slit(0, -0.76, 0.8 + 1.2 * k, 0.16, 0.6)


def maps(t):
    if t == 0:
        return ruin(3.8, 3.2)
    r, h = {1: (1.55, 1.6), 2: (1.9, 2.4), 3: (2.15, 3.1)}[t]
    turned(0, 0, 0, [(r * 1.28, 0), (r * 1.22, 0.4), (r * 1.04, 0.5)], 36)
    turned(0, 0, 0.5, [(r, 0), (r * 0.98, h), (r * 1.16, h + 0.15), (r * 1.16, h + 0.4)], 36)
    turned(0, 0, 0.5 + h + 0.16, [(r * 1.2, 0), (r * 1.2, 0.12)], 36, "trim")
    for a in range(-80, 81, 20):
        window(r * 0.995 * math.sin(math.radians(a)), -r * 0.995 * math.cos(math.radians(a)), 0.75, 0.36, h * 0.78, a, "glow", 0.08)
    z = 0.9 + h
    # an open dome: two shells and the light between them
    n, m = 22, 9
    for a0, a1 in ((math.radians(-72), math.radians(112)), (math.radians(128), math.radians(268))):
        grid = [(r * 1.06 * math.cos(a0 + (a1 - a0) * i / n) * math.cos(j / m * 1.45), r * 1.06 * math.sin(a0 + (a1 - a0) * i / n) * math.cos(j / m * 1.45), z + r * 1.06 * math.sin(j / m * 1.45)) for i in range(n + 1) for j in range(m + 1)]
        add(grid, [[i * (m + 1) + j, (i + 1) * (m + 1) + j, (i + 1) * (m + 1) + j + 1, i * (m + 1) + j + 1] for i in range(n) for j in range(m)], "roof")
    turned(0, 0, z, [(r * 0.96, 0), (r * 0.62, r * 0.72), (0.01, r * 0.96)], 24, "glow")
    tube = {1: 1.5, 2: 2.2, 3: 2.9}[t]
    a, b = Vector((0.1, 0.1, z + r * 0.35)), Vector((-0.75 * tube * 0.72, -tube * 0.62, z + r * 0.4 + tube * 0.86))
    for lo, hi, w in ((0, 0.5, 0.36), (0.46, 0.84, 0.28), (0.8, 1.0, 0.38)):
        p, q = a.lerp(b, lo), a.lerp(b, hi)
        axis = (q - p).normalized()
        u = axis.orthogonal().normalized()
        v = axis.cross(u)
        loft([[tuple(c + (u * math.cos(i * math.tau / 16) + v * math.sin(i * math.tau / 16)) * w * r / 2.1) for i in range(16)] for c in (p, q)], "trim")
    lamp(0, -r - 1.7, h * 0.6, 380)
    lamp(-0.9, -r * 1.5, z + r * 1.3, 260)
    if t > 1:
        for tilt, rad in ((20, 1.3), (70, 1.16)) if t == 2 else ((20, 1.62), (72, 1.46), (118, 1.3)):
            ring = []
            c = Vector((0.2, 0.2, z + r * 1.06 + rad * r * 0.62))
            for i in range(41):
                g = i * math.tau / 40
                p = Vector((rad * r * 0.52 * math.cos(g), 0, rad * r * 0.52 * math.sin(g)))
                p = Matrix.Rotation(math.radians(tilt), 3, "Z") @ Matrix.Rotation(math.radians(tilt * 0.7), 3, "X") @ p
                o = p.normalized() * 0.055
                ring.append([tuple(c + p + o), tuple(c + p + Vector((0, 0.05, 0))), tuple(c + p - o), tuple(c + p - Vector((0, 0.05, 0)))])
            loft(ring, "trim")
        turned(0.2, 0.2, z + r * 1.06 + r * 0.62 * 1.46, [(0.01, -0.26), (0.24, 0), (0.01, 0.26)], 14, "glow")


def chapel(t):
    if t == 0:
        return ruin(3.2, 3.6)
    w, d, h = {1: (2.1, 3.0, 2.0), 2: (2.6, 3.8, 2.7), 3: (2.9, 4.2, 3.4)}[t]
    box(0, 0.2, 0, w * 1.12, d * 1.06, 0.35, "stone")
    roof = h + w * 0.82
    front = -d / 2 + 0.2
    shape = [(-w / 2, 0.35), (w / 2, 0.35), (w / 2, h), (0, roof), (-w / 2, h)]
    n = len(shape)
    add([(x, front, z) for x, z in shape] + [(x, front + d, z) for x, z in shape], [list(range(n)), [n + i for i in range(n)][::-1]] + [[(i + 1) % n, i, n + i, n + (i + 1) % n] for i in range(n)], "stone")
    for side in (-1, 1):
        add([(0, front - 0.16, roof + 0.14), (side * (w / 2 + 0.22), front - 0.16, h - 0.12), (side * (w / 2 + 0.22), front + d + 0.1, h - 0.12), (0, front + d + 0.1, roof + 0.14)], [[0, 1, 2, 3]], "roof")
        add([(0, front - 0.18, roof + 0.16), (side * (w / 2 + 0.24), front - 0.18, h - 0.1), (side * (w / 2 + 0.24), front - 0.18, h - 0.32), (0, front - 0.18, roof - 0.1)], [[0, 1, 2, 3]], "trim")
        for k in range(t + 1):
            box(side * (w / 2 + 0.12), front + 0.5 + k * (d - 0.8) / max(1, t), 0.3, 0.34, 0.34, h * 0.9, "stone", 0.7)
    r = w * 0.31
    with at(0, front - 0.04, h * 0.92):
        disc = [(r * math.cos(i * math.tau / 36), 0, r * math.sin(i * math.tau / 36)) for i in range(36)]
        add(disc, [list(range(36))], "glow")
        for i in range(12):
            g = i * math.tau / 12
            p, q = (r * 0.3 * math.cos(g), r * 0.3 * math.sin(g)), (r * math.cos(g), r * math.sin(g))
            nx, nz = -math.sin(g) * 0.028, math.cos(g) * 0.028
            add([(p[0] - nx, -0.05, p[1] - nz), (q[0] - nx, -0.05, q[1] - nz), (q[0] + nx, -0.05, q[1] + nz), (p[0] + nx, -0.05, p[1] + nz)], [[0, 1, 2, 3]], "dark")
        for a, b in ((r * 1.18, r), (r * 0.36, r * 0.27), (r * 0.7, r * 0.64)):
            ring = [(a * math.cos(i * math.tau / 36), -0.1, a * math.sin(i * math.tau / 36)) for i in range(36)] + [(b * math.cos(i * math.tau / 36), -0.1, b * math.sin(i * math.tau / 36)) for i in range(36)]
            add(ring, [[i, (i + 1) % 36, 36 + (i + 1) % 36, 36 + i] for i in range(36)], "trim")
    window(0, front, 0.36, w * 0.28, h * 0.42, 0, "glow", 0.14, 0.22)
    lamp(0, front - 1.9, h * 0.8, 430)
    if t > 1:
        for side in (-1, 1):
            window(side * w * 0.34, front, 0.9, 0.2, h * 0.42, 0, "glow", 0.07)
    bell = {1: 0, 2: 4.6, 3: 6.6}[t]
    if bell:
        with at(w / 2 + 0.75, front + 0.9, 0):
            box(0, 0, 0, 1.3, 1.3, bell, "stone", 0.86)
            box(0, 0, bell, 1.36, 1.36, 0.16, "trim")
            for a in (0, 90, -90):
                with at(0, 0, bell * 0.72, a):
                    window(0, -0.6, 0, 0.42, bell * 0.2, 0, "glow", 0.08)
            loft([[(a * 0.66, b * 0.66, bell + 0.16) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [(a * 0.02, b * 0.02, bell + 0.16 + bell * 0.42) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]], "roof")


def reliquary(t):
    if t == 0:
        return ruin(3.6, 3.2)
    r = {1: 1.5, 2: 1.85, 3: 2.15}[t]
    for k in range(3):
        turned(0, 0, 0.22 * k, [(r * (1.32 - 0.12 * k), 0), (r * (1.32 - 0.12 * k), 0.22)], 40, "stone" if k < 2 else "trim")
    h = {1: 1.5, 2: 2.6, 3: 3.5}[t]
    count = 8
    if t > 1:
        for i in range(count):
            a = (i + 0.5) * math.tau / count
            x, y = r * 0.94 * math.cos(a), r * 0.94 * math.sin(a)
            turned(x, y, 0.66, [(0.2, 0), (0.14, 0.16), (0.12, h - 0.2), (0.22, h)], 12)
        rings = []
        for rr, z in ((r * 1.1, 0), (r * 1.14, 0.3), (r * 0.8, 0.3), (r * 0.8, 0)):
            rings.append([(rr * math.cos(i * math.tau / 40), rr * math.sin(i * math.tau / 40), 0.66 + h + z) for i in range(40)])
        loft(rings + rings[:1], "trim", closed=False)
        if t > 2:
            for i in range(count):
                with at(0, 0, 0.96 + h, (i + 0.5) * 360 / count):
                    add([(r * 0.98, -0.12, 0), (r * 1.08, 0, 0), (r * 0.98, 0.12, 0), (r * 1.2, 0, 1.15)], [[0, 1, 3], [1, 2, 3], [2, 0, 3]], "stone")
    s, z = {1: (0.42, 1.7), 2: (0.6, 2.5), 3: (0.8, 3.1)}[t]
    six = [(s * math.cos(i * math.tau / 6), s * math.sin(i * math.tau / 6)) for i in range(6)]
    add([(0, 0, z - s * 1.9)] + [(x, y, z - s * 0.25) for x, y in six] + [(x * 0.92, y * 0.92, z + s * 0.5) for x, y in six] + [(0, 0, z + s * 2.5)],
        [[0, 1 + (i + 1) % 6, 1 + i] for i in range(6)] + [[1 + i, 1 + (i + 1) % 6, 7 + (i + 1) % 6, 7 + i] for i in range(6)] + [[7 + i, 7 + (i + 1) % 6, 13] for i in range(6)], "crystal")
    for i in range(3 + t):
        a = i * 2.4
        with at(s * 2.2 * math.cos(a), s * 1.6 * math.sin(a), z + s * (0.9 * math.sin(i * 1.9)), i * 40, 0.16 * s):
            add([(0, 0, -1.6), (1, 0, 0), (0, 1, 0), (-1, 0, 0), (0, -1, 0), (0, 0, 2)], [[0, 2, 1], [0, 3, 2], [0, 4, 3], [0, 1, 4], [5, 1, 2], [5, 2, 3], [5, 3, 4], [5, 4, 1]], "crystal")
    lamp(0, -s * 3.2, z, 560 * s)
    lamp(0, 0, 1.0, 90 * s)


def forge(t):
    if t == 0:
        return ruin(3.8, 3.0)
    w, d, h = {1: (2.6, 2.2, 1.7), 2: (3.4, 2.6, 2.3), 3: (3.9, 3.0, 2.9)}[t]
    box(0, 0.2, 0, w, d, h, "stone", 0.86)
    box(0, 0.2, h, w * 0.9, d * 0.9, 0.2, "trim")
    box(0, 0.3, h + 0.2, w * 0.62, d * 0.66, h * 0.42, "stone", 0.8)
    front = 0.2 - d / 2
    window(0, front - 0.02, 0, w * 0.42, h * 0.78, 0, "glow", 0.26, 0.34)
    for side in (-1, 1):
        box(side * w * 0.38, front + 0.05, 0, 0.5, 0.6, h * 0.95, "stone", 0.72)
        if t > 1:
            slit(side * w * 0.38, front - 0.24, h * 0.3, 0.12, h * 0.36)
    stacks = {1: [(0.6, 0.5, 1.6)], 2: [(-0.95, 0.5, 2.9), (0.95, 0.6, 2.1)], 3: [(-1.25, 0.6, 4.3), (0.05, 0.9, 3.2), (1.25, 0.5, 3.7)]}[t]
    for x, y, high in stacks:
        turned(x, y, h * 0.9, [(0.62, 0), (0.42, high * 0.8), (0.54, high * 0.86), (0.54, high), (0.4, high), (0.36, high - 0.3)], 18)
        turned(x, y, h * 0.9 + high * 0.84, [(0.58, 0), (0.58, 0.1)], 18, "trim")
        turned(x, y, h * 0.9 + high - 0.22, [(0.37, 0), (0.01, 0.02)], 14, "glow")
        lamp(x, y, h * 0.9 + high + 0.3, 30)
    # what runs out of it
    run = [(0, front - 0.1), (0.1, front - 0.9), (0.7, front - 1.5), (1.5, front - 1.7), (2.1, front - 2.2)][: 2 + t]
    for (x0, y0), (x1, y1) in zip(run, run[1:]):
        length, turn = math.hypot(x1 - x0, y1 - y0), math.degrees(math.atan2(y1 - y0, x1 - x0))
        with at(x0, y0, 0.01, turn):
            box(length / 2, 0, 0, length + 0.2, 0.62, 0.1, "stone")
            box(length / 2, 0, 0.06, length + 0.12, 0.34, 0.06, "lava")
    x, y = run[-1]
    turned(x, y, 0, [(0.85, 0), (0.8, 0.24), (0.62, 0.24), (0.58, 0.12)], 22, "stone")
    turned(x, y, 0.14, [(0.6, 0), (0.01, 0.02)], 22, "lava")
    lamp(0, front - 1.5, 1.2, 520)
    lamp(x, y - 0.2, 0.9, 150)
    if t > 1:
        awning([(-w / 2 - 1.3, front - 1.2, 2.0), (-w / 2 + 0.3, front - 1.3, 1.8), (-w / 2 + 0.3, front + 0.3, 2.6), (-w / 2 - 1.2, front + 0.5, 2.7)])
        for x, y in ((-w / 2 - 1.3, front - 1.2), (-w / 2 + 0.3, front - 1.3)):
            turned(x, y, 0, [(0.05, 0), (0.04, 2.1)], 6, "dark")


def infirmary(t):
    if t == 0:
        return ruin(3.6, 3.0)
    w, d = {1: (2.3, 2.0), 2: (3.0, 2.6), 3: (3.6, 3.0)}[t]
    r = w / 2
    box(0, 0.3, 0, w * 1.08, d * 1.06, 0.5, "stone", 0.98)
    ribs = 4 + t
    for k in range(ribs + 1):
        y = 0.3 - d / 2 + d * k / ribs
        ring_out = [(r * 1.04 * math.cos(i * math.pi / 14), y, 0.5 + r * 1.0 * math.sin(i * math.pi / 14)) for i in range(15)]
        ring_in = [(r * 0.96 * math.cos(i * math.pi / 14), y, 0.5 + r * 0.92 * math.sin(i * math.pi / 14)) for i in range(15)]
        back = [(x, yy + 0.1, z) for x, yy, z in ring_out] + [(x, yy + 0.1, z) for x, yy, z in ring_in]
        n = 15
        add(ring_out + ring_in + back, [[i, i + 1, n + i + 1, n + i] for i in range(14)] + [[i + 1, i, 2 * n + i, 2 * n + i + 1] for i in range(14)], "trim")
    shell = [(r * 0.97 * math.cos(i * math.pi / 14), 0.3 - d / 2 + d * j, 0.5 + r * 0.94 * math.sin(i * math.pi / 14)) for j in (0, 1) for i in range(15)]
    add(shell, [[i, i + 1, 16 + i, 15 + i] for i in range(14)] + [list(range(15))], "glass")
    for k in range(5):
        a = (k + 0.5) * math.pi / 5
        with at(0, 0.3 - d / 2 - 0.04, 0.5):
            x, z = r * 0.96 * math.cos(a), r * 0.92 * math.sin(a)
            add([(x * 0.02 - 0.03, 0, 0), (x * 0.02 + 0.03, 0, 0), (x + 0.03, 0, z), (x - 0.03, 0, z)], [[0, 1, 2, 3]], "trim")
    window(0, 0.3 - d / 2 - 0.06, 0.02, 0.6, 1.1, 0, "glow", 0.12, 0.2)
    px, py = -w * 0.2, -d / 2 - 1.5
    if t > 1:
        pr = 0.95 if t == 2 else 1.2
        turned(px, py, 0, [(pr * 1.2, 0), (pr * 1.16, 0.3), (pr, 0.3), (pr * 0.98, 0.16)], 34, "stone")
        turned(px, py, 0.2, [(pr, 0), (0.01, 0.01)], 30, "water")
        turned(px, py, 0.2, [(0.16, 0), (0.1, 0.7), (0.4, 0.86), (0.42, 0.95), (0.06, 0.95), (0.05, 1.25)], 16, "trim")
        lamp(px, py, 1.0, 130)
    lamp(0, -d / 2 - 1.5, 1.4, 330)
    tree(w * 0.72, -d / 2 + 0.2, 0, {1: 1.6, 2: 2.6, 3: 3.6}[t], 0.5 + 0.22 * t, 20 + 24 * t)
    if t == 3:
        tree(-w * 0.78, 0.4, 0, 2.7, 0.8, 60)


def vault(t):
    """A round door in the face of the first level."""
    r = {0: 1.25, 1: 1.35, 2: 1.6, 3: 1.82}[t]
    z = r + 0.22
    def ring(a, b, y, stuff):
        n = 44
        points = [(q * math.cos(i * math.tau / n), y, z + q * math.sin(i * math.tau / n)) for q in (a, b) for i in range(n)]
        back = [(q * math.cos(i * math.tau / n), y + 0.2, z + q * math.sin(i * math.tau / n)) for q in (a, b) for i in range(n)]
        add(points + back, [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)] + [[(i + 1) % n, i, 2 * n + i, 2 * n + (i + 1) % n] for i in range(n)] + [[n + i, n + (i + 1) % n, 3 * n + (i + 1) % n, 3 * n + i] for i in range(n)], stuff)
    def disc(q, y, stuff):
        add([(q * math.cos(i * math.tau / 44), y, z + q * math.sin(i * math.tau / 44)) for i in range(44)], [list(range(44))], stuff)
    ring(r * 1.24, r * 1.06, -0.26, "stone")
    if t == 0:
        return disc(r * 1.06, -0.05, "dark")
    ring(r * 1.08, r * 1.0, -0.32, "trim")
    disc(r * 1.02, -0.12, "glow")
    ring(r * 0.95, 0.001, -0.3, "stone")
    ring(r * 0.82, r * 0.74, -0.4, "trim")
    ring(r * 0.44, r * 0.36, -0.44, "trim")
    disc(r * 0.2, -0.5, "glow")
    for i in range(4 + 2 * t):
        with at(0, -0.42, z):
            g = i * math.tau / (4 + 2 * t) + 0.2
            for lo, hi, half, stuff in ((0.44, 0.76, 0.06, "trim"), (0.84, 0.92, 0.1, "glow")):
                c, s = math.cos(g), math.sin(g)
                add([(r * lo * c - half * s * r * 0.5, 0, r * lo * s + half * c * r * 0.5), (r * hi * c - half * s * r * 0.5, 0, r * hi * s + half * c * r * 0.5), (r * hi * c + half * s * r * 0.5, 0, r * hi * s - half * c * r * 0.5), (r * lo * c + half * s * r * 0.5, 0, r * lo * s - half * c * r * 0.5)], [[0, 1, 2, 3]], stuff)
    for side in (-1, 1):
        if t > 1:
            box(side * (r * 1.24 + 0.28), -0.2, 0, 0.42, 0.6, r * 2.35, "stone", 0.84)
            box(side * (r * 1.24 + 0.28), -0.2, r * 2.35, 0.46, 0.6, 0.12, "trim")
    for k in range(3):
        box(0, -0.8 - 0.3 * k, 0, r * 1.7 + 0.5 * k, 0.6, 0.3 - 0.1 * k, "stone")
    lamp(0, -2.4, z, 460 * r / 1.8)


PLACES = {
    "summon": (summon, 0, 26.3, 10.6, 0), "library": (library, -5.9, 19.9, 7.0, 8), "maps": (maps, 6.0, 19.9, 7.0, -8),
    "chapel": (chapel, -6.1, 13.1, 3.2, 9), "reliquary": (reliquary, 5.9, 12.6, 3.2, 0), "forge": (forge, -6.7, 4.8, 0, 14),
    "infirmary": (infirmary, 6.8, 5.2, 0, -12), "vault": (vault, 0, 9.72, 0, 0),
}


def build():
    global owner
    citadel()
    for name, (make, x, y, z, turn) in PLACES.items():
        owner = name
        random.seed(name)
        with at(x, y, z, turn):
            if TIERS[name] >= 0:
                make(TIERS[name])
    owner = "base"


# ------------------------------------------------------------------ stuff, light, camera

GREY = {"stone": 0.62, "floor": 0.5, "trim": 0.85, "roof": 0.4, "dark": 0.1, "cloth": 0.3, "leaf": 0.45}
# the size of their stones: length, height, joint, how much they differ
COURSES = {"stone": (1.0, 0.46, 0.018, 0.22), "floor": (1.3, 0.9, 0.022, 0.16), "roof": (0.4, 0.24, 0.02, 0.28), "dark": (1.4, 0.66, 0.026, 0.4)}
SHINE = {"glow": 5.0, "line": 9.0, "flame": 16.0, "lava": 9.0, "crystal": 8.0, "water": 2.6, "glass": 1.5}


def material(stuff):
    made = bpy.data.materials.new(stuff)
    made.use_nodes = True
    nodes, links = made.node_tree.nodes, made.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    if stuff in SHINE:
        shine = nodes.new("ShaderNodeEmission")
        shine.inputs["Strength"].default_value = SHINE[stuff]
        links.new(shine.outputs[0], out.inputs[0])
        return made
    skin = nodes.new("ShaderNodeBsdfDiffuse")
    grey = GREY[stuff]
    if stuff not in COURSES:
        skin.inputs["Color"].default_value = (grey, grey, grey, 1)
        links.new(skin.outputs[0], out.inputs[0])
        return made

    def math_(kind, *values):
        node = nodes.new("ShaderNodeMath")
        node.operation = kind
        for i, value in enumerate(values):
            if isinstance(value, (int, float)):
                node.inputs[i].default_value = value
            else:
                links.new(value, node.inputs[i])
        return node.outputs[0]

    # cut stones: courses along the height, joints along the wall, whichever way it faces; a pavement where it is flat
    where, split, face = nodes.new("ShaderNodeNewGeometry"), nodes.new("ShaderNodeSeparateXYZ"), nodes.new("ShaderNodeSeparateXYZ")
    links.new(where.outputs["Position"], split.inputs[0])
    links.new(where.outputs["True Normal"], face.inputs[0])
    flat = math_("GREATER_THAN", math_("ABSOLUTE", face.outputs["Z"]), 0.75)
    sideways = math_("GREATER_THAN", math_("ABSOLUTE", face.outputs["X"]), 0.75)
    along = math_("ADD", math_("MULTIPLY", split.outputs["X"], math_("SUBTRACT", 1, sideways)), math_("MULTIPLY", split.outputs["Y"], sideways))
    u = math_("ADD", math_("MULTIPLY", along, math_("SUBTRACT", 1, flat)), math_("MULTIPLY", split.outputs["X"], flat))
    v = math_("ADD", math_("MULTIPLY", split.outputs["Z"], math_("SUBTRACT", 1, flat)), math_("MULTIPLY", split.outputs["Y"], flat))
    joined, bricks = nodes.new("ShaderNodeCombineXYZ"), nodes.new("ShaderNodeTexBrick")
    links.new(u, joined.inputs[0])
    links.new(v, joined.inputs[1])
    links.new(joined.outputs[0], bricks.inputs["Vector"])
    long, high, joint, spread = COURSES[stuff]
    bricks.inputs["Scale"].default_value = 1
    bricks.inputs["Brick Width"].default_value, bricks.inputs["Row Height"].default_value = long, high
    bricks.inputs["Mortar Size"].default_value, bricks.inputs["Mortar Smooth"].default_value = joint, 0
    bricks.inputs["Bias"].default_value = -0.35
    for name, value in (("Color1", grey * (1 - spread * 0.3)), ("Color2", grey * (1 + spread)), ("Mortar", grey * 0.45)):
        bricks.inputs[name].default_value = (value, value, value, 1)
    links.new(bricks.outputs["Color"], skin.inputs["Color"])
    links.new(skin.outputs[0], out.inputs[0])
    return made


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene, layer = bpy.context.scene, bpy.context.view_layer
    for name in ["base", "moon"] + BUILDINGS:
        layer.lightgroups.add(name=name)
    build()
    stuffs = {}
    for (who, stuff), (verts, faces) in buckets.items():
        mesh = bpy.data.meshes.new(f"{who}.{stuff}")
        mesh.from_pydata([tuple(v) for v in verts], [], faces)
        mesh.validate()
        mesh.materials.append(stuffs.setdefault(stuff, material(stuff)))
        body = bpy.data.objects.new(mesh.name, mesh)
        scene.collection.objects.link(body)
        body.pass_index = 1 + BUILDINGS.index(who) if who in BUILDINGS else 0
        body.lightgroup = who
        if stuff in ("stone", "trim", "dark", "floor"):
            soft = body.modifiers.new("soft", "BEVEL")
            soft.width, soft.segments, soft.limit_method, soft.angle_limit = 0.035, 1, "ANGLE", math.radians(50)
    # the moon, high on the left; the sky, everywhere
    moon = bpy.data.objects.new("moon", bpy.data.lights.new("moon", "SUN"))
    moon.data.energy, moon.data.angle = 2.6, 0.03
    moon.rotation_euler = Vector((0.78, 0.34, -0.72)).to_track_quat("-Z", "Y").to_euler()
    moon.lightgroup = "moon"
    scene.collection.objects.link(moon)
    world = bpy.data.worlds.new("sky")
    scene.world = world
    world.use_nodes = True
    sky = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    sky.inputs[0].default_value, sky.inputs[1].default_value = (1, 1, 1, 1), 0.2
    world.lightgroup = "moon"
    eye = bpy.data.objects.new("eye", bpy.data.cameras.new("eye"))
    scene.collection.objects.link(eye)
    scene.camera = eye
    eye.data.sensor_fit, eye.data.angle = "HORIZONTAL", math.radians(23)
    eye.location = (0, -49, 31)
    target = Vector((0, 12.0, 6.4))
    eye.rotation_euler = (target - eye.location).to_track_quat("-Z", "Y").to_euler()
    eye.data.clip_end = 300
    scene.render.engine = "CYCLES"
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "METAL"
        prefs.get_devices()
        for device in prefs.devices:
            device.use = device.type == "METAL"
        scene.cycles.device = "GPU"
    except Exception as problem:
        print("no GPU:", problem)
    scene.cycles.samples, scene.cycles.use_denoising = SAMPLES, True
    scene.cycles.max_bounces, scene.cycles.diffuse_bounces = 4, 3
    scene.cycles.sample_clamp_indirect = 3
    scene.render.film_transparent = True
    scene.render.resolution_x, scene.render.resolution_y = WIDTH, HEIGHT
    layer.use_pass_z = layer.use_pass_normal = layer.use_pass_object_index = layer.use_pass_emit = layer.use_pass_diffuse_color = True
    picture = scene.render.image_settings
    try:
        picture.media_type = "MULTI_LAYER_IMAGE"
    except Exception:
        pass
    picture.file_format = "OPEN_EXR_MULTILAYER"
    picture.color_depth = "16"
    scene.render.filepath = OUT
    bpy.ops.render.render(write_still=True)


main()
