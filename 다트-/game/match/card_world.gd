extends Node3D
## [카드가 사람·물건에 닿는 일] 속박·끌어당기기·카드 던지기·태클(2026-12-04)의 방장 판정과 모든 화면의 겉모습(2026-11-21 새 카드).
##
## GameView 가 자식으로 하나 붙인다(configure). 다른 작업자가 찾기 쉽게 이 카드들은 이 파일 하나에만 있다.
## - host_action(): 방장만. MatchController.card_world 로 불린다 — 조준선에 걸린 사람 찾기·기절·끌어당기기·카드 비행.
## - play(): 모든 화면. 방장이 "card_fx" 게임 이벤트로 보낸 값을 그대로 그린다(판정 근거 아님).
## 겉모습은 코드로 만든 작은 도형(구슬·고리·카드 한 장)과 발광 재질뿐이다 — 손으로 만든 애니메이션·그림 파일이 없어
## 용량이 늘지 않고, 수치(빠르기·색·시간)는 아래 상수만 고치면 된다.

const Sfx = preload("res://art/audio/sfx.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const BurstFx = preload("res://art/fx/burst_fx.gd")
const TackleMotion = preload("res://art/characters/tackle_motion.gd")
const CardMotion = preload("res://art/characters/card_motion.gd")
const CardGear = preload("res://art/characters/card_gear.gd")
const CardFlight = preload("res://game/match/card_flight.gd")
const CardCast = preload("res://game/match/cast/card_cast.gd")
const CastFlight = preload("res://game/match/cast/cast_flight.gd")
const CastProps = preload("res://game/match/cast/cast_props.gd")
const Spell = preload("res://game/match/cast/spell.gd")
const ShuffleShow = preload("res://game/match/shuffle_show.gd")
const CardCatalog = preload("res://game/card_round/rules/card_catalog.gd")
const FloorMines = preload("res://game/match/floor_mines.gd")
## 몸에 닿아야 하는 카드(속박·끌어당기기·카드 던지기)가 닿는 거리(m).
const AIM_RANGE: float = 15.0
## 겨누는 높이 = 가슴(발밑에서 m, 키 배율에 곱한다).
const CHEST_HEIGHT: float = 1.15
## 속박 밧줄·낚싯줄 찌가 날아가는 빠르기(m/s).
const ORB_SPEED: float = 16.0
## 속박: 못 움직이는 시간(초). 끌어당기기: 끌려온 뒤 잠깐 멈추는 시간(초).
const BIND_SECONDS: float = 2.5
const PULL_STUN: float = 0.8
## 끌려온 사람이 멈추는 자리(카드 쓴 사람 앞, m)와 최고 빠르기(m/s). 넉백은 초당 KNOCKBACK_DECAY 씩 줄어든다(PlayerView.simulate).
const PULL_GAP: float = 1.0
const PULL_MAX_SPEED: float = 12.0
const KNOCKBACK_DECAY: float = 9.0
## 카드 던지기: 빠르기(m/s)와 맞은 사람이 밀려나는 처음 빠르기(m/s — 초당 KNOCKBACK_DECAY 씩 줄어 0.5m 쯤 밀린다, 2026-12-19 기절 → 넉백).
const CARD_SPEED: float = 20.0
const CARD_PUSH: float = 3.2
## 다이너마이트가 터졌을 때 뒤로 밀리는 빠르기(m/s) · 얼굴이 그을려 있는 시간(초).
const BLAST_KNOCK: float = 3.0
const SOOT_SECONDS: float = 3.4
## 카드를 쓴 뒤 당한 사람이 움찔할 때까지(초) = 물건이 날아가 부딪히는 때.
const VICTIM_DELAY: float = CardMotion.ARRIVE_SECONDS
## 손짓 → 카드를 들어 보이는 방식(card_cast.gd): 손 위에서 · 머리 옆 허공에서.
## 표에 없는 손짓(무효 · 손패 섞기 · 소매치기 · 낚싯대 …)은 자기 연출만 한다.
const CAST_HAND: Dictionary = {"cast": "throw", "absorb": "self", "twirl": "show", "hex": "spell", "hex_self": "spell"}
const CAST_SIDE: Array[String] = ["grab", "toast", "skip", "snatch", "plant"]
## [2026-12-04 요청 ⑦ 태클] 몸을 날리는 거리(m) — 다른 카드보다 짧다(몸으로 부딪히니까).
const TACKLE_RANGE: float = 4.5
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
## 태클한 사람이 다시 움직이기까지 더 쉬는 시간(초, 팔로 밀고 일어남).
const TACKLE_RECOVER: float = 0.40
const TACKLE_COLOR := Color("ff7a4d")
const PULL_COLOR := Color("ffb347")

var game: GameView
## 바닥 지뢰(심을 자리 · 밟기 · 그림).
var mines: Node3D
## [방장] 날아가는 중인 속박·끌어당기기 구슬(맞을 사람 peer ID → 종류). 닿으면 지운다.
var _flying: Dictionary = {}
## [방장] 무효로 지운 구슬(맞을 사람 peer ID → 종류). 닿아도 효과를 걸지 않는다.
var _cancelled: Dictionary = {}
## [방장] 속박·끌려감이 걸린 사람(peer ID → 풀리는 방장 시각). 무효(×0)가 지금 걸린 것만 푼다.
var _landed: Dictionary = {}
## 마지막으로 소리 낸 강제 발사 숫자(0 = 없음).
var _count_shown: int = 0


func setup(owner: GameView) -> void:
	game = owner
	mines = FloorMines.new()
	mines.name = "FloorMines"
	mines.setup(owner, _send)
	add_child(mines)


# ─────────────────────────────── 방장 판정 ───────────────────────────────

## [방장] MatchController.card_world 가 부른다. "bind"/"pull" → 맞은 사람 peer ID(0 = 빗나감), "card_throw" → 던졌으면 true,
## "can_hit" → 이 카드가 그 사람에게 닿는가(닿지 않으면 MatchCards 가 카드를 쓰지 않는다), "blast" → 강제 발사 다이너마이트가 손에서 터짐,
## "can_plant" · "mine" → 지뢰를 심을 자리가 있나 · 심기(floor_mines.gd),
## "holding" → 지금 날아가거나 걸려 있는 속박·끌어당기기가 있나, "release_all" → 무효로 모두 풀기(release_all).
func host_action(action: String, data: Dictionary) -> Variant:
	if action == "holding":
		return holding()
	if action == "release_all":
		release_all()
		return true
	var caster := game.actors.get(int(data.get("peer_id", 0))) as PlayerView
	if action == "blast":
		return _blast(caster)
	if action == "can_plant":
		return caster != null and not caster.fallen and mines.spot_of(caster).is_finite()
	if action == "mine":
		return caster != null and mines.plant(caster)
	var victim := game.actors.get(int(data.get("target", 0))) as PlayerView
	if action == "can_hit":
		return can_hit(caster, victim, str(data.get("kind", "")))
	if caster == null or caster.fallen or victim == null:
		return false if action == "card_throw" else 0
	match action:
		"bind", "pull":
			return _aim_card(action, caster, victim)
		"tackle":
			return _tackle(caster, victim)
		"card_throw":
			return _throw_card(caster, victim)
	return null


## 몸에 닿아야 하는 카드가 caster 에게서 victim 까지 닿는가: 거리(태클은 짧다) 안이고 사이에 벽이 없다.
## 화면(LoungeHud — 빛나는 사람 고르기)과 방장이 같은 함수를 쓴다.
func can_hit(caster: PlayerView, victim: PlayerView, kind: String) -> bool:
	if caster == null or victim == null or caster == victim or caster.fallen or victim.fallen or not victim.visible:
		return false
	var chest: Vector3 = victim.global_position + Vector3.UP * CHEST_HEIGHT * victim.body_scale
	var from: Vector3 = caster.eye_position()
	var reach: float = AIM_RANGE
	if kind == "tackle":
		# 태클은 앉아 있어도 먼저 일어나 선 자리에서 몸을 날린다.
		reach = TACKLE_RANGE
		from = (TableView.standing_spot(caster.identity.seat) if caster.seated else caster.global_position) + Vector3.UP * 0.9 * caster.body_scale
	if Vector2(chest.x - from.x, chest.z - from.z).length() > reach:
		return false
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, chest, 1)).is_empty()


