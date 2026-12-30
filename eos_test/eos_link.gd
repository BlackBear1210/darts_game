class_name EosLink
extends Node
## EOS 로비(방) · 방 코드 · 에픽 중계 연결을 맡는다. 게임에 옮길 때 이 파일을 바탕으로 쓴다.
## 연결 모양은 지금 게임과 같다: 손님은 방장에게만 연결한다.

signal log_line(text: String)
signal room_changed
signal hosted
signal failed(message: String)
signal ended(message: String)

const KEYS_FILE := "eos_keys.cfg"
const KEY_FIELDS: Array[String] = ["product_id", "sandbox_id", "deployment_id", "client_id", "client_secret"]
const MAX_MEMBERS := 4
const CODE_LENGTH := 6
const CODE_LETTERS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"  ## 헷갈리는 I · L · O · 0 · 1 은 뺐다.
const BUCKET := "darty:test"  ## 우리 방만 모아 두는 칸 이름.
const KEY_CODE := "CODE"  ## EOS 는 방 정보 이름을 대문자로 저장한다.

## 새로 만든 방은 몇 초 뒤에야 검색에 나온다(12월 30일에 재 보니 1~6초) → 못 찾으면 잠깐씩 쉬며 다시 찾는다.
const SEARCH_TRIES := 6
const SEARCH_WAIT := 2.0

var ready_ok := false
var code := ""
var _busy := false  ## 방을 만들거나 들어가는 중. 버튼을 두 번 눌러도 한 번만 한다.
var _connecting := false
var _search_stopped := false  ## 찾는 중에 방 나가기를 눌렀다.
var _watched: EOSGMultiplayerPeer
var _relayed := {}  ## 상대의 EOS 번호 → 중계로 연결됐는지


func _ready() -> void:
	HMultiplayer.ended.connect(_on_ended)


## 키를 읽고 EOS 에 로그인한다. new_player 는 한 PC 에서 창 두 개로 시험할 때만 쓴다.
func start(player_name: String, new_player: bool) -> bool:
	var credentials := _read_keys()
	if credentials == null:
		return false
	HMultiplayer.transport = HMultiplayer.Transport.EOS
	HMultiplayer.display_name = player_name
	# 에픽 로그인 창(오버레이)을 쓰지 않는다. 스토브 안내서의 설정과 같다.
	HPlatform.flags = EOS.Platform.PlatformFlags.DisableOverlay
	if not await HPlatform.setup_eos_async(credentials):
		return _fail("EOS 를 시작하지 못했어요.", HPlatform.last_result)
	# IP 를 숨긴다: 에픽 중계로만 연결한다. 방을 만들거나 들어가기 전에 해야 한다.
	if not HP2P.set_relay_control(EOS.P2P.RelayControl.ForceRelays):
		return _fail("중계만 쓰도록 바꾸지 못했어요. IP 가 보일 수 있어서 멈췄어요.", HP2P.last_result)
	if new_player and not await HAuth.delete_device_id_async():
		return _fail("새 참가자로 바꾸지 못했어요.", HAuth.last_result)
	if not await HAuth.login_anonymous_async(player_name):
		return _fail("EOS 에 로그인하지 못했어요.", HAuth.last_result)
	ready_ok = true
	log_line.emit("EOS 에 로그인했어요. 에픽 중계만 써요.")
	return true


## EOS 없이 같은 PC 에서 신호 시험만 확인하는 길.
func start_local(player_name: String) -> void:
	HMultiplayer.transport = HMultiplayer.Transport.ENET
	HMultiplayer.enet_port = 7124
	HMultiplayer.display_name = player_name


func host() -> void:
	if _busy:
		return
	_busy = true
	await leave()
	log_line.emit("방을 만드는 중")
	var new_code := make_code()
	_connecting = true
	var success := await HMultiplayer.host_async({"max_players": MAX_MEMBERS, "bucket_id": BUCKET, "attributes": {KEY_CODE: new_code}})
	_connecting = false
	if success:
		code = new_code
		log_line.emit("방을 만들었어요. 방 코드 %s" % code)
		hosted.emit()
	else:
		_fail("방을 만들지 못했어요.", HMultiplayer.last_result)
	_busy = false
	room_changed.emit()


func join_by_code(text: String) -> void:
	var wanted := text.strip_edges().to_upper()
	if wanted.length() != CODE_LENGTH:
		failed.emit("방 코드는 %d글자예요." % CODE_LENGTH)
		return
	if _busy:
		return
	_busy = true
	await leave()
	log_line.emit("코드 %s 로 방을 찾는 중" % wanted)
	_search_stopped = false
	var found: Array[HLobby] = []
	for i in SEARCH_TRIES:
		if i > 0:
			await get_tree().create_timer(SEARCH_WAIT).timeout
		if not _search_stopped:
			found = await HLobbies.search_by_attribute_async({EOS.Lobby.SEARCH_BUCKET_ID: BUCKET, KEY_CODE: wanted})
		if _search_stopped or not found.is_empty() or HLobbies.last_result != EOS.Result.Success:
			break
	if _search_stopped:
		log_line.emit("그만뒀어요.")
	elif HLobbies.last_result != EOS.Result.Success:
		_fail("방을 찾다가 멈췄어요.", HLobbies.last_result)
	elif found.is_empty():
		failed.emit("코드 %s 인 방을 찾지 못했어요." % wanted)
	else:
		await _join(found[0], wanted)
	_busy = false
	room_changed.emit()


