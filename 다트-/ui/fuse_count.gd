extends CanvasLayer
## 강제 발사 타이머 카드(2026-12-19): 조준점 아래에 3 · 2 · 1 과 타들어 가는 심지를 크게 보인다. 던지는 본인 화면에만.
## 남들은 던지는 사람 머리 옆의 숫자(art/characters/card_gear.gd count)로 본다. 시간은 방장 값(MatchController.fuse_left)이다.

const Style = preload("res://ui/lounge_style.gd")
const Preferences = preload("res://ui/player_preferences.gd")

const INK := Color("2e1b10")
const COLORS: Array[Color] = [Color("ff4a30"), Color("ffb52e"), Color("fff3d6")]
const FUSE_SECONDS: float = 3.0
## 숫자 크기 · 조준점에서 숫자까지 · 심지 길이(화면 높이의 비율).
const DIGIT: float = 0.13
const BELOW: float = 0.185
const CORD: float = 0.24

var _face: Control
var _left: float = -1.0


func _ready() -> void:
	layer = 11
	visible = false
	_face = Control.new()
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	add_child(_face)


## 매 프레임. left = 남은 시간(초), 없으면 −1.
func show_left(left: float) -> void:
	_left = left
	visible = left >= 0.0 and left <= FUSE_SECONDS
	if visible: _face.queue_redraw()


func _draw_face() -> void:
	var area: Vector2 = _face.size
	var left: float = minf(_left, FUSE_SECONDS)
	var shown: int = clampi(ceili(left), 1, 3)
	var since: float = (shown - left) if _left < FUSE_SECONDS else 1.0
	var pop: float = 1.0 + (0.0 if Preferences.reduced_motion else 0.5) * exp(-since * 8.0)
	var now: float = Time.get_ticks_msec() / 1000.0
	var center := Vector2(area.x * 0.5, area.y * (0.5 + BELOW))
	var color: Color = COLORS[shown - 1]
	# 심지: 남은 만큼만 줄이 있고 끝에서 불꽃이 튄다.
	var long: float = area.y * CORD
	var start := Vector2(center.x - long * 0.5, center.y + area.y * 0.064)
	var points := PackedVector2Array()
	var part: float = clampf(left / FUSE_SECONDS, 0.0, 1.0)
	for k in range(25):
		var u: float = part * k / 24.0
		points.append(start + Vector2(u * long, sin(u * 11.0) * area.y * 0.006))
	_face.draw_polyline(points, INK, area.y * 0.013, true)
	_face.draw_polyline(points, Color("f0dcb4"), area.y * 0.006, true)
	var tip: Vector2 = points[-1]
	for ring: Array in [[0.026, "ff7a1a"], [0.017, "ffd23e"], [0.008, "fff6cf"]]:
		var star := PackedVector2Array()
		for k in range(16):
			var reach: float = area.y * float(ring[0]) * (1.0 if k % 2 == 0 else 0.45) * (0.85 + 0.25 * sin(now * 41.0 + k * 2.3))
			star.append(tip + Vector2.from_angle(TAU * k / 16.0 + now * 5.0) * reach)
		_face.draw_colored_polygon(star, Color(str(ring[1])))
	# 숫자.
	var font: Font = Style.font("heading")
	var size: int = roundi(area.y * DIGIT)
	var text: String = str(shown)
	var box: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var shake: float = 0.0 if Preferences.reduced_motion else sin(now * 45.0) * (0.05 if shown == 1 else 0.015)
	_face.draw_set_transform(center, shake, Vector2.ONE * pop)
	var at := Vector2(-box.x * 0.5, size * 0.28)
	_face.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, roundi(size * 0.2), INK)
	_face.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	_face.draw_set_transform(Vector2.ZERO)
