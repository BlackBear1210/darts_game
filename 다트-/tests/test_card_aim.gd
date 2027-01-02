extends SceneTree
## 카드 새 조작(2026-12-19): 카드를 들면 빛나는 곳으로 날아간다 · 나에게 쓰려면 우클릭.
##   godot --headless --path . --script res://tests/test_card_aim.gd
## 확인: 내 차례에 쓰면 바로 다트를 들고 이어진 클릭은 잠깐 삼킨다 · 남의 차례에는 다음 카드를 든다 · 조준점 근처의 가장 가까운 한 사람만 잡힌다 · 좌클릭 = 그 사람 · 우클릭 = 나 · 안 겨누면 안 쓰인다 ·
##       나에게 못 쓰는 카드는 우클릭해도 손에 남는다 · 기다리는 사람에게 붙인 카드는 그 사람 차례에 켜지고 새 라운드에 사라진다 ·
##       과녁 카드는 누구를 겨눠도 지금 던지는 사람의 판에 · 휠/Q 로 카드와 다트를 바꿔 든다 · 차례 바꾸기/타이머 감소/재도전/카드 던지기의 대상 ·
##       손님이 보낸 엉뚱한 대상은 거절.
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const Rules = preload("res://game/card_round/rules/round_rules.gd")
const ScreenEffects = preload("res://game/match/card_screen_effects.gd")

var main: Node
var game: GameView
var controller: MatchController
var cards: RefCounted
var hud: CanvasLayer
var state: MatchState
var me: MatchPlayer


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _start()
	await _aim_picks_nearest()
	await _left_right_click()
	await _dart_or_card()
	await _waiting_target()
	_at_once()
	await _board_cards()
	await _special_targets()
	await _thrown_card_pushes()
	main.queue_free()
	await process_frame
	print("PASS: card aim — nearest person glows, left = aimed, right = me, not-on-self stays in hand, waiting cards start on their turn and reset, board cards hit the thrower, Q/wheel swap, swap·timer·retry targets, thrown card pushes")
	quit()


## 몸을 화면 가운데 근처에 세우고 고르는 계산만 본다(봇이 자리로 걸어가지 않게 경기 화면 진행을 멈춘다).
func _aim_picks_nearest() -> void:
	game.set_process(false)
	game.set_physics_process(false)
	var bots: Array[PlayerView] = []
	for player in state.players:
		if player != me: bots.append(game.actors[player.peer_id])
	for bot in bots:
		bot.seated = false
		bot.position = Vector3(0, 0, 30)
	var camera: Camera3D = game.camera
	camera.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.6, -4.0))
	bots[0].position = Vector3(0.45, 0, -8.5)
	bots[1].position = Vector3(1.6, 0, -8.5)
	await physics_frame
	var aim = hud._aim
	var wind: int = Catalog.type_of("wind")
	aim.target = 0
	assert(aim._pick(wind) == bots[0].identity.peer_id, "조준점 근처에 대기만 해도 가까운 사람이 잡힌다: %d" % aim._pick(wind))
	# 붙잡은 사람은 조금 더 멀어져도 그대로, 크게 벗어나면 놓친다.
	bots[0].position.x = 6.0
	bots[1].position.x = 7.0
	assert(aim._pick(wind) == 0, "크게 벗어나면 아무도 안 잡힌다")
	aim.refresh(Catalog.type_of("wind"), 0.1)
	assert(aim.target == 0 and aim._outlined.is_empty(), "아무도 안 잡히면 윤곽선도 없다")
	bots[0].position.x = 0.0
	aim.refresh(Catalog.type_of("wind"), 0.1)
	assert(aim.target == bots[0].identity.peer_id and not aim._outlined.is_empty() and aim._outlined[0].material_overlay != null, "잡은 사람 몸에 윤곽선")
	# 태클은 4.5m 안에서만 빛난다.
	(game.actors[1] as PlayerView).position = Vector3(0, 0, -1.0)
	(game.actors[1] as PlayerView).seated = false
	await physics_frame
	assert(aim._pick(Catalog.type_of("tackle")) == 0, "닿지 않는 태클은 빛나지 않는다")
	aim.refresh(Catalog.type_of("wind"), 0.1)
	var mesh: MeshInstance3D = aim._outlined[0]
	aim.refresh(Catalog.type_of("number_shuffle"), 0.1)
	assert(aim.target == 0 and mesh.material_overlay == null and aim._board, "과녁 카드를 들면 사람 대신 과녁이 빛난다")
	aim.refresh(-1, 0.1)
	assert(not aim._board, "카드를 내리면 빛이 꺼진다")
	game.set_process(true)
	game.set_physics_process(true)


