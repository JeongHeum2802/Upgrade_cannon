# Upgrade Cannon 에셋 생성 스크립트 (Blender 5.x)
# 실행: blender --background --factory-startup --python tools/blender/build_assets.py -- <출력 폴더>
#
# 규칙
# - 모델마다 본체 메시 하나 + 발광 메시(<이름>_glow) 하나로 내보냅니다. 재질은 "Body"와 "Glow" 두 개뿐입니다.
# - 색은 정점 색(COLOR_0, 선형)으로 들어갑니다. Godot 쪽에서 재질을 직접 붙입니다.
# - 몬스터: 바닥 반경 약 1, 바닥 y=0, 앞쪽 = Blender -Y (= Godot +Z). Godot에서 반경(m)만큼 스케일합니다.
# - 대포/환경: 실제 크기(m). 포탑과 포신은 +X 방향.

import bpy
import bmesh
import math
import random
import sys
import os
from mathutils import Vector

argv = sys.argv
OUT = argv[argv.index("--") + 1] if "--" in argv and not argv[argv.index("--") + 1].startswith("--") else os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models")
os.makedirs(OUT, exist_ok=True)


def srgb(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def reset():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)


def mat(name, glow=False):
    """정점 색(Col)을 Base Color로 쓰는 재질. glTF 내보내기가 정점 색을 재질별로 확실히 쓰게 합니다."""
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Col"
    nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    if glow:
        nt.links.new(vc.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 1.0
    return m


MAT_BODY = mat("Body")
MAT_GLOW = mat("Glow", glow=True)
RNG = random.Random(7)


def _finish(obj, color, glow, smooth, jitter):
    me = obj.data
    me.materials.clear()
    me.materials.append(MAT_GLOW if glow else MAT_BODY)
    attr = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    lin = srgb(color)
    for poly in me.polygons:
        f = 1.0 + RNG.uniform(-jitter, jitter)
        c = (min(lin[0] * f, 1.0), min(lin[1] * f, 1.0), min(lin[2] * f, 1.0), 1.0)
        for li in poly.loop_indices:
            attr.data[li].color = c
        poly.use_smooth = smooth
    return obj


def part(kind, loc=(0, 0, 0), scale=(1, 1, 1), color="#ffffff", rot=(0, 0, 0), glow=False,
         smooth=False, jitter=0.05, seg=12, rings=8, subdiv=1, depth=2.0, r1=1.0, r2=0.0):
    if kind == "cube":
        bpy.ops.mesh.primitive_cube_add(size=2.0)
    elif kind == "sphere":
        bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, radius=1.0)
    elif kind == "ico":
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=1.0)
    elif kind == "cyl":
        bpy.ops.mesh.primitive_cylinder_add(vertices=seg, radius=1.0, depth=depth)
    elif kind == "cone":
        bpy.ops.mesh.primitive_cone_add(vertices=seg, radius1=r1, radius2=r2, depth=depth)
    elif kind == "torus":
        bpy.ops.mesh.primitive_torus_add(major_segments=seg, minor_segments=6, major_radius=1.0, minor_radius=r2 or 0.2)
    obj = bpy.context.active_object
    obj.location = loc
    obj.scale = scale
    obj.rotation_euler = [math.radians(a) for a in rot]
    return _finish(obj, color, glow, smooth, jitter)


def rockify(obj, amount=0.15, seed=1):
    r = random.Random(seed)
    for v in obj.data.vertices:
        v.co += Vector((r.uniform(-amount, amount), r.uniform(-amount, amount), r.uniform(-amount, amount)))
    return obj


def star(loc, size, color, normal_axis="-Y", thick=0.02):
    """Y축을 향한 납작한 5각 별."""
    me = bpy.data.meshes.new("star")
    bm = bmesh.new()
    pts = []
    for i in range(10):
        a = math.pi / 2 + i * math.pi / 5
        rr = size if i % 2 == 0 else size * 0.42
        pts.append(bm.verts.new((math.cos(a) * rr, 0.0, math.sin(a) * rr)))
    face = bm.faces.new(pts)
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    for v in [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]:
        v.co.y += thick
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("star", me)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    return _finish(obj, color, False, False, 0.0)


def _join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = name
    obj.data.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    obj.data.color_attributes.active_color = obj.data.color_attributes["Col"]
    return obj


def export(name):
    # 발광 부품은 별도 메시로 둡니다. (한 메시에 재질 두 개면 내보내기에서 두 번째 재질의 정점 색이 흰색이 됨)
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    glow = [o for o in objs if o.data.materials[0] == MAT_GLOW]
    body = [o for o in objs if o not in glow]
    parts = [_join(body, name)]
    if glow:
        parts.append(_join(glow, name + "_glow"))
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    path = os.path.join(OUT, name + ".glb")
    kw = dict(filepath=path, use_selection=True, export_format="GLB", export_yup=True,
              export_apply=True, export_materials="EXPORT", export_animations=False)
    for extra in ({"export_vertex_color": "MATERIAL"}, {"export_colors": True}, {}):
        try:
            bpy.ops.export_scene.gltf(**kw, **extra)
            break
        except TypeError:
            continue
    print("exported", path, sum(len(o.data.vertices) for o in parts), "verts")
    reset()


def bevel(obj, width, segments=2):
    """스케일을 먼저 적용한 뒤 모서리를 둥글게 깎습니다."""
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    m = obj.modifiers.new("bevel", "BEVEL")
    m.width = width
    m.segments = segments
    m.limit_method = "NONE"
    bpy.ops.object.modifier_apply(modifier=m.name)
    return obj


def hang(pivot_loc, angle, builders):
    """바깥(+Y 로컬)을 향하도록 부품들을 pivot 기준으로 돌려 놓습니다."""
    objs = [b() for b in builders]
    bpy.ops.object.empty_add(location=pivot_loc)
    pivot = bpy.context.active_object
    for o in objs:
        o.parent = pivot
    pivot.rotation_euler = (0, 0, angle - math.pi / 2)
    bpy.context.view_layer.update()
    for o in objs:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    bpy.data.objects.remove(pivot)


# =====================================================================
# 몬스터 (바닥 반경 ~1, 앞 = -Y)
# =====================================================================

def slime_body(color, light, eye_y=-0.84):
    # 물방울 모양: 납작한 몸통 + 위로 솟은 꼭지
    part("sphere", (0, 0, 0.7), (1.0, 1.0, 0.74), color, smooth=True, seg=20, rings=12, jitter=0.0)
    part("sphere", (0, 0, 0.1), (1.05, 1.05, 0.16), color, smooth=True, seg=20, rings=6, jitter=0.0)
    part("cone", (0, 0.08, 1.48), (0.42, 0.42, 0.36), color, seg=16, depth=2.0, r1=1.0, r2=0.05, rot=(10, 0, 0), smooth=True, jitter=0.0)
    # 반투명한 느낌의 밝은 윗면과 하이라이트
    part("sphere", (0, 0.05, 1.02), (0.72, 0.72, 0.36), light, smooth=True, seg=16, rings=8, jitter=0.0)
    part("sphere", (-0.42, -0.42, 1.12), (0.2, 0.1, 0.13), "#f4fbff", smooth=True, jitter=0.0)
    part("sphere", (-0.18, -0.52, 1.28), (0.06, 0.04, 0.05), "#ffffff", smooth=True, jitter=0.0)
    # 눈과 입
    for sx in (-1, 1):
        part("sphere", (sx * 0.3, eye_y, 0.82), (0.11, 0.08, 0.17), "#15151c", smooth=True, jitter=0.0)
        part("sphere", (sx * 0.27, eye_y - 0.06, 0.9), (0.04, 0.03, 0.05), "#ffffff", smooth=True, jitter=0.0)
    part("sphere", (0, eye_y + 0.02, 0.6), (0.09, 0.05, 0.035), "#2a1a24", smooth=True, jitter=0.0)


def build_slime():
    slime_body("#3f8cff", "#7fb8ff")
    export("slime")


def build_slime_king():
    slime_body("#ff6fae", "#ffa3cc")
    for sx in (-1, 1):
        part("sphere", (sx * 0.55, -0.72, 0.66), (0.13, 0.05, 0.08), "#ff4f8f", smooth=True, jitter=0.0)
    gold = "#ffcc3a"
    part("cyl", (0, 0.05, 1.5), (0.42, 0.42, 0.12), gold, seg=10, depth=2.0)
    for i in range(5):
        a = i * math.tau / 5 - math.pi / 2
        part("cone", (math.cos(a) * 0.36, 0.05 + math.sin(a) * 0.36, 1.74), (0.12, 0.12, 0.15), gold, seg=4, depth=2.0)
        part("ico", (math.cos(a) * 0.36, 0.05 + math.sin(a) * 0.36, 1.9), (0.05, 0.05, 0.05), gold)
    part("ico", (0, -0.38, 1.5), (0.09, 0.05, 0.09), "#e8304a", glow=True)
    export("slime_king")


def build_zombie():
    # 머리가 큰 블록형 좀비: 회녹색 피부, 갈색 옷
    skin, dark_skin, hair = "#9db88b", "#7f9a6f", "#5b6e4e"
    vest, shirt, pants, boots = "#6b4a33", "#8c6c4c", "#4a3627", "#2b1f17"
    for sx in (-1, 1):
        bevel(part("cube", (sx * 0.22, 0.05, 0.36), (0.15, 0.17, 0.36), pants), 0.03)
        bevel(part("cube", (sx * 0.22, -0.04, 0.06), (0.17, 0.24, 0.07), boots), 0.03)
    bevel(part("cube", (0, 0.05, 1.0), (0.42, 0.26, 0.34), shirt), 0.04)
    bevel(part("cube", (0, 0.07, 1.04), (0.44, 0.26, 0.3), vest), 0.04)
    part("cube", (0.0, -0.205, 1.0), (0.1, 0.02, 0.28), shirt)  # 조끼 틈
    part("cube", (0.25, -0.215, 0.86), (0.08, 0.02, 0.06), dark_skin)  # 찢어진 곳
    bevel(part("cube", (0, 0.05, 0.7), (0.44, 0.28, 0.05), "#2f2118"), 0.02)
    # 큰 머리
    bevel(part("cube", (0, 0.0, 1.78), (0.42, 0.4, 0.42), skin), 0.06)
    bevel(part("cube", (0, 0.04, 2.2), (0.43, 0.38, 0.05), hair), 0.03)
    part("cube", (0.25, -0.41, 2.02), (0.1, 0.02, 0.06), hair)
    for sx in (-1, 1):
        part("cube", (sx * 0.17, -0.41, 1.86), (0.1, 0.02, 0.08), "#1b1414")
        part("cube", (sx * 0.17, -0.425, 1.87), (0.04, 0.01, 0.035), "#ffe36a", glow=True)
    part("cube", (0, -0.41, 1.6), (0.18, 0.02, 0.07), "#2b1418")  # 벌린 입
    for tx in (-0.1, 0.0, 0.1):
        part("cube", (tx, -0.425, 1.65), (0.03, 0.01, 0.025), "#f2ead0")
    # 앞으로 뻗은 팔
    for sx in (-1, 1):
        bevel(part("cube", (sx * 0.55, -0.32, 1.18), (0.12, 0.38, 0.12), shirt), 0.03)
        bevel(part("cube", (sx * 0.55, -0.12, 1.18), (0.13, 0.14, 0.13), vest), 0.03)
        bevel(part("cube", (sx * 0.55, -0.78, 1.18), (0.11, 0.1, 0.11), skin), 0.03)
    export("zombie")


def golem_parts(scale=1.0, crystals=False):
    # 각진 돌 블록 골렘: 베이지 회색 돌, 청록 눈, 가슴의 마름모 코어
    s = scale
    stone, dark, light, moss = "#a59c8b", "#7b7366", "#bdb4a2", "#7f9a52"
    core = "#22d6ff"
    for sx in (-1, 1):
        bevel(part("cube", (sx * 0.4 * s, 0.05, 0.36 * s), (0.25 * s, 0.27 * s, 0.36 * s), dark), 0.04 * s)
    bevel(part("cube", (0, 0.05, 1.0 * s), (0.62 * s, 0.42 * s, 0.32 * s), stone), 0.06 * s)
    bevel(part("cube", (0, 0.05, 1.5 * s), (0.78 * s, 0.5 * s, 0.34 * s), light), 0.07 * s)
    bevel(part("cube", (0, -0.05, 2.0 * s), (0.3 * s, 0.28 * s, 0.24 * s), stone), 0.05 * s)
    for sx in (-1, 1):
        part("cube", (sx * 0.12 * s, -0.05 - 0.29 * s, 2.02 * s), (0.06 * s, 0.02 * s, 0.035 * s), core, glow=True)
    # 어깨, 팔, 주먹
    for sx in (-1, 1):
        bevel(part("cube", (sx * 1.0 * s, 0.0, 1.62 * s), (0.34 * s, 0.36 * s, 0.3 * s), stone), 0.06 * s)
        bevel(part("cube", (sx * 1.05 * s, -0.05, 1.08 * s), (0.24 * s, 0.24 * s, 0.3 * s), dark), 0.04 * s)
        bevel(part("cube", (sx * 1.08 * s, -0.12, 0.5 * s), (0.32 * s, 0.32 * s, 0.3 * s), light), 0.06 * s)
        part("cube", (sx * 0.98 * s, 0.05, 1.94 * s), (0.22 * s, 0.2 * s, 0.03 * s), moss)
    part("cube", (0.2 * s, 0.15, 1.86 * s), (0.3 * s, 0.25 * s, 0.03 * s), moss)
    # 마름모 코어와 빛나는 균열
    front = 0.05 - 0.5 * s
    part("cube", (0, front - 0.02 * s, 1.5 * s), (0.15 * s, 0.05 * s, 0.15 * s), core, glow=True, rot=(0, 45, 0))
    for a in (30, 150, 210, 330):
        x = math.cos(math.radians(a)) * 0.26 * s
        z = 1.5 * s + math.sin(math.radians(a)) * 0.2 * s
        part("cube", (x, front - 0.005, z), (0.09 * s, 0.01 * s, 0.012 * s), core, glow=True, rot=(0, -a, 0))
    if crystals:
        spots = [(0, 0.5, 1.85, 0, 0), (-0.45, 0.45, 1.75, -25, 0), (0.45, 0.45, 1.75, 25, 0),
                 (-1.0, 0.1, 1.95, -30, 10), (1.0, 0.1, 1.95, 30, 10), (0, 0.25, 2.25, 0, -15)]
        for x, y, z, ry, rx in spots:
            part("cone", (x * s, y * s, z * s), (0.13 * s, 0.13 * s, 0.38 * s), core, seg=5, depth=2.0,
                 rot=(rx - 20, ry, 0), glow=True)
        for sx in (-1, 1):
            part("cube", (sx * 1.08 * s, -0.12 - 0.33 * s, 0.55 * s), (0.07 * s, 0.03 * s, 0.07 * s), core, glow=True, rot=(0, 45, 0))


def build_golem():
    golem_parts(0.82)
    export("golem")


def build_golem_boss():
    golem_parts(1.0, crystals=True)
    export("golem_boss")


