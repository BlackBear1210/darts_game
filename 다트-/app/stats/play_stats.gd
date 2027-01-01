extends Node
## 플레이 기록을 센다: 판 수 · 걸린 시간 · 차례 · 다트 · 카드 · 방해 · 튜토리얼. 보내기는 stats_sender.gd 가 한다. class_name 을 만들지 않고 preload 로 부른다.
##
## [누구 것] 각자 자기 화면에서 자기 것만 센다. 봇 · 다른 사람 · 튜토리얼 다트 · 경기 끝 벌칙 다트 · 카드 시험은 세지 않는다.
## [경계] 경기 상태를 읽기만 한다. 규칙이나 화면을 바꾸지 않는다.
##
## 보내는 이름(출시한 뒤 이름을 바꾸면 예전 기록과 이어지지 않는다). mode = solo(사람 1명) · multi:
##   play:minutes              게임을 켜 둔 시간(MINUTES_STEP 분마다 한 번)
##   match:start:<mode>        시작한 판(값 = 자리 수, 봇 포함)
##   match:finish:<mode>       끝까지 한 판(값 = 분)
##   match:leave:<mode>        중간에 나간 판(값 = 분)
##   match:rank:<mode>         끝까지 한 판의 내 등수
##   match:round:<n>           나간 판에서 하고 있던 라운드
##   match:room:<n>p · match:preset:<놀이 방식>   방장만: 사람 n 명이 · 그 놀이 방식으로 한 판 시작
##   turn:full|late:<mode>     한 판에서 받은 다트를 다 던진 차례 수 · 시간이 모자라 남긴 차례 수
##   turn:left:<mode>          시간이 모자라 못 던진 다트 수
##   turn:seconds:<mode>       내 차례 하나에 걸린 평균 초(앞의 방해 시간 포함)
##   dart:thrown|missed|average:<mode>   한 판에서 과녁에 던진 수 · 0점인 수 · 한 발 평균 점수
##   dart:stray|person:<mode>  과녁 말고 딴 데로 던진 수 · 그중 사람을 맞힌 수
##   dart:blocked|block:<mode> 과녁에 던졌는데 몸에 막힌 수 · 내가 몸으로 막은 수
##   card:dealt|used:<카드 id>  한 판에서 받은 장수 · 쓴 장수
##   round:cards:<n>           한 판에서 카드를 n 장 쓴 라운드 수
##   hinder:give|take:<mode>   남에게 쓴 카드 장수 · 남이 나에게 쓴 카드 장수
##   style:<갈래>              끝까지 한 판의 노는 방식(_style)
## 0 이면 보내지 않는 것: turn · stray · person · blocked · block · hinder. 한 판 평균은 합계 ÷ 판 수로 본다(하루 500개 한도를 아낀다).
##   tutorial:start · tutorial:finish · tutorial:quit:<단계>

const StatsSender = preload("res://app/stats/stats_sender.gd")
const CardCatalog = preload("res://game/card_round/rules/card_catalog.gd")
const MINUTES_STEP: int = 5
## RoomSettings.PRESETS 순서.
const PRESET_NAMES: Array[String] = ["casual", "party", "classic"]

var sender := StatsSender.new()
## 경기 화면(game/game.gd GameView). 첫 화면에서 경기 스크립트까지 읽지 않도록 바탕 형으로 적는다(app/main.gd).
var _game: Node3D
var _controller: MatchController
var _playing: bool = false
var _match_id: int = 0
var _mode: String = ""
var _started_at: int = 0
## 지난번에 본 내 손패. 카드를 나눠 준 뒤 늘어난 장수가 받은 장수다.
var _hand: Array[int] = []
## 마지막으로 센 투척 번호(MatchState.last_hit.throw_id).
var _seen_throw: int = 0
var _thrown: int = 0
var _missed: int = 0
var _points: float = 0.0
## 지금 내 차례: 번호(0 = 내 차례가 아님) · 시작한 시각.
var _turn_id: int = 0
var _turn_from: int = 0
## 끝난 내 차례: 수 · 걸린 시간(밀리초) · 받은 다트.
var _turns: int = 0
var _turn_time: int = 0
var _given: int = 0
var _round: int = 0
var _round_used: int = 0
## 라운드에 쓴 장수 → 그런 라운드 수.
var _rounds: Dictionary[int, int] = {}
## 0 이면 안 보내는 것: 이름 → 값.
var _counts: Dictionary[String, int] = {}
## 카드 id → 장수.
var _dealt: Dictionary[String, int] = {}
var _used: Dictionary[String, int] = {}


