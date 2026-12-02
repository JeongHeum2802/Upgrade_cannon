extends Node
## 효과음·배경음 재생과 볼륨 설정 (오토로드 이름: Audio).
## 소리 파일은 tools/audio/make_sounds.py 로 직접 합성한 assets/audio/*.wav 입니다.
## 버스: Master ← Music, SFX, UI (default_bus_layout.tres). 볼륨은 user://settings.cfg 에 저장합니다.
## 게임 규칙에는 손대지 않고, 시뮬레이션 쪽에서 Audio.play("이름") 만 부릅니다.

signal volumes_changed

const SFX_DIR: String = "res://assets/audio/sfx/"
const MUSIC_DIR: String = "res://assets/audio/music/"
const SETTINGS_PATH: String = "user://settings.cfg"
const BUSES: Array[String] = ["Master", "Music", "SFX", "UI"]
const BUS_NAMES: Dictionary = {"Master": "전체", "Music": "배경음", "SFX": "효과음", "UI": "UI"}

## 이름 → [기본 dB, 최소 재생 간격(초), 음높이 흔들림, 동시 재생 수, 버스]
## 간격은 몬스터 수백 마리가 한꺼번에 맞거나 죽을 때 소리가 뭉개지지 않게 막는 장치입니다.
const SFX: Dictionary = {
	"fire": [-7.0, 0.06, 0.05, 4, "SFX"],
	"fire_light": [-13.0, 0.05, 0.08, 4, "SFX"],
	"fire_heavy": [-5.0, 0.12, 0.05, 3, "SFX"],
	"railgun": [-8.0, 0.08, 0.04, 3, "SFX"],
	"laser_loop": [-16.0, 0.0, 0.0, 1, "SFX"],
	"hit": [-17.0, 0.035, 0.15, 4, "SFX"],
	"crit": [-12.0, 0.07, 0.08, 3, "SFX"],
	"explosion": [-6.0, 0.09, 0.1, 4, "SFX"],
	"cannon_hurt": [-6.0, 0.15, 0.06, 2, "SFX"],
	"die_slime": [-11.0, 0.04, 0.15, 5, "SFX"],
	"die_zombie": [-11.0, 0.04, 0.12, 5, "SFX"],
	"die_golem": [-8.0, 0.06, 0.1, 4, "SFX"],
	"die_mage": [-10.0, 0.06, 0.1, 4, "SFX"],
	"die_shell": [-11.0, 0.045, 0.12, 5, "SFX"],
	"die_pot": [-9.0, 0.06, 0.1, 4, "SFX"],
	"die_snow": [-11.0, 0.04, 0.12, 5, "SFX"],
	"die_ice": [-10.0, 0.06, 0.1, 4, "SFX"],
	"pickup_scrap": [-20.0, 0.045, 0.12, 4, "SFX"],
	"pickup_core": [-10.0, 0.1, 0.03, 3, "SFX"],
	"upgrade": [-6.0, 0.03, 0.0, 3, "UI"],
	"level_up": [-5.0, 0.2, 0.0, 1, "UI"],
	"card_pick": [-6.0, 0.05, 0.0, 2, "UI"],
	"evolve": [-3.0, 0.3, 0.0, 1, "UI"],
	"reroll": [-6.0, 0.1, 0.0, 1, "UI"],
	"click": [-12.0, 0.03, 0.05, 2, "UI"],
	"deny": [-10.0, 0.12, 0.0, 1, "UI"],
	"wave_start": [-6.0, 0.5, 0.0, 1, "SFX"],
	"wave_clear": [-6.0, 0.5, 0.0, 1, "SFX"],
	"boss_appear": [-3.0, 1.0, 0.0, 1, "SFX"],
	"boss_down": [-3.0, 1.0, 0.0, 1, "SFX"],
	"victory": [-3.0, 1.0, 0.0, 1, "SFX"],
	"defeat": [-3.0, 1.0, 0.0, 1, "SFX"],
	"barrage_call": [-8.0, 0.2, 0.0, 2, "SFX"],
	"shockwave": [-4.0, 0.3, 0.0, 1, "SFX"],
	"overdrive": [-5.0, 0.3, 0.0, 1, "SFX"],
}
const MUSIC_DB: Dictionary = {"lobby": -9.0, "battle": -11.0, "boss": -10.0, "battle_desert": -11.0, "boss_desert": -10.0, "battle_winter": -10.0, "boss_winter": -10.0}
## 몬스터 종류 → 처치 소리
const DEATH_SOUNDS: Dictionary = {"slime": "die_slime", "runner": "die_zombie", "beetle": "die_golem", "bomber": "die_mage",
	"cactling": "die_slime", "scorpion": "die_shell", "scarab": "die_shell", "powder_jar": "die_pot",
	"snowling": "die_snow", "ice_wolf": "die_zombie", "mammoth": "die_golem", "frost_wisp": "die_ice"}

var volumes: Dictionary = {"Master": 0.8, "Music": 0.6, "SFX": 0.8, "UI": 0.8}

