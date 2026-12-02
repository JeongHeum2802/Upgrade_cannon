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
const GROUND_SHADER: Shader = preload("res://assets/shaders/vfx_ground.gdshader")
const BOLT_SHADER: Shader = preload("res://assets/shaders/vfx_bolt.gdshader")
const SHELL_SHADER: Shader = preload("res://assets/shaders/vfx_shell.gdshader")
const DRONE_MODEL: String = "drone"

enum Orient { BILLBOARD, STREAK, GROUND, MESH }

## 기본 대포 탄 색 (진화하면 차체 색으로 물듦)
const BULLET_COL: Color = Color(1.0, 0.66, 0.26)
const BULLET_HEAD: Color = Color(1.0, 0.93, 0.75)
const CRIT_COL: Color = Color(1.0, 0.32, 0.16)
const SPLINTER_COL: Color = Color(0.8, 0.55, 1.0)
const MISSILE_COL: Color = Color(0.45, 0.88, 1.0)
const BURST_COL: Color = Color(1.0, 0.38, 0.14)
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
	var raw_emit: bool = false ## 사용자 값 r 을 나이에 따라 줄이지 않고 그대로 씀 (바닥 무늬의 진행도)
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
var _flame: Layer ## 낮은 세기 가산 점 (불꽃 혀: 밝은 바닥 위에서도 하얗게 날아가지 않게)
var _blob: Layer ## 불투명 둥근 점 (진한 색이 필요한 불꽃 몸통, 산성 거품)
var _ground: Layer ## 바닥 발광 무늬 (충격파, 서리 별, 전기 고리 …, 한 번 퍼지고 사라짐)
var _sus_ground: Layer ## 지속 바닥 무늬 (매 프레임 상태에서 다시 그림: 소용돌이, 조준경, 방벽 …)
var _sus_dot: Layer ## 지속 발광 점 (드론 불빛, 미끼 신호기 핵)
var _sus_streak: Layer ## 지속 줄기 (떨어지는 집중 포격 포탄)
var _ice: Layer ## 얼어붙은 적을 감싼 얼음 결정 (지속)
var _sustained: Array = []
var _bolt_im: ImmediateMesh ## 번개 줄기 (꺾인 띠)
var _bolts: Array[Dictionary] = [] ## {a, b, life, max_life, col, w, seed}
var _shield: MeshInstance3D ## 긴급 수리 방어막
var _shield_mat: ShaderMaterial
var _pillar: MeshInstance3D ## 미끼 신호기 빛기둥
var _pillar_mat: ShaderMaterial
var _drones: Array[Node3D] = []
var _drone_mesh: Mesh
var _status_acc: Dictionary = {} ## 상태 이상 파티클 누적 (종류 → 소수)
var _pulse_cd: float = 0.0
var _time: float = 0.0
var _dt: float = 0.0
var _muzzle_light: OmniLight3D
var _boom_light: OmniLight3D
var _cam_basis: Basis = Basis.IDENTITY
var _smoke_cd: float = 0.0
var _casing_cd: float = 0.0
var _quality: int = 2
var _mult: float = 1.0
## 한 프레임에 새로 만드는 이펙트 수 상한 (후반 무리에서 수백 번의 명중·처치가 몰려도 프레임이 버티게).
## 상한을 넘은 사건은 이펙트 없이 지나갑니다. 품질 배율(_mult)을 곱해 씁니다.
const BUDGET: Dictionary = {&"muzzle": 3, &"hit": 10, &"kill": 6, &"explode": 4, &"rail": 2, &"zap": 14, &"status": 6,
	&"split": 4, &"skill": 4}
## 사건 종류 → 상한 묶음 (적지 않은 종류는 자기 이름이 묶음)
const BUDGET_GROUP: Dictionary = {&"hit_crit": &"hit", &"muzzle_heavy": &"muzzle", &"drone_fire": &"muzzle",
	&"explode_chain": &"explode", &"discharge": &"explode", &"gravity_boom": &"explode", &"aftershock": &"explode",
	&"freeze": &"status", &"fire_spread": &"status", &"snipe": &"rail",
	&"shockwave": &"skill", &"repair": &"skill", &"decoy": &"skill", &"static_pulse": &"skill", &"cast": &"skill"}
## 스킬을 쓸 때 대포에서 퍼지는 고리 색 (CannonRun.cast_skill 이 고름)
const CAST_COLORS: Dictionary = {
	"barrage": Color(1.0, 0.45, 0.25), "shockwave": Color(0.55, 0.8, 1.0), "overdrive": Color(1.0, 0.7, 0.25),
	"beam_expand": Color(0.5, 0.95, 1.0), "prism_burst": Color(0.85, 0.6, 1.0), "shell_zone": Color(1.0, 0.45, 0.25),
	"repair": Color(0.45, 1.0, 0.6), "decoy": Color(1.0, 0.88, 0.3), "salvage_rush": Color(1.0, 0.82, 0.3),
	"burst_rounds": Color(1.0, 0.45, 0.2), "bullet_storm": Color(1.0, 0.75, 0.35), "snipe": Color(1.0, 0.88, 0.5),
	"sweep": Color(0.5, 0.95, 1.0), "discharge": Color(0.6, 0.85, 1.0), "gravity_shell": Color(0.75, 0.45, 1.0),
	"creeping": Color(1.0, 0.55, 0.25), "lock_on": Color(1.0, 0.3, 0.25),
}
var _budget: Dictionary = {}
## 연쇄 폭발 모듈 폭발 한 번의 화면 흔들림, 그리고 연쇄로 쌓여도 넘지 않는 상한 (흔들림 세기 0 ~ 1)
const CHAIN_SHAKE: float = 0.2
const CHAIN_SHAKE_CAP: float = 0.35
## 이 반경(m)보다 작은 폭발은 화면을 흔들지 않음 (60px. 박격포 기본 폭발 90px은 흔들고, 집속탄 자탄 45px은 안 흔듦)
const SMALL_BOOM_R: float = 1.2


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
	# 스킬·모듈 연출: 바닥 무늬, 지속 무늬, 얼음 결정, 번개, 방어막, 빛기둥, 드론
	var gmat: ShaderMaterial = ShaderMaterial.new()
	gmat.shader = GROUND_SHADER
	_flame = _layer(quad, _add_mat(0, 1.1), Orient.BILLBOARD, 260)
	_flame.gravity = -2.0
	var blob_mat: ShaderMaterial = ShaderMaterial.new()
	blob_mat.shader = SOFT_SHADER
	_blob = _layer(quad, blob_mat, Orient.BILLBOARD, 260)
	_blob.size_exp = 0.7
	_blob.drag = 1.5
	_ground = _layer(plane, gmat, Orient.GROUND, 90, true)
	_ground.raw_emit = true
	_sus_ground = _layer(plane, gmat, Orient.GROUND, 96, true)
	_sus_ground.raw_emit = true
	_sus_dot = _layer(quad, _add_mat(0, 2.0), Orient.BILLBOARD, 64)
	_sus_streak = _layer(quad, _add_mat(1, 2.2), Orient.STREAK, 16)
	var shard: CylinderMesh = CylinderMesh.new()
	shard.top_radius = 0.0
	shard.bottom_radius = 0.42
	shard.height = 1.6
	shard.radial_segments = 5
	shard.rings = 1
	var ice_mat: StandardMaterial3D = StandardMaterial3D.new()
	ice_mat.vertex_color_use_as_albedo = true
	ice_mat.roughness = 0.15
	ice_mat.metallic_specular = 0.9
	ice_mat.emission_enabled = true
	ice_mat.emission = Color(0.35, 0.7, 1.0)
	ice_mat.emission_energy_multiplier = 0.35
	ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_mat.rim_enabled = true
	ice_mat.rim = 0.8
	_ice = _layer(shard, ice_mat, Orient.MESH, 320)
	_sustained = [_sus_ground, _sus_dot, _sus_streak, _ice]
	_bolt_im = ImmediateMesh.new()
	var bmi: MeshInstance3D = MeshInstance3D.new()
	bmi.mesh = _bolt_im
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bmi.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 80, 400))
	var bolt_mat: ShaderMaterial = ShaderMaterial.new()
	bolt_mat.shader = BOLT_SHADER
	bmi.material_override = bolt_mat
	add_child(bmi)
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	_shield_mat = _shell_mat(0)
	_shield = _shell_node(sphere, _shield_mat)
	var tube: CylinderMesh = CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 20
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	_pillar_mat = _shell_mat(1)
	_pillar = _shell_node(tube, _pillar_mat)
	_drone_mesh = _load_drone()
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


