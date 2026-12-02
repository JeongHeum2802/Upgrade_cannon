class_name RunView3D
extends Node3D
## 런 화면을 비스듬한 탑뷰 3D로 그립니다.
## 시뮬레이션(CannonRun)은 바닥 평면의 2D 좌표(px)로 계산하고, 여기서는 그 결과를 읽어 그리기만 합니다.
## 좌표 변환: 2D (x, y) → 3D (x, 0, z), 1px = PX 미터, 대포 위치가 원점.

const PX: float = 0.02
const MAX_MONSTERS: int = 1500
const MAX_BULLETS: int = 1500
const MAX_PICKUPS: int = 2000
const MAX_BOSSES: int = 8

## 모델은 tools/blender/build_assets.py 로 만든 .glb 입니다 (정점 색 + "Glow" 재질).
const MODEL_DIR: String = "res://assets/models/"
const MONSTER_SHADER: Shader = preload("res://assets/shaders/monster.gdshader")
const TINT_SHADER: Shader = preload("res://assets/shaders/tinted.gdshader")
const BEAM_SHADER: Shader = preload("res://assets/shaders/vfx_beam.gdshader")
## 시뮬레이션 몬스터 종류(보스는 boss id) → 모델 파일, 움직임
const MONSTER_MODELS: Dictionary = {
	"slime": "slime", "runner": "zombie", "beetle": "golem", "bomber": "mage",
	"slime_king": "slime_king", "carapace_queen": "golem_boss",
	"cactling": "cactling", "scorpion": "scorpion", "scarab": "scarab", "powder_jar": "powder_jar",
	"giant_scorpion": "giant_scorpion", "sand_worm": "sand_worm",
	"snowling": "snowling", "ice_wolf": "ice_wolf", "mammoth": "mammoth", "frost_wisp": "frost_wisp",
	"big_snowman": "big_snowman", "yeti": "yeti",
}
const MONSTER_ANIM: Dictionary = {
	"slime": "bounce", "runner": "waddle", "beetle": "stomp", "bomber": "hover",
	"slime_king": "bounce", "carapace_queen": "stomp",
	"cactling": "bounce", "scorpion": "waddle", "scarab": "stomp", "powder_jar": "waddle",
	"giant_scorpion": "waddle", "sand_worm": "stomp",
	"snowling": "bounce", "ice_wolf": "waddle", "mammoth": "stomp", "frost_wisp": "hover",
	"big_snowman": "waddle", "yeti": "stomp",
}
## 판정 반경 대비 그리기 배율 (가늘고 작은 모델을 알아보기 쉽게, 판정은 그대로)
## 카메라가 멀어진 뒤(원거리 사격 시점) 작게 보이지 않도록 모든 몬스터를 MONSTER_VIS_BASE 배로 그립니다.
const MONSTER_VIS_BASE: float = 1.0 ## 판정 크기(monster_size_mult 반영)를 그대로 그림
## 대포 모델(바깥 벽 반경 약 0.8m)을 판정 반경 CANNON_RADIUS 에 맞춰 키웁니다
const CANNON_MODEL_WALL_R: float = 0.8
const CANNON_VIS: float = CannonRun.CANNON_RADIUS * PX / CANNON_MODEL_WALL_R
## 포탑 모델 기준 반경 (포신 위치 계산용, 모델 좌표)
const TURRET_MODEL_R: float = 0.48
const MONSTER_VIS_SCALE: Dictionary = {"runner": 1.3, "bomber": 1.2, "scorpion": 1.3, "powder_jar": 1.2, "giant_scorpion": 1.4, "ice_wolf": 1.3, "frost_wisp": 1.2}

var run: CannonRun
var camera: Camera3D

var _mon_mms: Dictionary = {} ## 모델 키 → MultiMesh
var _mon_counts: Dictionary = {}
var _elite_mm: MultiMesh
var _bullet_mm: MultiMesh
var _pickup_mm: MultiMesh ## 고철
var _core_mm: MultiMesh
var _im: ImmediateMesh
var _line_mat: StandardMaterial3D
var _beam_im: ImmediateMesh ## 레이저·레일건 광선 띠 (전용 셰이더, 가산 발광)
var _beam_mat: ShaderMaterial
var _fx_dt: float = 0.0
var _turret: Node3D
var _body_mat: ShaderMaterial
var _overlay: Control
var _time: float = 0.0
var _vfx: RunVfx3D
var _env: Environment
var _barrel: MeshInstance3D
var _barrel_rest: Vector3 = Vector3.ZERO
var _recoil: float = 0.0 ## 포신 반동 (1 → 0)
var _barrel_mat: StandardMaterial3D
var _glow_mat: StandardMaterial3D ## 포탑 발광 부품 (대포 색으로 빛남)
var _head: MeshInstance3D
var _head_default: Mesh ## 차체 기본 포탑
var _muzzle_fwd: float = 0.0 ## 포구 위치 (포탑 모델 좌표). 진화 model.muzzle 로 바뀜
var _muzzle_h: float = 0.1
var _barrel_default: Mesh ## 차체 기본 포신 (진화 전용 모델이 없을 때)
var _shown_evolution: String = "" ## 지금 화면에 붙은 포신이 어느 진화 것인지
var _barrel_spin: float = 0.0 ## 진화 모델의 최대 회전 속도 (rad/s, 0 = 돌지 않음)
var _spin_power: float = 0.0 ## 쏘는 동안 1로 오르고 멈추면 서서히 0
var _shake: float = 0.0 ## 화면 흔들림 세기 (0 ~ 1)
var _base_h_offset: float = 0.0

# 카메라 조작 상태: 우클릭 드래그 회전, 휠 줌, C 초기화
var cam_target: Vector3 = Vector3.ZERO
var cam_yaw: float = 0.0
var cam_pitch: float = 55.0
var cam_dist: float = 19.0
var _rotating: bool = false
var _drag_px: float = 0.0

# 보스 등장 컷씬 카메라: 들어가기(IN) → 머무르기 → 돌아오기(OUT). 시간은 CannonRun.BOSS_INTRO_DURATION 기준(초).
const INTRO_IN: float = 0.65
const INTRO_OUT: float = 0.6
const INTRO_DIST: float = 9.0 ## 보스를 비출 때 카메라 거리 (월드 단위)
const INTRO_PITCH: float = 24.0 ## 보스를 올려다보듯 낮은 각도
var _intro_active: bool = false
var _intro_shaken: bool = false


