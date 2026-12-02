class_name MonsterTable
extends RefCounted
## 몬스터 정의. 위 4종은 지역 1(초원), 그다음 4종은 지역 2(모래 유적), 마지막 4종은 지역 3(얼어붙은 설원) 전용입니다 (weight 0, 지역 표에서만 등장). HP와 드롭은 지역 1, 웨이브 1 기준입니다.
## speed: px/초, dps: 대포에 붙었을 때 초당 피해, cost: 위협 예산 비용, weight: 등장 가중치
## elite_hp_mult(선택): 엘리트 체력 배율을 이 종류만 따로 정합니다 (없으면 balance 의 elite_hp_mult)

const DEFS: Dictionary = {
	"slime": {
		"name": "슬라임", "hp": 20.0, "speed": 40.0, "radius": 10.0, "armor": 0.0,
		"dps": 5.0, "explode": 0.0, "cost": 1.0, "scrap": 1, "first_wave": 1, "weight": 10.0,
		"color": Color(0.45, 0.85, 0.45),
	},
	"runner": {
		"name": "러너", "hp": 8.0, "speed": 80.0, "radius": 7.0, "armor": 0.0,
		"dps": 3.0, "explode": 0.0, "cost": 1.0, "scrap": 1, "first_wave": 2, "weight": 6.0,
		"color": Color(0.95, 0.85, 0.3),
	},
	"beetle": {
		"name": "갑각충", "hp": 120.0, "speed": 22.0, "radius": 15.0, "armor": 5.0,
		"dps": 12.0, "explode": 0.0, "cost": 4.0, "scrap": 4, "first_wave": 5, "weight": 3.0,
		"color": Color(0.6, 0.42, 0.25),
		# 원래 체력이 높고 장갑까지 있어 엘리트 10배면 보스급이 됩니다 (자동 플레이 사망 원인 1위). 엘리트일 때만 4배.
		"elite_hp_mult": 3.0,
	},
	"bomber": {
		"name": "폭탄벌레", "hp": 30.0, "speed": 70.0, "radius": 9.0, "armor": 0.0,
		"dps": 0.0, "explode": 40.0, "cost": 2.0, "scrap": 2, "first_wave": 12, "weight": 3.0,
		"color": Color(0.95, 0.35, 0.3),
	},
	# ---- 지역 2 모래 유적 전용 (초원 4종과 역할은 같고 조금씩 다름) ----
	"cactling": {
		"name": "선인장꼬마", "hp": 24.0, "speed": 36.0, "radius": 10.0, "armor": 0.0,
		"dps": 6.0, "explode": 0.0, "cost": 1.0, "scrap": 1, "first_wave": 1, "weight": 0.0,
		"color": Color(0.35, 0.65, 0.3),
	},
	"scorpion": {
		"name": "전갈", "hp": 9.0, "speed": 88.0, "radius": 7.0, "armor": 0.0,
		"dps": 4.0, "explode": 0.0, "cost": 1.0, "scrap": 1, "first_wave": 2, "weight": 0.0,
		"color": Color(0.85, 0.55, 0.25),
	},
	"scarab": {
		"name": "풍뎅이", "hp": 100.0, "speed": 22.0, "radius": 15.0, "armor": 5.0,
		"dps": 11.0, "explode": 0.0, "cost": 4.0, "scrap": 4, "first_wave": 5, "weight": 0.0,
		"color": Color(0.15, 0.5, 0.5),
		"elite_hp_mult": 3.0,
	},
	"powder_jar": {
		"name": "화약 항아리", "hp": 26.0, "speed": 64.0, "radius": 9.0, "armor": 0.0,
		"dps": 0.0, "explode": 45.0, "cost": 2.0, "scrap": 2, "first_wave": 8, "weight": 0.0,
		"color": Color(0.85, 0.45, 0.25),
	},
	# ---- 지역 3 얼어붙은 설원 전용 ----
	"snowling": {
		"name": "눈덩이", "hp": 22.0, "speed": 38.0, "radius": 10.0, "armor": 0.0,
		"dps": 5.0, "explode": 0.0, "cost": 1.0, "scrap": 1, "first_wave": 1, "weight": 0.0,
		"color": Color(0.92, 0.95, 1.0),
	},
	"ice_wolf": {
		"name": "얼음 늑대", "hp": 10.0, "speed": 90.0, "radius": 8.0, "armor": 0.0,
		"dps": 4.0, "explode": 0.0, "cost": 1.0, "scrap": 1, "first_wave": 2, "weight": 0.0,
		"color": Color(0.7, 0.82, 0.95),
	},
	"mammoth": {
		"name": "새끼 매머드", "hp": 130.0, "speed": 20.0, "radius": 16.0, "armor": 5.0,
		"dps": 13.0, "explode": 0.0, "cost": 4.0, "scrap": 4, "first_wave": 3, "weight": 0.0,
		"color": Color(0.5, 0.34, 0.22),
		"elite_hp_mult": 3.0,
	},
	"frost_wisp": {
		"name": "서리 정령", "hp": 28.0, "speed": 60.0, "radius": 9.0, "armor": 0.0,
		"dps": 0.0, "explode": 40.0, "cost": 2.0, "scrap": 2, "first_wave": 8, "weight": 0.0,
		"color": Color(0.45, 0.85, 1.0),
	},
}

const BOSSES: Dictionary = {
	"slime_king": {
		"name": "거대 슬라임 왕", "speed": 18.0, "radius": 42.0, "armor": 0.0,
		"dps": 25.0, "scrap": 60, "cores": 5, "color": Color(0.3, 0.75, 0.35),
	},
	"carapace_queen": {
		"name": "갑각 여왕", "speed": 14.0, "radius": 50.0, "armor": 8.0,
		"dps": 40.0, "scrap": 150, "cores": 10, "color": Color(0.55, 0.3, 0.55),
	},
	# 체력 50% 아래로 떨어지면 격노해 1.6배 빨라집니다 (run.gd _damage)
	"giant_scorpion": {
		"name": "붉은 전갈", "speed": 20.0, "radius": 40.0, "armor": 2.0,
		"dps": 28.0, "scrap": 60, "cores": 5, "color": Color(0.65, 0.22, 0.16),
	},
	# 7초마다 전갈 무리를 불러냅니다 (run.gd _update_monsters)
	"sand_worm": {
		"name": "모래 군주", "speed": 12.0, "radius": 52.0, "armor": 6.0,
		"dps": 42.0, "scrap": 150, "cores": 10, "color": Color(0.75, 0.58, 0.34),
	},
	# 체력 50% 아래로 떨어지면 몸이 부서지며 눈덩이 무리가 쏟아집니다 (run.gd _damage)
	"big_snowman": {
		"name": "거대 눈사람", "speed": 16.0, "radius": 46.0, "armor": 3.0,
		"dps": 30.0, "scrap": 70, "cores": 6, "color": Color(0.9, 0.94, 1.0),
	},
	# 8초마다 포효해 얼음 늑대 무리를 부릅니다 (run.gd _update_monsters)
	"yeti": {
		"name": "예티", "speed": 15.0, "radius": 54.0, "armor": 7.0,
		"dps": 45.0, "scrap": 170, "cores": 12, "color": Color(0.85, 0.92, 1.0),
	},
}

const ELITE_TRAITS: Array[String] = ["fast", "regen", "rage"]
const ELITE_TRAIT_NAMES: Dictionary = {"fast": "빠름", "regen": "재생", "rage": "분노"}
