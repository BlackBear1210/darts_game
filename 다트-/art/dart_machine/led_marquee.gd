extends Node2D
## 머신 윗머리 LED 전광판(2026-11-28 사용자 요청 "이름만 크게 · 깜빡임 없이 · 카드 라운드와 꼴찌도 알려 주기").
##
## [바뀐 점] 예전 표시기(score_display.gd 머신 면)는 이름 옆에 점수를 같이 그렸고, 차례가 바뀔 때마다
## 판 전체를 황동색으로 뒤집어 "이번 차례"를 2.8초 띄웠다. 차례가 넘어갈 때마다 판이 밝게 번쩍였다가
## 다시 어두워져 사용자 눈에는 "이름이 나오기 전에 깜빡깜빡"으로 보였다.
## 지금은 이름만 크게 쓰고(점수는 왼쪽 벽 영사막이 맡는다), 글이 바뀔 때 판 색을 뒤집지 않는다.
## 새 줄은 아래에서 밀려 올라오고(진짜 LED 전광판의 줄 넘김), 같은 글이 다시 오면 아무것도 하지 않는다.
##
## [그리는 법] 이 노드는 LED 칸 수(CELLS)만 한 작은 SubViewport 에 글자를 그린다. 3D 판은 led_matrix.gdshader 가
## 칸 하나를 동그란 LED 점 하나로 바꿔 보인다 → 한글 이름도 오락기 전광판처럼 점으로 찍힌다(7세그먼트는 숫자만 된다).
## [줄] show_lines() 에 {text, color, chase} 여러 줄을 주면 HOLD_SECONDS 마다 돌아가며 보인다.
## chase = true 면 가장자리 LED 가 빙글빙글 돈다(내 차례 표시 — 판 전체를 번쩍이지 않고 알린다).

const Style = preload("res://ui/lounge_style.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const LED_SHADER := preload("res://art/dart_machine/led_matrix.gdshader")
## LED 칸 수. 판(2.24 × 0.373m)과 가로세로 비율을 맞춰 칸이 정사각형이다(한 칸 약 1.4cm).
## 투척선(약 9m)에서 글자 한 줄이 화면 약 24px 높이로 보인다.
const CELLS := Vector2i(160, 28)
## 한 줄을 보여 주는 시간과 줄 넘김(아래에서 밀려 올라오기) 시간.
const HOLD_SECONDS: float = 2.4
const ROLL_SECONDS: float = 0.28
## 글자 크기(LED 칸). 한글 획이 점으로 뭉개지지 않는 가장 작은 크기가 약 20칸이다.
const TEXT_PIXELS: int = 22
## 양옆 여백(칸). 판보다 긴 글은 잠깐 멈췄다가 왼쪽으로 흘러 끝까지 보인다.
const MARGIN: float = 5.0
const SCROLL_DELAY: float = 0.6
const SCROLL_SPEED: float = 34.0
## 시스템 글(카드 라운드·대기) 색 = 호박색 LED. 이름은 자리 색을 밝힌 LED 색을 쓴다(led_color).
const AMBER := Color("ffb347")
const WARNING := Color("ff5a4a")

## 지금 돌아가는 줄들({text, color, chase}). 시험이 읽는다.
var lines: Array[Dictionary] = []
var _surface: SubViewport
var _index: int = 0
var _previous: Dictionary = {}
var _age: float = 0.0
var _roll: float = 1.0


## 자리 색을 LED 로 켰을 때의 색. 원래 자리 색은 어두운 펍 조명에 맞춘 차분한 색이라 점으로 켜면 탁하다.
static func led_color(seat_color: Color) -> Color:
	return Color.from_hsv(seat_color.h, minf(1.0, seat_color.s * 1.15), 1.0)


## parent 아래에 SubViewport 와 LED 판(QuadMesh)을 만든다. at = 판 가운데(parent 좌표), dimensions = 판 크기(m).
func mount(parent: Node3D, at: Vector3, dimensions: Vector2) -> MeshInstance3D:
	_surface = SubViewport.new()
	_surface.name = "LedCells"
	_surface.size = CELLS
	_surface.disable_3d = true
	_surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(_surface)
	_surface.add_child(self)
	var material := ShaderMaterial.new()
	material.shader = LED_SHADER
	material.set_shader_parameter("cells", _surface.get_texture())
	material.set_shader_parameter("grid", Vector2(CELLS))
	var quad := QuadMesh.new()
	quad.size = dimensions
	var screen := MeshInstance3D.new()
	screen.name = "LedGlass"
	screen.mesh = quad
	screen.material_override = material
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.position = at
	parent.add_child(screen)
	set_process(false)
	return screen


## 보일 줄을 바꾼다. 같은 줄이면 그대로 둔다(스냅샷마다 불려도 다시 그리지 않는다 = 깜빡임 없음).
func show_lines(next: Array[Dictionary]) -> void:
	if next == lines:
		return
	_previous = lines[_index] if _index < lines.size() else {}
	lines = next
	_index = 0
	_age = 0.0
	# 빈 판에서 처음 켜질 때와 움직임 줄이기 설정에서는 밀어 올리지 않고 바로 바꾼다.
	_roll = 0.0 if not _previous.is_empty() and not lines.is_empty() and not Preferences.reduced_motion else 1.0
	_wake()


## 지금 판에 보이는 글(줄 넘김 중이면 들어오는 줄).
func current_text() -> String:
	return str(lines[_index].text) if _index < lines.size() else ""


func _process(delta: float) -> void:
	_age += delta
	_roll = minf(1.0, _roll + delta / ROLL_SECONDS)
	if lines.size() > 1 and _age >= _hold_time(lines[_index]):
		_previous = lines[_index]
		_index = (_index + 1) % lines.size()
		_age = 0.0
		_roll = 0.0 if not Preferences.reduced_motion else 1.0
	queue_redraw()
	if not _moving():
		# 마지막 모습을 한 번 더 그리고 쉰다(낮은 사양에서 가만히 있는 판을 매 프레임 그리지 않는다).
		set_process(false)
		_surface.render_target_update_mode = SubViewport.UPDATE_ONCE


func _wake() -> void:
	queue_redraw()
	if _surface == null:
		return
	if _moving():
		set_process(true)
		_surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	else:
		_surface.render_target_update_mode = SubViewport.UPDATE_ONCE


## 매 프레임 다시 그려야 하는가: 줄 넘김 중 · 여러 줄이 돈다 · 긴 글이 흐른다 · 가장자리 LED 가 돈다.
func _moving() -> bool:
	if _roll < 1.0 or lines.size() > 1:
		return true
	if lines.is_empty():
		return false
	var line: Dictionary = lines[_index]
	return (bool(line.get("chase", false)) and not Preferences.reduced_motion) or _overflow(line) > 0.0


func _hold_time(line: Dictionary) -> float:
	var travel := _overflow(line)
	return maxf(HOLD_SECONDS, SCROLL_DELAY + travel / SCROLL_SPEED + 0.8) if travel > 0.0 else HOLD_SECONDS


## 판에 다 들어가지 않는 길이(칸). 0 이면 가운데 정렬로 다 보인다.
func _overflow(line: Dictionary) -> float:
	var width: float = Style.font("body").get_string_size(tr(str(line.get("text", ""))), HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_PIXELS).x
	return maxf(0.0, width - (CELLS.x - MARGIN * 2.0))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(CELLS)), Color.BLACK)
	if lines.is_empty():
		return
	var current: Dictionary = lines[_index]
	if _roll < 1.0 and not _previous.is_empty():
		var t: float = ease(_roll, -2.2)
		_line(_previous, -t * CELLS.y, 0.0)
		_line(current, (1.0 - t) * CELLS.y, 0.0)
	else:
		_line(current, 0.0, _age)
	if bool(current.get("chase", false)) and not Preferences.reduced_motion:
		_chase_border(current.get("color", AMBER))


