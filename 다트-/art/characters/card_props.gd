extends RefCounted
## [카드 소품 — 2026-12-19 사용자 "다른 카드들도 시각적으로 모션이나 효과로 보여줄 수 있는 걸 바꿔줘"] 디자인 담당 소유.
## class_name 을 만들지 않고 preload 로 부른다. 몸짓은 card_motion.gd, 여기는 몸에 붙거나 떠 있는 물건만 맡는다.
##
## [무엇이 언제 보이나] PROPS 표의 이름마다 세기(0~1)를 매 프레임 정한다(_wants). 0 보다 크면 만들어 톡 튀어나오고, 0 이면 들어간다.
##   만드는 함수 _build_<이름> · 매 프레임 움직이는 함수 _move_<이름>(없으면 가만히 있다).
## [좌표] 몸에 붙는 것은 쉬는 자세 뼈대 공간(m, 정면 −Z · 오른쪽 +X)에 빚고 뼈에 건다 → 고개를 숙이면 같이 숙는다.
##   떠 있는 표시(_signs)는 머리 꼭대기 위에서 늘 보는 사람 쪽으로 돌아선다.
## [큰 소품] 밧줄 · 과녁판 · 낚싯대 · 햇살 · 달팽이 집처럼 몸보다 크거나 몸을 감는 것은 이 파일을 이어받은 card_gear.gd 에 있다.
##   PlayerView 는 card_gear.gd 를 만든다.
## [무게] 처음 걸릴 때 한 번 만들고 그 뒤로는 숨겼다 보였다만 한다. 메시는 모두가 같이 쓴다(_shared).
## [정전] 메시라서 정전 선 그림(game/match/blackout_outline.gd)에도 그대로 흰 선으로 나온다.

const Clay = preload("res://art/characters/outfit_clay.gd")
const RoundKit = preload("res://art/pub/round_kit.gd")
const CardMotion = preload("res://art/characters/card_motion.gd")
const CharacterLooks = preload("res://art/characters/character_looks.gd")
const SpiritBody = preload("res://art/characters/spirit_body.gd")
const FONT: String = "res://art/fonts/Jua-Regular.ttf"

## 튀어나오고 들어가는 시간(초).
const POP_SECONDS: float = 0.22
## 머리 위에 잠깐 뜨는 표시(PlayerView.play_card_gesture)가 남아 있는 시간(초).
const SIGNS := {"hit": 0.9, "clock": 3.5, "dots": 1.5, "lost": 1.8}
const INK := Color("2a1a14")
## 여러 장이 걸려 머리 위가 붐비면 비켜서는 표시: 이름 → [[같이 떠 있는 것들, 비키는 만큼(보는 사람 기준 오른쪽 · 위, m)], ...].
## 먼저 맞는 줄 하나만 따른다. 잠깐 뜨는 표시(느낌표 · 시계 · 점 · 빈 카드)는 머리 왼쪽 위로 옮긴다.
const FLASH_ASIDE: Array = [[["sleep", "stars", "question", "bubbles", "cursor", "count"], Vector3(-0.72, 0.10, 0.0)]]
const ASIDE := {
	"hit": FLASH_ASIDE, "clock": FLASH_ASIDE, "dots": FLASH_ASIDE, "lost": FLASH_ASIDE,
	"sleep": [[["count"], Vector3(-0.50, 0.10, 0.0)], [["question", "bubbles"], Vector3(0.24, 0.0, 0.0)], [["stars"], Vector3(0.08, 0.15, 0.0)]],
	"question": [[["stars"], Vector3(0.0, 0.12, 0.0)]],
	"hiccup": [[["stars", "question"], Vector3(0.0, 0.18, 0.0)]],
	"cursor": [[["sleep", "stars", "question", "bubbles", "count"], Vector3(0.14, -0.20, 0.0)]],
}
## 눈꺼풀 반지름(m). 눈알(0.0335)보다 조금 크고 안경알(눈에서 2cm 앞)보다 안쪽이다.
const LID_RADIUS: float = 0.0368

var _model: Node3D
var _rig: Skeleton3D
var _motion: CharacterMotion
var _card: CardMotion
var _layers: int = 1
var _time: float = 0.0
## 이름 → {"node": Node3D, "shown": 0~1}
var _props: Dictionary = {}
var _signs: Node3D
var _flash: String = ""
var _flash_left: float = 0.0
## 이름 → 지금 비켜선 만큼(ASIDE) · 지금 움직이는 표시가 비켜선 만큼(_move_ 함수가 더해 쓴다).
var _asides: Dictionary = {}
var _aside := Vector3.ZERO
## 혼이 빠져나온 정도(0~1).
var _spirit_out: float = 0.0
static var _shared: Dictionary = {}


func _init(model: Node3D, motion: CharacterMotion) -> void:
	_model = model
	_motion = motion
	_card = motion.card
	_rig = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D


## 머리 위에 표시를 잠깐 띄운다(SIGNS).
func flash(sign_name: String) -> void:
	if SIGNS.has(sign_name):
		_flash = sign_name
		_flash_left = SIGNS[sign_name]


func _wants() -> Dictionary:
	var voice: float = float(_card.effects.get("voice_pitch", 1.0))
	var dizzy: float = _card.power("dizzy")
	var drinking: bool = _card.gesture == "gulp" or _card.gesture == "toast"
	return {
		"sleep": _card.power("drowsy"), "lids": maxf(maxf(_card.power("drowsy"), _card.power("empty")), _card.power("drunk")),
		"weight": _card.power("heavy"), "stars": dizzy, "spiral_eyes": dizzy, "blush": _card.power("drunk"), "bubbles": _card.power("drunk"),
		"hiccup": _card.power("hiccup"), "question": _card.power("confused"), "gust": _card.power("wind"),
		"steam": _card.power("strong"), "wings": _card.power("fast"),
		"scope": _card.power("scope"), "ghost": maxf(_card.power("empty"), _spirit_out),
		"tape": float(bool(_card.effects.get("mute", false))), "balloon": float(voice > 1.01), "horns": float(voice < 0.99),
		"glass": float(drinking and _card.gesture_time < 1.15),
		"hit": float(_flash == "hit"), "clock": float(_flash == "clock"),
		"dots": float(_flash == "dots"), "lost": float(_flash == "lost"),
	}


