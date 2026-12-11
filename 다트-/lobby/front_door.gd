extends Control
## F5 시작 화면(2026-10-30 디자인 개편). 방 연결을 소유하지 않고 선택된 값을 Main 에 전달한다.
##
## [구성] 뒤: 실제 3D 펍과 과녁(lobby_backdrop.gd) · 위: 어둡게 감싸는 그늘 · 가운데: 로고 + 메뉴(요청: 가운데 배치)
## · 오른쪽 아래: 로그인 · 왼쪽 아래: 버전. 마우스 포인터는 3D 다트(ui/dart_cursor.gd)이고 버튼을 맞히면 눌린다.
## 과녁을 클릭하면 연습 다트가 진짜로 날아가 꽂히고 점수가 뜬다(기록 없음).
##
## [페이지] home → (싱글) create / (멀티) multi → create 또는 join. 페이지는 _page 에 이름을 두고 매번 새로 만든다.
##
## [2026-11-29 모양 다양화 — 사용자 "너무 일정한 모양 · 다트와 방해 카드 게임이라는 정체성"]
##   싱글·멀티 메뉴 = 입장권 모양 카드(양옆 반원 홈 + 안쪽 선 + 아래 체크무늬 띠, 카드 분류 색으로 서로 다르게),
##   아이콘 = 동그라미 대신 카드 그림의 팔각 배지, 오른쪽 = 카드 모서리 숫자처럼 "1P"·"2-4P".
##   멀티 화면 선택 카드 = 테이블에 놓인 카드처럼 서로 반대로 살짝 기울임, 페이지 제목 아래 = 다트판 겹링 띠.
##   첫 화면 왼쪽 = 실제 방해 카드 세 장 부채(lobby/card_fan.gd · 다트로 맞히면 새로 뽑힘).

signal host_requested(settings: RoomSettings, player_name: String, password: String, port: int)
signal join_requested(player_name: String, address: String, port: int, code: String, password: String)
signal settings_requested
signal login_requested

const Style = preload("res://ui/lounge_style.gd")
const Cursor = preload("res://ui/dart_cursor.gd")
const Icon = preload("res://ui/ui_icon.gd")
const Logo = preload("res://ui/darty_logo.gd")
const Backdrop = preload("res://lobby/lobby_backdrop.gd")
const PlayerWallet = preload("res://app/player_wallet.gd")
const Shapes = preload("res://ui/darty_shapes.gd")
const CardFan = preload("res://lobby/card_fan.gd")
## [2026-12-04 요청 ⑧] 잠긴 칸(클래식 · 네온 오락실)을 덮는 어두운 막 + 사슬 + 자물쇠.
const LockCover = preload("res://ui/lock_cover.gd")
## 카드 부채를 보이는 가장 좁은 화면 폭(px). 그보다 좁으면 가운데 메뉴와 겹쳐서 숨긴다.
const FAN_MIN_WIDTH: float = 1440.0
const THEME_NAMES: Array[String] = ["따뜻한 펍", "네온 오락실"]
const THEME_NOTES: Array[String] = ["나무 바·당구대·바텐더", "인형뽑기·가챠·농구 오락기"]
const PRESET_ICONS: Array[String] = ["casual", "party", "classic"]
## 승리 조건 카드 그림(번호 = RoomSettings.win_mode): 라운드 최고점 · 목표 점수 먼저 · 카운트다운 0.
const WIN_ICONS: Array[String] = ["trophy", "flag", "countdown"]
## 방 만들기 판의 세 칸 폭(px): 놀이 방식·맵 | 승리 조건 | 방 정보. 화면은 늘 1920 기준으로 늘어난다(canvas_items).
const CREATE_COLUMN_WIDTHS: Array[float] = [480.0, 440.0, 500.0]
## 목표·시작 점수를 한 번에 바꾸는 폭.
const SCORE_STEP: int = 50

var settings := RoomSettings.new()
## 방 만들기 화면이 처음 골라 두는 놀이 방식. 2026-11-29 사용자 결정: 우리 기본 방은 "파티 · 변수가 가득"(특수 카드·소품·펍).
const DEFAULT_PRESET: int = 1
var player_name: String = "플레이어"
var password: String = ""
var port: int = 7000
var _backdrop: Control
var _logo: Control
var _page_root: VBoxContainer
var _content: VBoxContainer
var _status: Label
var _page: String = "home"
var _address: LineEdit
var _code: LineEdit
var _join_password: LineEdit
var _port_value: Label
var _popups: Array[Dictionary] = []
var _pointer: Control
var _fan: Control
## 승리 조건 카드의 설명 글(라운드·점수를 바꾸면 숫자만 다시 쓴다).
var _win_notes: Array[Label] = []


