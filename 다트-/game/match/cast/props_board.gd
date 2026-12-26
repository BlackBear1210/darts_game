extends RefCounted
## [카드 물건] 과녁 카드(초록).

const P = preload("res://game/match/cast/prop_parts.gd")
const Clay = preload("res://art/characters/outfit_clay.gd")
const MeshKit = preload("res://art/mesh_kit.gd")
const RoundKit = preload("res://art/pub/round_kit.gd")


## 숫자 섞기: 숫자 타일 두 개가 자리를 바꾼다.
static func number_shuffle(clay: Clay) -> void:
	P.tile(clay, P.at(-0.20, 0.10, 0.04, 0.16), "20", 0.46, 0.50, P.CREAM)
	P.tile(clay, P.at(0.23, -0.12, 0.14, -0.14), "7", 0.42, 0.46, P.GOLD)


## 셔터: 감아 내리는 철문.
static func cover(clay: Clay) -> void:
	var slat := Color("c9cfd2")
	clay.add(MeshKit.rounded_box_mesh(Vector3(0.92, 0.20, 0.26), 0.05, 4), P.at(0, 0.38), P.TEAL, Clay.SHINY)
	for x: float in [-0.42, 0.42]: clay.add(MeshKit.rounded_box_mesh(Vector3(0.08, 0.80, 0.14), 0.025, 3), P.at(x, -0.06), Color("565e68"), Clay.METAL)
	for k in range(7):
		clay.add(MeshKit.rounded_box_mesh(Vector3(0.78, 0.098, 0.085), 0.034, 3), P.at(0, 0.24 - 0.099 * k), slat if k % 2 == 0 else slat.darkened(0.14), Clay.METAL)
	clay.add(MeshKit.rounded_box_mesh(Vector3(0.80, 0.075, 0.12), 0.03, 3), P.at(0, -0.455), P.GOLD, Clay.SHINY)


static func board_spin(clay: Clay) -> void:
	P.board(clay, P.at(0, 0, 0, 0.12, 0.78))
	P.arc_arrow(clay, "spin", Transform3D.IDENTITY, 0.47, -0.55, PI * 0.72, 0.085, P.GOLD)
	P.arc_arrow(clay, "spin2", P.at(0, 0, 0, PI), 0.47, -0.55, PI * 0.72, 0.085, P.GOLD)


## 피자 분리: 다섯 조각으로 벌어진 피자.
static func pizza(clay: Clay) -> void:
	for k in range(5):
		var a: float = PI * 0.5 + TAU * k / 5.0
		var out: Vector2 = Vector2.from_angle(a) * 0.085
		var where: Transform3D = P.at(out.x, out.y, 0.0, a)
		var half: float = TAU / 10.0 - 0.03
		P.plate(clay, "pizza_base", P.sector(0.0, 0.40, -half, half), 0.07, where, Color("d99a4e"))
		P.plate(clay, "pizza_cheese", P.sector(0.0, 0.365, -half * 0.94, half * 0.94), 0.05, where * Transform3D(Basis.IDENTITY, Vector3(0.008, 0, 0.030)), Color("ffcf56"), Clay.SHINY)
		var crust := PackedVector3Array()
		for n in range(7): crust.append(where * Vector3(cos(lerpf(-half, half, n / 6.0)) * 0.395, sin(lerpf(-half, half, n / 6.0)) * 0.395, 0.015))
		clay.tube(crust, [0.052], Color("b86f30"), Clay.MATTE, false, 9)
		for spot: Vector2 in [Vector2(0.17, 0.02), Vector2(0.285, 0.095), Vector2(0.285, -0.085)]:
			clay.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.050, 0.0), Vector2(0.050, 0.018), Vector2(0.040, 0.026), Vector2(0.0, 0.024)]), where * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(spot.x, spot.y, 0.052)), Color("c93a26"), Clay.SHINY, 14)
		for leaf: Vector2 in [Vector2(0.21, -0.055), Vector2(0.225, 0.075)]:
			clay.ball(where * Vector3(leaf.x, leaf.y, 0.062), Vector3(0.024, 0.014, 0.010), Color("3f8f45"), Clay.MATTE, Basis(Vector3.BACK, k + leaf.y * 9.0))


static func vertical_split(clay: Clay) -> void:
	P.board(clay, P.at(0.09, 0.03, 0, -0.06), -PI * 0.5, PI * 0.5)
	P.board(clay, P.at(-0.09, -0.03, 0, -0.06), PI * 0.5, PI * 1.5)


static func horizontal_split(clay: Clay) -> void:
	P.board(clay, P.at(0.03, 0.09, 0, 0.05), 0.0, PI)
	P.board(clay, P.at(-0.03, -0.09, 0, 0.05), PI, TAU)


static func board_move(clay: Clay) -> void:
	P.board(clay, P.at(0, 0, 0, 0, 0.66))
	for k in range(4):
		var way: Vector2 = Vector2.from_angle(TAU * k / 4.0)
		P.arrow(clay, P.at(way.x * 0.345, way.y * 0.345, 0, TAU * k / 4.0 - PI * 0.5), 0.23, 0.10, P.GOLD)


