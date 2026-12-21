extends RefCounted
## Contact frames are expressed in the approved skin's hand space.
const Grip = preload("res://art/characters/approved_dart_grip.gd")
const HandShapes = preload("res://art/characters/character_hand_shapes.gd")
const Shoulders = preload("res://art/characters/character_shoulders.gd")
const HANDLE := Vector3(0.108, 0.016, 0)
const PINCH := Vector3(0.042718, 0.100762, 0.070292)
static var meshes := {}
var rig: Skeleton3D
var body: MeshInstance3D
var left_palm: Basis
var hand_l: int
var chest: int
var hand_r: int
var card := 0.0
## 카드 부채를 든 팔이 부채 자세를 지키는 정도. 카드 몸짓(card_motion.gd left_take)이 그 팔을 쓰는 동안 내려간다 — 부채는 손을 따라간다.
var card_arm := 1.0
var dart := 0.0
var mug := 0.0
var mug_frame := Transform3D.IDENTITY
## [2026-11-29 요청 ⑤ "병이나 오브젝트를 잡으면 손으로 잡는 효과"] 맥주잔에만 있던 손 뻗어 잡기(mug_frame·mug)를
## 모든 손 소품에 쓴다. 소품마다 다른 값 세 개 — LoungeWorld._process 가 매 프레임 넣는다(맥주잔은 기본값 그대로).
##   handle = 소품 자기 좌표에서 엄지·검지가 집는 점(맥주잔 = 손잡이 HANDLE).
##   wide = 큰 물건(공·인형·음식 상자) → 손가락을 덜 오므린 큰 쥐기(RightLarge 셰이프)와 그 손 가운데로 잡는다.
##   hold_up = 엄지가 향할 방향(뼈대 좌표). 병을 기울여 마실 때 손도 병과 같이 돌게 병 축을 넣는다. 맥주잔은 위(UP).
var handle := HANDLE
var wide := false
var hold_up := Vector3.UP
var fan: Node3D
var projectile: DartView
var large := false
## 큰 다트를 든 정도(0~1, CharacterMotion 이 부드럽게 올리고 내린다). 다트가 팔보다 길어 얼굴 옆에 두면 깃이 머리를 뚫는다
## → 창을 멘 것처럼 손을 몸 바깥 · 뒤로 옮겨 깃이 어깨 바깥을 지나가게 한다.
var haul := 0.0
const HAUL_AIM := Vector3(0.235, 0.035, 0.10)
const HAUL_CARRY := Vector3(0.17, 0.02, -0.02)
## 겨누는 팔인가(1) 들고 다니는 팔인가(0) — 위 두 자리를 섞는다.
var raised := 0.0
var pitch := 0.0
## 카드 몸짓이 다트 쥔 팔을 힘없이 늘어뜨린 정도(0~1, card_motion.gd limp). 다트가 앞을 보게 손을 돌리는 일을 그만큼 쉰다 —
## 아래로 늘어진 아래팔은 다트 축과 나란해져서, 손을 돌릴 축이 뒤집히고 팔이 안쪽으로 비틀렸다(2026-12-20 피드백).
var limp := 0.0
## 던진 뒤 손가락이 펴지는 정도(1 = 쥔 손, 0 = 편 손). CharacterMotion 이 넣는다.
var opening := 0.0
## 지금 빈손 마시기 자세를 넣고 있는가(CharacterMotion).
var bare := false
## 가리키기(2026-12-15 사용자 요청): 0 = 안 가리킴 → 1 = 다 뻗음, 가리키는 점(월드). CharacterMotion·PlayerView 가 넣는다.
var point := 0.0
var point_target := Vector3.ZERO
## 손등이 위, 엄지가 몸 안쪽(왼쪽)으로 눕게 손을 돌리는 각(도) — 사용자 확정 시안.
const POINT_ROLL: float = 90.0
## 팔이 막대처럼 꼿꼿하지 않게 팔꿈치를 굽히는 정도.
const POINT_BEND: float = 0.10
## 팔이 갈 수 있는 범위(라디안): 왼쪽 · 오른쪽 · 위아래. 의자에서 몸보다 멀리 돌아보거나 발밑을 볼 때 팔이 몸을 뚫거나 꼬이지 않게.
const POINT_LEFT: float = 0.9
const POINT_RIGHT: float = 1.7
const POINT_HEIGHT: float = 1.15

func _init(skeleton: Skeleton3D, model: Node3D):
	rig = skeleton
	body = model.find_child("Body", true, false)
	chest = rig.find_bone("chest")
	hand_l = rig.find_bone("hand.L")
	hand_r = rig.find_bone("hand.R")
	var r := rig.get_bone_global_rest(hand_r)
	var l := rig.get_bone_global_rest(hand_l)
	left_palm = l.basis.inverse() * Basis.from_scale(Vector3(-1,1,1)) * r.basis * Grip.PALM
	body.mesh = grip_mesh(body.mesh, body.skin, rig)

