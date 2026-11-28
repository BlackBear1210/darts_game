extends RefCounted
## 카드 라운드 시연의 규칙 계산. 노드·화면·입력과 무관한 순수 계산이라 tests/test_card_round.gd 가 직접 검사한다.
## 실제 경기(MatchController)로 옮길 때는 방장이 이 계산을 돌리고 결과만 스냅샷으로 나눠 주면 된다.
##
## 사용자 확정(2026-10-25·10-28): 손패 7장 = 테이블 7칸과 왼손이 같은 카드. 버리기·바꾸기 없음.
## 라운드가 끝나면 쓴 만큼만 7장까지 다시 받는다(안 썼으면 0장). 쓴 카드는 소멸하고 테이블에 사용 표시가 남는다.
## 시연값(미확정): 대기 시간, 카드 효과 수치, 방해 보상, 승리 조건 수치, 골드, 순서(자리 순).

const CardCatalog = preload("res://game/card_round/rules/card_catalog.gd")

enum WinMode { TARGET_SCORE, ROUND_LIMIT, COUNTDOWN }
enum DrawFrom { TOP, MIDDLE, BOTTOM, RANDOM }
## 효과 상태: 대기(차례·다트를 기다림) / 적용 중 / 끝남 / 무효로 막힘 / 라운드 끝 만료.
enum EffectState { QUEUED, ACTIVE, DONE, NULLIFIED, EXPIRED }

const HAND_SLOTS: int = CardHandRules.HAND_LIMIT
## 방해 성공 보상 카드가 들어가는 테이블 예약 칸 수(펍 자리 매트의 예약 2칸).
const RESERVE_SLOTS: int = 2
const DARTS_PER_TURN: int = 3
## 카드를 꺼내 든 뒤 쓸 수 있을 때까지 기다리는 시간(초).
## 2026-11-21 사용자 요청 "준비 중 대기시간을 없애줘": 0 — 고르거나 바꾸면 바로 쓴다.
## 대신 무효(×0)는 "꺼내 든 카드"뿐 아니라 "방금 써서 아직 걸려 있는 카드"도 막을 수 있다(cancellable).
## 0 이 아닌 값으로 되돌려도 되도록 is_ready·ready_ratio 는 0 나누기를 피한다.
const READY_SECONDS: float = 0.0
const DECK_SIZE: int = 40
const COUNTDOWN_START: int = 500
## 순위별 골드(1~4위)와 방해 성공 1회당 골드. 시연값.
const GOLD_BY_RANK: Array[int] = [100, 60, 40, 20]
const GOLD_PER_DISRUPT: int = 10


class Card:
	var uid: int
	var type: int
	## 방해 성공 보상으로 받은 "이번 라운드 한정" 카드. 라운드가 끝나면 사라진다.
	var temporary: bool = false
	var choice: int = -1


class Effect:
	var uid: int
	var card_type: int
	var source: int
	var target: int
	var label: String
	var kind: String
	var timing: int
	var add: float = 0.0
	var mul: float = 1.0
	var push: float = 0.0
	var axes: Vector2 = Vector2.ONE
	var choice: int = -1
	var state: int = EffectState.QUEUED
	## 결과 한 줄(예: "60 → 130", "숫자 섞기 무효").
	var result: String = ""
	## 카드 목록의 "value"/"values" 에서 정한 수치(과녁 배율·이동 배율 같은 것). dart_modifiers 의 "mod" 로 실린다.
	var value: float = 1.0
	## 쓴 다트 턴 번호(RoundRules.turn_serial). 무효(×0)는 이번 다트 턴에 쓴 카드만 되돌린다(2026-11-29).
	var turn_serial: int = -1
	## 무효로 되돌릴 때 필요한 값(손패 섞기 전 손패, 훔친 카드, 과녁 변화, 심은 칸 등). 쓰는 쪽이 채운다.
	var undo: Dictionary = {}
	## 함께 걸린 묶음의 원래 효과 uid(전체 어지러움이 다른 사람에게 나눠 건 효과). 원래 효과를 무효로 풀면 같이 풀린다.
	var group: int = 0


class Seat:
	var index: int
	var name: String
	var is_bot: bool
	var score: float = 0.0
	## 테이블 7칸 = 왼손 7장. 빈 칸은 null(쓴 카드 자리).
	var slots: Array[Card] = []
	var reward: Array[Card] = []
	## 위로 꺼내 든(사용 전 대기) 카드. 없으면 null.
	var pending: Card = null
	var pending_since: float = 0.0
	var disrupts: int = 0
	var gold: int = 0
	var retry_used: bool = false
	var extra_turn: bool = false
	## 마지막으로 쓴 카드의 효과. 대기 시간이 없어져서 무효(×0)는 이것도 막을 수 있다(cancellable).
	var last_effect: Effect = null


var seats: Array[Seat] = []
## 0 = 맨 아래, 마지막 = 맨 위.
var deck: Array[Card] = []
## 차례 순서(자리 번호). 정하는 방법은 미정 → 지금은 자리 순.
var order: Array[int] = []
var effects: Array[Effect] = []
var round_number: int = 1
var turn_position: int = -1
var darts_left: int = 0
var win_mode: WinMode = WinMode.ROUND_LIMIT
var target_score: int = 300
var round_limit: int = 7
var finished: bool = false
var winners: Array[int] = []
var random := RandomNumberGenerator.new()
var _next_uid: int = 0
var _turn_start_score: float = 0.0
## 다트 턴 번호. begin_turn 마다 1 씩 는다(무효가 "이번 다트 턴"을 알아보는 기준).
var turn_serial: int = 0