## 화면 가장자리를 어둡게 감싸 글자가 3D 배경 위에서도 읽히게 한다(비네팅 + 아래 그라데이션).
## [2026-11-07 경계선 수정] 사용자 캡처: 과녁과 메뉴 글자 사이에 검은 막이 "뚝" 끊겨 세로 줄이 보였다.
##   원인 = 왼쪽 어둠 사각형이 화면 72% 지점에서 알파 0.25 → 0 으로 갑자기 끝났다(그 너머는 막이 없음).
##   고침 = 화면 전체를 얇은 띠 여러 장(STEPS)으로 나눠 부드러운 곡선(smoothstep)으로 옅어지게 하고,
##   오른쪽 끝까지 아주 옅은 막(SIDE_FLOOR)을 남겨 "막이 있는 곳 / 없는 곳" 경계 자체를 없앴다.
##   꼭짓점 색은 직선으로 섞이므로 띠를 잘게 나누면 꺾이는 곳(줄무늬)이 눈에 보이지 않는다.
class Shade extends Control:
	var strength: float = 1.0
	## 그라데이션을 나누는 띠 수. 1920px 화면에서 띠 하나 약 60px — 알파 차이가 1~2% 라 줄이 안 보인다.
	const STEPS: int = 32
	## 왼쪽 끝(메뉴 뒤) 어둠과, 오른쪽(과녁 쪽)에 남기는 옅은 막. 0 이 아니라서 경계가 생기지 않는다.
	const SIDE_DARK: float = 0.82
	const SIDE_FLOOR: float = 0.12
	## 어둠이 옅어지는 구간(화면 폭 비율). 이 지점부터 오른쪽은 SIDE_FLOOR 로 평평하다.
	const SIDE_FADE_END: float = 0.92
	## 아래(버튼·안내 글자 뒤)와 위(제목 줄) 띠: 시작 높이 비율과 가장 진한 알파.
	const BOTTOM_FROM: float = 0.55
	const BOTTOM_DARK: float = 0.9
	const TOP_TO: float = 0.2
	const TOP_DARK: float = 0.7

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		# 창 크기가 바뀌면 띠를 다시 그린다.
		resized.connect(queue_redraw)

	func _draw() -> void:
		var ink := Style.INK
		var w := size.x
		var h := size.y
		for i in range(STEPS):
			var t0: float = float(i) / STEPS
			var t1: float = float(i + 1) / STEPS
			# 1) 가로: 왼쪽 진하게 → 오른쪽 옅게(끝까지 SIDE_FLOOR).
			var a0: float = _side_alpha(t0) * strength
			var a1: float = _side_alpha(t1) * strength
			draw_polygon(PackedVector2Array([Vector2(w * t0, 0), Vector2(w * t1, 0), Vector2(w * t1, h), Vector2(w * t0, h)]),
				PackedColorArray([Color(ink, a0), Color(ink, a1), Color(ink, a1), Color(ink, a0)]))
			# 2) 아래 띠, 3) 위 띠: 같은 부드러운 곡선으로 세로 방향.
			var b0: float = _bottom_alpha(t0)
			var b1: float = _bottom_alpha(t1)
			var c0: float = _top_alpha(t0)
			var c1: float = _top_alpha(t1)
			if b0 > 0.0 or b1 > 0.0:
				draw_polygon(PackedVector2Array([Vector2(0, h * t0), Vector2(w, h * t0), Vector2(w, h * t1), Vector2(0, h * t1)]),
					PackedColorArray([Color(ink, b0), Color(ink, b0), Color(ink, b1), Color(ink, b1)]))
			if c0 > 0.0 or c1 > 0.0:
				draw_polygon(PackedVector2Array([Vector2(0, h * t0), Vector2(w, h * t0), Vector2(w, h * t1), Vector2(0, h * t1)]),
					PackedColorArray([Color(ink, c0), Color(ink, c0), Color(ink, c1), Color(ink, c1)]))

	## 가로 위치 t(0 = 왼쪽, 1 = 오른쪽) → 어둠 알파.
	static func _side_alpha(t: float) -> float:
		return lerpf(SIDE_FLOOR, SIDE_DARK, 1.0 - smoothstep(0.0, SIDE_FADE_END, t))

	## 세로 위치 t(0 = 위, 1 = 아래) → 아래 띠 알파.
	static func _bottom_alpha(t: float) -> float:
		return BOTTOM_DARK * smoothstep(BOTTOM_FROM, 1.0, t)

	## 세로 위치 t → 위 띠 알파.
	static func _top_alpha(t: float) -> float:
		return TOP_DARK * (1.0 - smoothstep(0.0, TOP_TO, t))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Style.theme()
	settings.apply_preset(DEFAULT_PRESET)
	# 화면 없는 서버·검사에서는 3D 배경을 만들지 않는다(펍 장면 로딩 시간 절약).
	if DisplayServer.get_name() != "headless":
		_backdrop = Backdrop.new()
		_backdrop.name = "Backdrop"
		add_child(_backdrop)
		_backdrop.scored.connect(_show_score_popup)
	add_child(Shade.new())
	# 방해 카드 부채: 화면 왼쪽 가운데(어두운 벽 쪽). 메뉴보다 먼저 넣어 메뉴가 위에 그려진다.
	_fan = CardFan.new()
	_fan.name = "CardFan"
	add_child(_fan)
	_fan.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_fan.offset_left = 70
	_fan.offset_right = 70 + _fan.custom_minimum_size.x
	_fan.offset_top = -_fan.custom_minimum_size.y * 0.5 + 40
	_fan.offset_bottom = _fan.custom_minimum_size.y * 0.5 + 40
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_page_root = VBoxContainer.new()
	_page_root.alignment = BoxContainer.ALIGNMENT_CENTER
	_page_root.add_theme_constant_override("separation", 6)
	center.add_child(_page_root)
	_logo = Logo.new()
	_page_root.add_child(_logo)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 14)
	_page_root.add_child(_content)
	_corner_items()
	_pointer = Cursor.new()
	_pointer.empty_target = func(point: Vector2) -> bool:
		return _page == "home" and _backdrop != null and _backdrop.throw_at(point)
	add_child(_pointer)
	show_home()


