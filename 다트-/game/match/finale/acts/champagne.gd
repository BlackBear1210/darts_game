extends "res://game/match/finale/finale_act.gd"
## 샴페인 세례: 나머지가 병을 흔들다 한꺼번에 터뜨린다. 거품에 파묻힌 1등은 거품 수염을 단 할아버지가 되어 나온다.

const PROPS: Array[String] = ["rug", "champagne", "foam", "crown", "foam_beard", "foam_mound"]
const POP_AT: float = 2.0
const STOP_AT: float = 4.7
const WIPE_AT: float = 5.4
const DROPS: int = 150
const DROP_LIFE: float = 0.62
## 병 좌표: 주먹이 감싸는 병목 · 병 바닥(왼손이 받치는 곳). 병은 높이 0.38 · 지름 0.13 · 목 지름 0.06(art/props/finale/champagne.res).
const NECK := Vector3(0.0, 0.165, 0.0)
const BASE := Vector3(0.0, -0.152, 0.0)
## 흔들고 나서 한 모금 마시는 때.
const SWIG_AT: float = 4.85

var _foam := MultiMeshInstance3D.new()
var _bottles: Array[Node3D] = []
var _seeds := PackedFloat32Array()
var _mounds: Array[MeshInstance3D] = []


func enter() -> void:
	prop("rug", CENTER)
	for index in range(stars.size()):
		stars[index].stand(CENTER + Vector3(line_x(index, stars.size(), 0.8), 0.0, 0.0), FACE_CAMERA)
		stars[index].take_off(["hat"])
		stars[index].wear("head", Props.make("crown"), Transform3D(Basis(Vector3.BACK, 0.08), Vector3(-0.02, 1.71, -0.01)))
		_mounds.append(prop("foam_mound", stars[index].position, false))
	for index in range(crowd.size()):
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var at: Vector3 = CENTER + Vector3(side * (1.35 + 0.1 * index), 0.0, 0.45 - 0.75 * floorf(index / 2.0))
		crowd[index].stand(at, side * PI / 2.0 + side * 0.25)
		var bottle: MeshInstance3D = Props.make("champagne")
		# 오른손 큰 쥐기로 병목을 쥔다(병 축 = 엄지 쪽). 손가락 · 자리는 손 잡기 부품이 맞춘다.
		crowd[index].hold(0, bottle, NECK, Vector3.UP, true)
		_bottles.append(bottle)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = Props.mesh("foam")
	multi.instance_count = DROPS
	multi.visible_instance_count = 0
	_foam.multimesh = multi
	_foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_foam)
	for index in range(DROPS * 4):
		_seeds.append(rng.randf())


