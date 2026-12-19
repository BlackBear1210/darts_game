extends SceneTree
## 손패 묶기(2026-12-19): 나눠 줄 때 · 다시 채울 때 · 손패 섞기 · 소매치기 뒤에 같은 계열끼리 나란히 놓인다.
## 덱에서 날아오는 연출은 새로 받은 칸만(중간에 끼어든 칸 포함) 숨긴다.
##   godot --headless --path . --script res://tests/test_hand_sort.gd
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const Rules = preload("res://game/card_round/rules/round_rules.gd")
const DeckShow = preload("res://game/table/deck_show.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 새 카드 칸 찾기: 가운데 · 앞 · 같은 카드 한 장 더.
	assert(DeckShow.new_slots([2, 5, 9], [1, 2, 4, 5, 9]) == [0, 2])
	assert(DeckShow.new_slots([3, 3], [3, 3]) == [])
	assert(DeckShow.new_slots([3], [3, 3]) == [1])
	# 소매치기 · 손패 섞기: 꺼내 든 카드는 같은 카드를 계속 든다.
	var rules := Rules.new(["가", "나"], [false, false])
	rules.order = [0, 1]
	rules.begin_turn(0)
	for slot in range(4):
		rules.seats[0].slots[slot] = rules.new_card(Catalog.type_of(["pickpocket", "random_math", "wind", "cover"][slot]))
		rules.seats[1].slots[slot] = rules.new_card(Catalog.type_of(["cover", "half", "drowsy", "wind"][slot]))
	rules.lift(0, 2, 0.0)
	assert(rules.steal_card(1, 0) != null)
	_expect_grouped(_types(rules, 0), "소매치기")
	assert(rules.seats[0].pending.type == Catalog.type_of("wind"), "든 카드는 그대로")
	rules.lower(0)
	rules.seats[1].slots[6] = rules.new_card(Catalog.type_of("hand_shuffle"))
	rules.lift(1, 6, 0.0)
	assert(not rules.use(1, 0, 0.0).is_empty(), "손패 섞기를 쓴다")
	for seat in range(2): _expect_grouped(_types(rules, seat), "손패 섞기")
	# 실제 경기: 첫 나눠 주기와, 카드를 쓴 뒤 다음 라운드 채우기.
	var main: Node = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	var options := RoomSettings.new()
	options.social_lobby = true
	options.solo = true
	options.bot_count = 3
	options.special_cards = true
	options.rounds = 9
	main.session.host_room("테스터", 17934, options)
	await create_timer(0.8).timeout
	main._game.force_seat(1)
	await create_timer(0.3).timeout
	main.session.set_ready(true)
	var until: float = Time.get_ticks_msec() / 1000.0 + 12.0
	while Time.get_ticks_msec() / 1000.0 < until and main._game.controller.state.phase != MatchState.Phase.CARDS:
		await process_frame
	var controller: MatchController = main._game.controller
	controller.set_process(false)
	for attempt in range(30):
		for player in controller.state.players:
			assert(player.hand.size() == CardHandRules.HAND_LIMIT, "7장까지 채운다")
			_expect_grouped(player.hand, "나눠 주기")
			for drop in range(3): player.hand.remove_at(randi_range(0, player.hand.size() - 1))
		controller._begin_cards()
	main.queue_free()
	await process_frame
	print("PASS: hand sort — deal, refill, steal and shuffle keep families together; deck show hides exactly the new slots")
	quit()


func _types(rules, seat: int) -> Array[int]:
	var types: Array[int] = []
	for card in rules.seats[seat].slots:
		if card != null: types.append(card.type)
	return types


func _expect_grouped(hand: Array[int], when: String) -> void:
	for index in range(1, hand.size()):
		assert(not Catalog.hand_before(hand[index], hand[index - 1]), "%s 뒤 계열끼리 묶여야 한다: %s" % [when, hand])
