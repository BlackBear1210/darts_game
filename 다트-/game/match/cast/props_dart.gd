extends RefCounted
## [카드 물건] 다트 카드(노랑)와 연산 카드(파랑).

const P = preload("res://game/match/cast/prop_parts.gd")
const Clay = preload("res://art/characters/outfit_clay.gd")
const MeshKit = preload("res://art/mesh_kit.gd")
const RoundKit = preload("res://art/pub/round_kit.gd")


## 투척 힘 증가: 로켓을 단 다트.
static func rocket_dart(clay: Clay) -> void:
	var lean: Transform3D = P.at(0, 0.04, 0, -0.6)
	P.dart(clay, lean * P.at(0, 0.08, 0, 0, 0.95), 1.45)
	for x: float in [-0.15, 0.15]:
		var side: Transform3D = lean * P.at(x, -0.02)
		clay.lathe(PackedVector2Array([Vector2(0.0, -0.22), Vector2(0.060, -0.22), Vector2(0.075, -0.16), Vector2(0.075, 0.10), Vector2(0.045, 0.20), Vector2(0.0, 0.25)]), side, P.BLUE, Clay.SHINY, 16)
		clay.lathe(PackedVector2Array([Vector2(0.0, -0.29), Vector2(0.065, -0.29), Vector2(0.040, -0.21), Vector2(0.0, -0.21)]), side, P.STEEL, Clay.METAL, 14)
		clay.lathe(PackedVector2Array([Vector2(0.0, -0.56), Vector2(0.050, -0.38), Vector2(0.058, -0.32), Vector2(0.0, -0.28)]), side, Color("ff8a2a"), Clay.GLOW, 12)
		clay.lathe(PackedVector2Array([Vector2(0.0, -0.46), Vector2(0.028, -0.36), Vector2(0.034, -0.31), Vector2(0.0, -0.275)]), side * P.at(0, 0, 0.034), Color("ffe08a"), Clay.GLOW, 10)


## 특수 다트: 세 발을 한꺼번에.
static func triple_dart(clay: Clay) -> void:
	for k in range(3):
		P.dart(clay, P.at((k - 1) * 0.17, 0.02 - 0.05 * absi(k - 1), 0.05 * (k % 2), -0.30 * (k - 1), 0.92), 1.25, [P.RED, P.GOLD, P.BLUE][k])


static func giant_dart(clay: Clay) -> void:
	P.dart(clay, P.at(0, 0, 0, -0.75, 1.08), 2.5)


## 좌표 고정: 조준 고리에 꽂힌 다트와 자물쇠.
static func locked_aim(clay: Clay) -> void:
	var hoop := PackedVector3Array()
	for n in range(40): hoop.append(Vector3(cos(TAU * n / 40.0) * 0.38, sin(TAU * n / 40.0) * 0.38, 0))
	clay.tube(hoop, [0.040], P.CREAM, Clay.SHINY, true, 8, Vector2.ONE, Vector3.BACK)
	for k in range(4):
		var way: Vector2 = Vector2.from_angle(TAU * k / 4.0)
		clay.rod(Vector3(way.x, way.y, 0) * 0.26, Vector3(way.x, way.y, 0) * 0.49, 0.030, P.INK)
	P.dart(clay, P.at(-0.02, 0.02, 0.07, -0.85, 0.72), 1.7)
	P.padlock(clay, P.at(0.27, -0.27, 0.16, 0.0, 0.50))


## 관통 다트: 판자 두 장을 뚫은 다트.
static func pierce(clay: Clay) -> void:
	var turn := Transform3D(Basis(Vector3.UP, -0.55) * Basis(Vector3.BACK, 0.10), Vector3.ZERO)
	P.dart(clay, turn * Transform3D(Basis(Vector3.BACK, -PI * 0.5).scaled(Vector3.ONE * 1.08), Vector3(0.04, 0, 0)), 1.7)
	for x: float in [-0.02, 0.24]:
		clay.add(MeshKit.rounded_box_mesh(Vector3(0.075, 0.62, 0.44), 0.025, 3), turn * P.at(x, 0.0), P.WOOD if x < 0.1 else P.WOOD.lightened(0.12))
		for k in range(5):
			var a: float = TAU * k / 5.0 + x
			clay.rod(turn * Vector3(x + 0.03, cos(a) * 0.07, sin(a) * 0.07), turn * Vector3(x + 0.09, cos(a) * 0.15, sin(a) * 0.15), 0.030, Color("e0b27c"), Clay.MATTE, 0.006)


# ─────────────── 연산 ───────────────

static func two_dice(clay: Clay) -> void:
	P.die(clay, P.at(-0.23, -0.06, 0, 0.22, 0.70), [3, 2, 5, 4, 1, 6])
	P.die(clay, P.at(0.25, 0.08, 0.10, -0.24, 0.70), [4, 2, 3, 5, 1, 6])


static func plus_minus(clay: Clay) -> void:
	P.tile(clay, P.at(-0.24, -0.06, 0.0, 0.12), "-5", 0.44, 0.46, P.CREAM, P.RED)
	P.tile(clay, P.at(0.24, 0.06, 0.10, -0.10), "+5", 0.44, 0.46, P.CREAM, P.BLUE)


