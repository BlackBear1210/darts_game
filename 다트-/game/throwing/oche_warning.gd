extends Node3D
## [2026-11-29 사용자 요청 ①] "다트선을 지나면 알림이든 팝업이든 플레이어에게 다트선을 넘었다는 정보를 제공해야 할 듯."
##
## [왜 필요한가] 내 차례에 투척선(TableView.THROW_LINE_Z)을 넘은 채 던지면 규칙상 점수 투척이 아니라
##   "그냥 던진 다트"(점수 없음 · 다트는 써 버림)가 된다(GameView.can_throw_from). 예전에는 왼쪽 아래 도움말 한 줄만 바뀌어
##   던지고 나서야 0점인 걸 알았다. → 고개를 숙이지 않아도 알 수 있게 바닥(3D)과 화면(HUD) 두 곳에서 동시에 알린다.
##
## [보이는 것]
##   ① 바닥 띠(모든 화면): 투척선 위에 겹친 빛 띠. 지금 차례인 사람이
##        - 선 가까이(NEAR_DISTANCE 안) 서 있으면 → 놋쇠 금빛이 천천히 숨쉰다("여기가 선이에요").
##        - 선을 넘으면 → 빨강·검정 사선 경고 줄무늬가 흐르며 깜빡인다. 구경하는 사람도 "반칙 자리"를 같이 본다.
##   ② 조준점 아래 경고 배지(나만): 경고띠 팔각 판(방해·위험 버튼과 같은 모양 말 — ui/darty_shapes.gd)
##        "LINE OVER · 투척선을 넘었어요 — 뒤로 물러나세요" + "지금 던지면 점수 없이 다트만 써요".
##        넘은 채로 던지면 배지가 좌우로 흔들리며 "점수 없음"을 한 번 더 알린다(nudge).
##   ③ 화면 아래 붉은 가장자리(나만): 바닥을 안 봐도 시야 끝으로 느낄 수 있게 옅게 숨쉰다.
##   ④ 들어서는 순간 짧은 부저 한 번(나만, 효과음 크기 설정을 따른다).
##   몸으로 막으러 선을 넘은 사람(남의 차례)은 반칙이 아니다(몸으로 막기 규칙) → 빨간 경고 대신 작은 민트 글자
##   "몸으로 막는 구역 · 다트에 맞을 수 있어요"만 보인다.
##
## [규칙은 바꾸지 않는다] 넘은 채로 던지는 것 자체를 막지는 않는다(그냥 던지기·몸 맞히기 규칙이 그대로다).
##   "넘으면 아예 못 던지게 잠글지"는 팀 결정으로 남겨 둔다(작업 내용 프롬포트 문서의 질문 1).
## [소유] GameView 가 화면이 있을 때만 만들어 붙이고 매 프레임 show_state() 로 상태를 넣는다. 판정과는 무관한 보이기 전용이다.

const Style = preload("res://ui/lounge_style.gd")
const Shapes = preload("res://ui/darty_shapes.gd")
const Sfx = preload("res://art/audio/sfx.gd")
const Preferences = preload("res://ui/player_preferences.gd")

enum Level { CLEAR, NEAR, OVER }

## 선 뒤로 이 거리(m) 안이면 "가까움"(금빛 숨쉬기). 캐릭터 몸 반지름(0.28) + 한 걸음 남짓.
const NEAR_DISTANCE: float = 0.45
## 바닥 띠 크기: 폭은 다트 홀 전체(양옆 벽 안쪽 0.1m 씩 남김), 깊이는 놋쇠 선(0.07m)보다 넓게 퍼지는 빛까지.
const STRIP_DEPTH: float = 0.34
## 띠 높이: 펍 놋쇠 선 윗면(0.040~0.047) · 오락실 네온 선 윗면(0.046)보다 5mm 위 — 묻히지 않는다.
const STRIP_Y: float = 0.052
## 상태가 바뀔 때 밝기가 따라가는 빠르기(1/초). 10 이면 0.3초 안에 거의 다 바뀐다(깜빡 튀지 않게).
const FADE_RATE: float = 10.0
## 배지 자리: 화면 가운데에서 아래로 이만큼(px, 1080 기준). 충전 막대(가운데 +34)와 겹치지 않게 그 아래.
const BADGE_DROP: float = 92.0
## 부저 크기(dB). 설정의 효과음 크기를 곱한다.
const BUZZER_DB: float = -13.0

