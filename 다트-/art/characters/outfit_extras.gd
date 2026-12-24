extends RefCounted
## 꾸미기 소품 모음(2026-11-30 사용자 요청 "대머리도 추가하고 튜브·헤드셋 같은 다양한 꾸밀 것들을 넣어 줘"). 디자인 담당 소유.
## class_name 을 만들지 않고 preload 로 부른다. player_outfit.gd 가 칸마다 부른다: 머리(ears)·목(neck)·허리(waist)·등(back) + 새 모자·안경.
##
## [좌표] 뼈대 공간(쉬는 자세, m) · 정면 −Z · 캐릭터 오른쪽 +X. 머리뼈·가슴뼈·등뼈 받침(NpcOutfit.on_bone)에 붙어 같이 움직인다.
## [치수] 몸·헤어 크기가 캐릭터마다 달라, 입힐 때 지금 입은 메시의 바깥선을 재서 그 위에 얹는다 → 어느 헤어·어느 캐릭터에나 맞는다.
##   머리(끈·머리띠·귀덮개·안경다리)는 outfit_head.gd 가, 몸통(목·허리·등)은 아래 "바깥선 재기"가 잰다. 모자는 outfit_hats.gd.
## [무게] 소품 하나 = 메시 하나(outfit_clay.gd). 같은 캐릭터·같은 소품은 한 번만 만들어 같이 쓴다.
## [팔] 튜브처럼 허리에서 튀어나온 소품은 GUARDS 에 막대를 적는다 → 팔이 소품을 뚫지 않게 벌어진다(character_pose_safety.gd).

const Clay = preload("res://art/characters/outfit_clay.gd")
const NpcOutfit = preload("res://art/pub/npc_outfit.gd")
const MeshKit = preload("res://art/mesh_kit.gd")
const RoundKit = preload("res://art/pub/round_kit.gd")
const Head = preload("res://art/characters/outfit_head.gd")

## 모자 칸에서 머리카락을 누르지 않는 것(머리띠·고리): 고양이 귀 · 토끼 귀 · 천사 고리.
const HEADBAND_HATS: Array[int] = [10, 11, 12]
## 팔이 피할 막대: 허리 번호 → [뼈, 끝 a, 끝 b, 반지름] 들.
const GUARDS: Dictionary = {
	1: TUBE_GUARD,
	2: TUBE_GUARD,
	3: TUBE_GUARD,
}
const TUBE_GUARD: Array = [
	["spine", Vector3(-0.11, 0.895, -0.15), Vector3(0.11, 0.895, -0.15), 0.065],
	["spine", Vector3(-0.11, 0.91, 0.13), Vector3(0.11, 0.91, 0.13), 0.065],
	["spine", Vector3(0.195, 0.90, -0.10), Vector3(0.195, 0.91, 0.08), 0.060],
	["spine", Vector3(-0.195, 0.90, -0.10), Vector3(-0.195, 0.91, 0.08), 0.060],
]
const GUARD_META := &"outfit_guards"

## 얼굴 자리(승인 얼굴): 눈알 가운데 · 안경다리 · 귀.
const LENS := Vector3(0.068, 1.590, -0.248)
const EAR := Vector3(0.162, 1.562, -0.052)
## 윗입술 높이(코끝과 입 사이) — 콧수염 자리.
const LIP_Y: float = 1.462
## 시계: 왼쪽 아래팔에서 손목 쪽으로 이 비율 자리(꾸미기 방 카메라도 쓴다: PlayerOutfit.WATCH_ALONG).
const WATCH_ALONG: float = 0.86
static var _meshes: Dictionary = {}
static var _points: Dictionary = {}
static var _reliefs: Dictionary = {}

## 높낮이 지도 칸: 가로 −GRID_X ~ +GRID_X, 세로 GRID_Y ~ GRID_TOP.
const GRID_STEP: float = 0.01
const GRID_X: float = 0.20
const GRID_Y: float = 0.78
const GRID_TOP: float = 1.37
const GRID_W: int = 41
const GRID_H: int = 60


## 새 칸(머리·목·허리·등)과 새 모자·안경을 입힌다. look 은 PlayerOutfit.sanitize 를 거친 값.
static func dress(model: Node3D, skeleton: Skeleton3D, look: Dictionary) -> void:
	var who: String = "%d/%d" % [look.character, look.hair]
	var hat_on: bool = int(look.hat) > 0 and not HEADBAND_HATS.has(int(look.hat))
	var head: Node3D = NpcOutfit.on_bone(skeleton, "head")
	if HEADBAND_HATS.has(int(look.hat)):
		_put(head, "Headband", "band/%d/%s" % [look.hat, who], [_cat_ears, _rabbit_ears, _halo][int(look.hat) - 10].bind(skeleton))
	if int(look.ears) > 0:
		var worn: String = "ears/%d/%s/%s" % [look.ears, who, hat_on]
		_put(head, "EarWear", worn, [_headset, _gaming_headset, _flower, _suction_dart, _hoops][int(look.ears) - 1].bind(skeleton, hat_on))
	if int(look.eyes) > 0:
		var seen: String = "eyes/%d/%s/%s" % [look.eyes, who, hat_on]
		_put(head, "EyeWear", seen, [_round_glasses, _sunglasses, _amber_glasses, _heart_glasses, _star_glasses, _snorkel, _eye_patch, _pixel_glasses, _monocle][int(look.eyes) - 1].bind(skeleton, hat_on))
	if int(look.mustache) > 0:
		_put(head, "Mustache", "mustache/%d/%s" % [look.mustache, look.character], [_curled_mustache, _thick_mustache, _long_beard][int(look.mustache) - 1].bind(skeleton))
	if int(look.watch) > 0:
		_put(NpcOutfit.on_bone(skeleton, "forearm.L"), "Watch", "watch/%d/%s" % [look.watch, look.character], _wristwatch.bind(skeleton, int(look.watch)))
	var chest: Node3D = NpcOutfit.on_bone(skeleton, "chest")
	if int(look.neck) > 0:
		_put(chest, "NeckWear", "neck/%d/%s" % [look.neck, who], [_scarf, _bow_tie, _gold_chain, _flower_lei, _bandana][int(look.neck) - 1].bind(model))
	if int(look.back) > 0:
		_put(chest, "BackWear", "back/%d/%s" % [look.back, who], [_backpack, _angel_wings, _bat_wings, _wind_up_key, _quiver, _hero_cape][int(look.back) - 1].bind(model))
	if int(look.waist) > 0:
		_put(NpcOutfit.on_bone(skeleton, "spine"), "WaistWear", "waist/%d/%s" % [look.waist, who],
			[_donut_tube, _duck_tube, _melon_tube, _champion_belt, _hip_bag][int(look.waist) - 1].bind(model))
	model.set_meta(GUARD_META, GUARDS.get(int(look.waist), []))


static func _put(parent: Node3D, node_name: String, key: String, build: Callable) -> void:
	if not _meshes.has(key):
		var clay := Clay.new()
		var arguments: Array = [clay]
		build.callv(arguments)
		_meshes[key] = clay.commit()
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = _meshes[key]
	parent.add_child(node)


# ─────────────────────────────── 바깥선 재기 ───────────────────────────────

## 파츠 메시의 정점(쉬는 자세). 같은 메시는 한 번만 꺼낸다.
static func _verts(instance: MeshInstance3D) -> PackedVector3Array:
	if instance == null or instance.mesh == null:
		return PackedVector3Array()
	var key: int = instance.mesh.get_instance_id()
	if not _points.has(key):
		var all := PackedVector3Array()
		for surface in range(instance.mesh.get_surface_count()):
			all.append_array(instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX])
		_points[key] = all
	return _points[key]


static func _parts(skeleton: Skeleton3D) -> PackedVector3Array:
	return _verts(skeleton.get_node_or_null("CharacterParts") as MeshInstance3D)


static func _torso(model: Node3D) -> PackedVector3Array:
	var all := PackedVector3Array()
	for part: String in ["Top_01", "Bottom_01"]:
		all.append_array(_verts(model.find_child(part, true, false) as MeshInstance3D))
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton != null:
		all.append_array(_parts(skeleton))
	return all


## 열린 선의 꺾임을 편다(양 끝은 그대로).
static func _smooth(points: PackedVector3Array, rounds: int) -> PackedVector3Array:
	for round_index in range(rounds):
		var before: PackedVector3Array = points.duplicate()
		for k in range(1, points.size() - 1):
			points[k] = before[k] * 0.5 + (before[k - 1] + before[k + 1]) * 0.25
	return points


## 고리의 꺾임을 편다(처음과 끝이 이어진다).
static func _smooth_loop(points: PackedVector3Array, rounds: int) -> PackedVector3Array:
	var count: int = points.size()
	for round_index in range(rounds):
		var before: PackedVector3Array = points.duplicate()
		for k in range(count):
			points[k] = before[k] * 0.5 + (before[(k + count - 1) % count] + before[(k + 1) % count]) * 0.25
	return points


## 점들을 지나는 부드러운 곡선(점 사이를 steps 조각으로).
static func _curve(points: PackedVector3Array, steps: int = 5) -> PackedVector3Array:
	var result := PackedVector3Array()
	var last: int = points.size() - 1
	for k in range(last):
		for s in range(steps):
			result.append(points[k].cubic_interpolate(points[k + 1], points[maxi(k - 1, 0)], points[mini(k + 2, last)], float(s) / steps))
	result.append(points[last])
	return result


## 몸통 띠(y0~y1)의 위에서 본 크기: [가로 반폭, 앞 z, 뒤 z].
static func _girth(model: Node3D, y0: float, y1: float, reach: float) -> Vector3:
	var result := Vector3(0.0, 1.0, -1.0)
	for p: Vector3 in _torso(model):
		if p.y > y0 and p.y < y1 and absf(p.x) < reach:
			result = Vector3(maxf(result.x, absf(p.x)), minf(result.y, p.z), maxf(result.z, p.z))
	return result if result.x > 0.0 else Vector3(0.155, -0.115, 0.105)


## 허리를 감는 고리(위에서 본 몸통의 볼록 껍질 + lift). y = 높이 · half = 띠 폭의 절반 · 앞(−Z)에서 오른쪽으로 돈다.
static func _waist_loop(model: Node3D, y: float, half: float, lift: float, count: int) -> PackedVector3Array:
	var flat := PackedVector2Array()
	for p: Vector3 in _torso(model):
		if absf(p.y - y) < half and absf(p.x) < 0.205:
			flat.append(Vector2(p.x, p.z))
	var center := Vector2(0, -0.005)
	for k in range(16):
		flat.append(center + Vector2.from_angle(TAU * k / 16.0) * 0.09)
	var hull: PackedVector2Array = Geometry2D.convex_hull(flat)
	var points := PackedVector3Array()
	for k in range(count):
		var at: Vector2 = Head.ray(hull, center, TAU * k / count - PI / 2.0)
		at += (at - center).normalized() * lift
		points.append(Vector3(at.x, y, at.y))
	return points


