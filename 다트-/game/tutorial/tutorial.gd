extends Node
## 튜토리얼(2027-01-01 사용자 요청): 진짜 펍에서 봇 1명과 시작하기 → 다트 던지기 → 카드 쓰기 → 라운드마다 앉기를 직접 해 본다.
## class_name 을 만들지 않고 preload 로 부른다. 혼자 하는 튜토리얼 방(RoomSettings.tutorial_room)에서만 GameView 가 붙인다.
##
## [진행] 단계(Step)마다 그 행동을 실제로 하면 다음으로 간다. 시간 제한이 없고, 다트와 카드는 모자라면 다시 준다.
## [경계] 경기 규칙은 바꾸지 않는다. 차례와 집합을 여는 것만 MatchController.tutorial_turn · tutorial_gather 에 부탁하고, 나머지는 상태를 읽기만 한다.
## 화면은 tutorial_panel.gd, 끝낸 뒤 방을 나가고 "봤음"을 적는 일은 app/main.gd 가 한다.

## 튜토리얼을 마치거나 건너뛰었다. next = "solo"(혼자 하기 화면으로) · "menu"(첫 화면으로).
signal finished(next: String)

const TutorialPanel = preload("res://game/tutorial/tutorial_panel.gd")
const BotDriver = preload("res://game/player/bot_driver.gd")
const CardCatalog = preload("res://game/card_round/rules/card_catalog.gd")
const Preferences = preload("res://ui/player_preferences.gd")

enum Step { WALK, SIT, JOIN, STAND, LINE, THROW, AIM_BOT, WATCH, SWAP, SELF, CARD_DART, GATHER, DONE }
## 단계 → 장 번호(tutorial_panel.gd CHAPTERS).
const CHAPTER_OF: Dictionary = {Step.WALK: 0, Step.SIT: 0, Step.JOIN: 0, Step.STAND: 1, Step.LINE: 1, Step.THROW: 1,
	Step.AIM_BOT: 2, Step.WATCH: 2, Step.SWAP: 2, Step.SELF: 2, Step.CARD_DART: 2, Step.GATHER: 3, Step.DONE: 3}
## 단계를 해낸 뒤 결과를 보여 주고 넘어가기까지(초). 없는 단계는 바로 넘어간다.
const AFTER_SECONDS: Dictionary = {Step.THROW: 2.0, Step.WATCH: 1.8, Step.CARD_DART: 2.4, Step.GATHER: 2.4}
## 카드를 엉뚱한 쪽에 썼을 때 무엇이 잘못됐는지 보여 주는 시간(초).
const RETRY_SECONDS: float = 2.8
## 이만큼(m) 걸으면 걷기를 배운 것으로 본다.
const WALK_DISTANCE: float = 1.5
## 과녁에 맞혀야 하는 발수. 계속 빗나가도 THROW_LIMIT 발이면 넘어간다.
const HITS_NEEDED: int = 3
const THROW_LIMIT: int = 9
## 이보다 덜 당기고 놓으면 다트가 과녁 아래로 떨어진다.
const FULL_CHARGE: float = 0.9
## 봇에게 쓸 카드와 나에게 쓸 카드: 걸린 것이 눈에 바로 보이고 값을 따로 고르지 않는 것만.
const BOT_CARDS: Array[String] = ["big_head", "body_size", "dizzy"]
const SELF_CARDS: Array[String] = ["special_dart", "dart_size"]
const SCORE_NOTE := "숫자 칸은 그 점수예요. 바깥 얇은 줄은 2배, 안쪽 얇은 줄은 3배!"

var game: GameView
var step: Step = Step.WALK
var _panel: TutorialPanel
## 걸은 길이(m)와 그것을 재는 지난 자리.
var _walked: float = 0.0
var _last_at := Vector3.INF
## 해낸 뒤(다음 단계로) 또는 틀린 뒤(같은 단계 다시) 기다리는 남은 시간.
var _wait_left: float = 0.0
var _retrying: bool = false
var _note: String = ""
## 열어 달라고 할 차례: 던질 사람(0 = 없음)과 내 손패. 다트가 날아가는 중이면 꽂힌 뒤에 열린다.
var _turn_peer: int = 0
var _turn_hand: Array[int] = []
## 라운드가 끝나 자리로 모이는 때를 열어 달라고 할 것인가. 차례처럼 다트가 꽂힌 뒤에 열린다.
var _gather_wanted: bool = false
## SWAP: 카드를 한 번 들었는가. 그다음 내려놓으면 바꿔 들기를 배운 것이다.
var _lifted: bool = false
var _hits: int = 0
var _throws: int = 0
var _last_charge: float = 0.0
## 마지막으로 센 투척 번호(MatchState.last_hit.throw_id).
var _seen_throw: int = 0


