extends Control
## 누가 누구에게 카드를 썼는지 알리는 곳(2026-12-26 회의: "좌측 위에 카드 아이콘 · 우측 카드 아래에 누가 누구에게" + 한 더미로 묶기).
## 화면 오른쪽에 카드가 날아와 한 더미로 겹치고, 글은 여러 장이어도 카드 아래 한 줄뿐이다.
##   나에게 온 카드   큰 더미(위) · 토마토색 이름표 "● 하린 → 나". 여러 사람이 썼으면 자리 기호만 늘어놓는다.
##   그 밖의 카드     그 아래 작은 더미 · 크림색 이름표. 내가 쓴 카드는 조금 크게.
## 마지막 한 장까지 읽을 시간(SHOW_SECONDS)이 지나면 더미째 접힌다: 나에게 온 것은 오른쪽 위 효과 칸(ui/effect_icons.gd)의
## 그 아이콘 자리로 작아지며 들어가고, 그 밖의 것은 제자리에서 흐려진다(걸린 효과는 왼쪽 위 점수 줄에 남는다 — ui/turn_hud.gd).
## [붙이는 법] 화면 전체 Control 로 add_child 하고 game 을 넣은 뒤 매 프레임 watch() 를 부른다(ui/lounge_hud.gd).

const Style = preload("res://ui/lounge_style.gd")
const Look = preload("res://ui/ui_look.gd")
const CardFaces = preload("res://game/card_round/cards/card_faces.gd")
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const EffectIcons = preload("res://ui/effect_icons.gd")
const Preferences = preload("res://ui/player_preferences.gd")

## 날아와 자리 잡는 시간 · 마지막 장이 떠 있는 시간 · 접히는 시간 · 한 더미에 연달아 들어올 때의 간격(초).
const ENTER_SECONDS: float = 0.28
const SHOW_SECONDS: float = 1.7
const FOLD_SECONDS: float = 0.36
const GAP_SECONDS: float = 0.45
## 카드 그림 크기 · 큰 더미의 가운데(화면 비율): 과녁 오른쪽, 효과 칸 아래.
const CARD := Vector2(120, 180)
const PILE_AT := Vector2(0.895, 0.42)
## 뒤 카드가 비켜나는 거리 · 기우는 각(라디안) · 한 더미에 보이는 최대 장수(넘치면 가장 오래된 것부터 접힌다).
const PILE_STEP := Vector2(-30, -5)
const PILE_TURN: float = -0.055
const PILE_MAX: int = 4
## 카드 크기 배율: 나에게 온 것 · 내가 쓴 것 · 남끼리 주고받은 것.
const MINE_SCALE: float = 1.0
const GIVEN_SCALE: float = 0.86
const OTHERS_SCALE: float = 0.68
const START_SCALE: float = 0.4
## 자리가 바뀔 때 따라가는 빠르기(클수록 빨리 붙는다, 1/초).
const SLIDE_RATE: float = 16.0
## 이름표: 글자 크기(큰 더미 · 작은 더미) · 카드와의 틈 · 이 글자 수를 넘는 이름은 줄인다.
const LABEL_FONT: int = 23
const LABEL_FONT_SMALL: int = 19
const LABEL_GAP: float = 14.0
const NAME_LENGTH: int = 8
## 카드 뒤 빛 두 겹: (번지는 너비 px, 진하기) — 넓고 옅은 겹 + 테두리에 붙은 좁고 진한 겹(밝은 벽 앞에서도 색이 보이게).
const GLOW_LAYERS: Array[Vector2] = [Vector2(34, 0.75), Vector2(9, 1.0)]
## 빛을 내는 판을 카드 안쪽으로 들이는 거리(px) — 판 자체는 카드에 가려 안 보인다.
const GLOW_INSET: float = 4.0
## 값 띠(+12 · ×2 · 괴물 목소리 …): 카드 아래쪽에 걸치는 높이 · 글자 크기 · 카드 아래 끝에서 내려오는 거리.
const VALUE_HEIGHT: float = 40.0
const VALUE_FONT: int = 28
const VALUE_DROP: float = 14.0

var game: Node
## (card, from_seat) → 효과 칸 아이콘 사각형. 비면 접혀 들어갈 곳이 없다.
var find_slot: Callable
## (card, from_seat) — 알림이 다 접혔다. 기다리던 아이콘을 바로 보이게 한다(EffectIcons.release).
var landed: Callable