## 몸통 앞(side −1)·뒤(+1) 겉면의 높낮이 지도: 격자(x, y)마다 가장 튀어나온 z. 몸·옷·깃 메시마다 한 번만 만든다.
static func _relief(model: Node3D, side: int) -> PackedFloat32Array:
	var nodes: Array[MeshInstance3D] = []
	for part: String in ["Top_01", "Bottom_01", "CharacterParts"]:
		var node := model.find_child(part, true, false) as MeshInstance3D
		if node != null and node.mesh != null and node.visible:
			nodes.append(node)
	var key: String = str(side)
	for node in nodes:
		key += "/%d" % node.mesh.get_instance_id()
	if _reliefs.has(key):
		return _reliefs[key]
	var map := PackedFloat32Array()
	map.resize(GRID_W * GRID_H)
	map.fill(-10.0)
	for node in nodes:
		for surface in range(node.mesh.get_surface_count()):
			var arrays: Array = node.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for t in range(0, order.size(), 3):
				var a: Vector3 = verts[order[t]]
				var b: Vector3 = verts[order[t + 1]]
				var c: Vector3 = verts[order[t + 2]]
				if maxf(a.y, maxf(b.y, c.y)) > GRID_TOP or (a.z + b.z + c.z) * side < -0.12 * 3.0:
					continue
				_stamp(map, a, b, c, float(side))
	_reliefs[key] = map
	return map


static func _stamp(map: PackedFloat32Array, a: Vector3, b: Vector3, c: Vector3, side: float) -> void:
	var x0: int = maxi(0, ceili((minf(a.x, minf(b.x, c.x)) + GRID_X) / GRID_STEP))
	var x1: int = mini(GRID_W - 1, floori((maxf(a.x, maxf(b.x, c.x)) + GRID_X) / GRID_STEP))
	var y0: int = maxi(0, ceili((minf(a.y, minf(b.y, c.y)) - GRID_Y) / GRID_STEP))
	var y1: int = mini(GRID_H - 1, floori((maxf(a.y, maxf(b.y, c.y)) - GRID_Y) / GRID_STEP))
	var area: float = (b.x - a.x) * (c.y - a.y) - (c.x - a.x) * (b.y - a.y)
	if absf(area) < 0.0000001:
		return
	for yi in range(y0, y1 + 1):
		var y: float = GRID_Y + yi * GRID_STEP
		for xi in range(x0, x1 + 1):
			var x: float = -GRID_X + xi * GRID_STEP
			var u: float = ((x - a.x) * (c.y - a.y) - (c.x - a.x) * (y - a.y)) / area
			var v: float = ((b.x - a.x) * (y - a.y) - (x - a.x) * (b.y - a.y)) / area
			if u >= -0.001 and v >= -0.001 and u + v <= 1.001:
				var out: float = (a.z + (b.z - a.z) * u + (c.z - a.z) * v) * side
				if out > map[yi * GRID_W + xi]:
					map[yi * GRID_W + xi] = out


## 높이 y · 옆 x 에서 몸 앞(뒤) 겉면의 z. 빈 칸이면 fallback.
static func _surface(model: Node3D, side: int, y: float, x: float, fallback: float) -> float:
	var map: PackedFloat32Array = _relief(model, side)
	var fx: float = clampf((x + GRID_X) / GRID_STEP, 0.0, GRID_W - 1.001)
	var fy: float = clampf((y - GRID_Y) / GRID_STEP, 0.0, GRID_H - 1.001)
	var total: float = 0.0
	var weight: float = 0.0
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var value: float = map[(int(fy) + corner.y) * GRID_W + int(fx) + corner.x]
		if value > -5.0:
			var w: float = maxf(0.0001, (1.0 - absf(fx - int(fx) - corner.x)) * (1.0 - absf(fy - int(fy) - corner.y)))
			total += value * w
			weight += w
	return total / weight * side if weight > 0.0 else fallback


static func _front(model: Node3D, y: float, x: float = 0.0) -> float:
	return _surface(model, -1, y, x, -0.06)


static func _back(model: Node3D, y: float, x: float = 0.0) -> float:
	return _surface(model, 1, y, x, 0.06)


## 앞(뒤) 겉면을 따라가는 선. at = (x, y) 들, lift = 겉면에서 뜨는 거리.
static func _lay(model: Node3D, side: int, at: PackedVector2Array, lift: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for p: Vector2 in at:
		points.append(Vector3(p.x, p.y, _surface(model, side, p.y, p.x, 0.05 * side) + lift * side))
	return points


## 선을 같은 간격 count 개 점으로 다시 나눈다(열린 선).
static func _spaced(points: PackedVector3Array, count: int) -> PackedVector3Array:
	var lengths: Array[float] = [0.0]
	for k in range(1, points.size()):
		lengths.append(lengths[k - 1] + points[k].distance_to(points[k - 1]))
	var result := PackedVector3Array()
	var k: int = 0
	for n in range(count):
		var want: float = lengths[-1] * n / (count - 1)
		while k < points.size() - 2 and lengths[k + 1] < want:
			k += 1
		result.append(points[k].lerp(points[k + 1], clampf((want - lengths[k]) / maxf(lengths[k + 1] - lengths[k], 0.00001), 0.0, 1.0)))
	return result


## 둥근 네모 고리(초타원) 점들.
static func _loop(center: Vector3, radii: Vector2, power: float, count: int, tilt: float = 0.0) -> PackedVector3Array:
	var points := PackedVector3Array()
	for k in range(count):
		var angle: float = TAU * k / count
		var x: float = signf(cos(angle)) * pow(absf(cos(angle)), 2.0 / power) * radii.x
		var z: float = signf(sin(angle)) * pow(absf(sin(angle)), 2.0 / power) * radii.y
		points.append(center + Vector3(x, z * tilt, z))
	return points


## 목을 감는 고리: 뒤는 깃 위, 앞은 턱 밑으로 기운 면(높이 y = base + z·slope)으로 목·깃을 자른 바깥선 + grow.
static func _neck_loop(model: Node3D, base: float, slope: float, grow: float, count: int = 40) -> PackedVector3Array:
	var flat := PackedVector2Array()
	for part: String in ["Body", "BodyHead", "CharacterParts", "Top_01"]:
		var node := model.find_child(part, true, false) as MeshInstance3D
		if node == null or node.mesh == null or not node.visible:
			continue
		for surface in range(node.mesh.get_surface_count()):
			var arrays: Array = node.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for t in range(0, order.size(), 3):
				var first: Vector3 = verts[order[t]]
				if first.y < 1.15 or first.y > 1.45 or absf(first.x) > 0.16:
					continue
				for e in range(3):
					var p: Vector3 = verts[order[t + e]]
					var q: Vector3 = verts[order[t + (e + 1) % 3]]
					var u: float = p.y - base - p.z * slope
					var v: float = q.y - base - q.z * slope
					if (u < 0.0) != (v < 0.0):
						var at: Vector3 = p.lerp(q, u / (u - v))
						# 어깨·턱은 빼고 목 둘레만.
						if absf(at.x) < 0.112 and at.z > -0.125 and at.z < 0.115:
							flat.append(Vector2(at.x, at.z))
	for k in range(24):
		flat.append(Vector2(cos(TAU * k / 24.0) * 0.070, -0.015 + sin(TAU * k / 24.0) * 0.065))
	var hull: PackedVector2Array = Geometry2D.convex_hull(flat)
	var points := PackedVector3Array()
	for k in range(count):
		var at: Vector2 = Head.ray(hull, Vector2(0, -0.015), TAU * k / count)
		at += (at - Vector2(0, -0.015)).normalized() * grow
		points.append(Vector3(at.x, base + at.y * slope, at.y))
	return points


## 목에 건 줄: 목 뒤를 돌아 어깨를 넘어 가슴 앞으로 늘어진다. low = 가장 낮은 곳의 높이, wide = 어깨를 넘는 자리의 x, lift = 겉면에서 뜨는 거리.
static func _necklace(model: Node3D, low: float, wide: float, lift: float) -> PackedVector3Array:
	var loop: PackedVector3Array = _neck_loop(model, 1.322, 0.34, lift + 0.004, 48)
	var path := PackedVector3Array()
	for k in range(13):
		# 오른쪽 앞 → 아래 가운데
		var t: float = k / 12.0
		var x: float = wide * cos(t * PI * 0.5)
		var y: float = lerpf(1.268, low, pow(sin(t * PI * 0.5), 0.9))
		path.append(Vector3(x, y, minf(_front(model, y, x), -0.045) - lift))
	path.reverse()
	for k in range(2, 23):
		path.append(loop[k])
	for k in range(13):
		var t: float = k / 12.0
		var x: float = -wide * cos(t * PI * 0.5)
		var y: float = lerpf(1.268, low, pow(sin(t * PI * 0.5), 0.9))
		path.append(Vector3(x, y, minf(_front(model, y, x), -0.045) - lift))
	return _smooth(_spaced(path, 72), 4)


# ─────────────────────────────── 모자 칸: 머리띠 ───────────────────────────────

## 귀에서 귀로 정수리를 넘는 띠. 돌려주는 값 = 앞에서 본 머리 바깥선(귀를 세울 자리를 잰다).
static func _band(clay: Clay, skeleton: Skeleton3D, z: float, color: Color, radius: float, flat: Vector2, from: float, to: float) -> PackedVector2Array:
	var hull: PackedVector2Array = Head.front_hull(skeleton, z, 0.022, 0.004)
	var points := PackedVector3Array()
	for k in range(19):
		var at: Vector2 = Head.ray(hull, Vector2(0, 1.60), lerpf(from, to, k / 18.0))
		points.append(Vector3(at.x, at.y, z))
	clay.tube(_smooth(points, 1), [radius], color, Clay.SHINY, false, 8, flat, Vector3(0, 0, 1))
	return hull


static func _cat_ears(clay: Clay, skeleton: Skeleton3D) -> void:
	var fur := Color("39333c")
	var hull: PackedVector2Array = _band(clay, skeleton, -0.07, Color("2a252b"), 0.012, Vector2(0.7, 1.2), 0.1, PI - 0.1)
	for side: float in [-1.0, 1.0]:
		var at: Vector2 = Head.ray(hull, Vector2(0, 1.60), PI / 2.0 - side * 0.54)
		var lean := Basis(Vector3.BACK, -side * 0.40) * Basis(Vector3.RIGHT, 0.10)
		var base := Transform3D(lean, Vector3(at.x, at.y - 0.014, -0.07))
		# 각진 뿔: 여섯 모 밑동에서 끝으로 모인다.
		var rows: Array = []
		for level: Vector3 in [Vector3(0.0, 0.064, 0.026), Vector3(0.050, 0.047, 0.020), Vector3(0.100, 0.022, 0.011), Vector3(0.128, 0.004, 0.003)]:
			var ring := PackedVector3Array()
			for k in range(6):
				var angle: float = TAU * k / 6.0
				ring.append(base * Vector3(sin(angle) * level.y, level.x, -cos(angle) * level.z))
			rows.append(ring)
		clay.rings(rows, fur, Clay.MATTE, true, [1.0, 1.08, 1.0])
		clay.slab("cat_in", PackedVector2Array([Vector2(-0.034, 0.016), Vector2(0.034, 0.016), Vector2(0.004, 0.092), Vector2(-0.004, 0.092)]), 0.008,
			base * Transform3D(Basis(Vector3.RIGHT, 0.17), Vector3(0, 0, -0.022)), Color("e79aa6"))


static func _rabbit_ears(clay: Clay, skeleton: Skeleton3D) -> void:
	var fur := Color("f1ece4")
	var pink := Color("eeb0b6")
	var hull: PackedVector2Array = _band(clay, skeleton, -0.07, Color("f1ece4"), 0.012, Vector2(0.7, 1.2), 0.1, PI - 0.1)
	for side: float in [-1.0, 1.0]:
		var at: Vector2 = Head.ray(hull, Vector2(0, 1.60), PI / 2.0 - side * 0.34)
		var root := Vector3(at.x, at.y - 0.01, -0.07)
		# 오른쪽 귀는 곧게, 왼쪽 귀는 중간에서 앞으로 접힌다.
		var bent: bool = side < 0.0
		var path := PackedVector3Array()
		var widths: Array = []
		for k in range(8):
			var t: float = k / 7.0
			var up := Vector3(side * (0.03 + 0.07 * t), 0.26 * t, 0.015 * t)
			if bent and t > 0.5:
				var over: float = (t - 0.5) / 0.5
				up = Vector3(side * (0.03 + 0.07 * 0.5 + 0.05 * over), 0.13 + 0.055 * sin(over * PI * 0.5) - 0.05 * over * over, -0.11 * over)
			path.append(root + up)
			widths.append(0.014 + 0.026 * sin(PI * clampf(0.12 + 0.80 * t, 0.0, 1.0)))
		clay.tube(path, widths, fur, Clay.MATTE, false, 8, Vector2(0.42, 1.0) if bent else Vector2(1.0, 0.42), Vector3(1, 0, 0) if bent else Vector3(0, 0, 1))
		var inner := PackedVector3Array()
		var thin: Array = []
		for k in range(1, 7):
			# 안쪽(분홍)은 귀 앞면에 얇게 얹는다 — 접힌 귀는 앞면이 아래를 본다.
			var along: Vector3 = (path[k + 1] - path[k - 1]).normalized()
			inner.append(path[k] + along.cross(Vector3.RIGHT).normalized() * float(widths[k]) * 0.36)
			thin.append(float(widths[k]) * 0.60)
		clay.tube(inner, thin, pink, Clay.MATTE, false, 6, Vector2(0.22, 1.0) if bent else Vector2(1.0, 0.22), Vector3(1, 0, 0) if bent else Vector3(0, 0, 1))


static func _halo(clay: Clay, skeleton: Skeleton3D) -> void:
	var top: float = Head.ray(Head.front_hull(skeleton, -0.06, 0.08, 0.0), Vector2(0, 1.60), PI / 2.0).y
	clay.tube(_loop(Vector3(0, top + 0.075, -0.07), Vector2(0.125, 0.125), 2.0, 14, 0.10), [0.013], Color(1.35, 1.12, 0.45), Clay.GLOW, true, 10)


# ─────────────────────────────── 머리 칸 ───────────────────────────────

## 귀덮개 둘과 띠. 모자를 쓰면 띠가 정수리 대신 뒤통수로 돈다.
static func _cups(clay: Clay, skeleton: Skeleton3D, hat_on: bool, shell: Color, pad: Color, accent: Color, size: float, glow: bool) -> void:
	var hull: PackedVector2Array = Head.front_hull(skeleton, EAR.z, 0.03, 0.002)
	var side_x: float = maxf(EAR.x + 0.004, Head.ray(hull, Vector2(0, EAR.y), 0.0).x - 0.004)
	var points := PackedVector3Array()
	if hat_on:
		var around: PackedVector2Array = Head.top_hull(skeleton, 1.585, 0.02, 0.008)
		for k in range(21):
			var at: Vector2 = Head.ray(around, Vector2(0, EAR.z), lerpf(0.0, PI, k / 20.0))
			points.append(Vector3(at.x, 1.585, at.y))
		points[0] = Vector3(side_x + 0.030, 1.585, EAR.z)
		points[20] = Vector3(-side_x - 0.030, 1.585, EAR.z)
		points = _smooth(points, 2)
		clay.tube(points, [0.014], shell, Clay.SHINY, false, 8, Vector2(0.55, 1.5), Vector3.UP)
	else:
		for k in range(27):
			var at: Vector2 = Head.ray(hull, Vector2(0, 1.60), lerpf(0.06, PI - 0.06, k / 26.0))
			var out: Vector2 = (at - Vector2(0, 1.60)).normalized()
			points.append(Vector3(at.x + out.x * 0.014, at.y + out.y * 0.014, EAR.z - 0.004))
		points[0] = Vector3(side_x + 0.030, 1.60, EAR.z)
		points[26] = Vector3(-side_x - 0.030, 1.60, EAR.z)
		points = _smooth(points, 5)
		# 꺾임을 펴면서 머리 속으로 들어간 점은 다시 겉으로 민다(네모난 머리 모서리).
		for k in range(points.size()):
			var way := Vector2(points[k].x, points[k].y) - Vector2(0, 1.60)
			var edge: Vector2 = Head.ray(hull, Vector2(0, 1.60), way.angle()) - Vector2(0, 1.60)
			if way.y > 0.0 and way.length() < edge.length() + 0.010:
				way = edge + edge.normalized() * 0.010
				points[k] = Vector3(way.x, 1.60 + way.y, points[k].z)
		clay.tube(points, [0.016], shell, Clay.SHINY, false, 8, Vector2(0.55, 1.65), Vector3(0, 0, 1))
		# 정수리 쿠션.
		clay.tube(points.slice(9, 18), [0.013], pad, Clay.MATTE, false, 8, Vector2(0.8, 1.5), Vector3(0, 0, 1))
	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3(0, 0, 1), -PI / 2.0 * side)
		var at := Transform3D(turn, Vector3(side * side_x, EAR.y, EAR.z))
		clay.lathe(RoundKit.rounded_profile(PackedVector2Array([Vector2(0, -0.006), Vector2(size * 0.98, -0.006), Vector2(size, 0.020), Vector2(0, 0.022)]), 0.012, 3), at, pad)
		clay.lathe(RoundKit.rounded_profile(PackedVector2Array([Vector2(0, 0.016), Vector2(size * 0.94, 0.016), Vector2(size * 0.86, 0.046), Vector2(0, 0.050)]), 0.012, 3), at, shell, Clay.SHINY)
		if glow:
			clay.tube(_turned(_loop(Vector3.ZERO, Vector2(size * 0.60, size * 0.60), 2.0, 12), at * Transform3D(Basis.IDENTITY, Vector3(0, 0.047, 0))),
				[0.0055], accent, Clay.GLOW, true, 8, Vector2.ONE, Vector3(side, 0, 0))
		else:
			clay.lathe(PackedVector2Array([Vector2(0, 0.040), Vector2(size * 0.48, 0.040), Vector2(size * 0.44, 0.054), Vector2(0, 0.055)]), at, accent, Clay.SHINY)
		# 귀덮개를 잡는 갈래.
		clay.rod(Vector3(side * (side_x + 0.030), 1.60, EAR.z - 0.030), Vector3(side * (side_x + 0.030), 1.60, EAR.z + 0.030), 0.007, shell, Clay.SHINY)


