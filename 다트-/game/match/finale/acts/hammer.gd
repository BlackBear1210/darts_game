extends "res://game/match/finale/finale_act.gd"
## 뿅망치: 천장에서 가위팔을 타고 내려온 흰 장갑이 대형 뿅망치를 휘두른다. 만화처럼 몸이 세 번 바뀐다 — 바닥은 뚫지 않는다.
##   ① 위에서 쾅 → 떡처럼 납작해졌다가 용수철처럼 튕겨 일어난다
##   ② 살금살금 도망가는데 뒤에서 찰싹 → 종잇장이 되어 팔랑팔랑 떨어지고, 엄지를 불어 몸을 다시 부풀린다
##   ③ 위에서 뿅뿅뿅 → 칠 때마다 키가 줄어 땅딸보가 되고, 혹이 솟고 별이 돈다

const PROPS: Array[String] = ["hammer", "glove", "lattice", "shadow", "bump", "star3d"]
const SMASH_AT: float = 1.6
const POP_AT: float = 2.55
const SNEAK_AT: float = 2.9
const SLAP_AT: float = 4.0
const LIE_AT: float = 5.55
const BLOWS: Array[float] = [5.95, 6.25, 6.55]
const PUFF_AT: float = 6.8
const TAPS: Array[float] = [7.55, 7.83, 8.11]
## 연타를 맞을 때마다 남는 키(1 = 원래 키).
const FOLDED: Array[float] = [0.80, 0.62, 0.47]
const SWING: float = 0.10
## 뿅망치 모델 치수: 쥔 자리에서 머리까지 · 머리 가운데에서 때리는 면까지.
const REACH: float = 1.72
const FACE: float = 0.53
const TALL: float = 1.80
const CEILING: float = 4.8

var _hands: Array[Node3D] = []
var _arms: Array[MeshInstance3D] = []
var _shadows: Array[MeshInstance3D] = []
var _bumps: Array[MeshInstance3D] = []
var _stars: Array[Node3D] = []
var _wide: float = 1.5
var _yaw: float = 0.42


func enter() -> void:
	_wide = 1.5 if stars.size() < 3 else 1.7
	# 여럿이면 자루가 옆 사람에게 닿지 않게 손잡이를 뒤로 돌린다.
	if stars.size() > 1: _yaw = 1.25
	for index in range(stars.size()):
		var hand := Node3D.new()
		add_child(hand)
		hand.add_child(Props.make("hammer"))
		hand.add_child(Props.make("glove"))
		_hands.append(hand)
		_arms.append(prop("lattice"))
		_shadows.append(prop("shadow"))
		var bruise: MeshInstance3D = Props.make("bump")
		bruise.visible = false
		stars[index].take_off(["hat"])
		stars[index].wear("head", bruise, Transform3D(Basis(Vector3.BACK, -0.16), Vector3(0.05, 1.79, -0.03)))
		_bumps.append(bruise)
		_stars.append(null)
	seat_crowd(-1.0, 1.65 + 0.55 * (stars.size() - 1))


