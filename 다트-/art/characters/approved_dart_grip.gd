extends RefCounted
## 승인 오른손은 손목에 강체로 스킨되어 있다. 1인칭 복사 메시만 이 쥐기 자세와 원래 펴진 자세 사이를 보간한다.

const SHAPE := &"ThreeFingerGrip"
const LARGE_SHAPE := &"ThreeFingerGripLarge"
## 손바닥 좌표의 엄지·검지·중지 끝마디 보정. 자루 둘레의 서로 다른 세 면에 맞춘다.
const PAD_OFFSETS: Array[Vector3] = [
	Vector3(-0.0209, -0.0167, 0.0162), Vector3(0.021865, -0.018622, -0.000214), Vector3(0.013144, 0.005941, 0.006699)]
const LARGE_PAD_OFFSETS: Array[Vector3] = [
	Vector3(-0.005047, -0.024178, 0.006202), Vector3(0.038005, -0.015348, 0.007589), Vector3(0.021545, 0.006937, 0.000345)]
const PAD_ANGLES := Vector3(218.5, 83.5, -6.5)
## 손목 뼈 기준. +X는 새끼에서 엄지, +Y는 손목에서 손끝, +Z는 손바닥 안쪽.
const PALM := Basis(Vector3(0.7846, 0.0, 0.62), Vector3.UP, Vector3(-0.62, 0.0, 0.7846))
## 손바닥 길이 축 기준, 아래팔이 손목에서 살짝 손등 쪽으로 이어진다.
const ELBOW_DIRECTION := PALM * Vector3(0.03, -1.0, -0.18)
const JOINTS: Array[Vector3] = [
	Vector3(0.112, 0.153, 0.179), Vector3(0.110, 0.152, 0.179),
	Vector3(0.108, 0.150, 0.177), Vector3(0.106, 0.149, 0.175),
]
const FLEXION: Array[Vector3] = [
	Vector3(66, 62, 21), Vector3(58, 57, 18), Vector3(42, 35, 13), Vector3(43, 40, 16),
]
## 승인 손등 쪽으로 편 자세. 검지부터 새끼 순서로 밑·가운데·끝마디 각도다.
const OPEN_FLEX: Array[Vector3] = [Vector3(-16, -12, -4), Vector3(-14, -10, -4), Vector3(-10, -6, -2), Vector3(-6, -4, 0)]
const OPEN_SPREAD := Vector4(-6, -2, 3, 8)
const OPEN_THUMB := Vector3(-12, -18, -6)
## 가리키는 자세(2026-12-15). 각도 표의 손가락 순서는 새끼·약지·중지·검지다(_bend 의 influences 와 같다).
const POINT_FLEX: Array[Vector3] = [Vector3(80, 92, 45), Vector3(82, 92, 45), Vector3(82, 92, 45), Vector3(-8, -10, -4)]
const POINT_SPREAD := Vector4(-5, -2, 1, 2)
const POINT_THUMB := Vector3(-14, -52, -8)
## 팔을 앞으로 뻗으면 위팔 살의 잘린 끝이 소매 밖으로 나와 톱니처럼 보인다 → 가리킬 때만 그 끝을 소매 속으로 늘인다.
## 어깨 관절에서 팔 방향으로 잰 거리(m): x 까지는 다 늘이고 y 에서 그대로다.
const SLEEVE_EDGE := Vector2(0.165, 0.235)
const SLEEVE_TUCK: float = 0.07
const FINGER_COLUMNS := Vector4(-0.042, -0.013, 0.013, 0.042)
const SPREAD := Vector4(-8.0, -4.0, 2.0, 9.0)
const DEPTH := Vector3(0.002, 0.011, 0.022)
## 마디 경계에서 회전이 0 → 1 로 넘어가는 폭(손바닥 좌표 y, 위아래로 각각).
const JOINT_BAND: float = 0.011
const THUMB_ROOT := Vector3(0.049, 0.043, 0.004)
const THUMB_JOINT := Vector3(0.080, 0.086, 0.015)
const THUMB_FLEXION := Vector3(24, 32, 17)


