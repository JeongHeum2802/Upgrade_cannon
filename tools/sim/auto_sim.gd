extends Node
## 자동 플레이 시뮬레이터 (밸런스·버그·성능 점검용).
## 실행: godot --headless --path . res://tools/sim/auto_sim.tscn -- runs=8 policy=balanced seed=1 out=C:/경로/결과 meta=0 speed=1
##   runs   돌릴 판 수
##   policy 봇 강화 방식: balanced(사람처럼 고르게), dps(공격 위주), cheap(가장 싼 것)
##   meta   작업장 강해지기 항목 단계 (0이면 메타 없음)
##   delay  봇이 고철을 모은 뒤 사는 데 걸리는 반응 시간(초). 사람 손을 흉내 냅니다.
##   research all 이면 작업장의 카드 해금 연구(모듈·스킬 연구)를 모두 산 상태로 돌립니다 (기본: 연구 없음)
## 저장 데이터(meta_save.json, run_log.csv)는 건드리지 않습니다. 결과는 out 경로에 runs.csv, waves.csv 로 씁니다.

const MAX_GAME_TIME: float = 45.0 * 60.0

var opts: Dictionary = {"runs": "4", "policy": "balanced", "seed": "1", "out": "user://sim", "meta": "0", "delay": "0.5"}
var run: CannonRun
var run_rows: Array[String] = []
var wave_rows: Array[String] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		if kv.size() == 2:
			opts[kv[0]] = kv[1]
	# 메타 진행은 저장 파일 대신 옵션 값으로 고정합니다 (저장하지 않음).
	var meta: int = int(opts["meta"])
	MetaState.levels = {}
	for id in ["power", "armor", "funds", "collector"]:
		if meta > 0:
			MetaState.levels[id] = meta
	MetaState.selected_chassis = opts.get("chassis", "basic")
	MetaState.selected_region = opts.get("region", "grassland")
	MetaState.cleared_regions = {}
	for r in RegionTable.all():
		MetaState.cleared_regions[r["id"]] = 1
	if MetaState.selected_chassis != "basic":
		MetaState.levels["chassis_" + MetaState.selected_chassis] = 1
	if opts.get("research", "") == "all":
		for it in MetaState.WORKSHOP:
			if String(it["branch"]) == "모듈 연구" or String(it["branch"]) == "스킬 연구":
				MetaState.levels[it["id"]] = 1
	run_rows.append("run,seed,policy,won,waves_cleared,wave_reached,level,minutes,kills,scrap_earned,scrap_dropped,buys,avg_buy_s,evolution,evo_min,mid_boss,region_boss,chips,max_alive,ms_per_step,ms_per_step_peak,death_cause,cards")
	wave_rows.append("run,wave,t_start_min,level,hp_end_pct,hp_min_pct,alive_end,kills,scrap,buys,dps_avg,boss_time_s")
	call_deferred("_go")


func _go() -> void:
	var n: int = int(opts["runs"])
	var base_seed: int = int(opts["seed"])
	for i in n:
		_one_run(i, base_seed + i)
	_write()
	get_tree().quit()