func _shell_mat(mode: int) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = SHELL_SHADER
	m.set_shader_parameter("mode", mode)
	return m


func _shell_node(mesh: Mesh, mat: ShaderMaterial) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


## 궤도 드론 모델 (Blender 로 만든 drone.glb). 없으면 간단한 도형으로 대신합니다.
func _load_drone() -> Mesh:
	var body: StandardMaterial3D = StandardMaterial3D.new()
	body.vertex_color_use_as_albedo = true
	body.roughness = 0.45
	body.metallic = 0.35
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.vertex_color_use_as_albedo = true
	glow.emission_enabled = true
	glow.emission = Color(0.4, 0.9, 1.0)
	glow.emission_energy_multiplier = 0.45
	# 날개 원판은 돌아가는 프로펠러처럼 반쯤 비쳐 보이게
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(1, 1, 1, 0.5)
	var mesh: Mesh = view._load_model(DRONE_MODEL, body, glow)
	if mesh == null:
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(1.2, 0.4, 1.2)
		box.material = body
		mesh = box
	return mesh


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
	var group: StringName = BUDGET_GROUP.get(kind, kind)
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
		&"snipe": _rail(pos, dir, size, color, 2.0)
		&"zap": _zap(pos, dir, color)
		&"freeze": _freeze(pos, size)
		&"fire_spread": _fire_spread(pos, size)
		&"split": _split(pos)
		&"drone_fire": _drone_fire(pos, dir)
		&"discharge": _discharge(pos, size, color)
		&"gravity_boom": _gravity_boom(pos, size)
		&"aftershock": _aftershock(pos, size)
		&"shockwave": _shockwave(size)
		&"repair": _repair_burst()
		&"decoy": _decoy_drop(pos, size)
		&"static_pulse": _static_pulse(size)
		&"cast": _cast(color)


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
func _rail(pos2: Vector2, dir2: Vector2, half_w: float, color: Color, range_mult: float = 1.0) -> void:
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
	var far: Vector3 = view.to_world(pos2 + dir2 * run.get_stat("range") * range_mult, 0.55)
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
		_explode(pos2, radius_px * 1.4, Color(), false, true)


## chain: 연쇄 폭발 모듈의 폭발. 자주·연달아 터지므로 화면 흔들림을 약하게 하고 쌓이는 상한을 둠
## boss: 보스 처치 폭발. 폭발 흔들림 간격 제한과 상관없이 항상 흔듦
func _explode(pos2: Vector2, radius_px: float, _col: Color, chain: bool = false, boss: bool = false) -> void:
	var r: float = maxf(0.4, radius_px * PX)
	var g: Vector3 = view.to_world(pos2, 0.0)
	_spawn(_floor_flash, g + Vector3(0, 0.06, 0), Vector3.ZERO, 0.2, r * 1.2, r * 2.4, Color(1.0, 0.7, 0.35, 1.0), Color(1.0, 0.4, 0.1, 0.0), Vector3(rng.randf() * TAU, 0, 0))
	_spawn(_dot, g + Vector3(0, r * 0.45, 0), Vector3.ZERO, 0.13, r * 2.2, r * 1.4, Color(1.0, 0.95, 0.8, 1.0), Color(1.0, 0.5, 0.15, 0.0))
	_spawn(_scorch, g + Vector3(0, 0.035, 0), Vector3.ZERO, 5.0, r * 1.5, r * 1.6, Color(0.07, 0.05, 0.04, 0.55), Color(0.07, 0.05, 0.04, 0.0), Vector3(rng.randf() * TAU, 0, 0))
	# 바닥을 훑고 퍼지는 충격파 고리
	_decal(g + Vector3(0, 0.08, 0), 0.4, r * 0.5, r * 2.2, Color(1.0, 0.62, 0.3, 0.45), Color(1.0, 0.35, 0.1, 0.0), 0)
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
	# 폭발 흔들림은 빈도를 제한함 (shake_burst). 집속탄 자탄 같은 작은 폭발은 흔들지 않음
	if boss:
		view.shake(clampf(r * 0.12, 0.15, 0.6))
	elif chain:
		view.shake_burst(CHAIN_SHAKE, CHAIN_SHAKE_CAP)
	elif r >= SMALL_BOOM_R:
		view.shake_burst(clampf(r * 0.12, 0.15, 0.6))


# =====================================================================
# 모듈·스킬 연출 (한 번 터지는 것)
# =====================================================================

## 바닥 무늬 하나 (shape: vfx_ground.gdshader 의 모양 번호, val: 모양별 값). 지름 s0 → s1 (m)
func _decal(p: Vector3, life: float, s0: float, s1: float, c0: Color, c1: Color, shape: int, val: float = 0.0) -> void:
	var l: Layer = _ground
	if l.n >= l.cap:
		return
	var i: int = l.n
	_spawn(l, p, Vector3.ZERO, life, s0, s1, c0, c1, Vector3(rng.randf() * TAU, 0, 0), float(shape))
	l.emit[i] = val


func _fade(c: Color) -> Color:
	return Color(c.r, c.g, c.b, 0.0)


## 번개 한 줄기 (from → to, 시뮬레이션 좌표). 대포에서 나가는 번개는 돌벽 위에서 시작합니다.
func _zap(from2: Vector2, to2: Vector2, col: Color) -> void:
	var a: Vector3 = view.to_world(from2, 0.7)
	if from2.distance_to(CannonRun.CANNON_POS) < 4.0:
		var d: Vector2 = (to2 - from2).normalized()
		a = view.to_world(from2 + d * CannonRun.CANNON_RADIUS * 0.8, 1.1)
	var b: Vector3 = view.to_world(to2, 0.55)
	_add_bolt(a, b, col, 0.2, 0.16)
	var hot: Color = col.lerp(Color.WHITE, 0.35)
	_spawn(_dot, b, Vector3.ZERO, 0.12, 0.7, 0.3, Color(hot.r, hot.g, hot.b, 0.5), _fade(col))
	for i in _count(3):
		var v: Vector3 = (_rand_unit() + Vector3(0, 0.6, 0)).normalized() * rng.randf_range(5.0, 10.0)
		_spawn(_streak, b, v, rng.randf_range(0.1, 0.2), 0.06, 0.03, hot, _fade(col), Vector3.ZERO, 0.025)


