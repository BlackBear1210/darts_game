class_name DartView
extends Node3D
## 날아가는 다트 1개. 방장이 확정한 시작점·착탄점·비행 시간으로 포물선을 재생만 한다(판정 근거 아님).
## 겉모습: 은색 촉 + 금색 몸통 + 깃(던진 사람 자리 색, paint()). 원점 = 촉 끝, 몸통은 +Z 쪽으로 뻗는다.
## 깃 모양은 실행할 때 dart.gd 가 만든다(스탠다드, 깃_디자인_2026-11-27).

const RoundKit = preload("res://art/pub/round_kit.gd")
const DartDress = preload("res://game/dart/dart_dress.gd")
const FLIGHT_HALF_WIDTH: float = 0.0375
const FLIGHT_LENGTH: float = 0.07
const FLIGHT_THICKNESS: float = 0.0015
const DEFAULT_FLIGHT_COLOR: Color = Color(1, 0.35, 0.06)

## 과녁에 꽂혔을 때 겉모습 배율. 과녁이 실제의 2.75배(TableView.BOARD_SCALE)라서 손 크기 다트는 판 위에서 너무 작다.
## 손을 떠날 때 1배 → 꽂힐 때 이 배율로 서서히 커진다(촉 끝 기준이라 착탄점은 그대로).
const LANDED_SCALE: float = 2.2
## 비행 중 깃 회전 속도(바퀴/초)와 꽂힌 뒤 떨림(진폭 라디안·초당 감쇠·각속도).
const SPIN_TURNS: float = 2.5
const WOBBLE_ANGLE: float = 0.16
const WOBBLE_DAMPING: float = 5.5
const WOBBLE_SPEED: float = 42.0
## 크기 카드("다트 크기 증가") 겉모습 배율. 날아가는 다트·손에 든 다트(FirstPersonArm.held_dart)가 같이 쓴다.
## 판정(겹친 면적)은 BoardChaos.LARGE_RADIUS 가 따로 정한다.
## [2026-12-19 사용자 "다트가 사람 팔보다 더 크게 보이고 그게 날아가게"] 자루 굵기는 큰 다트를 쥔 손가락에 맞아야 해서 그대로 두고,
## 몸통 길이와 깃을 키운 몸매(GIANT)를 따로 둔다. 남이 보는 손은 1인칭 손(0.52배)보다 크므로 배율도 그만큼 크다(LARGE_BODY_SIZE).
const LARGE_SIZE: float = 1.8
const LARGE_BODY_SIZE: float = 3.46
## 카드가 걸린 다트를 남이 볼 때의 배율(1인칭 손이 작은 만큼 = 1 / 0.52). 손이 큰 캐릭터라 원래 크기로는 걸린 카드가 안 보인다.
const DRESSED_BODY_SIZE: float = 1.92
## 카드 던지기: 손에 든 카드(가로 · 세로 m, 배율 전). 크기 증가까지 걸리면 LARGE_CARD 배.
const CARD_SIZE := Vector2(0.072, 0.104)
const LARGE_CARD: float = 1.5
## 큰 다트의 부품마다 [가운데 z, 굵기 배, 길이 배]. 깃은 [시작 z, 배율]. 쥐는 자리 = 자루 가운데(GRIP_AT / GIANT_GRIP_AT).
## 전체 길이 0.28 → 남이 보는 손에서 약 0.97m(팔 0.75m), 꽂혔을 때 약 1.1m.
const GIANT: Dictionary = {"Tip": [0.0175, 1.45, 1.75], "Barrel": [0.0825, 1.0, 1.9], "Shaft": [0.165, 1.3, 1.0]}
const GIANT_FLIGHT := Vector2(0.165, 1.7)
const GRIP_AT: float = 0.045
const GIANT_GRIP_AT: float = 0.0825
## 날아가 꽂히는 큰 다트의 배율(LANDED_SCALE 을 또 곱한다). 손에서 보이던 크기(launch_size)에서 비행 동안 부드럽게 바뀐다.
const LARGE_FLIGHT_SIZE: float = 1.8