def build_mage():
    # 짙은 보라 두건, 그림자 진 얼굴에 빛나는 눈, 보라 수정 지팡이
    robe, hood, trim = "#4b2d70", "#3a2158", "#7d58b8"
    part("cone", (0, 0, 0.8), (0.8, 0.8, 0.8), robe, seg=10, depth=2.0, r1=1.0, r2=0.35)
    part("torus", (0, 0, 0.08), (0.78, 0.78, 0.78), trim, seg=12, r2=0.05)
    part("cyl", (0, 0, 1.22), (0.4, 0.4, 0.05), trim, seg=10)
    part("sphere", (0, 0, 1.6), (0.48, 0.42, 0.38), robe, seg=10, rings=6)
    part("cone", (0, 0.1, 2.12), (0.46, 0.46, 0.5), hood, seg=10, depth=2.0, r1=1.0, r2=0.0, rot=(-18, 0, 0))
    part("sphere", (0, -0.18, 1.88), (0.37, 0.31, 0.33), hood, seg=10, rings=6)
    part("sphere", (0, -0.37, 1.85), (0.25, 0.12, 0.25), "#0d0714", seg=10, rings=6, smooth=True)
    for sx in (-1, 1):
        part("ico", (sx * 0.09, -0.48, 1.88), (0.05, 0.03, 0.035), "#ffe78a", glow=True)
    part("cyl", (0.66, -0.32, 1.22), (0.045, 0.045, 1.22), "#4a3020", seg=6)
    for rz in (0, 120, 240):
        part("cone", (0.66, -0.32, 2.5), (0.06, 0.06, 0.12), "#4a3020", seg=4, depth=2.0, rot=(25, 0, rz))
    part("cone", (0.66, -0.32, 2.72), (0.13, 0.13, 0.22), "#c46bff", seg=4, depth=2.0, glow=True)
    part("cone", (0.66, -0.32, 2.42), (0.13, 0.13, 0.08), "#c46bff", seg=4, depth=2.0, glow=True, rot=(180, 0, 0))
    part("sphere", (0.55, -0.32, 1.45), (0.11, 0.11, 0.11), "#3a2158", seg=8, rings=5)
    export("mage")


# ---------------------------------------------------------------------
# 지역 2 모래 유적 몬스터
# ---------------------------------------------------------------------

def cactling_parts():
    # 선인장꼬마 (슬라임 자리): 통통한 기둥 몸, 짧은 팔 두 개, 머리에 분홍 꽃
    green, dark = "#4f9a46", "#3d7a36"
    part("cyl", (0, 0, 0.6), (0.6, 0.6, 0.55), green, seg=10, smooth=True, jitter=0.0)
    part("sphere", (0, 0, 1.15), (0.6, 0.6, 0.34), green, seg=10, rings=6, smooth=True, jitter=0.0)
    for i in range(10):
        a = i * math.tau / 10
        part("cube", (math.cos(a) * 0.6, math.sin(a) * 0.6, 0.65), (0.035, 0.035, 0.5), dark, rot=(0, 0, math.degrees(a)))
    for i in range(8):
        a = i * math.tau / 8 + 0.3
        part("cone", (math.cos(a) * 0.66, math.sin(a) * 0.66, 0.45 + (i % 3) * 0.3), (0.02, 0.02, 0.08), "#f4ecd0", seg=3, depth=2.0,
             rot=(-math.sin(a) * 90, math.cos(a) * 90, 0), jitter=0.0)
    for sx in (-1, 1):
        part("cyl", (sx * 0.78, 0, 0.75), (0.18, 0.18, 0.22), green, seg=8, rot=(0, 90, 0))
        part("cyl", (sx * 0.96, 0, 0.98), (0.16, 0.16, 0.22), green, seg=8, smooth=True)
        part("sphere", (sx * 0.96, 0, 1.2), (0.16, 0.16, 0.1), green, seg=8, rings=4, smooth=True)
        part("sphere", (sx * 0.22, -0.57, 0.88), (0.08, 0.05, 0.12), "#15151c", smooth=True, jitter=0.0)
        part("sphere", (sx * 0.2, -0.61, 0.93), (0.03, 0.02, 0.035), "#ffffff", smooth=True, jitter=0.0)
    part("sphere", (0, -0.58, 0.68), (0.07, 0.03, 0.03), "#2a1a24", smooth=True, jitter=0.0)
    for i in range(5):
        a = i * math.tau / 5
        part("sphere", (math.cos(a) * 0.15, math.sin(a) * 0.15, 1.5), (0.13, 0.13, 0.06), "#ff6fae", smooth=True, jitter=0.0)
    part("sphere", (0, 0, 1.53), (0.08, 0.08, 0.05), "#ffe36a", smooth=True, jitter=0.0)
    part("cyl", (0, 0, 0.06), (0.68, 0.68, 0.06), "#b58a52", seg=12)


def scorpion_parts(c="#d0883a", dark="#8f5a24", sting="#ffdf4a"):
    # 전갈 (러너 자리): 납작한 몸, 앞으로 뻗은 집게, 등 위로 말린 꼬리와 빛나는 독침
    part("sphere", (0, 0.1, 0.35), (0.6, 0.85, 0.28), c, seg=12, rings=6)
    for i in range(3):
        part("sphere", (0, -0.4 + i * 0.4, 0.45), (0.5 - i * 0.05, 0.22, 0.16), dark, seg=10, rings=5)
    tail = [(0.85, 0.42, 0.17), (1.05, 0.66, 0.17), (1.13, 0.95, 0.16), (1.04, 1.22, 0.15), (0.84, 1.42, 0.14), (0.58, 1.5, 0.13)]
    for i, (y, z, r) in enumerate(tail):
        part("sphere", (0, y, z), (r, r, r), c if i % 2 else dark, seg=10, rings=6)
    part("sphere", (0, 0.38, 1.44), (0.13, 0.13, 0.11), sting, seg=8, rings=5, glow=True)
    part("cone", (0, 0.2, 1.33), (0.07, 0.07, 0.16), sting, seg=6, depth=2.0, rot=(-120, 0, 0), glow=True)
    for sx in (-1, 1):
        part("cyl", (sx * 0.42, -0.72, 0.3), (0.07, 0.07, 0.3), c, seg=6, rot=(80, 0, sx * 30))
        part("sphere", (sx * 0.55, -1.05, 0.32), (0.22, 0.3, 0.14), dark, seg=10, rings=6)
        part("cone", (sx * 0.42, -1.35, 0.32), (0.07, 0.07, 0.15), dark, seg=4, depth=2.0, rot=(90, 0, 0))
        part("cone", (sx * 0.62, -1.33, 0.32), (0.06, 0.06, 0.13), dark, seg=4, depth=2.0, rot=(90, 0, 0))
        for k in range(3):
            part("cyl", (sx * 0.65, -0.2 + k * 0.35, 0.18), (0.04, 0.04, 0.28), dark, seg=4, rot=(0, sx * 60, 0))
        part("sphere", (sx * 0.14, -0.72, 0.58), (0.06, 0.05, 0.06), "#1a0d08", smooth=True, jitter=0.0)


def build_cactling():
    cactling_parts()
    export("cactling")


def build_scorpion():
    scorpion_parts()
    export("scorpion")


def scarab_parts():
    # 풍뎅이 (갑각충 자리): 청록 금속 등딱지에 금테, 머리 뿔과 빛나는 눈
    part("sphere", (0, 0.1, 0.55), (0.85, 1.0, 0.55), "#1f6f72", seg=14, rings=8, smooth=True, jitter=0.0)
    part("cube", (0, 0.1, 0.98), (0.03, 0.9, 0.12), "#e8c050")
    part("torus", (0, 0.1, 0.45), (0.88, 1.03, 0.6), "#e8c050", seg=16, r2=0.06)
    part("ico", (0.0, 0.25, 1.08), (0.12, 0.12, 0.05), "#e8c050", subdiv=1)
    part("sphere", (0, -0.85, 0.45), (0.45, 0.32, 0.3), "#173f40", smooth=True, jitter=0.0)
    part("cone", (0, -1.1, 0.75), (0.1, 0.1, 0.35), "#e8c050", seg=6, depth=2.0, rot=(-40, 0, 0))
    for sx in (-1, 1):
        part("sphere", (sx * 0.2, -1.12, 0.52), (0.07, 0.04, 0.06), "#6effe8", glow=True, smooth=True, jitter=0.0)
        for k in range(3):
            part("cyl", (sx * 0.85, -0.4 + k * 0.45, 0.2), (0.06, 0.06, 0.3), "#173f40", seg=5, rot=(0, sx * 55, 0))


def build_scarab():
    scarab_parts()
    export("scarab")


def powder_jar_parts():
    # 화약 항아리 (폭탄벌레 자리): 다리 달린 토기 항아리, 불붙은 심지, 빛나는 눈
    part("sphere", (0, 0, 0.72), (0.74, 0.74, 0.7), "#c06a3a", seg=14, rings=8, jitter=0.0)
    part("cyl", (0, 0, 1.38), (0.36, 0.36, 0.12), "#a0552c", seg=12)
    part("torus", (0, 0, 0.75), (0.74, 0.74, 0.74), "#e8c050", seg=16, r2=0.05)
    part("torus", (0, 0, 1.1), (0.58, 0.58, 0.58), "#3a2a1a", seg=16, r2=0.04)
    part("cyl", (0, 0, 1.56), (0.04, 0.04, 0.16), "#3a2a1a", seg=5)
    part("ico", (0, 0, 1.78), (0.13, 0.13, 0.18), "#ffb43a", glow=True)
    part("ico", (0, 0, 1.88), (0.07, 0.07, 0.1), "#fff2a0", glow=True)
    for sx in (-1, 1):
        part("sphere", (sx * 0.22, -0.68, 0.86), (0.09, 0.04, 0.09), "#ffdf4a", glow=True, smooth=True, jitter=0.0)
        part("cyl", (sx * 0.3, 0, 0.12), (0.1, 0.1, 0.14), "#7a4020", seg=6)
    part("cube", (0, -0.72, 0.6), (0.2, 0.02, 0.03), "#3a1a0a")


def build_powder_jar():
    powder_jar_parts()
    export("powder_jar")


def giant_scorpion_parts():
    scorpion_parts("#a63a2a", "#5a1a14", "#9dff6a")
    # 등의 뼈 가시와 머리 볏
    for i in range(3):
        part("cone", (0, -0.35 + i * 0.4, 0.66), (0.08, 0.08, 0.16), "#e8d8b0", seg=4, depth=2.0)
    for sx in (-1, 0, 1):
        part("cone", (sx * 0.18, -0.78, 0.7), (0.05, 0.05, 0.14), "#e8c050", seg=4, depth=2.0, rot=(-20, sx * 20, 0))


def build_giant_scorpion():
    giant_scorpion_parts()
    export("giant_scorpion")


def sand_worm_parts():
    # 모래 군주: 모래 위로 솟은 마디 몸통, 이빨이 둘러싼 입, 목구멍 불빛
    for i in range(6):
        z = 0.3 + i * 0.55
        y = math.sin(i * 0.6) * 0.25
        r = 1.0 - i * 0.04
        part("cyl", (0, y, z), (r, r, 0.3), "#c49a5a" if i % 2 else "#a77c42", seg=14, jitter=0.03)
        if i % 2 == 0:
            for k in range(6):
                a = k * math.tau / 6 + i
                part("cone", (math.cos(a) * r, y + math.sin(a) * r, z), (0.08, 0.08, 0.14), "#e8d8b0", seg=4, depth=2.0,
                     rot=(-math.sin(a) * 90, math.cos(a) * 90, 0))
    part("cyl", (0, 0.3, 3.7), (1.05, 1.05, 0.2), "#8a5a30", seg=14, rot=(-25, 0, 0))
    part("cyl", (0, 0.28, 3.72), (0.75, 0.75, 0.22), "#3a0f0f", seg=14, rot=(-25, 0, 0))
    for i in range(10):
        a = i * math.tau / 10
        part("cone", (math.cos(a) * 0.82, 0.28 + math.sin(a) * 0.74, 3.82 + math.sin(a) * 0.35), (0.1, 0.1, 0.22), "#f2ead0", seg=4, depth=2.0, rot=(-25, 0, 0))
    part("ico", (0, 0.4, 3.5), (0.3, 0.3, 0.3), "#ff7a2a", glow=True)
    for a in range(4):
        aa = a * math.tau / 4 + 0.4
        rockify(part("ico", (math.cos(aa) * 1.1, math.sin(aa) * 1.1, 0.12), (0.5, 0.4, 0.2), "#d8b878", subdiv=1), 0.08, a)


def build_sand_worm():
    sand_worm_parts()
    export("sand_worm")


# ---------------------------------------------------------------------
# 지역 3 얼어붙은 설원 몬스터
# ---------------------------------------------------------------------

def snowling_parts():
    # 눈덩이 (슬라임 자리): 동그란 눈 몸, 숯 눈, 당근 코, 나뭇가지 팔, 파란 털모자
    snow = "#f4f8ff"
    part("sphere", (0, 0, 0.8), (0.88, 0.88, 0.8), snow, seg=16, rings=10, smooth=True, jitter=0.0)
    part("sphere", (0, 0, 0.12), (0.9, 0.9, 0.14), "#dfe9f6", seg=16, rings=6, smooth=True, jitter=0.0)
    for sx in (-1, 1):
        part("sphere", (sx * 0.26, -0.77, 1.0), (0.09, 0.05, 0.09), "#1a1a22", smooth=True, jitter=0.0)
        part("sphere", (sx * 0.24, -0.81, 1.04), (0.03, 0.02, 0.03), "#ffffff", smooth=True, jitter=0.0)
        part("cyl", (sx * 0.98, 0, 1.0), (0.035, 0.035, 0.35), "#6a4a30", seg=4, rot=(0, sx * 60, 0))
        part("cyl", (sx * 1.18, 0, 1.28), (0.025, 0.025, 0.12), "#6a4a30", seg=4, rot=(0, sx * 10, 0))
        part("sphere", (sx * 0.5, -0.66, 0.82), (0.11, 0.04, 0.06), "#ffb3c8", smooth=True, jitter=0.0)
    part("cone", (0, -0.98, 0.86), (0.08, 0.08, 0.22), "#ff8a2a", seg=6, depth=2.0, rot=(90, 0, 0))
    for i in range(5):
        part("sphere", ((i - 2) * 0.1, -0.8, 0.62 + abs(i - 2) * 0.03), (0.035, 0.03, 0.035), "#1a1a22", smooth=True, jitter=0.0)
    part("cyl", (0, 0, 1.52), (0.5, 0.5, 0.06), "#2e5fd0", seg=12)
    part("sphere", (0, 0, 1.58), (0.42, 0.42, 0.26), "#3a6ad8", smooth=True, jitter=0.0)
    part("sphere", (0, 0, 1.9), (0.13, 0.13, 0.13), "#ffffff", smooth=True, jitter=0.0)


def build_snowling():
    snowling_parts()
    export("snowling")


