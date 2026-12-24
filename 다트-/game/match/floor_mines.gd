extends Node3D
## [바닥 지뢰 — 2026-12-20 팀 피드백 "다트판에 심으면 체감이 안 된다 → 바닥에 심고 밟으면 천장까지 날아가게"]
## 지뢰 심기 카드 하나에 필요한 것이 모두 여기 있다. CardWorld 가 자식으로 하나 붙인다(class_name 없이 preload).
##
##   심을 자리  spot_of()          바라보는 바닥. 가구 · 벽 · 의자 · 다른 지뢰를 피해 가까운 빈 바닥을 찾는다.
##   [방장]     plant() · _physics_process   심기 · 밟았는지 보기 · 날려 보내기(GameView.knock_down launch).
##   [모두]     _process           경기 상태(MatchState.mines)에 있는 지뢰를 그린다 → 늦게 들어온 사람에게도 보인다.
##   [모두]     toss() · boom()    방장이 "card_fx" 로 알린 심는 순간 · 터지는 순간.
##
## 규칙: 누구든(심은 사람도) 밟으면 터진다. 점수는 안 깎인다 — 날아가 있는 시간이 벌이다. 점프하면 넘는다.
## 앉은 사람 · 쓰러진 사람은 밟지 않는다. 심을 때 이미 그 위에 서 있던 사람은 한 번 벗어난 뒤부터 밟힌다.

const Sfx = preload("res://art/audio/sfx.gd")
const BurstFx = preload("res://art/fx/burst_fx.gd")
const CardGear = preload("res://art/characters/card_gear.gd")
const CardMotion = preload("res://art/characters/card_motion.gd")
const CardCatalog = preload("res://game/card_round/rules/card_catalog.gd")
const CardActions = preload("res://game/match/match_card_actions.gd")
const Ragdoll = preload("res://art/characters/ragdoll.gd")

# ── 심을 자리 ──
## 몸에서 심을 수 있는 거리(m, 가까이 · 멀리)와 찾아볼 때 물러나는 간격.
const REACH := Vector2(0.9, 3.0)
const REACH_STEP: float = 0.3
## 의자 가운데에서 떨어질 거리(m) — 일어서자마자(의자에서 0.8m) 밟는 자리에는 못 심는다. 지뢰끼리의 거리(m).
const SEAT_GAP: float = 1.25
const MINE_GAP: float = 0.6
## 빈 바닥인지 볼 때 쓰는 원기둥(반지름, 높이 m).
const ROOM := Vector2(0.27, 0.5)
# ── 밟기 ──
## 심은 뒤 켜질 때까지(초) · 밟았다고 보는 거리(m) · 이보다 높이 뜬 발은 안 밟는다(m) · 한 프레임에 이보다 멀리 옮겨졌으면 걸어간 것이 아니다(m).
const ARM_SECONDS: float = 1.0
const TRIGGER: float = 0.42
const FOOT_CLEAR: float = 0.2
const STRIDE: float = 1.5
## 날아가는 빠르기(m/s): 위 · 걷던 쪽. 위 10.6 이면 천장(4.8m)에 닿고도 조금 남는다.
const LAUNCH_UP: float = 10.6
const LAUNCH_ALONG: float = 0.8
# ── 보이기 ──
## 손을 떠난 지뢰가 바닥에 닿기까지(초)와 그리는 포물선 높이(m).
const TOSS_SECONDS: float = 0.40
const TOSS_ARC: float = 0.35
## 빨간 불이 깜빡이는 간격(초): 아무도 없을 때 · 밟기 직전. 이 거리(m) 안으로 사람이 오면 빨라지고 삑 소리가 난다.
const BLINK := Vector2(1.1, 0.16)
const NEAR: float = 2.2
## 그을린 몸이 일어난 뒤에도 남는 시간 · 바닥 그을음이 남는 시간(초)과 폭(m).
const SOOT_SECONDS: float = 2.6
const SCORCH_SECONDS: float = 14.0
const SCORCH_WIDTH: float = 1.7
const OLIVE := Color("7f8a4a")
const OLIVE_DARK := Color("565f30")
const STRIPE := Color("e8b83a")
const LAMP_OFF := Color("6e1f1a")
const LAMP_ON := Color("ff4a30")
## 심을 자리 표시: 고리 · 그 안의 지뢰 그림자.
const RING := Color(1.0, 0.68, 0.22, 0.9)
const GHOST := Color(1.0, 0.68, 0.22, 0.5)
const SMOKE := [Color("4a403c"), Color("6a5c54"), Color("38302e"), Color("84746a")]
const DUST := [Color("b39a7c"), Color("9c8468"), Color("c4ad8f")]

