extends Control
## 남이 카드를 쓴 순간의 알림(2026-12-03 HUD 시안 §4-5). 예전 상대 카드 묶음·"과녁 옆으로 날아오기"·킬로그 카드 줄을 대신한다.
##   화면 오른쪽 가로 줄에 카드 그림(건 사람 자리 색 빛)이 팝업처럼 튀어나와 SHOW_SECONDS 동안 있다가,
##   오른쪽 위 효과 칸의 그 아이콘 자리로 FOLD_SECONDS 동안 작아지며 날아간다. 누가 썼는지는 그 아이콘의 자리 기호가 알려 준다.
##   효과 칸에 그 아이콘이 없으면(즉시 카드·안 보이는 사람에게 건 카드) 제자리에서 흐려진다.
##   2026-12-03 사용자 요청: 카드 옆 이름·건 사람 글 판을 없애고, 과녁 옆이던 자리를 화면 오른쪽으로 옮겼다.
## 가로 줄(2026-12-03 사용자 시안 승인, output/hud-alert-row-draft-20261203/row_draft.gif): 최대 MAX_SHOWN 장.
##   첫 카드는 오른쪽 끝(ROW_RIGHT), 새 카드는 앞 카드의 왼쪽에 붙는다 — 이미 뜬 카드는 밀리지 않는다.
##   꽉 찬 뒤 새 카드가 오면 가장 오래된(가장 오른쪽) 카드가 바로 효과 칸으로 접혀 들어가고(선입선출),
##   남은 카드가 오른쪽으로 한 칸씩 짧게 옮겨 간 뒤 새 카드가 왼쪽 빈 칸에 뜬다.
## 새 카드는 card_effects["used_cards"] 장수가 늘어난 것으로 안다(라운드가 바뀌어 줄면 알리지 않는다).
## [붙이는 법] 화면 전체 Control 로 add_child 하고 매 프레임 watch() 를 부른다(ui/lounge_hud.gd).

const Style = preload("res://ui/lounge_style.gd")
const CardFaces = preload("res://game/card_round/cards/card_faces.gd")
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const EffectIcons = preload("res://ui/effect_icons.gd")
const Preferences = preload("res://ui/player_preferences.gd")

const POP_SECONDS: float = 0.22
const SHOW_SECONDS: float = 2.0
const FOLD_SECONDS: float = 0.4
## 카드 그림 크기 · 줄의 카드 사이 간격(카드 가운데끼리) · 한꺼번에 보일 최대 수.
const CARD := Vector2(120, 180)
const SPACING: float = CARD.x + 28.0
const MAX_SHOWN: int = 3
## 줄 오른쪽 끝 칸(가장 오래된 카드)의 가운데(화면 비율): 과녁 오른쪽, 효과 칸 아래. 3장이면 왼쪽으로 SPACING 씩.
const ROW_RIGHT := Vector2(0.895, 0.42)
## 빈 칸이 생겨 남은 카드가 옮겨 갈 때의 빠르기(클수록 빨리 붙는다, 1/초).
const SLIDE_RATE: float = 16.0
## 팝업: 이 크기에서 시작해 살짝 넘쳤다가(POP_OVERSHOOT) 제 크기로 돌아온다.
const POP_FROM: float = 0.55
const POP_OVERSHOOT: float = 0.12
## 카드 뒤 빛 두 겹: (번지는 너비 px, 진하기) — 넓고 옅은 겹 + 테두리에 붙은 좁고 진한 겹(밝은 벽 앞에서도 색이 보이게).
const GLOW_LAYERS: Array[Vector2] = [Vector2(34, 0.75), Vector2(9, 1.0)]
## 빛을 내는 판을 카드 안쪽으로 들이는 거리(px) — 판 자체는 카드에 가려 안 보인다.
const GLOW_INSET: float = 4.0
## 값 띠(+12 · ×2 · 괴물 목소리 …): 카드 아래쪽에 걸치는 높이 · 글자 크기 · 카드 아래 끝에서 내려오는 거리.
const VALUE_HEIGHT: float = 40.0
const VALUE_FONT: int = 28
const VALUE_DROP: float = 14.0

## (card, from_seat) → 효과 칸 아이콘 사각형. 비면 접혀 들어갈 곳이 없다.
var find_slot: Callable
## (card, from_seat) — 알림이 효과 칸에 다 접혀 들어왔다. 일찍 접힌 카드(선입선출)도 아이콘이 바로 보이게 한다(EffectIcons.release).
var landed: Callable

