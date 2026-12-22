extends Node3D
## 마무리 무대의 배우 하나 = 선수의 보이는 몸을 빌려 온 것(PlayerView.lend_body). 새로 만들지 않으므로 화면이 멈추지 않는다.
## 진짜 자리와 판정은 PlayerView 에 그대로 남아 있다 → 화면마다 마음껏 날리고 눌러도 경기에는 아무 영향이 없다.
##
## 자세는 막이 pose 에 함수를 넣어 정한다: func(p: CardMotion.Pose) — 뼈 각도와 손 자리를 더하면 CardMotion 이 팔다리를 풀어 준다.

const CardMotion = preload("res://art/characters/card_motion.gd")
const NpcOutfit = preload("res://art/pub/npc_outfit.gd")
const Ragdoll = preload("res://art/characters/ragdoll.gd")
const StepFeet = preload("res://art/characters/step_feet.gd")
const StunStars = preload("res://game/card_round/fx/stun_stars.gd")
## 발바닥에서 몸 한가운데까지(m).
const MIDDLE: float = 0.92

var view: PlayerView
var motion: CharacterMotion
var rig: Skeleton3D
## 이번 프레임 자세. 비어 있으면 그냥 서 있다.
var pose := Callable()
## 오래 걷거나 뛰는 중(0 이 아니면). 걷기 클립은 몸이 실제로 가는 빠르기와 방향으로 돈다 — 숫자의 크기는 쓰지 않는다.
## 0 이면 딛는 발(step_feet.gd)이 걸음을 만든다: 막은 stand() 로 자리와 방향만 부드럽게 옮기면 된다.
var pace: float = 0.0
## 몸통이 부푼 정도(1 = 그대로). 머리 · 팔 · 다리 크기는 지킨다.
var puff: float = 1.0
## 머리만 따로 주는 크기. 몸을 눌러도(squash) 얼굴은 알아보게 남길 때 쓴다.
var head_size := Vector3.ONE
## 고개를 뒤로 더 젖히는 각도(라디안). 관절이 허락하는 것보다 더 젖힐 때만 쓴다(납작해져 천장을 보는 얼굴).
var head_back: float = 0.0
## 몸 모양(누르기 · 크기). 발바닥이 원점이다.
var shape := Transform3D.IDENTITY
var _model: Node3D
var _feet := StepFeet.new()
## 이번 프레임에 바닥에 서 있는가(stand) · 지난 프레임 자리.
var _upright: bool = false
var _was := Vector3.INF
## 걷는 중 실제 빠르기(최고 속도에 대한 비율).
var _ratio: float = 0.0
var _worn: Array[Node3D] = []
## 돌로 덮은 메시 → 원래 덮개 재질.
var _painted: Dictionary = {}
## 소품과 겹쳐서 잠깐 감춘 꾸미기(모자 · 안경 …).
var _put_away: Array[Node3D] = []


func borrow(from: PlayerView) -> void:
	view = from
	view.visible = true
	view.lend_body()
	_model = view._model
	motion = view._rig
	motion.card.director = _direct
	motion.card.finisher = _finish
	rig = _model.find_child("Skeleton3D", true, false) as Skeleton3D


func give_back() -> void:
	reset()
	if is_instance_valid(view):
		view.return_body()


## 막이 바뀔 때: 걸친 소품을 벗기고 처음 몸으로 돌린다.
func reset() -> void:
	# 스스로 사라진 것(어지러움 별)이 섞여 있을 수 있어 형을 적지 않는다.
	for item: Variant in _worn:
		if is_instance_valid(item): (item as Node3D).queue_free()
	_worn.clear()
	for item: Node3D in _put_away:
		if is_instance_valid(item): item.visible = true
	_put_away.clear()
	if is_instance_valid(motion):
		var grip: RefCounted = motion._layer.prop_grip
		grip.release(0)
		grip.release(1)
		grip.support_amount = 0.0
		grip.tray_amount = Vector2.ZERO
		# 막이 바뀌면 화면도 끊긴다: 앞 막의 자세를 이어 끌고 오지 않고 새 자세에서 바로 시작한다.
		motion._flow.reset()
		motion._joiner.forget()
		motion._layer.forget_arms()
	_feet.reset()
	_was = Vector3.INF
	_upright = false
	paint(null)
	pose = Callable()
	pace = 0.0
	puff = 1.0
	head_size = Vector3.ONE
	head_back = 0.0
	shape = Transform3D.IDENTITY
	if is_instance_valid(view):
		view.visible = true
		view.get_up()
		motion.stop_emote()