def ice_wolf_parts():
    # 얼음 늑대 (러너 자리): 길쭉한 몸, 앞을 향한 머리와 주둥이, 등의 얼음 가시, 빛나는 눈
    fur, dark, belly = "#c4d4e8", "#7a8ca8", "#eef4fb"
    bevel(part("cube", (0, 0.15, 0.78), (0.36, 0.72, 0.3), fur), 0.12)
    bevel(part("cube", (0, 0.1, 0.6), (0.3, 0.6, 0.14), belly), 0.06)
    bevel(part("cube", (0, -0.55, 0.95), (0.38, 0.22, 0.34), belly), 0.1)  # 목 갈기
    bevel(part("cube", (0, -0.8, 1.12), (0.28, 0.28, 0.26), fur), 0.09)  # 머리
    bevel(part("cube", (0, -1.12, 1.02), (0.15, 0.2, 0.12), dark), 0.05)  # 주둥이
    part("sphere", (0, -1.32, 1.06), (0.06, 0.04, 0.05), "#1a1a22", smooth=True, jitter=0.0)
    for sx in (-1, 1):
        part("cone", (sx * 0.15, -0.76, 1.48), (0.09, 0.07, 0.16), fur, seg=4, depth=2.0)
        part("cube", (sx * 0.14, -1.07, 1.2), (0.06, 0.02, 0.035), "#6effff", glow=True)
        for y in (-0.4, 0.65):
            bevel(part("cube", (sx * 0.22, y, 0.3), (0.09, 0.09, 0.3), dark), 0.03)
            bevel(part("cube", (sx * 0.22, y - 0.04, 0.04), (0.1, 0.13, 0.04), fur), 0.02)
    part("cone", (0, 1.05, 0.98), (0.14, 0.14, 0.42), fur, seg=6, depth=2.0, rot=(-62, 0, 0))
    part("cone", (0, 1.38, 1.18), (0.08, 0.08, 0.16), "#e8f8ff", seg=6, depth=2.0, rot=(-62, 0, 0), glow=True)
    for i in range(4):
        part("cone", (0, -0.3 + i * 0.28, 1.12), (0.07, 0.07, 0.15), "#a8ecff", seg=4, depth=2.0, glow=True)


def build_ice_wolf():
    ice_wolf_parts()
    export("ice_wolf")


def mammoth_parts():
    # 새끼 매머드 (갑각충 자리): 둥근 털 몸, 휘어진 상아, 늘어진 코, 등에 쌓인 눈
    fur, dark, snow = "#7a5236", "#5a3a24", "#f4f8ff"
    part("sphere", (0, 0.15, 1.0), (0.95, 1.1, 0.8), fur, seg=12, rings=8, jitter=0.08)
    part("sphere", (0, -0.85, 1.25), (0.58, 0.52, 0.52), fur, seg=12, rings=8, jitter=0.06)
    part("cyl", (0, -1.3, 0.85), (0.13, 0.13, 0.35), dark, seg=6, rot=(15, 0, 0))
    part("cyl", (0, -1.36, 0.45), (0.1, 0.1, 0.14), dark, seg=6, rot=(-20, 0, 0))
    for sx in (-1, 1):
        part("cone", (sx * 0.32, -1.32, 0.9), (0.08, 0.08, 0.5), "#f4ecd8", seg=6, depth=2.0, rot=(-130, sx * 12, 0))
        part("sphere", (sx * 0.58, -0.72, 1.32), (0.07, 0.34, 0.4), dark, smooth=True, jitter=0.0)
        part("sphere", (sx * 0.2, -1.3, 1.45), (0.06, 0.04, 0.05), "#1a1010", smooth=True, jitter=0.0)
        for y in (-0.4, 0.7):
            part("cyl", (sx * 0.5, y, 0.28), (0.22, 0.22, 0.28), dark, seg=8)
            part("cyl", (sx * 0.5, y - 0.02, 0.04), (0.23, 0.23, 0.04), "#3a2414", seg=8)
    part("sphere", (0, 0.2, 1.72), (0.72, 0.88, 0.16), snow, smooth=True, jitter=0.0)
    part("sphere", (0, -0.85, 1.74), (0.36, 0.3, 0.08), snow, smooth=True, jitter=0.0)


def build_mammoth():
    mammoth_parts()
    export("mammoth")


def frost_wisp_parts():
    # 서리 정령 (폭탄벌레 자리): 빛나는 얼음 핵, 둘러싼 얼음 가시, 화난 눈
    part("ico", (0, 0, 0.95), (0.5, 0.5, 0.55), "#5ad0ff", subdiv=1, glow=True)
    part("ico", (0, 0, 0.95), (0.62, 0.62, 0.66), "#bfeeff", subdiv=1, jitter=0.0)
    for i in range(8):
        a = i * math.tau / 8
        part("cone", (math.cos(a) * 0.62, math.sin(a) * 0.62, 0.95 + (i % 2) * 0.24 - 0.12), (0.11, 0.11, 0.3), "#8ae8ff", seg=4, depth=2.0,
             rot=(-math.sin(a) * 90, math.cos(a) * 90, 0), glow=True)
    part("cone", (0, 0, 1.68), (0.14, 0.14, 0.32), "#8ae8ff", seg=4, depth=2.0, glow=True)
    part("cone", (0, 0, 0.2), (0.12, 0.12, 0.25), "#bfeeff", seg=4, depth=2.0, rot=(180, 0, 0))
    for sx in (-1, 1):
        part("sphere", (sx * 0.2, -0.62, 1.02), (0.09, 0.04, 0.1), "#0a2a4a", smooth=True, jitter=0.0)
        part("cube", (sx * 0.22, -0.64, 1.16), (0.11, 0.02, 0.025), "#0a2a4a", rot=(0, sx * 25, 0))


def build_frost_wisp():
    frost_wisp_parts()
    export("frost_wisp")


def big_snowman_parts():
    # 거대 눈사람 (중간 보스): 세 덩이 몸, 실크햇, 붉은 목도리, 빛나는 얼음 눈
    snow = "#f4f8ff"
    part("sphere", (0, 0, 0.85), (1.0, 1.0, 0.85), snow, seg=16, rings=10, smooth=True, jitter=0.0)
    part("sphere", (0, 0, 2.0), (0.72, 0.72, 0.62), snow, seg=16, rings=10, smooth=True, jitter=0.0)
    part("sphere", (0, 0, 2.9), (0.52, 0.52, 0.48), snow, seg=16, rings=10, smooth=True, jitter=0.0)
    part("cyl", (0, 0, 3.32), (0.62, 0.62, 0.04), "#202028", seg=14)
    part("cyl", (0, 0, 3.65), (0.38, 0.38, 0.32), "#202028", seg=14)
    part("cyl", (0, 0, 3.4), (0.39, 0.39, 0.06), "#d83a3a", seg=14)
    part("torus", (0, 0, 2.5), (0.6, 0.6, 0.6), "#d83a3a", seg=14, r2=0.12)
    part("cube", (0.35, -0.45, 2.2), (0.12, 0.05, 0.3), "#d83a3a", rot=(0, -15, 0))
    for sx in (-1, 1):
        part("sphere", (sx * 0.18, -0.46, 3.0), (0.08, 0.04, 0.08), "#3ac8ff", glow=True, smooth=True, jitter=0.0)
        part("cyl", (sx * 1.1, 0, 2.2), (0.05, 0.05, 0.6), "#6a4a30", seg=4, rot=(0, sx * 55, 0))
        part("cyl", (sx * 1.5, 0, 2.75), (0.035, 0.035, 0.2), "#6a4a30", seg=4, rot=(0, sx * 15, 0))
    part("cone", (0, -0.62, 2.88), (0.1, 0.1, 0.3), "#ff8a2a", seg=6, depth=2.0, rot=(90, 0, 0))
    for z, y in ((0.95, -0.98), (1.45, -0.86), (1.95, -0.71)):
        part("sphere", (0, y, z), (0.08, 0.04, 0.08), "#202028", smooth=True, jitter=0.0)


def build_big_snowman():
    big_snowman_parts()
    export("big_snowman")


def yeti_parts():
    # 예티 (지역 보스): 흰 털 덩치, 파란 얼굴, 긴 팔과 큰 주먹, 어깨의 얼음 뿔
    fur, face = "#eef4fb", "#7ab0d8"
    part("sphere", (0, 0.05, 1.3), (1.0, 0.8, 1.05), fur, seg=12, rings=8, jitter=0.07)
    for sx in (-1, 1):
        part("cyl", (sx * 0.45, 0.05, 0.3), (0.3, 0.3, 0.32), fur, seg=8, jitter=0.07)
        part("cyl", (sx * 0.45, -0.05, 0.05), (0.32, 0.38, 0.06), face, seg=8)
        part("sphere", (sx * 1.1, -0.2, 1.4), (0.35, 0.35, 0.6), fur, seg=10, rings=6, jitter=0.07)
        part("sphere", (sx * 1.2, -0.35, 0.65), (0.36, 0.36, 0.32), face, seg=10, rings=6)
        part("cone", (sx * 0.62, 0.0, 2.45), (0.13, 0.13, 0.34), "#3ac8ff", seg=5, depth=2.0, glow=True, rot=(0, sx * 25, 0))
        part("cone", (sx * 0.95, 0.05, 1.98), (0.09, 0.09, 0.22), "#3ac8ff", seg=5, depth=2.0, glow=True, rot=(0, sx * 45, 0))
    part("sphere", (0, -0.55, 2.05), (0.5, 0.25, 0.42), face, seg=12, rings=8, smooth=True, jitter=0.0)
    part("sphere", (0, -0.4, 2.42), (0.55, 0.3, 0.12), fur, seg=12, rings=6, jitter=0.05)
    for sx in (-1, 1):
        part("sphere", (sx * 0.2, -0.78, 2.18), (0.08, 0.04, 0.06), "#ffffff", glow=True, smooth=True, jitter=0.0)
    part("cube", (0, -0.8, 1.9), (0.22, 0.02, 0.06), "#1a2a4a")
    for tx in (-0.15, 0.15):
        part("cone", (tx, -0.82, 1.84), (0.04, 0.02, 0.08), "#ffffff", seg=4, depth=2.0, rot=(180, 0, 0))


def build_yeti():
    yeti_parts()
    export("yeti")


# =====================================================================
# 대포 (실제 크기 m, 포신 방향 +X)
# =====================================================================

def build_cannon_base():
    stone, dark, light = "#a29d92", "#77726a", "#bcb7aa"
    # 대포 주변 흙바닥
    for rad, z, col, ph in ((1.75, 0.004, "#a6875a", 0.0), (1.15, 0.01, "#957853", 1.7)):
        dirt = part("cyl", (0, 0, z), (rad, rad, 0.004), col, seg=32, jitter=0.0)
        for v in dirt.data.vertices:
            a = math.atan2(v.co.y, v.co.x)
            f = 1.0 + 0.1 * math.sin(3 * a + ph) + 0.06 * math.sin(7 * a + 1.0 + ph)
            v.co.x *= f
            v.co.y *= f
    # 벽돌 두 줄 원형 벽
    part("cyl", (0, 0, 0.2), (0.66, 0.66, 0.2), dark, seg=20)
    for row, (z, off) in enumerate([(0.12, 0.0), (0.32, 0.5)]):
        for i in range(16):
            a = (i + off) * math.tau / 16
            bevel(part("cube", (math.cos(a) * 0.72, math.sin(a) * 0.72, z), (0.07, 0.13, 0.09),
                       light if (i + row) % 3 == 0 else stone, rot=(0, 0, math.degrees(a)), jitter=0.06), 0.015)
    for i in range(16):
        a = i * math.tau / 16
        bevel(part("cube", (math.cos(a) * 0.7, math.sin(a) * 0.7, 0.45), (0.12, 0.14, 0.04), light,
                   rot=(0, 0, math.degrees(a)), jitter=0.05), 0.012)
    part("cyl", (0, 0, 0.42), (0.58, 0.58, 0.02), "#5a554e", seg=16)
    # 벽에 걸린 빨간 별 깃발 4개 (로컬 +Y = 바깥)
    for i in range(4):
        a = math.radians(45 + 90 * i)
        hang((math.cos(a) * 0.8, math.sin(a) * 0.8, 0), a, [
            lambda: part("cube", (0, 0, 0.29), (0.15, 0.012, 0.15), "#c92a2a", jitter=0.02),
            lambda: part("cone", (0, 0, 0.1), (0.15, 0.012, 0.05), "#c92a2a", seg=3, depth=2.0, rot=(0, 180, 0), jitter=0.0),
            lambda: part("cube", (0, 0.002, 0.44), (0.17, 0.02, 0.025), "#e3b53a", jitter=0.0),
            lambda: part("cube", (-0.15, 0.002, 0.29), (0.012, 0.016, 0.15), "#e3b53a", jitter=0.0),
            lambda: part("cube", (0.15, 0.002, 0.29), (0.012, 0.016, 0.15), "#e3b53a", jitter=0.0),
            lambda: _star_out((0, 0.014, 0.28), 0.08, "#ffd23f"),
        ])
    export("cannon_base")


def _star_out(loc, size, color):
    # star()는 -Y에서 +Y로 두께를 줍니다. 바깥(+Y) 면에서 보이도록 그대로 둡니다.
    return star(loc, size, color)


def build_cannon_turret():
    # 둥근 주황 몸체 + 검은 원형 받침 + 검은 해치 (터렛 원점 = Godot _turret, y 0.55)
    orange, trim = "#ee8126", "#232327"
    part("sphere", (0, 0, -0.06), (0.44, 0.44, 0.16), trim, seg=20, rings=8, smooth=True, jitter=0.0)
    part("cyl", (0, 0, -0.12), (0.5, 0.5, 0.04), trim, seg=20, jitter=0.0)
    bevel(part("cube", (-0.04, 0, 0.2), (0.36, 0.3, 0.2), orange, jitter=0.0), 0.12, 4)
    bevel(part("cube", (-0.1, 0, 0.38), (0.24, 0.22, 0.06), orange, jitter=0.0), 0.05, 3)
    part("cyl", (-0.12, 0, 0.45), (0.08, 0.08, 0.03), trim, seg=12, jitter=0.0)
    part("cyl", (0.3, 0, 0.15), (0.14, 0.14, 0.08), trim, seg=14, rot=(0, 90, 0), jitter=0.0)
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            for p in o.data.polygons:
                p.use_smooth = True
    export("cannon_turret")


def build_cannon_barrel():
    # 길이 1(x 0~1), 반경 1. Godot에서 (길이, 반경, 반경)으로 스케일합니다.
    black, ring = "#1f1f23", "#34343b"
    # 회전한 원통: scale = (반경, 반경, 길이/2)
    part("cyl", (0.5, 0, 0), (0.85, 0.85, 0.45), black, seg=16, rot=(0, 90, 0), smooth=True, jitter=0.0)
    part("cyl", (0.06, 0, 0), (1.08, 1.08, 0.07), ring, seg=16, rot=(0, 90, 0), jitter=0.0)
    part("cyl", (0.5, 0, 0), (0.98, 0.98, 0.04), ring, seg=16, rot=(0, 90, 0), jitter=0.0)
    part("cone", (0.9, 0, 0), (1.0, 1.0, 0.07), ring, seg=16, depth=2.0, r1=0.95, r2=1.25, rot=(0, 90, 0), jitter=0.0)
    part("cyl", (0.98, 0, 0), (1.22, 1.22, 0.03), ring, seg=16, rot=(0, 90, 0), jitter=0.0)
    export("cannon_barrel")


# 진화 전용 포신: cannon_barrel_<진화 이름>. 기본 포신과 같은 좌표계(길이 1, 반경 1, +X)라
# Godot에서 같은 (길이, 반경, 반경) 스케일로 붙고, 진화 카드의 "model" 항목이 이 이름을 고릅니다.