# ── 손가락 블렌드 셰이프(쥔 손 3가지)를 붙인 몸 메시 ──
# 2026-11-27(캐릭터 3안): 꾸미기 "캐릭터"(character_looks.gd)가 몸 메시를 갈아 끼울 때도 같은 변환을 써야 해서
# 원래 _init 안에 있던 코드를 아래 static 함수로 나눴다(결과는 예전과 같다). 무거운 정점 계산(grip_surfaces)은
# 노드·RenderingServer 를 건드리지 않아서 character_looks 가 타이틀 화면에서 일꾼 스레드로 미리 만든다.

## 변환한 메시에 붙이는 표시: 원래 메시(손가락 셰이프 없는 것).
const SOURCE_META := &"grip_source"

## 원본 메시의 변환본(meshes 캐시 — 원본마다 한 번만 만든다). 메인 스레드에서 부른다.
static func grip_mesh(source: ArrayMesh, skin: Skin, skeleton: Skeleton3D) -> ArrayMesh:
	var key := source.get_instance_id()
	if not meshes.has(key):
		var surfaces: Array = []
		for i in range(source.get_surface_count()):
			surfaces.append(source.surface_get_arrays(i))
		meshes[key] = assemble_grip(source, grip_surfaces(surfaces, skin, hand_rests(skeleton)))
	return meshes[key]

## 오른손·왼손 쉬는 자세와 왼손 손바닥 방향, 오른팔 [위팔, 아래팔] 원점 [r, l, left_palm, arm](뼈대에서 한 번 읽는다).
static func hand_rests(skeleton: Skeleton3D) -> Array:
	var r := skeleton.get_bone_global_rest(skeleton.find_bone("hand.R"))
	var l := skeleton.get_bone_global_rest(skeleton.find_bone("hand.L"))
	var arm: Array[Vector3] = [skeleton.get_bone_global_rest(skeleton.find_bone("upper_arm.R")).origin,
		skeleton.get_bone_global_rest(skeleton.find_bone("forearm.R")).origin]
	return [r, l, l.basis.inverse() * Basis.from_scale(Vector3(-1,1,1)) * r.basis * Grip.PALM, arm]

## 면 배열마다 [엄지 가중치를 고친 배열, 셰이프 4개]. 배열만 다룬다(스레드에서 불러도 된다). surfaces 원본은 바꾸지 않는다.
static func grip_surfaces(surfaces: Array, skin: Skin, rests: Array) -> Array:
	var out: Array = []
	for source: Array in surfaces:
		if HandShapes.fits(source):
			# 새 손: 관절에서 굽혀 구워 둔 모양을 쓴다(셰이프 순서는 같다).
			var baked: Array[Array] = [HandShapes.shape(source, "grip"), HandShapes.shape(source, "pinch"), HandShapes.shape(source, "large"),
				HandShapes.shape(source, "point"), HandShapes.elbow(source, "R"), HandShapes.elbow(source, "L")]
			out.append([source, baked])
			continue
		var a: Array = source.duplicate()
		Grip.bind_thumb(a,skin,rests[0])
		var shapes: Array[Array] = [Grip.surface_pose(a,skin,rests[0],false),
			Grip.surface_pose(a,skin,rests[1],false,&"hand.L",rests[2]),Grip.surface_pose(a,skin,rests[0],true),
			Grip.point_pose(a,skin,rests[0],rests[3])]
		if Shoulders.is_refit(a):
			shapes.append_array([Shoulders.bent_arm(a, 0), Shoulders.bent_arm(a, 1)])
		out.append([a, shapes])
	# 굽힌 팔 셰이프(ElbowR·ElbowL)는 팔 면에만 있다 — 다른 면은 같은 개수로 채운다(한 메시의 면은 셰이프 수가 같아야 한다).
	var most: int = 0
	for entry: Array in out:
		most = maxi(most, (entry[1] as Array).size())
	for entry: Array in out:
		while (entry[1] as Array).size() < most:
			(entry[1] as Array).append(HandShapes.same(entry[0]))
	return out

