extends RefCounted
## [부품] 꾸미기 소품을 빚는 점토(outfit_extras.gd 가 쓴다). 디자인 담당 소유.
## 조각을 여러 개 더한 뒤 commit() 하면 **메시 하나**가 된다(색은 정점에 — 소품 하나에 드로우콜 1~2개).
## 마감: MATTE 무광 점토 · SHINY 금속·비닐 · GLOW 스스로 빛남 · GLASS 반투명.

const RoundKit = preload("res://art/pub/round_kit.gd")

enum { MATTE, SHINY, GLOW, GLASS, METAL }

static var _materials: Dictionary = {}
static var _unit_balls: Dictionary = {}

var _parts: Dictionary = {}


## 메시 하나를 자리(at)에 더한다.
func add(mesh: Mesh, at: Transform3D, color: Color, finish: int = MATTE) -> void:
	var flip: bool = at.basis.determinant() < 0.0
	var turn: Basis = at.basis.inverse().transposed()
	for surface in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var points := PackedVector3Array()
		var facing := PackedVector3Array()
		points.resize(verts.size())
		facing.resize(verts.size())
		for i in range(verts.size()):
			points[i] = at * verts[i]
			facing[i] = (turn * normals[i]).normalized()
		var order := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			order = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
		else:
			order.resize(verts.size())
			for i in range(verts.size()):
				order[i] = i
		if flip:
			for t in range(0, order.size(), 3):
				var keep: int = order[t + 1]
				order[t + 1] = order[t + 2]
				order[t + 2] = keep
		var colors := PackedColorArray()
		colors.resize(verts.size())
		colors.fill(color)
		_append(points, facing, colors, order, finish)


func ball(center: Vector3, radii: Vector3, color: Color, finish: int = MATTE, turn: Basis = Basis.IDENTITY) -> void:
	# 작은 알은 면을 줄인다(목걸이 구슬·꽃잎이 수십 개라 그대로면 삼각형이 3만 개를 넘는다).
	var size: float = maxf(radii.x, maxf(radii.y, radii.z))
	var sides: int = 8 if size < 0.016 else (12 if size < 0.04 else 16)
	if not _unit_balls.has(sides):
		_unit_balls[sides] = RoundKit.sphere_mesh(1.0, sides)
	add(_unit_balls[sides], Transform3D(turn * Basis.from_scale(radii), center), color, finish)


func lathe(profile: PackedVector2Array, at: Transform3D, color: Color, finish: int = MATTE, segments: int = 24) -> void:
	add(RoundKit.lathe_mesh(profile, segments), at, color, finish)


## 납작한 판(outline = x·y 평면, 두께 방향 z).
func slab(key: String, outline: PackedVector2Array, thickness: float, at: Transform3D, color: Color, finish: int = MATTE) -> void:
	add(RoundKit.solid_shape_mesh("outfit_slab_" + key, outline, thickness), at, color, finish)


func rod(a: Vector3, b: Vector3, radius: float, color: Color, finish: int = MATTE, tip: float = -1.0) -> void:
	tube(PackedVector3Array([a, b]), [radius, radius if tip < 0.0 else tip], color, finish)


## 점들을 따라가는 관. radii = 점마다 반지름(하나면 모두 같다) · flat = 단면 (옆, 위) 비율 · up = 단면의 위쪽.
## closed = 고리. paint 가 있으면 paint.call(점 번호, 단면 각도) 가 색이다. round_ends = 끝을 둥글게 닫는다.
func tube(points: PackedVector3Array, radii: Array, color: Color, finish: int = MATTE, closed: bool = false, sides: int = 12,
		flat: Vector2 = Vector2.ONE, up: Vector3 = Vector3.UP, paint: Callable = Callable()) -> void:
	var count: int = points.size()
	var rings: Array = []
	for i in range(count):
		var ahead: Vector3 = points[(i + 1) % count] if closed else points[mini(i + 1, count - 1)]
		var behind: Vector3 = points[(i - 1 + count) % count] if closed else points[maxi(i - 1, 0)]
		rings.append([points[i], (ahead - behind).normalized(), float(radii[i % radii.size()]), i])
	if not closed:
		# 끝을 반구로 닫는다.
		for step: Vector2 in [Vector2(0.5, 0.866), Vector2(0.85, 0.527), Vector2(0.985, 0.17)]:
			var first: Array = rings[0]
			var last: Array = rings[rings.size() - 1]
			var r0: float = float(radii[0])
			var r1: float = float(radii[(count - 1) % radii.size()])
			rings.push_front([points[0] - (first[1] as Vector3) * r0 * step.x, first[1], r0 * step.y, 0])
			rings.append([points[count - 1] + (last[1] as Vector3) * r1 * step.x, last[1], r1 * step.y, count - 1])
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var total: int = rings.size()
	for i in range(total):
		var ring: Array = rings[i]
		var tangent: Vector3 = ring[1]
		var hint: Vector3 = up if absf(tangent.dot(up)) < 0.95 else Vector3.RIGHT
		var side: Vector3 = tangent.cross(hint).normalized()
		var top: Vector3 = side.cross(tangent).normalized()
		# 굵기가 바뀌는 쪽으로 법선을 조금 눕힌다(끝이 둥글게 보이게).
		var before: Array = rings[(i - 1 + total) % total] if closed else rings[maxi(i - 1, 0)]
		var after: Array = rings[(i + 1) % total] if closed else rings[mini(i + 1, total - 1)]
		var run: float = maxf((after[0] as Vector3).distance_to(before[0]), 0.0001)
		var slope: float = clampf((float(before[2]) - float(after[2])) / run, -4.0, 4.0)
		for k in range(sides):
			var angle: float = TAU * float(k) / sides
			var offset: Vector3 = (side * cos(angle) * flat.x + top * sin(angle) * flat.y) * float(ring[2])
			verts.append((ring[0] as Vector3) + offset)
			normals.append(((side * cos(angle) / flat.x + top * sin(angle) / flat.y).normalized() + tangent * slope).normalized())
			colors.append(paint.call(int(ring[3]), angle) if paint.is_valid() else color)
	var order := PackedInt32Array()
	for i in range(total if closed else total - 1):
		var next: int = (i + 1) % total
		for k in range(sides):
			var l: int = (k + 1) % sides
			_quad(verts, normals, order, i * sides + k, i * sides + l, next * sides + l, next * sides + k)
	if not closed:
		for end: int in [0, total - 1]:
			var ring: Array = rings[end]
			var out: Vector3 = (ring[1] as Vector3) * (-1.0 if end == 0 else 1.0)
			var middle: int = verts.size()
			verts.append(ring[0])
			normals.append(out)
			colors.append(colors[end * sides])
			for k in range(sides):
				_triangle(verts, out, order, middle, end * sides + k, end * sides + (k + 1) % sides)
	_append(verts, normals, colors, order, finish)


