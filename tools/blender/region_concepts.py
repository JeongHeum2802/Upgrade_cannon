# 두 번째 지역 컨셉 후보 렌더 (Blender 5.x)
# 실행: blender --background --factory-startup --python tools/blender/region_concepts.py -- <출력 폴더>
# build_assets.py 의 도우미(part, bevel, rockify ...)를 그대로 가져와 후보마다 작은 디오라마를 찍습니다.

import os
import sys
import math
import random
import bpy
from mathutils import Vector

_src = open(os.path.join(os.path.dirname(__file__), "build_assets.py"), encoding="utf-8").read()
exec(compile(_src.split("\nICONS = ")[0], "build_assets.py", "exec"))
CONCEPT_OUT = OUT


def place(fn, loc, s=1.0, rz=0.0):
    before = set(bpy.context.scene.objects)
    fn()
    new = [o for o in bpy.context.scene.objects if o not in before]
    bpy.ops.object.empty_add(location=(0, 0, 0))
    e = bpy.context.active_object
    for o in new:
        o.parent = e
    e.location = loc
    e.scale = (s, s, s)
    e.rotation_euler = (0, 0, math.radians(rz))


# =====================================================================
# A. 독버섯 늪
# =====================================================================

def mushling_parts():
    part("cyl", (0, 0, 0.42), (0.52, 0.52, 0.42), "#efe2c4", seg=14, smooth=True, jitter=0.0)
    part("cyl", (0, 0, 0.86), (0.82, 0.82, 0.04), "#d9c6a0", seg=16, jitter=0.0)
    part("sphere", (0, 0, 0.9), (1.0, 1.0, 0.62), "#b8407c", seg=18, rings=10, smooth=True, jitter=0.0)
    for (x, y, z, r) in [(-0.4, -0.55, 1.15, 0.13), (0.35, -0.5, 1.25, 0.11), (0.0, -0.2, 1.48, 0.12), (0.62, 0.1, 1.12, 0.1), (-0.6, 0.2, 1.2, 0.12)]:
        part("sphere", (x, y, z), (r, r, r * 0.6), "#ffe6f2", smooth=True, jitter=0.0)
    for sx in (-1, 1):
        part("sphere", (sx * 0.2, -0.48, 0.5), (0.08, 0.05, 0.12), "#15151c", smooth=True, jitter=0.0)
        part("sphere", (sx * 0.36, 0.0, 0.08), (0.18, 0.24, 0.09), "#d9c6a0", smooth=True, jitter=0.0)
    part("sphere", (0, -0.5, 0.34), (0.08, 0.04, 0.03), "#2a1a24", smooth=True, jitter=0.0)


def frog_parts(skin="#5aa84a", belly="#cfe39a", spot="#2f6b2a", eye="#ffd84a"):
    part("sphere", (0, 0.05, 0.55), (0.85, 0.95, 0.52), skin, seg=16, rings=10, smooth=True, jitter=0.0)
    part("sphere", (0, -0.35, 0.42), (0.62, 0.5, 0.34), belly, seg=14, rings=8, smooth=True, jitter=0.0)
    for (x, y) in [(-0.4, 0.4), (0.35, 0.25), (0.05, 0.6), (0.5, 0.65)]:
        part("sphere", (x, y, 0.98), (0.12, 0.12, 0.05), spot, smooth=True, jitter=0.0)
    for sx in (-1, 1):
        part("sphere", (sx * 0.38, -0.42, 1.02), (0.22, 0.22, 0.22), skin, smooth=True, jitter=0.0)
        part("sphere", (sx * 0.42, -0.58, 1.06), (0.12, 0.08, 0.13), eye, smooth=True, jitter=0.0)
        part("sphere", (sx * 0.43, -0.64, 1.06), (0.05, 0.03, 0.09), "#121212", smooth=True, jitter=0.0)
        part("sphere", (sx * 0.82, 0.35, 0.3), (0.28, 0.5, 0.22), skin, smooth=True, jitter=0.0)
        part("sphere", (sx * 0.85, -0.12, 0.06), (0.22, 0.3, 0.05), skin, smooth=True, jitter=0.0)
        part("sphere", (sx * 0.45, -0.75, 0.1), (0.14, 0.18, 0.06), skin, smooth=True, jitter=0.0)
    part("cube", (0, -0.86, 0.62), (0.36, 0.02, 0.02), "#2a1a1a")


