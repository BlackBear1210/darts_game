extends HBoxContainer
## 카드 설명판의 "마우스 그림 + 자리 기호 + 이름" 한 칸(2026-12-25 사용자 시안 승인).
##   좌클릭 칸 = 겨눈 사람(또는 과녁 · 모두 · 바닥), 우클릭 칸 = 나. 지금 눌러도 카드가 안 나가면 흐리게 보인다.
## [붙이는 법] ClickTarget.make(부모, 우클릭인가) 를 부르고, 바뀔 때마다 show_target() 을 부른다(ui/lounge_hud.gd).

const Style = preload("res://ui/lounge_style.gd")
const Look = preload("res://ui/ui_look.gd")
const EffectIcons = preload("res://ui/effect_icons.gd")

const MOUSE := Vector2(26, 38)
const MOUSE_LINE: float = 2.5
const BADGE_RADIUS: float = 12.0
const NAME_SIZE: int = 22
## 흐린 칸(지금은 안 나감)의 진하기.
const OFF_ALPHA: float = 0.45

## 우클릭 칸인가(마우스 그림에서 칠할 단추).
var right_button: bool = false
## 대상 이름 · 자리 기호 번호(-1 = 기호 없음) · 지금 누르면 카드가 나가는가.
var text: String = ""
var seat: int = -1
var ready_now: bool = true
var _badge: Control
var _name: Label


static func make(parent: Node, right: bool) -> HBoxContainer:
	var item: HBoxContainer = (load("res://ui/click_target.gd") as GDScript).new()
	item.right_button = right
	parent.add_child(item)
	return item


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 9)
	var mouse := Control.new()
	mouse.custom_minimum_size = MOUSE
	mouse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse.draw.connect(func() -> void: _draw_mouse(mouse))
	add_child(mouse)
	_badge = Control.new()
	_badge.custom_minimum_size = Vector2(BADGE_RADIUS * 2.0 + 2.0, MOUSE.y)
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.draw.connect(func() -> void: EffectIcons.draw_seat_badge(_badge, _badge.size * 0.5, maxi(seat, 0), BADGE_RADIUS))
	add_child(_badge)
	_name = Style.hud_label(self, "", NAME_SIZE, Style.CREAM)
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


## name_width = 이름 칸의 가장 긴 너비(px). 넘는 이름은 …로 줄인다(이름은 20자까지 쓸 수 있다).
func show_target(target_name: String, target_seat: int, usable: bool, name_width: float) -> void:
	text = target_name
	ready_now = usable
	modulate.a = 1.0 if usable else OFF_ALPHA
	if seat != target_seat:
		seat = target_seat
		_badge.queue_redraw()
	_badge.visible = seat >= 0
	_name.text = target_name
	var wide: float = _name.get_theme_font("font").get_string_size(tr(target_name), HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x
	_name.custom_minimum_size.x = minf(ceilf(wide) + 2.0, name_width)


## 마우스 그림: 누를 단추만 노란색으로 칠한다.
func _draw_mouse(item: Control) -> void:
	var box := Rect2(Vector2.ZERO, MOUSE).grow(-MOUSE_LINE * 0.5)
	var middle: float = MOUSE.x * 0.5
	var split: float = MOUSE.y * 0.42
	var button := StyleBoxFlat.new()
	button.bg_color = Look.MUSTARD
	button.anti_aliasing = true
	var left: float = middle if right_button else box.position.x
	if right_button: button.corner_radius_top_right = int(middle)
	else: button.corner_radius_top_left = int(middle)
	item.draw_style_box(button, Rect2(left, box.position.y, middle - box.position.x, split - box.position.y))
	var shell := StyleBoxFlat.new()
	shell.draw_center = false
	shell.border_color = Look.PAPER
	shell.set_border_width_all(int(ceilf(MOUSE_LINE)))
	shell.set_corner_radius_all(int(middle))
	item.draw_style_box(shell, Rect2(Vector2.ZERO, MOUSE))
	item.draw_line(Vector2(middle, 1.0), Vector2(middle, split), Look.PAPER, MOUSE_LINE)
	item.draw_line(Vector2(1.0, split), Vector2(MOUSE.x - 1.0, split), Look.PAPER, MOUSE_LINE)
