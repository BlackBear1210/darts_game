extends Node3D
## 월넛 측판, 발판, 고정 마키와 매립형 표시창 두 개(윗머리 LED 전광판 · 아래 남은 다트 창).
const Kit = preload("res://art/mesh_kit.gd")
const Marquee = preload("res://art/dart_machine/led_marquee.gd")
const Counter = preload("res://art/dart_machine/dart_counter.gd")
const HALF_WIDTH := 1.20
const TOP := 4.56
const BACK := -1.12
## 2026-11-29 사용자 결정: 과녁 아래가 받침에 묻히지 않게 받침 윗부분(남은 다트 창 비탈 · 데크 · 다트 받이 쟁반)을 이만큼 낮췄다.
## 예전 데크 1.28m 는 과녁 면을 가로질러, 과녁 크게(×1.5)·분리·이동으로 내려온 아래쪽(BoardChaos.WINDOW_RADIUS)을 가렸다.
## 2026-12-18 과녁을 10% 키우며 8cm 더 낮췄다(0.33 → 0.41): 데크 0.87m = 움직이는 과녁의 가장 낮은 자리. 아래 문(점검 문·흡기구)은 앞면 높이에 맞춰 납작해진다.
const DECK_DROP := 0.41
const KICK_HEIGHT := 1.22 - DECK_DROP
const KICK_FRONT := 1.12
const TOE_HEIGHT := 0.15
const UPPER_FRONT := -0.70
## 윗머리 전광판을 아래로 숙이는 각도(2026-11-28 사용자 요청 "살짝 아래로 기울여서 잘 보이게").
## 판 가운데(4.57m)와 투척선 눈높이(1.65m, 약 9m 앞)를 잇는 선이 약 18° 내려가므로 그 쪽으로 대부분 돌린다.
## 위쪽 모서리가 앞으로 나오는 방향(+X 축 양의 회전)이다. 천장(4.8m)에는 닿지 않는다.
const HEADER_TILT_DEGREES: float = 15.0

static var _grain: ImageTexture
## 윗머리 LED 전광판(누구 차례 · 카드 라운드 · 꼴찌)과 아래 남은 다트 창. DartMachine 이 글을 넣는다.
var header := Marquee.new()
var counter := Counter.new()
var _travel_index: MeshInstance3D

static func walnut() -> StandardMaterial3D:
	var wood := Kit.material("MachineWalnut", "e8ded1")
	if Kit.is_dyed("MachineWalnut"):
		# 색 조합을 고르면 나뭇결 대신 단색 도장(짙은 나뭇결 그림을 곱하면 색이 탁해진다).
		wood.albedo_texture = null
	elif wood.albedo_texture == null:
		wood.albedo_texture = _veneer()
		wood.roughness = 0.49
		wood.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return wood


static func _veneer() -> ImageTexture:
	if _grain != null:
		return _grain
	var image := Image.create_empty(256, 384, false, Image.FORMAT_RGB8)
	var growth := FastNoiseLite.new()
	growth.seed = 1207
	growth.frequency = 0.04
	var dark := Color("332720")
	var light := Color("68503f")
	for y in range(384):
		for x in range(256):
			var twist := growth.get_noise_2d(x * 0.21, y * 0.11)
			var wave := sin(y * 0.014 + x * 0.008) * 1.9 + twist * 10.0
			var rings := pow(0.5 + 0.5 * sin(x * 0.62 + wave), 5.0)
			var pores := growth.get_noise_2d(x * 7.5, y * 0.35) * 0.12
			var stripes := growth.get_noise_2d(x * 1.4, y * 0.13) * 0.33
			image.set_pixel(x, y, dark.lerp(light, clampf(0.58 + stripes - rings * 0.15 + pores, 0.0, 1.0)))
	image.generate_mipmaps()
	_grain = ImageTexture.create_from_image(image)
	return _grain


static func lower_profile() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(TOE_HEIGHT, BACK), Vector2(TOE_HEIGHT, KICK_FRONT - 0.14),
		Vector2(0.26, KICK_FRONT), Vector2(0.81 - DECK_DROP, KICK_FRONT),
		Vector2(1.18 - DECK_DROP, 0.94), Vector2(KICK_HEIGHT, 0.84), Vector2(1.26 - DECK_DROP, 0.25),
		Vector2(1.28 - DECK_DROP, -0.21), Vector2(1.28 - DECK_DROP, BACK)
	])


