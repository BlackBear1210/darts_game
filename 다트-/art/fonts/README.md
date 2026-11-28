# 게임 글꼴

| 파일 | 글꼴 | 쓰는 곳 | 라이선스 |
|---|---|---|---|
| `Jua-Regular.ttf` | **주아(Jua)** — 배달의민족(우아한형제들) 디자인, Google Fonts 배포본(`google/fonts` `ofl/jua`) | 화면 제목·본문(`ui/lounge_style.gd` `font("heading")`·`font("body")`), 카드 앞면 글자, 경기 HUD, 맵 안 3D 글자·점수 모니터 | **SIL Open Font License 1.1** (`OFL.txt`) |

- 2026-11-29 사용자 요청 "UI 는 이쁜데 글씨체가 문제 — 더 볼륨감 있는 글씨"로 맑은 고딕(운영체제 글꼴) → 주아로 바꿨다.
- 주아에는 한글 2,367자(KS X 1001 완성형)만 있다. 없는 글자(●▲■◆ × · 화살표, 드문 한글 음절)는 `lounge_style._system_font()`
  (맑은 고딕 굵게 → 없으면 운영체제 대체 글꼴)로 채운다. 플레이어 이름에 드문 음절이 있어도 빈 칸으로 나오지 않는다.
- 로고(영문 "DARTY")·숫자 명판은 그대로 Impact 계열(`font("logo")`).
- `Jua-Regular.ttf.import` 는 Godot 가져오기 설정이다(기본값 그대로). 글꼴을 바꾸면 편집기에서 다시 가져오기 하면 된다.

## 출시(배포)할 때 지킬 것 — SIL OFL 1.1

OFL 은 게임에 넣어 **상업적으로 팔아도 되는** 글꼴 라이선스다. 지켜야 할 것은 아래 네 가지뿐이다.

1. **고지 동봉**: 게임 배포물(설치 폴더·zip)에 저작권 줄 `Copyright 2018 The Jua Project Authors` 와 `OFL.txt` 전문을 같이 넣는다.
   Godot 내보내기는 `.txt` 를 자동으로 넣지 않으므로 ① 내보내기 설정 "리소스 외 파일 포함"에 `art/fonts/OFL.txt` 를 넣거나
   ② 배포 zip 에 `licenses/Jua-OFL.txt` 로 따로 넣는다. 게임 안 크레딧 화면이 생기면 거기에도 한 줄 적는다.
2. **글꼴만 따로 팔지 않는다**: 글꼴 파일 자체를 상품으로 팔거나 단독 배포하지 않는다(게임에 묶여 있는 것은 괜찮다).
3. **고쳐서 다시 낼 때 이름 바꾸기**: 글꼴 파일을 수정해 배포하면 "Jua" 라는 이름을 쓰지 않는다(그대로 쓰면 해당 없음).
4. **같은 라이선스 유지**: 글꼴 파일(또는 수정본)은 OFL 로만 다시 배포한다. 게임 자체의 라이선스와는 상관없다.

- 확인한 것(2026-11-29): Google Fonts `ofl/jua/OFL.txt`(OFL 1.1 원문) · 파일 안 OS/2 `fsType = 0`(임베딩 제한 없음) ·
  예약 글꼴 이름(Reserved Font Name) 없음. 이 문서는 법률 자문이 아니며, 등록부는 `docs/ASSET_REGISTER.md` 에도 있다.
- 참고: [Google Fonts — Jua](https://fonts.google.com/specimen/Jua) · [SIL OFL 1.1 / FAQ](https://openfontlicense.org/)
