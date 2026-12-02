class_name CannonRun
extends Node
## 한 런(약 30분)의 상태와 전투 시뮬레이션을 담당합니다.
## 계산은 바닥 평면의 2D 좌표(px)로 하고, 그리기는 RunView3D가 이 상태를 읽어 3D로 합니다.
## 성능을 위해 몬스터, 탄환, 자원은 노드가 아닌 가벼운 객체 배열로 관리합니다.

signal run_ended(result: Dictionary)
signal exit_requested
## 화면 연출용 사건 (RunView3D/RunVfx3D 가 받아 이펙트를 그림). 보기 전용이라 시뮬레이션 결과에는 영향 없음.
## kind: muzzle, muzzle_heavy, hit, hit_crit, kill, explode / size: 탄·몬스터·폭발 반경(px)
@warning_ignore("unused_signal")
signal vfx(kind: StringName, pos: Vector2, dir: Vector2, size: float, color: Color)

enum Phase { WAVE, REST, BOSS, ENDED }

const STAT_IDS: Array[String] = ["damage", "fire_rate", "range", "max_hp", "regen", "crit"]
const STAT_NAMES: Dictionary = {
	"damage": "공격력", "fire_rate": "연사 속도", "range": "사거리", "max_hp": "내구도",
	"regen": "자동 수리", "crit": "치명타",
}
const CANNON_POS: Vector2 = Vector2(505, 380)
const CANNON_RADIUS: float = 60.0 ## 돌 포대 바깥 벽 반경과 같게 (그림과 판정이 일치해야 적이 포대에 파묻혀 보이지 않음)
const GRID: float = 48.0
const SIM_STEP: float = 1.0 / 60.0
const SPEEDS: Array[float] = [1.0, 1.5, 2.0, 4.0]
const TARGET_MODES: Array[String] = ["가장 가까운 적", "체력이 가장 높은 적"]
const MAX_FLOAT_TEXTS: int = 70
## 보스 등장 컷씬 길이(초, 실제 시간). 보기 전용 연출이라 봇 시뮬레이션(_sim 직접 호출)에는 영향이 없습니다.
const BOSS_INTRO_DURATION: float = 3.0


class Monster:
	var kind: String = ""
	var name: String = ""
	var pos: Vector2
	var hp: float = 1.0
	var max_hp: float = 1.0
	var speed: float = 40.0
	var radius: float = 10.0
	var armor: float = 0.0
	var dps: float = 5.0
	var explode: float = 0.0
	var scrap: float = 1.0 ## 소수면 처치 때 확률로 올림/내림
	var cores: int = 0
	var color: Color = Color.WHITE
	var elite_trait: String = ""
	var boss: String = ""
	var boss_mid: bool = false ## 중간 보스(웨이브 10)인지
	var burn_time: float = 0.0
	var burn_dps: float = 0.0
	var slow_time: float = 0.0
	var slow_amount: float = 0.0
	var frost_hits: int = 0 ## 냉각 코일 5단계: 둔화 중 추가 명중 수
	var frozen_time: float = 0.0 ## 빙결로 멈춘 남은 시간
	var corrode_time: float = 0.0 ## 부식탄: 남은 부식 시간 (받는 피해 증가)
	var summon_timer: float = 6.0
	var split_done: bool = false ## 보스의 체력 50% 변신(분열, 격노)을 이미 했는지
	var flash: float = 0.0
	var dead: bool = false


class Bullet:
	var pos: Vector2
	var vel: Vector2
	var damage: float = 0.0
	var crit: bool = false
	var life: float = 1.0
	var splash: float = 0.0
	var primary: bool = true ## 모듈 효과를 일으키는 본 탄환인지 (파편은 false)
	var radius: float = 4.0
	var pierce: int = 0 ## 더 뚫고 지나갈 수 있는 적 수
	var hits: Array = [] ## 이미 맞힌 적 (관통 중 같은 적을 두 번 맞히지 않게)
	var split_gen: int = 0 ## 분열탄 파편 세대 (0 = 대포 탄, 1 = 파편, 2 = 연쇄 분열 파편)
	var knockback: float = 0.0 ## 맞힌 적을 탄 진행 방향으로 밀어내는 거리(px, 중포탄). 보스는 밀리지 않음
	var burst: bool = false ## 작렬탄 (기본 대포 전용 스킬) 중에 쏜 탄: 명중하면 작은 폭발


class Pickup:
	var pos: Vector2
	var is_core: bool = false
	var amount: int = 1
	var life: float = 15.0
	var pulled: bool = false
	var speed: float = 0.0


class Fx:
	var kind: String = "" ## beam (철갑 저격), rail (레일건). 나머지 연출은 vfx 시그널 → RunVfx3D
	var pos: Vector2
	var to: Vector2
	var radius: float = 0.0
	var life: float = 0.3
	var max_life: float = 0.3
	var color: Color = Color.WHITE


class FloatText:
	var pos: Vector2
	var text: String = ""
	var life: float = 0.6
	var color: Color = Color.WHITE


# --- 설정 ---
var cfg: BalanceConfig
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var seed_value: int = 0

# --- 런 상태 (RunState) ---
var scrap: int = 0
var cores: int = 0
var stat_levels: Dictionary = {}
var level: int = 0
var chassis: ChassisDef
var region: Dictionary = {} ## RegionTable 항목 (지역 이름, 배율, 몬스터 구성, 보스, 배경 색)
var evolution: String = ""
var evolution_def: Dictionary = {}
var weapon: Weapon
var weapon_params: Dictionary = {}
var modules: Dictionary = {} ## id -> 단계
var module_slots: int = 1
var skills: Array[String] = [] ## 첫 칸은 차체의 기본 스킬 (_init_run_state)
var skill_cd: Dictionary = {}
var traits: Dictionary = {} ## id -> 중첩 수
var rerolls: int = 1
var picked_cards: PackedStringArray = PackedStringArray()

var phase: Phase = Phase.WAVE
var wave: int = 1
var phase_time: float = 0.0
var budget_left: float = 0.0
var spawn_rate: float = 0.0
var spawn_accum: float = 0.0
var next_kind: String = ""
var next_elite: bool = false
var next_cost: float = 1.0
var wave_dirs: Array[float] = []
var next_wave_dirs: Array[float] = []
var boss_ref: Monster = null
var mid_boss_killed: bool = false
var region_boss_killed: bool = false
var boss_intro_time: float = 0.0 ## 보스 등장 컷씬 남은 시간 (0 이면 컷씬 아님). 도는 동안 전투가 멈춥니다.
var boss_intro_ref: Monster = null ## 컷씬이 비추는 보스

var cannon_hp: float = 200.0
var aim_angle: float = -PI / 2.0
var target_mode: int = 0
var overdrive_time: float = 0.0
var beam_expand_time: float = 0.0 ## 레이저 기본 스킬 "광선 확장" 남은 시간
var prism_burst_time: float = 0.0 ## 레이저 전용 스킬: 남은 시간 동안 조사 대상 +2
var shell_zone_time: float = 0.0 ## 박격포 기본 스킬 "포화 지대" 남은 시간
var shell_zone_pos: Vector2 = Vector2.ZERO
var shell_zone_accum: float = 0.0
var zone_shells: Array[Dictionary] = [] ## 포화 지대가 떨어뜨리는 포탄 {to, t, max_t}
var aftershock_triple_count: int = 0 ## 여진 5단계(삼중 충격) 발동 수 (모듈 시험용)
# 공용 스킬
var repair_guard_time: float = 0.0 ## 긴급 수리: 받는 피해 -50% 남은 시간
var decoy_time: float = 0.0 ## 미끼 신호기 남은 시간
var decoy_pos: Vector2 = Vector2.ZERO
var salvage_rush_time: float = 0.0 ## 고철 수확: 처치 고철 2배 남은 시간
# 기본 대포 전용 스킬
var burst_rounds_time: float = 0.0 ## 작렬탄 남은 시간
var bullet_storm_time: float = 0.0 ## 탄막 회전 남은 시간
var bullet_storm_accum: float = 0.0
var bullet_storm_angle: float = 0.0
# 레이저 전용 스킬
var sweep_time: float = 0.0 ## 광선 회전 남은 시간
var sweep_angle: float = 0.0 ## 광선 회전의 지금 각도 (화면 표시용)
# 박격포 전용 스킬
var gravity_time: float = 0.0 ## 중력탄: 끌어모으는 남은 시간 (끝나면 폭발)
var gravity_pos: Vector2 = Vector2.ZERO
var lock_on_time: float = 0.0 ## 표적 추적 남은 시간
# 공용 모듈 타이머와 시험용 카운터
var drone_timer: float = 0.0
var static_timer: float = 0.0
var drone_wing_shots: int = 0 ## 궤도 드론 5단계(편대 비행)에서 늘어난 5~7번째 드론 발사 수 (모듈 시험용)
var static_high_pulses: int = 0 ## 방전 방벽 5단계(고압 방전) 방전 수 (모듈 시험용)
var hourglass_rewinds: int = 0 ## 모래시계 5단계(시간 되감기) 발동 수 (모듈 시험용)
var corrode_armor_ignored: int = 0 ## 부식탄 5단계(장갑 용해)로 방어력을 무시한 피해 수 (모듈 시험용)
var overheat_time: float = 0.0
var aiming_skill: int = -1
var pending_barrages: Array[Dictionary] = []

# 카드 선택
var pending_picks: Array[String] = []
var current_offer: Array[Dictionary] = []
var current_offer_mode: String = ""
var offer_version: int = 0

# 진행
var speed_index: int = 0
var elapsed: float = 0.0
var waves_cleared: int = 0
var kills: int = 0
var scrap_earned: int = 0
var purchase_times: Array[float] = []
var evolution_time: float = -1.0
var last_result: Dictionary = {}
var damage_window: Array[float] = [] ## 1초 단위 피해량 (최근 5초)
var damage_bucket: float = 0.0
var bucket_time: float = 0.0
var scrap_window: Array[int] = [] ## 10초 단위 고철 (최근 60초)
var scrap_bucket: int = 0
var scrap_bucket_time: float = 0.0