func _ready() -> void:
	_panel = TutorialPanel.new()
	_panel.name = "TutorialPanel"
	_panel.game = game
	_panel.finished.connect(func(next: String) -> void: finished.emit(next))
	_panel.settings_requested.connect(func() -> void: game.settings_requested.emit("personal"))
	add_child(_panel)
	game.controller.card_played.connect(_on_card_played)
	game.throw_input.throw_requested.connect(func(_aim: Vector2, timing: float) -> void: _last_charge = timing)


## 봇이 내 카드를 맞을 때까지 던지지 않고 기다려야 하는가(GameView._drive_bot).
func holds_bot() -> bool:
	return step == Step.AIM_BOT


func is_finished() -> bool:
	return step == Step.DONE


## 지금 단계의 영어 이름(플레이 기록용).
func step_name() -> String:
	return str(Step.find_key(step)).to_lower()


## Esc(app/main.gd): 건너뛸지 묻는 창을 열거나 닫는다.
func toggle_pause() -> void:
	if step != Step.DONE:
		_panel.toggle_pause()


func _process(delta: float) -> void:
	var me := game.actors.get(game.controller.local_peer_id) as PlayerView
	if me == null or step == Step.DONE:
		return
	if _last_at != Vector3.INF:
		_walked += me.global_position.distance_to(_last_at)
	_last_at = me.global_position
	if _turn_peer != 0 and game.controller.tutorial_turn(_turn_peer, _turn_hand):
		_turn_peer = 0
	if _gather_wanted and game.controller.tutorial_gather():
		_gather_wanted = false
	_count_throw()
	if _wait_left > 0.0:
		_wait_left -= delta
		if _wait_left <= 0.0:
			_go(step if _retrying else step + 1)
	elif _turn_peer == 0 and not _gather_wanted:
		_check(me)
	if step != Step.DONE:
		_show(me)


## 지금 단계의 행동을 했는지 본다.
func _check(me: PlayerView) -> void:
	var lobby: bool = game.session.room.phase == RoomState.Phase.LOBBY
	match step:
		Step.WALK:
			if not lobby or me.seated or _walked >= WALK_DISTANCE: _done()
		Step.SIT:
			if not lobby or me.seated: _done()
		Step.JOIN:
			if game.controller.state.phase == MatchState.Phase.AIMING: _done()
			elif lobby and not me.seated: _go(Step.SIT)
		Step.STAND:
			if not me.seated: _done()
		Step.LINE:
			if game.can_throw_from(me.identity.peer_id): _done()
		Step.THROW:
			if _hits >= HITS_NEEDED or _throws >= THROW_LIMIT: _done()
			elif _out_of_darts(): _open_turn(me.identity.peer_id)
		Step.WATCH:
			if _throws > 0: _done()
		Step.SWAP:
			if me.identity.pending_card >= 0: _lifted = true
			elif _lifted: _done()
			elif _out_of_darts(): _open_turn(me.identity.peer_id, SELF_CARDS)
		Step.SELF:
			if _out_of_darts(): _open_turn(me.identity.peer_id, SELF_CARDS)
		Step.CARD_DART:
			if _throws > 0: _done()
			# 카드를 걸고 과녁 밖에서 다트를 다 버렸다 → 카드부터 다시.
			elif _out_of_darts(): _go(Step.SELF)
		Step.GATHER:
			if me.seated: _done()


func _done() -> void:
	_panel.cheer()
	_retrying = false
	_wait_left = float(AFTER_SECONDS.get(step, 0.0))
	if _wait_left <= 0.0:
		_go(step + 1)