func _add_bolt(a: Vector3, b: Vector3, col: Color, width: float, life: float) -> void:
	if _bolts.size() >= 64:
		return
	_bolts.append({"a": a, "b": b, "life": life, "max": life, "col": col, "w": width, "seed": rng.randf() * 1000.0})


## 빙결 (냉각 코일 5단계): 얼음 금이 퍼지고 얼음 조각이 튐
func _freeze(pos2: Vector2, radius_px: float) -> void:
	var r: float = maxf(0.3, radius_px * PX)
	var g: Vector3 = view.to_world(pos2, 0.0)
	_decal(g + Vector3(0, 0.07, 0), 0.6, r * 2.0, r * 4.2, Color(0.6, 0.9, 1.0, 0.9), Color(0.4, 0.7, 1.0, 0.0), 5)
	_spawn(_dot, g + Vector3(0, r * 0.7, 0), Vector3.ZERO, 0.15, r * 2.4, r * 1.2, Color(0.8, 0.95, 1.0, 0.6), Color(0.5, 0.8, 1.0, 0.0))
	for i in _count(6):
		var v: Vector3 = _rand_unit()
		v = Vector3(v.x, absf(v.y) + 0.6, v.z).normalized() * rng.randf_range(3.0, 6.0)
		var ice: Color = Color(0.72, 0.9, 1.0).lightened(rng.randf_range(0.0, 0.25))
		_spawn(_chunk, g + Vector3(0, r * 0.6, 0), v, rng.randf_range(0.5, 0.8), r * rng.randf_range(0.12, 0.2), 0.0, ice, ice, _rand_unit(), rng.randf_range(8.0, 14.0))
	for i in _count(6):
		var v: Vector3 = (_rand_unit() + Vector3(0, 0.4, 0)).normalized() * rng.randf_range(4.0, 8.0)
		_spawn(_streak, g + Vector3(0, r * 0.6, 0), v, rng.randf_range(0.15, 0.3), 0.06, 0.03, Color(0.85, 0.97, 1.0, 0.9), Color(0.4, 0.7, 1.0, 0.0), Vector3.ZERO, 0.03)


## 불길 번짐 (화염탄 5단계): 불타던 적이 죽은 자리에서 불의 고리가 퍼짐
func _fire_spread(pos2: Vector2, radius_px: float) -> void:
	var r: float = radius_px * PX
	var g: Vector3 = view.to_world(pos2, 0.0)
	_decal(g + Vector3(0, 0.07, 0), 0.45, r * 0.4, r * 2.1, Color(1.0, 0.55, 0.2, 0.85), Color(1.0, 0.2, 0.05, 0.0), 0)
	_decal(g + Vector3(0, 0.06, 0), 0.5, r * 1.2, r * 1.8, Color(1.0, 0.45, 0.15, 0.35), Color(1.0, 0.2, 0.05, 0.0), 4, 0.0)
	for i in _count(12):
		var a: float = TAU * float(i) / 12.0 + rng.randf() * 0.3
		var o: Vector3 = Vector3(cos(a), 0, sin(a))
		_spawn(_dot, g + o * r * 0.3 + Vector3(0, 0.3, 0), o * r * 2.2 + Vector3(0, rng.randf_range(1.0, 2.5), 0), rng.randf_range(0.3, 0.45),
				r * 0.35, r * 0.1, Color(1.0, 0.72, 0.3, 0.85), Color(1.0, 0.2, 0.05, 0.0))
	for i in _count(6):
		var v: Vector3 = (_rand_unit() + Vector3(0, 1.0, 0)).normalized() * rng.randf_range(4.0, 7.0)
		_spawn(_streak, g + Vector3(0, 0.3, 0), v, rng.randf_range(0.3, 0.5), 0.06, 0.03, Color(1.0, 0.8, 0.4, 1.0), Color(1.0, 0.3, 0.05, 0.0), Vector3.ZERO, 0.03)


## 분열탄: 처치한 자리에서 보랏빛 파편이 갈라져 나감
func _split(pos2: Vector2) -> void:
	var p: Vector3 = view.to_world(pos2, BULLET_Y)
	_spawn(_star, p, Vector3.ZERO, 0.14, 1.1, 0.5, Color(0.85, 0.65, 1.0, 0.85), Color(0.6, 0.3, 1.0, 0.0))
	_decal(view.to_world(pos2, 0.07), 0.3, 0.4, 2.2, Color(0.75, 0.5, 1.0, 0.7), Color(0.5, 0.3, 1.0, 0.0), 0)
	for i in _count(5):
		var v: Vector3 = (_rand_unit() + Vector3(0, 0.3, 0)).normalized() * rng.randf_range(5.0, 9.0)
		_spawn(_streak, p, v, rng.randf_range(0.12, 0.22), 0.06, 0.03, Color(0.9, 0.75, 1.0, 1.0), Color(0.5, 0.3, 1.0, 0.0), Vector3.ZERO, 0.03)


## 궤도 드론 미사일 발사: 드론에서 섬광과 연기
func _drone_fire(pos2: Vector2, dir2: Vector2) -> void:
	var p: Vector3 = view.to_world(pos2, DRONE_Y)
	var d: Vector3 = Vector3(dir2.x, 0, dir2.y).normalized()
	_spawn(_star, p + d * 0.3, Vector3.ZERO, 0.1, 0.8, 0.4, Color(0.7, 0.95, 1.0, 0.9), Color(0.3, 0.7, 1.0, 0.0))
	_spawn(_streak, p + d * 0.9, Vector3.ZERO, 0.07, 0.3, 0.15, Color(0.8, 0.97, 1.0, 1.0), Color(0.3, 0.7, 1.0, 0.0), d * 0.9)
	for i in _count(2):
		_spawn(_puff, p - d * 0.2, -d * rng.randf_range(1.0, 2.0) + _rand_unit() * 0.4, rng.randf_range(0.35, 0.5), 0.08, 0.2,
				Color(0.9, 0.92, 0.95), Color(0.7, 0.72, 0.75), _rand_unit(), 0.0)


## 과부하 방출 (레이저 전용 스킬): 전기 폭발. 사방으로 번개가 갈라지고 전기 고리가 퍼짐
func _discharge(pos2: Vector2, radius_px: float, _col: Color) -> void:
	var r: float = radius_px * PX
	var g: Vector3 = view.to_world(pos2, 0.0)
	var c: Color = run.cannon_color().lerp(Color(0.6, 0.85, 1.0), 0.5)
	var hot: Color = c.lerp(Color.WHITE, 0.3)
	_decal(g + Vector3(0, 0.08, 0), 0.35, r * 0.4, r * 2.1, Color(hot.r, hot.g, hot.b, 0.65), _fade(c), 3)
	_decal(g + Vector3(0, 0.07, 0), 0.5, r * 0.6, r * 2.3, Color(c.r, c.g, c.b, 0.7), _fade(c), 0)
	_spawn(_floor_flash, g + Vector3(0, 0.06, 0), Vector3.ZERO, 0.25, r * 1.0, r * 2.0, Color(c.r, c.g, c.b, 0.35), _fade(c), Vector3(rng.randf() * TAU, 0, 0))
	_spawn(_dot, g + Vector3(0, r * 0.4, 0), Vector3.ZERO, 0.16, r * 1.0, r * 0.6, Color(hot.r, hot.g, hot.b, 0.4), _fade(c))
	_spawn(_star, g + Vector3(0, r * 0.4, 0), Vector3.ZERO, 0.18, r * 1.3, r * 0.8, Color(hot.r, hot.g, hot.b, 0.45), _fade(c))
	_spawn(_scorch, g + Vector3(0, 0.035, 0), Vector3.ZERO, 4.0, r * 1.2, r * 1.3, Color(0.05, 0.06, 0.1, 0.45), Color(0.05, 0.06, 0.1, 0.0), Vector3(rng.randf() * TAU, 0, 0))
	var top: Vector3 = g + Vector3(0, r * 0.4, 0)
	for i in _count(6):
		var a: float = TAU * float(i) / 6.0 + rng.randf_range(-0.3, 0.3)
		var o: Vector3 = Vector3(cos(a), 0, sin(a))
		_add_bolt(top + o * r * 0.15, g + o * r * rng.randf_range(0.7, 1.05) + Vector3(0, 0.15, 0), c, 0.2, rng.randf_range(0.18, 0.3))
	for i in _count(10):
		var v: Vector3 = (_rand_unit() + Vector3(0, 0.3, 0)).normalized() * rng.randf_range(7.0, 14.0)
		_spawn(_streak, top, v, rng.randf_range(0.2, 0.4), 0.07, 0.03, hot, _fade(c), Vector3.ZERO, 0.03)
	if _quality >= 2:
		_boom_light.position = g + Vector3(0, r * 0.8, 0)
		_boom_light.light_color = c
		_boom_light.light_energy = 2.5
		_boom_light.omni_range = r * 3.0
		_boom_light.visible = true
	view.shake(0.3)


