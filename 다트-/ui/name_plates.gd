extends CanvasLayer
## [2026-11-29 사용자 요청 ②] "플레이어 캐릭터 위에 이름 표시가 잘 안 보임. 누가 누군지 모르겠음. 시각적으로 좋게."
##
## [왜 바꿨나] 예전 이름표는 머리 위 3D 글자(Label3D, 22px · 0.0026m/px)였다.
##   - 3D 글자라 멀어질수록 작아져 다트 홀 끝(7m)에서는 몇 픽셀이 되었다.
##   - 판 없이 얇은 외곽선뿐이라 크림색 벽지·놋쇠 조명 앞에서 글자가 배경에 묻혔다.
##   - 자리 표식(●▲■◆)이 글자 한 칸이라 색 구분이 약했다.
## [지금 방식 — 화면 이름표] 멀티 게임에서 흔히 쓰는 "머리 위 점을 화면에 투영해 2D 판을 그리는" 방식이다.
##   ① 늘 또렷하다: 2D 글자라 거리와 상관없이 픽셀이 깨지지 않는다. 대신 거리에 따라 MIN_SCALE~1.0 으로만 줄인다.
##   ② 배경에 안 묻힌다: 짙은 차콜 남색 반투명 알약 판(#1E222D) + 1.5px 웜 골드 테두리 + 옅은 그림자.
##   ③ 누가 누군지: 왼쪽 끝에 자리 색 모양(●▲■◆ — 왼쪽 위 점수 목록·발밑 매트와 같은 약속)을 크게 직접 그린다
##      (주아 글꼴에는 이 기호가 없어 글자 대신 도형으로 그린다). 판 아래 작은 꼬리가 머리를 가리킨다.
##   ④ 누구 차례인지: 차례인 사람은 테두리가 샌드 골드로 두꺼워지고 숨쉬며, 이름 옆에 작은 다트가 붙는다.
##   ⑤ 시야 소음 줄이기: 멀면(COMPACT_DISTANCE) 꼬리표·마이크를 빼고 이름만, 벽·기둥 뒤에 가리면 반투명(OCCLUDED_ALPHA).
## 같은 판 모양으로 NPC 말풍선(say — 요청 ④ 방해꾼 손님의 수다)도 그린다.
## [소유] GameView 가 화면이 있을 때 만든다. 판정·네트워크와 무관한 보이기 전용이다.
## 지금 화면을 그리는 카메라가 빼고 보는 몸(자기 몸 레이어)은 이름표도 그리지 않는다 → 내 이름표는 내 화면에 안 보이고,
## F1 봇 화면이나 쓰러진 3인칭 화면에서도 저절로 맞는다.

const Style = preload("res://ui/lounge_style.gd")
const UiIcon = preload("res://ui/ui_icon.gd")

## 판 색: 짙은 차콜 남색 반투명 · 웜 골드 테두리 · 차례 때 샌드 골드.
const PLATE_FILL := Color(0.118, 0.133, 0.176, 0.86)
const PLATE_EDGE := Color(0.81, 0.65, 0.36, 0.8)
const TURN_EDGE := Color(0.96, 0.79, 0.45, 1.0)
const NAME_COLOR := Color("f3ecdc")
## 1080p 기준 글자 크기(px). 화면 높이에 맞춰 같이 커진다.
const NAME_SIZE: int = 21
const TAG_SIZE: int = 14
## 거리(m)에 따른 크기: NEAR_DISTANCE 안은 1.0, FAR_DISTANCE 밖은 MIN_SCALE(그 사이는 부드럽게).
const NEAR_DISTANCE: float = 3.0
const FAR_DISTANCE: float = 14.0
const MIN_SCALE: float = 0.66
## 이보다 멀면 이름과 자리 모양만 보인다(꼬리표·마이크·차례 다트 빼기).
const COMPACT_DISTANCE: float = 10.5
## [2026-12-04 사용자 요청 ⑤] "캐릭터가 멀어지면 닉네임도 흐릿하게 — 거리 기준은 알아서."
##   FADE_NEAR(6m) 안 = 또렷하게: 카드 테이블 건너편(지름 약 3m) · 바 · 옆 사람 거리. 말을 거는 거리라 늘 읽혀야 한다.
##   FADE_FAR(14m) 밖 = FAR_ALPHA: 다트 홀 투척선 ↔ 라운지 끝(방을 가로지르는 거리). 사라지진 않고 "저기 누가 있다" 정도만.
##   그 사이는 부드럽게(smoothstep). 지금 던지는 사람은 멀어도 TURN_FAR_ALPHA 아래로는 흐려지지 않는다(차례를 찾게).
##   벽 뒤에 가려진 흐림(OCCLUDED_ALPHA)과는 곱해서 쓴다.
const FADE_NEAR: float = 6.0
const FADE_FAR: float = 14.0
const FAR_ALPHA: float = 0.35
const TURN_FAR_ALPHA: float = 0.75
## 벽·가구 뒤에 가렸을 때 투명도. 가렸는지는 이 간격(초)마다 한 번 광선으로 본다(사람마다 박자를 흩뜨린다).
const OCCLUDED_ALPHA: float = 0.36
const OCCLUSION_INTERVAL: float = 0.12
## 판이 따라가는 빠르기(투명도·크기). 화면 자리는 매 프레임 그대로 붙인다(지연 없이).
const FOLLOW_RATE: float = 14.0
## 말풍선 높이(NPC 발밑에서 m) · 기본 표시 시간(초).
const BUBBLE_HEIGHT: float = 2.2
const BUBBLE_SECONDS: float = 2.6