static func _turned(points: PackedVector3Array, at: Transform3D) -> PackedVector3Array:
	var result := PackedVector3Array()
	for p: Vector3 in points:
		result.append(at * p)
	return result


static func _headset(clay: Clay, skeleton: Skeleton3D, hat_on: bool) -> void:
	_cups(clay, skeleton, hat_on, Color("26242b"), Color("3a3640"), Color("d8873a"), 0.056, false)


static func _gaming_headset(clay: Clay, skeleton: Skeleton3D, hat_on: bool) -> void:
	_cups(clay, skeleton, hat_on, Color("e9e7e2"), Color("2b2a30"), Color(0.35, 1.25, 1.05), 0.062, true)
	# 왼쪽 귀덮개에서 입 앞으로 나온 마이크.
	var mic := PackedVector3Array([Vector3(-0.192, 1.535, -0.085), Vector3(-0.186, 1.49, -0.150), Vector3(-0.140, 1.452, -0.225), Vector3(-0.070, 1.436, -0.268)])
	clay.tube(_curve(mic), [0.0058], Color("2b2a30"), Clay.SHINY, false, 8)
	clay.ball(mic[3], Vector3(0.020, 0.014, 0.014), Color("1d1c21"))


static func _flower(clay: Clay, skeleton: Skeleton3D, hat_on: bool) -> void:
	# 모자를 쓰면 챙 밑(귀 바로 위)으로 내려 꽂는다.
	var hull: PackedVector2Array = Head.front_hull(skeleton, -0.10, 0.06, 0.0)
	var turn: float = 0.10 if hat_on else 0.34
	var at: Vector2 = Head.ray(hull, Vector2(0, 1.60), turn)
	var slope: Vector2 = Head.ray(hull, Vector2(0, 1.60), turn + 0.25) - Head.ray(hull, Vector2(0, 1.60), turn - 0.25)
	var out := Vector3(slope.y, maxf(-slope.x, 0.0), -0.55 * slope.length()).normalized()
	var side: Vector3 = out.cross(Vector3.UP).normalized()
	var up: Vector3 = side.cross(out).normalized()
	var center := Vector3(at.x, at.y - 0.004, -0.095)
	center += out * (Head.over(skeleton, center, out, 0.050) - 0.004)
	for leaf: float in [-0.7, 2.3]:
		var along: Vector3 = (side * cos(leaf) + up * sin(leaf)).normalized()
		clay.ball(center + along * 0.062, Vector3(0.040, 0.007, 0.020), Color("3f7a44"), Clay.MATTE, Basis(along, out, along.cross(out)))
	for k in range(5):
		var angle: float = TAU * k / 5.0 + PI / 2.0
		var along: Vector3 = (side * cos(angle) + up * sin(angle)).normalized()
		var petal := Basis(along, out, along.cross(out)) * Basis(Vector3(0, 0, 1), 0.35)
		clay.ball(center + along * 0.036 + out * 0.014, Vector3(0.036, 0.010, 0.027), Color("e4566e"), Clay.MATTE, petal)
	clay.rod(center + out * 0.012, center + out * 0.052, 0.006, Color("f2c84b"), Clay.MATTE)
	clay.ball(center + out * 0.055, Vector3(0.010, 0.010, 0.010), Color("f2c84b"))


## 머리에 붙은 흡착 다트.
static func _suction_dart(clay: Clay, skeleton: Skeleton3D, hat_on: bool) -> void:
	var angle: float = 1.02 if not hat_on else 0.12
	var hull: PackedVector2Array = Head.front_hull(skeleton, -0.09, 0.04, 0.0)
	var at: Vector2 = Head.ray(hull, Vector2(0, 1.60), PI - angle)
	var out := Vector3(-cos(angle), sin(angle) * 0.95, -0.30).normalized()
	var base := Vector3(at.x, at.y, -0.09) - out * 0.006
	var turn := Basis(Quaternion(Vector3.UP, out))
	var place := Transform3D(turn, base)
	clay.lathe(RoundKit.rounded_profile(PackedVector2Array([Vector2(0, 0.0), Vector2(0.034, 0.0), Vector2(0.030, 0.012), Vector2(0.011, 0.026), Vector2(0.011, 0.040), Vector2(0, 0.040)]), 0.006, 3),
		place, Color("c8372f"), Clay.SHINY)
	clay.rod(base + out * 0.035, base + out * 0.165, 0.008, Color("d9c48c"), Clay.MATTE)
	clay.rod(base + out * 0.160, base + out * 0.205, 0.010, Color("2a4f8f"), Clay.SHINY)
	var fin := RoundKit.rounded_polygon(PackedVector2Array([Vector2(0.006, 0.0), Vector2(0.036, 0.018), Vector2(0.036, 0.052), Vector2(0.006, 0.044)]), PackedFloat32Array([0.004, 0.008, 0.008, 0.004]))
	for k in range(3):
		var fin_turn := turn * Basis(Vector3.UP, TAU * k / 3.0)
		clay.slab("fin", fin, 0.004, Transform3D(fin_turn, base + out * 0.152 + fin_turn.z * 0.002), Color("d8873a"), Clay.SHINY)


