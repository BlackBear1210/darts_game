extends RefCounted
## Contact frames are expressed in the approved skin's hand space.
const Grip = preload("res://art/characters/approved_dart_grip.gd")
const HandShapes = preload("res://art/characters/character_hand_shapes.gd")
const FaceShapes = preload("res://art/characters/face_shapes.gd")
const Shoulders = preload("res://art/characters/character_shoulders.gd")
const HANDLE := Vector3(0.108, 0.016, 0)
const PINCH := Vector3(0.042718, 0.100762, 0.070292)
## 몸 메시에 붙는 블렌드 셰이프(번호 순서 — 바꾸지 않는다). 뒤의 넷은 힘 뺀 손 · 왼손 주먹 · 왼손 가리키기(2026-12-22).
const SHAPES: Array[String] = ["RightGrip","LeftPinch","RightLarge","RightPoint","ElbowR","ElbowL","RightSoft","LeftSoft","LeftGrip","LeftPoint"]
## 머리는 몸 메시 밖의 두 조각이다(2026-12-22): 표정에 안 움직이는 머리(셰이프 없음)와 얼굴(표정 셰이프 face_shapes.gd NAMES).
## 셰이프는 메시의 모든 정점마다 영상 메모리를 차지해서, 몸 하나에 다 두면 네 사람 경기에서 105 MB 가 늘었다.
## 조각 메시는 몸 메시의 메타에 있고 attach_pieces 가 몸 아래 자식(PIECES)으로 붙인다 — 몸을 숨기면 같이 숨는다.
const HEAD_META := &"head_piece"
const FACE_META := &"face_piece"
const PIECES: Array[StringName] = [&"BodyHead", &"BodyFace"]
## 아무것도 안 할 때 손가락이 오므린 정도(0 = 활짝 · 0.5 = 반쯤 · 1 = 주먹).
const RELAXED := 0.30
static var meshes := {}
var rig: Skeleton3D
var body: MeshInstance3D
## 얼굴 조각(attach_pieces)과 그것을 붙일 때의 몸 메시.
var _face: MeshInstance3D
var _face_of: Mesh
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
## 빈손의 손가락 [오른손, 왼손](0 = 활짝 · 1 = 주먹). fold_fingers 가 부드럽게 따라간다.
var fingers := Vector2(RELAXED, RELAXED)
## [2026-12-22 밤 사용자 "샴페인이 손에 안 들려 있다"] 장면이 손에 쥐여 주는 물건(벌칙·축하의 병 · 파이 …) [오른손, 왼손]. hold() 로 준다.
## 물건은 손 뼈를 따라가고(place_items), 손가락은 굵기에 맞게 쥐고(가는 손잡이 = 쥔 손 · 굵은 것 = 큰 쥐기), 손목은 끌리지 않는다.
## 예전에는 막마다 손 뼈의 쉬는 자세 좌표에 어림으로 붙여서, 손가락은 펴진 채 병이 손 옆에 떠 있었다.
var held: Array = [null, null]
## 손 뼈 좌표에서 물건 자리(hold 가 정한다).
var held_frame: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var held_wide: Array[bool] = [false, false]
## 쥔 물건의 축(손 뼈 좌표). 자세가 엄지 쪽을 정하면(turn_palm) 이 축을 그쪽으로 맞춘다(_aim_held).
var held_axis: Array[Vector3] = [Vector3.UP, Vector3.UP]
## 손가락이 물건을 쥔 정도(fold_fingers 가 부드럽게 올리고 내린다).
var held_grip := Vector2.ZERO
## 다른 손으로 받치기(support): 받치는 손 · 물건 좌표의 받칠 점 · 손바닥이 볼 쪽(물건 좌표) · 손끝이 향할 쪽(뼈대 좌표) · 세기.
var support_side: int = -1
var support_at := Vector3.ZERO
var support_palm := Vector3.UP
var support_tips := Vector3.FORWARD
var support_amount: float = 0.0
## 받치는 손바닥 가운데(손바닥 좌표 PALM: +X 엄지 쪽 · +Y 손끝 · +Z 손바닥 안쪽).
const PALM_CENTER := Vector3(0.030, 0.080, 0.034)
## 쟁반처럼 손바닥에 얹어 든 손(파이 접시): 손바닥이 볼 쪽 · 손끝이 향할 쪽(몸 좌표 오른손 값, 정면 −Z · 가슴이 돈 만큼 같이 돈다)과 세기 [오른손, 왼손].
var tray_face: Array[Vector3] = [Vector3.UP, Vector3.UP]
var tray_tips: Array[Vector3] = [Vector3.FORWARD, Vector3.FORWARD]
var tray_amount := Vector2.ZERO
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
	_face = attach_pieces(body)
	_face_of = body.mesh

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
## 머리 면이 있으면 맨 뒤에 사전 하나가 더 붙는다: {surface 면 번호, head 머리 배열, face 얼굴 배열, face_shapes 얼굴 셰이프}.
static func grip_surfaces(surfaces: Array, skin: Skin, rests: Array) -> Array:
	var out: Array = []
	var head: Dictionary = {}
	for source: Array in surfaces:
		if HandShapes.fits(source):
			# 새 손: 관절에서 굽혀 구워 둔 모양을 쓴다(셰이프 순서는 같다).
			var baked: Array[Array] = [HandShapes.shape(source, "grip"), HandShapes.shape(source, "pinch"), HandShapes.shape(source, "large"),
				HandShapes.shape(source, "point"), HandShapes.elbow(source, "R"), HandShapes.elbow(source, "L"),
				HandShapes.shape(source, "G2"), HandShapes.shape(source, "G2", true), HandShapes.shape(source, "grip", true), HandShapes.shape(source, "point", true)]
			out.append([source, baked])
			continue
		var parts: PackedByteArray = FaceShapes.keys_of(source)
		if not parts.is_empty():
			# 머리: 몸 메시의 이 면 자리에는 빈 삼각형만 두고, 머리 · 얼굴 조각은 맨 뒤 사전으로 넘긴다(assemble_grip).
			var pieces: Array = FaceShapes.split(source, FaceShapes.shapes(source, parts))
			head = {"surface": out.size(), "head": pieces[0], "face": pieces[1], "face_shapes": pieces[2]}
			out.append([pieces[3], []])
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
	if not head.is_empty():
		out.append(head)
	return out