def build_cannon_barrel_gatling():
    # 개틀링: 총열 6개 묶음. X축으로 돌아가도록 만들었습니다 (Godot에서 쏘는 동안 회전).
    black, steel, brass = "#1f1f23", "#3a3b42", "#c9a23a"
    # 뒤쪽 구동부: 굵은 드럼 + 놋쇠 띠
    part("cyl", (0.12, 0, 0), (1.12, 1.12, 0.12), steel, seg=18, rot=(0, 90, 0), smooth=True, jitter=0.0)
    part("cyl", (0.02, 0, 0), (1.2, 1.2, 0.03), black, seg=18, rot=(0, 90, 0), jitter=0.0)
    part("cyl", (0.25, 0, 0), (1.18, 1.18, 0.025), brass, seg=18, rot=(0, 90, 0), jitter=0.0)
    # 가운데 축
    part("cyl", (0.6, 0, 0), (0.28, 0.28, 0.36), black, seg=10, rot=(0, 90, 0), jitter=0.0)
    # 총열 6개
    for i in range(6):
        a = i * math.tau / 6
        y, z = math.cos(a) * 0.66, math.sin(a) * 0.66
        part("cyl", (0.62, y, z), (0.24, 0.24, 0.38), black, seg=10, rot=(0, 90, 0), smooth=True, jitter=0.0)
        # 총구 (밝은 테두리 + 어두운 구멍)
        part("cyl", (1.0, y, z), (0.27, 0.27, 0.015), steel, seg=10, rot=(0, 90, 0), jitter=0.0)
        part("cyl", (1.012, y, z), (0.13, 0.13, 0.008), "#0a0a0c", seg=8, rot=(0, 90, 0), jitter=0.0)
    # 총열을 묶는 고리 2개 (가운데 놋쇠, 앞쪽 강철)
    part("cyl", (0.52, 0, 0), (1.0, 1.0, 0.04), brass, seg=18, rot=(0, 90, 0), jitter=0.0)
    part("cyl", (0.88, 0, 0), (0.98, 0.98, 0.035), steel, seg=18, rot=(0, 90, 0), jitter=0.0)
    export("cannon_barrel_gatling")


def build_cannon_barrel_shotgun():
    # 산탄포: 짧고 넓은 몸통 + 옆으로 나란한 굵은 나팔 총구 3개
    # (Godot에서 길이보다 반경이 훨씬 작게 스케일되니 총열은 굵고 짧게 만듭니다)
    black, steel, copper = "#1f1f23", "#3a3b42", "#b0603a"
    bevel(part("cube", (0.2, 0, 0), (0.2, 1.22, 0.7), steel, jitter=0.0), 0.08, 2)
    part("cube", (0.2, 0, 0.0), (0.21, 1.24, 0.12), copper, jitter=0.0)
    for y in (-0.8, 0.0, 0.8):
        part("cyl", (0.56, y, 0), (0.38, 0.38, 0.2), black, seg=12, rot=(0, 90, 0), smooth=True, jitter=0.0)
        part("cone", (0.83, y, 0), (1.0, 1.0, 0.08), black, seg=12, depth=2.0, r1=0.38, r2=0.56,
             rot=(0, 90, 0), smooth=True, jitter=0.0)
        part("cyl", (0.915, y, 0), (0.58, 0.58, 0.012), copper, seg=12, rot=(0, 90, 0), jitter=0.0)
        part("cyl", (0.925, y, 0), (0.4, 0.4, 0.006), "#0a0a0c", seg=12, rot=(0, 90, 0), jitter=0.0)
    # 총열 셋을 묶는 띠
    part("cube", (0.6, 0, 0), (0.035, 1.22, 0.42), copper, jitter=0.0)
    export("cannon_barrel_shotgun")


def build_cannon_barrel_slug():
    # 중포탄: 굵고 무거운 포신 + 보강 띠와 볼트 + 옆구멍이 난 네모 포구 제동기
    black, steel, bolt = "#1f1f23", "#3a3b42", "#8c8e96"
    part("cone", (0.45, 0, 0), (1.0, 1.0, 0.45), black, seg=18, depth=2.0, r1=1.35, r2=1.05,
         rot=(0, 90, 0), smooth=True, jitter=0.0)
    for x, rr in ((0.08, 1.45), (0.42, 1.28)):
        part("cyl", (x, 0, 0), (rr, rr, 0.06), steel, seg=18, rot=(0, 90, 0), jitter=0.0)
        for i in range(8):
            a = i * math.tau / 8
            part("sphere", (x, math.cos(a) * rr, math.sin(a) * rr), (0.07, 0.09, 0.09), bolt, seg=6, rings=4, jitter=0.0)
    # 포구 제동기: 네모 블록 + 양옆 구멍(어두운 판)
    bevel(part("cube", (0.97, 0, 0), (0.1, 1.3, 1.15), steel, jitter=0.0), 0.04, 2)
    for y in (-1.31, 1.31):
        for x in (0.93, 1.01):
            part("cube", (x, y, 0), (0.025, 0.01, 0.75), "#0a0a0c", jitter=0.0)
    part("cyl", (1.075, 0, 0), (0.75, 0.75, 0.01), "#0a0a0c", seg=16, rot=(0, 90, 0), jitter=0.0)
    export("cannon_barrel_slug")


# 레이저 대포 포탑: 대포 모양 대신 떠 있는 결정 발사기. 포신 없이 포탑 모델 하나로 씁니다 (차체 barrel_model = "").
# 발광 부품(glow=True)은 흰색으로 두면 Godot에서 대포 색(진화마다 다름)으로 빛납니다. 실제 크기(m), 앞 = +X.

LZ_DARK, LZ_TRIM, LZ_SILVER, LZ_GOLD, LZ_GLOW = "#2a2c34", "#454955", "#b9bec9", "#d6b25a", "#f4fbff"
LZ_H = 0.3  # 결정이 떠 있는 높이 (포탑 원점 기준)


def gem(loc, front, back, radius, color="#f4fbff", glow=True, sides=6, yaw=0.0, roll=0.0):
    """+X 방향으로 뾰족한 결정 (앞 길이 front, 뒤 길이 back, 가운데 둘레 반경 radius)."""
    me = bpy.data.meshes.new("gem")
    bm = bmesh.new()
    tip_f = bm.verts.new((front, 0, 0))
    tip_b = bm.verts.new((-back, 0, 0))
    ring = [bm.verts.new((0, math.cos(i * math.tau / sides + roll) * radius, math.sin(i * math.tau / sides + roll) * radius))
            for i in range(sides)]
    for i in range(sides):
        a, b = ring[i], ring[(i + 1) % sides]
        bm.faces.new((tip_f, a, b))
        bm.faces.new((tip_b, b, a))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("gem", me)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = (0, 0, math.radians(yaw))
    return _finish(obj, color, glow, False, 0.0)


def ring_x(x, z, radius, minor, color, y=0.0, yaw=0.0, glow=False, seg=24):
    """X축을 감싸는 고리 (yaw 로 좌우 방향을 돌림)."""
    return part("torus", (x, y, z), (radius, radius, radius), color, rot=(0, 90, yaw), seg=seg, r2=minor / radius, jitter=0.0, glow=glow)


def laser_plinth():
    # 낮은 원반 받침 + 빛나는 바닥 고리 + 결정 양옆으로 솟은 집게 받침대
    part("cyl", (0, 0, -0.09), (0.44, 0.44, 0.035), LZ_DARK, seg=24, jitter=0.0)
    part("cyl", (0, 0, -0.05), (0.36, 0.36, 0.02), LZ_TRIM, seg=24, jitter=0.0)
    part("torus", (0, 0, -0.035), (0.3, 0.3, 0.3), LZ_GLOW, seg=28, r2=0.06, glow=True, jitter=0.0)
    for y in (-1, 1):
        bevel(part("cube", (-0.08, y * 0.34, 0.06), (0.07, 0.04, 0.13), LZ_TRIM, rot=(y * 10, 0, 0), jitter=0.0), 0.02)
        bevel(part("cube", (-0.04, y * 0.3, LZ_H - 0.02), (0.09, 0.035, 0.03), LZ_DARK, rot=(0, 0, -y * 12), jitter=0.0), 0.012)
        part("sphere", (-0.08, y * 0.36, 0.2), (0.035, 0.035, 0.035), LZ_GLOW, seg=10, rings=6, glow=True, jitter=0.0)


def build_cannon_turret_laser():
    # 기본: 받침 위에 떠 있는 육각 결정 + 결정을 감싼 고리 + 앞쪽 집속 고리, 주위를 도는 작은 파편 3개
    laser_plinth()
    gem((0.0, 0, LZ_H), 0.62, 0.3, 0.17)
    ring_x(-0.02, LZ_H, 0.25, 0.025, LZ_SILVER)
    ring_x(0.5, LZ_H, 0.11, 0.02, LZ_SILVER)
    ring_x(0.66, LZ_H, 0.07, 0.015, LZ_GLOW, glow=True)
    for i in range(3):
        a = math.radians(90 + i * 120)
        gem((-0.16, math.cos(a) * 0.34, LZ_H + math.sin(a) * 0.3), 0.08, 0.06, 0.04, sides=4)
    export("cannon_turret_laser")


def build_cannon_turret_laser_prism():
    # 프리즘: 가운데 삼각 프리즘 결정에서 부채꼴로 벌어진 작은 결정 3개, 각자 고리를 낌
    laser_plinth()
    gem((-0.06, 0, LZ_H), 0.26, 0.28, 0.2, sides=3, roll=math.pi / 2)
    ring_x(-0.1, LZ_H, 0.25, 0.022, LZ_SILVER)
    for yaw in (-30, 0, 30):
        d = math.radians(yaw)
        x, y = 0.24 + math.cos(d) * 0.2, math.sin(d) * 0.2
        gem((x, y, LZ_H), 0.3, 0.1, 0.07, sides=4, yaw=yaw)
        ring_x(x + math.cos(d) * 0.14, LZ_H, 0.08, 0.015, LZ_SILVER, y=y + math.sin(d) * 0.14, yaw=yaw)
    # 세 갈래를 받치는 부채꼴 테
    for yaw in (-30, 30):
        d = math.radians(yaw)
        bevel(part("cube", (0.22 + math.cos(d) * 0.12, math.sin(d) * 0.12, LZ_H - 0.09), (0.12, 0.014, 0.014), LZ_TRIM,
                   rot=(0, 0, yaw), jitter=0.0), 0.006)
    export("cannon_turret_laser_prism")


def build_cannon_turret_laser_focus():
    # 집광 렌즈: 결정 앞에 금테 큰 렌즈와 작은 렌즈를 겹친 망원경 형태
    laser_plinth()
    gem((-0.06, 0, LZ_H), 0.3, 0.26, 0.15)
    ring_x(0.34, LZ_H, 0.27, 0.032, LZ_GOLD)
    part("sphere", (0.34, 0, LZ_H), (0.05, 0.25, 0.25), LZ_GLOW, seg=20, rings=10, glow=True, smooth=True, jitter=0.0)
    ring_x(0.66, LZ_H, 0.15, 0.024, LZ_GOLD)
    part("sphere", (0.66, 0, LZ_H), (0.035, 0.135, 0.135), LZ_GLOW, seg=16, rings=8, glow=True, smooth=True, jitter=0.0)
    # 두 렌즈를 잇는 받침살 4개 (큰 테에서 작은 테로 좁아짐)
    for i in range(4):
        a = math.radians(45 + 90 * i)
        rr = 0.2
        y, z = math.cos(a) * rr, LZ_H + math.sin(a) * rr
        part("cyl", (0.5, y, z), (0.012, 0.012, 0.17), LZ_GOLD, seg=6, rot=(0, 90, 0), jitter=0.0)
    export("cannon_turret_laser_focus")


def build_cannon_turret_laser_pierce():
    # 관통 광선: 길고 가는 창 결정 + 앞으로 갈수록 작아지는 가속 고리 3개 + 뒤쪽 꼬리 날개
    laser_plinth()
    gem((-0.06, 0, LZ_H), 0.98, 0.26, 0.1, sides=4, roll=math.pi / 4)
    for x, r in ((0.14, 0.18), (0.42, 0.14), (0.68, 0.1)):
        ring_x(x, LZ_H, r, 0.02, LZ_SILVER)
        ring_x(x + 0.04, LZ_H, r * 0.9, 0.011, LZ_GLOW, glow=True)
    for i in range(3):
        a = math.radians(90 + i * 120)
        bevel(part("cube", (-0.24, math.cos(a) * 0.13, LZ_H + math.sin(a) * 0.13), (0.1, 0.012, 0.055), LZ_TRIM,
                   rot=(math.degrees(a) - 90, 0, 0), jitter=0.0), 0.006)
    export("cannon_turret_laser_pierce")


# =====================================================================
# 환경 (실제 크기 m)
# =====================================================================

def build_drone():
    # 궤도 드론 모듈: 대포 둘레를 도는 작은 쿼드콥터. 앞 = Blender -Y (Godot +Z), 날개 끝까지 반경 약 1.
    grey, dark, orange, red = "#7d8794", "#2f3138", "#ee8126", "#d8322f"
    bevel(part("cube", (0, 0, 0), (0.34, 0.44, 0.13), grey, jitter=0.0), 0.1, 3)
    bevel(part("cube", (0, 0.04, 0.14), (0.22, 0.28, 0.05), orange, jitter=0.0), 0.04, 2)
    part("sphere", (0, -0.42, 0.0), (0.11, 0.06, 0.08), "#36dcff", seg=12, rings=6, smooth=True, glow=True, jitter=0.0)
    part("cyl", (0, -0.4, 0.0), (0.15, 0.15, 0.04), dark, seg=14, rot=(90, 0, 0), jitter=0.0)
    for sx in (-1, 1):
        for sy in (-1, 1):
            ang = math.degrees(math.atan2(sy, sx))
            ex, ey = sx * 0.68, sy * 0.68
            part("cube", (ex * 0.55, ey * 0.55, 0.04), (0.34, 0.045, 0.035), dark, rot=(0, 0, ang), jitter=0.0)
            part("cyl", (ex, ey, 0.06), (0.08, 0.08, 0.07), dark, seg=10, jitter=0.0)
            part("cyl", (ex, ey, 0.13), (0.3, 0.3, 0.008), "#3d8fb0", seg=20, glow=True, jitter=0.0)
            part("cube", (ex, ey, 0.14), (0.28, 0.025, 0.006), "#9fdcf0", rot=(0, 0, ang + 35), glow=True, jitter=0.0)
    # 아래 미사일 두 발 (빨간 머리)
    for sx in (-1, 1):
        part("cyl", (sx * 0.2, 0.02, -0.16), (0.05, 0.05, 0.28), "#d9dde2", seg=8, rot=(90, 0, 0), jitter=0.0)
        part("cone", (sx * 0.2, -0.3, -0.16), (0.05, 0.05, 0.05), red, seg=8, depth=2.0, r1=1.0, r2=0.0, rot=(90, 0, 0), jitter=0.0)
    # 배 아래 엔진 빛
    part("cyl", (0, 0.05, -0.13), (0.12, 0.12, 0.02), "#7fe8ff", seg=14, glow=True, jitter=0.0)
    export("drone")


