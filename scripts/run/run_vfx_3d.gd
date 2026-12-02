class_name RunVfx3D
extends Node3D
## 전투 연출 이펙트 (보기 전용): 탄 발광과 꼬리, 총구 섬광, 탄피, 피격 불꽃, 처치 파편, 폭발, 그을음.
## CannonRun.vfx 시그널을 받아 가벼운 CPU 파티클을 MultiMesh 로 그립니다. 시뮬레이션 상태는 읽기만 하고
## 난수도 따로 쓰므로 전투 결과(밸런스)에는 영향이 없습니다.
## 그래픽 품질(Settings.quality)에 따라 파티클 수와 빛 효과를 줄입니다: 낮음 45%, 보통 75%(점광원 없음), 높음 100%.

const PX: float = RunView3D.PX
const ADD_SHADER: Shader = preload("res://assets/shaders/vfx_add.gdshader")
const SOFT_SHADER: Shader = preload("res://assets/shaders/vfx_soft.gdshader")
const PUFF_SHADER: Shader = preload("res://assets/shaders/vfx_puff.gdshader")

enum Orient { BILLBOARD, STREAK, GROUND, MESH }

## 기본 대포 탄 색 (진화하면 차체 색으로 물듦)
const BULLET_COL: Color = Color(1.0, 0.66, 0.26)
const BULLET_HEAD: Color = Color(1.0, 0.93, 0.75)
const CRIT_COL: Color = Color(1.0, 0.32, 0.16)
const SPLINTER_COL: Color = Color(0.8, 0.55, 1.0)
const BULLET_Y: float = 0.6 ## 탄이 나는 높이 (m)


class Layer:
	var mm: MultiMesh
	var orient: int = 0
	var cap: int = 0
	var gravity: float = 0.0 ## 아래로 당기는 가속 (음수면 떠오름)
	var drag: float = 0.0 ## 초당 속도 감쇠
	var bounce: bool = false ## 바닥에서 튐
	var size_exp: float = 1.0 ## 크기 변화 곡선 (작을수록 처음에 빨리 커짐, 클수록 끝에 몰림)
	var col_exp: float = 1.0 ## 색 변화 곡선
	var pop: bool = false ## 끝에서 쪼그라들며 사라짐 (불투명 로우폴리 연기·불덩이)
	var n: int = 0
	var pos: PackedVector3Array = PackedVector3Array()
	var vel: PackedVector3Array = PackedVector3Array()
	var axis: PackedVector3Array = PackedVector3Array() ## STREAK: 고정 방향·길이(0이면 속도 방향) / MESH: 회전축 / GROUND: x = 각도
	var life: PackedFloat32Array = PackedFloat32Array()
	var max_life: PackedFloat32Array = PackedFloat32Array()
	var size0: PackedFloat32Array = PackedFloat32Array()
	var size1: PackedFloat32Array = PackedFloat32Array()
	var spin: PackedFloat32Array = PackedFloat32Array() ## STREAK: 잔상 시간(초) / MESH: 회전 속도
	var emit: PackedFloat32Array = PackedFloat32Array()
	var col0: PackedColorArray = PackedColorArray()
	var col1: PackedColorArray = PackedColorArray()
	var buf: PackedFloat32Array = PackedFloat32Array() ## MultiMesh 버퍼 (변환 12 + 색 4 [+ 사용자 4])
	var stride: int = 16

	func alloc(c: int) -> void:
		cap = c
		pos.resize(c)
		vel.resize(c)
		axis.resize(c)
		life.resize(c)
		max_life.resize(c)
		size0.resize(c)
		size1.resize(c)
		spin.resize(c)
		emit.resize(c)
		col0.resize(c)
		col1.resize(c)
		mm.instance_count = c
		mm.visible_instance_count = 0
		stride = 20 if mm.use_custom_data else 16
		buf.resize(c * stride)


var view: RunView3D
var run: CannonRun
var rng: RandomNumberGenerator = RandomNumberGenerator.new() ## 시뮬레이션 난수와 분리

