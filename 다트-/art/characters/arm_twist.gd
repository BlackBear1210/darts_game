extends RefCounted
## [팔 비틀림 — 2026-12-21 사용자 "전완이 잘못 회전돼서 손바닥이 몸 바깥을 본다"] 디자인 담당 소유. class_name 없이 preload 로 부른다.
##
## [왜] 두 마디 IK 는 위팔 · 아래팔이 뻗는 쪽만 정하고 팔 길이 축 둘레의 비틀림은 정하지 않는다 → 손바닥이 아무 데나 보고, 팔꿈치가 옆으로 꺾였다.
## [어떻게] 엄지가 갈 쪽을 받아 사람 팔처럼 나눠 비튼다: 굽힌 팔은 위팔을 돌려 팔꿈치가 제 방향으로 굽게 하고 나머지를 아래팔이,
##   편 팔은 사람처럼 어깨에서 거의 다 돈다(UPPER_SHARE). 아래팔은 FORE_LIMIT 까지만 비튼다 → 살이 빨래처럼 꼬이지 않는다.
##   소매는 위팔을 조금만 따라 돈다(character_shoulders.gd). 손목은 곧게 편다. 손 자리와 팔꿈치 자리는 그대로다.

const Grip = preload("res://art/characters/approved_dart_grip.gd")
const Joints = preload("res://art/characters/character_joints.gd")
const TackleMotion = preload("res://art/characters/tackle_motion.gd")

## 이 각도(라디안)보다 굽으면 팔꿈치가 굽는 쪽이 분명하다(X 부터 섞기 시작 · Y 부터 다).
const BENT := Vector2(0.21, 0.70)
## 오른팔이 안쪽으로 비틀 수 있는 한계(라디안). 그보다 더 돌아야 하면 바깥쪽(손바닥이 앞을 거쳐 머리를 보는 쪽)으로 돈다.
const INWARD: float = 2.1
## 편 팔에서 위팔이 맡는 몫.
const UPPER_SHARE: float = 0.85
## 아래팔이 비틀 수 있는 한계(라디안). 넘는 만큼 손바닥이 덜 돈다.
const FORE_LIMIT: float = 1.75
## 손바닥 방향을 따로 정하지 않는 동작: 아래팔이 X 보다 꼬이면 어깨로 넘기기 시작해 Y 부터 다 넘긴다(라디안).
const STRAINED := Vector2(0.80, 1.40)
## 만세: 어깨에서 손목까지를 팔 길이의 이만큼으로 편다(1 = 곧게).
const RAISED_STRETCH: float = 0.99

## 팔이 제 축 둘레로 도는 가장 빠른 속도(라디안/초). 이보다 빠르면 자세 잇기(pose_ease.gd)가 튄 것으로 보고 한 프레임 붙잡는다.
const SPEED: float = 11.0

## 직전 프레임의 [손바닥이 갈 각, 팔꿈치가 굽는 쪽의 각] × [오른팔, 왼팔]. 도는 쪽이 중간에 뒤집히지 않게 이어서 센다. NAN = 돌리지 않는 중.
var _last := PackedFloat32Array([NAN, NAN, NAN, NAN])
## 실제로 돌려 놓은 각 [손(아래팔), 위팔] × [오른팔, 왼팔]. SPEED 보다 빨리 바뀌지 않고, 동작이 끝나면 0 으로 풀린다.
var _turned := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## ease() 가 위팔을 돌려 놓은 각 [오른팔, 왼팔].
var _eased := PackedFloat32Array([0.0, 0.0])