# 메타 보정
var meta_damage_mult: float = 1.0
var meta_hp_mult: float = 1.0
var meta_scrap_mult: float = 1.0

# 엔티티
var monsters: Array[Monster] = []
var bullets: Array[Bullet] = []
var pickups: Array[Pickup] = []
var fxs: Array[Fx] = []
var float_texts: Array[FloatText] = []
var spawn_queue: Array[Monster] = []
var grid: Dictionary = {}
var _proc_guard: bool = false
var boom_chain_count: int = 0 ## 통계: 대폭발 연쇄가 일어난 횟수
var _boom_depth: int = 0 ## 연쇄 폭발 모듈의 폭발 연쇄 깊이 (0 = 폭발 중 아님)
var _boom_kill_pos: Vector2 = Vector2.ZERO
var _boom_killed: bool = false
var _hit_split_gen: int = 0 ## 지금 피해를 준 탄의 파편 세대 (처치 시 분열 판단용)

var hud: RunHud
var view: RunView3D


func _ready() -> void:
	var loaded: Resource = load("res://data/balance.tres")
	cfg = loaded as BalanceConfig
	if cfg == null:
		cfg = BalanceConfig.new()
	seed_value = randi()
	rng.seed = seed_value
	_init_run_state()
	view = RunView3D.new()
	view.run = self
	add_child(view)
	hud = RunHud.new()
	hud.run = self
	add_child(hud)
	Audio.battle_track = String(region.get("music", "battle"))
	Audio.play_music(Audio.battle_track)
	_start_wave(1)


func _init_run_state() -> void:
	region = RegionTable.find(MetaState.selected_region)
	if not MetaState.is_region_unlocked(String(region["id"])):
		region = RegionTable.REGIONS[0]
	chassis = ChassisDef.find(MetaState.selected_chassis)
	if chassis == null or not MetaState.is_unlocked(chassis.unlock_id):
		chassis = ChassisDef.find("basic")
	if chassis == null:
		chassis = ChassisDef.new()
	_rebuild_weapon()
	skills = [chassis.starting_skill]
	module_slots = cfg.module_slots_start
	for id in STAT_IDS:
		stat_levels[id] = 0
	meta_damage_mult = 1.0 + 0.05 * MetaState.level_of("power")
	meta_hp_mult = 1.0 + 0.08 * MetaState.level_of("armor")
	meta_scrap_mult = 1.0 + 0.05 * MetaState.level_of("collector")
	scrap = 20 * MetaState.level_of("funds")
	rerolls = cfg.base_rerolls + MetaState.level_of("reroll")
	cannon_hp = get_stat("max_hp")
	for s in CardLibrary.SKILL_INFO.keys():
		skill_cd[s] = 0.0
	next_wave_dirs = _roll_dirs(1)


# =====================================================================
# 스탯
# =====================================================================

func trait_count(id: String) -> int:
	return int(traits.get(id, 0))


func module_level(id: String) -> int:
	return int(modules.get(id, 0))


## 스탯 최종값. extra 만큼 강화를 더 샀을 때의 값을 미리 볼 수 있습니다.
func get_stat(id: String, extra: int = 0) -> float:
	var lv: int = int(stat_levels.get(id, 0)) + extra
	match id:
		"damage":
			var v: float = cfg.base_damage * meta_damage_mult * pow(cfg.damage_mult, lv)
			v *= 1.0 + 0.2 * trait_count("trait_heavy") - 0.05 * trait_count("trait_trigger") - 0.05 * trait_count("trait_mortar_fuze")
			return v * chassis.damage_mult * float(evolution_def.get("damage_mult", 1.0))
		"fire_rate":
			var v: float = cfg.base_fire_rate * pow(cfg.fire_rate_mult, lv)
			v *= 1.0 + 0.15 * trait_count("trait_trigger") - 0.1 * trait_count("trait_heavy") - 0.05 * trait_count("trait_mortar_charge")
			v = minf(v, cfg.fire_rate_cap)
			v *= chassis.fire_rate_mult * float(evolution_def.get("fire_rate_mult", 1.0))
			if evolution_def.has("fire_rate_cap"):
				v = minf(v, float(evolution_def["fire_rate_cap"]))
			return v
		"range":
			var v: float = cfg.base_range * pow(cfg.range_mult, lv)
			v *= (1.0 - 0.05 * trait_count("trait_repair")) * chassis.range_mult
			# 광선 확장 (레이저 기본 스킬): 잠시 사거리 +40% (상한을 넘어도 됨)
			v = minf(v, cfg.range_cap) * float(evolution_def.get("range_mult", 1.0))
			return v * (1.4 if beam_expand_time > 0.0 else 1.0)
		"max_hp":
			var v: float = cfg.base_max_hp * meta_hp_mult * chassis.hp_mult * pow(cfg.max_hp_mult, lv)
			return v * (1.0 - 0.1 * trait_count("trait_greed"))
		"regen":
			return cfg.regen_per_level * lv + 0.01 * trait_count("trait_repair")
		"crit":
			return minf(cfg.crit_per_level * lv, cfg.crit_cap)
	return 0.0


func current_fire_rate() -> float:
	var v: float = get_stat("fire_rate")
	if overdrive_time > 0.0:
		v *= 2.0
	return v


func crit_multiplier() -> float:
	return cfg.crit_damage + 0.5 * trait_count("trait_crit_dmg")


func stat_base_cost(id: String) -> float:
	match id:
		"damage": return cfg.cost_damage
		"fire_rate": return cfg.cost_fire_rate
		"range": return cfg.cost_range
		"max_hp": return cfg.cost_max_hp
		"regen": return cfg.cost_regen
		"crit": return cfg.cost_crit
	return 10.0


func stat_cost(id: String) -> int:
	return int(round(stat_base_cost(id) * pow(cfg.cost_growth, int(stat_levels[id]))))


func stat_maxed(id: String) -> bool:
	var lv: int = int(stat_levels[id])
	match id:
		"fire_rate":
			return cfg.base_fire_rate * pow(cfg.fire_rate_mult, lv) >= cfg.fire_rate_cap
		"range":
			return cfg.base_range * pow(cfg.range_mult, lv) >= cfg.range_cap
		"crit":
			return cfg.crit_per_level * lv >= cfg.crit_cap
	return false


func format_stat(id: String, v: float) -> String:
	match id:
		"damage": return "%.1f" % v
		"fire_rate": return "%.2f/s" % v
		"range": return "%d" % int(v)
		"max_hp": return "%d" % int(v)
		"regen": return "%.1f%%/s" % (v * 100.0)
		"crit": return "%d%%" % int(round(v * 100.0))
	return str(v)


func cheapest_cost() -> int:
	var best: int = 1 << 30
	for id in STAT_IDS:
		if not stat_maxed(id):
			best = mini(best, stat_cost(id))
	return best


func buy_stat(id: String) -> bool:
	if phase == Phase.ENDED or not current_offer.is_empty():
		return false
	if stat_maxed(id):
		return false
	var cost: int = stat_cost(id)
	if scrap < cost:
		Audio.play("deny")
		return false
	var old_max: float = get_stat("max_hp")
	scrap -= cost
	stat_levels[id] = int(stat_levels[id]) + 1
	purchase_times.append(elapsed)
	if id == "max_hp":
		cannon_hp += get_stat("max_hp") - old_max
	_gain_level()
	return true


func _gain_level() -> void:
	level += 1
	EventBus.level_up.emit(level)
	module_slots = cfg.module_slots_start
	for l in cfg.module_slot_levels:
		if level >= l:
			module_slots += 1
	if level == cfg.evolution_level and evolution == "":
		pending_picks.append("evolution")
	elif cfg.card_every_levels > 0 and level % cfg.card_every_levels == 0:
		pending_picks.append("normal")
	_open_next_offer()


func levels_to_next_card() -> int:
	var n: int = cfg.card_every_levels - (level % cfg.card_every_levels)
	if evolution == "" and level < cfg.evolution_level:
		n = mini(n, cfg.evolution_level - level)
	return n


# =====================================================================
# 카드
# =====================================================================

func _open_next_offer() -> void:
	if not current_offer.is_empty() or pending_picks.is_empty() or phase == Phase.ENDED:
		return
	current_offer_mode = pending_picks[0]
	current_offer = _roll_offer(current_offer_mode)
	if current_offer.is_empty():
		pending_picks.pop_front()
		_open_next_offer()
		return
	offer_version += 1
	Audio.play("level_up")


## 지금 대포의 무기 태그 (차체 태그 + 진화 카드 태그)
func weapon_tags() -> PackedStringArray:
	var t: PackedStringArray = chassis.tags.duplicate()
	for x in evolution_def.get("tags", []):
		if not t.has(String(x)):
			t.append(String(x))
	return t


func _card_available(c: Dictionary, mode: String) -> bool:
	var kind: String = c["kind"]
	if not MetaState.is_unlocked(String(c["requires"])):
		return false
	# 전용 카드는 그 대포일 때만, 필요한 무기 태그가 없으면 나오지 않음
	var card_owner: String = CardLibrary.owner_of(c)
	if card_owner != "" and card_owner != chassis.id:
		return false
	var tags: PackedStringArray = weapon_tags()
	for need in c.get("needs_tags", []):
		if not tags.has(String(need)):
			return false
	if mode == "evolution":
		return kind == "evolution" and chassis.evolution_ids.has(String(c["id"]))
	if kind == "evolution":
		return false
	if mode == "module" and kind != "module":
		return false
	var id: String = c["id"]
	match kind:
		"module":
			var lv: int = module_level(id)
			if lv > 0:
				return lv < CardLibrary.MAX_MODULE_LEVEL
			return modules.size() < module_slots
		"skill":
			var sid: String = id.trim_prefix("skill_")
			return not skills.has(sid) and skills.size() < 3
		"trait":
			return trait_count(id) < CardLibrary.MAX_TRAIT_STACK
	return true


