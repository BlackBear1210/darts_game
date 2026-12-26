extends Node3D
## [마법을 거는 카드 · 2026-12-26 사용자 "왕대두 카드 사용 효과를 마법을 거는 것처럼"] 물건을 던지지 않고 주문을 건다. 보이기만 한다.
## 어느 카드가 이걸 쓰는지와 시각은 art/characters/card_motion.gd SPELLS · HEX_* 가 정한다(몸짓 · 지팡이 · 머리 크기가 같은 시각을 읽는다).
##   HEX_WAND  카드가 지팡이로 바뀐다(카드는 card_cast.gd, 지팡이는 card_gear.gd · 내 화면은 card_world.gd)
##   HEX_DRAW  지팡이 끝이 허공에 마법진을 한 바퀴 그린다(다트판처럼 스무 칸)
##   HEX_GO    마법진이 터지며 빛 세 가닥이 꼬이며 날아간다. 나에게 걸면 머리 위의 마법진이 몸으로 내려온다
##   HEX_HIT   빛이 머리를 감고 올라가고, SWELLS 마다 머리가 커지며 별이 튄다
## 움직임 줄이기 · 효과 끄기면 마법진과 빛만 가만히 보이고 별 · 연기 · 번쩍임은 없다.

const CardMotion = preload("res://art/characters/card_motion.gd")
const CastFx = preload("res://art/fx/cast_fx.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const Sfx = preload("res://art/audio/sfx.gd")
const CIRCLE: Shader = preload("res://art/fx/magic_circle.gdshader")
const RIBBON: Shader = preload("res://art/fx/spell_ribbon.gdshader")

const VIOLET := Color("8f4dff")
const PINK := Color("ff6fd0")
const GOLD := Color("ffc23d")
const TINTS: Array[Color] = [VIOLET, GOLD, PINK]
## 마법진 세 겹이 떨어진 거리(반지름의 몇 배) · 겹마다 도는 빠르기(라디안/초).
const LAYER_GAP: float = 0.16
const LAYER_SPIN: Array[float] = [0.5, -1.1, 0.0]
## 마법진 판의 반 너비(테 반지름의 몇 배, magic_circle.gdshader SPREAD).
const SPREAD: float = 1.25
## 머리를 감은 빛이 다 풀리는 때 · 모두 사라지는 때(닿은 뒤 초).
const COIL_SECONDS: float = 0.95
const AFTER: float = 1.9
## 빛의 세기 · 닿는 거리(m).
const LIGHT: float = 2.1
const LIGHT_REACH: float = 3.2
const STARS: int = 80
const ORBIT_STARS: int = 6
## 내 화면: 마법진이 서는 자리(카메라 기준)와 반지름. 내가 던지는 중이면 과녁을 비켜 오른쪽 아래에 작게.
const MY_RING := Vector3(0.03, 0.01, -1.05)
const MY_RADIUS: float = 0.31
const MY_RING_AIMING := Vector3(0.34, -0.20, -1.05)
const MY_RADIUS_AIMING: float = 0.19
## 내가 맞을 때 주문이 들어오는 자리(카메라 기준) — 눈 바로 앞이면 화면을 덮는다.
const MY_FACE := Vector3(0.0, -0.34, -0.46)
const MY_CHIN := Vector3(0.0, -0.80, -0.80)

static var _tube: ArrayMesh
static var _star: ArrayMesh
static var _quad: QuadMesh
static var _circle_look: ShaderMaterial
static var _ribbon_look: ShaderMaterial
static var _star_look: StandardMaterial3D
static var _warmed: int = 0

var user: PlayerView
var victim: PlayerView
## 내가 걸면 내 카메라, 아니면 null.
var camera: Camera3D
## 내가 맞는다 · 내가 던지는 중이라 작게 한다.
var on_me: bool = false
var quiet: bool = false
var _me: bool = false
var _t: float = 0.0
var _live: bool = true
var _rings: Array[MeshInstance3D] = []
var _bands: Array[MeshInstance3D] = []
var _strands: Array[MeshInstance3D] = []
var _coils: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _stars: MultiMeshInstance3D
var _bits: Array[Dictionary] = []
var _dice := RandomNumberGenerator.new()
var _spun: float = 0.0
var _shed: float = 0.0
var _done: Dictionary = {}
## 마법진의 지금 자리와 방향, 주문이 떠난 자리.
var _ring_at := Transform3D.IDENTITY
var _from := Vector3.ZERO


## host = 월드 원점에 놓인 노드. camera = 내가 거는 주문일 때 내 카메라.
static func cast(host: Node3D, who: PlayerView, whom: PlayerView, my_camera: Camera3D, hits_me: bool, small: bool) -> void:
	var spell: Node3D = (load("res://game/match/cast/spell.gd") as GDScript).new()
	spell.name = "Spell"
	spell.user = who
	spell.victim = whom
	spell.camera = my_camera
	spell.on_me = hits_me
	spell.quiet = small
	spell._me = who == whom
	host.add_child(spell)


## 셰이더와 모양을 미리 만든다(card_world.gd prewarm_step) — 안 하면 처음 쓰는 순간 화면이 멈춘다. 남은 것이 있으면 true.
static func prewarm_step(host: Node) -> bool:
	if host == null or not host.is_inside_tree() or _warmed >= 3: return false
	_warmed += 1
	var piece: Node3D = [_ring.bind(0), _strand.bind(VIOLET), _star_field][_warmed - 1].call()
	host.add_child(piece)
	piece.position = Vector3(0.0, -80.0, 0.0)
	piece.get_tree().create_timer(0.2).timeout.connect(piece.queue_free)
	return true


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_dice.randomize()
	_live = CastFx.lively()
	for part in range(3):
		_rings.append(_ring(part))
		_bands.append(_ring(part))
	for index in range(TINTS.size()):
		if not _me: _strands.append(_strand(TINTS[index]))
		_coils.append(_strand(TINTS[index]))
	for piece: Node3D in _rings + _bands + _strands + _coils:
		piece.visible = false
		add_child(piece)
	_stars = _star_field()
	add_child(_stars)
	if _live and not quiet:
		_light = OmniLight3D.new()
		_light.light_color = VIOLET.lerp(Color.WHITE, 0.22)
		_light.omni_range = LIGHT_REACH
		_light.light_energy = 0.0
		add_child(_light)


func _process(delta: float) -> void:
	_t += delta
	var viewer: Camera3D = get_viewport().get_camera_3d()
	if viewer == null or not is_instance_valid(user) or not is_instance_valid(victim) or _t > CardMotion.HEX_HIT + AFTER:
		queue_free()
		return
	if _t < CardMotion.HEX_WAND: return
	if _once("wand"):
		_sound("pop", _wand(), -6.0, 1.5)
		_burst(_wand(), 9, 0.9, 0.020)
	_step_circle(viewer, delta)
	if _t >= CardMotion.HEX_GO: _step_flight(viewer, delta)
	if _t >= CardMotion.HEX_HIT: _step_head(viewer, _t - CardMotion.HEX_HIT)
	_step_light(viewer)
	_step_stars(delta)


func _once(beat: String) -> bool:
	if _done.has(beat): return false
	_done[beat] = true
	return true


func _sound(kind: String, at: Vector3, volume: float, pitch: float) -> void:
	if camera != null or on_me: Sfx.play(self, kind, volume - 3.0, pitch, Preferences.BUS_GAME)
	else: Sfx.play_at(get_parent(), kind, at, volume, pitch)


## 지팡이 끝. 아직 손에 안 잡혔으면 손 위.
func _wand() -> Vector3:
	if camera != null: return camera.to_global(MY_RING_AIMING if quiet else Vector3(0.14, -0.05, -0.75))
	var tip: Vector3 = user.wand_tip()
	return tip if tip.is_finite() else user.lead_hand_at() + Vector3.UP * 0.3


# ─────────────── 마법진 ───────────────

## 마법진이 설 자리: 원점 = 가운데, z = 판이 보는 쪽, 크기 = 테 반지름.
func _ring_spot(viewer: Camera3D) -> Transform3D:
	if camera != null:
		var at: Vector3 = MY_RING_AIMING if quiet else MY_RING
		var wide: float = MY_RADIUS_AIMING if quiet else MY_RADIUS
		return camera.global_transform.orthonormalized() * Transform3D(Basis.from_scale(Vector3.ONE * wide), at)
	var body: Basis = user.body_basis()
	var size: float = CardMotion.HEX_RADIUS * user.body_scale * (0.8 if quiet else 1.0)
	var middle: Vector3 = user.body_point(CardMotion.HEX_CROWN if _me else CardMotion.HEX_RING)
	# 옆에서 보면 판이 선 하나로 보인다 → 보는 사람 쪽으로 조금 돌려 세운다(보는 화면마다 다르다).
	var normal: Vector3 = body.y if _me else body.z
	var toward: Vector3 = (viewer.global_position - middle).normalized()
	normal = normal.slerp(toward * (1.0 if toward.dot(normal) >= 0.0 else -1.0), 0.30 if _me else 0.42).normalized()
	var right: Vector3 = (-body.z if _me else body.y).cross(normal).normalized()
	return Transform3D(Basis(right, normal.cross(right), normal) * Basis.from_scale(Vector3.ONE * size), middle)


func _step_circle(viewer: Camera3D, delta: float) -> void:
	var gone: float = _t - CardMotion.HEX_GO
	if _t < CardMotion.HEX_DRAW.x or gone > 0.42:
		for ring in _rings: ring.visible = false
		return
	if _once("draw"): _sound("spell_draw", _wand(), 1.0, 1.0)
	var drawn: float = CardMotion.hex_drawn(_t) if _live else 1.0
	var full: float = _t - CardMotion.HEX_DRAW.y
	var spot: Transform3D = _ring_spot(viewer)
	if gone < 0.0: _ring_at = spot
	var wind: float = smoothstep(CardMotion.HEX_DRAW.y, CardMotion.HEX_GO, _t)
	_spun += delta * (1.0 + 9.0 * wind) if _live else 0.0
	# 떠나기 직전 살짝 오므렸다가 떠나는 순간 확 벌어진다. 나에게 걸면 그대로 몸을 지나 내려온다.
	var size: float = 1.0 - 0.14 * wind * float(gone < 0.0) + 0.10 * _bump(full / 0.16)
	var power: float = 1.0 + 0.9 * _bump(full / 0.22)
	var place: Transform3D = _ring_at
	if gone >= 0.0:
		var u: float = clampf(gone / 0.32, 0.0, 1.0)
		if _me and camera != null:
			# 눈을 지나가면 별이 화면을 덮는다 → 턱 밑으로 내려갔다가, 거기서 머리를 훑고 올라온다(_step_band).
			place.origin = _ring_at.origin.lerp(camera.to_global(MY_CHIN), u * u)
			size = lerpf(0.86, 1.25, u)
			power = 1.2 * (1.0 - smoothstep(0.55, 0.95, u))
		elif _me:
			place.origin = _ring_at.origin.lerp(_head(), u * u)
			size = lerpf(0.86, 1.05, u)
			power = 1.4 * (1.0 - smoothstep(0.75, 1.0, gone / 0.36))
		else:
			size = lerpf(0.86, 1.55, 1.0 - pow(1.0 - u, 3.0))
			power = 1.7 * pow(1.0 - u, 1.6)
	for part in range(3):
		var born: float = 1.0 if part == 0 else smoothstep(0.35 + 0.22 * part, 0.60 + 0.22 * part, drawn)
		var ring: MeshInstance3D = _rings[part]
		ring.visible = power > 0.01 and born > 0.0
		var grow: float = size * (1.0 if part == 0 else lerpf(0.55, 1.0, born))
		var lift := Vector3(0.0, 0.0, LAYER_GAP * (1.0 - part) * (1.0 + 1.6 * wind) * (0.45 if _me else 1.0))
		ring.global_transform = place * Transform3D(Basis(Vector3.BACK, -_spun * LAYER_SPIN[part]) * Basis.from_scale(Vector3.ONE * grow), lift)
		ring.set_instance_shader_parameter("drawn", drawn if part == 0 else 1.0)
		ring.set_instance_shader_parameter("power", power * born)
	if drawn < 1.0 and _live:
		_shed += delta * 46.0
		var turn: float = drawn * TAU
		var nib: Vector3 = _ring_at * Vector3(sin(turn), cos(turn), 0.0)
		while _shed >= 1.0:
			_shed -= 1.0
			_add_star(nib, _any_way() * 0.35 * _unit(), _dice.randf_range(0.30, 0.60), _dice.randf_range(0.010, 0.022) * _unit(), GOLD if _dice.randf() < 0.6 else PINK, 0.8)
	if full >= 0.0 and _once("full"): _burst(_ring_at.origin, 12, 1.1, 0.018, _ring_at.basis.x.length())


## 크기 단위: 방 안 1 · 내 화면은 눈앞이라 작다.
func _unit() -> float:
	return (0.62 if camera != null and _t < CardMotion.HEX_GO else 1.0) * (0.75 if quiet else 1.0)


# ─────────────── 날아가는 빛 ───────────────

func _head() -> Vector3:
	var viewer: Camera3D = get_viewport().get_camera_3d()
	return viewer.global_position if on_me else victim.head_center()


func _step_flight(viewer: Camera3D, delta: float) -> void:
	if _once("go"):
		_from = _ring_at.origin
		_sound("whoosh", _from, 0.0, 1.25)
		if _live and camera == null and not user.seated:
			CastFx.make(get_parent()).smoke(user.global_position + Vector3.UP * 0.05, 8, 0.095, 2.3, Color("fff3d6").lerp(VIOLET, 0.12), Vector3.ZERO, 1.0, 0.42)
	if _me: return
	var u: float = (_t - CardMotion.HEX_GO) / (CardMotion.HEX_HIT - CardMotion.HEX_GO)
	var goal: Vector3 = viewer.to_global(MY_FACE) if on_me else _head()
	var span: float = _from.distance_to(goal)
	# 머리는 닿는 때에 도착하고 꼬리는 조금 뒤에 따라 들어간다.
	var head: float = pow(clampf(u, 0.0, 1.0), 1.35) + maxf(u - 1.0, 0.0) * 1.5
	var middle: Vector3 = _from.lerp(goal, 0.5) + Vector3.UP * minf(0.16 * span, 0.42)
	for index in range(_strands.size()):
		var strand: MeshInstance3D = _strands[index]
		strand.visible = head < 1.62
		strand.set_instance_shader_parameter("from", _from)
		strand.set_instance_shader_parameter("to", goal)
		strand.set_instance_shader_parameter("bend", middle)
		strand.set_instance_shader_parameter("head", head - 0.03 * index)
		strand.set_instance_shader_parameter("tail", 0.60)
		strand.set_instance_shader_parameter("thick", (0.040 if index == 0 else 0.027) * (0.7 if quiet else 1.0) * (0.45 if on_me else 1.0))
		strand.set_instance_shader_parameter("swirl", _ring_at.basis.x.length() * 0.72)
		strand.set_instance_shader_parameter("turns", 1.6)
		strand.set_instance_shader_parameter("phase", TAU * index / _strands.size())
	if u < 1.0 and _live:
		_shed += delta * 60.0
		var at: Vector3 = _from.lerp(middle, head).lerp(middle.lerp(goal, head), head)
		while _shed >= 1.0:
			_shed -= 1.0
			_add_star(at + _any_way() * 0.07, _any_way() * 0.5, _dice.randf_range(0.35, 0.75), _dice.randf_range(0.012, 0.028) * _unit(), TINTS[_dice.randi() % 3], 1.1)


# ─────────────── 머리에 감기는 빛 ───────────────

func _step_head(viewer: Camera3D, t: float) -> void:
	var center: Vector3 = _head()
	var wide: float = maxf(victim.head_radius(), 0.175)
	if _once("hit"):
		_sound("spell_hit", center, 2.0, 1.0)
		if _live and not on_me: _burst(center, 14, 2.2, 0.026, wide)
	# 움직임 줄이기: 내 눈앞을 가로지르는 빛은 켜지 않는다.
	var u: float = t / COIL_SECONDS if _live or not on_me else 1.0
	for index in range(_coils.size()):
		var coil: MeshInstance3D = _coils[index]
		var head: float = u * 1.75 - 0.10 * index
		coil.visible = head > 0.0 and u < 1.0
		coil.set_instance_shader_parameter("coil", 1.0)
		coil.set_instance_shader_parameter("from", center)
		coil.set_instance_shader_parameter("to", Vector3(wide * 1.22, wide * 2.5, 0.0))
		coil.set_instance_shader_parameter("head", head)
		coil.set_instance_shader_parameter("tail", 0.70)
		coil.set_instance_shader_parameter("thick", (0.075 * wide * (1.0 if index == 0 else 0.7) + 0.006) * (0.30 if on_me else 1.0))
		coil.set_instance_shader_parameter("turns", 1.9)
		coil.set_instance_shader_parameter("phase", TAU * index / _coils.size() + _t * 3.0)
	_step_band(viewer, center, wide, u)
	for index in range(CardMotion.SWELLS.size()):
		if t < float(CardMotion.SWELLS[index][0]) or not _once("swell%d" % index): continue
		_sound("fin_grow", center, -3.0 + 1.5 * index, 0.92 + 0.20 * index)
		if _live and not on_me: _burst(center, 8 + 4 * index, 2.0 + 0.5 * index, 0.030, wide)
		if index == CardMotion.SWELLS.size() - 1: _finish(viewer, center, wide)


## 머리를 턱에서 정수리까지 훑고 올라가는 마법진.
func _step_band(viewer: Camera3D, center: Vector3, wide: float, u: float) -> void:
	var rise: float = smoothstep(0.0, 1.0, clampf(u, 0.0, 1.0))
	var power: float = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.78, 1.0, u)) * (0.72 if on_me else 1.15)
	var tilt := Basis(viewer.global_basis.x, 0.16)
	for part in range(2):
		var band: MeshInstance3D = _bands[part]
		band.visible = power > 0.01
		var size: float = wide * (1.75 - 0.25 * rise)
		band.global_transform = Transform3D(tilt * Basis(Vector3.UP, _spun * (1.0 - 1.7 * part) + _t * (2.0 - 3.6 * part)) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3.ONE * size),
			center + Vector3.UP * wide * (lerpf(-1.15, 1.35, rise) - 0.10 * part))
		band.set_instance_shader_parameter("power", power)


