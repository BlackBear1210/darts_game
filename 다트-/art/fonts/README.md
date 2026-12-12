# 게임 글꼴

| 파일 | 글꼴 | 쓰는 곳 | 라이선스 |
|---|---|---|---|
| `Jua-Regular.ttf` | **주아(Jua)** — 배달의민족(우아한형제들) 디자인, Google Fonts 배포본(`google/fonts` `ofl/jua`) | 화면 제목·본문(`ui/lounge_style.gd` `font("heading")`·`font("body")`), 카드 앞면 글자, 경기 HUD, 맵 안 3D 글자·점수 모니터 | **SIL Open Font License 1.1** (`OFL.txt`) |
| `NanumPenScript-Regular.ttf` (2026-12-04) | **나눔손글씨 펜(Nanum Pen Script)** — NHN(네이버)·산돌커뮤니케이션 디자인, Google Fonts 배포본(`google/fonts` `ofl/nanumpenscript`, 원본 `googlefonts/nanumpenscript`) | 과녁 벽 투척 안내 **칠판 분필 글씨**만(`font("chalk")` → `art/pub/chalk_guide.gd`) | **SIL Open Font License 1.1** (`OFL_NanumPenScript.txt`) · **예약 글꼴 이름 있음** |
| `DARTYSignGothic-ExtraBold.ttf` (2026-12-11) | **Noto Sans KR** — Adobe · 산돌커뮤니케이션 디자인(Google Noto). 굵기 800 한 벌 + 영문 · KS X 1001 한글 2,350자만 남겨 "DARTY Sign Gothic" 으로 이름을 바꾼 수정본 | 섞은 안 UI 간판 글자(`font("sign")` → `ui/sign_parts.gd`: 첫 화면 메뉴 · 설정 창) | **SIL Open Font License 1.1** (`OFL_NotoSansKR.txt`) · **예약 글꼴 이름 `Source`** |

- 2026-11-29 사용자 요청 "UI 는 이쁜데 글씨체가 문제 — 더 볼륨감 있는 글씨"로 맑은 고딕(운영체제 글꼴) → 주아로 바꿨다.
- 주아에는 한글 2,367자(KS X 1001 완성형)만 있다. 없는 글자(●▲■◆ × · 화살표, 드문 한글 음절)는 `lounge_style._system_font()`
  (맑은 고딕 굵게 → 없으면 운영체제 대체 글꼴)로 채운다. 플레이어 이름에 드문 음절이 있어도 빈 칸으로 나오지 않는다.
- 로고(영문 "DARTY")·숫자 명판은 그대로 Impact 계열(`font("logo")`).
- `Jua-Regular.ttf.import` 는 Godot 가져오기 설정이다(기본값 그대로). 글꼴을 바꾸면 편집기에서 다시 가져오기 하면 된다.

### 나눔손글씨 펜 (2026-12-04 추가)

- 받은 곳: `https://raw.githubusercontent.com/google/fonts/main/ofl/nanumpenscript/` 의 `NanumPenScript-Regular.ttf`·`OFL.txt`(사용자 허락 후).
  SHA-256 `6f0d1ab29c7894010dc88831fb7a0a51edb79136e450344183de5b1a8b52bd43` · 3,201,664 바이트.
- 확인한 것: OS/2 `fsType = 0`(임베딩 제한 없음) · 한글 완성형 11,172자 전부 들어 있음(주아는 2,367자) · ●▲■ 같은 기호는 없어 운영체제 글꼴로 채운다.
- 저작권 줄: `Copyright (c) 2010, NHN Corporation (http://www.nhncorp.com), with Reserved Font Name Nanum, Naver Nanum, NanumGothic,
  Naver NanumGothic, NanumMyeongjo, Naver NanumMyeongjo, NanumBrush, Naver NanumBrush, NanumPen, Naver NanumPen.`
- **예약 글꼴 이름(RFN)**: 글꼴 파일을 고쳐서(글자 빼기·합치기·굵기 바꿔 새 파일로 굽기 등) 다시 배포하면 위 이름들을 쓰면 안 된다.
  지금은 파일을 그대로 넣고 게임 안에서 굵게(FontVariation)만 그리므로 해당 없다. 글꼴 파일을 손대야 하면 이름을 바꿔서 낸다.
