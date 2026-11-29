extends Node
## [2026-11-29 사용자 요청 ④] "가끔씩 NPC 가 돌아다니면서 플레이어를 방해함. 계속 앉아 있는 게 아님.
##   옆에 와서 말을 계속 하거나 술병을 던지거나 다트판 앞으로 돌아다님.
##   (음식을 가지고 다니다 플레이어가 가져가면 화내든지 또는 음식을 던지든지, 싸다구 때리러 가든지 랜덤)"
##
## 손님 NPC(펍 Guest_* · 오락실 ArcadeGuest_*) 중 하나가 ROAM_EVERY 초마다 일어나 아래 넷 중 하나를 한다(바텐더·직원은 일한다).
##   CHAT  수다쟁이: 플레이어 옆에 붙어 말풍선으로 계속 말을 건다. 플레이어가 움직이면 따라간다.
##   THROW 장난꾼: 술병·음식을 들고 3~4m 앞까지 와서 던진다. 맞으면 화면에 묻고 잠깐 멈칫(넘어지지는 않는다).
##   BLOCK 취객: 다트 차례(조준 중)에 과녁 앞 다트 홀을 비틀비틀 가로지른다. 다트에 맞으면 박히고 화내며 달려온다.
##   CARRY 먹보: 음식을 들고 어슬렁거린다. 플레이어가 F 로 뺏으면 랜덤 — 화만 냄 · 다른 음식을 집어 던짐 · 달려와 싸대기.
## 모든 판정·결정은 방장이 한다(AGENTS: 방장 권한). 걷는 자리·몸 방향·앉음은 LoungeWorld 상태("roam")에 실어
## 0.1초마다 보내고 다른 화면은 부드럽게 따라간다. 말풍선·던지는 몸짓은 "npc_plan" 이벤트로 모두 같은 순간에 보인다.
## 길 찾기: 방 바닥을 NAV_STEP 격자로 나눠 가구(충돌 층 1)와 안 겹치는 점만 남기고, 이웃끼리 무릎·가슴 높이 광선이
## 안 막히면 잇는다(AStar3D). 찾은 길은 보이는 점끼리 건너뛰어 곧게 편다. 테마가 바뀌면(가구가 다르다) 다시 만든다.
## 방장 설정 "NPC 장난"(RoomSettings.npc_mischief)을 끄면 새로 일어나지 않고 돌아다니던 손님도 자리로 돌아간다.

const NpcIdle = preload("res://art/pub/npc_idle.gd")

## 손님이 든 소품의 holder 값: NPC_HOLDER − 손님 번호(guests() 순서). 사람(양수)·봇(−1 ~ −8)과 겹치지 않는다.
const NPC_HOLDER: int = -100
## 손님이 들고 다니는 음식(LoungeWorld.FOOD 와 같은 목록) · 싸대기 거리(LoungeWorld.NPC_SLAP_REACH 와 같은 값).
const SNACKS: Array[String] = ["burger", "fries", "hotdog", "donut", "pie", "slushie"]
const SLAP_REACH: float = 5.5
## 다음 손님이 일어나기까지(초, 무작위 범위) · 처음 한 번은 FIRST_DELAY 뒤.
const ROAM_EVERY := Vector2(16.0, 30.0)
const FIRST_DELAY: float = 9.0
## 한꺼번에 돌아다니는 손님 수.
const MAX_ROAMERS: int = 2
## 걷는 빠르기(m/s). 취객은 느리고 비틀거린다. 선수 최고 속도(3.8) 대비로 걷기 모션 빠르기가 정해진다.
const SPEED := {"chat": 1.25, "throw": 1.4, "block": 0.75, "carry": 0.95, "back": 1.2}
const PLAYER_TOP_SPEED: float = 3.8
## 일어나기·앉기 시간(초).
const RISE_SECONDS: float = 0.55
## 수다: 말 거는 시간 · 말풍선 간격 · 붙어 서는 거리(옆으로).
const CHAT_SECONDS: float = 9.0
const CHAT_EVERY: float = 1.9
const CHAT_SIDE: float = 0.75
## 장난 던지기: 상대에게서 떨어져 서는 거리 · 겨누는 시간.
const THROW_RANGE := Vector2(2.8, 4.0)
const THROW_AIM: float = 0.7
## 먹보: 어슬렁거리며 서는 곳 수 · 한 곳에 서 있는 시간.
const CARRY_STOPS: int = 3
const CARRY_WAIT := Vector2(3.0, 5.0)
## 길 격자 간격(m) · 몸 반지름(가구 겹침 검사).
const NAV_STEP: float = 0.8
const BODY_RADIUS: float = 0.3
## 취객이 가로지르는 과녁 앞 점들(다트 홀 안, 투척선 TableView.THROW_LINE_Z = −3.6 보다 과녁 쪽).
## 과녁 가운데가 높이 2.6m 라 다트는 올라가며 난다 → 던지는 사람에게서 1.5m 쯤 넘게 떨어지면 머리 위로 지나간다.
## 2026-11-29 실측(선 뒤 z −3.15 에서 던짐): 손님이 z −4.0 ~ −4.6 이면 막히고 −4.9 부터는 머리 위로 통과(50점).
## 그래서 투척선 바로 앞(z −3.95 ~ −4.5, 몸 반지름만큼 선에서 떨어진 곳)만 오락가락한다 → 가로지를 때마다 진짜로 막힌다.
## 취객이 던지는 줄(던지는 사람 → 과녁 가운데)을 건널 때 그 줄 위에서 비틀거리며 멈추는 시간(초) · 멈추는 횟수.
## 다트는 머리 꼭대기 높이(1.6~1.7m)로 지나가서 손님이 줄에서 20cm 만 비켜도 머리 옆으로 빠진다(2026-11-29 실측:
## x 0.29m 비켜 선 손님은 못 막음). 그냥 지나가기만 하면 막을 틈이 거의 없으므로, 처음 두 번은 줄 위에서 잠깐 멈춘다
## → 던지는 사람은 "기다릴까, 지금 던질까"를 고른다(진짜 방해). 세 번째부터는 그냥 지나간다(너무 오래 막지 않게).
const BLOCK_PAUSE: float = 1.5
const BLOCK_PAUSES: int = 2
const BLOCK_POINTS: Array[Vector3] = [Vector3(-2.4, 0, -4.3), Vector3(1.9, 0, -4.0), Vector3(-1.7, 0, -4.5), Vector3(2.2, 0, -4.2), Vector3(-0.5, 0, -3.95), Vector3(0.4, 0, -4.4)]

