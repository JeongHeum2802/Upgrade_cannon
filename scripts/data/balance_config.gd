class_name BalanceConfig
extends Resource
## 밸런스 수치 모음. data/balance.tres 를 인스펙터에서 열어 코드 수정 없이 고칠 수 있습니다.
## 기본값은 기획서 v0.2의 "출발점" 수치입니다.

@export_group("대포 기본 스탯")
@export var base_damage: float = 10.0
@export var base_fire_rate: float = 1.0
@export var base_range: float = 220.0
@export var base_max_hp: float = 200.0
@export var crit_damage: float = 2.0

@export_group("강화 1회당")
@export var damage_mult: float = 1.12
@export var fire_rate_mult: float = 1.08
@export var range_mult: float = 1.06
@export var max_hp_mult: float = 1.15
@export var regen_per_level: float = 0.005 ## 최대 내구도 대비 초당 회복 비율
@export var crit_per_level: float = 0.03

@export_group("상한")
@export var fire_rate_cap: float = 10.0
@export var range_cap: float = 560.0
@export var crit_cap: float = 0.45

@export_group("강화 비용 (base × growth^n)")
@export var cost_growth: float = 1.22
@export var cost_damage: float = 10.0
@export var cost_fire_rate: float = 12.0
@export var cost_range: float = 15.0
@export var cost_max_hp: float = 8.0
@export var cost_regen: float = 18.0
@export var cost_crit: float = 25.0

@export_group("레벨과 카드")
@export var card_every_levels: int = 3
@export var evolution_level: int = 8
@export var module_slots_start: int = 1 ## 시작 모듈 칸 수 (아래 레벨마다 1칸씩 늘어남)
@export var module_slot_levels: PackedInt32Array = PackedInt32Array([15, 30])
@export var base_rerolls: int = 1
@export var module_shop_core_cost: int = 3

@export_group("웨이브")
@export var wave_count: int = 20
@export var wave_duration: float = 75.0
@export var spawn_window: float = 60.0 ## 웨이브 시작 후 이 시간 동안 예산을 고르게 소모
@export var rest_duration: float = 10.0
@export var budget_base: float = 16.0
@export var budget_growth: float = 1.13
@export var hp_growth: float = 1.10
@export var region_mult: float = 1.0 ## 지역 배율 R (지역 1)
@export var max_monsters: int = 300
@export var wave_clear_bonus_per_wave: int = 2
@export var elite_first_wave: int = 6
@export var elite_cost: float = 20.0
@export var elite_hp_mult: float = 10.0
@export var elite_scrap_mult: float = 8.0
@export var core_drop_chance: float = 0.005
@export var spawn_distance: float = 720.0

@export_group("들판 크기 (장거리 포격)")
## 들판이 넓어진 만큼 몬스터가 걸어오는 속도와 폭발·스킬 범위를 함께 키웁니다 (MonsterTable 값에 곱함).
@export var monster_speed_mult: float = 1.0
@export var area_mult: float = 1.0
@export var bullet_speed_mult: float = 1.0
## 일반·엘리트 몬스터 반경 배율. 그려지는 크기와 판정 크기가 같아지도록 화면도 이 값을 씁니다.
@export var monster_size_mult: float = 1.0

@export_group("무리 (몬스터 밀도)")
## 일반 몬스터 수를 이 배수만큼 늘리고, 대신 한 마리당 체력·접촉 피해·고철을 줄입니다. 엘리트와 보스는 그대로.
@export var horde_count_mult: float = 1.0 ## 웨이브 20(마지막)의 배수
@export var horde_count_start: float = 1.0 ## 웨이브 1의 배수. 그 사이는 고르게 늘어납니다
@export var horde_hp_mult: float = 1.0
@export var horde_dps_mult: float = 1.0
@export var horde_scrap_mult: float = 1.0 ## 웨이브 1 기준 한 마리당 고철 배율 (이후 무리 배수만큼 나눠짐)

@export_group("보스")
@export var mid_boss_wave: int = 10
@export var mid_boss_hp: float = 1800.0
@export var region_boss_hp: float = 10000.0

@export_group("자원")
@export var pickup_pull_delay: float = 0.3 ## 드롭 후 회수가 시작되기까지 (초)
@export var pickup_pull_accel: float = 1500.0 ## 회수 가속 (px/초²)
@export var pickup_pull_max_speed: float = 1400.0

@export_group("기술 칩 정산")
@export var chip_region_mult: float = 1.0 ## R_chip
@export var chip_per_wave: float = 2.0
@export var chip_per_wave_sq: float = 0.05
@export var chip_mid_boss: float = 5.0
@export var chip_region_boss: float = 10.0

@export_group("카메라 (비스듬한 탑뷰)")
@export_range(20.0, 90.0) var camera_pitch_deg: float = 55.0 ## 90이면 완전한 탑뷰
@export var camera_distance: float = 19.0
@export var camera_fov: float = 40.0
@export var camera_h_offset: float = 2.6 ## 오른쪽 강화 패널만큼 대포를 왼쪽으로 옮김
@export var camera_orthographic: bool = false
@export var camera_ortho_size: float = 15.0
@export var camera_rotate_sensitivity: float = 0.3 ## 우클릭 드래그 1px당 회전 각도(도)
@export var camera_pitch_min: float = 25.0
@export var camera_pitch_max: float = 89.0
@export var camera_zoom_min: float = 9.0
@export var camera_zoom_max: float = 32.0
