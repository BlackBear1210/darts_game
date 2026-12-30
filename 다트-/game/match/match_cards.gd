extends RefCounted
## 기존 카드 시연의 순수 규칙을 방장 경기로 연결한다. 카드 효과 계산은 RoundRules 한 곳에 둔다.
## 2026-10-31 사용자 결정: 카드 턴은 없다. 라운드 시작에 7장을 채우고 VIEW_SECONDS 동안 확인한 뒤 바로 다트.
## [2026-12-19 카드 새 조작] 다트 턴(조준·비행) 동안 누구나 어떤 카드든 겨눈 사람(좌클릭) 또는 나(우클릭)에게 쓴다.
## 과녁 카드는 어디를 겨눠도 지금 던지는 사람의 판에 바로 걸리고, 투척 카드는 받은 사람이 던지는 중이면 바로 · 아니면 그 사람 차례에 켜진다.
## 안 켜진 카드는 새 라운드에 사라진다(begin_round). 무효(×0)는 대상 없이 판 전체 카드 효과를 지운다(2026-11-30).
## 2026-11-21: 꺼낸 뒤 기다리기(Rules.READY_SECONDS)를 없앴다 — 고르면 바로 쓴다.
## 쓰는 순간 끝나는 카드(차례 바꾸기·속박 등)와 카드별 사용 조건은 match_card_actions.gd 한 곳이다.
const Rules = preload("res://game/card_round/rules/round_rules.gd")
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
## 카드를 나눠 준 뒤 받은 카드를 확인하는 시간(초). 이 동안에는 카드를 쓰지 않는다.
const VIEW_SECONDS: float = 5.0
## 날아가는 다트에 쓰면 꽂히는 자리가 바뀌는 효과(궤적 카드).
const FLIGHT_KINDS: Array[String] = ["heavy", "wind", "power", "triple", "drowsy", "large", "pierce", "rubber", "repeat_spot", "cover", "board_zoom", "spin", "split", "vertical", "horizontal", "move"]
## 봇 카드(2026-10-31 사용자 요청): 다트 턴마다 봇마다 이 확률로 한 장을 쓴다. 시연값.
## 효과는 늘 던지는 사람에게 걸리므로 자기 차례면 나에게 거는 카드(×2·+10 등), 남의 차례면 방해 카드를 고른다.
## 자기 차례에 남이 건 카드 효과가 걸려 있으면 가진 무효(×0)로 판을 초기화한다.
const BOT_USE_CHANCE: float = 0.6
## 차례가 시작되고 봇이 카드를 꺼내기까지의 시간 범위(초). 시연값.
const BOT_THINK_SECONDS := Vector2(1.0, 6.0)
## 아수라장 다트 머신 효과(2026-11-07): 과녁 모양을 바꾸는 카드. 시작 시각을 재서 회전각·벌어짐을 시간으로 계산한다.
const BoardChaos = preload("res://game/board/board_chaos.gd")
const CHAOS_KINDS: Array[String] = ["spin", "split", "cover", "vertical", "horizontal", "move"]
## 추가로 써도 강도가 늘지 않는 효과만 차단한다. 숫자 섞기는 다시 섞는 의미가 있다.
const NON_STACKING_KINDS: Array[String] = ["power", "triple", "cover", "drowsy", "spin", "split", "vertical", "horizontal", "move", "large", "dizzy", "reverse", "body_reward"]
var controller: MatchController
var rules: RefCounted
var peers: Array[int] = []
## 봇 peer ID → 이번 다트 턴에 카드를 꺼낼 시각(-1 = 이번 차례엔 안 씀).
var _bot_plans: Dictionary = {}
var _random := RandomNumberGenerator.new()
## 이번 차례에 켜진 머신 효과의 시작 시각(방장 시계): "spin"·"split"·"cover" → 초. 차례가 바뀌면 비운다.
var _chaos_from: Dictionary = {}
## 회전 방향(+1 = 앞에서 볼 때 반시계). 카드를 쓸 때마다 번갈아 정해 같은 방향만 외우지 못하게 한다.
var _spin_direction: float = 1.0
var _cover_side: int = -1
var _seams := Vector2i.ONE
var _move_direction := Vector2.RIGHT
var _round_overrides: Dictionary = {}
## 이번 라운드에 쓴 카드 한 장의 상태(card_effects["used_cards"] 의 Vector2i.y, 2026-11-28 HUD A 보완안).
## LIVE = 아직 걸려 있음 · SPENT = 끝남 · NULLIFIED = 무효(×0)에 막힘.
enum UsedCard { LIVE, SPENT, NULLIFIED }
## 쓰는 순간 끝나는 카드·사용 조건(2026-11-21).
const Actions = preload("res://game/match/match_card_actions.gd")
var actions: RefCounted
## 이번 라운드에 마지막으로 과녁에 꽂힌 자리(과녁 정규화 좌표, 좌표 고정 카드). 없으면 INF.
var last_landing := Vector2.INF

## F5 경기 규칙: 대상은 CardCatalog.reach 가 정한다. 효과 계산은 RoundRules 그대로 쓴다.
class MatchRules extends "res://game/card_round/rules/round_rules.gd":
	## 규칙 효과 말고 경기 쪽에만 남는 카드 흔적(지뢰·점프 예약·속박)이 있는가. MatchCards._has_board_traces 를 넣는다.
	var board_traces: Callable

	## 무효(×0)로 지울 거리 = 규칙 쪽 효과 + 경기 쪽 흔적.
	func has_wipeable() -> bool:
		return super() or (board_traces.is_valid() and bool(board_traces.call()))

	func valid_targets(seat: int, type: int) -> Array[int]:
		var targets: Array[int] = []
		match CardCatalog.reach(type):
			CardCatalog.Reach.NONE: targets.append(seat)
			CardCatalog.Reach.BOARD:
				if active_seat() >= 0: targets.append(active_seat())
			CardCatalog.Reach.OTHERS:
				for other in order:
					if other != seat: targets.append(other)
			_: targets.assign(order)
		return targets

