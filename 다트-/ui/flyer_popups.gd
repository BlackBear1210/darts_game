extends CanvasLayer
## 전단지 도배 카드(2026-12-19 사용자 "상대방 화면에 펍 메뉴판, 맥주 광고 팝업창 5~6개 … 일일이 X 를 눌러 닫아야 다트보드가 보입니다").
## 걸린 사람의 화면에만 전단지 6장이 철썩철썩 붙는다. X 를 누르면 떨어지고, 종이를 끌면 옮겨진다.
##
##   GameView 가 매 프레임 watch(걸렸는가, 꾸미기 방인가)를 부른다. 걸리면 붙고, 풀리면(무효 · 차례 끝) 다 떨어진다.
##   [2026-12-31] 기다리는 동안에도 바로 붙는다. 카드 한 장에 한 번만 붙는다 — 기다리며 다 떼었으면 내 차례에 다시 붙지 않는다.
##   붙는 순간 마우스가 풀린다. 다 떼면 시점으로 돌아간다. 빈 곳을 누르면 남겨 둔 채 조준할 수 있고, Esc 로 다시 마우스를 꺼낸다(grab_back).
## 그림은 종이와 글자를 코드로 그리고, 맥주와 망원경은 팀 카드 그림(art/cards)의 가운데 동그라미를 빌린다.

const Style = preload("res://ui/lounge_style.gd")
const Sfx = preload("res://art/audio/sfx.gd")
const Preferences = preload("res://ui/player_preferences.gd")

const PAPER := Color("f6ecd2")
const INK := Color("2e1b10")
const TOMATO := Color("d9472f")
const MUSTARD := Color("f2b632")
const BOARD := Color("22332b")
const CHALK := Color("f1efe4")

## 한 장씩 붙는 간격(초) · 떨어지는 시간(초).
const STICK_GAP: float = 0.09
const DROP_SECONDS: float = 0.32
## 전단지 [종류, 크기(px, 화면 높이 1080 기준)].
## [2026-12-20 피드백 "랜덤으로 다 다르게"] 어느 종이가 · 어디에 · 어떤 순서로 · 얼마나 기울어 붙는지 매번 새로 뽑는다(_places).
const SHEETS: Array = [
	["menu", Vector2(400, 560)], ["telescope", Vector2(420, 400)], ["lesson", Vector2(400, 480)],
	["lost", Vector2(380, 470)], ["beer", Vector2(460, 500)], ["prize", Vector2(440, 300)],
]
## 과녁을 꼭 가리는 장수와 그 자리가 화면 가운데에서 벗어나는 폭(화면 높이의 비율).
const COVERING: int = 2
const COVER_RANGE := Vector2(0.12, 0.10)
## 나머지가 흩어지는 폭(화면 너비 · 높이의 비율) · 서로 떨어지는 거리(화면 높이의 비율) · 가장 크게 기우는 각(도).
const SPREAD := Vector2(0.40, 0.34)
const APART: float = 0.24
const TILT: float = 17.0

var _root: Control
var _on: bool = false
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	# 경기 화면(10) 위, 설정 창(30) 아래.
	layer = 20
	visible = false
	_random.randomize()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)


## 매 프레임. on = 나에게 전단지 카드가 걸려 있다. away = 꾸미기 방에 있다(그동안 숨기고, 새로 걸린 것은 나온 뒤에 붙인다).
func watch(on: bool, away: bool = false) -> void:
	if away:
		visible = false
		return
	if on and not _on:
		_on = true
		_stick()
	elif not on and _on:
		_on = false
		for sheet in _sheets():
			sheet.drop()
		_done()
	visible = _root.get_child_count() > 0


## 아래 키 안내 칩(LoungeHud)에 쓸 말. 붙은 전단지가 없으면 빈 목록.
func keys() -> Array:
	if not _on or _sheets().is_empty():
		return []
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return [["Esc", "전단지 떼기"]]
	return [["X", "떼기"], ["빈 곳 클릭", "그냥 조준"]]


## 남은 전단지가 있는데 조준 중이면 마우스를 다시 꺼낸다(Esc). 꺼냈으면 true → 설정 창은 열리지 않는다.
func grab_back() -> bool:
	if not _on or _sheets().is_empty() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return true


## 아직 붙어 있는 전단지.
func _sheets() -> Array:
	return _root.get_children().filter(func(child: Node) -> bool: return not (child as Sheet).dropping)