const LINES := {
	"chat": ["어이 친구, 다트 좀 던지나?", "내가 왕년에 불만 쏘던 사람이야", "그거 그렇게 잡는 거 아닌데~", "한 잔 사 줄 거지?",
		"저 사람 반칙하는 거 봤어?", "내 얘기 좀 들어 봐…", "손목! 손목에 힘 빼!", "흐흐, 오늘 운 좋아 보이네", "나 때는 말이야~"],
	"block": ["여기가 화장실인가?", "어? 여기 뭐 하는 데야~", "딸꾹!", "잠깐만 지나갈게~", "과녁이 두 개로 보이네…"],
	"throw": ["받아라~!", "이거나 먹어라!", "선물이야!"],
	"carry": ["음~ 맛있다", "이건 내 거야", "한 입 줄까? 안 줘~", "냠냠"],
	"angry": ["야! 내 거야!", "그거 내 거라고!!", "돌려놔!"],
	"hit": ["아야! 누가 쐈어!", "내 엉덩이에 다트가!", "으악!"],
}

var lounge: Node3D
## 방장: 돌아다니는 손님 기록(손님 노드 → 기록 사전).
var _roams: Dictionary = {}
var _cooldown: float = FIRST_DELAY
var _nav: AStar3D
var _nav_theme: int = -2
var _rng := RandomNumberGenerator.new()
## 모든 화면: 방장이 보낸 자리(손님 경로 → [x, y, z, yaw, walk, seated, pointing]) · 다른 화면이 기억해 둔 원래 자리.
var _shown: Dictionary = {}
var _homes: Dictionary = {}


func _ready() -> void:
	_rng.randomize()


## 돌아다닐 수 있는 손님(지금 테마에 보이는 Guest_* · ArcadeGuest_*). 이름순 — 모든 화면이 같은 번호를 쓴다(NPC_HOLDER).
func guests() -> Array[Node3D]:
	var list: Array[Node3D] = []
	for npc: Node3D in lounge.call("_npcs"):
		var title: String = String(npc.name)
		if title.begins_with("Guest_") or title.begins_with("ArcadeGuest_"):
			list.append(npc)
	list.sort_custom(func(a: Node3D, b: Node3D) -> bool: return String(a.name) < String(b.name))
	return list


## 소품 holder 값 → 그 소품을 든 손님(없으면 null).
func npc_for_holder(holder: int) -> Node3D:
	if holder > NPC_HOLDER: return null
	var list: Array[Node3D] = guests()
	var slot: int = NPC_HOLDER - holder
	return list[slot] if slot >= 0 and slot < list.size() else null


