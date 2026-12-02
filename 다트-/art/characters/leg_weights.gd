extends RefCounted
## [바지 가중치] 바짓단 위쪽을 정강이에 붙인다(2026-12-02 사용자 지적 "무릎이 접히는 곳과 휘는 곳이 다르다"). 디자인 담당 소유.
## class_name 을 만들지 않는다 — preload 로 부른다.
##
## [왜] 승인 바지(Bottom_01)는 신발 윗선(≈0.136m)보다 10cm 넘게 위(≈0.25m)까지 발 뼈를 따라 움직이게 칠해져 있었다.
##   발목을 꺾으면 바지 아래 10cm 가 발과 함께 통째로 돌아 정강이 아래(≈0.22m)에 두 번째 꺾임이 생겼다.
## [어떻게] LOW 아래(신발 속 바짓단)는 그대로 발을 따라가고, LOW~HIGH 는 발 가중치를 정강이로 서서히 옮기고, HIGH 위는 전부 정강이.
##   만든 메시는 원본마다 한 번만 만든다(_cache). 한 번 옮긴 메시는 meta 로 표시해 다시 옮기지 않는다.

const LOW := 0.13
const HIGH := 0.18
## 이 높이 위는 발 가중치가 없으므로 보지 않는다.
const TOP := 0.4
const DONE_META := &"leg_weights_done"
const PART := "Bottom_01"

static var _cache: Dictionary = {}


## model 의 바지에 적용한다(외형을 바꿀 때마다 불러도 된다).
static func apply(model: Node3D) -> void:
	var pants := model.find_child(PART, true, false) as MeshInstance3D
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if pants == null or skeleton == null:
		return
	var fixed := fixed_mesh(pants.mesh as ArrayMesh, pants.skin, skeleton)
	if fixed != pants.mesh:
		pants.mesh = fixed


## source 의 바짓단 가중치를 옮긴 메시. 옮길 것이 없거나 이미 옮긴 메시면 source 그대로.
static func fixed_mesh(source: ArrayMesh, skin: Skin, skeleton: Skeleton3D) -> ArrayMesh:
	if source == null or skin == null or source.has_meta(DONE_META):
		return source
	var key := Vector2i(source.get_instance_id(), skin.get_instance_id())
	if _cache.has(key):
		return _cache[key]
	var roles := _bind_roles(skin, skeleton)
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = source.blend_shape_mode
	for i in source.get_blend_shape_count():
		mesh.add_blend_shape(source.get_blend_shape_name(i))
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		_move_weights(arrays, roles)
		var flags: int = source.surface_get_format(surface) & ~((1 << Mesh.ARRAY_FORMAT_CUSTOM_BASE) - 1)
		mesh.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays, source.surface_get_blend_shape_arrays(surface), {}, flags)
		mesh.surface_set_material(surface, source.surface_get_material(surface))
		mesh.surface_set_name(surface, source.surface_get_name(surface))
	for meta_name: StringName in source.get_meta_list():
		mesh.set_meta(meta_name, source.get_meta(meta_name))
	mesh.set_meta(DONE_META, true)
	_cache[key] = mesh
	return mesh


## 스킨 묶음 번호 → "foot"(발·발가락) 또는 "shin.L"/"shin.R" 의 정강이 묶음 번호.
static func _bind_roles(skin: Skin, skeleton: Skeleton3D) -> Dictionary:
	var roles := {"foot": {}, "shin.L": -1, "shin.R": -1}
	for bind in skin.get_bind_count():
		var bone_name: String = skin.get_bind_name(bind)
		if bone_name.is_empty() and skin.get_bind_bone(bind) >= 0:
			bone_name = skeleton.get_bone_name(skin.get_bind_bone(bind))
		if bone_name.begins_with("foot.") or bone_name.begins_with("toe."):
			roles.foot[bind] = true
		elif bone_name == "shin.L" or bone_name == "shin.R":
			roles[bone_name] = bind
	return roles


static func _move_weights(arrays: Array, roles: Dictionary) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if arrays[Mesh.ARRAY_BONES] == null or verts.is_empty():
		return
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per: int = bones.size() / verts.size()
	var feet: Dictionary = roles.foot
	for v in verts.size():
		var height: float = verts[v].y
		if height <= LOW or height >= TOP:
			continue
		var shin: int = roles["shin.L" if verts[v].x < 0.0 else "shin.R"]
		if shin < 0:
			continue
		var keep: float = clampf((HIGH - height) / (HIGH - LOW), 0.0, 1.0)
		var moved := 0.0
		for k in per:
			var index := v * per + k
			if feet.has(bones[index]) and weights[index] > 0.0:
				moved += weights[index] * (1.0 - keep)
				weights[index] *= keep
		if moved <= 0.0:
			continue
		# 정강이 칸이 있으면 거기에 더하고, 없으면 가장 가벼운 칸을 정강이로 바꾼다.
		var slot := -1
		var lightest := INF
		for k in per:
			var index := v * per + k
			if bones[index] == shin and weights[index] > 0.0:
				slot = k
				break
			if weights[index] < lightest:
				lightest = weights[index]
				slot = k
		var target := v * per + slot
		if bones[target] != shin:
			moved += weights[target]
			bones[target] = shin
			weights[target] = 0.0
		weights[target] += moved
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
