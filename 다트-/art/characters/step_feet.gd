extends RefCounted
## [딛는 발 — 2026-12-22 사용자 "어정쩡한 걸음과 팔의 움직임이 너무 이상해"] 디자인 담당 소유. class_name 없이 preload 로 부른다.
##
## [왜] 벌칙 · 축하 장면은 몸을 밀어 옮기면서 걷기 클립을 아무 빠르기로 틀었다 → 발이 바닥을 미끄러지고, 옆 · 뒤로 가거나 제자리에서 돌 때도 앞으로 걸었다.
## [어떻게] 사람처럼 발을 바닥에 딛고 못 박아 둔다. 몸이 그 발에서 멀어지거나 몸이 돌면 한 발씩 떼어 갈 자리에 놓는다(한 번에 한 발).
##   그래서 앞 · 옆 · 뒤 · 제자리 돌기가 모두 같은 규칙으로 나오고 발이 미끄러질 수 없다. 팔은 반대쪽 발과 함께 흔들리고, 골반은 딛은 발 쪽으로 간다.
## 쓰는 곳: finale_actor.gd. 오래 걷거나 뛰는 장면은 걷기 클립(living_motion.gd)을 실제 빠르기로 튼다.

const BodyPose = preload("res://art/characters/body_pose.gd")
const LivingMotion = preload("res://art/characters/living_motion.gd")

## 서 있을 때 발이 몸 가운데에서 옆으로 · 뒤로 떨어진 거리(m, 발목)와 발끝이 바깥으로 벌어진 각(라디안).
const STANCE := Vector2(0.105, 0.024)
const TOE_OUT: float = 0.20
const ANKLE: float = 0.086
## 다리 길이(엉덩이 – 발목, m)와 엉덩이 높이. 발이 멀어지면 골반이 그만큼 내려간다.
const LEG: float = 0.628
const HIP_HEIGHT: float = 0.716
## 가만히 서 있어도 되는 어긋남(m · 라디안). 넘으면 고쳐 딛는다.
const SLACK := Vector2(0.070, 0.42)
## 한 발을 옮기는 시간(초) [가장 길게, 가장 짧게]와 두 발이 함께 땅에 있는 시간.
const SWING := Vector2(0.42, 0.25)
## 걸음 폭(m) = X + Y × 빠르기(m/초), 가장 넓게 Z. 빨리 걸을수록 발을 자주 떼기보다 넓게 딛는다.
const STRIDE := Vector3(0.34, 0.24, 0.64)
const BOTH: float = 0.05
## 오른어깨(쉬는 자세, m)와 어깨에서 손목까지 늘어뜨린 팔 길이.
const SHOULDER := Vector3(0.175, 1.208, 0.0)
const ARM: float = 0.522
## 몸 뒤에 남은 발의 뒤꿈치가 들리는 높이(m)와 각(라디안).
const HEEL := Vector2(0.055, 0.60)
## 두 발(발목)이 스쳐 지날 때 벌어지는 거리(m).
const CLEAR: float = 0.13
## 이만큼 한꺼번에 옮겨지면(m) 걸은 것이 아니라 자리를 바꾼 것이다 → 새 자리에 바로 선다.
const JUMP: float = 0.45

## 발마다 [오른발, 왼발]: 딛은 자리(월드) · 향한 각 · 옮기는 중이면 떠난 자리 · 갈 자리 · 지난 시간 · 걸리는 시간.
var _at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _yaw := Vector2.ZERO
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _from_yaw := Vector2.ZERO
var _to: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _to_yaw := Vector2.ZERO
var _time := Vector2(-1.0, -1.0)
var _span := Vector2.ONE
## 떼는 순간 뒤꿈치가 들려 있던 정도 [오른발, 왼발]. 그 높이에서 이어서 뗀다.
var _heel := Vector2.ZERO
var _rest: float = 0.0
var _last: int = 1
var _known: bool = false
var _was := Vector3.ZERO
var _was_yaw: float = 0.0
var _speed := Vector3.ZERO
## 이 부품이 다리를 맡은 정도(0~1).
var weight: float = 0.0


func reset() -> void:
	_known = false
	weight = 0.0


