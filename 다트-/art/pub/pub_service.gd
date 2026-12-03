extends Node3D
## 바텐더(펍)·주스 가게 직원(오락실)이 바 위 음료·음식을 다시 채운다.
##
## [2026-12-04 사용자 "바텐더가 특정 행동을 하는 건 바 테이블 위에 음료나 음식이 사라질 때만 채우는 행동"]
##   예전(2026-11-08~): 바 스툴 손님에게 쉬지 않고 맥주·커피·음식을 가져다 놓고 치웠다(손님 NPC 와 함께 지웠다).
##   이제: 평소에는 바 가운데에 서서 방을 본다(숨쉬기 정도). 바 위 소품(맥주잔·병·음식)이 자리를 비우면
##   (누가 들고 가 다른 곳에 놓아둔 채 시간이 지남 · 깨짐 · 음식이 터짐) 방장 LoungeWorld 가 그 소품에 채우기 번호(refill)를 붙인다.
##   모든 화면의 직원이 그 번호를 보고 같은 몸짓을 한다:
##     [통로를 따라 걷기 → 몸 돌리기 → 손 뻗고 기다리기(꼭지 · 선반 · 전자레인지에서 새것이 손에 생긴다)
##      → 그 소품 제자리 앞으로 걷기 → 카운터에 내려놓기 → 바 가운데로 돌아오기].
##   방장 화면의 직원이 내려놓는 순간 LoungeWorld.refill_done → 진짜 소품이 제자리로 돌아온다(다른 화면은 다음 꾸러미에서).
##   채우는 중에 누가 그 소품을 다시 집으면(번호가 사라짐) 들고 있던 것을 내려놓고 돌아온다.
##
## 움직임은 차례 목록(_steps)을 하나씩 처리하는 상태 기계다(await 를 쓰지 않는다 — 테마를 바꿔 방이 지워져도 멈춘 함수가 남지 않는다).
## 직원은 NPC(art/pub/npc_idle.gd, style 3)다: 걷는 빠르기(walk_ratio)·오른팔 뻗기(reaching)만 여기서 넣고 몸짓은 CharacterMotion 이 튼다.
## 좌표는 모두 이 노드의 부모(펍 방 / 오락실) 기준이다. 이 노드는 원점에 둔다. 충돌·규칙과는 상관없는 보이기만 하는 장식이다.
## 만드는 곳: art/pub/room/room_bar.gd(펍 → pub_game.tscn 에 저장) · game/lounge/arcade/arcade_room.gd(오락실, 실행 때).

const SCRIPT_PATH := "res://art/pub/pub_service.gd"
## LoungeWorld 가 이 묶음으로 서빙 노드를 찾는다(lounge_world.gd BAR_SERVICE_GROUP 과 같은 글자).
const GROUP := "bar_service"
## 손에 생기는 새 소품 모양(라운지 소품과 같은 모양). preload 하면 prop_looks → arcade_room → 이 파일로 되돌아오는 고리가 생겨 실행 때 읽는다.
const PROP_LOOKS_PATH := "res://game/lounge/prop_looks.gd"

## 직원 노드 경로(이 노드 기준).
@export var server_path: NodePath
## 직원이 걷는 통로(카운터 뒤) x, 걸을 수 있는 z 범위.
@export var lane_x: float = 0.0
## 바 위에 놓을 때 카운터 쪽으로 다가서는 x(통로보다 카운터에 가깝다).
@export var serve_x: float = 0.0
@export var lane_min_z: float = 0.0
@export var lane_max_z: float = 1.0
## 방(카운터 쪽)을 볼 때 몸 방향 yaw. 직원 모델 정면 = -Z.
@export var counter_yaw: float = -PI / 2
## 평소 서 있는 z(바 가운데).
@export var home_z: float = 0.0
## 꺼내 오는 곳: [묶음 "tap"(꼭지·주스 디스펜서) | "shelf"(병 선반·캔 진열대) | "kitchen"(전자레인지), 설 z, 볼 yaw, 손 뻗는 초,
##   빛 자리(Vector3 — 전자레인지 문 여는 빛, 없으면 Vector3.ZERO), 설 x].
@export var sources: Array = []
## 걷는 빠르기(m/s). 선수 최고 속도(3.8)에 대한 비율로 걷기 모션 빠르기가 정해진다.
@export var walk_speed: float = 1.25

