extends SkeletonModifier3D
## 줄 끊긴 인형(래그돌) — 2026-11-15 사용자 요청.
## "맞는 순간 애니메이터를 끄고 래그돌을 켠다. 캡슐과 관절로 된 줄 끊긴 인형이 되고, 관절이 꺾이는 범위를 정하고,
##  다 쓰러지면 재운다."
##
## [구조]
##   Skeleton3D
##   ├─ CharacterPoseLayer      (팔·머리 몸짓 — 래그돌 동안은 CharacterMotion 이 끈다)
##   ├─ RagdollBodies            PhysicalBoneSimulator3D: 아래 조각(PhysicalBone3D)들의 물리 결과를 뼈 자세로 옮긴다
##   │   ├─ hips …               몸 조각 11개 = 캡슐 충돌 모양 + 부모 조각과 잇는 관절(PIECES 표)
##   └─ Ragdoll(이 노드)         쓰러진 자세를 기억했다가, 일어날 때 그 자세 → 일어나는 몸짓(rise_motion.gd)으로 부드럽게 섞는다
##
## [관절 한계(도)] 사람 몸이 꺾일 수 있는 만큼만 꺾이게 정했다(PIECES 표의 숫자).
##   허리(골반↔가슴) 원뿔 25 · 비틀기 20      목(가슴↔머리) 원뿔 40 · 비틀기 35
##   어깨 원뿔 85 · 비틀기 50                    팔꿈치 경첩 0~140(앞으로만 굽는다)
##   엉덩이 관절 원뿔 45 · 비틀기 25            무릎 경첩 0~82(뒤로만 굽는다)
##   [2026-12-22] 다리 한계는 자세 안전장치(character_pose_safety.gd _limit_local_turn 47도 · 85도)보다 조금 좁게 맞춘다. 물리가 더 접으면
##   화면에서 다리를 펴 보이느라 신발이 바닥에 파묻히고, 그만큼 온몸을 들어 올려 누운 몸이 최대 27cm 떠 보였다.
##   원뿔 = 기본 자세 방향에서 그 각도 안에서만 흔들린다. 경첩 = 한 축으로만, 한쪽으로만 굽는다(거꾸로 꺾이지 않는다).
##
## [재우기] 모든 조각의 속도가 SETTLE_* 아래로 SETTLE_HOLD 초 동안 이어지거나 SLEEP_AFTER 초가 지나면
##   물리 서버에 "잠들기"를 걸어 계산을 멈춘다(자세는 그대로 남는다). 일어날 때(stop) 물리를 끄고 애니메이션으로 돌아간다.
##
## [충돌] 조각은 물리 층 5(BODY_LAYER)에 있고 방(층 1 — 바닥·벽·가구)하고만 부딪힌다.
##   사람 캡슐(층 2)·다트 광선·소품 광선은 조각을 보지 않는다 → 쓰러진 몸이 다른 사람을 밀거나 판정을 막지 않는다.
##
## 보이기 전용이다: 화면마다 따로 계산한다(쓰러진 모양은 화면마다 조금 다를 수 있다). 누가 언제 쓰러지고 일어나는지는
## 방장이 정한다(GameView.knock_down). 화면 없는 서버에서는 만들지 않는다.
## class_name 을 쓰지 않는다(열린 편집기가 새 class_name 을 못 읽는 함정) — preload 로 부른다.