static func _hoops(clay: Clay, _skeleton: Skeleton3D, _hat_on: bool) -> void:
	for side: float in [-1.0, 1.0]:
		var ring := PackedVector3Array()
		for k in range(12):
			var angle: float = TAU * k / 12.0
			ring.append(Vector3(side * (EAR.x - 0.016), 1.490 + cos(angle) * 0.026, -0.050 + sin(angle) * 0.026))
		clay.tube(ring, [0.0050], Color("e3b64e"), Clay.METAL, true, 8, Vector2.ONE, Vector3(side, 0, 0))


# ─────────────────────────────── 안경 칸 ───────────────────────────────

## 안경다리: 테 바깥 → 관자놀이 → 귀 위. 옆얼굴을 재서 붙인다(예전에는 귀 바깥 2 cm 를 떠서 지나갔다).
static func _temples(clay: Clay, skeleton: Skeleton3D, corner: Vector3, color: Color, radius: float = 0.0045) -> void:
	var temple: float = Head.temple(skeleton, corner.y, -0.150) + 0.005
	var over_ear: float = maxf(temple, Head.temple(skeleton, 1.626, -0.070) + 0.004)
	# 옆머리가 덮는 캐릭터는 다리 끝이 머리카락 속으로 들어간다(밖으로 다시 튀어나오지 않게).
	if Head.temple(skeleton, 1.612, -0.075, true) > over_ear - 0.004:
		over_ear = temple - 0.016
	for side: float in [-1.0, 1.0]:
		clay.tube(PackedVector3Array([Vector3(side * corner.x, corner.y, corner.z), Vector3(side * maxf(corner.x, temple), corner.y + 0.002, -0.176), Vector3(side * temple, corner.y + 0.004, -0.140),
			Vector3(side * over_ear, 1.612, -0.075), Vector3(side * over_ear, 1.606, -0.040)]), [radius], color, Clay.SHINY, false, 6)


## 코걸이.
static func _bridge(clay: Clay, color: Color) -> void:
	clay.tube(PackedVector3Array([Vector3(-0.034, LENS.y + 0.012, LENS.z), Vector3(0, LENS.y + 0.018, LENS.z - 0.008), Vector3(0.034, LENS.y + 0.012, LENS.z)]),
		[0.0055], color, Clay.SHINY, false, 6)


static func _round_glasses(clay: Clay, skeleton: Skeleton3D, _hat_on: bool) -> void:
	_rims(clay, skeleton, 0.044, Color("2f2a31"), null)


static func _sunglasses(clay: Clay, skeleton: Skeleton3D, _hat_on: bool) -> void:
	_rims(clay, skeleton, 0.048, Color("2f2a31"), Color("302b3a"))


static func _amber_glasses(clay: Clay, skeleton: Skeleton3D, _hat_on: bool) -> void:
	_rims(clay, skeleton, 0.048, Color("b07a34"), Color("c0652c"))


## 동그란 테 둘 + 코걸이 + 다리. glass 가 있으면 알을 끼운다.
static func _rims(clay: Clay, skeleton: Skeleton3D, radius: float, frame: Color, glass: Variant) -> void:
	var z: float = -0.246
	for side: float in [-1.0, 1.0]:
		var center := Vector3(side * LENS.x, LENS.y, z)
		var ring := PackedVector3Array()
		var outline := PackedVector2Array()
		for k in range(12):
			var way := Vector2.from_angle(TAU * (k + 0.5) / 12.0) * radius
			ring.append(center + Vector3(way.x, way.y, 0))
			outline.append(way)
		clay.tube(ring, [0.0052], frame, Clay.SHINY, true, 6, Vector2.ONE, Vector3(0, 0, 1))
		if glass is Color:
			clay.slab("lens_%.3f" % radius, outline, 0.005, Transform3D(Basis.IDENTITY, center + Vector3(0, 0, 0.0015)), glass, Clay.SHINY)
	var inner: float = LENS.x - radius + 0.002
	clay.tube(PackedVector3Array([Vector3(-inner, LENS.y + 0.010, z), Vector3(0, LENS.y + 0.017, -0.256), Vector3(inner, LENS.y + 0.010, z)]), [0.0048], frame, Clay.SHINY, false, 6)
	_temples(clay, skeleton, Vector3(LENS.x + radius * 0.98, LENS.y + 0.008, z + 0.002), frame)


static func _shape_glasses(clay: Clay, skeleton: Skeleton3D, key: String, outline: PackedVector2Array, frame: Color, glass: Color, reach: float) -> void:
	var inner := PackedVector2Array()
	for p: Vector2 in outline:
		inner.append(p * 0.80)
	for side: float in [-1.0, 1.0]:
		var center := Vector3(side * (LENS.x + 0.004), LENS.y, LENS.z)
		clay.slab(key, outline, 0.012, Transform3D(Basis.IDENTITY, center + Vector3(0, 0, 0.006)), frame, Clay.SHINY)
		clay.slab(key + "_glass", inner, 0.004, Transform3D(Basis.IDENTITY, center + Vector3(0, 0, -0.0045)), glass, Clay.SHINY)
	_temples(clay, skeleton, Vector3(LENS.x + reach, LENS.y + 0.006, LENS.z + 0.002), frame, 0.0050)
	_bridge(clay, frame)


static func _heart_glasses(clay: Clay, skeleton: Skeleton3D, _hat_on: bool) -> void:
	var outline := PackedVector2Array()
	for k in range(16):
		var t: float = TAU * k / 16.0
		outline.append(Vector2(0.058 * pow(sin(t), 3.0), 0.0034 * (13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) + 0.006))
	_shape_glasses(clay, skeleton, "heart", outline, Color("e0405e"), Color("5b1428"), 0.052)


static func _star_glasses(clay: Clay, skeleton: Skeleton3D, _hat_on: bool) -> void:
	var corners := PackedVector2Array()
	for k in range(10):
		var angle: float = PI / 2.0 + TAU * k / 10.0
		corners.append(Vector2(cos(angle), sin(angle)) * (0.066 if k % 2 == 0 else 0.036))
	_shape_glasses(clay, skeleton, "star", corners, Color("f0c23c"), Color("2a2340"), 0.050)


## 머리를 한 바퀴 감는 끈. 처음과 끝이 이어진 한 줄이라 어디서도 끊기지 않는다(얼굴 앞은 안대 · 물안경이 덮는다).
static func _strap(clay: Clay, skeleton: Skeleton3D, heights: Array, color: Color, radius: float, flat: Vector2) -> void:
	var points: PackedVector3Array = Head.wrap(skeleton, heights, radius * flat.y, radius * flat.x * 0.8)
	clay.tube(_smooth_loop(points, 2), [radius], color, Clay.MATTE, true, 6, flat, Vector3.UP)


static func _snorkel(clay: Clay, skeleton: Skeleton3D, hat_on: bool) -> void:
	var rubber := Color("1f2a36")
	var lime := Color("f0a52e")
	var frame := RoundKit.rounded_polygon(PackedVector2Array([Vector2(-0.128, 0.056), Vector2(0.128, 0.056), Vector2(0.132, -0.040), Vector2(0.040, -0.056),
		Vector2(0.020, -0.020), Vector2(-0.020, -0.020), Vector2(-0.040, -0.056), Vector2(-0.132, -0.040)]), PackedFloat32Array([0.030, 0.030, 0.030, 0.020, 0.012, 0.012, 0.020, 0.030]))
	var at := Vector3(0, LENS.y, LENS.z + 0.012)
	clay.slab("mask", frame, 0.040, Transform3D(Basis.IDENTITY, at + Vector3(0, 0, 0.014)), rubber, Clay.SHINY)
	var rim := PackedVector2Array()
	for p: Vector2 in frame:
		rim.append(p * Vector2(0.93, 0.88))
	clay.slab("mask_rim", rim, 0.008, Transform3D(Basis.IDENTITY, at + Vector3(0, 0, -0.024)), lime, Clay.SHINY)
	for side: float in [-1.0, 1.0]:
		var lens := RoundKit.rounded_polygon(PackedVector2Array([Vector2(-0.043, 0.034), Vector2(0.046, 0.034), Vector2(0.048, -0.026), Vector2(-0.034, -0.030)]),
			PackedFloat32Array([0.016, 0.018, 0.018, 0.014]))
		if side < 0.0:
			for i in range(lens.size()):
				lens[i].x = -lens[i].x
		clay.slab("mask_lens_%d" % int(side), lens, 0.004, Transform3D(Basis.IDENTITY, at + Vector3(side * 0.066, 0.002, -0.0305)), Color("9ad7e6"), Clay.SHINY)
	_strap(clay, skeleton, [[0, 1.596], [60, 1.604], [90, 1.634], [135, 1.640], [180, 1.636], [225, 1.640], [270, 1.634], [300, 1.604]], rubber, 0.012, Vector2(0.4, 1.2))
	# 대롱: 입 → 오른뺨 → 위로. 모자를 쓰면 챙에 걸리지 않게 챙 밑에서 뒤로 눕는다.
	var pipe := PackedVector3Array([Vector3(0.012, 1.432, -0.264), Vector3(0.060, 1.430, -0.262), Vector3(0.140, 1.455, -0.200), Vector3(0.186, 1.540, -0.140)])
	var tip := PackedVector3Array([Vector3(0.200, 1.835, -0.072), Vector3(0.194, 1.900, -0.054)])
	if hat_on:
		pipe.append_array(PackedVector3Array([Vector3(0.198, 1.600, -0.080), Vector3(0.202, 1.622, 0.010), Vector3(0.200, 1.626, 0.080)]))
		tip = PackedVector3Array([Vector3(0.201, 1.624, 0.045), Vector3(0.199, 1.628, 0.115)])
	else:
		pipe.append_array(PackedVector3Array([Vector3(0.200, 1.660, -0.105), Vector3(0.204, 1.800, -0.080), Vector3(0.196, 1.880, -0.060)]))
	clay.tube(_curve(pipe, 3), [0.0130], rubber, Clay.SHINY, false, 8)
	clay.rod(tip[0], tip[1], 0.017, lime, Clay.SHINY)


## 안대: 각진 가죽 판 + 머리를 비스듬히 한 바퀴 감는 끈(오른눈 위 → 귀 위 → 뒤통수 → 왼쪽 이마).
static func _eye_patch(clay: Clay, skeleton: Skeleton3D, _hat_on: bool) -> void:
	var leather := Color("2b262c")
	var outline := PackedVector2Array([Vector2(0.004, -0.058), Vector2(0.044, -0.034), Vector2(0.057, 0.004), Vector2(0.050, 0.036), Vector2(0.002, 0.047), Vector2(-0.044, 0.040), Vector2(-0.050, -0.004), Vector2(-0.036, -0.038)])
	var place := Transform3D(Basis(Vector3.UP, -0.16), Vector3(LENS.x + 0.006, LENS.y + 0.002, LENS.z + 0.002))
	var rows: Array = []
	for level: Vector2 in [Vector2(0.88, 0.052), Vector2(1.0, 0.014), Vector2(0.96, -0.002), Vector2(0.60, -0.011)]:
		var ring := PackedVector3Array()
		for p: Vector2 in outline:
			ring.append(place * Vector3(p.x * level.x, p.y * level.x, level.y))
		rows.append(ring)
	clay.rings(rows, leather, Clay.MATTE, true, [0.8, 0.95, 1.25])
	_strap(clay, skeleton, [[0, 1.640], [22, 1.630], [50, 1.632], [90, 1.642], [135, 1.644], [180, 1.648], [225, 1.660], [270, 1.684], [312, 1.692], [340, 1.664]], leather, 0.0075, Vector2(0.45, 1.25))


