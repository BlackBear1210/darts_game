extends Node2D
## 머신 아래 표시창 = 지금 던지는 사람의 남은 다트(2026-11-28 사용자 요청 "남은 다트 발 수를 크게 · 쓰면 하나씩 사라지게").
##
## 왼쪽: "남은 다트" + 큰 7세그먼트 숫자. 오른쪽: 이번 차례에 받은 만큼의 다트 그림.
## 한 발 던지면 맨 오른쪽 다트가 과녁 쪽(위)으로 날아가며 사라지고, 그 칸에는 흐린 테두리만 남는다 → 몇 발 썼는지도 보인다.
## 예전에는 이 자리에 이름과 점수(Label3D 두 개)가 있었다 — 이름은 윗머리 LED 전광판, 점수는 벽 영사막이 맡는다.
## 차례가 아닐 때(카드 라운드·대기·경기 끝)는 가운데에 짧은 안내 글을 쓴다(show_caption).
## 내용이 바뀌거나 다트가 날아가는 동안만 SubViewport 를 그린다.

const Style = preload("res://ui/lounge_style.gd")
const Display = preload("res://art/dart_machine/score_display.gd")
## 표시창 해상도. 판(1.70 × 0.22m)과 비율이 같다.
const SIZE := Vector2i(768, 100)
const GLASS := Color("0d0b09")
const AMBER := Color("ffb347")
const AMBER_OFF := Color("2a1c10")
const LABEL := Color("e9d9b8")
## 다트 그림 색: 참고 사진처럼 빨간 깃 + 은색 배럴.
const FLIGHT := Color("e2483d")
const FLIGHT_DARK := Color("9c2a24")
const BARREL := Color("c9ccd1")
const SHAFT := Color("2b2622")
## 다트 그림이 놓이는 구간(가로)과 한 칸 최대 폭. 다트가 많아도(카드로 늘어난 발) 이 안에 줄여 넣는다.
const DART_AREA := Vector2(250.0, 752.0)
const SLOT_MAX: float = 150.0
## 다트 그림 기울기(라디안). 촉이 왼쪽 아래, 깃이 오른쪽 위.
const TILT: float = -0.42
## 한 발이 날아가 사라지는 시간.
const LEAVE_SECONDS: float = 0.5

## 남은 발 · 이번 차례에 받은 발(칸 수). 시험이 읽는다.
var left: int = 0
var slots: int = 0
var caption: String = "READY"
var _surface: SubViewport
## 날아가는 중인 다트: {slot, age}
var _leaving: Array[Dictionary] = []


func mount(parent: Node3D, at: Vector3, dimensions: Vector2) -> MeshInstance3D:
	_surface = SubViewport.new()
	_surface.name = "DartCounterTexture"
	_surface.size = SIZE
	_surface.disable_3d = true
	_surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(_surface)
	_surface.add_child(self)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = _surface.get_texture()
	var quad := QuadMesh.new()
	quad.size = dimensions
	var screen := MeshInstance3D.new()
	screen.name = "DartCounterGlass"
	screen.mesh = quad
	screen.material_override = material
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.position = at
	parent.add_child(screen)
	set_process(false)
	return screen


## 차례 중: 남은 발을 보인다. fresh = 새 차례(줄어든 발을 날려 보내지 않고 바로 맞춘다).
func show_darts(remaining: int, fresh: bool) -> void:
	remaining = maxi(0, remaining)
	var next_slots: int = maxi(slots, remaining) if not fresh else maxi(3, remaining)
	if remaining == left and next_slots == slots and caption.is_empty():
		return
	if not fresh and caption.is_empty():
		# 줄어든 만큼 오른쪽 다트부터 날려 보낸다.
		for slot in range(remaining, left):
			_leaving.append({"slot": slot, "age": 0.0})
	else:
		_leaving.clear()
	left = remaining
	slots = next_slots
	caption = ""
	_refresh()


