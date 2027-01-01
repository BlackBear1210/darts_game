extends CanvasLayer
## 로딩창. 게임을 켤 때 · 방에 들어갈 때 화면이 멈추는 동안 덮는다(2026-12-03 사용자 "렉을 로딩창으로 대체").
##
## [왜 단계형인가] 경기 장면 만들기 · 처음 그리기는 메인 스레드에서만 돼서 그동안 화면이 통째로 멈춘다.
## 계속 도는 표시는 멈추면 고장처럼 보인다 → 한 단계 = 다트 한 발이 꽂히는 식으로 툭툭 넘어간다.
## 멈춘 동안 보이는 것은 "다트가 꽂혀 있고 다음 발을 기다리는" 모습이라 어색하지 않다.
##
## [발 사이 간격] 실제 일이 한꺼번에 끝나도 다트는 앞 발이 꽂히고 DART_GAP 뒤에야 다음 발이 날아온다.
## 간격은 "보이는 시간"으로 센다 — 화면이 멈춘 동안은 한 프레임만큼만 흐른 것으로 쳐서, 멈춘 뒤에 밀린 발이 몰아서 꽂히지 않는다
## (2026-12-03 사용자 "다트가 안 꽂히다가 세 발이 한꺼번에 꽂히고 실행돼 — 자연스럽게 납득이 가야 해").
## 화면을 멈추게 할 일은 부르는 쪽이 wait_landed 로 그 발이 꽂힌 모습이 그려진 뒤에 한다.
##
## [구성 · 1920×1080 기준 화면] 왼쪽 위 로고 · 왼쪽 큰 과녁(다트 3발 = 3단계) · 과녁 아래 남은 다트 칸 + 상태 글 ·
## 오른쪽 오늘의 카드(art/cards 그림 + 한 줄 효과) · 맨 아래 띠에 팁 한 줄.
## 화면 비율이 달라도 기준 화면을 가운데에 맞춰 줄이고 늘린다(바탕과 아래 띠는 화면 전체).

const Style = preload("res://ui/lounge_style.gd")
const Logo = preload("res://ui/darty_logo.gd")
const CardCatalog = preload("res://game/card_round/rules/card_catalog.gd")
const Language = preload("res://lang/language.gd")

## 화면 맨 위 층(HUD · 설정 창보다 위).
const LAYER: int = 120
const DESIGN := Vector2(1920, 1080)
## 단계 수 = 다트 수.
const STEPS: int = 3
## 꽂힌 다트 수 → 상태 글. boot = 게임 켤 때, room = 방 들어갈 때.
const WORDS := {
	"boot": ["게임 여는 중", "펍 여는 중", "펍 짓는 중", "준비 완료"],
	"room": ["입장 준비 중", "펍 짓는 중", "자리 잡는 중", "입장!"],
}
## 맨 아래 팁(해요체 한 줄). 지금 조작 · 규칙과 맞는 것만 둔다 — 조작이 바뀌면 여기도 고친다.
const TIPS: Array[String] = [
	"Space 를 길게 누를수록 높이 뛰어요",
	"꽉 충전하면 화면이 10% 당겨져요",
	"자기 색 의자에 F 로 앉아요",
	"Esc 로 설정을 열어요",
	"같은 카드는 손패에 2장까지 들어와요",
	"카드는 겨눈 사람에게 좌클릭, 나에게는 우클릭이에요",
	"Q 로 다트와 카드를 바꿔 들어요",
	"빈손으로 좌클릭하면 앞사람을 밀어요",
	"구역 카드는 과녁 칸을 겨누고 클릭해요",
	"정밀 조정 · 홀짝은 Z · X 로 골라요",
	"재도전 카드는 경기당 한 번만 써요",
]

