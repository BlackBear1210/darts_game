extends RefCounted
## [팔 비틀림 — 2026-12-21 사용자 "전완이 잘못 회전돼서 손바닥이 몸 바깥을 본다"] 디자인 담당 소유. class_name 없이 preload 로 부른다.
##
## [왜] 두 마디 IK 는 위팔 · 아래팔이 뻗는 쪽만 정하고 팔 길이 축 둘레의 비틀림은 정하지 않는다 → 손바닥이 아무 데나 보고, 팔꿈치가 옆으로 꺾였다.
## [2026-12-22 사용자 "팔이 사람 팔처럼 더 이상 꺾이지 않는 부분까지 꺾이고 360도까지 돌아버린다"]
##   예전에는 돌린 각을 지난 프레임에 이어서 끝없이 셌다(헹가래에서 848도까지 쌓였다) → 위팔이 거꾸로 뒤집히고, 뒤집힌 손을 몸 밖으로
##   밀어내느라 팔이 등 뒤로 뻗쳤다. 이제 바퀴 수를 세지 않는다. 사람 관절처럼 각마다 끝이 있는 값으로만 정한다.
## [어떻게] 사람 팔이 도는 곳은 세 군데뿐이다.
##   ① 어깨: 위팔이 제 축 둘레로 돈다(AXIAL). 굽힌 팔에서는 팔꿈치가 제 방향으로 굽게 하는 한 값으로 정해진다 — 팔꿈치는 경첩이라 한 방향으로만 굽는다.
##   ② 아래팔: 손바닥 뒤집기(SPIN). 편 팔은 어깨가 거의 다 돈다(UPPER_SHARE) → 살이 빨래처럼 꼬이지 않는다.
##   ③ 손목: 앞뒤 · 옆으로 꺾기만 한다(WRIST). 비틀지는 못한다 → 남은 비틀림은 아래팔로 옮긴다.
##   한계를 넘는 몫은 버린다(손바닥이 덜 돈다). 손목 자리와 팔꿈치 자리는 그대로다.
## 보조 뼈(character_joints.gd)와 어깨 옷(character_shoulders.gd)은 이 각을 받아 살을 나눠 움직인다.

const Grip = preload("res://art/characters/approved_dart_grip.gd")
const Joints = preload("res://art/characters/character_joints.gd")
const TackleMotion = preload("res://art/characters/tackle_motion.gd")

## 이 각도(라디안)보다 굽으면 팔꿈치가 굽는 쪽이 분명하다(X 부터 섞기 시작 · Y 부터 다).
const BENT := Vector2(0.20, 0.50)
## 위팔이 제 축 둘레로 도는 한계(라디안) [안쪽(뒷짐), 바깥쪽(만세)]. 쉬는 자세에서 가장 짧게 옮긴 위팔이 0 이다.
## 사람 한계(바깥 90 · 안쪽 70~90도)에, 팔을 들 때 어깨뼈가 함께 도는 몫을 더한 값. 닿을 수 있는 손 자리는 모두 −112 ~ +72도 안이다.
const AXIAL := Vector2(1.66, 2.06)
## 아래팔이 비트는 한계(라디안, 82도) — 엄지가 위인 중립에서 손바닥 위(뒤침) · 아래(엎침)로 똑같이.
const SPIN: float = 1.43
## 이 뼈대의 쉬는 손은 중립에서 32도 엎쳐져 있다 → 비틀림 0(쉬는 손)에서 중립까지의 각(+ = 뒤침 쪽).
const NEUTRAL: float = 0.56
## 편 팔에서 위팔이 맡는 몫.
const UPPER_SHARE: float = 0.80
## 손목이 꺾이는 한계(라디안) [앞뒤 65도, 옆 26도]와 손목에 남겨도 되는 비틀림.
const WRIST := Vector3(1.13, 0.45, 0.14)
## 만세: 어깨에서 손목까지를 팔 길이의 이만큼으로 편다(1 = 곧게).
const RAISED_STRETCH: float = 0.99
## 위팔 · 아래팔이 제 축 둘레로 도는 가장 빠른 속도(라디안/초, 사람이 팔을 휙 뒤집는 빠르기).
const SPEED: float = 20.0