## side = 0 오른손 · 1 왼손. thumb = 엄지가 향할 쪽(뼈대 좌표). 손바닥은 따라온다. amount 가 0 이면 남은 비틀림만 푼다.
func face(rig: Skeleton3D, side: int, thumb: Vector3, amount: float) -> void:
	if amount < 0.001:
		_last[side] = NAN
		_last[side + 2] = NAN
		if absf(_turned[side]) + absf(_turned[side + 2]) < 0.001:
			return
	var letter: String = "R" if side == 0 else "L"
	var upper: int = rig.find_bone("upper_arm." + letter)
	var fore: int = rig.find_bone("forearm." + letter)
	var hand: int = rig.find_bone("hand." + letter)
	rig.set_bone_pose_rotation(hand, rig.get_bone_pose_rotation(hand).slerp(rig.get_bone_rest(hand).basis.get_rotation_quaternion(), amount))
	var upper_pose: Transform3D = rig.get_bone_global_pose(upper)
	var fore_pose: Transform3D = rig.get_bone_global_pose(fore)
	var hand_pose: Transform3D = rig.get_bone_global_pose(hand)
	var along_upper: Vector3 = upper_pose.origin.direction_to(fore_pose.origin)
	var along_fore: Vector3 = fore_pose.origin.direction_to(hand_pose.origin)
	var roll: float = 0.0
	var turn: float = 0.0
	if amount >= 0.001:
		var out: float = 1.0 if side == 0 else -1.0
		# 엄지 방향은 오른손 것만 재어 두었다(Grip.PALM) → 왼손은 쉬는 자세에서 좌우를 뒤집어 읽는다.
		var thumb_rest: Vector3 = rig.get_bone_global_rest(rig.find_bone("hand.R")).basis.orthonormalized() * Grip.PALM.x * Vector3(out, 1.0, 1.0)
		var thumb_now: Vector3 = hand_pose.basis.orthonormalized() * (rig.get_bone_global_rest(hand).basis.orthonormalized().inverse() * thumb_rest)
		roll = _around(side, along_fore, thumb_now, thumb, out)
		turn = roll * UPPER_SHARE
		var bent: float = smoothstep(BENT.x, BENT.y, along_upper.angle_to(along_fore))
		if bent > 0.0:
			var hinge: Vector3 = upper_pose.basis.orthonormalized() * (rig.get_bone_global_rest(upper).basis.orthonormalized().inverse() * Joints._hinge(letter))
			turn = lerpf(turn, _around(side + 2, along_upper, hinge, along_upper.cross(along_fore), out), bent)
	var step: float = SPEED * rig.get_process_delta_time()
	_turned[side] = move_toward(_turned[side], roll * amount, step)
	_turned[side + 2] = move_toward(_turned[side + 2], turn * amount, step)
	var parent: Quaternion = rig.get_bone_global_pose(rig.get_bone_parent(upper)).basis.get_rotation_quaternion()
	var upper_turned: Quaternion = Quaternion(along_upper, _turned[side + 2]) * upper_pose.basis.get_rotation_quaternion()
	var fore_turned: Quaternion = Quaternion(along_fore, _turned[side]) * fore_pose.basis.get_rotation_quaternion()
	var spin: float = _spin(rig, fore, hand, upper_turned, fore_turned)
	fore_turned = Quaternion(along_fore, clampf(spin, -FORE_LIMIT, FORE_LIMIT) - spin) * fore_turned
	rig.set_bone_pose_rotation(upper, (parent.inverse() * upper_turned).normalized())
	rig.set_bone_pose_rotation(fore, (upper_turned.inverse() * fore_turned).normalized())


