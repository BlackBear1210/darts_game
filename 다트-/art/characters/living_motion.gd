extends RefCounted
## [평소 움직임 — 2026-12-22 사용자 "자연스러운 행동과 이모션들이 나오게"] 디자인 담당 소유. class_name 없이 preload 로 부른다.
##
## 카드도 벌칙도 없는 평범한 순간의 몸: 숨쉬기 · 무게 옮기기 · 두리번 · 가만히 있을 때의 버릇 · 걷기와 뛰기 · 출발과 멈춤 · 점프와 착지 ·
## 겨누고 던질 때 온몸이 따라가는 것 · 만세 · 가리키기 · 마시기.
## 자세(body_pose.gd)에 더하기만 한다. 뼈에 얹는 일은 body_flow.gd 가 한다. 애니메이션 클립(서기 · 걷기 …)은 그 밑에 깔려 있다.
##
## [왜] 서 있는 클립은 6초 동안 뼈가 하나도 안 움직이는 석고상이었고, 걷기는 속도와 상관없이 같은 클립을 최대 3배로 틀어
##   최고 속도에서 1초에 5걸음을 종종거리며 발이 35% 미끄러졌다(실험실 측정).

const BodyPose = preload("res://art/characters/body_pose.gd")
const BodyFlow = preload("res://art/characters/body_flow.gd")

## 최고 속도(m/s, PlayerView.SPEED 와 같은 값).
const TOP_SPEED: float = 3.8
## 구운 걷기 클립(walk_clip.gd): 두 걸음(오른발 · 왼발) 한 바퀴의 길이(초)와 오른발이 앞에 닿는 시각.
const WALK_CYCLE: float = 1.1667
const WALK_STRIKE: float = 0.24
## 걷기에서 뛰기로 바뀌는 빠르기(m/s).
const RUN_FROM: float = 1.35
const RUN_FULL: float = 2.6
## 1초에 도는 바퀴 수(한 바퀴 = 두 걸음): 걷기 0.86(0.82m/s) → 뛰기 1.72(3.8m/s) → 더 빨라도 2.3 까지.
const RUN_CYCLES := Vector2(1.72, 2.30)
## 뛸 때 발이 바닥에 붙어 있는 비율 · 몸 앞 어디를 디디는가(m).
const RUN_STANCE: float = 0.30
const RUN_LAND: float = 0.24
## 뛰는 발이 떠 있는 동안 지나는 자리 [떠 있는 비율, 앞뒤(m, − 앞), 발목 높이(m), 발끝(라디안, − 아래)]. 첫 칸과 끝 칸은 디딘 자리에서 이어진다.
const RUN_SWING: Array = [[0.22, 0.42, 0.37, -1.25], [0.46, 0.09, 0.43, -0.85], [0.70, -0.27, 0.33, -0.20], [0.88, -0.36, 0.18, 0.20]]
const ANKLE: float = 0.090
## 몸 가운데에서 발까지(m).
const RUN_WIDTH: float = 0.085
## 뛰는 팔: 앞으로 왔을 때 · 뒤로 갔을 때 손목 자리(오른손).
const RUN_HAND_FRONT := Vector3(0.150, 1.115, -0.340)
const RUN_HAND_BACK := Vector3(0.330, 0.940, 0.130)
## 가만히 선 손(손목 자리, 오른손): 허벅지 옆에 가볍게.
const REST_HAND := Vector3(0.262, 0.700, -0.055)
## 걷는 팔: 앞으로 왔을 때 · 뒤로 갔을 때 손목 자리(오른손).
const WALK_HAND_FRONT := Vector3(0.205, 0.785, -0.265)
const WALK_HAND_BACK := Vector3(0.262, 0.735, 0.125)
## 골반을 돌리고도 남는 이동 방향은 발이 지나는 길을 돌려 채운다(CharacterMotion HIP_TWIST_MAX).

## 가만히 선 뒤 이만큼 지나야 버릇이 나온다(초)와 그 사이 간격 [가장 짧게, 더해지는 폭].
const FIDGET_AFTER: float = 4.5
const FIDGET_GAP := Vector2(5.0, 6.0)
## 버릇 [이름, 길이(초), 손을 쓰는가].
const FIDGETS: Array = [["neck", 2.4, false], ["shoulders", 2.0, false], ["chin", 2.6, true], ["nape", 2.3, true], ["stretch", 3.0, true],
	["shake", 1.5, true], ["aside", 2.4, false], ["heels", 1.8, false]]

