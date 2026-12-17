extends RefCounted
## 섞은 안 UI 부품(2026-12-11 사용자 확정 "이걸로 우리 ui는 픽스" → 같은 날 "게임 메뉴에 실제로 넣자").
##
## 펍 벽에 걸린 간판처럼 마우스를 올리면 글자에 불이 들어온다. 첫 화면 메뉴 · 설정 창(로비 · 경기 중)이 쓴다.
##   SignWord  : 정해진 낱말(혼자 하기 · 설정 · 소리 …) — 3D 로 찍어 둔 그림 두 장(꺼짐 · 켜짐) + 빛 번짐(art/ui/sign/)
##   SignText  : 그때그때 글자(고르기 항목 · 카드 이름) — 같은 간판 고딕(font "sign")을 실행 중에 그린다
##   LevelBar  : 칸 막대 — 한 칸 = 값 한 단계, 다트로 칸을 맞혀 고른다 + ‹ › + 눌러서 입력하는 숫자 창(LedEntry)
##   NumberPick: 값이 몇 개뿐인 숫자(인원 · 봇 · 취기) — LED 숫자 칸을 나란히 놓고 하나를 맞힌다
##   Rocker    : 빨간 시소 스위치(개발자 탭 카드 켜고 끄기만. 설정 줄은 on_off 낱말 고르기)
##   BullButton: 확인 버튼(적용 · 입장 · 참가) — 8칸 작은 다트판. 다트 포인터가 날아가 꽂히면 불이 들어오고 동작한다
##   HelpMark  : 줄 이름 옆 "?" — 다트를 올리면 뜻을 알려 주는 설명 창
##   field     : 글자 입력 칸 · blur_backdrop : 뒤 화면 흐림 판
## 버튼은 모두 BaseButton 이라 다트 포인터(ui/dart_cursor.gd)가 맞히면 눌린다.
## 그림을 다시 만들 때: art/ui/sign/README.md.

const Style = preload("res://ui/lounge_style.gd")
const ScoreDisplay = preload("res://art/dart_machine/score_display.gd")
const Sfx = preload("res://art/audio/sfx.gd")
const Preferences = preload("res://ui/player_preferences.gd")
## 2026-12-17 메뉴 모양 보기(스티커 · 칠판 · 나무판 · 간판). 간판(NEON)이 아니면 부품마다 아래 그리기 대신 Look 의 그리기를 쓴다.
const Look = preload("res://ui/ui_look.gd")
## 정해진 낱말 그림(art/ui/sign/) 이름 → 글자. 간판이 아닌 모양은 그림 대신 이 글자를 그 자리에서 그린다.
const WORDS := {"apply": "적용", "back": "뒤로", "controls": "조작", "create": "방 만들기", "dev": "개발자", "enter": "입장",
	"join": "참가", "leave": "방 나가기", "quit": "나가기", "resume": "계속하기", "rules": "방 규칙", "screen": "화면",
	"settings": "설정", "solo": "혼자 하기", "sound": "소리", "title": "설정", "together": "같이 하기", "voice": "음성"}

const DIR := "res://art/ui/sign/"
## 켜진 글자 뒤 빛 번짐 색(시안 HALO).
const GLOW := Color("ffa858")
## 실행 중에 그리는 글자: 꺼짐 = 흰 앞면 · 켜짐 = 불 들어온 크림 · 테두리 = 어두운 놋쇠.
## [2026-12-14 사용자 "기본 글자는 흰색으로"] 예전 옅은 황토(b9a98f · d8c9ae · 8f8170)에서 흰색 · 회색으로.
const FACE_OFF := Color("e4e1da")
const FACE_ON := Color("fff1d8")
const EDGE := Color("5e4628")
const EDGE_ON := Color("c9a25a")
## 줄 이름(전체 · 음악 …): 고르기 낱말보다 아주 조금 밝게(읽혀야 한다).
const ROW_TEXT := Color("f4f2ee")
const MUTED := Color("97948d")
## 3D 간판 그림(art/ui/sign/*_off.png)은 옅은 황토로 찍혀 있다 → 불러올 때 색을 빼고 이만큼 밝혀 흰 간판으로 쓴다.
## 앞면 밝기(약 0.67) × 1.38 ≈ 0.93. 입체 음영(옆면 · 테두리)은 밝기 차이로 그대로 남는다.
const SIGN_WHITE_GAIN: float = 1.38
## 칸 막대 · 숫자 칸: 고르지 않은 숫자 칸의 숫자(꺼진 LED 보다 밝아 읽힌다).
const TILE_DIGIT := Color("7a6650")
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
uniform vec3 tint = vec3(0.04, 0.027, 0.02);
void fragment() {
	vec2 px = 1.0 / vec2(textureSize(screen_tex, 0));
	vec3 sum = vec3(0.0);
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			sum += textureLod(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * px * 5.0, 2.5).rgb;
		}
	}
	COLOR = vec4(sum / 25.0 * dim + tint, 1.0);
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
	if not Look.neon():
		Look.style_field(edit)
	return edit


