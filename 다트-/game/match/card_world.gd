extends Node3D
## [카드가 사람·물건에 닿는 일] 속박·끌어당기기·카드 던지기·태클(2026-12-04)의 방장 판정과 모든 화면의 겉모습(2026-11-21 새 카드).
##
## GameView 가 자식으로 하나 붙인다(configure). 다른 작업자가 찾기 쉽게 이 카드들은 이 파일 하나에만 있다.
## - host_action(): 방장만. MatchController.card_world 로 불린다 — 조준선에 걸린 사람 찾기·기절·끌어당기기·카드 비행.
## - play(): 모든 화면. 방장이 "card_fx" 게임 이벤트로 보낸 값을 그대로 그린다(판정 근거 아님).
## 겉모습은 코드로 만든 작은 도형(구슬·고리·카드 한 장)과 발광 재질뿐이다 — 손으로 만든 애니메이션·그림 파일이 없어
## 용량이 늘지 않고, 수치(빠르기·색·시간)는 아래 상수만 고치면 된다.

const Sfx = preload("res://art/audio/sfx.gd")
const BurstFx = preload("res://art/fx/burst_fx.gd")
const TackleMotion = preload("res://art/characters/tackle_motion.gd")
## 조준 카드(속박·끌어당기기)가 닿는 거리(m)와 몸통 판정 반지름(m).
const AIM_RANGE: float = 15.0
const AIM_RADIUS: float = 0.5
## 속박 그물·끌어당기는 갈고리가 날아가는 빠르기(m/s).
const ORB_SPEED: float = 16.0
## 속박: 못 움직이는 시간(초). 끌어당기기: 끌려온 뒤 잠깐 멈추는 시간(초).
const BIND_SECONDS: float = 2.5
const PULL_STUN: float = 0.8
## 끌려온 사람이 멈추는 자리(카드 쓴 사람 앞, m)와 최고 빠르기(m/s). 넉백은 초당 KNOCKBACK_DECAY 씩 줄어든다(PlayerView.simulate).
const PULL_GAP: float = 1.0
const PULL_MAX_SPEED: float = 12.0
const KNOCKBACK_DECAY: float = 9.0
## 카드 던지기: 빠르기(m/s, 충전 0 → 1)·떨어짐·최대 비행 시간과 맞은 사람 기절(초).
const CARD_SPEED := Vector2(14.0, 24.0)
const CARD_GRAVITY: float = 1.2
const CARD_MAX_TIME: float = 1.4
const CARD_STUN: float = 1.5
## [2026-12-04 요청 ⑦ 태클] 몸을 날리는 거리(m)·옆 판정 반지름(m) — 조준 카드보다 짧고 넓다(몸으로 부딪히니까).
const TACKLE_RANGE: float = 4.5
const TACKLE_RADIUS: float = 0.65
## 몸을 날리는 처음 빠르기 상한(m/s). 넉백처럼 초당 KNOCKBACK_DECAY 씩 줄어 TACKLE_RANGE 쯤에서 멈춘다.
const TACKLE_MAX_SPEED: float = 9.5
## 맞은 사람을 미는 세기(m/s, 앞 + 위) — 래그돌이 태클 방향으로 넘어진다.
## 날아가며 허리를 감싸 안으면(가까운 상대) TACKLE_PUSH, 배로 미끄러지며 다리를 쓸면(먼 상대) TACKLE_SWEEP(위로 더 — 다리가 들린다).
const TACKLE_PUSH := Vector2(4.0, 2.4)
const TACKLE_SWEEP := Vector2(3.4, 3.0)
## 맞은 높이(m): 허리 · 정강이. 래그돌이 그 근처 조각을 더 세게 민다.
const TACKLE_WAIST: float = 0.75
const TACKLE_SHIN: float = 0.3
## [2026-12-12 다이빙 태클] 몸을 날리기 전 웅크리는 시간(초). 이만큼 늦게 출발한다(보는 사람이 "온다"를 알아챌 틈).
const TACKLE_WINDUP: float = 0.14
## 태클한 사람이 다시 움직이기까지 더 쉬는 시간(초): 맞혔을 때(팔로 밀고 일어남) · 빗나갔을 때(엎어졌다 일어나 휘청).
const TACKLE_RECOVER: float = 0.40
const TACKLE_MISS_RECOVER: float = 1.0
const TACKLE_COLOR := Color("ff7a4d")
const BIND_COLOR := Color("b26bff")
const PULL_COLOR := Color("ffb347")
const CARD_COLOR := Color("f4ead2")

var game: GameView
## [방장] 날아가는 중인 속박·끌어당기기 구슬(맞을 사람 peer ID → 종류). 닿으면 지운다.
var _flying: Dictionary = {}
## [방장] 무효로 지운 구슬(맞을 사람 peer ID → 종류). 닿아도 효과를 걸지 않는다.
var _cancelled: Dictionary = {}
## [방장] 속박·끌려감이 걸린 사람(peer ID → 풀리는 방장 시각). 무효(×0)가 지금 걸린 것만 푼다.
var _landed: Dictionary = {}


