class_name WorkshopScreen
extends Control
## 작업장 화면: 기술 칩으로 영구 강화와 해금을 삽니다. 항목은 MetaState.WORKSHOP 의 branch 별 칸에 나눠 보여줍니다.

signal back_requested

## 칸 정의: 왼쪽은 영구 강화, 오른쪽은 해금 세 칸 (모듈, 스킬, 대포 차체)
const SECTIONS: Array[Dictionary] = [
	{"branch": "강해지기", "hint": "다음 런의 시작 스탯과 리롤을 올립니다", "color": Color("6cc04a"), "side": "left"},
	{"branch": "모듈 연구", "hint": "런 중 카드로 나올 모듈을 해금합니다", "color": Color("4f9be0"), "side": "right"},
	{"branch": "스킬 연구", "hint": "런 중 카드로 나올 스킬(W/E)을 해금합니다", "color": Color("a77be0"), "side": "right"},
	# 대포 차체는 기지 로드아웃 카드에서 바로 해금합니다 (branch "대포 차체" 항목은 여기 표시하지 않음)
]

var chips_label: Label
var columns: Dictionary = {} ## branch -> VBoxContainer


func _ready() -> void:
	# 앵커와 오프셋을 함께 화면 전체로 맞춥니다 (크기가 0이면 스크롤 영역이 접혀 항목이 안 보임).
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.shared()
	Audio.play_music("lobby")
	UiTheme.backdrop(self, 0.6)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	margin.add_child(v)

	# 머리줄: 돌아가기, 제목, 보유 칩
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	v.add_child(head)
	var back: Button = UiTheme.button(head, "← 기지로  [Esc]", func() -> void: back_requested.emit(), "WoodButton", 15)
	back.custom_minimum_size = Vector2(150, 46)
	var fill_l: Control = Control.new()
	fill_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(fill_l)
	UiTheme.banner(head, "작업장", 26)
	var fill_r: Control = Control.new()
	fill_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(fill_r)
	var pill: PanelContainer = UiTheme.panel(head, "PillPanel")
	pill.custom_minimum_size = Vector2(150, 46)
	var ph: HBoxContainer = HBoxContainer.new()
	ph.alignment = BoxContainer.ALIGNMENT_CENTER
	ph.add_theme_constant_override("separation", 8)
	pill.add_child(ph)
	UiTheme.icon_rect(ph, "chip", 30)
	chips_label = UiTheme.label(ph, "", 22, "TitleLabel")

	# 왼쪽: 강해지기 / 오른쪽: 모듈 연구, 스킬 연구, 대포 차체
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	var sides: Dictionary = {}
	for side in ["left", "right"]:
		var scroll: ScrollContainer = ScrollContainer.new()
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		h.add_child(scroll)
		var col: VBoxContainer = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 12)
		scroll.add_child(col)
		sides[side] = col
	for sec in SECTIONS:
		columns[sec["branch"]] = _make_section(sides[sec["side"]], sec)

	MetaState.changed.connect(_refresh)
	_refresh()


## 칸 하나: 색 리본 제목 + 안내 + 항목 목록
func _make_section(parent: Node, sec: Dictionary) -> VBoxContainer:
	var col_color: Color = sec["color"]
	var p: PanelContainer = UiTheme.panel(parent)
	var st: StyleBoxFlat = UiTheme.box(Color(UiTheme.WOOD, 0.95), col_color.darkened(0.2), 3, 14, 12.0)
	st.shadow_color = Color(0, 0, 0, 0.35)
	st.shadow_size = 6
	st.shadow_offset = Vector2(0, 3)
	p.add_theme_stylebox_override("panel", st)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	var ribbon: PanelContainer = UiTheme.panel(head)
	ribbon.add_theme_stylebox_override("panel", UiTheme.box(col_color.darkened(0.35), col_color.lightened(0.2), 2, 6, 4.0))
	var rl: Label = UiTheme.label(ribbon, "  %s  " % sec["branch"], 18, "TitleLabel")
	rl.add_theme_color_override("font_color", col_color.lightened(0.55))
	var hint: Label = UiTheme.label(head, String(sec["hint"]), 13, "DimLabel")
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var items: VBoxContainer = VBoxContainer.new()
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items.add_theme_constant_override("separation", 8)
	v.add_child(items)
	return items


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
		back_requested.emit()