## 구역 지목: 응원석의 손가락 장갑.
static func foam_finger(clay: Clay) -> void:
	var hand := PackedVector2Array([Vector2(-0.17, -0.50), Vector2(0.17, -0.50), Vector2(0.20, -0.26), Vector2(0.27, -0.10), Vector2(0.27, 0.12), Vector2(0.20, 0.18), Vector2(0.06, 0.18), Vector2(0.05, 0.42), Vector2(-0.03, 0.52), Vector2(-0.12, 0.44), Vector2(-0.13, 0.12), Vector2(-0.19, 0.04), Vector2(-0.31, 0.10), Vector2(-0.36, 0.0), Vector2(-0.22, -0.20)])
	hand = P.soft(hand, 0.035)
	P.plate(clay, "foam_rim", Geometry2D.offset_polygon(hand, 0.030, Geometry2D.JOIN_ROUND)[0], 0.15, Transform3D.IDENTITY, P.CREAM)
	P.plate(clay, "foam_hand", hand, 0.21, Transform3D.IDENTITY, P.BLUE, Clay.SHINY)
	for side: float in [1.0, -1.0]:
		for ring: Array in [[0.135, 0.115, P.CREAM], [0.095, 0.125, P.RED], [0.050, 0.135, P.CREAM]]:
			P.plate(clay, "foam_aim%d" % int(float(ring[0]) * 1000), P.circle(ring[0], 24), 0.02, P.at(0.03, -0.12, float(ring[1]) * side), ring[2])


## 더블 오어 낫싱: ×2 칩과 0 칩.
static func two_chips(clay: Clay) -> void:
	P.chip(clay, P.at(-0.20, 0.10, 0.0, 0.10), "×2", 0.31, P.GOLD, Color("f7eeda"), P.INK)
	P.chip(clay, P.at(0.22, -0.13, 0.13, -0.10), "0", 0.29, Color("b8372a"), Color("f7eeda"), P.CREAM)


## 가로채기: 돈주머니.
static func sack(clay: Clay) -> void:
	var cloth := Color("b88a56")
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.46), Vector2(0.24, -0.45), Vector2(0.36, -0.34), Vector2(0.38, -0.18), Vector2(0.30, 0.02), Vector2(0.15, 0.16), Vector2(0.105, 0.21), Vector2(0.12, 0.26), Vector2(0.21, 0.38), Vector2(0.17, 0.39), Vector2(0.0, 0.33)]), Transform3D.IDENTITY, cloth, Clay.MATTE, 22)
	var rope := PackedVector3Array()
	for n in range(18): rope.append(Vector3(cos(TAU * n / 18.0) * 0.115, 0.21, sin(TAU * n / 18.0) * 0.115))
	clay.tube(rope, [0.030], P.RED, Clay.MATTE, true, 7)
	clay.tube(PackedVector3Array([Vector3(0.03, 0.21, 0.13), Vector3(0.12, 0.12, 0.23), Vector3(0.17, 0.0, 0.30)]), [0.022], P.RED)
	clay.tube(PackedVector3Array([Vector3(-0.01, 0.21, 0.13), Vector3(-0.09, 0.14, 0.22), Vector3(-0.14, 0.05, 0.27)]), [0.022], P.RED)
	clay.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.16, 0.0), Vector2(0.17, 0.02), Vector2(0.15, 0.045), Vector2(0.0, 0.045)]), Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.02), Vector3(0, -0.20, 0.355)), P.GOLD, Clay.METAL, 26)
	P.text(clay, "+", P.at(0, -0.20, 0.42), 0.24, Color("9a6a12"), 0.03)


## 랜덤 연산: 주사위.
static func die(clay: Clay) -> void:
	P.die(clay, Transform3D.IDENTITY)


## 반띵: 둘로 쪼개진 동전.
static func half_coin(clay: Clay) -> void:
	var gold := Color("eab02e")
	var outline := PackedVector2Array()
	for n in range(19): outline.append(Vector2.from_angle(lerpf(-PI * 0.5, PI * 0.5, n / 18.0)) * 0.40)
	for n in range(1, 8): outline.append(Vector2(0.055 * (1.0 if n % 2 == 1 else -1.0) + 0.02, lerpf(0.40, -0.40, n / 8.0)))
	for turn: float in [0.0, PI]:
		var at := Transform3D(Basis(Vector3.BACK, turn), Vector3(0.075 if turn == 0.0 else -0.075, 0.03 if turn == 0.0 else -0.03, 0.05))
		clay.slab("half_coin", outline, 0.10, at, gold, Clay.METAL)
	for turn: float in [0.0, PI]:
		var rim := PackedVector3Array()
		for n in range(13):
			var p: Vector2 = Vector2.from_angle(lerpf(-1.35, 1.35, n / 12.0) + turn) * 0.355
			rim.append(Vector3(p.x + (0.075 if turn == 0.0 else -0.075), p.y, 0.055))
		clay.tube(rim, [0.022], Color("ffd769"), Clay.METAL, false, 7)


## 고무 다트: 뚫어뻥 다트.
static func plunger_dart(clay: Clay) -> void:
	var rubber := Color("e8512f")
	clay.lathe(PackedVector2Array([Vector2(0.0, 0.52), Vector2(0.20, 0.55), Vector2(0.215, 0.53), Vector2(0.15, 0.44), Vector2(0.06, 0.38), Vector2(0.045, 0.30), Vector2(0.0, 0.30)]), Transform3D.IDENTITY, rubber, Clay.SHINY, 22)
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.40), Vector2(0.05, -0.38), Vector2(0.075, -0.05), Vector2(0.085, 0.16), Vector2(0.05, 0.32), Vector2(0.0, 0.32)]), Transform3D.IDENTITY, Color("f2c33a"), Clay.SHINY, 18)
	for k in range(3):
		var fin := PackedVector2Array([Vector2(0.03, -0.16), Vector2(0.22, -0.34), Vector2(0.22, -0.54), Vector2(0.03, -0.42)])
		clay.slab("plunger_fin", fin, 0.022, Transform3D(Basis(Vector3.UP, TAU * k / 3.0), Vector3.ZERO), rubber, Clay.SHINY)
