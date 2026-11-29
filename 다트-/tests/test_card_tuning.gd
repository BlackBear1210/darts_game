extends SceneTree
## 2026-11-28 카드 정리 피드백으로 바뀐 규칙·연출을 확인한다(창 없이, 경기 장면 없이).
##   반띵: 음수 점수도 반으로 나눈다 · 가로채기는 음수면 안 가져간다
##   차례 제한: 가로채기·반띵·타이머 감소 = 남의 차례에만, 재도전 = 내 차례에만(손패 어둡게·방장 검사 공용)
##   졸림: 한 번은 완전히 감고(1), 한 번은 틈을 남긴다(0.82) — 번갈아
##   딸꾹질: 정박 2~3번 뒤 엇박 한 번, 엇박은 빠른 박·느린 박이 번갈아
##   정전: 과녁만 밝히는 구멍 없이 어둡고, 깜빡일 때만 잠깐 밝다
const Rules = preload("res://game/card_round/rules/round_rules.gd")
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const ScreenDebuff = preload("res://game/card_round/fx/screen_debuff.gd")
const CardScreenEffects = preload("res://game/match/card_screen_effects.gd")

var _failed: bool = false


func _check(ok: bool, reason: String) -> void:
	if not ok:
		_failed = true
		push_error("FAIL: " + reason)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_half_and_steal()
	_turn_rules()
	_hiccup_rhythm()
	_blackout_flicker()
	await _drowsy_depth()
	await _aim_then_use()
	_nullify_rules()
	_same_card_limit()
	await _nullify_in_match()
	await _shuffle_hop()
	await _developer_hold_pull()
	print("FAIL: card tuning" if _failed else "PASS: card tuning — half splits negatives, turn rules, drowsy alternates, hiccup off-beat, blackout without a lit board, nullify this dart turn only (board·instant·whole-table undo), max 2 same cards")
	quit(1 if _failed else 0)


## 자리 0 이 던지고 자리 1 이 카드를 쓴다. 지뢰 하나(−15)로 5점 다트를 −10점으로 만든 뒤 나눈다.
func _half_and_steal() -> void:
	for id: String in ["half", "steal"]:
		var rules := Rules.new(["던지는 사람", "카드 쓴 사람"], [false, false])
		rules.order = [0, 1]
		rules.begin_turn(0)
		rules.seats[1].slots[0] = rules.new_card(Catalog.type_of(id))
		rules.lift(1, 0, 0.0)
		_check(not rules.use(1, 0, 0.0).is_empty(), "%s 를 쓸 수 있어야 한다" % id)
		var result: Dictionary = rules.resolve_dart(0, 5.0, [], null, 1)
		var transfers: Array = result.transfers
		if id == "half":
			_check(is_equal_approx(float(result.points), -5.0), "반띵: −10점이면 던진 사람 −5 (지금 %s)" % result.points)
			_check(transfers.size() == 1 and is_equal_approx(float(transfers[0].points), -5.0), "반띵: 카드 쓴 사람도 −5 (지금 %s)" % [transfers])
			rules.give_points(1, float(transfers[0].points))
			_check(is_equal_approx(rules.seats[1].score, -5.0), "반띵 음수는 카드 쓴 사람 점수에서 깎인다")
		else:
			_check(is_equal_approx(float(result.points), -10.0) and transfers.is_empty(), "가로채기: 음수는 가져가지 않는다")


func _turn_rules() -> void:
	for id: String in ["steal", "half", "timer_cut"]:
		var type: int = Catalog.type_of(id)
		_check(not Catalog.usable_on_turn(type, true) and Catalog.usable_on_turn(type, false), "%s 는 남의 차례에만" % id)
		_check(not Catalog.turn_text(type).is_empty(), "%s 카드 설명에 차례 제한 글" % id)
	var retry: int = Catalog.type_of("retry")
	_check(Catalog.usable_on_turn(retry, true) and not Catalog.usable_on_turn(retry, false), "재도전은 내 차례에만")
	_check(Catalog.usable_on_turn(Catalog.type_of("wind"), true) and Catalog.usable_on_turn(Catalog.type_of("wind"), false), "바람은 아무 차례나")
	# '나에게' 카드 안내는 "지금 던지는 사람"이어야 한다(예전 "대상: 나").
	_check("지금 던지는 사람" in Catalog.target_text(Catalog.type_of("random_math")), "나에게 카드 대상 = 지금 던지는 사람")
	_check("나도" in Catalog.target_text(Catalog.type_of("big_head")), "왕머리는 나도 고를 수 있다고 적는다")


