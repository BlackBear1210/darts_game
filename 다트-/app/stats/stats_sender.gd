extends Node
## 플레이 기록을 통계 서비스 GameAnalytics 로 보낸다. 무엇을 셀지는 play_stats.gd 가 정한다. class_name 을 만들지 않고 preload 로 부른다.
##
## [동의] 플레이어가 "보내기"를 고르기 전에는 아무것도 모으지도 보내지도 않는다. 끄면 아직 안 보낸 기록도 지운다.
## [개인정보] 이름 · 스토어 계정 · PC 이름을 넣지 않는다. 사람은 이 PC 에서 만든 무작위 번호로만 구분한다.
## [안 보내는 때] 키 파일이 없을 때, 에디터로 켠 게임(개발 중 기록이 섞이지 않게), 전용 서버.
## [인터넷이 끊겨도] 기록을 파일에 두었다가 다음에 보낸다. 게임은 기다리지 않는다.
## 주소 · 서명 · 칸 이름: https://docs.gameanalytics.com/event-tracking-and-integrations/sdks-and-collection-api/api/setup

const SaveFile = preload("res://app/save_file.gd")
## 게임 키와 비밀 키. 저장소가 공개라서 올리지 않는다(견본 = docs/stats_keys.example.cfg).
const KEYS_PATH: String = "res://app/stats_keys.cfg"
const HOST: String = "https://api.gameanalytics.com"
const SEND_SECONDS: float = 20.0
## 못 보내면 기다리는 시간을 두 배씩 늘린다. 이보다 길게는 안 기다린다.
const RETRY_LIMIT_SECONDS: float = 300.0
const TIMEOUT_SECONDS: float = 15.0
const BATCH: int = 50
## 오래 못 보내면 오래된 기록부터 버린다.
const QUEUE_LIMIT: int = 400
## 서비스가 받는 가장 긴 접속 시간(초).
const SESSION_LIMIT: int = 172800

## 키가 있어서 보낼 수 있는 판인가. false 면 묻는 창과 설정 줄도 안 보인다.
var configured: bool = false
## 플레이어가 물음에 답했는가 · 보내도 되는가.
var answered: bool = false
var allowed: bool = false

var _keys: Dictionary = {}
var _path: String = ""
var _user_id: String = ""
var _session_count: int = 0
## 지금 접속: id · num · start · last(마지막으로 살아 있던 시각). 비어 있으면 접속 기록이 없다.
var _session: Dictionary = {}
var _queue: Array[Dictionary] = []
## 지금 보내는 중인 기록. 답이 오기 전에 꺼지면 다시 보내도록 파일에는 같이 적는다.
var _flying: Array[Dictionary] = []
var _http: HTTPRequest
var _timer: Timer
var _busy: bool = false
var _opened: bool = false
## 키가 틀렸거나 서비스가 받지 않는다고 했다. 이번 실행에서는 더 보내지 않는다.
var _refused: bool = false
## 서버 시각 − 이 PC 시각(초).
var _clock_offset: int = 0
var _save_waiting: bool = false


static func load_keys() -> Dictionary:
	var file := ConfigFile.new()
	if OS.has_feature("editor") or not FileAccess.file_exists(KEYS_PATH) or file.load(KEYS_PATH) != OK:
		return {}
	return {"game_key": str(file.get_value("gameanalytics", "game_key", "")).strip_edges(),
		"secret_key": str(file.get_value("gameanalytics", "secret_key", "")).strip_edges(),
		"host": str(file.get_value("gameanalytics", "host", HOST)).strip_edges()}


## 이 계정의 기록 파일. 클라우드가 올리는 saves 폴더 밖에 둔다 — 두 PC 가 같은 기록을 두 번 보내지 않게.
static func default_path() -> String:
	return "user://stats/%s.cfg" % SaveFile.account


func setup(keys: Dictionary, path: String) -> void:
	_keys = keys
	_path = path
	configured = not str(keys.get("game_key", "")).is_empty() and not str(keys.get("secret_key", "")).is_empty()
	if not configured:
		return
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT_SECONDS
	add_child(_http)
	_timer = Timer.new()
	_timer.wait_time = SEND_SECONDS
	_timer.timeout.connect(send)
	add_child(_timer)
	_timer.start()
	_load()
	if allowed:
		_begin_session()


## 플레이어의 답(묻는 창 · 설정).
func set_allowed(on: bool) -> void:
	if not configured or (answered and allowed == on):
		return
	answered = true
	allowed = on
	if on:
		_begin_session()
	else:
		_queue.clear()
		_flying.clear()
		_session.clear()
	save()


## 직접 정한 기록 하나. id = "묶음:이름:…"(다섯 토막까지).
func add(id: String, value: float) -> void:
	if allowed:
		_push({"category": "design", "event_id": id, "value": value}, _session, _now())


## 쌓인 기록을 보낸다. SEND_SECONDS 마다 저절로 불린다.
func send() -> void:
	if _busy or _refused or not allowed or _queue.is_empty():
		return
	_busy = true
	var sent: bool = _opened or await _open()
	if sent and allowed:
		sent = await _send_batch()
	_busy = false
	_timer.start(SEND_SECONDS if sent else minf(_timer.wait_time * 2.0, RETRY_LIMIT_SECONDS))