func _ready() -> void:
	_build_environment()
	_build_camera()
	_build_ground()
	_build_props()
	_build_cannon()
	var mon_body: ShaderMaterial = ShaderMaterial.new()
	mon_body.shader = MONSTER_SHADER
	var mon_glow: ShaderMaterial = ShaderMaterial.new()
	mon_glow.shader = MONSTER_SHADER
	mon_glow.set_shader_parameter("glow", 0.7)
	for key in MONSTER_MODELS:
		var mesh: Mesh = _load_model(MONSTER_MODELS[key], mon_body, mon_glow)
		if mesh == null:
			var sphere: SphereMesh = SphereMesh.new()
			sphere.height = 2.0
			sphere.radial_segments = 12
			sphere.rings = 6
			sphere.material = mon_body
			mesh = sphere
		var cap: int = MAX_BOSSES if MonsterTable.BOSSES.has(key) else MAX_MONSTERS
		_mon_mms[key] = _make_mm(mesh, null, cap, true, true)
		_mon_counts[key] = 0
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 1.2
	torus.outer_radius = 1.45
	torus.rings = 16
	torus.ring_segments = 4
	_elite_mm = _make_mm(torus, _unshaded_vertex_mat(), 400, false)
	var bullet_mesh: SphereMesh = SphereMesh.new()
	bullet_mesh.radius = 1.0
	bullet_mesh.height = 2.0
	bullet_mesh.radial_segments = 8
	bullet_mesh.rings = 4
	_bullet_mm = _make_mm(bullet_mesh, _unshaded_vertex_mat(), MAX_BULLETS, false)
	# 자원 드롭: 고철(놋쇠 톱니), 코어(빛나는 수정). 모델이 없으면 상자로 대신합니다.
	var res_mat: StandardMaterial3D = _vc_mat()
	res_mat.roughness = 0.45
	res_mat.metallic = 0.3
	var core_glow: StandardMaterial3D = _vc_mat()
	core_glow.emission_enabled = true
	core_glow.emission = Color(0.2, 0.85, 1.0)
	core_glow.emission_energy_multiplier = 1.4
	for spec in [["scrap", MAX_PICKUPS], ["core", 200]]:
		var m: Mesh = _load_model(spec[0], res_mat, core_glow)
		var mat: Material = null
		if m == null:
			var box: BoxMesh = BoxMesh.new()
			box.size = Vector3.ONE * 0.6
			m = box
			mat = _lit_vertex_mat()
		# 인스턴스 색을 쓰지 않아야 모델의 정점 색이 그대로 나옵니다
		var mm: MultiMesh = _make_mm(m, mat, spec[1], false, true)
		if spec[0] == "scrap":
			_pickup_mm = mm
		else:
			_core_mm = mm

	_im = ImmediateMesh.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_line_mat = _unshaded_vertex_mat()
	_line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_im = ImmediateMesh.new()
	var bmi: MeshInstance3D = MeshInstance3D.new()
	bmi.mesh = _beam_im
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bmi)
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = BEAM_SHADER

	# 체력 바와 피해 숫자는 3D 위치를 화면 좌표로 바꿔 2D로 그립니다 (HUD 아래 층).
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	layer.add_child(_overlay)

	# 전투 연출 이펙트 (보기 전용, RunVfx3D)
	_vfx = RunVfx3D.new()
	_vfx.view = self
	_vfx.run = run
	add_child(_vfx)
	run.vfx.connect(_vfx.on_event)
	_apply_glow()
	Settings.changed.connect(_apply_glow)


# =====================================================================
# 구성
# =====================================================================

func _build_environment() -> void:
	# 맑은 초원 하늘 (컨셉 아트 기준)
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	var reg: Dictionary = run.region
	sky_mat.sky_top_color = reg.get("sky_top", Color(0.32, 0.56, 0.9))
	sky_mat.sky_horizon_color = reg.get("sky_horizon", Color(0.78, 0.87, 0.95))
	sky_mat.ground_horizon_color = reg.get("sky_ground", Color(0.6, 0.72, 0.6))
	sky_mat.ground_bottom_color = Color(0.25, 0.4, 0.22)
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.08
	env.fog_enabled = true
	env.fog_light_color = reg.get("fog", Color(0.74, 0.84, 0.94))
	env.fog_density = 0.001
	env.fog_sky_affect = 0.0
	# 빛 번짐(glow): 1보다 밝은 것(이펙트, 발광 부품)만 번지게. 그래픽 품질 "보통" 이상에서 켭니다 (_apply_glow).
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_env = env
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	sun.light_color = run.region.get("sun", Color(1.0, 0.95, 0.86))
	sun.light_energy = 1.25
	sun.shadow_enabled = Settings.shadows_enabled() # 그래픽 품질 "낮음"이면 그림자 끔
	sun.directional_shadow_max_distance = 140.0
	add_child(sun)


func _build_camera() -> void:
	camera = Camera3D.new()
	var cfg: BalanceConfig = run.cfg
	if cfg.camera_orthographic:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = cfg.camera_ortho_size
	else:
		camera.fov = cfg.camera_fov
	camera.far = 700.0
	add_child(camera)
	# 오른쪽 강화 패널만큼 대포를 화면 왼쪽으로 옮깁니다.
	camera.h_offset = cfg.camera_h_offset
	camera.current = true
	reset_camera()


func reset_camera() -> void:
	cam_target = Vector3.ZERO
	cam_yaw = 0.0
	cam_pitch = run.cfg.camera_pitch_deg
	cam_dist = run.cfg.camera_distance
	_apply_camera()


func _apply_camera() -> void:
	_place_camera(cam_target, cam_yaw, cam_pitch, cam_dist, 1.0)


## side: 오른쪽 패널만큼 옆으로 미는 정도 (1 = 평소, 0 = 화면 정가운데. 컷씬에서 HUD 를 숨길 때 씀)
func _place_camera(target: Vector3, yaw: float, pitch: float, dist: float, side: float) -> void:
	var p: float = deg_to_rad(pitch)
	var offset: Vector3 = Vector3(sin(yaw) * cos(p), sin(p), cos(yaw) * cos(p)) * dist
	camera.position = target + offset
	if run.cfg.camera_orthographic:
		camera.size = run.cfg.camera_ortho_size * dist / run.cfg.camera_distance
	camera.look_at(target, Vector3.UP)
	# 대포를 화면 가운데(오른쪽 패널 제외)에 두는 옆 밀기 값도 거리에 비례시켜야
	# 줌을 해도 대포가 같은 화면 위치에 머뭅니다 (고정값이면 줌할 때 대포가 옆으로 흘러감)
	camera.h_offset = run.cfg.camera_h_offset * dist / run.cfg.camera_distance * side
	_base_h_offset = camera.h_offset


