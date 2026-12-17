extends RefCounted
## 메뉴 모양 보기(2026-12-17 팀 의견: "로비·설정 UI 가 너무 미래적이다 — 다트 머신·펍·캐릭터는 캐주얼하고 웃긴데 UI 만 안 어울린다").
## 첫 화면·방 만들기·설정 창의 부품(ui/sign_parts.gd)이 색 · 글꼴 · 판 모양을 여기 한 곳에서 받는다.
##   STICKER 스티커(추천) : 크림 글자 + 굵은 고동색 테두리 + 아래로 떨어진 그림자. 고른 것은 토마토색 스티커, 올리면 겨자색으로 통통 튄다.
##                         글꼴 = 주아(카드 앞면 · 경기 HUD 와 같은 글꼴).
##   CHALK   칠판        : 분필 손글씨(나눔손글씨 펜). 고른 것은 노란 분필 동그라미, 올리면 밑줄. 과녁 옆 투척 안내 칠판과 같은 말투.
##   WOOD    나무판      : 지금 글꼴(간판 고딕) 그대로, 네온 · LED 대신 나무 명패와 놋쇠. 고른 것은 놋쇠 명패.
##   NEON    간판        : 12-11 섞은 안(불 들어오는 간판 + LED 숫자) — 비교용으로 남겨 둔다.
## 고르는 곳: 설정 창 화면 탭 "메뉴 모양"(Preferences.ui_look, 저장됨). 팀이 하나로 정하면 나머지 갈래와 그 설정 줄을 지운다.

const Style = preload("res://ui/lounge_style.gd")
const Preferences = preload("res://ui/player_preferences.gd")

enum { STICKER, CHALK, WOOD, NEON }
const NAMES: Array[String] = ["스티커", "칠판", "나무판", "간판"]

# ── 스티커 ──
const PAPER := Color("fff3d6")
const INK := Color("2e1b10")
const TOMATO := Color("ef5b3c")
const MUSTARD := Color("ffc93c")
const PAPER_DIM := Color("e8d2a6")
# ── 칠판 ──
const CHALK_WHITE := Color("f1efe4")
const CHALK_YELLOW := Color("f8d86a")
const CHALK_DIM := Color("b9c2b6")
const BOARD := Color("1f2b25")
# ── 나무판 ──
const PLANK := Color("6f4426")
const PLANK_HI := Color("8f5b31")
const PLANK_EDGE := Color("3b2212")
const BRASS := Color("d9a54a")
const WOOD_CREAM := Color("fbe9c8")
const WOOD_DIM := Color("cbb48e")


static func current() -> int:
	return clampi(Preferences.ui_look, STICKER, NEON)


static func neon() -> bool:
	return current() == NEON


## 낱말 · 줄 이름 글꼴.
static func word_font() -> Font:
	match current():
		STICKER: return Style.font("heading")
		CHALK: return Style.font("chalk")
	return Style.font("sign")


## 글자 색: "row" = 보통 · "muted" = 흐린 안내 · "accent" = 알림(연결 중 · 실패).
static func text_color(kind: String) -> Color:
	match current():
		STICKER: return {"muted": PAPER_DIM, "accent": MUSTARD}.get(kind, PAPER)
		CHALK: return {"muted": CHALK_DIM, "accent": CHALK_YELLOW}.get(kind, CHALK_WHITE)
	return {"muted": WOOD_DIM, "accent": BRASS}.get(kind, WOOD_CREAM)


