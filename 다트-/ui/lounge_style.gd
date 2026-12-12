extends RefCounted
## DARTY 로비·설정·라운지 HUD 의 공용 시각 언어(디자인 담당 소유).
##
## [2026-11-28 차분한 라운지 톤으로 교체 — 사용자 요청 "제미나이로 돌린 UI 느낌이 좋아서 이걸로 교체"]
## 예전(2026-10-30): 월넛 판 + 굵은 잉크 테두리 + 단단한 그림자(스티커·아케이드 느낌).
## 지금: 매트 차콜 네이비 판 · 웜 파치먼트(미색) 카드 · 샌드 골드 / 세이지 틸 포인트 ·
##       1px 얇은 브론즈 선 · 부드럽게 퍼지는 그림자. 펍의 어두운 조명과 네온 오락실 양쪽에서 배경을 덜 가린다.
## 색 이름(BG·PANEL·CREAM·MINT·PINK·GOLD…)은 그대로 둔다 — 설정 창·HUD·꾸미기 방이 이 이름을 쓴다. 값만 바꿨다.
##
## [글꼴] art/fonts/ 에 디자인 요청서(DARTY_프로젝트/디자인 요청)로 고른 글꼴 파일이 들어오면 그것을 쓰고,
## 없으면 Windows 기본 글꼴(맑은 고딕·Impact)로 그린다. 파일 이름은 아래 FONT_FILES 를 따른다.

## ── 기본 팔레트(제미나이 시안의 네 가지 색이 중심) ──
## 매트 차콜 네이비 #1E222D = 큰 판 바탕.
const BG := Color("161920")
const PANEL := Color("1e222d")
const PANEL_HI := Color("2b3140")
## 글자 외곽선·그림자·어두운 홈. 예전 갈색 검정 → 네이비 검정.
const INK := Color("12151c")
## 웜 파치먼트 #EFE8D8 = 밝은 카드·글자.
const CREAM := Color("efe8d8")
## MINT / PINK 는 예전 이름을 유지한다. MINT = 어두운 판 위에서 읽히는 밝은 세이지(상태 글자), PINK = 차분한 테라코타(경고·강조).
const MINT := Color("8fc2b6")
const PINK := Color("d4876c")
## 샌드 골드 #CFA55B = 고른 탭·주 버튼·제목 포인트.
const GOLD := Color("cfa55b")
const MUTED := Color("a9a59b")
## 세이지 틸 #4B8A82 = 슬라이더 채움·켜진 스위치(면으로 쓰는 색).
const SAGE := Color("4b8a82")
## 1px 테두리용 웜 브론즈 · 보조 버튼 슬레이트 · 위험 버튼(방 나가기) 버건디.
const BRONZE := Color("8a6d45")
const SLATE := Color("4a5263")
const BURGUNDY := Color("9a4642")
## 파치먼트 카드 위의 글자(잉크보다 살짝 따뜻한 차콜)와 눌린 카드 색.
const CARD_INK := Color("262a33")
const PARCHMENT_DEEP := Color("e0d6c1")
## 다트판 색(로고·과녁 장식에서 쓴다).
const BOARD_RED := Color("e0453a")
const BOARD_GREEN := Color("1f9d68")

## 그림자 거리(px). 예전처럼 단단한 덩어리가 아니라 부드럽게 퍼지는 그림자의 아래쪽 치우침이다.
## 누르면 0 으로 줄어 "눌린" 느낌을 준다.
const SHADOW := Vector2(0, 4)
## [2026-11-29] 버튼·판 모양 모음(깎은 팔각·다트·입장권·체크무늬 띠·경고 띠). 사용자: "너무 일정한 모양 → 더 다양하게,
## 다트와 방해 카드 게임이라는 정체성". 모양만 이 파일 밖에 두고 색은 여기 상수를 그대로 쓴다.
const Shapes = preload("res://ui/darty_shapes.gd")