## [방장] 강제 발사 타이머: 손에서 터져 뒤로 밀려난다(0점 처리는 MatchController._blow_dart).
func _blast(holder: PlayerView) -> bool:
	if holder == null or holder.fallen:
		return false
	if not holder.seated:
		holder.knockback = Basis(Vector3.UP, holder.rotation.y) * Vector3.BACK * BLAST_KNOCK
	_send({"kind": "blast", "peer_id": holder.identity.peer_id})
	return true


## [방장] 앉은 사람을 자리 옆에 일으켜 세운다(밀리고 끌리고 넘어지려면 서 있어야 한다).
func _stand(actor: PlayerView) -> void:
	if not actor.seated:
		return
	actor.seated = false
	actor.position = TableView.standing_spot(actor.identity.seat)
	actor.update_posture()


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


## 속박·끌어당기기: 겨눈 사람에게 구슬을 날리고 닿는 순간(비행 시간 뒤) 효과를 건다. 맞은 사람 peer ID.
func _aim_card(kind: String, caster: PlayerView, victim: PlayerView) -> int:
	var eye: Vector3 = caster.eye_position()
	var end: Vector3 = victim.global_position + Vector3.UP * 1.1 * victim.body_scale
	var start: Vector3 = eye + (end - eye).normalized() * 0.4 + Vector3.DOWN * 0.15
	var travel: float = maxf(start.distance_to(end) / ORB_SPEED, 0.05)
	# 낚싯대는 뒤로 젖혔다 휘두르는 시간만큼 늦게 찌가 떠난다.
	var windup: float = CardMotion.FISH_CAST if kind == "pull" else 0.0
	var victim_id: int = victim.identity.peer_id
	_flying[victim_id] = kind
	_send({"kind": kind, "from": start, "to": end, "duration": travel, "windup": windup, "victim": victim_id, "peer_id": caster.identity.peer_id})
	# 노드 트윈은 경기 화면이 지워지면 같이 사라진다(create_timer 는 지워진 뒤에도 불려 오류가 난다 — 11-17 기록).
	create_tween().tween_callback(_land.bind(kind, victim_id, caster.identity.peer_id)).set_delay(windup + travel)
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
	if caster == null:
		return
	_stand(victim)
	var toward: Vector3 = caster.global_position - victim.global_position
	toward.y = 0.0
	var distance: float = maxf(toward.length() - PULL_GAP, 0.0)
	# 넉백이 초당 KNOCKBACK_DECAY 씩 줄면 v²/(2·감속) 만큼 간다 → 그만큼 가도록 처음 빠르기를 정한다.
	var speed: float = minf(sqrt(2.0 * KNOCKBACK_DECAY * distance), PULL_MAX_SPEED)
	victim.knockback = toward.normalized() * speed
	_landed[victim_id] = game.controller._now() + speed / KNOCKBACK_DECAY + PULL_STUN
	game.freeze_player(victim_id, speed / KNOCKBACK_DECAY + PULL_STUN)