def build_tree_round():
    part("cyl", (0, 0, 0.8), (0.17, 0.17, 0.8), "#6e4a2e", seg=7)
    part("cyl", (0.3, 0, 1.55), (0.07, 0.07, 0.4), "#6e4a2e", seg=6, rot=(0, 40, 0))
    for (x, y, z, r, c) in [(0, 0, 2.2, 1.05, "#6f9a35"), (0.55, 0.2, 2.6, 0.8, "#8ab544"),
                            (-0.5, -0.2, 2.45, 0.78, "#5d8a2f"), (0.05, -0.1, 3.05, 0.65, "#9cc452"),
                            (0.25, -0.6, 2.15, 0.6, "#7aa83c")]:
        rockify(part("ico", (x, y, z), (r, r, r * 0.88), c, subdiv=1, jitter=0.07), 0.08, int(z * 10))
    export("tree_round")


def build_tree_pine():
    part("cyl", (0, 0, 0.5), (0.13, 0.13, 0.5), "#6a4329", seg=6)
    for i, (z, r, h) in enumerate([(1.3, 1.0, 0.9), (2.1, 0.78, 0.8), (2.8, 0.55, 0.7), (3.4, 0.32, 0.5)]):
        part("cone", (0, 0, z), (r, r, h), ["#2f6b33", "#3a7d3b", "#2f6b33", "#46904a"][i], seg=8, depth=2.0, jitter=0.08)
    export("tree_pine")


def build_bush():
    for (x, y, z, r, c) in [(0, 0, 0.35, 0.5, "#6a9433"), (0.42, 0.1, 0.28, 0.38, "#80ac42"), (-0.38, -0.08, 0.26, 0.36, "#577f2b")]:
        rockify(part("ico", (x, y, z), (r, r, r * 0.85), c, subdiv=1, jitter=0.07), 0.05, int(x * 10) + 3)
    part("ico", (0.12, -0.4, 0.5), (0.07, 0.07, 0.07), "#ff5d6c")
    part("ico", (-0.25, -0.3, 0.42), (0.06, 0.06, 0.06), "#ffffff")
    export("bush")


def build_rock():
    rockify(part("ico", (0, 0, 0.35), (0.7, 0.55, 0.45), "#9a968c", subdiv=1, jitter=0.08), 0.1, 77)
    rockify(part("ico", (0.5, 0.25, 0.2), (0.32, 0.3, 0.24), "#aca79c", subdiv=1, jitter=0.08), 0.06, 78)
    part("ico", (-0.1, 0.05, 0.72), (0.35, 0.25, 0.06), "#6f9a4a", subdiv=1)
    export("rock")


def build_grass():
    r = random.Random(5)
    for i in range(6):
        a = i * math.tau / 6 + r.uniform(-0.3, 0.3)
        d = r.uniform(0.02, 0.1)
        part("cone", (math.cos(a) * d, math.sin(a) * d, 0.16), (0.035, 0.035, 0.16), r.choice(["#93b84a", "#7fa63d", "#a9c95a"]),
             seg=3, depth=2.0, rot=(r.uniform(-20, 20), r.uniform(-20, 20), 0), jitter=0.0)
    export("grass")


def build_flower():
    part("cyl", (0, 0, 0.12), (0.012, 0.012, 0.12), "#5e9e3e", seg=4, jitter=0.0)
    for i in range(5):
        a = i * math.tau / 5
        part("ico", (math.cos(a) * 0.045, math.sin(a) * 0.045, 0.25), (0.04, 0.04, 0.015), "#ffffff", subdiv=1, jitter=0.0)
    part("ico", (0, 0, 0.255), (0.03, 0.03, 0.02), "#ffd23f", subdiv=1, jitter=0.0)
    export("flower")


def build_mountain():
    m = rockify(part("cone", (0, 0, 10), (14, 14, 10), "#7f8b9a", seg=9, depth=2.0, jitter=0.06), 0.0, 1)
    me = m.data
    r = random.Random(9)
    for v in me.vertices:
        if v.co.z < 0.99:
            v.co.x *= r.uniform(0.85, 1.12)
            v.co.y *= r.uniform(0.85, 1.12)
    part("cone", (0, 0, 17.0), (4.4, 4.4, 3.05), "#f2f5f7", seg=9, depth=2.0, jitter=0.03)
    part("cone", (9, 5, 6), (8, 8, 6), "#6e7a89", seg=7, depth=2.0, jitter=0.06)
    part("cone", (-9, 3, 5), (7, 7, 5), "#8794a3", seg=7, depth=2.0, jitter=0.06)
    export("mountain")


def build_castle():
    stone, dark, roof = "#c9c0b0", "#a39a8a", "#6c4bb8"
    part("cube", (0, 0, 2.0), (4.0, 0.6, 2.0), stone)
    for i in range(9):
        part("cube", (-3.6 + i * 0.9, 0, 4.25), (0.25, 0.65, 0.25), stone)
    part("cube", (0, -0.62, 1.1), (0.8, 0.05, 1.1), "#5a3e28")
    for x in (-4.4, 4.4):
        part("cyl", (x, 0, 3.0), (1.1, 1.1, 3.0), dark, seg=10)
        part("cone", (x, 0, 7.4), (1.35, 1.35, 1.4), roof, seg=10, depth=2.0)
        part("cube", (x, 0, 9.3), (0.02, 0.4, 0.25), "#d8322f")
    part("cube", (0, 2.5, 4.0), (2.0, 2.0, 4.0), stone)
    part("cone", (0, 2.5, 9.6), (2.5, 2.5, 1.6), roof, seg=4, depth=2.0, rot=(0, 0, 45))
    part("cyl", (0, 2.5, 11.4), (0.04, 0.04, 0.6), "#4a3120", seg=5)
    part("cube", (0, 2.75, 11.7), (0.02, 0.28, 0.18), "#d8322f")
    export("castle")



# ---------------------------------------------------------------------
# 지역 2 모래 유적 환경
# ---------------------------------------------------------------------

def build_cactus_parts():
    green = "#4f9a46"
    part("cyl", (0, 0, 1.3), (0.28, 0.28, 1.3), green, seg=10, smooth=True, jitter=0.0)
    part("sphere", (0, 0, 2.6), (0.28, 0.28, 0.2), green, smooth=True, jitter=0.0)
    for sx, z in ((-1, 1.2), (1, 1.6)):
        part("cyl", (sx * 0.45, 0, z), (0.16, 0.16, 0.22), green, seg=8, rot=(0, 90, 0))
        part("cyl", (sx * 0.6, 0, z + 0.45), (0.16, 0.16, 0.45), green, seg=8, smooth=True)
        part("sphere", (sx * 0.6, 0, z + 0.9), (0.16, 0.16, 0.12), green, smooth=True, jitter=0.0)
    part("sphere", (0, -0.1, 2.75), (0.1, 0.1, 0.05), "#ff6fae", smooth=True, jitter=0.0)


def build_cactus():
    build_cactus_parts()
    export("cactus")


def ruin_pillar_parts():
    sand, light = "#d9b77a", "#e4c690"
    part("cube", (0, 0, 0.15), (0.6, 0.6, 0.15), sand)
    part("cyl", (0, 0, 1.4), (0.4, 0.4, 1.2), light, seg=10, jitter=0.04)
    part("cube", (0.1, 0, 2.7), (0.55, 0.5, 0.12), sand, rot=(0, 8, 0))
    rockify(part("cyl", (0.9, 0.3, 0.25), (0.35, 0.35, 0.25), light, seg=10, rot=(80, 0, 30), jitter=0.04), 0.03, 4)


def build_ruin_pillar():
    ruin_pillar_parts()
    export("ruin_pillar")


def build_mesa():
    # 먼 배경의 붉은 사암 탁상 바위 (산 자리)
    r = random.Random(12)
    for (x, y, rr, h, c) in [(0, 0, 9, 7, "#c8784a"), (8, 4, 6, 5, "#b86a40"), (-8, 3, 5, 4, "#d08a58")]:
        m = part("cyl", (x, y, h / 2), (rr, rr * 0.8, h / 2), c, seg=9, jitter=0.05)
        for v in m.data.vertices:
            v.co.x *= r.uniform(0.85, 1.12)
            v.co.y *= r.uniform(0.85, 1.12)
        part("cyl", (x, y, h * 0.45), (rr * 1.01, rr * 0.81, 0.25), "#e0a070", seg=9, jitter=0.02)
        part("cyl", (x, y, h + 0.1), (rr * 0.92, rr * 0.74, 0.12), "#e8b27a", seg=9, jitter=0.02)
    export("mesa")


def build_pyramid():
    # 성 자리: 계단식 피라미드와 꼭대기의 빛나는 돌
    for i in range(6):
        w = 6.0 - i * 0.95
        part("cube", (0, 0, 0.5 + i * 1.0), (w, w, 0.5), "#e0c088" if i % 2 else "#d4b27a", jitter=0.03)
    part("cube", (0, -6.05, 1.2), (1.0, 0.1, 1.2), "#4a3420")
    part("cone", (0, 0, 6.6), (0.7, 0.7, 0.6), "#7af0ff", seg=4, depth=2.0, glow=True, rot=(0, 0, 45))
    for x in (-3.2, 3.2):
        part("cube", (x, -7.2, 1.6), (0.5, 0.5, 1.6), "#d9b77a")
        part("cube", (x, -7.2, 3.35), (0.7, 0.7, 0.15), "#c8a46a")
    export("pyramid")


def build_dry_grass():
    r = random.Random(6)
    for i in range(5):
        a = i * math.tau / 5 + r.uniform(-0.3, 0.3)
        d = r.uniform(0.02, 0.1)
        part("cone", (math.cos(a) * d, math.sin(a) * d, 0.13), (0.03, 0.03, 0.13), r.choice(["#c8a45a", "#b8944a", "#d8b86a"]),
             seg=3, depth=2.0, rot=(r.uniform(-30, 30), r.uniform(-30, 30), 0), jitter=0.0)
    export("dry_grass")


def build_pebble():
    rockify(part("ico", (0, 0, 0.04), (0.09, 0.07, 0.05), "#b89a6a", subdiv=1, jitter=0.08), 0.01, 3)
    rockify(part("ico", (0.12, 0.05, 0.03), (0.06, 0.05, 0.04), "#a8865a", subdiv=1, jitter=0.08), 0.01, 4)
    export("pebble")


# ---------------------------------------------------------------------
# 지역 3 얼어붙은 설원 환경
# ---------------------------------------------------------------------

def build_snowy_pine():
    part("cyl", (0, 0, 0.4), (0.13, 0.13, 0.4), "#5a3e2a", seg=6)
    for i, (z, r, h) in enumerate([(1.2, 1.0, 0.85), (2.0, 0.78, 0.75), (2.7, 0.55, 0.65), (3.3, 0.32, 0.5)]):
        part("cone", (0, 0, z), (r, r, h), "#2f5a4a", seg=8, depth=2.0, jitter=0.06)
        part("cone", (0, 0, z + h * 0.45), (r * 0.6, r * 0.6, h * 0.55), "#f2f6fc", seg=8, depth=2.0, jitter=0.02)
    export("snowy_pine")


def build_ice_spike():
    for (x, y, h, rx, ry) in [(0, 0, 1.6, 0, 0), (0.4, 0.2, 1.0, 15, 20), (-0.35, 0.1, 1.2, -10, -20), (0.1, -0.35, 0.7, 25, 0)]:
        part("cone", (x, y, h), (0.3, 0.3, h), "#7ad8ff", seg=5, depth=2.0, glow=True, rot=(rx, ry, 0), jitter=0.0)
    rockify(part("ico", (0, 0, 0.1), (0.7, 0.6, 0.2), "#e8f0fa", subdiv=1), 0.05, 8)
    export("ice_spike")


def build_snow_drift():
    part("sphere", (0, 0, 0), (1.8, 1.2, 0.45), "#ffffff", seg=14, rings=8, smooth=True, jitter=0.0)
    part("sphere", (0.9, 0.4, 0), (0.9, 0.7, 0.32), "#f2f6fc", seg=12, rings=6, smooth=True, jitter=0.0)
    export("snow_drift")


def build_glacier():
    # 먼 배경: 온통 눈 덮인 산 (산 자리)
    m = rockify(part("cone", (0, 0, 10), (14, 14, 10), "#9fb2c8", seg=9, depth=2.0, jitter=0.06), 0.0, 1)
    r = random.Random(19)
    for v in m.data.vertices:
        if v.co.z < 0.99:
            v.co.x *= r.uniform(0.85, 1.12)
            v.co.y *= r.uniform(0.85, 1.12)
    part("cone", (0, 0, 13.0), (8.5, 8.5, 6.0), "#e8eef6", seg=9, depth=2.0, jitter=0.04, rot=(0, 0, 20))
    part("cone", (0, 0, 17.0), (4.4, 4.4, 3.05), "#ffffff", seg=9, depth=2.0, jitter=0.02)
    part("cone", (9, 5, 6), (8, 8, 6), "#8ea2ba", seg=7, depth=2.0, jitter=0.06)
    part("cone", (9, 5, 9.5), (3.5, 3.5, 2.6), "#f2f6fc", seg=7, depth=2.0, jitter=0.03)
    part("cone", (-9, 3, 5), (7, 7, 5), "#a8bad0", seg=7, depth=2.0, jitter=0.06)
    part("cone", (-9, 3, 8.0), (3.2, 3.2, 2.1), "#f2f6fc", seg=7, depth=2.0, jitter=0.03)
    export("glacier")


def build_ice_castle():
    # 성 자리: 얼음 성채
    ice, deep, top = "#bfe8ff", "#8cc8f0", "#e8f8ff"
    part("cube", (0, 0, 2.0), (4.0, 0.6, 2.0), ice, jitter=0.03)
    for i in range(9):
        part("cube", (-3.6 + i * 0.9, 0, 4.25), (0.25, 0.65, 0.25), top)
    part("cube", (0, -0.62, 1.1), (0.8, 0.05, 1.1), "#3a6ad8", glow=True)
    for x in (-4.4, 4.4):
        part("cyl", (x, 0, 3.0), (1.1, 1.1, 3.0), deep, seg=6, jitter=0.03)
        part("cone", (x, 0, 7.6), (1.3, 1.3, 1.6), top, seg=6, depth=2.0, glow=True)
    part("cube", (0, 2.5, 4.0), (2.0, 2.0, 4.0), ice, jitter=0.03)
    part("cone", (0, 2.5, 10.0), (2.4, 2.4, 2.0), top, seg=6, depth=2.0, glow=True)
    part("cone", (0, 2.5, 12.6), (0.35, 0.35, 0.8), "#5ad0ff", seg=4, depth=2.0, glow=True)
    export("ice_castle")


def build_frost_grass():
    r = random.Random(8)
    for i in range(5):
        a = i * math.tau / 5 + r.uniform(-0.3, 0.3)
        d = r.uniform(0.02, 0.1)
        part("cone", (math.cos(a) * d, math.sin(a) * d, 0.12), (0.03, 0.03, 0.12), r.choice(["#c8dcec", "#dfeaf6", "#a8c4dc"]),
             seg=3, depth=2.0, rot=(r.uniform(-25, 25), r.uniform(-25, 25), 0), jitter=0.0)
    export("frost_grass")


def build_ice_shard():
    part("cone", (0, 0, 0.08), (0.04, 0.04, 0.08), "#9ae4ff", seg=4, depth=2.0, glow=True, jitter=0.0)
    part("cone", (0.05, 0.02, 0.05), (0.03, 0.03, 0.05), "#c8f2ff", seg=4, depth=2.0, rot=(20, 15, 0), jitter=0.0)
    export("ice_shard")


