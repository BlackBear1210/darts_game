class_name CharacterPoseLayer
extends SkeletonModifier3D
## AnimationPlayer 가 만든 온몸 모션 위에 코드 몸짓을 얹는다. 디자인 담당 소유.
##   팔: 왼팔·오른팔 자세를 weight 만큼 덮어쓴다 → 걷거나 앉아 있어도 카드 든 왼팔·조준하는 오른팔이 유지된다.
##   머리·윗몸: 시선 높이, 엿보기 기울기, 왕머리.
## 값을 넣는 곳은 CharacterMotion 하나다. 축은 모델 기준(정면 -Z, 오른쪽 +X, 위 +Y)이다.
## Skeleton3D 는 모디파이어를 돌린 뒤 뼈 자세를 되돌리므로 프레임마다 값이 쌓이지 않는다.

## 시선 높이(라디안, 위 +). 목과 머리가 반씩 나눠 든다.
var look_pitch := 0.0
## 윗몸이 오른쪽(+X)으로 기운 각도(라디안)와 머리를 더 꺾는 각도.
var lean := 0.0
var head_tilt := 0.0
## 옆걸음·뒷걸음 하체 돌림(라디안, 모델 Y 축). 골반을 이만큼 돌리고 윗몸은 35% 만 따라가며 목·머리는 시선 쪽을 지킨다.
## CharacterMotion._update_walk_direction 이 넣는다(2026-12-02).
var hip_yaw := 0.0
const HIP_TWIST_UPPER := 0.35
## 돌아간 골반을 윗몸이 되돌리는 몫 가운데 허리가 맡는 비율(나머지는 가슴). 한 마디가 다 맡으면 셔츠 앞섶이 S 자로 비틀린다.
const HIP_TWIST_SPINE := 0.58
var head_scale := 1.0
var left: Arm
var right: Arm
var seated_arms := 0.0
var _rest_arms: Array = []
## 앉은 다리 자세 비율(0 = 모션 그대로, 1 = 허벅지는 방석 위에 수평 · 정강이는 아래로 · 발은 의자 발걸이 위).
## 2026-11-08 사용자 지적 "의자에 앉아 있는 모션이 이상하다": Seated_Stool 모션은 낮은 의자용이라 허벅지가
## 35도 아래로 기울어 무릎(높이 0.43m)이 앉는 면 0.6m 의자 방석을 뚫었다. CharacterMotion 이 넣는다.
var seat_legs := 0.0
## 앉은 채 춤 비율(0~1). 2026-11-08 사용자 지적 "춤이 싱글에서 안 되고 멀티에서도 안 보인다": 경기 내내 의자에 앉아 있는데
## 모션은 서 있을 때만 됐다. → 앉아 있으면 모션의 엉덩이(root·hips) 위치·회전을 앉은 자세(Seated_Stool 첫 장면)에 묶고,
## 다리는 seat_legs 가 방석 위에 둔다. 윗몸·팔·머리만 춤을 춘다. CharacterMotion 이 넣는다.
var seat_pin := 0.0
## 엉덩이를 묶을 뼈와 그 앉은 자세(CharacterMotion.setup_seat_pin 이 Seated_Stool 에서 꺼내 넣는다).
var _pin_bones := PackedInt32Array()
var _pin_positions: Array[Vector3] = []
var _pin_rotations: Array[Quaternion] = []
## 오른손목을 얼굴 앞 목표로 끌어당기는 비율(0~1). 2026-11-16 머리가 크고 팔이 짧은 원본 디자인 몸은
## 모션 그대로면 조준·마시기 손이 턱 아래에서 멈춘다 → 팔 두 마디를 IK 로 다시 굽힌다. CharacterMotion 이 넣는다.
## 눈 위치를 알려 준 모델(setup_reach)만 움직인다. 눈이 텍스처인 모델은 그대로다.
var reach := 0.0
## 손목 목표 = 두 눈 사이 + reach_offset(모델 기준 m). 머리가 돈 만큼 같이 돈다.
var reach_offset := Vector3.ZERO
var _reach_ready := false
var _eye_in_head := Vector3.ZERO
var _head_rest_facing := Quaternion.IDENTITY
var _upper_arm_r := -1
var _forearm_r := -1
var _hand_r := -1

## 앉은 다리 방향(모델 기준, 오른쪽 다리 = +X 쪽. 왼쪽은 x 를 뒤집는다).
## 허벅지: 앞(−Z)으로 거의 수평(무릎이 조금 벌어진다). 정강이: 아래로, 발이 의자 밑으로 25도 들어간다.
## 발은 모션의 발 방향(바닥과 평행)을 그대로 지켜 발걸이에 평평하게 얹힌다.
const SEAT_THIGH := Vector3(0.1, -0.02, -1.0)
const SEAT_SHIN := Vector3(0.05, -0.906, 0.423)