def turtle_parts():
    part("sphere", (0, 0.1, 0.55), (1.0, 1.1, 0.62), "#5d6b3a", seg=12, rings=7, jitter=0.08)
    part("cyl", (0, 0.1, 0.32), (1.06, 1.16, 0.08), "#3f4a28", seg=14)
    for i in range(6):
        a = i * math.tau / 6
        part("ico", (math.cos(a) * 0.55, 0.1 + math.sin(a) * 0.6, 0.95), (0.22, 0.22, 0.09), "#7fa04a", subdiv=1)
    part("cyl", (0.3, 0.3, 1.25), (0.05, 0.05, 0.12), "#efe2c4", seg=6)
    part("sphere", (0.3, 0.3, 1.38), (0.17, 0.17, 0.09), "#e06a3a", smooth=True, jitter=0.0)
    part("cyl", (-0.25, 0.5, 1.2), (0.04, 0.04, 0.1), "#efe2c4", seg=6)
    part("sphere", (-0.25, 0.5, 1.31), (0.12, 0.12, 0.07), "#b8407c", smooth=True, jitter=0.0)
    part("sphere", (0, -1.05, 0.5), (0.32, 0.38, 0.3), "#8a9a5a", smooth=True, jitter=0.0)
    for sx in (-1, 1):
        part("sphere", (sx * 0.14, -1.33, 0.6), (0.06, 0.04, 0.06), "#ffe36a", glow=True, jitter=0.0)
        for y in (-0.6, 0.8):
            part("cyl", (sx * 0.78, y, 0.18), (0.22, 0.22, 0.18), "#8a9a5a", seg=8)


def puffball_parts(color="#c8b276", spot="#8cff5a"):
    part("sphere", (0, 0, 0.75), (0.85, 0.85, 0.72), color, seg=16, rings=10, smooth=True, jitter=0.0)
    for i in range(9):
        a = i * math.tau / 9
        z = 0.6 + (i % 3) * 0.25
        part("sphere", (math.cos(a) * 0.74, math.sin(a) * 0.74, z), (0.1, 0.1, 0.1), spot, glow=True, smooth=True, jitter=0.0)
    part("cone", (0, 0, 1.55), (0.18, 0.18, 0.14), color, seg=8, depth=2.0)
    part("ico", (0, 0, 1.7), (0.12, 0.12, 0.12), spot, glow=True)
    for sx in (-1, 1):
        part("cube", (sx * 0.24, -0.8, 0.85), (0.12, 0.02, 0.04), "#1a1a12", rot=(0, sx * 20, 0))
        part("sphere", (sx * 0.22, -0.8, 0.74), (0.07, 0.03, 0.06), "#ffef7a", glow=True, smooth=True, jitter=0.0)
        part("cyl", (sx * 0.4, 0, 0.1), (0.13, 0.13, 0.1), "#9a8656", seg=8)


def mother_parts():
    part("cyl", (0, 0, 1.0), (0.75, 0.75, 1.0), "#e9dcbf", seg=16, smooth=True, jitter=0.0)
    for i in range(5):
        a = i * math.tau / 5
        part("cone", (math.cos(a) * 0.8, math.sin(a) * 0.8, 0.25), (0.22, 0.22, 0.5), "#cdbb94", seg=6, depth=2.0, rot=(math.sin(a) * 50, -math.cos(a) * 50, 0))
    part("cyl", (0, 0, 2.05), (1.5, 1.5, 0.05), "#7a3fb0", seg=20, glow=True, jitter=0.0)
    part("sphere", (0, 0, 2.1), (1.8, 1.8, 1.0), "#5a2a8a", seg=20, rings=12, smooth=True, jitter=0.0)
    r = random.Random(3)
    for i in range(14):
        a = r.uniform(0, math.tau)
        d = r.uniform(0.3, 1.5)
        z = 2.1 + math.sqrt(max(0.0, 1 - (d / 1.8) ** 2)) * 1.0
        part("sphere", (math.cos(a) * d, math.sin(a) * d, z), (0.16, 0.16, 0.08), "#9dff6a", glow=True, smooth=True, jitter=0.0)
    for (x, y) in [(-0.8, 0.3), (0.7, 0.5), (0.1, -0.2)]:
        z = 2.1 + math.sqrt(max(0.0, 1 - ((x * x + y * y) ** 0.5 / 1.8) ** 2)) * 1.0
        part("cyl", (x, y, z + 0.15), (0.08, 0.08, 0.18), "#efe2c4", seg=6)
        part("sphere", (x, y, z + 0.35), (0.25, 0.25, 0.14), "#b8407c", smooth=True, jitter=0.0)
    for sx in (-1, 1):
        part("sphere", (sx * 0.3, -0.7, 1.35), (0.14, 0.06, 0.2), "#9dff6a", glow=True, smooth=True, jitter=0.0)
        part("cyl", (sx * 1.0, -0.4, 1.2), (0.12, 0.12, 0.6), "#cdbb94", seg=6, rot=(30, sx * 40, 0))
    part("sphere", (0, -0.72, 0.85), (0.3, 0.06, 0.12), "#2a1424", smooth=True, jitter=0.0)