## 매 프레임(PlayerView._show_card_effects).
func advance(delta: float) -> void:
	if DisplayServer.get_name() == "headless" or not _model.is_inside_tree():
		return
	_time += delta
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0: _flash = ""
	var wants: Dictionary = _wants()
	var placed: bool = false
	for name: String in wants:
		var want: float = 1.0 if float(wants[name]) > 0.02 else 0.0
		if not _props.has(name):
			if want <= 0.0:
				continue
			_props[name] = {"node": _make(name), "shown": 0.0}
		var prop: Dictionary = _props[name]
		var shown: float = move_toward(prop.shown, want, delta / POP_SECONDS)
		if shown <= 0.0 and prop.shown <= 0.0:
			continue
		prop.shown = shown
		var node: Node3D = prop.node
		node.visible = shown > 0.0
		for part: Node3D in node.get_meta(&"worn", []):
			part.visible = node.visible
		if not node.visible:
			continue
		if not placed:
			placed = true
			_place_signs()
		var size: float = _pop(shown)
		if ASIDE.has(name): _aside = _step_aside(name, delta)
		if has_method("_move_" + name):
			call("_move_" + name, node, size, delta)
		else:
			node.scale = Vector3.ONE * size


## 지금 보이는가(들어가는 중도 보이는 것으로 친다).
func _seen(name: String) -> bool:
	return _props.has(name) and float(_props[name].shown) > 0.0


## 옆에 다른 표시가 뜨면 그 자리를 부드럽게 비켜 준다.
func _step_aside(name: String, delta: float) -> Vector3:
	var want := Vector3.ZERO
	for rule: Array in ASIDE[name]:
		if (rule[0] as Array).any(_seen):
			want = rule[1]
			break
	_asides[name] = (_asides.get(name, want) as Vector3).lerp(want, 1.0 - exp(-14.0 * delta))
	return _asides[name]


## 톡 튀어나오는 크기(끝에서 살짝 넘쳤다 돌아온다).
static func _pop(amount: float) -> float:
	var u: float = amount - 1.0
	return maxf(0.001, 1.0 + 2.7 * u * u * u + 1.7 * u * u)