## 지금 몸 상태. CharacterMotion.animate 가 넣는다.
var speed: float = 0.0
## 이동 방향(모델 기준, x = 오른쪽 · y = 뒤)과 골반을 돌린 각.
var direction := Vector2(0, -1)
var hip_yaw: float = 0.0
var backward: bool = false
var seated: bool = false
var crouched: bool = false
var airborne: bool = false
## 걷기 클립의 지금 시각(초). 걷는 클립이 아니면 음수.
var walk_time: float = -1.0
## 다른 몸짓이 몸을 쓰는 정도(0~1): 카드 몸짓 · 벌칙 · 춤. 그만큼 평소 움직임을 줄인다.
var busy: float = 0.0
## 오른손 · 왼손이 비었는가(버릇이 쓴다).
var hands_free := Vector2.ONE
var aiming: bool = false
var charge: float = 0.0
## 던지기 진행(초, 놓는 순간 = 0). 안 던지면 INF.
var since_throw: float = INF
var cheering: bool = false
## 가리키기 정도(0~1)와 어깨에서 가리키는 쪽(모델 기준).
var point: float = 0.0
var point_way := Vector3.FORWARD
var drink := Vector2.ZERO
var holding: bool = false
var attention: bool = false
## 몸이 도는 빠르기(라디안/초, 왼쪽 +).
var turning: float = 0.0
## 발을 딛는 부품(step_feet.gd)이 다리를 맡고 있다 → 제자리에서 돌 때 발을 떼는 것은 그쪽이 한다.
var planted: bool = false
## 화면 흔들림 줄이기.
var calm: bool = false

## 뛰는 정도(0~1) · 이번에 걷기 클립을 틀 배속(CharacterMotion 이 읽는다).
var run: float = 0.0

var _seed: float = 0.0
var _time: float = 0.0
var _phase: float = 0.0
var _moving: float = 0.0
var _slow := Vector2.ZERO
var _still: float = 0.0
var _air: float = 0.0
var _landed: float = 10.0
var _drop: float = 0.0
var _fidget: String = ""
var _fidget_time: float = 0.0
var _fidget_span: float = 1.0
var _next_fidget: float = 0.0
var _fidget_count: int = 0
var _fidget_side: int = 0
var _lean: float = 0.0
var _lean_goal: float = 0.0
var _lean_next: float = 0.0
var _look := Vector2.ZERO
var _look_goal := Vector2.ZERO
var _look_next: float = 0.0
var _turn_phase: float = 0.0
var _cheer: float = 0.0
var _aim: float = 0.0
var _dice := RandomNumberGenerator.new()


func _init(seed_offset: float) -> void:
	_seed = seed_offset
	_time = seed_offset
	_dice.seed = int(seed_offset * 1000.0) + 77
	_next_fidget = FIDGET_AFTER + _dice.randf() * FIDGET_GAP.y


## 이 빠르기(m/s)로 갈 때 1초에 몇 바퀴(두 걸음)를 도는가. stride = 걷기 클립이 배속 1 에서 가는 빠르기.
static func cycles(way_speed: float, stride: float) -> float:
	var walk: float = clampf(way_speed / maxf(stride, 0.01), 0.5, 2.1) / WALK_CYCLE
	var jog: float = remap(clampf(way_speed, RUN_FROM, 6.0), RUN_FROM, TOP_SPEED, 1.38, RUN_CYCLES.x)
	return lerpf(walk, minf(jog, RUN_CYCLES.y), smoothstep(RUN_FROM, RUN_FULL, way_speed))


## 매 프레임(CharacterMotion.animate). p 에 이번 프레임의 평소 움직임을 더한다.
func advance(delta: float, p: BodyPose) -> void:
	_time += delta
	var quiet: float = 1.0 - clampf(busy, 0.0, 1.0)
	var walking: bool = speed > 0.12 and not seated and not airborne
	_moving = move_toward(_moving, float(walking), delta / 0.16)
	run = move_toward(run, smoothstep(RUN_FROM, RUN_FULL, speed) * float(walking and not crouched) * (0.45 if backward else 1.0), delta / 0.18)
	_breathe(p, quiet)
	_settle(delta, p, quiet)
	if _moving > 0.001 or run > 0.001:
		_stride(delta, p)
	_push(delta, p)
	_jump(delta, p)
	_turn_steps(delta, p)
	_fidgeting(delta, p, quiet)
	_arms(delta, p)