func _roll_offer(mode: String) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for c in CardLibrary.CARDS:
		if _card_available(c, mode):
			pool.append(c)
	var result: Array[Dictionary] = []
	while result.size() < 3 and not pool.is_empty():
		# 전용 카드가 남아 있으면 EXCLUSIVE_SHARE 확률로 전용 묶음에서, 아니면 공용 묶음에서 뽑습니다 (진화 화면은 해당 없음)
		var excl: Array[int] = []
		var common: Array[int] = []
		for i in pool.size():
			if CardLibrary.owner_of(pool[i]) != "":
				excl.append(i)
			else:
				common.append(i)
		var group: Array[int] = common
		if not excl.is_empty() and (common.is_empty() or (mode != "evolution" and rng.randf() < CardLibrary.EXCLUSIVE_SHARE)):
			group = excl
		var total: float = 0.0
		for i in group:
			total += float(pool[i]["weight"])
		var r: float = rng.randf() * total
		var idx: int = group[group.size() - 1]
		for i in group:
			r -= float(pool[i]["weight"])
			if r <= 0.0:
				idx = i
				break
		result.append(pool[idx])
		pool.remove_at(idx)
	return result


## 모듈이 최대 단계(증폭 효과 켜짐)인지
func module_maxed(id: String) -> bool:
	return module_level(id) >= CardLibrary.MAX_MODULE_LEVEL


func card_level_text(c: Dictionary) -> String:
	var id: String = c["id"]
	match String(c["kind"]):
		"module":
			var lv: int = module_level(id)
			if lv + 1 == CardLibrary.MAX_MODULE_LEVEL and c.has("max_bonus"):
				return "단계 %d → %d · 증폭! %s" % [lv, lv + 1, String(c["max_bonus"])]
			return "새 모듈" if lv == 0 else "단계 %d → %d" % [lv, lv + 1]
		"trait":
			var n: int = trait_count(id)
			return "" if n == 0 else "보유 %d" % n
	return ""


func pick_card(index: int) -> void:
	if index < 0 or index >= current_offer.size():
		return
	var c: Dictionary = current_offer[index]
	_apply_card(c)
	picked_cards.append(String(c["id"]))
	EventBus.card_picked.emit(String(c["id"]))
	current_offer = []
	pending_picks.pop_front()
	_open_next_offer()


func reroll_offer() -> void:
	if rerolls <= 0 or current_offer.is_empty():
		return
	rerolls -= 1
	Audio.play("reroll")
	current_offer = _roll_offer(current_offer_mode)
	offer_version += 1


func _apply_card(c: Dictionary) -> void:
	var id: String = c["id"]
	match String(c["kind"]):
		"evolution":
			evolution = id
			evolution_def = c
			evolution_time = elapsed
			_rebuild_weapon()
		"module":
			modules[id] = module_level(id) + 1
			if module_level(id) == CardLibrary.MAX_MODULE_LEVEL:
				_add_float(CANNON_POS + Vector2(0, -90), "%s 증폭!" % c["name"], Color(1.0, 0.85, 0.3))
				Audio.play("evolve", 1.2)
		"skill":
			skills.append(id.trim_prefix("skill_"))
		"trait":
			traits[id] = trait_count(id) + 1
			cannon_hp = minf(cannon_hp, get_stat("max_hp"))


## 휴식 시간 모듈 상점: 코어로 모듈 카드 1장 뽑기
func buy_module_card() -> bool:
	if phase != Phase.REST or cores < cfg.module_shop_core_cost or not current_offer.is_empty():
		return false
	var test: Array[Dictionary] = _roll_offer("module")
	if test.is_empty():
		return false
	cores -= cfg.module_shop_core_cost
	pending_picks.push_front("module")
	_open_next_offer()
	return true


# =====================================================================
# 웨이브
# =====================================================================

func _roll_dirs(for_wave: int) -> Array[float]:
	var count: int = clampi(1 + int(float(for_wave - 1) / 7.0), 1, 3)
	var dirs: Array[float] = []
	var base: float = rng.randf() * TAU
	for i in count:
		dirs.append(base + TAU * float(i) / float(count) + rng.randf_range(-0.5, 0.5))
	return dirs


func _start_wave(w: int) -> void:
	wave = w
	phase = Phase.WAVE
	phase_time = 0.0
	wave_dirs = next_wave_dirs
	var total: float = cfg.budget_base * pow(cfg.budget_growth, w - 1) * region_mult() * horde_mult(w)
	budget_left = total
	spawn_rate = total / cfg.spawn_window
	spawn_accum = 0.0
	_choose_next_spawn()
	# 긴장 곡선: 웨이브 5, 15 엘리트 무리
	# 무리는 이번 웨이브에 처음 나오는 종류를 빼고 고릅니다 (처음 보는 적이 엘리트로 몰려오면 넘을 수 없는 벽이 됨).
	if w == 5 or w == 15:
		for i in (3 if w == 5 else 6):
			_spawn_monster(_random_kind_for_wave(w - 1), true, _spawn_point())
	EventBus.wave_started.emit(w)


## max_wave: 이 웨이브까지 등장한 종류에서만 고릅니다 (-1 이면 현재 웨이브).
## 지역 난이도 배율 (balance 의 region_mult × 지역 표의 mult)
func region_mult() -> float:
	return cfg.region_mult * float(region.get("mult", 1.0))


## 폭발·스킬·연쇄 같은 범위 값(px)에 들판 크기 배율을 곱합니다.
func area(r: float) -> float:
	return r * cfg.area_mult


## 웨이브별 무리 배수 (웨이브 1 horde_count_start → 마지막 웨이브 horde_count_mult)
func horde_mult(w: int = -1) -> float:
	var ww: int = wave if w < 0 else w
	var t: float = clampf(float(ww - 1) / float(maxi(1, cfg.wave_count - 1)), 0.0, 1.0)
	return lerpf(cfg.horde_count_start, cfg.horde_count_mult, t)


func _random_kind_for_wave(max_wave: int = -1) -> String:
	var limit: int = wave if max_wave < 0 else max_wave
	var total: float = 0.0
	for k in MonsterTable.DEFS.keys():
		if RegionTable.first_wave(region, k) <= limit:
			total += RegionTable.weight(region, k)
	var r: float = rng.randf() * total
	for k in MonsterTable.DEFS.keys():
		if RegionTable.first_wave(region, k) <= limit:
			r -= RegionTable.weight(region, k)
			if r <= 0.0:
				return String(k)
	return "slime"


func _choose_next_spawn() -> void:
	next_kind = _random_kind_for_wave()
	next_elite = wave >= cfg.elite_first_wave and rng.randf() < 0.04 / horde_mult()
	if next_elite:
		next_cost = cfg.elite_cost
	else:
		next_cost = float(MonsterTable.DEFS[next_kind]["cost"])


func _spawn_point() -> Vector2:
	var base_a: float = 0.0
	if not wave_dirs.is_empty():
		base_a = wave_dirs[rng.randi() % wave_dirs.size()]
	# 퍼짐은 각도가 아니라 폭(약 500px)으로 유지합니다. 들판이 넓어져도 적이 한 줄기로 몰려와야 관통 사격이 통합니다.
	var spread: float = 0.35 * clampf(720.0 / cfg.spawn_distance, 0.1, 1.0)
	var a: float = base_a + rng.randf_range(-spread, spread)
	return CANNON_POS + Vector2.from_angle(a) * cfg.spawn_distance


func _wave_hp_mult() -> float:
	return pow(cfg.hp_growth, wave - 1) * region_mult()


func _spawn_monster(kind: String, elite: bool, pos: Vector2) -> Monster:
	var d: Dictionary = MonsterTable.DEFS[kind]
	var m: Monster = Monster.new()
	m.kind = kind
	m.name = String(d["name"])
	m.pos = pos
	m.max_hp = float(d["hp"]) * _wave_hp_mult()
	m.speed = float(d["speed"]) * rng.randf_range(0.9, 1.1) * cfg.monster_speed_mult
	m.radius = float(d["radius"]) * cfg.monster_size_mult
	m.armor = float(d["armor"])
	m.dps = float(d["dps"])
	m.explode = float(d["explode"])
	m.scrap = float(d["scrap"])
	m.color = d["color"]
	if not elite:
		m.max_hp *= cfg.horde_hp_mult
		m.armor *= sqrt(cfg.horde_hp_mult) # 장갑도 체력과 함께 낮춰야 작은 갑각충 무리가 벽이 되지 않습니다
		m.dps *= cfg.horde_dps_mult
		m.explode *= cfg.horde_dps_mult
		# 무리가 커져도 웨이브당 고철 총량이 개체 수만큼 불어나지 않게 나눕니다 (후반 강화 속도 폭주 방지)
		m.scrap *= cfg.horde_scrap_mult * cfg.horde_count_start / horde_mult()
	else:
		m.max_hp *= float(d.get("elite_hp_mult", cfg.elite_hp_mult))
		m.scrap = round(m.scrap * cfg.elite_scrap_mult)
		m.cores = 1
		m.radius *= 1.6
		m.explode *= 3.0
		m.elite_trait = MonsterTable.ELITE_TRAITS[rng.randi() % MonsterTable.ELITE_TRAITS.size()]
		match m.elite_trait:
			"fast": m.speed *= 1.5
			"rage": m.dps *= 2.0
	m.hp = m.max_hp
	spawn_queue.append(m)
	return m


func _spawn_boss(id: String, mid: bool = false) -> void:
	var d: Dictionary = MonsterTable.BOSSES[id]
	var m: Monster = Monster.new()
	m.kind = "boss"
	m.boss = id
	m.name = String(d["name"])
	m.pos = _spawn_point()
	m.boss_mid = mid
	m.max_hp = (cfg.mid_boss_hp if mid else cfg.region_boss_hp) * region_mult()
	m.hp = m.max_hp
	m.speed = float(d["speed"]) * cfg.monster_speed_mult
	m.radius = float(d["radius"])
	m.armor = float(d["armor"])
	m.dps = float(d["dps"])
	m.scrap = float(d["scrap"])
	m.cores = int(d["cores"])
	m.color = d["color"]
	spawn_queue.append(m)
	boss_ref = m
	Audio.play("boss_appear")
	Audio.play_music(String(region.get("boss_music", "boss")))
	boss_intro_ref = m
	boss_intro_time = BOSS_INTRO_DURATION
	aiming_skill = -1


