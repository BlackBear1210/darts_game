extends RefCounted
## [카드 물건 · 공용 조각] 과녁 · 다트 · 숫자 타일 · 화살표처럼 여러 물건이 함께 쓰는 모양.
## 앞면은 +Z(보는 사람 쪽), 크기는 가장 긴 쪽이 1 쯤이다.

const Clay = preload("res://art/characters/outfit_clay.gd")
const RoundKit = preload("res://art/pub/round_kit.gd")
const MeshKit = preload("res://art/mesh_kit.gd")
const FONT := "res://art/fonts/Jua-Regular.ttf"
const CREAM := Color("f4e6c6")
const INK := Color("2b2724")
const RED := Color("d5412f")
const GOLD := Color("eab02e")
const TEAL := Color("2f9a72")
const STEEL := Color("9aa3ad")
const WOOD := Color("9c6a3c")
const BLUE := Color("2f6fb8")


static func at(x: float, y: float, z: float = 0.0, lean: float = 0.0, size: float = 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, lean).scaled(Vector3.ONE * size), Vector3(x, y, z))


## 축이 +Y 인 물레 모양을 앞(+Z)을 보게 눕힌다.
static func face() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)


## 두께의 가운데가 z 0 인 판.
static func plate(clay: Clay, key: String, outline: PackedVector2Array, thick: float, where: Transform3D, color: Color, finish: int = Clay.MATTE) -> void:
	clay.slab(key, outline, thick, where * Transform3D(Basis.IDENTITY, Vector3(0, 0, thick * 0.5)), color, finish)


## 모서리를 둥글린 테두리.
static func soft(outline: PackedVector2Array, radius: float) -> PackedVector2Array:
	var inner: Array[PackedVector2Array] = Geometry2D.offset_polygon(outline, -radius, Geometry2D.JOIN_MITER)
	if inner.is_empty(): return outline
	var out: Array[PackedVector2Array] = Geometry2D.offset_polygon(inner[0], radius, Geometry2D.JOIN_ROUND)
	return out[0] if not out.is_empty() else outline


