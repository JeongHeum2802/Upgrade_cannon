---
name: add-chassis
description: Upgrade Cannon에 새 대포(차체)를 추가할 때 사용. 차체 .tres, 발사 방식(Weapon), 진화 3종, 기본 스킬, 전용 카드, 해금 항목, 아이콘, 봇 점검까지의 순서.
---

# 새 대포(차체) 추가하기

대포 하나 = `data/chassis/<id>.tres` (ChassisDef) 하나 + 그 대포 전용 카드들. 예시는 레이저 대포(`data/chassis/laser.tres`)를 보면 모든 항목이 들어 있습니다.

## 먼저 정할 것

- 대포 id (영문 소문자, 예: `mortar`). 저장 파일에 남으니 나중에 바꾸지 않습니다.
- 발사 방식: 기존 것(`projectile` 탄환 / `beam` 즉발 관통 / `laser` 지속 조사)으로 되는지, 새 `Weapon` 이 필요한지.
- 기본 스킬(Q): 대포마다 자기 기본 스킬을 하나 둡니다 (기본 대포 `barrage`, 레이저 `beam_expand`).
- 진화 3종, 전용 카드 3장 이상(전용 모듈·스킬·특성), 해금 비용(칩).

## 1. 차체 리소스

`data/chassis/laser.tres` 를 복사해 `data/chassis/<id>.tres` 로 만들고 고칩니다.

| 필드 | 뜻 |
|---|---|
| `id` | 대포 id |
| `display_name`, `description` | 기지 로드아웃 카드에 나오는 이름과 설명 (한국어) |
| `unlock_id` | 해금 작업장 항목 id. **반드시 `chassis_<id>`** (자동 플레이 봇이 이 이름으로 해금함). `""` 이면 처음부터 열림 |
| `damage_mult`, `fire_rate_mult`, `range_mult`, `hp_mult` | 기본 스탯 배율 (기본 대포 = 1.0) |
| `weapon_params` | `"weapon"` 키(발사 방식) + 무기별 수치. projectile: `bullet_speed`, `bullet_radius`, `splash`, `pierce`(추가로 뚫는 수), `pellets`(한 번에 쏘는 탄 수), `spread`(부채꼴 각도, 도), `knockback`(명중 시 밀어내는 거리 px) · laser: `targets`, `ramp_max`, `ramp_time`, `tick`, `pierce`(bool) · beam(즉발 관통, 레일건): `width`(광선 반폭 px, 레이저 관통 광선 진화가 씀) |
| `evolution_ids` | 진화 카드 id 3개 |
| `starting_skill` | Q 칸 기본 스킬 키 (`CardLibrary.SKILL_INFO` 의 키). 지정하지 않으면 `barrage` |
| `tags` | 무기 성질: `hits`(명중 판정 있음), `projectile`, `beam`, `sustained`, `area`, `pierce`. 카드의 `needs_tags` 와 맞춰 봅니다. 명중 판정이 있으면 `hits` 를 꼭 넣어야 화염탄·냉각·연쇄 번개가 나옵니다 |
| `body_color`, `barrel_length`, `barrel_radius` | 외형. 터렛 색조와 포신 크기 (런 화면 `run_view_3d.gd` 와 로드아웃 미리보기 `cannon_preview.gd` 가 읽음) |
| `turret_model`, `barrel_model` | 포탑·포신 모델 이름 (기본 `cannon_turret`, `cannon_barrel`). 포신을 `""` 로 두면 포탑 모델 하나만 씁니다. 레이저 대포는 `cannon_turret_laser`(떠 있는 결정) + 포신 없음 |
| `muzzle_forward`, `muzzle_height` | 광선·포구 섬광이 나가는 자리 (포탑 모델 좌표, m). `muzzle_forward` 가 0 이하면 포신 끝. 포신 없는 포탑은 꼭 적습니다 (레이저: 0.6, 0.3). 진화마다 다르면 진화 `model` 에 `"muzzle": [앞, 높이]` |

`.tres` 를 손으로 만들면 `ext_resource` 의 script 경로(`res://scripts/data/chassis_def.gd`)를 그대로 둡니다.

## 2. 대포 목록에 등록

