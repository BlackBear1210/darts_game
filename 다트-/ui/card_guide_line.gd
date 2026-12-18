extends Control
## [2026-12-18 사용자 요청 "유도선"] 꺼내 든 카드에서 그 카드가 걸릴 사람까지 화면 위에 그리는 크림색 점선.
## 고른 시안 = A 고친 판(저장소 최상위 output/guide_line_20261218/유도선_시안_A_고친판.html): 시작 원 없음 · 크림 흰색.
## 게임 공간(3D)이 아니라 HUD 에 그린다.
## - 선은 카드 앞면 뒤에서 윗변을 뚫고 나와(앞면 안쪽은 그리지 않는다) 위로 휘어 대상 가슴 옆에서 끝난다.
## - 대상 둘레에 점선 고리(서 있으면 발밑, 앉았으면 엉덩이 높이, 나 = 왼쪽 위 점수 줄의 내 자리 표시 둘레).
## - 대상이 화면 밖이면 화면 가장자리까지 긋고 화살촉으로 그쪽을 가리킨다(고리 없음).
## - 점은 카드 → 대상 쪽으로 흐르고 고리는 돈다. 움직임 줄이기 설정이면 멈춘 점선이다.
## - 대상이 한 명인데 바뀌면(Tab) 선 끝이 새 대상으로 미끄러져 간다.
## 대상 고르기 · 3D → 화면 투영은 LoungeHud._update_guide 가 하고, 여기는 곡선 · 자르기 · 점선 · 그리기만 한다.
## 좌표 = 뷰포트 픽셀(이 노드는 HUD 배율이 걸리지 않은 CanvasLayer 바로 아래). 굵기 · 간격은 화면 높이 1080 기준 값에 비례한다.
## [렉 규칙 8 — docs/개발_주의사항_렉과_핑.md] 원을 찍지 않고 선분 묶음을 두 번(그림자 · 크림)만 그린다.

const Preferences = preload("res://ui/player_preferences.gd")

## HUD 글자와 같은 크림(LoungeStyle.CREAM). 밝은 바닥 · 벽에서도 보이게 밑에 옅은 잉크 그림자를 깐다.
const CREAM := Color("efe8d8")
const SHADE := Color(0.07, 0.08, 0.11, 0.45)
## 아래 길이는 모두 화면 높이 1080 기준 픽셀.
const WIDTH: float = 5.0
const SHADE_WIDTH: float = 9.0
const DASH: float = 14.0
const GAP: float = 10.0
## 점이 흐르는 빠르기(px/초)와 고리 점선 · 도는 빠르기.
const FLOW: float = 53.0
const RING_DASH: float = 16.0
const RING_GAP: float = 16.0
const RING_FLOW: float = 40.0
## 곡선을 몇 토막으로 재는가. 휘는 높이 = 카드~대상 거리 × BULGE(최소 · 최대 px).
const CURVE_STEPS: int = 40
const BULGE: float = 0.36
const BULGE_MIN: float = 40.0
const BULGE_MAX: float = 320.0
## 선이 시작하는 점 = 앞면 윗변 가운데에서 카드 가운데 쪽으로 이만큼(0 = 윗변, 1 = 가운데). 앞면 안쪽은 잘라서 카드 뒤에서 나와 보인다.
const START_INSET: float = 0.24
## 화면 밖 대상을 가리키는 화살촉 날개 길이와 벌린 각.
const ARROW: float = 18.0
const ARROW_SPREAD: float = 0.62
## 대상이 여럿(모두에게 쓰는 카드)이면 선이 여러 줄이라 조금 가늘게.
const MANY_WIDTH: float = 0.7
const FADE_SECONDS: float = 0.15
const RETARGET_SECONDS: float = 0.2

