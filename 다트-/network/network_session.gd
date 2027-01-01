class_name NetworkSession
extends Node
## 연결과 RPC의 경계. 이 노드는 화면 전환 중에도 같은 경로에 유지한다.

signal changed
signal game_action(sender: int, action: String, payload: Array)
signal game_event(kind: String, data: Dictionary)
signal movement_input(sender: int, match_id: int, sequence: int, controls: Dictionary)
signal movement_snapshot(match_id: int, sequence: int, poses: Array)

const DEFAULT_PORT: int = 7000
const HOST_ID: int = 1
const CONNECTION_TIMEOUT: float = 8.0
const LOADING_TIMEOUT: float = 10.0
const MAX_NAME_LENGTH: int = 20

# 착석은 GameView가 검사한다. 비밀번호 검증값은 공개 RoomState에 넣지 않는다.
var check_ready: Callable
var developer_authorized: bool = false
var _join_code: String = ""
var _join_password: String = ""
var _password_verifier: String = ""
var _challenges: Dictionary = {}
var room_port: int = DEFAULT_PORT

var room := RoomState.new()
var local_peer_id: int = 0
var is_connecting: bool = false
var message: String = "오늘의 한 판, 함께 시작해 볼까요?"
var backend: BackendConnection
var account_ids: Dictionary = {}
var _registering: Dictionary = {}

## 음성 채팅(자식 노드). 같은 경로라 모든 화면이 서로의 RPC 를 받는다 — network/voice_chat.gd.
const VoiceChat = preload("res://network/voice_chat.gd")
var voice: VoiceChat

## 사람마다 핑(자식 노드) — network/ping_meter.gd.
const PingMeter = preload("res://network/ping_meter.gd")
var pings: PingMeter

## 인터넷 방(EOS). 플러그인과 키가 든 판에서만 만든다 — network/eos_room.gd.
const EosRoom = preload("res://network/eos_room.gd")
var _eos_room: EosRoom
## 지금 방이 인터넷 방인지. 방 코드가 곧 초대 코드이고, 코드가 틀린 사람은 받지 않는다.
var _online: bool = false
## 그만둔 접속의 늦은 결과를 버리려고 접속할 때와 닫을 때마다 올린다.
var _online_attempt: int = 0

var _peer: MultiplayerPeer
var _local_name: String = ""
var _timeout: Timer
var _departure_pending: bool = false


func _ready() -> void:
	# 모든 요청은 서버를 통한다. 참가자끼리의 자동 연결 알림/패킷 중계는 필요 없다.
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	_timeout = Timer.new()
	_timeout.one_shot = true
	_timeout.timeout.connect(_on_timeout)
	add_child(_timeout)
	voice = VoiceChat.new()
	voice.name = "VoiceChat"
	voice.session = self
	add_child(voice)
	pings = PingMeter.new()
	pings.name = "PingMeter"
	pings.session = self
	add_child(pings)
	if EosRoom.is_available():
		_eos_room = EosRoom.new()
		_eos_room.name = "EosRoom"
		_eos_room.lost.connect(_close)
		add_child(_eos_room)


func is_host() -> bool:
	# 연결의 서버 권한이다. 선수 방장은 is_room_host()로 구분한다.
	return local_peer_id == HOST_ID


func is_room_host() -> bool:
	return local_peer_id != 0 and local_peer_id == room.host_peer_id


func host_dedicated(port: int = DEFAULT_PORT) -> Error:
	if _peer != null or port < 1024 or port > 65535:
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, 8)
	if error != OK:
		return error
	_peer = peer
	multiplayer.multiplayer_peer = peer
	local_peer_id = HOST_ID
	room = RoomState.new()
	_publish_room()
	return OK


func host_room(display_name: String, port: int = DEFAULT_PORT, options: RoomSettings = null, password: String = "") -> void:
	if backend != null:
		message = "계정 모드는 전용 서버에 방 참가로 접속하세요."
		changed.emit()
		return
	if _peer != null or is_connecting or not _validate_connection(display_name, port):
		return
	# 혼자 하는 방은 인터넷이 없어도 되게 이 PC 안에서만 연다.
	if _eos_room != null and options != null and not options.solo:
		_host_online(display_name, RoomSettings.from_snapshot(options.to_snapshot()), password)
		return
	var peer := ENetMultiplayerPeer.new()
	# 바깥 접속을 기다리지 않으므로 윈도우가 "방화벽에서 허용할까요?"를 묻지 않는다(처음 켜면 바로 튜토리얼 방이 열린다).
	if options != null and options.solo: peer.set_bind_ip("127.0.0.1")
	var error := peer.create_server(port, 8)
	if error != OK:
		message = "방 생성 실패: 포트가 사용 중인지 확인하세요. (%s)" % error_string(error)
		changed.emit()
		return
	multiplayer.multiplayer_peer = peer
	room_port = port
	_open_room(peer, display_name, options, password, Crypto.new().generate_random_bytes(4).hex_encode().to_upper())


