extends CanvasLayer
## 튜토리얼 화면: 가운데 위 할 일 판 · 갈 곳을 가리키는 화살표 · 건너뛰기 창 · 마침 창. 그리기와 단추만 맡고 진행은 tutorial.gd 가 정한다.
## 모양은 메뉴와 같은 스티커 모양(ui/ui_look.gd)이다. 글은 바뀔 때만 다시 만든다.

signal finished(next: String)
signal settings_requested

const Style = preload("res://ui/lounge_style.gd")
const Look = preload("res://ui/ui_look.gd")
const Sign = preload("res://ui/sign_parts.gd")
const Sfx = preload("res://art/audio/sfx.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const DartCursor = preload("res://ui/dart_cursor.gd")

const CHAPTERS: Array[String] = ["시작하기", "다트 던지기", "카드 쓰기", "다음 라운드"]
const TOP: float = 24.0
const MIN_WIDTH: float = 640.0
const TITLE_SIZE: int = 32
const NOTE_SIZE: int = 21
const KEY_SIZE: int = 25
## 해낸 순간 판이 커졌다 돌아오는 정도와 시간(초).
const CHEER_SCALE: float = 0.07
const CHEER_SECONDS: float = 0.35
## 화살표가 화면 끝에서 떨어지는 거리 · 위아래로 까딱이는 폭(px) · 크기(px).
const ARROW_EDGE: float = 110.0
const ARROW_BOB: float = 9.0
const ARROW_SIZE: float = 26.0
## 마침 창 아래 한 줄: 친구와 하는 법.
const FRIEND_NOTE := "친구와 하려면 '방 만들기'를 누르고, 나오는 초대 코드를 친구에게 알려 주세요."

var game: Node
var _root: Control
var _card: PanelContainer
var _chapter: Label
var _title: HBoxContainer
var _note: HBoxContainer
var _pips: HBoxContainer
var _arrow: Control
var _target := Vector3.INF
var _cheer: float = 0.0
var _time: float = 0.0
var _key: String = ""
## 건너뛰기 창 또는 마침 창(없으면 null).
var _window: Control


func _ready() -> void:
	# 경기 HUD(10)와 정지 효과 위, Tab 목록(25)과 설정 창(30) 아래.
	layer = 12
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Style.theme()
	add_child(_root)
	_arrow = Control.new()
	_arrow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.visible = false
	_arrow.draw.connect(_draw_arrow)
	_root.add_child(_arrow)
	_card = PanelContainer.new()
	_card.custom_minimum_size.x = MIN_WIDTH
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", _box(Look.PAPER, 22, Vector2(30, 16)))
	_card.visible = false
	_root.add_child(_card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_card.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	_chapter = _text(head, "", 19, Look.PAPER)
	_chapter.add_theme_stylebox_override("normal", _box(Look.TOMATO, 10, Vector2(12, 3)))
	_pips = HBoxContainer.new()
	_pips.add_theme_constant_override("separation", 8)
	_pips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pips.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(_pips)
	_text(head, "Esc  건너뛰기", 18, Color(Look.INK, 0.6))
	_title = _line(column)
	_note = _line(column)


func _process(delta: float) -> void:
	_time += delta
	_cheer = maxf(0.0, _cheer - delta / CHEER_SECONDS)
	var ratio: float = Preferences.ui_scale
	_root.scale = Vector2.ONE * ratio
	_root.size = get_viewport().get_visible_rect().size / ratio
	_card.size = _card.get_combined_minimum_size()
	_card.position = Vector2((_root.size.x - _card.size.x) * 0.5, TOP)
	_card.pivot_offset = _card.size * 0.5
	_card.scale = Vector2.ONE * (1.0 + CHEER_SCALE * sin(_cheer * PI))
	_arrow.visible = _target != Vector3.INF and _window == null
	if _arrow.visible:
		_arrow.queue_redraw()


## 지금 할 일. pips = (채운 수, 전체 수), 전체 0 이면 숨긴다. target = 화살표가 가리킬 곳(Vector3.INF = 없음).
func show_step(chapter: int, title: String, note: String, pips: Vector2i, target: Vector3) -> void:
	_target = target
	_card.visible = true
	var key := "%d|%s|%s|%s" % [chapter, title, note, pips]
	if key == _key:
		return
	_key = key
	_chapter.text = "%d / %d  %s" % [chapter + 1, CHAPTERS.size(), CHAPTERS[chapter]]
	_fill(_title, title, TITLE_SIZE, Look.INK)
	_fill(_note, note, NOTE_SIZE, Color(Look.INK, 0.75))
	_clear(_pips)
	for index in range(pips.y):
		_text(_pips, "●" if index < pips.x else "○", 22, Look.TOMATO)


## 한 단계를 해냈다: 딩 소리와 함께 판이 한 번 통 튄다.
func cheer() -> void:
	_cheer = 1.0
	Sfx.play(self, "ding", -6.0, 1.0, Preferences.BUS_UI)


func toggle_pause() -> void:
	if _window != null:
		_close_window()
		return
	_open_window("튜토리얼을 건너뛸까요?", "첫 화면의 '튜토리얼'에서 언제든 다시 할 수 있어요.", [
		["resume", _close_window],
		["options", func() -> void:
			_close_window()
			settings_requested.emit()],
		["skip", func() -> void: finished.emit("menu")]])


func show_finish() -> void:
	_target = Vector3.INF
	_card.visible = false
	Sfx.play(self, "fin_ta_da", -6.0, 1.0, Preferences.BUS_UI)
	_open_window("튜토리얼 끝! 이제 진짜로 해 봐요", FRIEND_NOTE, [
		["solo", func() -> void: finished.emit("solo")],
		["menu", func() -> void: finished.emit("menu")]])


## 가운데 창. buttons = [낱말 이름(sign_parts.gd WORDS), 할 일]. 뒤를 덮는 판이 클릭을 받아 경기 화면이 마우스를 다시 잡지 않는다.
func _open_window(title: String, note: String, buttons: Array) -> void:
	_close_window()
	_window = Control.new()
	_window.name = "Window"
	_window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_window.theme = Style.theme()
	add_child(_window)
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.024, 0.016, 0.66)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_window.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	center.add_child(column)
	Sign.label(column, title, 50).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Sign.label(column, note, 24, Sign.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 44)
	column.add_child(row)
	for item: Array in buttons:
		var word := Sign.SignWord.new(item[0])
		word.name = str(item[0])
		word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		word.pressed.connect(item[1])
		row.add_child(word)
	_window.add_child(DartCursor.new())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_window() -> void:
	if _window == null:
		return
	_window.queue_free()
	_window = null
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ─────────────────────────────── 그리기 ───────────────────────────────

## 가리킬 곳이 화면 안이면 그 위에서 아래로, 밖이면 화면 끝에서 그쪽으로 향한다.
func _draw_arrow() -> void:
	var camera: Camera3D = game.camera
	if camera == null:
		return
	var area: Vector2 = _root.size
	var middle: Vector2 = area * 0.5
	var at: Vector2 = camera.unproject_position(_target) / _root.scale.x
	var inside := Rect2(Vector2.ONE * ARROW_EDGE, area - Vector2.ONE * ARROW_EDGE * 2.0)
	# 할 일 판 밑으로 들어가지 않게.
	inside.position.y = TOP + _card.size.y + ARROW_SIZE * 2.0
	inside.end.y = area.y - ARROW_EDGE
	var direction := Vector2.DOWN
	if camera.is_position_behind(_target) or not inside.has_point(at):
		# 카메라 기준 방향. 등 뒤면 좌우만 알려 준다(뒤집힌 위아래에 속지 않게).
		var local: Vector3 = camera.global_transform.affine_inverse() * _target
		direction = Vector2(local.x, -local.y) if local.z < 0.0 else Vector2(1.0 if local.x >= 0.0 else -1.0, 0.0)
		direction = direction.normalized() if direction.length() > 0.001 else Vector2.DOWN
		var reach: Vector2 = inside.size * 0.5
		at = inside.get_center() + direction * minf(reach.x / maxf(absf(direction.x), 0.001), reach.y / maxf(absf(direction.y), 0.001))
	at += direction * ARROW_BOB * sin(_time * 6.0)
	var side := direction.orthogonal()
	var tip := at
	var base := at - direction * ARROW_SIZE * 1.5
	var points := PackedVector2Array([tip, base + side * ARROW_SIZE, base + side * ARROW_SIZE * 0.42, base + side * ARROW_SIZE * 0.42 - direction * ARROW_SIZE,
		base - side * ARROW_SIZE * 0.42 - direction * ARROW_SIZE, base - side * ARROW_SIZE * 0.42, base - side * ARROW_SIZE])
	_arrow.draw_colored_polygon(points, Look.MUSTARD)
	points.append(tip)
	_arrow.draw_polyline(points, Look.INK, 5.0, true)


## 줄 하나를 글과 키 모양으로 채운다. "[F] 로 앉으세요" → 키 그림 F + 글.
func _fill(line: HBoxContainer, text: String, font_size: int, color: Color) -> void:
	_clear(line)
	# 나누기 전에 문장째로 번역한다. 조각마다 번역하면 영어 말 순서를 맞출 수 없다.
	var rest: String = tr(text)
	while not rest.is_empty():
		var open: int = rest.find("[")
		var close: int = rest.find("]")
		if open < 0 or close < open:
			_text(line, rest.strip_edges(), font_size, color)
			return
		var before: String = rest.left(open).strip_edges()
		if not before.is_empty():
			_text(line, before, font_size, color)
		var key := _text(line, rest.substr(open + 1, close - open - 1), roundi(KEY_SIZE * float(font_size) / TITLE_SIZE), Look.INK)
		key.add_theme_stylebox_override("normal", _box(Look.MUSTARD, 9, Vector2(11, 3)))
		rest = rest.substr(close + 1)


func _line(parent: Node) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 9)
	parent.add_child(line)
	return line


func _text(parent: Node, text: String, font_size: int, color: Color) -> Label:
	var item := Label.new()
	item.text = text
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	item.add_theme_font_override("font", Look.word_font())
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", color)
	parent.add_child(item)
	return item


func _clear(line: Node) -> void:
	for child in line.get_children():
		line.remove_child(child)
		child.queue_free()


static func _box(fill: Color, radius: int, padding: Vector2) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = Look.INK
	box.set_border_width_all(3)
	box.set_corner_radius_all(radius)
	box.content_margin_left = padding.x
	box.content_margin_right = padding.x
	box.content_margin_top = padding.y
	box.content_margin_bottom = padding.y
	return box
