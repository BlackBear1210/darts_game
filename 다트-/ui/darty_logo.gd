extends Control
## DARTY 제목 로고(코드로 그리는 임시안). 디자인 요청서의 로고 이미지가 art/ui/logo_darty.png 로 들어오면 그 그림을 쓴다.
##
## [모양 · 2026-11-28 차분한 라운지 톤] 미색(파치먼트) D·A·R + 테라코타 T·Y, 얇은 브론즈 외곽선,
## 아래로 보이는 두께는 검정 대신 따뜻한 브론즈 갈색(인쇄된 나무 간판처럼). 기울기·흔들림도 줄였다.
## (예전: 글자마다 원색 다섯 가지 + 굵은 잉크 외곽선의 "스티커" 로고.)
## 처음 뜰 때 글자가 하나씩 올라오고, 마지막에 다트 한 발이 Y 에 꽂힌다. 아래 띠(버건디 리본)에는 게임 문구를 적는다.

const Style = preload("res://ui/lounge_style.gd")
const LOGO_IMAGE := "res://art/ui/logo_darty.png"
const LETTERS := "DARTY"
const COLORS: Array[Color] = [Color("efe8d8"), Color("efe8d8"), Color("efe8d8"), Color("e2a07a"), Color("d4876c")]
## 글자마다 아주 살짝 다른 기울기(라디안). 예전(±0.07)보다 얌전하게.
const TILTS: Array[float] = [-0.025, 0.015, -0.01, 0.02, -0.015]
const FONT_SIZE: int = 168
## 아래로 보이는 두께(px)와 그 색(위 = 밝은 브론즈, 아래 = 짙은 갈색), 얇은 외곽선 색.
const DEPTH: int = 10
const DEPTH_TOP := Color("8a6d45")
const DEPTH_BOTTOM := Color("3b2c20")
const EDGE := Color("3b2c20")
## 문구 띠(버건디 리본)와 그 안쪽 얇은 금선.
const RIBBON := Color("8c3a3c")
const RIBBON_LINE := Color("cfa55b")

var tagline: String = ""
var _age: float = 0.0
var _image: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(760, 300)
	if ResourceLoader.exists(LOGO_IMAGE):
		_image = load(LOGO_IMAGE) as Texture2D


## 처음부터 다시 튀어 오르게 한다(로비로 돌아올 때).
func replay() -> void:
	_age = 0.0


## 등장 없이 다 뜬 모습으로 둔다. 로딩창(ui/loading_screen.gd)은 뜨자마자 화면이 멈출 수 있어 튀어 오르다 멈춘 모습을 보이지 않는다.
func settle() -> void:
	_age = 10.0


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()


func _draw() -> void:
	var center_x := size.x * 0.5
	if _image != null:
		# [2026-12-11 섞은 안] 사용자가 고른 로고 A(3D 로 찍은 칠한 블록 글자, art/ui/logo_darty.png). 처음 뜰 때 살짝 커지며 나타난다.
		var fit := minf(size.x / _image.get_width(), (size.y - 70.0) / _image.get_height())
		var extent := Vector2(_image.get_size()) * fit
		var t: float = clampf(_age / 0.45, 0.0, 1.0)
		var grow: float = lerpf(0.9, 1.0, ease(t, 0.35))
		var shown := extent * grow
		var top_left := Vector2(center_x - shown.x * 0.5, (extent.y - shown.y) * 0.5)
		draw_texture_rect(_image, Rect2(top_left, shown), false, Color(1, 1, 1, ease(t, 0.5)))
	else:
		_draw_letters(center_x)
	# [2026-12-04 사용자 "문구를 지웠는데 아래 깃발 같은 게 남아 있다"] 문구(tagline)를 비우면 띠도 그리지 않는다.
	# 빈 띠만 로고 아래에 버건디 평행사변형으로 남아 있었다(2026-11-30 a309db5 가 문구만 지웠다).
	if not tagline.is_empty():
		_draw_ribbon(Vector2(center_x, size.y - 42.0))


