class_name BaseScreen
extends Control
## 기지(로비) 화면: 출격, 로드아웃(대포 선택), 통계. 기술 칩 사용은 작업장 화면(WorkshopScreen)에서 합니다.
## 배경은 초원 장면 그림(assets/ui/lobby_bg.png), 모양은 UiTheme 을 따릅니다.

signal start_requested
signal workshop_requested

var workshop_button: Button
var chips_value: Label
var stat_values: Dictionary = {} ## key -> Label
var last_label: Label
var loadout: HBoxContainer
var region_label: Label
var bg_rect: TextureRect ## 지역 배경 그림 (지역을 바꾸면 교체)
var _bg_region: String = ""
var region_desc: Label
var region_info: Label
var start_button: Button
var _view_region: int = -1 ## 보고 있는 지역 (잠긴 지역도 볼 수 있음)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiTheme.shared()
	Audio.stop_loops()
	Audio.play_music("lobby")
	bg_rect = UiTheme.backdrop(self, 0.45)
	_bg_region = MetaState.selected_region

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 36)
	margin.add_child(h)

	# 왼쪽: 로고, 출격, 작업장, 기록
	var left: VBoxContainer = VBoxContainer.new()
	left.custom_minimum_size = Vector2(430, 0)
	left.add_theme_constant_override("separation", 10)
	h.add_child(left)
	var logo: VBoxContainer = VBoxContainer.new()
	logo.add_theme_constant_override("separation", -18)
	left.add_child(logo)
	for word in ["UPGRADE", "CANNON"]:
		var l: Label = UiTheme.label(logo, word, 46, "TitleLabel")
		l.add_theme_color_override("font_color", UiTheme.ORANGE if word == "CANNON" else UiTheme.CREAM)
		l.add_theme_constant_override("outline_size", 14)
	# 지역 선택: ◀ [지역 깃발] ▶ + 설명. 잠긴 지역은 볼 수만 있고 출격은 막힙니다.
	var sub_holder: HBoxContainer = HBoxContainer.new()
	sub_holder.add_theme_constant_override("separation", 8)
	left.add_child(sub_holder)
	var prev: Button = UiTheme.button(sub_holder, "◀", _step_region.bind(-1), "WoodButton", 16)
	prev.custom_minimum_size = Vector2(44, 40)
	region_label = UiTheme.banner(sub_holder, "", 17)
	var nxt: Button = UiTheme.button(sub_holder, "▶", _step_region.bind(1), "WoodButton", 16)
	nxt.custom_minimum_size = Vector2(44, 40)
	region_desc = UiTheme.label(left, "", 13, "DimLabel")
	region_info = UiTheme.label(left, "", 13, "DimLabel")
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	left.add_child(gap)

	start_button = UiTheme.button(left, "출격!", func() -> void: start_requested.emit(), "", 30)
	var start: Button = start_button
	start.custom_minimum_size = Vector2(0, 60)
	workshop_button = UiTheme.button(left, "", func() -> void: workshop_requested.emit(), "WoodButton", 18)
	workshop_button.custom_minimum_size = Vector2(0, 56)
	var wh: HBoxContainer = HBoxContainer.new()
	wh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wh.offset_left = 18
	wh.offset_right = -18
	wh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	workshop_button.add_child(wh)
	var wl: Label = UiTheme.label(wh, "작업장", 20, "TitleLabel")
	wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wl.size_flags_vertical = Control.SIZE_FILL
	UiTheme.icon_rect(wh, "chip", 26)
	chips_value = UiTheme.label(wh, "", 18, "TitleLabel")
	chips_value.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	# 기록 패널
	var rec: PanelContainer = UiTheme.panel(left)
	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	rec.add_child(rv)
	var rt: Label = UiTheme.label(rv, "기록", 17, "TitleLabel")
	rt.add_theme_color_override("font_color", UiTheme.GOLD)
	var tiles: HBoxContainer = HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 6)
	rv.add_child(tiles)
	for spec in [["runs", "런"], ["best_wave", "최고 웨이브"], ["region_clears", "지역 클리어"], ["total_chips", "누적 칩"]]:
		var tile: PanelContainer = UiTheme.panel(tiles, "PillPanel")
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tv: VBoxContainer = VBoxContainer.new()
		tv.add_theme_constant_override("separation", -2)
		tile.add_child(tv)
		var val: Label = UiTheme.label(tv, "0", 22, "TitleLabel")
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var cap: Label = UiTheme.label(tv, spec[1], 11, "DimLabel")
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stat_values[spec[0]] = val
	last_label = UiTheme.label(rv, "", 13, "DimLabel")
	last_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(spacer)
	var snd: Button = UiTheme.button(left, "⚙ 설정  [Esc]", func() -> void: SettingsWindow.open(self), "WoodButton", 15)
	snd.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	snd.custom_minimum_size = Vector2(160, 42)
	var dbg: HBoxContainer = HBoxContainer.new()
	dbg.add_theme_constant_override("separation", 6)
	left.add_child(dbg)
	UiTheme.button(dbg, "[디버그] 칩 +100", func() -> void: MetaState.debug_add_chips(100), "WoodButton", 12)
	UiTheme.button(dbg, "[디버그] 저장 초기화", MetaState.reset_save, "WoodButton", 12)
	UiTheme.button(dbg, "[디버그] 지역 해금", MetaState.debug_unlock_regions, "WoodButton", 12)

	# 오른쪽: 로드아웃, 조작 안내
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 12)
	h.add_child(right)
	var top_gap: Control = Control.new()
	top_gap.custom_minimum_size = Vector2(0, 110)
	right.add_child(top_gap)
	var lo: PanelContainer = UiTheme.panel(right)
	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	lo.add_child(lv)
	var lt: Label = UiTheme.label(lv, "로드아웃 · 대포 선택", 20, "TitleLabel")
	lt.add_theme_color_override("font_color", UiTheme.GOLD)
	# 대포 카드를 좌우로 나열 (차체가 늘어나면 가로 스크롤)
	var lscroll: ScrollContainer = ScrollContainer.new()
	lscroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lscroll.custom_minimum_size = Vector2(0, 372)
	lv.add_child(lscroll)
	loadout = HBoxContainer.new()
	loadout.add_theme_constant_override("separation", 14)
	lscroll.add_child(loadout)
	var spacer2: Control = Control.new()
	spacer2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(spacer2)
	# 조작 안내 패널은 사용자 요청으로 뺐습니다 (2026-11-30)

	MetaState.changed.connect(_refresh)
	_refresh()