var _hips: int
var _spine: int
var _chest: int
var _neck: int
var _head: int
## [허벅지, 정강이, 발, 좌우 부호] — 왼쪽 -1, 오른쪽 +1.
var _legs: Array = []
const PropGrip = preload("res://art/characters/character_prop_grip.gd")
const ArmTwist = preload("res://art/characters/arm_twist.gd")
const BodyPose = preload("res://art/characters/body_pose.gd")
const BodyFlow = preload("res://art/characters/body_flow.gd")
var prop_grip: PropGrip
var pose_safety: RefCounted
## 승인 몸이 앉은 자세(character_seat_pose.gd). 있으면 seat_legs 때 예전 _seat_leg 대신 쓴다.
var seat_pose: RefCounted
## 만세(준비 완료 · 손들기)로 두 팔을 곧게 펴고 손바닥을 앞으로 돌리는 비율(0~1, 오른팔 · 왼팔). CharacterMotion 이 넣는다.
var cheer := Vector2.ZERO
var _palms := ArmTwist.new()
## 놀고 있는 손을 허벅지에 얹는 비율(0~1). CharacterMotion 이 넣는다.
var seat_hands := 0.0
## [2026-12-12] 태클 몸짓(art/characters/tackle_motion.gd). 무게가 있으면 자세 안전장치 전에 몸통·팔다리를 덮어쓴다.
var tackle: RefCounted
## [2026-12-19] 카드 몸짓(art/characters/card_motion.gd). 졸림 · 어지러움 · 움찔 …. 태클 중에는 쉬고, 역시 자세 안전장치 전에 얹는다.
var card: RefCounted
## [2026-12-22] 이번 프레임의 온몸 자세(body_pose.gd: 평소 움직임 + 카드 몸짓 · 벌칙)와 그것을 뼈에 얹는 부품(body_flow.gd).
var pose: BodyPose
var flow: BodyFlow
## [2026-12-20] 쓰러졌다 일어나는 몸짓(rise_motion.gd) · 자세가 바뀔 때 튀지 않게 이어 주는 부품(pose_ease.gd).
var rise: RefCounted
var joiner: RefCounted


## 팔 하나의 덧씌운 자세. 회전만 덮어쓴다(팔 뼈는 위치 이동이 없다).
class Arm:
	var bones := PackedInt32Array()
	var pose: Array[Quaternion] = []
	var weight := 0.0
	var _names := PackedStringArray()
	var _path := ""
	## Animation → 뼈 순서대로의 회전 트랙 번호.
	var _tracks: Dictionary = {}

	## skeleton_path = AnimationPlayer 기준 스켈레톤 경로. 트랙 경로 앞부분이다.
	func _init(rig: Skeleton3D, names: PackedStringArray, skeleton_path: String) -> void:
		_names = names
		_path = skeleton_path
		for bone_name in names:
			var bone := rig.find_bone(bone_name)
			bones.append(bone)
			pose.append(rig.get_bone_rest(bone).basis.get_rotation_quaternion())

	## clip 의 time 초 자세에서 이 팔의 회전을 꺼낸다.
	func sample(clip: Animation, time: float) -> Array[Quaternion]:
		if not _tracks.has(clip):
			var tracks := PackedInt32Array()
			for bone_name in _names:
				tracks.append(clip.find_track(NodePath("%s:%s" % [_path, bone_name]), Animation.TYPE_ROTATION_3D))
			_tracks[clip] = tracks
		var result: Array[Quaternion] = []
		for track: int in _tracks[clip]:
			result.append(clip.rotation_track_interpolate(track, time))
		return result

	## target 자세로 amount(0~1)만큼 따라간다. 보이지 않을 때는 바로 그 자세로 옮겨 시작이 튀지 않게 한다.
	func follow(target: Array[Quaternion], strength: float, amount: float) -> void:
		for index in range(pose.size()):
			pose[index] = target[index] if weight < 0.01 else pose[index].slerp(target[index], amount)
		weight = lerpf(weight, strength, amount)