func _corner_items() -> void:
	var login := Button.new()
	login.theme_type_variation = "SecondaryButton"
	login.text = "게스트로 플레이 중  ·  로그인"
	login.icon = null
	login.pressed.connect(func() -> void: login_requested.emit())
	add_child(login)
	login.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	login.offset_left = -440
	login.offset_right = -48
	login.offset_top = -92
	login.offset_bottom = -36
	var badge := Icon.make("login", 30, Style.CREAM)
	badge.position = Vector2(16, 12)
	login.add_child(badge)
	login.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# 토큰(2026-11-23): 로그인 버튼 위에 지금 잔액. 경기를 하지 않아도 여기서 바로 보인다.
	# [2026-11-28] 글자 앞에 토큰 코인 그림(테이블 위 큰 코인과 같은 모양)을 붙였다(사용자 "토큰에 아이콘을 넣어서").
	#   예전에는 TIP 줄(-130)과 거의 같은 높이(-132)라 홈 화면에서 두 줄이 겹쳐 보였다 → TIP 을 한 줄 위로 올렸다.
	var wallet := HBoxContainer.new()
	wallet.name = "TokenWallet"
	wallet.alignment = BoxContainer.ALIGNMENT_END
	wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallet.add_theme_constant_override("separation", 8)
	add_child(wallet)
	wallet.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	wallet.offset_left = -440
	wallet.offset_right = -52
	wallet.offset_top = -134
	wallet.offset_bottom = -102
	Style.coin(wallet, 24)
	var tokens := Style.label(wallet, "토큰 %d개" % PlayerWallet.tokens, 19, Style.PINK if PlayerWallet.tokens < 0 else Style.GOLD)
	tokens.name = "TokenCount"
	tokens.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tokens.add_theme_color_override("font_outline_color", Style.INK)
	tokens.add_theme_constant_override("outline_size", 5)
	var version := Style.label(self, "", 17, Style.MUTED)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	version.offset_left = 48
	version.offset_right = 700
	version.offset_top = -66
	version.offset_bottom = -36
	var tip := Style.label(self, "TIP  ·  오른쪽 과녁을 클릭해보세요", 17, Style.GOLD)
	tip.name = "BoardTip"
	# [2026-11-29] 오른쪽 아래 → 왼쪽 아래(버전 줄 위). 로비 구도를 넓혀 머신 아래 "남은 다트" 창이 오른쪽 아래에 보이게 됐는데
	#   TIP 글자가 그 창을 덮었다.
	tip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	tip.offset_left = 48
	tip.offset_right = 700
	tip.offset_top = -104
	tip.offset_bottom = -74
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tip.add_theme_color_override("font_outline_color", Style.INK)
	tip.add_theme_constant_override("outline_size", 6)


