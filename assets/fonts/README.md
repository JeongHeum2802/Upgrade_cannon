# 폰트 (모두 SIL Open Font License 1.1 — 전문은 OFL.txt)

| 파일 | 폰트 | 출처 |
|---|---|---|
| `Jua-Regular.ttf` | Jua (둥글고 귀여운 제목체) | Google Fonts (github.com/google/fonts/ofl/jua) |
| `DoHyeon-Regular.ttf` | Do Hyeon (곧고 단단한 제목체) — **게임 전체에 사용 중** | Google Fonts (ofl/dohyeon) |
| `BlackHanSans-Regular.ttf` | Black Han Sans (아주 굵은 제목체) | Google Fonts (ofl/blackhansans) |
| `NotoSansKR-VF.ttf` | Noto Sans KR (가변 굵기 고딕) | Google |

- 저장소에는 게임에서 쓰는 `DoHyeon-Regular.ttf` 만 올립니다. 나머지 후보 폰트는 `.gitignore` 로 빼 두었으니, 필요하면 위 출처에서 받아 이 폴더에 넣으세요.
- 게임과 함께 배포할 수 있고, 폰트 파일만 따로 파는 것은 금지입니다. 배포할 때 이 폴더의 OFL.txt 를 함께 넣어 주세요.
- 게임에서는 `UiTheme.display_font()` 로 쓰고, 전체 글씨는 `ui_theme.gd` 의 `BODY_FONT`, 강조 글씨는 `DISPLAY_FONT` 로 바꿉니다.