var game: GameView
var _send: Callable
var _random := RandomNumberGenerator.new()
## [방장] 다음 지뢰 번호 · 지뢰 번호 → {armed: 켜지는 시각, inside: 심을 때 위에 있던 사람들} · 사람 → 지난 프레임 발 자리 · 날려 보낸 사람 → 끝나는 시각.
var _next_id: int = 0
var _watch: Dictionary = {}
var _feet: Dictionary = {}
var _blown: Dictionary = {}
## [화면] 지뢰 번호 → {node, lamp, at, by, age, phase, seen}. age < 0 = 던져지는 중 없이 이미 깔려 있던 것.
var _shown: Dictionary = {}
## 터진 지뢰 번호(늦게 온 옛 상태가 다시 그리지 않게).
var _gone: Dictionary = {}
var _match_id: int = -1
## 날아가는 중인 사람 peer ID → 지난 단계(Ragdoll.Flight).
var _flights: Dictionary = {}
var _ring: Node3D
var _spot := Vector3.INF
var _spot_known: bool = false
var _spot_wait: float = 0.0
static var _scorch: ImageTexture


func setup(owner: GameView, send: Callable) -> void:
	game = owner
	_send = send
	_random.randomize()


# ─────────────────────────────── 심을 자리 ───────────────────────────────

## 이 사람이 바라보는 바닥에서 심을 자리(월드). 앞이 막혔으면 옆으로 돌려 가며 가장 가까운 쪽을 고른다. 없으면 INF.
## 화면의 자리 표시(_preview)와 방장이 같은 함수를 쓴다.
func spot_of(actor: PlayerView) -> Vector3:
	return _look_spot(actor, actor.rotation.y, actor.pitch)


func _look_spot(actor: PlayerView, yaw: float, pitch: float) -> Vector3:
	var away: float = REACH.y
	if pitch < -0.05:
		away = (actor.eye_position().y - actor.global_position.y) / tan(-pitch)
	return _search(actor, yaw, clampf(away, REACH.x, REACH.y))


func _search(actor: PlayerView, yaw: float, want: float) -> Vector3:
	for step in range(13):
		for side: float in ([1.0] if step == 0 or step == 12 else [1.0, -1.0]):
			var way: Vector3 = Basis(Vector3.UP, yaw + side * step * PI / 12.0) * Vector3.FORWARD
			var away: float = want
			while away >= REACH.x - 0.001:
				var at: Vector3 = _floor(actor, way * away)
				if _free(actor, at): return at
				away -= REACH_STEP
			away = want + REACH_STEP
			while away <= REACH.y:
				var at: Vector3 = _floor(actor, way * away)
				if _free(actor, at): return at
				away += REACH_STEP
	return Vector3.INF


static func _floor(actor: PlayerView, offset: Vector3) -> Vector3:
	return Vector3(actor.global_position.x + offset.x, 0.0, actor.global_position.z + offset.z)