## [2026-12-04 요청 ⑦ 태클 · 2026-12-12 다이빙 태클] 겨눈 사람 쪽(수평)으로 몸을 날린다. TACKLE_WINDUP 만큼 웅크렸다가 출발하고,
## 겨눈 사람에게 닿는 순간 그 사람을 쓰러뜨린다(GameView.knock_down — 래그돌 + 기절, 모든 화면).
## 몸이 나가는 것은 넉백(초당 KNOCKBACK_DECAY 감속)이라 방장 시뮬레이션 그대로 모든 화면에 자리로 간다 — 엎드려 미끄러지는 모양과 맞는다.
## "닿는 순간"은 엎드린 머리 앞끝이 상대 몸 앞에 닿을 때다(TackleMotion.BODY_AHEAD — 예전엔 캡슐끼리 재서 몸을 뚫은 뒤에 맞았다).
## 그동안 태클한 사람은 조작이 막힌다(freeze_player).
## 앉아 있으면 먼저 일어나 선 자리에서 몸을 날린다. 맞은 사람 peer ID.
func _tackle(caster: PlayerView, victim: PlayerView) -> int:
	_stand(caster)
	_stand(victim)
	var forward: Vector3 = victim.global_position - caster.global_position
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.01 else Basis(Vector3.UP, caster.rotation.y) * Vector3.FORWARD
	var chest: Vector3 = caster.global_position + Vector3.UP * 0.9 * caster.body_scale
	# 가는 길의 벽(바닥 층 1)까지만 몸을 날린다 — 엎드린 손끝이 벽에 닿기 전에 멈춘다.
	var reach: float = TACKLE_RANGE
	var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(chest, chest + forward * TACKLE_RANGE, 1))
	if not wall.is_empty():
		reach = maxf(chest.distance_to(wall.position) - TackleMotion.HANDS_AHEAD * caster.body_scale, 0.3)
	var to_victim: Vector3 = victim.global_position - caster.global_position
	to_victim.y = 0.0
	var contact: float = maxf(to_victim.length() - TackleMotion.BODY_AHEAD * caster.body_scale - 0.25, 0.15)
	# 그 사람 자리까지 조금 더 미끄러진다(몸을 날린 느낌) — 넘어진 사람은 충돌 캡슐이 꺼져 걸리지 않는다.
	reach = minf(contact + 0.8, reach)
	var speed: float = minf(sqrt(2.0 * KNOCKBACK_DECAY * reach), TACKLE_MAX_SPEED)
	# 넉백이 contact 만큼 가는 데 걸리는 시간: d = v·t − K·t²/2 의 작은 근(도약부터).
	var inside: float = maxf(speed * speed - 2.0 * KNOCKBACK_DECAY * contact, 0.0)
	var hit_at: float = clampf((speed - sqrt(inside)) / KNOCKBACK_DECAY, 0.06, speed / KNOCKBACK_DECAY)
	var slide: float = speed / KNOCKBACK_DECAY
	var victim_id: int = victim.identity.peer_id
	game.freeze_player(caster.identity.peer_id, TACKLE_WINDUP + slide + TACKLE_RECOVER)
	# 날아가는 중(몸이 아직 허리 높이 — 착지 시각의 75% 전)에 닿으면 허리를 감싸 안고, 그 뒤면 정강이를 쓴다.
	var in_air: bool = hit_at < TackleMotion.land_time(slide) * 0.75
	var hit_height: float = TACKLE_WAIST if in_air else TACKLE_SHIN
	var impact: Vector3 = victim.global_position - forward * 0.25 + Vector3.UP * hit_height
	_send({"kind": "tackle", "duration": slide, "windup": TACKLE_WINDUP, "hit_at": hit_at,
		"victim": victim_id, "peer_id": caster.identity.peer_id, "from": chest, "to": impact})
	create_tween().tween_callback(_tackle_launch.bind(caster.identity.peer_id, forward * speed)).set_delay(TACKLE_WINDUP)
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


## 카드 던지기(2026-12-19): 겨눈 사람 가슴으로 곧장 날아가 처음 닿는 곳(끼어든 사람 · 벽)에서 멈춘다.
## 맞은 사람은 CARD_PUSH 로 살짝 밀려나고, 가는 길의 병·잔은 깨진다(LoungeWorld.shatter_on_path). 다트·점수와 무관하다.
func _throw_card(caster: PlayerView, victim: PlayerView) -> bool:
	var eye: Vector3 = caster.eye_position()
	var at: Vector3 = victim.global_position + Vector3.UP * CHEST_HEIGHT * victim.body_scale
	var start: Vector3 = eye + (at - eye).normalized() * 0.35 + Vector3.DOWN * 0.1
	var exclude: Array[RID] = [caster.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start, at, 1 | 2, exclude))
	var victim_id: int = victim.identity.peer_id
	if not hit.is_empty():
		at = hit.position
		victim_id = (hit.collider as PlayerView).identity.peer_id if hit.collider is PlayerView else 0
	var duration: float = maxf(start.distance_to(at) / CARD_SPEED, 0.08)
	_send({"kind": "card", "from": start, "to": at, "duration": duration, "victim": victim_id, "peer_id": caster.identity.peer_id})
	create_tween().tween_callback(_card_landed.bind(victim_id, start, at, caster.identity.peer_id)).set_delay(duration)
	return true


func _card_landed(victim_id: int, from: Vector3, to: Vector3, owner: int) -> void:
	var controller: MatchController = game.controller
	var broken: int = game.lounge.shatter_on_path(from, to, owner) if game.lounge != null else 0
	var actor := game.actors.get(victim_id) as PlayerView
	if actor != null and not actor.fallen:
		_stand(actor)
		actor.knockback = _card_push(from, to)
		controller.add_feed(controller.feed_entry("card", controller.state.find_player(owner), "카드 명중!", controller.state.find_player(victim_id)))
	if actor != null or broken > 0:
		controller._publish()


## 날아온 카드가 미는 방향과 세기(수평).
static func _card_push(from: Vector3, to: Vector3) -> Vector3:
	return Vector3(to.x - from.x, 0.0, to.z - from.z).normalized() * CARD_PUSH


## 모두의 화면에 보이기(방장 화면 포함).
func _send(data: Dictionary) -> void:
	data["match_id"] = game.controller.state.match_id
	play(data)
	if game.session != null:
		game.session.receive_game_event.rpc("card_fx", data)


# ─────────────────────────────── 모든 화면의 겉모습 ───────────────────────────────