func play(t: float, _delta: float) -> void:
	for index in range(stars.size()):
		var mine: float = t - index * 0.14
		_star(index, mine)
		_swing(index, mine)
		_noise(index, mine)
	for index in range(crowd.size()):
		var side: float = -1.0 if index % 2 == 0 else 1.0
		crowd[index].pose = func(p: RefCounted) -> void:
			var hit: float = ramp(t, SMASH_AT, SMASH_AT + 0.3)
			Poses.jeer(p, t + index * 0.4, side, 1.0 - hit)
			Poses.laugh(p, t + index * 0.5, hit, index)
	if cue("laugh", t, SMASH_AT + 0.45) and not crowd.is_empty(): sound("fin_laugh", CENTER, -8.0)
	if cue("laugh2", t, TAPS[2] + 0.5) and not crowd.is_empty(): sound("fin_laugh", CENTER, -7.0)
	# 떡이 됐을 때는 위에서 얼굴을 내려다본다.
	var above: float = ramp(t, SMASH_AT + 0.12, SMASH_AT + 0.40) * (1.0 - ramp(t, POP_AT - 0.02, POP_AT + 0.25))
	var down: float = ramp(t, LIE_AT - 0.9, LIE_AT) * (1.0 - ramp(t, PUFF_AT, PUFF_AT + 0.4))
	var end: float = ramp(t, TAPS[2], TAPS[2] + 0.8)
	var chase: float = _sneak_x(t) * 0.6
	var back: float = 0.75 * (stars.size() - 1)
	eye = Vector3(chase, 1.60 + 0.35 * down - 0.35 * end, 1.75 - 0.35 * down - 0.55 * end + back).lerp(Vector3(0.0, 2.35 + 0.9 * back, -0.35 + 0.8 * back), above)
	look = CENTER + Vector3(chase + 0.10, 1.20 - 0.62 * down - 0.35 * end, 0.0).lerp(Vector3(0.0, 0.05, 0.08), above)
	fov = 43.0


func _sneak_x(t: float) -> float:
	return 0.62 * ramp(t, SNEAK_AT, SLAP_AT - 0.1) * (1.0 - ramp(t, PUFF_AT, PUFF_AT + 0.35))


func _star(index: int, t: float) -> void:
	var star: Actor = stars[index]
	var x: float = line_x(index, stars.size(), _wide) + _sneak_x(t)
	star.head_size = Vector3.ONE
	star.head_back = 0.0
	if t < SLAP_AT:
		_flat_star(star, index, t, x)
	elif t < PUFF_AT:
		_paper_star(star, t, x)
	else:
		_folded_star(star, index, t, x)


## ① 떡.
func _flat_star(star: Actor, index: int, t: float, x: float) -> void:
	var flat: float = ramp(t, SMASH_AT - 0.01, SMASH_AT + 0.04) * (1.0 - ramp(t, POP_AT, POP_AT + 0.10))
	var spring: float = wobble(t, POP_AT + 0.08, 17.0, 4.2)
	var jelly: float = wobble(t, SMASH_AT + 0.04, 26.0, 6.0) * flat
	star.stand(CENTER + Vector3(x, 0.10 * maxf(0.0, spring), 0.0), FACE_CAMERA - 1.05 * bump(t, SNEAK_AT - 0.1, SLAP_AT + 0.15))
	star.squash(lerpf(1.0 + 0.34 * spring, 0.09 + 0.03 * jelly, flat), lerpf(1.0 - 0.16 * spring, 1.75 + 0.10 * jelly, flat))
	star.head_back = 1.25 * flat
	var sneaking: float = ramp(t, SNEAK_AT, SNEAK_AT + 0.15) * (1.0 - ramp(t, SLAP_AT - 0.12, SLAP_AT))
	star.pose = func(p: RefCounted) -> void:
		var calm: float = 1.0 - ramp(t, SMASH_AT - 0.02, SMASH_AT)
		Poses.scared(p, t + index, calm)
		Poses.look_up(p, calm * 0.9)
		# 납작한 동안은 팔다리를 벌리고 얼굴은 천장을 본다 → 위에서 보면 표정이 남은 떡이다.
		Poses.hands(p, Vector3(0.66, 1.10, -0.10), Vector3(0.66, 1.10, -0.10), flat)
		p.lift += Vector2(0.05, 0.05) * flat
		# 까치발로 살금살금, 고개는 두리번.
		Poses.hands(p, Vector3(0.23, 1.22, -0.30), Vector3(0.23, 1.22, -0.30), sneaking, Poses.DOWN)
		p.shift += Vector3(0.0, -0.10, 0.0) * sneaking
		p.head += Vector3(0.0, 0.45 * sin(t * 5.5), 0.0) * sneaking
		p.shrug += 0.25 * sneaking


