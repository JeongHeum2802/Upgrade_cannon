# Upgrade Cannon (프로토타입)

고정 포탑 서바이벌 로그라이크 프로토타입입니다. Godot 4.7.2, GDScript.
목표는 기획서 v0.2의 코어 루프와 수치(성장 곡선, 경제, 진화 시점, 메타 진행)를 검증하는 것입니다. 화면은 비스듬한 탑뷰 3D(기울어진 고정 카메라)이고, 아트는 컨셉 아트를 따른 로우폴리 모델(Blender 스크립트로 생성)입니다.

## 실행

1. Godot 4.7.2에서 이 폴더(`project.godot`)를 엽니다. 처음 열 때 스크립트 클래스를 스캔합니다.
2. F5 (메인 씬: `scenes/main.tscn`).

## 들어간 것

| 영역 | 내용 |
|---|---|
| 런 구조 | 지역 3곳(초원, 모래 유적, 얼어붙은 설원 · `region_table.gd`), 웨이브 20개(75초 + 휴식 10초), 웨이브 10 뒤 중간 보스(초원: 거대 슬라임 왕, 50%에서 분열 / 모래 유적: 붉은 전갈, 50%에서 격노 / 설원: 거대 눈사람, 50%에서 눈덩이로 부서짐), 웨이브 20 뒤 지역 보스(초원: 갑각 여왕, 갑각충 소환 / 모래 유적: 모래 군주, 전갈 소환 / 설원: 예티, 얼음 늑대 소환). 보스가 나올 때 3초 등장 컷씬(전투 멈춤, 카메라가 보스를 비춤, 레터박스·경고·보스 이름, 아무 키나 클릭으로 건너뛰기) |
| 대포 | 자동 조준과 발사, 조준 우선순위(가까운 적 / 체력 높은 적) |
| 스탯 6종 | 공격력, 연사, 사거리, 내구도, 자동 수리, 치명타. 비용 base × 1.22ⁿ |
| 카드 | 대포 Lv = 구매 횟수 합. 3레벨마다 3장 중 1장, Lv 8에 1차 진화(기본 대포: 개틀링, 산탄포, 중포탄), 리롤 |
| 모듈 | 화염탄, 냉각 코일, 연쇄 번개, 연쇄 폭발, 부식탄, 궤도 드론, 방전 방벽, 분열탄·모래시계(작업장 해금). 대포 전용: 여진(박격포) |
| 스킬 | Q 기본 스킬(대포마다 하나). 공용 카드 스킬 충격파·오버드라이브·긴급 수리·미끼 신호기·고철 수확, 대포 전용 카드 스킬 대포마다 3장 이상 (모두 작업장 해금 후 카드) |
| 특성 | 7종 (장단점 있는 카드 포함) |
| 몬스터 | 슬라임, 러너, 갑각충(피해 감소), 폭탄벌레(자폭), 엘리트(웨이브 6부터, 빠름/재생/분노), 웨이브 5·15 엘리트 무리 |
| 웨이브 | 위협 예산 = 16 × 1.13^(w-1), 몬스터 HP × 1.10^(w-1), 1~3방향, 휴식 중 다음 방향 표시 |
| 자원 | 고철, 에너지 코어. 떨어진 자원은 거리와 상관없이 자동으로 대포에 회수됨. 휴식 중 코어로 모듈 카드 구매 |
| 메타 | 기술 칩 정산, 작업장(강해지기·모듈 연구·스킬 연구), 대포 차체는 기지 로드아웃 카드에서 칩으로 해금, `user://meta_save.json` 저장 |
| 검증 도구 | F1 디버그 패널(FPS, DPS, 분당 고철, 강화 간격, 고철·코어 지급, 웨이브 건너뛰기/이동, 슬라임 500 부하 테스트), 게임 속도 ×1/1.5/2/4, 런마다 `user://run_log.csv` 기록 |

## 구조

