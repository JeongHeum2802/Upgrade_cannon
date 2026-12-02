class_name CannonPreview
extends SubViewportContainer
## 로드아웃 카드용 대포 3D 미리보기. 게임과 같은 모델(받침, 포탑, 포신)을 차체 색과 포신 수치로 꾸며 천천히 돌려 보여줍니다.
## 자체 World3D 를 써서 다른 화면과 섞이지 않고, 배경은 투명합니다.

const MODEL_DIR: String = "res://assets/models/"
const TINT_SHADER: Shader = preload("res://assets/shaders/tinted.gdshader")

var chassis: ChassisDef
var spin_speed: float = 0.5
var _pivot: Node3D
var _viewport: SubViewport


static func create(def: ChassisDef, size: Vector2) -> CannonPreview:
	var p: CannonPreview = CannonPreview.new()
	p.chassis = def
	p.custom_minimum_size = size
	return p


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.size = Vector2i(custom_minimum_size)
	add_child(_viewport)

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.9, 1.0)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.3
	_viewport.add_child(sun)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 28.0
	cam.position = Vector3(0, 2.7, 5.4)
	_viewport.add_child(cam)
	cam.look_at(Vector3(0, 0.4, 0), Vector3.UP)

	_pivot = Node3D.new()
	_pivot.rotation.y = -0.6
	_viewport.add_child(_pivot)
	_build_cannon()


func _process(delta: float) -> void:
	if _pivot != null:
		_pivot.rotation.y += spin_speed * delta


func _build_cannon() -> void:
	var stone: StandardMaterial3D = StandardMaterial3D.new()
	stone.vertex_color_use_as_albedo = true
	stone.roughness = 0.9
	var base: Mesh = _load_model("cannon_base", stone)
	if base != null:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = base
		_pivot.add_child(mi)
	var turret: Node3D = Node3D.new()
	turret.position.y = 0.55
	_pivot.add_child(turret)
	# 기본 대포는 주황 그대로, 다른 차체는 차체 색으로 물들임 (게임 화면과 같은 규칙)
	var body: ShaderMaterial = ShaderMaterial.new()
	body.shader = TINT_SHADER
	var is_basic: bool = chassis == null or chassis.id == "basic"
	body.set_shader_parameter("tint", Color.WHITE if is_basic else chassis.body_color)
	body.set_shader_parameter("recolor", 0.0 if is_basic else 0.75)
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.vertex_color_use_as_albedo = true
	glow.emission_enabled = true
	var gc: Color = (Color.WHITE if is_basic else chassis.body_color).lightened(0.2)
	glow.albedo_color = gc
	glow.emission = gc
	var head: Mesh = _load_model(chassis.turret_model if chassis != null else "cannon_turret", body, glow)
	if head != null:
		var hi: MeshInstance3D = MeshInstance3D.new()
		hi.mesh = head
		turret.add_child(hi)
	var bm: String = chassis.barrel_model if chassis != null else "cannon_barrel"
	var barrel: Mesh = null if bm == "" else _load_model(bm, stone)
	if barrel != null:
		var r: float = RunView3D.TURRET_MODEL_R
		var blen: float = chassis.barrel_length if chassis != null else 0.75
		var rad: float = chassis.barrel_radius if chassis != null else 0.13
		var bi: MeshInstance3D = MeshInstance3D.new()
		bi.mesh = barrel
		bi.position = Vector3(r * 0.6 - blen * 0.1, 0.1, 0)
		bi.scale = Vector3(blen, rad, rad)
		turret.add_child(bi)


## glow 를 주면 발광 부품(<이름>_glow 메시)에 그 재질을 씁니다.
func _load_model(model: String, mat: Material, glow: Material = null) -> Mesh:
	var path: String = MODEL_DIR + model + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var root: Node = (load(path) as PackedScene).instantiate()
	var out: ArrayMesh = ArrayMesh.new()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi != null and mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mi.mesh.surface_get_arrays(s))
				out.surface_set_material(out.get_surface_count() - 1, glow if glow != null and mi.name.ends_with("_glow") else mat)
		stack.append_array(n.get_children())
	root.free()
	return out if out.get_surface_count() > 0 else null
