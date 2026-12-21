extends RefCounted
## [어깨] 팔을 들어도 겨드랑이가 날개처럼 늘어나지 않게 한다(2026-12-21 사용자 "팔 모양이 이상해" → 시안 1).
##
## [왜] 상의 소매의 윗면은 위팔을 따라가는데 아랫면은 절반 넘게 몸통에 붙어 있었다 → 팔을 들면 소매 밑이 몸통까지 늘어졌다.
## [어떻게] ① 보조 뼈 둘을 쇄골에 단다: jx_sh_half(위팔이 도는 만큼의 반) → jx_sh_full(다 돌고, 비틀림은 조금만) → 위팔.
##   소매와 소맷단은 위팔 대신 jx_sh_full 에 붙는다 → 팔이 어깨에서 크게 돌아도 살만 안에서 돌고 옷은 조이지 않는다.
##   ② 뼈만으로 안 되는 겨드랑이 · 어깨 둥근 모양은 팔 방향마다 만들어 둔 보정(블렌드 셰이프)을 가까운 것끼리 섞는다.
##   팔을 내린 자세는 원래 상의 모양 그대로다. 옷의 정점 · 색 · 무늬 · 재질은 바꾸지 않는다.
## [기본 캐릭터 팔] 원래 팔(모양 · 손 · 그림 그대로)이 새 팔과 같은 팔꿈치 · 손목 보조 뼈를 쓰게 가중치만 바꾼다(refit_arm).
##   소매 끝에서 톱니처럼 잘린 살은 소매 속으로 이어 붙여 가린다.
## 원래 뼈의 자세는 읽기만 한다. 매 프레임 일은 character_joints.gd(ArmJoints)가 follow() 를 부른다 — 뼈 부품이 둘이면 서로 맨 뒤로 가려고 다툰다.
## class_name 을 만들지 않는다 — preload 로 부른다.

const ShoulderData = preload("res://art/characters/character_shoulder_data.gd")
const DATA_PATH := "res://art/characters/character_shoulder_data.res"
## 상의 스킨에 덧붙이는 순서(자료의 뼈 번호와 같은 순서라 바꾸지 않는다).
const BONES: Array[String] = ["jx_sh_half", "jx_sh_full"]
const SOURCE_META := &"shoulder_source"
## 위팔이 비틀릴 때 소매가 따라 도는 정도(라디안). sin 으로 재서 90도에서 가장 크고, 반 바퀴를 넘나들어도 튀지 않는다.
const SLEEVE_TWIST: float = 0.30
## 보정 하나가 미치는 각도 폭(라디안)과, 이보다 작으면 0 으로 치는 세기(GPU 가 그 모양을 건너뛴다).
const SPREAD: float = 0.85
const FAINT: float = 0.02
## 팔이 다 부풀면 보정도 그 배율만큼 커진다 → 이만큼만 쓴다(1 / muscle_arm.gd BULGE 의 위팔 배율쯤).
const SWOLLEN: float = 0.25

## 이보다 많이 위팔에 붙은 조각 정점 = 소맷단.
const CUFF_GRIP: float = 0.5

static var _data: ShoulderData
static var _meshes: Dictionary = {}
static var _skins: Dictionary = {}
## 방향 → 세기를 푸는 표(dirs 끼리의 거리 행렬의 역행렬, 줄마다 이어 붙임).
static var _solve := PackedFloat64Array()

var _rig: Skeleton3D
var _tops: Array[MeshInstance3D] = []
var _arms: Array[Dictionary] = []


static func data() -> ShoulderData:
	if _data == null and ResourceLoader.exists(DATA_PATH):
		_data = load(DATA_PATH) as ShoulderData
		_solve = _inverse(_data.dirs)
	return _data


## source 가 id 캐릭터(character_looks.gd 의 키)의 자료와 맞는 상의인가(정점 수로 알아본다).
static func fits_top(source: ArrayMesh, id: String) -> bool:
	return data() != null and _data.tops.has(id) and source.get_surface_count() == 1 and source.surface_get_array_len(0) == int(_data.tops[id].count)


## 뼈대에 보조 뼈를 넣고 상의 스킨을 바꾼다. 여러 번 불러도 한 번만 한다. 메시를 바꾸기 전에 부른다.
static func install(rig: Skeleton3D, top: MeshInstance3D) -> void:
	if data() == null or rig == null or top == null or top.skin == null or rig.find_bone("upper_arm.R") < 0:
		return
	_add_bones(rig)
	top.skin = _extended(top.skin, rig)
	# 고리 참조를 만들지 않게 여기서만 읽는다(character_joints.gd 도 이 파일을 쓴다).
	load("res://art/characters/character_joints.gd").attach_top(rig, top)