## 여기에 심어도 되는가: 걸을 수 있는 바닥 · 의자와 다른 지뢰에서 떨어짐 · 가구에 안 겹침 · 몸에서 보임(벽이나 테이블 너머가 아님).
func _free(actor: PlayerView, at: Vector3) -> bool:
	if TableView.clamp_floor(at).distance_to(at) > 0.01:
		return false
	for player in game.controller.state.players:
		if _flat(TableView.seat_spot(player.seat), at) < SEAT_GAP: return false
	for mine: Dictionary in game.controller.state.mines:
		if _flat(mine.at, at) < MINE_GAP: return false
	var space := get_world_3d().direct_space_state
	var shape := CylinderShape3D.new()
	shape.radius = ROOM.x
	shape.height = ROOM.y
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = shape
	room.transform.origin = at + Vector3.UP * (ROOM.y * 0.5 + 0.06)
	room.collision_mask = 1 | TableView.PLAYER_ONLY_LAYER
	if not space.intersect_shape(room, 1).is_empty():
		return false
	var chest := Vector3(actor.global_position.x, 0.95, actor.global_position.z)
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, at + Vector3.UP * 0.1, 1)).is_empty()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## 봇은 다트 홀 쪽 바닥 아무 데나 고른다(사람들이 던지러 가는 길).
func _bot_spot(actor: PlayerView) -> Vector3:
	var toward: Vector3 = Vector3(0.0, 0.0, TableView.THROW_LINE_Z) - actor.global_position
	var yaw: float = atan2(-toward.x, -toward.z) + _random.randf_range(-0.7, 0.7)
	return _search(actor, yaw, _random.randf_range(1.6, REACH.y))


# ─────────────────────────────── 방장 판정 ───────────────────────────────

## [방장] 지뢰 심기 카드를 썼다. 심을 자리가 없으면 false(카드는 MatchCards._use 가 먼저 막는다).
func plant(caster: PlayerView) -> bool:
	var at: Vector3 = _bot_spot(caster) if caster.identity.is_bot else spot_of(caster)
	if not at.is_finite():
		return false
	_next_id += 1
	game.controller.state.mines.append({"id": _next_id, "at": at, "by": caster.identity.peer_id})
	_send.call({"kind": "mine_set", "id": _next_id, "at": at, "peer_id": caster.identity.peer_id})
	return true


## [방장] 걷는 사람의 발이 지뢰에 닿았는지 본다. 빠르게 지나가도 놓치지 않게 지난 자리에서 지금 자리까지의 선으로 잰다.
func _physics_process(_delta: float) -> void:
	if game == null or not multiplayer.is_server():
		return
	var state: MatchState = game.controller.state
	if state.mines.is_empty():
		_watch.clear()
		_feet.clear()
		return
	var now: float = game.controller._now()
	for mine: Dictionary in state.mines:
		if not _watch.has(mine.id):
			_watch[mine.id] = {"armed": now + ARM_SECONDS, "inside": game.actors.keys().filter(func(peer: int) -> bool: return _walks(peer, now) and _flat((game.actors[peer] as PlayerView).global_position, mine.at) <= TRIGGER)}
	for peer: int in game.actors:
		if not _walks(peer, now):
			_feet.erase(peer)
			continue
		var at: Vector3 = (game.actors[peer] as PlayerView).global_position
		var was: Vector3 = _feet.get(peer, at)
		_feet[peer] = at
		if was.distance_to(at) > STRIDE: was = at
		for mine: Dictionary in state.mines:
			var watch: Dictionary = _watch[mine.id]
			if (watch.inside as Array).has(peer):
				if _flat(at, mine.at) > TRIGGER + 0.08: (watch.inside as Array).erase(peer)
				continue
			if now < float(watch.armed) or minf(was.y, at.y) > FOOT_CLEAR:
				continue
			var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(mine.at.x, mine.at.z), Vector2(was.x, was.z), Vector2(at.x, at.z))
			if nearest.distance_to(Vector2(mine.at.x, mine.at.z)) <= TRIGGER:
				_blow(mine, peer, at - was)
				return


## 바닥을 걷는 중인 사람인가(앉음 · 쓰러짐 · 이미 날아가는 중 · 과녁판에 묶임은 아니다).
func _walks(peer: int, now: float) -> bool:
	var actor := game.actors.get(peer) as PlayerView
	return actor != null and not actor.seated and not actor.fallen and peer != game.strapped_id and now >= float(_blown.get(peer, 0.0))


