extends VBoxContainer
## [개발자 탭 · 카드 조합 테스트] 한 사람 줄: 쓰는 사람 + 고른 카드 → 받는 사람. 카드 이름을 누르면 5종류 탭과 그 종류의 카드가,
## 받는 사람을 누르면 사람 이름이 바로 아래에 펼쳐진다. 카드를 고르면 이어서 받는 사람을 묻는다.
## (2026-12-20 사용자 "화살표로 하나씩 넘기면 원하는 카드를 찾기 번거롭다" → 카드 종류 탭)
## class_name 을 만들지 않고 preload 로 부른다. 고르기만 하고, 테스트 시작은 설정 창(settings_panel.gd)이 한다.

const Sign = preload("res://ui/sign_parts.gd")
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")

const NO_CARD: int = -1
const NO_CARD_TEXT: String = "카드 없음"
const HEAD_HEIGHT: float = 64.0
const INDENT: int = 24
## 카드 분류 색은 카드 바탕용이라 어둡다. 어두운 설정 창에서 보이게 밝히는 정도.
const TINT_LIFT: float = 0.4

## 카드를 골랐다(NO_CARD = 카드 없음).
signal picked(type: int)
## 받는 사람을 골랐다(peer ID).
signal targeted(peer_id: int)
## 목록을 펼쳤다(설정 창이 다른 사람 목록을 접는다).
signal opened

var _source: int
## peer ID → 이름.
var _people: Dictionary
## 카드 번호 → 실제로 걸리는 사람(MatchController.card_test_target).
var _resolve: Callable
var _type: int = NO_CARD
var _head: Sign.SignText
var _arrow: Label
var _target: Sign.SignText
var _target_list: MarginContainer
var _list: MarginContainer
var _tabs: Array[Sign.SignText] = []
var _pages: Array[HFlowContainer] = []
## 카드 번호 → 단추(NO_CARD 포함).
var _cards: Dictionary = {}


func _init(source: int, people: Dictionary, type: int, resolve: Callable, name_width: float, width: float) -> void:
	_source = source
	_people = people
	_resolve = resolve
	_type = type if Catalog.is_available(type) else NO_CARD
	custom_minimum_size.x = width
	add_theme_constant_override("separation", 2)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 18)
	line.custom_minimum_size.y = HEAD_HEIGHT
	add_child(line)
	var who_label: Label = Sign.label(line, str(people[source]), 28)
	who_label.custom_minimum_size.x = name_width
	who_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_head = Sign.SignText.new(_card_text(), 26)
	_head.toggle_mode = true
	_head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_head.toggled.connect(_show_list)
	line.add_child(_head)
	_arrow = Sign.label(line, "→", 26, Sign.MUTED)
	_arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_target = Sign.SignText.new("", 26)
	_target.toggle_mode = true
	_target.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_target.toggled.connect(_show_targets)
	line.add_child(_target)
	_build_list(width - INDENT)
	_target_list = MarginContainer.new()
	_target_list.add_theme_constant_override("margin_left", INDENT)
	_target_list.add_theme_constant_override("margin_bottom", 14)
	_target_list.visible = false
	add_child(_target_list)
	_refresh_target()


func close() -> void:
	_head.button_pressed = false
	_target.button_pressed = false


## 받는 사람을 고를 수 있는 카드인가(과녁 카드 · 대상 없는 카드는 정해져 있다).
func _can_aim() -> bool:
	return _type != NO_CARD and Catalog.reach(_type) in [Catalog.Reach.OTHERS, Catalog.Reach.ANYONE]


func _refresh_target() -> void:
	_arrow.visible = _type != NO_CARD
	_target.visible = _type != NO_CARD
	if _type == NO_CARD:
		return
	_target.disabled = not _can_aim()
	match Catalog.reach(_type):
		Catalog.Reach.BOARD: _target.text = "내 과녁"
		Catalog.Reach.NONE: _target.text = "대상 없음"
		_: _target.text = _person(int(_resolve.call(_type)))
	_target.set_tag("")


func _person(peer_id: int) -> String:
	return "자신" if peer_id == _source and _people[peer_id] != "나" else str(_people[peer_id])