func setup(owner: GameView) -> void:
	game = owner


# ─────────────────────────────── 방장 판정 ───────────────────────────────

## [방장] MatchController.card_world 가 부른다. "bind"/"pull" → 맞은 사람 peer ID(0 = 빗나감), "card_throw" → 던졌으면 true,
## "holding" → 지금 날아가거나 걸려 있는 속박·끌어당기기가 있나, "release_all" → 무효로 모두 풀기(release_all).
func host_action(action: String, data: Dictionary) -> Variant:
	if action == "holding":
		return holding()
	if action == "release_all":
		release_all()
		return true
	var caster := game.actors.get(int(data.get("peer_id", 0))) as PlayerView
	if caster == null or caster.fallen:
		return false if action == "card_throw" else 0
	match action:
		"bind", "pull":
			return _aim_card(action, caster)
		"tackle":
			return _tackle(caster)
		"card_throw":
			return _throw_card(caster, clampf(float(data.get("charge", 0.5)), 0.0, 1.0))
	return null


## [방장] 지금 날아가는 구슬이나 아직 안 풀린 속박·끌려감이 있는가(무효로 지울 거리, MatchCards._has_board_traces).
func holding() -> bool:
	if not _flying.is_empty(): return true
	var now: float = game.controller._now()
	for until in _landed.values():
		if float(until) > now: return true
	return false


## [방장] 무효(×0) 판 초기화(2026-11-30, MatchCards._wipe_board): 날아가는 구슬은 닿아도 아무 일 없게, 묶인 사람은 바로 풀고,
## 끌려오던 사람은 그 자리에 멈춘다(끌려온 자리는 되돌리지 않는다). 모든 화면의 그물·고리도 걷는다.
func release_all() -> void:
	var now: float = game.controller._now()
	for victim_id: int in _flying:
		_cancelled[victim_id] = _flying[victim_id]
		_send({"kind": "release", "victim": victim_id, "peer_id": 0})
	_flying.clear()
	for victim_id: int in _landed:
		if float(_landed[victim_id]) <= now: continue
		game.unfreeze_player(victim_id)
		var victim := game.actors.get(victim_id) as PlayerView
		if victim != null: victim.knockback = Vector3.ZERO
		_send({"kind": "release", "victim": victim_id, "peer_id": 0})
	_landed.clear()


## 보는 방향(몸 회전 + 고개 각도). 그냥 던진 다트(GameView.throw_stray)와 같은 계산이다.
static func look_direction(actor: PlayerView) -> Vector3:
	return Basis(Vector3.UP, actor.rotation.y) * Basis(Vector3.RIGHT, actor.pitch) * Vector3.FORWARD


## 조준선(eye → direction)에 가장 먼저 걸리는 서 있는 사람(벽 뒤는 안 된다). 없으면 null.
## reach·radius = 닿는 거리와 몸통 판정 반지름(기본은 조준 카드 값, 태클은 짧고 넓게 — 2026-12-04).
func aimed_player(caster: PlayerView, eye: Vector3, direction: Vector3, reach: float = AIM_RANGE, radius: float = AIM_RADIUS) -> PlayerView:
	var space := get_world_3d().direct_space_state
	var best: PlayerView = null
	var best_along: float = reach
	for actor: PlayerView in game.actors.values():
		if actor == caster or actor.seated or actor.fallen or not actor.visible:
			continue
		var chest: Vector3 = actor.global_position + Vector3.UP * 0.9 * actor.body_scale
		var along: float = (chest - eye).dot(direction)
		if along < 0.3 or along > best_along:
			continue
		var point: Vector3 = eye + direction * along
		var flat: float = Vector2(point.x - actor.global_position.x, point.z - actor.global_position.z).length()
		if flat > radius or point.y < actor.global_position.y - 0.1 or point.y > actor.global_position.y + 1.9 * actor.body_scale:
			continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, point, 1)).is_empty():
			continue
		best = actor
		best_along = along
	return best


