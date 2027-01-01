class_name MatchController
extends Node
## 턴의 유일한 확정 경로. 비행 중에는 시간 초과/추가 요청/개발자 종료를 받지 않는다.
## 라운드 사이에는 테이블 집합(TABLE)이 있다: 제한시간 안에 자기 자리에 앉지 않은 사람은 자동 착석 + 다음 라운드 슬로우.

signal changed
signal dart_thrown(data: Dictionary)
## 날아가는 다트에 궤적 카드가 걸려 꽂히는 자리가 바뀌었다. {target, remaining}
signal dart_redirected(data: Dictionary)
## [2026-12-17 고친 뒤] 누가 카드를 썼다(모든 화면). {caster, target, type, text} — target 0 = 사람이 아님(모두 · 판 초기화).
## 화면이 물건이 대상에게 날아가 부딪히는 연출(card_world.gd)과 "하린 → 지우" 카드 더미(ui/card_alert.gd)를 띄운다.
signal card_played(data: Dictionary)
## [2026-12-21] 마무리 막에서 누가 파이를 던졌거나 몸을 피했다(모든 화면). {what, by, value} — FinaleStage 가 그린다.
signal finale_event(data: Dictionary)

## [2026-12-17 고친 뒤 — 플레이테스트 설문 · 바탕화면 고칠것_12가지] 예전 결정을 바꾼 것들. 팀 결정 전까지 여기 한 곳에서 되돌린다.
## 남의 차례에 다트 던지기(2026-11-15 "라운드당 다트"). false = 던지는 사람만 좌클릭으로 다트를 던진다
## (남의 차례 좌클릭 = 꺼내 든 카드 쓰기 · GameView). 카드 던지기 카드는 그대로 던질 수 있다.
const OTHERS_TURN_DARTS: bool = false
## 라운드 사이 테이블 집합(2026-10-26). true = 모두 자리에 앉은 다음에 카드를 나눈다. false = 서 있는 자리에서 바로 받는다.
## [2026-12-20 사용자] "자리에 앉아야 하는데 앉기 전에 이미 카드를 뽑아 버린다" → 12-17 에 껐던 것을 다시 켰다.
## 카드를 끈 방은 받을 카드가 없으니 모이지 않고 바로 다음 라운드로 간다.
const TABLE_BETWEEN_ROUNDS: bool = true
## 봇이 자리로 걸어와 앉기를 기다리는 시간(초, 집합이 시작된 때부터). 투척선에서 자리까지 약 2.5초 걸린다.
## 길이 막혀 못 온 봇 때문에 경기가 멈추지 않게, 넘으면 그냥 앉힌다(봇은 지각으로 치지 않는다).
const BOT_SEAT_WAIT: float = 4.0
## 방해 시간: 차례가 시작되면 던지는 사람은 이만큼(초) 기다리고, 그동안 다른 사람이 카드를 쓴다. 0 = 없음.
## 설문 "카드를 읽고 쓸 시간이 모자라요"(D · E · F) — 테이블 모임을 빼면 쉬는 시간이 없어져 같이 넣는다. 2초 · 3초 시험 → 시연값 2.5.
const DISRUPT_SECONDS: float = 2.5
## 튜토리얼 방(RoomSettings.tutorial)의 한 차례(초). 시간에 쫓기지 않게 사실상 제한을 없앤다.
const TUTORIAL_TURN_SECONDS: float = 3600.0

@export var config: MatchConfig = preload("res://game/match/default_match.tres")

## 카드 목록(이름·분류·효과)은 카드 라운드 시연의 것을 그대로 쓴다 — 카드 정의는 한 곳만 유지한다.
const CardCatalog = preload("res://game/card_round/rules/card_catalog.gd")

const MatchCards = preload("res://game/match/match_cards.gd")
var cards: RefCounted
var room_settings := RoomSettings.new()
var session: NetworkSession
var state := MatchState.new()
var local_peer_id: int = 0
var solve_throw: Callable
var rebound_contact: Callable
## [2026-11-29 요청 ④] 다트가 손님(NPC) 몸에 맞은 발을 확정할 때 부르는 GameView 함수. npc_hit(npc_path, thrower_id). 없으면 0점만.
var npc_hit: Callable
## 테이블 집합 판정용 GameView 함수. check_seated(peer_id) -> bool, force_seat(peer_id). 없으면 집합을 바로 끝낸다.
var check_seated: Callable
## 투척 위치 판정용 GameView 함수. in_throw_zone(peer_id) -> bool. 없으면 위치를 보지 않는다(씬 없는 시험).
var in_throw_zone: Callable
var force_seat: Callable
## 몸으로 막혔을 때 맞은 사람을 못 움직이게 하는 GameView 함수. stun_player(peer_id, seconds). 없으면 보상만 준다.
var stun_player: Callable
## [라운드당 다트 — 2026-11-15] 차례가 아니거나 던지는 칸 밖에서 던진 "그냥 던진 다트"를 날리는 GameView 함수.
## throw_stray(peer_id, charge) -> bool(던졌으면 true). 없으면(씬 없는 시험) 그냥 던지기를 받지 않는다.
var throw_stray: Callable
## 다트에 두 번 맞은 사람을 쓰러뜨리는 GameView 함수. knock_down(peer_id, push). 없으면 횟수만 센다.
var knock_down: Callable
## [2026-11-21 새 카드] 사람 몸이 필요한 카드 처리(GameView 의 CardWorld.host_action): card_world(action, data) -> Variant.
## "bind"/"pull"/"tackle"(2026-12-04) → 맞은 사람 peer ID(0 = 빗나감), "card_throw" → 던졌으면 true. 없으면(씬 없는 시험) 빗나감으로 본다.
var card_world: Callable
var developer_enabled: bool = false
var card_test_active: bool = false
## 경기 끝 벌칙 · 축하 진행(방장만 쓴다).
var finale := FinaleHost.new(self)
var notice: String = ""
var _turn_end: float = 0.0
var _phase_end: float = 0.0
## 방해 시간이 끝나 던지는 사람이 다트를 던질 수 있게 되는 시각(방장 시계).
var _throw_open_at: float = 0.0
## [2026-12-19 강제 발사 타이머 카드] 다이너마이트가 달린 다트는 이 시간(초) 안에 던져야 한다. 던지면 다음 다트에 새로 붙는다.
## BLAST_REST = 터진 뒤 다음 다트의 3초가 시작되기까지 쉬는 시간(비틀거리는 몸짓).
const FUSE_SECONDS: float = 3.0
const BLAST_REST: float = 1.0
## [방장] 조작 없이 시간이 다 된 차례가 몇 번 이어졌는가(peer_id → 횟수) · 이번 차례에 조작이 있었는가 ·
## 줄인 차례에서 움직이면 돌려줄 차례 끝 시각(−1 = 줄이지 않은 차례).
var _idle_turns: Dictionary = {}
var _turn_acted: bool = false
var _full_turn_end: float = -1.0
## [방장] 지금 쥔 다이너마이트가 터질 시각(−1 = 없음) · 손님: 방장이 마지막으로 보낸 남은 시간(−1 = 없음).
var _fuse_end: float = -1.0
var _remote_fuse: float = -1.0
## 손님: 방장이 마지막으로 보낸 "남은 방해 시간"(초). 받은 뒤 흐른 시간을 빼서 쓴다(disrupt_left).
var _remote_disrupt: float = 0.0
var _received_at: float = 0.0
var _remote_seconds: float = 0.0
var _pending_hit: Dictionary = {}
## 아수라장 머신(2026-11-07): 방장이 마지막으로 보낸 "효과가 걸린 지 몇 초"(MatchCards.chaos_ages)와 받은 시각.
## 손님 화면은 받은 뒤 흐른 시간을 더해 같은 회전·벌어짐을 재생한다(프레임마다 RPC 를 보내지 않는다).
var _chaos_ages: Dictionary = {}
const BoardChaos = preload("res://game/board/board_chaos.gd")
## 지금 날아가는 다트의 조준·충전·졸림 오차. 궤적 카드가 걸리면 같은 값으로 다시 계산한다.
var _flight_input: Dictionary = {}
var _request_number: int = 0
## 방장이 던짐마다 붙이는 번호(경기를 다시 시작해도 계속 올라간다). 날아가는 다트 그림(DartView.throw_id)과
## 판정 결과(state.last_hit.throw_id)를 짝짓는다 — 꽂힌 다트를 방장이 점수 준 자리에 다시 붙인다(GameView._settle_board_darts).
var _throw_serial: int = 0
var _last_requests: Dictionary = {}
## 카드 추첨·졸림 오차의 난수. 방장만 돌리고 확정 상태·비행 결과를 전송한다.
var _random := RandomNumberGenerator.new()
## 무효(×0)는 한 경기에 딱 한 장(2026-10-31 사용자 요청). 기본 방 설정은 거의 연산 카드만 뽑혀서 무효가 다섯 장에 한 장꼴로
## 나왔다(첫 나눠 주기 28장 중 평균 5~6장) → 막기 카드가 너무 흔했다. 이제 첫 나눠 주기에서 무작위 한 사람에게만 한 장 넣고,
## 나머지 모든 뽑기에서는 무효가 나오면 다시 뽑는다. 방 설정에서 무효를 꺼 두었으면 한 장도 넣지 않는다.
const NULLIFY_ID := "times_0"
## 무효를 빼고 다시 뽑는 최대 횟수. 방 설정에 무효 말고 고를 카드가 없으면 그만 뽑는다(무한 반복 방지).
const REDRAW_LIMIT: int = 12
## 이번 경기에 무효 한 장을 이미 넣었는지(첫 나눠 주기에서 켜진다).
var _nullify_dealt: bool = false
## 몸으로 막은 사람이 못 움직이는 시간(초). F6 카드 라운드 시연(Disruption.STUN_SECONDS)과 같은 시연값이다.
const BODY_STUN_SECONDS: float = 3.0
## 경기 끝 벌칙(2026-11-23 사용자 요청): 꼴찌를 돌아가는 점수 과녁판에 묶고 나머지가 던진다.
## 인원이 몇이든 전체 발수를 이만큼 안팎으로 맞춘다 → 벌칙 길이가 늘 비슷하다(한 사람 최소 2발).
const PUNISH_TOTAL_DARTS: int = 6
## 벌칙 회전(라디안/초)과 방향을 바꿀 때의 가속(라디안/초²).
## 2026-11-24 사용자 요청 "좀 더 속도감있게": 1.1 → 2.0(약 19초에 한 바퀴 → 3.1초에 한 바퀴).
## 가속도 같이 올려 방향 전환이 1초 안에 끝나게 둔다 — 다트 비행(0.4초)보다는 길어서 홱 피하지는 못한다.
const PUNISH_SPIN_SPEED: float = 2.0
const PUNISH_SPIN_ACCEL: float = 4.0
const BoardVictim = preload("res://game/board/board_victim.gd")
const FinaleHost = preload("res://game/match/finale/finale_host.gd")
const PlayerWallet = preload("res://app/player_wallet.gd")
## 다트에 이만큼 맞으면 쓰러진다(줄 끊긴 인형). 횟수는 라운드마다 0 으로 돌아간다(2026-11-15 사용자 요청 "2번 맞으면").
const DART_HITS_TO_FALL: int = 2
## 그냥 던진 다트에 맞았을 때 잠깐 움찔하는 시간(초). 몸으로 막기(BODY_STUN_SECONDS)보다 짧다.
const STRAY_HIT_STUN: float = 1.0
## 고무 다트: 과녁에 맞고 튕겨 다시 꽂히기까지(초)와 튕겨 가는 거리(과녁 반지름 비율). 시연값.
const RUBBER_SECONDS: float = 0.35
## [2026-12-24] 자리를 비운 사람: 자기 차례에 아무 조작 없이 시간이 다 된 것이 IDLE_TURNS 번 이어지면 다음 차례부터 IDLE_SECONDS 초만 기다린다.
## 그 차례에 움직이면 바로 원래 시간으로 돌려준다(note_activity). 예전엔 한 명이 자리를 비우면 차례마다 1분씩 모두가 기다렸다.
const IDLE_TURNS: int = 2
const IDLE_SECONDS: float = 10.0
## 비행 계산(solve_throw)이 과녁 모양을 볼 시각(지금부터 초). 음수 = 계산한 비행 시간 그대로. _solve 가 다시 계산할 때만 쓴다.
var solve_landing_in: float = -1.0
## 2026-11-28 사용자 요청 "튕기는 게 잘 안 보인다": 예전 0.15~0.35 에서 40% 넓혔다.
const RUBBER_REACH := Vector2(0.21, 0.49)
## 다트를 던질 수 있는 단계(조준·비행·정산). 카드 충전·테이블 집합·대기 중에는 다트를 꺼내지 않는다.
const DART_PHASES: Array[MatchState.Phase] = [MatchState.Phase.AIMING, MatchState.Phase.FLIGHT, MatchState.Phase.SETTLING]