## 로비에서 Esc: 설정 창 (이미 열려 있으면 설정 창이 직접 닫음)
func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		SettingsWindow.open(self)


func _refresh() -> void:
	var affordable: int = 0
	for it in MetaState.WORKSHOP:
		if String(it["branch"]) == "대포 차체" or not MetaState.is_item_available(String(it["id"])):
			continue # 대포는 로드아웃에서 해금, 잠긴 대포의 전용 연구는 아직 못 삼
		var cost: int = MetaState.cost_of(String(it["id"]))
		if cost >= 0 and cost <= MetaState.chips:
			affordable += 1
	chips_value.text = "%d%s" % [MetaState.chips, "" if affordable == 0 else "   · 살 수 있는 항목 %d" % affordable]
	var st: Dictionary = MetaState.stats
	for k in stat_values:
		(stat_values[k] as Label).text = str(int(st.get(k, 0)))
	var r: Dictionary = MetaState.last_result
	if r.is_empty():
		last_label.text = "아직 기록이 없습니다. 첫 출격을 해 보세요!" if int(st.get("runs", 0)) == 0 else ""
	else:
		last_label.text = "지난 런  웨이브 %d 클리어 · Lv %d · %d분 · 칩 +%d" % [
			int(r["waves_cleared"]), int(r["level"]), int(float(r["elapsed"]) / 60.0), int(r["chips"])]
	_refresh_loadout()
	_refresh_region()


## 보고 있는 지역의 배경으로 부드럽게 바꿉니다 (잠긴 지역도 미리 보여줌)
func _swap_backdrop(region_id: String) -> void:
	if region_id == _bg_region or bg_rect == null:
		return
	_bg_region = region_id
	var tex: Texture2D = UiTheme.backdrop_texture(region_id)
	var old: TextureRect = bg_rect.duplicate() as TextureRect
	add_child(old)
	move_child(old, bg_rect.get_index() + 1)
	bg_rect.texture = tex
	var tw: Tween = create_tween()
	tw.tween_property(old, "modulate:a", 0.0, 0.35)
	tw.tween_callback(old.queue_free)


