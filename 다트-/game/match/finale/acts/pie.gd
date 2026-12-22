extends "res://game/match/finale/finale_act.gd"
## 파이 던지기: 꼴찌는 다트판 앞 레일 의자에 묶여 A · D 로 좌우로만 피하고, 나머지는 투척선에서 마우스로 겨눠 직접 던진다.
## 덜 맞고 버티면 마지막 대형 파이는 던진 사람들에게 떨어진다. 규칙은 pie_rules.gd, 맞았는지는 방장(pie_game.gd)이 정한다.
##
## [화면이 사람마다 다르다] 던지는 사람 = 자기 머리 위에서 겨눈다(어깨 뒤에 두면 의자가 내 머리에 가려진다) · 꼴찌 = 던지는 사람들 뒤에서 자기를 정면으로 보고,
##   파이가 닿을 자리에 빨간 고리가 뜬다.
## [핑] 의자는 내 키를 누른 순간 내 화면에서 바로 움직이고, 방장이 잰 자리와 어긋난 만큼은 천천히 맞춘다.

const PieRules = preload("res://game/match/finale/pie_rules.gd")
const ScorePopup = preload("res://art/fx/score_popup.gd")
const Grip = preload("res://art/characters/approved_dart_grip.gd")
## 손바닥 가운데(Grip.PALM 좌표, character_prop_grip.gd PALM_CENTER 와 같다).
const PALM_MIDDLE := Vector3(0.030, 0.080, 0.034)
const PROPS: Array[String] = ["pie", "pie_crate", "rail", "rail_chair", "belt", "cream", "cream_small", "cream_face", "puddle", "big_pie", "cream_mound", "cherry_top", "shadow", "mark"]
## 의자 가운데에서 좌우로 · 위아래로 겨눌 수 있는 범위(라디안).
const TURN_LIMIT: float = 0.40
const TILT := Vector2(-0.45, -0.02)
## 던지는 사람 기준 카메라 자리.
const OVER_HEAD := Vector3(0.30, 2.95, 1.90)
## 피하는 사람과 구경하는 사람의 카메라 높이. 던지는 사람들 머리가 의자를 가리지 않게 더 위에서 본다.
const RIDER_EYE_Y: float = 3.45
## 방장이 준 자리로 맞추는 빠르기(1초에 이만큼).
const CATCH_UP: float = 5.0
## 클릭한 뒤 파이가 손을 떠나기까지 · 다음 파이를 집어 들기까지(초).
const LET_GO: float = 0.13
const PICK_UP: float = 0.45
## 얼굴 다음부터 크림이 묻는 자리(쉬는 자세의 몸 좌표).
const FACE_SPOTS: Array[Vector3] = [Vector3(0.12, 1.72, -0.17), Vector3(-0.13, 1.66, -0.17), Vector3(0.0, 1.80, -0.10), Vector3(0.17, 1.52, -0.12)]
const BODY_SPOTS: Array[Vector3] = [Vector3(0.05, 1.12, -0.16), Vector3(-0.10, 0.99, -0.16), Vector3(0.12, 0.94, -0.15), Vector3(-0.06, 1.18, -0.16)]
const MAX_PUDDLES: int = 10
## 의자 등받이 과녁의 가운데(의자 좌표).
const BACKREST := Vector3(0.0, 1.30, 0.15)

## 꼴찌마다 {actor, peer, seat, lane, at_x, v, way, since, host, faces, bodies, struck}.
var _riders: Array[Dictionary] = []
## 던지는 사람마다 {actor, peer, home, left, swung, turn, pie}.
var _throwers: Array[Dictionary] = []
var _air: Dictionary = {}
var _puddles: Array[Node3D] = []
var _big: Array[Dictionary] = []
var _me: int = 0
var _mine: Dictionary = {}
var _my_seat: Dictionary = {}
var _aim := Vector2.ZERO
## 의자 가운데를 똑바로 보는 방향(라디안).
var _ahead: float = 0.0
var _now: float = 0.0
var _escaped: bool = false