## peer_id → 지난번 used_cards 장수.
var _counts: Dictionary = {}
## 떠 있는 알림(오래된 순): {card, seat, age, node, x = 줄의 가운데 x, fold = 접히기 시작한 뒤 지난 초(-1 = 줄에 있음), from = 접히기 시작한 자리}.
var _alerts: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## 알림이 떠 있다가 접혀 들어오기까지 걸리는 시간 — 그동안 효과 칸의 그 아이콘은 숨겨 둔다(EffectIcons).
static func total_seconds() -> float:
	return SHOW_SECONDS + FOLD_SECONDS


## 매 프레임: 남이 새로 쓴 카드가 있으면 알림을 띄우고, 떠 있는 알림을 움직인다.
func watch(players: Array[MatchPlayer], me: int, delta: float) -> void:
	for player in players:
		var used: Array = player.card_effects.get("used_cards", [])
		var before: int = int(_counts.get(player.peer_id, -1))
		_counts[player.peer_id] = used.size()
		if before < 0 or used.size() <= before or player.peer_id == me:
			continue
		for index in range(before, used.size()):
			var card: int = (used[index] as Vector2i).x
			_add(card, player.seat, _value_of(players, card, player.seat))
	var order: int = 0
	for alert: Dictionary in _alerts:
		alert.age = float(alert.age) + delta
		if float(alert.fold) < 0.0 and float(alert.age) >= SHOW_SECONDS:
			_start_fold(alert)
		if float(alert.fold) < 0.0:
			_place(alert, order, delta)
			order += 1
		else:
			alert.fold = float(alert.fold) + delta
			_fold(alert)
	for alert: Dictionary in _alerts.filter(func(item: Dictionary) -> bool: return _gone(item)):
		(alert.node as Control).queue_free()
		if landed.is_valid():
			landed.call(int(alert.card), int(alert.seat))
	_alerts = _alerts.filter(func(item: Dictionary) -> bool: return not _gone(item))


func showing() -> int:
	return _alerts.size()


## 이 사람이 쓴 이 카드에서 정해진 값(효과 아이콘의 이름 칸, ui/effect_icons.gd). 이름 그대로면 값 카드가 아니다 → "".
## 같은 카드를 여러 번 썼으면 가장 최근 것(uid 가 큰 것).
func _value_of(players: Array[MatchPlayer], card: int, seat: int) -> String:
	var value: String = ""
	var newest: int = -1
	for player in players:
		for icon: Dictionary in player.card_effects.get("effect_icons", []):
			if int(icon.card) == card and int(icon.from) == seat and int(icon.uid) > newest:
				newest = int(icon.uid)
				value = str(icon.label)
	return "" if value == str(Catalog.card(card).name) else value


func _add(card: int, seat: int, value: String = "") -> void:
	var lined: Array = _alerts.filter(func(item: Dictionary) -> bool: return float(item.fold) < 0.0)
	if lined.size() >= MAX_SHOWN:
		_start_fold(lined.pop_front())
	var node := _build(card, seat, value)
	add_child(node)
	var alert := {"card": card, "seat": seat, "age": 0.0, "node": node, "x": _slot_x(lined.size()), "fold": -1.0, "from": Vector2.ZERO}
	_alerts.append(alert)
	_place(alert, lined.size(), 0.0)


static func _gone(alert: Dictionary) -> bool:
	return float(alert.fold) >= FOLD_SECONDS


## 줄 칸(0 = 오른쪽 끝, 가장 오래된 카드)의 가운데 x.
func _slot_x(index: int) -> float:
	return size.x * ROW_RIGHT.x - SPACING * index


func _start_fold(alert: Dictionary) -> void:
	alert.fold = 0.0
	alert.from = Vector2(float(alert.x), size.y * ROW_RIGHT.y)