## 보스 등장 컷씬 동안 카메라를 보스 앞으로 옮겼다가 원래 시점(사용자가 돌리고 당긴 그대로)으로 돌려놓습니다.
func _update_boss_intro() -> void:
	if not run.is_boss_intro():
		if _intro_active:
			_intro_active = false
			_apply_camera()
		return
	if not _intro_active:
		_intro_active = true
		_intro_shaken = false
	var t: float = run.boss_intro_elapsed()
	var total: float = CannonRun.BOSS_INTRO_DURATION
	var k: float = 1.0
	if t < INTRO_IN:
		k = ease(t / INTRO_IN, -2.4)
	elif t > total - INTRO_OUT:
		k = ease((total - t) / INTRO_OUT, -2.4)
	var b: CannonRun.Monster = run.boss_intro_ref
	var r: float = b.radius * PX
	var focus: Vector3 = to_world(b.pos, r * 0.9)
	# 대포 쪽에서 보스 얼굴을 바라보도록 (보스 모델은 대포를 향함)
	var to_c: Vector2 = CannonRun.CANNON_POS - b.pos
	var boss_yaw: float = atan2(to_c.x, to_c.y)
	# 머무는 동안 아주 천천히 앞으로 밀어 정지 화면처럼 보이지 않게
	var push: float = 1.0 - 0.12 * clampf((t - INTRO_IN) / (total - INTRO_IN - INTRO_OUT), 0.0, 1.0)
	_place_camera(cam_target.lerp(focus, k), lerp_angle(cam_yaw, boss_yaw, k),
		lerpf(cam_pitch, INTRO_PITCH, k), lerpf(cam_dist, INTRO_DIST * push, k), 1.0 - k)
	# 보스 이름이 찍히는 순간 화면을 한 번 크게 흔듦
	if not _intro_shaken and t >= RunHud.INTRO_TITLE_AT:
		_intro_shaken = true
		shake(0.55)


func _unhandled_input(event: InputEvent) -> void:
	if run.is_boss_intro():
		return # 컷씬 중에는 카메라 조작을 받지 않음
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null:
		match mb.button_index:
			MOUSE_BUTTON_RIGHT:
				if mb.pressed:
					_rotating = true
					_drag_px = 0.0
				else:
					_rotating = false
					# 끌지 않고 짧게 누른 우클릭은 집중 포격 조준 취소
					if _drag_px < 6.0:
						run.aiming_skill = -1
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					cam_dist = maxf(run.cfg.camera_zoom_min, cam_dist * 0.9)
					_apply_camera()
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					cam_dist = minf(run.cfg.camera_zoom_max, cam_dist * 1.1)
					_apply_camera()
		return
	var mm: InputEventMouseMotion = event as InputEventMouseMotion
	if mm != null and _rotating:
		_drag_px += mm.relative.length()
		var sens: float = run.cfg.camera_rotate_sensitivity
		cam_yaw -= deg_to_rad(mm.relative.x * sens)
		cam_pitch = clampf(cam_pitch + mm.relative.y * sens, run.cfg.camera_pitch_min, run.cfg.camera_pitch_max)
		_apply_camera()
		return
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and event.is_action_pressed("camera_reset"):
		reset_camera()


func _build_ground() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(700, 700)
	# 풀밭 얼룩: 노이즈를 초록 계열 그라디언트로 칠합니다.
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.4, 0.7, 1.0])
	grad.colors = PackedColorArray(run.region.get("ground", [Color(0.27, 0.39, 0.14), Color(0.35, 0.47, 0.17), Color(0.43, 0.54, 0.21), Color(0.53, 0.49, 0.28)]))
	var tex: NoiseTexture2D = NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = grad
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.uv1_scale = Vector3(10, 10, 1)
	mat.roughness = 1.0
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.mesh = plane
	ground.material_override = mat
	add_child(ground)
	# 원근감을 위한 옅은 격자 (2m 간격)
	var grid: ImmediateMesh = ImmediateMesh.new()
	var gmat: StandardMaterial3D = _unshaded_vertex_mat()
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grid.surface_begin(Mesh.PRIMITIVE_TRIANGLES, gmat)
	grid.surface_set_color(Color(0, 0, 0, 0.05))
	var half: float = ceilf(run.cfg.spawn_distance * PX / 2.0) * 2.0 + 4.0
	var w: float = 0.03
	var x: float = -half
	while x <= half:
		_quad_to(grid, Vector3(x - w, 0.01, -half), Vector3(x + w, 0.01, -half), Vector3(x + w, 0.01, half), Vector3(x - w, 0.01, half))
		_quad_to(grid, Vector3(-half, 0.01, x - w), Vector3(half, 0.01, x - w), Vector3(half, 0.01, x + w), Vector3(-half, 0.01, x + w))
		x += 2.0
	grid.surface_end()
	var gi: MeshInstance3D = MeshInstance3D.new()
	gi.mesh = grid
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gi)


func _build_cannon() -> void:
	var r: float = TURRET_MODEL_R
	var stone: StandardMaterial3D = _vc_mat()
	var base_mesh: Mesh = _load_model("cannon_base", stone, stone)
	if base_mesh == null:
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = r * 1.05
		cyl.bottom_radius = r * 1.3
		cyl.height = 0.45
		base_mesh = cyl
	var base: MeshInstance3D = MeshInstance3D.new()
	base.mesh = base_mesh
	if base_mesh is CylinderMesh:
		base.position.y = 0.225
	base.scale = Vector3.ONE * CANNON_VIS
	add_child(base)

	_turret = Node3D.new()
	_turret.position.y = 0.55 * CANNON_VIS
	_turret.scale = Vector3.ONE * CANNON_VIS
	add_child(_turret)
	_body_mat = ShaderMaterial.new()
	_body_mat.shader = TINT_SHADER
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.vertex_color_use_as_albedo = true
	_glow_mat.emission_enabled = true
	_glow_mat.roughness = 0.25
	_glow_mat.metallic_specular = 0.8
	var head_mesh: Mesh = _load_model(run.chassis.turret_model, _body_mat, _glow_mat)
	var head: MeshInstance3D = MeshInstance3D.new()
	if head_mesh == null:
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(r * 1.5, r * 1.0, r * 1.4)
		box.material = _body_mat
		head_mesh = box
	head.mesh = head_mesh
	_turret.add_child(head)
	_head = head
	_head_default = head_mesh
	# 포신은 터렛의 +X 방향. 모델은 길이 1(x 0~1), 반경 1이라 차체 수치로 스케일합니다.
	_barrel_mat = stone
	var no_barrel: bool = run.chassis.barrel_model == ""
	var barrel_mesh: Mesh = null if no_barrel else _load_model(run.chassis.barrel_model, stone, stone)
	var barrel: MeshInstance3D = MeshInstance3D.new()
	var blen: float = run.chassis.barrel_length
	var rad: float = run.chassis.barrel_radius
	if barrel_mesh == null and not no_barrel:
		var bc: CylinderMesh = CylinderMesh.new()
		bc.top_radius = 1.0
		bc.bottom_radius = 1.0
		bc.height = 1.0
		bc.material = stone
		barrel_mesh = bc
		barrel.rotation_degrees = Vector3(0, 0, -90)
		barrel.position = Vector3(r * 0.6 + blen * 0.4, 0.1, 0)
		barrel.scale = Vector3(rad, blen, rad)
	else:
		barrel.position = Vector3(r * 0.6 - blen * 0.1, 0.1, 0)
		barrel.scale = Vector3(blen, rad, rad)
	barrel.mesh = barrel_mesh
	_turret.add_child(barrel)
	_barrel = barrel
	_barrel_rest = barrel.position
	_barrel_default = barrel_mesh
	_set_muzzle({})


