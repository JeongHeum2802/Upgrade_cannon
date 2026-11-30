class_name WeaponBeam
extends Weapon
## 즉발 직선 관통 (지금은 이 방식을 쓰는 진화가 없음). 사거리 끝까지 선 위의 모든 적에게 피해.


func fire(target: CannonRun.Monster, rng_px: float) -> void:
	var muzzle: Vector2 = muzzle_toward(target.pos)
	var end: Vector2 = CannonRun.CANNON_POS + Vector2.from_angle(run.aim_angle) * rng_px
	var roll: Array = run._roll_damage()
	Audio.play("railgun")
	run._add_fx("beam", muzzle, 0.0, 0.12, Color(0.6, 0.9, 1.0), end)
	run._line_damage(muzzle, end, float(roll[0]), bool(roll[1]), true, true)