## 중력탄 폭발: 끌어모은 자리에서 보랏빛 내파 + 보통 폭발
func _gravity_boom(pos2: Vector2, radius_px: float) -> void:
	var r: float = radius_px * PX
	var g: Vector3 = view.to_world(pos2, 0.0)
	var c: Color = Color(0.72, 0.42, 1.0)
	_decal(g + Vector3(0, 0.09, 0), 0.5, r * 0.4, r * 2.3, Color(0.85, 0.65, 1.0, 0.9), _fade(c), 0)
	_spawn(_star, g + Vector3(0, r * 0.4, 0), Vector3.ZERO, 0.22, r * 2.2, r * 0.8, Color(0.85, 0.65, 1.0, 0.75), _fade(c))
	for i in _count(14):
		var v: Vector3 = _rand_unit()
		v = Vector3(v.x, absf(v.y) * 0.5, v.z).normalized() * rng.randf_range(8.0, 14.0)
		_spawn(_streak, g + Vector3(0, r * 0.3, 0), v, rng.randf_range(0.25, 0.4), 0.08, 0.04, Color(0.9, 0.75, 1.0, 1.0), _fade(c), Vector3.ZERO, 0.035)
	_explode(pos2, radius_px, Color())


## 여진 (박격포 모듈): 불 없이 땅이 한 번 더 들썩임. 흙먼지 고리와 돌 조각
func _aftershock(pos2: Vector2, radius_px: float) -> void:
	var r: float = maxf(0.4, radius_px * PX)
	var g: Vector3 = view.to_world(pos2, 0.0)
	_decal(g + Vector3(0, 0.08, 0), 0.45, r * 0.5, r * 2.2, Color(1.0, 0.75, 0.45, 0.55), Color(0.8, 0.5, 0.25, 0.0), 0)
	_spawn(_scorch, g + Vector3(0, 0.036, 0), Vector3.ZERO, 3.0, r * 1.2, r * 1.4, Color(0.12, 0.09, 0.06, 0.4), Color(0.12, 0.09, 0.06, 0.0), Vector3(rng.randf() * TAU, 0, 0))
	var dust: Color = Color(0.72, 0.64, 0.52)
	for i in _count(10):
		var a: float = TAU * float(i) / 10.0 + rng.randf() * 0.4
		var o: Vector3 = Vector3(cos(a), 0, sin(a))
		_spawn(_puff, g + o * r * 0.4 + Vector3(0, 0.2, 0), o * r * rng.randf_range(2.5, 4.0) + Vector3(0, rng.randf_range(0.4, 1.0), 0),
				rng.randf_range(0.5, 0.8), r * 0.15, r * rng.randf_range(0.28, 0.38), dust, dust.lightened(0.2), _rand_unit(), 0.0)
	for i in _count(6):
		var v: Vector3 = _rand_unit()
		v = Vector3(v.x, 0, v.z).normalized() * rng.randf_range(1.5, 4.0) + Vector3(0, rng.randf_range(5.0, 8.0), 0)
		var rock: Color = Color(0.45, 0.38, 0.3).darkened(rng.randf_range(0.0, 0.3))
		_spawn(_chunk, g + Vector3(0, 0.2, 0), v, rng.randf_range(0.8, 1.1), rng.randf_range(0.1, 0.18) * clampf(r, 0.8, 2.0), 0.0, rock, rock, _rand_unit(), rng.randf_range(6.0, 12.0))
	view.shake_burst(0.12, CHAIN_SHAKE_CAP)


## 충격파 (공용 스킬): 대포에서 바닥을 훑는 큰 고리 두 겹, 흙먼지가 바깥으로 밀려남
func _shockwave(radius_px: float) -> void:
	var r: float = radius_px * PX
	var g: Vector3 = view.to_world(CannonRun.CANNON_POS, 0.0)
	var c: Color = Color(0.6, 0.85, 1.0)
	_decal(g + Vector3(0, 0.1, 0), 0.55, r * 0.3, r * 2.15, Color(0.6, 0.85, 1.0, 0.7), _fade(c), 0)
	_decal(g + Vector3(0, 0.09, 0), 0.75, r * 0.2, r * 1.6, Color(0.5, 0.78, 1.0, 0.35), _fade(c), 0)
	_decal(g + Vector3(0, 0.08, 0), 0.4, r * 0.6, r * 1.4, Color(0.5, 0.78, 1.0, 0.18), _fade(c), 4, 0.0)
	var dust: Color = Color(0.62, 0.55, 0.45)
	var rim: float = CannonRun.CANNON_RADIUS * PX
	for i in _count(24):
		var a: float = TAU * float(i) / 24.0 + rng.randf() * 0.2
		var o: Vector3 = Vector3(cos(a), 0, sin(a))
		_spawn(_blob, g + o * rim + Vector3(0, 0.3, 0), o * r * rng.randf_range(2.6, 3.4) + Vector3(0, 0.3, 0), rng.randf_range(0.4, 0.6),
				0.6, rng.randf_range(1.2, 1.6), Color(dust.r, dust.g, dust.b, 0.55), Color(dust.r, dust.g, dust.b, 0.0))
		_spawn(_streak, g + o * rim + Vector3(0, 0.5, 0), o * r * rng.randf_range(3.0, 4.0) + Vector3(0, 1.0, 0), rng.randf_range(0.2, 0.3), 0.1, 0.05,
				Color(0.8, 0.95, 1.0, 0.9), _fade(c), Vector3.ZERO, 0.04)
	view.shake(0.25)


