extends MeshInstance3D
## [2026-12-20] 먹물 얼룩 카드가 가린 숫자 자리에 놓는 검은 얼룩(board.gd _place_badges 가 자리를 잡는다).
## 예전에는 숫자 글자를 "●" 로 바꿔서, 숫자와 같은 크림색 흰 점이 찍혔다 — 먹물로 읽히지 않았다.
## 모양: 울퉁불퉁한 덩어리 + 바깥으로 튄 가시 + 아래로 흐른 줄기 + 떨어진 방울. 가장자리가 둥글게 부풀어 방 불빛이 맺힌다.
## 숫자 고리 바탕도 어두운 초록이라, 금테와 바깥 점수 칸까지 조금 넘치게 해서 검은 얼룩이 보이게 한다.

const BoardLayout = preload("res://game/board/board_layout.gd")

## 크기(m, 판 반지름 0.30 기준) — 덩어리 반지름 · 부푼 높이. 옆 칸 숫자까지는 0.109m 라 닿지 않는다.
const BODY: float = 0.047
const DOME: float = 0.0055
## 얼룩 모양 가짓수(칸마다 돌려 쓴다 — 메시는 한 번만 만든다).
const SHAPES: int = 4
const SPLAT_SECONDS: float = 0.24

static var _meshes: Dictionary = {}
static var _ink: StandardMaterial3D


func _init(sector: int) -> void:
	name = "Ink_%d" % sector
	mesh = _shape_mesh(sector * 7 % SHAPES)
	material_override = _wet_ink()


static func _shape_mesh(shape: int) -> ArrayMesh:
	if not _meshes.has(shape):
		_meshes[shape] = _splash(shape)
	return _meshes[shape]


## 얼룩 모양 하나를 미리 빚는다(app/asset_warmup.gd). 남은 것이 있으면 true.
## 안 하면 먹물 카드를 처음 쓸 때 네 모양을 한 프레임에 빚느라 화면이 30ms 멈춘다(2026-12-24 실측).
static func prewarm_step() -> bool:
	if _meshes.size() >= SHAPES:
		return false
	_shape_mesh(_meshes.size())
	return true


## 방금 뿌려졌다: 작은 방울이 부딪혀 넓게 퍼지고 살짝 되돌아온다.
func splat(delay: float) -> void:
	scale = Vector3(0.12, 0.12, 1.0)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE, SPLAT_SECONDS).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 젖은 먹: 거의 검은색에 매끄러운 윤기.
static func _wet_ink() -> StandardMaterial3D:
	if _ink == null:
		_ink = StandardMaterial3D.new()
		_ink.resource_name = "BoardInk"
		_ink.albedo_color = Color("0a0b0d")
		_ink.roughness = 0.22
		_ink.metallic_specular = 0.62
	return _ink


static func _splash(shape: int) -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 1220 + shape * 31
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 덩어리: 느린 물결 두 개 + 좁은 가시 일곱 개.
	var wave: Vector2 = Vector2(random.randf(), random.randf()) * TAU
	var spikes: Array[Vector3] = []
	for index in range(7):
		var angle: float = (index + random.randf_range(-0.3, 0.3)) * TAU / 7.0
		spikes.append(Vector3(angle, random.randf_range(0.10, 0.42), random.randf_range(0.10, 0.17)))
	var outline := func(angle: float) -> float:
		var size: float = 0.86 + 0.09 * sin(angle * 3.0 + wave.x) + 0.06 * sin(angle * 5.0 + wave.y)
		for spike: Vector3 in spikes:
			var away: float = wrapf(angle - spike.x, -PI, PI) / spike.z
			size += spike.y * exp(-away * away)
		return size * BODY
	_blob(st, Vector2.ZERO, outline, 72, DOME)
	# 가시 끝에서 떨어져 나간 방울.
	for spike: Vector3 in spikes:
		if random.randf() < 0.25:
			continue
		var far: float = BODY * (1.05 + spike.y + random.randf_range(0.12, 0.34))
		var drop: float = BODY * random.randf_range(0.06, 0.15)
		_blob(st, Vector2(cos(spike.x), sin(spike.x)) * far, func(_angle: float) -> float: return drop, 14, DOME * 0.5)
	# 아래로 흐른 줄기 둘: 가늘게 내려오다 끝이 물방울처럼 둥글다.
	for index in range(2):
		var x: float = BODY * ((-0.42 if index == 0 else 0.34) + random.randf_range(-0.1, 0.1))
		var long: float = BODY * random.randf_range(0.42, 0.72)
		var bead: float = BODY * random.randf_range(0.10, 0.14)
		var tip := Vector2(x, -BODY * 0.72 - long)
		_blob(st, tip, func(_angle: float) -> float: return bead, 16, DOME * 0.62)
		var trail := func(angle: float) -> float:
			# 세로로 긴 타원(반지름: 가로 bead × 0.62, 세로 long × 0.62).
			var wide: float = bead * 0.62
			var tall: float = long * 0.62
			return wide * tall / sqrt(pow(tall * cos(angle), 2.0) + pow(wide * sin(angle), 2.0))
		_blob(st, tip + Vector2(0.0, long * 0.5), trail, 28, DOME * 0.5)
	return st.commit()


## 가운데가 부푼 납작한 덩어리 하나. outline(각도) = 그 방향 반지름. 앞면 = +Z.
static func _blob(st: SurfaceTool, center: Vector2, outline: Callable, steps: int, height: float) -> void:
	# [반지름 비율, 높이 비율, 바깥으로 누운 정도]
	const RINGS: Array[Vector3] = [Vector3(1.0, 0.0, 0.94), Vector3(0.95, 0.52, 0.72), Vector3(0.84, 0.84, 0.38), Vector3(0.60, 1.0, 0.10), Vector3(0.0, 1.0, 0.0)]
	for step in range(steps):
		var angles: Array[float] = [TAU * step / steps, TAU * (step + 1) / steps]
		for ring in range(RINGS.size() - 1):
			var corners: Array[Vector3] = []
			var normals: Array[Vector3] = []
			for level: Vector3 in [RINGS[ring], RINGS[ring + 1]]:
				for angle: float in angles:
					var out := Vector2(cos(angle), sin(angle))
					var at: Vector2 = center + out * float(outline.call(angle)) * level.x
					corners.append(Vector3(at.x, at.y, height * level.y))
					normals.append(Vector3(out.x * level.z, out.y * level.z, sqrt(1.0 - level.z * level.z)))
			for corner: int in ([0, 2, 1, 1, 2, 3] if ring < RINGS.size() - 2 else [0, 2, 1]):
				st.set_normal(normals[corner])
				st.add_vertex(corners[corner])