## 픽셀 선글라스: 네모 칸으로만 만든 검은 안경 + 흰 반짝임 칸.
static func _pixel_glasses(clay: Clay, skeleton: Skeleton3D, _hat_on: bool) -> void:
	var black := Color("26232b")
	var px: float = 0.0135
	# 줄마다 [왼쪽 끝, 칸 수](가운데 −9 ~ +9 칸). 위에서 아래로.
	for run: Array in [[-9, 18, 0], [-9, 18, 1], [-8, 7, 2], [1, 7, 2], [-7, 5, 3], [2, 5, 3], [-6, 3, 4], [3, 3, 4]]:
		var at := Vector3((float(run[0]) + float(run[1]) * 0.5) * px, LENS.y + 0.020 - float(run[2]) * px, LENS.z - 0.008)
		clay.add(MeshKit.rounded_box_mesh(Vector3(float(run[1]) * px, px * 1.04, 0.016), 0.0021, 1), Transform3D(Basis.IDENTITY, at), black, Clay.SHINY)
	for spot: Vector2i in [Vector2i(-7, 1), Vector2i(-6, 2), Vector2i(2, 1), Vector2i(3, 2), Vector2i(-5, 1), Vector2i(-4, 2), Vector2i(4, 1), Vector2i(5, 2)]:
		clay.add(MeshKit.rounded_box_mesh(Vector3(px, px, 0.006), 0.0021, 1), Transform3D(Basis.IDENTITY, Vector3((spot.x + 0.5) * px, LENS.y + 0.020 - spot.y * px, LENS.z - 0.0155)), Color("f1ece4"), Clay.SHINY)
	_temples(clay, skeleton, Vector3(9.0 * px - 0.003, LENS.y + 0.016, LENS.z - 0.004), black, 0.0065)


## 외알 안경: 오른눈 금테 + 옷깃으로 늘어진 사슬.
static func _monocle(clay: Clay, skeleton: Skeleton3D, _hat_on: bool) -> void:
	var gold := Color("e3b64e")
	var center := Vector3(LENS.x, LENS.y - 0.002, LENS.z - 0.002)
	var ring := PackedVector3Array()
	for k in range(12):
		var way := Vector2.from_angle(TAU * (k + 0.5) / 12.0) * 0.046
		ring.append(center + Vector3(way.x, way.y, 0))
	clay.tube(ring, [0.0066], gold, Clay.METAL, true, 6, Vector2.ONE, Vector3(0, 0, 1))
	clay.ball(center + Vector3(0.044, -0.024, 0.0), Vector3(0.008, 0.008, 0.008), gold, Clay.METAL)
	# 사슬: 테에서 뺨을 타고 턱 옆까지(머리와 같이 움직인다).
	var cheek: float = Head.temple(skeleton, 1.50, -0.150)
	var chain: PackedVector3Array = _curve(PackedVector3Array([center + Vector3(0.046, -0.030, 0.002), Vector3(cheek * 0.92 + 0.012, 1.520, -0.190), Vector3(cheek + 0.010, 1.480, -0.140), Vector3(cheek + 0.006, 1.500, -0.085), Vector3(EAR.x - 0.004, 1.545, -0.055)]), 4)
	for p: Vector3 in _spaced(chain, 17):
		clay.ball(p, Vector3(0.0048, 0.0048, 0.0048), gold, Clay.METAL)


# ─────────────────────────────── 수염 칸 ───────────────────────────────

## 윗입술 겉면을 따라가는 점(side = ±1, x = 가운데에서 거리). lift = 겉면에서 뜨는 거리.
static func _lip(skeleton: Skeleton3D, x: float, y: float, lift: float) -> Vector3:
	return Vector3(x, y, Head.face_front(skeleton, x, y) - lift)


## 말린 콧수염: 가운데서 양옆으로 가늘어지며 끝이 위로 말린다.
static func _curled_mustache(clay: Clay, skeleton: Skeleton3D) -> void:
	var hair := Color("4a2f20")
	for side: float in [-1.0, 1.0]:
		var path := PackedVector3Array([_lip(skeleton, side * 0.003, LIP_Y + 0.002, 0.006), _lip(skeleton, side * 0.026, LIP_Y - 0.004, 0.008), _lip(skeleton, side * 0.050, LIP_Y - 0.010, 0.007)])
		var last: Vector3 = path[2]
		path.append_array(PackedVector3Array([last + Vector3(side * 0.022, 0.003, 0.012), last + Vector3(side * 0.032, 0.022, 0.018), last + Vector3(side * 0.024, 0.036, 0.016)]))
		clay.tube(path, [0.012, 0.0165, 0.013, 0.0100, 0.0080, 0.004], hair, Clay.MATTE, false, 6, Vector2(1.0, 0.8), Vector3(0, 0, 1))


## 두툼한 콧수염: 윗입술을 덮는 각진 덩어리(가운데가 두껍고 양끝이 처진다).
static func _thick_mustache(clay: Clay, skeleton: Skeleton3D) -> void:
	var hair := Color("3a261b")
	for side: float in [-1.0, 1.0]:
		var path := PackedVector3Array([_lip(skeleton, 0.0, LIP_Y + 0.003, 0.005), _lip(skeleton, side * 0.022, LIP_Y - 0.001, 0.009), _lip(skeleton, side * 0.044, LIP_Y - 0.012, 0.009), _lip(skeleton, side * 0.060, LIP_Y - 0.032, 0.006)])
		clay.tube(path, [0.013, 0.019, 0.017, 0.007], hair, Clay.MATTE, false, 6, Vector2(1.0, 0.75), Vector3(0, 0, 1))


## 긴 수염: 콧수염 + 턱을 감싸 가슴으로 모이는 각진 수염(산타 · 마법사). 가슴에 닿지 않게 앞으로 조금 뜬다.
static func _long_beard(clay: Clay, skeleton: Skeleton3D) -> void:
	var white := Color("ded7c9")
	for side: float in [-1.0, 1.0]:
		var path := PackedVector3Array([_lip(skeleton, 0.0, LIP_Y + 0.003, 0.006), _lip(skeleton, side * 0.024, LIP_Y - 0.002, 0.011), _lip(skeleton, side * 0.050, LIP_Y - 0.016, 0.010), _lip(skeleton, side * 0.070, LIP_Y - 0.034, 0.006)])
		clay.tube(path, [0.013, 0.018, 0.016, 0.006], white.lightened(0.10), Clay.MATTE, false, 6, Vector2(1.0, 0.75), Vector3(0, 0, 1))
	# 고리마다: 높이 · 옆 반폭 · 앞 · 뒤(턱 옆선).
	var rows: Array = []
	var jaw: float = Head.temple(skeleton, 1.46, -0.120) + 0.006
	var chin: float = Head.face_front(skeleton, 0.0, 1.385, 0.012)
	for level: Array in [[1.500, jaw * 0.98, -0.176, 0.0], [1.448, jaw, chin * 0.93, 1.0], [1.402, jaw * 0.92, chin - 0.016, 1.0], [1.352, jaw * 0.74, chin - 0.026, 1.0], [1.300, jaw * 0.50, chin - 0.026, 1.0], [1.252, jaw * 0.20, chin - 0.016, 1.0]]:
		var line := PackedVector3Array()
		for k in range(11):
			var turn: float = lerpf(-PI / 2.0, PI / 2.0, k / 10.0)
			var tuft: float = 1.05 if k % 2 == 0 else 0.95
			var back: float = -0.085 - 0.10 * smoothstep(1.44, 1.26, float(level[0]))
			var z: float = back + (float(level[2]) - back) * cos(turn) * tuft
			# 맨 윗줄은 귀밑에서 턱선을 따라 내려온다(입은 비운다).
			var y: float = float(level[0]) if float(level[3]) > 0.5 else 1.418 + 0.082 * pow(absf(sin(turn)), 2.0)
			line.append(Vector3(sin(turn) * float(level[1]) * tuft, y, z))
		rows.append(line)
	rows.reverse()
	clay.rings(rows, white, Clay.MATTE, false, [0.92, 1.0, 0.95, 1.02, 0.97], true)
	var inside: Array = []
	for row: PackedVector3Array in rows:
		var pulled := PackedVector3Array()
		for p: Vector3 in row:
			pulled.append(Vector3(p.x * 0.90, p.y, p.z + 0.012))
		inside.append(pulled)
	inside.reverse()
	clay.rings(inside, white.darkened(0.2), Clay.MATTE, false, [], true)


# ─────────────────────────────── 시계 칸 ───────────────────────────────

## 왼쪽 손목 시계: 지금 팔의 손목 둘레를 재서 감는다. kind 1 금 · 2 은 · 3 전자(검정 줄 + 초록 화면).
static func _wristwatch(clay: Clay, skeleton: Skeleton3D, kind: int) -> void:
	var a: Vector3 = skeleton.get_bone_global_rest(skeleton.find_bone("forearm.L")).origin
	var b: Vector3 = skeleton.get_bone_global_rest(skeleton.find_bone("hand.L")).origin
	var along: Vector3 = (b - a).normalized()
	var at: Vector3 = a.lerp(b, WATCH_ALONG)
	# 시계 판은 몸 바깥(−X)을 본다.
	var outward: Vector3 = Vector3.LEFT.slide(along).normalized()
	var side: Vector3 = along.cross(outward).normalized()
	var flat := PackedVector2Array()
	for p: Vector3 in _verts(skeleton.get_node_or_null("Body") as MeshInstance3D):
		var off: Vector3 = p - at
		if absf(off.dot(along)) < 0.012 and off.length() < 0.065:
			flat.append(Vector2(off.dot(outward), off.dot(side)))
	var center := Vector2.ZERO
	for q: Vector2 in flat:
		center += q / flat.size()
	for k in range(12):
		flat.append(center + Vector2.from_angle(TAU * k / 12.0) * 0.022)
	var hull: PackedVector2Array = Geometry2D.convex_hull(flat)
	var band := PackedVector3Array()
	for k in range(12):
		var q: Vector2 = Head.ray(hull, center, TAU * k / 12.0)
		q += (q - center).normalized() * 0.0035
		band.append(at + outward * q.x + side * q.y)
	var metal: int = Clay.METAL if kind < 3 else Clay.MATTE
	var strap: Color = [Color("d8ad54"), Color("b9bec6"), Color("2b2a30")][kind - 1]
	clay.tube(band, [0.0055], strap, metal, true, 6, Vector2(0.75, 2.3), along)
	var place := Transform3D(Basis(side, outward, side.cross(outward)), band[0] + outward * 0.002)
	if kind == 3:
		clay.add(MeshKit.rounded_box_mesh(Vector3(0.036, 0.014, 0.036), 0.004, 1), place, strap, Clay.SHINY)
		clay.add(MeshKit.rounded_box_mesh(Vector3(0.026, 0.004, 0.022), 0.0015, 1), place * Transform3D(Basis.IDENTITY, Vector3(0, 0.007, 0)), Color("5fe08a"), Clay.GLOW)
		return
	clay.lathe(PackedVector2Array([Vector2(0, -0.004), Vector2(0.021, -0.004), Vector2(0.021, 0.006), Vector2(0.017, 0.010), Vector2(0, 0.010)]), place, strap, metal, 10)
	clay.lathe(PackedVector2Array([Vector2(0, 0.009), Vector2(0.0155, 0.009), Vector2(0.0155, 0.0115), Vector2(0, 0.0115)]), place, Color("f3ead2"), Clay.SHINY, 10)
	for hand: Vector2 in [Vector2(0.0, 0.011), Vector2(0.008, -0.003)]:
		clay.rod(place * Vector3(0, 0.0125, 0), place * Vector3(hand.x, 0.0125, hand.y), 0.0012, Color("2b2226"))


