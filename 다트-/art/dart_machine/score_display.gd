extends Node2D
## 벽 영사막. 숫자는 7세그먼트, 한글 이름은 메뉴와 같은 글꼴로 그린다.
## 2026-11-28: 머신 윗머리 면(이름 + 점수 + "이번 차례" 황동 팝업)은 LED 전광판(led_marquee.gd)으로 옮겼다.
## 7세그먼트 숫자는 머신 아래 남은 다트 창(dart_counter.gd)도 같이 쓴다(draw_digits).
## 2026-11-29: 초록 유리 + 연두 숫자(예전 영사막)를 머신 새 화면과 같은 톤으로 바꿨다(사용자 "점수판도 업데이트된 걸로").
##   차콜 유리 · 호박색 7세그먼트(남은 다트 창과 같은 색) · 제목 옆 작은 과녁 · 제목 아래 카드 체크무늬 띠 ·
##   자리 색 팔각 칩(카드 분류 배지 모양) · "차례"=세이지 / "벌칙"=버건디 꼬리표. 로비에서는 연습 점수판으로도 쓴다.
## 2026-11-29 저녁: 글꼴 = 주아(제목·이름은 조금 더 굵은 heading) · 기계 모니터 케이스(score_wall.gd)에 맞춰 옅은 주사선을 얹는다.
## 2026-12-04 사용자 요청 ④ "점수판을 키우고, 누구 차례인지 전광판처럼 반짝이는 효과로 이름 주변을 직사각형으로 전부 감싸는 테두리":
##   지금 차례인 줄을 LED 전구 테두리(_marquee)로 감싼다 — 전구가 한 칸씩 돌다가(쫓기, CHASE_SECONDS) 두 번 번쩍(BLINK_SECONDS).
##   차례가 있는 동안만 MARQUEE_FPS 로 다시 그린다(없으면 예전처럼 바뀔 때만 한 번). 줄 글자(이름 40 · 숫자 62)도 키웠다.
##   벽 모니터가 커지며(game/table/score_wall.gd SCALE) 그림도 resolution 배로 촘촘하게 그린다(그리는 좌표는 432×624 그대로).
## [2026-12-04 오후 렉] "카드 받고 다트 던지는 차례에만 렉" 의 원인이 이 테두리였다. 판 전체를 초당 14번 다시 그리며
##   전구를 draw_circle(부드러운 가장자리) 118개로 그렸는데, 게임 안에서는 원 하나가 0.3~0.5ms → 한 번에 60ms 이상 →
##   다트 단계 내내 화면이 초당 7장(라운지·카드 단계는 60장). 지금은 ① 전구만 자식 층(_Bulbs)에 따로 그려 그 층만 다시 그리고
##   ② 전구는 미리 만든 동그라미 그림(_disk_texture)을 찍는다(draw_texture_rect, 한 번에 1ms 안쪽). 모양·색·움직임은 같다.
##   매 프레임 다시 그리는 곳에 draw_circle 을 여러 개 쓰지 말 것 → docs/개발_주의사항_렉과_핑.md.
## [2026-12-05 사용자 "다트판 왼쪽 점수판 디자인 수정 · 컬러헌터에서 컬러 조합을 가져와 내 게임에 어울리는 UI 스타일로"]
##   "빈티지 펍 리그 보드"로 새로 그렸다. 색 = Color Hunter 빈티지 팔레트 #123F36 · #2A6B5C · #C49A45 · #E8DCC4
##   (방의 초록 징두리 · 황동 장식 · 크림 벽과 같은 계열). 점수 숫자는 머신 남은 다트 창과 같은 호박색 LED(LIT)를 유지한다.
##   줄마다: 자리 색 세로 띠 · 등수 메달(1등 = 황동으로 채움) · 이름(양피지색) · 꼬리표 알약(차례 = 청록 · 벌칙 = 버건디) ·
##   오른쪽 황동 테 LED 창 속 7세그먼트 점수. 머리띠 아래 황동 줄 + 다이아 사슬 무늬, 바깥 황동 이중 테, 맨 아래 "DARTY · PUB LEAGUE".
##   예전 주사선(3px 가로줄)은 뺐다 — 멀리서 보면 줄무늬가 겹쳐 물결(모아레)처럼 어른거렸다.
##   팔레트를 바꿔 보려면 palette 에 PALETTES 의 다른 이름을 넣는다(사용자 검토용 시안 B·C — 바꾸면 바로 다시 그린다).
## [2026-12-05 사용자 점검 "A안인데 플레이어 이름 옆에 점 대신 각 플레이어의 아이콘을 넣어줘"]
##   이름 옆 동그라미(등수 메달) 자리에 그 사람의 자리 표식(●▲■◆, 자리 색)을 크게 그린다 — 머리 위 이름표·왼쪽 위 이름 목록·
##   코인 받침과 같은 모양(ui/name_plates.gd SeatMark.outline_of)이라 어디서 봐도 같은 사람으로 읽힌다(디자인 규칙 2-4).
## [2026-12-05 사용자 점검 2 "점수판 도형 안에 숫자를 넣어주고 글씨의 폰트도 좀 신경써야지"]
##   등수를 표식 도형 **안에** 넣었다(따로 붙던 작은 배지는 뺐다). 도형마다 안쪽 크기가 달라 숫자 크기·자리를 따로 맞춘다
##   (세모는 무게중심, 마름모는 가운데 — MARK_DIGITS). 1등은 표식 테두리를 황동으로 두르고 위에 작은 황동 왕관을 얹는다.
##   도형은 에나멜 배지처럼: 어두운 바깥 테 + 안쪽 옅은 테(예전 흰 반짝임 점은 숫자와 겹쳐 뺐다).
##   글꼴: 한글(제목 · 이름 · 꼬리표) = 게임 UI 글꼴 주아 그대로, 영문 · 숫자 표식(SCORE · PUB LEAGUE · 도형 안 등수) =
##   lounge_style 의 "logo"(영문 로고 · 숫자용 — 좁고 굵은 Impact 계열). 영문은 자간을 벌려 펍 리그 간판처럼(latin_font).
##   글자마다 아래로 짙은 그림자(TEXT_SHADOW)를 깔아 멀리서도 판에 새긴 듯 또렷하게 보인다.
## [2026-12-11 사용자 "노란 네모 박스 대신 그냥 숫자를 디스플레이에 나타내듯이 · 3자리와 2자리 숫자 크기가 달라진다 ·
##   전자 계기판인데 배경이 초록이라 안 어울린다 · 점수판 배경과 오른쪽 칠판 배경을 같은 색으로, 더 어둡게"]
##   ① 황동 테 LED 창(노란 네모)을 걷고 숫자를 판 위에 바로 그린다(draw_cells). 판 전체가 같은 칸 수(SCORE_CELLS 이상,
##     가장 긴 점수에 맞춤)를 오른쪽부터 채우므로 7 · 45 · 120 이 모두 같은 크기다. 빈 칸·꺼진 마디는 아주 옅게 보인다(진짜 계기판처럼).
##   ② 팔레트 "slate"(먹빛 슬레이트)를 기본으로. 투척 안내 칠판(art/pub/chalk_guide.gd SLATE)과 같은 바탕색이다.
const Style = preload("res://ui/lounge_style.gd")
const Shapes = preload("res://ui/darty_shapes.gd")
const Plates = preload("res://ui/name_plates.gd")
## 이름 옆 자리 표식: 반지름(px) · 바깥 테 두께 · 1등 왕관 너비.
const MARK_RADIUS := 24.0
const MARK_EDGE := 3.0
const CROWN_WIDTH := 22.0
## 도형 안 등수 숫자(모양 0 원 · 1 세모 · 2 네모 · 3 마름모): [글자 크기(px), 가운데에서 글자 가운데까지].
## 세모 안쪽 원은 작고 무게중심이 아래(반지름 × 0.16)라 작게 · 아래로, 마름모도 안쪽이 좁아 조금 작게.
const MARK_DIGITS := [[30, Vector2(0, 0)], [20, Vector2(0, 2.5)], [28, Vector2(0, 0)], [25, Vector2(0, 0)]]
## 도형 안 숫자 색(짙은 잉크 — 밝은 자리 색 위에서 가장 잘 읽힌다).
const MARK_INK := Color("15110d")
## logo 글꼴(Impact 계열) 숫자 높이 / 글자 크기 — 도형 안 숫자를 세로 가운데에 놓을 때 쓴다(사진으로 맞춘 값).
const DIGIT_RATIO := 0.74
## 이름·꼬리표 왼쪽 끝 · 이름 최대 너비(px) — 표식과 띄우고 오른쪽 점수 칸(SCORE_LEFT) 앞에서 멈춘다.
const NAME_X := 96.0
const NAME_WIDTH := 188.0
## 글자 그림자: 아래로 내리는 거리(px) · 진하기. 영문 자간(px).
const TEXT_SHADOW := Vector2(0, 2)
const SHADOW_ALPHA := 0.55
const LATIN_SPACING := 3
## 시안 팔레트: bg 판 · head 머리띠·LED 창 바탕 · row 차례 줄·차례 알약 · accent 황동(테·메달·줄) · text 이름·제목 · punish 벌칙 알약.
const PALETTES := {
	# 2026-12-11 기본: 먹빛 슬레이트 — 칠판과 같은 바탕(art/pub/chalk_guide.gd SLATE). 차례 줄은 한 톤 밝은 슬레이트.
	"slate": {"bg": Color("0c1011"), "head": Color("080b0c"), "row": Color("232c2e"), "accent": Color("c49a45"),
		"text": Color("e8dcc4"), "punish": Color("810b38")},
	# A(2026-12-05 추천) Color Hunter "123F36 · 2A6B5C · C49A45 · E8DCC4" — 펍 초록 · 청록 · 황동 · 양피지.
	"pub_green": {"bg": Color("123f36"), "head": Color("0c2c26"), "row": Color("2a6b5c"), "accent": Color("c49a45"),
		"text": Color("e8dcc4"), "punish": Color("810b38")},
	# B Color Hunter "1E3B2F · 7F8C6A · C8B48A · F5F0E6" — 숲 초록 · 올리브 · 모래 · 크림.
	"olive_cream": {"bg": Color("1e3b2f"), "head": Color("15291f"), "row": Color("7f8c6a"), "accent": Color("c8b48a"),
		"text": Color("f5f0e6"), "punish": Color("810b38")},
	# C Color Hunter "6D0808 · 2D0000 · 757D6F · EEEAD7" — 옥스블러드 · 초콜릿 · 회녹 · 상아.
	"oxblood": {"bg": Color("2d0000"), "head": Color("1e0000"), "row": Color("6d0808"), "accent": Color("b9a27a"),
		"text": Color("eeead7"), "punish": Color("757d6f")},
	# 2026-12-19 확정 — 펍 색(art/pub/pub_colors.gd 병초록)의 붉은 나무와 같은 계열.
	"mahogany": {"bg": Color("150d09"), "head": Color("0f0906"), "row": Color("2e1d14"), "accent": Color("cf9a48"),
		"text": Color("f2e2c4"), "punish": Color("a5402f")},
}
const LIT := Color("ffb347")
const OFF := Color("2a1c10")
## 지금 팔레트 이름(PALETTES 열쇠). 모든 점수판이 같이 쓴다.
static var palette: String = "mahogany"
## 점수 숫자 칸: 최소 칸 수(3 = 999 까지 같은 크기) · 오른쪽 끝 x · 왼쪽 한계 x(이름 칸 끝 NAME_X + NAME_WIDTH 뒤) ·
## 숫자 높이 상한(줄 높이 대비) · 꺼진 마디 진하기(바탕 → 켜진 색 섞는 비율) · 켜진 마디 번짐 진하기.
const SCORE_CELLS := 3
const SCORE_RIGHT := 398.0
const SCORE_LEFT := 290.0
const SCORE_HEIGHT_RATIO := 0.56
const GHOST_MIX := 0.045
const SEGMENT_GLOW := 0.22
## 줄 칸: 첫 줄 위 · 줄 칸 전체 높이 · 한 줄 최대 높이(px, 그리는 좌표 432×624 기준).
const ROWS_TOP := 108.0
const ROWS_HEIGHT := 480.0
const MAX_STEP := 160.0
const DIGITS := [0x3f, 0x06, 0x5b, 0x4f, 0x66, 0x6d, 0x7d, 0x07, 0x7f, 0x6f]
static var _bar := PackedVector2Array([Vector2(-0.19, 0), Vector2(-0.14, -0.045), Vector2(0.14, -0.045),
	Vector2(0.19, 0), Vector2(0.14, 0.045), Vector2(-0.14, 0.045)])