`scripts/data/chassis_def.gd` 의 `PATHS` 에 `"res://data/chassis/<id>.tres"` 를 추가합니다. 로드아웃 카드 순서가 이 순서입니다.

## 3. 새 발사 방식 (필요할 때만)

1. `scripts/run/weapons/weapon_<방식>.gd` 에 `class_name Weapon<방식>` / `extends Weapon` 클래스를 만듭니다.
   - 연사마다 한 번 쏘는 방식이면 `fire(target, rng_px)` 만 구현 (`weapon_projectile.gd`, `weapon_beam.gd` 참고).
   - 계속 쏘는 방식이면 `update(dt)` 를 통째로 구현 (`weapon_laser.gd` 참고). 과열(`run.overheat_time > 0`)이면 쏘지 않게 합니다.
2. `scripts/run/weapons/weapon.gd` 의 `Weapon.create()` 의 `match` 에 `"<방식>": w = Weapon<방식>.new()` 를 추가합니다.
3. 공용 모듈이 그대로 동작하려면 이 함수들을 씁니다:
   - 피해: `run._roll_damage()` → `[피해, 치명타 여부]`, `run._damage(m, 피해, 치명, true, true)` (처치 시 모듈 발동)
   - 명중 효과(화염·냉각·연쇄): `run._apply_on_hit(m, 피해)`
   - 직선 관통: `run._line_damage(from, to, 피해, 치명, true, true)`
   - 폭발: `run._explode(pos, run.area(반경), 피해, 치명, true)`
   - 탄환: `CannonRun.Bullet` 을 만들어 `run.bullets` 에 넣기. 속도에 `run.cfg.bullet_speed_mult` 곱하기, 조준은 `lead_point()` / `muzzle_toward()`
   - 수치 읽기: `param("키", 기본값)` (차체 `weapon_params` + 진화 `params` 덮어쓰기)
   - 화면 광선: 지속 광선은 `get_beams()` 로 (시작, 끝) 쌍을 돌려주면 3D 화면이 그립니다. 순간 이펙트는 `run._add_fx("beam"|"ring"|"bolt", ...)`
   - 소리: `Audio.play("fire")` 등 기존 효과음 (`scripts/autoload/audio.gd` 의 `SFX`)
4. 이 대포만의 상태를 HUD 에 보여줘야 하면 `scripts/run/run_hud.gd` 에서 `chassis_label` 을 만드는 부분(레이저의 `증폭 ×` 표시)을 따라 합니다.

## 4. 진화 3종

`scripts/data/card_library.gd` 의 `CARDS` 맨 위 진화 구역에 `kind: "evolution"` 카드 3장을 추가하고 차체의 `evolution_ids` 에 넣습니다. 진화는 Lv 19 (`balance.tres` 의 `evolution_level`)에 이 3장 중 하나를 고릅니다.

```gdscript
{"id": "evo_<id>_<이름>", "kind": "evolution", "name": "이름", "weight": 1.0, "requires": "",
	"desc": "공격력 ×1.2\n효과 설명",
	"damage_mult": 1.2, "fire_rate_mult": 1.0, "color": Color(...),
	"params": {"키": 값}, "tags": ["area"]},
```

- `damage_mult`, `fire_rate_mult`, `range_mult`: 스탯 배율. `fire_rate_cap`(선택): 진화 후 연사 상한.
- `params`: 차체 `weapon_params` 를 덮어씀. `"weapon"` 을 바꾸면 발사 방식 자체가 바뀝니다 (`beam` = 즉발 관통 사격).
- `tags`: 진화로 더해지는 무기 태그 (`CannonRun.weapon_tags()`).
- `color`: 진화 후 대포 색.
- `model`(선택): 진화 전용 외형. `{"turret": 포탑 모델, "barrel": 포신 모델, "barrel_spin": 22.0}` 중 필요한 것만 적으면 진화하는 순간 그 모델로 바뀌고(적지 않은 칸은 차체 모델 그대로), `barrel_spin` 이 있으면 쏘는 동안 포신이 그 속도(rad/s)로 돕니다. 예시: 기본 대포 `evo_gatling`(포신), 레이저 `evo_laser_prism`(포탑).

## 5. 기본 스킬 (Q)

