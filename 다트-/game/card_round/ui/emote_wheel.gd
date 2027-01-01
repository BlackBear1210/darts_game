extends CanvasLayer
## 감정표현 피자판(T). 화면 가운데에 원판(이모티콘 8칸 · 몸짓 9칸 · 춤 8칸)이 뜨고, 마우스가 가는 방향의 칸이 밝아진다.
##   T 를 누른 채 방향 선택 후 떼기/왼클릭 = 실행 · 짧게 톡 누르기 = 메뉴 유지 · Esc = 취소.
## 열려 있는 동안만 마우스 포인터가 보인다(2026-10-28 사용자 기획: 포인터는 T·Esc 때만). 마우스 모드는 local_input.gd 가 바꾼다.
## 내가 보낸 감정은 화면 아래쪽에 잠깐 크게 보여 준다(내 머리 위 말풍선은 내 화면에서 안 보이므로).

## 칸을 골랐다: 0~7 이모티콘, 8~ 모션(8 + motion_emotes.gd 번호).
signal chosen(index: int)
## 피자판이 닫혔다(골랐든 안 골랐든) → 마우스를 다시 잡는다.
signal closed

const EmoteArt = preload("res://game/card_round/fx/emote_art.gd")
const CardFaces = preload("res://game/card_round/cards/card_faces.gd")
const MotionEmotes = preload("res://art/characters/motion_emotes.gd")
const Preferences = preload("res://ui/player_preferences.gd")

enum Page { EMOJI, GESTURE, DANCE }
const PAGE_NAMES: Array[String] = ["이모티콘", "몸짓", "춤"]

## 원판 크기(px, 1920×1080 기준), 가운데 빈 곳(이 안이면 아무것도 안 고른 것), 고른 칸이 튀어나오는 정도.
const OUTER: float = 300.0
const INNER: float = 88.0
const LIFT: float = 20.0
## 선택 없이 이 시간 안에 T 를 떼면 메뉴를 유지해 클릭으로 고를 수 있다(초).
const TAP_SECONDS: float = 0.25
## 내 감정을 화면 아래에 보여 주는 시간(초).
const MINE_SECONDS: float = 1.8
## 내 감정 그림의 세로 자리(화면 높이 비율)와 크기(px).
## 2026-11-08 사용자 지적 "감정표현 이모지가 아래 UI 를 가린다": 예전 자리(바닥에서 210px)는 F5 라운지의
## 준비 칩 줄(바닥 ~140px)·키 안내와 겹쳤다 → 조준점(0.5)과 아래 UI 사이 빈 띠(0.64)로 올리고 조금 줄였다.
## 경기 중에도 이 띠는 비어 있다(손 카드 부채 = 왼쪽 아래, 안내 띠 = 바닥 ~130px).
const MINE_HEIGHT_RATIO: float = 0.64
const MINE_SIZE: float = 44.0
## [2026-12-23 여닫는 움직임] 원판이 한 프레임에 켜지고 꺼져 눌렀다는 느낌이 없었다.
##   열기 = 칸이 가운데에서 시계 방향으로 펼쳐지며 조금 지나쳤다 돌아온다 · 고르기 = 고른 칸만 튀어나가고 나머지는 접힌다 · 휠 = 넘긴 쪽으로 돌며 바뀐다.
##   그림만 움직인다. 고를 수 있는 때와 칸 자리(slice_at)는 처음부터 끝까지 그대로라 빠르게 눌러도 놓치지 않는다.
##   움직임 줄이기를 켜면 예전처럼 바로 켜지고 꺼진다.
const OPEN_SECONDS: float = 0.20
const CLOSE_SECONDS: float = 0.14
const FLIP_SECONDS: float = 0.18
## 칸이 하나씩 늦게 펼쳐지는 정도(0 = 한꺼번에).
const STAGGER: float = 0.45
## 고른 칸이 튀어나오는 용수철 [당기는 힘, 멈추는 힘].
const LIFT_SPRING := Vector2(620.0, 27.0)