func _process(delta: float) -> void:
	var tip := get_node_or_null("BoardTip") as Label
	if tip != null:
		tip.visible = _page == "home" and _backdrop != null
	if _fan != null:
		_fan.visible = _page == "home" and size.x >= FAN_MIN_WIDTH
	# 경기를 마치고 돌아오면 바뀐 토큰을 다시 쓴다.
	var tokens := get_node_or_null("TokenWallet/TokenCount") as Label
	if tokens != null:
		tokens.text = "토큰 %d개" % PlayerWallet.tokens
		tokens.add_theme_color_override("font_color", Style.PINK if PlayerWallet.tokens < 0 else Style.GOLD)
	for popup in _popups.duplicate():
		popup.age += delta
		var label: Label = popup.label
		label.position = popup.at + Vector2(-label.size.x * 0.5, -60.0 - ease(minf(1.0, popup.age / 1.4), 0.3) * 70.0)
		label.modulate.a = clampf(2.0 - popup.age, 0.0, 1.0)
		label.scale = Vector2.ONE * (1.0 + maxf(0.0, 0.25 - popup.age) * 1.6)
		if popup.age > 2.0:
			label.queue_free()
			_popups.erase(popup)


## 연습 다트 점수를 과녁 위에 띄운다.
func _show_score_popup(text: String, at: Vector2) -> void:
	var label := Style.heading(self, text, 44, Style.GOLD if text.contains("불") or text.contains("트리플") else Style.CREAM)
	label.pivot_offset = Vector2(120, 30)
	_popups.append({"label": label, "at": at, "age": 0.0})


## 페이지 내용을 비우고 제목을 단다. home 에서만 큰 로고를 보인다.
func _clear(title: String, subtitle: String) -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_status = null
	_logo.visible = _page == "home"
	if _page == "home":
		_logo.replay()
		return
	# [2026-11-29] 제목 명판: 모서리 깎은 어두운 판(안쪽 금선). 뒤 3D 펍의 벽 점수판이 제목 바로 뒤에 걸려 있어
	# 글자가 섞여 읽히지 않았다 → 제목·밑줄·설명을 판 하나에 담는다(페이지마다 같은 자리에 "간판"이 걸린 느낌).
	var plaque := PanelContainer.new()
	plaque.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var plate := Style.shape(Shapes.ShapeBox.Shape.CHAMFER, Color(Style.INK, 0.82), Color(Style.BRONZE, 0.6), 16.0).margins(46, 14, 46, 16)
	plate.frame = Color(Style.GOLD, 0.16)
	plate.frame_inset = 6.0
	plate.shadow_size = 14.0
	plaque.add_theme_stylebox_override("panel", plate)
	_content.add_child(plaque)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 6)
	plaque.add_child(words)
	var heading := Style.heading(words, title, 46, Style.CREAM)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 제목 아래 다트판 겹링 띠(빨강·초록 + 가운데 불스아이) — 페이지마다 "다트 게임" 표시.
	var stripe := Shapes.RingStripe.new(420.0)
	stripe.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	words.add_child(stripe)
	var sub := Style.label(words, subtitle, 19, Style.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func show_home() -> void:
	_page = "home"
	_clear("", "")
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 16)
	menu.custom_minimum_size.x = 600
	menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content.add_child(menu)
	# 카드 분류 색: 싱글 = 초록(과녁 카드), 멀티 = 빨강(방해 카드). 오른쪽 글 = 카드 모서리 숫자처럼 인원.
	_menu_button(menu, "single", "싱글 플레이", "혼자 연습 · 봇 0~3명과 한 판", func() -> void: _create(true),
		Shapes.SUIT_GREEN, "1P")
	_menu_button(menu, "multi", "멀티 플레이", "2~4명 · 방 만들기 / 초대 코드로 참가", _multi,
		Shapes.SUIT_RED, "2-4P")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	menu.add_child(row)
	var options := Style.secondary(row, "설정", func() -> void: settings_requested.emit())
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.icon = null
	_attach_icon(options, "settings")
	var leave := Style.secondary(row, "나가기", func() -> void: get_tree().quit())
	leave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_attach_icon(leave, "exit")
	_status_label(menu)


