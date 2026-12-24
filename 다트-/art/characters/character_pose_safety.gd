extends RefCounted
## 승인 몸의 긴 목·큰 손에 맞춘 자세 제약. 원본 메시/기본 자세는 바꾸지 않는다.
## 팔은 현재 팔꿈치가 굽는 평면을 유지하며 옷 바깥으로만 옮긴다.
const Joints = preload("res://art/characters/character_joints.gd")
var _rig: Skeleton3D
var _neck: int
var _head: int
var _chest: int
var _arms: Array = []
var _capsules: Array = []
## 이번 프레임의 몸통·다리·소품 기둥(뼈대 좌표): 시작점 · 축 · 축 길이² · 반지름. 매 프레임 수백 번 읽어서 형이 정해진 배열로 나눠 둔다.
var _cap_from := PackedVector3Array()
var _cap_axis := PackedVector3Array()
var _cap_length := PackedFloat64Array()
var _cap_radius := PackedFloat64Array()
var _legs:Array=[]
var _model:Node3D
var _body:MeshInstance3D
var _physical_fall:bool=false
static var _bounds_cache:Dictionary={}
static var _sole_cache:Dictionary={}
const NECK_LIMIT: float = 0.18
## 몸(왕머리 · 뻗은 팔 포함)을 넉넉히 감싸는 공(뼈대 좌표, m).
const SEEN_CENTER := Vector3(0, 1.0, 0)
const SEEN_RADIUS: float = 2.0
var wrist_limit: float = 1.13
## 두 신발 안쪽과 무릎이 몸 가운데에서 떨어질 거리(m).
const APART := Vector2(0.045, 0.09)
## 걸음 부품(뛰기 = living_motion.gd · 딛는 발 = step_feet.gd)이 발 자리를 정해 준 정도(0~1). 그만큼 발을 옆으로 밀지 않고 무릎도 이만큼까지 모인다 —
## 서 있는 값으로 밀면 걸을 때도 다리를 벌려 뒤뚱거리고, 바닥에 딛은 발이 옆으로 미끄러졌다(2026-12-22).
var stepping: float = 0.0
const KNEE_STEP: float = 0.050

func _init(rig: Skeleton3D,model:Node3D,physical_fall:bool=false) -> void:
	_rig=rig
	_model=model
	_physical_fall=physical_fall
	_neck=rig.find_bone("neck")
	_head=rig.find_bone("head")
	_chest=rig.find_bone("chest")
	_body=model.find_child("Body",true,false) as MeshInstance3D
	for side:String in ["L","R"]:
		var bones:Array=[rig.find_bone("upper_arm."+side),rig.find_bone("forearm."+side),rig.find_bone("hand."+side)]
		var points:Array=[]
		var boxes:Array=[]
		for bone:int in bones:
			points.append(_bounds(model,bone))
			boxes.append(_box(points[-1]))
		_arms.append({"bones":bones,"points":points,"boxes":boxes,"push":1.0})
	var limits:Array=[["hips","spine",0.145],["spine","chest",0.17],["chest","neck",0.17],["thigh.L","shin.L",0.115],["thigh.R","shin.R",0.115]]
	if physical_fall:
		for c:Array in limits:c[2]=float(c[2])+0.03
		limits.append_array([["shin.L","foot.L",0.13],["shin.R","foot.R",0.13],["foot.L","toe.L",0.13],["foot.R","toe.R",0.13]])
	for c:Array in limits:
		_capsules.append([rig.find_bone(c[0]),rig.find_bone(c[1]),c[2]])
	for side:String in ["L","R"]:
		var bones:Array=[rig.find_bone("thigh."+side),rig.find_bone("shin."+side),rig.find_bone("foot."+side),rig.find_bone("toe."+side)]
		_legs.append({"bones":bones,"points":_bounds(model,bones[2],"Shoes_01"),
			"sole":[[bones[2],_outline(model,bones[2])],[bones[3],_outline(model,bones[3])]]})

## 지금 카메라에 이 몸이 보일 수 있는가. 자세는 매 프레임 새로 정해지므로 안 보이는 동안 검사를 건너뛰어도 다음에 보일 때 그대로다.
## 1인칭의 내 몸은 렌더 층으로 숨겨져 있다(그림자만 남는다).
func seen() -> bool:
	var camera:=_rig.get_viewport().get_camera_3d()
	if camera==null or _body==null: return true
	if camera.cull_mask & _body.layers==0: return false
	var place:Transform3D=_rig.global_transform
	var center:Vector3=place*SEEN_CENTER
	var reach:float=SEEN_RADIUS*place.basis.y.length()
	for plane:Plane in camera.get_frustum():
		if plane.distance_to(center)>reach: return false
	return true

