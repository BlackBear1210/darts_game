extends RefCounted
## [카드 물건] 피지컬 카드(보라).

const P = preload("res://game/match/cast/prop_parts.gd")
const Clay = preload("res://art/characters/outfit_clay.gd")
const MeshKit = preload("res://art/mesh_kit.gd")
const RoundKit = preload("res://art/pub/round_kit.gd")


## 졸림: 베개.
static func pillow(clay: Clay) -> void:
	var cloth := Color("f3ecdf")
	var spot := func(u: float, v: float, side: float) -> Vector3:
		var bow: float = 0.09
		return Vector3(0.50 * u * (1.0 - bow * (1.0 - v * v) * absf(u)), 0.36 * v * (1.0 - bow * (1.0 - u * u) * absf(v)), side * 0.19 * pow(maxf((1.0 - pow(absf(u), 2.6)) * (1.0 - pow(absf(v), 2.6)), 0.0), 0.62))
	for side: float in [1.0, -1.0]:
		var rows: Array = []
		for r in range(13):
			var row := PackedVector3Array()
			for c in range(17): row.append(spot.call(-1.0 + c / 8.0, 1.0 - r / 6.0, side))
			rows.append(row)
		clay.sheet(rows, cloth)
	var edge := PackedVector3Array()
	for n in range(40):
		var k: float = n / 10.0
		var u: float = [-1.0 + 2.0 * fmod(k, 1.0), 1.0, 1.0 - 2.0 * fmod(k, 1.0), -1.0][int(k) % 4]
		var v: float = [1.0, 1.0 - 2.0 * fmod(k, 1.0), -1.0, -1.0 + 2.0 * fmod(k, 1.0)][int(k) % 4]
		edge.append(spot.call(u, v, 1.0))
	clay.tube(edge, [0.022], Color("9b62b8"), Clay.MATTE, true, 6)
	P.text(clay, "z", P.at(-0.15, -0.07, 0.185, 0.10), 0.20, Color("9b62b8"), 0.04)
	P.text(clay, "z", P.at(0.03, 0.00, 0.190, 0.10), 0.26, Color("9b62b8"), 0.04)
	P.text(clay, "Z", P.at(0.21, 0.08, 0.165, 0.10), 0.27, Color("9b62b8"), 0.05)


## 바람: 선풍기.
static func fan(clay: Clay) -> void:
	var mint := Color("5fb7a6")
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.52), Vector2(0.26, -0.52), Vector2(0.27, -0.47), Vector2(0.18, -0.43), Vector2(0.05, -0.41), Vector2(0.04, -0.20), Vector2(0.0, -0.20)]), Transform3D.IDENTITY, mint, Clay.SHINY, 26)
	clay.ball(Vector3(0, 0.12, -0.13), Vector3(0.12, 0.12, 0.14), mint, Clay.SHINY)
	clay.rod(Vector3(0, -0.22, -0.02), Vector3(0, 0.10, -0.13), 0.040, mint, Clay.SHINY)
	for z: float in [-0.055, 0.095]:
		for r: float in ([0.36] if z < 0.0 else [0.36, 0.24, 0.12]):
			var ring := PackedVector3Array()
			var deep: float = z + (0.035 * (1.0 - r / 0.36) if z > 0.0 else 0.0)
			for n in range(30): ring.append(Vector3(cos(TAU * n / 30.0) * r, 0.12 + sin(TAU * n / 30.0) * r, deep))
			clay.tube(ring, [0.022 if r > 0.3 else 0.011], P.STEEL, Clay.METAL, true, 6, Vector2.ONE, Vector3.BACK)
	for k in range(10):
		var a: float = TAU * k / 10.0
		var way := Vector3(cos(a), sin(a), 0)
		clay.tube(PackedVector3Array([Vector3(0, 0.12, 0.125) + way * 0.05, Vector3(0, 0.12, 0.115) + way * 0.20, Vector3(0, 0.12, 0.095) + way * 0.36, Vector3(0, 0.12, -0.055) + way * 0.36]), [0.010], P.STEEL, Clay.METAL, false, 5)
	for k in range(4):
		var blade := P.soft(PackedVector2Array([Vector2(0.03, -0.04), Vector2(0.16, -0.12), Vector2(0.31, -0.07), Vector2(0.31, 0.09), Vector2(0.14, 0.07), Vector2(0.03, 0.04)]), 0.03)
		P.plate(clay, "fan_blade", blade, 0.018, Transform3D(Basis(Vector3.BACK, TAU * k / 4.0 + 0.3) * Basis(Vector3.RIGHT, 0.35), Vector3(0, 0.12, 0.02)), P.GOLD if k % 2 == 0 else P.RED, Clay.SHINY)
	clay.ball(Vector3(0, 0.12, 0.09), Vector3(0.065, 0.065, 0.055), P.CREAM, Clay.SHINY)