func _left_right_click() -> void:
	var other: int = _waiting(0)
	# 아무도 안 겨누고 좌클릭 = 안 쓰인다.
	await _lift("wind", true)
	var hand: int = me.hand.size()
	_click(0, false)
	assert(me.hand.size() == hand and me.pending_card == Catalog.type_of("wind"), "안 겨누면 카드는 손에 남는다")
	# 좌클릭 = 겨눈 사람에게만, 우클릭 = 나에게.
	for right: bool in [false, true]:
		cards.developer_clear_effects()
		await _lift("big_head", true)
		_click(other, right)
		for player in state.players:
			var hit: bool = float(player.card_effects.get("head_scale", 1.0)) > 1.0
			assert(hit == (player.peer_id == (1 if right else other)), "왕머리 %s클릭: %s" % ["우" if right else "좌", player.display_name])
	assert(me.pending_card < 0, "내 차례에 쓰면 바로 다트를 든다")
	# 빠르게 두 번 누르면 둘째 클릭은 삼킨다: 카드도 더 안 쓰이고, 다트도 잠깐 뒤에야 당길 수 있다.
	await process_frame
	assert(game.card_lock > 0.0 and not game.throw_input.enabled, "쓴 직후에는 좌클릭이 다트로 나가지 않는다")
	hud._browse_card(me, 1)
	hand = me.hand.size()
	hud._aim.target = other
	assert(hud.click_card(false) and me.hand.size() == hand, "쓴 직후 이어진 클릭은 삼킨다")
	await create_timer(GameView.CARD_LOCK_SECONDS + 0.1).timeout
	assert(game.card_lock <= 0.0, "잠금은 잠깐뿐이다")
	# 남의 차례에는 다음 카드를 계속 든다.
	await _lift("wind", true)
	hand = me.hand.size()
	state.turn_index = state.players.find(state.find_player(other))
	_click(_waiting(1), false)
	assert(me.hand.size() == hand - 1 and me.pending_card >= 0, "남의 차례에 쓰면 다음 카드를 든다")
	state.turn_index = state.players.find(me)
	# 나에게 못 쓰는 7장은 우클릭해도 안 쓰인다.
	for id: String in Catalog.NOT_ON_SELF_EFFECTS:
		await _lift(id, true)
		hand = me.hand.size()
		hud._hint_toast.text = ""
		_click(other, true)
		assert(me.hand.size() == hand and hud._hint_toast.text == "자신에게 사용할 수 없는 카드입니다", "%s 는 나에게 못 쓴다: %s" % [id, hud._hint_toast.text])
		# 화면을 건너뛰고 방장에게 바로 보내도 막힌다.
		controller.request_card("use", 1)
		assert(me.hand.size() == hand, "%s: 방장도 막는다" % id)
	# 없는 사람 · 0 은 방장이 거절한다.
	await _lift("wind", true)
	hand = me.hand.size()
	for bad: int in [0, 987654]:
		controller.request_card("use", bad)
		assert(me.hand.size() == hand, "엉뚱한 대상(%d)은 거절" % bad)
	cards.developer_clear_effects()


## 휠 · Q: 다트를 들고 있으면 바로 카드를 들고, Q 는 카드 ↔ 다트. 다트를 당기는 동안은 잠긴다.
func _dart_or_card() -> void:
	await _lift("wind", true)
	hud._last_slot = 2
	hud._toggle_card(me)
	assert(me.pending_card < 0, "Q = 카드를 내린다")
	hud._last_slot = 2
	hud._toggle_card(me)
	assert(me.pending_slot == 2, "다시 Q = 마지막에 든 카드: %d" % me.pending_slot)
	hud._browse_card(me, 1)
	assert(me.pending_slot == 3, "휠 = 옆 카드")
	hud._toggle_card(me)
	hud._browse_card(me, 1)
	assert(me.pending_card >= 0, "다트를 들고 휠 = 바로 카드를 든다")
	# 내 차례가 새로 열리면 다트를 든다.
	cards.begin_dart_turn()
	assert(me.pending_card < 0, "내 차례가 오면 카드를 내리고 다트를 든다")