func roaming(npc: Node3D) -> bool:
	return _roams.has(npc) or _shown.has(_path_of(npc))


func _path_of(npc: Node3D) -> String:
	return String(lounge.game.get_path_to(npc))


# ─────────────────────────────── 방장: 고르고 움직이기 ───────────────────────────────

func enabled() -> bool:
	var settings: RoomSettings = lounge.session.room.settings
	return settings.social_lobby and bool(settings.get("npc_mischief"))


## LoungeWorld._physics_process(방장)가 매 물리 프레임 부른다.
func step(delta: float) -> void:
	for key: Variant in _roams.keys():
		if not is_instance_valid(key):
			_roams.erase(key)
		# 테마가 바뀌면 방 그림(손님 포함)이 통째로 다시 만들어진다 — 옛 손님은 트리 밖으로 빠진 채 지워질 차례를 기다린다.
		# (트리 밖 노드는 is_visible_in_tree 가 true 를 돌려줄 수 있어 is_inside_tree 를 먼저 본다.)
		elif not (key as Node3D).is_inside_tree() or not (key as Node3D).is_visible_in_tree():
			_finish(_roams[key])
	if not enabled():
		for npc: Node3D in _roams.keys():
			var roam: Dictionary = _roams[npc]
			if str(roam.phase) not in ["back", "sit"]: _go_back(roam)
	else:
		_cooldown -= delta
		if _cooldown <= 0.0:
			_cooldown = _rng.randf_range(ROAM_EVERY.x, ROAM_EVERY.y)
			if _roams.size() < MAX_ROAMERS: _start_roam()
	for npc: Node3D in _roams.keys():
		var roam: Dictionary = _roams[npc]
		# 화내는 중(맞음·뺏김 보복)에는 NpcIdle 이 몸을 움직인다 — 끝나면 그 자리에서 이어 간다.
		if bool(npc.get("reacting")):
			roam.pos = npc.global_position
			continue
		_advance(roam, delta)
		if not _roams.has(npc):
			continue
		_apply(npc, roam.pos, float(roam.yaw), float(roam.walk), bool(roam.seated), bool(roam.get("pointing", false)))
		# 든 소품 자리 = 손(조준 판정 LoungeWorld.focus 의 "steal" 이 이 자리를 본다).
		var prop: int = int(roam.prop)
		if prop >= 0 and prop < lounge.objects.size() and int(lounge.objects[prop].holder) <= NPC_HOLDER:
			var hand: Vector3 = npc.call("hand_point")
			lounge.objects[prop].position = hand.snapped(Vector3.ONE * 0.02)


## 시험·촬영용: 지금 바로 손님 하나를 mode 로 일으킨다(mode 빈 문자열이면 무작위). 시작했으면 true.
func start_now(mode: String = "", target_id: int = 0, npc: Node3D = null) -> bool:
	return _start_roam(mode, target_id, npc)


func _start_roam(force_mode: String = "", force_target: int = 0, force_npc: Node3D = null) -> bool:
	var free: Array[Node3D] = []
	for npc in guests():
		if not _roams.has(npc) and not bool(npc.get("reacting")):
			free.append(npc)
	if force_npc != null:
		free.clear()
		free.append(force_npc)
	if free.is_empty(): return false
	var npc: Node3D = free[_rng.randi_range(0, free.size() - 1)]
	var targets: Array = _targets()
	if targets.is_empty() and force_target == 0: return false
	var target_id: int = force_target if force_target != 0 else int(targets[_rng.randi_range(0, targets.size() - 1)])
	var modes: Array[String] = ["chat"]
	if lounge.session.room.settings.props_enabled: modes.append_array(["carry", "throw"])
	var phase: int = lounge.game.controller.state.phase
	if phase == MatchState.Phase.AIMING: modes.append_array(["block", "block"])
	var mode: String = force_mode if not force_mode.is_empty() else modes[_rng.randi_range(0, modes.size() - 1)]
	# 취객은 지금 던지는 사람의 줄을 막으러 간다(무작위 대상이 아니라).
	if mode == "block" and force_target == 0 and lounge.game.controller.state.active_player() != null:
		target_id = int(lounge.game.controller.state.active_player().peer_id)
	var prop: int = -1
	if mode in ["throw", "carry"]:
		prop = _grab_prop(npc, mode)
		if prop < 0: mode = "chat"
	_ensure_nav()
	var home: Transform3D = npc.transform
	var stand: Vector3 = _stand_spot(npc)
	var roam := {"npc": npc, "mode": mode, "target": target_id, "phase": "rise", "t": 0.0, "home": home, "home_seated": bool(npc.get("seated")),
		"stand": stand, "from": npc.global_position, "pos": npc.global_position, "yaw": npc.global_rotation.y, "walk": 0.0,
		"seated": bool(npc.get("seated")), "path": PackedVector3Array(), "prop": prop, "said": 0.0, "lines": 0, "stops": 0, "repath": 0.0}
	_roams[npc] = roam
	if prop >= 0:
		var object: Dictionary = lounge.objects[prop]
		object.holder = NPC_HOLDER - guests().find(npc)
		object.position = npc.call("hand_point")
	return true