## 팔마다 한 번 찾아 두는 것 [오른팔, 왼팔].
var _arms: Array[Dictionary] = [{}, {}]
var _of: Skeleton3D
## 지난 프레임의 [위팔 돌림(안쪽 +), 아래팔 비틀림](오른팔 값). 비어 있으면 이번 값에서 바로 시작한다.
var _was: Array[Vector2] = [Vector2.INF, Vector2.INF]
## 아래팔을 뒤집는 쪽(+1 · −1). 반대편으로 똑같이 먼 자리에서 이쪽저쪽 튀지 않게 한다.
var _way := PackedFloat32Array([0.0, 0.0])


## 앞 자세를 잊는다(막이 바뀜 · 쓰러짐).
func reset() -> void:
	_was = [Vector2.INF, Vector2.INF]
	_way = PackedFloat32Array([0.0, 0.0])


func _arm(rig: Skeleton3D, side: int) -> Dictionary:
	if _of != rig:
		_of = rig
		_arms = [{}, {}]
	if not _arms[side].is_empty():
		return _arms[side]
	var letter: String = "R" if side == 0 else "L"
	var out: float = 1.0 if side == 0 else -1.0
	var arm: Dictionary = {"out": out, "chest": rig.find_bone("chest")}
	for part: String in ["upper_arm", "forearm", "hand"]:
		arm[part] = rig.find_bone("%s.%s" % [part, letter])
	var upper: Transform3D = rig.get_bone_global_rest(arm.upper_arm)
	var fore: Transform3D = rig.get_bone_global_rest(arm.forearm)
	var hand: Transform3D = rig.get_bone_global_rest(arm.hand)
	arm.chest_back = rig.get_bone_global_rest(arm.chest).basis.get_rotation_quaternion().inverse()
	arm.upper_rest = upper.basis.get_rotation_quaternion()
	arm.along = upper.origin.direction_to(fore.origin)
	arm.hinge = (arm.upper_rest as Quaternion).inverse() * Joints._hinge(letter)
	arm.fore_local = rig.get_bone_rest(arm.forearm).basis.get_rotation_quaternion()
	arm.hand_local = rig.get_bone_rest(arm.hand).basis.get_rotation_quaternion()
	# 아래팔 좌표의 팔 길이 축.
	arm.axis = rig.get_bone_rest(arm.hand).origin.normalized()
	# 엄지 · 손바닥 쪽은 오른손 것만 재어 두었다(Grip.PALM) → 왼손은 쉬는 자세에서 좌우를 뒤집어 읽는다.
	var right: Basis = rig.get_bone_global_rest(rig.find_bone("hand.R")).basis.orthonormalized() * Grip.PALM
	var back: Basis = hand.basis.orthonormalized().inverse()
	arm.thumb = (back * (right.x * Vector3(out, 1.0, 1.0))).normalized()
	arm.palm = (back * (right.z * Vector3(out, 1.0, 1.0))).normalized()
	_arms[side] = arm
	return arm


## 손바닥 돌리기. side = 0 오른손 · 1 왼손. thumb = 엄지가 향할 쪽(뼈대 좌표). 손바닥은 따라온다.
func face(rig: Skeleton3D, side: int, thumb: Vector3, amount: float) -> void:
	if amount < 0.001:
		return
	var arm: Dictionary = _arm(rig, side)
	rig.set_bone_pose_rotation(arm.hand, rig.get_bone_pose_rotation(arm.hand).slerp(arm.hand_local, amount))
	var fore: Transform3D = rig.get_bone_global_pose(arm.forearm)
	var hand: Transform3D = rig.get_bone_global_pose(arm.hand)
	var along: Vector3 = fore.origin.direction_to(hand.origin)
	var from: Vector3 = (hand.basis.get_rotation_quaternion() * (arm.thumb as Vector3)).slide(along)
	var to: Vector3 = thumb.slide(along)
	var now: Quaternion = fore.basis.get_rotation_quaternion()
	var turned: Quaternion = now
	if from.length_squared() > 0.0001 and to.length_squared() > 0.0001:
		turned = Quaternion(along, from.signed_angle_to(to, along)) * now
	_place(rig, side, arm, now, turned, amount, 0.0)


