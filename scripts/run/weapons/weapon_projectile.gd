class_name WeaponProjectile
extends Weapon
## 탄환 발사 (기본 대포, 곡사포, 개틀링). params: bullet_speed, bullet_radius, splash, pierce(추가로 뚫는 적 수)


func fire(target: CannonRun.Monster, rng_px: float) -> void:
	var spd: float = float(param("bullet_speed", 640.0)) * run.cfg.bullet_speed_mult
	var muzzle: Vector2 = muzzle_toward(lead_point(target, spd))
	var dir: Vector2 = Vector2.from_angle(run.aim_angle)
	var roll: Array = run._roll_damage()
	var b: CannonRun.Bullet = CannonRun.Bullet.new()
	b.pos = muzzle
	b.vel = dir * spd
	b.damage = float(roll[0])
	b.crit = bool(roll[1])
	b.life = (rng_px + 40.0) / spd
	b.splash = run.area(float(param("splash", 0.0)))
	b.radius = float(param("bullet_radius", 4.0))
	b.pierce = int(param("pierce", 0))
	run.bullets.append(b)
	run.vfx.emit(&"muzzle_heavy" if b.splash > 0.0 else &"muzzle", muzzle, dir, b.radius, Color.WHITE)
	# 발사음: 폭발탄은 묵직하게, 아주 빠른 연사는 가볍게
	if b.splash > 0.0:
		Audio.play("fire_heavy")
	elif run.current_fire_rate() > 5.0:
		Audio.play("fire_light")
	else:
		Audio.play("fire")
