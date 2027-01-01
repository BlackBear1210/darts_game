extends Control
## F5 시작 화면(2026-10-30 디자인 개편). 방 연결을 소유하지 않고 선택된 값을 Main 에 전달한다.
##
## [구성] 뒤: 실제 3D 펍과 과녁(lobby_backdrop.gd) · 위: 어둡게 감싸는 그늘 · 가운데: 로고 + 메뉴(요청: 가운데 배치)
## · 오른쪽 아래: 토큰 · 크레딧 · 왼쪽 아래: 버전. 마우스 포인터는 3D 다트(ui/dart_cursor.gd)이고 버튼을 맞히면 눌린다.
## 과녁을 클릭하면 연습 다트가 진짜로 날아가 꽂히고 점수가 뜬다(기록 없음).
##
## [페이지] home → create(혼자 하기 · 방 만들기) 또는 join(같이 하기), credits(크레딧) → licenses(라이선스 전문). 페이지는 _page 에 이름을 두고 매번 새로 만든다.
##
## [2026-11-29 모양 다양화 — 사용자 "너무 일정한 모양 · 다트와 방해 카드 게임이라는 정체성"]
##   싱글·멀티 메뉴 = 입장권 모양 카드(양옆 반원 홈 + 안쪽 선 + 아래 체크무늬 띠, 카드 분류 색으로 서로 다르게),
##   아이콘 = 동그라미 대신 카드 그림의 팔각 배지, 오른쪽 = 카드 모서리 숫자처럼 "1P"·"2-4P".
##   멀티 화면 선택 카드 = 테이블에 놓인 카드처럼 서로 반대로 살짝 기울임, 페이지 제목 아래 = 다트판 겹링 띠.
##   첫 화면 왼쪽 = 실제 방해 카드 세 장 부채(2026-12-11 섞은 안에서 뺐다 · 파일 lobby/card_fan.gd 도 지움, git 기록에 있다).
##
## [2026-12-11 섞은 안 — 사용자 "이걸로 우리 ui는 픽스" → "게임 메뉴에 실제로 넣자"]
##   첫 화면 = 왼쪽 위 DARTY 로고 + 왼쪽에 간판 글자 다섯 줄(혼자 하기 · 같이 하기 · 방 만들기 · 설정 · 나가기).
##   마우스를 올리면 글자에 불이 들어온다(ui/sign_parts.gd SignWord). 입장권 카드 메뉴 · 카드 부채 · 멀티 고르기 화면은 뺐다
##   (같이 하기 = 초대받은 방 참가 · 방 만들기 = 멀티 방 만들기로 바로 간다).
##   설정 창이 열리면 메뉴를 숨겨 펍만 남긴다(set_covered · app/main.gd).
##
## [2026-12-12 사용자 "어제 바꾼 UI 가 왜 아직 남아있어"] 방 만들기 · 참가 화면도 설정 창과 같은 섞은 안으로 다시 짰다.
##   뒤 펍은 흐리게(Sign.blur_backdrop) · 왼쪽 위 큰 간판 제목(혼자 하기 · 방 만들기 · 같이 하기) · 줄 = 이름 + 고르기 낱말 / 칸 막대 · 숫자 칸 /
##   공개 · 비공개 / 입력 칸 · 아래 = "뒤로" + 확인 낱말(입장 · 참가)과 다트판 버튼. 예전 배지 카드 · 사슬 자물쇠 · 금색 화살표 버튼은 뺐다
##   (잠긴 항목은 설정 창처럼 흐린 낱말 + "잠김").

signal host_requested(settings: RoomSettings, player_name: String, password: String, port: int)
signal join_requested(player_name: String, address: String, port: int, code: String, password: String)
signal tutorial_requested
signal settings_requested
signal login_requested
## 접속을 기다리다가 뒤로 갔다.
signal connect_cancelled