func is_boss_intro() -> bool:
	return boss_intro_time > 0.0 and boss_intro_ref != null


## 컷씬이 시작된 뒤 흐른 시간 (0 ~ BOSS_INTRO_DURATION)
func boss_intro_elapsed() -> float:
	return BOSS_INTRO_DURATION - boss_intro_time


func skip_boss_intro() -> void:
	boss_intro_time = 0.0


func _update_phase(dt: float) -> void:
	phase_time += dt
	match phase:
		Phase.WAVE:
			if budget_left > 0.0:
				spawn_accum += spawn_rate * dt
				while spawn_accum >= next_cost and budget_left > 0.0 and monsters.size() + spawn_queue.size() < cfg.max_monsters:
					spawn_accum -= next_cost
					budget_left -= next_cost
					_spawn_monster(next_kind, next_elite, _spawn_point())
					_choose_next_spawn()
			if phase_time >= cfg.wave_duration:
				_on_wave_cleared()
		Phase.REST:
			if phase_time >= cfg.rest_duration:
				_start_wave(wave + 1)
		Phase.BOSS:
			if boss_ref != null and boss_ref.dead:
				_on_boss_killed(boss_ref)


func _on_wave_cleared() -> void:
	waves_cleared = wave
	var bonus: int = int(round(cfg.wave_clear_bonus_per_wave * wave * meta_scrap_mult))
	_add_scrap(bonus)
	_add_float(CANNON_POS + Vector2(0, -50), "웨이브 보너스 +%d" % bonus, Color(1, 0.9, 0.4))
	EventBus.wave_cleared.emit(wave)
	if wave == cfg.mid_boss_wave:
		phase = Phase.BOSS
		phase_time = 0.0
		_spawn_boss(String(region["mid_boss"]), true)
	elif wave >= cfg.wave_count:
		phase = Phase.BOSS
		phase_time = 0.0
		_spawn_boss(String(region["region_boss"]), false)
	else:
		_enter_rest()


func _enter_rest() -> void:
	phase = Phase.REST
	phase_time = 0.0
	next_wave_dirs = _roll_dirs(wave + 1)


func _on_boss_killed(m: Monster) -> void:
	boss_ref = null
	EventBus.boss_defeated.emit(m.boss)
	if m.boss_mid:
		mid_boss_killed = true
		_enter_rest()
	else:
		region_boss_killed = true
		end_run(true)


func skip_wave() -> void:
	if phase == Phase.WAVE:
		phase_time = cfg.wave_duration
		budget_left = 0.0
	elif phase == Phase.REST:
		phase_time = cfg.rest_duration


# =====================================================================
# 메인 루프
# =====================================================================

func _process(delta: float) -> void:
	# 보스 등장 컷씬: 실제 시간으로 흐르고 (배속 무시) 그동안 전투는 멈춥니다
	if boss_intro_time > 0.0:
		boss_intro_time = maxf(0.0, boss_intro_time - delta)
		return
	if phase != Phase.ENDED and current_offer.is_empty():
		var total: float = delta * SPEEDS[speed_index]
		var steps: int = maxi(1, int(ceil(total / SIM_STEP)))
		var dt: float = total / steps
		for i in steps:
			_sim(dt)
			if phase == Phase.ENDED or not current_offer.is_empty() or boss_intro_time > 0.0:
				break


func _sim(dt: float) -> void:
	elapsed += dt
	_update_phase(dt)
	_update_skills(dt)
	_update_monsters(dt)
	_flush_spawns()
	_build_grid()
	_separate()
	_update_cannon(dt)
	_update_bullets(dt)
	_update_barrages(dt)
	_update_pickups(dt)
	_update_fx(dt)
	_flush_spawns()
	_cleanup()
	# 정리로 배열 순서가 바뀌었으니 격자도 다시 만듭니다. 다음 스텝 앞부분(화상 피해로 죽은 적의 폭발 등)이
	# 낡은 격자를 읽어 엉뚱한 적이나 범위 밖 인덱스를 잡던 문제를 막습니다.
	_build_grid()
	_update_metrics(dt)
	var regen_mult: float = 3.0 if phase == Phase.REST else 1.0
	var max_hp: float = get_stat("max_hp")
	cannon_hp = minf(max_hp, cannon_hp + max_hp * get_stat("regen") * regen_mult * dt)
	if cannon_hp <= 0.0:
		cannon_hp = 0.0
		end_run(false)


func _flush_spawns() -> void:
	if spawn_queue.is_empty():
		return
	monsters.append_array(spawn_queue)
	spawn_queue.clear()


func _update_monsters(dt: float) -> void:
	for m in monsters:
		if m.dead:
			continue
		m.flash = maxf(0.0, m.flash - dt)
		if m.burn_time > 0.0:
			m.burn_time -= dt
			_damage(m, m.burn_dps * dt, false, true, false)
			if m.dead:
				continue
		if m.slow_time > 0.0:
			m.slow_time -= dt
		if m.corrode_time > 0.0:
			m.corrode_time -= dt
		if m.frozen_time > 0.0:
			m.frozen_time -= dt
			continue # 빙결 (냉각 코일 5단계): 움직이지도 대포를 공격하지도 못함
		if m.elite_trait == "regen":
			m.hp = minf(m.max_hp, m.hp + m.max_hp * 0.02 * dt)
		if m.boss == "carapace_queen":
			m.summon_timer -= dt
			if m.summon_timer <= 0.0:
				m.summon_timer = 8.0
				var n_sum: int = int(round(3.0 * maxf(1.0, horde_mult() * 0.5)))
				for i in n_sum:
					_spawn_monster("beetle", false, m.pos + Vector2.from_angle(rng.randf() * TAU) * (m.radius + 20.0))
		elif m.boss == "sand_worm":
			# 모래 군주: 7초마다 모래 속에서 전갈 무리를 불러냄
			m.summon_timer -= dt
			if m.summon_timer <= 0.0:
				m.summon_timer = 7.0
				var n_sc: int = int(round(4.0 * maxf(1.0, horde_mult() * 0.5)))
				for i in n_sc:
					_spawn_monster("scorpion", false, m.pos + Vector2.from_angle(rng.randf() * TAU) * (m.radius + 25.0))
		elif m.boss == "yeti":
			# 예티: 8초마다 포효해 얼음 늑대 무리를 부름
			m.summon_timer -= dt
			if m.summon_timer <= 0.0:
				m.summon_timer = 8.0
				var n_wf: int = int(round(3.0 * maxf(1.0, horde_mult() * 0.5)))
				for i in n_wf:
					_spawn_monster("ice_wolf", false, m.pos + Vector2.from_angle(rng.randf() * TAU) * (m.radius + 25.0))
		# 미끼 신호기: 미끼 반경 안의 일반 적은 대포 대신 미끼로 가서 머묾 (공격하지 않음)
		if _lured(m):
			var to_d: Vector2 = decoy_pos - m.pos
			var dd: float = to_d.length()
			var stop: float = m.radius + 12.0
			if dd > stop:
				var spd_d: float = m.speed * (1.0 - (m.slow_amount if m.slow_time > 0.0 else 0.0))
				m.pos += to_d / dd * minf(spd_d * dt, dd - stop)
			continue
		var to_c: Vector2 = CANNON_POS - m.pos
		var dist: float = to_c.length()
		var reach: float = CANNON_RADIUS + m.radius
		if dist > reach:
			var spd: float = m.speed * (1.0 - (m.slow_amount if m.slow_time > 0.0 else 0.0))
			if m.boss == "" and m.elite_trait == "rage" and m.hp < m.max_hp * 0.5:
				spd *= 1.3
			m.pos += to_c / dist * minf(spd * dt, dist - reach)
		else:
			if m.explode > 0.0:
				_hurt_cannon(m.explode)
				Audio.play("cannon_hurt")
				vfx.emit(&"explode", m.pos, Vector2.ZERO, area(40.0), m.color)
				m.dead = true # 자폭은 드롭 없음
			else:
				_hurt_cannon(m.dps * dt)


## 대포가 받는 피해 (긴급 수리 중에는 절반)
func _hurt_cannon(amount: float) -> void:
	cannon_hp -= amount * (0.5 if repair_guard_time > 0.0 else 1.0)


## 미끼 신호기에 끌려가는 적인지 (보스 제외)
func _lured(m: Monster) -> bool:
	return decoy_time > 0.0 and m.boss == "" and m.pos.distance_to(decoy_pos) <= area(DECOY_RADIUS)


## 적이 지금 걸어가는 곳 (예측 조준용): 보통은 대포, 미끼에 끌리면 미끼
func move_goal(m: Monster) -> Vector2:
	return decoy_pos if _lured(m) else CANNON_POS


func _build_grid() -> void:
	grid.clear()
	for i in monsters.size():
		var m: Monster = monsters[i]
		if m.dead:
			continue
		var key: Vector2i = Vector2i(floori(m.pos.x / GRID), floori(m.pos.y / GRID))
		if grid.has(key):
			(grid[key] as Array).append(i)
		else:
			grid[key] = [i]


## pos 반경 안에 있을 수 있는 몬스터 인덱스 (대략적인 후보, 정확한 거리 검사는 호출 쪽에서)
func _query(pos: Vector2, radius: float) -> Array[int]:
	var out: Array[int] = []
	var r: float = radius + 50.0 # 보스 반경 여유
	var x0: int = floori((pos.x - r) / GRID)
	var x1: int = floori((pos.x + r) / GRID)
	var y0: int = floori((pos.y - r) / GRID)
	var y1: int = floori((pos.y + r) / GRID)
	for gx in range(x0, x1 + 1):
		for gy in range(y0, y1 + 1):
			var key: Vector2i = Vector2i(gx, gy)
			if grid.has(key):
				for idx in grid[key]:
					out.append(int(idx))
	return out


func _separate() -> void:
	_separate_pairs()
	# 뒤에서 미는 무리 때문에 앞줄이 대포 안으로 밀려 들어가지 않게, 대포 판정 원 밖으로 되돌립니다.
	for m in monsters:
		if m.dead:
			continue
		var diff: Vector2 = m.pos - CANNON_POS
		var reach: float = CANNON_RADIUS + m.radius
		var d2: float = diff.length_squared()
		if d2 < reach * reach:
			var d: float = sqrt(d2)
			m.pos = CANNON_POS + (diff / d if d > 0.001 else Vector2.RIGHT) * reach


