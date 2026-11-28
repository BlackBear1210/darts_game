extends RefCounted
## DARTY 모양 모음(2026-11-29). 사용자: "UI 좋다. 근데 너무 일정한 모양이라 더 다양하게 — 버튼 디테일,
## 다트 게임과 방해 카드를 쓰는 게임이라는 정체성이 더 들어가면 좋겠다."
##
## 예전에는 버튼·판이 모두 같은 둥근 사각형(StyleBoxFlat)이었다. 이 파일은 우리 카드 그림(art/cards/)에 이미 있는
## 모양 말과 다트 자체의 모양을 UI 로 옮긴다.
##   CHAMFER = 모서리를 깎은 팔각 판(카드 왼쪽 위 팔각 배지) — 보조 버튼·탭·방해(위험) 버튼
##   DART    = 오른쪽 끝은 다트 촉처럼 뾰족, 왼쪽 끝은 깃처럼 V 로 파임 — "앞으로 가기" 확정 버튼
##   TICKET  = 양옆 가운데가 반원으로 파인 카드·표 — 큰 메뉴 카드(카드 한 장을 고르는 느낌)
##   ROUND   = 둥근 사각형(판넬) — 안쪽 한 줄 더(카드 이중 테두리)와 아래 체크무늬 띠를 얹을 수 있다
## 장식: checker = 아래 체크무늬 띠(카드 그림 맨 아래 띠) · hazard = 왼쪽 사선 경고 띠(방해·나가기) · frame = 안쪽 테두리.
##
## 글꼴·색은 ui/lounge_style.gd 가 정한다. 이 파일은 모양만 그린다(색을 인자로 받는다).

## 카드 그림의 분류 색(art/cards/ 에서 뽑음). 메뉴·배지에서 "어떤 종류의 카드인가"처럼 쓴다.
const SUIT_RED := Color("9a2f24")
const SUIT_GREEN := Color("17604b")
const SUIT_PLUM := Color("7c4260")
const SUIT_NAVY := Color("2d4a72")
const PARCHMENT := Color("efe8d8")


