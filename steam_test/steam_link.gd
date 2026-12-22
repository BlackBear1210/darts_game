class_name SteamLink
extends Node
## 스팀 로비(방) · 친구 초대 · 방 코드 · 스팀 중계 연결을 맡는다. 게임에 옮길 때 이 파일을 바탕으로 쓴다.
## 연결 모양은 지금 게임과 같다: 손님은 방장에게만 연결한다(플러그인의 connect_to_lobby 는 손님끼리도 연결해서 쓰지 않는다).

signal log_line(text: String)
signal connected_as_host
signal connected_as_guest
signal lobby_changed
signal failed(message: String)

const TEST_APP_ID := 480  ## 스팀 예제 게임(Spacewar) 번호. 우리 번호가 나오면 바꾼다.
const MAX_MEMBERS := 4
const CODE_LENGTH := 6
const CODE_LETTERS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"  ## 헷갈리는 I · L · O · 0 · 1 은 뺐다.
const KEY_GAME := "darty_test"  ## 480 은 전 세계 개발자가 같이 써서, 우리 방만 골라내는 표시가 필요하다.
const KEY_CODE := "darty_code"

var ready_ok := false
var lobby_id := 0
var code := ""
var is_host := false
var _searching := false


func start() -> bool:
	var result: Dictionary = Steam.steamInitEx(TEST_APP_ID, false)
	if int(result.get("status", -1)) != Steam.STEAM_API_INIT_RESULT_OK:
		var reason := "스팀이 꺼져 있어요. 스팀을 켜고 로그인한 뒤 다시 실행해 주세요."
		if int(result.get("status", -1)) != Steam.STEAM_API_INIT_RESULT_NO_STEAM_CLIENT:
			reason = "스팀에 연결하지 못했어요. 스팀이 켜져 있고 로그인돼 있는지 봐 주세요."
		print("steamInitEx: ", result)
		failed.emit(reason)
		return false
	ready_ok = true
	Steam.lobby_created.connect(_on_lobby_created)
	Steam.lobby_joined.connect(_on_lobby_joined)
	Steam.lobby_match_list.connect(_on_lobby_list)
	Steam.lobby_chat_update.connect(func(_l, _c, _m, _s): lobby_changed.emit())
	Steam.join_requested.connect(_on_join_requested)
	# IP 를 숨긴다: 친구끼리 직접 연결(ICE)을 끄면 스팀 중계로만 연결된다. 방을 만들거나 들어가기 전에 해야 한다.
	var hidden: bool = Steam.setGlobalConfigValueInt32(Steam.NETWORKING_CONFIG_P2P_TRANSPORT_ICE_ENABLE, Steam.NETWORKING_CONFIG_P2P_TRANSPORT_ICE_DISABLE)
	if not hidden:
		ready_ok = false
		failed.emit("직접 연결을 끄지 못했어요. IP 가 보일 수 있어서 멈췄어요.")
		return false
	log_line.emit("직접 연결 끄기: 됨 (스팀 중계만 사용)")
	Steam.initRelayNetworkAccess()
	return true


func _process(_delta: float) -> void:
	if ready_ok:
		Steam.run_callbacks()


func host() -> void:
	leave()
	is_host = true
	log_line.emit("스팀에 방을 만드는 중")
	Steam.createLobby(Steam.LOBBY_TYPE_PUBLIC, MAX_MEMBERS)


func join_by_code(text: String) -> void:
	var wanted := text.strip_edges().to_upper()
	if wanted.length() != CODE_LENGTH:
		failed.emit("방 코드는 %d글자예요." % CODE_LENGTH)
		return
	leave()
	code = wanted
	_searching = true
	log_line.emit("코드 %s 로 방을 찾는 중" % wanted)
	Steam.addRequestLobbyListStringFilter(KEY_GAME, "1", Steam.LOBBY_COMPARISON_EQUAL)
	Steam.addRequestLobbyListStringFilter(KEY_CODE, wanted, Steam.LOBBY_COMPARISON_EQUAL)
	Steam.addRequestLobbyListDistanceFilter(Steam.LOBBY_DISTANCE_FILTER_WORLDWIDE)
	Steam.addRequestLobbyListResultCountFilter(2)
	Steam.requestLobbyList()


func join_lobby(id: int) -> void:
	if id == lobby_id:
		return
	leave()
	log_line.emit("방에 들어가는 중")
	Steam.joinLobby(id)


func leave() -> void:
	_searching = false
	if multiplayer.multiplayer_peer is SteamMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if lobby_id != 0:
		Steam.leaveLobby(lobby_id)
	lobby_id = 0
	code = ""
	is_host = false
	lobby_changed.emit()