`docs/guides/add-skill.md` 의 "기본 스킬" 절을 따릅니다. 요약: `SKILL_INFO` 에 키와 `desc` 추가 → `run.gd` 의 `cast_skill()` 에 효과 → 차체 `starting_skill` 에 키 → HUD 그림 → 봇 사용 조건. 기본 스킬은 카드가 없습니다.

## 6. 전용 카드 3장 이상

`owner: "<id>"` 인 모듈·스킬·특성 카드를 만듭니다. 각각 `docs/guides/add-module.md`, `docs/guides/add-skill.md`, `docs/guides/add-trait.md` 를 따릅니다.
- `requires: ""` 인 전용 카드는 대포를 해금하면 바로 열립니다 (레이저의 굴절 렌즈).
- 연구가 필요한 전용 카드는 작업장 항목에 `"chassis": "chassis_<id>"` 를 적어, 대포 해금 전에는 잠기게 합니다 (레이저의 프리즘 폭주).

## 7. 해금 항목

`scripts/autoload/meta_state.gd` 의 `WORKSHOP` 에 추가합니다. `branch` 가 `"대포 차체"` 인 항목은 작업장이 아니라 기지 로드아웃 카드의 "해금" 버튼으로 삽니다.

```gdscript
{"id": "chassis_<id>", "branch": "대포 차체", "name": "<대포 이름>", "desc": "로드아웃에서 <대포 이름> 선택 가능",
	"max": 1, "costs": [칩]},
```

참고: 레이저 대포 120칩.

## 8. 그림

- 대포 아이콘 `assets/ui/icons/icon_ws_chassis_<id>.png`: `tools/blender/build_assets.py` 에 `ws_chassis_<id>()` 그림 함수를 만들고 `WS_ICONS` 에 `("ws_chassis_<id>", 함수)` 를 추가합니다 (`ws_chassis_laser` 참고). 이 대포 전용 연구에 그림이 없으면 이 그림을 대신 씁니다.
- 다시 만들기: `blender --background --factory-startup --python tools/blender/build_assets.py -- --icons <임시 폴더>` 다음 `python tools/ui/outline_icons.py <임시 폴더> assets/ui/icons` (Pillow 필요).
- 3D 모델은 공용(`cannon_base`, `cannon_turret`, `cannon_barrel`)을 색과 포신 크기로만 바꾸는 것이 기본입니다. 전용 포탑·포신이 필요하면 사용자에게 먼저 묻고, `build_assets.py` 의 `build_cannon_turret_laser()` 처럼 만들어 차체의 `turret_model`/`barrel_model` 에 적습니다. 포탑 모델은 실제 크기(m), 원점 = 포탑 회전 중심, 앞 = +X. 발광 부품(`glow=True`, 흰색)은 대포 색으로 빛납니다.
- 진화 전용 포신: `build_assets.py` 에 `build_cannon_barrel_<이름>()` 을 만들고(기본 포신과 같은 좌표계: 길이 1, 반경 1, +X 방향, 돌릴 거면 X축 대칭) 맨 아래 모델 목록에 넣은 뒤, 진화 카드의 `model.barrel` 에 이름을 적습니다. 그 모델만 다시 만들기: `blender --background --factory-startup --python tools/blender/build_assets.py -- assets/models --only cannon_barrel_<이름>`. 확인: `Godot --path . res://tools/preview/evo_capture.tscn -- <출력.png> <진화 id> [yaw] [pitch] [dist]` (대포 근접 사진, 진화 id 를 `""` 로 주면 진화 전).

## 9. 봇과 검증

- `tools/sim/auto_sim.gd` 의 `_use_skills()` 에 새 기본 스킬(과 전용 스킬)의 사용 조건을 추가합니다.
- `docs/guides/verify-content.md` 를 따라: 데이터 검사 → (전용 모듈이 있으면) 모듈 시험 → 봇 `chassis=<id>` 30판과 `chassis=basic` 30판을 같은 seed 로 비교 → `ui_capture` 로 `base`(로드아웃 카드)와 `run` 화면 확인.
- 목표: 기본 대포와 승률 차이가 너무 크지 않게 (레이저는 기본 대포보다 약 10%p 낮은 70% 정도), 강화 간격 약 15초, 진화 약 5분.
- `README.md` 의 대포 관련 절에 한 줄 추가합니다.