## 허리에 팔이 피해 가야 하는 소품(튜브)을 끼고 있는가.
func guarded() -> bool:
	return not (_model.get_meta(&"outfit_guards",[]) as Array).is_empty()

## resting = 자세가 일부러 몸에 댄 손 [오른손, 왼손](body_flow.gd). 그만큼 그 팔을 밀지 않는다 — 몸통 기둥은 둥글어서 납작한 등 · 배보다 두껍고,
## 뒷짐 진 손을 등에서 20cm 넘게 밀어내 팔이 등 뒤로 뻗쳐 보였다(2026-12-22).
func apply(resting: Vector2 = Vector2.ZERO) -> void:
	# 다른 체형에서 옮겨온 70도 쇄골 회전을 그대로 쓰면 소매가 귀까지 올라간다.
	for arm:Dictionary in _arms:
		var upper:int=arm.bones[0]
		var clavicle:int=_rig.get_bone_parent(upper)
		var arm_turn:Quaternion=_rig.get_bone_global_pose(upper).basis.get_rotation_quaternion()
		var clavicle_rest:Quaternion=_rig.get_bone_rest(clavicle).basis.get_rotation_quaternion()
		var clavicle_pose:Quaternion=_rig.get_bone_pose_rotation(clavicle)
		var amount:float=clavicle_rest.angle_to(clavicle_pose)
		if amount>0.3:
			_rig.set_bone_pose_rotation(clavicle,clavicle_rest.slerp(clavicle_pose,0.3/amount))
			_rig.set_bone_pose_rotation(upper,_rig.get_bone_global_pose(clavicle).basis.get_rotation_quaternion().inverse()*arm_turn)
	var head_turn:Quaternion=_rig.get_bone_global_pose(_head).basis.get_rotation_quaternion()
	var rest:Quaternion=_rig.get_bone_rest(_neck).basis.get_rotation_quaternion()
	var pose:Quaternion=_rig.get_bone_pose_rotation(_neck)
	var angle:float=rest.angle_to(pose)
	if angle>NECK_LIMIT:
		_rig.set_bone_pose_rotation(_neck,rest.slerp(pose,NECK_LIMIT/angle))
		var parent:int=_rig.get_bone_parent(_head)
		_rig.set_bone_pose_rotation(_head,_rig.get_bone_global_pose(parent).basis.get_rotation_quaternion().inverse()*head_turn)
	# 큰 귀가 높은 어깨를 통과하는 고개 기울기만 제한한다. 기본 얼굴/거북목은 유지한다.
	var expected:Quaternion=_rig.get_bone_global_pose(_chest).basis.get_rotation_quaternion()*_rig.get_bone_global_rest(_chest).basis.get_rotation_quaternion().inverse()*_rig.get_bone_global_rest(_head).basis.get_rotation_quaternion()
	var delta:Quaternion=_rig.get_bone_global_pose(_head).basis.get_rotation_quaternion()*expected.inverse()
	var euler:Vector3=Basis(delta).get_euler()
	var limited:=Vector3(clampf(euler.x,-0.35,0.35),clampf(euler.y,-1.0,1.0),clampf(euler.z,-0.22,0.22))
	if not limited.is_equal_approx(euler):
		_rig.set_bone_pose_rotation(_head,_rig.get_bone_global_pose(_rig.get_bone_parent(_head)).basis.get_rotation_quaternion().inverse()*Basis.from_euler(limited).get_rotation_quaternion()*expected)
	if _physical_fall:
		for leg: Dictionary in _legs:
			# 옆으로 쓰러질 때 바닥에 닿은 발이 배 쪽으로 접혀 들어가지 않도록 한다.
			_limit_local_turn(leg.bones[0], 0.82)
			_limit_local_turn(leg.bones[1], 1.48)
			_limit_local_turn(leg.bones[2], 0.55)
	# 쓰러진 몸의 다리는 물리가 서로 부딪히며 정한다. 옆으로 누우면 "골반의 자기 쪽"이 바로 바닥 밑이라, 발을 그리로 밀면 신발이 파묻히고
	# 그 신발을 꺼내느라 온몸이 최대 27cm 떠올랐다(2026-12-22).
	if not _physical_fall:
		for side in range(_legs.size()):
			for pass_index in range(4):
				if not _protect_foot(_legs[side], _legs[1 - side]):
					break
	if _physical_fall:
		lift_shoes_to_floor()
	_cap_from.clear()
	_cap_axis.clear()
	_cap_length.clear()
	_cap_radius.clear()
	for cap:Array in _capsules:
		var a:Vector3=_rig.get_bone_global_pose(cap[0]).origin
		var axis:Vector3=_rig.get_bone_global_pose(cap[1]).origin-a
		_add_capsule(a,axis,cap[2])
	# 허리에서 튀어나온 꾸미기 소품(튜브)도 팔이 피한다(art/characters/outfit_extras.gd GUARDS).
	for guard:Array in _model.get_meta(&"outfit_guards",[]):
		var bone:int=_rig.find_bone(guard[0])
		var place:Transform3D=_rig.get_bone_global_pose(bone)*_rig.get_bone_global_rest(bone).affine_inverse()
		var a:Vector3=place*(guard[1] as Vector3)
		var axis:Vector3=place*(guard[2] as Vector3)-a
		_add_capsule(a,axis,guard[3])
	for side in range(_arms.size()):
		var arm:Dictionary=_arms[side]
		arm.push=1.0-resting[1-side]
		_limit_wrist(arm.bones[1],arm.bones[2])
		for i in range(10 if _physical_fall else 6):
			var moved:bool=_protect_arm(arm)
			var wrist_moved:bool=_limit_wrist(arm.bones[1],arm.bones[2])
			if not moved and not wrist_moved: break