var _controller: Object
var _clock: float = 0.0
## 더미 둘: 나에게 온 것 [0] · 그 밖 [1]. 한 장(오래된 순) = {card, caster(peer), seat, mine, given, goal(받는 사람 글),
## node, age, start, at, size, turn, fold = 접히기 시작한 뒤 지난 초(-1 = 더미에 있음), from, from_size}.
var _piles: Array[Array] = [[], []]
var _waiting: Array[Dictionary] = []
var _last_in: Array[float] = [-GAP_SECONDS, -GAP_SECONDS]
## 작은 더미의 가운데 y(큰 더미가 있으면 그 아래로 내려간다).
var _small_y: float = 0.0
var _boxes: Dictionary = {}
var _drawn: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 카드 그림을 작게 그려도 도트처럼 깨지지 않게 줄인 그림(mipmap)을 쓴다.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visibility_changed.connect(_clear)


## 한 장이 떠서 다 접히기까지 걸리는 시간.
static func total_seconds() -> float:
	return SHOW_SECONDS + FOLD_SECONDS


## 매 프레임: 기다리던 카드를 하나씩 더미에 올리고, 떠 있는 카드를 움직인다.
func watch(delta: float) -> void:
	_clock += delta
	if game.controller != _controller:
		_controller = game.controller
		_controller.card_played.connect(_on_card)
	for entry: Dictionary in _waiting.duplicate():
		var pile: int = _pile_of(entry)
		if _clock - _last_in[pile] >= GAP_SECONDS:
			_last_in[pile] = _clock
			_waiting.erase(entry)
			_enter(entry)
	_step(delta)
	# 떠 있는 동안과 막 사라진 다음 한 번만 다시 그린다.
	if showing() > 0 or _drawn:
		_drawn = showing() > 0
		queue_redraw()


## 이 카드가 아직 접혀 들어가지 않았는가. 그동안 효과 칸은 그 아이콘을 숨긴다(EffectIcons.announced).
func holds(card: int, from_seat: int) -> bool:
	return (_waiting + _piles[0] + _piles[1]).any(func(entry: Dictionary) -> bool: return int(entry.card) == card and int(entry.seat) == from_seat)


func showing() -> int:
	return _piles[0].size() + _piles[1].size()


static func _pile_of(entry: Dictionary) -> int:
	return 0 if entry.mine else 1


## 경기가 끝나 숨으면 비운다 — 다음 경기에 지난 카드가 다시 뜨지 않게.
func _clear() -> void:
	if visible:
		return
	for entry: Dictionary in _waiting + _piles[0] + _piles[1]:
		if entry.has("node"): entry.node.queue_free()
		if landed.is_valid(): landed.call(int(entry.card), int(entry.seat))
	_waiting.clear()
	for pile: Array in _piles: pile.clear()


## 아직 접히기 시작하지 않은 카드들.
func _lying(pile: int) -> Array:
	return _piles[pile].filter(func(entry: Dictionary) -> bool: return float(entry.fold) < 0.0)


## [모든 화면] 누가 카드를 썼다(MatchController.card_played).
func _on_card(data: Dictionary) -> void:
	var state: MatchState = game.controller.state
	var me: int = game.controller.local_peer_id
	var caster: MatchPlayer = state.find_player(int(data.get("caster", 0)))
	var card: int = int(data.get("type", -1))
	if not visible or caster == null or card < 0 or card >= Catalog.count():
		return
	var target: int = int(data.get("target", 0))
	var given: bool = caster.peer_id == me
	var goal: String = "모두" if target == 0 else _name_of(target)
	# 정전 중에 내가 맞힌 사람은 윤곽만 보인다 → 알림으로도 누구였는지 알려 주지 않는다(LoungeHud._shown_name 과 같은 규칙).
	if given and target != 0 and target != me and game.lights_out: goal = "누군가"
	_waiting.append({"card": card, "caster": caster.peer_id, "seat": caster.seat, "mine": target == me and not given, "given": given, "goal": goal})


func _enter(entry: Dictionary) -> void:
	var node := _build(entry.card, entry.seat, _value_of(entry.card, entry.seat))
	add_child(node)
	var start: Vector2 = _start_point(int(entry.caster))
	entry.merge({"node": node, "age": 0.0, "fold": -1.0, "turn": 0.0, "start": start, "at": start, "size": START_SCALE})
	_piles[_pile_of(entry)].append(entry)