## 뒤 3D 화면을 조금 흐리고 어둡게 덮는 판(설정 창 방 안 · 방 만들기 · 참가 화면). dim = 남기는 밝기.
static func blur_backdrop(dim: float = 0.4) -> ColorRect:
	var blur := ColorRect.new()
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blur.mouse_filter = Control.MOUSE_FILTER_STOP
	var material := ShaderMaterial.new()
	material.shader = _blur_shader()
	material.set_shader_parameter("dim", dim)
	if not Look.neon():
		var tint := Look.backdrop_tint()
		material.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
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
	static var _white_signs: Dictionary = {}

	## 꺼진 간판 그림을 흰 간판으로(색 빼기 + 밝히기). 낱말마다 한 번만 만들어 둔다.
	static func white_sign(path: String) -> Texture2D:
		if not _white_signs.has(path):
			var source: Texture2D = load(path)
			var image: Image = source.get_image()
			if image == null:
				# 그래픽 장치가 끊겨 그림을 못 읽으면 원래(황토) 그림을 그대로 쓴다.
				return source
			if image.is_compressed():
				image.decompress()
			image.clear_mipmaps()
			image.adjust_bcs(SIGN_WHITE_GAIN, 1.0, 0.0)
			image.generate_mipmaps()
			_white_signs[path] = ImageTexture.create_from_image(image)
		return _white_signs[path]

	## 둥근 빛 번짐 한 장(시소 스위치 · 다트판 버튼 · LED 칸 뒤). 색은 그릴 때 곱한다.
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
		if not Look.neon():
			var kind := "row"
			if color == MUTED: kind = "muted"
			elif color == LED: kind = "accent"
			Look.style_label(item, font_size, kind)
		if parent != null:
			parent.add_child(item)
		return item

	## 어두운 유리 안 7세그먼트 숫자 창(벽 점수판과 같은 숫자).
	static func draw_led_window(canvas: CanvasItem, rect: Rect2, text: String, cells: int, digit_height: float) -> void:
		if not Look.neon():
			Look.draw_number(canvas, rect, text, false, false, false)
			return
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
	## 간판이 아닌 모양: 마우스를 올린 뒤 흐른 초(통통 튀는 흔들림, -1 = 끝남).
	var _pop: float = -1.0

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
			_pop = 0.0
			Sfx.play(self, "tick", -14.0, randf_range(0.95, 1.1), Preferences.BUS_UI)
		_was_hovered = hovered
		var before := light
		if not Look.neon():
			# 깜빡이는 네온 대신 부드럽게 켜지고, 처음 0.5초는 통통 튄다(Look.begin_pop).
			_flick = -1.0
			light = move_toward(light, 1.0 if wants_light() else 0.0, delta * (9.0 if wants_light() else 5.0))
			if _pop >= 0.0:
				_pop += delta
				if _pop > 0.6:
					_pop = -1.0
				queue_redraw()
			if light != before:
				queue_redraw()
			elif _pop < 0.0 and not hovered and light <= 0.0 and not selected:
				set_process(false)
			return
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
	## 간판이 아닌 모양에서 그릴 글자 · 크기(그림 높이에 맞춘다 — 자리 잡기가 그림 크기를 그대로 쓴다).
	var _text: String = ""
	var _font_size: int = 40

	func _init(key: String, scale_by: float = 1.0) -> void:
		super()
		_off = Kit.white_sign(DIR + key + "_off.png")
		_on = load(DIR + key + "_on.png")
		_glow = load(DIR + key + "_glow.png")
		var shown := _off.get_size() * 0.5 * scale_by
		if not Look.neon():
			_text = str(WORDS.get(key, key))
			_font_size = roundi(shown.y * (0.92 if Look.current() == Look.CHALK else 0.74))
			var font := Look.word_font()
			var pad := Look.word_pad()
			shown = Vector2(ceilf(font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size).x) + pad.x * 2.0, ceilf(font.get_height(_font_size)) + pad.y * 2.0)
		custom_minimum_size = shown
		size = shown

	func _draw() -> void:
		if not Look.neon():
			var font := Look.word_font()
			var pad := Look.word_pad()
			var tab := toggle_mode and not passive
			Look.begin_pop(self, size, light, _pop, Look.wobble_of(_text) * 0.03 if selected and tab else 0.0)
			if not passive:
				Look.draw_plate(self, Rect2(Vector2.ZERO, size), light, selected and tab, disabled, _text)
			var at := Vector2(pad.x, (size.y - font.get_height(_font_size)) * 0.5 + font.get_ascent(_font_size))
			Look.draw_word(self, font, at, _text, _font_size, light, selected and tab, disabled, passive)
			Look.end_pop(self)
			return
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
		font_size = size_px if Look.neon() else roundi(size_px * Look.text_scale())
		_measure()

	func _measure() -> void:
		var font := Style.font("sign") if Look.neon() else Look.word_font()
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		if not tag.is_empty():
			width += 10 + font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, int(font_size * 0.6)).x
		var pad := PAD if Look.neon() else Look.word_pad()
		custom_minimum_size = Vector2(ceilf(width) + pad.x * 2 + 4, ceilf(font.get_height(font_size)) + pad.y * 2)

	func set_tag(value: String) -> void:
		tag = value
		_measure()
		queue_redraw()

	func _draw() -> void:
		if not Look.neon():
			var look_font := Look.word_font()
			var pad := Look.word_pad()
			var arrow := text in ["‹", "›"]
			var picked := selected and toggle_mode
			Look.begin_pop(self, size, light, _pop, Look.wobble_of(text) * 0.03 if picked else 0.0)
			if not arrow:
				Look.draw_plate(self, Rect2(Vector2.ZERO, size), light, picked, disabled, text)
			var spot := Vector2(pad.x + 2, (size.y - look_font.get_height(font_size)) * 0.5 + look_font.get_ascent(font_size))
			Look.draw_word(self, look_font, spot, text, font_size, light, picked, disabled)
			if not tag.is_empty():
				var x := spot.x + look_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 10
				draw_string(look_font, Vector2(x, spot.y), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, int(font_size * 0.6), Look.text_color("muted"))
			Look.end_pop(self)
			return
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


