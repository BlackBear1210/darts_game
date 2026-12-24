extends RefCounted
## [모자] 꾸미기 모자 모음(모자 칸 1~9 · 13~). 디자인 담당 소유. class_name 을 만들지 않고 preload 로 부른다(player_outfit.gd hat()).
##
## 2026-12-24 사용자 "모자 · 소품은 살짝 각이 살아 있어야 로우폴리 특유의 아기자기한 매력이 있다":
##   매끈한 돌림체(32~40면)였던 모자를 12~18면 고리(outfit_clay.gd rings)로 다시 짰다. 면이 보이고 윤곽도 각진다.
## [치수] 머리 구멍 = 반지름 BORE 인 원, 구멍 가운데 = 원점, 위 = +Y, 앞 = −Z. 머리에 맞추는 크기 · 기울기는 받침(outfit_head.gd hat_seat)이 정한다.
##   머리 · 헤어는 구멍에서 0.118 m 까지 올라온다 → 모자 속은 그보다 높게 짓는다(낮으면 헤어가 꼭대기를 뚫는다).
## 새 모자는 PlayerOutfit.SLOTS "hat" 맨 뒤에 이름을, BUILDERS 에 함수를 더한다(값은 app/player_wallet.gd).

const Clay = preload("res://art/characters/outfit_clay.gd")
const NpcOutfit = preload("res://art/pub/npc_outfit.gd")
const RoundKit = preload("res://art/pub/round_kit.gd")

const BORE: float = 0.172
## 정수리에 얹는 모자(머리카락을 누르지 않는다): 파티 고깔.
const ON_TOP: Array[int] = [7]
const PARTY_RADIUS: float = 0.078

static var _meshes: Dictionary = {}


## 모자 index 를 head(받침, 또는 꾸미기 방 선반)에 씌운다.
static func wear(head: Node3D, index: int) -> void:
	var builders: Dictionary = {1: _fedora, 2: _cap, 3: _beanie, 4: _top_hat, 5: _straw, 6: _crown, 7: _party, 8: _chef, 9: _cowboy,
		13: _wizard, 14: _pirate, 15: _santa, 16: _viking}
	if not builders.has(index):
		return
	if not _meshes.has(index):
		var clay := Clay.new()
		if not ON_TOP.has(index):
			# 안감: 구멍을 막는 어두운 판. 이마와 테 사이로 모자 속이 비쳐 보이지 않게.
			clay.rings([_ring(12, 0.014, 0.01), _ring(12, 0.004, BORE * 1.0)], Color("1f1a20"), Clay.MATTE, false)
		(builders[index] as Callable).call(clay)
		_meshes[index] = clay.commit()
	var node := MeshInstance3D.new()
	node.name = "Hat"
	node.mesh = _meshes[index]
	node.position = NpcOutfit.HEAD_AXIS + Vector3(0, NpcOutfit.HAT_BASE_Y, 0)
	head.add_child(node)


# ─────────────────────────────── 고리 ───────────────────────────────

## 고리 하나: 앞(−Z)에서 오른쪽으로 도는 count 개 점. shape(각도) → Vector3(가로 배율, 높이 더하기, 앞뒤 배율).
static func _ring(count: int, y: float, radius: float, shape: Callable = Callable(), shift: Vector2 = Vector2.ZERO) -> PackedVector3Array:
	var points := PackedVector3Array()
	for k in range(count):
		var angle: float = TAU * k / count
		var bend: Vector3 = shape.call(angle) if shape.is_valid() else Vector3(1, 0, 1)
		points.append(Vector3(sin(angle) * radius * bend.x + shift.x, y + bend.y, -cos(angle) * radius * bend.z + shift.y))
	return points


## 휘는 고깔: 길(path)을 따라가며 그 방향에 수직인 고리들(마법사 · 산타 모자).
static func _along(path: PackedVector3Array, radii: Array, count: int) -> Array:
	var rows: Array = []
	for i in range(path.size()):
		var way: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var turn := Basis(Quaternion(Vector3.UP, way))
		var ring := PackedVector3Array()
		for k in range(count):
			var angle: float = TAU * k / count
			ring.append(path[i] + turn * Vector3(sin(angle), 0, -cos(angle)) * float(radii[i]))
		rows.append(ring)
	return rows


