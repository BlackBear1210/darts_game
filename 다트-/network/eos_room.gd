extends Node
## 에픽 온라인 서비스(EOS)로 방을 만들고 방 코드로 들어간다. NetworkSession 이 자식으로 붙여 쓴다.
## 방 규칙 · 참가자 확인은 여기서 하지 않는다. 연결만 만들고 끊는다(시험판 = 저장소의 eos_test/).
##
## [플러그인이 없을 때] 플러그인과 키는 저장소에 없고 내보낼 때만 넣는다(eos_test/export_game.py).
## 그래서 플러그인 이름을 코드에 바로 적지 않고 노드 · 스크립트를 찾아서 쓴다 → 없는 PC 에서도 이 파일이 그대로 읽힌다.

## leave() 를 부르지 않았는데 방이 끝났다(방장이 나감 · 인터넷 끊김 · 창을 닫아 플러그인이 먼저 나감).
signal lost(message: String)

const PLUGIN := "res://addons/epic-online-services-godot/"
const KEYS_PATH := "res://app/eos_keys.cfg"
const KEY_FIELDS: Array[String] = ["product_id", "sandbox_id", "deployment_id", "client_id", "client_secret"]
const MAX_MEMBERS: int = 4
const CODE_LENGTH: int = 6
## 헷갈리는 I · L · O · 0 · 1 은 뺐다.
const CODE_LETTERS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
## 우리 방만 모아 두는 칸. 주고받는 신호가 바뀌면 끝 숫자를 올려 옛 판과 만나지 않게 한다.
const BUCKET := "darty:game:2"
## EOS 는 방 정보 이름을 대문자로 저장한다.
const KEY_CODE := "CODE"
## 새로 만든 방은 1~6초 뒤에야 검색에 나온다(2026-12-30 측정) → 못 찾으면 쉬었다 다시 찾는다.
const SEARCH_TRIES: int = 6
const SEARCH_WAIT: float = 2.0
## 집 인터넷끼리는 약 3초, 휴대폰 핫스팟은 11초까지 걸렸다(2026-12-30). 플러그인 기본값 10초로는 모자란다.
const JOIN_TIMEOUT: float = 25.0

var _eos: Variant
var _rooms: Node
var _logging_in: bool = false
var _connecting: bool = false
var _stopped: bool = false
var _leaving: bool = false


## 이 판에 EOS 플러그인과 키가 들어 있는지.
static func is_available() -> bool:
	return ClassDB.class_exists(&"EOSGMultiplayerPeer") and FileAccess.file_exists(KEYS_PATH)


static func make_code() -> String:
	var text: String = ""
	for byte in Crypto.new().generate_random_bytes(CODE_LENGTH):
		text += CODE_LETTERS[byte % CODE_LETTERS.length()]
	return text


func _ready() -> void:
	_eos = load(PLUGIN + "eos.gd")
	_rooms = get_node("/root/HMultiplayer")
	_rooms.ended.connect(_on_ended)


## 방을 만든다. 잘되면 "", 아니면 까닭.
func host(code: String) -> String:
	_stopped = false
	var error: String = await _log_in()
	if not error.is_empty() or _stopped:
		return error
	_connecting = true
	var hosted: bool = await _rooms.host_async({"max_players": MAX_MEMBERS, "bucket_id": BUCKET, "attributes": {KEY_CODE: code}})
	_connecting = false
	return "" if hosted else _explain("방을 만들지 못했어요.", _rooms.last_result)


## 코드로 방을 찾아 들어간다. 잘되면 "", 아니면 까닭.
func join(code: String) -> String:
	if code.length() != CODE_LENGTH:
		return "방 코드 %d글자를 입력하세요." % CODE_LENGTH
	_stopped = false
	var error: String = await _log_in()
	return error if not error.is_empty() else await _find_and_join(code)


## 방에서 나간다. 만들거나 들어가는 중이면 그것을 그만둔다.
func leave() -> void:
	_stopped = true
	if _connecting or _rooms.is_active():
		_leaving = true
		_rooms.leave_async()
		_leaving = false