## 다 정해진 팔을 사람 팔로 맞춘다. 손목 · 팔꿈치 자리와 손이 보는 쪽은 그대로 두고, 도는 몫만 어깨 · 아래팔 · 손목에 사람처럼 나눈다.
## 모든 팔 자세의 맨 끝에 부른다(자세 잇기 뒤).
func settle(rig: Skeleton3D, side: int, delta: float) -> void:
	var arm: Dictionary = _arm(rig, side)
	var hand: Quaternion = rig.get_bone_global_pose(arm.hand).basis.get_rotation_quaternion()
	var fore: Quaternion = rig.get_bone_global_pose(arm.forearm).basis.get_rotation_quaternion()
	# 손목이 비틀린 만큼은 아래팔이 돌아야 한다.
	var local: Quaternion = fore.inverse() * hand * (arm.hand_local as Quaternion).inverse()
	var want: Quaternion = _reachable(rig, arm) * fore * Quaternion(arm.axis, _about(local, arm.axis))
	_place(rig, side, arm, want, want, 1.0, delta)
	fore = rig.get_bone_global_pose(arm.forearm).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(arm.hand, _wrist(arm, (fore.inverse() * hand).normalized()))


## 팔꿈치가 어깨로는 갈 수 없는 자리에 있으면, 손목은 그대로 두고 어깨 – 손목을 잇는 선 둘레로 가까운 가능한 자리까지 돌린다.
## 돌려주는 값 = 아래팔이 옮겨 간 회전(뼈대 좌표). 갈 수 있는 자리면 아무것도 하지 않는다.
func _reachable(rig: Skeleton3D, arm: Dictionary) -> Quaternion:
	var shoulder: Vector3 = rig.get_bone_global_pose(arm.upper_arm).origin
	var elbow: Vector3 = rig.get_bone_global_pose(arm.forearm).origin
	var wrist: Vector3 = rig.get_bone_global_pose(arm.hand).origin
	var line: Vector3 = shoulder.direction_to(wrist)
	var bone: Vector3 = elbow - shoulder
	if bone.slide(line).length_squared() < 0.0009:
		return Quaternion.IDENTITY
	var chest: Quaternion = rig.get_bone_global_pose(arm.chest).basis.get_rotation_quaternion() * (arm.chest_back as Quaternion)
	var over: float = _over(arm, chest, bone, wrist - shoulder)
	if absf(over) < 0.02:
		return Quaternion.IDENTITY
	# 팔꿈치를 조금 돌려 보고 넘친 각이 주는 만큼씩 다가간다.
	var turned: float = 0.0
	for i in range(4):
		var slope: float = (_over(arm, chest, bone.rotated(line, turned + 0.12), wrist - shoulder, true) - _over(arm, chest, bone.rotated(line, turned), wrist - shoulder, true)) / 0.12
		if absf(slope) < 0.2 or absf(slope) > 6.0:
			break
		turned = clampf(turned - clampf(over / slope, -0.9, 0.9), -PI, PI)
		over = _over(arm, chest, bone.rotated(line, turned), wrist - shoulder)
		if absf(over) < 0.02:
			break
	if absf(turned) < 0.001:
		return Quaternion.IDENTITY
	var move := Quaternion(line, turned)
	var parent: Quaternion = rig.get_bone_global_pose(rig.get_bone_parent(arm.upper_arm)).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(arm.upper_arm, (parent.inverse() * move * rig.get_bone_global_pose(arm.upper_arm).basis.get_rotation_quaternion()).normalized())
	return move


## 팔꿈치가 bone(어깨에서), 손목이 reach 에 있을 때 위팔 돌림이 한계를 넘는 각(라디안). raw = 넘지 않아도 돌림 그대로.
func _over(arm: Dictionary, chest: Quaternion, bone: Vector3, reach: Vector3, raw: bool = false) -> float:
	var u: Vector3 = bone.normalized()
	var plain: Quaternion = chest * _arc(arm.along, chest.inverse() * u) * (arm.upper_rest as Quaternion)
	var axial: float = _window(-(plain * (arm.hinge as Vector3)).slide(u).signed_angle_to(u.cross(reach - bone), u) * float(arm.out))
	return axial if raw else axial - clampf(axial, -AXIAL.y, AXIAL.x)