## 몸 스킨에 소매 뼈를 더한 스킨(소맷단 조각이 쓴다). 자료가 없으면 그대로.
static func cloth_skin(skin: Skin, rig: Skeleton3D) -> Skin:
	if data() == null or rig.find_bone("upper_arm.R") < 0:
		return skin
	_add_bones(rig)
	return _extended(skin, rig)


static func _add_bones(rig: Skeleton3D) -> void:
	for side: String in ["R", "L"]:
		var upper: int = rig.find_bone("upper_arm." + side)
		for key: String in BONES:
			if rig.find_bone(key + "." + side) >= 0:
				continue
			var bone: int = rig.add_bone(key + "." + side)
			rig.set_bone_parent(bone, rig.get_bone_parent(upper))
			rig.set_bone_rest(bone, rig.get_bone_rest(upper))
			rig.reset_bone_pose(bone)


static func _extended(skin: Skin, rig: Skeleton3D) -> Skin:
	for i in range(skin.get_bind_count()):
		if str(skin.get_bind_name(i)).begins_with(BONES[0]):
			return skin
	var key: String = skin.resource_path if skin.resource_path != "" else str(skin.get_instance_id())
	if not _skins.has(key):
		var copy := skin.duplicate() as Skin
		for side: String in ["R", "L"]:
			for name_: String in BONES:
				copy.add_named_bind(name_ + "." + side, rig.get_bone_global_rest(rig.find_bone(name_ + "." + side)).affine_inverse())
		_skins[key] = copy
	return _skins[key]


## source 상의에 새 가중치와 보정 모양을 넣은 메시(원본마다 한 번만 만든다). fits_top 인 것만 넘긴다.
static func fitted_top(source: ArrayMesh, id: String) -> ArrayMesh:
	if not is_fitted(source, id):
		keep_top(source, id, top_shapes(source.surface_get_arrays(0), id))
	return _meshes[_key(source, id)]


static func is_fitted(source: ArrayMesh, id: String) -> bool:
	return _meshes.has(_key(source, id))


## made(top_shapes 결과)로 메시를 붙여 둔다(메인 스레드).
static func keep_top(source: ArrayMesh, id: String, made: Array) -> void:
	_meshes[_key(source, id)] = _assemble_top(source, made)


static func _key(source: ArrayMesh, id: String) -> String:
	return "%s/%s" % [id, source.resource_path if source.resource_path != "" else str(source.get_instance_id())]


## [면 배열, 보정 모양들]. 배열만 다룬다(일꾼 스레드에서 불러도 된다. data() 는 미리 읽혀 있어야 한다).
static func top_shapes(arrays: Array, id: String) -> Array:
	var fit: Dictionary = _data.tops[id]
	arrays[Mesh.ARRAY_BONES] = fit.b
	arrays[Mesh.ARRAY_WEIGHTS] = fit.w
	var shapes: Array[Array] = []
	for part: Dictionary in fit.shapes:
		shapes.append(_shifted(arrays, part))
	return [arrays, shapes]


static func _assemble_top(source: ArrayMesh, made: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for k in range((made[1] as Array).size()):
		mesh.add_blend_shape("Shoulder%d" % k)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made[0], made[1])
	mesh.surface_set_material(0, source.surface_get_material(0))
	mesh.set_meta(SOURCE_META, source)
	return mesh


## 어깨를 달기 전의 메시(없으면 그대로).
static func source_of(mesh: ArrayMesh) -> ArrayMesh:
	return mesh.get_meta(SOURCE_META) if mesh != null and mesh.has_meta(SOURCE_META) else mesh


