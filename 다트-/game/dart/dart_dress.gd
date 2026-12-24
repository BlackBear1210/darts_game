extends Node3D
## [부품] 카드가 걸린 다트의 겉모습(2026-12-19 사용자 "카드들도 시각적으로 모션이나 효과로 보여줄 수 있게").
## DartView.wear() 가 다트 Visual 아래에 붙인다 → 남이 보는 손 · 내 1인칭 손 · 날아가는 다트 · 꽂힌 다트가 모두 같은 모습이다.
## 보이기만 한다. 판정은 방장이 따로 계산한다(MatchController._solve).
##
##   power  힘 증가      촉에 불이 붙는다(들고 있으면 횃불처럼 위로, 날아가면 별똥별처럼 뒤로)
##   heavy  무게 추가    쇠 추가 매달린다
##   wind   바람         회오리와 나뭇잎이 감아 돈다
##   triple 트리플 다트  세 자루를 부챗살로 쥔다(날아갈 때는 다트가 정말 세 개다)
##   pierce 관통         촉이 드릴로 바뀌어 돈다
##   rubber 고무         촉에 분홍 고무공
##   repeat 좌표 고정    촉에 말굽자석
##   card   카드 던지기  다트 대신 카드 한 장(꺼내 든 동안 오른손에 — held_look)
##   dynamite 강제 발사  다이너마이트 세 자루가 묶이고 심지가 타들어 간다(남은 시간 = fuse)
##   large  크기 증가    몸매만 바뀐다(dart.gd GIANT)
## class_name 을 만들지 않는다 — preload 로 부른다.

const Clay = preload("res://art/characters/outfit_clay.gd")
const BurstFx = preload("res://art/fx/burst_fx.gd")
const Sfx = preload("res://art/audio/sfx.gd")
const RoundKit = preload("res://art/pub/round_kit.gd")
const CardCatalog = preload("res://game/card_round/rules/card_catalog.gd")