## 큰 메뉴 버튼: 왼쪽 팔각 배지 + 굵은 제목 + 작은 설명 + 오른쪽 모서리 숫자. 글자 노드는 클릭을 통과시킨다(버튼이 받는다).
## [2026-11-29] 입장권 모양 카드(Style.ticket) — accent = 카드 분류 색(배지·안쪽 선·아래 체크무늬 띠), corner = 오른쪽 큰 글자.
func _menu_button(parent: Node, icon_id: String, title: String, detail: String, action: Callable,
		accent: Color = Shapes.SUIT_GREEN, corner: String = "") -> Button:
	var button := Style.button(parent, "", action)
	button.custom_minimum_size = Vector2(600, 104)
	Style.ticket(button, accent)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 18)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 26
	row.offset_right = -26
	button.add_child(row)
	# [2026-11-29] 동그라미 → 카드 그림 왼쪽 위와 같은 팔각 배지(분류 색) + 미색 아이콘.
	var disc := Shapes.Octagon.new(accent, 66.0)
	disc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(disc)
	var icon := Icon.make(icon_id, 40, Style.CREAM)
	icon.position = Vector2(13, 13)
	disc.add_child(icon)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var heading := Style.label(words, title, 32, Style.CARD_INK)
	heading.add_theme_font_override("font", Style.font("heading"))
	Style.label(words, detail, 17, Color(Style.CARD_INK, 0.72))
	# 오른쪽: 카드 모서리 숫자처럼 큰 글자(인원) + 그 아래 작은 다트(→ 대신 "던져서 들어간다").
	var index := VBoxContainer.new()
	index.mouse_filter = Control.MOUSE_FILTER_IGNORE
	index.alignment = BoxContainer.ALIGNMENT_CENTER
	index.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	index.add_theme_constant_override("separation", 2)
	row.add_child(index)
	var number := Style.label(index, corner if not corner.is_empty() else "→", 30, accent)
	number.add_theme_font_override("font", Style.font("logo"))
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var dart := Icon.make("dart", 26, Color(Style.CARD_INK, 0.7))
	dart.size_flags_horizontal = Control.SIZE_SHRINK_END
	index.add_child(dart)
	return button


func _attach_icon(button: Button, icon_id: String) -> void:
	var icon := Icon.make(icon_id, 26, Style.CREAM)
	icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	icon.offset_left = 22
	icon.offset_top = -13
	icon.offset_right = 48
	icon.offset_bottom = 13
	button.add_child(icon)


func _multi() -> void:
	_page = "multi"
	_clear("함께 놀 준비 됐나요?", "2–4명 · 방을 만들거나 친구에게 받은 초대 코드로 들어가요")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_child(row)
	# 테이블에 놓인 카드 두 장처럼 서로 반대로 살짝 기울인다(빨강 = 내가 여는 판, 남색 = 초대받은 자리).
	_choice_card(row, "multi", "방 만들기", "내가 방장 · 규칙과 맵을 정해요", func() -> void: _create(false),
		Shapes.SUIT_RED, -2.2)
	_choice_card(row, "login", "초대받은 방 참가", "초대 코드를 붙여 넣어요", _join, Shapes.SUIT_NAVY, 2.2)
	var back := Style.secondary(_content, "돌아가기", show_home)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.custom_minimum_size.x = 260
	_attach_icon(back, "back")
	_status_label(_content)


