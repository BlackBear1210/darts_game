extends Node3D
## 다트 홀의 투척선과 조준점 아래 경고를 표시한다. GameView가 차례와 발 위치를 넘겨 준다.

const Style = preload("res://ui/lounge_style.gd")
const Sfx = preload("res://art/audio/sfx.gd")
const Preferences = preload("res://ui/player_preferences.gd")

enum Level { CLEAR, NEAR, OVER }

const NEAR_DISTANCE: float = 0.45
const STRIP_DEPTH: float = 0.34
## 펍 놋쇠 선과 오락실 네온 선의 윗면보다 높게 놓는다.
const STRIP_Y: float = 0.052
const FADE_RATE: float = 10.0
## 1080p 기준 조준점에서 아래로 떨어진 거리. 충전 막대는 조준점 아래 34px에 있다.
const BADGE_DROP: float = 96.0
const BUZZER_DB: float = -13.0
const WARNING := Color("ff9b82")
const HINT_COLOR := Color("ddd1c3")
const DEFAULT_HINT := "지금 던지면 점수 없이 다트가 소모돼요."

const FLOOR_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

uniform vec4 gold : source_color = vec4(0.94, 0.70, 0.34, 1.0);
uniform vec4 bright_gold : source_color = vec4(1.0, 0.88, 0.57, 1.0);
uniform vec4 coral : source_color = vec4(1.0, 0.41, 0.32, 1.0);
uniform vec4 backing : source_color = vec4(0.12, 0.075, 0.068, 1.0);
uniform float near_amount = 0.0;
uniform float over_amount = 0.0;
// 정전 카드(game/table/pub_light_rig.gd)가 낮추는 밝기. 평소 1.
uniform float house_light = 1.0;
varying vec2 floor_pos;

void vertex() {
	floor_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float across = abs(UV.y - 0.5) * 2.0;
	float core = 1.0 - smoothstep(0.31, 0.39, across);
	float rail = smoothstep(0.70, 0.76, across) * (1.0 - smoothstep(0.83, 0.90, across));
	// 가운데 띠는 규칙 좌표를 정확히 가리킨다. 경고 사선 간격은 방 폭과 무관하다.
	float stripe = smoothstep(0.38, 0.48, fract((floor_pos.x + floor_pos.y) / 0.46));
	vec3 normal_color = mix(gold.rgb, bright_gold.rgb, near_amount);
	vec3 warn_core = mix(backing.rgb, coral.rgb, stripe);
	vec3 core_color = mix(normal_color, warn_core, over_amount);
	vec3 rail_color = mix(normal_color * 0.68, coral.rgb, over_amount);
	ALBEDO = house_light * mix(mix(backing.rgb, core_color, core), rail_color, rail);
	ALPHA = 1.0 - smoothstep(0.94, 1.0, across);
}
"""

const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform float amount = 0.0;
uniform vec4 tint : source_color = vec4(0.92, 0.23, 0.16, 1.0);

void fragment() {
	float bottom = smoothstep(0.72, 1.0, UV.y);
	float sides = (1.0 - smoothstep(0.0, 0.22, min(UV.x, 1.0 - UV.x)))
		* smoothstep(0.48, 1.0, UV.y);
	float edge = max(bottom, sides * 0.7);
	COLOR = vec4(tint.rgb, edge * edge * amount * 0.27);
}
"""

var _strip_material: ShaderMaterial
var _near_shown: float = 0.0
var _over_shown: float = 0.0
var _hud: CanvasLayer
var _vignette: ColorRect
var _vignette_material: ShaderMaterial
var _badge: PanelContainer
var _badge_hint: Label
var _chip: Label
var _badge_shown: float = 0.0
var _was_over_me: bool = false


func _ready() -> void:
	name = "OcheWarning"
	_build_strip()
	_build_hud()