## 다 커졌다: 턱 밑에서 보랏빛 연기가 퍼지고, 별 몇 개가 머리 둘레를 돈다.
func _finish(viewer: Camera3D, center: Vector3, wide: float) -> void:
	if not _live or on_me: return
	var smoke: Color = Color("fff3d6").lerp(VIOLET, 0.42)
	var out: Vector3 = (viewer.global_position - center).normalized()
	CastFx.make(get_parent()).smoke(center - out * wide * 0.9 + Vector3.DOWN * wide * 0.3, 9, 0.105 * (0.75 if quiet else 1.0), 3.4, smoke, Vector3.ZERO, 0.0, 0.55,
		Basis(Vector3.UP.cross(out).normalized(), Vector3.UP, out))
	for index in range(ORBIT_STARS):
		_bits.append({"orbit": TAU * index / ORBIT_STARS, "age": -0.05 * index, "life": AFTER - float(CardMotion.SWELLS[-1][0]) - 0.35, "size": 0.034 if index % 2 == 0 else 0.022,
			"color": GOLD if index % 2 == 0 else PINK, "spin": _dice.randf_range(2.0, 4.0), "turn": _dice.randf() * TAU})


func _step_light(viewer: Camera3D) -> void:
	if _light == null: return
	var glow: float = 0.0
	if _t < CardMotion.HEX_GO:
		_light.global_position = _ring_at.origin if _t > CardMotion.HEX_DRAW.x else _wand()
		glow = 0.55 * smoothstep(CardMotion.HEX_WAND, CardMotion.HEX_DRAW.y, _t) + 0.8 * _bump((_t - CardMotion.HEX_DRAW.y) / 0.22)
	else:
		var u: float = clampf((_t - CardMotion.HEX_GO) / (CardMotion.HEX_HIT - CardMotion.HEX_GO), 0.0, 1.0)
		var center: Vector3 = _head()
		# 얼굴 앞 위에서 비춘다(머리 속에 두면 겉이 안 밝다).
		var front: Vector3 = center + (viewer.global_position - center).normalized() * 0.55 + Vector3.UP * 0.30
		_light.global_position = _ring_at.origin.lerp(front, u * u)
		var since: float = _t - CardMotion.HEX_HIT
		glow = 0.8 if since < 0.0 else 0.55 * (1.0 - smoothstep(0.5, 1.1, since))
		for step: Array in CardMotion.SWELLS:
			if since > float(step[0]): glow += 0.75 * exp(-(since - float(step[0])) * 9.0)
	_light.light_energy = LIGHT * glow * (0.35 if on_me or camera != null and _t < CardMotion.HEX_GO else 1.0)