var _alpha: float = 0.0
var _clock: float = 0.0
var _quad := PackedVector2Array()
## {key: peer, end: Vector2, ring: PackedVector2Array(닫힌 고리, 비면 없음), edge: bool(화면 밖)}
var _targets: Array = []
## 그릴 선분(두 점씩). 그림자와 크림이 같은 선분을 굵기만 달리해 그린다.
var _segments := PackedVector2Array()
var _width_scale: float = 1.0
var _key: int = 0
var _has_key: bool = false
var _blend: float = 1.0
var _blend_from := Vector2.ZERO
var _last_end := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## 매 프레임 LoungeHud 가 부른다. quad = 꺼내 든 카드 앞면의 화면 네 꼭짓점(한 바퀴 순서), targets = 위 _targets 모양,
## shown = 0~1(좌클릭 충전 중에는 0 쪽 — HUD 집중 값). 대상이 없으면 마지막 모양 그대로 옅어지며 사라진다.
func refresh(quad: PackedVector2Array, targets: Array, shown: float, delta: float) -> void:
	var wanted: bool = quad.size() == 4 and not targets.is_empty() and shown > 0.0
	_alpha = move_toward(_alpha, clampf(shown, 0.0, 1.0) if wanted else 0.0, delta / FADE_SECONDS)
	if _alpha <= 0.0:
		_has_key = false
		if visible:
			visible = false
			_segments.clear()
		return
	_clock += delta
	if wanted:
		_quad = quad
		_targets = targets
		if targets.size() == 1:
			var key: int = int((targets[0] as Dictionary).get("key", 0))
			if _has_key and key != _key:
				_blend_from = _last_end
				_blend = 0.0
			_key = key
			_has_key = true
		else:
			_has_key = false
			_blend = 1.0
	_blend = minf(1.0, _blend + delta / RETARGET_SECONDS)
	_width_scale = maxf(size.y, 1.0) / 1080.0
	_rebuild()
	visible = true
	queue_redraw()


func _rebuild() -> void:
	_segments.clear()
	var s: float = _width_scale
	var start: Vector2 = start_point(_quad)
	var flow: float = 0.0 if Preferences.reduced_motion else _clock
	for target: Dictionary in _targets:
		var end: Vector2 = target.end
		var ring: PackedVector2Array = target.get("ring", PackedVector2Array())
		if _targets.size() == 1:
			if _blend < 1.0:
				# 대상이 바뀌면 선 끝과 고리가 옛 자리에서 새 자리로 미끄러진다.
				var moved: Vector2 = _blend_from.lerp(end, smoothstep(0.0, 1.0, _blend)) - end
				end += moved
				var shifted := PackedVector2Array()
				for point in ring: shifted.append(point + moved)
				ring = shifted
			_last_end = end
		var points: PackedVector2Array = curve_points(start, end, s)
		add_dashes(points, exit_length(points, _quad), fposmod(flow * FLOW * s, (DASH + GAP) * s), DASH * s, GAP * s, _segments)
		if bool(target.get("edge", false)):
			var tangent: Vector2 = (points[points.size() - 1] - points[points.size() - 2]).normalized()
			for side in [-1.0, 1.0]:
				_segments.append(end)
				_segments.append(end - tangent.rotated(ARROW_SPREAD * side) * ARROW * s)
		if ring.size() >= 3:
			var loop := ring.duplicate()
			loop.append(ring[0])
			add_dashes(loop, 0.0, fposmod(flow * RING_FLOW * s, (RING_DASH + RING_GAP) * s), RING_DASH * s, RING_GAP * s, _segments)


func _draw() -> void:
	if _segments.is_empty():
		return
	var thin: float = MANY_WIDTH if _targets.size() > 1 else 1.0
	draw_multiline(_segments, Color(SHADE, SHADE.a * _alpha), SHADE_WIDTH * _width_scale * thin, true)
	draw_multiline(_segments, Color(CREAM, _alpha), WIDTH * _width_scale * thin, true)


## 테스트용: 지금 그릴 선분 수.
func segment_count() -> int:
	return _segments.size() / 2


# ─────────────────────────────── 계산(정적 · 시험에서 바로 부른다) ───────────────────────────────

## 선이 시작하는 점: 화면에서 위쪽 두 꼭짓점(윗변)의 가운데를 카드 가운데 쪽으로 START_INSET 만큼 넣은 점.
static func start_point(quad: PackedVector2Array) -> Vector2:
	if quad.size() != 4:
		return Vector2.ZERO
	var order: Array = [0, 1, 2, 3]
	order.sort_custom(func(a: int, b: int) -> bool: return quad[a].y < quad[b].y)
	var top: Vector2 = (quad[order[0]] + quad[order[1]]) * 0.5
	var center: Vector2 = (quad[0] + quad[1] + quad[2] + quad[3]) * 0.25
	return top.lerp(center, START_INSET)