## 점수 랜덤 변경: 슬롯머신.
static func slot_machine(clay: Clay) -> void:
	clay.add(MeshKit.rounded_box_mesh(Vector3(0.66, 0.78, 0.40), 0.09, 4), P.at(0, -0.05), P.RED, Clay.SHINY)
	clay.add(MeshKit.rounded_box_mesh(Vector3(0.74, 0.12, 0.46), 0.045, 4), P.at(0, -0.44), P.GOLD, Clay.SHINY)
	P.plate(clay, "slot_top", P.sector(0.0, 0.30, 0.0, PI), 0.30, P.at(0, 0.31), P.GOLD, Clay.SHINY)
	clay.add(MeshKit.rounded_box_mesh(Vector3(0.56, 0.30, 0.06), 0.028, 3), P.at(0, 0.07, 0.195), P.INK)
	for k in range(3):
		var x: float = -0.175 + 0.175 * k
		clay.add(MeshKit.rounded_box_mesh(Vector3(0.155, 0.245, 0.06), 0.026, 3), P.at(x, 0.07, 0.215), Color("fbf2dc"), Clay.SHINY)
		P.text(clay, ["7", "?", "7"][k], P.at(x, 0.07, 0.25), 0.17, P.RED if k != 1 else P.BLUE, 0.03)
	for k in range(5):
		var bulb: Vector2 = Vector2.from_angle(PI * (0.14 + 0.18 * k)) * 0.225
		clay.ball(Vector3(bulb.x, 0.31 + bulb.y, 0.155), Vector3.ONE * 0.032, Color("fff0b8"), Clay.GLOW)
	clay.add(MeshKit.rounded_box_mesh(Vector3(0.36, 0.10, 0.08), 0.03, 3), P.at(0, -0.25, 0.20), P.INK)
	clay.rod(Vector3(0.33, 0.0, 0), Vector3(0.44, 0.0, 0), 0.035, P.STEEL, Clay.METAL)
	clay.rod(Vector3(0.44, 0.0, 0), Vector3(0.47, 0.30, 0.03), 0.026, P.STEEL, Clay.METAL)
	clay.add(RoundKit.sphere_mesh(0.075, 18), P.at(0.475, 0.35, 0.03), P.RED, Clay.SHINY)


static func score_lock(clay: Clay) -> void:
	P.padlock(clay, P.at(0, 0.05, 0, 0.0, 1.05))


## 봉쇄 구역: 공사장 고깔.
static func cone(clay: Clay) -> void:
	var orange := Color("f0692a")
	clay.add(MeshKit.rounded_box_mesh(Vector3(0.70, 0.085, 0.70), 0.035, 4), P.at(0, -0.44), orange, Clay.SHINY)
	var parts: Array = [[-0.41, -0.20, orange], [-0.20, -0.03, P.CREAM], [-0.03, 0.15, orange], [0.15, 0.28, P.CREAM], [0.28, 0.48, orange]]
	for part: Array in parts:
		var r0: float = lerpf(0.255, 0.045, (float(part[0]) + 0.41) / 0.89)
		var r1: float = lerpf(0.255, 0.045, (float(part[1]) + 0.41) / 0.89)
		var line := PackedVector2Array([Vector2(r0, part[0]), Vector2(r1, part[1])])
		if float(part[1]) > 0.4: line.append_array(PackedVector2Array([Vector2(0.030, 0.50), Vector2(0.0, 0.505)]))
		clay.lathe(line, Transform3D.IDENTITY, part[2], Clay.SHINY, 28)


static func board_zoom(clay: Clay) -> void:
	P.board(clay, P.at(0.13, 0.10, 0, 0.1, 0.80))
	P.board(clay, P.at(-0.31, -0.31, 0.12, 0.1, 0.40))


static func ring_wide(clay: Clay) -> void:
	P.board(clay, P.at(0, 0, 0, 0.1), 0.0, TAU, true)


## 먹물 얼룩: 먹물 병.
static func ink_bottle(clay: Clay) -> void:
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.36), Vector2(0.27, -0.36), Vector2(0.31, -0.32), Vector2(0.31, 0.02), Vector2(0.27, 0.10), Vector2(0.13, 0.17), Vector2(0.12, 0.24), Vector2(0.16, 0.25), Vector2(0.16, 0.30), Vector2(0.0, 0.30)]), Transform3D.IDENTITY, Color("20303c"), Clay.SHINY, 28)
	clay.lathe(PackedVector2Array([Vector2(0.315, -0.26), Vector2(0.322, -0.25), Vector2(0.322, -0.05), Vector2(0.315, -0.04)]), Transform3D.IDENTITY, Color("f1e2bd"), Clay.MATTE, 28)
	clay.lathe(PackedVector2Array([Vector2(0.0, 0.28), Vector2(0.115, 0.28), Vector2(0.13, 0.42), Vector2(0.11, 0.44), Vector2(0.0, 0.44)]), Transform3D.IDENTITY, Color("b98a55"), Clay.MATTE, 18)
	for side: float in [0.0, PI]:
		clay.ball(Basis(Vector3.UP, side) * Vector3(0, -0.16, 0.318), Vector3(0.055, 0.065, 0.014), Color("20303c"), Clay.SHINY, Basis(Vector3.UP, side))