- `scripts/run/run.gd` (CannonRun): 런 상태와 전투 계산. 바닥 평면의 2D 좌표(px)로만 계산합니다.
- `scripts/run/run_view_3d.gd` (RunView3D): 그 상태를 읽어 3D로 그립니다. 1px = 0.02m, 대포가 원점. 몬스터·탄환·자원은 MultiMesh, 바닥 표시는 ImmediateMesh, 체력 바와 피해 숫자는 화면 좌표로 바꿔 2D로 그립니다.
- `scripts/run/weapons/`: 발사 방식. `Weapon`(기본: 연사마다 fire) → `WeaponProjectile`(탄환), `WeaponBeam`(즉발 관통), `WeaponLaser`(지속 조사).
- `data/chassis/*.tres` (ChassisDef): 대포 차체. 스탯 배율, 무기 종류와 수치(`weapon_params`), 진화 목록, 해금 조건, 외형.
- 진화 카드(`card_library.gd`)는 스탯 배율과 `params`로 차체 무기 수치를 덮어씁니다. `params.weapon`을 바꾸면 발사 방식 자체가 바뀝니다(예: `"weapon": "beam"` 은 즉발 관통 사격).
- `scripts/run/run_hud.gd`: HUD와 카드 화면. `scripts/ui/base_screen.gd`: 기지와 작업장.

## 아트 (3D 모델)

- 모델은 `tools/blender/build_assets.py` 가 만듭니다. 고친 뒤 다시 만들기:
  `"C:\Program Files\Blender Foundation\Blender 5.2lender.exe" --background --factory-startup --python tools/blender/build_assets.py`
  결과는 `assets/models/*.glb` (정점 색, 발광 부품은 `<이름>_glow` 메시). 자원 드롭 모델 `scrap`(놋쇠 톱니+볼트), `core`(청록 수정), 아이콘 전용 `chip`(금빛 별 칩)도 여기서 나옵니다. 에디터로 돌아오면 자동으로 다시 임포트됩니다.
- 몬스터 매핑: 슬라임 → 파란 슬라임, 러너 → 초록 좀비, 갑각충 → 돌 골렘(청록 코어), 폭탄벌레 → 보라 두건 마법사, 거대 슬라임 왕 → 왕관 쓴 분홍 슬라임, 갑각 여왕 → 수정이 돋은 거대 골렘. 모래 유적 전용: 선인장꼬마(슬라임 자리), 전갈(러너 자리), 풍뎅이(갑각충 자리), 화약 항아리(폭탄벌레 자리), 붉은 전갈(중간 보스), 모래 군주(모래 벌레, 지역 보스). 설원 전용: 눈덩이(슬라임 자리), 얼음 늑대(러너 자리), 새끼 매머드(갑각충 자리), 서리 정령(폭탄벌레 자리), 거대 눈사람(중간 보스), 예티(지역 보스). 엘리트는 같은 모델에 바닥 고리.
- 몬스터는 종류별 MultiMesh 하나씩, 셰이더는 `assets/shaders/monster.gdshader` (INSTANCE_CUSTOM: rgb 상태 색조, a 피격 번쩍임). 판정 반경은 그대로이고 러너·폭탄벌레만 그리기 배율(`MONSTER_VIS_SCALE`)이 있습니다.
- 화면 확인용 캡처: `Godot --path . res://tools/preview/capture.tscn -- 출력.png [yaw] [pitch] [거리]`

## UI

- 공용 테마는 `scripts/ui/ui_theme.gd` (UiTheme) 한 곳에 있습니다. 나무 패널 + 금테, 주황 입체 버튼, 빨간 별 깃발 배너, 양피지 카드.
  색을 바꾸려면 위쪽 상수(ORANGE, WOOD, GOLD 등)만 고치면 됩니다. 변형 이름(WoodButton, ParchmentPanel 등)은 파일 머리 주석에 있습니다.