## 모자 둘레를 도는 띠(겉면만). y0 → y1, 반지름 r0 → r1.
static func _ribbon(clay: Clay, count: int, y0: float, r0: float, y1: float, r1: float, color: Color) -> void:
	clay.rings([_ring(count, y0, r0 - 0.004), _ring(count, y0, r0 + 0.004), _ring(count, y1, r1 + 0.004), _ring(count, y1 + 0.001, r1 - 0.004)], color, Clay.MATTE, false)


## 겉면에 붙이는 납작한 별.
static func _star(clay: Clay, at: Vector3, out: Vector3, size: float, color: Color, finish: int = Clay.METAL) -> void:
	var outline := PackedVector2Array()
	for k in range(10):
		outline.append(Vector2.from_angle(PI / 2.0 + TAU * k / 10.0) * size * (1.0 if k % 2 == 0 else 0.46))
	clay.slab("star_%.3f" % size, outline, 0.007, Transform3D(Basis.looking_at(-out, Vector3.UP), at + out * 0.004), color, finish)


# ─────────────────────────────── 모자들 ───────────────────────────────

## 중절모: 앞이 눌린 머리 + 가운데 골 + 앞은 내려오고 뒤는 살짝 들린 챙.
static func _fedora(clay: Clay) -> void:
	var felt := Color("3a3440")
	var n: int = 14
	var brim := func(a: float) -> Vector3: return Vector3(1, 0.012 * sin(a) * sin(a) + (-0.020 if cos(a) > 0.0 else 0.012) * cos(a) * cos(a), 1)
	var pinch := func(a: float) -> Vector3: return Vector3(1.0 - 0.26 * maxf(cos(a), 0.0), 0.010 * absf(sin(a)) - 0.004, 1)
	var dent := func(a: float) -> Vector3: return Vector3(0.55, 0.0, 1.15)
	clay.rings([_ring(n, -0.004, BORE * 0.97), _ring(n, -0.004, 0.258, brim), _ring(n, 0.005, 0.262, brim), _ring(n, 0.012, BORE * 1.05),
		_ring(n, 0.074, BORE * 0.98, func(a: float) -> Vector3: return Vector3(1.0 - 0.12 * maxf(cos(a), 0.0), 0, 1)),
		_ring(n, 0.150, 0.132, pinch), _ring(n, 0.130, 0.070, dent)], felt, Clay.MATTE, true, [0.80, 1.0, 1.06, 1.0, 1.0, 0.86])
	_ribbon(clay, n, 0.014, BORE * 1.06, 0.046, BORE * 1.045, Color("8e2f3a"))
	# 띠에 꽂은 작은 깃털.
	clay.slab("fedora_feather", PackedVector2Array([Vector2(-0.010, 0.0), Vector2(0.010, 0.0), Vector2(0.017, 0.045), Vector2(0.004, 0.088), Vector2(-0.011, 0.050)]), 0.006,
		Transform3D(Basis(Vector3.UP, -PI / 2.0 + 0.35) * Basis(Vector3.BACK, 0.42), Vector3(0.186, 0.022, -0.030)), Color("d9a13a"))