## 눌리지 않는 글자(줄 이름 · 안내) 모양을 입힌다.
static func style_label(item: Label, font_size: int, kind: String) -> void:
	item.add_theme_font_override("font", word_font())
	item.add_theme_font_size_override("font_size", roundi(font_size * text_scale()))
	item.add_theme_color_override("font_color", text_color(kind))
	match current():
		STICKER:
			item.add_theme_color_override("font_outline_color", INK)
			item.add_theme_constant_override("outline_size", maxi(4, int(font_size * 0.26)))
			item.add_theme_color_override("font_shadow_color", Color(INK, 0.85))
			item.add_theme_constant_override("shadow_offset_x", 1)
			item.add_theme_constant_override("shadow_offset_y", maxi(2, int(font_size * 0.1)))
			item.add_theme_constant_override("shadow_outline_size", maxi(4, int(font_size * 0.26)))
		CHALK:
			item.add_theme_constant_override("outline_size", 0)
			item.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
			item.add_theme_constant_override("shadow_offset_x", 0)
			item.add_theme_constant_override("shadow_offset_y", 2)
		_:
			item.add_theme_color_override("font_outline_color", PLANK_EDGE)
			item.add_theme_constant_override("outline_size", 4 if font_size >= 22 else 2)
			item.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
			item.add_theme_constant_override("shadow_offset_x", 1)
			item.add_theme_constant_override("shadow_offset_y", 3)


## 글자 크기 배율: 분필 손글씨는 같은 크기에서 눈에 띄게 작아 보여 키운다.
static func text_scale() -> float:
	return 1.3 if current() == CHALK else 1.0


## 낱말 판 안쪽 여백(글자와 판 테두리 사이). 칠판은 판이 없어 동그라미 칠 자리만.
static func word_pad() -> Vector2:
	match current():
		STICKER: return Vector2(16, 8)
		CHALK: return Vector2(14, 8)
	return Vector2(18, 9)


## 같은 글자는 늘 같은 기울기(스티커를 손으로 붙인 느낌). -1 ~ 1.
static func wobble_of(text: String) -> float:
	return float(posmod(hash(text), 7) - 3) / 3.0


## 올렸을 때 통통 튀는 변형: 크기 조금 키우기 + 처음 0.5초 좌우로 흔들림(스티커) · 들어 올리기(나무판).
## pop = 마우스를 올린 뒤 흐른 초(-1 = 안 올림). 끝나면 end_pop.
static func begin_pop(canvas: CanvasItem, size: Vector2, light: float, pop: float, tilt: float = 0.0) -> void:
	var center := size * 0.5
	var scale := 1.0
	var angle := tilt
	var lift := 0.0
	match current():
		STICKER:
			scale = 1.0 + 0.06 * light
			if pop >= 0.0:
				angle += sin(pop * 32.0) * exp(-pop * 7.0) * 0.07
		WOOD:
			lift = -3.0 * light
	canvas.draw_set_transform_matrix(Transform2D(angle, Vector2(scale, scale), 0.0, center + Vector2(0, lift)) * Transform2D(0.0, -center))


static func end_pop(canvas: CanvasItem) -> void:
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


## 낱말 판(버튼 뒤). 스티커 = 고른 것만 토마토 스티커 · 나무판 = 늘 나무 명패(고르면 놋쇠) · 칠판 = 고르면 분필 동그라미.
static func draw_plate(canvas: CanvasItem, rect: Rect2, light: float, selected: bool, disabled: bool, seed_text: String = "") -> void:
	var radius := int(clampf(rect.size.y * 0.32, 6.0, 18.0))
	match current():
		STICKER:
			if not selected:
				return
			_box(canvas, Rect2(rect.position + Vector2(2, 5), rect.size), Color(INK, 0.9), Color(0, 0, 0, 0), 0, radius)
			_box(canvas, rect, TOMATO.lightened(0.08 * light), INK, 3, radius)
		CHALK:
			if selected:
				chalk_ring(canvas, rect.grow(4.0), CHALK_YELLOW, seed_text)
			elif light > 0.02:
				chalk_line(canvas, Vector2(rect.position.x + 8, rect.end.y - 4), Vector2(rect.end.x - 8, rect.end.y - 6), Color(CHALK_YELLOW, 0.8 * light), seed_text)
		_:
			var face := BRASS if selected else PLANK.lerp(PLANK_HI, light)
			if disabled:
				face = face.darkened(0.35)
			_box(canvas, Rect2(rect.position + Vector2(0, 4 + 2 * light), rect.size), Color(0, 0, 0, 0.5), Color(0, 0, 0, 0), 0, 6)
			_box(canvas, rect, face, BRASS if light > 0.5 and not selected else PLANK_EDGE, 2, 6)
			if not selected:
				canvas.draw_line(rect.position + Vector2(6, 4), Vector2(rect.end.x - 6, rect.position.y + 4), Color(1, 1, 1, 0.12), 2.0)


