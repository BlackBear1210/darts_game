extends Node2D
## 벽 영사막. 숫자는 7세그먼트, 한글 이름은 메뉴와 같은 글꼴로 그린다.
## 2026-11-28: 머신 윗머리 면(이름 + 점수 + "이번 차례" 황동 팝업)은 LED 전광판(led_marquee.gd)으로 옮겼다.
## 7세그먼트 숫자는 머신 아래 남은 다트 창(dart_counter.gd)도 같이 쓴다(draw_digits).
## 2026-11-29: 초록 유리 + 연두 숫자(예전 영사막)를 머신 새 화면과 같은 톤으로 바꿨다(사용자 "점수판도 업데이트된 걸로").
##   차콜 유리 · 호박색 7세그먼트(남은 다트 창과 같은 색) · 제목 옆 작은 과녁 · 제목 아래 카드 체크무늬 띠 ·
##   자리 색 팔각 칩(카드 분류 배지 모양) · "차례"=세이지 / "벌칙"=버건디 꼬리표. 로비에서는 연습 점수판으로도 쓴다.
## 2026-11-29 저녁: 글꼴 = 주아(제목·이름은 조금 더 굵은 heading) · 기계 모니터 케이스(score_wall.gd)에 맞춰 옅은 주사선을 얹는다.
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
var rows: Array[Dictionary] = []
var _surface: SubViewport


func mount(parent: Node3D, at: Vector3, dimensions: Vector2) -> void:
	_surface = SubViewport.new()
	_surface.name = "DisplayTexture"
	_surface.size = Vector2i(432, 624)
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
	queue_redraw()
	_surface.render_target_update_mode = SubViewport.UPDATE_ONCE


static func score_text(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else String.num(value, 1)


func _draw() -> void:
	if not _surface: return
	_draw_board()
	_scanlines()


## 모니터 주사선: 3px 마다 아주 옅은 어두운 가로줄(가까이서만 보이는 정도).
func _scanlines() -> void:
	var size := Vector2(_surface.size)
	var y := 0.0
	while y < size.y:
		draw_rect(Rect2(0, y, size.x, 1), Color(0, 0, 0, 0.11))
		y += 3.0


func _draw_board() -> void:
	var width := float(_surface.size.x)
	draw_rect(Rect2(Vector2.ZERO, Vector2(_surface.size)), GLASS)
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
	var step := minf(169.0, 520.0 / rows.size())
	for i in rows.size():
		var row := rows[i]
		var top := 96.0 + i * step
		var color: Color = row.color
		# 자리 색 팔각 칩(카드 분류 배지 모양).
		var chip := Shapes.ShapeBox.outline_of(Shapes.ShapeBox.Shape.CHAMFER, Rect2(16, top + 16, 26, 26), 8.0)
		draw_colored_polygon(chip, color)
		_text(row.label, Vector2(54, top + 41), 37, IVORY, 360, "heading")
		var tag: String = row.tag
		if tag == "차례" or tag == "벌칙":
			# 꼬리표 알약: 차례 = 세이지, 벌칙 = 버건디(머신 위험 버튼과 같은 색).
			var pill := Color(Style.SAGE) if tag == "차례" else Color(Style.BURGUNDY)
			var pill_rect := Rect2(52, top + 58, 92, 40)
			draw_colored_polygon(Shapes.ShapeBox.outline_of(Shapes.ShapeBox.Shape.CHAMFER, pill_rect, 9.0), pill)
			_text(("▶ " if tag == "차례" else "☠ ") + tag, Vector2(62, top + 88), 25, IVORY)
		elif not tag.is_empty():
			_text(tag, Vector2(54, top + 92), 26, BRASS, 220)
		_number(row.score, Vector2(410, top + 52), 60, 200)
		draw_rect(Rect2(16, top + step - 3, width - 32, 1), Color(LINE, 0.5))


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