## 야구 모자: 여섯 조각 머리 + 휜 챙 + 꼭대기 단추 + 앞 과녁 자수.
static func _cap(clay: Clay) -> void:
	var cloth := Color("2f5f8f")
	var n: int = 12
	var gore := func(a: float) -> Vector3:
		var seam: float = 1.0 if int(round(a / TAU * 12.0)) % 2 == 0 else 0.975
		return Vector3(seam, 0, seam)
	clay.rings([_ring(n, -0.012, BORE * 0.98), _ring(n, -0.014, BORE * 1.06), _ring(n, 0.046, BORE * 1.07, gore), _ring(n, 0.100, 0.158, gore),
		_ring(n, 0.140, 0.100, gore), _ring(n, 0.154, 0.034)], cloth, Clay.MATTE, true, [0.8, 1.0, 1.04, 1.0, 1.0, 0.95])
	clay.ball(Vector3(0, 0.156, 0), Vector3(0.017, 0.011, 0.017), Color("e9e2cc"))
	# 챙: 이마 둘레에서 앞으로 뻗고 양옆이 아래로 휜다(윗면 · 아랫면 · 테두리).
	var upper: Array = []
	var lower: Array = []
	for r in range(4):
		var reach: float = r / 3.0
		var top := PackedVector3Array()
		var under := PackedVector3Array()
		for c in range(9):
			var side: float = c / 4.0 - 1.0
			var angle: float = side * 1.02
			var from := Vector3(sin(angle), 0, -cos(angle)) * BORE * 1.04
			var to := Vector3(sin(side * 0.92) * 0.150, 0, -0.176 - 0.150 * pow(maxf(cos(side * 1.35), 0.0), 0.62))
			var p: Vector3 = from.lerp(to, reach)
			p.y = -0.004 - 0.016 * reach - 0.034 * side * side * reach
			top.append(p)
			under.append(p - Vector3(0, 0.010, 0))
		upper.append(top)
		lower.append(under)
	var visor := cloth.darkened(0.28)
	clay.rings([lower[3], upper[3]], visor, Clay.MATTE, false, [], true)
	clay.rings(lower, visor.darkened(0.3), Clay.MATTE, false, [], true)
	upper.reverse()
	clay.rings(upper, visor, Clay.MATTE, false, [], true)
	for ring: Array in [[0.030, "efe6cf"], [0.021, "b8343a"], [0.011, "efe6cf"]]:
		clay.lathe(PackedVector2Array([Vector2(0, 0.0), Vector2(ring[0], 0.0), Vector2(ring[0], 0.004), Vector2(0, 0.004)]),
			Transform3D(Basis(Vector3.RIGHT, -PI / 2.0 + 0.22), Vector3(0, 0.052, -BORE * 1.05 - (0.030 - float(ring[0])) * 0.20)), Color(str(ring[1])), Clay.MATTE, 10)


## 비니: 골진 털실(고리마다 들쭉날쭉) + 접은 단 + 방울.
static func _beanie(clay: Clay) -> void:
	var knit := Color("c8643c")
	var n: int = 20
	var rib := func(a: float) -> Vector3:
		var r: float = 1.022 if int(round(a / TAU * 20.0)) % 2 == 0 else 0.965
		return Vector3(r, 0, r)
	clay.rings([_ring(n, 0.044, BORE * 1.02, rib), _ring(n, 0.088, BORE * 1.02, rib), _ring(n, 0.132, 0.146, rib), _ring(n, 0.166, 0.092, rib), _ring(n, 0.182, 0.036)], knit, Clay.MATTE, true, [1.0, 1.0, 1.04, 1.08])
	clay.rings([_ring(n, -0.020, BORE * 0.98), _ring(n, -0.024, BORE * 1.09, rib), _ring(n, 0.012, BORE * 1.15, rib), _ring(n, 0.046, BORE * 1.10, rib), _ring(n, 0.050, BORE * 1.0)], knit.lightened(0.10), Clay.MATTE, false, [0.8, 1.0, 1.0, 0.9])
	clay.ball(Vector3(0, 0.212, 0), Vector3(0.046, 0.042, 0.046), Color("f1ece0"))


## 실크햇: 위로 갈수록 살짝 벌어지는 높은 통 + 양옆이 말린 챙.
static func _top_hat(clay: Clay) -> void:
	var felt := Color("2a262e")
	var n: int = 14
	var curl := func(a: float) -> Vector3: return Vector3(1, 0.022 * sin(a) * sin(a) - 0.006 * cos(a) * cos(a), 1)
	clay.rings([_ring(n, -0.004, BORE * 0.97), _ring(n, -0.002, 0.246, curl), _ring(n, 0.008, 0.250, curl), _ring(n, 0.012, BORE * 1.04), _ring(n, 0.110, BORE * 0.99),
		_ring(n, 0.236, BORE * 1.07), _ring(n, 0.243, BORE * 1.01)], felt, Clay.SHINY, true, [0.8, 1.0, 1.1, 1.0, 1.0, 1.2])
	_ribbon(clay, n, 0.013, BORE * 1.05, 0.060, BORE * 1.028, Color("8a3a6c"))


