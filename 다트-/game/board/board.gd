class_name BoardView
extends Node3D
## 과녁 표시(3D). 점수 계산은 BoardScorer 담당.
## 그림은 art/board_art.gd(디자인 담당)가 그린다 — 아트 쇼케이스 펍의 다트판과 같은 코드라서 모양이 같다.
## 링 반지름 = BoardLayout 비율 × RADIUS, 숫자 순서 = layout.numbers 그대로 → 그림과 판정이 어긋나지 않는다.
## 카드로 숫자 순서가 바뀌면 show_layout() 이 판을 다시 그린다.
## [2026-12-04 렉] 링 크기(ring_scale)가 같으면 칸은 그대로 두고 숫자·고정 점수·막힌 칸 색만 바꾼다(_refresh_numbers).
##   입체 숫자 메시는 글자별로 한 번만 만든다(RaisedText._mesh_cache). 판 배치 바꾸기 110~180ms → 몇 ms.
##
## [아수라장 머신 — 2026-11-07] 과녁은 Face/Spin(평면 안에서 도는 뿌리) 아래에 불·뒤판과 피자 조각 5개(SectorGroup0~4)로 나뉜다.
## show_chaos(BoardChaos.pose) 가 회전각과 벌어짐을 옮긴다. 방장 점수도 같은 pose 로 BoardChaos.locate 를 거쳐 센다.
## 꽂힌 다트는 pin() 으로 맞은 조각(또는 불)에 붙어 함께 돈다.

const BoardArt = preload("res://art/board_art.gd")
const InkBlot = preload("res://game/board/ink_blot.gd")
const MeshKit = preload("res://art/mesh_kit.gd")
const BoardChaos = preload("res://game/board/board_chaos.gd")
## 칸 색이 스스로 조금 빛나는 정도. 어두운 펍에서도 과녁이 가장 잘 보이게 한다(기획 2-6 가독성 위계).
const GLOW := 0.15
## 숫자 글자 배율. 앉은 자리(약 10m)에서도 읽히도록 실제 다트판 비율보다 키운다.
const NUMBER_SCALE := 1.6
## 판에 붙은 다트 표시(판을 다시 그릴 때 지우지 않는다).
const PINNED_META := "pinned_dart"
## 경기 끝 벌칙으로 판에 묶인 꼴찌(2026-11-23). 판을 다시 그려도 지우지 않는다.
const VICTIM_NAME := "StrappedVictim"
const BoardVictim = preload("res://game/board/board_victim.gd")
const Sfx = preload("res://art/audio/sfx.gd")
## 숫자 섞기 연출 A "제자리 찾아 날기"(2026-11-29 사용자 결정): 숫자 배치가 같은 숫자들의 자리 바꿈으로 바뀌면
## 숫자 하나하나가 숫자 띠 바깥으로 살짝 떠서 새 자리로 날아가 앉는다. 한 숫자가 나는 시간(초) · 칸마다 늦게 출발하는 간격(초) ·
## 가장 높이 뜰 때 숫자 띠 반지름에 더하는 비율. 무효로 되돌릴 때·차례가 바뀌어 원래 배치로 돌아갈 때도 같은 연출이다.
const HOP_SECONDS: float = 0.6
const HOP_STAGGER: float = 0.022
const HOP_LIFT: float = 0.2

var layout := BoardLayout.new()


