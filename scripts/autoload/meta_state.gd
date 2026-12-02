extends Node
## 런과 상관없이 남는 영구 상태(기술 칩, 작업장, 통계)와 저장을 담당합니다.
## 저장 위치: user://meta_save.json, 런 기록: user://run_log.csv

signal changed

const SAVE_PATH: String = "user://meta_save.json"
const RUN_LOG_PATH: String = "user://run_log.csv"
const SAVE_VERSION: int = 1

## 작업장 항목. branch 는 작업장 화면의 칸 (강해지기, 모듈 연구, 스킬 연구, 대포 차체). costs 가 있으면 단계별 비용, 없으면 cost_base + cost_step × 현재 단계
const WORKSHOP: Array[Dictionary] = [
	{"id": "power", "branch": "강해지기", "name": "기초 화력", "desc": "시작 공격력 +5%",
		"max": 10, "cost_base": 10, "cost_step": 10},
	{"id": "armor", "branch": "강해지기", "name": "강화 장갑", "desc": "시작 내구도 +8%",
		"max": 10, "cost_base": 10, "cost_step": 10},
	{"id": "funds", "branch": "강해지기", "name": "비상 자금", "desc": "시작 고철 +20",
		"max": 5, "cost_base": 15, "cost_step": 15},
	{"id": "collector", "branch": "강해지기", "name": "고철 수집기", "desc": "고철 획득 +5%",
		"max": 5, "cost_base": 20, "cost_step": 20},
	{"id": "reroll", "branch": "강해지기", "name": "다시 뽑기", "desc": "런당 카드 리롤 +1",
		"max": 3, "costs": [40, 80, 120]},
	{"id": "module_split", "branch": "모듈 연구", "name": "분열탄", "desc": "분열탄 모듈 카드 해금",
		"max": 1, "costs": [40]},
	{"id": "module_hourglass", "branch": "모듈 연구", "name": "모래시계", "desc": "모래시계 모듈 카드 해금",
		"max": 1, "costs": [40]},
	{"id": "skill_shockwave", "branch": "스킬 연구", "name": "충격파", "desc": "충격파 스킬 카드 해금",
		"max": 1, "costs": [50]},
	{"id": "skill_overdrive", "branch": "스킬 연구", "name": "오버드라이브", "desc": "오버드라이브 스킬 카드 해금",
		"max": 1, "costs": [50]},
	{"id": "skill_repair", "branch": "스킬 연구", "name": "긴급 수리", "desc": "긴급 수리 스킬 카드 해금",
		"max": 1, "costs": [50]},
	{"id": "skill_decoy", "branch": "스킬 연구", "name": "미끼 신호기", "desc": "미끼 신호기 스킬 카드 해금",
		"max": 1, "costs": [50]},
	{"id": "skill_salvage_rush", "branch": "스킬 연구", "name": "고철 수확", "desc": "고철 수확 스킬 카드 해금",
		"max": 1, "costs": [50]},
	# 기본 대포 전용 연구 (기본 대포는 처음부터 쓸 수 있어 chassis 조건 없음)
	{"id": "basic_skill_burst", "branch": "스킬 연구", "name": "작렬탄", "desc": "기본 대포 전용 스킬 카드 해금",
		"max": 1, "costs": [60]},
	{"id": "basic_skill_storm", "branch": "스킬 연구", "name": "탄막 회전", "desc": "기본 대포 전용 스킬 카드 해금",
		"max": 1, "costs": [60]},
	{"id": "basic_skill_snipe", "branch": "스킬 연구", "name": "철갑 저격", "desc": "기본 대포 전용 스킬 카드 해금",
		"max": 1, "costs": [60]},
	# 대포 전용 연구: chassis = 그 대포의 해금 id. 대포를 해금하기 전에는 살 수 없음
	{"id": "laser_skill_prism", "branch": "스킬 연구", "chassis": "chassis_laser", "name": "프리즘 폭주", "desc": "레이저 전용 스킬 카드 해금",
		"max": 1, "costs": [60]},
	{"id": "laser_skill_sweep", "branch": "스킬 연구", "chassis": "chassis_laser", "name": "광선 회전", "desc": "레이저 전용 스킬 카드 해금",
		"max": 1, "costs": [60]},
	{"id": "laser_skill_discharge", "branch": "스킬 연구", "chassis": "chassis_laser", "name": "과부하 방출", "desc": "레이저 전용 스킬 카드 해금",
		"max": 1, "costs": [60]},
	{"id": "mortar_skill_gravity", "branch": "스킬 연구", "chassis": "chassis_mortar", "name": "중력탄", "desc": "박격포 전용 스킬 카드 해금",
		"max": 1, "costs": [60]},
	{"id": "mortar_skill_creeping", "branch": "스킬 연구", "chassis": "chassis_mortar", "name": "탄막 행진", "desc": "박격포 전용 스킬 카드 해금",
		"max": 1, "costs": [60]},
	{"id": "mortar_skill_lock_on", "branch": "스킬 연구", "chassis": "chassis_mortar", "name": "표적 추적", "desc": "박격포 전용 스킬 카드 해금",
		"max": 1, "costs": [60]},
	{"id": "chassis_laser", "branch": "대포 차체", "name": "레이저 대포", "desc": "로드아웃에서 레이저 대포 선택 가능",
		"max": 1, "costs": [120]},
	{"id": "chassis_mortar", "branch": "대포 차체", "name": "박격포", "desc": "로드아웃에서 박격포 선택 가능",
		"max": 1, "costs": [120]},
]

