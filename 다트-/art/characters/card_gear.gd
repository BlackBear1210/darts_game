extends "res://art/characters/card_props.gd"
## [큰 카드 소품 — 2026-12-19 사용자 "만들 카드와 버릴 카드들" 목록] 디자인 담당 소유. class_name 없이 preload 로 부른다.
## card_props.gd 의 틀(_wants → _build_이름 → _move_이름)을 그대로 쓰고, 여기에는 몸보다 크거나 몸을 감는 것만 둔다.
##
##   ropes   속박            두 팔과 두 다리를 감는 밧줄
##   plate   몸으로 받기      온몸을 가리는 과녁판(판정도 이 크기 — game/dart/body_hit.gd PLATE_*)
##   rod     끌어당기기       낚싯대(줄과 찌는 game/match/card_world.gd)
##   sun     무효            등 뒤의 햇살 + 몸에서 나는 빛
##   absorb  나에게 쓰기      가슴에 찍어 넣는 카드 + 번지는 고리
##   shell   이속 감소        등에 진 달팽이 집 · 더듬이 · 미끈한 자국
##   cup     수전증          부들거리는 커피잔
##   cursor  민감도 500%     머리 둘레를 휙휙 날아다니는 화살표
##   papers  전단지 도배      얼굴에 들러붙고 주위를 도는 전단지
##   count   강제 발사        머리 옆에 뜨는 3 · 2 · 1
##   smoke   강제 발사        터진 뒤 그을린 얼굴과 머리 위 연기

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
const SOOT_SHADER := """
shader_type spatial;
render_mode cull_back, depth_draw_never, shadows_disabled;
uniform float power = 0.0;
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
	ALBEDO = vec3(0.035, 0.030, 0.028);
	ROUGHNESS = 1.0;
	float patch_at = noise(spot * 17.0);
	ALPHA = smoothstep(patch_at - 0.25, patch_at + 0.15, power * 1.25) * 0.90 * smoothstep(1.28, 1.40, spot.y) * step(0.01, power);
}
"""

## 지금 쓴 카드의 종류 번호(absorb 의 앞면 그림). PlayerView.play_card_gesture 가 넣는다.
var card_type: int = -1
var _rod_tip: Node3D
var _rod_joints: Array[Node3D] = []
var _glow_parts: Array[MeshInstance3D] = []
var _glow: ShaderMaterial
var _glow_now: float = 0.0
var _trail_at := Vector3.INF
var _trail_next: int = 0
var _soot_parts: Array[MeshInstance3D] = []
var _soot: ShaderMaterial
static var _glow_code: Shader
static var _soot_code: Shader


