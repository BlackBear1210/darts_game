extends RefCounted
## 메뉴 모양 = 스티커: 크림 글자 + 굵은 고동색 테두리 + 아래로 떨어진 그림자. 고른 것은 토마토색 스티커, 올리면 겨자색으로 통통 튄다.
## 첫 화면·방 만들기·설정 창의 부품(ui/sign_parts.gd)이 색 · 글꼴 · 판 모양을 여기 한 곳에서 받는다. 글꼴 = 주아(카드 앞면 · 경기 HUD 와 같다).
## [2026-12-29 사용자 "스타일은 지금 있는 것을 유지하고 메뉴 모양 자체를 없앤다"] 12-17 부터 견주어 보던 칠판 · 나무판 · 간판과 설정 줄을 지웠다.

const Style = preload("res://ui/lounge_style.gd")

const PAPER := Color("fff3d6")
const INK := Color("2e1b10")
const TOMATO := Color("ef5b3c")
const MUSTARD := Color("ffc93c")
const PAPER_DIM := Color("e8d2a6")


## 낱말 · 줄 이름 글꼴.
static func word_font() -> Font:
	return Style.font("heading")


## 글자 색: "row" = 보통 · "muted" = 흐린 안내 · "accent" = 알림(연결 중 · 실패).
static func text_color(kind: String) -> Color:
	return {"muted": PAPER_DIM, "accent": MUSTARD}.get(kind, PAPER)


## 눌리지 않는 글자(줄 이름 · 안내) 모양을 입힌다.
static func style_label(item: Label, font_size: int, kind: String) -> void:
	item.add_theme_font_override("font", word_font())
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", text_color(kind))
	item.add_theme_color_override("font_outline_color", INK)
	item.add_theme_constant_override("outline_size", maxi(4, int(font_size * 0.26)))
	item.add_theme_color_override("font_shadow_color", Color(INK, 0.85))
	item.add_theme_constant_override("shadow_offset_x", 1)
	item.add_theme_constant_override("shadow_offset_y", maxi(2, int(font_size * 0.1)))
	item.add_theme_constant_override("shadow_outline_size", maxi(4, int(font_size * 0.26)))


## 낱말 판 안쪽 여백(글자와 판 테두리 사이).
static func word_pad() -> Vector2:
	return Vector2(16, 8)


## 같은 글자는 늘 같은 기울기(스티커를 손으로 붙인 느낌). -1 ~ 1.
static func wobble_of(text: String) -> float:
	return float(posmod(hash(text), 7) - 3) / 3.0


## 올렸을 때 통통 튀는 변형: 크기 조금 키우기 + 처음 0.5초 좌우로 흔들림.
## pop = 마우스를 올린 뒤 흐른 초(-1 = 안 올림). 끝나면 end_pop.
static func begin_pop(canvas: CanvasItem, size: Vector2, light: float, pop: float, tilt: float = 0.0) -> void:
	var center := size * 0.5
	var scale := 1.0 + 0.06 * light
	var angle := tilt
	if pop >= 0.0:
		angle += sin(pop * 32.0) * exp(-pop * 7.0) * 0.07
	canvas.draw_set_transform_matrix(Transform2D(angle, Vector2(scale, scale), 0.0, center) * Transform2D(0.0, -center))


static func end_pop(canvas: CanvasItem) -> void:
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


## 낱말 판(버튼 뒤). 고른 것만 토마토 스티커.
static func draw_plate(canvas: CanvasItem, rect: Rect2, light: float, selected: bool) -> void:
	if not selected:
		return
	var radius := int(clampf(rect.size.y * 0.32, 6.0, 18.0))
	_box(canvas, Rect2(rect.position + Vector2(2, 5), rect.size), Color(INK, 0.9), Color(0, 0, 0, 0), 0, radius)
	_box(canvas, rect, TOMATO.lightened(0.08 * light), INK, 3, radius)


## 낱말 글자. at = 첫 글자 밑줄(baseline) 왼쪽. passive = 제목(누르는 글자가 아님).
static func draw_word(canvas: CanvasItem, font: Font, at: Vector2, text: String, font_size: int, light: float, selected: bool, disabled: bool, passive: bool = false) -> void:
	var outline := maxi(4, int(font_size * 0.2))
	var fill := PAPER if selected or passive else PAPER.lerp(MUSTARD, light)
	if disabled:
		fill = Color(PAPER_DIM, 0.6)
	if passive:
		# 제목 아래 토마토색 형광펜 한 줄.
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var y := at.y + font_size * 0.12
		var thick := font_size * 0.2
		canvas.draw_line(at + Vector2(-4, font_size * 0.16), Vector2(at.x + width + 6, y), TOMATO, thick, true)
		canvas.draw_circle(at + Vector2(-4, font_size * 0.16), thick * 0.5, TOMATO, true, -1, true)
		canvas.draw_circle(Vector2(at.x + width + 6, y), thick * 0.5, TOMATO, true, -1, true)
	var drop := Vector2(font_size * 0.03, font_size * 0.09)
	canvas.draw_string_outline(font, at + drop, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, Color(INK, 0.9))
	canvas.draw_string(font, at + drop, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(INK, 0.9))
	canvas.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, INK)
	canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, fill)