def toad_king_parts():
    frog_parts("#6b4a8a", "#d8c0e8", "#3f2a5a", "#ff9a3a")
    for (x, y) in [(-0.5, 0.0), (0.45, -0.1), (-0.2, 0.3), (0.3, 0.45)]:
        part("ico", (x, y, 1.0), (0.09, 0.09, 0.07), "#9dff6a", glow=True)
    part("cyl", (0, 0.05, 1.12), (0.05, 0.05, 0.12), "#efe2c4", seg=6)
    part("sphere", (0, 0.05, 1.28), (0.32, 0.32, 0.16), "#e0402f", smooth=True, jitter=0.0)


def giant_mushroom():
    part("cyl", (0, 0, 1.2), (0.28, 0.28, 1.2), "#e9dcbf", seg=10, smooth=True, jitter=0.0)
    part("cyl", (0, 0, 2.38), (1.25, 1.25, 0.04), "#9dff6a", seg=16, glow=True, jitter=0.0)
    part("sphere", (0, 0, 2.4), (1.4, 1.4, 0.75), "#6b2f9a", seg=16, rings=8, smooth=True, jitter=0.0)
    for i in range(6):
        a = i * math.tau / 6
        part("sphere", (math.cos(a) * 0.8, math.sin(a) * 0.8, 2.85), (0.14, 0.14, 0.06), "#f2e6ff", smooth=True, jitter=0.0)


def dead_tree():
    part("cyl", (0, 0, 1.4), (0.2, 0.2, 1.4), "#3e3328", seg=7)
    for (a, z, l) in [(30, 2.0, 0.8), (160, 1.6, 0.7), (260, 2.4, 0.6)]:
        part("cyl", (math.cos(math.radians(a)) * l * 0.5, math.sin(math.radians(a)) * l * 0.5, z), (0.07, 0.07, l * 0.55), "#3e3328", seg=5,
             rot=(-math.sin(math.radians(a)) * 55, math.cos(math.radians(a)) * 55, 0))


def reeds():
    r = random.Random(4)
    for i in range(5):
        x, y = r.uniform(-0.3, 0.3), r.uniform(-0.3, 0.3)
        h = r.uniform(0.6, 1.0)
        part("cyl", (x, y, h / 2), (0.02, 0.02, h / 2), "#6c8a3a", seg=4, jitter=0.0)
        part("cyl", (x, y, h), (0.05, 0.05, 0.12), "#6a4528", seg=6, jitter=0.0)


# B. 모래 유적: 몬스터와 소품은 build_assets.py 에 있습니다 (선택된 컨셉).


# =====================================================================
# C. 얼음 설원
# =====================================================================

def snowball_parts():
    part("sphere", (0, 0, 0.8), (0.85, 0.85, 0.8), "#f4f8ff", seg=16, rings=10, smooth=True, jitter=0.0)
    for sx in (-1, 1):
        part("sphere", (sx * 0.25, -0.75, 1.0), (0.08, 0.05, 0.08), "#1a1a22", smooth=True, jitter=0.0)
        part("cyl", (sx * 0.95, 0, 1.0), (0.03, 0.03, 0.35), "#6a4a30", seg=4, rot=(0, sx * 60, 0))
    part("cone", (0, -0.95, 0.85), (0.08, 0.08, 0.22), "#ff8a2a", seg=6, depth=2.0, rot=(90, 0, 0))
    for i in range(5):
        part("sphere", ((i - 2) * 0.1, -0.78, 0.62 - abs(i - 2) * -0.03), (0.035, 0.03, 0.035), "#1a1a22", smooth=True, jitter=0.0)
    part("cyl", (0, 0, 1.55), (0.5, 0.5, 0.04), "#3a6ad8", seg=12)
    part("sphere", (0, 0, 1.6), (0.4, 0.4, 0.25), "#3a6ad8", smooth=True, jitter=0.0)
    part("sphere", (0, 0, 1.9), (0.12, 0.12, 0.12), "#ffffff", smooth=True, jitter=0.0)


