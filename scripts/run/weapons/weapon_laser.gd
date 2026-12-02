class_name WeaponLaser
extends Weapon
## 지속 레이저. tick 초마다 (공격력 × 연사 × tick) 피해를 대상에게 줍니다.
## params: targets(동시 대상 수), pierce(사거리 끝까지 관통), tick

var primary: CannonRun.Monster = null
var tick_t: float = 0.0
var _beams: PackedVector2Array = PackedVector2Array()
var _targets: Array[CannonRun.Monster] = []


func update(dt: float) -> void:
	_beams.clear()
	Audio.set_loop("laser_loop", primary != null and not primary.dead and run.phase != CannonRun.Phase.ENDED)
	if run.overheat_time > 0.0:
		primary = null
		return
	var rng_px: float = run.get_stat("range")
	if primary == null or primary.dead or primary.pos.distance_to(CannonRun.CANNON_POS) - primary.radius > rng_px:
		primary = run._find_target(rng_px)
	if primary == null:
		tick_t = 0.0
		return

	# 대상 목록: 주 대상 + (프리즘) 가까운 추가 대상
	_targets.clear()
	_targets.append(primary)
	var extra: int = int(param("targets", 1)) - 1 + (2 if run.prism_burst_time > 0.0 else 0) # 프리즘 폭주 (레이저 전용 스킬)
	if extra > 0:
		for m in run._find_targets(rng_px, extra + 1):
			if m != primary and _targets.size() <= extra:
				_targets.append(m)
	var pierce: bool = bool(param("pierce", false)) or run.beam_expand_time > 0.0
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
		var dmg: float = float(roll[0]) * run.current_fire_rate() * tick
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