## 낱말 글자. at = 첫 글자 밑줄(baseline) 왼쪽. passive = 제목(누르는 글자가 아님).
static func draw_word(canvas: CanvasItem, font: Font, at: Vector2, text: String, font_size: int, light: float, selected: bool, disabled: bool, passive: bool = false) -> void:
	match current():
		STICKER:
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
		CHALK:
			var fill := CHALK_WHITE if passive else CHALK_WHITE.lerp(CHALK_YELLOW, 1.0 if selected else light)
			if disabled:
				fill = Color(CHALK_DIM, 0.5)
			canvas.draw_string(font, at + Vector2(0, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.4))
			canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(fill, 0.95))
			# 분필 가루: 살짝 어긋나게 한 번 더 옅게.
			canvas.draw_string(font, at + Vector2(0.8, -0.6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(fill, 0.3))
			if passive:
				var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
				chalk_line(canvas, at + Vector2(-2, font_size * 0.14), at + Vector2(width + 4, font_size * 0.1), Color(CHALK_WHITE, 0.85), text)
				chalk_line(canvas, at + Vector2(6, font_size * 0.24), at + Vector2(width - 10, font_size * 0.22), Color(CHALK_WHITE, 0.5), text + "2")
		_:
			var fill := PLANK_EDGE if selected else WOOD_CREAM.lerp(Color.WHITE, light * 0.4)
			if disabled:
				fill = Color(WOOD_DIM, 0.6)
			if not selected:
				canvas.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, maxi(3, int(font_size * 0.1)), PLANK_EDGE)
			canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, fill)


## 칸 막대 바탕판.
static func track_box() -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	match current():
		STICKER:
			plate.bg_color = INK
			plate.border_color = INK
			plate.set_corner_radius_all(16)
			plate.shadow_color = Color(0, 0, 0, 0.35)
			plate.shadow_size = 2
			plate.shadow_offset = Vector2(0, 4)
		CHALK:
			plate.bg_color = Color(0, 0, 0, 0)
			plate.draw_center = false
		_:
			plate.bg_color = PLANK_EDGE
			plate.border_color = PLANK
			plate.set_border_width_all(2)
			plate.set_corner_radius_all(6)
	plate.set_content_margin_all(8)
	plate.content_margin_left = 10
	plate.content_margin_right = 10
	return plate


## 칸 막대 칸 하나. lit = 지금 값까지 · preview = 다트가 겨눈 칸까지 미리 · aimed = 겨눈 바로 그 칸.
static func draw_cell(canvas: CanvasItem, rect: Rect2, lit: bool, preview: bool, aimed: bool) -> void:
	match current():
		STICKER:
			var face := TOMATO if lit else (Color(PAPER, 0.5) if preview else Color(PAPER, 0.16))
			_box(canvas, rect, face, Color(0, 0, 0, 0), 0, int(minf(rect.size.x, rect.size.y) * 0.4))
			if aimed:
				_box(canvas, rect.grow(3.0), Color(0, 0, 0, 0), MUSTARD, 2, 6)
		CHALK:
			var color := CHALK_WHITE if lit else (Color(CHALK_YELLOW, 0.6) if preview else Color(CHALK_WHITE, 0.22))
			if lit or preview:
				canvas.draw_rect(rect.grow(-1.0), Color(color, 0.85))
				canvas.draw_rect(Rect2(rect.position + Vector2(1, 1), rect.size * Vector2(0.5, 1.0)), Color(1, 1, 1, 0.12))
			else:
				canvas.draw_rect(rect.grow(-1.0), color, false, 1.5)
			if aimed:
				canvas.draw_rect(rect.grow(3.0), CHALK_YELLOW, false, 2.0)
		_:
			var face := BRASS if lit else (Color(WOOD_CREAM, 0.45) if preview else PLANK)
			_box(canvas, rect, face, Color(0, 0, 0, 0), 0, 2)
			if aimed:
				_box(canvas, rect.grow(3.0), Color(0, 0, 0, 0), WOOD_CREAM, 2, 3)