func save() -> void:
	_save_waiting = false
	if not configured or not answered:
		return
	if not _session.is_empty():
		_session.last = _now()
	var file := ConfigFile.new()
	file.set_value("stats", "allowed", allowed)
	file.set_value("stats", "user_id", _user_id)
	file.set_value("stats", "session_count", _session_count)
	file.set_value("stats", "session", _session)
	file.set_value("stats", "queue", _flying + _queue)
	SaveFile.write(file, _path)


func _load() -> void:
	var file: ConfigFile = SaveFile.read(_path)
	if file == null:
		return
	answered = true
	allowed = bool(file.get_value("stats", "allowed", false))
	_user_id = str(file.get_value("stats", "user_id", ""))
	_session_count = int(file.get_value("stats", "session_count", 0))
	_session = file.get_value("stats", "session", {})
	_queue.assign(file.get_value("stats", "queue", []))


## 새 접속. 지난번 접속의 끝은 꺼질 때 보낼 틈이 없으므로 지금 적는다.
func _begin_session() -> void:
	if not _session.is_empty():
		var length: int = clampi(int(_session.last) - int(_session.start), 0, SESSION_LIMIT)
		_push({"category": "session_end", "length": length}, _session, int(_session.last))
	if _user_id.is_empty():
		_user_id = _random_id()
	_session_count += 1
	_session = {"id": _random_id(), "num": _session_count, "start": _now(), "last": _now()}
	_push({"category": "user"}, _session, _now())


func _push(event: Dictionary, session: Dictionary, at: int) -> void:
	event.merge({"v": 2, "user_id": _user_id, "client_ts": at, "sdk_version": "rest api v2", "os_version": _os_version(),
		"manufacturer": "unknown", "device": "unknown", "platform": _platform(), "session_id": session.id, "session_num": session.num, "build": _build()})
	_queue.append(event)
	if _queue.size() > QUEUE_LIMIT:
		_queue = _queue.slice(_queue.size() - QUEUE_LIMIT)
	if not _save_waiting:
		_save_waiting = true
		save.call_deferred()


## 접속을 알린다. 서버 시각도 여기서 받는다.
func _open() -> bool:
	var answer: Dictionary = await _post("init", {"platform": _platform(), "os_version": _os_version(), "sdk_version": "rest api v2"})
	if answer.code == 200 or answer.code == 201:
		var data: Variant = JSON.parse_string(answer.body)
		if data is Dictionary:
			if data.has("server_ts"):
				_clock_offset = int(data.server_ts) - _now()
			_refused = not bool(data.get("enabled", true))
		_opened = true
		return not _refused
	_check_refused(answer)
	return false


func _send_batch() -> bool:
	_flying = _queue.slice(0, BATCH)
	_queue = _queue.slice(BATCH)
	var events: Array = _flying.map(func(event: Dictionary) -> Dictionary:
		var sent: Dictionary = event.duplicate()
		sent.client_ts = int(event.client_ts) + _clock_offset
		return sent)
	var answer: Dictionary = await _post("events", events)
	# 400 = 몇 개는 틀렸고 나머지는 받았다. 다시 보내도 똑같이 거절하므로 같이 지운다.
	var done: bool = answer.code == 200 or answer.code == 400
	if answer.code == 400:
		printerr("Play stats rejected: ", str(answer.body).left(500))
	if not done:
		_queue = _flying + _queue
		_check_refused(answer)
	_flying = []
	save()
	return done


func _check_refused(answer: Dictionary) -> void:
	if answer.code == 401 or answer.code == 403:
		_refused = true
		printerr("Play stats stopped: the server refused the keys (%d)" % answer.code)


## {code, body}. 인터넷이 안 되면 code 0.
func _post(route: String, data: Variant) -> Dictionary:
	var body: PackedByteArray = JSON.stringify(data).to_utf8_buffer()
	var headers := PackedStringArray(["Content-Type: application/json", "Authorization: " + sign_body(body, str(_keys.secret_key))])
	var url: String = "%s/v2/%s/%s" % [_keys.host, _keys.game_key, route]
	if _http.request_raw(url, headers, HTTPClient.METHOD_POST, body) != OK:
		return {"code": 0, "body": ""}
	var result: Array = await _http.request_completed
	return {"code": int(result[1]) if result[0] == HTTPRequest.RESULT_SUCCESS else 0, "body": (result[3] as PackedByteArray).get_string_from_utf8()}


static func sign_body(body: PackedByteArray, secret: String) -> String:
	return Marshalls.raw_to_base64(Crypto.new().hmac_digest(HashingContext.HASH_SHA256, secret.to_utf8_buffer(), body))


static func _now() -> int:
	return int(Time.get_unix_time_from_system())


## 무작위 번호(UUID v4 모양).
static func _random_id() -> String:
	var bytes: PackedByteArray = Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 0x0f) | 0x40
	bytes[8] = (bytes[8] & 0x3f) | 0x80
	var hex: String = bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4), hex.substr(16, 4), hex.substr(20, 12)]


static func _platform() -> String:
	return "windows" if OS.get_name() == "Windows" else "linux"


## "windows 10.0.22631" 모양. 숫자 세 토막까지만 받는다.
static func _os_version() -> String:
	var parts: PackedStringArray = OS.get_version().split(".").slice(0, 3)
	for part: String in parts:
		if not part.is_valid_int() or part.length() > 5:
			return _platform() + " 0"
	return "%s %s" % [_platform(), ".".join(parts)]


## 게임 버전과 어느 상점 판인지. 통계 화면에서 이것으로 나눠 본다.
static func _build() -> String:
	return "%s %s" % [ProjectSettings.get_setting("application/config/version"), "stove" if OS.has_feature("stove") else "pc"]