func _init(names: Array[String], bots: Array[bool], mode: WinMode = WinMode.ROUND_LIMIT, seed_value: int = 0) -> void:
	win_mode = mode
	if seed_value != 0:
		random.seed = seed_value
	for index in range(names.size()):
		var seat := Seat.new()
		seat.index = index
		seat.name = names[index]
		seat.is_bot = bots[index]
		seat.score = COUNTDOWN_START if mode == WinMode.COUNTDOWN else 0
		for slot in range(HAND_SLOTS):
			seat.slots.append(null)
		seats.append(seat)
		order.append(index)


## 새 카드 한 장(번호 붙이기). temporary = 라운드 한정 카드(라운드가 끝나면 사라진다).
func new_card(type: int, temporary: bool = false) -> Card:
	_next_uid += 1
	var card := Card.new()
	card.uid = _next_uid
	card.type = type
	card.temporary = temporary
	return card


## 덱을 size 장까지 새 카드로 채운다(쓴 카드는 소멸하므로 덱은 늘 새 카드로 보충한다).
func fill_deck(size: int = DECK_SIZE) -> int:
	var added: int = 0
	while deck.size() < size:
		deck.append(new_card(CardCatalog.random_type(random)))
		added += 1
	return added


## 덱 순서를 무작위로 섞는다(규칙상 섞기. 화면 연출은 table_cards.shuffle).
func shuffle_deck() -> void:
	for index in range(deck.size() - 1, 0, -1):
		var other: int = random.randi_range(0, index)
		var card: Card = deck[index]
		deck[index] = deck[other]
		deck[other] = card


## 덱에서 뽑을 위치. 위 = 마지막 칸, 아래 = 0번 칸.
func draw_index(from: DrawFrom) -> int:
	if deck.is_empty():
		return -1
	match from:
		DrawFrom.TOP: return deck.size() - 1
		DrawFrom.MIDDLE: return deck.size() / 2
		DrawFrom.BOTTOM: return 0
	return random.randi_range(0, deck.size() - 1)


## 이번 한 장을 덱 어디서 뽑을지: 위·가운데·아래(밑장) 중 하나를 같은 확률로(시연값).
## 2026-10-28 사용자 피드백: "뽑는 곳" 설정을 없애고 한 장마다 무작위로 → 받는 사람이 밑장 빼기·중간 빼기를 보는 재미.
## DrawFrom 의 앞 세 값(TOP 0 · MIDDLE 1 · BOTTOM 2) 순서에 기대므로 enum 순서를 바꾸면 같이 고친다.
func random_draw_from() -> DrawFrom:
	return random.randi_range(0, 2) as DrawFrom


## 덱의 index 번째 카드를 뽑아 돌려준다.
func take_from_deck(index: int) -> Card:
	var card: Card = deck[index]
	deck.remove_at(index)
	return card


## 자리 seat 의 테이블 7칸 중 빈 칸 번호들(충전 라운드에 채울 칸).
func empty_slots(seat: int) -> Array[int]:
	var empty: Array[int] = []
	for slot in range(HAND_SLOTS):
		if seats[seat].slots[slot] == null:
			empty.append(slot)
	return empty


## 나눠 줄 순서: 차례 순서대로 한 사람에 한 장씩 돌고, 다시 처음부터 한 바퀴씩. 빈 칸이 없는 사람은 건너뛴다.
## 결과 Vector2i(x = 자리, y = 칸).
func deal_plan() -> Array[Vector2i]:
	var plan: Array[Vector2i] = []
	var empties: Array = []
	for seat in order:
		empties.append(empty_slots(seat))
	for lap in range(HAND_SLOTS):
		for position in range(order.size()):
			var slots: Array[int] = empties[position]
			if lap < slots.size():
				plan.append(Vector2i(order[position], slots[lap]))
	return plan


## 자리 seat 의 slot 칸에 카드를 놓는다(이미 카드가 있으면 오류).
func place(seat: int, slot: int, card: Card) -> void:
	assert(seats[seat].slots[slot] == null, "이미 카드가 있는 칸입니다.")
	seats[seat].slots[slot] = card


## 자리 seat 가 가진 카드 수(7칸 + 보상 카드).
func hand_count(seat: int) -> int:
	return HAND_SLOTS - empty_slots(seat).size() + seats[seat].reward.size()


## 손에 든 카드의 칸 번호(테이블과 같은 번호). 보상 카드는 HAND_SLOTS + 예약 칸 번호.
func slot_of(seat: int, card: Card) -> int:
	var index: int = seats[seat].slots.find(card)
	if index >= 0:
		return index
	index = seats[seat].reward.find(card)
	return HAND_SLOTS + index if index >= 0 else -1


## 자리 seat 의 slot 칸 카드. 7 이상은 보상 카드 칸(없으면 null).
func card_at(seat: int, slot: int) -> Card:
	if slot < HAND_SLOTS:
		return seats[seat].slots[slot]
	var reward_index: int = slot - HAND_SLOTS
	return seats[seat].reward[reward_index] if reward_index < seats[seat].reward.size() else null


# --- 꺼내기(대기)·사용 ---