const BODY_LAYER: int = 16
const WORLD_MASK: int = 1
## 재우기 기준: 조각 속도(m/s)·회전 속도(rad/s)가 이보다 느린 채 SETTLE_HOLD 초가 지나면 재운다.
const SETTLE_LINEAR: float = 0.18
const SETTLE_ANGULAR: float = 1.0
const SETTLE_HOLD: float = 0.35
## 쓰러지기 시작하고 이 시간(초) 전에는 재우지 않는다(넘어지는 중에 잠깐 멈춘 순간을 "다 쓰러짐"으로 보지 않게).
const SETTLE_MIN_TIME: float = 0.6
## 이 시간(초)이 지나면 아직 꿈틀거려도 재운다(가구 모서리에 걸려 계속 떨리는 경우).
const SLEEP_AFTER: float = 3.0
## 일어날 때 쓰러진 자세 → 애니메이션 자세로 섞는 시간(초).
const GET_UP_BLEND: float = 0.45
## 굴러다니지 않게 하는 감쇠(공기 저항 같은 것). 숫자가 클수록 빨리 멈춘다.
const LINEAR_DAMP: float = 0.25
const ANGULAR_DAMP: float = 2.2
## 원뿔 관절: 관절 기준 X 축 = 뼈가 뻗는 방향(조각 기준 -Z). 이 축에서 벗어나는 각도가 "흔들림", 축 둘레가 "비틀기"다.
const CONE_FRAME := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))

## 몸 조각 표. [뼈, 캡슐 끝 뼈, 반지름 m, 질량 kg, 관절, 한계 A(도), 한계 B(도), 굽는 쪽(경첩만, 모델 기준)]
##   관절 "root" = 뿌리 조각(관절 없음) · "cone" = 원뿔(A = 흔들림, B = 비틀기) · "hinge" = 경첩(A = 펴는 쪽, B = 굽는 쪽 최대).
##   굽는 쪽: 팔꿈치는 앞(모델 정면 -Z)으로, 무릎은 뒤(+Z)로 굽는다.
const PIECES: Array = [
	["hips", "extra_Spine1", 0.13, 9.0, "root", 0.0, 0.0, Vector3.ZERO],
	["extra_Spine1", "neck", 0.14, 10.0, "cone", 25.0, 20.0, Vector3.ZERO],
	["head", "extra_HeadTop_End", 0.16, 4.0, "cone", 40.0, 35.0, Vector3.ZERO],
	["upper_arm.L", "forearm.L", 0.055, 1.6, "cone", 85.0, 50.0, Vector3.ZERO],
	["forearm.L", "hand.L", 0.048, 1.2, "hinge", 3.0, 140.0, Vector3(0, 0, -1)],
	["upper_arm.R", "forearm.R", 0.055, 1.6, "cone", 85.0, 50.0, Vector3.ZERO],
	["forearm.R", "hand.R", 0.048, 1.2, "hinge", 3.0, 140.0, Vector3(0, 0, -1)],
	["thigh.L", "shin.L", 0.075, 5.0, "cone", 45.0, 25.0, Vector3.ZERO],
	["shin.L", "foot.L", 0.06, 3.0, "hinge", 3.0, 82.0, Vector3(0, 0, 1)],
	["thigh.R", "shin.R", 0.075, 5.0, "cone", 45.0, 25.0, Vector3.ZERO],
	["shin.R", "foot.R", 0.06, 3.0, "hinge", 3.0, 82.0, Vector3(0, 0, 1)],
]

## [2026-12-20 지뢰] 천장까지 솟구치는 단계: 안 날아감 · 올라가는 중 · 천장에 쿵 붙음 · 떨어지는 중 · 바닥.
enum Flight { NONE, UP, CEILING, FALLING, LANDED }
## 솟구치며 도는 빠르기(rad/s — 천장에 닿을 때 배를 아래로 하고 납작 눕는다)와 천장에 붙어 있는 시간(초), 천장에 닿았다고 보는 골반 높이(천장에서 m).
const LAUNCH_SPIN: float = 4.6
const CEILING_HOLD: float = 0.42
const CEILING_NEAR: float = 0.40
## 공중에서 팔다리를 버둥거리는 빠르기(rad/s)와 세기(rad/s). 왼팔·오른다리가 같이, 오른팔·왼다리가 같이 움직인다.
const FLAIL_RATE: float = 17.0
const FLAIL_ARM: float = 13.0
const FLAIL_LEG: float = 8.0
var flight: Flight = Flight.NONE
var _ceiling: float = 0.0
var _hold_left: float = 0.0

