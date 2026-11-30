---
name: add-trait
description: Upgrade Cannon에 새 특성(공격력·연사·내구도·고철·확률 같은 숫자만 바꾸는 사소한 패시브 카드)을 추가할 때 사용.
---

# 새 특성 추가하기

## 특성인지 먼저 확인

- **특성** = 사소한 능력치 변경. 숫자만 바꿉니다 (공격력, 연사, 사거리, 내구도, 자동 수리, 치명타, 고철, 코어 확률 등).
- 게임 안에 새 사건이 생기면(처치 시 폭발, 화상, 투사체, 이펙트) 특성이 아니라 **모듈**입니다 → `docs/guides/add-module.md`.
- 특성은 장점과 단점을 함께 주는 것이 기본입니다 (욕심: 고철 +15%, 최대 내구도 -10%). 같은 특성은 최대 3번 겹칩니다 (`CardLibrary.MAX_TRAIT_STACK`).

## 1. 카드

`scripts/data/card_library.gd` 의 `CARDS` 맨 아래 특성 구역에 추가합니다.

```gdscript
{"id": "trait_<이름>", "kind": "trait", "name": "이름", "weight": 2.0, "requires": "",
	"desc": "장점 +N%\n단점 -N%"},
```

대포 전용이면 `"owner": "<대포 id>"` 를 더합니다. 특성은 보통 연구 없이(`requires: ""`) 엽니다.

## 2. 효과 코드 (`scripts/run/run.gd`)

겹친 수는 `trait_count("trait_<이름>")` (0~3) 로 읽고, 한 번당 수치 × 겹친 수로 곱합니다.

| 바꿀 숫자 | 자리 |
|---|---|
| 공격력, 연사, 사거리, 최대 내구도, 자동 수리, 치명타 확률 | `get_stat(id)` 의 해당 `match` 칸 |
| 치명타 피해 | `crit_multiplier()` |
| 고철 획득 | `_kill()` 의 `scrap_mult` |
| 코어 드롭 확률 | `_kill()` 의 `core_chance` |

예 (중탄: 공격력 +20%, 연사 -10%):

```gdscript
"damage":
	v *= 1.0 + 0.2 * trait_count("trait_heavy") - 0.05 * trait_count("trait_trigger")
"fire_rate":
	v *= 1.0 + 0.15 * trait_count("trait_trigger") - 0.1 * trait_count("trait_heavy")
```

- 최대 내구도를 낮추는 특성은 `_apply_card()` 가 현재 내구도를 새 최대치로 잘라 줍니다. 다른 처리는 필요 없습니다.
- 연사는 `cfg.fire_rate_cap` 상한 전에 곱해집니다. 상한을 넘기는 특성이면 상한 뒤에 곱하도록 위치를 정합니다.
- HUD 특성 목록(`run_hud.gd`)은 자동으로 나옵니다. 그림도 필요 없습니다.

## 3. 검증

`docs/guides/verify-content.md` 를 따라 데이터 검사와 봇 30판 비교를 합니다. 특성 하나로 승률이 크게 움직이면 수치가 너무 큰 것입니다.
