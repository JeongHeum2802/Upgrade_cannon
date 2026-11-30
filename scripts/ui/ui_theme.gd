class_name UiTheme
extends RefCounted
## 컨셉 아트(밝은 판타지 초원, 주황 대포, 빨강·금색 별 깃발)에 맞춘 공용 UI 테마와 만들기 도우미.
## main.gd 가 build() 결과를 창 전체 테마로 겁니다. 화면 코드는 theme_type_variation 이름으로 모양을 고릅니다.
##
## 변형 이름
##   Label:          InkLabel(양피지 위 진한 글자), TitleLabel(굵은 큰 제목), DimLabel(흐린 안내)
##   Button:         (기본 주황), WoodButton(나무), RedButton(위험), RowButton(강화 줄), SkillButton(스킬 칸)
##   PanelContainer: (기본 나무 패널), ParchmentPanel(양피지), BannerPanel(빨간 깃발), PillPanel(작은 알약), BadgePanel(키 표시)

const INK: Color = Color("2b1d14")
const CREAM: Color = Color("fff3d6")
const WOOD: Color = Color("4a3324")
const WOOD_DARK: Color = Color("2f2019")
const WOOD_LIGHT: Color = Color("6b4a33")
const GOLD: Color = Color("f0c254")
const GOLD_DARK: Color = Color("a87a28")
const ORANGE: Color = Color("f08a24")
const ORANGE_DARK: Color = Color("a8520f")
const RED: Color = Color("c92f2f")
const RED_DARK: Color = Color("7d1a1c")
const PARCHMENT: Color = Color("f4e4bf")
const PARCHMENT_DARK: Color = Color("c9a86a")
const GREEN: Color = Color("6cc04a")
const GREEN_DARK: Color = Color("3d7a2a")
const BLUE: Color = Color("4f9be0")
const SCRAP: Color = Color("f2c46b") ## 고철
const CORE: Color = Color("5fe0ff") ## 에너지 코어
const CHIP: Color = Color("ffd45a") ## 기술 칩

static var _regular: Font
static var _bold: Font
static var _shared: Theme


## 화면마다 최상위 Control 의 theme 에 겁니다. (부모가 일반 Node 이면 창 테마가 전달되지 않기 때문)
static func shared() -> Theme:
	if _shared == null:
		_shared = build()
	return _shared


## 게임용 제목 글씨 (assets/fonts, 모두 SIL OFL). 바꾸려면 DISPLAY_FONT 만 고치면 됩니다.
##   Jua-Regular.ttf (둥글고 귀여움) · DoHyeon-Regular.ttf (곧고 단단함) · BlackHanSans-Regular.ttf (아주 굵은 제목체)
##   NotoSansKR-VF.ttf (가변 굵기 고딕, weight 적용)
const DISPLAY_FONT: String = "res://assets/fonts/DoHyeon-Regular.ttf"
## 게임 전체 기본 글씨 (사용자 선택: Do Hyeon). 이 폰트에 없는 기호(★ ♪ ● 등)는 시스템 폰트로 채웁니다.
const BODY_FONT: String = "res://assets/fonts/DoHyeon-Regular.ttf"
## Do Hyeon 은 같은 크기에서 맑은 고딕보다 작게 보여서 모든 글씨 크기에 곱합니다
const FONT_SCALE: float = 1.12
static var _display_cache: Dictionary = {}


static func display_font(weight: int = 900) -> Font:
	var path: String = DISPLAY_FONT
	if OS.has_environment("UI_FONT"): # 비교 캡처용
		path = "res://assets/fonts/" + OS.get_environment("UI_FONT")
	var key: String = "%s|%d" % [path, weight]
	if _display_cache.has(key):
		return _display_cache[key]
	var f: Font = font(true)
	if ResourceLoader.exists(path):
		if path.ends_with("-VF.ttf"):
			var fv: FontVariation = FontVariation.new()
			fv.base_font = load(path)
			fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
			f = fv
		else:
			f = load(path)
	_display_cache[key] = f
	return f


static func font(bold: bool = false) -> Font:
	if _regular == null:
		var names: PackedStringArray = PackedStringArray(["Malgun Gothic", "맑은 고딕", "Apple SD Gothic Neo", "Noto Sans CJK KR", "NanumGothic", "sans-serif"])
		var sys: SystemFont = SystemFont.new()
		sys.font_names = names
		var sys_bold: SystemFont = SystemFont.new()
		sys_bold.font_names = names
		sys_bold.font_weight = 800
		if ResourceLoader.exists(BODY_FONT):
			var ff: FontFile = load(BODY_FONT)
			ff.fallbacks = [sys]
			_regular = ff
			# Do Hyeon 은 굵기가 하나뿐이라 굵은 글씨는 살짝 두껍게(embolden) 만듭니다
			var fb: FontVariation = FontVariation.new()
			fb.base_font = ff
			fb.variation_embolden = 0.6
			_bold = fb
		else:
			_regular = sys
			_bold = sys_bold
	return _bold if bold else _regular


