extends Node3D
## [2026-12-26] 카드를 쓰는 순간의 부피 있는 연기와 쏟아지는 물(game/match/cast/ 가 쓴다).
## 그림을 붙인 판이 아니라 입체 덩어리라서 방 조명을 받고, 몸 앞뒤로 가려지고, 바닥에 닿는다.
## 쓰는 법: lively() 를 먼저 보고 → make(부모).smoke(…) · smoke_ring(…) · splat(…) … 조각이 모두 사라지면 스스로 지워진다.
## 좌표는 부모 기준이다. unit = 크기 배율(방 안 1.0 · 내 손패 화면 0.2).

const Preferences = preload("res://ui/player_preferences.gd")
const SMOKE: Shader = preload("res://art/fx/puff_smoke.gdshader")
const PAINT: Shader = preload("res://art/fx/paint_splat.gdshader")
const CREAM := Color("fff3d6")
const GRAVITY: float = 9.8
const RING_PUFFS: int = 11
## 얼룩 그림 가짓수와 크기(px).
const BLOTS: int = 2
const BLOT_SIZE: int = 64

static var _looks: Dictionary = {}
static var _meshes: Dictionary = {}
static var _warmed: int = 0

var unit: float = 1.0
## 바닥 높이(부모 기준). 방울이 여기 닿으면 얼룩이 된다. 내 손패 화면에는 바닥이 없다.
var floor_y: float = -INF
var dice := RandomNumberGenerator.new()
var _parts: Array[Dictionary] = []


## 설정에서 효과를 껐거나 움직임을 줄였으면 false — 연기 · 물 · 번쩍임을 뿌리지 않는다.
static func lively() -> bool:
	return Preferences.visual_effects and not Preferences.reduced_motion


static func make(host: Node, scale_to: float = 1.0) -> Node3D:
	var fx: Node3D = (load("res://art/fx/cast_fx.gd") as GDScript).new()
	fx.name = "CastFx"
	fx.unit = scale_to
	if scale_to >= 0.99: fx.floor_y = 0.02
	fx.dice.randomize()
	host.add_child(fx)
	return fx


## 연기 · 물 · 방울 셰이더와 얼룩 그림을 미리 만든다(app/asset_warmup.gd). 한 번에 하나, 남은 것이 있으면 true.
## 셰이더는 방 아래 안 보이는 곳에 한 번 뿌려 둔다 — 안 하면 카드를 처음 쓰는 순간 화면이 멈춘다.
static func prewarm_step(host: Node) -> bool:
	if host == null or not host.is_inside_tree() or _warmed >= BLOTS + 3:
		return false
	var below := Vector3(0.0, -80.0, 0.0)
	match _warmed - BLOTS:
		0: make(host).smoke(below, 1, 0.1, 0.0, CREAM)
		1: make(host).splat(below, 0.1, CREAM, 0.4)
		2:
			var wet: Node3D = make(host)
			wet.floor_y = -INF
			wet.drops(below, 1, 0.1, 0.0, CREAM, Vector3.ZERO)
			wet.stain(below, 0.1, CREAM, 0.4)
		_: _blot(_warmed)
	_warmed += 1
	return true


func _process(delta: float) -> void:
	for index in range(_parts.size() - 1, -1, -1):
		var part: Dictionary = _parts[index]
		part.age = float(part.age) + delta
		if float(part.age) >= float(part.life) or not is_instance_valid(part.node):
			if is_instance_valid(part.node): part.node.queue_free()
			_parts.remove_at(index)
		elif float(part.age) >= 0.0:
			(part.node as Node3D).visible = true
			(part.step as Callable).call(part, delta)
	if _parts.is_empty(): queue_free()


## 조각 하나를 넣는다. step(part, delta) 가 매 프레임 자리와 크기를 정한다 · wait = 늦게 나오는 시간(초).
func _add(node: Node3D, life: float, step: Callable, more: Dictionary = {}, wait: float = 0.0) -> void:
	add_child(node)
	node.visible = wait <= 0.0
	var part: Dictionary = {"node": node, "age": -wait, "life": life, "step": step}
	part.merge(more)
	_parts.append(part)
	if wait <= 0.0: step.call(part, 0.0)


func _lump(mesh: Mesh, shader: Shader, color: Color, shade: float) -> MeshInstance3D:
	if not _looks.has(shader):
		var paint := ShaderMaterial.new()
		paint.shader = shader
		_looks[shader] = paint
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _looks[shader]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_instance_shader_parameter("tone", color)
	# 그늘은 검게 하지 않고 색을 조금 돌려 진하게.
	node.set_instance_shader_parameter("shade", Color.from_hsv(fposmod(color.h - 0.035, 1.0), clampf(color.s * 1.12 + 0.10, 0.0, 1.0), color.v * (1.0 - shade)))
	node.set_instance_shader_parameter("seed", dice.randf() * 40.0)
	return node


static func _ball(sides: int, rings: int) -> Mesh:
	if not _meshes.has(sides):
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = sides
		ball.rings = rings
		_meshes[sides] = ball
	return _meshes[sides]