## [2026-12-19 사용자 "카드 효과를 캐릭터에도"] 누가 카드를 썼다(MatchController.card_played). 쓴 사람은 바로 손짓을 하고,
## 당한 사람은 물건이 날아와 부딪히는 때(VICTIM_DELAY)에 맞춰 움찔한다. 손짓 표 = card_motion.gd CASTER · VICTIM.
func show_use(data: Dictionary) -> void:
	var type: int = int(data.get("type", -1))
	if DisplayServer.get_name() == "headless" or type < 0 or type >= CardCatalog.count():
		return
	var card = CardCatalog.card(type)
	var id: String = str(card.id)
	var caster: int = int(data.get("caster", 0))
	var target: int = int(data.get("target", 0))
	var user := game.actors.get(caster) as PlayerView
	var gesture: String = CardMotion.caster_gesture(id, target == caster)
	var aimed := game.actors.get(target) as PlayerView if target != caster else null
	if user != null:
		user.play_card_gesture(gesture, "", aimed)
		_show_cast(user, caster, type, gesture)
	var spell: bool = CardMotion.SPELLS.has(id)
	if user != null and spell:
		var me: int = game.controller.local_peer_id
		var whom: PlayerView = aimed if aimed != null else user
		# 남끼리 주고받는 주문이나 내 차례에 내가 거는 주문은 과녁을 덜 가리게 작게.
		Spell.cast(self, user, whom, game.camera if caster == me else null, target == me, _throwing() and (target != me or caster == me))
	if target == game.controller.local_peer_id and target != caster:
		create_tween().tween_callback(func() -> void: Sfx.play(self, "card_hit", -5.0, 1.0, Preferences.BUS_GAME)).set_delay(CardMotion.HEX_HIT if spell else VICTIM_DELAY)
	match gesture:
		"praise":
			# 무효: 모두에게 같은 크기로 울린다.
			Sfx.play(self, "nullify", -2.0, 1.0, Preferences.BUS_GAME)
		"absorb":
			if user != null: create_tween().tween_callback(_absorb_burst.bind(user)).set_delay(CardMotion.ABSORB_HIT)
		"conjure":
			_shuffle_hands(user)
		"snatch":
			_sound_at(user, "whoosh", 0.26, 1.0, 0.75)
			_sound_at(aimed, "riffle", CardMotion.SNATCH_OUT, -2.0, 1.2)
			_sound_at(user, "whoosh", CardMotion.SNATCH_BACK, 1.0, 1.5)
			_sound_at(user, "deal", CardMotion.SNATCH_BACK + 0.18, 2.0, 1.0)
		"sneak":
			_sound_at(user, "whoosh", CardMotion.SNEAK_SWIPE - 0.03, -6.0, 1.7)
			if user != null and aimed != null: create_tween().tween_callback(_lift_card.bind(target, caster)).set_delay(CardMotion.SNEAK_SWIPE + 0.04)
	# 몸에 닿는 카드(속박 · 끌어당기기 · 태클 · 카드 던지기)는 자기 연출이 따로 있다(play).
	if bool(card.get("aim", false)):
		return
	var victims: Array = []
	if target != 0 and (target != caster or spell):
		victims = [target]
	elif target == 0 and CardMotion.HITS_EVERYONE.has(id):
		victims = game.actors.keys().filter(func(peer: int) -> bool: return peer != caster)
	if victims.is_empty():
		return
	if user != null and gesture == "cast":
		create_tween().tween_callback(_toss_cards.bind(caster, victims, type)).set_delay(CardCast.GO_AT)
	# 노드 트윈으로 기다린다: 방을 나가며 이 노드가 없어져도 오류 없이 같이 사라진다.
	create_tween().tween_callback(_show_victims.bind(victims, id)).set_delay(CardMotion.victim_wait(id, VICTIM_DELAY))
	if CardMotion.LATE_SIGN.has(id):
		var late: Array = CardMotion.LATE_SIGN[id]
		for peer: int in victims:
			create_tween().tween_callback(_late_sign.bind(peer, str(late[0]))).set_delay(float(late[1]))
	if id == "skip_turn":
		for peer: int in victims:
			_sound_at(game.actors.get(peer) as PlayerView, "bounce", CardMotion.victim_wait(id, VICTIM_DELAY) + CardMotion.BOING_UP, 4.0, 0.55)
			_sound_at(game.actors.get(peer) as PlayerView, "thunk", CardMotion.victim_wait(id, VICTIM_DELAY) + CardMotion.BOING_DOWN, 0.0, 0.7)


func _late_sign(peer: int, sign_name: String) -> void:
	var victim := game.actors.get(peer) as PlayerView
	if victim != null: victim.show_card_sign(sign_name)


## 손짓의 한 순간에 맞춘 소리(그 사람 자리에서 난다).
func _sound_at(who: PlayerView, kind: String, wait: float, volume: float, pitch: float) -> void:
	if who == null:
		return
	# 기다리는 사이에 방을 나갈 수 있어 사람 대신 번호를 기억한다.
	var peer: int = who.identity.peer_id
	create_tween().tween_callback(func() -> void:
		var there := game.actors.get(peer) as PlayerView
		if there != null: Sfx.play_at(self, kind, there.global_position + Vector3.UP, volume, pitch)).set_delay(wait)


## 소매치기: 상대 주머니에서 카드가 쏙 빠져나와 쓴 사람 손으로 날아간다.
func _lift_card(victim_id: int, thief_id: int) -> void:
	var victim := game.actors.get(victim_id) as PlayerView
	var thief := game.actors.get(thief_id) as PlayerView
	if victim != null and thief != null and victim.visible and not thief.fallen:
		CardFlight.lift(self, victim, thief, CardMotion.SNEAK_CATCH - CardMotion.SNEAK_SWIPE - 0.04)


func _show_victims(victims: Array, id: String) -> void:
	for peer: int in victims:
		var victim := game.actors.get(peer) as PlayerView
		if victim != null:
			victim.play_card_gesture(CardMotion.victim_gesture(id), CardMotion.victim_sign(id))


## 지금 카드를 들어 보이는 사람(peer ID) → CardCast.
var _casts: Dictionary = {}
## 내가 방금 쓴 카드(종류 → 들어 보이는 방식). 손패에서 그 카드가 빠질 때(game.gd) take_mine 이 가져간다.
var _mine_casts: Dictionary = {}


