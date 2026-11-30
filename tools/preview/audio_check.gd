extends Node
## 소리 점검: 모든 효과음과 배경음이 불러와지고 반복 설정이 맞는지 출력합니다.
## godot --headless --path . res://tools/preview/audio_check.tscn


func _ready() -> void:
	var ok: int = 0
	for n in Audio.SFX:
		var p: AudioStreamPlayer = Audio._players.get(n)
		if p == null or p.stream == null:
			print("MISSING sfx ", n)
		else:
			ok += 1
	print("sfx loaded ", ok, " / ", Audio.SFX.size())
	for t in ["lobby", "battle", "boss"]:
		var s: AudioStreamWAV = load(Audio.MUSIC_DIR + t + ".wav")
		print("music ", t, " len %.1fs loop_mode %d" % [s.get_length(), s.loop_mode])
	var l: AudioStreamWAV = Audio._players["laser_loop"].stream
	print("laser loop_mode ", l.loop_mode)
	for b in Audio.BUSES:
		print("bus ", b, " idx ", AudioServer.get_bus_index(b), " db %.1f" % AudioServer.get_bus_volume_db(AudioServer.get_bus_index(b)))
	Audio.play_music("battle")
	Audio.play("fire")
	get_tree().create_timer(0.5).timeout.connect(get_tree().quit)
