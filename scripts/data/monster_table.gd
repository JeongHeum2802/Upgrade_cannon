class_name MonsterTable
extends RefCounted
## 지역 1(초원) 몬스터 정의. HP와 드롭은 지역 1, 웨이브 1 기준입니다.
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
}

const ELITE_TRAITS: Array[String] = ["fast", "regen", "rage"]
const ELITE_TRAIT_NAMES: Dictionary = {"fast": "빠름", "regen": "재생", "rage": "분노"}