func _host_online(display_name: String, options: RoomSettings, password: String) -> void:
	var attempt: int = _begin_online("방을 만드는 중입니다...")
	var code: String = EosRoom.make_code()
	var error: String = await _eos_room.host(code)
	if attempt != _online_attempt:
		return
	if not error.is_empty():
		_close(error)
		return
	is_connecting = false
	_open_room(multiplayer.multiplayer_peer, display_name, options, password, code)


func _begin_online(text: String) -> int:
	_online = true
	_online_attempt += 1
	is_connecting = true
	message = text
	changed.emit()
	return _online_attempt


func _open_room(peer: MultiplayerPeer, display_name: String, options: RoomSettings, password: String, code: String) -> void:
	_peer = peer
	local_peer_id = HOST_ID
	room = RoomState.new()
	if options != null:
		room.settings = RoomSettings.from_snapshot(options.to_snapshot())
	room.room_code = code
	_password_verifier = password.sha256_text() if not password.is_empty() else ""
	room.has_password = not _password_verifier.is_empty()
	room.add_player(HOST_ID, _clean_name(display_name))
	if room.settings.solo: room.add_bots(room.settings.bot_count)
	message = "방을 만들었습니다. 참가자를 기다리는 중입니다."
	_publish_room()


func join_room(display_name: String, address: String, port: int = DEFAULT_PORT, code: String = "", password: String = "") -> void:
	if _peer != null or is_connecting or not _validate_connection(display_name, port):
		return
	if is_online_build() and address.strip_edges().is_empty():
		_join_online(display_name, code, password)
		return
	if address.strip_edges().is_empty():
		message = "접속할 방장의 IP 주소를 입력하세요."
		changed.emit()
		return
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address.strip_edges(), port)
	if error != OK:
		message = "접속 요청 실패: %s" % error_string(error)
		changed.emit()
		return
	_join_code = code.strip_edges().to_upper()
	_join_password = password
	_local_name = _clean_name(display_name)
	_peer = peer
	multiplayer.multiplayer_peer = peer
	is_connecting = true
	message = "방에 접속하는 중입니다..."
	_timeout.start(CONNECTION_TIMEOUT)
	changed.emit()


func _join_online(display_name: String, code: String, password: String) -> void:
	_join_code = code.strip_edges().to_upper()
	_join_password = password
	_local_name = _clean_name(display_name)
	var attempt: int = _begin_online("방을 찾는 중입니다...")
	var error: String = await _eos_room.join(_join_code)
	if attempt == _online_attempt and not error.is_empty():
		_close(error)


## 방 만들기 · 참가 화면이 방 코드만 쓰는 판인지.
func is_online_build() -> bool:
	return _eos_room != null and backend == null


func leave_room() -> void:
	_close("방에서 나왔습니다.")


func set_ready(value: bool) -> void:
	if local_peer_id == 0 or is_connecting:
		return
	if is_host():
		_accept_ready(HOST_ID, value)
	else:
		_request_ready.rpc_id(HOST_ID, value)


func start_match() -> void:
	if not is_room_host():
		return
	if is_host():
		_start_match()
	else:
		_request_room_action.rpc_id(HOST_ID, "start")


func _start_match() -> void:
	if not room.can_start():
		return
	# 등록을 마치지 않은 접속까지 기다려야 시작 중인 방에 인원이 끼어들지 않는다.
	var local_players: int = 1 if room.find_player(HOST_ID) != null else 0
	if multiplayer.get_peers().size() != human_count() - local_players:
		message = "접속 중인 참가자가 있습니다. 잠시 후 다시 시작하세요."
		changed.emit()
		return
	room.match_id += 1
	room.phase = RoomState.Phase.LOADING
	for player in room.players:
		player.is_loaded = player.is_bot
	# 접속 후 등록 RPC에서 구체적인 거부 사유를 전달한다.
	_timeout.start(LOADING_TIMEOUT)
	_publish_room()


