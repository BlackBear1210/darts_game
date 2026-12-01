extends RefCounted
## 의자에 앉은 자세(승인 몸 전용). 디자인 담당 소유. CharacterPoseLayer 가 부른다.
## [2026-11-30 요청 "앉는 자세가 이상하다, 다시 잡아"] 예전 자세: 팔이 의자 옆에 축 처지고, 무릎이 낮아 방석을 뚫고, 발은 발걸이 밖에 떠 있었다.
## 지금: 허벅지는 방석 위 · 발바닥은 발걸이 고리 위 · 윗몸은 탁자 쪽으로 조금 · 놀고 있는 손은 허벅지 위.
## 축은 모델 기준(정면 -Z, 오른쪽 +X, 위 +Y). 좌표는 오른쪽 값이고 왼쪽은 x 를 뒤집는다.

const Grip = preload("res://art/characters/approved_dart_grip.gd")
## 앉는 면(0.6m 의자 기준 높이)에서 발바닥까지. 의자·바 스툴 발걸이(RoomKit.SEATED_SOLE_DROP)와 같은 값이다.
const SEAT_TOP := 0.6
const SOLE_DROP := 0.319
## 서 있을 때 발목 뼈 높이(발바닥에서).
const ANKLE_HEIGHT := 0.086
## 발목 자리(발걸이 바로 뒤)와 발끝이 벌어진 각도.
const ANKLE := Vector3(0.122, SEAT_TOP - SOLE_DROP + ANKLE_HEIGHT, -0.18)
const TOE_OUT := -2.0
## 무릎이 향하는 쪽(살짝 벌어진다).
const KNEE_POLE := Vector3(0.20, 0.75, -0.65)
## 윗몸: [뼈, 앞으로 숙이는 각도(도, + 가 앞)].
const SPINE: Array = [["hips", -4.0], ["spine", 9.0], ["chest", 5.0], ["neck", -4.0], ["head", -6.0]]
## 허벅지 위 손목 자리: 허벅지 뼈를 따라간 비율, 뼈에서 위로 · 바깥으로 뜬 거리(m). 오른손이 왼손보다 무릎 쪽이다.
const HAND_ALONG := {"R": 0.58, "L": 0.47}
const HAND_UP := 0.102
const HAND_OUT := 0.012
## 손가락이 향하는 방향(허벅지 방향에서 안쪽으로 도는 각도)과 손등이 들린 각도.
const HAND_IN := 15.0
const HAND_TILT := 14.0
## 팔꿈치가 향하는 쪽.
const ELBOW_POLE := Vector3(0.88, -0.10, 0.40)

var _rig: Skeleton3D
var _grip: RefCounted
var _spine: Array = []
var _legs: Array = []
var _arms: Array = []


func _init(rig: Skeleton3D, prop_grip: RefCounted) -> void:
	_rig = rig
	_grip = prop_grip
	for entry: Array in SPINE:
		_spine.append([rig.find_bone(entry[0]), deg_to_rad(entry[1])])
	for side: String in ["L", "R"]:
		var sign_x: float = -1.0 if side == "L" else 1.0
		var foot: int = rig.find_bone("foot." + side)
		_legs.append({"thigh": rig.find_bone("thigh." + side), "shin": rig.find_bone("shin." + side), "foot": foot, "toe": rig.find_bone("toe." + side),
			"side": sign_x, "flat": rig.get_bone_global_rest(foot).basis.orthonormalized()})
		var hand: int = rig.find_bone("hand." + side)
		_arms.append({"upper": rig.find_bone("upper_arm." + side), "fore": rig.find_bone("forearm." + side), "hand": hand,
			"thigh": rig.find_bone("thigh." + side), "shin": rig.find_bone("shin." + side), "side": sign_x, "along": HAND_ALONG[side],
			"palm": Grip.PALM if side == "R" else prop_grip.left_palm})