static func box(bg: Color, border: Color = Color.TRANSPARENT, bw: int = 0, radius: int = 10, margin: float = 10.0) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.anti_aliasing = true
	return s


## 아래쪽 테두리를 두껍게 해 눌리는 입체 버튼처럼 보이게 합니다.
static func button_box(bg: Color, edge: Color, pressed: bool = false, radius: int = 10) -> StyleBoxFlat:
	var s: StyleBoxFlat = box(bg, edge, 2, radius, 8.0)
	s.border_width_bottom = 2 if pressed else 5
	s.content_margin_top = 8.0 if not pressed else 11.0
	s.content_margin_bottom = 8.0 if not pressed else 5.0
	s.content_margin_left = 12.0
	s.content_margin_right = 12.0
	return s


static func build() -> Theme:
	var t: Theme = Theme.new()
	t.default_font = font(false)
	t.default_font_size = int(round(15 * FONT_SCALE))

	# --- 글자 ---
	t.set_color("font_color", "Label", CREAM)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Label", 4)
	t.set_type_variation("InkLabel", "Label")
	t.set_color("font_color", "InkLabel", INK)
	t.set_constant("outline_size", "InkLabel", 0)
	t.set_type_variation("TitleLabel", "Label")
	t.set_font("font", "TitleLabel", font(true))
	t.set_constant("outline_size", "TitleLabel", 6)
	t.set_type_variation("DimLabel", "Label")
	t.set_color("font_color", "DimLabel", Color(CREAM, 0.7))
	t.set_constant("outline_size", "DimLabel", 3)

	# --- 버튼 ---
	_button_type(t, "Button", ORANGE, ORANGE_DARK)
	t.set_type_variation("WoodButton", "Button")
	_button_type(t, "WoodButton", WOOD_LIGHT, WOOD_DARK)
	t.set_type_variation("RedButton", "Button")
	_button_type(t, "RedButton", RED, RED_DARK)
	t.set_type_variation("GreenButton", "Button")
	_button_type(t, "GreenButton", GREEN, GREEN_DARK)
	# 강화 줄: 나무 위에 놓이는 밝은 나무 줄, 살 수 있으면 금테
	t.set_type_variation("RowButton", "Button")
	var row: StyleBoxFlat = box(WOOD_LIGHT, GOLD_DARK, 2, 8, 6.0)
	t.set_stylebox("normal", "RowButton", row)
	var row_h: StyleBoxFlat = box(WOOD_LIGHT.lightened(0.12), GOLD, 2, 8, 6.0)
	t.set_stylebox("hover", "RowButton", row_h)
	var row_p: StyleBoxFlat = box(WOOD_LIGHT.darkened(0.15), GOLD, 2, 8, 6.0)
	t.set_stylebox("pressed", "RowButton", row_p)
	t.set_stylebox("disabled", "RowButton", box(Color(WOOD_DARK, 0.9), Color(GOLD_DARK, 0.25), 1, 8, 6.0))
	t.set_stylebox("focus", "RowButton", StyleBoxEmpty.new())
	# 스킬 칸: 둥근 사각 나무 + 금테
	t.set_type_variation("SkillButton", "Button")
	t.set_stylebox("normal", "SkillButton", box(WOOD, GOLD, 3, 14, 6.0))
	t.set_stylebox("hover", "SkillButton", box(WOOD.lightened(0.1), GOLD.lightened(0.2), 3, 14, 6.0))
	t.set_stylebox("pressed", "SkillButton", box(WOOD.darkened(0.1), GOLD, 3, 14, 6.0))
	t.set_stylebox("disabled", "SkillButton", box(Color(WOOD_DARK, 0.92), GOLD_DARK, 3, 14, 6.0))
	t.set_stylebox("focus", "SkillButton", StyleBoxEmpty.new())

	# --- 패널 ---
	var wood: StyleBoxFlat = box(Color(WOOD, 0.95), GOLD_DARK, 3, 14, 14.0)
	wood.shadow_color = Color(0, 0, 0, 0.35)
	wood.shadow_size = 6
	wood.shadow_offset = Vector2(0, 3)
	t.set_stylebox("panel", "PanelContainer", wood)
	t.set_type_variation("ParchmentPanel", "PanelContainer")
	var parch: StyleBoxFlat = box(PARCHMENT, PARCHMENT_DARK, 3, 12, 14.0)
	parch.shadow_color = Color(0, 0, 0, 0.3)
	parch.shadow_size = 6
	parch.shadow_offset = Vector2(0, 4)
	t.set_stylebox("panel", "ParchmentPanel", parch)
	t.set_type_variation("BannerPanel", "PanelContainer")
	var banner: StyleBoxFlat = box(RED, GOLD, 3, 6, 6.0)
	banner.content_margin_left = 26.0
	banner.content_margin_right = 26.0
	banner.shadow_color = Color(0, 0, 0, 0.35)
	banner.shadow_size = 5
	banner.shadow_offset = Vector2(0, 3)
	t.set_stylebox("panel", "BannerPanel", banner)
	t.set_type_variation("PillPanel", "PanelContainer")
	var pill: StyleBoxFlat = box(Color(WOOD_DARK, 0.88), GOLD_DARK, 2, 20, 4.0)
	pill.content_margin_left = 10.0
	pill.content_margin_right = 10.0
	t.set_stylebox("panel", "PillPanel", pill)
	t.set_type_variation("BadgePanel", "PanelContainer")
	var badge: StyleBoxFlat = box(INK, GOLD, 2, 7, 2.0)
	badge.content_margin_left = 7.0
	badge.content_margin_right = 7.0
	t.set_stylebox("panel", "BadgePanel", badge)

	# --- 막대, 구분선, 스크롤, 풍선 도움말 ---
	t.set_stylebox("background", "ProgressBar", box(Color(WOOD_DARK, 0.92), INK, 2, 8, 0.0))
	t.set_stylebox("fill", "ProgressBar", box(GREEN, Color.TRANSPARENT, 0, 7, 0.0))
	t.set_color("font_color", "ProgressBar", CREAM)
	var line: StyleBoxLine = StyleBoxLine.new()
	line.color = Color(GOLD_DARK, 0.8)
	line.thickness = 2
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 10)
	t.set_stylebox("scroll", "VScrollBar", box(Color(WOOD_DARK, 0.6), Color.TRANSPARENT, 0, 6, 0.0))
	t.set_stylebox("grabber", "VScrollBar", box(GOLD_DARK, Color.TRANSPARENT, 0, 6, 0.0))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(GOLD, Color.TRANSPARENT, 0, 6, 0.0))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(GOLD, Color.TRANSPARENT, 0, 6, 0.0))
	var track: StyleBoxFlat = box(UiTheme.WOOD_DARK, UiTheme.GOLD_DARK, 2, 6, 0.0)
	track.content_margin_top = 5.0
	track.content_margin_bottom = 5.0
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", box(UiTheme.ORANGE, Color.TRANSPARENT, 0, 6, 0.0))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(UiTheme.ORANGE.lightened(0.15), Color.TRANSPARENT, 0, 6, 0.0))
	t.set_stylebox("panel", "TooltipPanel", box(PARCHMENT, PARCHMENT_DARK, 2, 6, 8.0))
	t.set_color("font_color", "TooltipLabel", INK)
	return t