def wolf_parts():
    fur, dark = "#b8c8dc", "#7a8ca8"
    bevel(part("cube", (0, 0.2, 0.75), (0.38, 0.75, 0.32), fur), 0.12)
    bevel(part("cube", (0, -0.7, 1.0), (0.3, 0.32, 0.28), fur), 0.1)
    bevel(part("cube", (0, -1.05, 0.92), (0.16, 0.2, 0.14), dark), 0.05)
    for sx in (-1, 1):
        part("cone", (sx * 0.17, -0.65, 1.38), (0.1, 0.08, 0.16), fur, seg=4, depth=2.0)
        part("cube", (sx * 0.14, -1.0, 1.08), (0.06, 0.02, 0.03), "#6effff", glow=True)
        for y in (-0.3, 0.7):
            bevel(part("cube", (sx * 0.24, y, 0.32), (0.1, 0.1, 0.32), dark), 0.03)
    part("cone", (0, 1.1, 1.0), (0.15, 0.15, 0.4), fur, seg=6, depth=2.0, rot=(-60, 0, 0))
    for i in range(4):
        part("cone", (0, -0.2 + i * 0.3, 1.1), (0.07, 0.07, 0.14), "#e8f4ff", seg=4, depth=2.0, glow=True)


def mammoth_parts():
    fur, dark = "#7a5236", "#5a3a24"
    part("sphere", (0, 0.15, 1.0), (0.95, 1.1, 0.8), fur, seg=12, rings=8, jitter=0.08)
    part("sphere", (0, -0.85, 1.25), (0.55, 0.5, 0.5), fur, seg=12, rings=8, jitter=0.06)
    part("cyl", (0, -1.3, 0.75), (0.12, 0.12, 0.45), dark, seg=6, rot=(15, 0, 0))
    for sx in (-1, 1):
        part("cone", (sx * 0.32, -1.3, 0.85), (0.08, 0.08, 0.5), "#f4ecd8", seg=6, depth=2.0, rot=(-130, sx * 10, 0))
        part("sphere", (sx * 0.55, -0.7, 1.35), (0.06, 0.32, 0.38), dark, smooth=True, jitter=0.0)
        part("sphere", (sx * 0.2, -1.28, 1.42), (0.06, 0.04, 0.05), "#1a1010", smooth=True, jitter=0.0)
        for y in (-0.4, 0.7):
            part("cyl", (sx * 0.5, y, 0.28), (0.22, 0.22, 0.28), dark, seg=8)
    part("sphere", (0, 0.2, 1.75), (0.7, 0.85, 0.12), "#f4f8ff", smooth=True, jitter=0.0)


def wisp_parts():
    part("ico", (0, 0, 0.9), (0.55, 0.55, 0.6), "#8ae8ff", subdiv=1, glow=True)
    for i in range(8):
        a = i * math.tau / 8
        part("cone", (math.cos(a) * 0.55, math.sin(a) * 0.55, 0.9 + (i % 2) * 0.3 - 0.15), (0.12, 0.12, 0.35), "#d8f8ff", seg=4, depth=2.0,
             rot=(-math.sin(a) * 90, math.cos(a) * 90, 0))
    part("cone", (0, 0, 1.55), (0.15, 0.15, 0.35), "#d8f8ff", seg=4, depth=2.0)
    for sx in (-1, 1):
        part("sphere", (sx * 0.18, -0.52, 1.0), (0.08, 0.04, 0.1), "#0a2a4a", smooth=True, jitter=0.0)