func _refresh() -> void:
	chips_label.text = str(MetaState.chips)
	for br in columns.keys():
		for c in (columns[br] as VBoxContainer).get_children():
			c.queue_free()
	for it in MetaState.WORKSHOP:
		var br: String = String(it["branch"])
		if not columns.has(br):
			continue
		(columns[br] as VBoxContainer).add_child(_make_item(it))


func _make_item(it: Dictionary) -> Control:
	var id: String = it["id"]
	var lv: int = MetaState.level_of(id)
	var mx: int = int(it["max"])
	var cost: int = MetaState.cost_of(id)
	var can_buy: bool = cost >= 0 and cost <= MetaState.chips and MetaState.is_item_available(id)
	var panel: PanelContainer = UiTheme.panel(null, "ParchmentPanel")
	var style: StyleBoxFlat = UiTheme.box(UiTheme.PARCHMENT, UiTheme.ORANGE if can_buy else UiTheme.PARCHMENT_DARK, 3 if can_buy else 2, 10, 10.0)
	if cost < 0:
		style.bg_color = UiTheme.PARCHMENT.darkened(0.12)
	panel.add_theme_stylebox_override("panel", style)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	# 항목 그림: 칸 색 테두리 액자 (tools/blender/build_assets.py --icons 의 ws_<id>)
	var sec_color: Color = UiTheme.GOLD
	for sec in SECTIONS:
		if sec["branch"] == it["branch"]:
			sec_color = sec["color"]
	var frame: PanelContainer = UiTheme.panel(row)
	frame.add_theme_stylebox_override("panel", UiTheme.box(sec_color.darkened(0.55), sec_color, 3, 10, 3.0))
	frame.custom_minimum_size = Vector2(62, 62)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var icon_id: String = "ws_" + id
	if UiTheme.icon(icon_id) == null and it.has("chassis"):
		icon_id = "ws_" + String(it["chassis"]) # 전용 연구 그림이 없으면 그 대포 그림
	var pic: Control = UiTheme.icon_rect(frame, icon_id, 54)
	if lv == 0 and not can_buy: # 아직 못 사는 항목은 그림을 살짝 흐리게
		pic.modulate = Color(0.75, 0.75, 0.75)
	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 3)
	row.add_child(info)
	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	info.add_child(name_row)
	var name_l: Label = UiTheme.label(name_row, String(it["name"]), 16, "InkLabel")
	name_l.add_theme_font_override("font", UiTheme.font(true))
	# 대포 전용 연구 표시
	var chassis_lock: String = String(it.get("chassis", ""))
	if chassis_lock != "":
		var ch_name: String = String(MetaState.item(chassis_lock).get("name", "대포"))
		var tag: PanelContainer = UiTheme.panel(name_row)
		tag.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.ORANGE_DARK, UiTheme.ORANGE, 1, 6, 2.0))
		UiTheme.label(tag, " %s 전용 " % ch_name, 11, "TitleLabel")
	var desc: Label = UiTheme.label(info, String(it["desc"]), 13, "InkLabel")
	desc.modulate = Color(1, 1, 1, 0.75)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# 단계 표시: 채운 칸 / 빈 칸
	var pips: HBoxContainer = HBoxContainer.new()
	pips.add_theme_constant_override("separation", 4)
	info.add_child(pips)
	for i in mx:
		var pip: Panel = Panel.new()
		pip.custom_minimum_size = Vector2(18, 8)
		pip.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.ORANGE if i < lv else Color(UiTheme.INK, 0.15), UiTheme.ORANGE_DARK if i < lv else Color.TRANSPARENT, 1 if i < lv else 0, 4, 0.0))
		pips.add_child(pip)
	var lvl: Label = UiTheme.label(pips, "  %d / %d" % [lv, mx], 11, "InkLabel")
	lvl.modulate = Color(1, 1, 1, 0.6)
	var b: Button
	if cost < 0:
		b = UiTheme.button(row, "✓ 해금됨" if mx == 1 else "✓ 완료", Callable(), "GreenButton", 14)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	elif not MetaState.is_item_available(id):
		b = UiTheme.button(row, "대포\n해금 필요", Callable(), "WoodButton", 13)
		b.disabled = true
		b.tooltip_text = "로드아웃에서 %s 을(를) 먼저 해금하세요" % MetaState.item(chassis_lock).get("name", "대포")
	else:
		b = UiTheme.button(row, "구매\n%d" % cost, MetaState.buy.bind(id), "", 14)
		UiTheme.button_icon(b, "chip", 22)
		b.disabled = not can_buy
	b.custom_minimum_size = Vector2(110, 52)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return panel
