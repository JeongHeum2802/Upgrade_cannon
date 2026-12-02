class_name RegionTable
extends RefCounted
## 지역(맵) 정의. 지역을 늘리려면 REGIONS 에 항목을 하나 추가하면 됩니다.
## 지역 2(모래 유적)와 지역 3(얼어붙은 설원)은 전용 몬스터·보스·소품·배경음을 씁니다.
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
##   sky_top, sky_horizon      하늘색, fog 안개색, sun 햇빛색, sky_ground 지평선 아래 하늘색 (선택)
##   props                     소품 비율 {모델 이름: 가중치}, rocks 바위 수 배율, grass 풀·꽃 수 배율
##   backdrop, landmark        먼 배경 모델 (기본 mountain) 과 랜드마크 모델 (기본 castle, "" 이면 없음)
##   grass_model, flower_model 바닥에 깔리는 풀과 꽃 모델 (기본 grass, flower, "" 이면 없음)
##   music, boss_music         전투·보스 배경음 이름 (assets/audio/music/<이름>.wav, 기본 battle, boss)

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
		# id 는 저장 파일 호환 때문에 예전 이름(황혼의 숲) 그대로 둡니다.
		"id": "dusk_forest", "name": "모래 유적", "desc": "뜨거운 사막의 옛 유적. 전갈 떼와 화약 항아리, 모래 군주가 기다립니다.",
		"mult": 1.3, "chip_mult": 1.5,
		"weights": {"slime": 0.0, "runner": 0.0, "beetle": 0.0, "bomber": 0.0,
			"cactling": 10.0, "scorpion": 8.0, "scarab": 3.0, "powder_jar": 3.5},
		"first_wave": {},
		"mid_boss": "giant_scorpion", "region_boss": "sand_worm", "requires": "grassland",
		"ground": [Color(0.62, 0.46, 0.27), Color(0.74, 0.58, 0.35), Color(0.83, 0.68, 0.43), Color(0.7, 0.5, 0.32)],
		"sky_top": Color(0.3, 0.55, 0.88), "sky_horizon": Color(0.98, 0.86, 0.66),
		"fog": Color(0.95, 0.84, 0.66), "sun": Color(1.0, 0.92, 0.75), "sky_ground": Color(0.9, 0.78, 0.56),
		"props": {"cactus": 3.0, "ruin_pillar": 1.5}, "rocks": 0.7, "grass": 0.2,
		"backdrop": "mesa", "landmark": "pyramid", "grass_model": "dry_grass", "flower_model": "pebble",
		"music": "battle_desert", "boss_music": "boss_desert",
	},
	{
		# id 는 저장 파일 호환 때문에 예전 이름(수정 협곡) 그대로 둡니다.
		"id": "crystal_canyon", "name": "얼어붙은 설원", "desc": "눈보라 치는 설원. 매머드가 일찍 몰려오고 예티가 늑대 떼를 부릅니다.",
		"mult": 1.7, "chip_mult": 2.2,
		"weights": {"slime": 0.0, "runner": 0.0, "beetle": 0.0, "bomber": 0.0,
			"snowling": 7.0, "ice_wolf": 6.0, "mammoth": 6.0, "frost_wisp": 3.0},
		"first_wave": {},
		"mid_boss": "big_snowman", "region_boss": "yeti", "requires": "dusk_forest",
		"ground": [Color(0.6, 0.68, 0.79), Color(0.7, 0.77, 0.87), Color(0.79, 0.85, 0.93), Color(0.58, 0.62, 0.7)],
		"sky_top": Color(0.42, 0.56, 0.82), "sky_horizon": Color(0.86, 0.91, 0.98),
		"fog": Color(0.85, 0.9, 0.97), "sun": Color(0.95, 0.97, 1.0), "sky_ground": Color(0.85, 0.9, 0.96),
		"props": {"snowy_pine": 4.0, "ice_spike": 1.2, "snow_drift": 1.5}, "rocks": 0.5, "grass": 0.2,
		"backdrop": "glacier", "landmark": "ice_castle", "grass_model": "frost_grass", "flower_model": "ice_shard",
		"music": "battle_winter", "boss_music": "boss_winter",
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