var game: Node3D
var _root: Control
## PlayerView → 판 정보 {"node": Control, "panel", "icon", "name", "dart", "tags", "mic", "alpha", "occluded", "next_check", "turn"}
var _plates: Dictionary = {}
## Node3D(말하는 NPC) → {"node": Control, "label", "until", "alpha"}
var _bubbles: Dictionary = {}
var _time: float = 0.0
var _normal_box: StyleBoxFlat
var _turn_box: StyleBoxFlat


func _ready() -> void:
	name = "NamePlates"
	# HUD(층 10)보다 아래 — 점수·카드·경고 배지가 늘 이름표 위에 그려진다.
	# 화면에 묻은 음식(ui/screen_splat.gd, 층 9)도 이름표 위에 덮인다(렌즈에 묻은 것처럼).
	layer = 8
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_normal_box = _box(PLATE_EDGE, 1.5, Color(Style.INK, 0.45), 6)
	_turn_box = _box(TURN_EDGE, 2.5, Color(TURN_EDGE, 0.42), 12)


## 알약 판 모양. 모서리 반지름을 크게(높이의 절반 이상) 줘서 양끝이 둥글다.
static func _box(edge: Color, width: float, glow: Color, glow_size: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PLATE_FILL
	box.border_color = edge
	box.set_border_width_all(maxi(1, roundi(width)))
	box.set_corner_radius_all(40)
	box.corner_detail = 10
	box.content_margin_left = 9
	box.content_margin_right = 13
	box.content_margin_top = 3
	box.content_margin_bottom = 4
	box.shadow_color = glow
	box.shadow_size = glow_size
	box.shadow_offset = Vector2(0, 2)
	box.anti_aliasing = true
	return box


func _process(delta: float) -> void:
	_time += delta
	# 정전 동안에는 누가 누구인지 모르게 이름표를 모두 감춘다(2026-12-19, GameView.lights_out).
	visible = game != null and game.is_visible_in_tree() and not game.lights_out and not (game.finale_stage != null and game.finale_stage.live)
	if not visible:
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var screen: Vector2 = _root.get_viewport_rect().size
	var resolution: float = clampf(screen.y / 1080.0, 0.6, 2.0)
	var actors: Array = game.actors.values()
	# 없어진 사람의 판은 지운다(경기 중 나간 사람).
	for actor: Variant in _plates.keys():
		if not is_instance_valid(actor) or not actors.has(actor):
			(_plates[actor].node as Control).queue_free()
			_plates.erase(actor)
	var drawn: Array = []
	for actor: PlayerView in actors:
		if actor.identity == null:
			continue
		if not actor.screen_plate:
			actor.use_screen_plate(true)
		if not _plates.has(actor):
			_plates[actor] = _make_plate(actor)
		var plate: Dictionary = _plates[actor]
		var distance: float = _place_plate(plate, actor, camera, screen, resolution, delta)
		if distance >= 0.0:
			drawn.append([distance, plate.node])
	# 가까운 사람이 위에 그려지게 순서를 맞춘다(겹쳐 서 있을 때 앞사람 이름이 보인다).
	drawn.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	for index in range(drawn.size()):
		_root.move_child(drawn[index][1], index)
	_place_bubbles(camera, screen, resolution, delta)


## 한 사람의 판을 만든다: [자리 모양] 이름 [다트] 꼬리표 [마이크] + 아래 꼬리.
func _make_plate(actor: PlayerView) -> Dictionary:
	var holder := VBoxContainer.new()
	holder.name = "Plate_%d" % actor.identity.peer_id
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_theme_constant_override("separation", -1)
	holder.alignment = BoxContainer.ALIGNMENT_END
	_root.add_child(holder)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _normal_box)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.add_child(panel)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(row)
	var icon := SeatMark.new()
	icon.seat = actor.identity.seat
	icon.custom_minimum_size = Vector2(19, 19)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var name_label := Style.label(row, actor.identity.display_name, NAME_SIZE, NAME_COLOR)
	name_label.add_theme_color_override("font_outline_color", Color(Style.INK, 0.9))
	name_label.add_theme_constant_override("outline_size", 4)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var dart := TurnDart.new()
	dart.custom_minimum_size = Vector2(24, 14)
	dart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dart.visible = false
	row.add_child(dart)
	var tags := Style.label(row, "", TAG_SIZE, Style.MUTED)
	tags.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tags.visible = false
	var mic := TextureRect.new()
	mic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mic.custom_minimum_size = Vector2(17, 17)
	mic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mic.visible = false
	row.add_child(mic)
	var tail := PlateTail.new()
	tail.custom_minimum_size = Vector2(16, 8)
	tail.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.add_child(tail)
	return {"node": holder, "panel": panel, "icon": icon, "name": name_label, "dart": dart, "tags": tags, "mic": mic,
		"tail": tail, "alpha": 0.0, "occluded": false, "next_check": randf() * OCCLUSION_INTERVAL, "turn": false, "mic_state": -2}