func enter() -> void:
	_me = stage.game.controller.local_peer_id
	var rail: MeshInstance3D = prop("rail", Vector3(0.0, 0.0, PieRules.CHAIR_Z))
	var last: Vector2 = PieRules.lane(stars.size() - 1, stars.size())
	rail.scale.x = (last.x + last.y + 0.43) / 2.18
	for index in range(stars.size()):
		_add_rider(stars[index], PieRules.lane(index, stars.size()))
	for index in range(crowd.size()):
		_add_thrower(crowd[index], PieRules.thrower_x(index, crowd.size()))
	for rider: Dictionary in _riders:
		_big.append({"pie": prop("big_pie", Vector3.ZERO, false), "mound": prop("cream_mound", Vector3.ZERO, false), "shadow": prop("shadow", Vector3.ZERO, false)})
	for index in range(maxi(0, crowd.size() - stars.size())):
		_big.append({"pie": prop("big_pie", Vector3.ZERO, false), "mound": prop("cream_mound", Vector3.ZERO, false), "shadow": prop("shadow", Vector3.ZERO, false)})
	if not _mine.is_empty():
		_ahead = atan(((_mine.home as Vector3).x + OVER_HEAD.x) / (PieRules.THROW_Z + OVER_HEAD.z - PieRules.CHAIR_Z))
		_aim = Vector2(_ahead, -0.30)


func _add_rider(actor: Actor, lane: Vector2) -> void:
	var seat := Node3D.new()
	add_child(seat)
	seat.add_child(Props.make("rail_chair"))
	seat.add_child(Props.make("belt"))
	seat.rotation.y = FACE_CAMERA
	var peer: int = actor.view.identity.peer_id
	var still: Dictionary = {"x": 0.0, "v": 0.0, "way": 0.0, "at": 0.0}
	var rider: Dictionary = {"actor": actor, "peer": peer, "seat": seat, "lane": lane, "seen": still, "host": still.duplicate(), "faces": 0, "bodies": 0, "struck": -9.0, "part": ""}
	_riders.append(rider)
	if peer == _me: _my_seat = rider


func _add_thrower(actor: Actor, x: float) -> void:
	var peer: int = actor.view.identity.peer_id
	var home := Vector3(x, 0.0, PieRules.THROW_Z)
	prop("pie_crate", home + Vector3(-0.62, 0.0, -0.10)).rotation.y = 0.35
	var pie: MeshInstance3D = Props.make("pie")
	# 파이 접시 바닥을 오른손바닥에 얹는다. 크림(파이 −Z)은 손바닥이 보는 쪽 → 손바닥이 위면 크림이 위, 앞으로 밀면 크림이 앞.
	# 손 좌표(Grip.PALM): +X 새끼→엄지 · +Y 손목→손끝 · +Z 손바닥 쪽. 접시 바닥 = 파이 z +0.028(art/props/finale/pie.res, 반지름 0.197).
	var rest: Transform3D = actor.rig.get_bone_global_rest(actor.rig.find_bone("hand.R"))
	var face: Vector3 = Grip.PALM.z
	var on_palm := Basis(Grip.PALM.y.cross(-face), Grip.PALM.y, -face)
	actor.wear("hand.R", pie, rest * Transform3D(on_palm, Grip.PALM * PALM_MIDDLE + face * 0.038))
	var thrower: Dictionary = {"actor": actor, "peer": peer, "home": home, "left": PieRules.each(crowd.size()), "swung": -9.0, "turn": atan(x / (PieRules.THROW_Z - PieRules.CHAIR_Z)), "pie": pie}
	_throwers.append(thrower)
	if peer == _me: _mine = thrower


