class_name RunHud
extends CanvasLayer
## 전투 HUD. 모든 UI를 코드로 만듭니다 (프로토타입이라 씬 편집 없이 고치기 쉽게).
## 모양은 UiTheme(나무 패널, 금테, 주황 버튼, 빨간 별 깃발, 양피지 카드)을 따릅니다.

const PANEL_X: float = 1004.0
const SKILL_SIZE: float = 96.0
const COST_OK: Color = Color("f2c46b")
const COST_NO: Color = Color("ff8a7a")
## 보스 등장 컷씬 연출 시점(초). 카메라 쪽(RunView3D)도 이 값으로 화면을 흔듭니다.
const INTRO_BARS_IN: float = 0.35
const INTRO_WARN_AT: float = 0.3
const INTRO_TITLE_AT: float = 0.8
const INTRO_FADE_OUT: float = 0.5
const INTRO_BAR_H: float = 92.0

var run: CannonRun
var show_damage_numbers: bool = true

# 왼쪽 위: 레벨, 내구도, 다음 카드
var level_num: Label
var chassis_label: Label
var hp_bar: ProgressBar
var hp_label: Label
var hp_fill_ok: StyleBoxFlat
var hp_fill_low: StyleBoxFlat
var card_bar: ProgressBar
var card_label: Label

# 가운데 위: 웨이브
var wave_label: Label
var wave_sub: Label
var wave_bar: ProgressBar
var wave_pill: PanelContainer
var boss_bar: ProgressBar
var boss_label: Label

# 오른쪽 패널
var scrap_label: Label
var core_label: Label
var chip_label: Label
var stat_rows: Array[Dictionary] = [] ## {button, value, cost}
var target_button: Button
var speed_button: Button
var info_box: VBoxContainer ## 모듈·특성·리롤 (남은 공간을 채우고 넘치면 스크롤)
var _info_sig: String = ""

# 아래: 스킬
var skill_buttons: Array[Button] = []
var skill_names: Array[Label] = []
var skill_states: Array[Label] = []
var skill_shades: Array[ColorRect] = []
var skill_arts: Array[TextureRect] = []
var shop_button: Button

var card_layer: Control
var card_banner: PanelContainer
var card_title: Label
var card_box: HBoxContainer
var reroll_button: Button
var shown_offer_version: int = -1

var result_layer: Control
var result_box: VBoxContainer

# 보스 등장 컷씬 (레터박스, 경고 띠, 보스 이름)
var _intro_layer: Control
var _intro_top: ColorRect
var _intro_bottom: ColorRect
var _intro_vignette: ColorRect
var _intro_warn: Control
var _intro_title_box: VBoxContainer
var _intro_name: Label
var _intro_sub: Label
var _intro_hint: Label
var _hud_parts: Array[Node] = [] ## 컷씬 동안 흐리게 숨길 평소 HUD

var debug_panel: PanelContainer
var pause_menu: PauseMenu
var _root: Control
var debug_label: Label


func _ready() -> void:
	layer = 10
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.shared()
	_root = root
	add_child(root)
	_build_top_left(root)
	_build_top_center(root)
	_build_panel(root)
	_build_skills(root)
	_build_debug(root)
	_build_cards(root)
	_build_result(root)
	_hud_parts = root.get_children()
	_build_boss_intro(root)
	pause_menu = PauseMenu.new()
	pause_menu.hud = self
	root.add_child(pause_menu)
	run.run_ended.connect(_on_run_ended)


# =====================================================================
# 만들기
# =====================================================================

func _bar(parent: Node, h: float, fill: Color) -> ProgressBar:
	var b: ProgressBar = ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, h)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("fill", UiTheme.box(fill, Color.TRANSPARENT, 0, 7, 0.0))
	parent.add_child(b)
	return b


func _overlay_label(bar: Control, size: int) -> Label:
	var l: Label = UiTheme.label(bar, "", size, "TitleLabel")
	l.add_theme_constant_override("outline_size", 4)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _build_top_left(root: Control) -> void:
	var p: PanelContainer = UiTheme.panel(root)
	p.position = Vector2(10, 10)
	p.custom_minimum_size = Vector2(340, 0)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	# 레벨 배지 (주황 원)
	var badge: PanelContainer = UiTheme.panel(h)
	badge.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.ORANGE, UiTheme.GOLD, 3, 32, 2.0))
	badge.custom_minimum_size = Vector2(64, 64)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bv: VBoxContainer = VBoxContainer.new()
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	bv.add_theme_constant_override("separation", -1)
	badge.add_child(bv)
	var lv: Label = UiTheme.label(bv, "Lv", 12, "TitleLabel")
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_num = UiTheme.label(bv, "0", 28, "TitleLabel")
	level_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 5)
	h.add_child(v)
	chassis_label = UiTheme.label(v, "", 13, "DimLabel")
	hp_bar = _bar(v, 24, UiTheme.GREEN)
	hp_fill_ok = hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	hp_fill_low = UiTheme.box(UiTheme.RED, Color.TRANSPARENT, 0, 7, 0.0)
	hp_label = _overlay_label(hp_bar, 14)
	var ch: HBoxContainer = HBoxContainer.new()
	ch.add_theme_constant_override("separation", 8)
	v.add_child(ch)
	var next_l: Label = UiTheme.label(ch, "다음 카드", 12, "DimLabel")
	card_bar = _bar(ch, 12, UiTheme.GOLD)
	card_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card_label = UiTheme.label(ch, "", 12, "TitleLabel")
	# 좌측 상단 카드 글씨: 게임용 굵은 글씨 (Noto Sans KR, 숫자는 가장 굵게)
	for l in [lv, level_num, hp_label, card_label]:
		l.add_theme_font_override("font", UiTheme.display_font(900))
	for l in [chassis_label, next_l]:
		l.add_theme_font_override("font", UiTheme.display_font(700))