## 차례가 아닐 때 가운데 안내 글(예: "카드 고르는 중", "READY").
func show_caption(text: String) -> void:
	if caption == text:
		return
	caption = text
	left = 0
	slots = 0
	_leaving.clear()
	_refresh()


func _refresh() -> void:
	queue_redraw()
	if _surface == null:
		return
	var moving := not _leaving.is_empty()
	set_process(moving)
	_surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS if moving else SubViewport.UPDATE_ONCE


func _process(delta: float) -> void:
	for flying: Dictionary in _leaving:
		flying.age += delta
	_leaving = _leaving.filter(func(flying: Dictionary) -> bool: return flying.age < LEAVE_SECONDS)
	queue_redraw()
	if _leaving.is_empty():
		set_process(false)
		_surface.render_target_update_mode = SubViewport.UPDATE_ONCE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE)), GLASS)
	var font: Font = Style.font("body")
	if not caption.is_empty():
		var width: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		draw_string(font, Vector2((SIZE.x - width) * 0.5, 64), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, AMBER)
		return
	draw_string(font, Vector2(22, 36), "남은 다트", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, LABEL)
	draw_string(font, Vector2(24, 78), "DARTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(LABEL, 0.45))
	Display.draw_digits(self, str(left), Vector2(226, 10), 80, 100, AMBER, AMBER_OFF)
	draw_line(Vector2(DART_AREA.x - 14, 14), Vector2(DART_AREA.x - 14, SIZE.y - 14), Color(LABEL, 0.18), 2.0)
	var step: float = minf(SLOT_MAX, (DART_AREA.y - DART_AREA.x) / maxi(1, slots))
	var start: float = DART_AREA.y - step * slots
	for slot in range(slots):
		var center := Vector2(start + step * (slot + 0.5), SIZE.y * 0.5)
		var scale_px: float = minf(1.0, step / SLOT_MAX)
		if slot < left:
			_dart(center, scale_px, 1.0)
		else:
			# 쓴 칸: 흐린 윤곽만 남긴다(몇 발 썼는지 보인다).
			_dart(center, scale_px, 0.13)
	for flying: Dictionary in _leaving:
		var t: float = clampf(float(flying.age) / LEAVE_SECONDS, 0.0, 1.0)
		var origin := Vector2(start + step * (int(flying.slot) + 0.5), SIZE.y * 0.5)
		# 과녁 쪽(화면 위·왼쪽)으로 날아가며 옅어진다.
		var lifted := origin + Vector2(-60.0, -90.0) * ease(t, 1.8)
		_dart(lifted, minf(1.0, step / SLOT_MAX) * (1.0 - t * 0.35), 1.0 - t)


## 다트 하나(가운데 = center). 촉이 왼쪽 아래를 향한다. fade = 불투명도.
func _dart(center: Vector2, scale_px: float, fade: float) -> void:
	if fade <= 0.0:
		return
	draw_set_transform(center, TILT, Vector2.ONE * scale_px)
	var flight := Color(FLIGHT, fade)
	var flight_dark := Color(FLIGHT_DARK, fade)
	var barrel := Color(BARREL, fade)
	# 촉 → 배럴 → 샤프트 → 깃(왼쪽에서 오른쪽).
	draw_colored_polygon(PackedVector2Array([Vector2(-62, 0), Vector2(-38, -3), Vector2(-38, 3)]), barrel)
	draw_rect(Rect2(-40, -6.5, 34, 13), barrel)
	for groove in range(4):
		draw_line(Vector2(-34 + groove * 7, -6), Vector2(-34 + groove * 7, 6), Color(SHAFT, 0.55 * fade), 2.0)
	draw_rect(Rect2(-6, -3.5, 30, 7), Color(SHAFT, fade))
	draw_colored_polygon(PackedVector2Array([Vector2(18, 0), Vector2(40, -22), Vector2(62, -22), Vector2(48, 0)]), flight)
	draw_colored_polygon(PackedVector2Array([Vector2(18, 0), Vector2(48, 0), Vector2(62, 22), Vector2(40, 22)]), flight_dark)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