## 큰 정사각 선택 카드(멀티 화면).
## [2026-11-29] 입장권 모양 카드 + 왼쪽 위 팔각 배지 + 테이블에 놓인 듯한 기울기(tilt 도).
## 다트 포인터가 마우스를 올린 버튼의 rotation 을 0 으로 되돌리므로, 기울기는 버튼 바깥 자리(slot)에 준다.
func _choice_card(parent: Node, icon_id: String, title: String, detail: String, action: Callable,
		accent: Color = Shapes.SUIT_RED, tilt: float = 0.0) -> Button:
	var slot := Control.new()
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.custom_minimum_size = Vector2(340, 260)
	slot.pivot_offset = slot.custom_minimum_size * 0.5
	slot.rotation_degrees = tilt
	parent.add_child(slot)
	var card := Style.button(slot, "", action)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Style.ticket(card, accent, 14.0)
	var badge := Shapes.Octagon.new(accent, 40.0)
	badge.position = Vector2(18, 16)
	card.add_child(badge)
	var mark := Icon.make("card", 24, Style.CREAM)
	mark.position = Vector2(8, 8)
	badge.add_child(mark)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	var icon := Icon.make(icon_id, 76, Style.CARD_INK)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(icon)
	var heading := Style.label(column, title, 32, Style.CARD_INK)
	heading.add_theme_font_override("font", Style.font("heading"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var note := Style.label(column, detail, 17, Color(Style.CARD_INK, 0.7))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return card


func _create(solo: bool, reset: bool = true) -> void:
	_page = "create"
	settings.social_lobby = true
	settings.solo = solo
	if reset:
		settings.capacity = 4
		settings.bot_count = 3 if solo else 0
		password = ""
	# [요청 ⑧] 잠긴 프리셋·맵이 골라져 있으면(옛 기본값 등) 열린 것으로 옮긴다.
	settings.apply_beta_lock()
	_clear("혼자서도, 재밌게" if solo else "오늘의 방 만들기", "입장한 뒤 맵 안의 모니터(방장)에서 세부 규칙을 더 바꿀 수 있어요")
	var panel := PanelContainer.new()
	_content.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	panel.add_child(body)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 30)
	body.add_child(columns)
	# 왼쪽: 놀이 방식(프리셋) + 맵 테마 카드.
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = CREATE_COLUMN_WIDTHS[0]
	left.add_theme_constant_override("separation", 12)
	columns.add_child(left)
	Style.section(left, "놀이 방식", Style.GOLD)
	var presets := ButtonGroup.new()
	for index in range(RoomSettings.PRESETS.size()):
		var preset_index := index
		var preset_card := _option_card(left, presets, PRESET_ICONS[index], RoomSettings.PRESETS[index], RoomSettings.DESCRIPTIONS[index],
			settings.preset == index, func() -> void:
				# 놀이 방식을 바꿔도 따로 고른 승리 조건은 그대로 둔다(apply_preset 은 승리 조건을 기본값으로 되돌린다).
				var win := [settings.win_mode, settings.target_score, settings.rounds]
				settings.apply_preset(preset_index)
				settings.win_mode = win[0]
				settings.target_score = win[1]
				settings.rounds = win[2]
				_create(solo, false))
		# [요청 ⑧ 베타 잠금] 클래식은 어두운 막 + 사슬 + 자물쇠로 덮고 누를 수 없게 한다.
		if RoomSettings.preset_locked(index): LockCover.cover(preset_card)
	Style.section(left, "맵 테마", Style.MINT)
	var themes := HBoxContainer.new()
	themes.add_theme_constant_override("separation", 14)
	left.add_child(themes)
	var theme_group := ButtonGroup.new()
	for index in range(THEME_NAMES.size()):
		var theme_index := index
		var card := _option_card(themes, theme_group, ["pub", "arcade"][index], THEME_NAMES[index], THEME_NOTES[index],
			settings.theme_id == index, func() -> void:
				settings.theme_id = theme_index
				_create(solo, false))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# [요청 ⑧ 베타 잠금] 네온 오락실 맵 — 펍 맵을 먼저 완성한다.
		if RoomSettings.theme_locked(index): LockCover.cover(card)
	_win_column(columns, solo)
	# 오른쪽: 방 정보.
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = CREATE_COLUMN_WIDTHS[2]
	right.add_theme_constant_override("separation", 12)
	columns.add_child(right)
	Style.section(right, "방 정보", Style.PINK)
	_name_field(right)
	var room_name := LineEdit.new()
	room_name.text = settings.room_name
	room_name.max_length = 32
	room_name.text_changed.connect(func(v: String) -> void: settings.room_name = v)
	Style.row(right, "방 이름", room_name)
	if solo:
		Style.row(right, "연습 상대 봇", _stepper(settings.bot_count, 0, 3, func(v: int) -> void:
			settings.bot_count = v
			settings.capacity = v + 1))
	else:
		Style.row(right, "최대 인원", _stepper(settings.capacity, 2, 4, func(v: int) -> void: settings.capacity = v))
		Style.row(right, "비공개 · 초대 코드 필수", Style.toggle(settings.private_room, func(v: bool) -> void: settings.private_room = v))
		var pass_input := LineEdit.new()
		pass_input.secret = true
		pass_input.text = password
		pass_input.placeholder_text = "비워두면 비밀번호 없음"
		pass_input.max_length = 64
		pass_input.text_changed.connect(func(v: String) -> void: password = v)
		Style.row(right, "방 비밀번호", pass_input)
		_port_value = null
		Style.row(right, "접속 포트 (고급)", _stepper(port, 1024, 65535, func(v: int) -> void: port = v))
		Style.label(right, "같은 와이파이·LAN 친구는 초대 코드만 있으면 들어와요.", 16, Style.MUTED)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 18)
	body.add_child(actions)
	var back := Style.secondary(actions, "돌아가기", show_home if solo else _multi)
	back.custom_minimum_size.x = 240
	_attach_icon(back, "back")
	# 확정 버튼은 샌드 골드(AccentButton, 2026-11-28) — 다른 파치먼트 카드들과 구별된다.
	var go := Style.button(actions, "방 만들고 입장하기  →", func() -> void:
		settings.sanitize()
		settings.apply_beta_lock()
		host_requested.emit(settings, player_name, password, port), "AccentButton")
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.custom_minimum_size.y = 66
	go.add_theme_font_size_override("font_size", 26)
	_status_label(body)


