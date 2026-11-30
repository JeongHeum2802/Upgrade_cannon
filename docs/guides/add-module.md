---
name: add-module
description: Upgrade Cannon에 새 모듈(처치 시 폭발, 화상, 번개처럼 게임 안에 눈에 보이는 액티브 효과를 만드는 카드)을 추가할 때 사용. 공용 모듈과 대포 전용 모듈 모두.
---

# 새 모듈 추가하기

## 모듈인지 먼저 확인

- **모듈** = 게임 안에 눈에 보이는 액티브 효과가 생기는 것. 새 사건(추가 피해, 폭발, 투사체, 상태 이상, 이펙트)을 만듭니다. 예: 처치 시 폭발(연쇄 폭발), 화상, 둔화, 연쇄 번개, 파편.
- 숫자만 바꾸는 것(공격력 +%, 고철 +%, 확률 2배 등)은 **특성**입니다 → `docs/guides/add-trait.md`.

## 모듈 규칙

- 모듈 칸: 시작 2칸, Lv 36·72 에 1칸씩, 최대 4칸 (`data/balance.tres` 의 `module_slots_start = 2`, `module_slot_levels = [36, 72]`).
- 같은 모듈을 다시 고르면 칸을 더 쓰지 않고 단계가 오릅니다. 최대 5단계 (`CardLibrary.MAX_MODULE_LEVEL`).
- **5단계 증폭 필수**: 5단계가 되면 단계 수치 외에 새 효과(`max_bonus`)가 하나 더 켜집니다. 없으면 데이터 검사가 경고합니다.
- 모듈 카드는 레벨업 카드와 휴식 시간 모듈 상점(코어 3개)에서 나옵니다.

## 1. 카드

`scripts/data/card_library.gd` 의 `CARDS` 모듈 구역에 추가합니다.

```gdscript
{"id": "mod_<이름>", "kind": "module", "name": "이름", "weight": 3.0, "requires": "", "owner": "", "needs_tags": ["hits"], "tags": ["area"],
	"desc": "명중 시 ~\n(피해 40% + 단계당 10%)",
	"max_bonus": "증폭 이름: 5단계에 켜지는 효과 한 줄"},
```

| 필드 | 뜻 |
|---|---|
| `weight` | 뽑힐 가중치. 모듈은 3.0 |
| `requires` | 작업장 연구 id. `""` 이면 처음부터 (공용) / 대포 해금 시 바로 (전용) |
| `owner` | `""` 공용, 대포 id 전용 |
| `needs_tags` | 명중할 때 터지는 효과는 `["hits"]` (명중 판정 없는 무기엔 안 나옴). 탄환 전용이면 `["projectile"]`, 레이저 전용이면 `owner` 로 |
| `tags` | 분류: `dot`, `control`, `area`, `beam`, `projectile` 등 |
| `desc` | 단계별 수치를 코드 공식과 똑같이 |
| `max_bonus` | `"증폭 이름: 설명"` 형식 |

## 2. 효과 코드 (`scripts/run/run.gd`)

단계는 `module_level("mod_<이름>")` (0 = 없음), 5단계 여부는 `module_maxed("mod_<이름>")` 로 읽습니다. 넣을 자리:

| 언제 | 어디에 | 예시 |
|---|---|---|
| 명중할 때 | `_apply_on_hit(m, dmg)` | 화염탄, 냉각 코일, 연쇄 번개 |
| 처치할 때 | `_kill(m, proc)` 안, `_proc_guard = true` 와 `_proc_guard = false` 사이 | 연쇄 폭발, 분열탄, 불길 번짐 |
| 매 프레임 몬스터마다 | `_update_monsters(dt)` | 화상 피해, 빙결 시간 |
| 무기 자체를 바꿀 때 (전용 모듈) | `scripts/run/weapons/weapon_*.gd` | 굴절 렌즈 (`weapon_laser.gd` 의 `ramp_max`) |

주의할 점:
- **무한 연쇄 막기**: 모듈이 만든 피해로 또 모듈이 터지지 않게 합니다. `_kill` 의 처치 효과는 `_proc_guard` 안에 둡니다. 모듈이 만든 폭발은 `_explode(..., primary=false)` 로 불러 명중 효과가 다시 터지지 않게 합니다. 2차 피해를 `_damage(o, 피해, false, true, true)` 로 주면 처치 효과는 일어나지만 `_proc_guard` 가 막아 줍니다.
- 자기 연쇄가 필요하면 깊이를 셉니다 (연쇄 폭발의 `_boom(pos, depth)`, 분열탄의 `split_gen`).
- 반경은 `area(px)`, 투사체 속도는 `cfg.bullet_speed_mult` 를 곱합니다.
- 몬스터에 새 상태가 필요하면 `class Monster` 에 변수를 추가합니다 (예: `burn_time`, `frost_hits`, `frozen_time`). 보스에게 안 통하게 하려면 `m.boss == ""` 검사.
- 이펙트: `_add_fx("ring"|"bolt"|"beam", pos, 반경, 수명, 색, 끝점)`, 글씨: `_add_float(pos, "텍스트", 색)`.
- 5단계가 되는 순간의 "증폭!" 표시와 소리는 `_apply_card()` 가 알아서 합니다.
- 상태 색조를 화면에 보이려면 `scripts/run/run_view_3d.gd` 의 `_update_monsters()` 에서 `tint` 를 정하는 부분에 추가합니다 (빙결, 화상, 둔화 색조 참고).

## 3. 작업장 연구 (연구가 필요할 때)

`scripts/autoload/meta_state.gd` 의 `WORKSHOP`:

```gdscript
{"id": "module_<이름>", "branch": "모듈 연구", "name": "이름", "desc": "이름 모듈 카드 해금",
	"max": 1, "costs": [40]},
```

전용이면 `"chassis": "chassis_<대포 id>"` 추가.

## 4. 그림

- 모듈 아이콘 `assets/ui/icons/icon_mod_<이름>.png` (HUD 모듈 목록과 카드에 씀). `tools/blender/build_assets.py` 에 그림 함수를 만들고 `MOD_ICONS` 에 `("mod_<이름>", 함수)` 를 추가한 뒤 아이콘을 다시 만듭니다:
  `blender --background --factory-startup --python tools/blender/build_assets.py -- --icons <임시 폴더>` → `python tools/ui/outline_icons.py <임시 폴더> assets/ui/icons`
- 작업장 그림을 그대로 쓰고 싶을 때만 `scripts/ui/ui_theme.gd` 의 `module_icon_id()` 에 예외를 둡니다 (분열탄이 그렇게 함).
- 연구 항목 그림은 `icon_ws_<연구 id>.png` (`WS_ICONS`).

## 5. 검증

- `tools/sim/module_test.gd` 에 새 모듈을 5단계로 넣고, 증폭 효과가 일어난 횟수를 세어 출력하게 합니다. 실행해서 0이 아닌지 봅니다.
- `docs/guides/verify-content.md` 를 따라 데이터 검사와 봇 30판 비교를 합니다. 모듈은 봇이 카드를 무작위로 고르니 비교는 같은 seed 로.
