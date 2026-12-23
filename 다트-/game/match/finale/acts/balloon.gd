extends "res://game/match/finale/finale_act.gd"
## 풍선 인간: 펌프질에 배가 빵빵해져 천장까지 떠오르고, 누가 던진 다트에 바람이 빠지며 온 방을 날아다니다 바닥에 철퍼덕.

const PROPS: Array[String] = ["pump", "pump_handle"]
const STROKES: Array[float] = [0.7, 1.25, 1.75, 2.2, 2.6, 2.95, 3.25]
const FLOAT_AT: float = 3.7
const POKE_AT: float = 5.3
const LAND_AT: float = 7.1

var _pump: MeshInstance3D
var _handle: MeshInstance3D
var _hose: MeshInstance3D
var _path := Curve3D.new()


func enter() -> void:
	_pump = prop("pump", CENTER + Vector3(1.25, 0.0, 0.1))
	_handle = prop("pump_handle", _pump.position + Vector3(0.0, 0.62, 0.0))
	_hose = MeshInstance3D.new()
	add_child(_hose)
	var clay := Props.Clay.new()
	clay.tube(_hose_line(), [0.020], Color("c9983f"), Props.Clay.MATTE, false, 8)
	_hose.mesh = clay.commit()
	_hose.position = CENTER
	var points: Array[Vector3] = [Vector3(0.0, 3.55, -1.7), Vector3(-2.2, 2.7, -2.4), Vector3(-0.4, 1.3, -1.5), Vector3(2.0, 2.6, -2.0),
		Vector3(1.0, 1.0, -2.6), Vector3(-1.6, 2.4, -2.4), Vector3(0.0, 0.10, -1.1)]
	for index in range(points.size()):
		var way: Vector3 = (points[mini(index + 1, points.size() - 1)] - points[maxi(index - 1, 0)]) * 0.22
		_path.add_point(points[index], -way, way)
	seat_crowd(-0.9, 2.0)
	if not crowd.is_empty():
		crowd[0].stand(CENTER + Vector3(1.25, 0.0, -0.42), FACE_CAMERA)


## 펌프 아래에서 나와 바닥을 한 번 구불거리고 입으로 올라가는 호스.
func _hose_line() -> PackedVector3Array:
	var curve := Curve3D.new()
	for knot: Array in [[Vector3(1.25, 0.07, 0.14), Vector3(0.0, 0.0, 0.16)], [Vector3(0.98, 0.022, 0.52), Vector3(-0.20, 0.0, 0.04)],
			[Vector3(0.55, 0.022, 0.38), Vector3(-0.18, 0.0, 0.02)], [Vector3(0.26, 0.42, 0.50), Vector3(-0.03, 0.26, 0.03)],
			[Vector3(0.13, 1.08, 0.46), Vector3(-0.03, 0.18, -0.02)], [Vector3(0.0, 1.375, 0.24), Vector3(-0.02, 0.02, -0.10)]]:
		curve.add_point(knot[0], -knot[1], knot[1])
	return curve.tessellate_even_length(4, 0.06)


