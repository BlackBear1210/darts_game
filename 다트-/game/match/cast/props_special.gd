extends RefCounted
## [카드 물건] 특수 카드(빨강).

const P = preload("res://game/match/cast/prop_parts.gd")
const Clay = preload("res://art/characters/outfit_clay.gd")
const MeshKit = preload("res://art/mesh_kit.gd")
const RoundKit = preload("res://art/pub/round_kit.gd")


## 재도전: 다트 세 발을 감는 되돌리기 화살표.
static func retry(clay: Clay) -> void:
	P.arc_arrow(clay, "retry", Transform3D.IDENTITY, 0.42, -PI * 0.28, PI * 1.32, 0.10, P.CREAM)
	for k in range(3): P.dart(clay, P.at((k - 1) * 0.14, 0.01, 0.03, -0.14 * (k - 1), 0.52), 1.9)


## 몸으로 받기 보상: +30 메달.
static func medal(clay: Clay) -> void:
	for side: float in [1.0, -1.0]:
		P.plate(clay, "medal_ribbon%d" % int(side), PackedVector2Array([Vector2(0.02 * side, -0.02), Vector2(0.13 * side, 0.02), Vector2(0.27 * side, 0.50), Vector2(0.09 * side, 0.50)]), 0.05, P.at(0, 0, -0.02 * side), P.RED if side > 0.0 else P.BLUE)
	P.chip(clay, P.at(0, -0.18, 0.04), "+30", 0.335, P.GOLD, Color("ffd769"), Color("7a4a10"))


## 전체 어지러움: 빨간 소용돌이 사탕을 모두에게.
static func red_lollipop(clay: Clay) -> void:
	P.lollipop(clay, P.RED, Color("fff3d6"))


static func purple_lollipop(clay: Clay) -> void:
	P.lollipop(clay, Color("9b4fc0"), Color("fff3d6"))


## 점프: 용수철.
static func spring(clay: Clay) -> void:
	var coil := PackedVector3Array()
	for n in range(76):
		var a: float = TAU * 5.0 * n / 75.0
		coil.append(Vector3(cos(a) * 0.215, -0.36 + 0.66 * n / 75.0, sin(a) * 0.215))
	clay.tube(coil, [0.040], P.STEEL.lightened(0.15), Clay.METAL, false, 8)
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.45), Vector2(0.30, -0.45), Vector2(0.31, -0.41), Vector2(0.28, -0.36), Vector2(0.0, -0.36)]), Transform3D.IDENTITY, P.INK, Clay.SHINY, 26)
	clay.lathe(PackedVector2Array([Vector2(0.0, 0.29), Vector2(0.29, 0.29), Vector2(0.33, 0.33), Vector2(0.33, 0.39), Vector2(0.27, 0.44), Vector2(0.0, 0.45)]), Transform3D.IDENTITY, P.RED, Clay.SHINY, 28)


## 목소리 변조: 확성기.
static func megaphone(clay: Clay) -> void:
	var lean := Transform3D(Basis(Vector3.BACK, -PI * 0.5 + 0.30) * Basis(Vector3.RIGHT, 0.42), Vector3(-0.02, 0.05, 0))
	clay.lathe(PackedVector2Array([Vector2(0.10, -0.22), Vector2(0.13, 0.0), Vector2(0.20, 0.22), Vector2(0.32, 0.40)]), lean, P.CREAM, Clay.SHINY, 30)
	clay.lathe(PackedVector2Array([Vector2(0.30, 0.38), Vector2(0.345, 0.40), Vector2(0.350, 0.44), Vector2(0.315, 0.46), Vector2(0.27, 0.40), Vector2(0.10, 0.10), Vector2(0.0, 0.06)]), lean, P.RED, Clay.SHINY, 30)
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.44), Vector2(0.115, -0.44), Vector2(0.125, -0.41), Vector2(0.125, -0.21), Vector2(0.0, -0.20)]), lean, P.RED, Clay.SHINY, 24)
	clay.ball(lean * Vector3(0, 0.17, 0), Vector3.ONE * 0.075, P.GOLD, Clay.SHINY)
	# 손잡이
	var under: Vector3 = lean * Vector3(0, -0.32, 0)
	clay.tube(PackedVector3Array([under + Vector3(0, -0.06, 0), under + Vector3(0.03, -0.20, 0), under + Vector3(0.05, -0.34, 0)]), [0.055, 0.052, 0.048], P.INK, Clay.SHINY, false, 10, Vector2.ONE, Vector3.BACK)


## 강제 음소거: 테이프로 막은 마이크.
static func taped_mic(clay: Clay) -> void:
	P.mic(clay)
	for lean: float in [0.75, -0.75]:
		P.plate(clay, "mute_tape", P.box_outline(0.66, 0.135, 0.012), 0.035, P.at(0, 0.17, 0.245 + 0.018 * signf(lean), lean), P.GOLD if lean > 0.0 else P.GOLD.darkened(0.10), Clay.SHINY)


