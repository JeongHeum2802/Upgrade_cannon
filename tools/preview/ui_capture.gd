extends Node
## UI 캡처: godot --path . res://tools/preview/ui_capture.tscn -- <모드> <출력.png>
## 모드: base, workshop, sound, run, drops, horde, modules, field, cards, evolution, result, bossintro. 저장 데이터는 건드리지 않습니다.

var _main: Node
var _frames: int = 0
var _mode: String = "base"
var _out: String = "user://ui.png"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # 일시 정지 화면도 찍을 수 있게
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_mode = args[0]
	if args.size() > 1:
		_out = args[1]
	# fieldN: N번째 지역으로 진행 화면 (저장하지 않고 메모리에서만 지역을 엽니다)
	for prefix in ["field", "base"]:
		if _mode.begins_with(prefix) and _mode.length() > prefix.length() and _mode.substr(prefix.length()).is_valid_int():
			var idx: int = int(_mode.substr(prefix.length())) - 1
			for r in RegionTable.all():
				MetaState.cleared_regions[r["id"]] = 1
			MetaState.selected_region = String(RegionTable.all()[idx]["id"])
			_mode = prefix
	if _mode == "laser":
		# 레이저 대포로 출격해 기본 스킬(광선 확장)을 쓴 상태 (메모리에서만)
		MetaState.levels["chassis_laser"] = 1
		MetaState.selected_chassis = "laser"
	if _mode == "locked":
		# 레이저 대포가 잠긴 상태의 로드아웃 (메모리에서만 바꿈, 저장하지 않음)
		MetaState.levels.erase("chassis_laser")
		MetaState.selected_chassis = "basic"
		MetaState.chips = 150
		_mode = "base"
	_main = load("res://scenes/main.tscn").instantiate()
	add_child(_main)


