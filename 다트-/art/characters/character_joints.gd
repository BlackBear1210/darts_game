extends SkeletonModifier3D
## [보조 관절] 팔꿈치·아래팔·손목에 넣는 보이지 않는 뼈. 새 팔(character_look_data.res clean.arms)이 이 뼈에 나눠 붙는다.
##
## [왜] 팔 살은 뼈 두 개를 곧장 섞어 움직인다(선형 블렌드 스키닝). 많이 굽히거나 비틀면 두 뼈의 가운데 값이
##   팔 축으로 끌려 들어가 팔꿈치가 종이처럼 접히고 아래팔이 가늘어졌다(마시기 = 굽힘 81° + 비틀림 69° 를 팔꿈치 한 점이 떠안음).
##   사람 팔도 팔꿈치는 굽히기만 하고, 비틀림은 아래팔 전체가 나눠 갖고, 손목은 마디 여럿이 나눠 꺾인다.
## [뼈]  위팔 → jx_elbow(반만 굽음 + 굽힌 만큼 앞뒤로 두꺼워짐) → jx_fore_a(다 굽음, 안 비틂) → jx_fore_b(반 비틂)
##       → forearm(다 비틂) → jx_fore_c(손 굵기) → jx_wrist(반 꺾임) → hand
## [모양] 굽힌 팔은 사람 팔 모양(이두·아래팔 근육·팔꿈치 뼈·접히는 살)을 따로 조각해 블렌드 셰이프(ElbowR·ElbowL)로 넣어 두고,
##   굽힌 각도만큼 섞는다(character_hand_shapes.gd elbow).
## [다리] hips → jx_hip(반만 굽음 + 앞뒤로 두꺼워짐) → thigh → jx_knee(반만 굽음) → shin. 바지(Bottom_01)만 이 뼈에 나눠 붙는다 —
##   앉거나 걸을 때 엉덩이와 무릎이 납작하게 접히지 않는다.
## 원래 뼈의 자세는 읽기만 한다 — 몸짓·판정·소품·충돌은 그대로다. 노드는 뼈대의 맨 뒤 자식(다른 자세 부품이 다 끝난 뒤)에서 돈다.
## class_name 을 만들지 않는다 — preload 로 부른다.

const Shoulders = preload("res://art/characters/character_shoulders.gd")
const NODE := "ArmJoints"
const PREFIX := "jx_"
## 스킨에 덧붙이는 순서(자료의 뼈 번호와 같은 순서라 바꾸지 않는다).
const BONES: Array[String] = ["jx_elbow", "jx_fore_a", "jx_fore_b", "jx_fore_c", "jx_wrist"]
## 보조 뼈가 대신하는 원래 뼈(충돌 상자·1인칭 팔 고르기가 쓴다).
const OWNER: Dictionary = {"jx_elbow": "forearm", "jx_fore_a": "forearm", "jx_fore_b": "forearm", "jx_fore_c": "forearm", "jx_wrist": "hand", "jx_hip": "thigh", "jx_knee": "shin",
	"jx_sh_half": "clavicle", "jx_sh_full": "upper_arm"}
## 바지 스킨에 덧붙이는 순서(자료의 뼈 번호와 같은 순서라 바꾸지 않는다). [보조 뼈, 따라가는 뼈, 부모 뼈]
const LEG_BONES: Array[Array] = [["jx_hip", "thigh", "hips"], ["jx_knee", "shin", "thigh"]]
## 굽히는 축(쉬는 자세 모델 좌표, 오른팔 — 왼팔은 거울). 굽히면 아래팔이 앞(−Z)으로 온다.
const HINGE := Vector3(0.82, 0.56, 0.05)
## 굽힐 때 팔꿈치 고리를 앞뒤로 늘리는 정도(1 = 두께를 완전히 지킴).
const FAT: float = 0.55

## 굽힌 팔 모양을 다 쓰는 각도(도) · 섞는 곡선 · 최대.
const BEND_FULL: float = 90.0
const BEND_CURVE: float = 1.5
const BEND_MAX: float = 1.25

static var _skins: Dictionary = {}
var _rig: Skeleton3D
var _arms: Array[Dictionary] = []
var _legs: Array[Dictionary] = []
## 팔 살이 있는 메시(몸·1인칭 팔): [MeshInstance3D, 확인한 메시, 셰이프 번호 R, L]
var _bodies: Array[Array] = []
## 상의 어깨(character_shoulders.gd). 어깨 뼈가 없는 뼈대면 null.
var _shoulders: Shoulders
## 오른팔이 부푼 정도(0~1). muscle_arm.gd 가 넣는다.
var swell: float = 0.0


