extends Node
## 손바닥으로 밀기(2026-12-23 사용자 요청 "다트도 카드도 안 들고 있을 때 좌클릭 = 앞사람을 살짝 밀기, 손바닥으로 미는 모션").
##
## 흐름: 내 화면은 누르는 즉시 손을 뻗는다 → 방장에게 "shove" 요청(누구를 밀었나만 보낸다) → 방장이 상태 · 간격 · 거리 · 방향 · 벽을
##   다시 재고 모두에게 "shove" 이벤트 → 손이 닿는 때(TOUCH_AT)에 맞은 사람이 휘청이며 밀려난다.
## 밀리는 방향과 세기는 방장만 정한다. 손님이 보낸 대상이 멀거나 등 뒤거나 벽 너머면 허공을 민 것이 된다.
## 밀리는 거리는 PlayerView.knockback 이 정한다(세기² ÷ 18). 자리는 평소 이동 스냅샷으로 간다 — 따로 보내는 것은 사건 하나뿐이다.
##
## 몸짓은 art/characters/card_motion.gd 의 "shove"(미는 쪽) · "shoved"(밀린 쪽), 1인칭 손은 first_person_hand_view.gd push_palm.

const Preferences = preload("res://ui/player_preferences.gd")
const Sfx = preload("res://art/audio/sfx.gd")
const MotionEmotes = preload("res://art/characters/motion_emotes.gd")

## 손이 닿는 거리(두 사람 가운데 사이, m). 사람끼리는 0.7m 까지 다가설 수 있다(body_space.gd).
const REACH: float = 1.30
## 이보다 옆에 있는 사람은 안 닿는다(보는 쪽과의 각도의 코사인).
const FRONT: float = 0.60
## 방장이 다시 잴 때 봐주는 거리(m) · 각도. 손님 화면의 남들은 왕복 지연만큼 예전 자리에 있다.
const SLACK: float = 0.45
const FRONT_SLACK: float = 0.25
## 사이에 벽이 있는지 보는 높이(m, 가슴).
const CHEST: float = 1.15
## 한 사람이 다시 밀 수 있는 간격(초).
const AGAIN: float = 0.90
## 누른 뒤 손바닥이 닿는 때(초). card_motion.gd _act_shove 와 같다.
const TOUCH_AT: float = 0.17
## 밀려나는 처음 빠르기(m/s) — 3.4 면 0.64m 쯤 밀린다. 밀린 사람은 REST 초 동안 다시 밀리지 않는다.
const PUSH: float = 3.4
const REST: float = 1.2
## 던질 차례인 사람은 덜, 드물게 밀린다. 차례 내내 밀려서 못 던지는 일을 막는다.
const THROWER_PUSH: float = 1.8
const THROWER_REST: float = 3.0
## 밀렸을 때 1인칭 화면이 기우뚱하는 각도(라디안)와 잦아드는 시간(초). 가운데를 축으로 기울어 조준점은 그대로다.
const VIEW_ROLL: float = 0.085
const VIEW_SECONDS: float = 0.7
## 싱글: 밀린 봇이 되갚아 미는 확률과 그때까지 걸리는 시간(초).
const REVENGE: float = 0.55
const REVENGE_AFTER: float = 0.85

var game: GameView
var _clock: float = 0.0
## peer ID → 다시 밀 수 있는 때 · 다시 밀릴 수 있는 때(_clock 기준, 방장만 믿는다).
var _ready_at: Dictionary = {}
var _rest_until: Dictionary = {}
## 손이 닿기를 기다리는 밀기 [{at, by, to, push}].
var _landing: Array[Dictionary] = []
## 봇의 되갚기 [{at, by, to}].
var _revenge: Array[Dictionary] = []
var _clicked_at: float = -10.0
var _view_left: float = 0.0
var _view_side: float = 1.0


func setup(view: GameView) -> void:
	game = view
	if game.session != null:
		game.session.game_action.connect(_receive_action)
		game.session.game_event.connect(_receive_event)


## 새 경기: 지난 경기에 걸린 것을 잊는다.
func reset() -> void:
	_ready_at.clear()
	_rest_until.clear()
	_landing.clear()
	_revenge.clear()
	_view_left = 0.0