## 숫자 창(칸 막대 오른쪽 · 인원 같은 숫자 칸 · 토큰 수). on = 고른 칸 · ghost = 겨눈 값 미리보기(흐리게) · ring = 테두리 강조.
static func draw_number(canvas: CanvasItem, rect: Rect2, text: String, on: bool, ghost: bool, ring: bool) -> void:
	var font := word_font()
	var font_size := int(rect.size.y * (0.78 if current() == CHALK else 0.6))
	var face := PAPER
	var ink := INK
	match current():
		STICKER:
			face = TOMATO if on else PAPER
			ink = PAPER if on else INK
			_box(canvas, Rect2(rect.position + Vector2(1, 4), rect.size), Color(INK, 0.85), Color(0, 0, 0, 0), 0, 12)
			_box(canvas, rect, face, MUSTARD if ring and not on else INK, 4 if ring and not on else 3, 12)
		CHALK:
			ink = CHALK_YELLOW if on else CHALK_WHITE
			if on:
				chalk_ring(canvas, rect.grow(2.0), CHALK_YELLOW, text + "n")
			else:
				canvas.draw_rect(rect.grow(-2.0), Color(CHALK_WHITE, 0.75 if ring else 0.4), false, 2.0)
		_:
			face = BRASS if on else PLANK_EDGE
			ink = PLANK_EDGE if on else WOOD_CREAM
			_box(canvas, rect, face, BRASS if ring else PLANK, 2, 6)
	if text.is_empty():
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at := Vector2(rect.get_center().x - width * 0.5, rect.position.y + (rect.size.y - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size))
	canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(ink, 0.45 if ghost else 1.0))