## 판 자리·크기·내용을 이번 프레임에 맞춘다. 그렸으면 카메라까지 거리, 안 그렸으면 −1.
func _place_plate(plate: Dictionary, actor: PlayerView, camera: Camera3D, screen: Vector2, resolution: float, delta: float) -> float:
	var node := plate.node as Control
	var anchor: Vector3 = actor.name_anchor()
	# 이 카메라가 빼고 보는 몸(= 이 카메라 주인) · 안 보이는 사람 · 카메라 뒤쪽은 그리지 않는다.
	var own_layer: bool = not camera.get_cull_mask_value(actor.identity.seat + 2)
	if own_layer or not actor.is_visible_in_tree() or camera.is_position_behind(anchor):
		node.visible = false
		plate.alpha = 0.0
		return -1.0
	var point: Vector2 = camera.unproject_position(anchor)
	if point.x < -200.0 or point.y < -200.0 or point.x > screen.x + 200.0 or point.y > screen.y + 200.0:
		node.visible = false
		return -1.0
	var distance: float = camera.global_position.distance_to(anchor)
	_refresh_content(plate, actor, distance)
	plate.next_check = float(plate.next_check) - delta
	if float(plate.next_check) <= 0.0:
		plate.next_check = OCCLUSION_INTERVAL
		plate.occluded = _blocked(camera, anchor)
	var rate: float = 1.0 - exp(-FOLLOW_RATE * delta)
	var fade: float = smoothstep(FADE_NEAR, FADE_FAR, distance)
	var target_alpha: float = (OCCLUDED_ALPHA if bool(plate.occluded) else 1.0) * lerpf(1.0, TURN_FAR_ALPHA if bool(plate.turn) else FAR_ALPHA, fade)
	plate.alpha = lerpf(float(plate.alpha), target_alpha, rate)
	node.visible = true
	node.modulate = Color(1, 1, 1, float(plate.alpha))
	var far: float = clampf(inverse_lerp(NEAR_DISTANCE, FAR_DISTANCE, distance), 0.0, 1.0)
	var scale_now: float = lerpf(1.0, MIN_SCALE, far) * resolution
	if bool(plate.turn):
		# 차례인 사람: 조금 더 크고 아주 천천히 숨쉰다.
		scale_now *= 1.07 + sin(_time * 4.2) * 0.025
	node.reset_size()
	node.pivot_offset = Vector2(node.size.x * 0.5, node.size.y)
	node.scale = Vector2.ONE * scale_now
	# 판 아래 꼬리 끝이 머리 위 점에 오게 둔다.
	node.position = point - Vector2(node.size.x * 0.5, node.size.y)
	return distance