func configure(room: RoomState, peer_id: int, connection: NetworkSession = null) -> void:
	session = connection
	if session != null:
		session.game_action.connect(_receive_action)
		session.game_event.connect(_receive_event)
	config = config.duplicate() as MatchConfig
	room_settings = room.settings
	if room_settings.social_lobby:
		config.rounds = room_settings.rounds
		config.turn_seconds = room_settings.dart_seconds
	local_peer_id = peer_id
	state.match_id = room.match_id
	for identity in room.players:
		var player := MatchPlayer.new()
		player.peer_id = identity.peer_id
		player.display_name = identity.display_name
		player.seat = identity.seat
		player.is_bot = identity.is_bot
		state.players.append(player)
	state.players.sort_custom(func(a: MatchPlayer, b: MatchPlayer) -> bool: return a.seat < b.seat)


## [2026-11-18 "방 만든 뒤 대기 없애기"] 경기 화면은 그대로 두고 경기 상태만 처음으로 되돌린다.
## 예전엔 경기 번호(match_id)가 바뀌거나 로비로 돌아올 때 app/main.gd 가 경기 화면을 통째로 지우고 다시 만들었다
## (펍 1.2초 · 오락실 1.9초 멈춤). 지금은 GameView.begin_match 가 이 함수를 부른다.
## 연결(session 신호)·규칙(config)·내 번호(local_peer_id)·요청 번호(_request_number, 계속 올라가야 한다)는 그대로 둔다.
func reset_match(room: RoomState) -> void:
	room_settings = room.settings
	card_test_active = false
	state = MatchState.new()
	state.match_id = room.match_id
	for identity in room.players:
		var player := MatchPlayer.new()
		player.peer_id = identity.peer_id
		player.display_name = identity.display_name
		player.seat = identity.seat
		player.is_bot = identity.is_bot
		state.players.append(player)
	state.players.sort_custom(func(a: MatchPlayer, b: MatchPlayer) -> bool: return a.seat < b.seat)
	cards = null
	notice = ""
	_turn_end = 0.0
	_phase_end = 0.0
	_received_at = 0.0
	_remote_seconds = 0.0
	_pending_hit.clear()
	_chaos_ages = {}
	_flight_input = {}
	_last_requests.clear()
	_nullify_dealt = false
	_idle_turns.clear()
	_full_turn_end = -1.0
	changed.emit()


func start() -> void:
	if local_peer_id == 1 and state.phase == MatchState.Phase.WAITING:
		if room_settings.social_lobby: cards = MatchCards.new(self)
		_begin_cards()


## 남은 방해 시간(초) — 던지는 사람이 아직 못 던지고 다른 사람이 카드를 쓰는 때. 조준 단계가 아니면 0.
func disrupt_left() -> float:
	if state.phase != MatchState.Phase.AIMING:
		return 0.0
	if multiplayer.is_server():
		return maxf(0.0, _throw_open_at - _now())
	return maxf(0.0, _remote_disrupt - (_now() - _received_at))


## 던지는 사람 손의 다이너마이트가 터지기까지 남은 시간(초). 달려 있지 않으면 −1.
func fuse_left() -> float:
	if state.phase != MatchState.Phase.AIMING:
		return -1.0
	if multiplayer.is_server():
		return maxf(0.0, _fuse_end - _now()) if _fuse_end >= 0.0 else -1.0
	return maxf(0.0, _remote_fuse - (_now() - _received_at)) if _remote_fuse >= 0.0 else -1.0


## [방장] 카드를 썼다고 모든 화면에 알린다(MatchCards._after_use). 손님은 _receive_event "card" 로 받는다.
func announce_card(data: Dictionary) -> void:
	data["match_id"] = state.match_id
	if session != null:
		session.receive_game_event.rpc("card", data)
	card_played.emit(data)


## [방장] 마무리 막의 사건을 모든 화면에 알린다(FinaleHost).
func announce_finale(data: Dictionary) -> void:
	data["match_id"] = state.match_id
	if session != null:
		session.receive_game_event.rpc("finale", data)
	finale_event.emit(data)


## [방장] 마무리 단계의 남은 시간을 줄인다(파이가 일찍 떨어졌을 때). 각 화면은 남은 시간으로 시계를 맞추므로 저절로 따라온다.
func hurry_finale(seconds: float) -> void:
	_phase_end = _now() + seconds
	_publish()


## 마무리 막에 끼어들기: "skip" · "throw"(노리는 자리) · "dodge"(x = −1 · 0 · 1). 손님은 방장에게 부탁한다.
func request_finale(what: String, value: Vector2 = Vector2.ZERO) -> void:
	if multiplayer.is_server() or session == null:
		finale.request(local_peer_id, what, value)
	else:
		session.request_game_action.rpc_id(1, "finale", [state.match_id, what, value])


func remaining_seconds() -> float:
	if multiplayer.is_server():
		return maxf(0, (_turn_end if state.phase == MatchState.Phase.AIMING else _phase_end) - _now())
	return maxf(0, _remote_seconds - (_now() - _received_at))


func submit_throw(aim: Vector2, charge: float) -> void:
	_request_number += 1
	if multiplayer.is_server():
		_accept_throw(local_peer_id, state.match_id, state.turn_id, _request_number, aim, charge)
	else:
		session.request_game_action.rpc_id(1, "throw", [state.match_id, state.turn_id, _request_number, aim, charge])


## 그냥 던지기 요청(자기 차례가 아니거나, 던지는 칸 밖이거나, 과녁을 안 보고 던졌다). 점수는 없고 다트만 준다.
func submit_stray(charge: float) -> void:
	_request_number += 1
	if multiplayer.is_server():
		_accept_stray(local_peer_id, state.match_id, _request_number, charge)
	else:
		session.request_game_action.rpc_id(1, "stray", [state.match_id, _request_number, charge])