## 노릴 사람: 쓰러지지 않은 사람·봇(라운지·다트 홀 어디든). 앉아 있으면 수다만 걸기 좋다.
func _targets() -> Array:
	var list: Array = []
	for peer_id in lounge.game.actors:
		var actor: PlayerView = lounge.game.actors[peer_id]
		if actor != null and actor.visible and not actor.fallen:
			list.append(int(peer_id))
	return list


## 손님 손에 쥐여 줄 소품(바 위 음식·병 중 지금 쓸 수 있는 것). 던지기는 병도 좋고, 먹보는 음식만.
func _grab_prop(npc: Node3D, mode: String) -> int:
	var choices: Array[int] = []
	for index in range(lounge.objects.size()):
		var kind: String = lounge.objects[index].kind
		var fits: bool = kind in SNACKS or (mode == "throw" and kind == "bottle")
		if fits and lounge.call("_usable", index):
			choices.append(index)
	if choices.is_empty(): return -1
	return choices[_rng.randi_range(0, choices.size() - 1)]


## 의자에서 일어나 설 바닥 자리: 앉은 자리에서 몸 앞(바·테이블 반대쪽 = 등 뒤)으로 0.55m. 서 있던 손님은 제자리.
func _stand_spot(npc: Node3D) -> Vector3:
	var base := Vector3(npc.global_position.x, 0.0, npc.global_position.z)
	if not bool(npc.get("seated")): return base
	var back: Vector3 = npc.global_basis.z
	back.y = 0.0
	return base + back.normalized() * 0.55


func _advance(roam: Dictionary, delta: float) -> void:
	roam.t = float(roam.t) + delta
	var npc: Node3D = roam.npc
	var mode: String = roam.mode
	var target: PlayerView = lounge.game.actors.get(int(roam.target))
	match str(roam.phase):
		"rise":
			var k: float = smoothstep(0.0, 1.0, float(roam.t) / RISE_SECONDS)
			roam.seated = false
			roam.pos = (roam.from as Vector3).lerp(roam.stand, k)
			roam.walk = 0.3
			if float(roam.t) >= RISE_SECONDS:
				_head_out(roam, target)
		"go":
			roam.repath = float(roam.repath) - delta
			# 수다쟁이는 상대가 멀어지면 다시 길을 찾는다(따라다니기).
			if mode == "chat" and target != null and float(roam.repath) <= 0.0:
				roam.repath = 1.0
				var goal: Vector3 = _chat_spot(target)
				var path: PackedVector3Array = roam.path
				if path.is_empty() or path[path.size() - 1].distance_to(goal) > 1.0:
					roam.path = _find_path(roam.pos, goal)
			# 취객: 던지는 줄을 건너는 순간 잠깐 멈춰 비틀거린다(_block_pause).
			if mode == "block" and _block_pause(roam, target, delta):
				return
			if _walk(roam, delta, float(SPEED.get(mode, 1.1))):
				_arrive(roam, target)
		"act":
			_act(roam, target, delta)
		"back":
			if _walk(roam, delta, float(SPEED.back)):
				roam.phase = "sit"
				roam.t = 0.0
				roam.from = roam.pos
		"sit":
			var home: Transform3D = roam.home
			var parent := npc.get_parent() as Node3D
			var home_world: Vector3 = parent.global_transform * home.origin if parent != null else home.origin
			var k: float = smoothstep(0.0, 1.0, float(roam.t) / RISE_SECONDS)
			roam.pos = (roam.from as Vector3).lerp(home_world, k)
			roam.yaw = lerp_angle(float(roam.yaw), (parent.global_basis * home.basis).get_euler().y if parent != null else home.basis.get_euler().y, k)
			roam.walk = 0.0
			roam.seated = bool(roam.home_seated) and k > 0.5
			if float(roam.t) >= RISE_SECONDS:
				_finish(roam)


