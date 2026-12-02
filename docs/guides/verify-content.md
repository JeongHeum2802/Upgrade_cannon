---
name: verify-content
description: Upgrade Cannon에 대포·스킬·모듈·특성·맵·몬스터를 추가하거나 고친 뒤 데이터 검사, 효과 작동 시험, 자동 플레이 봇 밸런스 점검, 화면 캡처를 돌릴 때 사용.
---

# 콘텐츠 검증 (공통)

콘텐츠를 추가한 가이드(`docs/guides/add-*.md`)의 마지막 단계에서 이 순서로 확인합니다. 아래 `Godot` 은 사용자 PC의 Godot 4.7.2 실행 파일 경로로 바꿉니다. 모든 명령은 프로젝트 폴더(`project.godot` 있는 곳)에서 실행합니다.

## 1. 데이터 검사와 콘텐츠 문서 다시 만들기 (항상)

```
Godot --headless --path . res://tools/docs/gen_content_tree.tscn
```

- `docs/content_tree.md` 가 데이터에서 다시 만들어집니다. 직접 고치지 마세요.
- 문서 맨 아래 **데이터 검사** 칸을 봅니다 (`tools/docs/gen_content_tree.gd` 의 `_check()`). 잡아 주는 것:
  - 대포의 `evolution_ids` 에 있는데 카드가 없는 진화
  - 카드의 `requires` 가 `MetaState.WORKSHOP` 에 없음
  - 카드의 `owner` 대포가 없음
  - 모듈에 `max_bonus` 가 없음
  - 스킬 카드 `skill_<키>` 의 `<키>` 가 `SKILL_INFO` 에 없음
  - 기본 대포가 아닌 대포의 전용 카드가 3장 미만
- 새 경고가 생기면 고치고 다시 돌립니다. 이미 있던 경고(예: 레이저 전용 카드 2장)는 사용자에게 알려만 줍니다.

## 2. 모듈 증폭 작동 시험 (모듈을 건드렸을 때)

```
Godot --headless --path . res://tools/sim/module_test.tscn
```

- 대포별로 모든 모듈을 5단계로 놓고 25초 돌려, 증폭 효과가 실제로 일어난 횟수를 출력합니다. 0이면 작동하지 않는 것입니다.
- 새 모듈을 넣었으면 `tools/sim/module_test.gd` 의 `run.modules = {...}` 에 그 모듈을 넣고, 증폭 효과를 세는 카운터와 `print` 를 추가합니다.

## 3. 자동 플레이 봇 밸런스 점검 (항상)

```
Godot --headless --path . res://tools/sim/auto_sim.tscn -- runs=30 policy=balanced seed=1 chassis=basic region=grassland out=sim_out/<이름>
python tools/sim/summary.py sim_out/<이름> [sim_out/<비교할 폴더> ...]
```

- 옵션: `runs` 판 수, `policy` (balanced 고르게 / dps 공격 위주 / cheap 가장 싼 것), `seed`, `chassis` (대포 id), `region` (지역 id), `meta` (작업장 강해지기 단계, 기본 0), `delay` (구매 반응 시간, 기본 0.5초), `research` (`all` 이면 모듈·스킬 연구를 모두 산 상태), `stress` (시작 직후 슬라임 N마리).
- 한 판에 약 0.3초. 저장 데이터는 건드리지 않습니다. `sim_out/` 은 git 에 올리지 않습니다.
- 봇은 대포를 `MetaState.levels["chassis_" + 대포 id] = 1` 로 해금합니다. 그래서 대포의 `unlock_id` 는 반드시 `chassis_<대포 id>` 로 짓습니다.
- 봇은 카드를 무작위로 고르고, 스킬은 `tools/sim/auto_sim.gd` 의 `_use_skills()` 에 적힌 것만 씁니다. **새 스킬은 여기에 사용 조건을 추가해야 봇이 씁니다**.
- 스킬과 모듈 카드는 대부분 작업장 연구가 필요합니다. 기본 봇은 연구가 없는 상태라 이런 카드가 안 나옵니다. 새 카드의 밸런스를 보려면 `research=all` (모듈·스킬 연구를 모두 산 상태)로도 돌려 비교합니다.
- 비교 기준 (2026-11-29 기록, 메타 0, balanced):

  | 조건 | 승률 | 강화 간격 | 진화 시점 |
  |---|---|---|---|
  | 기본 대포 · 초원 (`r7c`, 30판) | 83% | 14.6초 | 5.0분 |
  | 기본 대포 · 초원 (`mx_basic`, 20판) | 80% | 14.7초 | 5.0분 |
  | 레이저 대포 · 초원 (`mx_laser`, 20판) | 70% | 14.6초 | 5.1분 |
  | 기본 대포 · 모래 유적 (`desert2`, 30판, 2026-12-02) | 53% | 13.0초 | 3.9분 |
  | 기본 대포 · 얼어붙은 설원 (`winter1`, 30판, 2026-12-02) | 33% (바꾸기 전 20%) | 11.0초 | 3.3분 |

- 같은 `seed` 와 `runs` 로 바꾸기 전과 후를 돌려 비교합니다. 목표: 강화 간격 약 15초, 진화 약 5분 유지. 승률이 크게(대략 10%p 넘게) 달라지면 수치를 조정하거나 사용자에게 알리고 판단을 받습니다.
- `summary.py` 의 `causes` 는 진 판에서 대포에 붙어 있던 적 종류입니다. 새 몬스터가 사망 원인 1위로 몰리면 너무 센 것입니다.

## 4. 화면 확인 (그림, 아이콘, 모델, HUD 를 건드렸을 때)

```
Godot --path . res://tools/preview/capture.tscn -- 출력.png [yaw] [pitch] [거리] [boss|clean] [지역 id]
Godot --path . res://tools/preview/ui_capture.tscn -- <base|workshop|run|cards|evolution|result> 출력.png
```

- `capture` 는 몬스터 종류들을 대포 주변에 놓고 찍습니다 (종류 목록은 `tools/preview/capture.gd` 의 `kinds`). 새 몬스터를 보려면 이 목록에 넣습니다.
- 헤드리스가 아니라 창이 떠야 찍힙니다. 찍은 그림은 직접 열어 보고 사용자에게 보여줍니다.
- 소리를 추가했으면: `Godot --headless --path . res://tools/preview/audio_check.tscn`

## 5. 문서 정리

- `README.md` 의 "들어간 것" 표나 해당 절에 한 줄 반영합니다 (밸런스를 바꿨으면 봇 결과 한 줄도).
- 1번을 다시 돌려 `docs/content_tree.md` 를 최신으로 둡니다.
- 사용자에게는 무엇을 넣었는지, 봇 결과(바꾸기 전과 후 숫자), 남은 경고를 짧게 보고합니다.