## 다트판 숫자·고정 점수 글자(2026-11-30 사용자 요청 "글자가 뿌옇다 → 3D 글자로, 살짝 튀어나오게, 어두운 테두리").
## 글꼴 그림을 붙인 평면 글자(Label3D)는 멀리서 흐려졌다 → 글꼴 윤곽을 두께 있게 뽑은 메시 두 겹.
##   앞 = 밝은 글자(TextMesh, 판에서 FACE_DEPTH 만큼 튀어나온다)
##   뒤 = 앞 글자의 바깥 윤곽을 RIM_GROW 만큼 넓힌 어두운 판(RIM_DEPTH — 앞 글자 둘레로 보이는 테두리)
## 가장자리가 진짜 면이라 TAA·MSAA 가 다듬는다. 두 겹의 윗면은 깊이 차만큼(세계 약 5mm) 떨어져 깜빡이지 않는다.
## 테두리를 글꼴 굵게(embolden)로 만들면 4·8 같은 글자의 윤곽이 꼬여 TextMesh 가 앞면을 못 만든다(2026-11-30 확인) → 직접 넓힌다.
## 뒷면은 노드 원점(판 면 바로 위)에 닿는다. 숫자는 위치·회전·크기만 바뀌므로 Node3D 하나로 다룬다.
class RaisedText extends Node3D:
	## 판 기준 길이(BoardView 노드 단위, 세계에서는 판 배율만큼 커진다 — BoardChaos.BOARD_SCALE). 글자 높이는 약 0.045.
	const FACE_DEPTH: float = 0.005
	const RIM_DEPTH: float = 0.003
	const RIM_GROW: float = 0.0025
	## 곡선을 나누는 간격(글꼴 px). 0.5(기본)는 "20" 한 개가 3400 삼각형, 3 이면 660 — 투척선 거리에서 차이가 안 보인다.
	const CURVE_STEP: float = 3.0
	## [2026-12-04 렉] 글자 메시(앞 TextMesh + 테두리)를 글자·크기별로 한 번만 만들고 모든 숫자판이 같이 쓴다.
	## 테두리 계산(_rim_mesh)이 GDScript 라 숫자 20개를 새로 만들면 약 95ms — 차례가 넘어가 판 배치가 바뀔 때마다 멈칫했다.
	## 만든 메시는 고치지 않는다(글자가 바뀌면 다른 메시로 갈아 끼운다).
	static var _mesh_cache: Dictionary = {}
	var text: String = "":
		set(value):
			text = value
			_rebuild()
	var _face: MeshInstance3D
	var _rim: MeshInstance3D
	var _font: Font
	var _size: int
	var _pixel: float

	func _init(font: Font, size: int, pixel: float, face_material: Material, rim_material: Material) -> void:
		_font = font
		_size = size
		_pixel = pixel
		_face = _layer(null, face_material, FACE_DEPTH)
		_rim = _layer(null, rim_material, RIM_DEPTH)

	func _layer(mesh: Mesh, material: Material, depth: float) -> MeshInstance3D:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position.z = depth * 0.5
		add_child(node)
		return node

	func _rebuild() -> void:
		var key := "%d|%d|%s|%s" % [_font.get_instance_id(), _size, _pixel, text]
		var pair: Array = _mesh_cache.get(key, [])
		if pair.is_empty():
			var mesh := TextMesh.new()
			mesh.font = _font
			mesh.font_size = _size
			mesh.pixel_size = _pixel
			mesh.depth = FACE_DEPTH
			mesh.curve_step = CURVE_STEP
			mesh.text = text
			pair = [mesh, _rim_mesh(mesh)]
			_mesh_cache[key] = pair
		_face.mesh = pair[0]
		_rim.mesh = pair[1]

	## 앞 글자 앞면 삼각형의 바깥 변(한 삼각형에만 쓰인 변)을 이어 윤곽을 얻고, 바깥 윤곽만 RIM_GROW 만큼 둥글게 넓혀
	## 앞면 + 옆면을 만든다(구멍은 메운다 — 0·8 의 속도 어두운 판이 받친다). 재질이 양면이라 감기는 방향을 맞추지 않는다.
	static func _rim_mesh(face: Mesh) -> ArrayMesh:
		var faces: PackedVector3Array = face.get_faces()
		var top: float = -INF
		for point in faces: top = maxf(top, point.z)
		var edges: Dictionary = {}
		for t in range(0, faces.size(), 3):
			if absf(faces[t].z - top) > 1e-5 or absf(faces[t + 1].z - top) > 1e-5 or absf(faces[t + 2].z - top) > 1e-5: continue
			for pair: Array in [[faces[t], faces[t + 1]], [faces[t + 1], faces[t + 2]], [faces[t + 2], faces[t]]]:
				var a := Vector2(pair[0].x, pair[0].y).snapped(Vector2.ONE * 1e-6)
				var b := Vector2(pair[1].x, pair[1].y).snapped(Vector2.ONE * 1e-6)
				if edges.has([b, a]): edges.erase([b, a])
				else: edges[[a, b]] = true
		var next: Dictionary = {}
		for edge: Array in edges: next[edge[0]] = edge[1]
		var loops: Array[PackedVector2Array] = []
		while not next.is_empty():
			var start: Vector2 = next.keys()[0]
			var loop := PackedVector2Array()
			var at: Vector2 = start
			while next.has(at):
				loop.append(at)
				var to: Vector2 = next[at]
				next.erase(at)
				at = to
			if loop.size() >= 3: loops.append(loop)
		# 바깥 윤곽 = 가장 넓은 윤곽과 같은 방향으로 도는 윤곽(구멍은 반대로 돈다).
		var outer_clockwise: bool = false
		var widest: float = 0.0
		for loop in loops:
			var area: float = absf(_area(loop))
			if area > widest:
				widest = area
				outer_clockwise = Geometry2D.is_polygon_clockwise(loop)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var half: float = RIM_DEPTH * 0.5
		for loop in loops:
			if Geometry2D.is_polygon_clockwise(loop) != outer_clockwise: continue
			for grown: PackedVector2Array in Geometry2D.offset_polygon(loop, RIM_GROW, Geometry2D.JOIN_ROUND):
				var cap: PackedInt32Array = Geometry2D.triangulate_polygon(grown)
				for index in cap: st.add_vertex(Vector3(grown[index].x, grown[index].y, half))
				for i in range(grown.size()):
					var p: Vector2 = grown[i]
					var q: Vector2 = grown[(i + 1) % grown.size()]
					for corner: Vector3 in [Vector3(p.x, p.y, half), Vector3(q.x, q.y, half), Vector3(q.x, q.y, -half),
							Vector3(p.x, p.y, half), Vector3(q.x, q.y, -half), Vector3(p.x, p.y, -half)]:
						st.add_vertex(corner)
		return st.commit()

	static func _area(loop: PackedVector2Array) -> float:
		var sum: float = 0.0
		for i in range(loop.size()): sum += loop[i].cross(loop[(i + 1) % loop.size()])
		return sum * 0.5


