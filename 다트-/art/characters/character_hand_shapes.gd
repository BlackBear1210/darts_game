extends RefCounted
## [손 모양] 새 손(마디마다 고리가 있는 사각형 짜임)의 쥔 손·편 손·그 사이 모양. 자료는 character_look_data.res 의 clean.arms 에 있다.
## 모양은 마디를 관절에서 실제로 굽혀 구워 두었다 → 게임은 고르기만 한다(점을 자루로 밀어 붙이지 않는다).
## class_name 을 만들지 않는다 — preload 로 부른다.

## character_looks.gd 가 자료를 읽은 뒤 넣어 준다(비어 있으면 새 손이 없는 것 → 예전 방식).
static var arms: Dictionary = {}
## 1인칭 블렌드 셰이프 순서. 앞 세 개는 예전과 같은 이름·자리, 뒤는 놓을 때 거치는 중간 모양, 맨 뒤는 가리키는 손.
const VIEW_SHAPES: Array[StringName] = [&"RightGrip", &"RightLarge", &"RightOpen", &"GripOpen1", &"GripOpen2", &"GripOpen3", &"LargeOpen1", &"LargeOpen2", &"LargeOpen3", &"RightPoint"]
const VIEW_KEYS: Array[String] = ["grip", "large", "open", "G1", "G2", "G3", "L1", "L2", "L3", "point"]
## 가리키는 손(VIEW_SHAPES 번호).
const POINT: int = 9
## 놓는 순서(VIEW_SHAPES 번호): 쥔 손 → 중간 셋 → 편 손.
const RELEASE: Array[int] = [0, 3, 4, 5, 2]
const RELEASE_LARGE: Array[int] = [1, 6, 7, 8, 2]
## 위 다섯 모양에 닿는 때(0~1): 놓자마자 빠르게 벌어지고 끝에서 천천히 펴진다.
const RELEASE_AT: Array[float] = [0.0, 0.16, 0.32, 0.5, 1.0]


## arrays 가 새 팔 면인가(정점 수로 알아본다).
static func fits(arrays: Array) -> bool:
	return not arms.is_empty() and (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == (arms.v as PackedVector3Array).size()


## 이름의 손 모양을 arrays(새 팔 면) 전체 크기로 돌려준다. 손이 아닌 정점은 그대로다.
## left = 오른손 모양을 좌우로 뒤집어 왼손에 넣는다(두 손은 점 순서까지 같은 거울이다).
static func shape(arrays: Array, key: String, left: bool = false) -> Array:
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	var points: PackedVector3Array = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var normals: PackedVector3Array = (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var range_of: PackedInt32Array = arms.hand
	var first: int = range_of[2] if key == "pinch" or left else range_of[0]
	var side := Vector3(-1.0 if left else 1.0, 1.0, 1.0)
	var v: PackedVector3Array = arms.shapes[key].v
	var n: PackedVector3Array = arms.shapes[key].n
	for i in range(v.size()):
		points[first + i] = v[i] * side
		normals[first + i] = n[i] * side
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_NORMAL] = normals
	return out


## 굽힌 팔 모양(side "R"·"L"): 이두·아래팔 근육·팔꿈치 뼈·접히는 살. arrays 는 새 팔 면(체형을 민 뒤라도 된다 — 차이만 더한다).
static func elbow(arrays: Array, side: String) -> Array:
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	var points: PackedVector3Array = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var normals: PackedVector3Array = (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var shape_of: Dictionary = arms.elbow[side]
	var first: int = shape_of.first
	var v: PackedVector3Array = shape_of.v
	var n: PackedVector3Array = shape_of.n
	for i in range(v.size()):
		points[first + i] += v[i]
		normals[first + i] = (normals[first + i] + n[i]).normalized()
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_NORMAL] = normals
	return out


## 셰이프가 없는 면에 넣는 "그대로" 셰이프.
static func same(arrays: Array) -> Array:
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	for slot: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT]:
		out[slot] = arrays[slot]
	return out


## 1인칭: opening 0 = 쥔 손 · 1 = 편 손. 가까운 두 모양만 섞는다(곧장 섞으면 손가락이 중간에 쭈그러든다).
static func view_weights(opening: float, large: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(VIEW_SHAPES.size())
	var keys: Array[int] = RELEASE_LARGE if large else RELEASE
	var at: float = clampf(opening, 0.0, 1.0)
	var low: int = 0
	while low < keys.size() - 2 and at >= RELEASE_AT[low + 1]:
		low += 1
	var mix: float = clampf(inverse_lerp(RELEASE_AT[low], RELEASE_AT[low + 1], at), 0.0, 1.0)
	out[keys[low]] = 1.0 - mix
	out[keys[low + 1]] = mix
	return out