static func box_outline(w: float, h: float, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for corner: Array in [[1, 1, 0.0], [-1, 1, PI * 0.5], [-1, -1, PI], [1, -1, PI * 1.5]]:
		for n in range(5):
			out.append(Vector2(corner[0] * (w * 0.5 - radius), corner[1] * (h * 0.5 - radius)) + Vector2.from_angle(float(corner[2]) + PI * 0.5 * n / 4.0) * radius)
	return out


static func circle(radius: float, sides: int = 28) -> PackedVector2Array:
	var out := PackedVector2Array()
	for n in range(sides): out.append(Vector2.from_angle(TAU * n / sides) * radius)
	return out


## 부채꼴 띠(r0 = 0 이면 피자 조각 모양).
static func sector(r0: float, r1: float, a0: float, a1: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var steps: int = maxi(3, int((a1 - a0) / 0.16))
	for n in range(steps + 1): out.append(Vector2.from_angle(lerpf(a0, a1, float(n) / steps)) * r1)
	if r0 <= 0.001: out.append(Vector2.ZERO)
	else:
		for n in range(steps + 1): out.append(Vector2.from_angle(lerpf(a1, a0, float(n) / steps)) * r0)
	return out


## 입체 글자(가운데가 where). 숫자 · 기호용.
static func text(clay: Clay, words: String, where: Transform3D, height: float, color: Color, depth: float = 0.05) -> void:
	var face_mesh := TextMesh.new()
	face_mesh.font = load(FONT)
	face_mesh.font_size = 64
	face_mesh.pixel_size = height / 46.0
	face_mesh.depth = depth
	face_mesh.curve_step = 3.0
	face_mesh.text = words
	clay.add(face_mesh, where, color, Clay.MATTE)


## 과녁. from~to = 남길 각도(전체면 0~TAU), wide = 노란 띠를 두껍게.
static func board(clay: Clay, where: Transform3D, from: float = 0.0, to: float = TAU, wide: bool = false) -> void:
	var whole: bool = to - from > TAU - 0.01
	var key: String = "board_%d_%d_%d" % [int(from * 100), int(to * 100), int(wide)]
	plate(clay, key + "_back", circle(0.48, 40) if whole else Geometry2D.offset_polygon(sector(0.0, 0.468, from, to), 0.014, Geometry2D.JOIN_ROUND)[0], 0.12, where, INK)
	var count: int = roundi(10.0 * (to - from) / TAU)
	for k in range(count):
		var a: float = from + (to - from) * k / count
		var b: float = from + (to - from) * (k + 1) / count
		var rings: Array = [[0.105, 0.365, CREAM, Color("2c2a27")], [0.365, 0.415, RED, TEAL]]
		if wide: rings = [[0.105, 0.250, CREAM, Color("2c2a27")], [0.250, 0.425, GOLD, Color("ffce58")]]
		for side: float in [1.0, -1.0]:
			for r in range(rings.size()):
				var ring: Array = rings[r]
				var high: float = 0.05 if wide and r == 1 else 0.012
				var tilt := Transform3D.IDENTITY if side > 0.0 else Transform3D(Basis.from_scale(Vector3(1, 1, -1)), Vector3.ZERO)
				clay.slab("%s_%d_%d" % [key, k, r], sector(ring[0], ring[1], a, b), high, where * tilt * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.060 + high)), ring[2] if k % 2 == 0 else ring[3])
	for side: float in [1.0, -1.0]:
		if whole:
			clay.ball(where * Vector3(0, 0, 0.060 * side), Vector3(0.105, 0.105, 0.016) * where.basis.get_scale().x, TEAL, Clay.MATTE, where.basis.orthonormalized())
			clay.ball(where * Vector3(0, 0, 0.068 * side), Vector3(0.055, 0.055, 0.018) * where.basis.get_scale().x, RED, Clay.MATTE, where.basis.orthonormalized())
		else:
			clay.slab(key + "_bull", sector(0.0, 0.10, from, to), 0.02, where * Transform3D(Basis.IDENTITY if side > 0.0 else Basis.from_scale(Vector3(1, 1, -1)), Vector3(0, 0, 0.078 * side)), RED)


## 다트. 촉이 +Y, 길이 1 쯤. fat = 굵기 배율.
static func dart(clay: Clay, where: Transform3D, fat: float = 1.0, wing: Color = RED, body: Color = CREAM) -> void:
	var f: float = fat
	clay.lathe(PackedVector2Array([Vector2(0.0, 0.18), Vector2(0.045 * f, 0.18), Vector2(0.022 * f, 0.36), Vector2(0.0, 0.52)]), where, STEEL, Clay.METAL, 14)
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.16), Vector2(0.036 * f, -0.15), Vector2(0.060 * f, -0.08), Vector2(0.066 * f, 0.12), Vector2(0.048 * f, 0.20), Vector2(0.0, 0.20)]), where, body, Clay.SHINY, 18)
	for y: float in [-0.04, 0.02, 0.08]:
		clay.lathe(PackedVector2Array([Vector2(0.058 * f, y - 0.012), Vector2(0.071 * f, y - 0.008), Vector2(0.071 * f, y + 0.008), Vector2(0.058 * f, y + 0.012)]), where, INK, Clay.MATTE, 18)
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.44), Vector2(0.022 * f, -0.44), Vector2(0.030 * f, -0.14), Vector2(0.0, -0.14)]), where, INK, Clay.MATTE, 12)
	var fin := PackedVector2Array([Vector2(0.0, -0.18), Vector2(0.15 * f, -0.30), Vector2(0.15 * f, -0.50), Vector2(0.0, -0.42)])
	for k in range(4):
		plate(clay, "dart_fin_%d" % int(f * 100), fin, 0.022 * f, where * Transform3D(Basis(Vector3.UP, TAU * (k + 0.5) / 4.0), Vector3.ZERO), wing if k % 2 == 0 else wing.darkened(0.16), Clay.SHINY)