## 숨쉬기: 가슴이 부풀고 어깨가 오르내린다. 뛰고 나면 가빠진다.
func _breathe(p: BodyPose, quiet: float) -> void:
	var rate: float = 1.75 + 1.6 * run
	var breath: float = sin(_time * rate + _seed)
	# 들숨은 짧고 날숨은 길다.
	breath += 0.22 * sin(_time * rate * 2.0 + _seed * 2.0 + 0.8)
	# 무슨 자세를 하든 숨은 쉰다(예전 0.35 는 버티는 자세가 사진처럼 굳었다).
	var size: float = lerpf(0.7, 1.0, quiet) * (1.0 + 0.6 * run)
	p.chest.x -= 0.020 * breath * size
	p.spine.x += 0.006 * breath * size
	p.head.x += 0.012 * breath * size
	p.shrug += 0.028 * breath * size


## 가만히 있을 때: 한쪽 다리에 무게를 싣고 가끔 바꾼다 · 고개가 가끔 옆을 본다 · 몸이 아주 조금씩 흔들린다.
func _settle(delta: float, p: BodyPose, quiet: float) -> void:
	var still: float = quiet * (1.0 - _moving) * (0.0 if airborne else 1.0)
	if _time >= _lean_next:
		_lean_next = _time + _dice.randf_range(3.2, 6.5)
		var side: float = -signf(_lean_goal) if absf(_lean_goal) > 0.01 else (1.0 if _dice.randf() < 0.5 else -1.0)
		_lean_goal = side * _dice.randf_range(0.65, 1.0)
	_lean = lerpf(_lean, _lean_goal, 1.0 - exp(-2.6 * delta))
	if _time >= _look_next:
		var away: bool = _look_goal.is_zero_approx() and _dice.randf() < 0.75
		_look_next = _time + (_dice.randf_range(0.7, 1.6) if away else _dice.randf_range(1.8, 4.2))
		_look_goal = Vector2(_dice.randf_range(-1.0, 1.0), _dice.randf_range(-0.5, 0.7)) if away else Vector2.ZERO
	_look = _look.lerp(_look_goal, 1.0 - exp(-9.0 * delta))
	if still <= 0.001:
		return
	var drift := Vector2(sin(_time * 0.83 + _seed) + 0.6 * sin(_time * 1.37 + _seed * 3.0), sin(_time * 0.71 + _seed * 2.0))
	var legs: float = still * (0.0 if seated else (0.4 if crouched else 1.0))
	# 무게를 실은 쪽으로 골반이 나가고 그쪽 골반이 올라간다. 어깨는 반대로 기울어 머리를 가운데 둔다.
	p.shift += Vector3(0.040 * _lean + 0.004 * drift.x, -0.004 * absf(_lean), 0.005 * drift.y) * legs
	p.hips += Vector3(0.0, -0.05 * _lean, -0.075 * _lean) * legs
	p.spine += Vector3(0.02, 0.02 * _lean, 0.055 * _lean + 0.006 * drift.x) * (legs + 0.25 * still * float(seated))
	p.chest += Vector3(0.03, 0.03 * _lean, 0.060 * _lean) * (legs + 0.25 * still * float(seated))
	p.head += Vector3(-0.03, 0.0, -0.030 * _lean) * legs
	# 고개: 보는 쪽이 곧 겨누는 쪽이라 크게 돌리지 않는다.
	var look: float = still * (0.35 if aiming else 1.0)
	p.neck.y -= 0.05 * _look.x * look
	p.head += Vector3(-0.07 * _look.y, -0.17 * _look.x, 0.035 * _look.x) * look
	p.chest.y -= 0.03 * _look.x * look
	# 두 팔은 허벅지 옆에 힘을 빼고 늘어져, 몸을 따라 조금 늦게 서로 다르게 흔들린다.
	if not seated and not crouched:
		p.rest_hand(0, REST_HAND + Vector3(0.006 * drift.x + 0.010 * _lean, 0.0, -0.012 * drift.y), still * hands_free.x)
		p.rest_hand(1, REST_HAND + Vector3(0.006 * drift.y - 0.010 * _lean, 0.006, 0.016 + 0.012 * drift.x), still * hands_free.y)


