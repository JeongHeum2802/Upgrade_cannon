class_name CardLibrary
extends RefCounted
## 레벨업 카드 정의.
##
## 특성과 모듈의 구분 기준
##   특성: 사소한 능력치 변경 (공격력·연사·내구도·고철·확률 같은 숫자만 바꿈)
##   모듈: 게임 안에 눈에 보이는 액티브 효과가 생김 (화상, 둔화, 번개, 파편, 폭발처럼 새 사건을 만듦)
##
## 카드 항목
##   id, name, desc, weight     기본
##   kind                       evolution / module / skill / trait
##   requires                   작업장 연구 id ("" 이면 처음부터). 대포 전용 연구는 그 대포를 해금해야 살 수 있음 (MetaState.WORKSHOP 의 chassis)
##   owner                      "" = 공용 (모든 대포), 대포 id = 그 대포를 쓸 때만 나오는 전용 카드
##                              전용 카드 중 requires 가 "" 인 것은 대포를 해금하면 바로 열리는 "기본 전용 카드"
##   needs_tags                 이 카드가 의미 있으려면 대포(진화 포함)가 가져야 하는 태그 (예: ["hits"] = 명중 판정이 있는 무기)
##   tags                       분류용 태그 (UI·밸런스 참고). 예: projectile, beam, area, dot, control, economy, defense
##   max_bonus                  (모듈) 5단계(최대)를 찍으면 추가로 켜지는 증폭 효과 설명 (효과 코드는 CannonRun 의 module_maxed() 검사 부분)
##
## 대포 태그는 ChassisDef.tags + 진화 카드의 "tags" 로 정해집니다 (CannonRun.weapon_tags()).
## 진화 카드는 차체의 evolution_ids 로 이미 대포 전용입니다.

const KIND_NAMES: Dictionary = {
	"evolution": "진화", "module": "모듈", "skill": "스킬", "trait": "특성",
}

const KIND_COLORS: Dictionary = {
	"evolution": Color(1.0, 0.75, 0.3),
	"module": Color(0.4, 0.8, 1.0),
	"skill": Color(0.75, 0.55, 1.0),
	"trait": Color(0.7, 0.9, 0.6),
}