func _one_run(idx: int, seed_v: int) -> void:
	rng.seed = seed_v * 7919
	seed(seed_v)
	run = CannonRun.new()
	add_child(run)
	run.set_process(false)
	run.set_process_unhandled_input(false)
	run.rng.seed = seed_v
	run.seed_value = seed_v
	run.view.set_process(false)
	run.hud.set_process(false)
	var delay: float = float(opts["delay"])
	var buy_wait: float = 0.0
	var steps: int = 0
	var step_ms_total: float = 0.0
	var step_ms_peak: float = 0.0
	var max_alive: int = 0
	var scrap_dropped: int = 0
	var buys: int = 0
	# 웨이브별 기록
	var cur_wave: int = run.wave
	var w_start: float = 0.0
	var w_hp_min: float = 1.0
	var w_kills0: int = 0
	var w_scrap0: int = 0
	var w_buys0: int = 0
	var w_dmg: float = 0.0
	var boss_start: float = -1.0
	var boss_time: float = 0.0
	while run.phase != CannonRun.Phase.ENDED and run.elapsed < MAX_GAME_TIME:
		if not run.current_offer.is_empty():
			run.pick_card(_pick_card())
			continue
		# 봇: 반응 시간 뒤 강화 구매, 스킬 사용
		buy_wait -= CannonRun.SIM_STEP
		if buy_wait <= 0.0:
			var id: String = _choose_stat()
			if id != "" and run.buy_stat(id):
				buys += 1
				buy_wait = delay
		_use_skills()
		if run.phase == CannonRun.Phase.REST and run.cores >= run.cfg.module_shop_core_cost and run.modules.size() < run.module_slots + 1:
			run.buy_module_card()
		if opts.has("stress") and steps == 60:
			run.debug_spawn_stress(int(opts["stress"]))
		var dmg0: float = run.damage_bucket
		var t0: int = Time.get_ticks_usec()
		run._sim(CannonRun.SIM_STEP)
		var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
		steps += 1
		step_ms_total += ms
		step_ms_peak = maxf(step_ms_peak, ms)
		w_dmg += maxf(0.0, run.damage_bucket - dmg0)
		max_alive = maxi(max_alive, run.monsters.size())
		w_hp_min = minf(w_hp_min, run.cannon_hp / run.get_stat("max_hp"))
		if run.phase == CannonRun.Phase.BOSS:
			if boss_start < 0.0:
				boss_start = run.elapsed
		elif boss_start >= 0.0:
			boss_time = run.elapsed - boss_start
			boss_start = -1.0
		if run.wave != cur_wave or run.phase == CannonRun.Phase.ENDED:
			_wave_row(idx, cur_wave, w_start, w_hp_min, w_kills0, w_scrap0, buys - w_buys0, w_dmg, boss_time)
			cur_wave = run.wave
			w_start = run.elapsed
			w_hp_min = 1.0
			w_kills0 = run.kills
			w_scrap0 = run.scrap_earned
			w_buys0 = buys
			w_dmg = 0.0
			boss_time = 0.0
	var cause: String = _death_cause() if run.cannon_hp <= 0.0 else ""
	if run.phase != CannonRun.Phase.ENDED:
		run.end_run(false)
	var r: Dictionary = run.last_result
	var evo_min: float = float(r["evolution_time"]) / 60.0 if String(r["evolution"]) != "" else -1.0
	var cards: String = " ".join(PackedStringArray(r["cards"]))
	run_rows.append("%d,%d,%s,%d,%d,%d,%d,%.2f,%d,%d,%d,%d,%.1f,%s,%.2f,%d,%d,%d,%d,%.3f,%.2f,%s,\"%s\"" % [
		idx, seed_v, opts["policy"], int(bool(r["won"])), int(r["waves_cleared"]), run.wave, int(r["level"]),
		float(r["elapsed"]) / 60.0, int(r["kills"]), int(r["scrap_earned"]), scrap_dropped, buys,
		float(r["avg_buy_interval"]), String(r["evolution"]), evo_min, int(bool(r["mid_boss"])), int(bool(r["region_boss"])),
		int(r["chips"]), max_alive, step_ms_total / maxf(1.0, float(steps)), step_ms_peak, cause, cards])
	print("run %d seed %d: won=%s waves=%d level=%d %.1fmin step %.3fms" % [idx, seed_v, str(r["won"]), int(r["waves_cleared"]), int(r["level"]), float(r["elapsed"]) / 60.0, step_ms_total / maxf(1.0, float(steps))])
	run.queue_free()
	run = null


func _wave_row(idx: int, w: int, t_start: float, hp_min: float, kills0: int, scrap0: int, buys: int, dmg: float, boss_time: float) -> void:
	var dur: float = maxf(1.0, run.elapsed - t_start)
	wave_rows.append("%d,%d,%.2f,%d,%.0f,%.0f,%d,%d,%d,%d,%.1f,%.1f" % [
		idx, w, t_start / 60.0, run.level, 100.0 * run.cannon_hp / run.get_stat("max_hp"), 100.0 * hp_min,
		run.monsters.size(), run.kills - kills0, run.scrap_earned - scrap0, buys, dmg / dur, boss_time])