## 그리기용 StyleBox. 테마(Style.theme)와 버튼별 덮어쓰기에 그대로 넣는다.
## StyleBox 의 _draw 를 스크립트로 바꿔 그린다(StyleBoxFlat 으로는 깎은 모서리·촉·파인 홈을 못 만든다).
## 값은 @export 로 둔다 — 다른 코드가 테마 상자를 duplicate() 해도 모양·색이 그대로 따라온다.
class ShapeBox extends StyleBox:
	enum Shape { CHAMFER, DART, TICKET, ROUND }
	@export var shape: int = Shape.CHAMFER
	@export var fill := Color.WHITE
	@export var edge := Color.TRANSPARENT
	@export var edge_width: float = 1.0
	## CHAMFER = 깎은 길이 · DART = 촉 길이(깃 홈은 그 절반 남짓) · TICKET = 홈 반지름 · ROUND = 모서리 반지름(px).
	@export var cut: float = 10.0
	## 아래 체크무늬 띠 색(투명 = 없음), 칸 크기와 줄 수.
	@export var checker := Color.TRANSPARENT
	@export var checker_size: float = 6.0
	@export var checker_rows: int = 2
	## 왼쪽 사선 경고 띠 색(투명 = 없음).
	@export var hazard := Color.TRANSPARENT
	## 안쪽으로 frame_inset 만큼 들어온 한 줄 테두리(카드 이중 테두리, 투명 = 없음).
	@export var frame := Color.TRANSPARENT
	@export var frame_inset: float = 5.0
	## 부드럽게 퍼지는 그림자(차분한 톤 규칙: 단단한 그림자 대신 옅게 번진다).
	@export var shadow := Color(0, 0, 0, 0.32)
	@export var shadow_offset := Vector2(0, 4)
	@export var shadow_size: float = 8.0
	## 위로 뜨는 정도(px) — 마우스를 올린 버튼이 살짝 들린다.
	@export var lift: float = 0.0

	func _init(form: int = Shape.CHAMFER, color := Color.WHITE, line := Color.TRANSPARENT, size_px: float = 10.0) -> void:
		shape = form
		fill = color
		edge = line
		cut = size_px

	## 같은 모양에서 색·들림만 바꾼 사본(hover·pressed 상태용).
	func tinted(color: Color, line: Color = edge, up: float = lift) -> ShapeBox:
		var copy := duplicate() as ShapeBox
		copy.fill = color
		copy.edge = line
		copy.lift = up
		return copy

	## 네 쪽 글자 여백을 한 번에 정한다.
	func margins(left: float, top: float, right: float, bottom: float) -> ShapeBox:
		content_margin_left = left
		content_margin_top = top
		content_margin_right = right
		content_margin_bottom = bottom
		return self

	func _draw(item: RID, rect: Rect2) -> void:
		rect.position.y -= lift
		var outline: PackedVector2Array = outline_of(shape, rect, cut)
		# 그림자: 바깥으로 조금씩 키운 같은 모양을 옅게 여러 번 겹친다(가운데가 진하고 가장자리로 퍼진다).
		if shadow.a > 0.0 and shadow_size > 0.0:
			var layers := 4
			for index in range(layers):
				var grown := Geometry2D.offset_polygon(outline, shadow_size * float(index + 1) / layers)
				if grown.is_empty():
					continue
				var moved := PackedVector2Array()
				for point in grown[0]:
					moved.append(point + shadow_offset + Vector2(0, lift * 0.6))
				RenderingServer.canvas_item_add_polygon(item, moved, PackedColorArray([Color(shadow, shadow.a / layers)]))
		RenderingServer.canvas_item_add_polygon(item, outline, PackedColorArray([fill]))
		if hazard.a > 0.0:
			_draw_hazard(item, rect, outline)
		if checker.a > 0.0:
			_draw_checker(item, rect)
		if frame.a > 0.0:
			var inner := Geometry2D.offset_polygon(outline, -frame_inset)
			if not inner.is_empty():
				_line(item, inner[0], frame, 1.0)
		# 테두리(없으면 바탕색 선으로 가장자리만 부드럽게 — 다각형 채우기 자체는 계단이 진다).
		_line(item, outline, edge if edge.a > 0.0 else fill, edge_width if edge.a > 0.0 else 1.0)

	func _line(item: RID, points: PackedVector2Array, color: Color, width: float) -> void:
		var closed := points.duplicate()
		closed.append(points[0])
		RenderingServer.canvas_item_add_polyline(item, closed, PackedColorArray([color]), width, true)

	## 아래 체크무늬 띠: 모양의 깎인 곳·촉을 피해 안쪽에만 두 줄(또는 한 줄)로 깐다.
	func _draw_checker(item: RID, rect: Rect2) -> void:
		var left := rect.position.x + cut + 3.0
		var right := rect.end.x - cut - 3.0
		if shape == Shape.ROUND:
			left = rect.position.x + cut * 0.6 + 4.0
			right = rect.end.x - cut * 0.6 - 4.0
		elif shape == Shape.DART:
			left = rect.position.x + cut * 0.5 + 6.0
			right = rect.end.x - cut - 4.0
		elif shape == Shape.TICKET:
			left = rect.position.x + 14.0
			right = rect.end.x - 14.0
		var bottom := rect.end.y - 5.0
		var count := int((right - left) / checker_size)
		if count <= 0:
			return
		left += ((right - left) - count * checker_size) * 0.5
		for row in range(checker_rows):
			var y := bottom - (row + 1) * checker_size
			for column in range(count):
				if (row + column) % 2 == 0:
					RenderingServer.canvas_item_add_rect(item, Rect2(left + column * checker_size, y, checker_size, checker_size), checker)

	## 왼쪽 사선 경고 띠: 모양 안쪽(왼쪽 띠 영역)에 사선 막대를 번갈아 깐다.
	func _draw_hazard(item: RID, rect: Rect2, outline: PackedVector2Array) -> void:
		var band_width: float = minf(30.0, rect.size.x * 0.2)
		var band := PackedVector2Array([rect.position, Vector2(rect.position.x + band_width, rect.position.y),
			Vector2(rect.position.x + band_width, rect.end.y), Vector2(rect.position.x, rect.end.y)])
		var regions := Geometry2D.intersect_polygons(outline, band)
		var step := 12.0
		var x := rect.position.x - rect.size.y
		while x < rect.position.x + band_width:
			var stripe := PackedVector2Array([Vector2(x, rect.end.y), Vector2(x + step * 0.5, rect.end.y),
				Vector2(x + step * 0.5 + rect.size.y, rect.position.y), Vector2(x + rect.size.y, rect.position.y)])
			for region in regions:
				for piece in Geometry2D.intersect_polygons(region, stripe):
					RenderingServer.canvas_item_add_polygon(item, piece, PackedColorArray([hazard]))
			x += step
		# 띠와 글자 사이 가는 세로 선.
		RenderingServer.canvas_item_add_line(item, Vector2(rect.position.x + band_width + 2, rect.position.y + 6),
			Vector2(rect.position.x + band_width + 2, rect.end.y - 6), Color(hazard, minf(1.0, hazard.a * 1.4)), 1.0, true)

	## 모양 → 바깥 테두리 점들(시계 방향).
	static func outline_of(form: int, rect: Rect2, size_px: float) -> PackedVector2Array:
		var l := rect.position.x
		var t := rect.position.y
		var r := rect.end.x
		var b := rect.end.y
		var points := PackedVector2Array()
		match form:
			Shape.CHAMFER:
				var c := minf(size_px, minf(rect.size.x, rect.size.y) * 0.35)
				points = PackedVector2Array([Vector2(l + c, t), Vector2(r - c, t), Vector2(r, t + c), Vector2(r, b - c),
					Vector2(r - c, b), Vector2(l + c, b), Vector2(l, b - c), Vector2(l, t + c)])
			Shape.DART:
				# 촉(오른쪽 끝)은 높이의 절반까지 뾰족, 깃 홈(왼쪽)은 촉보다 얕다.
				var tip := minf(size_px, rect.size.y * 0.6)
				var notch := tip * 0.45
				var middle := (t + b) * 0.5
				points = PackedVector2Array([Vector2(l, t), Vector2(r - tip, t), Vector2(r, middle), Vector2(r - tip, b),
					Vector2(l, b), Vector2(l + notch, middle)])
			Shape.TICKET:
				# 네 모서리는 조금 둥글게, 양옆 가운데는 반원으로 파낸다(카드·입장권).
				var corner := 10.0
				var notch_radius := minf(size_px, rect.size.y * 0.22)
				var middle := (t + b) * 0.5
				points.append_array(arc(Vector2(l + corner, t + corner), corner, PI, PI * 1.5))
				points.append_array(arc(Vector2(r - corner, t + corner), corner, PI * 1.5, TAU))
				points.append_array(arc(Vector2(r, middle), notch_radius, PI * 1.5, PI * 0.5, 8))
				points.append_array(arc(Vector2(r - corner, b - corner), corner, 0.0, PI * 0.5))
				points.append_array(arc(Vector2(l + corner, b - corner), corner, PI * 0.5, PI))
				points.append_array(arc(Vector2(l, middle), notch_radius, PI * 0.5, -PI * 0.5, 8))
			_:
				var radius := minf(size_px, minf(rect.size.x, rect.size.y) * 0.5)
				points.append_array(arc(Vector2(l + radius, t + radius), radius, PI, PI * 1.5))
				points.append_array(arc(Vector2(r - radius, t + radius), radius, PI * 1.5, TAU))
				points.append_array(arc(Vector2(r - radius, b - radius), radius, 0.0, PI * 0.5))
				points.append_array(arc(Vector2(l + radius, b - radius), radius, PI * 0.5, PI))
		return points

	## 원호 위의 점들(from → to, 각도는 라디안 · 화면 좌표라 y 가 아래).
	static func arc(center: Vector2, radius: float, from: float, to: float, steps: int = 5) -> PackedVector2Array:
		var points := PackedVector2Array()
		for index in range(steps + 1):
			var angle := lerpf(from, to, float(index) / steps)
			points.append(center + Vector2(cos(angle), sin(angle)) * radius)
		return points


