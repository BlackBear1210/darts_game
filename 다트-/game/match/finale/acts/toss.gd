extends "res://game/match/finale/finale_act.gd"
## 헹가래: "하나, 둘, 셋!" 점점 높이 던지다 천장에 쿵. 떨어지는 동안 모두 딴청을 부린다. 아무도 안 받는다.

const PROPS: Array[String] = ["rug"]
## 던지는 시각과 그때 올라가는 높이(m).
const TOSS: Array[float] = [1.2, 2.35, 3.6]
const PEAK: Array[float] = [0.9, 1.6, 2.55]
const HOLD: float = 1.13
## 누운 1등의 등(엉덩이 뼈에서 등 쪽 살까지): 받치는 손이 여기 닿는다.
const BACK: float = 0.13
## 들어 올리기 전 한 번 내렸다 올리는 깊이.
const DIP: float = 0.10
const LAND_AT: float = 5.15

var _spots: Array[Vector3] = []


func enter() -> void:
	prop("rug", CENTER)
	# 1등은 X 축(화면 가로)을 따라 눕는다 → 받치는 사람은 몸 뒤쪽에 나란히 서서(어깨 · 엉덩이 · 허벅지 밑) 카메라 쪽을 본다.
	# 예전(±0.62, 0.30)에는 머리 · 발 끝 쪽에 서서 손은 허리 높이에 있고, 누운 몸이 그 사람들 머리를 뚫었다. 앞쪽에 세우면 등이 1등을 가린다.
	var ring: Array[Vector3] = [Vector3(-0.64, 0.0, -0.52), Vector3(0.64, 0.0, -0.52), Vector3(0.0, 0.0, -0.64)]
	if crowd.size() == 1: ring[0] = Vector3(0.0, 0.0, -0.54)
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
	# 다 던지고 나면: 팔을 내리고 → 몸을 돌려 두어 걸음 물러나며 → 뒷짐을 진다. 한꺼번에 하면 팔이 몸을 가로질러 휘둘린다.
	var leave: float = ramp(t, TOSS[2] + 0.35, LAND_AT + 0.25)
	var let_down: float = ramp(t, TOSS[2] + 0.35, TOSS[2] + 0.75)
	var clasp: float = ramp(t, TOSS[2] + 0.80, TOSS[2] + 1.35)
	for index in range(stars.size()):
		_star(index, t, high)
	var dip: float = DIP * bump(t, 0.7, 1.2)
	for index in range(crowd.size()):
		var spot: Vector3 = _spots[index]
		var out: Vector3 = (spot - CENTER).normalized()
		# 누운 몸(X 축)을 똑바로 본다.
		var face: float = PI if spot.z < CENTER.z else 0.0
		crowd[index].stand(spot + out * 0.74 * leave, lerp_angle(face, face + (1.9 if index % 2 == 0 else -1.9), leave))
		crowd[index].pose = func(p: RefCounted) -> void:
			Poses.heave(p, arms, 1.0 - let_down, HOLD - BACK - dip, absf(spot.z - CENTER.z) - 0.10)
			var side: float = 1.0 if index % 2 == 0 else -1.0
			var peek: float = ramp(t, LAND_AT + 0.7, LAND_AT + 1.0)
			Poses.whistle(p, t + index * 0.7, side * (1.0 - 1.9 * peek), clasp)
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
		star.hang(CENTER + Vector3(x, HOLD + high - DIP * bump(t, 0.7, 1.2), 0.0), lay)
		star.pose = func(p: RefCounted) -> void:
			var panic: float = ramp(t, TOSS[2] + 0.55, TOSS[2] + 0.8)
			# 누운 채 두 주먹을 하늘(몸 앞)로 내지르며 좋아한다. 머리 위로 뻗으면(환호 자세) 팔이 받치는 사람 머리를 쳤다.
			var joy: float = 1.0 - panic
			var pump: float = 0.06 * absf(sin(t * 6.5))
			p.chest += Vector3(-0.06, 0.0, 0.0) * joy
			p.head += Vector3(-0.10, 0.0, 0.08 * sin(t * 3.2)) * joy
			Poses.hands(p, Vector3(0.21, 1.30 + 0.5 * pump, -0.46 - pump), Vector3(0.21, 1.30 + 0.5 * pump, -0.46 - pump), joy)
			p.fingers(0, 0.95, joy)
			p.fingers(1, 0.95, joy)
			p.feel("laugh", joy)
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