func _limit_local_turn(bone: int, limit: float) -> void:
	var rest := _rig.get_bone_rest(bone).basis.get_rotation_quaternion()
	var rotation := _rig.get_bone_pose_rotation(bone)
	var angle := rest.angle_to(rotation)
	if angle > limit:
		_rig.set_bone_pose_rotation(bone, rest.slerp(rotation, limit / angle))


## 신발이 바닥 밑으로 내려갔으면 그만큼 골반을 든다.
## [2026-12-20] 예전에는 발 뼈 공간에 맞춘 상자의 모서리로 쟀다. 발 뼈가 기울어 있어 모서리가 진짜 발바닥보다 12.7cm 아래에 있었고,
## 멀쩡히 서 있던 몸이 쓰러지는 첫 프레임에 12.7cm 떠올랐다가 일어난 마지막 프레임에 뚝 떨어졌다 → 진짜 신발 점으로 잰다.
func lift_shoes_to_floor() -> void:
	var lowest := INF
	for leg: Dictionary in _legs:
		for part: Array in leg.sole:
			var pose := _rig.global_transform * _rig.get_bone_global_pose(part[0])
			for point: Vector3 in part[1]:
				lowest = minf(lowest, (pose * point).y)
	if lowest < 0.0:
		# 옆으로 누우면 골반의 좌우축이 수직에 가깝다. 발만 위로 밀면 무릎이 접혀 셔츠를 뚫는다.
		var hips := _rig.find_bone("hips")
		var pose := _rig.get_bone_global_pose(hips)
		pose.origin += _rig.global_transform.basis.inverse() * (Vector3.UP * -lowest)
		_rig.set_bone_global_pose(hips, pose)


func _limit_wrist(fore:int,hand:int) -> bool:
	var forearm:Vector3=(_rig.get_bone_global_pose(hand).origin-_rig.get_bone_global_pose(fore).origin).normalized()
	var hand_pose:Transform3D=_rig.get_bone_global_pose(hand)
	var along:Vector3=hand_pose.basis.y.normalized()
	var angle:float=forearm.angle_to(along)
	if angle>wrist_limit:
		var target:Vector3=forearm.slerp(along,wrist_limit/angle).normalized()
		var facing:Quaternion=Quaternion(along,target)*hand_pose.basis.get_rotation_quaternion()
		_rig.set_bone_pose_rotation(hand,_rig.get_bone_global_pose(fore).basis.get_rotation_quaternion().inverse()*facing)
		return true
	return false

