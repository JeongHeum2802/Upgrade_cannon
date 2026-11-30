extends Node
## 키 설정 점검 (저장 안 함): godot --headless --path . res://tools/sim/key_test.tscn


func _ready() -> void:
	var ok: bool = true
	for a in Settings.ACTIONS:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = a[2]
		ev.pressed = true
		if not ev.is_action_pressed(a[0]):
			print("FAIL default ", a[0]); ok = false
	# 메모리에서만 바꿔 보기: 스킬 1 을 A 로
	Settings.keys["skill_1"] = KEY_A
	Settings.apply_keys()
	var ev2: InputEventKey = InputEventKey.new()
	ev2.physical_keycode = KEY_A
	ev2.pressed = true
	print("A -> skill_1: ", ev2.is_action_pressed("skill_1"), "  label: ", Settings.action_key_name("skill_1"))
	print("keys ok: ", ok)
	get_tree().quit()
