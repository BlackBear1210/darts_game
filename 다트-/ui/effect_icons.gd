extends Control
## 오른쪽 위 효과 카드 칸(2026-12-03 HUD 시안 §3, 작업기록/2026-12-03_HUD시안.md).
##   내 차례    나에게 걸린 효과만 한 줄.
##   남의 차례  [던지는 사람에게 걸린 것] [나에게 걸린 것] 두 묶음을 가로로(맨 오른쪽 = 나). 묶음 머리 = 자리 기호 + 이름.
## 효과 아이콘 = 카드 그림 가운데를 동그랗게 오린 것 + 바깥 고리 + 배지. 고리가 타이밍마다 다른 단위로 줄어든다.
##   다음 한 발   꽉 찬 고리 + 다트 배지 — 쓰이면 과녁 쪽으로 흐려지며 날아간다.
##   이번 차례    차례 다트 수만큼 칸 — 한 발마다 한 칸.
##   이번 라운드  사람 수만큼 칸 + ◆ 배지(위 라운드 점과 같은 모양) — 한 사람 차례가 끝날 때마다 한 칸.
##   고리 색 금 = 걸린 사람에게 좋은 효과, 빨강 = 나쁜 효과. 오른쪽 위 작은 동그라미 = 카드를 건 사람의 자리 기호.
## 데이터: 방장 MatchCards._effect_icons → MatchPlayer.card_effects["effect_icons"]. 남은 칸은 경기 상태로 센다(rings).
## [붙이는 법] 화면 전체 Control 로 add_child 하고 매 프레임 show_effects() 를 부른다(ui/lounge_hud.gd).

const Style = preload("res://ui/lounge_style.gd")
const ScoreList = preload("res://ui/score_list.gd")
const CardFaces = preload("res://game/card_round/cards/card_faces.gd")
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")

## 반투명 판(3D 위 글은 모두 이 판 위) · 모서리.
const PLATE := Color8(18, 20, 28, 168)
const PLATE_RADIUS: int = 14
## 아이콘 지름 · 아이콘 칸 너비(아이콘 + 배지 여유) · 판 안쪽 여백 · 묶음 머리 높이 · 아이콘 아래 이름 칸 · 묶음 사이.
const ICON: float = 64.0
const SLOT: float = 98.0
const PAD: float = 14.0
const HEADER: float = 34.0
const NAME_SIZE: int = 16
const BODY: float = 132.0
const GROUP_GAP: float = 12.0
const HEADER_MIN_WIDTH: float = 190.0
## 고리 굵기 · 칸 사이 틈(도) · 바탕 고리 색.
const RING_WIDTH: float = 5.0
const TRACK := Color(0, 0, 0, 0.47)
## 고리 색: 좋음 = 금, 나쁨 = 빨강. 빨강은 ● 자리 색(cf594f)과 헷갈리지 않게 더 진하게 둔다(시안 결정 대기 3).
const GOOD := Color8(232, 190, 92)
const BAD := Color8(214, 52, 52)
const SOFT := Color8(206, 200, 188)
## 카드 설명판 대상 칩: 나에게 이로움.
const GREEN := Color8(120, 200, 150)
## 카드 그림(400×600)에서 오려 낼 가운데 정사각형(UV) — 시안 crop(30, 120, 370, 460).
const ART_UV := Rect2(0.075, 0.2, 0.85, 0.5667)
## 새 아이콘이 나타나는 시간 · 다음 한 발 효과가 쓰여 날아가는 시간(초).
const APPEAR_SECONDS: float = 0.15
const SPEND_SECONDS: float = 0.5
## 내가 쓴 카드: 1인칭 손패 카드가 이 칸으로 날아오는 시간(초). 그동안 새 아이콘은 숨긴다 — 한 장만 보이게(2026-12-03).
const LAND_SECONDS: float = 0.3

## 다음 한 발 효과가 쓰였을 때 아이콘이 날아갈 곳(이 Control 좌표, 과녁 옆). lounge_hud 가 매 프레임 넣는다.
var flight_target: Vector2 = Vector2.ZERO
## 오른쪽 끝 · 위(이 Control 좌표).
var right: float = 0.0
var top: float = 0.0