const CARDS: Array[Dictionary] = [
	# 1차 진화 (Lv 8에 진화 카드만 나옴). 어떤 진화가 나올지는 차체의 evolution_ids가 정합니다.
	# damage_mult / fire_rate_mult / range_mult: 스탯 배율, fire_rate_cap: 진화 후 연사 상한(선택),
	# params: 차체의 weapon_params를 덮어쓰는 무기 수치 ("weapon"을 바꾸면 발사 방식 자체가 바뀜), color: 대포 색
	# model(선택): 진화 전용 외형. {"turret": 포탑 모델, "barrel": 포신 모델, "barrel_spin": 쏘는 동안 포신 회전 속도(rad/s),
	#   "muzzle": [앞, 높이] 광선·섬광이 나가는 자리(포탑 모델 좌표)}
	# --- 기본 대포
	{"id": "evo_gatling", "kind": "evolution", "name": "개틀링", "weight": 1.0, "requires": "",
		"desc": "연사 ×2.5, 공격력 ×0.55\n연사 상한 25발",
		"damage_mult": 0.55, "fire_rate_mult": 2.5, "fire_rate_cap": 25.0, "color": Color(0.8, 0.78, 0.35),
		"params": {"weapon": "projectile", "bullet_radius": 3.0},
		"model": {"barrel": "cannon_barrel_gatling", "barrel_spin": 22.0}},
	{"id": "evo_shotgun", "kind": "evolution", "name": "산탄포", "weight": 1.0, "requires": "",
		"desc": "한 번에 탄 5발을 부채꼴로 발사\n발당 공격력 ×0.7, 사거리 ×0.8",
		"damage_mult": 0.7, "range_mult": 0.8, "color": Color(0.75, 0.45, 0.4),
		"params": {"weapon": "projectile", "pellets": 5, "spread": 30.0, "pierce": 0, "bullet_radius": 3.5},
		"model": {"barrel": "cannon_barrel_shotgun"}},
	{"id": "evo_slug", "kind": "evolution", "name": "중포탄", "weight": 1.0, "requires": "",
		"desc": "공격력 ×1.8, 연사 ×0.55\n큰 탄이 맞힌 적을 50 밀어냄\n(보스는 밀리지 않음)",
		"damage_mult": 1.8, "fire_rate_mult": 0.55, "color": Color(0.45, 0.5, 0.6),
		"params": {"weapon": "projectile", "bullet_radius": 9.0, "bullet_speed": 620.0, "knockback": 50.0},
		"model": {"barrel": "cannon_barrel_slug"}},
	# --- 레이저 대포
	{"id": "evo_laser_prism", "kind": "evolution", "name": "프리즘 레이저", "weight": 1.0, "requires": "",
		"desc": "레이저가 3갈래로 갈라져\n동시에 3기를 조사\n공격력 ×0.7",
		"damage_mult": 0.7, "color": Color(0.85, 0.6, 1.0),
		"params": {"targets": 3},
		"model": {"turret": "cannon_turret_laser_prism", "muzzle": [0.72, 0.3]}},
	{"id": "evo_laser_focus", "kind": "evolution", "name": "집광 렌즈", "weight": 1.0, "requires": "",
		"desc": "증폭 상한 2배 → 4배\n(3초에 걸쳐 상승)\n공격력 ×1.2",
		"damage_mult": 1.2, "color": Color(1.0, 0.85, 0.4),
		"params": {"ramp_max": 4.0, "ramp_time": 3.0},
		"model": {"turret": "cannon_turret_laser_focus", "muzzle": [0.68, 0.3]}},
	{"id": "evo_laser_pierce", "kind": "evolution", "name": "관통 광선", "weight": 1.0, "requires": "",
		"desc": "레일건: 연사 ×0.3, 공격력 ×2.5\n넓은 광선 한 발을 사거리 끝까지\n쏴서 선 위의 모든 적에게 피해",
		"damage_mult": 2.5, "fire_rate_mult": 0.3, "color": Color(0.5, 1.0, 0.7),
		"params": {"weapon": "beam", "width": 30.0},
		"model": {"turret": "cannon_turret_laser_pierce", "muzzle": [0.9, 0.3]}},
	# --- 박격포
	{"id": "evo_mortar_heavy", "kind": "evolution", "name": "중박격포", "weight": 1.0, "requires": "",
		"desc": "공격력 ×1.5, 연사 ×0.6\n폭발 반경 50 → 80",
		"damage_mult": 1.5, "fire_rate_mult": 0.6, "color": Color(0.5, 0.45, 0.35),
		"params": {"splash": 80.0, "shell_time": 1.0}},
	{"id": "evo_mortar_cluster", "kind": "evolution", "name": "집속탄", "weight": 1.0, "requires": "",
		"desc": "착탄 뒤 주변에 작은 폭발 5개\n(피해 40%, 반경 절반)\n공격력 ×0.9",
		"damage_mult": 0.9, "color": Color(0.85, 0.7, 0.35),
		"params": {"cluster": 5}},
	{"id": "evo_mortar_salvo", "kind": "evolution", "name": "다연장", "weight": 1.0, "requires": "",
		"desc": "연사 ×2.2, 공격력 ×0.55\n포탄이 더 빨리 떨어짐 (0.5초)",
		"damage_mult": 0.55, "fire_rate_mult": 2.2, "color": Color(0.7, 0.4, 0.3),
		"params": {"shell_time": 0.5, "splash": 50.0}},

	# 모듈 (같은 모듈을 다시 고르면 강화, 최대 5단계)
	{"id": "mod_fire", "kind": "module", "name": "화염탄", "weight": 3.0, "requires": "", "owner": "", "needs_tags": ["hits"], "tags": ["dot"],
		"desc": "명중 시 3초간 지속 피해\n(초당 공격력의 20% × 단계)",
		"max_bonus": "불길 번짐: 불타던 적이 죽으면 반경 60 안의 적에게 화상이 옮겨 붙음"},
	{"id": "mod_frost", "kind": "module", "name": "냉각 코일", "weight": 3.0, "requires": "", "owner": "", "needs_tags": ["hits"], "tags": ["control"],
		"desc": "명중 시 2초간 둔화\n(30% + 단계당 5%p)",
		"max_bonus": "빙결: 둔화 중인 적을 3번 더 맞히면 1초간 얼어붙음 (보스 제외)"},
	{"id": "mod_chain", "kind": "module", "name": "연쇄 번개", "weight": 3.0, "requires": "", "owner": "", "needs_tags": ["hits"], "tags": ["area"],
		"desc": "명중 시 주변 적 2기에 튀는 번개\n(피해 40% + 단계당 10%)",
		"max_bonus": "번개 폭풍: 10% 확률로 번개가 반경 120 안의 모든 적에게 튐"},
	{"id": "mod_split", "kind": "module", "name": "분열탄", "weight": 3.0, "requires": "module_split", "owner": "", "tags": ["projectile", "area"],
		"desc": "처치 시 파편 3개 발사\n(공격력 20% + 단계당 10%)",
		"max_bonus": "연쇄 분열: 파편으로 처치하면 파편이 한 번 더 갈라짐 (피해 50%)"},

	{"id": "mod_explode", "kind": "module", "name": "연쇄 폭발", "weight": 3.0, "requires": "", "owner": "", "tags": ["area"],
		"desc": "처치 시 확률로 폭발\n(5% + 단계당 3%p, 공격력 ×2)",
		"max_bonus": "대폭발: 폭발로 적을 처치하면 그 자리에서 다시 폭발 (최대 3번 연쇄, 갈수록 70%)"},

	{"id": "mod_corrode", "kind": "module", "name": "부식탄", "weight": 3.0, "requires": "", "owner": "", "needs_tags": ["hits"], "tags": ["debuff"],
		"desc": "명중 시 4초간 부식\n부식된 적이 받는 피해 +20%\n(+ 단계당 5%p)",
		"max_bonus": "장갑 용해: 부식된 적의 방어력을 무시함"},
	{"id": "mod_drone", "kind": "module", "name": "궤도 드론", "weight": 3.0, "requires": "", "owner": "", "tags": ["projectile"],
		"desc": "드론이 1.5초마다 가까운 적에게\n미사일 (공격력 ×0.8\n+ 단계당 ×0.3)",
		"max_bonus": "편대 비행: 드론이 2대가 됨"},
	{"id": "mod_static", "kind": "module", "name": "방전 방벽", "weight": 3.0, "requires": "", "owner": "", "tags": ["area"],
		"desc": "1초마다 대포 주변 반경 110 적에게\n전격 (공격력 30%\n+ 단계당 15%)",
		"max_bonus": "고압 방전: 반경 110 → 165, 0.7초마다 방전"},

	# --- 대포 전용 모듈 (예시: 레이저). requires "" = 레이저를 해금하면 바로 열리는 기본 전용 카드
	{"id": "mod_lens", "kind": "module", "name": "굴절 렌즈", "weight": 3.0, "requires": "", "owner": "laser", "tags": ["beam"],
		"desc": "레이저 증폭 상한 +0.25배\n(단계마다)",
		"max_bonus": "과집광: 증폭이 최대에 닿으면 광선이 굵어지며 뒤의 적까지 관통"},
	# --- 박격포 전용 모듈. 박격포를 해금하면 바로 열림
	{"id": "mod_aftershock", "kind": "module", "name": "여진", "weight": 3.0, "requires": "", "owner": "mortar", "tags": ["area"],
		"desc": "착탄 0.5초 뒤 같은 자리 2차 폭발\n(피해 25% + 단계당 10%)",
		"max_bonus": "삼중 충격: 1초 뒤 반경 1.3배로 한 번 더 폭발"},

	# 스킬 (W, E 칸을 카드로 채움)
	{"id": "skill_shockwave", "kind": "skill", "name": "충격파", "weight": 2.0, "requires": "skill_shockwave", "owner": "", "tags": ["control"],
		"desc": "대포 주변 적을\n멀리 밀어냄 (35초)"},
	{"id": "skill_overdrive", "kind": "skill", "name": "오버드라이브", "weight": 2.0, "requires": "skill_overdrive", "owner": "", "tags": ["buff"],
		"desc": "10초간 연사 2배\n끝나면 3초 과열 (60초)"},

	{"id": "skill_repair", "kind": "skill", "name": "긴급 수리", "weight": 2.0, "requires": "skill_repair", "owner": "", "tags": ["defense"],
		"desc": "내구도 25% 즉시 회복\n6초간 받는 피해 -50% (45초)"},
	{"id": "skill_decoy", "kind": "skill", "name": "미끼 신호기", "weight": 2.0, "requires": "skill_decoy", "owner": "", "tags": ["control"],
		"desc": "마우스 위치에 7초간 미끼\n반경 250 적이 미끼로 몰려듦\n(보스 제외, 40초)"},
	{"id": "skill_salvage_rush", "kind": "skill", "name": "고철 수확", "weight": 2.0, "requires": "skill_salvage_rush", "owner": "", "tags": ["economy"],
		"desc": "12초간 처치 시\n고철 2배 (60초)"},

	# --- 기본 대포 전용 스킬 (작업장 연구 필요)
	{"id": "skill_burst_rounds", "kind": "skill", "name": "작렬탄", "weight": 2.0, "requires": "basic_skill_burst", "owner": "basic", "tags": ["area", "buff"],
		"desc": "8초간 탄이 명중하면\n반경 40 폭발 (피해 60%)\n(30초)"},
	{"id": "skill_bullet_storm", "kind": "skill", "name": "탄막 회전", "weight": 2.0, "requires": "basic_skill_storm", "owner": "basic", "tags": ["projectile"],
		"desc": "3초간 사방으로 초당 24발\n(발당 공격력 ×0.5, 관통 1)\n(30초)"},
	{"id": "skill_snipe", "kind": "skill", "name": "철갑 저격", "weight": 2.0, "requires": "basic_skill_snipe", "owner": "basic", "tags": ["pierce"],
		"desc": "마우스 방향으로 사거리 2배\n관통 탄 (공격력 ×12)\n(25초)"},

	# --- 대포 전용 스킬 (예시: 레이저). 작업장 연구(laser_skill_prism)가 필요하고, 그 연구는 레이저를 해금해야 열림
	{"id": "skill_prism_burst", "kind": "skill", "name": "프리즘 폭주", "weight": 2.0, "requires": "laser_skill_prism", "owner": "laser", "tags": ["beam", "buff"],
		"desc": "6초간 레이저가\n2기를 더 조사 (40초)"},
	{"id": "skill_ramp_lock", "kind": "skill", "name": "공명 유지", "weight": 2.0, "requires": "laser_skill_ramp_lock", "owner": "laser", "tags": ["beam", "buff"],
		"desc": "8초간 증폭이 최대로 고정\n대상을 바꿔도 유지 (35초)"},
	{"id": "skill_sweep", "kind": "skill", "name": "광선 회전", "weight": 2.0, "requires": "laser_skill_sweep", "owner": "laser", "tags": ["beam", "area"],
		"desc": "2초간 광선이 사거리 끝까지\n두 바퀴 휩쓺\n(지날 때마다 공격력 ×3, 30초)"},
	{"id": "skill_discharge", "kind": "skill", "name": "과부하 방출", "weight": 2.0, "requires": "laser_skill_discharge", "owner": "laser", "tags": ["beam", "area"],
		"desc": "조사 중인 적 자리에 폭발\n(반경 100, 공격력 ×6 × 증폭)\n증폭 초기화 (25초)"},

	# --- 박격포 전용 스킬 (작업장 연구 필요, 박격포 해금 뒤)
	{"id": "skill_gravity_shell", "kind": "skill", "name": "중력탄", "weight": 2.0, "requires": "mortar_skill_gravity", "owner": "mortar", "tags": ["control", "area"],
		"desc": "마우스 위치에 2.5초간 반경 160\n적을 끌어모은 뒤 폭발\n(반경 100, 공격력 ×6, 30초)"},
	{"id": "skill_creeping", "kind": "skill", "name": "탄막 행진", "weight": 2.0, "requires": "mortar_skill_creeping", "owner": "mortar", "tags": ["area", "defense"],
		"desc": "대포에서 바깥으로 고리 폭발 3겹\n(반경 45, 공격력 ×2)\n(35초)"},
	{"id": "skill_lock_on", "kind": "skill", "name": "표적 추적", "weight": 2.0, "requires": "mortar_skill_lock_on", "owner": "mortar", "tags": ["buff"],
		"desc": "10초간 포탄이 체력 높은 적을\n따라가 떨어짐, 공격력 +50%\n(40초)"},

	# 특성 (사소한 능력치 변경만, 같은 특성 최대 3번). 새 사건을 만드는 효과는 모듈로.
	{"id": "trait_greed", "kind": "trait", "name": "욕심", "weight": 2.0, "requires": "",
		"desc": "고철 +15%\n최대 내구도 -10%"},
	{"id": "trait_crit_dmg", "kind": "trait", "name": "급소 사격", "weight": 2.0, "requires": "",
		"desc": "치명타 피해 +50%p"},
	{"id": "trait_trigger", "kind": "trait", "name": "가벼운 방아쇠", "weight": 2.0, "requires": "",
		"desc": "연사 +15%\n공격력 -5%"},
	{"id": "trait_repair", "kind": "trait", "name": "나노 수리", "weight": 2.0, "requires": "",
		"desc": "자동 수리 +1%/초\n사거리 -5%"},
	{"id": "trait_salvage", "kind": "trait", "name": "견고한 고철", "weight": 2.0, "requires": "",
		"desc": "코어 드롭 확률 2배\n고철 +5%"},
	{"id": "trait_heavy", "kind": "trait", "name": "중탄", "weight": 2.0, "requires": "",
		"desc": "공격력 +20%\n연사 -10%"},
	# --- 박격포 전용 특성
	{"id": "trait_mortar_charge", "kind": "trait", "name": "장약 증가", "weight": 2.0, "requires": "", "owner": "mortar",
		"desc": "포탄 폭발 반경 +12%\n연사 -5%"},
	{"id": "trait_mortar_fuze", "kind": "trait", "name": "신관 조정", "weight": 2.0, "requires": "", "owner": "mortar",
		"desc": "포탄 비행 시간 -15%\n공격력 -5%"},
]

