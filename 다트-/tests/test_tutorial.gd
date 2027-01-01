extends SceneTree
## 튜토리얼(game/tutorial/tutorial.gd)을 처음부터 끝까지 진행한다: 행동해야만 다음으로 가고, 잘못해도 막히지 않으며,
## 토큰은 주지 않고, 끝내거나 건너뛰면 다음부터 저절로 뜨지 않는다.
const Tutorial = preload("res://game/tutorial/tutorial.gd")
const PlayerWallet = preload("res://app/player_wallet.gd")
const Step = Tutorial.Step
const LINE := Vector3(0, 0, TableView.THROW_LINE_Z + 0.6)

var main: Node
var game: GameView
var guide: Tutorial


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, message: String) -> void:
	if not value:
		printerr("FAIL: ", message)
		quit(1)
		assert(value, message)


func _run() -> void:
	main = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check(main._game == null, "시험에서는 튜토리얼이 저절로 시작되지 않는다")
	PlayerWallet.tutorial_done = false
	var tokens: int = PlayerWallet.tokens
	main.front.port = 17987
	await _start()
	await _play_through()
	check(PlayerWallet.tokens == tokens, "튜토리얼은 토큰을 주지 않는다")
	guide._panel.finished.emit("solo")
	await _frames(3)
	check(main._game == null and main.front.visible and not main.front.at_home(), "끝에서 혼자 하기를 고르면 혼자 하기 화면으로 간다")
	check(PlayerWallet.tutorial_done, "끝내면 본 것으로 적는다")
	# 건너뛰기: 첫 단계에서 나가도 다시 저절로 뜨지 않는다.
	PlayerWallet.tutorial_done = false
	main.front.show_home()
	await _start()
	guide.toggle_pause()
	check(guide._panel._window != null, "Esc 로 건너뛰기 창이 열린다")
	guide.toggle_pause()
	check(guide._panel._window == null, "한 번 더 누르면 닫힌다")
	guide._panel.finished.emit("menu")
	await _frames(3)
	check(main._game == null and main.front.at_home(), "건너뛰면 첫 화면으로 간다")
	check(PlayerWallet.tutorial_done, "건너뛰어도 본 것으로 적는다")
	await _normal_solo_room()
	main.queue_free()
	await process_frame
	print("PASS: tutorial advances only on the real action, recovers from mistakes, gives no tokens and never returns by itself")
	quit()


func _start() -> void:
	main.start_tutorial()
	await _until(func() -> bool: return main._game != null, "튜토리얼 방이 열린다")
	game = main._game
	guide = game.tutorial
	check(guide != null and game.bot_social == null and game.controller.room_settings.tutorial, "튜토리얼이 붙고 봇 수다는 빠진다")


