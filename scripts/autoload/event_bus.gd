extends Node
## 전역 시그널 모음. 프로토타입에서는 통계와 디버그 용도로만 씁니다.

@warning_ignore("unused_signal")
signal monster_died(kind: String, pos: Vector2)
@warning_ignore("unused_signal")
signal wave_started(wave: int)
@warning_ignore("unused_signal")
signal wave_cleared(wave: int)
@warning_ignore("unused_signal")
signal level_up(level: int)
@warning_ignore("unused_signal")
signal card_picked(card_id: String)
@warning_ignore("unused_signal")
signal boss_defeated(boss_id: String)
@warning_ignore("unused_signal")
signal run_ended(result: Dictionary)