func _separate_pairs() -> void:
	for cell in grid.values():
		var arr: Array = cell
		for a in arr.size():
			var ma: Monster = monsters[int(arr[a])]
			for b in range(a + 1, arr.size()):
				var mb: Monster = monsters[int(arr[b])]
				var diff: Vector2 = mb.pos - ma.pos
				var min_d: float = ma.radius + mb.radius
				var d2: float = diff.length_squared()
				if d2 < min_d * min_d and d2 > 0.0001:
					var d: float = sqrt(d2)
					var push: Vector2 = diff / d * (min_d - d) * 0.5
					if ma.boss == "":
						ma.pos -= push
					if mb.boss == "":
						mb.pos += push


# =====================================================================
# 대포와 탄환
# =====================================================================

func _find_target(rng_px: float) -> Monster:
	var best: Monster = null
	var best_score: float = INF
	for idx in _query(CANNON_POS, rng_px):
		var m: Monster = monsters[idx]
		if m.dead:
			continue
		var d: float = m.pos.distance_to(CANNON_POS) - m.radius
		if d > rng_px:
			continue
		var score: float = d if target_mode == 0 else -m.hp
		if score < best_score:
			best_score = score
			best = m
	return best


## 사거리 안에서 조준 우선순위 순으로 최대 count 기
func _find_targets(rng_px: float, count: int) -> Array[Monster]:
	var cands: Array[Monster] = []
	for idx in _query(CANNON_POS, rng_px):
		var m: Monster = monsters[idx]
		if not m.dead and m.pos.distance_to(CANNON_POS) - m.radius <= rng_px:
			cands.append(m)
	if target_mode == 0:
		cands.sort_custom(func(a: Monster, b: Monster) -> bool: return a.pos.distance_squared_to(CANNON_POS) < b.pos.distance_squared_to(CANNON_POS))
	else:
		cands.sort_custom(func(a: Monster, b: Monster) -> bool: return a.hp > b.hp)
	if cands.size() > count:
		cands.resize(count)
	return cands


## 차체 기본 무기 수치에 진화의 params를 덮어써 무기를 다시 만듭니다.
func _rebuild_weapon() -> void:
	weapon_params = chassis.weapon_params.duplicate()
	var over: Dictionary = evolution_def.get("params", {})
	for k in over.keys():
		weapon_params[k] = over[k]
	Audio.set_loop("laser_loop", false) # 레이저에서 다른 방식(레일건)으로 바뀌면 조사음이 남지 않게
	weapon = Weapon.create(String(weapon_params.get("weapon", "projectile")), self)


func cannon_color() -> Color:
	return evolution_def.get("color", chassis.body_color)


func _update_cannon(dt: float) -> void:
	weapon.update(dt)


func _roll_damage() -> Array:
	var dmg: float = get_stat("damage")
	var crit: bool = rng.randf() < get_stat("crit")
	if crit:
		dmg *= crit_multiplier()
	return [dmg, crit]


## 선분 위의 모든 적에게 피해 (beam 무기, 관통 레이저)
func _line_damage(from: Vector2, to: Vector2, dmg: float, crit: bool, show: bool, on_hit: bool, width: float = -1.0) -> void:
	var mid: Vector2 = (from + to) * 0.5
	for idx in _query(mid, from.distance_to(to) * 0.5 + 10.0):
		var m: Monster = monsters[idx]
		if m.dead:
			continue
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(m.pos, from, to)
		# 광선 확장 중에는 굵어진 광선만큼 옆의 적도 맞음
		var half_w: float = area(22.0) if beam_expand_time > 0.0 else 6.0
		if width > 0.0:
			half_w = width
		if closest.distance_to(m.pos) <= m.radius + half_w:
			_damage(m, dmg, crit, true, show)
			if on_hit:
				_apply_on_hit(m, dmg)


## 탄환은 이번 스텝에 지나간 선분 전체로 판정합니다 (빠른 탄이 가까운 적을 건너뛰지 않게).
## 맞은 적은 선분 위 가까운 순서로 처리해 관통 수를 정확히 씁니다.
func _update_bullets(dt: float) -> void:
	for b in bullets:
		if b.life <= 0.0:
			continue
		var from: Vector2 = b.pos
		b.pos += b.vel * dt
		b.life -= dt
		var seg: Vector2 = b.pos - from
		var seg_len2: float = maxf(seg.length_squared(), 0.0001)
		var hits: Array = [] # [t, monster]
		for idx in _query((from + b.pos) * 0.5, sqrt(seg_len2) * 0.5 + b.radius):
			var m: Monster = monsters[idx]
			if m.dead or b.hits.has(m):
				continue
			var t: float = clampf((m.pos - from).dot(seg) / seg_len2, 0.0, 1.0)
			var closest: Vector2 = from + seg * t
			var rr: float = m.radius + b.radius
			if closest.distance_squared_to(m.pos) <= rr * rr:
				hits.append([t, m])
		if hits.is_empty():
			continue
		hits.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
		for h in hits:
			var m: Monster = h[1]
			if m.dead:
				continue
			var at_pos: Vector2 = from + seg * float(h[0])
			_hit_split_gen = b.split_gen
			if b.splash > 0.0:
				_explode(at_pos, b.splash, b.damage, b.crit, b.primary)
			else:
				vfx.emit(&"hit_crit" if b.crit else &"hit", at_pos, b.vel.normalized(), b.radius, Color.WHITE)
				_damage(m, b.damage, b.crit, true, true)
				if b.primary:
					_apply_on_hit(m, b.damage)
				if b.burst:
					_explode(at_pos, area(40.0), b.damage * 0.6, false, false)
				if b.knockback > 0.0 and not m.dead and m.boss == "":
					m.pos += b.vel.normalized() * b.knockback
				if b.pierce > 0:
					b.pierce -= 1
					b.hits.append(m)
					continue
			b.pos = at_pos
			b.life = 0.0
			break
		_hit_split_gen = 0


## fx_kind: 3D 이펙트 종류. 연쇄 폭발 모듈은 &"explode_chain" (화면 흔들림을 약하게), 과부하 방출 &"discharge",
## 중력탄 &"gravity_boom", 여진 &"aftershock" (보기만 다르고 피해는 같음)
func _explode(pos: Vector2, radius: float, dmg: float, crit: bool, primary: bool, fx_kind: StringName = &"explode") -> void:
	Audio.play("explosion", 1.0, -4.0 if radius < 80.0 else 0.0)
	vfx.emit(fx_kind, pos, Vector2.ZERO, radius, Color.WHITE)
	for idx in _query(pos, radius):
		var m: Monster = monsters[idx]
		if m.dead:
			continue
		if m.pos.distance_to(pos) <= radius + m.radius:
			_damage(m, dmg, crit, true, true)
			if primary:
				_apply_on_hit(m, dmg)


func _apply_on_hit(m: Monster, dmg: float) -> void:
	if module_level("mod_corrode") > 0 and not m.dead:
		m.corrode_time = 4.0
	var fire: int = module_level("mod_fire")
	if fire > 0 and not m.dead:
		m.burn_time = 3.0
		m.burn_dps = maxf(m.burn_dps, get_stat("damage") * 0.2 * fire)
	var frost: int = module_level("mod_frost")
	if frost > 0 and not m.dead:
		# 빙결 (5단계): 이미 둔화된 적을 3번 더 맞히면 1초간 얼어붙음 (보스 제외)
		if frost >= CardLibrary.MAX_MODULE_LEVEL and m.slow_time > 0.0 and m.boss == "" and m.frozen_time <= 0.0:
			m.frost_hits += 1
			if m.frost_hits >= 3:
				m.frost_hits = 0
				m.frozen_time = 1.0
				vfx.emit(&"freeze", m.pos, Vector2.ZERO, m.radius, Color.WHITE)
		m.slow_time = 2.0
		m.slow_amount = 0.3 + 0.05 * (frost - 1)
	var chain: int = module_level("mod_chain")
	if chain > 0:
		var hits: int = 2 + int(float(chain - 1) / 2.0)
		# 번개 폭풍 (5단계): 10% 확률로 반경 안의 모든 적에게 튐
		if chain >= CardLibrary.MAX_MODULE_LEVEL and rng.randf() < 0.1:
			hits = 1 << 20
		var chain_dmg: float = dmg * (0.4 + 0.1 * chain)
		var from: Vector2 = m.pos
		for idx in _query(from, area(120.0)):
			if hits <= 0:
				break
			var o: Monster = monsters[idx]
			if o == m or o.dead or o.pos.distance_to(from) > area(120.0):
				continue
			vfx.emit(&"zap", from, o.pos, 0.0, Color(0.7, 0.8, 1.0))
			_damage(o, chain_dmg, false, true, true)
			hits -= 1