## 판정이나 충돌 없이 매트 위에 표시하는 다트 홀 전체 폭의 표식.
func _build_strip() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(TableView.DART_HALL.size.x - 0.2, STRIP_DEPTH)
	var shader := Shader.new()
	shader.code = FLOOR_SHADER
	_strip_material = ShaderMaterial.new()
	_strip_material.shader = shader
	var strip := MeshInstance3D.new()
	strip.name = "OcheGlow"
	strip.mesh = plane
	strip.material_override = _strip_material
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.position = Vector3(TableView.DART_HALL.get_center().x, STRIP_Y, TableView.THROW_LINE_Z)
	add_child(strip)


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
	var shader := Shader.new()
	shader.code = VIGNETTE_SHADER
	_vignette_material = ShaderMaterial.new()
	_vignette_material.shader = shader
	_vignette.material = _vignette_material
	_vignette.visible = false
	root.add_child(_vignette)

	_badge = PanelContainer.new()
	_badge.name = "LineOverBadge"
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := Style.flat(Color("231a1f"), Color(WARNING, 0.55), 1, 10, 14, 10)
	box.border_width_left = 4
	box.shadow_color = Color(Color.BLACK, 0.38)
	box.shadow_size = 8
	box.shadow_offset = Vector2(0, 4)
	_badge.add_theme_stylebox_override("panel", box)
	root.add_child(_badge)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_child(row)

	var icon := PanelContainer.new()
	icon.custom_minimum_size = Vector2(36.0, 36.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.add_theme_stylebox_override("panel", Style.flat(WARNING, Color.TRANSPARENT, 0, 7, 0, 0))
	row.add_child(icon)
	var mark := Style.label(icon, "!", 26, Color("381c20"))
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	Style.label(column, "투척선 뒤로 물러나세요", 28, Style.CREAM)
	_badge_hint = Style.label(column, DEFAULT_HINT, 18, HINT_COLOR)
	_badge.visible = false

	_chip = Style.hud_label(root, "몸으로 막는 구역 · 다트에 맞을 수 있어요", 18, Style.MINT)
	_chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chip.visible = false


## 바닥은 모든 화면에 표시하고 경고 배지와 부저는 선을 넘은 투척자에게만 보여 준다.
func show_state(delta: float, floor_level: int, me_over: bool, me_blocking: bool) -> void:
	var rate: float = 1.0 - exp(-FADE_RATE * delta)
	_near_shown = lerpf(_near_shown, 1.0 if floor_level == Level.NEAR else 0.0, rate)
	_over_shown = lerpf(_over_shown, 1.0 if floor_level == Level.OVER else 0.0, rate)
	_strip_material.set_shader_parameter("near_amount", _near_shown)
	_strip_material.set_shader_parameter("over_amount", _over_shown)
	if me_over and not _was_over_me:
		_badge_hint.text = DEFAULT_HINT
		_badge_hint.add_theme_color_override("font_color", HINT_COLOR)
		Sfx.play(self, "buzzer", BUZZER_DB, 1.25, Preferences.BUS_GAME)
	_was_over_me = me_over
	_badge_shown = lerpf(_badge_shown, 1.0 if me_over else 0.0, rate)
	_place_badge()
	_vignette.visible = Preferences.visual_effects and _badge.visible
	if _vignette.visible:
		_vignette_material.set_shader_parameter("amount", _badge_shown)
	_chip.visible = me_blocking and not me_over and not _badge.visible
	if _chip.visible:
		var screen: Vector2 = _chip.get_viewport_rect().size
		_chip.reset_size()
		_chip.position = Vector2((screen.x - _chip.size.x) * 0.5, screen.y * 0.5 + BADGE_DROP * screen.y / 1080.0)


## 선을 넘은 상태로 투척하면 점수 안내를 강조한다.
func nudge() -> void:
	_badge_hint.text = "선을 넘은 투척은 0점이에요."
	_badge_hint.add_theme_color_override("font_color", WARNING)


func _place_badge() -> void:
	_badge.visible = _badge_shown > 0.02
	if not _badge.visible:
		return
	var screen: Vector2 = _badge.get_viewport_rect().size
	var scale_factor: float = clampf(screen.y / 1080.0, 0.7, 1.4)
	_badge.reset_size()
	_badge.pivot_offset = _badge.size * 0.5
	_badge.scale = Vector2.ONE * scale_factor
	_badge.modulate.a = _badge_shown
	var drop: float = BADGE_DROP * screen.y / 1080.0 + (1.0 - _badge_shown) * 8.0
	_badge.position = screen * 0.5 - _badge.size * 0.5 + Vector2(0.0, drop)


## 차례인 사람의 발 위치로 바닥 표식의 밝기와 경고 상태를 정한다.
static func level_of(position: Vector3) -> int:
	if not TableView.DART_HALL.has_point(Vector2(position.x, position.z)):
		return Level.CLEAR
	if position.z < TableView.THROW_LINE_Z:
		return Level.OVER
	if position.z < TableView.THROW_LINE_Z + NEAR_DISTANCE:
		return Level.NEAR
	return Level.CLEAR