func _wants() -> Dictionary:
	var wants: Dictionary = super()
	var gesture: String = _card.gesture
	var guard: float = _card.power("guard")
	var big: bool = plate_up()
	wants.merge({
		"ropes": _card.power("bind"), "plate": guard if big else 0.0, "badge": 0.0 if big else guard,
		"rod": float(gesture == "fish" or gesture == "tug"), "sun": float(gesture == "praise"),
		"absorb": float(gesture == "absorb"), "shell": _card.power("slow"), "cup": _card.power("jitter"),
		"cursor": _card.power("twitchy"), "papers": _card.power("swat"),
		"count": float(_card.on_turn and _card.power("fuse") > 0.0 and DartDress.fuse >= 0.0 and DartDress.fuse <= DartDress.FUSE_SECONDS), "smoke": _card.power("soot"),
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


## 손바닥 자리(월드).
func palm(bone: String) -> Vector3:
	return _on_bone(bone).global_transform * Vector3(-0.575 if bone == "hand.L" else 0.575, 0.645, -0.06)


func advance(delta: float) -> void:
	super(delta)
	_shine(delta)
	_blacken()


# ─────────────────────────── 속박: 팔과 다리를 감는 밧줄 ───────────────────────────

## [거는 뼈, 높이, 반 너비, 반 두께, 가운데 z, 감은 횟수] — 쉬는 자세 좌표. 아래(발목)부터 위로 감긴다.
const COILS: Array = [["", 0.17, 0.150, 0.125, 0.03, 2], ["", 0.50, 0.165, 0.130, 0.0, 3], ["hips", 0.86, 0.325, 0.185, -0.005, 2], ["chest", 1.13, 0.325, 0.190, -0.005, 4]]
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

const PLATE_RED := Color("b23a2e")
const PLATE_CREAM := Color("f0e4c8")
const PLATE_NAVY := Color("22303f")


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
	# 칸: 번갈아 빨강과 크림, 가운데 고리와 바깥 고리는 남색과 크림.
	for k in range(20):
		var from: float = TAU * (k - 0.5) / 20.0
		var to: float = TAU * (k + 0.5) / 20.0
		var even: bool = k % 2 == 0
		_sector(clay, 0.25, 0.57, from, to, -0.014, PLATE_RED if even else PLATE_CREAM)
		_sector(clay, 0.57, 0.67, from, to, -0.015, PLATE_CREAM if even else PLATE_NAVY)
		_sector(clay, 0.67, 0.86, from, to, -0.014, PLATE_RED if even else PLATE_CREAM)
		_sector(clay, 0.86, 0.96, from, to, -0.015, PLATE_CREAM if even else PLATE_NAVY)
	clay.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.27, 0.0), Vector2(0.27, 0.022), Vector2(0.255, 0.030), Vector2(0.0, 0.030)]), side, PLATE_NAVY, Clay.MATTE, 36)
	# 뒤쪽 손잡이 두 개.
	for x: float in [-0.22, 0.22]:
		clay.tube(PackedVector3Array([Vector3(x, 0.10, 0.035), Vector3(x, 0.09, 0.085), Vector3(x, 0.27, 0.085), Vector3(x, 0.26, 0.035)]), [0.018], Color("2e2622"), Clay.MATTE, false, 8)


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


## 빛나는 정도: 무효 = 내내, 나에게 쓰기 = 찍는 순간 번쩍. 빛이 없으면 덧씌운 재질을 걷는다.
func _shine(delta: float) -> void:
	var goal: float = 0.0
	if _card.gesture == "praise":
		goal = smoothstep(CardMotion.PRAISE_RISE - 0.05, CardMotion.PRAISE_RISE + 0.12, _card.gesture_time) * (0.46 + 0.08 * sin(_time * 9.0))
	elif _card.gesture == "absorb" and _card.gesture_time > CardMotion.ABSORB_HIT:
		goal = 0.75 * exp(-(_card.gesture_time - CardMotion.ABSORB_HIT) * 2.4)
	_glow_now = goal if goal > _glow_now else move_toward(_glow_now, goal, delta * 3.0)
	if _glow_now <= 0.01:
		for part in _glow_parts:
			if is_instance_valid(part) and part.material_overlay == _glow: part.material_overlay = null
		_glow_parts.clear()
		return
	if _glow_parts.is_empty():
		if _glow == null:
			if _glow_code == null:
				_glow_code = Shader.new()
				_glow_code.code = GLOW_SHADER
			_glow = ShaderMaterial.new()
			_glow.shader = _glow_code
		for mesh: Node in _rig.find_children("*", "MeshInstance3D", true, false):
			if not String(mesh.name).begins_with("CardFx"):
				_glow_parts.append(mesh)
	_cover(_glow_parts, _glow)
	_glow.set_shader_parameter("power", _glow_now)


## 몸 위에 한 겹 덧씌운다. 덧씌우는 자리는 하나뿐이라 다른 것(겨눈 사람의 금색 윤곽선 ui/card_aim.gd)이 쓰는 동안은 비켜 있다가 비면 다시 씌운다.
static func _cover(parts: Array[MeshInstance3D], sheet: Material) -> void:
	for part in parts:
		if is_instance_valid(part) and part.material_overlay == null: part.material_overlay = sheet


# ─────────────────────────── 나에게 쓰기: 가슴에 찍어 넣는 카드 ────────────────────

