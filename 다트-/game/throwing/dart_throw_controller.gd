class_name DartThrowController
extends Node
## 로컬 투척 입력: 왼쪽 버튼 누르기(충전 시작) → 최대 충전 유지 → 놓기(throw_requested).
## 충전 중 오른쪽 버튼·포커스 이탈·비활성은 충전을 취소한다(왼쪽을 놓아도 발사하지 않는다).
##
## [2026-12-18 사용자 "좌클릭 누르고 있을 때 에임이 살짝씩 흔들리게 — 너무 심하게는 말고"] 시안 A "숨쉬기"(1배 · 조준점).
## 누르고 있는 동안 조준점이 천천히 위아래 · 좌우로 떠다닌다. 느려서 가운데로 올 때를 기다렸다 놓으면 맞는다(운보다 박자).
## 화면(카메라)은 그대로 두고 조준점 · 1인칭 손 · 실제 조준만 옮긴다 — 멀미가 없고, 화면을 흔드는 카드와도 구분된다.
## 규칙이라 '움직임 줄이기' 설정과 상관없이 같다. 비교 시안: 저장소 최상위 output/aim_sway_20261218/.

signal throw_requested(aim: Vector2, timing: float)
signal charge_cancelled

## 흔들림 세기 배율(0 = 끔). 1 일 때 최대 약 0.007 라디안 = 과녁에서 약 5cm · 1080p 화면에서 약 7px.
const SWAY_STRENGTH: float = 1.0
## 좌우 · 위아래 흔들림: (세기 라디안, 1초에 몇 번). 각각 사인 두 개를 더해 같은 길을 되풀이하지 않게 한다.
const SWAY_YAW: Array[Vector2] = [Vector2(0.0030, 0.27), Vector2(0.0010, 0.71)]
const SWAY_PITCH: Array[Vector2] = [Vector2(0.0046, 0.38), Vector2(0.0012, 0.93)]
## 누른 뒤 이만큼(초) 동안 흔들림이 0 → 1 로 들어온다(누르는 순간 조준점이 툭 튀지 않게).
const SWAY_FADE_IN: float = 0.35

var config: DartConfig = preload("res://game/dart/default_dart.tres")
## 끄면 흔들리지 않는다(정확한 자리에 꽂혀야 하는 시험용).
var sway_enabled: bool = true

var camera: Camera3D
var board: BoardView
var enabled: bool = false:
	set(value):
		enabled = value
		if not enabled:
			_cancel_charge()
			aim = Vector2.INF
## 과녁을 보고 있지 않아도 던질 수 있는가(2026-11-15 라운드당 다트: 손에 든 다트는 어디로든 던질 수 있다).
## 켜면 조준점이 없을 때(aim = Vector2.INF)도 throw_requested 를 보낸다 — 받는 쪽(GameView)이 "그냥 던지기"로 처리한다.
var free_aim: bool = false
var charging: bool = false
var timing: float = 0.0
var aim: Vector2 = Vector2.INF
var _held_seconds: float = 0.0
## 수전증 카드가 조준점을 흔든 만큼(화면 높이의 비율). 매 프레임 바뀐다(GameView ← CardScreenEffects.aim_shake).
var jitter := Vector2.ZERO
## 이번에 누를 때 뽑은 흔들림 위상(SWAY_YAW 다음 SWAY_PITCH 순서). 누를 때마다 다른 길로 떠다닌다.
var _sway_phase := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	_random.randomize()


## 누른 지 seconds 초 뒤 조준이 흔들린 각도(라디안). x = 오른쪽, y = 위.
static func sway_angles(seconds: float, phase: PackedFloat32Array, strength: float = SWAY_STRENGTH) -> Vector2:
	var angles := Vector2.ZERO
	for index in range(SWAY_YAW.size()):
		angles.x += SWAY_YAW[index].x * sin(TAU * SWAY_YAW[index].y * seconds + phase[index])
	for index in range(SWAY_PITCH.size()):
		angles.y += SWAY_PITCH[index].x * sin(TAU * SWAY_PITCH[index].y * seconds + phase[SWAY_YAW.size() + index])
	return angles * smoothstep(0.0, SWAY_FADE_IN, seconds) * strength


## 조준점이 화면 가운데에서 비켜난 양(화면 픽셀, 아래 = +y). 누르고 있지 않으면 0.
## 카메라 화각(충전 확대 · 망원경 카드 포함)으로 각도를 픽셀로 바꾼다 — 과녁 위에서 비켜나는 거리는 화각과 상관없이 같다.
func sway_offset() -> Vector2:
	if not charging or not sway_enabled or SWAY_STRENGTH <= 0.0 or camera == null:
		return Vector2.ZERO
	var angles: Vector2 = sway_angles(_held_seconds, _sway_phase)
	var focal: float = get_viewport().get_visible_rect().size.y * 0.5 / tan(deg_to_rad(camera.fov) * 0.5)
	return Vector2(tan(angles.x), -tan(angles.y)) * focal


## 조준점이 있는 화면 자리(가운데 + 당기는 동안 흔들림 + 수전증 카드). 조준 · 구역 고르기 · 조준점 그림이 모두 이 자리를 쓴다.
func aim_screen() -> Vector2:
	var size: Vector2 = get_viewport().get_visible_rect().size
	return size * 0.5 + sway_offset() + jitter * size.y


func _process(delta: float) -> void:
	if charging:
		_held_seconds += delta
		timing = minf(_held_seconds / config.charge_seconds, 1.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_charge()


func _input(event: InputEvent) -> void:
	if not enabled or not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and charging:
			_cancel_charge()
			charge_cancelled.emit()
			get_viewport().set_input_as_handled()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	# 시점 조작 중에는 중앙 HUD에 가로막히지 않고 누름·해제를 한 번씩 처리한다.
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_unhandled_input(event)
		get_viewport().set_input_as_handled()
	elif charging and not event.pressed:
		_unhandled_input(event)


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventMouseMotion:
		aim = aim_at(aim_screen())
		return
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	# 놓을 때는 아직 charging 이라 흔들린 자리로 겨눈다.
	aim = aim_at(aim_screen())
	if event.pressed:
		charging = true
		_held_seconds = 0.0
		timing = 0.0
		for index in range(_sway_phase.size()):
			_sway_phase[index] = _random.randf() * TAU
	elif charging:
		charging = false
		if aim.is_finite() or free_aim:
			throw_requested.emit(aim, timing)


func aim_at(screen: Vector2) -> Vector2:
	var origin: Vector3 = camera.project_ray_origin(screen)
	var direction: Vector3 = camera.project_ray_normal(screen)
	var normal: Vector3 = board.global_basis.z
	var divisor: float = normal.dot(direction)
	if absf(divisor) < 0.001:
		return Vector2.INF
	var distance: float = normal.dot(board.global_position - origin) / divisor
	if distance <= 0.0:
		return Vector2.INF
	var local: Vector3 = board.to_local(origin + direction * distance)
	var normalized_aim: Vector2 = Vector2(local.x, local.y) / BoardLayout.RADIUS
	return normalized_aim.clamp(Vector2(-20, -20), Vector2(20, 20))


func _cancel_charge() -> void:
	charging = false
	_held_seconds = 0.0
	timing = 0.0