## 신발 옆모습을 따라 고리를 이어 붙인다. rows = [x, 바닥 y, 윗면 y, 반폭].
static func _shoe(clay: Clay, rows: Array, color: Color) -> void:
	var out: Array = []
	for row: Array in rows:
		var ring := PackedVector3Array()
		var low: float = row[1]
		var high: float = row[2]
		for n in range(16):
			var a: float = TAU * n / 16.0
			var c: float = cos(a)
			var s: float = sin(a)
			# 아래는 납작하고 위는 둥글다.
			var y: float = lerpf(low, high, 0.5 + 0.5 * signf(c) * pow(absf(c), 0.62))
			ring.append(Vector3(row[0], y, signf(s) * pow(absf(s), 0.70) * float(row[3])))
		out.append(ring)
	clay.rings(out, color, Clay.SHINY)


static func _sneaker(clay: Clay) -> void:
	var sole := PackedVector2Array()
	for p: Array in [[-0.46, 0.10], [-0.30, 0.145], [-0.05, 0.13], [0.18, 0.165], [0.36, 0.155], [0.47, 0.08]]: sole.append(Vector2(p[0], p[1]))
	for p: Array in [[0.47, -0.08], [0.36, -0.155], [0.18, -0.165], [-0.05, -0.13], [-0.30, -0.145], [-0.46, -0.10]]: sole.append(Vector2(p[0], p[1]))
	sole = P.soft(sole, 0.05)
	clay.slab("sneaker_sole", sole, 0.10, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, -0.20, 0)), Color("fbf4e2"))
	clay.slab("sneaker_line", Geometry2D.offset_polygon(sole, 0.006, Geometry2D.JOIN_ROUND)[0], 0.026, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, -0.235, 0)), P.RED)
	_shoe(clay, [[-0.455, -0.19, 0.02, 0.05], [-0.43, -0.20, 0.12, 0.105], [-0.34, -0.20, 0.20, 0.135], [-0.20, -0.20, 0.19, 0.138], [-0.06, -0.20, 0.145, 0.138], [0.08, -0.20, 0.06, 0.142], [0.22, -0.20, 0.0, 0.150], [0.34, -0.20, -0.03, 0.142], [0.42, -0.20, -0.07, 0.10], [0.455, -0.19, -0.13, 0.05]], P.CREAM)
	# 발목 구멍 · 끈 · 옆 무늬 · 코
	clay.ball(Vector3(-0.27, 0.185, 0), Vector3(0.135, 0.035, 0.095), Color("4a2e52"), Clay.MATTE, Basis(Vector3.BACK, -0.06))
	var collar := PackedVector3Array()
	for n in range(18): collar.append(Vector3(-0.27 + cos(TAU * n / 18.0) * 0.145, 0.195 - 0.012 * cos(TAU * n / 18.0), sin(TAU * n / 18.0) * 0.105))
	clay.tube(collar, [0.030], P.RED, Clay.SHINY, true, 7)
	for k in range(4):
		var x: float = -0.055 + 0.062 * k
		var y: float = lerpf(0.155, 0.045, k / 3.0)
		clay.tube(PackedVector3Array([Vector3(x, y - 0.045, 0.095), Vector3(x + 0.008, y + 0.012, 0.0), Vector3(x, y - 0.045, -0.095)]), [0.018], P.RED, Clay.MATTE, false, 6)
	for side: float in [1.0, -1.0]:
		var mark := P.soft(PackedVector2Array([Vector2(-0.30, 0.05), Vector2(-0.16, -0.12), Vector2(0.10, -0.13), Vector2(0.02, -0.06), Vector2(-0.10, -0.04), Vector2(-0.18, 0.07)]), 0.015)
		P.plate(clay, "sneaker_mark", mark, 0.03, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.133 * side)), P.RED, Clay.SHINY)


