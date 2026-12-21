extends "res://game/match/finale/finale_act.gd"
## 헹가래: "하나, 둘, 셋!" 점점 높이 던지다 천장에 쿵. 떨어지는 동안 모두 딴청을 부린다. 아무도 안 받는다.

const PROPS: Array[String] = ["rug"]
## 던지는 시각과 그때 올라가는 높이(m).
const TOSS: Array[float] = [1.2, 2.35, 3.6]
const PEAK: Array[float] = [0.9, 1.6, 2.55]
const HOLD: float = 1.28
const LAND_AT: float = 5.15

var _spots: Array[Vector3] = []


func enter() -> void:
	prop("rug", CENTER)
	var ring: Array[Vector3] = [Vector3(-0.62, 0.0, 0.30), Vector3(0.62, 0.0, 0.30), Vector3(0.0, 0.0, -0.66)]
	if crowd.size() == 1: ring[0] = Vector3(0.0, 0.0, -0.45)
	for index in range(crowd.size()):
		_spots.append(CENTER + ring[index % ring.size()])


func play(t: float, _delta: float) -> void:
	var high: float = 0.0
	var arms: float = 0.0
	for step in range(TOSS.size()):
		var air: float = 2.0 * sqrt(2.0 * PEAK[step] / 9.8)
		if step == 2: air = LAND_AT - TOSS[2]
		var since: float = t - TOSS[step]
		if since > 0.0 and since < air:
			var gone: float = since / air
			high = PEAK[step] * 4.0 * gone * (1.0 - gone)
			if step == 2:
				# 천장에 닿아 잠깐 붙었다가 떨어진다.
				high = PEAK[2] * (1.0 - pow(1.0 - minf(gone / 0.36, 1.0), 2.0)) if gone < 0.55 else lerpf(PEAK[2], -HOLD + 0.12, pow((gone - 0.55) / 0.45, 2.0))
		arms = maxf(arms, bump(since, -0.10, 0.55))
	var leave: float = ramp(t, TOSS[2] + 0.35, TOSS[2] + 1.0)
	for index in range(stars.size()):
		_star(index, t, high)
	for index in range(crowd.size()):
		var spot: Vector3 = _spots[index]
		var out: Vector3 = (spot - CENTER).normalized()
		var face: float = atan2(out.x, out.z)
		crowd[index].stand(spot + out * 0.85 * leave, lerp_angle(face, face + (1.9 if index % 2 == 0 else -1.9), leave))
		crowd[index].pace = 0.4 * bump(t, TOSS[2] + 0.35, TOSS[2] + 1.0)
		crowd[index].pose = func(p: RefCounted) -> void:
			Poses.heave(p, arms, 1.0 - leave)
			var side: float = 1.0 if index % 2 == 0 else -1.0
			var peek: float = ramp(t, LAND_AT + 0.7, LAND_AT + 1.0)
			Poses.whistle(p, t + index * 0.7, side * (1.0 - 1.9 * peek), leave)
	_sounds(t)
	var up: float = ramp(t, 1.0, 1.7) * (1.0 - ramp(t, LAND_AT - 0.35, LAND_AT + 0.3))
	eye = Vector3(0.0, lerpf(1.45, 1.15, up), lerpf(1.7, 2.1, up))
	look = CENTER + Vector3(0.0, lerpf(1.10, 2.05, up) - 0.42 * ramp(t, LAND_AT, LAND_AT + 0.5), 0.0)
	fov = lerpf(48.0, 66.0, up)


func _star(index: int, t: float, high: float) -> void:
	var star: Actor = stars[index]
	var x: float = line_x(index, stars.size(), 0.5)
	if t < LAND_AT:
		# 하늘을 보고 누운 채 던져진다. 셋째 번에는 뒤집혀 배로 떨어진다.
		var flip: float = PI * ramp(t, TOSS[2] + 0.75, LAND_AT - 0.1)
		var lay := Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.RIGHT, PI / 2.0 + flip)
		star.hang(CENTER + Vector3(x, HOLD + high - 0.10 * bump(t, 0.7, 1.2), 0.0), lay)
		star.pose = func(p: RefCounted) -> void:
			var panic: float = ramp(t, TOSS[2] + 0.55, TOSS[2] + 0.8)
			Poses.cheer(p, t, 0.0, 1.0 - panic)
			Poses.kick(p, t * 0.6, 0.6)
			Poses.flail(p, t * 1.3, panic)
	elif not star.limp():
		star.drop(Vector3(0.3, -1.5, 0.6))


func _sounds(t: float) -> void:
	for step in range(TOSS.size()):
		if cue("heave%d" % step, t, TOSS[step] - 0.05):
			sound("fin_hey", CENTER, -3.0, 0.9 + 0.12 * step)
			sound("whoosh", CENTER, -4.0, 1.1 - 0.12 * step)
	if cue("roof", t, TOSS[2] + 0.55):
		sound("fin_bonk", CENTER + Vector3.UP * 4.0, 0.0, 0.8)
		burst("wood", CENTER + Vector3.UP * 4.4, Vector3.DOWN)
		shake(0.10)
	if cue("down", t, TOSS[2] + 0.85): sound("fin_fall", CENTER, -7.0, 1.3)
	if cue("whistle", t, TOSS[2] + 1.0): sound("fin_whistle_tune", CENTER, -8.0)
	if cue("land", t, LAND_AT):
		sound("fin_splat", CENTER, 0.0, 0.7)
		sound("fin_bonk", CENTER, -2.0, 0.6)
		burst("stars", CENTER + Vector3.UP * 0.3)
		shake(0.15)
	if cue("laugh", t, LAND_AT + 0.9): sound("fin_laugh", CENTER, -8.0)
