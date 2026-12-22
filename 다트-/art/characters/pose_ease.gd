extends RefCounted
## [자세 이어 주기 — 2026-12-20] 디자인 담당 소유. class_name 을 만들지 않는다 — preload 로 부른다.
##
## 몸짓이 끊기거나 바뀌는 순간(던지기 시작 · 손짓이 손짓을 끊을 때 · 소품을 집거나 던질 때 …) 팔이 한 프레임에 13~50cm 튀었다.
## 새 자세가 어떤 모양이든, 마지막으로 보인 자세와의 차이만 기억해 두었다가 짧은 시간에 0 으로 줄인다.
##   soften(초) 를 부르면 다음 프레임의 첫 자세 = 지난 프레임에 보인 자세가 되고, 그 뒤로 새 자세에 부드럽게 겹친다.
## CharacterPoseLayer 가 팔 자세까지 다 정한 뒤, 손에 든 물건을 놓기 전에 apply() 를 부른다 → 물건도 손을 따라간다.

const BONES: PackedStringArray = ["hips", "spine", "chest", "neck", "head",
	"clavicle.L", "upper_arm.L", "forearm.L", "hand.L", "clavicle.R", "upper_arm.R", "forearm.R", "hand.R",
	"thigh.L", "shin.L", "foot.L", "thigh.R", "shin.R", "foot.R"]

var _rig: Skeleton3D
var _bones := PackedInt32Array()
var _hips: int
var _legs_from: int = 0
## 팔 뼈인가. 팔이 제 축 둘레로 도는 것은 arm_twist.gd 가 따로 부드럽게 하므로 여기서는 뻗은 쪽만 본다
## (손바닥이 뒤집힌 것을 튄 것으로 보고 온몸을 늦추면 딛은 발까지 끌렸다).
var _is_arm := PackedByteArray()
## 지난 프레임에 보인 자세(뼈 회전 · 골반 자리). 비어 있으면 아직 모른다.
var _shown: Array[Quaternion] = []
var _shown_hips := Vector3.ZERO
## 새 자세에 곱할 차이.
var _gap: Array[Quaternion] = []
var _gap_hips := Vector3.ZERO
var _time: float = 0.0
var _span: float = 0.0
var _asked: float = 0.0
## [마지막 그물] 아무도 부르지 않았는데 뼈가 이보다 빨리(라디안/초) 돌면 튄 것으로 보고 CATCH_SECONDS 동안 이어 준다.
## (던지기 · 태클처럼 원래 빠른 몸짓은 quick 을 켜서 뺀다. 이어 주는 중에는 두 배로 크게 튈 때만 다시 건다 — 빠른 몸짓이 멈춰 보이지 않게.)
const CATCH_SPEED: float = 17.0
const CATCH_SECONDS: float = 0.12
## 빨리 걷는 다리는 원래 이만큼 더 빨리 돈다(걸음까지 이어 주면 발이 미끄러진다).
const LEG_SLACK: float = 2.2
var quick: bool = false
## 발을 바닥에 못 박는 걸음(step_feet.gd)이 다리를 맡고 있다 → 골반과 다리는 이어 주지 않는다(늦추면 딛은 발이 끌린다).
var grounded: bool = false
var _raw: Array[Quaternion] = []
## hold_shown() 이 덮기 전의 원래 자세(release_shown 이 돌려놓는다).
var _kept: Array[Transform3D] = []


func _init(rig: Skeleton3D) -> void:
	_rig = rig
	for bone_name: String in BONES:
		var bone: int = rig.find_bone(bone_name)
		if bone < 0:
			continue
		if bone_name == "thigh.L":
			_legs_from = _bones.size()
		_bones.append(bone)
		_is_arm.append(int(bone_name.contains("arm") or bone_name.begins_with("hand")))
	_hips = rig.find_bone("hips")
	_gap.resize(_bones.size())


## 다음 프레임부터 seconds 동안 지금 보이는 자세에서 새 자세로 이어 준다.
func soften(seconds: float) -> void:
	_asked = maxf(_asked, seconds)


## 기억을 버린다(래그돌에서 돌아올 때 — 마지막에 보인 자세가 이 층의 것이 아니다).
func forget() -> void:
	_shown.clear()
	_raw.clear()
	_span = 0.0
	_asked = 0.0


## 쓰러지기 직전: 뼈대를 마지막으로 보인 자세로 굳힌다. 물리 몸은 뼈대의 지금 자세에서 출발하는데, 그 자세는 팔 · 다리 덧칠을 하기 전이라
## 앉아 있다 맞으면 탁자에 얹은 두 손이 한 프레임에 21cm 튀었다.
func hold_shown() -> void:
	if _shown.size() != _bones.size() or not _kept.is_empty():
		return
	for index in range(_bones.size()):
		_kept.append(_rig.get_bone_pose(_bones[index]))
		_rig.set_bone_pose_rotation(_bones[index], _shown[index])
	_rig.set_bone_pose_position(_hips, _shown_hips)
	_rig.force_update_all_bone_transforms()


## 다시 애니메이션으로 돌아갈 때: 굳히기 전 자세로 돌려놓는다(클립이 건드리지 않는 뼈가 굳은 채 남지 않게).
func release_shown() -> void:
	for index in range(_kept.size()):
		_rig.set_bone_pose(_bones[index], _kept[index])
	_kept.clear()


func apply(delta: float) -> void:
	var known: bool = _shown.size() == _bones.size()
	if not known:
		_shown.resize(_bones.size())
		_raw.resize(_bones.size())
		_span = 0.0
	elif _asked <= 0.0 and not quick and _jumped(delta * (2.0 if _span > 0.0 else 1.0)):
		_asked = maxf(CATCH_SECONDS, _span - _time)
	if known and _asked > 0.0:
		for index in range(_bones.size()):
			_gap[index] = Quaternion.IDENTITY if grounded and _is_low(index) else (_shown[index] * _rig.get_bone_pose_rotation(_bones[index]).inverse()).normalized()
		_gap_hips = Vector3.ZERO if grounded else _shown_hips - _rig.get_bone_pose_position(_hips)
		_span = _asked
		_time = 0.0
	_asked = 0.0
	for index in range(_bones.size()):
		_raw[index] = _rig.get_bone_pose_rotation(_bones[index])
	if _span > 0.0:
		var left: float = 1.0 - smoothstep(0.0, 1.0, _time / _span)
		_time += delta
		if left <= 0.0:
			_span = 0.0
		else:
			for index in range(_bones.size()):
				_rig.set_bone_pose_rotation(_bones[index], Quaternion.IDENTITY.slerp(_gap[index], left) * _rig.get_bone_pose_rotation(_bones[index]))
			_rig.set_bone_pose_position(_hips, _rig.get_bone_pose_position(_hips) + _gap_hips * left)
	for index in range(_bones.size()):
		_shown[index] = _rig.get_bone_pose_rotation(_bones[index])
	_shown_hips = _rig.get_bone_pose_position(_hips)


func _is_low(index: int) -> bool:
	return index >= _legs_from or _bones[index] == _hips


func _jumped(delta: float) -> bool:
	var limit: float = CATCH_SPEED * maxf(delta, 0.004)
	for index in range(_bones.size()):
		if grounded and _is_low(index):
			continue
		var now: Quaternion = _rig.get_bone_pose_rotation(_bones[index])
		var turned: float = (_raw[index] * Vector3.UP).angle_to(now * Vector3.UP) if _is_arm[index] == 1 else _raw[index].angle_to(now)
		if turned > limit * (LEG_SLACK if index >= _legs_from else 1.0):
			return true
	return false
