extends Node3D
## [바람 카드] 던지는 사람에게 바람이 걸린 동안 투척선 ~ 과녁 사이 공간에 바람 줄기가 흐른다(2026-11-29 사용자 요청
## "바람 카드에 바람 줄기를 보여줘"). 모든 화면에 보인다 — 구경하는 사람도 바람이 어느 쪽으로 부는지 안다.
## 흐르는 방향 = 다트가 밀리는 쪽(card_effects["push"] 의 부호). 판정과 무관한 겉모습이다.
##
## 줄기는 얇고 긴 사각형 몇십 장(빛만 더하는 재질)이고, 화면을 향해 돌아선다(빌보드). 한쪽 끝을 지나면 반대쪽에서 다시 들어온다.
## 그림 파일·입자 노드 없이 코드로만 만든다 → 수치는 아래 상수만 고치면 된다.

## 줄기 수와 흐르는 공간(TableView 좌표): x 는 레인 폭, y 는 높이, z 는 과녁 바로 앞 ~ 투척선 바로 앞.
const STREAK_COUNT: int = 42
const LANE_HALF_WIDTH: float = 3.2
const HEIGHT := Vector2(0.9, 3.6)
const DEPTH_FROM_BOARD := Vector2(0.6, 6.6)
## 줄기 길이·두께(m)와 빠르기(m/s).
const LENGTH := Vector2(0.5, 1.3)
const THICKNESS := Vector2(0.012, 0.026)
const SPEED := Vector2(6.0, 11.0)
## 켜지고 꺼지는 빠르기(초당).
const FADE_RATE: float = 2.5
const STREAK_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float strength = 0.0;
uniform float direction = 1.0;
instance uniform float shade = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	// 머리(바람이 가는 쪽)는 밝고 꼬리는 흐려진다. 위아래 가장자리는 부드럽게.
	float along = direction > 0.0 ? UV.x : 1.0 - UV.x;
	float body = smoothstep(0.0, 0.85, along) * (1.0 - smoothstep(0.92, 1.0, along));
	float edge = 1.0 - abs(UV.y - 0.5) * 2.0;
	ALBEDO = vec3(0.85, 0.93, 1.0);
	ALPHA = clamp(strength * shade * body * edge * 0.7, 0.0, 1.0);
}
"""

var _streaks: Array[MeshInstance3D] = []
var _speeds: PackedFloat32Array = []
var _material: ShaderMaterial
var _strength: float = 0.0
var _direction: float = 1.0
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	_random.randomize()
	var shader := Shader.new()
	shader.code = STREAK_SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	for index in range(STREAK_COUNT):
		var streak := MeshInstance3D.new()
		streak.name = "Streak%d" % index
		streak.mesh = quad
		streak.material_override = _material
		streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		streak.set_instance_shader_parameter("shade", _random.randf_range(0.45, 1.0))
		add_child(streak)
		_streaks.append(streak)
		_speeds.append(_random.randf_range(SPEED.x, SPEED.y))
		_place(streak, _random.randf_range(-LANE_HALF_WIDTH, LANE_HALF_WIDTH))
	visible = false


## 매 프레임: push = 던지는 사람의 바람 세기(부호 = 방향, 0 = 바람 없음). 켜진 동안 줄기가 그쪽으로 흐른다.
func show_wind(push: float, delta: float) -> void:
	if not is_zero_approx(push):
		_direction = signf(push)
	_strength = move_toward(_strength, 1.0 if not is_zero_approx(push) else 0.0, delta * FADE_RATE)
	visible = _strength > 0.0
	if not visible:
		return
	_material.set_shader_parameter("strength", _strength)
	_material.set_shader_parameter("direction", _direction)
	for index in range(_streaks.size()):
		var streak: MeshInstance3D = _streaks[index]
		streak.position.x += _direction * _speeds[index] * delta
		if absf(streak.position.x - TableView.BOARD_CENTER.x) > LANE_HALF_WIDTH + 1.0:
			_place(streak, -_direction * (LANE_HALF_WIDTH + 0.8))


## 줄기 하나를 x 자리에 새 높이·깊이·길이로 놓는다(TableView 좌표 — 과녁 가운데 x 기준).
func _place(streak: MeshInstance3D, x: float) -> void:
	var center: Vector3 = TableView.BOARD_CENTER
	streak.position = Vector3(center.x + x, _random.randf_range(HEIGHT.x, HEIGHT.y),
		center.z + _random.randf_range(DEPTH_FROM_BOARD.x, DEPTH_FROM_BOARD.y))
	streak.scale = Vector3(_random.randf_range(LENGTH.x, LENGTH.y), _random.randf_range(THICKNESS.x, THICKNESS.y), 1.0)