func play(t: float, _delta: float) -> void:
	var star: Actor = stars[0]
	var air: float = 0.0
	var pushed: float = 0.0
	for index in range(STROKES.size()):
		var since: float = t - STROKES[index]
		air += ramp(since, 0.0, 0.16)
		pushed = maxf(pushed, bump(since, -0.14, 0.26))
		if cue("pump%d" % index, t, STROKES[index]):
			sound("fin_pump", _pump.position, -5.0, 0.9 + 0.07 * index)
	air /= STROKES.size()
	_handle.position.y = _pump.position.y + 0.62 - 0.34 * pushed
	_hose.visible = t < FLOAT_AT
	var deflate: float = ramp(t, POKE_AT, LAND_AT - 0.2)
	star.puff = 1.0 + 1.25 * air * (1.0 - deflate) + 0.05 * wobble(t, STROKES[-1], 9.0, 1.2) * (1.0 - deflate)
	if t < POKE_AT:
		var up: float = ramp(t, FLOAT_AT, POKE_AT - 0.35)
		star.hang(CENTER + Vector3(0.10 * sin(t * 2.0) * up, Actor.MIDDLE + 2.15 * up + 0.05 * sin(t * 3.0) * up, 0.0),
			Basis(Vector3.UP, FACE_CAMERA) * Basis(Vector3.RIGHT, 0.10 * sin(t * 1.7) * up))
		star.pose = func(p: RefCounted) -> void:
			Poses.scared(p, t, 1.0 - ramp(t, 0.5, 1.0))
			_stuffed(p, t, air)
			Poses.kick(p, t * 0.45, up)
	elif t < LAND_AT:
		var gone: float = (t - POKE_AT) / (LAND_AT - POKE_AT)
		var at: Vector3 = _path.sample_baked(_path.get_baked_length() * pow(gone, 1.15), true)
		star.hang(at, Basis.from_euler(Vector3(t * 9.0, FACE_CAMERA + t * 6.0, t * 7.0)))
		star.pose = func(p: RefCounted) -> void: Poses.flail(p, t * 1.4)
	else:
		# 바람 빠진 풍선처럼 바닥에 납작하게.
		var since: float = t - LAND_AT
		star.transform = Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.RIGHT, PI / 2.0), Vector3(-0.95, 0.06, -1.1))
		star.shape = Transform3D(Basis.from_scale(Vector3(1.15, 1.05, 0.22 + 0.10 * wobble(since, 0.0, 22.0, 6.0))), Vector3.ZERO)
		star.pose = func(p: RefCounted) -> void:
			Poses.hands(p, Vector3(0.62, 1.40, 0.0), Vector3(0.62, 1.40, 0.0), 1.0)
			p.lift += Vector2(0.06, 0.0) * absf(sin(t * 5.0)) * ramp(since, 0.6, 0.8)
	_crowd(t, pushed)
	if cue("creak", t, 3.35): sound("fin_stretch", star.center(), -5.0)
	if cue("bump", t, POKE_AT - 0.45): sound("bounce", star.center(), -4.0, 0.7)
	if cue("throw", t, POKE_AT - 0.22): sound("whoosh", CENTER, -6.0)
	if cue("poke", t, POKE_AT):
		sound("fin_balloon", star.center(), -1.0)
		sound("fin_raspberry", star.center(), -2.0)
		burst("stars", star.center())
		shake(0.06)
	if cue("splat", t, LAND_AT):
		sound("fin_splat", star.center(), -2.0)
		shake(0.08)
	if cue("laugh", t, LAND_AT + 0.25) and not crowd.is_empty(): sound("fin_laugh", CENTER, -6.0)
	var rise: float = ramp(t, FLOAT_AT, FLOAT_AT + 0.9) - ramp(t, LAND_AT - 0.35, LAND_AT + 0.1)
	var flat: float = ramp(t, LAND_AT - 0.1, LAND_AT + 0.4)
	eye = Vector3(0.0, lerpf(1.45, 1.55, rise) + 0.25 * flat, lerpf(1.45, 2.1, rise) + 0.1 * flat)
	look = CENTER + Vector3(0.12 * (1.0 - rise), lerpf(1.12, 2.10, rise) - 0.75 * flat, 0.3 * flat)
	fov = lerpf(46.0, 62.0, rise)


## 배가 부를수록 팔이 옆으로 밀려나 버둥거린다.
func _stuffed(p: RefCounted, t: float, air: float) -> void:
	var stuck: float = ramp(air, 0.12, 0.6)
	var wave: float = 0.06 * sin(t * 13.0) * stuck
	Poses.hands(p, Vector3(0.74, 1.30 + wave, 0.02), Vector3(0.74, 1.30 - wave, 0.02), stuck)
	p.head += Vector3(-0.18, 0.12 * sin(t * 6.0), 0.0) * stuck
	p.shrug += 0.16 * stuck


func _crowd(t: float, pushed: float) -> void:
	for index in range(crowd.size()):
		var side: float = 1.0 if index == 0 or index % 2 == 1 else -1.0
		var laughing: float = ramp(t, POKE_AT + 0.2, POKE_AT + 0.6)
		crowd[index].pose = func(p: RefCounted) -> void:
			if index == 0 and t < FLOAT_AT:
				# 펌프질: 손잡이를 쥐고 온몸으로 누른다.
				p.shift += Vector3(0.0, -0.14 * pushed, -0.03)
				p.hips += Vector3(0.30 + 0.30 * pushed, 0.0, 0.0)
				p.spine += Vector3(0.12, 0.0, 0.0)
				Poses.hands(p, Vector3(0.17, 1.18 - 0.30 * pushed, -0.40), Vector3(0.17, 1.18 - 0.30 * pushed, -0.40), 1.0)
			elif index == crowd.size() - 1 and t > FLOAT_AT and t < POKE_AT + 0.2:
				# 다트를 뒤로 당겼다가 위로 던진다.
				var pull: float = ramp(t, FLOAT_AT + 0.5, FLOAT_AT + 0.9)
				var let_go: float = ramp(t, POKE_AT - 0.26, POKE_AT - 0.12)
				p.head += Vector3(-0.40, 0.0, 0.0)
				p.chest += Vector3(-0.10 * pull, 0.0, 0.0)
				p.move_hand(0, Vector3(0.30, 1.62, 0.05).lerp(Vector3(0.18, 1.92, -0.44), let_go), pull, Poses.OUT)
			else:
				Poses.look_up(p, bump(t, FLOAT_AT, POKE_AT + 0.6))
				Poses.jeer(p, t + index * 0.4, side, 1.0 - laughing)
				Poses.laugh(p, t + index * 0.5, laughing, index)