## 걷기 · 뛰기. 걷기 다리는 구운 클립이 맡고 여기서는 몸통 · 팔을 더한다. 빨라지면 뛰는 다리로 바뀐다.
func _stride(delta: float, p: BodyPose) -> void:
	if walk_time >= 0.0:
		_phase = fposmod((walk_time - WALK_STRIKE) / WALK_CYCLE, 1.0)
	else:
		_phase = fposmod(_phase + delta * 1.2 * _moving * (-1.0 if backward else 1.0), 1.0)
	var angle: float = _phase * TAU
	var swing: float = cos(angle)
	var step: float = cos(angle * 2.0 - 0.3 * TAU)
	var weight: float = cos(angle - 0.15 * TAU)
	var walk: float = _moving * (1.0 - run) * clampf(speed / 0.9, 0.35, 1.0)
	var calmer: float = 0.5 if crouched else 1.0
	# 겨누거나 카드를 들고 뛰면 윗몸을 세우고 덜 출렁인다(든 손이 가슴 · 어깨 앞에 머문다).
	var lean: float = run * (1.0 - 0.65 * smoothstep(0.0, 1.0, _aim)) * (0.35 if holding else 1.0)
	# 앞으로 간 다리 쪽 골반이 나가고 가슴은 반대로 돈다. 디딘 발 쪽으로 무게가 실린다.
	p.hips += Vector3(0.03 * run, 0.05 * walk * swing + 0.13 * run * swing, -0.035 * walk * weight - 0.05 * run * weight) * calmer
	p.spine += Vector3(0.02 * walk + 0.09 * lean, -0.05 * walk * swing - 0.10 * run * swing, 0.03 * walk * weight + 0.03 * run * weight) * calmer
	p.chest += Vector3(0.03 * walk + 0.07 * lean + 0.03 * lean * step, -0.09 * walk * swing - 0.17 * run * swing, 0.03 * walk * weight + 0.04 * run * weight) * calmer
	p.head += Vector3(-0.03 * walk - 0.14 * lean - 0.04 * lean * step, (0.09 * walk + 0.13 * run) * swing, -0.03 * (walk + run) * weight) * calmer
	p.shift += Vector3((0.016 * walk + 0.014 * run) * weight, -0.012 * walk * step - (0.045 + 0.032 * step) * lean, 0.0) * calmer
	p.shrug += (0.012 * walk + 0.05 * run) * step
	# 팔: 걸을 때는 벌어진 팔을 몸 가까이 당기고 앞으로 나온 손을 조금 굽혀 든다.
	for index in range(2):
		var out: float = 1.0 if index == 0 else -1.0
		var ahead: float = -swing * out * (-1.0 if backward else 1.0)
		if walk > 0.001 and not crouched:
			var from: float = 0.5 + 0.5 * ahead * clampf(0.45 + 0.55 * speed, 0.45, 1.15)
			p.rest_hand(index, WALK_HAND_BACK.lerp(WALK_HAND_FRONT, from) - Vector3(0.0, 0.030 * sin(PI * clampf(from, 0.0, 1.0)), 0.0), _moving * (1.0 - run) * hands_free[index])
		if run > 0.001:
			var way: float = 0.5 + 0.5 * ahead
			var at: Vector3 = RUN_HAND_BACK.lerp(RUN_HAND_FRONT, way) + Vector3(0.03 * sin(PI * way), -0.05 * sin(PI * way), 0.0)
			var use: float = run * float(hands_free[index] > 0.5)
			p.rest_hand(index, at, use)
			p.fingers(index, 0.80, use)
			# 다트를 쥐었거나 손을 못 쓰면 그 팔은 자세를 지키고 걸음에 맞춰 조금만 흔들린다.
			p.nudge[index] += Vector3(0.0, 0.016 * step, -0.045 * ahead) * run * float(hands_free[index] <= 0.5)
	if run > 0.001:
		_run_feet(p)


## 뛰는 발: 디딘 발은 몸이 가는 빠르기 그대로 뒤로 흐르고(미끄러지지 않는다), 뜬 발은 뒤꿈치를 차 올렸다가 무릎을 앞으로 낸다.
func _run_feet(p: BodyPose) -> void:
	var turn: float = cycles(speed, 0.82)
	var travel: float = clampf(speed / maxf(turn, 0.1) * RUN_STANCE, 0.10, 0.70)
	# 발이 지나는 방향(모델 기준). 거꾸로 갈 때는 바퀴가 거꾸로 돌므로 앞을 그대로 쓴다.
	var way := direction.normalized() if direction.length() > 0.01 else Vector2(0, -1)
	if backward: way = -way
	var ahead := Vector3(way.x, 0.0, way.y)
	var facing := Basis(Vector3.UP, hip_yaw)
	for index in range(2):
		var out: float = 1.0 if index == 0 else -1.0
		var at: float = fposmod(_phase + 0.5 * index, 1.0)
		var foot: Vector3 = _foot_path(at, travel)
		p.step[index] = -ahead * foot.x + facing * Vector3(RUN_WIDTH * out, 0.0, 0.0) + Vector3.UP * foot.y
		p.step_turn[index] = foot.z
	p.step_facing = hip_yaw
	p.step_w = run


