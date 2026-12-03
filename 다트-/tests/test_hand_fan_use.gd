extends SceneTree
## 카드 한 장을 쓰면 1인칭 손패에서 그 한 장만 빠진다(2026-12-03 사용자 "카드를 쓰면 두 장이 쓰인 것처럼 보인다").
## 손패는 앞에서부터 채운 배열이라 한 장을 쓰면 뒤 카드 번호가 하나씩 준다 → 예전에는 당겨진 칸마다 카드가 사라졌다 새로 튀어나왔다.
const HandFan = preload("res://game/card_round/cards/hand_fan.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 한 장만 빠졌는지 · 어디서 빠졌는지
	assert(GameView._single_removal([5, 6, 7, 8], [5, 7, 8]) == 1)
	assert(GameView._single_removal([5, 6, 7, 8], [5, 6, 7]) == 3)
	assert(GameView._single_removal([5, 6, 7, 8], [6, 7, 8]) == 0)
	assert(GameView._single_removal([5, 6, 7, 8], [5, 8]) == -1, "두 장이 빠지면 한 장 규칙이 아니다")
	assert(GameView._single_removal([5, 6, 7, 8], [5, 9, 8]) == -1, "바뀐 것은 빠진 것이 아니다")
	assert(GameView._single_removal([5, 6, 6, 8], [5, 6, 8]) == 2, "같은 카드가 붙어 있으면 그 묶음의 뒤쪽(GameView 가 꺼내 든 카드로 바꿔 본다)")

	# 손패: 1번 칸을 쓰면 뒤 카드 노드가 그대로 한 칸씩 앞으로 온다(새로 만들지 않는다).
	var fan := HandFan.new()
	root.add_child(fan)
	for slot in range(4):
		fan.set_card(slot, 10 + slot)
	var later: Array = [fan.cards[2], fan.cards[3]]
	fan.lift(1)
	fan.discard(1, Rect2(Vector2(10, 10), Vector2(56, 84)), 0.05)
	fan.close_gap(1)
	assert(fan.cards.size() == 3, "한 장만 빠진다: %d" % fan.cards.size())
	assert(fan.cards[1] == later[0] and fan.cards[2] == later[1], "뒤 카드는 같은 노드가 한 칸씩 당겨진다")
	assert(fan.lifted_slot == -1, "쓴 카드는 더 이상 꺼내 든 카드가 아니다")
	# 꺼내 든 카드보다 앞이 빠지면 꺼내 든 자리도 한 칸 당겨진다.
	fan.lift(2)
	fan.remove_card(0)
	fan.close_gap(0)
	assert(fan.lifted_slot == 1 and fan.cards[1] == later[1])
	fan.queue_free()
	await process_frame
	print("PASS: hand fan use — single removal detection, used card leaves alone, later cards slide (same nodes), lifted slot follows")
	quit()
