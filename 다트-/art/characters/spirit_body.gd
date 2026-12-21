extends Node3D
## [빠져나온 혼 — 2026-12-20 피드백 "하얀 덩어리 대신 반투명한 캐릭터가 나오면 좋겠다"] 유체이탈 카드. 디자인 담당 소유.
## 그 사람과 똑같이 생긴 반투명한 몸이 축 처진 몸에서 빠져나와 뒤 위쪽에 둥둥 떠 있다. 다리는 아래로 갈수록 사라진다.
## 보이기만 한다. card_props.gd 의 ghost 가 만들고 매 프레임 float_on() 을 부른다. class_name 없이 preload 로 부른다.
##
## [무게] 메시 · 스킨 · 그림은 원래 것을 같이 쓰고 노드와 재질만 새로 만든다. 카드가 걸린 사람에게만 처음 한 번 만든다.
## [두 번 그리기] 반투명한 몸을 그냥 그리면 속에 있는 이와 옷 안쪽이 비친다 → 먼저 깊이만 찍고(HOLLOW) 그 위에 겉면만 칠한다(LOOK).

const Joints = preload("res://art/characters/character_joints.gd")
const Shoulders = preload("res://art/characters/character_shoulders.gd")

const HOLLOW := """
shader_type spatial;
render_mode unshaded, depth_draw_always, cull_back, shadows_disabled, fog_disabled;
uniform float foot = 0.0;
uniform float tall = 1.0;
varying float high;
void vertex() { high = ((MODEL_MATRIX * vec4(VERTEX, 1.0)).y - foot) / tall; }
void fragment() {
	if (high < 0.22) discard;
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
"""
const LOOK := """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D picture : source_color, hint_default_white;
uniform float painted = 0.0;
uniform float power = 1.0;
uniform float foot = 0.0;
uniform float tall = 1.0;
varying float high;
varying float lit;
void vertex() {
	high = ((MODEL_MATRIX * vec4(VERTEX, 1.0)).y - foot) / tall;
	lit = 0.62 + 0.30 * normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}
void fragment() {
	vec3 own = tint.rgb * texture(picture, UV).rgb * mix(vec3(1.0), COLOR.rgb, painted);
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	// 살색에 하늘색을 섞으면 하얗게 뜬다 → 밝기만 남겨 푸른 단색으로 옮기고 제 색은 조금만 비친다(눈 · 머리 · 옷 무늬가 읽힌다).
	float grey = dot(own, vec3(0.30, 0.59, 0.11));
	vec3 ghost = mix(vec3(0.010, 0.050, 0.115), vec3(0.33, 0.68, 0.92), smoothstep(0.0, 0.75, pow(grey, 0.75)));
	ALBEDO = mix(ghost, own, 0.22) * lit + vec3(0.16, 0.46, 0.70) * rim * 0.65;
	ALPHA = power * (0.62 + 0.30 * rim) * smoothstep(0.22, 0.85, high);
}
"""

## 몸에서 빠져나온 자리(몸 기준, m): 뒤 · 위 · 살짝 옆.
const PLACE := Vector3(-0.30, 0.46, 0.34)
static var _codes: Array[Shader] = []

var _rig: Skeleton3D
var _paints: Array[ShaderMaterial] = []
var _time: float = 0.0


## source = 그 사람의 뼈대. 보이는 몸 · 옷 · 꾸미기를 그대로 베낀다(카드 소품은 뺀다).
func copy(source: Skeleton3D) -> void:
	if _codes.is_empty():
		for code: String in [HOLLOW, LOOK]:
			var shader := Shader.new()
			shader.code = code
			_codes.append(shader)
	_rig = Skeleton3D.new()
	_rig.name = "SpiritRig"
	for bone in range(source.get_bone_count()):
		_rig.add_bone(source.get_bone_name(bone))
	for bone in range(source.get_bone_count()):
		_rig.set_bone_parent(bone, source.get_bone_parent(bone))
		_rig.set_bone_rest(bone, source.get_bone_rest(bone))
	_rig.reset_bone_poses()
	add_child(_rig)
	var body: MeshInstance3D
	var pants: MeshInstance3D
	var top: MeshInstance3D
	for node: Node in source.find_children("*", "MeshInstance3D", true, false):
		var from := node as MeshInstance3D
		if from.mesh == null or _is_prop(from, source):
			continue
		var holder: Node3D = _rig
		var at: Transform3D = Transform3D.IDENTITY
		if from.skin == null:
			# 뼈에 건 꾸미기: 같은 뼈에 같은 자리로 건다.
			var step: Node3D = from
			while step != null and step != source and not step is BoneAttachment3D:
				at = step.transform * at
				step = step.get_parent() as Node3D
			if not step is BoneAttachment3D:
				continue
			holder = _bone_holder((step as BoneAttachment3D).bone_name)
		var part := MeshInstance3D.new()
		part.mesh = from.mesh
		part.skin = from.skin
		part.transform = at
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(part)
		if from.skin != null:
			part.skeleton = NodePath("..")
		for surface in range(from.mesh.get_surface_count()):
			part.set_surface_override_material(surface, _paint(from.get_active_material(surface)))
		if from.name == &"Body": body = part
		if from.name == &"Top_01": top = part
		if String(from.name).begins_with("Bottom"): pants = part
	Joints.install(_rig, body)
	Joints.install_legs(_rig, pants)
	Shoulders.install(_rig, top)


