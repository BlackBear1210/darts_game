extends RefCounted
## 경기 마무리 진행(방장만). 벌칙과 축하를 뽑고, 단계를 넘기고, 건너뛰기 표와 "던지기 · 피하기" 요청을 검사한다.
## 그림은 모른다 — 각 화면의 FinaleStage 가 state.finale 과 남은 시간만 보고 같은 장면을 만든다.
## 네트워크: 단계가 바뀔 때 상태 스냅샷 한 번뿐이다. 파이 던지기만 던질 때마다 짧은 사건을 보낸다(pie_game.gd).

const Rules = preload("res://game/match/finale/finale_rules.gd")
const PieGame = preload("res://game/match/finale/pie_game.gd")

## 시험 · 촬영에서만 쓴다: 비어 있지 않으면 이것만 뽑는다.
var only_act: String = ""
var only_cheer: String = ""

var _match: MatchController
var _random := RandomNumberGenerator.new()
## 바로 앞 경기에 나온 것 — 같은 것이 두 번 잇따라 나오지 않게 한다.
var _last_act: String = ""
var _last_cheer: String = ""
var _skips: Dictionary = {}
## 파이 던지기의 심판. 그 벌칙이 도는 동안만 있다.
var _pie: PieGame


func _init(controller: MatchController) -> void:
	_match = controller
	_random.randomize()


## 경기가 끝났다. reached = 누가 목표 점수나 0 에 닿아서 끝났는가(MatchController._land_dart).
func begin(reached: bool) -> void:
	var state: MatchState = _match.state
	if _match.cards != null: _match.cards.end_round()
	var result: Dictionary = Rules.outcome(state.ranking(), _match.room_settings.win_mode != 0, reached)
	var losers: Array[int] = result.losers
	if not _match.room_settings.punishment or losers.is_empty():
		_match._set_phase(MatchState.Phase.FINISHED, 0)
		return
	var winners: Array[int] = result.winners
	_match.clear_for_finale()
	_last_act = only_act if not only_act.is_empty() else _pick(Rules.penalties_for(losers.size(), _last_act))
	var cheer: String = ""
	if not winners.is_empty():
		cheer = only_cheer if not only_cheer.is_empty() else _pick(Rules.cheers_for(_last_cheer))
		_last_cheer = cheer
	state.finale = {"act": _last_act, "cheer": cheer, "losers": losers, "winners": winners, "seed": _random.randi()}
	_skips.clear()
	_match.notice = _notice(losers, winners)
	_enter(Rules.DRAW)


## 마무리 단계인 동안 매 프레임(MatchController._process).
func tick() -> void:
	if _pie != null: _pie.tick(_elapsed())


## 단계 시간이 다 됐다(MatchController._process).
func advance() -> void:
	match str(_match.state.finale.get("stage", "")):
		Rules.DRAW:
			if _match.state.finale.act == Rules.WHEEL and _match.state.finale.losers.size() == 1:
				_match._begin_punish(_match.state.find_player(int(_match.state.finale.losers[0])))
			else:
				_enter(Rules.ACT)
		Rules.ACT:
			after_act()
		_:
			_match._set_phase(MatchState.Phase.FINISHED, 0)


## 벌칙이 끝났다 → 1등이 있으면 축하, 없으면 결과 화면. 과녁 묶기도 끝나면 여기로 온다.
func after_act() -> void:
	if str(_match.state.finale.get("cheer", "")).is_empty():
		_match._set_phase(MatchState.Phase.FINISHED, 0)
	else:
		_enter(Rules.CHEER)


## 방장이 받은 요청: "skip"(건너뛰기) · "throw"(값 = 노리는 자리) · "dodge"(값.x = −1 · 0 · 1).
func request(sender: int, what: String, value: Vector2) -> void:
	var state: MatchState = _match.state
	var player: MatchPlayer = state.find_player(sender)
	if state.phase != MatchState.Phase.FINALE or player == null or player.is_bot or not value.is_finite():
		return
	match what:
		"skip":
			_skips[sender] = true
			state.finale["skips"] = _skips.size()
			if _skips.size() >= _humans():
				_match._set_phase(MatchState.Phase.FINISHED, 0)
			else:
				_match._publish()
		"throw":
			if _pie != null: _pie.throw(sender, value, _elapsed())
		"dodge":
			if _pie != null: _pie.lean(sender, value.x, _elapsed())


## 경기 도중 나간 사람을 뺀다. 벌칙 받을 사람이 아무도 없으면 바로 결과 화면.
func drop_missing() -> void:
	var state: MatchState = _match.state
	_forget_missing()
	if (state.finale.losers as Array).is_empty() or (str(state.finale.cheer) != "" and (state.finale.winners as Array).is_empty()):
		_match._set_phase(MatchState.Phase.FINISHED, 0)
	else:
		if _pie != null: _pie.drop_missing()
		_match._publish()


## 과녁 묶기는 다트 단계로 돌아서 drop_missing 을 타지 않는다. 명단만 맞추고, 1등이 모두 나갔으면 축하를 뺀다(after_act).
func drop_missing_on_wheel() -> void:
	if _match.state.finale.is_empty():
		return
	_forget_missing()
	if (_match.state.finale.winners as Array).is_empty():
		_match.state.finale.cheer = ""


func _forget_missing() -> void:
	var state: MatchState = _match.state
	for key: String in ["losers", "winners"]:
		state.finale[key] = (state.finale[key] as Array).filter(func(id: int) -> bool: return state.find_player(id) != null)


func _enter(stage: String) -> void:
	_match.state.finale["stage"] = stage
	_pie = PieGame.new(_match, _random) if stage == Rules.ACT and _match.state.finale.act == Rules.PIE else null
	_match._set_phase(MatchState.Phase.FINALE, Rules.seconds(_match.state.finale))


## 지금 단계가 시작된 뒤 지난 시간(초).
func _elapsed() -> float:
	return Rules.seconds(_match.state.finale) - _match.remaining_seconds()


func _humans() -> int:
	var count: int = 0
	for player: MatchPlayer in _match.state.players:
		if not player.is_bot: count += 1
	return count


func _pick(pool: Array[String]) -> String:
	return pool[_random.randi_range(0, pool.size() - 1)]


func _notice(losers: Array[int], winners: Array[int]) -> String:
	if winners.is_empty() and _match.room_settings.win_mode != 0:
		return "아무도 목표에 닿지 못해 1등은 없고 꼴찌만 정해졌습니다."
	if losers.size() > 1:
		return "1등만 정해졌습니다. 나머지는 함께 벌칙을 받습니다." if losers.size() + winners.size() == _match.state.players.size() and not winners.is_empty() \
			else "꼴찌가 여럿이라 함께 벌칙을 받습니다."
	return "꼴찌가 정해졌습니다."