## 뼈대에 보조 뼈를 넣고 몸 스킨을 바꾼다. 여러 번 불러도 한 번만 한다.
static func install(rig: Skeleton3D, body: MeshInstance3D) -> void:
	if rig == null or body == null or body.skin == null or rig.find_bone("forearm.R") < 0:
		return
	for side: String in ["R", "L"]:
		_add_bones(rig, side)
	body.skin = _extended(body.skin, rig, BONES)
	_node(rig).call("watch", body)


## 뼈대에 다리 보조 뼈를 넣고 바지 스킨을 바꾼다. 여러 번 불러도 한 번만 한다.
static func install_legs(rig: Skeleton3D, pants: MeshInstance3D) -> void:
	if rig == null or pants == null or pants.skin == null or rig.find_bone("thigh.R") < 0:
		return
	var names: Array[String] = []
	for entry: Array in LEG_BONES:
		names.append(str(entry[0]))
	for side: String in ["R", "L"]:
		for entry: Array in LEG_BONES:
			if rig.find_bone(str(entry[0]) + "." + side) >= 0:
				continue
			var bone: int = rig.add_bone(str(entry[0]) + "." + side)
			var parent: int = rig.find_bone("hips" if entry[2] == "hips" else str(entry[2]) + "." + side)
			var origin: Vector3 = rig.get_bone_global_rest(rig.find_bone(str(entry[1]) + "." + side)).origin
			rig.set_bone_parent(bone, parent)
			# 옆(x)·위(y)·앞뒤(z)에 맞춘 뼈 — 늘리는 배율(z)이 앞뒤로만 걸린다.
			rig.set_bone_rest(bone, rig.get_bone_global_rest(parent).affine_inverse() * Transform3D(Basis.IDENTITY, origin))
			rig.reset_bone_pose(bone)
	pants.skin = _extended(pants.skin, rig, names)
	_node(rig).call("find_legs")


static func _node(rig: Skeleton3D) -> SkeletonModifier3D:
	if rig.get_node_or_null(NODE) == null:
		var node: SkeletonModifier3D = load("res://art/characters/character_joints.gd").new()
		node.name = NODE
		rig.add_child(node)
	return rig.get_node(NODE) as SkeletonModifier3D


## 상의의 어깨 보정을 움직인다(character_shoulders.gd install 이 부른다).
static func attach_top(rig: Skeleton3D, top: MeshInstance3D) -> void:
	_node(rig).call("watch_top", top)


func watch_top(top: MeshInstance3D) -> void:
	if _shoulders == null:
		_shoulders = Shoulders.new(get_parent() as Skeleton3D)
	_shoulders.watch(top)


## 이 메시의 굽힌 팔 셰이프를 움직인다.
func watch(body: MeshInstance3D) -> void:
	for entry: Array in _bodies:
		if entry[0] == body:
			return
	_bodies.append([body, null, -1, -1])


## 스킨에 적힌 뼈 이름 → 원래 뼈 이름(보조 뼈가 아니면 그대로).
static func owner_of(bone_name: String) -> String:
	if not bone_name.begins_with(PREFIX):
		return bone_name
	return str(OWNER.get(bone_name.get_basename(), bone_name.get_basename())) + "." + bone_name.get_extension()


static func _add_bones(rig: Skeleton3D, side: String) -> void:
	if rig.find_bone("jx_elbow." + side) >= 0:
		return
	var upper: int = rig.find_bone("upper_arm." + side)
	var fore: int = rig.find_bone("forearm." + side)
	var hand: int = rig.find_bone("hand." + side)
	for key: String in BONES:
		var bone: int = rig.add_bone(key + "." + side)
		var under: int = fore if key in ["jx_fore_c", "jx_wrist"] else upper
		rig.set_bone_parent(bone, under)
		var rest: Transform3D = rig.get_bone_rest(hand if under == fore else fore)
		if key == "jx_elbow":
			# 앞뒤(x)·팔 길이(y)·굽는 축(z)에 맞춘 뼈 — 늘리는 배율(x)이 앞뒤로만 걸린다.
			rest = rig.get_bone_global_rest(upper).affine_inverse() * Transform3D(_elbow_frame(rig, side), rig.get_bone_global_rest(fore).origin)
		rig.set_bone_rest(bone, rest)
		rig.reset_bone_pose(bone)


