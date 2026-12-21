extends "res://game/match/finale/finale_act.gd"
## 인간 다트: 대포에 거꾸로 꽂힌 꼴찌가 과녁으로 날아가 머리부터 박힌다. 다리만 버둥거리다 뽁 빠져 떨어진다. 점수는 0점.

const ScorePopup = preload("res://art/fx/score_popup.gd")
const PROPS: Array[String] = ["cannon", "cannon_wheels"]
const FIRE_AT: float = 2.9
const HIT_AT: float = 3.75
const PULL_AT: float = 6.5
## 바퀴 축 높이(cannon_wheels 모델의 바퀴 반지름).
const PIVOT := Vector3(0.0, 0.42, -0.7)
const BOARD := Vector3(0.0, 2.6, -10.72)

var _barrel: MeshInstance3D
var _wheels: MeshInstance3D


func enter() -> void:
	_barrel = prop("cannon", PIVOT)
	stars[0].take_off(["hat"])
	_wheels = prop("cannon_wheels", PIVOT)
	for index in range(crowd.size()):
		var side: float = -1.0 if index % 2 == 0 else 1.0
		crowd[index].stand(Vector3(side * (1.35 + 0.25 * index), 0.0, -0.4 - 0.5 * index), side * 0.6)


func play(t: float, _delta: float) -> void:
	var star: Actor = stars[0]
	var way: Vector3 = (BOARD - PIVOT).normalized()
	var tilt: float = lerpf(0.05, asin(way.y), ramp(t, 0.6, 1.8))
	var recoil: float = bump(t, FIRE_AT, FIRE_AT + 0.45)
	_barrel.transform = Transform3D(Basis(Vector3.RIGHT, tilt), PIVOT + Vector3(0.0, 0.10 * recoil, 0.35 * recoil))
	_wheels.position = PIVOT + Vector3(0.0, 0.0, 0.35 * recoil)
	if t < FIRE_AT:
		# 포구 밖으로 윗몸만 나와 허우적거린다(머리가 과녁 쪽).
		var aim := Basis(Vector3.RIGHT, tilt)
		var out: Vector3 = PIVOT + aim * Vector3(0.0, 0.0, -0.86 + 0.02 * sin(t * 25.0))
		star.hang(out, aim * Basis(Vector3.RIGHT, -PI / 2.0))
		# 엎드린 채 고개를 들어 겁먹은 얼굴이 보인다.
		star.head_back = 0.95
		star.pose = func(p: RefCounted) -> void:
			Poses.flail(p, t * (0.7 + 0.5 * ramp(t, 1.6, FIRE_AT)))
			p.lift = Vector2.ZERO
			p.narrow = 1.0
	elif t < HIT_AT:
		star.head_back = 0.0
		var gone: float = (t - FIRE_AT) / (HIT_AT - FIRE_AT)
		var from: Vector3 = PIVOT + way * 1.0
		var at: Vector3 = from.lerp(BOARD + Vector3(0.0, 0.0, 0.75), gone) + Vector3.UP * 0.25 * sin(PI * gone)
		star.hang(at, Basis(Vector3.RIGHT, -PI / 2.0 + 0.2 * (1.0 - gone)) * Basis(Vector3.UP, gone * 14.0))
		star.pose = func(p: RefCounted) -> void: Poses.dive(p)
	elif t < PULL_AT:
		var since: float = t - HIT_AT
		var quiver: float = 0.16 * wobble(since, 0.0, 34.0, 4.0)
		var tug: float = bump(since, 1.4, 1.8) + bump(since, 2.1, 2.5)
		star.hang(BOARD + Vector3(0.0, -0.05, 0.72 + 0.07 * tug), Basis(Vector3.RIGHT, -PI / 2.0 + quiver + 0.10 * sin(t * 6.0) * ramp(since, 0.8, 1.2)))
		star.pose = func(p: RefCounted) -> void:
			Poses.dive(p, 1.0 - ramp(since, 0.6, 0.9))
			Poses.kick(p, t, ramp(since, 0.7, 1.0))
			# 두 손으로 판을 밀며 빼 보려고 한다.
			Poses.hands(p, Vector3(0.42, 1.72, -0.10), Vector3(0.42, 1.72, -0.10), ramp(since, 0.7, 1.0))
	elif not star.limp():
		star.hang(BOARD + Vector3(0.0, -0.1, 1.0), Basis(Vector3.RIGHT, -PI / 2.0))
		if t > PULL_AT + 0.05:
			star.drop(Vector3(0.0, 0.6, 2.2))
	_crowd(t)
	_sounds(t, star)
	if t < FIRE_AT - 0.75:
		# 과녁 쪽에서 포구를 들여다본다. 겁먹은 얼굴과 뒤에서 귀를 막는 구경꾼이 같이 보인다.
		var close: float = ramp(t, 0.0, 2.2)
		eye = Vector3(lerpf(1.7, 1.15, close), lerpf(1.45, 1.30, close), lerpf(-4.4, -4.0, close))
		look = Vector3(0.0, 1.0, -1.35)
		fov = 46.0
	elif t < HIT_AT - 0.22:
		# 대포 뒤에서 과녁을 겨눈다.
		eye = Vector3(0.55, 2.05, 1.75)
		look = Vector3(0.0, 1.75, -6.0)
		fov = 46.0
	else:
		var after: float = ramp(t, PULL_AT, PULL_AT + 0.6)
		eye = Vector3(1.9, 2.1, -7.7)
		look = BOARD + Vector3(-0.1, lerpf(-0.1, -1.5, after), lerpf(0.5, 1.3, after))
		lit = Vector3(0.0, 0.0, BOARD.z + 1.0)
		fov = 50.0