- 각 화면의 최상위 Control 에 `theme = UiTheme.shared()` 를 겁니다 (부모가 일반 Node 라 창 테마가 전달되지 않기 때문).
- 기지·작업장 배경은 `assets/ui/lobby_bg.png` (게임 장면 캡처). 다시 찍기:
  `Godot --path . res://tools/preview/capture.tscn -- assets/ui/lobby_bg.png 8 14 11 clean`
- 자원 아이콘(고철·코어·기술 칩)은 3D 모델을 렌더링한 그림입니다: `assets/ui/icons/icon_*.png`. 다시 만들기:
  `blender --background --factory-startup --python tools/blender/build_assets.py -- --icons <임시 폴더>` 다음 `python tools/ui/outline_icons.py <임시 폴더> assets/ui/icons` (외곽선, Pillow 필요).
  모듈 그림(`icon_mod_<id>.png`, 분열탄은 작업장 그림 재사용 · `UiTheme.module_icon_id()`)도 같은 명령으로 나옵니다.
  작업장 항목 그림(`icon_ws_<항목 id>.png`: 포탄, 방패, 고철 상자, 자석, 주사위, 분열탄, 충격파, 번개, 레이저 대포)도 같은 명령으로 함께 나옵니다. 새 항목을 추가하면 `build_assets.py` 의 `WS_ICONS` 에 그림을 하나 추가하세요.
  코드에서는 `UiTheme.icon_rect(부모, "scrap"|"core"|"chip"|"ws_<id>", 크기)`, 버튼은 `UiTheme.button_icon(버튼, id)`. 그림이 없으면 ●◆★ 글자로 대신합니다.
- 화면별 캡처: `Godot --path . res://tools/preview/ui_capture.tscn -- <base|workshop|run|cards|evolution|result> 출력.png` (저장 데이터는 건드리지 않음)

## 설정 (Esc)

- 로비에서 Esc(또는 "⚙ 설정" 버튼), 전투 중 Esc → 일시 정지 창의 "⚙ 설정"으로 `SettingsWindow` 를 엽니다. 탭: **사운드**(볼륨 4종) / **그래픽**(창 모드·전체 화면, 창 크기, 수직 동기화, 품질 낮음·보통·높음) / **키 설정**(키 바꾸기, 겹치면 맞바꿈, 기본값).
- 그래픽·키는 오토로드 `Settings` (`scripts/autoload/settings.gd`), 볼륨은 `Audio` 가 `user://settings.cfg` 에 저장합니다.
- 게임 코드는 키 번호 대신 입력 액션 이름(`skill_1..3`, `upgrade_1..6`, `reroll`, `target_mode`, `camera_reset`, `debug_panel`)으로 검사합니다. 새 단축키는 `Settings.ACTIONS` 에 한 줄 추가하면 키 설정 탭에 나옵니다. 점검: `res://tools/sim/key_test.tscn`

## 폰트

- 게임 전체 글씨는 **Do Hyeon**(SIL OFL 1.1, `assets/fonts/DoHyeon-Regular.ttf`)입니다. 굵은 글씨는 같은 폰트를 살짝 두껍게(embolden) 만들어 씁니다. 이 폰트에 없는 기호(★ ♪ ● 등)는 시스템 폰트(맑은 고딕)로 채웁니다.
- Do Hyeon 은 같은 크기에서 작게 보여서 모든 글씨 크기에 `UiTheme.FONT_SCALE`(1.12)를 곱합니다.
- 폰트를 바꾸려면 `ui_theme.gd` 의 `BODY_FONT`(전체)와 `DISPLAY_FONT`(좌측 상단 카드 등 강조)만 고치면 됩니다. 후보(Jua, Black Han Sans, Noto Sans KR)와 라이선스 안내는 `assets/fonts/README.md`.

## 사운드

- 효과음 31종과 배경음 3곡(기지, 전투, 보스)은 전부 `tools/audio/make_sounds.py` 로 수식 합성한 자체 제작 음원입니다. 외부 음원을 쓰지 않아 라이선스 제약이 없습니다.
  다시 만들기: `python tools/audio/make_sounds.py` (numpy, scipy 필요) → `assets/audio/sfx`, `assets/audio/music`.
  배경음과 `laser_loop` 는 `.import` 파일의 `edit/loop_mode=2`(반복)로 임포트됩니다.