func _receive_action(sender: int, action: String, payload: Array) -> void:
	if action == "stray" and payload.size() == 3 and payload[0] is int and payload[1] is int and (payload[2] is float or payload[2] is int):
		_accept_stray(sender, payload[0], payload[1], payload[2])
	if action == "card" and payload.size() == 3 and payload[0] == state.match_id and payload[1] is String and payload[2] is int:
		note_activity(sender)
		if cards != null: cards.action(sender, payload[1], payload[2])
	if action == "restart" and payload.is_empty() and sender == session.room.host_peer_id:
		restart()
	if action == "punish_spin" and payload.size() == 2 and payload[0] == state.match_id and payload[1] is int:
		_accept_punish_spin(sender, payload[1])
	if action == "finale" and payload.size() == 3 and payload[0] == state.match_id and payload[1] is String and payload[2] is Vector2:
		finale.request(sender, payload[1], payload[2])
	if action == "throw" and payload.size() == 5:
		if payload[0] is int and payload[1] is int and payload[2] is int and payload[3] is Vector2 and (payload[4] is float or payload[4] is int):
			_accept_throw(sender, payload[0], payload[1], payload[2], payload[3], payload[4])


func _receive_event(kind: String, data: Dictionary) -> void:
	if kind == "match":
		_receive_state(data)
	elif kind == "dart":
		_play_throw(data)
	elif kind == "redirect":
		_play_redirect(data)
	elif kind == "card" and int(data.get("match_id", -1)) == state.match_id:
		card_played.emit(data)
	elif kind == "finale" and int(data.get("match_id", -1)) == state.match_id:
		finale_event.emit(data)


func _accept_throw(sender: int, match_id: int, turn_id: int, request_id: int, aim: Vector2, charge: float) -> void:
	var active := state.active_player()
	if state.phase != MatchState.Phase.AIMING or active == null or active.is_bot:
		return
	if sender != active.peer_id or match_id != state.match_id or turn_id != state.turn_id:
		return
	if state.darts_left <= 0 or _now() >= _turn_end or _now() < _throw_open_at:
		return
	if not aim.is_finite() or not is_finite(charge) or absf(aim.x) > 20 or absf(aim.y) > 20:
		return
	if charge < 0 or charge > 1 or request_id <= int(_last_requests.get(sender, 0)):
		return
	if in_throw_zone.is_valid() and not in_throw_zone.call(sender):
		return
	note_activity(sender)
	_last_requests[sender] = request_id
	_launch(sender, aim, charge, request_id)


## 그냥 던진 다트를 방장이 확정한다. 다트 단계에 다트가 남은 사람이면 누구나(자기 차례가 아니어도) 던질 수 있다.
## 날아가는 계산·사람 맞히기는 GameView.throw_stray 가 한다(컨트롤러는 씬을 모른다). 쓴 다트는 이번 라운드에 돌려받지 못한다.
func _accept_stray(sender: int, match_id: int, request_id: int, charge: float) -> void:
	var player: MatchPlayer = state.find_player(sender)
	if player == null or player.is_bot or match_id != state.match_id:
		return
	if state.phase not in DART_PHASES or player.darts <= 0:
		return
	if not is_finite(charge) or charge < 0 or charge > 1 or request_id <= int(_last_requests.get(sender, 0)):
		return
	# 지금 던지는 사람이 자기 다트가 날아가는 동안(비행·정산) 한 번 더 누른 것은 실수로 보고 받지 않는다.
	var active := state.active_player()
	var mine: bool = active != null and active.peer_id == sender
	if mine and state.phase != MatchState.Phase.AIMING:
		return
	# [2026-12-17] 남의 차례에는 다트를 못 던진다. 방해 시간에는 던지는 사람도 기다린다.
	if not OTHERS_TURN_DARTS and not mine:
		return
	if mine and _now() < _throw_open_at:
		return
	# [2026-12-24] 앉은 채로는 다트를 못 던진다 — 과녁이 안 보이는 자리라 누르는 대로 0점으로 버려졌다.
	if check_seated.is_valid() and check_seated.call(sender):
		return
	if not throw_stray.is_valid() or not bool(throw_stray.call(sender, charge)):
		return
	_last_requests[sender] = request_id
	player.darts -= 1
	add_feed(feed_entry("dart", player, "다트를 그냥 던짐 · 남은 다트 %d" % player.darts))
	if mine:
		state.darts_left = player.darts
		if state.darts_left <= 0:
			state.last_hit = {"peer_id": sender, "points": 0, "reason": "다트를 다 써 버림 · 0점", "request_id": -state.turn_id}
			_set_phase(MatchState.Phase.SETTLING, config.settle_seconds)
			return
	_publish()


## 사람이 다트에 맞았다(몸으로 막기 · 그냥 던진 다트 공통). 횟수를 세고 DART_HITS_TO_FALL 번째면 쓰러뜨린다.
## push = 밀려나는 방향과 세기(0 이면 GameView 가 던진 사람 반대쪽으로 정한다). 쓰러졌으면 true.
func dart_hit_player(victim_id: int, push: Vector3 = Vector3.ZERO) -> bool:
	var victim: MatchPlayer = state.find_player(victim_id)
	if victim == null:
		return false
	victim.dart_hits += 1
	if victim.dart_hits < DART_HITS_TO_FALL:
		add_feed(feed_entry("dizzy", null, "다트에 맞음 %d/%d" % [victim.dart_hits, DART_HITS_TO_FALL], victim))
		return false
	victim.dart_hits = 0
	add_feed(feed_entry("dizzy", null, "다트 %d번 맞고 쓰러짐!" % DART_HITS_TO_FALL, victim))
	if knock_down.is_valid():
		knock_down.call(victim_id, push)
	return true


## 그냥 던진 다트가 사람에게 꽂혔다(GameView 가 꽂히는 시각에 부른다). 잠깐 움찔 + 맞은 횟수.
func stray_hit(victim_id: int, push: Vector3) -> void:
	if not multiplayer.is_server() or state.find_player(victim_id) == null:
		return
	if not dart_hit_player(victim_id, push) and stun_player.is_valid():
		stun_player.call(victim_id, STRAY_HIT_STUN)
	_publish()


## 라운드가 시작될 때 모두에게 다트를 다시 채운다(카드 나눠 주기와 같은 때). 맞은 횟수도 0 으로.
func _refill_darts() -> void:
	for player in state.players:
		player.darts = config.darts_per_turn
		player.dart_hits = 0


## 봇의 투척. 방장이 봇을 투척선까지 몰고 간 뒤 부른다(GameView._drive_bot).
## 네트워크 발신자가 없으므로 차례·발수·시간·값 범위만 확인하고 사람과 같은 비행 경로로 보낸다.
func bot_throw(aim: Vector2, charge: float) -> void:
	if not multiplayer.is_server() or state.phase != MatchState.Phase.AIMING:
		return
	var active := state.active_player()
	if active == null or not active.is_bot:
		return
	if state.darts_left <= 0 or _now() >= _turn_end or _now() < _throw_open_at:
		return
	if not aim.is_finite() or not is_finite(charge) or charge < 0 or charge > 1:
		return
	if in_throw_zone.is_valid() and not in_throw_zone.call(active.peer_id):
		return
	_request_number += 1
	_launch(active.peer_id, aim, charge, _request_number)


## 차례 바꾸기 카드: 지금 차례를 끝내지 않고 같은 차례 번호(turn_index)에서 바뀐 사람으로 다시 시작한다.
func restart_turn() -> void:
	_pending_hit.clear()
	_begin_turn()


## 이번 차례에 남은 투척 시간(초).
func time_left() -> float:
	return maxf(_turn_end - _now(), 0.0)


## 타이머 감소 카드: 남은 조준 시간을 ratio 배로 줄인다(그래도 floor_seconds 는 남긴다). 줄인 뒤 남은 초.
func cut_timer(ratio: float, floor_seconds: float) -> float:
	var left: float = maxf(_turn_end - _now(), 0.0)
	var cut: float = minf(left, maxf(floor_seconds, left * ratio))
	_turn_end = _now() + cut
	# 자리를 비워 짧아진 차례면 돌려줄 시간도 같은 비율로 줄인다(움직였다고 카드 효과가 풀리지 않게).
	if _full_turn_end >= 0.0:
		var full: float = maxf(_full_turn_end - _now(), 0.0)
		_full_turn_end = _now() + minf(full, maxf(floor_seconds, full * ratio))
	if state.phase == MatchState.Phase.AIMING:
		_phase_end = _turn_end
	return cut


## 확정된 한 발을 비행으로 보낸다. 사람과 봇이 같은 경로를 쓴다.
func _launch(peer_id: int, aim: Vector2, charge: float, request_id: int) -> void:
	_flight_input = {"aim": aim, "charge": charge}
	var data: Dictionary = _solve(peer_id, aim, charge)
	_throw_serial += 1
	_fuse_end = -1.0
	data["throw_id"] = _throw_serial
	_pending_hit = data.duplicate()
	_pending_hit.merge({"peer_id": peer_id, "request_id": request_id})
	state.darts_left -= 1
	# 손에 든 다트도 같이 준다(라운드당 다트 — 이번 차례의 남은 발수 = 던지는 사람의 남은 다트).
	var thrower: MatchPlayer = state.find_player(peer_id)
	if thrower != null:
		thrower.darts = maxi(thrower.darts - 1, 0)
	_set_phase(MatchState.Phase.FLIGHT, float(data.duration))
	data.merge({"match_id": state.match_id, "turn_id": state.turn_id, "peer_id": peer_id})
	if session != null:
		session.receive_game_event.rpc("dart", data)
	_play_throw(data)