## 한 바퀴의 at(0 = 앞에 닿는 순간) 자리: x = 뒤로 간 거리(− 앞) · y = 발목 높이 · z = 발끝 각도(− 아래).
static func _foot_path(at: float, travel: float) -> Vector3:
	var leave: float = travel - RUN_LAND
	if at < RUN_STANCE:
		var u: float = at / RUN_STANCE
		# 뒤로 갈수록 뒤꿈치가 들린다.
		var heel: float = smoothstep(0.45, 1.0, u)
		return Vector3(-RUN_LAND + travel * u, ANKLE + 0.10 * heel, 0.10 * (1.0 - smoothstep(0.0, 0.25, u)) - 0.85 * heel)
	var u: float = (at - RUN_STANCE) / (1.0 - RUN_STANCE)
	var size: float = clampf(travel / 0.66, 0.45, 1.1)
	var keys: Array = [[-0.14, leave - 0.12, ANKLE + 0.03, -0.45], [0.0, leave, ANKLE + 0.10, -0.85]]
	for key: Array in RUN_SWING:
		keys.append([key[0], float(key[1]) * size, ANKLE + (float(key[2]) - ANKLE) * lerpf(0.55, 1.0, size), key[3]])
	keys.append([1.0, -RUN_LAND, ANKLE, 0.10])
	keys.append([1.10, -RUN_LAND + 0.10, ANKLE, 0.02])
	var i: int = 1
	while i < keys.size() - 3 and u >= float(keys[i + 1][0]):
		i += 1
	var points: Array[Vector3] = []
	for k in range(i - 1, i + 3):
		points.append(Vector3(keys[k][1], keys[k][2], keys[k][3]))
	var span: float = (u - float(keys[i][0])) / (float(keys[i + 1][0]) - float(keys[i][0]))
	return points[1].cubic_interpolate_in_time(points[2], points[0], points[3], span,
		float(keys[i + 1][0]) - float(keys[i][0]), float(keys[i - 1][0]) - float(keys[i][0]), float(keys[i + 2][0]) - float(keys[i][0]))


## 출발하면 가는 쪽으로 기울고, 멈추면 뒤로 버텼다가 가라앉는다.
func _push(delta: float, p: BodyPose) -> void:
	var now: Vector2 = direction.normalized() * speed if speed > 0.05 and not seated and not airborne else Vector2.ZERO
	_slow = _slow.lerp(now, 1.0 - exp(-5.5 * delta))
	var push: Vector2 = (now - _slow).limit_length(3.8)
	if push.length() < 0.02:
		return
	var lean := Vector3(-push.y, 0.0, push.x)
	p.hips += lean * 0.022
	p.spine += lean * 0.034
	p.chest += lean * 0.018
	p.head -= lean * 0.030
	p.shift += Vector3(push.x, -0.35 * push.length(), push.y) * 0.010


## 점프: 떠오를 때 몸이 펴지며 팔이 들리고, 내려앉을 때 무릎과 허리가 눌렸다가 편다. 오래 떠 있을수록 깊게.
func _jump(delta: float, p: BodyPose) -> void:
	if airborne:
		_air += delta
		_landed = 10.0
		_drop = clampf(_air / 0.7, 0.35, 1.0)
		var up: float = smoothstep(0.0, 0.10, _air) * (1.0 - 0.45 * smoothstep(0.30, 0.62, _air))
		p.chest.x -= 0.10 * up
		p.head.x -= 0.05 * up
		p.shrug += 0.14 * up
		for index in range(2):
			var out: float = 1.0 if index == 0 else -1.0
			p.nudge[index] += Vector3((0.07 - 0.01 * index) * out, 0.17 - 0.03 * index, -0.05) * up
		return
	if _air > 0.0:
		_landed = 0.0 if _air > 0.12 and not seated else 10.0
		_air = 0.0
	if _landed > 0.8:
		return
	_landed += delta
	var press: float = smoothstep(0.0, 0.07, _landed) * (1.0 - smoothstep(0.10, 0.42, _landed)) * _drop * (0.55 if _moving > 0.5 else 1.0)
	p.shift.y -= 0.135 * press
	p.shift.z += 0.020 * press
	p.hips.x += 0.10 * press
	p.spine.x += 0.17 * press
	p.chest.x += 0.10 * press
	p.head.x -= 0.10 * press
	p.shrug -= 0.10 * press
	for index in range(2):
		var out: float = 1.0 if index == 0 else -1.0
		p.nudge[index] += Vector3(0.05 * out, 0.05, 0.03 - 0.03 * index) * press


