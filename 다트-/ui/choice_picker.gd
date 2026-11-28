extends VBoxContainer
## 값을 고르는 카드(정밀 조정 +5 / −5 · 홀짝 홀 / 짝)를 꺼내 들면 조준점 아래에 뜨는 큰 두 칸(2026-11-28 사용자 요청
## "+5와 −5를 고르는 HUD 가 잘 안 보인다 · 홀짝도"). 예전에는 오른쪽 아래 카드 설명 속 한 줄("Z ◀ +5 ▶ X")뿐이었다.
##
##   ┌Z──────┐ ┌X──────┐   칸 왼쪽 위 작은 키캡 — Z = 왼쪽 칸, X = 오른쪽 칸(바로 고른다. 넘기기가 아니다)
##   │  +5   │ │  −5   │   고른 칸은 금색으로 채워지고 조금 커진다. 아직 안 골랐으면 두 칸이 같은 모양이다.
##   └───────┘ └───────┘
##     Z · X 로 고르기      아래 안내(아직 안 골랐으면 깜빡인다 → 고르면 "F 로 쓰기")
##
## 카드 이름은 오른쪽 아래 카드 설명이 이미 크게 보여 주므로 여기 다시 쓰지 않는다(과녁 아래 공간을 덜 가린다).
## 화면에 그리기만 한다 — 고른 값은 방장 상태(card_effects["choice"])에서 받고, 키는 LoungeHud 가 받는다.

const Style = preload("res://ui/lounge_style.gd")
## 칸 하나의 크기(px, HUD 배율 전).
const TILE := Vector2(132, 92)
## 고른 칸이 커지는 배율과 따라가는 빠르기.
const PICKED_SCALE: float = 1.08
const FOLLOW: float = 14.0
const KEYS: Array[String] = ["Z", "X"]

var _tiles: Array[PanelContainer] = []
var _values: Array[Label] = []
var _keys: Array[Label] = []
var _hint: Label
var _chosen: int = -2
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 8)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	for index in range(2):
		var tile := PanelContainer.new()
		tile.custom_minimum_size = TILE
		tile.pivot_offset = TILE / 2.0
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tile)
		var value := Label.new()
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value.add_theme_font_override("font", Style.font("heading"))
		value.add_theme_font_size_override("font_size", 50)
		tile.add_child(value)
		# 키캡은 칸 안 왼쪽 위 모서리에 겹쳐 둔다(칸 아래 줄을 따로 쓰지 않아 세로 공간을 아낀다).
		var key := Label.new()
		key.text = KEYS[index]
		key.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		key.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		key.add_theme_font_override("font", Style.font("heading"))
		key.add_theme_font_size_override("font_size", 17)
		tile.add_child(key)
		_tiles.append(tile)
		_values.append(value)
		_keys.append(key)
	_hint = Style.hud_label(self, "", 19, Style.CREAM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## 보일 값을 바꾼다. options = 두 칸 글자, chosen = 고른 칸(-1 = 아직), hint = 아래 안내.
func show_choice(options: Array[String], chosen: int, hint: String) -> void:
	for index in range(_values.size()):
		_values[index].text = options[index] if index < options.size() else ""
	_hint.text = hint
	if chosen != _chosen:
		_chosen = chosen
		_paint()


func _process(delta: float) -> void:
	if not visible: return
	_time += delta
	var weight: float = 1.0 - exp(-FOLLOW * delta)
	for index in range(_tiles.size()):
		var want: float = PICKED_SCALE if index == _chosen else 1.0
		_tiles[index].scale = _tiles[index].scale.lerp(Vector2.ONE * want, weight)
	# 아직 안 골랐으면 안내를 천천히 깜빡여 눈길을 끈다.
	_hint.modulate.a = 1.0 if _chosen >= 0 else 0.55 + 0.45 * absf(sin(_time * 3.0))


## 고른 칸 = 금색 바탕·잉크 글자, 안 고른 칸 = 어두운 반투명 바탕·크림 글자(다른 칸을 골랐으면 흐리게).
func _paint() -> void:
	for index in range(_tiles.size()):
		var picked: bool = index == _chosen
		var fill: Color = Style.GOLD if picked else Color(Style.INK, 0.72)
		var edge: Color = Style.CREAM if picked else Color(Style.GOLD, 0.65)
		_tiles[index].add_theme_stylebox_override("panel", Style.flat(fill, edge, 3, 14, 8, 4))
		var ink: Color = Style.INK if picked else Style.CREAM
		_values[index].add_theme_color_override("font_color", ink)
		_keys[index].add_theme_color_override("font_color", Color(ink, 0.8))
		_values[index].modulate.a = 1.0 if picked or _chosen < 0 else 0.6