## 열려 있는가.
var is_open: bool = false
## 지금 밝게 고른 칸(-1 = 없음).
var highlighted: int = -1
var page: Page = Page.EMOJI

var _pad: Control
## 내 감정 · 안내 글(원판이 흐려져도 그대로 보여야 해서 따로 그린다).
var _notes: Control
var _opened_at: float = 0.0
var _time: float = 0.0
var _mine: int = -1
var _mine_at: float = -INF
var _notice: String = ""
var _notice_at: float = -INF
## 화면 캡처 검사 전용: 마우스 대신 이 칸을 밝힌다(-1 = 마우스 방향).
var _fixed: int = -1
## 펼쳐진 정도 0~1 · 휠로 넘기는 중 1~0 과 넘긴 쪽(±1) · 닫히는 동안 튀어나가는 칸(-1 = 취소).
var _shown: float = 0.0
var _flip: float = 0.0
var _flip_way: float = 1.0
var _picked: int = -1
## 칸마다 튀어나온 정도와 빠르기.
var _lift := PackedFloat32Array()
var _lift_speed := PackedFloat32Array()


func _ready() -> void:
	layer = 11
	_pad = _canvas(_draw_pad)
	_notes = _canvas(_draw_notes)
	_lift.resize(9)
	_lift_speed.resize(9)


func _canvas(painter: Callable) -> Control:
	var canvas := Control.new()
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(painter)
	add_child(canvas)
	return canvas


func _process(delta: float) -> void:
	_time += delta
	if is_open and _fixed >= 0:
		highlighted = _fixed
	if is_open or _shown > 0.0:
		_animate(delta)
		_pad.queue_redraw()
	if _time - _mine_at < MINE_SECONDS + 0.1 or _time - _notice_at < MINE_SECONDS + 0.1:
		_notes.queue_redraw()


func _animate(delta: float) -> void:
	var calm: bool = Preferences.reduced_motion
	_shown = move_toward(_shown, 1.0 if is_open else 0.0, 1.0 if calm else delta / (OPEN_SECONDS if is_open else CLOSE_SECONDS))
	_flip = 0.0 if calm else move_toward(_flip, 0.0, delta / FLIP_SECONDS)
	_pad.modulate.a = (1.0 if is_open else smoothstep(0.0, 0.8, _shown)) * (1.0 - 0.55 * _flip)
	var step: float = minf(delta, 1.0 / 30.0)
	for i in range(_lift.size()):
		var goal: float = float(i == (highlighted if is_open else _picked))
		if calm:
			_lift[i] = goal
			continue
		_lift_speed[i] += ((goal - _lift[i]) * LIFT_SPRING.x - _lift_speed[i] * LIFT_SPRING.y) * step
		_lift[i] += _lift_speed[i] * step


func _input(event: InputEvent) -> void:
	if is_open and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_flip_way = 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1.0
		_flip = 1.0
		page = posmod(page + int(_flip_way), PAGE_NAMES.size()) as Page
		highlighted = -1
		_fixed = -1
		_pad.queue_redraw()
		get_viewport().set_input_as_handled()
		return
	# 앱의 전역 Esc 설정 창보다 열린 메뉴 취소를 먼저 처리한다.
	if is_open and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
		return
	# 움직임과 키 떼기가 같은 프레임에 와도 마지막 마우스 이벤트를 즉시 반영한다.
	# 열릴 때의 포인터 중앙 이동이 OS에 반영되기 전에는 선택 없음(-1)을 유지한다.
	if is_open and _fixed < 0 and event is InputEventMouseMotion:
		highlighted = slice_at((event as InputEventMouseMotion).position - _center(), _slices())


## 연다(마우스는 부르는 쪽이 보이게 하고 가운데로 옮긴다).
func open() -> void:
	is_open = true
	highlighted = -1
	_fixed = -1
	page = Page.EMOJI
	_opened_at = _time
	_shown = 0.0
	_flip = 0.0
	_picked = -1
	_lift.fill(0.0)
	_lift_speed.fill(0.0)
	_pad.queue_redraw()