func setup(rig: Skeleton3D, left_arm: Arm, right_arm: Arm) -> void:
	left = left_arm
	right = right_arm
	_hips = rig.find_bone("hips")
	_spine = rig.find_bone("spine")
	_chest = rig.find_bone("chest")
	_neck = rig.find_bone("neck")
	_head = rig.find_bone("head")
	_legs.clear()
	for side: String in ["L", "R"]:
		_rest_arms.append([rig.find_bone("upper_arm." + side), rig.find_bone("forearm." + side),
			rig.find_bone("hand." + side), -1.0 if side == "L" else 1.0])
		var bones := [rig.find_bone("thigh." + side), rig.find_bone("shin." + side), rig.find_bone("foot." + side), -1.0 if side == "L" else 1.0]
		if bones[0] >= 0 and bones[1] >= 0 and bones[2] >= 0:
			_legs.append(bones)


func _process_modification() -> void:
	var rig := get_skeleton()
	if rig == null or left == null:
		return
	# Set the hanging pose underneath the prop layers, so lowering a prop blends back to it.
	if seated_arms > 0.001:
		for chain: Array in _rest_arms:
			for index in range(3):
				var bone: int = chain[index]
				var rest := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
				rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone).slerp(rest, seated_arms))
			_aim(rig, chain[0], chain[1], Vector3(0.16 * chain[3], -1, 0.04), seated_arms)
			_aim(rig, chain[1], chain[2], Vector3(0.05 * chain[3], -1, -0.24), seated_arms)
	for arm: Arm in [left, right]:
		if arm.weight > 0.001:
			for index in range(arm.bones.size()):
				var bone: int = arm.bones[index]
				rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone).slerp(arm.pose[index], arm.weight))
	if seat_pin > 0.001:
		for index in range(_pin_bones.size()):
			var bone: int = _pin_bones[index]
			rig.set_bone_pose_position(bone, rig.get_bone_pose_position(bone).lerp(_pin_positions[index], seat_pin))
			rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone).slerp(_pin_rotations[index], seat_pin))
	if seat_legs > 0.001 and seat_pose != null:
		seat_pose.body(self, seat_legs)
	elif seat_legs > 0.001:
		for leg: Array in _legs:
			_seat_leg(rig, leg[0], leg[1], leg[2], leg[3])
	# 옆걸음 중에 앉으면 앉는 만큼 하체를 되돌린다(한 프레임에 끄면 발이 20cm 튄다).
	var twist: float = hip_yaw * (1.0 - clampf(maxf(seat_legs, seat_pin), 0.0, 1.0))
	if absf(twist) > 0.001:
		_turn(rig, _hips, Vector3.UP, twist)
		_turn(rig, _spine, Vector3.UP, -twist * (1.0 - HIP_TWIST_UPPER) * HIP_TWIST_SPINE)
		_turn(rig, _chest, Vector3.UP, -twist * (1.0 - HIP_TWIST_UPPER) * (1.0 - HIP_TWIST_SPINE))
		_turn(rig, _neck, Vector3.UP, -twist * HIP_TWIST_UPPER)
	# 오른쪽(+X)으로 기우는 것은 앞에서 봤을 때 모델 Z 축 음의 방향 회전이다.
	_turn(rig, _spine, Vector3.BACK, -lean)
	_turn(rig, _neck, Vector3.BACK, -head_tilt)
	_turn(rig, _neck, Vector3.RIGHT, look_pitch * 0.5)
	_turn(rig, _head, Vector3.RIGHT, look_pitch * 0.5)
	rig.set_bone_pose_scale(_head, Vector3.ONE * head_scale)
	if _reach_ready and reach > 0.001:
		_reach_right_hand(rig)
	var delta: float = get_process_delta_time()
	var thrown: bool = tackle != null and tackle.weight > 0.001
	var rising: bool = rise != null and rise.weight > 0.001
	if rising or thrown:
		flow.reset()
		if rising:
			rise.apply_bones(self)
		else:
			tackle.apply_bones(self)
	elif pose != null:
		flow.apply(self, pose, delta)
	if pose_safety != null and pose_safety.seen():
		pose_safety.stepping = pose.step_w if pose != null and not rising and not thrown else 0.0
		pose_safety.apply(flow.resting if pose != null and not rising and not thrown else Vector2.ZERO)
		if card != null and card.weight > 0.001 and not thrown:
			card.settle_hang(self, pose_safety.guarded())
			card.settle_tied(self, pose_safety.guarded())
		if card != null:
			card.settle_palms(not thrown)
		_palms.raise(self, rig, 0, cheer.x * _raised(rig, 0))
		_palms.raise(self, rig, 1, cheer.y * _raised(rig, 1))
	if seat_pose != null and seat_hands > 0.001:
		var lifted: Vector2 = flow.shown
		seat_pose.hands(self, Vector2(1.0 - maxf(maxf(left.weight, prop_grip.card), lifted.y), 1.0 - maxf(maxf(right.weight, prop_grip.mug), lifted.x)) * seat_hands)
	if prop_grip != null:
		prop_grip.limp = card.limp() if card != null and not rising and not thrown else 0.0
		prop_grip.pose_arms(self)
	if joiner != null:
		joiner.grounded = pose != null and pose.planted and not rising and not thrown
		joiner.apply(delta)
	if pose_safety != null and pose_safety.seen():
		# 어느 부품이 정한 팔이든 여기서 사람 팔이 된다: 팔꿈치는 제 방향으로만 굽고, 비틀림은 어깨 · 아래팔이 한계 안에서 나눈다.
		_palms.settle(rig, 0, delta)
		_palms.settle(rig, 1, delta)
		# 물건을 받치는 손은 쥔 손이 정해진 다음에 물건에 맞춘다(받친 손도 사람 팔이어야 하므로 몇 번 다가간다).
		if prop_grip != null and prop_grip.support_amount > 0.001:
			for i in range(4):
				if prop_grip.reseat(self) <= 0.0:
					break
				_palms.settle(rig, prop_grip.support_side, delta)
		if not rising and not thrown:
			flow.trail(_loose(), delta)
			_palms.limit_wrist(rig, 0)
			_palms.limit_wrist(rig, 1)
	# 가로채기의 늘어나는 팔은 맨 끝에 얹는다(뼈 길이가 바뀌어, 앞에 두면 두 마디 셈과 자세 잇기가 어긋난다).
	if card != null and card.weight > 0.001 and not thrown and not rising:
		card.stretch_arm(self)
	if prop_grip != null:
		prop_grip.place_items()