## 진화 카드의 "model" 항목으로 포탑·포신 모델을 바꿉니다.
## {"turret": 포탑 모델, "barrel": 포신 모델("" = 포신 없음), "barrel_spin": 초당 회전(rad)}
## 적지 않은 칸은 차체 기본 모델을 그대로 씁니다. 포신 모델은 기본 포신과 같은 좌표계
## (길이 1, 반경 1, +X)로 만들어 차체의 포신 길이·반경 스케일을 그대로 씁니다. 포탑 모델은 실제 크기(m).
func _apply_evolution_model() -> void:
	_shown_evolution = run.evolution
	var model: Dictionary = run.evolution_def.get("model", {})
	_barrel_spin = float(model.get("barrel_spin", 0.0))
	_set_muzzle(model)
	var mesh: Mesh = _barrel_default
	if model.has("barrel"):
		if String(model["barrel"]) == "":
			mesh = null
		else:
			var m: Mesh = _load_model(String(model["barrel"]), _barrel_mat, _barrel_mat)
			if m != null and not (_barrel_default is CylinderMesh):
				mesh = m
	_barrel.mesh = mesh
	_barrel.rotation.x = 0.0
	var head: Mesh = _head_default
	if model.has("turret"):
		var hm: Mesh = _load_model(String(model["turret"]), _body_mat, _glow_mat)
		if hm != null:
			head = hm
	_head.mesh = head


## 초원 소품: 나무·바위는 생성 거리 바깥, 풀·꽃은 전장 전체, 먼 산과 성은 배경.
func _build_props() -> void:
	var mat: StandardMaterial3D = _vc_mat()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261129
	var spawn_m: float = run.cfg.spawn_distance * PX
	# 지역별 소품 비율 (RegionTable 의 props)
	var props: Dictionary = run.region.get("props", {"tree_round": 3.0, "tree_pine": 1.0, "bush": 2.0})
	var trees: Array[Mesh] = []
	var tree_w: Array[float] = []
	var w_total: float = 0.0
	for n in props.keys():
		var m: Mesh = _load_model(String(n), mat, mat)
		if m != null:
			trees.append(m)
			tree_w.append(float(props[n]))
			w_total += float(props[n])
	if trees.is_empty():
		return # 모델이 아직 임포트되지 않음
	for i in 220:
		var d: float = rng.randf_range(spawn_m * 1.08, spawn_m * 1.9)
		var pick: float = rng.randf() * w_total
		var ti: int = 0
		while ti < trees.size() - 1 and pick > tree_w[ti]:
			pick -= tree_w[ti]
			ti += 1
		var mesh: Mesh = trees[ti]
		_place(mesh, _polar(rng, d), rng.randf_range(0.8, 1.35), rng.randf() * TAU, true)
	var rock: Mesh = _load_model("rock", mat, mat)
	if rock != null:
		for i in int(90 * float(run.region.get("rocks", 1.0))):
			var d: float = rng.randf_range(4.0, spawn_m * 1.8)
			var s: float = rng.randf_range(0.15, 0.3) if d < spawn_m + 1.0 else rng.randf_range(0.5, 1.5)
			_place(rock, _polar(rng, d), s, rng.randf() * TAU, d > spawn_m)
	var mountain: Mesh = _load_model(String(run.region.get("backdrop", "mountain")), mat, mat)
	if mountain != null:
		for i in 9:
			var a: float = TAU * float(i) / 9.0 + rng.randf_range(-0.2, 0.2)
			var d: float = rng.randf_range(spawn_m * 3.2, spawn_m * 3.9)
			_place(mountain, Vector3(cos(a) * d, 0, sin(a) * d), rng.randf_range(2.2, 3.4), rng.randf() * TAU, false)
	var landmark: String = String(run.region.get("landmark", "castle"))
	var castle: Mesh = _load_model(landmark, mat, mat) if landmark != "" else null
	if castle != null:
		var a: float = deg_to_rad(-110.0)
		_place(castle, Vector3(cos(a) * spawn_m * 2.3, 0, sin(a) * spawn_m * 2.3), 2.6, -a - PI * 0.5, false)
	# 풀과 꽃은 수가 많아 MultiMesh로 그립니다.
	for spec in [[run.region.get("grass_model", "grass"), 6000, 1.2, 2.2], [run.region.get("flower_model", "flower"), 1500, 1.0, 1.6]]:
		if String(spec[0]) == "":
			continue
		var m: Mesh = _load_model(String(spec[0]), mat, mat)
		if m == null:
			continue
		var count: int = int(float(spec[1]) * float(run.region.get("grass", 1.0)))
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = count
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		for i in count:
			var d: float = sqrt(rng.randf()) * spawn_m * 1.6 + 1.2
			var s: float = rng.randf_range(spec[2], spec[3])
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), _polar(rng, d)))


func _polar(rng: RandomNumberGenerator, d: float) -> Vector3:
	var a: float = rng.randf() * TAU
	return Vector3(cos(a) * d, 0.0, sin(a) * d)


func _place(mesh: Mesh, pos: Vector3, s: float, yaw: float, shadow: bool) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = yaw
	mi.scale = Vector3.ONE * s
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## .glb 를 읽어 메시 하나로 합칩니다 (본체 + 발광 부품). 표면 재질은 Body/Glow 에 맞춰 바꿔 끼웁니다.
## 파일이 없거나 아직 임포트되지 않았으면 null.
func _load_model(model: String, body: Material, glow: Material) -> Mesh:
	var path: String = MODEL_DIR + model + ".glb"
	if not ResourceLoader.exists(path):
		push_warning("모델 없음: %s (에디터에서 임포트 필요)" % path)
		return null
	var scene: PackedScene = load(path)
	var root: Node = scene.instantiate()
	var found: Array[MeshInstance3D] = []
	_collect_mesh_instances(root, found)
	var out: ArrayMesh = ArrayMesh.new()
	for mi in found:
		for s in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(s)
			var is_glow: bool = (src != null and src.resource_name.begins_with("Glow")) or mi.name.ends_with("_glow")
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mi.mesh.surface_get_arrays(s))
			out.surface_set_material(out.get_surface_count() - 1, glow if is_glow else body)
	root.free()
	return out if out.get_surface_count() > 0 else null