## 밀짚모자: 넓은 챙(살짝 물결) + 납작한 머리 + 빨간 띠. 짚 고리마다 색이 조금 다르다.
static func _straw(clay: Clay) -> void:
	var straw := Color("dcb768")
	var n: int = 18
	var wave := func(a: float) -> Vector3: return Vector3(1, 0.008 * sin(a * 3.0 + 0.6) - 0.012, 1)
	var half := func(a: float) -> Vector3: return Vector3(1, 0.004 * sin(a * 3.0 + 0.6) - 0.004, 1)
	clay.rings([_ring(n, -0.004, BORE * 0.97), _ring(n, -0.004, 0.250, half), _ring(n, -0.004, 0.326, wave), _ring(n, 0.005, 0.330, wave), _ring(n, 0.007, 0.252, half), _ring(n, 0.012, BORE * 1.05),
		_ring(n, 0.080, BORE * 1.01), _ring(n, 0.124, 0.140), _ring(n, 0.138, 0.068)], straw, Clay.MATTE, true, [0.78, 0.84, 0.92, 1.05, 0.96, 1.0, 0.95, 1.06])
	_ribbon(clay, n, 0.014, BORE * 1.06, 0.050, BORE * 1.035, Color("b8343a"))


## 왕관: 톱니 여덟 개. 테두리 구슬 + 안쪽 붉은 천.
static func _crown(clay: Clay) -> void:
	var gold := Color("e3b64e")
	var n: int = 16
	var teeth := func(a: float) -> Vector3: return Vector3(1, 0.076 if int(round(a / TAU * 16.0)) % 2 == 0 else 0.0, 1)
	clay.rings([_ring(n, -0.012, BORE * 0.98), _ring(n, -0.014, BORE * 1.09), _ring(n, 0.014, BORE * 1.09), _ring(n, 0.018, BORE * 1.04), _ring(n, 0.056, BORE * 1.06), _ring(n, 0.070, BORE * 1.10, teeth),
		_ring(n, 0.068, BORE * 1.05, teeth), _ring(n, 0.030, BORE * 0.98)], gold, Clay.METAL, false, [0.9, 1.08, 1.0, 0.95, 1.0, 1.1, 0.7])
	for k in range(8):
		var out := Vector3(sin(TAU * k / 8.0), 0, -cos(TAU * k / 8.0))
		clay.ball(out * BORE * 1.09 + Vector3(0, 0.154, 0), Vector3(0.013, 0.013, 0.013), Color("f3ead2"), Clay.SHINY)
		var gem := Vector3(sin(TAU * (k + 0.5) / 8.0), 0, -cos(TAU * (k + 0.5) / 8.0))
		clay.ball(gem * BORE * 1.055 + Vector3(0, 0.040, 0), Vector3(0.014, 0.016, 0.014), [Color("b8343a"), Color("3f7fb8")][k % 2], Clay.SHINY)
	clay.rings([_ring(12, 0.026, BORE * 0.97), _ring(12, 0.086, BORE * 0.88), _ring(12, 0.128, 0.086)], Color("8e2734"), Clay.MATTE, true, [1.0, 1.1])


## 파티 고깔: 정수리에 비스듬히 얹는다. 여덟 면 고깔 + 줄무늬 + 술.
static func _party(clay: Clay) -> void:
	var colors: Array[Color] = [Color("e4566e"), Color("f2c84b"), Color("62b4dd"), Color("f2c84b"), Color("e4566e")]
	var n: int = 9
	var tall: float = 0.205
	for k in range(5):
		var a: float = float(k) / 5.0
		var b: float = float(k + 1) / 5.0
		clay.rings([_ring(n, a * tall, PARTY_RADIUS * (1.0 - a * 0.94)), _ring(n, b * tall, PARTY_RADIUS * (1.0 - b * 0.94))], colors[k], Clay.MATTE, k == 4)
	clay.rings([_ring(n, 0.004, PARTY_RADIUS * 0.94), _ring(n, -0.006, PARTY_RADIUS * 1.10), _ring(n, 0.010, PARTY_RADIUS * 1.08), _ring(n, 0.014, PARTY_RADIUS * 0.96)], Color("f3ece0"), Clay.MATTE, false)
	for k in range(6):
		var way := Vector3(cos(TAU * k / 6.0), 0.55, sin(TAU * k / 6.0)).normalized()
		clay.rod(Vector3(0, tall - 0.004, 0), Vector3(0, tall - 0.004, 0) + way * 0.040, 0.009, Color("f3ece0"), Clay.MATTE, 0.013)