func _draw_letters(center_x: float) -> void:
	var font: Font = Style.font("logo")
	var widths: Array[float] = []
	var total: float = 0.0
	for letter in LETTERS:
		var width := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 8.0
		widths.append(width)
		total += width
	var x := center_x - total * 0.5
	var baseline: float = FONT_SIZE * 0.95
	for index in range(LETTERS.length()):
		# 등장: 글자마다 0.07초씩 늦게 튀어 오른다(1.15배까지 갔다가 1배로).
		var t: float = clampf((_age - index * 0.07) / 0.35, 0.0, 1.0)
		var pop: float = 1.0 + sin(t * PI) * 0.18 if t < 1.0 else 1.0
		var grow: float = ease(t, 0.4) * pop
		var bob: float = sin(_age * 1.6 + index * 0.9) * 1.2
		var origin := Vector2(x + widths[index] * 0.5, baseline + bob)
		draw_set_transform(origin, TILTS[index], Vector2.ONE * grow)
		var offset := Vector2(-widths[index] * 0.5 + 4.0, 0.0)
		var letter: String = LETTERS[index]
		# 부드러운 바닥 그림자 → 두께(브론즈에서 짙은 갈색으로) → 얇은 외곽선 → 글자 면.
		draw_string_outline(font, offset + Vector2(0, DEPTH + 6), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 14, Color(Style.INK, 0.35))
		for depth in range(DEPTH, 0, -2):
			var shade: Color = DEPTH_TOP.lerp(DEPTH_BOTTOM, float(depth) / DEPTH)
			draw_string_outline(font, offset + Vector2(0, depth), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 8, shade)
			draw_string(font, offset + Vector2(0, depth), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, shade)
		draw_string_outline(font, offset, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 8, EDGE)
		draw_string(font, offset, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COLORS[index])
		x += widths[index]
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 마지막 글자(Y)에 다트 한 발이 꽂힌다. 꽂힌 순간 꼬리가 떨린다.
	var hit_time: float = 0.75
	if _age > hit_time - 0.12:
		var flight: float = clampf((_age - (hit_time - 0.12)) / 0.12, 0.0, 1.0)
		var tip := Vector2(center_x + total * 0.5 - widths[4] * 0.32, baseline - FONT_SIZE * 0.55)
		var wobble: float = sin((_age - hit_time) * 40.0) * exp(-(_age - hit_time) * 5.0) * 0.12 if _age > hit_time else 0.0
		# 꼬리가 오른쪽 위를 향한다 → 화면 오른쪽 위에서 날아와 Y 에 꽂힌다.
		var angle: float = -0.75 + wobble
		var start := tip + Vector2.from_angle(angle) * 260.0
		draw_dart(self, start.lerp(tip, flight), angle)


## 2D 다트 한 개(촉 끝 = at, angle = 촉이 향하는 반대쪽, 즉 꼬리 방향, 길이 약 168px × size). 로고와 같은 얇은 갈색 외곽선.
## 로딩창(ui/loading_screen.gd)의 과녁에 꽂히는 다트도 이것으로 그린다. 그린 뒤 canvas 의 그리기 변환은 원래대로(없음) 돌린다.
static func draw_dart(canvas: CanvasItem, at: Vector2, angle: float, size: float = 1.0) -> void:
	canvas.draw_set_transform(at, angle, Vector2.ONE * size)
	var ink := EDGE
	# 촉
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(28, -4), Vector2(28, 4)]), Color("d8dde3"))
	canvas.draw_polyline(PackedVector2Array([Vector2(0, 0), Vector2(28, -4), Vector2(28, 4), Vector2(0, 0)]), ink, 3.0, true)
	# 배럴(금색)
	canvas.draw_rect(Rect2(26, -8, 48, 16), Style.GOLD)
	canvas.draw_rect(Rect2(26, -8, 48, 16), ink, false, 3.0)
	for groove in range(4):
		canvas.draw_line(Vector2(34 + groove * 10, -7), Vector2(34 + groove * 10, 7), Color(ink, 0.6), 2.0)
	# 샤프트
	canvas.draw_rect(Rect2(72, -4, 46, 8), Color("2b2430"))
	# 깃(빨강 + 크림 줄)
	var flight := PackedVector2Array([Vector2(110, 0), Vector2(150, -30), Vector2(168, -30), Vector2(150, 0), Vector2(168, 30), Vector2(150, 30)])
	canvas.draw_colored_polygon(flight, Style.PINK)
	canvas.draw_polyline(PackedVector2Array([Vector2(110, 0), Vector2(150, -30), Vector2(168, -30), Vector2(150, 0), Vector2(168, 30), Vector2(150, 30), Vector2(110, 0)]), ink, 3.0, true)
	canvas.draw_line(Vector2(128, -12), Vector2(152, -22), Style.CREAM, 3.0, true)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 게임 문구 띠: 살짝 기운 버건디 리본 + 안쪽 얇은 금선 + 부드러운 그림자(예전: 토마토색 + 굵은 잉크 테두리).
func _draw_ribbon(center: Vector2) -> void:
	var font: Font = Style.font("heading")
	var font_size := 30
	var text_width: float = font.get_string_size(tagline, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var half := Vector2(text_width * 0.5 + 34.0, 26.0)
	var appear: float = ease(clampf((_age - 0.45) / 0.3, 0.0, 1.0), 0.4)
	draw_set_transform(center, -0.025, Vector2(appear, 1.0))
	var slant := 14.0
	var body := PackedVector2Array([Vector2(-half.x - slant, -half.y), Vector2(half.x + slant, -half.y), Vector2(half.x - slant, half.y), Vector2(-half.x - slant * 2.0, half.y)])
	var shadow := PackedVector2Array()
	for point in body:
		shadow.append(point + Vector2(0, 5))
	draw_colored_polygon(shadow, Color(Style.INK, 0.45))
	draw_colored_polygon(body, RIBBON)
	# 안쪽 금선: 테두리에서 5px 안쪽으로 얇게.
	var inner := PackedVector2Array()
	for point in body:
		inner.append(point * Vector2((half.x - 5.0) / half.x, (half.y - 5.0) / half.y))
	inner.append(inner[0])
	draw_polyline(inner, Color(RIBBON_LINE, 0.7), 1.5, true)
	body.append(body[0])
	draw_polyline(body, RIBBON.darkened(0.35), 1.5, true)
	if appear > 0.6:
		draw_string(font, Vector2(-text_width * 0.5, 13), tagline, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(Style.INK, 0.4))
		draw_string(font, Vector2(-text_width * 0.5, 11), tagline, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Style.CREAM)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
