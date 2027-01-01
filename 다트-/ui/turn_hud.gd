extends Control
## [2026-12-17 고친 뒤 — 플레이테스트 설문 · 바탕화면 고칠것_12가지 · 체험판 DARTY_고친뒤_체험판_2026-12-17.html]
## 경기 화면의 점수 목록과 차례 알림. 모양은 메뉴의 스티커 모양(ui/ui_look.gd)과 같은 색 · 같은 글꼴(주아)이다.
##   1) 왼쪽 위 점수 목록: 자리 기호 · 이름 · 점수 · 걸린 효과(카드 그림 동그라미 최대 MAX_DISCS 개, 금 테 = 도움 · 빨강 테 = 방해). 지금 던지는 사람 줄은 토마토색 판.
##      2026-12-04 "경기 중 왼쪽 위 목록은 필요 없다" 로 껐던 것을 설문 B·D("누가 몇 점인지 · 무슨 효과가 걸렸는지 모르겠다")로 다시 켰다.
##      SHOW_SCORES = false 면 예전처럼 숨긴다.
##      [2026-12-17 사용자 "배경에 묻혀 잘 안 보인다 → 뒤를 흐릿하게 깔고 하나로 묶자"] 목록 전체 뒤에 흐린 판(_frost)을 깐다:
##      뒤 화면을 흐리게 + 진한 갈색으로 눌러 크림색 이름이 늘 또렷하다. 판 크기는 줄 수 · 효과 동그라미 수에 맞춘다.
##   2) 차례 알림: 차례가 바뀔 때마다 가운데 위에 "내 차례!" / "지우 차례". 방해 시간(MatchController.DISRUPT_SECONDS) 동안은
##      그 아래 줄어드는 막대와 "방해 시간"(던지는 사람) / "카드 쓸 시간"(나머지 사람)을 보인다.
## 누가 누구에게 카드를 썼는지는 화면 오른쪽 더미가 알려 준다(ui/card_alert.gd, 2026-12-26 — 과녁 위 알림 줄은 없앴다).
## [붙이는 법] ui/lounge_hud.gd 가 _root 에 add_child 하고 매 프레임 refresh() 를 부른다. 그리기만 한다(입력 없음).
## 움직이는 것이 있을 때만 다시 그린다(점수 목록은 바뀌었을 때만) — docs/개발_주의사항_렉과_핑.md.

const Style = preload("res://ui/lounge_style.gd")
const Look = preload("res://ui/ui_look.gd")
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const EffectIcons = preload("res://ui/effect_icons.gd")
const Sfx = preload("res://art/audio/sfx.gd")
const Preferences = preload("res://ui/player_preferences.gd")

const SHOW_SCORES: bool = true

## 점수 목록.
## 흐린 판이 화면 끝에 붙지 않게 2026-12-17 (22, 24) → (36, 32) · 점수 오른쪽 끝도 같이 옮겼다.
const LIST_AT := Vector2(36, 32)
const ROW: float = 46.0
const NAME_SIZE: int = 23
const SCORE_SIZE: int = 28
const NAME_LEFT: float = 44.0
const NAME_WIDTH: float = 140.0
const SCORE_RIGHT: float = 258.0
## 걸린 효과 동그라미: 최대 개수 · 사이 간격 · 그림 반지름. 넘치면 뒤에 "+2" 처럼 적는다.
const MAX_DISCS: int = 4
const DISC_STEP: float = 39.0
const DISC_RADIUS: float = 16.0
const MORE_SIZE: int = 16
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
const BAR_SIZE := Vector2(190, 14)
const BAR_GAP: float = 14.0

var game: Node
## 차례 알림 글을 띄우는가. 튜토리얼에서는 할 일 판이 대신 알려 주므로 끈다(소리는 그대로).
var show_banner: bool = true
## 점수 목록 줄: [자리, 이름, 점수, 던지는 중, 나, [[카드, 도움이 되는가]…]]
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
var _disrupt: float = 0.0
var _me: int = 0
var _boxes: Dictionary = {}
## 점수 목록 뒤 흐린 판(부모 그림 뒤에 그린다 — show_behind_parent) · 그 자리.
var _frost: ColorRect
var _panel := Rect2()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 카드 그림을 작게 그려도 도트처럼 깨지지 않게 줄인 그림(mipmap)을 쓴다.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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


