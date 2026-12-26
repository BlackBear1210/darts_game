extends Node3D
## [날아가 꽂히는 큰 카드 — 2026-12-19 사용자 "남에게 쓸 때 카드 날리기, 상대방에게 꽂힘 · 카드에 맞으면 큰 카드가 몸에 박힘"]
## 보이기만 한다. 효과와 명중은 방장이 따로 정한다. class_name 없이 preload 로 부른다.
##   toss()   카드를 쓴 손에서 당한 사람 가슴까지 빙글 돌며 쫓아가 꽂힌다(움직여도 따라간다).
##   throw()  카드 던지기: 방장이 정한 자리까지 곧게 날아가 사람이나 벽에 꽂힌다.
##   lift()   소매치기: 상대 주머니에서 빠져나온 카드가 포물선을 그리며 쓴 사람 손으로 들어온다(뒷면만 보인다).
## 꽂힌 뒤에는 다트와 같은 부품(game/dart/body_pin.gd)이 뼈를 따라 움직이고 시간이 지나면 치운다.

const CardView = preload("res://game/card_round/cards/card_view.gd")
const BodyPin = preload("res://game/dart/body_pin.gd")
const BurstFx = preload("res://art/fx/burst_fx.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const Sfx = preload("res://art/audio/sfx.gd")

## 손에 든 카드(0.096 × 0.144m)의 몇 배로 보이는가: 효과 카드 · 던지는 카드.
const TOSS_SIZE: float = 1.7
const THROW_SIZE: float = 2.5
const LIFT_SIZE: float = 1.4
## 소매치기 카드가 떠오르는 높이(m).
const LIFT_ARC: float = 0.85
## 몸에 박히는 깊이(m, 카드 크기 1 기준)와 꽂혀 있는 시간(초).
const BITE: float = 0.030
const TOSS_STUCK: float = 1.5
const THROW_STUCK: float = 4.0
## 날아가는 동안 도는 바퀴 수와 옆으로 눕는 각(라디안).
const TURNS: float = 3.0
const BANK: float = 0.55
const STREAK := Color(1.0, 0.80, 0.36, 0.42)

static var _streak_material: StandardMaterial3D

var _card: Node3D
var _streak: MeshInstance3D
var _from: Vector3
var _to: Vector3
var _seconds: float = 0.3
var _time: float = 0.0
var _victim: PlayerView
var _stuck_for: float = 0.0
## 소매치기: 카드를 받을 사람(있으면 꽂히지 않고 이 손으로 들어간다).
var _thief: PlayerView
## 떠나는 순간의 카드 크기(손에 든 카드의 몇 배). 날아가며 TOSS_SIZE 로 줄어든다. 0 = 처음부터 끝까지 같은 크기.
var _big: float = 0.0


static func toss(host: Node, type: int, from: Vector3, victim: PlayerView, seconds: float, big: float = 0.0) -> Node3D:
	var flight: Node3D = _launch(host, type, TOSS_SIZE, from, chest(victim, from), seconds, victim, TOSS_STUCK)
	flight._big = big
	return flight


static func throw(host: Node, type: int, from: Vector3, to: Vector3, seconds: float, victim: PlayerView) -> Node3D:
	return _launch(host, type, THROW_SIZE, from, to, seconds, victim, THROW_STUCK)


static func lift(host: Node, victim: PlayerView, thief: PlayerView, seconds: float) -> Node3D:
	var flight: Node3D = _launch(host, -1, LIFT_SIZE, victim.pocket_at(thief.global_position), thief.hand_at(true), seconds, null, 0.0)
	flight._thief = thief
	return flight


static func _launch(host: Node, type: int, size: float, from: Vector3, to: Vector3, seconds: float, victim: PlayerView, stuck: float) -> Node3D:
	var flight: Node3D = (load("res://game/match/card_flight.gd") as GDScript).new()
	flight.name = "FlyingCard"
	host.add_child(flight)
	flight._set_up(type, size, from, to, seconds, victim, stuck)
	return flight


## 꽂힐 자리: 날아오는 쪽을 보는 가슴 겉면.
static func chest(victim: PlayerView, from: Vector3) -> Vector3:
	var middle: Vector3 = victim.global_position + Vector3.UP * (0.92 if victim.seated else 1.16) * victim.body_scale
	var toward := Vector3(from.x - middle.x, 0.0, from.z - middle.z)
	return middle + toward.limit_length(0.14 * victim.body_scale)


func _set_up(type: int, size: float, from: Vector3, to: Vector3, seconds: float, victim: PlayerView, stuck: float) -> void:
	_from = from
	_to = to
	_seconds = maxf(seconds, 0.05)
	_victim = victim
	_stuck_for = stuck
	var visual := Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	_card = CardView.new()
	visual.add_child(_card)
	_card.set_lit(false)
	if type >= 0: _card.set_type(type)
	_card.show_face(type >= 0)
	_card.scale = Vector3.ONE * size
	_streak = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.014 * size
	cone.height = 1.0
	cone.radial_segments = 8
	cone.rings = 1
	_streak.mesh = cone
	_streak.material_override = _streak_look()
	_streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_streak)
	_place(0.0)