## [2026-11-29 글꼴] 사용자 "UI 는 이쁜데 글씨체가 문제 — 더 볼륨감 있는 글씨". 제목·본문 = 주아(Jua, 배달의민족).
##   SIL Open Font License 1.1 → 게임에 넣어 팔아도 된다. 지킬 것: art/fonts/OFL.txt 를 배포물에 같이 넣기 ·
##   글꼴 파일만 따로 팔지 않기 · 글꼴을 고쳐 다시 내면 "Jua" 이름을 쓰지 않기(art/fonts/README.md).
##   주아에 없는 글자(●▲■◆ × · 화살표, 드문 한글 음절)는 맑은 고딕 굵게로 채운다(_system_font).
##   로고(영문 DARTY·숫자)는 그대로 Impact 계열.
## [2026-12-04 칠판] "chalk" = 나눔손글씨 펜(Nanum Pen Script, 네이버·산돌 · Google Fonts 배포본, SIL OFL 1.1).
##   과녁 벽 투척 안내 칠판(art/pub/chalk_guide.gd)의 분필 글씨만 쓴다. 고지 파일 = art/fonts/OFL_NanumPenScript.txt.
##   예약 글꼴 이름(Nanum·NanumPen 등)이 있어 글꼴 파일을 고쳐 다시 낼 때는 그 이름을 쓰면 안 된다(그대로 쓰면 해당 없음).
const FONT_FILES := {
	"logo": "res://art/fonts/darty_logo.ttf",
	"heading": "res://art/fonts/Jua-Regular.ttf",
	"body": "res://art/fonts/Jua-Regular.ttf",
	"chalk": "res://art/fonts/NanumPenScript-Regular.ttf",
	"sign": "res://art/fonts/DARTYSignGothic-ExtraBold.ttf",
}
## [2026-12-11 섞은 안] "sign" = 간판 고딕: Noto Sans KR(SIL OFL 1.1)을 굵기 800 · KS X 1001 한글 2,350자로 줄인 파일.
##   첫 화면 메뉴 · 설정 창 글자(ui/sign_parts.gd)만 쓴다. 3D 로 찍은 간판 낱말(art/ui/sign/)과 같은 글꼴이라 섞어 써도 이어진다.
##   간판 글자처럼 살짝 기울이고(SIGN_SLANT) 조금 좁힌다(SIGN_CONDENSE). 고지 파일 = art/fonts/OFL_NotoSansKR.txt.
const SIGN_SLANT: float = 0.08
const SIGN_CONDENSE: float = 0.96
## 제목은 주아를 조금 더 굵게(획 두께 비율 · 0 = 원래 굵기).
const HEADING_EMBOLDEN: float = 0.16
## 펜 글씨는 획이 가늘어 분필 결(셰이더가 획을 군데군데 비움)을 얹으면 멀리서 흐려진다 → 분필 굵기로 두껍게.
const CHALK_EMBOLDEN: float = 0.75

static var _fonts: Dictionary = {}
static var _theme: Theme


## kind = "logo"(영문 로고·숫자), "heading"(한글 제목), "body"(본문). 같은 글꼴은 한 번만 만든다.
static func font(kind: String) -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var result: Font
	var path: String = FONT_FILES.get(kind, "")
	if not path.is_empty() and ResourceLoader.exists(path):
		var file := load(path) as Font
		if file != null:
			var face := FontVariation.new()
			face.base_font = file
			var backups: Array[Font] = [_system_font(kind)]
			face.fallbacks = backups
			if kind == "heading":
				face.variation_embolden = HEADING_EMBOLDEN
			elif kind == "chalk":
				face.variation_embolden = CHALK_EMBOLDEN
			elif kind == "sign":
				face.variation_transform = Transform2D(Vector2(SIGN_CONDENSE, SIGN_SLANT), Vector2(0.0, 1.0), Vector2.ZERO)
			result = face
	if result == null:
		var system := _system_font(kind)
		result = system
		if kind == "heading":
			# 맑은 고딕 Bold 도 제목으로는 얇다. 획을 조금 두껍게 만든다.
			var heavy := FontVariation.new()
			heavy.base_font = system
			heavy.variation_embolden = 0.55
			result = heavy
	_fonts[kind] = result
	return result