var _players: Dictionary = {} ## 이름 → AudioStreamPlayer
var _last: Dictionary = {} ## 이름 → 마지막 재생 시각(초)
var _music: Array[AudioStreamPlayer] = []
var _music_idx: int = 0
var _music_name: String = ""
var _music_tween: Tween
## 지금 런의 전투 배경음 (지역마다 다름, 보스를 잡은 뒤 이 곡으로 돌아감)
var battle_track: String = "battle"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	_load_settings()
	_apply_volumes()
	for n in SFX:
		var path: String = SFX_DIR + n + ".wav"
		if not ResourceLoader.exists(path):
			continue
		var spec: Array = SFX[n]
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.stream = load(path)
		p.bus = spec[4]
		p.max_polyphony = int(spec[3])
		p.volume_db = float(spec[0])
		if n.ends_with("_loop"):
			_make_loop(p.stream)
		add_child(p)
		_players[n] = p
	for i in 2:
		var m: AudioStreamPlayer = AudioStreamPlayer.new()
		m.bus = "Music"
		m.volume_db = -80.0
		add_child(m)
		_music.append(m)
	get_tree().node_added.connect(_on_node_added)
	EventBus.monster_died.connect(_on_monster_died)
	EventBus.level_up.connect(func(_l: int) -> void: play("upgrade"))
	EventBus.card_picked.connect(func(id: String) -> void: play("evolve" if id.begins_with("evo_") else "card_pick"))
	EventBus.wave_started.connect(func(_w: int) -> void: play("wave_start"))
	EventBus.wave_cleared.connect(func(_w: int) -> void: play("wave_clear"))
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.run_ended.connect(_on_run_ended)


# =====================================================================
# 재생
# =====================================================================

func play(sound: String, pitch: float = 1.0, extra_db: float = 0.0) -> void:
	var p: AudioStreamPlayer = _players.get(sound)
	if p == null:
		return
	var spec: Array = SFX[sound]
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(sound, -10.0)) < float(spec[1]):
		return
	_last[sound] = now
	var jitter: float = float(spec[2])
	p.pitch_scale = pitch * (1.0 + randf_range(-jitter, jitter))
	p.volume_db = float(spec[0]) + extra_db
	p.play()


## 반복 효과음 켜고 끄기 (레이저 지속음)
func set_loop(sound: String, on: bool) -> void:
	var p: AudioStreamPlayer = _players.get(sound)
	if p == null:
		return
	if on and not p.playing:
		p.play()
	elif not on and p.playing:
		p.stop()


func stop_loops() -> void:
	for n in _players:
		if String(n).ends_with("_loop"):
			(_players[n] as AudioStreamPlayer).stop()


## 배경음 전환 (두 플레이어를 엇갈려 부드럽게 바꿉니다). 빈 이름이면 멈춥니다.
func play_music(track: String, fade: float = 1.2) -> void:
	if track == _music_name:
		return
	_music_name = track
	if _music_tween != null:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true)
	var old: AudioStreamPlayer = _music[_music_idx]
	if old.playing:
		_music_tween.tween_property(old, "volume_db", -60.0, fade)
		_music_tween.chain().tween_callback(old.stop)
	if track == "":
		return
	var path: String = MUSIC_DIR + track + ".wav"
	if not ResourceLoader.exists(path):
		return
	_music_idx = 1 - _music_idx
	var nxt: AudioStreamPlayer = _music[_music_idx]
	nxt.stream = load(path)
	_make_loop(nxt.stream)
	nxt.volume_db = -40.0
	nxt.play()
	_music_tween.tween_property(nxt, "volume_db", float(MUSIC_DB.get(track, -10.0)), fade)


func _make_loop(s: AudioStream) -> void:
	var wav: AudioStreamWAV = s as AudioStreamWAV
	if wav == null or wav.loop_mode != AudioStreamWAV.LOOP_DISABLED:
		return # 임포트 설정(edit/loop_mode)에서 이미 반복으로 잡혀 있으면 그대로 둡니다
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(wav.get_length() * wav.mix_rate)


# =====================================================================
# 게임 이벤트
# =====================================================================

func _on_monster_died(kind: String, _pos: Vector2) -> void:
	if DEATH_SOUNDS.has(kind):
		play(DEATH_SOUNDS[kind])


func _on_boss_defeated(_id: String) -> void:
	play("boss_down")
	play_music(battle_track)


func _on_run_ended(result: Dictionary) -> void:
	stop_loops()
	play_music("", 0.6)
	play("victory" if bool(result.get("won", false)) else "defeat")


## 새로 생긴 모든 버튼에 클릭 소리를 붙입니다.
func _on_node_added(n: Node) -> void:
	var b: BaseButton = n as BaseButton
	if b != null and not b.has_meta("no_click_sound"):
		b.pressed.connect(play.bind("click"))


# =====================================================================
# 볼륨
# =====================================================================

func set_volume(bus: String, linear: float) -> void:
	volumes[bus] = clampf(linear, 0.0, 1.0)
	_apply_volumes()
	_save_settings()
	volumes_changed.emit()


func _apply_volumes() -> void:
	for bus in BUSES:
		var idx: int = AudioServer.get_bus_index(bus)
		if idx < 0:
			continue
		var v: float = float(volumes.get(bus, 1.0))
		AudioServer.set_bus_mute(idx, v <= 0.001)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))


## default_bus_layout.tres 가 없을 때를 대비해 버스를 코드로도 만듭니다.
func _ensure_buses() -> void:
	for bus in BUSES:
		if AudioServer.get_bus_index(bus) >= 0:
			continue
		AudioServer.add_bus()
		var idx: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus)
		AudioServer.set_bus_send(idx, "Master")


func _load_settings() -> void:
	var cf: ConfigFile = ConfigFile.new()
	if cf.load(SETTINGS_PATH) != OK:
		return
	for bus in BUSES:
		volumes[bus] = float(cf.get_value("audio", bus, volumes[bus]))


func _save_settings() -> void:
	var cf: ConfigFile = ConfigFile.new()
	cf.load(SETTINGS_PATH)
	for bus in BUSES:
		cf.set_value("audio", bus, volumes[bus])
	cf.save(SETTINGS_PATH)