func _make(name: String) -> Node3D:
	var body := _rig.find_child("Body", true, false) as MeshInstance3D
	_layers = body.layers if body != null else 1
	var node := Node3D.new()
	node.name = "CardFx_" + name
	call("_build_" + name, node)
	for mesh: Node in node.find_children("*", "VisualInstance3D", true, false):
		(mesh as VisualInstance3D).layers = _layers
		if mesh is GeometryInstance3D:
			(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## 뼈에 거는 받침(쉬는 자세 좌표로 쓴다). 꾸미기를 다시 입어도(PlayerOutfit.undress) 안 지워지게 이름이 다르다.
func _on_bone(bone: String) -> Node3D:
	var holder_name: String = "CardFxBone_" + bone.replace(".", "_")
	var holder := _rig.get_node_or_null(holder_name)
	if holder != null:
		return holder.get_child(0) as Node3D
	var attach := BoneAttachment3D.new()
	attach.name = holder_name
	_rig.add_child(attach)
	attach.bone_name = bone
	var rest := Node3D.new()
	rest.transform = _rig.get_bone_global_rest(_rig.find_bone(bone)).affine_inverse()
	attach.add_child(rest)
	return rest


## 소품의 일부를 뼈에 직접 단다. 소품 노드의 자식이 아니어도 같이 나타나고 사라진다.
func _wear(node: Node3D, bone: String, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var part := _add(_on_bone(bone), mesh, at)
	part.layers = _layers
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta(&"worn", node.get_meta(&"worn", []) + [part])
	return part


## 떠 있는 표시의 받침: 머리 꼭대기(왕머리 · 앉기 · 숙이기를 따라간다)에서 보는 사람 쪽으로 돌아선다.
func _sign_root() -> Node3D:
	if _signs == null:
		_signs = Node3D.new()
		_signs.name = "CardFx_signs"
		_model.add_child(_signs)
	return _signs


func _place_signs() -> void:
	if _signs == null:
		return
	var top: Vector3 = _motion.head_top if _motion.head_top_ready else _model.global_transform * Vector3(0.0, 1.81, 0.0)
	var size: float = _model.global_basis.x.length()
	var camera := _model.get_viewport().get_camera_3d()
	var turn := Basis.IDENTITY
	if camera != null:
		var away: Vector3 = camera.global_position - top
		turn = Basis(Vector3.UP, atan2(away.x, away.z))
	_signs.global_transform = Transform3D(turn.scaled(Vector3.ONE * size), top)


static func _mesh(key: String, build: Callable) -> ArrayMesh:
	if not _shared.has(key):
		var clay := Clay.new()
		build.call(clay)
		_shared[key] = clay.commit()
	return _shared[key]


static func has_mesh(key: String) -> bool:
	return _shared.has(key)


static func _add(parent: Node3D, mesh: Mesh, at: Vector3 = Vector3.ZERO, material: Material = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = material
	parent.add_child(node)
	return node


static func _flat(color: Color) -> StandardMaterial3D:
	var key: String = "flat_" + color.to_html()
	if not _shared.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = color
		if color.a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared[key] = material
	return _shared[key]


## 두꺼운 입체 글자 한 벌: 밝은 글자 뒤에 어두운 글자를 조금 크게 깔아 벽지가 밝아도 어두워도 읽힌다.
static func _letter(parent: Node3D, text: String, height: float, color: Color) -> Node3D:
	var key: String = "text_" + text
	if not _shared.has(key):
		var face := TextMesh.new()
		face.font = load(FONT)
		face.font_size = 64
		face.pixel_size = 1.0 / 64.0
		face.depth = 0.16
		face.curve_step = 4.0
		face.text = text
		_shared[key] = face
	var root := Node3D.new()
	root.scale = Vector3.ONE * height
	parent.add_child(root)
	_add(root, _shared[key], Vector3(0, 0, 0.05), _flat(color))
	for offset: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_add(root, _shared[key], Vector3(offset.x * 0.05, offset.y * 0.05, -0.06), _flat(INK))
	return root


static func _star_outline(radius: float) -> PackedVector2Array:
	var corners := PackedVector2Array()
	var radii := PackedFloat32Array()
	for k in range(10):
		var angle: float = PI / 2.0 + TAU * k / 10.0
		corners.append(Vector2(cos(angle), sin(angle)) * (radius if k % 2 == 0 else radius * 0.5))
		radii.append(radius * 0.1)
	return RoundKit.rounded_polygon(corners, radii)


# ─────────────────────────── 졸림: Z z z · 코 방울 ───────────────────────────

func _build_sleep(node: Node3D) -> void:
	_sign_root().add_child(node)
	for k in range(3):
		_letter(node, "Z", 0.16, Color("bfe4ff"))
	var nose := _add(_on_bone("head"), _mesh("snot", func(clay: Clay) -> void:
		clay.ball(Vector3.ZERO, Vector3.ONE * 0.05, Color(0.78, 0.92, 1.0, 0.55), Clay.GLASS)), Vector3(0.030, 1.520, -0.262))
	nose.name = "SnotBubble"
	nose.layers = _layers
	nose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta(&"nose", nose)


func _move_sleep(node: Node3D, size: float, _delta: float) -> void:
	node.position = _aside
	for k in range(3):
		var u: float = fmod(_time * 0.42 + float(k) / 3.0, 1.0)
		var letter := node.get_child(k) as Node3D
		letter.position = Vector3(0.10 + u * 0.30 + sin(u * 9.0) * 0.03, 0.04 + u * 0.52, 0.0)
		letter.rotation.z = sin(u * 7.0 + float(k)) * 0.25
		letter.scale = Vector3.ONE * (0.09 + 0.15 * u) * sin(minf(u * 1.25, 1.0) * PI) ** 0.5 * size + Vector3.ONE * 0.0001
	# 코 방울: 깊이 잠들수록 부풀고, 퍼뜩 깨는 순간 터진다.
	var nose: MeshInstance3D = node.get_meta(&"nose")
	nose.visible = _card.sleep > 0.12
	nose.scale = Vector3.ONE * maxf(_card.sleep * (0.9 + 0.12 * sin(_time * 6.0)), 0.001)


## 눈꺼풀: 눈알보다 조금 큰 반쪽 공. 귀에서 귀로 가는 축으로 돌아 내려오며 눈을 덮는다(피부색은 캐릭터마다 다르다).
func _build_lids(node: Node3D) -> void:
	_on_bone("head").add_child(node)
	var id: String = str(_model.get_meta("character", "base"))
	var skin := Color(str((CharacterLooks.LOOKS.get(id, CharacterLooks.LOOKS["base"]) as Dictionary).skin))
	var lid: Mesh = _mesh("lid_" + id, func(clay: Clay) -> void:
		var dome := PackedVector2Array()
		for k in range(8):
			var a: float = PI / 2.0 * k / 7.0
			dome.append(Vector2(cos(a), sin(a)) * LID_RADIUS)
		clay.lathe(dome, Transform3D.IDENTITY, skin, Clay.MATTE, 20)
		# 속눈썹 줄: 덮인 끝을 어둡게 둘러 감은 눈이 선으로 읽힌다.
		var lash := PackedVector3Array()
		for k in range(13):
			var a: float = PI * k / 12.0
			lash.append(Vector3(cos(a), 0.0, -sin(a)) * LID_RADIUS)
		clay.tube(lash, [0.0028], INK, Clay.MATTE, false, 6))
	for side: float in [1.0, -1.0]:
		_add(node, lid, Vector3(0.063 * side, 1.590, -0.1945))


func _move_lids(node: Node3D, size: float, _delta: float) -> void:
	# 졸음 = 깊이 잠들수록 감긴다 · 취함 = 반쯤 감김 · 혼이 빠짐 = 거의 감김. 0 = 위에 걸침, 1 = 다 감음.
	var shut: float = maxf(maxf((0.42 + 0.62 * _card.sleep) * _card.power("drowsy"), 0.95 * _card.power("empty")), 0.46 * _card.power("drunk"))
	node.visible = size > 0.4
	for k in range(2):
		(node.get_child(k) as Node3D).rotation.x = lerpf(0.75, -0.62, minf(shut, 1.0))


# ─────────────────────────── 어지러움: 도는 별 · 빙글 눈 ───────────────────────────

func _build_stars(node: Node3D) -> void:
	_model.add_child(node)
	var star: Mesh = _mesh("star", func(clay: Clay) -> void:
		clay.slab("card_star", _star_outline(0.062), 0.022, Transform3D.IDENTITY, Color("ffd23e"), Clay.GLOW)
		clay.slab("card_star_back", _star_outline(0.078), 0.012, Transform3D.IDENTITY, Color("7a4a10"), Clay.GLOW))
	for k in range(5):
		_add(node, star)


func _move_stars(node: Node3D, size: float, _delta: float) -> void:
	var top: Vector3 = _motion.head_top if _motion.head_top_ready else _model.global_transform * Vector3(0.0, 1.81, 0.0)
	node.position = _model.to_local(top) + Vector3(0.0, 0.07, 0.0)
	for k in range(5):
		var a: float = _time * 4.2 + TAU * k / 5.0
		var star := node.get_child(k) as Node3D
		star.position = Vector3(cos(a) * 0.27, sin(a * 2.0) * 0.035, sin(a) * 0.27)
		star.rotation = Vector3(0.0, -a * 1.6, sin(a) * 0.3)
		star.scale = Vector3.ONE * size


func _build_spiral_eyes(node: Node3D) -> void:
	_on_bone("head").add_child(node)
	var eye: Mesh = _mesh("spiral_eye", func(clay: Clay) -> void:
		clay.lathe(PackedVector2Array([Vector2(0.0, -0.004), Vector2(0.034, -0.004), Vector2(0.036, 0.0), Vector2(0.030, 0.005), Vector2(0.0, 0.006)]),
			Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO), Color("fff7e8"), Clay.GLOW, 20)
		var line := PackedVector3Array()
		for k in range(27):
			var a: float = TAU * 2.1 * k / 26.0
			line.append(Vector3(cos(a), sin(a), 0.0) * (0.003 + 0.027 * k / 26.0) + Vector3(0, 0, -0.0065))
		clay.tube(line, [0.0026], INK, Clay.GLOW, false, 6))
	for side: float in [1.0, -1.0]:
		var one := _add(node, eye, Vector3(0.068 * side, 1.592, -0.258))
		one.rotation.y = -0.22 * side


func _move_spiral_eyes(node: Node3D, size: float, _delta: float) -> void:
	for k in range(2):
		var eye := node.get_child(k) as Node3D
		eye.basis = Basis(Vector3.UP, -0.22 if k == 0 else 0.22) * Basis(Vector3.BACK, _time * (7.0 if k == 0 else -7.0)) * Basis.from_scale(Vector3.ONE * size)


# ─────────────────────────── 원샷: 볼 빨개짐 · 거품 · 잔 ───────────────────────────

func _build_blush(node: Node3D) -> void:
	_on_bone("head").add_child(node)
	var cheeks: Mesh = _mesh("blush", func(clay: Clay) -> void:
		for side: float in [1.0, -1.0]:
			clay.ball(Vector3(0.098 * side, 1.528, -0.205), Vector3(0.030, 0.020, 0.012), Color("f0503f"), Clay.MATTE, Basis(Vector3.UP, -0.75 * side)))
	_add(node, cheeks)


func _move_blush(node: Node3D, size: float, _delta: float) -> void:
	# 머리 가운데를 축으로 커지면 얼굴에서 떠 보인다 → 크기 대신 켜고 끄기만 한다.
	node.visible = size > 0.4


func _build_bubbles(node: Node3D) -> void:
	_sign_root().add_child(node)
	var bubble: Mesh = _mesh("beer_bubble", func(clay: Clay) -> void:
		clay.ball(Vector3.ZERO, Vector3.ONE * 0.042, Color(1.0, 0.82, 0.42, 0.62), Clay.GLASS)
		clay.ball(Vector3(-0.014, 0.016, 0.030), Vector3.ONE * 0.008, Color("fff6dc"), Clay.GLOW))
	for k in range(6):
		_add(node, bubble)


func _move_bubbles(node: Node3D, size: float, _delta: float) -> void:
	for k in range(6):
		var u: float = fmod(_time * 0.55 + float(k) * 0.618, 1.0)
		var bubble := node.get_child(k) as Node3D
		bubble.position = Vector3(sin(u * 8.0 + k * 2.0) * 0.06 + (fmod(k * 0.37, 1.0) - 0.5) * 0.34, -0.02 + u * 0.46, 0.0)
		# 끝에서 톡 터진다(잠깐 커졌다 사라짐).
		var burst: float = 1.0 + 0.6 * smoothstep(0.90, 0.97, u)
		bubble.scale = Vector3.ONE * (0.45 + 0.6 * fmod(k * 0.53, 1.0)) * smoothstep(0.0, 0.2, u) * burst * (0.0 if u > 0.97 else size) + Vector3.ONE * 0.0001


func _build_glass(node: Node3D) -> void:
	_model.add_child(node)
	_add(node, _mesh("shot_glass", func(clay: Clay) -> void:
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.012), Vector2(0.026, 0.012), Vector2(0.032, 0.070), Vector2(0.0, 0.070)]),
			Transform3D.IDENTITY, Color("f0a02c"), Clay.GLOW, 18)
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.030, 0.0), Vector2(0.040, 0.095), Vector2(0.036, 0.095), Vector2(0.028, 0.012), Vector2(0.0, 0.012)]),
			Transform3D.IDENTITY, Color(0.86, 0.94, 1.0, 0.24), Clay.GLASS, 18)))
	_on_bone("hand.R")
	_on_bone("hand.L")