var _dot: Layer ## 가산 발광 점 (섬광, 탄 머리)
var _star: Layer ## 네 갈래 별빛 (총구, 치명타)
var _streak: Layer ## 불꽃 줄기, 총구 화염
var _floor_flash: Layer ## 폭발 바닥 섬광
var _scorch: Layer ## 그을음 자국
var _puff: Layer ## 연기와 불덩이 (로우폴리)
var _chunk: Layer ## 처치 파편, 흙 조각
var _casing: Layer ## 탄피
var _trail_mm: MultiMesh ## 탄 꼬리 (매 프레임 탄 목록에서 다시 그림)
var _head_mm: MultiMesh ## 탄 머리 발광
var _trail_buf: PackedFloat32Array = PackedFloat32Array()
var _head_buf: PackedFloat32Array = PackedFloat32Array()
var _muzzle_light: OmniLight3D
var _boom_light: OmniLight3D
var _cam_basis: Basis = Basis.IDENTITY
var _smoke_cd: float = 0.0
var _casing_cd: float = 0.0
var _quality: int = 2
var _mult: float = 1.0
## 한 프레임에 새로 만드는 이펙트 수 상한 (후반 무리에서 수백 번의 명중·처치가 몰려도 프레임이 버티게).
## 상한을 넘은 사건은 이펙트 없이 지나갑니다. 품질 배율(_mult)을 곱해 씁니다.
const BUDGET: Dictionary = {&"muzzle": 3, &"hit": 10, &"kill": 6, &"explode": 4, &"rail": 2}
var _budget: Dictionary = {}
## 연쇄 폭발 모듈 폭발 한 번의 화면 흔들림, 그리고 연쇄로 쌓여도 넘지 않는 상한 (흔들림 세기 0 ~ 1)
const CHAIN_SHAKE: float = 0.2
const CHAIN_SHAKE_CAP: float = 0.35


func _ready() -> void:
	rng.randomize()
	var quad: QuadMesh = QuadMesh.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2.ONE
	var ico: Mesh = _make_icosa()
	_dot = _layer(quad, _add_mat(0, 2.2), Orient.BILLBOARD, 260)
	_star = _layer(quad, _add_mat(2, 2.6), Orient.BILLBOARD, 80)
	_streak = _layer(quad, _add_mat(1, 2.4), Orient.STREAK, 420)
	_streak.gravity = 22.0
	_streak.drag = 1.5
	_floor_flash = _layer(plane, _add_mat(0, 1.6), Orient.GROUND, 40)
	_floor_flash.size_exp = 0.4
	var soft: ShaderMaterial = ShaderMaterial.new()
	soft.shader = SOFT_SHADER
	_scorch = _layer(plane, soft, Orient.GROUND, 48)
	_scorch.col_exp = 3.0
	var puff_mat: ShaderMaterial = ShaderMaterial.new()
	puff_mat.shader = PUFF_SHADER
	_puff = _layer(ico, puff_mat, Orient.MESH, 220, true)
	_puff.gravity = -1.6
	_puff.drag = 2.2
	_puff.size_exp = 0.35
	_puff.pop = true
	var chunk_mat: StandardMaterial3D = StandardMaterial3D.new()
	chunk_mat.vertex_color_use_as_albedo = true
	chunk_mat.roughness = 0.85
	chunk_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	_chunk = _layer(ico, chunk_mat, Orient.MESH, 220)
	_chunk.gravity = 28.0
	_chunk.drag = 0.4
	_chunk.bounce = true
	_chunk.size_exp = 5.0
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.8
	cyl.radial_segments = 6
	cyl.rings = 1
	var brass: StandardMaterial3D = StandardMaterial3D.new()
	brass.vertex_color_use_as_albedo = true
	brass.metallic = 0.7
	brass.roughness = 0.35
	_casing = _layer(cyl, brass, Orient.MESH, 48)
	_casing.gravity = 26.0
	_casing.bounce = true
	_casing.size_exp = 6.0
	# 탄: 꼬리(줄기) + 머리(점)
	_trail_mm = _layer(quad, _add_mat(1, 2.2), Orient.STREAK, 1).mm
	_head_mm = _layer(quad, _add_mat(0, 2.6), Orient.BILLBOARD, 1).mm
	_trail_mm.instance_count = RunView3D.MAX_BULLETS
	_head_mm.instance_count = RunView3D.MAX_BULLETS
	_muzzle_light = _light(Color(1.0, 0.72, 0.4))
	_boom_light = _light(Color(1.0, 0.55, 0.25))
	_apply_quality()
	Settings.changed.connect(_apply_quality)


func _apply_quality() -> void:
	_quality = clampi(Settings.quality, 0, 2)
	_mult = [0.45, 0.75, 1.0][_quality]
	if _quality < 2:
		_muzzle_light.visible = false
		_boom_light.visible = false


func _light(c: Color) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = c
	l.light_energy = 0.0
	l.omni_range = 5.0
	l.shadow_enabled = false
	l.visible = false
	add_child(l)
	return l


func _add_mat(shape: int, energy: float) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = ADD_SHADER
	m.set_shader_parameter("shape", shape)
	m.set_shader_parameter("energy", energy)
	return m


func _layer(mesh: Mesh, mat: Material, orient: int, cap: int, custom: bool = false) -> Layer:
	var l: Layer = Layer.new()
	l.orient = orient
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = custom
	mm.mesh = mesh
	l.mm = mm
	l.alloc(cap)
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 화면 어디서든 보이도록 넉넉한 경계 (파티클이 움직여도 잘리지 않게)
	mmi.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 80, 400))
	add_child(mmi)
	return l