## ② 종잇장. 앞뒤로만 얇아져 카메라를 보고 팔랑거리다 바닥에 눕는다.
func _paper_star(star: Actor, t: float, x: float) -> void:
	var since: float = t - SLAP_AT
	var gone: float = clampf(since / (LIE_AT - SLAP_AT), 0.0, 1.0)
	var up: float = ramp(since, 0.0, 0.20)
	var fall: float = ramp(since, 0.22, LIE_AT - SLAP_AT)
	var sway: float = sin(since * 6.2) * (1.0 - fall) * up
	var stand_up := Basis(Vector3.UP, FACE_CAMERA)
	# 누운 자세: 머리는 화면 왼쪽, 얼굴은 천장.
	var laid := Basis(Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, -1.0, 0.0))
	var turn := Basis(stand_up.get_rotation_quaternion().slerp(laid.get_rotation_quaternion(), ramp(gone, 0.30, 1.0)))
	turn = Basis(Vector3.BACK, 0.42 * sway) * Basis(Vector3.RIGHT, 0.30 * sin(since * 4.1) * (1.0 - fall)) * turn
	var high: float = lerpf(Actor.MIDDLE + 0.62 * up, 0.05, fall) + 0.10 * absf(sway)
	star.hang(CENTER + Vector3(x + 0.34 * sway + 0.18 * fall, high, 0.55 * up), turn)
	var thick: float = 0.05
	for blow: float in BLOWS: thick += 0.10 * ramp(t, blow, blow + 0.08) + 0.05 * wobble(t, blow + 0.08, 30.0, 9.0) * float(t > blow)
	var spread: float = 1.0 + 0.12 * wobble(since, 0.0, 24.0, 7.0)
	star.shape = Transform3D(Basis.from_scale(Vector3(1.06 * spread, 1.04 * spread, maxf(thick, 0.03))), Vector3.ZERO)
	star.pose = func(p: RefCounted) -> void:
		var blow: float = ramp(t, LIE_AT + 0.05, LIE_AT + 0.28)
		Poses.hands(p, Vector3(0.62, 1.44 + 0.12 * sway, -0.05), Vector3(0.62, 1.44 - 0.12 * sway, -0.05), 1.0 - blow)
		p.lift += Vector2(0.06 + 0.05 * sway, 0.06 - 0.05 * sway) * (1.0 - blow)
		# 엄지를 물고 후 분다.
		p.move_hand(0, Vector3(0.03, 1.40, -0.26), blow, Poses.OUT)
		p.move_hand(1, Vector3(0.50, 0.95, -0.05), blow, Poses.OUT)


