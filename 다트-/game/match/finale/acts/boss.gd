extends "res://game/match/finale/finale_act.gd"
## 형님 오셨습니까: 1등이 검은 안경을 쓰고 빨간 카펫을 걸어오면 나머지가 지나는 순서대로 허리를 접는다. 마지막에 카펫 끝에 걸려 엎어진다.

const PROPS: Array[String] = ["carpet", "shades", "crown"]
const FROM_Z: float = -6.6
const TO_Z: float = -1.15
const WALK_FROM: float = 0.5
const WALK_TO: float = 4.6
const TRIP_AT: float = 5.75

var _carpet: MeshInstance3D


func enter() -> void:
	_carpet = prop("carpet", Vector3(0.0, 0.0, 0.0))
	for star: Actor in stars:
		star.take_off(["eyes"])
		star.wear("head", Props.make("shades"))
	for index in range(crowd.size()):
		var side: float = -1.0 if index % 2 == 0 else 1.0
		crowd[index].stand(Vector3(side * 1.05, 0.0, -2.9 + 1.15 * floorf(index / 2.0) + 0.55 * (index % 2)), side * PI / 2.0)


func play(t: float, _delta: float) -> void:
	var gone: float = clampf((t - WALK_FROM) / (WALK_TO - WALK_FROM), 0.0, 1.0)
	# 처음과 끝만 부드럽고 가운데는 같은 빠르기로 걷는다.
	var walked: float = gone * gone * (3.0 - 2.0 * gone) * 0.35 + gone * 0.65
	for index in range(stars.size()):
		_star(index, t, walked)
	for index in range(crowd.size()):
		var me: Actor = crowd[index]
		var passing: float = lerpf(FROM_Z, TO_Z, walked)
		var deep: float = ramp(passing, me.position.z - 1.5, me.position.z - 0.7)
		var fallen: float = ramp(t, TRIP_AT + 0.35, TRIP_AT + 0.6)
		me.pose = func(p: RefCounted) -> void:
			var again: float = 0.12 * bump(t, 4.75, 5.35)
			Poses.bow(p, (deep + again) * (1.0 - 0.72 * fallen))
			# 엎어진 형님을 곁눈질하며 웃음을 참는다.
			p.head += Vector3(-0.35, 0.0, 0.0) * fallen
			p.spine += Vector3(0.03 * sin(t * 26.0), 0.0, 0.0) * fallen
			Poses.hands(p, Vector3(0.05, 1.42, -0.20), Vector3(0.20, 0.95, -0.10), fallen, Poses.DOWN)
	_sounds(t)
	var near: float = ramp(t, 3.0, WALK_TO)
	var down: float = ramp(t, TRIP_AT + 0.05, TRIP_AT + 0.5)
	eye = Vector3(0.0, lerpf(0.62, 1.10, near) + 0.70 * down, lerpf(1.3, 1.9, near) + 0.3 * down)
	look = Vector3(0.0, lerpf(1.25, 1.12, near) - 0.85 * down, lerpf(FROM_Z, TO_Z, walked) * 0.8 + 0.40 * down)
	fov = 46.0


func _star(index: int, t: float, walked: float) -> void:
	var star: Actor = stars[index]
	var x: float = line_x(index, stars.size(), 0.7)
	if star.limp():
		return
	if t > TRIP_AT + 0.10 and index == 0:
		star.drop(Vector3(0.0, 0.7, 0.7))
		return
	var trip: float = ramp(t, TRIP_AT, TRIP_AT + 0.1) * float(index == 0)
	star.stand(Vector3(x, 0.0, lerpf(FROM_Z, TO_Z, walked) + 0.22 * trip + 0.55 * ramp(t, TRIP_AT - 0.35, TRIP_AT)), FACE_CAMERA)
	star.pace = 0.46 if (t > WALK_FROM and t < WALK_TO) or (t > TRIP_AT - 0.35 and t < TRIP_AT) else 0.0
	star.pose = func(p: RefCounted) -> void:
		var swagger: float = 1.0 - ramp(t, WALK_TO, WALK_TO + 0.2)
		p.shift += Vector3(0.03 * sin(t * 6.4), 0.0, 0.0) * swagger
		p.chest += Vector3(-0.12, 0.12 * sin(t * 6.4), 0.06 * sin(t * 6.4))
		p.head += Vector3(-0.12, 0.18 * sin(t * 1.7) * swagger, 0.0)
		p.shrug += 0.05
		# 손을 들어 답한다.
		var greet: float = bump(t, WALK_TO + 0.1, TRIP_AT - 0.2)
		p.move_hand(0, Vector3(0.36, 1.62, -0.22), minf(greet * 1.6, 1.0), Poses.OUT)
		p.spine += Vector3(0.34, 0.0, 0.0) * trip


func _sounds(t: float) -> void:
	if cue("in", t, 0.1): sound("fin_boss", CENTER, -5.0)
	for step in range(9):
		if cue("step%d" % step, t, WALK_FROM + 0.25 + step * 0.45) and t < WALK_TO: sound("fin_step", stars[0].global_position, -9.0, 0.9 + 0.06 * (step % 2))
	for index in range(crowd.size()):
		if cue("bow%d" % index, t, WALK_FROM + 1.6 + index * 0.55): sound("fin_hey", crowd[index].global_position, -4.0, 0.92 + 0.07 * index)
	if cue("all", t, 4.8): sound("fin_hey", CENTER, 0.0, 0.85)
	if cue("trip", t, TRIP_AT): sound("fin_slip", stars[0].global_position, -3.0)
	if cue("fall", t, TRIP_AT + 0.42):
		sound("fin_bonk", stars[0].center(), 0.0, 0.7)
		shake(0.09)
	if cue("laugh", t, TRIP_AT + 0.8): sound("fin_laugh", CENTER, -10.0)