func confirm_loaded(match_id: int) -> void:
	if is_host():
		_accept_loaded(HOST_ID, match_id)
	elif local_peer_id != 0:
		_confirm_loaded.rpc_id(HOST_ID, match_id)


func return_to_lobby() -> void:
	if not is_room_host():
		return
	if is_host():
		_return_to_lobby()
	else:
		_request_room_action.rpc_id(HOST_ID, "lobby")


@rpc("any_peer", "call_remote", "reliable")
func _request_room_action(action: String) -> void:
	if not is_host() or multiplayer.get_remote_sender_id() != room.host_peer_id:
		return
	match action:
		"start":
			_start_match()
		"lobby":
			_return_to_lobby()


func _return_to_lobby() -> void:
	if room.phase == RoomState.Phase.LOBBY:
		return
	_timeout.stop()
	room.return_to_lobby()
	_peer.refuse_new_connections = false
	_publish_room()


func _validate_connection(display_name: String, port: int) -> bool:
	if _clean_name(display_name).is_empty():
		message = "플레이어 이름을 입력하세요."
	elif port < 1024 or port > 65535:
		message = "포트는 1024~65535 사이로 입력하세요."
	else:
		return true
	changed.emit()
	return false


func _clean_name(display_name: String) -> String:
	return display_name.strip_escapes().strip_edges().left(MAX_NAME_LENGTH)


func _on_connected_to_server() -> void:
	local_peer_id = multiplayer.get_unique_id()
	if _online:
		# 인터넷 방은 연결된 다음에야 접속 상대가 생긴다. 여기서부터 등록을 기다리는 시간을 잰다.
		_peer = multiplayer.multiplayer_peer
		_timeout.start(CONNECTION_TIMEOUT)
	_request_challenge.rpc_id(HOST_ID)


@rpc("any_peer", "call_remote", "reliable")
func _register_player(display_name: String, session_token: String = "", code: String = "", proof: String = "") -> void:
	if not is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	var player_name := _clean_name(display_name)
	if not multiplayer.get_peers().has(sender) or room.find_player(sender) != null:
		return
	if room.settings.solo:
		_reject_join.rpc_id(sender, "싱글 연습방에는 참가할 수 없습니다.")
		return
	if (room.settings.private_room or _online) and code != room.room_code:
		_reject_join.rpc_id(sender, "초대 코드가 일치하지 않습니다.")
		return
	if not code.is_empty() and code != room.room_code:
		_reject_join.rpc_id(sender, "다른 방의 초대 코드입니다.")
		return
	var nonce: String = str(_challenges.get(sender, ""))
	_challenges.erase(sender)
	if room.has_password and (nonce.is_empty() or proof != (nonce + _password_verifier).sha256_text()):
		_reject_join.rpc_id(sender, "방 비밀번호가 일치하지 않습니다.")
		return
	var account_id: String = ""
	if backend != null:
		if _registering.has(sender):
			return
		_registering[sender] = true
		var connection := _peer
		var identity := await backend.verify_session(session_token)
		if _peer != connection:
			return
		_registering.erase(sender)
		if not multiplayer.get_peers().has(sender):
			return
		if identity.is_empty():
			_reject_join.rpc_id(sender, "로그인 인증 실패: 개발 계정에 다시 로그인하세요.")
			return
		account_id = str(identity.account_id)
		if account_ids.values().has(account_id):
			_reject_join.rpc_id(sender, "같은 계정이 이미 방에 접속해 있습니다.")
			return
		player_name = _clean_name(str(identity.name))
	if room.phase != RoomState.Phase.LOBBY:
		_reject_join.rpc_id(sender, "경기가 진행 중이므로 참가할 수 없습니다.")
		return
	if room.players.size() >= room.settings.capacity:
		for bot in room.players:
			if bot.is_bot:
				room.remove_player(bot.peer_id)
				break
	if player_name.is_empty() or not room.add_player(sender, player_name):
		_reject_join.rpc_id(sender, "방이 가득 찼습니다. 최대 4명까지 참가할 수 있습니다.")
		return
	if not account_id.is_empty():
		account_ids[sender] = account_id
	_publish_room()


@rpc("any_peer", "call_remote", "reliable")
func _request_ready(value: bool) -> void:
	if is_host():
		_accept_ready(multiplayer.get_remote_sender_id(), value)


