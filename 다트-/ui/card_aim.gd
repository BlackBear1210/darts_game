extends Control
## [2026-12-19 카드 새 조작] "카드를 들면 빛나는 곳으로 날아간다" — 겨눈 사람 고르기와 금색 표시. 카드를 든 사람 화면에만 보인다.
##   사람 카드  조준점 근처면 된다(정확히 안 대도 가장 가까운 한 사람). 그 사람 몸에 금색 윤곽선 + 바뀔 때 한 번 번쩍 · "톡".
##   과녁 카드  어디를 겨눠도 과녁 둘레가 금색으로 빛난다.
## 고른 사람은 화면 안내일 뿐이다 — 쓸 수 있는지는 방장이 다시 본다(MatchCards._use).
## LoungeHud 가 매 프레임 refresh 를 부르고 target 을 읽는다.

const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const Sfx = preload("res://art/audio/sfx.gd")
const Style = preload("res://ui/lounge_style.gd")
## 몸 옆선에서 이만큼(1080p 픽셀) 벗어나도 잡힌다 · 이미 잡은 사람은 더 멀어져야 놓친다(둘 사이에서 깜빡이지 않게).
const REACH_PIXELS: float = 110.0
const STICKY_PIXELS: float = 45.0
## 몸통 반 너비(m) · 화면에서 재는 몸의 아래 · 위(발밑에서 m, 앉으면 엉덩이 높이 위로만).
const BODY_HALF: float = 0.26
const BODY_LOW: float = 0.3
const BODY_HIGH: float = 1.6
const SEATED_LOW: float = 0.7
const SEATED_HIGH: float = 1.3
## 윤곽선 굵기(1080p 픽셀) · 잡는 순간 굵어지는 배율과 돌아오는 시간(초).
const LINE_PIXELS: float = 5.0
const FLASH_SCALE: float = 2.4
const FLASH_SECONDS: float = 0.28
## 과녁 둘레 빛: 과녁 반지름의 배율(숫자 띠 바깥) · 점 수.
const BOARD_RING: float = 1.36
const BOARD_POINTS: int = 72
const OUTLINE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.25, 1.0);
uniform float pixels = 5.0;
void vertex() {
	// 화면에서 늘 같은 굵기가 되도록 투영한 뒤 법선 쪽으로 민다. 뒷면만 그려 몸 바깥 테두리만 남는다.
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec2 side = (PROJECTION_MATRIX * vec4(MODELVIEW_NORMAL_MATRIX * NORMAL, 0.0)).xy;
	clip.xy += normalize(side + vec2(0.00001)) * pixels * 2.0 / VIEWPORT_SIZE * clip.w;
	// 깊이만 몸 뒤로 물린다 → 얼굴 · 옷 주름 안쪽에는 줄이 안 생기고 바깥 둘레만 남는다.
	vec4 behind = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) - vec4(0.0, 0.0, 0.3, 0.0));
	clip.z = behind.z / behind.w * clip.w;
	POSITION = clip;
}
void fragment() {
	ALBEDO = tint.rgb;
}
"""

var game: GameView
## 지금 빛나는 사람(peer ID, 0 = 없음).
var target: int = 0
var _board: bool = false
var _outlined: Array[MeshInstance3D] = []
var _flash: float = 0.0
var _time: float = 0.0
static var _material: ShaderMaterial


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _exit_tree() -> void:
	_outline(null)


## card = 들고 있는 카드 종류(-1 = 안 들었음).
func refresh(card: int, delta: float) -> void:
	_time += delta
	_flash = maxf(0.0, _flash - delta / FLASH_SECONDS)
	var reach: int = Catalog.reach(card) if card >= 0 else Catalog.Reach.NONE
	var picked: int = _pick(card) if reach in [Catalog.Reach.OTHERS, Catalog.Reach.ANYONE] else 0
	if picked != target:
		target = picked
		_outline(game.actors.get(picked) as PlayerView)
		if picked != 0:
			_flash = 1.0
			Sfx.play(self, "tick", -4.0, 1.25)
	if not _outlined.is_empty():
		_outline_material().set_shader_parameter("pixels", LINE_PIXELS * size.y / 1080.0 * lerpf(1.0, FLASH_SCALE, _flash))
	var board: bool = card >= 0 and reach == Catalog.Reach.BOARD
	if board or _board:
		queue_redraw()
	_board = board


## 조준점(화면 가운데)에 몸이 가장 가까운 사람. 벽에 가렸거나 카드가 닿지 않는 사람은 뺀다.
func _pick(card: int) -> int:
	var camera: Camera3D = game.camera
	var me := game.actors.get(game.controller.local_peer_id) as PlayerView
	if camera == null or me == null:
		return 0
	var center: Vector2 = size * 0.5
	var unit: float = size.y / 1080.0
	var best: int = 0
	var best_distance: float = REACH_PIXELS * unit
	for id: int in game.actors:
		var actor := game.actors[id] as PlayerView
		if actor == me or actor.fallen or not actor.visible:
			continue
		var distance: float = _screen_distance(camera, actor, center)
		if id == target: distance -= STICKY_PIXELS * unit
		if distance >= best_distance or not _reaches(camera, me, actor, card):
			continue
		best = id
		best_distance = distance
	return best


## 조준점에서 몸(세로 막대)까지 화면 거리(px). 카메라 뒤면 INF.
static func _screen_distance(camera: Camera3D, actor: PlayerView, center: Vector2) -> float:
	var low: Vector3 = actor.global_position + Vector3.UP * (SEATED_LOW if actor.seated else BODY_LOW) * actor.body_scale
	var high: Vector3 = actor.global_position + Vector3.UP * (SEATED_HIGH if actor.seated else BODY_HIGH) * actor.body_scale
	if camera.is_position_behind(low) or camera.is_position_behind(high):
		return INF
	var bottom: Vector2 = camera.unproject_position(low)
	var half: float = camera.unproject_position(low + camera.global_basis.x * BODY_HALF * actor.body_scale).distance_to(bottom)
	var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(center, bottom, camera.unproject_position(high))
	return maxf(nearest.distance_to(center) - half, 0.0)


func _reaches(camera: Camera3D, me: PlayerView, actor: PlayerView, card: int) -> bool:
	var data: Dictionary = Catalog.card(card)
	if bool(data.get("aim", false)):
		return game.card_world != null and game.card_world.can_hit(me, actor, str(data.effect))
	var chest: Vector3 = actor.global_position + Vector3.UP * SEATED_HIGH * actor.body_scale
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, chest, 1)
	return camera.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## actor 몸에 금색 윤곽선을 씌운다(앞서 씌운 사람 것은 걷는다). null = 걷기만.
func _outline(actor: PlayerView) -> void:
	for mesh in _outlined:
		if is_instance_valid(mesh): mesh.material_overlay = null
	_outlined.clear()
	if actor == null:
		return
	for node in actor.body_meshes():
		node.material_overlay = _outline_material()
		_outlined.append(node)


static func _outline_material() -> ShaderMaterial:
	if _material == null:
		var shader := Shader.new()
		shader.code = OUTLINE_SHADER
		_material = ShaderMaterial.new()
		_material.shader = shader
		_material.set_shader_parameter("tint", Style.GOLD)
	return _material


func _draw() -> void:
	if not _board or game == null or game.camera == null:
		return
	var camera: Camera3D = game.camera
	var radius: float = BoardLayout.RADIUS * TableView.BOARD_SCALE * BOARD_RING
	var ring := PackedVector2Array()
	for index in range(BOARD_POINTS + 1):
		var angle: float = TAU * index / BOARD_POINTS
		var at: Vector3 = TableView.BOARD_CENTER + Vector3(cos(angle), sin(angle), 0.0) * radius
		if camera.is_position_behind(at):
			return
		ring.append(camera.unproject_position(at))
	var unit: float = size.y / 1080.0
	var pulse: float = 0.85 + 0.15 * sin(_time * 4.0)
	for glow: Vector2 in [Vector2(34.0, 0.14), Vector2(20.0, 0.25), Vector2(7.0, 1.0)]:
		draw_polyline(ring, Color(Style.GOLD, glow.y * pulse), glow.x * unit, true)