func _build_absorb(node: Node3D) -> void:
	_model.add_child(node)
	_on_bone("hand.R")
	_on_bone("hand.L")
	_on_bone("chest")
	var face := QuadMesh.new()
	face.size = Vector2(0.20, 0.30)
	_add(node, face)
	_add(node, face)
	var ring: Mesh = _mesh("burst_ring", func(clay: Clay) -> void:
		var path := PackedVector3Array()
		for k in range(40):
			path.append(Vector3(cos(TAU * k / 40.0), sin(TAU * k / 40.0), 0.0))
		clay.tube(path, [0.022], GOLD, Clay.GLOW, true, 8, Vector2.ONE, Vector3.BACK))
	_add(node, ring)
	_add(node, ring)


func _move_absorb(node: Node3D, size: float, _delta: float) -> void:
	var t: float = _card.gesture_time if _card.gesture == "absorb" else 10.0
	var hit: float = CardMotion.ABSORB_HIT
	var bone: String = _card.lead_bone()
	var out: float = -1.0 if bone == "hand.L" else 1.0
	var sink: float = smoothstep(hit, hit + 0.20, t)
	var chest: Vector3 = _on_bone("chest").global_transform * Vector3(0.0, 1.20, -0.20)
	var hand: Vector3 = _on_bone(bone).global_transform * Vector3(0.585 * out, 0.62, -0.07)
	var up: float = smoothstep(0.04, 0.26, t) * (1.0 - smoothstep(hit - 0.12, hit, t))
	for k in range(2):
		# 첫 장 = 뒷면(몸 쪽), 둘째 장 = 앞면(보는 사람 쪽).
		var side := node.get_child(k) as MeshInstance3D
		side.material_override = _card_face(card_type if k == 1 else -1)
		side.visible = sink < 0.98
		side.global_position = hand.lerp(chest, sink) + _model.global_basis.y * 0.10 * up
		side.global_basis = _model.global_basis * Basis(Vector3.RIGHT, 0.10 * up) * Basis(Vector3.UP, PI * k) * Basis.from_scale(Vector3.ONE * maxf(size * (1.0 - 0.75 * sink), 0.001))
		var u: float = clampf((t - hit - 0.10 * k) / 0.50, 0.0, 1.0)
		var ring := node.get_child(2 + k) as Node3D
		ring.visible = u > 0.0 and u < 1.0
		ring.global_position = chest
		ring.basis = Basis.from_scale(Vector3(1.0, 1.0, maxf(1.0 - u, 0.01)) * (0.10 + 0.62 * (1.0 - pow(1.0 - u, 2.5))))


## 카드 한 면(−1 = 뒷면). 빛을 받지 않아 어두운 방에서도 그림이 읽힌다.
static func _card_face(type: int) -> Material:
	var key: String = "card_face_%d" % type
	if not _shared.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		material.albedo_texture = CardFaces.back() if type < 0 else CardFaces.face(type)
		_shared[key] = material
	return _shared[key]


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

## 떠 있는 표시는 이름표와 겹치지 않게 머리 옆에 둔다.
func _build_cup(node: Node3D) -> void:
	_sign_root().add_child(node)
	_add(node, _mesh("coffee_cup", func(clay: Clay) -> void:
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.055, 0.0), Vector2(0.078, 0.035), Vector2(0.086, 0.115), Vector2(0.078, 0.115), Vector2(0.070, 0.095), Vector2(0.0, 0.095)]),
			Transform3D.IDENTITY, Color("f2ead8"), Clay.SHINY, 24)
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.096), Vector2(0.074, 0.096), Vector2(0.073, 0.100), Vector2(0.0, 0.100)]), Transform3D.IDENTITY, Color("4a2a18"), Clay.GLOW, 24)
		clay.lathe(PackedVector2Array([Vector2(0.0, -0.014), Vector2(0.115, -0.006), Vector2(0.120, 0.002), Vector2(0.0, 0.0)]), Transform3D.IDENTITY, Color("b23a2e"), Clay.SHINY, 24)
		var loop := PackedVector3Array()
		for k in range(9):
			var a: float = -PI / 2.0 + PI * k / 8.0
			loop.append(Vector3(0.078 + cos(a) * 0.036, 0.062 + sin(a) * 0.034, 0.0))
		clay.tube(loop, [0.010], Color("f2ead8"), Clay.SHINY, false, 8)))
	var mark: Mesh = _mesh("shake_mark", func(clay: Clay) -> void:
		clay.tube(PackedVector3Array([Vector3(0.0, 0.07, 0.0), Vector3(0.026, 0.035, 0.0), Vector3(0.0, 0.0, 0.0), Vector3(0.026, -0.035, 0.0), Vector3(0.0, -0.07, 0.0)]), [0.010], Color("ffd84a"), Clay.GLOW, false, 6, Vector2.ONE, Vector3.BACK))
	_add(node, mark)
	_add(node, mark)