func _hiccup_rhythm() -> void:
	var screen := CardScreenEffects.new()
	var gaps: Array[float] = []
	for index in range(16): gaps.append(screen.hiccup_gap())
	screen.free()
	var offbeats: Array[float] = []
	var steady_run: int = 0
	for gap in gaps:
		if is_equal_approx(gap, CardScreenEffects.HICCUP_BEAT):
			steady_run += 1
			continue
		_check(offbeats.is_empty() or steady_run >= CardScreenEffects.HICCUP_STEADY.x, "엇박 사이에는 정박이 %d번 이상: %s" % [CardScreenEffects.HICCUP_STEADY.x, gaps])
		offbeats.append(gap)
		steady_run = 0
	_check(offbeats.size() >= 3, "16박 안에 엇박이 여러 번 온다: %s" % [gaps])
	for index in range(1, offbeats.size()):
		_check((offbeats[index] < CardScreenEffects.HICCUP_BEAT) != (offbeats[index - 1] < CardScreenEffects.HICCUP_BEAT), "빠른 엇박·느린 엇박이 번갈아: %s" % [offbeats])


func _blackout_flicker() -> void:
	var screen := CardScreenEffects.new()
	_check(not "hole" in CardScreenEffects.BLACKOUT_SHADER, "정전 덮개에 과녁만 밝히는 구멍이 없다")
	var dark: int = 0
	var lit: int = 0
	var time: float = 100.0
	screen._blackout_darkness(time, false)
	for step in range(600):
		time += 1.0 / 60.0
		var value: float = screen._blackout_darkness(time, true)
		if is_equal_approx(value, CardScreenEffects.BLACKOUT_DARK): dark += 1
		elif is_equal_approx(value, CardScreenEffects.BLACKOUT_LIT): lit += 1
	screen.free()
	_check(lit > 0, "10초 동안 한 번은 깜빡여 잠깐 밝아진다")
	_check(dark > lit * 3, "대부분은 깜깜하다(어둠 %d · 밝음 %d)" % [dark, lit])


## 화면 덮개를 실제로 붙여 두 주기를 돌린다. 짝수 번째는 완전히 감고 홀수 번째는 틈을 남긴다.
func _drowsy_depth() -> void:
	var debuff := ScreenDebuff.new()
	root.add_child(debuff)
	await process_frame
	debuff.drowsy = true
	var deepest := [0.0, 0.0]
	var time: float = 0.0
	var step: float = 1.0 / 60.0
	while time < ScreenDebuff.DROWSY_CYCLE * 2.0:
		debuff._process(step)
		time += step
		var cycle: int = int(floor(debuff._time / ScreenDebuff.DROWSY_CYCLE)) % 2
		deepest[cycle] = maxf(deepest[cycle], debuff.eyelid)
	debuff.queue_free()
	_check(deepest[0] > 0.99, "첫 졸림은 완전히 감는다(%.2f)" % deepest[0])
	_check(absf(deepest[1] - ScreenDebuff.DROWSY_PARTIAL) < 0.03, "둘째 졸림은 틈을 남긴다(%.2f)" % deepest[1])