## [힘 증가 카드 — 2026-11-17 밤 사용자 요청 "날아갈 때 다트 뒤로 바람을 표현해서 빠르게 날아가는 효과"]
## 깃 뒤에 깔때기 모양 원뿔 두 겹을 붙이고 줄무늬(바람 줄기)를 다트 → 꼬리 쪽으로 빠르게 흘린다.
## 던진 사람은 다트를 뒤에서 보므로 다트로 빨려 드는 속도선처럼, 옆에서 보면 바람 꼬리처럼 보인다.
## Visual 아래에 붙여 다트와 같이 커지고(LANDED_SCALE) 돈다. 꽂히면 WIND_FADE_SECONDS 동안 사라진다. 판정과 무관.
## [바깥 원뿔 길이, 깃 쪽 반지름, 꼬리 반지름, 줄기 수, 흐름 빠르기]
## 날아가며 Visual 이 LANDED_SCALE 까지 커지므로 실제 길이는 꽂힐 때 약 2배다.
## 카메라에 가까운 부분은 셰이더가 흐리게 한다 — 던진 사람 화면을 바람 띠가 덮지 않게(2026-11-17 밤 화면 확인).
const WIND_LAYERS: Array = [[0.6, 0.02, 0.05, 18.0, 2.6], [0.4, 0.008, 0.025, 11.0, 3.6]]
## 원뿔이 시작하는 자리(깃 가운데, Visual 기준 z).
const WIND_FROM: float = 0.12
const WIND_FADE_SECONDS: float = 0.25
const WIND_SHADER_CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(0.9, 0.97, 1.0, 1.0);
uniform float strength = 0.0;
uniform float streaks = 16.0;
uniform float speed = 3.0;
uniform float seed = 0.0;
float hash(float n) { return fract(sin(n * 12.9898 + seed * 78.233) * 43758.5453); }
void fragment() {
	float around = UV.x * streaks;
	float r = hash(floor(around));
	float across = abs(fract(around) - 0.5) * 2.0;
	float line = 1.0 - smoothstep(0.1, 0.4 + 0.25 * r, across);
	float run = fract(UV.y * (1.2 + r) - TIME * speed * (0.8 + 0.6 * r) + r);
	float dash = smoothstep(0.0, 0.12, run) * (1.0 - smoothstep(0.35, 0.9, run));
	float fade = smoothstep(0.0, 0.06, UV.y) * pow(1.0 - UV.y, 1.6);
	fade *= smoothstep(0.35, 1.0, -VERTEX.z);
	ALBEDO = tint.rgb;
	ALPHA = clamp(line * dash * fade * strength * (0.5 + 0.5 * r), 0.0, 1.0);
}
"""
static var _wind_shader: Shader
static var _flight_mesh: ArrayMesh

## 다트가 멈춘 순간(꽂힘 또는 벽·바닥). 과녁 흔들림·소리·가루 효과를 붙이는 곳(GameView, 로비 배경).
signal landed(at: Vector3, hit_board: bool)

@export var config: DartConfig = preload("res://game/dart/default_dart.tres")

@onready var _visual: Node3D = $Visual

var size_multiplier: float = 1.0
## 손을 떠나는 순간의 배율(음수 = size_multiplier 와 같다). 큰 다트가 손에서 덜컥 커지지 않게 한다.
var launch_size: float = -1.0
## 힘 증가 카드가 걸린 다트(fly 전에 정한다) — 바람 줄기를 단다.
var powered: bool = false
var _wind: Array[ShaderMaterial] = []
var velocity: Vector3 = Vector3.ZERO
var _start: Vector3 = Vector3.ZERO
var _initial_velocity: Vector3 = Vector3.ZERO
var _target: Vector3 = Vector3.ZERO
var _elapsed: float = 0.0
var _duration: float = 0.0
var _hit_board: bool = true
var _release_offset: Vector3 = Vector3.ZERO
## 꽂힌 뒤 지난 시간(음수 = 아직 날아가는 중).
var _stuck_age: float = -1.0
## 고무 다트(2026-11-21): 처음 닿은 뒤 이어 갈 구간들 [[도착점, 초], ...]. 비어 있으면 닿는 곳에 바로 꽂힌다.
var _hops: Array = []
var pierced := false
## 이 다트가 맞은 사람의 peer ID(0 = 사람에게 안 맞음). 몸에 맞은 다트는 꽂아 두지 않는다 — 몸은 움직이므로
## 그대로 두면 허공에 떠 있는 다트가 된다(2026-11-26 사용자 보고).
var victim_id: int = 0
## [2026-11-29 요청 ④·⑥] NPC(방해꾼 손님) 몸에 맞았으면 그 NPC 노드 경로(GameView 기준), 아니면 빈 글자.
## 맞은 다트는 그 NPC 뼈에 박혔다가 사라진다(game/dart/body_pin.gd).
var npc_victim: String = ""
var _bounced: bool = false
## [2026-12-15] 방장이 붙인 던짐 번호(MatchController._throw_serial)와 그 던짐의 몇 번째 다트인지(세 갈래 카드).
## 판정 결과(state.last_hit)가 오면 GameView 가 이 둘로 짝을 찾아 방장이 점수 준 자리에 다시 붙인다. 0 = 짝 없음(벌칙 · 그냥 던지기).
var throw_id: int = 0
var flight_index: int = 0
## 과녁 면에 꽂혔나 · 방장 결과로 자리를 바로잡았나(한 번만).
var on_face: bool = false
var board_settled: bool = false
## 걸린 카드의 겉모습(dart_dress.gd look) · 손에 든 다트의 깃 배율(1인칭 손은 줄여 든다).
var flight_scale: float = 1.0
var _look: Dictionary = {}
var _dress: DartDress
var _rest: Dictionary = {}


func _ready() -> void:
	if _flight_mesh == null:
		_flight_mesh = _make_flight_mesh()
	($Visual/FlightHorizontal as MeshInstance3D).mesh = _flight_mesh
	($Visual/FlightVertical as MeshInstance3D).mesh = _flight_mesh
	for part: Node in _visual.get_children():
		_rest[str(part.name)] = (part as Node3D).transform
	_shape(false)
	set_physics_process(false)
	set_process(false)


## 카드가 걸린 다트의 겉모습을 입힌다(looks = DartDress.look). 같은 모습이면 아무것도 하지 않는다.
func wear(looks: Dictionary) -> void:
	if looks == _look:
		return
	_look = looks.duplicate()
	if _dress != null:
		_visual.remove_child(_dress)
		_dress.queue_free()
		_dress = null
	var giant: bool = _look.has("large")
	_shape(giant)
	for part: String in _rest:
		(_visual.get_node(part) as Node3D).visible = not _look.has("card") and not (part == "Tip" and _look.has("pierce"))
	if _look.is_empty() or (giant and _look.size() == 1):
		return
	_dress = DartDress.new()
	_dress.name = "Dress"
	_dress.front = 0.035 if giant else 0.02
	_dress.grip = grip_at()
	_dress.tail = 0.225 if giant else 0.135
	_dress.bulk = 1.45 if giant else 1.0
	_dress.flying = is_physics_processing()
	_visual.add_child(_dress)
	_dress.build(_look, _twin)
	# 다트와 같은 렌더 층(내 몸은 내 1인칭 화면에서 안 보인다 — 거기 달린 부품도 같이 감춘다).
	var layer_mask: int = (_visual.get_node("Barrel") as VisualInstance3D).layers
	for part: Node in _dress.find_children("*", "VisualInstance3D", true, false):
		(part as VisualInstance3D).layers = layer_mask


## 깃만 줄여 든다(1인칭 손).
func set_flight_scale(value: float) -> void:
	flight_scale = value
	_shape(_look.has("large"))


## 남이 보는 손에 들린 크기(캐릭터 손은 1인칭 손보다 크다).
func body_size() -> float:
	if holds_card():
		return DRESSED_BODY_SIZE * (LARGE_CARD if _look.has("large") else 1.0)
	return LARGE_BODY_SIZE if _look.has("large") else (1.0 if _look.is_empty() else DRESSED_BODY_SIZE)


## 다트 대신 카드를 들었나(카드 던지기).
func holds_card() -> bool:
	return _look.has("card")


## 쥐는 자리(촉 끝에서 자루 가운데까지, 배율 전).
func grip_at() -> float:
	return GIANT_GRIP_AT if _look.has("large") else GRIP_AT


## 몸매: 보통 다트 ↔ 큰 다트. 깃에는 손에 든 다트의 깃 배율(flight_scale)도 곱한다.
func _shape(giant: bool) -> void:
	for part: String in _rest:
		var node := _visual.get_node(part) as Node3D
		var at: Transform3D = _rest[part]
		var grow := Vector3.ONE
		if part.begins_with("Flight"):
			grow *= flight_scale * (GIANT_FLIGHT.y if giant else 1.0)
			if giant:
				at.origin.z = GIANT_FLIGHT.x
		elif giant:
			var spec: Array = GIANT[part]
			at.origin.z = spec[0]
			grow = Vector3(spec[1], spec[2], spec[1])
		node.transform = at * Transform3D(Basis.from_scale(grow), Vector3.ZERO)


## 트리플 다트를 쥔 손의 옆 다트(몸통 · 촉 · 깃 그대로 베낀 것).
func _twin() -> Node3D:
	var copy := Node3D.new()
	for part: String in _rest:
		var piece := (_visual.get_node(part) as MeshInstance3D).duplicate() as MeshInstance3D
		piece.visible = true
		copy.add_child(piece)
	return copy


## 판 앞끝을 원점으로 두고 오른쪽 날개를 따라간 뒤 왼쪽으로 돌아온다.
static func _make_flight_mesh() -> ArrayMesh:
	var front_x: float = FLIGHT_HALF_WIDTH * 0.09
	var shoulder_y: float = FLIGHT_LENGTH * 0.56
	var points := PackedVector2Array([
		Vector2(front_x, 0), Vector2(FLIGHT_HALF_WIDTH, shoulder_y), Vector2(FLIGHT_HALF_WIDTH, FLIGHT_LENGTH),
		Vector2(-FLIGHT_HALF_WIDTH, FLIGHT_LENGTH), Vector2(-FLIGHT_HALF_WIDTH, shoulder_y), Vector2(-front_x, 0),
	])
	var radii := PackedFloat32Array([0, 0.004, 0.0015, 0.0015, 0.004, 0])
	var outline: PackedVector2Array = RoundKit.rounded_polygon(points, radii, 5)
	var mesh: ArrayMesh = RoundKit.panel_mesh("dart_standard_flight", outline, FLIGHT_THICKNESS)
	mesh.surface_set_material(0, _flight_material(DEFAULT_FLIGHT_COLOR))
	return mesh


static func _flight_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.55
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## 자리 색은 다트마다 덮어쓴다. 장면에 붙이기 전에 칠한 색도 유지한다.
func paint(color: Color) -> void:
	var material: StandardMaterial3D = _flight_material(color)
	for flight_name in ["FlightHorizontal", "FlightVertical"]:
		(get_node("Visual/" + flight_name) as MeshInstance3D).material_override = material
	# 트리플로 쥔 옆 다트도 같은 색이어야 한다.
	if _look.has("triple"):
		var again: Dictionary = _look
		_look = {}
		wear(again)


func fly(start: Vector3, target: Vector3, duration: float, hit_board: bool = true,
		release_offset: Vector3 = Vector3.ZERO) -> void:
	assert(duration > 0.0, "다트 비행 시간은 양수여야 합니다.")
	_start = start
	_target = target
	_duration = duration
	_hit_board = hit_board
	_elapsed = 0.0
	_initial_velocity = config.initial_velocity(start, target, duration)
	velocity = _initial_velocity
	global_position = start
	look_at(start + velocity, Vector3.UP)
	# 판정 원점은 유지하고 외형만 손에서 출발해 착탄점으로 합류시킨다.
	set_visual_start(global_position + global_basis * release_offset)
	_visual.scale = Vector3.ONE * _size_at(0.0)
	if powered and _wind.is_empty():
		_add_wind()
	if _dress != null:
		_dress.fly()
	_set_wind(0.0)
	set_physics_process(true)


## 비행 진행(0 = 손을 떠남, 1 = 꽂힘)에 따른 크기 카드 배율.
func _size_at(progress: float) -> float:
	return size_multiplier if launch_size < 0.0 else lerpf(launch_size, size_multiplier, progress)


## 로컬 화면의 다트 촉에서 출발한 외형이 비행 동안 판정 궤적에 합류한다.
func set_visual_start(at: Vector3) -> void:
	_release_offset = at - global_position
	_visual.global_position = at


## 날아가는 중에 착탄점이 바뀌었다(궤적 카드, MatchController.redirect_flight). 지금 자리·지금 시각에서 출발해
## 남은 시간 뒤 새 착탄점에 닿는 포물선으로 바꾼다. 경과 시간은 그대로라 커지기·깃 회전 연출이 끊기지 않는다.
func redirect(target: Vector3, remaining: float) -> void:
	if not is_physics_processing() or not _hit_board:
		return
	_hops.clear()
	var now: float = _elapsed
	var landing: float = now + remaining
	var gravity := Vector3.DOWN * config.gravity
	var from: Vector3 = global_position
	# position_at(시작, 속도, t) = 시작 + 속도·t + 중력·t²/2 가 t = now 에서 지금 자리, t = landing 에서 착탄점이 되게 푼다.
	_initial_velocity = (target - from - gravity * (landing * landing - now * now) * 0.5) / remaining
	_start = from - _initial_velocity * now - gravity * now * now * 0.5
	_target = target
	_duration = landing


## 고무 다트: fly 의 도착점에 닿으면 꽂히지 않고 바깥(via)으로 튕겨 나왔다가 seconds 뒤 target 에 꽂힌다.
## fly 다음에 부른다. 판정은 방장이 이미 끝냈다 — 겉모습만 두 구간 포물선으로 잇는다.
func bounce_via(via: Vector3, target: Vector3, seconds: float) -> void:
	var half: float = maxf(seconds * 0.5, 0.05)
	_hops = [[via, half], [target, half]]


func queue_hops(hops: Array) -> void:
	_hops = hops.duplicate(true)


func _next_hop() -> void:
	var hop: Array = _hops.pop_front()
	_bounced = true
	_start = global_position
	_target = hop[0]
	_duration = float(hop[1])
	_elapsed = 0.0
	_initial_velocity = config.initial_velocity(_start, _target, _duration)
	velocity = _initial_velocity
	_release_offset = Vector3.ZERO


func _physics_process(delta: float) -> void:
	_elapsed += delta
	var flight_time: float = minf(_elapsed, _duration) if _hit_board else _elapsed
	global_position = config.position_at(_start, _initial_velocity, flight_time)
	velocity = _initial_velocity + Vector3.DOWN * config.gravity * flight_time
	look_at(global_position + velocity, Vector3.UP)
	var progress := 1.0 if _bounced else minf(flight_time / _duration, 1.0)
	_visual.global_position = global_position + _release_offset * (1.0 - progress)
	_visual.scale = Vector3.ONE * lerpf(1.0, LANDED_SCALE, progress) * _size_at(progress)
	# 깃이 공기를 타며 몸통 축으로 돈다(손을 떠난 직후 빠르고 점점 느려진다).
	_visual.rotation.z = TAU * SPIN_TURNS * _duration * (1.0 - pow(1.0 - progress, 2.0)) * 0.5
	# 바람 줄기: 손을 떠나며 바로 켜지고, 빗나가 계속 날아가면 멈춘 뒤처럼 사라진다.
	_set_wind(minf(_elapsed / 0.06, 1.0) * clampf(1.0 - maxf(_elapsed - _duration, 0.0) / WIND_FADE_SECONDS, 0.0, 1.0))
	if _elapsed >= _duration:
		if _hit_board and not _hops.is_empty():
			_next_hop()
			return
		if _hit_board:
			global_position = _target
			velocity = Vector3.ZERO
			set_physics_process(false)
			if _dress != null:
				_dress.land()
			_stuck_age = 0.0
			set_process(true)
			landed.emit(_target, true)
		elif _elapsed >= _duration + config.miss_lifetime:
			queue_free()
		elif _stuck_age < 0.0:
			_stuck_age = 0.0
			landed.emit(global_position, false)


## 갈라진 과녁의 틈(보조판)에 꽂힌 0점 다트: 잠깐 떨다가 아래로 빠져 떨어져 사라진다(2026-11-28 사용자 요청
## "피자 분리 판정을 확실하게"). 그대로 두면 조각이 다시 모일 때 조각에 꽂힌 것처럼 보여 "틈이 아닌데 0점"으로 읽혔다.
const DROP_DELAY: float = 0.35
const DROP_SECONDS: float = 0.55
const DROP_DISTANCE: float = 0.9
func drop_out() -> void:
	var tween := create_tween()
	tween.tween_interval(DROP_DELAY)
	tween.tween_property(self, "global_position", global_position + Vector3.DOWN * DROP_DISTANCE, DROP_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(self, "rotation:x", rotation.x - 1.3, DROP_SECONDS)
	tween.parallel().tween_property(_visual, "scale", _visual.scale * 0.6, DROP_SECONDS)
	tween.tween_callback(queue_free)


## 꽂힌 직후: 촉 끝을 축으로 꼬리가 부르르 떤다(줄어드는 사인). 판정·위치는 바꾸지 않는다.
func _process(delta: float) -> void:
	_stuck_age += delta
	_set_wind(1.0 - _stuck_age / WIND_FADE_SECONDS)
	var fade := exp(-_stuck_age * WOBBLE_DAMPING)
	_visual.rotation.x = sin(_stuck_age * WOBBLE_SPEED) * WOBBLE_ANGLE * fade
	_visual.rotation.y = cos(_stuck_age * WOBBLE_SPEED * 0.8) * WOBBLE_ANGLE * 0.6 * fade
	if fade < 0.01:
		_visual.rotation.x = 0.0
		_visual.rotation.y = 0.0
		set_process(false)


## 바람 줄기 원뿔을 Visual 아래에 붙인다(WIND_LAYERS). 원뿔 위(+Y)가 깃 쪽, 아래가 꼬리(뒤 +Z)다.
func _add_wind() -> void:
	if _wind_shader == null:
		_wind_shader = Shader.new()
		_wind_shader.code = WIND_SHADER_CODE
	for index in range(WIND_LAYERS.size()):
		var layer: Array = WIND_LAYERS[index]
		var length: float = layer[0]
		var cone := CylinderMesh.new()
		cone.height = length
		cone.top_radius = layer[1]
		cone.bottom_radius = layer[2]
		cone.radial_segments = 24
		cone.rings = 1
		cone.cap_top = false
		cone.cap_bottom = false
		var material := ShaderMaterial.new()
		material.shader = _wind_shader
		material.set_shader_parameter("streaks", layer[3])
		material.set_shader_parameter("speed", layer[4])
		material.set_shader_parameter("seed", float(index) * 3.7)
		var mesh := MeshInstance3D.new()
		mesh.name = "DartAir%d" % index
		mesh.mesh = cone
		mesh.material_override = material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.rotation_degrees = Vector3(-90, 0, 0)
		mesh.position = Vector3(0, 0, WIND_FROM + length * 0.5)
		_visual.add_child(mesh)
		_wind.append(material)


## 바람 줄기 세기(0 = 안 보임). 다 사라지면 원뿔을 지운다.
func _set_wind(strength: float) -> void:
	if _wind.is_empty():
		return
	for material in _wind:
		material.set_shader_parameter("strength", clampf(strength, 0.0, 1.0))
	if strength <= 0.0 and _stuck_age >= 0.0:
		for index in range(_wind.size()):
			var mesh := _visual.get_node_or_null("DartAir%d" % index)
			if mesh != null: mesh.queue_free()
		_wind.clear()