## 고정 점수 글자는 같은 타일의 외곽 숫자와 각도·방향을 공유하고 반경만 다르다.
class RingPrint:
	var badge: Node3D
	var label: Node3D
	var radius_ratio: float

	func _init(anchor: Node3D, value: Node3D, ratio: float) -> void:
		badge = anchor
		label = value
		radius_ratio = ratio

	func align() -> void:
		label.transform = badge.transform
		label.scale = Vector3.ONE * maxf(badge.scale.x, 0.8)
		label.position = Vector3(badge.position.x * radius_ratio, badge.position.y * radius_ratio, BADGE_Z)
		label.visible = badge.visible

## 숫자·고정 점수 글자의 뒷면 높이(판 칸 윗면 0.0005 바로 위).
const BADGE_Z: float = 0.0006
## 먹물 얼룩의 뒷면 높이(칸 윗면과 겹쳐 깜빡이지 않게 조금 띄운다).
const INK_Z: float = 0.0009
var _ring_prints: Array[RingPrint] = []
var _primary: Array[RaisedText] = []
## 먹물로 가린 칸 → 검은 얼룩(ink_blot.gd). 그 칸 숫자는 숨긴다.
var _inks: Dictionary[int, Node3D] = {}
var _pins: Array[Node3D] = []
var _legend: Label3D
var _face: Node3D
var _spin: Node3D
var _groups: Array[Node3D] = []
var _shown_values: Dictionary = {}
var _bull_groups: Array[Node3D] = []
var _selected_sector: int = -2
var _choice_marks: Array[Node3D] = []
var _shape: Dictionary = BoardChaos.rest()
## 지금 조각·숫자를 놓아 둔 모양(빈 사전 = 다시 놓아야 함). 같은 모양이면 show_chaos 가 아무것도 옮기지 않는다.
var _placed: Dictionary = {}
## 숫자 섞기 연출: 칸마다 그 숫자가 원래 있던 칸(_hop_from[칸]) · 시작 시각(초, 음수 = 연출 없음).
var _hop_from: Array[int] = []
var _hop_started: float = -1.0
## 지금 칸 그림을 만든 링 크기(NAN = 아직 안 만듦). 같으면 판 배치가 바뀌어도 칸을 다시 만들지 않는다.
var _art_ring_scale: float = NAN
## 막힌 칸으로 색을 바꾼 칸 메시에 원래 재질을 적어 둔다(막기가 풀리면 되돌린다).
const BASE_MATERIAL_META := "board_base_material"