func _ready() -> void:
	add_child(sender)
	var clock := Timer.new()
	clock.wait_time = MINUTES_STEP * 60.0
	clock.timeout.connect(func() -> void: sender.add("play:minutes", MINUTES_STEP))
	add_child(clock)
	clock.start()


## 게임이 꺼질 때. 남은 기록은 파일에 두었다가 다음에 켤 때 보낸다.
func _exit_tree() -> void:
	unwatch()
	sender.save()


## 경기 화면이 생겼다(app/main.gd).
func watch(game: Node3D) -> void:
	_game = game
	if game.tutorial != null:
		sender.add("tutorial:start", 1)
		return
	_controller = game.controller
	_controller.changed.connect(_on_changed)
	_controller.card_played.connect(_on_card_played)
	_game.connect("stray_thrown", _on_stray_thrown)


## 경기 화면이 사라진다: 방을 나갔거나, 연결이 끊겼거나, 게임을 껐다.
func unwatch() -> void:
	if _game == null:
		return
	if _game.tutorial != null:
		sender.add("tutorial:finish" if _game.tutorial.is_finished() else "tutorial:quit:" + _game.tutorial.step_name(), 1)
	else:
		if _playing:
			_end("leave")
		_controller.changed.disconnect(_on_changed)
		_controller.card_played.disconnect(_on_card_played)
		_game.disconnect("stray_thrown", _on_stray_thrown)
	_game = null
	_controller = null


func _on_changed() -> void:
	var state: MatchState = _controller.state
	if _playing and (state.phase == MatchState.Phase.WAITING or state.match_id != _match_id):
		_end("leave")
	var me: MatchPlayer = state.find_player(_controller.local_peer_id)
	if me == null or _controller.card_test_active:
		return
	if not _playing:
		# 경기 끝 벌칙도 다트 단계를 다시 쓴다 → 새 판으로 세지 않는다.
		if state.phase in [MatchState.Phase.WAITING, MatchState.Phase.FINALE, MatchState.Phase.FINISHED] or state.punish_target != 0:
			return
		_begin(state)
	if state.round_number != _round:
		_end_round()
		_round = state.round_number
	_count_dealt(state, me)
	_count_dart(state)
	_count_turn(state, me)
	if state.phase in [MatchState.Phase.FINALE, MatchState.Phase.FINISHED]:
		_end("finish")


func _begin(state: MatchState) -> void:
	var people: int = state.players.filter(func(player: MatchPlayer) -> bool: return not player.is_bot).size()
	_playing = true
	_match_id = state.match_id
	_mode = "solo" if people == 1 else "multi"
	_started_at = Time.get_ticks_msec()
	_hand.clear()
	_seen_throw = int(state.last_hit.get("throw_id", 0))
	_thrown = 0
	_missed = 0
	_points = 0.0
	_dealt.clear()
	_used.clear()
	_turn_id = 0
	_turns = 0
	_turn_time = 0
	_given = 0
	_round = state.round_number
	_round_used = 0
	_rounds.clear()
	_counts.clear()
	sender.add("match:start:" + _mode, state.players.size())
	if multiplayer.is_server():
		sender.add("match:room:%dp" % people, 1)
		sender.add("match:preset:" + PRESET_NAMES[_controller.room_settings.preset], 1)


## how = "finish" · "leave".
func _end(how: String) -> void:
	_playing = false
	sender.add("match:%s:%s" % [how, _mode], snappedf((Time.get_ticks_msec() - _started_at) / 60000.0, 0.1))
	if how == "finish":
		_end_round()
		for row: Dictionary in _controller.state.ranking():
			if row.player.peer_id == _controller.local_peer_id:
				sender.add("match:rank:" + _mode, row.rank)
		if _given > 0 and not _dealt.is_empty():
			sender.add("style:" + _style(), 1)
	else:
		sender.add("match:round:%d" % _round, 1)
	for id: String in _counts:
		sender.add("%s:%s" % [id, _mode], _counts[id])
	if _turns > 0:
		sender.add("turn:seconds:" + _mode, snappedf(_turn_time / 1000.0 / _turns, 0.1))
	for used: int in _rounds:
		sender.add("round:cards:%d" % used, _rounds[used])
	if _thrown > 0:
		sender.add("dart:thrown:" + _mode, _thrown)
		sender.add("dart:missed:" + _mode, _missed)
		sender.add("dart:average:" + _mode, snappedf(_points / _thrown, 0.1))
	for id: String in _dealt:
		sender.add("card:dealt:" + id, _dealt[id])
	for id: String in _used:
		sender.add("card:used:" + id, _used[id])