- 재생은 오토로드 `Audio` (`scripts/autoload/audio.gd`). 소리별 기본 음량(dB), 최소 재생 간격, 음높이 흔들림, 동시 재생 수, 버스가 맨 위 `SFX` 표에 있습니다. 몬스터 수백 마리가 한꺼번에 맞아도 소리가 뭉개지지 않게 간격으로 막습니다.
- 버스: Master ← Music, SFX, UI (`default_bus_layout.tres`). 볼륨은 기지와 전투 화면의 "소리 설정"에서 바꾸고 `user://settings.cfg` 에 저장됩니다.
- 점검: `Godot --headless --path . res://tools/preview/audio_check.tscn` (모든 소리 로드, 반복 설정, 버스 출력)

## 자동 플레이 시뮬레이터 (밸런스 점검)

- `Godot --headless --path . res://tools/sim/auto_sim.tscn -- runs=20 policy=balanced seed=1 out=sim_out/이름`
  - policy: balanced(고르게), dps(공격 위주), cheap(가장 싼 것) · delay: 구매 반응 시간(초) · meta: 작업장 강해지기 단계 · stress: 시작 직후 슬라임 N마리
- 한 판에 약 0.3초. 결과는 `runs.csv`(판별: 승패, 도달 웨이브, 레벨, 강화 간격, 진화 시점, 사망 원인, 스텝 비용)와 `waves.csv`(웨이브별: 레벨, 체력 최저치, 처치, 고철, 구매 수, DPS).
- 저장 데이터(meta_save.json, run_log.csv)는 건드리지 않습니다.
- 2026-11-29 라운드 4 (목표: 강화 간격 15초, 난이도 유지, 수십~수백 마리):
  - 무리: 일반 몬스터 수 = 예산 × 무리 배수(웨이브 1에 2배 → 웨이브 20에 14배, `horde_count_start/mult`). 한 마리당 체력 ×0.45, 장갑 ×√0.45, 접촉·자폭 피해 ×0.25, 고철 ×1.25 ÷(무리 배수/2). 엘리트·보스는 그대로이고, 엘리트 수와 코어 드롭 수는 무리 배수로 나눠 예전과 같게 유지.
  - 보스 분열(슬라임 왕)과 소환(갑각 여왕) 수도 무리 배수의 절반만큼 늘림.
  - 기본 대포 탄환이 적 2마리를 더 뚫음 (`basic.tres` 의 `pierce`).
  - 강화가 약 2.4배 잦아진 만큼 한 번당 상승폭과 비용 증가율, 카드·진화·모듈 칸 레벨을 같은 비율로 조정 (진화 시점 약 5분 유지). 값은 `data/balance.tres`.
  - 엘리트 체력 배율 10 → 7 (엘리트 갑각충 4 → 3).
  - 결과 (고르게 강화하는 봇 40판): 강화 간격 14.8초, 승률 72%, 동시 최대 356마리, 사망은 웨이브 6~10에 고르게 분포. 460마리 동시 렌더링 82fps.
  - 버그 수정: 스텝 끝 정리 뒤 위치 격자를 다시 만들어, 화상으로 죽은 적의 폭발 특성이 낡은 격자를 읽어 오류가 나던 문제.