## 일어선 뒤 첫 목적지로 길을 잡는다.
func _head_out(roam: Dictionary, target: PlayerView) -> void:
	roam.phase = "go"
	roam.t = 0.0
	var goal: Vector3 = roam.stand
	match str(roam.mode):
		"chat":
			if target != null: goal = _chat_spot(target)
		"throw":
			if target != null: goal = _throw_spot(target, roam.pos)
		"block":
			roam.path = PackedVector3Array()
			var path: PackedVector3Array = _find_path(roam.pos, BLOCK_POINTS[0])
			for index in range(1, BLOCK_POINTS.size()):
				path.append(BLOCK_POINTS[index])
			roam.path = path
			say(roam.npc, "block")
			return
		"carry":
			goal = _random_spot(roam.pos)
			say(roam.npc, "carry")
	roam.path = _find_path(roam.pos, goal)


func _arrive(roam: Dictionary, target: PlayerView) -> void:
	roam.phase = "act"
	roam.t = 0.0
	roam.walk = 0.0
	match str(roam.mode):
		"block":
			_go_back(roam)
		"carry":
			roam.wait = _rng.randf_range(CARRY_WAIT.x, CARRY_WAIT.y)


func _act(roam: Dictionary, target: PlayerView, delta: float) -> void:
	var npc: Node3D = roam.npc
	match str(roam.mode):
		"chat":
			if target == null or float(roam.t) >= CHAT_SECONDS:
				_go_back(roam)
				return
			_face(roam, target.global_position, delta)
			roam.pointing = fmod(float(roam.t), 2.6) < 0.5
			if float(roam.t) - float(roam.said) >= CHAT_EVERY or int(roam.lines) == 0:
				roam.said = roam.t
				roam.lines = int(roam.lines) + 1
				say(npc, "chat")
			# 상대가 멀어지면 따라간다.
			if Vector2(target.global_position.x - roam.pos.x, target.global_position.z - roam.pos.z).length() > 1.7:
				roam.phase = "go"
				roam.path = _find_path(roam.pos, _chat_spot(target))
		"throw":
			if target == null or int(roam.prop) < 0:
				_go_back(roam)
				return
			_face(roam, target.global_position, delta)
			if float(roam.t) >= THROW_AIM and not bool(roam.get("thrown", false)):
				roam.thrown = true
				say(npc, "throw")
				_send_plan({"type": "throw", "npc": _path_of(npc)})
				var index: int = roam.prop
				roam.prop = -1
				get_tree().create_timer(NpcIdle.THROW_RELEASE).timeout.connect(_release_throw.bind(npc, index, int(roam.target)))
			if float(roam.t) >= THROW_AIM + 1.0:
				_go_back(roam)
		"carry":
			roam.pointing = false
			if float(roam.t) >= float(roam.get("wait", 3.0)):
				roam.stops = int(roam.stops) + 1
				if int(roam.stops) >= CARRY_STOPS:
					_go_back(roam)
				else:
					roam.phase = "go"
					roam.t = 0.0
					roam.path = _find_path(roam.pos, _random_spot(roam.pos))
					if _rng.randf() < 0.5: say(npc, "carry")


## [방장] 장난 던지기를 놓는 순간. 소품을 상대에게 포물선으로 던진다(맞으면 화면 묻음 + 짧은 멈칫).
func _release_throw(npc: Node3D, index: int, target_id: int) -> void:
	if not is_instance_valid(npc) or index < 0 or index >= lounge.objects.size():
		return
	lounge.call("npc_prank_throw", npc, index, target_id)


func _go_back(roam: Dictionary) -> void:
	roam.phase = "back"
	roam.t = 0.0
	roam.pointing = false
	roam.path = _find_path(roam.pos, roam.stand)


## 자리로 돌아와 앉았다: 든 소품은 제자리로, 원래 자세로.
func _finish(roam: Dictionary) -> void:
	var npc: Node3D = roam.npc
	var prop: int = int(roam.prop)
	if prop >= 0 and prop < lounge.objects.size() and int(lounge.objects[prop].holder) <= NPC_HOLDER:
		var object: Dictionary = lounge.objects[prop]
		object.holder = 0
		object.position = object.home
		object.lying = false
	npc.transform = roam.home
	npc.set("seated", bool(roam.home_seated))
	npc.set("roaming", false)
	npc.set("talking", false)
	npc.set("walk_ratio", 0.0)
	_roams.erase(npc)