## 이속 증가: 날개 달린 운동화.
static func wing_shoe(clay: Clay) -> void:
	_sneaker(clay)
	for side: float in [1.0, -1.0]:
		for k in range(3):
			var feather := P.soft(PackedVector2Array([Vector2(0.03, -0.045), Vector2(-0.20, -0.080), Vector2(-0.46 + 0.07 * k, 0.0), Vector2(-0.22, 0.075), Vector2(0.03, 0.055)]), 0.024)
			P.plate(clay, "shoe_wing%d" % k, feather, 0.035, Transform3D(Basis(Vector3.UP, 0.35 * side) * Basis(Vector3.BACK, -0.95 + 0.34 * k), Vector3(-0.20, 0.06 * (2 - k) - 0.03, (0.215 - 0.026 * k) * side)), Color("fffaf0") if k != 1 else Color("ffe3a3"), Clay.SHINY)


## 키 변화: 줄자.
static func tape(clay: Clay) -> void:
	clay.add(MeshKit.rounded_box_mesh(Vector3(0.50, 0.46, 0.24), 0.11, 5), P.at(-0.10, -0.26), P.GOLD, Clay.SHINY)
	for side: float in [1.0, -1.0]:
		P.plate(clay, "tape_disc", P.circle(0.155, 26), 0.03, P.at(-0.10, -0.25, 0.122 * side), P.INK)
		P.plate(clay, "tape_dot", P.circle(0.060, 18), 0.03, P.at(-0.10, -0.25, 0.138 * side), P.RED)
	clay.add(MeshKit.rounded_box_mesh(Vector3(0.12, 0.10, 0.20), 0.03, 3), P.at(0.15, -0.44), P.INK)
	P.plate(clay, "tape_strip", P.box_outline(0.17, 0.92, 0.01), 0.022, P.at(0.225, 0.06, 0.0), Color("ffe27a"))
	for k in range(9):
		var long: float = 0.085 if k % 2 == 0 else 0.05
		for side: float in [1.0, -1.0]:
			P.plate(clay, "tape_tick%d" % (k % 2), P.box_outline(long, 0.014, 0.003), 0.012, P.at(0.225 - 0.085 + long * 0.5, -0.33 + 0.10 * k, 0.014 * side), P.INK)
	P.plate(clay, "tape_hook", P.box_outline(0.21, 0.05, 0.012), 0.075, P.at(0.225, 0.52, 0.0), P.STEEL, Clay.METAL)


## 정전: 어둠 속에 마지막으로 켜져 있는 전구(정전은 카드를 쓰는 순간 바로 어두워지므로 스스로 빛나야 보인다).
static func bulb(clay: Clay) -> void:
	clay.add(RoundKit.sphere_mesh(0.275, 26), Transform3D(Basis.IDENTITY, Vector3(0, -0.165, 0)), Color("ffc24a"), Clay.GLOW)
	clay.lathe(PackedVector2Array([Vector2(0.11, 0.16), Vector2(0.13, 0.09), Vector2(0.21, 0.0)]), Transform3D.IDENTITY, Color("ffb236"), Clay.GLOW, 26)
	for side: float in [1.0, -1.0]: clay.ball(Vector3(0, -0.175, 0.13 * side), Vector3(0.195, 0.195, 0.155), Color("ffe9a8"), Clay.GLOW)
	clay.lathe(PackedVector2Array([Vector2(0.0, 0.12), Vector2(0.125, 0.12), Vector2(0.125, 0.34), Vector2(0.09, 0.40), Vector2(0.0, 0.42)]), Transform3D.IDENTITY, Color("565e68"), Clay.METAL, 22)
	for k in range(3):
		var ring := PackedVector3Array()
		for n in range(18): ring.append(Vector3(cos(TAU * n / 18.0) * 0.128, 0.17 + 0.065 * k + 0.02 * n / 18.0, sin(TAU * n / 18.0) * 0.128))
		clay.tube(ring, [0.022], P.STEEL, Clay.METAL, true, 6)
	for side: float in [1.0, -1.0]:
		var wire := PackedVector3Array()
		for p: Vector2 in [Vector2(-0.105, -0.04), Vector2(-0.085, -0.20), Vector2(-0.04, -0.12), Vector2(0.0, -0.22), Vector2(0.04, -0.12), Vector2(0.085, -0.20), Vector2(0.105, -0.04)]: wire.append(Vector3(p.x, p.y, side * (0.312 - 1.0 * (p.x * p.x + pow(p.y + 0.175, 2.0)))))
		clay.tube(wire, [0.017], Color("e2752a"), Clay.GLOW, false, 6, Vector2.ONE, Vector3.BACK)