## 3차 곡선의 두 조절점. 카드에서 위로 솟았다가 대상 쪽으로 내려온다(시안 A 와 같은 모양).
## 거의 세로로 올라가면(왼쪽 위 점수 줄의 나) 위로 솟을 수 없으니 화면 안쪽(오른쪽)으로 휜다.
static func control_points(start: Vector2, end: Vector2, s: float = 1.0) -> PackedVector2Array:
	var line: Vector2 = end - start
	var length: float = line.length()
	if length < 1.0:
		return PackedVector2Array([start, end])
	var bulge: float = clampf(length * BULGE, BULGE_MIN * s, BULGE_MAX * s)
	if absf(line.x) < absf(line.y) * 0.7:
		var normal := Vector2(line.y, -line.x) / length
		if normal.x < 0.0: normal = -normal
		return PackedVector2Array([start + line * 0.12 + normal * bulge, start + line * 0.65 + normal * bulge * 0.75])
	return PackedVector2Array([start + Vector2(line.x * 0.13, -bulge), end + Vector2(-line.x * 0.36, -bulge * 0.31)])


static func curve_points(start: Vector2, end: Vector2, s: float = 1.0) -> PackedVector2Array:
	var control: PackedVector2Array = control_points(start, end, s)
	var points := PackedVector2Array()
	for step in range(CURVE_STEPS + 1):
		var t: float = float(step) / CURVE_STEPS
		var u: float = 1.0 - t
		points.append(start * u * u * u + control[0] * 3.0 * u * u * t + control[1] * 3.0 * u * t * t + end * t * t * t)
	return points


## 선이 카드 앞면(quad)을 빠져나오는 곳까지의 길이 — 그 앞은 그리지 않는다(카드 뒤에서 나와 보이게).
static func exit_length(points: PackedVector2Array, quad: PackedVector2Array) -> float:
	if quad.size() < 3 or points.size() < 2 or not Geometry2D.is_point_in_polygon(points[0], quad):
		return 0.0
	var walked: float = 0.0
	for index in range(1, points.size()):
		var a: Vector2 = points[index - 1]
		var b: Vector2 = points[index]
		if Geometry2D.is_point_in_polygon(b, quad):
			walked += a.distance_to(b)
			continue
		# a 는 안, b 는 밖 — 경계를 반씩 좁혀 찾는다.
		var inside: float = 0.0
		var outside: float = 1.0
		for _i in range(10):
			var middle: float = (inside + outside) * 0.5
			if Geometry2D.is_point_in_polygon(a.lerp(b, middle), quad): inside = middle
			else: outside = middle
		return walked + a.distance_to(b) * outside
	return walked


## 꺾은선(points)을 따라 from 부터 끝까지 점선을 깐다. offset = 점 무늬가 앞으로 밀린 거리(흐름). 선분 두 점씩 out 에 붙인다.
static func add_dashes(points: PackedVector2Array, from: float, offset: float, dash: float, gap: float, out: PackedVector2Array) -> void:
	if points.size() < 2 or dash <= 0.0:
		return
	var lengths := PackedFloat32Array([0.0])
	for index in range(1, points.size()):
		lengths.append(lengths[index - 1] + points[index - 1].distance_to(points[index]))
	var total: float = lengths[lengths.size() - 1]
	var period: float = dash + gap
	var a: float = floorf((from - offset) / period) * period + offset
	while a < total:
		var low: float = maxf(a, from)
		var high: float = minf(a + dash, total)
		if high > low + 0.5:
			out.append(_point_at(points, lengths, low))
			out.append(_point_at(points, lengths, high))
		a += period


static func _point_at(points: PackedVector2Array, lengths: PackedFloat32Array, at: float) -> Vector2:
	var index: int = clampi(lengths.bsearch(at), 1, points.size() - 1)
	var span: float = lengths[index] - lengths[index - 1]
	var t: float = 0.0 if span <= 0.0 else clampf((at - lengths[index - 1]) / span, 0.0, 1.0)
	return points[index - 1].lerp(points[index], t)


## 화면 밖 대상: 화면 가운데에서 direction 쪽으로 나가다 area 가장자리에 닿는 점.
static func edge_point(area: Rect2, direction: Vector2) -> Vector2:
	var center: Vector2 = area.get_center()
	var half: Vector2 = area.size * 0.5
	var toward: Vector2 = direction.normalized() if direction.length() > 0.0001 else Vector2.RIGHT
	var reach: float = INF
	if absf(toward.x) > 0.0001: reach = minf(reach, half.x / absf(toward.x))
	if absf(toward.y) > 0.0001: reach = minf(reach, half.y / absf(toward.y))
	return center + toward * reach