## 천 한 장(rows = 같은 개수의 점 줄들). 앞뒤 양면.
func sheet(rows: Array, color: Color, finish: int = MATTE) -> void:
	var width: int = (rows[0] as PackedVector3Array).size()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for face: float in [1.0, -1.0]:
		for r in range(rows.size()):
			for c in range(width):
				var along: Vector3 = rows[r][mini(c + 1, width - 1)] - rows[r][maxi(c - 1, 0)]
				var down: Vector3 = rows[mini(r + 1, rows.size() - 1)][c] - rows[maxi(r - 1, 0)][c]
				verts.append(rows[r][c])
				normals.append(along.cross(down).normalized() * face)
				colors.append(color)
	var order := PackedInt32Array()
	for face in range(2):
		var first: int = face * rows.size() * width
		for r in range(rows.size() - 1):
			for c in range(width - 1):
				_quad(verts, normals, order, first + r * width + c, first + r * width + c + 1, first + (r + 1) * width + c + 1, first + (r + 1) * width + c)
	_append(verts, normals, colors, order, finish)


func commit() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for finish: int in _parts:
		var part: Array = _parts[finish]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = part[0]
		arrays[Mesh.ARRAY_NORMAL] = part[1]
		arrays[Mesh.ARRAY_COLOR] = part[2]
		arrays[Mesh.ARRAY_INDEX] = part[3]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _material(finish))
	return mesh


func _append(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, order: PackedInt32Array, finish: int) -> void:
	if not _parts.has(finish):
		_parts[finish] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
	var part: Array = _parts[finish]
	var first: int = (part[0] as PackedVector3Array).size()
	part[0].append_array(verts)
	part[1].append_array(normals)
	part[2].append_array(colors)
	for i in range(order.size()):
		part[3].append(first + order[i])


func _quad(verts: PackedVector3Array, normals: PackedVector3Array, order: PackedInt32Array, a: int, b: int, c: int, d: int) -> void:
	var out: Vector3 = normals[a] + normals[b] + normals[c] + normals[d]
	_triangle(verts, out, order, a, b, c)
	_triangle(verts, out, order, a, c, d)


## Godot 앞면 = 시계 방향. (b−a)×(c−a) 가 바깥(out)을 보면 순서를 뒤집는다.
func _triangle(verts: PackedVector3Array, out: Vector3, order: PackedInt32Array, a: int, b: int, c: int) -> void:
	if (verts[b] - verts[a]).cross(verts[c] - verts[a]).dot(out) > 0.0:
		order.append_array([a, c, b])
	else:
		order.append_array([a, b, c])


static func _material(finish: int) -> StandardMaterial3D:
	if _materials.has(finish):
		return _materials[finish]
	var material := StandardMaterial3D.new()
	material.resource_name = "OutfitClay_%d" % finish
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	material.roughness = 0.82
	match finish:
		MATTE:
			material.rim_enabled = true
			material.rim = 0.16
			material.rim_tint = 0.75
		SHINY:
			material.roughness = 0.34
			material.rim_enabled = true
			material.rim = 0.2
			material.rim_tint = 0.6
		METAL:
			# 펍은 비칠 하늘이 없어 금속 값을 높이면 까맣게 보인다 → 낮게 두고 번쩍임은 반사로.
			material.roughness = 0.30
			material.metallic = 0.28
			material.metallic_specular = 0.8
			material.rim_enabled = true
			material.rim = 0.3
			material.rim_tint = 0.8
		GLOW:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		GLASS:
			material.roughness = 0.12
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[finish] = material
	return material