func build(wood: Material, trim: Material, frame: Material, metal: Material, lamp: Material) -> void:
	# 과녁 바로 뒤판과 아래 점검 문은 색 조합이 따로 칠할 수 있게 이름을 나눴다(예전 색에서는 trim · wood 와 같다).
	var backboard: Material = Kit.material("MachineBackboard", "191714") if Kit.is_dyed("MachineBackboard") else trim
	var door: Material = Kit.material("MachineDoor", "5b3d2b") if Kit.is_dyed("MachineDoor") else wood
	var outline := lower_profile()
	outline.resize(outline.size() - 1)
	outline.append_array(PackedVector2Array([
		Vector2(1.45, -0.54), Vector2(1.76, UPPER_FRONT), Vector2(4.17, UPPER_FRONT),
		Vector2(4.24, -0.49), Vector2(4.42, -0.49), Vector2(TOP, -0.65),
		Vector2(TOP, -1.00), Vector2(4.45, BACK)
	]))
	_profile("WalnutCabinet", outline, wood)
	Kit.rounded_box(self, "RecessedBackboard", Vector3(2.18, 2.46, 0.032), Vector3(0, 2.98, UPPER_FRONT + 0.018), backboard, 0.013)
	for side: float in [-1.0, 1.0]:
		Kit.rounded_box(self, "BackboardInlay", Vector3(0.014, 2.39, 0.021), Vector3(side * 1.106, 2.97, UPPER_FRONT + 0.017), metal, 0.005)
		var outer_x := side * (HALF_WIDTH + 0.006)
		for i in range(7):
			Kit.box(self, "SideLouvre", Vector3(0.014, 0.035, 0.47 - i * 0.024), Vector3(outer_x, 0.47 + i * 0.069, -0.53), trim)
	var depth := KICK_FRONT - BACK
	Kit.rounded_box(self, "Plinth", Vector3(2.34, TOE_HEIGHT + 0.025, depth - 0.10), Vector3(0, 0.085, (BACK + KICK_FRONT) * 0.5), frame, 0.042)
	# 앞면(0.26 ~ 0.81 - DECK_DROP m) 안에 점검 문을 둔다. 문 가운데 = 앞면 가운데.
	var door_y := (0.26 + 0.81 - DECK_DROP) * 0.5
	var door_height := 0.81 - DECK_DROP - 0.26 - 0.04
	Kit.rounded_box(self, "ServiceRebate", Vector3(1.97, door_height + 0.03, 0.016), Vector3(0, door_y, KICK_FRONT + 0.004), trim, 0.017)
	Kit.box(self, "WalnutAccessDoor", Vector3(1.94, door_height, 0.019), Vector3(0, door_y, KICK_FRONT + 0.011), door)
	Kit.rounded_box(self, "FlushPull", Vector3(0.21, 0.035, 0.022), Vector3(0, door_y + door_height * 0.3, KICK_FRONT + 0.027), metal, 0.010)
	for side: float in [-1.0, 1.0]:
		for i in range(3):
			Kit.box(self, "IntakeSlot", Vector3(0.28, 0.012, 0.012), Vector3(side * 0.64, door_y - 0.035 + 0.035 * i, KICK_FRONT + 0.025), trim)
	Kit.rounded_box(self, "DeckLip", Vector3(2.28, 0.034, 0.046), Vector3(0, 1.202 - DECK_DROP, 0.906), metal, 0.012)
	# 고정 눈금과 캐리지 포인터는 단독 이동·회전을 읽는 기준선이다.
	Kit.rounded_box(self, "TravelScale", Vector3(0.84, 0.069, 0.025), Vector3(0, 4.115, -0.662), frame, 0.008)
	for i in range(-4, 5):
		var tick_height := 0.027 if i % 2 == 0 else 0.015
		Kit.box(self, "IndexTick", Vector3(0.009, tick_height, 0.008), Vector3(i * 0.084, 4.125, -0.645), metal)
	_travel_index = Kit.box(self, "TravelPointer", Vector3(0.029, 0.048, 0.017), Vector3(0, 4.092, -0.637), metal)
	var tray := Node3D.new()
	tray.name = "ReturnTray"
	tray.position = Vector3(0, 1.249 - DECK_DROP, 0.56)
	tray.rotation.x = 0.068
	add_child(tray)
	Kit.rounded_box(tray, "RecessedLip", Vector3(1.73, 0.026, 0.42), Vector3.ZERO, frame, 0.012)
	Kit.rounded_box(tray, "RubberBed", Vector3(1.67, 0.012, 0.36), Vector3(0, 0.014, 0), trim, 0.005)
	for i in range(-3, 4):
		Kit.box(tray, "GripRib", Vector3(1.59, 0.008, 0.009), Vector3(0, 0.022, i * 0.044), frame)
	_build_readout(trim, frame, metal)
	# [2026-12-09 사용자 "머신 DARTY 글이 위가 잘렸다"] 예전 명판(가운데 4.343m · 글자 면 z −0.420)은 위 LED 머리(15° 숙임)의
	# 아래 앞 모서리(4.338m · z −0.333)보다 높고 뒤에 있어서 글자 윗부분이 통째로 머리 몸통에 가려졌다.
	# 지금은 명판 윗변을 그 모서리 아래(4.33m)로 내리고 앞면을 모서리와 같은 깊이(z −0.335)로 당겨, 아래에서 올려다봐도
	# 가리는 것이 없다. 글자도 조금 키웠다(0.00135 → 0.0016). 작업등은 명판 바로 아래로 옮겼다.
	Kit.rounded_box(self, "MarqueeFrame", Vector3(2.16, 0.15, 0.17), Vector3(0, 4.255, -0.42), trim, 0.035)
	var brand := Kit.label(self, "Marquee", "DARTY", Vector3(0, 4.255, -0.331), 64, Color("ffe6ad"), 0.0016)
	brand.shaded = false
	# 기존 명판 바로 위에 돌출된 별도 모듈을 단다. 상단은 펍 천장(4.8m) 아래다.
	var cap := Kit.rounded_box(self, "ScoreHeader", Vector3(2.37, 0.419, 0.23), Vector3(0, 4.57, -0.39), metal, 0.035, 3)
	cap.rotation.x = deg_to_rad(HEADER_TILT_DEGREES)
	Kit.rounded_box(cap, "Gasket", Vector3(2.30, 0.397, 0.035), Vector3(0, 0, 0.119), trim, 0.02, 2)
	header.mount(cap, Vector3(0, 0, 0.14), Vector2(2.24, 0.373))
	Kit.rounded_box(self, "TaskLight", Vector3(1.15, 0.035, 0.056), Vector3(0, 4.16, -0.40), lamp, 0.016)