static func _streak_look() -> StandardMaterial3D:
	if _streak_material == null:
		_streak_material = StandardMaterial3D.new()
		_streak_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_streak_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_streak_material.albedo_color = STREAK
	return _streak_material


func _process(delta: float) -> void:
	_time += delta
	if is_instance_valid(_victim) and _stuck_for == TOSS_STUCK:
		_to = chest(_victim, _from)
	if is_instance_valid(_thief):
		_to = _thief.hand_at(true)
	_place(minf(_time / _seconds, 1.0))
	if _time >= _seconds and _stuck_for <= 0.0:
		Sfx.play_at(get_parent(), "deal", _to, 0.0, 1.2)
		queue_free()
		return
	if _time >= _seconds:
		set_process(false)
		_land()


## u = 0 → 1. 카드 윗변(−Z)이 앞을 보고, 도는 바퀴는 닿을 때 꼭 0 이 된다.
func _place(u: float) -> void:
	var way: Vector3 = _to - _from
	if way.length_squared() < 0.0001:
		way = Vector3.FORWARD
	var at: Vector3 = _from.lerp(_to, u)
	if _thief != null: at.y += sin(u * PI) * LIFT_ARC
	var up: Vector3 = Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT
	global_transform = Transform3D(Basis.looking_at(way, up), at)
	if _big > 0.0: _card.scale = Vector3.ONE * lerpf(_big, TOSS_SIZE, u)
	var half: float = CardView.SIZE.y * 0.5 * _card.scale.x
	_card.position = Vector3(0.0, 0.0, half - BITE * _card.scale.x)
	var spin: float = 0.0 if Preferences.reduced_motion else (1.0 - u) * TURNS * TAU
	# 도는 축은 카드 가운데다.
	_card.basis = (Basis(Vector3.BACK, BANK) * Basis(Vector3.UP, spin)).scaled(Vector3.ONE * _card.scale.x)
	var length: float = minf(way.length() * u, 0.9)
	# toss 의 꼬리와 불똥은 연기가 대신한다(cast/cast_flight.gd).
	_streak.visible = length > 0.1 and u < 1.0 and _stuck_for != TOSS_STUCK
	_streak.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(1.0, length, 1.0)), Vector3(0.0, 0.0, half + length * 0.5))


func _land() -> void:
	_streak.queue_free()
	var pin: Node
	if is_instance_valid(_victim) and _victim.visible:
		pin = BodyPin.attach(self, _victim, _to, true)
	else:
		pin = BodyPin.expire(self, _stuck_for)
	pin.set("_age", BodyPin.STUCK_SECONDS - _stuck_for)
	if _stuck_for != TOSS_STUCK: BurstFx.spawn(get_parent(), "sparks", _to, Vector3.UP, Color("ffd27a"))
	Sfx.play_at(get_parent(), "thunk", _to, -3.0, 1.35)
