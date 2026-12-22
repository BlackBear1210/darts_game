extends RefCounted
## [몸 흐름 — 2026-12-22 사용자 "관절이 인형 같지 않고 각져서 모션을 표현했다"] 디자인 담당 소유. class_name 없이 preload 로 부른다.
##
## 자세(body_pose.gd)를 뼈에 얹는 유일한 곳. 카드 몸짓 · 벌칙 · 축하 · 서기 · 걷기가 모두 여기를 지난다.
## [예전 문제 — 실험실에서 93개 동작을 뼈 단위로 재어 찾은 것]
##   팔을 들 때 가슴 · 골반이 0~10% 만 따라갔다 · 팔이 옆으로 벌어진 T 자를 거쳤다 · 팔꿈치가 늘 옆으로 들렸다 ·
##   팔을 끝까지 펴서 막대기 같았다 · 손목이 판자처럼 곧았다 · 온몸의 마디가 같은 순간에 출발하고 멈췄다 · 두 손이 거울처럼 똑같았다.
## [고친 방법]
##   ① 마디마다 따라오는 빠르기가 다르다: 골반 → 허리 → 가슴 → 고개 · 손 → 손목. 출발이 어긋나고 끝에서 살짝 지나쳤다 가라앉는다(Follow).
##   ② 손은 관절 각도가 아니라 "자리"로 옮긴다. 어깨에 너무 붙지 않게 몸 앞으로 둥글게 돌아간다(_round).
##   ③ 팔꿈치 쪽은 손 자리에서 저절로 정한다(natural_elbow). 손이 낮으면 뒤, 앞이면 아래, 머리 위면 옆.
##   ④ 손을 뻗으면 쇄골 · 가슴 · 허리 · 골반이 나눠 따라간다(_accompany).
##   ⑤ 팔은 끝까지 펴지지 않는다(SOFT_REACH). 손바닥은 손 자리에 맞게 돌고(natural_thumb), 손목은 손이 가는 길 뒤로 끌린다(trail).
##   ⑥ 왼손은 오른손보다 조금 늦고 조금 낮다.
## 뼈에 얹는 순서와 한계(목 · 고개 · 쇄골 · 팔은 몸통 밖)는 CharacterPoseLayer · character_pose_safety.gd 가 그대로 맡는다.

const BodyPose = preload("res://art/characters/body_pose.gd")
const TackleMotion = preload("res://art/characters/tackle_motion.gd")

## 허리 · 가슴 한 마디가 굽는 한계(라디안). 넘으면 셔츠 배 쪽 면이 접혀 들어간다.
const BEND_LIMIT: float = 0.34
## 마디마다 [빠르기(1초에 몇 번), 가라앉음(1 이면 지나치지 않는다), 앞서기(클수록 먼저 출발)].
## 늦는 시간은 가라앉음 × (2 − 앞서기) ÷ (2π × 빠르기) — 골반 0.013초 · 가슴 0.03초 · 손 0.05초 · 고개 0.06초.
const TEMPO := {
	"shift": [4.4, 0.66, 1.3], "hips": [4.4, 0.68, 1.4], "spine": [4.0, 0.62, 1.1], "chest": [3.7, 0.58, 0.9],
	"neck": [3.4, 0.56, 0.6], "head": [3.2, 0.52, 0.3], "shoulder": [3.8, 0.60, 0.8], "elbow": [3.0, 0.90, 0.5],
}
const HAND_TEMPO: Array = [[3.7, 0.66, 0.5], [3.3, 0.64, 0.4]]
## 팔 길이의 이 비율까지만 뻗는다(남는 만큼 팔꿈치가 굽는다). 뒤는 lock = 1 일 때.
const SOFT_REACH := Vector2(0.965, 0.995)
## 손이 옮겨 가는 길에서 어깨와 손목 사이가 이보다 가까우면(m) 몸 앞 · 바깥으로 둥글게 민다. 원래 자리나 갈 자리가 더 가까우면 거기까지만.
const ROOMY: float = 0.36
## 손이 앞뒤로 오갈 때 지나는 옆구리 바깥(몸 가운데에서 m)과, 이보다 높으면 머리 옆으로 바로 가도 되는 높이.
const BESIDE: float = 0.36
const SHOULDER_TOP: float = 1.36
## 팔꿈치가 가장 많이 굽는 각(라디안, 사람 145도).
const MOST_BEND: float = 2.50
## 손이 가장 빠르게 가는 빠르기(m/초, 몸 기준). 갑자기 바뀐 목표에도 순간이동하지 않는다.
const HAND_SPEED: float = 5.5
## 왼손이 오른손보다 낮은 정도(m).
const UNEVEN: float = 0.012
## 손목이 끌리는 빠르기 · 가라앉음 · 가장 많이 꺾이는 각(굽힘 · 옆, 라디안) · 힘 뺀 손이 처지는 각.
const TRAIL: Array = [4.6, 0.46, 0.0]
const TRAIL_LIMIT := Vector2(0.52, 0.20)
const DROOP: float = 0.20


