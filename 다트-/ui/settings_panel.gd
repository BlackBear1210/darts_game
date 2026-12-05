extends CanvasLayer
## ESC 개인 설정과 방장 모니터 설정. 적용 요청은 반드시 NetworkSession의 검증을 지난다.
signal closed
signal leave_requested
## 개인 설정에서 개발자 모드를 켜고 껐다(app/main.gd 가 받아 경기·연결에 알린다).
signal developer_changed(on: bool)
const Style = preload("res://ui/lounge_style.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const PlayerWallet = preload("res://app/player_wallet.gd")
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const VoiceChat = preload("res://network/voice_chat.gd")
const Sfx = preload("res://art/audio/sfx.gd")
## 소리 막대를 끄는 동안 들려주는 견본 소리 간격(ms) — 막대를 끌면 값이 한 칸마다 바뀌므로 너무 자주 나지 않게.
const PREVIEW_GAP_MS: int = 180
var session: NetworkSession
## 경기 화면(개발자 탭의 카드 시험대·경기 조작이 쓴다). 로비에서 열면 null 이다.
var game: GameView
var developer: bool = false
## 카드 시험대가 고른 대상(0 = 지금 던지는 사람, 그 뒤는 플레이어 순서).
var _bench_target: int = 0
var mode: String = "personal"
var _root: Control
var _body: VBoxContainer
var _draft: RoomSettings
var _note: Label
## 음성 채팅 마이크 테스트 막대(개인 설정 탭에 있을 때만).
var _meter: VoiceMeter
## 마지막으로 견본 소리를 낸 시각(ms).
var _preview_at: int = -PREVIEW_GAP_MS


## 마이크 테스트 막대: 지금 마이크 크기(채움) + 음성 감지 문턱(금색 세로줄). 말하기 조건을 넘으면 청록, 아니면 회색.
class VoiceMeter extends Control:
	var voice: VoiceChat

	func _init() -> void:
		custom_minimum_size = Vector2(300, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var bar := Rect2(Vector2(0, 6), Vector2(size.x, size.y - 12))
		draw_rect(bar, Color(Style.INK, 0.9))
		if voice == null:
			return
		var fill := bar
		fill.size.x *= voice.mic_level
		draw_rect(fill, Style.MINT if voice.mic_open else Style.MUTED)
		if Preferences.voice_mode == Preferences.VOICE_DETECT:
			var x: float = bar.size.x * VoiceChat.meter(VoiceChat.vad_threshold_db())
			draw_line(Vector2(x, 0), Vector2(x, size.y), Style.GOLD, 3.0)

func _ready() -> void:
	layer = 30
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.theme = Style.theme()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(Style.INK, 0.74)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(980, 860)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	# 머리: 큰 제목 + 탭(고른 탭은 청록 카드).
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)
	var title := Style.heading(header, "설정", 44)
	title.custom_minimum_size.x = 150
	var group := ButtonGroup.new()
	_tab(header, group, "개인 설정", "personal")
	if session != null and session.is_room_host():
		_tab(header, group, "방장 · 게임 규칙", "room")
		if developer and session.is_host():
			_tab(header, group, "개발자", "developer")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 12)
	scroll.add_child(_body)
	_note = Style.label(column, "", 17, Style.GOLD)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	column.add_child(buttons)
	# [2026-11-28 차분한 톤] 방 나가기 = 버건디(DangerButton) · 닫기 = 슬레이트 · 적용하고 닫기 = 샌드 골드(AccentButton).
	# 예전에는 방 나가기와 닫기가 같은 어두운 버튼이라 색으로 구별되지 않았다.
	if session != null and session.local_peer_id != 0:
		Style.button(buttons, "방 나가기", func() -> void: leave_requested.emit(); _close(), "DangerButton").custom_minimum_size.x = 170
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(gap)
	Style.secondary(buttons, "닫기 · Esc", _close).custom_minimum_size.x = 180
	Style.button(buttons, "적용하고 닫기", _apply, "AccentButton").custom_minimum_size.x = 260
	_draft = RoomSettings.from_snapshot(session.room.settings.to_snapshot()) if session != null else RoomSettings.new()
	_root.add_child(preload("res://ui/dart_cursor.gd").new())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# 설정 창이 열려 있는 동안은 방이 없어도 마이크를 열어 테스트 막대를 움직인다.
	if _voice() != null: _voice().monitoring = true
	_render()


