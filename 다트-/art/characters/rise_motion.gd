extends RefCounted
## [쓰러졌다 일어나는 몸짓 — 2026-12-20] 디자인 담당 소유. class_name 을 만들지 않는다 — preload 로 부른다.
##
## [예전] 래그돌을 끄는 순간 몸이 맞은 자리로 1.8~2m 끌려가며 곧게 선 자세로 펴졌다(널빤지를 세우는 모양).
## [지금] 쓰러진 자리에서 일어난다. 앞 절반 = 쓰러진 자세 → 쪼그린 자세(ragdoll.gd 가 섞는다), 뒤 절반 = 쪼그렸다 → 서기(이 파일).
##   쪼그린 자세: 엉덩이를 낮추고 윗몸을 숙인 채 오른손은 바닥을 짚고 왼손은 무릎에. 오른발이 반 걸음 앞.
##   이어서 오른손도 무릎으로 올라와, 두 손으로 무릎을 밀며 일어선다.
##
## [좌표] 쉬는 자세 뼈대 공간(m) · 정면 −Z · 오른쪽 +X. 선 자세(Idle)의 발목을 그대로 밟고 서므로 끝에서 발이 미끄러지지 않는다.

const TackleMotion = preload("res://art/characters/tackle_motion.gd")
const Grip = preload("res://art/characters/approved_dart_grip.gd")

## 쪼그렸을 때 골반이 내려가고(y) 뒤로 빠지는(z) 양, 앞발 · 뒷발이 벌어지는 양(z).
const SQUAT := Vector3(0.0, -0.39, 0.12)
const STEP_FRONT: float = -0.13
const STEP_BACK: float = 0.07
## 윗몸을 앞으로 숙이는 각도(라디안): 골반 · 허리 · 가슴. 고개는 앞을 보려고 조금 든다.
const FOLD := Vector3(0.50, 0.33, 0.30)
const HEAD_UP: float = 0.52
## 바닥을 짚는 오른 손목 자리.
const FLOOR_HAND := Vector3(0.24, 0.10, -0.44)

## 쪼그린 정도(0 = 선 자세). CharacterPoseLayer 가 0 보다 크면 apply_bones 를 부른다.
var weight: float = 0.0

var _time: float = -1.0
var _span: float = 1.0
var _fold: float = 0.0
var _floor: float = 0.0
var _knee: float = 0.0
var _rig: Skeleton3D
var _bones: Dictionary = {}


func _init(rig: Skeleton3D) -> void:
	_rig = rig
	for bone_name: String in ["hips", "spine", "chest", "neck", "head"]:
		_bones[bone_name] = rig.find_bone(bone_name)
	for side: String in ["L", "R"]:
		for part: String in ["upper_arm", "forearm", "hand", "thigh", "shin", "foot"]:
			_bones["%s.%s" % [part, side]] = rig.find_bone("%s.%s" % [part, side])


func start(seconds: float) -> void:
	_span = maxf(seconds, 0.1)
	_time = 0.0
	advance(0.0)


func stop() -> void:
	_time = -1.0
	weight = 0.0


func active() -> bool:
	return _time >= 0.0


## 매 프레임(CharacterMotion.animate).
func advance(delta: float) -> void:
	if _time < 0.0:
		return
	_time += delta
	var u: float = _time / _span
	if u >= 1.0:
		stop()
		return
	weight = 1.0 - smoothstep(0.46, 0.96, u)
	# 윗몸은 엉덩이보다 조금 늦게 펴진다(다리로 먼저 밀고 허리를 편다).
	_fold = 1.0 - smoothstep(0.52, 1.0, u)
	_floor = 1.0 - smoothstep(0.44, 0.66, u)
	_knee = 1.0 - smoothstep(0.66, 0.98, u)


