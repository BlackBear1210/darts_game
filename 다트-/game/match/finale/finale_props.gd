extends RefCounted
## 마무리 무대의 소품 창고. 모양이 있는 것은 손으로 깎아 둔 모델(art/props/carved_models.gd)을 읽고,
## 모양이 없는 것(그림자 · 빛 · 표시)만 여기서 그린다. make(이름) 은 그 메시를 든 노드를 새로 준다.

const Clay = preload("res://art/characters/outfit_clay.gd")
const Carved = preload("res://art/props/carved_models.gd")

const CREAM := Color("fff6e4")
const STONE := Color("a9a59b")

## 깎아 둔 모델 이름 전부. 타이틀 화면에서 한 프레임에 하나씩 미리 읽는다(app/asset_warmup.gd).
## 새 소품을 여기 빠뜨려도 뽑기가 도는 동안 읽으므로 나오기는 한다 — 그 프레임이 몇 ms 늦어질 뿐이다.
const MODELS: Array[String] = [
	"hammer", "glove", "lattice", "bump", "star3d", "pump", "pump_handle", "cannon", "cannon_wheels",
	"pie", "pie_crate", "cream", "cream_small", "cream_face", "puddle", "big_pie", "cream_mound", "cherry_top", "rail", "rail_chair", "belt",
	"chicken_hood", "chicken_body", "chicken_sleeve", "chicken_wing", "chicken_tail", "chicken_foot", "egg", "egg_top", "egg_bottom", "chick",
	"ufo", "tag", "plinth", "cloth", "pigeon", "pigeon_wing", "dropping",
	"carpet", "shades", "champagne", "foam", "foam_beard", "foam_mound", "crown", "wing", "rug",
]
## 여기서 그리는 것.
const DRAWN: Array[String] = ["shadow", "spot", "beam", "holy_beam", "halo", "mark"]

static var _drawn: Dictionary = {}
static var _stone: StandardMaterial3D
static var _prewarmed: int = 0


## 다음 소품 하나를 미리 읽는다. 남은 것이 있으면 true.
static func prewarm_step() -> bool:
	if _prewarmed >= MODELS.size() + DRAWN.size():
		return false
	mesh(MODELS[_prewarmed] if _prewarmed < MODELS.size() else DRAWN[_prewarmed - MODELS.size()])
	_prewarmed += 1
	return true


static func make(key: String) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = key.to_pascal_case()
	item.mesh = mesh(key)
	if DRAWN.has(key):
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return item


static func mesh(key: String) -> ArrayMesh:
	if not DRAWN.has(key):
		return Carved.mesh(key)
	if not _drawn.has(key):
		var clay := Clay.new()
		match key:
			"shadow": _disc(clay, 0.5, Color(0.02, 0.015, 0.01), 0.62)
			"spot": _shaft(clay, 0.16, 1.05, 4.4, Color(1.0, 0.93, 0.72), 0.13)
			"beam": _shaft(clay, 0.38, 0.95, 3.4, Color(0.60, 1.0, 0.84), 0.34)
			"holy_beam": _shaft(clay, 0.50, 1.10, 5.0, Color(1.0, 0.90, 0.55), 0.26)
			"halo": _halo(clay)
			"mark": _mark(clay)
		_drawn[key] = clay.commit()
	return _drawn[key]


## 동상이 된 배우에게 덮는 돌 재질(옷 · 피부 · 머리카락이 한 색이 된다).
static func stone() -> StandardMaterial3D:
	if _stone == null:
		_stone = StandardMaterial3D.new()
		_stone.resource_name = "FinaleStone"
		_stone.albedo_color = STONE
		_stone.roughness = 0.9
		_stone.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	return _stone


## 바닥에 놓는 둥근 얼룩. 가운데가 진하고 가장자리로 갈수록 사라진다. 원점 = 바닥.
static func _disc(clay: Clay, radius: float, color: Color, strong: float, height: float = 0.0) -> void:
	const SIDES: int = 28
	var points := PackedVector3Array([Vector3(0.0, height + 0.014, 0.0)])
	var colors := PackedColorArray([Color(color, strong)])
	for ring: Array in [[0.62, strong * 0.85], [1.0, 0.0]]:
		for step in range(SIDES):
			var angle: float = TAU * step / SIDES
			points.append(Vector3(cos(angle) * radius * float(ring[0]), height + 0.014, sin(angle) * radius * float(ring[0])))
			colors.append(Color(color, ring[1]))
	var order := PackedInt32Array()
	for step in range(SIDES):
		var next: int = (step + 1) % SIDES
		order.append_array([0, 1 + step, 1 + next])
		order.append_array([1 + step, 1 + SIDES + step, 1 + SIDES + next, 1 + step, 1 + SIDES + next, 1 + next])
	_flat(clay, points, colors, order, Vector3.UP)


## 빛기둥. 원점 = 위, 아래로 tall 미터. 카메라(+Z)에서 먼 쪽 절반만 그린다 → 빛이 사람 앞을 뿌옇게 덮지 않는다.
## 옆 가장자리와 바닥으로 갈수록 사라지고, 바닥에는 둥근 빛 자국이 남는다.
static func _shaft(clay: Clay, top: float, bottom: float, tall: float, color: Color, strong: float) -> void:
	const SIDES: int = 16
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var rows: Array = [[0.0, 0.55], [0.35, 1.0], [0.75, 0.55], [1.0, 0.0]]
	for row: Array in rows:
		var radius: float = lerpf(top, bottom, row[0])
		for step in range(SIDES + 1):
			var angle: float = PI + PI * step / SIDES
			points.append(Vector3(cos(angle) * radius, -tall * float(row[0]), sin(angle) * radius))
			colors.append(Color(color, strong * float(row[1]) * sin(PI * step / SIDES)))
	var order := PackedInt32Array()
	for row in range(rows.size() - 1):
		for step in range(SIDES):
			var a: int = row * (SIDES + 1) + step
			var b: int = a + SIDES + 1
			order.append_array([a, b, b + 1, a, b + 1, a + 1])
	_flat(clay, points, colors, order, Vector3.BACK)
	_disc(clay, bottom * 0.95, color, strong * 0.9, -tall)


static func _flat(clay: Clay, points: PackedVector3Array, colors: PackedColorArray, order: PackedInt32Array, facing: Vector3) -> void:
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(facing)
	clay._append(points, normals, colors, order, Clay.GLASS)


## 천사 고리(머리 뼈에 단다).
static func _halo(clay: Clay) -> void:
	var ring := PackedVector3Array()
	for step in range(32):
		var angle: float = TAU * step / 32.0
		ring.append(Vector3(cos(angle) * 0.17, 2.02, sin(angle) * 0.17 - 0.03))
	clay.tube(ring, [0.016], Color(1.5, 1.22, 0.45), Clay.GLOW, true, 10)


## 파이가 떨어질 자리 표시(벌칙 받는 사람에게만 보인다). 원점 = 가운데, 세워 둔 고리.
static func _mark(clay: Clay) -> void:
	var ring := PackedVector3Array()
	for step in range(28):
		var angle: float = TAU * step / 28.0
		ring.append(Vector3(cos(angle) * 0.24, sin(angle) * 0.24, 0.0))
	clay.tube(ring, [0.016], Color(1.5, 0.28, 0.20), Clay.GLOW, true, 6)
	for step in range(4):
		var way := Vector3(cos(TAU * step / 4.0), sin(TAU * step / 4.0), 0.0)
		clay.rod(way * 0.20, way * 0.30, 0.016, Color(1.5, 0.28, 0.20), Clay.GLOW)
