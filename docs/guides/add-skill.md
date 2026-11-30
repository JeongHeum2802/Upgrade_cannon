---
name: add-skill
description: Upgrade Cannon에 새 스킬을 추가할 때 사용. 대포의 Q 칸 기본 스킬과 레벨업 카드로 얻는 W·E 스킬(공용 또는 대포 전용) 모두.
---

# 새 스킬 추가하기

스킬 칸은 3개(Q·W·E, 입력 액션 `skill_1..3`)입니다.
- **Q 칸 = 기본 스킬**: 대포마다 하나, 출격할 때 자동으로 들어갑니다 (`ChassisDef.starting_skill`). 카드가 없습니다. 기본 대포는 집중 포격(`barrage`), 레이저 대포는 집중 포격 대신 자체 기본 스킬 광선 확장(`beam_expand`)입니다.
- **W·E 칸 = 카드 스킬**: 레벨업 카드로 얻습니다. 공용(`owner: ""`) 또는 대포 전용(`owner: "<대포 id>"`).

모든 스킬은 "스킬 키"(예: `shockwave`) 하나로 묶입니다. 카드 id 는 반드시 `skill_<스킬 키>` 입니다 (`run.gd` 가 `trim_prefix("skill_")` 로 키를 얻음).

## 1. 스킬 정보

`scripts/data/card_library.gd` 의 `SKILL_INFO` 에 추가합니다.

```gdscript
"<키>": {"name": "이름", "cooldown": 30.0, "desc": "효과 설명"},
```

- `cooldown`: 재사용 대기(초). `cast_skill()` 끝에서 자동으로 걸립니다.
- `desc`: 기본 스킬은 카드가 없으니 꼭 적습니다 (콘텐츠 문서와 설명에 쓰임). 카드 스킬은 카드의 `desc` 를 씁니다.

## 2. 카드 (W·E 카드 스킬만)

`CARDS` 의 스킬 구역에 추가합니다.

```gdscript
{"id": "skill_<키>", "kind": "skill", "name": "이름", "weight": 2.0, "requires": "<연구 id 또는 \"\">", "owner": "", "tags": ["control"],
	"desc": "효과 한두 줄\n(재사용 30초)"},
```

- `requires`: 작업장 연구 id. 지금 공용 스킬은 모두 연구가 필요합니다 (충격파, 오버드라이브 50칩).
- `owner`: 대포 전용이면 대포 id. 전용 스킬 연구는 `"chassis": "chassis_<대포 id>"` 를 적어 대포 해금 뒤에만 살 수 있게 합니다.
- `needs_tags`(선택): 특정 무기에서만 의미가 있으면 (예: 레이저 대상 수를 늘리는 스킬).

## 3. 작업장 연구 (연구가 필요할 때)

`scripts/autoload/meta_state.gd` 의 `WORKSHOP` 에 추가합니다.

```gdscript
{"id": "skill_<키>", "branch": "스킬 연구", "name": "이름", "desc": "이름 스킬 카드 해금",
	"max": 1, "costs": [50]},
```

전용이면 `"chassis": "chassis_<대포 id>"` 를 더합니다 (예: `laser_skill_prism`, 60칩). 작업장 화면은 `branch` 로 칸을 나누니 다른 등록은 필요 없습니다.

## 4. 효과 코드 (`scripts/run/run.gd`)

1. **발동**: `cast_skill()` 의 `match s:` 에 `"<키>":` 를 추가합니다.
   - 즉시 효과(충격파처럼): 그 자리에서 몬스터를 돌며 처리. 반경은 `area(px)` 로.
   - 지속 효과(광선 확장, 오버드라이브처럼): 파일 위쪽 변수 구역(`beam_expand_time` 옆)에 `var <키>_time: float = 0.0` 을 만들고 여기서 시간을 넣습니다.
   - 쓸 수 없는 상황이면 `return` 해서 재사용 대기가 걸리지 않게 합니다 (오버드라이브의 과열 검사 참고).
   - 소리: `Audio.play("overdrive", 음높이)` 처럼 기존 효과음을 음높이만 바꿔 써도 됩니다.
2. **지속 시간 감소**: `_update_skills(dt)` 에 `<키>_time = maxf(0.0, <키>_time - dt)` 를 추가합니다.
3. **효과 적용**: 지속 효과가 영향을 주는 곳에서 `<키>_time > 0.0` 을 검사합니다. 예:
   - 스탯: `get_stat()` (광선 확장의 사거리 +40%)
   - 연사: `current_fire_rate()` (오버드라이브)
   - 무기: `scripts/run/weapons/weapon_*.gd` (프리즘 폭주의 대상 +2, 광선 확장의 관통)
4. **조준 스킬**: 마우스 위치에 쓰는 스킬이면 `skill_needs_aim()` 에 키를 추가합니다 (지금은 `barrage` 만). 시전 위치는 `cast_skill(idx, at)` 의 `at` 입니다.

## 5. 기본 스킬로 쓰기 (Q 칸)

대포의 `.tres` 에 `starting_skill = "<키>"` 를 적습니다. 카드는 만들지 않습니다. 기본 스킬은 집중 포격과 비슷한 가치(재사용 20초 안팎)로 맞춥니다.

## 6. HUD 와 그림

- `scripts/run/run_hud.gd` 의 `SKILL_ART` 에 `"<키>": "skill_<키>"` 를 추가합니다 (스킬 칸 그림 id). 그림이 없으면 칸이 비어 보입니다.
- 지속 중 남은 시간을 보여주려면 `_update_skills()` 의 `beam_expand` 처리(`"발동 %d"`)를 따라 합니다.
- 그림 `assets/ui/icons/icon_skill_<키>.png`: `tools/blender/build_assets.py` 에 그림 함수를 만들고 `SKILL_ICONS` 에 `("skill_<키>", 함수)` 를 추가한 뒤 아이콘을 다시 만듭니다 (`docs/guides/add-chassis.md` 8번의 명령).
- 연구 항목 그림은 `icon_ws_<연구 id>.png` (`WS_ICONS`). 전용 연구에 그림이 없으면 대포 그림을 대신 씁니다.

## 7. 봇과 검증

- `tools/sim/auto_sim.gd` 의 `_use_skills()` 에 `"<키>":` 사용 조건을 추가합니다. 없으면 봇이 스킬을 쓰지 않아 밸런스 점검이 틀립니다. 조건 예: 적이 N마리 이상, 보스 단계(`run.phase == CannonRun.Phase.BOSS`), 내구도가 낮을 때.
- `docs/guides/verify-content.md` 를 따릅니다. 카드 스킬은 봇이 카드를 무작위로 고르므로 판 수를 넉넉히(30판 이상) 돌립니다.