## 뺏겼다(LoungeWorld._accept "take" 가 NPC 손의 소품을 사람에게 넘긴 뒤 부른다). 랜덤 반응을 돌려준다.
func on_stolen(index: int, thief_id: int) -> String:
	for npc: Node3D in _roams.keys():
		var roam: Dictionary = _roams[npc]
		if int(roam.prop) != index: continue
		roam.prop = -1
		var thief: PlayerView = lounge.game.actors.get(thief_id)
		var reactions: Array[String] = ["angry", "throw", "slap"]
		var pick: String = reactions[_rng.randi_range(0, reactions.size() - 1)]
		if pick == "slap" and (thief == null or npc.global_position.distance_to(thief.global_position) > SLAP_REACH):
			pick = "throw"
		say(npc, "angry")
		lounge.call("npc_retaliate", npc, thief_id, pick)
		_go_back(roam)
		return pick
	return ""


# ─────────────────────────────── 자리·길 ───────────────────────────────

## 상대 오른쪽 옆(바라보는 쪽 기준) CHAT_SIDE m. 막혀 있으면 왼쪽.
func _chat_spot(target: PlayerView) -> Vector3:
	var right: Vector3 = Basis(Vector3.UP, target.rotation.y) * Vector3.RIGHT
	var base := Vector3(target.global_position.x, 0, target.global_position.z)
	for side: float in [1.0, -1.0]:
		var spot: Vector3 = base + right * side * CHAT_SIDE
		if _free(spot): return spot
	return base + right * CHAT_SIDE


## 상대에게서 THROW_RANGE 만큼 떨어진, 가슴 높이로 막힘 없이 보이는 자리(지금 자리 쪽부터 찾는다).
func _throw_spot(target: PlayerView, from: Vector3) -> Vector3:
	var base := Vector3(target.global_position.x, 0, target.global_position.z)
	var toward: Vector3 = Vector3(from.x - base.x, 0, from.z - base.z)
	var start_angle: float = atan2(toward.z, toward.x) if toward.length() > 0.1 else 0.0
	var space := lounge.get_world_3d().direct_space_state
	for step in range(12):
		var angle: float = start_angle + floorf(step * 0.5) * 0.5 * (1.0 if step % 2 == 0 else -1.0)
		var spot: Vector3 = base + Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(THROW_RANGE.x, THROW_RANGE.y)
		if not _free(spot): continue
		var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.5, base + Vector3.UP * 1.3, 1)
		if space.intersect_ray(ray).is_empty(): return spot
	return base + Vector3(cos(start_angle), 0, sin(start_angle)) * THROW_RANGE.x


## 라운지 안 아무 빈자리(먹보가 어슬렁거릴 곳).
func _random_spot(from: Vector3) -> Vector3:
	_ensure_nav()
	var ids: PackedInt64Array = _nav.get_point_ids()
	for _try in range(12):
		var spot: Vector3 = _nav.get_point_position(ids[_rng.randi_range(0, ids.size() - 1)])
		if TableView.LOUNGE.has_point(Vector2(spot.x, spot.z)) and spot.distance_to(from) > 2.0:
			return spot
	return from


## 몸이 들어갈 자리인가(가구와 안 겹침).
func _free(spot: Vector3) -> bool:
	var space := lounge.get_world_3d().direct_space_state
	var shape := CylinderShape3D.new()
	shape.radius = BODY_RADIUS
	shape.height = 1.1
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	query.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.75)
	return space.intersect_shape(query, 1).is_empty()


## 길 격자(방장). 테마가 바뀌면 다시 만든다.
func _ensure_nav() -> void:
	var theme: int = lounge.session.room.settings.theme_id
	if _nav != null and _nav_theme == theme: return
	_nav_theme = theme
	_nav = AStar3D.new()
	var ids := {}
	var next_id: int = 0
	for rect: Rect2 in [TableView.LOUNGE, TableView.DART_HALL]:
		var x0: int = ceili(rect.position.x / NAV_STEP)
		var x1: int = floori(rect.end.x / NAV_STEP)
		var z0: int = ceili(rect.position.y / NAV_STEP)
		var z1: int = floori(rect.end.y / NAV_STEP)
		for gx in range(x0, x1 + 1):
			for gz in range(z0, z1 + 1):
				var key := Vector2i(gx, gz)
				if ids.has(key): continue
				var spot := Vector3(gx * NAV_STEP, 0, gz * NAV_STEP)
				if not _free(spot): continue
				_nav.add_point(next_id, spot)
				ids[key] = next_id
				next_id += 1
	var space := lounge.get_world_3d().direct_space_state
	for key: Vector2i in ids:
		for offset: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
			var other: Vector2i = key + offset
			if not ids.has(other): continue
			var a: Vector3 = _nav.get_point_position(ids[key])
			var b: Vector3 = _nav.get_point_position(ids[other])
			if _clear(space, a, b): _nav.connect_points(ids[key], ids[other])