## grip_surfaces 결과로 메시를 붙인다(메인 스레드). 재질은 원본 것을 그대로 쓴다.
static func assemble_grip(source: ArrayMesh, grip: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for shape: String in (["RightGrip","LeftPinch","RightLarge","RightPoint","ElbowR","ElbowL"] as Array).slice(0, (grip[0][1] as Array).size()):
		mesh.add_blend_shape(shape)
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for i in range(grip.size()):
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,grip[i][0],grip[i][1],{},source.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		mesh.surface_set_material(i,source.surface_get_material(i))
	mesh.set_meta(SOURCE_META, source)
	return mesh

func enable_dart(model: Node3D, color: Color):
	projectile = preload("res://game/dart/dart.tscn").instantiate()
	model.add_child(projectile)
	projectile.paint(color)
	projectile.hide()

## 팔 자세(카드 부채 · 잔 · 다트 · 가리키기). 손에 든 물건은 자세 잇기(pose_ease.gd)가 끝난 뒤 place_items 가 손에 놓는다.
func pose_arms(layer: SkeletonModifier3D):
	var left := rig.get_bone_parent(hand_l)
	if card > 0.001:
		var chest_turn := (rig.get_bone_global_pose(chest).basis * rig.get_bone_global_rest(chest).basis.inverse()).orthonormalized()
		layer._aim(rig,rig.get_bone_parent(left),left,chest_turn*Vector3(-0.41,-1,-0.34),card*card_arm)
		layer._aim(rig,left,hand_l,chest_turn*Vector3(0.48,0.25,-0.66),card*card_arm)
		_roll_palm(left,hand_l,left_palm,Vector3.UP,card*card_arm)
	var right := rig.get_bone_parent(hand_r)
	if mug > 0.001:
		var target := rig.global_transform.affine_inverse() * (mug_frame * handle)
		# 큰 물건은 큰 다트 쥐기(주먹 가운데)로 잡는다 — 집는 점이 손바닥에서 조금 더 멀다.
		var pinch := Grip.barrel(true).origin if wide else Grip.PALM * PINCH
		var wrist := rig.get_bone_global_pose(hand_r).origin
		var contact := rig.get_bone_global_pose(hand_r)*pinch
		# Blend the contact point once. Correct the residual after rolling the forearm.
		var goal := contact.lerp(target,mug)
		for i in range(10):
			wrist += (goal-contact)*0.75
			_reach(layer,right,wrist,mug)
			_roll_palm(right,hand_r,Grip.PALM,hold_up,mug)
			contact = rig.get_bone_global_pose(hand_r)*pinch
			if goal.distance_squared_to(contact)<0.000001: break

	var big := _big()
	if haul > 0.001:
		var wrist := rig.get_bone_global_pose(hand_r).origin
		var grow := rig.get_bone_global_pose(right).origin.distance_to(wrist) / rig.get_bone_global_rest(right).origin.distance_to(rig.get_bone_global_rest(hand_r).origin)
		_reach(layer, right, wrist + HAUL_CARRY.lerp(HAUL_AIM, raised) * haul * grow, smoothstep(0.0, 0.3, haul))
	if dart > 0.001:
		var shaft := Basis(Vector3.RIGHT,pitch).z
		var grip := Grip.barrel(big)
		var dir := (rig.get_bone_global_pose(hand_r).origin-rig.get_bone_global_pose(right).origin).normalized()
		var axis := (shaft-dir*shaft.dot(dir)).normalized()
		var local_axis := grip.basis.z.slide(Vector3.UP).normalized()
		var turn := Basis(axis,dir,axis.cross(dir))*Basis(local_axis,Vector3.UP,local_axis.cross(Vector3.UP)).inverse()
		_orient(right,hand_r,turn,dart*(1.0-limp))
	if point > 0.001:
		_point(layer,right,smoothstep(0.0,1.0,point))

## 손에 든 물건과 손가락 모양.
func place_items():
	if card > 0.001 and is_instance_valid(fan):
		var chest_turn := (rig.get_bone_global_pose(chest).basis * rig.get_bone_global_rest(chest).basis.inverse()).orthonormalized()
		# A slight turn toward the holder keeps the tilted edge visible in profile.
		var basis := chest_turn * Basis(Vector3.UP, deg_to_rad(6.0)) * Basis(Vector3.RIGHT, deg_to_rad(-23.0))
		fan.global_transform = rig.global_transform * Transform3D(basis,rig.get_bone_global_pose(hand_l)*(left_palm*PINCH)-basis.y*0.066)
	var big := _big()
	if is_instance_valid(projectile):
		projectile.visible = dart > 0.01
		if projectile.visible:
			var size := projectile.body_size()
			var grip := rig.get_bone_global_pose(hand_r)
			if projectile.holds_card():
				grip *= Grip.card(DartView.CARD_SIZE*size)
				grip.basis = grip.basis.orthonormalized().scaled(Vector3.ONE*size)
			else:
				grip *= Grip.barrel(big)
				var level := Basis(Vector3.RIGHT,pitch)
				if limp > 0.001: level = Basis(level.get_rotation_quaternion().slerp(grip.basis.get_rotation_quaternion(),limp))
				grip.basis = level.scaled(Vector3.ONE*size)
			projectile.global_transform = rig.global_transform*grip.translated_local(Vector3(0,0,-projectile.grip_at()))
	# 쥔 손가락: 작은 손잡이·병목 = RightGrip(0) · 큰 물건(wide) = RightLarge(2). 다트는 예전 그대로.
	body.set_blend_shape_value(0,maxf(mug if not wide else 0.0,maxf(dart,opening) if not big else 0.0))
	body.set_blend_shape_value(1,card)
	body.set_blend_shape_value(2,maxf(mug if wide else 0.0,maxf(dart,opening) if big else 0.0))
	body.set_blend_shape_value(3,smoothstep(0.15,0.75,point))

## 카드를 든 손은 늘 작은 다트를 쥔 모양이다(엄지와 검지 끝으로 카드 귀퉁이를 집는다).
func _big() -> bool:
	return large and not (is_instance_valid(projectile) and projectile.holds_card())

## 오른팔을 point_target 쪽으로 뻗는다. 어깨에서 뻗고, 검지는 손목에서 그 점을 똑바로 본다.
func _point(layer: SkeletonModifier3D, fore: int, amount: float):
	var upper := rig.get_bone_parent(fore)
	var shoulder := rig.get_bone_global_pose(upper).origin
	var want := rig.global_transform.affine_inverse()*point_target-shoulder
	var yaw := clampf(atan2(want.x,-want.z),-POINT_LEFT,POINT_RIGHT)
	var height := clampf(atan2(want.y,Vector2(want.x,want.z).length()),-POINT_HEIGHT,POINT_HEIGHT)
	var dir := Vector3(sin(yaw)*cos(height),sin(height),-cos(yaw)*cos(height))
	var goal := shoulder+dir*want.length()
	var down := Vector3(0.5,-1,0).slide(dir).normalized()
	layer._aim(rig,upper,fore,dir+down*POINT_BEND,amount)
	layer._aim(rig,fore,hand_r,dir-down*POINT_BEND*0.6,amount)
	var finger := rig.get_bone_global_pose(hand_r).origin.direction_to(goal)
	var thumb := Vector3.UP.slide(finger).normalized().rotated(finger,-deg_to_rad(POINT_ROLL))
	_orient(fore,hand_r,Basis(thumb,finger,thumb.cross(finger))*Grip.PALM.inverse(),amount)

func _orient(fore: int, hand: int, target: Basis, amount: float):
	# Carry the roll on the forearm; preserve its longitudinal axis.
	var current := rig.get_bone_global_pose(fore).basis
	var twist := target * rig.get_bone_rest(hand).basis.inverse()
	var aligned := Basis(Quaternion(twist.y.normalized(),current.y.normalized()))*twist
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(fore)).basis
	rig.set_bone_pose_rotation(fore,rig.get_bone_pose_rotation(fore).slerp((parent.inverse()*aligned).orthonormalized().get_rotation_quaternion(),amount))
	var local := rig.get_bone_global_pose(fore).basis.inverse()*target
	rig.set_bone_pose_rotation(hand,rig.get_bone_pose_rotation(hand).slerp(local.orthonormalized().get_rotation_quaternion(),amount))

