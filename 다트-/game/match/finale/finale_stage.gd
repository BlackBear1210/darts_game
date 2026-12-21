extends Node3D
## 경기 마무리 무대(2026-12-21). 테이블과 투척선 사이 빈 바닥에서 벌칙 막과 축하 막을 보여 준다.
##
## [모든 화면이 같은 장면] 방장이 보내는 것은 state.finale(무엇을 · 누가 · 씨앗)과 남은 시간뿐이다. 각 화면은
##   시각 t = 막 길이 − 남은 시간 하나로 배우 자세와 카메라를 정한다 → 핑이 달라도 같은 순간에 같은 장면이 보인다.
## [렉 없이] 배우는 이미 있는 선수 몸을 빌려 쓰고(FinaleActor), 소품은 뽑기가 도는 동안 한 프레임에 하나씩 읽는다.
## [가리지 않게] 무대 위에 매달린 등은 마무리 동안 숨긴다(_show_lamps). 빛기둥은 사람 뒤쪽 절반만 그린다(finale_props.gd _shaft).
## 화면이 없는 서버에서는 이 노드를 만들지 않는다. 진행은 FinaleHost 가 한다.

const Rules = preload("res://game/match/finale/finale_rules.gd")
const Act = preload("res://game/match/finale/finale_act.gd")
const Actor = preload("res://game/match/finale/finale_actor.gd")
const Overlay = preload("res://game/match/finale/finale_overlay.gd")
const Style = preload("res://ui/lounge_style.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const StaticBatch = preload("res://art/static_batch.gd")
const ACTS: Dictionary = {
	"draw": preload("res://game/match/finale/acts/draw.gd"),
	"hammer": preload("res://game/match/finale/acts/hammer.gd"),
	"balloon": preload("res://game/match/finale/acts/balloon.gd"),
	"human_dart": preload("res://game/match/finale/acts/human_dart.gd"),
	"pie": preload("res://game/match/finale/acts/pie.gd"),
	"chicken": preload("res://game/match/finale/acts/chicken.gd"),
	"ufo": preload("res://game/match/finale/acts/ufo.gd"),
	"statue": preload("res://game/match/finale/acts/statue.gd"),
	"boss": preload("res://game/match/finale/acts/boss.gd"),
	"champagne": preload("res://game/match/finale/acts/champagne.gd"),
	"giant": preload("res://game/match/finale/acts/giant.gd"),
	"toss": preload("res://game/match/finale/acts/toss.gd"),
	"ascend": preload("res://game/match/finale/acts/ascend.gd"),
}
## 방장 시각과 이보다(초) 어긋나면 그 자리로 건너뛴다. 그보다 작으면 내 화면 시계로 가면서 1초에 CATCH_UP 만큼씩 다가간다.
const RESYNC: float = 0.25
const CATCH_UP: float = 2.0
## 비추는 바닥(Act.lit)에서 잰 무대 조명 자리: 천장 바로 아래. 카메라가 반대편에서 찍으면 조명도 그쪽으로 옮긴다(얼굴이 역광이 되지 않게).
const LIGHT_FROM := Vector3(0.0, 4.6, 2.6)

var game: Node3D
## 무대가 켜져 있다(선수 몸을 빌려 왔고 화면은 무대 카메라가 맡는다).
var live: bool = false
var _camera := Camera3D.new()
var _light := SpotLight3D.new()
var _overlay: Overlay
var _act: Act
var _shown: String = ""
var _clock: float = 0.0
var _actors: Dictionary = {}
var _steps: Array[Callable] = []
var _shake: float = 0.0
var _dodge_sent: float = 0.0


func _ready() -> void:
	_camera.cull_mask = 0xfffff
	add_child(_camera)
	_light.light_color = Color("ffe9c4")
	_light.light_energy = 0.0
	_light.spot_range = 9.0
	_light.spot_angle = 26.0
	_light.shadow_enabled = false
	add_child(_light)
	_light.visible = false
	_overlay = Overlay.new()
	_overlay.visible = false
	add_child(_overlay)
	set_process(false)


## 조작 안내를 바꾼다. 빈 목록이면 거둔다.
func set_keys(pairs: Array) -> void:
	_overlay.set_keys(pairs)


## 화면 가운데 위에 잠깐 뜨는 한마디(반전이 있을 때).
func announce(text: String) -> void:
	_overlay.announce(text, _clock)


## 새 경기 상태가 왔다(GameView._apply_state). 결과 화면이 떠도 마지막 장면은 뒤에서 이어진다.
func sync(state: MatchState) -> void:
	if state.phase == MatchState.Phase.FINISHED and live:
		_overlay.clear()
		return
	if state.phase != MatchState.Phase.FINALE:
		if live: _close()
		return
	if not live:
		_open(state)
	_drop_missing(state)
	if live and _shown != str(state.finale.stage):
		_change(state.finale)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount * (0.15 if Preferences.reduced_motion else 1.0))


