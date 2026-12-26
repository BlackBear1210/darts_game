extends Node3D
## [카드를 쓰는 순간 · 2026-12-26 사용자 "날리는 물건 효과 좋다"] 쓴 사람 쪽 연출. 보이기만 한다(효과 판정은 방장이 따로 한다).
##   0.00  손에서 카드가 커지며 한 바퀴 돌아 앞면을 보인다(손을 치켜드는 몸짓 = card_motion.gd _act_cast)
##   POP_AT   뭉게구름이 터지며 카드 그림 속 물건(cast_props.gd)이 튀어나온다. 표에 없는 카드는 카드가 그대로 남는다
##   GO_AT    손을 떠난다 → 남에게 가는 것은 cast_flight.gd 가 이어받는다. 발밑에서 먼지가 인다
## 나에게 쓰면 HIT_AT 에 가슴에 찍으며 한 번 더 터지고, 대상 없는 카드는 그 자리에서 연기로 흩어진다.
## 내 화면(1인칭)은 손패에서 빠진 그 카드가 가운데 아래로 올라와 같은 순서로 나간다.

const CardView = preload("res://game/card_round/cards/card_view.gd")
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const CardMotion = preload("res://art/characters/card_motion.gd")
const CastFx = preload("res://art/fx/cast_fx.gd")
const CastProps = preload("res://game/match/cast/cast_props.gd")
const Spell = preload("res://game/match/cast/spell.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const Sfx = preload("res://art/audio/sfx.gd")

## 터지는 때 · 나에게 쓸 때 터지는 때(손이 더 천천히 올라간다) · 손을 떠나는 때 · 나에게 쓸 때 떠나는 때 · 가슴에 찍는 때(초).
const POP_AT: float = 0.25
const POP_SELF: float = 0.29
const GO_AT: float = 0.42 + CardMotion.LINGER
const GO_SELF: float = 0.42
const HIT_AT: float = 0.52
const LIFE: float = 1.25
## 머리 위로 든 카드 크기(손에 든 카드의 몇 배) · 물건 크기(m): 방 안 · 내 화면.
const SHOW_SIZE: float = 2.7
const THING_SIZE: float = 0.56
const THING_SIZE_MINE: float = 0.66
## 내 화면 연출의 크기 배율(카메라 바로 앞이라 작다).
const MINE_UNIT: float = 0.205
## 종류별 색(카드 그림 색을 밝게). CardHandRules.Category 순서: 연산 · 다트 · 과녁 · 피지컬 · 특수.
const TINTS: Array[Color] = [Color("4a90d9"), Color("f2b632"), Color("2fa58d"), Color("b063a8"), Color("ef5b3c")]
const CREAM := Color("fff3d6")

var user: PlayerView
var type: int = 0
## "throw" 남에게 · "self" 나에게 · "show" 대상 없음 · "spell" 마법(카드가 지팡이로 바뀌고 그 뒤는 spell.gd 가 맡는다).
var mode: String = "throw"
## 손을 치켜드는 몸짓인가. 아니면 머리 옆 허공에 띄운다.
var by_hand: bool = true
## 지금 내가 던지는 중인가(card_world.gd 가 정한다) — 과녁을 가리지 않게 작게, 바깥쪽에.
var calm: bool = false
## 내 화면 연출이면 내 카메라, 방 안 연출이면 null.
var camera: Camera3D
var pop_at: float = POP_AT
var go_at: float = GO_AT
var _card: Node3D
var _thing: MeshInstance3D
var _light: OmniLight3D
var _tint: Color
var _lean: float
var _t: float = 0.0
var _at := Vector3.ZERO
var _popped: bool = false
var _gone: bool = false
var _hit: bool = false
var _unit: float = 1.0
var _from: Transform3D
## 카메라에 가까운 사람이 쓰면 화면을 덮지 않게 줄이는 배율.
var _near: float = 1.0


## 종류 색. 조명을 받으면 옅어지므로 조금 진하게 쓴다.
static func tint_of(card_type: int) -> Color:
	var color: Color = TINTS[clampi(int(Catalog.card(card_type).category), 0, TINTS.size() - 1)]
	return Color.from_hsv(color.h, minf(color.s * 1.18, 1.0), color.v)


## 남이 보는 연출: 쓴 사람 손 위에서.
static func start(host: Node, who: PlayerView, card_type: int, how: String, hand: bool, busy: bool) -> Node3D:
	var cast: Node3D = (load("res://game/match/cast/card_cast.gd") as GDScript).new()
	cast.name = "CardCast"
	cast.calm = busy
	host.add_child(cast)
	cast._card = CardView.new()
	cast.add_child(cast._card)
	cast._card.set_lit(false)
	cast._card.set_type(card_type)
	cast._card.show_face(true)
	cast._card.set_shadow(false)
	cast._set_up(who, card_type, how, hand)
	return cast


## 내가 쓴 카드: 손패에서 빠진 그 카드(CardView)를 받아 화면 가운데 아래로 올린다.
static func start_mine(cam: Camera3D, card: Node3D, how: String) -> Node3D:
	var cast: Node3D = (load("res://game/match/cast/card_cast.gd") as GDScript).new()
	cast.name = "CardCastMine"
	cam.add_child(cast)
	cast.camera = cam
	cast._unit = MINE_UNIT
	cast._from = cam.global_transform.affine_inverse() * card.global_transform
	card.get_parent().remove_child(card)
	cast._card = card
	cast.add_child(card)
	card.transform = cast._from
	card.set_glow(0.0)
	cast._set_up(null, card.type, how, true)
	return cast


func _set_up(who: PlayerView, card_type: int, how: String, hand: bool) -> void:
	user = who
	type = card_type
	mode = how
	by_hand = hand
	_tint = tint_of(type)
	if how == "spell":
		_tint = Spell.VIOLET
		pop_at = CardMotion.HEX_WAND
		go_at = LIFE
	if how == "self":
		go_at = GO_SELF
		if camera == null: pop_at = POP_SELF
	var id: String = str(Catalog.card(type).id)
	if CastProps.has(id):
		_thing = MeshInstance3D.new()
		_thing.mesh = CastProps.mesh(id)
		_lean = CastProps.lean(id)
		if camera != null: _thing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_thing.visible = false
		add_child(_thing)
	if camera == null:
		_at = _hold()
		if CastFx.lively():
			_light = OmniLight3D.new()
			_light.light_color = _tint.lightened(0.35)
			_light.omni_range = 2.6
			_light.light_energy = 0.0
			add_child(_light)
	_process(0.0)
	_sound("riffle", -4.0, 1.35)


func _process(delta: float) -> void:
	_t += delta
	var cam: Camera3D = camera if camera != null else get_viewport().get_camera_3d()
	if cam == null or (camera == null and not is_instance_valid(user)) or _t > LIFE:
		queue_free()
		return
	if camera == null: _step_world(cam, delta)
	else: _step_mine()
	if not _popped and _t >= pop_at:
		_popped = true
		_puff(cam, mode != "spell")
		if mode == "spell":
			_card.visible = false
			_hit = true
			return
		_sound("pop", -3.0, 0.8)
		if _thing != null: _sound("bounce", -4.0, 1.5)
	if not _gone and _t >= go_at and mode != "self":
		_gone = true
		_card.visible = false
		if mode == "show": _puff(cam, false)
		else: _dust()
		_sound("whoosh", -2.0, 1.1)
	if not _hit and _t >= HIT_AT and mode == "self":
		_hit = true
		_card.visible = false
		_puff(cam, false)
		_dust()
	_squash()
	_step_thing(cam)


# ─────────────── 남이 보는 자리 ───────────────

func _hold() -> Vector3:
	if not by_hand:
		# 손을 쓰지 않는 카드: 머리 옆 허공. 화면 가운데 쪽에 띄운다(왼쪽 위 점수 판 뒤로 들어가지 않게).
		# 내가 던지는 중이면 반대로 바깥쪽에 띄운다(과녁을 비켜 간다).
		var cam: Camera3D = get_viewport().get_camera_3d()
		var head: Vector3 = user.eye_position()
		var toward_middle: float = -signf(cam.to_local(head).x) * (-1.0 if calm else 1.0)
		return head + Vector3.UP * 0.34 + cam.global_basis.x * toward_middle * 0.56
	var hand: Vector3 = user.lead_hand_at()
	var side: Vector3 = hand - user.global_position
	side.y = 0.0
	return hand + (Vector3.UP * 0.24 + side.limit_length(1.0) * (0.95 if mode == "self" else 0.40)) * user.body_scale


func _step_world(cam: Camera3D, delta: float) -> void:
	# 가까이(3m 안)서 쓰면 그만큼 작게 · 내가 던질 차례에 남이 쓰면 더 작게(과녁을 가리지 않는다).
	_near = clampf(cam.global_position.distance_to(_at) / 3.0, 0.35, 1.0) * (0.75 if calm else 1.0)
	var up: float = smoothstep(0.0, 0.16, _t)
	var goal: Vector3 = _hold()
	if mode == "self" and _t > go_at - 0.04:
		goal = goal.lerp(_chest(), smoothstep(go_at - 0.04, HIT_AT, _t))
	if not _gone and not _hit: _at = goal if _t < 0.05 or mode == "self" else _at.lerp(goal, 1.0 - exp(-26.0 * delta))
	var size: float = lerpf(1.0, SHOW_SIZE * lerpf(0.6, 1.0, _near), up) * _swell() * user.body_scale
	if mode == "self": size *= 1.0 - 0.6 * smoothstep(go_at, HIT_AT, _t)
	var facing: Basis = _facing(cam, _at)
	var spin: float = 0.0 if Preferences.reduced_motion else (1.0 - ease(clampf(_t / 0.20, 0.0, 1.0), 0.4)) * TAU
	var tilt: float = 0.10
	if _t > pop_at and _t < go_at and not Preferences.reduced_motion: tilt += 0.05 * sin(_t * 30.0)
	_card.global_transform = Transform3D(_card_basis(facing * Basis(Vector3.UP, spin) * Basis(Vector3.BACK, tilt)).scaled(Vector3.ONE * size), _at + facing.z * 0.06)
	if _light != null:
		var glow: float = smoothstep(pop_at - 0.03, pop_at + 0.03, _t) * exp(-maxf(_t - pop_at - 0.10, 0.0) * 5.0)
		if mode == "self" and _t > HIT_AT: glow = maxf(glow, exp(-(_t - HIT_AT) * 6.0))
		_light.light_energy = 1.5 * glow
		_light.global_position = _at + facing.z * 0.55 + Vector3.UP * 0.25


func _chest() -> Vector3:
	return user.global_position + Vector3.UP * (0.95 if user.seated else 1.18) * user.body_scale - user.global_basis.z * 0.20


# ─────────────── 내 화면 ───────────────

func _step_mine() -> void:
	if _gone or _hit: return
	var view: Vector2 = camera.get_viewport().get_visible_rect().size
	var up: float = 1.0 - pow(1.0 - clampf(_t / 0.18, 0.0, 1.0), 3.0)
	var back: float = smoothstep(0.24, go_at, _t)
	# 주문은 지팡이를 쥘 오른손 앞에서 바뀐다.
	var show_at: Vector3 = _spot(view * (Vector2(0.64, 0.66) if mode == "spell" else Vector2(0.335, 0.64)), 0.40 - 0.035 * back)
	var size: float = lerpf(_from.basis.x.length(), 0.92, up) * _swell()
	if mode == "self":
		show_at = show_at.lerp(_spot(view * Vector2(0.5, 1.02), 0.34), smoothstep(go_at - 0.06, HIT_AT, _t))
		size *= 1.0 - 0.45 * smoothstep(go_at, HIT_AT, _t)
	var turn: Basis = Basis(Vector3.BACK, 0.09 * up - 0.16 * back) * Basis(Vector3.UP, sin(up * PI) * 0.7)
	_at = _from.origin.lerp(show_at, up)
	_card.transform = Transform3D(_card_basis(turn).scaled(Vector3.ONE * size), _at)


func _spot(pixel: Vector2, depth: float) -> Vector3:
	return camera.to_local(camera.project_position(pixel, depth))


# ─────────────── 카드 · 물건 ───────────────

## 터지는 순간 카드가 잠깐 커진다.
func _swell() -> float:
	return 1.0 if Preferences.reduced_motion else 1.0 + 0.2 * sin(clampf((_t - pop_at) / 0.16, 0.0, 1.0) * PI)


## 만화처럼 늘어났다 눌린다: 들 때 위아래로 길어지고, 터질 때 납작해졌다가 튕겨 돌아온다.
func _squash() -> void:
	if Preferences.reduced_motion or not _card.visible or _gone or _hit: return
	var tall: float = 1.0 + 0.30 * sin(clampf(_t / pop_at, 0.0, 1.0) * PI)
	var after: float = _t - pop_at
	if after > 0.0: tall = 1.0 - 0.26 * exp(-after * 13.0) * cos(after * 46.0)
	if mode != "self": tall *= 1.0 + 0.22 * smoothstep(go_at - 0.10, go_at, _t)
	_card.transform.basis = _card.transform.basis * Basis.from_scale(Vector3(1.0 / sqrt(tall), 1.0, tall))


## 터지는 순간 카드가 사라지고 그 자리에서 물건이 튀어나온다. 크게 부풀었다가 출렁이며 자리 잡는다.
func _step_thing(cam: Camera3D) -> void:
	if _thing == null: return
	_thing.visible = _popped and not _gone and not _hit
	if not _thing.visible: return
	_card.visible = false
	var born: float = _t - pop_at
	var grow: float = smoothstep(0.0, 0.08, born)
	var tall: float = 1.0
	var turn := Basis(Vector3.RIGHT, _lean)
	if not Preferences.reduced_motion:
		grow = 1.0 - exp(-born * 12.0) * cos(born * 34.0)
		tall = 1.0 + 0.24 * exp(-born * 9.0) * cos(born * 34.0)
		# 한 바퀴 돌며 나와서 곧바로 앞면을 보인 채 흔들린다(옆면이 보이면 무슨 물건인지 안 읽힌다).
		turn = Basis(Vector3.BACK, 0.16 * sin(_t * 11.0)) * turn * Basis(Vector3.UP, 0.25 * sin(_t * 8.0) - TAU * exp(-born * 20.0))
	var size: float = (THING_SIZE * _near * user.body_scale if camera == null else THING_SIZE_MINE * _unit) * maxf(grow, 0.001)
	if mode == "self": size *= 1.0 - 0.45 * smoothstep(go_at, HIT_AT, _t)
	var place: Vector3 = _at + Vector3.UP * 0.04 * _unit
	if camera == null:
		turn = _facing(cam, _at) * turn
		# 들고 있는 동안은 구름 앞으로 나와 있다가(연기에 묻히지 않게) 던질 때 손으로 돌아간다.
		place += ((cam.global_position - _at).normalized() * 0.20 + Vector3.UP * 0.07) * _near * (1.0 - smoothstep(go_at - 0.07, go_at, _t))
	var spot := Transform3D(turn * Basis.from_scale(Vector3(size / sqrt(tall), size * tall, size / sqrt(tall))), place)
	if camera == null: _thing.global_transform = spot
	else: _thing.transform = spot


## 손을 떠났다: 들고 있던 것을 그 순간 감춘다(날아가는 것은 cast_flight.gd).
func let_go() -> void:
	_t = maxf(_t, go_at)
	_card.visible = false
	if _thing != null: _thing.visible = false


## 카드가 지금 있는 자리(월드) — 여기서 날아가기 시작한다.
func card_at() -> Vector3:
	return _at if camera == null else camera.to_global(_at)


# ─────────────── 연기 ───────────────

## burst = 물건이 튀어나오는 큰 구름, 아니면 흩어질 때 · 가슴에 찍을 때의 작은 구름.
func _puff(cam: Camera3D, burst: bool) -> void:
	if not CastFx.lively(): return
	var fx: Node3D = CastFx.make(get_parent(), _unit)
	var puff: Color = CREAM.lerp(_tint, 0.45)
	# 카드 둘레로 퍼진다(카드 앞은 비운다). 얼굴 쪽으로는 덜 간다.
	var out := Vector3.BACK
	var around := Basis.IDENTITY
	var away := Vector3.ZERO
	if camera == null:
		out = (cam.global_position - _at).normalized()
		around = _facing(cam, _at)
		away = (_at - user.eye_position()).slide(out).normalized()
	if mode == "spell":
		fx.smoke(_at, 8, 0.075 * _near, 1.5 * _near, puff, away * 0.3 * _near, 0.0, 0.42, around)
	elif burst:
		# 뒤에 큰 덩어리들이 겹쳐 있고, 가장자리에서 작은 덩어리가 튀어 나간다. 카드 앞을 잠깐 덮었다가 바로 걷힌다.
		var small: float = _near * 0.92
		var behind: Vector3 = _at - out * 0.13 * _unit
		fx.smoke(behind - out * 0.12 * _unit, 7, 0.205 * small, 2.3 * small, puff, away * 0.5 * small, 0.0, 0.62, around)
		fx.smoke(behind - out * 0.16 * _unit, 3, 0.215 * small, 0.7 * small, puff.lerp(_tint, 0.35), away * 0.4 * small, 0.0, 0.55, around)
		fx.smoke(behind, 8, 0.062 * small, 5.6 * small, puff.lerp(CREAM, 0.35), away * 0.5 * small, 0.0, 0.48, around)
		fx.smoke(behind + out * 0.20 * _unit, 4, 0.115 * small, 3.6 * small, puff.lerp(CREAM, 0.4), away * 0.5 * small, 0.0, 0.20, around)
	else:
		fx.smoke(_at, 9, 0.14 * _near, 3.0 * _near, puff, Vector3.ZERO, 0.0, 0.55, around)
	fx.flash(_at + out * 0.35 * _unit, _tint, 0.5 if camera == null else 0.12, 2.4, 0.28)


## 발을 구른 자리에서 바닥에 깔려 퍼지는 먼지.
func _dust() -> void:
	if camera != null or user.seated or not CastFx.lively(): return
	CastFx.make(get_parent()).smoke(user.global_position + Vector3.UP * 0.05, 11, 0.115 * _near, 2.7, CREAM.lerp(_tint, 0.15), Vector3.ZERO, 1.0, 0.48)


func _sound(kind: String, volume: float, pitch: float) -> void:
	if camera != null: Sfx.play(self, kind, volume - 4.0, pitch, Preferences.BUS_GAME)
	else: Sfx.play_at(get_parent(), kind, _at, volume, pitch)


## 카메라를 보는 방향: x = 오른쪽, y = 위, z = 카메라 쪽.
static func _facing(cam: Camera3D, at: Vector3) -> Basis:
	var toward: Vector3 = (cam.global_position - at).normalized()
	var right: Vector3 = Vector3.UP.cross(toward).normalized()
	return Basis(right, toward.cross(right), toward)


## CardView 는 앞면이 +Y, 그림 위쪽이 −Z 다 → 보는 방향 Basis 에 맞춰 세운다.
static func _card_basis(facing: Basis) -> Basis:
	return Basis(facing.x, facing.z, -facing.y).orthonormalized()
