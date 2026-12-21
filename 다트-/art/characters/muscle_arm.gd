extends RefCounted
## [투척 힘 증가 — 2026-12-19 사용자 "다트 던지는 팔의 근육을 더 크고 울끈불끈하게, 어깨까지 커지게(근육맨)"] 디자인 담당 소유.
## class_name 을 만들지 않는다 — preload 로 부른다.
##
## [어떻게] 뼈를 키우면 아래팔 · 손까지 같이 커진다. 대신 **살이 뼈에 붙는 자리(Skin 의 bind)** 만 부풀린다 →
##   위팔 · 아래팔 살과 소매만 굵어지고 팔 길이 · 손 크기 · 쥔 다트 자리는 그대로다. 관절에서는 덜 부풀려 근육이 갈라져 보인다.
##   Skin 은 모든 사람이 같이 쓰는 자료라, 부풀리는 동안만 이 사람 몫을 따로 베껴 쓰고 끝나면 돌려놓는다.
## 3인칭 몸(player.gd)과 1인칭 팔(first_person_hand_view.gd)이 같이 쓴다.

const Joints = preload("res://art/characters/character_joints.gd")

## [2026-12-20 피드백 "팔을 더 크게"] 모두 1.35배쯤 더 키웠다.
## 뼈 → [앞뒤 배율, 옆 배율, 앞(이두)으로 미는 거리 m]. 이름은 오른팔(.R)만 쓴다.
const BULGE := {
	"clavicle": [1.75, 1.95, 0.0], "jx_sh_half": [2.75, 2.58, 0.017], "jx_sh_full": [3.75, 3.20, 0.034], "upper_arm": [3.75, 3.20, 0.034], "jx_elbow": [1.50, 1.42, 0.0],
	"jx_fore_a": [2.90, 2.65, 0.010], "jx_fore_b": [2.50, 2.35, 0.0], "forearm": [2.00, 1.92, 0.0], "jx_fore_c": [1.28, 1.28, 0.0],
}
## 내 화면(1인칭)에는 손목과 아래팔 끝만 보인다 → 그 자리를 더 키워야 굵어진 게 보인다.
const BULGE_NEAR := {"jx_fore_b": [3.30, 3.00, 0.0], "forearm": [2.95, 2.70, 0.0], "jx_fore_c": [1.95, 1.80, 0.0], "jx_wrist": [1.32, 1.26, 0.0]}
## 힘줄이 불끈거리는 박자(초당 라디안)와 폭.
const PUMP_SPEED: float = 7.5
const PUMP: float = 0.13

var amount: float = 0.0
var _rig: Skeleton3D
var _model: Node3D
var _table: Dictionary
var _clock: float = 0.0
## [메시, 원래 Skin, 내 Skin, 부풀릴 bind 목록([번호, 원래 자세, 부푼 배율, 미는 쪽])]
var _worn: Array[Array] = []


func _init(model: Node3D, rig: Skeleton3D, near: bool = false) -> void:
	_model = model
	_table = BULGE.merged(BULGE_NEAR, true) if near else BULGE
	_rig = rig


## 매 프레임. goal = 0~1(카드가 걸렸나). 변한 것이 있으면 true.
func flex(goal: float, delta: float, calm: bool = false) -> bool:
	if goal <= 0.0 and amount <= 0.0:
		return false
	_clock += delta
	# 두 번 힘주며 부풀고 천천히 가라앉는다.
	amount = move_toward(amount, goal, delta / (0.55 if goal > amount else 0.35))
	if amount <= 0.0:
		_tell_joints()
		_take_off()
		return true
	_put_on()
	_tell_joints()
	var swell: float = smoothstep(0.0, 1.0, amount) + sin(amount * PI * 2.0) * 0.12 * (1.0 - amount)
	if not calm:
		swell *= 1.0 + PUMP * maxf(0.0, sin(_clock * PUMP_SPEED)) * (0.6 + 0.4 * sin(_clock * 1.9))
	for entry: Array in _worn:
		if not is_instance_valid(entry[0]):
			continue
		var skin: Skin = entry[2]
		for bind: Array in entry[3]:
			var size: Vector3 = Vector3.ONE.lerp(bind[2], swell)
			skin.set_bind_pose(bind[0], Transform3D(Basis.from_scale(size), (bind[3] as Vector3) * swell) * (bind[1] as Transform3D))
	return true


## 옷을 갈아입으면 메시 · Skin 이 바뀐다 → 매번 지금 것과 비교한다.
func _put_on() -> void:
	for entry: Array in _worn:
		if not is_instance_valid(entry[0]) or (entry[0] as MeshInstance3D).skin != entry[2]:
			_take_off()
			break
	if not _worn.is_empty():
		return
	for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.skin == null or mesh.name in [&"Bottom_01", &"Shoes_01"]:
			continue
		var binds: Array = []
		for i in range(mesh.skin.get_bind_count()):
			var bone_name: String = str(mesh.skin.get_bind_name(i))
			if bone_name.is_empty():
				bone_name = _rig.get_bone_name(mesh.skin.get_bind_bone(i))
			if not bone_name.ends_with(".R") or not _table.has(bone_name.get_basename()):
				continue
			var spec: Array = _table[bone_name.get_basename()]
			# 굵기는 팔 길이(뼈의 y)에 수직인 두 방향으로만 는다. 앞뒤(모델 z)에 가까운 축이 이두 · 삼두 쪽이다.
			var bone: Basis = _rig.get_bone_global_rest(_rig.find_bone(bone_name)).basis.orthonormalized()
			var front: Vector3 = bone.inverse() * Vector3.FORWARD
			var deep: float = absf(front.x) / maxf(absf(front.x) + absf(front.z), 0.001)
			var size := Vector3(lerpf(spec[1], spec[0], deep), 1.0, lerpf(spec[0], spec[1], deep))
			if bone_name.begins_with("jx_elbow"):
				size = Vector3(spec[0], 1.0, spec[1])
			front.y = 0.0
			binds.append([i, mesh.skin.get_bind_pose(i), size, front.normalized() * float(spec[2])])
		if binds.is_empty():
			continue
		var own := mesh.skin.duplicate() as Skin
		_worn.append([mesh, mesh.skin, own, binds])
		mesh.skin = own


## 상의 어깨 보정(character_shoulders.gd)이 같이 부풀지 않게 부푼 정도를 알린다.
func _tell_joints() -> void:
	var joints: Node = _rig.get_node_or_null(Joints.NODE)
	if joints != null:
		joints.set("swell", amount)


func _take_off() -> void:
	for entry: Array in _worn:
		if is_instance_valid(entry[0]) and (entry[0] as MeshInstance3D).skin == entry[2]:
			(entry[0] as MeshInstance3D).skin = entry[1]
	_worn.clear()


func stop() -> void:
	amount = 0.0
	_tell_joints()
	_take_off()
