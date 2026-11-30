class_name RegionTable
extends RefCounted
## 지역(맵) 정의. 지역을 늘리려면 REGIONS 에 항목을 하나 추가하면 됩니다.
## 지금은 맵 확장 구조만 열어 둔 단계라 지역 2·3은 지역 1의 몬스터·모델·배경을 색과 수치만 바꿔 재사용합니다.
##
## 항목
##   id, name, desc            표시용
##   mult                      몬스터 체력·위협 예산 배율 (기존 balance 의 region_mult 자리)
##   chip_mult                 기술 칩 정산 배율
##   weights                   몬스터 등장 가중치 덮어쓰기 (없는 종류는 MonsterTable 기본값)
##   first_wave                몬스터 첫 등장 웨이브 덮어쓰기
##   mid_boss, region_boss     웨이브 10 / 20 보스 id (MonsterTable.BOSSES)
##   requires                  이 지역을 열려면 클리어해야 하는 지역 id ("" 이면 처음부터)
##   ground                    바닥 그라디언트 색 4개 (어두움 → 밝음 → 흙)
##   sky_top, sky_horizon      하늘색, fog 안개색, sun 햇빛색
##   props                     소품 비율 {"tree_round", "tree_pine", "bush"} 가중치, rocks 바위 수 배율, grass 풀·꽃 수 배율

const REGIONS: Array[Dictionary] = [
	{
		"id": "grassland", "name": "초원", "desc": "슬라임과 좀비가 몰려오는 첫 지역. 모든 것의 기준.",
		"mult": 1.0, "chip_mult": 1.0,
		"weights": {}, "first_wave": {},
		"mid_boss": "slime_king", "region_boss": "carapace_queen", "requires": "",
		"ground": [Color(0.27, 0.39, 0.14), Color(0.35, 0.47, 0.17), Color(0.43, 0.54, 0.21), Color(0.53, 0.49, 0.28)],
		"sky_top": Color(0.32, 0.56, 0.9), "sky_horizon": Color(0.78, 0.87, 0.95),
		"fog": Color(0.74, 0.84, 0.94), "sun": Color(1.0, 0.95, 0.86),
		"props": {"tree_round": 3.0, "tree_pine": 1.0, "bush": 2.0}, "rocks": 1.0,
	},
	{
		"id": "dusk_forest", "name": "황혼의 숲", "desc": "해 질 녘 침엽수림. 러너와 마법사가 일찍, 더 많이 나옵니다.",
		"mult": 1.3, "chip_mult": 1.5,
		"weights": {"runner": 9.0, "bomber": 4.0}, "first_wave": {"bomber": 6},
		"mid_boss": "slime_king", "region_boss": "carapace_queen", "requires": "grassland",
		"ground": [Color(0.17, 0.27, 0.13), Color(0.24, 0.33, 0.15), Color(0.33, 0.38, 0.18), Color(0.45, 0.36, 0.24)],
		"sky_top": Color(0.32, 0.27, 0.52), "sky_horizon": Color(0.98, 0.62, 0.4),
		"fog": Color(0.8, 0.55, 0.45), "sun": Color(1.0, 0.7, 0.45),
		"props": {"tree_round": 1.0, "tree_pine": 5.0, "bush": 1.5}, "rocks": 0.8,
	},
	{
		"id": "crystal_canyon", "name": "수정 협곡", "desc": "바위투성이 협곡. 단단한 골렘이 웨이브 3부터 몰려옵니다.",
		"mult": 1.7, "chip_mult": 2.2,
		"weights": {"beetle": 7.0, "slime": 6.0}, "first_wave": {"beetle": 3, "bomber": 8},
		"mid_boss": "carapace_queen", "region_boss": "carapace_queen", "requires": "dusk_forest",
		"ground": [Color(0.36, 0.36, 0.4), Color(0.45, 0.45, 0.5), Color(0.55, 0.53, 0.56), Color(0.5, 0.42, 0.5)],
		"sky_top": Color(0.2, 0.3, 0.6), "sky_horizon": Color(0.65, 0.78, 0.95),
		"fog": Color(0.6, 0.68, 0.85), "sun": Color(0.9, 0.95, 1.0),
		"props": {"tree_round": 0.3, "tree_pine": 1.0, "bush": 0.3}, "rocks": 4.0, "grass": 0.25,
	},
]


static func all() -> Array[Dictionary]:
	return REGIONS


static func find(id: String) -> Dictionary:
	for r in REGIONS:
		if r["id"] == id:
			return r
	return REGIONS[0]


static func index_of(id: String) -> int:
	for i in REGIONS.size():
		if REGIONS[i]["id"] == id:
			return i
	return 0


## 몬스터 종류의 이 지역 등장 가중치와 첫 웨이브
static func weight(region: Dictionary, kind: String) -> float:
	return float((region["weights"] as Dictionary).get(kind, MonsterTable.DEFS[kind]["weight"]))


static func first_wave(region: Dictionary, kind: String) -> int:
	return int((region["first_wave"] as Dictionary).get(kind, MonsterTable.DEFS[kind]["first_wave"]))