func _stick() -> void:
	for sheet: Node in _root.get_children():
		sheet.queue_free()
	visible = true
	var area: Vector2 = _root.size
	var kinds: Array = range(SHEETS.size())
	for k in range(kinds.size() - 1, 0, -1):
		var other: int = _random.randi_range(0, k)
		var keep: int = kinds[k]
		kinds[k] = kinds[other]
		kinds[other] = keep
	var places: Array[Vector2] = _places(area)
	for index in range(SHEETS.size()):
		var spec: Array = SHEETS[kinds[index]]
		var sheet := Sheet.new()
		sheet.kind = spec[0]
		sheet.paper = spec[1]
		sheet.grow = area.y / 1080.0
		sheet.size = spec[1]
		sheet.pivot_offset = sheet.size * 0.5
		sheet.lean = deg_to_rad(_random.randf_range(-TILT, TILT))
		# X 단추가 화면 밖으로 나가지 않게 안쪽으로 당긴다.
		var button: Vector2 = (Vector2(sheet.size.x * 0.5 - 37.0, 37.0 - sheet.size.y * 0.5) * sheet.grow).rotated(sheet.lean)
		var edge: Vector2 = Vector2.ONE * 46.0 * sheet.grow
		var center: Vector2 = (places[index] + button).clamp(edge, area - edge) - button
		sheet.position = center - sheet.size * 0.5
		sheet.closed.connect(_on_closed)
		_root.add_child(sheet)
		sheet.stick(index * STICK_GAP)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## 붙을 자리(화면 px). 과녁을 가리는 두 장은 순서 중 아무 데나 섞인다.
func _places(area: Vector2) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for k in range(SHEETS.size()):
		var best := Vector2.ZERO
		var room: float = -1.0
		# 몇 번 뽑아 보고 먼저 붙은 것에서 가장 먼 자리를 쓴다(한곳에 겹쳐 쌓이지 않게).
		for attempt in range(6):
			var at := Vector2(_random.randf_range(-1.0, 1.0), _random.randf_range(-1.0, 1.0))
			at = area * 0.5 + (at * COVER_RANGE * area.y if k < COVERING else at * SPREAD * area)
			var near: float = INF
			for other: Vector2 in spots: near = minf(near, at.distance_to(other))
			if near > room:
				room = near
				best = at
			if near > APART * area.y: break
		spots.insert(_random.randi_range(0, spots.size()), best)
	return spots


func _on_closed() -> void:
	if _sheets().is_empty(): _done()


## 다 떼었다 → 바로 겨눌 수 있게 시점으로 돌아간다. 다른 창(설정)이 열려 있으면 그 창이 마우스를 쓴다.
func _done() -> void:
	if get_tree().get_first_node_in_group(&"settings_panel") != null:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and get_window().has_focus():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	_on = false