## 칸 막대(2026-12-14 사용자 "끄는 막대는 얼만큼 끌었는지 모르고, 다트와 잘 안 맞는다"): 끌기 없이 맞혀서 고른다.
##   [‹] [칸 칸 칸 …] [›] [숫자 창]  — 한 칸 = 값 한 단계(칸이 MAX_CELLS 보다 많아지면 한 칸에 몇 단계씩).
## 칸마다 버튼(LevelCell)이라 다트를 던져 꽂히는 순간 그 칸 값이 된다. 다트가 겨눈 칸까지 옅게 미리 켜지고
## 숫자 창에도 그 값이 흐리게 뜬다. ‹ › = 한 단계씩 · 숫자 창 = 눌러서 직접 입력(LedEntry).
## 0 부터 시작하는 값(소리 0~100)은 0 = 켜진 칸 없음, 그 밖(라운드 1~20)은 첫 칸 = 최솟값.
class LevelBar extends HBoxContainer:
	const TRACK := Vector2(372, 40)
	const MAX_CELLS := 24
	var value: float
	var min_value: float
	var max_value: float
	var step: float
	var cells: int = 3
	## 다트 포인터가 겨눈 칸(-1 = 없음).
	var aim: int = -1
	## 경기 중처럼 바꿀 수 없을 때(흐리게, 입력 무시).
	var locked: bool = false:
		set(state):
			locked = state
			modulate.a = 0.45 if state else 1.0
			for child in find_children("*", "BaseButton", true, false):
				(child as BaseButton).disabled = state
			if _entry != null:
				_entry.set_locked(state)
	## 소리 크기처럼 "클수록 크다"는 값: 칸이 오른쪽으로 갈수록 높아진다.
	var rising: bool = false
	var _per_cell: int = 1
	var _count: int = 1
	var _cells: Array[LevelCell] = []
	var _entry: LedEntry
	var _action: Callable

	func _init(start: float, low: float, high: float, step_by: float, action: Callable, grow: bool = false) -> void:
		min_value = low
		max_value = high
		step = step_by
		rising = grow
		_action = action
		value = _snap(start)
		cells = maxi(ScoreDisplay.cell_count(text_for(high)), ScoreDisplay.cell_count(text_for(low)))
		var steps := roundi((high - low) / step_by)
		var count := steps if is_zero_approx(low) else steps + 1
		_per_cell = ceili(float(count) / MAX_CELLS)
		_count = ceili(float(count) / _per_cell)
		add_theme_constant_override("separation", 6)
		var back := SignText.new("‹", 34)
		back.pressed.connect(func() -> void: set_value(value - step))
		add_child(back)
		var track := PanelContainer.new()
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color("17120f")
		plate.border_color = Color("3b2f25")
		plate.set_border_width_all(1)
		plate.set_corner_radius_all(7)
		plate.shadow_color = Color(0, 0, 0, 0.45)
		plate.shadow_size = 6
		plate.shadow_offset = Vector2(0, 3)
		plate.set_content_margin_all(8)
		plate.content_margin_left = 10
		plate.content_margin_right = 10
		if not Look.neon():
			plate = Look.track_box()
		track.add_theme_stylebox_override("panel", plate)
		track.custom_minimum_size = TRACK
		track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3 if _count > 12 else 5)
		track.add_child(row)
		for i in _count:
			var cell := LevelCell.new(self, i)
			_cells.append(cell)
			row.add_child(cell)
		add_child(track)
		var next := SignText.new("›", 34)
		next.pressed.connect(func() -> void: set_value(value + step))
		add_child(next)
		_entry = LedEntry.new(self)
		_entry.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(_entry)

	func text_for(v: float) -> String:
		return Kit.number_text(v, step)

	func cell_count() -> int:
		return _count

	## i 번째 칸을 맞히면 되는 값.
	func cell_value(index: int) -> float:
		if index >= _count - 1:
			return max_value
		var steps := (index + 1) * _per_cell if is_zero_approx(min_value) else index * _per_cell
		return minf(min_value + steps * step, max_value)

	func is_lit(index: int) -> bool:
		return cell_value(index) <= value + step * 0.01

	func set_aim(index: int) -> void:
		aim = -1 if locked else index
		for cell in _cells:
			cell.queue_redraw()
		_entry.queue_redraw()

	## 범위 안 · 단계에 맞춰 넣고, 바뀌었을 때만 알린다.
	func set_value(target: float) -> void:
		var snapped := _snap(target)
		if is_equal_approx(snapped, value):
			_entry.queue_redraw()
			return
		value = snapped
		for cell in _cells:
			cell.queue_redraw()
		_entry.queue_redraw()
		_action.call(value)

	func _snap(target: float) -> float:
		return clampf(min_value + snappedf(target - min_value, step), min_value, max_value)