## 요리사 모자: 곧은 띠 + 주름 잡힌 큰 부푼 머리.
static func _chef(clay: Clay) -> void:
	var white := Color("f3efe6")
	var n: int = 18
	var pleat := func(a: float) -> Vector3:
		var r: float = 1.05 if int(round(a / TAU * 18.0)) % 2 == 0 else 0.94
		return Vector3(r, 0, r)
	clay.rings([_ring(n, -0.014, BORE * 0.98), _ring(n, -0.014, BORE * 1.06), _ring(n, 0.082, BORE * 1.09), _ring(n, 0.090, BORE * 1.02)], white, Clay.MATTE, false, [0.85, 1.0, 0.9])
	clay.rings([_ring(n, 0.084, BORE * 1.0), _ring(n, 0.122, 0.214, pleat), _ring(n, 0.176, 0.232, pleat), _ring(n, 0.222, 0.186, pleat), _ring(n, 0.244, 0.096)], white, Clay.MATTE, true, [0.88, 1.0, 1.0, 1.0])


## 카우보이 모자: 양옆이 말려 올라간 챙 + 앞이 눌린 머리 + 별.
static func _cowboy(clay: Clay) -> void:
	var felt := Color("96643a")
	var n: int = 18
	var curl := func(a: float) -> Vector3: return Vector3(1.0 - 0.10 * pow(absf(sin(a)), 3.0), 0.088 * pow(absf(sin(a)), 3.0) - 0.022 * pow(absf(cos(a)), 3.0), 1.06)
	var rise := func(a: float) -> Vector3: return Vector3(1, 0.020 * pow(absf(sin(a)), 3.0) - 0.006, 1)
	var pinch := func(a: float) -> Vector3: return Vector3(1.0 - 0.30 * maxf(cos(a), 0.0), 0.016 * absf(sin(a)), 1)
	clay.rings([_ring(n, -0.004, BORE * 0.97), _ring(n, -0.004, 0.238, rise), _ring(n, -0.002, 0.300, curl), _ring(n, 0.008, 0.303, curl), _ring(n, 0.008, 0.240, rise), _ring(n, 0.012, BORE * 1.05),
		_ring(n, 0.078, BORE * 1.0), _ring(n, 0.150, 0.146, pinch), _ring(n, 0.134, 0.078, func(_a: float) -> Vector3: return Vector3(0.50, 0, 1.2))],
		felt, Clay.MATTE, true, [0.78, 0.82, 0.9, 1.06, 1.0, 1.0, 1.02, 0.84])
	_ribbon(clay, n, 0.014, BORE * 1.06, 0.044, BORE * 1.035, Color("3f261b"))
	_star(clay, Vector3(0, 0.034, -BORE * 1.07), Vector3(0, 0.05, -1).normalized(), 0.030, Color("e3b64e"))


## 마법사 모자: 물결치는 챙 + 끝이 꺾인 긴 고깔 + 금 버클과 별.
static func _wizard(clay: Clay) -> void:
	var cloth := Color("4a3f86")
	var n: int = 14
	var wave := func(a: float) -> Vector3: return Vector3(1, 0.012 * sin(a * 2.0 + 0.8) - 0.010, 1)
	clay.rings([_ring(n, -0.004, BORE * 0.97), _ring(n, -0.006, 0.282, wave), _ring(n, 0.004, 0.286, wave), _ring(n, 0.012, BORE * 1.05)], cloth, Clay.MATTE, false, [0.78, 0.95, 1.06])
	var path := PackedVector3Array([Vector3(0, 0.010, 0), Vector3(0, 0.080, 0), Vector3(0.006, 0.150, 0.004), Vector3(0.012, 0.215, 0.010), Vector3(0.030, 0.272, 0.018), Vector3(0.066, 0.312, 0.026), Vector3(0.112, 0.320, 0.034), Vector3(0.150, 0.300, 0.038)])
	clay.rings(_along(path, [BORE * 1.05, 0.152, 0.120, 0.092, 0.068, 0.046, 0.027, 0.008], n), cloth, Clay.MATTE, true, [1.0, 1.05, 0.96, 1.04, 0.97, 1.03, 1.0])
	_ribbon(clay, n, 0.014, BORE * 1.06, 0.056, BORE * 0.985, Color("2c2552"))
	var gold := Color("e3b64e")
	for bar: Array in [[-0.027, 0.0, 0.006, 0.027], [0.027, 0.0, 0.006, 0.027], [0.0, 0.021, 0.033, 0.006], [0.0, -0.021, 0.033, 0.006]]:
		clay.slab("buckle_%.3f" % float(bar[2]), PackedVector2Array([Vector2(-bar[2], -bar[3]), Vector2(bar[2], -bar[3]), Vector2(bar[2], bar[3]), Vector2(-bar[2], bar[3])]), 0.010,
			Transform3D(Basis.IDENTITY, Vector3(bar[0], 0.036 + float(bar[1]), -BORE * 1.045)), gold, Clay.METAL)
	for spot: Array in [[0.55, 0.108, 0.140, 0.020], [-0.75, 0.128, 0.130, 0.016], [-0.15, 0.170, 0.112, 0.018], [2.3, 0.105, 0.142, 0.020], [3.9, 0.140, 0.126, 0.018], [1.45, 0.165, 0.116, 0.014]]:
		var out := Vector3(sin(float(spot[0])), 0.42, -cos(float(spot[0]))).normalized()
		_star(clay, Vector3(sin(float(spot[0])) * float(spot[2]), spot[1], -cos(float(spot[0])) * float(spot[2])), out, spot[3], Color("f0d27a"))