## 카드 궤적 효과를 넣은 비행 계산. 가림판·숫자 섞기는 꽂힐 때 센다(MatchCards.landing_points).
## 2026-11-21 새 다트 카드: 좌표 고정(마지막 꽂힌 자리로 똑같이 — 바람·무게·졸림 무시, 충전 1) · 관통(몸·셔터 무시) · 고무(맞고 튕김).
func _solve(peer_id: int, aim: Vector2, charge: float) -> Dictionary:
	var mods: Dictionary = cards.modifiers(peer_id) if cards != null else {}
	var pierce: bool = bool(mods.get("pierce", false))
	var fixed: bool = bool(mods.get("repeat", false)) and cards != null and cards.last_landing.is_finite()
	var adjusted := aim + Vector2(float(mods.get("push", 0)), -float(mods.get("drop", 0)))
	if fixed:
		adjusted = cards.last_landing
		charge = 1.0
	elif mods.get("drowsy", false):
		if not _flight_input.has("drowsy_offset"):
			var spread := CardCatalog.DROWSY_AIM_SPREAD
			_flight_input.drowsy_offset = Vector2(_random.randf_range(-spread, spread), _random.randf_range(-spread, spread))
		adjusted += Vector2(_flight_input.drowsy_offset)
	var offsets: Array[Vector2] = [Vector2.ZERO]
	if mods.get("triple", false):
		if not _flight_input.has("pattern"): _flight_input.pattern = CardCatalog.special_offsets(_random)
		offsets.assign(_flight_input.pattern)
	var flights: Array[Dictionary] = []
	# 날아가는 중에 다시 계산하면(redirect_flight) 꽂히는 시각은 그대로(_phase_end)다 → 비행 계산(solve_throw)도
	# 과녁 모양을 그 시각으로 봐야 한다. 예전엔 "지금 + 처음부터 다시 잰 비행 시간"으로 봐서, 비행 중에 분리·회전 카드가
	# 걸리면 조각에 맞았다고 계산한 다트가 실제 꽂히는 순간엔 틈이라 0점이 되기도 했다(2026-11-28 피자 분리 판정).
	solve_landing_in = maxf(0.0, _phase_end - _now()) if state.phase == MatchState.Phase.FLIGHT else -1.0
	for index in range(offsets.size()):
		var offset: Vector2 = offsets[index]
		var one: Dictionary = _call_solve(adjusted + offset, charge, peer_id, CardCatalog.POWER_SPEED_MULTIPLIER if mods.get("power", false) else 1.0, pierce)
		var arrival := float(one.duration)
		if state.phase == MatchState.Phase.FLIGHT: arrival = maxf(0, _phase_end - _now())
		if absf(float(one.x)) < 50 and not bool(one.get("infill_hit", false)) and not _shutter_stops(one, pierce, arrival):
			if bool(mods.get("rubber", false)):
				one = _bounce(one, peer_id, index, pierce, arrival)
		one["large"] = bool(mods.get("large", false))
		one["power"] = bool(mods.get("power", false))
		one["pierce"] = pierce
		if bool(mods.get("hot_potato", false)): one["hot_potato"] = true
		flights.append(one)
	solve_landing_in = -1.0
	var data: Dictionary = flights[0].duplicate()
	data["flights"] = flights
	data.points = 0
	for one in flights:
		data.points += int(one.points)
		data.duration = maxf(float(data.duration), float(one.duration))

	return data


## 시험용 가짜 solve_throw(인자 4개)와도 맞도록 관통일 때만 5번째 인자를 넘긴다.
func _call_solve(aim: Vector2, charge: float, peer_id: int, speed: float, pierce: bool) -> Dictionary:
	if pierce:
		return solve_throw.call(aim, charge, peer_id, speed, true)
	return solve_throw.call(aim, charge, peer_id, speed)


## 고무 다트: 처음 닿은 자리(bounce_at · bounce_time)에서 무작위 방향으로 튕겨 RUBBER_SECONDS 뒤 새 자리에 꽂힌다.
## 튕길 방향·거리는 한 발에 한 번만 뽑는다(비행 중 다른 카드로 다시 계산해도 같은 자리). 판정은 새 자리(x, y)다.
func _bounce(first: Dictionary, peer_id: int, index: int, pierce: bool, arrival: float) -> Dictionary:
	var key: String = "bounce_%d" % index
	if not _flight_input.has(key):
		_flight_input[key] = Vector2.from_angle(_random.randf_range(0, TAU)) * _random.randf_range(RUBBER_REACH.x, RUBBER_REACH.y)
	var landing: Vector2 = Vector2(float(first.x), float(first.y)) + Vector2(_flight_input[key])
	var second := first.duplicate()
	var offset := Vector2(_flight_input[key]) * TableView.BOARD_SCALE * BoardLayout.RADIUS
	var start: Vector3 = first.target
	var via := start + Vector3(0, 0.20, 0.55)
	second.x = landing.x
	second.y = landing.y
	second.target = start + Vector3(offset.x, offset.y, 0)
	second["shutter_hit"] = false
	var final_age := arrival + (0.0 if state.phase == MatchState.Phase.FLIGHT else RUBBER_SECONDS)
	if not _shutter_stops(second, pierce, final_age):
		var shape: Dictionary = shape_at(final_age)
		shape.cover = false
		if BoardChaos.on_infill(landing, shape) and not BoardChaos.locate(landing, shape, BoardView.BoardArt.BACKING_RATIO).is_finite():
			second.target = Vector3(second.target) + Vector3.BACK * BoardChaos.INFILL_FRONT
			second["infill_hit"] = true
			second.points = 0
	var hops: Array = []
	var from := start
	var elapsed := 0.0
	for to: Vector3 in [via, second.target]:
		var duration := RUBBER_SECONDS * 0.5
		var contact: Dictionary = rebound_contact.call(from, to, duration, peer_id, pierce) if rebound_contact.is_valid() else {}
		if not contact.is_empty():
			second.merge(contact, true)
			to = second.target
			duration = float(contact.duration)
		hops.append([to, duration])
		elapsed += duration
		if not contact.is_empty(): break
		from = to
	second["start"] = first.start
	second["bounce_at"] = start
	second["bounce_time"] = float(first.duration)
	second["hops"] = hops
	second["duration"] = float(first.duration) + elapsed
	second["reason"] = "고무 다트 튕김 · " + str(second.get("reason", ""))
	return second


func _shutter_stops(flight: Dictionary, pierce: bool, arrival: float) -> bool:
	var shape: Dictionary = shape_at(arrival)
	var stopped := not pierce and BoardChaos.covered(Vector2(flight.x, flight.y), shape)
	flight["shutter_hit"] = stopped
	if stopped:
		flight.target = Vector3(flight.target) + Vector3.BACK * BoardChaos.shutter_depth(Vector2(flight.x, flight.y), shape, BoardLayout.RADIUS * TableView.BOARD_SCALE)
		flight.points = 0
	return stopped


## 날아가는 다트에 궤적 카드가 걸렸다(2026-10-31 사용자 결정: 비행 중에 써도 적용). 같은 조준으로 다시 계산해
## 꽂히는 자리만 바꾸고, 꽂히는 시각은 그대로 둔다. 모든 화면의 다트가 남은 시간 동안 새 자리로 휘어 간다.
func redirect_flight() -> void:
	if state.phase != MatchState.Phase.FLIGHT or _pending_hit.is_empty():
		return
	var data: Dictionary = _solve(int(_pending_hit.peer_id), _flight_input.aim, _flight_input.charge)
	_pending_hit.merge(data, true)
	var event := {"match_id": state.match_id, "turn_id": state.turn_id, "target": data.target, "flights": data.get("flights", []), "peer_id": _pending_hit.peer_id, "remaining": maxf(0.05, _phase_end - _now()), "throw_id": int(_pending_hit.get("throw_id", 0))}
	if session != null:
		session.receive_game_event.rpc("redirect", event)
	_play_redirect(event)


func _play_throw(data: Dictionary) -> void:
	if data.match_id == state.match_id and data.turn_id == state.turn_id:
		dart_thrown.emit(data)


func _play_redirect(data: Dictionary) -> void:
	if data.match_id == state.match_id and data.turn_id == state.turn_id:
		dart_redirected.emit(data)


func _process(delta: float) -> void:
	if state.punish_target != 0 and state.phase in DART_PHASES:
		_tick_punish_spin(delta)
	if not multiplayer.is_server():
		return
	match state.phase:
		MatchState.Phase.AIMING:
			if cards != null and not _scripted():
				cards.tick_bots()
			if _now() >= _turn_end:
				_count_idle()
				_timeout_turn()
			else:
				_tick_fuse()
		MatchState.Phase.FLIGHT:
			if cards != null and not _scripted():
				cards.tick_bots()
			if _now() >= _phase_end:
				_land_dart()
		MatchState.Phase.SETTLING:
			if not _scripted() and _now() >= _phase_end:
				_advance_turn()
		MatchState.Phase.TABLE:
			if _everyone_seated() or _now() >= _phase_end:
				_close_table()
		MatchState.Phase.CARDS:
			if _now() >= _phase_end:
				_begin_turn()
		MatchState.Phase.FINALE:
			finale.tick()
			if _now() >= _phase_end:
				finale.advance()


## 차례와 봇 카드를 경기 규칙이 아니라 다른 곳이 정하는가(카드 조합 테스트 · 튜토리얼).
func _scripted() -> bool:
	return card_test_active or room_settings.tutorial


## [방장] 튜토리얼(game/tutorial/tutorial.gd)이 다음 차례를 연다: peer_id 가 다트를 새로 받아 던지고, 내 손패는 hand 가 된다.
## 걸려 있던 카드 효과는 모두 지운다. 다트가 날아가는 동안에는 열지 않는다(false).
func tutorial_turn(peer_id: int, hand: Array[int] = []) -> bool:
	var thrower: MatchPlayer = state.find_player(peer_id)
	if not multiplayer.is_server() or not room_settings.tutorial or cards == null or thrower == null \
			or state.phase not in [MatchState.Phase.AIMING, MatchState.Phase.SETTLING]:
		return false
	state.find_player(local_peer_id).hand.assign(hand)
	state.turn_index = state.players.find(thrower)
	_refill_darts()
	cards.begin_round()
	_begin_turn()
	return true


