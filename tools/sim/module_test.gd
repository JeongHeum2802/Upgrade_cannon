extends Node
## 모듈 5단계 증폭 효과 작동 시험: godot --headless --path . res://tools/sim/module_test.tscn
## 각 효과가 실제로 일어난 횟수를 셉니다 (0이면 작동 안 함).


func _ready() -> void:
	MetaState.levels = {"chassis_laser": 1, "chassis_mortar": 1, "module_split": 1, "module_hourglass": 1}
	for ch in ["basic", "laser", "mortar"]:
		MetaState.selected_chassis = ch
		var run: CannonRun = CannonRun.new()
		add_child(run)
		run.set_process(false)
		run.view.set_process(false)
		run.hud.set_process(false)
		run.current_offer = []
		run.pending_picks.clear()
		run.module_slots = 5
		if ch == "basic":
			run.modules = {"mod_fire": 5, "mod_frost": 5, "mod_chain": 5, "mod_split": 5, "mod_explode": 5,
				"mod_corrode": 5, "mod_drone": 5, "mod_static": 5, "mod_hourglass": 5}
		elif ch == "laser":
			run.modules = {} # 레이저 전용 모듈 없음
		else:
			run.modules = {"mod_aftershock": 5}
		run.debug_spawn_stress(250)
		# 단단한 적(엘리트 갑각충)도 섞어야 빙결이 일어남 (약한 적은 한 방에 죽음)
		for i in 30:
			run._spawn_monster("beetle", true, CannonRun.CANNON_POS + Vector2.from_angle(TAU * i / 30.0) * 600.0)
		var frozen: int = 0
		var gen2: int = 0
		var burning_max: int = 0
		for step in 60 * 25:
			run.current_offer = []
			run.cannon_hp = run.get_stat("max_hp")
			run._sim(CannonRun.SIM_STEP)
			var burning: int = 0
			for m in run.monsters:
				if m.frozen_time > 0.9:
					frozen += 1
				if m.burn_time > 0.0:
					burning += 1
			burning_max = maxi(burning_max, burning)
			for b in run.bullets:
				if b.split_gen == 2:
					gen2 += 1
		if ch == "basic": # 모래시계 시간 되감기: Q(집중 포격)를 쿨타임을 비워 가며 100번 씀 (20%면 약 20회)
			for i in 100:
				run.skill_cd["barrage"] = 0.0
				run.cast_skill(0, CannonRun.CANNON_POS + Vector2(200, 0))
		print("  대폭발 연쇄 %d회" % run.boom_chain_count)
		if ch == "mortar":
			print("  삼중 충격(여진 5단계) %d회" % run.aftershock_triple_count)
		if ch == "basic":
			print("  장갑 용해(부식탄 5단계) %d회, 편대 비행(궤도 드론 5단계) 5~7번째 드론 발사 %d회, 고압 방전(방전 방벽 5단계) %d회" % [
				run.corrode_armor_ignored, run.drone_wing_shots, run.static_high_pulses])
			print("  시간 되감기(모래시계 5단계) %d회/100번, 집중 포격 쿨타임 %.1f초 (기본 %.1f초)" % [
				run.hourglass_rewinds, run.skill_cooldown("barrage"), float(CardLibrary.SKILL_INFO["barrage"]["cooldown"])])
		print("%s: 빙결 시작 %d, 연쇄 분열 파편(스텝 누적) %d, 동시 화상 최대 %d, 처치 %d" % [ch, frozen, gen2, burning_max, run.kills])
		run.queue_free()
	get_tree().quit()