# =====================================================================
# 자원 (크기 약 1, 게임에서 0.2배 정도로 씁니다. 아이콘은 같은 모델을 렌더링)
# =====================================================================

def scrap_parts():
    # 놋쇠 톱니바퀴 + 강철 볼트
    brass, dark, steel = "#d6a650", "#8c6a32", "#a7b0ba"
    part("cyl", (0, 0, 0.12), (0.42, 0.42, 0.09), brass, seg=16, jitter=0.03)
    for i in range(8):
        a = i * math.tau / 8
        bevel(part("cube", (math.cos(a) * 0.47, math.sin(a) * 0.47, 0.12), (0.08, 0.07, 0.09), brass,
                   rot=(0, 0, math.degrees(a)), jitter=0.03), 0.015)
    part("cyl", (0, 0, 0.22), (0.16, 0.16, 0.02), dark, seg=12, jitter=0.0)
    part("cyl", (0, 0, 0.12), (0.26, 0.26, 0.095), dark, seg=16, jitter=0.0)
    part("cyl", (0, 0, 0.13), (0.24, 0.24, 0.1), brass, seg=16, jitter=0.0)
    part("cyl", (0, 0, 0.14), (0.1, 0.1, 0.1), "#3a2c1c", seg=10, jitter=0.0)
    # 볼트
    part("cyl", (0.52, -0.42, 0.12), (0.13, 0.13, 0.07), steel, seg=6, jitter=0.0)
    part("cyl", (0.52, -0.42, 0.24), (0.06, 0.06, 0.1), "#7d8790", seg=8, jitter=0.0)


def core_parts():
    # 빛나는 청록 수정 + 금 테두리
    glow, light, gold = "#36dcff", "#bff6ff", "#f0c254"
    part("cone", (0, 0, 0.78), (0.34, 0.34, 0.44), glow, seg=6, depth=2.0, r1=1.0, r2=0.0, glow=True, jitter=0.0)
    part("cone", (0, 0, 0.14), (0.34, 0.34, 0.2), glow, seg=6, depth=2.0, r1=1.0, r2=0.0, rot=(180, 0, 0), glow=True, jitter=0.0)
    part("cone", (-0.08, -0.13, 0.74), (0.12, 0.08, 0.3), light, seg=4, depth=2.0, r1=1.0, r2=0.0, glow=True, jitter=0.0)
    part("cyl", (0, 0, 0.34), (0.37, 0.37, 0.035), gold, seg=6, jitter=0.0)
    for i in range(3):
        a = i * math.tau / 3
        part("ico", (math.cos(a) * 0.37, math.sin(a) * 0.37, 0.34), (0.05, 0.05, 0.05), gold, jitter=0.0)


def chip_parts():
    # 금빛 기술 칩: 동전 모양 + 별 + 가장자리 홈
    gold, dark, light = "#f2c24e", "#b0832a", "#ffe58a"
    part("cyl", (0, 0, 0.5), (0.5, 0.5, 0.07), gold, seg=24, rot=(90, 0, 0), jitter=0.0)
    part("cyl", (0, 0, 0.5), (0.53, 0.53, 0.05), dark, seg=24, rot=(90, 0, 0), jitter=0.0)
    for i in range(16):
        a = i * math.tau / 16
        part("cube", (math.cos(a) * 0.51, 0, 0.5 + math.sin(a) * 0.51), (0.025, 0.06, 0.04), light,
             rot=(0, -math.degrees(a), 0), jitter=0.0)
    part("cyl", (0, -0.06, 0.5), (0.38, 0.38, 0.015), dark, seg=24, rot=(90, 0, 0), jitter=0.0)
    s = star((0, -0.1, 0.48), 0.3, light)
    s.rotation_euler = (0, 0, math.radians(180))
    s.location = (0, -0.075, 0.48)


def build_scrap():
    scrap_parts()
    export("scrap")


def build_core():
    core_parts()
    export("core")


def build_chip():
    chip_parts()
    export("chip")


def render_icon(name, builder, out_dir, size=128):
    """같은 모델을 투명 배경으로 렌더링하고 진한 외곽선을 둘러 UI 아이콘으로 저장합니다."""
    reset()
    builder()
    scene = bpy.context.scene
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "BLENDER_WORKBENCH"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            continue
    scene.render.film_transparent = True
    scene.render.resolution_x = size
    scene.render.resolution_y = size
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    try:
        scene.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.85, 0.9, 1.0, 1.0)
    bg.inputs[1].default_value = 0.9
    scene.world = world
    # 모델 크기에 맞춘 직교 카메라 (앞쪽 -Y, 살짝 위에서)
    objs = [o for o in scene.objects if o.type == "MESH"]
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            mins = Vector((min(mins[i], w[i]) for i in range(3)))
            maxs = Vector((max(maxs[i], w[i]) for i in range(3)))
    center = (mins + maxs) / 2
    extent = max((maxs - mins).length, 0.1)
    elev = {"chip": 15.0, "scrap": 55.0, "ws_funds": 25.0, "ws_reroll": 25.0, "ws_chassis_laser": 30.0}.get(name, 12.0 if name.startswith(("ws_", "mod_", "skill_")) else 25.0)
    bpy.ops.object.camera_add()
    cam = bpy.context.active_object
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = extent * 0.92
    d = Vector((0.0, -math.cos(math.radians(elev)), math.sin(math.radians(elev)))) * 10
    cam.location = center + d
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    bpy.ops.object.light_add(type="SUN", location=(0, 0, 5))
    sun = bpy.context.active_object
    sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
    path = os.path.join(out_dir, "icon_" + name + ".png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("rendered", path)


# =====================================================================
# 작업장 항목 아이콘 (렌더링 전용)
# =====================================================================

def ws_power():
    # 놋쇠 포탄 + 빨간 띠 + 뒤의 불꽃
    part("cyl", (0, 0, 0.45), (0.22, 0.22, 0.32), "#d6a650", seg=16, smooth=True, jitter=0.0)
    part("cone", (0, 0, 0.95), (0.22, 0.22, 0.2), "#a7b0ba", seg=16, depth=2.0, r1=1.0, r2=0.05, smooth=True, jitter=0.0)
    part("cyl", (0, 0, 0.66), (0.225, 0.225, 0.04), "#c92f2f", seg=16, jitter=0.0)
    part("cyl", (0, 0, 0.15), (0.235, 0.235, 0.04), "#8c6a32", seg=16, jitter=0.0)
    for i, (x, z, s, c) in enumerate([(-0.33, 0.3, 0.16, "#ff9a2e"), (0.33, 0.35, 0.14, "#ffcf3a"), (-0.28, 0.62, 0.1, "#ffcf3a")]):
        part("cone", (x, 0.05, z), (s, s, s * 1.6), c, seg=5, depth=2.0, glow=True, jitter=0.0)


def ws_armor():
    # 강철 방패 + 금테 + 리벳
    me = bpy.data.meshes.new("shield")
    bm = bmesh.new()
    pts = [(-0.42, 0.95), (0.42, 0.95), (0.45, 0.45), (0.3, 0.15), (0.0, -0.05), (-0.3, 0.15), (-0.45, 0.45)]
    vs = [bm.verts.new((x, 0, z)) for x, z in pts]
    f = bm.faces.new(vs)
    ext = bmesh.ops.extrude_face_region(bm, geom=[f])
    for v in [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]:
        v.co.y += 0.12
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("shield", me)
    bpy.context.collection.objects.link(o)
    o.location = (0, 0, 0.05)
    _finish(o, "#8f9aa6", False, False, 0.04)
    o2 = o.copy()
    o2.data = o.data.copy()
    bpy.context.collection.objects.link(o2)
    o2.scale = (0.78, 1.2, 0.8)
    o2.location = (0, -0.02, 0.2)
    _finish(o2, "#5f6b78", False, False, 0.04)
    part("cube", (0, -0.05, 0.55), (0.06, 0.03, 0.32), "#f0c254", jitter=0.0)
    part("cube", (0, -0.05, 0.62), (0.26, 0.03, 0.06), "#f0c254", jitter=0.0)
    for x, z in [(-0.34, 0.85), (0.34, 0.85), (-0.34, 0.45), (0.34, 0.45)]:
        part("ico", (x, -0.03, z + 0.05), (0.04, 0.03, 0.04), "#f0c254", jitter=0.0)


def ws_funds():
    # 나무 상자 + 금테 + 넘치는 톱니
    bevel(part("cube", (0, 0, 0.3), (0.45, 0.3, 0.28), "#8a5a33", jitter=0.06), 0.03)
    for z in (0.08, 0.52):
        part("cube", (0, -0.005, z), (0.46, 0.305, 0.035), "#f0c254", jitter=0.0)
    part("cube", (0, -0.31, 0.3), (0.07, 0.02, 0.09), "#f0c254", jitter=0.0)
    for (x, y, z, r) in [(-0.2, 0.0, 0.62, 0.16), (0.12, 0.05, 0.66, 0.18), (0.3, -0.05, 0.6, 0.12), (-0.02, -0.12, 0.72, 0.13)]:
        part("cyl", (x, y, z), (r, r, 0.035), "#d6a650", seg=10, rot=(70, 0, x * 60), jitter=0.04)
        part("cyl", (x, y - 0.01, z), (r * 0.35, r * 0.35, 0.04), "#8c6a32", seg=8, rot=(70, 0, x * 60), jitter=0.0)


def ws_collector():
    # 말굽 자석 (빨강) + 은색 끝 + 끌려오는 톱니
    t = part("torus", (0, 0, 0.6), (0.32, 0.32, 0.32), "#d8322f", seg=16, r2=0.32, rot=(90, 0, 0))
    bm = bmesh.new()
    bm.from_mesh(t.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y < -0.02], context="VERTS")
    bm.to_mesh(t.data)
    bm.free()
    for sx in (-1, 1):
        part("cube", (sx * 0.32, 0, 0.42), (0.1, 0.1, 0.2), "#d8322f", jitter=0.0)
        part("cube", (sx * 0.32, 0, 0.17), (0.105, 0.105, 0.07), "#d7dde3", jitter=0.0)
    part("cyl", (0.05, -0.1, -0.15), (0.12, 0.12, 0.03), "#d6a650", seg=8, rot=(80, 0, 0), jitter=0.0)
    part("cyl", (-0.22, -0.1, -0.08), (0.08, 0.08, 0.03), "#d6a650", seg=8, rot=(80, 0, 20), jitter=0.0)


def ws_reroll():
    # 주사위 두 개
    for (x, z, rz, pips) in [(-0.22, 0.25, 15, [(0, 0)]), (0.25, 0.4, -20, [(-0.12, 0.12), (0.12, -0.12), (0, 0)])]:
        bevel(part("cube", (x, 0, z), (0.22, 0.22, 0.22), "#fff3d6", rot=(0, 0, rz), jitter=0.0), 0.05, 3)
        a = math.radians(rz)
        nx, ny = math.sin(a), -math.cos(a)  # 앞면 법선
        lx, ly = math.cos(a), math.sin(a)   # 앞면의 가로 방향
        for px, pz in pips:
            part("cyl", (x + nx * 0.225 + lx * px, ny * 0.225 + ly * px, z + pz), (0.045, 0.045, 0.02), "#c92f2f",
                 seg=10, rot=(90, 0, rz), jitter=0.0)


def ws_module_split():
    # 큰 탄 하나가 세 개로 갈라짐
    part("sphere", (-0.25, 0, 0.45), (0.2, 0.2, 0.2), "#ffcf3a", seg=12, rings=8, smooth=True, glow=True, jitter=0.0)
    for i, a in enumerate((-35, 0, 35)):
        x = 0.25 + 0.0 * i
        z = 0.45 + math.sin(math.radians(a)) * 0.35
        part("sphere", (x, 0, z), (0.1, 0.1, 0.1), "#ffb03a", seg=10, rings=6, smooth=True, glow=True, jitter=0.0)
        part("cube", (0.02, 0.02, 0.45 + math.sin(math.radians(a)) * 0.17), (0.17, 0.015, 0.015), "#fff3d6", rot=(0, -a, 0), jitter=0.0)


def ws_shockwave():
    # 가운데 구슬 + 퍼지는 파란 고리
    part("ico", (0, 0, 0.45), (0.14, 0.14, 0.14), "#bff6ff", subdiv=2, glow=True, jitter=0.0)
    for i, r in enumerate((0.28, 0.42, 0.56)):
        part("torus", (0, 0, 0.45), (r, r, r), "#4f9be0" if i % 2 else "#7cc8ff", seg=24, r2=0.07 / (r * 4), rot=(80, 0, 0), glow=True)


def ws_overdrive():
    # 노란 번개
    me = bpy.data.meshes.new("bolt")
    bm = bmesh.new()
    pts = [(0.1, 1.0), (-0.3, 0.42), (-0.02, 0.42), (-0.18, -0.05), (0.32, 0.58), (0.04, 0.58), (0.26, 1.0)]
    vs = [bm.verts.new((x, 0, z)) for x, z in pts]
    f = bm.faces.new(vs)
    ext = bmesh.ops.extrude_face_region(bm, geom=[f])
    for v in [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]:
        v.co.y += 0.14
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("bolt", me)
    bpy.context.collection.objects.link(o)
    _finish(o, "#ffd23f", True, False, 0.0)


def ws_chassis_laser():
    # 하늘색 몸체 + 가늘고 긴 포신 + 청록 렌즈와 광선
    bevel(part("cube", (-0.05, 0, 0.35), (0.32, 0.28, 0.2), "#7fd0ee", jitter=0.0), 0.1, 3)
    part("sphere", (0, 0, 0.12), (0.4, 0.4, 0.12), "#232327", seg=16, rings=6, smooth=True, jitter=0.0)
    part("cyl", (0.45, 0, 0.38), (0.06, 0.06, 0.3), "#3c3c44", seg=10, rot=(0, 90, 0), jitter=0.0)
    part("cyl", (0.77, 0, 0.38), (0.09, 0.09, 0.03), "#36dcff", seg=12, rot=(0, 90, 0), glow=True, jitter=0.0)
    part("cyl", (0.95, 0, 0.38), (0.035, 0.035, 0.16), "#bff6ff", seg=8, rot=(0, 90, 0), glow=True, jitter=0.0)
    # 포신이 화면 안쪽으로 비스듬히 향하게 돌려 아이콘이 가로로 길쭉해지지 않게 합니다
    from mathutils import Matrix
    rot = Matrix.Rotation(math.radians(-55), 4, "Z")
    bpy.context.view_layer.update()
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            o.matrix_world = rot @ o.matrix_world


WS_ICONS = [("ws_power", ws_power), ("ws_armor", ws_armor), ("ws_funds", ws_funds), ("ws_collector", ws_collector),
            ("ws_reroll", ws_reroll), ("ws_module_split", ws_module_split), ("ws_skill_shockwave", ws_shockwave),
            ("ws_skill_overdrive", ws_overdrive), ("ws_chassis_laser", ws_chassis_laser)]


# =====================================================================
# 모듈 아이콘 (런 중 HUD·카드용, 렌더링 전용). 이름: icon_<모듈 id>
# =====================================================================