## 직원 손에 든 물건이 손뼈에서 내려오는 거리(m) — 잔 바닥이 손바닥 아래에 오게.
const HAND_DROP := 0.07
## 몸을 돌리는 빠르기.
const TURN_RATE := 7.0
const PLAYER_TOP_SPEED := 3.8
## 내려놓는 데 걸리는 초.
const PLACE_SECONDS := 0.55
## 내려놓은 뒤 진짜 소품이 제자리에 보일 때까지 손에 든 것을 남겨 두는 최대 초(다른 화면은 다음 꾸러미를 기다린다).
const HANDOFF_SECONDS := 1.0

var _server: Node3D
var _skeleton: Skeleton3D
var _hand: int = -1
var _steps: Array = []
var _step_time: float = 0.0
var _carried: Node3D
var _lounge: Node3D
## 지금 채우는 소품 번호·채우기 번호(0 = 하는 일 없음).
var _job_index: int = -1
var _job_ticket: int = 0
## 이미 맡은 채우기 번호(같은 번호를 두 번 채우지 않는다).
var _taken: Dictionary = {}
var _flash: OmniLight3D
## 내려놓는 동안 물건을 손 → 카운터로 미끄러뜨린다(그동안 손 따라가기를 멈춘다).
var _slide_from: Vector3
var _sliding: bool = false
## 뼈 수정(팔 뻗기)이 끝난 오른손 자리(이 노드 기준). Skeleton3D.skeleton_updated 때마다 새로 잰다.
var _hand_at: Vector3


## 서빙 노드("Service")를 만들어 직원(server)과 같은 부모 아래에 둔다. 펍 생성기(바텐더)·오락실(주스 가게 직원)이 부른다.
## lane = 통로 x, serve = 바에 놓을 때 다가서는 x, lane_z = 걸을 수 있는 z(x~y), facing = 방을 볼 때 yaw,
## stand_z = 평소 서 있는 z, from = sources(꺼내 오는 곳) — 모양은 위 @export 설명과 같다.
static func make(parent: Node3D, server: Node3D, lane: float, serve: float, lane_z: Vector2, facing: float, stand_z: float, from: Array) -> Node3D:
	var service := (load(SCRIPT_PATH) as GDScript).new() as Node3D
	service.name = "Service"
	service.set("server_path", NodePath("../" + str(server.name)))
	service.set("lane_x", lane)
	service.set("serve_x", serve)
	service.set("lane_min_z", lane_z.x)
	service.set("lane_max_z", lane_z.y)
	service.set("counter_yaw", facing)
	service.set("home_z", stand_z)
	service.set("sources", from)
	parent.add_child(service)
	return service


func _ready() -> void:
	_server = get_node_or_null(server_path) as Node3D
	if _server == null or sources.is_empty():
		set_process(false)
		return
	add_to_group(GROUP)
	var model := _server.get_node_or_null("Character")
	if model != null:
		var found := model.find_children("*", "Skeleton3D", true, false)
		if not found.is_empty():
			_skeleton = found[0] as Skeleton3D
			_hand = _skeleton.find_bone("hand.R")
			# 팔 뻗기는 뼈 수정기(CharacterPoseLayer)가 넣는다 → _process 에서 읽은 손뼈는 수정 전 자세다.
			# 수정이 끝난 뒤 알려 주는 신호에서 손 자리를 재고 든 물건을 옮긴다(BoneAttachment3D 와 같은 방식).
			if _hand >= 0:
				_skeleton.skeleton_updated.connect(_on_skeleton_updated)
	_server.set("style", 3)
	_flash = OmniLight3D.new()
	_flash.name = "KitchenFlash"
	_flash.light_color = Color("ffb35c")
	_flash.light_energy = 0.0
	_flash.omni_range = 1.4
	# 실행 중에 생기는 노드는 안쪽(internal) 자식으로 둔다 — 방 생성기가 장면을 저장할 때(MeshKit.own_tree) 같이 저장되지 않는다.
	add_child(_flash, false, Node.INTERNAL_MODE_BACK)


