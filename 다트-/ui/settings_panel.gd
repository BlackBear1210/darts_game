extends CanvasLayer
## ESC 설정 창. 적용 요청은 반드시 NetworkSession의 검증을 지난다.
##
## [2026-12-11 섞은 안] 사용자가 고른 시안("이걸로 우리 ui는 픽스") 그대로 다시 짰다 → "섞은 안 UI 게임 메뉴에 실제로 넣자".
##   판(상자) 없이 화면 왼쪽 어두운 곳에 간판 글자를 바로 건다(ui/sign_parts.gd).
##   위: 큰 "설정" · 탭(소리 화면 조작 음성 + 방장 "방 규칙" · 개발자) — 고른 탭에 불이 켜진다.
##   줄: 이름 + LED 막대(끌기) / 빨간 시소 스위치 / 고르기 낱말 / ‹ 항목 ›.
##   아래: 첫 화면 = "뒤로" · 방 안(라운지 · 경기) = "계속하기" / "방 나가기" · 가운데 = "적용" + 작은 다트판(2026-12-14 과녁 불을 20칸 다트판으로).
##   방 안에서 열면 뒤 화면을 흐리고 어둡게 한다(Sign.blur_backdrop). 첫 화면에서는 메뉴를 숨기고(app/main.gd) 펍만 남긴다.
##   예전의 긴 설명 줄은 거의 뺐다(사용자 "AI 티" 규칙 — 꾸밈말 · 설명줄 금지).
## [적용] 다트판 버튼 = 개인 설정 저장 + (방장이고 방 규칙을 바꿨으면) 방 규칙 보내기. 칸 막대 · 켬 · 끔은 움직이는 즉시 적용되고
##   저장만 다트판 버튼이 한다(예전 "적용하고 닫기"와 같다). 저장하지 않고 닫으면 이번 실행 동안만 유지된다.
signal closed
signal leave_requested
## 개인 설정에서 개발자 모드를 켜고 껐다(app/main.gd 가 받아 경기·연결에 알린다).
signal developer_changed(on: bool)
const Style = preload("res://ui/lounge_style.gd")
const Sign = preload("res://ui/sign_parts.gd")
const Look = preload("res://ui/ui_look.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const PlayerWallet = preload("res://app/player_wallet.gd")
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const CardPicker = preload("res://ui/card_picker.gd")
const VoiceChat = preload("res://network/voice_chat.gd")
const Sfx = preload("res://art/audio/sfx.gd")
## 소리 막대를 끄는 동안 들려주는 견본 소리 간격(ms) — 막대를 끌면 값이 한 칸마다 바뀌므로 너무 자주 나지 않게.
const PREVIEW_GAP_MS: int = 180

## 자리(1920×1080 화면 기준 — 시안 mock6 settings_layout 과 같다).
const TITLE_AT := Vector2(96, 64)
const TAB_AT := Vector2(104, 196)
const TAB_GAP := 30.0
## 줄이 들어가는 칸. 아래 끝은 방 안의 "계속하기"(y 약 834) 위에서 멈춘다. 넘치면 스크롤.
const BODY := Rect2(96, 276, 770, 538)
const LABEL_WIDTH := 210.0
const ROW_HEIGHT := 64.0
const BOTTOM_Y := 905.0
const LEFT_X := 104.0
const POWER_X := 640.0
## 목표 점수 칸 막대 한 칸(방 만들기 화면 FrontDoor.SCORE_STEP 과 같은 단위).
const SCORE_STEP: int = 50
## 줄 이름 옆 "?" 설명(2026-12-14 사용자 "이름이 무슨 뜻인지 헷갈린다"). 줄 이름 → 설명 줄들.
## 뜻이 뻔한 줄(전체 · 음악 · 맵 …)에는 달지 않는다. 이름을 바꾸면 여기 열쇠도 같이 바꾼다.
const HELP := {
	"효과음": ["다트를 던지고 꽂히는 소리, 카드 · 토큰 · 카운트다운 소리예요."],
	"물건 소리": ["펍 물건을 던지고 · 깨뜨리고 · 건드리는 소리예요.", "술잔 · 종 · 맥주 통 · 주크박스 버튼"],
	"메뉴 소리": ["메뉴와 버튼을 누를 때 나는 소리예요."],
	"감정표현": ["감정표현을 띄울 때 나는 소리예요."],
	"다른 창 보면 음소거": ["게임 창을 내리거나 다른 창을 보면", "게임 소리를 모두 꺼요."],
	"프레임 제한": ["1초에 화면을 몇 장까지 그릴지 정해요.", "모니터보다 높이면 화면이 갈라져 보일 수 있어요."],
	"음주 연출": ["술을 마시면 취해서 조준이 흔들려요."],
	"취기": ["취했을 때 조준이 흔들리는 세기예요.", "0 = 안 흔들림 · 3 = 많이 흔들림"],
	"라운드마다 한 잔": ["라운드마다 카드를 받을 때 모두 한 잔씩 마셔요.", "취기가 올라 조준이 더 흔들려요. 음주 연출이 켜져 있을 때만."],
	"소품 방해": ["펍 물건을 집고 · 마시고 · 던질 수 있어요.", "끄면 물건은 구경만 해요."],
	"꼴찌 벌칙": ["경기가 끝나면 꼴찌를 과녁판에 세우고 나머지가 던져요.", "끄면 바로 결과 화면으로 가요."],
}
## 탭: 모드 이름 → 간판 낱말 그림(art/ui/sign/<그림>_off.png).
const TABS: Array = [["sound", "sound"], ["screen", "screen"], ["controls", "controls"], ["voice", "voice"]]
## 예전 모드 이름(main.open_settings · game.gd 가 넘긴다) → 새 탭.
const OLD_MODES := {"personal": "sound", "room": "rules", "developer": "dev"}
## 조준점 색 고르기(첫 칸 = 기본 크림).
const RETICLE_COLORS: Array[String] = ["ffe6ae", "ffffff", "ff5a4e", "ffd23f", "6fe3a6", "5ec8ff"]
var session: NetworkSession
## 경기 화면(개발자 탭의 카드 시험대·경기 조작이 쓴다). 로비에서 열면 null 이다.
## 경기 화면(game/game.gd GameView). 첫 화면에서 경기 스크립트까지 읽지 않도록 바탕 형으로 적는다(app/main.gd).
var game: Node3D
var developer: bool = false
## 카드 시험대가 고른 대상(0 = 지금 던지는 사람, 그 뒤는 플레이어 순서).
var _bench_target: int = 0
var mode: String = "sound"
var _root: Control
var _scroll: ScrollContainer
var _body: VBoxContainer
var _draft: RoomSettings
const LEAVE_WARNING := "나가면 방이 닫히고 모두 나가게 돼요. 한 번 더 누르면 나가요."
var _note: Label
var _tabs: Dictionary = {}
## 음성 채팅 마이크 테스트 막대(음성 탭에 있을 때만).
var _meter: VoiceMeter
## 마지막으로 견본 소리를 낸 시각(ms).
var _preview_at: int = -PREVIEW_GAP_MS


## 마이크 테스트 막대: LED 점이 지금 마이크 크기만큼 켜지고(말하기 조건을 넘으면 LED 색, 아니면 흐린 색) 금색 세로줄 = 음성 감지 문턱.
class VoiceMeter extends Control:
	var voice: VoiceChat

	func _init() -> void:
		custom_minimum_size = Vector2(410, 46)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color("17120f")
		plate.border_color = Color("3b2f25")
		plate.set_border_width_all(1)
		plate.set_corner_radius_all(7)
		draw_style_box(plate, Rect2(Vector2(0, 4), Vector2(size.x, size.y - 8)))
		var level: float = voice.mic_level if voice != null else 0.0
		var lit: Color = Sign.LED if voice != null and voice.mic_open else Sign.MUTED
		for i in 24:
			var t := float(i) / 23.0
			var at := Vector2(22 + (size.x - 44) * t, size.y * 0.5)
			draw_circle(at, 4.6 if t <= level else 4.0, lit if t <= level else Sign.LED_OFF, true, -1, true)
		if voice != null and Preferences.voice_mode == Preferences.VOICE_DETECT:
			var x: float = 22 + (size.x - 44) * VoiceChat.meter(VoiceChat.vad_threshold_db())
			draw_line(Vector2(x, 6), Vector2(x, size.y - 6), Style.GOLD, 3.0)


## 조준점 색 한 칸(동그라미). 고른 칸은 크림 고리.
class Swatch extends BaseButton:
	var color: Color

	func _init(value: Color) -> void:
		color = value
		toggle_mode = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(44, 44)
		toggled.connect(func(_on: bool) -> void: queue_redraw())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var center := size * 0.5
		draw_circle(center + Vector2(0, 2), 15, Color(0, 0, 0, 0.5), true, -1, true)
		draw_circle(center, 14, color, true, -1, true)
		if button_pressed or is_hovered():
			draw_arc(center, 19, 0, TAU, 32, Sign.FACE_ON if button_pressed else Sign.FACE_OFF, 3.0, true)


func _ready() -> void:
	layer = 30
	# 전단지(ui/flyer_popups.gd)가 이 창이 떠 있는지 이 이름으로 안다.
	add_to_group(&"settings_panel")
	mode = OLD_MODES.get(mode, mode)
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.theme = Style.theme()
	add_child(_root)
	_backdrop()
	var title := Sign.SignWord.new("title")
	title.passive = true
	title.glow_gain = 1.15
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.position = TITLE_AT
	title.selected = true
	_root.add_child(title)
	var tabs: Array = TABS.duplicate()
	if session != null and session.is_room_host():
		tabs.append(["rules", "rules"])
		if developer and session.is_host():
			tabs.append(["dev", "dev"])
	if not tabs.any(func(item: Array) -> bool: return item[0] == mode):
		mode = "sound"
	var group := ButtonGroup.new()
	var x := TAB_AT.x
	for item: Array in tabs:
		var key: String = item[0]
		var tab := Sign.SignWord.new(item[1])
		tab.toggle_mode = true
		tab.button_group = group
		tab.button_pressed = key == mode
		tab.selected = key == mode
		tab.light_now()
		tab.position = Vector2(x, TAB_AT.y)
		tab.toggled.connect(func(on: bool) -> void:
			tab.selected = on
			if on and mode != key:
				mode = key
				_render())
		_root.add_child(tab)
		_tabs[key] = tab
		x += tab.size.x + TAB_GAP
	_scroll = ScrollContainer.new()
	_scroll.position = BODY.position
	_scroll.size = BODY.size
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_thin_scrollbar(_scroll.get_v_scroll_bar())
	_root.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 6)
	_scroll.add_child(_body)
	_bottom()
	_draft = RoomSettings.from_snapshot(session.room.settings.to_snapshot()) if session != null else RoomSettings.new()
	_root.add_child(preload("res://ui/dart_cursor.gd").new())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# 설정 창이 열려 있는 동안은 방이 없어도 마이크를 열어 테스트 막대를 움직인다.
	if _voice() != null: _voice().monitoring = true
	_render()