func _build_top_center(root: Control) -> void:
	# 웨이브 배너는 스킬 칸·대포와 같은 세로 중심선(오른쪽 패널을 뺀 전투 영역의 가운데)에 맞춥니다
	var v: VBoxContainer = VBoxContainer.new()
	v.position = Vector2(0, 8)
	v.size = Vector2(PANEL_X, 0)
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(v)
	var bl: Label = UiTheme.banner(v, "", 20)
	wave_label = bl
	bl.get_parent().get_parent().size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	wave_pill = UiTheme.panel(v, "PillPanel")
	wave_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	wave_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ph: HBoxContainer = HBoxContainer.new()
	ph.add_theme_constant_override("separation", 10)
	wave_pill.add_child(ph)
	wave_sub = UiTheme.label(ph, "", 14, "TitleLabel")
	wave_bar = _bar(ph, 10, UiTheme.ORANGE)
	wave_bar.custom_minimum_size = Vector2(180, 10)
	wave_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boss_bar = _bar(v, 22, UiTheme.RED)
	boss_bar.custom_minimum_size = Vector2(420, 22)
	boss_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	boss_label = _overlay_label(boss_bar, 13)


func _build_panel(root: Control) -> void:
	var panel: PanelContainer = UiTheme.panel(root)
	panel.position = Vector2(PANEL_X, 8)
	panel.size = Vector2(1280.0 - PANEL_X - 8.0, 704)
	panel.custom_minimum_size = panel.size
	panel.clip_contents = true
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	# 자원
	var res: HBoxContainer = HBoxContainer.new()
	res.add_theme_constant_override("separation", 4)
	v.add_child(res)
	scrap_label = UiTheme.resource_pill(res, "scrap", "고철: 강화 구매에 씁니다")
	core_label = UiTheme.resource_pill(res, "core", "에너지 코어: 휴식 중 모듈 상점")
	chip_label = UiTheme.resource_pill(res, "chip", "예상 기술 칩: 런이 끝나면 받습니다")
	for p in res.get_children():
		(p as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 강화
	var head: HBoxContainer = HBoxContainer.new()
	v.add_child(head)
	var t: Label = UiTheme.label(head, "강화", 18, "TitleLabel")
	t.add_theme_color_override("font_color", UiTheme.GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.label(head, "클릭 또는 단축키", 12, "DimLabel").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in CannonRun.STAT_IDS.size():
		stat_rows.append(_make_stat_row(v, i))
	v.add_child(HSeparator.new())
	var row1: HBoxContainer = HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	v.add_child(row1)
	target_button = UiTheme.button(row1, "", func() -> void: run.target_mode = (run.target_mode + 1) % CannonRun.TARGET_MODES.size(), "WoodButton", 13)
	target_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_button.clip_text = true
	target_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	speed_button = UiTheme.button(row1, "", func() -> void: run.speed_index = (run.speed_index + 1) % CannonRun.SPEEDS.size(), "WoodButton", 13)
	speed_button.custom_minimum_size = Vector2(78, 0)
	# 피해 숫자·소리 설정·포기는 Esc 설정 창(PauseMenu)으로 옮겼습니다
	v.add_child(HSeparator.new())
	# 모듈과 특성은 판이 길어질수록 늘어나므로 남은 높이 안에서 스크롤되게 둡니다 (패널 아래가 잘리던 문제)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(scroll)
	info_box = VBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.add_theme_constant_override("separation", 4)
	scroll.add_child(info_box)


func _make_stat_row(parent: Node, i: int) -> Dictionary:
	var id: String = CannonRun.STAT_IDS[i]
	var b: Button = UiTheme.button(parent, "", run.buy_stat.bind(id), "RowButton")
	b.custom_minimum_size = Vector2(0, 45)
	var h: HBoxContainer = HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_right = -10
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	UiTheme.key_badge(h, Settings.action_key_name("upgrade_%d" % (i + 1)))
	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	UiTheme.label(v, CannonRun.STAT_NAMES[id], 14, "TitleLabel")
	var value: Label = UiTheme.label(v, "", 12, "DimLabel")
	var cost_icon: Control = UiTheme.icon_rect(h, "scrap", 24)
	var cost: Label = UiTheme.label(h, "", 15, "TitleLabel")
	cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return {"button": b, "value": value, "cost": cost, "cost_icon": cost_icon, "box": h}


func _build_skills(root: Control) -> void:
	var count: int = 3
	var total: float = SKILL_SIZE * count + 10.0 * (count - 1)
	var x0: float = (PANEL_X - total) * 0.5
	var h: HBoxContainer = HBoxContainer.new()
	h.position = Vector2(x0, 720.0 - SKILL_SIZE - 12.0)
	h.add_theme_constant_override("separation", 10)
	root.add_child(h)
	for i in count:
		var b: Button = UiTheme.button(h, "", _on_skill_button.bind(i), "SkillButton")
		b.custom_minimum_size = Vector2(SKILL_SIZE, SKILL_SIZE)
		b.clip_contents = true
		# 스킬 그림 (가운데)
		var art: TextureRect = TextureRect.new()
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.offset_left = 14
		art.offset_right = -14
		art.offset_top = 8
		art.offset_bottom = -22
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(art)
		# 이름 (아래)
		var nm: Label = UiTheme.label(b, "", 12, "TitleLabel")
		nm.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		nm.offset_top = -22
		nm.offset_bottom = -4
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# 쿨다운 막: 어두운 층이 위에서부터 아래로 미끄러져 내려가며 걷힘 (그림·이름 위에 덮임)
		var shade: ColorRect = ColorRect.new()
		shade.color = Color(0.03, 0.02, 0.02, 0.68)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.anchor_right = 1.0
		shade.anchor_bottom = 1.0
		shade.visible = false
		b.add_child(shade)
		# 남은 초 (왼쪽 위, 작게)
		var st: Label = UiTheme.label(b, "", 13, "TitleLabel")
		st.position = Vector2(7, 4)
		# 키 표시 (오른쪽 위)
		var badge: PanelContainer = UiTheme.key_badge(b, Settings.action_key_name("skill_%d" % (i + 1)), 12)
		badge.position = Vector2(SKILL_SIZE - 28, 6)
		skill_buttons.append(b)
		skill_names.append(nm)
		skill_states.append(st)
		skill_shades.append(shade)
		skill_arts.append(art)
	shop_button = UiTheme.button(root, "", func() -> void: run.buy_module_card(), "", 15)
	UiTheme.button_icon(shop_button, "core", 24)
	shop_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	shop_button.position = Vector2(x0 - 10.0, 720.0 - SKILL_SIZE - 64.0)
	shop_button.size = Vector2(total + 20.0, 44)

	# 조작 안내는 기지 화면과 Esc 설정 창에 있으므로 전투 화면에서는 뺐습니다


func _build_debug(root: Control) -> void:
	debug_panel = UiTheme.panel(root)
	debug_panel.position = Vector2(10, 110)
	debug_panel.visible = false
	var v: VBoxContainer = VBoxContainer.new()
	debug_panel.add_child(v)
	var t: Label = UiTheme.label(v, "디버그", 15, "TitleLabel")
	t.add_theme_color_override("font_color", UiTheme.GOLD)
	debug_label = UiTheme.label(v, "", 13)
	var g: GridContainer = GridContainer.new()
	g.columns = 2
	v.add_child(g)
	UiTheme.button(g, "고철 +500", func() -> void: run._add_scrap(500), "WoodButton", 13)
	UiTheme.button(g, "코어 +5", func() -> void: run.cores += 5, "WoodButton", 13)
	UiTheme.button(g, "웨이브 건너뛰기", run.skip_wave, "WoodButton", 13)
	UiTheme.button(g, "적 모두 처치", run.debug_kill_all, "WoodButton", 13)
	UiTheme.button(g, "웨이브 10으로", run.debug_jump_to_wave.bind(10), "WoodButton", 13)
	UiTheme.button(g, "웨이브 20으로", run.debug_jump_to_wave.bind(20), "WoodButton", 13)
	UiTheme.button(g, "슬라임 500 (부하)", run.debug_spawn_stress.bind(500), "WoodButton", 13)
	UiTheme.button(g, "내구도 회복", func() -> void: run.cannon_hp = run.get_stat("max_hp"), "WoodButton", 13)


func _build_cards(root: Control) -> void:
	card_layer = ColorRect.new()
	(card_layer as ColorRect).color = Color(0.06, 0.04, 0.03, 0.62)
	card_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	card_layer.visible = false
	root.add_child(card_layer)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_layer.add_child(center)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(v)
	var holder: CenterContainer = CenterContainer.new()
	v.add_child(holder)
	card_title = UiTheme.banner(holder, "", 26)
	card_banner = card_title.get_parent().get_parent() as PanelContainer
	card_box = HBoxContainer.new()
	card_box.add_theme_constant_override("separation", 20)
	card_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(card_box)
	reroll_button = UiTheme.button(v, "", run.reroll_offer, "WoodButton", 16)
	reroll_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reroll_button.custom_minimum_size = Vector2(240, 46)


func _build_result(root: Control) -> void:
	result_layer = ColorRect.new()
	(result_layer as ColorRect).color = Color(0.06, 0.04, 0.03, 0.7)
	result_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	result_layer.visible = false
	root.add_child(result_layer)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_layer.add_child(center)
	result_box = VBoxContainer.new()
	result_box.add_theme_constant_override("separation", 0)
	center.add_child(result_box)


# =====================================================================
# 입력
# =====================================================================

const VIGNETTE_SHADER: String = """
shader_type canvas_item;
uniform float strength = 0.0;
void fragment() {
	vec2 d = abs(UV - 0.5) * 2.0;
	float e = smoothstep(0.55, 1.15, max(d.x * 0.9, d.y));
	COLOR = vec4(0.85, 0.05, 0.05, e * strength);
}
"""


func _build_boss_intro(root: Control) -> void:
	var layer: Control = Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP # 컷씬 중 아래 버튼이 눌리지 않게 막고, 클릭하면 건너뜀
	layer.visible = false
	layer.gui_input.connect(_on_intro_input)
	root.add_child(layer)
	_intro_layer = layer

	_intro_vignette = ColorRect.new()
	_intro_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh: Shader = Shader.new()
	sh.code = VIGNETTE_SHADER
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = sh
	_intro_vignette.material = mat
	layer.add_child(_intro_vignette)

	_intro_top = ColorRect.new()
	_intro_top.color = Color(0.02, 0.015, 0.01)
	_intro_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	layer.add_child(_intro_top)
	_intro_bottom = ColorRect.new()
	_intro_bottom.color = _intro_top.color
	_intro_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	layer.add_child(_intro_bottom)

	# 위 띠 아래에 흐르는 빨간 경고 줄
	_intro_warn = Control.new()
	_intro_warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_warn.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_intro_warn.offset_top = INTRO_BAR_H
	_intro_warn.offset_bottom = INTRO_BAR_H + 40.0
	_intro_warn.draw.connect(_draw_intro_warn)
	layer.add_child(_intro_warn)

	# 보스 이름: 아래 띠 바로 위 가운데
	var v: VBoxContainer = VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_END
	v.add_theme_constant_override("separation", -4)
	v.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	v.offset_top = -INTRO_BAR_H - 150.0
	v.offset_bottom = -INTRO_BAR_H - 14.0
	layer.add_child(v)
	_intro_title_box = v
	_intro_sub = UiTheme.label(v, "", 22, "TitleLabel")
	_intro_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_sub.add_theme_color_override("font_color", UiTheme.GOLD)
	_intro_name = UiTheme.label(v, "", 62, "TitleLabel")
	_intro_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_name.add_theme_font_override("font", UiTheme.display_font(900))
	_intro_name.add_theme_constant_override("outline_size", 14)
	_intro_name.add_theme_color_override("font_outline_color", UiTheme.RED_DARK)

	_intro_hint = UiTheme.label(_intro_bottom, "아무 키 또는 클릭: 건너뛰기", 14, "DimLabel")
	_intro_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_intro_hint.offset_left = -260.0
	_intro_hint.offset_right = -28.0
	_intro_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _on_intro_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		run.skip_boss_intro()
		_intro_layer.accept_event()


func _update_boss_intro() -> void:
	var on: bool = run.is_boss_intro()
	if not on:
		if _intro_layer.visible:
			_intro_layer.visible = false
			for n in _hud_parts:
				(n as CanvasItem).modulate.a = 1.0
		return
	var t: float = run.boss_intro_elapsed()
	var total: float = CannonRun.BOSS_INTRO_DURATION
	if not _intro_layer.visible:
		_intro_layer.visible = true
		var b: CannonRun.Monster = run.boss_intro_ref
		_intro_name.text = b.name
		_intro_sub.text = "중간 보스" if b.boss_mid else "%s 지역 보스" % String(run.region.get("name", "초원"))
	# 들어올 때와 나갈 때의 진행도 (0 → 1 → 0)
	var k: float = minf(clampf(t / INTRO_BARS_IN, 0.0, 1.0), clampf((total - t) / INTRO_FADE_OUT, 0.0, 1.0))
	k = ease(k, -2.0)
	for n in _hud_parts:
		(n as CanvasItem).modulate.a = 1.0 - k
	var h: float = INTRO_BAR_H * k
	_intro_top.offset_top = 0.0
	_intro_top.offset_bottom = h
	_intro_bottom.offset_top = -h
	_intro_bottom.offset_bottom = 0.0
	_intro_hint.modulate.a = k
	# 경고: 깜빡이는 붉은 테두리와 흐르는 경고 줄
	var warn: float = clampf((t - INTRO_WARN_AT) / 0.2, 0.0, 1.0) * k
	var pulse: float = 0.5 + 0.5 * cos((t - INTRO_WARN_AT) * TAU * 2.2)
	(_intro_vignette.material as ShaderMaterial).set_shader_parameter("strength", warn * (0.35 + 0.45 * pulse))
	_intro_warn.modulate.a = warn
	_intro_warn.queue_redraw()
	# 보스 이름: 크게 찍혔다가 제자리로
	var tt: float = t - INTRO_TITLE_AT
	if tt < 0.0:
		_intro_title_box.modulate.a = 0.0
	else:
		var land: float = clampf(tt / 0.18, 0.0, 1.0)
		_intro_title_box.pivot_offset = _intro_title_box.size * 0.5
		_intro_title_box.scale = Vector2.ONE * lerpf(1.6, 1.0, ease(land, 0.4))
		_intro_title_box.modulate.a = minf(land * 1.5, k)


func _draw_intro_warn() -> void:
	var w: float = _intro_warn.size.x
	var hh: float = _intro_warn.size.y
	_intro_warn.draw_rect(Rect2(0, 0, w, hh), Color(UiTheme.RED_DARK, 0.85))
	_intro_warn.draw_rect(Rect2(0, 0, w, 3), UiTheme.RED)
	_intro_warn.draw_rect(Rect2(0, hh - 3, w, 3), UiTheme.RED)
	var f: Font = UiTheme.display_font(900)
	var fs: int = int(round(20 * UiTheme.FONT_SCALE))
	var text: String = "경고  ·  강력한 적 접근  ·  "
	var seg: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if seg <= 0.0:
		return
	var shift: float = fmod(run.boss_intro_elapsed() * 140.0, seg)
	var x: float = -shift
	var base_y: float = hh * 0.5 + f.get_ascent(fs) * 0.5 - f.get_descent(fs) * 0.5
	while x < w:
		_intro_warn.draw_string(f, Vector2(x, base_y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTheme.CREAM)
		x += seg


func _on_skill_button(i: int) -> void:
	if i >= run.skills.size():
		return
	if run.skill_needs_aim(i):
		run.aiming_skill = i # 다음 왼쪽 클릭 위치에 시전
	else:
		run.cast_skill(i, CannonRun.CANNON_POS)


func _on_dmg_toggled(on: bool, b: Button) -> void:
	show_damage_numbers = on
	b.text = "피해 숫자 켬" if on else "피해 숫자 끔"


func toggle_debug() -> void:
	debug_panel.visible = not debug_panel.visible


# =====================================================================
# 갱신
# =====================================================================

func _process(_delta: float) -> void:
	if run == null:
		return
	var max_hp: float = run.get_stat("max_hp")
	hp_bar.max_value = max_hp
	hp_bar.value = run.cannon_hp
	hp_label.text = "내구도 %d / %d" % [int(run.cannon_hp), int(max_hp)]
	var low: bool = run.cannon_hp < max_hp * 0.3
	hp_bar.add_theme_stylebox_override("fill", hp_fill_low if low else hp_fill_ok)
	level_num.text = str(run.level)
	var evo_name: String = "진화 Lv %d" % run.cfg.evolution_level
	if run.evolution != "":
		evo_name = String(CardLibrary.find(run.evolution)["name"])
	var extra: String = ""
	var laser: WeaponLaser = run.weapon as WeaponLaser
	if laser != null:
		extra = " · 증폭 ×%.1f" % laser.amplification()
	chassis_label.text = "%s · %s%s" % [run.chassis.display_name, evo_name, extra]
	var every: int = run.cfg.card_every_levels
	var left: int = run.levels_to_next_card()
	card_bar.max_value = every
	card_bar.value = clampi(every - left, 0, every)
	card_label.text = "%d레벨" % left

	_update_boss_intro()
	_update_wave_text()
	_update_panel()
	_update_skills()
	_update_cards()
	if debug_panel.visible:
		debug_label.text = "FPS %d · 몬스터 %d · 탄환 %d · 자원 %d\nDPS %.0f · 분당 고철 %.0f · 최근 강화 간격 %.1f초\n경과 %s · 시드 %d" % [
			Engine.get_frames_per_second(), run.monsters.size(), run.bullets.size(), run.pickups.size(),
			run.current_dps(), run.scrap_per_minute(), run.avg_buy_interval_recent(),
			_fmt_time(run.elapsed), run.seed_value]


func _update_wave_text() -> void:
	boss_bar.visible = false
	wave_pill.visible = true
	match run.phase:
		CannonRun.Phase.WAVE:
			wave_label.text = "%s · 웨이브 %d / %d" % [run.region.get("name", "초원"), run.wave, run.cfg.wave_count]
			var left: float = maxf(0.0, run.cfg.wave_duration - run.phase_time)
			wave_sub.text = "%d초" % int(ceil(left))
			wave_bar.max_value = run.cfg.wave_duration
			wave_bar.value = left
		CannonRun.Phase.REST:
			wave_label.text = "휴식 · 다음 웨이브 %d" % (run.wave + 1)
			var left: float = maxf(0.0, run.cfg.rest_duration - run.phase_time)
			wave_sub.text = "%d초 · 빨간 화살표 방향" % int(ceil(left))
			wave_bar.max_value = run.cfg.rest_duration
			wave_bar.value = left
		CannonRun.Phase.BOSS:
			wave_label.text = "보스전"
			wave_pill.visible = false
			var b: CannonRun.Monster = run.boss_ref
			if b != null:
				boss_bar.visible = true
				boss_bar.max_value = b.max_hp
				boss_bar.value = maxf(b.hp, 0.0)
				boss_label.text = "%s  %d / %d" % [b.name, int(maxf(b.hp, 0.0)), int(b.max_hp)]
		CannonRun.Phase.ENDED:
			wave_label.text = "런 종료"
			wave_pill.visible = false


func _update_panel() -> void:
	var flash: bool = run.scrap >= run.cheapest_cost() * 5 and (Time.get_ticks_msec() % 600) < 300
	scrap_label.text = str(run.scrap)
	scrap_label.add_theme_color_override("font_color", UiTheme.GOLD if flash else UiTheme.CREAM)
	core_label.text = str(run.cores)
	chip_label.text = str(run.compute_chips())
	for i in CannonRun.STAT_IDS.size():
		var id: String = CannonRun.STAT_IDS[i]
		var r: Dictionary = stat_rows[i]
		var b: Button = r["button"]
		var value: Label = r["value"]
		var cost_l: Label = r["cost"]
		var cur: String = run.format_stat(id, run.get_stat(id))
		if run.stat_maxed(id):
			value.text = cur
			cost_l.text = "최대"
			(r["cost_icon"] as Control).visible = false
			cost_l.add_theme_color_override("font_color", UiTheme.GOLD)
			b.disabled = true
		else:
			var cost: int = run.stat_cost(id)
			value.text = "%s → %s" % [cur, run.format_stat(id, run.get_stat(id, 1))]
			cost_l.text = str(cost)
			(r["cost_icon"] as Control).visible = true
			b.disabled = run.scrap < cost
			cost_l.add_theme_color_override("font_color", COST_NO if b.disabled else COST_OK)
		(r["box"] as Control).modulate = Color(1, 1, 1, 0.55) if b.disabled and not run.stat_maxed(id) else Color.WHITE
	target_button.text = "조준: %s (%s)" % [CannonRun.TARGET_MODES[run.target_mode], Settings.action_key_name("target_mode")]
	target_button.tooltip_text = target_button.text
	speed_button.text = "속도 ×%s" % str(CannonRun.SPEEDS[run.speed_index])
	_update_info()


## 모듈(이름 + 단계 칸), 특성(작은 알약을 줄바꿈해 배치), 리롤. 내용이 바뀔 때만 다시 만듭니다.
func _update_info() -> void:
	var sig: String = "%s|%s|%d" % [str(run.modules), str(run.traits), run.module_slots]
	if sig == _info_sig:
		return
	_info_sig = sig
	for c in info_box.get_children():
		c.queue_free()
	var mh: HBoxContainer = HBoxContainer.new()
	info_box.add_child(mh)
	var mt: Label = UiTheme.label(mh, "모듈", 14, "TitleLabel")
	mt.add_theme_color_override("font_color", UiTheme.GOLD)
	mt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.label(mh, "%d / %d칸" % [run.modules.size(), run.module_slots], 12, "DimLabel")
	for id in run.modules.keys():
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		info_box.add_child(row)
		UiTheme.icon_rect(row, UiTheme.module_icon_id(String(id)), 26)
		var lv: int = int(run.modules[id])
		var maxed: bool = lv >= CardLibrary.MAX_MODULE_LEVEL
		var nm: Label = UiTheme.label(row, String(CardLibrary.find(String(id))["name"]) + (" ★증폭" if maxed else ""), 12)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if maxed:
			nm.add_theme_color_override("font_color", UiTheme.GOLD)
			nm.tooltip_text = String(CardLibrary.find(String(id)).get("max_bonus", ""))
			nm.mouse_filter = Control.MOUSE_FILTER_PASS
		for k in CardLibrary.MAX_MODULE_LEVEL:
			var pip: Panel = Panel.new()
			pip.custom_minimum_size = Vector2(9, 9)
			pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var on_col: Color = UiTheme.GOLD if maxed else Color("4f9be0")
			pip.add_theme_stylebox_override("panel", UiTheme.box(on_col if k < lv else Color(UiTheme.WOOD_DARK, 0.9), UiTheme.INK, 1, 3, 0.0))
			row.add_child(pip)
	if not run.traits.is_empty():
		var tt: Label = UiTheme.label(info_box, "특성", 14, "TitleLabel")
		tt.add_theme_color_override("font_color", UiTheme.GOLD)
		var flow: HFlowContainer = HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 4)
		flow.add_theme_constant_override("v_separation", 4)
		info_box.add_child(flow)
		for id in run.traits.keys():
			var n: int = int(run.traits[id])
			var pill: PanelContainer = UiTheme.panel(flow, "PillPanel")
			pill.tooltip_text = String(CardLibrary.find(String(id))["desc"])
			pill.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.WOOD_DARK, 0.88), UiTheme.GOLD_DARK, 1, 10, 2.0))
			# 몇 번 찍었는지 항상 보이게 (×1 부터)
			var ph: HBoxContainer = HBoxContainer.new()
			ph.add_theme_constant_override("separation", 3)
			pill.add_child(ph)
			UiTheme.label(ph, " " + String(CardLibrary.find(String(id))["name"]), 11)
			var cnt: Label = UiTheme.label(ph, "×%d " % n, 11, "TitleLabel")
			cnt.add_theme_color_override("font_color", UiTheme.GOLD if n >= CardLibrary.MAX_TRAIT_STACK else UiTheme.CREAM)