## 짧게 톡 누르고 선택하지 않았으면 열린 채로 둔다. 나머지는 선택 후 닫거나 취소한다.
func release_key() -> void:
	if not is_open:
		return
	if _time - _opened_at < TAP_SECONDS and highlighted < 0:
		return
	pick()


## 지금 밝은 칸을 보내고 닫는다(왼클릭 · T 떼기).
func pick() -> void:
	if not is_open:
		return
	var index: int = _fixed if _fixed >= 0 else highlighted
	close()
	_picked = index
	if index >= 0:
		chosen.emit(index if page == Page.EMOJI else EmoteArt.COUNT + _motions()[index])


## 아무것도 보내지 않고 닫는다.
func close() -> void:
	if not is_open:
		return
	is_open = false
	highlighted = -1
	_pad.queue_redraw()
	closed.emit()


## 화면 캡처 검사 전용(round_capture.gd): 마우스 없이 index 칸을 밝힌 채로 연다.
func preview(index: int) -> void:
	open()
	_fixed = index
	_shown = 1.0
	_lift[index] = 1.0


## 내가 보낸 감정을 화면 아래에 잠깐 크게 보여 준다.
func show_mine(index: int) -> void:
	_mine = index
	_mine_at = _time
	_notes.queue_redraw()


func show_notice(text: String) -> void:
	_notice = text
	_notice_at = _time


## 가운데에서 offset 만큼 떨어진 곳이 몇 번 칸인가(가운데 빈 곳이면 -1). 0번 = 맨 위, 시계 방향. slices = 원판 칸 수.
static func slice_at(offset: Vector2, slices: int) -> int:
	if offset.length() < INNER * 0.6:
		return -1
	var angle: float = offset.angle() + PI * 0.5
	return posmod(roundi(angle / (TAU / slices)), slices)


func _slices() -> int:
	return EmoteArt.COUNT if page == Page.EMOJI else _motions().size()


## 지금 쪽에 놓인 모션 번호(motion_emotes.gd).
func _motions() -> PackedInt32Array:
	return MotionEmotes.GESTURE_PAGE if page == Page.GESTURE else MotionEmotes.DANCE_PAGE


## 지금 쪽 i 번 칸의 이름.
func _slice_name(i: int) -> String:
	return EmoteArt.emote_name(i) if page == Page.EMOJI else MotionEmotes.label(_motions()[i])


func _center() -> Vector2:
	return _pad.size * 0.5


func _draw_pad() -> void:
	if is_open or _shown > 0.0:
		_draw_wheel(_center())


## 내 감정을 막 보냈으면 화면 아래 큰 그림. 톡 튀어나왔다가 끝에는 쏙 줄어든다.
func _draw_notes() -> void:
	var age: float = _time - _mine_at
	if _mine >= 0 and age < MINE_SECONDS:
		var pop: float = clampf(age / 0.18, 0.0, 1.0)
		var size: float = MINE_SIZE * (lerpf(0.3, 1.15, pop) if pop < 1.0 else lerpf(1.15, 1.0, clampf((age - 0.18) / 0.1, 0.0, 1.0)))
		var at := Vector2(_pad.size.x * 0.5, _pad.size.y * MINE_HEIGHT_RATIO - sin(age * 5.0) * 4.0)
		size *= _back(clampf((MINE_SECONDS - age) / 0.20, 0.0, 1.0))
		if size > 1.0:
			_notes.draw_circle(at, size * 1.35, Color(1.0, 0.97, 0.92, 0.92))
			EmoteArt.draw(_notes, _mine, at, size)
	if not is_open and _time - _notice_at < MINE_SECONDS:
		_text(_notes, _notice, Vector2(_pad.size.x * 0.5, _pad.size.y * 0.25), 24, PubTheme.PAPER)