func _init(owner: MatchController) -> void:
	controller = owner
	_random.randomize()
	actions = Actions.new(self)
	var names: Array[String] = []
	var bots: Array[bool] = []
	for player in owner.state.players:
		peers.append(player.peer_id)
		names.append(player.display_name)
		bots.append(player.is_bot)
	rules = MatchRules.new(names, bots)
	rules.board_traces = _has_board_traces
	var settings: RoomSettings = owner.room_settings
	rules.win_mode = [Rules.WinMode.ROUND_LIMIT, Rules.WinMode.TARGET_SCORE, Rules.WinMode.COUNTDOWN][settings.win_mode]
	rules.target_score = settings.target_score
	# 카운트다운은 남은 점수가 적을수록 잘한 것 — 결과 · 토큰 · 꼴찌 벌칙이 보는 MatchState.ranking 도 같은 방향으로 센다.
	owner.state.lower_wins = settings.win_mode == 2
	for index in range(peers.size()):
		if settings.win_mode == 2: owner.state.players[index].score = settings.target_score
		rules.seats[index].score = owner.state.players[index].score

## 새 라운드: 공유 손패로 규칙 칸을 다시 채우고 지난 라운드 효과·꺼내 든 카드를 지운다.
func begin_round() -> void:
	_round_overrides.clear()
	last_landing = Vector2.INF
	actions.timer_cuts.clear()
	for player in controller.state.players:
		player.layout.reset()
	rules.effects.clear()
	for seat in rules.seats: seat.extra_turn = false
	rules.turn_position = -1
	rules.order.clear()
	for player in controller.state.players:
		var seat: int = peers.find(player.peer_id)
		rules.order.append(seat)
		var slots: Array = rules.seats[seat].slots
		for index in range(slots.size()): slots[index] = null
		for index in range(player.hand.size()): slots[index] = rules.new_card(player.hand[index])
		rules.seats[seat].pending = null
	_sync()

## 차례 순서(controller.state.players)가 바뀌었다(차례 바꾸기 카드) → 규칙 쪽 순서도 같게.
func reorder() -> void:
	rules.order.clear()
	for player in controller.state.players:
		rules.order.append(peers.find(player.peer_id))


## 나간 사람은 차례·무효 대상에서 뺀다.
func drop_missing() -> void:
	rules.order = rules.order.filter(func(index: int) -> bool: return controller.state.find_player(peers[index]) != null)

func action(sender: int, action_name: String, value: int) -> void:
	if controller.state.phase not in [MatchState.Phase.AIMING, MatchState.Phase.FLIGHT]: return
	var player: MatchPlayer = controller.state.find_player(sender)
	var seat: int = peers.find(sender)
	if player == null or seat < 0 or controller.state.active_player() == null: return
	if action_name == "select":
		if value < 0 or value >= player.hand.size(): return
		# 공유 손패는 압축 배열, 규칙 손패는 빈 칸을 유지한다. 실제 카드 슬롯으로 변환한다.
		var occupied: Array[int] = []
		for index in range(Rules.HAND_SLOTS):
			if rules.seats[seat].slots[index] != null: occupied.append(index)
		if value >= occupied.size(): return
		rules.lift(seat, occupied[value], controller._now())
	elif action_name == "lower":
		rules.lower(seat)
	elif action_name == "choice":
		var pending = rules.seats[seat].pending
		if pending == null or not Catalog.card(pending.type).has("choice"): return
		var two_way: bool = str(Catalog.card(pending.type).choice) in ["adjust", "parity"]
		if two_way and value not in [0, 1] or not two_way and (value < 0 or value > 19): return
		pending.choice = value
	elif action_name == "use":
		var pending = rules.seats[seat].pending
		if pending == null: return
		var held: int = player.pending_slot
		var result: Dictionary = _use(seat, pending.type, value)
		if result.is_empty(): return
		_after_use(player, seat, result)
		# 내 차례에 쓰면 바로 다트를 든다(Q 를 안 눌러도 던질 수 있게, 또 쓰려면 휠). 남의 차례에는 옆 카드를 계속 든다(2026-12-19).
		if not player.is_bot and controller.state.active_player() != player:
			_lift_near(seat, held)
	else: return
	_sync()
	controller._publish()

## 공유 손패 번호 index(없으면 맨 끝) 카드를 꺼내 든다. 손패가 비었으면 아무것도 들지 않는다.
func _lift_near(seat: int, index: int) -> void:
	var occupied: Array[int] = []
	for slot in range(Rules.HAND_SLOTS):
		if rules.seats[seat].slots[slot] != null: occupied.append(slot)
	if not occupied.is_empty():
		rules.lift(seat, occupied[clampi(index, 0, occupied.size() - 1)], controller._now())