## 이차 따라가기: 목표를 조금 늦게 쫓아가며 끝에서 살짝 지나쳤다 가라앉는다. 화면이 느려도 터지지 않는다.
class Follow:
	var at := Vector3.ZERO
	var speed := Vector3.ZERO
	var _goal := Vector3.ZERO
	var _fresh: bool = true
	var _k1: float
	var _k2: float
	var _k3: float

	func _init(tempo: Array) -> void:
		var turn: float = TAU * float(tempo[0])
		_k1 = 2.0 * float(tempo[1]) / turn
		_k2 = 1.0 / (turn * turn)
		_k3 = float(tempo[2]) * float(tempo[1]) / turn

	func reset() -> void:
		_fresh = true

	## tight = 0 이면 제 빠르기, 1 이면 목표에 바로 붙는다(떨림).
	func step(goal: Vector3, delta: float, tight: float = 0.0, fastest: float = INF) -> Vector3:
		if _fresh or delta <= 0.0:
			if _fresh:
				at = goal
				speed = Vector3.ZERO
			_goal = goal
			_fresh = false
			return at
		var rush: Vector3 = (goal - _goal) / delta
		_goal = goal
		var k2: float = maxf(_k2, maxf(delta * delta * 0.5 + delta * _k1 * 0.5, delta * _k1))
		at += speed * delta
		speed = (speed + (goal + rush * _k3 - at - speed * _k1) * (delta / k2)).limit_length(fastest)
		if tight > 0.0:
			at = at.lerp(goal, tight)
			speed = speed.lerp(rush, tight)
		return at


## 이번 프레임에 손이 간 정도 [오른손, 왼손] 0~1. 앉은 손 · 손목 끌림이 읽는다.
var shown := Vector2.ZERO
## 자세가 일부러 몸에 댄 손이 제자리에 닿은 정도 [오른손, 왼손]. character_pose_safety.gd 가 그만큼 덜 민다.
var resting := Vector2.ZERO
## 손을 못 쓰는 정도의 반대 [오른손, 왼손]: 1 = 비어 있다. card_motion.gd 가 넣는다.
var free := Vector2.ONE
## 고개가 갈 자리 − 지금 자리(라디안). 눈동자가 먼저 가는 데 쓴다(face_motion.gd).
var head_lead := Vector3.ZERO
## 뻗은 손이 아주 조금 떠도는 데 쓰는 시각(초). 사람 손은 한 자리에 못 박히지 않는다.
var _drift_time: float = 0.0
## 뻗은 손이 떠도는 폭(m). 굳은 자세가 사진처럼 보이지 않을 만큼만.
const DRIFT: float = 0.0045
var seated: bool = false
var airborne: bool = false

var _rig: Skeleton3D
var _bones: Dictionary = {}
var _body: Dictionary = {}
var _hand: Array[Follow] = []
var _pole: Array[Follow] = []
var _tips: Array[Follow] = []
var _shoulder: Array[Vector3] = []
var _arm_length: float
## 손목에서 손끝까지 · 새끼손가락에서 집게손가락까지(손뼈 좌표).
var _tip_in_hand: Array[Vector3] = []
var _across: Array[Vector3] = []
var _quiet := PackedInt32Array([0, 0])
## 지난 프레임에 손목을 끌리게 했는가 [오른손, 왼손].
var _trailing := [false, false]