const FLOOR_SHADER := """
shader_type spatial;
// 투척선 위 빛 띠. UV.y 0.5 = 놋쇠 선 한가운데, 0 과 1 = 띠 끝(빛이 사라지는 곳).
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
uniform vec4 calm_color : source_color = vec4(0.95, 0.78, 0.42, 1.0);
uniform vec4 warn_color : source_color = vec4(0.96, 0.22, 0.17, 1.0);
uniform float near_amount = 0.0;
uniform float over_amount = 0.0;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float across = abs(UV.y - 0.5) * 2.0;
	// core = 놋쇠 선 바로 위 진한 띠, glow = 양옆으로 번지는 빛.
	float core = 1.0 - smoothstep(0.16, 0.30, across);
	float glow = pow(1.0 - across, 2.4);
	// 사선 경고 줄무늬: 월드 x 기준이라 띠 길이와 상관없이 같은 간격(0.21m)이고, 오른쪽으로 흐른다.
	float stripe = step(0.5, fract((world_pos.x + world_pos.z) * 4.8 - TIME * 1.6));
	float flash = 0.62 + 0.38 * sin(TIME * 11.0);
	float breathe = 0.7 + 0.3 * sin(TIME * 3.4);
	vec3 warn_core = mix(vec3(0.07, 0.02, 0.02), warn_color.rgb * 1.25, stripe);
	vec3 warn = mix(warn_color.rgb, warn_core, core);
	ALBEDO = mix(calm_color.rgb, warn, over_amount);
	float calm_alpha = near_amount * (0.30 * glow + 0.55 * core) * breathe;
	float warn_alpha = over_amount * (0.55 * glow + 0.95 * core) * mix(1.0, flash, 1.0 - core * 0.5);
	ALPHA = clamp(max(calm_alpha, warn_alpha), 0.0, 1.0);
}
"""

const VIGNETTE_SHADER := """
shader_type canvas_item;
// 화면 아래(와 양옆 아래쪽) 가장자리만 붉게. 가운데 조준 자리는 그대로 둔다.
uniform float amount = 0.0;
uniform vec4 tint : source_color = vec4(0.92, 0.16, 0.12, 1.0);
void fragment() {
	vec2 uv = UV;
	float bottom = smoothstep(0.62, 1.0, uv.y);
	float sides = smoothstep(0.30, 0.0, min(uv.x, 1.0 - uv.x)) * smoothstep(0.45, 1.0, uv.y);
	float edge = clamp(max(bottom, sides * 0.8), 0.0, 1.0);
	float pulse = 0.78 + 0.22 * sin(TIME * 6.0);
	COLOR = vec4(tint.rgb, edge * edge * amount * pulse * 0.55);
}
"""

var _strip: MeshInstance3D
var _strip_material: ShaderMaterial
var _near_shown: float = 0.0
var _over_shown: float = 0.0
var _hud: CanvasLayer
var _vignette: ColorRect
var _vignette_material: ShaderMaterial
var _badge: PanelContainer
var _badge_hint: Label
var _chip: Label
## 배지가 보이는 정도(0~1)와 흔들림(1 → 0).
var _badge_shown: float = 0.0
var _shake: float = 0.0
var _badge_age: float = 0.0
## 지난 프레임에 내가 "선 넘음" 경고 중이었는가(들어서는 순간에만 부저를 울린다).
var _was_over_me: bool = false


func _ready() -> void:
	name = "OcheWarning"
	_build_strip()
	_build_hud()


## 바닥 띠: 다트 홀 폭 전체에 깔린 얇은 판(PlaneMesh 는 XZ 평면). 판정 충돌은 없다.
func _build_strip() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(TableView.DART_HALL.size.x - 0.2, STRIP_DEPTH)
	_strip_material = ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = FLOOR_SHADER
	_strip_material.shader = shader
	_strip = MeshInstance3D.new()
	_strip.name = "OcheGlow"
	_strip.mesh = plane
	_strip.material_override = _strip_material
	_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_strip.position = Vector3(TableView.DART_HALL.get_center().x, STRIP_Y, TableView.THROW_LINE_Z)
	add_child(_strip)
	_strip.visible = false