func _go(next: int) -> void:
	var from: Step = step
	step = next as Step
	_retrying = false
	_hits = 0
	_throws = 0
	_lifted = false
	_note = ""
	match step:
		Step.AIM_BOT: _open_turn(_bot_id(), BOT_CARDS)
		Step.SWAP: _open_turn(game.controller.local_peer_id, SELF_CARDS)
		Step.SELF:
			# 바꿔 들기를 막 배웠으면 그 차례를 그대로 이어 간다.
			if from != Step.SWAP: _open_turn(game.controller.local_peer_id, SELF_CARDS)
		Step.GATHER: _gather_wanted = true
		Step.DONE: _panel.show_finish()


func _open_turn(peer_id: int, cards: Array[String] = []) -> void:
	_turn_peer = peer_id
	_turn_hand.assign(cards.map(func(id: String) -> int: return CardCatalog.type_of(id)))


func _bot_id() -> int:
	for player in game.controller.state.players:
		if player.is_bot: return player.peer_id
	return 0


## 이번 차례의 다트를 다 썼고 마지막 한 발의 결과도 다 보여 줬는가.
func _out_of_darts() -> bool:
	return game.controller.state.phase == MatchState.Phase.SETTLING and game.controller.remaining_seconds() <= 0.0


## 새로 꽂힌 점수 투척을 센다(내 것이든 봇 것이든 — 차례는 한 사람뿐이다).
func _count_throw() -> void:
	var hit: Dictionary = game.controller.state.last_hit
	var id: int = int(hit.get("throw_id", 0))
	if id <= _seen_throw:
		return
	_seen_throw = id
	_throws += 1
	if step != Step.THROW:
		return
	if int(hit.get("points", 0)) > 0:
		_hits += 1
		_note = SCORE_NOTE
	elif _last_charge < FULL_CHARGE:
		_note = "힘이 모자랐어요. 아래 막대가 다 찰 때까지 누르고 있어요."
	else:
		_note = "빗나갔어요. 가운데 점을 과녁 한가운데에 맞추고 놓아요."


func _on_card_played(data: Dictionary) -> void:
	var me: int = game.controller.local_peer_id
	if int(data.get("caster", 0)) != me or _wait_left > 0.0:
		return
	var target: int = int(data.get("target", 0))
	if step == Step.AIM_BOT:
		if target != me: _done()
		else: _retry("나에게 걸렸어요! 우클릭은 나에게 쓰기예요. 다시 해 봐요.")
	elif step == Step.SWAP:
		_retry("이번에는 쓰지 말고 [Q] 만 눌러 보세요. 카드를 다시 줄게요.")
	elif step == Step.SELF:
		if target == me: _done()
		else: _retry("봇을 도와줬어요! 좌클릭은 상대에게 쓰기예요. 다시 해 봐요.")


func _retry(note: String) -> void:
	_note = note
	_retrying = true
	_wait_left = RETRY_SECONDS


# ─────────────────────────────── 안내 글 ───────────────────────────────