## 속박·끌어당기기: 구슬을 날리고 닿는 순간(비행 시간 뒤) 효과를 건다. 맞은 사람 peer ID.
func _aim_card(kind: String, caster: PlayerView) -> int:
	var eye: Vector3 = caster.eye_position()
	var direction: Vector3 = look_direction(caster)
	var victim: PlayerView = aimed_player(caster, eye, direction)
	var end: Vector3 = eye + direction * AIM_RANGE
	if victim != null:
		end = victim.global_position + Vector3.UP * 1.1 * victim.body_scale
	else:
		var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, end, 1))
		if not wall.is_empty(): end = wall.position
	var start: Vector3 = eye + direction * 0.4 + Vector3.DOWN * 0.15
	var travel: float = maxf(start.distance_to(end) / ORB_SPEED, 0.05)
	var victim_id: int = victim.identity.peer_id if victim != null else 0
	if victim_id != 0: _flying[victim_id] = kind
	_send({"kind": kind, "from": start, "to": end, "duration": travel, "victim": victim_id, "peer_id": caster.identity.peer_id})
	if victim_id != 0:
		# 노드 트윈은 경기 화면이 지워지면 같이 사라진다(create_timer 는 지워진 뒤에도 불려 오류가 난다 — 11-17 기록).
		create_tween().tween_callback(_land.bind(kind, victim_id, caster.identity.peer_id)).set_delay(travel)
	return victim_id


## 구슬이 닿았다: 속박 = 제자리에 묶기, 끌어당기기 = 카드 쓴 사람 앞까지 미끄러져 오게(넉백) + 잠깐 멈춤.
func _land(kind: String, victim_id: int, caster_id: int) -> void:
	var victim := game.actors.get(victim_id) as PlayerView
	var caster := game.actors.get(caster_id) as PlayerView
	_flying.erase(victim_id)
	if _cancelled.has(victim_id):
		_cancelled.erase(victim_id)
		return
	if victim == null or victim.fallen:
		return
	if kind == "bind":
		_landed[victim_id] = game.controller._now() + BIND_SECONDS
		game.freeze_player(victim_id, BIND_SECONDS)
		return
	if caster == null or victim.seated:
		return
	var toward: Vector3 = caster.global_position - victim.global_position
	toward.y = 0.0
	var distance: float = maxf(toward.length() - PULL_GAP, 0.0)
	# 넉백이 초당 KNOCKBACK_DECAY 씩 줄면 v²/(2·감속) 만큼 간다 → 그만큼 가도록 처음 빠르기를 정한다.
	var speed: float = minf(sqrt(2.0 * KNOCKBACK_DECAY * distance), PULL_MAX_SPEED)
	victim.knockback = toward.normalized() * speed
	_landed[victim_id] = game.controller._now() + speed / KNOCKBACK_DECAY + PULL_STUN
	game.freeze_player(victim_id, speed / KNOCKBACK_DECAY + PULL_STUN)


## [2026-12-04 요청 ⑦ 태클 · 2026-12-12 다이빙 태클] 보는 방향(수평)으로 몸을 날린다. TACKLE_WINDUP 만큼 웅크렸다가 출발하고,
## TACKLE_RANGE 안에서 처음 걸린 서 있는 사람에게 닿는 순간 그 사람을 쓰러뜨린다(GameView.knock_down — 래그돌 + 기절, 모든 화면).
## 몸이 나가는 것은 넉백(초당 KNOCKBACK_DECAY 감속)이라 방장 시뮬레이션 그대로 모든 화면에 자리로 간다 — 엎드려 미끄러지는 모양과 맞는다.
## "닿는 순간"은 엎드린 머리 앞끝이 상대 몸 앞에 닿을 때다(TackleMotion.BODY_AHEAD — 예전엔 캡슐끼리 재서 몸을 뚫은 뒤에 맞았다).
## 그동안 태클한 사람은 조작이 막히고(freeze_player), 빗나가면 TACKLE_MISS_RECOVER 만큼 더 엎어져 있다 휘청인다.
## 앉아 있으면 먼저 일어나 선 자리에서 몸을 날린다. 맞은 사람 peer ID(0 = 헛태클).
func _tackle(caster: PlayerView) -> int:
	if caster.seated:
		caster.seated = false
		caster.position = TableView.standing_spot(caster.identity.seat)
		caster.update_posture()
	var forward: Vector3 = Basis(Vector3.UP, caster.rotation.y) * Vector3.FORWARD
	var chest: Vector3 = caster.global_position + Vector3.UP * 0.9 * caster.body_scale
	var victim: PlayerView = aimed_player(caster, chest, forward, TACKLE_RANGE, TACKLE_RADIUS)
	# 가는 길의 벽(바닥 층 1)까지만 몸을 날린다 — 엎드린 손끝이 벽에 닿기 전에 멈춘다.
	var reach: float = TACKLE_RANGE
	var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + forward * TACKLE_RANGE, 1))
	if not wall.is_empty():
		reach = maxf(chest.distance_to(wall.position) - TackleMotion.HANDS_AHEAD * caster.body_scale, 0.3)
	var contact: float = reach
	if victim != null:
		var to_victim: Vector3 = victim.global_position - caster.global_position
		to_victim.y = 0.0
		contact = maxf(to_victim.length() - TackleMotion.BODY_AHEAD * caster.body_scale - 0.25, 0.15)
		# 맞히면 그 사람 자리까지 조금 더 미끄러진다(몸을 날린 느낌) — 넘어진 사람은 충돌 캡슐이 꺼져 걸리지 않는다.
		reach = minf(contact + 0.8, reach)
	var speed: float = minf(sqrt(2.0 * KNOCKBACK_DECAY * reach), TACKLE_MAX_SPEED)
	# 넉백이 contact 만큼 가는 데 걸리는 시간: d = v·t − K·t²/2 의 작은 근(도약부터).
	var inside: float = maxf(speed * speed - 2.0 * KNOCKBACK_DECAY * contact, 0.0)
	var hit_at: float = clampf((speed - sqrt(inside)) / KNOCKBACK_DECAY, 0.06, speed / KNOCKBACK_DECAY)
	var slide: float = speed / KNOCKBACK_DECAY
	var victim_id: int = victim.identity.peer_id if victim != null else 0
	game.freeze_player(caster.identity.peer_id, TACKLE_WINDUP + slide + (TACKLE_RECOVER if victim_id != 0 else TACKLE_MISS_RECOVER))
	# 날아가는 중(몸이 아직 허리 높이 — 착지 시각의 75% 전)에 닿으면 허리를 감싸 안고, 그 뒤면 정강이를 쓴다.
	var in_air: bool = hit_at < TackleMotion.land_time(slide) * 0.75
	var hit_height: float = TACKLE_WAIST if in_air else TACKLE_SHIN
	var impact: Vector3 = chest + forward * contact
	if victim != null:
		impact = victim.global_position - forward * 0.25 + Vector3.UP * hit_height
	_send({"kind": "tackle", "duration": slide, "windup": TACKLE_WINDUP, "hit_at": hit_at if victim_id != 0 else -1.0,
		"victim": victim_id, "peer_id": caster.identity.peer_id, "from": chest, "to": impact})
	create_tween().tween_callback(_tackle_launch.bind(caster.identity.peer_id, forward * speed)).set_delay(TACKLE_WINDUP)
	if victim_id != 0:
		_flying[victim_id] = "tackle"
		create_tween().tween_callback(_tackle_hit.bind(victim_id, caster.identity.peer_id, forward, in_air)).set_delay(TACKLE_WINDUP + hit_at)
	return victim_id