## 유체이탈: 유령.
static func ghost(clay: Clay) -> void:
	var white := Color("efe6fb")
	clay.lathe(PackedVector2Array([Vector2(0.33, -0.40), Vector2(0.31, -0.20), Vector2(0.285, 0.05), Vector2(0.27, 0.20), Vector2(0.21, 0.36), Vector2(0.11, 0.45), Vector2(0.0, 0.475)]), Transform3D(Basis.from_scale(Vector3(1, 1, 0.82)), Vector3.ZERO), white, Clay.SHINY, 28)
	for k in range(9):
		var a: float = TAU * k / 9.0 + 0.17
		clay.ball(Vector3(cos(a) * 0.265, -0.40, sin(a) * 0.215), Vector3(0.105, 0.105, 0.085), white, Clay.SHINY, Basis(Vector3.UP, -a))
	for side: float in [1.0, -1.0]:
		clay.tube(PackedVector3Array([Vector3(0.24 * side, 0.03, 0.03), Vector3(0.37 * side, 0.06, 0.09), Vector3(0.44 * side, 0.17, 0.12)]), [0.085, 0.075, 0.060], white, Clay.SHINY, false, 10)
		clay.ball(Vector3(0.095 * side, 0.20, 0.215), Vector3(0.050, 0.075, 0.025), Color("3a2a4a"), Clay.SHINY, Basis(Vector3.UP, 0.3 * side))
		clay.ball(Vector3(0.175 * side, 0.08, 0.205), Vector3(0.045, 0.028, 0.014), Color("f0a3b8"), Clay.MATTE, Basis(Vector3.UP, 0.55 * side))
	clay.ball(Vector3(0, 0.055, 0.232), Vector3(0.050, 0.065, 0.022), Color("3a2a4a"), Clay.SHINY)


## 망원경: 황동 세 마디.
static func spyglass(clay: Clay) -> void:
	var lean := Transform3D(Basis(Vector3.BACK, -0.95) * Basis(Vector3.RIGHT, 0.30), Vector3(0.0, 0.04, 0))
	var brass := Color("dba23a")
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.56), Vector2(0.085, -0.56), Vector2(0.095, -0.53), Vector2(0.095, -0.49), Vector2(0.075, -0.47), Vector2(0.075, -0.24), Vector2(0.0, -0.24)]), lean, brass, Clay.METAL, 22)
	clay.lathe(PackedVector2Array([Vector2(0.095, -0.28), Vector2(0.115, -0.27), Vector2(0.115, -0.22), Vector2(0.102, -0.21), Vector2(0.102, 0.06), Vector2(0.0, 0.06)]), lean, Color("6a4326"), Clay.SHINY, 22)
	clay.lathe(PackedVector2Array([Vector2(0.10, 0.02), Vector2(0.150, 0.03), Vector2(0.155, 0.08), Vector2(0.135, 0.10), Vector2(0.165, 0.40), Vector2(0.200, 0.42), Vector2(0.205, 0.50), Vector2(0.185, 0.52), Vector2(0.165, 0.50), Vector2(0.0, 0.485)]), lean, brass, Clay.METAL, 26)
	clay.lathe(PackedVector2Array([Vector2(0.0, 0.485), Vector2(0.165, 0.490), Vector2(0.11, 0.525), Vector2(0.0, 0.540)]), lean, Color("8fd0ee"), Clay.SHINY, 24)
	clay.rod(Vector3(0.02, -0.02, 0), Vector3(0.0, -0.34, 0), 0.030, brass, Clay.METAL)
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.42), Vector2(0.17, -0.42), Vector2(0.17, -0.38), Vector2(0.05, -0.33), Vector2(0.0, -0.33)]), Transform3D.IDENTITY, brass, Clay.METAL, 22)


