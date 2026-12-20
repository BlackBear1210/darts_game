extends RefCounted
## 정전 카드: 깜깜한 방에서 사람 · 다트머신 · 다트를 검은 덩어리와 흰 바깥 윤곽선으로만 보인다(2026-12-19).
##
## 사용자 "정전이 나면 플레이어들의 테두리만 흰색으로 — 어디 있는지만 알고 누가 누구인지는 모르게, 선만 따놓은 느낌으로.
## 다트머신도 어떻게 생겼는지, 어디 있는지 알 수 있게." → 다시 "다트머신의 점수가 보이면 안 된다. 머신이나 캐릭터의 **실루엣만** 보여야 한다."
##
## [그리는 법] 두 단계다. 원래 재질은 손대지 않고 material_override 만 얹었다가 정전이 끝나면 그대로 돌려놓는다.
##   1) 표시 재질(MARK_SHADER): 대상 메시를 색 대신 "몇 번 물건이다"라는 숫자로 칠한다.
##   2) 선 재질(LINE_SHADER): 카메라 앞에서 화면을 덮는 판 한 장. 표시된 자리만 검게 덮고, 번호가 갈리는 자리(= 바깥 윤곽)에만 흰 선을 긋는다.
##      몸통 앞의 팔 · 머신의 모서리 같은 안쪽 선은 긋지 않는다. 표시가 없는 자리(방 · 가구)는 건드리지 않는다.
## [누구인지 모르게] 사람은 모두 같은 흰 선이다. 머리 모양 · 모자 · 안경 · 시가 · 시계는 숨기고(HIDDEN) 머리에는 모두 같은 둥근 덮개를 씌운다.
##   이름표는 ui/name_plates.gd 가 정전 동안 감춘다(GameView.lights_out).
## [과녁] 머신과 다른 번호라 머신 윤곽 안에 **둥근 틀 하나**가 더 그려진다(2026-12-19 밤 사용자 "다트판의 원형 틀만 보이게").
##   숫자 · 점수 화면은 정전 내내 보이지 않는다 — 불이 지지직 켜지는 순간에도.
## [깜빡임] 불이 지지직 켜진 순간에는 덮개를 벗겨 원래 모습으로 보인다(flash). 예전에는 덮개를 그대로 두어
##   방만 환해지고 머신 · 손 · 사람은 까만 구멍으로 남았다(2026-12-20 사용자 "밝아질 때 머신이랑 손만 꺼매진다").
## 쓰는 곳: game/match/card_screen_effects.gd(방) · art/characters/first_person_hand_view.gd(1인칭 손 — 같은 재질 · 같은 판).