## 칸 막대 바탕판.
static func track_box() -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	plate.bg_color = INK
	plate.border_color = INK
	plate.set_corner_radius_all(16)
	plate.shadow_color = Color(0, 0, 0, 0.35)
	plate.shadow_size = 2
	plate.shadow_offset = Vector2(0, 4)
	plate.set_content_margin_all(8)
	plate.content_margin_left = 10
	plate.content_margin_right = 10
	return plate


## 칸 막대 칸 하나. lit = 지금 값까지 · preview = 다트가 겨눈 칸까지 미리 · aimed = 겨눈 바로 그 칸.
static func draw_cell(canvas: CanvasItem, rect: Rect2, lit: bool, preview: bool, aimed: bool) -> void:
	var face := TOMATO if lit else (Color(PAPER, 0.5) if preview else Color(PAPER, 0.16))
	_box(canvas, rect, face, Color(0, 0, 0, 0), 0, int(minf(rect.size.x, rect.size.y) * 0.4))
	if aimed:
		_box(canvas, rect.grow(3.0), Color(0, 0, 0, 0), MUSTARD, 2, 6)


## 숫자 창(칸 막대 오른쪽 · 인원 같은 숫자 칸 · 토큰 수). on = 고른 칸 · ghost = 겨눈 값 미리보기(흐리게) · ring = 테두리 강조.
static func draw_number(canvas: CanvasItem, rect: Rect2, text: String, on: bool, ghost: bool, ring: bool) -> void:
	var font := word_font()
	var font_size := int(rect.size.y * 0.6)
	var face := TOMATO if on else PAPER
	var ink := PAPER if on else INK
	_box(canvas, Rect2(rect.position + Vector2(1, 4), rect.size), Color(INK, 0.85), Color(0, 0, 0, 0), 0, 12)
	_box(canvas, rect, face, MUSTARD if ring and not on else INK, 4 if ring and not on else 3, 12)
	if text.is_empty():
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at := Vector2(rect.get_center().x - width * 0.5, rect.position.y + (rect.size.y - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size))
	canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(ink, 0.45 if ghost else 1.0))


## 줄 이름 옆 "?" 동그라미.
static func draw_help(canvas: CanvasItem, center: Vector2, radius: float, lit: bool) -> void:
	var font := word_font()
	var font_size := int(radius * 1.5)
	canvas.draw_circle(center + Vector2(0, 2), radius + 1.5, INK, true, -1, true)
	canvas.draw_circle(center, radius + 1.5, INK, true, -1, true)
	canvas.draw_circle(center, radius - 0.5, TOMATO if lit else MUSTARD, true, -1, true)
	var ink := PAPER if lit else INK
	var text_size := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	canvas.draw_string(font, center + Vector2(-text_size.x * 0.5, font.get_ascent(font_size) * 0.42), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


## "?" 설명 창 바탕과 글자 색(제목 · 본문).
static func tip_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER
	box.border_color = INK
	box.set_border_width_all(3)
	box.set_corner_radius_all(12)
	box.shadow_color = Color(INK, 0.85)
	box.shadow_size = 1
	box.shadow_offset = Vector2(2, 6)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 12
	box.content_margin_bottom = 14
	return box


static func tip_colors() -> Array[Color]:
	return [TOMATO, INK]


## 글자 입력 칸 모양.
static func style_field(edit: LineEdit) -> void:
	var colors := {"bg": PAPER, "edge": INK, "focus": TOMATO, "text": INK, "hint": Color(INK, 0.45), "radius": 12, "width": 3}
	edit.add_theme_font_override("font", word_font())
	edit.add_theme_color_override("font_color", colors.text)
	edit.add_theme_color_override("font_placeholder_color", colors.hint)
	edit.add_theme_color_override("caret_color", colors.focus)
	edit.add_theme_color_override("selection_color", Color(colors.focus, 0.35))
	for state in ["normal", "focus", "read_only"]:
		var box := StyleBoxFlat.new()
		box.bg_color = colors.bg
		box.border_color = colors.focus if state == "focus" else colors.edge
		box.set_border_width_all(int(colors.width) + (1 if state == "focus" else 0))
		box.set_corner_radius_all(int(colors.radius))
		box.content_margin_left = 14
		box.content_margin_right = 14
		box.shadow_color = Color(INK, 0.85)
		box.shadow_size = 1
		box.shadow_offset = Vector2(1, 5)
		edit.add_theme_stylebox_override(state, box)


## 뒤 화면 흐림에 더하는 빛깔(따뜻한 갈색).
static func backdrop_tint() -> Color:
	return Color(0.05, 0.03, 0.018)


static func _box(canvas: CanvasItem, rect: Rect2, fill: Color, edge: Color, border: int, radius: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.draw_center = fill.a > 0.0
	box.border_color = edge
	box.set_border_width_all(border)
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	canvas.draw_style_box(box, rect)