## 쓴 카드를 킬로그에 적고 바로 건다. 쓰는 순간 끝나는 카드는 Actions.apply 가 처리하고, 랜덤 카드는 다른 카드를 대신 쓴다.
func _after_use(player: MatchPlayer, seat: int, result: Dictionary) -> void:
	var effect = result.effect
	var data: Dictionary = Catalog.card(result.card.type)
	# 화면 · 조작 방해 카드는 차례를 기다리지 않고 바로 켠다(CardCatalog.AT_ONCE_EFFECTS).
	# [카드 조합 테스트] 차례가 넘어가지 않으므로 기다리는 봇에게 건 "차례 동안" 카드도 바로 켠다(몸짓을 보려고).
	if (controller.card_test_active or Catalog.starts_at_once(int(result.card.type))) and effect.timing == Catalog.Timing.TURN and effect.state == Rules.EffectState.QUEUED:
		effect.state = Rules.EffectState.ACTIVE
	var card_text: String = str(data.big)
	if int(data.timing) == Catalog.Timing.INSTANT and str(data.effect) != "random_card":
		var said: String = actions.apply(effect, player.peer_id, peers[effect.target] if effect.target >= 0 else 0)
		if not said.is_empty(): card_text += " · " + said
	elif data.has("value_names") or str(data.effect) == "parity":
		card_text += " · " + str(effect.label)
	if result.has("wiped"):
		card_text += " · 모든 카드 효과 초기화"
		_wipe_board()
	# 그냥 카드를 쓴 줄("played")은 화면이 카드 알림·효과 아이콘으로 보여 주므로 킬로그에 띄우지 않는다(ui/kill_feed.gd).
	# 쓰는 순간 결과가 나오는 카드·무작위 값·판 초기화는 다른 곳에 안 보이므로 "card" 로 남긴다(2026-12-03 HUD 시안).
	var plain: bool = card_text == str(data.big)
	# 대상 없는 카드(지뢰 포함 — 누구든 밟는다)는 이름을 적지 않는다.
	var aimed: int = 0 if Catalog.reach(int(result.card.type)) == Catalog.Reach.NONE else peers[effect.target]
	controller.add_feed(controller.feed_entry("played" if plain else "card", player, card_text, controller.state.find_player(aimed)))
	# [2026-12-17 고친 뒤] 모든 화면에 "누가 누구에게 무슨 카드" — 물건이 날아가는 연출(card_world.gd) · 카드 더미(ui/card_alert.gd).
	controller.announce_card({"caster": player.peer_id, "target": aimed, "type": int(result.card.type), "text": card_text})
	# 기다리는 사람에게 붙인 카드는 지금 판을 바꾸지 않는다(그 사람 차례에 begin_dart_turn 이 켠다).
	if peers[effect.target] == controller.state.active_player().peer_id: _apply_now(effect)
	if str(data.effect) == "random_card":
		_random_card(player, seat)


## 랜덤 카드: 지금 쓸 수 있는 카드 중 무작위 한 장을 내 손에 잠깐 쥐여 바로 쓴다(값·대상도 무작위).
## 쓸 수 있는 것을 못 찾으면 꽝(카드만 사라진다).
func _random_card(player: MatchPlayer, seat: int) -> void:
	var skip: Array[String] = ["random_card", "nullify", "retry"]
	var types: Array[int] = []
	for type in range(Catalog.count()):
		if Catalog.is_available(type) and str(Catalog.card(type).effect) not in skip: types.append(type)
	for attempt in range(12):
		var type: int = types[_random.randi_range(0, types.size() - 1)]
		var target: int = default_target(type, player.peer_id)
		var free: Array[int] = rules.empty_slots(seat)
		if free.is_empty(): return
		var card = rules.new_card(type)
		rules.place(seat, free[0], card)
		rules.lift(seat, free[0], controller._now())
		var result: Dictionary = _use(seat, type, target)
		if not result.is_empty():
			controller.add_feed(controller.feed_entry("card", player, "랜덤 카드 → %s" % Catalog.card(type).name))
			_after_use(player, seat, result)
			return
		rules._remove_card(seat, card)
	controller.add_feed(controller.feed_entry("card", player, "랜덤 카드 · 꽝!"))


## 사람이 겨누지 않고 쓰는 카드(봇 · 랜덤 카드)의 대상: 좋은 카드는 나, 방해 카드는 지금 던지는 사람(나면 다른 사람).
func default_target(type: int, caster: int) -> int:
	var active: MatchPlayer = controller.state.active_player()
	match Catalog.reach(type):
		Catalog.Reach.BOARD: return active.peer_id
		Catalog.Reach.NONE: return caster
		Catalog.Reach.OTHERS: return _default_pick(caster)
	match str(Catalog.card(type).effect):
		"swap_turn": return caster
		"skip_turn":
			var next: MatchPlayer = Actions.next_player(controller.state)
			return next.peer_id if next.peer_id != caster else _default_pick(caster)
	return caster if Catalog.helps_target(type) else _default_pick(caster)


## 방해 카드의 기본 대상: 지금 던지는 사람(내가 던지는 중이면 다른 사람 중 무작위).
func _default_pick(caster: int) -> int:
	var active: MatchPlayer = controller.state.active_player()
	if active != null and active.peer_id != caster: return active.peer_id
	var others: Array[int] = []
	for player in controller.state.players:
		if player.peer_id != caster: others.append(player.peer_id)
	return others[_random.randi_range(0, others.size() - 1)] if not others.is_empty() else 0


## value = 카드가 날아갈 사람(peer ID, 손님이 보낸 값이라 여기서 다시 검사한다). 과녁 카드와 대상 없는 카드는 value 를 보지 않는다.
## 카드별 사용 조건은 Actions.context_problem — 화면 안내와 같은 함수다.
func _use(seat: int, type: int, value: int) -> Dictionary:
	var target: int = peers.find(value)
	match Catalog.reach(type):
		Catalog.Reach.BOARD: target = peers.find(controller.state.active_player().peer_id)
		Catalog.Reach.NONE: target = seat
	if target < 0 or controller.state.find_player(peers[target]) == null:
		return {}
	if not Actions.context_problem(type, peers[seat], controller.state, peers[target]).is_empty():
		return {}
	if not duplicate_reason(type, modifiers(peers[target]), peers[seat]).is_empty():
		return {}
	# 몸에 닿아야 하는 카드(속박 · 끌어당기기 · 태클 · 카드 던지기)는 닿지 않으면 손에 남는다.
	if not _in_reach(type, peers[seat], peers[target]):
		return {}
	# 지뢰는 앞에 심을 빈 바닥이 없으면 손에 남는다.
	if str(Catalog.card(type).effect) == "mine" and controller.card_world.is_valid() and not bool(controller.card_world.call("can_plant", {"peer_id": peers[seat]})):
		return {}
	return rules.use(seat, target, controller._now())