## 바닥에 세운다. turn = 바라보는 방향(0 = −Z, PI = 카메라 쪽).
func stand(at: Vector3, turn: float = PI) -> void:
	transform = Transform3D(Basis(Vector3.UP, turn), at)
	_upright = true


## 몸 한가운데를 at 에 두고 온몸을 돌린다(날아가기 · 눕기 · 거꾸로 박히기).
func hang(at: Vector3, turn: Basis, size: float = 1.0) -> void:
	transform = Transform3D(turn, at - turn * Vector3(0.0, MIDDLE * size, 0.0))
	_upright = false
	shape = Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)


## 위아래로 누르고 옆으로 퍼뜨린다(발바닥은 제자리).
func squash(height: float, width: float) -> void:
	shape = Transform3D(Basis.from_scale(Vector3(width, height, width)), Vector3.ZERO)


func step(delta: float) -> void:
	if limp():
		_feet.reset()
		_was = Vector3.INF
		return
	_model.global_transform = global_transform * shape
	var size: float = shape.basis.get_scale().y
	var speed: float = 0.0
	if pace > 0.0 and _was != Vector3.INF and delta > 0.0:
		var way: Vector3 = global_basis.inverse() * (global_position - _was) / delta
		speed = minf(Vector2(way.x, way.z).length() / maxf(size, 0.1), PlayerView.SPEED * 1.2)
		motion.move_direction = Vector2(way.x, way.z).normalized() if speed > 0.05 else Vector2(0.0, -1.0)
	_was = global_position
	_ratio = lerpf(_ratio, speed / PlayerView.SPEED, 1.0 - exp(-18.0 * delta)) if pace > 0.0 else 0.0
	# 눌린 몸 · 눕거나 뜬 몸은 발을 딛지 않는다.
	var even: bool = absf(shape.basis.get_scale().x / maxf(size, 0.01) - 1.0) < 0.3 and size > 0.15
	_feet.advance(delta, global_position, global_rotation.y, size, _upright and even and pace <= 0.0 and position.y < 0.03)
	motion.living.planted = _feet.weight > 0.5
	view.drive_lent_body(delta, _ratio)


## 뼈에 소품을 단다. 자리는 쉬는 자세의 몸 좌표(발밑 = 0, 정면 = −Z)로 적는다.
func wear(bone: String, item: Node3D, at: Transform3D = Transform3D.IDENTITY) -> void:
	NpcOutfit.on_bone(rig, bone).add_child(item)
	item.transform = at
	_worn.append(item)


## 손에 물건을 쥐여 준다(0 = 오른손 · 1 = 왼손). grasp = 물건 좌표에서 주먹이 감싸는 점 · axis = 주먹 구멍을 지나는 물건 축(엄지 쪽) ·
## wide = 굵은 것(큰 쥐기, 오른손만). 손가락 · 자리 · 손목은 character_prop_grip.gd hold 가 맞춘다 → 막은 손 자리와 엄지 쪽(turn_palm)만 정한다.
func hold(side: int, item: Node3D, grasp: Vector3, axis: Vector3 = Vector3.UP, wide: bool = false) -> void:
	_model.add_child(item)
	_worn.append(item)
	motion._layer.prop_grip.hold(side, item, grasp, axis, wide)


## 쥔 물건을 놓는다(던지기). 물건은 그 자리에 남는다.
func let_go(side: int) -> void:
	motion._layer.prop_grip.release(side)


## 다른 손으로 쥔 물건을 받친다. 매 프레임 부른다(amount 0 = 안 받침). at = 물건 좌표의 받칠 점 · palm = 손바닥이 볼 쪽(물건 좌표) ·
## tips = 손끝이 향할 쪽(몸 좌표, 정면 −Z).
func support(side: int, at: Vector3, palm: Vector3, tips: Vector3, amount: float) -> void:
	motion._layer.prop_grip.support(side, at, palm, tips, amount)