func _accept_ready(peer_id: int, value: bool) -> void:
	var player := room.find_player(peer_id)
	if room.phase != RoomState.Phase.LOBBY or player == null:
		return
	if value and room.settings.social_lobby and (not check_ready.is_valid() or not check_ready.call(peer_id)):
		return
	player.is_ready = value
	_publish_room()


@rpc("any_peer", "call_remote", "reliable")
func _confirm_loaded(match_id: int) -> void:
	if is_host():
		_accept_loaded(multiplayer.get_remote_sender_id(), match_id)


func _accept_loaded(peer_id: int, match_id: int) -> void:
	var player := room.find_player(peer_id)
	if room.phase != RoomState.Phase.LOADING or room.match_id != match_id or player == null:
		return
	player.is_loaded = true
	if room.all_loaded():
		_timeout.stop()
		room.phase = RoomState.Phase.PLAYING
	_publish_room()


func _publish_room() -> void:
	# 먼저 전송하고 로컬 알림을 보낸다. 화면 로딩 콜백이 재진입해도 전송 순서가 유지된다.
	_receive_room.rpc(room.to_snapshot())
	_update_message()
	changed.emit()
	# 준비 버튼뿐 아니라 미참여자의 이탈 뒤에도 남은 전원의 참여를 평가한다.
	if room.settings.social_lobby and room.can_start(): _start_match.call_deferred()


@rpc("authority", "call_remote", "reliable")
func _receive_room(snapshot: Dictionary) -> void:
	room = RoomState.from_snapshot(snapshot)
	if room.find_player(local_peer_id) != null and is_connecting:
		is_connecting = false
		_timeout.stop()
	_update_message()
	changed.emit()


func _update_message() -> void:
	match room.phase:
		RoomState.Phase.LOBBY:
			message = "전원 준비 후 방장이 시작할 수 있습니다. (%d/%d)" % [room.players.size(), RoomState.MAX_PLAYERS]
		RoomState.Phase.LOADING:
			message = "모든 참가자의 경기 화면을 기다리는 중입니다..."
		RoomState.Phase.PLAYING:
			message = "전원 입장 완료. 멀티플레이 공간이 열렸습니다."


func _on_peer_disconnected(peer_id: int) -> void:
	if not is_host():
		return
	_challenges.erase(peer_id)
	if room.find_player(peer_id) == null:
		if room.settings.social_lobby and room.can_start(): _start_match.call_deferred()
		return
	room.remove_player(peer_id)
	account_ids.erase(peer_id)
	# 같은 poll에서 여러 연결이 닫힐 수 있으므로 ENet 이탈 처리가 끝난 뒤 전송한다.
	if not _departure_pending:
		_departure_pending = true
		_refresh_after_departures.call_deferred()


func _refresh_after_departures() -> void:
	_departure_pending = false
	if not is_host():
		return
	if room.phase == RoomState.Phase.LOADING or human_count() == 0:
		_return_to_lobby()
	else:
		_publish_room()



func _on_connection_failed() -> void:
	# 인터넷 방은 _join_online 이 까닭과 함께 닫는다.
	if _online:
		return
	_close("접속 실패: 주소·포트·방 상태를 확인하세요. 방이 가득 찼거나 시작 중일 수 있습니다.")


func _on_server_disconnected() -> void:
	_close("방장과 연결이 끊어졌습니다. 방을 다시 만들거나 참가하세요.")


func _on_timeout() -> void:
	if is_connecting:
		_close("접속 시간이 초과되었습니다. 주소·포트와 방 상태를 확인하세요.")
	elif is_host() and room.phase == RoomState.Phase.LOADING:
		_return_to_lobby()
		message = "화면 로딩 시간이 초과되어 로비로 돌아왔습니다."
		changed.emit()


func _close(reason: String) -> void:
	_timeout.stop()
	if _online:
		_online = false
		_online_attempt += 1
		_eos_room.leave()
	if _peer != null:
		_peer.close()
	_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	local_peer_id = 0
	is_connecting = false
	room = RoomState.new()
	pings.reset()
	account_ids.clear()
	_challenges.clear()
	_password_verifier = ""
	_join_password = ""
	_join_code = ""
	check_ready = Callable()
	_registering.clear()
	message = reason
	changed.emit()


func human_count() -> int:
	var count: int = 0
	for player in room.players:
		if not player.is_bot:
			count += 1
	return count