func _move_glass(node: Node3D, size: float, _delta: float) -> void:
	# 손가락 쪽으로 조금 나간 자리(엄지와 검지 사이)에서 똑바로 서 있다가, 들이켤 때 얼굴 쪽으로 기운다.
	var bone: String = _card.lead_bone()
	var side: float = -1.0 if bone == "hand.L" else 1.0
	var holder: Node3D = _on_bone(bone)
	var t: float = _card.gesture_time
	var tip: float = smoothstep(0.30, 0.55, t) if _card.gesture == "gulp" else 0.15
	node.global_position = holder.global_transform * Vector3(0.558 * side, 0.665, -0.055)
	node.global_basis = _model.global_basis * Basis(Vector3.RIGHT, 1.35 * tip) * Basis.from_scale(Vector3.ONE * size * 1.25)


# ─────────────────────────── 딸꾹질 · 조작 반전: 말풍선 글자 ───────────────────────────

func _build_hiccup(node: Node3D) -> void:
	_sign_root().add_child(node)
	_letter(node, "딸꾹!", 0.17, Color("fff1cf"))


func _move_hiccup(node: Node3D, size: float, _delta: float) -> void:
	var kick: float = _card.hiccup
	# 오른쪽 위에 다른 표시가 있으면 왼쪽에서만 튀어나온다.
	var side: float = 1.0 if _card.hiccup_count % 2 == 0 and not (_seen("sleep") or _seen("cursor") or _seen("count")) else -1.0
	node.visible = kick > 0.06
	node.position = Vector3(0.22 * side, 0.12 + 0.10 * (1.0 - kick), 0.0) + _aside
	node.rotation.z = -0.18 * side
	node.scale = Vector3.ONE * size * smoothstep(0.04, 0.45, kick)


