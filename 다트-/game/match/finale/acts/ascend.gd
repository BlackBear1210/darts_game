extends "res://game/match/finale/finale_act.gd"
## 승천: 하늘에서 빛이 내려오고 1등이 날개를 달고 떠오른다. 모두 두 손 모아 우러러보는데 천장에 머리를 박고 떨어진다.

const PROPS: Array[String] = ["holy_beam", "halo", "wing"]
const RISE_AT: float = 1.3
const BUMP_AT: float = 5.0

var _beam: MeshInstance3D
var _wings: Array[Node3D] = []
var _halos: Array[MeshInstance3D] = []


func enter() -> void:
	_beam = prop("holy_beam", CENTER + Vector3.UP * 4.8)
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for star: Actor in stars:
		var halo: MeshInstance3D = Props.make("halo")
		star.take_off(["hat"])
		star.wear("head", halo)
		_halos.append(halo)
		for side: float in [-1.0, 1.0]:
			var wing: MeshInstance3D = Props.make("wing")
			star.wear("chest", wing, Transform3D(Basis.from_scale(Vector3(side, 1.0, 1.0)), Vector3(side * 0.07, 1.20, 0.17)))
			_wings.append(wing)
	for index in range(crowd.size()):
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var at := CENTER + Vector3(side * (1.35 + 0.35 * floorf(index / 2.0)), 0.0, 0.35 - 0.8 * floorf(index / 2.0))
		crowd[index].stand(at, side * PI / 2.0)


func play(t: float, _delta: float) -> void:
	var light: float = ramp(t, 0.2, 1.0) * (1.0 - ramp(t, BUMP_AT, BUMP_AT + 0.15))
	_beam.visible = light > 0.01
	_beam.scale = Vector3(light, 1.0, light)
	var flap: float = 0.35 * sin(t * 5.5) * ramp(t, RISE_AT - 0.2, RISE_AT + 0.3)
	for index in range(_wings.size()):
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var open: float = ramp(t, 0.7, 1.2)
		_wings[index].transform = Transform3D(Basis(Vector3.BACK, side * flap) * Basis.from_scale(Vector3(side * open, open, open).max(Vector3(-9.0, 0.01, 0.01)) if open > 0.02 else Vector3.ONE * 0.01), _wings[index].position)
	for index in range(stars.size()):
		_star(index, t)
	for index in range(crowd.size()):
		crowd[index].pose = func(p: RefCounted) -> void:
			var over: float = ramp(t, BUMP_AT + 0.7, BUMP_AT + 1.1)
			Poses.pray(p, t + index * 0.6, ramp(t, 0.5, 1.0) * (1.0 - over))
			Poses.look_up(p, 0.5 * ramp(t, RISE_AT, RISE_AT + 1.5) * (1.0 - over))
			# 어깨를 으쓱한다.
			p.shrug += 0.30 * over * absf(sin(t * 2.6))
			Poses.hands(p, Vector3(0.44, 1.08, -0.22), Vector3(0.44, 1.08, -0.22), over)
			p.head += Vector3(0.0, 0.25 * sin(t * 5.0), 0.0) * over
	if cue("light", t, 0.25): sound("fin_choir", CENTER + Vector3.UP * 3.0, -4.0)
	if cue("wing", t, 0.8): sound("fin_pick", CENTER, -8.0, 1.3)
	if cue("bump", t, BUMP_AT):
		sound("fin_bonk", CENTER + Vector3.UP * 4.4, 2.0, 0.75)
		burst("wood", CENTER + Vector3.UP * 4.5, Vector3.DOWN)
		burst("stars", CENTER + Vector3.UP * 4.0)
		shake(0.14)
	if cue("drop", t, BUMP_AT + 0.45): sound("fin_fall", CENTER, -6.0, 1.3)
	if cue("land", t, BUMP_AT + 1.05):
		sound("fin_splat", CENTER, -1.0, 0.7)
		shake(0.12)
	if cue("laugh", t, BUMP_AT + 1.4): sound("fin_laugh", CENTER, -7.0)
	var up: float = ramp(t, RISE_AT, BUMP_AT - 0.4) * (1.0 - ramp(t, BUMP_AT + 0.5, BUMP_AT + 1.1))
	eye = Vector3(0.0, lerpf(1.30, 1.05, up), lerpf(1.7, 2.1, up))
	look = CENTER + Vector3(0.0, lerpf(1.15, 2.25, up) - 0.55 * ramp(t, BUMP_AT + 0.6, BUMP_AT + 1.2), 0.0)
	fov = lerpf(48.0, 68.0, up)


func _star(index: int, t: float) -> void:
	var star: Actor = stars[index]
	var x: float = line_x(index, stars.size(), 1.1)
	if star.limp():
		return
	if t > BUMP_AT + 0.45:
		star.drop(Vector3(0.2, -0.5, 0.5))
		return
	var up: float = 2.72 * pow(clampf((t - RISE_AT) / (BUMP_AT - RISE_AT), 0.0, 1.0), 1.25)
	star.stand(CENTER + Vector3(x, up + 0.05 * sin(t * 2.2) * ramp(t, RISE_AT, RISE_AT + 0.5) * float(t < BUMP_AT), 0.0), FACE_CAMERA)
	star.squash(1.0 - 0.22 * bump(t, BUMP_AT, BUMP_AT + 0.4), 1.0 + 0.12 * bump(t, BUMP_AT, BUMP_AT + 0.4))
	star.pose = func(p: RefCounted) -> void:
		var hurt: float = ramp(t, BUMP_AT, BUMP_AT + 0.06)
		Poses.rise(p, t, ramp(t, 0.5, 1.2) * (1.0 - hurt))
		p.drag += Vector3(0.0, 0.0, 0.10) * ramp(t, RISE_AT, RISE_AT + 0.6)
		p.head += Vector3(0.40, 0.0, 0.0) * hurt
		Poses.hands(p, Vector3(0.12, 1.86, -0.02), Vector3(0.12, 1.86, -0.02), hurt)
	# 고리가 삐뚤어진다.
	const RING := Vector3(0.0, 2.02, -0.03)
	var tilt := Basis(Vector3.BACK, 0.45 * ramp(t, BUMP_AT, BUMP_AT + 0.1))
	_halos[index].transform = Transform3D(tilt, RING - tilt * RING + Vector3(-0.05, -0.05, 0.0) * ramp(t, BUMP_AT, BUMP_AT + 0.1))