# ─────────────── 별 조각 ───────────────

func _any_way() -> Vector3:
	return Vector3(_dice.randfn(), _dice.randfn(), _dice.randfn()).normalized()


func _burst(at: Vector3, count: int, force: float, size: float, off: float = 0.02) -> void:
	if not _live: return
	for index in range(count):
		var way: Vector3 = _any_way()
		_add_star(at + way * off * 0.9, way * force * _dice.randf_range(0.5, 1.2) * _unit(), _dice.randf_range(0.40, 0.85), size * _dice.randf_range(0.6, 1.3) * _unit(), TINTS[_dice.randi() % 3] if index % 2 == 0 else GOLD, 1.6)


func _add_star(at: Vector3, speed: Vector3, life: float, size: float, color: Color, fall: float) -> void:
	if _bits.size() >= STARS: return
	_bits.append({"at": at, "speed": speed, "age": 0.0, "life": life, "size": size, "color": color, "fall": fall, "spin": _dice.randf_range(-6.0, 6.0), "turn": _dice.randf() * TAU})


func _step_stars(delta: float) -> void:
	var center: Vector3 = _head()
	var wide: float = victim.head_radius()
	for index in range(_bits.size() - 1, -1, -1):
		var bit: Dictionary = _bits[index]
		bit.age = float(bit.age) + delta
		if float(bit.age) >= float(bit.life): _bits.remove_at(index)
	_stars.multimesh.visible_instance_count = _bits.size()
	for index in range(_bits.size()):
		var bit: Dictionary = _bits[index]
		var age: float = bit.age
		var u: float = clampf(age / float(bit.life), 0.0, 1.0)
		bit.turn = float(bit.turn) + float(bit.spin) * delta
		var size: float = float(bit.size) * smoothstep(0.0, 0.10, u) * (1.0 - smoothstep(0.55, 1.0, u)) * (0.78 + 0.22 * sin(age * 26.0 + index))
		if bit.has("orbit"):
			var a: float = float(bit.orbit) + age * 3.6
			bit.at = center + Vector3(cos(a) * wide * 1.35, wide * (0.55 + 0.16 * sin(a * 2.0)), sin(a) * wide * 1.35)
		else:
			bit.speed = (bit.speed as Vector3) * exp(-4.2 * delta) + Vector3.DOWN * float(bit.fall) * delta
			bit.at = (bit.at as Vector3) + (bit.speed as Vector3) * delta
		var turn := Basis(Vector3.UP, float(bit.turn)) * Basis(Vector3.BACK, float(bit.turn) * 0.4)
		_stars.multimesh.set_instance_transform(index, Transform3D(turn * Basis.from_scale(Vector3.ONE * maxf(size, 0.0002)), bit.at))
		_stars.multimesh.set_instance_color(index, (bit.color as Color).lerp(Color("fff3d6"), 0.35 * (1.0 - u)))


