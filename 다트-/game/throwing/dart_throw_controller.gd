class_name DartThrowController
extends Node
## 로컬 투척 입력: 왼쪽 버튼 누르기(충전 시작) → 최대 충전 유지 → 놓기(throw_requested).
## 충전 중 오른쪽 버튼·포커스 이탈·비활성은 충전을 취소한다(왼쪽을 놓아도 발사하지 않는다).

signal throw_requested(aim: Vector2, timing: float)
signal charge_cancelled

var config: DartConfig = preload("res://game/dart/default_dart.tres")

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
## 조준점이 화면 가운데에서 벗어난 만큼(화면 높이의 비율). 수전증 카드가 매 프레임 바꾼다(GameView ← CardScreenEffects.aim_shake).
var jitter := Vector2.ZERO


## 지금 조준점이 있는 화면 자리(px). 조준 · 구역 고르기 · 조준점 그림이 모두 이 자리를 쓴다.
func aim_point() -> Vector2:
	var size: Vector2 = get_viewport().get_visible_rect().size
	return size * 0.5 + jitter * size.y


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
		aim = aim_at(aim_point())
		return
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	aim = aim_at(aim_point())
	if event.pressed:
		charging = true
		_held_seconds = 0.0
		timing = 0.0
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
