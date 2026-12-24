extends RefCounted
## [머리 재기] 지금 입은 캐릭터 · 헤어의 머리 겉면을 재서 모자 · 끈 · 안경다리 자리를 정한다. 디자인 담당 소유.
## class_name 을 만들지 않고 preload 로 부른다. 쓰는 곳: player_outfit.gd(모자 받침 · 안경) · outfit_extras.gd(끈 · 머리띠 · 귀덮개).
##
## [왜 새로 만들었나] 2026-12-24 사용자 "안대 끈이 이상하게 배치된다 · 꾸미기가 제대로 적용이 안 되는 것 같다":
##   - 머리 · 얼굴은 몸(Body) 아래 조각(BodyHead · BodyFace)으로 갈라져 있는데(character_prop_grip.gd attach_pieces),
##     예전 재기는 몸만 봐서 끈이 이마에서 끊기거나 1m 밖으로 날아갔다 → 조각까지 모두 잰다.
##   - 모자 받침이 머리 꼭대기(1.785 m)에 붙박여 모자가 접시처럼 얹혔다 → 이마선에 걸치는 비스듬한 면에 씌운다.
## [좌표] 뼈대 공간(쉬는 자세, m) · 정면 −Z · 캐릭터 오른쪽 +X. 각도 = 위에서 본 방향(0 = 앞 · +90° = 오른쪽 · 180° = 뒤).

const NpcOutfit = preload("res://art/pub/npc_outfit.gd")

## 위에서 본 머리 가운데(x, z).
const CENTER := Vector2(0.0, -0.075)
## 모자 테가 걸치는 면: 머리 가운데(z = HAT_Z)에서 높이 HAT_Y, 앞으로 갈수록 HAT_SLOPE 만큼 올라간다(앞 이마 1.71 · 뒤통수 1.655).
const HAT_Y: float = 1.684
const HAT_Z: float = -0.070
const HAT_SLOPE: float = 0.168
## 모자 속으로 눌러 넣은 헤어의 바깥선(가로 · 앞뒤 반지름). character_looks.gd _under_hat 이 이 안으로 모은다.
const HAT_RADII := Vector2(0.170, 0.180)
## 모자 부품이 만들어진 머리 구멍 반지름(outfit_hats.gd).
const HAT_BORE: float = 0.172
## 모자 테와 머리 사이.
const HAT_GAP: float = 0.005
## 귀(머리띠 · 끈은 귀를 재지 않는다): |x| 가 이보다 크고 높이가 이보다 낮은 곳.
const EAR_X: float = 0.138
const EAR_TOP: float = 1.618

static var _clouds: Dictionary = {}
## 모자 받침을 잰 결과(머리 모양 → 자리). 2026-12-24 렉: 모자를 쓴 사람은 옷을 입힐 때마다 머리 점 수만 개를 다시 훑어 25~35 ms 가 들었다.
static var _seats: Dictionary = {}


## 머리 겉면의 점들. hair = 헤어까지(거짓이면 얼굴 · 두피만). 같은 메시는 한 번만 꺼낸다.
static func cloud(skeleton: Skeleton3D, hair: bool = true) -> PackedVector3Array:
	var all := PackedVector3Array()
	for mesh: Mesh in _head_meshes(skeleton, hair):
		var key: int = mesh.get_instance_id()
		if not _clouds.has(key):
			_clouds[key] = _head_points(mesh)
		all.append_array(_clouds[key])
	return all


static func _head_meshes(skeleton: Skeleton3D, hair: bool) -> Array[Mesh]:
	var found: Array[Mesh] = []
	for path: String in ["Body", "Body/BodyHead", "Body/BodyFace"] + (["Hair_01", "CharacterParts"] if hair else []):
		var node := skeleton.get_node_or_null(path) as MeshInstance3D
		if node != null and node.mesh != null:
			found.append(node.mesh)
	return found


## 머리 모양 이름표: 같은 메시들로 된 머리는 같은 값 → 잰 결과를 다시 쓴다. more = 재는 방법(모자 종류).
static func _shape_key(skeleton: Skeleton3D, more: Array) -> Array:
	var key: Array = more.duplicate()
	for mesh: Mesh in _head_meshes(skeleton, true):
		key.append(mesh.get_instance_id())
	return key


static func _seat_node(head: Node3D, at: Transform3D) -> Node3D:
	var seat := Node3D.new()
	seat.name = "Approved_hat"
	head.add_child(seat)
	seat.transform = at * Transform3D(Basis.IDENTITY, -(NpcOutfit.HEAD_AXIS + Vector3(0, NpcOutfit.HAT_BASE_Y, 0)))
	return seat