const Style = preload("res://ui/lounge_style.gd")
const Cursor = preload("res://ui/dart_cursor.gd")
const Logo = preload("res://ui/darty_logo.gd")
const Backdrop = preload("res://lobby/lobby_backdrop.gd")
const PlayerWallet = preload("res://app/player_wallet.gd")
const Sign = preload("res://ui/sign_parts.gd")
const Credits = preload("res://lobby/credits.gd")
## [2026-12-04 요청 ⑧] 잠긴 칸(클래식 · 네온 오락실)을 덮는 어두운 막 + 사슬 + 자물쇠.
## 첫 화면 자리(1920×1080 기준 — 시안 mock6 과 같다): 로고 상자 · 메뉴 첫 줄 왼쪽 위 · 줄 간격.
## [2026-12-14 사용자 "DARTY 글자를 조금만 내리자"(캡처에 그린 상자 = 약 y 105~279)] 로고 상자 y 40 → 110.
##   x 70 → 112: 로고 D 앞면 왼쪽 끝을 메뉴 글자 왼쪽 끝(x 117)에 맞춰 한 기둥으로 읽히게.
##   크기 503×258 → 444×237(약 12% 작게): 오른쪽으로 옮긴 만큼 Y · 다트가 점수판 캐비닛 위 전구 줄에 닿지 않게(다트 끝 x 556).
const LOGO_RECT := Rect2(112, 110, 444, 237)
const MENU_AT := Vector2(112, 352)
const MENU_STEP: float = 92.0
## 첫 화면 메뉴 낱말(ui/sign_parts.gd WORDS).
const HOME_MENU: Array[String] = ["solo", "together", "create", "tutorial", "settings", "quit"]
const THEME_NAMES: Array[String] = ["따뜻한 펍", "네온 오락실"]
## 방 만들기 · 참가 화면(설정 창과 같은 자리 · 크기): 제목 · 두 칸 왼쪽 x · 첫 줄 y · 줄 이름 폭 · 줄 높이 · 아래 줄 y · 확인 과녁 x.
const PAGE_TITLE_AT := Vector2(96, 64)
const PAGE_TITLE_SCALE: float = 1.3
const PAGE_COLUMNS: Array[float] = [104.0, 1010.0]
const PAGE_TOP: float = 236.0
const PAGE_LABEL_WIDTH: float = 210.0
const PAGE_ROW_HEIGHT: float = 64.0
const PAGE_BOTTOM_Y: float = 905.0
const CONFIRM_X: float = 640.0
## 목표 · 시작 점수 막대 한 칸(설정 창 방장 탭도 같은 단위).
const SCORE_STEP: int = 50
const PUBLIC_NOTE := "주소와 포트를 아는 사람은 누구나 들어와요."
const ONLINE_NOTE := "방을 만들면 나오는 초대 코드를 친구에게 알려 주세요."
const PRIVATE_NOTE := "초대 코드가 있어야 들어와요. 비밀번호는 비워 둬도 돼요."

var settings := RoomSettings.new()
## 방 만들기 화면이 처음 골라 두는 놀이 방식. 2026-11-29 사용자 결정: 우리 기본 방은 "파티 · 변수가 가득"(특수 카드·소품·펍).
const DEFAULT_PRESET: int = 1
var player_name: String = TranslationServer.translate("플레이어")
var password: String = ""
var port: int = 7000
## 방 코드만으로 만나는 판(EOS). 주소 · 포트 줄을 숨긴다(app/main.gd 가 정한다).
var online: bool = false
## 로컬 개발 계정 서버에 이어 켰는가(--backend-url). 이때만 로그인을 보인다.
var accounts: bool = false
var _backdrop: Control
var _logo: Control
## 방 만들기 · 참가 화면 부품을 담는 판(화면 전체, 자리는 절대 좌표).
var _pages: Control
var _status: Label
var _page: String = "home"
var _address: LineEdit
var _code: LineEdit
var _join_password: LineEdit
var _port_stepper: Sign.Stepper
## 방 만들기 · 방 공개 줄의 안내와 비밀번호 줄(비공개일 때만 보인다).
var _privacy_note: Label
var _password_row: Control
## 확인 과녁(입장 · 참가) — 연결 중에는 누를 수 없다(show_status).
var _confirm: Sign.BullButton
var _popups: Array[Dictionary] = []
var _pointer: Control
## 첫 화면(로고 + 간판 메뉴 + 알림 줄). 다른 화면에서는 숨긴다.
var _home: Control
## 오른쪽 아래 낱말(크레딧). 첫 화면에서만 보인다.
var _links: Control
## 설정 창이 열려 있는 동안 숨기는 것들(메뉴 · 페이지 · 구석 글자).
var _covered_nodes: Array[Control] = []
var _covered: bool = false
## 승리 조건 카드의 설명 글(라운드·점수를 바꾸면 숫자만 다시 쓴다).
var _win_note: Label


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
	_build_home()
	_pages = Control.new()
	_pages.name = "Pages"
	_pages.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pages)
	_covered_nodes.append(_pages)
	_corner_items()
	for corner in [get_node("CornerLinks"), get_node("TokenWallet"), get_node("Version"), get_node("BoardTip")]:
		_covered_nodes.append(corner)
	_pointer = Cursor.new()
	_pointer.empty_target = func(point: Vector2) -> bool:
		return _page == "home" and _backdrop != null and _backdrop.throw_at(point)
	add_child(_pointer)
	show_home()


