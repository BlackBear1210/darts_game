extends Node3D
## F5 경기 카드 충전 라운드의 덱 섞기 · 나눠 주기 연출(2026-10-31 늦은 밤 사용자 요청: "카드를 섞는 효과들이 전부 사라졌다").
## 섞기 모션(정석 리플 · 마술사 · 딜러)과 덱에서 한 장씩 날아가는 나눠 주기는 F6 카드 라운드 시연(game/card_round/)에만 있었고
## F5 경기에는 처음부터 연결된 적이 없었다 → 시연의 ShuffleMotions · CardView 를 그대로 써서 F5 테이블 가운데에 붙인다.
##
## 보이기만 하는 노드다. 규칙 · 타이머 · 네트워크는 그대로다. 스냅샷이 CARDS 단계로 들어오면 각 화면이 스스로 재생한다.
##   - 섞는 방식은 match_id · 라운드로 정한다 → 싱글 · 멀티 모든 화면에서 같은 방식이 보인다(따로 보내지 않음).
##   - 이번에 새로 받은 카드는 매트(SeatCards)에서 숨겼다가, 덱에서 날아와 닿는 순간 뒤집히며 보인다.
##   - 쓴 카드가 덱으로 돌아오는 모습(drop_in) → 섞기 → 한 바퀴에 한 사람 한 장씩 나눠 주기 순서는 시연과 같다.
##   - MatchCards.VIEW_SECONDS(5초) 안에 끝나도록 섞기는 SHUFFLE_SECONDS 에 맞춰 빠르게 돈다. 다트 단계가 먼저 오면 바로 마무리한다.
## 2026-11-08 사용자 지적 "카드가 섞이며 한 장씩 손에 들어오는 게 아니라 한 번에 들어온다":
##   예전에는 내 손패(왼쪽 아래 1인칭 부채)와 남이 든 부채가 스냅샷이 오자마자 7장 다 보였다(매트만 한 장씩).
##   → 새 카드는 덱에서 날아와 닿을 때까지 손 부채에서도 숨긴다. 닿을 때마다 dealt 신호 → GameView 가 그 칸만 부채에 넣는다.
##   보이는 손패 = visible_hand(자리, 손패) — 아직 안 닿은 칸은 -1. 다트 단계가 먼저 오면(_finish) 모두 한 번에 보인다.

const CardView = preload("res://game/card_round/cards/card_view.gd")
const ShuffleMotions = preload("res://game/card_round/cards/shuffle_motions.gd")
const TableCards = preload("res://game/card_round/cards/table_cards.gd")
const Sfx = preload("res://art/audio/sfx.gd")

## [2026-12-04 요청 ⑨ "카드 섞는 모션도 좀 더 크게"] 덱 연출 전체(카드 크기 · 섞기 동작 폭 · 떨어지는 자리)를 덱 가운데를 축으로
## 이 배율만큼 키운다. 이 노드 하나를 키우는 방식이라 shuffle_motions.gd(F6 시연과 같이 쓰는 동작)는 그대로다.
## 나눠 줄 때 목적지(자리 칸, 경기 세계 좌표)는 이 노드 기준으로 바꿔 넘긴다(_deal_one).
const DECK_SCALE: float = 1.35
## 나눠 준 뒤 테이블 가운데에 남는 덱 장수(보이기용 — F5 는 덱이 끝없이 다시 뽑는 방식이라 실제 장수가 없다).
const DECK_REST: int = 20
## 섞기에 쓰는 시간(초). 시연 시간(_shuffle_estimate)이 이보다 길면 그만큼 빠르게 돌린다.
## 돌아옴 0.6 + 섞기 1.6 + 나눠 주기(첫 라운드 28장) 1.7 ≈ 3.9초 < 카드 확인 5초.
const SHUFFLE_SECONDS: float = 1.6
## 나눠 주기: 다음 장까지 간격(초) · 한 장 비행 시간(초) · 포물선 높이(m).
const DEAL_GAP: float = 0.05
const DEAL_FLIGHT: float = 0.28
const DEAL_ARC: float = 0.14