## 0 → 1 → 0 으로 한 번 튀는 값(u 가 0~1 밖이면 0).
static func _bump(u: float) -> float:
	return sin(clampf(u, 0.0, 1.0) * PI)


# ─────────────── 모양 ───────────────

static func _ring(part: int) -> MeshInstance3D:
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE * 2.0 * SPREAD
		_circle_look = ShaderMaterial.new()
		_circle_look.shader = CIRCLE
	var node: MeshInstance3D = _glow_piece(_quad, _circle_look)
	node.set_instance_shader_parameter("part", float(part))
	node.set_instance_shader_parameter("tint", [VIOLET, PINK, GOLD][part])
	return node


## 셰이더가 구부릴 곧은 관: x · y = 단면의 둘레, UV.x = 길이 방향(0 꼬리 ~ 1 머리).
static func _strand(tint: Color) -> MeshInstance3D:
	if _tube == null:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: int = 72
		var sides: int = 7
		for ring in range(rings + 1):
			for side in range(sides):
				var around := Vector2.from_angle(TAU * side / sides)
				surface.set_uv(Vector2(float(ring) / rings, 0.0))
				surface.set_normal(Vector3(around.x, around.y, 0.0))
				surface.add_vertex(Vector3(around.x, around.y, 0.0))
		for ring in range(rings):
			for side in range(sides):
				var a: int = ring * sides + side
				var b: int = ring * sides + (side + 1) % sides
				for corner: int in [a, b, a + sides, b, b + sides, a + sides]: surface.add_index(corner)
		_tube = surface.commit()
		# 자리는 셰이더가 정하므로 화면 밖 판정에 걸리지 않게 크게 잡는다.
		_tube.custom_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)
		_ribbon_look = ShaderMaterial.new()
		_ribbon_look.shader = RIBBON
	var node: MeshInstance3D = _glow_piece(_tube, _ribbon_look)
	node.set_instance_shader_parameter("tint", tint)
	return node