func _init(rig: Skeleton3D) -> void:
	_rig = rig
	for bone_name: String in ["hips", "spine", "chest", "neck", "head"]:
		_bones[bone_name] = rig.find_bone(bone_name)
	for side: String in ["R", "L"]:
		for part: String in ["clavicle", "upper_arm", "forearm", "hand", "thigh", "shin", "foot", "middle_01"]:
			_bones["%s.%s" % [part, side]] = rig.find_bone("%s.%s" % [part, side])
	for key: String in TEMPO:
		if key != "elbow":
			_body[key] = Follow.new(TEMPO[key])
	_body["fore"] = Follow.new(TEMPO.shoulder)
	_arm_length = rig.get_bone_rest(_bones["forearm.R"]).origin.length() + rig.get_bone_rest(_bones["hand.R"]).origin.length()
	for index in range(2):
		var side: String = "R" if index == 0 else "L"
		_hand.append(Follow.new(HAND_TEMPO[index]))
		_pole.append(Follow.new(TEMPO.elbow))
		_tips.append(Follow.new(TRAIL))
		_shoulder.append(rig.get_bone_global_rest(_bones["upper_arm." + side]).origin)
		_tip_in_hand.append(rig.get_bone_rest(_bones["middle_01." + side]).origin * 1.35)
		_across.append(rig.get_bone_rest(rig.find_bone("index_01." + side)).origin - rig.get_bone_rest(rig.find_bone("pinky_01." + side)).origin)


## 끊김(쓰러짐 · 태클 · 화면 밖): 다음 프레임은 목표 자세에서 바로 시작한다. 튀는 것은 pose_ease.gd 가 이어 준다.
func reset() -> void:
	for key: String in _body:
		(_body[key] as Follow).reset()
	for index in range(2):
		_hand[index].reset()
		_pole[index].reset()
		_tips[index].reset()
		_trailing[index] = false
	shown = Vector2.ZERO


## 자세를 뼈에 얹는다. CharacterPoseLayer 가 자세 안전장치 전에 부른다(layer 의 _turn · _aim 을 빌려 쓴다).
func apply(layer: SkeletonModifier3D, p: BodyPose, delta: float) -> void:
	_drift_time += delta
	_accompany(p)
	var limit := Vector3.ONE * BEND_LIMIT
	var tight: float = clampf(p.tight, 0.0, 1.0)
	var shift: Vector3 = _body.shift.step(p.shift, delta, tight)
	var hips: Vector3 = _body.hips.step(p.hips, delta, tight)
	var spine: Vector3 = _body.spine.step(p.spine.clamp(-limit, limit), delta, tight).clamp(-limit, limit)
	var chest: Vector3 = _body.chest.step(p.chest.clamp(-limit, limit), delta, tight).clamp(-limit, limit)
	var neck: Vector3 = _body.neck.step(p.neck, delta, tight)
	var head: Vector3 = _body.head.step(p.head, delta, tight)
	head_lead = p.head + p.neck - head - neck
	var up: Vector3 = _body.shoulder.step(Vector3(p.shrug + p.raise.x, p.shrug + p.raise.y, 0.0), delta, tight)
	var fore: Vector3 = _body.fore.step(Vector3(p.fore.x, p.fore.y, 0.0), delta, tight)
	if seated:
		# 앉아 있으면 엉덩이와 다리는 의자가 잡고 있다. 탁자에 부딪히지 않게 앞으로 숙이는 각도 줄인다.
		spine.x = minf(spine.x, 0.22)
		chest.x = minf(chest.x, 0.24)
	elif not airborne:
		_move_hips(layer, p, shift, hips)
	twist(layer, _bones.spine, spine)
	twist(layer, _bones.chest, chest)
	twist(layer, _bones.neck, neck)
	twist(layer, _bones.head, head)
	for index in range(2):
		var out: float = 1.0 if index == 0 else -1.0
		var clavicle: int = _bones["clavicle." + ("R" if index == 0 else "L")]
		if absf(up[index]) > 0.001:
			layer._turn(_rig, clavicle, Vector3.BACK, up[index] * out)
		if absf(fore[index]) > 0.001:
			layer._turn(_rig, clavicle, Vector3.UP, fore[index] * out)
	for index in range(2):
		_place_arm(layer, p, index, delta)