## 카드 소품 · 손에 든 다트와 카드 · 숨긴 조각은 베끼지 않는다.
static func _is_prop(part: MeshInstance3D, source: Skeleton3D) -> bool:
	var step: Node = part
	while step != null and step != source:
		if String(step.name).begins_with("CardFx") or String(step.name).begins_with("Socket_") or (step is Node3D and not (step as Node3D).visible):
			return true
		step = step.get_parent()
	return false


func _bone_holder(bone: StringName) -> BoneAttachment3D:
	for child in _rig.get_children():
		if child is BoneAttachment3D and (child as BoneAttachment3D).bone_name == bone:
			return child
	var holder := BoneAttachment3D.new()
	_rig.add_child(holder)
	holder.bone_name = bone
	return holder


func _paint(own: Material) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = _codes[1]
	if own is BaseMaterial3D:
		look.set_shader_parameter("tint", (own as BaseMaterial3D).albedo_color)
		if (own as BaseMaterial3D).albedo_texture != null:
			look.set_shader_parameter("picture", (own as BaseMaterial3D).albedo_texture)
		look.set_shader_parameter("painted", 1.0 if (own as BaseMaterial3D).vertex_color_use_as_albedo else 0.0)
	var hollow := ShaderMaterial.new()
	hollow.shader = _codes[0]
	hollow.render_priority = -1
	hollow.next_pass = look
	_paints.append(look)
	_paints.append(hollow)
	return hollow


## 매 프레임. out = 빠져나온 정도(0 = 몸속, 1 = 다 나옴).
func float_on(out: float, delta: float) -> void:
	_time += delta
	var t: float = _time
	var bob: float = sin(t * 1.7)
	position = PLACE * out + Vector3(0.06 * sin(t * 0.9), 0.05 * bob, 0.0) * out
	rotation = Vector3(0.10 * out + 0.05 * bob, 0.22 * sin(t * 0.7), 0.07 * sin(t * 1.1))
	for paint in _paints:
		paint.set_shader_parameter("power", smoothstep(0.0, 0.7, out))
		paint.set_shader_parameter("foot", global_position.y)
		paint.set_shader_parameter("tall", global_basis.y.length())
	# 두 팔은 앞으로 늘어뜨리고 손목은 축 처진다. 고개는 제 몸을 내려다본다. 다리는 뒤로 흘린다.
	_turn("spine", Vector3.RIGHT, 0.10 + 0.04 * bob)
	_turn("chest", Vector3.RIGHT, -0.06 + 0.04 * bob)
	_turn("head", Vector3.RIGHT, -0.30 + 0.06 * sin(t * 1.3))
	for side: String in ["R", "L"]:
		var way: float = 1.0 if side == "R" else -1.0
		var wave: float = sin(t * 1.7 + way * 0.7)
		_turn("upper_arm." + side, Vector3.RIGHT, 1.18 + 0.10 * wave)
		_turn("forearm." + side, Vector3.RIGHT, 0.34 + 0.10 * wave)
		_turn("hand." + side, Vector3.RIGHT, -0.85 + 0.22 * wave)
		_turn("thigh." + side, Vector3.RIGHT, -0.20 + 0.12 * wave)
		_turn("shin." + side, Vector3.RIGHT, -0.45 - 0.10 * wave)


## 쉬는 자세에서 몸 기준 축으로 돌린다(부모부터 차례로 부른다).
func _turn(bone_name: String, axis: Vector3, angle: float) -> void:
	var bone: int = _rig.find_bone(bone_name)
	if bone < 0:
		return
	var parent: int = _rig.get_bone_parent(bone)
	var base: Basis = _rig.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var rest: Basis = _rig.get_bone_rest(bone).basis
	_rig.set_bone_pose_rotation(bone, (base.inverse() * Basis(axis, angle) * base * rest).orthonormalized().get_rotation_quaternion())
