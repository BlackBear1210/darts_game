extends "res://game/match/finale/finale_act.gd"
## 거인: 1등이 천장까지 커져 쿵쿵 걸어 다니고 나머지는 도망 다니다 밟힌다. 우쭐대다 천장에 머리를 박고 콩알만 해진다.

const PROPS: Array[String] = ["crown"]
const GROW_AT: float = 0.6
const FULL: float = 2.35
const TINY: float = 0.30
const STEPS: Array[float] = [2.3, 3.0, 3.7, 4.4]
const BUMP_AT: float = 5.4

var _size: float = 1.0


func enter() -> void:
	for star: Actor in stars:
		star.take_off(["hat"])
		star.wear("head", Props.make("crown"), Transform3D(Basis(Vector3.BACK, 0.08), Vector3(-0.02, 1.71, -0.01)))


func play(t: float, _delta: float) -> void:
	# 세 번에 나눠 쑥쑥쑥 커진다.
	var grow: float = 0.0
	for step in range(3):
		var since: float = t - GROW_AT - step * 0.42
		grow += ramp(since, 0.0, 0.14) + 0.18 * wobble(since, 0.14, 20.0, 7.0)
		if cue("grow%d" % step, t, GROW_AT + step * 0.42): sound("fin_grow", CENTER, -4.0, 0.85 + 0.16 * step)
	_size = lerpf(1.0, FULL, grow / 3.0)
	var shrink: float = ramp(t, BUMP_AT + 0.35, BUMP_AT + 0.75)
	_size = lerpf(_size, TINY, shrink) * (1.0 + 0.16 * wobble(t, BUMP_AT + 0.75, 20.0, 6.0))
	for index in range(stars.size()):
		_star(index, t)
	for index in range(crowd.size()):
		_run(index, t)
	_sounds(t)
	var big: float = ramp(t, GROW_AT, GROW_AT + 1.2) * (1.0 - ramp(t, BUMP_AT + 0.3, BUMP_AT + 1.0))
	var small: float = ramp(t, BUMP_AT + 0.6, BUMP_AT + 1.2)
	# 테이블 의자가 가리지 않게 카메라는 테이블보다 앞(z 2.1 안쪽)에서 넓게 올려다본다.
	eye = Vector3(0.0, lerpf(1.35, 0.50, big) - 0.45 * small, lerpf(1.7, 2.1, big) - 0.7 * small)
	look = CENTER + Vector3(0.0, lerpf(1.05, 2.15, big) - 0.40 * small, 0.0)
	fov = lerpf(48.0, 76.0, big)


func _star(index: int, t: float) -> void:
	var star: Actor = stars[index]
	var x: float = line_x(index, stars.size(), 1.6)
	var stomp: float = 0.0
	var foot: int = 0
	for step in range(STEPS.size()):
		var up: float = bump(t, STEPS[step] - 0.42, STEPS[step])
		if up > stomp:
			stomp = up
			foot = step % 2
	var leap: float = bump(t, BUMP_AT - 0.35, BUMP_AT + 0.35)
	star.stand(CENTER + Vector3(x + 0.35 * sin(t * 2.24) * ramp(t, 1.9, 2.3) * (1.0 - ramp(t, 4.6, 5.0)), 0.36 * leap, -0.25 * ramp(t, GROW_AT, 1.8)), FACE_CAMERA)
	star.squash(_size * (1.0 - 0.18 * wobble(t, BUMP_AT, 22.0, 8.0)), _size)
	star.pose = func(p: RefCounted) -> void:
		var proud: float = ramp(t, GROW_AT, GROW_AT + 1.0) * (1.0 - ramp(t, BUMP_AT, BUMP_AT + 0.2))
		# 괴수처럼 두 팔을 들고 발을 구른다.
		Poses.hands(p, Vector3(0.52, 1.52 + 0.06 * sin(t * 4.0), -0.26), Vector3(0.52, 1.52 - 0.06 * sin(t * 4.0), -0.26), proud)
		p.chest += Vector3(-0.10, 0.0, 0.08 * sin(t * 4.4)) * proud
		p.head += Vector3(0.16, 0.0, 0.0) * proud
		p.lift += (Vector2(0.34, 0.0) if foot == 0 else Vector2(0.0, 0.34)) * stomp
		Poses.cheer(p, t, 0.0, bump(t, BUMP_AT - 0.45, BUMP_AT + 0.1))
		# 작아진 줄도 모르고 계속 우쭐댄다.
		var still: float = ramp(t, BUMP_AT + 1.0, BUMP_AT + 1.3)
		Poses.hands(p, Vector3(0.40, 1.02, 0.0), Vector3(0.40, 1.02, 0.0), still)
		p.chest += Vector3(-0.16, 0.0, 0.0) * still
		p.head += Vector3(-0.22, 0.0, 0.0) * still