func _clear(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	for height: float in [0.35, 1.0]:
		var ray := PhysicsRayQueryParameters3D.create(a + Vector3.UP * height, b + Vector3.UP * height, 1)
		if not space.intersect_ray(ray).is_empty(): return false
	return true


## from → to 길(끝점 포함). 격자 길을 찾은 뒤 서로 보이는 점끼리 건너뛰어 곧게 편다. 못 찾으면 곧장.
func _find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	_ensure_nav()
	var flat_from := Vector3(from.x, 0, from.z)
	var flat_to := Vector3(to.x, 0, to.z)
	if _nav.get_point_count() == 0: return PackedVector3Array([flat_to])
	var a: int = _nav.get_closest_point(flat_from)
	var b: int = _nav.get_closest_point(flat_to)
	var raw: PackedVector3Array = _nav.get_point_path(a, b)
	raw.append(flat_to)
	var space := lounge.get_world_3d().direct_space_state
	var smooth := PackedVector3Array()
	var here: Vector3 = flat_from
	var index: int = 0
	while index < raw.size():
		var far: int = index
		for look in range(mini(raw.size() - 1, index + 8), index, -1):
			if _clear(space, here, raw[look]):
				far = look
				break
		smooth.append(raw[far])
		here = raw[far]
		index = far + 1
	return smooth


## 길을 따라 걷는다. 다 왔으면 true. 취객은 좌우로 비틀거린다.
func _walk(roam: Dictionary, delta: float, speed: float) -> bool:
	var path: PackedVector3Array = roam.path
	var pos: Vector3 = roam.pos
	if path.is_empty():
		roam.walk = 0.0
		return true
	var goal: Vector3 = path[0]
	var gap := Vector3(goal.x - pos.x, 0, goal.z - pos.z)
	var drunk: bool = str(roam.mode) == "block" and str(roam.phase) == "go"
	if gap.length() < 0.08:
		path.remove_at(0)
		roam.path = path
		return path.is_empty()
	var dir: Vector3 = gap.normalized()
	if drunk:
		dir = (dir + Basis(Vector3.UP, PI / 2) * dir * sin(float(roam.t) * 2.6) * 0.55).normalized()
	var move: Vector3 = dir * minf(gap.length(), speed * delta)
	roam.pos = Vector3(pos.x + move.x, 0.0, pos.z + move.z)
	roam.yaw = lerp_angle(float(roam.yaw), atan2(-dir.x, -dir.z), 1.0 - exp(-8.0 * delta))
	roam.walk = speed / PLAYER_TOP_SPEED
	return false


## [취객] 던지는 줄을 건넜는지 보고, 건넜으면 줄 위로 붙어 BLOCK_PAUSE 초 멈춘다(처음 BLOCK_PAUSES 번만).
## 멈춘 동안은 true(걷지 않는다) — 몸은 제자리에서 좌우로 기우뚱(몸 방향만 흔든다).
func _block_pause(roam: Dictionary, thrower: PlayerView, delta: float) -> bool:
	var pause: float = float(roam.get("pause", 0.0))
	if pause > 0.0:
		roam.pause = pause - delta
		roam.walk = 0.0
		roam.yaw = float(roam.yaw) + sin(float(roam.t) * 4.5) * 1.1 * delta
		return true
	var pos: Vector3 = roam.pos
	var lane_x: float = _lane_x(thrower, pos.z)
	var side: float = signf(pos.x - lane_x)
	var last: float = float(roam.get("side", side))
	roam.side = side
	var left: int = int(roam.get("pauses", BLOCK_PAUSES))
	# 던지는 사람 앞(과녁 쪽)에서 건널 때만 멈춘다 — 자리에서 다트 홀로 가는 길에 라운지에서 건너는 건 세지 않는다.
	var ahead: bool = thrower == null or not is_instance_valid(thrower) or pos.z < thrower.global_position.z - 0.4
	if side == 0.0 or side == last or left <= 0 or not ahead:
		return false
	roam.pauses = left - 1
	roam.pause = BLOCK_PAUSE
	roam.pos = Vector3(lane_x, 0.0, pos.z)
	roam.walk = 0.0
	if left == BLOCK_PAUSES:
		say(roam.npc, "block")
	return true


## 던지는 사람 → 과녁 가운데 줄이 깊이 z 에서 지나는 x(위에서 본 줄). 던지는 사람이 없으면 과녁 가운데 x.
func _lane_x(thrower: PlayerView, z: float) -> float:
	var board: Vector3 = TableView.BOARD_CENTER
	if thrower == null or not is_instance_valid(thrower):
		return board.x
	var from: Vector3 = thrower.global_position
	var span: float = board.z - from.z
	if absf(span) < 0.01:
		return board.x
	return lerpf(from.x, board.x, clampf((z - from.z) / span, 0.0, 1.0))


func _face(roam: Dictionary, point: Vector3, delta: float) -> void:
	var offset: Vector3 = point - (roam.pos as Vector3)
	if Vector2(offset.x, offset.z).length() < 0.05: return
	roam.yaw = lerp_angle(float(roam.yaw), atan2(-offset.x, -offset.z), 1.0 - exp(-8.0 * delta))


# ─────────────────────────────── 모든 화면: 보이기 ───────────────────────────────

func _apply(npc: Node3D, pos: Vector3, yaw: float, walk: float, seated: bool, pointing: bool) -> void:
	npc.set("roaming", true)
	npc.global_position = pos
	npc.global_rotation.y = yaw
	npc.set("walk_ratio", walk)
	npc.set("seated", seated)
	npc.set("talking", pointing)


## 방장 → 상태에 싣는 모양.
func to_public() -> Dictionary:
	var data := {}
	for npc: Node3D in _roams.keys():
		var roam: Dictionary = _roams[npc]
		var pos: Vector3 = roam.pos
		data[_path_of(npc)] = [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01), snappedf(float(roam.yaw), 0.01),
			snappedf(float(roam.walk), 0.01), bool(roam.seated), bool(roam.get("pointing", false))]
	return data