## 몸에 닿아야 하는 카드가 지금 그 사람에게 닿는가(거리 · 벽). 다른 카드와 화면 없는 규칙 시험은 언제나 참.
func _in_reach(type: int, caster: int, target: int) -> bool:
	return not bool(Catalog.card(type).get("aim", false)) or not controller.card_world.is_valid() \
		or bool(controller.card_world.call("can_hit", {"peer_id": caster, "target": target, "kind": str(Catalog.card(type).effect)}))


## 화면 안내와 방장 검증이 같은 중복 조건을 쓴다. 거절해도 손패는 소모하지 않는다.
## 2026-11-22 협동 시너지를 없앴다: 같은 효과는 대상에게 한 번만 걸린다 — 누가 쓰든 두 번째는 여기서 막힌다.
## 셋째 인자는 예전에 "내가 이미 참여했나"를 가렸다. 지금은 보지 않지만 부르는 쪽을 바꾸지 않으려고 남겨 둔다.
static func duplicate_reason(type: int, effects: Dictionary, _source_peer: int = 0) -> String:
	var kind: String = str(Catalog.card(type).effect)
	var mod: String = str(Catalog.card(type).get("mod", ""))
	if kind in effects.get("active_kinds", []) or (not mod.is_empty() and mod in effects.get("active_mods", [])):
		return "이미 걸려 있어요 · 다른 카드를 선택하세요"
	if kind == "reverse" and effects.get("reverse_axes", Vector2.ONE) != Vector2.ONE:
		return "이미 걸려 있어요 · 다른 카드를 선택하세요"
	return "이미 걸려 있어요 · 다른 카드를 선택하세요" if kind in NON_STACKING_KINDS and bool(effects.get(kind, false)) else ""

## 쓰는 순간 바로 건다: 숫자 섞기는 과녁을 지금 섞고, 날아가는 다트에 걸린 궤적 카드는 꽂히는 자리를 다시 계산한다.
## 점수 카드는 꽂히는 순간 계산(landing_points·score)이라 따로 할 일이 없다.
## 머신 효과(셔터·회전·분리)는 지금 시각을 시작으로 적어 둔다 — 꽂히는 순간 그 시각의 모양으로 판정한다.
func _apply_now(effect) -> void:
	var thrower: MatchPlayer = controller.state.active_player()
	if thrower == null: return
	thrower.layout.apply_card_change(effect.kind, effect.choice, _random)
	_refresh_live()
	if effect.kind == "lock_scores":
		_round_overrides = thrower.layout.overrides.duplicate()
		for player in controller.state.players: player.layout.overrides = _round_overrides.duplicate()
	if effect.kind in CHAOS_KINDS: _start_chaos(effect.kind)
	if effect.kind in FLIGHT_KINDS and controller.state.phase == MatchState.Phase.FLIGHT: controller.redirect_flight()

## 무효(×0) = 판 초기화(2026-11-30). 규칙 쪽 효과는 RoundRules.use 가 NULLIFIED 로 바꿨고, 여기서는 경기 쪽 흔적을 지운다:
## 모든 사람의 과녁(숫자 섞기·점수 랜덤·고정·봉쇄·먹물) · 머신 효과 · 바닥에 깔린 지뢰 · 점프 예약 · 지금 걸린 속박/끌려감.
## 이미 끝난 결과(점수·손패·차례 순서·줄어든 시간)는 되돌리지 않는다. 날아가는 다트는 꽂히는 자리를 다시 계산한다.
func _wipe_board() -> void:
	controller.state.mines.clear()
	actions.skips.clear()
	actions.timer_cuts.clear()
	_round_overrides.clear()
	for player in controller.state.players:
		player.layout.reset()
	if controller.card_world.is_valid():
		controller.card_world.call("release_all", {})
	_refresh_live()
	if controller.state.phase == MatchState.Phase.FLIGHT:
		controller.redirect_flight()


## 규칙 쪽 효과 말고 경기 쪽에 남은 카드 흔적이 있는가(무효를 쓸 수 있는지, MatchRules.has_wipeable).
func _has_board_traces() -> bool:
	if not controller.state.mines.is_empty() or not actions.skips.is_empty() or not actions.timer_cuts.is_empty():
		return true
	return controller.card_world.is_valid() and bool(controller.card_world.call("holding", {}))


## 머신 효과 하나를 켠다. 이미 켜진 효과를 또 쓰면 시작 시각은 그대로(모양이 덜컥 튀지 않게) 두고 카드만 소모된다.
func _start_chaos(kind: String) -> void:
	if _chaos_from.has(kind): return
	_chaos_from[kind] = controller._now()
	if kind == "spin": _spin_direction = -_spin_direction
	if kind == "cover": _cover_side = -1 if _random.randf() < 0.5 else 1
	# 방장이 시전마다 한 번 결정한다. 클라이언트와 비행 중 예측은 같은 경계를 쓴다.
	if kind == "vertical": _seams.x = -1 if _random.randf() < 0.5 else 1
	if kind == "horizontal": _seams.y = -1 if _random.randf() < 0.5 else 1
	if kind == "move": _move_direction = Vector2.from_angle(_random.randf_range(0, TAU))

## 카드가 걸리거나 무효(×0)로 풀린 뒤 "지금 걸린 효과"에 머신·링을 맞춘다: 풀린 머신 효과는 끄고, 링 두께는 던지는 사람 효과대로.
func _refresh_live() -> void:
	var thrower: MatchPlayer = controller.state.active_player()
	if thrower == null: return
	var mods: Dictionary = modifiers(thrower.peer_id)
	for kind: String in CHAOS_KINDS:
		if _chaos_from.has(kind) and not bool(mods.get(kind, false)): _chaos_from.erase(kind)
	if not is_equal_approx(float(mods.get("board_scale", 1.0)), 1.0):
		_start_chaos("board_zoom")
	else:
		_chaos_from.erase("board_zoom")
	thrower.layout.ring_scale = float(mods.get("ring_scale", 1.0))