func _ready() -> void:
	_face = Node3D.new()
	_face.name = "Face"
	add_child(_face)
	_spin = Node3D.new()
	_spin.name = "Spin"
	_face.add_child(_spin)
	for group in range(40):
		var node := Node3D.new()
		node.name = "SectorGroup%d" % group
		_spin.add_child(node)
		_groups.append(node)
	for sector in range(20):
		var node := Node3D.new()
		node.name = "BullPart%d" % sector
		_spin.add_child(node)
		_bull_groups.append(node)
	_legend = MeshKit.label(self, "ScoreLegend", "", Vector3(0, -0.73, 0.018), 36, Color("ffe3ad"), 0.00085)
	show_layout(layout)


func show_layout(data: BoardLayout) -> void:
	layout = data
	if _face == null: return
	var values: Dictionary = layout.to_snapshot()
	if _shown_values == values: return
	var inked_before: Array = _shown_values.get("hidden", [])
	_start_hop(_shown_values.get("numbers", []), layout.numbers)
	_shown_values = values
	_ring_prints.clear()
	_primary.clear()
	if is_equal_approx(_art_ring_scale, layout.ring_scale):
		# [2026-12-04 렉] 칸 모양이 같으면(링 크기 그대로) 칸은 두고 숫자·고정 점수·막힌 칸 색만 바꾼다.
		# 예전에는 차례가 넘어가 사람마다 다른 판(숫자 섞기·막기·먹물)으로 바뀔 때마다 칸 약 390개를 새로 만들어
		# 한 번에 110~180ms 멈췄다(칸 70ms + 입체 숫자 95ms). 숫자 메시는 RaisedText._mesh_cache 를 다시 쓴다.
		_refresh_numbers()
	else:
		# 조각 노드와 거기 꽂힌 다트는 남기고 칸·숫자 그림만 지운다(숫자 섞기가 차례 도중에 와도 다트가 사라지지 않게).
		for child in _spin.get_children():
			if child in _groups or child in _bull_groups:
				for part in child.get_children():
					if not part.has_meta(PINNED_META):
						child.remove_child(part)
						part.queue_free()
			elif not child.has_meta(PINNED_META) and child.name != VICTIM_NAME:
				_spin.remove_child(child)
				child.queue_free()
		BoardArt.build(_spin, layout.numbers, BoardLayout.RADIUS, GLOW, NUMBER_SCALE, _groups, layout.ring_scale)
		_art_ring_scale = layout.ring_scale
		_choice_marks.clear()
		_build_bulls()
	_selected_sector = -2
	_build_badges()
	_spill_ink(inked_before)
	_show_values()
	_placed = {}
	show_chaos(_shape)


## 칸 그림을 남기고 판 배치에 따라 달라지는 것만 지운다: 숫자·고정 점수 글자, 고른 칸 표시, 막힌 칸 색(원래 재질로 되돌림).
## 칸 이름(SingleInner_20 …)은 새 숫자로 바꿔 단다(편집기·시험에서 찾기 쉽게).
func _refresh_numbers() -> void:
	for marker in _choice_marks:
		if is_instance_valid(marker):
			marker.get_parent().remove_child(marker)
			marker.queue_free()
	_choice_marks.clear()
	for fragment in range(_groups.size()):
		var number: int = layout.numbers[fragment / 2]
		for part in _groups[fragment].get_children():
			if part.has_meta(PINNED_META):
				continue
			if part is RaisedText or part is InkBlot:
				_groups[fragment].remove_child(part)
				part.queue_free()
				continue
			if part.has_meta(BASE_MATERIAL_META):
				(part as MeshInstance3D).material_override = part.get_meta(BASE_MATERIAL_META)
				part.remove_meta(BASE_MATERIAL_META)
			var prefix: String = str(part.name).get_slice("_", 0)
			if prefix in ["SingleInner", "Triple", "SingleOuter", "Double"]:
				part.name = "%s_%d" % [prefix, number]