## 과녁 가운데와 숫자 띠 바깥 반지름(기준 화면 px). 링 비율은 경기 과녁(BoardLayout)과 같고,
## 더블 링 바깥(정규 반지름 1)은 숫자 띠 안쪽 = 바깥 반지름 × PLAY_RATIO.
const BOARD_CENTER := Vector2(770, 480)
const BOARD_RADIUS: float = 330.0
const PLAY_RATIO: float = 0.83
## 다트가 꽂히는 자리(정규 좌표, 위 = −y)와 꼬리 방향(라디안). 트리플 20 두 발 → 마지막은 불스아이.
## 두 발의 꼬리가 겹치지 않고 숫자 띠(1·18)를 덜 가리게 위쪽 · 오른쪽으로 벌린다.
const DART_SPOTS: Array[Vector2] = [Vector2(-0.06, -0.605), Vector2(0.05, -0.6), Vector2(0.0, 0.0)]
const DART_ANGLES: Array[float] = [-1.05, -0.5, -0.78]
## 다트 크기(로고 다트 168px 기준 배율) · 날아드는 시간 · 날아오기 시작하는 거리(px).
const DART_SIZE: float = 1.0
const FLY_SECONDS: float = 0.12
const FLY_FROM: float = 320.0
## 로딩창이 뜬 뒤 첫 발까지 · 앞 발이 꽂힌 뒤 다음 발까지 최소 간격(보이는 시간, 초).
const FIRST_DART_DELAY: float = 0.2
const DART_GAP: float = 0.45
## 발마다 빠르기 — 앞 발이 꽂힌 뒤 기다리는 시간과 날아드는 시간에 곱한다.
## 2발은 20% 빨리 꽂힌다(2026-12-03 사용자 "두 번째 다트가 20% 더 빨리 박히게").
const DART_PACE: Array[float] = [1.0, 0.8, 1.0]
## 꽂힌 꼬리 떨림이 잦아들기를 기다리는 시간(초) — 이 뒤에 멈춰야 기운 채로 멈춘 다트가 안 보인다.
const SETTLE_SECONDS: float = 0.15
## 화면이 멈춰도 보이는 시계는 한 프레임에 이만큼만 간다.
## 1/30 → 1/20(2026-12-21): 읽는 동안 프레임이 40~50ms 일 때가 많아 다트 간격이 실제로는 1.5배로 늘어났다.
const MAX_FRAME_SECONDS: float = 1.0 / 20.0
## 마지막 발이 꽂힌 뒤 "준비 완료"를 보여 주는 시간 · 걷히는 시간(초).
## 0.5 → 0.9: 사용자 "세 번째가 박히고 바로 다음이 실행되는 것 같다 → 0.4초 뒤에"(2026-12-03) → "0.2초만 줄여" 0.7.
const READY_HOLD: float = 0.7
const FADE_SECONDS: float = 0.35
## 마지막 발(불스아이)에 과녁이 흔들리는 시간(초)과 폭(px).
const SHAKE_SECONDS: float = 0.45
const SHAKE_PX: float = 7.0
## 남은 다트 칸(과녁 아래)과 상태 글 자리.
const SLOTS_Y: float = 868.0
const SLOT_SIZE := Vector2(78, 26)
const SLOT_GAP: float = 96.0
const STATUS_Y: float = 940.0
## 오늘의 카드(그림 400×600 을 줄여 살짝 기울여 둔다).
const CARD_CENTER := Vector2(1420, 470)
const CARD_SIZE := Vector2(300, 450)
const CARD_TILT: float = -0.035
## 로고(ui/darty_logo.gd 760×300 을 줄여 왼쪽 위에) · 문구 띠. 로고 다트 꼬리가 위로 잘리지 않게 조금 내려 둔다.
const LOGO_AT := Vector2(30, 52)
const LOGO_SCALE: float = 0.5
const TAGLINE := "다트로 점수만 내면 이기는 게임입니다."
## 맨 아래 팁 띠 높이(기준 화면 px).
const TIP_BAR: float = 84.0
## 과녁 뒤 은은한 조명(펍 펜던트 불빛 느낌) — 과녁 반지름 대비 크기와 가운데 진하기.
const GLOW_SIZE: float = 1.8
const GLOW_ALPHA: float = 0.2