## 제자리에서 돌면 발을 번갈아 뗀다(붙박인 채 미끄러져 돌지 않는다).
func _turn_steps(delta: float, p: BodyPose) -> void:
	var still: float = (1.0 - _moving) * (0.0 if seated or airborne or planted else 1.0)
	var fast: float = smoothstep(0.7, 2.2, absf(turning)) * still
	if fast < 0.01:
		_turn_phase = 0.0
		return
	_turn_phase += delta * clampf(absf(turning) * 0.9, 1.6, 4.0)
	var beat: float = sin(_turn_phase * PI)
	p.lift += Vector2(maxf(0.0, beat), maxf(0.0, -beat)) * 0.055 * fast
	p.shift += Vector3(-0.022 * beat, -0.016, 0.0) * fast
	# 고개가 먼저, 허리 · 골반이 뒤따라 돈다.
	var way: float = clampf(turning * 0.055, -0.22, 0.22) * still
	p.head.y += way * 0.7
	p.chest.y += way * 0.3
	p.hips.y -= way * 0.45


## 가만히 오래 서 있으면 버릇이 하나씩 나온다: 목 풀기 · 어깨 돌리기 · 턱 긁기 · 뒷목 주무르기 · 기지개 · 손 털기 · 옆 보기 · 뒤꿈치 들기.
func _fidgeting(delta: float, p: BodyPose, quiet: float) -> void:
	var idle: bool = _moving <= 0.0 and quiet > 0.98 and not airborne and not crouched and not aiming and not cheering \
		and point <= 0.0 and drink.x <= 0.0 and since_throw > 2.0
	_still = _still + delta if idle else 0.0
	if _fidget.is_empty():
		if not idle or _still < _next_fidget:
			return
		_pick()
		return
	# 다른 일이 시작되면 하던 버릇은 빨리 접는다.
	_fidget_time += delta * (1.0 if idle else 0.0)
	if not idle:
		_fidget_span = minf(_fidget_span, _fidget_time + 0.18)
		_fidget_time += delta
	if _fidget_time >= _fidget_span:
		_fidget = ""
		_still = 0.0
		_next_fidget = FIDGET_GAP.x + _dice.randf() * FIDGET_GAP.y
		return
	var w: float = smoothstep(0.0, 0.40, _fidget_time) * (1.0 - smoothstep(_fidget_span - 0.45, _fidget_span, _fidget_time)) * (0.7 if seated else 1.0)
	call("_fidget_" + _fidget, p, w, _fidget_time, _fidget_side)


func _pick() -> void:
	for attempt in range(8):
		_fidget_count += _dice.randi_range(1, 3)
		var entry: Array = FIDGETS[_fidget_count % FIDGETS.size()]
		var side: int = _dice.randi_range(0, 1)
		if bool(entry[2]):
			if attention or seated or holding: continue
			if hands_free[side] < 0.5: side = 1 - side
			if hands_free[side] < 0.5: continue
			if (entry[0] == "stretch" or entry[0] == "shake") and hands_free.x + hands_free.y < 1.5: continue
		if entry[0] == "heels" and seated: continue
		_fidget = entry[0]
		_fidget_span = entry[1]
		_fidget_time = 0.0
		_fidget_side = side
		return
	_still = 0.0


## 밖에서 버릇 하나를 시킨다(시험 · 로비).
func play_fidget(name: String, side: int = 0) -> void:
	for entry: Array in FIDGETS:
		if entry[0] == name:
			_fidget = name
			_fidget_span = entry[1]
			_fidget_time = 0.0
			_fidget_side = side
			_still = FIDGET_AFTER


func _fidget_neck(p: BodyPose, w: float, t: float, side: int) -> void:
	var out: float = 1.0 if side == 0 else -1.0
	var a: float = smoothstep(0.1, 2.1, t) * TAU
	p.neck += Vector3(0.08 * (1.0 - cos(a)) * 0.5, 0.0, 0.10 * sin(a) * out) * w
	p.head += Vector3(0.24 * (1.0 - cos(a)) * 0.5, 0.0, 0.20 * sin(a) * out) * w
	p.chest += Vector3(0.05, 0.0, -0.04 * sin(a) * out) * w


func _fidget_shoulders(p: BodyPose, w: float, t: float, _side: int) -> void:
	for index in range(2):
		var a: float = t * 6.4 + index * 0.5
		p.raise[index] += (0.12 + 0.17 * sin(a)) * w
		p.fore[index] += 0.16 * cos(a) * w
	p.chest += Vector3(-0.05 + 0.05 * cos(t * 6.4), 0.0, 0.0) * w
	p.head += Vector3(0.05, 0.0, 0.05 * sin(t * 3.2)) * w