## 메뉴 모양을 바꿨다: 창 전체(제목 · 탭 · 아래 줄 · 줄)를 새 모양으로 다시 만든다. 보던 탭은 그대로.
func _relook() -> void:
	_tabs.clear()
	if is_instance_valid(_root):
		remove_child(_root)
		_root.queue_free()
	_ready()


## 방 안(라운지 · 경기)에서 연 창인가. 아래 버튼(계속하기 · 방 나가기)과 뒤 화면 흐림이 달라진다.
func _in_room() -> bool:
	return session != null and session.local_peer_id != 0


## 뒤 화면: 방 안 = 흐림 + 어둡게, 첫 화면 = 왼쪽 그늘만(펍은 그대로 보인다). 둘 다 글자 뒤 왼쪽을 더 어둡게 한다.
func _backdrop() -> void:
	if _in_room():
		_root.add_child(Sign.blur_backdrop(0.4))
	var shade := TextureRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.04, 0.024, 0.016, 0.66 if _in_room() else 0.6))
	gradient.set_color(1, Color(0.04, 0.024, 0.016, 0.0))
	gradient.add_point(0.35, Color(0.04, 0.024, 0.016, 0.42 if _in_room() else 0.36))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 4
	texture.fill_to = Vector2(0.65, 0.0)
	shade.texture = texture
	_root.add_child(shade)