- 칠판 글씨는 실행 중에 한 번 그려 그림으로 굳힌다(`chalk_guide.gd` `_bake`). 글꼴 파일을 빼도 운영체제 글꼴로 그려지고 오류는 없다.

### Noto Sans KR → DARTY Sign Gothic (2026-12-11 추가)

- 원본: 이 컴퓨터에 설치된 `C:/Windows/Fonts/NotoSansKR-VF.ttf`(가변 글꼴, 버전 2.004) · SHA-256 `018174e8cdd366aff67c8d366c7dc806a7babbe7f2819fc23b00d59f7b8353d0`.
  OS/2 `fsType = 0`(임베딩 제한 없음) · 이름표의 라이선스 = SIL OFL 1.1.
- 고친 것(fontTools): 굵기 축을 800 으로 고정 → 영문 · 기호 몇 개 · KS X 1001 한글 2,350자만 남김 → 글꼴 이름을 `DARTY Sign Gothic` 으로 바꿈.
  10.4MB → 약 0.5MB. 없는 글자(드문 음절)는 다른 글꼴처럼 맑은 고딕 굵게로 채운다(`lounge_style._system_font`).
- 저작권 줄: `Copyright 2014-2021 Adobe (http://www.adobe.com/), with Reserved Font Name 'Source'.` — 수정본에는 `Source` 라는 이름을 쓰면 안 되고,
  쓰지 않았다. 고지 파일 `OFL_NotoSansKR.txt` 에 위 줄과 고친 내용, OFL 전문을 넣었다(`art/fonts/*.txt` 라 내보내기에 같이 들어간다).
- 같은 글꼴로 3D 간판 낱말 그림도 만들었다(`art/ui/sign/README.md`). 글자 윤곽을 찍은 그림이라 글꼴 파일을 배포하는 것은 아니다.

## 출시(배포)할 때 지킬 것 — SIL OFL 1.1

OFL 은 게임에 넣어 **상업적으로 팔아도 되는** 글꼴 라이선스다. 지켜야 할 것은 아래 네 가지뿐이다.

1. **고지 동봉**: 게임 배포물(설치 폴더·zip)에 저작권 줄 `Copyright 2018 The Jua Project Authors` · 나눔손글씨 펜 · Noto Sans KR 저작권 줄과
   `OFL.txt`·`OFL_NanumPenScript.txt`·`OFL_NotoSansKR.txt` 전문을 같이 넣는다. Godot 내보내기는 `.txt` 를 자동으로 넣지 않는다 →
   2026-12-04 에 `export_presets.cfg` 세 설정 모두 "리소스 외 파일 포함"(include_filter)에 `art/fonts/*.txt` 를 넣었다(.pck 안에 들어간다).
   스팀 배포 폴더에는 `licenses/` 폴더로 한 번 더 꺼내 두기를 권한다(사람이 바로 볼 수 있게). 게임 안 크레딧 화면이 생기면 거기에도 적는다.
2. **글꼴만 따로 팔지 않는다**: 글꼴 파일 자체를 상품으로 팔거나 단독 배포하지 않는다(게임에 묶여 있는 것은 괜찮다).
3. **고쳐서 다시 낼 때 이름 바꾸기**: 글꼴 파일을 수정해 배포하면 "Jua"·"Nanum…/NanumPen" 이름을 쓰지 않는다(그대로 쓰면 해당 없음).
4. **같은 라이선스 유지**: 글꼴 파일(또는 수정본)은 OFL 로만 다시 배포한다. 게임 자체의 라이선스와는 상관없다.

- 확인한 것(2026-11-29): Google Fonts `ofl/jua/OFL.txt`(OFL 1.1 원문) · 파일 안 OS/2 `fsType = 0`(임베딩 제한 없음) ·
  예약 글꼴 이름(Reserved Font Name) 없음. 이 문서는 법률 자문이 아니며, 등록부는 `docs/ASSET_REGISTER.md` 에도 있다.
- 참고: [Google Fonts — Jua](https://fonts.google.com/specimen/Jua) · [Google Fonts — Nanum Pen Script](https://fonts.google.com/specimen/Nanum+Pen+Script) · [SIL OFL 1.1 / FAQ](https://openfontlicense.org/)