## 경기 끝 벌칙(2026-11-23 사용자 요청): 꼴찌를 판 앞면에 묶는다. Spin 의 자식이라 판이 돌면 함께 돈다.
## 크기·자리는 board_victim.gd 가 정한다 — 방장의 명중 판정도 같은 치수를 본다.
func strap_victim(model: Node3D) -> void:
	release_victim()
	model.name = VICTIM_NAME
	model.position = BoardVictim.model_position()
	model.scale = Vector3.ONE * BoardVictim.model_scale()
	# 캐릭터 정면은 -Z → 던지는 쪽(판 앞면 +Z)을 보도록 돌린다.
	model.rotation.y = PI
	_spin.add_child(model)


func release_victim() -> void:
	if _spin == null:
		return
	var strapped: Node = _spin.get_node_or_null(VICTIM_NAME)
	if strapped != null:
		_spin.remove_child(strapped)
		strapped.queue_free()


## 아수라장 모양을 그림에 옮긴다(모든 화면에서 매 프레임). shape = BoardChaos.pose(...).
func show_chaos(shape: Dictionary) -> void:
	_shape = shape
	# [2026-12-16 렉] 같은 자리라도 다시 넣으면 엔진이 조각 60개와 그 아래 칸·숫자 수백 개의 자리를 매 프레임 새로 셈한다.
	if _spin == null or (shape == _placed and _hop_started < 0.0):
		return
	_placed = shape.duplicate()
	_spin.rotation.z = float(shape.get("angle", 0.0))
	var zoom := float(shape.get("scale", 1.0))
	if not is_equal_approx(_spin.scale.x, zoom):
		var ratio := _spin.scale.x / zoom
		_spin.scale = Vector3.ONE * zoom
		for dart in _pins:
			if is_instance_valid(dart): dart.scale *= ratio
	var movement: Vector2 = shape.get("move", Vector2.ZERO)
	_spin.position = Vector3(movement.x, movement.y, 0) * BoardLayout.RADIUS
	for fragment in range(_groups.size()):
		var angle: float = (fragment / 2 + (-0.25 if fragment % 2 == 0 else 0.25)) * TAU / 20.0
		var point := Vector2(sin(angle), cos(angle)) * 0.7
		var offset: Vector2 = BoardChaos.offset_at(point, shape)
		_groups[fragment].position = Vector3(offset.x, offset.y, 0) * BoardLayout.RADIUS
	# 불도 외부 타일과 같은 18도 경계를 써야 두 방향을 겹쳐도 엇갈리지 않는다.
	for sector in range(20):
		var angle := sector * TAU / 20.0
		var sample := Vector2(sin(angle), cos(angle)) * 0.01
		var offset := BoardChaos.offset_at(sample, shape)
		_bull_groups[sector].position = Vector3(offset.x, offset.y, 0) * BoardLayout.RADIUS
	_place_badges()



## 꽂힌 다트를 맞은 조각(가운데 불이면 회전 뿌리)에 붙인다. point = 과녁 평면 정규화 좌표(MatchState.last_hit 의 x, y).
## 틈·뒤판·판 밖이면 붙이지 않고 false — 다트는 머신 몸체에 꽂힌 채 제자리에 남는다.
## 셔터가 가린 쪽도 false — 그 다트는 셔터 날개 앞면에 박혀 있다(MatchController._solve 가 자리를 당겼다).
func pin(dart: Node3D, point: Vector2, pierced: bool = false) -> bool:
	var shape := _shape.duplicate()
	if pierced: shape.cover = false
	var original: Vector2 = BoardChaos.locate(point, shape, BoardArt.BACKING_RATIO)
	if not original.is_finite() or _spin == null:
		return false
	_hold(dart, original)
	return true


## 방장이 점수를 센 자리(움직이기 전 판의 정규화 좌표 — MatchState.last_hit 의 flights[i].board_at)에 다트를 붙인다.
## [2026-12-15] pin() 은 다트가 이 화면에 꽂힌 프레임의 판 모양으로 조각을 고른다. 판이 돌거나 움직이는 중엔
## 그 프레임과 방장이 점수를 센 순간이 한두 프레임(끊기면 더) 달라 옆 칸 조각에 붙었다 → 결과가 오면 이 함수로 바로잡는다.
## 다트는 그 조각의 그 자리로 옮겨 가고(깊이 · 기울기는 그대로) 판이 움직이면 같이 움직인다.
func pin_at(dart: Node3D, original: Vector2) -> bool:
	if not original.is_finite() or _spin == null:
		return false
	_hold(dart, original)
	dart.position = Vector3(original.x * BoardLayout.RADIUS, original.y * BoardLayout.RADIUS, dart.position.z)
	return true