func _step_region(dir: int) -> void:
	var n: int = RegionTable.all().size()
	_view_region = posmod(_view_region + dir, n)
	var id: String = String(RegionTable.all()[_view_region]["id"])
	if MetaState.is_region_unlocked(id):
		MetaState.select_region(id) # changed 신호로 _refresh 가 다시 불립니다
	else:
		_refresh_region()


func _refresh_region() -> void:
	if _view_region < 0:
		_view_region = RegionTable.index_of(MetaState.selected_region)
	var r: Dictionary = RegionTable.all()[_view_region]
	var unlocked: bool = MetaState.is_region_unlocked(String(r["id"]))
	region_label.text = "지역 %d · %s" % [_view_region + 1, r["name"]]
	if unlocked:
		var cleared: int = int(MetaState.cleared_regions.get(r["id"], 0))
		region_desc.text = String(r["desc"])
		region_info.text = "난이도 ×%.1f · 기술 칩 ×%.1f%s" % [float(r["mult"]), float(r["chip_mult"]), "" if cleared == 0 else " · 클리어 %d회" % cleared]
		region_desc.modulate = Color.WHITE
	else:
		var req: Dictionary = RegionTable.find(String(r["requires"]))
		region_desc.text = "잠김 · %s 을(를) 클리어하면 열립니다" % req["name"]
		region_info.text = ""
		region_desc.modulate = Color(1, 0.75, 0.7)
	_swap_backdrop(String(r["id"]))
	start_button.disabled = not unlocked
	start_button.text = "출격!" if unlocked else "잠긴 지역"


func _unlock_chassis(ch: ChassisDef) -> void:
	if MetaState.buy(ch.unlock_id):
		MetaState.select_chassis(ch.id)


func _refresh_loadout() -> void:
	for c in loadout.get_children():
		c.queue_free()
	for ch in ChassisDef.all():
		loadout.add_child(_make_chassis_card(ch))


## 대포 카드: 3D 미리보기 + 이름 + 설명 + 선택 버튼
func _make_chassis_card(ch: ChassisDef) -> Control:
	var unlocked: bool = MetaState.is_unlocked(ch.unlock_id)
	var selected: bool = MetaState.selected_chassis == ch.id
	var card: PanelContainer = UiTheme.panel(null, "ParchmentPanel")
	card.custom_minimum_size = Vector2(250, 0)
	if selected:
		card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PARCHMENT, UiTheme.ORANGE, 4, 12, 12.0))
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	# 미리보기 창: 하늘빛 바탕 위에 대포가 천천히 돕니다
	var stage: PanelContainer = UiTheme.panel(v)
	stage.add_theme_stylebox_override("panel", UiTheme.box(Color("9fd0f0") if unlocked else Color("6f7a80"), UiTheme.PARCHMENT_DARK, 2, 10, 0.0))
	var preview: CannonPreview = CannonPreview.create(ch, Vector2(222, 160))
	stage.add_child(preview)
	if not unlocked:
		preview.modulate = Color(0.35, 0.35, 0.38)
		preview.spin_speed = 0.0
		var lock: Label = UiTheme.label(stage, "잠김", 22, "TitleLabel")
		lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	elif not selected:
		preview.spin_speed = 0.25
	var nm: Label = UiTheme.label(v, ch.display_name, 19, "InkLabel")
	nm.add_theme_font_override("font", UiTheme.font(true))
	var desc: Label = UiTheme.label(v, ch.description, 12, "InkLabel")
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(222, 64)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.modulate = Color(1, 1, 1, 0.8)
	var b: Button
	if not unlocked:
		# 잠긴 대포는 여기서 기술 칩으로 바로 해금하고 곧바로 선택합니다
		var cost: int = MetaState.cost_of(ch.unlock_id)
		b = UiTheme.button(v, "해금  %d" % cost, _unlock_chassis.bind(ch), "", 14)
		UiTheme.button_icon(b, "chip", 22)
		b.disabled = cost < 0 or MetaState.chips < cost
		if b.disabled:
			b.tooltip_text = "기술 칩이 %d개 더 필요합니다" % (cost - MetaState.chips)
	elif selected:
		b = UiTheme.button(v, "✓ 선택됨", Callable(), "GreenButton", 14)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		b = UiTheme.button(v, "선택", MetaState.select_chassis.bind(ch.id), "", 14)
	b.custom_minimum_size = Vector2(0, 42)
	return card
