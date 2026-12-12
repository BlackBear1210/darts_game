extends RefCounted
## 섞은 안 UI 부품(2026-12-11 사용자 확정 "이걸로 우리 ui는 픽스" → 같은 날 "게임 메뉴에 실제로 넣자").
##
## 펍 벽에 걸린 간판처럼 마우스를 올리면 글자에 불이 들어온다. 첫 화면 메뉴 · 설정 창(로비 · 경기 중)이 쓴다.
##   SignWord  : 정해진 낱말(혼자 하기 · 설정 · 소리 …) — 3D 로 찍어 둔 그림 두 장(꺼짐 · 켜짐) + 빛 번짐(art/ui/sign/)
##   SignText  : 그때그때 글자(고르기 항목 · 카드 이름) — 같은 간판 고딕(font "sign")을 실행 중에 그린다
##   LedSlider : 막대 위 LED 점 + 손잡이 + 오른쪽 숫자 창(벽 점수판과 같은 7세그먼트, ScoreDisplay.draw_cells)
##   Rocker    : 빨간 시소 스위치(켜기 · 끄기)
##   BullButton: 확인 버튼(적용 · 입장 · 참가) — 작은 과녁 불. 다트가 꽂히면 불이 들어오고 동작한다(2026-12-12 전원 버튼 대신)
##   field     : 글자 입력 칸 · blur_backdrop : 뒤 화면 흐림 판
## 버튼은 모두 BaseButton 이라 다트 포인터(ui/dart_cursor.gd)가 맞히면 눌린다.
## 그림을 다시 만들 때: art/ui/sign/README.md.

const Style = preload("res://ui/lounge_style.gd")
const ScoreDisplay = preload("res://art/dart_machine/score_display.gd")
const Sfx = preload("res://art/audio/sfx.gd")
const Preferences = preload("res://ui/player_preferences.gd")

