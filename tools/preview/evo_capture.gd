extends Node
## 진화 외형 캡처: godot --path . res://tools/preview/evo_capture.tscn -- <출력.png> [진화 id] [yaw] [pitch] [dist] [hud] [대포 id] [찍을 프레임, 기본 70] [expand]
## 진화 카드를 바로 적용하고 몬스터를 둘러 세워 대포가 쏘는 중인 모습을 대포 가까이에서 찍습니다.
## 대포는 진화 id 로 정해지고, 진화 id 를 비우면("") 마지막 인자의 대포(기본 basic)의 진화 전 모습. hud 를 주면 평소 화면(HUD 포함)으로 찍습니다. 저장 데이터는 건드리지 않습니다.

var _run: CannonRun
var _frames: int = 0
var _args: PackedStringArray


func _arg(i: int, def: String) -> String:
	return _args[i] if _args.size() > i and _args[i] != "" else def


func _ready() -> void:
	_args = OS.get_cmdline_user_args()
	MetaState.selected_chassis = _arg(6, "basic")
	for c in ChassisDef.all():
		if _arg(1, "") in c.evolution_ids:
			MetaState.selected_chassis = c.id
	MetaState.levels["chassis_" + MetaState.selected_chassis] = 1 # 메모리에서만 해금 (저장 안 함)
	_run = CannonRun.new()
	add_child(_run)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 5:
		var evo: String = _arg(1, "")
		if evo != "":
			_run._apply_card(CardLibrary.find(evo))
		if _arg(8, "") == "expand":
			_run.beam_expand_time = 7.0 # 광선 확장 (레이저 기본 스킬) 켠 상태
		for i in 8:
			var a: float = TAU * float(i) / 8.0
			_run._spawn_monster("slime", false, CannonRun.CANNON_POS + Vector2.from_angle(a) * (260.0 + 40.0 * float(i % 2)))
		if _arg(5, "") != "hud":
			_run.hud.visible = false
	if _frames >= 5 and _arg(5, "") != "hud":
		# 대포 가까이 (매 프레임 다시 놓아 흔들림 없이)
		_run.view._place_camera(Vector3(0, 0.9, 0), deg_to_rad(float(_arg(2, "200"))), float(_arg(3, "28")), float(_arg(4, "4.5")), 0.0)
	if _frames == int(_arg(7, "70")):
		var img: Image = get_viewport().get_texture().get_image()
		var out: String = _arg(0, "user://evo.png")
		img.save_png(out)
		print("saved ", out, " barrel_spin_rad=", snappedf(_run.view._barrel.rotation.x, 0.01), " has_barrel=", _run.view._barrel.mesh != null)
		get_tree().quit()