func _waiting_target() -> void:
	var other: int = _waiting(0)
	var seat: int = cards.peers.find(other)
	await _lift("wind", true)
	_click(other, false)
	assert(is_zero_approx(float(cards.modifiers(other).push)), "기다리는 사람에게는 아직 안 켜진다")
	var icons: Array = state.find_player(other).card_effects.effect_icons
	assert(icons.size() == 1 and int(icons[0].card) == Catalog.type_of("wind"), "붙은 카드는 아이콘으로 보인다")
	assert(hud.start_note(state, Catalog.type_of("wind"), other, 1).ends_with("차례에 시작"), "언제 켜지는지 알려 준다")
	assert(hud.start_note(state, Catalog.type_of("wind"), 1, 1) == "지금 바로 시작")
	state.turn_index = state.players.find(state.find_player(other))
	assert("이미 던졌어요" in hud.start_note(state, Catalog.type_of("wind"), 1, 1), "이미 던진 사람이면 효과가 없다고 알려 준다")
	cards.begin_dart_turn()
	assert(not is_zero_approx(float(cards.modifiers(other).push)), "그 사람 차례에 켜진다")
	# 새 라운드에는 모두 사라진다.
	cards.rules.seats[seat].extra_turn = true
	cards.actions.timer_cuts.append(other)
	cards.begin_round()
	assert((state.find_player(other).card_effects.effect_icons as Array).is_empty() and not cards.rules.seats[seat].extra_turn and cards.actions.timer_cuts.is_empty(), "새 라운드에 초기화")


## [2026-12-31 사용자 결정] 화면 · 조작 방해 카드 11장(정전은 2027-01-02부터)은 기다리는 사람 · 이미 던진 사람에게도 바로 켜진다.
func _at_once() -> void:
	var clean: Dictionary = {}
	var other: int = _waiting(0)
	var target: MatchPlayer = state.find_player(other)
	var seat: int = cards.peers.find(other)
	var source: int = cards.peers.find(1)
	assert(Catalog.AT_ONCE_EFFECTS.size() == 11)
	for id: String in Catalog.AT_ONCE_EFFECTS:
		var type: int = Catalog.type_of(id)
		assert(type >= 0 and Catalog.starts_at_once(type), "목록의 이름이 카드에 있다: " + id)
		for thrown: bool in [false, true]:
			cards.developer_clear_effects()
			# 순서: 나 → other. thrown 이면 other 가 먼저 던지고 지금은 내 차례다.
			state.players.sort_custom(func(a: MatchPlayer, _b: MatchPlayer) -> bool: return a == (target if thrown else me))
			cards.reorder()
			state.turn_index = state.players.find(me)
			cards.begin_dart_turn()
			clean = cards.rules.dart_modifiers(seat)
			assert(hud.start_note(state, type, other, 1) == "지금 바로 시작", id)
			assert(cards.developer_play(1, type, other).is_empty(), "쓸 수 있다: " + id)
			assert(cards.rules.dart_modifiers(seat) != clean, "바로 켜진다: %s 이미 던짐=%s" % [id, thrown])
			assert(cards.rules.dart_modifiers(source) == clean, "쓴 사람에게는 안 걸린다: " + id)
			if id == "blackout":
				# 받은 사람 화면만 바로 어둡고, 던지는 나는 그대로다. 받은 사람이 던질 때는 모두 어둡다.
				assert(ScreenEffects.in_dark(target.card_effects, state.active_player()), "정전은 받은 사람 화면에서 바로 켜진다")
				assert(not ScreenEffects.in_dark(me.card_effects, state.active_player()), "기다리는 사람의 정전은 던지는 사람 화면을 끄지 않는다")
				assert(ScreenEffects.in_dark(me.card_effects, target), "받은 사람이 던질 때는 모두 어둡다")
			cards.end_dart_turn()
			assert(cards.rules.dart_modifiers(seat) != clean, "남의 차례가 끝나도 이어진다: " + id)
			if thrown:
				cards.end_round()
			else:
				# 차례 바꾸기로 차례가 미뤄져도 끊기지 않는다.
				state.turn_index = state.players.find(target)
				cards.begin_dart_turn()
				cards.rules.pause_turn(seat)
				assert(cards.rules.dart_modifiers(seat) != clean, "내 차례에도 걸려 있다: " + id)
				cards.end_dart_turn()
			assert(cards.rules.dart_modifiers(seat) == clean, "차례 끝 · 라운드 끝에 풀린다: %s 이미 던짐=%s" % [id, thrown])
	cards.developer_clear_effects()
	state.players.sort_custom(func(a: MatchPlayer, b: MatchPlayer) -> bool: return a.seat < b.seat)
	cards.reorder()