func _process(_delta: float) -> void:
	if is_instance_valid(_meter): _meter.queue_redraw()


func _voice() -> VoiceChat:
	return session.voice if session != null else null

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close()

## 위쪽 탭 하나(같은 묶음에서 하나만 눌린다).
func _tab(parent: Node, group: ButtonGroup, text: String, tab_mode: String) -> void:
	var open := func() -> void:
		mode = tab_mode
		_render()
	var tab := Style.button(parent, text, open, "ChoiceButton")
	tab.toggle_mode = true
	tab.button_group = group
	tab.button_pressed = mode == tab_mode


## 0~100% 같은 값은 끌어서 바꾸는 막대 + 숫자.
static func _slider(value: float, low: float, high: float, step: float, action: Callable) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.custom_minimum_size.x = 300
	box.add_theme_constant_override("separation", 12)
	var bar := HSlider.new()
	bar.min_value = low
	bar.max_value = high
	bar.step = step
	bar.value = value
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(bar)
	var shown := Style.label(box, str(roundi(value)), 20)
	shown.custom_minimum_size.x = 48
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bar.value_changed.connect(func(v: float) -> void: shown.text = str(roundi(v)))
	bar.value_changed.connect(action)
	return box


func _render() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_note.text = ""
	if mode == "personal": _personal()
	elif mode == "developer": _developer()
	else: _room()