## 판에 붙여 둔 다트를 판에서 떼어 parent 아래(세계 자리 그대로)로 옮긴다. 붙어 있었으면 true, 아니면 아무것도 안 하고 false.
func unpin(dart: Node3D, parent: Node) -> bool:
	if not dart.has_meta(PINNED_META):
		return false
	dart.remove_meta(PINNED_META)
	_pins.erase(dart)
	dart.reparent(parent, true)
	return true


## 원래 판 좌표 original 이 속한 조각(가운데 불이면 그 섹터의 불 조각) 밑으로 다트를 옮긴다(세계 자리 그대로).
func _hold(dart: Node3D, original: Vector2) -> void:
	var sector: int = BoardLayout.sector_at(original)
	var relative: float = wrapf(atan2(original.x, original.y) - sector * TAU / 20.0, -PI, PI)
	var fragment: int = sector * 2 + (1 if relative >= 0 else 0)
	var holder: Node3D = _bull_groups[sector] if original.length() <= BoardLayout.OUTER_BULL else _groups[fragment]
	if not dart.has_meta(PINNED_META):
		dart.set_meta(PINNED_META, true)
		_pins.append(dart)
	if dart.get_parent() != holder:
		dart.reparent(holder, true)


## 판에 붙여 둔 다트를 모두 지운다(차례가 바뀔 때 GameView 가 부른다).
func clear_pins() -> void:
	if _spin == null:
		return
	for node in _pins:
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.queue_free()
	_pins.clear()


func sight_center() -> Vector3:
	return _spin.global_position


func sight_radius() -> float:
	var travel := BoardChaos.split_travel(_shape)
	return (BoardChaos.PRINT_RADIUS + travel) * _spin.global_basis.x.length() * BoardLayout.RADIUS


func _build_bulls() -> void:
	for name in ["OuterBull", "InnerBull"]:
		var old: Node = _spin.get_node_or_null(name)
		if old != null:
			_spin.remove_child(old)
			old.queue_free()
	for sector in range(20):
		var start := (sector - 0.5) * TAU / 20.0
		var outer: float = BoardLayout.OUTER_BULL * BoardLayout.RADIUS
		var inner: float = BoardLayout.INNER_BULL * BoardLayout.RADIUS
		MeshKit.sector(_bull_groups[sector], "OuterBull", inner, outer, start, start + TAU / 20.0, 0.001, MeshKit.material("BoardGreen_Glow", "38806a", 0, GLOW))
		MeshKit.sector(_bull_groups[sector], "InnerBull", 0, inner, start, start + TAU / 20.0, 0.002, MeshKit.material("BoardRed_Glow", "bc4d42", 0, GLOW))


## 숫자판은 구역마다 하나씩 득점 타일에 붙인다. 절단선이 지날 때 한쪽 타일 안으로 붙인다.
## 무효화·먹물·섞기에서도 각 숫자는 구역 인덱스를 따르며, 같은 점수가 여럿이어도 섞이지 않는다.
func _build_badges() -> void:
	for sector in range(20):
		_primary.append(_badge(sector))

func _badge(sector: int) -> RaisedText:
	var label := _raised_text(_groups[sector * 2], "Number_%d" % layout.numbers[sector], 72, 0.00083,
		MeshKit.material("BoardNumber_Glow", "fff5cc", 0.0, 0.45), _rim_material("BoardNumberRim", "111e25"))
	label.text = str(layout.numbers[sector])
	if sector in layout.blocked_sectors: label.text = "0"
	return label


## 먹물 얼룩 카드: 가린 칸마다 검은 얼룩을 놓는다. 방금 가려진 칸은 하나씩 철썩 퍼진다(이미 있던 얼룩은 그대로).
func _spill_ink(before: Array) -> void:
	_inks.clear()
	var fresh: int = 0
	for sector: int in layout.hidden_sectors:
		var blot := InkBlot.new(sector)
		_groups[sector * 2].add_child(blot)
		_inks[sector] = blot
		if sector not in before and is_inside_tree():
			blot.splat(fresh * 0.05)
			fresh += 1