## 공개용: 켜진 머신 효과마다 "걸린 지 몇 초"(방장 시계) + 회전 방향. MatchController._publish 가 스냅샷에 싣는다.
func chaos_ages() -> Dictionary:
	var now: float = controller._now()
	var active := controller.state.active_player()
	var active_mods: Dictionary = modifiers(active.peer_id) if active != null else {}
	var ages: Dictionary = {"vertical_sign": _seams.x, "horizontal_sign": _seams.y, "dir": _spin_direction, "cover_side": _cover_side, "move_dir": _move_direction, "scale": float(active_mods.get("board_scale", 1.0))}
	for kind: String in _chaos_from:
		ages[kind] = now - float(_chaos_from[kind])
	return ages

## 방장이 보는 지금 과녁 모양(BoardChaos.pose). 점수 판정과 방장 화면이 같이 쓴다.
func shape_now(elapsed: float = 0.0) -> Dictionary:
	return BoardChaos.from_ages(chaos_ages(), elapsed)


func begin_dart_turn() -> void:
	var active: MatchPlayer = controller.state.active_player()
	if active == null: return
	var seat: int = peers.find(active.peer_id)
	rules.begin_turn(rules.order.find(seat))
	# 내 차례가 오면 카드를 내리고 다트를 든다(2026-12-19 기본값 — Q 로 다시 카드).
	if not active.is_bot: rules.lower(seat)
	var mods: Dictionary = rules.dart_modifiers(seat)
	active.layout.reset()
	active.layout.overrides = _round_overrides.duplicate()
	active.layout.ring_scale = float(mods.get("ring_scale", 1.0))
	if mods.shuffle: active.layout.numbers.shuffle()
	# 머신은 차례마다 제자리에서 시작한다. 차례 시작에 켜지는 효과(미리 걸어 둔 "차례 동안" 카드)는 지금부터 움직인다.
	_chaos_from.clear()
	if not is_equal_approx(float(mods.get("board_scale", 1.0)), 1.0): _start_chaos("board_zoom")
	for kind in CHAOS_KINDS:
		if bool(mods.get(kind, false)): _start_chaos(kind)
	for player in controller.state.players:
		if player.is_bot:
			_bot_plans[player.peer_id] = controller._now() + _random.randf_range(BOT_THINK_SECONDS.x, BOT_THINK_SECONDS.y) if _random.randf() < BOT_USE_CHANCE else -1.0
	_sync()

## 방장 매 프레임(다트 턴 중): 봇이 꺼내 든 카드는 준비되면 쓰고, 정해 둔 시각이 되면 한 장을 꺼낸다.
func tick_bots() -> void:
	var now: float = controller._now()
	var thrower: MatchPlayer = controller.state.active_player()
	if thrower == null: return
	for player in controller.state.players:
		if not player.is_bot: continue
		var seat: int = peers.find(player.peer_id)
		var pending = rules.seats[seat].pending
		var plan: float = float(_bot_plans.get(player.peer_id, -1.0))
		var reset: int = _bot_nullify(player)
		if pending != null:
			if rules.is_ready(seat, now): _bot_use(player, seat, pending.type)
		elif player == thrower and reset >= 0 and _hurt_by_others(seat):
			action(player.peer_id, "select", reset)
		elif plan >= 0.0 and now >= plan:
			_bot_plans[player.peer_id] = -1.0
			# 내 차례 = 나를 돕는 카드, 남의 차례 = 방해 카드(던지는 사람에게)와 언제 써도 좋은 나를 돕는 카드(CASTER).
			var index: int = _bot_card(player, [Catalog.Target.SELF, Catalog.Target.CASTER, Catalog.Target.ALL] if player == thrower else [Catalog.Target.OPPONENT, Catalog.Target.ALL, Catalog.Target.PICK, Catalog.Target.CASTER])
			if index >= 0:
				action(player.peer_id, "select", index)
				var picked = rules.seats[seat].pending
				if picked != null and Catalog.card(picked.type).has("choice"):
					picked.choice = _random.randi_range(0, 1 if str(Catalog.card(picked.type).choice) in ["adjust", "parity"] else 19)

## 봇 손패에서 대상 종류(targets)가 맞는 카드 하나의 번호(무작위). 없으면 -1.
func _bot_card(player: MatchPlayer, targets: Array) -> int:
	var found: Array[int] = []
	for index in range(player.hand.size()):
		var type: int = player.hand[index]
		if int(Catalog.card(type).target) not in targets: continue
		# 봇이 고르지 않는 것: 지금 쓸 수 없는 카드, 남의 차례의 재도전(이미 던졌으면 헛되다), 몸에 닿아야 하는데 닿지 않는 카드.
		# 2026-12-21: 전에는 겨누는 카드(카드 던지기 · 속박 · 끌어당기기 · 태클)를 아예 고르지 않아 혼자 하면 그 카드가 쓰이는 모습을 볼 수 없었다.
		# 무효는 따로 고른다(_bot_nullify — 나에게 남이 건 효과가 있을 때만).
		if str(Catalog.card(type).effect) == "nullify": continue
		if str(Catalog.card(type).effect) == "retry" and player != controller.state.active_player(): continue
		var target: int = default_target(type, player.peer_id)
		if not Actions.context_problem(type, player.peer_id, controller.state, target).is_empty(): continue
		if not _in_reach(type, player.peer_id, target): continue
		if duplicate_reason(type, modifiers(target), player.peer_id).is_empty():
			found.append(index)
	return found[_random.randi_range(0, found.size() - 1)] if not found.is_empty() else -1

## 봇 손패의 무효(×0) 번호. 없거나 지금 지울 효과가 없으면 -1.
func _bot_nullify(player: MatchPlayer) -> int:
	var index: int = player.hand.find(Catalog.type_of(MatchController.NULLIFY_ID))
	if index < 0 or not Actions.context_problem(player.hand[index], player.peer_id, controller.state).is_empty(): return -1
	return index

## 봇이 무효로 판을 초기화할 만한가 = 남이 나에게 건 카드 효과가 지금 걸려 있다.
func _hurt_by_others(seat: int) -> bool:
	for effect in rules.effects:
		if effect.target == seat and effect.source != seat and rules.wipeable(effect): return true
	return false