## proc: 처치 시 특성/분열탄 발동 여부, show: 피해 숫자 표시 여부
func _damage(m: Monster, amount: float, crit: bool, proc: bool, show: bool) -> void:
	if m.dead or amount <= 0.0:
		return
	var armor: float = m.armor
	var corrode: int = module_level("mod_corrode")
	if corrode > 0 and m.corrode_time > 0.0:
		# 부식탄: 받는 피해 +20% + 단계당 5%p. 장갑 용해 (5단계): 방어력 무시
		amount *= 1.2 + 0.05 * corrode
		if corrode >= CardLibrary.MAX_MODULE_LEVEL and armor > 0.0:
			armor = 0.0
			corrode_armor_ignored += 1
	var dealt: float = maxf(amount - armor, amount * 0.2)
	m.hp -= dealt
	m.flash = 0.06
	damage_bucket += dealt
	Audio.play("crit" if crit else "hit")
	if show:
		_add_float(m.pos + Vector2(rng.randf_range(-8, 8), -m.radius), str(int(round(dealt))), Color(1, 0.85, 0.3) if crit else Color(1, 1, 1, 0.85))
	if m.boss == "slime_king" and not m.split_done and m.hp < m.max_hp * 0.5:
		m.split_done = true
		var n_split: int = int(round(10.0 * maxf(1.0, horde_mult() * 0.5)))
		for i in n_split:
			_spawn_monster("slime", false, m.pos + Vector2.from_angle(TAU * i / float(n_split)) * (m.radius + 15.0 + 8.0 * float(i % 3)))
	if m.boss == "giant_scorpion" and not m.split_done and m.hp < m.max_hp * 0.5:
		# 붉은 전갈: 체력 절반에서 격노해 빨라지고 집게가 세짐
		m.split_done = true
		m.speed *= 1.6
		m.dps *= 1.3
		_add_float(m.pos + Vector2(0, -m.radius - 10.0), "격노!", Color(1, 0.4, 0.3))
	if m.boss == "big_snowman" and not m.split_done and m.hp < m.max_hp * 0.5:
		# 거대 눈사람: 체력 절반에서 몸이 부서지며 눈덩이 무리가 쏟아짐
		m.split_done = true
		var n_sn: int = int(round(8.0 * maxf(1.0, horde_mult() * 0.5)))
		for i in n_sn:
			_spawn_monster("snowling", false, m.pos + Vector2.from_angle(TAU * i / float(n_sn)) * (m.radius + 15.0 + 8.0 * float(i % 3)))
	if m.hp <= 0.0:
		_kill(m, proc)


func _kill(m: Monster, proc: bool) -> void:
	m.dead = true
	kills += 1
	EventBus.monster_died.emit(m.kind, m.pos)
	vfx.emit(&"kill", m.pos, Vector2.ZERO, m.radius, m.color)
	# 드롭
	var scrap_mult: float = meta_scrap_mult * (1.0 + 0.15 * trait_count("trait_greed") + 0.05 * trait_count("trait_salvage"))
	var amount_f: float = m.scrap * scrap_mult * (2.0 if salvage_rush_time > 0.0 else 1.0) # 고철 수확 (공용 스킬)
	var amount: int = int(amount_f)
	if rng.randf() < amount_f - amount:
		amount += 1
	if amount > 0:
		_drop(m.pos, false, amount)
	var core_n: int = m.cores
	var core_chance: float = cfg.core_drop_chance * (2.0 if trait_count("trait_salvage") > 0 else 1.0)
	if m.elite_trait == "":
		core_chance /= horde_mult()
	if core_n == 0 and m.boss == "" and rng.randf() < core_chance:
		core_n = 1
	for i in core_n:
		_drop(m.pos + Vector2(rng.randf_range(-12, 12), rng.randf_range(-12, 12)), true, 1)
	if _boom_depth > 0:
		_boom_killed = true
		_boom_kill_pos = m.pos
	if not proc or _proc_guard:
		return
	_proc_guard = true
	# 연쇄 폭발 (모듈): 처치 시 확률로 폭발
	var ex: int = module_level("mod_explode")
	if ex > 0 and rng.randf() < 0.05 + 0.03 * (ex - 1):
		_boom(m.pos, 1)
	# 불길 번짐 (화염탄 5단계): 불타던 적이 죽으면 주변 적에게 화상이 옮겨 붙음
	if m.burn_time > 0.0 and module_maxed("mod_fire"):
		var r_fire: float = area(60.0)
		vfx.emit(&"fire_spread", m.pos, Vector2.ZERO, r_fire, Color.WHITE)
		for idx in _query(m.pos, r_fire):
			var o: Monster = monsters[idx]
			if o == m or o.dead or o.pos.distance_to(m.pos) > r_fire + o.radius:
				continue
			o.burn_time = 3.0
			o.burn_dps = maxf(o.burn_dps, m.burn_dps)
	# 분열탄: 대포 탄으로 처치 → 파편 3개. 연쇄 분열 (5단계): 파편으로 처치 → 한 번 더 (피해 50%)
	var split: int = module_level("mod_split")
	var gen: int = _hit_split_gen
	if split > 0 and (gen == 0 or (gen == 1 and split >= CardLibrary.MAX_MODULE_LEVEL)):
		var base_a: float = rng.randf() * TAU
		vfx.emit(&"split", m.pos, Vector2.ZERO, 0.0, Color.WHITE)
		for i in 3:
			var b: Bullet = Bullet.new()
			b.pos = m.pos
			b.vel = Vector2.from_angle(base_a + TAU * i / 3.0) * 500.0 * cfg.bullet_speed_mult
			b.damage = get_stat("damage") * (0.2 + 0.1 * split) * (0.5 if gen == 1 else 1.0)
			b.life = 0.35
			b.primary = false
			b.radius = 3.0
			b.split_gen = gen + 1
			bullets.append(b)
	_proc_guard = false


## 연쇄 폭발 한 번. 대폭발(5단계)이면 이 폭발로 적이 죽은 자리에서 다시 터짐 (최대 3번, 갈수록 70%)
func _boom(pos: Vector2, depth: int) -> void:
	var prev_depth: int = _boom_depth
	_boom_depth = depth
	if depth >= 2:
		boom_chain_count += 1
	_boom_killed = false
	_explode(pos, area(70.0), get_stat("damage") * 2.0 * pow(0.7, depth - 1), false, false, &"explode_chain")
	var again: bool = _boom_killed and depth < 3 and module_maxed("mod_explode")
	var next_pos: Vector2 = _boom_kill_pos
	_boom_depth = prev_depth
	if again:
		_boom(next_pos, depth + 1)


func _drop(pos: Vector2, is_core: bool, amount: int) -> void:
	var p: Pickup = Pickup.new()
	p.pos = pos
	p.is_core = is_core
	p.amount = amount
	p.life = cfg.pickup_pull_delay # 드롭 직후 잠깐 머물렀다가 대포로 빨려 들어감
	pickups.append(p)


func _update_pickups(dt: float) -> void:
	# 자석 없음: 모든 자원은 거리와 상관없이 자동으로 대포에 회수됩니다.
	for p in pickups:
		if p.amount <= 0:
			continue
		if not p.pulled:
			p.life -= dt
			if p.life <= 0.0:
				p.pulled = true
		if p.pulled:
			p.speed = minf(p.speed + cfg.pickup_pull_accel * dt, cfg.pickup_pull_max_speed)
			p.pos = p.pos.move_toward(CANNON_POS, (p.speed + 80.0) * dt)
			if p.pos.distance_to(CANNON_POS) <= 12.0:
				if p.is_core:
					cores += p.amount
					Audio.play("pickup_core")
				else:
					_add_scrap(p.amount)
					Audio.play("pickup_scrap")
				p.amount = 0


func _add_scrap(n: int) -> void:
	scrap += n
	scrap_earned += n
	scrap_bucket += n


# =====================================================================
# 스킬
# =====================================================================

func _update_skills(dt: float) -> void:
	for k in skill_cd.keys():
		skill_cd[k] = maxf(0.0, float(skill_cd[k]) - dt)
	prism_burst_time = maxf(0.0, prism_burst_time - dt)
	beam_expand_time = maxf(0.0, beam_expand_time - dt)
	repair_guard_time = maxf(0.0, repair_guard_time - dt)
	decoy_time = maxf(0.0, decoy_time - dt)
	salvage_rush_time = maxf(0.0, salvage_rush_time - dt)
	burst_rounds_time = maxf(0.0, burst_rounds_time - dt)
	lock_on_time = maxf(0.0, lock_on_time - dt)
	_update_shell_zone(dt)
	_update_bullet_storm(dt)
	_update_sweep(dt)
	_update_gravity(dt)
	_update_drones(dt)
	_update_static(dt)
	if overdrive_time > 0.0:
		overdrive_time -= dt
		if overdrive_time <= 0.0:
			overheat_time = 3.0
	elif overheat_time > 0.0:
		overheat_time -= dt


## 마우스 위치에 쓰는 스킬과 조준 원 반경 (area() 전)
const AIM_SKILLS: Dictionary = {
	"barrage": 90.0, "shell_zone": 120.0, "decoy": 250.0, "snipe": 20.0, "gravity_shell": 160.0,
}


func skill_needs_aim(idx: int) -> bool:
	return idx < skills.size() and AIM_SKILLS.has(skills[idx])


## 지속 스킬의 남은 시간 (HUD "발동" 표시용). 지속 효과가 없으면 0
func skill_active_time(s: String) -> float:
	match s:
		"repair": return repair_guard_time
		"decoy": return decoy_time
		"salvage_rush": return salvage_rush_time
		"burst_rounds": return burst_rounds_time
		"bullet_storm": return bullet_storm_time
		"sweep": return sweep_time
		"gravity_shell": return gravity_time
		"lock_on": return lock_on_time
	return 0.0