static func _button_type(t: Theme, type: String, bg: Color, edge: Color) -> void:
	t.set_stylebox("normal", type, button_box(bg, edge))
	t.set_stylebox("hover", type, button_box(bg.lightened(0.12), edge))
	t.set_stylebox("pressed", type, button_box(bg.darkened(0.1), edge, true))
	t.set_stylebox("disabled", type, button_box(Color("5d5048"), Color("3a302a")))
	t.set_stylebox("focus", type, StyleBoxEmpty.new())
	t.set_font("font", type, font(true))
	t.set_color("font_color", type, CREAM)
	t.set_color("font_hover_color", type, Color.WHITE)
	t.set_color("font_pressed_color", type, CREAM)
	t.set_color("font_hover_pressed_color", type, Color.WHITE)
	t.set_color("font_disabled_color", type, Color(CREAM, 0.5))
	t.set_color("font_outline_color", type, INK)
	t.set_constant("outline_size", type, 4)


# =====================================================================
# 만들기 도우미
# =====================================================================

static func label(parent: Node, text: String, size: int = 15, variation: String = "") -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", int(round(size * FONT_SCALE)))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if variation != "":
		l.theme_type_variation = variation
	if parent != null:
		parent.add_child(l)
	return l


static func panel(parent: Node, variation: String = "") -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	if variation != "":
		p.theme_type_variation = variation
	if parent != null:
		parent.add_child(p)
	return p


static func button(parent: Node, text: String, cb: Callable, variation: String = "", size: int = 16) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", int(round(size * FONT_SCALE)))
	if variation != "":
		b.theme_type_variation = variation
	if cb.is_valid():
		b.pressed.connect(cb)
	if parent != null:
		parent.add_child(b)
	return b