## [방장] 튜토리얼: 라운드가 끝나고 자리로 모이는 때를 연다. 실제 경기와 같은 단계이고 제한 시간만 없다.
func tutorial_gather() -> bool:
	if not multiplayer.is_server() or not room_settings.tutorial or cards == null \
			or state.phase not in [MatchState.Phase.AIMING, MatchState.Phase.SETTLING]:
		return false
	cards.end_round()
	_pending_hit.clear()
	_set_phase(MatchState.Phase.TABLE, TUTORIAL_TURN_SECONDS)
	return true


## 라운드의 다트가 시작되기 전 카드 나눠 주기(2026-10-28 사용자 요청).
## 쓴 만큼만 7장까지 채운다 — 한 장도 안 썼으면 한 장도 받지 않는다(CardHandRules 확정 규칙).
## 라운지 경기는 받은 카드를 MatchCards.VIEW_SECONDS 동안 확인만 하고 바로 다트로 간다(카드는 다트 턴에 쓴다).
## before 는 이 단계로 넘어오며 알릴 말(집합 지각 같은 것). 카드 알림이 그것을 덮지 않게 앞에 붙인다.
func _begin_cards(before: String = "") -> void:
	# 라운드 시작 = 모두가 다트를 받는 때(2026-11-15). 카드를 끈 방도 여기를 지나므로 맨 먼저 채운다.
	_refill_darts()
	if room_settings.social_lobby and not room_settings.cards_enabled:
		_begin_turn()
		return
	if room_settings.tutorial:
		# 카드는 카드를 배우는 단계에서 튜토리얼이 나눠 준다(tutorial_turn).
		cards.begin_round()
		_begin_turn()
		return
	var dealt: int = 0
	for player in state.players:
		while player.hand.size() < CardHandRules.HAND_LIMIT:
			# 같은 카드는 손패에 SAME_CARD_LIMIT 장까지(2026-11-29).
			var full: Array[int] = []
			for held: int in player.hand:
				if player.hand.count(held) >= CardHandRules.SAME_CARD_LIMIT and held not in full: full.append(held)
			var type: int = _draw_card(full)
			if type < 0: break
			player.hand.append(type)
			dealt += 1
	_deal_single_nullify()
	for player in state.players: player.hand.sort_custom(CardCatalog.hand_before)
	var text: String = "카드 나눠 주기 — 각자 %d장" % CardHandRules.HAND_LIMIT if dealt > 0 else "모두 %d장 그대로" % CardHandRules.HAND_LIMIT
	notice = text if before.is_empty() else "%s · %s" % [before, text]
	if cards != null:
		notice += " · %d초 뒤 다트" % roundi(MatchCards.VIEW_SECONDS)
		cards.begin_round()
	_set_phase(MatchState.Phase.CARDS, MatchCards.VIEW_SECONDS if cards != null else config.card_seconds)


## 카드 한 장 뽑기(방 설정 비율). 무효(×0)가 나오면 다시 뽑는다 — 무효는 _deal_single_nullify 로만 들어온다. 못 뽑으면 -1.
func _draw_card(exclude: Array[int] = []) -> int:
	var nullify: int = CardCatalog.type_of(NULLIFY_ID)
	for attempt in range(REDRAW_LIMIT):
		var type: int = room_settings.draw_card(_random, exclude) if room_settings.social_lobby else CardCatalog.random_type(_random)
		if type != nullify:
			return type
	return -1


## 경기의 첫 나눠 주기에서 한 번만: 카드를 받은 사람 중 무작위 한 명의 무작위 한 칸을 무효(×0)로 바꾼다.
## 그 뒤로는 다시 넣지 않는다 → 누가 쓰든 버리든 경기 전체에 무효는 딱 한 장이다.
func _deal_single_nullify() -> void:
	if _nullify_dealt:
		return
	_nullify_dealt = true
	var nullify: int = CardCatalog.type_of(NULLIFY_ID)
	if nullify < 0 or (room_settings.social_lobby and (not room_settings.special_cards or room_settings.disabled_cards.has(NULLIFY_ID))):
		return
	var holders: Array[MatchPlayer] = []
	for player in state.players:
		if not player.hand.is_empty():
			holders.append(player)
	if holders.is_empty():
		return
	var lucky: MatchPlayer = holders[_random.randi_range(0, holders.size() - 1)]
	lucky.hand[_random.randi_range(0, lucky.hand.size() - 1)] = nullify


func _begin_turn() -> void:
	var punishing: bool = state.punish_target != 0
	if cards != null and not punishing: cards.begin_dart_turn()
	state.turn_id += 1
	# 이번 차례의 발수 = 이 사람이 라운드 시작 때 받은 다트 중 아직 남은 것(차례 밖에서 던져 버렸으면 그만큼 적다).
	var thrower: MatchPlayer = state.active_player()
	state.darts_left = thrower.darts if thrower != null else 0
	_pending_hit.clear()
	_turn_end = _now() + config.turn_seconds
	if thrower != null and cards != null and not punishing and cards.actions.take_skip(thrower.peer_id):
		# 점프 카드(2026-11-21): 이 사람의 이번 차례는 통째로 건너뛴다(다트는 남는다 — 그냥 던지기에는 쓸 수 있다).
		state.darts_left = 0
		state.last_hit = {"peer_id": thrower.peer_id, "points": 0, "reason": "점프 카드 · 차례 건너뜀", "request_id": -state.turn_id}
		add_feed(feed_entry("card", thrower, "점프! 차례를 건너뜀"))
		_set_phase(MatchState.Phase.SETTLING, config.settle_seconds)
		return
	if thrower != null and state.darts_left <= 0:
		# 차례가 오기 전에 다트를 다 던져 버렸다 → 던질 것이 없으니 바로 다음 사람에게 넘긴다.
		state.last_hit = {"peer_id": thrower.peer_id, "points": 0, "reason": "다트 없음 · 차례 넘김", "request_id": -state.turn_id}
		add_feed(feed_entry("dart", thrower, "다트가 없어 차례를 넘김"))
		_set_phase(MatchState.Phase.SETTLING, config.settle_seconds)
		return
	# 방해 시간(벌칙 차례는 카드가 없어 빼고): 던질 수 있는 때를 늦추고, 그만큼 차례 시간을 늘린다.
	var window: float = 0.0 if punishing or _scripted() else DISRUPT_SECONDS
	_throw_open_at = _now() + window
	_fuse_end = -1.0
	var seconds: float = TUTORIAL_TURN_SECONDS if room_settings.tutorial else config.turn_seconds
	# 기다리는 동안 받은 타이머 감소 카드(2026-12-19): 이번 차례 투척 시간을 줄여서 연다.
	if thrower != null and cards != null and not punishing:
		var ratio: float = cards.actions.take_timer_cut(thrower.peer_id)
		if ratio < 1.0: seconds = minf(seconds, maxf(cards.actions.TIMER_FLOOR, seconds * ratio))
	_turn_end = _throw_open_at + seconds
	_turn_acted = false
	_full_turn_end = -1.0
	if thrower != null and seconds > IDLE_SECONDS and int(_idle_turns.get(thrower.peer_id, 0)) >= IDLE_TURNS:
		_full_turn_end = _turn_end
		_turn_end = _throw_open_at + IDLE_SECONDS
		add_feed(feed_entry("dart", thrower, "자리를 비워 %d초만 기다림" % roundi(IDLE_SECONDS)))
	_set_phase(MatchState.Phase.AIMING, _turn_end - _now())


## [방장] 차례인 사람이 무엇이든 조작했다(걷기 · 시점 · 던지기 · 카드 · 일어서기). 자리 비움 횟수를 지우고, 줄였던 시간을 돌려준다.
func note_activity(peer_id: int) -> void:
	if _turn_acted or not multiplayer.is_server() or state.phase != MatchState.Phase.AIMING:
		return
	var active: MatchPlayer = state.active_player()
	if active == null or active.peer_id != peer_id:
		return
	_turn_acted = true
	_idle_turns.erase(peer_id)
	if _full_turn_end > _turn_end:
		_turn_end = _full_turn_end
		_publish()
	_full_turn_end = -1.0


## [방장] 시간이 다 된 차례를 센다. 봇은 스스로 던지므로 빼고, 조금이라도 조작한 사람도 뺀다.
func _count_idle() -> void:
	var thrower: MatchPlayer = state.active_player()
	if thrower != null and not thrower.is_bot and not _turn_acted:
		_idle_turns[thrower.peer_id] = int(_idle_turns.get(thrower.peer_id, 0)) + 1


## [방장] 강제 발사 타이머: 던질 수 있게 된 때부터 3초를 세고, 다 되면 터뜨린다. 카드가 무효로 지워지면 꺼진다.
func _tick_fuse() -> void:
	var thrower: MatchPlayer = state.active_player()
	var lit: bool = thrower != null and state.punish_target == 0 and state.darts_left > 0 and _now() >= _throw_open_at \
		and bool(thrower.card_effects.get("hot_potato", false))
	if not lit:
		if _fuse_end >= 0.0:
			_fuse_end = -1.0
			_publish()
	elif _fuse_end < 0.0:
		_fuse_end = _now() + FUSE_SECONDS
		_publish()
	elif _now() >= _fuse_end:
		_blow_dart(thrower)