func cast_skill(idx: int, at: Vector2) -> void:
	if idx < 0 or idx >= skills.size() or phase == Phase.ENDED or not current_offer.is_empty():
		return
	var s: String = skills[idx]
	if float(skill_cd[s]) > 0.0:
		return
	match s:
		"barrage":
			pending_barrages.append({"pos": at, "t": 1.0})
			Audio.play("barrage_call")
		"shockwave":
			vfx.emit(&"shockwave", CANNON_POS, Vector2.ZERO, area(220.0), Color.WHITE)
			Audio.play("shockwave")
			for m in monsters:
				if m.dead or m.boss != "":
					continue
				var diff: Vector2 = m.pos - CANNON_POS
				if diff.length() <= area(220.0):
					m.pos += diff.normalized() * area(160.0)
		"overdrive":
			if overheat_time > 0.0:
				return
			overdrive_time = 10.0
			Audio.play("overdrive")
		"beam_expand":
			beam_expand_time = 7.0
			Audio.play("overdrive", 0.8)
		"prism_burst":
			prism_burst_time = 6.0
			Audio.play("overdrive", 1.3)
		"shell_zone":
			shell_zone_time = SHELL_ZONE_TIME
			shell_zone_pos = at
			shell_zone_accum = 0.0
			Audio.play("barrage_call", 0.8)
		"repair":
			var max_hp: float = get_stat("max_hp")
			cannon_hp = minf(max_hp, cannon_hp + max_hp * 0.25)
			repair_guard_time = 6.0
			vfx.emit(&"repair", CANNON_POS, Vector2.ZERO, 0.0, Color.WHITE)
			_add_float(CANNON_POS + Vector2(0, -90), "수리 +25%", Color(0.5, 1.0, 0.6))
			Audio.play("overdrive", 0.7)
		"decoy":
			decoy_time = 7.0
			decoy_pos = at
			vfx.emit(&"decoy", at, Vector2.ZERO, area(DECOY_RADIUS), Color.WHITE)
			Audio.play("barrage_call", 1.3)
		"salvage_rush":
			salvage_rush_time = 12.0
			_add_float(CANNON_POS + Vector2(0, -90), "고철 2배", Color(1.0, 0.85, 0.3))
			Audio.play("pickup_core")
		"burst_rounds":
			burst_rounds_time = 8.0
			Audio.play("overdrive", 1.1)
		"bullet_storm":
			bullet_storm_time = BULLET_STORM_TIME
			bullet_storm_accum = 0.0
			bullet_storm_angle = aim_angle
			Audio.play("overdrive", 1.2)
		"snipe":
			var dir: Vector2 = (at - CANNON_POS).normalized() if at.distance_to(CANNON_POS) > 1.0 else Vector2.from_angle(aim_angle)
			aim_angle = dir.angle()
			var end: Vector2 = CANNON_POS + dir * get_stat("range") * 2.0
			var roll: Array = _roll_damage()
			_add_fx("beam", CANNON_POS, 12.0, 0.35, Color(1.0, 0.85, 0.5), end)
			vfx.emit(&"muzzle_heavy", CANNON_POS + dir * 2.0, dir, 9.0, Color.WHITE)
			vfx.emit(&"snipe", CANNON_POS, dir, 12.0, Color(1.0, 0.82, 0.45))
			Audio.play("railgun")
			_line_damage(CANNON_POS, end, float(roll[0]) * 12.0, bool(roll[1]), true, true, 12.0)
		"sweep":
			sweep_time = SWEEP_TIME
			sweep_angle = aim_angle
			Audio.play("overdrive", 1.4)
		"discharge":
			var wl: WeaponLaser = weapon as WeaponLaser
			if wl == null or wl.primary == null or wl.primary.dead:
				return # 조사 중인 적이 없으면 쓰지 않음 (재사용 대기 없음)
			var roll_d: Array = _roll_damage()
			_explode(wl.primary.pos, area(100.0), float(roll_d[0]) * 9.0, bool(roll_d[1]), false, &"discharge")
		"gravity_shell":
			gravity_time = GRAVITY_TIME
			gravity_pos = at
			Audio.play("barrage_call", 0.6)
		"creeping":
			# 대포 둘레에서 바깥으로 3겹 고리 (0.4초 간격)
			var rings: Array = [[110.0, 8], [190.0, 12], [270.0, 16]]
			for k in rings.size():
				var n: int = int(rings[k][1])
				var off_a: float = rng.randf() * TAU
				for j in n:
					var p: Vector2 = CANNON_POS + Vector2.from_angle(off_a + TAU * j / float(n)) * area(float(rings[k][0]))
					var t: float = 0.4 * (k + 1)
					zone_shells.append({"to": p, "t": t, "max_t": t, "r": 45.0, "mult": 2.0})
			Audio.play("barrage_call", 0.9)
		"lock_on":
			lock_on_time = 10.0
			Audio.play("overdrive", 0.8)
	skill_cd[s] = skill_cooldown(s)
	# 모래시계 5단계 (시간 되감기): 20% 확률로 쿨타임이 바로 다시 참
	if module_maxed("mod_hourglass") and rng.randf() < HOURGLASS_REWIND_CHANCE:
		skill_cd[s] = 0.0
		hourglass_rewinds += 1
		_add_fx("ring", CANNON_POS, area(70.0), 0.5, Color(1.0, 0.82, 0.4))
		_add_float(CANNON_POS + Vector2(0, -110), "시간 되감기!", Color(1.0, 0.85, 0.45))
	vfx.emit(&"cast", CANNON_POS, Vector2.ZERO, 0.0, RunVfx3D.CAST_COLORS.get(s, Color.WHITE))


## 모래시계 모듈: 단계별 스킬 쿨타임 감소율 (1~5단계)
const HOURGLASS_CD_CUT: Array[float] = [0.10, 0.20, 0.30, 0.35, 0.40]
const HOURGLASS_REWIND_CHANCE: float = 0.2


## 스킬 쿨타임 (모래시계 감소를 적용한 값)
func skill_cooldown(s: String) -> float:
	var base: float = float(CardLibrary.SKILL_INFO[s]["cooldown"])
	var lv: int = module_level("mod_hourglass")
	if lv <= 0:
		return base
	return base * (1.0 - HOURGLASS_CD_CUT[mini(lv, HOURGLASS_CD_CUT.size()) - 1])


## 포화 지대 (박격포 기본 스킬): 6초 동안 지정한 곳(반경 120)에 0.3초마다 포탄 한 발 (반경 50, 공격력 ×2.5)
const SHELL_ZONE_TIME: float = 6.0
const SHELL_ZONE_RADIUS: float = 120.0
const SHELL_ZONE_EVERY: float = 0.3
const SHELL_ZONE_SPLASH: float = 50.0
const SHELL_ZONE_DMG: float = 2.5


func _update_shell_zone(dt: float) -> void:
	if shell_zone_time > 0.0:
		shell_zone_time = maxf(0.0, shell_zone_time - dt)
		shell_zone_accum += dt
		while shell_zone_accum >= SHELL_ZONE_EVERY:
			shell_zone_accum -= SHELL_ZONE_EVERY
			var off: Vector2 = Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * area(SHELL_ZONE_RADIUS)
			zone_shells.append({"to": shell_zone_pos + off, "t": 0.6, "max_t": 0.6})
	for i in range(zone_shells.size() - 1, -1, -1):
		var z: Dictionary = zone_shells[i]
		z["t"] = float(z["t"]) - dt
		if float(z["t"]) <= 0.0:
			var roll: Array = _roll_damage()
			_explode(z["to"], area(float(z.get("r", SHELL_ZONE_SPLASH))), float(roll[0]) * float(z.get("mult", SHELL_ZONE_DMG)), bool(roll[1]), false)
			zone_shells.remove_at(i)


## 미끼 신호기 (공용 스킬): 반경 안 일반 적을 끌어들임
const DECOY_RADIUS: float = 250.0
## 탄막 회전 (기본 대포 전용 스킬): 3초간 사방으로 초당 24발 (발당 공격력 ×0.5, 관통 1)
const BULLET_STORM_TIME: float = 3.0
const BULLET_STORM_RATE: float = 24.0
## 광선 회전 (레이저 전용 스킬): 2초간 두 바퀴, 광선이 지날 때마다 공격력 ×3
const SWEEP_TIME: float = 2.0
const SWEEP_TURNS: float = 2.0
## 중력탄 (박격포 전용 스킬): 2.5초간 반경 160 적을 끌어모은 뒤 폭발 (반경 100, 공격력 ×6)
const GRAVITY_TIME: float = 2.5
const GRAVITY_RADIUS: float = 160.0


func _update_bullet_storm(dt: float) -> void:
	if bullet_storm_time <= 0.0:
		return
	bullet_storm_time = maxf(0.0, bullet_storm_time - dt)
	bullet_storm_accum += dt
	var every: float = 1.0 / BULLET_STORM_RATE
	var spd: float = float(weapon_params.get("bullet_speed", 820.0)) * cfg.bullet_speed_mult
	while bullet_storm_accum >= every:
		bullet_storm_accum -= every
		bullet_storm_angle += TAU / 12.0 + 0.13 # 나선으로 돌며 사방에 뿌림
		var roll: Array = _roll_damage()
		var b: Bullet = Bullet.new()
		b.vel = Vector2.from_angle(bullet_storm_angle) * spd
		b.pos = CANNON_POS + b.vel.normalized() * 2.0
		b.damage = float(roll[0]) * 0.5
		b.crit = bool(roll[1])
		b.life = (get_stat("range") + 40.0) / spd
		b.radius = 4.0
		b.pierce = 1
		bullets.append(b)
		aim_angle = bullet_storm_angle
	Audio.play("fire_light")


func _update_sweep(dt: float) -> void:
	if sweep_time <= 0.0:
		return
	var step: float = TAU * SWEEP_TURNS / SWEEP_TIME * minf(dt, sweep_time)
	var prev: float = sweep_angle
	sweep_angle += step
	sweep_time = maxf(0.0, sweep_time - dt)
	aim_angle = sweep_angle
	var rng_px: float = get_stat("range")
	var roll: Array = _roll_damage()
	for idx in _query(CANNON_POS, rng_px):
		var m: Monster = monsters[idx]
		if m.dead or m.pos.distance_to(CANNON_POS) - m.radius > rng_px:
			continue
		# 이번 스텝에 광선이 지나간 부채꼴 안에 있으면 한 번 맞음
		var a: float = wrapf((m.pos - CANNON_POS).angle() - prev, 0.0, TAU)
		var slack: float = atan2(m.radius, maxf(1.0, m.pos.distance_to(CANNON_POS)))
		if a <= step + slack and a > 0.0:
			_damage(m, float(roll[0]) * 3.0, bool(roll[1]), true, true)
			_apply_on_hit(m, float(roll[0]) * 3.0)


func _update_gravity(dt: float) -> void:
	if gravity_time <= 0.0:
		return
	gravity_time = maxf(0.0, gravity_time - dt)
	var r: float = area(GRAVITY_RADIUS)
	for idx in _query(gravity_pos, r):
		var m: Monster = monsters[idx]
		if m.dead or m.boss != "":
			continue
		var d: Vector2 = gravity_pos - m.pos
		var dl: float = d.length()
		if dl <= r + m.radius and dl > 1.0:
			m.pos += d / dl * minf(area(160.0) * dt, dl)
	if gravity_time <= 0.0:
		var roll: Array = _roll_damage()
		_explode(gravity_pos, area(100.0), float(roll[0]) * 6.0, bool(roll[1]), false, &"gravity_boom")


## 궤도 드론 수: 단계마다 1대씩 (1~4단계), 5단계(편대 비행)는 7대
const DRONE_MAX_COUNT: int = 7