## 손을 뻗거나 들면 몸이 나눠 따라간다: 쇄골은 손 쪽으로, 가슴과 허리는 어깨를 내밀어 주고, 반대쪽으로 기울어 무게를 맞춘다.
## 동작이 이미 몸을 크게 쓰고 있으면 그만큼 덜 더한다.
func _accompany(p: BodyPose) -> void:
	for index in range(2):
		var amount: float = clampf(p.reach[index], 0.0, 1.0) * free[index]
		if amount < 0.001:
			continue
		var out: float = 1.0 if index == 0 else -1.0
		var rel: Vector3 = p.hand_at(index) - _shoulder[index]
		lean_to(p, index, Vector3(rel.x * out, rel.y, rel.z), amount)


## 어깨에서 rel(오른손 값, m) 쪽으로 손이 가 있을 때 몸이 따라가는 양을 p 에 더한다. 손 자리를 따로 정하는 팔(가리키기 · 잔 · 카드 부채)도 쓴다.
static func lean_to(p: BodyPose, index: int, rel: Vector3, amount: float) -> void:
	var out: float = 1.0 if index == 0 else -1.0
	var high: float = smoothstep(-0.10, 0.50, rel.y) * amount
	var ahead: float = smoothstep(0.14, 0.50, -rel.z) * amount
	var wide: float = smoothstep(0.22, 0.46, rel.x) * amount
	var cross: float = smoothstep(-0.02, -0.22, rel.x) * amount
	p.raise[index] += 0.17 * high + 0.05 * wide
	p.fore[index] += 0.16 * ahead + 0.12 * cross - 0.10 * smoothstep(0.02, 0.18, rel.z) * amount
	# 이미 뒤로 젖힌 몸은 더 젖히지 않는다.
	var arch: float = high * (1.0 - smoothstep(0.02, 0.20, -p.chest.x))
	p.chest += Vector3(0.05 * ahead - 0.07 * arch, out * (0.11 * ahead + 0.10 * cross - 0.05 * wide), out * (-0.075 * high - 0.03 * wide))
	p.spine += Vector3(0.03 * ahead - 0.03 * arch, out * (0.06 * ahead + 0.05 * cross), out * -0.035 * high)
	p.hips += Vector3(0.0, out * 0.04 * ahead, out * 0.022 * high)
	p.shift += Vector3(-out * 0.014 * high - out * 0.010 * wide, 0.0, -0.014 * ahead)


## 손 자리에 맞는 팔꿈치 쪽(오른손 값). rel = 어깨에서 손목까지(가슴 좌표).
static func natural_elbow(rel: Vector3) -> Vector3:
	var way: Vector3 = rel.normalized()
	# 손이 앞: 팔꿈치는 아래, 조금 바깥 · 뒤. 손이 안쪽으로 건너가면 조금 더 바깥.
	var pole := Vector3(0.42 + 0.45 * smoothstep(0.0, -0.6, way.x), -1.0, 0.30)
	# 손이 머리 위: 옆으로 벌어지고 살짝 앞.
	pole = pole.lerp(Vector3(1.0, -0.10, -0.42), smoothstep(0.25, 0.90, way.y))
	# 손이 아래로 늘어짐: 뒤, 조금 바깥.
	pole = pole.lerp(Vector3(0.45, 0.0, 1.0), smoothstep(-0.55, -0.92, way.y))
	# 손이 등 뒤: 뒤 · 바깥.
	# 손이 옆으로 벌어져 있으면 팔꿈치는 아래에 남는다(뒤로 빼면 어깨가 못 가는 자리다).
	return pole.lerp(Vector3(1.0, -0.1, 0.72), smoothstep(0.15, 0.55, way.z) * (1.0 - smoothstep(0.35, 0.80, way.x))).normalized()