## 칸 막대의 칸 하나(다트로 맞히는 버튼).
class LevelCell extends BaseButton:
	var bar: LevelBar
	var index: int

	func _init(owner_bar: LevelBar, at: int) -> void:
		bar = owner_bar
		index = at
		focus_mode = Control.FOCUS_NONE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		pressed.connect(func() -> void: bar.set_value(bar.cell_value(index)))
		mouse_entered.connect(func() -> void: bar.set_aim(index))
		mouse_exited.connect(func() -> void:
			if bar.aim == index:
				bar.set_aim(-1))

	func _draw() -> void:
		var count := bar.cell_count()
		var height := size.y * (0.35 + 0.65 * float(index + 1) / count) if bar.rising else size.y
		if not Look.neon():
			var preview := not bar.is_lit(index) and bar.aim >= 0 and index <= bar.aim
			Look.draw_cell(self, Rect2(0, size.y - height, size.x, height), bar.is_lit(index), preview, bar.aim == index and not disabled)
			return
		var color := LED_OFF
		if bar.is_lit(index):
			color = LED
		elif bar.aim >= 0 and index <= bar.aim:
			color = Color(FACE_OFF, 0.45)
		var box := StyleBoxFlat.new()
		box.bg_color = color
		box.set_corner_radius_all(2)
		draw_style_box(box, Rect2(0, size.y - height, size.x, height))
		if bar.aim == index and not disabled:
			var ring := StyleBoxFlat.new()
			ring.draw_center = false
			ring.border_color = FACE_ON
			ring.set_border_width_all(2)
			ring.set_corner_radius_all(3)
			draw_style_box(ring, Rect2(-2, size.y - height - 4, size.x + 4, height + 8))


