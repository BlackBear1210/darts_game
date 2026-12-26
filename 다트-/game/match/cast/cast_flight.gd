extends Node3D
## [2026-12-26] 쓴 사람 손을 떠난 물건이 포물선으로 날아가 상대 몸에 부딪히고, 튕겨 나와 바닥에서 두 번 튄 뒤 연기와 함께 사라진다.
## 물건이 없는 카드(cast_props.gd 표에 없는 것)는 카드가 그대로 날아가 꽂힌다(card_flight.gd) — 이 노드는 그 뒤로 연기만 남긴다.
## 보이기만 한다. 효과와 명중은 방장이 따로 정한다. 부르는 곳: card_world.gd _toss_cards.

const CardFlight = preload("res://game/match/card_flight.gd")
const CardCast = preload("res://game/match/cast/card_cast.gd")
const CastFx = preload("res://art/fx/cast_fx.gd")
const CastProps = preload("res://game/match/cast/cast_props.gd")
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const Sfx = preload("res://art/audio/sfx.gd")

const CREAM := Color("fff3d6")
## 부딪히면 쏟아지는 물건의 물 색.
const WET: Dictionary = {"board_ink": Color("26323f"), "caffeine": Color("6b3f22")}
## 날아가는 물건 크기(m) · 포물선 높이(m) · 꼬리 연기 간격(초) · 부딪힌 뒤 바닥에 남는 시간(초).
const SIZE: float = 0.50
const ARC: float = 0.22
const TRAIL_GAP: float = 0.044
const REST_SECONDS: float = 1.15
const GRAVITY: float = 9.8
## 내가 던지는 중에 남끼리 주고받으면 작게 · 내가 맞으면 더 작게(과녁을 가리지 않는다).
const QUIET_SIZE: float = 0.55
const MY_HIT_SIZE: float = 0.20
## 이보다 카메라에 가까운 몸은 내 몸이다(m).
const MY_BODY: float = 0.8

var victim: PlayerView
var _tint: Color
var _wet: Variant
var _fx: Node3D
var _thing: MeshInstance3D
var _small: float = 1.0
## 내가 던진 것: 눈앞에서는 작게 시작해 멀어질수록 커진다(화면을 덮지 않게).
var _mine: bool = false
## 내가 맞는다: 눈앞에서 터지면 과녁이 가리므로 화면 아래 가장자리로 온다. 0 = 남이 맞는다, -1/1 = 날아온 쪽.
var _me: float = 0.0
var _from: Vector3
var _to: Vector3
var _seconds: float
var _time: float = 0.0
var _next: float = 0.0
var _landed: bool = false
var _speed := Vector3.ZERO
var _spin := Vector3.ZERO
var _bounces: int = 0


## mine = 내가 던졌다 · quiet = 내가 다트를 던지는 중에 남끼리 주고받는다.
static func launch(host: Node, type: int, from: Vector3, who: PlayerView, seconds: float, mine: bool, quiet: bool) -> void:
	var flight: Node3D = (load("res://game/match/cast/cast_flight.gd") as GDScript).new()
	flight.name = "CastFlight"
	host.add_child(flight)
	flight._begin(type, from, who, seconds, mine, quiet)


func _begin(type: int, from: Vector3, who: PlayerView, seconds: float, mine: bool, quiet: bool) -> void:
	victim = who
	_tint = CardCast.tint_of(type)
	_from = from
	_seconds = seconds
	_mine = mine
	_small = QUIET_SIZE if quiet else 1.0
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and cam.global_position.distance_to(CardFlight.chest(who, from)) < MY_BODY:
		_me = -1.0 if cam.to_local(from).x < 0.0 else 1.0
		_small *= MY_HIT_SIZE
	_to = _goal()
	var way: Vector3 = _way()
	var id: String = str(Catalog.card(type).id)
	_wet = WET.get(id)
	if CastProps.has(id):
		_thing = MeshInstance3D.new()
		_thing.mesh = CastProps.mesh(id)
		add_child(_thing)
		if not Preferences.reduced_motion: _spin = way.cross(Vector3.UP).normalized() * -14.0
	else:
		CardFlight.toss(get_parent(), type, from, who, seconds, 0.0 if quiet else (1.2 if mine else 2.3))
	if CastFx.lively(): _puffs().smoke_ring(_from + way * (0.35 if mine else 0.12), way, (0.09 if mine else 0.20) * _small, CREAM.lerp(_tint, 0.18))
	_process(0.0)


func _way() -> Vector3:
	return (_to - _from).normalized()


func _goal() -> Vector3:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if _me == 0.0 or cam == null: return CardFlight.chest(victim, _from)
	return cam.to_global(Vector3(0.34 * _me, -0.40, -0.62))


## 연기 묶음. 조각이 다 사라지면 스스로 지워지므로 없으면 새로 만든다.
func _puffs() -> Node3D:
	if not is_instance_valid(_fx) or _fx.is_queued_for_deletion(): _fx = CastFx.make(get_parent())
	return _fx