## 지금 내가 다트를 던질 차례인가 — 남끼리 주고받는 연출을 작게 줄인다.
func _throwing() -> bool:
	var active: MatchPlayer = game.controller.state.active_player()
	return active != null and active.peer_id == game.controller.local_peer_id


func _show_cast(user: PlayerView, caster: int, type: int, gesture: String) -> void:
	var how: String = CAST_HAND.get(gesture, "show" if CAST_SIDE.has(gesture) else "")
	if how.is_empty():
		return
	if caster == game.controller.local_peer_id:
		_mine_casts[type] = how
		return
	# 랜덤 카드는 뽑힌 카드가 바로 이어서 온다 → 뒤에 온 것만 든다.
	if is_instance_valid(_casts.get(caster)): _casts[caster].queue_free()
	_casts[caster] = CardCast.start(self, user, type, how, CAST_HAND.has(gesture), _throwing())


## 내 손패에서 빠진 카드를 받아 화면 앞에서 터뜨린다. 연출이 없는 카드면 false(손패가 알아서 치운다).
func take_mine(camera: Camera3D, card: Node3D) -> bool:
	var how: String = _mine_casts.get(card.type, "")
	_mine_casts.clear()
	if how.is_empty() or camera == null:
		return false
	_casts[game.controller.local_peer_id] = CardCast.start_mine(camera, card, how)
	return true


## 남에게 쓴 카드: 쓴 사람 손에서 당한 사람 가슴으로 날아간다.
func _toss_cards(caster: int, victims: Array, type: int) -> void:
	var user := game.actors.get(caster) as PlayerView
	if user == null:
		return
	var me: int = game.controller.local_peer_id
	var from: Vector3 = user.lead_hand_at()
	if is_instance_valid(_casts.get(caster)):
		from = _casts[caster].card_at()
		_casts[caster].let_go()
	for peer: int in victims:
		var victim := game.actors.get(peer) as PlayerView
		if victim != null and victim.visible:
			# 내 화면에서는 눈앞에서 바로 돌면 물건이 화면을 덮는다 → 한 걸음 앞에서 날아가기 시작한다.
			var start: Vector3 = from.lerp(CardFlight.chest(victim, from), 0.16) if caster == me else from
			CastFlight.launch(self, type, start, victim, VICTIM_DELAY - CardCast.GO_AT, caster == me, _throwing() and caster != me and peer != me)
	Sfx.play_at(self, "deal", from, 0.0, 0.8)


## 나에게 쓴 카드가 가슴에 꽝 박히는 순간.
func _absorb_burst(user: PlayerView) -> void:
	if not is_instance_valid(user):
		return
	var chest: Vector3 = CardFlight.chest(user, user.global_position + Basis(Vector3.UP, user.rotation.y) * Vector3.FORWARD)
	BurstFx.spawn(self, "sparks", chest, Vector3.UP, CardGear.GOLD)
	Sfx.play_at(self, "thunk", chest, -2.0, 0.7)
	Sfx.play_at(self, "ding", chest, -8.0, 0.75)


## 손패 랜덤 섞기: 모두의 카드가 쓴 사람 머리 위로 모였다가 돌아간다(shuffle_show.gd).
func _shuffle_hands(user: PlayerView) -> void:
	if user == null:
		return
	var people: Dictionary = {}
	var fans: Array[Node3D] = []
	for player in game.controller.state.players:
		var person := game.actors.get(player.peer_id) as PlayerView
		if person != null and not player.hand.is_empty():
			people[person] = player.hand.size()
			var fan: Node3D = game.held_cards._fans.get(player.peer_id) if game.held_cards != null else null
			if fan != null: fans.append(fan)
	var show := ShuffleShow.new()
	add_child(show)
	show.start(user, people, fans)


