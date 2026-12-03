extends Control
## [2026-12-04 요청 ⑧ 베타 잠금] 잠긴 선택 칸(클래식 모드 · 네온 오락실 맵) 위에 덮는 막.
## 어두운 막 + 칸을 X 자로 가로지르는 사슬 두 줄 + 가운데 놋쇠 자물쇠 + "베타 잠금" 글자. 그림 파일 없이 코드로 그린다.
##
## 쓰는 법: LockCover.cover(칸) — 칸(Button)을 누를 수 없게(disabled) 하고 이 막을 자식으로 덮는다.
## 막이 마우스를 받아(STOP) 아래 칸이 눌리지 않고, 올리면 안내 글(tooltip)이 뜬다.
## 잠금 목록은 RoomSettings.LOCKED_PRESETS · LOCKED_THEMES 한 곳에서 온다.

const Style = preload("res://ui/lounge_style.gd")

## 막 색(검정에 가까운 갈색, 반투명) · 모서리 둥글기(px) — 칸(ChoiceButton) 모서리와 비슷하게.
const SHADE := Color(0.035, 0.03, 0.03, 0.62)
const CORNER: float = 12.0
## 사슬 고리: 길이·폭·두께(px)와 색(쇠 · 그림자 · 반짝임).
const LINK_LENGTH: float = 22.0
const LINK_WIDTH: float = 12.0
const LINK_THICK: float = 3.4
const STEEL := Color("a9adb3")
const STEEL_DARK := Color("3b3f45")
const STEEL_SHINE := Color("eef1f4")
## 자물쇠: 몸통 크기(px)와 놋쇠 색.
const LOCK_SIZE := Vector2(40, 32)
const BRASS := Color("d6a84f")
const BRASS_DARK := Color("7a5a24")
const TEXT := "베타 잠금"
const TIP := "베타 테스트 동안은 잠겨 있어요. 펍 맵 · 파티/캐주얼 방식으로 즐겨 주세요."


## 칸 하나를 잠근다: 누를 수 없게 하고 막을 덮는다. 돌려주는 값 = 덮은 막.
static func cover(target: Control) -> Control:
	if target is BaseButton:
		(target as BaseButton).disabled = true
		(target as BaseButton).focus_mode = Control.FOCUS_NONE
	var shade: Control = (load("res://ui/lock_cover.gd") as GDScript).new()
	shade.name = "LockCover"
	target.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return shade


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
	tooltip_text = TIP
	resized.connect(queue_redraw)


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	var shade := StyleBoxFlat.new()
	shade.bg_color = SHADE
	shade.set_corner_radius_all(int(CORNER))
	draw_style_box(shade, area)
	# 사슬 두 줄이 X 자로 칸을 묶는다(가장자리에서 조금 안쪽부터).
	var inset := Vector2(10, 8)
	_chain(inset, size - inset)
	_chain(Vector2(size.x - inset.x, inset.y), Vector2(inset.x, size.y - inset.y))
	_padlock(size * 0.5 + Vector2(0, 2))


## from → to 를 따라 고리를 번갈아(누운 고리 · 세운 고리) 잇는다.
func _chain(from: Vector2, to: Vector2) -> void:
	var along: Vector2 = to - from
	var length: float = along.length()
	if length < 1.0:
		return
	var direction: Vector2 = along / length
	var step: float = LINK_LENGTH * 0.72
	var count: int = int(length / step)
	var start: Vector2 = from + direction * (length - step * count) * 0.5
	for index in range(count + 1):
		var center: Vector2 = start + direction * step * index
		_link(center, direction, index % 2 == 1)


## 고리 하나: 가로로 누운 고리는 납작한 고리 테, 세운 고리는 옆에서 본 막대처럼 그린다.
func _link(center: Vector2, direction: Vector2, edge_on: bool) -> void:
	var angle: float = direction.angle()
	draw_set_transform(center, angle)
	if edge_on:
		var bar := Rect2(-LINK_LENGTH * 0.5, -LINK_THICK * 0.75, LINK_LENGTH, LINK_THICK * 1.5)
		draw_rect(bar.grow(1.2), STEEL_DARK)
		draw_rect(bar, STEEL)
		draw_line(Vector2(-LINK_LENGTH * 0.42, -LINK_THICK * 0.35), Vector2(LINK_LENGTH * 0.42, -LINK_THICK * 0.35), STEEL_SHINE, 1.0)
	else:
		var ring := _ellipse(Vector2(LINK_LENGTH * 0.5, LINK_WIDTH * 0.5), 18)
		draw_polyline(ring, STEEL_DARK, LINK_THICK + 2.2, true)
		draw_polyline(ring, STEEL, LINK_THICK, true)
		draw_arc(Vector2.ZERO, LINK_WIDTH * 0.32, PI * 1.1, PI * 1.6, 6, STEEL_SHINE, 1.0, true)
	draw_set_transform(Vector2.ZERO)


static func _ellipse(radius: Vector2, steps: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(steps + 1):
		var t: float = TAU * index / steps
		points.append(Vector2(cos(t) * radius.x, sin(t) * radius.y))
	return points


## 가운데 놋쇠 자물쇠 + 열쇠 구멍 + 아래 "베타 잠금" 글자(어두운 띠 위).
func _padlock(center: Vector2) -> void:
	var body := Rect2(center - LOCK_SIZE * 0.5 + Vector2(0, 6), LOCK_SIZE)
	# 고리(쇠): 몸통 위 반원.
	var shackle_center: Vector2 = Vector2(center.x, body.position.y + 1)
	draw_arc(shackle_center, LOCK_SIZE.x * 0.3, PI, TAU, 16, STEEL_DARK, 8.0, true)
	draw_arc(shackle_center, LOCK_SIZE.x * 0.3, PI, TAU, 16, STEEL, 5.0, true)
	var box := StyleBoxFlat.new()
	box.bg_color = BRASS
	box.border_color = BRASS_DARK
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_size = 4
	draw_style_box(box, body)
	draw_line(body.position + Vector2(6, 5), body.position + Vector2(body.size.x - 6, 5), Color(1, 0.93, 0.7, 0.7), 2.0)
	var hole: Vector2 = body.get_center() + Vector2(0, -2)
	draw_circle(hole, 4.2, Color("2a1d0c"))
	draw_colored_polygon(PackedVector2Array([hole + Vector2(-2.4, 1), hole + Vector2(2.4, 1), hole + Vector2(3.4, 10), hole + Vector2(-3.4, 10)]), Color("2a1d0c"))
	# 글자: 자물쇠 오른쪽(칸이 낮으면 아래 대신 옆에 둔다).
	var font: Font = Style.font("heading")
	var font_size: int = 18
	var text_size: Vector2 = font.get_string_size(TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var at := Vector2(body.end.x + 12, body.get_center().y + text_size.y * 0.32)
	var plate := Rect2(at + Vector2(-6, -text_size.y * 0.82), text_size + Vector2(12, 6))
	var tag := StyleBoxFlat.new()
	tag.bg_color = Color(0.05, 0.04, 0.03, 0.85)
	tag.border_color = Color(BRASS, 0.8)
	tag.set_border_width_all(1)
	tag.set_corner_radius_all(5)
	draw_style_box(tag, plate)
	draw_string(font, at, TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("f3e2b4"))
