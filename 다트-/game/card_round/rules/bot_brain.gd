extends RefCounted
## 시연용 봇의 카드 판단(상태 없음). 몇 초마다 한 번 "지금 무엇을 할지"만 고른다.
## 심리전을 보여 주려는 값이다: 자기 카드 턴에는 자기 강화나 방해 카드를 내고,
## 남이 나에게 건 카드 효과가 있으면 무효(×0)로 판을 초기화하려 하고, 가끔은 꺼냈다가 그냥 내려놓는다(허세). 확률은 전부 시연값.
## 2026-10-28부터 카드는 카드 턴에만 낸다(다트 중에는 못 낸다).

const CardCatalog = preload("res://game/card_round/rules/card_catalog.gd")
const Rules = preload("res://game/card_round/rules/round_rules.gd")

## 다음 판단까지 기다리는 시간(초) 범위.
const THINK_MIN: float = 0.8
const THINK_MAX: float = 2.2


## 결과: {} = 아무것도 안 함 · {"lift": slot} · {"use": target} · {"lower": true}
## my_card_turn = 지금 이 자리의 카드 턴인가. 아니면 무효(×0)만 낸다.
static func decide(rules: Rules, seat: int, now: float, random: RandomNumberGenerator, my_card_turn: bool) -> Dictionary:
	var me: Rules.Seat = rules.seats[seat]
	if me.pending != null:
		if not rules.is_ready(seat, now):
			return {}
		var type: int = me.pending.type
		var targets: Array[int] = rules.valid_targets(seat, type)
		if _is_nullify(type):
			return {"use": seat} if rules.has_wipeable() and random.randf() < 0.85 else {"lower": true}
		match int(CardCatalog.card(type).target):
			CardCatalog.Target.SELF:
				if my_card_turn and random.randf() < 0.85:
					return {"use": seat}
			CardCatalog.Target.OPPONENT:
				if my_card_turn and not targets.is_empty() and random.randf() < 0.8:
					return {"use": targets[random.randi_range(0, targets.size() - 1)]}
		return {"lower": true} if random.randf() < 0.18 else {}
	var hurt: bool = false
	for effect in rules.effects:
		hurt = hurt or effect.target == seat and effect.source != seat and rules.wipeable(effect)
	var reset: bool = hurt and random.randf() < 0.5
	var wanted: int = -1
	if not reset and my_card_turn and random.randf() < 0.75:
		wanted = CardCatalog.Target.SELF if random.randf() < 0.5 else CardCatalog.Target.OPPONENT
	if not reset and wanted < 0:
		return {}
	var choices: Array[int] = []
	for slot in range(Rules.HAND_SLOTS + me.reward.size()):
		var card: Rules.Card = rules.card_at(seat, slot)
		if card == null: continue
		if reset and _is_nullify(card.type) or not reset and not _is_nullify(card.type) and int(CardCatalog.card(card.type).target) == wanted:
			choices.append(slot)
	if choices.is_empty():
		return {}
	return {"lift": choices[random.randi_range(0, choices.size() - 1)]}


## 봇이 카드를 다시 생각하기까지 기다리는 시간(초, 무작위).
static func think_delay(random: RandomNumberGenerator) -> float:
	return random.randf_range(THINK_MIN, THINK_MAX)


## 무효(×0, 판 초기화) 카드인가.
static func _is_nullify(type: int) -> bool:
	return str(CardCatalog.card(type).effect) == "nullify"