func _process(delta: float) -> void:
	_time += delta
	if _landed:
		_step_fallen(delta)
		return
	if is_instance_valid(victim): _to = _goal()
	var u: float = clampf(_time / _seconds, 0.0, 1.0)
	var at: Vector3 = _from.lerp(_to, u)
	if _thing != null:
		at += Vector3.UP * sin(u * PI) * ARC
		_step_thing(u, at)
	if _time >= _next and CastFx.lively():
		_next = _time + TRAIL_GAP
		var grow: float = 1.0 if not _mine else lerpf(0.22, 1.0, smoothstep(0.0, 0.8, u))
		_puffs().smoke(at, 1, 0.060 * _small * grow, 0.3, CREAM.lerp(_tint, 0.12), Vector3.ZERO, 0.0, 0.30)
	if u >= 1.0: _land()


## 날아가는 동안: 빙글 돌며 가는 쪽으로 늘어난다.
func _step_thing(u: float, at: Vector3) -> void:
	var size: float = SIZE * _small
	if _me != 0.0: size *= lerpf(3.0, 1.0, u)
	if _mine: size *= lerpf(0.55, 1.0, u)
	var turn: Basis = Basis.looking_at(_way(), Vector3.UP)
	if _spin != Vector3.ZERO:
		var stretch: float = 1.0 + 0.30 * sin(minf(u * 1.4, 1.0) * PI)
		turn = turn * Basis.from_scale(Vector3(1.0 / sqrt(stretch), 1.0 / sqrt(stretch), stretch)) * turn.inverse() * Basis(_spin.normalized(), _spin.length() * _time)
	else: turn = turn * Basis(Vector3.UP, PI)
	_thing.global_transform = Transform3D(turn * Basis.from_scale(Vector3.ONE * size), at)


func _land() -> void:
	_landed = true
	_time = 0.0
	var way: Vector3 = _way()
	if CastFx.lively():
		var out: Vector3 = _to - way * 0.06
		if _wet != null:
			# 병 · 잔은 몸에 부딪혀 쏟아진다.
			_puffs().splat(out, 0.40 * _small, _wet, 0.40)
			_puffs().drops(out, 16, 0.032 * _small, 3.0, _wet, -way * 0.8)
			_stain_body()
		else: _puffs().smoke(out, 8, 0.135 * _small, 2.8, CREAM.lerp(_tint, 0.25), -way * 0.8, 0.0, 0.45)
	if _thing == null:
		queue_free()
		return
	Sfx.play_at(get_parent(), "thunk", _to, 0.0, 0.8)
	if Preferences.reduced_motion:
		queue_free()
		return
	_speed = -way * 1.5 + Vector3.UP * 2.6 + way.cross(Vector3.UP).normalized() * 0.7
	if _me != 0.0: _speed = -way * 0.5 + Vector3.UP * 0.6
	_spin *= -0.6


## 부딪힌 뒤: 납작해졌다가 튕겨 나와 바닥에서 두 번 튄다.
func _step_fallen(delta: float) -> void:
	var size: float = SIZE * _small
	_speed += Vector3.DOWN * GRAVITY * delta
	var at: Vector3 = _thing.global_position + _speed * delta
	var rest: float = 0.38 * size
	if at.y < rest and _speed.y < 0.0:
		at.y = rest
		_bounces += 1
		_speed = Vector3(_speed.x * 0.6, -_speed.y * 0.40, _speed.z * 0.6)
		_spin *= 0.5
		if _bounces <= 2: Sfx.play_at(get_parent(), "thunk", at, -8.0 - _bounces * 4.0, 1.1)
		if _bounces == 1 and CastFx.lively():
			_puffs().smoke(at + Vector3.DOWN * rest * 0.8, 6, 0.055, 2.0, CREAM.lerp(Color("b99a78"), 0.35), Vector3.ZERO, 1.0, 0.34)
	var flat: float = 1.0 - 0.42 * exp(-_time * 16.0) * cos(_time * 40.0)
	var turn: Basis = _thing.global_basis.orthonormalized()
	if _spin.length() > 0.1: turn = (Basis(_spin.normalized(), _spin.length() * delta) * turn).orthonormalized()
	_thing.global_transform = Transform3D(turn * Basis.from_scale(Vector3(size / sqrt(flat), size * flat, size / sqrt(flat))), at)
	if _time > REST_SECONDS:
		if CastFx.lively(): _puffs().smoke(at, 6, 0.075, 2.0, CREAM.lerp(_tint, 0.2), Vector3.ZERO, 0.3, 0.40)
		queue_free()


## 맞은 사람 가슴에 얼룩 셋이 잠깐 남는다.
func _stain_body() -> void:
	if not is_instance_valid(victim): return
	var out: Vector3 = Vector3(_from.x - victim.global_position.x, 0.0, _from.z - victim.global_position.z).normalized()
	var side: Vector3 = out.cross(Vector3.UP)
	var chest: Vector3 = victim.global_position + Vector3.UP * (0.95 if victim.seated else 1.18) * victim.body_scale + out * 0.16
	_puffs().stain(chest, 0.17, _wet, 2.8, victim, -out)
	_puffs().stain(chest + Vector3.UP * 0.26 + side * 0.10, 0.075, _wet, 2.6, victim, -out)
	_puffs().stain(chest - Vector3.UP * 0.30 - side * 0.12, 0.085, _wet, 2.7, victim, -out)