## 이 뼈를 따라 움직이는 면을 감싸는 상자의 점 12개(뼈 좌표).
## [2026-12-21] 손가락 모양을 붙인 몸(character_prop_grip.gd)은 원래 메시와 점 위치가 같다 → 서 있을 때 잰 원래 메시 값을 쓴다
## (엄지 쪽 점 몇 개가 다른 뼈에 붙어서 왼팔 상자가 1.5cm 안에서 다를 뿐이다).
## 전에는 처음 쓰러질 때 새 메시로 여겨 뼈마다 몸 전체를 다시 훑느라 화면이 0.16초 멈췄다. 이제 한 번 훑을 때 모든 뼈를 함께 잰다.
func _bounds(model:Node3D,bone:int,part:String="Body") -> Array:
	var body:=model.find_child(part,true,false) as MeshInstance3D
	var mesh:Mesh=body.mesh.get_meta(&"grip_source",body.mesh)
	var key:=mesh.get_instance_id()
	if not _bounds_cache.has(key):_bounds_cache[key]=_measure(mesh,body.skin)
	return _bounds_cache[key].get(bone,[])

func _measure(mesh:Mesh,skin:Skin) -> Dictionary:
	return boxes_of(_surfaces(mesh),bind_table(_rig,skin))

static func _surfaces(mesh:Mesh) -> Array:
	var surfaces:Array=[]
	for surface in range(mesh.get_surface_count()):surfaces.append(mesh.surface_get_arrays(surface))
	return surfaces

## 스킨 번호마다 [뼈 번호(보조 관절은 주인 뼈), 그 뼈 쉬는 자세의 역행렬]. 메인 스레드에서 한 번 만들고 일꾼 스레드는 읽기만 한다.
static func bind_table(rig:Skeleton3D,skin:Skin) -> Array:
	var owners:=PackedInt32Array()
	var inverses:Dictionary={}
	for i in range(skin.get_bind_count()):
		var bone:int=rig.find_bone(Joints.owner_of(str(skin.get_bind_name(i))))
		owners.append(bone)
		if bone>=0:inverses[bone]=rig.get_bone_global_rest(bone).affine_inverse()
	return [owners,inverses]

## 뼈마다 따라 움직이는 면을 감싸는 상자의 점 12개. 배열만 다룬다(스레드에서 불러도 된다).
static func boxes_of(surfaces:Array,table:Array) -> Dictionary:
	var owners:PackedInt32Array=table[0]
	var inverses:Dictionary=table[1]
	var lower:Dictionary={}
	var upper:Dictionary={}
	for a:Array in surfaces:
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var ids:PackedInt32Array=a[Mesh.ARRAY_BONES]
		var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
		var influences:int=ids.size()/v.size()
		for i in range(v.size()):
			for o in range(i*influences,(i+1)*influences):
				if weights[o]<=0.5:continue
				var bone:int=owners[ids[o]]
				if bone<0:break
				var p:Vector3=inverses[bone]*v[i]
				lower[bone]=p.min(lower.get(bone,p))
				upper[bone]=p.max(upper.get(bone,p))
				break
	var boxes:Dictionary={}
	for bone:int in lower:
		var low:Vector3=lower[bone]
		var high:Vector3=upper[bone]
		var points:Array=[]
		for x:float in [low.x,high.x]:
			for y:float in [low.y,(low.y+high.y)*0.5,high.y]:
				for z:float in [low.z,high.z]:points.append(Vector3(x,y,z))
		boxes[bone]=points
	return boxes

## [2026-12-24 렉] 캐릭터 메시를 미리 만들 때(character_looks.gd 일꾼 스레드) 함께 잰 값을 적어 둔다.
## 안 적어 두면 그 차림이 처음 쓰러지는 순간 몸 메시를 그래픽카드에서 되읽어 재느라 사람마다 화면이 35~50ms 멈췄다.
static func keep_boxes(mesh:Mesh,boxes:Dictionary) -> void:
	if not boxes.is_empty() and not _bounds_cache.has(mesh.get_instance_id()):_bounds_cache[mesh.get_instance_id()]=boxes

## 신발에서 이 뼈를 따라 움직이는 점들 가운데 바깥쪽 점(사방 26방향으로 가장 먼 점)만 추린다 — 어떻게 누워도 가장 낮은 점이 이 안에 있다.
func _outline(model:Node3D,bone:int) -> PackedVector3Array:
	var shoes:=model.find_child("Shoes_01",true,false) as MeshInstance3D
	var key:int=shoes.mesh.get_instance_id()
	if not _sole_cache.has(key):
		# 발 · 발끝 네 뼈를 한 번에 잰다(뼈마다 메시를 되읽지 않게).
		var feet:=PackedInt32Array()
		for side:String in ["L","R"]:
			feet.append(_rig.find_bone("foot."+side))
			feet.append(_rig.find_bone("toe."+side))
		_sole_cache[key]=outlines_of(_surfaces(shoes.mesh),bind_table(_rig,shoes.skin),feet)
	return _sole_cache[key].get(bone,PackedVector3Array())