func join_local() -> void:
	await _join("", "")


func _join(target: Variant, wanted: String) -> void:
	# 손님은 연결되자마자 방장에게 코드를 보낸다 → 기다리기 전에 넣어 둔다.
	code = wanted
	_connecting = true
	var success := await HMultiplayer.join_async(target)
	_connecting = false
	if not success:
		code = ""
		_fail("방에 들어가지 못했어요.", HMultiplayer.last_result)


func leave() -> void:
	code = ""
	_search_stopped = true
	_relayed.clear()
	# 들어가는 중이면 그것도 취소된다.
	if HMultiplayer.is_active() or _connecting:
		await HMultiplayer.leave_async()
	room_changed.emit()


## 방에 있는 사람 수. 방에 없으면 0.
func member_count() -> int:
	return HMultiplayer.lobby.members.size() if HMultiplayer.lobby != null else 0


## 연결한 사람이 정말 이 방(로비)에 들어온 사람인지. 로비 소식이 연결보다 늦게 올 수 있어서 부르는 쪽이 잠깐 다시 묻는다.
func is_member(peer_id: int) -> bool:
	if HMultiplayer.transport == HMultiplayer.Transport.ENET:
		return true
	return HMultiplayer.lobby != null and HMultiplayer.lobby.get_member_by_product_user_id(HMultiplayer.get_peer_user_id(peer_id)) != null


## 중계로 연결됐으면 true, 직접 연결이면 false, 아직 모르면 null.
func is_relayed(peer_id: int) -> Variant:
	return _relayed.get(HMultiplayer.get_peer_user_id(peer_id))


func _process(_delta: float) -> void:
	# HMultiplayer 가 연결을 새로 만들 때마다 연결 방식 소식을 받는다.
	var peer := multiplayer.multiplayer_peer as EOSGMultiplayerPeer
	if peer != _watched:
		_watched = peer
		if peer != null:
			peer.peer_connection_established.connect(_on_route_known)


func _on_route_known(data: Dictionary) -> void:
	_relayed[data.remote_user_id] = data.network_type == EOS.P2P.NetworkConnectionType.RelayedConnection


func _on_ended(reason: HMultiplayer.EndReason) -> void:
	if reason == HMultiplayer.EndReason.LEFT:
		return
	code = ""
	_relayed.clear()
	ended.emit("방장이 나갔거나 연결을 끊었어요." if reason == HMultiplayer.EndReason.HOST_LEFT else "방과 연결이 끊겼어요.")
	room_changed.emit()


## 에디터에서는 이 폴더의, 내보낸 시험판에서는 exe 옆의 키 파일을 읽는다.
static func keys_path() -> String:
	var folder := ProjectSettings.globalize_path("res://") if OS.has_feature("editor") else OS.get_executable_path().get_base_dir()
	return folder.path_join(KEYS_FILE)


func _read_keys() -> HCredentials:
	var keys := ConfigFile.new()
	var error := keys.load(keys_path())
	if error != OK:
		failed.emit("키 파일을 읽지 못했어요. %s 파일이 있는지 봐 주세요. (%s)" % [KEYS_FILE, error_string(error)])
		return null
	var credentials := HCredentials.new()
	credentials.product_name = "EOS Test"
	credentials.product_version = "1.0"
	for field in KEY_FIELDS:
		var value := str(keys.get_value("eos", field, "")).strip_edges()
		if value.is_empty():
			failed.emit("%s 의 %s 칸이 비어 있어요." % [KEYS_FILE, field])
			return null
		credentials.set(field, value)
	return credentials


func _fail(message: String, result: EOS.Result) -> bool:
	if result == EOS.Result.Canceled:
		log_line.emit("그만뒀어요.")
		return false
	var hint := ""
	match result:
		EOS.Result.InvalidCredentials, EOS.Result.InvalidAuth:
			hint = " 키를 다시 확인해 주세요."
		EOS.Result.AccessDenied, EOS.Result.MissingPermissions:
			hint = " 에픽 포털의 클라이언트 정책을 확인해 주세요."
		EOS.Result.NoConnection, EOS.Result.TimedOut:
			hint = " 인터넷이나 방장 쪽 연결을 확인해 주세요."
		EOS.Result.LobbyTooManyPlayers:
			hint = " 방이 가득 찼어요."
		EOS.Result.NotFound:
			hint = " 방이 없어졌어요."
	failed.emit("%s%s (%s)" % [message, hint, EOS.result_str(result)])
	return false


static func make_code() -> String:
	var bytes := Crypto.new().generate_random_bytes(CODE_LENGTH)
	var text := ""
	for byte in bytes:
		text += CODE_LETTERS[byte % CODE_LETTERS.length()]
	return text