## 지금 물리로 쓰러지는 중인가(재운 뒤에도 일어나기 전까지 true).
var simulating: bool = false
## 다 쓰러져서 재웠는가.
var asleep: bool = false

var _rig: Skeleton3D
var _simulator: PhysicalBoneSimulator3D
var _bodies: Array[PhysicalBone3D] = []
var _hips: PhysicalBone3D
var _age: float = 0.0
var _still: float = 0.0
## 쓰러진 자세(뼈마다 부모 기준 자세). 물리 중에 매 프레임 적어 두고, 일어날 때 여기서부터 섞는다.
var _fallen: Array[Transform3D] = []
## [2026-12-20] 쓰러진 골반 자리(월드). 예전에는 뿌리 기준 자세만 기억해서, 일어나며 뿌리가 쓰러진 자리로 옮겨 가면
## 몸이 1.8~2m 옆으로 순간이동했다 → 골반은 월드 자리로 기억해 그 자리에서 일어나게 한다.
var _fallen_hips := Transform3D.IDENTITY
## 일어나는 동안 지금 보이는 골반 자리(월드). 뼈대에 물으면 섞기 전 자세(서 있는 높이)를 답해서 카메라가 61cm 튄다.
var _risen_hips := Vector3.INF
var _hips_bone: int = -1
var _blend: float = 0.0
var _blend_seconds: float = GET_UP_BLEND
## 앉은 사람은 바닥에서 의자로 올라간다 — 그 사이 골반이 그리는 포물선 높이(m).
var _blend_hop: float = 0.0
## 자세 안전장치가 고친 만큼(뼈마다 회전 · 골반 자리). 한 프레임에 확 고치면 몸이 튀어서 FIX_FOLLOW 빠르기로 따라간다.
var _fix: Array[Quaternion] = []
var _fix_hips := Vector3.ZERO
const FIX_FOLLOW: float = 14.0
var _pieces: Array = []
var _pose_safety:RefCounted
var _self_collisions:bool=false


## model(리깅 캐릭터) 뼈대에 래그돌을 붙인다. 뼈대나 필요한 뼈가 없으면 null.
## 관절의 "0도"는 만드는 순간의 자세다 → 기본 자세(T자에 가까운 서 있는 자세)로 잠깐 되돌려 놓고 만든 뒤 원래 자세로 돌린다.
## (걷거나 앉은 자세에서 만들면 무릎이 굽은 채가 0도가 되어 한계가 틀어진다.)
static func attach(model: Node3D) -> Node:
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return null
	var rig := found[0] as Skeleton3D
	var pieces: Array = PIECES.duplicate(true)
	if bool(model.get_meta("approved_walk_sit", false)):
		# 승인22뼈대에서 실제 윗몸을 변형하는 것은 chest다. 호환용 extra_Spine1은 메시 가중치가 없다.
		for piece: Array in pieces:
			if piece[0] == "extra_Spine1": piece[0] = "chest"
			if piece[1] == "extra_Spine1": piece[1] = "chest"
		# 신발까지 물리 충돌 범위에 포함해 반대쪽 바짓단을 관통하지 않게 한다.
		for side:String in ["L","R"]:
			pieces.append(["foot."+side,"toe."+side,0.065,0.7,"cone",25.0,15.0,Vector3.ZERO])
	for piece: Array in pieces:
		if rig.find_bone(piece[0]) < 0 or rig.find_bone(piece[1]) < 0:
			return null
	var ragdoll: Node = load("res://art/characters/ragdoll.gd").new()
	ragdoll.name = "Ragdoll"
	ragdoll._pieces = pieces
	if bool(model.get_meta("approved_walk_sit",false)):
		ragdoll._self_collisions=true
		ragdoll._pose_safety=preload("res://art/characters/character_pose_safety.gd").new(rig,model,true)
	ragdoll._build(rig)
	return ragdoll


