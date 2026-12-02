extends Node
## 스킬·모듈 연출 캡처: godot --path . res://tools/preview/fx_capture.tscn -- <장면> <출력 폴더> [카메라 거리]
## 장면 이름은 모듈 id(mod_fire …) 또는 스킬 키(barrage, shockwave …). 대포 앞에 몬스터 무리를 두고
## 모듈을 5단계로 끼우거나 스킬을 쓴 뒤, 정해 둔 프레임마다 <장면>_<번호>.png 를 저장합니다. 저장 데이터는 건드리지 않습니다.

## 장면 → [대포 id, 스킬을 쓰는 프레임(-1 이면 없음), 찍는 프레임들]
## 장면 → [대포 id, 스킬을 쓰는 프레임(-1 이면 없음), 첫 프레임, 간격, 장 수]
const SCENES: Dictionary = {
	"mod_fire": ["basic", -1, 60, 30, 6],
	"mod_frost": ["basic", -1, 60, 30, 6],
	"mod_chain": ["basic", -1, 29, 5, 4],
	"mod_split": ["basic", -1, 60, 30, 6],
	"mod_explode": ["basic", -1, 60, 30, 6],
	"mod_corrode": ["basic", -1, 60, 30, 6],
	"mod_drone": ["basic", -1, 60, 30, 4],
	"mod_static": ["basic", -1, 100, 30, 4],
	"mod_aftershock": ["mortar", -1, 60, 25, 8],
	"barrage": ["basic", 30, 80, 12, 6],
	"shockwave": ["basic", 60, 62, 4, 4],
	"overdrive": ["basic", 30, 60, 30, 4],
	"repair": ["basic", 30, 34, 20, 4],
	"decoy": ["basic", 30, 40, 30, 4],
	"salvage_rush": ["basic", 30, 60, 30, 4],
	"burst_rounds": ["basic", 30, 60, 20, 4],
	"bullet_storm": ["basic", 30, 50, 20, 4],
	"snipe": ["basic", 30, 32, 4, 4],
	"sweep": ["laser", 30, 40, 15, 4],
	"discharge": ["laser", 90, 92, 4, 4],
	"beam_expand": ["laser", 30, 60, 20, 4],
	"gravity_shell": ["mortar", 30, 60, 40, 6],
	"shell_zone": ["mortar", 30, 60, 30, 6],
	"creeping": ["mortar", 30, 40, 10, 6],
	"lock_on": ["mortar", 30, 60, 30, 6],
}

var _run: CannonRun
var _frames: int = 0
var _scene: String = "mod_fire"
var _out: String = "user://fx"
var _dist: float = 34.0
var _spec: Array = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_scene = args[0]
	if args.size() > 1:
		_out = args[1]
	if args.size() > 2:
		_dist = float(args[2])
	_spec = SCENES.get(_scene, ["basic", -1, 60, 30, 4])
	DirAccess.make_dir_recursive_absolute(_out)
	var ig: FileAccess = FileAccess.open(_out.path_join(".gdignore"), FileAccess.WRITE)
	if ig != null:
		ig.close()
	MetaState.selected_chassis = String(_spec[0])
	MetaState.selected_region = "grassland"
	MetaState.levels["chassis_" + String(_spec[0])] = 1
	seed(7)
	_rng.seed = 99
	_run = CannonRun.new()
	add_child(_run)
	_run.rng.seed = 7


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 5:
		_run.hud.visible = false
		_run.view.cam_dist = _dist
		_run.view._apply_camera()
		# 캡처용: 연사와 공격력을 올려 짧은 시간에 명중·처치가 많이 일어나게
		_run.stat_levels["fire_rate"] = 30
		if _scene.begins_with("mod_"):
			_run.modules[_scene] = CardLibrary.MAX_MODULE_LEVEL
		var kinds: Array[String] = ["slime", "runner", "slime", "beetle", "slime", "bomber", "runner", "slime"]
		var near: bool = _scene in ["mod_static", "shockwave", "repair"]
		for i in 30:
			var a: float = -PI * 0.5 + _rng.randf_range(-1.0, 1.0) * (2.4 if near else 0.9)
			var d: float = (110.0 + 9.0 * float(i)) if near else (150.0 + 10.0 * float(i))
			_run._spawn_monster(kinds[i % kinds.size()], false, CannonRun.CANNON_POS + Vector2.from_angle(a) * d)
		_run._flush_spawns()
		# 상태 이상 장면은 적이 바로 죽지 않게 체력을 늘림 (불꽃·얼음·거품이 보이도록)
		if _scene in ["mod_fire", "mod_frost", "mod_corrode", "mod_chain", "mod_static"]:
			for m in _run.monsters:
				m.max_hp *= 8.0
				m.hp = m.max_hp
				if _scene != "mod_static":
					m.speed = 0.0 # 제자리에 세워 두고 상태 이상 연출을 봄
	# 상태 이상을 계속 걸어 둠 (화면 확인용)
	if _frames > 5:
		for m in _run.monsters:
			match _scene:
				"mod_fire":
					m.burn_time = maxf(m.burn_time, 1.0)
				"mod_corrode":
					m.corrode_time = maxf(m.corrode_time, 1.0)
				"mod_frost":
					m.slow_time = maxf(m.slow_time, 1.0)
					if m.get_instance_id() % 3 == 0 and m.frozen_time <= 0.0:
						m.frozen_time = 1.0
	if _frames == int(_spec[1]):
		_cast(_scene)
	var first: int = int(_spec[2])
	var step: int = int(_spec[3])
	var k: int = (_frames - first) / step if _frames >= first and (_frames - first) % step == 0 else -1
	if OS.has_environment("FX_DEBUG") and _frames % 20 == 0:
		var nb: int = 0
		for m in _run.monsters:
			if m.burn_time > 0.0:
				nb += 1
		print("f", _frames, " burning ", nb, " mods ", _run.modules, " dots ", _run.view._vfx._dot.n)
	if k >= 0 and k < int(_spec[4]):
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png("%s/%s_%d.png" % [_out, _scene, k])
		if k == int(_spec[4]) - 1:
			print("saved ", _scene)
			get_tree().quit()


func _cast(s: String) -> void:
	if not _run.skills.has(s):
		_run.skills.append(s)
	_run.skill_cd[s] = 0.0
	var at: Vector2 = CannonRun.CANNON_POS + Vector2(40, -330)
	if s == "snipe":
		at = CannonRun.CANNON_POS + Vector2(30, -300)
	_run.cast_skill(_run.skills.find(s), at)