## 매트 카드(game/table/seat_cards.gd). 새 카드를 숨겼다가 닿을 때 보인다.
var seat_cards: Node3D
## 덱 더미(아래 → 위).
var _pile: Array = []
## 2026-12-04: 지금 돌고 있는 섞기 수 · 섞는 도중 덱에서 잘라 낸 카드(섞기가 끝날 때까지 숨겨 두었다가 지운다 — _finish).
var _shuffles_running: int = 0
var _retired: Array = []
## 이미 재생한 라운드("match_id:round"). 같은 라운드 스냅샷이 여러 번 와도 한 번만 돈다.
var _played_key: String = ""
## 지난 스냅샷의 자리별 손패. 이번 손패와 견줘 새로 받은 칸을 안다(new_slots).
var _last_hands: Dictionary = {}
## 스냅샷을 한 번이라도 봤는지(늦게 들어온 화면은 첫 스냅샷에서 연출하지 않는다).
var _seen: bool = false
## 지금 도는 연출 번호. 다트 단계가 먼저 오면 번호를 올려 남은 단계를 건너뛴다.
var _run: int = 0
var _playing: bool = false
## 이 화면에서 연출을 시작한 횟수(시험용 — tests/run_deck_show_remote.py).
var played: int = 0
## 아직 덱에서 안 닿은 칸: 자리 → [칸 번호…]. 매트·손 부채가 이 칸을 숨긴다.
var _held: Dictionary = {}

## 카드 한 장이 자리 seat 의 index 칸에 닿았다(-1, -1 = 남은 카드를 한꺼번에 놓았다).
signal dealt(seat: int, index: int)


func _ready() -> void:
	# 덱 가운데(c)는 그대로 두고 둘레만 DECK_SCALE 배: 경기 좌표 = c + (지역 좌표 − c) × 배율.
	var center: Vector3 = _deck_center()
	transform = Transform3D(Basis.from_scale(Vector3.ONE * DECK_SCALE), center - center * DECK_SCALE)


## 스냅샷마다 부른다(GameView._apply_state, seat_cards.show_hands 바로 뒤).
func sync(state: MatchState) -> void:
	if _pile.is_empty():
		_build_pile(DECK_REST)
	var key: String = "%d:%d" % [state.match_id, state.round_number]
	if state.phase == MatchState.Phase.CARDS and key != _played_key:
		_played_key = key
		if _seen:
			var deals: Array[Vector2i] = _new_cards(state)
			if not deals.is_empty():
				_play(state, deals)
	elif state.phase != MatchState.Phase.CARDS and _playing:
		_finish()
	for player in state.players:
		_last_hands[player.seat] = player.hand.duplicate()
	_seen = true


## 새로 받은 카드가 놓인 칸들. 손패는 계열끼리 묶여 놓이므로(CardCatalog.hand_before) 새 카드가 중간에도 끼어든다.
static func new_slots(before: Array, after: Array) -> Array[int]:
	var kept: Array = before.duplicate()
	var fresh: Array[int] = []
	for index in range(after.size()):
		if after[index] in kept: kept.erase(after[index])
		else: fresh.append(index)
	return fresh


## 이번 충전에서 늘어난 칸을 나눠 주는 순서대로: 한 바퀴에 자리마다 한 장씩(Vector2i(자리, 칸)).
func _new_cards(state: MatchState) -> Array[Vector2i]:
	var per_seat: Dictionary = {}
	var seats: Array[int] = []
	for player in state.players:
		var before: Array = _last_hands.get(player.seat, player.hand)
		if player.hand.size() > before.size():
			per_seat[player.seat] = new_slots(before, player.hand)
			seats.append(player.seat)
	seats.sort()
	var plan: Array[Vector2i] = []
	var lap: int = 0
	var added: bool = true
	while added:
		added = false
		for seat in seats:
			var indices: Array = per_seat[seat]
			if lap < indices.size():
				plan.append(Vector2i(seat, int(indices[lap])))
				added = true
		lap += 1
	return plan