func _process(delta: float) -> void:
	# 바텐더가 화나서 되던지는 동안(NpcIdle.reacting)은 멈춘다 — 끝나면 하던 일을 이어서 한다.
	if _server != null and bool(_server.get("reacting")):
		return
	if _job_ticket > 0 and _object_ticket(_job_index) != _job_ticket:
		_abort()
	if _steps.is_empty():
		_plan()
	if not _steps.is_empty():
		_run_step(delta)
	_follow_hand()


## 라운지(소품 목록). 시험 장면·편집기처럼 라운지가 없으면 null → 서 있기만 한다.
func _lounge_world() -> Node3D:
	if _lounge == null or not is_instance_valid(_lounge) or not _lounge.is_inside_tree():
		_lounge = get_tree().get_first_node_in_group("lounge_world") as Node3D if is_inside_tree() else null
	return _lounge


func _objects() -> Array:
	var lounge := _lounge_world()
	return lounge.get("objects") if lounge != null else []


func _object_ticket(index: int) -> int:
	var list: Array = _objects()
	if index < 0 or index >= list.size():
		return 0
	return int((list[index] as Dictionary).get("refill", 0))


## 다음 일: 채우기 번호가 붙은 소품 중 가장 먼저 붙은 것. 없으면 바 가운데로 돌아가 방을 본다.
func _plan() -> void:
	var list: Array = _objects()
	var best: int = -1
	var best_ticket: int = 0
	for index in range(list.size()):
		var ticket: int = int((list[index] as Dictionary).get("refill", 0))
		if ticket > 0 and not _taken.has(ticket) and (best < 0 or ticket < best_ticket):
			best = index
			best_ticket = ticket
	if best >= 0:
		_plan_refill(best, best_ticket)
		return
	if absf(_server.position.z - clampf(home_z, lane_min_z, lane_max_z)) > 0.05 or absf(_server.position.x - lane_x) > 0.05:
		_steps.append(["walk", home_z])
	_steps.append(["turn", counter_yaw])
	_steps.append(["wait", 0.25])


func _plan_refill(index: int, ticket: int) -> void:
	_taken[ticket] = true
	_job_index = index
	_job_ticket = ticket
	var object: Dictionary = _objects()[index]
	var source: Array = _source_for(str(object.kind))
	var spot: Vector3 = _local_home(object)
	_steps.append(["walk", float(source[1])])
	_steps.append(["side", float(source[5])])
	_steps.append(["turn", float(source[2])])
	_steps.append(["reach", float(source[3]), str(object.kind), int(object.get("slot", 0)), source[4]])
	_steps.append(["walk", spot.z])
	_steps.append(["side", serve_x])
	_steps.append(["turn", counter_yaw])
	_steps.append(["place", spot])
	_steps.append(["handoff"])


## 소품 종류 → 꺼내 오는 곳. 맥주잔·슬러시 = 꼭지(디스펜서) · 병 = 선반 · 그 밖의 음식 = 전자레인지.
func _source_for(kind: String) -> Array:
	var group: String = "kitchen"
	if kind in ["mug", "slushie"]:
		group = "tap"
	elif kind == "bottle":
		group = "shelf"
	for source: Array in sources:
		if str(source[0]) == group:
			return source
	return sources[0]


## 소품 제자리(라운지 좌표) → 이 노드 좌표.
func _local_home(object: Dictionary) -> Vector3:
	var lounge := _lounge_world()
	var home: Vector3 = object.home
	return to_local(lounge.to_global(home)) if lounge != null else home