## 부르는 쪽이 add_child 전에 정한다.
var mode: String = "boot"
## true 면 로고 · 과녁 · 빈 다트 칸만 그린다 — 엔진 시작 그림(부트 스플래시)을 만들 때 쓴다.
var splash: bool = false
## 보여 줄 카드 종류(−1 = 무작위)와 팁(빈 글자 = 무작위).
var card_type: int = -1
var tip: String = ""

var _canvas: Control
var _logo: Control
var _card: Texture2D
var _card_text: String = ""
## 던진 다트 수와 던져야 할 다트 수(실제 일이 끝난 단계).
var _darts: int = 0
var _goal: int = 0
## 다트마다 날아오기 시작한 시각(_time 기준).
var _thrown_at: Array[float] = []
## 보이는 시계(초) — MAX_FRAME_SECONDS 참고.
var _time: float = 0.0
var _slot_on := StyleBoxFlat.new()
var _slot_off := StyleBoxFlat.new()
var _glow := GradientTexture2D.new()


func _ready() -> void:
	layer = LAYER
	_canvas = Control.new()
	_canvas.name = "Screen"
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 로딩 중에는 아래 화면(타이틀 버튼 등)을 누르지 못하게 막는다.
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_screen)
	_canvas.resized.connect(_place_logo)
	add_child(_canvas)
	for box in [_slot_on, _slot_off]:
		box.set_corner_radius_all(6)
	_slot_on.bg_color = Style.GOLD
	_slot_off.bg_color = Style.PANEL_HI
	# 동그라미를 겹쳐 깔면 층이 보인다 → 가운데서 바깥으로 옅어지는 둥근 그라데이션 한 장.
	var gradient := Gradient.new()
	gradient.set_color(0, Color(Style.GOLD, GLOW_ALPHA))
	gradient.set_color(1, Color(Style.GOLD, 0.0))
	_glow.gradient = gradient
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 256
	_glow.height = 256
	# 로고는 늘 다 뜬 모습: 방 입장에서는 뜨자마자 화면이 멈출 수 있고, 등장 연출은 타이틀 로고가 한다.
	_logo = Logo.new()
	_logo.tagline = TAGLINE
	_canvas.add_child(_logo)
	_logo.settle()
	_place_logo()
	if splash:
		return
	if card_type < 0:
		card_type = _random_card()
	if card_type >= 0:
		_card = load(Language.picture(str(CardCatalog.card(card_type).art))) as Texture2D
		_card_text = CardCatalog.short_text(card_type)
		if _card_text.is_empty():
			_card_text = str(CardCatalog.card(card_type).name)
	if tip.is_empty():
		tip = TIPS.pick_random()


## 실제 일이 darts 단계(1~3)까지 끝났다. 남은 발은 간격을 두고 한 발씩 날아온다(_process).
func reach(darts: int) -> void:
	_goal = maxi(_goal, clampi(darts, 0, STEPS))


## darts 번째 발까지 꽂혀 떨림이 잦아들었는지. 부르는 쪽은 이것이 참이 된 화면이 그려진 뒤에
## 화면을 멈추게 할 일(장면 만들기 등)을 한다 → 멈춘 화면에 날아오던 다트가 남지 않는다(app/main.gd _landed_on_screen).
func landed(darts: int) -> bool:
	return darts <= 0 or (_darts >= darts and _time >= _thrown_at[darts - 1] + _fly_seconds(darts - 1) + SETTLE_SECONDS)


## index 번째 발(0부터)이 날아드는 시간.
func _fly_seconds(index: int) -> float:
	return FLY_SECONDS * DART_PACE[index]