## 준비된 봇 카드를 쓴다. 못 썼으면(이미 걸린 효과·무효로 지울 효과가 사라짐 등) 내려놓는다.
func _bot_use(player: MatchPlayer, seat: int, type: int) -> void:
	action(player.peer_id, "use", default_target(type, player.peer_id))
	if rules.seats[seat].pending != null:
		rules.lower(seat)
		_sync()
		controller._publish()

func end_dart_turn() -> void:
	rules.end_turn()
	_chaos_from.clear()
	_sync()


## 라운드나 경기가 끝났다: 이미 던진 사람에게 켜져 있던 방해 카드를 끈다(테이블로 모이는 동안과 결과 화면에서는 방해하지 않는다).
func end_round() -> void:
	for effect in rules.effects:
		if effect.timing == Catalog.Timing.TURN and effect.state == Rules.EffectState.ACTIVE:
			effect.state = Rules.EffectState.EXPIRED
	_sync()


func take_retry(peer_id: int) -> bool:
	var seat: int = peers.find(peer_id)
	return seat >= 0 and rules.take_retry(seat)

## 몸으로 막은 사람에게 주는 방해 성공 보상(계산은 RoundRules.disrupt). 점수판까지 맞추고
## 킬로그 뒤에 붙일 짧은 글자를 돌려준다.
func disrupt(peer_id: int) -> String:
	var seat: int = peers.find(peer_id)
	var player: MatchPlayer = controller.state.find_player(peer_id)
	if seat < 0 or player == null:
		return ""
	var reward: Dictionary = rules.disrupt(seat)
	rules.penalize_thrower(peers.find(controller.state.active_player().peer_id))
	player.score = rules.seats[seat].score
	_sync()
	if str(reward.kind) != "score":
		return " · 이번 라운드 약한 어지러움"
	var mark: String = "+"
	return " · 방해 성공 %s%d점" % [mark, int(reward.amount)]

## [개발자 모드] 손패와 상관없이 카드 한 장을 바로 쓴다(방장 전용 치트, ui/settings_panel.gd 의 카드 시험대).
## 진짜 사용 경로(_use → _after_use)를 그대로 지나므로 시험대에서 본 것이 경기에서 보는 것과 같다.
## 돌려주는 글자: 빈 글자 = 썼음, 아니면 못 쓴 이유.
## target_peer 0 = 지금 던지는 사람(나에게 못 쓰는 카드를 던지는 사람이 쓰면 다른 사람).
func developer_play(peer_id: int, type: int, target_peer: int) -> String:
	var seat: int = peers.find(peer_id)
	var player: MatchPlayer = controller.state.find_player(peer_id)
	if seat < 0 or player == null:
		return "그 사람이 경기에 없습니다"
	if controller.state.phase not in [MatchState.Phase.AIMING, MatchState.Phase.FLIGHT]:
		return "다트 턴(조준·비행) 중에만 쓸 수 있습니다"
	var free: Array[int] = rules.empty_slots(seat)
	if free.is_empty():
		rules._remove_card(seat, rules.seats[seat].slots[0])
		free = rules.empty_slots(seat)
	var card = rules.new_card(type)
	rules.place(seat, free[0], card)
	rules.lift(seat, free[0], controller._now())
	if target_peer == 0:
		target_peer = _default_pick(peer_id) if Catalog.reach(type) == Catalog.Reach.OTHERS else controller.state.active_player().peer_id
	var result: Dictionary = _use(seat, type, target_peer)
	if result.is_empty():
		rules._remove_card(seat, card)
		_sync()
		controller._publish()
		return "지금은 조건이 안 맞아요(차례·대상·이미 걸려 있음)"
	_after_use(player, seat, result)
	_sync()
	controller._publish()
	return ""


## [개발자 모드] 카드 한 장을 손패에 넣고 꺼내 든다(쓰지는 않는다). 직접 조준·선택하는 카드(CardCatalog.player_picks)를
## 시험할 때 쓴다 — 창을 닫고 사람을 겨누거나 값을 고른 뒤 클릭으로 진짜 사용 경로를 지난다. 손패가 가득이면 첫 칸을 비운다.
func developer_hold(peer_id: int, type: int) -> String:
	var seat: int = peers.find(peer_id)
	if seat < 0 or controller.state.find_player(peer_id) == null:
		return "그 사람이 경기에 없습니다"
	if controller.state.phase not in [MatchState.Phase.AIMING, MatchState.Phase.FLIGHT]:
		return "다트 턴(조준·비행) 중에만 쓸 수 있습니다"
	rules.lower(seat)
	var free: Array[int] = rules.empty_slots(seat)
	if free.is_empty():
		rules._remove_card(seat, rules.seats[seat].slots[0])
		free = rules.empty_slots(seat)
	rules.place(seat, free[0], rules.new_card(type))
	rules.lift(seat, free[0], controller._now())
	_sync()
	controller._publish()
	return ""


## [개발자 모드] 점수를 직접 바꾼다. 규칙 쪽 점수판도 같이 맞춘다.
func developer_set_score(peer_id: int, points: int) -> void:
	var seat: int = peers.find(peer_id)
	var player: MatchPlayer = controller.state.find_player(peer_id)
	if seat < 0 or player == null:
		return
	rules.seats[seat].score = points
	player.score = points


## [개발자 모드] 지금 걸려 있는 카드 효과를 전부 지운다(과녁 모양도 기본으로).
func developer_clear_effects() -> void:
	rules.effects.clear()
	for player in controller.state.players:
		player.layout.reset()
	_chaos_from.clear()
	_sync()