static func keep_outlines(mesh:Mesh,outlines:Dictionary) -> void:
	if not outlines.is_empty() and not _sole_cache.has(mesh.get_instance_id()):_sole_cache[mesh.get_instance_id()]=outlines

## 뼈마다 바깥쪽 점. 배열만 다룬다(스레드에서 불러도 된다).
static func outlines_of(surfaces:Array,table:Array,bones:PackedInt32Array) -> Dictionary:
	var owners:PackedInt32Array=table[0]
	var points:Dictionary={}
	for bone:int in bones:points[bone]=PackedVector3Array()
	for a:Array in surfaces:
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var ids:PackedInt32Array=a[Mesh.ARRAY_BONES]
		var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
		var influences:int=ids.size()/v.size()
		for i in range(v.size()):
			for o in range(i*influences,(i+1)*influences):
				if weights[o]>0.5 and points.has(owners[ids[o]]):
					points[owners[ids[o]]].append(table[1][owners[ids[o]]]*v[i])
	for bone:int in bones:
		var outer:={}
		for x in [-1,0,1]:
			for y in [-1,0,1]:
				for z in [-1,0,1]:
					var way:=Vector3(x,y,z)
					var best:=-INF
					var far:=Vector3.ZERO
					for p:Vector3 in points[bone]:
						if p.dot(way)>best:
							best=p.dot(way)
							far=p
					if best>-INF and way!=Vector3.ZERO:outer[far]=true
		points[bone]=PackedVector3Array(outer.keys())
	return points

func _protect_foot(leg:Dictionary,other:Dictionary) -> bool:
	var thigh:int=leg.bones[0]
	var shin:int=leg.bones[1]
	var foot:int=leg.bones[2]
	var hip:Vector3=_rig.get_bone_global_pose(thigh).origin
	var knee:Vector3=_rig.get_bone_global_pose(shin).origin
	var ankle:Vector3=_rig.get_bone_global_pose(foot).origin
	var foot_pose:Transform3D=_rig.get_bone_global_pose(foot)
	var target:Vector3=ankle
	var other_hip:Vector3=_rig.get_bone_global_pose(other.bones[0]).origin
	var middle:Vector3=(hip+other_hip)*0.5
	var outward:Vector3=(hip-other_hip).normalized()
	var minimum_side:float=INF
	for p:Vector3 in leg.points:minimum_side=minf(minimum_side,(foot_pose*p-middle).dot(outward))
	# 각 발을 골반의 자기 쪽에 유지한다. 밀어내는 방향이 반전되어 발이 순간 이동하는 현상을 막는다.
	var apart:=Vector2(APART.x,lerpf(APART.y,KNEE_STEP,stepping))
	if minimum_side<apart.x:target+=outward*(apart.x-minimum_side)*(1.0-stepping)
	if target.distance_to(ankle)<0.0001 and (knee-middle).dot(outward)>=apart.y:return false
	var upper:float=hip.distance_to(knee)
	var lower:float=knee.distance_to(ankle)
	var axis:Vector3=(target-hip).normalized()
	var minimum:float=sqrt(maxf(0.0001,upper*upper+lower*lower+2.0*upper*lower*cos(2.53)))
	var distance:float=clampf(hip.distance_to(target),minimum,upper+lower-0.001)
	var bend:Vector3=knee-hip-axis*(knee-hip).dot(axis)
	if bend.length_squared()<0.000001:return false
	var cosine:float=(upper*upper+distance*distance-lower*lower)/(2.0*upper*distance)
	var height:float=upper*sqrt(maxf(0.0,1.0-cosine*cosine))
	var center:Vector3=hip+axis*(upper*cosine)
	var lateral:Vector3=outward-axis*outward.dot(axis)
	var direction:Vector3=bend.normalized()
	if lateral.length()>0.00001 and height>0.00001:
		var e:Vector3=lateral.normalized()
		var need:float=clampf((apart.y-(center-middle).dot(outward))/(height*lateral.length()),-0.99,0.99)
		if direction.dot(e)<need:
			var remainder:Vector3=direction-e*direction.dot(e)
			if remainder.length_squared()<0.000001:remainder=axis.cross(e)
			direction=e*need+remainder.normalized()*sqrt(maxf(0.0,1.0-need*need))
	var new_knee:Vector3=center+direction*height
	_aim(thigh,shin,new_knee-hip)
	_aim(shin,foot,hip+axis*distance-_rig.get_bone_global_pose(shin).origin)
	_rig.set_bone_pose_rotation(foot,_rig.get_bone_global_pose(shin).basis.get_rotation_quaternion().inverse()*foot_pose.basis.get_rotation_quaternion())
	return true

