extends Node
## 미리보기 캡처: godot --path . res://tools/preview/capture.tscn -- <출력.png> [yaw] [pitch] [dist] [boss|clean] [지역 id]
## (boss 를 주면 카메라가 그 지역 보스를 봅니다. clean 을 주면 HUD·보스·바닥 표시 없이 배경 그림용으로 찍습니다)
## 모든 몬스터 종류를 대포 주변에 놓고 몇 초 뒤 화면을 저장합니다.

var _run: CannonRun
var _frames: int = 0
var _out: String = "user://preview.png"
var _args: PackedStringArray


func _ready() -> void:
	_args = OS.get_cmdline_user_args()
	if _args.size() > 0:
		_out = _args[0]
	# 6번째 인자: 지역 id (저장하지 않고 메모리에서만 엽니다)
	if _args.size() > 5:
		for r in RegionTable.all():
			MetaState.cleared_regions[r["id"]] = 1
		MetaState.selected_region = _args[5]
		MetaState.selected_chassis = "basic" # 배경 그림은 기본 대포로
	_run = CannonRun.new()
	add_child(_run)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 5:
		var clean: bool = _args.size() > 4 and _args[4] == "clean"
		# 그 지역에 나오는 종류를 가중치 순서대로 (초원: 슬라임·러너·갑각충·폭탄벌레)
		var pool: Array[String] = []
		for k in MonsterTable.DEFS.keys():
			if RegionTable.weight(_run.region, k) > 0.0:
				pool.append(String(k))
		var kinds: Array[String] = []
		for i in [0, 0, 0, 1, 1, 2, 3, 0, 1, 3]:
			kinds.append(pool[mini(i, pool.size() - 1)])
		for i in kinds.size():
			var a: float = TAU * float(i) / float(kinds.size())
			_run._spawn_monster(kinds[i], i == 5 and not clean, CannonRun.CANNON_POS + Vector2.from_angle(a) * (180.0 + 60.0 * float(i % 3)))
		if clean:
			_run.hud.visible = false
			_run.view._line_mat.albedo_color = Color(1, 1, 1, 0)
			_run.view.camera.h_offset = 0.0
		else:
			_run._spawn_boss(String(_run.region["mid_boss"]))
			_run.boss_ref.pos = CannonRun.CANNON_POS + Vector2(-330, -120)
			_run._spawn_boss(String(_run.region["region_boss"]))
			_run.skip_boss_intro() # 보스 등장 연출 없이 바로 찍습니다
			_run.boss_ref.pos = CannonRun.CANNON_POS + Vector2(330, -160)
		if _args.size() > 3:
			_run.view.cam_yaw = deg_to_rad(float(_args[1]))
			_run.view.cam_pitch = float(_args[2])
			_run.view.cam_dist = float(_args[3])
			if clean:
				_run.view.cam_target = Vector3(-11.0, 1.5, 1.0)
			elif _args.size() > 4:
				_run.view.cam_target = _run.view.to_world(_run.boss_ref.pos)
			_run.view._apply_camera()
	if _frames == 50:
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png(_out)
		print("saved ", _out)
		get_tree().quit()