## 긴급 수리: 초록 고리와 떠오르는 + 표시
func _repair_burst() -> void:
	var g: Vector3 = view.to_world(CannonRun.CANNON_POS, 0.0)
	var rim: float = CannonRun.CANNON_RADIUS * PX
	var c: Color = Color(0.45, 1.0, 0.6)
	_decal(g + Vector3(0, 0.1, 0), 0.6, rim * 1.5, rim * 4.0, Color(0.6, 1.0, 0.7, 0.9), _fade(c), 0)
	_decal(g + Vector3(0, 0.09, 0), 0.6, rim * 2.6, rim * 3.0, Color(0.45, 1.0, 0.6, 0.6), _fade(c), 7)
	for i in _count(14):
		var a: float = rng.randf() * TAU
		var o: Vector3 = Vector3(cos(a), 0, sin(a)) * rim * rng.randf_range(0.5, 1.2)
		_spawn(_star, g + o + Vector3(0, rng.randf_range(0.6, 1.6), 0), Vector3(0, rng.randf_range(1.5, 3.0), 0), rng.randf_range(0.6, 0.9),
				rng.randf_range(0.35, 0.55), 0.1, Color(0.6, 1.0, 0.7, 0.9), _fade(c))


## 미끼 신호기를 떨어뜨림: 섬광과 고리
func _decoy_drop(pos2: Vector2, radius_px: float) -> void:
	var g: Vector3 = view.to_world(pos2, 0.0)
	var c: Color = Color(1.0, 0.85, 0.3)
	_spawn(_star, g + Vector3(0, 0.8, 0), Vector3.ZERO, 0.25, 2.4, 0.8, Color(1.0, 0.95, 0.6, 0.8), _fade(c))
	_decal(g + Vector3(0, 0.08, 0), 0.6, 0.5, radius_px * PX * 2.1, Color(1.0, 0.9, 0.45, 0.8), _fade(c), 0)
	for i in _count(10):
		var v: Vector3 = (_rand_unit() * 0.5 + Vector3(0, 1.0, 0)).normalized() * rng.randf_range(6.0, 11.0)
		_spawn(_streak, g + Vector3(0, 0.3, 0), v, rng.randf_range(0.3, 0.5), 0.07, 0.03, Color(1.0, 0.95, 0.6, 1.0), _fade(c), Vector3.ZERO, 0.035)


## 방전 방벽 한 번: 대포에서 전기 고리가 확 퍼짐 (번개 줄기는 zap)
func _static_pulse(radius_px: float) -> void:
	var r: float = radius_px * PX
	var g: Vector3 = view.to_world(CannonRun.CANNON_POS, 0.0)
	var c: Color = Color(0.55, 0.88, 1.0)
	_decal(g + Vector3(0, 0.1, 0), 0.25, r * 0.8, r * 2.05, Color(0.75, 0.95, 1.0, 0.8), _fade(c), 3)


## 스킬 사용: 대포 둘레에서 스킬 색 고리가 퍼짐
func _cast(c: Color) -> void:
	var g: Vector3 = view.to_world(CannonRun.CANNON_POS, 0.0)
	var rim: float = CannonRun.CANNON_RADIUS * PX
	_decal(g + Vector3(0, 0.11, 0), 0.45, rim * 1.6, rim * 4.5, Color(c.r, c.g, c.b, 0.8), _fade(c), 0)
	_spawn(_dot, g + Vector3(0, 1.6, 0), Vector3.ZERO, 0.2, 2.0, 1.0, Color(c.r, c.g, c.b, 0.5), _fade(c))


# =====================================================================
# 모듈·스킬 연출 (지속: 매 프레임 상태를 읽어 다시 그림)
# =====================================================================

const DRONE_Y: float = 2.4 ## 궤도 드론이 나는 높이 (m)

## RunView3D._process 끝에서 부름 (바닥 표시를 그린 뒤). dt 가 0이면(멈춤) 새 파티클은 만들지 않고 지속 연출만 그립니다.
func late_update(dt: float) -> void:
	_time += dt
	for l in _sustained:
		(l as Layer).n = 0
	_status_effects(dt)
	_skill_overlays(dt)
	_update_drones()
	_draw_bolts(dt)
	for l in _sustained:
		_update_layer(l, 0.0)


func _sus_decal(p: Vector3, diameter: float, c: Color, shape: int, val: float = 0.0, rot: float = 0.0) -> void:
	var l: Layer = _sus_ground
	if l.n >= l.cap:
		return
	var i: int = l.n
	_spawn(l, p, Vector3.ZERO, 1.0, diameter, diameter, c, c, Vector3(rot, 0, 0), float(shape))
	l.emit[i] = val


## 0~1 해시 (같은 적은 같은 얼음 모양이 되도록, 시뮬레이션 난수와 무관)
func _h(x: float) -> float:
	return fposmod(sin(x * 12.9898) * 43758.5453, 1.0)


## 상태 이상: 불타는 적의 불꽃, 부식된 적의 산성 거품, 둔화된 적의 서리, 얼어붙은 적의 얼음 결정
func _status_effects(dt: float) -> void:
	var burn: Array = []
	var acid: Array = []
	var cold: Array = []
	var ice_n: int = 0
	for m in run.monsters:
		if m.dead:
			continue
		if m.frozen_time > 0.0:
			if ice_n < 60:
				_ice_shell(m)
				ice_n += 1
		elif m.slow_time > 0.0:
			cold.append(m)
		if m.burn_time > 0.0:
			burn.append(m)
		if m.corrode_time > 0.0:
			acid.append(m)
	if dt <= 0.0:
		return
	var budget: int = int(32.0 * _mult)
	budget -= _emit_status(&"burn", burn, 16.0, dt, budget)
	budget -= _emit_status(&"acid", acid, 8.0, dt, budget)
	_emit_status(&"cold", cold, 6.0, dt, budget)


func _emit_status(kind: StringName, list: Array, rate: float, dt: float, budget: int) -> int:
	if list.is_empty() or budget <= 0:
		_status_acc[kind] = 0.0
		return 0
	var acc: float = float(_status_acc.get(kind, 0.0)) + float(list.size()) * rate * dt * _mult
	var n: int = mini(int(acc), budget)
	_status_acc[kind] = acc - float(int(acc))
	for i in n:
		var m: CannonRun.Monster = list[rng.randi() % list.size()]
		var r: float = m.radius * PX
		var jit: Vector3 = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * r * 0.75
		match kind:
			&"burn":
				var p: Vector3 = view.to_world(m.pos, r * rng.randf_range(1.0, 1.6)) + jit
				var up: Vector3 = Vector3(jit.x * 0.4, rng.randf_range(1.2, 2.2), jit.z * 0.4)
				var life: float = rng.randf_range(0.4, 0.65)
				_spawn(_blob, p, up, life, r * 1.4, r * 0.2, Color(1.0, 0.45, 0.08, 0.95), Color(0.7, 0.1, 0.02, 0.0))
				_spawn(_flame, p + Vector3(0, 0.1, 0), up * 1.1, life * 0.75, r * 1.2, r * 0.1, Color(1.0, 0.72, 0.28, 0.75), Color(1.0, 0.3, 0.05, 0.0))
				if rng.randf() < 0.3:
					_spawn(_streak, p, Vector3(jit.x * 2.0, rng.randf_range(3.0, 5.0), jit.z * 2.0), rng.randf_range(0.3, 0.5), 0.05, 0.02,
							Color(1.0, 0.85, 0.45, 1.0), Color(1.0, 0.3, 0.05, 0.0), Vector3.ZERO, 0.03)
			&"acid":
				var p: Vector3 = view.to_world(m.pos, r * rng.randf_range(1.0, 1.6)) + jit
				_spawn(_blob, p, Vector3(0, rng.randf_range(0.6, 1.2), 0), rng.randf_range(0.45, 0.7), r * 0.35, r * 0.7,
						Color(0.62, 0.95, 0.12, 0.95), Color(0.45, 0.8, 0.05, 0.0))
				if rng.randf() < 0.35:
					_spawn(_blob, p, Vector3(0, -0.6, 0), rng.randf_range(0.3, 0.45), r * 0.22, r * 0.08,
							Color(0.5, 0.85, 0.1, 0.95), Color(0.4, 0.7, 0.05, 0.0))
			&"cold":
				var p: Vector3 = view.to_world(m.pos, r * rng.randf_range(0.8, 1.6)) + jit
				_spawn(_star, p, Vector3(jit.x * 0.5, -rng.randf_range(0.3, 0.8), jit.z * 0.5), rng.randf_range(0.5, 0.8), r * 0.3, 0.02,
						Color(0.8, 0.95, 1.0, 0.8), Color(0.5, 0.8, 1.0, 0.0))
	return n