## 운영체제 글꼴(글꼴 파일이 없을 때 · 주아에 없는 글자 채우기).
static func _system_font(kind: String) -> SystemFont:
	var system := SystemFont.new()
	match kind:
		"logo":
			system.font_names = PackedStringArray(["Impact", "Arial Black", "Malgun Gothic", "sans-serif"])
		_:
			system.font_names = PackedStringArray(["Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "sans-serif"])
			system.font_weight = 700
	system.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return system


## 글꼴을 따로 안 정한 모든 글자(경기 HUD·로비 Control, 맵 안 Label3D)도 본문 글꼴로 보이게 한다.
## 엔진 기본 테마의 기본 글꼴을 실행 중에만 바꾼다(편집기·파일은 그대로). main.gd 가 시작할 때 한 번 부른다.
static func use_everywhere() -> void:
	var body := font("body")
	ThemeDB.fallback_font = body
	var engine_theme := ThemeDB.get_default_theme()
	if engine_theme != null:
		engine_theme.default_font = body


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var result := Theme.new()
	result.default_font = font("body")
	result.default_font_size = 20
	result.set_color("font_color", "Label", CREAM)
	# 주 버튼: 매트한 파치먼트 카드 + 1px 브론즈 선 + 부드러운 그림자. 올리면 샌드 골드 선, 누르면 그림자가 사라진다.
	for type in ["Button", "OptionButton", "CheckButton"]:
		result.set_stylebox("normal", type, card(CREAM, BRONZE))
		result.set_stylebox("hover", type, card(CREAM.lightened(0.25), GOLD, SHADOW + Vector2(0, 2)))
		result.set_stylebox("pressed", type, card(PARCHMENT_DEEP, BRONZE, Vector2.ZERO))
		result.set_stylebox("hover_pressed", type, card(PARCHMENT_DEEP, GOLD, Vector2(0, 1)))
		result.set_stylebox("focus", type, card(Color.TRANSPARENT, SAGE, Vector2.ZERO, 2))
		result.set_stylebox("disabled", type, card(Color("4a4c52"), Color("3a3d45"), Vector2(0, 2)))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			result.set_color(state, type, CARD_INK)
		result.set_color("font_disabled_color", type, Color("a19d93"))
		result.set_constant("h_separation", type, 12)
	result.set_font_size("font_size", "Button", 22)
	# [2026-11-29] 버튼 종류마다 모양을 다르게 한다(예전엔 모두 같은 둥근 사각형이라 "너무 일정하다").
	# 강조 버튼(적용하고 닫기 · 방 만들고 입장하기 등 "확정"): 샌드 골드 다트 — 오른쪽 끝이 촉처럼 뾰족, 왼쪽은 깃 홈.
	#   "앞으로 던진다"는 뜻이 모양에 있다. 올리면 2px 들리고, 누르면 그림자가 줄어든다.
	result.set_type_variation("AccentButton", "Button")
	var dart := shape(Shapes.ShapeBox.Shape.DART, GOLD, GOLD.darkened(0.3), 26.0).margins(30, 8, 40, 8)
	result.set_stylebox("normal", "AccentButton", dart)
	result.set_stylebox("hover", "AccentButton", dart.tinted(GOLD.lightened(0.12), GOLD.darkened(0.2), 2.0))
	result.set_stylebox("pressed", "AccentButton", _pressed(dart.tinted(GOLD.darkened(0.1), GOLD.darkened(0.35))))
	result.set_stylebox("hover_pressed", "AccentButton", _pressed(dart.tinted(GOLD.darkened(0.05), GOLD.darkened(0.3))))
	result.set_stylebox("focus", "AccentButton", _focus(dart))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		result.set_color(state, "AccentButton", CARD_INK)
	# 보조 버튼(돌아가기·닫기·설정·나가기): 슬레이트 팔각 — 카드 그림 왼쪽 위 분류 배지처럼 모서리를 깎았다.
	result.set_type_variation("SecondaryButton", "Button")
	var badge := shape(Shapes.ShapeBox.Shape.CHAMFER, SLATE, Color("6b7385"), 11.0).margins(22, 8, 22, 8)
	result.set_stylebox("normal", "SecondaryButton", badge)
	result.set_stylebox("hover", "SecondaryButton", badge.tinted(SLATE.lightened(0.1), CREAM.darkened(0.15), 1.5))
	result.set_stylebox("pressed", "SecondaryButton", _pressed(badge.tinted(SAGE, SAGE.darkened(0.3))))
	result.set_stylebox("hover_pressed", "SecondaryButton", _pressed(badge.tinted(SAGE.lightened(0.08), SAGE.darkened(0.2))))
	result.set_stylebox("focus", "SecondaryButton", _focus(badge))
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		result.set_color(state, "SecondaryButton", CREAM)
	result.set_font_size("font_size", "SecondaryButton", 19)
	# 위험 버튼(방 나가기): 버건디 팔각 + 왼쪽 사선 경고 띠(방해 카드의 "조심" 표시). 실수로 누르기 쉬운 "닫기"와 모양·색으로 갈라 놓는다.
	result.set_type_variation("DangerButton", "Button")
	var danger := shape(Shapes.ShapeBox.Shape.CHAMFER, BURGUNDY, BURGUNDY.darkened(0.3), 11.0).margins(46, 8, 22, 8)
	danger.hazard = Color(CREAM, 0.22)
	result.set_stylebox("normal", "DangerButton", danger)
	result.set_stylebox("hover", "DangerButton", danger.tinted(BURGUNDY.lightened(0.1), PINK, 1.5))
	result.set_stylebox("pressed", "DangerButton", _pressed(danger.tinted(BURGUNDY.darkened(0.12), BURGUNDY.darkened(0.4))))
	result.set_stylebox("hover_pressed", "DangerButton", _pressed(danger.tinted(BURGUNDY.darkened(0.06), PINK)))
	result.set_stylebox("focus", "DangerButton", _focus(danger))
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		result.set_color(state, "DangerButton", CREAM)
	result.set_font_size("font_size", "DangerButton", 19)
	# 탭·선택 카드(토글 버튼): 안 고른 것 = 슬레이트 팔각, 고른 것 = 샌드 골드 + 아래 체크무늬 한 줄(카드 아래 띠).
	result.set_type_variation("ChoiceButton", "Button")
	var choice := shape(Shapes.ShapeBox.Shape.CHAMFER, SLATE, Color("6b7385"), 9.0).margins(20, 8, 20, 12)
	choice.shadow_size = 5.0
	var chosen := choice.tinted(GOLD, GOLD.darkened(0.3))
	chosen.checker = Color(CARD_INK, 0.2)
	chosen.checker_rows = 1
	chosen.checker_size = 5.0
	result.set_stylebox("normal", "ChoiceButton", choice)
	result.set_stylebox("hover", "ChoiceButton", choice.tinted(SLATE.lightened(0.1), CREAM.darkened(0.2), 1.0))
	result.set_stylebox("pressed", "ChoiceButton", chosen)
	result.set_stylebox("hover_pressed", "ChoiceButton", chosen.tinted(GOLD.lightened(0.1), GOLD.darkened(0.2)))
	result.set_stylebox("focus", "ChoiceButton", _focus(choice))
	for state in ["font_color", "font_hover_color", "font_focus_color"]:
		result.set_color(state, "ChoiceButton", CREAM)
	result.set_color("font_pressed_color", "ChoiceButton", CARD_INK)
	result.set_color("font_hover_pressed_color", "ChoiceButton", CARD_INK)
	# 켜기/끄기 스위치: 펼침 목록과 같은 파치먼트 카드(글자 차콜) + 세이지 스위치.
	result.set_icon("checked", "CheckButton", _switch_icon(true))
	result.set_icon("unchecked", "CheckButton", _switch_icon(false))
	result.set_icon("checked_disabled", "CheckButton", _switch_icon(true))
	result.set_icon("unchecked_disabled", "CheckButton", _switch_icon(false))
	# 펼침 목록: 네이비 판 + 1px 브론즈, 올린 줄은 샌드 골드.
	result.set_stylebox("panel", "PopupMenu", flat(PANEL, BRONZE, 1, 10, 8))
	result.set_stylebox("hover", "PopupMenu", flat(GOLD, GOLD, 0, 6, 6))
	result.set_color("font_color", "PopupMenu", CREAM)
	result.set_color("font_hover_color", "PopupMenu", CARD_INK)
	result.set_font_size("font_size", "PopupMenu", 19)
	result.set_constant("v_separation", "PopupMenu", 10)
	# 입력칸: 깊은 네이비 홈 + 1px 브론즈 선, 포커스면 세이지 선.
	result.set_stylebox("normal", "LineEdit", flat(Color("171a22"), BRONZE, 1, 8, 12))
	result.set_stylebox("focus", "LineEdit", flat(Color("171a22"), SAGE, 2, 8, 12))
	result.set_stylebox("read_only", "LineEdit", flat(Color("1b1e26"), Color("3b3f4a"), 1, 8, 12))
	result.set_color("font_color", "LineEdit", CREAM)
	result.set_color("font_placeholder_color", "LineEdit", Color(MUTED, 0.7))
	result.set_color("caret_color", "LineEdit", GOLD)
	result.set_color("selection_color", "LineEdit", Color(SAGE, 0.45))
	# 슬라이더: 얇은 트랙(4px) + 세이지 채움 + 흰 손잡이(시안의 "얇은 슬라이더").
	result.set_stylebox("slider", "HSlider", flat(Color("3a3530"), Color.TRANSPARENT, 0, 3, 0, 2))
	result.set_stylebox("grabber_area", "HSlider", flat(SAGE, SAGE, 0, 3, 0, 2))
	result.set_stylebox("grabber_area_highlight", "HSlider", flat(SAGE.lightened(0.15), SAGE, 0, 3, 0, 2))
	result.set_icon("grabber", "HSlider", _knob_icon(Color("fbf8f1")))
	result.set_icon("grabber_highlight", "HSlider", _knob_icon(Color.WHITE))
	result.set_stylebox("scroll", "VScrollBar", flat(Color(INK, 0.5), Color.TRANSPARENT, 0, 4, 0, 2))
	result.set_stylebox("grabber", "VScrollBar", flat(Color(CREAM, 0.28), Color.TRANSPARENT, 0, 4, 0, 2))
	result.set_stylebox("grabber_highlight", "VScrollBar", flat(GOLD, Color.TRANSPARENT, 0, 4, 0, 2))
	result.set_stylebox("grabber_pressed", "VScrollBar", flat(GOLD, Color.TRANSPARENT, 0, 4, 0, 2))
	# 큰 판: 매트 네이비 + 1px 브론즈 선 + 넓게 퍼지는 그림자.
	# [2026-11-29] 큰 판 안쪽에 옅은 금선을 한 줄 더 — 카드 그림의 이중 테두리처럼(판이 "카드 상자"로 읽힌다).
	var board := shape(Shapes.ShapeBox.Shape.ROUND, PANEL, Color(BRONZE, 0.85), 18.0).margins(34, 30, 34, 30)
	board.frame = Color(GOLD, 0.16)
	board.frame_inset = 7.0
	board.shadow = Color(Color.BLACK, 0.45)
	board.shadow_size = 26.0
	board.shadow_offset = Vector2(0, 10)
	result.set_stylebox("panel", "PanelContainer", board)
	result.set_type_variation("SoftPanel", "PanelContainer")
	result.set_stylebox("panel", "SoftPanel", flat(Color(INK, 0.55), Color(CREAM, 0.12), 1, 14, 16))
	# 설정 묶음 카드(section 아래 줄들을 담는 파치먼트 카드).
	result.set_type_variation("SectionCard", "PanelContainer")
	# [2026-11-29] 설정 묶음 카드 = 파치먼트 + 안쪽 브론즈 선 + 아래 체크무늬 한 줄(우리 카드 그림 맨 아래 띠).
	var section_card := shape(Shapes.ShapeBox.Shape.ROUND, CREAM, Color(BRONZE, 0.45), 10.0).margins(18, 12, 18, 20)
	section_card.frame = Color(BRONZE, 0.28)
	section_card.frame_inset = 4.0
	section_card.checker = Color(BRONZE, 0.2)
	section_card.checker_rows = 1
	section_card.checker_size = 5.0
	section_card.shadow = Color(Color.BLACK, 0.18)
	section_card.shadow_size = 4.0
	section_card.shadow_offset = Vector2(0, 2)
	result.set_stylebox("panel", "SectionCard", section_card)
	_theme = result
	return result


## [2026-11-29] 모양 상자 하나(form = Shapes.ShapeBox.Shape.CHAMFER / DART / TICKET / ROUND). 그림자는 차분한 톤 그대로 옅게 번진다.
static func shape(form: int, fill: Color, edge: Color, size_px: float) -> Shapes.ShapeBox:
	var box := Shapes.ShapeBox.new(form, fill, edge, size_px)
	box.shadow = Color(INK, 0.4)
	box.shadow_size = 7.0
	box.shadow_offset = Vector2(0, 3)
	return box


## 눌린 모양: 그림자를 거의 없애 "꾹 눌린" 느낌(예전 StyleBoxFlat 의 shadow 0 과 같은 뜻).
static func _pressed(box: Shapes.ShapeBox) -> Shapes.ShapeBox:
	box.shadow_size = 2.0
	box.shadow_offset = Vector2(0, 1)
	box.lift = 0.0
	return box


## 키보드 포커스: 같은 모양의 세이지 2px 선만(바탕·그림자 없음).
static func _focus(box: Shapes.ShapeBox) -> Shapes.ShapeBox:
	var ring := box.tinted(Color.TRANSPARENT, SAGE, 0.0)
	ring.edge_width = 2.0
	ring.shadow = Color.TRANSPARENT
	ring.checker = Color.TRANSPARENT
	ring.hazard = Color.TRANSPARENT
	ring.frame = Color.TRANSPARENT
	return ring


## 큰 메뉴 카드(로비 싱글·멀티 · 멀티 화면 선택 카드): 입장권 모양 파치먼트 + 안쪽 선 + 아래 체크무늬 띠(분류 색).
## accent = 카드 분류 색(Shapes.SUIT_*). 버튼 하나에 상태별 모양을 덮어쓴다.
static func ticket(button: Button, accent: Color, notch: float = 12.0) -> void:
	var face := shape(Shapes.ShapeBox.Shape.TICKET, CREAM, Color(BRONZE, 0.7), notch).margins(20, 10, 20, 22)
	face.frame = Color(accent, 0.35)
	face.frame_inset = 6.0
	face.checker = Color(accent, 0.55)
	face.checker_size = 7.0
	face.shadow_size = 10.0
	face.shadow_offset = Vector2(0, 5)
	button.add_theme_stylebox_override("normal", face)
	button.add_theme_stylebox_override("hover", face.tinted(CREAM.lightened(0.3), GOLD, 3.0))
	button.add_theme_stylebox_override("pressed", _pressed(face.tinted(PARCHMENT_DEEP, BRONZE)))
	button.add_theme_stylebox_override("hover_pressed", _pressed(face.tinted(PARCHMENT_DEEP, GOLD)))
	button.add_theme_stylebox_override("focus", _focus(face))


## 버튼 모양: 얇은 테두리(border px, 기본 1) + 부드럽게 퍼지는 그림자(shadow = 아래로 치우친 정도).
## [2026-11-28] 예전에는 아래 테두리만 두꺼운 "스티커 버튼"이었다. 지금은 사방 같은 굵기의 헤어라인이다.
## 인자는 예전과 같아서 HUD·꾸미기 방이 부르던 그대로 쓸 수 있다(border 3 을 주면 2px 로 줄여 그린다).
static func card(fill: Color, edge: Color = BRONZE, shadow: Vector2 = SHADOW, border: int = 1,
		radius: int = 10, margin: int = 16) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(clampi(border, 1, 2))
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin + 4
	style.content_margin_right = margin + 4
	style.content_margin_top = margin * 0.55
	style.content_margin_bottom = margin * 0.55
	if shadow != Vector2.ZERO:
		style.shadow_color = Color(INK, 0.38)
		style.shadow_size = int(4 + shadow.y)
		style.shadow_offset = shadow * 0.6
	style.anti_aliasing = true
	return style


## 큰 판(설정 창·결과 판): 네이비 + 1px 브론즈 + 넓은 그림자.
static func panel_box(fill: Color, radius: int = 18, margin: int = 30) -> StyleBoxFlat:
	var style := card(fill, Color(BRONZE, 0.85), Vector2.ZERO, 1, radius, margin)
	style.shadow_color = Color(Color.BLACK, 0.45)
	style.shadow_size = 26
	style.shadow_offset = Vector2(0, 10)
	return style


## 설정 묶음 카드: 파치먼트 면 + 아주 옅은 브론즈 선. 안의 글자는 CARD_INK.
static func section_box() -> StyleBoxFlat:
	var style := flat(CREAM, Color(BRONZE, 0.45), 1, 10, 16, 10)
	style.shadow_color = Color(Color.BLACK, 0.18)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 2)
	return style


## 그림자 없는 평평한 상자(입력칸·목록·막대).
static func flat(fill: Color, edge: Color, border: int = 1, radius: int = 8, margin: int = 8,
		vertical_margin: int = -1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = vertical_margin if vertical_margin >= 0 else margin * 0.7
	style.content_margin_bottom = vertical_margin if vertical_margin >= 0 else margin * 0.7
	return style


static func label(parent: Node, text: String, font_size: int = 20, color: Color = CREAM) -> Label:
	var item := Label.new()
	item.text = text
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", color)
	if font_size >= 28:
		item.add_theme_font_override("font", font("heading"))
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item


## 배경 판 없이 게임 화면 위에 바로 쓰는 HUD 글자(2026-11-22 사용자 요청 "검정 배경을 없애 게임할 때 안 거슬리게").
## 판넬 대신 잉크 외곽선 + 아래 그림자로 대비를 만든다 → 크림색 벽에서도, 어두운 바닥에서도 읽힌다
## (Xbox 접근성 지침 XAG 101·102: 배경이 계속 바뀌는 게임 화면 위 글자는 외곽선이나 판으로 대비를 확보한다).
static func outline(item: Label, font_size: int) -> Label:
	var thickness: int = maxi(5, font_size / 4)
	item.add_theme_color_override("font_outline_color", INK)
	item.add_theme_constant_override("outline_size", thickness)
	item.add_theme_color_override("font_shadow_color", Color(INK, 0.75))
	item.add_theme_constant_override("shadow_offset_x", 0)
	item.add_theme_constant_override("shadow_offset_y", maxi(2, font_size / 10))
	item.add_theme_constant_override("shadow_outline_size", thickness)
	return item


static func hud_label(parent: Node, text: String, font_size: int = 20, color: Color = CREAM) -> Label:
	return outline(label(parent, text, font_size, color), font_size)


## 바탕도 여백도 없는 판 모양(PanelContainer 의 배경을 지울 때).
static func clear() -> StyleBoxEmpty:
	return StyleBoxEmpty.new()


## 제목 글자: 굵은 한글 + 얇은 외곽선 + 부드러운 그림자.
## [2026-11-28] 예전 "스티커 글자"(외곽선 = 글자 크기의 1/5, 단단한 그림자)를 1/12 굵기로 줄였다.
## 3D 배경 위에서도 읽히도록 외곽선은 완전히 없애지 않는다.
static func heading(parent: Node, text: String, font_size: int = 40, color: Color = CREAM) -> Label:
	var item := label(parent, text, font_size, color)
	item.add_theme_font_override("font", font("heading"))
	item.add_theme_color_override("font_outline_color", Color(INK, 0.8))
	item.add_theme_constant_override("outline_size", maxi(3, font_size / 12))
	item.add_theme_color_override("font_shadow_color", Color(INK, 0.55))
	item.add_theme_constant_override("shadow_offset_x", 0)
	item.add_theme_constant_override("shadow_offset_y", maxi(2, font_size / 16))
	item.add_theme_constant_override("shadow_outline_size", maxi(4, font_size / 8))
	return item


static func button(parent: Node, text: String, action: Callable, variation: String = "") -> Button:
	var item := Button.new()
	item.text = text
	item.custom_minimum_size.y = 56
	item.theme_type_variation = variation
	item.pressed.connect(action)
	parent.add_child(item)
	return item


static func secondary(parent: Node, text: String, action: Callable) -> Button:
	return button(parent, text, action, "SecondaryButton")


## 설정 한 줄(왼쪽 이름 + 오른쪽 조작).
## [2026-11-28] 바로 앞에 section() 이 만든 파치먼트 묶음 카드가 있으면 그 카드 안에 넣는다 → 묶음마다 카드 한 장.
## 카드 안에서는 이름과 조작 속 미색 글자(슬라이더 숫자 등)를 차콜로 바꿔 밝은 카드 위에서 읽히게 한다.
## (묶음 사이에 설명 글이 끼면 그 뒤 줄은 예전처럼 판에 바로 놓인다.)
static func row(parent: Node, title: String, control: Control) -> void:
	var holder: Node = parent
	var on_card := false
	var last: Node = parent.get_child(parent.get_child_count() - 1) if parent.get_child_count() > 0 else null
	if last is PanelContainer and last.has_meta("section_rows"):
		holder = last.get_meta("section_rows")
		(last as Control).visible = true
		on_card = true
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 20)
	holder.add_child(line)
	var caption := label(line, title, 19, CARD_INK if on_card else CREAM)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	control.custom_minimum_size.x = maxf(control.custom_minimum_size.x, 260)
	line.add_child(control)
	if on_card:
		_ink_labels(control)


## 조작 안의 미색 Label 을 차콜로(파치먼트 카드 위). 자식이 나중에 바뀌어도 색 덮어쓰기는 남는다.
static func _ink_labels(node: Node) -> void:
	if node is Label:
		var item := node as Label
		if item.get_theme_color("font_color").is_equal_approx(CREAM):
			item.add_theme_color_override("font_color", CARD_INK)
	for child in node.get_children():
		_ink_labels(child)


## 설정 묶음 제목("◆ 조준점 ────") + 그 아래 줄들을 담을 파치먼트 카드(빈 동안은 숨김 — row() 가 채우면 보인다).
## [2026-11-29] 제목 앞 세로 막대 → 작은 팔각 배지(카드 분류 배지). 묶음마다 카드 분류 색이 돌아가며 붙는다
##   (빨강·초록·보라·남색) — 제목 글자색은 샌드 골드 그대로라 차분한 톤은 유지하고 모양으로만 갈라 준다.
## [2026-11-28] 예전에는 묶음마다 다른 색(분홍·청록·금색) 제목이었다. 시안처럼 모두 샌드 골드로 맞췄다
## (색 인자는 예전 호출과 맞추려고 남겨 두지만 쓰지 않는다 — 색이 많으면 차분한 톤이 깨진다).
static func section(parent: Node, text: String, _color: Color = GOLD) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	parent.add_child(line)
	var suits: Array[Color] = [Shapes.SUIT_RED, Shapes.SUIT_GREEN, Shapes.SUIT_PLUM, Shapes.SUIT_NAVY]
	var index: int = int(parent.get_meta("section_count", 0))
	parent.set_meta("section_count", index + 1)
	var pip := Shapes.Octagon.new(suits[index % suits.size()], 22.0)
	pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(pip)
	var caption := label(line, text, 21, GOLD)
	caption.add_theme_font_override("font", font("heading"))
	var rule := ColorRect.new()
	rule.color = Color(BRONZE, 0.55)
	rule.custom_minimum_size.y = 1
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(rule)
	var group := PanelContainer.new()
	group.theme_type_variation = "SectionCard"
	group.visible = false
	parent.add_child(group)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	group.add_child(rows)
	group.set_meta("section_rows", rows)


## 바로 앞 section() 의 파치먼트 카드를 보이게 하고, 줄 말고 다른 것(큰 숫자·설명 글)을 넣을 상자를 돌려준다.
## 카드가 없으면(바로 앞이 section 이 아니면) parent 를 그대로 돌려준다.
static func section_rows(parent: Node) -> Node:
	var last: Node = parent.get_child(parent.get_child_count() - 1) if parent.get_child_count() > 0 else null
	if last is PanelContainer and last.has_meta("section_rows"):
		(last as Control).visible = true
		return last.get_meta("section_rows")
	return parent


static func select(items: Array[String], value: int, action: Callable) -> OptionButton:
	var control := OptionButton.new()
	for item in items: control.add_item(item)
	control.select(value)
	control.item_selected.connect(action)
	control.add_theme_font_size_override("font_size", 19)
	return control


static func number(value: float, low: float, high: float, step: float, action: Callable) -> SpinBox:
	var control := SpinBox.new()
	control.min_value = low
	control.max_value = high
	control.step = step
	control.value = value
	control.alignment = HORIZONTAL_ALIGNMENT_CENTER
	control.value_changed.connect(action)
	return control


## 켜기/끄기 스위치. 글자도 상태에 맞춰 바뀐다(예전에는 늘 "켜기"라고 적혀 헷갈렸다).
static func toggle(value: bool, action: Callable) -> CheckButton:
	var control := CheckButton.new()
	control.button_pressed = value
	control.text = "켜짐" if value else "꺼짐"
	control.toggled.connect(func(on: bool) -> void: control.text = "켜짐" if on else "꺼짐")
	control.toggled.connect(action)
	return control


## 토큰 코인 그림(2026-11-28 사용자 요청 "토큰에 아이콘을 넣어서"). 테이블 위 큰 코인과 같은 모양:
## 빨간 테 + 금색 면 + 가운데 빨간 점. 이미지 파일 없이 그린다. diameter = 지름(px).
static func coin(parent: Node, diameter: float = 26.0) -> Control:
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(diameter, diameter)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void:
		var center := icon.size * 0.5
		var radius: float = minf(icon.size.x, icon.size.y) * 0.5
		icon.draw_circle(center + Vector2(0, radius * 0.1), radius, Color(INK, 0.35))
		icon.draw_circle(center, radius, Color("c3372e"))
		icon.draw_circle(center, radius * 0.74, Color("f3c24f"))
		icon.draw_arc(center, radius * 0.6, PI * 1.1, PI * 1.6, 12, Color(1, 1, 1, 0.55), maxf(1.0, radius * 0.1), true)
		icon.draw_circle(center, radius * 0.22, Color("c3372e")))
	parent.add_child(icon)
	return icon