## 전단지 한 장.
class Sheet extends Control:
	signal closed
	const CLOSE: float = 54.0
	var kind: String
	var paper := Vector2(400, 500)
	var grow: float = 1.0
	var lean: float = 0.0
	var dropping: bool = false
	var _grab := Vector2.INF
	var _hot: bool = false
	var _art: Texture2D

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		rotation = lean
		scale = Vector2.ONE * grow
		mouse_exited.connect(func() -> void: _heat(false))

	func _close_rect() -> Rect2:
		return Rect2(size.x - CLOSE - 10, 10, CLOSE, CLOSE)

	func _heat(on: bool) -> void:
		if on == _hot: return
		_hot = on
		queue_redraw()

	## 철썩: 크게 나타나 제 크기로 붙는다.
	func stick(wait: float) -> void:
		modulate.a = 0.0
		# 제 차례가 되어야 그린다 → 여섯 장의 글자와 그림을 한 프레임에 몰아 만들지 않는다.
		hide()
		var tween := create_tween()
		tween.tween_interval(wait)
		tween.tween_callback(show)
		tween.tween_callback(func() -> void: Sfx.play(self, "deal", 0.0, randf_range(0.7, 1.0), Preferences.BUS_GAME))
		if Preferences.reduced_motion:
			tween.tween_property(self, "modulate:a", 1.0, 0.12)
			return
		scale = Vector2.ONE * grow * 1.5
		rotation = lean + randf_range(-0.3, 0.3)
		tween.tween_property(self, "modulate:a", 1.0, 0.05)
		tween.parallel().tween_property(self, "scale", Vector2.ONE * grow, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(self, "rotation", lean, 0.16)

	func drop() -> void:
		if dropping: return
		dropping = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		Sfx.play(self, "whoosh", -6.0, randf_range(1.2, 1.5), Preferences.BUS_GAME)
		var tween := create_tween().set_parallel()
		tween.tween_property(self, "modulate:a", 0.0, DROP_SECONDS).set_ease(Tween.EASE_IN)
		if not Preferences.reduced_motion:
			tween.tween_property(self, "position:y", position.y + 420.0 * grow, DROP_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tween.tween_property(self, "rotation", lean + randf_range(-0.7, 0.7), DROP_SECONDS)
		tween.chain().tween_callback(queue_free)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			if _grab.is_finite():
				position = get_parent_control().get_local_mouse_position() - _grab
			_heat(_close_rect().grow(6).has_point(event.position))
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				move_to_front()
				if _close_rect().grow(6).has_point(event.position):
					drop()
					closed.emit()
				else:
					_grab = get_parent_control().get_local_mouse_position() - position
			else:
				_grab = Vector2.INF
			accept_event()

	# ── 그림 ──

	func _draw() -> void:
		draw_rect(Rect2(Vector2(7, 9), size), Color(0, 0, 0, 0.35))
		match kind:
			"menu": _menu()
			"beer": _beer()
			"telescope": _telescope()
			"lesson": _lesson()
			"lost": _lost()
			"prize": _prize()
		# 네 귀퉁이 테이프 대신 위쪽 한 조각 — 벽에서 뜯어 온 전단지 느낌.
		if kind != "menu":
			draw_colored_polygon(PackedVector2Array([Vector2(size.x * 0.5 - 52, -12), Vector2(size.x * 0.5 + 48, -16), Vector2(size.x * 0.5 + 54, 14), Vector2(size.x * 0.5 - 46, 18)]), Color(0.93, 0.86, 0.66, 0.78))
		var x: Rect2 = _close_rect()
		draw_rect(x.grow(4), INK)
		draw_rect(x, MUSTARD if _hot else TOMATO)
		var pad: float = 15.0
		for pair: Array in [[x.position + Vector2(pad, pad), x.end - Vector2(pad, pad)], [Vector2(x.end.x - pad, x.position.y + pad), Vector2(x.position.x + pad, x.end.y - pad)]]:
			draw_line(pair[0], pair[1], INK if _hot else PAPER, 8.0, true)

	func _say(text: String, y: float, height: int, color: Color, font: String = "heading", left: float = -1.0) -> void:
		text = tr(text)
		var face: Font = Style.font(font)
		# 종이(위쪽 줄은 닫기 단추) 안에 들어갈 때까지 줄인다. 영어는 같은 말도 더 길다.
		var room: float = size.x - maxf(left, 16.0) - (CLOSE + 24.0 if left >= 0.0 and y < 110.0 else 16.0)
		var wide: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
		if wide > room: height = floori(height * room / wide)
		if left >= 0.0:
			draw_string(face, Vector2(left, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color)
		else:
			draw_string(face, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, height, color)

	## 카드 그림 가운데의 동그란 그림만 오려 붙인다.
	func _picture(card: String, center: Vector2, radius: float) -> void:
		# 그리기 명령은 그림을 붙잡아 두지 않는다 → 여기서 들고 있어야 하얗게 비지 않는다.
		if _art == null: _art = load("res://art/cards/card_%s.webp" % card)
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for k in range(48):
			var way := Vector2.from_angle(TAU * k / 48.0)
			points.append(center + way * radius)
			uvs.append(Vector2(0.5 + way.x * 0.41, 0.503 + way.y * 0.273))
		draw_colored_polygon(points, Color.WHITE, uvs, _art)

	func _menu() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("6f4426"))
		draw_rect(Rect2(Vector2(14, 14), size - Vector2(28, 28)), BOARD)
		_say("오늘의 안주", 96, 56, MUSTARD, "chalk", 40)
		draw_line(Vector2(40, 116), Vector2(300, 112), Color(CHALK, 0.6), 3.0, true)
		var rows: Array = [["감자튀김", "5.0"], ["먹태", "12.0"], ["나초", "7.0"], ["소시지", "9.0"], ["땅콩", "공짜"]]
		for k in range(rows.size()):
			var y: float = 182.0 + 62.0 * k
			_say(rows[k][0], y, 46, CHALK, "chalk", 42)
			var width: float = Style.font("chalk").get_string_size(tr(rows[k][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
			_say(rows[k][1], y, 46, CHALK, "chalk", size.x - 42 - width)
		_say("땅콩은 던지지 마세요", 520, 34, Color("f08a6e"), "chalk")

	func _beer() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), MUSTARD)
		for k in range(12):
			var a: float = TAU * k / 12.0
			var middle := Vector2(size.x * 0.5, 300)
			var far: float = 620.0
			var ray: PackedVector2Array = Geometry2D.intersect_polygons(PackedVector2Array([middle, middle + Vector2.from_angle(a) * far, middle + Vector2.from_angle(a + TAU / 24.0) * far]),
				PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]))[0]
			draw_colored_polygon(ray, Color("f7cd63"))
		_say("생맥주 1+1", 98, 70, INK, "heading", 28)
		draw_circle(Vector2(size.x * 0.5, 296), 172, INK)
		_picture("oneshot", Vector2(size.x * 0.5, 296), 164)
		_say("오늘 밤 12시까지", 490, 34, INK)

	func _telescope() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), PAPER)
		_say("망원경 팝니다", 66, 48, INK, "heading", 26)
		_picture("telescope", Vector2(size.x * 0.5, 208), 120)
		_say("거의 새것, 과녁만 봤음", 366, 33, INK)
		draw_rect(Rect2(Vector2(10, 10), size - Vector2(20, 20)), Color(INK, 0.5), false, 3.0)

	func _lesson() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("e9f0ea"))
		draw_rect(Rect2(0, 0, size.x, 100), Color("2f6b57"))
		_say("다트 과외", 72, 58, PAPER, "heading", 30)
		var center := Vector2(size.x * 0.5, 212)
		for ring: Array in [[92.0, INK], [80.0, PAPER], [66.0, TOMATO], [52.0, PAPER], [36.0, Color("2f6b57")], [14.0, TOMATO]]:
			draw_circle(center, ring[0], ring[1])
		# 과녁 밖에 꽂힌 다트 한 자루 — 실력이 보인다.
		draw_line(center + Vector2(112, 40), center + Vector2(160, 4), INK, 7.0, true)
		draw_colored_polygon(PackedVector2Array([center + Vector2(150, 12), center + Vector2(184, 0), center + Vector2(176, -24), center + Vector2(156, -8)]), TOMATO)
		_say("3일이면 백발백중", 352, 36, INK)
		_say("환불 불가", 390, 26, Color(INK, 0.7))
		# 떼어 가는 번호표.
		for k in range(1, 7):
			draw_dashed_line(Vector2(size.x * k / 7.0, 408), Vector2(size.x * k / 7.0, size.y), Color(INK, 0.7), 2.0, 8.0)
		draw_line(Vector2(0, 408), Vector2(size.x, 408), Color(INK, 0.7), 2.0)
		for k in range(7):
			if k == 2: continue
			draw_set_transform(Vector2(size.x * (k + 0.5) / 7.0 + 8, size.y - 6), -PI / 2.0, Vector2.ONE)
			draw_string(Style.font("heading"), Vector2.ZERO, "180-180", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, INK)
		draw_set_transform(Vector2.ZERO)

	func _lost() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), PAPER)
		_say("찾습니다", 74, 58, TOMATO, "heading", 28)
		draw_rect(Rect2(40, 100, size.x - 80, 190), Color("cfd8d2"))
		# 내 다트.
		draw_set_transform(Vector2(size.x * 0.5, 195), -0.42, Vector2.ONE)
		draw_line(Vector2(-118, 0), Vector2(-60, 0), Color("6b747c"), 6.0, true)
		draw_rect(Rect2(-62, -11, 84, 22), INK)
		draw_rect(Rect2(22, -5, 52, 10), MUSTARD)
		draw_colored_polygon(PackedVector2Array([Vector2(66, 0), Vector2(92, -34), Vector2(128, -34), Vector2(112, 0), Vector2(128, 34), Vector2(92, 34)]), TOMATO)
		draw_set_transform(Vector2.ZERO)
		_say("이름: 다트", 338, 34, INK, "heading", 42)
		_say("마지막으로 본 곳: 천장", 382, 34, INK, "heading", 42)
		_say("사례금: 땅콩", 426, 34, INK, "heading", 42)

	func _prize() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), TOMATO)
		draw_rect(Rect2(Vector2(12, 12), size - Vector2(24, 24)), PAPER, false, 5.0)
		_say("당첨!", 124, 96, PAPER, "heading", 34)
		_say("100번째 손님께", 190, 40, PAPER, "heading", 34)
		_say("이 전단지를 드립니다", 242, 40, MUSTARD, "heading", 34)