func _build_question(node: Node3D) -> void:
	_sign_root().add_child(node)
	_letter(node, "?", 0.24, Color("ffd84a"))
	_letter(node, "?", 0.17, Color("ff9d5c"))
	var arrow: Mesh = _mesh("swap_arrow", func(clay: Clay) -> void:
		var shape := PackedVector2Array([Vector2(-0.11, -0.022), Vector2(0.03, -0.022), Vector2(0.03, -0.055), Vector2(0.12, 0.0),
			Vector2(0.03, 0.055), Vector2(0.03, 0.022), Vector2(-0.11, 0.022)])
		clay.slab("card_arrow", shape, 0.02, Transform3D.IDENTITY, Color("8fd0ff"), Clay.GLOW)
		var back := PackedVector2Array()
		for point: Vector2 in shape: back.append(point + Vector2(signf(point.x - 0.02), signf(point.y)) * 0.012)
		clay.slab("card_arrow_back", back, 0.012, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.008)), INK, Clay.GLOW))
	_add(node, arrow)
	_add(node, arrow)


func _move_question(node: Node3D, size: float, _delta: float) -> void:
	node.position = _aside
	for k in range(2):
		var mark := node.get_child(k) as Node3D
		mark.position = Vector3(0.17 if k == 0 else -0.19, 0.10 + absf(sin(_time * 3.0 + k * 1.4)) * 0.07, 0.0)
		mark.rotation.z = sin(_time * 2.3 + k) * 0.28
		mark.scale = Vector3.ONE * (0.24 if k == 0 else 0.17) * size
	# 왼쪽과 오른쪽 화살표가 서로 자리를 바꾼다 — "조작이 뒤집혔다".
	for k in range(2):
		var way: float = 1.0 if k == 0 else -1.0
		var arrow := node.get_child(2 + k) as Node3D
		arrow.position = Vector3(way * sin(_time * 3.4) * 0.09, 0.36 + way * 0.055, 0.0)
		arrow.basis = Basis(Vector3.BACK, 0.0 if k == 0 else PI) * Basis.from_scale(Vector3.ONE * size * 0.85)


# ─────────────────────────── 바람 · 힘 · 이동 속도 ───────────────────────────

static func _streams(node: Node3D, mesh: Mesh, count: int) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = count
	var view := MultiMeshInstance3D.new()
	view.multimesh = many
	view.custom_aabb = AABB(Vector3(-1.6, -0.2, -1.6), Vector3(3.2, 2.8, 3.2))
	node.add_child(view)


func _build_gust(node: Node3D) -> void:
	_model.add_child(node)
	_streams(node, _mesh("gust", func(clay: Clay) -> void:
		clay.ball(Vector3.ZERO, Vector3(0.22, 0.0075, 0.0075), Color(0.90, 0.97, 1.0, 1.0), Clay.GLOW)), 12)
	var leaf: Mesh = _mesh("leaf", func(clay: Clay) -> void:
		clay.ball(Vector3.ZERO, Vector3(0.034, 0.005, 0.019), Color("c9772b"), Clay.MATTE))
	for k in range(3):
		_add(node, leaf)


## 바람 줄기가 몸 옆을 지나가고 마른 잎이 굴러 간다(부는 쪽 = 다트를 미는 쪽).
func _move_gust(node: Node3D, size: float, _delta: float) -> void:
	var blow: float = _card.blowing()
	var many: MultiMesh = (node.get_child(0) as MultiMeshInstance3D).multimesh
	for k in range(many.instance_count):
		var pace: float = 1.1 + 0.6 * fmod(k * 0.71, 1.0)
		var u: float = fmod(_time * pace + float(k) * 0.618, 1.0)
		var at := Vector3(blow * (u * 2.4 - 1.2), 0.25 + 1.6 * fmod(k * 0.381, 1.0) + sin(u * 5.0 + k) * 0.05, -0.45 + 0.9 * fmod(k * 0.537, 1.0))
		var grow: float = sin(u * PI) * size
		many.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(maxf(grow, 0.001), maxf(grow, 0.001), maxf(grow, 0.001))), at))
	for k in range(3):
		var leaf := node.get_child(1 + k) as Node3D
		var u: float = fmod(_time * 0.8 + float(k) * 0.37, 1.0)
		leaf.position = Vector3(blow * (u * 2.4 - 1.2), 0.5 + 0.45 * k + sin(u * 11.0 + k) * 0.16, -0.30 + 0.28 * k)
		leaf.rotation = Vector3(_time * 9.0 + k, _time * 6.0, _time * 7.0)
		leaf.scale = Vector3.ONE * maxf(sin(u * PI) * size, 0.001)


func _build_steam(node: Node3D) -> void:
	_on_bone("head").add_child(node)
	_streams(node, _mesh("steam", func(clay: Clay) -> void:
		clay.ball(Vector3.ZERO, Vector3.ONE * 0.05, Color("fff3e4"), Clay.MATTE)), 10)
	var flames := Node3D.new()
	node.add_child(flames)
	_streams(flames, _mesh("ember", func(clay: Clay) -> void:
		clay.ball(Vector3.ZERO, Vector3(0.010, 0.020, 0.010), Color("ff8a1f"), Clay.GLOW)), 14)


## 두 귀에서 김이 뿜어져 나오고, 발밑에서 불티가 올라온다.
func _move_steam(node: Node3D, size: float, _delta: float) -> void:
	var many: MultiMesh = (node.get_child(0) as MultiMeshInstance3D).multimesh
	for k in range(many.instance_count):
		var side: float = 1.0 if k % 2 == 0 else -1.0
		var u: float = fmod(_time * 1.5 + float(k) * 0.2, 1.0)
		var at := Vector3(side * (0.19 + u * 0.26), 1.575 + u * u * 0.16 + sin(u * 6.0 + k) * 0.02, -0.04)
		many.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * maxf((0.35 + u * 0.9) * (1.0 - u * u) * size, 0.001)), at))
	var flames := node.get_child(1) as Node3D
	flames.global_transform = _model.global_transform
	var embers: MultiMesh = (flames.get_child(0) as MultiMeshInstance3D).multimesh
	for k in range(embers.instance_count):
		var u: float = fmod(_time * (0.7 + 0.4 * fmod(k * 0.41, 1.0)) + float(k) * 0.618, 1.0)
		var a: float = float(k) * 2.4 + u * 1.2
		var out: float = 0.46 - 0.12 * u
		embers.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * maxf(sin(u * PI) * size, 0.001)), Vector3(cos(a) * out, 0.05 + u * 1.5, sin(a) * out)))