## 스위치 그림(알약 모양 + 동그란 손잡이). 이미지 파일 없이 만든다. 켜짐 = 세이지 틸, 꺼짐 = 옅은 회색.
static func _switch_icon(on: bool) -> ImageTexture:
	var width := 60
	var height := 32
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var track: Color = SAGE if on else Color("b9b3a6")
	var knob_x: float = width - height / 2.0 if on else height / 2.0
	for y in range(height):
		for x in range(width):
			var px := Vector2(x + 0.5, y + 0.5)
			# 알약: 양 끝 반원 + 가운데 사각형. 경계 1px 를 부드럽게 섞는다.
			var cx: float = clampf(px.x, height / 2.0, width - height / 2.0)
			var pill: float = clampf(height / 2.0 - px.distance_to(Vector2(cx, height / 2.0)), 0.0, 1.0)
			var knob: float = clampf(height / 2.0 - 4.0 - px.distance_to(Vector2(knob_x, height / 2.0)), 0.0, 1.0)
			var color := track
			color = color.lerp(Color("fbf8f1"), knob)
			color.a = pill
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


## 슬라이더 손잡이: 흰 원 + 1px 브론즈 테두리(시안의 흰 손잡이).
static func _knob_icon(color: Color) -> ImageTexture:
	var size := 24
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var distance := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(size / 2.0, size / 2.0))
			var outer: float = clampf(size / 2.0 - 1.0 - distance, 0.0, 1.0)
			var inner: float = clampf(size / 2.0 - 2.5 - distance, 0.0, 1.0)
			var pixel := BRONZE.lerp(color, inner)
			pixel.a = outer
			image.set_pixel(x, y, pixel)
	return ImageTexture.create_from_image(image)