## 팔각 배지(카드 그림 왼쪽 위 분류 배지와 같은 모양). 안에 아이콘을 자식으로 넣는다.
class Octagon extends Control:
	var fill := Color("17604b")
	var line := Color(1, 1, 1, 0.55)

	func _init(color: Color = Color("17604b"), diameter: float = 60.0) -> void:
		fill = color
		custom_minimum_size = Vector2(diameter, diameter)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		var points := ShapeBox.outline_of(ShapeBox.Shape.CHAMFER, rect, minf(size.x, size.y) * 0.29)
		draw_colored_polygon(points, fill)
		var inner := Geometry2D.offset_polygon(points, -4.0)
		if not inner.is_empty():
			var ring: PackedVector2Array = inner[0].duplicate()
			ring.append(inner[0][0])
			draw_polyline(ring, line, 1.5, true)
		var outer := points.duplicate()
		outer.append(points[0])
		draw_polyline(outer, fill.darkened(0.35), 1.0, true)


## 다트판 겹링 띠(빨강·초록이 번갈아 · 가운데 불스아이). 페이지 제목 아래 밑줄로 쓴다.
class RingStripe extends Control:
	var segments: int = 20

	func _init(width: float = 380.0) -> void:
		custom_minimum_size = Vector2(width, 16)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var red := Color("9a2f24")
		var green := Color("17604b")
		var middle := size.x * 0.5
		var band_top := size.y * 0.5 - 3.0
		var each := (size.x - 40.0) / segments
		for index in range(segments):
			var x := index * each + (40.0 if index * 2 >= segments else 0.0)
			# 가운데에서 멀어질수록 옅어진다(띠가 양 끝에서 사라지듯).
			var fade := 1.0 - absf((x + each * 0.5) - middle) / middle
			var color := red if index % 2 == 0 else green
			draw_rect(Rect2(x + 1.0, band_top, each - 2.0, 6.0), Color(color, 0.3 + 0.7 * fade))
		# 불스아이: 초록 고리 + 크림 선 + 빨간 점.
		var center := Vector2(middle, size.y * 0.5)
		draw_circle(center, 7.5, green)
		draw_circle(center, 6.0, Color("efe8d8"), false, 1.0, true)
		draw_circle(center, 3.2, red)