func _build(rig: Skeleton3D) -> void:
	_rig = rig
	var poses: Array[Transform3D] = []
	for bone in range(rig.get_bone_count()):
		poses.append(rig.get_bone_pose(bone))
	rig.reset_bone_poses()
	_simulator = PhysicalBoneSimulator3D.new()
	_simulator.name = "RagdollBodies"
	rig.add_child(_simulator)
	for piece: Array in _pieces:
		var body := _make_piece(piece)
		_simulator.add_child(body)
		_bodies.append(body)
		if str(piece[4]) == "root":
			_hips = body
	if _self_collisions:
		# 관절로 직접 이어진 이웃 조각만 충돌에서 제외한다.
		var bodies:Dictionary={}
		for body:PhysicalBone3D in _bodies:bodies[rig.find_bone(body.bone_name)]=body
		for bone:int in bodies:
			var parent:int=rig.get_bone_parent(bone)
			while parent>=0 and not bodies.has(parent):parent=rig.get_bone_parent(parent)
			if parent>=0:bodies[bone].add_collision_exception_with(bodies[parent])
	# 이 노드는 물리 뒤에 돈다(자식 순서) → 물리가 정한 자세를 읽어 기억할 수 있다.
	rig.add_child(self)
	for bone in range(rig.get_bone_count()):
		rig.set_bone_pose(bone, poses[bone])
	_fallen.resize(rig.get_bone_count())
	_fix.resize(rig.get_bone_count())
	_hips_bone = rig.find_bone("hips")


## 조각 하나: 뼈 가운데에 놓인 캡슐 + 뼈가 시작하는 곳의 관절. 조각의 -Z 가 뼈가 뻗는 방향이다(엔진의 물리 뼈대 만들기와 같은 규칙).
func _make_piece(piece: Array) -> PhysicalBone3D:
	var bone: int = _rig.find_bone(piece[0])
	var bone_rest: Transform3D = _rig.get_bone_global_rest(bone)
	var tail: Vector3 = bone_rest.affine_inverse() * _rig.get_bone_global_rest(_rig.find_bone(piece[1])).origin
	var half: float = tail.length() * 0.5
	var radius: float = piece[2]
	var up := Vector3.UP if absf(tail.normalized().dot(Vector3.UP)) < 0.99 else Vector3.BACK
	var frame := Basis.looking_at(tail, up)
	var body := PhysicalBone3D.new()
	body.name = str(piece[0]).replace(".", "_")
	body.bone_name = piece[0]
	body.body_offset = Transform3D(frame, frame * Vector3(0, 0, -half))
	body.mass = piece[3]
	body.friction = 0.9
	body.bounce = 0.0
	body.linear_damp = LINEAR_DAMP
	body.angular_damp = ANGULAR_DAMP
	body.can_sleep = true
	body.collision_layer = BODY_LAYER
	body.collision_mask = WORLD_MASK | BODY_LAYER if _self_collisions else WORLD_MASK
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = maxf(half * 2.0, radius * 2.0 + 0.02)
	shape.shape = capsule
	# 캡슐은 Y 로 길다 → 조각의 Z(뼈 방향)로 눕힌다.
	shape.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO)
	body.add_child(shape)
	var joint_at := Vector3(0, 0, half)
	match str(piece[4]):
		"cone":
			body.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			body.joint_offset = Transform3D(CONE_FRAME, joint_at)
			body.set("joint_constraints/swing_span", float(piece[5]))
			body.set("joint_constraints/twist_span", float(piece[6]))
		"hinge":
			body.joint_type = PhysicalBone3D.JOINT_TYPE_HINGE
			# 경첩 축(관절 기준 Z) = 뼈 방향 × 굽는 쪽. 모델 기준으로 구한 축을 조각 기준으로 옮긴다.
			var world_frame: Basis = bone_rest.basis * frame
			var along: Vector3 = (world_frame * Vector3(0, 0, -1)).normalized()
			var axis: Vector3 = along.cross(piece[7] as Vector3).normalized()
			var local_axis: Vector3 = (world_frame.inverse() * axis).normalized()
			var local_x := Vector3(0, 0, -1)
			body.joint_offset = Transform3D(Basis(local_x, local_axis.cross(local_x).normalized(), local_axis), joint_at)
			body.set("joint_constraints/angular_limit_enabled", true)
			# 굽는 쪽이 음수 각도다(물리 시험으로 확인한 엔진 부호 — 2026-11-15 쓰러뜨리기 시험에서 무릎·팔꿈치가 한쪽으로만 굽는 것을 확인).
			body.set("joint_constraints/angular_limit_lower", -float(piece[6]))
			body.set("joint_constraints/angular_limit_upper", float(piece[5]))
	return body