## arrays 에서 part 의 정점만 옮긴 블렌드 셰이프.
static func _shifted(arrays: Array, part: Dictionary) -> Array:
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	var points: PackedVector3Array = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var normals: PackedVector3Array = (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var which: PackedInt32Array = part.i
	var v: PackedVector3Array = part.v
	var n: PackedVector3Array = part.n
	for k in range(which.size()):
		var i: int = which[k]
		points[i] += v[k]
		normals[i] = (normals[i] + n[k]).normalized()
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
	return out


## 소맷단 조각의 [뼈, 가중치]: 위팔에 주로 붙은 정점은 소매 뼈만 따라가게 한다 → 새 소매 끝과 같이 움직인다(깃 · 주머니는 그대로).
static func cuff_weights(bones: PackedInt32Array, weights: PackedFloat32Array, binds: Dictionary) -> Array:
	if not binds.has(BONES[1] + ".R"):
		return [bones, weights]
	var out_bones := bones.duplicate()
	var out := weights.duplicate()
	var sleeve: Dictionary = {binds["upper_arm.R"]: binds[BONES[1] + ".R"], binds["upper_arm.L"]: binds[BONES[1] + ".L"]}
	for i in range(0, bones.size(), 4):
		for k in range(4):
			if weights[i + k] > CUFF_GRIP and sleeve.has(bones[i + k]):
				out_bones[i + k] = sleeve[bones[i + k]]
				for j in range(4):
					out[i + j] = 1.0 if j == k else 0.0
	return [out_bones, out]


# ─────────────────────────── 준 · 솜 · 온 팔 ───────────────────────────

## 새 팔(character_look_data.res 의 arms)의 [뼈, 가중치]. 비틀림이 팔꿈치에서 손목까지 고르게 나뉜다. 정점 수가 다르면 받은 것 그대로.
static func arm_weights(bones: PackedInt32Array, weights: PackedFloat32Array) -> Array:
	if data() == null or _data.looks_arm.is_empty() or (_data.looks_arm.b as PackedInt32Array).size() != bones.size():
		return [bones, weights]
	return [_data.looks_arm.b, _data.looks_arm.w]


# ─────────────────────────── 기본 캐릭터 팔 ───────────────────────────

## arrays 가 승인 모델의 원래 팔 면인가(정점 수로 알아본다).
static func fits_arm(arrays: Array) -> bool:
	return data() != null and not _data.arm.is_empty() and (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == int(_data.arm.count)


## 원래 팔 면이 보조 관절을 따라가게 바꾼 새 배열(보이는 모양 · 그림 그대로, 소매 속 살만 덧대고 오므린다).
static func refit_arm(arrays: Array) -> Array:
	var fit: Dictionary = _data.arm
	var out: Array = arrays.duplicate()
	var src: PackedInt32Array = fit.src
	for slot in range(Mesh.ARRAY_MAX):
		if out[slot] == null or slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
			continue
		var values: Variant = out[slot].duplicate()
		var stride: int = values.size() / int(fit.count)
		for i: int in src:
			for k in range(stride):
				values.append(values[i * stride + k])
		out[slot] = values
	var points: PackedVector3Array = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	for k in range(fit.tuck.size()):
		points[fit.tuck[k]] = fit.tuck_at[k]
	points.append_array(fit.extra)
	var index: PackedInt32Array = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
	index.append_array(fit.tri)
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_INDEX] = index
	out[Mesh.ARRAY_BONES] = (fit.b as PackedInt32Array).duplicate()
	out[Mesh.ARRAY_WEIGHTS] = (fit.w as PackedFloat32Array).duplicate()
	return out


static func is_refit(arrays: Array) -> bool:
	return data() != null and not _data.arm.is_empty() and (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == int(_data.arm.count) + (_data.arm.src as PackedInt32Array).size()


## 굽힌 팔 모양(which 0 = 오른팔 · 1 = 왼팔). arrays = refit_arm 결과.
static func bent_arm(arrays: Array, which: int) -> Array:
	return _shifted(arrays, _data.arm.elbow[which])


# ─────────────────────────── 매 프레임 ───────────────────────────

func _init(rig: Skeleton3D) -> void:
	_rig = rig
	for side: String in ["R", "L"]:
		var upper: int = rig.find_bone("upper_arm." + side)
		_arms.append({"upper": upper, "half": rig.find_bone("jx_sh_half." + side), "full": rig.find_bone("jx_sh_full." + side),
			"rest": rig.get_bone_rest(upper).basis.get_rotation_quaternion(),
			"to_model": rig.get_bone_global_rest(upper).basis.get_rotation_quaternion(),
			"axis": rig.get_bone_rest(rig.find_bone("forearm." + side)).origin.normalized(),
			"mirror": 1.0 if side == "R" else -1.0, "seen": Vector3.INF, "puff": 0.0})


func watch(top: MeshInstance3D) -> void:
	if not _tops.has(top):
		_tops.append(top)


## 위팔이 향한 쪽을 읽어 보조 뼈와 보정 모양을 맞춘다. swell = 오른팔이 부푼 정도(muscle_arm.gd, 0~1).
func follow(swell: float = 0.0) -> void:
	for index in range(_arms.size()):
		var arm: Dictionary = _arms[index]
		var rest: Quaternion = arm.rest
		var axis: Vector3 = arm.axis
		var turn: Quaternion = rest.inverse() * _rig.get_bone_pose_rotation(arm.upper)
		var aim: Vector3 = (turn * axis).normalized()
		var swing := Quaternion(axis, aim) if axis.dot(aim) > -0.9999 else turn.normalized()
		var at: Vector3 = _rig.get_bone_pose_position(arm.upper)
		_rig.set_bone_pose_position(arm.half, at)
		_rig.set_bone_pose_rotation(arm.half, (rest * Quaternion.IDENTITY.slerp(swing, 0.5)).normalized())
		_rig.set_bone_pose_position(arm.full, at)
		var twist: Quaternion = (swing.inverse() * turn).normalized()
		var spin: float = 2.0 * atan2(Vector3(twist.x, twist.y, twist.z).dot(axis), twist.w)
		_rig.set_bone_pose_rotation(arm.full, (rest * swing * Quaternion(axis, SLEEVE_TWIST * sin(spin))).normalized())
		var way: Vector3 = (arm.to_model as Quaternion) * aim
		way.x *= arm.mirror
		# 거의 안 움직였으면 세기를 다시 풀지 않는다.
		var puff: float = swell if index == 0 else 0.0
		if way.distance_squared_to(arm.seen) > 0.000004 or absf(puff - float(arm.puff)) > 0.002 or _changed():
			arm.seen = way
			arm.puff = puff
			_blend(index, mix(way), lerpf(1.0, SWOLLEN, puff))
	for top in _tops:
		if is_instance_valid(top):
			_last[top] = top.mesh


## 상의 → 지난 프레임에 본 메시(옷을 갈아입으면 세기를 다시 넣는다).
var _last: Dictionary = {}


func _changed() -> bool:
	for i in range(_tops.size() - 1, -1, -1):
		if not is_instance_valid(_tops[i]):
			_tops.remove_at(i)
			_last.clear()
		elif _last.get(_tops[i]) != _tops[i].mesh:
			return true
	return false


func _blend(which: int, weights: PackedFloat32Array, strength: float) -> void:
	var count: int = weights.size() - 1
	for top in _tops:
		if not is_instance_valid(top) or top.get_blend_shape_count() < count * 2:
			continue
		for k in range(count):
			var slot: int = which * count + k
			var value: float = weights[k + 1] * strength
			if not is_equal_approx(top.get_blend_shape_value(slot), value):
				top.set_blend_shape_value(slot, value)


## way 쪽으로 뻗은 팔에 쓸 보정 세기(0번 = 쉬는 자세). 합은 1 이다.
static func mix(way: Vector3) -> PackedFloat32Array:
	var dirs: PackedVector3Array = _data.dirs
	var count: int = dirs.size()
	var near := PackedFloat64Array()
	near.resize(count)
	for i in range(count):
		near[i] = _closeness(way, dirs[i])
	var out := PackedFloat32Array()
	out.resize(count)
	var sum: float = 0.0
	for i in range(count):
		var value: float = 0.0
		for j in range(count):
			value += _solve[i * count + j] * near[j]
		# 작은 값은 부드럽게 0 으로(뚝 끊으면 옷이 한 프레임 튄다).
		out[i] = clampf((value - FAINT) / (1.0 - FAINT), 0.0, 1.0)
		sum += out[i]
	for i in range(count):
		out[i] /= maxf(sum, 0.0001)
	return out


static func _closeness(a: Vector3, b: Vector3) -> float:
	return exp(-pow(a.angle_to(b) / SPREAD, 2.0))


## 방향끼리의 가까움 행렬의 역행렬(가우스 소거).
static func _inverse(dirs: PackedVector3Array) -> PackedFloat64Array:
	var n: int = dirs.size()
	var rows: Array[PackedFloat64Array] = []
	for i in range(n):
		var row := PackedFloat64Array()
		row.resize(n * 2)
		for j in range(n):
			row[j] = _closeness(dirs[i], dirs[j])
		row[n + i] = 1.0
		rows.append(row)
	for i in range(n):
		var best: int = i
		for r in range(i + 1, n):
			if absf(rows[r][i]) > absf(rows[best][i]):
				best = r
		var pivot: PackedFloat64Array = rows[best]
		rows[best] = rows[i]
		var scale: float = pivot[i]
		for c in range(n * 2):
			pivot[c] /= scale
		rows[i] = pivot
		for r in range(n):
			if r == i:
				continue
			var row: PackedFloat64Array = rows[r]
			var by: float = row[i]
			for c in range(n * 2):
				row[c] -= by * pivot[c]
			rows[r] = row
	var out := PackedFloat64Array()
	for i in range(n):
		out.append_array(rows[i].slice(n))
	return out