## 손목 꺾임만 사람 한계 안으로(손목 끌림 뒤에 한 번 더 부른다).
func limit_wrist(rig: Skeleton3D, side: int) -> void:
	var arm: Dictionary = _arm(rig, side)
	rig.set_bone_pose_rotation(arm.hand, _wrist(arm, rig.get_bone_pose_rotation(arm.hand)))


func _wrist(arm: Dictionary, local: Quaternion) -> Quaternion:
	var turn: Quaternion = ((arm.hand_local as Quaternion).inverse() * local).normalized()
	var spun: float = _about(turn, Vector3.UP)
	var swing: Quaternion = turn * Quaternion(Vector3.UP, spun).inverse()
	if swing.w < 0.0:
		swing = -swing
	var bend: Vector3 = swing.get_axis() * swing.get_angle() if swing.get_angle() > 0.0001 else Vector3.ZERO
	var flex: float = bend.dot(arm.thumb)
	var sway: float = bend.dot(arm.palm)
	# 두 방향을 함께 꺾을 때는 타원 안으로(끝까지 젖힌 손목은 옆으로 못 꺾인다).
	var over: float = Vector2(flex / WRIST.x, sway / WRIST.y).length()
	if over <= 1.0 and absf(spun) <= WRIST.z:
		return local
	bend = ((arm.thumb as Vector3) * flex + (arm.palm as Vector3) * sway) / maxf(over, 1.0)
	var limited: Quaternion = Quaternion(bend.normalized(), bend.length()) if bend.length() > 0.0001 else Quaternion.IDENTITY
	return ((arm.hand_local as Quaternion) * limited * Quaternion(Vector3.UP, clampf(spun, -WRIST.z, WRIST.z))).normalized()


## 위팔과 아래팔의 방향은 그대로 두고 제 축 둘레 각만 정한다. from → to 는 아래팔이 볼 쪽(뼈대 좌표), amount 만큼 옮긴다.
## delta > 0 이면 지난 프레임을 기억해 SPEED 보다 빨리 돌지 않는다.
func _place(rig: Skeleton3D, side: int, arm: Dictionary, from: Quaternion, to: Quaternion, amount: float, delta: float) -> void:
	var out: float = arm.out
	var shoulder: Vector3 = rig.get_bone_global_pose(arm.upper_arm).origin
	var elbow: Vector3 = rig.get_bone_global_pose(arm.forearm).origin
	var wrist: Vector3 = rig.get_bone_global_pose(arm.hand).origin
	var u: Vector3 = shoulder.direction_to(elbow)
	var f: Vector3 = elbow.direction_to(wrist)
	# 돌림 0 인 위팔: 쉬는 자세에서 가장 짧게 옮긴 것(가슴 기준).
	var chest: Quaternion = rig.get_bone_global_pose(arm.chest).basis.get_rotation_quaternion() * (arm.chest_back as Quaternion)
	var plain: Quaternion = chest * _arc(arm.along, chest.inverse() * u) * (arm.upper_rest as Quaternion)
	# 편 팔: 손바닥이 볼 쪽을 어깨가 거의 다 맡는다.
	var loose: float = lerpf(_share(arm, plain, from, f), _share(arm, plain, to, f), amount)
	var bent: float = smoothstep(BENT.x, BENT.y, u.angle_to(f))
	var axial: float = loose
	if bent > 0.0:
		# 굽힌 팔: 팔꿈치 경첩이 굽는 면에 꼭 맞게.
		axial = lerpf(loose, clampf(_window(-(plain * (arm.hinge as Vector3)).slide(u).signed_angle_to(u.cross(f), u) * out), -AXIAL.y, AXIAL.x), bent)
	var was: Vector2 = _was[side]
	if delta > 0.0 and was != Vector2.INF:
		axial = move_toward(was.x, axial, SPEED * delta)
	var upper: Quaternion = Quaternion(u, -axial * out) * plain
	var flat: Quaternion = _flat(arm, upper, f)
	var spin: float = lerpf(_spin_to(side, flat, from, f, out), _spin_to(side, flat, to, f, out), amount)
	if delta > 0.0:
		if was != Vector2.INF:
			spin = move_toward(was.y, spin, SPEED * delta)
		_was[side] = Vector2(axial, spin)
	var fore: Quaternion = Quaternion(f, spin * out) * flat
	var parent: Quaternion = rig.get_bone_global_pose(rig.get_bone_parent(arm.upper_arm)).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(arm.upper_arm, (parent.inverse() * upper).normalized())
	rig.set_bone_pose_rotation(arm.forearm, (upper.inverse() * fore).normalized())