## 왕머리: 선글라스 낀 큰 머리 인형(카드 그림의 그 사람).
static func bobblehead(clay: Clay) -> void:
	var skin := Color("e79a5b")
	clay.add(RoundKit.sphere_mesh(1.0, 26), Transform3D(Basis.from_scale(Vector3(0.335, 0.36, 0.31)), Vector3(0, 0.06, 0)), skin, Clay.MATTE)
	clay.ball(Vector3(0, -0.17, 0.06), Vector3(0.22, 0.13, 0.21), skin)
	clay.add(RoundKit.sphere_mesh(1.0, 16), Transform3D(Basis(Vector3.RIGHT, -0.25).scaled(Vector3.ONE) * Basis.from_scale(Vector3(0.070, 0.105, 0.11)), Vector3(0, 0.02, 0.32)), skin.darkened(0.06), Clay.MATTE)
	for side: float in [1.0, -1.0]:
		clay.ball(Vector3(0.335 * side, 0.04, -0.01), Vector3(0.045, 0.085, 0.065), skin.darkened(0.05))
		clay.add(RoundKit.sphere_mesh(1.0, 16), Transform3D(Basis(Vector3.UP, 0.32 * side) * Basis.from_scale(Vector3(0.125, 0.095, 0.035)), Vector3(0.135 * side, 0.115, 0.285)), Color("1f1c1b"), Clay.SHINY)
		clay.ball(Vector3(0.10 * side - 0.02, 0.145, 0.325), Vector3(0.026, 0.014, 0.008), Color("fffdf5"), Clay.GLOW, Basis(Vector3.BACK, 0.5))
		clay.rod(Vector3(0.24 * side, 0.125, 0.22), Vector3(0.335 * side, 0.09, 0.0), 0.014, Color("1f1c1b"))
		clay.ball(Vector3(0.30 * side, 0.02, 0.06), Vector3(0.05, 0.14, 0.10), Color("6a3b22"))
	clay.rod(Vector3(-0.05, 0.125, 0.315), Vector3(0.05, 0.125, 0.315), 0.016, Color("1f1c1b"))
	clay.tube(PackedVector3Array([Vector3(-0.09, -0.145, 0.265), Vector3(0.0, -0.155, 0.285), Vector3(0.10, -0.125, 0.262)]), [0.014], Color("7a3420"))
	clay.lathe(PackedVector2Array([Vector2(0.0, 0.24), Vector2(0.43, 0.23), Vector2(0.455, 0.255), Vector2(0.43, 0.275), Vector2(0.31, 0.27), Vector2(0.30, 0.44), Vector2(0.25, 0.52), Vector2(0.14, 0.555), Vector2(0.0, 0.56)]), Transform3D(Basis(Vector3.RIGHT, -0.10) * Basis.from_scale(Vector3(1, 1, 0.94)), Vector3(0, 0.02, 0.02)), Color("2a2626"), Clay.MATTE, 30)
	clay.lathe(PackedVector2Array([Vector2(0.318, 0.275), Vector2(0.326, 0.285), Vector2(0.322, 0.345), Vector2(0.312, 0.35)]), Transform3D(Basis(Vector3.RIGHT, -0.10) * Basis.from_scale(Vector3(1, 1, 0.94)), Vector3(0, 0.02, 0.02)), P.RED, Clay.MATTE, 30)
	# 작은 몸
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.54), Vector2(0.15, -0.54), Vector2(0.16, -0.42), Vector2(0.10, -0.29), Vector2(0.0, -0.26)]), Transform3D.IDENTITY, Color("2a2626"), Clay.MATTE, 18)
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.60), Vector2(0.20, -0.60), Vector2(0.20, -0.55), Vector2(0.0, -0.54)]), Transform3D.IDENTITY, P.GOLD, Clay.SHINY, 22)


## 시간 줄이기: 따르릉 시계.
static func clock(clay: Clay) -> void:
	var red := Color("d8452f")
	var face := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.12), Vector2(0.30, -0.12), Vector2(0.345, -0.08), Vector2(0.345, 0.08), Vector2(0.32, 0.11), Vector2(0.28, 0.10), Vector2(0.0, 0.10)]), face, red, Clay.SHINY, 32)
	clay.lathe(PackedVector2Array([Vector2(0.0, 0.102), Vector2(0.275, 0.102), Vector2(0.275, 0.108), Vector2(0.0, 0.112)]), face, Color("fbf2dc"), Clay.MATTE, 32)
	for k in range(12):
		var p: Vector2 = Vector2.from_angle(TAU * k / 12.0) * 0.225
		clay.ball(Vector3(p.x, p.y, 0.114), Vector3.ONE * (0.022 if k % 3 == 0 else 0.013), Color("3a2a22"))
	clay.rod(Vector3(0, 0, 0.125), Vector3(0.0, 0.17, 0.125), 0.017, Color("3a2a22"))
	clay.rod(Vector3(0, 0, 0.125), Vector3(0.12, 0.05, 0.125), 0.020, Color("3a2a22"))
	for side: float in [1.0, -1.0]:
		var lean := Basis(Vector3.BACK, -0.55 * side)
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.40), Vector2(0.14, 0.40), Vector2(0.13, 0.46), Vector2(0.08, 0.51), Vector2(0.0, 0.525)]), Transform3D(lean, Vector3.ZERO), Color("e7b23a"), Clay.METAL, 18)
		clay.rod(lean * Vector3(0, 0.33, 0), lean * Vector3(0, 0.41, 0), 0.02, Color("7d858f"), Clay.METAL)
		clay.rod(Basis(Vector3.BACK, 0.6 * side) * Vector3(0, -0.32, 0), Basis(Vector3.BACK, 0.6 * side) * Vector3(0, -0.46, 0), 0.03, Color("e7b23a"), Clay.METAL)
	clay.rod(Vector3(0, 0.34, 0), Vector3(0, 0.47, 0), 0.018, Color("7d858f"), Clay.METAL)
	clay.ball(Vector3(0, 0.49, 0), Vector3(0.05, 0.04, 0.04), Color("7d858f"), Clay.METAL)