## [2026-12-12 태클] 이 높이(발밑에서 m)보다 아래를 맞으면 다리가 앞으로 쓸리며 윗몸은 뒤로 넘어간다(start 가 회전 방향을 뒤집는다).
## 예전에는 어디를 맞든 머리가 미는 쪽으로 도는 회전이라, 다리를 쓸어도 몸이 앞으로 비틀비틀 걸어가다 넘어졌다.
const SWEEP_HEIGHT: float = 0.5


## 쓰러지기 시작. push = 맞은 방향과 세기(m/s) — 온몸이 그 속도로 날아가며 줄이 끊긴다. at = 맞은 자리(가까운 조각이 더 세게 밀린다).
## 무릎 아래(SWEEP_HEIGHT 아래)를 맞으면 회전 방향을 뒤집는다.
func start(push: Vector3, at: Vector3 = Vector3.INF) -> void:
	_blend = 0.0
	_fix.fill(Quaternion.IDENTITY)
	_fix_hips = Vector3.ZERO
	_age = 0.0
	_still = 0.0
	flight = Flight.NONE
	asleep = false
	simulating = true
	active = true
	_fallen_hips = _rig.global_transform * _rig.get_bone_global_pose(_hips_bone)
	_simulator.physical_bones_start_simulation()
	var spin: float = -1.0 if at.is_finite() and at.y - _rig.global_position.y < SWEEP_HEIGHT else 1.0
	for body in _bodies:
		var near: float = 1.0
		if at.is_finite():
			near = clampf(1.6 - body.global_position.distance_to(at), 0.6, 1.5)
		body.linear_velocity = push * near
		# 조금씩 다른 회전을 줘서 나무토막처럼 통째로 넘어가지 않게 한다.
		body.angular_velocity = Vector3(push.z, 0, -push.x) * 0.6 * near * spin
	set_physics_process(true)


## 지뢰를 밟았다: 온몸이 같은 빠르기로 솟구치며 앞으로 재주를 넘는다. ceiling = 천장 높이(월드 y). 천장에 잠깐 붙었다 떨어진다.
func launch(push: Vector3, ceiling: float) -> void:
	start(push)
	flight = Flight.UP
	_ceiling = ceiling
	var spin: Vector3 = Vector3.UP.cross(Vector3(push.x, 0.0, push.z).normalized()) * LAUNCH_SPIN
	for body in _bodies:
		body.linear_velocity = push + spin.cross(body.global_position - _hips.global_position)
		body.angular_velocity = spin