## 그릴 묶음: [{header: String, seat: int, icons: [{uid, card, from, timing, left, total, good, label}]}].
var _groups: Array = []
## 묶음마다 판 사각형(_groups 와 같은 순서) · uid → 아이콘 칸 사각형(고리 포함).
var _plates: Array[Rect2] = []
var _slots: Dictionary = {}
## uid → 처음 본 시각과 숨겨 둘 시간. 처음 부를 때는 이미 걸린 것이므로 숨기지 않는다.
var _born: Dictionary = {}
var _started: bool = false
## 사라진 다음 한 발 아이콘의 날아가는 사본: {icon, from: Vector2, age}.
var _ghosts: Array = []
var _time: float = 0.0
var _key: String = ""
var _my_turn: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## state = 경기 상태, me = 내 peer ID, turn_darts = 한 차례 다트 수, alert_seconds = 남이 쓴 카드 알림이 떠 있는 시간
## (그동안 그 아이콘은 숨겼다가 알림이 접혀 들어오면 보인다, ui/card_alert.gd).
func show_effects(state: MatchState, me: int, turn_darts: int, alert_seconds: float, delta: float) -> void:
	_time += delta
	var active: MatchPlayer = state.active_player()
	var mine: MatchPlayer = state.find_player(me)
	var groups: Array = []
	if active != null and active.peer_id != me:
		var theirs: Array = _icons(active, state, turn_darts)
		if not theirs.is_empty():
			groups.append({"header": active.display_name, "seat": active.seat, "icons": theirs})
	if mine != null:
		var own: Array = _icons(mine, state, turn_darts)
		if not own.is_empty():
			groups.append({"header": "나" if not groups.is_empty() or (active != null and active != mine) else "", "seat": mine.seat, "icons": own})
	_track_births(state, mine.seat if mine != null else -1, alert_seconds)
	var previous: Dictionary = _slots.duplicate()
	var previous_icons: Dictionary = _icons_by_uid()
	_groups = groups
	_layout()
	_my_turn = active == null or active == mine
	_spend_vanished(previous, previous_icons, state, delta)
	var key: String = str(groups)
	if key != _key or not _ghosts.is_empty() or _appearing():
		_key = key
		queue_redraw()


## 효과 칸 전체의 아래 끝(이 Control 좌표). 보이는 것이 없으면 top.
func bottom() -> float:
	var lowest: float = top
	for index in range(_plates.size()):
		if (_groups[index].icons as Array).any(func(icon: Dictionary) -> bool: return _shown(int(icon.uid)) > 0.0):
			lowest = maxf(lowest, _plates[index].end.y)
	return lowest


## uid 아이콘 칸(이 Control 좌표). 없으면 빈 사각형.
func icon_rect(uid: int) -> Rect2:
	return _slots.get(uid, Rect2())


## card(종류)를 from 자리가 건 아이콘 중 가장 최근 것의 칸. 없으면 빈 사각형 — 카드 알림이 접혀 들어갈 곳.
func rect_for(card: int, from_seat: int) -> Rect2:
	var best: int = -1
	for group: Dictionary in _groups:
		for icon: Dictionary in group.icons:
			if int(icon.card) == card and int(icon.from) == from_seat and int(icon.uid) > best:
				best = int(icon.uid)
	return icon_rect(best) if best >= 0 else Rect2()


## 남이 쓴 카드 알림이 이 아이콘 자리에 다 접혀 들어왔다 → 기다리던 아이콘을 지금부터 나타나게 한다.
## 알림이 줄이 넘쳐 일찍 접혀도(ui/card_alert.gd 선입선출) 아이콘이 늦게 뜨지 않게.
func release(card: int, from_seat: int) -> void:
	var best: int = -1
	for group: Dictionary in _groups:
		for icon: Dictionary in group.icons:
			if int(icon.card) == card and int(icon.from) == from_seat and int(icon.uid) > best:
				best = int(icon.uid)
	if best >= 0 and _born.has(best) and _shown(best) <= 0.0:
		_born[best] = Vector2(_time, 0.0)


## 내가 방금 쓴 카드가 날아올 곳 = 내 묶음 맨 오른쪽에 새로 생길 아이콘의 동그라미(이 Control 좌표).
## 묶음은 오른쪽 끝(right)에 붙으므로 새 칸은 늘 right 에서 같은 거리에 생긴다.
func landing_rect() -> Rect2:
	var head: float = 0.0 if _my_turn else HEADER
	var center := Vector2(right - 10.0 - SLOT + (ICON + 16.0) * 0.5, top + head + 8.0 + (ICON + 16.0) * 0.5)
	return Rect2(center - Vector2.ONE * ICON * 0.5, Vector2.ONE * ICON)