## 스크롤 막대: 얇은 놋쇠 줄만.
static func _thin_scrollbar(bar: VScrollBar) -> void:
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 4
	empty.content_margin_right = 4
	bar.add_theme_stylebox_override("scroll", empty)
	bar.add_theme_stylebox_override("scroll_focus", empty)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var grab := StyleBoxFlat.new()
		grab.bg_color = Color(Sign.EDGE_ON, 0.35 if state == "grabber" else 0.6)
		grab.set_corner_radius_all(3)
		grab.content_margin_left = 3
		grab.content_margin_right = 3
		bar.add_theme_stylebox_override(state, grab)


## 방 나가기. 방장이 나가면 방이 닫혀 모두 튕기므로, 다른 사람이 있을 때는 한 번 더 눌러야 나간다(2026-12-24).
func _leave() -> void:
	if session != null and session.is_host() and session.human_count() > 1 and _note.text != LEAVE_WARNING:
		_note.text = LEAVE_WARNING
		return
	leave_requested.emit()
	_close()


## 아래 줄: 왼쪽 = 뒤로(첫 화면) 또는 계속하기 · 방 나가기(방 안), 가운데 = "적용" 글자 + 다트판 버튼, 그 오른쪽 = 알림 한 줄.
func _bottom() -> void:
	if _in_room():
		var resume := Sign.SignWord.new("resume")
		resume.position = Vector2(LEFT_X, BOTTOM_Y - 34 - resume.size.y * 0.5)
		resume.pressed.connect(_close)
		_root.add_child(resume)
		var leave := Sign.SignWord.new("leave")
		leave.position = Vector2(LEFT_X, BOTTOM_Y + 34 - leave.size.y * 0.5)
		leave.pressed.connect(_leave)
		_root.add_child(leave)
	else:
		var back := Sign.SignWord.new("back")
		back.position = Vector2(LEFT_X, BOTTOM_Y - back.size.y * 0.5)
		back.pressed.connect(_close)
		_root.add_child(back)
	var word := Sign.SignWord.new("apply")
	var board := Sign.BullButton.new(_apply)
	board.attach(word)
	# 다트판 가운데를 아래 줄 높이에 맞춘다.
	var body := board.body_rect()
	board.position = Vector2(POWER_X - body.position.x, BOTTOM_Y - body.get_center().y)
	word.position = Vector2(POWER_X - word.size.x - 18, BOTTOM_Y - word.size.y * 0.5)
	_root.add_child(word)
	_root.add_child(board)
	_note = Sign.label(_root, "", 20, Sign.LED)
	_note.position = Vector2(POWER_X + body.size.x + 30, BOTTOM_Y - 30)
	_note.size = Vector2(620, 60)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _process(_delta: float) -> void:
	if is_instance_valid(_meter): _meter.queue_redraw()


func _voice() -> VoiceChat:
	return session.voice if session != null else null

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close()


# ─────────────────────────────── 줄 만들기 ───────────────────────────────

## 한 줄: 왼쪽 이름(간판 고딕) + 오른쪽 조작 부품.
func _row(text: String, control: Control) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 18)
	line.custom_minimum_size.y = ROW_HEIGHT
	var name := Sign.label(line, text, 28)
	name.custom_minimum_size.x = LABEL_WIDTH
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if HELP.has(text):
		Sign.HelpMark.new(text, HELP[text], _root).attach(name)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(control)
	_body.add_child(line)
	return line


## 탭 안 작은 묶음 이름(방 규칙 · 개발자 탭처럼 줄이 많은 곳만).
func _heading(text: String) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	_body.add_child(gap)
	Sign.label(_body, text, 22, Sign.LED)


## 짧은 안내 한두 줄(흐린 글자).
func _hint(text: String) -> Label:
	var item := Sign.label(_body, text, 18, Sign.MUTED)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.custom_minimum_size.x = BODY.size.x - 40
	return item