## [방장] 터졌다: 지뢰를 지우고 밟은 사람을 걷던 쪽으로 살짝, 위로 세게 날린다.
func _blow(mine: Dictionary, peer: int, stride: Vector3) -> void:
	var controller: MatchController = game.controller
	var victim := game.actors[peer] as PlayerView
	controller.state.mines.erase(mine)
	_watch.erase(mine.id)
	_blown[peer] = controller._now() + PlayerView.LAUNCH_SECONDS
	var along := Vector3(stride.x, 0.0, stride.z)
	if along.length() < 0.005: along = Basis(Vector3.UP, victim.rotation.y) * Vector3.FORWARD
	game.knock_down(peer, along.normalized() * LAUNCH_ALONG + Vector3.UP * LAUNCH_UP, 0.0, true)
	_send.call({"kind": "mine_boom", "id": mine.id, "at": mine.at, "victim": peer})
	var planter: MatchPlayer = controller.state.find_player(int(mine.by))
	var stepped: MatchPlayer = controller.state.find_player(peer)
	if planter == stepped or planter == null:
		controller.add_feed(controller.feed_entry("broken", stepped, "자기 지뢰를 밟음" if planter != null else "지뢰를 밟음"))
	else:
		controller.add_feed(controller.feed_entry("broken", planter, "지뢰 쾅!", stepped))
	controller._publish()


# ─────────────────────────────── 모든 화면 ───────────────────────────────

func _process(delta: float) -> void:
	if game == null or DisplayServer.get_name() == "headless":
		return
	_reconcile()
	for id: int in _shown:
		_animate(_shown[id], delta)
	_follow_flights()
	_preview(delta)


## 경기 상태에 있는 지뢰와 그려 둔 지뢰를 맞춘다. 밟지 않았는데 사라졌으면(무효) 연기만 풀썩 난다.
func _reconcile() -> void:
	var state: MatchState = game.controller.state
	if state.match_id != _match_id:
		_match_id = state.match_id
		for id: int in _shown: (_shown[id].node as Node).queue_free()
		_shown.clear()
		_gone.clear()
		_flights.clear()
	var there: Dictionary = {}
	for mine: Dictionary in state.mines:
		there[int(mine.id)] = true
		if not _shown.has(int(mine.id)) and not _gone.has(int(mine.id)):
			_show(int(mine.id), mine.at, int(mine.by))
		if _shown.has(int(mine.id)): _shown[int(mine.id)].seen = true
	for id: int in _shown.keys():
		var entry: Dictionary = _shown[id]
		# 심었다는 소식이 상태보다 먼저 올 수 있다 → 한 번이라도 상태에서 본 뒤에 없어져야 걷는다.
		if there.has(id) or (not bool(entry.seen) and float(entry.age) < 2.0):
			continue
		if not state.phase in [MatchState.Phase.FINISHED, MatchState.Phase.FINALE] and state.punish_target == 0:
			_puff(entry.at, 6, 0.45, DUST)
			Sfx.play_at(self, "pop", entry.at, -6.0, 1.3)
		(entry.node as Node).queue_free()
		_shown.erase(id)


func _show(id: int, at: Vector3, by: int) -> Dictionary:
	var node := Node3D.new()
	node.name = "Mine%d" % id
	var body := MeshInstance3D.new()
	body.mesh = mesh()
	node.add_child(body)
	var lamp := MeshInstance3D.new()
	lamp.mesh = _lamp_mesh()
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.visible = false
	node.add_child(lamp)
	add_child(node)
	node.global_position = at
	node.rotation.y = fmod(id * 1.9, TAU)
	var entry := {"node": node, "lamp": lamp, "at": at, "by": by, "age": 10.0, "phase": 0.0, "seen": false, "landed": true}
	_shown[id] = entry
	return entry