## 공중에서 버둥버둥: 팔은 크게 휘젓고 다리는 헤엄치듯 찬다. 몸통의 회전은 건드리지 않는다.
func _flail() -> void:
	var left: PhysicalBone3D
	var right: PhysicalBone3D
	for body in _bodies:
		if body.bone_name == "thigh.L": left = body
		elif body.bone_name == "thigh.R": right = body
	if left == null or right == null: return
	var side: Vector3 = (right.global_position - left.global_position).normalized()
	for body in _bodies:
		var bone: String = body.bone_name
		var strong: float = FLAIL_ARM if bone.begins_with("upper_arm") else FLAIL_LEG if bone.begins_with("thigh") else 0.0
		if strong == 0.0: continue
		var turn: float = 0.0 if bone in ["upper_arm.L", "thigh.R"] else PI
		var want: Vector3 = _hips.angular_velocity + side * strong * sin(_age * FLAIL_RATE + turn)
		body.angular_velocity = body.angular_velocity.lerp(want, 0.4)


func _fly(delta: float) -> void:
	var height: float = _hips.global_position.y
	if flight == Flight.UP or flight == Flight.FALLING: _flail()
	match flight:
		Flight.UP:
			if height > _ceiling - CEILING_NEAR:
				flight = Flight.CEILING
				_hold_left = CEILING_HOLD
				_float(0.0, Vector3.UP * 0.6)
			elif _age > 0.25 and _hips.linear_velocity.y < 0.4:
				flight = Flight.FALLING
		Flight.CEILING:
			_still = 0.0
			_hold_left -= delta
			if _hold_left <= 0.0:
				flight = Flight.FALLING
				_float(1.0, Vector3.DOWN * 0.3)
		Flight.FALLING:
			if height < 0.45 or (_age > 1.2 and absf(_hips.linear_velocity.y) < 0.3):
				flight = Flight.LANDED


## 온몸을 같은 빠르기로 맞추고 무게를 켜거나(1) 끈다(0).
func _float(weight: float, velocity: Vector3) -> void:
	for body in _bodies:
		body.gravity_scale = weight
		body.linear_velocity = velocity
		body.angular_velocity = Vector3.ZERO


## 일어난다: 물리를 끄고, 쓰러진 자세에서 애니메이션 자세로 seconds 초 동안 섞는다. hop = 그 사이 골반이 떠오르는 높이(m).
func stop(seconds: float = GET_UP_BLEND, hop: float = 0.0) -> void:
	if not simulating:
		return
	simulating = false
	asleep = false
	if flight == Flight.CEILING: _float(1.0, Vector3.ZERO)
	flight = Flight.NONE
	_simulator.physical_bones_stop_simulation()
	_blend = 1.0
	_blend_seconds = maxf(seconds, 0.05)
	_blend_hop = hop
	_risen_hips = _fallen_hips.origin
	set_physics_process(false)


## 쓰러진 몸의 가운데(골반) 위치 — 카메라가 따라갈 곳.
func center() -> Vector3:
	if simulating:
		return _fallen_hips.origin
	if _risen_hips.is_finite():
		return _risen_hips
	return _rig.global_position + Vector3.UP * 0.9


func _ready() -> void:
	set_physics_process(false)


## 다 쓰러졌는지 보고 재운다.
func _physics_process(delta: float) -> void:
	if not simulating or asleep:
		return
	_age += delta
	if flight != Flight.NONE: _fly(delta)
	var moving: bool = false
	for body in _bodies:
		if body.linear_velocity.length() > SETTLE_LINEAR or body.angular_velocity.length() > SETTLE_ANGULAR:
			moving = true
			break
	_still = 0.0 if moving else _still + delta
	if (_age >= SETTLE_MIN_TIME and _still >= SETTLE_HOLD) or _age >= SLEEP_AFTER:
		sleep()


## 조각을 모두 재운다: 속도를 0 으로 하고 물리 서버에 잠들기를 건다(깨우는 힘이 올 때까지 계산하지 않는다).
func sleep() -> void:
	asleep = true
	for body in _bodies:
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		PhysicsServer3D.body_set_state(body.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, true)