## grip_surfaces 결과로 메시를 붙인다(메인 스레드). 재질은 원본 것을 그대로 쓴다.
static func assemble_grip(source: ArrayMesh, grip: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var head: Dictionary = grip.back() if grip.back() is Dictionary else {}
	var surfaces: Array = grip.slice(0, grip.size() - 1) if not head.is_empty() else grip
	for shape: String in (SHAPES as Array).slice(0, (surfaces[0][1] as Array).size()):
		mesh.add_blend_shape(shape)
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for i in range(surfaces.size()):
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surfaces[i][0],surfaces[i][1],{},source.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		mesh.surface_set_material(i,source.surface_get_material(i))
	mesh.set_meta(SOURCE_META, source)
	if not head.is_empty():
		var at: int = head["surface"]
		var flags: int = source.surface_get_format(at) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		if head["head"] != null:
			var rest := ArrayMesh.new()
			rest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, head["head"], [], {}, flags)
			rest.surface_set_material(0, source.surface_get_material(at))
			mesh.set_meta(HEAD_META, rest)
		var face := ArrayMesh.new()
		for shape: String in FaceShapes.NAMES:
			face.add_blend_shape(shape)
		face.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		face.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, head["face"], head["face_shapes"], {}, flags)
		face.surface_set_material(0, source.surface_get_material(at))
		mesh.set_meta(FACE_META, face)
	return mesh

## 몸 메시에 딸린 머리 · 얼굴 조각을 몸 아래 자식으로 붙인다(몸 메시를 바꿀 때마다 부른다). 조각이 없는 몸이면 떼어 낸다.
## 층 · 그림자는 몸 것을 베낀다(나중에 몸 아래 메시를 모두 도는 코드는 조각도 함께 바꾼다). 돌려주는 값 = 얼굴 조각(없으면 null).
static func attach_pieces(body: MeshInstance3D) -> MeshInstance3D:
	var face: MeshInstance3D = null
	var skeleton: Node = body.get_node_or_null(body.skeleton)
	for i in range(PIECES.size()):
		var key: StringName = [HEAD_META, FACE_META][i]
		var piece: Mesh = body.mesh.get_meta(key) if body.mesh != null and body.mesh.has_meta(key) else null
		var node := body.get_node_or_null(NodePath(PIECES[i])) as MeshInstance3D
		if piece == null or skeleton == null:
			if node != null:
				body.remove_child(node)
				node.queue_free()
			continue
		if node == null:
			node = MeshInstance3D.new()
			node.name = PIECES[i]
			body.add_child(node)
		node.mesh = piece
		node.skin = body.skin
		node.skeleton = node.get_path_to(skeleton)
		node.layers = body.layers
		node.cast_shadow = body.cast_shadow
		if i == 1:
			face = node
	return face