## 해적 선장 모자: 앞뒤로 접어 세운 챙 + 금 테두리 + 다트를 엇갈린 해골.
static func _pirate(clay: Clay) -> void:
	var felt := Color("2b2830")
	var n: int = 18
	clay.rings([_ring(n, -0.004, BORE * 1.0), _ring(n, 0.070, BORE * 0.99), _ring(n, 0.122, 0.128), _ring(n, 0.140, 0.060)], felt.lightened(0.05), Clay.MATTE, true)
	var edge := func(a: float) -> Vector3:
		var side: float = pow(absf(sin(a)), 4.0)
		return Vector3(1.0 + 0.36 * side, lerpf(0.152 if cos(a) > 0.0 else 0.128, 0.034, side), 1.0)
	var inside := func(a: float) -> Vector3:
		var bend: Vector3 = edge.call(a)
		return Vector3(bend.x * 0.985, bend.y - 0.002, 0.955)
	var belly := func(a: float) -> Vector3:
		var side: float = pow(absf(sin(a)), 4.0)
		return Vector3(1.0 + 0.24 * side, lerpf(0.0, -0.034, side), 1.0)
	clay.rings([_ring(n, -0.008, BORE * 0.98), _ring(n, -0.012, BORE * 1.10, func(a: float) -> Vector3: return Vector3(1.0 + 0.10 * pow(absf(sin(a)), 4.0), 0, 1)), _ring(n, 0.056, 0.206, belly), _ring(n, 0.0, 0.216, edge),
		_ring(n, 0.0, 0.212, inside), _ring(n, 0.012, BORE * 1.02)], felt, Clay.MATTE, false, [0.8, 1.0, 1.05, 1.2, 0.7])
	clay.tube(_ring(n, 0.002, 0.216, edge), [0.0065], Color("e3b64e"), Clay.METAL, true, 6)
	# 해골과 엇갈린 다트.
	var bone := Color("efe8d6")
	var face := Vector3(0, 0.092, -0.214)
	for side: float in [-1.0, 1.0]:
		clay.rod(face + Vector3(-side * 0.050, -0.034, 0.002), face + Vector3(side * 0.040, 0.030, 0.0), 0.0045, bone)
		clay.rod(face + Vector3(side * 0.040, 0.030, 0.0), face + Vector3(side * 0.058, 0.043, 0.0), 0.012, Color("b8343a"), Clay.MATTE, 0.006)
	clay.ball(face + Vector3(0, 0.012, -0.006), Vector3(0.028, 0.026, 0.014), bone)
	clay.ball(face + Vector3(0, -0.012, -0.006), Vector3(0.016, 0.013, 0.011), bone)
	for side: float in [-1.0, 1.0]:
		clay.ball(face + Vector3(side * 0.011, 0.010, -0.019), Vector3(0.0075, 0.0085, 0.004), Color("1d1a1c"))