## 편 팔에서 아래팔이 goal 을 보려면 위팔이 돌아야 하는 몫(안쪽 +). 쉬는 손과 중립 사이는 아래팔만 돈다.
func _share(arm: Dictionary, plain: Quaternion, goal: Quaternion, f: Vector3) -> float:
	var middle: float = NEUTRAL + (AXIAL.y - AXIAL.x) * 0.5
	var roll: float = wrapf(_about(goal * _flat(arm, plain, f).inverse(), f) * float(arm.out), middle - PI, middle + PI)
	return clampf(-(roll - clampf(roll, 0.0, NEUTRAL)) * UPPER_SHARE, -AXIAL.y, AXIAL.x)


## 비틀지 않은 아래팔: 위팔에서 팔꿈치만 굽혀 f 를 향한 것.
static func _flat(arm: Dictionary, upper: Quaternion, f: Vector3) -> Quaternion:
	var rest: Quaternion = upper * (arm.fore_local as Quaternion)
	return _arc(rest * (arm.axis as Vector3), f) * rest


## flat 에서 goal 까지 비트는 각(오른팔 값, + 뒤침). 아래팔이 갈 수 있는 데까지만.
func _spin_to(side: int, flat: Quaternion, goal: Quaternion, f: Vector3, out: float) -> float:
	var spin: float = wrapf(_about(goal * flat.inverse(), f) * out - NEUTRAL, -PI, PI)
	# 거의 반대쪽(150도 넘게)을 보라고 하면 어느 쪽으로 돌아도 똑같이 못 미친다 → 돌고 있던 쪽을 지킨다.
	if absf(spin) > 2.62 and _way[side] != 0.0:
		return NEUTRAL + SPIN * _way[side]
	if absf(spin) > 0.35:
		_way[side] = signf(spin)
	return NEUTRAL + clampf(spin, -SPIN, SPIN)


## 위팔 돌림을 한계 한가운데에서 ±180도 안의 값으로 읽는다 → 넘친 값은 저절로 가까운 쪽 끝으로 잘린다.
static func _window(axial: float) -> float:
	var middle: float = (AXIAL.x - AXIAL.y) * 0.5
	return wrapf(axial, middle - PI, middle + PI)


## turn 이 axis 둘레로 돈 각(−π ~ π).
static func _about(turn: Quaternion, axis: Vector3) -> float:
	return wrapf(2.0 * atan2(Vector3(turn.x, turn.y, turn.z).dot(axis), turn.w), -PI, PI)


static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	if from.dot(to) < -0.9999:
		return Quaternion(from.cross(Vector3.RIGHT if absf(from.x) < 0.8 else Vector3.UP).normalized(), PI)
	return Quaternion(from, to)


## 만세: 두 팔을 지금 향한 쪽으로 곧게 펴고 손바닥이 앞을 보게 한다(엄지가 머리 쪽).
func raise(layer: SkeletonModifier3D, rig: Skeleton3D, side: int, amount: float) -> void:
	if amount < 0.001:
		return
	var arm: Dictionary = _arm(rig, side)
	var shoulder: Vector3 = rig.get_bone_global_pose(arm.upper_arm).origin
	var elbow: Vector3 = rig.get_bone_global_pose(arm.forearm).origin
	var wrist: Vector3 = rig.get_bone_global_pose(arm.hand).origin
	var length: float = shoulder.distance_to(elbow) + elbow.distance_to(wrist)
	TackleMotion.bend(layer, rig, arm.upper_arm, arm.forearm, arm.hand, shoulder + shoulder.direction_to(wrist) * length * RAISED_STRETCH, elbow - shoulder, amount)
	face(rig, side, Vector3(-1.0 if side == 0 else 1.0, 0.0, 0.0), amount)