func _corner_items() -> void:
	var links := HBoxContainer.new()
	links.name = "CornerLinks"
	_links = links
	links.alignment = BoxContainer.ALIGNMENT_END
	links.add_theme_constant_override("separation", 14)
	add_child(links)
	links.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	links.offset_left = -520
	links.offset_right = -48
	links.offset_top = -96
	links.offset_bottom = -40
	if accounts: _corner_link(links, "로그인", func() -> void: login_requested.emit())
	_corner_link(links, "크레딧", show_credits).name = "Credits"
	# 토큰(2026-11-23): 크레딧 낱말 위에 지금 잔액. 경기를 하지 않아도 여기서 바로 보인다.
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
	var version := Style.label(self, "버전 %s" % ProjectSettings.get_setting("application/config/version"), 17, Style.MUTED)
	version.name = "Version"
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


func _corner_link(parent: Control, text: String, action: Callable) -> Sign.SignText:
	var link := Sign.SignText.new(text, 24)
	link.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	link.pressed.connect(action)
	parent.add_child(link)
	return link


func _process(delta: float) -> void:
	# 경기 중에는 첫 화면이 안 보인다 — 매 프레임 글자색을 다시 넣지 않는다.
	if not is_visible_in_tree() and _popups.is_empty():
		return
	var tip := get_node_or_null("BoardTip") as Label
	if tip != null:
		tip.visible = _page == "home" and _backdrop != null and not _covered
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
## 지금 페이지 부품을 지우고, 첫 화면이 아니면 흐린 뒤 화면 + 큰 제목(title_key = ui/sign_parts.gd WORDS 낱말)을 건다.
func _clear(title_key: String = "") -> void:
	for child in _pages.get_children():
		_pages.remove_child(child)
		child.queue_free()
	_status = null
	_confirm = null
	_port_stepper = null
	_win_note = null
	_home.visible = _page == "home"
	_links.visible = _page == "home" and not _covered
	if _page == "home":
		_logo.replay()
		return
	_pages.add_child(Sign.blur_backdrop(0.5))
	var title := Sign.SignWord.new(title_key, PAGE_TITLE_SCALE)
	title.passive = true
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.position = PAGE_TITLE_AT
	title.selected = true
	title.light_now()
	_pages.add_child(title)


## 첫 화면 부품을 한 번 만든다: 왼쪽 위 로고 + 간판 메뉴 여섯 줄 + 그 아래 알림 줄.
func _build_home() -> void:
	_home = Control.new()
	_home.name = "Home"
	_home.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_home)
	_covered_nodes.append(_home)
	_logo = Logo.new()
	_home.add_child(_logo)
	_logo.position = LOGO_RECT.position
	_logo.custom_minimum_size = LOGO_RECT.size
	_logo.size = LOGO_RECT.size
	var actions: Array[Callable] = [func() -> void: _create(true), _join, func() -> void: _create(false),
		func() -> void: tutorial_requested.emit(),
		func() -> void: settings_requested.emit(), func() -> void: get_tree().quit()]
	for index in HOME_MENU.size():
		var word := Sign.SignWord.new(HOME_MENU[index])
		word.name = "Menu_" + HOME_MENU[index]
		word.position = MENU_AT + Vector2(0, MENU_STEP * index)
		word.pressed.connect(actions[index])
		_home.add_child(word)


## Esc 로 닫을 수 있는 화면이 떠 있으면 닫는다(app/main.gd _input 이 설정 창보다 먼저 묻는다).
## [2026-12-16 사용자 "로비에서 Esc 누르면 다른 설정이 켜진다"] 방 만들기·같이 하기 화면에서 Esc 는
## "뒤로" 와 같아야 하는데, 아무도 받지 않아 설정 창이 대신 열렸다.
func close_page() -> bool:
	if _page == "home":
		return false
	if _page == "licenses": show_credits()
	else: show_home()
	return true


