extends Control
## 버튼·카드에 붙는 작은 아이콘. art/ui/icons/<name>.png(디자인 요청서로 받을 그림)가 있으면 그 그림을,
## 없으면 같은 뜻의 단순한 도형을 코드로 그린다(임시안). 클릭은 통과시킨다(부모 버튼이 받는다).
##
## 이름: single(혼자·과녁) multi(여럿) settings(톱니) exit(문) login(사람) back(화살표)
##       casual(책) party(폭죽) classic(과녁) pub(맥주잔) arcade(조이스틱) copy(겹친 종이) lock(자물쇠)
## 킬로그(경기 로그) 아이콘: dart(다트) card(카드) bottle(병) broken(깨짐) cue(큐대) plush(인형) capsule(캡슐)
##       hoop(농구공) dizzy(어질) drink(한 모금) claw(집게) trophy(트로피)

const Style = preload("res://ui/lounge_style.gd")

var icon_name: String = "single"
var tint: Color = Style.INK
var _texture: Texture2D
## 음성 채팅 스피커 그림(머리 위 3D 표시와 Tab 목록이 같이 쓴다). 처음 부를 때 한 번 만든다.
static var _speaker: Texture2D
## 크림색 동그라미 + 검은 스피커 + 청록 소리 물결 두 줄. 64px 그림을 2배로 굽는다(가까이서 봐도 매끈하게).
const SPEAKER_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
<circle cx="32" cy="32" r="29" fill="#fff3dc" stroke="#120c12" stroke-width="4"/>
<path d="M13 26 H21 L32 17 V47 L21 38 H13 Z" fill="#120c12"/>
<path d="M38 25 Q43 32 38 39" fill="none" stroke="#1f9d88" stroke-width="5" stroke-linecap="round"/>
<path d="M44 19 Q53 32 44 45" fill="none" stroke="#1f9d88" stroke-width="5" stroke-linecap="round"/>
</svg>"""


static func make(icon_id: String, side: float = 44.0, color: Color = Style.INK) -> Control:
	var icon: Control = (load("res://ui/ui_icon.gd") as GDScript).new()
	icon.icon_name = icon_id
	icon.tint = color
	icon.custom_minimum_size = Vector2(side, side)
	return icon


## 머리 위 마이크 표시(2026-11-15 "플레이어 머리 위에 작게 닉네임과 마이크 표시").
## 0 = 조용(회색 마이크) · 1 = 말하는 중(청록 마이크) · 2 = 내가 음소거한 사람(빨간 사선).
static var _mics: Array[Texture2D] = []
const MIC_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
<circle cx="32" cy="32" r="29" fill="{back}" stroke="#120c12" stroke-width="4"/>
<rect x="24" y="12" width="16" height="26" rx="8" fill="{ink}"/>
<path d="M18 30 Q18 45 32 45 Q46 45 46 30" fill="none" stroke="{ink}" stroke-width="4.5" stroke-linecap="round"/>
<path d="M32 45 V52 M24 52 H40" fill="none" stroke="{ink}" stroke-width="4.5" stroke-linecap="round"/>
{slash}
</svg>"""


static func mic_texture(state: int) -> Texture2D:
	if _mics.is_empty():
		var looks: Array = [["#e9e1d2", "#5d5560", ""], ["#fff3dc", "#1f9d88", ""],
			["#fff3dc", "#5d5560", "<path d=\"M14 14 L50 50\" stroke=\"#fff3dc\" stroke-width=\"10\" stroke-linecap=\"round\"/><path d=\"M14 14 L50 50\" stroke=\"#e0473f\" stroke-width=\"5.5\" stroke-linecap=\"round\"/>"]]
		for look: Array in looks:
			var image := Image.new()
			image.load_svg_from_string(MIC_SVG.format({"back": look[0], "ink": look[1], "slash": look[2]}), 2.0)
			_mics.append(ImageTexture.create_from_image(image))
	return _mics[clampi(state, 0, _mics.size() - 1)]


## 말하는 중 스피커 그림(128px). 음성 채팅 2026-11-01.
static func speaker_texture() -> Texture2D:
	if _speaker == null:
		var image := Image.new()
		image.load_svg_from_string(SPEAKER_SVG, 2.0)
		_speaker = ImageTexture.create_from_image(image)
	return _speaker


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := "res://art/ui/icons/%s.png" % icon_name
	if ResourceLoader.exists(path):
		_texture = load(path) as Texture2D