## 얼어붙은 적: 바닥 서리와 바깥으로 기운 얼음 결정 다섯 개. 막 얼 때 자라나고 풀리기 직전에 줄어듦
func _ice_shell(m: CannonRun.Monster) -> void:
	var r: float = m.radius * PX
	var c: Vector3 = view.to_world(m.pos, 0.0)
	var grow: float = clampf((1.0 - m.frozen_time) / 0.08, 0.0, 1.0) * clampf(m.frozen_time / 0.12, 0.0, 1.0)
	grow = 0.35 + 0.65 * grow
	var seed_v: float = float(m.get_instance_id() % 9973)
	_sus_decal(c + Vector3(0, 0.06, 0), r * 3.4, Color(0.55, 0.85, 1.0, 0.5), 5, 0.0, _h(seed_v) * TAU)
	var col: Color = Color(0.72, 0.9, 1.0, 0.82)
	var base_a: float = _h(seed_v + 1.0) * TAU
	for j in 5:
		var a: float = base_a + TAU * float(j) / 5.0 + (_h(seed_v + j) - 0.5) * 0.5
		var out: Vector3 = Vector3(cos(a), 0, sin(a))
		var s: float = r * (0.9 + 0.45 * _h(seed_v + 7.0 + j)) * grow
		var p: Vector3 = c + out * r * 0.8 + Vector3(0, s * 0.5, 0)
		_sus_mesh(_ice, p, s, col, Vector3(-out.z, 0, out.x), -0.35 - 0.3 * _h(seed_v + 3.0 + j))


## 지속 MESH 한 개: angle 만큼 axis 로 기울임 (수명 1, 최대 2 → 회전각 = spin)
func _sus_mesh(l: Layer, p: Vector3, s: float, c: Color, axis: Vector3, angle: float) -> void:
	if l.n >= l.cap:
		return
	var i: int = l.n
	_spawn(l, p, Vector3.ZERO, 1.0, s, s, c, c, axis, angle)
	l.max_life[i] = 2.0