## 대전차 지뢰: 납작한 올리브색 원판 + 가운데 압력판 + 살 여덟 + 노란 띠 + 손잡이 + 꺼진 전구.
static func mesh() -> ArrayMesh:
	return CardGear._mesh("floor_mine", func(clay: CardGear.Clay) -> void:
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.215, 0.0), Vector2(0.235, 0.012), Vector2(0.235, 0.034), Vector2(0.205, 0.056), Vector2(0.0, 0.060)]), Transform3D.IDENTITY, OLIVE, CardGear.Clay.MATTE, 28)
		clay.lathe(PackedVector2Array([Vector2(0.222, 0.016), Vector2(0.2395, 0.018), Vector2(0.2395, 0.029), Vector2(0.222, 0.031)]), Transform3D.IDENTITY, STRIPE, CardGear.Clay.MATTE, 28)
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.055), Vector2(0.126, 0.055), Vector2(0.126, 0.070), Vector2(0.112, 0.080), Vector2(0.0, 0.082)]), Transform3D.IDENTITY, OLIVE_DARK, CardGear.Clay.MATTE, 24)
		for k in range(8):
			var way := Vector3(cos(TAU * k / 8.0), 0.0, sin(TAU * k / 8.0))
			clay.rod(way * 0.138 + Vector3.UP * 0.058, way * 0.200 + Vector3.UP * 0.054, 0.010, OLIVE_DARK)
		clay.tube(PackedVector3Array([Vector3(0.222, 0.030, -0.052), Vector3(0.268, 0.034, -0.044), Vector3(0.280, 0.034, 0.0), Vector3(0.268, 0.034, 0.044), Vector3(0.222, 0.030, 0.052)]), [0.009], Color("3c3f33"), CardGear.Clay.MATTE, false, 8)
		clay.ball(Vector3(0.0, 0.086, 0.0), Vector3(0.030, 0.022, 0.030), LAMP_OFF, CardGear.Clay.SHINY))


static func _lamp_mesh() -> ArrayMesh:
	return CardGear._mesh("floor_mine_lamp", func(clay: CardGear.Clay) -> void: clay.ball(Vector3(0.0, 0.094, 0.0), Vector3(0.034, 0.026, 0.034), LAMP_ON, CardGear.Clay.GLOW))


## 지뢰 메시와 바닥 그을음 그림을 하나씩 미리 만든다(app/asset_warmup.gd). 남은 것이 있으면 true.
static func prewarm_step() -> bool:
	if not CardGear.has_mesh("floor_mine"):
		mesh()
	elif not CardGear.has_mesh("floor_mine_lamp"):
		_lamp_mesh()
	elif _scorch == null:
		_scorch_texture()
	else:
		return false
	return true


## 손에서 던져져 바닥에 놓이고, 켜진 뒤 불이 깜빡인다.
func _animate(entry: Dictionary, delta: float) -> void:
	entry.age = float(entry.age) + delta
	var node: Node3D = entry.node
	var flown: float = float(entry.age) - CardMotion.PLANT_LET_GO
	if flown < TOSS_SECONDS:
		var hand: Vector3 = _hand_of(int(entry.by))
		if flown <= 0.0 or not (entry.get("from", Vector3.INF) as Vector3).is_finite():
			entry["from"] = hand if hand.is_finite() else entry.at + Vector3.UP * 0.9
		var along: float = clampf(flown / TOSS_SECONDS, 0.0, 1.0)
		node.global_position = (entry.from as Vector3).lerp(entry.at, along) + Vector3.UP * TOSS_ARC * 4.0 * along * (1.0 - along)
		node.rotation = Vector3(0.9 * (1.0 - along), float(entry.turn) - 9.0 * (1.0 - along), 0.5 * (1.0 - along))
		node.scale = Vector3.ONE * lerpf(0.7, 1.0, along)
		return
	if not bool(entry.landed):
		entry.landed = true
		node.global_position = entry.at
		node.rotation = Vector3(0.0, float(entry.turn), 0.0)
		BurstFx.spawn(self, "cork", entry.at + Vector3.UP * 0.04, Vector3.UP * 0.5)
		Sfx.play_at(self, "thunk", entry.at, 0.0, 0.75)
	# 바닥에 철퍼덕 눌렸다 돌아온다.
	var rest: float = flown - TOSS_SECONDS
	var press: float = sin(rest * 26.0) * exp(-rest * 9.0) * 0.28 if rest < 0.6 else 0.0
	node.scale = Vector3(1.0 + press * 0.4, 1.0 - press, 1.0 + press * 0.4)
	var lamp: Node3D = entry.lamp
	if float(entry.age) < ARM_SECONDS:
		return
	var close: float = INF
	for actor: PlayerView in game.actors.values():
		if not actor.seated and not actor.fallen: close = minf(close, _flat(actor.global_position, entry.at))
	var period: float = lerpf(BLINK.y, BLINK.x, smoothstep(TRIGGER, NEAR, close))
	var phase: float = float(entry.phase) + delta / period
	if phase >= 1.0:
		phase = fmod(phase, 1.0)
		if close < NEAR: Sfx.play_at(self, "tick", entry.at, -4.0, 1.7)
	entry.phase = phase
	lamp.visible = phase < 0.35