## 카드를 위로 꺼내 든다. 한 번에 한 장만. 다른 카드를 꺼내면 앞 카드는 내려간다.
## 고를 값이 있는 카드는 기본값을 바로 넣는다(대기 없이 바로 쓰게 — Z·X 로 바꿀 수 있다).
func lift(seat: int, slot: int, now: float) -> bool:
	var card: Card = card_at(seat, slot)
	if card == null or finished:
		return false
	seats[seat].pending = card
	seats[seat].pending_since = now
	if card.choice < 0 and CardCatalog.card(card.type).has("choice"):
		card.choice = random.randi_range(0, 19) if str(CardCatalog.card(card.type).choice) == "sector" else 0
	return true


## 꺼내 든 카드를 손으로 내린다(카드는 그대로 남는다).
func lower(seat: int) -> void:
	seats[seat].pending = null


## 꺼내 든 카드가 준비 시간(READY_SECONDS)을 다 기다렸는가 — 기다려야 쓸 수 있다.
func is_ready(seat: int, now: float) -> bool:
	return seats[seat].pending != null and (READY_SECONDS <= 0.0 or now - seats[seat].pending_since >= READY_SECONDS)


## 준비 막대 진행도 0~1(꺼내 든 카드가 없으면 0).
func ready_ratio(seat: int, now: float) -> float:
	if seats[seat].pending == null:
		return 0.0
	if READY_SECONDS <= 0.0:
		return 1.0
	return clampf((now - seats[seat].pending_since) / READY_SECONDS, 0.0, 1.0)


## 이 카드를 쓸 수 있는 대상 자리들(나 / 상대 / 카드를 꺼내 든 상대).
func valid_targets(seat: int, type: int) -> Array[int]:
	var targets: Array[int] = []
	match int(CardCatalog.card(type).target):
		CardCatalog.Target.SELF, CardCatalog.Target.CASTER:
			targets.append(seat)
		CardCatalog.Target.OPPONENT:
			for other in order:
				if other != seat:
					targets.append(other)
		CardCatalog.Target.ALL:
			targets.assign(order)
		CardCatalog.Target.PICK:
			for other in order:
				if other != seat:
					targets.append(other)
		CardCatalog.Target.COUNTER:
			for other in order:
				if other != seat and (seats[other].pending != null or cancellable(seats[other].last_effect)):
					targets.append(other)
	return targets


## 무효(×0)로 되돌릴 수 있는 효과인가(2026-11-29 사용자 결정): **이번 다트 턴에 쓴 카드**만 막는다.
## 그 안에서는 과녁 배치 카드(숫자 섞기·점수 랜덤·고정·봉쇄·먹물), 쓰는 순간 끝나는 카드, 판 전체 카드(손패 섞기·전체 어지러움)도 막는다.
## 되돌리는 방법은 카드마다 다르다 — 손패는 여기(_undo_cards), 과녁·지뢰·차례·시간·몸은 F5 MatchCards._undo.
## 이미 끝난 효과 중 되돌릴 수 있는 것: 쓰는 순간 끝나는 카드(UNDO_AFTER_DONE). 다음 다트 한 발 카드가 이미 점수에 쓰였으면 못 막는다.
## 무효·재도전은 막지 않는다(무효끼리 되돌리기 고리 · 경기당 1회 추가 차례는 별도 규칙).
const NEVER_CANCELLABLE: Array[String] = ["nullify", "retry"]
const UNDO_AFTER_DONE: Array[String] = ["hand_shuffle", "mine", "swap_turn", "skip_turn", "timer_cut", "pickpocket", "bind", "pull"]
func cancellable(effect: Effect) -> bool:
	if effect == null or effect.uid <= 0 or effect.turn_serial != turn_serial:
		return false
	var card_effect: String = str(CardCatalog.card(effect.card_type).effect)
	if card_effect in NEVER_CANCELLABLE:
		return false
	if effect.state in [EffectState.QUEUED, EffectState.ACTIVE]:
		return true
	return effect.state == EffectState.DONE and card_effect in UNDO_AFTER_DONE


## 꺼내 든 카드를 쓸 수 없는 이유. 쓸 수 있으면 빈 글자.
func use_problem(seat: int, target: int, now: float) -> String:
	var card: Card = seats[seat].pending
	if finished:
		return "경기가 끝났다"
	if card == null:
		return "먼저 Q·E(또는 1~7)로 카드를 꺼내 든다"
	if bool(CardCatalog.card(card.type).get("legacy", false)):
		return "삭제된 카드입니다"
	if str(CardCatalog.card(card.type).effect) == "retry" and seats[seat].retry_used:
		return "재도전은 경기당 한 번만 쓸 수 있습니다"
	if CardCatalog.card(card.type).has("choice") and card.choice < 0:
		return "사용할 값을 먼저 선택하세요"
	if not is_ready(seat, now):
		return "꺼내 든 뒤 %.1f초 기다려야 한다" % READY_SECONDS
	if not valid_targets(seat, card.type).has(target):
		return "카드를 꺼내 든 상대가 없다" if int(CardCatalog.card(card.type).target) == CardCatalog.Target.COUNTER else "대상이 맞지 않는다"
	return ""


