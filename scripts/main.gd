extends Node
## 화면 전환: 기지 ↔ 작업장, 기지 ↔ 런

var current: Node


func _ready() -> void:
	_setup_font()
	_show_base()


## 한글 시스템 폰트와 공용 UI 테마(UiTheme)를 창 전체에 겁니다.
func _setup_font() -> void:
	get_window().theme = UiTheme.shared()
	ThemeDB.fallback_font = UiTheme.font(false)


func _clear() -> void:
	if current != null:
		current.queue_free()
		current = null


func _show_base() -> void:
	_clear()
	var base: BaseScreen = BaseScreen.new()
	base.start_requested.connect(_start_run)
	base.workshop_requested.connect(_show_workshop)
	add_child(base)
	current = base


func _show_workshop() -> void:
	_clear()
	var ws: WorkshopScreen = WorkshopScreen.new()
	ws.back_requested.connect(_show_base)
	add_child(ws)
	current = ws


func _start_run() -> void:
	_clear()
	var run: CannonRun = CannonRun.new()
	run.run_ended.connect(MetaState.apply_run_result)
	run.exit_requested.connect(_show_base)
	add_child(run)
	current = run