func enable_dart(model: Node3D, color: Color):
	projectile = preload("res://game/dart/dart.tscn").instantiate()
	model.add_child(projectile)
	projectile.paint(color)
	projectile.hide()

## side 손(0 오른손 · 1 왼손)에 물건을 쥐여 준다. grasp = 물건 좌표에서 주먹이 감싸는 점 · axis = 주먹 구멍을 지나는 물건 축(엄지 쪽으로 간다) ·
## wide = 굵은 것(큰 쥐기, 오른손만). 물건의 부모는 바꾸지 않는다 — 매 프레임 place_items 가 손 자리에 놓는다.
func hold(side: int, item: Node3D, grasp: Vector3, axis: Vector3 = Vector3.UP, wide: bool = false) -> void:
	held[side] = item
	held_wide[side] = wide and side == 0
	# 손 모양마다 잰 쥐는 틀(approved_dart_grip.gd barrel): 원점 = 주먹 구멍 가운데, z = 구멍을 지나는 축(엄지 쪽).
	var fit: Transform3D = Grip.barrel(held_wide[side])
	var palm: Basis = Grip.PALM if side == 0 else left_palm
	var to_hand: Basis = palm * Grip.PALM.inverse()
	var hole: Vector3 = (to_hand * fit.basis.z).normalized()
	var turn: Basis = _frame(hole, palm * Vector3.BACK) * _frame(axis, Vector3.BACK).inverse()
	held_frame[side] = Transform3D(turn, to_hand * fit.origin - turn * grasp)
	held_axis[side] = hole


## 쥔 물건을 놓는다(던지기 · 막 끝). 물건은 그 자리에 남는다.
func release(side: int) -> void:
	held[side] = null
	if support_side == side or support_side == 1 - side:
		support_amount = 0.0


## 다른 손으로 받친다. at = 물건 좌표의 받칠 점 · palm = 손바닥이 볼 쪽(물건 좌표) · tips = 손끝이 향할 쪽(뼈대 좌표) · amount 0~1.
func support(side: int, at: Vector3, palm: Vector3, tips: Vector3, amount: float) -> void:
	support_side = side
	support_at = at
	support_palm = palm
	support_tips = tips
	support_amount = clampf(amount, 0.0, 1.0)


## 손바닥에 얹어 든다(쟁반 · 파이 접시). 매 프레임 정한다(amount 0 = 안 함). 손바닥이 face 를, 손끝이 tips 를 보게 손목을 돌린다.
func tray(side: int, face: Vector3, tips: Vector3, amount: float) -> void:
	tray_face[side] = face
	tray_tips[side] = tips
	tray_amount[side] = clampf(amount, 0.0, 1.0)


## 쥔 물건의 지금 자리(뼈대 좌표).
func held_pose(side: int) -> Transform3D:
	return rig.get_bone_global_pose(hand_r if side == 0 else hand_l) * held_frame[side]


static func _frame(up: Vector3, front: Vector3) -> Basis:
	var y := up.normalized()
	var z := front.slide(y).normalized()
	return Basis(y.cross(z), y, z)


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
	for side in range(2):
		if is_instance_valid(held[side]):
			_aim_held(layer, side)
	if support_amount > 0.001 and support_side >= 0 and is_instance_valid(held[1 - support_side]):
		_support(layer)
	for side in range(2):
		if tray_amount[side] > 0.001: _tray(side)

## 표정 셰이프 세기를 얼굴 조각에 넣는다(face_motion.gd weights). 몸 메시가 바뀌었으면(꾸미기) 조각부터 다시 붙인다.
func show_face(weights: PackedFloat32Array):
	if body.mesh != _face_of:
		_face_of = body.mesh
		_face = attach_pieces(body)
	if not is_instance_valid(_face) or _face.get_blend_shape_count() < weights.size(): return
	for i in range(weights.size()):
		if absf(_face.get_blend_shape_value(i)-weights[i]) > 0.002:
			_face.set_blend_shape_value(i,weights[i])

