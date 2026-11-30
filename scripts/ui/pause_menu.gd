class_name PauseMenu
extends Control
## 전투 중 Esc 로 여는 설정 창. 열려 있는 동안 게임(시뮬레이션)이 멈춥니다.
## 계속하기, 피해 숫자 켬/끔, 소리 설정, 포기하고 기지로.

var hud: RunHud
var _dmg_button: Button
var _confirm_quit: bool = false
var _quit_button: Button
var _center: CenterContainer ## 일시 정지 창 본체 (설정 창이 열려 있는 동안 숨김)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.06, 0.04, 0.03, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_center = center
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	center.add_child(box)
	var holder: CenterContainer = CenterContainer.new()
	holder.z_index = 1
	box.add_child(holder)
	UiTheme.banner(holder, "일시 정지", 24)
	var panel: PanelContainer = UiTheme.panel(box)
	panel.custom_minimum_size = Vector2(360, 0)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	v.add_child(gap)
	var resume: Button = UiTheme.button(v, "계속하기  [Esc]", close, "", 18)
	resume.custom_minimum_size = Vector2(0, 50)
	_dmg_button = UiTheme.button(v, "", _toggle_damage_numbers, "WoodButton", 15)
	_dmg_button.custom_minimum_size = Vector2(0, 44)
	var snd: Button = UiTheme.button(v, "⚙ 설정 (사운드 · 그래픽 · 키)", _open_settings, "WoodButton", 15)
	snd.custom_minimum_size = Vector2(0, 44)
	v.add_child(HSeparator.new())
	_quit_button = UiTheme.button(v, "", _on_quit, "RedButton", 15)
	_quit_button.custom_minimum_size = Vector2(0, 44)
	_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if visible and k != null and k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	if hud.run.phase == CannonRun.Phase.ENDED:
		return
	_confirm_quit = false
	_refresh()
	visible = true
	get_tree().paused = true


func close() -> void:
	visible = false
	get_tree().paused = false


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func _refresh() -> void:
	_dmg_button.text = "피해 숫자: %s" % ("켬" if hud.show_damage_numbers else "끔")
	_quit_button.text = "정말 포기할까요? 한 번 더 누르면 기지로" if _confirm_quit else "포기하고 기지로"


## 설정 창을 여는 동안 일시 정지 창(배너 포함)을 숨기고, 닫히면 다시 보여줍니다
func _open_settings() -> void:
	var w: SettingsWindow = SettingsWindow.open(self)
	_center.visible = false
	if not w.tree_exited.is_connected(_on_settings_closed):
		w.tree_exited.connect(_on_settings_closed)


func _on_settings_closed() -> void:
	if is_instance_valid(_center):
		_center.visible = true


func _toggle_damage_numbers() -> void:
	hud.show_damage_numbers = not hud.show_damage_numbers
	_refresh()


## 실수로 누르지 않게 두 번 눌러야 포기합니다
func _on_quit() -> void:
	if not _confirm_quit:
		_confirm_quit = true
		_refresh()
		return
	close()
	hud.run.end_run(false)