func _build_list(width: float) -> void:
	_list = MarginContainer.new()
	_list.add_theme_constant_override("margin_left", INDENT)
	_list.add_theme_constant_override("margin_bottom", 14)
	_list.visible = false
	add_child(_list)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_list.add_child(column)
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 12)
	column.add_child(tab_row)
	var tab_group := ButtonGroup.new()
	var card_group := ButtonGroup.new()
	for category in range(CardHandRules.CATEGORY_NAMES.size()):
		tab_row.add_child(_tab(category, tab_group))
		var page := HFlowContainer.new()
		page.add_theme_constant_override("h_separation", 14)
		page.add_theme_constant_override("v_separation", 4)
		page.custom_minimum_size.x = width
		page.visible = false
		column.add_child(page)
		_pages.append(page)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_row.add_child(space)
	var none: Sign.SignText = _card_button(NO_CARD, NO_CARD_TEXT, card_group)
	none.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tab_row.add_child(none)
	for type in range(Catalog.count()):
		if Catalog.is_available(type):
			_pages[int(Catalog.card(type).category)].add_child(_card_button(type, str(Catalog.card(type).name), card_group))


## 종류 탭: 낱말 + 그 종류 카드 색 밑줄.
func _tab(category: int, group: ButtonGroup) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var word := Sign.SignText.new(CardHandRules.CATEGORY_NAMES[category], 24)
	word.toggle_mode = true
	word.button_group = group
	word.toggled.connect(func(on: bool) -> void:
		word.selected = on
		_pages[category].visible = on)
	box.add_child(word)
	_tabs.append(word)
	var tint := ColorRect.new()
	tint.color = Catalog.CATEGORY_COLORS[category].lightened(TINT_LIFT)
	tint.custom_minimum_size.y = 4
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tint)
	return box


func _card_button(type: int, text: String, group: ButtonGroup) -> Sign.SignText:
	var word := Sign.SignText.new(text, 22)
	word.toggle_mode = true
	word.button_group = group
	word.toggled.connect(func(on: bool) -> void: word.selected = on)
	word.button_pressed = type == _type
	# 이미 고른 카드를 다시 눌러도 접히게 toggled 가 아니라 pressed 를 듣는다.
	word.pressed.connect(_pick.bind(type))
	_cards[type] = word
	return word


func _card_text() -> String:
	return NO_CARD_TEXT if _type == NO_CARD else str(Catalog.card(_type).name)


func _pick(type: int) -> void:
	_type = type
	_head.text = _card_text()
	# 글자 폭을 다시 잰다.
	_head.set_tag("")
	close()
	picked.emit(type)
	_refresh_target()
	if _can_aim():
		_target.button_pressed = true


func _aim_at(peer_id: int) -> void:
	targeted.emit(peer_id)
	_refresh_target()
	close()


## 받는 사람 고르기. 카드마다 고를 수 있는 사람이 달라 펼칠 때마다 다시 만든다.
func _show_targets(on: bool) -> void:
	_target.selected = on
	_target_list.visible = on
	if not on:
		return
	_head.button_pressed = false
	for old: Node in _target_list.get_children():
		old.queue_free()
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 14)
	_target_list.add_child(row)
	var current: int = int(_resolve.call(_type))
	for peer_id: int in _people:
		if peer_id == _source and Catalog.reach(_type) == Catalog.Reach.OTHERS:
			continue
		var word := Sign.SignText.new(_person(peer_id), 24)
		word.toggle_mode = true
		word.button_pressed = peer_id == current
		word.selected = peer_id == current
		word.pressed.connect(_aim_at.bind(peer_id))
		row.add_child(word)
	opened.emit()


## 펼칠 때는 고른 카드의 종류부터 보여 준다(카드 없음이면 보던 종류, 처음이면 첫 종류).
func _show_list(on: bool) -> void:
	_head.selected = on
	_list.visible = on
	if not on:
		return
	_target.button_pressed = false
	if _type != NO_CARD:
		_tabs[int(Catalog.card(_type).category)].button_pressed = true
	elif not _pages.any(func(page: HFlowContainer) -> bool: return page.visible):
		_tabs[0].button_pressed = true
	opened.emit()
