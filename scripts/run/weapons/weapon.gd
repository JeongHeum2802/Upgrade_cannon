class_name Weapon
extends RefCounted
## 대포 발사 방식의 기본 클래스. 기본 동작은 "연사 속도마다 한 번 fire()".
## 무기 수치는 run.weapon_params (차체 기본값 + 진화 덮어쓰기)에서 읽습니다.

var run: CannonRun
var fire_cd: float = 0.0


static func create(type: String, owner_run: CannonRun) -> Weapon:
	var w: Weapon
	match type:
		"beam": w = WeaponBeam.new()
		"laser": w = WeaponLaser.new()
		"mortar": w = WeaponMortar.new()
		_: w = WeaponProjectile.new()
	w.run = owner_run
	return w


func param(key: String, default: Variant) -> Variant:
	return run.weapon_params.get(key, default)


func update(dt: float) -> void:
	if run.overheat_time > 0.0:
		return
	fire_cd -= dt
	if fire_cd > 0.0:
		return
	var rng_px: float = run.get_stat("range")
	var target: CannonRun.Monster = run._find_target(rng_px)
	if target == null:
		fire_cd = 0.0
		return
	var interval: float = 1.0 / run.current_fire_rate()
	while fire_cd <= 0.0:
		fire(target, rng_px)
		fire_cd += interval
		if target.dead:
			target = run._find_target(rng_px)
			if target == null:
				fire_cd = maxf(fire_cd, 0.0)
				break


## 한 발 쏘기. 하위 클래스에서 구현합니다.
func fire(_target: CannonRun.Monster, _rng_px: float) -> void:
	pass


## 3D 화면에 그릴 지속 광선 (시작, 끝, 시작, 끝 ...)
func get_beams() -> PackedVector2Array:
	return PackedVector2Array()


## 예측 조준: 적은 대포(미끼 신호기에 끌리면 미끼)를 향해 곧게 걸어오므로, 탄이 닿을 때쯤의 위치를 겨눕니다 (먼 거리에서도 빗나가지 않게).
func lead_point(target: CannonRun.Monster, bullet_speed: float) -> Vector2:
	var goal: Vector2 = run.move_goal(target)
	var to_c: Vector2 = goal - target.pos
	var dist: float = to_c.length()
	if dist < 1.0 or bullet_speed <= 0.0:
		return target.pos
	var spd: float = target.speed * (1.0 - (target.slow_amount if target.slow_time > 0.0 else 0.0))
	var reach: float = (CannonRun.CANNON_RADIUS if goal == CannonRun.CANNON_POS else 12.0) + target.radius
	var t: float = target.pos.distance_to(CannonRun.CANNON_POS) / (bullet_speed + spd) # 탄이 닿을 때쯤
	var travel: float = minf(spd * t, maxf(0.0, dist - reach))
	return target.pos + to_c / dist * travel


func muzzle_toward(target_pos: Vector2) -> Vector2:
	var dir: Vector2 = (target_pos - CannonRun.CANNON_POS).normalized()
	run.aim_angle = dir.angle()
	# 탄은 대포 중심에서 출발합니다. 대포에 붙거나 겹친 적도 첫 스텝에 맞습니다 (예전엔 포구 밖에서 출발해 건너뜀).
	return CannonRun.CANNON_POS + dir * 2.0