## 스킬 그림 id (작업장 그림이 있으면 재사용)
const SKILL_ART: Dictionary = {
	"barrage": "skill_barrage", "shockwave": "ws_skill_shockwave",
	"overdrive": "ws_skill_overdrive", "prism_burst": "skill_prism_burst",
	"beam_expand": "skill_beam_expand", "shell_zone": "skill_shell_zone",
	"repair": "skill_repair", "decoy": "skill_decoy", "salvage_rush": "skill_salvage_rush",
	"burst_rounds": "skill_burst_rounds", "bullet_storm": "skill_bullet_storm", "snipe": "skill_snipe",
	"ramp_lock": "skill_ramp_lock", "sweep": "skill_sweep", "discharge": "skill_discharge",
	"gravity_shell": "skill_gravity_shell", "creeping": "skill_creeping", "lock_on": "skill_lock_on",
}


func _update_skills() -> void:
	for i in skill_buttons.size():
		var b: Button = skill_buttons[i]
		var nm: Label = skill_names[i]
		var st: Label = skill_states[i]
		var shade: ColorRect = skill_shades[i]
		var art: TextureRect = skill_arts[i]
		if i >= run.skills.size():
			nm.text = "빈 칸"
			st.text = ""
			art.texture = null
			shade.visible = false
			b.disabled = true
			b.tooltip_text = "레벨업 카드로 스킬을 얻으면 채워집니다"
			continue
		var s: String = run.skills[i]
		var cd: float = float(run.skill_cd[s])
		var max_cd: float = float(CardLibrary.SKILL_INFO[s]["cooldown"])
		nm.text = String(CardLibrary.SKILL_INFO[s]["name"])
		art.texture = UiTheme.icon(String(SKILL_ART.get(s, "")))
		b.tooltip_text = nm.text
		if cd > 0.0:
			# 막의 윗변이 0(가득) → 칸 높이(다 걷힘)로 내려감
			var ratio: float = clampf(cd / max_cd, 0.0, 1.0)
			shade.visible = true
			shade.offset_top = SKILL_SIZE * (1.0 - ratio)
			st.text = "%d" % int(ceil(cd))
			st.add_theme_color_override("font_color", UiTheme.CREAM)
			b.disabled = true
			art.modulate = Color(0.8, 0.8, 0.8)
		else:
			shade.visible = false
			st.text = "" if run.aiming_skill != i else "조준"
			st.add_theme_color_override("font_color", UiTheme.GREEN)
			b.disabled = false
			art.modulate = Color.WHITE
		if s == "beam_expand" and run.beam_expand_time > 0.0:
			st.text = "발동 %d" % int(ceil(run.beam_expand_time))
			st.add_theme_color_override("font_color", UiTheme.GOLD)
		elif s == "shell_zone" and run.shell_zone_time > 0.0:
			st.text = "발동 %d" % int(ceil(run.shell_zone_time))
			st.add_theme_color_override("font_color", UiTheme.GOLD)
		elif s == "overdrive" and run.overdrive_time > 0.0:
			st.text = "발동 %d" % int(ceil(run.overdrive_time))
			st.add_theme_color_override("font_color", UiTheme.GOLD)
		elif s == "overdrive" and run.overheat_time > 0.0:
			st.text = "과열"
			st.add_theme_color_override("font_color", UiTheme.RED)
		elif run.skill_active_time(s) > 0.0:
			st.text = "발동 %d" % int(ceil(run.skill_active_time(s)))
			st.add_theme_color_override("font_color", UiTheme.GOLD)
	shop_button.visible = run.phase == CannonRun.Phase.REST
	shop_button.text = "모듈 상점: 모듈 카드 뽑기   %d" % run.cfg.module_shop_core_cost
	shop_button.disabled = run.cores < run.cfg.module_shop_core_cost


