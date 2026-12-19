extends RefCounted
## [카드 한 장 = 한 갈래] 쓰는 순간 끝나는 카드(Timing.INSTANT)와 "지금 이 카드를 쓸 수 있나" 조건을 한 곳에 모은다(2026-11-21).
##
## - context_problem(): 화면(LoungeHud)과 방장(MatchCards._use)이 같은 함수를 쓴다 → 화면은 "쓸 수 있음"인데
##   방장이 거절하는 일이 없다. 손님 화면에서도 돌도록 MatchState 스냅샷(차례·단계·손패·card_effects)만 본다.
## - apply(): 방장만. 지뢰·차례 바꾸기·점프·타이머·소매치기·속박·끌어당기기·태클(2026-12-04)을 실제로 처리하고 킬로그에 붙일 글을 돌려준다.
##   사람 몸이 필요한 것(속박·끌어당기기·태클)은 MatchController.card_world(GameView 쪽 CardWorld)에 맡긴다.
##
## 새 INSTANT 카드를 더하는 법: card_catalog.gd 맨 뒤에 한 줄 → 여기 context_problem·apply 에 한 갈래씩.
## 점수만 바꾸는 카드는 여기가 아니라 RoundRules.resolve_dart, 몸·화면 효과는 카드 목록의 "mod" 이름으로 충분하다.

const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
## 지뢰는 경기 전체에 이만큼까지(과녁 20칸 중 — 너무 많으면 어디를 맞혀도 감점이라 재미가 없다). 시연값.
const MINE_LIMIT: int = 5
## 타이머 감소: 남은 시간에 곱하는 비율과 그래도 남겨 두는 최소 시간(초). 시연값.
const TIMER_RATIO: float = 0.5
const TIMER_FLOOR: float = 3.0

## 소유자 MatchCards가 방을 나가거나 새 판을 시작하면 이전 손패까지 함께 해제되어야 한다.
var _owner: WeakRef
## 나에게 못 쓰는 카드를 우클릭으로 나에게 쓰려 할 때의 글(2026-12-19 사용자 문구).
const SELF_BLOCKED: String = "자신에게 사용할 수 없는 카드입니다"
## 기다리는 사람에게 쓴 타이머 감소(peer ID, 겹친 만큼 여러 번). 그 사람 차례가 열릴 때 take_timer_cut 으로 꺼내고 라운드가 바뀌면 지운다.
var timer_cuts: Array[int] = []
## 다음 차례를 건너뛸 사람(peer ID). 점프 카드가 넣고 MatchController._begin_turn 이 take_skip 으로 꺼낸다.
var skips: Array[int] = []
var _random := RandomNumberGenerator.new()


func _init(owner) -> void:
	_owner = weakref(owner)
	_random.randomize()