## 손바닥에 얹어 든다(쟁반 · 파이 접시). 매 프레임 부른다. face = 손바닥이 볼 쪽 · tips = 손끝이 향할 쪽(몸 좌표 오른손 값, 정면 −Z).
func tray(side: int, face: Vector3, tips: Vector3, amount: float) -> void:
	motion._layer.prop_grip.tray(side, face, tips, amount)


## 쥔 물건의 지금 자리(월드).
func held_at(side: int) -> Transform3D:
	return rig.global_transform * motion._layer.prop_grip.held_pose(side)


## 머리에 쓴 꾸미기를 이 막 동안만 감춘다(소품과 겹친다). kinds = "hat"(모자 · 머리띠) · "eyes"(안경) · "ears"(귀걸이 · 헤드폰).
func take_off(kinds: Array[String]) -> void:
	const NAMES: Dictionary = {"hat": ["_hat", "Hat", "Cap", "Beanie", "Headband"], "eyes": ["_eyes", "EyeWear"], "ears": ["EarWear"]}
	for item: Node in NpcOutfit.on_bone(rig, "head").get_children():
		for kind: String in kinds:
			if item is Node3D and item.visible and NAMES[kind].any(func(tail: String) -> bool: return String(item.name).ends_with(tail)):
				item.visible = false
				_put_away.append(item)


## 온몸을 재질 하나로 덮는다(동상). null = 되돌리기.
func paint(material: Material) -> void:
	for mesh: Variant in _painted:
		if is_instance_valid(mesh): (mesh as MeshInstance3D).material_override = _painted[mesh]
	_painted.clear()
	if material == null:
		return
	for mesh: MeshInstance3D in view.body_meshes():
		_painted[mesh] = mesh.material_override
		mesh.material_override = material


## 줄 끊긴 인형이 된다. push = 날아가는 방향과 세기(m/s).
func drop(push: Vector3) -> void:
	if not limp():
		_model.scale = Vector3.ONE
		view.fall(push)


func limp() -> bool:
	return view.fallen


## 쓰러진 몸의 한가운데(골반).
func center() -> Vector3:
	return view.fallen_center() if limp() else global_position + global_basis * Vector3(0.0, MIDDLE, 0.0)


## 머리 위에 별이 돈다. 높이를 바꾸려면 돌려준 노드의 position.y 를 옮긴다.
func stun(seconds: float) -> Node3D:
	var stars: Node3D = StunStars.new()
	stars.seconds = seconds
	add_child(stars)
	_worn.append(stars)
	return stars


func _direct(p: CardMotion.Pose) -> void:
	if pose.is_valid():
		pose.call(p)
	_feet.apply(p, _model.global_transform, Vector2.ONE)


## 뼈 배율: 등뼈를 키우고 목 · 어깨는 그만큼 되돌린다. 마디 사이는 늘리지 않아야 키가 아니라 배가 나온다.
func _finish(bones: Skeleton3D) -> void:
	var head: int = bones.find_bone("head")
	if head_size != Vector3.ONE:
		bones.set_bone_pose_scale(head, head_size)
	if head_back != 0.0:
		bones.set_bone_pose_rotation(head, bones.get_bone_pose_rotation(head) * Quaternion(bones.get_bone_global_rest(head).basis.inverse() * Vector3.RIGHT, head_back))
	if is_equal_approx(puff, 1.0):
		return
	bones.set_bone_pose_scale(bones.find_bone("spine"), Vector3.ONE * puff)
	var chest: int = bones.find_bone("chest")
	bones.set_bone_pose_position(chest, bones.get_bone_pose_position(chest) * lerpf(1.0, 1.0 / puff, 0.75))
	for part: Array in [["neck", 0.55], ["clavicle.L", 0.35], ["clavicle.R", 0.35]]:
		var bone: int = bones.find_bone(part[0])
		bones.set_bone_pose_scale(bone, Vector3.ONE / puff)
		bones.set_bone_pose_position(bone, bones.get_bone_pose_position(bone) * lerpf(1.0, 1.0 / puff, part[1]))