func enable_bots() -> void:
	if is_host() and room.phase == RoomState.Phase.LOBBY:
		room.add_bots()
		_publish_room()


@rpc("authority", "call_remote", "reliable")
func _reject_join(reason: String) -> void:
	_close(reason)


# 화면이 사라진 직후 도착한 패킷도 지속 노드에서 받고 구독자가 없으면 폐기한다.
# 이 노드는 규칙을 계산하지 않고 실제 RPC 발신자와 메시지만 전달한다.
@rpc("any_peer", "call_remote", "reliable")
func request_game_action(action: String, payload: Array) -> void:
	if is_host():
		game_action.emit(multiplayer.get_remote_sender_id(), action, payload)


@rpc("authority", "call_remote", "reliable")
func receive_game_event(kind: String, data: Dictionary) -> void:
	game_event.emit(kind, data)


## [2026-12-04 렉·핑] 라운지 소품 스냅샷 전용 길 — reliable 이지만 채널 4 로 따로 줄을 선다.
## 채널 0(receive_game_event: 다트·카드·경기 상태)과 같은 줄이면, 몇 KB 짜리 라운지 꾸러미의 조각 하나가
## 중계(하마치 등)에서 늦거나 사라질 때 뒤에 선 다트·카드 소식까지 다시 보낼 때까지 멈춘다(= "핑이 튄다").
## 받는 쪽은 예전과 똑같이 game_event("lounge", ...) 로 넘긴다(LoungeWorld._receive_event).
## 채널 번호: 0 = 기본 reliable(규칙·이벤트) · 1 = 손님 조작 · 2 = 몸 스냅샷 · 3 = 음성 · 4 = 라운지 스냅샷 · 5 = 핑 재기.
@rpc("authority", "call_remote", "reliable", 4)
func receive_lounge_state(data: Dictionary) -> void:
	game_event.emit("lounge", data)


## unreliable_ordered 를 쓰지 않는다: 인터넷 방(EOS)과 스팀에서는 reliable 로 바뀌어, 하나를 놓치면 뒤가 모두 기다린다.
## 늦게 온 옛 신호는 받는 쪽이 순번(sequence)으로 버린다(game/game.gd).
@rpc("any_peer", "call_remote", "unreliable", 1)
func request_movement(match_id: int, sequence: int, controls: Dictionary) -> void:
	if is_host():
		movement_input.emit(multiplayer.get_remote_sender_id(), match_id, sequence, controls)


## [2026-12-04 렉·핑] 몸 스냅샷(초당 20번 · 모든 사람)은 숫자 배열로 묶어 보낸다(pack_motions/unpack_motions).
## 사전(키 이름 문자열 9개)으로 보내면 사람 한 명에 약 234바이트 → 숫자만 보내면 48바이트(4명 936 → 약 220바이트).
## 받는 쪽은 예전과 같은 사전 배열을 movement_snapshot 으로 받는다(GameView._receive_motion 그대로).
@rpc("authority", "call_remote", "unreliable", 2)
func receive_movement(match_id: int, sequence: int, ids: PackedInt32Array, values: PackedFloat32Array) -> void:
	movement_snapshot.emit(match_id, sequence, unpack_motions(ids, values))


## 사람 한 명의 숫자 개수와 순서 — PlayerView.to_motion() 의 항목과 짝이다.
## to_motion 에 항목을 더하면 여기(MOTION_FLOATS · pack · unpack) 세 곳을 같이 고친다. 순서만 맞으면 다른 코드는 그대로다.
## [x, y, z, yaw, pitch, seat_lean, 깃발(1=앉음 · 2=웅크림), 속도 x, y, z, pull]
const MOTION_FLOATS: int = 11


static func pack_motions(poses: Array) -> Array:
	var ids := PackedInt32Array()
	var values := PackedFloat32Array()
	for pose: Dictionary in poses:
		ids.append(int(pose.id))
		var at: Vector3 = pose.position
		var moving: Vector3 = pose.velocity
		var flags: int = (1 if bool(pose.seated) else 0) | (2 if bool(pose.crouched) else 0)
		values.append_array(PackedFloat32Array([at.x, at.y, at.z, float(pose.yaw), float(pose.pitch), float(pose.get("seat_lean", 0.0)),
			float(flags), moving.x, moving.y, moving.z, float(pose.get("pull", 0.0))]))
	return [ids, values]