func show_home() -> void:
	if online and is_instance_valid(_confirm) and _confirm.disabled:
		connect_cancelled.emit()
	_page = "home"
	_clear()
	# 알림 줄(연결 실패 등)은 메뉴 바로 아래 왼쪽.
	var old := _home.get_node_or_null("HomeStatus")
	if old != null:
		old.free()
	_status_label(_home)
	_status.name = "HomeStatus"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_status.position = MENU_AT + Vector2(4, MENU_STEP * HOME_MENU.size() + 6)
	_status.size = Vector2(700, 60)


## 설정 창이 첫 화면 위에 열려 있는 동안 메뉴 · 페이지 · 구석 글자를 숨긴다(시안: 설정 창 뒤에는 펍만 보인다).
func set_covered(on: bool) -> void:
	_covered = on
	for node in _covered_nodes:
		if is_instance_valid(node):
			node.visible = not on and (_page == "home" or node not in [_home, _links])


## 페이지 한 칸(줄 묶음). index 0 = 왼쪽 · 1 = 오른쪽.
func _column(index: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.position = Vector2(PAGE_COLUMNS[index], PAGE_TOP)
	column.custom_minimum_size.x = 820.0
	column.add_theme_constant_override("separation", 6)
	_pages.add_child(column)
	return column


## 한 줄: 왼쪽 이름(간판 고딕) + 오른쪽 조작 부품. 설정 창 _row 와 같은 모양.
func _row(column: Control, text: String, control: Control) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 18)
	line.custom_minimum_size.y = PAGE_ROW_HEIGHT
	var name := Sign.label(line, text, 28)
	name.custom_minimum_size.x = PAGE_LABEL_WIDTH
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(control)
	column.add_child(line)


## 줄 아래 짧은 안내 한 줄(흐린 글자). 줄 이름 칸만큼 들여 쓴다.
func _hint(column: Control, text: String) -> Label:
	var item := Sign.label(column, text, 18, Sign.MUTED)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.custom_minimum_size = Vector2(760, 0)
	return item


## 아래 줄: 왼쪽 "뒤로", 가운데 확인 낱말(confirm_key) + 다트판 버튼, 그 오른쪽 = 알림 한 줄(연결 중 · 실패).
func _page_bottom(confirm_key: String, action: Callable) -> void:
	_back()
	var word := Sign.SignWord.new(confirm_key)
	_confirm = Sign.BullButton.new(action)
	_confirm.attach(word)
	var body := _confirm.body_rect()
	_confirm.position = Vector2(CONFIRM_X - body.position.x, PAGE_BOTTOM_Y - body.get_center().y)
	word.position = Vector2(CONFIRM_X - word.size.x - 18, PAGE_BOTTOM_Y - word.size.y * 0.5)
	_pages.add_child(word)
	_pages.add_child(_confirm)
	_status = Sign.label(_pages, "", 22, Sign.LED)
	_status.position = Vector2(CONFIRM_X + body.size.x + 34, PAGE_BOTTOM_Y - 32)
	_status.size = Vector2(800, 64)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _back() -> void:
	var back := Sign.SignWord.new("back")
	back.position = Vector2(PAGE_COLUMNS[0], PAGE_BOTTOM_Y - back.size.y * 0.5)
	back.pressed.connect(close_page)
	_pages.add_child(back)


## 크레딧: 만든 사람과 재료의 출처(글은 lobby/credits.gd).
func show_credits() -> void:
	_page = "credits"
	_clear("credits")
	var sides: Array[Array] = [Credits.LEFT, Credits.right(online)]
	for index: int in sides.size():
		var column: VBoxContainer = _column(index)
		column.add_theme_constant_override("separation", 10)
		for section: Array in sides[index]:
			Sign.label(column, section[0], 24, Sign.LED)
			for line: String in section[1]:
				Sign.label(column, line, 26)
			var gap := Control.new()
			gap.custom_minimum_size.y = 26
			column.add_child(gap)
	_back()
	var more: Sign.SignText = _corner_link(_pages, "라이선스 전문", _show_licenses)
	more.name = "Licenses"
	more.position = Vector2(PAGE_COLUMNS[1], PAGE_BOTTOM_Y - more.custom_minimum_size.y * 0.5)