## 팔이 도는 각의 기억을 버린다(막이 바뀜 · 쓰러졌다 돌아옴). 다음 프레임은 새 자세에서 바로 시작한다.
func forget_arms() -> void:
	_palms.reset()


## 만세 팔이 얼마나 올라왔는가(0~1). 올라가는 길에서는 팔꿈치를 굽힌 채 두고 다 올라간 뒤에 편다.
func _raised(rig: Skeleton3D, side: int) -> float:
	var chain: Array = _rest_arms[1 - side]
	return smoothstep(0.55, 0.92, rig.get_bone_global_pose(chain[0]).origin.direction_to(rig.get_bone_global_pose(chain[2]).origin).y)


## 손목이 끌려도 되는 정도 [오른손, 왼손]. 물건을 쥐었거나 묶였거나 무릎에 얹은 손은 끌리지 않는다.
func _loose() -> Vector2:
	var tied: float = 1.0 - card.power("bind") if card != null else 1.0
	var rest: Vector2 = Vector2.ONE - (Vector2.ONE - flow.shown) * seat_hands
	if prop_grip == null:
		return rest * tied
	var right_used: float = maxf(maxf(maxf(maxf(prop_grip.dart, prop_grip.mug), prop_grip.point), right.weight), prop_grip.held_grip.x)
	var left_used: float = maxf(prop_grip.card * prop_grip.card_arm, prop_grip.held_grip.y)
	# 물건을 받치는 손도 손목이 끌리지 않는다.
	if prop_grip.support_side == 0: right_used = maxf(right_used, prop_grip.support_amount)
	elif prop_grip.support_side == 1: left_used = maxf(left_used, prop_grip.support_amount)
	right_used = maxf(right_used, prop_grip.tray_amount.x)
	left_used = maxf(left_used, prop_grip.tray_amount.y)
	return Vector2(clampf(1.0 - right_used, 0.0, 1.0) * rest.x * (1.0 - cheer.x * 0.6), clampf(1.0 - left_used, 0.0, 1.0) * rest.y * (1.0 - cheer.y * 0.6)) * tied


## 두 눈 사이 점(스켈레톤 기준, 쉬는 자세)을 알려 주면 reach 를 쓸 수 있다.
func setup_reach(rig: Skeleton3D, eye_center: Vector3) -> void:
	_upper_arm_r = rig.find_bone("upper_arm.R")
	_forearm_r = rig.find_bone("forearm.R")
	_hand_r = rig.find_bone("hand.R")
	var head_rest := rig.get_bone_global_rest(_head)
	_eye_in_head = head_rest.affine_inverse() * eye_center
	_head_rest_facing = head_rest.basis.get_rotation_quaternion()
	_reach_ready = _upper_arm_r >= 0 and _forearm_r >= 0 and _hand_r >= 0