## 무게 증가: 다트를 쥔 손에 사슬로 매달린 쇠 추. 손을 들어도 늘 아래로 늘어진다.
func _build_weight(node: Node3D) -> void:
	_model.add_child(node)
	_on_bone("hand.R")
	_add(node, _mesh("hand_weight", func(clay: Clay) -> void:
		clay.lathe(PackedVector2Array([Vector2(0.0, -0.36), Vector2(0.092, -0.36), Vector2(0.100, -0.345), Vector2(0.070, -0.205), Vector2(0.060, -0.195), Vector2(0.0, -0.195)]),
			Transform3D.IDENTITY, Color("41474f"), Clay.METAL, 20)
		clay.lathe(PackedVector2Array([Vector2(0.085, -0.318), Vector2(0.095, -0.310), Vector2(0.090, -0.286), Vector2(0.081, -0.280)]), Transform3D.IDENTITY, Color("d9a13a"), Clay.METAL, 20)
		var loop := PackedVector3Array()
		for k in range(14):
			var a: float = TAU * k / 14.0
			loop.append(Vector3(cos(a) * 0.026, -0.178 + sin(a) * 0.026, 0.0))
		clay.tube(loop, [0.009], Color("7d858f"), Clay.METAL, true, 8)
		for k in range(5):
			clay.ball(Vector3(0.0, -0.022 - 0.030 * k, 0.0), Vector3(0.017, 0.020, 0.009), Color("9aa3ad"), Clay.METAL, Basis(Vector3.UP, PI / 2.0 * (k % 2)))))


func _move_weight(node: Node3D, size: float, _delta: float) -> void:
	var hand: Transform3D = _on_bone("hand.R").global_transform
	node.global_position = hand * Vector3(0.545, 0.700, -0.030)
	# 손이 움직이면 조금 늦게 따라와 흔들린다.
	var swing := Vector3(sin(_time * 2.3) * 0.10, 0.0, cos(_time * 1.9) * 0.07)
	node.global_basis = Basis(Vector3.UP, _model.global_rotation.y) * Basis.from_euler(swing) * Basis.from_scale(Vector3.ONE * size * _model.global_basis.y.length())


func _build_wings(node: Node3D) -> void:
	_model.add_child(node)
	var wing: Mesh = _mesh("shoe_wing", func(clay: Clay) -> void:
		# 뿌리(원점)에서 뒤쪽 위로 부채처럼 펼친 깃털 넷. 아래 깃털일수록 짧다.
		for k in range(4):
			var turn := Basis(Vector3.RIGHT, -0.25 - 0.30 * k)
			var length: float = 0.052 + 0.018 * k
			clay.ball(turn * Vector3(0.0, 0.0, length * 0.92), Vector3(0.009, 0.021, length), Color("fffaf0"), Clay.MATTE, turn)
		clay.ball(Vector3(0.0, 0.004, 0.010), Vector3(0.014, 0.024, 0.026), Color("f2c14a"), Clay.SHINY))
	for bone: String in ["foot.R", "foot.L"]:
		var side: float = 1.0 if bone == "foot.R" else -1.0
		var one := _add(_on_bone(bone), wing, Vector3(0.184 * side, 0.085, 0.035))
		one.layers = _layers
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.set_meta(StringName("wing_" + ("R" if side > 0.0 else "L")), one)
	_streams(node, _mesh("speed_line", func(clay: Clay) -> void:
		clay.ball(Vector3.ZERO, Vector3(0.007, 0.007, 0.20), Color("fff2c9"), Clay.GLOW)), 8)


func _move_wings(node: Node3D, size: float, _delta: float) -> void:
	for side: String in ["R", "L"]:
		var wing: MeshInstance3D = node.get_meta(StringName("wing_" + side))
		wing.visible = node.visible
		var out: float = 1.0 if side == "R" else -1.0
		wing.basis = Basis(Vector3.BACK, -out * (0.10 + 0.50 * absf(sin(_time * 17.0)))) * Basis.from_scale(Vector3(out, 1, 1) * size)
	# 달릴 때만 등 뒤로 속도선이 흐른다.
	var run: float = clampf(_card.moving * 1.6 - 0.3, 0.0, 1.0) * size
	var many: MultiMesh = (node.get_child(0) as MultiMeshInstance3D).multimesh
	for k in range(many.instance_count):
		var u: float = fmod(_time * 2.6 + float(k) * 0.618, 1.0)
		var at := Vector3(0.62 * (fmod(k * 0.37, 1.0) - 0.5), 0.35 + 1.2 * fmod(k * 0.53, 1.0), 0.15 + u * 0.95)
		many.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * maxf(sin(u * PI) * run, 0.001)), at))


# ─────────────────────────── 얼굴 · 몸에 다는 것 ───────────────────────────

## 망원경: 한쪽 눈에 대는 세 칸짜리 놋쇠 통과 머리끈.
func _build_scope(node: Node3D) -> void:
	_on_bone("head").add_child(node)
	var tube := _add(node, _mesh("telescope", func(clay: Clay) -> void:
		var along := Basis(Vector3.RIGHT, -PI / 2.0)
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.040, 0.0), Vector2(0.044, 0.02), Vector2(0.036, 0.03), Vector2(0.034, 0.12), Vector2(0.0, 0.12)]),
			Transform3D(along, Vector3.ZERO), Color("6b3a22"), Clay.SHINY, 18)
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.12), Vector2(0.046, 0.12), Vector2(0.046, 0.14), Vector2(0.042, 0.145), Vector2(0.042, 0.25), Vector2(0.0, 0.25)]),
			Transform3D(along, Vector3.ZERO), Color("c9962f"), Clay.METAL, 18)
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.25), Vector2(0.056, 0.25), Vector2(0.058, 0.275), Vector2(0.051, 0.28), Vector2(0.051, 0.38), Vector2(0.060, 0.385), Vector2(0.060, 0.41), Vector2(0.050, 0.41), Vector2(0.0, 0.405)]),
			Transform3D(along, Vector3.ZERO), Color("e0b04a"), Clay.METAL, 18)
		clay.ball(Vector3(0, 0, -0.404), Vector3(0.048, 0.048, 0.012), Color("9fdcff"), Clay.GLOW)), Vector3(-0.068, 1.592, -0.245))
	tube.rotation = Vector3(0.0, 0.0, 0.0)