## 사람 한 명에게 걸린 효과(그릴 순서 = 건 순서). 남은 칸은 경기 상태로 센다.
func _icons(player: MatchPlayer, state: MatchState, turn_darts: int) -> Array:
	var shown: Array = []
	for raw: Variant in player.card_effects.get("effect_icons", []):
		var icon: Dictionary = (raw as Dictionary).duplicate()
		var ring: Vector2i = rings(int(icon.timing), player == state.active_player(), state, turn_darts)
		icon["left"] = ring.x
		icon["total"] = ring.y
		icon["good"] = Catalog.helps_target(int(icon.card))
		shown.append(icon)
	return shown


## 고리 칸 (남은 칸, 전체 칸). 다음 한 발 = (1, 1) · 이번 차례 = (남은 다트, 차례 다트 — 아직 차례가 아니면 꽉 참) ·
## 이번 라운드 = (아직 안 끝난 차례, 사람 수). 차례 번호(turn_index)는 라운드마다 0 부터 센다.
static func rings(timing: int, throwing: bool, state: MatchState, turn_darts: int) -> Vector2i:
	match timing:
		Catalog.Timing.TURN:
			var total: int = maxi(turn_darts, state.darts_left)
			return Vector2i(clampi(state.darts_left, 0, total) if throwing else total, total)
		Catalog.Timing.ROUND:
			var people: int = maxi(1, state.players.size())
			return Vector2i(clampi(people - state.turn_index, 1, people), people)
	return Vector2i.ONE


func _track_births(state: MatchState, my_seat: int, alert_seconds: float) -> void:
	var alive: Dictionary = {}
	for player in state.players:
		for raw: Variant in player.card_effects.get("effect_icons", []):
			var icon: Dictionary = raw
			var uid: int = int(icon.uid)
			alive[uid] = true
			if _born.has(uid):
				continue
			var hold: float = 0.0
			if _started:
				hold = LAND_SECONDS if int(icon.from) == my_seat else alert_seconds
			_born[uid] = Vector2(_time, hold)
	for uid: int in _born.keys():
		if not alive.has(uid):
			_born.erase(uid)
	_started = true


## 0(숨김) ~ 1(다 나타남).
func _shown(uid: int) -> float:
	var born: Vector2 = _born.get(uid, Vector2(-INF, 0.0))
	return clampf((_time - born.x - born.y) / APPEAR_SECONDS, 0.0, 1.0)


func _appearing() -> bool:
	for uid: int in _born:
		var shown: float = _shown(uid)
		if shown < 1.0:
			return true
	return false


func _icons_by_uid() -> Dictionary:
	var found: Dictionary = {}
	for group: Dictionary in _groups:
		for icon: Dictionary in group.icons:
			found[int(icon.uid)] = icon
	return found


## 묶음 판과 아이콘 칸을 오른쪽 끝에서부터 왼쪽으로 놓는다(맨 오른쪽 = 마지막 묶음 = 나).
func _layout() -> void:
	_plates.clear()
	_slots.clear()
	var widths: Array[float] = []
	var total: float = 0.0
	for group: Dictionary in _groups:
		var width: float = PAD + 10.0 + group.icons.size() * SLOT
		if not str(group.header).is_empty():
			width = maxf(width, HEADER_MIN_WIDTH)
		widths.append(width)
		total += width + GROUP_GAP
	var x: float = right - total + GROUP_GAP
	for index in range(_groups.size()):
		var group: Dictionary = _groups[index]
		var head: float = HEADER if not str(group.header).is_empty() else 0.0
		var plate := Rect2(Vector2(x, top), Vector2(widths[index], head + BODY))
		_plates.append(plate)
		for slot in range(group.icons.size()):
			var at := Vector2(x + PAD + slot * SLOT, top + head + 8.0)
			_slots[int(group.icons[slot].uid)] = Rect2(at, Vector2.ONE * (ICON + 16.0))
		x += widths[index] + GROUP_GAP