## 의자 자리와 묻은 크림은 시각만으로 되살릴 수 없으므로 막을 다시 차리지 않고 그 사람만 뺀다.
func leave(actor: Actor) -> bool:
	stars.erase(actor)
	crowd.erase(actor)
	_riders = _riders.filter(func(rider: Dictionary) -> bool:
		if rider.actor == actor: (rider.seat as Node3D).visible = false
		return rider.actor != actor)
	_throwers = _throwers.filter(func(thrower: Dictionary) -> bool: return thrower.actor != actor)
	return true


func event(data: Dictionary) -> void:
	match str(data.what):
		"throw": _launch(data)
		"land":
			if _air.has(int(data.id)): _air[int(data.id)].verdict = data
		"lean":
			for rider: Dictionary in _riders:
				if rider.peer == int(data.by):
					rider.host = {"x": float(data.x), "v": float(data.v), "way": float(data.way), "at": _now}
					if rider.peer != _me: rider.seen = rider.host.duplicate()
		"finish":
			_escaped = bool(data.escaped) and not _throwers.is_empty()
			stage.announce("잘 피했다!" if _escaped else "%d대 맞았다!" % int(data.hits))
			stage.set_keys([])


func steer(turn: Vector2) -> void:
	_aim = Vector2(clampf(_aim.x - turn.x, _ahead - TURN_LIMIT, _ahead + TURN_LIMIT), clampf(_aim.y - turn.y, TILT.x, TILT.y))


func fire() -> Vector2:
	if not open or int(_mine.left) <= 0 or _now - float(_mine.swung) < PieRules.REST:
		return Vector2.INF
	_mine.swung = _now
	return _target()


## 화면 가운데(+)가 가리키는 곳: 의자가 있는 z 의 벽에서 잰 x 와 높이.
func _target() -> Vector2:
	var way: Vector3 = Basis(Vector3.UP, _aim.x) * Basis(Vector3.RIGHT, _aim.y) * Vector3.FORWARD
	var from: Vector3 = (_mine.home as Vector3) + OVER_HEAD
	var hit: Vector3 = from + way * ((PieRules.CHAIR_Z + 0.12 - from.z) / way.z)
	return Vector2(hit.x, hit.y)


func lean(way: float) -> void:
	if _my_seat.is_empty(): return
	var at: Vector2 = _slide(_my_seat.seen, _my_seat.lane)
	_my_seat.seen = {"x": at.x, "v": at.y, "way": way, "at": _now}


func play(t: float, delta: float) -> void:
	_now = t
	var going: bool = t > PieRules.OPEN_AT and t < PieRules.CLOSE_AT
	riding = going and not _my_seat.is_empty()
	open = going and not _mine.is_empty() and int(_mine.left) > 0
	for rider: Dictionary in _riders: _ride(rider, t, delta)
	for thrower: Dictionary in _throwers: _stand(thrower, t)
	for id: int in _air.keys(): _fly(id, t)
	_drop(t)
	_film(t)
	if cue("sit", t, 0.35): sound("fin_spring", Vector3(0.0, 0.6, PieRules.CHAIR_Z), -8.0, 1.3)
	if cue("call", t, PieRules.OPEN_AT - 0.1): sound("fin_whistle", eye, -7.0)


func _slide(from: Dictionary, lane: Vector2) -> Vector2:
	return PieRules.slide(from, lane.y, maxf(0.0, minf(_now, PieRules.CLOSE_AT) - float(from.at)))