## 원샷: 맥주잔.
static func beer(clay: Clay) -> void:
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.44), Vector2(0.25, -0.44), Vector2(0.265, -0.40), Vector2(0.255, -0.34), Vector2(0.0, -0.34)]), Transform3D.IDENTITY, Color("e9e2cf"), Clay.SHINY, 26)
	clay.lathe(PackedVector2Array([Vector2(0.250, -0.35), Vector2(0.255, 0.18), Vector2(0.0, 0.19)]), Transform3D.IDENTITY, Color("f2a72c"), Clay.SHINY, 26)
	for k in range(7):
		var a: float = TAU * k / 7.0 + 0.2
		clay.rod(Vector3(cos(a) * 0.262, -0.30, sin(a) * 0.262), Vector3(cos(a) * 0.266, 0.10, sin(a) * 0.266), 0.020, Color("ffd07a"), Clay.SHINY)
	for k in range(9):
		var a: float = TAU * k / 9.0
		clay.add(RoundKit.sphere_mesh(1.0, 14), Transform3D(Basis.from_scale(Vector3.ONE * (0.105 if k % 2 == 0 else 0.085)), Vector3(cos(a) * 0.19, 0.22 + 0.025 * (k % 2), sin(a) * 0.19)), Color("fff8e8"))
	clay.add(RoundKit.sphere_mesh(0.19, 18), Transform3D(Basis.from_scale(Vector3(1, 0.72, 1)), Vector3(0.0, 0.27, 0)), Color("fffaf0"))
	clay.ball(Vector3(-0.21, 0.09, 0.15), Vector3(0.045, 0.09, 0.04), Color("fff8e8"))
	clay.tube(PackedVector3Array([Vector3(0.25, 0.10, 0), Vector3(0.38, 0.10, 0), Vector3(0.44, 0.02, 0), Vector3(0.44, -0.16, 0), Vector3(0.38, -0.25, 0), Vector3(0.25, -0.25, 0)]), [0.045], Color("e9e2cf"), Clay.SHINY, false, 10, Vector2.ONE, Vector3.BACK)


## 민감도 500%: 마우스 화살표.
static func cursor(clay: Clay) -> void:
	var shape := PackedVector2Array([Vector2(-0.30, 0.50), Vector2(-0.30, -0.30), Vector2(-0.11, -0.14), Vector2(0.02, -0.46), Vector2(0.17, -0.40), Vector2(0.04, -0.09), Vector2(0.28, -0.07)])
	P.plate(clay, "cursor_rim", Geometry2D.offset_polygon(shape, 0.045, Geometry2D.JOIN_ROUND)[0], 0.16, Transform3D.IDENTITY, P.INK)
	P.plate(clay, "cursor", shape, 0.22, Transform3D.IDENTITY, Color("fbf4e2"), Clay.SHINY)


## 강제 발사 타이머: 다이너마이트 묶음.
static func dynamite(clay: Clay) -> void:
	for k in range(3):
		var x: float = -0.15 + 0.15 * k
		var z: float = 0.06 if k == 1 else -0.03
		clay.lathe(PackedVector2Array([Vector2(0.0, -0.40), Vector2(0.075, -0.40), Vector2(0.088, -0.385), Vector2(0.088, 0.195), Vector2(0.075, 0.21), Vector2(0.0, 0.21)]), P.at(x, 0.0, z), P.RED, Clay.SHINY, 18)
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.205), Vector2(0.06, 0.205), Vector2(0.055, 0.225), Vector2(0.0, 0.225)]), P.at(x, 0.0, z), P.CREAM, Clay.MATTE, 14)
	for y: float in [-0.24, 0.06]:
		var strap := PackedVector3Array()
		for n in range(24):
			var a: float = TAU * n / 24.0
			strap.append(Vector3(signf(cos(a)) * pow(absf(cos(a)), 0.55) * 0.248, y, signf(sin(a)) * pow(absf(sin(a)), 0.8) * 0.150 + 0.01))
		clay.tube(strap, [0.030], P.INK, Clay.MATTE, true, 6)
	clay.tube(PackedVector3Array([Vector3(0, 0.22, 0.06), Vector3(0.02, 0.31, 0.06), Vector3(0.09, 0.35, 0.05), Vector3(0.12, 0.42, 0.04)]), [0.018], P.CREAM)
	for k in range(8):
		var way: Vector2 = Vector2.from_angle(TAU * k / 8.0)
		clay.rod(Vector3(0.12, 0.45, 0.04), Vector3(0.12 + way.x * (0.115 if k % 2 == 0 else 0.07), 0.45 + way.y * (0.115 if k % 2 == 0 else 0.07), 0.04), 0.024, Color("ffb52e"), Clay.GLOW, 0.004)
	clay.ball(Vector3(0.12, 0.45, 0.055), Vector3.ONE * 0.044, Color("fff2b0"), Clay.GLOW)


