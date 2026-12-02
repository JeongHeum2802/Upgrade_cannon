class_name WeaponMortar
extends Weapon
## 곡사 포탄 (박격포). 적이 포탄이 떨어질 때쯤 있을 자리를 겨눠 쏘고, shell_time 초 뒤 그 자리에 떨어져 반경 splash 폭발.
## 포탄은 날아가는 동안 적에게 막히지 않습니다 (적 무리 너머로 넘어감).
## params: shell_time(비행 시간), splash(폭발 반경 px, area() 전), cluster(집속탄: 착탄 뒤 주변 작은 폭발 수)
## 전용 카드: 여진 모듈(mod_aftershock), 장약 증가(trait_mortar_charge), 신관 조정(trait_mortar_fuze)

## 날아가는 포탄과 예약된 폭발. {from, to, t, max_t, dmg, crit, radius, primary, after}
## after: 0 = 대포가 쏜 포탄, 1 이상 = 여진(같은 자리 2차 폭발, 화면에는 포탄 없이 조준 원만)
var shells: Array[Dictionary] = []


func update(dt: float) -> void:
	super.update(dt)
	_update_shells(dt)


func shell_time() -> float:
	return float(param("shell_time", 0.8)) * (1.0 - 0.15 * run.trait_count("trait_mortar_fuze"))


func splash_radius() -> float:
	return run.area(float(param("splash", 60.0)) * (1.0 + 0.12 * run.trait_count("trait_mortar_charge")))


func fire(target: CannonRun.Monster, rng_px: float) -> void:
	var t: float = shell_time()
	var dmg_mult: float = 1.0
	var track: CannonRun.Monster = null
	# 표적 추적 (박격포 전용 스킬): 사거리 안 체력이 가장 높은 적을 노리고, 떨어질 때까지 따라감. 공격력 +50%
	if run.lock_on_time > 0.0:
		for m in run._query(CannonRun.CANNON_POS, rng_px):
			var o: CannonRun.Monster = run.monsters[m]
			if o.dead or o.pos.distance_to(CannonRun.CANNON_POS) - o.radius > rng_px:
				continue
			if track == null or o.hp > track.hp:
				track = o
		if track != null:
			target = track
		dmg_mult = 1.5
	var to: Vector2 = _land_point(target, t)
	muzzle_toward(to)
	var roll: Array = run._roll_damage()
	shells.append({"from": CannonRun.CANNON_POS, "to": to, "t": t, "max_t": t, "dmg": float(roll[0]) * dmg_mult,
		"crit": bool(roll[1]), "radius": splash_radius(), "primary": true, "after": 0, "track": track})
	Audio.play("fire_heavy", 0.8)


## 포탄이 떨어지는 순간 적이 있을 자리: 적은 대포(미끼 신호기에 끌리면 미끼)를 향해 곧게 걸어옵니다.
func _land_point(target: CannonRun.Monster, t: float) -> Vector2:
	var goal: Vector2 = run.move_goal(target)
	var to_c: Vector2 = goal - target.pos
	var dist: float = to_c.length()
	if dist < 1.0:
		return target.pos
	var spd: float = target.speed * (1.0 - (target.slow_amount if target.slow_time > 0.0 else 0.0))
	if target.frozen_time > 0.0:
		spd = 0.0
	var reach: float = (CannonRun.CANNON_RADIUS if goal == CannonRun.CANNON_POS else 12.0) + target.radius
	var travel: float = minf(spd * t, maxf(0.0, dist - reach))
	return target.pos + to_c / dist * travel


func _update_shells(dt: float) -> void:
	for i in range(shells.size() - 1, -1, -1):
		var s: Dictionary = shells[i]
		s["t"] = float(s["t"]) - dt
		var track: CannonRun.Monster = s.get("track")
		if track != null and not track.dead and float(s["t"]) > 0.0:
			s["to"] = _land_point(track, float(s["t"])) # 표적 추적: 떨어질 때까지 따라감
		if float(s["t"]) > 0.0:
			continue
		shells.remove_at(i)
		_land(s)


func _land(s: Dictionary) -> void:
	var pos: Vector2 = s["to"]
	var dmg: float = float(s["dmg"])
	var radius: float = float(s["radius"])
	run._explode(pos, radius, dmg, bool(s["crit"]), bool(s["primary"]), &"aftershock" if int(s["after"]) > 0 else &"explode")
	if int(s["after"]) > 0:
		return
	# 집속탄 (진화): 주변에 작은 폭발 cluster 개 (피해 40%, 반경 절반, 명중 효과 없음)
	var cluster: int = int(param("cluster", 0))
	for k in cluster:
		var off: Vector2 = Vector2.from_angle(TAU * k / float(cluster) + run.rng.randf() * 0.6) * radius * 0.9
		run._explode(pos + off, radius * 0.5, dmg * 0.4, false, false)
	# 여진 (전용 모듈): 0.5초 뒤 같은 자리에 2차 폭발 (피해 25% + 단계당 10%)
	var lv: int = run.module_level("mod_aftershock")
	if lv > 0:
		var after_dmg: float = dmg * (0.25 + 0.1 * lv)
		# 삼중 충격 (5단계): 여진이 한 번 더 (1초 뒤, 반경 1.3배)
		var count: int = 2 if run.module_maxed("mod_aftershock") else 1
		for n in count:
			shells.append({"from": pos, "to": pos, "t": 0.5 * (n + 1), "max_t": 0.5 * (n + 1), "dmg": after_dmg,
				"crit": false, "radius": radius * (1.3 if n == 1 else 1.0), "primary": false, "after": n + 1})
			if n == 1:
				run.aftershock_triple_count += 1

