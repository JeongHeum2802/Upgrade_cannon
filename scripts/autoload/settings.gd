extends Node
## 그래픽·키 설정 (오토로드 이름: Settings). 사운드 볼륨은 Audio 가 맡습니다. 모두 user://settings.cfg 에 저장.
##
## 키: 게임 코드는 키 번호 대신 아래 ACTIONS 의 입력 액션 이름으로 검사합니다 (Input/InputEvent.is_action_pressed).
## 설정 창에서 바꾼 키는 InputMap 에 바로 반영되고 저장됩니다. Esc(설정 창)는 바꿀 수 없습니다.

signal changed

const PATH: String = "user://settings.cfg"

## 액션 id → [표시 이름, 기본 키]
const ACTIONS: Array = [
	["skill_1", "스킬 1 (Q 칸)", KEY_Q],
	["skill_2", "스킬 2 (W 칸)", KEY_W],
	["skill_3", "스킬 3 (E 칸)", KEY_E],
	["upgrade_1", "강화 1 · 공격력 / 카드 1", KEY_1],
	["upgrade_2", "강화 2 · 연사 속도 / 카드 2", KEY_2],
	["upgrade_3", "강화 3 · 사거리 / 카드 3", KEY_3],
	["upgrade_4", "강화 4 · 내구도", KEY_4],
	["upgrade_5", "강화 5 · 자동 수리", KEY_5],
	["upgrade_6", "강화 6 · 치명타", KEY_6],
	["reroll", "카드 다시 뽑기", KEY_R],
	["target_mode", "조준 우선순위 바꾸기", KEY_T],
	["camera_reset", "카메라 초기화", KEY_C],
	["debug_panel", "디버그 패널", KEY_F1],
]

const WINDOW_SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const QUALITY_NAMES: Array[String] = ["낮음", "보통", "높음"]

var fullscreen: bool = false
var window_size_index: int = 0
var vsync: bool = true
var quality: int = 2 ## 0 낮음(그림자 끔, 75% 해상도) · 1 보통(그림자) · 2 높음(그림자 + 계단 현상 제거)
var keys: Dictionary = {} ## 액션 id → 물리 키 번호 (Key)
var _saved_graphics: bool = false ## 저장된 그래픽 설정이 있을 때만 시작 시 창 크기를 바꿈


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in ACTIONS:
		keys[a[0]] = a[2]
	_load()
	apply_keys()
	if _saved_graphics:
		call_deferred("apply_graphics")


# =====================================================================
# 그래픽
# =====================================================================

## 에디터의 "게임" 탭 안에 들어가 실행 중인지. 이때는 창 모드·크기·위치를 바꿀 수 없어서 건너뜁니다.
func is_embedded() -> bool:
	return Engine.has_method("is_embedded_in_editor") and Engine.call("is_embedded_in_editor")


func apply_graphics() -> void:
	var win: Window = get_window()
	if is_embedded():
		pass # 창 모드·크기는 실제 실행(내보낸 게임이나 따로 띄운 창)에서만 적용
	elif fullscreen:
		win.mode = Window.MODE_FULLSCREEN
	else:
		win.mode = Window.MODE_WINDOWED
		var sz: Vector2i = WINDOW_SIZES[clampi(window_size_index, 0, WINDOW_SIZES.size() - 1)]
		var screen: Rect2i = DisplayServer.screen_get_usable_rect(win.current_screen)
		sz = Vector2i(mini(sz.x, screen.size.x), mini(sz.y, screen.size.y))
		win.size = sz
		win.position = screen.position + (screen.size - sz) / 2
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	var vp: Viewport = get_viewport()
	vp.msaa_3d = Viewport.MSAA_4X if quality >= 2 else Viewport.MSAA_DISABLED
	vp.scaling_3d_scale = 0.75 if quality == 0 else 1.0
	changed.emit()


## 그림자를 켤지 (RunView3D 가 해 그림자에 씁니다)
func shadows_enabled() -> bool:
	return quality >= 1


func set_graphics(key: String, value: Variant) -> void:
	set(key, value)
	apply_graphics()
	save()


# =====================================================================
# 키
# =====================================================================

func apply_keys() -> void:
	for a in ACTIONS:
		var id: String = a[0]
		if not InputMap.has_action(id):
			InputMap.add_action(id)
		InputMap.action_erase_events(id)
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = int(keys.get(id, a[2]))
		InputMap.action_add_event(id, ev)


## 키 바꾸기. 같은 키를 쓰던 다른 액션과는 서로 맞바꿉니다. 맞바꾼 액션 id 를 돌려줍니다 ("" 이면 없음).
func rebind(action: String, key: int) -> String:
	var swapped: String = ""
	for a in ACTIONS:
		var id: String = a[0]
		if id != action and int(keys[id]) == key:
			keys[id] = keys[action]
			swapped = id
	keys[action] = key
	apply_keys()
	save()
	changed.emit()
	return swapped


func reset_keys() -> void:
	for a in ACTIONS:
		keys[a[0]] = a[2]
	apply_keys()
	save()
	changed.emit()


static func key_name(key: int) -> String:
	return OS.get_keycode_string(key)


func action_key_name(action: String) -> String:
	return key_name(int(keys.get(action, 0)))


# =====================================================================
# 저장
# =====================================================================

func save() -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.load(PATH) # 사운드 칸(Audio)을 지우지 않게 먼저 읽음
	cf.set_value("graphics", "fullscreen", fullscreen)
	cf.set_value("graphics", "window_size_index", window_size_index)
	cf.set_value("graphics", "vsync", vsync)
	cf.set_value("graphics", "quality", quality)
	for id in keys:
		cf.set_value("keys", id, int(keys[id]))
	cf.save(PATH)


func _load() -> void:
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	_saved_graphics = cf.has_section("graphics")
	fullscreen = bool(cf.get_value("graphics", "fullscreen", fullscreen))
	window_size_index = int(cf.get_value("graphics", "window_size_index", window_size_index))
	vsync = bool(cf.get_value("graphics", "vsync", vsync))
	quality = int(cf.get_value("graphics", "quality", quality))
	for a in ACTIONS:
		keys[a[0]] = int(cf.get_value("keys", a[0], a[2]))
