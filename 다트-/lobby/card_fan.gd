extends Control
## 로비 첫 화면 왼쪽의 "오늘의 방해 카드" 부채(2026-11-29).
## 사용자: "다트 게임과 방해 카드를 쓰는 게임이라는 우리 게임의 정체성이 더 들어가면 좋겠다."
##
## 실제 카드 그림(art/cards/ — 경기에서 쓰는 그 카드) 세 장을 부채처럼 펼쳐 둔다.
##   · 마우스를 올리면 그 카드가 위로 들리고 조금 커진다(손패에서 카드를 고르는 느낌).
##   · 다트 포인터로 맞히면(= 버튼 누름, ui/dart_cursor.gd) 카드가 옆으로 뒤집히며 다른 방해 카드로 바뀐다.
##   · 가만히 있어도 아주 천천히 흔들린다(살아 있는 첫 화면).
## 로비 장식일 뿐 어떤 기록·경기에도 영향이 없다.
##
## [구조] 카드 한 장 = 자리(Control, 부채 각도·들림을 이 파일이 맡음) + 그 안의 TextureButton(다트 포인터가 눌림·흔들림을 맡음).
## 다트 포인터는 마우스를 올린 버튼의 rotation 을 0 으로 되돌리므로, 부채 각도는 버튼이 아니라 바깥 자리에 준다.

const CardCatalog = preload("res://game/card_round/rules/card_catalog.gd")
const Style = preload("res://ui/lounge_style.gd")
const Sfx = preload("res://art/audio/sfx.gd")

## 카드 한 장 크기(px, 카드 그림 400×600 과 같은 2:3).
const CARD_SIZE := Vector2(150, 225)
## 부채 모양: 카드마다 기울기(도)와 가운데에서 떨어진 가로 거리(px), 가운데 카드가 조금 더 높다.
const TILTS: Array[float] = [-14.0, 0.0, 14.0]
const SPACING: float = 96.0
const ARCH: float = 16.0
## 마우스를 올린 카드가 들리는 높이(px)와 커지는 배율.
const LIFT: float = 30.0
const GROW: float = 1.07
## 뒤집기 반쪽 시간(초) — 옆으로 접히고(0.11초) 새 카드가 펴진다.
const FLIP_HALF: float = 0.11

var _slots: Array[Control] = []
var _buttons: Array[TextureButton] = []
var _types: Array[int] = []
var _hovered: int = -1
var _rise: Array[float] = [0.0, 0.0, 0.0]
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(SPACING * 2.0 + CARD_SIZE.x + 80.0, CARD_SIZE.y + 150.0)
	_rng.randomize()
	var title := Style.heading(self, "오늘의 방해 카드", 24, Style.GOLD)
	title.name = "FanTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_bottom = 34
	var note := Style.label(self, "다트로 맞히면 새 카드를 뽑아요", 15, Style.MUTED)
	note.name = "FanNote"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	note.offset_top = 34
	note.offset_bottom = 56
	note.add_theme_color_override("font_outline_color", Style.INK)
	note.add_theme_constant_override("outline_size", 4)
	for index in range(TILTS.size()):
		_types.append(_draw_type())
		_add_card(index)


## 그림이 있는 카드 중에서, 지금 펼친 카드와 겹치지 않는 종류 하나.
func _draw_type() -> int:
	var pool: Array[int] = []
	for type in range(CardCatalog.count()):
		var art: String = CardCatalog.card(type).get("art", "")
		if not art.is_empty() and not _types.has(type) and ResourceLoader.exists(art):
			pool.append(type)
	if pool.is_empty():
		return 0
	return pool[_rng.randi_range(0, pool.size() - 1)]


func _add_card(index: int) -> void:
	var slot := Control.new()
	slot.name = "CardSlot%d" % index
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.size = CARD_SIZE
	# 카드 아래 가운데를 축으로 기운다(손에 쥔 부채처럼).
	slot.pivot_offset = Vector2(CARD_SIZE.x * 0.5, CARD_SIZE.y)
	add_child(slot)
	var shadow := Panel.new()
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.add_theme_stylebox_override("panel", _shadow_box())
	shadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slot.add_child(shadow)
	var button := TextureButton.new()
	button.name = "Card"
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.texture_normal = _texture(_types[index])
	button.tooltip_text = String(CardCatalog.card(_types[index]).get("name", ""))
	button.mouse_entered.connect(func() -> void: _hovered = index)
	button.mouse_exited.connect(func() -> void:
		if _hovered == index:
			_hovered = -1)
	button.pressed.connect(_flip.bind(index))
	slot.add_child(button)
	_slots.append(slot)
	_buttons.append(button)


## 카드 아래 옅게 번지는 그림자(테두리 없이).
func _shadow_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0.0)
	box.shadow_color = Color(Style.INK, 0.55)
	box.shadow_size = 14
	box.shadow_offset = Vector2(0, 8)
	box.set_corner_radius_all(14)
	return box


func _texture(type: int) -> Texture2D:
	var art: String = CardCatalog.card(type).get("art", "")
	return load(art) as Texture2D if ResourceLoader.exists(art) else null


## 맞힌 카드를 옆으로 접었다가 다른 방해 카드로 편다.
func _flip(index: int) -> void:
	var button := _buttons[index]
	var slot := _slots[index]
	if slot.has_meta("flipping"):
		return
	Sfx.play(self, "deal", -6.0)
	# 뒤집는 동안은 _process 가 가로 크기를 건드리지 않는다(트윈이 맡는다).
	slot.set_meta("flipping", true)
	var tween := slot.create_tween()
	tween.tween_property(slot, "scale:x", 0.0, FLIP_HALF).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		# 지금 카드도 후보에서 빠진 채로 뽑으므로 같은 카드가 다시 나오지 않는다.
		_types[index] = _draw_type()
		button.texture_normal = _texture(_types[index])
		button.tooltip_text = String(CardCatalog.card(_types[index]).get("name", "")))
	tween.tween_property(slot, "scale:x", slot.scale.y, FLIP_HALF * 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: slot.remove_meta("flipping"))


func _process(delta: float) -> void:
	_time += delta
	var middle := Vector2(size.x * 0.5, size.y - 14.0)
	for index in range(_slots.size()):
		var slot := _slots[index]
		var offset: float = float(index) - (TILTS.size() - 1) * 0.5
		var target: float = 1.0 if index == _hovered else 0.0
		_rise[index] = move_toward(_rise[index], target, delta * 6.0)
		var rise: float = ease(_rise[index], -1.8)
		# 천천히 흔들리기(카드마다 박자가 조금 다르다).
		var sway: float = sin(_time * 0.9 + index * 1.7) * 1.2
		slot.rotation_degrees = TILTS[index] * (1.0 - rise * 0.45) + sway * (1.0 - rise)
		# 가운데 카드가 ARCH 만큼 높다(부채 둥근 윗선).
		var base := middle + Vector2(offset * SPACING, absf(offset) * ARCH - ARCH)
		slot.position = base - Vector2(CARD_SIZE.x * 0.5, CARD_SIZE.y) + Vector2(0, -rise * LIFT)
		var grow: float = lerpf(1.0, GROW, rise)
		# 뒤집는 중(scale.x 를 트윈이 다룬다)에는 세로만 맞춘다.
		slot.scale.y = grow
		if not slot.has_meta("flipping"):
			slot.scale.x = grow
		# 들린 카드가 맨 위에 그려진다.
		slot.z_index = 10 if index == _hovered else index