## 채우기가 취소됐다(누가 그 소품을 다시 집음 · 테마 바뀜): 든 것을 치우고 서 있던 자리로.
func _abort() -> void:
	if _carried != null and is_instance_valid(_carried):
		_carried.queue_free()
	_carried = null
	_sliding = false
	_steps.clear()
	_step_time = 0.0
	_job_index = -1
	_job_ticket = 0
	_server.set("reaching", false)
	_flash.light_energy = 0.0


func _run_step(delta: float) -> void:
	var step: Array = _steps[0]
	_step_time += delta
	var done := false
	match str(step[0]):
		"wait":
			_server.set("walk_ratio", 0.0)
			done = _step_time >= float(step[1])
		"walk":
			# 통로(lane_x)로 돌아가며 z 를 따라 걷는다. 걷는 쪽을 본다.
			var target := Vector3(lane_x, _server.position.y, clampf(float(step[1]), lane_min_z, lane_max_z))
			done = _move_to(target, delta, true)
		"side":
			# 카운터·주방 쪽으로 반걸음 다가서기(또는 통로로 물러나기). 몸 방향은 그대로 두고 발만 옮긴다.
			var target := Vector3(float(step[1]), _server.position.y, _server.position.z)
			done = _move_to(target, delta, false)
		"turn":
			_server.set("walk_ratio", 0.0)
			done = _turn_towards(float(step[1]), delta)
		"reach":
			# 손을 뻗고(꼭지 당기기 · 선반에서 병 꺼내기 · 전자레인지 문 열기) 기다린다. 반쯤 지나 손에 새것이 생긴다.
			_server.set("reaching", _step_time < float(step[1]) * 0.85)
			var light_at: Vector3 = step[4]
			if light_at != Vector3.ZERO:
				_flash.position = light_at
				_flash.light_energy = 1.4 if _step_time < float(step[1]) * 0.7 else 0.0
			if _carried == null and _step_time >= float(step[1]) * 0.5:
				_carried = _make_item(str(step[2]), int(step[3]))
			done = _step_time >= float(step[1])
			if done:
				_server.set("reaching", false)
				_flash.light_energy = 0.0
		"place":
			# 팔을 뻗으며 손에 든 것을 제자리로 미끄러뜨려 내려놓는다(라운지 소품처럼 똑바로 선 방향으로).
			_server.set("reaching", true)
			var spot: Vector3 = step[1]
			if _carried != null:
				if not _sliding:
					_sliding = true
					_slide_from = _carried.position
				var t: float = smoothstep(0.0, PLACE_SECONDS, _step_time)
				_carried.position = _slide_from.lerp(spot, t)
				_carried.rotation.y = lerp_angle(_server.rotation.y, 0.0, t)
			if _step_time >= PLACE_SECONDS:
				if _carried != null:
					_carried.position = spot
					_carried.rotation = Vector3.ZERO
				_sliding = true
				_server.set("reaching", false)
				# 방장 화면: 진짜 소품을 제자리로(LoungeWorld.refill_done). 다른 화면은 방장 꾸러미가 오면 보인다.
				var lounge := _lounge_world()
				if lounge != null and lounge.has_method("refill_done"):
					var session: Variant = lounge.get("session")
					if session != null and bool(session.call("is_host")):
						lounge.call("refill_done", _job_index, _job_ticket)
				_job_index = -1
				_job_ticket = 0
				done = true
		"handoff":
			# 진짜 소품이 제자리에 나타나면(또는 HANDOFF_SECONDS 뒤) 손에 들고 온 것을 지운다 — 두 개가 겹쳐 보이지 않게.
			_server.set("walk_ratio", 0.0)
			var shown: bool = _step_time >= HANDOFF_SECONDS or _carried == null
			if not shown and _step_time > 0.05:
				shown = _real_prop_back()
			if shown:
				if _carried != null and is_instance_valid(_carried):
					_carried.queue_free()
				_carried = null
				_sliding = false
				done = true
	if done:
		_steps.pop_front()
		_step_time = 0.0