## 스킬과 지속 모듈의 바닥 표시와 입체 연출
func _skill_overlays(dt: float) -> void:
	var cg: Vector3 = view.to_world(CannonRun.CANNON_POS, 0.0)
	var rim: float = CannonRun.CANNON_RADIUS * PX
	var pulse: float = 0.85 + 0.15 * sin(_time * 6.0)
	# 집중 포격: 떨어질 자리의 조준경이 조여들고, 마지막 0.3초에 하늘에서 포탄이 내리꽂힘
	for b in run.pending_barrages:
		var t: float = float(b["t"])
		var p2: Vector2 = b["pos"]
		_sus_decal(view.to_world(p2, 0.07), run.area(90.0) * PX * 2.0, Color(1.0, 0.35, 0.22, 0.85), 1, 1.0 - t)
		if t < 0.32:
			var head: Vector3 = view.to_world(p2, 0.6 + 38.0 * t)
			_sus_streak_at(head, Vector3(0, -4.5, 0), 0.45, Color(1.0, 0.8, 0.5, 1.0))
			_sus_dot_at(head, 1.1, Color(1.0, 0.85, 0.55, 0.9))
	# 포화 지대·탄막 행진: 영역 고리와 떨어질 자리 조준경
	if run.shell_zone_time > 0.0:
		_sus_decal(view.to_world(run.shell_zone_pos, 0.06), run.area(CannonRun.SHELL_ZONE_RADIUS) * PX * 2.0, Color(1.0, 0.4, 0.2, 0.7), 6, 0.6)
	var zn: int = 0
	for z in run.zone_shells:
		if zn >= 24:
			break
		zn += 1
		var k: float = 1.0 - clampf(float(z["t"]) / maxf(0.01, float(z["max_t"])), 0.0, 1.0)
		_sus_decal(view.to_world(z["to"], 0.065), run.area(float(z.get("r", CannonRun.SHELL_ZONE_SPLASH))) * PX * 2.0, Color(1.0, 0.4, 0.2, 0.45), 1, k)
	# 표적 추적: 따라가는 포탄의 착탄점에 붉은 조준경
	var wm: WeaponMortar = run.weapon as WeaponMortar
	if wm != null and run.lock_on_time > 0.0:
		for sh in wm.shells:
			if sh.get("track") != null and int(sh["after"]) == 0:
				var k2: float = 1.0 - clampf(float(sh["t"]) / maxf(0.01, float(sh["max_t"])), 0.0, 1.0)
				_sus_decal(view.to_world(sh["to"], 0.07), float(sh["radius"]) * PX * 2.4, Color(1.0, 0.25, 0.2, 0.85), 1, k2)
	# 미끼 신호기: 노란 빛기둥, 끌어들이는 영역, 퍼지는 신호 고리
	if run.decoy_time > 0.0:
		var dp: Vector3 = view.to_world(run.decoy_pos, 0.0)
		var fade_k: float = clampf(run.decoy_time / 0.4, 0.0, 1.0) * clampf((7.0 - run.decoy_time) / 0.2, 0.0, 1.0)
		var dr: float = run.area(CannonRun.DECOY_RADIUS) * PX
		_pillar.visible = true
		_pillar.position = dp + Vector3(0, 4.0, 0)
		_pillar.scale = Vector3(0.7, 8.0, 0.7)
		_pillar_mat.set_shader_parameter("tint", Color(1.0, 0.85, 0.35, 0.85 * fade_k * pulse))
		_sus_decal(dp + Vector3(0, 0.06, 0), dr * 2.0, Color(1.0, 0.85, 0.3, 0.35 * fade_k), 6, 0.0)
		_sus_decal(dp + Vector3(0, 0.07, 0), 3.0, Color(1.0, 0.85, 0.3, 0.7 * fade_k * pulse), 4, 1.0)
		_sus_dot_at(dp + Vector3(0, 0.9, 0), 1.3 * pulse, Color(1.0, 0.9, 0.5, 0.75 * fade_k))
		_pulse_cd -= dt
		if _pulse_cd <= 0.0 and dt > 0.0:
			_pulse_cd = 0.7
			_decal(dp + Vector3(0, 0.08, 0), 0.9, 1.0, dr * 2.0, Color(1.0, 0.88, 0.4, 0.4), Color(1.0, 0.8, 0.3, 0.0), 0)
	else:
		_pillar.visible = false
	# 중력탄: 보랏빛 소용돌이, 안쪽으로 빨려 드는 빛
	if run.gravity_time > 0.0:
		var gp: Vector3 = view.to_world(run.gravity_pos, 0.0)
		var gr: float = run.area(CannonRun.GRAVITY_RADIUS) * PX
		var gk: float = 1.0 - run.gravity_time / CannonRun.GRAVITY_TIME
		_sus_decal(gp + Vector3(0, 0.07, 0), gr * 2.0, Color(0.62, 0.3, 1.0, 0.55), 2, gk, -_time * 2.0)
		_sus_dot_at(gp + Vector3(0, 0.8, 0), 1.0 + 1.5 * gk, Color(0.8, 0.55, 1.0, 0.6))
		if dt > 0.0:
			for i in _count(int(ceil(80.0 * dt))):
				var a: float = rng.randf() * TAU
				var o: Vector3 = Vector3(cos(a), 0, sin(a))
				var tan_v: Vector3 = Vector3(-o.z, 0, o.x)
				var rr: float = gr * rng.randf_range(0.6, 1.0)
				_spawn(_dot, gp + o * rr + Vector3(0, rng.randf_range(0.2, 1.0), 0), (-o * 1.6 + tan_v * 1.2) * rr, rng.randf_range(0.35, 0.5),
						0.35, 0.05, Color(0.85, 0.6, 1.0, 0.85), Color(0.5, 0.2, 1.0, 0.0))
	# 긴급 수리: 초록 방어막 구와 바닥 육각 무늬, 떠오르는 +
	if run.repair_guard_time > 0.0:
		var k3: float = clampf(run.repair_guard_time / 0.4, 0.0, 1.0) * clampf((6.0 - run.repair_guard_time) / 0.25, 0.0, 1.0)
		var sr: float = rim * 1.4
		_shield.visible = true
		_shield.position = cg
		_shield.scale = Vector3(sr, sr * 0.85, sr)
		_shield_mat.set_shader_parameter("tint", Color(0.45, 1.0, 0.6, 0.85 * k3))
		_sus_decal(cg + Vector3(0, 0.08, 0), sr * 2.1, Color(0.45, 1.0, 0.6, 0.6 * k3), 7)
		if dt > 0.0 and rng.randf() < 8.0 * dt:
			var a: float = rng.randf() * TAU
			_spawn(_star, cg + Vector3(cos(a), 0, sin(a)) * sr * rng.randf_range(0.4, 0.9) + Vector3(0, 0.5, 0), Vector3(0, 2.0, 0), 0.8,
					0.4, 0.1, Color(0.6, 1.0, 0.7, 0.85), Color(0.4, 1.0, 0.6, 0.0))
	else:
		_shield.visible = false
	# 오버드라이브: 대포가 달아올라 불티가 튐 / 과열: 김이 오르고 붉게 식음
	if run.overdrive_time > 0.0:
		_sus_decal(cg + Vector3(0, 0.08, 0), rim * 3.4, Color(1.0, 0.6, 0.2, 0.45 * pulse), 4, 0.8)
		if dt > 0.0 and rng.randf() < 14.0 * dt:
			var a: float = rng.randf() * TAU
			_spawn(_streak, cg + Vector3(cos(a), 0, sin(a)) * rim * 0.7 + Vector3(0, 1.4, 0),
					Vector3(cos(a) * 1.5, rng.randf_range(5.0, 8.0), sin(a) * 1.5), rng.randf_range(0.35, 0.55), 0.07, 0.03,
					Color(1.0, 0.85, 0.45, 1.0), Color(1.0, 0.3, 0.05, 0.0), Vector3.ZERO, 0.035)
	elif run.overheat_time > 0.0:
		_sus_decal(cg + Vector3(0, 0.08, 0), rim * 3.0, Color(1.0, 0.25, 0.15, 0.35), 4, 0.0)
		if dt > 0.0 and rng.randf() < 7.0 * dt:
			_spawn(_puff, cg + Vector3(rng.randf_range(-0.5, 0.5), 1.6, rng.randf_range(-0.5, 0.5)), Vector3(0, rng.randf_range(1.5, 2.5), 0),
					rng.randf_range(0.7, 1.0), 0.2, rng.randf_range(0.45, 0.6), Color(0.92, 0.92, 0.94), Color(0.8, 0.8, 0.82), _rand_unit(), 0.0)
	# 고철 수확: 금빛 반짝이가 대포 둘레에서 피어오름
	if run.salvage_rush_time > 0.0:
		_sus_decal(cg + Vector3(0, 0.07, 0), rim * 3.6, Color(1.0, 0.8, 0.3, 0.45), 6, 0.3)
		if dt > 0.0 and rng.randf() < 12.0 * dt:
			var a: float = rng.randf() * TAU
			_spawn(_star, cg + Vector3(cos(a), 0, sin(a)) * rim * rng.randf_range(1.0, 1.8) + Vector3(0, 0.3, 0), Vector3(0, rng.randf_range(1.5, 3.0), 0),
					rng.randf_range(0.6, 0.9), 0.3, 0.05, Color(1.0, 0.9, 0.5, 0.9), Color(1.0, 0.7, 0.2, 0.0))
	# 작렬탄: 붉은 열기 / 탄막 회전: 도는 조준 고리
	if run.burst_rounds_time > 0.0:
		_sus_decal(cg + Vector3(0, 0.075, 0), rim * 3.2, Color(1.0, 0.4, 0.18, 0.4 * pulse), 3)
	if run.bullet_storm_time > 0.0:
		_sus_decal(cg + Vector3(0, 0.076, 0), rim * 3.4, Color(1.0, 0.7, 0.3, 0.6), 1, 0.4, _time * 6.0)
	# 표적 추적이 켜진 동안 대포 둘레에 붉은 고리
	if run.lock_on_time > 0.0:
		_sus_decal(cg + Vector3(0, 0.077, 0), rim * 3.0, Color(1.0, 0.25, 0.2, 0.45), 6, 0.0)
	# 방전 방벽: 대포 둘레의 떨리는 전기 고리, 가끔 짧은 방전
	var st: int = run.module_level("mod_static")
	if st > 0:
		var sr2: float = run.area(165.0 if st >= CardLibrary.MAX_MODULE_LEVEL else 110.0) * PX
		_sus_decal(cg + Vector3(0, 0.08, 0), sr2 * 2.0, Color(0.35, 0.7, 1.0, 0.22), 3)
		if dt > 0.0 and rng.randf() < 3.0 * dt * _mult:
			var a: float = rng.randf() * TAU
			var o: Vector3 = Vector3(cos(a), 0, sin(a))
			var o2: Vector3 = (o + Vector3(-o.z, 0, o.x) * rng.randf_range(-0.3, 0.3)).normalized()
			_add_bolt(cg + o * rim * 0.9 + Vector3(0, 1.0, 0), cg + o2 * sr2 + Vector3(0, 0.1, 0), Color(0.55, 0.88, 1.0), 0.14, 0.1)
	# 조준 중인 스킬: 마우스 자리 조준경
	if run.aiming_skill >= 0 and run.aiming_skill < run.skills.size():
		var aim_r: float = float(CannonRun.AIM_SKILLS.get(run.skills[run.aiming_skill], 90.0))
		_sus_decal(view.to_world(view.mouse_sim_pos(), 0.09), run.area(aim_r) * PX * 2.0, Color(1.0, 1.0, 1.0, 0.55), 1, 0.25)


func _sus_dot_at(p: Vector3, s: float, c: Color) -> void:
	if _sus_dot.n < _sus_dot.cap:
		_spawn(_sus_dot, p, Vector3.ZERO, 1.0, s, s, c, c)


func _sus_streak_at(head: Vector3, d: Vector3, w: float, c: Color) -> void:
	if _sus_streak.n < _sus_streak.cap:
		_spawn(_sus_streak, head, Vector3.ZERO, 1.0, w, w, c, c, d)