static func _slider(value: float, low: float, high: float, step: float, action: Callable) -> Sign.LevelBar:
	return Sign.LevelBar.new(value, low, high, step, action)


## 소리 크기 칸 막대: 칸이 오른쪽으로 갈수록 높아진다(클수록 크다).
static func _volume(value: float, low: float, high: float, step: float, action: Callable) -> Sign.LevelBar:
	return Sign.LevelBar.new(value, low, high, step, action, true)


## 켜고 끄는 줄 = "켬 · 끔" 낱말 고르기(2026-12-14 사용자 "시소 스위치 UI 바꾸자" — 방 공개 · 비공개와 같은 모양).
static func _switch(on: bool, action: Callable) -> HBoxContainer:
	return Sign.choice(["켬", "끔"], 0 if on else 1, func(v: int) -> void: action.call(v == 0))


## 작은 글자 버튼(복사 · 카드 이름 · 경기 조작).
static func _text_button(parent: Node, text: String, action: Callable, font_size: int = 24) -> Sign.SignText:
	var button := Sign.SignText.new(text, font_size)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _render() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_meter = null
	_note.text = ""
	_scroll.scroll_vertical = 0
	match mode:
		"screen": _screen()
		"controls": _controls()
		"voice": _voice_tab()
		"rules": _room()
		"dev": _developer()
		_: _sound()


# ─────────────────────────────── 개인 설정 ───────────────────────────────

## 사운드(2026-12-05 사용자 "소리 설정 - 디테일하게 할 수 있게 여러 항목 추가").
## 종류마다 오디오 버스 하나(Preferences.BUS_*) — 막대를 움직이면 이미 나고 있는 소리도 바로 바뀌고, 그 종류의 견본 소리가 난다.
func _sound() -> void:
	_row("전체", _volume(Preferences.master * 100, 0, 100, 5, func(v: float) -> void:
		Preferences.master = v / 100
		_sound_changed(Preferences.BUS_UI, "coin")))
	_row("음악", _volume(Preferences.music * 100, 0, 100, 5, func(v: float) -> void:
		Preferences.music = v / 100
		_sound_changed(&"", "")))
	_row("효과음", _volume(Preferences.game_sfx * 100, 0, 100, 5, func(v: float) -> void:
		Preferences.game_sfx = v / 100
		_sound_changed(Preferences.BUS_GAME, "thunk")))
	# 이름(2026-12-14 사용자 확정): 소품 소리 → 물건 소리 · 창 내리면 무음 → 다른 창 보면 음소거 · 받을 때 마시기 → 라운드마다 한 잔.
	_row("물건 소리", _volume(Preferences.sfx * 100, 0, 100, 5, func(v: float) -> void:
		Preferences.sfx = v / 100
		_sound_changed(Preferences.BUS_PROPS, "bounce")))
	_row("메뉴 소리", _volume(Preferences.ui_sfx * 100, 0, 100, 5, func(v: float) -> void:
		Preferences.ui_sfx = v / 100
		_sound_changed(Preferences.BUS_UI, "deal")))
	_row("감정표현", _volume(Preferences.emote_volume * 100, 0, 100, 5, func(v: float) -> void:
		Preferences.emote_volume = v / 100
		_sound_changed(Preferences.BUS_EMOTE, "pop_up")))
	_row("다른 창 보면 음소거", _switch(Preferences.mute_unfocused, func(v: bool) -> void:
		Preferences.mute_unfocused = v
		Preferences.apply_audio()))


## 소리 막대가 움직였다: 버스 볼륨을 바로 걸고, 그 종류의 견본 소리를 짧게 낸다(너무 잦지 않게 PREVIEW_GAP_MS).
func _sound_changed(bus: StringName, sample: String) -> void:
	Preferences.apply_audio()
	if sample.is_empty() or Time.get_ticks_msec() - _preview_at < PREVIEW_GAP_MS:
		return
	_preview_at = Time.get_ticks_msec()
	Sfx.play(self, sample, -8.0, 1.0, bus)


func _screen() -> void:
	# 2026-12-17 메뉴 모양 보기(팀 의견을 모으는 동안만 — 하나로 정하면 이 줄을 지운다). 고르면 이 창이 바로 그 모양으로 다시 그려진다.
	_row("메뉴 모양", Sign.choice(Look.NAMES, Look.current(), func(v: int) -> void:
		if v != Preferences.ui_look:
			Preferences.ui_look = v
			_relook.call_deferred()))
	_row("전체 화면", _switch(Preferences.fullscreen, func(v: bool) -> void: Preferences.fullscreen = v))
	_row("화질", Sign.choice(["가벼움", "기본", "높음"], Preferences.quality, func(v: int) -> void: Preferences.quality = v))
	# 2026-12-05 "다트판·안내판이 뿌옇다": 기본은 선명하게(SMAA). 부드럽게(TAA)는 가는 선 깜빡임이 덜하지만 움직일 때 번진다.
	_row("계단선", Sign.choice(["선명하게", "부드럽게"], int(Preferences.smooth_aa), func(v: int) -> void: Preferences.smooth_aa = v == 1))
	_row("그림자", Sign.choice(["끔", "낮음", "기본", "높음"], Preferences.shadows, func(v: int) -> void: Preferences.shadows = v))
	if game != null:
		# [2026-12-19] 방을 보면서 맞추는 작은 창(L 키와 같다). 이 설정 창은 닫힌다.
		var light_row := HBoxContainer.new()
		_text_button(light_row, "조절하기", func() -> void:
			_close()
			game.light_panel.toggle.call_deferred())
		_row("방 조명", light_row)
	_row("프레임 제한", Sign.choice(["모니터에 맞춤", "60", "144", "없음"], Preferences.FRAME_LIMITS.find(Preferences.frame_limit), func(v: int) -> void:
		Preferences.frame_limit = Preferences.FRAME_LIMITS[v]
		Preferences.apply_frame_limit()))
	# 2026-12-17: 처음 값이 115% 라 5 칸씩(80 ~ 130).
	_row("HUD 크기", _slider(Preferences.ui_scale * 100, 80, 130, 5, func(v: float) -> void: Preferences.ui_scale = v / 100))
	_row("카드 효과", _switch(Preferences.visual_effects, func(v: bool) -> void: Preferences.visual_effects = v))
	_row("움직임 줄이기", _switch(Preferences.reduced_motion, func(v: bool) -> void: Preferences.reduced_motion = v))
	_reticle_rows()
	_hint("카드 효과를 꺼도 카드 판정은 그대로예요.")