## [키] 처럼 대괄호로 싼 글은 키 모양으로 그려진다.
func _show(me: PlayerView) -> void:
	var title: String = ""
	var note: String = ""
	var target := Vector3.INF
	var holding: bool = me.identity.pending_card >= 0
	match step:
		Step.WALK:
			title = "[W] [A] [S] [D] 로 걸어 보세요"
			note = "마우스를 움직이면 둘러볼 수 있어요."
		Step.SIT:
			title = "내 의자로 가서 [%s] 로 앉으세요" % OS.get_keycode_string(Preferences.interact_key)
			note = "모두 자리에 앉아야 게임이 시작돼요."
			target = TableView.seat_spot(me.identity.seat) + Vector3.UP * 1.3
		Step.JOIN:
			title = "[Enter] 로 게임에 참여하세요"
			note = "앉아서 참여를 눌러야 해요. 모두 참여하면 바로 시작돼요."
		Step.STAND:
			title = "내 차례예요! [Space] 로 일어나세요"
			note = "앉아서는 다트를 던질 수 없어요."
		Step.LINE:
			title = "화살표가 가리키는 투척선으로 가세요"
			note = "선을 넘지 말고 그 뒤에 서야 점수가 나요."
			target = BotDriver.throw_spot() + Vector3.UP * 0.9
		Step.THROW:
			title = "[좌클릭] 을 꾹 눌렀다가 놓으세요"
			note = _note if not _note.is_empty() else "가운데 점을 과녁에 맞추고, 아래 막대가 다 차면 놓아요."
			target = _board_hint(me)
		Step.AIM_BOT:
			title = "봇을 겨누고 [좌클릭] 으로 쓰세요" if holding else "봇 차례예요. [휠] 을 굴려 카드를 꺼내세요"
			note = "봇 몸에 금색 테두리가 생기면 겨눈 거예요." if holding else "상대가 던질 때 카드로 방해할 수 있어요."
			var bot := game.actors.get(_bot_id()) as PlayerView
			# 가슴을 가리키고, 겨눴으면(금색 테두리) 화살표를 치운다.
			if bot != null and not (holding and game.lounge_hud.aimed_peer() == _bot_id()):
				target = bot.global_position + Vector3.UP * 1.3
		Step.WATCH:
			title = "봇에게 걸렸어요! 던지는 걸 구경하세요"
			note = "좌클릭은 상대에게, 우클릭은 나에게 쓰기예요."
		Step.SWAP:
			title = "[Q] 를 한 번 더 눌러 다트를 드세요" if holding else "다시 내 차례예요. [Q] 로 카드를 들어 보세요"
			note = "카드를 들고 있으면 다트를 던질 수 없어요." if holding else "[Q] 는 다트와 카드를 바꿔 드는 키예요."
		Step.SELF:
			title = "[우클릭] 으로 나에게 쓰세요" if holding else "이제 [휠] 이나 [Q] 로 카드를 꺼내세요"
			note = "[Q] 를 누르면 카드를 내리고 다트를 들어요." if holding else "이번 카드는 나를 도와주는 카드예요."
		Step.CARD_DART:
			title = "카드가 걸린 다트를 던져 보세요!"
			note = "[좌클릭] 을 꾹 눌렀다가 놓아요."
			target = _board_hint(me)
		Step.GATHER:
			title = "라운드 끝! 의자로 돌아가 [%s] 로 앉으세요" % OS.get_keycode_string(Preferences.interact_key)
			note = "실제 게임에서는 %d초 안에 앉아야 해요. 늦으면 다음 라운드에 느리게 걸어요." % roundi(game.controller.config.table_seconds)
			target = TableView.seat_spot(me.identity.seat) + Vector3.UP * 1.3
	# 다트를 던지는 단계에서 선을 벗어나면 돌아가는 것부터 알려 준다. 밖에서 던진 다트는 그냥 버려진다.
	if step in [Step.THROW, Step.CARD_DART] and _wait_left <= 0.0 and not game.can_throw_from(me.identity.peer_id):
		title = "투척선 뒤로 돌아가세요"
		note = "선을 넘거나 멀리서 던지면 점수가 없어요."
		target = BotDriver.throw_spot() + Vector3.UP * 0.9
	if _wait_left > 0.0:
		target = Vector3.INF
		if _retrying:
			title = "앗, 카드를 써 버렸어요!" if step == Step.SWAP else "앗, 반대예요!"
			note = _note
		elif step == Step.THROW:
			title = "잘했어요!"
			note = SCORE_NOTE
		elif step == Step.CARD_DART:
			title = "이렇게 하면 돼요!"
			note = "다트는 내 차례에만, 카드는 상대 차례에도 쓸 수 있어요."
		elif step == Step.GATHER:
			title = "잘했어요! 라운드마다 이렇게 앉아요"
			note = "모두 앉으면 쓴 만큼 카드를 새로 받고 다음 라운드를 시작해요."
	var pips := Vector2i(mini(_hits, HITS_NEEDED), HITS_NEEDED) if step == Step.THROW else Vector2i.ZERO
	_panel.show_step(int(CHAPTER_OF[step]), title, note, pips, target)


## 과녁이 화면에 안 보일 때만 과녁을 가리킨다(보고 있을 때 화살표가 과녁을 가리지 않게).
func _board_hint(me: PlayerView) -> Vector3:
	var toward: Vector3 = (TableView.BOARD_CENTER - me.eye_position()).normalized()
	return Vector3.INF if -game.camera.global_basis.z.dot(toward) > 0.85 else TableView.BOARD_CENTER