- 2026-11-29 라운드 5 (원거리 사격의 쾌감): 시작 사거리 220 → 420, 상한 560 → 680, 카메라 거리 19 → 30(줌 12~45), 기본 탄속 640 → 820, 탄환은 적의 이동을 예측해 조준. 몬스터는 멀어진 카메라에 맞춰 1.4배 크게 그림(판정 그대로). 봇 30판: 승률 73%, 강화 14.6초, 동시 최대 357마리.
- 2026-11-29 라운드 6 (훨씬 넓은 들판): 사거리 1050(상한 1700), 스폰 거리 1800, 몬스터 이동 ×2.5, 폭발·스킬 범위 ×1.8, 탄속 ×2.4 (`monster_speed_mult`, `area_mult`, `bullet_speed_mult`), 카메라 거리 72. 스폰 퍼짐은 각도 대신 폭(약 500px)을 유지해 적이 한 줄기로 몰려옴. 대포 1.8배·몬스터 2.6배 크게 그림(판정 그대로). 들판·소품·먼 산도 스폰 거리에 비례해 배치.
  - 버그 수정: 대포에 붙은 적을 못 맞히던 문제. 탄이 포구 밖에서 출발하고 한 스텝에 수십 px씩 건너뛰어 가까운 적을 통과했음 → 탄은 대포 중심에서 출발, 지나간 선분 전체로 판정.
  - 봇 30판: 승률 83%, 강화 14.6초, 동시 최대 399마리.
- 2026-11-29 겹침 원인 수정: 그림과 판정 크기를 일치시킴 (대포 판정 반경 24 → 60 = 돌 포대 바깥 벽, 몬스터 반경 ×2.4 `monster_size_mult`, 화면은 판정 크기 그대로 그림). 서로 밀어내기 뒤 대포 판정 원 안에 들어온 적은 밖으로 되돌림. 과녁이 커진 만큼 무리 체력 0.45 → 0.62, 접촉 피해 0.25 → 0.35. 봇 30판: 승률 83%, 강화 14.6초.
- 2026-11-29 조정 기록: 웨이브 5·15 엘리트 무리는 그 웨이브에 처음 나오는 종류 제외, 예산 16×1.13ⁿ → 24×1.105ⁿ (balance.tres), 엘리트 갑각충 체력 배율 10 → 4 (라운드 4에서 3).

## 지역(맵) 추가하기

- 지역은 `scripts/data/region_table.gd` 의 `REGIONS` 표 한 곳에 있습니다. 항목 하나 = 지역 하나.
  - 난이도 `mult`(몬스터 체력·예산), 기술 칩 `chip_mult`, 몬스터 등장 가중치 `weights`·첫 웨이브 `first_wave` 덮어쓰기, 보스 `mid_boss`/`region_boss`, 해금 조건 `requires`(이 지역을 클리어하면 열림), 바닥 색 `ground`, 하늘·안개·햇빛 색, 소품 비율 `props`·바위 수 `rocks`, 먼 배경 `backdrop`·랜드마크 `landmark`·바닥 풀 `grass_model`·꽃 `flower_model` 모델, 배경음 `music`·`boss_music`.
- 지역 2(모래 유적, id 는 예전 이름 `dusk_forest` 그대로)는 전용 몬스터 4종, 보스 2종, 소품(선인장, 유적 기둥, 탁상 바위, 피라미드, 마른 풀, 자갈), 사막풍 배경음(`battle_desert`, `boss_desert`)을 씁니다. 지역 3(얼어붙은 설원, id 는 예전 이름 `crystal_canyon` 그대로)도 전용 몬스터 4종(눈덩이, 얼음 늑대, 새끼 매머드, 서리 정령), 보스 2종(거대 눈사람, 예티), 소품(눈 덮인 침엽수, 얼음 가시, 눈 더미, 설산, 얼음 성, 서리 풀, 얼음 조각), 잔잔한 겨울 배경음(`battle_winter`, `boss_winter`, 종소리 아르페지오)을 씁니다. 두 번째 맵 컨셉 후보(늪, 사막, 설원) 렌더는 `tools/blender/region_concepts.py` 로 다시 찍을 수 있습니다.
- 기지에서 ◀ ▶ 로 지역을 고릅니다. 선택과 지역별 클리어 횟수는 저장 파일(`selected_region`, `cleared_regions`)에 남습니다. 예전 저장에 지역 클리어 기록이 있으면 초원을 클리어한 것으로 봅니다. 디버그 버튼 "지역 해금"으로 모두 열 수 있습니다.
- 로비·작업장 배경은 지역마다 따로 찍은 그림(`assets/ui/lobby_bg_<지역 id>.png`)이고, 기지에서 지역을 넘기면 부드럽게 바뀝니다. 새 지역 배경 찍기:
  `Godot --path . res://tools/preview/capture.tscn -- assets/ui/lobby_bg_<id>.png 8 12 27 clean <id>` (그림이 없으면 `lobby_bg.png` 를 씀)