func _show_licenses() -> void:
	_page = "licenses"
	_clear("credits")
	var text := RichTextLabel.new()
	text.name = "LicenseText"
	text.position = Vector2(PAGE_COLUMNS[0], 200)
	text.size = Vector2(1712, 640)
	# 글이 길어(엔진 구성 요소 전부) 나눠서 그린다. 한 번에 하면 화면이 잠깐 멈춘다.
	text.threaded = true
	text.add_theme_font_size_override("normal_font_size", 19)
	text.add_theme_color_override("default_color", Sign.ROW_TEXT)
	Sign.thin_scrollbar(text.get_v_scroll_bar())
	text.text = Credits.licenses(online)
	_pages.add_child(text)
	_back()


## 튜토리얼을 마치고 "혼자 하기"를 골랐다(app/main.gd).
func open_solo() -> void:
	_create(true)


func at_home() -> bool:
	return _page == "home"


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
	_clear("solo" if solo else "create")
	# 왼쪽 칸: 경기 규칙. 고르기 낱말을 바꾸면 페이지를 다시 만든다(숫자 줄 이름 · 안내가 바뀐다) — 누른 신호 안에서 지우지 않게 미룬다.
	var rules := _column(0)
	var presets: Array = []
	for name in RoomSettings.PRESETS:
		presets.append(name.get_slice(" · ", 0))
	_row(rules, "놀이 방식", Sign.choice(presets, settings.preset, func(v: int) -> void:
		# 놀이 방식을 바꿔도 따로 고른 승리 조건은 그대로 둔다(apply_preset 은 승리 조건을 기본값으로 되돌린다).
		var win := [settings.win_mode, settings.target_score, settings.rounds]
		settings.apply_preset(v)
		settings.win_mode = win[0]
		settings.target_score = win[1]
		settings.rounds = win[2]
		_create.call_deferred(solo, false), RoomSettings.LOCKED_PRESETS))
	_hint(rules, RoomSettings.DESCRIPTIONS[settings.preset])
	# 승리 조건(2026-12-09 사용자 "방을 만들 때 싱글·멀티 모두 승리 조건을 고르게"). 목표 점수 · 카운트다운도 최대 라운드가 지나면 그때 순위로 끝난다.
	_row(rules, "승리 조건", Sign.choice(RoomSettings.WIN_NAMES, settings.win_mode, func(v: int) -> void:
		settings.win_mode = v
		_create.call_deferred(solo, false), [], 24))
	_win_note = _hint(rules, settings.win_detail(settings.win_mode))
	if settings.win_mode != 0:
		_row(rules, "시작 점수" if settings.win_mode == 2 else "목표 점수", Sign.LevelBar.new(settings.target_score, 50, 1000, SCORE_STEP, func(v: float) -> void:
			settings.target_score = int(v)
			_refresh_win_note()))
	_row(rules, "라운드 수" if settings.win_mode == 0 else "최대 라운드", Sign.LevelBar.new(settings.rounds, 1, 20, 1, func(v: float) -> void:
		settings.rounds = int(v)
		_refresh_win_note()))
	_row(rules, "맵", Sign.choice(THEME_NAMES, settings.theme_id, func(v: int) -> void: settings.theme_id = v, RoomSettings.LOCKED_THEMES))
	_hint(rules, "방에 들어간 뒤에도 방장은 설정에서 규칙을 더 바꿀 수 있어요.")
	# 오른쪽 칸: 방 정보.
	var room := _column(1)
	_row(room, "플레이어 이름", _name_field())
	var room_name := Sign.field(tr(settings.room_name))
	room_name.max_length = 32
	room_name.text_changed.connect(func(v: String) -> void: settings.room_name = v)
	_row(room, "방 이름", room_name)
	if solo:
		_row(room, "연습 상대 봇", Sign.NumberPick.new([0, 1, 2, 3], settings.bot_count, func(v: int) -> void:
			settings.bot_count = v
			settings.capacity = v + 1))
	else:
		_row(room, "최대 인원", Sign.NumberPick.new([2, 3, 4], settings.capacity, func(v: int) -> void: settings.capacity = v))
		_privacy_rows(room)
		if not online:
			_row(room, "접속 포트", Sign.Stepper.new(port, 1024, 65535, 1, func(v: float) -> void: port = int(v)))
			_hint(room, "같은 와이파이나 LAN 에 있는 친구는 초대 코드만 있으면 들어와요.")
	_page_bottom("enter", func() -> void:
		settings.sanitize()
		settings.apply_beta_lock()
		# 비밀번호는 비공개 방에서만 쓴다(공개 방은 칸이 숨어 있으니 남아 있던 글자를 보내지 않는다).
		host_requested.emit(settings, player_name, password if settings.private_room else "", port))