## 꺼내 든 카드를 쓴다. 카드는 손·테이블에서 사라지고(테이블에는 사용 표시), 효과가 기록된다.
## 결과: {card, slot, effect, cancelled(무효로 사라진 상대 카드 또는 null), cancelled_slot}
func use(seat: int, target: int, now: float) -> Dictionary:
	if not use_problem(seat, target, now).is_empty():
		return {}
	var card: Card = seats[seat].pending
	var slot: int = slot_of(seat, card)
	_remove_card(seat, card)
	var data: Dictionary = CardCatalog.card(card.type)
	var effect := Effect.new()
	_next_uid += 1
	effect.uid = _next_uid
	effect.card_type = card.type
	effect.source = seat
	effect.target = target
	effect.kind = data.effect
	effect.timing = int(data.timing)
	effect.label = str(data.get("big", data.name)) if data.effect in ["math", "nullify"] else str(data.name)
	effect.add = int(data.get("add", 0))
	effect.mul = float(data.get("mul", 1.0))
	effect.choice = card.choice
	effect.turn_serial = turn_serial
	if effect.kind == "wind":
		effect.push = float(data.push) * (-1.0 if random.randf() < 0.5 else 1.0)
		effect.label = "바람 ←" if effect.push < 0 else "바람 →"
	if effect.kind == "reverse":
		var roll: float = random.randf()
		effect.axes = Vector2(-1, 1) if roll < 0.4 else (Vector2(1, -1) if roll < 0.8 else Vector2(-1, -1))
	var result := {"card": card, "slot": slot, "effect": effect, "cancelled": null, "cancelled_slot": -1}
	if effect.kind == "random_math":
		var operation: int = random.randi_range(0, 3)
		if operation == 0:
			effect.add = random.randi_range(1, 20)
			effect.label = "+%d" % effect.add
		elif operation == 1:
			effect.mul = random.randi_range(1, 3)
			effect.label = "×%d" % effect.mul
		elif operation == 2:
			effect.add = -random.randi_range(1, 20)
			effect.label = "−%d" % -effect.add
		else:
			var divisor: int = random.randi_range(2, 3)
			effect.mul = 1.0 / divisor
			effect.label = "÷%d" % divisor
	if effect.kind == "precision":
		effect.add = 5 if card.choice == 0 else -5
		effect.label = "+5" if card.choice == 0 else "−5"
	# 2026-11-21 CARD_PLAN: 구역 지목은 쓰는 순간 무작위 구역을 정한다(고르지 않는다).
	if effect.kind == "sector_bid":
		effect.choice = random.randi_range(0, 19)
	if effect.kind == "parity":
		effect.label = "홀짝 · 홀" if card.choice == 0 else "홀짝 · 짝"
	if data.has("values"):
		var pick: int = random.randi_range(0, (data.values as Array).size() - 1)
		effect.value = float(data.values[pick])
		if data.has("value_names"): effect.label = str(data.value_names[pick])
	elif data.has("value"):
		effect.value = float(data.value)

	if effect.kind == "nullify":
		var victim: Card = seats[target].pending
		effect.state = EffectState.DONE
		if victim != null:
			result.cancelled = victim
			result.cancelled_slot = slot_of(target, victim)
			_remove_card(target, victim)
			effect.result = "「%s」 막음" % CardCatalog.card(victim.type).name
			_nullify_from(target, victim.type, effect)
		else:
			# 대기 시간이 없어졌으니 방금 쓴(아직 걸려 있는) 카드를 되돌린다(2026-11-21).
			var undone: Effect = seats[target].last_effect
			undone.state = EffectState.NULLIFIED
			undone.result = "%s의 ×0에 막힘" % seats[seat].name
			seats[target].last_effect = null
			for other in effects:
				if other.group == undone.uid: other.state = EffectState.NULLIFIED
			_undo_cards(undone)
			result["cancelled_effect"] = undone
			effect.result = "「%s」 되돌림" % CardCatalog.card(undone.card_type).name
	elif effect.timing == CardCatalog.Timing.INSTANT:
		# 쓰는 순간 끝나는 카드(차례 바꾸기·속박 등). 실제 처리는 F5 MatchCardActions 가 하고 결과 글을 적는다.
		effect.state = EffectState.DONE
	elif effect.timing == CardCatalog.Timing.ROUND:
		effect.state = EffectState.ACTIVE
	elif effect.timing == CardCatalog.Timing.TURN and is_turn_of(target):
		effect.state = EffectState.ACTIVE
	if effect.kind == "hand_shuffle":
		effect.undo["hands"] = _hands_now()
		_shuffle_hands()
		effect.state = EffectState.DONE
	if effect.kind == "retry":
		seats[seat].retry_used = true
		seats[seat].extra_turn = true
		effect.state = EffectState.DONE
		effect.result = "현재 차례 다음에 3발 추가"
	if effect.kind == "all_dizzy":
		effect.kind = "dizzy"
		for other in range(seats.size()):
			if other == target: continue
			var shared := Effect.new()
			shared.card_type = card.type
			shared.source = seat
			shared.target = other
			shared.kind = "dizzy"
			shared.label = effect.label
			shared.timing = CardCatalog.Timing.ROUND
			shared.state = EffectState.ACTIVE
			shared.turn_serial = turn_serial
			shared.group = effect.uid
			effects.append(shared)
	effects.append(effect)
	if effect.kind != "nullify":
		seats[seat].last_effect = effect
	return result


## 무효로 사라진 카드도 로그에 남긴다(효과 패널에서 줄을 그어 보여 준다).
func _nullify_from(seat: int, type: int, by: Effect) -> void:
	var lost := Effect.new()
	_next_uid += 1
	lost.uid = _next_uid
	lost.card_type = type
	lost.source = seat
	lost.target = seat
	lost.kind = "lost"
	lost.timing = CardCatalog.Timing.NEXT_DART
	lost.label = CardCatalog.card(type).name
	lost.state = EffectState.NULLIFIED
	lost.result = "%s의 ×0에 막힘" % seats[by.source].name
	effects.append(lost)