# ─────────────────────────────── 목 칸 ───────────────────────────────

static func _scarf(clay: Clay, model: Node3D) -> void:
	var wool := Color("d9a13a")
	var line := Color("2f4a5e")
	var paint := func(index: int, _angle: float) -> Color: return line if index % 6 < 2 else wool
	var loop: PackedVector3Array = _neck_loop(model, 1.326, 0.40, 0.020, 24)
	clay.tube(loop, [0.034], wool, Clay.MATTE, true, 8, Vector2(0.85, 1.15), Vector3.UP, paint)
	var lower := PackedVector3Array()
	for p: Vector3 in loop:
		lower.append(Vector3(p.x * 1.05, p.y - 0.032, -0.015 + (p.z + 0.015) * 1.06))
	clay.tube(lower, [0.030], wool.darkened(0.10), Clay.MATTE, true, 8, Vector2(0.9, 1.0), Vector3.UP)
	# 앞으로 늘어진 두 자락과 매듭.
	var front := Vector3(0.048, 0, loop[0].z)
	for p: Vector3 in loop:
		front.z = minf(front.z, p.z)
	for tail: Array in [[0.030, -0.020, 1.06, 0.018], [0.058, 0.026, 0.985, 0.030]]:
		var path := PackedVector3Array()
		for k in range(10):
			var t: float = k / 9.0
			var y: float = lerpf(1.262, float(tail[2]), t)
			var x: float = float(tail[0]) + float(tail[1]) * t
			path.append(Vector3(x, y, minf(_front(model, y, x) - float(tail[3]), lerpf(front.z - 0.012, -0.09, t))))
		var bars := func(index: int, _angle: float) -> Color: return line if index >= 8 or index == 6 else wool
		clay.tube(_smooth(path, 2), [0.032], wool, Clay.MATTE, false, 8, Vector2(1.10, 0.32), Vector3(0, 0, 1), bars)
	clay.ball(Vector3(0.044, 1.262, front.z - 0.010), Vector3(0.042, 0.034, 0.030), wool)


static func _bow_tie(clay: Clay, model: Node3D) -> void:
	var silk := Color("b02a3c")
	var y: float = 1.252
	# 옷깃이 벌어진 옷(온)은 가운데에 겉면이 없다 → 리본이 덮는 넓이에서 가장 앞으로 나온 곳에 맞춘다.
	var z: float = -0.075
	for dy: float in [-0.024, 0.0, 0.020]:
		for x: float in [0.0, 0.025, -0.025, 0.05, -0.05]:
			z = minf(z, _front(model, y + dy, x))
	z -= 0.004
	var wing := RoundKit.rounded_polygon(PackedVector2Array([Vector2(0.006, 0.013), Vector2(0.074, 0.036), Vector2(0.074, -0.036), Vector2(0.006, -0.013)]), PackedFloat32Array([0.004, 0.014, 0.014, 0.004]))
	for side: float in [-1.0, 1.0]:
		clay.slab("bow", wing, 0.022, Transform3D(Basis(Vector3.BACK, 0.0 if side > 0.0 else PI) * Basis(Vector3.UP, 0.10), Vector3(0, y, z + 0.006)), silk, Clay.SHINY)
	clay.ball(Vector3(0, y, z - 0.008), Vector3(0.018, 0.020, 0.016), silk.darkened(0.25), Clay.SHINY)


static func _gold_chain(clay: Clay, model: Node3D) -> void:
	var gold := Color("e3b64e")
	var path: PackedVector3Array = _necklace(model, 1.150, 0.090, 0.008)
	for p: Vector3 in _spaced(path, 58):
		clay.ball(p, Vector3(0.0105, 0.0105, 0.0105), gold, Clay.METAL)
	# 다트판 메달.
	var low: Vector3 = path[0]
	var y: float = low.y - 0.046
	var z: float = minf(low.z, _front(model, y) - 0.012)
	clay.lathe(RoundKit.rounded_profile(PackedVector2Array([Vector2(0, -0.006), Vector2(0.040, -0.006), Vector2(0.040, 0.006), Vector2(0, 0.006)]), 0.004, 2),
		Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, y, z)), gold, Clay.METAL)
	for ring: Array in [[0.030, "7a2431"], [0.020, "efe6cf"], [0.010, "2f6b4d"]]:
		clay.lathe(PackedVector2Array([Vector2(0, -0.002), Vector2(ring[0], -0.002), Vector2(ring[0], 0.002), Vector2(0, 0.002)]),
			Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, y, z - 0.0065 - (0.030 - float(ring[0])) * 0.10)), Color(str(ring[1])))


static func _flower_lei(clay: Clay, model: Node3D) -> void:
	var colors: Array[Color] = [Color("e4566e"), Color("f2c84b"), Color("f3ece0"), Color("e98c3c")]
	var path: PackedVector3Array = _necklace(model, 1.125, 0.105, 0.012)
	var flowers: PackedVector3Array = _spaced(path, 29)
	for k in range(28):
		var center: Vector3 = flowers[k]
		var along_path: Vector3 = (flowers[(k + 1) % 28] - flowers[(k + 27) % 28]).normalized()
		var out: Vector3 = Vector3(center.x * 0.8, 0.05, center.z + 0.015).slide(along_path).normalized()
		var side: Vector3 = along_path
		var up: Vector3 = side.cross(out).normalized()
		for petal in range(5):
			var angle: float = TAU * petal / 5.0 + k
			var along: Vector3 = side * cos(angle) + up * sin(angle)
			clay.ball(center + along * 0.018 + out * 0.004, Vector3(0.020, 0.008, 0.015), colors[k % 4], Clay.MATTE, Basis(along, out, along.cross(out)))
		clay.ball(center + out * 0.011, Vector3(0.008, 0.008, 0.008), Color("f2c84b") if k % 4 != 1 else Color("c8643c"))


static func _bandana(clay: Clay, model: Node3D) -> void:
	var cloth := Color("2f5f8f")
	var loop: PackedVector3Array = _neck_loop(model, 1.322, 0.42, 0.010, 24)
	clay.tube(loop, [0.022], cloth, Clay.MATTE, true, 8, Vector2(0.65, 1.15), Vector3.UP)
	# 앞으로 접힌 세모 천: 목 고리에서 나와 가슴 겉면을 따라 내려온다.
	var top: float = 1.0
	for p: Vector3 in loop:
		top = minf(top, p.z)
	var rows: Array = []
	var edge := PackedVector3Array()
	for r in range(11):
		var t: float = r / 10.0
		var y: float = lerpf(1.286, 1.140, t)
		var half: float = lerpf(0.098, 0.004, pow(t, 0.92))
		var row := PackedVector3Array()
		for c in range(13):
			var u: float = c / 6.0 - 1.0
			var x: float = half * u
			var hang: float = y - 0.004 * cos(u * 3.0) - 0.010 * absf(u) * (1.0 - t)
			var z: float = minf(minf(_front(model, hang, x), _front(model, hang + 0.014, x)) - 0.018, lerpf(top + 0.002 + 2.6 * x * x, -0.06, smoothstep(0.0, 0.8, t)))
			row.append(Vector3(x, hang, z - 0.004 * cos(u * 9.0) * (1.0 - t)))
		rows.append(row)
	for r in range(11):
		edge.append(rows[r][0])
	for r in range(10, -1, -1):
		edge.append(rows[r][12])
	clay.sheet(rows, cloth)
	clay.tube(edge, [0.0045], Color("e9e2cc"), Clay.MATTE, false, 8)
	for dot: Vector2i in [Vector2i(1, 3), Vector2i(1, 9), Vector2i(2, 6), Vector2i(4, 3), Vector2i(4, 9), Vector2i(5, 6), Vector2i(7, 4), Vector2i(7, 8)]:
		clay.ball(rows[dot.x][dot.y], Vector3(0.0085, 0.0085, 0.0035), Color("f0ead8"))
	var knot: Vector3 = loop[6]
	clay.ball(knot + Vector3(0, -0.004, 0.018), Vector3(0.024, 0.019, 0.016), cloth)
	for side: float in [-1.0, 1.0]:
		clay.tube(PackedVector3Array([knot + Vector3(0, -0.006, 0.020), knot + Vector3(side * 0.030, -0.040, 0.026), knot + Vector3(side * 0.042, -0.070, 0.022)]), [0.012, 0.017, 0.010], cloth, Clay.MATTE, false, 10, Vector2(1.0, 0.35), Vector3(0, 0, 1))


# ─────────────────────────────── 허리 칸 ───────────────────────────────

const TUBE_RADIUS: float = 0.054
const TUBE_Y: float = 0.905

static func _tube_path(model: Node3D, count: int = 24) -> PackedVector3Array:
	var girth: Vector3 = _girth(model, 0.84, 0.98, 0.18)
	var center := Vector3(0, TUBE_Y, (girth.y + girth.z) * 0.5)
	return _loop(center, Vector2(girth.x + TUBE_RADIUS * 0.82, (girth.z - girth.y) * 0.5 + TUBE_RADIUS * 0.92), 2.35, count, 0.10)