func _add_capsule(from:Vector3,axis:Vector3,radius:float) -> void:
	_cap_from.append(from)
	_cap_axis.append(axis)
	_cap_length.append(maxf(axis.length_squared(),0.00001))
	_cap_radius.append(radius)

## 점을 모든 기둥 바깥으로 차례로 밀어낸 자리.
func _outside(point:Vector3,radius:float) -> Vector3:
	var p:Vector3=point
	for i in range(_cap_from.size()):
		var a:Vector3=_cap_from[i]
		var axis:Vector3=_cap_axis[i]
		var near:Vector3=a+axis*clampf((p-a).dot(axis)/_cap_length[i],0.0,1.0)
		var delta:Vector3=p-near
		var distance:float=delta.length()
		var minimum:float=_cap_radius[i]+radius
		if distance<minimum:
			p=near+(delta/distance if distance>0.00001 else Vector3.FORWARD)*minimum
	return p

## 팔 부분 상자(_bounds 의 점들)의 가운데와 반쪽 크기.
func _box(points:Array) -> Array[Vector3]:
	var lower:Vector3=points[0]
	var upper:Vector3=points[-1]
	return [(lower+upper)*0.5,(upper-lower)*0.5]

## 이 팔 부분에 닿을 수 있는 기둥 번호. 예전에는 팔 하나에 점 40개를 모든 기둥과 쟀다(5명이면 프레임마다 4ms, 2026-12-16 측정).
## 상자 가운데에서 기둥 축까지 가장 짧은 방향으로 상자가 뻗은 만큼을 빼도 떨어져 있으면 어느 점도 밀지 못한다 → 빼도 결과가 똑같다.
func _near_capsules(pose:Transform3D,box:Array[Vector3],radius:float) -> PackedInt32Array:
	var center:Vector3=pose*box[0]
	var half:Vector3=box[1]
	var side_x:Vector3=pose.basis.x*half.x
	var side_y:Vector3=pose.basis.y*half.y
	var side_z:Vector3=pose.basis.z*half.z
	var found:=PackedInt32Array()
	for i in range(_cap_from.size()):
		var a:Vector3=_cap_from[i]
		var axis:Vector3=_cap_axis[i]
		var away:Vector3=center-a-axis*clampf((center-a).dot(axis)/_cap_length[i],0.0,1.0)
		var distance:float=away.length()
		# 양쪽에 distance 를 곱해 나눗셈을 없앤 식.
		if distance*(distance-_cap_radius[i]-radius-0.0001)<absf(away.dot(side_x))+absf(away.dot(side_y))+absf(away.dot(side_z)):found.append(i)
	return found

## 점을 밀어낼 거리. near 의 기둥에 하나도 안 닿으면 0, 하나라도 닿으면 모든 기둥으로 제대로 구한다.
func _push(sample:Vector3,radius:float,near:PackedInt32Array) -> Vector3:
	for i in near:
		var a:Vector3=_cap_from[i]
		var axis:Vector3=_cap_axis[i]
		var limit:float=_cap_radius[i]+radius+0.00001
		if (sample-a-axis*clampf((sample-a).dot(axis)/_cap_length[i],0.0,1.0)).length_squared()<limit*limit:
			return _outside(sample,radius)-sample
	return Vector3.ZERO