func _move_scope(node: Node3D, size: float, _delta: float) -> void:
	# 통이 안에서 밖으로 늘어나며 나온다.
	var tube := node.get_child(0) as Node3D
	tube.scale = Vector3(minf(size * 1.4, 1.0), minf(size * 1.4, 1.0), size)


## 유체이탈: 몸에서 빠져나온 혼(spirit_body.gd). 카드가 풀리면 다시 몸속으로 들어간다.
func _build_ghost(node: Node3D) -> void:
	_model.add_child(node)
	var spirit := SpiritBody.new()
	spirit.name = "Spirit"
	node.add_child(spirit)
	spirit.copy(_rig)


## [2026-12-20 피드백] 하얀 물방울 대신 그 사람과 똑같은 반투명한 몸이 빠져나온다(spirit_body.gd).
func _move_ghost(node: Node3D, _size: float, delta: float) -> void:
	_spirit_out = move_toward(_spirit_out, 1.0 if _card.power("empty") > 0.02 else 0.0, delta / 0.9)
	# 혼이 빠진 본인 화면은 카메라가 바로 이 자리로 빠져나온다(card_screen_effects.gd OUTBODY) → 눈앞을 막지 않게 감춘다.
	var camera := _model.get_viewport().get_camera_3d()
	node.visible = camera == null or camera.global_position.distance_to(_model.global_transform * Vector3(-0.2, 1.8, 0.35)) > 1.5
	(node.get_child(0) as Node3D).call("float_on", smoothstep(0.0, 1.0, _spirit_out), delta)


## 강제 음소거: 입에 X 자로 붙인 테이프.
func _build_tape(node: Node3D) -> void:
	_on_bone("head").add_child(node)
	_add(node, _mesh("tape", func(clay: Clay) -> void:
		for turn: float in [0.62, -0.62]:
			var strip := PackedVector3Array()
			for k in range(9):
				var x: float = lerpf(-0.064, 0.064, k / 8.0)
				strip.append(Vector3(x * cos(turn), x * sin(turn), 15.0 * pow(x * cos(turn), 2.0) - 0.003 * signf(turn)))
			clay.tube(strip, [0.0150], Color("e9e2cf"), Clay.MATTE, false, 8, Vector2(0.2, 1.0), Vector3(-sin(turn), cos(turn), 0.0))), Vector3(0.0, 1.436, -0.252))


func _move_tape(node: Node3D, size: float, _delta: float) -> void:
	(node.get_child(0) as Node3D).scale = Vector3.ONE * size


## 목소리 변조 · 헬륨(높은 목소리): 등에 묶인 풍선.
func _build_balloon(node: Node3D) -> void:
	_model.add_child(node)
	_add(node, _mesh("balloon", func(clay: Clay) -> void:
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.018, 0.004), Vector2(0.012, 0.022), Vector2(0.07, 0.085), Vector2(0.128, 0.19), Vector2(0.128, 0.27), Vector2(0.085, 0.345), Vector2(0.0, 0.372)]),
			Transform3D.IDENTITY, Color("ff5f6d"), Clay.SHINY, 22)
		clay.ball(Vector3(-0.058, 0.275, 0.090), Vector3(0.018, 0.034, 0.010), Color("ffe4e2"), Clay.GLOW)))
	var string_mesh := CylinderMesh.new()
	string_mesh.top_radius = 0.004
	string_mesh.bottom_radius = 0.004
	string_mesh.height = 1.0
	string_mesh.radial_segments = 5
	string_mesh.rings = 1
	_add(node, string_mesh, Vector3.ZERO, _flat(Color("efe6d2")))


func _move_balloon(node: Node3D, size: float, _delta: float) -> void:
	var from := Vector3(0.10, 1.26, 0.10)
	var to := Vector3(0.30 + sin(_time * 1.3) * 0.05, 1.98 + sin(_time * 2.1) * 0.03, 0.26 + cos(_time * 1.1) * 0.04)
	var balloon := node.get_child(0) as Node3D
	balloon.position = from.lerp(to, minf(size, 1.0))
	balloon.rotation = Vector3(sin(_time * 1.1) * 0.08, 0.0, -0.10 + sin(_time * 1.3) * 0.10)
	balloon.scale = Vector3.ONE * size
	var line := node.get_child(1) as Node3D
	var span: Vector3 = balloon.position - from
	line.position = from + span * 0.5
	line.basis = Basis(Quaternion(Vector3.UP, span.normalized())) * Basis.from_scale(Vector3(1.0, maxf(span.length(), 0.001), 1.0))


## 목소리 변조 · 괴물(낮은 목소리): 머리에 돋은 뿔.
func _build_horns(node: Node3D) -> void:
	_on_bone("head").add_child(node)
	var horn: Mesh = _mesh("horn", func(clay: Clay) -> void:
		var path := PackedVector3Array()
		var radii: Array = []
		for k in range(9):
			var u: float = k / 8.0
			path.append(Vector3(0.135 * sin(u * 2.0), 0.235 * u, -0.03 * u))
			radii.append(0.043 * (1.0 - u) + 0.004)
		clay.tube(path, radii, Color("8f2f3c"), Clay.SHINY, false, 12, Vector2.ONE, Vector3.BACK, func(index: int, _angle: float) -> Color:
			return Color("f2d9a8") if index % 3 == 2 else Color("8f2f3c")))
	for side: float in [1.0, -1.0]:
		var one := _add(node, horn, Vector3(0.128 * side, 1.690, -0.085))
		one.scale.x = side