## 0 → 1 로 커지며 살짝 넘쳤다 돌아온다.
static func _swell(u: float, over: float = 1.7) -> float:
	var k: float = clampf(u, 0.0, 1.0) - 1.0
	return 1.0 + (over + 1.0) * k * k * k + over * k * k


func _any_way(lift: float) -> Vector3:
	var z: float = dice.randf_range(-1.0, 1.0)
	var a: float = dice.randf() * TAU
	return (Vector3(cos(a) * sqrt(1.0 - z * z), z, sin(a) * sqrt(1.0 - z * z)) + Vector3.UP * lift).normalized()


func _any_turn() -> Basis:
	return Basis.from_euler(Vector3(dice.randf(), dice.randf(), dice.randf()) * TAU)


# ─────────────── 연기 ───────────────

## 펑: 덩어리들이 at 에서 밀려나며 순식간에 부풀고, 떠오르며 쪼그라들어 사라진다.
## push = 한쪽으로 미는 빠르기 · flat = 1 이면 바닥에 깔려 옆으로 퍼진다 · around = 이 틀의 둘레(x 오른쪽 · y 위)로만 퍼진다(카드 앞을 비운다).
func smoke(at: Vector3, count: int, size: float, force: float, color: Color, push := Vector3.ZERO, flat: float = 0.0, life: float = 0.62, around: Variant = null) -> void:
	for index in range(count):
		var node := _lump(_ball(36, 18), SMOKE, color if index % 3 != 2 else color.lerp(CREAM, 0.55), 0.42)
		var a: float = TAU * (index + dice.randf_range(-0.25, 0.25)) / count
		var way: Vector3 = _any_way(0.25)
		if around is Basis:
			way = (around.x * cos(a) + around.y * sin(a) - around.z * dice.randf_range(0.10, 0.45)).normalized()
		elif flat > 0.0:
			way = way.lerp(Vector3(cos(a), 0.16, sin(a)), flat).normalized()
		var big: float = size * dice.randf_range(0.66, 1.15) * unit
		_add(node, life * dice.randf_range(0.80, 1.15), _step_smoke, {"at": at + way * big * 0.35, "speed": (way * force * dice.randf_range(0.8, 1.15) + push) * unit,
			"size": big, "turn": _any_turn(), "spin": dice.randf_range(-1.2, 1.2)}, dice.randf_range(0.0, 0.02))


## 도넛 연기: 가는 방향(way)을 축으로 벌어지는 고리.
func smoke_ring(at: Vector3, way: Vector3, radius: float, color: Color) -> void:
	var facing: Basis = Basis.looking_at(way, Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT)
	for index in range(RING_PUFFS):
		var a: float = TAU * index / RING_PUFFS
		var out: Vector3 = facing * Vector3(cos(a), sin(a), 0.0)
		_add(_lump(_ball(36, 18), SMOKE, color, 0.42), 0.42, _step_smoke, {"at": at + out * radius * 0.35 * unit, "speed": (out * radius * 7.0 - way.normalized() * 0.5) * unit,
			"size": radius * 0.36 * unit * dice.randf_range(0.85, 1.15), "turn": _any_turn(), "spin": 0.0})


func _step_smoke(part: Dictionary, delta: float) -> void:
	part.speed = (part.speed as Vector3) * exp(-7.5 * delta) + Vector3.UP * (1.1 * unit * delta)
	part.at = (part.at as Vector3) + (part.speed as Vector3) * delta
	part.turn = Basis(Vector3.BACK, float(part.spin) * delta) * (part.turn as Basis)
	var size: float = float(part.size) * _swell(float(part.age) / 0.13, 1.6) * (1.0 - pow(smoothstep(0.30, 1.0, float(part.age) / float(part.life)), 1.4))
	(part.node as Node3D).transform = Transform3D((part.turn as Basis).orthonormalized().scaled(Vector3.ONE * maxf(size, 0.0005)), part.at)