## 손에 든 것과 같은 자리에 진짜 소품이 돌아왔는가(채우기 번호가 지워지고 제자리에 있다).
func _real_prop_back() -> bool:
	if _carried == null:
		return true
	var list: Array = _objects()
	for object: Dictionary in list:
		if int(object.get("refill", 0)) == 0 and _local_home(object).distance_to(_carried.position) < 0.03 \
				and (object.position as Vector3).distance_to(object.home) < 0.03 and int(object.holder) == 0:
			return true
	return false


## target(부모 좌표)까지 걷는다. face = 걷는 쪽으로 몸을 돌릴지(모델 정면 = -Z → 방향 d 를 보는 yaw = atan2(-d.x, -d.z)).
## 도착하면 true.
func _move_to(target: Vector3, delta: float, face: bool) -> bool:
	var here: Vector3 = _server.position
	var gap := Vector3(target.x - here.x, 0, target.z - here.z)
	if gap.length() < 0.02:
		_server.position = Vector3(target.x, here.y, target.z)
		_server.set("walk_ratio", 0.0)
		return true
	var move: Vector3 = gap.normalized() * minf(gap.length(), walk_speed * delta)
	_server.position = here + move
	if face:
		_turn_towards(atan2(-gap.x, -gap.z), delta)
	# 옆걸음은 짧아서 걷기 모션을 반만 튼다.
	_server.set("walk_ratio", walk_speed / PLAYER_TOP_SPEED * (1.0 if face else 0.5))
	return false


## 몸을 yaw 쪽으로 돌린다. 다 돌았으면 true.
func _turn_towards(yaw: float, delta: float) -> bool:
	var now: float = _server.rotation.y
	var next: float = lerp_angle(now, yaw, 1.0 - exp(-TURN_RATE * delta))
	_server.rotation.y = next
	return absf(wrapf(yaw - next, -PI, PI)) < 0.05


## 들고 있는 물건을 오른손 아래에 붙인다(몸 방향으로 똑바로 세운다). 내려놓는 중·내려놓은 뒤에는 따라가지 않는다.
func _follow_hand() -> void:
	if _carried == null or not is_instance_valid(_carried):
		_carried = null
		return
	if _sliding:
		return
	_carried.position = _hand_point()
	_carried.rotation.y = _server.rotation.y


func _on_skeleton_updated() -> void:
	# 트리 이탈 뒤 도착한 뼈 갱신은 전역 좌표를 읽지 않는다.
	if not is_inside_tree() or not is_instance_valid(_skeleton) or not _skeleton.is_inside_tree() or _hand < 0:
		return
	_hand_at = to_local((_skeleton.global_transform * _skeleton.get_bone_global_pose(_hand)).origin) + Vector3(0, -HAND_DROP, 0)
	_follow_hand()


## 오른손 바로 아래(이 노드 기준). 뼈를 못 찾으면 가슴 앞.
func _hand_point() -> Vector3:
	if _skeleton != null and _hand >= 0 and _hand_at != Vector3.ZERO:
		return _hand_at
	return _server.position + Vector3(0, 1.0, 0) - _server.basis.z * 0.3


## 손에 생기는 새 소품 — 라운지 소품과 같은 모양(game/lounge/prop_looks.gd make)이라 내려놓은 자리에서 진짜 소품과 겹쳐 바뀌어도 티가 안 난다.
func _make_item(kind: String, slot: int) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Refill"
	add_child(holder, false, Node.INTERNAL_MODE_BACK)
	var looks: GDScript = load(PROP_LOOKS_PATH)
	var model := looks.call("make", kind, slot) as Node3D
	if model == null:
		holder.queue_free()
		return null
	holder.add_child(model)
	return holder