## [방장] 손에서 터졌다: 그 다트는 0점으로 사라지고, 다트가 남았으면 같은 차례를 이어 간다.
func _blow_dart(thrower: MatchPlayer) -> void:
	state.darts_left -= 1
	thrower.darts = maxi(thrower.darts - 1, 0)
	state.last_hit = {"peer_id": thrower.peer_id, "points": 0, "reason": "손에서 펑! 0점", "request_id": -(1000000 + state.turn_id * 10 + state.darts_left)}
	add_feed(feed_entry("broken", thrower, "다이너마이트가 손에서 터짐, 0점"))
	if card_world.is_valid(): card_world.call("blast", {"peer_id": thrower.peer_id})
	if state.darts_left > 0:
		_fuse_end = _now() + BLAST_REST + FUSE_SECONDS
		_set_phase(MatchState.Phase.AIMING, _turn_end - _now())
	else:
		_fuse_end = -1.0
		_set_phase(MatchState.Phase.SETTLING, config.settle_seconds)


func _timeout_turn() -> void:
	if state.phase != MatchState.Phase.AIMING:
		return
	state.darts_left = 0
	state.last_hit = {"peer_id": state.active_player().peer_id, "points": 0,
		"reason": "시간 초과 · 0점", "request_id": -state.turn_id}
	_set_phase(MatchState.Phase.SETTLING, config.settle_seconds)


func _land_dart() -> void:
	if state.phase != MatchState.Phase.FLIGHT or _pending_hit.is_empty():
		return
	if state.punish_target != 0:
		_land_punish_dart()
		return
	var won: bool = false
	# 몸에 맞은 발은 "○○ 몸에 맞음!" 이라고 적힌 채로 둔다(점수 식으로 덮지 않는다).
	var victims: Array[int] = []
	# [요청 ④] 과녁 앞을 가로지르던 손님(NPC)에게 막힌 발: "손님 몸에 맞음!" 글을 지키고(점수 식으로 덮지 않는다) 손님이 화낸다.
	var npc_paths: Array[String] = []
	for flight: Dictionary in _pending_hit.get("flights", [_pending_hit]):
		var victim: int = int(flight.get("victim", 0))
		if victim != 0 and victim not in victims: victims.append(victim)
		var npc_path: String = str(flight.get("npc_victim", ""))
		if not npc_path.is_empty() and npc_path not in npc_paths: npc_paths.append(npc_path)
	var victim_id: int = victims[0] if not victims.is_empty() else 0
	if cards != null:
		var result: Dictionary = cards.score(cards.landing_points(_pending_hit), _pending_hit)
		_pending_hit.points = result.points
		_pending_hit.taken = float(result.get("taken", 0.0))
		if victim_id == 0 and npc_paths.is_empty():
			_pending_hit.reason = "버스트 · 차례 시작 점수로 복귀" if result.bust else str(result.formula) + "점"
		if result.bust: state.darts_left = 0
		won = result.win
	else:
		state.active_player().score += int(_pending_hit.points)
	state.last_hit = _pending_hit.duplicate()
	_pending_hit.clear()
	if npc_hit.is_valid():
		for npc_path in npc_paths: npc_hit.call(npc_path, state.active_player().peer_id)
	if victim_id != 0:
		for victim in victims: _body_blocked(victim)
	else:
		add_feed(feed_entry("dart", state.active_player(), str(state.last_hit.reason)))
	# 몸으로 받기 보상(RoundRules.disrupt → give_points)으로 막은 사람이 목표 점수에 닿거나 카운트다운 0 을 맞혔다.
	if cards != null and bool(cards.rules.finished): won = true
	if won:
		finale.begin(true)
		return
	if state.darts_left > 0 and _now() < _turn_end:
		_set_phase(MatchState.Phase.AIMING, _turn_end - _now())
	else:
		state.darts_left = 0
		_set_phase(MatchState.Phase.SETTLING, config.settle_seconds)


## 몸으로 막혔다(2026-11-02 F6 이식). 다트는 0점이고, 맞은 사람은 스턴 + 방해 성공 보상을 받는다.
## 보상 계산은 카드 규칙(RoundRules.disrupt) 한 곳에 둔다 — 지금 경기 보상은 점수다(라운드 한정 카드 보상은 F6 전용).
## 던진 사람의 취기·감도·난시 및 음성 변조는 MatchCards가 차례 효과로 기록한다.
func _body_blocked(victim_id: int) -> void:
	var victim: MatchPlayer = state.find_player(victim_id)
	if victim == null:
		return
	if stun_player.is_valid():
		stun_player.call(victim_id, BODY_STUN_SECONDS)
	var reward: String = cards.disrupt(victim_id) if cards != null else ""
	add_feed(feed_entry("dizzy", state.active_player(), "몸에 막힘%s" % reward, victim))
	# 몸으로 막은 것도 "다트에 맞은 것"이다 → 두 번째면 쓰러진다(2026-11-15).
	dart_hit_player(victim_id)


func _advance_turn() -> void:
	if state.punish_target != 0:
		_advance_punish()
		return
	if cards != null: cards.end_dart_turn()
	if cards != null and state.active_player() != null and cards.take_retry(state.active_player().peer_id):
		# 재도전 카드: 바로 이어서 한 차례 더 → 그 차례에 던질 다트를 새로 준다.
		state.active_player().darts = config.darts_per_turn
		_begin_turn()
		return
	state.turn_index += 1
	if state.turn_index >= state.players.size():
		state.turn_index = 0
		# 차례 바꾸기 카드로 섞인 순서는 라운드가 끝나면 자리 순서로 돌아간다.
		state.players.sort_custom(func(a: MatchPlayer, b: MatchPlayer) -> bool: return a.seat < b.seat)
		if state.round_number >= config.rounds:
			finale.begin(false)
			return
		state.round_number += 1
		_begin_table()
		return
	_begin_turn()


## 과녁 묶기 벌칙 시작(2026-11-23 사용자 요청). 꼴찌를 점수 과녁판에 묶고 판을 돌린다 → 나머지가 거기에 던진다.
## 벌칙을 끈 방·혼자 하는 방은 그냥 끝낸다. 다트 단계를 그대로 쓰므로 차례·시간 제한·봇 투척이 평소와 같다.
## [2026-12-21] 경기 끝에는 FinaleHost 가 벌칙을 뽑고, 과녁 묶기가 나왔을 때만 loser 를 넣어 부른다.
func _begin_punish(loser: MatchPlayer = _punish_loser()) -> void:
	if not room_settings.punishment or loser == null or state.players.size() < 2:
		_set_phase(MatchState.Phase.FINISHED, 0)
		return
	clear_for_finale()
	state.punish_target = loser.peer_id
	state.punish_angle = 0.0
	state.punish_spin = 0.0
	state.punish_dir = 1
	var throwers: int = state.players.size() - 1
	var each: int = maxi(2, ceili(float(PUNISH_TOTAL_DARTS) / float(throwers)))
	for player in state.players:
		player.darts = 0 if player.peer_id == loser.peer_id else each
	notice = "벌칙 · 꼴찌 %s 과녁판에 묶였다 — 한 사람 %d발 · 머리 +%d · 몸통 +%d 토큰을 가져온다 (꼴찌는 A·D 로 판을 돌린다)" % [
		loser.display_name, each, PlayerWallet.PUNISH_HEAD, PlayerWallet.PUNISH_BODY]
	add_feed(feed_entry("dizzy", loser, "꼴찌 · 과녁판에 묶였다"))
	state.turn_index = -1
	_advance_punish()


## 경기에서 쓰던 것(손패 · 걸린 효과 · 지뢰 · 남은 다트)을 치우고 벌칙 기록을 비운다.
func clear_for_finale() -> void:
	state.mines.clear()
	state.darts_left = 0
	for player in state.players:
		player.clear_effects()
		player.hand.clear()
		player.pending_card = -1
		player.pending_slot = -1
		player.punish_hits = 0
		player.punish_heads = 0
		player.punish_tokens = 0
		player.speed_scale = 1.0
		player.darts = 0


## 벌칙 회전을 한 프레임 굴린다. 방장과 손님이 같은 식으로 굴리고, 방장이 보내는 스냅샷이 틈틈이 다시 맞춘다.
## 가속이 있어서 묶인 사람이 방향을 바꿔도 곧바로 뒤집히지 않는다(다트가 날아오는 동안 홱 피하지 못하게).
func _tick_punish_spin(delta: float) -> void:
	state.punish_spin = move_toward(state.punish_spin, float(state.punish_dir) * PUNISH_SPIN_SPEED, PUNISH_SPIN_ACCEL * delta)
	state.punish_angle += state.punish_spin * delta


## 묶인 사람이 판을 돌릴 방향을 바꾼다(-1 = 왼쪽 · 1 = 오른쪽). 손님은 방장에게 부탁한다.
func request_punish_spin(direction: int) -> void:
	if multiplayer.is_server() or session == null:
		_accept_punish_spin(local_peer_id, direction)
	else:
		session.request_game_action.rpc_id(1, "punish_spin", [state.match_id, direction])


## 방장만: 지금 과녁판에 묶여 있는 사람이 보낸 방향만 받는다.
func _accept_punish_spin(sender: int, direction: int) -> void:
	if not multiplayer.is_server() or state.punish_target == 0 or sender != state.punish_target or direction == 0:
		return
	var want: int = 1 if direction > 0 else -1
	if want == state.punish_dir:
		return
	state.punish_dir = want
	_publish()


## 벌칙 대상 = 점수가 가장 낮은 사람. 동점이면 자리 순서상 뒤쪽(F6 RoundRules.loser 와 같은 규칙).
func _punish_loser() -> MatchPlayer:
	var rows: Array[Dictionary] = state.ranking()
	return rows[rows.size() - 1].player if not rows.is_empty() else null