## 칸 막대 오른쪽 숫자 창: 평소엔 LED 숫자, 누르면 입력 상태(테두리에 LED 불 + 입력 줄).
## Enter · 다른 곳 누르기 = 적용(범위 · 단계에 맞춤), Esc = 취소. 글자 입력은 투명한 LineEdit 가 받고 그림은 LED 로 그린다.
## LineEdit 라서 다트 포인터는 "입력칸"으로 보고 바로 동작한다(던지지 않는다).
class LedEntry extends Control:
	var bar: LevelBar
	var _edit: LineEdit
	var _hovered: bool = false
	var _cancel: bool = false

	func _init(owner_bar: LevelBar) -> void:
		bar = owner_bar
		custom_minimum_size = Vector2(Kit.window_width(bar.cells), 44)
		_edit = LineEdit.new()
		_edit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_edit.max_length = bar.cells + 2
		_edit.context_menu_enabled = false
		_edit.select_all_on_focus = true
		_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
		_edit.add_theme_font_override("font", Style.font("sign"))
		for name in ["font_color", "font_selected_color", "caret_color", "selection_color", "font_placeholder_color"]:
			_edit.add_theme_color_override(name, Color(0, 0, 0, 0))
		for state in ["normal", "focus", "read_only"]:
			_edit.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		_edit.focus_entered.connect(func() -> void:
			_edit.text = bar.text_for(bar.value)
			_edit.select_all()
			queue_redraw())
		_edit.focus_exited.connect(_commit)
		_edit.text_submitted.connect(func(_t: String) -> void: _edit.release_focus())
		_edit.text_changed.connect(_filter)
		_edit.mouse_entered.connect(func() -> void:
			_hovered = true
			queue_redraw())
		_edit.mouse_exited.connect(func() -> void:
			_hovered = false
			queue_redraw())
		add_child(_edit)

	func set_locked(state: bool) -> void:
		_edit.editable = not state
		_edit.mouse_filter = Control.MOUSE_FILTER_IGNORE if state else Control.MOUSE_FILTER_STOP

	func _input(event: InputEvent) -> void:
		# 설정 창도 Esc 로 닫히므로, 입력 중일 때는 여기서 먼저 받아 입력만 취소한다.
		if _edit.has_focus() and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_cancel = true
			_edit.release_focus()
			get_viewport().set_input_as_handled()

	## 숫자와 소수점만 남긴다.
	func _filter(typed: String) -> void:
		var clean := ""
		for ch in typed:
			if ch.is_valid_int() or (ch == "." and not clean.contains(".")):
				clean += ch
		if clean != typed:
			_edit.text = clean
			_edit.caret_column = clean.length()
		queue_redraw()

	func _commit() -> void:
		if not _cancel and _edit.text.is_valid_float():
			bar.set_value(_edit.text.to_float())
		_cancel = false
		queue_redraw()

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		var editing := _edit.has_focus()
		if not Look.neon():
			if editing:
				Look.draw_number(self, rect, _edit.text, false, false, true)
				draw_rect(Rect2(size.x - 12, (size.y - 26) * 0.5, 2.5, 26), Look.text_color("accent"))
			elif bar.aim >= 0:
				Look.draw_number(self, rect, bar.text_for(bar.cell_value(bar.aim)), false, true, false)
			else:
				Look.draw_number(self, rect, bar.text_for(bar.value), false, false, _hovered)
			return
		if editing:
			Kit.draw_led_window(self, rect, _edit.text, bar.cells, 26.0)
		elif bar.aim >= 0:
			# 다트가 겨눈 칸의 값을 흐리게 미리 보인다.
			Kit.draw_led_window(self, rect, "", bar.cells, 26.0)
			var right := Vector2(rect.end.x - 10, (size.y - 26.0) * 0.5)
			ScoreDisplay.draw_cells(self, bar.text_for(bar.cell_value(bar.aim)), right, 26.0, bar.cells, Color(LED, 0.45), Color(0, 0, 0, 0))
		else:
			Kit.draw_led_window(self, rect, bar.text_for(bar.value), bar.cells, 26.0)
		if editing or _hovered:
			var ring := StyleBoxFlat.new()
			ring.draw_center = false
			ring.border_color = LED if editing else Color(FACE_OFF, 0.9)
			ring.set_border_width_all(2)
			ring.set_corner_radius_all(7)
			if editing:
				ring.shadow_color = Color(LED, 0.35)
				ring.shadow_size = 8
			draw_style_box(ring, rect)
		if editing:
			# 숫자 창은 오른쪽 정렬이라 입력 줄은 마지막 숫자 바로 오른쪽.
			draw_rect(Rect2(size.x - 8, (size.y - 28) * 0.5, 2.5, 28), FACE_ON)


## 숫자 칸 고르기(값이 몇 개뿐인 숫자: 최대 인원 2~4 · 연습 상대 봇 0~3 · 취기 0~3).
## LED 숫자 창을 한 칸씩 나눈 버튼 줄 — 고른 칸만 LED 가 켜지고 테두리에 불. unavailable 칸은 흐리게 잠근다.
class NumberPick extends HBoxContainer:
	var value: int
	var locked: bool = false:
		set(state):
			locked = state
			modulate.a = 0.45 if state else 1.0
			for tile in _tiles:
				tile.disabled = state or _unavailable.has(tile.number)
	var _tiles: Array[NumberTile] = []
	var _unavailable: Array = []
	var _action: Callable

	func _init(numbers: Array, start: int, action: Callable, unavailable: Array = []) -> void:
		value = start
		_action = action
		_unavailable = unavailable
		add_theme_constant_override("separation", 10)
		for number in numbers:
			var tile := NumberTile.new(self, int(number))
			tile.disabled = unavailable.has(int(number))
			_tiles.append(tile)
			add_child(tile)

	func pick(number: int) -> void:
		if number == value:
			return
		value = number
		for tile in _tiles:
			tile.queue_redraw()
		_action.call(number)


class NumberTile extends BaseButton:
	var owner_pick: NumberPick
	var number: int

	func _init(pick_row: NumberPick, shown: int) -> void:
		owner_pick = pick_row
		number = shown
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(Kit.window_width(1) + 6.0, 44)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pressed.connect(func() -> void: owner_pick.pick(number))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		var on := owner_pick.value == number
		if not Look.neon():
			modulate.a = 0.45 if disabled else 1.0
			Look.draw_number(self, rect, str(number), on, false, is_hovered() and not disabled)
			return
		Kit.draw_led_window(self, rect, "", 1, 26.0)
		var digit := LED if on else (LED_OFF if disabled else TILE_DIGIT)
		# 꺼진 8 자(유령)는 창이 이미 그렸다 → 같은 자리에 숫자만 얹는다.
		ScoreDisplay.draw_cells(self, str(number), Vector2(rect.end.x - 10, (size.y - 26.0) * 0.5), 26.0, 1, digit, Color(0, 0, 0, 0))
		if on or (is_hovered() and not disabled):
			var ring := StyleBoxFlat.new()
			ring.draw_center = false
			ring.border_color = LED if on else Color(FACE_OFF, 0.9)
			ring.set_border_width_all(2)
			ring.set_corner_radius_all(7)
			if on:
				ring.shadow_color = Color(LED, 0.3)
				ring.shadow_size = 6
			draw_style_box(ring, rect)