const DIR := "res://art/ui/sign/"
## 켜진 글자 뒤 빛 번짐 색(시안 HALO).
const GLOW := Color("ffa858")
## 실행 중에 그리는 글자: 꺼짐 = 아크릴 앞면(옅은 황토) · 켜짐 = 불 들어온 크림 · 테두리 = 어두운 놋쇠.
const FACE_OFF := Color("b9a98f")
const FACE_ON := Color("fff1d8")
const EDGE := Color("5e4628")
const EDGE_ON := Color("c9a25a")
## 줄 이름(전체 · 음악 …): 꺼진 간판보다 조금 밝게(읽혀야 한다).
const ROW_TEXT := Color("d8c9ae")
const MUTED := Color("8f8170")
## LED(숫자 창 · 막대 점): 켜짐 · 꺼진 마디.
const LED := Color(1.0, 0.70, 0.25)
const LED_OFF := Color("3a2618")
## 숫자 창의 꺼진 마디(빈 칸 포함): 유리 안에 아주 옅게.
const LED_GHOST := Color("22170f")
## 시소 스위치가 화면에 보이는 크기(그림 절반 크기의 배율). 줄 높이에 맞춘다.
const ROCKER_SCALE := 0.75
## 불이 들어올 때 깜빡임(0.05초마다 밝기) — 시안 영상과 같다.
const FLICK: Array[float] = [0.0, 0.45, 0.1, 0.8, 0.5, 1.0]
const FLICK_STEP := 0.05
## 뒤 화면 흐림: 밉맵 여러 번 집기 + 어둡게 + 따뜻한 먹색.
const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float dim = 0.4;
void fragment() {
	vec2 px = 1.0 / vec2(textureSize(screen_tex, 0));
	vec3 sum = vec3(0.0);
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			sum += textureLod(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * px * 5.0, 2.5).rgb;
		}
	}
	COLOR = vec4(sum / 25.0 * dim + vec3(0.04, 0.027, 0.02), 1.0);
}
"""

## 바깥 함수 이름으로 부르기(다른 파일에서 Sign.label(...) 처럼).
static func label(parent: Node, text: String, font_size: int = 30, color: Color = ROW_TEXT) -> Label:
	return Kit.label(parent, text, font_size, color)


static func number_text(value: float, step: float) -> String:
	return Kit.number_text(value, step)


## 글자 입력 칸(이름 · 방 이름 · 비밀번호 · 주소 · 초대 코드): LED 숫자 창과 같은 어두운 유리 + 간판 고딕 크림 글자.
static func field(text: String, placeholder: String = "", secret: bool = false, width: float = 410.0, font_size: int = 26) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = text
	edit.placeholder_text = placeholder
	edit.secret = secret
	edit.custom_minimum_size = Vector2(width, 50)
	edit.add_theme_font_override("font", Style.font("sign"))
	edit.add_theme_font_size_override("font_size", font_size)
	edit.add_theme_color_override("font_color", FACE_ON)
	edit.add_theme_color_override("font_placeholder_color", Color(MUTED, 0.8))
	edit.add_theme_color_override("caret_color", LED)
	edit.add_theme_color_override("selection_color", Color(LED, 0.35))
	for state in ["normal", "focus", "read_only"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("0d0a08")
		box.border_color = Color("8a6a3c") if state == "focus" else Color("4a3a28")
		box.set_border_width_all(2)
		box.set_corner_radius_all(7)
		box.content_margin_left = 14
		box.content_margin_right = 14
		box.shadow_color = Color(0, 0, 0, 0.45)
		box.shadow_size = 5
		box.shadow_offset = Vector2(0, 3)
		edit.add_theme_stylebox_override(state, box)
	return edit


## 뒤 3D 화면을 조금 흐리고 어둡게 덮는 판(설정 창 방 안 · 방 만들기 · 참가 화면). dim = 남기는 밝기.
static func blur_backdrop(dim: float = 0.4) -> ColorRect:
	var blur := ColorRect.new()
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blur.mouse_filter = Control.MOUSE_FILTER_STOP
	var material := ShaderMaterial.new()
	material.shader = _blur_shader()
	material.set_shader_parameter("dim", dim)
	blur.material = material
	return blur


static var _blur: Shader

static func _blur_shader() -> Shader:
	if _blur == null:
		_blur = Shader.new()
		_blur.code = BLUR_SHADER
	return _blur


## 부품들이 같이 쓰는 그리기 도구(안쪽 클래스끼리는 Kit.xxx 로 부른다).
class Kit:
	static var _glow_dot: GradientTexture2D

	## 둥근 빛 번짐 한 장(시소 스위치 · 과녁 불 · LED 점 뒤). 색은 그릴 때 곱한다.
	static func glow_dot() -> GradientTexture2D:
		if _glow_dot == null:
			var gradient := Gradient.new()
			gradient.set_color(0, Color(1, 1, 1, 1))
			gradient.set_color(1, Color(1, 1, 1, 0))
			gradient.add_point(0.45, Color(1, 1, 1, 0.35))
			_glow_dot = GradientTexture2D.new()
			_glow_dot.gradient = gradient
			_glow_dot.fill = GradientTexture2D.FILL_RADIAL
			_glow_dot.fill_from = Vector2(0.5, 0.5)
			_glow_dot.fill_to = Vector2(1.0, 0.5)
			_glow_dot.width = 128
			_glow_dot.height = 128
		return _glow_dot

	## 줄 이름 · 안내 글(눌리지 않는 글자). 간판 고딕 + 어두운 놋쇠 테두리 + 아래 그림자.
	static func label(parent: Node, text: String, font_size: int = 30, color: Color = ROW_TEXT) -> Label:
		var item := Label.new()
		item.text = text
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_theme_font_override("font", Style.font("sign"))
		item.add_theme_font_size_override("font_size", font_size)
		item.add_theme_color_override("font_color", color)
		item.add_theme_color_override("font_outline_color", EDGE)
		item.add_theme_constant_override("outline_size", 3 if font_size >= 24 else 0)
		item.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		item.add_theme_constant_override("shadow_offset_x", 1)
		item.add_theme_constant_override("shadow_offset_y", 3)
		if parent != null:
			parent.add_child(item)
		return item

	## 어두운 유리 안 7세그먼트 숫자 창(벽 점수판과 같은 숫자).
	static func draw_led_window(canvas: CanvasItem, rect: Rect2, text: String, cells: int, digit_height: float) -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("0a0806")
		box.border_color = Color("54422e")
		box.set_border_width_all(2)
		box.set_corner_radius_all(7)
		canvas.draw_style_box(box, rect)
		canvas.draw_line(rect.position + Vector2(8, 4), rect.position + Vector2(rect.size.x - 8, 4), Color(0, 0, 0, 0.6), 2.0)
		var right := Vector2(rect.end.x - 10, rect.position.y + (rect.size.y - digit_height) * 0.5)
		ScoreDisplay.draw_cells(canvas, text, right, digit_height, cells, LED, LED_GHOST)

	## 숫자 창이 들어갈 폭(px, 숫자 높이 26).
	static func window_width(cells: int) -> float:
		return ScoreDisplay.cells_width(cells) * 26.0 + 22.0

	## 값을 숫자 창 글자로: 1 칸 = 정수 · 0.1 칸 = 소수 한 자리 · 더 잘게 = 두 자리.
	static func number_text(value: float, step: float) -> String:
		if step >= 1.0:
			return str(roundi(value))
		if step >= 0.1:
			return "%.1f" % value
		return "%.2f" % value


## 불 들어오는 버튼 공통: 마우스를 올리거나 고른 상태(selected)면 깜빡이며 켜지고, 떠나면 천천히 꺼진다.
class LitButton extends BaseButton:
	## 고른 상태(탭 · 고르기 항목)는 마우스가 떠나도 켜져 있다.
	var selected: bool = false:
		set(value):
			selected = value
			set_process(true)
	## 0(꺼짐) ~ 1(켜짐). 그리기가 이 값만 본다.
	var light: float = 0.0
	## 마우스를 올려도 불이 안 들어오는 글자(제목 · 적용 글자).
	var passive: bool = false
	var _flick: float = -1.0
	var _was_hovered: bool = false

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	## 처음 그릴 때 깜빡임 없이 지금 상태로 맞춘다(창을 열자마자 고른 탭이 켜져 있게).
	func light_now() -> void:
		light = 1.0 if selected else 0.0
		_flick = -1.0
		queue_redraw()

	func wants_light() -> bool:
		return selected or (not passive and not disabled and is_hovered())

	func _process(delta: float) -> void:
		var hovered := is_hovered() and not disabled and not passive
		if hovered and not _was_hovered and light < 0.99:
			_flick = 0.0
			Sfx.play(self, "tick", -14.0, randf_range(0.95, 1.1), Preferences.BUS_UI)
		_was_hovered = hovered
		var before := light
		if wants_light():
			if _flick >= 0.0:
				_flick += delta
				var step := int(_flick / FLICK_STEP)
				if step >= FLICK.size():
					_flick = -1.0
					light = 1.0
				else:
					light = maxf(FLICK[step], 0.0)
			else:
				light = move_toward(light, 1.0, delta * 6.0)
		else:
			_flick = -1.0
			light = move_toward(light, 0.0, delta * 4.0)
		if light != before:
			queue_redraw()
		elif not hovered and light <= 0.0 and not selected:
			set_process(false)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_ENTER:
			set_process(true)


## 정해진 낱말: art/ui/sign/<key>_off.png · _on.png(화면 크기 2배로 찍은 3D 간판) + _glow.png(빛 번짐, 1배).
class SignWord extends LitButton:
	var _off: Texture2D
	var _on: Texture2D
	var _glow: Texture2D
	## 빛 번짐 세기(제목은 조금 더).
	var glow_gain: float = 1.0

	func _init(key: String, scale_by: float = 1.0) -> void:
		super()
		_off = load(DIR + key + "_off.png")
		_on = load(DIR + key + "_on.png")
		_glow = load(DIR + key + "_glow.png")
		var shown := _off.get_size() * 0.5 * scale_by
		custom_minimum_size = shown
		size = shown

	func _draw() -> void:
		var k := size.x / (_off.get_width() * 0.5)
		if light > 0.01:
			var pad := (Vector2(_glow.get_size()) - _off.get_size() * 0.5) * 0.5 * k
			draw_texture_rect(_glow, Rect2(-pad, Vector2(_glow.get_size()) * k), false, Color(GLOW, minf(1.0, light * glow_gain)))
		draw_texture_rect(_off, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, 0.55) if disabled else Color.WHITE)
		if light > 0.01:
			draw_texture_rect(_on, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, light))


## 그때그때 글자로 된 간판 버튼(고르기 항목 · ‹ › · 카드 이름). 빛 번짐은 굵은 테두리를 옅게 몇 겹 겹쳐 그린다.
class SignText extends LitButton:
	var text: String = ""
	var font_size: int = 28
	## 잠긴 항목에 붙는 작은 글(예: "잠김").
	var tag: String = ""
	const PAD := Vector2(6, 6)

	func _init(value: String, size_px: int = 28) -> void:
		super()
		text = value
		font_size = size_px
		_measure()

	func _measure() -> void:
		var font := Style.font("sign")
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		if not tag.is_empty():
			width += 10 + font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, int(font_size * 0.6)).x
		custom_minimum_size = Vector2(ceilf(width) + PAD.x * 2 + 4, ceilf(font.get_height(font_size)) + PAD.y * 2)

	func set_tag(value: String) -> void:
		tag = value
		_measure()
		queue_redraw()

	func _draw() -> void:
		var font := Style.font("sign")
		var at := Vector2(PAD.x, (size.y - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size))
		var face := FACE_OFF.lerp(FACE_ON, light)
		if disabled:
			face = Color(FACE_OFF, 0.45)
		draw_string(font, at + Vector2(1, 3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.5))
		if light > 0.01:
			for layer: Array in [[18, 0.07], [11, 0.12], [5, 0.2]]:
				draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, int(layer[0]), Color(GLOW, float(layer[1]) * light))
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, EDGE.lerp(EDGE_ON, light))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, face)
		if not tag.is_empty():
			var small := int(font_size * 0.6)
			var x := at.x + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 10
			draw_string(font, Vector2(x, at.y), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, small, MUTED)


## LED 막대: 끌어서 값을 바꾼다. 위 줄 LED 점이 값만큼 켜지고 오른쪽 창에 숫자가 뜬다.
## Range 라서 다트 포인터는 "입력칸"으로 보고 바로 동작하게 둔다(던지지 않는다).
class LedSlider extends Range:
	const TRACK := Vector2(410, 50)
	const INSET := 22.0
	const DOTS := 24
	const DIGIT := 26.0
	var cells: int = 3
	## 경기 중처럼 바꿀 수 없을 때(흐리게, 입력 무시).
	var locked: bool = false:
		set(value):
			locked = value
			modulate.a = 0.45 if value else 1.0
	var _drag: bool = false

	func _init(start: float, low: float, high: float, step_by: float, action: Callable) -> void:
		min_value = low
		max_value = high
		step = step_by
		value = start
		cells = maxi(ScoreDisplay.cell_count(_text(high)), ScoreDisplay.cell_count(_text(low)))
		custom_minimum_size = Vector2(TRACK.x + 14 + Kit.window_width(cells), 58)
		value_changed.connect(func(_v: float) -> void: queue_redraw())
		value_changed.connect(action)

	func _text(v: float) -> String:
		return Kit.number_text(v, step)

	func _gui_input(event: InputEvent) -> void:
		if locked:
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_drag = event.pressed and event.position.x <= TRACK.x + 8
			if _drag:
				_set_from(event.position.x)
				accept_event()
		elif event is InputEventMouseMotion and _drag:
			_set_from(event.position.x)
			accept_event()

	func _set_from(x: float) -> void:
		var t := clampf((x - INSET) / (TRACK.x - INSET * 2.0), 0.0, 1.0)
		value = lerpf(min_value, max_value, t)

	func _draw() -> void:
		var top := (size.y - TRACK.y) * 0.5
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color("17120f")
		plate.border_color = Color("3b2f25")
		plate.set_border_width_all(1)
		plate.set_corner_radius_all(7)
		plate.shadow_color = Color(0, 0, 0, 0.45)
		plate.shadow_size = 6
		plate.shadow_offset = Vector2(0, 3)
		draw_style_box(plate, Rect2(0, top, TRACK.x, TRACK.y))
		var ratio := 0.0 if max_value <= min_value else (value - min_value) / (max_value - min_value)
		var span := TRACK.x - INSET * 2.0
		var dot_y := top + 14.0
		for i in DOTS:
			var t := float(i) / (DOTS - 1)
			var at := Vector2(INSET + span * t, dot_y)
			if t <= ratio + 0.0001:
				draw_texture_rect(Kit.glow_dot(), Rect2(at - Vector2(9, 9), Vector2(18, 18)), false, Color(LED, 0.5))
				draw_circle(at, 4.2, LED, true, -1, true)
			else:
				draw_circle(at, 3.8, LED_OFF, true, -1, true)
		draw_rect(Rect2(INSET, top + 30, span, 7), Color("231c17"))
		var knob_x := INSET + span * ratio
		var knob := StyleBoxFlat.new()
		knob.bg_color = Color("2f2620")
		knob.border_color = Color("54463a")
		knob.set_border_width_all(1)
		knob.set_corner_radius_all(4)
		knob.shadow_color = Color(0, 0, 0, 0.5)
		knob.shadow_size = 4
		knob.shadow_offset = Vector2(0, 2)
		draw_style_box(knob, Rect2(knob_x - 13, top + 5, 26, TRACK.y + 2))
		draw_rect(Rect2(knob_x - 9, top + 30, 18, 4), Color("e8dcc4"))
		var window := Rect2(TRACK.x + 14, (size.y - 44) * 0.5, Kit.window_width(cells), 44)
		Kit.draw_led_window(self, window, _text(value), cells, DIGIT)


## 숫자 창만(토큰 수 같은 읽기 전용 값).
class LedReadout extends Control:
	var text: String = ""
	var cells: int = 3

	func _init(value: String, cell_count: int = 3) -> void:
		text = value
		cells = maxi(cell_count, ScoreDisplay.cell_count(value))
		custom_minimum_size = Vector2(Kit.window_width(cells), 50)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_text(value: String) -> void:
		text = value
		queue_redraw()

	func _draw() -> void:
		Kit.draw_led_window(self, Rect2(0, (size.y - 44) * 0.5, size.x, 44), text, cells, 26.0)


## 빨간 시소 스위치(켜짐 · 꺼짐). 다섯 장(rocker_0 꺼짐 ~ rocker_4 켜짐)을 넘겨 기울어지는 모습을 보인다.
class Rocker extends BaseButton:
	var _frames: Array[Texture2D] = []
	var _k: float = 0.0

	func _init(on: bool, action: Callable) -> void:
		focus_mode = Control.FOCUS_NONE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		toggle_mode = true
		button_pressed = on
		_k = 1.0 if on else 0.0
		for i in 5:
			_frames.append(load(DIR + "rocker_%d.png" % i))
		custom_minimum_size = _frames[0].get_size() * 0.5 * ROCKER_SCALE
		toggled.connect(func(_on: bool) -> void:
			set_process(true)
			Sfx.play(self, "tick", -8.0, 0.8 if _on else 0.7, Preferences.BUS_UI))
		toggled.connect(action)
		set_process(false)

	func _process(delta: float) -> void:
		var goal := 1.0 if button_pressed else 0.0
		_k = move_toward(_k, goal, delta * 9.0)
		queue_redraw()
		if _k == goal:
			set_process(false)

	func _draw() -> void:
		if _k > 0.6:
			var glow := (_k - 0.6) / 0.4
			draw_texture_rect(Kit.glow_dot(), Rect2(Vector2(-size.x * 0.45, -size.y * 0.25), Vector2(size.x * 1.9, size.y * 1.5)), false, Color(1.0, 0.31, 0.2, 0.42 * glow))
		var frame := _frames[clampi(roundi(_k * 4.0), 0, 4)]
		draw_texture_rect(frame, Rect2(Vector2.ZERO, size), false)


## 확인 버튼(적용 · 입장 · 참가) = 작은 과녁 불(2026-12-12 사용자 "적용 버튼이 로켓 발사 스위치 같다 → 우리 게임에 어울리는 걸로").
## 예전 전원 버튼 대신. 다트 포인터가 날아가 가운데에 꽂히면 "탁" 소리와 함께 빨간 불(이너 불)에 불이 들어오고 잠깐 뒤 동작한다.
## 마우스를 올리면 고리에 불이 살짝 들어온다. 그림 파일 없이 그린다(과녁처럼 납작한 동그라미 — 튀어나온 버튼이 아니다).
class BullButton extends BaseButton:
	const FIRE_AT := 0.3
	## 빨간 불 · 초록 고리 · 놋쇠 철사(펍 과녁과 같은 색).
	const RED := Color("8e2a1e")
	const RED_LIT := Color("ff5236")
	const GREEN := Color("1f5f3f")
	const GREEN_LIT := Color("3fae6e")
	const BACK := Color("15100c")
	var action: Callable
	## 옆 낱말(적용 · 입장 · 참가) — 마우스를 올리면 같이 켠다.
	var word: LitButton
	var radius: float
	var _anim: float = -1.0
	var _fired: bool = false
	var _hover: float = 0.0

	func _init(on_press: Callable, size_px: float = 44.0) -> void:
		focus_mode = Control.FOCUS_NONE
		action = on_press
		radius = size_px
		custom_minimum_size = Vector2.ONE * (radius * 2.0 + 16.0)
		pressed.connect(_press)

	## 옆 낱말을 붙인다: 낱말을 눌러도 과녁을 누른 것과 같다(다트가 낱말에 꽂혀도 된다).
	func attach(label: LitButton) -> void:
		word = label
		label.pressed.connect(func() -> void:
			if not disabled: pressed.emit())

	## 과녁 몸통 칸(이 노드 기준). 줄 높이에 가운데를 맞출 때 쓴다.
	func body_rect() -> Rect2:
		return Rect2(Vector2(8, 8), Vector2.ONE * radius * 2.0)

	func _press() -> void:
		if _anim >= 0.0:
			return
		_anim = 0.0
		_fired = false
		Sfx.play(self, "thunk", -4.0, 1.1, Preferences.BUS_UI)

	func _process(delta: float) -> void:
		var hovered := is_hovered() and not disabled
		var before := _hover
		_hover = move_toward(_hover, 1.0 if hovered or _anim >= 0.0 else 0.0, delta * 6.0)
		if word != null:
			word.selected = hovered or _anim >= 0.0
		if _anim >= 0.0:
			_anim += delta
			if _anim >= FIRE_AT and not _fired:
				_fired = true
				action.call()
			if _anim > 0.9:
				_anim = -1.0
			queue_redraw()
		elif _hover != before:
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := radius
		# 다트가 꽂힌 순간 불이 탁 들어왔다가 천천히 남는다.
		var lit := 0.0 if _anim < 0.0 else clampf(1.0 - maxf(0.0, _anim - 0.35) * 1.4, 0.0, 1.0)
		var dim := 0.45 if disabled else 1.0
		if lit > 0.0 or _hover > 0.0:
			draw_texture_rect(Kit.glow_dot(), Rect2(c - Vector2.ONE * r * 1.9, Vector2.ONE * r * 3.8), false, Color(1.0, 0.36, 0.2, 0.6 * lit + 0.16 * _hover))
		draw_circle(c + Vector2(0, 4), r + 1.0, Color(0, 0, 0, 0.5), true, -1, true)
		draw_circle(c, r, BACK, true, -1, true)
		draw_circle(c, r * 0.8, GREEN.lerp(GREEN_LIT, maxf(_hover * 0.45, lit)) * Color(dim, dim, dim), true, -1, true)
		draw_circle(c, r * 0.36, RED.lerp(RED_LIT, maxf(_hover * 0.35, lit)) * Color(dim, dim, dim), true, -1, true)
		var wire := EDGE.lerp(EDGE_ON, maxf(_hover, lit))
		draw_arc(c, r * 0.8, 0.0, TAU, 48, wire, 2.0, true)
		draw_arc(c, r * 0.36, 0.0, TAU, 32, wire, 2.0, true)
		draw_arc(c, r - 1.5, 0.0, TAU, 56, Color(wire, 0.7), 3.0, true)
		# 위 왼쪽에 옅은 반사 한 줄(납작한 판 위 빛).
		draw_arc(c, r * 0.58, PI * 1.08, PI * 1.42, 12, Color(1, 1, 1, 0.1 + 0.08 * _hover), 3.0, true)


## 짧은 항목 몇 개(가벼움 · 기본 · 높음): 고른 것만 불이 켜진 낱말 줄. locked 항목은 흐리게 + "잠김".
static func choice(items: Array, index: int, action: Callable, locked: Array = [], font_size: int = 28) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	var group := ButtonGroup.new()
	for i in items.size():
		var word := SignText.new(str(items[i]), font_size)
		word.toggle_mode = true
		word.button_group = group
		word.button_pressed = i == index
		word.selected = i == index
		word.light_now()
		if locked.has(i):
			word.disabled = true
			word.set_tag("잠김")
		var pick: int = i
		word.toggled.connect(func(on: bool) -> void:
			word.selected = on
			if on:
				action.call(pick))
		row.add_child(word)
	return row


## 긴 목록(장치 이름 · 말하기 키 · 카드): ‹ 지금 항목 › — 화살표로 넘긴다.
class Cycler extends HBoxContainer:
	var items: Array = []
	var index: int = 0
	var action: Callable
	var _shown: Label

	func _init(list: Array, start: int, on_change: Callable, width: float = 330.0) -> void:
		items = list
		index = clampi(start, 0, maxi(0, list.size() - 1))
		action = on_change
		add_theme_constant_override("separation", 6)
		var back := SignText.new("‹", 34)
		back.pressed.connect(func() -> void: _step(-1))
		add_child(back)
		_shown = Kit.label(self, str(items[index]) if not items.is_empty() else "-", 26, FACE_ON)
		_shown.custom_minimum_size.x = width
		_shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_shown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_shown.clip_text = true
		_shown.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var next := SignText.new("›", 34)
		next.pressed.connect(func() -> void: _step(1))
		add_child(next)

	func _step(delta: int) -> void:
		if items.size() < 2:
			return
		index = (index + delta + items.size()) % items.size()
		_shown.text = str(items[index])
		action.call(index)


## 숫자 칸(‹ 숫자 창 ›): 범위가 넓거나 소수 둘째 자리까지인 값(개발자 탭 가중치 등).
class Stepper extends HBoxContainer:
	var value: float
	var low: float
	var high: float
	var step: float
	var action: Callable
	var _window: LedReadout

	func _init(start: float, minimum: float, maximum: float, step_by: float, on_change: Callable) -> void:
		value = start
		low = minimum
		high = maximum
		step = step_by
		action = on_change
		add_theme_constant_override("separation", 4)
		var back := SignText.new("‹", 30)
		back.pressed.connect(func() -> void: _add(-step))
		add_child(back)
		_window = LedReadout.new(Kit.number_text(value, step), maxi(3, Kit.number_text(high, step).replace(".", "").length()))
		add_child(_window)
		var next := SignText.new("›", 30)
		next.pressed.connect(func() -> void: _add(step))
		add_child(next)

	## 값을 밖에서 바꾼다(초대 코드를 붙여 넣으면 포트가 채워질 때). action 은 부르지 않는다.
	func set_value(next: float) -> void:
		value = clampf(snappedf(next, step), low, high)
		_window.set_text(Kit.number_text(value, step))

	func _add(delta: float) -> void:
		value = clampf(snappedf(value + delta, step), low, high)
		_window.set_text(Kit.number_text(value, step))
		action.call(value)