func _ride(rider: Dictionary, t: float, delta: float) -> void:
	var at: Vector2 = _slide(rider.seen, rider.lane)
	if rider.peer == _me and float(rider.host.way) == float(rider.seen.way):
		# 방장이 잰 자리와 어긋난 만큼 조금씩 다가간다.
		rider.seen.x += (_slide(rider.host, rider.lane).x - at.x) * minf(1.0, delta * CATCH_UP)
	var speed: float = at.y / PieRules.SPEED
	var seat: Node3D = rider.seat
	var struck: float = t - float(rider.struck)
	var hop: float = 0.05 * bump(struck, 0.0, 0.25)
	seat.position = Vector3((rider.lane as Vector2).x + at.x, hop, PieRules.CHAIR_Z)
	# 달리는 반대쪽으로 등받이가 기운다.
	seat.rotation.z = 0.07 * speed + 0.03 * sin(t * 31.0) * absf(speed)
	var star: Actor = rider.actor
	star.transform = seat.transform
	if absf(speed) > 0.6 and cue("roll%d_%d" % [rider.peer, floori(t * 2.5)], t, floorf(t * 2.5) / 2.5): sound("fin_step", seat.position, -13.0, 1.5)
	var dropped: float = ramp(t, PieRules.DROP_AT, PieRules.DROP_AT + 0.05)
	star.pose = func(p: RefCounted) -> void:
		var free: float = dropped * float(_escaped) * ramp(t, PieRules.DROP_AT + 0.4, PieRules.DROP_AT + 0.7)
		Poses.sit(p, 1.0 - free)
		# 몸은 달리는 쪽으로 쏠리고, 날아오는 파이에서 고개를 돌린다.
		p.spine += Vector3(0.04 * sin(t * 40.0) * float(t < PieRules.DROP_AT), 0.0, -0.16 * speed)
		p.head += Vector3(-0.05, 0.20 * sin(t * 2.6), -0.14 * speed)
		p.shrug += 0.22 * (1.0 - free)
		# 맞으면 고개가 뒤로 휙, 몸에 맞으면 앞으로 푹.
		var snap: float = bump(struck, 0.0, 0.42)
		p.head += Vector3(-0.60 if rider.part == "face" else 0.30, 0.0, 0.0) * snap
		p.chest += Vector3(-0.22 if rider.part == "face" else 0.30, 0.0, 0.0) * snap
		Poses.look_up(p, bump(t, PieRules.DROP_AT - 0.8, PieRules.DROP_AT + 0.2) * float(not _escaped))
		if free > 0.0:
			Poses.sit(p, free, false)
			Poses.cheer(p, t, 0.0, free)


func _stand(thrower: Dictionary, t: float) -> void:
	var actor: Actor = thrower.actor
	if thrower.peer == _me: thrower.turn = atan2((thrower.home as Vector3).x - _target().x, PieRules.THROW_Z - PieRules.CHAIR_Z)
	actor.stand(thrower.home, thrower.turn)
	var since: float = t - float(thrower.swung)
	var pie: MeshInstance3D = thrower.pie
	pie.visible = int(thrower.left) > 0 and since > PICK_UP or since < LET_GO
	pie.scale = Vector3.ONE * (ramp(since, PICK_UP, PICK_UP + 0.12) if since > LET_GO else 1.0)
	var over: float = ramp(t, PieRules.DROP_AT, PieRules.DROP_AT + 0.4)
	actor.pose = func(p: RefCounted) -> void:
		actor.tray(0, Vector3.UP, Vector3.FORWARD, 0.0)
		if _escaped and over > 0.0:
			p.shrug += 0.3 * over
			Poses.hands(p, Vector3(0.30, 1.50 + 0.03 * sin(t * 30.0), -0.30), Vector3(0.30, 1.50 - 0.03 * sin(t * 30.0), -0.30), over)
			return
		Poses.look_up(p, bump(t, PieRules.DROP_AT - 0.8, PieRules.DROP_AT + 0.2) * float(_escaped))
		# 쟁반처럼 손바닥에 얹어 가슴 앞에 들고 있다가 → 어깨 옆으로 당기며 손바닥을 앞으로 세우고 → 크림 쪽으로 쭉 민다.
		var back: float = bump(since, -0.02, LET_GO)
		var push: float = ramp(since, LET_GO * 0.5, LET_GO + 0.02) * (1.0 - ramp(since, 0.24, PICK_UP))
		var stand_up: float = maxf(ramp(since, -0.02, LET_GO * 0.6), 0.0) * (1.0 - ramp(since, 0.30, PICK_UP))
		var bob: float = 0.012 * sin(t * 2.2 + float(thrower.home.x))
		# 팔꿈치는 옆구리에, 아래팔은 수평 앞으로 → 손끝이 앞을 보니 엄지를 바깥으로 돌리면 손바닥이 위를 본다.
		var held := Vector3(0.21, 1.07 + bob, -0.27)
		p.move_hand(0, held.lerp(Vector3(0.36, 1.42, 0.04), back).lerp(Vector3(0.14, 1.52, -0.60), push), 1.0 - over, Poses.OUT)
		# 손바닥: 위(손끝 앞) → 앞(손끝 위). 손목을 젖혀 접시를 세우면 크림이 과녁을 본다.
		var tilt: float = PI * 0.5 * stand_up
		actor.tray(0, Vector3(0.0, cos(tilt), -sin(tilt)), Vector3(0.0, sin(tilt), -cos(tilt)), (1.0 - over) * float(pie.visible or since < PICK_UP))
		p.fingers(0, 0.12, 1.0 - over)
		# 왼손은 겨눌 때 과녁 쪽을 가리켜 몸의 균형을 잡고, 들고 있을 때는 접시 옆을 가볍게 받친다.
		var aim_left: float = back * (1.0 - push)
		p.move_hand(1, Vector3(0.02, 1.06 + bob, -0.34).lerp(Vector3(0.20, 1.38, -0.52), aim_left).lerp(Vector3(0.26, 0.98, -0.08), push), 1.0 - over, Poses.OUT)
		p.fingers(1, lerpf(0.30, 0.10, aim_left), 1.0 - over)
		p.spine += Vector3(0.16 * push - 0.06 * back, 0.30 * push - 0.25 * back, 0.0)
		p.chest += Vector3(0.10 * push, 0.20 * push - 0.15 * back, 0.0)
		Poses.cheer(p, t + float(thrower.home.x), 0.09, over)