## 0 에서 1 로 가며 끝에서 조금 지나쳤다 돌아온다.
static func _back(x: float) -> float:
	var left: float = x - 1.0
	return 1.0 + 2.2 * left * left * left + 1.2 * left * left


func _text(canvas: Control, text: String, at: Vector2, size: int, color: Color) -> void:
	text = tr(text)
	var font: Font = CardFaces.bold_font()
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var origin := at - Vector2(width * 0.5, 0)
	canvas.draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, PubTheme.INK)
	canvas.draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## 원판: 칸마다 어두운 바탕 + 그림 + 이름. 고른 칸은 금빛으로 밝고 바깥으로 조금 튀어나온다.
func _draw_wheel(center: Vector2) -> void:
	var count: int = _slices()
	var step: float = TAU / count
	var font: Font = CardFaces.bold_font()
	# 밝은 벽 앞에서도 글자가 읽히게 원판 둘레를 옅게 가라앉힌다.
	for ring in range(12):
		_pad.draw_circle(center, (OUTER + 9.0 * (12 - ring)) * _shown, Color(0.03, 0.05, 0.05, 0.026))
	# 고른 칸을 맨 위에 그린다(옆 칸 테두리가 튀어나온 칸을 덮지 않게).
	var front: int = highlighted if is_open else _picked
	for turn in range(count):
		var i: int = posmod(front + 1 + turn, count)
		var lift: float = _lift[i]
		var lit: bool = lift > 0.5
		var unfold: float = _back(clampf(_shown * (1.0 + STAGGER) - STAGGER * i / count, 0.0, 1.0)) if is_open else (1.0 if i == _picked else lerpf(0.86, 1.0, _shown))
		if unfold <= 0.02:
			continue
		var middle: float = -PI * 0.5 + i * step + _flip_way * 0.45 * _flip * _flip
		var outer: float = INNER + (OUTER - INNER) * unfold + LIFT * lift * (1.0 if is_open else 2.2 - 1.2 * _shown)
		var points := PackedVector2Array()
		for k in range(13):
			var angle: float = middle - step * 0.5 + step * k / 12.0
			points.append(center + Vector2(cos(angle), sin(angle)) * outer)
		for k in range(12, -1, -1):
			var angle: float = middle - step * 0.5 + step * k / 12.0
			points.append(center + Vector2(cos(angle), sin(angle)) * INNER)
		_pad.draw_colored_polygon(points, Color(PubTheme.INK, 0.86).lerp(Color("f2cf7a", 0.96), clampf(lift, 0.0, 1.0)))
		points.append(points[0])
		_pad.draw_polyline(points, Color(PubTheme.GOLD, 0.9 if lit else 0.45), 3.0 if lit else 1.5, true)
		var icon_at: Vector2 = center + Vector2(cos(middle), sin(middle)) * (INNER + outer) * 0.5 + Vector2(0, -12)
		if page == Page.EMOJI:
			EmoteArt.draw(_pad, i, icon_at, (36.0 + 10.0 * lift) * unfold)
		else:
			_draw_motion(_motions()[i], icon_at, (32.0 + 8.0 * lift) * unfold, PubTheme.INK if lit else PubTheme.PAPER)
		if unfold < 0.7:
			continue
		var label: String = tr(_slice_name(i))
		var font_size: int = 26 if lit else 22
		var width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		_pad.draw_string(font, icon_at + Vector2(-width * 0.5, 72), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
			PubTheme.INK if lit else PubTheme.PAPER)
	if not is_open:
		return
	_pad.draw_circle(center, (INNER - 6.0) * _back(minf(_shown * 1.6, 1.0)), Color(PubTheme.INK, 0.9))
	var hint: String = PAGE_NAMES[page]
	if highlighted >= 0:
		hint = _slice_name(highlighted)
	hint = tr(hint)
	var hint_size: int = 22
	var hint_width: float = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_size).x
	_pad.draw_string(font, center + Vector2(-hint_width * 0.5, 9), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_size, PubTheme.GOLD)
	# 쪽 이름 셋을 나란히 두고 지금 쪽만 금색으로 크게(다음 쪽에 무엇이 있는지 바로 보인다).
	for i in range(PAGE_NAMES.size()):
		var here: bool = i == page
		_text(_pad, PAGE_NAMES[i], center + Vector2((i - 1) * 130.0, -OUTER - 44), 30 if here else 22, PubTheme.GOLD if here else Color(PubTheme.PAPER, 0.75))
	_text(_pad, "휠  다음 쪽        T 떼기 / 클릭  고르기        Esc  닫기", center + Vector2(0, OUTER + 58), 20, PubTheme.PAPER)