## 이 카드를 target 에게 지금 쓸 수 없는 이유(쓸 수 있으면 빈 글자). caster = 쓰는 사람, target = 카드가 날아갈 사람(0 = 대상 없음).
## [2026-12-19 카드 새 조작] 차례 제한은 없다 — 누구 차례든 누구에게나. 기다리는 사람에게 쓴 투척 카드는 그 사람 차례에 켜진다.
static func context_problem(type: int, caster: int, state: MatchState, target: int = 0) -> String:
	if type < 0 or type >= Catalog.count():
		return ""
	var data: Dictionary = Catalog.card(type)
	var active: MatchPlayer = state.active_player()
	var me: MatchPlayer = state.find_player(caster)
	if active == null or me == null:
		return ""
	if Catalog.reach(type) == Catalog.Reach.OTHERS and target == caster: return SELF_BLOCKED
	var aiming: bool = state.phase == MatchState.Phase.AIMING
	# 지금 던지는 사람에게 바로 걸리는가(기다리는 사람에게는 조준 중이 아니어도 미리 붙여 둘 수 있다).
	var on_thrower: bool = target == active.peer_id
	match str(data.effect):
		"timer_cut":
			if on_thrower and not aiming: return "조준 중일 때만 쓸 수 있어요"
		"swap_turn":
			if not aiming: return "조준 중일 때만 쓸 수 있어요"
			if state.players.find(me) < state.turn_index: return "이번 라운드에 이미 던졌어요"
			var other: MatchPlayer = swap_partner(state, me, target)
			if other == null: return "바꿀 다음 사람이 없어요"
			if state.players.find(other) < state.turn_index: return "그 사람은 이미 던졌어요"
		"repeat_spot":
			if on_thrower and not aiming: return "조준 중일 때만 쓸 수 있어요"
			if not bool(active.card_effects.get("repeat_ready", false)): return "이번 라운드에 꽂힌 다트가 없어요"
		"mine":
			if int(me.card_effects.get("mine_count", 0)) >= MINE_LIMIT: return "지뢰는 경기당 %d개까지 심을 수 있어요" % MINE_LIMIT
		"nullify":
			# 2026-11-30 판 초기화: 지울 카드 효과가 없으면 막는다(경기에 한 장뿐이라 헛되이 쓰지 않게). 방장이 _sync 로 알린다.
			if not bool(me.card_effects.get("nullify_ready", false)): return "지울 카드 효과가 없어요"
		"pickpocket":
			# 2026-11-28 사용자 요청: 내 손패가 7장 가득이면(소매치기 카드 포함) 못 쓴다.
			if me.hand.size() >= CardHandRules.HAND_LIMIT: return "내 손패가 %d장 가득이라 쓸 수 없어요" % CardHandRules.HAND_LIMIT
			var victim: MatchPlayer = state.find_player(target)
			if victim != null and victim.hand.is_empty(): return "그 사람은 카드가 없어요"
			# 같은 카드는 손패에 2장까지(2026-11-29) — 내가 이미 2장씩 가진 카드뿐이면 훔칠 게 없다.
			if victim != null and not victim.hand.any(func(card: int) -> bool: return me.hand.count(card) < CardHandRules.SAME_CARD_LIMIT):
				return "훔칠 수 있는 카드가 없어요(같은 카드는 2장까지)"
	# 값을 고르는 카드는 던지는 사람의 판 · 이번 발을 바꾸므로 조준 중에만 쓴다(기다리는 사람에게는 언제나).
	# 지뢰 심기는 예외다 — 경기 끝까지 남는 카드라 아무 때나 심고, 칸만 고르면 된다.
	if Catalog.card(type).has("choice") and str(Catalog.card(type).effect) != "mine" and on_thrower and not aiming:
		return "조준 중일 때만 쓸 수 있어요"
	return ""


## 차례 바꾸기 카드로 나와 바뀔 사람. 나에게 쓰면 지금 던지는 사람(내가 던지는 중이면 다음 사람). 없으면 null.
static func swap_partner(state: MatchState, me: MatchPlayer, target: int) -> MatchPlayer:
	if target != me.peer_id and target != 0:
		return state.find_player(target)
	if state.active_player() != me:
		return state.active_player()
	return state.players[state.turn_index + 1] if state.turn_index + 1 < state.players.size() else null


## 다음 차례 사람(이번 라운드 마지막이면 다음 라운드 첫 사람 = 자리 번호가 가장 작은 사람). 없으면 null.
static func next_player(state: MatchState) -> MatchPlayer:
	if state.players.is_empty():
		return null
	if state.turn_index + 1 < state.players.size():
		return state.players[state.turn_index + 1]
	var first: MatchPlayer = state.players[0]
	for player in state.players:
		if player.seat < first.seat: first = player
	return first