static func _glow_piece(mesh: Mesh, look: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## 입체 네 꼭지 별 묶음(색은 조각마다).
static func _star_field() -> MultiMeshInstance3D:
	if _star == null:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for face: float in [1.0, -1.0]:
			for k in range(8):
				var a: Vector2 = Vector2.from_angle(TAU * k / 8.0) * (1.0 if k % 2 == 0 else 0.24)
				var b: Vector2 = Vector2.from_angle(TAU * (k + 1) / 8.0) * (0.24 if k % 2 == 0 else 1.0)
				for corner: Vector3 in [Vector3(0.0, 0.0, 0.26 * face), Vector3(a.x, a.y, 0.0), Vector3(b.x, b.y, 0.0)]:
					surface.set_color(Color.WHITE * (1.0 if corner.z != 0.0 else 0.82))
					surface.add_vertex(corner)
		_star = surface.commit()
		_star_look = StandardMaterial3D.new()
		_star_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_star_look.vertex_color_use_as_albedo = true
		_star_look.albedo_color = Color(1.5, 1.5, 1.5)
		_star_look.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	node.multimesh.mesh = _star
	node.multimesh.instance_count = STARS
	node.multimesh.visible_instance_count = 0
	node.multimesh.custom_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)
	node.material_override = _star_look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