## 쓴 사람이 화면 오른쪽에 보이면 그 머리에서, 아니면 화면 오른쪽 밖에서 들어온다(과녁 앞을 지나지 않게).
func _start_point(caster: int) -> Vector2:
	var side := Vector2(size.x + CARD.x, size.y * PILE_AT.y)
	var actor := game.actors.get(caster) as PlayerView
	var camera: Camera3D = game.camera
	if caster == game.controller.local_peer_id or actor == null or camera == null or camera.is_position_behind(actor.name_anchor()):
		return side
	var point: Vector2 = camera.unproject_position(actor.name_anchor()) / maxf(get_global_transform().get_scale().x, 0.01)
	return point if Rect2(Vector2.ZERO, size).has_point(point) and point.x > size.x * 0.6 else side


## 이 사람이 쓴 이 카드에서 정해진 값(효과 아이콘의 이름 칸, ui/effect_icons.gd). 이름 그대로면 값 카드가 아니다 → "".
## 같은 카드를 여러 번 썼으면 가장 최근 것(uid 가 큰 것).
func _value_of(card: int, seat: int) -> String:
	var value: String = ""
	var newest: int = -1
	for player: MatchPlayer in game.controller.state.players:
		for icon: Dictionary in player.card_effects.get("effect_icons", []):
			if int(icon.card) == card and int(icon.from) == seat and int(icon.uid) > newest:
				newest = int(icon.uid)
				value = str(icon.label)
	return "" if value == str(Catalog.card(card).name) else value


# ─────────────────────────────── 움직임 ───────────────────────────────

func _step(delta: float) -> void:
	var main: Vector2 = size * PILE_AT
	var below: float = main.y
	if not _lying(0).is_empty():
		below += CARD.y * 0.5 + LABEL_GAP + LABEL_FONT + 16.0 + 27.0 + CARD.y * OTHERS_SCALE * 0.5
	_small_y = below if _piles[1].is_empty() or Preferences.reduced_motion else lerpf(_small_y, below, 1.0 - exp(-SLIDE_RATE * delta))
	for pile in range(2):
		var lying: Array = _lying(pile)
		var center := Vector2(main.x, main.y if pile == 0 else _small_y)
		var over: bool = not lying.is_empty() and float(lying[-1].age) >= SHOW_SECONDS and not _waiting.any(func(entry: Dictionary) -> bool: return _pile_of(entry) == pile)
		for entry: Dictionary in _piles[pile].duplicate():
			var depth: int = lying.size() - 1 - lying.find(entry)
			if float(entry.fold) < 0.0 and not over and depth < PILE_MAX:
				var scale_to: float = _scale_of(lying[-1])
				_lay(entry, center + PILE_STEP * depth * scale_to, scale_to, PILE_TURN * depth, delta)
			elif _fold(entry, delta):
				_piles[pile].erase(entry)


## 더미 크기는 맨 위(가장 새) 카드가 정한다.
static func _scale_of(top: Dictionary) -> float:
	if top.mine: return MINE_SCALE
	return GIVEN_SCALE if top.given else OTHERS_SCALE


func _lay(entry: Dictionary, goal: Vector2, scale_to: float, turn: float, delta: float) -> void:
	entry.age = float(entry.age) + delta
	var k: float = clampf(float(entry.age) / ENTER_SECONDS, 0.0, 1.0)
	if Preferences.reduced_motion:
		entry.at = goal
		entry.size = scale_to
		entry.turn = turn
	elif k < 1.0:
		var eased: float = 1.0 - pow(1.0 - k, 3.0)
		entry.at = (entry.start as Vector2).lerp(goal, eased)
		entry.size = lerpf(START_SCALE, scale_to, eased) + sin(k * PI) * 0.06
		entry.turn = turn
	else:
		var follow: float = 1.0 - exp(-SLIDE_RATE * delta)
		entry.at = (entry.at as Vector2).lerp(goal, follow)
		entry.size = lerpf(float(entry.size), scale_to, follow)
		entry.turn = lerpf(float(entry.turn), turn, follow)
	var node: Control = entry.node
	node.position = (entry.at as Vector2) - CARD * 0.5
	node.scale = Vector2.ONE * float(entry.size)
	node.rotation = float(entry.turn)
	node.modulate.a = clampf(k * 3.0, 0.0, 1.0)


