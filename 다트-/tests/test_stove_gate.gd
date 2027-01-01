extends SceneTree
## 스토브 문지기(app/stove_gate.gd)가 산 사람만 들여보내는지. 스토브 앱 없이 가짜 대답으로 본다.
## 연결 DLL 이 있는 PC 에서는 진짜 DLL 이 열리고, 문지기의 상태 번호와 맞는지도 본다.
const StoveGate = preload("res://app/stove_gate.gd")
const SaveFile = preload("res://app/save_file.gd")


class FakeClient extends RefCounted:
	signal notice_received(message: String, seconds: int, must_quit: bool)
	var answer: int
	var polls: int = 0
	var stopped: bool = false
	var user_id: String = "111"

	func _init(final_state: int) -> void:
		answer = final_state

	func start(_environment: String, _game_id: String, _app_key: String, _open_launcher: bool) -> void:
		pass

	func poll() -> void:
		polls += 1

	func stop() -> void:
		stopped = true

	func get_state() -> int:
		return answer if polls >= 3 else StoveGate.State.CHECKING

	func get_user_id() -> String:
		return user_id

	func get_error() -> String:
		return "fake error"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 산 사람: 들어가고, 화면을 막지 않는다.
	var owner_client := FakeClient.new(StoveGate.State.READY)
	var gate := _gate(owner_client)
	assert(await gate.check("LIVE", "GAME", "KEY"), "산 사람은 들어간다")
	assert(gate._stop_screen == null, "산 사람에게는 막는 화면이 없다")
	assert(SaveFile.account == "stove/111", "토큰은 로그인한 계정의 폴더에 저장한다")
	# 알림: 정한 시간만 보이고 사라진다. 시간이 끝났다는 알림은 게임을 막는다.
	owner_client.notice_received.emit("한 시간 지났어요", 1, false)
	assert(gate._notice.text == "한 시간 지났어요" and gate._stop_screen == null, "알림 글을 그대로 보여 준다")
	gate._process(1.1)
	assert(gate._notice == null, "정한 시간이 지나면 알림이 사라진다")
	owner_client.notice_received.emit("오늘은 그만", 1, true)
	assert(gate._stop_screen != null, "이용 시간이 끝나면 게임을 막는다")
	gate.free()
	assert(owner_client.stopped, "문지기가 사라질 때 SDK 를 끝낸다")

	# 못 들어가는 경우.
	for state: int in [StoveGate.State.NOT_OWNED, StoveGate.State.FAILED]:
		gate = _gate(FakeClient.new(state))
		assert(not await gate.check("LIVE", "GAME", "KEY"), "산 사람이 아니면 못 들어간다")
		assert(gate._stop_screen != null, "까닭을 보여 준다")
		gate.free()
	var nameless := FakeClient.new(StoveGate.State.READY)
	nameless.user_id = ""
	gate = _gate(nameless)
	assert(not await gate.check("LIVE", "GAME", "KEY") and gate._stop_screen != null, "계정을 모르면 들어가지 않는다")
	gate.free()
	for keys: Array in [["", "GAME", "KEY"], ["live", "GAME", "KEY"], ["LIVE", "", "KEY"], ["LIVE", "GAME", ""]]:
		gate = _gate(FakeClient.new(StoveGate.State.READY))
		assert(not await gate.check(keys[0], keys[1], keys[2]), "번호나 키가 잘못되면 못 들어간다")
		gate.free()

	_check_library()

	# 스토브 앱이 다시 켜는 경우: 지금 게임은 끈다(quit 을 부르므로 마지막에 본다).
	gate = _gate(FakeClient.new(StoveGate.State.RESTARTING))
	assert(not await gate.check("LIVE", "GAME", "KEY"), "다시 켜질 때는 들어가지 않는다")
	assert(gate._stop_screen == null, "다시 켜질 때는 오류로 보이지 않는다")
	print("PASS: the stove gate lets only owners in and shows notices")
	quit()


func _gate(client: Object) -> StoveGate:
	var gate := StoveGate.new()
	gate.client = client
	root.add_child(gate)
	return gate


func _check_library() -> void:
	if not FileAccess.file_exists(StoveGate.library_path().get_base_dir().path_join("BaseSDK.dll")):
		print("SKIP: no Stove SDK on this PC")
		return
	var gate := StoveGate.new()
	var client: Object = gate._load_client()
	assert(client != null, "연결 DLL 이 열린다")
	for state: String in StoveGate.State:
		assert(ClassDB.class_get_integer_constant(&"StoveClient", "STATE_" + state) == StoveGate.State[state], "상태 번호가 같다")
	assert(client.call("get_state") == StoveGate.State.IDLE, "시작 전에는 IDLE")
	assert(client.call("get_user_id") == "", "시작 전에는 계정 번호가 없다")
	client.call("poll")
	client.call("stop")
	print("Stove SDK %s" % client.call("get_sdk_version"))
	gate.free()