## 몸이 at(발밑, 월드) 에서 yaw 를 본다. size = 몸 크기. on = false 면 다리를 놓아준다(날기 · 눕기 · 걷기 클립).
func advance(delta: float, at: Vector3, yaw: float, size: float, on: bool) -> void:
	if not on:
		weight = move_toward(weight, 0.0, delta / 0.12)
		_known = false
		return
	if not _known or at.distance_to(_was) > JUMP * size:
		for foot in range(2):
			_at[foot] = at + _stance(foot, yaw) * size
			_yaw[foot] = yaw + _toe(foot)
		_time = Vector2(-1.0, -1.0)
		_speed = Vector3.ZERO
		_was = at
		_was_yaw = yaw
		_known = true
		# 처음 서는 순간에는 바로 맡고, 다리를 놓아주던 중이면 부드럽게 넘겨받는다.
		if weight <= 0.0:
			weight = 1.0
	weight = move_toward(weight, 1.0, delta / 0.12)
	if delta <= 0.0:
		return
	_speed = _speed.lerp((at - _was) / delta, 1.0 - exp(-16.0 * delta))
	_speed.y = 0.0
	var turning: float = wrapf(yaw - _was_yaw, -PI, PI) / delta
	_was = at
	_was_yaw = yaw
	var going: float = _speed.length() / size
	var span: float = clampf(minf(STRIDE.x + STRIDE.y * going, STRIDE.z) / maxf(going, 0.2) - BOTH, SWING.y, SWING.x)
	span = minf(span, lerpf(SWING.x, SWING.y + 0.02, clampf(absf(turning) / 3.5, 0.0, 1.0)))
	for foot in range(2):
		if _time[foot] < 0.0:
			continue
		# 옮기는 동안에도 몸이 가는 대로 갈 자리를 고친다.
		var left: float = _span[foot] - _time[foot]
		_to[foot] = _to[foot].lerp(at + _stance(foot, yaw) * size + _speed * (left + (_span[foot] + BOTH) * 0.5), 1.0 - exp(-14.0 * delta))
		_to_yaw[foot] = yaw + _toe(foot) + clampf(turning * left, -0.5, 0.5)
		_time[foot] += delta
		if _time[foot] >= _span[foot]:
			_time[foot] = -1.0
			_at[foot] = _to[foot]
			_yaw[foot] = _to_yaw[foot]
			_rest = BOTH if going > 0.25 else 0.10
	_rest -= delta
	if _time.x >= 0.0 or _time.y >= 0.0 or _rest > 0.0:
		return
	# 더 어긋난 발부터. 비슷하면 지난번에 안 뗀 발.
	var need := Vector2.ZERO
	for foot in range(2):
		var miss: Vector3 = at + _stance(foot, yaw) * size + _speed * 0.10 - _at[foot]
		miss.y = 0.0
		var turned: float = absf(wrapf(yaw + _toe(foot) - _yaw[foot], -PI, PI))
		need[foot] = maxf(miss.length() / size / SLACK.x, turned / SLACK.y) * (1.0 if foot != _last else 0.72)
	var pick: int = 0 if need.x >= need.y else 1
	if need[pick] < 1.0:
		return
	_last = pick
	_from[pick] = _at[pick]
	_from_yaw[pick] = _yaw[pick]
	_time[pick] = 0.0
	_span[pick] = span
	_to[pick] = at + _stance(pick, yaw) * size + _speed * (span + (span + BOTH) * 0.5)
	_to_yaw[pick] = yaw + _toe(pick)


func _stance(foot: int, yaw: float) -> Vector3:
	return Vector3(STANCE.x * (1.0 if foot == 0 else -1.0), 0.0, STANCE.y).rotated(Vector3.UP, yaw)


func _toe(foot: int) -> float:
	return -TOE_OUT if foot == 0 else TOE_OUT


