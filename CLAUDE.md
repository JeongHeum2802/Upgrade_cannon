# Upgrade Cannon: 에이전트 안내

Godot 4.7.2, GDScript. 고정 포탑 서바이벌 로그라이크. 전체 설명은 `README.md`, 지금 들어간 콘텐츠 목록은 `docs/content_tree.md`(자동 생성)에 있습니다.

## 구조는 고정, 할 일은 콘텐츠 확장

런 구조(웨이브, 카드, 스탯, 메타, 화면)는 확정된 상태입니다. 새 시스템을 만들지 말고, 아래 표의 정해진 자리에 데이터와 효과 코드를 끼워 넣으세요. 구조를 바꿔야 할 것 같으면 먼저 사용자에게 물어봅니다.

## 콘텐츠를 추가할 때는 해당 가이드를 먼저 읽기

작업을 시작하기 전에 아래 표에서 맞는 가이드 파일을 **끝까지 읽고** 그 순서대로 진행합니다. 여러 종류를 함께 추가하면(예: 새 대포 + 전용 모듈) 해당 가이드를 모두 읽습니다.

| 추가할 것 | 가이드 | 핵심 파일 |
|---|---|---|
| 대포 (차체, 진화, 무기 방식) | [`docs/guides/add-chassis.md`](docs/guides/add-chassis.md) | `data/chassis/*.tres`, `scripts/data/chassis_def.gd`, `scripts/run/weapons/` |
| 스킬 (Q 기본 스킬, W·E 카드 스킬) | [`docs/guides/add-skill.md`](docs/guides/add-skill.md) | `card_library.gd` 의 `SKILL_INFO`, `run.gd` 의 `cast_skill()` |
| 모듈 (눈에 보이는 액티브 효과) | [`docs/guides/add-module.md`](docs/guides/add-module.md) | `card_library.gd`, `run.gd` 의 `_apply_on_hit()` / `_kill()` |
| 특성 (숫자만 바꾸는 패시브) | [`docs/guides/add-trait.md`](docs/guides/add-trait.md) | `card_library.gd`, `run.gd` 의 `get_stat()` |
| 맵 (지역) | [`docs/guides/add-region.md`](docs/guides/add-region.md) | `scripts/data/region_table.gd` |
| 몬스터와 보스 | [`docs/guides/add-monster.md`](docs/guides/add-monster.md) | `scripts/data/monster_table.gd`, `run_view_3d.gd`, `tools/blender/build_assets.py` |
| 추가한 뒤 검증 (공통) | [`docs/guides/verify-content.md`](docs/guides/verify-content.md) | `tools/docs/`, `tools/sim/`, `tools/preview/` |

## 꼭 지킬 규칙

- **특성과 모듈의 구분**: 특성은 사소한 능력치 변경입니다(공격력, 연사, 내구도, 고철, 확률 같은 숫자만 바꿈). 게임 안에 눈에 보이는 액티브 효과가 생기면(예: 처치 시 폭발, 화상, 번개, 파편) 모듈입니다. 애매하면 "새 사건(피해, 이펙트, 상태)을 만드는가?"로 판단합니다.
- **모듈 칸**: 시작 2칸, Lv 36과 Lv 72에 1칸씩 늘어 최대 4칸 (`data/balance.tres` 의 `module_slots_start`, `module_slot_levels`). 같은 모듈을 다시 고르면 칸을 더 쓰지 않고 단계가 오르며 최대 5단계입니다. 5단계에는 `max_bonus` 증폭 효과가 반드시 있어야 합니다.
- **기본 스킬은 대포마다 다릅니다**: 대포의 Q 칸에는 `ChassisDef.starting_skill` 이 자동으로 들어갑니다. 기본 대포는 "집중 포격"(`barrage`), 레이저 대포는 집중 포격 대신 자체 기본 스킬 "광선 확장"(`beam_expand`)을 씁니다. 새 대포는 원칙적으로 자기 기본 스킬을 하나 갖습니다.
- **공용과 전용**: 카드의 `owner` 가 `""` 이면 공용, 대포 id 이면 그 대포 전용입니다. 대포 하나당 전용 카드는 3장 이상을 권장합니다 (전용 묶음에서 35% 확률로 뽑기 때문).
- **id는 바꾸지 않기**: 대포 id, 작업장 항목 id, 지역 id는 저장 파일(`user://meta_save.json`)에 남습니다. 새로 만들 때 정한 id를 나중에 바꾸지 마세요.
- **범위와 속도 배율**: 폭발이나 스킬 반경(px)은 `run.area(r)` 를 거치고, 탄속은 `cfg.bullet_speed_mult`, 몬스터 이동은 `cfg.monster_speed_mult` 가 곱해집니다. 표에 적는 값은 배율을 곱하기 전 값입니다.
- **게임 글씨는 한국어**: 카드 `desc` 는 카드 폭이 좁으니 `\n` 으로 2~3줄로 끊습니다. 효과 숫자는 코드 공식과 똑같이 적습니다.
- **`docs/content_tree.md` 는 직접 고치지 않기**: 데이터를 고친 뒤 생성기를 다시 돌립니다 (`docs/guides/verify-content.md` 참고).
- **밸런스는 봇으로 확인하고 보고**: 콘텐츠를 넣은 뒤 자동 플레이 봇 승률과 강화 간격을 기존 값과 비교해 사용자에게 숫자로 알려줍니다.