## ③ 땅딸보. 칠 때마다 몸이 접히고, 접힌 몸은 풀무처럼 삑삑거린다.
func _folded_star(star: Actor, index: int, t: float, x: float) -> void:
	var tall: float = 1.0
	var pleat: float = 0.0
	for tap in range(TAPS.size()):
		var gone: float = ramp(t, TAPS[tap] - 0.01, TAPS[tap] + 0.04)
		tall = lerpf(tall, FOLDED[tap] + 0.10 * wobble(t, TAPS[tap] + 0.04, 24.0, 6.0), gone)
		pleat = lerpf(pleat, (tap + 1) / 3.0, gone)
	# 풀무처럼 오르내리며 비틀비틀.
	var dizzy: float = ramp(t, TAPS[2] + 0.35, TAPS[2] + 0.7)
	tall += 0.13 * maxf(0.0, sin((t - TAPS[2]) * 7.0)) * dizzy
	var pop: float = 1.0 - ramp(t, PUFF_AT, PUFF_AT + 0.30)
	var spring: float = wobble(t, PUFF_AT + 0.05, 17.0, 5.0) * (1.0 - pleat)
	star.stand(CENTER + Vector3(x + 0.10 * sin(t * 3.5) * dizzy, 0.42 * bump(t, PUFF_AT, PUFF_AT + 0.38), 0.55 * pop), FACE_CAMERA + 0.35 * sin(t * 2.6) * dizzy)
	var wide: float = 1.0 - 0.13 * spring + 0.42 * pleat
	star.squash(tall + 0.26 * spring, wide)
	# 몸만 눌리고 얼굴은 제 크기로 남는다.
	star.head_size = Vector3(1.0 / wide, 0.88 / tall, 1.0 / wide).lerp(Vector3.ONE, 1.0 - pleat)
	var bruise: MeshInstance3D = _bumps[index]
	bruise.visible = t > TAPS[0] + 0.05
	bruise.scale = Vector3.ONE * (0.45 + 0.35 * ramp(t, TAPS[1], TAPS[1] + 0.08) + 0.45 * ramp(t, TAPS[2], TAPS[2] + 0.10) + 0.16 * wobble(t, TAPS[2] + 0.10, 18.0, 5.0))
	star.pose = func(p: RefCounted) -> void:
		var ready: float = ramp(t, PUFF_AT + 0.35, PUFF_AT + 0.5) * (1.0 - pleat)
		Poses.cheer(p, t, 0.0, bump(t, PUFF_AT, PUFF_AT + 0.55))
		Poses.look_up(p, ready)
		p.shrug += 0.3 * ready
		p.head += Vector3(0.0, 0.25 * sin(t * 3.4), 0.24 * cos(t * 3.4)) * dizzy
		# 납작해진 몸은 옆으로 1.4배 넓어진다 → 손을 몸 가까이 두고 팔꿈치를 굽혀 풀무처럼 안팎으로 펌프질한다(예전에는 팔이 일자로 뻗어 허수아비 같았다).
		var pump: float = sin(t * 7.0)
		Poses.hands(p, Vector3(0.30 + 0.07 * pump, 1.04 + 0.03 * pump, -0.22), Vector3(0.30 - 0.07 * pump, 1.04 - 0.03 * pump, -0.22), pleat)
		p.fingers(0, 0.55, pleat)
		p.fingers(1, 0.55, pleat)


## 뿅망치와 팔. 위에서 칠 때는 자루가 눕고, 뒤에서 칠 때는 자루가 서서 시계추처럼 돈다.
func _swing(index: int, t: float) -> void:
	var star: Actor = stars[index]
	var x: float = star.position.x
	var hand: Node3D = _hands[index]
	var angle: float = -1.15
	var top: float = TALL * star.shape.basis.get_scale().y + star.position.y
	for hit: float in [SMASH_AT, TAPS[0], TAPS[1], TAPS[2]]:
		var since: float = t - hit
		var rest: float = 0.34 if hit == SMASH_AT else 0.05
		var raised: float = -1.15 if hit == SMASH_AT or hit == TAPS[0] else -0.55
		if since > -SWING and since < rest: angle = lerpf(raised, 0.0, clampf(1.0 + since / SWING, 0.0, 1.0))
		elif since >= rest and since < rest + 0.35: angle = lerpf(0.0, -1.15 if hit == SMASH_AT or hit == TAPS[2] else -0.55, ramp(since, rest, rest + 0.13))
	var over := Basis(Vector3.UP, _yaw)
	var from_above := Transform3D(over * Basis(Vector3.BACK, angle), CENTER + Vector3(x, maxf(top, 0.0) + FACE + 0.02, 0.0) + over * Vector3(REACH, 0.0, 0.0))
	# 뒤에서: 자루가 위, 때리는 면은 카메라 쪽. 까치발로 쫓아가다 휘두른다.
	var pendulum: float = 1.42 + 0.08 * sin(t * 9.0)
	var slapped: float = t - SLAP_AT
	if slapped > -SWING: pendulum = lerpf(1.42, 0.0, clampf(1.0 + slapped / SWING, 0.0, 1.0)) - 0.10 * bump(slapped, 0.0, 0.2) + 1.42 * ramp(slapped, 0.15, 0.7)
	var chest_at := CENTER + Vector3(line_x(index, stars.size(), _wide) + _sneak_x(minf(t, SLAP_AT)), 1.14, -0.20 - FACE)
	var behind := Transform3D(Basis(Vector3.RIGHT, pendulum) * Basis(Vector3.UP, Vector3.FORWARD, Vector3.LEFT), chest_at + Vector3(0.0, REACH, 0.0))
	var swap: float = ramp(t, POP_AT + 0.05, POP_AT + 0.75) * (1.0 - ramp(t, SLAP_AT + 0.6, SLAP_AT + 1.5))
	hand.transform = from_above.interpolate_with(behind, swap)
	# 들어오고 나가기. 종이가 된 동안에는 화면 밖으로 물러나 가리지 않는다.
	var away: float = 1.0 - ramp(t, 0.35, 1.15) + ramp(t, SLAP_AT + 0.5, SLAP_AT + 1.2) * (1.0 - ramp(t, PUFF_AT + 0.05, PUFF_AT + 0.6)) + ramp(t, TAPS[2] + 0.35, TAPS[2] + 1.0)
	hand.position.y += 3.4 * away
	hand.visible = away < 0.98
	var arm: MeshInstance3D = _arms[index]
	arm.visible = hand.visible
	var cuff: Vector3 = hand.transform * Vector3(0.0, 0.70, 0.0)
	var roof := Vector3(cuff.x, CEILING, cuff.z - 0.25)
	var length: float = maxf(cuff.distance_to(roof), 0.12)
	arm.transform = Transform3D(Basis(Quaternion(Vector3.UP, cuff.direction_to(roof))) * Basis.from_scale(Vector3(1.5, length, 1.5)), cuff)
	var shadow: MeshInstance3D = _shadows[index]
	shadow.position = CENTER + Vector3(x, 0.0, 0.0)
	shadow.scale = Vector3.ONE * lerpf(0.5, 1.9, ramp(t, 0.4, SMASH_AT))
	shadow.visible = t > 0.4 and t < SMASH_AT + 0.02
	if _stars[index] != null and is_instance_valid(_stars[index]):
		_stars[index].position.y = top + 0.34