func _collect_mesh_instances(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append(n)
	for c in n.get_children():
		_collect_mesh_instances(c, out)


## 정점 색을 그대로 쓰는 기본 재질 (대포 받침, 소품)
func _vc_mat() -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	return m


func _make_mm(mesh: Mesh, mat: Material, cap: int, shadows: bool, custom: bool = false) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not custom
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = cap
	mm.visible_instance_count = 0
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if mat != null:
		mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mm


func _lit_vertex_mat() -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.75
	return m


func _unshaded_vertex_mat() -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# =====================================================================
# 타격감: 포신 반동, 화면 흔들림, 빛 번짐 (RunVfx3D 가 부름)
# =====================================================================

## 포구 위치: 차체 muzzle_forward/height, 진화 model.muzzle = [앞, 높이] 가 있으면 그것 (포탑 모델 좌표)
func _set_muzzle(model: Dictionary) -> void:
	var fwd: float = run.chassis.muzzle_forward
	if fwd <= 0.0:
		fwd = TURRET_MODEL_R * 0.6 + run.chassis.barrel_length * 0.9
	_muzzle_fwd = fwd
	_muzzle_h = run.chassis.muzzle_height
	if model.has("muzzle"):
		_muzzle_fwd = float(model["muzzle"][0])
		_muzzle_h = float(model["muzzle"][1])


## 포구 끝까지의 거리 (m, 대포 중심에서 수평으로)
func muzzle_dist() -> float:
	return _muzzle_fwd * CANNON_VIS


## 포구 끝의 3D 위치. dir 은 수평 단위 벡터 (시뮬레이션 x → 3D x, y → 3D z)
func muzzle_world(dir: Vector3) -> Vector3:
	return dir * muzzle_dist() + Vector3(0.0, _turret.position.y + _muzzle_h * CANNON_VIS, 0.0)


func recoil(amount: float) -> void:
	_recoil = maxf(_recoil, amount)
	_spin_power = 1.0


func shake(amount: float) -> void:
	_shake = minf(1.0, _shake + amount)


## 흔들림을 더하되 cap 까지만 쌓음 (이미 더 세게 흔들리는 중이면 그대로 둠)
func shake_capped(amount: float, cap: float) -> void:
	if _shake < cap:
		_shake = minf(cap, _shake + amount)


func _apply_glow() -> void:
	if _env != null:
		_env.glow_enabled = Settings.quality >= 1


func _update_feedback(delta: float, fx_dt: float) -> void:
	# 포신 반동: 뒤로 확 밀렸다가 빠르게 돌아옴
	_recoil *= exp(-fx_dt * 16.0)
	if _barrel != null:
		_barrel.position = _barrel_rest - Vector3(run.chassis.barrel_length * 0.22 * _recoil, 0.0, 0.0)
		# 회전 포신(개틀링): 쏘는 동안 돌고, 멈추면 천천히 멈춤
		if _barrel_spin > 0.0:
			_spin_power = maxf(0.0, _spin_power - fx_dt * 1.5)
			_barrel.rotation.x = fmod(_barrel.rotation.x + _barrel_spin * _spin_power * fx_dt, TAU)
	# 화면 흔들림: 세기의 제곱만큼 (작은 폭발은 살짝, 큰 폭발은 확실히). 거리에 비례해 화면상 크기를 맞춤
	_shake = maxf(0.0, _shake - delta * 1.8)
	var amp: float = _shake * _shake * 0.9 * cam_dist / run.cfg.camera_distance
	if amp > 0.0001:
		camera.h_offset = _base_h_offset + amp * sin(_time * 71.0) * cos(_time * 23.0)
		camera.v_offset = amp * sin(_time * 59.0 + 1.7) * cos(_time * 31.0)
	elif camera.v_offset != 0.0:
		camera.h_offset = _base_h_offset
		camera.v_offset = 0.0


# =====================================================================
# 좌표
# =====================================================================

func to_world(p: Vector2, y: float = 0.0) -> Vector3:
	return Vector3((p.x - CannonRun.CANNON_POS.x) * PX, y, (p.y - CannonRun.CANNON_POS.y) * PX)


## 마우스가 가리키는 바닥 지점을 시뮬레이션 좌표(px)로 돌려줍니다.
func mouse_sim_pos() -> Vector2:
	var mp: Vector2 = get_viewport().get_mouse_position()
	var from: Vector3 = camera.project_ray_origin(mp)
	var dir: Vector3 = camera.project_ray_normal(mp)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	if hit == null:
		return CannonRun.CANNON_POS
	var h: Vector3 = hit
	return Vector2(h.x / PX + CannonRun.CANNON_POS.x, h.z / PX + CannonRun.CANNON_POS.y)


# =====================================================================
# 매 프레임 갱신
# =====================================================================

func _process(delta: float) -> void:
	if run == null:
		return
	_time += delta
	# 이펙트 시간은 시뮬레이션과 같이 흐릅니다 (배속 반영, 카드 고르는 중에는 멈춤)
	var fx_dt: float = delta * CannonRun.SPEEDS[run.speed_index]
	if not run.current_offer.is_empty() or run.phase == CannonRun.Phase.ENDED or run.is_boss_intro():
		fx_dt = 0.0
	_update_boss_intro()
	_update_feedback(delta, fx_dt)
	_fx_dt = fx_dt
	_vfx.update(fx_dt)
	_update_cannon()
	_update_monsters()
	_update_bullets()
	_update_pickups()
	_update_ground_marks()
	_overlay.queue_redraw()


func _update_cannon() -> void:
	_turret.rotation.y = -run.aim_angle
	if run.evolution != _shown_evolution:
		_apply_evolution_model()
	# 기본 대포는 컨셉 아트의 주황색 그대로, 다른 차체·진화는 그 색으로 물들입니다.
	var col: Color = run.cannon_color()
	var recolor: float = 0.0 if run.evolution == "" and run.chassis.id == "basic" else 0.75
	if run.overheat_time > 0.0:
		col = Color(0.9, 0.3, 0.2)
		recolor = 0.85
	elif run.overdrive_time > 0.0:
		col = col.lerp(Color(1, 1, 0.4), 0.5) if recolor > 0.0 else Color(1, 0.9, 0.35)
		recolor = maxf(recolor, 0.5)
	_body_mat.set_shader_parameter("tint", col)
	_body_mat.set_shader_parameter("recolor", recolor)
	# 발광 부품: 대포 색으로 빛나고 살짝 맥동
	var gc: Color = col.lightened(0.2)
	_glow_mat.albedo_color = gc
	_glow_mat.emission = gc
	_glow_mat.emission_energy_multiplier = 0.9 + 0.25 * sin(_time * 3.0)


func _update_monsters() -> void:
	for key in _mon_counts:
		_mon_counts[key] = 0
	var n: int = mini(run.monsters.size(), MAX_MONSTERS)
	var ne: int = 0
	for i in n:
		var m: CannonRun.Monster = run.monsters[i]
		var key: String = m.boss if m.boss != "" else m.kind
		if not _mon_mms.has(key):
			key = "slime"
		var mm: MultiMesh = _mon_mms[key]
		var idx: int = _mon_counts[key]
		if idx >= mm.instance_count:
			continue
		_mon_counts[key] = idx + 1
		var vis: float = 1.0 if m.boss != "" else MONSTER_VIS_BASE
		var r: float = m.radius * PX * vis * float(MONSTER_VIS_SCALE.get(key, 1.0))
		# 대포를 바라보게 돌리고, 종류별로 간단한 움직임을 줍니다 (모델 앞 = +Z).
		var to_c: Vector2 = CannonRun.CANNON_POS - m.pos
		var basis: Basis = Basis(Vector3.UP, atan2(to_c.x, to_c.y))
		var ph: float = float(m.get_instance_id() % 997) * 0.61
		var lift: float = 0.0
		match MONSTER_ANIM.get(key, ""):
			"bounce":
				var s: float = sin(_time * 7.0 + ph)
				basis = basis * Basis.from_scale(Vector3(1.0 - 0.07 * s, 1.0 + 0.13 * s, 1.0 - 0.07 * s))
			"waddle":
				var s: float = sin(_time * 11.0 + ph)
				basis = basis * Basis(Vector3.BACK, 0.16 * s)
				lift = absf(s) * 0.08
			"stomp":
				var s: float = sin(_time * 4.0 + ph)
				basis = basis * Basis(Vector3.BACK, 0.06 * s)
			"hover":
				lift = 0.12 + 0.08 * sin(_time * 3.0 + ph)
		mm.set_instance_transform(idx, Transform3D(basis.scaled(Vector3.ONE * r), to_world(m.pos, lift * r)))
		# 상태 색조: rgb = 곱할 색, a = 피격 번쩍임
		var tint: Color = Color(1, 1, 1, 0)
		if m.frozen_time > 0.0:
			tint = Color(0.55, 0.85, 1.25, 0.35) # 빙결: 얼음빛
		elif m.flash > 0.0:
			tint.a = 1.0
		elif m.burn_time > 0.0:
			tint = Color(1.0, 0.6, 0.35, 0.15)
		elif m.corrode_time > 0.0:
			tint = Color(0.7, 1.0, 0.45, 0.12) # 부식: 산성 연두
		elif m.slow_time > 0.0:
			tint = Color(0.65, 0.85, 1.0, 0.1)
		mm.set_instance_custom_data(idx, tint)
		if (m.elite_trait != "" or m.boss != "") and ne < _elite_mm.instance_count:
			_elite_mm.set_instance_transform(ne, Transform3D(Basis.from_scale(Vector3(r, r, r)), to_world(m.pos, 0.04)))
			_elite_mm.set_instance_color(ne, Color(1, 0.3, 0.9) if m.boss == "" else Color(1, 0.25, 0.25))
			ne += 1
	for key in _mon_mms:
		_mon_mms[key].visible_instance_count = _mon_counts[key]
	_elite_mm.visible_instance_count = ne


## 탄환은 RunVfx3D 가 발광 머리와 꼬리로 그립니다. 여기서는 포물선 포탄만 그립니다.
func _update_bullets() -> void:
	var n: int = 0
	# 박격포 포탄과 포화 지대 포탄: 포물선으로 날아감 (여진은 포탄 없이 바닥 원만)
	for sh in _arc_shells():
		if n >= MAX_BULLETS:
			break
		var p: float = 1.0 - clampf(float(sh["t"]) / maxf(0.01, float(sh["max_t"])), 0.0, 1.0)
		var at: Vector2 = Vector2(sh["from"]).lerp(sh["to"], p)
		var h: float = 0.6 + 4.0 * p * (1.0 - p) * (2.5 * run.cfg.area_mult)
		_bullet_mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * 8.0 * PX), to_world(at, h)))
		_bullet_mm.set_instance_color(n, Color(0.35, 0.33, 0.3))
		n += 1
	_bullet_mm.visible_instance_count = n