func _personal() -> void:
	Style.section(_body, "조준점", Style.GOLD)
	var sample := preload("res://ui/aim_reticle.gd").new()
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 12)
	var glass := PanelContainer.new()
	glass.custom_minimum_size = Vector2(80, 64)
	glass.add_theme_stylebox_override("panel", Style.flat(Style.INK, Style.GOLD.darkened(0.5), 1, 10, 0))
	controls.add_child(glass)
	glass.add_child(sample)
	var shape := Style.select(["십자가", "원형"], Preferences.reticle_shape, func(index: int) -> void:
		Preferences.reticle_shape = index
		sample.refresh(0.0))
	controls.add_child(shape)
	var picker := ColorPickerButton.new()
	picker.custom_minimum_size = Vector2(72, 44)
	picker.tooltip_text = "조준점 색상"
	picker.edit_alpha = false
	picker.color = Preferences.reticle_color
	picker.color_changed.connect(func(value: Color) -> void:
		Preferences.reticle_color = value
		sample.refresh(0.0))
	controls.add_child(picker)
	Style.row(_body, "모양 · 색상", controls)
	# 토큰(2026-11-23). 경기 결과 말고도 아무 때나 확인할 수 있는 자리 — 꾸미기 방까지 걸어가지 않아도 된다.
	# [2026-11-28] 토큰 묶음도 파치먼트 카드 안에: 큰 개수 + 코인 그림 + 버는 법(시안).
	Style.section(_body, "토큰", Style.GOLD)
	var wallet := Style.section_rows(_body)
	var amount := HBoxContainer.new()
	amount.add_theme_constant_override("separation", 10)
	wallet.add_child(amount)
	Style.label(amount, "가진 토큰 %d개" % PlayerWallet.tokens, 30, Style.BURGUNDY if PlayerWallet.tokens < 0 else Style.CARD_INK)
	Style.coin(amount, 30)
	var wallet_note := Style.label(wallet, "경기 순위로 번다 · 1등 +10 · 2등 +5 · 3등 0 · 경기 끝 벌칙에서 과녁판에 묶인 꼴찌를 맞히면 머리 +%d · 몸통 +%d 를 꼴찌에게서 가져온다(빚도 가능). 라운지 꾸미기 방에서 모자·안경·옷 같은 물건을 산다. 테이블 위 코인 더미로 서로의 토큰이 보인다." % [PlayerWallet.PUNISH_HEAD, PlayerWallet.PUNISH_BODY], 16, Color(Style.CARD_INK, 0.75))
	wallet_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sound_section()
	_voice_section()
	Style.section(_body, "그래픽 · UI", Style.MINT)
	Style.row(_body, "전체 화면", Style.toggle(Preferences.fullscreen, func(v: bool) -> void: Preferences.fullscreen = v))
	Style.row(_body, "그래픽 품질", Style.select(["가벼움", "기본", "높음"], Preferences.quality, func(v: int) -> void: Preferences.quality = v))
	# 2026-12-05 "다트판·안내판이 뿌옇다": 기본은 선명하게(SMAA). 부드럽게(TAA)는 가는 선 깜빡임이 덜하지만 움직일 때 번진다.
	Style.row(_body, "계단선 방지", Style.select(["선명하게", "부드럽게"], int(Preferences.smooth_aa), func(v: int) -> void: Preferences.smooth_aa = v == 1))
	Style.label(_body, "선명하게 = 움직여도 글자·과녁이 번지지 않아요. 부드럽게 = 가는 선이 덜 깜빡이지만 고개를 돌릴 때 살짝 번져요(가벼움 화질에선 안 써요).", 16, Style.MUTED)
	Style.row(_body, "경기 HUD 크기 %", Style.number(Preferences.ui_scale * 100, 80, 130, 10, func(v: float) -> void: Preferences.ui_scale = v / 100))
	Style.row(_body, "카드 시각 효과", Style.toggle(Preferences.visual_effects, func(v: bool) -> void: Preferences.visual_effects = v))
	Style.row(_body, "움직임 줄이기", Style.toggle(Preferences.reduced_motion, func(v: bool) -> void: Preferences.reduced_motion = v))
	Style.label(_body, "시각 효과를 꺼도 카드의 게임 판정은 유지돼요.", 16, Style.MUTED)
	Style.section(_body, "게임 · 조작", Style.GOLD)
	Style.row(_body, "마우스 감도", Style.number(Preferences.sensitivity, 0.3, 2.0, 0.1, func(v: float) -> void: Preferences.sensitivity = v))
	Style.row(_body, "상호작용 / 착석", Style.select(["F", "R"], 0 if Preferences.interact_key == KEY_F else 1, func(v: int) -> void: Preferences.interact_key = KEY_F if v == 0 else KEY_R))
	# 개발자 모드(2026-11-22): 예전에는 --developer 로 실행해야만 켤 수 있었다. 개발 빌드에서는 여기서 켠다.
	if OS.is_debug_build():
		Style.section(_body, "개발자", Style.PINK)
		Style.row(_body, "개발자 모드", Style.toggle(developer, func(v: bool) -> void:
			developer = v
			developer_changed.emit(v)
			_note.text = "개발자 모드를 %s. 설정을 닫았다 다시 열면 개발자 탭이 보여요." % ("켰어요" if v else "껐어요")))
		Style.label(_body, "방장이면 설정에 「개발자」 탭이 생겨요 — 카드 시험대와 경기 조작. 경기 중 F1 봇 화면 · F2 다음 봇 · F3 턴 종료 · F4 선택 봇 차례.", 16, Style.MUTED)
	Style.label(_body, "WASD 이동 · Enter 참여 · A/D 훔쳐보기 · S 의자 회전 · 병·캡슐 들고 좌클릭 = 마시기·열기\n다트 턴 중 Q·E / 1–7 카드 꺼내기 · F 사용 · T 감정표현\nTab 플레이어 목록 · 사람마다 목소리 볼륨(Tab 지목 카드를 들었을 땐 Tab = 대상 바꾸기)", 17, Style.MUTED)