func _launch(data: Dictionary) -> void:
	var from := Vector3(rng.randf_range(-1.6, 1.6), 1.7, PieRules.THROW_Z)
	for thrower: Dictionary in _throwers:
		if thrower.peer == int(data.by):
			thrower.left = int(data.left)
			if thrower.peer != _me: thrower.swung = _now - LET_GO * 0.8
			from = (thrower.home as Vector3) + Basis(Vector3.UP, thrower.turn) * Vector3(0.18, 1.52, -0.62)
			if thrower.peer == _me: _show_left()
	var to := Vector3(data.at.x, data.at.y, PieRules.CHAIR_Z + 0.20)
	var mark: MeshInstance3D = null
	if not _my_seat.is_empty():
		mark = prop("mark", to + Vector3(0.0, 0.0, 0.18))
	_air[int(data.id)] = {"node": prop("pie", from), "from": from, "to": to, "at": _now, "mark": mark, "verdict": {}}
	sound("whoosh", from, -8.0, rng.randf_range(1.0, 1.2))


func _show_left() -> void:
	stage.set_keys([["마우스", "겨누기"], ["클릭", "파이 던지기"], [str(_mine.left), "남은 파이"]])


func _fly(id: int, t: float) -> void:
	var pie: Dictionary = _air[id]
	var node: MeshInstance3D = pie.node
	var gone: float = (t - float(pie.at)) / PieRules.FLY
	var to: Vector3 = pie.to
	if pie.mark != null:
		pie.mark.scale = Vector3.ONE * lerpf(1.9, 0.9, clampf(gone, 0.0, 1.0))
		pie.mark.visible = gone < 1.0
	if gone < 1.0:
		node.position = (pie.from as Vector3).lerp(to, gone) + Vector3.UP * 0.34 * sin(PI * gone)
		node.rotation = Vector3(0.30 * (0.5 - gone), 0.0, gone * 5.0)
		return
	var verdict: Dictionary = pie.verdict
	if not verdict.is_empty() and str(verdict.part) != "":
		for rider: Dictionary in _riders:
			if rider.peer == int(verdict.victim): _splat(rider, str(verdict.part), int(verdict.tokens), to)
		_done(id)
		return
	# 빗나간 파이는 그대로 날아가 다트 머신 앞 바닥에 떨어진다.
	var over: float = gone - 1.0
	node.position = to + Vector3((to.x - (pie.from as Vector3).x) * 0.5 * over, -0.5 * over - 2.6 * over * over, -2.3 * over)
	node.rotation.z = gone * 5.0
	if node.position.y < 0.06:
		sound("fin_splat", node.position, -11.0, 1.3)
		var puddle: MeshInstance3D = prop("puddle", Vector3(node.position.x, 0.03, node.position.z))
		puddle.rotation.y = rng.randf() * TAU
		_puddles.append(puddle)
		if _puddles.size() > MAX_PUDDLES: _puddles.pop_front().queue_free()
		_done(id)