## 심은 사람의 손(월드). 내 1인칭이면 화면 아래쪽 손 자리. 모르면 INF.
func _hand_of(peer: int) -> Vector3:
	var actor := game.actors.get(peer) as PlayerView
	if actor == null:
		return Vector3.INF
	if peer == game.controller.local_peer_id and game.first_person_view():
		return game.camera.global_position - game.camera.global_basis.z * 0.55 - game.camera.global_basis.y * 0.42 + game.camera.global_basis.x * 0.16
	return actor.lead_hand_at()


## 방장이 심었다고 알렸다: 쓴 사람 손에서 바닥으로 굴러 나간다.
func toss(data: Dictionary) -> void:
	var id: int = int(data.get("id", 0))
	if _gone.has(id):
		return
	if not _shown.has(id): _show(id, data.get("at", Vector3.ZERO), int(data.get("peer_id", 0)))
	var entry: Dictionary = _shown[id]
	entry.age = 0.0
	entry.landed = false
	entry["turn"] = (entry.node as Node3D).rotation.y
	var hand: Vector3 = _hand_of(int(entry.by))
	if hand.is_finite(): (entry.node as Node3D).global_position = hand
	Sfx.play_at(self, "whoosh", entry.at + Vector3.UP * 0.6, -6.0, 0.8)


## 터졌다(방장이 알림): 불꽃 · 나무 조각 · 연기 · 번쩍이는 빛 · 바닥 그을음, 밟은 사람은 새까맣게 타서 날아간다.
func boom(data: Dictionary) -> void:
	var id: int = int(data.get("id", 0))
	var at: Vector3 = data.get("at", Vector3.ZERO)
	_gone[id] = true
	if _shown.has(id):
		(_shown[id].node as Node).queue_free()
		_shown.erase(id)
	BurstFx.spawn(self, "explosion", at + Vector3.UP * 0.15, Vector3.UP * 2.0)
	BurstFx.spawn(self, "explosion", at + Vector3.UP * 0.5, Vector3.UP)
	BurstFx.spawn(self, "sparks", at + Vector3.UP * 0.3, Vector3.UP)
	BurstFx.spawn(self, "wood", at + Vector3.UP * 0.1, Vector3.UP * 2.0)
	_puff(at, 14, 1.0, SMOKE)
	_flash(at)
	_scorch_floor(at)
	Sfx.play_at(self, "boom", at, 4.0, 0.95)
	var peer: int = int(data.get("victim", 0))
	var victim := game.actors.get(peer) as PlayerView
	if victim == null:
		return
	victim.char_body(SOOT_SECONDS)
	_flights[peer] = Ragdoll.Flight.UP
	if peer == game.controller.local_peer_id: game.show_blast()