## 테두리 = 빛을 받지 않는 어두운 색 · 양면(RaisedText._rim_mesh 가 감기는 방향을 맞추지 않는다).
func _rim_material(key: String, color: String) -> StandardMaterial3D:
	var material := MeshKit.material(key, color)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _raised_text(parent: Node3D, title: String, size: int, pixel: float, face_material: Material, rim_material: Material) -> RaisedText:
	var label := RaisedText.new(ThemeDB.fallback_font, size, pixel, face_material, rim_material)
	label.name = title
	parent.add_child(label, true)
	return label

func _place_badges() -> void:
	var r := BoardLayout.RADIUS * BoardArt.NUMBER_RATIO
	var hop_age: float = Time.get_ticks_msec() / 1000.0 - _hop_started if _hop_started >= 0.0 else -1.0
	if hop_age > HOP_SECONDS + HOP_STAGGER * 20.0:
		_hop_started = -1.0
		hop_age = -1.0
	for sector in range(_primary.size()):
		var label := _primary[sector]
		# 분리는 칸 경계에서만 일어난다. 번호는 한 장의 타일 중심을 따라가고 글자만 바로 세운다.
		var angle := sector * TAU / 20.0
		var radius := r
		if hop_age >= 0.0 and sector < _hop_from.size():
			# 숫자 섞기: 원래 칸에서 가까운 쪽으로 돌아 새 칸까지, 가운데쯤에서 가장 높이 뜬다.
			var travel: float = smoothstep(0.0, 1.0, clampf((hop_age - sector * HOP_STAGGER) / HOP_SECONDS, 0.0, 1.0))
			var steps: int = posmod(sector - _hop_from[sector] + 10, 20) - 10
			angle = (_hop_from[sector] + steps * travel) * TAU / 20.0
			radius = r * (1.0 + HOP_LIFT * sin(PI * travel))
		label.position = Vector3(sin(angle) * radius, cos(angle) * radius, BADGE_Z)
		label.rotation.z = -_spin.rotation.z
		label.scale = Vector3.ONE
		label.visible = true
		if _shape.get("cover", false) and hop_age < 0.0:
			_fit_guard_edge(label, sector, angle, r)
		if _inks.has(sector):
			# 얼룩은 판에 붙어 있다(숫자가 날아다녀도 제자리). 흐른 줄기가 늘 아래를 보게 세운다.
			_inks[sector].position = Vector3(sin(sector * TAU / 20.0) * r, cos(sector * TAU / 20.0) * r, INK_Z)
			_inks[sector].rotation.z = -_spin.rotation.z
			label.visible = false
	for mark in _ring_prints:
		mark.align()


## 숫자 배치가 같은 숫자들의 자리 바꿈이면(숫자 섞기·무효로 되돌림·차례가 바뀌어 원래대로) 날아가 앉는 연출을 시작한다.
## 값 자체가 바뀌었으면(점수 랜덤 변경) 연출하지 않는다. 같은 숫자가 여럿이면 앞에서부터 짝짓는다.
func _start_hop(before: Array, after: Array[int]) -> void:
	_hop_from.clear()
	if before.size() != after.size() or before.size() != 20 or before == after:
		return
	var sorted_before := before.duplicate()
	sorted_before.sort()
	var sorted_after := after.duplicate()
	sorted_after.sort()
	if sorted_before != sorted_after:
		return
	var used: Array[bool] = []
	used.resize(before.size())
	used.fill(false)
	for sector in range(after.size()):
		var from: int = sector
		for index in range(before.size()):
			if not used[index] and int(before[index]) == after[sector]:
				from = index
				used[index] = true
				break
		_hop_from.append(from)
	_hop_started = Time.get_ticks_msec() / 1000.0
	if is_inside_tree():
		Sfx.play_at(self, "riffle", global_position, -6.0, 1.15)