## 공중에 그릴 포탄 목록 (박격포 무기 포탄 + 포화 지대 포탄)
func _arc_shells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var wm: WeaponMortar = run.weapon as WeaponMortar
	if wm != null:
		for sh in wm.shells:
			if int(sh["after"]) == 0:
				out.append(sh)
	for z in run.zone_shells:
		out.append({"from": CannonRun.CANNON_POS, "to": z["to"], "t": z["t"], "max_t": z["max_t"]})
	return out


func _update_pickups() -> void:
	var ns: int = 0
	var nc: int = 0
	for i in run.pickups.size():
		var p: CannonRun.Pickup = run.pickups[i]
		var spin: float = _time * 3.0 + float(i)
		var bob: float = 0.04 * sin(_time * 5.0 + float(i))
		if p.is_core:
			if nc >= _core_mm.instance_count:
				continue
			var s: float = 0.24
			var t: Transform3D = Transform3D(Basis(Vector3.UP, spin).scaled(Vector3.ONE * s), to_world(p.pos, (0.3 if p.pulled else 0.12) + bob))
			_core_mm.set_instance_transform(nc, t)
			nc += 1
		else:
			if ns >= _pickup_mm.instance_count:
				continue
			var s: float = 0.2
			# 톱니를 살짝 세워 돌리면 위에서 볼 때 반짝이며 굴러오는 느낌이 납니다
			var b: Basis = Basis(Vector3.UP, spin) * Basis(Vector3.RIGHT, 0.35)
			var t: Transform3D = Transform3D(b.scaled(Vector3.ONE * s), to_world(p.pos, (0.25 if p.pulled else 0.08) + bob))
			_pickup_mm.set_instance_transform(ns, t)
			ns += 1
	_pickup_mm.visible_instance_count = ns
	_core_mm.visible_instance_count = nc