const STEEL := Color("aab4bd")
const DARK_STEEL := Color("59636d")
const IRON := Color("343b42")
const PINK := Color("ff6f9c")
const RED := Color("e0402f")
const CREAM := Color("fff6e3")
const AIR := Color(0.93, 0.98, 1.0, 0.75)
const LEAF := Color("7fb069")
## 회오리 · 드릴이 도는 빠르기(바퀴/초): 손에 들었을 때 · 날아갈 때.
const SPIN_HELD: float = 0.9
const SPIN_FLYING: float = 4.5
## 트리플 다트를 쥔 부챗살 각(도).
const FAN_ANGLE: float = 13.0
## 촉에 붙는 것(드릴 · 공 · 자석)은 손에 가리지 않게 더 키운다.
const FRONT_BULK: float = 1.45
## 불꽃: 끝이 뾰족한 물방울을 셰이더가 일렁이게 한다. 겉불(주황 · 빨강) 안에 속불(노랑)이 들어 있다.
const FIRE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix, fog_disabled;
uniform float power = 1.0;
uniform float seed = 0.0;
uniform vec4 low : source_color = vec4(1.0, 0.55, 0.10, 1.0);
uniform vec4 high : source_color = vec4(0.88, 0.20, 0.05, 1.0);
varying float along;
void vertex() {
	along = UV.y;
	float wave = along * along;
	VERTEX.x += sin(TIME * 15.0 + along * 7.0 + seed) * 0.011 * wave;
	VERTEX.y += cos(TIME * 12.0 + along * 6.0 + seed * 1.7) * 0.011 * wave;
	VERTEX.z += sin(TIME * 21.0 + seed) * 0.012 * wave;
}
void fragment() {
	ALBEDO = mix(low.rgb, high.rgb, smoothstep(0.15, 0.85, along));
	float lick = sin(UV.x * 18.85 + TIME * 8.0 + seed) * 0.07;
	ALPHA = (1.0 - smoothstep(0.80 + lick, 0.98, along)) * 0.94 * power;
}
"""

## 심지: 토막 수 · 다 타는 시간(초, MatchController.FUSE_SECONDS 와 같다).
const FUSE_BITS: int = 9
const FUSE_SECONDS: float = 3.0

## 지금 던지는 사람의 심지가 타고 남은 시간(초). −1 = 아직 안 탄다. GameView 가 매 프레임 넣는다(던지는 사람은 늘 한 명이다).
static var fuse: float = -1.0
static var _meshes: Dictionary = {}
static var _fire_shader: Shader

## 앞부분(촉 뿌리) · 가운데(쥐는 자리) · 뒤(깃 가운데)의 z — 큰 다트는 자리가 다르다(dart.gd 가 넣는다).
var front: float = 0.02
var grip: float = 0.045
var tail: float = 0.135
## 부품 배율(큰 다트면 조금 크게).
var bulk: float = 1.0
## 날아가는 중인가(더 빨리 돌고 불꽃이 길어진다) · 멈췄는가(꽂힌 다트).
var flying: bool = false
var still: bool = false
var _spinner: Node3D
var _drill: Node3D
var _weight: Node3D
var _fire: Array[MeshInstance3D] = []
var _torch: Node3D
var _fire_power: float = 1.0
var _dynamite: Node3D
var _spark: MeshInstance3D
var _fuse_bits: Array[MeshInstance3D] = []
var _clock: float = 0.0


## 선수 카드 상태(MatchPlayer.card_effects)나 날아가는 다트 한 발에서 겉모습 목록을 뽑는다.
static func look(effects: Dictionary) -> Dictionary:
	var out := {}
	for pair: Array in [["power", "power"], ["triple", "triple"], ["pierce", "pierce"], ["rubber", "rubber"],
			["repeat", "repeat"], ["large", "large"], ["hot_potato", "dynamite"]]:
		if bool(effects.get(pair[0], false)):
			out[pair[1]] = true
	if absf(float(effects.get("drop", 0.0))) > 0.001:
		out["heavy"] = true
	if absf(float(effects.get("push", 0.0))) > 0.001:
		out["wind"] = true
	return out


## 손에 든 것의 겉모습. "카드 던지기"를 꺼내 들었으면 다트 대신 그 카드를 던질 자세로 든다(클릭하면 그대로 날아간다).
static func held_look(player: MatchPlayer) -> Dictionary:
	return {"card": true} if holds_throw_card(player) else look(player.card_effects)


## 지금 "카드 던지기" 카드를 꺼내 들고 있는가.
static func holds_throw_card(player: MatchPlayer) -> bool:
	return player != null and player.pending_card >= 0 and player.pending_card < CardCatalog.count() \
		and str(CardCatalog.card(player.pending_card).effect) == "card_throw"


func build(parts: Dictionary, twins: Callable) -> void:
	if parts.has("card"):
		_add(_mesh("card", _make_card), Vector3(0.0, 0.0, grip)).scale = Vector3.ONE
		return
	if parts.has("pierce"):
		_drill = _add(_mesh("drill", _make_drill), Vector3(0.0, 0.0, front), FRONT_BULK)
	if parts.has("rubber"):
		_add(_mesh("rubber", _make_rubber), Vector3(0.0, 0.0, front - 0.004), FRONT_BULK)
	if parts.has("repeat"):
		_add(_mesh("magnet", _make_magnet), Vector3(0.0, 0.0, front - 0.006), FRONT_BULK)
	if parts.has("heavy"):
		_weight = _add(_mesh("weight", _make_weight), Vector3(0.0, 0.0, front - 0.008))
	if parts.has("wind"):
		_spinner = _add(_mesh("swirl", _make_swirl), Vector3(0.0, 0.0, tail - 0.015 * bulk))
		_spinner.name = "DartAirSwirl"
	if parts.has("power"):
		_add_fire()
	if parts.has("dynamite"):
		_add_dynamite()
	if parts.has("triple"):
		for side: float in [-1.0, 1.0]:
			var twin: Node3D = twins.call()
			twin.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(FAN_ANGLE) * side), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -grip))
			var holder := Node3D.new()
			holder.position = Vector3(0.0, 0.0, grip)
			add_child(holder)
			holder.add_child(twin)
	set_process(_drill != null or _spinner != null or _weight != null or _dynamite != null or not _fire.is_empty())


func _process(delta: float) -> void:
	_clock += delta
	if _dynamite != null: _burn_fuse()
	if still:
		_fire_power = move_toward(_fire_power, 0.0, delta * 3.0)
		for flame in _fire:
			_set_fire(flame, _fire_power)
		if _spinner != null:
			_spinner.scale = Vector3.ONE * bulk * maxf(0.001, _fire_power)
			_spinner.rotate_object_local(Vector3.BACK, delta * TAU * SPIN_FLYING * _fire_power)
		if _fire_power <= 0.0:
			for flame in _fire: flame.hide()
			if _spinner != null: _spinner.hide()
			set_process(false)
		return
	if _torch != null:
		# 들고 있으면 불꽃이 위로 오르고, 날아가면 뒤로 눕는다.
		var up: Vector3 = Vector3.BACK if flying else (global_basis.orthonormalized().inverse() * Vector3.UP).normalized()
		var now: Vector3 = _torch.basis.z.normalized()
		if now.distance_to(up) > 0.01 and now.dot(up) > -0.99:
			_torch.basis = Basis(Quaternion(now, now.slerp(up, minf(1.0, delta * (14.0 if flying else 8.0))).normalized())) * _torch.basis
	var turn: float = delta * TAU * (SPIN_FLYING if flying else SPIN_HELD)
	if _spinner != null:
		_spinner.rotate_object_local(Vector3.BACK, turn)
	if _drill != null:
		_drill.rotate_object_local(Vector3.BACK, turn * 1.6)
	if _weight != null:
		# 추는 늘 아래로 늘어진다 — 다트가 기울거나 돌아도 매달린 쪽은 아래다.
		var down: Vector3 = (global_basis.orthonormalized().inverse() * Vector3.DOWN)
		down.z *= 0.55
		if down.length() > 0.05:
			var swing: float = sin(_clock * 4.6) * (0.16 if flying else 0.07)
			var y: Vector3 = -down.normalized()
			var x: Vector3 = y.cross(Vector3.BACK)
			if x.length() > 0.05:
				_weight.basis = Basis(x.normalized(), y, x.normalized().cross(y)) * Basis(Vector3.RIGHT, swing)
				_weight.scale = Vector3.ONE * bulk


func _add(mesh: Mesh, at: Vector3, grow: float = 1.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.scale = Vector3.ONE * bulk * grow
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _add_fire() -> void:
	if _fire_shader == null:
		_fire_shader = Shader.new()
		_fire_shader.code = FIRE_SHADER
	_torch = Node3D.new()
	_torch.name = "DartAirFire"
	_torch.position = Vector3(0.0, 0.0, 0.006)
	add_child(_torch)
	_torch.basis = Basis(Vector3.RIGHT, -PI / 2.0)
	# [크기, 시작 자리, 아래 색, 끝 색, 흔들림 씨앗] — 큰 겉불 · 옆 가닥 둘 · 노란 속불.
	for spec: Array in [[1.0, Vector3.ZERO, "ff8c1a", "d8330d", 0.0], [0.62, Vector3(0.009, 0.004, 0.004), "ff7a14", "c92a0c", 2.1],
			[0.56, Vector3(-0.009, -0.004, 0.006), "ff7a14", "c92a0c", 4.0], [0.60, Vector3(0.0, 0.0, 0.001), "fff0a8", "ffb52e", 1.0]]:
		var material := ShaderMaterial.new()
		material.shader = _fire_shader
		material.render_priority = 1 if spec[4] == 1.0 else 0
		material.set_shader_parameter("low", Color(spec[2]))
		material.set_shader_parameter("high", Color(spec[3]))
		material.set_shader_parameter("seed", spec[4])
		var flame := MeshInstance3D.new()
		flame.mesh = _mesh("flame", _make_flame)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.material_override = material
		flame.position = (spec[1] as Vector3) * bulk
		flame.set_meta("size", spec[0])
		_torch.add_child(flame)
		_fire.append(flame)
		_set_fire(flame, 1.0)


func _set_fire(flame: MeshInstance3D, power: float) -> void:
	var long: float = 2.4 if flying or still else 1.0
	flame.scale = Vector3(1.0, 1.0, long) * bulk * float(flame.get_meta("size")) * maxf(power, 0.001)
	(flame.material_override as ShaderMaterial).set_shader_parameter("power", power)


## 다이너마이트는 쥔 손가락 뒤, 다트 위쪽에 묶인다.
func _add_dynamite() -> void:
	_dynamite = _add(_mesh("dynamite", _make_dynamite), Vector3(0.0, 0.019 * bulk, lerpf(grip, tail, 0.48)))
	_dynamite.name = "Dynamite"
	for k in range(FUSE_BITS):
		var bit := MeshInstance3D.new()
		bit.mesh = _mesh("fuse_bit", _make_fuse_bit)
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var here: Vector3 = _fuse_path((k + 0.5) / FUSE_BITS)
		var ahead: Vector3 = _fuse_path((k + 1.0) / FUSE_BITS) - _fuse_path(float(k) / FUSE_BITS)
		bit.transform = Transform3D(Basis.looking_at(ahead.normalized(), Vector3.RIGHT), here)
		_dynamite.add_child(bit)
		_fuse_bits.append(bit)
	_spark = MeshInstance3D.new()
	_spark.mesh = _mesh("fuse_spark", _make_spark)
	_spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dynamite.add_child(_spark)
	_burn_fuse()


static func _make_fuse_bit() -> Mesh:
	var clay := Clay.new()
	clay.rod(Vector3(0.0, 0.0, -0.0032), Vector3(0.0, 0.0, 0.0032), 0.0017, CREAM)
	return clay.commit()


## 심지 모양(0 = 다이너마이트 쪽 · 1 = 끝). 뒤로 나와 위로 말린다.
static func _fuse_path(u: float) -> Vector3:
	return Vector3(0.010 * sin(u * 3.4), 0.006 + 0.040 * u * u, 0.026 + 0.026 * sin(u * 2.2))


func _burn_fuse() -> void:
	var left: float = clampf(fuse / FUSE_SECONDS, 0.0, 1.0) if fuse >= 0.0 else 1.0
	for k in range(_fuse_bits.size()):
		_fuse_bits[k].visible = float(k) / FUSE_BITS <= left
	# 막 터진 뒤 쉬는 동안(3초를 넘는 값)에는 아직 새 다이너마이트가 붙지 않았다.
	_dynamite.visible = fuse <= FUSE_SECONDS
	_spark.position = _fuse_path(left)
	_spark.rotation = Vector3(_clock * 23.0, _clock * 17.0, _clock * 29.0)
	_spark.scale = Vector3.ONE * (0.85 + 0.35 * sin(_clock * 47.0) + 0.35 * (1.0 - left))


## 손을 떠났다: 불꽃이 길어지고 회오리 · 드릴이 빨라진다.
func fly() -> void:
	flying = true
	for flame in _fire:
		_set_fire(flame, 1.0)


## 꽂혔다: 불과 회오리는 꺼지고 추 · 드릴 · 공은 그대로 남는다.
func land() -> void:
	flying = false
	still = true
	_drill = null
	_weight = null
	if _dynamite != null:
		# 제때 던진 다이너마이트는 과녁에서 작게 터지고 사라진다(점수는 그대로).
		BurstFx.spawn(get_tree().current_scene if get_tree().current_scene != null else get_tree().root, "sparks", _dynamite.global_position, Vector3.UP)
		Sfx.play_at(get_tree().root, "boom", _dynamite.global_position, -8.0, 1.5)
		_dynamite.hide()
		_dynamite = null
	set_process(_spinner != null or not _fire.is_empty())


## 특수 다트 장식 하나를 미리 빚는다(app/asset_warmup.gd — 그 다트를 처음 들 때 30ms 멈추던 것). 남은 것이 있으면 true.
static func prewarm_step() -> bool:
	for piece: Array in [["card", _make_card], ["drill", _make_drill], ["rubber", _make_rubber], ["magnet", _make_magnet], ["weight", _make_weight],
			["swirl", _make_swirl], ["flame", _make_flame], ["dynamite", _make_dynamite], ["fuse_bit", _make_fuse_bit], ["fuse_spark", _make_spark]]:
		if not _meshes.has(piece[0]):
			_mesh(piece[0], piece[1])
			return true
	return false


static func _mesh(key: String, maker: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = maker.call()
	return _meshes[key]


## 다트 축(앞 = −Z)으로 눕힌 돌림 모양. 프로필 y 가 커질수록 뒤(+Z)로 간다.
static func _along() -> Basis:
	return Basis(Vector3.RIGHT, PI / 2.0)


static func _make_flame() -> Mesh:
	var profile := PackedVector2Array([Vector2(0.0, -0.016), Vector2(0.010, -0.010), Vector2(0.0165, 0.004), Vector2(0.0170, 0.018),
		Vector2(0.0125, 0.036), Vector2(0.0065, 0.054), Vector2(0.0, 0.072)])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides: int = 12
	for row in range(profile.size()):
		for k in range(sides + 1):
			var a: float = TAU * k / sides
			var slope: Vector2 = profile[mini(row + 1, profile.size() - 1)] - profile[maxi(row - 1, 0)]
			surface.set_uv(Vector2(float(k) / sides, float(row) / (profile.size() - 1)))
			surface.set_normal(Vector3(cos(a) * slope.y, sin(a) * slope.y, -slope.x).normalized())
			surface.add_vertex(Vector3(cos(a) * profile[row].x, sin(a) * profile[row].x, profile[row].y))
	for row in range(profile.size() - 1):
		for k in range(sides):
			var i: int = row * (sides + 1) + k
			for index: int in [i, i + 1, i + sides + 1, i + 1, i + sides + 2, i + sides + 1]:
				surface.add_index(index)
	return surface.commit()


## 드릴: 원뿔에 나사 홈이 감긴다.
static func _make_drill() -> Mesh:
	var clay := Clay.new()
	var at := Transform3D(_along(), Vector3.ZERO)
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.046), Vector2(0.0015, -0.044), Vector2(0.0105, -0.002), Vector2(0.0105, 0.004), Vector2(0.0068, 0.008), Vector2(0.0, 0.008)]),
		at, STEEL, Clay.METAL, 18)
	var thread := PackedVector3Array()
	var width: Array = []
	for k in range(43):
		var t: float = k / 42.0
		var a: float = t * TAU * 3.2
		var r: float = lerpf(0.0108, 0.0016, t)
		thread.append(Vector3(cos(a) * r, sin(a) * r, lerpf(0.0, -0.043, t)))
		width.append(lerpf(0.0023, 0.0007, t))
	clay.tube(thread, width, DARK_STEEL, Clay.METAL, false, 6)
	clay.lathe(PackedVector2Array([Vector2(0.0, 0.004), Vector2(0.0118, 0.004), Vector2(0.0126, 0.0065), Vector2(0.0118, 0.009), Vector2(0.0, 0.009)]), at, Color("e8a33d"), Clay.METAL, 18)
	return clay.commit()


## 다이너마이트 세 자루를 검은 끈으로 묶었다.
static func _make_dynamite() -> Mesh:
	var clay := Clay.new()
	for at: Vector2 in [Vector2(-0.0098, 0.0), Vector2(0.0098, 0.0), Vector2(0.0, 0.0165)]:
		var side := Transform3D(_along(), Vector3(at.x, at.y, 0.0))
		clay.lathe(PackedVector2Array([Vector2(0.0, -0.030), Vector2(0.0082, -0.030), Vector2(0.0095, -0.0285), Vector2(0.0095, 0.0285), Vector2(0.0082, 0.030), Vector2(0.0, 0.030)]), side, Color("c9372c"), Clay.MATTE, 14)
		for end: float in [-0.0302, 0.0302]:
			clay.lathe(PackedVector2Array([Vector2(0.0, end - 0.0006), Vector2(0.0066, end - 0.0006), Vector2(0.0066, end + 0.0006), Vector2(0.0, end + 0.0006)]), side, Color("f0d9b0"), Clay.MATTE, 14)
	for z: float in [-0.015, 0.015]:
		var strap := PackedVector3Array()
		for at: Vector3 in [Vector3(-0.0098, 0.0, 205.0), Vector3(-0.0098, 0.0, 250.0), Vector3(0.0098, 0.0, 290.0), Vector3(0.0098, 0.0, 335.0), Vector3(0.0098, 0.0, 30.0), Vector3(0.0, 0.0165, 30.0), Vector3(0.0, 0.0165, 90.0), Vector3(0.0, 0.0165, 150.0), Vector3(-0.0098, 0.0, 150.0)]:
			var a: float = deg_to_rad(at.z)
			strap.append(Vector3(at.x + cos(a) * 0.0100, at.y + sin(a) * 0.0100, z))
		clay.tube(strap, [0.0022], Color("2a2320"), Clay.MATTE, true, 6, Vector2.ONE, Vector3.BACK)
	return clay.commit()


## 심지 끝 불꽃: 가는 뿔이 사방으로 뻗은 별.
static func _make_spark() -> Mesh:
	var clay := Clay.new()
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD, Vector3(1, 1, 1), Vector3(-1, 1, -1), Vector3(1, -1, -1), Vector3(-1, -1, 1)]:
		var tip: Vector3 = way.normalized() * (0.015 if way.length() < 1.1 else 0.010)
		clay.tube(PackedVector3Array([Vector3.ZERO, tip * 0.5, tip]), [0.0032, 0.0016, 0.0002], Color("ffd23e") if way.length() < 1.1 else Color("ff8a24"), Clay.GLOW, false, 5)
	clay.ball(Vector3.ZERO, Vector3.ONE * 0.0048, Color("fff6cf"), Clay.GLOW)
	return clay.commit()


static func _make_rubber() -> Mesh:
	var clay := Clay.new()
	clay.ball(Vector3(0.0, 0.0, -0.012), Vector3(0.0150, 0.0150, 0.0145), PINK, Clay.SHINY)
	# 고무 이음줄 한 바퀴와 하이라이트.
	var seam := PackedVector3Array()
	for k in range(20):
		var a: float = TAU * k / 20.0
		seam.append(Vector3(cos(a) * 0.0149, sin(a) * 0.0149, -0.012))
	clay.tube(seam, [0.0011], Color("ffb3ca"), Clay.SHINY, true, 6)
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.002), Vector2(0.0080, -0.002), Vector2(0.0072, 0.006), Vector2(0.0, 0.006)]), Transform3D(_along(), Vector3.ZERO), Color("d94f7c"), Clay.SHINY, 14)
	return clay.commit()


## 말굽자석: 벌린 쪽이 앞을 본다.
static func _make_magnet() -> Mesh:
	var clay := Clay.new()
	var bow := PackedVector3Array()
	for k in range(13):
		var a: float = PI * k / 12.0
		bow.append(Vector3(cos(a) * 0.0125, 0.0, -0.006 + sin(a) * 0.0115))
	clay.tube(PackedVector3Array([Vector3(0.0125, 0.0, -0.016)]) + bow + PackedVector3Array([Vector3(-0.0125, 0.0, -0.016)]), [0.0048], RED, Clay.SHINY, false, 12)
	for side: float in [-1.0, 1.0]:
		clay.rod(Vector3(0.0125 * side, 0.0, -0.015), Vector3(0.0125 * side, 0.0, -0.026), 0.0054, CREAM, Clay.SHINY)
	return clay.commit()


## 쇠 추: 고리와 짧은 줄에 매달린 케틀벨. 위(+Y)가 다트 쪽이다.
static func _make_weight() -> Mesh:
	var clay := Clay.new()
	clay.rod(Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.018, 0.0), 0.0012, Color("c9b48a"))
	var ring := PackedVector3Array()
	for k in range(14):
		var a: float = TAU * k / 14.0
		ring.append(Vector3(cos(a) * 0.0085, -0.0255 + sin(a) * 0.0085, 0.0))
	clay.tube(ring, [0.0024], IRON, Clay.METAL, true, 8)
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.0660), Vector2(0.0135, -0.0660), Vector2(0.0195, -0.0585), Vector2(0.0205, -0.0490), Vector2(0.0165, -0.0395), Vector2(0.0090, -0.0345), Vector2(0.0, -0.0335)]),
		Transform3D.IDENTITY, IRON, Clay.METAL, 18)
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.0555), Vector2(0.0208, -0.0555), Vector2(0.0214, -0.0525), Vector2(0.0208, -0.0495), Vector2(0.0, -0.0495)]),
		Transform3D.IDENTITY, Color("c89a52"), Clay.METAL, 18)
	return clay.commit()


## 다트 둘레를 감아 도는 바람 줄기 셋과 나뭇잎 둘.
static func _make_swirl() -> Mesh:
	var clay := Clay.new()
	for k in range(3):
		var line := PackedVector3Array()
		var width: Array = []
		var start: float = TAU * k / 3.0
		for step in range(15):
			var t: float = step / 14.0
			var r: float = lerpf(0.020, 0.030, t)
			var a: float = start + t * 2.6
			line.append(Vector3(cos(a) * r, sin(a) * r, lerpf(-0.030, 0.045, t)))
			width.append(0.0002 + 0.0012 * sin(PI * t))
		clay.tube(line, width, AIR, Clay.GLOW, false, 6)
	for k in range(2):
		var a: float = 0.6 + PI * k
		clay.ball(Vector3(cos(a) * 0.029, sin(a) * 0.029, 0.020 - 0.026 * k), Vector3(0.0035, 0.0105, 0.0015), LEAF, Clay.MATTE, Basis(Vector3.BACK, a + 0.7) * Basis(Vector3.RIGHT, 0.5))
	return clay.commit()


## 트럼프 카드 한 장(세로가 다트 축). 앞뒤 모두 무늬가 있다.
static func _make_card() -> Mesh:
	var clay := Clay.new()
	var flat := Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO)
	var size: Vector2 = DartView.CARD_SIZE
	clay.slab("dart_dress_card", _corners(size.x, size.y, 0.0075), 0.0016, flat, CREAM)
	clay.slab("dart_dress_card_back", _corners(size.x - 0.011, size.y - 0.011, 0.0050), 0.0021, flat, RED)
	var diamond := PackedVector2Array([Vector2(0.0, -0.024), Vector2(0.0165, 0.0), Vector2(0.0, 0.024), Vector2(-0.0165, 0.0)])
	clay.slab("dart_dress_card_mark", RoundKit.rounded_polygon(diamond, PackedFloat32Array([0.0015, 0.0015, 0.0015, 0.0015]), 3), 0.0026, flat, CREAM)
	return clay.commit()


static func _corners(width: float, height: float, radius: float) -> PackedVector2Array:
	var w: float = width * 0.5
	var h: float = height * 0.5
	return RoundKit.rounded_polygon(PackedVector2Array([Vector2(-w, -h), Vector2(w, -h), Vector2(w, h), Vector2(-w, h)]),
		PackedFloat32Array([radius, radius, radius, radius]), 4)