## 자리 seat 에서 카드를 뺀다(7칸이면 칸을 비우고, 보상 카드면 목록에서 지운다).
func _remove_card(seat: int, card: Card) -> void:
	var owner: Seat = seats[seat]
	var index: int = owner.slots.find(card)
	if index >= 0:
		owner.slots[index] = null
	else:
		owner.reward.erase(card)
	if owner.pending == card:
		owner.pending = null


# --- 차례·다트 ---

## 지금 던지는 사람의 자리(다트 단계가 아니면 -1).
func active_seat() -> int:
	return order[turn_position] if turn_position >= 0 and turn_position < order.size() else -1


## 지금 자리 seat 가 던질 차례이고 다트가 남았는가.
func is_turn_of(seat: int) -> bool:
	return active_seat() == seat and darts_left > 0


## 차례 시작: 이 사람을 노린 "차례 동안" 효과가 켜진다.
func begin_turn(position: int) -> void:
	turn_position = position
	darts_left = DARTS_PER_TURN
	var seat: int = active_seat()
	turn_serial += 1
	_turn_start_score = seats[seat].score
	for effect in effects:
		if effect.target == seat and effect.state == EffectState.QUEUED and effect.timing == CardCatalog.Timing.TURN:
			effect.state = EffectState.ACTIVE


## 카드 목록 "mod" 이름의 기본값(2026-11-21 새 카드). 숫자는 곱해서 합치고(배율), true/false 는 하나라도 걸리면 true.
## 읽는 곳: 이동·몸·머리 = PlayerView, 목소리 = VoiceChat, 화면 = CardScreenEffects, 투척 = MatchController._solve,
## 과녁 크기 = BoardChaos(shape.scale), 링 = BoardLayout.ring_scale.
const MOD_DEFAULTS: Dictionary = {"move_scale": 1.0, "body_scale": 1.0, "head_scale": 1.0, "voice_pitch": 1.0,
	"board_scale": 1.0, "ring_scale": 1.0, "mute": false, "repeat": false, "pierce": false, "rubber": false,
	"card_throw": false, "blackout": false, "hiccup": false, "outbody": false, "telescope": false, "oneshot": false}


## 이 사람의 다음 다트에 걸린 조준·연출 효과(점수 연산은 resolve_dart).
func dart_modifiers(seat: int) -> Dictionary:
	# 과녁 형태는 F5 MatchCards와 F6 TurnEffects가 공용 BoardChaos로 표현·채점한다.
	var mods := {"drop": 0.0, "push": 0.0, "power": false, "triple": false, "shuffle": false, "cover": false, "drowsy": false,
		"spin": false, "split": false, "vertical": false, "horizontal": false, "move": false, "large": false,
		"dizzy": 0.0, "reverse_axes": Vector2.ONE, "body_reward": false, "hit_penalty": 0, "marked_sector": -1}
	mods.merge(MOD_DEFAULTS)
	for effect in effects:
		if effect.target != seat:
			continue
		var turn_effect: bool = effect.timing in [CardCatalog.Timing.TURN, CardCatalog.Timing.ROUND] and effect.state == EffectState.ACTIVE
		var dart_effect: bool = effect.timing == CardCatalog.Timing.NEXT_DART and effect.state == EffectState.QUEUED
		if not (turn_effect or dart_effect):
			continue
		var data: Dictionary = CardCatalog.card(effect.card_type)
		match effect.kind:
			"heavy": mods.drop = float(mods.drop) + float(data.drop)
			"wind": mods.push = float(mods.push) + effect.push
			"drowsy": mods.drowsy = true
			"power", "triple", "shuffle", "cover", "spin", "split", "vertical", "horizontal", "move", "large", "body_reward": mods[effect.kind] = true
			"dizzy": mods.dizzy = maxf(float(mods.dizzy), 1.0)
			"body_dizzy": mods.dizzy = maxf(float(mods.dizzy), 0.25)
			"reverse": mods.reverse_axes *= effect.axes
			"hit_penalty": mods.hit_penalty = effect.choice
			# 지목 카드가 노리는 구역(과녁에 표시, GameView → BoardView.show_choice).
			"sector_bid", "double_target":
				if int(mods.marked_sector) < 0: mods.marked_sector = effect.choice
		var mod: String = str(data.get("mod", ""))
		if not mod.is_empty():
			if MOD_DEFAULTS.get(mod) is bool: mods[mod] = true
			else: mods[mod] = float(mods[mod]) * effect.value
	return mods