## 마무리 중의 입력. true = 다른 조작으로 넘기지 않는다.
func handle(event: InputEvent) -> bool:
	if not live or game.controller.state.phase != MatchState.Phase.FINALE:
		return false
	if event is InputEventMouseMotion:
		_act.steer((event as InputEventMouseMotion).relative * game.MOUSE_SENSITIVITY * Preferences.sensitivity)
		return true
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return false
		var target: Vector2 = _act.fire() if event.button_index == MOUSE_BUTTON_LEFT else Vector2.INF
		if target.is_finite():
			game.controller.request_finale("throw", target)
		return true
	if event is InputEventKey and event.pressed and not event.echo and event.keycode != KEY_ESCAPE:
		if event.keycode == KEY_SPACE:
			game.controller.request_finale("skip")
		return true
	return false


func _process(delta: float) -> void:
	var controller: MatchController = game.controller
	var state: MatchState = controller.state
	_drop_missing(state)
	if not live:
		return
	_clock += delta
	if state.phase == MatchState.Phase.FINALE:
		var seen: float = Rules.seconds(state.finale) - controller.remaining_seconds()
		_clock = seen if absf(seen - _clock) > RESYNC else lerpf(_clock, seen, minf(1.0, delta * CATCH_UP))
		_send_dodge(state)
	if not _steps.is_empty():
		(_steps.pop_front() as Callable).call()
	_act.play(_clock, delta)
	for actor: Actor in _actors.values():
		actor.step(delta)
	_shake = maxf(0.0, _shake - delta * _shake * 6.0)
	var jolt := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * _shake
	_camera.look_at_from_position(_act.eye + jolt, _act.look + jolt * 0.6)
	_camera.fov = _act.fov
	var side := Vector3(1.0, 1.0, -1.0 if _act.eye.z < _act.lit.z else 1.0)
	_light.look_at_from_position(_act.lit + LIGHT_FROM * side, _act.lit + Vector3.UP * 0.9)
	if state.phase == MatchState.Phase.FINALE:
		_overlay.tick(_clock, int(state.finale.get("skips", 0)), _humans(state), _act.open)


func _open(state: MatchState) -> void:
	live = true
	for player: MatchPlayer in state.players:
		var view := game.actors.get(player.peer_id) as PlayerView
		if view == null: continue
		var actor := Actor.new()
		add_child(actor)
		actor.borrow(view)
		_actors[player.peer_id] = actor
	_camera.make_current()
	_show_lamps(false)
	_light.visible = true
	_light.light_energy = 3.2
	_overlay.visible = true
	set_process(true)


func _close() -> void:
	live = false
	set_process(false)
	_clear_act()
	for actor: Actor in _actors.values():
		actor.give_back()
		actor.queue_free()
	_actors.clear()
	_steps.clear()
	_shown = ""
	_show_lamps(true)
	_light.visible = false
	_overlay.clear()
	_overlay.visible = false
	game.camera.make_current()


## 카메라와 사람 사이에 매달린 등의 갓 · 줄만 숨긴다. 빛은 그대로 둔다. 오락실에는 이 등이 없다.
func _show_lamps(shown: bool) -> void:
	for lamp: Node in get_tree().get_nodes_in_group(StaticBatch.STAGE_LAMP):
		for part: Node in lamp.get_children():
			if part is MeshInstance3D and game.is_ancestor_of(lamp): part.visible = shown


## 다음 단계로 넘어간다: 앞 막을 치우고 배우를 처음 몸으로 돌린 뒤 새 막을 올린다.
func _change(finale: Dictionary) -> void:
	_shown = str(finale.stage)
	var cheering: bool = _shown == Rules.CHEER
	var id: String = _raise(finale)
	_steps.clear()
	_clock = Rules.seconds(finale) - game.controller.remaining_seconds()
	_dodge_sent = 0.0
	_label(finale, cheering, id)
	if _shown == Rules.DRAW:
		_plan_props(finale)