## 켜진 마디 뒤 번짐(마디보다 조금 크게 · 옅게 — 진짜 LED 처럼 빛이 살짝 퍼진다).
static var _glow_bar := PackedVector2Array([Vector2(-0.215, 0), Vector2(-0.155, -0.075), Vector2(0.155, -0.075),
	Vector2(0.215, 0), Vector2(0.155, 0.075), Vector2(-0.155, 0.075)])
const CENTERS := [Vector2(0.25,0.06), Vector2(0.47,0.28), Vector2(0.47,0.72), Vector2(0.25,0.94),
	Vector2(0.03,0.72), Vector2(0.03,0.28), Vector2(0.25,0.50)]
## 그리는 좌표 크기(px). 실제 그림 크기 = 이것 × resolution.
const CANVAS := Vector2(432, 624)
## 차례 테두리: 전구 간격(px) · 전구 반지름 · 다시 그리는 빠르기(초당) · 쫓기 시간 · 번쩍 시간(초).
const BULB_STEP := 15.0
const BULB_RADIUS := 4.6
const MARQUEE_FPS := 14.0
const CHASE_SECONDS := 1.8
const BLINK_SECONDS := 0.6
const BULB_ON := Color("fff1b8")
const BULB_GLOW := Color("ffb347")
## [2026-12-05 사용자 "점수판이 멀리서 뿌옇고 어지럽다"] 살아 있는 2D 그림판(SubViewport)의 그림에는 밉맵이 없다 →
##   투척선(약 9m)에서 화면 한 점이 그림 4~5칸을 덮는데 그중 한 칸만 집어 와서, 시점이 조금만 움직여도 글자가 지글거렸다.
##   이 셰이더는 한 점이 덮는 만큼(최대 4×4)을 고루 집어 평균 낸다 = 밉맵과 같은 효과(가까이서는 한 번만 읽는다).
##   판 하나에만 쓰는 셰이더라 그래픽 부담은 거의 없다. 조명을 받지 않는 화면(unshaded)은 예전과 같다.
const CRISP_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform sampler2D screen_texture : source_color, filter_linear, repeat_disable;
uniform vec2 texture_pixels = vec2(648.0, 936.0);
// 화면 밝기(1 = 평소). 정전 카드가 낮춘다(game/table/pub_light_rig.gd).
uniform float power = 1.0;
void fragment() {
	vec2 step_x = dFdx(UV);
	vec2 step_y = dFdy(UV);
	float footprint = max(length(step_x * texture_pixels), length(step_y * texture_pixels));
	int taps = clamp(int(ceil(footprint)), 1, 4);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		if (i >= taps) break;
		for (int j = 0; j < 4; j++) {
			if (j >= taps) break;
			vec2 offset = (vec2(float(i), float(j)) + 0.5) / float(taps) - 0.5;
			sum += texture(screen_texture, UV + step_x * offset.x + step_y * offset.y).rgb;
		}
	}
	ALBEDO = sum / float(taps * taps) * power;
}
"""
## 셰이더를 한 번만 만들어 모든 점수 화면이 나눠 쓴다. 약한 참조로만 들고 있다 — static 으로 직접 들면 게임을 끌 때
## 렌더러가 먼저 내려가 "Shader RID leaked at exit" 오류가 찍힌다(재질이 사라지면 셰이더도 같이 사라지게).
static var _crisp: WeakRef
var rows: Array[Dictionary] = []
## 화면에 보이는가. 숨긴 점수판(오락실 테마의 라운지 점수판)은 차례 테두리를 돌리지도, 그림판을 다시 그리지도 않는다 — set_shown.
var shown := true
var _surface: SubViewport
var _clock := 0.0
var _tick := 0.0
## 차례 테두리(전구) 층 — 이 노드의 자식이라 판 위에 같은 좌표로 그려진다.
var _bulbs: _Bulbs
## 이 판이 지금 카메라에 들어와 있는가(엔진이 알려 준다). 같은 그림을 같이 쓰는 다른 벽의 화면도 여기 들어온다(mirror).
var _on_screen: Array[VisibleOnScreenNotifier3D] = []
## 다시 그리기까지 남은 프레임(0 = 안 기다림). 차례가 바뀌는 프레임에는 전광판 · 차례 배너 · 키 안내가 한꺼번에 새로 그려진다 →
## 벽 점수판은 REDRAW_WAIT 프레임 뒤에 그려 한 프레임에 몰리지 않게 한다(2026-12-24 렉: 차례마다 25~40ms 멈칫).
const REDRAW_WAIT := 2
var _redraw_wait := 0
## 전구 한 알 그림(흰 동그라미, 가장자리 1px 부드럽게). 색은 그릴 때 곱한다. 모든 점수 화면이 같이 쓴다.
static var _disk: ImageTexture
## 영문 간판 글꼴(logo + 자간). 처음 한 번만 만든다.
static var _latin: FontVariation


## 전구 층: 판(글자·숫자·칩)은 그대로 두고 이것만 MARQUEE_FPS 로 다시 그린다.
class _Bulbs extends Node2D:
	var display: Node2D

	func _draw() -> void:
		display._marquee(self)


func mount(parent: Node3D, at: Vector3, dimensions: Vector2, resolution: float = 1.0) -> void:
	_surface = SubViewport.new()
	_surface.name = "DisplayTexture"
	_surface.size = Vector2i(CANVAS * resolution)
	scale = Vector2.ONE * resolution
	# 글자가 커진 그림에서도 매끈하게(작은 그림을 늘려 쓰면 번진다).
	_surface.msaa_2d = Viewport.MSAA_2X
	_surface.disable_3d = true
	_surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(_surface)
	_surface.add_child(self)
	_glass(parent, at, dimensions, crisp_material(_surface))


## 다른 벽의 점수판(source)과 같은 그림을 그대로 비춘다 — 그림판을 따로 두지 않는다.
## [2026-12-24 렉] 과녁 벽과 라운지 벽이 같은 점수판을 각자 그려서, 차례가 바뀔 때마다 5ms 를 두 번씩 썼다.
func mirror(source: Node2D, parent: Node3D, at: Vector3, dimensions: Vector2) -> void:
	# 이 노드는 줄(rows)만 들고 있고 그리지 않는다(노드가 같이 지워지게 자식으로만 둔다).
	visible = false
	parent.add_child(self)
	source._on_screen.append(_glass(parent, at, dimensions, crisp_material(source._surface)))


## 화면 유리(그림을 붙이는 판)를 세우고, 카메라에 들어왔는지 알려 주는 부품을 돌려준다.
func _glass(parent: Node3D, at: Vector3, dimensions: Vector2, material: ShaderMaterial) -> VisibleOnScreenNotifier3D:
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = dimensions
	screen.name = "DisplayGlass"
	screen.mesh = quad
	screen.material_override = material
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.position = at
	parent.add_child(screen)
	var notifier := VisibleOnScreenNotifier3D.new()
	notifier.aabb = AABB(Vector3(-dimensions.x * 0.5, -dimensions.y * 0.5, -0.05), Vector3(dimensions.x, dimensions.y, 0.1))
	screen.add_child(notifier)
	_on_screen.append(notifier)
	return notifier


## 2D 그림판 그림을 멀리서도 지글거리지 않게 붙이는 재질(CRISP_SHADER). 남은 다트 창(dart_counter.gd)도 같이 쓴다.
static func crisp_material(surface: SubViewport) -> ShaderMaterial:
	var shader: Shader = _crisp.get_ref() if _crisp != null else null
	if shader == null:
		shader = Shader.new()
		shader.code = CRISP_SHADER
		_crisp = weakref(shader)
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("screen_texture", surface.get_texture())
	material.set_shader_parameter("texture_pixels", Vector2(surface.size))
	return material


func present(next: Array[Dictionary]) -> void:
	if rows == next:
		return
	rows = next
	if _surface == null: return
	_redraw_wait = REDRAW_WAIT
	set_process(shown)


## 점수판을 보이거나 숨길 때 부른다. 다시 보이면 숨어 있던 동안의 점수를 한 번 그리고 차례 테두리를 다시 돌린다.
func set_shown(next: bool) -> void:
	shown = next
	_redraw_wait = 0
	set_process(shown and _surface != null and _active_index() >= 0)
	if shown:
		_redraw()


func _ready() -> void:
	set_process(false)
	_bulbs = _Bulbs.new()
	_bulbs.name = "MarqueeBulbs"
	_bulbs.display = self
	# 작게 줄여 찍는 그림이라 밉맵으로 가장자리를 매끈하게.
	_bulbs.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_bulbs)


## 차례 테두리가 있는 동안만 조금씩(MARQUEE_FPS) 다시 그린다 — 전구 층만(판 전체는 rows 가 바뀔 때만).
func _process(delta: float) -> void:
	if _redraw_wait > 0:
		_redraw_wait -= 1
		if _redraw_wait == 0:
			_redraw()
			set_process(_active_index() >= 0)
		return
	_clock += delta
	_tick += delta
	if _tick >= 1.0 / MARQUEE_FPS:
		_tick = 0.0
		# 등 뒤에 있는 판의 전구는 돌리지 않는다(점수가 바뀌면 _redraw 가 안 보여도 그려 둔다).
		if not _on_screen.any(func(notifier: VisibleOnScreenNotifier3D) -> bool: return is_instance_valid(notifier) and notifier.is_on_screen()):
			return
		if _bulbs != null:
			_bulbs.queue_redraw()
		_update_surface()


func _redraw() -> void:
	queue_redraw()
	if _bulbs != null:
		_bulbs.queue_redraw()
	_update_surface()


func _update_surface() -> void:
	if _surface != null and shown:
		_surface.render_target_update_mode = SubViewport.UPDATE_ONCE


func _active_index() -> int:
	for i in rows.size():
		if str(rows[i].get("tag", "")) == "차례":
			return i
	return -1


static func score_text(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else String.num(value, 1)


func _draw() -> void:
	if not _surface: return
	_draw_board()


static func colors() -> Dictionary:
	return PALETTES.get(palette, PALETTES.slate)


## 줄 하나의 높이(px). 사람이 적으면 줄이 커지되 MAX_STEP 까지만.
func _row_step() -> float:
	return minf(MAX_STEP, ROWS_HEIGHT / maxf(1.0, rows.size()))


## 점수 글(소수 포함)로 등수를 매긴다(같은 점수 = 같은 등수). 숫자가 아니면 0(등수 없음).
func _ranks() -> Array[int]:
	var values: Array[float] = []
	for row in rows:
		var text := str(row.get("score", ""))
		values.append(float(text) if text.is_valid_float() else NAN)
	var result: Array[int] = []
	for value in values:
		if is_nan(value):
			result.append(0)
			continue
		var rank := 1
		for other in values:
			if not is_nan(other) and other > value: rank += 1
		result.append(rank)
	return result


func _draw_board() -> void:
	var c := colors()
	var bg: Color = c.bg
	var head: Color = c.head
	var accent: Color = c.accent
	var ink: Color = c.text
	var width := CANVAS.x
	draw_rect(Rect2(Vector2.ZERO, CANVAS), bg)
	# 머리띠: 작은 과녁 + "경기 점수" + 오른쪽 황동 SCORE. 아래 황동 줄 + 다이아 사슬.
	draw_rect(Rect2(0, 0, width, 86), head)
	_bull(Vector2(38, 43), 16.0, c)
	_text("경기 점수", Vector2(64, 58), 40, ink, -1, "heading")
	_text_font(latin_font(), "SCORE", Vector2(300, 56), 28, accent)
	draw_rect(Rect2(14, 86, width - 28, 3), accent)
	_diamonds(Vector2(22, 97), width - 44, 16.0, Color(accent, 0.7))
	# 바깥 황동 이중 테(가장 바깥 굵게 · 안쪽 가늘게).
	draw_rect(Rect2(4, 4, width - 8, CANVAS.y - 8), accent, false, 3.0)
	draw_rect(Rect2(10, 10, width - 20, CANVAS.y - 20), Color(accent, 0.45), false, 1.0)
	_text_center_font(latin_font(), "DARTY  ·  PUB LEAGUE", Vector2(width * 0.5, 609), 17, Color(accent, 0.9))
	if rows.is_empty():
		_text("경기 대기", Vector2(30, 190), 40, ink, -1, "heading")
		_text("과녁을 맞혀 보세요", Vector2(30, 238), 26, Color(ink, 0.6))
		return
	var step := _row_step()
	var active := _active_index()
	var ranks := _ranks()
	# 판 전체 숫자 칸 수·높이: 가장 긴 점수에 맞춰 한 번 정한다 → 모든 줄의 숫자가 같은 크기.
	var cells := SCORE_CELLS
	for row in rows:
		cells = maxi(cells, cell_count(str(row.get("score", ""))))
	var digit_height := minf(step * SCORE_HEIGHT_RATIO, (SCORE_RIGHT - SCORE_LEFT) / cells_width(cells))
	var ghost := bg.lerp(LIT, GHOST_MIX)
	for i in rows.size():
		var row := rows[i]
		var top := ROWS_TOP + i * step
		var middle := top + step * 0.5
		var color: Color = row.color
		# 차례 줄: 바탕을 청록으로 옅게 칠하고, 그 위에 LED 전구 테두리(_marquee — 자식 층)가 줄 전체를 감싼다.
		if i == active:
			draw_rect(Rect2(14, top + 4, width - 28, step - 8), Color(c.row, 0.55))
		# 자리 색 세로 띠(누구 줄인지 — 머리 위 이름표·칩과 같은 자리 색).
		draw_rect(Rect2(25, top + 16, 6, step - 32), color)
		# 이름 옆 = 그 사람의 자리 표식(●▲■◆) — 등수 숫자는 도형 안에. 1등은 황동 테 + 왕관.
		var rank: int = ranks[i] if rows.size() > 1 else 0
		_seat_mark(int(row.get("seat", i)), Vector2(60, middle), color, c, rank)
		var tag: String = row.tag
		var has_tag := not tag.is_empty()
		_text(row.label, Vector2(NAME_X, middle - 4 if has_tag else middle + 13), 36, ink, NAME_WIDTH, "heading")
		if tag == "차례" or tag == "벌칙":
			var pill := Rect2(NAME_X, middle + 6, 96, 32)
			var fill: Color = c.row.lightened(0.12) if tag == "차례" else c.punish
			draw_colored_polygon(Shapes.ShapeBox.outline_of(Shapes.ShapeBox.Shape.CHAMFER, pill, 8.0), fill)
			draw_polyline(_closed(Shapes.ShapeBox.outline_of(Shapes.ShapeBox.Shape.CHAMFER, pill, 8.0)), Color(accent, 0.9), 1.5, true)
			_text_center(("▶ " if tag == "차례" else "☠ ") + tag, Vector2(pill.get_center().x, pill.end.y - 8), 21, ink)
		elif has_tag:
			_text(tag, Vector2(NAME_X, middle + 30), 22, accent, NAME_WIDTH)
		# 오른쪽 점수: 판 위에 바로 그리는 호박색 7세그먼트(칸 수 고정 — 자리 수가 달라도 같은 크기).
		# 오른쪽 끝은 차례 테두리 전구(x 418) 안쪽에서 멈춘다.
		draw_cells(self, str(row.score), Vector2(SCORE_RIGHT, middle - digit_height * 0.5), digit_height, cells, LIT, ghost)
		if i < rows.size() - 1 and i != active and i + 1 != active:
			draw_rect(Rect2(22, top + step - 1, width - 44, 1), Color(accent, 0.35))
	# 차례 줄의 LED 전구 테두리는 자식 층(_Bulbs → _marquee)이 이 위에 그린다.


## 지금 차례인 줄을 감싸는 직사각형(차례가 없으면 크기 0).
func _marquee_area() -> Rect2:
	var active := _active_index()
	if active < 0:
		return Rect2()
	var step := _row_step()
	return Rect2(14, ROWS_TOP + active * step + 4, CANVAS.x - 28, step - 8)


## 전광판 테두리: 직사각형 둘레에 LED 전구를 BULB_STEP 간격으로 박고 불을 돌린다(canvas = 전구 층).
##   쫓기(CHASE_SECONDS) — 세 개 중 하나씩 켜진 무늬가 시계 방향으로 한 칸씩 흐른다(극장 간판 전구처럼).
##   번쩍(BLINK_SECONDS) — 전부 켜졌다 꺼졌다 두 번.
##   전구 한 알 = 켜짐: 넓은 빛(2.4배·옅게) + 중간 빛(1.5배) + 알맹이 / 꺼짐: 흐린 알맹이. 모두 _disk_texture 한 장에 색을 곱해 찍는다.
func _marquee(canvas: CanvasItem) -> void:
	var area := _marquee_area()
	if area.size.x <= 0.0:
		return
	var disk := _disk_texture()
	var perimeter := 2.0 * (area.size.x + area.size.y)
	var count := int(perimeter / BULB_STEP)
	var spacing := perimeter / count
	var cycle := fmod(_clock, CHASE_SECONDS + BLINK_SECONDS)
	var blinking := cycle >= CHASE_SECONDS
	var blink_on := int((cycle - CHASE_SECONDS) / (BLINK_SECONDS / 4.0)) % 2 == 0
	var chase := int(_clock * MARQUEE_FPS)
	# 전구 사이를 잇는 어두운 테(전광판 틀).
	canvas.draw_rect(area, Color(OFF, 0.9), false, 3.0)
	for i in count:
		var at := _on_rect(area, i * spacing)
		var lit := blink_on if blinking else (i + chase) % 3 == 0
		if lit:
			_dot(canvas, disk, at, BULB_RADIUS * 2.4, Color(BULB_GLOW, 0.22))
			_dot(canvas, disk, at, BULB_RADIUS * 1.5, Color(BULB_GLOW, 0.45))
			_dot(canvas, disk, at, BULB_RADIUS, BULB_ON)
		else:
			_dot(canvas, disk, at, BULB_RADIUS, Color(LIT, 0.22))


static func _dot(canvas: CanvasItem, disk: Texture2D, at: Vector2, radius: float, color: Color) -> void:
	canvas.draw_texture_rect(disk, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


## 흰 동그라미 그림 한 장(64px · 가장자리 1px 부드럽게 · 밉맵). 처음 한 번만 만든다.
static func _disk_texture() -> ImageTexture:
	if _disk != null:
		return _disk
	var side := 64
	var image := Image.create(side, side, false, Image.FORMAT_RGBA8)
	var center := Vector2.ONE * side * 0.5
	for y in side:
		for x in side:
			var distance := (Vector2(x, y) + Vector2.ONE * 0.5).distance_to(center)
			image.set_pixel(x, y, Color(1, 1, 1, clampf(side * 0.5 - distance, 0.0, 1.0)))
	image.generate_mipmaps()
	_disk = ImageTexture.create_from_image(image)
	return _disk


## 직사각형 둘레(왼쪽 위에서 시계 방향)를 거리 d 만큼 간 점.
static func _on_rect(area: Rect2, d: float) -> Vector2:
	var w := area.size.x
	var h := area.size.y
	d = fmod(d, 2.0 * (w + h))
	if d < w: return area.position + Vector2(d, 0)
	d -= w
	if d < h: return area.position + Vector2(w, d)
	d -= h
	if d < w: return area.position + Vector2(w - d, h)
	d -= w
	return area.position + Vector2(0, h - d)


## 작은 과녁 그림(제목 옆): 황동 · 양피지 · 판 색 · 벌칙 색 과녁.
func _bull(center: Vector2, radius: float, c: Dictionary) -> void:
	draw_circle(center, radius, c.accent)
	draw_circle(center, radius * 0.74, c.text)
	draw_circle(center, radius * 0.5, c.row)
	draw_circle(center, radius * 0.22, c.punish)


## 자리 표식 하나(이름표와 같은 모양 · 에나멜 배지처럼): 바깥 테 + 자리 색 + 안쪽 옅은 테 + 도형 안 등수(rank 0 = 숫자 없음).
## 1등은 바깥 테를 황동으로 두르고 위에 작은 왕관을 얹는다. 판 전체를 다시 그릴 때만 그린다.
func _seat_mark(seat: int, center: Vector2, color: Color, c: Dictionary, rank: int) -> void:
	var shape := posmod(seat, PlayerLook.SYMBOLS.size())
	var first := rank == 1
	draw_colored_polygon(Plates.SeatMark.outline_of(shape, center, MARK_RADIUS + MARK_EDGE + (1.0 if first else 0.0)),
		c.accent if first else c.head)
	draw_colored_polygon(Plates.SeatMark.outline_of(shape, center, MARK_RADIUS), color.lightened(0.12))
	draw_polyline(_closed(Plates.SeatMark.outline_of(shape, center, MARK_RADIUS - 3.0)), Color(1, 1, 1, 0.3), 1.5, true)
	if first:
		_crown(center + Vector2(0, -MARK_RADIUS - MARK_EDGE - 6.0), c)
	if rank > 0:
		var digit: Array = MARK_DIGITS[shape]
		_digit_center(str(rank), center + digit[1], int(digit[0]), MARK_INK)


## 1등 왕관(세 봉우리 + 띠). bottom = 왕관 아래 가운데.
func _crown(bottom: Vector2, c: Dictionary) -> void:
	var w := CROWN_WIDTH * 0.5
	var points := PackedVector2Array([bottom + Vector2(-w, 0), bottom + Vector2(-w, -7), bottom + Vector2(-w * 0.5, -3.5),
		bottom + Vector2(0, -10), bottom + Vector2(w * 0.5, -3.5), bottom + Vector2(w, -7), bottom + Vector2(w, 0)])
	draw_colored_polygon(_grow(points, bottom + Vector2(0, -4), 1.8), c.head)
	draw_colored_polygon(points, c.accent)


## 다각형을 기준점에서 바깥으로 px 만큼 키운다(왕관 테두리용 — 볼록에 가까운 작은 모양에만 쓴다).
static func _grow(points: PackedVector2Array, from: Vector2, px: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		result.append(point + (point - from).normalized() * px)
	return result


## 숫자 한 글자를 at(글자 가운데)에 맞춰 그린다 — 숫자 높이(글자 크기 × DIGIT_RATIO)로 세로 가운데를 맞춘다.
func _digit_center(value: String, at: Vector2, pixels: int, tint: Color) -> void:
	var font := Style.font("logo")
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	draw_string(font, at + Vector2(-width * 0.5, pixels * DIGIT_RATIO * 0.5), value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, tint)


## 영문 간판 글꼴: lounge_style "logo"(영문 로고 · 숫자) + 자간 LATIN_SPACING.
static func latin_font() -> Font:
	if _latin == null:
		_latin = FontVariation.new()
		_latin.base_font = Style.font("logo")
		_latin.spacing_glyph = LATIN_SPACING
	return _latin


## 가로 한 줄 다이아 사슬(머리띠 아래 장식). 판 전체를 다시 그릴 때만 그린다.
func _diamonds(start: Vector2, length: float, gap: float, color: Color) -> void:
	var count := int(length / gap)
	for i in count + 1:
		var at := start + Vector2(i * gap, 0)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -3.5), at + Vector2(3.5, 0), at + Vector2(0, 3.5), at + Vector2(-3.5, 0)]), color)


static func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var result := points.duplicate()
	if not result.is_empty(): result.append(result[0])
	return result


func _text_center(value: String, baseline: Vector2, pixels: int, tint: Color, kind: String = "body") -> void:
	_text_center_font(Style.font(kind), value, baseline, pixels, tint)


func _text_center_font(font: Font, value: String, baseline: Vector2, pixels: int, tint: Color) -> void:
	value = tr(value)
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	_text_font(font, value, baseline - Vector2(width * 0.5, 0), pixels, tint)


func _text(value: String, baseline: Vector2, pixels: int, tint: Color, limit: float = -1, kind: String = "body") -> void:
	_text_font(Style.font(kind), value, baseline, pixels, tint, limit)


## 글자 + 아래 짙은 그림자(판에 새긴 듯 — 멀리서도 글자 가장자리가 또렷하다).
func _text_font(font: Font, value: String, baseline: Vector2, pixels: int, tint: Color, limit: float = -1) -> void:
	value = tr(value)
	var shade := Color(colors().head.darkened(0.5), SHADOW_ALPHA * tint.a)
	# 칸보다 긴 이름은 7할까지 줄이고, 그래도 넘치면 자른다.
	if limit > 0.0:
		var wide: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
		if wide > limit: pixels = maxi(floori(pixels * limit / wide), roundi(pixels * 0.7))
	draw_string(font, baseline + TEXT_SHADOW, value, HORIZONTAL_ALIGNMENT_LEFT, limit, pixels, shade)
	draw_string(font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, limit, pixels, tint)


## 점수 글이 차지하는 칸 수(소수점은 칸을 차지하지 않는다 — 앞 칸 오른쪽 아래 점).
static func cell_count(value: String) -> int:
	var count := 0
	for ch in value:
		if ch != ".": count += 1
	return count


## cells 칸이 보이는 너비 / 숫자 높이(칸 간격 0.67 · 마지막 칸 글자 너비 0.53).
static func cells_width(cells: int) -> float:
	return 0.67 * cells - 0.14


## 칸 수를 정해 둔 7세그먼트(전자 계기판): 오른쪽 위 right 에서 왼쪽으로 cells 칸을 두고 value 를 오른쪽부터 채운다.
## 높이 height 는 자리 수와 상관없이 그대로다. 빈 칸과 꺼진 마디 = ghost(바탕에 아주 옅게) · 켜진 마디 = 옅은 번짐 위에 lit.
## 소수점은 앞 칸 오른쪽 아래 틈에 점 하나. 숫자가 아닌 글자(음수 부호 등)는 가운데 가로 막대.
## 판 전체를 다시 그릴 때만 부른다(차례 테두리처럼 매 프레임 그리는 곳에서 쓰지 않는다).
static func draw_cells(canvas: CanvasItem, value: String, right: Vector2, height: float, cells: int, lit: Color, ghost: Color) -> void:
	var masks: Array[int] = []
	var dots: Array[bool] = []
	for ch in value:
		if ch == ".":
			if not dots.is_empty():
				dots[dots.size() - 1] = true
			continue
		masks.append(DIGITS[int(ch)] if ch.is_valid_int() else 0x40)
		dots.append(false)
	while masks.size() < cells:
		masks.push_front(0)
		dots.push_front(false)
	var pitch := 0.67 * height
	var origin := right + Vector2(-((masks.size() - 1) * 0.67 + 0.515) * height, 0)
	for k in masks.size():
		var at := origin + Vector2(k * pitch, 0)
		for i in 7:
			var on := (masks[k] & (1 << i)) != 0
			var angle := PI / 2 if i in [1, 2, 4, 5] else 0.0
			canvas.draw_set_transform(at + CENTERS[i] * height, angle, Vector2.ONE * height)
			if on:
				canvas.draw_colored_polygon(_glow_bar, Color(lit, SEGMENT_GLOW))
			canvas.draw_colored_polygon(_bar, lit if on else ghost)
		canvas.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		if dots[k]:
			canvas.draw_circle(at + Vector2(0.585, 0.93) * height, 0.055 * height, lit, true, -1, true)


## 7세그먼트 숫자를 canvas 에 그린다. right = 오른쪽 위 모서리. 소수점은 좁은 한 칸, 음수 부호는 가운데 가로 막대 하나를 쓴다.
## 숫자가 아닌 글자(예: "–")는 가운데 막대 하나로 그린다.
static func draw_digits(canvas: CanvasItem, value: String, right: Vector2, height: float, max_width: float,
		lit: Color, off: Color) -> void:
	var units := 0.0
	for ch in value: units += 0.21 if ch == "." else 0.67
	var scale_px := minf(height, max_width / maxf(units, 0.21))
	var pos := right + Vector2(-units * scale_px, (height - scale_px) * 0.5)
	for ch in value:
		if ch == ".":
			canvas.draw_circle(pos + Vector2(0.07, 0.93) * scale_px, 0.063 * scale_px, lit, true, -1, true)
			pos.x += 0.21 * scale_px
			continue
		var mask: int = DIGITS[int(ch)] if ch.is_valid_int() else 0x40
		for i in 7:
			var angle := PI / 2 if i in [1,2,4,5] else 0.0
			canvas.draw_set_transform(pos + CENTERS[i] * scale_px, angle, Vector2.ONE * scale_px)
			canvas.draw_colored_polygon(_bar, lit if (mask & (1 << i)) != 0 else off)
		canvas.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		pos.x += 0.67 * scale_px
