extends "res://art/characters/card_props.gd"
## [큰 카드 소품 — 2026-12-19 사용자 "만들 카드와 버릴 카드들" 목록] 디자인 담당 소유. class_name 없이 preload 로 부른다.
## card_props.gd 의 틀(_wants → _build_이름 → _move_이름)을 그대로 쓰고, 여기에는 몸보다 크거나 몸을 감는 것만 둔다.
##
##   ropes   속박            두 팔과 두 다리를 감는 밧줄
##   plate   몸으로 받기      온몸을 가리는 과녁판(판정도 이 크기 — game/dart/body_hit.gd PLATE_*)
##   rod     끌어당기기       낚싯대(줄과 찌는 game/match/card_world.gd)
##   wand    왕머리          마법 지팡이(마법진과 빛줄기는 game/match/cast/spell.gd)
##   sun     무효            등 뒤의 햇살 + 몸에서 나는 빛
##   shell   이속 감소        등에 진 달팽이 집 · 더듬이 · 미끈한 자국
##   shakes  수전증          온몸 둘레에서 번쩍이는 지그재그
##   cursor  민감도 500%     머리 둘레를 휙휙 날아다니는 조준점과 색색의 잔상
##   papers  전단지 도배      얼굴에 들러붙고 주위를 도는 전단지
##   count   강제 발사        머리 옆에 뜨는 3 · 2 · 1
##   smoke   강제 발사        터진 뒤 그을린 얼굴과 머리 위 연기
##   loot    가로채기 · 소매치기   훔친 카드(쥔 손에 들려 있다)
##   notes   소매치기          딴청 부리는 휘파람
##   spring  점프            당한 사람 발밑에서 튀어나오는 용수철

const BodyHit = preload("res://game/dart/body_hit.gd")
const CardFaces = preload("res://game/card_round/cards/card_faces.gd")
const DartDress = preload("res://game/dart/dart_dress.gd")

