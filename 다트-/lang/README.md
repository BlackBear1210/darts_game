# 영어 번역 고치기

코드에는 한국어를 그대로 쓰고, 화면에 나올 때 `lang/en.po` 에서 영어를 찾아 바꿔요. 영어를 고칠 때는 `en.po` 만 고치면 돼요.

## 영어 문구 고치기

`en.po` 를 메모장이나 편집기로 열고, 한국어(`msgid`) 아래의 영어(`msgstr`)를 고쳐요.

```
msgid "혼자 하기"
msgstr "Play Solo"
```

값이 들어가는 문장은 `%s`(글) · `%d`(숫자)를 한국어와 같은 개수로 남겨요. 영어에서 순서를 바꿔야 하면 `{1}` `{2}` 로 써요.

```
msgid "벌칙 %d대(머리 %d)  %+d토큰"
msgstr "Penalty hits {1} (head {2})  {3} tokens"
```

## 새 문구를 만들었을 때

1. 코드에 한국어로 써요. 라벨 · 버튼 · 3D 글자는 저절로 번역돼요.
2. `draw_string` 으로 직접 그리는 글자만 `tr(글)` 로 감싸요. 글자 너비도 감싼 글로 재요.
3. `en.po` 맨 아래에 영어를 넣어요.
4. 시험을 돌려요. 영어를 빠뜨린 문구가 있으면 파일 이름과 줄 번호를 알려 줘요.

```
Godot --headless --path . -s tests/test_language.gd
```

화면에 안 나오는 한국어(개발자용 글, 견주는 값)라면 그 시험의 `NOT_TEXT` 에 적어요.

## 영어로 켜 보기

설정 → 화면 → 언어에서 고르고 게임을 다시 켜요. 저장하지 않고 한 번만 보려면 이렇게 켜요.

```
Godot --path . -- --language en
```

`--list-untranslated` 를 더하면 영어가 없는 글을 `UNTRANSLATED: …` 로 출력해요.

글자가 나오는 화면을 한꺼번에 찍으려면 이것을 써요. `--part` 는 `menus` · `room` · `tutorial` · `match` · `finale` 이 있어요.

```
Godot --path . --script res://tests/render_language.gd -- --language en --part menus
```

사진은 `.godot/language_render/en/` 에 남아요.

## 카드 그림

카드 제목은 그림 안에 있어서 영어 그림이 따로 있어요(`art/cards/en/`). 카드 그림이나 카드의 영어 이름을 바꿨으면 다시 만들어요.

```
python lang/make_card_art.py
```

전단지 도배 카드만 순서가 하나 더 있어요. `make_card_art.py` 맨 위에 적어 두었어요.

카드 이름을 바꾸면 `en.po` 의 카드 설명에 그 이름이 나오는지도 확인해요.