## 줄 이름 옆 "?" 동그라미.
static func draw_help(canvas: CanvasItem, center: Vector2, radius: float, lit: bool) -> void:
	var font := word_font()
	var font_size := int(radius * 1.5)
	var ink := INK
	match current():
		STICKER:
			canvas.draw_circle(center + Vector2(0, 2), radius + 1.5, INK, true, -1, true)
			canvas.draw_circle(center, radius + 1.5, INK, true, -1, true)
			canvas.draw_circle(center, radius - 0.5, TOMATO if lit else MUSTARD, true, -1, true)
			ink = PAPER if lit else INK
		CHALK:
			canvas.draw_arc(center, radius - 1.0, 0.0, TAU, 32, CHALK_YELLOW if lit else Color(CHALK_WHITE, 0.7), 1.8, true)
			ink = CHALK_YELLOW if lit else CHALK_WHITE
		_:
			canvas.draw_circle(center, radius, BRASS if lit else PLANK, true, -1, true)
			canvas.draw_arc(center, radius - 0.5, 0.0, TAU, 32, PLANK_EDGE, 1.5, true)
			ink = PLANK_EDGE if lit else WOOD_CREAM
	var text_size := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	canvas.draw_string(font, center + Vector2(-text_size.x * 0.5, font.get_ascent(font_size) * 0.42), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


## "?" 설명 창 바탕과 글자 색(제목 · 본문).
static func tip_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	match current():
		STICKER:
			box.bg_color = PAPER
			box.border_color = INK
			box.set_border_width_all(3)
			box.set_corner_radius_all(12)
			box.shadow_color = Color(INK, 0.85)
			box.shadow_size = 1
			box.shadow_offset = Vector2(2, 6)
		CHALK:
			box.bg_color = BOARD
			box.border_color = Color("6b4426")
			box.set_border_width_all(6)
			box.set_corner_radius_all(4)
			box.shadow_color = Color(0, 0, 0, 0.5)
			box.shadow_size = 10
		_:
			box.bg_color = PLANK_EDGE
			box.border_color = BRASS
			box.set_border_width_all(2)
			box.set_corner_radius_all(6)
			box.shadow_color = Color(0, 0, 0, 0.5)
			box.shadow_size = 10
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 12
	box.content_margin_bottom = 14
	return box


static func tip_colors() -> Array[Color]:
	match current():
		STICKER: return [TOMATO, INK]
		CHALK: return [CHALK_YELLOW, CHALK_WHITE]
	return [BRASS, WOOD_CREAM]


## 글자 입력 칸 모양.
static func style_field(edit: LineEdit) -> void:
	var colors: Dictionary
	match current():
		STICKER: colors = {"bg": PAPER, "edge": INK, "focus": TOMATO, "text": INK, "hint": Color(INK, 0.45), "radius": 12, "width": 3}
		CHALK: colors = {"bg": Color("18221d"), "edge": Color(CHALK_WHITE, 0.5), "focus": CHALK_YELLOW, "text": CHALK_WHITE, "hint": Color(CHALK_DIM, 0.7), "radius": 4, "width": 2}
		_: colors = {"bg": PLANK_EDGE, "edge": PLANK, "focus": BRASS, "text": WOOD_CREAM, "hint": Color(WOOD_DIM, 0.7), "radius": 6, "width": 2}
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
		if current() == STICKER:
			box.shadow_color = Color(INK, 0.85)
			box.shadow_size = 1
			box.shadow_offset = Vector2(1, 5)
		edit.add_theme_stylebox_override(state, box)


## 뒤 화면 흐림에 더하는 빛깔(칠판 = 초록빛, 나머지 = 따뜻한 갈색).
static func backdrop_tint() -> Color:
	return Color(0.02, 0.05, 0.035) if current() == CHALK else Color(0.05, 0.03, 0.018)


## 분필 선 한 줄(살짝 떨리는 두 겹). 같은 seed 면 늘 같은 떨림.
static func chalk_line(canvas: CanvasItem, from: Vector2, to: Vector2, color: Color, seed_text: String) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(seed_text)
	for layer in 2:
		var points := PackedVector2Array()
		var steps := 10
		for i in steps + 1:
			var t := float(i) / steps
			points.append(from.lerp(to, t) + Vector2(random.randf_range(-0.6, 0.6), random.randf_range(-1.3, 1.3)))
		canvas.draw_polyline(points, Color(color, color.a * (1.0 if layer == 0 else 0.45)), 2.6 if layer == 0 else 1.6, true)


## 분필 동그라미(글자를 손으로 둘러 친 모양 — 끝이 조금 겹친다).
static func chalk_ring(canvas: CanvasItem, rect: Rect2, color: Color, seed_text: String) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(seed_text)
	var center := rect.get_center()
	var radii := rect.size * 0.5 + Vector2(6, 4)
	for layer in 2:
		var points := PackedVector2Array()
		var start := random.randf_range(-0.6, 0.0)
		var steps := 36
		for i in steps + 1:
			var a := start + TAU * 1.08 * float(i) / steps
			var wobble := 1.0 + random.randf_range(-0.03, 0.03)
			points.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y) * wobble)
		canvas.draw_polyline(points, Color(color, 0.95 if layer == 0 else 0.4), 2.8 if layer == 0 else 1.6, true)


static func _box(canvas: CanvasItem, rect: Rect2, fill: Color, edge: Color, border: int, radius: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.draw_center = fill.a > 0.0
	box.border_color = edge
	box.set_border_width_all(border)
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	canvas.draw_style_box(box, rect)