## 손 자리에 맞는 엄지 쪽(오른손 값). 앞으로 내민 손은 엄지가 위 · 안쪽, 늘어진 손은 앞, 머리 위 손은 머리 쪽, 등 뒤 손은 위.
static func natural_thumb(rel: Vector3) -> Vector3:
	var way: Vector3 = rel.normalized()
	var thumb := Vector3(-0.60, 0.80, 0.05)
	thumb = thumb.lerp(Vector3(-0.10, 0.65, -0.75), smoothstep(0.35, 0.85, way.x))
	thumb = thumb.lerp(Vector3(-0.95, 0.0, 0.30), smoothstep(0.30, 0.80, way.y))
	thumb = thumb.lerp(Vector3(-0.45, 0.0, -1.0), smoothstep(-0.55, -0.92, way.y))
	# 등 가운데로 간 손은 손등이 등에 닿는다(엄지 위 · 손바닥 뒤). 걸을 때 옆에서 뒤로 흔든 손은 아니다.
	return thumb.lerp(Vector3(0.0, 1.0, 0.1), smoothstep(0.20, 0.42, way.z) * smoothstep(-0.04, -0.22, way.x)).normalized()


## 팔 하나: 지금 모션의 손 자리에서 갈 자리까지 "손목 자리"로 옮기고, 팔꿈치를 정해 두 마디로 푼다. 바쁜 손은 건드리지 않는다.
func _place_arm(layer: SkeletonModifier3D, p: BodyPose, index: int, delta: float) -> void:
	var reach: float = clampf(p.reach[index], 0.0, 1.0) * free[index]
	var hang: float = clampf(p.hang[index], 0.0, 1.0) * free[index] * (0.0 if seated else 1.0)
	var side: String = "R" if index == 0 else "L"
	var out: float = 1.0 if index == 0 else -1.0
	var mirror := Vector3(out, 1.0, 1.0)
	var upper: int = _bones["upper_arm." + side]
	var fore: int = _bones["forearm." + side]
	var hand: int = _bones["hand." + side]
	# 늘어진 팔은 여기서 방향만 잡고, 손과 팔꿈치는 자세 안전장치 뒤의 card_motion.gd settle_hang 이 맞춘다.
	if hang > 0.001:
		layer._aim(_rig, upper, fore, Vector3(0.20 * out, -1.0, 0.0), hang)
		layer._aim(_rig, fore, hand, Vector3(0.06 * out, -1.0, -0.16), hang)
	var nudge: Vector3 = p.nudge[index] * free[index] * (1.0 - hang)
	resting[index] = 0.0
	if free[index] < 0.001:
		_hand[index].reset()
		_pole[index].reset()
		shown[index] = 0.0
		return
	var body: Transform3D = _rig.get_bone_global_pose(_bones.chest) * _rig.get_bone_global_rest(_bones.chest).affine_inverse()
	var back: Transform3D = body.affine_inverse()
	var shoulder: Vector3 = back * _rig.get_bone_global_pose(upper).origin
	var elbow: Vector3 = back * _rig.get_bone_global_pose(fore).origin
	var wrist: Vector3 = back * _rig.get_bone_global_pose(hand).origin
	var calm: float = clampf(p.rest_w[index], 0.0, 1.0) * free[index] * (1.0 - hang)
	var goal: Vector3 = wrist
	if calm > 0.0:
		goal = goal.lerp(p.rest[index] / p.rest_w[index], calm)
	goal += nudge
	if reach > 0.0:
		goal = goal.lerp(p.hand_at(index) - Vector3(0.0, UNEVEN * index, 0.0), reach)
		# 느린 두 박자가 겹쳐 되풀이가 눈에 띄지 않는다. 꽉 쥔 자세(tight)는 떨지 않는다.
		var t: float = _drift_time + 1.7 * index
		goal += Vector3(sin(t * 0.83) + 0.4 * sin(t * 2.27 + 1.3), sin(t * 1.07 + 0.6), 0.7 * sin(t * 0.61 + 2.0)) * DRIFT * reach * (1.0 - clampf(p.tight, 0.0, 1.0))
	if maxf(reach, calm) > 0.3:
		goal = _past_body(wrist + _hand[index].at, goal, out)
	# 모션에서 얼마나 떨어질지를 부드럽게 쫓아간다 → 걷는 팔처럼 모션이 움직이는 것은 늦어지지 않는다.
	var off: Vector3 = _hand[index].step(goal - wrist, delta, p.tight, HAND_SPEED)
	shown[index] = move_toward(shown[index], reach, delta * 6.0) if reach < shown[index] else reach
	var gap: float = (wrist + off).distance_to(goal)
	resting[index] = clampf(p.touch[index], 0.0, 1.0) * reach * (1.0 - smoothstep(0.03, 0.12, gap)) \
		+ clampf(p.rest_touch[index], 0.0, 1.0) * calm * (1.0 - reach) * (1.0 - smoothstep(0.12, 0.30, gap))
	if off.length_squared() < 0.000004 and reach <= 0.0 and calm <= 0.0:
		_pole[index].reset()
		return
	var at: Vector3 = _within(shoulder, _round(shoulder, wrist, goal, wrist + off, out))
	var rel: Vector3 = (at - shoulder) * mirror
	var pole: Vector3 = natural_elbow(rel) * mirror
	if p.elbow_w[index] > 0.0:
		pole = pole.lerp(p.elbow[index] / p.elbow_w[index], clampf(p.elbow_w[index] / maxf(p.reach[index], 0.0001), 0.0, 1.0))
	# 모션이 이미 굽혀 둔 팔에 조금만 얹을 때는 원래 팔꿈치 쪽을 지킨다.
	var bent: Vector3 = (elbow - shoulder).slide(shoulder.direction_to(wrist))
	var keep: float = (1.0 - smoothstep(0.02, 0.16, off.length())) * smoothstep(0.012, 0.05, bent.length()) * (1.0 - maxf(calm, reach))
	pole = _pole[index].step(pole.normalized().lerp(bent.normalized(), keep), delta, p.tight)
	solve(layer, upper, fore, hand, body * at, body.basis.orthonormalized() * pole, lerpf(SOFT_REACH.x, SOFT_REACH.y, clampf(p.lock, 0.0, 1.0)))
	if maxf(reach, calm) > 0.001:
		var rest: Quaternion = _rig.get_bone_rest(hand).basis.get_rotation_quaternion()
		_rig.set_bone_pose_rotation(hand, _rig.get_bone_pose_rotation(hand).slerp(rest, maxf(reach, calm)))