## 궤도 드론: Blender 모델을 드론 자리마다 띄우고 기울여 돌림, 아래로 엔진 빛
func _update_drones() -> void:
	var ps: Array[Vector2] = run.drone_positions()
	while _drones.size() < ps.size():
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = _drone_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)
		_drones.append(mi)
	for i in _drones.size():
		var nd: Node3D = _drones[i]
		nd.visible = i < ps.size()
		if not nd.visible:
			continue
		var p2: Vector2 = ps[i]
		var p: Vector3 = view.to_world(p2, DRONE_Y + 0.12 * sin(_time * 3.0 + float(i) * 2.0))
		var from_c: Vector2 = p2 - CannonRun.CANNON_POS
		var tangent: Vector2 = Vector2(-from_c.y, from_c.x).normalized() # 도는 방향 (각도가 커지는 쪽)
		var yaw: float = atan2(tangent.x, tangent.y)
		var b: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -0.25) * Basis(Vector3.RIGHT, 0.12)
		nd.transform = Transform3D(b.scaled(Vector3.ONE * DRONE_SCALE), p)
		_sus_dot_at(p - Vector3(0, 0.25, 0), 0.5 + 0.08 * sin(_time * 20.0 + i), Color(0.45, 0.85, 1.0, 0.35))
		_sus_decal(view.to_world(p2, 0.05), 1.4, Color(0.4, 0.8, 1.0, 0.25), 4, 0.0)


const DRONE_SCALE: float = 0.7


## 번개: 꺾인 줄기를 매 순간 조금씩 다르게 다시 그림. 가운데쯤에서 짧은 곁가지가 하나 갈라짐
func _draw_bolts(dt: float) -> void:
	_bolt_im.clear_surfaces()
	var w: int = 0
	for i in _bolts.size():
		var bo: Dictionary = _bolts[i]
		bo["life"] = float(bo["life"]) - dt
		if float(bo["life"]) > 0.0:
			_bolts[w] = bo
			w += 1
	_bolts.resize(w)
	if _bolts.is_empty():
		return
	var cam_pos: Vector3 = view.camera.global_position
	var frame: float = floor(_time * 28.0)
	_bolt_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for bo in _bolts:
		var k: float = clampf(float(bo["life"]) / float(bo["max"]), 0.0, 1.0)
		var c: Color = bo["col"]
		c.a = sqrt(k)
		var sd: float = float(bo["seed"]) + frame * 17.0
		var a: Vector3 = bo["a"]
		var b: Vector3 = bo["b"]
		var pts: PackedVector3Array = _bolt_points(a, b, sd, 0.12)
		_ribbon(pts, float(bo["w"]), c, cam_pos)
		if pts.size() > 4:
			var a2: Vector3 = pts[pts.size() / 2]
			var dir: Vector3 = (b - a) * 0.35
			var off: Vector3 = Vector3(-dir.z, 0, dir.x) * (0.6 if _h(sd) > 0.5 else -0.6)
			_ribbon(_bolt_points(a2, a2 + dir + off + Vector3(0, -0.2, 0), sd + 5.0, 0.15), float(bo["w"]) * 0.55, Color(c.r, c.g, c.b, c.a * 0.7), cam_pos)
	_bolt_im.surface_end()


func _bolt_points(a: Vector3, b: Vector3, sd: float, amp: float) -> PackedVector3Array:
	var d: Vector3 = b - a
	var length: float = d.length()
	var n: int = clampi(int(length / 0.5), 3, 16)
	var side: Vector3 = Vector3(-d.z, 0, d.x).normalized() if absf(d.x) + absf(d.z) > 0.001 else Vector3.RIGHT
	var pts: PackedVector3Array = PackedVector3Array()
	pts.resize(n + 1)
	for j in n + 1:
		var t: float = float(j) / float(n)
		var taper: float = sin(PI * t)
		var o1: float = (_h(sd + float(j) * 3.1) - 0.5) * 2.0
		var o2: float = (_h(sd + float(j) * 7.7 + 1.3) - 0.5) * 2.0
		pts[j] = a.lerp(b, t) + (side * o1 + Vector3.UP * o2 * 0.5) * length * amp * taper
	return pts


## 꺾인 선을 카메라를 향한 띠로 (UV.x = 거리, UV.y = 폭 0~1)
func _ribbon(pts: PackedVector3Array, width: float, c: Color, cam_pos: Vector3) -> void:
	var dist: float = 0.0
	for j in pts.size() - 1:
		var a: Vector3 = pts[j]
		var b: Vector3 = pts[j + 1]
		var d: Vector3 = b - a
		var seg: float = d.length()
		if seg < 0.001:
			continue
		var side: Vector3 = d.cross(cam_pos - (a + b) * 0.5)
		if side.length_squared() < 0.000001:
			continue
		side = side.normalized() * width * 0.5
		# 이음매가 비지 않도록 조금 늘려 겹침
		var ext: Vector3 = d / seg * width * 0.25
		var a0: Vector3 = a - ext
		var b0: Vector3 = b + ext
		for v in [[a0 - side, dist, 0.0], [b0 - side, dist + seg, 0.0], [b0 + side, dist + seg, 1.0],
				[a0 - side, dist, 0.0], [b0 + side, dist + seg, 1.0], [a0 + side, dist, 1.0]]:
			_bolt_im.surface_set_color(c)
			_bolt_im.surface_set_uv(Vector2(v[1], v[2]))
			_bolt_im.surface_add_vertex(v[0])
		dist += seg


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
	_dt = dt
	_cam_basis = view.camera.global_transform.basis
	_smoke_cd -= dt
	_casing_cd -= dt
	for k in BUDGET:
		_budget[k] = maxi(1, int(ceil(float(BUDGET[k]) * _mult)))
	for l in [_dot, _star, _streak, _floor_flash, _scorch, _ground, _blob, _flame, _puff, _chunk, _casing]:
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
			# 사용자 값: r = 발광 세기(또는 바닥 무늬 값), g = 나이 0~1, b = 바닥 무늬 모양 번호(spin)
			buf[o + 16] = emit[w] if l.raw_emit else emit[w] * (1.0 - t)
			buf[o + 17] = t
			buf[o + 18] = sp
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
		if not b.primary and b.radius >= 4.5:
			# 궤도 드론 미사일: 청록 불꽃과 하얀 연기 꼬리
			w = 0.2
			c = MISSILE_COL
			hc = MISSILE_COL.lerp(Color.WHITE, 0.6)
			trail = spd * 0.04
			if _dt > 0.0 and rng.randf() < 30.0 * _dt:
				_spawn(_puff, p - dir * 0.3, Vector3(0, 0.4, 0) + _rand_unit() * 0.3, rng.randf_range(0.35, 0.55), 0.08, 0.2,
						Color(0.92, 0.93, 0.95), Color(0.75, 0.76, 0.78), _rand_unit(), 0.0)
		elif not b.primary:
			w = 0.16
			c = SPLINTER_COL
			hc = SPLINTER_COL.lerp(Color.WHITE, 0.5)
			trail = spd * 0.03
		elif b.burst:
			# 작렬탄: 붉게 달아오른 굵은 탄
			w = (0.42 if b.crit else 0.32) * clampf(b.radius / 4.0, 0.7, 1.8)
			c = BURST_COL
			hc = Color(1.0, 0.85, 0.6)
			trail = minf(spd * 0.06, maxf(0.0, dist_m - mdist * 0.6))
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
