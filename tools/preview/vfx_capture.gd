extends Node
## 전투 이펙트 캡처: godot --path . res://tools/preview/vfx_capture.tscn -- <출력 폴더> [카메라 거리] [프레임 수]
## 기본 대포로 출격해 대포 둘레에 몬스터를 놓고 쏘게 한 뒤, 집중 포격 폭발을 하나 떨어뜨리고
## 연속 프레임(frame_000.png ...)을 저장합니다. 저장 데이터는 건드리지 않습니다.
## 이펙트 전후 비교용이라 게임 코드의 공개 상태만 씁니다 (이펙트가 없는 버전에서도 돌아감).

var _run: CannonRun
var _frames: int = 0
var _out: String = "user://vfx"
var _dist: float = 0.0
var _count: int = 40
var _shot: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_dist = float(args[1])
	if args.size() > 2:
		_count = int(args[2])
	DirAccess.make_dir_recursive_absolute(_out)
	# 프로젝트 안(sim_out/...)에 찍어도 에디터가 PNG 를 임포트하지 않도록
	var ig: FileAccess = FileAccess.open(_out.path_join(".gdignore"), FileAccess.WRITE)
	if ig != null:
		ig.close()
	MetaState.selected_chassis = "basic"
	MetaState.selected_region = "grassland"
	seed(7)
	_rng.seed = 99
	_run = CannonRun.new()
	add_child(_run)
	_run.rng.seed = 7


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 5:
		_run.hud.visible = false
		if _dist > 0.0:
			_run.view.cam_dist = _dist
			_run.view._apply_camera()
		# 대포 앞쪽(화면 위쪽)에 몬스터 무리, 가까운 거리부터
		var kinds: Array[String] = ["slime", "runner", "slime", "beetle", "slime", "bomber", "runner", "slime"]
		for i in 26:
			var a: float = -PI * 0.5 + rng_range(-1.0, 1.0) * 0.9
			var d: float = 160.0 + 22.0 * float(i)
			_run._spawn_monster(kinds[i % kinds.size()], false, CannonRun.CANNON_POS + Vector2.from_angle(a) * d)
		_run._flush_spawns()
	if _frames == 30:
		# 집중 포격 한 발 (화면 안쪽, 무리 한가운데)
		_run.pending_barrages.append({"pos": CannonRun.CANNON_POS + Vector2(60, -330), "t": 0.12})
	if _frames >= 26 and _shot < _count and _frames % 2 == 0:
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png("%s/frame_%03d.png" % [_out, _shot])
		_shot += 1
	if _shot >= _count:
		print("saved ", _count, " frames to ", _out)
		get_tree().quit()


func rng_range(a: float, b: float) -> float:
	return _rng.randf_range(a, b)