## 접힌다. 다 접혔으면 true.
func _fold(entry: Dictionary, delta: float) -> bool:
	if float(entry.fold) < 0.0:
		entry.fold = 0.0
		entry.from = entry.at
		entry.from_size = entry.size
	entry.fold = float(entry.fold) + delta
	var node: Control = entry.node
	var t: float = clampf(float(entry.fold) / FOLD_SECONDS, 0.0, 1.0)
	var slot: Rect2 = find_slot.call(int(entry.card), int(entry.seat)) if entry.mine and find_slot.is_valid() else Rect2()
	if slot.size == Vector2.ZERO or Preferences.reduced_motion:
		node.modulate.a = 1.0 - t
	else:
		# 카드 가운데가 아이콘 가운데로, 카드 너비가 아이콘 지름까지 줄어든다.
		var eased: float = ease(t, -2.0)
		node.scale = Vector2.ONE * lerpf(float(entry.from_size), EffectIcons.ICON / CARD.x, eased)
		node.position = (entry.from as Vector2).lerp(slot.get_center(), eased) - CARD * 0.5
		node.rotation = lerpf(float(entry.turn), 0.0, eased)
		node.modulate.a = 1.0 - smoothstep(0.75, 1.0, t)
	if t < 1.0:
		return false
	node.queue_free()
	if landed.is_valid(): landed.call(int(entry.card), int(entry.seat))
	return true


# ─────────────────────────────── 그리기 ───────────────────────────────

func _draw() -> void:
	for pile in range(2):
		var lying: Array = _lying(pile)
		if lying.is_empty():
			continue
		var y: float = size.y * PILE_AT.y if pile == 0 else _small_y
		var top := Vector2(size.x * PILE_AT.x, y + CARD.y * 0.5 * _scale_of(lying[-1]) + LABEL_GAP)
		_draw_label(lying if pile == 0 else [lying[-1]], top, clampf(float(lying[0].age) / 0.2, 0.0, 1.0), LABEL_FONT if pile == 0 else LABEL_FONT_SMALL)


## 카드 아래 한 줄. 한 사람이 썼으면 "자리 기호 이름 → 나", 여러 사람이면 자리 기호만 늘어놓고 "→ 나"(글이 길어지지 않게).
func _draw_label(entries: Array, top: Vector2, alpha: float, text_size: int) -> void:
	var font: Font = Style.font("heading")
	var seats: Array[int] = []
	for entry: Dictionary in entries:
		if not seats.has(int(entry.seat)): seats.append(int(entry.seat))
	var last: Dictionary = entries[-1]
	var who: String = tr(_name_of(int(last.caster))) + " " if seats.size() == 1 else ""
	var goal: String = "→ " + tr(str(last.goal))
	var badge: float = text_size * 0.56
	var who_width: float = font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	var width: float = 27.0 + seats.size() * (badge * 2.0 + 5.0) + who_width + font.get_string_size(goal, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	var rect := Rect2(minf(top.x - width * 0.5, size.x - 22.0 - width), top.y, width, text_size + 16.0)
	draw_style_box(_box(Look.INK, 0, alpha), Rect2(rect.position + Vector2(0, 4), rect.size))
	draw_style_box(_box(Look.TOMATO if last.mine else Look.PAPER, 3, alpha), rect)
	var x: float = rect.position.x + 12.0
	for seat: int in seats:
		EffectIcons.draw_seat_badge(self, Vector2(x + badge, rect.get_center().y), seat, badge, alpha)
		x += badge * 2.0 + 5.0
	x += 3.0
	var base: float = rect.get_center().y + text_size * 0.36
	draw_string(font, Vector2(x, base), who, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, Color(Look.PAPER if last.mine else Look.INK, alpha))
	draw_string(font, Vector2(x + who_width, base), goal, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, Color(Look.MUSTARD if last.mine else Look.INK, alpha))


func _name_of(peer: int) -> String:
	if peer == game.controller.local_peer_id:
		return "나"
	var player: MatchPlayer = game.controller.state.find_player(peer)
	if player == null:
		return "?"
	return player.display_name if player.display_name.length() <= NAME_LENGTH else player.display_name.left(NAME_LENGTH - 1) + "…"


func _box(fill: Color, border: int, alpha: float) -> StyleBoxFlat:
	if not _boxes.has(fill):
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(13)
		box.set_border_width_all(border)
		_boxes[fill] = box
	var sheet: StyleBoxFlat = _boxes[fill]
	sheet.bg_color = Color(fill, alpha)
	sheet.border_color = Color(Look.INK, alpha)
	return sheet


## 카드 한 장: 쓴 사람 자리 색 빛 + 카드 그림.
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