## [방장] 웅크리기가 끝났다: 몸을 날린다. 그사이 쓰러졌으면(다른 태클·다트) 그대로 둔다.
func _tackle_launch(caster_id: int, velocity: Vector3) -> void:
	var caster := game.actors.get(caster_id) as PlayerView
	if caster == null or caster.fallen:
		return
	caster.knockback = velocity


## [방장] 태클이 닿았다: 맞은 사람을 태클 방향으로 쓰러뜨린다. 무효(×0)로 지웠으면 아무 일도 없다.
func _tackle_hit(victim_id: int, caster_id: int, forward: Vector3, in_air: bool = true) -> void:
	_flying.erase(victim_id)
	if _cancelled.has(victim_id):
		_cancelled.erase(victim_id)
		return
	var victim := game.actors.get(victim_id) as PlayerView
	var caster := game.actors.get(caster_id) as PlayerView
	if victim == null or victim.fallen or victim.seated or (caster != null and caster.fallen):
		return
	var push: Vector2 = TACKLE_PUSH if in_air else TACKLE_SWEEP
	game.knock_down(victim_id, forward * push.x + Vector3.UP * push.y, TACKLE_WAIST if in_air else TACKLE_SHIN)
	var controller: MatchController = game.controller
	controller.add_feed(controller.feed_entry("card", controller.state.find_player(caster_id), "태클! 쓰러짐", controller.state.find_player(victim_id)))
	controller._publish()


## 카드 던지기: 그냥 던진 다트처럼 눈에서 보는 방향으로 날아가 처음 닿는 곳(벽·바닥·사람)에서 멈춘다.
## 사람이 맞으면 CARD_STUN 초 기절, 가는 길의 병·잔은 깨진다(LoungeWorld.shatter_on_path). 다트·점수와 무관하다.
func _throw_card(caster: PlayerView, charge: float) -> bool:
	if caster.seated:
		return false
	var aim_basis := Basis(Vector3.UP, caster.rotation.y) * Basis(Vector3.RIGHT, caster.pitch)
	var direction: Vector3 = aim_basis * Vector3.FORWARD
	var start: Vector3 = caster.eye_position() + direction * 0.35 + aim_basis * Vector3(0.12, -0.1, 0.0)
	var velocity: Vector3 = direction * lerpf(CARD_SPEED.x, CARD_SPEED.y, charge)
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = [caster.get_rid()]
	var at: Vector3 = start
	var time: float = 0.0
	var victim_id: int = 0
	var step: float = 1.0 / 60.0
	while time < CARD_MAX_TIME:
		var next: Vector3 = at + velocity * step
		velocity.y -= CARD_GRAVITY * step
		time += step
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, next, 1 | 2, exclude))
		if not hit.is_empty():
			at = hit.position
			if hit.collider is PlayerView:
				victim_id = (hit.collider as PlayerView).identity.peer_id
			break
		at = next
		if at.y <= 0.0:
			at.y = 0.0
			break
	var duration: float = maxf(time, 0.08)
	_send({"kind": "card", "from": start, "to": at, "duration": duration, "victim": victim_id, "peer_id": caster.identity.peer_id})
	create_tween().tween_callback(_card_landed.bind(victim_id, start, at, caster.identity.peer_id)).set_delay(duration)
	return true