## 조준점: 모양 고르기 + 미리보기 창 · 색 동그라미.
func _reticle_rows() -> void:
	var sample := preload("res://ui/aim_reticle.gd").new()
	var shape := HBoxContainer.new()
	shape.add_theme_constant_override("separation", 24)
	var glass := PanelContainer.new()
	glass.custom_minimum_size = Vector2(80, 58)
	var window := StyleBoxFlat.new()
	window.bg_color = Color("0a0806")
	window.border_color = Color("54422e")
	window.set_border_width_all(2)
	window.set_corner_radius_all(7)
	glass.add_theme_stylebox_override("panel", window)
	glass.add_child(sample)
	shape.add_child(glass)
	shape.add_child(Sign.choice(["십자", "원형"], Preferences.reticle_shape, func(index: int) -> void:
		Preferences.reticle_shape = index
		sample.refresh(0.0)))
	_row("조준점", shape)
	var colors := HBoxContainer.new()
	colors.add_theme_constant_override("separation", 10)
	var group := ButtonGroup.new()
	var palette: Array[Color] = []
	for hex in RETICLE_COLORS:
		palette.append(Color(hex))
	# 예전에 아무 색이나 고를 수 있었다 → 저장된 색이 목록에 없으면 맨 끝 칸으로 남긴다.
	if not palette.any(func(c: Color) -> bool: return c.is_equal_approx(Preferences.reticle_color)):
		palette.append(Preferences.reticle_color)
	for color in palette:
		var swatch := Swatch.new(color)
		swatch.button_group = group
		swatch.button_pressed = color.is_equal_approx(Preferences.reticle_color)
		swatch.pressed.connect(func() -> void:
			Preferences.reticle_color = color
			sample.refresh(0.0))
		colors.add_child(swatch)
	_row("조준점 색", colors)


func _controls() -> void:
	_row("마우스 감도", _slider(Preferences.sensitivity, 0.3, 2.0, 0.1, func(v: float) -> void: Preferences.sensitivity = v))
	_row("상호작용 키", Sign.choice(["F", "R"], 0 if Preferences.interact_key == KEY_F else 1, func(v: int) -> void:
		Preferences.interact_key = KEY_F if v == 0 else KEY_R))
	# 토큰(2026-11-23). 경기 결과 말고도 아무 때나 확인할 수 있는 자리 — 꾸미기 방까지 걸어가지 않아도 된다.
	var wallet := HBoxContainer.new()
	wallet.add_theme_constant_override("separation", 12)
	wallet.add_child(Sign.LedReadout.new(str(PlayerWallet.tokens), 3))
	Style.coin(wallet, 30)
	_row("가진 토큰", wallet)
	# 개발자 모드(2026-11-22): 예전에는 --developer 로 실행해야만 켤 수 있었다. 개발 빌드에서는 여기서 켠다.
	if OS.is_debug_build():
		_row("개발자 모드", _switch(developer, func(v: bool) -> void:
			developer = v
			developer_changed.emit(v)
			_note.text = "개발자 모드를 %s. 설정을 다시 열면 개발자 탭이 보여요." % ("켰어요" if v else "껐어요")))
	_hint("WASD 이동    Enter 참여    A/D 옆자리 엿보기    S 의자 돌리기\n휠 또는 1–7 카드 꺼내기    좌클릭 겨눈 사람에게    우클릭 나에게    Q 다트 ↔ 카드\nT 감정표현    F 앉기 · 잡기    빈손 좌클릭 밀기\nTab 플레이어 목록(사람마다 목소리 크기)    병을 들고 좌클릭 마시기    L 조명")
	_hint("토큰은 경기 순위로 벌어요. 1등 +10, 2등 +5. 경기 끝 벌칙에서 꼴찌를 맞히면 머리 +%d, 몸통 +%d." % [PlayerWallet.PUNISH_HEAD, PlayerWallet.PUNISH_BODY])


