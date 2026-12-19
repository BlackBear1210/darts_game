extends SceneTree
## [2026-12-18] 좌클릭을 누르고 있는 동안의 에임 흔들림(DartThrowController — 시안 A "숨쉬기" · 1배 · 조준점).
##   godot --headless --path . --script res://tests/test_aim_sway.gd
## 확인: 누르는 순간 0 에서 서서히 들어온다 · 과녁에서 최대 약 5cm(살짝) · 놓으면 흔들린 자리로 겨눈다 ·
##       놓은 뒤와 sway_enabled = false 면 흔들리지 않는다 · 누를 때마다 다른 길로 떠다닌다.

## 흔들림 각도 상한(라디안): 사인 진폭을 모두 더한 값.
const LIMIT_YAW: float = 0.0040
const LIMIT_PITCH: float = 0.0058
## 과녁(반지름 1 = 0.75m)에서 비켜나는 거리 상한: 투척선 뒤 7.7m 에서 약 0.0071 라디안 ≈ 5.5cm.
const LIMIT_ON_BOARD: float = 0.075

var _aims: Array[Vector2] = []


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, message: String) -> void:
	if not value:
		printerr("FAIL: ", message)
		quit(1)
		assert(value, message)


func _run() -> void:
	_check_curve()
	var game: GameView = await _start()
	var input: DartThrowController = game.throw_input
	input.set_process(false)
	input.enabled = true
	input.throw_requested.disconnect(game._on_throw_requested)
	input.throw_requested.connect(func(aim: Vector2, _timing: float) -> void: _aims.append(aim))
	var center: Vector2 = root.get_visible_rect().size * 0.5
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = center
	press.pressed = true
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false

	check(input.sway_offset() == Vector2.ZERO, "누르기 전에는 흔들리지 않는다")
	# 여러 번 눌렀다 놓으며: 흔들린 자리로 겨누고, 과녁에서 살짝만 비켜난다.
	var largest: float = 0.0
	var moved: int = 0
	for attempt in range(12):
		input._unhandled_input(press)
		check(input.sway_offset() == Vector2.ZERO, "누르는 순간에는 조준점이 그대로다")
		input._process(0.9 + attempt * 0.15)
		var offset: Vector2 = input.sway_offset()
		var want: Vector2 = input.aim_at(center + offset)
		var straight: Vector2 = input.aim_at(center)
		input._unhandled_input(release)
		check(_aims.size() == attempt + 1 and _aims[attempt].is_equal_approx(want), "놓으면 흔들린 조준점 자리로 겨눈다")
		check(input.sway_offset() == Vector2.ZERO, "놓은 뒤에는 흔들리지 않는다")
		largest = maxf(largest, want.distance_to(straight))
		if want.distance_to(straight) > 0.005: moved += 1
	check(largest <= LIMIT_ON_BOARD, "과녁에서 살짝만 비켜난다: %.3f" % largest)
	check(moved >= 6, "대부분 실제로 비켜난다: %d/12" % moved)
	# 끄면 흔들리지 않는다(정확한 자리에 꽂혀야 하는 시험용).
	input.sway_enabled = false
	input._unhandled_input(press)
	input._process(1.5)
	check(input.sway_offset() == Vector2.ZERO and input.aim_screen() == center, "꺼 두면 가운데 그대로")
	input._unhandled_input(release)
	check(_aims.back().is_equal_approx(input.aim_at(center)), "꺼 두면 가운데로 겨눈다")
	game.queue_free()
	await process_frame
	print("PASS: aim sway — fades in from 0, at most %.1fcm on the board, release aims where the reticle is, off after release and when disabled" % (largest * 75.0))
	quit()


## 흔들림 곡선만: 0 에서 시작 · 상한 안 · 서서히 들어옴 · 위상마다 다른 길.
func _check_curve() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var biggest := Vector2.ZERO
	for trial in range(200):
		var phase := PackedFloat32Array([random.randf() * TAU, random.randf() * TAU, random.randf() * TAU, random.randf() * TAU])
		check(DartThrowController.sway_angles(0.0, phase) == Vector2.ZERO, "누른 순간 흔들림 0")
		for step in range(40):
			var angles: Vector2 = DartThrowController.sway_angles(step * 0.1, phase)
			check(absf(angles.x) <= LIMIT_YAW + 0.00001 and absf(angles.y) <= LIMIT_PITCH + 0.00001, "흔들림이 상한 안")
			biggest = biggest.max(angles.abs())
	check(biggest.x > LIMIT_YAW * 0.7 and biggest.y > LIMIT_PITCH * 0.7, "상한 가까이까지는 움직인다: %s" % biggest)
	var phase := PackedFloat32Array([1.0, 2.0, 3.0, 4.0])
	var early: float = DartThrowController.sway_angles(0.05, phase).length()
	var full: Vector2 = DartThrowController.sway_angles(0.05, phase, 1.0) / smoothstep(0.0, DartThrowController.SWAY_FADE_IN, 0.05)
	check(early < full.length() * 0.2, "누른 직후에는 아주 작다")
	var other := PackedFloat32Array([4.0, 3.0, 2.0, 1.0])
	check(not DartThrowController.sway_angles(1.2, phase).is_equal_approx(DartThrowController.sway_angles(1.2, other)), "위상이 다르면 다른 길")
	check(DartThrowController.sway_angles(1.2, phase, 0.0) == Vector2.ZERO, "세기 0 이면 끈다")


func _start() -> GameView:
	var room := RoomState.new()
	room.match_id = 1
	room.add_player(1, "방장")
	room.add_player(2, "참가자")
	room.phase = RoomState.Phase.PLAYING
	var game: GameView = (load("res://game/game.tscn") as PackedScene).instantiate() as GameView
	root.add_child(game)
	game.configure(room, 1)
	game.controller.set_process(false)
	game.controller.state.phase = MatchState.Phase.AIMING
	await process_frame
	await process_frame
	game.set_process(false)
	# 과녁 가운데를 본다(투척선 뒤 눈 자리 — 실제 거리에서 비켜나는 cm 를 잰다).
	var eye := Vector3(0, PlayerView.EYE_HEIGHT, TableView.THROW_LINE_Z + 0.45)
	game.camera.global_position = eye
	game.camera.look_at(TableView.BOARD_CENTER)
	game.camera.fov = 65.0
	return game