## 구역 카드: 과녁 칸을 조준한 채 F → 그 칸 값을 보내고, 상태로 돌아오면 바로 쓴다(보내기만 되풀이하지 않는다).
## 창 없는 실행이라 조준점 → 칸 계산(마우스 잡힘 필요)은 건너뛰고 조준한 칸만 직접 넣는다.
func _aim_then_use() -> void:
	var main: Node = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	var options := RoomSettings.new()
	options.social_lobby = true
	options.solo = true
	options.bot_count = 1
	options.special_cards = true
	options.rounds = 9
	main.session.host_room("테스터", 17951, options)
	var until: float = Time.get_ticks_msec() / 1000.0 + 10.0
	while Time.get_ticks_msec() / 1000.0 < until and main._game == null:
		await process_frame
	var game: GameView = main._game
	game.force_seat(1)
	await create_timer(0.3).timeout
	main.session.set_ready(true)
	until = Time.get_ticks_msec() / 1000.0 + 10.0
	while Time.get_ticks_msec() / 1000.0 < until and game.controller.state.phase != MatchState.Phase.AIMING:
		await process_frame
	var controller: MatchController = game.controller
	_check(controller.state.phase == MatchState.Phase.AIMING, "조준 단계까지 가지 못했다")
	controller.set_process(false)
	var cards: RefCounted = controller.cards
	var seat: int = cards.peers.find(1)
	controller.state.turn_index = controller.state.players.find(controller.state.find_player(1))
	cards.begin_dart_turn()
	cards.rules.seats[seat].slots[0] = cards.rules.new_card(Catalog.type_of("sector_block"))
	cards.rules.lift(seat, 0, controller._now())
	cards._sync()
	controller._publish()
	await create_timer(0.2).timeout
	var hud = game.lounge_hud
	var me: MatchPlayer = controller.state.find_player(1)
	var wanted: int = (int(me.card_effects.get("choice", 0)) + 7) % 20
	hud.aim_sector = wanted
	hud.use_lifted_card()
	for frame in range(10):
		await process_frame
	var used: bool = controller.state.find_player(1).pending_card < 0
	var blocked: Array = controller.state.active_player().layout.blocked_sectors
	_check(used, "조준한 칸으로 F 를 누르면 카드가 쓰여야 한다(값 보내기만 되풀이하면 안 된다)")
	_check(blocked.has(wanted), "조준한 칸(%d)이 봉쇄되어야 한다: %s" % [wanted, blocked])
	main.queue_free()
	await process_frame


## 무효(×0) 범위(2026-11-29): 이번 다트 턴에 쓴 카드만 · 손패 섞기·소매치기는 되돌린다 · 무효·재도전은 못 막는다.
func _nullify_rules() -> void:
	var rules := Rules.new(["가", "나"], [false, false])
	rules.order = [0, 1]
	rules.begin_turn(0)
	_use_card(rules, 1, "wind", 0)
	var wind = rules.seats[1].last_effect
	_check(rules.cancellable(wind), "이번 다트 턴에 쓴 바람은 무효로 막을 수 있다")
	rules.end_turn()
	rules.begin_turn(1)
	_check(not rules.cancellable(wind), "지난 다트 턴에 쓴 카드는 무효로 못 막는다")
	# 손패 섞기(판 전체) → 무효 → 섞기 전 손패로
	for seat in range(2):
		for slot in range(3): rules.seats[seat].slots[slot] = rules.new_card(Catalog.type_of(["power_up", "heavy_dart", "cover"][slot] if seat == 0 else ["dizzy", "reverse", "wind"][slot]))
	var before: Array = []
	for seat in range(2): before.append(rules.seats[seat].slots.map(func(card) -> int: return card.type if card != null else -1))
	_use_card(rules, 0, "hand_shuffle", 0)
	_check(rules.cancellable(rules.seats[0].last_effect), "손패 섞기도 이번 다트 턴이면 막을 수 있다")
	_use_card(rules, 1, "times_0", 0)
	var after: Array = []
	for seat in range(2): after.append(rules.seats[seat].slots.map(func(card) -> int: return card.type if card != null else -1))
	_check(after[0] == before[0] and after[1].filter(func(t: int) -> bool: return t != Catalog.type_of("times_0")) == before[1].filter(func(t: int) -> bool: return t != Catalog.type_of("times_0")),
		"무효로 손패 섞기를 되돌리면 섞기 전 손패: %s → %s" % [before, after])
	# 소매치기 → 무효 → 훔친 카드가 돌아온다
	rules.seats[1].slots[6] = null
	_use_card(rules, 0, "pickpocket", 1)
	var theft = rules.seats[0].last_effect
	var stolen = rules.steal_card(1, 0)
	theft.undo = {"card": stolen, "from": 1, "to": 0}
	_check(stolen != null and rules.seats[0].slots.has(stolen), "소매치기로 한 장 훔쳤다")
	_use_card(rules, 1, "times_0", 0)
	_check(stolen != null and rules.seats[1].slots.has(stolen) and not rules.seats[0].slots.has(stolen), "무효로 소매치기를 되돌리면 카드가 돌아간다")
	# 재도전은 무효로 못 막는다
	_use_card(rules, 1, "retry", 1)
	_check(not rules.cancellable(rules.seats[1].last_effect), "재도전은 무효로 못 막는다")