func _run(index: int, t: float) -> void:
	var me: Actor = crowd[index]
	var over: float = ramp(t, BUMP_AT + 0.8, BUMP_AT + 1.5)
	var crushed: float = float(index == 0) * ramp(t, STEPS[2] - 0.02, STEPS[2] + 0.04) * (1.0 - ramp(t, STEPS[2] + 0.9, STEPS[2] + 1.1))
	# 거인 발밑에서 원을 그리며 도망 다닌다.
	var clock: float = clampf(t, 1.4, BUMP_AT + 0.5)
	if index == 0: clock = minf(clock, STEPS[2]) if t < STEPS[2] + 1.1 else clock - 1.1
	var angle: float = clock * 1.9 + TAU * index / maxf(crowd.size(), 1.0)
	var at := CENTER + Vector3(cos(angle) * 1.5, 0.0, 0.55 + sin(angle) * 0.62)
	var home := CENTER + Vector3((index - (crowd.size() - 1) * 0.5) * 0.85, 0.0, -0.62)
	# 처음에는 양옆에 서서 커지는 1등을 올려다본다.
	var side: float = -1.0 if index % 2 == 0 else 1.0
	at = (CENTER + Vector3(side * (1.25 + 0.6 * floorf(index / 2.0)), 0.0, 0.1)).lerp(at, ramp(t, 1.4, 1.9))
	var next := Vector3(-sin(angle) * 1.5, 0.0, cos(angle) * 0.62)
	var running: float = float(t > 1.4 and t < BUMP_AT + 0.5) * (1.0 - crushed)
	me.stand(at.lerp(home, over), lerp_angle(atan2(-next.x, -next.z), FACE_CAMERA, maxf(over, 1.0 - ramp(t, 1.2, 1.5))))
	me.squash(lerpf(1.0, 0.07, crushed) * (1.0 + 0.2 * wobble(t, STEPS[2] + 1.1, 18.0, 6.0) * float(index == 0)), lerpf(1.0, 1.7, crushed))
	me.pace = 0.95 * running
	me.pose = func(p: RefCounted) -> void:
		Poses.look_up(p, 1.0 - ramp(t, 1.2, 1.5))
		Poses.scared(p, t + index, (1.0 - ramp(t, 1.2, 1.5)) * 0.8)
		if running > 0.0:
			Poses.hands(p, Vector3(0.36, 1.84 + 0.05 * sin(t * 17.0), -0.10), Vector3(0.36, 1.84 - 0.05 * sin(t * 17.0), -0.10), running)
		# 콩알만 해진 1등을 내려다본다.
		p.hips += Vector3(0.42, 0.0, 0.0) * over
		p.head += Vector3(0.36, 0.0, 0.0) * over
		Poses.hands(p, Vector3(0.24, 0.82, -0.22), Vector3(0.24, 0.82, -0.22), over)
		p.spine += Vector3(0.03 * sin(t * 24.0), 0.0, 0.0) * over


func _sounds(t: float) -> void:
	for step in range(STEPS.size()):
		if cue("stomp%d" % step, t, STEPS[step]):
			sound("fin_stomp", stars[0].global_position, 1.0, 0.9 + 0.05 * (step % 2))
			shake(0.13)
	if cue("crush", t, STEPS[2]) and not crowd.is_empty(): sound("fin_squeak", crowd[0].global_position, -2.0)
	if cue("back", t, STEPS[2] + 1.0) and not crowd.is_empty(): sound("fin_spring", crowd[0].global_position, -6.0)
	if cue("bump", t, BUMP_AT):
		sound("fin_bonk", stars[0].global_position + Vector3.UP * 4.4, 1.0, 0.7)
		burst("wood", stars[0].global_position + Vector3.UP * 4.5, Vector3.DOWN)
		shake(0.18)
	if cue("shrink", t, BUMP_AT + 0.38): sound("fin_shrink", CENTER, -2.0)
	if cue("proud", t, BUMP_AT + 1.25): sound("squeak", CENTER, -7.0, 1.5)
	if cue("laugh", t, BUMP_AT + 1.4): sound("fin_laugh", CENTER, -7.0)