func _draw() -> void:
	if _texture != null:
		draw_texture_rect(_texture, Rect2(Vector2.ZERO, size), false)
		return
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var w := maxf(2.5, s * 0.08)
	var ink := tint
	match icon_name:
		"single", "classic":
			for ring in range(3):
				draw_arc(c, s * (0.44 - ring * 0.14), 0, TAU, 32, ink, w, true)
			draw_circle(c, s * 0.07, Style.PINK if icon_name == "single" else ink)
		"multi":
			for index in range(3):
				var x := c.x + (index - 1) * s * 0.28
				var y := c.y + (0.0 if index == 1 else s * 0.06)
				draw_circle(Vector2(x, y - s * 0.16), s * 0.12, ink)
				draw_arc(Vector2(x, y + s * 0.26), s * 0.18, PI, TAU, 16, ink, w * 1.6, true)
		"settings":
			for tooth in range(8):
				var angle := TAU * tooth / 8.0
				draw_line(c + Vector2.from_angle(angle) * s * 0.22, c + Vector2.from_angle(angle) * s * 0.44, ink, w * 2.0)
			draw_circle(c, s * 0.3, ink)
			draw_circle(c, s * 0.13, Style.CREAM if ink == Style.INK else Style.PANEL)
		"exit":
			draw_rect(Rect2(c.x - s * 0.36, c.y - s * 0.42, s * 0.42, s * 0.84), ink, false, w)
			draw_line(c + Vector2(-s * 0.05, 0), c + Vector2(s * 0.42, 0), ink, w)
			draw_line(c + Vector2(s * 0.42, 0), c + Vector2(s * 0.26, -s * 0.15), ink, w)
			draw_line(c + Vector2(s * 0.42, 0), c + Vector2(s * 0.26, s * 0.15), ink, w)
		"login":
			draw_circle(c + Vector2(0, -s * 0.14), s * 0.17, ink)
			draw_arc(c + Vector2(0, s * 0.36), s * 0.3, PI, TAU, 16, ink, w * 2.2, true)
		"back":
			draw_line(c + Vector2(s * 0.36, 0), c + Vector2(-s * 0.32, 0), ink, w * 1.4)
			draw_line(c + Vector2(-s * 0.36, 0), c + Vector2(-s * 0.08, -s * 0.26), ink, w * 1.4)
			draw_line(c + Vector2(-s * 0.36, 0), c + Vector2(-s * 0.08, s * 0.26), ink, w * 1.4)
		"casual":
			draw_rect(Rect2(c.x - s * 0.4, c.y - s * 0.3, s * 0.38, s * 0.6), ink, false, w)
			draw_rect(Rect2(c.x + s * 0.02, c.y - s * 0.3, s * 0.38, s * 0.6), ink, false, w)
			draw_string(Style.font("logo"), Vector2(c.x - s * 0.34, c.y + s * 0.14), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, int(s * 0.42), ink)
			draw_string(Style.font("logo"), Vector2(c.x + s * 0.09, c.y + s * 0.14), "×", HORIZONTAL_ALIGNMENT_LEFT, -1, int(s * 0.42), ink)
		"party":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.4, s * 0.42), c + Vector2(-s * 0.1, -s * 0.18), c + Vector2(s * 0.2, s * 0.12)]), ink)
			for spark in [Vector2(0.1, -0.4), Vector2(0.38, -0.2), Vector2(0.3, -0.42), Vector2(0.42, 0.06)]:
				draw_circle(c + spark * s, s * 0.06, [Style.PINK, Style.MINT, Style.GOLD, ink][int(spark.x * 10) % 4])
		"pub":
			draw_rect(Rect2(c.x - s * 0.32, c.y - s * 0.3, s * 0.46, s * 0.68), ink, false, w)
			draw_arc(c + Vector2(s * 0.16, s * 0.04), s * 0.16, -PI * 0.5, PI * 0.5, 12, ink, w, true)
			draw_rect(Rect2(c.x - s * 0.32, c.y - s * 0.38, s * 0.46, s * 0.14), ink)
		"arcade":
			draw_rect(Rect2(c.x - s * 0.42, c.y + s * 0.12, s * 0.84, s * 0.28), ink)
			draw_line(c + Vector2(-s * 0.12, s * 0.14), c + Vector2(-s * 0.12, -s * 0.22), ink, w)
			draw_circle(c + Vector2(-s * 0.12, -s * 0.26), s * 0.12, Style.PINK)
			draw_circle(c + Vector2(s * 0.2, s * 0.04), s * 0.08, Style.MINT)
		"copy":
			draw_rect(Rect2(c.x - s * 0.3, c.y - s * 0.38, s * 0.48, s * 0.58), ink, false, w)
			draw_rect(Rect2(c.x - s * 0.14, c.y - s * 0.2, s * 0.48, s * 0.58), ink, false, w)
		"lock":
			draw_rect(Rect2(c.x - s * 0.3, c.y - s * 0.04, s * 0.6, s * 0.44), ink)
			draw_arc(c + Vector2(0, -s * 0.06), s * 0.2, PI, TAU, 12, ink, w, true)
		"dart":
			draw_line(c + Vector2(-s * 0.42, s * 0.42), c + Vector2(s * 0.18, -s * 0.18), ink, w * 1.3)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.12, -s * 0.12), c + Vector2(s * 0.44, -s * 0.2), c + Vector2(s * 0.2, -s * 0.44)]), Style.PINK)
			draw_circle(c + Vector2(-s * 0.42, s * 0.42), s * 0.05, ink)
		"card", "played":
			draw_set_transform(c, -0.18)
			draw_rect(Rect2(-s * 0.26, -s * 0.36, s * 0.52, s * 0.72), ink, false, w)
			draw_circle(Vector2.ZERO, s * 0.1, Style.GOLD)
			draw_set_transform(Vector2.ZERO)
		"bottle":
			draw_rect(Rect2(c.x - s * 0.17, c.y - s * 0.08, s * 0.34, s * 0.5), ink)
			draw_rect(Rect2(c.x - s * 0.07, c.y - s * 0.42, s * 0.14, s * 0.36), ink)
			draw_rect(Rect2(c.x - s * 0.12, c.y + s * 0.06, s * 0.24, s * 0.14), Style.MINT)
		"broken":
			for index in range(7):
				var angle := TAU * index / 7.0 + 0.3
				var tip := c + Vector2.from_angle(angle) * s * 0.44
				draw_colored_polygon(PackedVector2Array([c + Vector2.from_angle(angle - 0.25) * s * 0.12, tip, c + Vector2.from_angle(angle + 0.25) * s * 0.12]), ink if index % 2 == 0 else Style.MINT)
		"cue":
			draw_line(c + Vector2(-s * 0.44, s * 0.36), c + Vector2(s * 0.36, -s * 0.4), ink, w * 1.2)
			draw_circle(c + Vector2(s * 0.3, s * 0.3), s * 0.12, Style.PINK)
		"plush":
			draw_circle(c + Vector2(0, s * 0.08), s * 0.3, ink)
			draw_circle(c + Vector2(-s * 0.24, -s * 0.24), s * 0.12, ink)
			draw_circle(c + Vector2(s * 0.24, -s * 0.24), s * 0.12, ink)
			draw_circle(c + Vector2(-s * 0.1, s * 0.02), s * 0.04, Style.CREAM)
			draw_circle(c + Vector2(s * 0.1, s * 0.02), s * 0.04, Style.CREAM)
		"food":
			# [2026-11-29 요청 ③] 음식 맞히기 킬로그 아이콘: 햄버거(윗빵 · 패티 · 아랫빵).
			draw_arc(c + Vector2(0, -s * 0.02), s * 0.36, PI, TAU, 16, Color("e0a24a"), s * 0.24, true)
			draw_rect(Rect2(c.x - s * 0.4, c.y + s * 0.02, s * 0.8, s * 0.12), Color("7a3b1e"))
			draw_rect(Rect2(c.x - s * 0.36, c.y + s * 0.15, s * 0.72, s * 0.06), Style.MINT)
			draw_rect(Rect2(c.x - s * 0.36, c.y + s * 0.22, s * 0.72, s * 0.14), Color("e0a24a"))
		"capsule":
			draw_arc(c, s * 0.36, PI, TAU, 18, Style.PINK, s * 0.2, true)
			draw_arc(c, s * 0.36, 0, PI, 18, ink, s * 0.2, true)
			draw_line(c + Vector2(-s * 0.46, 0), c + Vector2(s * 0.46, 0), ink, w)
		"hoop":
			draw_circle(c, s * 0.4, Color("f08a3c"))
			draw_arc(c, s * 0.4, 0, TAU, 24, ink, w, true)
			draw_line(c + Vector2(-s * 0.4, 0), c + Vector2(s * 0.4, 0), ink, w * 0.7)
			draw_line(c + Vector2(0, -s * 0.4), c + Vector2(0, s * 0.4), ink, w * 0.7)
		"dizzy":
			for index in range(3):
				var at := c + Vector2.from_angle(TAU * index / 3.0 - PI / 2) * s * 0.26
				_star(at, s * 0.17, Style.GOLD)
		"drink":
			draw_rect(Rect2(c.x - s * 0.26, c.y - s * 0.26, s * 0.4, s * 0.62), ink, false, w)
			draw_rect(Rect2(c.x - s * 0.26, c.y - s * 0.02, s * 0.4, s * 0.38), Style.GOLD)
			draw_arc(c + Vector2(s * 0.14, s * 0.06), s * 0.16, -PI * 0.5, PI * 0.5, 12, ink, w, true)
		"claw":
			draw_line(c + Vector2(0, -s * 0.46), c + Vector2(0, -s * 0.1), ink, w)
			draw_rect(Rect2(c.x - s * 0.14, c.y - s * 0.14, s * 0.28, s * 0.12), ink)
			for side in [-1.0, 1.0]:
				draw_line(c + Vector2(side * s * 0.1, -s * 0.04), c + Vector2(side * s * 0.32, s * 0.2), ink, w)
				draw_line(c + Vector2(side * s * 0.32, s * 0.2), c + Vector2(side * s * 0.14, s * 0.42), ink, w)
		"trophy":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.3, -s * 0.38), c + Vector2(s * 0.3, -s * 0.38), c + Vector2(s * 0.18, s * 0.06), c + Vector2(-s * 0.18, s * 0.06)]), Style.GOLD)
			draw_rect(Rect2(c.x - s * 0.06, c.y + s * 0.04, s * 0.12, s * 0.2), Style.GOLD)
			draw_rect(Rect2(c.x - s * 0.24, c.y + s * 0.24, s * 0.48, s * 0.12), ink)
		"flag":
			# 승리 조건 "목표 점수 먼저"(2026-12-09): 깃대 + 결승 깃발(체크무늬 두 칸).
			draw_line(c + Vector2(-s * 0.3, s * 0.42), c + Vector2(-s * 0.3, -s * 0.42), ink, w)
			var cloth := PackedVector2Array([c + Vector2(-s * 0.3, -s * 0.4), c + Vector2(s * 0.38, -s * 0.28), c + Vector2(-s * 0.3, s * 0.04)])
			draw_colored_polygon(cloth, ink)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.3, -s * 0.18), c + Vector2(s * 0.04, -s * 0.23), c + Vector2(s * 0.04, -s * 0.1), c + Vector2(-s * 0.3, -s * 0.06)]), Style.PINK)
		"countdown":
			# 승리 조건 "카운트다운 0"(2026-12-09): 아래로 내려가는 화살표 + 0.
			draw_line(c + Vector2(-s * 0.2, -s * 0.4), c + Vector2(-s * 0.2, s * 0.16), ink, w * 1.3)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.38, s * 0.1), c + Vector2(-s * 0.02, s * 0.1), c + Vector2(-s * 0.2, s * 0.4)]), ink)
			draw_arc(c + Vector2(s * 0.2, s * 0.04), s * 0.17, 0, TAU, 20, ink, w * 1.2, true)
		_:
			draw_circle(c, s * 0.3, ink)


func _star(at: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for index in range(10):
		points.append(at + Vector2.from_angle(TAU * index / 10.0 - PI / 2) * (radius if index % 2 == 0 else radius * 0.45))
	draw_colored_polygon(points, color)