## 면 법선이 평평한 20면체 (로우폴리 연기·파편용, 반경 1)
func _make_icosa() -> Mesh:
	var t: float = (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var f: Array[int] = [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in range(0, f.size(), 3):
		# 바깥을 향하도록 감는 방향을 맞춤 (Godot 은 시계 방향이 앞면)
		st.add_vertex(v[f[i]].normalized())
		st.add_vertex(v[f[i + 2]].normalized())
		st.add_vertex(v[f[i + 1]].normalized())
	st.generate_normals()
	return st.commit()


# =====================================================================
# 사건 → 이펙트
# =====================================================================

func on_event(kind: StringName, pos: Vector2, dir: Vector2, size: float, color: Color) -> void:
	if not view.is_processing():
		return # 헤드리스 봇 시뮬레이션: 그리지 않음
	var group: StringName = &"hit" if kind == &"hit_crit" else (&"muzzle" if kind == &"muzzle_heavy" else (&"explode" if kind == &"explode_chain" else kind))
	var left: int = int(_budget.get(group, 0))
	if left <= 0:
		return
	_budget[group] = left - 1
	match kind:
		&"muzzle": _muzzle(dir, false)
		&"muzzle_heavy": _muzzle(dir, true)
		&"hit": _hit(pos, dir, size, false)
		&"hit_crit": _hit(pos, dir, size, true)
		&"kill": _kill(pos, size, color)
		&"explode": _explode(pos, size, color)
		&"explode_chain": _explode(pos, size, color, true)
		&"rail": _rail(pos, dir, size, color)


func _count(n: int) -> int:
	return maxi(1, int(round(float(n) * _mult)))


func _rand_unit() -> Vector3:
	var z: float = rng.randf_range(-1.0, 1.0)
	var a: float = rng.randf() * TAU
	var r: float = sqrt(1.0 - z * z)
	return Vector3(r * cos(a), z, r * sin(a))


func _muzzle(dir2: Vector2, heavy: bool) -> void:
	var d: Vector3 = Vector3(dir2.x, 0.0, dir2.y).normalized()
	var tip: Vector3 = view.muzzle_world(d)
	var k: float = 1.45 if heavy else 1.0
	var hot: Color = Color(1.0, 0.86, 0.55, 1.0)
	var fade: Color = Color(1.0, 0.45, 0.15, 0.0)
	_spawn(_star, tip + d * 0.15, Vector3.ZERO, 0.07, 1.25 * k, 0.8 * k, hot, fade)
	_spawn(_dot, tip + d * 0.3, Vector3.ZERO, 0.08, 1.4 * k, 0.9 * k, Color(1.0, 0.7, 0.35, 0.9), fade)
	# 앞으로 뿜는 화염 세 갈래
	_spawn(_streak, tip + d * 1.5 * k, Vector3.ZERO, 0.06, 0.55 * k, 0.35 * k, hot, fade, d * 1.5 * k)
	var side: Vector3 = Vector3(-d.z, 0.0, d.x)
	for s in [-1.0, 1.0]:
		var dd: Vector3 = (d + side * 0.55 * s).normalized()
		_spawn(_streak, tip + dd * 0.7 * k, Vector3.ZERO, 0.05, 0.3 * k, 0.2 * k, hot, fade, dd * 0.7 * k)
	for i in _count(4 if heavy else 3):
		var v: Vector3 = (d + _rand_unit() * 0.45).normalized() * rng.randf_range(12.0, 22.0)
		_spawn(_streak, tip, v, rng.randf_range(0.1, 0.18), 0.07, 0.04, Color(1, 0.9, 0.6, 1), Color(1, 0.4, 0.1, 0), Vector3.ZERO, 0.022)
	if _smoke_cd <= 0.0:
		_smoke_cd = 0.07
		for i in _count(3 if heavy else 2):
			var v: Vector3 = d * rng.randf_range(1.5, 3.5) * k + _rand_unit() * 0.6 + Vector3(0, 0.6, 0)
			_spawn(_puff, tip + d * 0.25, v, rng.randf_range(0.45, 0.7) * k, 0.14 * k, rng.randf_range(0.32, 0.42) * k,
					Color(0.93, 0.92, 0.88), Color(0.72, 0.72, 0.7), _rand_unit(), 0.0)
	if _casing_cd <= 0.0:
		_casing_cd = 0.06
		var c: Vector3 = Vector3(0.0, view.muzzle_world(d).y + 0.1, 0.0) - d * 0.2
		var v: Vector3 = side * rng.randf_range(2.5, 4.0) + Vector3(0, rng.randf_range(4.0, 6.0), 0) - d * rng.randf_range(0.5, 1.5)
		var brass: Color = Color(0.95, 0.72, 0.3)
		_spawn(_casing, c + side * 0.5, v, rng.randf_range(1.3, 1.8), 0.11 * k, 0.03, brass, brass, _rand_unit(), rng.randf_range(12.0, 20.0))
	if _quality >= 2:
		_muzzle_light.position = tip + Vector3(0, 0.3, 0)
		_muzzle_light.light_energy = 3.5 * k
		_muzzle_light.omni_range = 5.0 * k
		_muzzle_light.visible = true
	view.recoil(1.0 if not heavy else 1.4)


## 지속 레이저 한 줄기의 파티클 (RunView3D._draw_beams 가 매 프레임 부름).
## 결정 앞 충전 빛, 명중점 빛과 튀는 불꽃, 광선을 따라 떠오르는 반짝이. dt 가 0(멈춤)이면 새로 만들지 않습니다.
var _laser_acc: float = 0.0
func laser_beam(a: Vector3, b: Vector3, color: Color, boost: float, dt: float) -> void:
	if dt <= 0.0:
		return
	var hot: Color = color.lightened(0.55)
	var fade: Color = Color(color.r, color.g, color.b, 0.0)
	var pulse: float = 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.02)
	_spawn(_dot, a, Vector3.ZERO, 0.06, 0.45 * pulse * boost, 0.38 * boost, Color(hot.r, hot.g, hot.b, 0.9), fade)
	_spawn(_dot, b, Vector3.ZERO, 0.06, 0.55 * pulse * boost, 0.45 * boost, Color(hot.r, hot.g, hot.b, 0.85), fade)
	_laser_acc += dt * 36.0 * _mult
	while _laser_acc >= 1.0:
		_laser_acc -= 1.0
		var v: Vector3 = (_rand_unit() + Vector3(0, 0.7, 0)).normalized() * rng.randf_range(4.0, 9.0)
		_spawn(_streak, b, v, rng.randf_range(0.15, 0.3), 0.07, 0.03, hot, fade, Vector3.ZERO, 0.03)
		var p: Vector3 = a.lerp(b, rng.randf())
		_spawn(_dot, p + _rand_unit() * 0.1, Vector3(0, rng.randf_range(0.4, 1.0), 0) + _rand_unit() * 0.25,
				rng.randf_range(0.3, 0.6), 0.16, 0.0, Color(hot.r, hot.g, hot.b, 0.9), fade)


## 레일건 발사: 포구 섬광, 바닥 충격파, 광선을 따라 흩어지는 잔광, 화면 흔들림 (광선 띠는 RunView3D 가 그림)
func _rail(pos2: Vector2, dir2: Vector2, half_w: float, color: Color) -> void:
	var d: Vector3 = Vector3(dir2.x, 0.0, dir2.y).normalized()
	var tip: Vector3 = view.muzzle_world(d)
	var hot: Color = color.lightened(0.5)
	var fade: Color = Color(color.r, color.g, color.b, 0.0)
	_spawn(_star, tip, Vector3.ZERO, 0.14, 1.7, 1.0, hot, fade)
	_spawn(_dot, tip, Vector3.ZERO, 0.2, 1.3, 0.7, Color(1, 1, 1, 0.8), fade)
	# 바닥에 퍼지는 충격파
	_spawn(_floor_flash, Vector3(tip.x, 0.07, tip.z), Vector3.ZERO, 0.4, 0.6, 5.0, Color(hot.r, hot.g, hot.b, 0.9), fade, Vector3(rng.randf() * TAU, 0, 0))
	var side: Vector3 = Vector3(-d.z, 0.0, d.x)
	for i in _count(10):
		var v: Vector3 = (side * rng.randf_range(-1.0, 1.0) + d * rng.randf_range(0.1, 0.6) + Vector3(0, rng.randf_range(0.0, 0.4), 0)).normalized() * rng.randf_range(8.0, 16.0)
		_spawn(_streak, tip + d * 0.3, v, rng.randf_range(0.12, 0.22), 0.08, 0.04, hot, fade, Vector3.ZERO, 0.02)
	# 광선 길을 따라 남는 잔광: 옆으로 번지며 떠오르다 사라짐
	var far: Vector3 = view.to_world(pos2 + dir2 * run.get_stat("range"), 0.55)
	var hw: float = half_w * PX
	for i in _count(28):
		var p: Vector3 = tip.lerp(far, rng.randf())
		var s: float = rng.randf_range(-1.0, 1.0)
		var v: Vector3 = side * s * rng.randf_range(0.5, 2.0) + Vector3(0, rng.randf_range(0.3, 1.2), 0)
		_spawn(_dot, p + side * s * hw * 0.6, v, rng.randf_range(0.4, 0.8), rng.randf_range(0.2, 0.38), 0.0, Color(hot.r, hot.g, hot.b, 0.6), fade)
	if _quality >= 2:
		_muzzle_light.position = tip + Vector3(0, 0.3, 0)
		_muzzle_light.light_color = hot
		_muzzle_light.light_energy = 6.0
		_muzzle_light.omni_range = 8.0
		_muzzle_light.visible = true
	view.shake(0.35)


func _hit(pos2: Vector2, dir2: Vector2, size: float, crit: bool) -> void:
	var p: Vector3 = view.to_world(pos2, BULLET_Y)
	var d: Vector3 = Vector3(dir2.x, 0.0, dir2.y).normalized()
	var small: bool = size < 3.5 # 분열탄 파편
	var k: float = 0.6 if small else (1.5 if crit else 1.0)
	_spawn(_dot, p, Vector3.ZERO, 0.09, 1.0 * k, 0.6 * k, Color(1.0, 0.9, 0.65, 1.0), Color(1.0, 0.5, 0.2, 0.0))
	if crit:
		_spawn(_star, p, Vector3.ZERO, 0.12, 1.8, 1.0, Color(1.0, 0.55, 0.3, 1.0), Color(1.0, 0.2, 0.1, 0.0))
	var n: int = 2 if small else (9 if crit else 5)
	for i in _count(n):
		var v: Vector3 = (-d + _rand_unit() * 0.95).normalized() * rng.randf_range(6.0, 14.0) * (1.2 if crit else 1.0)
		v.y = absf(v.y) + rng.randf_range(1.0, 4.0)
		var c0: Color = Color(1.0, 0.95, 0.65, 1.0) if not crit else Color(1.0, 0.7, 0.4, 1.0)
		_spawn(_streak, p, v, rng.randf_range(0.16, 0.3), 0.075, 0.04, c0, Color(1.0, 0.35, 0.08, 0.0), Vector3.ZERO, 0.03)


func _kill(pos2: Vector2, radius_px: float, col: Color) -> void:
	var r: float = maxf(0.25, radius_px * PX)
	var c: Vector3 = view.to_world(pos2, r * 0.7)
	_spawn(_dot, c, Vector3.ZERO, 0.1, r * 2.4, r * 1.6, Color(1, 1, 1, 0.55), Color(1, 0.9, 0.7, 0.0))
	var light: Color = col.lerp(Color.WHITE, 0.45)
	for i in _count(4):
		var o: Vector3 = _rand_unit() * r * 0.4
		var v: Vector3 = Vector3(o.x, absf(o.y), o.z).normalized() * rng.randf_range(1.5, 3.0) + Vector3(0, 0.8, 0)
		_spawn(_puff, c + o, v, rng.randf_range(0.3, 0.45), r * 0.3, r * rng.randf_range(0.6, 0.8), light, col.lerp(Color.WHITE, 0.7), _rand_unit(), 0.3)
	for i in _count(8):
		var v: Vector3 = _rand_unit()
		v.y = absf(v.y) * 0.6 + 0.4
		v = v.normalized() * rng.randf_range(3.0, 7.0) * clampf(r, 0.5, 1.5) + Vector3(0, rng.randf_range(2.0, 5.0), 0)
		var cc: Color = col.darkened(rng.randf_range(0.0, 0.35))
		_spawn(_chunk, c + _rand_unit() * r * 0.3, v, rng.randf_range(0.7, 1.1), r * rng.randf_range(0.2, 0.32), 0.0, cc, cc, _rand_unit(), rng.randf_range(8.0, 16.0))
	if radius_px > 60.0: # 보스는 크게 한 번 터짐
		_explode(pos2, radius_px * 1.4, Color())


## chain: 연쇄 폭발 모듈의 폭발. 자주·연달아 터지므로 화면 흔들림을 약하게 하고 쌓이는 상한을 둠
func _explode(pos2: Vector2, radius_px: float, _col: Color, chain: bool = false) -> void:
	var r: float = maxf(0.4, radius_px * PX)
	var g: Vector3 = view.to_world(pos2, 0.0)
	_spawn(_floor_flash, g + Vector3(0, 0.06, 0), Vector3.ZERO, 0.2, r * 1.2, r * 2.4, Color(1.0, 0.7, 0.35, 1.0), Color(1.0, 0.4, 0.1, 0.0), Vector3(rng.randf() * TAU, 0, 0))
	_spawn(_dot, g + Vector3(0, r * 0.45, 0), Vector3.ZERO, 0.13, r * 2.2, r * 1.4, Color(1.0, 0.95, 0.8, 1.0), Color(1.0, 0.5, 0.15, 0.0))
	_spawn(_scorch, g + Vector3(0, 0.035, 0), Vector3.ZERO, 5.0, r * 1.5, r * 1.6, Color(0.07, 0.05, 0.04, 0.55), Color(0.07, 0.05, 0.04, 0.0), Vector3(rng.randf() * TAU, 0, 0))
	# 불덩이: 하얗게 달아올랐다가 주황 → 검붉게 식음
	for i in _count(6):
		var o: Vector3 = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * r * 0.35
		var v: Vector3 = Vector3(o.x, 0, o.z) * 2.5 + Vector3(0, rng.randf_range(0.8, 1.6) * r, 0)
		_spawn(_puff, g + o + Vector3(0, r * 0.25, 0), v, rng.randf_range(0.32, 0.5), r * 0.25, r * rng.randf_range(0.4, 0.55),
				Color(1.0, 0.82, 0.35), Color(0.85, 0.28, 0.08), _rand_unit(), 2.5)
	# 검은 연기: 천천히 피어오름
	for i in _count(4):
		var o: Vector3 = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * r * 0.45
		var v: Vector3 = Vector3(o.x, 0, o.z) * 1.2 + Vector3(0, rng.randf_range(0.6, 1.4), 0)
		_spawn(_puff, g + o + Vector3(0, r * 0.3, 0), v, rng.randf_range(0.9, 1.4), r * 0.18, r * rng.randf_range(0.38, 0.5),
				Color(0.36, 0.34, 0.33), Color(0.62, 0.6, 0.58), _rand_unit(), 0.0)
	for i in _count(14):
		var v: Vector3 = _rand_unit()
		v.y = absf(v.y) * 0.8 + 0.2
		v = v.normalized() * rng.randf_range(5.0, 9.0) * clampf(r, 0.6, 2.5)
		_spawn(_streak, g + Vector3(0, r * 0.3, 0), v, rng.randf_range(0.3, 0.55), 0.09, 0.05, Color(1.0, 0.9, 0.55, 1.0), Color(1.0, 0.35, 0.05, 0.0), Vector3.ZERO, 0.035)
	for i in _count(6):
		var v: Vector3 = _rand_unit()
		v = Vector3(v.x, 0, v.z).normalized() * rng.randf_range(2.0, 5.0) + Vector3(0, rng.randf_range(5.0, 9.0), 0)
		var dirt: Color = Color(0.42, 0.32, 0.2).darkened(rng.randf_range(0.0, 0.3))
		_spawn(_chunk, g + Vector3(0, 0.2, 0), v, rng.randf_range(0.8, 1.2), rng.randf_range(0.1, 0.2) * clampf(r, 0.8, 2.0), 0.0, dirt, dirt, _rand_unit(), rng.randf_range(6.0, 14.0))
	if _quality >= 2:
		_boom_light.position = g + Vector3(0, r * 0.8, 0)
		_boom_light.light_energy = 6.0
		_boom_light.omni_range = r * 3.5
		_boom_light.visible = true
	if chain:
		view.shake_capped(CHAIN_SHAKE, CHAIN_SHAKE_CAP)
	else:
		view.shake(clampf(r * 0.12, 0.15, 0.6))


# =====================================================================
# 파티클
# =====================================================================

func _spawn(l: Layer, p: Vector3, v: Vector3, life: float, s0: float, s1: float, c0: Color, c1: Color, ax: Vector3 = Vector3.ZERO, sp: float = 0.0) -> void:
	if l.n >= l.cap:
		return
	var i: int = l.n
	l.n += 1
	l.pos[i] = p
	l.vel[i] = v
	l.axis[i] = ax
	l.life[i] = life
	l.max_life[i] = life
	l.size0[i] = s0
	l.size1[i] = s1
	l.spin[i] = sp
	l.emit[i] = maxf(0.0, sp) if l == _puff else 0.0
	l.col0[i] = c0
	l.col1[i] = c1


## dt: 시뮬레이션 배속을 반영한 시간 (카드 선택 중에는 0이라 이펙트가 멈춤)
func update(dt: float) -> void:
	_cam_basis = view.camera.global_transform.basis
	_smoke_cd -= dt
	_casing_cd -= dt
	for k in BUDGET:
		_budget[k] = maxi(1, int(ceil(float(BUDGET[k]) * _mult)))
	for l in [_dot, _star, _streak, _floor_flash, _scorch, _puff, _chunk, _casing]:
		_update_layer(l, dt)
	var lights_on: bool = _quality >= 2
	for li in [_muzzle_light, _boom_light]:
		var ol: OmniLight3D = li
		if ol.visible:
			ol.light_energy *= exp(-dt * (40.0 if ol == _muzzle_light else 12.0))
			if ol.light_energy < 0.05 or not lights_on:
				ol.visible = false
	_update_bullets()


## 살아 있는 파티클을 움직이고 앞쪽으로 모은 뒤(죽은 것은 건너뜀), MultiMesh 버퍼를 한 번에 씁니다.
## 인스턴스마다 set_instance_* 를 부르는 것보다 훨씬 쌉니다. 배열은 지역 변수로 꺼내 쓰고 끝에 되돌려 놓습니다.
func _update_layer(l: Layer, dt: float) -> void:
	if l.n == 0:
		if l.mm.visible_instance_count != 0:
			l.mm.visible_instance_count = 0
		return
	var pos: PackedVector3Array = l.pos
	var vel: PackedVector3Array = l.vel
	var axis: PackedVector3Array = l.axis
	var life: PackedFloat32Array = l.life
	var ml: PackedFloat32Array = l.max_life
	var s0: PackedFloat32Array = l.size0
	var s1: PackedFloat32Array = l.size1
	var spin: PackedFloat32Array = l.spin
	var emit: PackedFloat32Array = l.emit
	var c0: PackedColorArray = l.col0
	var c1: PackedColorArray = l.col1
	var buf: PackedFloat32Array = l.buf
	var stride: int = l.stride
	var custom: bool = stride == 20
	var damp: float = exp(-l.drag * dt)
	var g: float = l.gravity * dt
	var orient: int = l.orient
	var bounce: bool = l.bounce
	var sx: float = l.size_exp
	var pop: bool = l.pop
	var cx: float = l.col_exp
	var w: int = 0
	for i in l.n:
		var lf: float = life[i] - dt
		if lf <= 0.0:
			continue
		var v: Vector3 = vel[i]
		v.y -= g
		v *= damp
		var p: Vector3 = pos[i] + v * dt
		var sp: float = spin[i]
		if bounce and p.y < 0.05:
			p.y = 0.05
			if v.y < 0.0:
				v.y = -v.y * 0.35
				v.x *= 0.55
				v.z *= 0.55
				sp *= 0.6
		var mx: float = ml[i]
		var ax: Vector3 = axis[i]
		pos[w] = p
		vel[w] = v
		axis[w] = ax
		life[w] = lf
		ml[w] = mx
		s0[w] = s0[i]
		s1[w] = s1[i]
		spin[w] = sp
		emit[w] = emit[i]
		c0[w] = c0[i]
		c1[w] = c1[i]
		var t: float = 1.0 - lf / mx
		var s: float = lerpf(s0[w], s1[w], pow(t, sx))
		if pop:
			s *= 1.0 - t * t * t
		var c: Color = c0[w].lerp(c1[w], pow(t, cx))
		var xf: Transform3D
		match orient:
			Orient.BILLBOARD:
				xf = Transform3D(_billboard(s), p)
			Orient.STREAK:
				var d: Vector3 = ax
				if d == Vector3.ZERO:
					d = v * sp
					if d.length_squared() < 0.0001:
						d = Vector3(0.01, 0, 0)
				xf = _streak_xform(p, d, s)
			Orient.GROUND:
				xf = Transform3D(Basis(Vector3.UP, ax.x).scaled(Vector3.ONE * s), p)
			_:
				var rot_ax: Vector3 = ax.normalized() if ax != Vector3.ZERO else Vector3.UP
				xf = Transform3D(Basis(rot_ax, sp * (mx - lf)).scaled(Vector3(s, s * 0.8, s * 0.9)), p)
		var o: int = w * stride
		var xb: Basis = xf.basis
		buf[o] = xb.x.x
		buf[o + 1] = xb.y.x
		buf[o + 2] = xb.z.x
		buf[o + 3] = xf.origin.x
		buf[o + 4] = xb.x.y
		buf[o + 5] = xb.y.y
		buf[o + 6] = xb.z.y
		buf[o + 7] = xf.origin.y
		buf[o + 8] = xb.x.z
		buf[o + 9] = xb.y.z
		buf[o + 10] = xb.z.z
		buf[o + 11] = xf.origin.z
		buf[o + 12] = c.r
		buf[o + 13] = c.g
		buf[o + 14] = c.b
		buf[o + 15] = c.a
		if custom:
			buf[o + 16] = emit[w] * (1.0 - t)
		w += 1
	l.n = w
	l.pos = pos
	l.vel = vel
	l.axis = axis
	l.life = life
	l.max_life = ml
	l.size0 = s0
	l.size1 = s1
	l.spin = spin
	l.emit = emit
	l.col0 = c0
	l.col1 = c1
	l.buf = buf
	l.mm.buffer = buf
	l.mm.visible_instance_count = w


func _billboard(s: float) -> Basis:
	return Basis(_cam_basis.x * s, _cam_basis.y * s, _cam_basis.z * s)


## 머리가 p 에 오고 꼬리가 d 반대쪽으로 뻗는, 카메라를 향한 길쭉한 판
func _streak_xform(head: Vector3, d: Vector3, width: float) -> Transform3D:
	var view_z: Vector3 = _cam_basis.z
	var across: Vector3 = view_z.cross(d)
	if across.length_squared() < 0.000001:
		across = _cam_basis.x
	across = across.normalized() * width
	var normal: Vector3 = d.cross(across).normalized()
	return Transform3D(Basis(d, across, normal), head - d * 0.5)


## 탄: 대포에서 나온 탄환마다 발광 머리와 꼬리를 그립니다 (박격포 포탄은 RunView3D 가 그림)
func _update_bullets() -> void:
	var n: int = mini(run.bullets.size(), RunView3D.MAX_BULLETS)
	var tint: Color = BULLET_COL
	var head_c: Color = BULLET_HEAD
	if run.evolution != "" or run.chassis.id != "basic":
		tint = run.cannon_color().lerp(Color.WHITE, 0.25)
		head_c = tint.lerp(Color.WHITE, 0.6)
	if _trail_buf.size() != _trail_mm.instance_count * 16:
		_trail_buf.resize(_trail_mm.instance_count * 16)
		_head_buf.resize(_head_mm.instance_count * 16)
	var tb: PackedFloat32Array = _trail_buf
	var hb: PackedFloat32Array = _head_buf
	var mdist: float = view.muzzle_dist()
	var muzzle_y: float = view.muzzle_world(Vector3.RIGHT).y
	for i in n:
		var b: CannonRun.Bullet = run.bullets[i]
		var from_c: Vector2 = b.pos - CannonRun.CANNON_POS
		var dist_m: float = from_c.length() * PX
		# 포구 높이에서 나와 탄도 높이로 내려앉음
		var y: float = lerpf(muzzle_y, BULLET_Y, clampf((dist_m - mdist) / 5.0, 0.0, 1.0))
		var p: Vector3 = view.to_world(b.pos, y)
		var vel: Vector3 = Vector3(b.vel.x, 0.0, b.vel.y) * PX
		var spd: float = vel.length()
		var dir: Vector3 = vel / spd if spd > 0.001 else Vector3.RIGHT
		var w: float
		var c: Color
		var hc: Color
		var trail: float
		if not b.primary:
			w = 0.16
			c = SPLINTER_COL
			hc = SPLINTER_COL.lerp(Color.WHITE, 0.5)
			trail = spd * 0.03
		else:
			w = (0.34 if b.crit else 0.24) * clampf(b.radius / 4.0, 0.7, 1.8)
			c = CRIT_COL if b.crit else tint
			hc = Color(1.0, 0.8, 0.6) if b.crit else head_c
			trail = minf(spd * 0.05, maxf(0.0, dist_m - mdist * 0.6))
		trail = maxf(trail, w)
		var o: int = i * 16
		var xf: Transform3D
		var col: Color
		var xb: Basis
		xf = _streak_xform(p, dir * trail, w)
		col = Color(c.r, c.g, c.b, 0.95)
		xb = xf.basis
		tb[o] = xb.x.x
		tb[o + 1] = xb.y.x
		tb[o + 2] = xb.z.x
		tb[o + 3] = xf.origin.x
		tb[o + 4] = xb.x.y
		tb[o + 5] = xb.y.y
		tb[o + 6] = xb.z.y
		tb[o + 7] = xf.origin.y
		tb[o + 8] = xb.x.z
		tb[o + 9] = xb.y.z
		tb[o + 10] = xb.z.z
		tb[o + 11] = xf.origin.z
		tb[o + 12] = col.r
		tb[o + 13] = col.g
		tb[o + 14] = col.b
		tb[o + 15] = col.a
		xf = Transform3D(_billboard(w * 2.6), p)
		col = Color(hc.r, hc.g, hc.b, 1.0)
		xb = xf.basis
		hb[o] = xb.x.x
		hb[o + 1] = xb.y.x
		hb[o + 2] = xb.z.x
		hb[o + 3] = xf.origin.x
		hb[o + 4] = xb.x.y
		hb[o + 5] = xb.y.y
		hb[o + 6] = xb.z.y
		hb[o + 7] = xf.origin.y
		hb[o + 8] = xb.x.z
		hb[o + 9] = xb.y.z
		hb[o + 10] = xb.z.z
		hb[o + 11] = xf.origin.z
		hb[o + 12] = col.r
		hb[o + 13] = col.g
		hb[o + 14] = col.b
		hb[o + 15] = col.a
	_trail_buf = tb
	_head_buf = hb
	if n > 0:
		_trail_mm.buffer = tb
		_head_mm.buffer = hb
	_trail_mm.visible_instance_count = n
	_head_mm.visible_instance_count = n