## 뼈 덧칠(CharacterPoseLayer._process_modification 이 자세 안전장치 전에 부른다).
func apply_bones(layer: SkeletonModifier3D) -> void:
	var feet: Dictionary = {}
	for side: String in ["R", "L"]:
		var hip: Vector3 = _rig.get_bone_global_pose(_bones["thigh." + side]).origin
		var knee: Vector3 = _rig.get_bone_global_pose(_bones["shin." + side]).origin
		var foot: Transform3D = _rig.get_bone_global_pose(_bones["foot." + side])
		feet[side] = [foot.origin, foot.basis.get_rotation_quaternion(), knee - hip.lerp(foot.origin, 0.5)]
	var hips: Transform3D = _rig.get_bone_global_pose(_bones.hips)
	hips.origin += SQUAT * weight
	_rig.set_bone_global_pose(_bones.hips, hips)
	layer._turn(_rig, _bones.hips, Vector3.RIGHT, -FOLD.x * _fold)
	layer._turn(_rig, _bones.spine, Vector3.RIGHT, -FOLD.y * _fold)
	layer._turn(_rig, _bones.chest, Vector3.RIGHT, -FOLD.z * _fold)
	layer._turn(_rig, _bones.head, Vector3.RIGHT, HEAD_UP * _fold)
	for side: String in ["R", "L"]:
		var out: float = 1.0 if side == "R" else -1.0
		var planted: Array = feet[side]
		# 벌렸던 발을 당겨 모을 때는 살짝 든다.
		var step := Vector3(0.0, 0.05 * sin(PI * weight), STEP_FRONT if side == "R" else STEP_BACK) * Vector3(1.0, 1.0, weight)
		var bent: Vector3 = (planted[2] as Vector3).normalized().lerp(Vector3(0.30 * out, 0.15, -1.0), weight)
		TackleMotion.bend(layer, _rig, _bones["thigh." + side], _bones["shin." + side], _bones["foot." + side], (planted[0] as Vector3) + step, bent, 1.0)
		var shin: Quaternion = _rig.get_bone_global_pose(_bones["shin." + side]).basis.get_rotation_quaternion()
		_rig.set_bone_pose_rotation(_bones["foot." + side], shin.inverse() * (planted[1] as Quaternion))
	if _knee < 0.001:
		return
	var grip: RefCounted = layer.prop_grip
	for side: String in ["R", "L"]:
		# 왼손에 카드 부채를 들고 있으면 그 손은 무릎을 짚지 않는다.
		if side == "L" and grip != null and grip.card > 0.5:
			continue
		var out: float = 1.0 if side == "R" else -1.0
		var low: float = _floor if side == "R" else 0.0
		var knee: Vector3 = _rig.get_bone_global_pose(_bones["shin." + side]).origin
		var hip: Vector3 = _rig.get_bone_global_pose(_bones["thigh." + side]).origin
		# 무릎 바로 위(허벅지 끝)를 손바닥으로 짚는다. 허벅지가 서면 손은 저절로 몸 옆으로 온다.
		var at: Vector3 = (knee.lerp(hip, 0.22) + Vector3(0.05 * out, 0.10, 0.02)).lerp(FLOOR_HAND, low)
		TackleMotion.bend(layer, _rig, _bones["upper_arm." + side], _bones["forearm." + side], _bones["hand." + side], at, Vector3(out, 0.15, 0.5), _knee)
		_lay_palm(grip, side, Vector3(-0.18 * out, lerpf(-0.45, 0.0, low), -1.0), _knee)


## 손바닥이 아래를 보고 손가락이 fingers 쪽을 향하게.
func _lay_palm(grip: RefCounted, side: String, fingers: Vector3, amount: float) -> void:
	if grip == null:
		return
	var forward: Vector3 = fingers.normalized()
	var thumb: Vector3 = Vector3(-1.0 if side == "R" else 1.0, 0.0, 0.0).slide(forward).normalized()
	var palm: Basis = Grip.PALM if side == "R" else grip.left_palm
	grip._orient(_bones["forearm." + side], _bones["hand." + side], Basis(thumb, forward, thumb.cross(forward) * signf(palm.determinant())) * palm.inverse(), amount)