func _update_cards() -> void:
	var has_offer: bool = not run.current_offer.is_empty()
	card_layer.visible = has_offer
	if not has_offer or shown_offer_version == run.offer_version:
		if has_offer:
			_update_reroll()
		return
	shown_offer_version = run.offer_version
	var col: Color = UiTheme.RED
	match run.current_offer_mode:
		"evolution":
			card_title.text = "진화! 대포의 형태를 고르세요"
			col = UiTheme.ORANGE_DARK
		"module":
			card_title.text = "모듈 상점: 모듈 1개를 고르세요"
			col = Color("2f6fa8")
		_:
			card_title.text = "레벨 업! 카드 1장을 고르세요"
	var s: StyleBoxFlat = UiTheme.box(col, UiTheme.GOLD, 3, 6, 8.0)
	s.content_margin_left = 30.0
	s.content_margin_right = 30.0
	card_banner.add_theme_stylebox_override("panel", s)
	for c in card_box.get_children():
		c.queue_free()
	for i in run.current_offer.size():
		card_box.add_child(_make_card(run.current_offer[i], i))
	_update_reroll()


func _update_reroll() -> void:
	reroll_button.disabled = run.rerolls <= 0
	reroll_button.text = "다시 뽑기 [%s]  · %d회 남음" % [Settings.action_key_name("reroll"), run.rerolls]