## 화면 쪽(배지·붉은 가장자리·막기 글자). HUD(층 10) 바로 위 층 — 카드·점수 글자를 가리지 않게 가운데 아래에만 그린다.
func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.name = "OcheWarningHUD"
	_hud.layer = 11
	add_child(_hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(root)
	_vignette = ColorRect.new()
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_material = ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = VIGNETTE_SHADER
	_vignette_material.shader = shader
	_vignette.material = _vignette_material
	_vignette.visible = false
	root.add_child(_vignette)
	# 경고 배지: 깎은 팔각 판 + 왼쪽 사선 경고띠(위험 버튼 DangerButton 과 같은 모양 말).
	_badge = PanelContainer.new()
	_badge.name = "LineOverBadge"
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := Style.shape(Shapes.ShapeBox.Shape.CHAMFER, Color(Style.BURGUNDY.darkened(0.15), 0.93), Color(Style.CREAM, 0.85), 12.0).margins(34, 8, 22, 10)
	box.hazard = Color(Style.INK, 0.85)
	box.edge_width = 1.5
	_badge.add_theme_stylebox_override("panel", box)
	root.add_child(_badge)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_child(column)
	var title := Style.heading(column, "LINE OVER · 투척선을 넘었어요", 28, Style.CREAM)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var back := Style.label(column, "▼ 뒤로 물러나세요", 20, Color("ffd9c9"))
	back.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_hint = Style.label(column, "지금 던지면 점수 없이 다트만 써요", 16, Color(Style.CREAM, 0.78))
	_badge_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.visible = false
	# 몸으로 막는 사람용 작은 글자(판 없음 — 경기 HUD 글자 규칙 Style.hud_label).
	_chip = Style.hud_label(root, "몸으로 막는 구역 · 다트에 맞을 수 있어요", 18, Style.MINT)
	_chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chip.visible = false


## 지금 상태를 넣는다(GameView._process 가 매 프레임).
##   floor_level = 지금 차례인 사람이 선에서 어디 있나(Level) — 바닥 띠(모든 화면).
##   me_over = 내 차례(겨누는 단계)인데 내가 선을 넘었다 — 배지·붉은 가장자리·부저(나만).
##   me_blocking = 남의 차례에 내가 선 앞(막기 구역)에 서 있다 — 작은 민트 글자(나만).
func show_state(delta: float, floor_level: int, me_over: bool, me_blocking: bool) -> void:
	var rate: float = 1.0 - exp(-FADE_RATE * delta)
	_near_shown = lerpf(_near_shown, 1.0 if floor_level == Level.NEAR else 0.0, rate)
	_over_shown = lerpf(_over_shown, 1.0 if floor_level == Level.OVER else 0.0, rate)
	_strip.visible = _near_shown > 0.01 or _over_shown > 0.01
	if _strip.visible:
		_strip_material.set_shader_parameter("near_amount", _near_shown)
		_strip_material.set_shader_parameter("over_amount", _over_shown)
	if me_over and not _was_over_me:
		_badge_age = 0.0
		if Preferences.sfx > 0.0:
			Sfx.play(self, "buzzer", BUZZER_DB + linear_to_db(maxf(Preferences.sfx, 0.0001)), 1.25)
	_was_over_me = me_over
	_badge_shown = lerpf(_badge_shown, 1.0 if me_over else 0.0, rate)
	_place_badge(delta)
	var effects: bool = Preferences.visual_effects
	_vignette.visible = effects and _badge_shown > 0.01
	if _vignette.visible:
		_vignette_material.set_shader_parameter("amount", _badge_shown)
	_chip.visible = me_blocking and not me_over
	if _chip.visible:
		var screen: Vector2 = _chip.get_viewport_rect().size
		_chip.reset_size()
		_chip.position = Vector2((screen.x - _chip.size.x) * 0.5, screen.y * 0.5 + BADGE_DROP * screen.y / 1080.0)


## 넘은 채로 던졌다(점수 없음) → 배지를 흔들고 글자를 바꿔 한 번 더 알린다.
func nudge() -> void:
	_shake = 1.0
	_badge_hint.text = "선을 넘어 던진 다트는 점수에 안 들어가요!"
	_badge_hint.add_theme_color_override("font_color", Color("ffe3a3"))


## 배지: 들어설 때 톡 튀어나오고(0.8 → 1.06 → 1.0), 머무는 동안 아주 조금 숨쉰다. 흔들림은 좌우로 줄어든다.
func _place_badge(delta: float) -> void:
	_badge.visible = _badge_shown > 0.02
	if not _badge.visible:
		_badge_hint.text = "지금 던지면 점수 없이 다트만 써요"
		_badge_hint.add_theme_color_override("font_color", Color(Style.CREAM, 0.78))
		return
	_badge_age += delta
	_shake = maxf(_shake - delta * 2.4, 0.0)
	var pop: float = clampf(_badge_age / 0.22, 0.0, 1.0)
	var size: float = lerpf(0.8, 1.0, pop) + sin(pop * PI) * 0.06 + sin(_badge_age * 5.0) * 0.012
	var screen: Vector2 = _badge.get_viewport_rect().size
	_badge.reset_size()
	_badge.pivot_offset = _badge.size * 0.5
	_badge.scale = Vector2.ONE * size * clampf(screen.y / 1080.0, 0.7, 1.4)
	_badge.modulate.a = _badge_shown
	var wiggle: float = sin(_badge_age * 55.0) * 16.0 * _shake
	_badge.position = Vector2(screen.x * 0.5, screen.y * 0.5 + BADGE_DROP * screen.y / 1080.0) - _badge.size * 0.5 + Vector2(wiggle, 0.0)


## 차례인 사람의 발 위치로 바닥 띠 단계를 정한다(선 앞 = 넘음, 선 뒤 NEAR_DISTANCE 안 = 가까움).
## 다트 홀 밖(라운지)에 있으면 띠를 켜지 않는다.
static func level_of(position: Vector3) -> int:
	if not TableView.DART_HALL.has_point(Vector2(position.x, position.z)):
		return Level.CLEAR
	if position.z < TableView.THROW_LINE_Z:
		return Level.OVER
	if position.z < TableView.THROW_LINE_Z + NEAR_DISTANCE:
		return Level.NEAR
	return Level.CLEAR