def mod_fire_icon():
    # 불타는 포탄: 놋쇠 탄 + 큰 불꽃
    part("sphere", (0, 0, 0.32), (0.24, 0.24, 0.24), "#3c3c44", seg=14, rings=8, smooth=True, jitter=0.0)
    for (x, z, s, c) in [(0, 0.72, 0.26, "#ff7a1a"), (-0.18, 0.6, 0.17, "#ffb02e"), (0.19, 0.62, 0.16, "#ffb02e"), (0, 0.82, 0.13, "#ffe066")]:
        part("cone", (x, -0.05, z), (s, s, s * 1.8), c, seg=6, depth=2.0, glow=True, jitter=0.0)


def mod_frost_icon():
    # 얼음 결정 (육각 눈꽃 모양 막대 3개 + 가운데 구슬)
    for a in (0, 60, 120):
        part("cube", (0, 0, 0.5), (0.05, 0.05, 0.45), "#bfefff", rot=(0, a, 0), glow=True, jitter=0.0)
        for sgn in (-1, 1):
            r = math.radians(a)
            x = math.sin(r) * 0.3 * sgn
            z = 0.5 + math.cos(r) * 0.3 * sgn
            part("cube", (x, 0, z), (0.12, 0.04, 0.03), "#7cc8ff", rot=(0, a + 90, 0), glow=True, jitter=0.0)
    part("ico", (0, -0.02, 0.5), (0.13, 0.13, 0.13), "#ffffff", subdiv=1, glow=True, jitter=0.0)


def mod_chain_icon():
    # 구슬 세 개를 잇는 하늘색 번개
    pts = [(-0.38, 0.25), (0.0, 0.75), (0.38, 0.3)]
    for (x, z) in pts:
        part("sphere", (x, 0, z), (0.12, 0.12, 0.12), "#4f9be0", seg=12, rings=8, smooth=True, jitter=0.0)
    for (x0, z0), (x1, z1) in [(pts[0], pts[1]), (pts[1], pts[2])]:
        mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
        length = math.hypot(x1 - x0, z1 - z0)
        ang = math.degrees(math.atan2(x1 - x0, z1 - z0))
        part("cube", (mx, -0.03, mz), (0.035, 0.03, length / 2), "#e8f6ff", rot=(0, ang, 0), glow=True, jitter=0.0)


def mod_explode_icon():
    # 둥근 폭탄 + 심지 불꽃
    part("sphere", (0, 0, 0.4), (0.33, 0.33, 0.33), "#2b2b33", seg=16, rings=10, smooth=True, jitter=0.0)
    part("sphere", (-0.12, -0.2, 0.52), (0.08, 0.04, 0.06), "#6b6b78", seg=8, rings=5, smooth=True, jitter=0.0)
    part("cyl", (0.16, 0, 0.74), (0.07, 0.07, 0.05), "#8c6a32", seg=8, rot=(0, 25, 0), jitter=0.0)
    part("cyl", (0.22, 0, 0.84), (0.02, 0.02, 0.08), "#d6a650", seg=6, rot=(0, 35, 0), jitter=0.0)
    part("cone", (0.28, -0.02, 0.97), (0.07, 0.07, 0.1), "#ffb02e", seg=5, depth=2.0, glow=True, jitter=0.0)


MOD_ICONS = [("mod_fire", mod_fire_icon), ("mod_frost", mod_frost_icon), ("mod_chain", mod_chain_icon),
             ("mod_explode", mod_explode_icon)]


# =====================================================================
# 스킬 아이콘 (런 중 스킬 칸용, 렌더링 전용). 이름: icon_skill_<스킬 키>
# =====================================================================

def skill_barrage_icon():
    # 빨간 조준 원 + 위에서 떨어지는 포탄 세 발
    part("torus", (0, 0, 0.12), (0.42, 0.42, 0.42), "#d8322f", seg=24, r2=0.12, rot=(90, 0, 0), glow=True)
    part("cube", (0, -0.02, 0.12), (0.5, 0.02, 0.025), "#d8322f", glow=True, jitter=0.0)
    part("cube", (0, -0.02, 0.12), (0.025, 0.02, 0.5), "#d8322f", glow=True, jitter=0.0)
    for (x, z) in [(-0.25, 0.62), (0.05, 0.85), (0.3, 0.6)]:
        part("sphere", (x, -0.1, z), (0.1, 0.1, 0.13), "#3c3c44", seg=12, rings=8, smooth=True, jitter=0.0)
        part("cone", (x, -0.08, z + 0.2), (0.05, 0.05, 0.1), "#ffb02e", seg=5, depth=2.0, glow=True, jitter=0.0)


def skill_prism_icon():
    # 삼각 프리즘 + 세 갈래 광선
    me = bpy.data.meshes.new("prism")
    bm = bmesh.new()
    vs = [bm.verts.new((x, 0, z)) for x, z in [(-0.32, 0.15), (0.32, 0.15), (0.0, 0.7)]]
    f = bm.faces.new(vs)
    ext = bmesh.ops.extrude_face_region(bm, geom=[f])
    for v in [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]:
        v.co.y += 0.2
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("prism", me)
    bpy.context.collection.objects.link(o)
    o.location = (0, -0.1, 0)
    _finish(o, "#bff6ff", True, False, 0.0)
    part("cube", (-0.4, -0.12, 0.36), (0.13, 0.01, 0.03), "#ffffff", rot=(0, -15, 0), glow=True, jitter=0.0)
    for a, c in [(-20, "#ff5cf0"), (0, "#36dcff"), (20, "#ffe066")]:
        part("cube", (0.4, -0.12, 0.42 + a * 0.006), (0.13, 0.01, 0.03), c, rot=(0, a, 0), glow=True, jitter=0.0)


SKILL_ICONS = [("skill_barrage", skill_barrage_icon), ("skill_prism_burst", skill_prism_icon)]


def skill_beam_expand_icon():
    # 렌즈에서 부채꼴로 넓게 퍼지는 청록 광선
    part("cyl", (-0.42, 0, 0.45), (0.16, 0.16, 0.06), "#3c3c44", seg=14, rot=(0, 90, 0), jitter=0.0)
    part("cyl", (-0.34, 0, 0.45), (0.13, 0.13, 0.03), "#36dcff", seg=14, rot=(0, 90, 0), glow=True, jitter=0.0)
    part("cone", (0.12, -0.02, 0.45), (0.3, 0.05, 0.46), "#7fe8ff", seg=16, depth=2.0, r1=1.0, r2=0.1, rot=(0, -90, 0), glow=True, jitter=0.0)
    part("cube", (0.12, -0.06, 0.45), (0.44, 0.01, 0.035), "#ffffff", glow=True, jitter=0.0)
    for z in (0.2, 0.7):
        part("cube", (0.42, -0.04, z), (0.05, 0.01, 0.05), "#bff6ff", rot=(0, 45, 0), glow=True, jitter=0.0)


SKILL_ICONS.append(("skill_beam_expand", skill_beam_expand_icon))


def ws_chassis_mortar():
    # 올리브색 낮은 몸체 + 위로 비스듬히 선 짧고 굵은 포신 + 날아가는 포탄
    bevel(part("cube", (-0.05, 0, 0.3), (0.34, 0.3, 0.17), "#8c9e66", jitter=0.0), 0.1, 3)
    part("sphere", (0, 0, 0.1), (0.42, 0.42, 0.12), "#232327", seg=16, rings=6, smooth=True, jitter=0.0)
    part("cyl", (0.2, 0, 0.55), (0.14, 0.14, 0.3), "#3c3c44", seg=14, rot=(0, 40, 0), jitter=0.0)
    part("cyl", (0.4, 0, 0.78), (0.16, 0.16, 0.04), "#55555e", seg=14, rot=(0, 40, 0), jitter=0.0)
    part("sphere", (0.62, -0.05, 1.02), (0.09, 0.09, 0.11), "#3c3c44", seg=12, rings=8, smooth=True, jitter=0.0)
    part("cone", (0.55, -0.03, 0.94), (0.05, 0.05, 0.08), "#ffb02e", seg=5, depth=2.0, rot=(0, -140, 0), glow=True, jitter=0.0)


WS_ICONS.append(("ws_chassis_mortar", ws_chassis_mortar))


def skill_shell_zone_icon():
    # 바닥의 넓은 빨간 지대 + 그 안에 떨어지는 포탄 여러 발
    part("torus", (0, 0, 0.1), (0.48, 0.48, 0.48), "#d8322f", seg=28, r2=0.08, rot=(90, 0, 0), glow=True)
    for (x, z) in [(-0.3, 0.5), (-0.05, 0.8), (0.22, 0.55), (0.38, 0.88), (0.0, 0.35)]:
        part("sphere", (x, -0.1, z), (0.08, 0.08, 0.1), "#3c3c44", seg=12, rings=8, smooth=True, jitter=0.0)
        part("cone", (x, -0.08, z + 0.16), (0.04, 0.04, 0.08), "#ffb02e", seg=5, depth=2.0, glow=True, jitter=0.0)


SKILL_ICONS.append(("skill_shell_zone", skill_shell_zone_icon))


def mod_aftershock_icon():
    # 착탄 자리에서 겹겹이 퍼지는 충격 고리
    for i, r in enumerate((0.18, 0.32, 0.46)):
        part("torus", (0, 0, 0.15 + i * 0.12), (r, r, r), "#ff8a3d" if i % 2 else "#ffd23f", seg=24, r2=0.06 / (r * 4), rot=(80, 0, 0), glow=True)
    part("sphere", (0, -0.05, 0.12), (0.12, 0.12, 0.08), "#3c3c44", seg=12, rings=6, smooth=True, jitter=0.0)


MOD_ICONS.append(("mod_aftershock", mod_aftershock_icon))

# =====================================================================
# 2026-12 추가: 공용 모듈 3종, 공용 스킬 3종, 대포 전용 스킬 9종
# 스킬 그림은 런 중 스킬 칸(icon_skill_<키>)과 작업장 연구 칸(icon_ws_<연구 id>)에 같은 그림을 씁니다.
# =====================================================================

def _bolt_bar(x0, z0, x1, z1, color, w=0.03, y=-0.03, glow=True):
    """두 점을 잇는 납작한 막대 (번개, 광선 조각)."""
    mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
    length = math.hypot(x1 - x0, z1 - z0)
    ang = math.degrees(math.atan2(x1 - x0, z1 - z0))
    part("cube", (mx, y, mz), (w, 0.025, length / 2), color, rot=(0, ang, 0), glow=glow, jitter=0.0)


def _shell(x, z, s=1.0, rot_y=0.0, color="#3c3c44"):
    """작은 포탄 하나 (몸통 + 뾰족한 머리)."""
    a = math.radians(rot_y)
    part("cyl", (x, 0, z), (0.07 * s, 0.07 * s, 0.1 * s), color, seg=10, rot=(0, rot_y, 0), jitter=0.0)
    part("cone", (x + math.sin(a) * 0.16 * s, 0, z + math.cos(a) * 0.16 * s), (0.07 * s, 0.07 * s, 0.06 * s), "#a7b0ba",
         seg=10, depth=2.0, rot=(0, rot_y, 0), jitter=0.0)


def mod_corrode_icon():
    # 녹아내리는 강철 판 + 떨어지는 연두색 산 방울
    bevel(part("cube", (0, 0, 0.55), (0.36, 0.08, 0.3), "#8f9aa6", rot=(0, 8, 0), jitter=0.05), 0.04)
    for (x, z) in [(-0.22, 0.72), (0.2, 0.42)]:
        part("cyl", (x, -0.09, z), (0.07, 0.07, 0.02), "#5f6b78", seg=8, rot=(90, 0, 0), jitter=0.0)
    for (x, z, s) in [(-0.12, 0.3, 0.09), (0.12, 0.18, 0.07), (-0.02, 0.02, 0.1), (0.25, 0.62, 0.06)]:
        part("sphere", (x, -0.12, z), (s, s, s * 1.2), "#9be84a", seg=10, rings=6, smooth=True, glow=True, jitter=0.0)
        part("cone", (x, -0.12, z + s * 1.4), (s * 0.7, s * 0.7, s * 0.8), "#9be84a", seg=8, depth=2.0, glow=True, jitter=0.0)
    part("cube", (0.0, -0.1, 0.42), (0.3, 0.02, 0.06), "#6fcf3a", rot=(0, -5, 0), glow=True, jitter=0.08)


def mod_drone_icon():
    # 작은 드론 (몸통 + 날개 넷) + 아래로 쏜 미사일
    part("sphere", (0, 0, 0.62), (0.22, 0.22, 0.11), "#7d8794", seg=14, rings=8, smooth=True, jitter=0.0)
    part("sphere", (0, -0.1, 0.6), (0.08, 0.05, 0.06), "#36dcff", seg=10, rings=6, smooth=True, glow=True, jitter=0.0)
    for sx in (-1, 1):
        part("cube", (sx * 0.3, 0, 0.66), (0.14, 0.03, 0.025), "#3c3c44", jitter=0.0)
        part("cyl", (sx * 0.45, 0, 0.7), (0.15, 0.15, 0.012), "#bfefff", seg=14, glow=True, jitter=0.0)
        part("cyl", (sx * 0.45, 0, 0.68), (0.03, 0.03, 0.04), "#3c3c44", seg=8, jitter=0.0)
    _shell(0.12, 0.05, 1.4, rot_y=165, color="#d8322f")
    part("cone", (0.16, -0.02, 0.26), (0.06, 0.06, 0.11), "#ffb02e", seg=5, depth=2.0, rot=(0, -15, 0), glow=True, jitter=0.0)
    for z in (0.36, 0.46):
        part("sphere", (0.18, -0.04, z), (0.025, 0.02, 0.025), "#fff3d6", seg=6, rings=4, glow=True, jitter=0.0)


def mod_static_icon():
    # 대포 포대(돔) 둘레를 감싸는 전기 고리와 튀는 번개
    part("sphere", (0, 0, 0.25), (0.3, 0.3, 0.22), "#5f6b78", seg=16, rings=8, smooth=True, jitter=0.0)
    part("cyl", (0, 0, 0.08), (0.36, 0.36, 0.06), "#3c3c44", seg=16, jitter=0.0)
    part("torus", (0, 0, 0.3), (0.5, 0.5, 0.5), "#7cc8ff", seg=28, r2=0.06, rot=(75, 0, 0), glow=True)
    for (x0, z0, x1, z1, x2, z2) in [(-0.3, 0.5, -0.42, 0.72, -0.3, 0.9), (0.3, 0.5, 0.45, 0.68, 0.35, 0.92), (0.0, 0.55, 0.1, 0.78, -0.04, 1.0)]:
        _bolt_bar(x0, z0, x1, z1, "#e8f6ff")
        _bolt_bar(x1, z1, x2, z2, "#e8f6ff")


MOD_ICONS += [("mod_corrode", mod_corrode_icon), ("mod_drone", mod_drone_icon), ("mod_static", mod_static_icon)]


