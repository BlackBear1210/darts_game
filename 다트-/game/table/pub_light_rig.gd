extends RefCounted
## 펍 불 전체를 한 세기로 낮췄다가 되돌린다 — 정전 카드(game/match/card_screen_effects.gd)가 쓴다(2026-12-12).
##
## 사용자 "정전 깜빡임을 실제 조명이 깜빡이는 걸로" → 화면을 덮개로 가리던 것을 진짜 불을 끄는 것으로 바꿨다.
## 빛(Light3D)만 끄면 전구 · 갓 안쪽 · 코브 띠가 그대로 빛나서 가짜 같다 → 빛을 내는 재질(발광)과 점수판 화면도 같이 낮춘다.
##   빛       : 장면 안 모든 Light3D(펜던트 · 벽등 · 과녁 스포트 · 무대 핀 · 오락실 네온 빛 · 은은한 주광).
##   발광 재질 : emission 이 켜진 StandardMaterial3D(전구 · 코브 띠 · 마퀴 전구 · 냉장고 불 …). KEEP 은 그대로(밖에서 들어오는 빛).
##   화면     : LED 전광판(led_matrix.gdshader 의 brightness)과 점수 화면(ScoreDisplay CRISP_SHADER 의 power). [2026-12-19 사용자 "정전일 때 점수가 보이면 안 된다"] 정전 내내 완전히 꺼진다 — 불이 깜빡이는 순간에도.
##   주변광   : 방 전체 빛을 차가운 밤빛으로(창밖 달빛 · 거리 불빛 느낌), 배경색도 어둡게.
##   [2026-12-19] 스스로 밝은 것도 같이 낮춘다: 창밖 거리 · 투척선 띠(셰이더의 house_light 값)와 방 안 3D 글자(투척선 · 자리 이름).
##     정전 때 사람들이 흰 선으로만 보이는데(game/match/blackout_outline.gd) 이것들이 밝게 남으면 선보다 먼저 눈에 들어왔다.
## begin 에서 지금 값을 적어 두고 end 에서 그대로 되돌린다(오락실 색 바꾸기처럼 다른 곳이 바꾼 값도 그대로 돌아온다).
## 정전 중에 새로 생긴 물건(던진 다트 등)은 모르는 채로 둔다 — 정전은 몇 초라 문제없다.

const LED_SHADER := "res://art/dart_machine/led_matrix.gdshader"
## 정전에도 그대로 두는 발광 재질 이름(문 유리 = 밖 거리 불빛이 비치는 판).
const KEEP: Array[String] = ["DoorGlass"]
const NIGHT_AMBIENT := Color("3b4a63")
const NIGHT_AMBIENT_ENERGY := 0.05
## 정전 때 남기는 밝기: 스스로 밝은 셰이더(창밖 · 투척선) · 3D 글자.
const HOUSE_STANDBY := 0.03
const LABEL_STANDBY := 0.10

var active: bool = false
var _lights: Array[Light3D] = []
var _light_base: PackedFloat32Array = []
var _glows: Array[BaseMaterial3D] = []
var _glow_base: PackedFloat32Array = []
var _screens: Array[ShaderMaterial] = []
var _screen_param: Array[StringName] = []
var _screen_base: PackedFloat32Array = []
var _labels: Array[Label3D] = []
var _label_base: PackedFloat32Array = []
var _env: Environment
var _env_base: Array = []
var _level: float = -1.0