func _fidget_chin(p: BodyPose, w: float, t: float, side: int) -> void:
	var out: float = 1.0 if side == 0 else -1.0
	var rub: float = sin(t * 11.0) * smoothstep(0.5, 0.7, t)
	p.move_hand(side, Vector3(0.075, 1.375 + 0.008 * rub, -0.255), w)
	p.turn_palm(side, Vector3(-0.7, 0.5, 0.5), w)
	p.fingers(side, 0.72, w)
	p.move_hand(1 - side, Vector3(0.14, 1.03, -0.235), w * 0.9 * float(hands_free[1 - side] > 0.5))
	p.turn_palm(1 - side, Vector3(-0.2, 1.0, 0.0), w * 0.9)
	p.head += Vector3(0.05, -0.12 * out, 0.10 * out) * w
	p.shift += Vector3(-0.020 * out, -0.01, 0.0) * w
	p.spine.z -= 0.03 * out * w


func _fidget_nape(p: BodyPose, w: float, t: float, side: int) -> void:
	var out: float = 1.0 if side == 0 else -1.0
	var rub: float = sin(t * 9.0) * smoothstep(0.45, 0.65, t)
	p.move_hand(side, Vector3(0.175, 1.46 + 0.014 * rub, 0.055), w, Vector3(1.0, 0.25, -0.75))
	p.turn_palm(side, Vector3(-0.2, -0.8, 0.5), w)
	p.fingers(side, 0.5, w)
	p.head += Vector3(0.18, 0.10 * out, -0.13 * out) * w
	p.chest += Vector3(0.03, 0.05 * out, -0.05 * out) * w


func _fidget_stretch(p: BodyPose, w: float, t: float, _side: int) -> void:
	var up: float = smoothstep(0.15, 0.95, t)
	var strain: float = smoothstep(0.9, 1.3, t) * (1.0 - smoothstep(2.0, 2.3, t))
	var sway: float = sin((t - 0.9) * 2.4) * strain
	for index in range(2):
		p.move_hand(index, Vector3(0.24, 1.18, -0.34).lerp(Vector3(0.20 - 0.02 * index, 1.73 - 0.03 * index, 0.02), up), w)
		p.fingers(index, 0.85, w * up)
	p.spine += Vector3(-0.10 * up - 0.05 * strain, 0.0, 0.10 * sway) * w
	p.chest += Vector3(-0.16 * up - 0.06 * strain, 0.0, 0.12 * sway) * w
	p.head += Vector3(-0.18 * up, 0.0, 0.06 * sway) * w
	p.shrug += 0.10 * strain * w
	p.lock = maxf(p.lock, 0.6 * strain * w)


func _fidget_shake(p: BodyPose, w: float, t: float, _side: int) -> void:
	for index in range(2):
		var a: float = sin(t * 27.0 + index * 1.4)
		p.move_hand(index, Vector3(0.30 + 0.014 * a, 0.93 + 0.022 * a, -0.27 + 0.03 * index), w)
	p.shift.y -= 0.008 * absf(sin(t * 13.0)) * w
	p.head += Vector3(0.10, 0.0, 0.0) * w


func _fidget_aside(p: BodyPose, w: float, t: float, side: int) -> void:
	var out: float = (1.0 if side == 0 else -1.0) * lerpf(1.0, 0.75, smoothstep(1.1, 1.5, t))
	p.head += Vector3(-0.02, -0.34 * out, 0.06 * out) * w
	p.neck.y -= 0.08 * out * w
	p.chest.y -= 0.13 * out * w
	p.spine.y -= 0.08 * out * w
	p.hips.y -= 0.04 * out * w


func _fidget_heels(p: BodyPose, w: float, t: float, _side: int) -> void:
	var up: float = pow(absf(sin(t * 3.5)), 2.0)
	p.hop += 0.0
	p.shift += Vector3(0.0, -0.010 - 0.020 * (1.0 - up), -0.012 * up) * w
	p.chest.x -= 0.05 * up * w
	p.shrug += 0.06 * up * w