## 매 프레임(LoungeHud._process). playing = 경기 중(라운지 · 결과 화면이 아님).
## top_clear = 위 라운드 표시가 차지한 아래 끝(이 Control 좌표).
func refresh(state: MatchState, me_id: int, area: Vector2, playing: bool, delta: float, top_clear: float = 150.0) -> void:
	_me = me_id
	_banner_top_goal = top_clear + BANNER_GAP
	if _banner_top < 0.0:
		_banner_top = _banner_top_goal
	elif not is_equal_approx(_banner_top, _banner_top_goal):
		_banner_top = lerpf(_banner_top, _banner_top_goal, 1.0 - exp(-BANNER_FOLLOW * delta))
		if absf(_banner_top - _banner_top_goal) < 0.5: _banner_top = _banner_top_goal
	size = area
	_time += delta
	visible = playing
	if not playing:
		_turn_seen = -1
		_rows.clear()
		_frost.visible = false
		return
	var changed: bool = _update_rows(state, me_id)
	_update_banner(state, me_id)
	if changed or _animating():
		queue_redraw()


func _update_rows(state: MatchState, me_id: int) -> bool:
	if not SHOW_SCORES:
		return false
	var active: MatchPlayer = state.active_player()
	var rows: Array = []
	for player in state.players:
		var discs: Array = []
		for icon: Dictionary in player.card_effects.get("effect_icons", []):
			discs.append([int(icon.card), Catalog.helps_target(int(icon.card))])
		rows.append([player.seat, player.display_name, _score_text(player.score), player == active, player.peer_id == me_id, discs])
	if rows == _rows:
		return false
	_rows = rows
	_fit_panel()
	return true


## 흐린 판을 지금 줄들에 맞춘다: 왼쪽 위 = 목록 시작 − 여백, 너비 = 가장 긴 줄(효과 동그라미까지), 높이 = 줄 수.
func _fit_panel() -> void:
	var right: float = SCORE_RIGHT + 10.0
	for row: Array in _rows:
		var count: int = (row[5] as Array).size()
		if count > 0: right = maxf(right, SCORE_RIGHT + 14.0 + mini(count, MAX_DISCS) * DISC_STEP + (26.0 if count > MAX_DISCS else 0.0))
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
		_banner_title = tr("내 차례!" if _banner_mine else "%s 차례" % active.display_name)
		_banner_from = _time
		_banner_until = _time + BANNER_SECONDS
		if _banner_mine: Sfx.play(self, "my_turn", -6.0, 1.0, Preferences.BUS_GAME)
	# 내 차례인데 아직 앉아 있으면 일어설 때까지 판을 남긴다(그 전에는 다트를 던질 수 없다).
	var waiting_for_me: bool = _banner_mine and state.phase == MatchState.Phase.AIMING and active != null and active.peer_id == me_id \
		and state.punish_target == 0 and _seated()
	if _disrupt > 0.0 or waiting_for_me:
		_banner_until = maxf(_banner_until, _time + 0.45)


func _seated() -> bool:
	return game.has_method("is_seated") and bool(game.is_seated(_me))


## 내 차례에 지금 할 일 한 줄: 앉아 있으면 일어서기 → 투척선으로 → 던지기.
func _my_step() -> String:
	if _seated():
		return "Space로 일어나세요!"
	if game.has_method("can_throw_from") and not bool(game.can_throw_from(_me)):
		return "투척선으로 가세요!"
	return "던지세요!"


func _animating() -> bool:
	return _time < _banner_until + BANNER_FADE + 0.05 or not is_equal_approx(_banner_top, _banner_top_goal)


