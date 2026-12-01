class_name WeaponProjectile
extends Weapon
## 탄환 발사 (기본 대포, 개틀링, 산탄포, 중포탄).
## params: bullet_speed, bullet_radius, splash, pierce(추가로 뚫는 적 수),
## pellets(한 번에 쏘는 탄 수, 산탄포), spread(부채꼴 전체 각도, 도), knockback(명중 시 밀어내는 거리 px, 중포탄)


func fire(target: CannonRun.Monster, rng_px: float) -> void:
	var spd: float = float(param("bullet_speed", 640.0)) * run.cfg.bullet_speed_mult
	var muzzle: Vector2 = muzzle_toward(lead_point(target, spd))
	var dir: Vector2 = Vector2.from_angle(run.aim_angle)
	var roll: Array = run._roll_damage()
	var pellets: int = maxi(1, int(param("pellets", 1)))
	var spread: float = deg_to_rad(float(param("spread", 0.0)))
	var splash: float = run.area(float(param("splash", 0.0)))
	var radius: float = float(param("bullet_radius", 4.0))
	for i in pellets:
		# 산탄: 부채꼴 안에 고르게 펼침 (1발이면 정면)
		var off: float = 0.0 if pellets == 1 else spread * (float(i) / float(pellets - 1) - 0.5)
		var d: Vector2 = dir.rotated(off)
		var b: CannonRun.Bullet = CannonRun.Bullet.new()
		b.pos = muzzle
		b.vel = d * spd
		b.damage = float(roll[0])
		b.crit = bool(roll[1])
		b.life = (rng_px + 40.0) / spd
		b.splash = splash
		b.radius = radius
		b.pierce = int(param("pierce", 0))
		b.knockback = float(param("knockback", 0.0))
		b.burst = run.burst_rounds_time > 0.0 # 작렬탄 (기본 대포 전용 스킬)
		run.bullets.append(b)
	var heavy: bool = splash > 0.0 or pellets > 1 or radius >= 8.0
	run.vfx.emit(&"muzzle_heavy" if heavy else &"muzzle", muzzle, dir, radius, Color.WHITE)
	# 발사음: 폭발탄·산탄·중포탄은 묵직하게, 아주 빠른 연사는 가볍게
	if heavy:
		Audio.play("fire_heavy")
	elif run.current_fire_rate() > 5.0:
		Audio.play("fire_light")
	else:
		Audio.play("fire")