## 덱 돌아옴 → 섞기 → 나눠 주기. await 사이마다 _run 이 바뀌었으면(다트 단계 시작) 그만둔다.
func _play(state: MatchState, deals: Array[Vector2i]) -> void:
	_run += 1
	var run: int = _run
	_playing = true
	played += 1
	# 새 카드는 덱에서 닿을 때까지 매트에서 숨긴다.
	var by_seat: Dictionary = {}
	for step in deals:
		var list: Array = by_seat.get(step.x, [])
		list.append(step.y)
		by_seat[step.x] = list
	_held = by_seat.duplicate(true)
	if seat_cards != null:
		for seat: int in by_seat:
			seat_cards.hold(seat, by_seat[seat])
	# 1) 쓴 만큼 카드가 덱으로 돌아온다(위에서 툭툭 떨어진다).
	_drop_in(deals.size())
	await _wait(minf(0.35 + deals.size() * 0.012, 0.6))
	if run != _run: return
	# 2) 섞기: 모든 화면에서 같은 방식(match_id + 라운드).
	var style: int = posmod(state.match_id + state.round_number, ShuffleMotions.STYLE_NAMES.size())
	set_meta("shuffle_speed", maxf(1.0, _shuffle_estimate(style, _pile.size()) / SHUFFLE_SECONDS))
	var faces: Array[int] = []
	for player in state.players:
		faces.append_array(player.hand)
	Sfx.play_at(self, "riffle", _deck_center(), -8.0)
	# 2026-12-04: 섞기에는 덱 복사본을 넘긴다. 섞는 도중 다트 단계가 먼저 시작되면 _finish 가 _pile 을 남는 장수로 자르는데,
	# 예전에는 섞기가 같은 배열을 계속 써서 옛 장수만큼 돌다 "Out of bounds" 오류가 나고, 끝에서 순서를 다시 넣을 때(cards.assign)
	# 지운 카드가 덱에 되살아날 수 있었다. 이제 잘라 낸 카드는 섞기가 끝날 때까지 숨겨 두었다가 지우고(_finish · _free_retired),
	# 끝까지 섞었을 때만 섞인 순서를 받는다.
	var shuffled: Array = _pile.duplicate()
	_shuffles_running += 1
	await ShuffleMotions.play(style, self, shuffled, _deck_center(), TableCards.DECK_YAW, faces)
	_shuffles_running -= 1
	_free_retired()
	if run != _run: return
	_pile.assign(shuffled)
	# 3) 나눠 주기: 덱 맨 위에서 한 장씩 자리 칸으로 날아간다. 닿으면 매트 카드가 뒤집히며 나타난다.
	set_meta("shuffle_speed", 1.0)
	for step in deals:
		if run != _run: return
		_deal_one(step.x, step.y)
		await _wait(DEAL_GAP)
	await _wait(DEAL_FLIGHT)
	if run == _run:
		_playing = false


## 시연 섞기 모션의 대략 시간(초, 1배속). shuffle_motions.gd 의 기다림을 카드 장수 n 으로 더한 값.
static func _shuffle_estimate(style: int, n: int) -> float:
	match style:
		ShuffleMotions.Style.RIFFLE: return 1.64 + 0.04 * n
		ShuffleMotions.Style.MAGICIAN: return 2.75 + 0.104 * n
		_: return 3.99 + 0.014 * n


## 다트 단계가 먼저 시작됐다: 남은 연출을 건너뛰고 매트 카드를 모두 보이고 덱을 반듯하게 쌓는다.
func _finish() -> void:
	_run += 1
	_playing = false
	_held.clear()
	dealt.emit(-1, -1)
	if seat_cards != null:
		seat_cards.release_all()
	while _pile.size() > DECK_REST:
		var extra: Node3D = _pile.pop_back()
		if _shuffles_running > 0:
			# 섞기가 아직 이 카드를 움직이는 중 — 숨겨 두고 섞기가 끝나면 지운다(_free_retired).
			extra.visible = false
			_retired.append(extra)
		else:
			extra.queue_free()
	for i in range(_pile.size()):
		(_pile[i] as Node3D).transform = ShuffleMotions.stack_transform(_deck_center(), TableCards.DECK_YAW, i)