## 날아간 몸이 천장에 쿵, 바닥에 털썩 닿는 순간의 소리와 먼지.
func _follow_flights() -> void:
	for peer: int in _flights.keys():
		var victim := game.actors.get(peer) as PlayerView
		var stage: int = victim.flight_stage() if victim != null else 0
		if stage == int(_flights[peer]):
			continue
		_flights[peer] = stage
		if victim == null or stage == Ragdoll.Flight.NONE:
			_flights.erase(peer)
			continue
		var body: Vector3 = victim.fallen_center()
		if stage == Ragdoll.Flight.CEILING:
			var above := Vector3(body.x, TableView.CEILING_HEIGHT - 0.08, body.z)
			BurstFx.spawn(self, "cork", above, Vector3.DOWN * 0.8)
			BurstFx.spawn(self, "wood", above, Vector3.DOWN * 0.5)
			BurstFx.spawn(self, "stars", body, Vector3.DOWN)
			Sfx.play_at(self, "body", above, 5.0, 0.85)
			Sfx.play_at(self, "crack", above, 0.0, 0.8)
		elif stage == Ragdoll.Flight.LANDED:
			_puff(Vector3(body.x, 0.0, body.z), 10, 0.7, DUST)
			BurstFx.spawn(self, "stars", body + Vector3.UP * 0.3, Vector3.UP)
			Sfx.play_at(self, "body", body, 3.0, 0.8)
			_flights.erase(peer)