## 마지막 발까지 꽂고 "준비 완료"를 잠깐 보인 뒤 걷히고 스스로 사라진다.
func finish() -> void:
	reach(STEPS)
	while not landed(STEPS) or _time < _thrown_at[STEPS - 1] + _fly_seconds(STEPS - 1) + READY_HOLD:
		await get_tree().process_frame
	var tween := create_tween()
	tween.tween_property(_canvas, "modulate:a", 0.0, FADE_SECONDS)
	await tween.finished
	queue_free()


func _process(delta: float) -> void:
	_time += minf(delta, MAX_FRAME_SECONDS)
	if _darts < _goal:
		var next_at: float = FIRST_DART_DELAY if _thrown_at.is_empty() \
				else _thrown_at.back() + _fly_seconds(_darts - 1) + DART_GAP * DART_PACE[_darts]
		if _time >= next_at:
			_thrown_at.append(_time)
			_darts += 1
	_canvas.queue_redraw()


## 기준 화면 → 실제 화면: 배율과 왼쪽 위 자리.
func _fit() -> Array:
	var size: Vector2 = _canvas.size
	var scale_ratio: float = minf(size.x / DESIGN.x, size.y / DESIGN.y)
	return [scale_ratio, (size - DESIGN * scale_ratio) * 0.5]


func _place_logo() -> void:
	if _logo == null:
		return
	var fit := _fit()
	_logo.size = _logo.custom_minimum_size
	_logo.scale = Vector2.ONE * LOGO_SCALE * float(fit[0])
	_logo.position = Vector2(fit[1]) + LOGO_AT * float(fit[0])