## 위팔·아래팔을 두 마디 IK 로 굽혀 손목을 얼굴 앞 목표로 reach 만큼 옮긴다.
## 팔꿈치는 모션이 굽힌 쪽(평면)을 그대로 쓰고, 손은 모션의 방향을 지켜 다트·컵이 돌아가지 않는다.
func _reach_right_hand(rig: Skeleton3D) -> void:
	var head_pose := rig.get_bone_global_pose(_head)
	var head_turn := head_pose.basis.get_rotation_quaternion() * _head_rest_facing.inverse()
	var hand_facing := rig.get_bone_global_pose(_hand_r).basis.get_rotation_quaternion()
	var shoulder := rig.get_bone_global_pose(_upper_arm_r).origin
	var elbow := rig.get_bone_global_pose(_forearm_r).origin
	var wrist := rig.get_bone_global_pose(_hand_r).origin
	var target := wrist.lerp(head_pose * _eye_in_head + head_turn * reach_offset, reach)
	var upper := shoulder.distance_to(elbow)
	var lower := elbow.distance_to(wrist)
	var axis := (target - shoulder).normalized()
	var distance := clampf(shoulder.distance_to(target), absf(upper - lower) + 0.001, upper + lower - 0.001)
	var bend := (elbow - shoulder) - axis * (elbow - shoulder).dot(axis)
	if bend.length_squared() < 0.000001:
		return
	bend = bend.normalized()
	var cos_shoulder := (upper * upper + distance * distance - lower * lower) / (2.0 * upper * distance)
	var new_elbow := shoulder + axis * (upper * cos_shoulder) + bend * (upper * sqrt(maxf(0.0, 1.0 - cos_shoulder * cos_shoulder)))
	_aim(rig, _upper_arm_r, _forearm_r, new_elbow - shoulder, 1.0)
	var placed_elbow := rig.get_bone_global_pose(_forearm_r).origin
	_aim(rig, _forearm_r, _hand_r, shoulder + axis * distance - placed_elbow, 1.0)
	var forearm_facing := rig.get_bone_global_pose(_forearm_r).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(_hand_r, forearm_facing.inverse() * hand_facing)


## 앉은 채 춤 때 엉덩이를 묶을 뼈와 앉은 자세(위치·회전)를 넣는다.
func set_seat_pin(bones: PackedInt32Array, positions: Array[Vector3], rotations: Array[Quaternion]) -> void:
	_pin_bones = bones
	_pin_positions = positions
	_pin_rotations = rotations


## 다리 하나를 앉은 자세로: 허벅지 → 정강이 순서로 뼈 방향을 SEAT_THIGH·SEAT_SHIN 쪽으로 seat_legs 만큼 돌리고,
## 발은 돌리기 전(모션)의 바닥과 평행한 방향을 그대로 지킨다.
func _seat_leg(rig: Skeleton3D, thigh: int, shin: int, foot: int, side: float) -> void:
	var foot_facing := rig.get_bone_global_pose(foot).basis.get_rotation_quaternion()
	_aim(rig, thigh, shin, SEAT_THIGH * Vector3(side, 1, 1), seat_legs)
	_aim(rig, shin, foot, SEAT_SHIN * Vector3(side, 1, 1), seat_legs)
	var shin_facing := rig.get_bone_global_pose(shin).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(foot, rig.get_bone_pose_rotation(foot).slerp(shin_facing.inverse() * foot_facing, seat_legs))


## bone(→ child 방향)을 모델 기준 direction 쪽으로 amount 만큼 돌린다(가장 짧게 도는 회전이라 다리가 비틀리지 않는다).
func _aim(rig: Skeleton3D, bone: int, child: int, direction: Vector3, amount: float) -> void:
	var from := rig.get_bone_global_pose(bone)
	var current := (rig.get_bone_global_pose(child).origin - from.origin).normalized()
	var target := current.slerp(direction.normalized(), amount)
	if current.is_equal_approx(target):
		return
	var facing := Quaternion(current, target) * from.basis.get_rotation_quaternion()
	var parent := rig.get_bone_parent(bone)
	var parent_facing := rig.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	rig.set_bone_pose_rotation(bone, parent_facing.inverse() * facing)


## bone 을 모델 기준 axis 둘레로 돌린다. 뼈마다 로컬 축이 달라 모델 축을 뼈 축으로 옮겨 쓴다.
func _turn(rig: Skeleton3D, bone: int, axis: Vector3, angle: float) -> void:
	if is_zero_approx(angle):
		return
	var facing := rig.get_bone_global_pose(bone).basis.get_rotation_quaternion()
	var local_axis := (facing.inverse() * axis).normalized()
	rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone) * Quaternion(local_axis, angle))
