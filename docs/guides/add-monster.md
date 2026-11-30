---
name: add-monster
description: Upgrade Cannon에 새 일반 몬스터나 보스를 추가할 때 사용. 수치 표, 특수 행동 코드, 3D 모델(Blender 스크립트), 화면 매핑과 애니메이션, 죽는 소리, 지역 배치, 봇 점검.
---

# 새 몬스터·보스 추가하기

몬스터는 노드가 아니라 `CannonRun.Monster` 데이터와 종류별 MultiMesh 로 처리합니다. 새 종류 = 표 한 줄 + 모델 + 화면 매핑.

## 1. 수치 (`scripts/data/monster_table.gd`)

### 일반 몬스터: `DEFS`

```gdscript
"<kind>": {
	"name": "이름", "hp": 30.0, "speed": 50.0, "radius": 10.0, "armor": 0.0,
	"dps": 5.0, "explode": 0.0, "cost": 2.0, "scrap": 2, "first_wave": 8, "weight": 3.0,
	"color": Color(...),
},
```

| 필드 | 뜻 |
|---|---|
| `hp` | 지역 1, 웨이브 1 기준 체력. 웨이브마다 `hp_growth`(1.10)ⁿ, 지역 `mult` 가 곱해짐 |
| `speed` | px/초. 실제로는 `monster_speed_mult`(2.5) 가 곱해짐 |
| `radius` | 판정 반경. 실제로는 `monster_size_mult`(2.4) 가 곱해지고 화면도 이 크기로 그림 |
| `armor` | 한 대당 빼는 피해 (최소 20%는 들어감) |
| `dps` | 대포에 붙었을 때 초당 피해 |
| `explode` | 0 보다 크면 대포에 닿을 때 이만큼 피해를 주고 자폭 (드롭 없음) |
| `cost` | 위협 예산 비용. 비쌀수록 적게 나옴 |
| `scrap` | 처치 시 고철 |
| `first_wave`, `weight` | 첫 등장 웨이브와 등장 가중치 (지역 표에서 덮어쓸 수 있음) |
| `elite_hp_mult` (선택) | 이 종류만 엘리트 체력 배율을 따로 (기본 `balance.tres` 의 7). 원래 단단한 몬스터는 낮게 (갑각충 3) |

알아 둘 것:
- 일반 몬스터는 "무리"로 나옵니다: 수는 웨이브 1의 2배에서 웨이브 20의 14배까지 늘고, 한 마리당 체력 ×0.62, 장갑 ×√0.62, 접촉·자폭 피해 ×0.35, 고철도 나눠집니다 (`balance.tres` 의 `horde_*`). 표 값은 이걸 곱하기 전입니다.
- 엘리트는 웨이브 6부터 같은 종류에 특성(빠름·재생·분노)을 붙여 나옵니다. 웨이브 5·15 엘리트 무리는 그 웨이브에 처음 나오는 종류를 빼고 고릅니다. 따로 할 일은 없습니다.
- 특정 지역에만 나오게 하려면 `weight` 를 `0.0` 으로 두고 지역 표(`region_table.gd`)의 `weights` 에서만 값을 줍니다.

### 보스: `BOSSES`

```gdscript
"<boss_id>": {
	"name": "이름", "speed": 16.0, "radius": 45.0, "armor": 4.0,
	"dps": 30.0, "scrap": 100, "cores": 8, "color": Color(...),
},
```

- 체력은 표가 아니라 `balance.tres` 의 `mid_boss_hp`(1800) / `region_boss_hp`(10000) × 지역 `mult` 입니다.
- 보스 반경에는 `monster_size_mult` 가 곱해지지 않습니다.
- 지역 표의 `mid_boss` / `region_boss` 에 id 를 넣어야 나옵니다 (`docs/guides/add-region.md`).

## 2. 특수 행동 (`scripts/run/run.gd`, 필요할 때만)