## 숫자가 적힌 두툼한 타일(앞뒤 같은 글자).
static func tile(clay: Clay, where: Transform3D, words: String, w: float, h: float, color: Color, ink: Color = INK) -> void:
	clay.add(MeshKit.rounded_box_mesh(Vector3(w, h, 0.16), 0.055, 4), where, color, Clay.MATTE)
	text(clay, words, where * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.085)), h * 0.58, ink)
	text(clay, words, where * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.085)), h * 0.58, ink)


## 동그란 판(칩 · 메달).
static func chip(clay: Clay, where: Transform3D, words: String, r: float, color: Color, edge: Color, ink: Color) -> void:
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.055), Vector2(r * 0.93, -0.055), Vector2(r, -0.03), Vector2(r, 0.03), Vector2(r * 0.93, 0.055), Vector2(0.0, 0.055)]), where * face(), edge, Clay.SHINY, 34)
	for side: float in [1.0, -1.0]:
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.050), Vector2(r * 0.74, 0.050), Vector2(r * 0.72, 0.066), Vector2(0.0, 0.066)]), where * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3.ZERO) * face(), color, Clay.SHINY, 32)
		text(clay, words, where * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(0, 0, 0.075 * side)), r * 0.80, ink)


## 휘어진 화살표(각도는 라디안, 반시계). 끝에 화살촉.
static func arc_arrow(clay: Clay, key: String, where: Transform3D, r: float, a0: float, a1: float, wide: float, color: Color) -> void:
	plate(clay, "arc_" + key, sector(r - wide * 0.5, r + wide * 0.5, a0, a1), 0.09, where, color, Clay.SHINY)
	var tip: Vector2 = Vector2.from_angle(a1) * r
	var way: Vector2 = Vector2.from_angle(a1 + PI * 0.5)
	var out: Vector2 = Vector2.from_angle(a1)
	plate(clay, "arct_" + key, PackedVector2Array([tip + out * wide * 1.25, tip + way * wide * 1.9, tip - out * wide * 1.25]), 0.10, where, color, Clay.SHINY)


static func arrow(clay: Clay, where: Transform3D, long: float, wide: float, color: Color) -> void:
	var w: float = wide * 0.5
	var head: float = wide * 1.3
	plate(clay, "arrow_%d_%d" % [int(long * 100), int(wide * 100)], PackedVector2Array([Vector2(-w, 0), Vector2(w, 0), Vector2(w, long - head), Vector2(wide * 1.1, long - head), Vector2(0, long), Vector2(-wide * 1.1, long - head), Vector2(-w, long - head)]), 0.09, where, color, Clay.SHINY)


static func padlock(clay: Clay, where: Transform3D, color: Color = GOLD) -> void:
	var hoop := PackedVector3Array()
	hoop.append(where * Vector3(-0.17, 0.04, 0))
	for n in range(11): hoop.append(where * Vector3(-0.17 * cos(PI * n / 10.0), 0.20 + 0.18 * sin(PI * n / 10.0), 0))
	hoop.append(where * Vector3(0.17, 0.04, 0))
	clay.tube(hoop, [0.055 * where.basis.get_scale().x], STEEL, Clay.METAL, false, 10, Vector2.ONE, Vector3.BACK)
	clay.add(MeshKit.rounded_box_mesh(Vector3(0.62, 0.50, 0.24), 0.08, 4), where * Transform3D(Basis.IDENTITY, Vector3(0, -0.18, 0)), color, Clay.SHINY)
	for side: float in [1.0, -1.0]:
		plate(clay, "keyhole", circle(0.070, 16), 0.03, where * Transform3D(Basis.IDENTITY, Vector3(0, -0.13, 0.122 * side)), INK)
		plate(clay, "keyslot", PackedVector2Array([Vector2(-0.028, 0.0), Vector2(0.028, 0.0), Vector2(0.050, -0.17), Vector2(-0.050, -0.17)]), 0.03, where * Transform3D(Basis.IDENTITY, Vector3(0, -0.15, 0.122 * side)), INK)