func _draw_screen() -> void:
	var fit := _fit()
	var scale_ratio: float = fit[0]
	var origin: Vector2 = fit[1]
	_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.size), Style.BG)
	_draw_tip_bar(scale_ratio)
	_canvas.draw_set_transform(origin, 0.0, Vector2.ONE * scale_ratio)
	var center := BOARD_CENTER + _shake()
	var glow_half := Vector2.ONE * BOARD_RADIUS * GLOW_SIZE
	_canvas.draw_texture_rect(_glow, Rect2(BOARD_CENTER - glow_half, glow_half * 2.0), false)
	_draw_board(center)
	_draw_slots(scale_ratio, origin)
	if not splash:
		_draw_card()
		_draw_centered(WORDS[mode][_darts], Vector2(BOARD_CENTER.x, STATUS_Y), Style.font("heading"), 42, Style.CREAM)
	_draw_darts(center, scale_ratio, origin)
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 맨 아래 띠(화면 전체 폭)와 팁 한 줄.
func _draw_tip_bar(scale_ratio: float) -> void:
	var height: float = TIP_BAR * scale_ratio
	var top: float = _canvas.size.y - height
	_canvas.draw_rect(Rect2(0.0, top, _canvas.size.x, height), Style.PANEL)
	_canvas.draw_rect(Rect2(0.0, top, _canvas.size.x, 2.0 * scale_ratio), Color(Style.GOLD, 0.35))
	if splash or tip.is_empty():
		return
	# 타이틀 왼쪽 아래 팁과 같은 모양: 금색 "TIP ·" + 흐린 본문.
	var font_size: int = maxi(12, roundi(26.0 * scale_ratio))
	var font: Font = Style.font("body")
	var label := "TIP  ·  "
	var label_width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var words: String = tr(tip)
	var width: float = label_width + font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at := Vector2((_canvas.size.x - width) * 0.5, top + height * 0.5 + font_size * 0.36)
	_canvas.draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Style.GOLD)
	_canvas.draw_string(font, at + Vector2(label_width, 0.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Style.MUTED)


## 다트판: 숫자 띠 → 칸(싱글 검정/미색 · 더블·트리플 빨강/초록) → 불 → 철사 테.
## 20 이 맨 위, 시계 방향으로 BoardLayout 숫자 순서. 화면은 y 가 아래라 각도가 늘면 시계 방향이다.
func _draw_board(center: Vector2) -> void:
	var play: float = BOARD_RADIUS * PLAY_RATIO
	_canvas.draw_circle(center, BOARD_RADIUS + 10.0, Style.BRONZE)
	_canvas.draw_circle(center, BOARD_RADIUS, Style.INK)
	var bands: Array = [
		[BoardLayout.OUTER_BULL, BoardLayout.TRIPLE_INNER, false],
		[BoardLayout.TRIPLE_INNER, BoardLayout.TRIPLE_OUTER, true],
		[BoardLayout.TRIPLE_OUTER, BoardLayout.DOUBLE_INNER, false],
		[BoardLayout.DOUBLE_INNER, 1.0, true],
	]
	for sector in range(20):
		var from_angle: float = deg_to_rad(-90.0 - 9.0 + sector * 18.0)
		var to_angle: float = from_angle + deg_to_rad(18.0)
		for band in bands:
			var color: Color
			if band[2]:
				color = Style.BOARD_RED if sector % 2 == 0 else Style.BOARD_GREEN
			else:
				color = Style.CARD_INK if sector % 2 == 0 else Style.CREAM
			_canvas.draw_colored_polygon(_band(center, play * band[0], play * band[1], from_angle, to_angle), color)
		# 숫자: 숫자 띠 가운데.
		var middle: float = (from_angle + to_angle) * 0.5
		var at := center + Vector2.from_angle(middle) * (play + BOARD_RADIUS) * 0.5
		_draw_centered(str(BoardLayout.DEFAULT_NUMBERS[sector]), at + Vector2(0, 13), Style.font("logo"), 36, Style.CREAM)
	_canvas.draw_circle(center, play * BoardLayout.OUTER_BULL, Style.BOARD_GREEN)
	_canvas.draw_circle(center, play * BoardLayout.INNER_BULL, Style.BOARD_RED)
	var wire := Color(Style.MUTED, 0.55)
	for ratio in [BoardLayout.OUTER_BULL, BoardLayout.TRIPLE_INNER, BoardLayout.TRIPLE_OUTER, BoardLayout.DOUBLE_INNER, 1.0]:
		_canvas.draw_arc(center, play * ratio, 0.0, TAU, 96, wire, 1.5, true)


## 링 한 칸(부채꼴 띠)의 다각형.
func _band(center: Vector2, inner: float, outer: float, from_angle: float, to_angle: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var steps: int = 6
	for index in range(steps + 1):
		points.append(center + Vector2.from_angle(lerpf(from_angle, to_angle, float(index) / steps)) * outer)
	for index in range(steps, -1, -1):
		points.append(center + Vector2.from_angle(lerpf(from_angle, to_angle, float(index) / steps)) * inner)
	return points


## 꽂힌 다트들. 다트는 화면 좌표로 그린다(Logo.draw_dart 가 그리기 변환을 바꾸므로 끝나면 기준 화면 변환을 다시 건다).
func _draw_darts(center: Vector2, scale_ratio: float, origin: Vector2) -> void:
	var play: float = BOARD_RADIUS * PLAY_RATIO
	for index in range(_darts):
		var age: float = _time - _thrown_at[index]
		var fly: float = _fly_seconds(index)
		var tip_at := center + DART_SPOTS[index] * play
		var flight: float = clampf(age / fly, 0.0, 1.0)
		var angle: float = DART_ANGLES[index]
		# 꽂힌 순간 꼬리가 잠깐 떨린다.
		if age > fly:
			angle += sin((age - fly) * 40.0) * exp(-(age - fly) * 6.0) * 0.1
		var at := tip_at + Vector2.from_angle(angle) * FLY_FROM * (1.0 - flight)
		Logo.draw_dart(_canvas, origin + at * scale_ratio, angle, DART_SIZE * scale_ratio)
	_canvas.draw_set_transform(origin, 0.0, Vector2.ONE * scale_ratio)


## 마지막 발이 꽂힌 직후 과녁이 옆으로 흔들리는 양.
func _shake() -> Vector2:
	if _darts < STEPS:
		return Vector2.ZERO
	var since: float = _time - _thrown_at[STEPS - 1] - _fly_seconds(STEPS - 1)
	if since < 0.0 or since > SHAKE_SECONDS:
		return Vector2.ZERO
	return Vector2(sin(since * 55.0) * SHAKE_PX * (1.0 - since / SHAKE_SECONDS), 0.0)


## 남은 다트 칸(다트 머신 아래 창과 같은 생각): 꽂힌 발만큼 금색으로 켜진다.
## 칸 안 다트 모양은 촉(왼쪽) → 배럴 → 샤프트 → 깃(오른쪽) — 로고 다트와 같은 윤곽을 한 색으로.
func _draw_slots(scale_ratio: float, origin: Vector2) -> void:
	for index in range(STEPS):
		var middle := Vector2(BOARD_CENTER.x + (index - 1) * SLOT_GAP, SLOTS_Y)
		var lit: bool = index < _darts
		_canvas.draw_set_transform(origin, 0.0, Vector2.ONE * scale_ratio)
		_canvas.draw_style_box(_slot_on if lit else _slot_off, Rect2(middle - SLOT_SIZE * 0.5, SLOT_SIZE))
		var ink: Color = Style.INK if lit else Color(Style.MUTED, 0.45)
		_canvas.draw_set_transform(origin + (middle - Vector2(30, 0)) * scale_ratio, 0.0, Vector2.ONE * scale_ratio * 0.36)
		_canvas.draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(28, -5), Vector2(28, 5)]), ink)
		_canvas.draw_rect(Rect2(26, -9, 48, 18), ink)
		_canvas.draw_rect(Rect2(72, -4, 46, 8), ink)
		_canvas.draw_colored_polygon(PackedVector2Array([Vector2(110, 0), Vector2(150, -30), Vector2(168, -30), Vector2(150, 0), Vector2(168, 30), Vector2(150, 30)]), ink)
	_canvas.draw_set_transform(origin, 0.0, Vector2.ONE * scale_ratio)