func _done(id: int) -> void:
	_air[id].node.queue_free()
	if _air[id].mark != null: _air[id].mark.queue_free()
	_air.erase(id)


func _splat(rider: Dictionary, part: String, tokens: int, at: Vector3) -> void:
	sound("fin_splat", at, -1.0 if part != "chair" else -7.0, rng.randf_range(0.92, 1.12))
	burst("splash", at, Vector3.BACK, Props.CREAM)
	if part == "chair":
		# 등받이 과녁에 철썩. 의자에 붙어 같이 움직인다. 핑 때문에 내 화면의 의자가 조금 다른 곳에 있어도 과녁 안에 붙인다.
		var seat: Node3D = rider.seat
		var stuck: MeshInstance3D = Props.make("cream")
		seat.add_child(stuck)
		var off: Vector2 = Vector2(seat.position.x - at.x, at.y - BACKREST.y).limit_length(0.36)
		stuck.position = BACKREST + Vector3(off.x, off.y, -0.05)
		return
	rider.struck = _now
	rider.part = part
	shake(0.07 if rider.peer == _me else 0.03)
	var head: bool = part == "face"
	if head: sound("fin_bonk", at, -9.0, 1.3)
	# 숫자가 얼굴을 가리지 않게 등받이 위에 띄운다.
	ScorePopup.spawn(self, Vector3(at.x, 1.98, at.z), float(tokens), Vector3.BACK, false, "얼굴 명중!" if head else "명중!", INF, Color("ff4d6d") if head else Color("ff9a3d"), head)
	_stain(rider, head)


func _stain(rider: Dictionary, head: bool) -> void:
	var star: Actor = rider.actor
	var before: int = rider.faces if head else rider.bodies
	rider["faces" if head else "bodies"] = before + 1
	if head and before == 0:
		star.take_off(["eyes"])
		star.wear("head", Props.make("cream_face"))
		return
	var spots: Array[Vector3] = FACE_SPOTS if head else BODY_SPOTS
	var index: int = before - 1 if head else before
	if index < spots.size():
		var spot: Vector3 = spots[index]
		star.wear("head" if head else "chest", Props.make("cream_small" if head else "cream"), Transform3D(Basis(Vector3.UP, -spot.x * 2.4) * Basis(Vector3.BACK, index * 1.1), spot))