## 빈손으로 서 있는가 = 밀 수 있는가. 내 화면과 방장이 같은 함수를 쓴다.
func can_shove(peer: int) -> bool:
	var actor := game.actors.get(peer) as PlayerView
	var state: MatchState = game.controller.state
	if actor == null or not actor.visible or actor.seated or actor.fallen or actor.crouched or actor.tackling() \
			or state.phase == MatchState.Phase.FINALE or game._frozen(peer):
		return false
	if actor.identity.pending_card >= 0 or (game.lounge != null and game.lounge.held(peer) >= 0):
		return false
	# 던질 차례에는 좌클릭이 다트다. 다트가 날아가는 사이에 연달아 눌러도 밀지 않는다.
	return peer != game._throwing_id() or not TableView.in_throw_zone(actor.position)


## 이 사람 손이 닿는 가장 가까운 사람. 없으면 null.
func target_of(peer: int) -> PlayerView:
	var actor := game.actors.get(peer) as PlayerView
	var best: PlayerView = null
	for other: PlayerView in game.actors.values():
		if _touches(actor, other, 0.0, 0.0) and (best == null or _flat(other.position - actor.position).length() < _flat(best.position - actor.position).length()):
			best = other
	return best


## 지금 누르면 밀 사람(키 안내). 없으면 null.
func aimed() -> PlayerView:
	return target_of(game.controller.local_peer_id) if can_shove(game.controller.local_peer_id) else null


## 좌클릭. 밀 수 있는 상태가 아니면 false(클릭은 다른 일에 쓰인다).
func click() -> bool:
	var me: int = game.controller.local_peer_id
	if game.card_lock > 0.0 or not can_shove(me):
		return false
	if _clock - _clicked_at < AGAIN:
		return true
	_clicked_at = _clock
	var victim: PlayerView = target_of(me)
	var target: int = victim.identity.peer_id if victim != null else 0
	_reach_out(game.actors[me], victim)
	if game.session == null or game.session.is_host():
		_accept(me, target)
	else:
		game.session.request_game_action.rpc_id(1, "shove", [game.controller.state.match_id, target])
	return true


func _receive_action(sender: int, action: String, payload: Array) -> void:
	if action == "shove" and payload.size() == 2 and payload[0] is int and payload[1] is int \
			and payload[0] == game.controller.state.match_id:
		_accept(sender, payload[1])


## [방장] 다시 재고 모두에게 알린다. target 0 = 허공.
func _accept(sender: int, target: int) -> void:
	if not can_shove(sender) or _clock < float(_ready_at.get(sender, -10.0)):
		return
	# 손님 시계와 어긋나도 제때 누른 것은 받아 준다.
	_ready_at[sender] = _clock + AGAIN * 0.85
	var actor := game.actors[sender] as PlayerView
	var victim := game.actors.get(target) as PlayerView
	var push := Vector3.ZERO
	if not _touches(actor, victim, SLACK, 2.0 if actor.identity.is_bot else FRONT_SLACK):
		victim = null
	elif _clock >= float(_rest_until.get(target, -10.0)):
		push = _push(actor, victim)
		_rest_until[target] = _clock + (THROWER_REST if target == game._throwing_id() else REST)
	var data := {"match_id": game.controller.state.match_id, "by": sender, "to": target if victim != null else 0, "push": push}
	if game.session != null and game.session.is_host() and game.multiplayer.has_multiplayer_peer():
		game.session.receive_game_event.rpc("shove", data)
	_show(data)
	if push != Vector3.ZERO and victim.identity.is_bot and game.bot_social != null and randf() < REVENGE:
		_revenge.append({"at": _clock + REVENGE_AFTER, "by": target, "to": sender})


## 밀려나는 빠르기. 던질 차례인 사람은 살짝만, 그리고 투척선 너머로는 밀려나지 않는다.
func _push(actor: PlayerView, victim: PlayerView) -> Vector3:
	var way: Vector3 = _flat(victim.position - actor.position)
	way = way.normalized() if way.length() > 0.05 else -_flat(actor.global_basis.z).normalized()
	if victim.identity.peer_id != game._throwing_id():
		return way * PUSH
	var push: Vector3 = way * THROWER_PUSH
	if TableView.in_throw_zone(victim.position) and victim.position.z + push.z * THROWER_PUSH / 18.0 < TableView.THROW_LINE_Z + 0.05:
		push.z = 0.0
	return push