func modifiers(peer_id: int) -> Dictionary:
	var seat: int = peers.find(peer_id)
	if seat < 0: return {}
	var mods: Dictionary = rules.dart_modifiers(seat)
	# 중복 검사(duplicate_reason)용: 지금 이 사람에게 걸린 효과 이름·"mod" 이름.
	var kinds: Array[String] = []
	var mod_names: Array[String] = []
	for effect in rules.effects:
		if effect.target != seat or effect.state not in [Rules.EffectState.QUEUED, Rules.EffectState.ACTIVE]: continue
		kinds.append(str(effect.kind))
		var mod: String = str(Catalog.card(effect.card_type).get("mod", "")) if effect.card_type >= 0 else ""
		if not mod.is_empty(): mod_names.append(mod)
		# 차례를 기다리는 사람에게 걸린 바람: 몸 둘레에 미리 보이는 바람의 방향(card_motion.gd blowing). 걸렸을 때만 보낸다.
		if effect.kind == "wind" and effect.state == Rules.EffectState.QUEUED: mods["push_waiting"] = effect.push
	mods["active_kinds"] = kinds
	mods["active_mods"] = mod_names
	return mods


## 꽂히는 순간의 과녁(숫자 섞기·셔터·회전·분리)으로 기본 점수를 다시 센다. 날아가는 중에 쓴 과녁 카드도 그 다트에 걸린다.
## 벽·바닥(정규화 좌표 99)은 과녁 밖이라 0점이다. 판정 순서는 BoardChaos.locate(셔터 → 회전 → 조각).
func landing_points(hit: Dictionary) -> int:
	var player: MatchPlayer = controller.state.active_player()
	var mods: Dictionary = modifiers(player.peer_id)
	# 꽂히는 시각(비행 끝 _phase_end)의 모양으로 센다 — 방장 프레임이 조금 늦게 와도 비행 계산·화면과 같은 순간이다.
	var shape: Dictionary = shape_now(minf(0.0, controller._phase_end - controller._now()) if controller.state.phase == MatchState.Phase.FLIGHT else 0.0)
	# 관통 다트는 셔터를 뚫는다(MatchController._solve 도 셔터 앞면에 박지 않는다).
	shape.cover = bool(mods.get("cover", false)) and not bool(mods.get("pierce", false))
	var total: int = 0
	var sectors: Array[int] = []
	for flight: Dictionary in hit.get("flights", [hit]):
		var aim := Vector2(float(flight.x), float(flight.y))
		# 방장이 날개에 실제로 부딪힌 발은 착탄면 전체가 셔터다. 큰 다트의 면적 표본도 그 뒤로 새지 않는다.
		if bool(flight.get("shutter_hit", false)) or bool(flight.get("infill_hit", false)): continue
		# [2026-12-15 "점수 날 자리에 박혔는데 안 쳐준다"] 다트가 붙을 자리 = 점수를 센 바로 이 모양에서 되돌린 원래 판 좌표.
		# 화면은 다트가 꽂힌 프레임의 판 모양으로 조각을 골라서, 판이 도는 중엔 한두 프레임 차이로 옆 칸 조각에 붙곤 했다
		# (끊김 흉내 시험 240발 중 29발). 모든 화면이 이 좌표로 다시 붙인다(GameView._settle_board_darts → BoardView.pin_at).
		var stuck: Vector2 = BoardChaos.locate(aim, shape, BoardView.BoardArt.BACKING_RATIO)
		flight["on_board"] = stuck.is_finite()
		if stuck.is_finite(): flight["board_at"] = stuck
		var region: int = BoardScorer.region_at(BoardChaos.locate(aim, shape), player.layout.ring_scale)
		if bool(mods.get("large", false)):
			var area: Dictionary = BoardChaos.area_result(aim, shape, player.layout, _random)
			region = int(area.region)
		var points: int = player.layout.region_score(region)
		total += points
		if region >= 0 and region < 80:
			sectors.append(region / 4)
		# 좌표 고정 카드가 다시 노릴 자리 = 마지막으로 과녁(판 위)에 꽂힌 곳.
		if region >= 0: last_landing = aim
	hit["hit_sectors"] = sectors
	return total

func score(base: float, hit: Dictionary = {}) -> Dictionary:
	var player: MatchPlayer = controller.state.active_player()
	var seat: int = peers.find(player.peer_id)
	var hit_sectors: Array[int] = []
	hit_sectors.assign(hit.get("hit_sectors", []))
	var result: Dictionary = rules.resolve_dart(seat, base, hit_sectors, player.layout)
	var outcome: Dictionary = rules.apply_points(seat, float(result.points))
	player.score = rules.seats[seat].score
	result.merge(outcome)
	# 가로채기·반띵: 카드 쓴 사람에게 점수를 넘긴다. 그쪽이 목표 점수에 닿으면 그 사람이 이긴다.
	# taken = 이 발에서 뺏긴 점수 합(점수 팝업 "-20 TAKEN" — GameView._show_score_popup).
	result["taken"] = 0.0
	for transfer: Dictionary in result.get("transfers", []):
		result.taken = float(result.taken) + float(transfer.points)
		var taker: MatchPlayer = controller.state.find_player(peers[int(transfer.seat)])
		var gained: Dictionary = rules.give_points(int(transfer.seat), float(transfer.points))
		if taker != null:
			taker.score = rules.seats[int(transfer.seat)].score
			controller.add_feed(controller.feed_entry("card", taker, "%.1f점 가져감" % float(transfer.points), player))
		if bool(gained.get("win", false)): result.win = true
	_sync()
	return result