## 다트 자루 중심과 길이 방향을 쥔 손의 손목 좌표로 돌려준다.
## [카드 집기 — 2026-12-19 사용자 "손가락과 손가락이 맞닿는 부분으로 카드를 끼우고 기울이면"] 손바닥 좌표.
## 다트를 쥔 손 모양에서 엄지 끝과 검지 끝은 2.6mm 사이로 맞닿아 있다 → 그 사이(CARD_PINCH)에 카드 아래 귀퉁이를 끼운다.
## CARD_FACE = 카드 면이 보는 쪽(엄지 배 → 검지 배) · CARD_TILT = 손가락이 뻗는 쪽에서 새끼 쪽으로 눕힌 각(도).
## CARD_INSET = 카드 귀퉁이에서 집는 점까지(m). 이 값에서 카드 판을 뚫는 손 살은 0 이다(저장소 밖 측정 도구).
const CARD_PINCH := Vector3(0.053, 0.1108, 0.0823)
const CARD_FACE := Vector3(-0.37, 0.79, -0.50)
const CARD_TILT: float = 24.0
const CARD_INSET := Vector2(0.030, 0.018)


## 카드 가운데 자리(손목 뼈 기준, size = 손바닥 좌표로 잰 카드 크기). x = 카드 가로 · y = 면 · −z = 카드가 뻗는 쪽.
static func card(size: Vector2) -> Transform3D:
	var face: Vector3 = CARD_FACE.normalized()
	var ahead: Vector3 = Vector3.BACK.slide(face).normalized()
	var across: Vector3 = face.cross(ahead)
	if across.x > 0.0:
		across = -across
	var tall: Vector3 = ahead.rotated(ahead.cross(across).normalized(), deg_to_rad(CARD_TILT))
	var wide: Vector3 = tall.cross(face)
	# 새끼 쪽 귀퉁이를 집어 카드가 엄지 쪽으로 펼쳐진다 — 반대쪽이면 카드가 손바닥 안으로 들어간다.
	var center: Vector3 = CARD_PINCH + tall * (size.y * 0.5 - CARD_INSET.y) \
		- wide * (size.x * 0.5 - CARD_INSET.x) * signf(wide.dot(across))
	return Transform3D(PALM * Basis(wide, face, -tall), PALM * center)


## 내 화면(1인칭)에서 카드를 든 손이 과녁을 보는 축. 카드가 뻗는 쪽에서 엄지 면이 보이게 CARD_LEAN 만큼 세운다 —
## 다트처럼 앞으로 똑바로 겨누면 카드가 옆날만 보여 얇은 줄이 된다.
const CARD_LEAN: float = 46.0


static func card_aim() -> Transform3D:
	var held: Transform3D = card(Vector2(0.1, 0.1))
	var ahead: Vector3 = -held.basis.z * cos(deg_to_rad(CARD_LEAN)) + held.basis.y * sin(deg_to_rad(CARD_LEAN))
	var side: Vector3 = held.basis.x
	return Transform3D(Basis(side, (-ahead).cross(side).normalized(), -ahead), PALM * CARD_PINCH)


static func barrel(large: bool) -> Transform3D:
	var center := Vector3(0.057555, 0.097399, 0.068694) if large else Vector3(0.042718, 0.100762, 0.070292)
	var back := (Vector3(1.0, 0.015623, -0.381852) if large else Vector3(1.0, -0.248788, -0.611394)).normalized()
	var up: Vector3 = (Vector3.BACK - back * back.z).normalized()
	return Transform3D(PALM * Basis(up.cross(back), up, back), PALM * center)


## 원본 엄지 끝에는 아래팔의 가중치도 섞여 있다. 1인칭 복사본에서만 끝마디를 손목에 고정한다.
static func bind_thumb(arrays: Array, skin: Skin, hand_rest: Transform3D) -> void:
	var hand: int = _hand_bind(skin)
	if hand < 0:
		return
	var to_palm := (hand_rest * Transform3D(PALM, Vector3.ZERO)).affine_inverse()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES].duplicate()
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS].duplicate()
	var stride: int = bones.size() / vertices.size()
	for i in range(vertices.size()):
		var p: Vector3 = to_palm * vertices[i]
		if p.x < 0.044 or p.x > 0.11 or p.y < 0.045 or p.y > 0.123 or absf(p.z) > 0.056:
			continue
		var blend: float = smoothstep(0.044, 0.066, p.x) * smoothstep(0.045, 0.08, p.y)
		var first: int = i * stride
		var slot: int = first
		for j in range(first, first + stride):
			if bones[j] == hand:
				slot = j
				break
			if weights[j] < weights[slot]:
				slot = j
		bones[slot] = hand
		for j in range(first, first + stride):
			weights[j] *= 1.0 - blend
		weights[slot] += blend
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights


