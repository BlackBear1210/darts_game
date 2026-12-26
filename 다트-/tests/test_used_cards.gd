extends SceneTree
## 카드를 쓴 기록과 경기 HUD(2026-12-03 HUD 시안 적용).
##   방장 기록  MatchCards._used_cards — 쓴 순서·상태(걸려 있음·끝남·무효), 투척자 벌칙은 빼고, 라운드가 바뀌면 비운다.
##              MatchCards._effect_icons — 대상 기준으로 걸린 효과(카드 · 건 사람 자리 · 타이밍).
##   화면       ui/effect_icons.gd — 오른쪽 위, 나에게 걸린 효과 아이콘(고리 = 남은 다트·차례), ui/card_alert.gd — 누가 누구에게 썼는지
##              한 더미로 떠 있다가 나에게 온 것은 효과 칸으로 접혀 들어가고, 그동안 그 아이콘은 숨는다. 킬로그에는 그냥 카드를 쓴 줄이 뜨지 않는다.
##   연산 카드  효과 아이콘 이름 칸 = 정해진 값, 카드가 바꾼 한 발은 과녁 아래 계산 줄(ui/dart_formula.gd).
##   godot --headless --path . --script res://tests/test_used_cards.gd
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const MatchCards = preload("res://game/match/match_cards.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const EffectIcons = preload("res://ui/effect_icons.gd")
const CardAlert = preload("res://ui/card_alert.gd")
const DartFormula = preload("res://ui/dart_formula.gd")

var main: Node
var game: GameView
var controller: MatchController
var cards: RefCounted
var hud: CanvasLayer


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, message: String) -> void:
	if not value:
		printerr("FAIL: ", message)
		quit(1)
		assert(value, message)