## 손이 가는 길을 둥글게: 어깨 가까이를 가로지르면 몸 앞 · 바깥으로 민다.
func _round(shoulder: Vector3, from: Vector3, to: Vector3, at: Vector3, out: float) -> Vector3:
	var room: float = minf(ROOMY, minf(shoulder.distance_to(from), shoulder.distance_to(to)))
	var rel: Vector3 = at - shoulder
	var gap: float = room - rel.length()
	if gap <= 0.0:
		return at
	# 등 뒤에 있는 손은 뒤로 민다(앞으로 밀면 몸을 뚫고 나온다).
	var way: Vector3 = (rel.normalized() * 0.25 + Vector3(0.22 * out, 0.0, lerpf(-1.0, 1.0, smoothstep(-0.02, 0.08, rel.z)))).normalized()
	# rel + way × s 의 길이가 room 이 되는 s.
	var along: float = rel.dot(way)
	return at + way * (-along + sqrt(maxf(0.0, along * along + room * room - rel.length_squared())))


## 사람 어깨가 뒤로 갈 수 있는 데까지만: 내린 팔은 뒤로 45도, 옆으로 든 팔은 25도, 머리 위로 든 팔은 18도.
## 예전에는 "뒤로 날아가며 두 팔을 뒤로" 같은 자세가 어깨 높이에서 곧장 등 뒤로 뻗어 어깨가 빠진 것처럼 보였다.
static func _within(shoulder: Vector3, at: Vector3) -> Vector3:
	var rel: Vector3 = at - shoulder
	var size: float = rel.length()
	if rel.z <= 0.0 or size < 0.05:
		return at
	var high: float = rel.y / size
	var most: float = lerpf(0.42, 0.71, smoothstep(-0.25, -0.75, high)) if high < 0.25 else lerpf(0.42, 0.31, smoothstep(0.25, 0.8, high))
	if rel.z <= most * size:
		return at
	var flat := Vector2(rel.x, rel.y)
	if flat.length() < 0.01:
		return at
	flat = flat.normalized() * size * sqrt(1.0 - most * most)
	return shoulder + Vector3(flat.x, flat.y, most * size)