static func unpack_motions(ids: PackedInt32Array, values: PackedFloat32Array) -> Array:
	var poses: Array = []
	# 크기가 안 맞는 꾸러미(버전이 다른 사람 · 깨진 꾸러미)는 통째로 버린다.
	if values.size() != ids.size() * MOTION_FLOATS:
		return poses
	for index in ids.size():
		var at: int = index * MOTION_FLOATS
		var flags: int = int(values[at + 6])
		poses.append({"id": ids[index], "position": Vector3(values[at], values[at + 1], values[at + 2]),
			"yaw": values[at + 3], "pitch": values[at + 4], "seat_lean": values[at + 5],
			"seated": flags & 1 != 0, "crouched": flags & 2 != 0,
			"velocity": Vector3(values[at + 7], values[at + 8], values[at + 9]), "pull": values[at + 10]})
	return poses


# 비밀번호 원문 대신 연결마다 새로 만든 nonce의 응답을 보낸다.
# 운영 로그인/인터넷 중계는 별도 백엔드 영역이며 이 코드는 LAN 방 입장용이다.
@rpc("any_peer", "call_remote", "reliable")
func _request_challenge() -> void:
	if not is_host(): return
	var sender: int = multiplayer.get_remote_sender_id()
	if room.find_player(sender) != null or _challenges.has(sender): return
	var nonce: String = Crypto.new().generate_random_bytes(16).hex_encode()
	_challenges[sender] = nonce
	_receive_challenge.rpc_id(sender, nonce)

@rpc("authority", "call_remote", "reliable")
func _receive_challenge(nonce: String) -> void:
	if not is_connecting: return
	var proof: String = (nonce + _join_password.sha256_text()).sha256_text()
	_register_player.rpc_id(HOST_ID, _local_name, backend.token if backend != null else "", _join_code, proof)
	_join_password = ""

func invitation() -> String:
	if _online:
		return room.room_code
	var address: String = "127.0.0.1"
	for candidate in IP.get_local_addresses():
		if candidate.begins_with("192.168.") or candidate.begins_with("10.") or candidate.begins_with("172."):
			address = candidate
			break
	return "DARTY-%s-%d-%s" % [address, room_port, room.room_code]

func change_settings(data: Dictionary) -> void:
	if is_host(): _accept_settings(local_peer_id, data)
	elif is_room_host(): _request_settings.rpc_id(HOST_ID, data)

@rpc("any_peer", "call_remote", "reliable")
func _request_settings(data: Dictionary) -> void:
	if is_host(): _accept_settings(multiplayer.get_remote_sender_id(), data)

func _accept_settings(sender: int, data: Dictionary) -> void:
	if sender != room.host_peer_id: return
	var updated := RoomSettings.from_snapshot(data)
	# 2026-11-08: 인원수·연습 봇 수는 대기실에서 방장이 다시 정할 수 있다(사용자 요청). 값은 room.resize 가 검사해 넣는다.
	var wanted_capacity: int = updated.capacity
	var wanted_bots: int = updated.bot_count
	# 방 종류(연습·공개 여부·소셜 대기실)는 개설 시 결정한다. UI를 우회해도 개발자 수치는 바꿀 수 없다.
	for field in ["solo", "capacity", "bot_count", "private_room", "social_lobby"]:
		updated.set(field, room.settings.get(field))
	if not (developer_authorized and sender == HOST_ID):
		for field in ["card_weights", "disabled_cards", "hit_stun", "miss_cooldown"]:
			updated.set(field, room.settings.get(field))
	updated.sanitize()
	# [2026-12-04 요청 ⑧] 베타 잠금(클래식 · 네온 오락실)은 화면을 우회해 보내도 고를 수 없다.
	updated.apply_beta_lock()
	if room.phase != RoomState.Phase.LOBBY:
		# 진행 중 점수/손패는 보존한다. 새 시간은 다음 턴, 새 확률은 다음 보충부터 쓴다.
		for field in ["rounds", "dart_seconds", "special_chance"]:
			room.settings.set(field, updated.get(field))
	else:
		room.settings = updated
		# 사람 수보다 적게는 못 줄이고, 넘치는 봇은 빼고, 연습 방은 봇 수만큼 봇을 채운다(RoomState.resize).
		room.resize(wanted_capacity, wanted_bots)
		# 규칙을 읽고 동의한 준비만 유효하다. 규칙이 바뀌면 다시 참여해야 한다.
		for player in room.players: player.is_ready = player.is_bot
	_publish_room()