func _make_card(c: Dictionary, index: int) -> Control:
	var kind: String = String(c["kind"])
	var kcol: Color = CardLibrary.KIND_COLORS[kind]
	var panel: PanelContainer = UiTheme.panel(null, "ParchmentPanel")
	panel.custom_minimum_size = Vector2(250, 310)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	# 종류 리본
	var ribbon: PanelContainer = UiTheme.panel(v)
	ribbon.add_theme_stylebox_override("panel", UiTheme.box(kcol.darkened(0.45), kcol, 2, 6, 4.0))
	ribbon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var card_owner: String = CardLibrary.owner_of(c)
	var kind_text: String = CardLibrary.KIND_NAMES[kind]
	if card_owner != "":
		kind_text += " · %s 전용" % run.chassis.display_name
	var kl: Label = UiTheme.label(ribbon, "  %s  " % kind_text, 13, "TitleLabel")
	kl.add_theme_color_override("font_color", kcol.lightened(0.3))
	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	v.add_child(name_row)
	if kind == "module":
		UiTheme.icon_rect(name_row, UiTheme.module_icon_id(String(c["id"])), 40)
	var name_l: Label = UiTheme.label(name_row, String(c["name"]), 24, "InkLabel")
	name_l.add_theme_font_override("font", UiTheme.font(true))
	name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lvtxt: String = run.card_level_text(c)
	if lvtxt != "":
		var lvl: Label = UiTheme.label(v, lvtxt, 12, "InkLabel")
		lvl.modulate = Color(1, 1, 1, 0.65)
	var sep: HSeparator = HSeparator.new()
	v.add_child(sep)
	var desc: Label = UiTheme.label(v, String(c["desc"]), 15, "InkLabel")
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(220, 0)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var b: Button = UiTheme.button(v, "선택  [%s]" % Settings.action_key_name("upgrade_%d" % (index + 1)), run.pick_card.bind(index), "", 16)
	b.custom_minimum_size = Vector2(0, 44)
	return panel


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	# Esc: 설정 창 (게임 멈춤). 닫기는 설정 창이 직접 처리 (멈춘 동안 HUD 는 입력을 받지 않음)
	if k.keycode == KEY_ESCAPE and not result_layer.visible:
		pause_menu.open()
		get_viewport().set_input_as_handled()
		return
	# 카드 화면에서 강화 1~3 키로 선택, 다시 뽑기 키로 리롤
	if not card_layer.visible:
		return
	for i in 3:
		if event.is_action_pressed("upgrade_%d" % (i + 1)):
			run.pick_card(i)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("reroll"):
		run.reroll_offer()
		get_viewport().set_input_as_handled()


