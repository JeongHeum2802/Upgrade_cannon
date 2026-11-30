class_name SettingsWindow
extends Control
## 설정 창: 사운드 / 그래픽 / 키 설정 탭. 로비(Esc 또는 설정 버튼)와 전투 Esc 창에서 엽니다.
## 값은 Audio(볼륨)와 Settings(그래픽·키)가 user://settings.cfg 에 저장합니다.

const TABS: Array[String] = ["사운드", "그래픽", "키 설정"]

var _tab: int = 0
var _tab_buttons: Array[Button] = []
var _content: VBoxContainer
var _waiting_action: String = "" ## 키 설정: 새 키를 기다리는 액션
var _key_note: Label
var _value_labels: Dictionary = {}


## 이미 열려 있으면 그것을 돌려줍니다
static func open(parent: Node, tab: int = 0) -> SettingsWindow:
	for c in parent.get_children():
		if c is SettingsWindow:
			return c
	var s: SettingsWindow = SettingsWindow.new()
	s._tab = tab
	parent.add_child(s)
	return s


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # 일시 정지 중에도 동작
	z_index = 50 # 부모 화면의 깃발 배너(z_index 1) 같은 것보다 항상 위
	theme = UiTheme.shared()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.06, 0.04, 0.03, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	center.add_child(box)
	var holder: CenterContainer = CenterContainer.new()
	holder.z_index = 1
	box.add_child(holder)
	UiTheme.banner(holder, "설정", 24)
	var panel: PanelContainer = UiTheme.panel(box)
	panel.custom_minimum_size = Vector2(600, 470)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	v.add_child(gap)
	# 탭
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	v.add_child(tabs)
	for i in TABS.size():
		var b: Button = UiTheme.button(tabs, TABS[i], _select_tab.bind(i), "WoodButton", 16)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 42)
		_tab_buttons.append(b)
	v.add_child(HSeparator.new())
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 12)
	scroll.add_child(_content)
	var close: Button = UiTheme.button(v, "닫기  [Esc]", queue_free, "", 16)
	close.custom_minimum_size = Vector2(180, 44)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Settings.changed.connect(_on_settings_changed)
	_select_tab(_tab)


func _select_tab(i: int) -> void:
	_tab = i
	_waiting_action = ""
	for k in _tab_buttons.size():
		_tab_buttons[k].theme_type_variation = "" if k == i else "WoodButton"
	for c in _content.get_children():
		c.queue_free()
	_value_labels.clear()
	match i:
		0: _build_sound()
		1: _build_graphics()
		2: _build_keys()


func _on_settings_changed() -> void:
	if _tab != 0 and is_inside_tree():
		_select_tab(_tab)


# =====================================================================
# 사운드
# =====================================================================

