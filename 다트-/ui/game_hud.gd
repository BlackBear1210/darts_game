class_name GameHUD
extends CanvasLayer
## 경기 상태를 표시하고 사용자 요청을 소유 노드에 전달한다.
## 카드 목록(이름·분류)은 카드 라운드 시연의 것을 그대로 쓴다 — 카드 정의는 한 곳만 유지한다.
const CardCatalog = preload("res://game/card_round/rules/card_catalog.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const PlayerWallet = preload("res://app/player_wallet.gd")

signal leave_requested
signal lobby_requested

var game: GameView
var controller: MatchController
var throw_input: DartThrowController
var _root: Control
## 점수·차례 글자 뒤 반투명 판넬(펍 테마). 글자 크기에 맞춰 매 프레임 크기를 맞춘다.
var _score_panel: Panel
var _score: Label
var _turn: Label
var _help: Label
var _result: Label
var _charge: ProgressBar
var _buttons: HBoxContainer
var _restart: Button
var _lobby: Button
var _cross: Label
var _preview: TextureRect
var _bot_label: Label
var _viewport: SubViewport
var _bot_camera: Camera3D
var _selected_bot: int = 0
var _preview_enabled: bool = true
var _notice_text: String = ""
var _notice_at: float = 0
## 마지막으로 오른쪽 버튼으로 충전을 취소한 시각(잠깐 "충전 취소" 표시).
var _cancelled_at: float = -10.0


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 펍 색 테마(ui/pub_theme.gd): 글자 크림색, 충전 막대 놋쇠색, 버튼 초록+놋쇠 테두리.
	_root.theme = PubTheme.build()
	add_child(_root)
	_score_panel = Panel.new()
	_score_panel.position = Vector2(8, 8)
	_score_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_score_panel)
	_score = _label(Vector2(18, 16), 19)
	_turn = _label(Vector2(18, 175), 22)
	_help = _label(Vector2(18, -122), 16)
	_help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_KEEP_SIZE)
	_help.position = Vector2(18, -122)
	_result = _label(Vector2(18, 315), 20)
	_result.custom_minimum_size.x = 315
	_result.size.x = 315
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_charge = ProgressBar.new()
	_charge.position = Vector2(18, 275)
	_charge.size = Vector2(260, 24)
	_charge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_charge)
	_cross = _label(Vector2.ZERO, 28)
	_cross.text = "+"
	_cross.size = Vector2(32, 40)
	_cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	_buttons = HBoxContainer.new()
	_buttons.position = Vector2(18, 445)
	_root.add_child(_buttons)
	_restart = _button("재경기", _buttons, func() -> void:
		controller.restart()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	_lobby = _button("대기실 / 봇 교체", _buttons, func() -> void: lobby_requested.emit())
	_button("시작 화면으로", _buttons, func() -> void: leave_requested.emit())
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(320, 180)
	_viewport.gui_disable_input = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_bot_camera = Camera3D.new()
	_bot_camera.fov = 75
	_viewport.add_child(_bot_camera)
	_bot_camera.current = true
	_preview = TextureRect.new()
	_preview.texture = _viewport.get_texture()
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_SCALE
	_root.add_child(_preview)
	_bot_label = _label(Vector2.ZERO, 17)


func configure(match_controller: MatchController, input: DartThrowController) -> void:
	controller = match_controller
	throw_input = input
	throw_input.charge_cancelled.connect(func() -> void: _cancelled_at = controller._now())
	game = controller.get_parent() as GameView
	if game.controller.room_settings.social_lobby:
		_root.hide()
		game.lounge_hud = preload("res://ui/lounge_hud.gd").new()
		game.lounge_hud.game = game
		add_child(game.lounge_hud)
	_viewport.world_3d = game.get_world_3d()


func _label(at: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = at
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(label)
	return label


func _button(text: String, parent: Node, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _unhandled_input(event: InputEvent) -> void:
	if game == null or not game.developer_enabled or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_F1:
			_preview_enabled = not _preview_enabled
		KEY_F2:
			_selected_bot += 1
		KEY_F3:
			controller.developer_skip()
		KEY_F4:
			var bots := _bots()
			if not bots.is_empty():
				controller.developer_bot_turn(bots[_selected_bot % bots.size()].identity.peer_id)


func _bots() -> Array[PlayerView]:
	var bots: Array[PlayerView] = []
	for actor: PlayerView in game.actors.values():
		if actor.identity.is_bot:
			bots.append(actor)
	return bots


func _process(_delta: float) -> void:
	if game == null or game.controller.room_settings.social_lobby:
		return
	_help.position = Vector2(18, _root.size.y - (140 if game.developer_enabled else 116))
	_buttons.position = Vector2(18, _root.size.y - 38)
	var state := controller.state
	var lines := PackedStringArray(["다트 파티  /  최고 누적 점수"])
	for player in state.players:
		# 자리 표식(●▲■◆)을 붙여 3D 이름표·발밑 매트·칠판과 같은 기호로 맞춘다.
		lines.append("%s%s  %.1f점%s" % ["▶ " if player == state.active_player() else "   ", PlayerLook.tag(player.seat, player.display_name), player.score,
			"  [슬로우]" if player.speed_scale < 1.0 else ""])
	_score.text = "\n".join(lines)
	var active_name: String = state.active_player().display_name if state.active_player() != null else "대기"
	var gathering: bool = state.phase == MatchState.Phase.TABLE
	var key: String = OS.get_keycode_string(Preferences.interact_key)
	if state.phase == MatchState.Phase.CARDS:
		_turn.text = "라운드 %d / %d · 카드 나눠 주기\n남은 시간 %.1f초 · 다트 전에 각자 %d장" % [state.round_number, controller.config.rounds, controller.remaining_seconds(), CardHandRules.HAND_LIMIT]
	elif gathering:
		_turn.text = "라운드 %d 준비 · 테이블 집합!\n남은 시간 %.1f초 · 자기 색 자리에서 %s로 앉기" % [state.round_number, controller.remaining_seconds(), key]
	else:
		_turn.text = "라운드 %d / %d · %s\n남은 시간 %.1f초 · 다트 %d / %d발" % [state.round_number, controller.config.rounds, active_name, controller.remaining_seconds(), state.darts_left, controller.config.darts_per_turn]
	var id: int = controller.local_peer_id
	var me := state.find_player(id)
	if me != null and me.speed_scale < 1.0:
		_turn.text += "\n슬로우 페널티: 이번 라운드 이동 속도 %d%%" % roundi(me.speed_scale * 100)
	# 내 손패: 종류별 장수(카드 그림은 왼쪽 아래 1인칭 부채에 있다).
	if me != null and not me.hand.is_empty():
		var categories: Array[int] = []
		for type: int in me.hand:
			categories.append(int(CardCatalog.card(type).category))
		_turn.text += "\n손패 %d장 · %s" % [me.hand.size(), CardHandRules.summary(categories)]
	var seated: bool = game.is_seated(id)
	var in_zone: bool = game.can_throw_from(id)
	var seat_text: String = key + ": 일어서기" if seated else (key + ": 착석 가능 (선택)" if game.can_sit(id) else ("투척선 뒤 — 던질 수 있습니다" if in_zone else "다트 홀로 가야 던질 수 있습니다"))
	if gathering and not seated:
		seat_text = key + ": 지금 앉으세요!" if game.can_sit(id) else "자기 색 자리로 이동하세요 (늦으면 자동 착석 + 슬로우)"
	elif not seated and game.actors.has(id) and TableView.in_block_zone((game.actors[id] as PlayerView).position):
		# 몸으로 막기(2026-11-02): 레인 옆벽의 틈 안에 서 있다 → 날아오는 다트를 몸으로 가로막을 수 있다.
		seat_text = "몸으로 막는 중 — 맞으면 잠깐 못 움직이지만 방해 성공 보상"
	var can_throw: bool = state.phase == MatchState.Phase.AIMING and state.active_player() != null and state.active_player().peer_id == id
	# 벌칙(2026-11-23): 꼴찌는 과녁판에 묶여 아무것도 못 하고, 나머지는 돌아가는 그 판을 맞힌다.
	if state.punish_target != 0 and state.phase in MatchController.DART_PHASES:
		var tied: MatchPlayer = state.find_player(state.punish_target)
		if state.punish_target == id:
			seat_text = "벌칙 · 과녁판에 묶였어요 — A · D 로 판 돌리는 방향 바꾸기 · 머리 맞으면 토큰 −%d · 몸통 −%d" % [PlayerWallet.PUNISH_HEAD, PlayerWallet.PUNISH_BODY]
		else:
			seat_text = "벌칙 · %s 가 과녁판에 묶여 돌고 있어요 — 머리 +%d · 몸통 +%d 토큰" % [tied.display_name if tied != null else "꼴찌", PlayerWallet.PUNISH_HEAD, PlayerWallet.PUNISH_BODY]
	var throw_status: String = "투척 가능: 왼쪽 버튼을 누르고 놓으세요"
	if state.phase == MatchState.Phase.FINISHED:
		throw_status = "경기 종료"
	elif gathering:
		throw_status = "테이블 집합 중"
	elif state.active_player() == null or state.active_player().peer_id != id:
		throw_status = "다른 플레이어 차례입니다"
	elif state.phase == MatchState.Phase.FLIGHT:
		throw_status = "다트 발사 중"
	elif state.phase == MatchState.Phase.SETTLING:
		throw_status = "착탄 정산 중"
	elif not in_zone and game.has_method("oche_over") and game.oche_over():
		# [2026-11-29 요청 ①] 다트 홀 안이지만 투척선 앞(과녁 쪽)에 서 있다 — 어디로 가야 하는지 콕 집어 말한다.
		throw_status = "투척선을 넘었어요 · 선 뒤로 물러나야 점수 투척이 됩니다"
	elif not in_zone:
		throw_status = "다트 홀로 이동하세요 · 투척선 뒤에서만 던질 수 있습니다"
	elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		throw_status = "게임 화면 클릭: 마우스 복귀"
	elif throw_input.charging:
		throw_status = "충전 중: 놓으면 발사 · 오른쪽 버튼 취소"
	elif controller._now() - _cancelled_at < 1.2:
		throw_status = "충전 취소"
	_charge.value = throw_input.timing * 100
	_charge.visible = can_throw
	_help.text = "%s · %s\nWASD 이동 · 마우스 시점 · Space 점프(길게 누를수록 높게) · Ctrl 숙이기\n왼쪽 버튼 유지: 충전 / 놓기: 투척 / 오른쪽 버튼: 취소 · Esc: 마우스 해제/복귀" % [seat_text, throw_status]
	if game.developer_enabled:
		_help.text += "\n개발: F1 봇 화면 · F2 다음 봇 · F3 턴 종료 · F4 선택 봇 차례"
	_result.text = ""
	if not state.last_hit.is_empty():
		_result.text = str(state.last_hit.reason)
	if controller.notice != _notice_text:
		_notice_text = controller.notice
		_notice_at = controller._now()
	if controller._now() - _notice_at < 5:
		_result.text += "\n" + _notice_text
	var finished: bool = state.phase == MatchState.Phase.FINISHED
	_cross.visible = not finished
	_buttons.visible = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or finished
	_restart.visible = finished and controller.session.is_room_host() and state.players.size() >= 2
	_lobby.visible = controller.session.is_room_host()
	if finished:
		_result.text = "경기 종료\n" + ranking_text()
	# 점수 판넬: 점수 글자 위부터 차례 글자 아래까지 감싼다(글자 수가 바뀌면 같이 커진다).
	var text_width := maxf(_score.get_combined_minimum_size().x, _turn.get_combined_minimum_size().x)
	_score_panel.size = Vector2(text_width + 22, _turn.position.y + _turn.get_combined_minimum_size().y + 6 - _score_panel.position.y)
	_update_bot_view()


## 결과 화면 순위 줄. 순위는 MatchState.ranking 한 곳에서만 세고, 토큰은 그 순위로 계산한다(app/player_wallet.gd).
func ranking_text() -> String:
	var state := controller.state
	var lines := PackedStringArray()
	for row: Dictionary in state.ranking():
		var player: MatchPlayer = row.player
		var punished: bool = player.peer_id == state.punish_target
		var tokens: int = PlayerWallet.match_reward(int(row.rank), player.peer_id == state.punished_id(), player.punish_tokens)
		var tail: String = "벌칙 %d대(머리 %d) · 토큰 %+d" % [player.punish_hits, player.punish_heads, tokens] if punished else "토큰 %+d" % tokens
		lines.append("%d위  %s  %.1f점  ·  %s" % [int(row.rank), player.display_name, player.score, tail])
	lines.append("")
	lines.append("내 토큰 %d개 (이번 판 %+d)" % [PlayerWallet.tokens, game.token_change])
	return "\n".join(lines)


func _update_bot_view() -> void:
	var bots := _bots()
	var show: bool = game.developer_enabled and _preview_enabled and not bots.is_empty()
	_preview.visible = show
	_bot_label.visible = show
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if show else SubViewport.UPDATE_DISABLED
	if not show:
		return
	var bot: PlayerView = bots[_selected_bot % bots.size()]
	_bot_camera.global_position = bot.eye_position()
	_bot_camera.global_rotation = Vector3(bot.pitch, bot.rotation.y, 0)
	_bot_camera.cull_mask = 0xfffff & ~(1 << (bot.identity.seat + 1))
	var width: float = minf(320, _root.size.x * 0.32)
	_preview.size = Vector2(width, width * 9.0 / 16.0)
	_preview.position = Vector2(_root.size.x - width - 16, 40)
	_bot_label.position = _preview.position - Vector2(0, 26)
	_bot_label.text = "%s  /  1인칭 시야" % bot.identity.display_name