func _roll_palm(fore: int, hand: int, palm: Basis, up: Vector3, amount: float):
	var dir := (rig.get_bone_global_pose(hand).origin-rig.get_bone_global_pose(fore).origin).normalized()
	var thumb := up.slide(dir).normalized()
	if thumb.length_squared()<0.1: return
	_orient(fore,hand,Basis(thumb,dir,thumb.cross(dir)*signf(palm.determinant()))*palm.inverse(),amount)

func _reach(layer: SkeletonModifier3D, fore: int, target: Vector3, amount: float):
	var upper := rig.get_bone_parent(fore)
	var shoulder := rig.get_bone_global_pose(upper).origin
	var elbow := rig.get_bone_global_pose(fore).origin
	var a := shoulder.distance_to(elbow)
	var b := elbow.distance_to(rig.get_bone_global_pose(hand_r).origin)
	var axis := shoulder.direction_to(target)
	var d := clampf(shoulder.distance_to(target),absf(a-b)+0.001,a+b-0.001)
	var along := (a*a-b*b+d*d)/(2*d)
	var pole := Vector3(0.40,-1,0.3).slide(axis).normalized()
	layer._aim(rig,upper,fore,axis*along+pole*sqrt(maxf(0,a*a-along*along)),amount)
	layer._aim(rig,fore,hand_r,target-rig.get_bone_global_pose(fore).origin,amount)