static func _hinge(side: String) -> Vector3:
	return (HINGE if side == "R" else Vector3(HINGE.x, -HINGE.y, -HINGE.z)).normalized()


static func _elbow_frame(rig: Skeleton3D, side: String) -> Basis:
	var along: Vector3 = rig.get_bone_global_rest(rig.find_bone("hand." + side)).origin - rig.get_bone_global_rest(rig.find_bone("forearm." + side)).origin
	var z: Vector3 = _hinge(side)
	var y: Vector3 = (along - z * along.dot(z)).normalized()
	return Basis(y.cross(z), y, z)


static func _extended(skin: Skin, rig: Skeleton3D, bones: Array[String]) -> Skin:
	for i in range(skin.get_bind_count()):
		if str(skin.get_bind_name(i)).begins_with(PREFIX):
			return skin
	var key: String = skin.resource_path if skin.resource_path != "" else str(skin.get_instance_id())
	key += "/" + bones[0]
	if not _skins.has(key):
		var copy := skin.duplicate() as Skin
		for side: String in ["R", "L"]:
			for name_: String in bones:
				var bone: int = rig.find_bone(name_ + "." + side)
				copy.add_named_bind(name_ + "." + side, rig.get_bone_global_rest(bone).affine_inverse())
		_skins[key] = copy
	return _skins[key]


func _enter_tree() -> void:
	_rig = get_parent() as Skeleton3D
	_arms.clear()
	if _rig == null:
		return
	if not _rig.child_order_changed.is_connected(_keep_last):
		_rig.child_order_changed.connect(_keep_last)
	for side: String in ["R", "L"]:
		var arm: Dictionary = {"side": side}
		arm.upper = _rig.find_bone("upper_arm." + side)
		arm.fore = _rig.find_bone("forearm." + side)
		arm.hand = _rig.find_bone("hand." + side)
		for key: String in BONES:
			arm[key] = _rig.find_bone(key + "." + side)
		if int(arm.jx_wrist) < 0 or int(arm.fore) < 0:
			continue
		arm.fore_rest = _rig.get_bone_rest(arm.fore).basis.get_rotation_quaternion()
		arm.hand_rest = _rig.get_bone_rest(arm.hand).basis.get_rotation_quaternion()
		arm.axis = _rig.get_bone_rest(arm.hand).origin.normalized()
		arm.elbow_rest = _rig.get_bone_rest(arm.jx_elbow).basis.get_rotation_quaternion()
		# 굽히는 축을 아래팔 쉬는 자세 좌표로.
		arm.hinge = (_rig.get_bone_global_rest(arm.fore).basis.inverse() * _hinge(side)).normalized()
		_arms.append(arm)
	find_legs()


func find_legs() -> void:
	_legs.clear()
	if _rig == null:
		_rig = get_parent() as Skeleton3D
	if _rig == null:
		return
	for side: String in ["R", "L"]:
		for entry: Array in LEG_BONES:
			var bone: int = _rig.find_bone(str(entry[0]) + "." + side)
			var follow: int = _rig.find_bone(str(entry[1]) + "." + side)
			if bone < 0 or follow < 0:
				continue
			_legs.append({"bone": bone, "follow": follow,
				"rest": _rig.get_bone_rest(bone).basis.get_rotation_quaternion(),
				"follow_rest": _rig.get_bone_rest(follow).basis.get_rotation_quaternion(),
				# 굽히는 축(모델 옆 방향)을 부모 뼈 좌표로.
				"hinge": (_rig.get_bone_global_rest(_rig.get_bone_parent(bone)).basis.inverse() * Vector3.RIGHT).normalized()})


func _exit_tree() -> void:
	if _rig != null and _rig.child_order_changed.is_connected(_keep_last):
		_rig.child_order_changed.disconnect(_keep_last)


## 나중에 붙는 자세 부품(몸짓·래그돌)보다 늘 뒤에서 돈다.
func _keep_last() -> void:
	if _rig == null or get_parent() != _rig:
		return
	for i in range(get_index() + 1, _rig.get_child_count()):
		if _rig.get_child(i) is SkeletonModifier3D:
			_rig.move_child.call_deferred(self, -1)
			return