## 알림 한 장: 건 사람 자리 색 빛 + 카드 그림.
## 빛은 카드 바로 뒤 판의 그림자(StyleBoxFlat shadow)다 — 카드 테두리에서 바깥으로 흐릿하게 번진다.
## (2026-12-03 사용자 지적: 예전 단색 둥근 판은 "종이로 오려 붙인 느낌".) 판 자체는 카드에 가려 안 보이게 GLOW_INSET 만큼 안쪽에 둔다.
func _build(card: int, seat: int, value: String) -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = CARD
	holder.pivot_offset = CARD * 0.5
	var tint: Color = PlayerLook.COLORS[seat % PlayerLook.COLORS.size()]
	for layer: Vector2 in GLOW_LAYERS:
		var glow := Panel.new()
		glow.position = Vector2.ONE * GLOW_INSET
		glow.size = CARD - Vector2.ONE * GLOW_INSET * 2.0
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var box := StyleBoxFlat.new()
		box.bg_color = tint
		box.set_corner_radius_all(10)
		box.shadow_color = Color(tint.lightened(0.2), layer.y)
		box.shadow_size = int(layer.x)
		glow.add_theme_stylebox_override("panel", box)
		holder.add_child(glow)
	var art := TextureRect.new()
	art.texture = CardFaces.face(card)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.size = CARD
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(art)
	if not value.is_empty():
		var band := Label.new()
		band.text = value
		band.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		band.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		band.add_theme_font_override("font", Style.font("heading"))
		band.add_theme_font_size_override("font_size", VALUE_FONT)
		band.add_theme_color_override("font_color", EffectIcons.GOOD)
		band.add_theme_stylebox_override("normal", Style.flat(Color(EffectIcons.PLATE.darkened(0.2), 0.92), Color(0, 0, 0, 0), 0, 12, 6, 0))
		band.position = Vector2(-6.0, CARD.y - VALUE_HEIGHT + VALUE_DROP)
		band.size = Vector2(CARD.x + 12.0, VALUE_HEIGHT)
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(band)
	return holder


## 카드 타이밍 기호(설명판·알림 공용): 다음 한 발 = 다트 · 이번 차례 = 3칸 고리 · 이번 라운드 = ◆ · 즉시 = 없음.
static func draw_unit(item: CanvasItem, center: Vector2, timing: int, color: Color) -> void:
	match timing:
		Catalog.Timing.NEXT_DART:
			EffectIcons.draw_dart_glyph(item, center, 11.0, color)
		Catalog.Timing.TURN:
			EffectIcons.draw_ring_segments(item, center, 12.0, 3, 3, color, Color(0, 0, 0, 0), 4.0)
		Catalog.Timing.ROUND:
			EffectIcons.draw_diamond(item, center, 9.0, EffectIcons.GOOD)


## 줄에 있는 카드: order 번째 칸으로 옮겨 가며(빈 칸이 생겼을 때만 움직인다) 팝업 크기로.
func _place(alert: Dictionary, order: int, delta: float) -> void:
	var node: Control = alert.node
	var target: float = _slot_x(order)
	alert.x = target if Preferences.reduced_motion else lerpf(float(alert.x), target, 1.0 - exp(-SLIDE_RATE * delta))
	var pop: float = clampf(float(alert.age) / POP_SECONDS, 0.0, 1.0)
	node.position = Vector2(float(alert.x), size.y * ROW_RIGHT.y) - CARD * 0.5
	node.scale = Vector2.ONE * (lerpf(POP_FROM, 1.0, ease(pop, 0.4)) + sin(pop * PI) * POP_OVERSHOOT)
	node.modulate.a = clampf(pop * 2.0, 0.0, 1.0)


## 접히는 카드: 효과 칸 아이콘 자리로 작아지며 간다. 아이콘이 없으면 제자리에서 흐려진다.
func _fold(alert: Dictionary) -> void:
	var node: Control = alert.node
	var t: float = clampf(float(alert.fold) / FOLD_SECONDS, 0.0, 1.0)
	var home: Vector2 = (alert.from as Vector2) - CARD * 0.5
	var slot: Rect2 = find_slot.call(int(alert.card), int(alert.seat)) if find_slot.is_valid() else Rect2()
	if slot.size == Vector2.ZERO or Preferences.reduced_motion:
		node.position = home
		node.scale = Vector2.ONE
		node.modulate.a = 1.0 - t
		return
	# 카드 가운데가 아이콘 가운데로, 카드 너비가 아이콘 지름까지 줄어든다.
	var eased: float = ease(t, -2.0)
	node.scale = Vector2.ONE * lerpf(1.0, EffectIcons.ICON / CARD.x, eased)
	node.position = home.lerp(slot.get_center() - CARD * 0.5, eased)
	node.modulate.a = 1.0 - smoothstep(0.75, 1.0, t)