## 지난 프레임에 있던 다음 한 발 아이콘이 없어졌다 = 그 한 발에 쓰였다 → 과녁 쪽으로 흐려지며 날아간다.
## 무효(×0)로 지워졌거나 라운드가 바뀌었으면(던지는 중이 아니면) 날리지 않는다.
func _spend_vanished(previous: Dictionary, icons: Dictionary, state: MatchState, delta: float) -> void:
	var thrown: bool = state.phase in [MatchState.Phase.FLIGHT, MatchState.Phase.SETTLING]
	for uid: int in previous:
		if _slots.has(uid) or not icons.has(uid):
			continue
		if thrown and int(icons[uid].timing) == Catalog.Timing.NEXT_DART:
			_ghosts.append({"icon": icons[uid], "from": (previous[uid] as Rect2).position, "age": 0.0})
	for ghost: Dictionary in _ghosts:
		ghost.age = float(ghost.age) + delta
	_ghosts = _ghosts.filter(func(ghost: Dictionary) -> bool: return float(ghost.age) < SPEND_SECONDS)


# ─────────────────────────────── 그리기 ───────────────────────────────

func _draw() -> void:
	var heading: Font = Style.font("heading")
	for index in range(_groups.size()):
		var group: Dictionary = _groups[index]
		var plate: Rect2 = _plates[index]
		# 판은 안의 아이콘이 보이는 만큼만 — 카드 알림이 접혀 들어오기 전에 빈 판이 먼저 뜨지 않게.
		var plate_alpha: float = 0.0
		for icon: Dictionary in group.icons:
			plate_alpha = maxf(plate_alpha, _shown(int(icon.uid)))
		if plate_alpha <= 0.0:
			continue
		var box: StyleBoxFlat = _plate_box()
		box.bg_color.a *= plate_alpha
		box.shadow_color.a *= plate_alpha
		draw_style_box(box, plate)
		if not str(group.header).is_empty():
			draw_seat_badge(self, plate.position + Vector2(22, 20), int(group.seat), 11.0, plate_alpha)
			draw_string(heading, plate.position + Vector2(40, 26), str(group.header), HORIZONTAL_ALIGNMENT_LEFT, plate.size.x - 50.0, 17, Color(SOFT, plate_alpha))
		for icon: Dictionary in group.icons:
			var slot: Rect2 = _slots[int(icon.uid)]
			var alpha: float = _shown(int(icon.uid))
			if alpha <= 0.0:
				continue
			_draw_icon(icon, slot.position, alpha)
			var label: String = str(icon.label)
			var center_x: float = slot.position.x + slot.size.x * 0.5
			draw_string(heading, Vector2(center_x - SLOT * 0.5, slot.position.y + ICON + 40.0), label,
				HORIZONTAL_ALIGNMENT_CENTER, SLOT, NAME_SIZE, Color(Style.CREAM, alpha))
	for ghost: Dictionary in _ghosts:
		var t: float = clampf(float(ghost.age) / SPEND_SECONDS, 0.0, 1.0)
		var at: Vector2 = (ghost.from as Vector2).lerp(flight_target - Vector2.ONE * (ICON + 16.0) * 0.5, ease(t, 0.5))
		_draw_icon(ghost.icon, at, 1.0 - t)


func _plate_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PLATE
	box.set_corner_radius_all(PLATE_RADIUS)
	box.shadow_color = Color(0, 0, 0, 0.25)
	box.shadow_size = 2
	box.shadow_offset = Vector2(0, 2)
	return box


## 아이콘 하나. at = 칸 왼쪽 위(고리 포함 80×80), alpha = 투명도.
func _draw_icon(icon: Dictionary, at: Vector2, alpha: float) -> void:
	var box: float = ICON + 16.0
	var center: Vector2 = at + Vector2.ONE * box * 0.5
	var color: Color = Color(GOOD if bool(icon.get("good", false)) else BAD, alpha)
	draw_card_disc(self, int(icon.card), center, ICON * 0.5, alpha)
	var radius: float = box * 0.5 - 2.0 - RING_WIDTH * 0.5
	var timing: int = int(icon.timing)
	var total: int = int(icon.get("total", 1))
	if timing == Catalog.Timing.NEXT_DART or total <= 1:
		draw_arc(center, radius, 0.0, TAU, 48, color, RING_WIDTH, true)
	else:
		draw_ring_segments(self, center, radius, int(icon.get("left", total)), total, color, Color(TRACK, TRACK.a * alpha))
	var badge: Vector2 = at + Vector2.ONE * (box - 14.0)
	if timing == Catalog.Timing.NEXT_DART:
		_badge(badge, color, alpha)
		draw_dart_glyph(self, badge, 9.0, Color(Style.CREAM, alpha))
	elif timing == Catalog.Timing.ROUND:
		_badge(badge, color, alpha)
		draw_diamond(self, badge, 7.0, Color(GOOD, alpha))
	if int(icon.get("from", -1)) >= 0:
		draw_seat_badge(self, at + Vector2(ICON + 8.0, 10.0), int(icon.from), 12.0, alpha)