## 다른 화면: 방장이 보낸 자리를 받는다. 목록에서 빠진 손님은 원래 자리·자세로 돌아간다.
func from_public(data: Dictionary) -> void:
	if lounge.session.is_host(): return
	for path: String in _shown.keys():
		if data.has(path): continue
		var npc := lounge.game.get_node_or_null(NodePath(path)) as Node3D
		if npc != null and _homes.has(path):
			var home: Array = _homes[path]
			npc.transform = home[0]
			npc.set("seated", bool(home[1]))
			npc.set("roaming", false)
			npc.set("talking", false)
			npc.set("walk_ratio", 0.0)
		_homes.erase(path)
		_shown.erase(path)
	for path: String in data:
		var npc := lounge.game.get_node_or_null(NodePath(path)) as Node3D
		if npc == null: continue
		if not _homes.has(path) and not roaming(npc): _homes[path] = [npc.transform, bool(npc.get("seated"))]
		_shown[path] = data[path]


## 다른 화면: 받은 자리로 부드럽게 따라간다(0.1초 간격 꾸러미 사이를 메운다).
func _process(delta: float) -> void:
	if lounge == null or lounge.session == null or lounge.session.is_host(): return
	for path: String in _shown:
		var npc := lounge.game.get_node_or_null(NodePath(path)) as Node3D
		if npc == null or bool(npc.get("reacting")): continue
		var entry: Array = _shown[path]
		var target := Vector3(float(entry[0]), float(entry[1]), float(entry[2]))
		var k: float = 1.0 - exp(-14.0 * delta)
		var pos: Vector3 = target if npc.global_position.distance_to(target) > 2.0 else npc.global_position.lerp(target, k)
		_apply(npc, pos, lerp_angle(npc.global_rotation.y, float(entry[3]), k), float(entry[4]), bool(entry[5]), bool(entry[6]))


## 말풍선(모든 화면). kind = LINES 키.
func say(npc: Node3D, kind: String) -> void:
	var lines: Array = LINES.get(kind, [])
	if lines.is_empty(): return
	_send_plan({"type": "say", "npc": _path_of(npc), "text": str(lines[_rng.randi_range(0, lines.size() - 1)]), "tone": kind})


func _send_plan(data: Dictionary) -> void:
	data["match_id"] = lounge.game.controller.state.match_id
	play_plan(data)
	lounge.session.receive_game_event.rpc("npc_plan", data)


## 모든 화면: 말풍선 띄우기 · 던지는 몸짓.
func play_plan(data: Dictionary) -> void:
	var npc := lounge.game.get_node_or_null(NodePath(str(data.get("npc", "")))) as Node3D
	if npc == null: return
	match str(data.get("type", "")):
		"say":
			var plates: CanvasLayer = lounge.game.name_plates
			if plates != null:
				var tone: String = str(data.get("tone", ""))
				var accent: Color = Color("ff6b6b") if tone in ["angry", "hit"] else (Color("7fe3d1") if tone == "block" else Color("f6c56f"))
				plates.call("say", npc, str(data.get("text", "")), 2.4, accent)
		"throw":
			var motion: Variant = npc.get("_motion")
			if motion != null: (motion as CharacterMotion).play_throw()