## 손이 몸 앞에서 등 뒤로(또는 거꾸로) 갈 때 배를 뚫고 가지 않고 허리 옆을 돌아간다: 아직 앞이면 옆구리 바깥을 먼저 겨눈다.
static func _past_body(now: Vector3, goal: Vector3, out: float) -> Vector3:
	if now.z * goal.z >= 0.0 or absf(now.z) < 0.03 or absf(goal.z) < 0.05 or minf(now.y, goal.y) > SHOULDER_TOP:
		return goal
	var at: float = now.z / (now.z - goal.z)
	if lerpf(now.x, goal.x, at) * out >= BESIDE - 0.05:
		return goal
	return Vector3(BESIDE * out, lerpf(now.y, goal.y, 0.5), 0.09 * signf(goal.z))


## 두 마디 팔을 at(뼈대 좌표)으로. 길이 끝에 닿기 전에 부드럽게 멈춰 팔꿈치가 "딸깍" 펴지지 않는다.
func solve(layer: SkeletonModifier3D, upper: int, fore: int, hand: int, at: Vector3, pole: Vector3, most: float) -> void:
	var root: Vector3 = _rig.get_bone_global_pose(upper).origin
	var first: float = root.distance_to(_rig.get_bone_global_pose(fore).origin)
	var second: float = _rig.get_bone_global_pose(fore).origin.distance_to(_rig.get_bone_global_pose(hand).origin)
	var far: float = (first + second) * most
	var start: float = far * 0.90
	var d: float = root.distance_to(at)
	if d > start:
		d = far - (far - start) * exp(-(d - start) / (far - start))
	d = maxf(d, sqrt(first * first + second * second + 2.0 * first * second * cos(MOST_BEND)))
	TackleMotion.bend(layer, _rig, upper, fore, hand, root + root.direction_to(at) * d, pole, 1.0)


## 손목 끌림: 손끝이 손목보다 늦게 따라온다 + 힘 뺀 손은 조금 처진다. 팔 자세가 다 정해진 맨 끝에 부른다.
## loose = [오른손, 왼손] 끌려도 되는 정도(0 = 물건을 쥐었거나 묶였다).
func trail(loose: Vector2, delta: float) -> void:
	for index in range(2):
		if loose[index] < 0.01:
			if _trailing[index]:
				_tips[index].reset()
				_trailing[index] = false
			continue
		_trailing[index] = true
		var side: String = "R" if index == 0 else "L"
		var fore: int = _bones["forearm." + side]
		var hand: int = _bones["hand." + side]
		var pose: Transform3D = _rig.get_bone_global_pose(hand)
		var wrist: Vector3 = pose.origin
		var along: Vector3 = _rig.get_bone_global_pose(fore).origin.direction_to(wrist)
		var straight: Vector3 = (pose * _tip_in_hand[index] - wrist)
		var size: float = straight.length()
		straight /= size
		# 팔이 옆 · 앞으로 누웠을 때만 손이 처진다. 위로 든 손은 덜.
		var flat: float = 1.0 - absf(along.y)
		var want: Vector3 = straight.slerp(Vector3.DOWN, clampf(DROOP * flat / maxf(straight.angle_to(Vector3.DOWN), 0.001), 0.0, 1.0))
		var tip: Vector3 = _tips[index].step(wrist + want * size, delta) - wrist
		if tip.length_squared() < 0.0001:
			continue
		var turn := Quaternion(straight, tip.normalized())
		# 손목은 손바닥 쪽으로 많이, 옆으로는 조금만 꺾인다.
		var axis: Vector3 = turn.get_axis() * turn.get_angle() if turn.get_angle() > 0.0001 else Vector3.ZERO
		var thumb: Vector3 = (pose.basis.orthonormalized() * _across[index]).slide(straight).normalized()
		var flex: Vector3 = axis.project(thumb).limit_length(TRAIL_LIMIT.x)
		var sway: Vector3 = (axis - axis.project(thumb)).limit_length(TRAIL_LIMIT.y)
		var bend: Vector3 = (flex + sway) * loose[index]
		if bend.length() < 0.0005:
			continue
		var facing: Quaternion = Quaternion(bend.normalized(), bend.length()) * pose.basis.get_rotation_quaternion()
		_rig.set_bone_pose_rotation(hand, _rig.get_bone_global_pose(fore).basis.get_rotation_quaternion().inverse() * facing)