## 뭉게뭉게 피었다 오그라드는 로우폴리 연기(투명 재질 없이 크기만 바꾼다). 먼지(DUST)는 납작하게 바닥을 따라 퍼진다.
func _puff(at: Vector3, count: int, size: float, colors: Array) -> void:
	var low: bool = colors == DUST
	for k in range(count):
		var ball := MeshInstance3D.new()
		ball.mesh = BurstFx._round_mesh(0.24)
		ball.material_override = BurstFx._material(colors[k % colors.size()], "cork")
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ball)
		var way: Vector3 = Basis(Vector3.UP, TAU * k / count + _random.randf() * 0.6) * Vector3.FORWARD
		ball.global_position = at + way * 0.10 * size + Vector3.UP * 0.12
		ball.scale = Vector3.ONE * 0.1
		ball.rotation = Vector3(0.0 if low else _random.randf() * TAU, _random.randf() * TAU, 0.0)
		var life: float = _random.randf_range(0.45, 0.7) if low else _random.randf_range(0.7, 1.2)
		var to: Vector3 = at + way * _random.randf_range(0.6, 1.0) * size + Vector3.UP * 0.08 if low \
			else at + way * _random.randf_range(0.2, 0.75) * size + Vector3.UP * _random.randf_range(0.2, 1.5) * size
		var full: Vector3 = Vector3(1.0, 0.45, 1.0) * _random.randf_range(0.4, 0.8) * size if low else Vector3.ONE * _random.randf_range(0.7, 1.6) * size
		var tween := ball.create_tween().set_parallel()
		tween.tween_property(ball, "global_position", to, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tween.tween_property(ball, "scale", full, life * 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tween.tween_property(ball, "scale", Vector3.ONE * 0.01, life * 0.6).set_delay(life * 0.4).set_ease(Tween.EASE_IN)
		tween.chain().tween_callback(ball.queue_free)


func _flash(at: Vector3) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color("ffb45a")
	light.light_energy = 7.0
	light.omni_range = 5.5
	light.shadow_enabled = false
	add_child(light)
	light.global_position = at + Vector3.UP * 0.7
	var tween := light.create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.32).set_ease(Tween.EASE_OUT)
	tween.tween_callback(light.queue_free)


## 바닥에 남는 그을음(데칼 — 러그 · 카펫 위에도 그대로 칠해진다).
func _scorch_floor(at: Vector3) -> void:
	var mark := Decal.new()
	mark.texture_albedo = _scorch_texture()
	mark.size = Vector3(SCORCH_WIDTH, 0.16, SCORCH_WIDTH)
	mark.normal_fade = 0.6
	mark.upper_fade = 0.2
	mark.lower_fade = 0.2
	add_child(mark)
	mark.global_position = Vector3(at.x, 0.012, at.z)
	mark.rotation.y = _random.randf() * TAU
	var tween := mark.create_tween()
	tween.tween_property(mark, "modulate:a", 0.0, 3.0).set_delay(SCORCH_SECONDS - 3.0)
	tween.tween_callback(mark.queue_free)


## 가장자리가 뾰족뾰족 튄 검은 얼룩(한 번 그려 같이 쓴다).
static func _scorch_texture() -> ImageTexture:
	if _scorch == null:
		var size: int = 96
		var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
		for y in range(size):
			for x in range(size):
				var point := Vector2(x + 0.5, y + 0.5) / size * 2.0 - Vector2.ONE
				var angle: float = point.angle()
				var edge: float = 0.62 + 0.16 * sin(angle * 9.0 + 0.7) + 0.10 * sin(angle * 5.0 + 2.1) + 0.07 * sin(angle * 17.0)
				var dark: float = 1.0 - smoothstep(edge * 0.35, edge, point.length())
				image.set_pixel(x, y, Color(0.045, 0.035, 0.03, dark * 0.86))
		image.generate_mipmaps()
		_scorch = ImageTexture.create_from_image(image)
	return _scorch


# ─────────────────────────────── 내 화면: 심을 자리 표시 ───────────────────────────────

## 지금 심을 자리가 있는가(화면 안내 — ui/lounge_hud.gd). 카드를 막 들어 아직 찾아보기 전이면 있다고 본다(판단은 방장이 한다).
func has_spot() -> bool:
	return not _spot_known or _spot.is_finite()


## 지뢰 심기를 들고 있으면 심길 바닥에 고리와 지뢰 그림자를 보인다(나만).
func _preview(delta: float) -> void:
	var me: MatchPlayer = game.controller.state.find_player(game.controller.local_peer_id)
	var actor := game.actors.get(game.controller.local_peer_id) as PlayerView
	var holding: bool = me != null and actor != null and not actor.fallen and me.pending_card >= 0 and str(CardCatalog.card(me.pending_card).effect) == "mine" \
		and game.controller.state.phase in [MatchState.Phase.AIMING, MatchState.Phase.FLIGHT]
	if not holding:
		if _ring != null: _ring.visible = false
		_spot_wait = 0.0
		_spot_known = false
		return
	_spot_wait -= delta
	if _spot_wait <= 0.0:
		_spot_wait = 0.05
		_spot = _look_spot(actor, game._yaw, game._pitch)
		_spot_known = true
	if _ring == null: _ring = _build_ring()
	_ring.visible = _spot.is_finite() and CardActions.context_problem(me.pending_card, me.peer_id, game.controller.state).is_empty()
	if not _ring.visible:
		return
	var away: float = _ring.global_position.distance_to(_spot)
	_ring.global_position = _spot if away > 1.2 else _ring.global_position.lerp(_spot, 1.0 - exp(-22.0 * delta))
	var beat: float = 1.0 + 0.05 * sin(Time.get_ticks_msec() * 0.007)
	_ring.get_child(0).scale = Vector3(beat, 1.0, beat)


func _build_ring() -> Node3D:
	var ring := Node3D.new()
	ring.name = "MineSpot"
	var hoop := TorusMesh.new()
	hoop.inner_radius = TRIGGER - 0.025
	hoop.outer_radius = TRIGGER + 0.005
	hoop.rings = 40
	hoop.ring_segments = 6
	for piece: Mesh in [hoop, mesh()]:
		var node := MeshInstance3D.new()
		node.mesh = piece
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.albedo_color = RING if piece == hoop else GHOST
		node.material_override = paint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position.y = 0.035 if piece == hoop else 0.02
		ring.add_child(node)
	add_child(ring)
	return ring