## 몸짓마다의 막대 사람: [오른손 끝, 왼손 끝, 고개(x), 몸 기울기(x), 표시]. 자리는 어깨 (0, −0.3) 기준 그림 크기의 배수.
const FIGURES := {
	"Tripo_dance_02": [Vector2(0.75, -0.95), Vector2(-0.55, 0.25), 0.05, 0.10, "note"], "Tripo_dance_03": [Vector2(0.55, 0.25), Vector2(-0.75, -0.95), -0.05, -0.10, "note"],
	"Tripo_dance_05": [Vector2(0.80, -0.55), Vector2(-0.80, -0.55), 0.0, 0.0, "note"], "Tripo_cheer": [Vector2(0.50, -1.25), Vector2(-0.50, -1.25), 0.0, 0.0, "spark"],
	"Tripo_afraid": [Vector2(0.20, -0.45), Vector2(-0.20, -0.45), 0.0, 0.0, "shiver"], "wave": [Vector2(0.62, -1.10), Vector2(-0.42, 0.30), -0.08, 0.0, "wave"],
	"clap": [Vector2(0.10, -0.12), Vector2(-0.10, -0.12), 0.0, 0.0, "spark"], "laugh": [Vector2(0.12, 0.12), Vector2(-0.12, 0.12), 0.18, 0.12, "ha"],
	"kiss": [Vector2(0.75, -0.42), Vector2(-0.42, 0.30), -0.05, 0.0, "heart"], "shrug": [Vector2(0.72, -0.20), Vector2(-0.72, -0.20), 0.14, 0.0, "ask"],
	"tease": [Vector2(0.34, -0.80), Vector2(-0.34, -0.80), 0.10, 0.06, ""], "angry": [Vector2(0.52, 0.12), Vector2(-0.52, 0.12), 0.0, 0.0, "anger"],
	"cry": [Vector2(0.14, -0.72), Vector2(-0.14, -0.72), 0.0, 0.0, "tears"], "flex": [Vector2(0.52, -0.95), Vector2(-0.52, -0.95), 0.0, 0.0, "flex"],
	"bow": [Vector2(0.30, 0.10), Vector2(-0.45, 0.22), 0.52, 0.30, ""], "point": [Vector2(1.00, -0.36), Vector2(-0.35, 0.30), 0.0, 0.0, ""],
}