## 자세에 발 자리와, 걸음에 딸린 골반 · 팔을 더한다. body = 몸(모델)의 월드 자리.
func apply(p: BodyPose, body: Transform3D, hands: Vector2) -> void:
	if not _known and weight <= 0.0:
		return
	var back: Transform3D = body.affine_inverse()
	var facing: float = body.basis.get_euler().y
	var ahead := Vector2.ZERO
	var far: float = 0.0
	for foot in range(2):
		var world: Vector3 = _at[foot]
		var turn: float = _yaw[foot]
		var high: float = 0.0
		var pitch: float = 0.0
		if _time[foot] >= 0.0:
			var gone: float = clampf(_time[foot] / _span[foot], 0.0, 1.0)
			var along: float = gone * gone * (3.0 - 2.0 * gone)
			world = _from[foot].lerp(_to[foot], along)
			# 떼어 옮기는 발은 딛은 발을 밟지 않게 제 쪽으로 비켜 지나간다.
			var beside: Vector3 = Vector3(1.0 if foot == 0 else -1.0, 0.0, 0.0).rotated(Vector3.UP, facing) * CLEAR * body.basis.get_scale().y
			var gap: Vector3 = world - _at[1 - foot]
			gap.y = 0.0
			world += beside * (1.0 - smoothstep(0.3, 1.0, gap.length() / beside.length()))
			turn = lerp_angle(_from_yaw[foot], _to_yaw[foot], along)
			var reach: float = _from[foot].distance_to(_to[foot])
			# 뒤꿈치부터 떨어져 빨리 올랐다가 천천히 내려온다.
			high = (0.040 + 0.10 * minf(reach, 0.6)) * sin(PI * pow(gone, 0.80)) + HEEL.x * _heel[foot] * (1.0 - smoothstep(0.0, 0.55, gone))
			# 앞으로 갈 때: 발끝이 끌리듯 떨어졌다가 뒤꿈치부터 닿는다. 뒤로 갈 때는 발끝부터 닿는다.
			var forward: float = clampf((back.basis * (_to[foot] - _from[foot])).z / -0.35, -1.0, 1.0)
			pitch = -HEEL.y * _heel[foot] * (1.0 - smoothstep(0.05, 0.55, gone)) - 0.30 * sin(PI * minf(gone / 0.55, 1.0)) * maxf(forward, 0.0)
			pitch += (0.24 * maxf(forward, 0.0) - 0.20 * maxf(-forward, 0.0)) * smoothstep(0.50, 0.80, gone) * (1.0 - smoothstep(0.86, 1.0, gone))
		var local: Vector3 = back * world
		ahead[foot] = -local.z
		if _time[foot] < 0.0:
			# 몸 뒤에 남은 발은 뒤꿈치가 들린다.
			_heel[foot] = smoothstep(0.10, 0.26, -ahead[foot])
			high += HEEL.x * _heel[foot]
			pitch -= HEEL.y * _heel[foot]
		p.step[foot] = p.step[foot].lerp(Vector3(local.x, ANKLE + high, local.z), weight)
		p.step_turn[foot] = lerpf(p.step_turn[foot], pitch, weight)
		p.step_yaw[foot] = wrapf(turn - facing, -PI, PI) - _toe(foot)
		var hip: float = 0.085 if foot == 0 else -0.085
		far = maxf(far, Vector2(local.x - hip, local.z).length() - high * 0.8)
	p.step_w = maxf(p.step_w, weight)
	p.planted = weight > 0.5
	# 다리가 벌어진 만큼 골반이 내려가고, 땅에 있는 발 쪽으로 무게가 간다.
	var drop: float = HIP_HEIGHT - ANKLE - sqrt(maxf(LEG * LEG * 0.985 - far * far, 0.16))
	var lean: float = 0.0
	if _time.x >= 0.0: lean = -sin(PI * clampf(_time.x / _span.x, 0.0, 1.0))
	elif _time.y >= 0.0: lean = sin(PI * clampf(_time.y / _span.y, 0.0, 1.0))
	p.shift += Vector3(0.026 * lean, -clampf(drop, 0.0, 0.11), 0.0) * weight
	# 돌 때는 고개와 윗몸이 먼저 가고 골반은 두 발이 향한 쪽에 남았다가 따라온다 → 딛은 발 위에서 다리가 꼬이지 않는다.
	var behind: float = clampf((p.step_yaw.x + p.step_yaw.y) * 0.5, -0.9, 0.9) * 0.62
	p.hips.y += behind * weight
	p.spine.y -= clampf(behind * 0.45, -0.30, 0.30) * weight
	p.chest.y -= clampf(behind * 0.45, -0.30, 0.30) * weight
	# 앞에 나간 발 쪽 골반이 나가고 가슴은 반대로 돈다.
	var twist: float = clampf(ahead.x - ahead.y, -0.6, 0.6)
	p.hips += Vector3(0.0, 0.16 * twist, -0.045 * lean) * weight
	p.spine += Vector3(0.0, -0.14 * twist, 0.030 * lean) * weight
	p.chest += Vector3(0.0, -0.20 * twist, 0.022 * lean) * weight
	p.head += Vector3(0.0, 0.16 * twist, 0.0) * weight
	# 가는 쪽으로 몸이 살짝 먼저 기운다.
	var push: Vector3 = (back.basis * _speed).limit_length(1.6)
	p.spine += Vector3(-push.z * 0.040, 0.0, push.x * 0.030) * weight
	# 팔은 반대쪽 발과 함께 앞뒤로 흔들린다. 앞으로 나온 손은 조금 굽혀 안쪽으로, 뒤로 간 손은 곧게.
	for hand in range(2):
		var swing: float = clampf(ahead[1 - hand] - 0.5 * (ahead.x + ahead.y), -0.30, 0.30) * 0.85
		var front: float = maxf(swing, 0.0)
		# 어깨를 가운데로 원을 그린다: 뒤로 간 팔은 거의 펴지고, 앞으로 온 팔은 팔꿈치가 굽는다.
		var out: float = LivingMotion.REST_HAND.x - SHOULDER.x - 0.16 * front
		var long: float = lerpf(ARM, ARM * 0.90, smoothstep(0.0, 0.25, front))
		var ahead_of: float = -swing - 0.035
		p.rest_touch[hand] = weight * hands[hand]
		p.rest_hand(hand, SHOULDER + Vector3(out, -sqrt(maxf(long * long - out * out - ahead_of * ahead_of, 0.04)), ahead_of), weight * hands[hand])