## 사운드(2026-12-05 사용자 "소리 설정 - 디테일하게 할 수 있게 여러 항목 추가").
## 종류마다 오디오 버스 하나(Preferences.BUS_*) — 막대를 움직이면 이미 나고 있는 소리도 바로 바뀌고, 그 종류의 견본 소리가 난다.
func _sound_section() -> void:
	Style.section(_body, "사운드", Style.PINK)
	Style.row(_body, "전체 볼륨 %", _slider(Preferences.master * 100, 0, 100, 5, func(v: float) -> void:
		Preferences.master = v / 100
		_sound_changed(Preferences.BUS_UI, "coin")))
	Style.row(_body, "음악 · 주크박스 %", _slider(Preferences.music * 100, 0, 100, 5, func(v: float) -> void:
		Preferences.music = v / 100
		_sound_changed(&"", "")))
	Style.row(_body, "다트 · 경기 효과음 %", _slider(Preferences.game_sfx * 100, 0, 100, 5, func(v: float) -> void:
		Preferences.game_sfx = v / 100
		_sound_changed(Preferences.BUS_GAME, "thunk")))
	Style.row(_body, "소품 · 장난 효과음 %", _slider(Preferences.sfx * 100, 0, 100, 5, func(v: float) -> void:
		Preferences.sfx = v / 100
		_sound_changed(Preferences.BUS_PROPS, "bounce")))
	Style.row(_body, "화면 · 메뉴 소리 %", _slider(Preferences.ui_sfx * 100, 0, 100, 5, func(v: float) -> void:
		Preferences.ui_sfx = v / 100
		_sound_changed(Preferences.BUS_UI, "deal")))
	Style.row(_body, "감정표현 소리 %", _slider(Preferences.emote_volume * 100, 0, 100, 5, func(v: float) -> void:
		Preferences.emote_volume = v / 100
		_sound_changed(Preferences.BUS_EMOTE, "pop_up")))
	Style.row(_body, "창이 뒤에 있으면 소리 끄기", Style.toggle(Preferences.mute_unfocused, func(v: bool) -> void:
		Preferences.mute_unfocused = v
		Preferences.apply_audio()))
	Style.label(_body, "다트 · 경기 = 다트 휙·꽂힘·카드·토큰·투척선 부저·남은 시간 째깍
소품 · 장난 = 병·공·음식 던지기와 화면에 묻는 소리 · 화면 · 메뉴 = 타이틀 카드·조준 다트
다른 사람 목소리는 아래 음성 채팅에서.", 16, Style.MUTED)


## 소리 막대가 움직였다: 버스 볼륨을 바로 걸고, 그 종류의 견본 소리를 짧게 낸다(너무 잦지 않게 PREVIEW_GAP_MS).
func _sound_changed(bus: StringName, sample: String) -> void:
	Preferences.apply_audio()
	if sample.is_empty() or Time.get_ticks_msec() - _preview_at < PREVIEW_GAP_MS:
		return
	_preview_at = Time.get_ticks_msec()
	Sfx.play(self, sample, -8.0, 1.0, bus)


## 음성 채팅(2026-11-01): 방식·키·장치·감도 + 마이크 테스트. 사람마다 볼륨은 경기 중 Tab 목록에서.
func _voice_section() -> void:
	Style.section(_body, "음성 채팅", Style.MINT)
	Style.row(_body, "음성 채팅 사용", Style.toggle(Preferences.voice_enabled, func(v: bool) -> void: Preferences.voice_enabled = v))
	Style.row(_body, "말하기 방식", Style.select(["눌러서 말하기", "음성 감지 · 자동"], Preferences.voice_mode, func(v: int) -> void:
		Preferences.voice_mode = v
		_render()))
	if Preferences.voice_mode == Preferences.PUSH_TO_TALK:
		Style.row(_body, "눌러서 말하기 키", Style.select(Preferences.VOICE_KEY_NAMES, Preferences.VOICE_KEYS.find(Preferences.voice_key), func(v: int) -> void: Preferences.voice_key = Preferences.VOICE_KEYS[v]))
	else:
		Style.row(_body, "음성 감지 감도 %", _slider(Preferences.voice_sensitivity * 100, 0, 100, 5, func(v: float) -> void: Preferences.voice_sensitivity = v / 100))
	var inputs: Array[String] = []
	inputs.assign(AudioServer.get_input_device_list())
	Style.row(_body, "마이크 장치", _device_select(inputs, maxi(inputs.find(Preferences.input_device), 0), func(v: int) -> void:
		Preferences.input_device = inputs[v]
		Preferences.apply_devices()))
	var outputs: Array[String] = []
	outputs.assign(AudioServer.get_output_device_list())
	Style.row(_body, "스피커 · 헤드셋", _device_select(outputs, maxi(outputs.find(Preferences.output_device), 0), func(v: int) -> void:
		Preferences.output_device = outputs[v]
		Preferences.apply_devices()))
	Style.row(_body, "마이크 음량 %", _slider(Preferences.voice_gain * 100, 0, 200, 5, func(v: float) -> void: Preferences.voice_gain = v / 100))
	Style.row(_body, "다른 사람 목소리 %", _slider(Preferences.voice_volume * 100, 0, 150, 5, func(v: float) -> void: Preferences.voice_volume = v / 100))
	_meter = VoiceMeter.new()
	_meter.voice = _voice()
	Style.row(_body, "마이크 테스트", _meter)
	Style.row(_body, "내 목소리 들어보기", Style.toggle(_voice() != null and _voice().loopback, func(v: bool) -> void:
		if _voice() != null: _voice().loopback = v))
	var how: String = "막대가 금색 줄을 넘으면 자동으로 목소리가 나가요(감도를 올리면 작은 소리도)."
	if Preferences.voice_mode == Preferences.PUSH_TO_TALK:
		how = "%s 를 누르고 있는 동안만 목소리가 나가요." % Preferences.VOICE_KEY_NAMES[Preferences.VOICE_KEYS.find(Preferences.voice_key)]
	Style.label(_body, how + "\n사람마다 볼륨·음소거는 경기 중 Tab. 들어보기는 이어폰을 끼고 쓰세요(스피커면 소리가 울려요).", 16, Style.MUTED)


## 장치 이름은 길 수 있다(예: "마이크 배열(디지털 마이크용 …)") → 칸 너비를 고정하고 넘치는 글자는 자른다.
static func _device_select(items: Array[String], value: int, action: Callable) -> OptionButton:
	var control := Style.select(items, value, action)
	control.fit_to_longest_item = false
	control.clip_text = true
	control.custom_minimum_size.x = 300
	return control

func _room() -> void:
	Style.section(_body, "이 방의 플레이 규칙", Style.MINT)
	if not session.room.settings.solo:
		# ESC 모달을 연 상태에서도 초대 정보를 바로 확인하고 복사할 수 있다.
		var code := LineEdit.new()
		code.text = session.invitation()
		code.editable = false
		Style.row(_body, "초대 코드", code)
		Style.secondary(_body, "초대 코드 복사", func() -> void:
			DisplayServer.clipboard_set(session.invitation())
			_note.text = "초대 코드를 복사했어요. 친구에게 전달하세요.")
	_capacity_rows()
	# [2026-12-04 요청 ⑧ 베타 잠금] 클래식 · 네온 오락실은 목록에 "· 베타 잠금"으로 보이되 고를 수 없다.
	_draft.apply_beta_lock()
	Style.row(_body, "한 번에 설정", _lock_items(Style.select(RoomSettings.PRESETS, _draft.preset, func(v: int) -> void: _draft.apply_preset(v); _render()), RoomSettings.LOCKED_PRESETS))
	var description := Style.label(_body, RoomSettings.DESCRIPTIONS[_draft.preset], 17, Style.MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Style.secondary(_body, "프리셋 설명 접기 / 펼치기", func() -> void: description.visible = not description.visible)
	Style.section(_body, "승리 · 라운드 · 시간", Style.GOLD)
	Style.row(_body, "승리 조건", Style.select(["라운드 종료 · 최고 점수", "목표 점수 먼저 도달", "카운트다운 · 정확히 0"], _draft.win_mode, func(v: int) -> void: _draft.win_mode = v))
	Style.row(_body, "목표 / 시작 점수", Style.number(_draft.target_score, 50, 1000, 10, func(v: float) -> void: _draft.target_score = int(v)))
	Style.row(_body, "최대 라운드", Style.number(_draft.rounds, 1, 20, 1, func(v: float) -> void: _draft.rounds = int(v)))
	Style.row(_body, "다트 턴 · 초", Style.number(_draft.dart_seconds, 5, 120, 5, func(v: float) -> void: _draft.dart_seconds = v))
	Style.section(_body, "카드", Style.PINK)
	Style.row(_body, "카드 사용", Style.toggle(_draft.cards_enabled, func(v: bool) -> void: _draft.cards_enabled = v))
	Style.row(_body, "특수 카드 포함", Style.toggle(_draft.special_cards, func(v: bool) -> void: _draft.special_cards = v))
	Style.row(_body, "특수 카드 추첨 확률 %", Style.number(_draft.special_chance, 0, 100, 5, func(v: float) -> void: _draft.special_chance = v))
	Style.section(_body, "맵 · 분위기 · 방해", Style.MINT)
	Style.row(_body, "맵 테마", _lock_items(Style.select(["따뜻한 펍", "네온 오락실"], _draft.theme_id, func(v: int) -> void: _draft.theme_id = v), RoomSettings.LOCKED_THEMES))
	Style.row(_body, "음주 연출", Style.toggle(_draft.alcohol, func(v: bool) -> void: _draft.alcohol = v))
	Style.row(_body, "취기 강도 · 0 꺼짐 / 3 강함", Style.number(_draft.intoxication, 0, 3, 1, func(v: float) -> void: _draft.intoxication = v))
	Style.row(_body, "카드를 받을 때 함께 마시기", Style.toggle(_draft.drink_on_deal, func(v: bool) -> void: _draft.drink_on_deal = v))
	Style.row(_body, "소품 잡기 / 방해", Style.toggle(_draft.props_enabled, func(v: bool) -> void: _draft.props_enabled = v))
	Style.row(_body, "경기 끝 꼴찌 벌칙", Style.toggle(_draft.punishment, func(v: bool) -> void: _draft.punishment = v))
	Style.row(_body, "공간 효과음 %", Style.number(_draft.object_volume * 100, 0, 100, 5, func(v: float) -> void: _draft.object_volume = v / 100))
	if session.room.phase != RoomState.Phase.LOBBY:
		_note.text = "경기 중 변경: 라운드 상한, 다음 턴부터 제한 시간, 다음 배부부터 특수 카드 확률. 나머지는 대기실에서 바꿔요."

## 2026-11-08 사용자 요청 "인원수를 방장이 다시 정할 수 없는 것도 설정에서 다시 정할 수 있게":
## 방장 탭 맨 위에 인원수 칸. 대기실에서만 바꿀 수 있고(경기 중엔 자리·턴 순서가 꼬인다) 지금 들어온 사람 수보다 적게는 못 줄인다.
## 연습 방은 "연습 상대 봇" 수로 정한다(인원 = 봇 + 나). 서버도 같은 검사를 한다(RoomState.resize).
func _capacity_rows() -> void:
	var room: RoomState = session.room
	var humans: int = session.human_count()
	var lobby: bool = room.phase == RoomState.Phase.LOBBY
	if room.settings.solo:
		var bots := Style.number(_draft.bot_count, 0, RoomState.MAX_PLAYERS - humans, 1, func(v: float) -> void:
			_draft.bot_count = int(v)
			_draft.capacity = int(v) + humans)
		Style.row(_body, "연습 상대 봇", bots)
		_lock_when_playing(bots, lobby)
	else:
		var low: int = maxi(RoomState.MIN_PLAYERS, room.players.size())
		var seats := Style.number(clampi(_draft.capacity, low, RoomState.MAX_PLAYERS), low, RoomState.MAX_PLAYERS, 1, func(v: float) -> void: _draft.capacity = int(v))
		Style.row(_body, "최대 인원", seats)
		_lock_when_playing(seats, lobby)
	var hint: String = "지금 %d명이 들어와 있어요. 인원수만큼 테이블 의자·카드 매트가 깔려요." % room.players.size()
	if not lobby:
		hint = "인원수는 대기실에서만 바꿀 수 있어요(경기 중에는 자리 순서가 꼬여요)."
	elif not room.settings.solo:
		hint += " 들어온 사람보다 적게는 줄일 수 없어요."
	Style.label(_body, hint, 16, Style.MUTED)


## 경기 중이면 숫자 칸(Style.number = SpinBox)을 잠근다.
static func _lock_when_playing(control: SpinBox, lobby: bool) -> void:
	control.editable = lobby


func _developer() -> void:
	_card_test()
	_card_bench()
	_match_tools()
	Style.section(_body, "밸런스 실험실", Style.PINK)
	Style.label(_body, "방장만 사용 가능 · 수치는 팀 미확정", 17, Style.MUTED)
	Style.row(_body, "병 적중 스턴 · 초", Style.number(_draft.hit_stun, 0, 3, 0.1, func(v: float) -> void: _draft.hit_stun = v))
	Style.row(_body, "빗나감 회수 대기 · 초", Style.number(_draft.miss_cooldown, 0.5, 10, 0.5, func(v: float) -> void: _draft.miss_cooldown = v))
	for entry: Dictionary in Catalog.CARDS:
		if not Catalog.is_available(Catalog.type_of(str(entry.id))): continue
		var id: String = entry.id
		var line := HBoxContainer.new()
		_body.add_child(line)
		var caption := Style.label(line, str(entry.name), 18)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(Style.toggle(not _draft.disabled_cards.has(id), func(v: bool) -> void:
			if v: _draft.disabled_cards.erase(id)
			elif not _draft.disabled_cards.has(id): _draft.disabled_cards.append(id)))
		line.add_child(Style.number(float(_draft.card_weights.get(id, 1.0)), 0.01, 100, 0.1, func(v: float) -> void: _draft.card_weights[id] = v))
	Style.label(_body, "오른쪽 수치는 같은 카드 종류 안의 상대 가중치입니다.\n카드 추가·제외는 이 방의 추첨 목록에만 적용됩니다.", 17, Style.MUTED)


func _card_test() -> void:
	Style.section(_body, "카드 조합 테스트", Style.MINT)
	if game == null or not game.can_start_card_test():
		Style.label(_body, "혼자 플레이 맵에 입장한 뒤, 경기 시작 전에 이용할 수 있어요.", 17, Style.MUTED)
		return
	Style.label(_body, "사람마다 카드를 한 장씩 골라 바로 조준하고 던져 보세요. 다음 턴으로 넘어가지 않아요.", 16, Style.MUTED)
	var names: Array[String] = ["카드 없음"]
	var types: Array[int] = [-1]
	for type in range(Catalog.count()):
		if Catalog.is_available(type):
			names.append(str(Catalog.card(type).name))
			types.append(type)
	for player: MatchPlayer in game.controller.state.players:
		var peer_id: int = player.peer_id
		var label: String = "투척자 · 나" if peer_id == game.controller.local_peer_id else "방해자 · " + player.display_name
		var selected: int = types.find(int(game.card_test_selection.get(peer_id, -1)))
		Style.row(_body, label, Style.select(names, maxi(0, selected), func(index: int) -> void:
			game.card_test_selection[peer_id] = types[index]))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	_body.add_child(actions)
	Style.button(actions, "조합 다시 시작" if game.controller.card_test_active else "조합 테스트 시작", func() -> void:
		if game.can_start_card_test():
			game.start_card_test()
			_close())
	if game.controller.card_test_active:
		Style.secondary(actions, "테스트 끝내기", func() -> void:
			game.stop_card_test()
			_close())
		Style.label(_body, game.controller.notice, 16, Style.MUTED)

## [개발자 모드] 카드 시험대: 손패와 상관없이 아무 카드나 눌러 바로 써 본다.
## 진짜 사용 경로(MatchCards.developer_play)를 그대로 지나므로 여기서 본 것이 경기에서 보는 것과 같다.
func _card_bench() -> void:
	Style.section(_body, "카드 시험대", Style.MINT)
	if game == null or game.controller == null or game.controller.cards == null:
		Style.label(_body, "경기 중(카드를 쓰는 방)에만 쓸 수 있어요.", 17, Style.MUTED)
		return
	var names: Array[String] = ["지금 던지는 사람"]
	for player in game.controller.state.players:
		names.append(str(player.display_name))
	_bench_target = clampi(_bench_target, 0, names.size() - 1)
	Style.row(_body, "대상", Style.select(names, _bench_target, func(v: int) -> void: _bench_target = v))
	Style.label(_body, "카드를 누르면 바로 씁니다. 대상은 카드가 정한 쪽이 먼저고(나에게 거는 카드·무효 등) 여기 고른 사람은 「상대 1명」·「Tab 지목」 카드에만 쓰입니다.
직접 겨누거나 고르는 카드(속박·끌어당기기·정밀 조정·홀짝·구역 카드)는 손에 들려 주고 창을 닫아요 — 조준·선택한 뒤 F 로 쓰세요.", 16, Style.MUTED)
	for category in range(CardHandRules.CATEGORY_NAMES.size()):
		Style.label(_body, str(CardHandRules.CATEGORY_NAMES[category]), 18, Style.GOLD)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		_body.add_child(flow)
		for type in range(Catalog.count()):
			if not Catalog.is_available(type) or int(Catalog.card(type).category) != category: continue
			var card_type: int = type
			Style.secondary(flow, str(Catalog.card(type).name), func() -> void: _play_card(card_type))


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
		_note.text = "「%s」 못 들었어요 — %s" % [str(Catalog.card(type).name), held]
		return
	var problem: String = game.controller.developer_card(game.controller.local_peer_id, type, target)
	_note.text = "「%s」 %s" % [str(Catalog.card(type).name), "사용!" if problem.is_empty() else "못 씀 — " + problem]


## [개발자 모드] 경기 조작: 점수·차례·효과를 바로 바꾼다.
func _match_tools() -> void:
	Style.section(_body, "경기 조작", Style.GOLD)
	if game == null or game.controller == null:
		Style.label(_body, "경기 중에만 쓸 수 있어요.", 17, Style.MUTED)
		return
	var controller: MatchController = game.controller
	var me: MatchPlayer = controller.state.find_player(controller.local_peer_id)
	var score := HBoxContainer.new()
	score.add_theme_constant_override("separation", 8)
	_body.add_child(score)
	Style.label(score, "내 점수", 18).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for delta: int in [-50, -10, 10, 50]:
		var step: int = delta
		Style.secondary(score, "%+d" % step, func() -> void:
			var now: MatchPlayer = controller.state.find_player(controller.local_peer_id)
			if now == null: return
			controller.developer_set_score(now.peer_id, now.score + step)
			_note.text = "내 점수 %d" % controller.state.find_player(controller.local_peer_id).score)
	Style.secondary(score, "0으로", func() -> void:
		controller.developer_set_score(controller.local_peer_id, 0)
		_note.text = "내 점수 0")
	Style.label(_body, "지금 내 점수 %d점" % (me.score if me != null else 0), 16, Style.MUTED)
	var turn := HBoxContainer.new()
	turn.add_theme_constant_override("separation", 8)
	_body.add_child(turn)
	Style.label(turn, "차례 · 효과", 18).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Style.secondary(turn, "차례 끝내기", func() -> void:
		controller.developer_skip()
		_note.text = "차례를 끝냈어요(F3 과 같아요).")
	Style.secondary(turn, "카드 효과 모두 지우기", func() -> void:
		controller.developer_clear_effects()
		_note.text = "걸려 있던 카드 효과를 모두 지웠어요.")
	Style.secondary(turn, "투척선으로", func() -> void:
		_note.text = "투척선 뒤로 옮겼어요." if game.developer_teleport(controller.local_peer_id) else "지금은 옮길 수 없어요.")


## [요청 ⑧] 드롭다운에서 잠긴 항목을 고를 수 없게 하고 이름 뒤에 "· 베타 잠금"을 붙인다.
func _lock_items(control: OptionButton, locked: Array[int]) -> OptionButton:
	for index in locked:
		if index < control.item_count:
			control.set_item_disabled(index, true)
			control.set_item_text(index, control.get_item_text(index) + "  · 베타 잠금")
	return control


func _apply() -> void:
	if mode == "personal":
		Preferences.save()
	elif session != null:
		_draft.sanitize()
		_draft.apply_beta_lock()
		session.change_settings(_draft.to_snapshot())
	_close()

func _close() -> void:
	if _voice() != null:
		_voice().monitoring = false
		_voice().loopback = false
	closed.emit()
	queue_free()