## 음성 채팅(2026-11-01): 방식 · 키 · 장치 · 감도 + 마이크 테스트. 사람마다 볼륨은 경기 중 Tab 목록에서.
func _voice_tab() -> void:
	_row("음성 채팅", _switch(Preferences.voice_enabled, func(v: bool) -> void: Preferences.voice_enabled = v))
	_row("말하기", Sign.choice(["누르는 동안", "자동 감지"], Preferences.voice_mode, func(v: int) -> void:
		Preferences.voice_mode = v
		_render.call_deferred()))
	if Preferences.voice_mode == Preferences.PUSH_TO_TALK:
		_row("말하기 키", Sign.Cycler.new(Preferences.VOICE_KEY_NAMES, Preferences.VOICE_KEYS.find(Preferences.voice_key), func(v: int) -> void:
			Preferences.voice_key = Preferences.VOICE_KEYS[v]))
	else:
		_row("감지 감도", _slider(Preferences.voice_sensitivity * 100, 0, 100, 5, func(v: float) -> void: Preferences.voice_sensitivity = v / 100))
	var inputs: Array[String] = []
	inputs.assign(AudioServer.get_input_device_list())
	var pick_input := func(v: int) -> void:
		Preferences.input_device = inputs[v]
		Preferences.apply_devices()
	_row("마이크", Sign.Cycler.new(inputs, maxi(inputs.find(Preferences.input_device), 0), pick_input, 400.0))
	var outputs: Array[String] = []
	outputs.assign(AudioServer.get_output_device_list())
	var pick_output := func(v: int) -> void:
		Preferences.output_device = outputs[v]
		Preferences.apply_devices()
	_row("스피커", Sign.Cycler.new(outputs, maxi(outputs.find(Preferences.output_device), 0), pick_output, 400.0))
	_row("마이크 음량", _volume(Preferences.voice_gain * 100, 0, 200, 5, func(v: float) -> void: Preferences.voice_gain = v / 100))
	_row("목소리", _volume(Preferences.voice_volume * 100, 0, 150, 5, func(v: float) -> void: Preferences.voice_volume = v / 100))
	_meter = VoiceMeter.new()
	_meter.voice = _voice()
	_row("마이크 시험", _meter)
	_row("내 목소리 듣기", _switch(_voice() != null and _voice().loopback, func(v: bool) -> void:
		if _voice() != null: _voice().loopback = v))
	var how: String = "막대가 금색 줄을 넘으면 목소리가 나가요."
	if Preferences.voice_mode == Preferences.PUSH_TO_TALK:
		how = "%s 를 누르고 있는 동안만 목소리가 나가요." % Preferences.VOICE_KEY_NAMES[Preferences.VOICE_KEYS.find(Preferences.voice_key)]
	_hint(how + " 내 목소리 듣기는 이어폰을 끼고 쓰세요.")


# ─────────────────────────────── 방 규칙(방장) ───────────────────────────────

func _room() -> void:
	if not session.room.settings.solo:
		# ESC 창을 연 상태에서도 초대 정보를 바로 확인하고 복사할 수 있다.
		var invite := HBoxContainer.new()
		invite.add_theme_constant_override("separation", 16)
		var code := Sign.label(invite, session.invitation(), 24, Sign.LED)
		code.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_text_button(invite, "복사", func() -> void:
			DisplayServer.clipboard_set(session.invitation())
			_note.text = "초대 코드를 복사했어요.")
		_row("초대 코드", invite)
	_capacity_rows()
	# [2026-12-04 요청 ⑧ 베타 잠금] 클래식 · 네온 오락실은 보이되 고를 수 없다("잠김").
	_draft.apply_beta_lock()
	var presets: Array = []
	for name in RoomSettings.PRESETS:
		presets.append(name.get_slice(" · ", 0))
	var pick_preset := func(v: int) -> void:
		_draft.apply_preset(v)
		_render.call_deferred()
	_row("놀이 방식", Sign.choice(presets, _draft.preset, pick_preset, RoomSettings.LOCKED_PRESETS))
	_heading("승리와 라운드")
	var pick_win := func(v: int) -> void: _draft.win_mode = v
	_row("승리 조건", Sign.choice(RoomSettings.WIN_NAMES, _draft.win_mode, pick_win, [], 24))
	_row("목표 점수", _slider(_draft.target_score, 50, 1000, SCORE_STEP, func(v: float) -> void: _draft.target_score = int(v)))
	_row("최대 라운드", _slider(_draft.rounds, 1, 20, 1, func(v: float) -> void: _draft.rounds = int(v)))
	_row("턴 시간(초)", _slider(_draft.dart_seconds, 5, 120, 5, func(v: float) -> void: _draft.dart_seconds = v))
	_heading("카드")
	_row("카드 사용", _switch(_draft.cards_enabled, func(v: bool) -> void: _draft.cards_enabled = v))
	_row("특수 카드", _switch(_draft.special_cards, func(v: bool) -> void: _draft.special_cards = v))
	_row("특수 확률 %", _slider(_draft.special_chance, 0, 100, 5, func(v: float) -> void: _draft.special_chance = v))
	_heading("맵과 분위기")
	var pick_theme := func(v: int) -> void: _draft.theme_id = v
	_row("맵", Sign.choice(["따뜻한 펍", "네온 오락실"], _draft.theme_id, pick_theme, RoomSettings.LOCKED_THEMES))
	_row("음주 연출", _switch(_draft.alcohol, func(v: bool) -> void: _draft.alcohol = v))
	_row("취기", Sign.NumberPick.new([0, 1, 2, 3], roundi(_draft.intoxication), func(v: int) -> void: _draft.intoxication = float(v)))
	_row("라운드마다 한 잔", _switch(_draft.drink_on_deal, func(v: bool) -> void: _draft.drink_on_deal = v))
	_row("소품 방해", _switch(_draft.props_enabled, func(v: bool) -> void: _draft.props_enabled = v))
	_row("꼴찌 벌칙", _switch(_draft.punishment, func(v: bool) -> void: _draft.punishment = v))
	if session.room.phase != RoomState.Phase.LOBBY:
		_note.text = "경기 중에는 라운드 수, 턴 시간, 특수 카드 확률만 다음 차례부터 바뀌어요."