## 다트 한 발의 점수. 기본 점수에 "다음 다트" 연산을 카드 사용 순서대로 건다. 빗나가면(0점) 연산은 써 버린다.
## mine_hits = 지뢰 구역을 맞힌 수(F5 MatchCards 가 센다, 한 개마다 −15).
## 결과: {points, formula, transfers} — transfers = [{seat, points}] 가로채기·반띵으로 다른 사람에게 가는 점수.
const MINE_PENALTY: int = 15
func resolve_dart(seat: int, base: float, hit_sectors: Array[int] = [], layout: BoardLayout = null, mine_hits: int = 0) -> Dictionary:
	# 0.1점 정수 단위로 매 연산을 반올림하여 순서와 소수 한 자리를 보존한다.
	var ticks: int = roundi(base * 10.0)
	var parts := PackedStringArray(["%.1f" % base])
	var bid_applied: bool = mine_hits > 0
	var takers: Array[Effect] = []
	for effect in effects:
		if effect.target != seat or effect.state != EffectState.QUEUED or effect.timing != CardCatalog.Timing.NEXT_DART:
			continue
		if effect.kind == "sector_bid":
			var penalty: int = layout.numbers[effect.choice] * layout.ring_multipliers[0] if layout != null else BoardLayout.DEFAULT_NUMBERS[effect.choice]
			ticks += 150 if hit_sectors.has(effect.choice) else -penalty * 10
			parts.append("지목 +15" if hit_sectors.has(effect.choice) else "지목 −%d" % penalty)
			bid_applied = true
		if base > 0:
			if effect.kind in ["math", "random_math", "precision"]:
				ticks = roundi(ticks * effect.mul) + roundi(effect.add * 10.0)
				parts.append(effect.label)
			elif effect.kind == "double_target":
				ticks = ticks * 2 if hit_sectors.has(effect.choice) else 0
				parts.append("지목 ×2" if hit_sectors.has(effect.choice) else "지목 실패 ×0")
		# 홀짝: 지금까지 계산된 점수(정수로 반올림)가 고른 쪽이면 ×2, 아니면 ÷2. 0점은 짝이다.
		if effect.kind == "parity":
			var even: bool = roundi(ticks / 10.0) % 2 == 0
			var right: bool = even == (effect.choice == 1)
			ticks = ticks * 2 if right else roundi(ticks / 2.0)
			parts.append(("%s 맞음 ×2" if right else "%s 틀림 ÷2") % ("짝" if effect.choice == 1 else "홀"))
		if effect.kind in ["steal", "half"]:
			takers.append(effect)
		effect.state = EffectState.DONE
	if mine_hits > 0:
		ticks -= MINE_PENALTY * 10 * mine_hits
		parts.append("지뢰 −%d" % (MINE_PENALTY * mine_hits))
	# 가로채기·반띵: 계산이 다 끝난 점수에서 카드 쓴 사람 몫을 뗀다. 가로채기는 0점 이하면 뗄 것이 없다.
	# 반띵은 음수도 반으로 나눈다(2026-11-28 사용자 요청: −9점이면 던진 사람 −4.5, 카드 쓴 사람 −4.5).
	var transfers: Array[Dictionary] = []
	for taker in takers:
		if ticks == 0 or taker.source == seat or ticks < 0 and taker.kind == "steal":
			continue
		var taken: int = ticks if taker.kind == "steal" else ticks / 2
		ticks -= taken
		transfers.append({"seat": taker.source, "points": taken / 10.0})
		parts.append("%s %s %.1f" % ["가로채기" if taker.kind == "steal" else "반띵", seats[taker.source].name, taken / 10.0])
		taker.result = "%.1f점 가져감" % (taken / 10.0)
	var points: float = ticks / 10.0 if base > 0 or bid_applied else 0.0
	for effect in effects:
		if effect.target == seat and effect.state == EffectState.DONE and effect.result.is_empty():
			effect.result = "%.1f점" % points if effect.kind in ["math", "random_math", "precision", "double_target", "sector_bid", "parity"] else "적용"
	var formula: String = " → ".join(parts) + (" = %.1f" % points if parts.size() > 1 else "")
	return {"points": points, "formula": formula, "transfers": transfers}


## 던지지 않은 사람에게 점수를 준다(가로채기·반띵). 다트 수는 그대로다. 음수(반띵으로 나눠 받은 감점)면 그만큼 깎인다.
## 500→0 모드에서 0 아래로 넘치면 받지 않는다(버스트처럼 되돌릴 차례가 없어서). 결과: {win}
func give_points(seat: int, points: float) -> Dictionary:
	if is_zero_approx(points) or finished:
		return {"win": false}
	var owner: Seat = seats[seat]
	if win_mode == WinMode.COUNTDOWN:
		var remaining: float = (roundi(owner.score * 10.0) - roundi(points * 10.0)) / 10.0
		if remaining < 0:
			return {"win": false}
		owner.score = remaining
		if remaining == 0:
			_finish([seat])
			return {"win": true}
		return {"win": false}
	owner.score = (roundi(owner.score * 10.0) + roundi(points * 10.0)) / 10.0
	if win_mode == WinMode.TARGET_SCORE and owner.score >= target_score:
		_finish([seat])
		return {"win": true}
	return {"win": false}


## 소매치기: from 의 손패(테이블 7칸)에서 무작위 한 장을 to 의 빈 칸으로 옮긴다. 옮긴 카드(없으면 null).
## 꺼내 든 카드도 훔칠 수 있다(들고 있던 사람 손에서 내려간다).
## 훔치는 사람 손에 이미 같은 카드가 SAME_CARD_LIMIT 장이면 그 카드는 고르지 않는다(2026-11-29).
func steal_card(from: int, to: int) -> Card:
	var owned: Array[Card] = []
	for card in seats[from].slots:
		if card != null and type_count(to, card.type) < CardHandRules.SAME_CARD_LIMIT: owned.append(card)
	var empty: Array[int] = empty_slots(to)
	if owned.is_empty() or empty.is_empty():
		return null
	var card: Card = owned[random.randi_range(0, owned.size() - 1)]
	_remove_card(from, card)
	seats[to].slots[empty[0]] = card
	return card


## 다 쓴 "라운드 동안" 효과 하나를 끝낸다(카드 던지기는 한 번 던지면 끝난다). 끝냈으면 true.
func consume_mod(seat: int, mod: String) -> bool:
	for effect in effects:
		if effect.target == seat and effect.state == EffectState.ACTIVE and str(CardCatalog.card(effect.card_type).get("mod", "")) == mod:
			effect.state = EffectState.DONE
			effect.result = "사용함"
			return true
	return false