## 벌칙 차례 넘기기: 묶인 꼴찌는 건너뛰고, 한 바퀴를 다 돌면 경기를 끝낸다.
func _advance_punish() -> void:
	state.turn_index += 1
	while state.turn_index < state.players.size() and state.players[state.turn_index].peer_id == state.punish_target:
		state.turn_index += 1
	if state.turn_index >= state.players.size():
		state.turn_index = 0
		var victim: MatchPlayer = state.find_player(state.punish_target)
		if victim != null:
			notice = "벌칙 끝 · %s 가 %d대 맞았다(머리 %d) · 토큰 %+d" % [victim.display_name, victim.punish_hits,
				victim.punish_heads, PlayerWallet.match_reward(0, true, victim.punish_tokens)]
		if state.finale.is_empty():
			_set_phase(MatchState.Phase.FINISHED, 0)
		else:
			finale.after_act()
		return
	_begin_turn()


## 벌칙 한 발. 점수는 없다 — 돌아가는 판 위의 몸 어디에 맞았는지만 센다.
## 판정은 회전을 되돌린 자리(BoardChaos.locate)로 한다 → 몸은 판과 함께 돌지만 치수는 고정이다.
## [2026-12-05] 맞힌 부위(punish_part = "head"/"body")를 last_hit 에 남긴다 → 모든 화면이 "MISS" 대신 HEADSHOT!/HIT! 를 띄운다
##   (예전에는 점수 0 인 발이라 점수 글자가 MISS 로 떴다). 맞힌 사람이 부위별 토큰을 꼴찌에게서 가져온다.
func _land_punish_dart() -> void:
	var victim: MatchPlayer = state.find_player(state.punish_target)
	var thrower: MatchPlayer = state.active_player()
	var shape: Dictionary = BoardChaos.spun(state.punish_angle)
	var part: String = ""
	for flight: Dictionary in _pending_hit.get("flights", [_pending_hit]):
		if bool(flight.get("shutter_hit", false)) or bool(flight.get("infill_hit", false)):
			continue
		var aim := Vector2(float(flight.x), float(flight.y))
		var struck: String = BoardVictim.part(BoardChaos.locate(aim, shape, BoardView.BoardArt.BACKING_RATIO))
		# 한 번에 여러 발(갈래 다트)이 맞으면 머리를 먼저 친다.
		if struck == "head" or (struck == "body" and part.is_empty()):
			part = struck
	_pending_hit.points = 0
	if not part.is_empty() and victim != null:
		var tokens: int = PlayerWallet.punish_tokens(part)
		var where: String = "머리" if part == "head" else "몸통"
		victim.punish_hits += 1
		if part == "head":
			victim.punish_heads += 1
		victim.punish_tokens -= tokens
		if thrower != null and thrower != victim:
			thrower.punish_tokens += tokens
		_pending_hit.punish_part = part
		_pending_hit.reason = "%s %s 명중! 토큰 +%d" % [victim.display_name, where, tokens]
		if thrower != null:
			add_feed(feed_entry("dizzy", thrower, "벌칙 %s 명중 +%d" % [where, tokens], victim))
	else:
		_pending_hit.reason = "벌칙 · 빗나감"
	state.last_hit = _pending_hit.duplicate()
	_pending_hit.clear()
	if state.darts_left > 0 and _now() < _turn_end:
		_set_phase(MatchState.Phase.AIMING, _turn_end - _now())
	else:
		state.darts_left = 0
		_set_phase(MatchState.Phase.SETTLING, config.settle_seconds)


## 라운드 사이 테이블 집합. 지난 라운드의 슬로우는 여기서 풀어, 자리로 걸어올 때는 정상 속도다.
func _begin_table() -> void:
	if cards != null: cards.end_round()
	_pending_hit.clear()
	for player in state.players:
		player.speed_scale = 1.0
	if not TABLE_BETWEEN_ROUNDS or (room_settings.social_lobby and not room_settings.cards_enabled):
		_begin_cards()
		return
	notice = "모두 자리에 앉으면 카드를 나눠 줍니다."
	_set_phase(MatchState.Phase.TABLE, config.table_seconds)


func _everyone_seated() -> bool:
	if not check_seated.is_valid():
		return true
	var bot_walking: bool = false
	for player in state.players:
		if check_seated.call(player.peer_id):
			continue
		if not player.is_bot:
			return false
		bot_walking = true
	return not bot_walking or _now() >= _phase_end - config.table_seconds + BOT_SEAT_WAIT


## 전원 착석 또는 제한시간 종료. 서 있는 사람은 자기 자리로 옮기고 다음 라운드 동안 슬로우를 건다.
func _close_table() -> void:
	if state.phase != MatchState.Phase.TABLE:
		return
	var late := PackedStringArray()
	for player in state.players:
		if not check_seated.is_valid() or check_seated.call(player.peer_id):
			continue
		if force_seat.is_valid():
			force_seat.call(player.peer_id)
		if player.is_bot:
			continue
		player.speed_scale = config.slow_speed_scale
		late.append(player.display_name)
	var late_text: String = ""
	if not late.is_empty():
		late_text = "지각: %s — 자동 착석, 이번 라운드 이동 속도 %d%%" % [", ".join(late), roundi(config.slow_speed_scale * 100)]
	# 다음 라운드도 다트 전에 카드를 채운다(지각 알림은 그대로 앞에 남긴다).
	_begin_cards(late_text)


func sync_roster(room: RoomState) -> void:
	if state.phase == MatchState.Phase.WAITING:
		state.players.clear()
		for identity in room.players:
			var player := MatchPlayer.new()
			player.peer_id = identity.peer_id
			player.display_name = identity.display_name
			player.seat = identity.seat
			player.is_bot = identity.is_bot
			state.players.append(player)
		return
	if not multiplayer.is_server() or state.players.is_empty(): return
	var active_id: int = state.active_player().peer_id
	var was_last: bool = state.turn_index == state.players.size() - 1
	var removed_active: bool = false
	var removed: bool = false
	for player in state.players.duplicate():
		if room.find_player(player.peer_id) == null:
			removed_active = removed_active or player.peer_id == active_id
			state.players.erase(player)
			removed = true
	if not removed:
		return
	if state.players.size() < (1 if room_settings.solo else RoomState.MIN_PLAYERS):
		state.turn_index = 0
		if cards != null: cards.end_round()
		notice = "참가자가 2명 미만이어서 경기를 종료했습니다."
		_pending_hit.clear()
		_set_phase(MatchState.Phase.FINISHED, 0)
		return
	if state.phase == MatchState.Phase.FINISHED:
		state.turn_index = mini(state.turn_index, state.players.size() - 1)
		_publish()
		return
	if state.phase == MatchState.Phase.FINALE:
		state.turn_index = 0
		finale.drop_missing()
		return
	if cards != null:
		cards.drop_missing()
	if state.phase == MatchState.Phase.CARDS:
		_publish()
		return
	if state.phase == MatchState.Phase.TABLE:
		# 집합 중에는 다음 라운드 첫 차례(0번)가 이미 정해져 있다. 남은 사람으로 집합을 계속한다.
		state.turn_index = 0
		_publish()
		return
	if state.punish_target != 0:
		# [2026-12-24] 과녁 묶기 도중: 묶인 꼴찌가 나갔으면 던질 곳이 없으니 벌칙을 끝내고, 던지던 사람이 나갔으면 다음 사람에게 넘긴다.
		# 라운드 규칙(아래)을 타면 빈 과녁에 계속 던지거나 축하 없이 끝났다.
		finale.drop_missing_on_wheel()
		var target_gone: bool = state.find_player(state.punish_target) == null
		if target_gone or removed_active:
			_pending_hit.clear()
			state.turn_index = state.players.size() if target_gone else state.turn_index - 1
			_advance_punish()
			return
	if removed_active:
		if was_last:
			state.turn_index = 0
			if state.round_number >= config.rounds:
				if cards != null: cards.end_round()
				_pending_hit.clear()
				_set_phase(MatchState.Phase.FINISHED, 0)
				return
			state.round_number += 1
			_begin_table()
			return
		# 지워진 자리 다음 순서로 진행하며 비행 중 이탈한 투척은 취소한다.
		state.turn_index = mini(state.turn_index, state.players.size() - 1)
		_begin_turn()
	else:
		for index in range(state.players.size()):
			if state.players[index].peer_id == active_id:
				state.turn_index = index
		_publish()


func developer_skip() -> void:
	if multiplayer.is_server() and developer_enabled:
		_timeout_turn()


## [개발자 모드] 카드 시험대: 손패와 상관없이 카드 한 장을 바로 쓴다. 못 쓰면 이유를 돌려준다.
## 방장 화면에서만 부른다(ui/settings_panel.gd) — 클라이언트는 이 길로 들어올 수 없다.
func developer_card(peer_id: int, type: int, target_peer: int) -> String:
	if not multiplayer.is_server() or not developer_enabled:
		return "방장의 개발자 모드에서만 쓸 수 있습니다"
	if cards == null:
		return "이 방은 카드를 쓰지 않습니다"
	return cards.developer_play(peer_id, type, target_peer)


## [개발자 모드] 직접 조준·선택하는 카드를 쓰지 않고 손에 들려 준다(MatchCards.developer_hold). 못 들면 이유.
func developer_hold_card(peer_id: int, type: int) -> String:
	if not multiplayer.is_server() or not developer_enabled:
		return "방장의 개발자 모드에서만 쓸 수 있습니다"
	if cards == null:
		return "이 방은 카드를 쓰지 않습니다"
	return cards.developer_hold(peer_id, type)