## 줄 이름 옆 "?" + 다트를 올리면 뜨는 설명 창(2026-12-14 사용자 "이름이 무슨 뜻인지 헷갈린다 → 물음표에 올리면 알려 주는 창").
## 이름 글자에 올려도 뜬다(다트 끝으로 작은 원을 맞히기 어렵다). 누를 것이 아니라 버튼이 아니다 → 다트 포인터는 빈 곳으로 본다.
## 물음표 아래 끝은 글자 밑줄(baseline)에 맞춘다(사용자 "글자 상단 말고 밑 높이에").
## 설명 창은 스크롤 칸에 잘리지 않게 host(설정 창 바탕 — 같은 CanvasLayer)에 붙인다.
class HelpMark extends Control:
	const RADIUS := 11.0
	## 다트가 스쳐 지나갈 때 번쩍이지 않게 이만큼(초) 머물러야 뜬다.
	const DELAY := 0.25
	const GAP := 8.0
	var title: String
	var lines: Array[String] = []
	var _label: Label
	## 줄 이름 칸 원래 폭. 이름 + "?" 가 더 길면 그만큼만 늘린다(옆 조작 부품과 안 겹치게).
	var _base_width: float = 0.0
	var _host: Control
	var _tip: PanelContainer
	var _hovers: int = 0
	var _wait: float = 0.0
	var _lit: bool = false

	func _init(name: String, text_lines: Array, host: Control) -> void:
		title = name
		lines.assign(text_lines)
		_host = host
		custom_minimum_size = Vector2.ONE * RADIUS * 2.0
		size = custom_minimum_size
		_watch(self)
		set_process(false)

	## 줄 이름 글자 뒤에 붙는다. 글자에 올려도 설명 창이 뜬다.
	func attach(label: Label) -> void:
		_label = label
		_base_width = label.custom_minimum_size.x
		label.add_child(self)
		_watch(label)
		label.resized.connect(_place)
		_place.call_deferred()

	func _place() -> void:
		var font := _label.get_theme_font("font")
		var font_size := _label.get_theme_font_size("font_size")
		var width := font.get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var baseline := (_label.size.y - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)
		position = Vector2(width + GAP, baseline - size.y + 1.0)
		var needed := width + GAP + size.x + GAP
		if needed > _label.custom_minimum_size.x or _label.custom_minimum_size.x > maxf(_base_width, needed):
			_label.custom_minimum_size.x = maxf(_base_width, needed)

	## 들어오고 나가기를 센다: 글자 → 물음표로 옮겨 가도 창이 꺼졌다 켜지지 않는다(판단은 _process 에서 한 번).
	## PASS 라 휠 스크롤은 설정 창 스크롤로 그대로 간다.
	func _watch(area: Control) -> void:
		area.mouse_filter = Control.MOUSE_FILTER_PASS
		area.mouse_entered.connect(func() -> void:
			_hovers += 1
			set_process(true))
		area.mouse_exited.connect(func() -> void:
			_hovers = maxi(0, _hovers - 1)
			set_process(true))

	func _process(delta: float) -> void:
		var on := _hovers > 0 and is_visible_in_tree()
		_wait = _wait + delta if on else 0.0
		_set_lit(on)
		if on and _wait >= DELAY:
			_show_tip()
		elif not on:
			if _tip != null:
				_tip.visible = false
			set_process(false)

	## 올린 동안 물음표와 이름 글자에 불을 켠다.
	func _set_lit(on: bool) -> void:
		if on == _lit:
			return
		_lit = on
		if _label != null:
			if Look.neon():
				_label.add_theme_color_override("font_color", FACE_ON if on else ROW_TEXT)
			else:
				_label.add_theme_color_override("font_color", Look.text_color("accent") if on else Look.text_color("row"))
		queue_redraw()

	func _show_tip() -> void:
		if _tip == null:
			_tip = PanelContainer.new()
			var glass := StyleBoxFlat.new()
			glass.bg_color = Color("0a0806", 0.96)
			glass.border_color = Color("54422e")
			glass.set_border_width_all(2)
			glass.set_corner_radius_all(8)
			glass.shadow_color = Color(0, 0, 0, 0.5)
			glass.shadow_size = 10
			glass.shadow_offset = Vector2(0, 4)
			glass.content_margin_left = 18
			glass.content_margin_right = 18
			glass.content_margin_top = 12
			glass.content_margin_bottom = 14
			_tip.add_theme_stylebox_override("panel", glass if Look.neon() else Look.tip_box())
			_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_tip.z_index = 50
			_tip.visible = false
			var column := VBoxContainer.new()
			column.mouse_filter = Control.MOUSE_FILTER_IGNORE
			column.add_theme_constant_override("separation", 4)
			_tip.add_child(column)
			var tip_title := Kit.label(column, title, 20, LED)
			var tip_lines: Array[Label] = []
			for line in lines:
				tip_lines.append(Kit.label(column, line, 20, ROW_TEXT))
			if not Look.neon():
				# 설명 창 바탕이 밝은 모양(스티커 종이)도 있어 글자 테두리 · 그림자를 걷고 창 색에 맞춘다.
				var colors := Look.tip_colors()
				var items: Array[Label] = [tip_title]
				items.append_array(tip_lines)
				for item: Label in items:
					item.add_theme_constant_override("outline_size", 0)
					item.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
					item.add_theme_color_override("font_color", colors[0] if item == tip_title else colors[1])
			_host.add_child(_tip)
		if _tip.visible:
			return
		_tip.visible = true
		_tip.reset_size()
		_move_tip()
		# 처음 만든 창은 다음 프레임에야 크기가 정해진다 → 한 번 더 맞춘다.
		_move_tip.call_deferred()

	## 물음표 오른쪽 · 세로 가운데. 화면 밖으로 나가지 않게 화면 안으로 밀어 넣는다(host 는 크기가 0 일 수 있다).
	func _move_tip() -> void:
		if _tip == null or not is_instance_valid(_tip):
			return
		var mark := get_global_rect()
		var at := Vector2(mark.end.x + 14.0, mark.get_center().y - _tip.size.y * 0.5)
		var bounds := get_viewport().get_visible_rect()
		at.x = minf(at.x, bounds.end.x - _tip.size.x - 8.0)
		at.y = clampf(at.y, bounds.position.y + 8.0, bounds.end.y - _tip.size.y - 8.0)
		_tip.global_position = at

	func _exit_tree() -> void:
		if _tip != null and is_instance_valid(_tip):
			_tip.queue_free()
			_tip = null

	func _draw() -> void:
		var lit := _lit
		var c := size * 0.5
		if not Look.neon():
			Look.draw_help(self, c, RADIUS, lit)
			return
		if lit:
			draw_texture_rect(Kit.glow_dot(), Rect2(c - Vector2.ONE * RADIUS * 2.4, Vector2.ONE * RADIUS * 4.8), false, Color(GLOW, 0.35))
		draw_circle(c, RADIUS, Color(0, 0, 0, 0.35), true, -1, true)
		draw_arc(c, RADIUS - 1.0, 0.0, TAU, 40, FACE_ON if lit else Color(MUTED, 0.9), 1.6, true)
		var font: Font = Style.font("sign")
		var font_size := 16
		var text_size := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		draw_string(font, c + Vector2(-text_size.x * 0.5, font.get_ascent(font_size) * 0.5 - 1.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, FACE_ON if lit else MUTED)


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


## 확인 버튼(적용 · 입장 · 참가) = 작은 다트판(2026-12-14 사용자 "클릭하면 다트가 날아가 다트판에 꽂히게").
## 2026-12-12 가운데 불만 그린 과녁 → 2026-12-14 잠깐 앞을 향한 다트 → 다트판. 다트 포인터(ui/dart_cursor.gd)가 날아가 판에 꽂히는 순간
## "탁" 소리와 함께 불(이너 불)에 불이 들어오고 잠깐 뒤 동작한다. 옆 낱말을 눌러도 다트는 판 가운데로 날아간다(attach).
## 마우스를 올리면 철사에 불이 살짝 들어온다. 그림 파일 없이 그린다(펍 과녁과 같은 색 · 8칸 · 더블 · 트리플 · 불).
class BullButton extends BaseButton:
	const FIRE_AT := 0.3
	## 칸 수: 진짜 판의 20칸은 이 크기에서 잘게 부서져 보여 8칸으로 단순하게(2026-12-14 사용자 "8등분 정도로").
	const SEGMENTS := 8
	## 칸 색: 진짜 다트판처럼 또렷하게(2026-12-14 사용자 "색이 흐려 보인다" → 탁한 황토 · 갈색 철사를 걷었다).
	const DARK := Color("141414")
	const LIGHT := Color("f3e6c6")
	const RED := Color("d23a2e")
	const RED_LIT := Color("ff6a4a")
	const GREEN := Color("16924f")
	const GREEN_LIT := Color("3fd27e")
	## 숫자 테(검정) · 은색 철사. (바깥 은색 테두리 · 위쪽 반사는 사용자 "흰색 지워"로 뺐다.)
	const BACK := Color("0b0b0b")
	const WIRE := Color(0.78, 0.8, 0.82, 0.55)
	## 바깥에서 안쪽으로 고리 반지름(판 반지름 대비): 숫자 테 · 더블 · 싱글 · 트리플 · 싱글 · 아우터 불 · 이너 불.
	const RIM := 0.8
	const DOUBLE_IN := 0.71
	const TREBLE_OUT := 0.5
	const TREBLE_IN := 0.41
	const OUTER_BULL := 0.14
	const INNER_BULL := 0.06
	## 칸을 한 칸 폭의 이만큼 돌린다(0 = 칸 경계가 위아래, 0.5 = 맨 위 칸이 가운데). 사용자 "회전을 20% 만".
	const TURN := 0.2
	var action: Callable
	## 옆 낱말(적용 · 입장 · 참가) — 마우스를 올리면 같이 켠다.
	var word: LitButton
	var radius: float
	var _anim: float = -1.0
	var _fired: bool = false
	var _hover: float = 0.0

	func _init(on_press: Callable, size_px: float = 50.0) -> void:
		focus_mode = Control.FOCUS_NONE
		action = on_press
		radius = size_px
		custom_minimum_size = Vector2.ONE * (radius * 2.0 + 16.0)
		# 다트가 꽂히면 판이 스스로 불을 켠다 → 포인터의 흰 빛 퍼짐은 그리지 않는다(ui/dart_cursor.gd _impact).
		set_meta("lights_on_hit", true)
		pressed.connect(_press)

	## 옆 낱말을 붙인다: 낱말을 눌러도 판을 누른 것과 같다. 다트 포인터는 낱말을 맞혀도 이 판 가운데로 던진다(meta "dart_board").
	func attach(label: LitButton) -> void:
		word = label
		label.set_meta("dart_board", self)
		label.pressed.connect(func() -> void:
			if not disabled: pressed.emit())

	## 판 몸통 칸(이 노드 기준). 줄 높이에 가운데를 맞출 때 쓴다.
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
		var tone := Color(0.5, 0.5, 0.5) if disabled else Color.WHITE
		if lit > 0.0 or _hover > 0.0:
			draw_texture_rect(Kit.glow_dot(), Rect2(c - Vector2.ONE * r * 1.9, Vector2.ONE * r * 3.8), false, Color(1.0, 0.4, 0.22, 0.5 * lit + 0.18 * _hover))
		draw_circle(c + Vector2(0, 5), r + 1.0, Color(0, 0, 0, 0.55), true, -1, true)
		draw_circle(c, r, BACK * tone, true, -1, true)
		var red := RED.lerp(RED_LIT, lit * 0.5) * tone
		var green := GREEN.lerp(GREEN_LIT, lit * 0.5) * tone
		var step := TAU / SEGMENTS
		for i in SEGMENTS:
			var from := -PI * 0.5 - step * TURN + i * step
			var even := i % 2 == 0
			_ring_piece(c, r * DOUBLE_IN, r * RIM, from, step, red if even else green)
			_ring_piece(c, r * TREBLE_OUT, r * DOUBLE_IN, from, step, (DARK if even else LIGHT) * tone)
			_ring_piece(c, r * TREBLE_IN, r * TREBLE_OUT, from, step, red if even else green)
			_ring_piece(c, r * OUTER_BULL, r * TREBLE_IN, from, step, (DARK if even else LIGHT) * tone)
		draw_circle(c, r * OUTER_BULL, GREEN.lerp(GREEN_LIT, maxf(_hover * 0.4, lit)) * tone, true, -1, true)
		draw_circle(c, r * INNER_BULL, RED.lerp(RED_LIT, maxf(_hover * 0.5, lit)) * tone, true, -1, true)
		# 은색 철사: 고리 · 칸 경계(가늘게). 올리면 금빛으로.
		var wire := WIRE.lerp(Color(EDGE_ON, 0.9), maxf(_hover, lit) * 0.7)
		for ratio in [RIM, DOUBLE_IN, TREBLE_OUT, TREBLE_IN, OUTER_BULL]:
			draw_arc(c, r * ratio, 0.0, TAU, 64, wire, 1.0, true)
		for i in SEGMENTS:
			var angle := -PI * 0.5 - step * TURN + i * step
			draw_line(c + Vector2.from_angle(angle) * r * OUTER_BULL, c + Vector2.from_angle(angle) * r * RIM, wire, 0.8, true)

	## 고리 한 조각(안 반지름 ~ 바깥 반지름, from 에서 span 만큼). 면으로 채우고 가장자리는 위에 그리는 가는 철사가 덮는다.
	## (두꺼운 호 draw_arc 는 화면 배율이 바뀌면 칸 이음매 끝에 밝은 꼬리가 삐져나왔다 — 2026-12-14 사용자 표시.)
	func _ring_piece(c: Vector2, inner: float, outer: float, from: float, span: float, color: Color) -> void:
		var points := PackedVector2Array()
		var steps := 8
		for k in steps + 1:
			points.append(c + Vector2.from_angle(from + span * k / steps) * outer)
		for k in steps + 1:
			points.append(c + Vector2.from_angle(from + span * (steps - k) / steps) * inner)
		draw_colored_polygon(points, color)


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