def mod_hourglass_icon():
    # 놋쇠 받침 둘에 나무 기둥, 유리 구 두 개 사이로 떨어지는 금빛 모래
    for z in (0.04, 0.96):
        bevel(part("cyl", (0, 0, z), (0.36, 0.36, 0.045), "#d9a441", seg=20, jitter=0.0), 0.015)
    for sx in (-1, 1):
        part("cyl", (sx * 0.3, -0.02, 0.5), (0.035, 0.035, 0.44), "#8a5a32", seg=8, jitter=0.0)
    part("sphere", (0, 0, 0.72), (0.23, 0.1, 0.21), "#cfeefc", seg=18, rings=10, smooth=True, jitter=0.0)
    part("sphere", (0, 0, 0.28), (0.23, 0.1, 0.21), "#cfeefc", seg=18, rings=10, smooth=True, jitter=0.0)
    part("cyl", (0, 0, 0.5), (0.05, 0.05, 0.06), "#cfeefc", seg=10, jitter=0.0)
    # 위쪽에 남은 모래, 아래쪽에 쌓인 모래 더미, 가운데로 흐르는 모래 줄기
    part("sphere", (0, -0.08, 0.65), (0.17, 0.04, 0.1), "#f2c14e", seg=12, rings=6, smooth=True, glow=True, jitter=0.0)
    part("cone", (0, -0.08, 0.18), (0.2, 0.04, 0.1), "#f2c14e", seg=14, depth=2.0, glow=True, jitter=0.0)
    part("cube", (0, -0.09, 0.4), (0.014, 0.01, 0.14), "#ffd877", glow=True, jitter=0.0)
    for (x, z) in [(-0.13, 0.82), (0.12, 0.34)]:
        part("sphere", (x, -0.11, z), (0.03, 0.01, 0.05), "#ffffff", seg=8, rings=4, smooth=True, glow=True, jitter=0.0)


MOD_ICONS.append(("mod_hourglass", mod_hourglass_icon))
WS_ICONS.append(("ws_module_hourglass", mod_hourglass_icon))  # 작업장 연구 칸 (같은 그림)


def skill_repair_icon():
    # 주황 렌치 + 초록 십자
    part("cube", (0.12, 0, 0.6), (0.11, 0.04, 0.32), "#38c36b", glow=True, jitter=0.0)
    part("cube", (0.12, 0, 0.6), (0.32, 0.04, 0.11), "#38c36b", glow=True, jitter=0.0)
    part("cube", (-0.15, -0.08, 0.3), (0.06, 0.03, 0.3), "#ff9a2e", rot=(0, 40, 0), jitter=0.0)
    t = part("torus", (-0.36, -0.08, 0.05), (0.13, 0.13, 0.13), "#ff9a2e", seg=12, r2=0.35, rot=(90, 0, 0))
    bm = bmesh.new()
    bm.from_mesh(t.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.x < -0.5 and v.co.y > -0.2], context="VERTS")
    bm.to_mesh(t.data)
    bm.free()


def skill_decoy_icon():
    # 깃대 위에서 깜빡이는 노란 신호등 + 퍼지는 고리
    part("cyl", (0, 0, 0.1), (0.2, 0.2, 0.06), "#3c3c44", seg=12, jitter=0.0)
    part("cyl", (0, 0, 0.4), (0.04, 0.04, 0.3), "#8f9aa6", seg=8, jitter=0.0)
    part("sphere", (0, 0, 0.78), (0.14, 0.14, 0.14), "#ffd23f", seg=12, rings=8, smooth=True, glow=True, jitter=0.0)
    for i, r in enumerate((0.3, 0.46)):
        part("torus", (0, 0.02, 0.78), (r, r, r), "#ffe066" if i == 0 else "#ffb02e", seg=24, r2=0.05 / (r * 3), rot=(90, 0, 0), glow=True)


def skill_salvage_rush_icon():
    # 쌓인 고철 톱니 + 위로 솟는 초록 화살표 두 개 (2배)
    for (x, z, r) in [(-0.22, 0.18, 0.18), (0.14, 0.14, 0.2), (-0.04, 0.38, 0.16)]:
        part("cyl", (x, 0, z), (r, r, 0.04), "#d6a650", seg=10, rot=(80, 0, x * 40), jitter=0.04)
        part("cyl", (x, -0.01, z), (r * 0.35, r * 0.35, 0.045), "#8c6a32", seg=8, rot=(80, 0, x * 40), jitter=0.0)
    for x in (-0.16, 0.2):
        part("cube", (x, -0.1, 0.62), (0.05, 0.03, 0.14), "#38c36b", glow=True, jitter=0.0)
        part("cone", (x, -0.1, 0.84), (0.13, 0.04, 0.1), "#38c36b", seg=4, depth=2.0, rot=(0, 0, 45), glow=True, jitter=0.0)


def skill_burst_rounds_icon():
    # 놋쇠 탄 끝에서 터지는 주황 폭발
    part("cyl", (-0.18, 0, 0.3), (0.12, 0.12, 0.2), "#d6a650", seg=14, rot=(0, 45, 0), smooth=True, jitter=0.0)
    part("cone", (-0.03, 0, 0.45), (0.12, 0.12, 0.1), "#a7b0ba", seg=14, depth=2.0, rot=(0, 45, 0), jitter=0.0)
    part("ico", (0.2, -0.05, 0.66), (0.16, 0.16, 0.16), "#ffe066", subdiv=1, glow=True, jitter=0.0)
    for i in range(8):
        a = math.radians(i * 45 + 10)
        part("cone", (0.2 + math.sin(a) * 0.2, -0.04, 0.66 + math.cos(a) * 0.2), (0.07, 0.07, 0.1),
             "#ff7a1a" if i % 2 else "#ffb02e", seg=5, depth=2.0, rot=(0, i * 45 + 10, 0), glow=True, jitter=0.0)


def skill_bullet_storm_icon():
    # 가운데 포대에서 사방으로 나선을 그리며 나가는 탄
    part("sphere", (0, 0, 0.5), (0.16, 0.16, 0.16), "#5f6b78", seg=14, rings=8, smooth=True, jitter=0.0)
    for i in range(10):
        ang = i * 36
        a = math.radians(ang)
        r = 0.28 + 0.02 * i
        x, z = math.sin(a) * r, 0.5 + math.cos(a) * r
        part("sphere", (x, -0.04, z), (0.05, 0.05, 0.08), "#ffcf3a", seg=8, rings=6, smooth=True, rot=(0, ang, 0), glow=True, jitter=0.0)
        part("cube", (x - math.sin(a) * 0.08, -0.03, z - math.cos(a) * 0.08), (0.015, 0.01, 0.06), "#fff3d6", rot=(0, ang, 0), glow=True, jitter=0.0)


def skill_snipe_icon():
    # 빨간 조준 원을 꿰뚫고 지나가는 긴 철갑탄
    part("torus", (0.1, 0.05, 0.5), (0.32, 0.32, 0.32), "#d8322f", seg=24, r2=0.1, rot=(90, 0, 0), glow=True)
    for (dx, dz) in [(0.42, 0), (-0.42, 0), (0, 0.42), (0, -0.42)]:
        part("cube", (0.1 + dx * 0.9, 0.04, 0.5 + dz * 0.9), (0.06 if dx else 0.02, 0.02, 0.02 if dx else 0.06), "#d8322f", glow=True, jitter=0.0)
    part("cyl", (-0.05, -0.06, 0.5), (0.06, 0.06, 0.38), "#c9d1da", seg=12, rot=(0, 90, 0), smooth=True, jitter=0.0)
    part("cone", (0.4, -0.06, 0.5), (0.06, 0.06, 0.1), "#f0c254", seg=12, depth=2.0, rot=(0, 90, 0), jitter=0.0)
    part("cube", (-0.62, -0.05, 0.5), (0.2, 0.01, 0.025), "#fff3d6", glow=True, jitter=0.0)


def skill_sweep_icon():
    # 가운데 렌즈에서 나온 광선 + 돌아가는 방향의 청록 호
    part("cyl", (0, 0, 0.45), (0.14, 0.14, 0.08), "#3c3c44", seg=14, rot=(90, 0, 0), jitter=0.0)
    part("cyl", (0, -0.06, 0.45), (0.09, 0.09, 0.03), "#36dcff", seg=14, rot=(90, 0, 0), glow=True, jitter=0.0)
    _bolt_bar(0.0, 0.45, 0.42, 0.85, "#7fe8ff", w=0.05, y=-0.04)
    _bolt_bar(0.0, 0.45, 0.42, 0.85, "#ffffff", w=0.018, y=-0.07)
    t = part("torus", (0, 0, 0.45), (0.5, 0.5, 0.5), "#36dcff", seg=32, r2=0.05, rot=(90, 0, 0), glow=True)
    bm = bmesh.new()
    bm.from_mesh(t.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.x > 0.05 and v.co.z > -0.05], context="VERTS")
    bm.to_mesh(t.data)
    bm.free()


def skill_discharge_icon():
    # 청록 수정 핵에서 사방으로 터지는 하얀 섬광
    part("ico", (0, 0, 0.5), (0.18, 0.18, 0.24), "#36dcff", subdiv=1, glow=True, jitter=0.0)
    part("torus", (0, 0.02, 0.5), (0.34, 0.34, 0.34), "#bff6ff", seg=24, r2=0.05, rot=(90, 0, 0), glow=True)
    for i in range(8):
        a = math.radians(i * 45)
        L = 0.48 if i % 2 == 0 else 0.36
        _bolt_bar(math.sin(a) * 0.22, 0.5 + math.cos(a) * 0.22, math.sin(a) * L, 0.5 + math.cos(a) * L,
                  "#ffffff" if i % 2 == 0 else "#7fe8ff", w=0.035)


def skill_gravity_shell_icon():
    # 보라색 소용돌이 + 끌려 들어가는 돌 조각
    part("sphere", (0, 0, 0.5), (0.15, 0.15, 0.15), "#2b1f3a", seg=14, rings=8, smooth=True, jitter=0.0)
    for i, (r, c) in enumerate([(0.24, "#c58bff"), (0.36, "#8a4fe0"), (0.48, "#c58bff")]):
        part("torus", (0, 0.02 * i, 0.5), (r, r, r * 0.55), c, seg=26, r2=0.04 / r, rot=(90, 0, 15 * i), glow=True)
    for (x, z, s) in [(-0.5, 0.82, 0.07), (0.52, 0.22, 0.06), (0.4, 0.86, 0.05), (-0.46, 0.2, 0.06)]:
        rockify(part("ico", (x, -0.05, z), (s, s, s), "#8f9aa6", subdiv=1, jitter=0.0), 0.02)


def skill_creeping_icon():
    # 아래 포대에서 위로 퍼져 나가는 세 겹 폭발 호
    part("sphere", (0, 0, 0.05), (0.2, 0.2, 0.14), "#5f6b78", seg=14, rings=6, smooth=True, jitter=0.0)
    part("cyl", (0, 0, -0.05), (0.25, 0.25, 0.04), "#3c3c44", seg=14, jitter=0.0)
    for k, (r, n, c) in enumerate([(0.3, 4, "#ffe066"), (0.52, 6, "#ffb02e"), (0.74, 8, "#ff7a1a")]):
        for j in range(n):
            a = math.radians(-70 + 140.0 * j / (n - 1))
            s3 = 0.06 + 0.015 * k
            part("ico", (math.sin(a) * r, -0.05, 0.05 + math.cos(a) * r), (s3, s3, s3), c, subdiv=1, glow=True, jitter=0.0)


def skill_lock_on_icon():
    # 빨간 조준경 안으로 휘어 떨어지는 포탄
    part("torus", (0, 0.05, 0.35), (0.3, 0.3, 0.3), "#d8322f", seg=24, r2=0.1, rot=(90, 0, 0), glow=True)
    part("ico", (0, 0.04, 0.35), (0.05, 0.05, 0.05), "#d8322f", subdiv=1, glow=True, jitter=0.0)
    for (dx, dz) in [(0.38, 0), (-0.38, 0), (0, 0.38), (0, -0.38)]:
        part("cube", (dx, 0.04, 0.35 + dz), (0.07 if dx else 0.025, 0.02, 0.025 if dx else 0.07), "#d8322f", glow=True, jitter=0.0)
    for i, (x, z) in enumerate([(-0.42, 0.95), (-0.25, 1.0), (-0.08, 0.92)]):
        part("sphere", (x, -0.06, z), (0.025, 0.02, 0.025), "#fff3d6", seg=6, rings=4, glow=True, jitter=0.0)
    _shell(0.08, 0.72, 1.1, rot_y=160)


NEW_SKILL_ICONS = [
    ("repair", "skill_repair", skill_repair_icon), ("decoy", "skill_decoy", skill_decoy_icon),
    ("salvage_rush", "skill_salvage_rush", skill_salvage_rush_icon),
    ("burst_rounds", "basic_skill_burst", skill_burst_rounds_icon), ("bullet_storm", "basic_skill_storm", skill_bullet_storm_icon),
    ("snipe", "basic_skill_snipe", skill_snipe_icon),
    ("sweep", "laser_skill_sweep", skill_sweep_icon),
    ("discharge", "laser_skill_discharge", skill_discharge_icon),
    ("gravity_shell", "mortar_skill_gravity", skill_gravity_shell_icon), ("creeping", "mortar_skill_creeping", skill_creeping_icon),
    ("lock_on", "mortar_skill_lock_on", skill_lock_on_icon),
]
for key, ws_id, fn in NEW_SKILL_ICONS:
    SKILL_ICONS.append(("skill_" + key, fn))  # 런 중 스킬 칸
    WS_ICONS.append(("ws_" + ws_id, fn))      # 작업장 연구 칸 (같은 그림)

ICONS = "--icons" in argv
reset()
if ICONS:
    # 실행: blender --background --factory-startup --python tools/blender/build_assets.py -- <모델 폴더> --icons <아이콘 폴더>
    icon_dir = argv[argv.index("--icons") + 1]
    os.makedirs(icon_dir, exist_ok=True)
    # --only a,b,c 를 주면 그 아이콘만 다시 만듭니다 (예: --only skill_snipe,mod_drone)
    only = argv[argv.index("--only") + 1].split(",") if "--only" in argv else None
    for nm, fn in [("scrap", scrap_parts), ("core", core_parts), ("chip", chip_parts)] + WS_ICONS + MOD_ICONS + SKILL_ICONS:
        if only is None or nm in only:
            render_icon(nm, fn, icon_dir)
else:
    # --only cannon_barrel_gatling 처럼 주면 그 모델만 다시 만듭니다
    only = argv[argv.index("--only") + 1].split(",") if "--only" in argv else None
    for fn in (build_slime, build_slime_king, build_zombie, build_golem, build_golem_boss, build_mage,
               build_cannon_base, build_cannon_turret, build_cannon_barrel, build_cannon_barrel_gatling,
               build_cannon_barrel_shotgun, build_cannon_barrel_slug,
               build_cannon_turret_laser, build_cannon_turret_laser_prism, build_cannon_turret_laser_focus,
               build_cannon_turret_laser_pierce, build_drone,
               build_tree_round, build_tree_pine, build_bush, build_rock, build_grass, build_flower,
               build_mountain, build_castle, build_scrap, build_core, build_chip,
               build_cactling, build_scorpion, build_scarab, build_powder_jar, build_giant_scorpion, build_sand_worm,
               build_cactus, build_ruin_pillar, build_mesa, build_pyramid, build_dry_grass, build_pebble,
               build_snowling, build_ice_wolf, build_mammoth, build_frost_wisp, build_big_snowman, build_yeti,
               build_snowy_pine, build_ice_spike, build_snow_drift, build_glacier, build_ice_castle, build_frost_grass, build_ice_shard):
        if only is None or fn.__name__[len("build_"):] in only:
            fn()
print("DONE")