func _move_horns(node: Node3D, size: float, _delta: float) -> void:
	for k in range(2):
		(node.get_child(k) as Node3D).scale = Vector3(1.0 if k == 0 else -1.0, 1.0, 1.0) * size


## 가슴 과녁이 덮는 동그라미 안에서 셔츠가 가장 튀어나온 앞면 z(쉬는 자세 모델 좌표). 가운데보다 옆이 더 나온 셔츠가 있다.
## 겉면 지도(outfit_extras.gd _relief)는 처음 만들 때 0.1초가 걸려 카드를 쓰는 순간 화면이 멈칫했다 → 꼭짓점만 한 번 훑는다.
func _chest_front(center: Vector2, radius: float) -> float:
	var shirt := _model.find_child("Top_01", true, false) as MeshInstance3D
	if shirt == null or shirt.mesh == null:
		return -0.11
	var key: String = "chest_%d" % shirt.mesh.get_instance_id()
	if not _shared.has(key):
		var front: float = -0.06
		for surface in range(shirt.mesh.get_surface_count()):
			for p: Vector3 in shirt.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				if p.z < front and Vector2(p.x, p.y).distance_squared_to(center) < radius * radius:
					front = p.z
		_shared[key] = front
	return _shared[key]


# ─────────────────────────── 카드를 쓰고 당한 순간 ───────────────────────────

## 머리 바로 위에는 이름표(ui/name_plates.gd)가 떠 있다 → 표시는 머리 옆 위에 띄운다.
func _bounce(node: Node3D, size: float, aside: float = 0.30) -> void:
	node.position = Vector3(aside, 0.02 + 0.02 * sin(_time * 9.0), 0.0) + _aside
	node.scale = Vector3.ONE * size


func _build_hit(node: Node3D) -> void:
	_sign_root().add_child(node)
	_letter(node, "!", 0.34, Color("ff5a3c"))


func _move_hit(node: Node3D, size: float, _delta: float) -> void:
	_bounce(node, size, 0.27)
	node.rotation.z = -0.16 + sin(_time * 34.0) * 0.10


func _build_clock(node: Node3D) -> void:
	_sign_root().add_child(node)
	_add(node, _mesh("clock", func(clay: Clay) -> void:
		var along := Basis(Vector3.RIGHT, PI / 2.0)
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.135, 0.0), Vector2(0.142, 0.012), Vector2(0.135, 0.030), Vector2(0.0, 0.030)]), Transform3D(along, Vector3.ZERO), Color("c8402f"), Clay.GLOW, 28)
		clay.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.112, 0.0), Vector2(0.112, 0.036), Vector2(0.0, 0.036)]), Transform3D(along, Vector3.ZERO), Color("fff4dc"), Clay.GLOW, 28)
		for side: float in [1.0, -1.0]:
			clay.ball(Vector3(0.085 * side, 0.135, 0.012), Vector3(0.040, 0.030, 0.026), Color("c8402f"), Clay.GLOW, Basis(Vector3.BACK, -0.6 * side))))
	for size: Vector2 in [Vector2(0.092, 0.011), Vector2(0.060, 0.014)]:
		var hand := Node3D.new()
		node.add_child(hand)
		var box := BoxMesh.new()
		box.size = Vector3(size.y, size.x, 0.008)
		_add(hand, box, Vector3(0.0, size.x * 0.5, 0.042), _flat(INK))


## 시곗바늘이 휙휙 돌아간다 — 남은 시간이 깎였다.
func _move_clock(node: Node3D, size: float, _delta: float) -> void:
	_bounce(node, size, 0.36)
	node.rotation.z = sin(_time * 40.0) * 0.06
	(node.get_child(1) as Node3D).rotation.z = -_time * 16.0
	(node.get_child(2) as Node3D).rotation.z = -_time * 3.0


func _build_dots(node: Node3D) -> void:
	_sign_root().add_child(node)
	var dot: Mesh = _mesh("dot", func(clay: Clay) -> void:
		clay.ball(Vector3.ZERO, Vector3.ONE * 0.042, INK, Clay.GLOW)
		clay.ball(Vector3(0, 0, 0.016), Vector3.ONE * 0.033, Color("f4ead2"), Clay.GLOW))
	for k in range(3):
		_add(node, dot)


func _move_dots(node: Node3D, size: float, _delta: float) -> void:
	node.position = _aside
	for k in range(3):
		var dot := node.get_child(k) as Node3D
		dot.position = Vector3(0.22 + 0.11 * k, 0.02 + 0.03 * maxf(0.0, sin(_time * 6.0 - k * 0.9)), 0.0)
		dot.scale = Vector3.ONE * size


## 소매치기: 텅 빈 카드 자리(점선 카드)가 머리 위에서 흔들린다.
func _build_lost(node: Node3D) -> void:
	_sign_root().add_child(node)
	_add(node, _mesh("lost_card", func(clay: Clay) -> void:
		var half := Vector2(0.085, 0.12)
		var corners: Array[Vector2] = [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]
		for side in range(4):
			var a: Vector2 = corners[side]
			var b: Vector2 = corners[(side + 1) % 4]
			for k in range(3):
				var from: Vector2 = a.lerp(b, (k + 0.18) / 3.0)
				var to: Vector2 = a.lerp(b, (k + 0.82) / 3.0)
				clay.rod(Vector3(from.x, from.y, 0), Vector3(to.x, to.y, 0), 0.015, INK, Clay.GLOW)
				clay.rod(Vector3(from.x, from.y, 0.008), Vector3(to.x, to.y, 0.008), 0.010, Color("fff1cf"), Clay.GLOW)))
	_letter(node, "?", 0.13, Color("ffd84a"))


func _move_lost(node: Node3D, size: float, _delta: float) -> void:
	_bounce(node, size, 0.33)
	node.rotation.z = sin(_time * 5.0) * 0.16