## 자세(body_pose.gd)가 정한 손가락으로 부드럽게 따라간다. 정하지 않으면 힘 뺀 손.
func fold_fingers(pose: RefCounted, delta: float):
	for index in range(2):
		var want: float = RELAXED
		if pose != null and pose.curl_w[index] > 0.0:
			want = lerpf(RELAXED, pose.curl[index]/pose.curl_w[index], minf(pose.curl_w[index],1.0))
		fingers[index] = lerpf(fingers[index], clampf(want,0.0,1.0), 1.0-exp(-14.0*delta))
		held_grip[index] = move_toward(held_grip[index], 1.0 if is_instance_valid(held[index]) else 0.0, delta * 9.0)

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
	for side in range(2):
		var item: Node3D = held[side]
		if is_instance_valid(item):
			item.global_transform = rig.global_transform * held_pose(side)
	# 쥔 손가락: 작은 손잡이·병목 = RightGrip(0) · 큰 물건(wide) = RightLarge(2). 다트는 예전 그대로.
	var grip_small := maxf(maxf(mug if not wide else 0.0,maxf(dart,opening) if not big else 0.0),held_grip.x if not held_wide[0] else 0.0)
	var grip_large := maxf(maxf(mug if wide else 0.0,maxf(dart,opening) if big else 0.0),held_grip.x if held_wide[0] else 0.0)
	var pointing := smoothstep(0.15,0.75,point)
	# 빈손은 손가락이 오므린 정도(fingers)만큼 반쯤 굽힌 손 → 주먹으로. 물건을 쥐는 만큼 비켜 준다.
	var idle_r := clampf(1.0-maxf(maxf(grip_small,grip_large),pointing),0.0,1.0)
	var idle_l := clampf(1.0-maxf(card,held_grip.y),0.0,1.0)
	body.set_blend_shape_value(0,maxf(grip_small,maxf(fingers.x*2.0-1.0,0.0)*idle_r))
	body.set_blend_shape_value(1,card)
	body.set_blend_shape_value(2,grip_large)
	body.set_blend_shape_value(3,pointing)
	if body.get_blend_shape_count() >= SHAPES.size():
		body.set_blend_shape_value(6,(1.0-absf(fingers.x*2.0-1.0))*idle_r)
		body.set_blend_shape_value(7,(1.0-absf(fingers.y*2.0-1.0))*idle_l)
		body.set_blend_shape_value(8,maxf(maxf(fingers.y*2.0-1.0,0.0)*idle_l,held_grip.y))

## 카드를 든 손은 늘 작은 다트를 쥔 모양이다(엄지와 검지 끝으로 카드 귀퉁이를 집는다).
func _big() -> bool:
	return large and not (is_instance_valid(projectile) and projectile.holds_card())

## 쥔 물건의 축을 자세가 정한 엄지 쪽(BodyPose.turn_palm)으로 맞춘다. 팔 비틀기(settle_palms)가 거의 맞춰 둔 손을
## 마저 돌린다 — 비틀림은 아래팔이, 나머지는 손목이 맡는다(_orient). 병을 기울여 겨누거나 마실 때 병이 엉뚱한 쪽으로 눕지 않는다.
func _aim_held(layer: SkeletonModifier3D, side: int) -> void:
	var pose: RefCounted = layer.card._pose if layer.card != null else null
	if pose == null or pose.roll[side] <= 0.001:
		return
	var hand: int = hand_r if side == 0 else hand_l
	var turn: Basis = (rig.get_bone_global_pose(chest).basis * rig.get_bone_global_rest(chest).basis.inverse()).orthonormalized()
	var want: Vector3 = (turn * pose.thumb[side]).normalized()
	var now_basis: Basis = rig.get_bone_global_pose(hand).basis.orthonormalized()
	var now: Vector3 = (now_basis * held_axis[side]).normalized()
	if want.length_squared() < 0.5 or now.dot(want) < -0.95:
		return
	_orient(rig.get_bone_parent(hand), hand, Basis(Quaternion(now, want)) * now_basis, clampf(pose.roll[side], 0.0, 1.0))


## 쟁반 든 손: 손바닥 좌표의 손끝(+Y) · 손바닥(+Z) 축을 tray_tips · tray_face 에 맞춘다(아래팔이 비틀림을 나눠 진다).
func _tray(side: int) -> void:
	var hand: int = hand_r if side == 0 else hand_l
	var palm: Basis = Grip.PALM if side == 0 else left_palm
	var turn: Basis = (rig.get_bone_global_pose(chest).basis * rig.get_bone_global_rest(chest).basis.inverse()).orthonormalized()
	var mirror := Vector3(-1.0 if side == 1 else 1.0, 1.0, 1.0)
	var face: Vector3 = (turn * (tray_face[side] * mirror)).normalized()
	var tips: Vector3 = (turn * (tray_tips[side] * mirror)).slide(face).normalized()
	if tips.length_squared() < 0.1:
		return
	var want := Basis(tips.cross(face) * signf(palm.determinant()), tips, face) * palm.inverse()
	_orient(rig.get_bone_parent(hand), hand, want, tray_amount[side])