func _board_cards() -> void:
	var other: int = _waiting(0)
	var thrower: int = _waiting(1)
	for right: bool in [false, true]:
		await _lift("number_shuffle", true)
		state.turn_index = state.players.find(state.find_player(thrower))
		cards.begin_dart_turn()
		cards.rules.lift(cards.peers.find(1), 0, 0.0)
		cards._sync()
		_click(other, right)
		assert(state.find_player(thrower).layout.numbers != BoardLayout.DEFAULT_NUMBERS, "과녁 카드는 어느 쪽 클릭이든 지금 던지는 사람 판에")
		assert(state.find_player(other).layout.numbers == BoardLayout.DEFAULT_NUMBERS and me.layout.numbers == BoardLayout.DEFAULT_NUMBERS)
		cards.developer_clear_effects()


func _special_targets() -> void:
	# 타이머 감소를 기다리는 사람에게 → 그 사람 차례가 짧게 열린다.
	var other: int = _waiting(0)
	var last: int = _waiting(1)
	await _lift("timer_cut", true)
	_click(other, false)
	assert(cards.actions.timer_cuts == [other], "미리 붙은 타이머 감소: %s" % [cards.actions.timer_cuts])
	state.turn_index = state.players.find(state.find_player(other))
	controller._begin_turn()
	var seconds: float = controller._turn_end - controller._throw_open_at
	assert(is_equal_approx(seconds, maxf(3.0, controller.config.turn_seconds * 0.5)) and cards.actions.timer_cuts.is_empty(), "그 사람 차례 시간이 절반: %.1f" % seconds)
	# 재도전을 남에게 → 그 사람이 한 차례 더.
	await _lift("retry", true)
	_click(other, false)
	assert(cards.rules.seats[cards.peers.find(other)].extra_turn and not cards.rules.seats[cards.peers.find(1)].extra_turn, "재도전은 받은 사람에게")
	assert(bool(me.card_effects.retry_used), "경기당 한 번은 쓴 사람이 센다")
	# 점프: 겨눈 사람.
	await _lift("skip_turn", true)
	_click(last, false)
	assert(cards.actions.skips == [last], "점프는 겨눈 사람을 건너뛴다")
	cards.actions.skips.clear()
	# 차례 바꾸기: 지금 던지는 내가 맨 뒤 사람과.
	await _lift("swap_turn", true)
	var order: int = state.players.find(state.find_player(last))
	_click(last, false)
	assert(state.active_player().peer_id == last and state.players.find(me) == order, "겨눈 사람과 차례를 바꾼다")
	# 둘 다 기다리는 중이면 순서만 바뀌고 지금 차례는 그대로다.
	await _lift("swap_turn", true)
	state.turn_index = 0
	var thrower: int = state.active_player().peer_id
	if thrower == 1: # 내가 맨 앞이면 뒤로 보내 둔다.
		state.players.push_back(state.players.pop_front())
		cards.reorder()
		thrower = state.active_player().peer_id
	var mine: int = state.players.find(me)
	var swap_index: int = 1 if mine != 1 else 2
	var partner: int = state.players[swap_index].peer_id
	var turn: int = state.turn_id
	_click(partner, false)
	assert(state.active_player().peer_id == thrower and state.turn_id == turn and state.players.find(me) == swap_index, "기다리는 사람끼리는 순서만 바뀐다")
	cards.developer_clear_effects()