## 점수 반영. 500→0 모드는 빼고, 0 아래로 내려가면 이번 차례 점수를 되돌린다(버스트).
## 결과: {bust, win}
func apply_points(seat: int, points: float) -> Dictionary:
	darts_left = maxi(0, darts_left - 1)
	var owner: Seat = seats[seat]
	if win_mode == WinMode.COUNTDOWN:
		var remaining: float = (roundi(owner.score * 10.0) - roundi(points * 10.0)) / 10.0
		if remaining < 0:
			owner.score = _turn_start_score
			darts_left = 0
			return {"bust": true, "win": false}
		owner.score = remaining
		if remaining == 0:
			_finish([seat])
			return {"bust": false, "win": true}
		return {"bust": false, "win": false}
	owner.score = (roundi(owner.score * 10.0) + roundi(points * 10.0)) / 10.0
	if win_mode == WinMode.TARGET_SCORE and owner.score >= target_score:
		_finish([seat])
		return {"bust": false, "win": true}
	return {"bust": false, "win": false}


## 차례 끝: 이 사람의 "차례 동안" 효과가 끝난다.
func end_turn() -> void:
	var seat: int = active_seat()
	darts_left = 0
	for effect in effects:
		if effect.target == seat and effect.state == EffectState.ACTIVE and effect.timing == CardCatalog.Timing.TURN:
			effect.state = EffectState.DONE
			if effect.result.is_empty():
				effect.result = "차례 끝"


## 차례 바꾸기 카드(2026-11-21): 차례를 넘겨준 사람에게 켜져 있던 "차례 동안" 효과를 다시 대기로 돌린다.
## 그 사람 차례가 다시 오면 begin_turn 이 또 켠다(쓴 카드가 허공에 사라지지 않게).
func pause_turn(seat: int) -> void:
	for effect in effects:
		if effect.target == seat and effect.state == EffectState.ACTIVE and effect.timing == CardCatalog.Timing.TURN:
			effect.state = EffectState.QUEUED


## 현재 차례 바로 뒤의 추가 차례를 한 번만 꺼낸다. 사용 횟수는 경기 내내 유지한다.
func take_retry(seat: int) -> bool:
	if not seats[seat].extra_turn or finished:
		return false
	seats[seat].extra_turn = false
	return true


## 라운드 끝: 남은 효과는 만료, 라운드 한정 카드는 사라진다. 사라진 카드를 돌려준다(화면에서 지우려고).
func end_round() -> Array[Card]:
	var vanished: Array[Card] = []
	for effect in effects:
		if effect.state in [EffectState.QUEUED, EffectState.ACTIVE]:
			effect.state = EffectState.EXPIRED
			effect.result = "라운드 끝 만료"
	for seat in seats:
		for card in seat.reward:
			vanished.append(card)
			if seat.pending == card:
				seat.pending = null
		seat.reward.clear()
	turn_position = -1
	darts_left = 0
	if win_mode == WinMode.ROUND_LIMIT and round_number >= round_limit and not finished:
		_finish(_best_seats())
	return vanished


## 다음 라운드로. 지난 라운드 효과 기록은 지운다(효과 패널은 라운드마다 새로 시작).
func next_round() -> void:
	round_number += 1
	effects.clear()


# --- 방해 성공(몸으로 다트를 막음) ---

## 카드 사용 이후의 피격은 +30, 그 외 피격은 현재 라운드 약한 어지러움.
## 결과: {kind: "score"|"none", amount, card: null}
func disrupt(victim: int) -> Dictionary:
	var owner: Seat = seats[victim]
	owner.disrupts += 1
	var amount: int = 30 if bool(dart_modifiers(victim).body_reward) else 0
	if amount > 0:
		owner.score += amount
	else:
		var shock := Effect.new()
		shock.target = victim
		shock.source = victim
		shock.card_type = CardCatalog.type_of("dizzy")
		shock.kind = "body_dizzy"
		shock.label = "몸 명중 · 약한 어지러움"
		shock.timing = CardCatalog.Timing.ROUND
		shock.state = EffectState.ACTIVE
		effects.append(shock)
	return {"kind": "score" if amount > 0 else "none", "amount": amount, "card": null}


## 몸을 맞힌 투척자는 이번 차례 동안 취기·감도·난시 중 하나와 음성 변조를 받는다.
func penalize_thrower(seat: int) -> void:
	var penalty := Effect.new()
	_next_uid += 1
	penalty.uid = _next_uid
	penalty.target = seat
	penalty.source = seat
	penalty.kind = "hit_penalty"
	penalty.choice = random.randi_range(1, 3)
	penalty.label = ["", "취기", "마우스 감도", "난시"][penalty.choice] + " · 목소리 변조"
	penalty.timing = CardCatalog.Timing.TURN
	penalty.state = EffectState.ACTIVE
	effects.append(penalty)


