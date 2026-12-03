extends Control
## 카드가 점수를 바꾼 한 발의 계산 줄(2026-12-03 사용자 요청 "×2 가 됐다, +10 이다 — 어떤 효과가 적용됐는지 알고 싶다").
##   과녁 아래에 [20  ×2  +10  = 50] 을 잠깐 띄운다: 맞힌 점수(크림) · 카드 연산 칩(금색) · 결과(크게).
##   방장이 이미 계산한 식(MatchState.last_hit.reason = RoundRules.resolve_dart 의 formula + "점")을 나눠 그릴 뿐이다.
##   카드가 끼어들지 않은 발(식에 " → " 가 없음)·버스트·몸에 막힌 발은 띄우지 않는다. 내 발·남의 발 모두.
## [붙이는 법] 화면 전체 Control 로 add_child 하고 매 프레임 anchor(과녁 아래, 이 Control 좌표)를 넣고 watch() 를 부른다(ui/lounge_hud.gd).

const Style = preload("res://ui/lounge_style.gd")
const EffectIcons = preload("res://ui/effect_icons.gd")
const Preferences = preload("res://ui/player_preferences.gd")

const POP_SECONDS: float = 0.2
const SHOW_SECONDS: float = 2.6
const FADE_SECONDS: float = 0.4
## 글자 크기: 맞힌 점수 · 카드 연산 칩 · 결과.
const BASE_FONT: int = 30
const STEP_FONT: int = 28
const RESULT_FONT: int = 40

## 판 위 가운데 자리(이 Control 좌표). 판은 이 점 아래로 붙는다.
var anchor: Vector2 = Vector2.ZERO

## 마지막으로 본 한 발("경기:요청:던진 사람") — 같은 스냅샷이 다시 와도 한 번만 띄운다.
var _key: String = ""
var _age: float = INF
var _plate: PanelContainer
var _row: HBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plate = PanelContainer.new()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_theme_stylebox_override("panel", Style.flat(EffectIcons.PLATE, Color(0, 0, 0, 0), 0, EffectIcons.PLATE_RADIUS, 18, 8))
	add_child(_plate)
	_row = HBoxContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 10)
	_plate.add_child(_row)
	_plate.visible = false


## 매 프레임: 새 한 발이면 식을 띄우고, 떠 있는 판을 움직인다. 처음 본 한 발(화면이 막 열림)은 지난 일이라 띄우지 않는다.
func watch(match_id: int, hit: Dictionary, delta: float) -> void:
	var key: String = "%s:%s:%s" % [match_id, hit.get("request_id", 0), hit.get("peer_id", 0)]
	if key != _key:
		var opened: bool = not _key.is_empty()
		_key = key
		var parts: PackedStringArray = steps(str(hit.get("reason", "")))
		if opened and int(hit.get("request_id", 0)) > 0 and not parts.is_empty():
			_fill(parts)
			_age = 0.0
	_age += delta
	_plate.visible = _age < SHOW_SECONDS
	if not _plate.visible:
		return
	_plate.size = _plate.get_combined_minimum_size()
	_plate.pivot_offset = Vector2(_plate.size.x * 0.5, 0.0)
	_plate.position = anchor - Vector2(_plate.size.x * 0.5, 0.0)
	var pop: float = 1.0 if Preferences.reduced_motion else clampf(_age / POP_SECONDS, 0.0, 1.0)
	_plate.scale = Vector2.ONE * (lerpf(0.6, 1.0, ease(pop, 0.4)) + sin(pop * PI) * 0.1)
	_plate.modulate.a = minf(pop * 2.0, 1.0) * (1.0 - smoothstep(SHOW_SECONDS - FADE_SECONDS, SHOW_SECONDS, _age))


func showing() -> bool:
	return _plate.visible


## 방장 식 → [맞힌 점수, 카드 연산…, 결과]. 예: "20.0 → ×2 → +10 = 50.0점" → ["20", "×2", "+10", "50"].
## 카드가 끼어들지 않은 식("20.0점")·버스트는 빈 배열.
static func steps(reason: String) -> PackedStringArray:
	if not " → " in reason or reason.begins_with("버스트"):
		return PackedStringArray()
	var halves: PackedStringArray = reason.trim_suffix("점").rsplit(" = ", true, 1)
	if halves.size() != 2:
		return PackedStringArray()
	var parts: PackedStringArray = halves[0].split(" → ")
	parts.append(halves[1])
	var whole := RegEx.create_from_string("(\\d+)\\.0(?!\\d)")
	for index in range(parts.size()):
		parts[index] = whole.sub(parts[index], "$1", true)
	return parts


func _fill(parts: PackedStringArray) -> void:
	for child in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	_word(parts[0], BASE_FONT, Style.CREAM)
	for index in range(1, parts.size() - 1):
		var chip := _word(parts[index], STEP_FONT, EffectIcons.GOOD)
		chip.add_theme_stylebox_override("normal", Style.flat(Color(EffectIcons.GOOD, 0.16), Color(EffectIcons.GOOD, 0.7), 2, 10, 10, 2))
	_word("=", STEP_FONT, Color(Style.CREAM, 0.7))
	_word(parts[parts.size() - 1], RESULT_FONT, EffectIcons.GOOD)


func _word(text: String, font_size: int, color: Color) -> Label:
	var word := Label.new()
	word.text = text
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	word.add_theme_font_override("font", Style.font("heading"))
	word.add_theme_font_size_override("font_size", font_size)
	word.add_theme_color_override("font_color", color)
	_row.add_child(word)
	return word