func _card_landed(victim_id: int, from: Vector3, to: Vector3, owner: int) -> void:
	var controller: MatchController = game.controller
	var broken: int = game.lounge.shatter_on_path(from, to, owner) if game.lounge != null else 0
	var victim: MatchPlayer = controller.state.find_player(victim_id)
	if victim != null:
		game.freeze_player(victim_id, CARD_STUN)
		controller.add_feed(controller.feed_entry("card", controller.state.find_player(owner), "카드 명중! 기절", victim))
	if victim != null or broken > 0:
		controller._publish()


## 모두의 화면에 보이기(방장 화면 포함).
func _send(data: Dictionary) -> void:
	data["match_id"] = game.controller.state.match_id
	play(data)
	if game.session != null:
		game.session.receive_game_event.rpc("card_fx", data)


# ─────────────────────────────── 모든 화면의 겉모습 ───────────────────────────────

## 방장이 보낸 카드 연출 하나를 그린다. kind = "bind"(그물이 펼쳐지며 날아가 다리를 묶는다) · "pull"(갈고리가 밧줄을 끌고 날아가 걸린 사람을 끌어온다) ·
## "card"(빙글 도는 카드) · "release"(무효 판 초기화로 풀림 — 묶인 그물을 걷는다).
func play(data: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var kind: String = str(data.get("kind", ""))
	if kind == "release":
		_clear_bind(game.actors.get(int(data.get("victim", 0))) as PlayerView)
		return
	if kind == "tackle":
		_play_tackle(data)
		return
	var from: Vector3 = data.get("from", Vector3.ZERO)
	var to: Vector3 = data.get("to", Vector3.ZERO)
	var duration: float = maxf(float(data.get("duration", 0.2)), 0.05)
	var thrower := game.actors.get(int(data.get("peer_id", 0))) as PlayerView
	if thrower != null:
		thrower.play_throw()
	var piece: Node3D
	if kind == "bind":
		piece = _flying_net()
	elif kind == "pull":
		piece = _grapple()
	else:
		var shape := MeshInstance3D.new()
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box := BoxMesh.new()
		box.size = Vector3(0.09, 0.004, 0.13)
		shape.mesh = box
		shape.material_override = _glow(CARD_COLOR, 0.6)
		piece = shape
	add_child(piece)
	piece.global_position = from
	if kind == "pull":
		# 갈고리 끝이 날아가는 쪽을 보고, 던진 사람 손에서 갈고리까지 밧줄이 풀려 나간다.
		if from.distance_to(to) > 0.01:
			piece.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.95 else Vector3.RIGHT)
		_ropes.append({"from": thrower, "to": piece, "until": INF})
	if kind == "bind":
		# 접힌 채 손을 떠나 날아가며 펼쳐진다(그물 면은 셰이더가 보는 사람 쪽으로 돌린다).
		piece.scale = Vector3.ONE * NET_FOLDED
	var tween := piece.create_tween()
	tween.tween_property(piece, "global_position", to, duration)
	if kind == "card":
		tween.parallel().tween_property(piece, "rotation:y", TAU * 3.0 * duration / 0.5, duration).as_relative()
	elif kind == "bind":
		tween.parallel().tween_property(piece, "scale", Vector3.ONE, minf(duration, NET_OPEN_SECONDS))
	tween.tween_callback(_arrive.bind(kind, to, int(data.get("victim", 0)), thrower))
	tween.tween_callback(piece.queue_free)
	Sfx.play_at(self, "whoosh", from, -4.0, 1.4 if kind == "card" else 0.8)


