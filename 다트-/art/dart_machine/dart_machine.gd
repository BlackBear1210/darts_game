extends Node3D
## 고정 월넛 캐비닛, 움직이는 득점 타일과 보조판, 좌우 포켓식 가림 모듈.
const Kit = preload("res://art/mesh_kit.gd")
const BoardChaos = preload("res://game/board/board_chaos.gd")
const Pedestal = preload("res://art/dart_machine/dart_pedestal.gd")
const Drive = preload("res://art/dart_machine/dart_drive.gd")
const FlipGuard = preload("res://art/dart_machine/flip_guard.gd")
## 과녁 중심 높이(m). 2026-11-24 사용자 요청으로 2.9 → 2.6 으로 내렸다 — 눈높이 1.65m 에서 너무 올려다봐야 했다.
const BOARD_Y := 2.6
const BOARD_SCALE := BoardChaos.BOARD_SCALE
const SCORE_RADIUS := BoardLayout.RADIUS * BOARD_SCALE
const WINDOW := BoardChaos.WINDOW_RADIUS * SCORE_RADIUS
const HALF_WIDTH := Pedestal.HALF_WIDTH
const HEIGHT := Pedestal.TOP
const FACE_Z := BoardChaos.INFILL_FRONT

@export var arcade_skin := false
@onready var board: BoardView = get_node_or_null("Board")
var arcade := false
var _parts: Node3D
var _cabinet: Pedestal
var _drive: Drive
var _gate: FlipGuard
var _auto_closed := false
var _auto_age := 0.0
var _close := 0.0
var _shown: Dictionary = {}
## 표시창 두 개에 마지막으로 넣은 내용. 테마를 바꿔 캐비닛을 다시 지으면(build) 그대로 다시 넣는다.
var _lines: Array[Dictionary] = [{"text": "DARTY", "color": Pedestal.Marquee.AMBER}]
var _darts_left: int = -1
var _darts_turn := Vector2i(-1, -1)
var _counter_caption: String = "READY"


func _ready() -> void:
	set_process(false)
	if board != null:
		board.position.y = BOARD_Y
		board.scale = Vector3.ONE * BOARD_SCALE
	build(arcade_skin)


func build(arcade_finish: bool) -> void:
	arcade = arcade_finish
	if _parts != null:
		remove_child(_parts)
		_parts.queue_free()
	_parts = Node3D.new()
	_parts.name = "Chassis"
	add_child(_parts)
	var wood := Pedestal.walnut()
	var coal := Kit.material("BoardMachineCoal", "191714")
	var bronze := Kit.material("BoardMachineBronze", "a78056", 0.38)
	var frame := Kit.material("BoardMachineFrame", "353029", 0.16)
	var steel := Kit.material("BoardMachineSteel", "737874", 0.65)
	var lamp := Kit.material("BoardMachineLamp%d" % int(arcade), "caf3e6" if arcade else "ffce81", 0.1, 1.05)
	var armor := Kit.material("FoldedBluedSteel", "414342", 0.51)
	armor.roughness = 0.52
	var armor_edge := Kit.material("FoldedGunmetal", "202629", 0.47)
	_cabinet = Pedestal.new()
	_cabinet.name = "FixedPedestal"
	_parts.add_child(_cabinet)
	_cabinet.build(wood, coal, frame, bronze, lamp)
	_drive = Drive.new()
	_drive.name = "TargetDrive"
	_drive.position.y = BOARD_Y
	_parts.add_child(_drive)
	_drive.build(steel, frame, coal, bronze)
	_gate = FlipGuard.new()
	_gate.name = "FlipPanels"
	_gate.position.y = BOARD_Y
	_parts.add_child(_gate)
	_gate.build(wood, armor, armor_edge, bronze)
	_cabinet.header.show_lines(_lines)
	if _counter_caption.is_empty():
		_cabinet.counter.show_darts(_darts_left, true)
	else:
		_cabinet.counter.show_caption(_counter_caption)
	_place(_shown if not _shown.is_empty() else BoardChaos.rest())


func show_chaos(shape: Dictionary, _delta: float) -> void:
	# 모양이 그대로면 부품을 다시 놓지 않는다(BoardView.show_chaos 와 같은 이유).
	if _drive == null or shape == _shown: return
	_place(shape)


func _place(shape: Dictionary) -> void:
	_shown = shape.duplicate()
	_drive.show_pose(shape)
	var move: Vector2 = shape.get("move", Vector2.ZERO)
	_cabinet.set_travel(move.x * SCORE_RADIUS)
	_gate.show_pose(shape)
	_close = float(shape.get("shutter", 0))


## 윗머리 전광판: 지금 던지는 사람 이름만 크게(2026-11-28 — 점수는 벽 영사막이 맡는다).
## mine = 내 차례 → 판을 번쩍이는 대신 가장자리 LED 가 돈다. 같은 사람·같은 표시면 전광판은 그대로다.
func show_turn(display_name: String, seat_color: Color, mine: bool) -> void:
	show_banner([{"text": display_name, "color": Pedestal.Marquee.led_color(seat_color), "chase": mine}])


## 윗머리 전광판에 여러 줄을 돌려 가며 보인다(카드 라운드 안내 · 꼴찌 알림 · 대기). {text, color, chase}
func show_banner(lines: Array[Dictionary]) -> void:
	_lines = lines
	if _cabinet != null:
		_cabinet.header.show_lines(lines)


## 아래 창: 지금 차례의 남은 다트. turn 이 바뀌면 새 차례로 보고 날려 보내는 연출 없이 맞춘다.
func show_darts(left: int, turn: Vector2i) -> void:
	var fresh: bool = turn != _darts_turn or not _counter_caption.is_empty()
	if not fresh and left == _darts_left:
		return
	_darts_turn = turn
	_darts_left = left
	_counter_caption = ""
	if _cabinet != null:
		_cabinet.counter.show_darts(left, fresh)


## 아래 창: 차례가 아닐 때 안내 글.
func show_counter_caption(text: String) -> void:
	if _counter_caption == text:
		return
	_counter_caption = text
	_darts_turn = Vector2i(-1, -1)
	_darts_left = -1
	if _cabinet != null:
		_cabinet.counter.show_caption(text)


func slide_shutter(closed: bool) -> void:
	_auto_closed = closed
	_auto_age = 0.0
	set_process(true)


func _process(delta: float) -> void:
	_auto_age += delta
	var amount := BoardChaos.shutter_amount(_auto_age) if _auto_closed else move_toward(_close, 0, delta * 4.0)
	_gate.show_pose({"shutter": amount, "cover_side": -1})
	_close = amount
	if amount <= 0.0 or amount >= 1.0:
		set_process(false)