## 사용 카드를 제외한 남은 손패를 모아 섞고 각자의 장수대로 다시 나눈다.
## 손패 섞기에서 같은 카드가 한 사람에게 SAME_CARD_LIMIT 장을 넘지 않는 배치를 찾을 때까지 다시 섞는 횟수.
## 못 찾으면(같은 카드가 너무 많으면) 마지막 배치를 그대로 쓴다.
const SHUFFLE_TRIES: int = 30
func _shuffle_hands() -> void:
	var pool: Array[Card] = []
	var counts: Array[int] = []
	for seat in seats:
		counts.append(HAND_SLOTS - empty_slots(seat.index).size())
		for card in seat.slots:
			if card != null: pool.append(card)
		seat.pending = null
	for attempt in range(SHUFFLE_TRIES):
		for index in range(pool.size() - 1, 0, -1):
			var other: int = random.randi_range(0, index)
			var held: Card = pool[index]
			pool[index] = pool[other]
			pool[other] = held
		var at: int = 0
		for seat in seats:
			for slot in range(HAND_SLOTS):
				seat.slots[slot] = pool[at + slot] if slot < counts[seat.index] else null
			at += counts[seat.index]
		if seats.all(func(seat: Seat) -> bool: return _within_same_limit(seat.index)): return


## 자리 seat 손패에 type 카드가 몇 장 있나.
func type_count(seat: int, type: int) -> int:
	return seats[seat].slots.filter(func(card: Card) -> bool: return card != null and card.type == type).size()


func _within_same_limit(seat: int) -> bool:
	for card in seats[seat].slots:
		if card != null and type_count(seat, card.type) > CardHandRules.SAME_CARD_LIMIT: return false
	return true


## 지금 모두의 손패(자리마다 7칸 사본). 손패 섞기를 무효로 되돌릴 때 쓴다.
func _hands_now() -> Array:
	var hands: Array = []
	for seat in seats: hands.append(seat.slots.duplicate())
	return hands


## 무효로 되돌린 카드 중 손패를 바꾼 것을 되돌린다(2026-11-29).
##   손패 섞기 = 섞기 전 자리로(그 사이 쓴 카드는 빼고, 새로 생긴 카드는 지금 주인의 빈 칸에) · 소매치기 = 훔친 카드를 돌려준다.
func _undo_cards(effect: Effect) -> void:
	match str(CardCatalog.card(effect.card_type).effect):
		"hand_shuffle":
			var before: Array = effect.undo.get("hands", [])
			if before.size() != seats.size(): return
			var holders: Dictionary = {}
			for seat in seats:
				for card in seat.slots:
					if card != null: holders[card] = seat.index
			for seat in seats:
				seat.pending = null
				for slot in range(HAND_SLOTS):
					var card: Card = before[seat.index][slot]
					seat.slots[slot] = card if card != null and holders.has(card) else null
					if seat.slots[slot] != null: holders.erase(card)
			for card: Card in holders:
				var free: Array[int] = empty_slots(int(holders[card]))
				if not free.is_empty(): seats[int(holders[card])].slots[free[0]] = card
		"pickpocket":
			var card: Card = effect.undo.get("card")
			var thief: int = int(effect.undo.get("to", -1))
			var victim: int = int(effect.undo.get("from", -1))
			if card == null or thief < 0 or victim < 0 or not seats[thief].slots.has(card): return
			var free: Array[int] = empty_slots(victim)
			if free.is_empty(): return
			_remove_card(thief, card)
			seats[victim].slots[free[0]] = card



# --- 종료·순위·골드 ---

## 좋은 순서(1등 먼저). 500→0 모드는 남은 점수가 적을수록 좋다. 동점은 자리 순.
func ranking() -> Array[int]:
	var ranked: Array[int] = order.duplicate()
	var countdown: bool = win_mode == WinMode.COUNTDOWN
	ranked.sort_custom(func(a: int, b: int) -> bool:
		if seats[a].score == seats[b].score:
			return a < b
		return seats[a].score < seats[b].score if countdown else seats[a].score > seats[b].score)
	return ranked


## 같은 점수는 같은 순위(0 = 1위).
func rank_of(seat: int) -> int:
	var better: int = 0
	for other in order:
		if win_mode == WinMode.COUNTDOWN:
			better += 1 if seats[other].score < seats[seat].score else 0
		else:
			better += 1 if seats[other].score > seats[seat].score else 0
	return better


## 벌칙(돌아가는 과녁) 대상 = 꼴찌. 꼴찌가 여럿이면 순서상 뒤쪽.
func loser() -> int:
	var ranked: Array[int] = ranking()
	return ranked[ranked.size() - 1]


## 경기 끝 골드 = 순위 골드(GOLD_BY_RANK) + 방해 성공 횟수 × GOLD_PER_DISRUPT. 쓰임새(옷·아바타·닉네임)는 아직 없다.
func award_gold() -> void:
	for seat in seats:
		seat.gold = GOLD_BY_RANK[mini(rank_of(seat.index), GOLD_BY_RANK.size() - 1)] + seat.disrupts * GOLD_PER_DISRUPT


## 화면에 쓰는 승리 조건 한 줄(점수판 제목·결과 화면). 규칙 값에서 바로 만들어 글과 규칙이 어긋나지 않게 한다.
func win_text() -> String:
	match win_mode:
		WinMode.TARGET_SCORE:
			return "승리 조건: %d점 먼저" % target_score
		WinMode.COUNTDOWN:
			return "승리 조건: %d → 0 딱 맞추기" % COUNTDOWN_START
	return "승리 조건: %d라운드 최고점" % round_limit


## 지금 1위(동점이면 여럿).
func _best_seats() -> Array[int]:
	var best: Array[int] = []
	for seat in order:
		if rank_of(seat) == 0:
			best.append(seat)
	return best


## 경기를 끝내고 우승자를 정한다.
func _finish(seat_list: Array[int]) -> void:
	finished = true
	winners = seat_list
