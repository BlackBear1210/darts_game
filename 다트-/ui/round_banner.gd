extends Control
## 화면 위 가운데 라운드·남은 시간(2026-12-03 HUD 시안 §2 — 예전 "다트 라운드 → 다음 카드 충전 라운드" 글줄을 걷어 냈다).
##   라운드 점   ◆ 라운드 수만큼(지난 라운드 옅게 · 지금 금색 · 남은 것 테두리) + "2/5". 반투명 판 위.
##   남은 시간   내 차례(조준) = 점 아래 큰 숫자 + 얇은 막대 · 남의 차례·카드 충전 = 점 옆 작은 숫자.
##               5초 이하면 빨강으로 바뀌어 톡톡 커지고, 3초부터 째깍 소리가 난다.
##   단계 판     단계가 바뀔 때 가운데에 "카드 충전 / 2 라운드" 같은 판을 잠깐(PHASE_SECONDS).
## 차례·남은 다트는 다트 머신 LED·다트 창이 보여 주므로 여기에 쓰지 않는다(정보마다 한 곳만).
## [붙이는 법] 화면 전체 크기 Control 로 add_child 하고 매 프레임 show_state() 를 부른다(ui/lounge_hud.gd).

const Style = preload("res://ui/lounge_style.gd")
const Sfx = preload("res://art/audio/sfx.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const EffectIcons = preload("res://ui/effect_icons.gd")

## 이 초 이하면 급하다(빨강 · 맥박), 이 초부터 째깍 소리.
const URGENT_SECONDS: float = 5.0
const TICK_SECONDS: int = 3
## 라운드 점 판: 위 · 높이 · 점 간격 · 점 반지름 · 작은 초 칸 너비.
const PILL_TOP: float = 22.0
const PILL_HEIGHT: float = 40.0
const DOT_STEP: float = 24.0
const DOT: float = 8.0
const SMALL_TIMER_WIDTH: float = 70.0
## 큰 남은 초 판(내 차례): 위 · 크기 · 숫자 크기 · 막대 너비.
const BIG_TOP: float = 72.0
const BIG_SIZE := Vector2(220, 78)
const BIG_FONT: int = 50
const BAR_WIDTH: float = 168.0
## 단계 판: 위 · 크기 · 떠 있는 시간(초).
const PHASE_TOP: float = 170.0
const PHASE_SIZE := Vector2(460, 100)
const PHASE_SECONDS: float = 1.8
const URGENT := Color8(226, 104, 92)

var _round: int = 1
var _total: int = 5
var _left: float = 0.0
var _limit: float = 1.0
var _big: bool = false
var _phase_title: String = ""
var _phase_age: float = PHASE_SECONDS
var _time: float = 0.0
var _last_tick: int = -1
## 지금 그려 둔 그림의 값(_look).
var _drawn: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## round_number·total_rounds = 지금/전체 라운드(전체를 모르면 0), phase = 단계 이름(바뀌면 가운데 판),
## seconds·limit = 남은 초·그 단계 전체 초, big = 큰 남은 초(내가 던질 차례).
func show_state(round_number: int, total_rounds: int, phase: String, seconds: float, limit: float, big: bool, delta: float) -> void:
	_time += delta
	if phase != _phase_title or round_number != _round:
		_phase_age = 0.0
		_last_tick = -1
	_round = round_number
	_total = total_rounds
	_phase_title = phase
	_phase_age += delta
	_left = maxf(0.0, seconds)
	_limit = maxf(1.0, limit)
	_big = big
	var whole: int = ceili(_left)
	if whole <= TICK_SECONDS and whole > 0 and whole != _last_tick:
		_last_tick = whole
		Sfx.play(self, "tick", -10.0, 1.0 + (TICK_SECONDS - whole) * 0.08, Preferences.BUS_GAME)
	# 숫자·막대가 실제로 달라질 때만 다시 그린다(2026-12-16 렉: 매 프레임 그리면 0.5ms).
	var look: Array = _look()
	if look != _drawn:
		_drawn = look
		queue_redraw()


## 그림을 정하는 값. 단계 판이 떠 있거나 급한 초(맥박)면 매 프레임 달라진다. 막대는 반 픽셀 단위로 본다.
func _look() -> Array:
	var moving: bool = _left <= URGENT_SECONDS and _left > 0.0
	return [_round, _total, _big, _phase_title, ceili(_left), _left if moving else 0.0, minf(_phase_age, PHASE_SECONDS),
		roundi(BAR_WIDTH * 2.0 * clampf(_left / _limit, 0.0, 1.0)) if _big else 0]


## 단계 판이 떠 있는가(시험·다른 HUD 가 겹치지 않게 볼 때).
func phase_showing() -> bool:
	return _phase_age < PHASE_SECONDS


func _shown_rounds() -> int:
	return _total if _total > 0 else maxi(_round + 2, 5)


func _draw() -> void:
	var middle: float = size.x * 0.5
	var heading: Font = Style.font("heading")
	var urgent: bool = _left <= URGENT_SECONDS
	var seconds_color: Color = URGENT if urgent else Style.CREAM
	# 라운드 점 판.
	var dots: int = _shown_rounds()
	var width: float = 26.0 + dots * DOT_STEP + 50.0 + (SMALL_TIMER_WIDTH if not _big else 0.0)
	var pill := Rect2(Vector2(middle - width * 0.5, PILL_TOP), Vector2(width, PILL_HEIGHT))
	draw_style_box(_plate(20), pill)
	var center_y: float = PILL_TOP + PILL_HEIGHT * 0.5
	for index in range(dots):
		var dot := Vector2(pill.position.x + 26.0 + index * DOT_STEP, center_y)
		if index < _round - 1:
			EffectIcons.draw_diamond(self, dot, DOT, Color(EffectIcons.SOFT, 0.78))
		elif index == _round - 1:
			EffectIcons.draw_diamond(self, dot, DOT, EffectIcons.GOOD)
		else:
			EffectIcons.draw_diamond(self, dot, DOT, Color(EffectIcons.SOFT, 0.6), false)
	var count_x: float = pill.position.x + 26.0 + dots * DOT_STEP - 4.0
	var count: String = "%d/%d" % [_round, _total] if _total > 0 else str(_round)
	draw_string(heading, Vector2(count_x, center_y + 6), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, EffectIcons.SOFT)
	if not _big:
		var divider: float = pill.end.x - SMALL_TIMER_WIDTH
		draw_line(Vector2(divider, PILL_TOP + 8), Vector2(divider, PILL_TOP + PILL_HEIGHT - 8), Color(EffectIcons.SOFT, 0.35), 2.0)
		_draw_seconds(heading, Vector2(divider + SMALL_TIMER_WIDTH * 0.5, center_y + 9), 26, seconds_color, urgent)
	else:
		# 큰 남은 초 + 얇은 막대.
		var big := Rect2(Vector2(middle - BIG_SIZE.x * 0.5, BIG_TOP), BIG_SIZE)
		draw_style_box(_plate(14), big)
		_draw_seconds(heading, Vector2(middle, BIG_TOP + 50), BIG_FONT, seconds_color, urgent)
		var bar := Rect2(Vector2(middle - BAR_WIDTH * 0.5, BIG_TOP + 64), Vector2(BAR_WIDTH, 5))
		draw_rect(bar, Color(1, 1, 1, 0.2))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(_left / _limit, 0.0, 1.0), bar.size.y)), URGENT if urgent else EffectIcons.GOOD)
	# 단계 판.
	if _phase_age < PHASE_SECONDS:
		var alpha: float = clampf(_phase_age / 0.15, 0.0, 1.0) * clampf((PHASE_SECONDS - _phase_age) / 0.4, 0.0, 1.0)
		var plate := Rect2(Vector2(middle - PHASE_SIZE.x * 0.5, PHASE_TOP), PHASE_SIZE)
		var box: StyleBoxFlat = _plate(18)
		box.bg_color.a *= alpha
		box.shadow_color.a *= alpha
		draw_style_box(box, plate)
		_draw_centered(heading, Vector2(middle, PHASE_TOP + 58), _phase_title, 54, Color(Style.CREAM, alpha))
		_draw_centered(heading, Vector2(middle, PHASE_TOP + 88), "%d 라운드" % _round, 19, Color(EffectIcons.SOFT, alpha))


## 남은 초. 급하면 초가 바뀌는 순간 1.25배로 톡 커졌다 돌아온다.
func _draw_seconds(font: Font, baseline_center: Vector2, font_size: int, color: Color, urgent: bool) -> void:
	var beat: float = 1.0 - (_left - floorf(_left))
	var pop: float = 1.0 + 0.25 * exp(-beat * 8.0) if urgent and _left > 0.0 else 1.0
	_draw_centered(font, baseline_center, "%d" % ceili(_left), int(font_size * pop), color)


func _draw_centered(font: Font, baseline_center: Vector2, text: String, font_size: int, color: Color) -> void:
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, baseline_center - Vector2(width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _plate(radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = EffectIcons.PLATE
	box.set_corner_radius_all(radius)
	box.shadow_color = Color(0, 0, 0, 0.25)
	box.shadow_size = 2
	box.shadow_offset = Vector2(0, 2)
	return box