## 가림막 경계에서 '20'의 뒷자리만 읽히지 않게 한다. 같은 원래 구역 안에서만 옮긴다.
func _fit_guard_edge(label: RaisedText, sector: int, angle: float, radius: float) -> void:
	var origin := _groups[sector * 2].position
	var center: Vector3 = _spin.transform * (origin + label.position) / BoardLayout.RADIUS
	var half_width := 0.072 * label.text.length() * label.scale.x * _spin.scale.x
	var xy := Vector2(center.x, center.y)
	var left := BoardChaos.covered(xy - Vector2.RIGHT * half_width, _shape)
	var right := BoardChaos.covered(xy + Vector2.RIGHT * half_width, _shape)
	if left == right:
		return
	for sign_side: float in [-1.0, 1.0]:
		var theta := angle + sign_side * PI / 32.0
		var candidate := Vector3(sin(theta) * radius, cos(theta) * radius, label.position.z)
		center = _spin.transform * (origin + candidate) / BoardLayout.RADIUS
		xy = Vector2(center.x, center.y)
		var half := Vector2.RIGHT * half_width * 0.74
		if not BoardChaos.covered(xy - half, _shape) and not BoardChaos.covered(xy + half, _shape):
			label.scale *= 0.74
			label.position = candidate
			return
	label.visible = false


func _show_values() -> void:
	for fragment in range(_groups.size()):
		var sector: int = fragment / 2
		for node in _groups[fragment].get_children():
			if node is MeshInstance3D and sector in layout.blocked_sectors and not node.has_meta(PINNED_META):
				if not node.has_meta(BASE_MATERIAL_META):
					node.set_meta(BASE_MATERIAL_META, (node as MeshInstance3D).material_override)
				(node as MeshInstance3D).material_override = MeshKit.material("BlockedSector", "3b4141")
	_legend.visible = layout.ring_multipliers != [1, 2, 3] or layout.region_score(80) != 50 or layout.region_score(81) != 25
	if _legend.visible:
		_legend.text = "S×%d  D×%d  T×%d   B %d/%d" % [layout.ring_multipliers[0], layout.ring_multipliers[1], layout.ring_multipliers[2], layout.region_score(81), layout.region_score(80)]
	for key in layout.overrides:
		var region: int = int(key)
		if region >= 80: continue
		var sector: int = region / 4
		var edges := BoardLayout.ring_edges(layout.ring_scale)
		var radii: Array[float] = [(BoardLayout.OUTER_BULL + edges.x) / 2, (edges.x + edges.y) / 2, (edges.y + edges.z) / 2, (edges.z + 1) / 2]
		if sector in layout.hidden_sectors: continue
		var radius_ratio: float = radii[region % 4] / BoardArt.NUMBER_RATIO
		var text := str(layout.overrides[key])
		_add_ring_print(_primary[sector], "FixedScore%d" % region, text, radius_ratio)


func _add_ring_print(badge: RaisedText, title: String, text: String, radius_ratio: float) -> void:
	var tag := _raised_text(badge.get_parent(), title, 46, 0.00065,
		MeshKit.material("BoardFixedScore_Glow", "ffda86", 0.0, 0.45), _rim_material("BoardFixedScoreRim", "192126"))
	tag.text = text
	_ring_prints.append(RingPrint.new(badge, tag, radius_ratio))


## 지목·선택한 구역을 덮는 색(구역 지목·더블 오어 낫싱·봉쇄 구역·지뢰 심기 고르는 중).
const CHOICE_COLOR := Color(0.1, 0.5, 1.0, 0.62)


## 카드로 지목할 칸을 두 반쪽 모두 강조한다. 조각을 따라 움직이는 표시다.
func show_choice(sector: int) -> void:
	if sector == _selected_sector: return
	_selected_sector = sector
	for marker in _choice_marks:
		if is_instance_valid(marker):
			marker.get_parent().remove_child(marker)
			marker.queue_free()
	_choice_marks.clear()
	if sector < 0 or sector >= 20: return
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# 2026-11-28 사용자 요청 "지목된 구역이 눈에 잘 안 들어온다": 옅은 노랑(크림 칸과 섞였다) → 진한 파랑.
	# 과녁의 검정·크림·빨강·초록 어디에도 없는 색이라 어느 칸에 걸려도 구별된다.
	material.albedo_color = CHOICE_COLOR
	var angle: float = sector * TAU / 20.0
	for half in range(2):
		var marker := MeshKit.sector(_groups[sector * 2 + half], "CardChoice", BoardLayout.OUTER_BULL * BoardLayout.RADIUS, BoardLayout.RADIUS, angle - PI / 20 if half == 0 else angle, angle if half == 0 else angle + PI / 20, 0.006, material)
		_choice_marks.append(marker)