var chips: int = 0
var levels: Dictionary = {}
## 없어진 작업장 항목 id → 단계당 환불 칩 (예전 저장 파일을 불러올 때 돌려줌)
const REMOVED_WORKSHOP: Dictionary = {"laser_skill_ramp_lock": 60}
var stats: Dictionary = {"runs": 0, "best_wave": 0, "region_clears": 0, "total_chips": 0}
var last_result: Dictionary = {}
var selected_chassis: String = "basic"
var selected_region: String = "grassland"
var cleared_regions: Dictionary = {} ## 지역 id -> 클리어 횟수


func _ready() -> void:
	load_game()


func level_of(id: String) -> int:
	return int(levels.get(id, 0))


func is_region_unlocked(id: String) -> bool:
	var req: String = String(RegionTable.find(id).get("requires", ""))
	return req == "" or int(cleared_regions.get(req, 0)) > 0


func select_region(id: String) -> void:
	if not is_region_unlocked(id):
		return
	selected_region = id
	save_game()
	changed.emit()


func debug_unlock_regions() -> void:
	for r in RegionTable.all():
		if int(cleared_regions.get(r["id"], 0)) == 0:
			cleared_regions[r["id"]] = 1
	save_game()
	changed.emit()


func is_unlocked(id: String) -> bool:
	return id == "" or level_of(id) > 0


func item(id: String) -> Dictionary:
	for it in WORKSHOP:
		if it["id"] == id:
			return it
	return {}


## 다음 단계 비용. 최대 단계면 -1
## 대포 전용 연구는 그 대포를 해금해야 살 수 있습니다
func is_item_available(id: String) -> bool:
	var it: Dictionary = item(id)
	return not it.is_empty() and is_unlocked(String(it.get("chassis", "")))


func cost_of(id: String) -> int:
	var it: Dictionary = item(id)
	if it.is_empty():
		return -1
	var lv: int = level_of(id)
	if lv >= int(it["max"]):
		return -1
	if it.has("costs"):
		var costs: Array = it["costs"]
		return int(costs[lv])
	return int(it["cost_base"]) + int(it["cost_step"]) * lv


func buy(id: String) -> bool:
	var cost: int = cost_of(id)
	if cost < 0 or chips < cost or not is_item_available(id):
		return false
	chips -= cost
	levels[id] = level_of(id) + 1
	save_game()
	changed.emit()
	return true


func select_chassis(chassis_id: String) -> void:
	var c: ChassisDef = ChassisDef.find(chassis_id)
	if c == null or not is_unlocked(c.unlock_id):
		return
	selected_chassis = chassis_id
	save_game()
	changed.emit()


func apply_run_result(result: Dictionary) -> void:
	var gained: int = int(result.get("chips", 0))
	chips += gained
	stats["runs"] = int(stats["runs"]) + 1
	stats["total_chips"] = int(stats["total_chips"]) + gained
	stats["best_wave"] = maxi(int(stats["best_wave"]), int(result.get("waves_cleared", 0)))
	if bool(result.get("won", false)):
		stats["region_clears"] = int(stats["region_clears"]) + 1
		var rid: String = String(result.get("region", "grassland"))
		cleared_regions[rid] = int(cleared_regions.get(rid, 0)) + 1
	last_result = result
	save_game()
	_append_run_log(result)
	changed.emit()