func play(t: float, _delta: float) -> void:
	var soaked: float = ramp(t, POP_AT + 0.2, STOP_AT)
	for index in range(stars.size()):
		stars[index].pose = func(p: RefCounted) -> void:
			var spray: float = ramp(t, POP_AT, POP_AT + 0.2) * (1.0 - ramp(t, STOP_AT, STOP_AT + 0.3))
			Poses.cheer(p, t, 0.05, (1.0 - ramp(t, POP_AT - 0.1, POP_AT + 0.1)) + ramp(t, WIPE_AT + 0.7, WIPE_AT + 1.0))
			# 두 손으로 막아 보지만 소용없다.
			Poses.hands(p, Vector3(0.20 + 0.05 * sin(t * 19.0), 1.55, -0.42), Vector3(0.20 - 0.05 * sin(t * 19.0), 1.48, -0.42), spray, Poses.OUT)
			p.head += Vector3(0.22, 0.22 * sin(t * 11.0), 0.0) * spray
			p.shrug += 0.2 * spray
			# 얼굴을 훑는다.
			var wipe: float = bump(t, STOP_AT + 0.2, WIPE_AT + 0.5)
			p.move_hand(0, Vector3(0.04, 1.56 - 0.24 * ramp(t, WIPE_AT - 0.2, WIPE_AT + 0.2), -0.27), wipe, Poses.OUT)
		_mounds[index].visible = soaked > 0.02
		_mounds[index].scale = Vector3(1.0, 1.15, 1.0) * lerpf(0.1, 1.0, soaked) * (1.0 + 0.03 * sin(t * 7.0))
	for index in range(crowd.size()):
		_pour(crowd[index], t, index)
	_spray(t)
	if cue("shake", t, 0.4): sound("fin_shake", CENTER, -7.0)
	if cue("pop", t, POP_AT):
		for index in range(maxi(1, crowd.size())):
			sound("fin_cork", CENTER + Vector3(1.0 - index, 1.2, 0.0), -1.0, 0.95 + 0.08 * index)
		sound("fin_spray", CENTER, -5.0)
		sound("fin_cheer", CENTER, -7.0)
		for bottle: Node3D in _bottles: burst("cork", bottle.global_position)
		burst("confetti", CENTER + Vector3.UP * 2.2)
	if cue("beard", t, WIPE_AT):
		for star: Actor in stars: star.wear("head", Props.make("foam_beard"))
		sound("fin_pick", CENTER, -7.0, 0.8)
	if cue("laugh", t, WIPE_AT + 0.3): sound("fin_laugh", CENTER, -7.0)
	var close: float = ramp(t, STOP_AT, WIPE_AT + 0.2)
	eye = Vector3(0.5 * sin(t * 0.4), lerpf(1.45, 1.55, close), lerpf(1.9, 0.75, close))
	look = CENTER + Vector3(0.0, lerpf(1.05, 1.28, close), 0.0)
	fov = 48.0