## 같은 카드는 손패에 2장까지(2026-11-29): 소매치기·손패 섞기·나눠 주기.
func _same_card_limit() -> void:
	var rules := Rules.new(["가", "나"], [false, false])
	var wind: int = Catalog.type_of("wind")
	rules.seats[0].slots[0] = rules.new_card(wind)
	rules.seats[0].slots[1] = rules.new_card(wind)
	rules.seats[1].slots[0] = rules.new_card(wind)
	_check(rules.steal_card(1, 0) == null, "이미 바람 2장이면 바람을 훔치지 못한다")
	var settings := RoomSettings.new()
	settings.apply_preset(1)
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for draw in range(300):
		var type: int = settings.draw_card(random, [wind])
		if type == wind:
			_check(false, "제외한 카드(바람)가 나왔다")
			break
	# 섞기: 같은 카드 3장이 한쪽에 몰리지 않는 배치를 찾는다.
	var shuffled := Rules.new(["가", "나"], [false, false])
	for seat in range(2):
		for slot in range(3): shuffled.seats[seat].slots[slot] = shuffled.new_card(wind if slot < 2 else Catalog.type_of("dizzy"))
	shuffled._shuffle_hands()
	_check(shuffled.type_count(0, wind) <= 2 and shuffled.type_count(1, wind) <= 2, "손패 섞기 뒤에도 같은 카드는 2장까지")


## 자리 seat 의 빈 칸에 카드 id 를 넣고 꺼내 들어 target 자리에 쓴다.
func _use_card(rules, seat: int, id: String, target: int) -> void:
	var free: Array[int] = rules.empty_slots(seat)
	var slot: int = free[0] if not free.is_empty() else 0
	rules.seats[seat].slots[slot] = rules.new_card(Catalog.type_of(id))
	rules.lift(seat, slot, 0.0)
	var result: Dictionary = rules.use(seat, target, 0.0)
	_check(not result.is_empty(), "%s 를 쓸 수 있어야 한다" % id)