## 바닥 표시: 사거리, 다음 웨이브 화살표, 폭발 링, 광선, 집중 포격 조준
func _update_ground_marks() -> void:
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _line_mat)
	var c0: Vector2 = CannonRun.CANNON_POS
	_ring(c0, run.get_stat("range"), 0.05 * run.cfg.area_mult, Color(1, 1, 1, 0.3), 128)
	if run.phase == CannonRun.Phase.REST:
		_im.surface_set_color(Color(1, 0.35, 0.25, 0.85))
		for a in run.next_wave_dirs:
			var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
			var side: Vector3 = Vector3(-dir.z, 0.0, dir.x) * 0.35 * run.cfg.area_mult
			# 다음 웨이브 방향 화살표: 사거리 원 바로 안쪽, 들판 크기에 맞춘 크기
			var tip: Vector3 = dir * (run.get_stat("range") * PX * 0.9) + Vector3(0, 0.05, 0)
			var back: Vector3 = tip - dir * 0.7 * run.cfg.area_mult
			_tri(tip, back + side, back - side)
	for f in run.fxs:
		var t: float = clampf(f.life / f.max_life, 0.0, 1.0)
		var c: Color = f.color
		c.a = t
		match f.kind:
			"ring":
				_ring(f.pos, f.radius * (1.2 - 0.4 * t), 0.1 * run.cfg.area_mult, c, 28)
			"beam":
				_line(f.pos, f.to, (0.12 * t + 0.03) * run.cfg.area_mult, c, 0.55)
			"bolt":
				_line(f.pos, f.to, 0.05 * run.cfg.area_mult, c, 0.35)
			"rail":
				# 레일건 자국: 바닥에 옅게 남는 그을린 빛 (광선 자체는 _draw_beams)
				var lc: Color = f.color.lightened(0.2)
				_line(f.pos + (f.to - f.pos).normalized() * 30.0, f.to, f.radius * 2.0 * PX * (0.6 + 0.4 * t), Color(lc.r, lc.g, lc.b, 0.18 * t), 0.03)
	_draw_beams()
	for b in run.pending_barrages:
		var p: Vector2 = b["pos"]
		_ring(p, run.area(90.0), 0.06 * run.cfg.area_mult, Color(1, 0.3, 0.2, 0.9), 40)
		_ring(p, run.area(90.0) * float(b["t"]), 0.04 * run.cfg.area_mult, Color(1, 0.3, 0.2, 0.5), 40)
	# 박격포 착탄 예고 원 (떨어질수록 안쪽 원이 커짐)
	var wm: WeaponMortar = run.weapon as WeaponMortar
	if wm != null:
		for sh in wm.shells:
			var k: float = 1.0 - clampf(float(sh["t"]) / maxf(0.01, float(sh["max_t"])), 0.0, 1.0)
			_ring(sh["to"], float(sh["radius"]), 0.03 * run.cfg.area_mult, Color(1, 0.55, 0.2, 0.45), 24)
			_ring(sh["to"], float(sh["radius"]) * k, 0.03 * run.cfg.area_mult, Color(1, 0.55, 0.2, 0.3), 24)
	if run.shell_zone_time > 0.0:
		_ring(run.shell_zone_pos, run.area(CannonRun.SHELL_ZONE_RADIUS), 0.06 * run.cfg.area_mult, Color(1, 0.3, 0.2, 0.8), 48)
	for z in run.zone_shells:
		_ring(z["to"], run.area(float(z.get("r", CannonRun.SHELL_ZONE_SPLASH))), 0.03 * run.cfg.area_mult, Color(1, 0.3, 0.2, 0.4), 20)
	# 미끼 신호기: 미끼 자리와 끌어들이는 반경
	if run.decoy_time > 0.0:
		_ring(run.decoy_pos, 14.0, 0.08 * run.cfg.area_mult, Color(1, 0.9, 0.3, 0.95), 16)
		_ring(run.decoy_pos, run.area(CannonRun.DECOY_RADIUS), 0.03 * run.cfg.area_mult, Color(1, 0.9, 0.3, 0.35), 48)
	# 중력탄: 끌어모으는 반경이 점점 좁아짐
	if run.gravity_time > 0.0:
		var gk: float = run.gravity_time / CannonRun.GRAVITY_TIME
		_ring(run.gravity_pos, run.area(CannonRun.GRAVITY_RADIUS), 0.05 * run.cfg.area_mult, Color(0.7, 0.4, 1.0, 0.8), 40)
		_ring(run.gravity_pos, run.area(CannonRun.GRAVITY_RADIUS) * gk, 0.04 * run.cfg.area_mult, Color(0.7, 0.4, 1.0, 0.5), 40)
	# 광선 회전: 사거리 끝까지 도는 광선
	if run.sweep_time > 0.0:
		var sw_end: Vector2 = CannonRun.CANNON_POS + Vector2.from_angle(run.sweep_angle) * run.get_stat("range")
		var sc: Color = run.cannon_color().lightened(0.3)
		_line(CannonRun.CANNON_POS, sw_end, 0.4 * run.cfg.area_mult, Color(sc.r, sc.g, sc.b, 0.4), 0.55)
		_line(CannonRun.CANNON_POS, sw_end, 0.1 * run.cfg.area_mult, Color(1, 1, 1, 0.9), 0.56)
	# 궤도 드론
	for dp in run.drone_positions():
		_ring(dp, 9.0, 0.06 * run.cfg.area_mult, Color(0.6, 0.9, 1.0, 0.95), 12)
	if run.aiming_skill >= 0:
		var aim_r: float = float(CannonRun.AIM_SKILLS.get(run.skills[run.aiming_skill], 90.0))
		_ring(mouse_sim_pos(), run.area(aim_r), 0.05 * run.cfg.area_mult, Color(1, 1, 1, 0.7), 40)
	_im.surface_end()