## 덱 맨 위 카드를 자리 seat 의 index 칸으로 날린다.
func _deal_one(seat: int, index: int) -> void:
	if _pile.is_empty():
		_build_pile(1)
	var card: Node3D = _pile.pop_back()
	# 자리 칸은 경기 세계 좌표 → 이 노드(DECK_SCALE 배) 기준으로 바꾼다. 닿으면 매트 카드(1.2배)로 바뀐다.
	var to: Transform3D = transform.affine_inverse() * seat_cards.slot_transform(seat, index) if seat_cards != null else card.transform
	Sfx.play_at(self, "deal", card.global_position, -14.0, randf_range(0.9, 1.15))
	var tween: Tween = ShuffleMotions.move(self, card, to, DEAL_FLIGHT, 0.0, DEAL_ARC)
	tween.finished.connect(func() -> void:
		card.queue_free()
		var waiting: Array = _held.get(seat, [])
		waiting.erase(index)
		if seat_cards != null and is_instance_valid(seat_cards):
			seat_cards.release(seat, index)
		dealt.emit(seat, index))


## 쓴 카드가 덱으로 돌아온다: 덱 위로 count 장이 떨어져 흩어진다(시연 TableCards.drop_in 과 같은 모양).
func _drop_in(count: int) -> void:
	var random := RandomNumberGenerator.new()
	for i in range(count):
		var card := CardView.new()
		add_child(card)
		var rest := Transform3D(Basis(Vector3.UP, random.randf() * TAU),
			_deck_center() + Vector3(random.randf_range(-0.2, 0.2), (_pile.size() + i) * 0.0012, random.randf_range(-0.14, 0.14)))
		card.transform = Transform3D(rest.basis, rest.origin + Vector3.UP * 0.45)
		card.scale = Vector3.ONE * 0.001
		_pile.append(card)
		var tween := create_tween().set_parallel(true)
		tween.tween_property(card, "scale", Vector3.ONE, 0.2).set_delay(i * 0.012)
		tween.tween_property(card, "position", rest.origin, 0.32).set_delay(i * 0.012).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## 처음: 덱을 반듯하게 쌓아 둔다(뒷면이 위).
func _build_pile(count: int) -> void:
	for i in range(count):
		var card := CardView.new()
		card.name = "DeckCard%d" % (_pile.size() + 1)
		add_child(card)
		card.transform = ShuffleMotions.stack_transform(_deck_center(), TableCards.DECK_YAW, _pile.size())
		_pile.append(card)


## 섞는 도중 잘라 낸 카드를 섞기가 모두 끝난 뒤에 지운다.
func _free_retired() -> void:
	if _shuffles_running > 0:
		return
	for card in _retired:
		if is_instance_valid(card):
			(card as Node).queue_free()
	_retired.clear()


## 테이블 가운데 덱 자리(펠트 위).
func _deck_center() -> Vector3:
	return TableView.TABLE_CENTER + Vector3.UP * (TableView.TABLE_HEIGHT + TableCards.FELT_TOP)


## seconds 초 기다린다. 이 노드에 묶인 트윈으로 기다린다 — 경기 중 나가 게임이 화면에서 빠지면 섞기·나눠 주기가 그 자리에서 멈추고,
## 게임이 지워지면 트윈과 함께 사라진다(2026-11-17 밤: 예전 get_tree().create_timer 는 나간 뒤에도 울려
## get_tree() 가 비어 있다는 오류가 한꺼번에 수십 개 났다 — 편집기 실행이면 그 오류를 디버거로 보내느라 더 멈췄다).
func _wait(seconds: float) -> void:
	await ShuffleMotions.pause(self, seconds)


## 손 부채에 보일 손패: 아직 덱에서 안 닿은 칸은 -1(그 칸은 비워 둔다).
func visible_hand(seat: int, hand: Array[int]) -> Array[int]:
	var result: Array[int] = hand.duplicate()
	for index in _held.get(seat, []):
		if int(index) < result.size():
			result[int(index)] = -1
	return result


## 시험용: 지금 연출이 도는 중인지 · 덱 장수.
func is_playing() -> bool:
	return _playing


func pile_size() -> int:
	return _pile.size()