static func die(clay: Clay, where: Transform3D, order: Array = [5, 2, 3, 4, 1, 6]) -> void:
	clay.add(MeshKit.rounded_box_mesh(Vector3.ONE * 0.62, 0.11, 5), where, Color("f7eeda"), Clay.SHINY)
	var spots := {1: [[0, 0]], 2: [[-1, 1], [1, -1]], 3: [[-1, 1], [0, 0], [1, -1]], 4: [[-1, 1], [1, 1], [-1, -1], [1, -1]], 5: [[-1, 1], [1, 1], [0, 0], [-1, -1], [1, -1]], 6: [[-1, 1], [1, 1], [-1, 0], [1, 0], [-1, -1], [1, -1]]}
	var sides: Array = [Basis.IDENTITY, Basis(Vector3.UP, PI), Basis(Vector3.UP, PI * 0.5), Basis(Vector3.UP, -PI * 0.5), Basis(Vector3.RIGHT, -PI * 0.5), Basis(Vector3.RIGHT, PI * 0.5)]
	var size: float = where.basis.get_scale().x
	for n in range(6):
		for spot: Array in spots[order[n]]:
			var big: float = 0.095 if int(order[n]) == 1 else 0.062
			clay.ball(where * ((sides[n] as Basis) * Vector3(spot[0] * 0.155, spot[1] * 0.155, 0.302)), Vector3(big, big, 0.022) * size, RED if int(order[n]) == 1 else BLUE, Clay.SHINY, where.basis.orthonormalized() * (sides[n] as Basis))


## 소용돌이 막대사탕(어지러움).
static func lollipop(clay: Clay, candy: Color, swirl: Color) -> void:
	clay.rod(Vector3(0, -0.52, 0), Vector3(0, -0.10, 0), 0.028, CREAM)
	var disc: Transform3D = at(0.0, 0.16)
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.075), Vector2(0.28, -0.075), Vector2(0.345, -0.045), Vector2(0.36, 0.0), Vector2(0.345, 0.045), Vector2(0.28, 0.075), Vector2(0.0, 0.075)]), disc * face(), candy, Clay.SHINY, 36)
	for side: float in [1.0, -1.0]:
		var line := PackedVector3Array()
		for n in range(46):
			var u: float = n / 45.0
			var p: Vector2 = Vector2.from_angle(u * TAU * 2.6) * lerpf(0.015, 0.315, u)
			line.append(disc * Vector3(p.x * side, p.y, side * (0.078 if u < 0.85 else lerpf(0.078, 0.060, (u - 0.85) / 0.15))))
		clay.tube(line, [0.030], swirl, Clay.SHINY, false, 6, Vector2.ONE, Vector3.BACK)


## 옛날식 마이크.
static func mic(clay: Clay) -> void:
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.52), Vector2(0.24, -0.52), Vector2(0.25, -0.46), Vector2(0.10, -0.41), Vector2(0.045, -0.38), Vector2(0.04, -0.14), Vector2(0.0, -0.14)]), Transform3D.IDENTITY, Color("565e68"), Clay.METAL, 24)
	var head := Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.82)), Vector3(0, 0.16, 0))
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.32), Vector2(0.12, -0.31), Vector2(0.20, -0.25), Vector2(0.235, -0.14), Vector2(0.24, 0.10), Vector2(0.20, 0.23), Vector2(0.11, 0.31), Vector2(0.0, 0.33)]), head, Color("b9c0c7"), Clay.METAL, 26)
	for k in range(5):
		var y: float = -0.16 + 0.085 * k
		clay.lathe(PackedVector2Array([Vector2(0.225, y - 0.017), Vector2(0.250, y - 0.013), Vector2(0.250, y + 0.013), Vector2(0.225, y + 0.017)]), head, Color("4a515a"), Clay.MATTE, 26)
	for x: float in [-0.10, 0.0, 0.10]:
		clay.tube(PackedVector3Array([Vector3(x, -0.03, 0.185), Vector3(x, 0.10, 0.215), Vector3(x * 0.95, 0.28, 0.195), Vector3(x * 0.8, 0.40, 0.13)]), [0.020], Color("d5dade"), Clay.METAL, false, 6)
