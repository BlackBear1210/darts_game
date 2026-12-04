extends Node2D
## 벽 영사막. 숫자는 7세그먼트, 한글 이름은 메뉴와 같은 글꼴로 그린다.
## 2026-11-28: 머신 윗머리 면(이름 + 점수 + "이번 차례" 황동 팝업)은 LED 전광판(led_marquee.gd)으로 옮겼다.
## 7세그먼트 숫자는 머신 아래 남은 다트 창(dart_counter.gd)도 같이 쓴다(draw_digits).
## 2026-11-29: 초록 유리 + 연두 숫자(예전 영사막)를 머신 새 화면과 같은 톤으로 바꿨다(사용자 "점수판도 업데이트된 걸로").
##   차콜 유리 · 호박색 7세그먼트(남은 다트 창과 같은 색) · 제목 옆 작은 과녁 · 제목 아래 카드 체크무늬 띠 ·
##   자리 색 팔각 칩(카드 분류 배지 모양) · "차례"=세이지 / "벌칙"=버건디 꼬리표. 로비에서는 연습 점수판으로도 쓴다.
## 2026-11-29 저녁: 글꼴 = 주아(제목·이름은 조금 더 굵은 heading) · 기계 모니터 케이스(score_wall.gd)에 맞춰 옅은 주사선을 얹는다.
## 2026-12-04 사용자 요청 ④ "점수판을 키우고, 누구 차례인지 전광판처럼 반짝이는 효과로 이름 주변을 직사각형으로 전부 감싸는 테두리":
##   지금 차례인 줄을 LED 전구 테두리(_marquee)로 감싼다 — 전구가 한 칸씩 돌다가(쫓기, CHASE_SECONDS) 두 번 번쩍(BLINK_SECONDS).
##   차례가 있는 동안만 MARQUEE_FPS 로 다시 그린다(없으면 예전처럼 바뀔 때만 한 번). 줄 글자(이름 40 · 숫자 62)도 키웠다.
##   벽 모니터가 커지며(game/table/score_wall.gd SCALE) 그림도 resolution 배로 촘촘하게 그린다(그리는 좌표는 432×624 그대로).
## [2026-12-04 오후 렉] "카드 받고 다트 던지는 차례에만 렉" 의 원인이 이 테두리였다. 판 전체를 초당 14번 다시 그리며
##   전구를 draw_circle(부드러운 가장자리) 118개로 그렸는데, 게임 안에서는 원 하나가 0.3~0.5ms → 한 번에 60ms 이상 →
##   다트 단계 내내 화면이 초당 7장(라운지·카드 단계는 60장). 지금은 ① 전구만 자식 층(_Bulbs)에 따로 그려 그 층만 다시 그리고
##   ② 전구는 미리 만든 동그라미 그림(_disk_texture)을 찍는다(draw_texture_rect, 한 번에 1ms 안쪽). 모양·색·움직임은 같다.
##   매 프레임 다시 그리는 곳에 draw_circle 을 여러 개 쓰지 말 것 → docs/개발_주의사항_렉과_핑.md.
const Style = preload("res://ui/lounge_style.gd")
const Shapes = preload("res://ui/darty_shapes.gd")
const GLASS := Color("15181f")
const GLASS_TOP := Color("1d212b")
const LIT := Color("ffb347")
const OFF := Color("2a1c10")
const IVORY := Color("efe8d8")
const BRASS := Color("cfa55b")
const LINE := Color("8a6d45")
const DIGITS := [0x3f, 0x06, 0x5b, 0x4f, 0x66, 0x6d, 0x7d, 0x07, 0x7f, 0x6f]
static var _bar := PackedVector2Array([Vector2(-0.19, 0), Vector2(-0.14, -0.045), Vector2(0.14, -0.045),
	Vector2(0.19, 0), Vector2(0.14, 0.045), Vector2(-0.14, 0.045)])
const CENTERS := [Vector2(0.25,0.06), Vector2(0.47,0.28), Vector2(0.47,0.72), Vector2(0.25,0.94),
	Vector2(0.03,0.72), Vector2(0.03,0.28), Vector2(0.25,0.50)]