## 강화 고르기. 살 수 없으면 "" (모을 때까지 기다림)
func _choose_stat() -> String:
	var hp_ratio: float = run.cannon_hp / run.get_stat("max_hp")
	var want: String = ""
	match String(opts["policy"]):
		"cheap":
			var best: int = 1 << 30
			for id in CannonRun.STAT_IDS:
				if not run.stat_maxed(id) and run.stat_cost(id) < best:
					best = run.stat_cost(id)
					want = id
		"dps":
			want = "damage" if run.stat_cost("damage") <= run.stat_cost("fire_rate") * 1.1 else "fire_rate"
			if run.stat_maxed("fire_rate"):
				want = "damage"
			if hp_ratio < 0.35 and not run.stat_maxed("max_hp"):
				want = "max_hp"
		_:
			# 사람처럼: 목표 비율(공격 4, 연사 3, 내구 2, 사거리 1.5, 수리 1, 치명 1)에 가장 못 미친 것을 삽니다.
			var weights: Dictionary = {"damage": 4.0, "fire_rate": 3.0, "max_hp": 2.0, "range": 1.5, "regen": 1.0, "crit": 1.0}
			if hp_ratio < 0.4:
				weights["max_hp"] = 6.0
				weights["regen"] = 3.0
			var best_score: float = INF
			for id in CannonRun.STAT_IDS:
				if run.stat_maxed(id):
					continue
				var score: float = float(run.stat_levels[id] + 1) / float(weights[id])
				if score < best_score:
					best_score = score
					want = id
	if want == "" or run.stat_maxed(want) or run.scrap < run.stat_cost(want):
		return ""
	return want


func _pick_card() -> int:
	# evo=<진화 id> 를 주면 진화 카드는 그것만 고릅니다 (진화 하나만 따로 비교할 때)
	var want: String = opts.get("evo", "")
	if want != "":
		for i in run.current_offer.size():
			if String(run.current_offer[i]["id"]) == want:
				return i
	return rng.randi() % run.current_offer.size()


