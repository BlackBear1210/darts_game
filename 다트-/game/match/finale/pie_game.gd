extends RefCounted
## 파이 던지기의 심판(방장만). 의자가 어디 있는지 · 누가 몇 개 남았는지 · 닿은 파이가 맞았는지를 정하고, 봇의 손과 발이 된다.
## 그림은 모른다 — 정한 것을 짧은 사건으로 알리면 각 화면(acts/pie.gd)이 그린다. 매 프레임 보내는 것은 없다.
##
## 사건(MatchController.announce_finale):
##   {what: "throw", id, by, at: Vector2(겨눈 자리), left}   파이 하나가 손을 떠났다. FLY 초 뒤에 닿는다
##   {what: "land", id, victim, part, tokens}               그 파이가 닿은 결과. victim 0 = 빗나감
##   {what: "lean", by, x, v, way}                          의자가 방향을 바꿨다. 다음에 바뀔 때까지 식(PieRules.slide)으로 이어진다
##   {what: "finish", escaped, hits}                        던지기 끝. escaped = 잘 피했다

const PieRules = preload("res://game/match/finale/pie_rules.gd")
## 던질 사람이 아무도 없을 때(전원 벌칙) 무대 밖에서 던지는 손.
const NOBODY: int = 0

var _match: MatchController
var _random: RandomNumberGenerator
## 꼴찌 peer → {x, v, way, at} · 구간. at = 그 값을 잰 시각(막 시작부터 초).
var _seats: Dictionary = {}
var _lanes: Dictionary = {}
## 던지는 사람 peer → 남은 파이 · 다시 던질 수 있는 시각.
var _left: Dictionary = {}
var _ready_at: Dictionary = {}
var _air: Array[Dictionary] = []
## 봇이 다음에 던질 시각 · 의자를 밀 계획 [시각, 방향].
var _bot_throw: Dictionary = {}
var _bot_lean: Dictionary = {}
var _count: int = 0
var _hits: int = 0
var _done: bool = false


func _init(controller: MatchController, random: RandomNumberGenerator) -> void:
	_match = controller
	_random = random
	var state: MatchState = _match.state
	var losers: Array = state.finale.losers
	for index in range(losers.size()):
		_seats[losers[index]] = {"x": 0.0, "v": 0.0, "way": 0.0, "at": 0.0}
		_lanes[losers[index]] = PieRules.lane(index, losers.size())
		_bot_lean[losers[index]] = [PieRules.OPEN_AT, 0.0]
	for player: MatchPlayer in state.players:
		if not player.peer_id in losers:
			_left[player.peer_id] = PieRules.each(state.players.size() - losers.size())
	if _left.is_empty():
		_left[NOBODY] = PieRules.PIES
	for peer: int in _left:
		_ready_at[peer] = PieRules.OPEN_AT
		_bot_throw[peer] = PieRules.OPEN_AT + _random.randf_range(0.3, 1.1)


## t = 막이 시작된 뒤 지난 시간. 방장 화면이 매 프레임 부른다.
func tick(t: float) -> void:
	if _done:
		return
	if t >= PieRules.OPEN_AT and t < PieRules.CLOSE_AT:
		for peer: int in _left:
			if _is_bot(peer) and int(_left[peer]) > 0 and t >= float(_bot_throw[peer]):
				_bot_throws(peer, t)
		for peer: int in _seats:
			if _is_bot(peer) and t >= float(_bot_lean[peer][0]):
				lean(peer, _bot_lean[peer][1], t)
				_bot_lean[peer] = [t + _random.randf_range(0.5, 1.3), float(_random.randi_range(-1, 1))]
	while not _air.is_empty() and t >= float(_air[0].land):
		_judge(_air.pop_front())
	var empty: bool = _air.is_empty() and _left.values().all(func(left: int) -> bool: return left <= 0)
	if empty or (t >= PieRules.CLOSE_AT and _air.is_empty()):
		_done = true
		_match.announce_finale({"what": "finish", "escaped": PieRules.escaped(_hits, _seats.size()), "hits": _hits})
		# 파이가 떨어졌으면 남은 시간을 기다리지 않는다.
		if t < PieRules.CLOSE_AT:
			_match.hurry_finale(PieRules.SECONDS - PieRules.CLOSE_AT)