## [2026-12-04 요청 ⑦ · 2026-12-12] 태클 겉모습(모든 화면): 태클한 사람이 웅크렸다 몸을 날려 배로 미끄러진다(PlayerView.play_tackle →
## art/characters/tackle_motion.gd). 차고 나갈 때 발밑 먼지와 휙 소리, 배로 떨어질 때 쿵 · 미끄러지는 동안 바닥 먼지,
## 닿는 순간 맞은 자리에서 주황 불꽃·별과 쿵 소리. 쓰러짐 자체는 "player_fall" 이 그린다.
func _play_tackle(data: Dictionary) -> void:
	var tackler := game.actors.get(int(data.get("peer_id", 0))) as PlayerView
	var duration: float = maxf(float(data.get("duration", 0.4)), 0.1)
	var windup: float = float(data.get("windup", 0.0))
	var hit_at: float = float(data.get("hit_at", -1.0))
	var from: Vector3 = data.get("from", Vector3.ZERO)
	if tackler != null:
		tackler.play_tackle(duration, hit_at, windup, hit_at < 0.0)
	# 차고 나가는 순간: 뒷발 먼지 + 휙.
	create_tween().tween_callback(_tackle_kick.bind(from + Vector3.DOWN * 0.85)).set_delay(windup)
	if tackler != null:
		# 배로 떨어지는 순간과 미끄러지는 동안: 몸 아래 바닥 먼지(사람 자리를 그때그때 따라간다).
		var land: float = TackleMotion.land_time(duration)
		create_tween().tween_callback(_tackle_dust.bind(tackler, true)).set_delay(windup + land)
		var at: float = land + 0.15
		while at < duration - 0.1:
			create_tween().tween_callback(_tackle_dust.bind(tackler, false)).set_delay(windup + at)
			at += 0.15
	if hit_at >= 0.0:
		create_tween().tween_callback(_tackle_impact.bind(data.get("to", from) as Vector3)).set_delay(windup + hit_at)


func _tackle_kick(at: Vector3) -> void:
	BurstFx.spawn(self, "cork", at, Vector3.UP)
	Sfx.play_at(self, "whoosh", at + Vector3.UP * 0.8, -2.0, 0.6)


func _tackle_dust(tackler: PlayerView, landing: bool) -> void:
	if not is_instance_valid(tackler) or tackler.fallen:
		return
	var at: Vector3 = tackler.global_position + Vector3.UP * 0.05
	BurstFx.spawn(self, "cork", at, Vector3.UP * (0.6 if landing else 0.25))
	if landing:
		Sfx.play_at(self, "thunk", at, -6.0, 0.5)


func _tackle_impact(at: Vector3) -> void:
	BurstFx.spawn(self, "sparks", at, Vector3.UP, TACKLE_COLOR)
	# 기절 별이 튄다(맞은 사람이 쓰러지는 래그돌은 "player_fall" 이 그린다).
	BurstFx.spawn(self, "stars", at + Vector3.UP * 0.3, Vector3.UP)
	Sfx.play_at(self, "thunk", at, 0.0, 0.62)


func _arrive(kind: String, at: Vector3, victim_id: int, thrower: PlayerView = null) -> void:
	var tint: Color = NET_ROPE if kind == "bind" else (PULL_COLOR if kind == "pull" else CARD_COLOR)
	BurstFx.spawn(self, "sparks", at, Vector3.UP, tint)
	Sfx.play_at(self, "pop" if victim_id != 0 else "bounce", at, -3.0, 0.8 if kind == "bind" else 1.1)
	var victim := game.actors.get(victim_id) as PlayerView
	if victim != null and kind == "bind":
		_bind_legs(victim)
	if kind == "pull":
		_hook_landed(thrower, victim)


# ── 속박 그물(2026-11-29 사용자 요청 "구슬 대신 그물망이 날아가 다리를 묶게") ──
## 날아가는 그물: 한 변(m) · 접힌 크기 비율(던지는 순간) · 다 펼쳐지는 시간(초) · 그물 칸 수.
const NET_SIZE: float = 0.75
const NET_FOLDED: float = 0.3
const NET_OPEN_SECONDS: float = 0.25
const NET_CELLS: float = 7.0
## 다리를 감싼 그물: 반지름·높이(m, 몸 크기에 곱한다)와 줄 색(밧줄 베이지 + 속박 보라 빛).
const LEG_NET_RADIUS: float = 0.2
const LEG_NET_HEIGHT: float = 0.5
const NET_ROPE := Color("d8c3a0")
const NET_NODE := "BindNet"
const NET_SHADER := """
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
uniform vec4 rope : source_color = vec4(0.85, 0.76, 0.63, 1.0);
uniform vec4 glow : source_color = vec4(0.7, 0.42, 1.0, 1.0);
uniform vec2 cells = vec2(7.0, 7.0);
// 날아가는 그물은 보는 사람 쪽으로 돌아선다(옆에서 봐도 펼친 그물로 보인다). 네 귀퉁이에 추가 달린다.
uniform bool flying = false;
void vertex() {
	if (flying) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	}
}
void fragment() {
	// 대각선 두 방향 줄 = 그물코. 줄 위만 남기고 나머지는 비운다(알파 가위).
	vec2 diagonal = vec2(UV.x + UV.y, UV.x - UV.y) * cells;
	vec2 lines = abs(fract(diagonal) - 0.5);
	float rope_line = 1.0 - smoothstep(0.06, 0.11, min(0.5 - lines.x, 0.5 - lines.y));
	float weight = 0.0;
	if (flying) {
		vec2 corner = abs(UV - 0.5);
		weight = 1.0 - smoothstep(0.05, 0.07, length(corner - vec2(0.43)));
		// 가장자리 테두리 줄
		rope_line = max(rope_line, 1.0 - smoothstep(0.012, 0.02, 0.5 - max(corner.x, corner.y)));
	}
	ALBEDO = mix(rope.rgb, glow.rgb, weight);
	EMISSION = glow.rgb * (0.35 + weight * 2.0);
	ROUGHNESS = 0.9;
	ALPHA = max(rope_line, weight);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
"""
static var _net_material: ShaderMaterial