## 레이저·레일건 광선: 카메라를 향한 띠를 광선 셰이더로 그리고, 결정·명중점·광선 위에 파티클을 뿌립니다.
func _draw_beams() -> void:
	_beam_im.clear_surfaces()
	var beams: PackedVector2Array = run.weapon.get_beams()
	var rails: Array = []
	for f in run.fxs:
		if f.kind == "rail":
			rails.append(f)
	if beams.is_empty() and rails.is_empty():
		return
	_beam_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _beam_mat)
	if not beams.is_empty():
		var lc: Color = run.cannon_color()
		var boost: float = 3.0 if run.beam_expand_time > 0.0 else 1.0
		var flicker: float = 0.9 + 0.1 * sin(_time * 37.0) * sin(_time * 23.0)
		var w: float = 0.45 * boost * flicker * run.cfg.area_mult
		# 광선 확장: 판정 폭(run._line_damage 의 반폭 area(22))만큼 몸통이 굵어지고 바깥으로 넓게 번짐
		var hit_w: float = run.area(22.0) * 2.0 * PX if run.beam_expand_time > 0.0 else 0.0
		for k in range(0, beams.size() - 1, 2):
			var a: Vector3 = _beam_start(beams[k], beams[k + 1])
			var b: Vector3 = to_world(beams[k + 1], 0.55)
			if hit_w > 0.0:
				_beam_quad(a, b, hit_w * 2.2 * flicker, Color(lc.r, lc.g, lc.b, 0.5))
				_beam_quad(a, b, hit_w * 1.1 * flicker, Color(lc.r, lc.g, lc.b, 1.0))
			else:
				_beam_quad(a, b, w, Color(lc.r, lc.g, lc.b, 1.0))
			_vfx.laser_beam(a, b, lc, boost, _fx_dt)
	for f in rails:
		# 레일건: 처음엔 넓고 눈부시다가 가늘어지며 사라짐 (radius = 판정 반폭 px)
		var t: float = clampf(f.life / f.max_life, 0.0, 1.0)
		# 몸통 폭 ≈ 판정 폭, 바깥 번짐은 그 두 배 남짓 (광선 확장 중에는 판정 폭이 1.6배라 함께 커짐)
		var w2: float = f.radius * 2.0 * PX
		var a2: Vector3 = _beam_start(f.pos, f.to)
		var b2: Vector3 = to_world(f.to, 0.55)
		var rc: Color = f.color
		_beam_quad(a2, b2, w2 * 2.2 * (0.5 + 0.5 * t * t), Color(rc.r, rc.g, rc.b, 0.4 * pow(t, 0.7)))
		_beam_quad(a2, b2, w2 * 1.1 * (0.3 + 0.7 * t), Color(rc.r, rc.g, rc.b, 0.9 * t))
		_beam_quad(a2, b2, w2 * 0.35 * t, Color(rc.r, rc.g, rc.b, t))
	_beam_im.surface_end()


## 대포에서 나가는 광선의 시작점: 포탑이 겨눈 쪽 포구 (레이저는 떠 있는 결정 앞)
func _beam_start(a2: Vector2, _b2: Vector2) -> Vector3:
	if a2.distance_to(CannonRun.CANNON_POS) < 4.0 and _turret != null:
		return muzzle_world(Vector3(cos(run.aim_angle), 0.0, sin(run.aim_angle)))
	return to_world(a2, 0.55)


## a → b 띠 하나. 폭 방향은 광선과 카메라 시선에 모두 수직이라 어느 각도에서 봐도 납작해 보이지 않습니다.
func _beam_quad(a: Vector3, b: Vector3, width: float, col: Color) -> void:
	var d: Vector3 = b - a
	var length: float = d.length()
	if length < 0.01:
		return
	var to_cam: Vector3 = camera.global_position - (a + b) * 0.5
	var side: Vector3 = d.cross(to_cam)
	if side.length_squared() < 0.000001:
		side = Vector3(-d.z, 0.0, d.x)
	side = side.normalized() * (width * 0.5)
	_beam_im.surface_set_color(col)
	for v in [[a - side, 0.0, 0.0], [b - side, length, 0.0], [b + side, length, 1.0],
			[a - side, 0.0, 0.0], [b + side, length, 1.0], [a + side, 0.0, 1.0]]:
		_beam_im.surface_set_uv(Vector2(v[1], v[2]))
		_beam_im.surface_add_vertex(v[0])


func _tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	_im.surface_add_vertex(a)
	_im.surface_add_vertex(b)
	_im.surface_add_vertex(c)


func _quad_to(im: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	im.surface_add_vertex(a)
	im.surface_add_vertex(b)
	im.surface_add_vertex(c)
	im.surface_add_vertex(a)
	im.surface_add_vertex(c)
	im.surface_add_vertex(d)


func _ring(center: Vector2, radius_px: float, width: float, col: Color, seg: int) -> void:
	_im.surface_set_color(col)
	var c3: Vector3 = to_world(center, 0.03)
	var r: float = radius_px * PX
	var hw: float = width * 0.5
	for i in seg:
		var a0: float = TAU * float(i) / float(seg)
		var a1: float = TAU * float(i + 1) / float(seg)
		var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		_quad_to(_im, c3 + d0 * (r - hw), c3 + d0 * (r + hw), c3 + d1 * (r + hw), c3 + d1 * (r - hw))


func _line(a2: Vector2, b2: Vector2, width: float, col: Color, y: float) -> void:
	_im.surface_set_color(col)
	var b: Vector3 = to_world(b2, y)
	var a: Vector3 = to_world(a2, y)
	# 대포에서 나가는 선(광선, 레일건)은 포탑이 겨눈 쪽 포구(레이저는 떠 있는 결정 앞)에서 시작.
	# 프리즘처럼 여러 갈래로 쏴도 모두 포구 한 점에서 갈라져 나갑니다.
	if a2.distance_to(CannonRun.CANNON_POS) < 4.0 and _turret != null:
		a = muzzle_world(Vector3(cos(run.aim_angle), 0.0, sin(run.aim_angle)))
	var d: Vector3 = b - a
	if d.length_squared() < 0.000001:
		return
	var side: Vector3 = Vector3(-d.z, 0.0, d.x).normalized() * (width * 0.5)
	_quad_to(_im, a - side, a + side, b + side, b - side)


# =====================================================================
# 2D 오버레이: 엘리트·보스 체력 바, 피해 숫자
# =====================================================================

func _screen(p: Vector2, y: float) -> Vector2:
	return camera.unproject_position(to_world(p, y))


func _draw_overlay() -> void:
	if run == null:
		return
	for m in run.monsters:
		if m.boss == "" and m.elite_trait == "":
			continue
		var r: float = m.radius * PX
		var top: Vector2 = _screen(m.pos, r * 2.4 + 0.25)
		var w: float = maxf(24.0, m.radius * 2.0)
		var rect: Rect2 = Rect2(top - Vector2(w * 0.5, 0), Vector2(w, 4))
		_overlay.draw_rect(rect, Color(0, 0, 0, 0.6))
		rect.size.x = w * clampf(m.hp / m.max_hp, 0.0, 1.0)
		_overlay.draw_rect(rect, Color(1, 0.3, 0.3))
	var font: Font = ThemeDB.fallback_font
	for ft in run.float_texts:
		var world: Vector3 = to_world(ft.pos, 0.7)
		if camera.is_position_behind(world):
			continue
		var sp: Vector2 = camera.unproject_position(world)
		var c: Color = ft.color
		c.a = clampf(ft.life / 0.3, 0.0, 1.0)
		_overlay.draw_string(font, sp - Vector2(20, 0), ft.text, HORIZONTAL_ALIGNMENT_CENTER, 40, 13, c)