## 뼈 자세 고치기(매 프레임, 물리 뒤). 쓰러지는 중 = 지금 자세를 기억만 한다. 일어나는 중 = 기억한 자세에서 애니메이션으로 섞는다.
func _process_modification() -> void:
	if _rig == null:
		return
	if simulating:
		if _pose_safety != null: _keep_safe(get_process_delta_time())
		for bone in range(_fallen.size()):
			_fallen[bone] = _rig.get_bone_pose(bone)
		_fallen_hips = _rig.global_transform * _rig.get_bone_global_pose(_hips_bone)
		return
	if _blend <= 0.0:
		if _risen_hips.is_finite():
			_risen_hips = _rig.global_transform * _rig.get_bone_global_pose(_hips_bone).origin
		return
	_blend = maxf(0.0, _blend - get_process_delta_time() / _blend_seconds)
	# 끝으로 갈수록 천천히(벌떡 일어나다 멈춘다).
	var weight: float = _blend * _blend * (3.0 - 2.0 * _blend)
	var above: int = _rig.get_bone_parent(_hips_bone)
	for bone in range(_fallen.size()):
		if bone == _hips_bone or bone == above:
			continue
		var target: Transform3D = _rig.get_bone_pose(bone)
		_rig.set_bone_pose(bone, target.interpolate_with(_fallen[bone], weight))
	# 골반: 월드에 기억해 둔 쓰러진 자리 → 지금 서는 자리.
	var stand: Transform3D = _rig.get_bone_global_pose(_hips_bone)
	var lying: Transform3D = _rig.global_transform.affine_inverse() * _fallen_hips
	var turn: Quaternion = stand.basis.get_rotation_quaternion().slerp(lying.basis.orthonormalized().get_rotation_quaternion(), weight)
	var at: Vector3 = stand.origin.lerp(lying.origin, weight)
	if _blend_hop > 0.0:
		at.y += _blend_hop * 4.0 * weight * (1.0 - weight)
	else:
		# 윗몸을 먼저 일으키고 엉덩이는 나중에 든다(같이 들면 누운 몸이 널빤지처럼 떠오른다).
		at.y = lerpf(lying.origin.y, stand.origin.y, (1.0 - weight) * (1.0 - weight))
	_rig.set_bone_global_pose(_hips_bone, Transform3D(Basis(turn), at))
	if _pose_safety != null: _pose_safety.lift_shoes_to_floor()
	_risen_hips = _rig.global_transform * _rig.get_bone_global_pose(_hips_bone).origin


## 자세 안전장치(옷 뚫림 · 바닥 뚫림)를 걸되, 고치는 양을 천천히 바꾼다. 물리가 정한 자세가 조금만 흔들려도
## 고치는 쪽이 뒤집히며 누운 정강이가 9~12cm 씩 움찔거렸다. 앉아 있다 쓰러질 때는 첫 프레임에 접힌 다리가 20cm 펴졌다.
func _keep_safe(delta: float) -> void:
	var raw: Array[Quaternion] = []
	raw.resize(_fix.size())
	for bone in range(raw.size()):
		raw[bone] = _rig.get_bone_pose_rotation(bone)
	var raw_hips: Vector3 = _rig.get_bone_global_pose(_hips_bone).origin
	_pose_safety.apply()
	var follow: float = 1.0 - exp(-FIX_FOLLOW * delta)
	for bone in range(raw.size()):
		var fixed: Quaternion = _rig.get_bone_pose_rotation(bone)
		if fixed.is_equal_approx(raw[bone]) and _fix[bone].is_equal_approx(Quaternion.IDENTITY):
			continue
		_fix[bone] = _fix[bone].slerp((fixed * raw[bone].inverse()).normalized(), follow)
		_rig.set_bone_pose_rotation(bone, (_fix[bone] * raw[bone]).normalized())
	var hips: Transform3D = _rig.get_bone_global_pose(_hips_bone)
	_fix_hips = _fix_hips.lerp(hips.origin - raw_hips, follow)
	hips.origin = raw_hips + _fix_hips
	_rig.set_bone_global_pose(_hips_bone, hips)