## 전단지 도배: 펼쳐 든 전단지 석 장.
static func flyers(clay: Clay) -> void:
	var page := P.box_outline(0.50, 0.66, 0.015)
	var green: Transform3D = P.at(-0.23, 0.05, -0.05, 0.34)
	var white: Transform3D = P.at(0.23, 0.05, -0.02, -0.30)
	var gold: Transform3D = P.at(0.0, -0.05, 0.05, 0.04)
	P.plate(clay, "flyer", page, 0.022, green, Color("2f7a62"))
	P.plate(clay, "flyer", page, 0.022, white, Color("fbf4e2"))
	P.plate(clay, "flyer", page, 0.022, gold, Color("ffc53d"))
	for k in range(4): P.plate(clay, "flyer_line%d" % (k % 2), P.box_outline(0.30 if k % 2 == 0 else 0.20, 0.028, 0.008), 0.012, green * P.at(-0.02, 0.20 - 0.10 * k, 0.014), P.CREAM)
	P.plate(clay, "flyer_aim", P.circle(0.13, 24), 0.012, white * P.at(0.03, 0.06, 0.014), P.RED)
	P.plate(clay, "flyer_aim2", P.circle(0.075, 20), 0.014, white * P.at(0.03, 0.06, 0.018), P.CREAM)
	P.text(clay, "1+1", gold * P.at(0, 0.18, 0.018), 0.21, P.RED, 0.03)
	P.plate(clay, "flyer_mug", P.box_outline(0.18, 0.22, 0.02), 0.03, gold * P.at(-0.02, -0.12, 0.02), Color("e58a1f"))
	P.plate(clay, "flyer_foam", P.box_outline(0.22, 0.075, 0.035), 0.04, gold * P.at(-0.02, -0.01, 0.024), Color("fffaf0"))
	clay.tube(PackedVector3Array([gold * Vector3(0.07, -0.07, 0.02), gold * Vector3(0.14, -0.07, 0.02), gold * Vector3(0.14, -0.18, 0.02), gold * Vector3(0.07, -0.18, 0.02)]), [0.014], Color("e58a1f"))


## 지뢰 심기: 납작한 지뢰.
static func mine(clay: Clay) -> void:
	var green := Color("7f8f3a")
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.14), Vector2(0.40, -0.14), Vector2(0.47, -0.08), Vector2(0.47, -0.02), Vector2(0.40, 0.05), Vector2(0.26, 0.09), Vector2(0.0, 0.10)]), Transform3D.IDENTITY, green, Clay.SHINY, 12)
	for k in range(6):
		var a: float = TAU * k / 6.0
		clay.ball(Vector3(cos(a) * 0.33, 0.075, sin(a) * 0.33), Vector3(0.040, 0.030, 0.040), green.darkened(0.35), Clay.SHINY)
	clay.lathe(PackedVector2Array([Vector2(0.0, 0.08), Vector2(0.19, 0.08), Vector2(0.18, 0.13), Vector2(0.0, 0.13)]), Transform3D.IDENTITY, green.darkened(0.45), Clay.SHINY, 20)
	clay.lathe(PackedVector2Array([Vector2(0.0, 0.12), Vector2(0.125, 0.12), Vector2(0.125, 0.17), Vector2(0.085, 0.215), Vector2(0.0, 0.225)]), Transform3D.IDENTITY, P.RED, Clay.SHINY, 20)