- 시뮬레이터: `region=dusk_forest` 처럼 지역을 고를 수 있습니다. 메타 강화 없는 봇 기준 승률: 초원 83%, 모래 유적 53%, 얼어붙은 설원 33%.

## 확장 구조: 대포 · 스킬 · 모듈 (공용 / 대포 전용)

> 전체 계층(대포별 진화·전용 카드·전용 연구, 공용 카드, 해금 조건, 태그)은 **[docs/content_tree.md](docs/content_tree.md)** 에 있습니다.
> 이 문서는 데이터에서 자동으로 만들어지므로, 카드·대포·연구를 추가하거나 고친 뒤 `Godot --headless --path . res://tools/docs/gen_content_tree.tscn` 를 한 번 실행하세요. 맨 아래 "데이터 검사"가 없는 연구, 없는 대포, 전용 카드 부족 같은 어긋남을 알려줍니다.

- **대포** (`data/chassis/*.tres`, ChassisDef): 메인 무기. `tags` 로 무기 성질을 적습니다 (`hits` 명중 판정 있음, `projectile` 탄환, `beam` 광선, `sustained` 지속, `area` 범위, `pierce` 관통). 진화 카드의 `tags` 가 더해집니다 (`CannonRun.weapon_tags()`).
- **카드** (`scripts/data/card_library.gd`, 모듈·스킬·특성·진화 공통):
  | 필드 | 뜻 |
  |---|---|
  | `owner` | `""` 공용 / 대포 id (`"laser"`) 전용. 전용 카드는 그 대포로 출격했을 때만 나옴 |
  | `requires` | 작업장 연구 id. `""` 이면 연구 없이 열림 → 전용 카드에서는 "대포를 해금하면 바로 열리는 기본 전용 카드" |
  | `needs_tags` | 이 카드가 의미 있으려면 대포가 가져야 하는 태그. 예: 화염탄·냉각·연쇄는 `["hits"]` (명중이 없는 무기에는 안 나옴) |
  | `tags` | 분류용 (dot, control, area, buff, beam …) |
- **카드 뽑기**: 뽑을 수 있는 전용 카드가 있으면 한 장마다 `EXCLUSIVE_SHARE`(35%) 확률로 전용 묶음에서 뽑습니다. 진화는 이미 차체의 `evolution_ids` 로 대포 전용입니다.
- **작업장 연구** (`MetaState.WORKSHOP`): 전용 연구는 `"chassis": "chassis_laser"` 처럼 대포 해금 id 를 적습니다. 그 대포를 해금하기 전에는 "대포 해금 필요"로 잠기고, 이름 옆에 "○○ 전용" 표시가 붙습니다.
- **모듈 5단계 증폭**: 모듈이 최대 단계(5)가 되면 카드의 `max_bonus` 효과가 켜집니다 (코드는 `CannonRun.module_maxed()` 검사 부분). 화염탄 불길 번짐, 냉각 코일 빙결, 연쇄 번개 번개 폭풍, 분열탄 연쇄 분열, 모래시계 시간 되감기, 굴절 렌즈 과집광. 작동 시험: `Godot --headless --path . res://tools/sim/module_test.tscn`
- **예시** (박격포): 전용 모듈 "여진"(연구 없이 박격포 해금 시 바로 열림). (레이저): 전용 스킬 "프리즘 폭주"(작업장 연구 60칩, 6초간 조사 대상 +2).
- **새 대포 하나를 붙이는 순서**: ① `data/chassis/` 에 .tres (tags 포함) ② 발사 방식이 새로우면 `Weapon` 상속 클래스 — 명중 시 `run._apply_on_hit()`, 처치는 `run._damage()` 를 쓰면 공용 모듈이 그대로 동작 ③ 진화 3장 (`evolution_ids`) ④ 전용 카드 (`owner`) 와 필요하면 전용 연구 (`chassis`) ⑤ 로드아웃 해금 항목 (`branch: "대포 차체"`).