## 꼬리표·차례·마이크가 바뀌었을 때만 글자·모양을 바꾼다.
func _refresh_content(plate: Dictionary, actor: PlayerView, distance: float) -> void:
	var compact: bool = distance > COMPACT_DISTANCE
	var turn: bool = actor.is_throwing_turn()
	if turn != bool(plate.turn):
		plate.turn = turn
		(plate.panel as PanelContainer).add_theme_stylebox_override("panel", _turn_box if turn else _normal_box)
		(plate.tail as PlateTail).edge = TURN_EDGE if turn else PLATE_EDGE
		(plate.tail as PlateTail).queue_redraw()
	(plate.dart as Control).visible = turn
	var name_label := plate.name as Label
	if name_label.text != actor.identity.display_name:
		name_label.text = actor.identity.display_name
	var tags_label := plate.tags as Label
	var tags: String = " · ".join(actor.plate_tags())
	tags_label.visible = not compact and not tags.is_empty()
	if tags_label.text != tags:
		tags_label.text = tags
	var mic := plate.mic as TextureRect
	if int(plate.mic_state) != actor.mic_state:
		plate.mic_state = actor.mic_state
		if actor.mic_state >= 0:
			mic.texture = UiIcon.mic_texture(actor.mic_state)
	mic.visible = not compact and actor.mic_state >= 0
	# 말하는 중이면 목소리 크기만큼 마이크가 커진다(예전 3D 마이크와 같은 느낌).
	mic.scale = Vector2.ONE * (1.0 + clampf(actor.mic_level, 0.0, 1.0) * 0.3 if actor.mic_state == 1 else 1.0)
	mic.pivot_offset = mic.size * 0.5


## 카메라 → 머리 위 점 사이에 벽·가구(충돌 층 1)가 있는가. 캐릭터 몸(층 2)은 보지 않는다.
func _blocked(camera: Camera3D, anchor: Vector3) -> bool:
	var world := camera.get_world_3d()
	if world == null:
		return false
	var from: Vector3 = camera.global_position
	var to: Vector3 = anchor + (from - anchor).normalized() * 0.25
	var hit := world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	return not hit.is_empty()


# ─────────────────────────────── 말풍선(요청 ④ NPC 수다) ───────────────────────────────

## who(NPC 등 Node3D) 머리 위에 말풍선을 seconds 초 띄운다. 같은 사람이 또 말하면 글자만 바꾼다.
func say(who: Node3D, text: String, seconds: float = BUBBLE_SECONDS, accent: Color = Style.GOLD) -> void:
	if who == null or not is_instance_valid(who):
		return
	if not _bubbles.has(who):
		_bubbles[who] = _make_bubble()
	var bubble: Dictionary = _bubbles[who]
	(bubble.label as Label).text = text
	(bubble.box as StyleBoxFlat).border_color = accent
	bubble.until = _time + seconds
	bubble.born = _time