## 산타 모자: 복슬복슬한 흰 단 + 옆으로 처진 고깔 + 방울.
static func _santa(clay: Clay) -> void:
	var red := Color("c0303a")
	var fur := Color("f4efe6")
	var n: int = 14
	var path := PackedVector3Array([Vector3(0, 0.030, 0), Vector3(0, 0.086, 0), Vector3(0.010, 0.140, 0.006), Vector3(0.040, 0.186, 0.014), Vector3(0.092, 0.206, 0.022), Vector3(0.146, 0.186, 0.030), Vector3(0.186, 0.140, 0.034), Vector3(0.206, 0.088, 0.036)])
	clay.rings(_along(path, [BORE * 1.05, BORE * 0.98, 0.136, 0.104, 0.074, 0.052, 0.036, 0.022], n), red, Clay.MATTE, true, [1.0, 1.05, 0.95, 1.05, 0.96, 1.04, 0.98])
	var fluff := func(a: float) -> Vector3:
		var r: float = 1.03 if int(round(a / TAU * 14.0)) % 2 == 0 else 0.97
		return Vector3(r, 0, r)
	clay.rings([_ring(n, -0.018, BORE * 0.98), _ring(n, -0.024, BORE * 1.13, fluff), _ring(n, 0.006, BORE * 1.23, fluff), _ring(n, 0.036, BORE * 1.17, fluff), _ring(n, 0.046, BORE * 1.0)], fur, Clay.MATTE, false, [0.85, 0.94, 1.0, 0.98])
	clay.ball(Vector3(0.210, 0.064, 0.036), Vector3(0.040, 0.038, 0.040), fur)


## 바이킹 투구: 쇠 머리 + 놋쇠 띠와 징 + 뿔 둘.
static func _viking(clay: Clay) -> void:
	var iron := Color("9aa0a8")
	var brass := Color("c9983f")
	var n: int = 12
	clay.rings([_ring(n, -0.006, BORE * 1.0), _ring(n, 0.040, BORE * 1.03), _ring(n, 0.092, 0.156), _ring(n, 0.136, 0.102), _ring(n, 0.156, 0.038)], iron, Clay.METAL, true, [1.0, 1.05, 1.0, 1.05])
	clay.rings([_ring(n, -0.014, BORE * 0.98), _ring(n, -0.016, BORE * 1.09), _ring(n, 0.026, BORE * 1.09), _ring(n, 0.030, BORE * 1.02)], brass, Clay.METAL, false, [0.8, 1.0, 1.1])
	# 앞뒤로 넘어가는 놋쇠 살.
	clay.rings(_ridge(), brass, Clay.METAL, false, [], true)
	for k in range(12):
		var angle: float = TAU * (k + 0.5) / 12.0
		clay.ball(Vector3(sin(angle), 0, -cos(angle)) * BORE * 1.065 + Vector3(0, 0.006, 0), Vector3(0.009, 0.009, 0.009), Color("f0dca0"), Clay.METAL)
	for side: float in [-1.0, 1.0]:
		var horn := PackedVector3Array([Vector3(side * 0.158, 0.056, 0), Vector3(side * 0.205, 0.066, -0.002), Vector3(side * 0.248, 0.098, -0.006), Vector3(side * 0.266, 0.148, -0.012), Vector3(side * 0.258, 0.200, -0.018)])
		clay.rings(_along(horn, [0.036, 0.034, 0.027, 0.018, 0.004], 7), Color("efe4c8"), Clay.MATTE, true, [0.92, 1.0, 1.04, 1.06])
		var cuff := PackedVector3Array([Vector3(side * 0.150, 0.054, 0), Vector3(side * 0.186, 0.061, 0), Vector3(side * 0.190, 0.062, 0)])
		clay.rings(_along(cuff, [0.043, 0.041, 0.032], 8), brass, Clay.METAL)


static func _ridge() -> Array:
	var rows: Array = []
	for x: float in [-0.014, -0.012, 0.012, 0.014]:
		var lift: float = 0.0 if absf(x) > 0.013 else 0.009
		var line := PackedVector3Array()
		for q: Vector2 in [Vector2(-0.178, 0.022), Vector2(-0.172, 0.052), Vector2(-0.152, 0.096), Vector2(-0.102, 0.138), Vector2(-0.040, 0.157), Vector2(0.040, 0.157), Vector2(0.102, 0.138), Vector2(0.152, 0.096), Vector2(0.172, 0.052), Vector2(0.178, 0.022)]:
			var out: Vector2 = Vector2(q.x, q.y - 0.02).normalized() * lift
			line.append(Vector3(x, q.y + out.y, q.x + out.x))
		rows.append(line)
	return rows