## 카드 조합 테스트에서 source 가 쓴 카드가 실제로 걸리는 사람. wanted = 고른 대상(0 = 안 고름).
## 대상 없는 카드는 쓴 사람, 과녁 카드는 던지는 사람(나)으로 정해져 있다. 설정 창 표시와 테스트가 같이 쓴다.
func card_test_target(source: int, type: int, wanted: int) -> int:
	match CardCatalog.reach(type):
		CardCatalog.Reach.NONE: return source
		CardCatalog.Reach.BOARD: return local_peer_id
	var others_only: bool = CardCatalog.reach(type) == CardCatalog.Reach.OTHERS
	if state.find_player(wanted) != null and not (others_only and wanted == source):
		return wanted
	# 안 골랐으면 모두 나에게. 내가 쓰는 카드 중 나에게 못 쓰는 카드 · 고르는 카드만 봇에게.
	if source == local_peer_id and (others_only or int(CardCatalog.card(type).target) == CardCatalog.Target.PICK):
		for other: MatchPlayer in state.players:
			if other.peer_id != source:
				return other.peer_id
	return local_peer_id


## 같은 맵의 혼자 플레이 대기실에서 조합 한 턴을 바로 연다. selection = 쓰는 사람 → 카드, targets = 쓰는 사람 → 고른 대상.
func start_card_test(selection: Dictionary, targets: Dictionary = {}) -> void:
	if not multiplayer.is_server() or not developer_enabled or not room_settings.solo or state.phase != MatchState.Phase.WAITING:
		return
	var thrower := state.find_player(local_peer_id)
	if thrower == null:
		return
	card_test_active = true
	state.turn_index = state.players.find(thrower)
	cards = MatchCards.new(self)
	cards.begin_round()
	_refill_darts()
	_begin_turn()
	var failures: PackedStringArray = []
	var participants := state.players.duplicate()
	# 무효(판 초기화)는 지울 효과가 먼저 걸려 있어야 하므로 맨 나중에 쓴다. 나머지는 자리 순서대로 적용한다.
	for reset_pass: bool in [false, true]:
		for player: MatchPlayer in participants:
			var type: int = int(selection.get(player.peer_id, -1))
			if not CardCatalog.is_available(type):
				continue
			if (str(CardCatalog.card(type).effect) == "nullify") != reset_pass:
				continue
			var target: int = card_test_target(player.peer_id, type, int(targets.get(player.peer_id, 0)))
			# 내가 고른 카드가 직접 조준·선택하는 카드(끌어당기기·속박·정밀 조정 등)면 바로 쓰지 않고 손에 들려 준다.
			var hold: bool = player == thrower and CardCatalog.player_picks(type)
			var problem: String = developer_hold_card(player.peer_id, type) if hold else developer_card(player.peer_id, type, target)
			if not problem.is_empty():
				failures.append("%s: %s (%s)" % [player.display_name, CardCatalog.card(type).name, problem])
	notice = "카드 조합 테스트 · Esc에서 다시 시작" if failures.is_empty() else "적용 실패 · " + " / ".join(failures)
	_publish()


## [개발자 모드] 점수를 직접 넣는다.
func developer_set_score(peer_id: int, points: int) -> void:
	if not multiplayer.is_server() or not developer_enabled:
		return
	var player: MatchPlayer = state.find_player(peer_id)
	if player == null:
		return
	player.score = maxi(0, points)
	if cards != null:
		cards.developer_set_score(peer_id, player.score)
	_publish()


## [개발자 모드] 걸려 있는 카드 효과를 전부 지운다.
func developer_clear_effects() -> void:
	if not multiplayer.is_server() or not developer_enabled or cards == null:
		return
	cards.developer_clear_effects()
	notice = "개발자: 카드 효과를 모두 지웠습니다."
	_publish()


func developer_bot_turn(bot_id: int) -> void:
	if not multiplayer.is_server() or not developer_enabled or state.phase != MatchState.Phase.AIMING:
		return
	var bot := state.find_player(bot_id)
	if bot == null or not bot.is_bot:
		return
	_timeout_turn()
	state.turn_index = state.players.find(bot)
	notice = "F4 시험: 봇 차례로 변경했습니다. 정상 경기 순서와 달라질 수 있습니다."
	_begin_turn()


func restart() -> void:
	if room_settings.social_lobby and state.phase == MatchState.Phase.FINISHED:
		if session != null: session.return_to_lobby()
		return
	if not multiplayer.is_server():
		if session != null and session.is_room_host():
			session.request_game_action.rpc_id(1, "restart", [])
		return
	if not multiplayer.is_server() or state.phase != MatchState.Phase.FINISHED or state.players.size() < 2:
		return
	for player in state.players:
		player.score = 0
		player.speed_scale = 1.0
		player.punish_hits = 0
		player.punish_heads = 0
		player.punish_tokens = 0
		player.hand.clear()
	state.punish_target = 0
	state.punish_angle = 0.0
	state.punish_spin = 0.0
	state.punish_dir = 1
	state.finale = {}
	state.round_number = 1
	state.turn_index = 0
	state.last_hit = {}
	_pending_hit.clear()
	_last_requests.clear()
	_idle_turns.clear()
	notice = "재경기를 시작했습니다."
	_begin_cards()


func _set_phase(phase: MatchState.Phase, duration: float) -> void:
	state.phase = phase
	if phase == MatchState.Phase.FINISHED: state.mines.clear()
	_phase_end = _now() + duration
	_publish()


func _publish() -> void:
	state.revision += 1
	var snapshot := state.to_snapshot()
	snapshot["config"] = config.to_snapshot()
	snapshot["seconds"] = remaining_seconds()
	snapshot["disrupt"] = disrupt_left()
	snapshot["fuse"] = fuse_left()
	snapshot["notice"] = notice
	snapshot["chaos"] = board_ages()
	if session != null:
		session.receive_game_event.rpc("match", snapshot)
	changed.emit()


func _receive_state(snapshot: Dictionary) -> void:
	if snapshot.match_id != state.match_id or snapshot.revision <= state.revision:
		return
	state = MatchState.from_snapshot(snapshot)
	config = MatchConfig.from_snapshot(snapshot.config)
	_remote_seconds = snapshot.seconds
	_remote_disrupt = float(snapshot.get("disrupt", 0.0))
	_remote_fuse = float(snapshot.get("fuse", -1.0))
	_received_at = _now()
	notice = snapshot.notice
	var chaos: Variant = snapshot.get("chaos", {})
	_chaos_ages = chaos if chaos is Dictionary else {}
	changed.emit()


## 지금 다트 머신 과녁 모양(BoardChaos.pose). 방장은 직접 세고, 손님은 받은 값에 흐른 시간을 더한다.
## 다트 단계(조준·비행)가 아니면 늘 제자리 모양이다.
func chaos_shape() -> Dictionary:
	if state.phase not in DART_PHASES:
		return BoardChaos.rest()
	# 벌칙 회전은 방장이 적분해 보낸 각도를 모두가 같이 굴린다(_tick_punish_spin) — 손님도 제 화면에서 이어 돌린다.
	if state.punish_target != 0:
		return BoardChaos.spun(state.punish_angle)
	if multiplayer.is_server() or session == null:
		return shape_at(0.0)
	return BoardChaos.from_ages(_chaos_ages, _now() - _received_at)


## 방장이 보는 elapsed 초 뒤 과녁 모양. 비행 판정이 "다트가 닿을 때의 판"을 보는 데 쓴다.
## 벌칙 회전은 묶인 사람이 도중에 바꿀 수 있으므로 이 예측은 어림이다 — **맞았는지는 꽂히는 순간의 각도로 센다**(_land_punish_dart).
func shape_at(elapsed: float) -> Dictionary:
	if state.punish_target != 0:
		return BoardChaos.spun(state.punish_angle + state.punish_spin * elapsed)
	return BoardChaos.from_ages(board_ages(), elapsed)


## 방장이 세는 카드 과녁 효과 시각. 벌칙 회전은 여기 들어가지 않는다(상태의 punish_angle 이 소유한다).
func board_ages() -> Dictionary:
	return cards.chaos_ages() if cards != null else {}


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func request_card(action: String, value: int = 0) -> void:
	if session == null: return
	if session.is_host():
		note_activity(local_peer_id)
		if cards != null: cards.action(local_peer_id, action, value)
	else: session.request_game_action.rpc_id(1, "card", [state.match_id, action, value])

func add_feed(text: String) -> void:
	state.feed.append(text.left(160))
	while state.feed.size() > 5: state.feed.pop_front()


## 킬로그 칸 구분(탭). 이름은 strip_escapes 로 탭이 빠지므로 섞이지 않는다.
## 2026-10-30: 처음엔 보이지 않는 제어 글자(U+001F)를 썼는데, Godot JSON 이 그 글자를 이스케이프하지 않아
## 상태 JSON 을 읽는 쪽(네트워크 시험의 파이썬)이 깨졌다. JSON 이 \t 로 적는 탭으로 바꿨다.
const FEED_SEPARATOR := "\t"

## 킬로그 한 줄(화면 오른쪽 위 칩으로 그린다). 칸은 FEED_SEPARATOR 로 나눈다.
## 형식: 아이콘 · 주체 자리 · 주체 이름 · 내용 · 대상 자리 · 대상 이름 (자리 -1 = 없음).
## 자리 번호가 있어 화면마다 자리 색으로 이름을 칠한다(배틀그라운드 킬로그처럼 "누가 [무엇으로] 누구를").
static func feed_entry(icon: String, actor: MatchPlayer, text: String, target: MatchPlayer = null) -> String:
	return FEED_SEPARATOR.join(PackedStringArray([icon, str(actor.seat if actor != null else -1), actor.display_name if actor != null else "",
		text, str(target.seat if target != null else -1), target.display_name if target != null else ""]))
