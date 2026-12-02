class_name WeaponBeam
extends Weapon
## 즉발 직선 관통 (레일건). 연사마다 한 번, 사거리 끝까지 선 위의 모든 적에게 피해.
## params: width(광선 반폭 px, 배율 적용 전. 없으면 가는 광선)
## 레이저 기본 스킬 "광선 확장" 중에는 폭이 1.6배.


func fire(target: CannonRun.Monster, rng_px: float) -> void:
	var muzzle: Vector2 = muzzle_toward(target.pos)
	var dir: Vector2 = Vector2.from_angle(run.aim_angle)
	var end: Vector2 = CannonRun.CANNON_POS + dir * rng_px
	var roll: Array = run._roll_damage()
	var w: float = float(param("width", 0.0))
	Audio.play("railgun")
	if w <= 0.0:
		run._add_fx("beam", muzzle, 0.0, 0.12, Color(0.6, 0.9, 1.0), end)
		run._line_damage(muzzle, end, float(roll[0]), bool(roll[1]), true, true)
		return
	var half_w: float = run.area(w) * (1.6 if run.beam_expand_time > 0.0 else 1.0)
	run._add_fx("rail", muzzle, half_w, 0.45, run.cannon_color(), end)
	run.vfx.emit(&"rail", muzzle, dir, half_w, run.cannon_color())
	run._line_damage(muzzle, end, float(roll[0]), bool(roll[1]), true, true, half_w)
