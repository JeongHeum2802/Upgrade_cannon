---
name: add-region
description: Upgrade Cannon에 새 맵(지역)을 추가할 때 사용. 난이도 배율, 몬스터 구성, 보스, 해금 순서, 바닥·하늘 색, 소품, 로비 배경 그림, 봇 승률 점검.
---

# 새 맵(지역) 추가하기

지역 하나 = `scripts/data/region_table.gd` 의 `REGIONS` 항목 하나. 기지 화면의 ◀ ▶ 와 런 화면은 이 표만 읽으므로 다른 등록은 필요 없습니다. 런 구조(웨이브 20개, 웨이브 10 중간 보스, 웨이브 20 지역 보스)는 모든 지역이 같습니다.

## 1. 지역 항목

`REGIONS` 끝에 추가합니다 (배열 순서 = 기지에서 넘기는 순서).

```gdscript
{
	"id": "<id>", "name": "이름", "desc": "기지에 나오는 한 줄 설명",
	"mult": 2.2, "chip_mult": 3.0,
	"weights": {"bomber": 6.0}, "first_wave": {"bomber": 4},
	"mid_boss": "slime_king", "region_boss": "carapace_queen", "requires": "crystal_canyon",
	"ground": [Color(...), Color(...), Color(...), Color(...)],
	"sky_top": Color(...), "sky_horizon": Color(...),
	"fog": Color(...), "sun": Color(...),
	"props": {"tree_round": 1.0, "tree_pine": 1.0, "bush": 1.0}, "rocks": 1.0, "grass": 1.0,
},
```

| 필드 | 뜻 |
|---|---|
| `id` | 지역 id. 저장 파일(`selected_region`, `cleared_regions`)에 남으니 바꾸지 않음 |
| `mult` | 몬스터 체력과 위협 예산 배율. 지금: 초원 1.0, 모래 유적 1.3, 얼어붙은 설원 1.7 |
| `chip_mult` | 기술 칩 정산 배율. 지금: 1.0 / 1.5 / 2.2 |
| `weights` | 몬스터 등장 가중치 덮어쓰기 (`MonsterTable.DEFS` 의 키만). 없는 종류는 기본값 |
| `first_wave` | 몬스터 첫 등장 웨이브 덮어쓰기 |
| `mid_boss`, `region_boss` | 웨이브 10 / 20 보스 id (`MonsterTable.BOSSES` 의 키) |
| `requires` | 이 지역을 열려면 클리어해야 하는 지역 id. 보통 바로 앞 지역 |
| `ground` | 바닥 그라디언트 색 4개 (어두움 → 밝음 → 흙) |
| `sky_top`, `sky_horizon`, `fog`, `sun` | 하늘, 지평선, 안개, 햇빛 색 |
| `props` | 들판 바깥 소품 비율. 키는 `assets/models/<키>.glb` 모델 이름 (지금 `tree_round`, `tree_pine`, `bush`) |
| `rocks`, `grass` | 바위 수, 풀·꽃 수 배율 (기본 1.0) |
| `backdrop`, `landmark` | 먼 배경 모델 (기본 `mountain`), 랜드마크 모델 (기본 `castle`, `""` 이면 없음). 모래 유적은 `mesa`, `pyramid` |
| `grass_model`, `flower_model` | 바닥에 깔리는 풀·꽃 모델 (기본 `grass`, `flower`, `""` 이면 없음) |
| `sky_ground` | 지평선 아래 하늘색 (선택, 기본 초록빛) |
| `music`, `boss_music` | 전투·보스 배경음 이름 (`assets/audio/music/<이름>.wav`, 기본 `battle`, `boss`). 새 곡은 `tools/audio/make_sounds.py` 에서 합성하고, `.import` 의 `edit/loop_mode=2` 로 반복을 켜고, `audio.gd` 의 `MUSIC_DB` 에 음량을 넣음 |

## 2. 이 지역만의 몬스터·보스·소품 (필요할 때)

- 새 몬스터나 보스는 `docs/guides/add-monster.md` 로 먼저 만들고 여기서 `weights` / `mid_boss` / `region_boss` 로 끼웁니다.
- 이 지역에만 나오는 몬스터: `MonsterTable.DEFS` 에서 기본 `weight` 를 `0.0` 으로 두고, 이 지역 `weights` 에서만 값을 줍니다.
- 새 소품 모델: `tools/blender/build_assets.py` 에 `build_<이름>()` 을 만들어 `export("<이름>")` 하고, 맨 아래 모델 목록(`for fn in (...)`)에 추가한 뒤 Blender 로 다시 만듭니다. 그다음 `props` 에 `"<이름>": 가중치` 를 넣으면 됩니다.

## 3. 로비 배경 그림

기지·작업장 배경은 지역마다 따로 찍은 그림이고, 없으면 `assets/ui/lobby_bg.png` 를 씁니다.

```
Godot --path . res://tools/preview/capture.tscn -- assets/ui/lobby_bg_<id>.png 8 12 27 clean <id>
```

찍은 그림을 열어 확인하고, 사용자에게 보여줍니다.

## 4. 검증

- `docs/guides/verify-content.md` 를 따릅니다. 봇은 `region=<id>` 로 고릅니다 (봇은 모든 지역을 해금한 상태로 돌림).
- 비교 기준 (메타 0, 기본 대포): 초원 약 83%, 모래 유적 약 53%, 얼어붙은 설원 약 33%. 뒤 지역일수록 메타 강화 없이는 어려워지는 것이 의도입니다. 새 지역의 목표 승률은 사용자와 정하고, 결과 숫자를 보고합니다.
- `ui_capture.tscn -- base 출력.png` 로 기지 화면에서 지역 이름·설명이 잘 나오는지 봅니다. 디버그 버튼 "지역 해금"으로 잠긴 지역도 열 수 있습니다.
- `README.md` 의 "지역(맵) 추가하기" 절과 "들어간 것" 표에 한 줄 반영합니다.