## 받치는 손: 쥔 손이 다 놓인 뒤, 물건의 받칠 점에 손바닥 가운데가 오게 팔을 뻗고 손바닥을 물건 쪽으로 돌린다.
func _support(layer: SkeletonModifier3D) -> void:
	var side: int = support_side
	var hand: int = hand_r if side == 0 else hand_l
	var fore: int = rig.get_bone_parent(hand)
	var palm: Basis = Grip.PALM if side == 0 else left_palm
	var item: Transform3D = held_pose(1 - side)
	var target: Vector3 = item * support_at
	var face: Vector3 = (item.basis.orthonormalized() * support_palm).normalized()
	var tips: Vector3 = support_tips.slide(face).normalized()
	if tips.length_squared() < 0.1:
		return
	# 손바닥 좌표의 세 축이 갈 곳: x = 엄지 쪽 · y = 손끝 · z = 손바닥 안쪽(왼손 손바닥 좌표는 거울이라 x 가 뒤집힌다).
	var want := Basis(tips.cross(face) * signf(palm.determinant()), tips, face) * palm.inverse()
	var center: Vector3 = palm * PALM_CENTER
	var wrist: Vector3 = rig.get_bone_global_pose(hand).origin
	for i in range(6):
		_arm_to(layer, side, wrist, support_amount)
		_orient(fore, hand, want, support_amount)
		var miss: Vector3 = target - rig.get_bone_global_pose(hand) * center
		if miss.length_squared() < 0.000001: break
		wrist += miss * 0.85


## 쥔 손이 사람 팔로 맞춰지면(arm_twist.gd settle) 물건이 조금 움직인다 → 받치는 손바닥이 받칠 점에서 벗어난 만큼 손목을 옮긴다.
## 손이 보는 쪽은 그대로 둔다. 돌려주는 값 = 아직 벗어난 거리(m). 받치는 중이 아니면 0.
func reseat(layer: SkeletonModifier3D) -> float:
	if support_amount <= 0.001 or support_side < 0 or not is_instance_valid(held[1 - support_side]):
		return 0.0
	var hand: int = hand_r if support_side == 0 else hand_l
	var palm: Basis = Grip.PALM if support_side == 0 else left_palm
	var pose: Transform3D = rig.get_bone_global_pose(hand)
	var miss: Vector3 = (held_pose(1 - support_side) * support_at - pose * (palm * PALM_CENTER)) * support_amount
	if miss.length() < 0.003:
		return 0.0
	_arm_to(layer, support_side, pose.origin + miss, 1.0)
	var facing: Quaternion = rig.get_bone_global_pose(rig.get_bone_parent(hand)).basis.get_rotation_quaternion().inverse() * pose.basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(hand, facing.normalized())
	return miss.length()


## side 팔의 손목을 target(뼈대 좌표)으로. 팔꿈치는 아래 · 조금 바깥 · 뒤.
func _arm_to(layer: SkeletonModifier3D, side: int, target: Vector3, amount: float) -> void:
	var hand: int = hand_r if side == 0 else hand_l
	var fore: int = rig.get_bone_parent(hand)
	var upper: int = rig.get_bone_parent(fore)
	var shoulder: Vector3 = rig.get_bone_global_pose(upper).origin
	var a: float = shoulder.distance_to(rig.get_bone_global_pose(fore).origin)
	var b: float = rig.get_bone_global_pose(fore).origin.distance_to(rig.get_bone_global_pose(hand).origin)
	var axis: Vector3 = shoulder.direction_to(target)
	var d: float = clampf(shoulder.distance_to(target), absf(a - b) + 0.001, (a + b) * 0.985)
	var along: float = (a * a - b * b + d * d) / (2.0 * d)
	var pole: Vector3 = Vector3(0.40 * (1.0 if side == 0 else -1.0), -1.0, 0.3).slide(axis).normalized()
	layer._aim(rig, upper, fore, axis * along + pole * sqrt(maxf(0.0, a * a - along * along)), amount)
	layer._aim(rig, fore, hand, shoulder + axis * d - rig.get_bone_global_pose(fore).origin, amount)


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