func drone_count() -> int:
	var lv: int = module_level("mod_drone")
	if lv <= 0:
		return 0
	return DRONE_MAX_COUNT if lv >= CardLibrary.MAX_MODULE_LEVEL else lv


## 궤도 드론이 지금 있는 자리 (대포 둘레에 같은 간격으로)
func drone_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n: int = drone_count()
	for i in n:
		out.append(CANNON_POS + Vector2.from_angle(elapsed * 1.6 + TAU * float(i) / float(n)) * (CANNON_RADIUS + 25.0))
	return out


## 궤도 드론 (공용 모듈): 1.5초마다 드론마다 가까운 적에게 미사일 (드론 1대당 공격력 ×0.8)
## 드론 수는 drone_count(): 단계당 1대, 5단계 7대. 가까운 적부터 한 대씩 나눠 겨눔
func _update_drones(dt: float) -> void:
	var n: int = drone_count()
	if n <= 0:
		return
	drone_timer += dt
	if drone_timer < 1.5:
		return
	drone_timer -= 1.5
	var rng_px: float = get_stat("range")
	var targets: Array[Monster] = _find_targets(rng_px, n)
	if targets.is_empty():
		return
	var spd: float = 600.0 * cfg.bullet_speed_mult
	var pos_list: Array[Vector2] = drone_positions()
	for i in pos_list.size():
		var t: Monster = targets[i % targets.size()]
		var from: Vector2 = pos_list[i]
		var b: Bullet = Bullet.new()
		b.pos = from
		b.vel = (t.pos - from).normalized() * spd
		b.damage = get_stat("damage") * 0.8
		b.life = (rng_px + 120.0) / spd
		b.primary = false
		b.radius = 5.0
		bullets.append(b)
		vfx.emit(&"drone_fire", from, b.vel.normalized(), 0.0, Color.WHITE)
		if i >= 4:
			drone_wing_shots += 1


## 방전 방벽 (공용 모듈): 1초마다 대포 주변 반경 110 적에게 전격 (공격력 30% + 단계당 15%)
## 고압 방전 (5단계): 반경 165, 0.7초마다
func _update_static(dt: float) -> void:
	var lv: int = module_level("mod_static")
	if lv <= 0:
		return
	var maxed: bool = lv >= CardLibrary.MAX_MODULE_LEVEL
	var every: float = 0.7 if maxed else 1.0
	static_timer += dt
	if static_timer < every:
		return
	static_timer -= every
	var r: float = area(165.0 if maxed else 110.0)
	var dmg: float = get_stat("damage") * (0.3 + 0.15 * lv)
	var hit: int = 0
	for idx in _query(CANNON_POS, r):
		var m: Monster = monsters[idx]
		if m.dead or m.pos.distance_to(CANNON_POS) > r + m.radius:
			continue
		if hit < 8:
			vfx.emit(&"zap", CANNON_POS, m.pos, 0.0, Color(0.55, 0.88, 1.0))
		_damage(m, dmg, false, true, true)
		hit += 1
	if hit > 0:
		vfx.emit(&"static_pulse", CANNON_POS, Vector2.ZERO, r, Color.WHITE)
		if maxed:
			static_high_pulses += 1


func _update_barrages(dt: float) -> void:
	for i in range(pending_barrages.size() - 1, -1, -1):
		var b: Dictionary = pending_barrages[i]
		b["t"] = float(b["t"]) - dt
		if float(b["t"]) <= 0.0:
			var roll: Array = _roll_damage()
			_explode(b["pos"], area(90.0), float(roll[0]) * 15.0, bool(roll[1]), false)
			pending_barrages.remove_at(i)


func _unhandled_input(event: InputEvent) -> void:
	if phase == Phase.ENDED:
		return
	var key_ev: InputEventKey = event as InputEventKey
	var mouse_ev: InputEventMouseButton = event as InputEventMouseButton
	if boss_intro_time > 0.0:
		# 컷씬 중에는 스킬·강화 키를 막고, 아무 키(Esc 제외, Esc 는 일시 정지)나 누르면 건너뜁니다
		if key_ev != null and key_ev.pressed and not key_ev.echo:
			skip_boss_intro()
			get_viewport().set_input_as_handled()
		return
	if key_ev != null and key_ev.pressed and not key_ev.echo:
		# 키는 설정 창(키 설정)에서 바꿀 수 있는 입력 액션으로 검사합니다 (Settings.ACTIONS)
		for i in 3:
			if event.is_action_pressed("skill_%d" % (i + 1)):
				cast_skill(i, view.mouse_sim_pos())
		if event.is_action_pressed("target_mode"):
			target_mode = (target_mode + 1) % TARGET_MODES.size()
		if event.is_action_pressed("debug_panel"):
			hud.toggle_debug()
		for i in STAT_IDS.size():
			if event.is_action_pressed("upgrade_%d" % (i + 1)):
				buy_stat(STAT_IDS[i])
	elif mouse_ev != null and mouse_ev.pressed:
		var mb: InputEventMouseButton = mouse_ev
		if mb.button_index == MOUSE_BUTTON_LEFT and aiming_skill >= 0:
			cast_skill(aiming_skill, view.mouse_sim_pos())
			aiming_skill = -1


# =====================================================================
# 종료
# =====================================================================

func compute_chips() -> int:
	var w: float = float(waves_cleared)
	var c: float = cfg.chip_per_wave * w + cfg.chip_per_wave_sq * w * w
	if mid_boss_killed:
		c += cfg.chip_mid_boss
	if region_boss_killed:
		c += cfg.chip_region_boss
	return int(round(c * cfg.chip_region_mult * float(region.get("chip_mult", 1.0))))


func end_run(won: bool) -> void:
	if phase == Phase.ENDED:
		return
	phase = Phase.ENDED
	current_offer = []
	var avg_interval: float = 0.0
	if purchase_times.size() > 1:
		avg_interval = (purchase_times[-1] - purchase_times[0]) / float(purchase_times.size() - 1)
	last_result = {
		"won": won,
		"waves_cleared": waves_cleared,
		"wave": wave,
		"level": level,
		"elapsed": elapsed,
		"chips": compute_chips(),
		"kills": kills,
		"scrap_earned": scrap_earned,
		"avg_buy_interval": avg_interval,
		"chassis": chassis.id,
		"region": String(region.get("id", "grassland")),
		"evolution": evolution,
		"evolution_time": evolution_time,
		"mid_boss": mid_boss_killed,
		"region_boss": region_boss_killed,
		"cards": picked_cards,
		"seed": seed_value,
	}
	EventBus.run_ended.emit(last_result)
	run_ended.emit(last_result)


func request_exit() -> void:
	exit_requested.emit()


# =====================================================================
# 통계 / 디버그
# =====================================================================

func _update_metrics(dt: float) -> void:
	bucket_time += dt
	if bucket_time >= 1.0:
		bucket_time -= 1.0
		damage_window.append(damage_bucket)
		damage_bucket = 0.0
		if damage_window.size() > 5:
			damage_window.pop_front()
	scrap_bucket_time += dt
	if scrap_bucket_time >= 10.0:
		scrap_bucket_time -= 10.0
		scrap_window.append(scrap_bucket)
		scrap_bucket = 0
		if scrap_window.size() > 6:
			scrap_window.pop_front()


func current_dps() -> float:
	if damage_window.is_empty():
		return 0.0
	var s: float = 0.0
	for v in damage_window:
		s += v
	return s / damage_window.size()


func scrap_per_minute() -> float:
	if scrap_window.is_empty():
		return 0.0
	var s: int = 0
	for v in scrap_window:
		s += v
	return float(s) * 6.0 / scrap_window.size()


func avg_buy_interval_recent() -> float:
	var n: int = mini(purchase_times.size(), 6)
	if n < 2:
		return 0.0
	return (purchase_times[-1] - purchase_times[-n]) / float(n - 1)


func debug_spawn_stress(count: int) -> void:
	for i in count:
		var a: float = rng.randf() * TAU
		_spawn_monster("slime", false, CANNON_POS + Vector2.from_angle(a) * rng.randf_range(300.0, 700.0))


func debug_kill_all() -> void:
	for m in monsters:
		if not m.dead and m.boss == "":
			_kill(m, false)


func debug_jump_to_wave(w: int) -> void:
	for m in monsters:
		m.dead = true
	boss_ref = null
	waves_cleared = w - 1
	_start_wave(w)


# =====================================================================
# 효과와 그리기
# =====================================================================

func _add_fx(kind: String, pos: Vector2, radius: float, life: float, color: Color, to: Vector2 = Vector2.ZERO) -> void:
	if fxs.size() > 200:
		return
	var f: Fx = Fx.new()
	f.kind = kind
	f.pos = pos
	f.to = to
	f.radius = radius
	f.life = life
	f.max_life = life
	f.color = color
	fxs.append(f)


func _add_float(pos: Vector2, text: String, color: Color) -> void:
	if not hud.show_damage_numbers or float_texts.size() >= MAX_FLOAT_TEXTS:
		return
	var t: FloatText = FloatText.new()
	t.pos = pos
	t.text = text
	t.color = color
	float_texts.append(t)


func _update_fx(dt: float) -> void:
	for f in fxs:
		f.life -= dt
	for t in float_texts:
		t.life -= dt
		t.pos.y -= 30.0 * dt


func _cleanup() -> void:
	# 순서를 유지하며 제자리에서 압축 (새 배열 할당 없음)
	var n: int = 0
	for m in monsters:
		if not m.dead:
			monsters[n] = m
			n += 1
	monsters.resize(n)
	n = 0
	for b in bullets:
		if b.life > 0.0:
			bullets[n] = b
			n += 1
	bullets.resize(n)
	n = 0
	for p in pickups:
		if p.amount > 0:
			pickups[n] = p
			n += 1
	pickups.resize(n)
	n = 0
	for f in fxs:
		if f.life > 0.0:
			fxs[n] = f
			n += 1
	fxs.resize(n)
	n = 0
	for t in float_texts:
		if t.life > 0.0:
			float_texts[n] = t
			n += 1
	float_texts.resize(n)