## 던져 달라는 부탁. 순서 · 남은 개수 · 시간을 확인한다.
func throw(peer: int, at: Vector2, t: float) -> void:
	if _done or t < PieRules.OPEN_AT or t >= PieRules.CLOSE_AT or int(_left.get(peer, 0)) <= 0 or t < float(_ready_at.get(peer, 0.0)):
		return
	var aim := Vector2(clampf(at.x, -3.2, 3.2), clampf(at.y, 0.1, 2.8))
	_left[peer] = int(_left[peer]) - 1
	_ready_at[peer] = t + PieRules.REST
	_count += 1
	_air.append({"id": _count, "by": peer, "at": aim, "land": t + PieRules.FLY})
	_match.announce_finale({"what": "throw", "id": _count, "by": peer, "at": aim, "left": _left[peer]})
	for victim: int in _seats:
		if _is_bot(victim) and _random.randf() < 0.55: _bot_dodges(victim, aim.x, t)


func lean(peer: int, way: float, t: float) -> void:
	if not _seats.has(peer) or t < PieRules.OPEN_AT or t >= PieRules.CLOSE_AT:
		return
	var now: Vector2 = _seat_at(peer, t)
	_seats[peer] = {"x": now.x, "v": now.y, "way": signf(way), "at": t}
	_match.announce_finale({"what": "lean", "by": peer, "x": now.x, "v": now.y, "way": signf(way)})


## 경기를 나간 사람을 뺀다.
func drop_missing() -> void:
	for table: Dictionary in [_seats, _left]:
		for peer: int in table.keys():
			if peer != NOBODY and _match.state.find_player(peer) == null: table.erase(peer)


func _seat_at(peer: int, t: float) -> Vector2:
	return PieRules.slide(_seats[peer], (_lanes[peer] as Vector2).y, maxf(0.0, t - float(_seats[peer].at)))


func _judge(pie: Dictionary) -> void:
	var victim: int = 0
	var part: String = ""
	for peer: int in _seats:
		var seat_x: float = (_lanes[peer] as Vector2).x + _seat_at(peer, pie.land).x
		var hit: String = PieRules.part(Vector2(pie.at.x - seat_x, pie.at.y))
		if not hit.is_empty():
			victim = peer
			part = hit
			break
	var tokens: int = PieRules.tokens(part) if _seats.size() == 1 else 0
	if part == "face" or part == "body":
		_hits += 1
		_settle(victim, int(pie.by), part, tokens)
	_match.announce_finale({"what": "land", "id": pie.id, "victim": victim, "part": part, "tokens": tokens})


## 과녁 묶기와 같은 장부에 적는다(MatchPlayer.punish_tokens → 결과 화면과 지갑이 읽는다).
func _settle(victim: int, by: int, part: String, tokens: int) -> void:
	var loser: MatchPlayer = _match.state.find_player(victim)
	var thrower: MatchPlayer = _match.state.find_player(by)
	loser.punish_hits += 1
	if part == "face": loser.punish_heads += 1
	loser.punish_tokens -= tokens
	if thrower != null: thrower.punish_tokens += tokens


func _is_bot(peer: int) -> bool:
	var player: MatchPlayer = _match.state.find_player(peer)
	return peer == NOBODY or (player != null and player.is_bot)


## 봇은 의자가 갈 자리를 어림해서 던진다. 손이 떨려 절반쯤 맞는다.
func _bot_throws(peer: int, t: float) -> void:
	_bot_throw[peer] = t + _random.randf_range(0.9, 1.9)
	if _seats.is_empty():
		return
	var victim: int = _seats.keys()[_random.randi_range(0, _seats.size() - 1)]
	var x: float = (_lanes[victim] as Vector2).x + _seat_at(victim, t + PieRules.FLY).x
	throw(peer, Vector2(x + _random.randfn(0.0, 0.26), PieRules.FACE_Y + _random.randfn(-0.08, 0.20)), t)


## 봇 꼴찌는 조금 늦게 알아채고 파이 반대쪽으로 민다.
func _bot_dodges(victim: int, at_x: float, t: float) -> void:
	var off: float = (_lanes[victim] as Vector2).x + _seat_at(victim, t).x - at_x
	_bot_lean[victim] = [t + _random.randf_range(0.14, 0.38), signf(off) if absf(off) > 0.02 else 1.0]
