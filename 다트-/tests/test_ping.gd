extends SceneTree
## 핑 재기: 방장 하나와 손님 둘을 진짜 ENet 으로 잇고, 한 손님은 신호를 늦추는 중계를 거치게 해서
## 잰 값이 맞는지 · 모두가 모두의 핑을 아는지 · 막히면 커지는지 · 나가면 지워지는지 본다.
const PORT: int = 7461
const RELAY_PORT: int = 7462
## 중계가 한 방향마다 늦추는 시간(ms).
const DELAY: int = 60
var failed: bool = false
var relay := Relay.new()


## 받은 UDP 꾸러미를 DELAY 뒤에 건네준다. blocked 면 버린다.
class Relay extends Node:
	var front := PacketPeerUDP.new()
	var back := PacketPeerUDP.new()
	var waiting: Array[Dictionary] = []
	var blocked: bool = false

	func _ready() -> void:
		assert(front.bind(RELAY_PORT, "127.0.0.1") == OK and back.connect_to_host("127.0.0.1", PORT) == OK)
		process_priority = -10

	func _process(_delta: float) -> void:
		var now: int = Time.get_ticks_msec()
		for side: PacketPeerUDP in [front, back]:
			while side.get_available_packet_count() > 0:
				var data: PackedByteArray = side.get_packet()
				if side == front: front.set_dest_address(front.get_packet_ip(), front.get_packet_port())
				if not blocked: waiting.append({"to": back if side == front else front, "data": data, "at": now + DELAY})
		while not waiting.is_empty() and waiting[0].at <= now:
			var next: Dictionary = waiting.pop_front()
			(next.to as PacketPeerUDP).put_packet(next.data)


func _initialize() -> void:
	Engine.max_fps = 120
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if ok: return
	failed = true
	push_error("FAIL: " + what)


func _until(done: Callable, what: String, seconds: float = 8.0) -> void:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000)
	while not done.call() and Time.get_ticks_msec() < deadline: await process_frame
	check(done.call(), what)


func _session(title: String) -> NetworkSession:
	var place := Node.new()
	place.name = title
	root.add_child(place)
	set_multiplayer(SceneMultiplayer.new(), place.get_path())
	var session := NetworkSession.new()
	session.name = "NetworkSession"
	place.add_child(session)
	return session


func _run() -> void:
	root.add_child(relay)
	var host: NetworkSession = _session("Host")
	var near: NetworkSession = _session("Near")
	var far: NetworkSession = _session("Far")
	var options := RoomSettings.new()
	options.solo = false
	options.private_room = false
	host.host_room("방장", PORT, options)
	check(host.pings.of(1) == -1, "방장 자신은 핑이 없다")
	near.join_room("가까운손님", "127.0.0.1", PORT)
	await _until(func() -> bool: return host.room.players.size() == 2 and not near.is_connecting, "가까운 손님이 들어온다")
	far.join_room("먼손님", "127.0.0.1", RELAY_PORT)
	await _until(func() -> bool: return host.room.players.size() == 3 and not far.is_connecting, "먼 손님이 들어온다")
	var near_id: int = near.local_peer_id
	var far_id: int = far.local_peer_id
	await _until(func() -> bool: return host.pings._answers.has(far_id) and host.pings._answers[far_id].samples.size() >= 3, "세 번 잰다")
	await create_timer(1.3).timeout
	var lan: int = host.pings.of(near_id)
	var slow: int = host.pings.of(far_id)
	print("near %dms, far %dms (relay %dms)" % [lan, slow, DELAY * 2])
	check(lan >= 0 and lan < 50, "가까운 손님은 작다")
	check(slow >= DELAY * 2 and slow < DELAY * 2 + 60, "중계가 늦춘 만큼 나온다")
	for viewer: NetworkSession in [near, far]:
		check(absi(viewer.pings.of(near_id) - lan) < 40 and absi(viewer.pings.of(far_id) - slow) < 40, "손님도 모두의 핑을 안다")
		check(viewer.pings.of(1) == -1, "방장 줄은 빈칸이다")
	# 모르는 번호 · 이미 받은 번호로 대답해도 값이 바뀌지 않는다.
	var taken: int = host.pings._answers[near_id].number
	near.pings._answer.rpc_id(1, 999999)
	near.pings._answer.rpc_id(1, taken)
	for frame in 10: await process_frame
	check(int(host.pings._answers[near_id].number) <= taken + 1, "거짓 대답은 버린다")
	relay.blocked = true
	await create_timer(3.6).timeout
	check(host.pings.of(far_id) > 3000 and far.pings.of(far_id) > 3000, "막히면 기다린 시간이 나온다")
	check(host.pings.of(near_id) < 50, "다른 손님은 그대로다")
	near.leave_room()
	await _until(func() -> bool: return host.room.find_player(near_id) == null, "손님이 나간다")
	await create_timer(1.1).timeout
	check(host.pings.of(near_id) == -1 and near.pings.of(near_id) == -1, "나가면 지워진다")
	host.leave_room()
	check(host.pings._answers.is_empty(), "방을 닫으면 비운다")
	if not failed: print("PASS: ping is measured over our own messages and shared with everyone")
	quit(1 if failed else 0)