func _on_run_ended(r: Dictionary) -> void:
	card_layer.visible = false
	result_layer.visible = true
	for c in result_box.get_children():
		c.queue_free()
	var won: bool = bool(r["won"])
	var holder: CenterContainer = CenterContainer.new()
	holder.z_index = 1
	result_box.add_child(holder)
	UiTheme.banner(holder, ("%s 클리어!" % run.region.get("name", "")) if won else "대포 파괴", 28, UiTheme.GREEN_DARK if won else UiTheme.RED)
	var paper: PanelContainer = UiTheme.panel(result_box, "ParchmentPanel")
	paper.custom_minimum_size = Vector2(480, 0)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	paper.add_child(v)
	var top_gap: Control = Control.new()
	top_gap.custom_minimum_size = Vector2(0, 8)
	v.add_child(top_gap)
	var evo: String = "없음"
	if String(r["evolution"]) != "":
		evo = "%s (%s)" % [CardLibrary.find(String(r["evolution"]))["name"], _fmt_time(float(r["evolution_time"]))]
	var rows: Array = [
		["버틴 웨이브", "%d / %d" % [int(r["waves_cleared"]), run.cfg.wave_count]],
		["플레이 시간", _fmt_time(float(r["elapsed"]))],
		["대포 레벨", str(int(r["level"]))],
		["처치", str(int(r["kills"]))],
		["모은 고철", str(int(r["scrap_earned"]))],
		["평균 강화 간격", "%.1f초" % float(r["avg_buy_interval"])],
		["진화", evo],
		["중간 보스", "처치" if bool(r["mid_boss"]) else "-"],
		["지역 보스", "처치" if bool(r["region_boss"]) else "-"],
	]
	var g: GridContainer = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 40)
	g.add_theme_constant_override("v_separation", 6)
	v.add_child(g)
	for row in rows:
		var k: Label = UiTheme.label(g, row[0], 16, "InkLabel")
		k.modulate = Color(1, 1, 1, 0.75)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var val: Label = UiTheme.label(g, row[1], 16, "InkLabel")
		val.add_theme_font_override("font", UiTheme.font(true))
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(HSeparator.new())
	var chips: PanelContainer = UiTheme.panel(v, "PillPanel")
	chips.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ch: HBoxContainer = HBoxContainer.new()
	ch.add_theme_constant_override("separation", 10)
	chips.add_child(ch)
	UiTheme.icon_rect(ch, "chip", 36)
	UiTheme.label(ch, "기술 칩 +%d" % int(r["chips"]), 26, "TitleLabel")
	var b: Button = UiTheme.button(v, "기지로 돌아가기", run.request_exit, "", 18)
	b.custom_minimum_size = Vector2(260, 50)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _fmt_time(sec: float) -> String:
	return "%d:%02d" % [floori(sec / 60.0), int(sec) % 60]
