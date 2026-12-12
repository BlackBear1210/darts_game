# 간판 글자 · 시소 스위치 (섞은 안 UI)

2026-12-11 사용자가 고른 UI 시안 "섞은 안"을 게임에 넣으면서 들어온 그림이다. 쓰는 곳은 `ui/sign_parts.gd` 하나이고, 그 부품을 첫 화면 메뉴(`lobby/front_door.gd`)와 설정 창(`ui/settings_panel.gd`)이 쓴다.

| 파일 | 무엇 | 화면 크기 |
|---|---|---|
| `<이름>_off.png` · `<이름>_on.png` | 같은 낱말의 꺼진 간판과 불 들어온 간판. 두 장은 같은 상자로 잘려 있다. | 그림의 절반(2배로 찍음) |
| `<이름>_glow.png` | 불 들어왔을 때 글자 뒤로 번지는 빛. 흰색에 알파만 있다(색은 게임이 `GLOW` 로 곱한다). | 그대로(1배) |
| `rocker_0` ~ `rocker_4.png` | 빨간 시소 스위치. 0 = 꺼짐, 4 = 켜짐, 사이는 넘어가는 모습. | 절반 |
| `../logo_darty.png` | DARTY 로고 A(칠한 블록 글자 + Y 에 꽂힌 다트). `ui/darty_logo.gd` 가 이 그림이 있으면 그림을 쓴다. | 맞춰서 줄임 |

낱말 이름: `solo` 혼자 하기 · `together` 같이 하기 · `create` 방 만들기 · `settings` 설정 · `quit` 나가기 · `title` 설정(창 제목) ·
`sound` 소리 · `screen` 화면 · `controls` 조작 · `voice` 음성 · `rules` 방 규칙 · `dev` 개발자 · `back` 뒤로 · `apply` 적용 ·
`resume` 계속하기 · `leave` 방 나가기 · `enter` 입장 · `join` 참가(2026-12-12 방 만들기 · 참가 화면).

확인 버튼(적용 · 입장 · 참가 옆 과녁 불)은 그림 없이 `ui/sign_parts.gd` `BullButton` 이 그린다(2026-12-12 — 예전 전원 버튼 그림은 "로켓 발사 스위치 같다"는 사용자 의견으로 지웠다).

## 어떻게 만들었나

- 글자 모양: Noto Sans KR(SIL OFL 1.1) 굵기 800, 살짝 기울이고 조금 좁혔다. 이 글자 윤곽을 얇은 3D 간판(아크릴 앞면 + 놋쇠 테두리 + 금속 옆면)으로 뽑아
  Godot 에서 꺼짐 · 켜짐 두 번 찍었다. 빛 번짐은 켜진 그림의 밝은 앞면을 흐려서 만들고, 둘레는 0 으로 부드럽게 줄인다(2026-12-12 — 가장자리에 4% 가 남아 어두운 바탕에서 사각형이 보였다).
- 도구는 저장소 밖 실험실에 있다(`darty_lab_1209/tools/` 의 `mock6_spec.py` · `sign_assets.py`). 새 낱말이 필요하면 거기서 찍어
  `sign_assets.py export` 로 이 폴더에 같은 이름 규칙으로 넣는다.
- 그때그때 바뀌는 글자(줄 이름 · 장치 이름 · 카드 이름)는 그림이 아니라 같은 글꼴로 실행 중에 그린다: `Style.font("sign")` =
  `art/fonts/DARTYSignGothic-ExtraBold.ttf`(Noto Sans KR 을 굵기 800 · 한글 2,350자로 줄인 파일, `art/fonts/README.md`).