## 방장이 보낸 카드 연출 하나를 그린다. kind = "bind"(밧줄 뭉치가 날아가 팔다리를 묶는다) · "pull"(낚싯줄 찌가 날아가 걸린 사람을 끌어온다) ·
## "card"(빙글 도는 카드) · "release"(무효 판 초기화로 풀림 — 묶인 밧줄과 낚싯줄을 걷는다).
func play(data: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var kind: String = str(data.get("kind", ""))
	if kind == "release":
		var freed := game.actors.get(int(data.get("victim", 0))) as PlayerView
		for rope: Dictionary in _ropes:
			if freed != null and is_same(rope.to, freed): rope.until = 0.0
		if freed != null:
			freed.hold_card_state("bind", 0.0)
			freed.hold_card_state("pulled", 0.0)
		return
	if kind == "tackle":
		_play_tackle(data)
		return
	if kind == "mine_set":
		mines.toss(data)
		return
	if kind == "mine_boom":
		mines.boom(data)
		return
	if kind == "blast":
		_play_blast(game.actors.get(int(data.get("peer_id", 0))) as PlayerView)
		return
	var windup: float = float(data.get("windup", 0.0))
	if windup > 0.0:
		create_tween().tween_callback(_launch.bind(kind, data)).set_delay(windup)
	else:
		_launch(kind, data)


func _launch(kind: String, data: Dictionary) -> void:
	var from: Vector3 = data.get("from", Vector3.ZERO)
	var to: Vector3 = data.get("to", Vector3.ZERO)
	var duration: float = maxf(float(data.get("duration", 0.2)), 0.05)
	var thrower := game.actors.get(int(data.get("peer_id", 0))) as PlayerView
	var victim_id: int = int(data.get("victim", 0))
	Sfx.play_at(self, "whoosh", from, -4.0, 1.4 if kind == "card" else 0.8)
	if thrower != null and kind != "pull":
		thrower.play_throw()
	if kind == "card":
		if thrower != null and thrower.identity.peer_id == game.controller.local_peer_id: game.show_card_throw()
		var victim := game.actors.get(victim_id) as PlayerView
		CardFlight.throw(self, CardCatalog.type_of("card_throw"), from, to, duration, victim)
		if victim != null:
			create_tween().tween_callback(_card_hit.bind(victim_id, from, to)).set_delay(duration)
		return
	var piece: Node3D = _rope_bundle() if kind == "bind" else _lure()
	add_child(piece)
	piece.global_position = from
	var tween := piece.create_tween()
	if kind == "pull":
		# 찌는 낚싯대 끝에서 떠난다. 줄은 _process 가 잇는다.
		var tip: Vector3 = _rod_end(thrower)
		if tip.is_finite(): piece.global_position = tip
		_ropes.append({"from": thrower, "to": piece, "until": INF, "slack": 0.22})
	else:
		tween.parallel().tween_property(piece, "rotation:y", TAU * 4.0 * duration / 0.5, duration).as_relative()
	tween.parallel().tween_property(piece, "global_position", to, duration)
	tween.chain().tween_callback(_arrive.bind(kind, to, victim_id, thrower))
	tween.tween_callback(piece.queue_free)


## 다이너마이트가 손에서 터졌다: 불꽃과 쾅 소리, 뒤로 튕겨 그을린 몸. 내 손이면 내 화면도 번쩍하고 그을린다.
func _play_blast(holder: PlayerView) -> void:
	if holder == null:
		return
	var mine: bool = holder.identity.peer_id == game.controller.local_peer_id and game.first_person_view()
	var at: Vector3 = game.camera.global_position - game.camera.global_basis.z * 0.75 - game.camera.global_basis.y * 0.10 if mine else holder.hand_at(true)
	BurstFx.spawn(self, "explosion", at, Vector3.UP * 1.4)
	BurstFx.spawn(self, "sparks", at, Vector3.UP)
	Sfx.play_at(self, "boom", at, 0.0, 1.15)
	holder.hold_card_state("soot", SOOT_SECONDS)
	holder.play_card_gesture("blasted")
	if mine: game.show_blast()


## 3 · 2 · 1 이 바뀔 때마다 똑딱 소리(갈수록 높고 크게).
func _tick_count() -> void:
	var left: float = game.controller.fuse_left()
	var count: int = ceili(left) if left >= 0.0 and left <= 3.0 else 0
	if count == _count_shown:
		return
	_count_shown = count
	var thrower: MatchPlayer = game.controller.state.active_player()
	var holder := game.actors.get(thrower.peer_id) as PlayerView if thrower != null else null
	if count > 0 and holder != null:
		Sfx.play_at(self, "tick", holder.hand_at(true), 2.0 + 2.0 * (3 - count), 0.8 + 0.25 * (3 - count))


## 던진 카드에 맞았다: 큰 카드가 꽂힌 채 날아온 쪽으로 떠밀린다.
func _card_hit(victim_id: int, from: Vector3, to: Vector3) -> void:
	_push_predicted(victim_id, from, to)
	var victim := game.actors.get(victim_id) as PlayerView
	if victim == null:
		return
	victim.set_card_way(to - from)
	victim.play_card_gesture("knocked", "hit")


## 손님은 자기 몸을 먼저 움직여 보므로(GameView._predict_local) 작은 밀림은 방장 자리로 되돌려지지 않는다 → 맞은 손님 화면에서도 같이 민다.
func _push_predicted(victim_id: int, from: Vector3, to: Vector3) -> void:
	var victim := game.actors.get(victim_id) as PlayerView
	if victim != null and victim.predicted and not multiplayer.is_server() and not victim.seated:
		victim.knockback = _card_push(from, to)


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
		Sfx.play_at(self, "body", at, -7.0, 0.85)


func _tackle_impact(at: Vector3) -> void:
	BurstFx.spawn(self, "sparks", at, Vector3.UP, TACKLE_COLOR)
	# 기절 별이 튄다(맞은 사람이 쓰러지는 래그돌은 "player_fall" 이 그린다).
	BurstFx.spawn(self, "stars", at + Vector3.UP * 0.3, Vector3.UP)
	Sfx.play_at(self, "body", at, 1.0, 0.9)


func _arrive(kind: String, at: Vector3, victim_id: int, thrower: PlayerView = null) -> void:
	BurstFx.spawn(self, "sparks", at, Vector3.UP, CardGear.ROPE_LIGHT if kind == "bind" else PULL_COLOR)
	Sfx.play_at(self, "pop" if victim_id != 0 else "bounce", at, -3.0, 0.8 if kind == "bind" else 1.1)
	var victim := game.actors.get(victim_id) as PlayerView
	if kind == "pull":
		_hook_landed(thrower, victim)
	elif victim != null:
		# 밧줄은 몸짓 소품(card_gear.gd ropes)이 감는다.
		victim.hold_card_state("bind", BIND_SECONDS)


## 속박: 빙글빙글 돌며 날아가는 밧줄 뭉치. 두 끝에 추가 달려 돌팔매처럼 감긴다.
func _rope_bundle() -> Node3D:
	var bundle := Node3D.new()
	bundle.name = "RopeBundle"
	bundle.add_child(_still(_rope_mesh()))
	return bundle


static func _rope_mesh() -> ArrayMesh:
	return CardGear._mesh("rope_bundle", func(clay: CardGear.Clay) -> void:
		for k in range(3):
			var loop := PackedVector3Array()
			for i in range(28):
				var a: float = TAU * i / 28.0
				loop.append(Vector3(cos(a) * (0.13 + 0.015 * k), sin(a * 2.0 + k) * 0.016 + 0.02 * (k - 1), sin(a) * (0.13 + 0.015 * k)))
			clay.tube(loop, [0.014], CardGear.ROPE_LIGHT if k != 1 else CardGear.ROPE_DARK, CardGear.Clay.MATTE, true, 8)
		for side: float in [-1.0, 1.0]:
			clay.tube(PackedVector3Array([Vector3(0.14 * side, 0.0, 0.0), Vector3(0.22 * side, 0.0, 0.06 * side), Vector3(0.30 * side, 0.0, 0.16 * side)]), [0.013], CardGear.ROPE_LIGHT, CardGear.Clay.MATTE, false, 8)
			clay.ball(Vector3(0.31 * side, 0.0, 0.18 * side), Vector3.ONE * 0.045, Color("41474f"), CardGear.Clay.METAL))


## 날아가는 소품 메시 하나를 미리 빚는다(app/asset_warmup.gd — 처음 쓸 때 10~20ms 멈추던 것). 남은 것이 있으면 true.
static func prewarm_step(host: Node) -> bool:
	for piece: Array in [["rope_bundle", _rope_mesh], ["lure", _lure_mesh]]:
		if not CardGear.has_mesh(piece[0]):
			(piece[1] as Callable).call()
			return true
	return FloorMines.prewarm_step() or CastProps.prewarm_step() or Spell.prewarm_step(host)


static func _still(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


# ── 끌어당기기 낚싯줄(2026-12-19 사용자 "낚싯대로 플레이어를 고르고 날려서 당겨지게") ──
## 줄 굵기(반지름, m) · 줄을 나눠 그리는 토막 수 · 걸리는 높이(허리, 키 배율에 곱한다) · 빗나갔을 때와 끌려온 뒤 줄이 남는 시간(초).
const LINE_RADIUS: float = 0.0045
const LINE_PARTS: int = 14
const WAIST_HEIGHT: float = 0.98
const ROPE_MISS_SECONDS: float = 0.35
const ROPE_AFTER_PULL: float = 0.25
const LINE_COLOR := Color("f4ecd8")
## 이어진 줄들: {from: 던진 사람, to: 찌 또는 걸린 사람, until: 걷는 시각, slack: 처짐(m), mesh: 줄}. _process 가 매 프레임 다시 잇는다.
var _ropes: Array[Dictionary] = []


## 낚시찌: 빨강과 하양 공 아래에 큰 갈고리.
func _lure() -> Node3D:
	var lure := Node3D.new()
	lure.name = "Lure"
	lure.add_child(_still(_lure_mesh()))
	return lure


static func _lure_mesh() -> ArrayMesh:
	return CardGear._mesh("lure", func(clay: CardGear.Clay) -> void:
		clay.ball(Vector3(0.0, 0.028, 0.0), Vector3(0.056, 0.046, 0.056), Color("d8402f"), CardGear.Clay.SHINY)
		clay.ball(Vector3(0.0, 0.004, 0.0), Vector3(0.054, 0.040, 0.054), Color("fff6e3"), CardGear.Clay.SHINY)
		clay.rod(Vector3(0.0, 0.06, 0.0), Vector3(0.0, 0.10, 0.0), 0.008, Color("41474f"), CardGear.Clay.METAL)
		var bend := PackedVector3Array([Vector3(0.0, -0.03, 0.0), Vector3(0.0, -0.12, 0.0)])
		for k in range(1, 9):
			var a: float = PI * k / 8.0
			bend.append(Vector3(0.042 - cos(a) * 0.042, -0.12 - sin(a) * 0.042, 0.0))
		bend.append(Vector3(0.084, -0.088, 0.0))
		clay.tube(bend, [0.010, 0.010, 0.010, 0.010, 0.010, 0.010, 0.010, 0.010, 0.010, 0.009, 0.004], Color("c3ccd3"), CardGear.Clay.METAL, false, 8))


## 찌가 닿았다: 걸린 사람이 있으면 줄이 그 사람 허리에 이어진 채 끌려오는 동안 남고, 빗나가면 잠깐 뒤 걷힌다.
func _hook_landed(thrower: PlayerView, victim: PlayerView) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	for rope: Dictionary in _ropes:
		if rope.from == thrower and rope.until == INF:
			rope.until = now + (ROPE_MISS_SECONDS if victim == null else 0.0)
	if thrower == null or victim == null:
		return
	# 방장 CardWorld._land 와 같은 식으로 끌려오는 시간을 잰다(넉백이 초당 KNOCKBACK_DECAY 씩 줄어든다).
	var distance: float = maxf(Vector2(thrower.global_position.x - victim.global_position.x, thrower.global_position.z - victim.global_position.z).length() - PULL_GAP, 0.0)
	var speed: float = minf(sqrt(2.0 * KNOCKBACK_DECAY * distance), PULL_MAX_SPEED)
	_ropes.append({"from": thrower, "to": victim, "until": now + speed / KNOCKBACK_DECAY + ROPE_AFTER_PULL, "slack": 0.015})
	victim.set_card_way(thrower.global_position - victim.global_position)
	victim.hold_card_state("pulled", speed / KNOCKBACK_DECAY + ROPE_AFTER_PULL)
	thrower.play_card_gesture("tug")
	Sfx.play_at(self, "crank", thrower.global_position + Vector3.UP * 1.2, -4.0, 1.3)


## 낚싯대 끝(월드). 내 화면(1인칭)이면 손에 든 낚싯대 끝, 남이면 그 캐릭터가 든 낚싯대 끝.
func _rod_end(thrower: PlayerView) -> Vector3:
	if not is_instance_valid(thrower):
		return Vector3.INF
	var tip: Vector3 = game.first_person_rod_tip() if thrower.identity.peer_id == game.controller.local_peer_id else Vector3.INF
	if not tip.is_finite(): tip = thrower.rod_tip()
	return tip if tip.is_finite() else thrower.lead_hand_at()


## 내 1인칭 손이 쥘 낚싯대 · 지팡이(GameView._held_prop_pose). 그 몸짓을 하는 중이 아니면 빈 사전.
var _my_rod: Node3D


func first_person_rod(local: PlayerView) -> Dictionary:
	var now: Array = local.card_gesture()
	if now[0] == "hex" or now[0] == "hex_self":
		return _first_person_wand(now[1])
	if now[0] != "fish" and now[0] != "tug":
		return {}
	if _my_rod == null:
		_my_rod = Node3D.new()
		_my_rod.name = "FirstPersonRod"
		_my_rod.visible = false
		add_child(_my_rod)
		CardGear.build_rod(_my_rod, [] as Array[Node3D])
	var pose: Vector2 = CardGear.rod_pose(now[0], now[1])
	var back: float = clampf(pose.x, 0.0, 1.0)
	return {"source": _my_rod, "grasp": Vector3.ZERO, "tilt": Vector3(pose.x - 0.25, 0.0, 0.10), "bend": pose.y, "wide": false, "weight": 0.35,
		"fp": Vector3(0.20, -0.22, -0.46) + Vector3(0.05, 0.14, 0.12) * back, "look": game.look_angles()}


## 내 손의 지팡이: 아래에서 올라와 마법진(spell.gd MY_RING) 테두리를 따라 한 바퀴 돌고, 당겼다가 가운데로 내뻗는다.
## 내가 던지는 차례면 과녁을 비켜 오른쪽 아래에서 작게 하고, 다트를 당기면 지팡이를 바로 치운다(던지기가 먼저다).
const WAND_HOLD := Vector3(0.21, -0.23, -0.47)
const WAND_HOLD_AIMING := Vector3(0.27, -0.33, -0.50)
var _my_wand: Node3D
var _wand_dropped: bool = false


func _first_person_wand(t: float) -> Dictionary:
	var leave: float = smoothstep(1.42, 1.72, t)
	_wand_dropped = game.throwing_dart() or _wand_dropped and t >= CardMotion.HEX_WAND
	if t < CardMotion.HEX_WAND or leave >= 1.0 or _wand_dropped:
		return {}
	if _my_wand == null:
		_my_wand = Node3D.new()
		_my_wand.name = "FirstPersonWand"
		_my_wand.visible = false
		add_child(_my_wand)
		CardGear.build_wand(_my_wand)
	var beat: Vector3 = CardMotion.hex_beats(t)
	var small: bool = _throwing()
	var turn: float = CardMotion.hex_drawn(t) * TAU
	var rim: Vector3 = Vector3(sin(turn), cos(turn), 0.0)
	var middle: Vector3 = Spell.MY_RING_AIMING if small else Spell.MY_RING
	var hold: Vector3 = WAND_HOLD_AIMING if small else WAND_HOLD
	var hand: Vector3 = hold + rim * (0.035 if small else 0.055) * beat.x * (1.0 - beat.y)
	hand = hand.lerp(hold + Vector3(0.07, 0.07, 0.10), beat.y).lerp(Vector3(0.24, -0.35, -0.58) if small else Vector3(0.17, -0.25, -0.60), beat.z)
	hand += Vector3(0.05, -0.34, 0.06) * (1.0 - smoothstep(CardMotion.HEX_WAND, CardMotion.HEX_WAND + 0.12, t) + leave)
	# 지팡이 끝이 화면에서 테두리 위에 놓이도록, 그 점을 보는 시선 위의 가까운 자리를 가리킨다.
	var target: Vector3 = (middle + rim * (Spell.MY_RADIUS_AIMING if small else Spell.MY_RADIUS)) * 0.62
	var way: Vector3 = (target - hand).normalized().slerp(Vector3(0.30, 0.88, 0.10).normalized(), beat.y).slerp(Vector3(-0.30, 0.74, -0.60).normalized(), beat.z)
	var side: Vector3 = way.cross(Vector3.FORWARD).normalized()
	return {"source": _my_wand, "grasp": Vector3.ZERO, "tilt": Basis(side, way, side.cross(way)).get_euler(), "wide": false, "weight": 0.2, "fp": hand, "look": game.look_angles()}


func _process(_delta: float) -> void:
	if DisplayServer.get_name() != "headless": _tick_count()
	if _ropes.is_empty():
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	for index in range(_ropes.size() - 1, -1, -1):
		var rope: Dictionary = _ropes[index]
		if now >= float(rope.until) or not is_instance_valid(rope.from) or not is_instance_valid(rope.to):
			if rope.has("mesh") and is_instance_valid(rope.mesh):
				(rope.mesh as Node).queue_free()
			_ropes.remove_at(index)
			continue
		var start: Vector3 = _rod_end(rope.from)
		var end: Vector3 = (rope.to as Node3D).global_position
		if rope.to is PlayerView:
			var hooked := rope.to as PlayerView
			hooked.set_card_way((rope.from as Node3D).global_position - hooked.global_position)
			end += Vector3.UP * WAIST_HEIGHT * hooked.body_scale + Vector3(start.x - end.x, 0.0, start.z - end.z).normalized() * 0.16
		if not rope.has("mesh"):
			rope["mesh"] = _line()
		_draw_line((rope.mesh as MultiMeshInstance3D).multimesh, start, end, float(rope.slack), now)


## 낚싯줄: 짧은 토막을 이어 가운데가 처지게 그린다(팽팽하면 잘게 떤다).
func _line() -> MultiMeshInstance3D:
	var tube := CylinderMesh.new()
	tube.top_radius = LINE_RADIUS
	tube.bottom_radius = LINE_RADIUS
	tube.height = 1.0
	tube.radial_segments = 5
	tube.rings = 1
	tube.material = _glow(LINE_COLOR, 0.35)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = tube
	many.instance_count = LINE_PARTS
	var line := MultiMeshInstance3D.new()
	line.multimesh = many
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line.custom_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 15, 60))
	add_child(line)
	return line


static func _draw_line(many: MultiMesh, start: Vector3, end: Vector3, slack: float, now: float) -> void:
	var previous: Vector3 = start
	for k in range(LINE_PARTS):
		var u: float = float(k + 1) / LINE_PARTS
		var at: Vector3 = start.lerp(end, u) + Vector3.DOWN * sin(u * PI) * (slack + (0.006 * sin(now * 70.0) if slack < 0.05 else 0.0))
		var span: Vector3 = at - previous
		var length: float = maxf(span.length(), 0.0001)
		var up: Vector3 = span / length
		var side: Vector3 = up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
		many.set_instance_transform(k, Transform3D(Basis(side, up * length, side.cross(up)), previous + span * 0.5))
		previous = at


static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material