func _draw() -> void:
	var font: Font = Style.font("heading")
	if SHOW_SCORES:
		_draw_rows(font)
	if show_banner:
		_draw_banner(font)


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
		var name: String = tr(str(row[1]))
		var base: float = middle + NAME_SIZE * 0.36
		_word(font, Vector2(LIST_AT.x + NAME_LEFT, base), name, NAME_SIZE, Look.PAPER, NAME_WIDTH)
		if row[4]:
			var width: float = minf(font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_SIZE).x, NAME_WIDTH)
			draw_rect(Rect2(LIST_AT.x + NAME_LEFT, base + 5, width, 4), Look.MUSTARD)
		var score: String = str(row[2])
		var score_width: float = font.get_string_size(score, HORIZONTAL_ALIGNMENT_LEFT, -1, SCORE_SIZE).x
		_word(font, Vector2(SCORE_RIGHT - score_width, middle + SCORE_SIZE * 0.36), score, SCORE_SIZE, Look.MUSTARD)
		var x: float = SCORE_RIGHT + 18
		var discs: Array = row[5]
		for order in range(mini(discs.size(), MAX_DISCS)):
			var center := Vector2(x + DISC_RADIUS + order * DISC_STEP, middle)
			EffectIcons.draw_card_disc(self, discs[order][0], center, DISC_RADIUS)
			draw_arc(center, DISC_RADIUS + 1.0, 0.0, TAU, 32, EffectIcons.GOOD if discs[order][1] else EffectIcons.BAD, 3.0, true)
		if discs.size() > MAX_DISCS:
			_word(font, Vector2(x + MAX_DISCS * DISC_STEP, middle + MORE_SIZE * 0.36), "+%d" % (discs.size() - MAX_DISCS), MORE_SIZE, Look.PAPER)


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
	# 아래 한 줄: 방해 시간 막대 · 끝나면 던지는 사람에게 지금 할 일(_my_step).
	var sub: String = ""
	if _disrupt > 0.0:
		sub = "방해 시간" if _banner_mine else "카드 쓸 시간"
	elif _banner_mine:
		sub = _my_step()
	if sub.is_empty():
		return
	sub = tr(sub)
	var sub_width: float = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, SUB_SIZE).x
	var line_y: float = center.y + height * 0.5 + 34.0
	# 글과 막대를 진한 갈색 딱지 위에 올린다 — 판이 낮게 뜨면 뒤의 머신 간판 글자와 겹쳐 읽기 어려웠다(2026-12-17 촬영).
	# 막대는 글 옆 한 줄(2026-12-18): 과녁이 10% 커져 두 줄이면 라운드 첫 차례에 과녁 맨 위 숫자를 가렸다.
	var row_width: float = sub_width + (BAR_GAP + BAR_SIZE.x if _disrupt > 0.0 else 0.0)
	var left: float = center.x - row_width * 0.5
	_plate(Rect2(left - 16.0, line_y - SUB_SIZE - 6.0, row_width + 32.0, SUB_SIZE + 16.0), Color(Look.INK, 0.92 * fade), 12, 0.0, 3.0, fade)
	_word(font, Vector2(left, line_y), sub, SUB_SIZE, Color(Look.MUSTARD if _disrupt <= 0.0 else Look.PAPER, fade), -1.0, fade)
	if _disrupt > 0.0:
		var total: float = maxf(MatchController.DISRUPT_SECONDS, 0.01)
		var bar := Rect2(left + sub_width + BAR_GAP, line_y - SUB_SIZE * 0.36 - BAR_SIZE.y * 0.5, BAR_SIZE.x, BAR_SIZE.y)
		_plate(bar, Color(Look.PAPER, 0.18 * fade), 7, 0.0, 0.0, fade)
		var fill_rect := Rect2(bar.position + Vector2(3, 3), Vector2((bar.size.x - 6) * clampf(_disrupt / total, 0.0, 1.0), bar.size.y - 6))
		if fill_rect.size.x > 1.0:
			_plate(fill_rect, Color(Look.MUSTARD, fade), 4, 0.0, 0.0, fade)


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