func _use_skills() -> void:
	for i in run.skills.size():
		var s: String = run.skills[i]
		if float(run.skill_cd[s]) > 0.0:
			continue
		match s:
			"barrage":
				# 적이 가장 많이 몰린 곳(가장 가까운 적 위치)에 집중 포격
				var t: CannonRun.Monster = _nearest()
				if t != null and run.monsters.size() >= 8:
					run.cast_skill(i, t.pos)
			"shockwave":
				if run.cannon_hp < run.get_stat("max_hp") * 0.6 and run.monsters.size() >= 10:
					run.cast_skill(i, CannonRun.CANNON_POS)
			"shell_zone":
				# 적이 몰린 가장 가까운 곳에 포화 지대 (집중 포격과 같은 조건, 보스 단계엔 보스 위치)
				var tz: CannonRun.Monster = run.boss_ref if run.phase == CannonRun.Phase.BOSS and run.boss_ref != null and not run.boss_ref.dead else _nearest()
				if tz != null and (run.monsters.size() >= 8 or run.phase == CannonRun.Phase.BOSS):
					run.cast_skill(i, tz.pos)
			"beam_expand":
				if run.monsters.size() >= 15 or run.phase == CannonRun.Phase.BOSS:
					run.cast_skill(i, CannonRun.CANNON_POS)
			"overdrive":
				if run.monsters.size() >= 20 or run.phase == CannonRun.Phase.BOSS:
					run.cast_skill(i, CannonRun.CANNON_POS)
			# 공용 스킬
			"repair":
				if run.cannon_hp < run.get_stat("max_hp") * 0.5:
					run.cast_skill(i, CannonRun.CANNON_POS)
			"decoy":
				# 대포에 붙은 무리를 대포 옆(조금 떨어진 곳)으로 끌어냄
				var td: CannonRun.Monster = _nearest()
				if td != null and run.monsters.size() >= 12 and td.pos.distance_to(CannonRun.CANNON_POS) < 200.0:
					var away: Vector2 = (td.pos - CannonRun.CANNON_POS).normalized()
					run.cast_skill(i, CannonRun.CANNON_POS + away * 220.0)
			"salvage_rush":
				if run.monsters.size() >= 20:
					run.cast_skill(i, CannonRun.CANNON_POS)
			# 기본 대포 전용
			"burst_rounds", "bullet_storm":
				if run.monsters.size() >= 15 or run.phase == CannonRun.Phase.BOSS:
					run.cast_skill(i, CannonRun.CANNON_POS)
			"snipe":
				var ts: CannonRun.Monster = run.boss_ref if run.phase == CannonRun.Phase.BOSS and run.boss_ref != null and not run.boss_ref.dead else _nearest()
				if ts != null and (run.monsters.size() >= 8 or run.phase == CannonRun.Phase.BOSS):
					run.cast_skill(i, ts.pos)
			# 레이저 전용
			"ramp_lock", "sweep":
				if run.monsters.size() >= 15 or run.phase == CannonRun.Phase.BOSS:
					run.cast_skill(i, CannonRun.CANNON_POS)
			"discharge":
				var wl: WeaponLaser = run.weapon as WeaponLaser
				if wl != null and wl.amplification() >= 1.9 and (run.monsters.size() >= 8 or run.phase == CannonRun.Phase.BOSS):
					run.cast_skill(i, CannonRun.CANNON_POS)
			# 박격포 전용
			"gravity_shell":
				var tg: CannonRun.Monster = _nearest()
				if tg != null and run.monsters.size() >= 10:
					run.cast_skill(i, tg.pos)
			"creeping":
				if run.monsters.size() >= 12 and run.cannon_hp < run.get_stat("max_hp") * 0.8:
					run.cast_skill(i, CannonRun.CANNON_POS)
			"lock_on":
				if run.phase == CannonRun.Phase.BOSS or run.monsters.size() >= 15:
					run.cast_skill(i, CannonRun.CANNON_POS)
			"prism_burst":
				if run.monsters.size() >= 15 or run.phase == CannonRun.Phase.BOSS:
					run.cast_skill(i, CannonRun.CANNON_POS)


## 죽는 순간 대포에 붙어 있던 적 요약: 종류별 수, 엘리트(특성), 보스
func _death_cause() -> String:
	var parts: Dictionary = {}
	for m in run.monsters:
		if m.dead:
			continue
		if m.pos.distance_to(CannonRun.CANNON_POS) > CannonRun.CANNON_RADIUS + m.radius + 4.0:
			continue
		var key: String = m.boss if m.boss != "" else (("elite_%s_%s" % [m.kind, m.elite_trait]) if m.elite_trait != "" else m.kind)
		parts[key] = int(parts.get(key, 0)) + 1
	var out: PackedStringArray = PackedStringArray()
	for k in parts:
		out.append("%s x%d" % [k, parts[k]])
	return " ".join(out) if not out.is_empty() else "explode"


func _nearest() -> CannonRun.Monster:
	var best: CannonRun.Monster = null
	var bd: float = INF
	for m in run.monsters:
		if m.dead:
			continue
		var d: float = m.pos.distance_squared_to(CannonRun.CANNON_POS)
		if d < bd:
			bd = d
			best = m
	return best


func _write() -> void:
	var out: String = String(opts["out"])
	DirAccess.make_dir_recursive_absolute(out)
	for pair in [["runs.csv", run_rows], ["waves.csv", wave_rows]]:
		var f: FileAccess = FileAccess.open(out.path_join(pair[0]), FileAccess.WRITE)
		f.store_string("\n".join(pair[1]) + "\n")
		f.close()
	print("wrote ", out)