func _run() -> void:
	Preferences.reduced_motion = false
	await _start(3, 17941)
	var me: int = controller.local_peer_id
	var bots: Array[int] = []
	for player in controller.state.players:
		if player.peer_id != me: bots.append(player.peer_id)
	var power: int = Catalog.type_of("power_up")
	var wind: int = Catalog.type_of("wind")
	var nullify: int = Catalog.type_of("times_0")
	var icons: EffectIcons = hud._effect_icons
	var alert: CardAlert = hud._alert
	# 조준 집중(좌클릭 충전): 오른쪽 카드 알림도 다른 HUD 처럼 옅어진다(2026-12-03).
	hud._focus = 1.0
	hud._update_focus()
	check(is_equal_approx(alert.modulate.a, hud.FOCUS_ALPHA) and is_equal_approx(icons.modulate.a, hud.FOCUS_ALPHA), "충전 중 카드 알림·효과 아이콘이 옅어진다: %.2f" % alert.modulate.a)
	hud._focus = 0.0
	hud._update_focus()

	# 내 차례에 투척 힘 증가(이번 차례)를 쓴다 → 내 기록 한 장, 나에게 걸린 효과 아이콘 하나(고리 = 남은 다트 / 3, 금색).
	_play(me, power, me)
	await _frames()
	_expect(me, [Vector2i(power, MatchCards.UsedCard.LIVE)])
	var mine: Array = controller.state.find_player(me).card_effects.get("effect_icons", [])
	check(mine.size() == 1 and int(mine[0].card) == power and int(mine[0].timing) == Catalog.Timing.TURN, "나에게 걸린 효과 아이콘: %s" % [mine])
	check(int(mine[0].from) == controller.state.find_player(me).seat, "건 사람 = 나(자리 번호)")
	check(icons.visible and icons._mine.size() == 1, "효과 칸에는 나에게 걸린 것만")
	check(alert._piles[0].is_empty() and alert._piles[1].size() == 1 and alert._piles[1][0].goal == "나", "내가 쓴 카드는 작은 더미에 '나 → 나'로 뜬다")
	var landing: Rect2 = hud.card_landing()
	var screen: Vector2 = hud.get_viewport().get_visible_rect().size
	check(landing.get_center().x > screen.x * 0.6 and landing.get_center().y < screen.y * 0.3, "연출이 없는 내 카드는 오른쪽 위 효과 칸으로 날아간다: %s" % landing)
	var ring: Vector2i = EffectIcons.rings(Catalog.Timing.TURN, true, controller.state, controller.config.darts_per_turn)
	check(ring == Vector2i(controller.state.darts_left, controller.config.darts_per_turn), "이번 차례 고리 = 남은 다트: %s" % ring)
	controller.state.darts_left = 1
	check(EffectIcons.rings(Catalog.Timing.TURN, true, controller.state, 3) == Vector2i(1, 3), "한 발 남으면 한 칸")
	check(EffectIcons.rings(Catalog.Timing.TURN, false, controller.state, 3) == Vector2i(3, 3), "아직 차례가 아니면 꽉 찬다")
	controller.state.turn_index = 1
	check(EffectIcons.rings(Catalog.Timing.ROUND, true, controller.state, 3) == Vector2i(3, 4), "이번 라운드 고리 = 아직 안 끝난 차례 / 사람 수")
	controller.state.turn_index = controller.state.players.find(controller.state.find_player(me))
	controller.state.darts_left = controller.config.darts_per_turn

	# 상대가 나에게 바람을 쓴다 → 큰 더미에 카드 한 장, 그 아이콘은 알림이 접혀 들어올 때까지 숨는다. 킬로그에는 안 뜬다.
	_play(bots[0], wind, me)
	await _frames()
	_expect(bots[0], [Vector2i(wind, MatchCards.UsedCard.LIVE)])
	check(alert._piles[0].size() == 1 and alert._piles[0][0].goal == "나", "나에게 온 카드는 큰 더미에 뜬다")
	var wind_slot: Rect2 = icons.rect_for(wind, controller.state.find_player(bots[0]).seat)
	check(wind_slot.size != Vector2.ZERO, "바람 아이콘 자리가 효과 칸에 있다")
	var wind_uid: int = -1
	for icon: Dictionary in controller.state.find_player(me).card_effects.effect_icons:
		if int(icon.card) == wind: wind_uid = int(icon.uid)
	check(icons._shown(wind_uid) == 0.0, "알림이 떠 있는 동안 그 아이콘은 숨는다")
	check(not Catalog.helps_target(wind) and Catalog.helps_target(power), "고리 색: 바람 = 나쁨, 투척 힘 증가 = 좋음")
	check(not _feed_has("played") and not _feed_has("dart"), "그냥 카드를 쓴 줄·다트 결과는 킬로그에 뜨지 않는다")
	await create_timer(CardAlert.total_seconds() + EffectIcons.APPEAR_SECONDS + 0.3).timeout
	check(alert.showing() == 0 and alert.get_child_count() == 0, "알림은 접혀 들어간 뒤 사라진다")
	check(icons._shown(wind_uid) == 1.0, "알림이 접혀 들어오면 아이콘이 보인다")

	# 다른 상대가 무효(×0)로 판을 초기화한다 → 기록은 무효, 효과 아이콘은 비고, 판 초기화 줄은 킬로그에 남는다.
	_play(bots[1], nullify, me)
	await _frames()
	_expect(me, [Vector2i(power, MatchCards.UsedCard.NULLIFIED)])
	_expect(bots[0], [Vector2i(wind, MatchCards.UsedCard.NULLIFIED)])
	_expect(bots[1], [Vector2i(nullify, MatchCards.UsedCard.SPENT)])
	check((controller.state.find_player(me).card_effects.effect_icons as Array).is_empty(), "무효 뒤에는 걸린 효과가 없다")
	check(icons._mine.is_empty(), "효과 칸이 빈다")
	check(_feed_has("초기화"), "판 초기화는 다른 곳에 안 보이므로 킬로그에 남는다")

	# 투척자 벌칙(몸 명중)은 카드가 아니다 → 기록에 들어가지 않는다.
	cards.rules.penalize_thrower(cards.peers.find(me))
	cards._sync()
	_expect(me, [Vector2i(power, MatchCards.UsedCard.NULLIFIED)])

	# 연산 카드: 효과 아이콘 이름 칸은 정해진 값(+12 · ×2 …), 그 발이 꽂히면 과녁 아래에 계산 줄(20 ×2 = 40).
	check(DartFormula.steps("20.0 → ×2 → +10 = 50.0점") == PackedStringArray(["20", "×2", "+10", "50"]), "식을 맞힌 점수 · 연산 · 결과로 나눈다")
	check(DartFormula.steps("20.0점").is_empty() and DartFormula.steps("버스트 · 차례 시작 점수로 복귀").is_empty(), "카드가 안 끼어든 발·버스트는 계산 줄이 없다")
	var random_math: int = Catalog.type_of("random_math")
	_play(me, random_math, me)
	await _frames()
	var math_icon: Dictionary = {}
	for icon: Dictionary in controller.state.find_player(me).card_effects.effect_icons:
		if int(icon.card) == random_math: math_icon = icon
	check(not math_icon.is_empty() and str(math_icon.label).left(1) in ["+", "−", "×", "÷"], "랜덤 연산 아이콘 이름은 정해진 값: %s" % [math_icon])
	var result: Dictionary = cards.score(20.0, {})
	controller.state.last_hit = {"request_id": 9001, "peer_id": me, "points": result.points, "reason": str(result.formula) + "점"}
	controller._publish()
	await _frames()
	check(hud._formula.showing() and str(math_icon.label) in str(result.formula), "카드가 바꾼 한 발은 계산 줄이 뜬다: %s" % result.formula)

	# 카드를 꺼내 들면 오른쪽 아래 설명판: 이름 · 한 줄 · 좌클릭 = 겨눈 사람 · 우클릭 = 나(2026-12-25).
	var seat: int = cards.peers.find(me)
	cards.rules.seats[seat].slots[0] = cards.rules.new_card(wind)
	cards.rules.lift(seat, 0, controller._now())
	cards._sync()
	controller._publish()
	await _frames()
	check(hud._card_panel.visible, "카드를 꺼내 들면 설명판이 보인다")
	check(hud._card_name.text == str(Catalog.card(wind).name) and hud._card_line.text == Catalog.short_text(wind), "이름과 한 줄 효과")
	var left: Control = hud._card_target
	var right: Control = hud._card_self
	check(left.text == "겨눈 사람" and left.seat == -1 and not left.ready_now, "아무도 안 겨누면 좌클릭 칸은 흐린 '겨눈 사람'(자리 기호 없음): %s" % left.text)
	check(right.visible and right.text == "나" and right.seat == controller.state.find_player(me).seat and right.ready_now, "우클릭 칸은 나(내 자리 기호)")
	# 사람을 겨누면 좌클릭 칸이 그 사람 이름 · 자리 기호로 바뀐다(조준은 매 프레임 다시 잡히므로 값을 넣고 바로 그린다).
	var aimed: MatchPlayer = controller.state.find_player(bots[0])
	var panel := func(type: int, target: int) -> void:
		var holder: MatchPlayer = controller.state.find_player(me)
		holder.pending_card = type
		hud._aim.target = target
		hud._show_card_panel(holder)
	panel.call(wind, aimed.peer_id)
	check(left.text == aimed.display_name and left.seat == aimed.seat and left.ready_now, "좌클릭 칸 = 겨눈 사람: %s" % left.text)
	game.lights_out = true
	panel.call(wind, aimed.peer_id)
	check(left.text == "누군가" and left.seat == -1, "정전 중에는 누구인지 알려 주지 않는다: %s" % left.text)
	game.lights_out = false
	# 남에게만 쓰는 카드 · 과녁 카드 · 대상 없는 카드는 우클릭 칸이 없다.
	for id: String in ["tackle", "vertical_split", "times_0"]:
		panel.call(Catalog.type_of(id), aimed.peer_id)
		check(not right.visible, "우클릭으로 나에게 못 쓰는 카드에는 우클릭 칸이 없다: %s" % id)
	check(left.text == "모두" and left.seat == -1, "대상 없는 카드는 '모두': %s" % left.text)
	panel.call(Catalog.type_of("vertical_split"), aimed.peer_id)
	check(left.text == "과녁" and left.seat == -1, "과녁 카드는 '과녁'(자리 기호 없음): %s" % left.text)
	panel.call(wind, 0)
	cards.rules.lower(seat)
	cards._sync()
	controller._publish()
	await _frames()
	check(not hud._card_panel.visible, "카드를 내리면 설명판이 사라진다")

	# 새 라운드: 기록이 비고, 줄어든 것을 '새로 쓴 카드'로 착각해 알림을 띄우지 않는다(무효 알림이 남아 있을 수 있어 개수로 본다).
	var showing_before: int = alert.showing()
	cards._bot_plans.clear()
	cards.begin_round()
	controller._publish()
	await _frames()
	for player in controller.state.players:
		_expect(player.peer_id, [])
	check(alert.showing() <= showing_before, "라운드가 바뀌었다고 알림을 띄우면 안 된다")

	# 나에게 여러 장이 이어져도 한 더미다: 한 장씩 올라오고, 네 장까지 겹치며, 다 읽을 시간이 지나면 한꺼번에 접힌다.
	await _alone()
	for index in range(5):
		controller.card_played.emit({"caster": bots[index % 2], "target": me, "type": power})
	await _frames()
	check(alert._piles[0].size() == 1, "한꺼번에 온 카드도 한 장씩 올라온다: %d" % alert._piles[0].size())
	await create_timer(CardAlert.GAP_SECONDS * 4.0 + 0.1).timeout
	check(alert._waiting.is_empty() and alert._lying(0).size() == CardAlert.PILE_MAX, "한 더미에는 네 장까지: %d" % alert._lying(0).size())
	await _alone()

	# 카드를 쓰지 않고 걸린 효과(폭탄이 터진 충격 등)는 더미에 뜨지 않으므로 아이콘이 기다리지 않고 바로 보인다.
	controller.state.find_player(me).card_effects.effect_icons.append({"uid": 9001, "card": wind, "from": controller.state.find_player(bots[1]).seat, "timing": Catalog.Timing.TURN, "label": "바람"})
	await create_timer(EffectIcons.APPEAR_SECONDS + 0.1).timeout
	check(icons._shown(9001) == 1.0, "더미에 없는 효과는 바로 보인다")

	# 정전 중에 내가 맞힌 사람은 누구인지 적지 않는다. 남끼리 주고받은 것은 작은 더미에, 긴 이름은 줄인다.
	game.lights_out = true
	controller.card_played.emit({"caster": me, "target": bots[0], "type": power})
	game.lights_out = false
	aimed.display_name = "아주아주긴이름을쓰는사람"
	controller.card_played.emit({"caster": bots[1], "target": bots[0], "type": power})
	await create_timer(CardAlert.GAP_SECONDS + 0.1).timeout
	var goals: Array = alert._piles[1].map(func(entry: Dictionary) -> String: return entry.goal)
	check(goals == ["누군가", "아주아주긴이름…"], "작은 더미의 받는 사람: %s" % [goals])
	# 경기가 끝나 숨으면 비운다.
	alert.visible = false
	check(alert.showing() == 0, "숨으면 더미가 빈다")
	main.queue_free()
	await process_frame
	print("PASS: used cards — host record (order, live/spent/nullified, no penalty, per round), effect icons (rings, hold), card alert, panel, feed")
	quit()