## [방장] 쓰는 순간 끝나는 카드를 처리한다. effect = RoundRules.Effect. 킬로그 뒤에 붙일 짧은 글을 돌려준다.
func apply(effect, caster: int, target: int) -> String:
	var cards = _owner.get_ref()
	if cards == null: return ""
	var controller: MatchController = cards.controller
	var state: MatchState = controller.state
	match str(effect.kind):
		"mine":
			# 2026-11-24: 무작위 칸이 아니라 쓴 사람이 고른 칸에 심는다. 같은 칸에 겹쳐 심을 수 있다
			# (겹친 만큼 벌점이 곱해진다 — MatchCards.landing_points 가 같은 칸의 개수를 센다).
			var spot: int = int(effect.choice)
			if spot < 0 or spot > 19:
				spot = _random.randi_range(0, 19)
			cards.mines.append(spot)
			var stacked: int = cards.mines.count(spot)
			effect.result = "지뢰 %d개째" % cards.mines.size()
			return "보이지 않는 지뢰를 심음" if stacked == 1 else "같은 칸에 지뢰 %d겹" % stacked
		"swap_turn":
			return _swap_turn(caster, target, cards)
		"skip_turn":
			var skipped: MatchPlayer = state.find_player(target)
			if skipped == null:
				return ""
			skips.append(skipped.peer_id)
			effect.result = "%s 건너뜀 예약" % skipped.display_name
			return "%s의 다음 차례를 건너뜀" % skipped.display_name
		"timer_cut":
			if target != state.active_player().peer_id:
				timer_cuts.append(target)
				effect.result = "다음 차례 시간 절반"
				return "다음 차례 시간이 절반"
			var left: float = controller.cut_timer(TIMER_RATIO, TIMER_FLOOR)
			effect.result = "남은 %.0f초" % left
			return "남은 시간 %.0f초로" % left
		"pickpocket":
			var card = cards.rules.steal_card(cards.peers.find(target), cards.peers.find(caster))
			effect.result = "1장 훔침" if card != null else "훔칠 카드 없음"
			return "카드 한 장 슬쩍!" if card != null else "훔칠 카드 없음"
		"bind", "pull", "tackle":
			var victim: int = 0
			if controller.card_world.is_valid():
				victim = int(controller.card_world.call(str(effect.kind), {"peer_id": caster, "target": target}))
			var hit: MatchPlayer = state.find_player(victim)
			effect.result = "빗나감" if hit == null else "%s 명중" % hit.display_name
			if hit == null:
				return "빗나감"
			match str(effect.kind):
				"bind": return "%s 속박!" % hit.display_name
				"tackle": return "%s 태클! 쓰러짐" % hit.display_name
			return "%s 끌어당김!" % hit.display_name
		"card_throw":
			if controller.card_world.is_valid():
				controller.card_world.call("card_throw", {"peer_id": caster, "target": target})
			return "카드를 휙 던짐!"
	return ""


## 사람이 점프 카드로 건너뛸 차례인가(꺼내면 지운다).
func take_skip(peer_id: int) -> bool:
	if peer_id not in skips:
		return false
	skips.erase(peer_id)
	return true


## 이 사람 차례를 열 때 투척 시간에 곱할 비율(미리 쓴 타이머 감소 카드. 꺼내면 지운다). 없으면 1.
func take_timer_cut(peer_id: int) -> float:
	var ratio: float = 1.0
	while peer_id in timer_cuts:
		timer_cuts.erase(peer_id)
		ratio *= TIMER_RATIO
	return ratio


## 차례 바꾸기: 아직 안 던진 두 사람(나와 겨눈 사람, swap_partner)이 자리를 바꾼다. 둘 다 기다리는 중이면 순서만 바뀐다.
## 차례를 넘겨준 사람의 "차례 동안" 효과는 대기로 돌리고, 같은 차례 번호(turn_index)에서 새 사람으로 다시 시작한다.
## 라운드가 끝나면 MatchController 가 자리 순서로 되돌린다.
func _swap_turn(caster: int, target: int, cards) -> String:
	var controller: MatchController = cards.controller
	var state: MatchState = controller.state
	var me: MatchPlayer = state.find_player(caster)
	var other: MatchPlayer = swap_partner(state, me, target) if me != null else null
	if other == null or other == me:
		return ""
	var index: int = state.players.find(me)
	var other_index: int = state.players.find(other)
	var leaving: MatchPlayer = state.active_player()
	state.players[other_index] = me
	state.players[index] = other
	if state.active_player() == leaving:
		cards.reorder()
		return "%s와 차례를 바꿈" % other.display_name
	cards.rules.pause_turn(cards.peers.find(leaving.peer_id))
	cards.reorder()
	controller.restart_turn()
	return "%s와 차례를 바꿈" % other.display_name