def big_snowman_parts():
    part("sphere", (0, 0, 0.85), (1.0, 1.0, 0.85), "#f4f8ff", seg=16, rings=10, smooth=True, jitter=0.0)
    part("sphere", (0, 0, 2.0), (0.72, 0.72, 0.62), "#f4f8ff", seg=16, rings=10, smooth=True, jitter=0.0)
    part("sphere", (0, 0, 2.9), (0.52, 0.52, 0.48), "#f4f8ff", seg=16, rings=10, smooth=True, jitter=0.0)
    part("cyl", (0, 0, 3.32), (0.62, 0.62, 0.04), "#202028", seg=14)
    part("cyl", (0, 0, 3.65), (0.38, 0.38, 0.32), "#202028", seg=14)
    part("cyl", (0, 0, 3.4), (0.39, 0.39, 0.06), "#d83a3a", seg=14)
    part("torus", (0, 0, 2.5), (0.6, 0.6, 0.6), "#d83a3a", seg=14, r2=0.12)
    for sx in (-1, 1):
        part("sphere", (sx * 0.18, -0.46, 3.0), (0.08, 0.04, 0.08), "#3ac8ff", glow=True, smooth=True, jitter=0.0)
        part("cyl", (sx * 1.1, 0, 2.2), (0.05, 0.05, 0.6), "#6a4a30", seg=4, rot=(0, sx * 55, 0))
    part("cone", (0, -0.62, 2.88), (0.1, 0.1, 0.3), "#ff8a2a", seg=6, depth=2.0, rot=(90, 0, 0))
    for z in (0.9, 1.6, 2.0):
        part("sphere", (0, -0.95 if z < 1 else -0.7, z), (0.07, 0.04, 0.07), "#202028", smooth=True, jitter=0.0)


def yeti_parts():
    fur, face = "#eef4fb", "#7ab0d8"
    part("sphere", (0, 0.05, 1.3), (1.0, 0.8, 1.05), fur, seg=12, rings=8, jitter=0.07)
    for sx in (-1, 1):
        part("cyl", (sx * 0.45, 0.05, 0.3), (0.3, 0.3, 0.32), fur, seg=8, jitter=0.07)
        part("sphere", (sx * 1.1, -0.2, 1.4), (0.35, 0.35, 0.6), fur, seg=10, rings=6, jitter=0.07)
        part("sphere", (sx * 1.2, -0.35, 0.65), (0.35, 0.35, 0.32), face, seg=10, rings=6)
        part("cone", (sx * 0.55, 0.0, 2.55), (0.12, 0.12, 0.3), "#3ac8ff", seg=5, depth=2.0, glow=True, rot=(0, sx * 25, 0))
    part("sphere", (0, -0.55, 2.05), (0.5, 0.25, 0.42), face, seg=12, rings=8, smooth=True, jitter=0.0)
    for sx in (-1, 1):
        part("sphere", (sx * 0.2, -0.78, 2.18), (0.08, 0.04, 0.06), "#ffffff", glow=True, smooth=True, jitter=0.0)
    part("cube", (0, -0.8, 1.9), (0.22, 0.02, 0.06), "#1a2a4a")
    for tx in (-0.15, 0.15):
        part("cone", (tx, -0.82, 1.84), (0.04, 0.02, 0.08), "#ffffff", seg=4, depth=2.0, rot=(180, 0, 0))


def snowy_pine():
    part("cyl", (0, 0, 0.4), (0.13, 0.13, 0.4), "#5a3e2a", seg=6)
    for i, (z, r, h) in enumerate([(1.2, 1.0, 0.85), (2.0, 0.78, 0.75), (2.7, 0.55, 0.65), (3.3, 0.32, 0.5)]):
        part("cone", (0, 0, z), (r, r, h), "#2f5a4a", seg=8, depth=2.0, jitter=0.06)
        part("cone", (0, 0, z + h * 0.45), (r * 0.6, r * 0.6, h * 0.55), "#f2f6fc", seg=8, depth=2.0, jitter=0.02)


def ice_spike():
    for (x, y, h, rx, ry) in [(0, 0, 1.6, 0, 0), (0.4, 0.2, 1.0, 15, 20), (-0.35, 0.1, 1.2, -10, -20), (0.1, -0.35, 0.7, 25, 0)]:
        part("cone", (x, y, h), (0.3, 0.3, h), "#7ad8ff", seg=5, depth=2.0, glow=True, rot=(rx, ry, 0), jitter=0.0)


def dune():
    part("sphere", (0, 0, 0), (2.4, 1.6, 0.6), "#e3c488", seg=14, rings=8, smooth=True, jitter=0.0)


def drift():
    part("sphere", (0, 0, 0), (1.8, 1.2, 0.45), "#ffffff", seg=14, rings=8, smooth=True, jitter=0.0)


# =====================================================================
# 디오라마
# =====================================================================