## 2026-11-08 사용자 요청 "인원수를 방장이 다시 정할 수 없는 것도 설정에서 다시 정할 수 있게":
## 방장 탭 맨 위에 인원수 칸. 대기실에서만 바꿀 수 있고(경기 중엔 자리·턴 순서가 꼬인다) 지금 들어온 사람 수보다 적게는 못 줄인다.
## 연습 방은 "연습 상대 봇" 수로 정한다(인원 = 봇 + 나). 서버도 같은 검사를 한다(RoomState.resize).
func _capacity_rows() -> void:
	var room: RoomState = session.room
	var humans: int = session.human_count()
	var lobby: bool = room.phase == RoomState.Phase.LOBBY
	if room.settings.solo:
		var bots := Sign.NumberPick.new(range(0, RoomState.MAX_PLAYERS), _draft.bot_count, func(v: int) -> void:
			_draft.bot_count = v
			_draft.capacity = v + humans, range(RoomState.MAX_PLAYERS - humans + 1, RoomState.MAX_PLAYERS))
		bots.locked = not lobby
		_row("연습 상대 봇", bots)
	else:
		var low: int = maxi(RoomState.MIN_PLAYERS, room.players.size())
		# 이미 들어온 사람 수보다 적은 칸은 잠근다(서버도 RoomState.resize 에서 같은 검사).
		var seats := Sign.NumberPick.new(range(RoomState.MIN_PLAYERS, RoomState.MAX_PLAYERS + 1), clampi(_draft.capacity, low, RoomState.MAX_PLAYERS), func(v: int) -> void: _draft.capacity = v, range(RoomState.MIN_PLAYERS, low))
		seats.locked = not lobby
		_row("최대 인원", seats)
	if not lobby:
		_hint("인원수는 대기실에서만 바꿀 수 있어요.")


# ─────────────────────────────── 개발자 ───────────────────────────────

func _developer() -> void:
	_card_test()
	_card_bench()
	_match_tools()
	_heading("밸런스 실험실")
	_row("병 적중 스턴(초)", Sign.Stepper.new(_draft.hit_stun, 0, 3, 0.1, func(v: float) -> void: _draft.hit_stun = v))
	_row("빗나감 대기(초)", Sign.Stepper.new(_draft.miss_cooldown, 0.5, 10, 0.5, func(v: float) -> void: _draft.miss_cooldown = v))
	for entry: Dictionary in Catalog.CARDS:
		if not Catalog.is_available(Catalog.type_of(str(entry.id))): continue
		var id: String = entry.id
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 14)
		var on := Sign.Rocker.new(not _draft.disabled_cards.has(id), func(v: bool) -> void:
			if v: _draft.disabled_cards.erase(id)
			elif not _draft.disabled_cards.has(id): _draft.disabled_cards.append(id))
		on.custom_minimum_size *= 0.75
		line.add_child(on)
		line.add_child(Sign.Stepper.new(float(_draft.card_weights.get(id, 1.0)), 0.01, 100, 0.1, func(v: float) -> void: _draft.card_weights[id] = v))
		_row(str(entry.name), line)
	_hint("오른쪽 숫자는 같은 카드 종류 안의 상대 가중치예요. 빼고 넣기는 이 방의 추첨 목록에만 적용돼요.")


func _card_test() -> void:
	_heading("카드 조합 테스트")
	if game == null or not game.can_start_card_test():
		_hint("혼자 플레이 맵에 들어간 뒤, 경기 시작 전에 쓸 수 있어요.")
		return
	_hint("이름 = 카드를 쓰는 사람, 화살표 오른쪽 = 카드를 받는 사람이에요. 봇이 받으면 그 봇을 바라보며 시작해요.")
	var people: Dictionary = {}
	for player: MatchPlayer in game.controller.state.players:
		people[player.peer_id] = "나" if player.peer_id == game.controller.local_peer_id else player.display_name
	var pickers: Array[CardPicker] = []
	for player: MatchPlayer in game.controller.state.players:
		var peer_id: int = player.peer_id
		var resolve := func(type: int) -> int: return game.controller.card_test_target(peer_id, type, int(game.card_test_targets.get(peer_id, 0)))
		var picker := CardPicker.new(peer_id, people, int(game.card_test_selection.get(peer_id, CardPicker.NO_CARD)), resolve, LABEL_WIDTH, BODY.size.x - 40)
		picker.picked.connect(func(type: int) -> void: game.card_test_selection[peer_id] = type)
		picker.targeted.connect(func(target: int) -> void: game.card_test_targets[peer_id] = target)
		picker.opened.connect(_focus_picker.bind(picker, pickers))
		pickers.append(picker)
		_body.add_child(picker)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 22)
	_body.add_child(actions)
	_text_button(actions, "조합 다시 시작" if game.controller.card_test_active else "조합 테스트 시작", func() -> void:
		if game.can_start_card_test():
			game.start_card_test()
			_close())
	if game.controller.card_test_active:
		_text_button(actions, "테스트 끝내기", func() -> void:
			game.stop_card_test()
			_close())
		_hint(game.controller.notice)