## 그리는 좌표 크기(px). 실제 그림 크기 = 이것 × resolution.
const CANVAS := Vector2(432, 624)
## 차례 테두리: 전구 간격(px) · 전구 반지름 · 다시 그리는 빠르기(초당) · 쫓기 시간 · 번쩍 시간(초).
const BULB_STEP := 15.0
const BULB_RADIUS := 4.6
const MARQUEE_FPS := 14.0
const CHASE_SECONDS := 1.8
const BLINK_SECONDS := 0.6
const BULB_ON := Color("fff1b8")
const BULB_GLOW := Color("ffb347")
var rows: Array[Dictionary] = []
var _surface: SubViewport
var _clock := 0.0
var _tick := 0.0
## 차례 테두리(전구) 층 — 이 노드의 자식이라 판 위에 같은 좌표로 그려진다.
var _bulbs: _Bulbs
## 전구 한 알 그림(흰 동그라미, 가장자리 1px 부드럽게). 색은 그릴 때 곱한다. 모든 점수 화면이 같이 쓴다.
static var _disk: ImageTexture


## 전구 층: 판(글자·숫자·칩)은 그대로 두고 이것만 MARQUEE_FPS 로 다시 그린다.
class _Bulbs extends Node2D:
	var display: Node2D

	func _draw() -> void:
		display._marquee(self)


func mount(parent: Node3D, at: Vector3, dimensions: Vector2, resolution: float = 1.0) -> void:
	_surface = SubViewport.new()
	_surface.name = "DisplayTexture"
	_surface.size = Vector2i(CANVAS * resolution)
	scale = Vector2.ONE * resolution
	# 글자가 커진 그림에서도 매끈하게(작은 그림을 늘려 쓰면 번진다).
	_surface.msaa_2d = Viewport.MSAA_2X
	_surface.disable_3d = true
	_surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(_surface)
	_surface.add_child(self)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = _surface.get_texture()
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = dimensions
	screen.name = "DisplayGlass"
	screen.mesh = quad
	screen.material_override = material
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.position = at
	parent.add_child(screen)


func present(next: Array[Dictionary]) -> void:
	if rows == next:
		return
	rows = next
	_redraw()
	set_process(_active_index() >= 0)


func _ready() -> void:
	set_process(false)
	_bulbs = _Bulbs.new()
	_bulbs.name = "MarqueeBulbs"
	_bulbs.display = self
	# 작게 줄여 찍는 그림이라 밉맵으로 가장자리를 매끈하게.
	_bulbs.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_bulbs)


## 차례 테두리가 있는 동안만 조금씩(MARQUEE_FPS) 다시 그린다 — 전구 층만(판 전체는 rows 가 바뀔 때만).
func _process(delta: float) -> void:
	_clock += delta
	_tick += delta
	if _tick >= 1.0 / MARQUEE_FPS:
		_tick = 0.0
		if _bulbs != null:
			_bulbs.queue_redraw()
		_update_surface()


func _redraw() -> void:
	queue_redraw()
	if _bulbs != null:
		_bulbs.queue_redraw()
	_update_surface()


func _update_surface() -> void:
	if _surface != null:
		_surface.render_target_update_mode = SubViewport.UPDATE_ONCE


func _active_index() -> int:
	for i in rows.size():
		if str(rows[i].get("tag", "")) == "차례":
			return i
	return -1