## 윗몸과 다리. amount = 앉은 비율(0~1).
func body(layer: SkeletonModifier3D, amount: float) -> void:
	for entry: Array in _spine:
		layer._turn(_rig, entry[0], Vector3.RIGHT, -float(entry[1]) * amount)
	for leg: Dictionary in _legs:
		var hip: Vector3 = _rig.get_bone_global_pose(leg.thigh).origin
		var ankle: Vector3 = ANKLE * Vector3(leg.side, 1, 1)
		_bend(layer, leg.thigh, leg.shin, leg.foot, hip, ankle, KNEE_POLE * Vector3(leg.side, 1, 1), amount)
		var flat: Basis = Basis(Vector3.UP, deg_to_rad(-TOE_OUT * leg.side)) * (leg.flat as Basis)
		_face(leg.foot, flat, amount)
		var toe_rest: Quaternion = _rig.get_bone_rest(leg.toe).basis.get_rotation_quaternion()
		_rig.set_bone_pose_rotation(leg.toe, _rig.get_bone_pose_rotation(leg.toe).slerp(toe_rest, amount))


## 놀고 있는 손을 허벅지에 얹는다. amounts = [왼손, 오른손] 비율(0~1). 손 소품(카드·다트·잔)보다 먼저 부른다.
func hands(layer: SkeletonModifier3D, amounts: Vector2) -> void:
	for index in range(2):
		var amount: float = amounts[index]
		if amount < 0.001:
			continue
		var arm: Dictionary = _arms[index]
		var hip: Vector3 = _rig.get_bone_global_pose(arm.thigh).origin
		var knee: Vector3 = _rig.get_bone_global_pose(arm.shin).origin
		var along: Vector3 = (knee - hip).normalized()
		var out: Vector3 = (Vector3(arm.side, 0, 0) - along * along.x * arm.side).normalized()
		var up: Vector3 = out.cross(along) * arm.side
		var at: Vector3 = hip.lerp(knee, arm.along) + up * HAND_UP + out * HAND_OUT
		_bend(layer, arm.upper, arm.fore, arm.hand, _rig.get_bone_global_pose(arm.upper).origin, at, ELBOW_POLE * Vector3(arm.side, 1, 1), amount)
		var fingers: Vector3 = along.rotated(up, deg_to_rad(HAND_IN) * arm.side).rotated(out, -deg_to_rad(HAND_TILT) * arm.side)
		var thumb: Vector3 = (-out).slide(fingers).normalized()
		var palm: Basis = arm.palm
		_grip._orient(arm.fore, arm.hand, Basis(thumb, fingers, thumb.cross(fingers) * signf(palm.determinant())) * palm.inverse(), amount)


## 두 마디를 굽혀 끝(발목·손목)을 target 으로 옮긴다. pole = 무릎·팔꿈치가 향하는 쪽.
func _bend(layer: SkeletonModifier3D, first: int, second: int, last: int, root: Vector3, target: Vector3, pole: Vector3, amount: float) -> void:
	var middle: Vector3 = _rig.get_bone_global_pose(second).origin
	var a: float = root.distance_to(middle)
	var b: float = middle.distance_to(_rig.get_bone_global_pose(last).origin)
	var axis: Vector3 = root.direction_to(target)
	var d: float = clampf(root.distance_to(target), absf(a - b) + 0.001, a + b - 0.001)
	var along: float = (a * a - b * b + d * d) / (2.0 * d)
	var bend: Vector3 = pole.slide(axis).normalized()
	layer._aim(_rig, first, second, axis * along + bend * sqrt(maxf(0.0, a * a - along * along)), amount)
	layer._aim(_rig, second, last, root + axis * d - _rig.get_bone_global_pose(second).origin, amount)


## 뼈를 모델 기준 facing 으로 돌린다.
func _face(bone: int, facing: Basis, amount: float) -> void:
	var parent: Quaternion = _rig.get_bone_global_pose(_rig.get_bone_parent(bone)).basis.get_rotation_quaternion()
	_rig.set_bone_pose_rotation(bone, _rig.get_bone_pose_rotation(bone).slerp(parent.inverse() * facing.get_rotation_quaternion(), amount))