## 손이 닿는가: 서 있는 사람 · 거리 · 보는 쪽 · 사이에 벽이 없음.
func _touches(actor: PlayerView, victim: PlayerView, slack: float, front_slack: float) -> bool:
	if actor == null or victim == null or actor == victim or not victim.visible or victim.seated or victim.fallen \
			or victim.identity.peer_id == game.strapped_id:
		return false
	var gap: Vector3 = victim.position - actor.position
	var away: float = _flat(gap).length()
	if away > REACH * maxf(actor.body_scale, 1.0) + slack or absf(gap.y) > 1.2:
		return false
	if away > 0.05 and (-actor.global_basis.z).dot(_flat(gap) / away) < FRONT - front_slack:
		return false
	var chest: Vector3 = Vector3.UP * CHEST
	return game.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(actor.global_position + chest, victim.global_position + chest, 1)).is_empty()


func _receive_event(kind: String, data: Dictionary) -> void:
	if kind == "shove" and int(data.get("match_id", -1)) == game.controller.state.match_id:
		_show(data)


## 모든 화면: 미는 사람이 손을 뻗고, 닿는 때를 기다린다. 내가 민 것은 누를 때 이미 뻗었다.
func _show(data: Dictionary) -> void:
	var by: int = int(data.by)
	var actor := game.actors.get(by) as PlayerView
	var victim := game.actors.get(int(data.to)) as PlayerView
	var wait: float = TOUCH_AT
	if by == game.controller.local_peer_id and actor != null and not actor.identity.is_bot:
		wait = maxf(0.0, TOUCH_AT - (_clock - _clicked_at))
	elif actor != null:
		_reach_out(actor, victim)
	if victim != null:
		_landing.append({"at": _clock + wait, "to": int(data.to), "push": data.push})


func _reach_out(actor: PlayerView, victim: PlayerView) -> void:
	if actor.emoting():
		actor.play_emote(MotionEmotes.STOP)
	actor.play_card_gesture("shove", "", -1, victim)
	Sfx.play_at(game, "whoosh", actor.global_position + Vector3.UP * 1.2, -14.0, 1.35)


## 손바닥이 닿았다.
func _land(to: int, push: Vector3) -> void:
	var victim := game.actors.get(to) as PlayerView
	if victim == null or victim.fallen or victim.seated:
		return
	var firm: bool = push == Vector3.ZERO
	Sfx.play_at(game, "body", victim.global_position + Vector3.UP * 1.1, -14.0 if firm else -7.0, randf_range(1.25, 1.4))
	if firm:
		return
	if victim.emoting():
		victim.play_emote(MotionEmotes.STOP)
	victim.set_card_way(push.normalized())
	victim.play_card_gesture("shoved")
	# 자리는 방장이 옮긴다. 밀린 손님은 자기 몸을 스스로 예측하므로 같은 값을 넣어 끌려가는 느낌을 없앤다.
	if multiplayer.is_server() or victim.predicted:
		victim.knockback = push
	if to == game.controller.local_peer_id and not victim.identity.is_bot:
		_view_left = 1.0
		_view_side = -1.0 if push.dot(victim.global_basis.x) >= 0.0 else 1.0


func _physics_process(delta: float) -> void:
	if game == null:
		return
	_clock += delta
	for index in range(_landing.size() - 1, -1, -1):
		if _clock >= float(_landing[index].at):
			var landed: Dictionary = _landing.pop_at(index)
			_land(int(landed.to), landed.push)
	for index in range(_revenge.size() - 1, -1, -1):
		if _clock >= float(_revenge[index].at):
			var back: Dictionary = _revenge.pop_at(index)
			if _touches(game.actors.get(int(back.by)), game.actors.get(int(back.to)), 0.0, 2.0):
				_accept(int(back.by), int(back.to))


## 1인칭 카메라에 더할 기울기(라디안). 맞은 쪽으로 기우뚱했다가 돌아온다.
func view_roll(delta: float) -> float:
	_view_left = maxf(0.0, _view_left - delta / VIEW_SECONDS)
	if _view_left <= 0.0:
		return 0.0
	var t: float = 1.0 - _view_left
	return _view_side * VIEW_ROLL * sin(t * 9.0) * _view_left * _view_left * (0.3 if Preferences.reduced_motion else 1.0) * minf(1.0, t * 12.0)


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