CONCEPTS = {
    "A_swamp": {
        "ground": "#34452c", "ground2": "#455a34", "sky": (0.24, 0.16, 0.36), "sun": (1.0, 0.72, 0.55), "sun_e": 3.0,
        "water": "#2a4a5a",
        "props": [(giant_mushroom, 1.3), (dead_tree, 1.0), (reeds, 1.0), (giant_mushroom, 0.8)],
        "lineup": [(mushling_parts, 0.8), (frog_parts, 0.8), (turtle_parts, 1.0), (puffball_parts, 0.8)],
        "mid": (toad_king_parts, 1.6), "boss": (mother_parts, 1.5),
    },
    "B_desert": {
        "ground": "#d6b274", "ground2": "#e3c488", "sky": (0.55, 0.72, 0.95), "sun": (1.0, 0.9, 0.7), "sun_e": 4.5,
        "props": [(build_cactus_parts, 1.0), (ruin_pillar_parts, 1.2), (dune, 1.0), (build_cactus_parts, 0.8)],
        "lineup": [(cactling_parts, 0.8), (scorpion_parts, 0.8), (scarab_parts, 1.0), (powder_jar_parts, 0.8)],
        "mid": (giant_scorpion_parts, 1.5), "boss": (sand_worm_parts, 1.3),
    },
    "C_snow": {
        "ground": "#dde8f2", "ground2": "#eef4fa", "sky": (0.62, 0.74, 0.9), "sun": (0.9, 0.95, 1.0), "sun_e": 3.2,
        "props": [(snowy_pine, 1.1), (ice_spike, 1.0), (drift, 1.0), (snowy_pine, 0.8)],
        "lineup": [(snowball_parts, 0.8), (wolf_parts, 0.8), (mammoth_parts, 1.0), (wisp_parts, 0.8)],
        "mid": (big_snowman_parts, 1.3), "boss": (yeti_parts, 1.6),
    },
}


def render_concept(key, c):
    reset()
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    part("cyl", (0, 2, -0.05), (30, 30, 0.05), c["ground"], seg=48, jitter=0.0)
    part("cyl", (0, -1, 0.0), (7, 4.5, 0.03), c["ground2"], seg=32, jitter=0.0)
    if "water" in c:
        part("cyl", (-7.5, 3, 0.02), (2.6, 1.6, 0.02), c["water"], seg=24, jitter=0.0)
    r = random.Random(11)
    spots = [(-9, 6), (-5.5, 8), (-1, 10), (4, 9), (8, 7), (10.5, 3), (-11, 2), (6.5, 11), (1.5, 12.5), (-8, 11)]
    for i, (x, y) in enumerate(spots):
        fn, s = c["props"][i % len(c["props"])]
        place(fn, (x, y, 0), s * r.uniform(0.85, 1.15), r.uniform(0, 360))
    # 일반 몬스터 4종 (앞줄), 중간 보스(왼쪽 뒤), 지역 보스(오른쪽 뒤)
    for i, (fn, s) in enumerate(c["lineup"]):
        place(fn, (-4.2 + i * 2.8, -2.6, 0), s * 1.0, 0)
    place(c["mid"][0], (-3.5, 2.6, 0), c["mid"][1], 15)
    place(c["boss"][0], (3.2, 3.0, 0), c["boss"][1], -15)

    scene = bpy.context.scene
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "BLENDER_WORKBENCH"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            continue
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.image_settings.file_format = "PNG"
    try:
        scene.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (*c["sky"], 1.0)
    bg.inputs[1].default_value = 1.0
    scene.world = world
    bpy.ops.object.camera_add()
    cam = bpy.context.active_object
    cam.data.lens = 32
    cam.location = (0, -15.5, 9.5)
    cam.rotation_euler = (Vector((0, 2.5, 0.8)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    bpy.ops.object.light_add(type="SUN", location=(0, 0, 10))
    sun = bpy.context.active_object
    sun.data.energy = c["sun_e"]
    sun.data.color = c["sun"]
    sun.rotation_euler = (math.radians(50), 0, math.radians(-30))
    path = os.path.join(CONCEPT_OUT, "concept_" + key + ".png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("rendered", path)


only = [a for a in sys.argv[sys.argv.index("--") + 2:]] if "--" in sys.argv else []
for k, c in CONCEPTS.items():
    if not only or k in only:
        render_concept(k, c)
print("DONE")