func _play_through() -> void:
	var me: PlayerView = game.actors[1]
	var bot_id: int = -1
	for id: int in game.actors:
		if id != 1: bot_id = id
	await _frames(20)
	check(guide.step == Step.WALK, "가만히 있으면 넘어가지 않는다")
	me.position += Vector3(0, 0, 2.0)
	await _reach(Step.SIT)
	game.force_seat(1)
	await _reach(Step.JOIN)
	main.session.set_ready(true)
	await _reach(Step.STAND)
	var state: MatchState = game.controller.state
	check(state.phase == MatchState.Phase.AIMING and state.active_player().peer_id == 1, "카드 나누기 없이 바로 내 차례다")
	check(state.find_player(1).hand.is_empty() and state.darts_left > 0, "처음에는 다트만 있다")
	check(game.controller.remaining_seconds() > 600.0, "시간에 쫓기지 않는다")
	me.seated = false
	me.position = TableView.standing_spot(0)
	await _reach(Step.LINE)
	me.position = LINE
	await _reach(Step.THROW)
	# 약하게 던지면 왜 빗나갔는지 알려 주고, 다트가 떨어지면 새로 준다.
	for index in range(3):
		await _throw(0.3)
	check(guide._hits == 0 and guide._note.contains("힘이 모자랐어요"), "약하게 던지면 더 오래 누르라고 알려 준다")
	await _until(func() -> bool: return state.phase == MatchState.Phase.AIMING and state.darts_left == 3, "다트를 다시 채운다")
	for index in range(3):
		await _throw(1.0)
	check(guide._hits == 3, "세 발을 맞혔다")
	await _reach(Step.AIM_BOT)
	await _until(func() -> bool: return state.active_player().peer_id == bot_id, "봇 차례가 된다")
	check(state.find_player(1).hand.size() == Tutorial.BOT_CARDS.size(), "봇에게 쓸 카드를 받는다")
	# 봇은 카드를 맞을 때까지 기다린다. 나에게 잘못 쓰면 카드를 다시 준다.
	await create_timer(6.0).timeout
	check(guide.step == Step.AIM_BOT and state.darts_left == 3, "봇이 기다려 준다")
	await _use_card(1)
	check(guide.step == Step.AIM_BOT and guide._retrying, "나에게 쓰면 넘어가지 않는다")
	await _until(func() -> bool: return not guide._retrying and state.find_player(1).hand.size() == 3, "카드를 다시 준다")
	await _until(func() -> bool: return guide._turn_peer == 0, "봇 차례를 다시 연다")
	await _use_card(bot_id)
	await _reach(Step.WATCH)
	await _reach(Step.SWAP)
	await _until(func() -> bool: return state.active_player().peer_id == 1 and state.phase == MatchState.Phase.AIMING, "다시 내 차례다")
	# Q 로 바꿔 들기: 카드를 써 버리면 다시 주고, 들었다가 내려야 넘어간다.
	await _use_card(1)
	check(guide.step == Step.SWAP and guide._retrying, "카드를 써 버리면 넘어가지 않는다")
	await _until(func() -> bool: return not guide._retrying and guide._turn_peer == 0 and state.find_player(1).hand.size() == Tutorial.SELF_CARDS.size(), "카드를 다시 준다")
	check(not guide._lifted, "들었던 것을 잊는다")
	game.controller.request_card("select", 0)
	await _frames(5)
	check(guide.step == Step.SWAP and guide._lifted, "들기만 해서는 넘어가지 않는다")
	var turn: int = state.turn_id
	game.controller.request_card("lower", 0)
	await _reach(Step.SELF)
	check(state.turn_id == turn and state.find_player(1).hand.size() == Tutorial.SELF_CARDS.size(), "같은 차례를 이어 간다")
	me.position = LINE
	await _use_card(1)
	await _reach(Step.CARD_DART)
	await _throw(1.0)
	await _reach(Step.GATHER)
	await _until(func() -> bool: return state.phase == MatchState.Phase.TABLE, "라운드가 끝나 자리로 모인다")
	check(game.controller.remaining_seconds() > 600.0, "앉을 때까지 기다려 준다")
	await _frames(20)
	check(guide.step == Step.GATHER and not me.seated, "앉아야 넘어간다")
	game.force_seat(1)
	await _reach(Step.DONE)
	check(is_equal_approx(state.find_player(1).speed_scale, 1.0), "튜토리얼에서는 느려지지 않는다")
	check(guide._panel._window != null, "마침 창이 뜬다")
	check(state.round_number == 1 and state.phase != MatchState.Phase.FINISHED, "경기가 끝난 것으로 치지 않는다")


func _use_card(target: int) -> void:
	await _until(func() -> bool: return game.controller.state.phase == MatchState.Phase.AIMING, "카드를 쓸 수 있는 때다")
	game.controller.request_card("select", 0)
	await _frames(2)
	check(game.controller.state.find_player(1).pending_card >= 0, "카드를 꺼내 든다")
	game.controller.request_card("use", target)
	await _frames(2)


func _throw(charge: float) -> void:
	var state: MatchState = game.controller.state
	await _until(func() -> bool: return state.phase == MatchState.Phase.AIMING and state.darts_left > 0, "던질 수 있다")
	game.actors[1].position = LINE
	var before: int = guide._throws
	game.throw_input.throw_requested.emit(Vector2.ZERO, charge)
	await _until(func() -> bool: return guide._throws > before, "던진 것을 센다")


## 보통 혼자 하는 방은 예전 그대로다.
func _normal_solo_room() -> void:
	var options := RoomSettings.new()
	options.social_lobby = true
	options.solo = true
	options.capacity = 2
	options.bot_count = 1
	main.session.host_room("테스터", 17987, options)
	await _until(func() -> bool: return main._game != null, "보통 방이 열린다")
	check(main._game.tutorial == null and main._game.bot_social != null, "보통 방에는 튜토리얼이 붙지 않는다")
	await _frames(5)
	main.session.leave_room()
	await _frames(3)
	var open := RoomSettings.new()
	open.tutorial = true
	open.sanitize()
	check(not open.tutorial, "여럿이 하는 방은 튜토리얼이 될 수 없다")


func _reach(step: int) -> void:
	await _until(func() -> bool: return guide.step == step, "%s 단계로 간다(지금 %s)" % [Step.keys()[step], Step.keys()[guide.step]])


func _frames(count: int) -> void:
	for index in range(count):
		await process_frame


func _until(condition: Callable, what: String, seconds: float = 15.0) -> void:
	var deadline: int = Time.get_ticks_msec() + roundi(seconds * 1000)
	while not condition.call():
		check(Time.get_ticks_msec() < deadline, what)
		await process_frame
