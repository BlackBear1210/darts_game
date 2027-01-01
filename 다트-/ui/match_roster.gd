extends Control
## 경기 중 왼쪽 위 플레이어 이름 목록(2026-12-03 HUD 시안 §2). 자리 기호(자리 색) + 이름만 — 점수는 벽 점수판이 맡는다.
## 지금 던지는 사람 줄 = 금색 띠 + 금색 이름, 내 이름 옆 = 작은 "나" 칩.
## [붙이는 법] add_child 하고 매 프레임 show_players() 를 부른다(ui/lounge_hud.gd). 바뀐 것이 있을 때만 다시 그린다.

const Style = preload("res://ui/lounge_style.gd")
const EffectIcons = preload("res://ui/effect_icons.gd")

const WIDTH: float = 230.0
const ROW: float = 38.0
const PAD: float = 7.0
const NAME_SIZE: int = 19
const ACTIVE_BAND := Color(0.91, 0.75, 0.36, 0.16)
const ME_CHIP := Color(0.96, 0.93, 0.87, 0.12)

## 줄마다 [자리, 이름, 던지는 중, 나].
var _rows: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_players(players: Array[MatchPlayer], active: MatchPlayer, me: int) -> void:
	var rows: Array = []
	for player in players:
		rows.append([player.seat, player.display_name, player == active, player.peer_id == me])
	size = Vector2(WIDTH, PAD * 2.0 + ROW * rows.size())
	if rows == _rows:
		return
	_rows = rows
	queue_redraw()


func _draw() -> void:
	if _rows.is_empty():
		return
	var box := StyleBoxFlat.new()
	box.bg_color = EffectIcons.PLATE
	box.set_corner_radius_all(EffectIcons.PLATE_RADIUS)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	var font: Font = Style.font("heading")
	for index in range(_rows.size()):
		var row: Array = _rows[index]
		var middle: float = PAD + ROW * index + ROW * 0.5
		var throwing: bool = row[2]
		if throwing:
			draw_rect(Rect2(6, middle - 16, WIDTH - 12, 32), ACTIVE_BAND)
			draw_rect(Rect2(6, middle - 16, 4, 32), EffectIcons.GOOD)
		EffectIcons.draw_seat_badge(self, Vector2(30, middle), int(row[0]), 12.0)
		var name: String = tr(str(row[1]))
		var name_color: Color = EffectIcons.GOOD if throwing else Style.CREAM
		draw_string(font, Vector2(52, middle + 7), name, HORIZONTAL_ALIGNMENT_LEFT, WIDTH - 100.0, NAME_SIZE, name_color)
		if row[3]:
			var name_width: float = minf(font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x, WIDTH - 100.0)
			var me_word: String = tr("나")
			var me_half: float = maxf(7.0, font.get_string_size(me_word, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x * 0.5)
			var chip := Vector2(52 + name_width + 15 + me_half, middle)
			var chip_box := StyleBoxFlat.new()
			chip_box.bg_color = ME_CHIP
			chip_box.border_color = Color(EffectIcons.SOFT, 0.55)
			chip_box.set_border_width_all(1)
			chip_box.set_corner_radius_all(11)
			draw_style_box(chip_box, Rect2(chip - Vector2(me_half + 7, 11), Vector2(me_half * 2 + 14, 22)))
			draw_string(font, chip + Vector2(-me_half, 5), me_word, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, EffectIcons.SOFT)