## 표시 값: 빨강 = MARK + 번호(밝기가 이만큼 나오는 물건은 없다).
const MARK: float = 64.0
## 물건 번호: 사람 = 의자 자리 + 1 · 바텐더 · 다트 · 다트머신 · 과녁(둥근 틀).
const BARTENDER: int = 20
const DART: int = 30
const MACHINE: int = 41
const BOARD: int = 42
const MARK_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;
uniform float code = 64.0;
void fragment() {
	ALBEDO = vec3(code, 0.0, 0.0);
}
"""
## 아예 그리지 않는 재질(과녁 숫자). 숫자는 판이 매 프레임 visible 을 다시 켜므로 숨기는 대신 이 재질을 얹는다.
const NOTHING_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
void fragment() {
	discard;
}
"""
const LINE_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled, depth_test_disabled, depth_draw_never, blend_mix;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 line : source_color = vec4(1.0);
uniform float mark = 64.0;
// 1080p 에서 선 굵기(px). 화면이 커지면 같이 굵어진다.
uniform float width = 2.2;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec4 here = texture(screen, SCREEN_UV);
	if (here.r < mark - 1.0) {
		discard;
	}
	vec2 px = max(1.0, width * VIEWPORT_SIZE.y / 1080.0) / VIEWPORT_SIZE;
	float d = texture(depth, SCREEN_UV).r;
	float edge = 0.0;
	vec2 sides[4] = { vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(0.7071, 0.7071), vec2(0.7071, -0.7071) };
	for (int i = 0; i < 4; i++) {
		vec2 off = sides[i] * px;
		vec4 a = texture(screen, SCREEN_UV + off);
		vec4 b = texture(screen, SCREEN_UV - off);
		float da = texture(depth, SCREEN_UV + off).r;
		float db = texture(depth, SCREEN_UV - off).r;
		// 표시가 없거나 다른 번호와 맞닿은 자리 = 바깥 테두리. 다른 번호끼리는 앞에 있는 쪽이 긋는다.
		if (a.r < mark - 1.0 || (abs(a.r - here.r) > 0.5 && da <= d)) { edge = 1.0; }
		if (b.r < mark - 1.0 || (abs(b.r - here.r) > 0.5 && db <= d)) { edge = 1.0; }
	}
	ALBEDO = line.rgb * edge;
	ALPHA = 1.0;
}
"""
## 정전 동안 숨기는 것(이름 앞부분): 머리 모양 · 수염(CharacterParts)과 모자 · 안경 · 시가 · 시계(Outfit_뼈).
## DartAir = 다트에 붙은 불꽃 · 바람(속이 비치는 것이라 선으로 그리면 덩어리가 된다).
const HIDDEN: Array[String] = ["CharacterParts", "Outfit_", "DartAir"]
## 모두 같은 머리 덮개(쉬는 자세 모델 좌표, m): 가운데 · 반지름. 얼굴 · 귀 · 원래 달린 머리카락까지 덮는다.
const HEAD_CENTER := Vector3(0.0, 1.605, -0.07)
const HEAD_SIZE := Vector3(0.205, 0.225, 0.235)
const HEAD_NAME := "BlackoutHead"
## 과녁 뒤를 받치는 둥근 판(반지름 = 판 반지름의 배율, 깊이 m). 조각 사이 실틈으로 뒤의 머신이 비쳐 점선이 생기던 것을 막는다.
## 판이 갈라지면 벌어진 조각은 이 원 밖으로 삐져나온 만큼 윤곽에 보인다.
const DISC_NAME := "BlackoutDisc"
const DISC_RATIO: float = 1.31
const DISC_DEPTH: float = -0.006
## 새로 생긴 물건(던진 다트 · 갈아 쥔 소품)을 다시 찾는 간격(초). 다트머신은 조각이 많고 거의 안 바뀌므로 MACHINE_EVERY 번에 한 번만 훑는다.
const RESCAN: float = 0.12
const MACHINE_EVERY: int = 5

static var _mark_shader: Shader
static var _line_shader: Shader
static var _nothing: ShaderMaterial
static var _marks: Dictionary = {}

var active: bool = false
## 지금 불이 잠깐 켜진 순간인가(flash). 이때는 덮개를 벗겨 두고, 새로 찾은 물건도 적어만 둔다.
var lit: bool = false
var _sheet: MeshInstance3D
## 얹은 메시 → 원래 material_override · 얹은 재질.
var _covered: Dictionary = {}
var _looks: Dictionary = {}
## 숨긴 것: 사람의 머리 모양 · 차림(밝은 순간에는 다시 보인다) · 과녁의 3D 글자(정전 내내 숨긴다).
var _hidden: Array[Node3D] = []
var _hidden_text: Array[Node3D] = []
## 정전 동안만 붙여 둔 것(머리 덮개 · 과녁 뒤 둥근 판).
var _heads: Array[Node3D] = []
## 마지막으로 덮었을 때의 과녁 배치. 정전 중에 숫자가 바뀌면(새 글자가 생기면) 바로 다시 덮는다.
var _board_seen: Dictionary = {}
var _rescan: float = 0.0
var _scans: int = 0


## 번호 하나의 표시 재질(한 번만 만든다).
static func mark(id: int) -> ShaderMaterial:
	if _mark_shader == null:
		_mark_shader = Shader.new()
		_mark_shader.code = MARK_SHADER
	if not _marks.has(id):
		var material := ShaderMaterial.new()
		material.shader = _mark_shader
		material.set_shader_parameter("code", MARK + float(id))
		_marks[id] = material
	return _marks[id]


static func nothing() -> ShaderMaterial:
	if _nothing == null:
		var shader := Shader.new()
		shader.code = NOTHING_SHADER
		_nothing = ShaderMaterial.new()
		_nothing.shader = shader
	return _nothing


## 화면을 덮는 선 판. 카메라의 자식으로 붙인다.
static func line_sheet() -> MeshInstance3D:
	if _line_shader == null:
		_line_shader = Shader.new()
		_line_shader.code = LINE_SHADER
	var material := ShaderMaterial.new()
	material.shader = _line_shader
	material.render_priority = 120
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var sheet := MeshInstance3D.new()
	sheet.name = "BlackoutLines"
	sheet.mesh = quad
	sheet.material_override = material
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.extra_cull_margin = 16000.0
	return sheet


## 정전이 시작됐다: 카메라 앞에 선 판을 세운다. 대상은 cover 로 얹는다.
func begin(camera: Camera3D) -> void:
	if active:
		return
	active = true
	lit = false
	_rescan = 0.0
	_scans = 0
	_sheet = line_sheet()
	camera.add_child(_sheet)


## 불이 지지직 켜졌다(on) · 다시 꺼졌다. 켜진 동안에는 원래 재질 · 차림으로 보이고 흰 선을 긋지 않는다.
## 과녁 숫자는 켜진 순간에도 안 보인다(NOTHING_SHADER 는 벗기지 않는다).
func flash(on: bool) -> void:
	if not active or lit == on:
		return
	lit = on
	for mesh: Variant in _covered:
		if not is_instance_valid(mesh) or _looks[mesh] == _nothing:
			continue
		if on:
			(mesh as MeshInstance3D).material_override = _covered[mesh]
		else:
			# 밝은 동안 다른 코드가 바꾼 재질(막힌 칸 색 등)도 잃지 않게 지금 것을 다시 적어 둔다.
			_covered[mesh] = (mesh as MeshInstance3D).material_override
			(mesh as MeshInstance3D).material_override = _looks[mesh]
	for index in range(_hidden.size() - 1, -1, -1):
		# 밝은 동안 게임이 스스로 감춘 것(끈 시가 등)은 정전이 끝나도 다시 켜지 않는다.
		if not is_instance_valid(_hidden[index]) or (not on and not _hidden[index].visible):
			_hidden.remove_at(index)
		else:
			_hidden[index].visible = on
	for extra: Variant in _heads:
		if is_instance_valid(extra):
			(extra as Node3D).visible = not on
	if is_instance_valid(_sheet):
		_sheet.visible = not on


## 새로 생긴 물건까지 다시 찾을 때가 됐는가(매 프레임 부른다).
func due(delta: float) -> bool:
	_rescan -= delta
	if _rescan > 0.0:
		return false
	_rescan = RESCAN
	_scans += 1
	return true


## 이번 차례에 다트머신도 훑을 것인가(due 가 true 일 때만 묻는다). 첫 번째는 꼭 훑는다.
func machine_due() -> bool:
	return _scans % MACHINE_EVERY == 1


## 사람 한 명: 온몸을 같은 번호로 덮고, 모두 같은 머리 덮개를 씌운다.
func cover_person(root: Node, id: int) -> void:
	if not active or root == null:
		return
	if not root.has_meta(HEAD_NAME):
		_put_head(root, id)
	cover(root, id)


## root 아래 메시를 모두 표시 재질로 덮는다. 이미 덮은 것은 건너뛴다.
func cover(root: Node, id: int) -> void:
	if not active or root == null:
		return
	if root is Node3D and root != _sheet:
		for prefix: String in HIDDEN:
			if str(root.name).begins_with(prefix):
				_hide(root as Node3D)
				return
	if root is MeshInstance3D:
		_cover_mesh(root as MeshInstance3D, mark(id))
	for child: Node in root.get_children(true):
		if child is BoardView:
			cover_board(child as BoardView)
		else:
			cover(child, DART if child is DartView else id)


## 정전 중에 과녁 배치가 바뀌었는가(숫자 섞기 · 칸 막기). 매 프레임 물어도 되게 사전이 같은 물건인지만 본다.
func board_changed(board: BoardView) -> bool:
	return active and not is_same(board._shown_values, _board_seen)


func cover_board(board: BoardView) -> void:
	if not active:
		return
	_board_seen = board._shown_values
	_put_disc(board)
	_cover_board(board, board)


## 과녁: 판 조각은 모두 한 번호(바깥 둥근 테두리만 남는다), 숫자 글자는 안 그리고, 꽂힌 다트는 다트 번호로.
func _cover_board(board: BoardView, node: Node) -> void:
	for child: Node in node.get_children(true):
		if child is DartView:
			cover(child, DART)
		elif child is BoardView.RaisedText:
			for layer: Node in child.get_children():
				_cover_mesh(layer as MeshInstance3D, nothing())
		elif child is Label3D:
			_hide(child as Node3D, _hidden_text)
		elif child is MeshInstance3D:
			_cover_mesh(child as MeshInstance3D, mark(BOARD))
			_cover_board(board, child)
		else:
			_cover_board(board, child)


func _cover_mesh(mesh: MeshInstance3D, material: Material) -> void:
	if mesh == _sheet or _covered.has(mesh):
		return
	_covered[mesh] = mesh.material_override
	_looks[mesh] = material
	if not lit or material == _nothing:
		mesh.material_override = material


func _hide(part: Node3D, list: Array[Node3D] = _hidden) -> void:
	if not part.visible or list.has(part):
		return
	list.append(part)
	part.visible = lit and is_same(list, _hidden)


## 과녁 조각 뒤 둥근 판. 판과 같이 움직이고 커지게 회전 뿌리(Face/Spin)에 붙인다.
func _put_disc(board: BoardView) -> void:
	var spin := board.get_node_or_null("Face/Spin") as Node3D
	if spin == null or spin.has_node(DISC_NAME):
		return
	var shape := CylinderMesh.new()
	shape.top_radius = BoardLayout.RADIUS * DISC_RATIO
	shape.bottom_radius = shape.top_radius
	shape.height = 0.002
	shape.radial_segments = 96
	shape.rings = 0
	var disc := MeshInstance3D.new()
	disc.name = DISC_NAME
	disc.mesh = shape
	disc.material_override = mark(BOARD)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.rotation.x = PI / 2.0
	disc.position.z = DISC_DEPTH
	disc.visible = not lit
	_heads.append(disc)
	spin.add_child(disc)


## 머리 뼈를 따라다니는 둥근 덮개. 뼈 받침이 없는 모델이면 씌우지 않는다.
func _put_head(root: Node, id: int) -> void:
	var rig := root.find_child("Skeleton3D", true, false) as Skeleton3D
	if rig == null:
		return
	var bone: int = rig.find_bone("head")
	var body := rig.find_child("Body", true, false) as MeshInstance3D
	if bone < 0 or body == null:
		return
	root.set_meta(HEAD_NAME, true)
	var holder := BoneAttachment3D.new()
	holder.name = HEAD_NAME
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 24
	ball.rings = 14
	var cap := MeshInstance3D.new()
	cap.name = "Cap"
	cap.mesh = ball
	cap.layers = body.layers
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cap.material_override = mark(id)
	holder.add_child(cap)
	rig.add_child(holder)
	holder.bone_name = "head"
	cap.transform = rig.get_bone_global_rest(bone).affine_inverse() * Transform3D(Basis.from_scale(HEAD_SIZE), HEAD_CENTER)
	holder.visible = not lit
	_heads.append(holder)
	holder.set_meta("owner_root", root)


## 정전이 끝났다: 덮은 재질과 숨긴 머리 모양을 모두 되돌린다.
func end() -> void:
	if not active:
		return
	active = false
	lit = false
	for mesh: Variant in _covered:
		if is_instance_valid(mesh):
			(mesh as MeshInstance3D).material_override = _covered[mesh]
	for part: Variant in _hidden + _hidden_text:
		if is_instance_valid(part):
			(part as Node3D).visible = true
	for head: Variant in _heads:
		if is_instance_valid(head):
			if (head as Node3D).has_meta("owner_root"):
				var owner_root: Variant = (head as Node3D).get_meta("owner_root")
				if is_instance_valid(owner_root):
					(owner_root as Node).remove_meta(HEAD_NAME)
			(head as Node3D).queue_free()
	_covered.clear()
	_looks.clear()
	_hidden.clear()
	_hidden_text.clear()
	_heads.clear()
	_board_seen = {}
	if is_instance_valid(_sheet):
		_sheet.queue_free()
	_sheet = null