## peer 가 카드 한 장을 진짜 사용 경로(_use → _after_use)로 쓴다. 봇이 끼어들지 않게 봇 계획을 지운다.
func _play(peer: int, type: int, target: int) -> void:
	cards._bot_plans.clear()
	var problem: String = cards.developer_play(peer, type, target)
	check(problem.is_empty(), "%s 를 쓰지 못했다: %s" % [Catalog.card(type).name, problem])


func _expect(peer: int, wanted: Array[Vector2i]) -> void:
	var got: Array = controller.state.find_player(peer).card_effects.get("used_cards", [])
	check(got == wanted, "%d 의 기록이 %s 이어야 하는데 %s" % [peer, wanted, got])


## 킬로그에 지금 보이는 줄 중 text 가 든 것이 있는가.
func _feed_has(text: String) -> bool:
	for line in hud._feed.get_children():
		if line.has_meta("entry") and not line.is_queued_for_deletion() and text in str(line.get_meta("entry")):
			return true
	return false


## 떠 있는 카드가 다 접힐 때까지 기다린다.
func _alone() -> void:
	while hud._alert.showing() > 0 or not hud._alert._waiting.is_empty():
		await process_frame


func _frames() -> void:
	for i in range(3):
		await process_frame


func _start(bots: int, port: int) -> void:
	main = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	var options := RoomSettings.new()
	options.social_lobby = true
	options.solo = true
	options.bot_count = bots
	options.special_cards = true
	options.rounds = 9
	main.session.host_room("테스터", port, options)
	var until: float = Time.get_ticks_msec() / 1000.0 + 10.0
	while Time.get_ticks_msec() / 1000.0 < until and main._game == null:
		await process_frame
	game = main._game
	check(game != null, "경기 화면이 열리지 않았다")
	game.force_seat(1)
	await create_timer(0.3).timeout
	main.session.set_ready(true)
	until = Time.get_ticks_msec() / 1000.0 + 10.0
	while Time.get_ticks_msec() / 1000.0 < until and game.controller.state.phase != MatchState.Phase.AIMING:
		await process_frame
	controller = game.controller
	cards = controller.cards
	hud = game.lounge_hud
	check(controller.state.phase == MatchState.Phase.AIMING, "조준 단계까지 가지 못했다")
	# 내 차례로 두고, 시작 전에 봇이 쓴 카드는 지운 채 시작한다.
	controller.state.turn_index = controller.state.players.find(controller.state.find_player(controller.local_peer_id))
	cards.begin_round()
	cards.begin_dart_turn()
	cards._bot_plans.clear()
	controller._publish()
	await _frames()
	# 시작 전 봇 카드 알림이 남아 있으면 끝날 때까지 기다린다.
	await create_timer(CardAlert.total_seconds() + 0.2).timeout