func _badge(center: Vector2, ring: Color, alpha: float) -> void:
	draw_circle(center, 13.0, Color(0.07, 0.08, 0.11, 0.94 * alpha))
	draw_arc(center, 13.0, 0.0, TAU, 24, ring, 2.0, true)


# ─────────────────────────────── 공용 그리기(카드 알림·설명판도 쓴다) ───────────────────────────────

## 카드 그림 가운데를 동그랗게 오려 그린다.
static func draw_card_disc(item: CanvasItem, card: int, center: Vector2, radius: float, alpha: float = 1.0) -> void:
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for step in range(40):
		var direction := Vector2.from_angle(TAU * step / 40.0)
		points.append(center + direction * radius)
		uvs.append(ART_UV.position + ART_UV.size * (direction * 0.5 + Vector2.ONE * 0.5))
	item.draw_colored_polygon(points, Color(1, 1, 1, alpha), uvs, CardFaces.face(card))


## 칸으로 나뉜 고리: 위(12시)에서 시계 방향으로 total 칸, 앞에서부터 left 칸만 색칠.
static func draw_ring_segments(item: CanvasItem, center: Vector2, radius: float, left: int, total: int, color: Color, track: Color, width: float = RING_WIDTH) -> void:
	var gap: float = deg_to_rad(10.0 if total <= 4 else 7.0)
	var step: float = TAU / total
	for index in range(total):
		var start: float = -PI * 0.5 + index * step + gap * 0.5
		var finish: float = start + step - gap
		item.draw_arc(center, radius, start, finish, 16, track, width, true)
		if index < left:
			item.draw_arc(center, radius, start, finish, 16, color, width, true)


## 작은 다트(왼쪽 아래 → 오른쪽 위). 다음 한 발 배지.
static func draw_dart_glyph(item: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	item.draw_line(center + Vector2(-0.55, 0.55) * size, center + Vector2(0.35, -0.35) * size, color, maxf(2.0, size * 0.16), true)
	item.draw_colored_polygon(PackedVector2Array([center + Vector2(0.62, -0.62) * size, center + Vector2(0.22, -0.42) * size, center + Vector2(0.42, -0.22) * size]), color)
	item.draw_colored_polygon(PackedVector2Array([center + Vector2(-0.55, 0.55) * size, center + Vector2(-0.75, 0.2) * size, center + Vector2(-0.35, 0.35) * size]), color)
	item.draw_colored_polygon(PackedVector2Array([center + Vector2(-0.55, 0.55) * size, center + Vector2(-0.2, 0.75) * size, center + Vector2(-0.35, 0.35) * size]), color)


## ◆(위 라운드 점과 같은 모양). 이번 라운드 배지.
static func draw_diamond(item: CanvasItem, center: Vector2, half: float, color: Color, filled: bool = true) -> void:
	var points := PackedVector2Array([center + Vector2(0, -half), center + Vector2(half, 0), center + Vector2(0, half), center + Vector2(-half, 0)])
	if filled:
		item.draw_colored_polygon(points, color)
	else:
		points.append(points[0])
		item.draw_polyline(points, color, 2.0, true)


## 자리 기호 동그라미: 어두운 바탕 + 자리 색 테 + 자리 기호(●▲■◆).
static func draw_seat_badge(item: CanvasItem, center: Vector2, seat: int, radius: float, alpha: float = 1.0) -> void:
	var tint: Color = Color(PlayerLook.COLORS[seat % PlayerLook.COLORS.size()], alpha)
	item.draw_circle(center, radius, Color(0.07, 0.08, 0.11, 0.92 * alpha))
	item.draw_arc(center, radius, 0.0, TAU, 24, tint, 2.5, true)
	var glyph: String = ScoreList.SEAT_GLYPHS[seat % ScoreList.SEAT_GLYPHS.size()]
	var font: Font = Style.font("heading")
	var size: int = int(radius * 1.05)
	var width: float = font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	item.draw_string(font, center + Vector2(-width * 0.5, size * 0.36), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tint)