## 마지막 대형 파이: 맞은 만큼 꼴찌에게, 잘 피했으면 던진 사람들에게.
func _drop(t: float) -> void:
	var targets: Array[Dictionary] = _throwers if _escaped else _riders
	for index in range(_big.size()):
		var set_of: Dictionary = _big[index]
		var used: bool = index < targets.size()
		set_of.shadow.visible = used and t > PieRules.DROP_AT - 0.8 and t < PieRules.DROP_AT
		set_of.pie.visible = used and t > PieRules.DROP_AT - 0.4 and t < PieRules.DROP_AT + 0.10
		set_of.mound.visible = used and t > PieRules.DROP_AT
		if not used: continue
		var actor: Actor = targets[index].actor
		var at := Vector3(actor.position.x, 0.0, actor.position.z)
		set_of.shadow.position = at + Vector3(0.0, 0.02, 0.0)
		set_of.shadow.scale = Vector3(2.6, 1.0, 2.6) * lerpf(0.4, 1.0, ramp(t, PieRules.DROP_AT - 0.8, PieRules.DROP_AT))
		set_of.pie.position = at + Vector3.UP * lerpf(4.6, 1.55, pow(clampf((t - PieRules.DROP_AT + 0.4) / 0.4, 0.0, 1.0), 2.0))
		set_of.mound.position = at
		set_of.mound.scale = Vector3.ONE * (1.0 + 0.14 * wobble(t, PieRules.DROP_AT, 20.0, 5.0))
		if cue("drop%d" % index, t, PieRules.DROP_AT):
			actor.take_off(["hat"])
			actor.wear("head", Props.make("cherry_top"), Transform3D(Basis(Vector3.BACK, 0.12), Vector3(0.0, 1.80, -0.02)))
			burst("splash", at + Vector3.UP * 1.0, Vector3.UP, Props.CREAM)
	if cue("falling", t, PieRules.DROP_AT - 0.75): sound("fin_fall", eye, -8.0)
	if cue("drop", t, PieRules.DROP_AT):
		sound("fin_splat", look, 2.0, 0.6)
		shake(0.14)
	if cue("laugh", t, PieRules.DROP_AT + 0.45): sound("fin_laugh", look, -5.0)


func _film(t: float) -> void:
	fov = 46.0
	var first: float = (_riders[0].seat as Node3D).position.x if _riders.size() == 1 else 0.0
	lit = Vector3(first, 0.0, PieRules.CHAIR_Z)
	if t > PieRules.DROP_AT - 0.75:
		if _escaped and t < PieRules.DROP_AT + 1.7:
			# 던지는 사람들을 의자 쪽에서 본다.
			eye = Vector3(0.0, 1.75, PieRules.THROW_Z - 3.5)
			look = Vector3(0.0, 1.05, PieRules.THROW_Z)
			lit = Vector3(0.0, 0.0, PieRules.THROW_Z)
		else:
			# 던지는 사람들 앞으로 나가서 찍는다(뒤에 있으면 등에 가려진다). 여럿이면 물러나는 대신 넓게 본다.
			var close: float = ramp(t, PieRules.DROP_AT - 0.75, PieRules.DROP_AT + 0.6) if _riders.size() == 1 else 0.0
			eye = Vector3(first * 0.5 + 0.4, 1.70, PieRules.CHAIR_Z + lerpf(3.4, 3.0, close))
			fov = 46.0 + 11.0 * (_riders.size() - 1)
			look = Vector3(first, 1.05, PieRules.CHAIR_Z)
		return
	# 처음 1초는 의자에 묶인 꼴찌를 가까이서 보여 준 뒤 자기 자리로 물러난다.
	var near_eye := Vector3(0.95, 1.50, PieRules.CHAIR_Z + minf(2.7 + 0.5 * (_riders.size() - 1), 3.4))
	var near_look := Vector3(0.0, 1.0, PieRules.CHAIR_Z)
	var role_eye := Vector3(0.0, RIDER_EYE_Y, PieRules.THROW_Z + OVER_HEAD.z)
	var role_look := Vector3(0.0, 0.85, PieRules.CHAIR_Z)
	var role_fov: float = 36.0
	if not _mine.is_empty():
		role_eye = (_mine.home as Vector3) + OVER_HEAD
		role_look = Vector3(_target().x, _target().y, PieRules.CHAIR_Z + 0.12)
		role_fov = 40.0
	var back: float = ramp(t, 1.0, PieRules.OPEN_AT - 0.15)
	eye = near_eye.lerp(role_eye, back)
	look = near_look.lerp(role_look, back)
	fov = lerpf(42.0 + 11.0 * (_riders.size() - 1), role_fov, back)
