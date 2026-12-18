extends Control
## [2026-12-17 고친 뒤 — 플레이테스트 설문 · 바탕화면 고칠것_12가지 · 체험판 DARTY_고친뒤_체험판_2026-12-17.html]
## 경기 화면에 새로 넣은 세 가지. 모양은 메뉴의 스티커 모양(ui/ui_look.gd)과 같은 색 · 같은 글꼴(주아)이다.
##   1) 왼쪽 위 점수 목록: 자리 기호 · 이름 · 점수 · 걸린 효과(최대 MAX_TAGS 개). 지금 던지는 사람 줄은 토마토색 판.
##      2026-12-04 "경기 중 왼쪽 위 목록은 필요 없다" 로 껐던 것을 설문 B·D("누가 몇 점인지 · 무슨 효과가 걸렸는지 모르겠다")로 다시 켰다.
##      SHOW_SCORES = false 면 예전처럼 숨긴다.
##      [2026-12-17 사용자 "배경에 묻혀 잘 안 보인다 → 뒤를 흐릿하게 깔고 하나로 묶자"] 목록 전체 뒤에 흐린 판(_frost)을 깐다:
##      뒤 화면을 흐리게 + 진한 갈색으로 눌러 크림색 이름이 늘 또렷하다. 판 크기는 줄 수 · 효과 딱지 길이에 맞춘다.
##   2) 차례 알림: 차례가 바뀔 때마다 가운데 위에 "내 차례!" / "지우 차례". 방해 시간(MatchController.DISRUPT_SECONDS) 동안은
##      그 아래 줄어드는 막대와 "방해 시간"(던지는 사람) / "카드 쓸 시간"(나머지 사람)을 보인다.
##   3) 카드 날리기: 누가 카드를 쓰면(MatchController.card_played) 쓴 사람 머리에서 대상 머리로 카드가 날아가 꽂히고,
##      가운데 위에 "하린 → 지우  딸꾹질" 알림이 뜬다. 내가 당했으면 토마토색 판. FLY_CARDS = false 면 알림만 띄운다.
## [붙이는 법] ui/lounge_hud.gd 가 _root 에 add_child 하고 매 프레임 refresh() 를 부른다. 그리기만 한다(입력 없음).
## 움직이는 것이 있을 때만 다시 그린다(점수 목록은 바뀌었을 때만) — docs/개발_주의사항_렉과_핑.md.

const Style = preload("res://ui/lounge_style.gd")
const Look = preload("res://ui/ui_look.gd")
const CardFaces = preload("res://game/card_round/cards/card_faces.gd")
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const EffectIcons = preload("res://ui/effect_icons.gd")
const HandFan = preload("res://game/card_round/cards/hand_fan.gd")

const SHOW_SCORES: bool = true
const FLY_CARDS: bool = true