## 노는 방식 한 낱말. 카드가 없는 방은 세지 않는다.
##   people = 과녁보다 딴 데로 더 많이 던졌고 사람도 맞혔다 · cards = 받은 다트를 절반도 안 던지고 카드만 썼다
##   idle = 다트도 카드도 거의 안 했다 · darts = 카드를 한 장도 안 썼다 · both = 둘 다 했다
func _style() -> String:
	if _counts.get("dart:person", 0) > 0 and _counts.get("dart:stray", 0) > _thrown:
		return "people"
	if _thrown * 2 < _given:
		return "idle" if _used.is_empty() else "cards"
	return "darts" if _used.is_empty() else "both"


func _count(id: String, by: int = 1) -> void:
	_counts[id] = _counts.get(id, 0) + by


func _end_round() -> void:
	if not _dealt.is_empty():
		_rounds[_round_used] = _rounds.get(_round_used, 0) + 1
	_round_used = 0


## 조준을 연 차례만 센다. 점프 카드로 건너뛴 차례와 차례 바꾸기로 넘어간 차례는 빠진다.
func _count_turn(state: MatchState, me: MatchPlayer) -> void:
	if state.active_player() != me or state.punish_target != 0:
		return
	if state.phase == MatchState.Phase.AIMING and state.turn_id != _turn_id:
		_turn_id = state.turn_id
		_turn_from = Time.get_ticks_msec()
	elif state.phase == MatchState.Phase.SETTLING and state.turn_id == _turn_id:
		_turn_id = 0
		_turns += 1
		_turn_time += Time.get_ticks_msec() - _turn_from
		_given += _controller.config.darts_per_turn
		# 시간이 다 되어도 손에 든 다트 수는 그대로다 → 남아 있으면 못 던진 것이다.
		if me.darts > 0:
			_count("turn:late")
			_count("turn:left", me.darts)
		else:
			_count("turn:full")


## 나눠 주는 단계에서 늘어난 카드만 센다. 훔치거나 빼앗긴 카드는 받은 것으로 치지 않는다.
func _count_dealt(state: MatchState, me: MatchPlayer) -> void:
	if me.hand == _hand:
		return
	if state.phase == MatchState.Phase.CARDS:
		var before: Array[int] = _hand.duplicate()
		for type: int in me.hand:
			if type in before: before.erase(type)
			else: _add_card(_dealt, type)
	_hand = me.hand.duplicate()


func _count_dart(state: MatchState) -> void:
	var id: int = int(state.last_hit.get("throw_id", 0))
	if id == 0 or id == _seen_throw:
		return
	_seen_throw = id
	var victims: Array[int] = [int(state.last_hit.get("victim", 0))]
	for flight: Dictionary in state.last_hit.get("flights", []):
		victims.append(int(flight.get("victim", 0)))
	if int(state.last_hit.peer_id) != _controller.local_peer_id:
		if _controller.local_peer_id in victims:
			_count("dart:block")
		return
	if victims.any(func(id: int) -> bool: return id != 0):
		_count("dart:blocked")
	var points: float = float(state.last_hit.get("points", 0))
	_thrown += 1
	_points += points
	if is_zero_approx(points):
		_missed += 1


func _on_card_played(data: Dictionary) -> void:
	if not _playing:
		return
	var me: int = _controller.local_peer_id
	var target: int = int(data.get("target", 0))
	if int(data.get("caster", 0)) == me:
		_add_card(_used, int(data.type))
		_round_used += 1
		if target != 0 and target != me:
			_count("hinder:give")
	elif target == me:
		_count("hinder:take")


func _on_stray_thrown(data: Dictionary) -> void:
	if _playing and int(data.peer_id) == _controller.local_peer_id:
		_count("dart:stray")
		if int(data.get("victim", 0)) != 0:
			_count("dart:person")


static func _add_card(counts: Dictionary[String, int], type: int) -> void:
	var id: String = CardCatalog.card(type).id
	counts[id] = counts.get(id, 0) + 1