## 빨간 별 깃발 배너 (★ 제목 ★)
static func banner(parent: Node, text: String, size: int = 20, color: Color = RED) -> Label:
	var p: PanelContainer = panel(parent, "BannerPanel")
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if color != RED:
		var s: StyleBoxFlat = box(color, GOLD, 3, 6, 6.0)
		s.content_margin_left = 26.0
		s.content_margin_right = 26.0
		s.shadow_color = Color(0, 0, 0, 0.35)
		s.shadow_size = 5
		s.shadow_offset = Vector2(0, 3)
		p.add_theme_stylebox_override("panel", s)
	var h: HBoxContainer = HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var s1: Label = label(h, "★", size - 4, "TitleLabel")
	s1.add_theme_color_override("font_color", GOLD)
	var l: Label = label(h, text, size, "TitleLabel")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var s2: Label = label(h, "★", size - 4, "TitleLabel")
	s2.add_theme_color_override("font_color", GOLD)
	return l


## 키보드 키 표시 [Q]
static func key_badge(parent: Node, key: String, size: int = 13) -> PanelContainer:
	var p: PanelContainer = panel(parent, "BadgePanel")
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l: Label = label(p, key, size, "TitleLabel")
	l.add_theme_color_override("font_color", GOLD)
	l.add_theme_constant_override("outline_size", 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return p


## 자원 아이콘 (tools/blender/build_assets.py --icons 로 렌더링 + tools/ui/outline_icons.py 외곽선)
const ICONS: Dictionary = {
	"scrap": "res://assets/ui/icons/icon_scrap.png",
	"core": "res://assets/ui/icons/icon_core.png",
	"chip": "res://assets/ui/icons/icon_chip.png",
}
## 아이콘 파일이 없을 때 대신 쓰는 글자와 색
const ICON_FALLBACK: Dictionary = {"scrap": ["●", SCRAP], "core": ["◆", CORE], "chip": ["★", CHIP]}
static var _icon_cache: Dictionary = {}


static func icon(id: String) -> Texture2D:
	if _icon_cache.has(id):
		return _icon_cache[id]
	var tex: Texture2D = null
	# 표에 없으면 assets/ui/icons/icon_<id>.png 를 찾습니다 (작업장 항목은 ws_<항목 id>)
	var path: String = ICONS.get(id, "res://assets/ui/icons/icon_%s.png" % id)
	if path != "" and ResourceLoader.exists(path):
		tex = load(path)
	_icon_cache[id] = tex
	return tex


## 모듈 그림 id (작업장에서 쓰던 그림이 있으면 그것, 없으면 icon_<모듈 id>)
static func module_icon_id(module_id: String) -> String:
	if module_id == "mod_split":
		return "ws_module_split"
	return module_id


## 자원 아이콘 한 칸 (size px 정사각형)
static func icon_rect(parent: Node, id: String, size: float = 20.0) -> Control:
	var tex: Texture2D = icon(id)
	if tex == null:
		var fb: Array = ICON_FALLBACK.get(id, ["?", CREAM])
		var l: Label = label(parent, fb[0], int(size * 0.8), "TitleLabel")
		l.add_theme_color_override("font_color", fb[1])
		return l
	var r: TextureRect = TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent != null:
		parent.add_child(r)
	return r


## 버튼에 자원 아이콘 달기
static func button_icon(b: Button, id: String, size: int = 22) -> void:
	b.icon = icon(id)
	b.expand_icon = false
	b.add_theme_constant_override("icon_max_width", size)


## 자원 알약: [아이콘] 45
static func resource_pill(parent: Node, icon_id: String, tip: String) -> Label:
	var p: PanelContainer = panel(parent, "PillPanel")
	p.tooltip_text = tip
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	icon_rect(h, icon_id, 26)
	var v: Label = label(h, "0", 16, "TitleLabel")
	return v


## 지역 배경 그림 경로 (assets/ui/lobby_bg_<지역 id>.png, 없으면 기본 그림)
static func backdrop_texture(region_id: String) -> Texture2D:
	for path in ["res://assets/ui/lobby_bg_%s.png" % region_id, "res://assets/ui/lobby_bg.png"]:
		if ResourceLoader.exists(path):
			return load(path)
	return null


## 화면 배경: 선택한 지역 그림 + 어둡게 덮는 그라디언트 (왼쪽이 더 어둡게). 그림 TextureRect 를 돌려줍니다(지역을 바꿀 때 교체용).
static func backdrop(parent: Control, darkness: float = 0.45, region_id: String = "") -> TextureRect:
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("8fc7ef")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	var tr: TextureRect = TextureRect.new()
	tr.texture = backdrop_texture(region_id if region_id != "" else MetaState.selected_region)
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	var g: Gradient = Gradient.new()
	g.colors = PackedColorArray([Color(0.08, 0.05, 0.03, darkness + 0.25), Color(0.08, 0.05, 0.03, darkness * 0.35)])
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	var shade: TextureRect = TextureRect.new()
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(shade)
	return tr