## 소품 · 정해진 팔 동작을 할 때 몸이 따라가는 것. 팔 자체는 CharacterPoseLayer 의 팔 층과 character_prop_grip.gd 가 정한다.
func _arms(delta: float, p: BodyPose) -> void:
	_aim = move_toward(_aim, float(aiming), delta / 0.25)
	if _aim > 0.0 or since_throw < 1.0:
		_throwing(p)
	_cheer = move_toward(_cheer, float(cheering), delta / 0.34)
	if _cheer > 0.0:
		_cheer_body(p, smoothstep(0.0, 1.0, _cheer))
		p.feel("laugh", smoothstep(0.0, 1.0, _cheer))
	# 얼굴도 하는 일을 따라간다: 겨눌 땐 눈을 가늘게, 던지는 순간 힘을 주고, 달리면 숨이 차다.
	if _aim > 0.0:
		p.feel("focus", 0.55 * smoothstep(0.0, 1.0, _aim) + 0.35 * charge)
	if since_throw < 0.6:
		p.feel("effort", 0.6 * (1.0 - since_throw / 0.6))
	if run > 0.0:
		p.feel("effort", 0.35 * run)
	if attention:
		p.feel("calm", 0.6)
	if point > 0.0:
		var w: float = smoothstep(0.0, 0.8, point)
		BodyFlow.lean_to(p, 0, point_way * 0.52, w * 1.15)
		p.head.y -= 0.10 * clampf(point_way.x, -1.0, 1.0) * w
		p.shift += Vector3(0.012 * point_way.x, -0.010, 0.022 * point_way.z) * w
		# 반대 손은 허리께에서 균형을 잡는다.
		p.nudge[1] += Vector3(-0.02, 0.05, 0.05) * w
	if drink.x > 0.0:
		BodyFlow.lean_to(p, 0, Vector3(-0.08, 0.22, -0.26), 0.8 * drink.x)
		# 들이켜는 동안 눈을 감는다.
		p.lids += 0.7 * drink.y
		p.chest.x -= 0.10 * drink.y
		p.spine.x -= 0.06 * drink.y
	if holding and not cheering:
		BodyFlow.lean_to(p, 1, Vector3(-0.08, -0.05, -0.30), 0.55)


## 겨누기: 무게를 뒤에 두었다가 던지며 앞발로 옮긴다. 가슴이 열렸다가 던진 뒤 끝까지 돌아 나간다.
func _throwing(p: BodyPose) -> void:
	var aim: float = smoothstep(0.0, 1.0, _aim)
	p.shift += Vector3(0.012, -0.014, 0.010 + 0.034 * charge) * aim
	p.hips.y -= 0.05 * charge * aim
	p.spine += Vector3(0.02 - 0.05 * charge, 0.05 - 0.09 * charge, 0.0) * aim
	p.chest += Vector3(0.02 - 0.05 * charge, 0.06 - 0.13 * charge, 0.0) * aim
	p.head += Vector3(0.02, -0.04 + 0.12 * charge, 0.03) * aim
	p.raise.x += 0.05 * charge * aim
	p.nudge[1] += Vector3(-0.03, 0.04, -0.02 - 0.05 * charge) * aim
	if since_throw < 1.0:
		var go: float = smoothstep(-0.10, 0.06, since_throw) * (1.0 - smoothstep(0.28, 0.95, since_throw))
		p.shift += Vector3(-0.010, -0.030, -0.062) * go
		p.hips += Vector3(0.05, 0.09, 0.0) * go
		p.spine += Vector3(0.09, 0.12, 0.0) * go
		p.chest += Vector3(0.10, 0.17, -0.04) * go
		p.head += Vector3(-0.10, -0.22, 0.0) * go
		p.nudge[1] += Vector3(-0.05, 0.04, 0.13) * go


## 만세: 두 팔이 살짝 어긋나게 올라가고, 올린 채로도 발끝부터 들썩인다.
func _cheer_body(p: BodyPose, w: float) -> void:
	var beat: float = sin(_time * 5.2 + _seed)
	p.shift += Vector3(0.018 * sin(_time * 2.6 + _seed), -0.018 - 0.014 * beat, 0.0) * w * (0.0 if seated else 1.0)
	p.hips.z += 0.03 * sin(_time * 2.6 + _seed) * w * (0.0 if seated else 1.0)
	p.spine += Vector3(-0.05, 0.0, 0.05 * sin(_time * 2.6 + _seed)) * w
	p.chest += Vector3(-0.09 - 0.02 * beat, 0.05 * sin(_time * 1.9), 0.0) * w
	p.head += Vector3(-0.08, 0.0, -0.05 * sin(_time * 2.6 + _seed)) * w
	p.raise += Vector2(0.17 + 0.03 * beat, 0.15 - 0.03 * beat) * w
	for index in range(2):
		# 왼손이 조금 늦게 따라 올라간다.
		var up: float = smoothstep(0.0, 1.0, clampf(_cheer * 1.35 - 0.35 * index, 0.0, 1.0))
		p.move_hand(index, Vector3(0.335 + 0.02 * index, 1.735 - 0.02 * index + 0.012 * beat * (1.0 - 2.0 * index), -0.05), up)
		p.fingers(index, 0.15, up)