func _protect_arm(arm:Dictionary) -> bool:
	var upper:int=arm.bones[0]
	var fore:int=arm.bones[1]
	var hand:int=arm.bones[2]
	var shoulder:Vector3=_rig.get_bone_global_pose(upper).origin
	var elbow:Vector3=_rig.get_bone_global_pose(fore).origin
	var wrist:Vector3=_rig.get_bone_global_pose(hand).origin
	var hand_pose := _rig.get_bone_global_pose(hand)
	var upper_pose := _rig.get_bone_global_pose(upper)
	var fore_pose := _rig.get_bone_global_pose(fore)
	var facing:Quaternion=hand_pose.basis.get_rotation_quaternion()
	var target:Vector3=wrist
	# 손끝과 손바닥도 검사해 손목만 옷 밖에 있고 손끝은 안으로 들어가는 경우를 막는다.
	var near:PackedInt32Array=_near_capsules(hand_pose,arm.boxes[2],0.012)
	if not near.is_empty():
		for p:Vector3 in arm.points[2]:
			var sample:Vector3=hand_pose*p+target-wrist
			# 손이 한 번 밀리면 처음에 멀던 기둥에도 닿을 수 있다 → 그때부터는 모두 본다.
			target+=_push(sample,0.012,near) if target==wrist else _outside(sample,0.012)-sample
	var elbow_target:Vector3=_outside(elbow,0.04)
	near=_near_capsules(upper_pose,arm.boxes[0],0.006)
	if not near.is_empty():
		# 겨드랑이 점은 몸통에 닿아 있는 것이 당연하다 → 팔꿈치에 가까운 점일수록 세게 본다. 여러 점이 닿아도 가장 큰 것 하나만 민다
		# (모두 더하면 늘어뜨린 팔이 늘 A 자로 벌어졌다 — 2026-12-22).
		var length:float=maxf(_rig.get_bone_rest(fore).origin.length(),0.001)
		var most:=Vector3.ZERO
		for p:Vector3 in arm.points[0]:
			var push:Vector3=_push(upper_pose*p,0.006,near)*smoothstep(0.30,0.85,p.length()/length)
			if push.length_squared()>most.length_squared(): most=push
		elbow_target+=most
		target+=most*0.5
	near=_near_capsules(fore_pose,arm.boxes[1],0.012)
	if not near.is_empty():
		var most:=Vector3.ZERO
		for p:Vector3 in arm.points[1]:
			var push:Vector3=_push(fore_pose*p,0.012,near)
			if push.length_squared()>most.length_squared(): most=push
		elbow_target+=most*0.6
		target+=most*0.8
	for along:float in [0.25,0.5,0.75]:
		var sample:Vector3=elbow_target.lerp(target,along)
		var push:Vector3=_outside(sample,0.038)-sample
		elbow_target+=push*(1.0-along)
		target+=push*along
	target=wrist.lerp(target,arm.push)
	elbow_target=elbow.lerp(elbow_target,arm.push)
	if target.distance_to(wrist)<0.0001 and elbow_target.distance_to(elbow)<0.0001:return false
	var length_a:float=shoulder.distance_to(elbow)
	var length_b:float=elbow.distance_to(wrist)
	var axis:Vector3=(target-shoulder).normalized()
	var distance:float=clampf(shoulder.distance_to(target),absf(length_a-length_b)+0.001,length_a+length_b-0.001)
	var bend:Vector3=elbow_target-shoulder-axis*(elbow_target-shoulder).dot(axis)
	if bend.length_squared()<0.000001:return false
	var cosine:float=(length_a*length_a+distance*distance-length_b*length_b)/(2.0*length_a*distance)
	var new_elbow:Vector3=shoulder+axis*(length_a*cosine)+bend.normalized()*(length_a*sqrt(maxf(0.0,1.0-cosine*cosine)))
	_aim(upper,fore,new_elbow-shoulder)
	_aim(fore,hand,shoulder+axis*distance-_rig.get_bone_global_pose(fore).origin)
	_rig.set_bone_pose_rotation(hand,_rig.get_bone_global_pose(fore).basis.get_rotation_quaternion().inverse()*facing)
	return true

func _aim(bone:int,child:int,direction:Vector3) -> void:
	var from:Transform3D=_rig.get_bone_global_pose(bone)
	var current:Vector3=(_rig.get_bone_global_pose(child).origin-from.origin).normalized()
	var desired:Vector3=direction.normalized()
	if current.is_equal_approx(desired):return
	var facing:Quaternion=Quaternion(current,desired)*from.basis.get_rotation_quaternion()
	var parent:int=_rig.get_bone_parent(bone)
	_rig.set_bone_pose_rotation(bone,_rig.get_bone_global_pose(parent).basis.get_rotation_quaternion().inverse()*facing)