# --- 디버그 ---

func debug_add_chips(amount: int) -> void:
	chips += amount
	save_game()
	changed.emit()


func reset_save() -> void:
	chips = 0
	levels = {}
	stats = {"runs": 0, "best_wave": 0, "region_clears": 0, "total_chips": 0}
	last_result = {}
	selected_chassis = "basic"
	selected_region = "grassland"
	cleared_regions = {}
	save_game()
	changed.emit()


# --- 저장 ---

func save_game() -> void:
	var data: Dictionary = {
		"version": SAVE_VERSION,
		"chips": chips,
		"levels": levels,
		"stats": stats,
		"selected_chassis": selected_chassis,
		"selected_region": selected_region,
		"cleared_regions": cleared_regions,
	}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("메타 저장 실패: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(data, "\t"))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var text: String = FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("메타 저장 파일을 읽지 못했습니다. 새로 시작합니다.")
		return
	var data: Dictionary = parsed
	# version 이 바뀌면 여기서 이전 포맷을 변환합니다.
	chips = int(data.get("chips", 0))
	selected_chassis = str(data.get("selected_chassis", "basic"))
	selected_region = str(data.get("selected_region", "grassland"))
	cleared_regions = {}
	var cr: Variant = data.get("cleared_regions", {})
	if cr is Dictionary:
		for k in (cr as Dictionary).keys():
			cleared_regions[str(k)] = int((cr as Dictionary)[k])
	# 예전 저장: 지역 클리어 기록이 있으면 초원을 클리어한 것으로 봅니다
	if cleared_regions.is_empty() and int((data.get("stats", {}) as Dictionary).get("region_clears", 0)) > 0:
		cleared_regions["grassland"] = int((data.get("stats", {}) as Dictionary).get("region_clears", 0))
	var lv: Variant = data.get("levels", {})
	if typeof(lv) == TYPE_DICTIONARY:
		levels = {}
		for k in (lv as Dictionary).keys():
			levels[str(k)] = int((lv as Dictionary)[k])
	# 없어진 연구는 산 칩을 돌려주고 지웁니다
	for gone in REMOVED_WORKSHOP:
		if levels.has(gone):
			chips += int(REMOVED_WORKSHOP[gone]) * int(levels[gone])
			levels.erase(gone)
	var st: Variant = data.get("stats", {})
	if typeof(st) == TYPE_DICTIONARY:
		for k in (st as Dictionary).keys():
			stats[str(k)] = int((st as Dictionary)[k])


## 밸런스 검증용 런 기록. 런마다 한 줄씩 CSV에 추가합니다.
func _append_run_log(r: Dictionary) -> void:
	var header: String = "datetime,run_no,won,waves_cleared,level,minutes,chips,kills,scrap_earned,scrap_per_min,avg_buy_interval_s,evolution,evolution_min,mid_boss,region_boss,cards,chassis"
	var exists: bool = FileAccess.file_exists(RUN_LOG_PATH)
	var f: FileAccess
	if exists:
		f = FileAccess.open(RUN_LOG_PATH, FileAccess.READ_WRITE)
		if f != null:
			f.seek_end()
	else:
		f = FileAccess.open(RUN_LOG_PATH, FileAccess.WRITE)
		if f != null:
			f.store_line(header)
	if f == null:
		return
	var minutes: float = float(r.get("elapsed", 0.0)) / 60.0
	var cols: PackedStringArray = PackedStringArray([
		Time.get_datetime_string_from_system(),
		str(stats["runs"]),
		str(int(bool(r.get("won", false)))),
		str(r.get("waves_cleared", 0)),
		str(r.get("level", 0)),
		"%.2f" % minutes,
		str(r.get("chips", 0)),
		str(r.get("kills", 0)),
		str(r.get("scrap_earned", 0)),
		"%.1f" % (float(r.get("scrap_earned", 0)) / maxf(minutes, 0.01)),
		"%.1f" % float(r.get("avg_buy_interval", 0.0)),
		str(r.get("evolution", "")),
		"%.2f" % (float(r.get("evolution_time", -60.0)) / 60.0),
		str(int(bool(r.get("mid_boss", false)))),
		str(int(bool(r.get("region_boss", false)))),
		"\"%s\"" % " ".join(r.get("cards", PackedStringArray())),
		str(r.get("chassis", "basic")),
	])
	f.store_line(",".join(cols))