## 한 줄. y_offset = 줄 넘김 위치(칸), age = 긴 글이 흐른 시간.
func _line(line: Dictionary, y_offset: float, age: float) -> void:
	var font: Font = Style.font("body")
	var text := tr(str(line.get("text", "")))
	var color: Color = line.get("color", AMBER)
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_PIXELS).x
	var travel := _overflow(line)
	var x: float = (CELLS.x - width) * 0.5
	if travel > 0.0:
		x = MARGIN - clampf((age - SCROLL_DELAY) * SCROLL_SPEED, 0.0, travel)
	# 글꼴 위·아래 여백(ascent·descent)을 뺀 글자 몸통을 판 가운데에 둔다. 한글은 아래 여백을 거의 안 쓴다.
	var ascent: float = font.get_ascent(TEXT_PIXELS)
	var body: float = ascent + font.get_descent(TEXT_PIXELS) * 0.35
	var baseline: float = roundf((CELLS.y - body) * 0.5 + ascent + y_offset)
	draw_string(font, Vector2(roundf(x), baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_PIXELS, color)


## 가장자리 LED 가 시계 방향으로 돈다(4칸마다 하나 켜짐). 맨 위·아래 줄과 양옆 줄만 쓴다 — 글자 칸과 겹치지 않는다.
func _chase_border(color: Color) -> void:
	var phase: int = int(_age * 14.0)
	var dim := Color(color, 0.85)
	for x in range(0, CELLS.x, 2):
		if ((x >> 1) + phase) % 4 == 0:
			draw_rect(Rect2(x, 0, 1, 1), dim)
			draw_rect(Rect2(CELLS.x - 1 - x, CELLS.y - 1, 1, 1), dim)
	for y in range(0, CELLS.y, 2):
		if ((y >> 1) + phase) % 4 == 0:
			draw_rect(Rect2(CELLS.x - 1, y, 1, 1), dim)
			draw_rect(Rect2(0, CELLS.y - 1 - y, 1, 1), dim)