func _process_modification() -> void:
	if _rig == null:
		return
	if _shoulders != null:
		_shoulders.follow(swell)
	for arm: Dictionary in _arms:
		var turn: Quaternion = ((arm.fore_rest as Quaternion).inverse() * _rig.get_bone_pose_rotation(arm.fore)).normalized()
		var axis: Vector3 = arm.axis
		# 비틀림(팔 길이 축 둘레) 과 굽힘으로 나눈다: turn = swing * twist
		var along: Vector3 = axis * Vector3(turn.x, turn.y, turn.z).dot(axis)
		var twist := Quaternion(along.x, along.y, along.z, turn.w)
		twist = twist.normalized() if twist.length_squared() > 0.000001 else Quaternion.IDENTITY
		if twist.w < 0.0:
			twist = -twist
		var swing: Quaternion = turn * twist.inverse()
		if swing.w < 0.0:
			swing = -swing
		var half: Quaternion = Quaternion.IDENTITY.slerp(swing, 0.5)
		var at: Vector3 = _rig.get_bone_pose_position(arm.fore)
		_put(arm.jx_fore_a, at, arm.fore_rest * swing, Vector3.ONE)
		_put(arm.jx_fore_b, at, arm.fore_rest * swing * Quaternion.IDENTITY.slerp(twist, 0.5), Vector3.ONE)
		# 팔꿈치: 반만 굽히고, 굽힌 만큼 앞뒤로 늘린다(굽힘이 팔꿈치 축에서 벗어나면 덜).
		var angle: float = swing.get_angle()
		var straight: float = pow(absf(swing.get_axis().dot(arm.hinge)), 2.0) if angle > 0.02 else 0.0
		var fat: float = 1.0 + FAT * (1.0 / maxf(cos(angle * 0.5), 0.5) - 1.0) * straight
		var half_out: Quaternion = (arm.fore_rest as Quaternion) * half * (arm.fore_rest as Quaternion).inverse()
		_put(arm.jx_elbow, at, half_out * (arm.elbow_rest as Quaternion), Vector3(fat, 1.0, 1.0))
		_bend(0 if arm.side == "R" else 1, minf(pow(rad_to_deg(angle) / BEND_FULL, BEND_CURVE), BEND_MAX) * straight)
		# 손목: 굵기만 손을 따라가는 고리 → 반만 꺾이는 고리 → 손
		var bend: Quaternion = ((arm.hand_rest as Quaternion).inverse() * _rig.get_bone_pose_rotation(arm.hand)).normalized()
		if bend.w < 0.0:
			bend = -bend
		var wrist: Vector3 = _rig.get_bone_pose_position(arm.hand)
		var size: Vector3 = _rig.get_bone_pose_scale(arm.hand)
		_put(arm.jx_fore_c, wrist, arm.hand_rest, size)
		_put(arm.jx_wrist, wrist, arm.hand_rest * Quaternion.IDENTITY.slerp(bend, 0.5), size)
	for leg: Dictionary in _legs:
		var swing_out: Quaternion = (_rig.get_bone_pose_rotation(leg.follow) * (leg.follow_rest as Quaternion).inverse()).normalized()
		if swing_out.w < 0.0:
			swing_out = -swing_out
		var bent: float = swing_out.get_angle()
		var aligned: float = pow(absf(swing_out.get_axis().dot(leg.hinge)), 2.0) if bent > 0.02 else 0.0
		var thick: float = 1.0 + FAT * (1.0 / maxf(cos(bent * 0.5), 0.5) - 1.0) * aligned
		_put(leg.bone, _rig.get_bone_pose_position(leg.follow), Quaternion.IDENTITY.slerp(swing_out, 0.5) * (leg.rest as Quaternion), Vector3(1.0, 1.0, thick))


## 굽힌 팔 모양을 amount 만큼 섞는다. 옷장에서 몸 메시를 갈아 끼우면 셰이프 번호를 다시 찾는다.
func _bend(which: int, amount: float) -> void:
	for entry: Array in _bodies:
		if not is_instance_valid(entry[0]):
			continue
		var body: MeshInstance3D = entry[0]
		if body.mesh != entry[1]:
			entry[1] = body.mesh
			entry[2] = body.find_blend_shape_by_name(&"ElbowR")
			entry[3] = body.find_blend_shape_by_name(&"ElbowL")
		var index: int = entry[2 + which]
		if index >= 0 and not is_equal_approx(body.get_blend_shape_value(index), amount):
			body.set_blend_shape_value(index, amount)


func _put(bone: int, at: Vector3, turn: Quaternion, size: Vector3) -> void:
	_rig.set_bone_pose_position(bone, at)
	_rig.set_bone_pose_rotation(bone, turn.normalized())
	_rig.set_bone_pose_scale(bone, size)