func _make_bubble() -> Dictionary:
	var holder := VBoxContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_theme_constant_override("separation", -1)
	_root.add_child(holder)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# 말풍선은 이름표와 반대로 밝은 크림 판 + 잉크 글자(한눈에 "말"로 읽힌다).
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Style.CREAM, 0.96)
	box.border_color = Style.GOLD
	box.set_border_width_all(2)
	box.set_corner_radius_all(14)
	box.corner_detail = 8
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 6
	box.content_margin_bottom = 7
	box.shadow_color = Color(Style.INK, 0.4)
	box.shadow_size = 6
	box.shadow_offset = Vector2(0, 3)
	panel.add_theme_stylebox_override("panel", box)
	holder.add_child(panel)
	var label := Style.label(panel, "", 20, Style.CARD_INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tail := PlateTail.new()
	tail.fill = Color(Style.CREAM, 0.96)
	tail.edge = Style.GOLD
	tail.custom_minimum_size = Vector2(18, 10)
	tail.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.add_child(tail)
	return {"node": holder, "label": label, "box": box, "until": 0.0, "born": 0.0}


func _place_bubbles(camera: Camera3D, screen: Vector2, resolution: float, _delta: float) -> void:
	for who: Variant in _bubbles.keys():
		var bubble: Dictionary = _bubbles[who]
		var node := bubble.node as Control
		if not is_instance_valid(who) or _time > float(bubble.until) + 0.3:
			node.queue_free()
			_bubbles.erase(who)
			continue
		var target := who as Node3D
		var anchor: Vector3 = target.global_position + Vector3.UP * BUBBLE_HEIGHT
		if camera.is_position_behind(anchor) or not target.is_visible_in_tree():
			node.visible = false
			continue
		var age: float = _time - float(bubble.born)
		var left: float = float(bubble.until) - _time
		# 톡 튀어나왔다가(0.7 → 1.08 → 1.0) 끝날 때 흐려진다.
		var pop: float = clampf(age / 0.18, 0.0, 1.0)
		var size_now: float = lerpf(0.7, 1.0, pop) + sin(pop * PI) * 0.08
		var distance: float = camera.global_position.distance_to(anchor)
		var far: float = clampf(inverse_lerp(NEAR_DISTANCE, FAR_DISTANCE, distance), 0.0, 1.0)
		node.visible = true
		node.modulate.a = clampf(left / 0.3, 0.0, 1.0)
		node.reset_size()
		node.pivot_offset = Vector2(node.size.x * 0.5, node.size.y)
		node.scale = Vector2.ONE * size_now * lerpf(1.0, 0.75, far) * resolution
		node.position = camera.unproject_position(anchor) - Vector2(node.size.x * 0.5, node.size.y)
		_root.move_child(node, _root.get_child_count() - 1)


# ─────────────────────────────── 작은 그림들 ───────────────────────────────

## 자리 모양(●▲■◆)을 자리 색으로 직접 그린다(잉크 테두리 + 위쪽 하이라이트). 색약이어도 모양으로 구분된다.
class SeatMark extends Control:
	var seat: int = 0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var radius: float = minf(size.x, size.y) * 0.46
		var color: Color = PlayerLook.COLORS[seat % PlayerLook.COLORS.size()]
		var ink := Color("12151c")
		var points: PackedVector2Array = outline_of(seat % 4, center, radius)
		var grown: PackedVector2Array = outline_of(seat % 4, center, radius + 1.8)
		draw_colored_polygon(grown, ink)
		draw_colored_polygon(points, color.lightened(0.12))
		# 위쪽 하이라이트(작은 반짝임) — 판 위에서 도형이 조금 볼록해 보인다.
		draw_circle(center + Vector2(-radius * 0.28, -radius * 0.3), radius * 0.18, Color(1, 1, 1, 0.45))

	## 모양 0 원 · 1 세모 · 2 네모 · 3 마름모의 바깥선.
	static func outline_of(shape: int, center: Vector2, radius: float) -> PackedVector2Array:
		var points := PackedVector2Array()
		match shape:
			0:
				for index in range(28):
					points.append(center + Vector2.from_angle(TAU * index / 28.0) * radius)
			1:
				for index in range(3):
					points.append(center + Vector2.from_angle(-PI / 2 + TAU * index / 3.0) * radius * 1.12 + Vector2(0, radius * 0.16))
			2:
				var half: float = radius * 0.82
				points = PackedVector2Array([center + Vector2(-half, -half), center + Vector2(half, -half), center + Vector2(half, half), center + Vector2(-half, half)])
			_:
				points = PackedVector2Array([center + Vector2(0, -radius * 1.08), center + Vector2(radius * 0.9, 0), center + Vector2(0, radius * 1.08), center + Vector2(-radius * 0.9, 0)])
		return points


## 차례 표시: 오른쪽을 겨눈 작은 다트(촉 · 몸통 · 깃). 샌드 골드.
class TurnDart extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var gold := Color(0.96, 0.79, 0.45)
		var ink := Color("12151c")
		var y: float = size.y * 0.5
		var tip := Vector2(size.x - 1.0, y)
		var shaft_from := Vector2(size.x * 0.32, y)
		for pass_index in range(2):
			var tint: Color = ink if pass_index == 0 else gold
			var width: float = 4.2 if pass_index == 0 else 2.2
			draw_line(shaft_from, tip - Vector2(4, 0), tint, width, true)
			draw_colored_polygon(PackedVector2Array([tip + Vector2(pass_index - 1, 0), tip + Vector2(-6, -3.2 - (1 - pass_index)), tip + Vector2(-6, 3.2 + (1 - pass_index))]), tint)
			draw_colored_polygon(PackedVector2Array([shaft_from + Vector2(2, 0), Vector2(1, y - 5.5 - (1 - pass_index)), Vector2(4.5, y), Vector2(1, y + 5.5 + (1 - pass_index))]), tint)


## 판 아래 작은 꼬리(머리를 가리키는 세모). 판과 같은 색·테두리.
class PlateTail extends Control:
	## 기본값 = 이름표 판 색(바깥 PLATE_FILL · PLATE_EDGE 와 같은 값 — 안쪽 클래스라 직접 적는다).
	var fill: Color = Color(0.118, 0.133, 0.176, 0.86)
	var edge: Color = Color(0.81, 0.65, 0.36, 0.8)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var top_left := Vector2(0, 0)
		var top_right := Vector2(size.x, 0)
		var tip := Vector2(size.x * 0.5, size.y)
		draw_colored_polygon(PackedVector2Array([top_left, top_right, tip]), fill)
		draw_line(top_left, tip, edge, 1.5, true)
		draw_line(top_right, tip, edge, 1.5, true)