## 점수 목록.
## 흐린 판이 화면 끝에 붙지 않게 2026-12-17 (22, 24) → (36, 32) · 점수 오른쪽 끝도 같이 옮겼다.
const LIST_AT := Vector2(36, 32)
const ROW: float = 46.0
const NAME_SIZE: int = 23
const SCORE_SIZE: int = 28
const TAG_SIZE: int = 16
const NAME_LEFT: float = 44.0
const NAME_WIDTH: float = 140.0
const SCORE_RIGHT: float = 258.0
const MAX_TAGS: int = 2
## 유도선 고리(점수 줄 자리 표시 둘레): 반지름 · 점 수.
const GUIDE_RADIUS: float = 22.0
const GUIDE_DASHES: int = 14
## 흐린 판: 글 둘레 여백 · 둥글기 · 진한 갈색으로 누르는 정도(0 = 흐림만 · 1 = 갈색 판).
const PANEL_PAD := Vector2(14, 10)
const PANEL_RADIUS: float = 18.0
const PANEL_TINT: float = 0.5
const FROST_SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 box_size = vec2(300.0, 200.0);
uniform float radius = 18.0;
uniform vec4 tint : source_color = vec4(0.18, 0.106, 0.063, 1.0);
uniform float tint_amount = 0.5;
void fragment() {
	vec3 sum = vec3(0.0);
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			sum += textureLod(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * SCREEN_PIXEL_SIZE * 6.0, 3.0).rgb;
		}
	}
	vec2 p = UV * box_size;
	vec2 q = abs(p - box_size * 0.5) - (box_size * 0.5 - vec2(radius));
	float edge = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	COLOR = vec4(mix(sum / 25.0, tint.rgb, tint_amount), clamp(0.5 - edge, 0.0, 1.0));
}
"""

## 차례 알림(가운데 위). 위 라운드 표시(ui/round_banner.gd — 라운드 점 · 내 차례 큰 초 · "2 라운드" 단계 판) 바로 아래에 둔다.
## LoungeHud 가 그 아래 끝(top_clear)을 넘겨 준다. 단계 판이 떠 있는 동안은 그 아래로 내려갔다가 사라지면 올라온다.
const BANNER_GAP: float = 16.0
const BANNER_FOLLOW: float = 10.0
const BANNER_SIZE: int = 56
const BANNER_SECONDS: float = 1.6
const BANNER_FADE: float = 0.35
const BANNER_TILT: float = -0.035
const SUB_SIZE: int = 24
const BAR_SIZE := Vector2(250, 14)

## 카드 날리기 · 알림.
const FLY_SECONDS: float = 0.6
const FLY_CARD := Vector2(92, 138)
const FLY_ARC: float = 170.0
const BURST_SECONDS: float = 0.4
const TOAST_SECONDS: float = 2.8
const TOAST_SIZE: int = 27
const TOAST_GAP: float = 10.0
const MAX_TOASTS: int = 3

var game: Node
var _controller: Object
## 점수 목록 줄: [자리, 이름, 점수, 던지는 중, 나, [효과 이름…]]
var _rows: Array = []
var _time: float = 0.0
var _turn_seen: int = -1
var _banner_from: float = -99.0
var _banner_until: float = -99.0
var _banner_title: String = ""
var _banner_mine: bool = false
## 차례 알림 판 위 끝(지금 · 따라가는 목표).
var _banner_top: float = -1.0
var _banner_top_goal: float = 170.0
## 알림 줄 위 끝: 차례 알림이 떠 있으면 그 아래, 사라지면 그 자리로 올라온다(과녁 윗부분을 오래 가리지 않게).
var _toast_top: float = -1.0
var _disrupt: float = 0.0
## 날아가는 카드: {type, from, to, age, toast}
var _flights: Array = []
## 알림: {left, right, mine, age}
var _toasts: Array = []
var _me: int = 0
var _boxes: Dictionary = {}
## 점수 목록 뒤 흐린 판(부모 그림 뒤에 그린다 — show_behind_parent) · 그 자리.
var _frost: ColorRect
## [2026-12-18 유도선] 꺼내 든 카드가 걸리는 줄(사람)의 자리 표시 둘레에 크림 점선 고리를 그린다(0 = 없음).
## 유도선(ui/card_guide_line.gd)은 이 판 밑에 깔려 가리므로, 나에게 걸리는 카드는 고리를 이 판 위에 따로 그린다.
var _guide_peer: int = 0
var _panel := Rect2()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frost = ColorRect.new()
	_frost.name = "ScoreFrost"
	_frost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frost.show_behind_parent = true
	_frost.visible = false
	var material := ShaderMaterial.new()
	material.shader = _frost_shader()
	material.set_shader_parameter("radius", PANEL_RADIUS)
	material.set_shader_parameter("tint", Look.INK)
	material.set_shader_parameter("tint_amount", PANEL_TINT)
	_frost.material = material
	add_child(_frost)
	_warm_up.call_deferred()


## 첫 경기 화면에서 흐린 판 셰이더를 만드느라 한 프레임 멈추지 않게, 라운지에 있을 때 안 보이는 1px 판으로 한 번 그려 둔다
## (ui/screen_splat.gd 와 같은 방법). 1px 판은 둥근 모서리 계산으로 완전히 투명하다.
func _warm_up() -> void:
	var holder: Node = get_parent()
	if holder == null:
		return
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = Vector2.ONE
	var material := ShaderMaterial.new()
	material.shader = _frost_shader()
	material.set_shader_parameter("box_size", Vector2.ONE)
	material.set_shader_parameter("radius", PANEL_RADIUS)
	rect.material = material
	holder.add_child(rect)
	rect.create_tween().tween_callback(rect.queue_free).set_delay(0.5)


static var _shared_frost: Shader


static func _frost_shader() -> Shader:
	if _shared_frost == null:
		_shared_frost = Shader.new()
		_shared_frost.code = FROST_SHADER
	return _shared_frost


## 매 프레임(LoungeHud._process). playing = 경기 중(라운지 · 결과 화면이 아님). ratio = HUD 배율(화면 픽셀 → 이 Control 좌표).
## top_clear = 위 라운드 표시가 차지한 아래 끝(이 Control 좌표).
func refresh(state: MatchState, me_id: int, area: Vector2, ratio: float, playing: bool, delta: float, top_clear: float = 150.0) -> void:
	_me = me_id
	_banner_top_goal = top_clear + BANNER_GAP
	if _banner_top < 0.0:
		_banner_top = _banner_top_goal
	elif not is_equal_approx(_banner_top, _banner_top_goal):
		_banner_top = lerpf(_banner_top, _banner_top_goal, 1.0 - exp(-BANNER_FOLLOW * delta))
		if absf(_banner_top - _banner_top_goal) < 0.5: _banner_top = _banner_top_goal
	var toast_goal: float = _banner_top + (BANNER_SIZE + 30.0 + 76.0 if _time < _banner_until + BANNER_FADE else 0.0)
	# 내려갈 때(차례 알림이 새로 뜸)는 바로, 올라갈 때(사라짐)만 부드럽게 — 알림 판과 겹치는 순간이 없게.
	if _toast_top < 0.0 or toast_goal > _toast_top:
		_toast_top = toast_goal
	else:
		_toast_top = lerpf(_toast_top, toast_goal, 1.0 - exp(-BANNER_FOLLOW * delta))
	size = area
	_time += delta
	_watch_controller()
	visible = playing
	if not playing:
		_turn_seen = -1
		_flights.clear()
		_toasts.clear()
		_rows.clear()
		_frost.visible = false
		return
	var changed: bool = _update_rows(state, me_id)
	_update_banner(state, me_id)
	for flight: Dictionary in _flights:
		if flight.to_peer != null:
			flight.to = _head_point(int(flight.to_peer), ratio)
	_age(delta)
	if changed or _animating():
		queue_redraw()


## [모든 화면] 누가 카드를 썼다(MatchController.card_played). 쓴 사람 → 대상으로 카드를 날리고 알림을 띄운다.
func card_played(data: Dictionary) -> void:
	if game == null or not visible:
		return
	var state: MatchState = game.controller.state
	var type: int = int(data.get("type", -1))
	if type < 0 or type >= Catalog.count():
		return
	var caster: int = int(data.get("caster", 0))
	var target: int = int(data.get("target", 0))
	var ratio: float = maxf(get_global_transform().get_scale().x, 0.01)
	var toast: Dictionary = _toast_for(state, type, caster, target)
	if not FLY_CARDS:
		_toasts.append(toast)
		return
	var from: Vector2 = _hand_point() if caster == _me else _head_point(caster, ratio)
	_flights.append({"type": type, "from": from, "to": _head_point(target, ratio), "to_peer": target if target != 0 else null,
		"age": 0.0, "toast": toast})
	queue_redraw()


func _watch_controller() -> void:
	if game == null or game.controller == _controller:
		return
	if _controller != null and _controller.card_played.is_connected(card_played):
		_controller.card_played.disconnect(card_played)
	_controller = game.controller
	if _controller != null and _controller.has_signal("card_played"):
		_controller.card_played.connect(card_played)


func _update_rows(state: MatchState, me_id: int) -> bool:
	if not SHOW_SCORES:
		return false
	var active: MatchPlayer = state.active_player()
	var rows: Array = []
	for player in state.players:
		var tags: Array[String] = []
		for icon in player.card_effects.get("effect_icons", []):
			var label: String = str((icon as Dictionary).get("label", ""))
			if not label.is_empty() and not tags.has(label):
				tags.append(label)
		rows.append([player.seat, player.display_name, _score_text(player.score), player == active, player.peer_id == me_id, tags])
	if rows == _rows:
		return false
	_rows = rows
	_fit_panel()
	return true


## 흐린 판을 지금 줄들에 맞춘다: 왼쪽 위 = 목록 시작 − 여백, 너비 = 가장 긴 줄(효과 딱지까지), 높이 = 줄 수.
func _fit_panel() -> void:
	var font: Font = Style.font("heading")
	var right: float = SCORE_RIGHT + 10.0
	for row: Array in _rows:
		var x: float = SCORE_RIGHT + 18
		var tags: Array = row[5]
		for tag_index in range(mini(tags.size(), MAX_TAGS)):
			x += font.get_string_size(str(tags[tag_index]), HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE).x + 24
		if tags.size() > MAX_TAGS:
			x += font.get_string_size("+%d" % (tags.size() - MAX_TAGS), HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE).x + 8
		right = maxf(right, x - 8.0)
	_panel = Rect2(LIST_AT - PANEL_PAD - Vector2(8, 0), Vector2(right - LIST_AT.x + PANEL_PAD.x * 2.0 + 8.0, ROW * _rows.size() + PANEL_PAD.y * 2.0))
	_frost.position = _panel.position
	_frost.size = _panel.size
	(_frost.material as ShaderMaterial).set_shader_parameter("box_size", _panel.size)
	_frost.visible = not _rows.is_empty()


## 점수 글: 소수가 없으면 정수로(12.0 → 12), 연산 카드로 생긴 소수는 한 자리까지.
static func _score_text(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value


func _update_banner(state: MatchState, me_id: int) -> void:
	_disrupt = game.controller.disrupt_left() if game.controller.has_method("disrupt_left") else 0.0
	var active: MatchPlayer = state.active_player()
	if state.phase == MatchState.Phase.AIMING and active != null and state.turn_id != _turn_seen and state.punish_target == 0:
		_turn_seen = state.turn_id
		_banner_mine = active.peer_id == me_id
		_banner_title = "내 차례!" if _banner_mine else "%s 차례" % active.display_name
		_banner_from = _time
		_banner_until = _time + BANNER_SECONDS
	if _disrupt > 0.0:
		_banner_until = maxf(_banner_until, _time + 0.45)


func _age(delta: float) -> void:
	var landed: Array = []
	for flight: Dictionary in _flights:
		var before: float = flight.age
		flight.age += delta
		if before < FLY_SECONDS and flight.age >= FLY_SECONDS:
			landed.append(flight.toast)
	_flights = _flights.filter(func(flight: Dictionary) -> bool: return flight.age < FLY_SECONDS + BURST_SECONDS)
	for toast: Dictionary in landed:
		_toasts.append(toast)
	for toast: Dictionary in _toasts:
		toast.age += delta
	_toasts = _toasts.filter(func(toast: Dictionary) -> bool: return toast.age < TOAST_SECONDS)
	while _toasts.size() > MAX_TOASTS:
		_toasts.pop_front()


func _animating() -> bool:
	return not _flights.is_empty() or not _toasts.is_empty() or _time < _banner_until + BANNER_FADE + 0.05 \
		or not is_equal_approx(_banner_top, _banner_top_goal)


## 알림 글: 왼쪽 = "하린 → 지우"(잉크색) · 오른쪽 = 카드 이름(토마토색). 내가 당했으면 판이 토마토색.
func _toast_for(state: MatchState, type: int, caster: int, target: int) -> Dictionary:
	var caster_name: String = _name_of(state, caster)
	var left: String = caster_name
	if target != 0 and target != caster:
		left = "%s → %s" % [caster_name, _name_of(state, target)]
	elif target == caster:
		# 2026-12-17 사용자: "→ 자기" 대신 이름을 한 번 더 써서 누구에게 썼는지 바로 알게.
		left = "%s → %s" % [caster_name, caster_name]
	elif target == 0 and int(Catalog.card(type).target) == Catalog.Target.ALL:
		left = "%s → 모두" % caster_name
	return {"left": left, "right": str(Catalog.card(type).name), "mine": target == _me and caster != _me, "age": 0.0}


func _name_of(state: MatchState, peer: int) -> String:
	if peer == _me:
		return "나"
	var player: MatchPlayer = state.find_player(peer)
	return player.display_name if player != null else "?"


## 사람 머리 위(이 Control 좌표). 나 · 모두 · 안 보이는 사람 = 화면 가운데 위(내 몸은 내 화면에 안 보인다).
func _head_point(peer: int, ratio: float) -> Vector2:
	var fallback := Vector2(size.x * 0.5, size.y * 0.36)
	if peer == 0 or peer == _me or game == null:
		return fallback
	var actor: Node3D = game.actors.get(peer)
	var camera: Camera3D = game.camera
	if actor == null or camera == null or not actor.has_method("name_anchor"):
		return fallback
	var anchor: Vector3 = actor.name_anchor()
	if camera.is_position_behind(anchor):
		return fallback
	var point: Vector2 = camera.unproject_position(anchor) / ratio
	return point.clamp(Vector2(60, 60), size - Vector2(60, 60))


## [2026-12-18 유도선] 왼쪽 위 점수 줄에서 이 사람 자리 표시(동그라미) 가운데 — 화면(캔버스) 좌표.
## 줄이 안 보이면 Vector2.INF. 줄 순서 = 경기 상태의 사람 순서(_update_rows).
func row_badge(peer: int) -> Vector2:
	if not SHOW_SCORES or not visible or _rows.is_empty() or game == null:
		return Vector2.INF
	var players: Array = game.controller.state.players
	for index in range(mini(players.size(), _rows.size())):
		if (players[index] as MatchPlayer).peer_id == peer:
			return get_global_transform_with_canvas() * Vector2(LIST_AT.x + 14, LIST_AT.y + ROW * index + ROW * 0.5)
	return Vector2.INF


## [2026-12-18 유도선] LoungeHud 가 매 프레임 부른다. 바뀔 때만 다시 그린다(점수 판 전체를 매 프레임 그리지 않게).
func show_guide_ring(peer: int) -> void:
	if peer != _guide_peer:
		_guide_peer = peer
		queue_redraw()


## 내 손패(왼쪽 아래 부채) 위쪽 가운데.
func _hand_point() -> Vector2:
	var rect: Rect2 = HandFan.HAND_RECT
	return Vector2((rect.position.x + rect.size.x * 0.5) * size.x, rect.position.y * size.y)


func _draw() -> void:
	var font: Font = Style.font("heading")
	if SHOW_SCORES:
		_draw_rows(font)
	_draw_banner(font)
	_draw_flights()
	_draw_toasts(font)


func _draw_rows(font: Font) -> void:
	if _rows.is_empty():
		return
	# 흐린 판(_frost) 테두리: 진한 갈색 테 + 안쪽 크림색 가는 선(스티커 판과 같은 테).
	draw_style_box(_box(Color.TRANSPARENT, Look.INK, 3, int(PANEL_RADIUS)), _panel)
	draw_style_box(_box(Color.TRANSPARENT, Color(Look.PAPER, 0.22), 1, int(PANEL_RADIUS) - 3), _panel.grow(-3.0))
	for index in range(_rows.size()):
		var row: Array = _rows[index]
		var top: float = LIST_AT.y + ROW * index
		var middle: float = top + ROW * 0.5
		if row[3]:
			_plate(Rect2(LIST_AT.x - 8, top + 3, SCORE_RIGHT - LIST_AT.x + 18, ROW - 6), Look.TOMATO, 14)
		EffectIcons.draw_seat_badge(self, Vector2(LIST_AT.x + 14, middle), int(row[0]), 12.0)
		if _guide_peer != 0 and game != null and index < game.controller.state.players.size() and (game.controller.state.players[index] as MatchPlayer).peer_id == _guide_peer:
			_draw_guide_ring(Vector2(LIST_AT.x + 14, middle))
		var name: String = str(row[1])
		var base: float = middle + NAME_SIZE * 0.36
		_word(font, Vector2(LIST_AT.x + NAME_LEFT, base), name, NAME_SIZE, Look.PAPER, NAME_WIDTH)
		if row[4]:
			var width: float = minf(font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x, NAME_WIDTH)
			draw_rect(Rect2(LIST_AT.x + NAME_LEFT, base + 5, width, 4), Look.MUSTARD)
		var score: String = str(row[2])
		var score_width: float = font.get_string_size(score, HORIZONTAL_ALIGNMENT_LEFT, -1, SCORE_SIZE).x
		_word(font, Vector2(SCORE_RIGHT - score_width, middle + SCORE_SIZE * 0.36), score, SCORE_SIZE, Look.MUSTARD)
		var x: float = SCORE_RIGHT + 18
		var tags: Array = row[5]
		for tag_index in range(mini(tags.size(), MAX_TAGS)):
			var tag: String = str(tags[tag_index])
			var tag_width: float = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE).x
			_plate(Rect2(x, middle - 14, tag_width + 16, 28), Look.PAPER, 9, 2.0, 3.0)
			draw_string(font, Vector2(x + 8, middle + TAG_SIZE * 0.36), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE, Look.TOMATO)
			x += tag_width + 24
		if tags.size() > MAX_TAGS:
			_word(font, Vector2(x, middle + TAG_SIZE * 0.36), "+%d" % (tags.size() - MAX_TAGS), TAG_SIZE, Look.PAPER)


## 유도선과 같은 크림 점선 고리(옅은 잉크 그림자 위). 반지름 = GUIDE_RADIUS(HUD 배율 전 px).
func _draw_guide_ring(center: Vector2) -> void:
	var segments := PackedVector2Array()
	for dash in range(GUIDE_DASHES):
		var from: float = TAU * dash / GUIDE_DASHES
		var to: float = from + TAU / GUIDE_DASHES * 0.55
		segments.append(center + Vector2.from_angle(from) * GUIDE_RADIUS)
		segments.append(center + Vector2.from_angle((from + to) * 0.5) * GUIDE_RADIUS)
		segments.append(center + Vector2.from_angle((from + to) * 0.5) * GUIDE_RADIUS)
		segments.append(center + Vector2.from_angle(to) * GUIDE_RADIUS)
	draw_multiline(segments, Color(0.07, 0.08, 0.11, 0.45), 7.0, true)
	draw_multiline(segments, Color("efe8d8"), 3.5, true)


func _draw_banner(font: Font) -> void:
	var age: float = _time - _banner_from
	var fade: float = clampf(1.0 - (_time - _banner_until) / BANNER_FADE, 0.0, 1.0)
	if age < 0.0 or fade <= 0.0 or _banner_title.is_empty():
		return
	var grow: float = clampf(age / 0.28, 0.0, 1.0)
	var pop: float = 1.0 + 2.70158 * pow(grow - 1.0, 3.0) + 1.70158 * pow(grow - 1.0, 2.0)
	var width: float = font.get_string_size(_banner_title, HORIZONTAL_ALIGNMENT_LEFT, -1, BANNER_SIZE).x + 64.0
	var height: float = BANNER_SIZE + 30.0
	var center := Vector2(size.x * 0.5, _banner_top + height * 0.5)
	var fill: Color = Look.TOMATO if _banner_mine else Look.PAPER
	draw_set_transform(center, BANNER_TILT, Vector2.ONE * lerpf(0.55, 1.0, pop))
	_plate(Rect2(-width * 0.5, -height * 0.5, width, height), Color(fill, fade), 20, 4.0, 7.0, fade)
	var ink: Color = Color(Look.INK, fade)
	var text_at := Vector2(-width * 0.5 + 32.0, BANNER_SIZE * 0.36)
	if _banner_mine:
		draw_string_outline(font, text_at, _banner_title, HORIZONTAL_ALIGNMENT_LEFT, -1, BANNER_SIZE, 10, ink)
		draw_string(font, text_at, _banner_title, HORIZONTAL_ALIGNMENT_LEFT, -1, BANNER_SIZE, Color(Look.PAPER, fade))
	else:
		draw_string(font, text_at, _banner_title, HORIZONTAL_ALIGNMENT_LEFT, -1, BANNER_SIZE, ink)
	draw_set_transform(Vector2.ZERO)
	# 아래 한 줄: 방해 시간 막대 · 끝나면 던지는 사람에게 "던지세요!".
	var sub: String = ""
	if _disrupt > 0.0:
		sub = "방해 시간" if _banner_mine else "카드 쓸 시간"
	elif _banner_mine:
		sub = "던지세요!"
	if sub.is_empty():
		return
	var sub_width: float = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, SUB_SIZE).x
	var line_y: float = center.y + height * 0.5 + 34.0
	# 글과 막대를 진한 갈색 딱지 위에 올린다 — 판이 낮게 뜨면 뒤의 머신 간판 글자와 겹쳐 읽기 어려웠다(2026-12-17 촬영).
	var tag_width: float = maxf(sub_width, BAR_SIZE.x if _disrupt > 0.0 else 0.0) + 32.0
	var tag_bottom: float = line_y + (14.0 + BAR_SIZE.y + 10.0 if _disrupt > 0.0 else 10.0)
	_plate(Rect2(center.x - tag_width * 0.5, line_y - SUB_SIZE - 6.0, tag_width, tag_bottom - (line_y - SUB_SIZE - 6.0)), Color(Look.INK, 0.92 * fade), 12, 0.0, 3.0, fade)
	_word(font, Vector2(center.x - sub_width * 0.5, line_y), sub, SUB_SIZE, Color(Look.MUSTARD if _disrupt <= 0.0 else Look.PAPER, fade), -1.0, fade)
	if _disrupt > 0.0:
		var total: float = maxf(MatchController.DISRUPT_SECONDS, 0.01)
		var bar := Rect2(center.x - BAR_SIZE.x * 0.5, line_y + 14.0, BAR_SIZE.x, BAR_SIZE.y)
		_plate(bar, Color(Look.PAPER, 0.18 * fade), 7, 0.0, 0.0, fade)
		var fill_rect := Rect2(bar.position + Vector2(3, 3), Vector2((bar.size.x - 6) * clampf(_disrupt / total, 0.0, 1.0), bar.size.y - 6))
		if fill_rect.size.x > 1.0:
			_plate(fill_rect, Color(Look.MUSTARD, fade), 4, 0.0, 0.0, fade)


func _draw_flights() -> void:
	for flight: Dictionary in _flights:
		var from: Vector2 = flight.from
		var to: Vector2 = flight.to
		var age: float = flight.age
		if age < FLY_SECONDS:
			var k: float = ease(clampf(age / FLY_SECONDS, 0.0, 1.0), 0.6)
			var mid: Vector2 = (from + to) * 0.5 + Vector2(0, -FLY_ARC)
			var at: Vector2 = from.lerp(mid, k).lerp(mid.lerp(to, k), k)
			var spin: float = (1.0 - k) * TAU * 0.75 - 0.12
			var texture: Texture2D = CardFaces.face(int(flight.type))
			draw_set_transform(at, spin, Vector2.ONE * lerpf(0.75, 1.15, k))
			draw_rect(Rect2(-FLY_CARD * 0.5 + Vector2(3, 5), FLY_CARD), Color(Look.INK, 0.55))
			draw_texture_rect(texture, Rect2(-FLY_CARD * 0.5, FLY_CARD), false)
			draw_set_transform(Vector2.ZERO)
		else:
			# 꽂힌 자리에서 "팡": 토마토색 고리가 퍼지며 사라지고 짧은 줄 여섯 개가 튄다.
			var b: float = clampf((age - FLY_SECONDS) / BURST_SECONDS, 0.0, 1.0)
			var fade: float = 1.0 - b
			draw_arc(to, lerpf(18.0, 74.0, b), 0.0, TAU, 32, Color(Look.TOMATO, fade), 6.0 * fade + 1.0, true)
			for ray in range(6):
				var direction := Vector2.RIGHT.rotated(TAU * ray / 6.0 + 0.3)
				draw_line(to + direction * lerpf(30.0, 86.0, b), to + direction * lerpf(44.0, 104.0, b), Color(Look.MUSTARD, fade), 5.0, true)


func _draw_toasts(font: Font) -> void:
	# 알림은 차례 알림 판 · 방해 막대 아래부터 쌓는다(차례 알림이 사라지면 그 자리로 올라온다).
	var y: float = _toast_top
	for index in range(_toasts.size() - 1, -1, -1):
		var toast: Dictionary = _toasts[index]
		var alpha: float = clampf(toast.age / 0.15, 0.0, 1.0) * clampf((TOAST_SECONDS - toast.age) / 0.4, 0.0, 1.0)
		var left: String = str(toast.left)
		var right: String = str(toast.right)
		var left_width: float = font.get_string_size(left, HORIZONTAL_ALIGNMENT_LEFT, -1, TOAST_SIZE).x
		var right_width: float = font.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, TOAST_SIZE).x
		var width: float = left_width + right_width + 18.0 + 40.0
		var height: float = TOAST_SIZE + 20.0
		var rect := Rect2(size.x * 0.5 - width * 0.5, y, width, height)
		var mine: bool = toast.mine
		_plate(rect, Color(Look.TOMATO if mine else Look.PAPER, alpha), 14, 3.0, 5.0, alpha)
		var base: float = y + height * 0.5 + TOAST_SIZE * 0.36
		draw_string(font, Vector2(rect.position.x + 20.0, base), left, HORIZONTAL_ALIGNMENT_LEFT, -1, TOAST_SIZE,
			Color(Look.PAPER if mine else Look.INK, alpha))
		draw_string(font, Vector2(rect.position.x + 20.0 + left_width + 18.0, base), right, HORIZONTAL_ALIGNMENT_LEFT, -1, TOAST_SIZE,
			Color(Look.MUSTARD if mine else Look.TOMATO, alpha))
		y += height + TOAST_GAP


## 스티커 판: 아래로 떨어진 잉크 그림자 + 채움 + 잉크 테두리.
func _plate(rect: Rect2, fill: Color, radius: int, border: float = 3.0, drop: float = 4.0, alpha: float = 1.0) -> void:
	if drop > 0.0:
		draw_style_box(_box(Color(Look.INK, alpha), Color.TRANSPARENT, 0, radius), Rect2(rect.position + Vector2(0, drop), rect.size))
	draw_style_box(_box(fill, Color(Look.INK, alpha), int(border), radius), rect)


func _box(fill: Color, edge: Color, border: int, radius: int) -> StyleBoxFlat:
	var key := "%s|%s|%d|%d" % [fill.to_html(), edge.to_html(), border, radius]
	if _boxes.has(key):
		return _boxes[key]
	if _boxes.size() > 64:
		_boxes.clear()
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.corner_detail = 8
	box.anti_aliasing = true
	if border > 0:
		box.border_color = edge
		box.set_border_width_all(border)
	_boxes[key] = box
	return box


## 잉크 외곽선 글자(스티커 모양 글자).
func _word(font: Font, at: Vector2, text: String, font_size: int, fill: Color, width: float = -1.0, alpha: float = 1.0) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, 7, Color(Look.INK, alpha))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, fill)