## 다 정해진 팔에서 아래팔이 많이 꼬였으면 위팔을 돌려 꼬임을 어깨로 넘긴다. 손과 팔꿈치의 자리 · 방향은 그대로다(살이 꼬이는 곳만 바뀐다).
## 굽힌 팔은 팔꿈치가 제 방향으로 굽는 데까지만, 편 팔은 거의 다 넘긴다.
func ease(rig: Skeleton3D, side: int) -> void:
	var letter: String = "R" if side == 0 else "L"
	var upper: int = rig.find_bone("upper_arm." + letter)
	var fore: int = rig.find_bone("forearm." + letter)
	var hand: int = rig.find_bone("hand." + letter)
	var upper_pose: Transform3D = rig.get_bone_global_pose(upper)
	var fore_pose: Transform3D = rig.get_bone_global_pose(fore)
	var upper_now: Quaternion = upper_pose.basis.get_rotation_quaternion()
	var fore_now: Quaternion = fore_pose.basis.get_rotation_quaternion()
	var spin: float = _spin(rig, fore, hand, upper_now, fore_now)
	var strain: float = smoothstep(STRAINED.x, STRAINED.y, absf(spin))
	var along_upper: Vector3 = upper_pose.origin.direction_to(fore_pose.origin)
	var turn: float = 0.0
	if strain > 0.0:
		var along_fore: Vector3 = fore_pose.origin.direction_to(rig.get_bone_global_pose(hand).origin)
		var hinge: Vector3 = upper_pose.basis.orthonormalized() * (rig.get_bone_global_rest(upper).basis.orthonormalized().inverse() * Joints._hinge(letter))
		var bend: Vector3 = along_upper.cross(along_fore)
		var bent: float = smoothstep(BENT.x, BENT.y, along_upper.angle_to(along_fore))
		var off: float = hinge.slide(along_upper).signed_angle_to(bend, along_upper) if bent > 0.0 else 0.0
		turn = lerpf(spin * UPPER_SHARE, clampf(off, minf(spin, 0.0), maxf(spin, 0.0)), bent) * strain
	_eased[side] = move_toward(_eased[side], turn, SPEED * rig.get_process_delta_time())
	if absf(_eased[side]) < 0.001:
		return
	var upper_turned: Quaternion = Quaternion(along_upper, _eased[side]) * upper_now
	var parent: Quaternion = rig.get_bone_global_pose(rig.get_bone_parent(upper)).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(upper, (parent.inverse() * upper_turned).normalized())
	rig.set_bone_pose_rotation(fore, (upper_turned.inverse() * fore_now).normalized())


## 위팔 · 아래팔이 이렇게 놓이면 아래팔이 제 길이 축 둘레로 비틀리는 각(쉬는 자세 = 0).
static func _spin(rig: Skeleton3D, fore: int, hand: int, upper_turned: Quaternion, fore_turned: Quaternion) -> float:
	var axis: Vector3 = rig.get_bone_rest(hand).origin.normalized()
	var turn: Quaternion = (rig.get_bone_rest(fore).basis.get_rotation_quaternion().inverse() * upper_turned.inverse() * fore_turned).normalized()
	return wrapf(2.0 * atan2(Vector3(turn.x, turn.y, turn.z).dot(axis), turn.w), -PI, PI)


## 만세: 두 팔을 지금 향한 쪽으로 곧게 펴고 손바닥이 앞을 보게 한다(엄지가 머리 쪽).
func raise(layer: SkeletonModifier3D, rig: Skeleton3D, side: int, amount: float) -> void:
	if amount < 0.001:
		face(rig, side, Vector3.ZERO, 0.0)
		return
	var letter: String = "R" if side == 0 else "L"
	var upper: int = rig.find_bone("upper_arm." + letter)
	var fore: int = rig.find_bone("forearm." + letter)
	var hand: int = rig.find_bone("hand." + letter)
	var shoulder: Vector3 = rig.get_bone_global_pose(upper).origin
	var elbow: Vector3 = rig.get_bone_global_pose(fore).origin
	var wrist: Vector3 = rig.get_bone_global_pose(hand).origin
	var length: float = shoulder.distance_to(elbow) + elbow.distance_to(wrist)
	TackleMotion.bend(layer, rig, upper, fore, hand, shoulder + shoulder.direction_to(wrist) * length * RAISED_STRETCH, elbow - shoulder, amount)
	face(rig, side, Vector3(-1.0 if side == 0 else 1.0, 0.0, 0.0), amount)


## axis 둘레로 from 에서 to 까지 도는 각. 처음에는 사람 팔이 돌 수 있는 쪽으로 돌고(왼팔은 거울), 그다음에는 직전 각에서 가까운 쪽으로 잇는다.
func _around(slot: int, axis: Vector3, from: Vector3, to: Vector3, out: float) -> float:
	var a: Vector3 = from.slide(axis)
	var b: Vector3 = to.slide(axis)
	if a.length_squared() < 0.0001 or b.length_squared() < 0.0001:
		return 0.0 if is_nan(_last[slot]) else _last[slot]
	var angle: float = a.signed_angle_to(b, axis) * out
	if is_nan(_last[slot]):
		angle = angle + TAU if angle < -INWARD else angle
	else:
		angle = _last[slot] * out + wrapf(angle - _last[slot] * out, -PI, PI)
	_last[slot] = angle * out
	return _last[slot]