## 경기 안에서 되돌리기: 과녁 카드 둘 중 앞 카드만 지워도 뒤 카드는 남는다 · 지뢰 · 타이머 · 나눠 주기 2장 제한.
func _nullify_in_match() -> void:
	var main: Node = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	var options := RoomSettings.new()
	options.apply_preset(1)
	options.social_lobby = true
	options.solo = true
	options.bot_count = 2
	options.rounds = 9
	main.session.host_room("테스터", 17952, options)
	var until: float = Time.get_ticks_msec() / 1000.0 + 15.0
	while Time.get_ticks_msec() / 1000.0 < until and main._game == null:
		await process_frame
	var game: GameView = main._game
	game.force_seat(1)
	await create_timer(0.3).timeout
	main.session.set_ready(true)
	until = Time.get_ticks_msec() / 1000.0 + 15.0
	while Time.get_ticks_msec() / 1000.0 < until and game.controller.state.phase != MatchState.Phase.AIMING:
		await process_frame
	var controller: MatchController = game.controller
	_check(controller.state.phase == MatchState.Phase.AIMING, "경기 조준 단계까지 가지 못했다")
	controller.set_process(false)
	var cards: RefCounted = controller.cards
	# 나눠 주기: 같은 카드는 2장까지
	for player in controller.state.players:
		for type: int in player.hand:
			_check(player.hand.count(type) <= CardHandRules.SAME_CARD_LIMIT, "%s 손패에 같은 카드가 3장 이상: %s" % [player.display_name, player.hand])
	controller.state.turn_index = controller.state.players.find(controller.state.find_player(1))
	cards.begin_dart_turn()
	var me: MatchPlayer = controller.state.find_player(1)
	var bot_a: int = controller.state.players[(controller.state.turn_index + 1) % 3].peer_id
	var bot_b: int = controller.state.players[(controller.state.turn_index + 2) % 3].peer_id
	# 봇 A 숫자 섞기 → 봇 B 봉쇄 구역 → 내가 봇 A 의 숫자 섞기를 무효로: 숫자는 원래대로, 봉쇄는 남는다.
	_check(cards.developer_play(bot_a, Catalog.type_of("number_shuffle"), 1).is_empty(), "봇 A 숫자 섞기")
	var numbers_shuffled: Array[int] = me.layout.numbers.duplicate()
	_check(cards.developer_play(bot_b, Catalog.type_of("sector_block"), 1).is_empty(), "봇 B 봉쇄 구역")
	var blocked: Array = me.layout.blocked_sectors.duplicate()
	_check(cards.rules.cancellable(cards.rules.seats[cards.peers.find(bot_a)].last_effect), "과녁 배치 카드도 이번 턴이면 막을 수 있다")
	_check(cards.developer_play(1, Catalog.type_of("times_0"), bot_a).is_empty(), "무효로 숫자 섞기를 막는다")
	_check(me.layout.numbers == BoardLayout.DEFAULT_NUMBERS and numbers_shuffled != BoardLayout.DEFAULT_NUMBERS, "무효로 숫자 섞기를 되돌리면 숫자가 원래 자리로: %s" % [me.layout.numbers])
	_check(me.layout.blocked_sectors == blocked and not blocked.is_empty(), "뒤에 쓴 봉쇄 구역은 그대로 남는다: %s" % [me.layout.blocked_sectors])
	# 지뢰: 무효로 되돌리면 심은 지뢰가 사라진다(무효 카드는 경기에 한 장뿐이라 시험대로 다시 쓴다).
	var mines_before: int = cards.mines.size()
	_check(cards.developer_play(bot_a, Catalog.type_of("mine"), 1).is_empty(), "봇 A 지뢰 심기")
	_check(cards.mines.size() == mines_before + 1, "지뢰가 하나 늘었다")
	_check(cards.developer_play(1, Catalog.type_of("times_0"), bot_a).is_empty(), "무효로 지뢰를 막는다")
	_check(cards.mines.size() == mines_before, "무효로 지뢰 심기를 되돌리면 지뢰가 사라진다")
	# 타이머 감소: 줄인 시간이 돌아온다.
	var left_before: float = controller.time_left()
	_check(cards.developer_play(bot_b, Catalog.type_of("timer_cut"), 1).is_empty(), "봇 B 타이머 감소")
	_check(controller.time_left() < left_before - 1.0, "타이머가 줄었다")
	_check(cards.developer_play(1, Catalog.type_of("times_0"), bot_b).is_empty(), "무효로 타이머 감소를 막는다")
	_check(absf(controller.time_left() - left_before) < 0.5, "무효로 타이머 감소를 되돌리면 시간이 돌아온다(%.1f → %.1f)" % [left_before, controller.time_left()])
	main.queue_free()
	await process_frame


## 숫자 섞기 연출 A(2026-11-29): 자리 바꿈이면 칸마다 원래 칸을 기억해 날아가고, 값이 바뀐 것(점수 랜덤)은 연출하지 않는다.
func _shuffle_hop() -> void:
	var board := (load("res://game/board/board.tscn") as PackedScene).instantiate() as BoardView
	root.add_child(board)
	await process_frame
	var shuffled := BoardLayout.new()
	shuffled.numbers = BoardLayout.DEFAULT_NUMBERS.duplicate()
	shuffled.numbers.reverse()
	board.show_layout(shuffled)
	var hops: Array[int] = board._hop_from
	_check(board._hop_started >= 0.0 and hops.size() == 20, "숫자 섞기면 날아가는 연출이 시작된다")
	var mapped: bool = true
	for sector in range(20):
		if BoardLayout.DEFAULT_NUMBERS[hops[sector]] != shuffled.numbers[sector]: mapped = false
	_check(mapped, "칸마다 그 숫자가 원래 있던 칸에서 출발한다: %s" % [hops])
	var rolled := BoardLayout.new()
	rolled.numbers.assign([7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7])
	board.show_layout(rolled)
	_check(board._hop_from.is_empty(), "값이 바뀐 배치(점수 랜덤)는 날아가는 연출을 하지 않는다")
	board.queue_free()
	await process_frame