const GOLD := Color("ffc84a")
## 몸에서 나는 빛: 가장자리부터 빛이 차오른다. 옷과 살 위에 한 겹 더 얹는다(material_overlay).
const GLOW_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.30, 1.0);
uniform float power = 0.0;
void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.8);
	ALBEDO = tint.rgb * power * (0.22 + 1.15 * rim);
}
"""

## 그을음: 목 위로만 검게 덮는다(눈은 그대로 두어 하얗게 뜬 눈이 보인다). 얼룩덜룩하게 걷힌다.
## 지뢰를 밟으면 온몸을 덮는다(whole = 1, CardMotion.charred).
const SOOT_SHADER := """
shader_type spatial;
render_mode cull_back, depth_draw_never, shadows_disabled;
uniform float power = 0.0;
uniform float whole = 0.0;
varying vec3 spot;
float hash(vec3 p) { return fract(sin(dot(p, vec3(41.3, 289.1, 97.7))) * 43758.5); }
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(0.0, 1.0, fract(p));
	float a = mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y);
	float b = mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y);
	return mix(a, b, f.z);
}
void vertex() {
	spot = VERTEX;
}
void fragment() {
	ALBEDO = vec3(0.035, 0.030, 0.028) * mix(1.0, 0.42, whole);
	SPECULAR = mix(0.5, 0.1, whole);
	ROUGHNESS = 1.0;
	float patch_at = noise(spot * 17.0);
	ALPHA = smoothstep(patch_at - 0.25, patch_at + 0.15, power * 1.25) * mix(0.90, 0.96, whole) * max(whole, smoothstep(1.28, 1.40, spot.y)) * step(0.01, power);
}
"""

var _rod_tip: Node3D
var _rod_joints: Array[Node3D] = []
var _wand_tip: Node3D
var _glow_parts: Array[MeshInstance3D] = []
var _glow: ShaderMaterial
var _glow_now: float = 0.0
var _trail_at := Vector3.INF
var _trail_next: int = 0
var _soot_parts: Array[MeshInstance3D] = []
var _soot: ShaderMaterial
## 미리 만들기(prewarm_step)가 쓰는 안 보이는 몸 · 소품 부품 · 아직 안 만든 소품 이름.
static var _warm_model: Node3D
static var _warm_gear: RefCounted
static var _warm_names: Array[String] = []
static var _warm_started: bool = false


func _wants() -> Dictionary:
	var wants: Dictionary = super()
	var gesture: String = _card.gesture
	var guard: float = _card.power("guard")
	var big: bool = plate_up()
	wants.merge({
		"ropes": _card.power("bind"), "plate": guard if big else 0.0, "badge": 0.0 if big else guard,
		"rod": float(gesture == "fish" or gesture == "tug"), "sun": float(gesture == "praise"),
		"wand": float((gesture == "hex" or gesture == "hex_self") and _card.gesture_time >= CardMotion.HEX_WAND and _card.gesture_time < CardMotion.GESTURES[gesture] - 0.30),
		"shell": _card.power("slow"), "shakes": _card.power("jitter"),
		"cursor": _card.power("twitchy"), "papers": _card.power("swat"),
		"count": float(_card.on_turn and _card.power("fuse") > 0.0 and DartDress.fuse >= 0.0 and DartDress.fuse <= DartDress.FUSE_SECONDS), "smoke": _card.power("soot"),
		"loot": float((gesture == "snatch" and _card.gesture_time >= CardMotion.SNATCH_BACK - 0.10) or (gesture == "sneak" and _card.gesture_time >= CardMotion.SNEAK_CATCH)),
		"notes": float(gesture == "sneak" and _card.gesture_time > CardMotion.SNEAK_CATCH + 0.30),
		"spring": float(gesture == "boing" and not _card.seated and _card.gesture_time > 0.06 and _card.gesture_time < CardMotion.BOING_DOWN + 0.62),
	})
	return wants


## 큰 과녁판을 들고 있는가(CardMotion.plate_up). 앉아 있거나 내가 던질 차례면 가슴에 다는 작은 판(badge)으로 바뀐다.
func plate_up() -> bool:
	return _card.plate_up()


## 화면에 보이는 큰 과녁판(없으면 null). 막은 다트가 여기에 꽂힌다(game/dart/body_pin.gd).
func plate_node() -> Node3D:
	if not plate_up() or not _props.has("plate"):
		return null
	return (_props.plate.node as Node3D).get_child(0) as Node3D


## 낚싯대 끝(월드). 낚싯대를 안 들고 있으면 INF.
func rod_tip() -> Vector3:
	return _rod_tip.global_position if _rod_tip != null and _rod_tip.is_visible_in_tree() else Vector3.INF


## 지팡이 끝(월드). 지팡이를 안 들고 있으면 INF.
func wand_tip() -> Vector3:
	return _wand_tip.global_position if _wand_tip != null and _wand_tip.is_visible_in_tree() else Vector3.INF


## 손바닥 자리(월드).
func palm(bone: String) -> Vector3:
	return _on_bone(bone).global_transform * Vector3(-0.575 if bone == "hand.L" else 0.575, 0.645, -0.06)


static func _overlay_shader(key: String, code: String) -> Shader:
	if not _shared.has(key):
		var shader := Shader.new()
		shader.code = code
		_shared[key] = shader
	return _shared[key]


## [2026-12-24 렉] 소품은 처음 걸리는 순간 한 번 빚는다(하나에 10~70ms) → 카드를 처음 쓸 때마다 화면이 멈췄다.
## 타이틀 화면에서 안 보이는 몸에 한 번씩 만들어 메시 창고(_shared)를 채워 둔다. 한 번 부를 때 하나만 만든다.
## app/asset_warmup.gd 가 캐릭터 메시를 다 만든 뒤에 부른다. 남은 것이 있으면 true.
## 새 소품은 _build_<이름> 을 쓰기만 하면 저절로 여기 들어온다.
static func prewarm_step(host: Node) -> bool:
	if host == null or not host.is_inside_tree():
		return false
	if not _warm_started:
		_warm_started = true
		_overlay_shader("glow_shader", GLOW_SHADER)
		_overlay_shader("soot_shader", SOOT_SHADER)
		_warm_model = PlayerLook.character(0)
		_warm_model.name = "PropWarmup"
		_warm_model.visible = false
		_warm_model.process_mode = Node.PROCESS_MODE_DISABLED
		host.add_child(_warm_model)
		_warm_gear = (load("res://art/characters/card_gear.gd") as GDScript).new(_warm_model, CharacterMotion.new(_warm_model))
		for method: Dictionary in _warm_gear.get_method_list():
			var title: String = str(method.name)
			if title.begins_with("_build_") and not _warm_names.has(title.trim_prefix("_build_")):
				_warm_names.append(title.trim_prefix("_build_"))
		return true
	for number: int in PLATE_NUMBERS:
		if not _shared.has("plate_number_%d" % number):
			_plate_number(number)
			return true
	if not _warm_names.is_empty():
		_warm_gear.call("_make", _warm_names.pop_back())
		return true
	if is_instance_valid(_warm_model):
		_warm_model.queue_free()
	_warm_model = null
	_warm_gear = null
	return false


func advance(delta: float) -> void:
	super(delta)
	_shine(delta)
	_blacken()


# ─────────────────────────── 속박: 팔과 다리를 감는 밧줄 ───────────────────────────

## [거는 뼈, 높이, 반 너비, 반 두께, 가운데 z, 감은 횟수] — 쉬는 자세 좌표. 다리부터 감긴다.
## [2026-12-20 피드백 "팔 하나, 다리 하나만"] 네 묶음이 몸을 뚫고 지나갔다 → 두 팔을 몸통에 묶는 한 묶음과 두 다리 한 묶음.
const COILS: Array = [["", 0.40, 0.180, 0.135, 0.0, 4], ["chest", 1.04, 0.335, 0.185, 0.0, 5]]
const ROPE_LIGHT := Color("d9b67c")
const ROPE_DARK := Color("9c7440")


func _build_ropes(node: Node3D) -> void:
	_model.add_child(node)
	for index in range(COILS.size()):
		var spec: Array = COILS[index]
		var mesh: Mesh = _mesh("rope_coil_%d" % index, _make_coil.bind(spec))
		var at := Vector3(0.0, spec[1], spec[4])
		var coil: MeshInstance3D = _add(node, mesh, at) if str(spec[0]).is_empty() else _wear(node, spec[0], mesh, at)
		node.set_meta(StringName("coil_%d" % index), coil)


static func _make_coil(clay: Clay, spec: Array) -> void:
	var loops: int = spec[5]
	var radius: float = 0.0165
	for k in range(loops):
		var path := PackedVector3Array()
		var lift: float = (float(k) - (loops - 1) * 0.5) * radius * 2.15
		var tilt: float = 0.05 * (1.0 if k % 2 == 0 else -1.0)
		for i in range(36):
			var a: float = TAU * i / 36.0
			path.append(Vector3(cos(a) * spec[2], lift + sin(a * 2.0 + k) * 0.006 + cos(a) * tilt * spec[2], sin(a) * spec[3]))
		# 꼰 줄무늬: 단면 각도와 길이를 같이 밀어 비스듬한 가닥이 보인다.
		clay.tube(path, [radius], ROPE_LIGHT, Clay.MATTE, true, 8, Vector2.ONE, Vector3.UP, func(i: int, angle: float) -> Color:
			return ROPE_DARK if fposmod(angle / TAU * 3.0 + i * 0.5, 1.0) < 0.34 else ROPE_LIGHT)
	# 앞쪽 매듭과 늘어진 두 끝.
	var front: float = -float(spec[3]) - 0.008
	clay.ball(Vector3(0.03, 0.0, front), Vector3(0.036, 0.030, 0.026), ROPE_LIGHT)
	clay.ball(Vector3(0.046, 0.012, front - 0.012), Vector3(0.020, 0.022, 0.018), ROPE_DARK)
	for side: float in [-1.0, 1.0]:
		clay.tube(PackedVector3Array([Vector3(0.03, -0.01, front - 0.008), Vector3(0.03 + 0.035 * side, -0.07, front - 0.022), Vector3(0.03 + 0.050 * side, -0.135, front - 0.008)]),
			[0.012, 0.012, 0.014], ROPE_LIGHT)


## 발목부터 차례로 휘리릭 감겨 조인다. 풀릴 때는 한꺼번에 느슨해지며 사라진다.
func _move_ropes(node: Node3D, size: float, delta: float) -> void:
	var tied: bool = _card.held("bind")
	var age: float = float(node.get_meta(&"age", 0.0)) + delta if tied else 0.0
	node.set_meta(&"age", age)
	for index in range(COILS.size()):
		var coil: MeshInstance3D = node.get_meta(StringName("coil_%d" % index))
		var tight: float = smoothstep(0.0, 1.0, clampf((age - 0.08 * index) / 0.16, 0.0, 1.0)) if tied else clampf(size, 0.0, 1.0)
		coil.visible = tight > 0.02 and size > 0.02
		var loose: float = lerpf(1.9, 1.0, tight) + 0.10 * sin(tight * PI)
		coil.basis = Basis(Vector3.UP, (1.0 - tight) * 5.0) * Basis.from_scale(Vector3(loose, lerpf(0.5, 1.0, tight), loose))


# ─────────────────────────── 몸으로 받기: 온몸을 가리는 과녁판 ─────────────────────

## [2026-12-20 피드백 "페페로니 피자 같다"] 빨강 · 크림 칸 → 진짜 다트판 배색(검정 · 크림 칸, 빨강 · 초록 고리, 바깥 숫자).
const PLATE_RED := Color("c2372b")
const PLATE_GREEN := Color("1f7a4d")
const PLATE_CREAM := Color("f0e4c8")
const PLATE_BLACK := Color("1c1b1d")
const PLATE_NUMBERS: Array[int] = [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5]


## 판은 몸이 아니라 모델에 붙인다 → 몸이 흔들려도 판은 판정 자리에 그대로 있다.
func _build_plate(node: Node3D) -> void:
	_model.add_child(node)
	var plate := _plate_board(node)
	plate.position = Vector3(0.0, BodyHit.PLATE_CENTER, -BodyHit.PLATE_AHEAD)


func _move_plate(node: Node3D, size: float, _delta: float) -> void:
	(node.get_child(0) as Node3D).scale = Vector3.ONE * BodyHit.PLATE_RADIUS * size


## 앉아 있거나 던질 차례일 때 가슴에 다는 작은 판.
func _build_badge(node: Node3D) -> void:
	_on_bone("chest").add_child(node)
	var plate := _plate_board(node)
	plate.position = Vector3(0.0, 1.075, _chest_front(Vector2(0.0, 1.075), 0.105) - 0.006)


func _move_badge(node: Node3D, size: float, _delta: float) -> void:
	(node.get_child(0) as Node3D).scale = Vector3.ONE * 0.115 * size


func _plate_board(parent: Node3D) -> Node3D:
	var board := Node3D.new()
	parent.add_child(board)
	_add(board, _mesh("body_plate", _make_plate))
	var text := _letter(board, "+30", 0.21, PLATE_CREAM)
	text.position = Vector3(0.0, 0.005, -0.045)
	text.rotation.y = PI
	return board


## 반지름 1 로 빚는다. 앞면은 −Z.
static func _make_plate(clay: Clay) -> void:
	var side := Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO)
	# 나무 판과 둥근 쇠테.
	clay.lathe(PackedVector2Array([Vector2(0.0, -0.035), Vector2(0.975, -0.035), Vector2(0.985, -0.02), Vector2(0.985, 0.010), Vector2(0.0, 0.010)]), side, Color("5a4334"), Clay.MATTE, 56)
	var rim := PackedVector3Array()
	for k in range(56):
		rim.append(Vector3(cos(TAU * k / 56.0), sin(TAU * k / 56.0), 0.0) * 0.982)
	clay.tube(rim, [0.030], Color("c79a3f"), Clay.METAL, true, 10, Vector2.ONE, Vector3.BACK)
	# 칸: 검정과 크림이 번갈고, 검정 칸의 고리는 빨강 · 크림 칸의 고리는 초록.
	for k in range(20):
		var from: float = TAU * (k - 0.5) / 20.0
		var to: float = TAU * (k + 0.5) / 20.0
		var black: bool = k % 2 == 1
		var field: Color = PLATE_BLACK if black else PLATE_CREAM
		var ring: Color = PLATE_RED if black else PLATE_GREEN
		_sector(clay, 0.25, 0.50, from, to, -0.014, field)
		_sector(clay, 0.50, 0.585, from, to, -0.015, ring)
		_sector(clay, 0.585, 0.725, from, to, -0.014, field)
		_sector(clay, 0.725, 0.81, from, to, -0.015, ring)
		_sector(clay, 0.81, 0.97, from, to, -0.014, PLATE_BLACK)
		# 앞에서 볼 때 위가 20, 시계 방향으로 1 · 18 · 4 …
		var a: float = TAU * k / 20.0
		clay.add(_plate_number(PLATE_NUMBERS[k]), Transform3D(Basis(Vector3.UP, PI).scaled_local(Vector3(0.125, 0.125, 0.3)), Vector3(-sin(a) * 0.892, cos(a) * 0.892, -0.018)), PLATE_CREAM, Clay.MATTE)
	# 쇠줄: 칸과 고리 사이.
	for radius: float in [0.25, 0.50, 0.585, 0.725, 0.81]:
		var wire := PackedVector3Array()
		for k in range(48):
			wire.append(Vector3(cos(TAU * k / 48.0), sin(TAU * k / 48.0), -0.017 / maxf(radius, 0.01)) * radius)
		clay.tube(wire, [0.0045], Color("b9bec4"), Clay.METAL, true, 6, Vector2.ONE, Vector3.BACK)
	clay.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.27, 0.0), Vector2(0.27, 0.022), Vector2(0.255, 0.030), Vector2(0.0, 0.030)]), side, PLATE_RED, Clay.MATTE, 36)
	# 뒤쪽 손잡이 두 개.
	for x: float in [-0.22, 0.22]:
		clay.tube(PackedVector3Array([Vector3(x, 0.10, 0.035), Vector3(x, 0.09, 0.085), Vector3(x, 0.27, 0.085), Vector3(x, 0.26, 0.035)]), [0.018], Color("2e2622"), Clay.MATTE, false, 8)


## 판 숫자 한 개의 글자 메시. 하나에 2~4ms 라 미리 만들기(prewarm_step)가 나눠 만들 수 있게 따로 둔다.
static func _plate_number(number: int) -> TextMesh:
	var key: String = "plate_number_%d" % number
	if not _shared.has(key):
		var text := TextMesh.new()
		text.font = load(FONT)
		text.font_size = 64
		text.pixel_size = 1.0 / 64.0
		text.depth = 0.02
		text.curve_step = 6.0
		text.text = str(number)
		text.surface_get_arrays(0)
		_shared[key] = text
	return _shared[key]


## 고리 한 칸(앞면만).
static func _sector(clay: Clay, inner: float, outer: float, from: float, to: float, z: float, color: Color) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	for k in range(5):
		var a: float = lerpf(from, to, k / 4.0)
		for radius: float in [inner, outer]:
			verts.append(Vector3(cos(a) * radius, sin(a) * radius, z))
			normals.append(Vector3.FORWARD)
			colors.append(color)
	for k in range(4):
		clay._quad(verts, normals, order, k * 2, k * 2 + 1, k * 2 + 3, k * 2 + 2)
	clay._append(verts, normals, colors, order, Clay.MATTE)


# ─────────────────────────── 끌어당기기: 낚싯대 ───────────────────────────

const ROD_JOINTS: int = 6
const ROD_STEP: float = 0.25
const BRASS := Color("b8862f")


func _build_rod(node: Node3D) -> void:
	_model.add_child(node)
	_on_bone("hand.R")
	_on_bone("hand.L")
	_rod_joints.clear()
	_rod_tip = build_rod(node, _rod_joints)


## 낚싯대 한 자루: 손잡이(원점 = 쥐는 자리, 위로 뻗는다)와 마디 ROD_JOINTS 개. 1인칭 손(card_world.gd)도 이걸 쓴다. 끝 노드를 돌려준다.
static func build_rod(node: Node3D, joints: Array[Node3D]) -> Node3D:
	_add(node, _mesh("rod_grip", func(clay: Clay) -> void:
		clay.lathe(PackedVector2Array([Vector2(0.0, -0.17), Vector2(0.019, -0.17), Vector2(0.022, -0.155), Vector2(0.017, -0.03), Vector2(0.021, 0.05), Vector2(0.016, 0.16), Vector2(0.0, 0.16)]),
			Transform3D.IDENTITY, Color("c69a67"), Clay.MATTE, 14)
		for y: float in [-0.166, 0.158]:
			clay.lathe(PackedVector2Array([Vector2(0.0, y - 0.010), Vector2(0.022, y - 0.010), Vector2(0.022, y + 0.010), Vector2(0.0, y + 0.010)]), Transform3D.IDENTITY, BRASS, Clay.METAL, 14)
		# 릴: 손 바로 위 앞쪽에 달린 둥근 통과 손잡이.
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.046, 0.0), Vector2(0.046, 0.010), Vector2(0.032, 0.014), Vector2(0.032, 0.054), Vector2(0.046, 0.058), Vector2(0.046, 0.068), Vector2(0.0, 0.068)]),
			Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.036, 0.105, -0.055)), Color("7b8790"), Clay.METAL, 20)
		clay.rod(Vector3(0.040, 0.105, -0.055), Vector3(0.052, 0.075, -0.085), 0.006, BRASS, Clay.METAL)
		clay.ball(Vector3(0.058, 0.073, -0.088), Vector3.ONE * 0.014, Color("2e2622"))))
	var parent: Node3D = node
	for k in range(ROD_JOINTS):
		var joint := Node3D.new()
		joint.name = "Joint%d" % k
		joint.position = Vector3(0.0, 0.15 if k == 0 else ROD_STEP, 0.0)
		parent.add_child(joint)
		_add(joint, _mesh("rod_part_%d" % k, func(clay: Clay) -> void:
			var thick: float = lerpf(0.0105, 0.0032, float(k) / ROD_JOINTS)
			clay.rod(Vector3.ZERO, Vector3.UP * ROD_STEP, thick, Color("7a2f22") if k < 4 else Color("e9dcc0"), Clay.SHINY, lerpf(0.0105, 0.0032, float(k + 1) / ROD_JOINTS))
			clay.lathe(PackedVector2Array([Vector2(0.0, ROD_STEP - 0.012), Vector2(thick * 1.5, ROD_STEP - 0.012), Vector2(thick * 1.5, ROD_STEP + 0.004), Vector2(0.0, ROD_STEP + 0.004)]),
				Transform3D.IDENTITY, BRASS, Clay.METAL, 10)))
		joints.append(joint)
		parent = joint
	var tip := Node3D.new()
	tip.name = "Tip"
	tip.position = Vector3.UP * ROD_STEP
	parent.add_child(tip)
	return tip


## 낚싯대 기울기와 마디마다 휘는 각(라디안). + 는 뒤로, − 는 앞으로.
## 휘두를 때는 끝이 늦게 따라오고, 감아올릴 때는 걸린 사람 쪽으로 휜다.
static func rod_pose(gesture: String, t: float) -> Vector2:
	if gesture == "tug":
		var pull: float = 0.55 + 0.45 * absf(sin(t * 5.0))
		return Vector2(-0.62 + 0.34 * pull, -0.16 - 0.07 * pull)
	var cast: float = CardMotion.FISH_CAST
	var go: float = smoothstep(cast - 0.10, cast + 0.06, t)
	var back: float = smoothstep(0.0, 0.26, t) * (1.0 - go)
	var settle: float = smoothstep(cast + 0.10, cast + 0.50, t)
	var whip: float = sin(clampf((t - cast + 0.10) / 0.40, 0.0, 1.0) * PI)
	return Vector2(lerpf(-0.35, 1.15, back) - (0.95 - 0.35 * settle) * go, 0.10 * back + 0.16 * whip * (1.0 - settle) - 0.02)


func _move_rod(node: Node3D, size: float, _delta: float) -> void:
	var bone: String = _card.lead_bone()
	var side: float = -1.0 if bone == "hand.L" else 1.0
	var pose: Vector2 = rod_pose(_card.gesture, _card.gesture_time)
	node.global_position = _on_bone(bone).global_transform * Vector3(0.558 * side, 0.665, -0.055)
	node.global_basis = _model.global_basis * Basis(Vector3.RIGHT, pose.x) * Basis.from_scale(Vector3.ONE * size)
	for joint in _rod_joints:
		joint.rotation.x = pose.y


# ─────────────────────────── 왕머리: 마법 지팡이 ───────────────────────────

func _build_wand(node: Node3D) -> void:
	_model.add_child(node)
	_on_bone("hand.R")
	_wand_tip = build_wand(node)


## 지팡이 한 자루(원점 = 쥐는 자리, 위로 뻗는다). 끝의 별은 특수 카드의 표시다. 1인칭 손(card_world.gd)도 이걸 쓴다. 끝 노드를 돌려준다.
static func build_wand(node: Node3D) -> Node3D:
	_add(node, _mesh("wand", func(clay: Clay) -> void:
		clay.lathe(PackedVector2Array([Vector2(0.0, -0.085), Vector2(0.015, -0.082), Vector2(0.0175, -0.066), Vector2(0.0165, 0.055), Vector2(0.0, 0.055)]), Transform3D.IDENTITY, Color("efe2c4"), Clay.MATTE, 16)
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.05), Vector2(0.0195, 0.05), Vector2(0.0205, 0.062), Vector2(0.0195, 0.074), Vector2(0.0, 0.074)]), Transform3D.IDENTITY, BRASS, Clay.METAL, 16)
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.07), Vector2(0.0150, 0.07), Vector2(0.0115, 0.325), Vector2(0.0, 0.325)]), Transform3D.IDENTITY, Color("2b2230"), Clay.SHINY, 16)
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.315), Vector2(0.0150, 0.317), Vector2(0.0140, 0.337), Vector2(0.0, 0.340)]), Transform3D.IDENTITY, BRASS, Clay.METAL, 16)
		var star := PackedVector2Array()
		for k in range(8):
			star.append(Vector2.from_angle(TAU * k / 8.0) * (0.064 if k % 2 == 0 else 0.021))
		for turn: float in [0.0, PI * 0.5]:
			clay.slab("wand_star", star, 0.014, Transform3D(Basis(Vector3.UP, turn), Vector3(0.0, 0.392, 0.0)) * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.007)), Color("ffd766"), Clay.GLOW)))
	var tip := Node3D.new()
	tip.name = "Tip"
	tip.position = Vector3(0.0, 0.392, 0.0)
	node.add_child(tip)
	return tip


## 지팡이는 그리는 동안 마법진 테두리를 가리키고, 뒤로 넘어갔다가 상대(나에게 쓰면 제 머리)를 가리킨다.
func _move_wand(node: Node3D, size: float, _delta: float) -> void:
	var t: float = _card.gesture_time if _card.gesture.begins_with("hex") else 9.0
	var beat: Vector3 = CardMotion.hex_beats(t)
	var to_self: bool = _card.gesture == "hex_self"
	var grip: Vector3 = _on_bone("hand.R").global_transform * Vector3(0.558, 0.665, -0.055)
	var hand: Vector3 = _model.to_local(grip)
	var way: Vector3 = Vector3(0.05, 1.0, -0.15).normalized()
	way = way.slerp((CardMotion.hex_spot(_card.gesture, CardMotion.hex_drawn(t)) - hand).normalized(), beat.x)
	if to_self:
		way = way.slerp((Vector3(0.05, 1.80, -0.02) - hand).normalized(), beat.z)
	else:
		way = way.slerp(Vector3(0.25, 0.92, 0.30).normalized(), beat.y).slerp((CardMotion.HEX_RING + Vector3(0.0, 0.05, -0.6) - hand).normalized(), beat.z)
	var side: Vector3 = way.cross(Vector3.FORWARD if absf(way.z) < 0.9 else Vector3.UP).normalized()
	node.global_position = grip
	node.global_basis = _model.global_basis * Basis(side, way, side.cross(way)) * Basis.from_scale(Vector3.ONE * maxf(size, 0.001))


# ─────────────────────────── 무효: 햇살과 빛나는 몸 ────────────────────────────

func _build_sun(node: Node3D) -> void:
	_model.add_child(node)
	_add(node, _mesh("sun_rays", func(clay: Clay) -> void:
		for k in range(16):
			var long: bool = k % 2 == 0
			var tip: float = 1.06 if long else 0.80
			var wide: float = 0.062 if long else 0.044
			clay.slab("sun_ray_%s" % long, PackedVector2Array([Vector2(-wide, 0.50), Vector2(wide, 0.50), Vector2(0.004, tip), Vector2(-0.004, tip)]), 0.018,
				Transform3D(Basis(Vector3.BACK, TAU * k / 16.0), Vector3.ZERO), Color("ffd257") if long else Color("ff9d2e"), Clay.GLOW)
		var ring := PackedVector3Array()
		for k in range(48):
			ring.append(Vector3(cos(TAU * k / 48.0), sin(TAU * k / 48.0), 0.0) * 0.44)
		clay.tube(ring, [0.026], Color("fff0b8"), Clay.GLOW, true, 8, Vector2.ONE, Vector3.BACK)), Vector3(0.0, 1.46, 0.30))
	var light := OmniLight3D.new()
	light.light_color = Color("ffcf6b")
	light.omni_range = 6.0
	light.omni_attenuation = 1.2
	# 얼굴 바로 앞에 두면 얼굴이 하얗게 탄다 → 머리 위 앞쪽에서 비춘다.
	light.position = Vector3(0.0, 2.7, -1.1)
	light.light_energy = 0.0
	node.add_child(light)


func _move_sun(node: Node3D, size: float, _delta: float) -> void:
	var t: float = _card.gesture_time if _card.gesture == "praise" else 10.0
	var rise: float = smoothstep(CardMotion.PRAISE_RISE - 0.02, CardMotion.PRAISE_RISE + 0.16, t) * size
	var rays := node.get_child(0) as Node3D
	rays.visible = rise > 0.01
	rays.rotation.z = _time * 0.55
	rays.scale = Vector3.ONE * maxf(rise, 0.001) * (1.0 + 0.45 * exp(-maxf(t - CardMotion.PRAISE_RISE, 0.0) * 5.0) + 0.02 * sin(_time * 7.0))
	(node.get_child(1) as OmniLight3D).light_energy = 1.3 * rise


## 빛나는 정도(무효를 쓰는 내내). 빛이 없으면 덧씌운 재질을 걷는다.
func _shine(delta: float) -> void:
	var goal: float = 0.0
	if _card.gesture == "praise":
		goal = smoothstep(CardMotion.PRAISE_RISE - 0.05, CardMotion.PRAISE_RISE + 0.12, _card.gesture_time) * (0.46 + 0.08 * sin(_time * 9.0))
	_glow_now = goal if goal > _glow_now else move_toward(_glow_now, goal, delta * 3.0)
	if _glow_now <= 0.01:
		for part in _glow_parts:
			if is_instance_valid(part) and part.material_overlay == _glow: part.material_overlay = null
		_glow_parts.clear()
		return
	if _glow_parts.is_empty():
		if _glow == null:
			_glow = ShaderMaterial.new()
			_glow.shader = _overlay_shader("glow_shader", GLOW_SHADER)
		for mesh: Node in _rig.find_children("*", "MeshInstance3D", true, false):
			if not String(mesh.name).begins_with("CardFx"):
				_glow_parts.append(mesh)
	_cover(_glow_parts, _glow)
	_glow.set_shader_parameter("power", _glow_now)


## 몸 위에 한 겹 덧씌운다. 덧씌우는 자리는 하나뿐이라 다른 것(겨눈 사람의 금색 윤곽선 ui/card_aim.gd)이 쓰는 동안은 비켜 있다가 비면 다시 씌운다.
static func _cover(parts: Array[MeshInstance3D], sheet: Material) -> void:
	for part in parts:
		if is_instance_valid(part) and part.material_overlay == null: part.material_overlay = sheet


# ─────────────────────────── 카드 뒷면 ───────────────────────────

## 훔친 카드의 뒷면. 빛을 받지 않아 어두운 방에서도 그림이 읽힌다.
## 카드 그림을 굽기 전(첫 화면의 미리 만들기)에는 임시 단색이라 모아 두지 않는다 → 경기에서 진짜 그림으로 다시 만든다.
static func _card_back() -> Material:
	if not _shared.has("card_back"):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		material.albedo_texture = CardFaces.back()
		if not CardFaces.is_baked():
			return material
		_shared["card_back"] = material
	return _shared["card_back"]


# ─────────────────────────── 이속 감소: 달팽이 ───────────────────────────

const SLIME_BLOTS: int = 9


func _build_shell(node: Node3D) -> void:
	_on_bone("chest").add_child(node)
	_add(node, _mesh("snail_shell", func(clay: Clay) -> void:
		var path := PackedVector3Array()
		var radii: Array = []
		for k in range(64):
			var u: float = k / 63.0
			var a: float = -0.6 + u * TAU * 2.35
			var out: float = 0.012 + 0.168 * pow(u, 1.25)
			path.append(Vector3(0.05 * (1.0 - u) - 0.025, sin(a) * out, cos(a) * out))
			radii.append(0.020 + 0.072 * pow(u, 1.1))
		clay.tube(path, radii, Color("d79a58"), Clay.SHINY, false, 14, Vector2(1.25, 1.0), Vector3.RIGHT, func(index: int, _angle: float) -> Color:
			return Color("7d4a2b") if index % 8 < 2 else Color("d79a58"))), Vector3(0.0, 1.15, 0.30))
	for side: float in [-1.0, 1.0]:
		var feeler := _wear(node, "head", _mesh("snail_feeler", func(clay: Clay) -> void:
			clay.tube(PackedVector3Array([Vector3.ZERO, Vector3(0.018, 0.08, -0.02), Vector3(0.045, 0.17, -0.045)]), [0.016, 0.012, 0.011], Color("cfe0a4"), Clay.SHINY, false, 10)
			clay.ball(Vector3(0.048, 0.185, -0.048), Vector3.ONE * 0.030, Color("f7f3e4"), Clay.SHINY)
			clay.ball(Vector3(0.050, 0.188, -0.073), Vector3.ONE * 0.012, INK, Clay.GLOW)), Vector3(0.075 * side, 1.775, -0.10))
		node.set_meta(&"feeler_r" if side > 0.0 else &"feeler_l", feeler)
	# 지나간 자리에 남는 미끈한 자국.
	var slime: Mesh = _mesh("slime", func(clay: Clay) -> void:
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.16, 0.006), Vector2(0.0, 0.008)]), Transform3D.IDENTITY, Color(0.75, 0.92, 0.62, 0.38), Clay.GLASS, 20))
	for k in range(SLIME_BLOTS):
		var blot := _add(node, slime)
		blot.top_level = true
		blot.visible = false
		blot.set_meta(&"age", 10.0)


func _move_shell(node: Node3D, size: float, delta: float) -> void:
	(node.get_child(0) as Node3D).scale = Vector3.ONE * size
	for side: float in [-1.0, 1.0]:
		var feeler: MeshInstance3D = node.get_meta(&"feeler_r" if side > 0.0 else &"feeler_l")
		feeler.basis = Basis(Vector3.BACK, -0.14 * side * sin(_time * 1.7 + side)) * Basis(Vector3.RIGHT, 0.18 * sin(_time * 1.3 + side)) * Basis.from_scale(Vector3(side, 1.0, 1.0) * size)
	var here: Vector3 = _model.global_position + Vector3.UP * (0.004 - _card.hop * _model.global_basis.y.length())
	if _trail_at == Vector3.INF or _trail_at.distance_to(here) > 0.17:
		_trail_at = here
		var fresh := node.get_child(1 + _trail_next) as MeshInstance3D
		_trail_next = (_trail_next + 1) % SLIME_BLOTS
		fresh.global_position = here
		fresh.set_meta(&"age", 0.0)
	for k in range(SLIME_BLOTS):
		var blot := node.get_child(1 + k) as MeshInstance3D
		var age: float = float(blot.get_meta(&"age")) + delta
		blot.set_meta(&"age", age)
		var left: float = smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(3.0, 4.5, age)) * size
		blot.visible = left > 0.01 and not _card.seated
		blot.global_basis = Basis.from_scale(Vector3.ONE * maxf(left, 0.001))


# ─────────────────────────── 수전증 · 민감도 500% · 전단지 ─────────────────────────

## 수전증: 몸 둘레 여덟 자리에서 지그재그가 번갈아 번쩍인다. 몸이 떨리는 것은 card_motion.gd _jitter.
## [2026-12-20 피드백] 커피잔 하나보다 "온몸이 떨린다"가 먼저 읽히게.
## [보는 사람 쪽에서 본 가로, 머리 꼭대기에서 내려온 거리, 크기, 기울기]
const SHAKES: Array = [[0.33, -0.10, 1.0, 0.35], [0.47, -0.52, 1.25, 0.10], [0.50, -0.98, 1.15, -0.15], [0.33, -1.42, 0.95, -0.35]]


func _build_shakes(node: Node3D) -> void:
	_sign_root().add_child(node)
	var mark: Mesh = _mesh("shake_mark", func(clay: Clay) -> void:
		var path := PackedVector3Array()
		for k in range(6):
			path.append(Vector3(0.030 if k % 2 == 0 else -0.030, 0.115 - 0.046 * k, 0.0))
		clay.tube(path, [0.0135], Color("ffd84a"), Clay.GLOW, false, 6, Vector2.ONE, Vector3.BACK)
		for k in range(path.size()):
			path[k].z = -0.014
		clay.tube(path, [0.0225], INK, Clay.GLOW, false, 6, Vector2(1.0, 0.4), Vector3.BACK))
	for k in range(SHAKES.size() * 2):
		_add(node, mark)


func _move_shakes(node: Node3D, size: float, _delta: float) -> void:
	var beat: int = int(_time * (5.0 if _card.calm else 11.0))
	for k in range(SHAKES.size() * 2):
		var spec: Array = SHAKES[k / 2]
		var side: float = 1.0 if k % 2 == 0 else -1.0
		var mark := node.get_child(k) as Node3D
		# 네 자리씩 번갈아 보인다. 보일 때마다 조금 다른 자리에 선다.
		mark.visible = (k + k / 2 + beat) % 2 == 0 and not (_card.seated and float(spec[1]) < -1.2)
		var hop: float = fmod(float(beat * 7 + k * 3) * 0.618, 1.0)
		mark.position = Vector3((float(spec[0]) + 0.05 * hop) * side, float(spec[1]) + 0.05 * (hop - 0.5), 0.0)
		mark.rotation.z = (float(spec[3]) + 0.25 * (hop - 0.5)) * -side
		mark.scale = Vector3.ONE * size * float(spec[2])


## 잔상 색(앞에서 뒤로). 화면 잔상(game/match/card_screen_effects.gd CursorTrail)도 이 순서를 쓴다.
const TRAIL_COLORS: Array[Color] = [Color("fff6d8"), Color("6ff2ff"), Color("5aa2ff"), Color("9a6bff"), Color("ff5fd0"), Color("ff6a4a"), Color("ffb52e"), Color("ffe95a")]


## [2026-12-20 피드백] 마우스 화살표 → 경기 조준점과 같은 네 줄 모양. 지나간 길에 색이 바뀌는 잔상이 남는다.
func _build_cursor(node: Node3D) -> void:
	_sign_root().add_child(node)
	for index in range(TRAIL_COLORS.size()):
		_add(node, _mesh("aim_mark_%d" % index, _make_aim_mark.bind(TRAIL_COLORS[index])))
	_letter(node, "500%", 0.13, Color("ff6a4a"))


static func _make_aim_mark(clay: Clay, color: Color) -> void:
	for k in range(4):
		var way := Vector3(cos(TAU * k / 4.0), sin(TAU * k / 4.0), 0.0)
		clay.tube(PackedVector3Array([way * 0.036, way * 0.092]), [0.0125], color, Clay.GLOW, false, 8)
		clay.tube(PackedVector3Array([way * 0.030 + Vector3(0, 0, -0.012), way * 0.098 + Vector3(0, 0, -0.012)]), [0.019], INK, Clay.GLOW, false, 8, Vector2.ONE, Vector3.BACK)


func _move_cursor(node: Node3D, size: float, _delta: float) -> void:
	for k in range(TRAIL_COLORS.size()):
		var beat: float = maxf(_time * 1.5 - 0.045 * k, 0.0)
		var index: int = int(beat)
		var go: float = smoothstep(0.0, 0.24, fmod(beat, 1.0))
		var mark := node.get_child(k) as Node3D
		mark.position = _cursor_spot(index - 1).lerp(_cursor_spot(index), go) + Vector3(0.0, 0.0, 0.16 - 0.012 * k)
		mark.scale = Vector3.ONE * size * (1.25 - 0.07 * k)
		mark.visible = k == 0 or (go > 0.01 and go < 0.99)
	var text := node.get_child(TRAIL_COLORS.size()) as Node3D
	text.position = Vector3(0.42, 0.02 + 0.02 * sin(_time * 8.0), 0.0) + _aside
	text.scale = Vector3.ONE * 0.13 * size


static func _cursor_spot(index: int) -> Vector3:
	var n: float = absf(float(index))
	return Vector3((0.42 if index % 2 == 0 else -0.46) * (0.7 + 0.3 * fmod(n * 0.618, 1.0)), -0.10 - 0.45 * fmod(n * 0.377, 1.0), 0.0)


const PAPERS: int = 8
const PAPER_COLORS: Array = [["c8402f", "fff4dc"], ["e0a12c", "2a1a14"], ["2f6b57", "fff4dc"]]


func _build_papers(node: Node3D) -> void:
	_model.add_child(node)
	var sheets: Array[Mesh] = []
	for k in range(PAPER_COLORS.size()):
		sheets.append(_mesh("flyer_%d" % k, _make_paper.bind(Color(str(PAPER_COLORS[k][0])), Color(str(PAPER_COLORS[k][1])))))
	for k in range(PAPERS):
		_add(node, sheets[k % sheets.size()])
	node.set_meta(&"stuck", _wear(node, "head", sheets[1], Vector3(0.018, 1.545, -0.262)))


static func _make_paper(clay: Clay, band: Color, ink: Color) -> void:
	var half := Vector2(0.085, 0.115)
	var rows: Array = []
	for r in range(5):
		var row := PackedVector3Array()
		for c in range(5):
			var at := Vector2(lerpf(-1.0, 1.0, c / 4.0), lerpf(1.0, -1.0, r / 4.0))
			row.append(Vector3(at.x * half.x, at.y * half.y, 0.010 * at.y))
		rows.append(row)
	clay.sheet(rows, Color("f4ead2"), Clay.MATTE)
	var box := BoxMesh.new()
	# [높이, 반 두께, 반 너비, 색]
	for bar: Array in [[0.068, 0.030, 0.072, band], [0.068, 0.009, 0.044, ink], [-0.008, 0.030, 0.046, band], [-0.062, 0.006, 0.058, Color("8a7a66")], [-0.084, 0.006, 0.046, Color("8a7a66")]]:
		var lift: float = 0.0016 if bar[3] != ink else 0.0026
		for face: float in [-1.0, 1.0]:
			clay.add(box, Transform3D(Basis.from_scale(Vector3(bar[2] * 2.0, bar[1] * 2.0, 0.0012)), Vector3(0.0, bar[0], 0.010 * bar[0] / half.y + lift * face)), bar[3], Clay.MATTE)


func _move_papers(node: Node3D, size: float, _delta: float) -> void:
	var stuck: MeshInstance3D = node.get_meta(&"stuck")
	stuck.basis = Basis.from_euler(Vector3(0.10 + 0.14 * maxf(0.0, sin(_time * 9.0)), PI, 0.16)) * Basis.from_scale(Vector3.ONE * size)
	for k in range(PAPERS):
		var paper := node.get_child(k) as Node3D
		var a: float = _time * (1.5 + 0.15 * (k % 3)) + TAU * k / PAPERS
		var out: float = 0.52 + 0.12 * sin(_time * 1.3 + k)
		paper.position = Vector3(cos(a) * out, 1.18 + 0.42 * sin(a * 0.7 + k * 1.9), sin(a) * out)
		paper.basis = Basis.from_euler(Vector3(sin(_time * 5.0 + k) * 0.6, -a - PI / 2.0, cos(_time * 4.0 + k) * 0.5)) * Basis.from_scale(Vector3.ONE * size * 1.15)


# ─────────────────────────── 가로채기 · 소매치기 · 점프 ───────────────────────────

## 훔친 카드: 오른손 뼈에 바로 건다 → 늘어난 팔이 빨리 움직여도 손에서 떨어지지 않는다.
func _build_loot(node: Node3D) -> void:
	_on_bone("hand.R").add_child(node)
	var along := Vector3(0.496, 0.777, 0.0).direction_to(Vector3(0.575, 0.645, 0.0))
	var sheet := QuadMesh.new()
	sheet.size = Vector2(0.125, 0.185)
	var card := _add(node, sheet, Vector3.ZERO, _card_back())
	var back := _add(node, sheet, Vector3.ZERO, _card_back())
	card.basis = Basis(Vector3.BACK, along, Vector3.BACK.cross(along))
	back.basis = Basis(Vector3.FORWARD, along, Vector3.FORWARD.cross(along))
	node.position = Vector3(0.496, 0.777, -0.052) + along * 0.205


func _build_notes(node: Node3D) -> void:
	_sign_root().add_child(node)
	var note: Mesh = _mesh("whistle_note", func(clay: Clay) -> void:
		for layer: Array in [[1.0, 0.0, Color("ffe08a")], [1.55, -0.016, INK]]:
			clay.ball(Vector3(0.0, 0.0, layer[1]), Vector3(0.030, 0.022, 0.012) * (float(layer[0]) * 0.5 + 0.5), layer[2], Clay.GLOW, Basis(Vector3.BACK, 0.35))
			clay.tube(PackedVector3Array([Vector3(0.026, 0.006, layer[1]), Vector3(0.026, 0.115, layer[1])]), [0.0055 * float(layer[0])], layer[2], Clay.GLOW, false, 6)
			clay.tube(PackedVector3Array([Vector3(0.026, 0.115, layer[1]), Vector3(0.050, 0.092, layer[1]), Vector3(0.060, 0.062, layer[1])]), [0.0075 * float(layer[0])], layer[2], Clay.GLOW, false, 6))
	for k in range(3):
		_add(node, note)


func _move_notes(node: Node3D, size: float, _delta: float) -> void:
	for k in range(3):
		var u: float = fposmod(_time * 0.85 + float(k) / 3.0, 1.0)
		var note := node.get_child(k) as Node3D
		note.position = Vector3(0.20 + 0.24 * u + 0.03 * sin(u * 9.0), -0.28 + 0.36 * u, 0.0)
		note.rotation.z = 0.25 * sin(u * 8.0 + k)
		note.scale = Vector3.ONE * maxf(size * sin(u * PI) * 1.1, 0.001)


const SPRING_WIDE: float = 0.17


## 용수철: 높이 1 로 빚어 몸이 뜬 만큼 늘인다. 바닥 접시와 발판은 따로 두어 늘어나지 않는다.
func _build_spring(node: Node3D) -> void:
	_model.add_child(node)
	_add(node, _mesh("boing_coil", func(clay: Clay) -> void:
		var path := PackedVector3Array()
		for k in range(97):
			var a: float = TAU * 6.0 * k / 96.0
			path.append(Vector3(cos(a) * SPRING_WIDE, k / 96.0, sin(a) * SPRING_WIDE))
		clay.tube(path, [0.017], Color("c9d0d6"), Clay.METAL, false, 8)))
	var dish: Mesh = _mesh("boing_dish", func(clay: Clay) -> void:
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.235, 0.0), Vector2(0.245, 0.012), Vector2(0.235, 0.030), Vector2(0.0, 0.034)]), Transform3D.IDENTITY, Color("d9472f"), Clay.SHINY, 32))
	_add(node, dish)
	_add(node, dish)


func _move_spring(node: Node3D, size: float, _delta: float) -> void:
	# 모델이 _card.hop 만큼 떠 있다 → 바닥은 그만큼 아래다.
	var floor_at: float = -_card.hop
	var high: float = maxf(_card.hop - 0.034, 0.05)
	var wobble: float = 1.0 + 0.10 * sin(_time * 30.0) * smoothstep(0.1, 0.5, _card.hop)
	node.position = Vector3(0.0, floor_at, 0.0)
	var coil := node.get_child(0) as Node3D
	coil.position.y = 0.03
	coil.scale = Vector3(size * wobble, high, size * wobble)
	(node.get_child(1) as Node3D).scale = Vector3(size, 1.0, size)
	var pad := node.get_child(2) as Node3D
	pad.position.y = high
	pad.scale = Vector3(size, 1.0, size) * Vector3(0.9, 1.0, 0.9)


# ─────────────────────────── 강제 발사: 숫자와 그을음 ──────────────────────────────

const COUNT_COLORS: Array[Color] = [Color("ff4a30"), Color("ffb52e"), Color("fff3d6")]


func _build_count(node: Node3D) -> void:
	_sign_root().add_child(node)
	for k in range(3):
		_letter(node, str(k + 1), 0.30, COUNT_COLORS[k]).hide()


## 1초마다 새 숫자가 크게 튀어나왔다가 제 크기로 준다.
func _move_count(node: Node3D, size: float, _delta: float) -> void:
	var left: float = clampf(DartDress.fuse, 0.0, 2.999)
	var shown: int = int(left)
	var since: float = 1.0 - (left - shown) if DartDress.fuse < 3.0 else 1.0
	node.position = Vector3(0.40, 0.06, 0.0)
	for k in range(3):
		var digit := node.get_child(k) as Node3D
		digit.visible = k == shown
		digit.scale = Vector3.ONE * 0.30 * size * (1.0 + 0.55 * exp(-since * 9.0))
		digit.rotation.z = sin(_time * 38.0) * 0.06 * (1.0 if shown == 0 else 0.3)


const PUFFS: int = 5


func _build_smoke(node: Node3D) -> void:
	_sign_root().add_child(node)
	# 둥근 덩이 셋을 뭉친 만화 같은 연기.
	var puff: Mesh = _mesh("soot_puff", func(clay: Clay) -> void:
		clay.ball(Vector3.ZERO, Vector3(0.070, 0.062, 0.070), Color("4a4541"))
		clay.ball(Vector3(0.050, -0.016, 0.020), Vector3.ONE * 0.044, Color("3b3734"))
		clay.ball(Vector3(-0.046, -0.020, -0.012), Vector3.ONE * 0.048, Color("56514c")))
	for k in range(PUFFS):
		_add(node, puff)


func _move_smoke(node: Node3D, size: float, _delta: float) -> void:
	for k in range(PUFFS):
		var u: float = fposmod(_time * 0.75 + float(k) / PUFFS, 1.0)
		var puff := node.get_child(k) as Node3D
		puff.position = Vector3(sin(k * 2.4 + u * 3.0) * 0.07, -0.12 + 0.46 * u, cos(k * 1.7) * 0.05)
		puff.rotation = Vector3(0.0, k * 1.9 + _time * 0.6, k * 0.7)
		puff.scale = Vector3.ONE * size * smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.6, 1.0, u)) * (0.6 + 0.7 * u)


## 쓰러져 날아가는 동안은 advance 가 돌지 않는다 → 지뢰가 터지는 순간 한 번 바로 칠한다(PlayerView.char_body).
func blacken_now() -> void:
	_blacken()


## 터진 뒤 얼굴과 머리카락이 검게 그을린다.
func _blacken() -> void:
	var power: float = _card.power("soot")
	if power <= 0.01:
		_card.charred = false
		for part in _soot_parts:
			if is_instance_valid(part) and part.material_overlay == _soot: part.material_overlay = null
		_soot_parts.clear()
		return
	if _soot_parts.is_empty():
		if _soot == null:
			_soot = ShaderMaterial.new()
			_soot.shader = _overlay_shader("soot_shader", SOOT_SHADER)
		for mesh: Node in _rig.find_children("*", "MeshInstance3D", true, false):
			var title := String(mesh.name)
			if title.begins_with("CardFx") or title.begins_with("Eye") or title.begins_with("Pupil") or title.begins_with("Teeth") or title.begins_with("Mouth"):
				continue
			_soot_parts.append(mesh)
	_cover(_soot_parts, _soot)
	_soot.set_shader_parameter("power", power)
	_soot.set_shader_parameter("whole", 1.0 if _card.charred else 0.0)
