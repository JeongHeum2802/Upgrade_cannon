class_name WeaponLaser
extends Weapon
## 지속 조사 레이저. tick 초마다 (공격력 × 연사 × tick × 증폭) 피해.
## 같은 대상을 계속 비추면 ramp_time 초에 걸쳐 증폭이 ramp_max 배까지 오르고, 대상을 바꾸면 초기화됩니다.
## params: targets(동시 대상 수), ramp_max, ramp_time, pierce(사거리 끝까지 관통), tick

var primary: CannonRun.Monster = null
var ramp_t: float = 0.0
var tick_t: float = 0.0
var _beams: PackedVector2Array = PackedVector2Array()
var _targets: Array[CannonRun.Monster] = []


func update(dt: float) -> void:
	_beams.clear()
	run.laser_overfocus = false
	Audio.set_loop("laser_loop", primary != null and not primary.dead and run.phase != CannonRun.Phase.ENDED)
	if run.overheat_time > 0.0:
		primary = null
		ramp_t = 0.0
		return
	var rng_px: float = run.get_stat("range")
	if primary == null or primary.dead or primary.pos.distance_to(CannonRun.CANNON_POS) - primary.radius > rng_px:
		primary = run._find_target(rng_px)
		ramp_t = 0.0
	if primary == null:
		tick_t = 0.0
		return
	var ramp_time: float = maxf(0.01, float(param("ramp_time", 2.0)))
	var ramp_max: float = float(param("ramp_max", 2.0)) + 0.25 * run.module_level("mod_lens") # 굴절 렌즈 (레이저 전용 모듈)
	ramp_t = minf(ramp_t + dt, ramp_time)
	if run.ramp_lock_time > 0.0:
		ramp_t = ramp_time # 공명 유지 (레이저 전용 스킬): 증폭 최대 고정, 대상을 바꿔도 유지
	var amp: float = 1.0 + (ramp_max - 1.0) * ramp_t / ramp_time

	# 대상 목록: 주 대상 + (프리즘) 가까운 추가 대상
	_targets.clear()
	_targets.append(primary)
	var extra: int = int(param("targets", 1)) - 1 + (2 if run.prism_burst_time > 0.0 else 0) # 프리즘 폭주 (레이저 전용 스킬)
	if extra > 0:
		for m in run._find_targets(rng_px, extra + 1):
			if m != primary and _targets.size() <= extra:
				_targets.append(m)
	# 과집광 (굴절 렌즈 5단계): 증폭이 최대에 닿으면 광선이 굵어지며 사거리 끝까지 관통
	run.laser_overfocus = run.module_maxed("mod_lens") and ramp_t >= ramp_time
	var pierce: bool = bool(param("pierce", false)) or run.laser_overfocus or run.beam_expand_time > 0.0
	var muzzle: Vector2 = muzzle_toward(primary.pos)
	for m in _targets:
		var end: Vector2 = m.pos
		if pierce:
			end = CannonRun.CANNON_POS + (m.pos - CannonRun.CANNON_POS).normalized() * rng_px
		_beams.append(muzzle)
		_beams.append(end)

	var tick: float = float(param("tick", 0.2))
	tick_t += dt
	while tick_t >= tick:
		tick_t -= tick
		var roll: Array = run._roll_damage()
		var dmg: float = float(roll[0]) * run.current_fire_rate() * tick * amp
		var crit: bool = bool(roll[1])
		for i in _targets.size():
			if pierce:
				run._line_damage(_beams[i * 2], _beams[i * 2 + 1], dmg, crit, true, true)
			else:
				var m: CannonRun.Monster = _targets[i]
				if not m.dead:
					run._damage(m, dmg, crit, true, true)
					run._apply_on_hit(m, dmg)


func get_beams() -> PackedVector2Array:
	return _beams


## 화면 표시용 현재 증폭 배율
func amplification() -> float:
	var ramp_time: float = maxf(0.01, float(param("ramp_time", 2.0)))
	return 1.0 + (float(param("ramp_max", 2.0)) + 0.25 * run.module_level("mod_lens") - 1.0) * ramp_t / ramp_time