## 병 든 사람 하나: 두 손으로 흔든다 → 1등 얼굴을 겨눠 터뜨리고 이리저리 뿌린다 → 한 모금 마신다 → 병을 든 채 웃는다.
## 오른손은 병목을 쥐고(엄지 = 병 주둥이 쪽), 왼손은 병 바닥을 받친다. 손 자리는 손목 자리(몸 좌표 · 오른손 값)다.
func _pour(me: Actor, t: float, index: int) -> void:
	var star: Actor = stars[index % stars.size()]
	# 1등 얼굴이 내 몸 좌표에서 어디인가(병 축을 그쪽으로 눕힌다).
	var face: Vector3 = me.global_transform.affine_inverse() * (star.global_position + Vector3.UP * 1.45)
	var aim: Vector3 = (face - Vector3(0.10, 1.25, 0.0)).normalized()
	var ready: float = ramp(t, POP_AT - 0.45, POP_AT - 0.1)
	var spraying: float = ramp(t, POP_AT - 0.1, POP_AT + 0.1) * (1.0 - ramp(t, STOP_AT, STOP_AT + 0.35))
	var swig: float = bump(t, SWIG_AT, SWIG_AT + 1.1)
	var after: float = ramp(t, STOP_AT + 0.2, STOP_AT + 0.6)
	var shake_it: float = sin(t * 23.0 + index * 1.3) * (1.0 - ready)
	var sweep: float = 0.22 * sin(t * 3.4 + index) * spraying
	var both: float = 1.0 - after
	# 겨눌 때는 허리를 1등 쪽으로 돌린다 → 병이 몸 앞을 가로지르지 않는다. 손 자리와 병 축은 가슴을 따라 돈다.
	var facing: float = maxf(ready, spraying)
	var yaw: float = clampf(atan2(-aim.x, -aim.z), -1.1, 1.1) * facing
	aim = aim.rotated(Vector3.UP, -yaw)
	me.support(1, BASE, Vector3.UP, Vector3(0.45, -0.1, -1.0), both)
	me.pose = func(p: RefCounted) -> void:
		# 흔들기: 병을 가슴 앞에 세워 위아래로 세게 흔든다. 몸도 같이 들썩인다.
		var shake_at := Vector3(0.11, 1.16 + 0.065 * shake_it, -0.33)
		# 겨누기 · 뿌리기: 병을 1등 얼굴 쪽으로 눕혀 내밀고 좌우로 훑는다.
		var spray_at := Vector3(0.06 + 0.10 * sweep, 1.05, -0.44)
		var at: Vector3 = shake_at.lerp(spray_at, maxf(ready, spraying))
		# 마신 뒤에는 병을 허리 앞에 세워 든다. 한 모금: 병 주둥이를 입에 대고 병 바닥을 들어 올린다.
		at = at.lerp(Vector3(0.20, 1.00, -0.30), after).lerp(Vector3(0.08, 1.38, -0.30), swig)
		p.move_hand(0, at, 1.0, Poses.OUT)
		var axis: Vector3 = Vector3(-0.20, 1.0, -0.15).lerp(aim.rotated(Vector3.UP, sweep) + Vector3.UP * 0.80, maxf(ready, spraying))
		axis = axis.lerp(Vector3(-0.15, 1.0, -0.10), after).lerp(Vector3(-0.15, -0.35, 0.92), swig)
		p.turn_palm(0, axis, 1.0)
		p.tight = maxf(p.tight, 1.0 - ready)
		p.shift += Vector3(0.0, -0.02 + 0.012 * shake_it, 0.0) * (1.0 - ready)
		p.spine += Vector3(0.04 + 0.03 * shake_it, 0.0, 0.0) * (1.0 - ready) * both
		p.head += Vector3(0.10, 0.0, 0.0) * (1.0 - ready) * both
		p.feel("effort", 0.5 * (1.0 - ready) * both)
		p.feel("joy", maxf(ready, spraying) * (1.0 - after))
		p.chest += Vector3(-0.06, 0.0, 0.0) * spraying
		p.hips += Vector3(0.0, 0.25 * yaw, 0.0)
		p.spine += Vector3(0.0, 0.35 * yaw, 0.0)
		p.chest += Vector3(0.0, 0.40 * yaw, 0.0)
		p.head += Vector3(0.0, 0.15 * yaw, 0.0)
		# 왼손: 받치지 않을 때는 배를 잡고 웃는다.
		p.move_hand(1, Vector3(0.13, 1.03, -0.17), after, Poses.OUT)
		p.turn_palm(1, Vector3(-0.3, 1.0, 0.2), after)
		p.fingers(1, 0.2, after)
		Poses.laugh_body(p, t + index * 0.5, after * (1.0 - swig))
		p.head += Vector3(-0.30, 0.0, 0.0) * swig
		p.chest += Vector3(-0.10, 0.0, 0.0) * swig
		p.lids += 0.6 * swig


## 병 주둥이에서 얼굴까지 포물선으로 뿜는 거품. 알갱이 하나는 DROP_LIFE 초마다 다시 나온다.
func _spray(t: float) -> void:
	var on: bool = t > POP_AT and t < STOP_AT + DROP_LIFE and not _bottles.is_empty()
	_foam.multimesh.visible_instance_count = DROPS if on else 0
	if not on:
		return
	for index in range(DROPS):
		var bottle: Node3D = _bottles[index % _bottles.size()]
		var phase: float = t / DROP_LIFE + _seeds[index]
		var gone: float = fposmod(phase, 1.0)
		var born: float = t - gone * DROP_LIFE
		var from: Vector3 = bottle.global_transform * Vector3(0.0, 0.24, 0.0)
		var star: Actor = stars[index % stars.size()]
		var spread := Vector3(_seeds[index + DROPS] - 0.5, _seeds[index + DROPS * 2] - 0.5, _seeds[index + DROPS * 3] - 0.5)
		var to: Vector3 = star.global_position + Vector3(0.0, 1.35, 0.0) + spread * Vector3(0.7, 1.1, 0.7)
		var at: Vector3 = from.lerp(to, gone) + Vector3.UP * (0.34 * sin(PI * gone)) + spread * 0.25 * gone
		var size: float = lerpf(0.35, 1.5, gone) * (0.6 + 0.8 * _seeds[index]) if born > POP_AT and born < STOP_AT else 0.0
		_foam.multimesh.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * maxf(size, 0.001)), at))