func _sync() -> void:
	for player in controller.state.players:
		var seat: int = peers.find(player.peer_id)
		player.hand.clear()
		for card in rules.seats[seat].slots:
			if card != null: player.hand.append(card.type)
		var pending = rules.seats[seat].pending
		player.pending_card = pending.type if pending != null else -1
		# 규칙 칸 번호(빈 칸 포함) → 압축된 hand 번호.
		var raw: int = rules.slot_of(seat, pending) if pending != null else -1
		player.pending_slot = -1
		if raw >= 0 and raw < Rules.HAND_SLOTS:
			player.pending_slot = rules.seats[seat].slots.slice(0, raw).filter(func(card) -> bool: return card != null).size()
		player.card_effects = modifiers(player.peer_id)
		player.card_effects["details"] = _effect_details(seat)
		player.card_effects["used_cards"] = _used_cards(seat)
		player.card_effects["effect_icons"] = _effect_icons(seat)
		player.card_effects["choice"] = pending.choice if pending != null else -1
		player.card_effects["retry_used"] = rules.seats[seat].retry_used
		player.card_effects["extra_turn"] = rules.seats[seat].extra_turn
		# 무효(×0)로 지울 카드 효과가 판에 있는가(모두 같은 값, 2026-11-30) · 좌표 고정 가능.
		player.card_effects["nullify_ready"] = rules.has_wipeable()
		player.card_effects["repeat_ready"] = last_landing.is_finite()


## 이번 라운드에 seat 가 쓴 카드, 쓴 순서대로 Vector2i(카드 번호, UsedCard 상태). HUD 카드 알림(ui/card_alert.gd)이 늘어난 장수로 새 카드를 안다.
## 2026-11-28 A 보완안: 예전 '적용 중' 카드 줄(지금 던지는 사람에게 걸린 카드)을 이 기록으로 합쳤다 — 걸려 있는 카드는 LIVE 로 밝게 보인다.
## 카드를 실제로 쓴 기록 = RoundRules.use() 가 uid 를 매긴 효과다. 몸 명중 어지러움·모두 어지러움 나눔은
## uid 가 0 이고, 투척자 벌칙(hit_penalty)은 카드가 아니라 뺀다. rules.effects 는 begin_round 에서 비우므로 기록도 라운드 단위다.
func _used_cards(seat: int) -> Array[Vector2i]:
	var used: Array[Vector2i] = []
	for effect in rules.effects:
		if effect.source != seat or effect.uid <= 0 or effect.kind == "hit_penalty":
			continue
		var status: int = UsedCard.SPENT
		if effect.state == Rules.EffectState.NULLIFIED:
			status = UsedCard.NULLIFIED
		elif effect.state in [Rules.EffectState.QUEUED, Rules.EffectState.ACTIVE]:
			status = UsedCard.LIVE
		used.append(Vector2i(effect.card_type, status))
	return used


## seat 에게 지금 걸려 있는 카드 효과 — 화면 오른쪽 위 효과 아이콘(ui/effect_icons.gd, 2026-12-03 HUD 시안).
## 한 장 = {uid, card, from(건 사람의 의자 자리 = MatchPlayer.seat), timing, label}.
## 고리에 남은 칸은 화면이 경기 상태(남은 다트·차례 번호)로 센다 — 다트마다 스냅샷을 다시 만들지 않아도 된다.
func _effect_icons(seat: int) -> Array[Dictionary]:
	var icons: Array[Dictionary] = []
	for effect in rules.effects:
		if effect.target != seat or effect.card_type < 0 or effect.uid <= 0:
			continue
		# 기다리는 사람에게 붙은 투척 카드(차례 동안, 아직 안 켜짐)도 보여 준다(2026-12-19).
		var queued: bool = effect.timing in [Catalog.Timing.NEXT_DART, Catalog.Timing.TURN] and effect.state == Rules.EffectState.QUEUED
		var running: bool = effect.timing in [Catalog.Timing.TURN, Catalog.Timing.ROUND] and effect.state == Rules.EffectState.ACTIVE
		if not queued and not running:
			continue
		var data: Dictionary = Catalog.card(effect.card_type)
		var caster: MatchPlayer = controller.state.find_player(peers[effect.source]) if effect.source >= 0 and effect.source < peers.size() else null
		icons.append({"uid": effect.uid, "card": effect.card_type, "from": caster.seat if caster != null else -1,
			"timing": effect.timing, "label": str(effect.label) if _shows_value(effect) else str(data.name)})
	return icons


## 이 효과는 카드 이름 대신 실제 값(+12 · ×2 · −5 · 바람 → · 괴물 목소리 …)으로 보여 준다 — 쓰는 순간 값이 정해지는 카드.
## 2026-12-03 사용자 요청: 연산 카드를 쓰면 "×2 가 됐다, +10 이다"를 알 수 있게.
func _shows_value(effect) -> bool:
	return effect.kind in ["math", "random_math", "precision", "wind", "body_dizzy", "hit_penalty", "parity"] 		or (effect.card_type >= 0 and Catalog.card(effect.card_type).has("value_names"))


## 같은 효과는 횟수를 합쳐 실제 유효한 효과와 남은 범위만 공개한다.
func _effect_details(seat: int) -> Array[String]:
	var counts: Dictionary = {}
	for effect in rules.effects:
		if effect.target != seat:
			continue
		var next_dart: bool = effect.timing == Catalog.Timing.NEXT_DART and effect.state == Rules.EffectState.QUEUED
		var turn: bool = effect.timing in [Catalog.Timing.TURN, Catalog.Timing.ROUND] and effect.state == Rules.EffectState.ACTIVE
		var waiting: bool = effect.timing == Catalog.Timing.TURN and effect.state == Rules.EffectState.QUEUED
		if not next_dart and not turn and not waiting:
			continue
		var name: String = str(effect.label) if _shows_value(effect) else str(Catalog.card(effect.card_type).name)
		var key: String = "%s · %s" % [name, "다음 한 발" if next_dart else "차례가 되면" if waiting else ("이번 라운드 끝까지" if effect.timing == Catalog.Timing.ROUND else "이번 차례 끝까지")]
		counts[key] = int(counts.get(key, 0)) + 1
	var lines: Array[String] = []
	for key: String in counts:
		lines.append(key + (" ×%d" % counts[key] if counts[key] > 1 else ""))
	if not _round_overrides.is_empty() and not lines.any(func(line: String) -> bool: return line.begins_with("점수 고정")):
		lines.append("점수 고정 · 이번 라운드 끝까지")
	return lines