static func _donut_tube(clay: Clay, model: Node3D) -> void:
	var path: PackedVector3Array = _tube_path(model)
	var dough := Color("d9a25f")
	var icing := Color("ee86a8")
	var paint := func(index: int, angle: float) -> Color: return icing if sin(angle) > -0.12 + 0.20 * sin(index * 0.9) else dough
	clay.tube(path, [TUBE_RADIUS], dough, Clay.SHINY, true, 10, Vector2.ONE, Vector3.UP, paint)
	path = _tube_path(model, 56)
	var sprinkles: Array[Color] = [Color("f6ecd2"), Color("f2c84b"), Color("62b4dd"), Color("7cc28a"), Color("b8343a")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261130
	for k in range(46):
		var i: int = (k * 56 / 46) % path.size()
		var along: Vector3 = (path[(i + 1) % path.size()] - path[i]).normalized()
		var side: Vector3 = along.cross(Vector3.UP).normalized()
		var angle: float = rng.randf_range(0.35, PI - 0.35)
		var out: Vector3 = side * cos(angle) + side.cross(along) * sin(angle)
		var spin: float = rng.randf_range(0.0, TAU)
		var lie: Vector3 = (along * cos(spin) + out.cross(along) * sin(spin)) * 0.010
		var at: Vector3 = path[i] + out * (TUBE_RADIUS + 0.001)
		clay.tube(PackedVector3Array([at - lie, at + lie]), [0.0046], sprinkles[k % 5], Clay.SHINY, false, 5)


static func _duck_tube(clay: Clay, model: Node3D) -> void:
	var path: PackedVector3Array = _tube_path(model)
	var yellow := Color("f2c23a")
	clay.tube(path, [TUBE_RADIUS], yellow, Clay.SHINY, true, 10)
	path = _tube_path(model, 56)
	# 오리 머리: 오른쪽 앞(카드를 드는 왼손과 겹치지 않게).
	var base: Vector3 = path[posmod(int(round(56.0 * (1.0 - 0.175))), 56)]
	var out: Vector3 = Vector3(base.x, 0, base.z).normalized()
	var neck: Vector3 = base + out * 0.030 + Vector3(0, 0.045, 0)
	var head: Vector3 = base + out * 0.052 + Vector3(0, 0.125, 0)
	clay.tube(PackedVector3Array([base + Vector3(0, 0.02, 0), neck, head]), [0.046, 0.040, 0.044], yellow, Clay.SHINY, false, 8)
	clay.ball(head, Vector3(0.056, 0.053, 0.056), yellow, Clay.SHINY)
	var side: Vector3 = out.cross(Vector3.UP).normalized()
	var turn := Basis(side, Vector3.UP, -out)
	clay.ball(head + out * 0.058 - Vector3(0, 0.010, 0), Vector3(0.030, 0.011, 0.030), Color("e07a2c"), Clay.SHINY, turn)
	for s: float in [-1.0, 1.0]:
		clay.ball(head + out * 0.034 + side * s * 0.034 + Vector3(0, 0.016, 0), Vector3(0.011, 0.013, 0.011), Color("1d1a1c"), Clay.SHINY)
	var tail: Vector3 = path[posmod(int(round(56.0 * 0.325)), 56)]
	var back: Vector3 = Vector3(tail.x, 0, tail.z).normalized()
	clay.tube(PackedVector3Array([tail + back * 0.02 + Vector3(0, 0.02, 0), tail + back * 0.06 + Vector3(0, 0.075, 0)]), [0.032, 0.008], yellow, Clay.SHINY, false, 12)


static func _melon_tube(clay: Clay, model: Node3D) -> void:
	var dark := Color("2c6b3c")
	var light := Color("79b254")
	var red := Color("d8484c")
	var rind := Color("e9e2c4")
	var paint := func(index: int, angle: float) -> Color:
		var up: float = sin(angle)
		if up > 0.62:
			return red
		if up > 0.42:
			return rind
		return dark if index % 3 == 0 else light
	var path: PackedVector3Array = _tube_path(model)
	clay.tube(path, [TUBE_RADIUS], dark, Clay.SHINY, true, 14, Vector2.ONE, Vector3.UP, paint)
	path = _tube_path(model, 56)
	for k in range(22):
		var i: int = (k * 56 / 22) % path.size()
		var along: Vector3 = (path[(i + 1) % path.size()] - path[i]).normalized()
		var side: Vector3 = along.cross(Vector3.UP).normalized() * (0.018 if k % 2 == 0 else -0.018)
		clay.ball(path[i] + side + Vector3(0, TUBE_RADIUS * 0.955, 0), Vector3(0.0055, 0.004, 0.009), Color("2a1b1c"), Clay.SHINY, Basis(along.cross(Vector3.UP).normalized(), Vector3.UP, -along))


static func _champion_belt(clay: Clay, model: Node3D) -> void:
	var y: float = 0.865
	var loop: PackedVector3Array = _waist_loop(model, y, 0.030, 0.003, 28)
	clay.tube(loop, [0.030], Color("332a2f"), Clay.SHINY, true, 6, Vector2(0.20, 1.25), Vector3.UP)
	var front := Vector3(0, y - 0.004, loop[0].z - 0.006)
	var flat := Basis(Vector3.RIGHT, PI / 2.0)
	clay.lathe(RoundKit.rounded_profile(PackedVector2Array([Vector2(0, -0.012), Vector2(0.074, -0.012), Vector2(0.074, 0.010), Vector2(0.060, 0.018), Vector2(0, 0.018)]), 0.006, 3),
		Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), front), Color("e3b64e"), Clay.METAL, 12)
	for ring: Array in [[0.054, "7a2431"], [0.038, "efe6cf"], [0.022, "2f6b4d"], [0.010, "b8343a"]]:
		clay.lathe(PackedVector2Array([Vector2(0, -0.0015), Vector2(ring[0], -0.0015), Vector2(ring[0], 0.0015), Vector2(0, 0.0015)]),
			Transform3D(flat, front + Vector3(0, 0, -0.019 - (0.054 - float(ring[0])) * 0.06)), Color(str(ring[1])), Clay.MATTE, 12)
	for side: float in [-1.0, 1.0]:
		var plate := RoundKit.rounded_polygon(PackedVector2Array([Vector2(-0.026, 0.030), Vector2(0.026, 0.026), Vector2(0.026, -0.026), Vector2(-0.026, -0.030)]), PackedFloat32Array([0.008, 0.008, 0.008, 0.008]))
		clay.slab("belt", plate, 0.010, Transform3D(Basis(Vector3.UP, side * 0.55), Vector3(side * 0.112, y, loop[0].z + 0.004)), Color("e3b64e"), Clay.METAL)


static func _hip_bag(clay: Clay, model: Node3D) -> void:
	var y: float = 0.880
	var loop: PackedVector3Array = _waist_loop(model, y, 0.024, 0.006, 28)
	clay.tube(loop, [0.020], Color("2f2c34"), Clay.MATTE, true, 6, Vector2(0.36, 1.1), Vector3.UP)
	var front: float = loop[0].z
	var cloth := Color("c8643c")
	var tilt := Basis(Vector3.UP, -0.12)
	clay.add(MeshKit.rounded_box_mesh(Vector3(0.205, 0.112, 0.074), 0.036, 5), Transform3D(tilt, Vector3(0.040, y - 0.012, front - 0.030)), cloth)
	clay.add(MeshKit.rounded_box_mesh(Vector3(0.150, 0.064, 0.030), 0.014, 4), Transform3D(tilt, Vector3(0.040, y - 0.028, front - 0.062)), cloth.darkened(0.16))
	clay.tube(PackedVector3Array([Vector3(-0.044, y + 0.020, front - 0.050), Vector3(0.036, y + 0.026, front - 0.066), Vector3(0.116, y + 0.020, front - 0.070)]), [0.0045], Color("f0d27a"), Clay.METAL, false, 6)
	clay.rod(Vector3(0.112, y + 0.016, front - 0.072), Vector3(0.112, y - 0.010, front - 0.076), 0.005, Color("f0d27a"), Clay.METAL)


# ─────────────────────────────── 등 칸 ───────────────────────────────

## 몸통을 따라 도는 납작한 띠(끈): 넓은 면이 늘 몸 바깥을 본다. half = 폭의 절반 · thick = 두께.
static func _webbing(clay: Clay, path: PackedVector3Array, half: float, thick: float, color: Color) -> void:
	var rows: Array = []
	for k in range(path.size()):
		var p: Vector3 = path[k]
		var along: Vector3 = (path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]).normalized()
		# 몸통 가운데 축(어깨 위에서는 어깨 속)에서 바깥으로.
		var axis := Vector3(p.x * smoothstep(1.16, 1.27, p.y), minf(p.y, 1.235), 0.0)
		var out: Vector3 = (p - axis).slide(along).normalized()
		var side: Vector3 = out.cross(along) * half
		var lift: Vector3 = out * thick * 0.5
		rows.append(PackedVector3Array([p + lift + side, p - lift + side, p - lift - side, p + lift - side]))
	clay.rings(rows, color)


## 어깨끈: 등 위 → 어깨 → 가슴 앞 → 겨드랑이 밑 옆구리 → 등 아래. 한 줄로 이어 옆구리에서 끊긴 고리처럼 보이지 않는다.
static func _straps(clay: Clay, model: Node3D, color: Color) -> void:
	var waist: PackedVector3Array = _waist_loop(model, 0.985, 0.014, 0.004, 24)
	for side: float in [-1.0, 1.0]:
		var x: float = side * 0.092
		var path := PackedVector3Array([Vector3(x, 1.22, _back(model, 1.22, x) + 0.010), Vector3(x, 1.290, 0.050), Vector3(x, 1.312, 0.0), Vector3(x, 1.290, -0.045)])
		path.append_array(_lay(model, -1, PackedVector2Array([Vector2(x, 1.24), Vector2(x * 1.03, 1.18), Vector2(x * 1.12, 1.11), Vector2(x * 1.28, 1.045)]), 0.006))
		for k: int in [3, 5, 7, 9]:
			var at: Vector3 = waist[k if side > 0.0 else 24 - k]
			path.append(Vector3(at.x, lerpf(1.005, 0.965, (k - 3) / 6.0), at.z))
		_webbing(clay, _smooth(_curve(path, 3), 3), 0.016, 0.010, color)


static func _backpack(clay: Clay, model: Node3D) -> void:
	var z: float = _back(model, 1.08)
	var body := Color("3f6f5a")
	clay.add(MeshKit.rounded_box_mesh(Vector3(0.27, 0.30, 0.13), 0.055, 5), Transform3D(Basis(Vector3.RIGHT, 0.03), Vector3(0, 1.075, z + 0.068)), body)
	clay.add(MeshKit.rounded_box_mesh(Vector3(0.20, 0.14, 0.06), 0.028, 4), Transform3D(Basis.IDENTITY, Vector3(0, 1.010, z + 0.142)), body.darkened(0.18))
	clay.add(MeshKit.rounded_box_mesh(Vector3(0.275, 0.10, 0.145), 0.045, 4), Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 1.195, z + 0.070)), Color("8a5a34"))
	for side: float in [-1.0, 1.0]:
		clay.add(MeshKit.rounded_box_mesh(Vector3(0.026, 0.13, 0.012), 0.005, 2), Transform3D(Basis(Vector3.RIGHT, 0.03), Vector3(side * 0.075, 1.120, z + 0.140)), Color("5f3d24"))
		clay.ball(Vector3(side * 0.075, 1.072, z + 0.150), Vector3(0.013, 0.013, 0.008), Color("e3b64e"), Clay.METAL)
	# 위에 얹은 돗자리 두루마리.
	clay.rod(Vector3(-0.15, 1.262, z + 0.070), Vector3(0.15, 1.262, z + 0.070), 0.036, Color("d9a25f"))
	for side: float in [-1.0, 1.0]:
		clay.tube(_turned(_loop(Vector3.ZERO, Vector2(0.038, 0.038), 2.0, 18), Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(side * 0.085, 1.262, z + 0.070))), [0.006], Color("5f3d24"), Clay.MATTE, true, 6, Vector2.ONE, Vector3(1, 0, 0))
	_straps(clay, model, Color("8a5a34"))


## 깃털 하나(뿌리 a → 끝 b).
static func _feather(clay: Clay, a: Vector3, b: Vector3, width: float, color: Color, face: Vector3) -> void:
	var along: Vector3 = (b - a).normalized()
	var thin: Vector3 = face.slide(along).normalized()
	clay.ball(a.lerp(b, 0.5), Vector3(a.distance_to(b) * 0.56, width, 0.011), color, Clay.MATTE, Basis(along, thin.cross(along), thin))