## 개발자 모드(2026-11-29 사용자 요청): 끌어당기기처럼 직접 겨누는 카드는 바로 쓰지 않고 손에 들려 준다 →
## 서 있는 사람을 조준하고 F(use_lifted_card) 를 누르면 그 사람이 끌려온다.
func _developer_hold_pull() -> void:
	var main: Node = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	var options := RoomSettings.new()
	options.apply_preset(1)
	options.social_lobby = true
	options.solo = true
	options.bot_count = 1
	options.rounds = 9
	main.session.host_room("테스터", 17953, options)
	var until: float = Time.get_ticks_msec() / 1000.0 + 15.0
	while Time.get_ticks_msec() / 1000.0 < until and main._game == null:
		await process_frame
	var game: GameView = main._game
	game.developer_enabled = true
	game.force_seat(1)
	await create_timer(0.3).timeout
	main.session.set_ready(true)
	until = Time.get_ticks_msec() / 1000.0 + 15.0
	while Time.get_ticks_msec() / 1000.0 < until and game.controller.state.phase != MatchState.Phase.AIMING:
		await process_frame
	var controller: MatchController = game.controller
	controller.developer_enabled = true
	controller.set_process(false)
	controller.state.turn_index = controller.state.players.find(controller.state.find_player(1))
	controller.cards.begin_dart_turn()
	var pull: int = Catalog.type_of("pull")
	_check(controller.developer_hold_card(1, pull).is_empty(), "개발자 모드에서 끌어당기기를 손에 들 수 있다")
	var me: MatchPlayer = controller.state.find_player(1)
	_check(me.pending_card == pull, "끌어당기기는 바로 쓰지 않고 꺼내 든 상태여야 한다")
	# 봇 하나를 레인에 세우고 그쪽을 조준한다.
	var bot_id: int = controller.state.players[1 - controller.state.players.find(me)].peer_id
	var bot := game.actors[bot_id] as PlayerView
	var mine := game.actors[1] as PlayerView
	mine.seated = false
	mine.update_posture()
	mine.position = Vector3(0, 0, -4.2)
	bot.seated = false
	bot.update_posture()
	for frame in range(3): await process_frame
	# 봇은 차례가 아니면 자리로 걸어가므로 세운 직후에 쓴다. 물리 상태가 새 자리를 반영하도록 물리 프레임 하나만 기다린다.
	# 몸 방향은 실제 게임에서 마우스 조작(yaw·pitch)이 정하는 값이라 여기서는 캐릭터에 직접 넣는다.
	bot.position = Vector3(0, 0, -8.6)
	await physics_frame
	# 봇 AI 가 그사이 자리에 앉혔을 수 있다(앉은 사람은 끌려오지 않는다) → 다시 세운다.
	bot.seated = false
	bot.update_posture()
	bot.position = Vector3(0, 0, -8.6)
	var to: Vector3 = bot.global_position + Vector3.UP * 1.0 - mine.eye_position()
	mine.rotation.y = atan2(-to.x, -to.z)
	mine.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	var before: float = bot.global_position.distance_to(mine.global_position)
	game.lounge_hud.use_lifted_card()
	await create_timer(1.6).timeout
	var after: float = bot.global_position.distance_to(mine.global_position)
	var pulled: bool = controller.state.feed.any(func(line) -> bool: return "끌어당김" in str(line))
	_check(me.pending_card < 0, "F 를 누르면 끌어당기기를 쓴다")
	_check(pulled, "조준한 봇에게 걸려 끌어당겼다는 기록이 있어야 한다: %s" % [controller.state.feed.slice(-3)])
	_check(after < before - 1.0, "봇이 내 쪽으로 끌려왔다(%.1fm → %.1fm)" % [before, after])
	main.queue_free()
	await process_frame
