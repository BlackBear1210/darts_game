extends Control
## 오른쪽 위 효과 카드 칸(2026-12-03 HUD 시안 §3, 작업기록/2026-12-03_HUD시안.md). 나에게 걸린 효과만 한 줄로 보인다.
## 남에게 걸린 효과는 왼쪽 위 점수 줄의 카드 동그라미가 보여 준다(ui/turn_hud.gd, 2026-12-26 회의).
## 아이콘 아래 글은 정해진 값(+12 · ×2)만 — 카드 이름은 카드가 뜰 때 이미 읽었다(ui/card_alert.gd).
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
## 아이콘 지름 · 아이콘 칸 너비(아이콘 + 배지 여유) · 판 안쪽 여백 · 값 글자 크기 · 판 높이(값이 있을 때 · 아이콘만 있을 때).
const ICON: float = 64.0
const SLOT: float = 98.0
const PAD: float = 14.0
const NAME_SIZE: int = 16
const BODY: float = 132.0
const BODY_PLAIN: float = ICON + 32.0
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
## (card, from_seat) → 그 카드가 지금 알림 더미에 떠 있는가(CardAlert.holds). 떠 있는 동안 그 아이콘은 숨긴다.
var announced: Callable
## 오른쪽 끝 · 위(이 Control 좌표).
var right: float = 0.0
var top: float = 0.0

## 나에게 걸린 효과(건 순서): [{uid, card, from, timing, left, total, good, label}].
var _mine: Array = []
## 아이콘 뒤 판 · uid → 아이콘 칸 사각형(고리 포함).
var _plate := Rect2()
var _slots: Dictionary = {}
## uid → 처음 본 시각과 숨겨 둘 시간(INF = 알림이 접혀 들어올 때까지). 처음 부를 때는 이미 걸린 것이므로 숨기지 않는다.
var _born: Dictionary = {}
var _started: bool = false
## 사라진 다음 한 발 아이콘의 날아가는 사본: {icon, from: Vector2, age}.
var _ghosts: Array = []
var _time: float = 0.0
var _key: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 카드 그림을 작게 그려도 도트처럼 깨지지 않게 줄인 그림(mipmap)을 쓴다.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## state = 경기 상태, me = 내 peer ID, turn_darts = 한 차례 다트 수.
func show_effects(state: MatchState, me: int, turn_darts: int, delta: float) -> void:
	_time += delta
	var player: MatchPlayer = state.find_player(me)
	_track_births(player)
	var previous: Dictionary = _slots.duplicate()
	var previous_icons: Dictionary = _icons_by_uid()
	_mine = _icons(player, state, turn_darts) if player != null else []
	_layout()
	_spend_vanished(previous, previous_icons, state, delta)
	var key: String = str(_mine)
	if key != _key or not _ghosts.is_empty() or _appearing():
		_key = key
		queue_redraw()


## 효과 칸 전체의 아래 끝(이 Control 좌표). 보이는 것이 없으면 top.
func bottom() -> float:
	return _plate.end.y if _mine.any(func(icon: Dictionary) -> bool: return _shown(int(icon.uid)) > 0.0) else top


## uid 아이콘 칸(이 Control 좌표). 없으면 빈 사각형.
func icon_rect(uid: int) -> Rect2:
	return _slots.get(uid, Rect2())


## card(종류)를 from 자리가 건 아이콘 중 가장 최근 것의 칸. 없으면 빈 사각형 — 카드 알림이 접혀 들어갈 곳.
func rect_for(card: int, from_seat: int) -> Rect2:
	return icon_rect(_newest(card, from_seat))


func _newest(card: int, from_seat: int) -> int:
	var best: int = -1
	for icon: Dictionary in _mine:
		if int(icon.card) == card and int(icon.from) == from_seat: best = maxi(best, int(icon.uid))
	return best


## 남이 쓴 카드 알림이 이 아이콘 자리에 다 접혀 들어왔다 → 기다리던 아이콘을 지금부터 나타나게 한다.
func release(card: int, from_seat: int) -> void:
	for icon: Dictionary in _mine:
		if int(icon.card) == card and int(icon.from) == from_seat and _born[int(icon.uid)].y == INF:
			_born[int(icon.uid)] = Vector2(_time, 0.0)


## 내가 방금 쓴 카드가 날아올 곳 = 맨 오른쪽에 새로 생길 아이콘의 동그라미(이 Control 좌표).
## 판은 오른쪽 끝(right)에 붙으므로 새 칸은 늘 right 에서 같은 거리에 생긴다.
func landing_rect() -> Rect2:
	var center := Vector2(right - 10.0 - SLOT + (ICON + 16.0) * 0.5, top + 8.0 + (ICON + 16.0) * 0.5)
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


func _track_births(player: MatchPlayer) -> void:
	var alive: Dictionary = {}
	for icon: Dictionary in (player.card_effects.get("effect_icons", []) if player != null else []):
		var uid: int = int(icon.uid)
		alive[uid] = true
		if _born.has(uid):
			continue
		var hold: float = 0.0
		if _started:
			if int(icon.from) == player.seat: hold = LAND_SECONDS
			elif announced.is_valid() and announced.call(int(icon.card), int(icon.from)): hold = INF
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
	for icon: Dictionary in _mine: found[int(icon.uid)] = icon
	return found


## 판과 아이콘 칸을 오른쪽 끝에 붙여 놓는다.
func _layout() -> void:
	_slots.clear()
	var wide: float = PAD + 10.0 + _mine.size() * SLOT
	_plate = Rect2(right - wide, top, wide, BODY if _mine.any(_has_value) else BODY_PLAIN)
	for slot in range(_mine.size()):
		_slots[int(_mine[slot].uid)] = Rect2(_plate.position + Vector2(PAD + slot * SLOT, 8.0), Vector2.ONE * (ICON + 16.0))


## 이름 칸이 카드 이름이 아니라 정해진 값(×2 · +12)인가.
static func _has_value(icon: Dictionary) -> bool:
	return str(icon.label) != str(Catalog.card(int(icon.card)).name)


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
	# 판은 안의 아이콘이 보이는 만큼만 — 카드 알림이 접혀 들어오기 전에 빈 판이 먼저 뜨지 않게.
	var plate_alpha: float = 0.0
	for icon: Dictionary in _mine: plate_alpha = maxf(plate_alpha, _shown(int(icon.uid)))
	if plate_alpha > 0.0:
		var box: StyleBoxFlat = _plate_box()
		box.bg_color.a *= plate_alpha
		box.shadow_color.a *= plate_alpha
		draw_style_box(box, _plate)
	for icon: Dictionary in _mine:
		var alpha: float = _shown(int(icon.uid))
		if alpha <= 0.0:
			continue
		var slot: Rect2 = _slots[int(icon.uid)]
		_draw_icon(icon, slot.position, alpha)
		if _has_value(icon):
			draw_string(heading, Vector2(slot.get_center().x - SLOT * 0.5, slot.position.y + ICON + 40.0), tr(str(icon.label)),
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