## 지금 단계의 막을 차린다. 막 이름을 돌려준다.
func _raise(finale: Dictionary) -> String:
	var cheering: bool = _shown == Rules.CHEER
	var id: String = "draw" if _shown == Rules.DRAW else str(finale.cheer if cheering else finale.act)
	_clear_act()
	for actor: Actor in _actors.values():
		actor.reset()
	_act = _new_act(id, finale, finale.winners if cheering else finale.losers)
	_act.enter()
	return id


func _new_act(id: String, finale: Dictionary, star_ids: Array) -> Act:
	var act: Act = ACTS[id].new()
	act.stage = self
	act.rng.seed = int(finale.seed) + hash(id)
	# 주인공 순서는 방장이 보낸 순서 그대로다(파이 던지기의 의자 자리가 이 순서로 정해진다).
	for peer: int in star_ids:
		if _actors.has(peer): act.stars.append(_actors[peer])
	for peer: int in _actors:
		if not peer in star_ids: act.crowd.append(_actors[peer])
	add_child(act)
	return act


func _clear_act() -> void:
	if _act != null:
		remove_child(_act)
		_act.queue_free()
		_act = null


## 뽑기가 도는 동안 다음 막들의 소품을 한 프레임에 하나씩 미리 읽는다.
func _plan_props(finale: Dictionary) -> void:
	for id: String in [str(finale.act), str(finale.cheer)]:
		if ACTS.has(id):
			for key: String in ACTS[id].PROPS:
				_steps.append(func() -> void: Act.Props.mesh(key))


func _label(finale: Dictionary, cheering: bool, id: String) -> void:
	var state: MatchState = game.controller.state
	if _shown == Rules.DRAW:
		var pool: Array[String] = []
		for key: String in Rules.penalties_for((finale.losers as Array).size()):
			pool.append(Rules.penalty_name(key))
		var alone: bool = (finale.losers as Array).size() == 1
		_overlay.start_reel(("꼴찌  %s" if alone else "단체 벌칙  %s") % ", ".join(state.names_of(finale.losers)), pool, Rules.penalty_name(id if id != "draw" else str(finale.act)))
		return
	if cheering:
		_overlay.start_title("1등  %s" % ", ".join(state.names_of(finale.winners)), Rules.cheer_name(id), Style.GOLD)
		_overlay.set_keys([])
		return
	_overlay.start_title(", ".join(state.names_of(finale.losers)), Rules.penalty_name(id), Style.PINK)
	var throws: bool = bool(Rules.PENALTIES[id].get("throws", false))
	if not throws:
		_overlay.set_keys([])
	elif game.controller.local_peer_id in finale.losers:
		_overlay.set_keys([["A / D", "의자 움직이기"]])
	else:
		_overlay.set_keys([["마우스", "겨누기"], ["클릭", "파이 던지기"]])


## 벌칙 받는 사람이 A · D 로 의자를 민다. 방향이 바뀔 때만 보낸다.
func _send_dodge(state: MatchState) -> void:
	if _shown != Rules.ACT or state.finale.act != Rules.PIE or not game.controller.local_peer_id in state.finale.losers:
		return
	var way: float = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	# 시작 전부터 누르고 있던 키는 시작하는 순간에 보낸다.
	if not _act.riding or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		way = 0.0
	if way != _dodge_sent:
		_dodge_sent = way
		_act.lean(way)
		game.controller.request_finale("dodge", Vector2(way, 0.0))


## 방장이 확인한 사건(MatchController.finale_event).
func receive(data: Dictionary) -> void:
	if live and _act != null:
		_act.event(data)


func actor_of(peer_id: int) -> Actor:
	return _actors.get(peer_id)


## 나간 사람의 배우를 뺀다. 결과 화면 뒤에서 마지막 장면이 이어지는 동안에도 부른다(빌린 몸이 사라졌는데 계속 움직이면 매 프레임 오류가 난다).
func _drop_missing(state: MatchState) -> void:
	var again: bool = false
	for peer: int in _actors.keys():
		if state.find_player(peer) != null and is_instance_valid(_actors[peer].view):
			continue
		var actor: Actor = _actors[peer]
		_actors.erase(peer)
		if _act != null and not _act.leave(actor): again = true
		actor.queue_free()
	if again: _raise(state.finale)
	# 주인공이 모두 나갔다.
	if _act != null and _act.stars.is_empty(): _close()


func _humans(state: MatchState) -> int:
	var count: int = 0
	for player: MatchPlayer in state.players:
		if not player.is_bot: count += 1
	return count