## 새 대포 추가하기

1. `data/chassis/` 에 .tres를 하나 복사해 수치를 고칩니다.
2. `ChassisDef.PATHS` 에 경로를 추가합니다.
3. 전용 진화가 있으면 `card_library.gd` 에 evolution 카드를 추가하고 차체의 `evolution_ids` 에 넣습니다.
4. 잠금이 필요하면 `meta_state.gd` 의 `WORKSHOP` 에 항목을 만들고 차체의 `unlock_id` 에 그 id를 넣습니다.
5. 완전히 새로운 발사 방식이면 `Weapon` 을 상속한 클래스를 만들고 `Weapon.create()` 에 등록합니다.

샘플로 레이저 대포(작업장 120칩 해금)와 전용 진화 3종(프리즘, 집광 렌즈, 레일건)이 들어 있습니다.
박격포(작업장 120칩 해금, 발사 방식 `mortar`)는 적이 다가올 자리에 곡사 포탄을 떨어뜨려 반경 폭발 피해를 줍니다. 기본 스킬 "포화 지대", 진화 3종(중박격포, 집속탄, 다연장), 전용 모듈 "여진"과 전용 특성 2장(장약 증가, 신관 조정)이 있습니다.

### 대포별 전용 스킬과 공용 모듈·스킬 (2026-12-01)

- 공용 모듈 3종 (처음부터): 부식탄(명중 시 받는 피해 증가, 5단계 방어력 무시), 궤도 드론(1.5초마다 드론마다 미사일, 단계당 드론 1대, 5단계 드론 7대), 방전 방벽(대포 주변 전격, 5단계 반경·주기 강화).
- 공용 스킬 3종 (작업장 50칩): 긴급 수리(회복 + 피해 감소), 미끼 신호기(적을 미끼로 유인), 고철 수확(처치 고철 2배).
- 대포 전용 스킬 (작업장 60칩): 기본 대포 작렬탄·탄막 회전·철갑 저격, 레이저 프리즘 폭주·광선 회전·과부하 방출, 박격포 중력탄·탄막 행진·표적 추적.
- 봇 시뮬레이터에 `research=all` 옵션 추가 (모듈·스킬 연구를 모두 산 상태로 돌림).

## 수치 고치기

`data/balance.tres` 를 인스펙터에서 열면 모든 밸런스 수치와 카메라 설정(각도, 거리, 화각, 직교 투영 여부)이 그룹별로 나옵니다. 몬스터는 `scripts/data/monster_table.gd`, 카드는 `scripts/data/card_library.gd`, 작업장은 `scripts/autoload/meta_state.gd` 의 `WORKSHOP` 에 있습니다.

## 기획서와 다르게 한 부분 (프로토타입 단순화)

- 몬스터, 탄환, 자원은 Area2D 노드가 아니라 배열 + 격자 검색으로 계산하고 MultiMesh로 그립니다. 500마리 부하 테스트를 먼저 통과시키기 위해서입니다.
- 동시 600마리(`max_monsters`)를 넘으면 "무리 개체"로 묶지 않고 생성을 잠시 미룹니다.
- 배치 지점 선택, 2차·궁극 진화, 런 중단 저장, 프로필 슬롯, 로드아웃은 아직 없습니다.
- 기술 칩 식은 기획서의 예시 값(웨이브 12 패배 약 34개, 클리어 약 75개)에 맞춘 가정입니다: `2w + 0.05w² + 중간 보스 5 + 지역 보스 10`.
- 보스 HP(1,800 / 10,000)는 계산으로 잡은 출발점이라 플레이로 조정이 필요합니다.