## root 아래 빛 · 발광 재질 · 화면을 한 번 모으고 지금 값을 적어 둔다. environment = 지금 카메라가 쓰는 방 환경(없으면 null).
func begin(root: Node, environment: Environment) -> void:
	if active:
		return
	active = true
	_level = -1.0
	for node in root.find_children("*", "Light3D", true, false):
		var light := node as Light3D
		_lights.append(light)
		_light_base.append(light.light_energy)
	for node in root.find_children("*", "Label3D", true, false):
		_labels.append(node as Label3D)
		_label_base.append((node as Label3D).transparency)
	var seen := {}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		var materials: Array = [mesh_node.material_override]
		if mesh_node.mesh != null:
			for surface in range(mesh_node.mesh.get_surface_count()):
				materials.append(mesh_node.get_surface_override_material(surface))
				materials.append(mesh_node.mesh.surface_get_material(surface))
		for material in materials:
			if material == null or seen.has(material):
				continue
			seen[material] = true
			if material is ShaderMaterial:
				_add_screen(material)
			elif material is BaseMaterial3D and (material as BaseMaterial3D).emission_enabled and not KEEP.has((material as BaseMaterial3D).resource_name):
				_glows.append(material)
				_glow_base.append((material as BaseMaterial3D).emission_energy_multiplier)
	_env = environment
	if _env != null:
		_env_base = [_env.ambient_light_color, _env.ambient_light_energy, _env.background_color]


func _add_screen(material: ShaderMaterial) -> void:
	var shader := material.shader
	if shader == null:
		return
	var param: StringName = &""
	if shader.resource_path == LED_SHADER:
		param = &"brightness"
	elif shader.code.contains("uniform float power") and shader.code.contains("screen_texture"):
		param = &"power"
	elif shader.code.contains("uniform float house_light"):
		param = &"house_light"
	if param.is_empty():
		return
	var value: Variant = material.get_shader_parameter(param)
	_screens.append(material)
	_screen_param.append(param)
	_screen_base.append(float(value) if value != null else float(RenderingServer.shader_get_parameter_default(shader.get_rid(), param)))


## 불 세기(0 = 꺼짐, 1 = 평소). 같은 값이면 아무것도 하지 않는다.
func set_level(level: float) -> void:
	if not active or is_equal_approx(level, _level):
		return
	_level = level
	for i in range(_lights.size()):
		if is_instance_valid(_lights[i]):
			_lights[i].light_energy = _light_base[i] * level
	for i in range(_glows.size()):
		_glows[i].emission_energy_multiplier = _glow_base[i] * level
	for i in range(_screens.size()):
		var glow: float = HOUSE_STANDBY + (1.0 - HOUSE_STANDBY) * level if _screen_param[i] == &"house_light" else 0.0
		_screens[i].set_shader_parameter(_screen_param[i], _screen_base[i] * glow)
	# 글자는 색(modulate)이 아니라 투명도로 낮춘다 — 색을 바꾸면 글자 메시를 새로 만들어, 깜빡일 때마다 36개 × 2~3ms 로 화면이 멈췄다(2026-12-19 측정 최대 103ms).
	var ink: float = LABEL_STANDBY + (1.0 - LABEL_STANDBY) * level
	for i in range(_labels.size()):
		if is_instance_valid(_labels[i]):
			_labels[i].transparency = 1.0 - (1.0 - _label_base[i]) * ink
	if _env != null:
		var night: float = 1.0 - level
		_env.ambient_light_color = (_env_base[0] as Color).lerp(NIGHT_AMBIENT, night)
		_env.ambient_light_energy = lerpf(float(_env_base[1]), NIGHT_AMBIENT_ENERGY, night)
		_env.background_color = (_env_base[2] as Color).darkened(0.7 * night)


## 적어 둔 값으로 되돌리고 목록을 비운다.
func end() -> void:
	if not active:
		return
	set_level(1.0)
	# 점수 화면은 여기서 켜진다.
	for i in range(_screens.size()):
		_screens[i].set_shader_parameter(_screen_param[i], _screen_base[i])
	if _env != null:
		_env.ambient_light_color = _env_base[0]
		_env.ambient_light_energy = _env_base[1]
		_env.background_color = _env_base[2]
	active = false
	_lights.clear()
	_light_base.clear()
	_glows.clear()
	_glow_base.clear()
	_screens.clear()
	_screen_param.clear()
	_screen_base.clear()
	_labels.clear()
	_label_base.clear()
	_env = null
	_env_base.clear()