static func _angel_wings(clay: Clay, model: Node3D) -> void:
	var z: float = _back(model, 1.14)
	for side: float in [-1.0, 1.0]:
		var root := Vector3(side * 0.045, 1.150, z + 0.012)
		var shoulder := Vector3(side * 0.150, 1.275, z + 0.085)
		var tip := Vector3(side * 0.300, 1.330, z + 0.140)
		var face := Vector3(-side * 0.45, 0.0, 1.0).normalized()
		clay.tube(PackedVector3Array([root, root.lerp(shoulder, 0.55) + Vector3(0, 0.015, 0), shoulder, tip]), [0.022, 0.028, 0.026, 0.014], Color("f4efe6"), Clay.MATTE, false, 12)
		for layer in range(2):
			var count: int = 7 - layer
			for k in range(count):
				var t: float = float(k) / (count - 1)
				var from: Vector3 = root.lerp(shoulder, t * 2.0) if t < 0.5 else shoulder.lerp(tip, (t - 0.5) * 2.0)
				var out := Vector3(side * lerpf(0.10, 0.95, t), lerpf(-1.0, -0.42, t), 0.22).normalized()
				var length: float = lerpf(0.15, 0.27, sin(t * PI * 0.75)) * (1.0 - 0.36 * layer)
				_feather(clay, from + face * 0.010 * layer, from + out * length + face * 0.010 * layer, 0.033 - 0.004 * layer, Color("f4efe6") if layer == 0 else Color("e2d8c8"), face)


static func _bat_wings(clay: Clay, model: Node3D) -> void:
	var z: float = _back(model, 1.14)
	var skin := Color("a8343a")
	var bone := Color("2b1a24")
	for side: float in [-1.0, 1.0]:
		# 펼친 막: 뼈대 사이를 안으로 파인 테두리.
		var outline := PackedVector2Array()
		var knots: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.10, 0.145), Vector2(0.33, 0.205), Vector2(0.345, -0.02), Vector2(0.225, -0.125), Vector2(0.085, -0.140)]
		for k in range(knots.size()):
			var a: Vector2 = knots[k]
			var b: Vector2 = knots[(k + 1) % knots.size()]
			var dip: float = 0.0 if k < 2 else 0.22
			var middle: Vector2 = (a + b) * 0.5
			var inward: Vector2 = (Vector2(0.14, 0.04) - middle) * dip
			for s in range(6):
				var t: float = s / 6.0
				outline.append(a.lerp(b, t) + inward * 4.0 * t * (1.0 - t))
		var turn := Basis(Vector3.UP, -side * 0.42)
		var root := Vector3(side * 0.045, 1.130, z + 0.016)
		var place := Transform3D(turn * Basis.from_scale(Vector3(side, 1, 1)), root)
		clay.slab("bat", outline, 0.008, place, skin)
		for k: int in [1, 2, 3, 4, 5]:
			var from: Vector2 = Vector2.ZERO if k <= 1 or k == 5 else knots[1]
			clay.rod(place * Vector3(from.x, from.y, -0.004), place * Vector3(knots[k].x, knots[k].y, -0.004), 0.011, bone, Clay.MATTE, 0.005)
		clay.ball(place * Vector3(knots[1].x, knots[1].y, -0.004), Vector3(0.016, 0.016, 0.016), bone)


static func _wind_up_key(clay: Clay, model: Node3D) -> void:
	var gold := Color("e3b64e")
	var z: float = _back(model, 1.06)
	var y: float = 1.065
	clay.lathe(RoundKit.rounded_profile(PackedVector2Array([Vector2(0, 0), Vector2(0.038, 0), Vector2(0.034, 0.014), Vector2(0, 0.016)]), 0.005, 2), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, y, z - 0.004)), Color("8d7a4a"), Clay.METAL)
	clay.rod(Vector3(0, y, z), Vector3(0, y, z + 0.115), 0.014, gold, Clay.METAL)
	clay.rod(Vector3(0, y, z + 0.100), Vector3(0, y, z + 0.135), 0.022, gold, Clay.METAL)
	# 나비 손잡이: 고리 둘(비스듬히 돌아간 채).
	var tilt := Basis(Vector3.BACK, 0.5)
	for side: float in [-1.0, 1.0]:
		var ring := PackedVector3Array()
		for k in range(12):
			var angle: float = TAU * k / 12.0
			ring.append(Vector3(0, y, z + 0.118) + tilt * Vector3(side * 0.074 + cos(angle) * 0.058, sin(angle) * 0.046, 0))
		clay.tube(ring, [0.013], gold, Clay.METAL, true, 10, Vector2(1.0, 0.8), Vector3(0, 0, 1))


## 다트 통: 등에 비스듬히 멘 가죽 통에 다트 다섯 자루.
static func _quiver(clay: Clay, model: Node3D) -> void:
	var z: float = _back(model, 1.08)
	var axis := Vector3(0.42, 1.0, 0.04).normalized()
	var low := Vector3(-0.095, 0.955, z + 0.052)
	var turn := Basis(Quaternion(Vector3.UP, axis))
	clay.lathe(RoundKit.rounded_profile(PackedVector2Array([Vector2(0, 0), Vector2(0.044, 0), Vector2(0.054, 0.28), Vector2(0.044, 0.285), Vector2(0.040, 0.25), Vector2(0, 0.25)]), 0.010, 3),
		Transform3D(turn, low), Color("7a4a2a"))
	for h: float in [0.035, 0.255]:
		clay.tube(_turned(_loop(Vector3.ZERO, Vector2.ONE * lerpf(0.045, 0.054, h / 0.28), 2.0, 12), Transform3D(turn, low + axis * h)), [0.009], Color("c9a24f"), Clay.METAL, true, 8, Vector2.ONE, axis)
	var flights: Array[Color] = [Color("b8343a"), Color("e3c043"), Color("3f9a55"), Color("62b4dd"), Color("e48aae")]
	for k in range(5):
		var angle: float = TAU * k / 5.0
		var offset: Vector3 = turn * Vector3(cos(angle) * 0.026, 0, sin(angle) * 0.026)
		var lean: Vector3 = (axis + offset * 3.0).normalized()
		var from: Vector3 = low + axis * 0.22 + offset
		var to: Vector3 = from + lean * (0.115 + 0.012 * (k % 3))
		clay.rod(from, to, 0.0065, Color("3a3438"), Clay.SHINY)
		var fin := RoundKit.rounded_polygon(PackedVector2Array([Vector2(-0.022, 0.0), Vector2(0.022, 0.0), Vector2(0.022, 0.040), Vector2(-0.022, 0.040)]), PackedFloat32Array([0.010, 0.010, 0.004, 0.004]))
		var stand := Basis(Quaternion(Vector3.UP, lean))
		for q in range(2):
			var blade := stand * Basis(Vector3.UP, angle + q * PI / 2.0)
			clay.slab("flight", fin, 0.003, Transform3D(blade, to - lean * 0.012 + blade.z * 0.0015), flights[k], Clay.SHINY)
	# 어깨에서 허리로 비스듬히 도는 끈: 앞은 가슴 겉면, 뒤는 등 겉면을 따라간다.
	var strap := _lay(model, -1, PackedVector2Array([Vector2(0.094, 1.245), Vector2(0.062, 1.19), Vector2(0.020, 1.12), Vector2(-0.030, 1.05), Vector2(-0.080, 0.99), Vector2(-0.120, 0.955)]), 0.007)
	strap.append(_waist_loop(model, 0.938, 0.014, 0.006, 24)[18])
	strap.append_array(_lay(model, 1, PackedVector2Array([Vector2(-0.115, 0.950), Vector2(-0.060, 1.01), Vector2(0.0, 1.09), Vector2(0.060, 1.17), Vector2(0.090, 1.225)]), 0.006))
	strap.append_array(PackedVector3Array([Vector3(0.104, 1.290, 0.050), Vector3(0.106, 1.312, 0.0), Vector3(0.102, 1.290, -0.045), strap[0]]))
	_webbing(clay, _smooth(_curve(strap, 3), 2), 0.017, 0.010, Color("5f3d24"))


## 영웅 망토: 어깨에서 허리 아래까지 각지게 접힌 붉은 천 + 목 앞 금 단추 둘. 가슴뼈를 따라 움직이므로 앉은 다리에 닿지 않게 엉덩이 위에서 끝난다.
static func _hero_cape(clay: Clay, model: Node3D) -> void:
	var cloth := Color("b3303c")
	var rows: Array = []
	var inner: Array = []
	# 줄마다: 높이 · 반폭 · 등에서 뜨는 거리 · 주름 깊이.
	for level: Array in [[1.312, 0.092, 0.014, 0.0], [1.262, 0.148, 0.018, 0.003], [1.170, 0.166, 0.030, 0.008], [1.050, 0.180, 0.044, 0.012], [0.925, 0.198, 0.060, 0.015], [0.800, 0.216, 0.078, 0.018]]:
		var y: float = level[0]
		var line := PackedVector3Array()
		var under := PackedVector3Array()
		for c in range(13):
			var u: float = c / 6.0 - 1.0
			var x: float = float(level[1]) * u
			# 옆 끝은 등판 너머까지 나간다 → 등이 넓은 곳의 깊이를 이어 쓴다.
			var body: float = maxf(_back(model, clampf(y, 0.84, 1.24), clampf(x, -0.11, 0.11)), _back(model, clampf(y - 0.03, 0.84, 1.24), clampf(x, -0.11, 0.11)))
			var z: float = body + float(level[2]) + float(level[3]) * (1.0 if c % 2 == 0 else -1.0)
			if y > 1.30:
				z = 0.052 - 0.045 * u * u
			line.append(Vector3(x, y - (0.010 if c % 2 == 0 and y < 0.81 else 0.0), z))
			under.append(line[c] - Vector3(0, 0, 0.007))
		rows.append(line)
		inner.append(under)
	# 아래 줄에서 위 줄로. 겉은 뒤(+Z)를 보게 오른쪽 → 왼쪽으로, 안감은 앞을 보게 왼쪽 → 오른쪽으로 짠다.
	rows.reverse()
	inner.reverse()
	var outside: Array = []
	for line: PackedVector3Array in rows:
		var turned := PackedVector3Array()
		for k in range(line.size() - 1, -1, -1):
			turned.append(line[k])
		outside.append(turned)
	clay.rings(outside, cloth, Clay.MATTE, false, [0.94, 1.0, 1.05, 1.0, 0.96], true)
	clay.rings(inner, Color("6b2430"), Clay.MATTE, false, [], true)
	# 어깨를 감싸 목 앞으로 넘어오는 깃과 단추.
	for side: float in [-1.0, 1.0]:
		var at: Vector3 = Vector3(side * 0.072, 1.246, _front(model, 1.246, side * 0.072) - 0.008)
		clay.tube(PackedVector3Array([Vector3(side * 0.082, 1.296, 0.030), Vector3(side * 0.094, 1.304, -0.004), Vector3(side * 0.092, 1.286, -0.044), at]), [0.012, 0.018, 0.017, 0.012], cloth.lightened(0.06), Clay.MATTE, false, 6, Vector2(1.2, 0.5), Vector3(0, 0, 1))
		clay.lathe(PackedVector2Array([Vector2(0, -0.004), Vector2(0.018, -0.004), Vector2(0.014, 0.008), Vector2(0, 0.010)]), Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), at - Vector3(0, 0, 0.006)), Color("e3b64e"), Clay.METAL, 8)
	clay.tube(PackedVector3Array([Vector3(-0.072, 1.244, _front(model, 1.244, -0.072) - 0.012), Vector3(0, 1.226, _front(model, 1.226, 0.0) - 0.012), Vector3(0.072, 1.244, _front(model, 1.244, 0.072) - 0.012)]), [0.0045], Color("e3b64e"), Clay.METAL, false, 6)