func _noise(index: int, t: float) -> void:
	var at: Vector3 = stars[index].global_position + Vector3.UP * 0.6
	if cue("smash%d" % index, t, SMASH_AT):
		_bonk(at, 1.0, 0.11)
		burst("stars", at, Vector3.UP)
	if cue("pop%d" % index, t, POP_AT): sound("fin_spring", at, -4.0)
	if index == 0:
		for step in range(4):
			if cue("tip%d" % step, t, SNEAK_AT + 0.15 + step * 0.27): sound("fin_step", at, -14.0, 1.7 + 0.1 * (step % 2))
	if cue("slap%d" % index, t, SLAP_AT):
		_bonk(at, 0.86, 0.12)
		burst("stars", at + Vector3.UP * 0.7, Vector3.BACK)
	if cue("flap%d" % index, t, SLAP_AT + 0.35): sound("fin_cloth", at, -10.0, 1.4)
	for blow in range(BLOWS.size()):
		if cue("blow%d_%d" % [index, blow], t, BLOWS[blow]): sound("fin_pump", at, -6.0, 1.0 + 0.14 * blow)
	if cue("puff%d" % index, t, PUFF_AT):
		sound("fin_cork", at, -5.0, 1.1)
		sound("fin_spring", at, -6.0, 1.15)
	for tap in range(TAPS.size()):
		if cue("tap%d_%d" % [index, tap], t, TAPS[tap]): _bonk(at, 1.1 + 0.12 * tap, 0.05)
	if cue("stun%d" % index, t, TAPS[2] + 0.05): _stars[index] = stars[index].stun(12.0)
	for step in range(3):
		if cue("wheeze%d_%d" % [index, step], t, TAPS[2] + 0.5 + step * 0.88): sound("fin_squeak", at, -9.0, 0.8 + 0.12 * step)


func _bonk(at: Vector3, pitch: float, jolt: float) -> void:
	sound("fin_squeak", at, -2.0, pitch)
	sound("fin_bonk", at, -3.0, pitch)
	shake(jolt)