func _run() -> CannonRun:
	return _main.current as CannonRun


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 3:
		match _mode:
			"workshop": _main._show_workshop()
			"sound": SettingsWindow.open(_main.current, 0)
			"graphics": SettingsWindow.open(_main.current, 1)
			"keys": SettingsWindow.open(_main.current, 2)
			"run", "cards", "evolution", "result", "drops", "horde", "modules", "field", "siege", "pause", "pausesettings", "zoomin", "zoomout", "laser", "bossintro": _main._start_run()
	if _frames == 8 and _run() != null:
		var run: CannonRun = _run()
		run._add_scrap(45)
		var kinds: Array[String] = ["slime", "runner", "beetle", "bomber", "slime", "runner"]
		for i in (0 if _mode == "field" else kinds.size()):
			var a: float = TAU * float(i) / float(kinds.size())
			run._spawn_monster(kinds[i], i == 2, CannonRun.CANNON_POS + Vector2.from_angle(a) * 240.0)
		match _mode:
			"cards":
				run.pending_picks.append("normal")
				run._open_next_offer()
			"evolution":
				run.pending_picks.append("evolution")
				run._open_next_offer()
			"horde":
				# 후반 무리: 웨이브 14로 건너뛰고 대포를 충분히 키운 뒤 몇 초 진행
				run.debug_jump_to_wave(14)
				run._add_scrap(200000)
				for k in 90:
					run.current_offer = []
					run.pending_picks.clear()
					run.buy_stat(CannonRun.STAT_IDS[k % 6])
				run.current_offer = []
				run.pending_picks.clear()
				run.debug_spawn_stress(450)
			"field":
				# 실제 진행처럼: 웨이브 6까지 시뮬레이션을 빠르게 돌리며 고르게 강화한 뒤 몇 초 보여줌
				var k: int = 0
				while run.wave < 6 or run.phase_time < 25.0:
					if not run.current_offer.is_empty():
						run.pick_card(0)
					if k % 30 == 0:
						var best: String = ""
						for id in CannonRun.STAT_IDS:
							if not run.stat_maxed(id) and (best == "" or run.stat_levels[id] < run.stat_levels[best]):
								best = id
						run.buy_stat(best)
					run._sim(CannonRun.SIM_STEP)
					run.cannon_hp = run.get_stat("max_hp") # 화면을 보여주는 용도라 대포는 버티게 둡니다
					k += 1
					if run.phase == CannonRun.Phase.ENDED or k > 60 * 60 * 12:
						break
			"siege":
				# 대포를 약하게 두고 적 무리가 포대에 달라붙은 상태 (겹침 점검)
				run.debug_spawn_stress(120)
				for k in 60 * 25:
					run._sim(CannonRun.SIM_STEP)
					run.cannon_hp = run.get_stat("max_hp")
				run.view.cam_dist = 26.0
				run.view.cam_pitch = 50.0
				run.view._apply_camera()
			"pause":
				run.hud.pause_menu.open()
			"bossintro":
				# 보스 등장 컷씬 (프레임 70 ≈ 1초: 보스 이름이 찍힌 직후)
				run._spawn_boss(String(run.region["mid_boss"]), true)
				run._flush_spawns()
			"laser":
				run.debug_spawn_stress(80)
				run.cast_skill(0, CannonRun.CANNON_POS)
			"zoomin", "zoomout":
				run.view.cam_dist = run.cfg.camera_zoom_min if _mode == "zoomin" else run.cfg.camera_zoom_max
				run.view._apply_camera()
			"pausesettings":
				run.hud.pause_menu.open()
				run.hud.pause_menu._open_settings()
			"modules":
				# 후반처럼 모듈 3칸·특성 여러 개를 가진 상태 (오른쪽 패널 넘침 점검)
				run.module_slots = 4
				run.modules = {"mod_fire": 5, "mod_frost": 3, "mod_explode": 4, "mod_chain": 2}
				run.traits = {"trait_greed": 1, "trait_crit_dmg": 3, "trait_trigger": 1, "trait_repair": 2, "trait_salvage": 1, "trait_heavy": 1}
				run.skills = ["barrage", "shockwave", "overdrive"]
				run.skill_cd["barrage"] = 9.0 # 쿨다운 연출 확인용
				run.skill_cd["shockwave"] = 28.0
			"drops":
				run.cfg.pickup_pull_delay = 100.0
				for i in 40:
					var a: float = TAU * float(i) / 40.0
					run._drop(CannonRun.CANNON_POS + Vector2.from_angle(a) * (90.0 + 50.0 * float(i % 3)), i % 8 == 0, 1)
				run.view.cam_dist = 6.5
				run.view.cam_pitch = 40.0
				run.view._apply_camera()
			"result":
				run.hud._on_run_ended({
					"won": false, "waves_cleared": 12, "elapsed": 1032.0, "level": 21, "kills": 1843,
					"scrap_earned": 5120, "avg_buy_interval": 7.4, "evolution": "", "evolution_time": 0.0,
					"mid_boss": true, "region_boss": false, "chips": 34,
				})
	if _frames == 69 and OS.has_environment("UI_DEBUG"):
		var t: Theme = get_window().theme
		print("theme ", t, " has btn ", t.has_stylebox("normal", "Button"), " types ", t.get_stylebox_type_list())
		var b: Button = _find_button(_main)
		if b != null:
			var sb: StyleBox = b.get_theme_stylebox("normal")
			print("button ", b.text, " sb ", sb, " ", (sb as StyleBoxFlat).bg_color if sb is StyleBoxFlat else "")
	if _mode == "horde" and _frames < 240:
		if _frames % 60 == 0:
			print("frame ", _frames, " fps ", Engine.get_frames_per_second(), " monsters ", _run().monsters.size())
		return
	if _frames == 70 or (_mode == "horde" and _frames == 240):
		get_viewport().get_texture().get_image().save_png(_out)
		print("saved ", _out)
		get_tree().quit()


func _find_button(n: Node) -> Button:
	if n is Button:
		return n
	for c in n.get_children():
		var f: Button = _find_button(c)
		if f != null:
			return f
	return null
