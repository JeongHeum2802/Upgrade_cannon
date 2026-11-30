class_name SoundSettings
extends RefCounted
## 예전 소리 설정 창 자리. 이제 설정 창(SettingsWindow)의 사운드 탭을 엽니다.


static func open(parent: Node) -> SettingsWindow:
	return SettingsWindow.open(parent, 0)