func set_travel(offset_x: float) -> void:
	_travel_index.position.x = offset_x


func _build_readout(trim: Material, frame: Material, metal: Material) -> void:
	var console := Node3D.new()
	console.name = "Readout"
	console.position = Vector3(0, 0.998 - DECK_DROP, 1.037)
	console.rotation.x = -0.452
	add_child(console)
	Kit.rounded_box(console, "Bezel", Vector3(1.92, 0.353, 0.065), Vector3.ZERO, metal, 0.030)
	Kit.rounded_box(console, "Seal", Vector3(1.85, 0.306, 0.041), Vector3(0, 0, 0.033), frame, 0.020)
	Kit.rounded_box(console, "SmokedGlass", Vector3(1.77, 0.257, 0.021), Vector3(0, 0, 0.052), trim, 0.010)
	# 유리 바로 앞(0.0625m 면 + 1.5mm)에 남은 다트 창을 붙인다. 판 비율 = Counter.SIZE 비율.
	counter.mount(console, Vector3(0, 0, 0.064), Vector2(1.70, 0.2214))


## 양 측판과 전후면에 길이 방향 나뭇결을 입힌다.
func _profile(title: String, path: PackedVector2Array, wood: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(path)
	for side: float in [-1.0, 1.0]:
		for i in range(0, tris.size(), 3):
			var a := path[tris[i]]
			var b := path[tris[i + 1]]
			var c := path[tris[i + 2]]
			var outward := (c - a).cross(b - a) * side > 0.0
			for j: int in [0, 1, 2] if outward else [2, 1, 0]:
				var p := path[tris[i + j]]
				surface.set_uv(Vector2((p.y - BACK) / (KICK_FRONT - BACK), 1.0 - p.x / TOP))
				surface.set_normal(Vector3.RIGHT * side)
				surface.add_vertex(Vector3(side * HALF_WIDTH, p.x, p.y))
	Kit.mesh_node(self, title, surface.commit(), Vector3.ZERO, wood)
	var edge := SurfaceTool.new()
	edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(path.size()):
		var a := path[i]
		var b := path[(i + 1) % path.size()]
		var n := Vector3(0, a.y - b.y, b.x - a.x).normalized()
		var p := Vector3(-HALF_WIDTH, a.x, a.y)
		var q := Vector3(HALF_WIDTH, a.x, a.y)
		var r := Vector3(HALF_WIDTH, b.x, b.y)
		var s := Vector3(-HALF_WIDTH, b.x, b.y)
		for v: Vector3 in [q, p, s, q, s, r]:
			edge.set_normal(n)
			edge.set_uv(Vector2((v.x + HALF_WIDTH) / (HALF_WIDTH * 2.0), 1.0 - v.y / TOP))
			edge.add_vertex(v)
	Kit.mesh_node(self, "CabinetFrame", edge.commit(), Vector3.ZERO, wood)