종류나 보스 id 로 검사합니다. 기존 예:
- 움직이는 동안 (소환, 재생): `_update_monsters(dt)` 의 `if m.boss == "carapace_queen":` (8초마다 갑각충 소환)
- 맞았을 때 (분열): `_damage()` 의 `if m.boss == "slime_king" and not m.split_done ...` (체력 50%에 슬라임으로 분열)
- 몬스터마다 상태가 필요하면 `class Monster` 에 변수를 추가 (`summon_timer`, `split_done` 처럼).
- 소환·분열 수는 무리 배수에 맞춰 늘립니다: `int(round(N * maxf(1.0, horde_mult() * 0.5)))`.
- 새로 만드는 몬스터는 `_spawn_monster(kind, elite, pos)` 로 (바로 넣지 말고 이 함수가 대기열에 넣음).

## 3. 3D 모델 (`tools/blender/build_assets.py`)

1. `build_<이름>()` 함수를 만듭니다. `part()` 로 기본 도형을 쌓고, 빛나는 부분은 `glow=True`, 마지막에 `export("<모델 이름>")`. 로우폴리 + 정점 색 스타일을 지킵니다 (`build_slime`, `build_golem` 참고). 모델의 앞은 +Z 방향, 크기는 반경 1 안팎.
2. 파일 맨 아래 모델 목록 `for fn in (build_slime, ...)` 에 추가합니다.
3. 다시 만들기 (결과 `assets/models/<모델 이름>.glb`, 에디터로 돌아오면 자동 임포트):
   `"C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python tools/blender/build_assets.py`

## 4. 화면 매핑 (`scripts/run/run_view_3d.gd`)

- `MONSTER_MODELS` 에 `"<kind 또는 boss_id>": "<모델 이름>"` 추가. 없으면 슬라임 모델로 그려집니다.
- `MONSTER_ANIM` 에 움직임 추가: `bounce`(통통), `waddle`(뒤뚱), `stomp`(쿵쿵), `hover`(둥실).
- 모델이 판정보다 작아 보이면 `MONSTER_VIS_SCALE` 에 그리기 배율 (러너 1.3, 폭탄벌레 1.2). 판정은 바뀌지 않습니다.
- 모델 매핑을 바꿨으면 `README.md` 의 "몬스터 매핑" 줄도 고칩니다.

## 5. 소리

- 죽는 소리: `scripts/autoload/audio.gd` 의 `DEATH_SOUNDS` 에 `"<kind>": "die_<…>"` 추가 (기존 `die_slime`, `die_zombie`, `die_golem`, `die_mage` 를 재사용해도 됨).
- 새 효과음이 필요하면 `tools/audio/make_sounds.py` 의 `make_sfx()` 에 `sfx("<이름>", 파형)` 을 추가하고 `python tools/audio/make_sounds.py` 로 다시 만든 뒤, `audio.gd` 의 `SFX` 표에 `[음량 dB, 최소 간격, 음높이 흔들림, 동시 재생 수, 버스]` 를 추가합니다. 몬스터 소리는 수백 마리가 동시에 나므로 최소 간격을 꼭 둡니다.

## 6. 검증

- `tools/preview/capture.gd` 의 `kinds` 목록에 새 종류를 넣고 `capture.tscn` 으로 찍어 모델 크기·색·움직임을 봅니다. 보스는 같은 파일에서 `_spawn_boss("slime_king")`, `_spawn_boss("carapace_queen")` 로 직접 놓으니 새 보스도 여기에 한 줄 추가합니다 (다섯 번째 인자 `boss` 를 주면 카메라가 마지막에 놓은 보스를 봄).
- `docs/guides/verify-content.md` 의 봇 점검. `summary.py` 의 사망 원인(`causes`)에 새 몬스터가 몰리면 너무 센 것입니다 (예전에 엘리트 갑각충이 그래서 체력 배율을 낮췄음).
- 웨이브별로 보려면 `python tools/sim/waves.py sim_out/<이름>`.