## 메시에서 머리 높이의 점만 고른다. 면이 큰 헤어는 모서리를 6 mm 마다 나눈 점도 넣는다.
static func _head_points(mesh: Mesh) -> PackedVector3Array:
	var points := PackedVector3Array()
	for surface in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for p: Vector3 in verts:
			if p.y > 1.40 and absf(p.x) < 0.30:
				points.append(p)
		if arrays[Mesh.ARRAY_INDEX] == null or verts.size() > 30000:
			continue
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for t in range(0, order.size(), 3):
			if verts[order[t]].y < 1.45:
				continue
			for e in range(3):
				var a: Vector3 = verts[order[t + e]]
				var b: Vector3 = verts[order[t + (e + 1) % 3]]
				var pieces: int = int(a.distance_to(b) / 0.006)
				for k in range(1, pieces):
					points.append(a.lerp(b, float(k) / pieces))
	return points


static func _is_ear(p: Vector3) -> bool:
	return absf(p.x) > EAR_X and p.y < EAR_TOP and p.z > -0.12 and p.z < 0.03


# ─────────────────────────────── 바깥선 ───────────────────────────────

## 앞에서 본 머리 바깥선(x, y): z 띠 안 겉면(귀 빼고)의 볼록 껍질. grow = 바깥으로 더 띄움.
static func front_hull(skeleton: Skeleton3D, z: float, half: float, grow: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for p: Vector3 in cloud(skeleton):
		if absf(p.z - z) < half and p.y > 1.50 and not _is_ear(p):
			points.append(Vector2(p.x, p.y))
	return _grown(points, Vector2(0, 1.62), grow)


## 위에서 본 바깥선(x, z): y 띠 안 겉면.
static func top_hull(skeleton: Skeleton3D, y: float, half: float, grow: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for p: Vector3 in cloud(skeleton):
		if absf(p.y - y) < half and not _is_ear(p):
			points.append(Vector2(p.x, p.z))
	return _grown(points, CENTER, grow)


static func _grown(points: PackedVector2Array, center: Vector2, grow: float) -> PackedVector2Array:
	# 잴 것이 없어도(메시가 없는 모형) 머리만 한 원은 남긴다 → 끈이 멀리 날아가지 않는다.
	for k in range(16):
		points.append(center + Vector2.from_angle(TAU * k / 16.0) * 0.10)
	var hull: PackedVector2Array = Geometry2D.convex_hull(points)
	for k in range(hull.size()):
		hull[k] += (hull[k] - center).normalized() * grow
	return hull


## 껍질에서 가운데(center)로부터 angle 쪽으로 쏜 선이 닿는 점.
static func ray(hull: PackedVector2Array, center: Vector2, angle: float) -> Vector2:
	var way := Vector2.from_angle(angle)
	for k in range(hull.size() - 1):
		var hit: Variant = Geometry2D.segment_intersects_segment(center, center + way, hull[k], hull[k + 1])
		if hit is Vector2:
			return hit
	return center + way * 0.17


## 머리를 한 바퀴 감는 끈의 점들(팽팽한 끈 = 볼록 껍질 위). heights = [[각도(°), 높이], …] 앞(0)에서 오른쪽으로 한 바퀴.
## half = 끈 폭의 절반 · lift = 겉면에서 뜨는 거리.
static func wrap(skeleton: Skeleton3D, heights: Array, half: float, lift: float, count: int = 40) -> PackedVector3Array:
	var levels := PackedFloat32Array()
	levels.resize(360)
	for d in range(360):
		levels[d] = _height_at(heights, float(d))
	var flat := PackedVector2Array()
	for p: Vector3 in cloud(skeleton):
		if p.y < 1.55 or p.y > 1.80 or _is_ear(p):
			continue
		var angle: int = posmod(int(rad_to_deg(atan2(p.x, CENTER.y - p.z))), 360)
		if absf(p.y - levels[angle]) < half + 0.003:
			flat.append(Vector2(p.x, p.z))
	var hull: PackedVector2Array = _grown(flat, CENTER, lift)
	var points := PackedVector3Array()
	for k in range(count):
		var turn: float = 360.0 * k / count
		var at: Vector2 = ray(hull, CENTER, deg_to_rad(turn) - PI / 2.0)
		points.append(Vector3(at.x, _height_at(heights, turn), at.y))
	return points


static func _height_at(heights: Array, turn: float) -> float:
	for k in range(heights.size()):
		var a: Array = heights[k]
		var b: Array = heights[(k + 1) % heights.size()]
		var end: float = float(b[0]) if k + 1 < heights.size() else float(b[0]) + 360.0
		if turn >= float(a[0]) and turn <= end:
			return lerpf(a[1], b[1], smoothstep(float(a[0]), end, turn))
	return float(heights[0][1])


# ─────────────────────────────── 얼굴 자리 ───────────────────────────────

## 옆얼굴의 x(양수). hair = 거짓이면 살갗만 잰다(안경다리는 살갗을 따라가고 머리카락 밑으로 들어간다).
static func temple(skeleton: Skeleton3D, y: float, z: float, hair: bool = false) -> float:
	var widest: float = 0.0
	for p: Vector3 in cloud(skeleton, hair):
		if absf(p.y - y) < 0.010 and absf(p.z - z) < 0.010:
			widest = maxf(widest, absf(p.x))
	return clampf(widest, 0.105, 0.168)


## 얼굴 앞면의 z(가장 앞으로 나온 곳). x · y 둘레 reach 안에서 잰다.
static func face_front(skeleton: Skeleton3D, x: float, y: float, reach: float = 0.008) -> float:
	var front: float = 0.0
	for p: Vector3 in cloud(skeleton, false):
		if p.z < front and absf(p.x - x) < reach and absf(p.y - y) < reach:
			front = p.z
	return front if front < -0.05 else -0.225


## at 둘레(reach 안)의 겉면이 at 을 지나는 판(법선 out)보다 얼마나 튀어나왔나 → 납작한 장식을 그만큼 띄우면 묻히지 않는다.
static func over(skeleton: Skeleton3D, at: Vector3, out: Vector3, reach: float) -> float:
	var highest: float = -0.02
	for p: Vector3 in cloud(skeleton):
		var off: Vector3 = p - at
		if off.length_squared() < 0.01 and off.slide(out).length() < reach:
			highest = maxf(highest, off.dot(out))
	return minf(highest, 0.04)


# ─────────────────────────────── 모자 받침 ───────────────────────────────

## 모자가 걸치는 면의 높이.
static func hat_level(z: float) -> float:
	return HAT_Y - HAT_SLOPE * (z - HAT_Z)


## 모자 받침: 지금 머리(헤어 포함) 둘레에 맞춘 자리 · 기울기 · 크기. 모자는 이 받침 아래에서 예전처럼 HEAD_AXIS · HAT_BASE_Y 에 만든다.
static func hat_seat(skeleton: Skeleton3D, head: Node3D) -> Node3D:
	var key: Array = _shape_key(skeleton, ["테"])
	if not _seats.has(key):
		_seats[key] = _measure_rim(skeleton)
	return _seat_node(head, _seats[key])


static func _measure_rim(skeleton: Skeleton3D) -> Transform3D:
	var low := Vector2(-0.12, -0.20)
	var high := Vector2(0.12, 0.05)
	var rim := PackedVector2Array()
	for p: Vector3 in cloud(skeleton):
		if absf(p.y - hat_level(p.z)) < 0.009 and p.y > 1.60:
			rim.append(Vector2(p.x, p.z))
			low = low.min(rim[-1])
			high = high.max(rim[-1])
	var half := Vector2(maxf(-low.x, high.x), (high.y - low.y) * 0.5)
	var middle := Vector2(0.0, (high.y + low.y) * 0.5)
	# 네모난 머리(납작머리)는 대각선이 타원 밖으로 나간다 → 그만큼 넓힌다.
	var over: float = 1.0
	for q: Vector2 in rim:
		over = maxf(over, ((q - middle) / half).length())
	half = half * minf(over, 1.10) + Vector2.ONE * HAT_GAP
	var fit := Vector3(clampf(half.x / HAT_BORE, 0.78, 1.12), 1.0, clampf(half.y / HAT_BORE, 0.82, 1.16))
	fit.y = clampf(sqrt(fit.x * fit.z), 0.92, 1.05)
	return Transform3D(Basis(Vector3.RIGHT, atan(HAT_SLOPE)) * Basis.from_scale(fit), Vector3(0, hat_level(middle.y), middle.y))


## 머리 위에 얹는 모자(파티 고깔)의 받침: 정수리에서 side 만큼 옆 · radius 만한 둘레가 헤어에 닿는 높이.
static func top_seat(skeleton: Skeleton3D, head: Node3D, side: float, radius: float) -> Node3D:
	var key: Array = _shape_key(skeleton, ["정수리", side, radius])
	if not _seats.has(key):
		_seats[key] = _measure_top(skeleton, side, radius)
	return _seat_node(head, _seats[key])


static func _measure_top(skeleton: Skeleton3D, side: float, radius: float) -> Transform3D:
	var at := Vector2(side, -0.065)
	var level: float = 1.70
	for p: Vector3 in cloud(skeleton):
		var away: float = Vector2(p.x, p.z).distance_to(at)
		if away > radius * 0.75 and away < radius * 1.05:
			level = maxf(level, p.y)
	return Transform3D(Basis(Vector3.BACK, -side * 5.0), Vector3(at.x, level - 0.010, at.y))