func _move_cup(node: Node3D, size: float, _delta: float) -> void:
	node.position = Vector3(0.34, 0.0, 0.0)
	node.scale = Vector3.ONE * size * 1.15
	var cup := node.get_child(0) as Node3D
	cup.position = Vector3(sin(_time * 61.0) * 0.010, sin(_time * 53.0) * 0.008, 0.0)
	cup.rotation = Vector3(0.30, 0.0, sin(_time * 47.0) * 0.13)
	for k in range(2):
		var side: float = 1.0 if k == 0 else -1.0
		var mark := node.get_child(1 + k) as Node3D
		mark.position = Vector3(side * (0.165 + 0.02 * float(int(_time * 14.0) % 2)), 0.055, 0.0)
		mark.scale = Vector3(side, 1.0, 1.0)


func _build_cursor(node: Node3D) -> void:
	_sign_root().add_child(node)
	var arrow: Mesh = _mesh("mouse_arrow", func(clay: Clay) -> void:
		var shape := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, -0.200), Vector2(0.046, -0.158), Vector2(0.080, -0.232), Vector2(0.112, -0.218), Vector2(0.080, -0.144), Vector2(0.142, -0.142)])
		clay.slab("mouse_arrow", shape, 0.022, Transform3D.IDENTITY, Color("fffaf0"), Clay.GLOW)
		clay.slab("mouse_arrow_back", Geometry2D.offset_polygon(shape, 0.014, Geometry2D.JOIN_ROUND)[0], 0.014, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.010)), INK, Clay.GLOW))
	for k in range(4):
		_add(node, arrow)
	_letter(node, "500%", 0.13, Color("ff6a4a"))


## 화살표가 몸짓과 같은 박자로 휙 건너뛰고, 잔상이 뒤따른다.
func _move_cursor(node: Node3D, size: float, _delta: float) -> void:
	for k in range(4):
		var beat: float = maxf(_time * 1.5 - 0.035 * k, 0.0)
		var index: int = int(beat)
		var go: float = smoothstep(0.0, 0.16, fmod(beat, 1.0))
		var arrow := node.get_child(k) as Node3D
		arrow.position = _cursor_spot(index - 1).lerp(_cursor_spot(index), go) + Vector3(0.0, 0.0, 0.16 - 0.01 * k)
		arrow.scale = Vector3.ONE * size * (1.0 - 0.20 * k)
		arrow.visible = k == 0 or (go > 0.02 and go < 0.98)
	var text := node.get_child(4) as Node3D
	text.position = Vector3(0.42, 0.02 + 0.02 * sin(_time * 8.0), 0.0)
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


## 터진 뒤 얼굴과 머리카락이 검게 그을린다.
func _blacken() -> void:
	var power: float = _card.power("soot")
	if power <= 0.01:
		for part in _soot_parts:
			if is_instance_valid(part) and part.material_overlay == _soot: part.material_overlay = null
		_soot_parts.clear()
		return
	if _soot_parts.is_empty():
		if _soot == null:
			if _soot_code == null:
				_soot_code = Shader.new()
				_soot_code.code = SOOT_SHADER
			_soot = ShaderMaterial.new()
			_soot.shader = _soot_code
		for mesh: Node in _rig.find_children("*", "MeshInstance3D", true, false):
			var title := String(mesh.name)
			if title.begins_with("CardFx") or title.begins_with("Eye") or title.begins_with("Pupil") or title.begins_with("Teeth") or title.begins_with("Mouth"):
				continue
			_soot_parts.append(mesh)
	_cover(_soot_parts, _soot)
	_soot.set_shader_parameter("power", power)