func _find_and_join(code: String) -> String:
	var lobbies: Node = get_node("/root/HLobbies")
	var found: Array = []
	for attempt in SEARCH_TRIES:
		if attempt > 0:
			await get_tree().create_timer(SEARCH_WAIT).timeout
		if _stopped:
			return "그만뒀어요."
		found = await lobbies.search_by_attribute_async({_eos.Lobby.SEARCH_BUCKET_ID: BUCKET, KEY_CODE: code})
		if lobbies.last_result != _eos.Result.Success:
			return _explain("방을 찾다가 멈췄어요.", lobbies.last_result)
		if not found.is_empty():
			break
	if _stopped:
		return "그만뒀어요."
	if found.is_empty():
		return "코드가 %s 인 방을 찾지 못했어요. 코드를 다시 확인하세요." % code
	_rooms.join_timeout = JOIN_TIMEOUT
	_connecting = true
	var joined: bool = await _rooms.join_async(found[0])
	_connecting = false
	return "" if joined else _explain("방에 들어가지 못했어요.", _rooms.last_result)


## 처음 한 번만 켜고 로그인한다. 앞에서 그만둔 로그인이 아직 돌고 있으면 끝나기를 기다린다.
func _log_in() -> String:
	while _logging_in:
		await get_tree().process_frame
	_logging_in = true
	var error: String = await _start()
	_logging_in = false
	return error


func _start() -> String:
	var auth: Node = get_node("/root/HAuth")
	if auth.is_logged_in():
		return ""
	var platform: Node = get_node("/root/HPlatform")
	if not platform.is_ready():
		var credentials: RefCounted = _read_keys()
		if credentials == null:
			return "온라인 접속 키가 잘못 들어 있어요."
		# 에픽 로그인 창(오버레이)을 쓰지 않는다. 스토브 안내서의 설정과 같다.
		platform.flags = _eos.Platform.PlatformFlags.DisableOverlay
		if not await platform.setup_eos_async(credentials):
			return _explain("온라인 접속을 시작하지 못했어요.", platform.last_result)
	# 상대에게 IP 가 보이지 않게 에픽 중계로만 연결한다. 방을 만들거나 들어가기 전에 해야 한다.
	var relay: Node = get_node("/root/HP2P")
	if not relay.set_relay_control(_eos.P2P.RelayControl.ForceRelays):
		return _explain("온라인 접속을 시작하지 못했어요.", relay.last_result)
	# 한 PC 의 창들은 같은 사람으로 로그인된다. 창 두 개로 시험할 때 둘째 창에만 붙인다: -- --new-player
	if OS.get_cmdline_user_args().has("--new-player") and not await auth.delete_device_id_async():
		return _explain("새 참가자로 바꾸지 못했어요.", auth.last_result)
	# 이름은 방 안에서 우리 신호로 주고받으므로 에픽에는 보내지 않는다.
	if not await auth.login_anonymous_async("Player"):
		return _explain("온라인에 로그인하지 못했어요.", auth.last_result)
	_rooms.transport = _rooms.Transport.EOS
	_rooms.display_name = "Player"
	return ""


func _read_keys() -> RefCounted:
	var keys: ConfigFile = ConfigFile.new()
	if keys.load(KEYS_PATH) != OK:
		return null
	var credentials: RefCounted = load(PLUGIN + "heos/hcredentials.gd").new()
	credentials.set("product_name", "Darts")
	credentials.set("product_version", "1.0")
	for field in KEY_FIELDS:
		var value: String = str(keys.get_value("eos", field, "")).strip_edges()
		if value.is_empty():
			return null
		credentials.set(field, value)
	return credentials


## 방이 끝나면 multiplayer_peer 가 비어 있다. 부모가 바로 닫지 않으면 경기 화면이 빈 연결에 신호를 보낸다.
func _on_ended(_reason: int) -> void:
	if not _leaving:
		lost.emit("방장이 나갔거나 연결이 끊어졌습니다. 방을 다시 만들거나 참가하세요.")


func _explain(what: String, result: int) -> String:
	var hint: String = ""
	match result:
		_eos.Result.Canceled:
			return "그만뒀어요."
		_eos.Result.NoConnection, _eos.Result.TimedOut:
			hint = " 인터넷이나 방장 쪽 연결을 확인하세요."
		_eos.Result.LobbyTooManyPlayers:
			hint = " 방이 가득 찼어요."
		_eos.Result.NotFound:
			hint = " 방이 없어졌어요."
		_eos.Result.InvalidCredentials, _eos.Result.InvalidAuth, _eos.Result.AccessDenied, _eos.Result.MissingPermissions:
			hint = " 온라인 접속 키를 확인하세요."
	return "%s%s (%s)" % [what, hint, _eos.result_str(result)]
