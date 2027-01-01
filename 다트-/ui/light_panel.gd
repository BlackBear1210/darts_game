extends CanvasLayer
## 조명 창(2026-12-19): 방 조명을 실시간으로 바꿔 보는 작은 창. L 로 열고 닫는다.
## 화면 오른쪽에 떠 있어 방을 가리지 않는다. 창 밖을 누르면 마우스가 시점으로 돌아가 걸어 다니며 볼 수 있고(창은 그대로),
## 그때 L 을 누르면 다시 마우스가 나온다. 값은 바로 저장되고 내 화면에만 걸린다. 계산 = game/table/light_dial.gd.

const Look = preload("res://ui/ui_look.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const LightDial = preload("res://game/table/light_dial.gd")

## 줄: [이름, 왼쪽 끝 값, 오른쪽 끝 값, 왼쪽 끝 말, 오른쪽 끝 말]. 순서 = LightDial.values().
const ROWS: Array = [
	["등 밝기", 0.2, 2.0, "", ""],
	["구석 밝기", 0.0, 2.5, "", ""],
	["빛 색", -1.0, 1.0, "푸르게", "노랗게"],
	["번짐", 0.0, 2.5, "", ""],
]
const WIDTH := 330.0

var dial: LightDial
var _box: PanelContainer
var _bars: Array[Control] = []
var _note: Label
var _compare: bool = false


func _ready() -> void:
	layer = 60
	visible = false
	_box = PanelContainer.new()
	_box.add_theme_stylebox_override("panel", Look.tip_box())
	_box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_box.offset_right = -28
	_box.offset_left = -28
	add_child(_box)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	_box.add_child(body)
	var top := HBoxContainer.new()
	body.add_child(top)
	_text(top, "조명", 28, Look.tip_colors()[0]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(top, "닫기", close)
	for i in range(ROWS.size()):
		var bar := Bar.new(i, ROWS[i])
		bar.moved.connect(_on_moved)
		body.add_child(bar)
		_bars.append(bar)
	var words := HFlowContainer.new()
	words.custom_minimum_size.x = WIDTH
	words.add_theme_constant_override("h_separation", 6)
	words.add_theme_constant_override("v_separation", 6)
	body.add_child(words)
	for title: String in LightDial.PRESETS:
		_button(words, title, func() -> void: _set_all(LightDial.PRESETS[title]))
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 6)
	body.add_child(low)
	# 누르고 있는 동안만 처음 값으로 → 떼면 내가 맞춘 값으로 돌아온다.
	var peek := _button(low, "누르는 동안 처음 값", Callable())
	peek.button_down.connect(_hold.bind(true))
	peek.button_up.connect(_hold.bind(false))
	_button(low, "값 복사", _copy)
	_note = _text(body, "", 17, Look.tip_colors()[1])
	_note.custom_minimum_size.x = WIDTH


func _text(parent: Node, words: String, size: int, color: Color) -> Label:
	var item := Label.new()
	item.text = words
	item.add_theme_font_override("font", Look.word_font())
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", color)
	item.add_theme_constant_override("outline_size", 0)
	parent.add_child(item)
	return item


func _button(parent: Node, words: String, action: Callable) -> Button:
	var item := Button.new()
	item.text = words
	item.focus_mode = Control.FOCUS_NONE
	item.add_theme_font_override("font", Look.word_font())
	item.add_theme_font_size_override("font_size", 19)
	var ink: Color = Look.tip_colors()[1]
	for state: String in ["normal", "hover", "pressed"]:
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color(ink, {"normal": 0.10, "hover": 0.20, "pressed": 0.34}[state])
		plate.set_corner_radius_all(8)
		plate.content_margin_left = 10
		plate.content_margin_right = 10
		plate.content_margin_top = 4
		plate.content_margin_bottom = 5
		item.add_theme_stylebox_override(state, plate)
		item.add_theme_color_override("font_%scolor" % ("" if state == "normal" else state + "_"), ink)
	if action.is_valid(): item.pressed.connect(action)
	parent.add_child(item)
	return item


## L: 닫혀 있으면 열고, 걸어 다니는 중이면 마우스를 꺼내고, 아니면 닫는다.
func toggle() -> void:
	if not visible:
		visible = true
		_note.text = "창 밖을 누르면 걸어 다닐 수 있어요"
		_show_values()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		close()


func close() -> void:
	if not visible: return
	_hold(false)
	visible = false
	Preferences.save()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_moved(index: int, value: float) -> void:
	var now := LightDial.values()
	now[index] = value
	LightDial.store(now)
	dial.mark()
	_note.text = ""


func _set_all(next: Array) -> void:
	LightDial.store(next)
	dial.mark()
	_show_values()


func _hold(on: bool) -> void:
	if _compare == on: return
	_compare = on
	if on: dial.apply(LightDial.DEFAULTS)
	else: dial.mark()


func _copy() -> void:
	var now := LightDial.values()
	var line := "등 %d / 구석 %d / 빛 색 %d / 번짐 %d" % [roundi(now[0] * 100), roundi(now[1] * 100), roundi(now[2] * 100), roundi(now[3] * 100)]
	DisplayServer.clipboard_set(line)
	_note.text = "복사됨  " + line


func _show_values() -> void:
	var now := LightDial.values()
	for i in range(_bars.size()):
		(_bars[i] as Bar).show_value(now[i])


## 이름 + 숫자 + 끌어서 움직이는 줄. 두 번 누르면 처음 값.
class Bar extends Control:
	signal moved(index: int, value: float)
	var index: int
	var title: String
	var low: float
	var high: float
	var ends: Array[String]
	var value: float = 0.0
	var _held: bool = false

	func _init(order: int, row: Array) -> void:
		index = order
		title = row[0]
		low = row[1]
		high = row[2]
		ends = [row[3], row[4]]
		custom_minimum_size = Vector2(WIDTH, 52)
		mouse_default_cursor_shape = Control.CURSOR_HSIZE

	func show_value(next: float) -> void:
		value = next
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_held = event.pressed
			if event.double_click: _move(LightDial.DEFAULTS[index])
			elif event.pressed: _move(_at(event.position.x))
			accept_event()
		elif event is InputEventMouseMotion and _held:
			_move(_at(event.position.x))
			accept_event()

	func _at(x: float) -> float:
		return lerpf(low, high, clampf((x - 10.0) / (size.x - 20.0), 0.0, 1.0))

	func _move(next: float) -> void:
		value = snappedf(next, 0.01)
		moved.emit(index, value)
		queue_redraw()

	func _draw() -> void:
		var colors := Look.tip_colors()
		var font := Look.word_font()
		draw_string(font, Vector2(2, 20), tr(title), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, colors[1])
		var words: String = str(roundi(value * 100.0))
		if not ends[0].is_empty():
			words = "그대로" if absf(value) < 0.005 else "%s %d" % [ends[0] if value < 0.0 else ends[1], roundi(absf(value) * 100.0)]
		draw_string(font, Vector2(0, 20), tr(words), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 2, 20, colors[1])
		var from := Vector2(10, 38)
		var to := Vector2(size.x - 10, 38)
		draw_line(from, to, Color(colors[1], 0.28), 6.0, true)
		var start: float = inverse_lerp(low, high, 0.0 if low < 0.0 else low)
		var here: float = inverse_lerp(low, high, value)
		var knob := from.lerp(to, here)
		draw_line(from.lerp(to, start), knob, colors[0], 6.0, true)
		# 처음 값 자리(작은 금)
		var home := from.lerp(to, inverse_lerp(low, high, LightDial.DEFAULTS[index]))
		draw_line(home + Vector2(0, -8), home + Vector2(0, 8), Color(colors[1], 0.5), 2.0)
		draw_circle(knob, 10.0, colors[1], true, -1.0, true)
		draw_circle(knob, 7.0, colors[0], true, -1.0, true)