func _crowd(t: float) -> void:
	for index in range(crowd.size()):
		crowd[index].pose = func(p: RefCounted) -> void:
			var over: float = ramp(t, HIT_AT, HIT_AT + 0.3)
			# 귀를 막고 기다린다.
			var plug: float = bump(t, 1.6, FIRE_AT + 0.7)
			p.shrug += 0.25 * plug
			p.head += Vector3(0.12, 0.0, 0.0) * plug
			Poses.hands(p, Vector3(0.17, 1.56, -0.02), Vector3(0.17, 1.56, -0.02), plug * (1.0 - over), Poses.OUT)
			Poses.cheer(p, t + index * 0.3, 0.08, over)


func _sounds(t: float, star: Actor) -> void:
	for index in range(3):
		if cue("count%d" % index, t, 0.9 + index * 0.6): sound("tick", PIVOT, -2.0, 0.7 + 0.12 * index)
	if cue("fuse", t, 0.8): sound("fin_fuse", PIVOT, -8.0)
	if cue("fire", t, FIRE_AT):
		sound("fin_cannon", PIVOT, 0.0)
		burst("explosion", PIVOT + (BOARD - PIVOT).normalized() * 1.0, BOARD - PIVOT)
		shake(0.16)
	if cue("fly", t, FIRE_AT + 0.08): sound("fin_scream", star.center(), -6.0, 1.15)
	if cue("hit", t, HIT_AT):
		sound("thunk", BOARD, 2.0, 0.6)
		sound("fin_bonk", BOARD, -2.0, 0.8)
		burst("wood", BOARD + Vector3(0.0, 0.0, 0.1), Vector3.BACK)
		shake(0.12)
	if cue("score", t, HIT_AT + 0.5): ScorePopup.spawn(self, BOARD + Vector3(0.0, 0.55, 0.1), 0.0, Vector3.BACK)
	if cue("tug1", t, HIT_AT + 1.45): sound("fin_stretch", BOARD, -7.0, 1.2)
	if cue("tug2", t, HIT_AT + 2.15): sound("fin_stretch", BOARD, -7.0, 1.35)
	if cue("out", t, PULL_AT):
		sound("fin_cork", BOARD, -2.0, 0.8)
		sound("fin_laugh", CENTER, -8.0)
	if cue("fall", t, PULL_AT + 0.75): sound("fin_splat", star.center(), -4.0, 0.8)