## 가운데 칸: 승리 조건(2026-12-09 사용자 "방을 만들 때 싱글·멀티 모두 승리 조건을 고르게 — 여러 승리 조건이 있다는 걸 알려 주자").
## 카드 세 장(라운드 최고점 · 목표 점수 먼저 · 카운트다운 0) 아래에 고른 조건의 숫자(라운드 수 · 목표/시작 점수)를 둔다.
## 목표 점수·카운트다운도 최대 라운드가 지나면 그때 순위로 끝나므로 "최대 라운드"를 같이 보인다.
func _win_column(columns: Node, solo: bool) -> void:
	var middle := VBoxContainer.new()
	middle.custom_minimum_size.x = CREATE_COLUMN_WIDTHS[1]
	middle.add_theme_constant_override("separation", 12)
	columns.add_child(middle)
	Style.section(middle, "승리 조건", Style.GOLD)
	var group := ButtonGroup.new()
	_win_notes.clear()
	for index in range(RoomSettings.WIN_NAMES.size()):
		var mode := index
		var card := _option_card(middle, group, WIN_ICONS[index], RoomSettings.WIN_NAMES[index], settings.win_detail(index),
			settings.win_mode == index, func() -> void:
				settings.win_mode = mode
				_create(solo, false))
		_win_notes.append(card.find_child("Detail", true, false) as Label)
	Style.section(middle, "점수 · 라운드", Style.MINT)
	if settings.win_mode != 0:
		Style.row(middle, "시작 점수" if settings.win_mode == 2 else "목표 점수", _stepper(settings.target_score, 50, 1000, func(v: int) -> void:
			settings.target_score = v
			_refresh_win_notes(), SCORE_STEP))
	Style.row(middle, "라운드 수" if settings.win_mode == 0 else "최대 라운드", _stepper(settings.rounds, 1, 20, func(v: int) -> void:
		settings.rounds = v
		_refresh_win_notes()))


## 라운드·점수를 바꾸면 승리 조건 카드 설명의 숫자만 다시 쓴다(판 전체를 다시 만들지 않는다 → 누른 버튼이 그대로 남는다).
func _refresh_win_notes() -> void:
	for index in range(_win_notes.size()):
		if is_instance_valid(_win_notes[index]):
			_win_notes[index].text = settings.win_detail(index)


## 고를 수 있는 카드(같은 묶음에서 하나만 눌린다). 아이콘 + 제목 + 한 줄 설명.
func _option_card(parent: Node, group: ButtonGroup, icon_id: String, title: String, detail: String, selected: bool, action: Callable) -> Button:
	var card := Button.new()
	card.theme_type_variation = "ChoiceButton"
	card.toggle_mode = true
	card.button_group = group
	card.button_pressed = selected
	card.custom_minimum_size = Vector2(0, 88)
	card.pressed.connect(action)
	parent.add_child(card)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 18
	row.offset_right = -14
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var ink: Color = Style.CARD_INK if selected else Style.CREAM
	# [2026-11-29] 아이콘을 팔각 배지(카드 분류 색) 안에 넣는다 — 줄마다 배지 색이 달라 같은 모양 카드가 덜 반복돼 보인다.
	var suits: Array[Color] = [Shapes.SUIT_GREEN, Shapes.SUIT_RED, Shapes.SUIT_PLUM, Shapes.SUIT_NAVY]
	var badge := Shapes.Octagon.new(suits[group.get_buttons().size() % suits.size()] if group != null else Shapes.SUIT_GREEN, 54.0)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)
	var icon := Icon.make(icon_id, 36, Style.CREAM)
	icon.position = Vector2(9, 9)
	badge.add_child(icon)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var heading := Style.label(words, title, 22, ink)
	heading.add_theme_font_override("font", Style.font("heading"))
	var note := Style.label(words, detail, 15, Color(ink, 0.75))
	note.name = "Detail"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return card