static func net_material(cells: Vector2) -> ShaderMaterial:
	if _net_material == null:
		var shader := Shader.new()
		shader.code = NET_SHADER
		_net_material = ShaderMaterial.new()
		_net_material.shader = shader
		_net_material.set_shader_parameter("rope", NET_ROPE)
		_net_material.set_shader_parameter("glow", BIND_COLOR)
	var material := _net_material.duplicate() as ShaderMaterial
	material.set_shader_parameter("cells", cells)
	return material


## 펼친 그물 한 장(네 귀퉁이 추는 그물 셰이더가 그린다). 보는 사람 쪽으로 돌아서서 어느 쪽에서 봐도 펼친 그물이다.
func _flying_net() -> Node3D:
	var net := Node3D.new()
	net.name = "FlyingNet"
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * NET_SIZE
	sheet.mesh = quad
	var material := net_material(Vector2.ONE * NET_CELLS)
	material.set_shader_parameter("flying", true)
	sheet.material_override = material
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	net.add_child(sheet)
	return net


## 맞은 사람 정강이를 그물이 감싸고 발목·무릎에 밧줄 고리가 조인다(BIND_SECONDS 동안, 끝에 풀려 사라진다).
func _bind_legs(victim: PlayerView) -> void:
	_clear_bind(victim)
	var holder := Node3D.new()
	holder.name = NET_NODE
	victim.add_child(holder)
	var size: float = victim.body_scale
	var wrap := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = LEG_NET_RADIUS * size
	tube.bottom_radius = LEG_NET_RADIUS * 0.85 * size
	tube.height = LEG_NET_HEIGHT * size
	tube.cap_top = false
	tube.cap_bottom = false
	wrap.mesh = tube
	wrap.material_override = net_material(Vector2(10.0, 4.0))
	wrap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wrap.position = Vector3.UP * (0.06 + LEG_NET_HEIGHT * 0.5) * size
	holder.add_child(wrap)
	for height: float in [0.1, 0.48]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = (LEG_NET_RADIUS * 0.92 - 0.018) * size
		torus.outer_radius = (LEG_NET_RADIUS * 0.92 + 0.018) * size
		ring.mesh = torus
		ring.material_override = _glow(NET_ROPE, 0.4)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position = Vector3.UP * height * size
		holder.add_child(ring)
	# 감기는 순간 크게 → 다리에 조여 든다. 끝나면 풀려 작아지며 사라진다.
	holder.scale = Vector3(1.8, 1.0, 1.8)
	var tween := holder.create_tween()
	tween.tween_property(holder, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(maxf(BIND_SECONDS - 0.43, 0.0))
	tween.tween_property(holder, "scale", Vector3(1.4, 0.2, 1.4), 0.25)
	tween.tween_callback(holder.queue_free)


## 무효로 풀렸거나 새로 묶이기 전에 다리의 그물을 걷는다(끌어당기는 밧줄도 끊는다).
func _clear_bind(victim: PlayerView) -> void:
	if victim == null: return
	for rope: Dictionary in _ropes:
		if rope.to == victim: rope.until = 0.0
	var old := victim.get_node_or_null(NET_NODE)
	if old != null:
		victim.remove_child(old)
		old.queue_free()


# ── 끌어당기기 갈고리 밧줄(2026-11-29 사용자 결정 "갈고리 밧줄로") ──
## 밧줄 굵기(반지름, m) · 손 높이(키 배율에 곱한다) · 걸린 사람 가슴 높이 · 빗나갔을 때 밧줄이 남는 시간(초) · 끌려온 뒤 밧줄이 남는 시간(초).
const ROPE_RADIUS: float = 0.012
const HAND_HEIGHT: float = 1.25
const CHEST_HEIGHT: float = 1.15
const ROPE_MISS_SECONDS: float = 0.25
const ROPE_AFTER_PULL: float = 0.2
const ROPE_COLOR := Color("c9a36b")
## 이어진 밧줄들: {from: 던진 사람(PlayerView), to: 갈고리 노드 또는 걸린 사람, until: 걷는 시각, mesh: 밧줄}. _process 가 매 프레임 두 점 사이로 늘인다.
var _ropes: Array[Dictionary] = []


## 세 갈래 갈고리(쇠 자루 + 주황 빛 갈퀴 셋). -Z 가 날아가는 쪽이다.
func _grapple() -> Node3D:
	var hook := Node3D.new()
	hook.name = "GrappleHook"
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("9aa3a8")
	metal.metallic = 0.8
	metal.roughness = 0.35
	var shaft := MeshInstance3D.new()
	var rod := CylinderMesh.new()
	rod.top_radius = 0.018
	rod.bottom_radius = 0.018
	rod.height = 0.22
	shaft.mesh = rod
	shaft.material_override = metal
	shaft.rotation.x = PI / 2
	hook.add_child(shaft)
	for index in range(3):
		var prong := MeshInstance3D.new()
		var claw := CylinderMesh.new()
		claw.top_radius = 0.006
		claw.bottom_radius = 0.014
		claw.height = 0.12
		prong.mesh = claw
		prong.material_override = _glow(PULL_COLOR, 1.8)
		var around := Basis(Vector3.BACK, index * TAU / 3.0)
		# 자루 앞끝에서 바깥·뒤쪽으로 휜 갈퀴(위로 뻗은 원기둥을 눕혀서 밖으로 기울인다).
		prong.transform = Transform3D(around * Basis(Vector3.RIGHT, -PI / 2 - 0.9), around * Vector3(0, 0.04, -0.1))
		hook.add_child(prong)
	return hook


## 갈고리가 닿았다: 걸린 사람이 있으면 밧줄이 그 사람 가슴에 이어진 채 끌려오는 동안 남고, 빗나가면 잠깐 뒤 걷힌다.
func _hook_landed(thrower: PlayerView, victim: PlayerView) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	for rope: Dictionary in _ropes:
		if rope.from == thrower and rope.to is Node3D and (rope.to as Node3D).name == "GrappleHook":
			rope.until = now + ROPE_MISS_SECONDS
	if thrower == null or victim == null or victim.seated:
		return
	# 방장 CardWorld._land 와 같은 식으로 끌려오는 시간을 잰다(넉백이 초당 KNOCKBACK_DECAY 씩 줄어든다).
	var distance: float = maxf(Vector2(thrower.global_position.x - victim.global_position.x, thrower.global_position.z - victim.global_position.z).length() - PULL_GAP, 0.0)
	var speed: float = minf(sqrt(2.0 * KNOCKBACK_DECAY * distance), PULL_MAX_SPEED)
	_ropes.append({"from": thrower, "to": victim, "until": now + speed / KNOCKBACK_DECAY + ROPE_AFTER_PULL})


## 밧줄 끝 두 점(던진 사람 손 · 갈고리 또는 걸린 사람 가슴). 어느 한쪽이 사라졌으면 빈 배열.
func _rope_ends(rope: Dictionary) -> Array[Vector3]:
	var from = rope.from
	var to = rope.to
	if not is_instance_valid(from) or not is_instance_valid(to):
		return []
	var thrower := from as PlayerView
	var start: Vector3 = thrower.global_position + Vector3.UP * HAND_HEIGHT * thrower.body_scale
	var end: Vector3 = (to as Node3D).global_position
	if to is PlayerView:
		end += Vector3.UP * CHEST_HEIGHT * (to as PlayerView).body_scale
	return [start, end]


func _process(_delta: float) -> void:
	if _ropes.is_empty():
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	for index in range(_ropes.size() - 1, -1, -1):
		var rope: Dictionary = _ropes[index]
		var ends: Array[Vector3] = _rope_ends(rope)
		if ends.is_empty() or now >= float(rope.until):
			if rope.has("mesh") and is_instance_valid(rope.mesh):
				(rope.mesh as Node).queue_free()
			_ropes.remove_at(index)
			continue
		if not rope.has("mesh"):
			var line := MeshInstance3D.new()
			var tube := CylinderMesh.new()
			tube.top_radius = ROPE_RADIUS
			tube.bottom_radius = ROPE_RADIUS
			tube.height = 1.0
			tube.radial_segments = 6
			line.mesh = tube
			line.material_override = _glow(ROPE_COLOR, 0.25)
			line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(line)
			rope["mesh"] = line
		var mesh := rope.mesh as MeshInstance3D
		var span: Vector3 = ends[1] - ends[0]
		var length: float = span.length()
		if length < 0.001:
			mesh.visible = false
			continue
		mesh.visible = true
		# 원기둥(세로 Y) 을 두 점 사이로 눕히고 길이만큼 늘인다.
		var up: Vector3 = span / length
		var side: Vector3 = up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
		var basis := Basis(side, up * length, side.cross(up))
		mesh.global_transform = Transform3D(basis, ends[0] + span * 0.5)


static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material