## 방 공개 고르기(2026-12-14 사용자 "비공개 방 온오프 버튼은 이상해" → 시소 스위치 대신 공개 · 비공개 낱말).
## 비공개를 고를 때만 비밀번호 칸이 보인다.
func _privacy_rows(room: Control) -> void:
	_row(room, "방 공개", Sign.choice(["공개", "비공개"], 1 if settings.private_room else 0, func(v: int) -> void:
		settings.private_room = v == 1
		_show_privacy()))
	_privacy_note = _hint(room, "")
	var pass_input := Sign.field(password, "없으면 비워 두세요", true)
	pass_input.max_length = 64
	pass_input.text_changed.connect(func(v: String) -> void: password = v)
	_row(room, "방 비밀번호", pass_input)
	_password_row = pass_input.get_parent()
	_show_privacy()


func _show_privacy() -> void:
	_privacy_note.text = PRIVATE_NOTE if settings.private_room else ONLINE_NOTE if online else PUBLIC_NOTE
	_password_row.visible = settings.private_room


## 라운드 · 점수를 바꾸면 승리 조건 안내의 숫자만 다시 쓴다(페이지 전체를 다시 만들지 않는다 → 고르던 칸 막대가 그대로 남는다).
func _refresh_win_note() -> void:
	if is_instance_valid(_win_note):
		_win_note.text = settings.win_detail(settings.win_mode)


func _name_field() -> LineEdit:
	var field := Sign.field(player_name)
	field.max_length = 20
	field.text_changed.connect(func(v: String) -> void: player_name = v)
	return field


func _join() -> void:
	_page = "join"
	_clear("together")
	var body := _column(0)
	if online:
		_join_online(body)
		return
	_code = Sign.field("", "DARTY-주소-포트-방코드", false, 560.0, 28)
	_code.text_changed.connect(_parse_invite)
	_row(body, "초대 코드", _code)
	_hint(body, "초대 코드를 붙여 넣으면 방장 주소와 포트가 저절로 채워져요.")
	_row(body, "플레이어 이름", _name_field())
	_address = Sign.field("127.0.0.1")
	_row(body, "방장 주소", _address)
	_port_stepper = Sign.Stepper.new(port, 1024, 65535, 1, func(v: float) -> void: port = int(v))
	_row(body, "접속 포트", _port_stepper)
	_join_password = Sign.field("", "없으면 비워 두세요", true)
	_row(body, "방 비밀번호", _join_password)
	_hint(body, "같은 네트워크에서는 바로 연결돼요. 인터넷으로 들어오려면 방장이 UDP 포트를 열어 두어야 해요.")
	_page_bottom("join", func() -> void:
		var parts := _code.text.strip_edges().split("-")
		var code: String = parts[-1] if parts.size() == 4 else _code.text.strip_edges()
		join_requested.emit(player_name, _address.text, port, code, _join_password.text))


## 인터넷 방 참가: 주소 · 포트 없이 초대 코드만 넣는다.
func _join_online(body: Control) -> void:
	_code = Sign.field("", "초대 코드", false, 560.0, 28)
	_row(body, "초대 코드", _code)
	_hint(body, "방장이 알려 준 초대 코드 여섯 글자를 넣으세요.")
	_row(body, "플레이어 이름", _name_field())
	_join_password = Sign.field("", "없으면 비워 두세요", true)
	_row(body, "방 비밀번호", _join_password)
	_page_bottom("join", func() -> void:
		join_requested.emit(player_name, "", port, _code.text, _join_password.text))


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
		if _port_stepper != null: _port_stepper.set_value(port)


## 알림 한 줄(연결 중 · 실패). busy = 연결을 기다리는 중(확인 과녁을 잠근다).
func show_status(value: String, busy: bool = false) -> void:
	if is_instance_valid(_status): _status.text = value
	if is_instance_valid(_confirm): _confirm.disabled = busy