## − 값 + 고르기(작은 화살표 숫자칸 대신 큰 버튼). step = 한 번 누를 때 바뀌는 폭.
func _stepper(value: int, low: int, high: int, action: Callable, step: int = 1) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var shown := Label.new()
	var minus := Style.secondary(box, "−", func() -> void: pass)
	minus.custom_minimum_size = Vector2(58, 50)
	shown.text = str(value)
	shown.custom_minimum_size = Vector2(110, 50)
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shown.add_theme_font_override("font", Style.font("logo"))
	shown.add_theme_font_size_override("font_size", 30)
	shown.add_theme_color_override("font_color", Style.CREAM)
	box.add_child(shown)
	var plus := Style.secondary(box, "+", func() -> void: pass)
	plus.custom_minimum_size = Vector2(58, 50)
	var change := func(delta: int) -> void:
		var next := clampi(int(shown.text) + delta, low, high)
		shown.text = str(next)
		action.call(next)
	minus.pressed.connect(change.bind(-step))
	plus.pressed.connect(change.bind(step))
	return box


func _name_field(parent: Node) -> void:
	var field := LineEdit.new()
	field.text = player_name
	field.max_length = 20
	field.text_changed.connect(func(v: String) -> void: player_name = v)
	Style.row(parent, "플레이어 이름", field)


func _join() -> void:
	_page = "join"
	_clear("초대받은 자리로", "초대 코드를 붙여 넣으면 방장 주소와 포트가 저절로 채워져요")
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 0)
	_content.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	panel.add_child(body)
	Style.section(body, "초대 코드", Style.GOLD)
	_code = LineEdit.new()
	_code.placeholder_text = "DARTY-주소-포트-방코드"
	_code.custom_minimum_size.y = 68
	_code.add_theme_font_size_override("font_size", 28)
	_code.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code.text_changed.connect(_parse_invite)
	body.add_child(_code)
	Style.section(body, "내 정보 · 접속", Style.MINT)
	_name_field(body)
	_address = LineEdit.new()
	_address.text = "127.0.0.1"
	Style.row(body, "방장 주소", _address)
	var port_box := _stepper(port, 1024, 65535, func(v: int) -> void: port = v)
	_port_value = port_box.get_child(1) as Label
	Style.row(body, "접속 포트", port_box)
	_join_password = LineEdit.new()
	_join_password.secret = true
	_join_password.placeholder_text = "비밀번호가 없으면 비워 두세요"
	Style.row(body, "방 비밀번호", _join_password)
	Style.label(body, "같은 네트워크에서 바로 연결해요. 외부 인터넷 접속은 방장의 주소·UDP 포트 설정이 필요해요.", 16, Style.MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 18)
	body.add_child(actions)
	var back := Style.secondary(actions, "돌아가기", _multi)
	back.custom_minimum_size.x = 220
	_attach_icon(back, "back")
	var go := Style.button(actions, "참가하기  →", func() -> void:
		var parts := _code.text.strip_edges().split("-")
		var code: String = parts[-1] if parts.size() == 4 else _code.text.strip_edges()
		join_requested.emit(player_name, _address.text, port, code, _join_password.text), "AccentButton")
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.custom_minimum_size.y = 62
	go.add_theme_font_size_override("font_size", 24)
	_status_label(body)


func _status_label(parent: Node) -> void:
	_status = Style.label(parent, "", 18, Style.PINK)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size.x = 560
	_status.add_theme_color_override("font_outline_color", Style.INK)
	_status.add_theme_constant_override("outline_size", 6)


func _parse_invite(value: String) -> void:
	var parts := value.strip_edges().split("-")
	if parts.size() == 4 and parts[0].to_upper() == "DARTY" and parts[2].is_valid_int():
		_address.text = parts[1]
		port = clampi(int(parts[2]), 1024, 65535)
		if _port_value != null: _port_value.text = str(port)


func show_status(value: String, busy: bool = false) -> void:
	if is_instance_valid(_status): _status.text = value
	_set_busy(_content, busy)


func _set_busy(node: Node, busy: bool) -> void:
	for item in node.get_children():
		if item is Button and item.text.contains("→"): item.disabled = busy
		_set_busy(item, busy)