## 작은 몸짓 그림: 막대 사람 + 몸짓마다의 표시. 메뉴에서 구별하기 위한 표식이다.
func _draw_motion(index: int, at: Vector2, size: float, color: Color) -> void:
	if index == MotionEmotes.STOP:
		_pad.draw_rect(Rect2(at - Vector2.ONE * size * 0.55, Vector2.ONE * size * 1.1), color)
		return
	var key: String = "point" if index == MotionEmotes.POINT else (MotionEmotes.CLIPS[index] if index < MotionEmotes.FIRST_POSE else MotionEmotes.POSES[index - MotionEmotes.FIRST_POSE])
	var figure: Array = FIGURES[key]
	var lean: float = figure[3]
	var neck: Vector2 = at + Vector2(lean, -0.42) * size
	var waist: Vector2 = at + Vector2(0.0, 0.32) * size
	var head: Vector2 = at + Vector2(lean + float(figure[2]) * 0.6, -0.78 + absf(float(figure[2])) * 0.45) * size
	_pad.draw_circle(head, size * 0.23, color)
	_pad.draw_line(neck, waist, color, 5.0, true)
	for side in range(2):
		var hand: Vector2 = at + ((figure[side] as Vector2) + Vector2(lean, 0.0)) * size
		var shoulder: Vector2 = neck + Vector2(0.0, 0.08 * size)
		# 팔꿈치는 바깥 아래로 꺾인다.
		var out: float = 1.0 if side == 0 else -1.0
		var bend: float = clampf(1.1 - shoulder.distance_to(hand) / size, 0.0, 0.8)
		var elbow: Vector2 = shoulder.lerp(hand, 0.5) + Vector2(0.55 * out, 0.30) * bend * size
		_pad.draw_polyline(PackedVector2Array([shoulder, elbow, hand]), color, 5.0, true)
	_pad.draw_polyline(PackedVector2Array([at + Vector2(-0.38, 0.95) * size, waist, at + Vector2(0.38, 0.95) * size]), color, 5.0, true)
	_draw_mark(figure[4], at, size, color)


func _draw_mark(mark: String, at: Vector2, size: float, color: Color) -> void:
	match mark:
		"note":
			for x: float in [-0.95, 0.95]:
				_pad.draw_circle(at + Vector2(x, 0.10) * size, size * 0.09, color)
				_pad.draw_line(at + Vector2(x + 0.08, 0.10) * size, at + Vector2(x + 0.08, -0.25) * size, color, 2.5, true)
		"spark":
			for angle: float in [-2.2, -1.57, -0.94]:
				var way := Vector2.from_angle(angle)
				_pad.draw_line(at + (Vector2(0.0, -0.12) + way * 1.15) * size, at + (Vector2(0.0, -0.12) + way * 1.38) * size, color, 3.0, true)
		"shiver", "wave":
			var center := Vector2(0.62, -1.10) if mark == "wave" else Vector2(0.0, -0.2)
			for side: float in ([1.0] if mark == "wave" else [-1.0, 1.0]):
				for ring in range(2):
					var middle: float = -0.35 if mark == "wave" else (0.0 if side > 0.0 else PI)
					_pad.draw_arc(at + center * size, (0.26 + 0.17 * ring + (0.35 if mark == "shiver" else 0.0)) * size, middle - 0.45, middle + 0.45, 8, color, 2.5, true)
		"ha", "ask":
			_pad.draw_string(CardFaces.bold_font(), at + Vector2(0.62, -0.62) * size, "ㅋㅋ" if mark == "ha" else "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(size * 0.62), color)
		"heart":
			var heart: Vector2 = at + Vector2(1.02, -0.78) * size
			_pad.draw_circle(heart + Vector2(-0.09, 0.0) * size, size * 0.115, color)
			_pad.draw_circle(heart + Vector2(0.09, 0.0) * size, size * 0.115, color)
			_pad.draw_colored_polygon(PackedVector2Array([heart + Vector2(-0.20, 0.04) * size, heart + Vector2(0.20, 0.04) * size, heart + Vector2(0.0, 0.29) * size]), color)
		"anger":
			for x: float in [-0.42, 0.0, 0.42]:
				_pad.draw_line(at + Vector2(x, -1.12) * size, at + Vector2(x * 1.35, -1.38) * size, color, 3.0, true)
		"tears":
			for x: float in [-0.40, 0.40]:
				_pad.draw_line(at + Vector2(x, -0.52) * size, at + Vector2(x * 1.15, -0.22) * size, color, 3.5, true)
		"flex":
			for x: float in [-0.80, 0.80]:
				_pad.draw_arc(at + Vector2(x * 0.62, -0.42) * size, 0.18 * size, PI, TAU, 8, color, 3.0, true)
