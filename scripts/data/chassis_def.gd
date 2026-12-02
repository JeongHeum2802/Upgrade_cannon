class_name ChassisDef
extends Resource
## 대포 차체 정의. 대포 하나당 data/chassis/*.tres 파일 하나.
## 새 대포를 추가하려면: 이 리소스를 하나 더 만들고 PATHS에 경로를 추가합니다.
## 새 발사 방식이 필요하면 scripts/run/weapons/ 에 Weapon을 상속한 클래스를 만들고 Weapon.create()에 등록합니다.

const PATHS: Array[String] = [
	"res://data/chassis/basic.tres",
	"res://data/chassis/laser.tres",
	"res://data/chassis/mortar.tres",
]

@export var id: String = "basic"
@export var display_name: String = "기본 대포"
@export_multiline var description: String = ""
@export var unlock_id: String = "" ## 작업장 항목 id. 비어 있으면 처음부터 사용 가능

@export_group("스탯 보정 (배율)")
@export var damage_mult: float = 1.0
@export var fire_rate_mult: float = 1.0
@export var range_mult: float = 1.0
@export var hp_mult: float = 1.0

@export_group("무기")
## weapon: projectile(탄환) / beam(즉발 관통) / laser(지속 조사). 나머지 키는 무기별 수치
@export var weapon_params: Dictionary = {"weapon": "projectile", "bullet_speed": 640.0, "bullet_radius": 4.0, "splash": 0.0}
## Lv 8 진화 카드로 나오는 진화 id 목록 (card_library.gd 의 evolution 카드)
@export var evolution_ids: PackedStringArray = PackedStringArray()
## 출격할 때 첫 칸(Q)에 자동으로 들어가는 기본 스킬 (CardLibrary.SKILL_INFO 의 키)
@export var starting_skill: String = "barrage"
## 무기 성질 태그. 카드의 needs_tags 와 맞춰 볼 때 씁니다.
## 예: hits(명중 판정 있음), projectile(탄환), beam(광선), area(범위), sustained(지속), pierce(관통)
@export var tags: PackedStringArray = PackedStringArray(["hits"])

@export_group("외형")
@export var body_color: Color = Color(0.7, 0.72, 0.78)
@export var barrel_length: float = 0.75
@export var barrel_radius: float = 0.13
## 포탑·포신 모델 이름 (assets/models/<이름>.glb). 포신을 ""로 두면 포신 없이 포탑 모델만 씁니다.
## 포탑 모델의 발광 부품(<이름>_glow)은 대포 색으로 빛납니다.
@export var turret_model: String = "cannon_turret"
@export var barrel_model: String = "cannon_barrel"
## 광선·포구 섬광이 나가는 자리 (포탑 모델 좌표, m). muzzle_forward 가 0 이하면 포신 끝(포신 길이로 계산)
@export var muzzle_forward: float = 0.0
@export var muzzle_height: float = 0.1


static func all() -> Array[ChassisDef]:
	var out: Array[ChassisDef] = []
	for p in PATHS:
		var c: ChassisDef = load(p) as ChassisDef
		if c != null:
			out.append(c)
	return out


static func find(chassis_id: String) -> ChassisDef:
	for c in all():
		if c.id == chassis_id:
			return c
	return null