const SKILL_INFO: Dictionary = {
	"barrage": {"name": "집중 포격", "cooldown": 20.0, "desc": "마우스 위치에 1초 뒤 큰 폭발 (기본 대포 기본 스킬)"},
	"shockwave": {"name": "충격파", "cooldown": 35.0},
	"overdrive": {"name": "오버드라이브", "cooldown": 60.0},
	"prism_burst": {"name": "프리즘 폭주", "cooldown": 40.0},
	"shell_zone": {"name": "포화 지대", "cooldown": 20.0, "desc": "마우스 위치 반경 120에 6초 동안 0.3초마다 포탄 (반경 50, 공격력 ×2.5) (박격포 기본 스킬)"},
	"repair": {"name": "긴급 수리", "cooldown": 45.0},
	"decoy": {"name": "미끼 신호기", "cooldown": 40.0},
	"salvage_rush": {"name": "고철 수확", "cooldown": 60.0},
	"burst_rounds": {"name": "작렬탄", "cooldown": 30.0},
	"bullet_storm": {"name": "탄막 회전", "cooldown": 30.0},
	"snipe": {"name": "철갑 저격", "cooldown": 25.0},
	"ramp_lock": {"name": "공명 유지", "cooldown": 35.0},
	"sweep": {"name": "광선 회전", "cooldown": 30.0},
	"discharge": {"name": "과부하 방출", "cooldown": 25.0},
	"gravity_shell": {"name": "중력탄", "cooldown": 30.0},
	"creeping": {"name": "탄막 행진", "cooldown": 35.0},
	"lock_on": {"name": "표적 추적", "cooldown": 40.0},
	"beam_expand": {"name": "광선 확장", "cooldown": 20.0, "desc": "7초간 사거리 +40%, 광선이 굵어져 옆의 적까지 맞히며 사거리 끝까지 관통 (레이저 대포 기본 스킬)"},
}

## 카드 뽑기에서 전용 카드가 차지하는 목표 비율 (뽑을 수 있는 전용 카드가 있을 때, 한 장마다 이 확률로 전용 묶음에서 뽑음)
const EXCLUSIVE_SHARE: float = 0.35

const MAX_MODULE_LEVEL: int = 5
const MAX_TRAIT_STACK: int = 3


## 카드 소속: "" 이면 공용, 아니면 전용 대포 id
static func owner_of(c: Dictionary) -> String:
	return String(c.get("owner", ""))


static func find(id: String) -> Dictionary:
	for c in CARDS:
		if c["id"] == id:
			return c
	return {}