func twist(layer: SkeletonModifier3D, bone: int, angles: Vector3) -> void:
	layer._turn(_rig, bone, Vector3.UP, angles.y)
	layer._turn(_rig, bone, Vector3.BACK, -angles.z)
	layer._turn(_rig, bone, Vector3.RIGHT, -angles.x)


## 골반을 옮기고 기울인 뒤, 두 발은 원래 있던 바닥 자리에 다시 놓는다(무릎이 굽는 쪽은 지금 모션 그대로).
func _move_hips(layer: SkeletonModifier3D, p: BodyPose, shift: Vector3, hips_turn: Vector3) -> void:
	if shift.length_squared() < 0.0000001 and hips_turn.length_squared() < 0.0000001 and p.lift.is_zero_approx() and p.drag.is_zero_approx() and p.narrow <= 0.0 and p.step_w <= 0.0:
		return
	var feet: Array = []
	for side: String in ["R", "L"]:
		var thigh: Vector3 = _rig.get_bone_global_pose(_bones["thigh." + side]).origin
		var knee: Vector3 = _rig.get_bone_global_pose(_bones["shin." + side]).origin
		var foot: Transform3D = _rig.get_bone_global_pose(_bones["foot." + side])
		var pole: Vector3 = (knee - thigh).slide(thigh.direction_to(foot.origin))
		# 거의 편 다리는 굽는 쪽이 분명하지 않다 → 앞(조금 바깥)으로 굽힌다.
		var forward := Vector3(0.18 if side == "R" else -0.18, 0.0, -1.0)
		var knee_way: Vector3 = forward.lerp(pole.normalized(), clampf((pole.length() - 0.02) / 0.06, 0.0, 1.0))
		if p.step_w > 0.0:
			# 뛰는 발(living_motion.gd): 발목 자리와 발끝 각도를 정해진 길에서 받는다.
			var index: int = 0 if side == "R" else 1
			var facing := Basis(Vector3.UP, p.step_facing + p.step_yaw[index])
			var flat: Basis = facing * Basis(Vector3.RIGHT, p.step_turn[index]) * _rig.get_bone_global_rest(_bones["foot." + side]).basis.orthonormalized()
			foot.origin = foot.origin.lerp(p.step[index], p.step_w)
			foot.basis = Basis(foot.basis.get_rotation_quaternion().slerp(flat.get_rotation_quaternion(), p.step_w))
			knee_way = knee_way.lerp(facing * forward, p.step_w)
		feet.append([side, foot, knee_way])
	var hips: int = _bones.hips
	var parent: int = _rig.get_bone_parent(hips)
	var turn: Basis = _rig.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	_rig.set_bone_pose_position(hips, _rig.get_bone_pose_position(hips) + turn.inverse() * shift)
	twist(layer, hips, hips_turn)
	for index in range(2):
		var side: String = feet[index][0]
		var foot: Transform3D = feet[index][1]
		var target: Vector3 = foot.origin + p.drag + Vector3.UP * p.lift[index]
		target.x = lerpf(target.x, 0.075 * (1.0 if index == 0 else -1.0), p.narrow)
		TackleMotion.bend(layer, _rig, _bones["thigh." + side], _bones["shin." + side], _bones["foot." + side], target, feet[index][2], 1.0)
		var shin: Quaternion = _rig.get_bone_global_pose(_bones["shin." + side]).basis.get_rotation_quaternion()
		_rig.set_bone_pose_rotation(_bones["foot." + side], shin.inverse() * foot.basis.get_rotation_quaternion())