## 한 사람 목록만 펼쳐 두고, 펼친 목록이 화면 안에 다 보이게 스크롤한다.
func _focus_picker(picker: CardPicker, pickers: Array[CardPicker]) -> void:
	for other: CardPicker in pickers:
		if other != picker:
			other.close()
	# 펼친 높이는 다음 프레임에 정해진다.
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(picker) and picker.is_inside_tree():
		_scroll.ensure_control_visible(picker)


## [개발자 모드] 카드 시험대: 손패와 상관없이 아무 카드나 눌러 바로 써 본다.
## 진짜 사용 경로(MatchCards.developer_play)를 그대로 지나므로 여기서 본 것이 경기에서 보는 것과 같다.
func _card_bench() -> void:
	_heading("카드 시험대")
	if game == null or game.controller == null or game.controller.cards == null:
		_hint("경기 중(카드를 쓰는 방)에만 쓸 수 있어요.")
		return
	var names: Array[String] = ["지금 던지는 사람"]
	for player in game.controller.state.players:
		names.append(str(player.display_name))
	_bench_target = clampi(_bench_target, 0, names.size() - 1)
	_row("대상", Sign.Cycler.new(names, _bench_target, func(v: int) -> void: _bench_target = v))
	_hint("카드를 누르면 바로 써요. 직접 겨누거나 고르는 카드는 손에 들려 주고 창을 닫아요(조준한 뒤 클릭).")
	for category in range(CardHandRules.CATEGORY_NAMES.size()):
		Sign.label(_body, str(CardHandRules.CATEGORY_NAMES[category]), 20, Sign.FACE_OFF)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 14)
		flow.add_theme_constant_override("v_separation", 4)
		flow.custom_minimum_size.x = BODY.size.x - 40
		_body.add_child(flow)
		for type in range(Catalog.count()):
			if not Catalog.is_available(type) or int(Catalog.card(type).category) != category: continue
			var card_type: int = type
			var use := func() -> void: _play_card(card_type)
			_text_button(flow, str(Catalog.card(type).name), use, 22)


## 시험대 단추 하나. 방장 경기 상태를 직접 바꾸므로 결과(또는 못 쓴 이유)를 아래 줄에 적어 준다.
func _play_card(type: int) -> void:
	var target: int = 0
	if _bench_target > 0 and _bench_target - 1 < game.controller.state.players.size():
		target = game.controller.state.players[_bench_target - 1].peer_id
	# 직접 겨누거나 고르는 카드는 손에 들려 주고 창을 닫는다(2026-11-29 사용자 요청 "내가 지목해서 끌어당길 수 있게").
	if Catalog.player_picks(type):
		var held: String = game.controller.developer_hold_card(game.controller.local_peer_id, type)
		if held.is_empty():
			_close()
			return
		_note.text = "「%s」 못 들었어요. %s" % [str(Catalog.card(type).name), held]
		return
	var problem: String = game.controller.developer_card(game.controller.local_peer_id, type, target)
	_note.text = "「%s」 %s" % [str(Catalog.card(type).name), "사용!" if problem.is_empty() else "못 씀: " + problem]


## [개발자 모드] 경기 조작: 점수 · 차례 · 효과를 바로 바꾼다.
func _match_tools() -> void:
	_heading("경기 조작")
	if game == null or game.controller == null:
		_hint("경기 중에만 쓸 수 있어요.")
		return
	var controller: MatchController = game.controller
	var me: MatchPlayer = controller.state.find_player(controller.local_peer_id)
	var score := HBoxContainer.new()
	score.add_theme_constant_override("separation", 16)
	var shown := Sign.LedReadout.new(str(me.score if me != null else 0), 4)
	score.add_child(shown)
	for delta: int in [-50, -10, 10, 50]:
		var step: int = delta
		_text_button(score, "%+d" % step, func() -> void:
			var now: MatchPlayer = controller.state.find_player(controller.local_peer_id)
			if now == null: return
			controller.developer_set_score(now.peer_id, now.score + step)
			shown.set_text(str(controller.state.find_player(controller.local_peer_id).score)))
	_text_button(score, "0", func() -> void:
		controller.developer_set_score(controller.local_peer_id, 0)
		shown.set_text("0"))
	_row("내 점수", score)
	var turn := HBoxContainer.new()
	turn.add_theme_constant_override("separation", 22)
	_text_button(turn, "차례 끝내기", func() -> void:
		controller.developer_skip()
		_note.text = "차례를 끝냈어요(F3 과 같아요).")
	_text_button(turn, "효과 지우기", func() -> void:
		controller.developer_clear_effects()
		_note.text = "걸려 있던 카드 효과를 모두 지웠어요.")
	_text_button(turn, "투척선으로", func() -> void:
		_note.text = "투척선 뒤로 옮겼어요." if game.developer_teleport(controller.local_peer_id) else "지금은 옮길 수 없어요.")
	_row("경기 진행", turn)


# ─────────────────────────────── 적용 · 닫기 ───────────────────────────────

## 적용(다트판 버튼): 개인 설정 저장 + 방장이 방 규칙을 바꿨으면 보낸다. 그리고 닫는다.
func _apply() -> void:
	Preferences.save()
	if session != null and session.is_room_host() and session.room != null:
		_draft.sanitize()
		_draft.apply_beta_lock()
		if _draft.to_snapshot() != session.room.settings.to_snapshot():
			session.change_settings(_draft.to_snapshot())
	_close()

func _close() -> void:
	if _voice() != null:
		_voice().monitoring = false
		_voice().loopback = false
	closed.emit()
	queue_free()