func _build_sound() -> void:
	for bus in Audio.BUSES:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_content.add_child(row)
		var name_l: Label = UiTheme.label(row, Audio.BUS_NAMES[bus], 16, "TitleLabel")
		name_l.custom_minimum_size = Vector2(90, 0)
		var slider: HSlider = HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = float(Audio.volumes[bus])
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.focus_mode = Control.FOCUS_NONE
		slider.value_changed.connect(_on_slider.bind(bus))
		row.add_child(slider)
		var val: Label = UiTheme.label(row, "", 15, "TitleLabel")
		val.custom_minimum_size = Vector2(52, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_value_labels[bus] = val
		_show_volume(bus)
	var test: Button = UiTheme.button(_content, "효과음 들어보기", func() -> void: Audio.play("fire"), "WoodButton", 14)
	test.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _on_slider(value: float, bus: String) -> void:
	Audio.set_volume(bus, value)
	_show_volume(bus)
	if bus == "SFX" or bus == "UI":
		Audio.play("click" if bus == "UI" else "pickup_scrap")


func _show_volume(bus: String) -> void:
	(_value_labels[bus] as Label).text = "%d%%" % int(round(float(Audio.volumes[bus]) * 100.0))


# =====================================================================
# 그래픽 (간단한 것만)
# =====================================================================

func _build_graphics() -> void:
	_choice_row("화면 모드", ["창 모드", "전체 화면"], 1 if Settings.fullscreen else 0,
		func(i: int) -> void: Settings.set_graphics("fullscreen", i == 1))
	var sizes: Array[String] = []
	for sz in Settings.WINDOW_SIZES:
		sizes.append("%d×%d" % [sz.x, sz.y])
	var size_row: HBoxContainer = _choice_row("창 크기", sizes, Settings.window_size_index,
		func(i: int) -> void: Settings.set_graphics("window_size_index", i))
	if Settings.fullscreen:
		size_row.modulate = Color(1, 1, 1, 0.45)
		for c in size_row.get_children():
			if c is Button:
				(c as Button).disabled = true
	_choice_row("수직 동기화", ["켬", "끔"], 0 if Settings.vsync else 1,
		func(i: int) -> void: Settings.set_graphics("vsync", i == 0))
	_choice_row("그래픽 품질", Settings.QUALITY_NAMES, Settings.quality,
		func(i: int) -> void: Settings.set_graphics("quality", i))
	var extra: String = "\n지금은 에디터 안(게임 탭)에서 실행 중이라 화면 모드·창 크기는 저장만 되고, 게임을 따로 실행할 때 적용됩니다." if Settings.is_embedded() else ""
	var note: Label = UiTheme.label(_content, "낮음: 그림자 끔, 75% 해상도 · 보통: 그림자 켬 · 높음: 그림자 + 계단 현상 줄이기\n그림자는 다음 출격부터 적용됩니다." + extra, 12, "DimLabel")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## 이름 + 고르는 버튼 줄. 고른 것은 주황, 나머지는 나무색
func _choice_row(title: String, options: Array, current: int, cb: Callable) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_content.add_child(row)
	var t: Label = UiTheme.label(row, title, 16, "TitleLabel")
	t.custom_minimum_size = Vector2(120, 0)
	for i in options.size():
		var b: Button = UiTheme.button(row, String(options[i]), cb.bind(i), "" if i == current else "WoodButton", 14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 38)
	return row


# =====================================================================
# 키 설정
# =====================================================================

func _build_keys() -> void:
	_key_note = UiTheme.label(_content, "바꿀 항목의 키를 누른 뒤 새 키를 누르세요. 이미 쓰는 키면 서로 맞바꿉니다. (Esc 는 설정 창 전용)", 12, "DimLabel")
	_key_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for a in Settings.ACTIONS:
		var id: String = a[0]
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_content.add_child(row)
		var name_l: Label = UiTheme.label(row, String(a[1]), 15)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var waiting: bool = _waiting_action == id
		var b: Button = UiTheme.button(row, "누르세요…" if waiting else Settings.action_key_name(id), _start_rebind.bind(id), "" if waiting else "WoodButton", 15)
		b.custom_minimum_size = Vector2(130, 36)
	var reset: Button = UiTheme.button(_content, "기본값으로", func() -> void: Settings.reset_keys(), "RedButton", 14)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _start_rebind(action: String) -> void:
	_waiting_action = action
	var keep: String = action
	_select_tab(2)
	_waiting_action = keep
	_rebuild_keys_only()


func _rebuild_keys_only() -> void:
	for c in _content.get_children():
		c.queue_free()
	_build_keys()


func _input(event: InputEvent) -> void:
	# 키 설정: 새 키를 기다리는 중이면 다른 곳으로 가기 전에 가로챕니다
	if _waiting_action == "":
		return
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	get_viewport().set_input_as_handled()
	var action: String = _waiting_action
	_waiting_action = ""
	if k.keycode == KEY_ESCAPE:
		_rebuild_keys_only()
		return
	var code: int = k.physical_keycode if k.physical_keycode != 0 else k.keycode
	var swapped: String = Settings.rebind(action, code)
	if swapped != "":
		_key_note.text = "%s 키를 쓰던 항목과 서로 맞바꿨어요." % Settings.key_name(code)


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		queue_free()
