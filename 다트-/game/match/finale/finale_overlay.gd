extends CanvasLayer
## 마무리 무대 위에 뜨는 글자: 벌칙 뽑기(이름이 위에서 아래로 굴러가다 멈춘다) · 막 이름 · 조작 안내 · 건너뛰기.
## 판을 깔지 않고 글자만 쓴다(경기 HUD 와 같은 외곽선 글자, ui/lounge_style.gd hud_label).

const Style = preload("res://ui/lounge_style.gd")
const LoungeHud = preload("res://ui/lounge_hud.gd")
const Preferences = preload("res://ui/player_preferences.gd")
## 뽑기: 굴러가는 시간(초) · 지나가는 이름 수 · 이름 사이 간격(px).
const REEL_SECONDS: float = 2.3
const REEL_COUNT: int = 17
const REEL_GAP: float = 74.0
const TITLE_SECONDS: float = 2.2

var _root := Control.new()
var _who: Label
var _title: Label
var _reel := Control.new()
var _names: Array[Label] = []
var _pool: Array[String] = []
var _picked: String = ""
var _keys := HBoxContainer.new()
var _skip: Label
var _cross: Label
var _note: Label
var _note_at: float = -9.0
var _shown_step: int = -99


func _ready() -> void:
	layer = 12
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_who = _line(54)
	_title = _line(76)
	_reel.clip_contents = true
	_reel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_reel)
	for index in range(5):
		var row: Label = Style.hud_label(_reel, "", 58)
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_names.append(row)
	_keys.add_theme_constant_override("separation", 26)
	_root.add_child(_keys)
	_skip = Style.hud_label(_root, "", 22, Style.CREAM)
	_cross = Style.hud_label(_root, "+", 54, Style.CREAM)
	_note = _line(64)
	_note.add_theme_color_override("font_color", Style.GOLD)


func _line(size: int) -> Label:
	var item: Label = Style.hud_label(_root, "", size)
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return item


## 뽑기를 시작한다. pool = 나올 수 있는 이름들 · picked = 멈출 이름.
func start_reel(who: String, pool: Array[String], picked: String) -> void:
	_pool = pool
	_picked = picked
	_shown_step = -99
	_who.text = who
	_who.add_theme_color_override("font_color", Style.PINK)
	_title.text = ""
	_reel.visible = true
	set_keys([])


func start_title(who: String, title: String, tint: Color) -> void:
	_reel.visible = false
	_note.text = ""
	_who.text = who
	_who.add_theme_color_override("font_color", tint)
	_title.text = title


func set_keys(pairs: Array) -> void:
	for child in _keys.get_children():
		child.queue_free()
	for pair: Array in pairs:
		_keys.add_child(LoungeHud._key_chip(pair[0], pair[1]))


## 한마디를 띄운다. at = 지금 시각(초).
func announce(text: String, at: float) -> void:
	_note.text = text
	_note_at = at


## 이번 프레임. skips = 건너뛰기를 누른 사람 수 / 사람 수(0 이면 안내를 숨긴다).
func tick(t: float, skips: int, humans: int, aiming: bool) -> void:
	var extent: Vector2 = get_viewport().get_visible_rect().size
	var ratio: float = Preferences.ui_scale * clampf(extent.y / 1080.0, 0.6, 2.0)
	_root.scale = Vector2.ONE * ratio
	_root.size = extent / ratio
	var wide: float = _root.size.x
	var tall: float = _root.size.y
	_who.size = Vector2(wide, 0.0)
	_title.size = Vector2(wide, 0.0)
	if _reel.visible:
		_who.modulate.a = clampf(t / 0.2, 0.0, 1.0)
		_who.position = Vector2(0.0, tall * 0.03)
		_roll(t, wide, tall)
	else:
		var fade: float = clampf(t / 0.15, 0.0, 1.0) * clampf((TITLE_SECONDS - t) / 0.4, 0.0, 1.0)
		var land: float = 1.0 + 0.35 * exp(-t * 14.0)
		_who.modulate.a = fade
		_title.modulate.a = fade
		_who.position = Vector2(0.0, tall * 0.035)
		_title.position = Vector2(0.0, tall * 0.035 + 66.0)
		_title.pivot_offset = Vector2(wide * 0.5, 46.0)
		_title.scale = Vector2.ONE * land
	_skip.visible = humans > 0
	if _skip.visible:
		_skip.text = "Space  건너뛰기" if humans < 2 else "Space  건너뛰기  %d/%d" % [skips, humans]
		_skip.position = Vector2(wide - _skip.get_combined_minimum_size().x - 34.0, tall - 62.0)
	_keys.position = Vector2((wide - _keys.get_combined_minimum_size().x) * 0.5, tall - 96.0)
	_cross.visible = aiming
	if aiming:
		_cross.position = Vector2(wide, tall) * 0.5 - _cross.get_combined_minimum_size() * 0.5
	var noted: float = t - _note_at
	_note.modulate.a = clampf(noted / 0.12, 0.0, 1.0) * clampf((1.9 - noted) / 0.3, 0.0, 1.0)
	_note.size = Vector2(wide, 0.0)
	_note.position = Vector2(0.0, tall * 0.13)


## 결과 화면이 떴다: 마지막 장면만 남기고 글자는 모두 거둔다.
func clear() -> void:
	_reel.visible = false
	_skip.visible = false
	_who.text = ""
	_title.text = ""
	_note.text = ""
	_cross.visible = false
	set_keys([])


## 굴러가는 이름의 지금 자리(정수 = 한 이름이 가운데에 왔다).
static func reel_at(t: float) -> float:
	return REEL_COUNT * (1.0 - pow(1.0 - clampf(t / REEL_SECONDS, 0.0, 1.0), 2.6))


func _roll(t: float, wide: float, tall: float) -> void:
	_reel.position = Vector2(0.0, tall * 0.03 + 62.0)
	_reel.size = Vector2(wide, REEL_GAP * 3.0)
	var at: float = reel_at(t)
	var step: int = floori(at)
	var done: bool = t >= REEL_SECONDS
	for index in range(_names.size()):
		var order: int = step + index - 2
		var row: Label = _names[index]
		if step != _shown_step:
			row.text = _name_at(order)
		var off: float = float(order) - at
		row.size = Vector2(wide, 0.0)
		row.position = Vector2(0.0, REEL_GAP * (1.0 - off) - 4.0)
		row.modulate.a = clampf(1.0 - absf(off) * 0.72, 0.0, 1.0) * (0.0 if done and absf(off) > 0.5 else 1.0)
		var big: float = 1.0 + 0.32 * exp(-(t - REEL_SECONDS) * 9.0) if done and absf(off) < 0.5 else 1.0
		row.pivot_offset = Vector2(wide * 0.5, REEL_GAP * 0.5)
		row.scale = Vector2.ONE * (big * (1.0 if not done else 1.18))
	if step != _shown_step or done:
		for index in range(_names.size()):
			_names[index].add_theme_color_override("font_color", Style.GOLD if done else Style.CREAM)
	_shown_step = step


func _name_at(order: int) -> String:
	if order == REEL_COUNT or _pool.is_empty():
		return _picked
	return _pool[posmod(order * 3 + 1, _pool.size())]