static func score_text(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else String.num(value, 1)


func _draw() -> void:
	if not _surface: return
	_draw_board()
	_scanlines()


## 모니터 주사선: 3px 마다 아주 옅은 어두운 가로줄(가까이서만 보이는 정도).
func _scanlines() -> void:
	var size := CANVAS
	var y := 0.0
	while y < size.y:
		draw_rect(Rect2(0, y, size.x, 1), Color(0, 0, 0, 0.11))
		y += 3.0


func _draw_board() -> void:
	var width := CANVAS.x
	draw_rect(Rect2(Vector2.ZERO, CANVAS), GLASS)
	draw_rect(Rect2(0, 0, width, 76), GLASS_TOP)
	# 제목: 작은 과녁(초록 고리 · 빨간 점) + "경기 점수" + 오른쪽 호박색 SCORE.
	_bull(Vector2(34, 40), 15.0)
	_text("경기 점수", Vector2(60, 55), 42, IVORY, -1, "heading")
	_text("SCORE", Vector2(300, 52), 26, LIT)
	# 제목 아래 카드 체크무늬 띠(우리 카드 그림 맨 아래 띠와 같은 무늬).
	_checker(Rect2(16, 78, width - 32, 12), 6.0, Color(Shapes.SUIT_RED, 0.9))
	if rows.is_empty():
		_text("경기 대기", Vector2(24, 170), 40, IVORY)
		_text("과녁을 맞혀 보세요", Vector2(24, 220), 26, Color(IVORY, 0.55))
		return
	var step := minf(169.0, 518.0 / rows.size())
	var active := _active_index()
	for i in rows.size():
		var row := rows[i]
		var top := 98.0 + i * step
		var color: Color = row.color
		# 차례 줄: 바탕을 아주 옅게 밝히고, 아래에서 LED 전구 테두리로 줄 전체(칩 · 이름 · 점수)를 감싼다.
		if i == active:
			draw_rect(Rect2(8, top + 4, width - 16, step - 8), Color(LIT, 0.08))
		# 자리 색 팔각 칩(카드 분류 배지 모양).
		var chip := Shapes.ShapeBox.outline_of(Shapes.ShapeBox.Shape.CHAMFER, Rect2(18, top + 17, 28, 28), 8.0)
		draw_colored_polygon(chip, color)
		_text(row.label, Vector2(56, top + 45), 40, BULB_ON if i == active else IVORY, 228, "heading")
		var tag: String = row.tag
		if tag == "차례" or tag == "벌칙":
			# 꼬리표 알약: 차례 = 세이지, 벌칙 = 버건디(머신 위험 버튼과 같은 색).
			var pill := Color(Style.SAGE) if tag == "차례" else Color(Style.BURGUNDY)
			var pill_rect := Rect2(54, top + 60, 92, 38)
			draw_colored_polygon(Shapes.ShapeBox.outline_of(Shapes.ShapeBox.Shape.CHAMFER, pill_rect, 9.0), pill)
			_text(("▶ " if tag == "차례" else "☠ ") + tag, Vector2(64, top + 88), 25, IVORY)
		elif not tag.is_empty():
			_text(tag, Vector2(56, top + 92), 26, BRASS, 220)
		_number(row.score, Vector2(410, top + 30), 62, 120)
		if i != active and i != active - 1:
			draw_rect(Rect2(16, top + step - 3, width - 32, 1), Color(LINE, 0.5))
	# 차례 줄의 LED 전구 테두리는 자식 층(_Bulbs → _marquee)이 이 위에 그린다.


## 지금 차례인 줄을 감싸는 직사각형(차례가 없으면 크기 0).
func _marquee_area() -> Rect2:
	var active := _active_index()
	if active < 0:
		return Rect2()
	var step := minf(169.0, 518.0 / rows.size())
	return Rect2(8, 98.0 + active * step + 4, CANVAS.x - 16, step - 8)


## 전광판 테두리: 직사각형 둘레에 LED 전구를 BULB_STEP 간격으로 박고 불을 돌린다(canvas = 전구 층).
##   쫓기(CHASE_SECONDS) — 세 개 중 하나씩 켜진 무늬가 시계 방향으로 한 칸씩 흐른다(극장 간판 전구처럼).
##   번쩍(BLINK_SECONDS) — 전부 켜졌다 꺼졌다 두 번.
##   전구 한 알 = 켜짐: 넓은 빛(2.4배·옅게) + 중간 빛(1.5배) + 알맹이 / 꺼짐: 흐린 알맹이. 모두 _disk_texture 한 장에 색을 곱해 찍는다.
func _marquee(canvas: CanvasItem) -> void:
	var area := _marquee_area()
	if area.size.x <= 0.0:
		return
	var disk := _disk_texture()
	var perimeter := 2.0 * (area.size.x + area.size.y)
	var count := int(perimeter / BULB_STEP)
	var spacing := perimeter / count
	var cycle := fmod(_clock, CHASE_SECONDS + BLINK_SECONDS)
	var blinking := cycle >= CHASE_SECONDS
	var blink_on := int((cycle - CHASE_SECONDS) / (BLINK_SECONDS / 4.0)) % 2 == 0
	var chase := int(_clock * MARQUEE_FPS)
	# 전구 사이를 잇는 어두운 테(전광판 틀).
	canvas.draw_rect(area, Color(OFF, 0.9), false, 3.0)
	for i in count:
		var at := _on_rect(area, i * spacing)
		var lit := blink_on if blinking else (i + chase) % 3 == 0
		if lit:
			_dot(canvas, disk, at, BULB_RADIUS * 2.4, Color(BULB_GLOW, 0.22))
			_dot(canvas, disk, at, BULB_RADIUS * 1.5, Color(BULB_GLOW, 0.45))
			_dot(canvas, disk, at, BULB_RADIUS, BULB_ON)
		else:
			_dot(canvas, disk, at, BULB_RADIUS, Color(LIT, 0.22))


static func _dot(canvas: CanvasItem, disk: Texture2D, at: Vector2, radius: float, color: Color) -> void:
	canvas.draw_texture_rect(disk, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


## 흰 동그라미 그림 한 장(64px · 가장자리 1px 부드럽게 · 밉맵). 처음 한 번만 만든다.
static func _disk_texture() -> ImageTexture:
	if _disk != null:
		return _disk
	var side := 64
	var image := Image.create(side, side, false, Image.FORMAT_RGBA8)
	var center := Vector2.ONE * side * 0.5
	for y in side:
		for x in side:
			var distance := (Vector2(x, y) + Vector2.ONE * 0.5).distance_to(center)
			image.set_pixel(x, y, Color(1, 1, 1, clampf(side * 0.5 - distance, 0.0, 1.0)))
	image.generate_mipmaps()
	_disk = ImageTexture.create_from_image(image)
	return _disk


## 직사각형 둘레(왼쪽 위에서 시계 방향)를 거리 d 만큼 간 점.
static func _on_rect(area: Rect2, d: float) -> Vector2:
	var w := area.size.x
	var h := area.size.y
	d = fmod(d, 2.0 * (w + h))
	if d < w: return area.position + Vector2(d, 0)
	d -= w
	if d < h: return area.position + Vector2(w, d)
	d -= h
	if d < w: return area.position + Vector2(w - d, h)
	d -= w
	return area.position + Vector2(0, h - d)


## 작은 과녁 그림(제목 옆).
func _bull(center: Vector2, radius: float) -> void:
	draw_circle(center, radius, Shapes.SUIT_GREEN)
	draw_circle(center, radius * 0.72, IVORY)
	draw_circle(center, radius * 0.5, Shapes.SUIT_RED)
	draw_circle(center, radius * 0.2, IVORY)


## 두 줄 체크무늬 띠.
func _checker(area: Rect2, cell: float, color: Color) -> void:
	var count := int(area.size.x / cell)
	for row in range(2):
		for column in range(count):
			if (row + column) % 2 == 0:
				draw_rect(Rect2(area.position.x + column * cell, area.position.y + row * cell, cell, cell), color)


func _text(value: String, baseline: Vector2, pixels: int, tint: Color, limit: float = -1, kind: String = "body") -> void:
	draw_string(Style.font(kind), baseline, value, HORIZONTAL_ALIGNMENT_LEFT, limit, pixels, tint)


func _number(value: String, right: Vector2, height: float, max_width: float) -> void:
	draw_digits(self, value, right, height, max_width, LIT, OFF)


## 7세그먼트 숫자를 canvas 에 그린다. right = 오른쪽 위 모서리. 소수점은 좁은 한 칸, 음수 부호는 가운데 가로 막대 하나를 쓴다.
## 숫자가 아닌 글자(예: "–")는 가운데 막대 하나로 그린다.
static func draw_digits(canvas: CanvasItem, value: String, right: Vector2, height: float, max_width: float,
		lit: Color, off: Color) -> void:
	var units := 0.0
	for ch in value: units += 0.21 if ch == "." else 0.67
	var scale_px := minf(height, max_width / maxf(units, 0.21))
	var pos := right + Vector2(-units * scale_px, (height - scale_px) * 0.5)
	for ch in value:
		if ch == ".":
			canvas.draw_circle(pos + Vector2(0.07, 0.93) * scale_px, 0.063 * scale_px, lit, true, -1, true)
			pos.x += 0.21 * scale_px
			continue
		var mask: int = DIGITS[int(ch)] if ch.is_valid_int() else 0x40
		for i in 7:
			var angle := PI / 2 if i in [1,2,4,5] else 0.0
			canvas.draw_set_transform(pos + CENTERS[i] * scale_px, angle, Vector2.ONE * scale_px)
			canvas.draw_colored_polygon(_bar, lit if (mask & (1 << i)) != 0 else off)
		canvas.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		pos.x += 0.67 * scale_px