## 카드 던지기: 바로 날아가고 맞은 사람이 살짝 밀려난다(기절 없음). 앉아 있던 사람은 일어난다.
func _thrown_card_pushes() -> void:
	var other: int = _waiting(0)
	var mine := game.actors[1] as PlayerView
	var victim := game.actors[other] as PlayerView
	await _lift("card_throw", true)
	mine.seated = false
	mine.position = Vector3(0, 0, -4.2)
	victim.seated = false
	victim.position = Vector3(0, 0, -7.0)
	await physics_frame
	victim.position = Vector3(0, 0, -7.0)
	victim.seated = false
	assert(game.card_world.can_hit(mine, victim, "card_throw"), "사이에 벽이 없으면 닿는다")
	var hand: int = me.hand.size()
	_click(other, false)
	assert(me.hand.size() == hand - 1, "바로 던진다")
	var strongest: float = 0.0
	for frame in range(60):
		await process_frame
		if victim.knockback.length() > strongest: strongest = victim.knockback.length()
	assert(strongest > 1.0 and strongest < 5.0, "맞은 사람이 살짝 밀려난다: %.2f" % strongest)
	assert(state.feed.any(func(line) -> bool: return "카드 명중" in str(line)), "킬로그에 명중: %s" % [state.feed.slice(-3)])
	assert(not game._frozen(other), "기절하지 않는다")


## aimed 를 겨눈 채 클릭한 것과 같은 길(LoungeHud.click_card).
func _click(aimed: int, right: bool) -> void:
	hud._aim.target = aimed
	game.card_lock = 0.0
	hud.click_card(right)


## 나 말고 index 번째 사람.
func _waiting(index: int) -> int:
	var ids: Array[int] = []
	for player in state.players:
		if player.peer_id != 1: ids.append(player.peer_id)
	return ids[index]


## 내 손패를 첫 칸 = id, 둘째 칸 = 빈 칸, 나머지 = 바람으로 맞추고 첫 칸을 든다. mine = 내 차례로 둔다.
func _lift(id: String, mine: bool) -> void:
	var seat: int = cards.peers.find(1)
	if mine: state.turn_index = state.players.find(me)
	cards.rules.turn_position = cards.rules.order.find(cards.peers.find(state.active_player().peer_id))
	cards.rules.lower(seat)
	cards.rules.seats[seat].retry_used = false
	for slot in range(CardHandRules.HAND_LIMIT):
		cards.rules.seats[seat].slots[slot] = null if slot == 1 else cards.rules.new_card(Catalog.type_of(id if slot == 0 else "wind"))
	cards.rules.lift(seat, 0, 0.0)
	state.phase = MatchState.Phase.AIMING
	cards._sync()
	controller._publish()
	await process_frame
	await process_frame
	assert(me.pending_card == Catalog.type_of(id), "%s 를 들지 못했다" % id)


func _start() -> void:
	main = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	var options := RoomSettings.new()
	options.social_lobby = true
	options.solo = true
	options.bot_count = 3
	options.special_cards = true
	options.rounds = 9
	main.session.host_room("테스터", 17932, options)
	var until: float = Time.get_ticks_msec() / 1000.0 + 10.0
	while Time.get_ticks_msec() / 1000.0 < until and main._game == null:
		await process_frame
	game = main._game
	game.force_seat(1)
	await create_timer(0.3).timeout
	main.session.set_ready(true)
	until = Time.get_ticks_msec() / 1000.0 + 10.0
	while Time.get_ticks_msec() / 1000.0 < until and game.controller.state.phase != MatchState.Phase.AIMING:
		await process_frame
	controller = game.controller
	state = controller.state
	cards = controller.cards
	hud = game.lounge_hud
	me = state.find_player(1)
	assert(state.phase == MatchState.Phase.AIMING, "조준 단계까지 가지 못했다")
	# 자동 진행(봇 카드 · 시간 초과)이 시험 손패를 바꾸지 않게 한다.
	controller.set_process(false)