## 오늘의 카드: 제목 · 살짝 기운 카드 그림(그림자) · 한 줄 효과.
func _draw_card() -> void:
	if _card == null:
		return
	var top: float = CARD_CENTER.y - CARD_SIZE.y * 0.5
	_draw_centered("오늘의 카드", Vector2(CARD_CENTER.x, top - 28.0), Style.font("heading"), 30, Style.GOLD)
	var fit := _fit()
	var scale_ratio: float = fit[0]
	var origin: Vector2 = fit[1]
	var rect := Rect2(-CARD_SIZE * 0.5, CARD_SIZE)
	_canvas.draw_set_transform(origin + (CARD_CENTER + Vector2(6, 12)) * scale_ratio, CARD_TILT, Vector2.ONE * scale_ratio)
	_canvas.draw_rect(rect, Color(Style.INK, 0.5))
	_canvas.draw_set_transform(origin + CARD_CENTER * scale_ratio, CARD_TILT, Vector2.ONE * scale_ratio)
	_canvas.draw_texture_rect(_card, rect, false)
	_canvas.draw_set_transform(origin, 0.0, Vector2.ONE * scale_ratio)
	_draw_centered(_card_text, Vector2(CARD_CENTER.x, top + CARD_SIZE.y + 62.0), Style.font("heading"), 32, Style.CREAM)


## 기준 화면 좌표 at 에 가운데 맞춘 글(at.y = 글 바닥선).
func _draw_centered(text: String, at: Vector2, font: Font, font_size: int, color: Color) -> void:
	text = tr(text)
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_canvas.draw_string(font, Vector2(at.x - width * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## 지금 지급되는 카드 중 그림이 있는 것 하나.
static func _random_card() -> int:
	var choices: Array[int] = []
	for type in range(CardCatalog.count()):
		if CardCatalog.is_available(type) and ResourceLoader.exists(str(CardCatalog.card(type).get("art", ""))):
			choices.append(type)
	return choices.pick_random() if not choices.is_empty() else -1