## 짧은 빛: 방 벽과 몸에 색이 비친다.
func flash(at: Vector3, color: Color, energy: float, reach: float, seconds: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = color.lerp(Color.WHITE, 0.25)
	lamp.omni_range = reach
	lamp.position = at
	_add(lamp, seconds, func(part: Dictionary, _delta: float) -> void:
		var u: float = float(part.age) / seconds
		lamp.light_energy = energy * smoothstep(0.0, 0.08, u) * pow(1.0 - u, 1.6))


# ─────────────── 쏟아지는 물(먹물 · 커피) ───────────────

## 한 덩어리로 터져 줄기를 뻗었다가 쪼그라든다.
func splat(at: Vector3, size: float, color: Color, life: float) -> void:
	var node := _lump(_ball(96, 54), PAINT, color, 0.36)
	var turn: Basis = _any_turn()
	_add(node, life, func(part: Dictionary, _delta: float) -> void:
		var u: float = float(part.age) / life
		var open: float = 1.0 - pow(1.0 - clampf(u * 2.6, 0.0, 1.0), 3.0)
		node.transform = Transform3D(turn.scaled(Vector3.ONE * size * unit * lerpf(0.35, 1.0, open) * (1.0 - 0.85 * smoothstep(0.55, 1.0, u))), at + Vector3.DOWN * 0.10 * unit * u * u)
		node.set_instance_shader_parameter("reach", open * (1.0 - 0.8 * smoothstep(0.5, 1.0, u))))


## 방울: 날아가는 쪽으로 늘어났다가 바닥에 닿으면 얼룩을 남긴다.
func drops(at: Vector3, count: int, size: float, force: float, color: Color, push: Vector3) -> void:
	for index in range(count):
		var node := MeshInstance3D.new()
		node.mesh = _ball(14, 8)
		node.material_override = _wet(color if index % 5 != 4 else color.lerp(CREAM, 0.6))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var way: Vector3 = _any_way(0.5)
		_add(node, 1.1, _step_drop, {"at": at + way * 0.12 * unit, "speed": (way * force * dice.randf_range(0.5, 1.3) + push) * unit,
			"size": size * dice.randf_range(0.45, 1.25) * unit, "color": color, "stains": index % 2 == 0})


func _step_drop(part: Dictionary, delta: float) -> void:
	part.speed = (part.speed as Vector3) * exp(-0.8 * delta) + Vector3.DOWN * (GRAVITY * unit * delta)
	part.at = (part.at as Vector3) + (part.speed as Vector3) * delta
	var speed: Vector3 = part.speed
	var pull: float = clampf(speed.length() / unit * 0.16, 0.0, 1.1)
	var size: float = float(part.size) * (1.0 - smoothstep(0.75, 1.0, float(part.age) / float(part.life)))
	var along: Vector3 = speed.normalized() if speed.length() > 0.001 else Vector3.UP
	var side: Vector3 = _side_of(along)
	(part.node as Node3D).transform = Transform3D(Basis(side * size * (1.0 - 0.28 * pull), along * size * (1.0 + pull), side.cross(along) * size * (1.0 - 0.28 * pull)), part.at)
	if (part.at as Vector3).y <= floor_y:
		if bool(part.stains): stain(Vector3(part.at.x, floor_y, part.at.z), float(part.size) * dice.randf_range(3.2, 5.0), part.color)
		part.age = part.life


static func _wet(color: Color) -> StandardMaterial3D:
	if not _looks.has(color):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = color
		paint.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		paint.roughness = 0.22
		paint.emission_enabled = true
		paint.emission = color
		paint.emission_energy_multiplier = 0.22
		_looks[color] = paint
	return _looks[color]


## 얼룩: 바닥이든 옷이든 그 겉면에 칠해진다. wearer 를 주면 그 사람을 따라 움직인다 · way = 칠하는 방향.
func stain(at: Vector3, size: float, color: Color, life: float = 2.6, wearer: Node3D = null, way := Vector3.DOWN) -> void:
	var node := Decal.new()
	node.texture_albedo = _blot(dice.randi() % BLOTS)
	node.modulate = color
	node.size = Vector3(size * 2.0, 0.16 if wearer == null else 0.5, size * 2.0)
	node.upper_fade = 0.02
	node.lower_fade = 0.02
	node.normal_fade = 0.35 if wearer == null else 0.0
	var up: Vector3 = -way.normalized()
	var side: Vector3 = _side_of(up).rotated(up, dice.randf() * TAU)
	_add(node, life, func(part: Dictionary, _delta: float) -> void:
		var k: float = _swell(float(part.age) / 0.10, 1.2)
		node.size = Vector3(size * 2.0 * k, node.size.y, size * 2.0 * k)
		node.modulate.a = 1.0 - smoothstep(0.72, 1.0, float(part.age) / life))
	node.transform = Transform3D(Basis(side, up, side.cross(up)), at)
	if wearer != null: node.reparent(wearer)


static func _side_of(along: Vector3) -> Vector3:
	return along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.BACK).normalized()


static func _blot(index: int) -> Texture2D:
	var key: String = "blot%d" % index
	if not _looks.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 40 + index
		var tips: Array[Vector2] = []
		var ends := PackedFloat32Array()
		for k in range(11):
			tips.append(Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.45, 0.92))
			ends.append(rng.randf_range(0.05, 0.12))
		var image := Image.create(BLOT_SIZE, BLOT_SIZE, true, Image.FORMAT_RGBA8)
		var middle: float = (BLOT_SIZE - 1) * 0.5
		for y in range(BLOT_SIZE):
			for x in range(BLOT_SIZE):
				var p: Vector2 = Vector2(x - middle, y - middle) / (BLOT_SIZE * 0.5)
				var d: float = p.length() - 0.40 - 0.05 * sin(p.angle() * 3.0 + index)
				for k in range(tips.size()):
					var tip: Vector2 = tips[k]
					var t: float = clampf(p.dot(tip) / tip.length_squared(), 0.0, 1.0)
					d = minf(d, minf(p.distance_to(tip * t) - 0.05 * (1.0 - t * 0.7), p.distance_to(tip) - ends[k]))
				image.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(0.5 - d * BLOT_SIZE * 0.25, 0.0, 1.0)))
		image.generate_mipmaps()
		_looks[key] = ImageTexture.create_from_image(image)
	return _looks[key]