static func surface_pose(arrays: Array, skin: Skin, hand_rest: Transform3D, large: bool, side: StringName = &"hand.R", palm: Basis = PALM, opened: bool = false) -> Array:
	var shape: Array = []
	shape.resize(Mesh.ARRAY_MAX)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].duplicate()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL].duplicate()
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var hand_bind: int = _hand_bind(skin, side)
	if hand_bind >= 0:
		var from_palm := hand_rest * Transform3D(palm, Vector3.ZERO)
		var to_palm := from_palm.affine_inverse()
		var joints: Array[Transform3D] = _joint_transforms(OPEN_FLEX, OPEN_SPREAD, OPEN_THUMB) if opened else _joint_transforms()
		var socket := Transform3D(PALM.inverse(), Vector3.ZERO) * barrel(large)
		var contacts: Array[Vector3] = []
		for digit in range(3):
			var angle: float = deg_to_rad(PAD_ANGLES[digit])
			contacts.append(socket.basis * Vector3(cos(angle), sin(angle), 0))
		var influences: int = bones.size() / points.size()
		for index in range(points.size()):
			var offset: int = index * influences
			var hand_weight: float = 0.0
			for influence in range(influences):
				if bones[offset + influence] == hand_bind:
					hand_weight += weights[offset + influence]
			if hand_weight <= 0.5:
				continue
			var point: Vector3 = to_palm * points[index]
			if point.y <= 0.038:
				continue
			var normal: Vector3 = to_palm.basis * normals[index]
			var bent: PackedVector3Array = _bend(point, normal, joints)
			if not opened:
				_seat_pads(point, bent, socket, contacts, large)
			if side == &"hand.L":
				var thumb := smoothstep(0.053,0.066,point.x)*smoothstep(0.067,0.099,point.y)*(1.0-smoothstep(0.119,0.132,point.y))
				var fingers := _middle_weight(point)*smoothstep(0.147,0.176,point.y)*(1.0-thumb)
				# The thumb pad and the two fingertips straddle the thin packet.
				bent[0].z = lerpf(bent[0].z,0.077,thumb)
				bent[0].z = lerpf(bent[0].z,0.063,fingers)
			points[index] = from_palm * bent[0]
			normals[index] = (from_palm.basis * bent[1]).normalized()
	shape[Mesh.ARRAY_VERTEX] = points
	shape[Mesh.ARRAY_NORMAL] = normals
	shape[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
	return shape


## 예전 손(기본 캐릭터 3인칭)의 가리키는 모양. arm_rests = [위팔, 아래팔] 쉬는 자세 원점(소매 속으로 늘이는 방향).
static func point_pose(arrays: Array, skin: Skin, hand_rest: Transform3D, arm_rests: Array[Vector3]) -> Array:
	var shape: Array = []
	shape.resize(Mesh.ARRAY_MAX)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].duplicate()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL].duplicate()
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var hand_bind: int = _hand_bind(skin)
	var upper_bind: int = _hand_bind(skin, &"upper_arm.R")
	var from_palm := hand_rest * Transform3D(PALM, Vector3.ZERO)
	var to_palm := from_palm.affine_inverse()
	var joints: Array[Transform3D] = _joint_transforms(POINT_FLEX, POINT_SPREAD, POINT_THUMB)
	var along: Vector3 = arm_rests[0].direction_to(arm_rests[1])
	var influences: int = bones.size() / points.size()
	for index in range(points.size()):
		var hand_weight: float = 0.0
		var upper_weight: float = 0.0
		for offset in range(index * influences, (index + 1) * influences):
			if bones[offset] == hand_bind:
				hand_weight += weights[offset]
			elif bones[offset] == upper_bind:
				upper_weight += weights[offset]
		if upper_weight > 0.5:
			var depth: float = (points[index] - arm_rests[0]).dot(along)
			points[index] -= along * SLEEVE_TUCK * (1.0 - smoothstep(SLEEVE_EDGE.x, SLEEVE_EDGE.y, depth))
		var point: Vector3 = to_palm * points[index]
		if hand_weight > 0.5 and point.y > 0.038:
			var bent: PackedVector3Array = _bend(point, to_palm.basis * normals[index], joints)
			points[index] = from_palm * bent[0]
			normals[index] = (from_palm.basis * bent[1]).normalized()
	shape[Mesh.ARRAY_VERTEX] = points
	shape[Mesh.ARRAY_NORMAL] = normals
	shape[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
	return shape


static func _hand_bind(skin: Skin, side: StringName = &"hand.R") -> int:
	for index in range(skin.get_bind_count()):
		if skin.get_bind_name(index) == side:
			return index
	return -1


## 끝마디에서 손가락 배가 팔각 자루에 눌리는 부분만 해당 면을 따라 편다.
static func _seat_pads(rest: Vector3, bent: PackedVector3Array, socket: Transform3D, contacts: Array[Vector3], large: bool) -> void:
	var index: float = _index_weight(rest)
	var thumb: float = smoothstep(0.053, 0.066, rest.x) * smoothstep(0.051, 0.094, rest.y) * (1.0 - smoothstep(0.119, 0.132, rest.y))
	var fingers: float = smoothstep(0.112, 0.153, rest.y) * (1.0 - thumb)
	var weights := Vector3(thumb, index * fingers, (1.0 - index) * _middle_weight(rest) * fingers)
	var offsets: Array[Vector3] = LARGE_PAD_OFFSETS if large else PAD_OFFSETS
	var size: float = DartView.LARGE_SIZE if large else 1.0
	var point: Vector3 = bent[0] + offsets[0] * weights.x + offsets[1] * weights.y + offsets[2] * weights.z
	if large:
		# 굵은 자루의 앞쪽에서는 약지 끝을 손바닥 쪽으로 조금 더 접는다.
		point -= socket.basis.y * 0.023 * (1.0 - _middle_weight(rest)) * smoothstep(0.14, 0.185, rest.y)
	var relative: Vector3 = point - socket.origin
	var along: float = relative.dot(socket.basis.z)
	# 끝마디는 지정한 면에 닿고 중간 마디는 자루 옆을 돌아 손바닥으로 이어진다.
	var base_side: Vector3 = (socket.basis.x - socket.basis.y * 0.6).normalized()
	var free: float = clampf(1.0 - weights.x - weights.y - weights.z, 0.0, 1.0)
	var side: Vector3 = (base_side * free + contacts[0] * weights.x + contacts[1] * weights.y + contacts[2] * weights.z).normalized()
	var radius: float = (0.00515 * size / 0.52 + along * 0.026)
	var radial: Vector3 = relative - socket.basis.z * along
	var nearby: float = 1.0 - smoothstep(radius * 2.5, radius * 4.5, radial.length())
	var on_barrel: float = 1.0 - smoothstep(0.025 * size / 0.52, 0.036 * size / 0.52, absf(along))
	var face: float = radius * lerpf(cos(PI / 8.0), 1.15, free)
	point += side * maxf(0.0, face - relative.dot(side)) * nearby * on_barrel
	bent[0] = point


## 손끝의 경계는 손바닥 깊이에 따라 기울어져 있다. 서로 떨어진 끝마디끼리 가중치를 섞지 않는다.
static func _index_weight(p: Vector3) -> float:
	var width: float = lerpf(0.005, 0.00012, smoothstep(0.143, 0.169, p.y))
	return smoothstep(-width, width, p.x - 0.25 * p.z - 0.02547)


static func _middle_weight(p: Vector3) -> float:
	var width: float = lerpf(0.005, 0.00035, smoothstep(0.143, 0.169, p.y))
	return smoothstep(-width, width, p.x - 0.25 * p.z - 0.08 * p.y + 0.01556)


static func _joint_transforms(flex: Array[Vector3] = FLEXION, spread: Vector4 = SPREAD, thumb: Vector3 = THUMB_FLEXION) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	for finger in range(JOINTS.size()):
		for joint in range(3):
			var center := Vector3(FINGER_COLUMNS[finger], JOINTS[finger][joint], DEPTH[joint])
			var turn := Basis(Vector3.RIGHT, deg_to_rad(flex[finger][joint]))
			if joint == 0:
				turn = Basis(Vector3.BACK, deg_to_rad(-spread[finger])) * turn
			transforms.append(Transform3D(turn, center - turn * center))
	var opposition := Basis(Vector3.BACK, deg_to_rad(thumb.y)) * Basis(Vector3.RIGHT, deg_to_rad(thumb.x))
	var tip := Basis(Vector3(1, 0, 1).normalized(), deg_to_rad(thumb.z))
	transforms.append(Transform3D(opposition, THUMB_ROOT - opposition * THUMB_ROOT))
	transforms.append(Transform3D(tip, THUMB_JOINT - tip * THUMB_JOINT))
	return transforms


## 마디 회전(중심을 지나는 축 둘레 회전)을 amount(0~1)만큼만 적용한다. 돌려주는 값 = [점, 법선].
## [2026-11-29] 예전에는 마디 경계에서 "안 돈 자리"와 "다 돈 자리"를 직선으로 섞었다(선형 블렌드).
## 직선으로 섞으면 두 자리 사이 현(弦) 쪽으로 점이 끌려와 굽힌 마디 안쪽 살이 줄고 말려 들어간다
## (사용자 지적 "면이 말려 들어간다" · 선형 블렌드 스키닝의 사탕 포장지/팔꿈치 꺼짐과 같은 원인).
## 회전각을 나눠 돌리면 점이 축에서 같은 거리를 지키며 호(弧)를 따라가 마디 두께가 그대로다
## (듀얼 쿼터니언 스키닝이 부피를 지키는 원리를 한 축 마디에 쓴 것).
static func _turn_part(pose: Transform3D, amount: float, point: Vector3, normal: Vector3) -> PackedVector3Array:
	if amount <= 0.0:
		return PackedVector3Array([point, normal])
	var full: Quaternion = pose.basis.get_rotation_quaternion()
	var turned := Basis(Quaternion.IDENTITY.slerp(full, minf(amount, 1.0)))
	var center: Vector3 = _pivot(pose)
	return PackedVector3Array([center + turned * (point - center), turned * normal])


## 회전 변환 pose(마디 중심 c 를 축으로 돈 회전 — 이동 = c − R·c)의 회전축 위 한 점.
## 축에 수직인 면에서 (I − R) = 2·sin(θ/2) 배 + (θ − π)/2 회전이므로, 그 역으로 이동에서 중심을 되찾는다.
static func _pivot(pose: Transform3D) -> Vector3:
	var q: Quaternion = pose.basis.get_rotation_quaternion()
	var angle: float = q.get_angle()
	if angle < 0.0001:
		return Vector3.ZERO
	var axis: Vector3 = q.get_axis().normalized()
	var shift: Vector3 = pose.origin - axis * pose.origin.dot(axis)
	return Basis(axis, -(angle - PI) * 0.5) * shift / (2.0 * sin(angle * 0.5))


## 각 마디는 중심을 축으로 돈다. 마디 경계에서는 회전각을 나눠 돌린다(_turn_part — 직선 보간 대신).
static func _bend(point: Vector3, normal: Vector3, joints: Array[Transform3D]) -> PackedVector3Array:
	# 엄지와 손바닥 사이가 벌어진 지점에서는 가중치 경계가 검지 쪽 피부에 걸리지 않게 좁힌다.
	var thumb_clear: float = smoothstep(0.069, 0.084, point.y)
	var thumb_edge: float = smoothstep(lerpf(0.048, 0.057, thumb_clear), lerpf(0.067, 0.064, thumb_clear), point.x)
	var thumb: float = thumb_edge * (1.0 - smoothstep(0.119, 0.132, point.y)) * smoothstep(0.046, 0.069, point.y)
	var thumb_index: int = JOINTS.size() * 3
	var thumb_base: Transform3D = joints[thumb_index]
	var thumb_tip: Transform3D = joints[thumb_index + 1]
	var tip_weight: float = smoothstep(0.076, 0.096, point.y)
	# 끝마디 → 밑마디 순서로(끝마디는 밑마디가 돈 뒤의 자리에 실려 간다). 엄지 경계(thumb)도 각을 나눠 돌린다.
	var tip_turned: PackedVector3Array = _turn_part(thumb_tip, tip_weight * thumb, point, normal)
	var thumb_turned: PackedVector3Array = _turn_part(thumb_base, thumb, tip_turned[0], tip_turned[1])
	var bent_point: Vector3 = thumb_turned[0]
	var bent_normal: Vector3 = thumb_turned[1]
	var pinky: float = smoothstep(-0.031, -0.021, point.x)
	var ring: float = _middle_weight(point)
	var middle: float = _index_weight(point)
	var influences := Vector4(1.0 - pinky, pinky - ring, ring - middle, middle)
	for finger in range(4):
		var amount: float = influences[finger] * (1.0 - thumb)
		if amount <= 0.0:
			continue
		var finger_point: Vector3 = point
		var finger_normal: Vector3 = normal
		for joint in [2, 1, 0]:
			var height: float = JOINTS[finger][joint]
			var blend: float = smoothstep(height - JOINT_BAND, height + JOINT_BAND, point.y)
			var turned: PackedVector3Array = _turn_part(joints[finger * 3 + joint], blend, finger_point, finger_normal)
			finger_point = turned[0]
			finger_normal = turned[1]
		bent_point += (finger_point - point) * amount
		bent_normal += (finger_normal - normal) * amount
	return PackedVector3Array([bent_point, bent_normal])