## 게임이 꺼져 있을 때 초대를 누르면 스팀이 "+connect_lobby 번호" 를 붙여 게임을 켠다.
func join_from_launch(arguments: PackedStringArray) -> bool:
	var at := arguments.find("+connect_lobby")
	if at < 0 or at + 1 >= arguments.size() or not arguments[at + 1].is_valid_int():
		return false
	join_lobby(arguments[at + 1].to_int())
	return true


func members() -> Array[int]:
	var ids: Array[int] = []
	if lobby_id != 0:
		for i in Steam.getNumLobbyMembers(lobby_id):
			ids.append(Steam.getLobbyMemberByIndex(lobby_id, i))
	return ids


## 연결 상태: 중계를 쓰는지, 상대 주소가 보이는지, 핑(ms). 주소 값 자체는 내보내지 않는다.
func connection_report(peer_id: int) -> Dictionary:
	var peer := multiplayer.multiplayer_peer as SteamMultiplayerPeer
	if peer == null or peer.get_peer(peer_id) == null:
		return {}
	var handle: int = peer.get_peer(peer_id).get_connection_handle()
	var info: Dictionary = Steam.getConnectionInfo(handle)
	var status: Dictionary = Steam.getConnectionRealTimeStatus(handle, 0, true).get("connection_status", {})
	var address := str(info.get("remote_address", ""))
	return {
		"relayed": (int(info.get("info_flags", 0)) & Steam.NETWORKING_CONNECTION_INFO_FLAG_RELAYED) != 0,
		"address_hidden": not _is_real_address(address),
		"ping": int(status.get("ping", -1)),
	}


func _is_real_address(address: String) -> bool:
	for letter in address.get_slice("]", 0) if address.begins_with("[") else address.get_slice(":", 0):
		if letter in "123456789abcdefABCDEF":
			return true
	return false


func _on_lobby_created(result: int, id: int) -> void:
	if result != 1:
		is_host = false
		failed.emit("스팀에서 방을 만들지 못했어요. (결과 %d)" % result)
		return
	lobby_id = id
	code = make_code()
	var tagged := Steam.setLobbyData(id, KEY_GAME, "1") and Steam.setLobbyData(id, KEY_CODE, code)
	var peer := SteamMultiplayerPeer.new()
	var error: int = peer.create_host(0)
	if not tagged or error != OK:
		leave()
		failed.emit("방 연결을 열지 못했어요. (%s)" % error_string(error))
		return
	multiplayer.multiplayer_peer = peer
	log_line.emit("방을 만들었어요. 방 코드 %s" % code)
	connected_as_host.emit()
	lobby_changed.emit()


func _on_lobby_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if is_host:
		return  # 방을 만들면 방장에게도 이 신호가 온다.
	if response != Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS:
		var reason := "방에 들어가지 못했어요. (응답 %d)" % response
		if response == Steam.CHAT_ROOM_ENTER_RESPONSE_FULL:
			reason = "방이 가득 찼어요."
		elif response == Steam.CHAT_ROOM_ENTER_RESPONSE_DOESNT_EXIST:
			reason = "방이 없어졌어요."
		failed.emit(reason)
		return
	lobby_id = id
	if Steam.getLobbyData(id, KEY_GAME) != "1":
		leave()
		failed.emit("이 시험판의 방이 아니에요.")
		return
	code = Steam.getLobbyData(id, KEY_CODE)
	var peer := SteamMultiplayerPeer.new()
	var error: int = peer.create_client(Steam.getLobbyOwner(id), 0)
	if error != OK:
		leave()
		failed.emit("방장에게 연결하지 못했어요. (%s)" % error_string(error))
		return
	multiplayer.multiplayer_peer = peer
	log_line.emit("방에 들어왔어요. 방장과 연결하는 중")
	connected_as_guest.emit()
	lobby_changed.emit()


func _on_lobby_list(lobbies: Array) -> void:
	if not _searching:
		return
	_searching = false
	if lobbies.is_empty():
		failed.emit("코드 %s 인 방을 찾지 못했어요." % code)
		return
	join_lobby(int(lobbies[0]))


## 게임이 켜져 있을 때 스팀에서 초대를 수락하거나 "게임 참가" 를 누르면 온다.
func _on_join_requested(id: int, friend_id: int) -> void:
	log_line.emit("스팀 초대를 받았어요: %s" % Steam.getFriendPersonaName(friend_id))
	join_lobby(id)


static func make_code() -> String:
	var bytes := Crypto.new().generate_random_bytes(CODE_LENGTH)
	var text := ""
	for byte in bytes:
		text += CODE_LETTERS[byte % CODE_LETTERS.length()]
	return text