## 이동 속도 감소: 쇠공과 사슬, 끝에 발목 고리.
static func iron_ball(clay: Clay) -> void:
	var iron := Color("454c55")
	clay.add(RoundKit.sphere_mesh(0.33, 26), Transform3D(Basis.IDENTITY, Vector3(-0.13, -0.16, 0)), iron, Clay.METAL)
	clay.lathe(PackedVector2Array([Vector2(0.0, 0.31), Vector2(0.095, 0.30), Vector2(0.095, 0.36), Vector2(0.07, 0.385), Vector2(0.0, 0.385)]), Transform3D(Basis(Vector3.BACK, -0.45), Vector3(-0.13, -0.16, 0)), Color("6a737e"), Clay.METAL, 16)
	var path: Array[Vector3] = [Vector3(0.045, 0.225, 0), Vector3(0.105, 0.325, 0), Vector3(0.200, 0.390, 0), Vector3(0.300, 0.360, 0), Vector3(0.360, 0.265, 0)]
	for k in range(path.size()):
		var way: Vector3 = (path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]).normalized()
		var side: Vector3 = Vector3.BACK if k % 2 == 1 else way.cross(Vector3.BACK).normalized()
		var loop := PackedVector3Array()
		for n in range(14): loop.append(path[k] + way * cos(TAU * n / 14.0) * 0.082 + side * sin(TAU * n / 14.0) * 0.050)
		clay.tube(loop, [0.021], Color("b3bcc6"), Clay.METAL, true, 7, Vector2.ONE, way.cross(side).normalized())
	var cuff := PackedVector3Array()
	for n in range(26): cuff.append(Vector3(0.365 + cos(TAU * n / 26.0) * 0.135, 0.075 + sin(TAU * n / 26.0) * 0.135, 0))
	clay.tube(cuff, [0.036], Color("8b949f"), Clay.METAL, true, 9, Vector2(1.0, 1.9), Vector3.BACK)


## 반전: 컴퓨터 마우스. 두 단추와 바퀴, 구불거리는 줄.
static func mouse(clay: Clay) -> void:
	var body := Color("f1e6cf")
	clay.add(RoundKit.sphere_mesh(1.0, 28), Transform3D(Basis.from_scale(Vector3(0.265, 0.385, 0.175)), Vector3(0, -0.10, 0)), body, Clay.SHINY)
	var line := PackedVector3Array()
	for n in range(9):
		var y: float = lerpf(0.05, 0.36, n / 8.0)
		line.append(Vector3(0, y - 0.10, 0.175 * sqrt(maxf(1.0 - pow(y / 0.385, 2.0), 0.0)) + 0.002))
	clay.tube(line, [0.012], Color("3a3330"), Clay.MATTE, false, 6, Vector2.ONE, Vector3.RIGHT)
	var cross := PackedVector3Array()
	for n in range(13):
		var x: float = lerpf(-0.262, 0.262, n / 12.0)
		cross.append(Vector3(x, -0.05 - 0.05 * (1.0 - pow(x / 0.262, 2.0)) * 0.6, 0.175 * sqrt(maxf(1.0 - pow(x / 0.265, 2.0) - 0.004, 0.0)) + 0.002))
	clay.tube(cross, [0.012], Color("3a3330"), Clay.MATTE, false, 6)
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.035), Vector2(0.055, -0.035), Vector2(0.075, -0.020), Vector2(0.075, 0.020), Vector2(0.055, 0.035), Vector2(0.0, 0.035)]), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.085, 0.130)), Color("d8452f"), Clay.SHINY, 18)
	var cable := PackedVector3Array()
	for n in range(16): cable.append(Vector3(0.075 * sin(n * 0.62) * minf(n / 4.0, 1.0), 0.27 + 0.022 * n, 0.01))
	clay.tube(cable, [0.021], Color("3a3330"), Clay.MATTE, false, 8, Vector2.ONE, Vector3.BACK)


## 커피 잔.
static func coffee(clay: Clay) -> void:
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.26), Vector2(0.18, -0.26), Vector2(0.27, -0.10), Vector2(0.30, 0.18), Vector2(0.27, 0.20), Vector2(0.24, 0.14), Vector2(0.0, 0.13)]), Transform3D.IDENTITY, Color("cf4a33"), Clay.SHINY, 26)
	clay.lathe(PackedVector2Array([Vector2(0.0, 0.135), Vector2(0.245, 0.140), Vector2(0.0, 0.150)]), Transform3D.IDENTITY, Color("5a341f"), Clay.SHINY, 26)
	var loop := PackedVector3Array()
	for n in range(9): loop.append(Vector3(0.27 + 0.13 * sin(PI * n / 8.0), lerpf(0.12, -0.12, n / 8.0), 0.0))
	clay.tube(loop, [0.032], Color("cf4a33"), Clay.SHINY)
