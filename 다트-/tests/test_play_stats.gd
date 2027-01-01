extends SceneTree
## 플레이 기록: 동의 전에는 아무것도 안 보내고, 인터넷이 끊겨도 잃지 않으며, 끄면 지우고, 한 판의 수를 바르게 센다.
## 통계 서비스 대신 이 시험 안의 가짜 서버로 보낸다. 실제 저장을 건드리지 않게 APPDATA 를 임시 폴더로 바꾼다.
const PlayStats = preload("res://app/stats/play_stats.gd")
const StatsSender = preload("res://app/stats/stats_sender.gd")
const CardCatalog = preload("res://game/card_round/rules/card_catalog.gd")
const PORT: int = 17993
const SECRET: String = "16813a12f718bc5c620f56944e1abc3ea13ccbac"
const PATH: String = "user://stats/test.cfg"
## 서비스 문서의 이름 규칙: 토막은 1~5개, 한 토막은 64자까지.
const EVENT_ID: String = "^[A-Za-z0-9\\s\\-_\\.\\(\\)\\!\\?]{1,64}(:[A-Za-z0-9\\s\\-_\\.\\(\\)\\!\\?]{1,64}){0,4}$"

class FakeGame extends Node3D:
	signal stray_thrown(data: Dictionary)
	var tutorial: Node = null
	var controller := MatchController.new()

var _server := TCPServer.new()
var _clients: Array[StreamPeerTCP] = []
var _buffers: Array[PackedByteArray] = []
## 서버가 받은 것: {route, events 또는 init 내용}.
var _received: Array[Dictionary] = []
var _answer: int = 200
var _folder: String


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, message: String) -> void:
	if not value:
		printerr("FAIL: ", message)
		quit(1)
		assert(value, message)


func _run() -> void:
	_folder = OS.get_temp_dir().path_join("darty_test_stats_%d" % OS.get_process_id())
	OS.set_environment("APPDATA", _folder)
	check(ProjectSettings.globalize_path("user://").begins_with(_folder), "저장 폴더를 임시 폴더로 돌린다")
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	# 서비스 문서에 적힌 견본 서명.
	check(StatsSender.sign_body('{"test": "test"}'.to_utf8_buffer(), SECRET) == "slnR8CKJtKtFDaESSrqnqQeUvp5FaVV7d5XHxt50N5A=", "서명이 문서의 견본과 같다")
	check(StatsSender.load_keys().is_empty(), "에디터로 켠 게임은 보내지 않는다")
	check(_server.listen(PORT, "127.0.0.1") == OK, "가짜 서버")
	process_frame.connect(_serve)
	await _check_consent()
	await _check_lost_connection()
	await _check_turn_off()
	await _check_refused()
	await _check_match()
	_server.stop()
	_remove(_folder)
	print("PASS: play stats wait for consent, survive a lost connection, stop when turned off and count one match correctly")
	quit()


func _check_consent() -> void:
	var nothing := StatsSender.new()
	root.add_child(nothing)
	nothing.setup({}, PATH)
	check(not nothing.configured, "키가 없으면 기능이 없다")
	nothing.free()
	var sender: StatsSender = _open()
	check(sender.configured and not sender.answered, "처음에는 답이 없다")
	sender.add("match:start:solo", 4)
	await sender.send()
	check(_received.is_empty() and sender._queue.is_empty() and not FileAccess.file_exists(PATH), "답하기 전에는 모으지도 보내지도 적지도 않는다")
	sender.set_allowed(true)
	sender.add("match:start:solo", 4)
	await sender.send()
	check(_received.size() == 2 and _received[0].route == "init", "먼저 접속을 알린다")
	var events: Array = _received[1].data
	check(events.size() == 2 and events[0].category == "user" and events[1].event_id == "match:start:solo" and events[1].value == 4, "접속과 기록이 간다")
	for event: Dictionary in events:
		check(event.v == 2 and event.sdk_version == "rest api v2" and event.session_num == 1 and event.platform == "windows" and str(event.os_version).begins_with("windows 1"), "꼭 있어야 하는 칸")
		check(_matches("^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$", event.session_id) and event.user_id != event.session_id, "무작위 번호")
		check(absi(int(event.client_ts) - int(Time.get_unix_time_from_system()) - 1000) <= 2, "서버 시각에 맞춘다")
		var text: String = JSON.stringify(event)
		for secret: String in [OS.get_environment("USERNAME"), OS.get_environment("COMPUTERNAME"), OS.get_unique_id()]:
			check(secret.is_empty() or not text.contains(secret), "PC 나 사람의 이름이 들어가지 않는다")
	await _close(sender)


func _check_lost_connection() -> void:
	# 지난번 접속의 끝은 다음에 켤 때 간다.
	_received.clear()
	var sender: StatsSender = _open()
	check(sender.answered and sender.allowed, "답을 기억한다")
	_answer = 500
	sender.add("play:minutes", 5)
	await sender.send()
	await sender.send()
	check(_received.is_empty() and sender._queue.size() == 3 and sender._timer.wait_time > StatsSender.SEND_SECONDS * 3.9, "못 보내면 남겨 두고 점점 늦게 다시 한다")
	await process_frame
	await _close(sender)
	_answer = 200
	sender = _open()
	await sender.send()
	var kinds: Array = _received[1].data.map(func(event: Dictionary) -> String: return event.get("event_id", event.category))
	check(kinds == ["session_end", "user", "play:minutes", "session_end", "user"], "껐다 켜도 순서대로 다 간다: %s" % [kinds])
	check(_received[1].data[0].session_num == 1 and _received[1].data[1].session_num == 2 and _received[1].data[4].session_num == 3, "접속 번호가 하나씩 오른다")
	check(sender._queue.is_empty() and sender._timer.wait_time == StatsSender.SEND_SECONDS, "다 보냈다")
	for i in StatsSender.QUEUE_LIMIT + 30: sender.add("play:minutes", i)
	check(sender._queue.size() == StatsSender.QUEUE_LIMIT and sender._queue[-1].value == StatsSender.QUEUE_LIMIT + 29, "너무 쌓이면 오래된 것부터 버린다")
	_received.clear()
	await sender.send()
	check(_received[0].data.size() == StatsSender.BATCH, "한 번에 나눠서 보낸다")
	await _close(sender)


func _check_turn_off() -> void:
	_received.clear()
	var sender: StatsSender = _open()
	check(not sender._queue.is_empty(), "안 보낸 기록이 남아 있다")
	# 보내는 도중에 꺼도 남은 기록이 되살아나지 않는다.
	_answer = 500
	sender.send()
	sender.set_allowed(false)
	while sender._busy: await process_frame
	_answer = 200
	check(sender._queue.is_empty(), "끄면 안 보낸 기록을 지운다")
	sender.add("play:minutes", 5)
	await _close(sender)
	sender = _open()
	await sender.send()
	check(sender.answered and not sender.allowed and _received.is_empty(), "끈 것을 기억하고 보내지 않는다")
	sender.set_allowed(true)
	await sender.send()
	check(_received[1].data.size() == 1 and _received[1].data[0].category == "user", "다시 켜면 새 접속부터")
	await _close(sender)


func _check_refused() -> void:
	_received.clear()
	var sender: StatsSender = _open()
	_answer = 401
	# 일부러 거절당하는 것이라 오류 글은 끈다.
	Engine.print_error_messages = false
	await sender.send()
	Engine.print_error_messages = true
	_answer = 200
	await sender.send()
	check(_received.is_empty(), "키가 틀리면 이번 실행에서는 더 보내지 않는다")
	await _close(sender)
	_remove(ProjectSettings.globalize_path(PATH).get_base_dir())


## 한 판: 카드 3장을 받고 1장을 쓰고(훔친 1장은 받은 것이 아니다) 두 차례를 던진 뒤 벌칙까지.
func _check_match() -> void:
	var stats := PlayStats.new()
	root.add_child(stats)
	stats.sender.setup(_keys(), PATH)
	stats.sender.set_allowed(true)
	stats.sender._queue.clear()
	var game := FakeGame.new()
	root.add_child(game)
	game.add_child(game.controller)
	game.controller.set_process(false)
	game.controller.local_peer_id = 1
	var state: MatchState = game.controller.state
	for id: int in [1, -2]:
		var player := MatchPlayer.new()
		player.peer_id = id
		player.is_bot = id < 0
		state.players.append(player)
	var me: MatchPlayer = state.players[0]
	var bot: MatchPlayer = state.players[1]
	stats.watch(game)
	_show(game, MatchState.Phase.WAITING)
	check(stats.sender._queue.is_empty(), "기다리는 동안은 판이 아니다")
	me.hand.assign([0, 0, 1])
	bot.hand.assign([2, 3, 4])
	_show(game, MatchState.Phase.CARDS)
	_show(game, MatchState.Phase.CARDS)
	game.controller.card_played.emit({"caster": 1, "target": -2, "type": 0})
	game.controller.card_played.emit({"caster": -2, "target": 1, "type": 2})
	me.hand.assign([0, 1, 5])
	_show(game, MatchState.Phase.AIMING)
	# 첫 차례: 세 발을 다 쓴다(과녁 2 · 그중 하나는 몸에 막힘, 딴 데로 던져 사람을 맞힘 1). 남의 딴 데 던지기는 안 센다.
	_turn(game, 0, 3)
	_dart(game, 1, 1, 40)
	_dart(game, 2, 1, 0, -2)
	game.stray_thrown.emit({"peer_id": 1, "victim": -2})
	game.stray_thrown.emit({"peer_id": -2, "victim": 1})
	me.darts = 0
	_show(game, MatchState.Phase.SETTLING)
	_show(game, MatchState.Phase.SETTLING)
	# 봇 차례: 내가 몸으로 막는다.
	_turn(game, 1, 3)
	_dart(game, 3, -2, 0, 1)
	# 2라운드: 한 발도 못 던지고 시간이 끝난다. 그다음 점프 카드로 건너뛴 차례(조준이 안 열림)는 세지 않는다.
	state.round_number = 2
	_turn(game, 0, 3)
	_show(game, MatchState.Phase.SETTLING)
	state.turn_id += 1
	_show(game, MatchState.Phase.SETTLING)
	me.score = 10
	me.hand.assign([0, 1, 5, 6])
	_show(game, MatchState.Phase.CARDS)
	_show(game, MatchState.Phase.FINALE)
	# 벌칙 다트는 세지 않고, 벌칙이 새 판이 되지도 않는다.
	state.punish_target = -2
	_dart(game, 4, 1, 5)
	_show(game, MatchState.Phase.FINISHED)
	var sent: Dictionary = {}
	for event: Dictionary in stats.sender._queue:
		check(_matches(EVENT_ID, event.event_id) and not sent.has(event.event_id), "이름 규칙에 맞고 한 번만: %s" % event.event_id)
		sent[event.event_id] = event.value
	var first: String = CardCatalog.card(0).id
	check(sent.size() == 25 and sent["match:start:solo"] == 2 and sent["match:room:1p"] == 1 and sent["match:preset:casual"] == 1 \
			and sent.has("match:finish:solo") and sent["match:rank:solo"] == 1, "판: %d %s" % [sent.size(), sent])
	check(sent["turn:full:solo"] == 1 and sent["turn:late:solo"] == 1 and sent["turn:left:solo"] == 3 and sent.has("turn:seconds:solo"), "차례: %s" % sent)
	check(sent["dart:thrown:solo"] == 2 and sent["dart:missed:solo"] == 1 and sent["dart:average:solo"] == 20, "다트: %s" % sent)
	check(sent["dart:stray:solo"] == 1 and sent["dart:person:solo"] == 1 and sent["dart:blocked:solo"] == 1 and sent["dart:block:solo"] == 1, "딴 데 던진 다트와 몸: %s" % sent)
	check(sent["round:cards:1"] == 1 and sent["round:cards:0"] == 1 and sent["hinder:give:solo"] == 1 and sent["hinder:take:solo"] == 1, "라운드와 방해: %s" % sent)
	# 받은 다트 6발 중 과녁에 2발 + 카드를 썼다 → 카드만 하는 사람.
	check(sent["style:cards"] == 1, "노는 방식: %s" % sent)
	check(sent["card:dealt:" + first] == 2 and sent["card:used:" + first] == 1 and sent["card:dealt:" + CardCatalog.card(1).id] == 1 \
			and sent["card:dealt:" + CardCatalog.card(6).id] == 1, "카드: %s" % sent)
	# 다음 판을 하다가 나간다.
	stats.sender._queue.clear()
	state.punish_target = 0
	state.match_id += 1
	_show(game, MatchState.Phase.CARDS)
	stats.unwatch()
	var names: Array = stats.sender._queue.map(func(event: Dictionary) -> String: return event.event_id)
	check("match:leave:solo" in names and "match:round:2" in names and "match:finish:solo" not in names \
			and not names.any(func(id: String) -> bool: return id.begins_with("style:")), "중간에 나간 판: %s" % [names])
	_check_style(stats)
	# 카드 id 가 모두 이름 규칙에 맞는다.
	for type: int in CardCatalog.count():
		check(_matches(EVENT_ID, "card:dealt:" + str(CardCatalog.card(type).id)), "카드 이름")
	game.free()
	stats.free()
	await process_frame


func _check_style(stats: PlayStats) -> void:
	# [과녁에 던진 수, 딴 데로 던진 수, 사람을 맞힌 수, 카드를 썼는가, 나와야 할 답]. 받은 다트는 15발.
	for row: Array in [[15, 0, 0, true, "both"], [15, 0, 0, false, "darts"], [7, 0, 0, true, "cards"], [3, 0, 0, false, "idle"],
			[4, 9, 2, true, "people"], [4, 9, 0, true, "cards"], [10, 5, 5, true, "both"]]:
		stats._given = 15
		stats._thrown = row[0]
		stats._counts.assign({"dart:stray": row[1], "dart:person": row[2]})
		stats._used.clear()
		if row[3]: stats._used["big_head"] = 1
		check(stats._style() == row[4], "노는 방식 %s → %s" % [row, stats._style()])


## seat 번째 사람의 새 차례를 연다.
func _turn(game: FakeGame, seat: int, darts: int) -> void:
	game.controller.state.turn_index = seat
	game.controller.state.turn_id += 1
	game.controller.state.players[seat].darts = darts
	_show(game, MatchState.Phase.AIMING)


func _show(game: FakeGame, phase: MatchState.Phase) -> void:
	game.controller.state.phase = phase
	game.controller.changed.emit()


func _dart(game: FakeGame, throw_id: int, peer_id: int, points: int, victim: int = 0) -> void:
	game.controller.state.last_hit = {"throw_id": throw_id, "peer_id": peer_id, "points": points, "victim": victim}
	_show(game, MatchState.Phase.FLIGHT)


func _keys() -> Dictionary:
	return {"game_key": "abc", "secret_key": SECRET, "host": "http://127.0.0.1:%d" % PORT}


func _open() -> StatsSender:
	var sender := StatsSender.new()
	root.add_child(sender)
	sender.setup(_keys(), PATH)
	return sender


## 답을 받는 도중에 지우지 않게 한 프레임 쉰다.
func _close(sender: StatsSender) -> void:
	await process_frame
	sender.free()


static func _matches(pattern: String, text: String) -> bool:
	return RegEx.create_from_string(pattern).search(text) != null


## 가짜 서버: 서명이 맞으면 _answer 로 답한다. 시계는 1000초 빠르다.
func _serve() -> void:
	while _server.is_connection_available():
		_clients.append(_server.take_connection())
		_buffers.append(PackedByteArray())
	for index: int in range(_clients.size() - 1, -1, -1):
		var client: StreamPeerTCP = _clients[index]
		client.poll()
		if client.get_available_bytes() > 0:
			_buffers[index].append_array(client.get_data(client.get_available_bytes())[1])
		if client.get_status() != StreamPeerTCP.STATUS_CONNECTED or _reply(client, _buffers[index]):
			_clients.remove_at(index)
			_buffers.remove_at(index)


func _reply(client: StreamPeerTCP, buffer: PackedByteArray) -> bool:
	var text: String = buffer.get_string_from_ascii()
	var end: int = text.find("\r\n\r\n")
	if end < 0:
		return false
	var length: int = int(RegEx.create_from_string("(?i)content-length: (\\d+)").search(text).get_string(1))
	var body: PackedByteArray = buffer.slice(end + 4)
	if body.size() < length:
		return false
	check(text.contains("Authorization: " + StatsSender.sign_body(body, SECRET) + "\r\n"), "서명이 맞다")
	var route: String = text.get_slice(" ", 1)
	check(route in ["/v2/abc/init", "/v2/abc/events"], "주소: " + route)
	if _answer == 200:
		_received.append({"route": route.get_file(), "data": JSON.parse_string(body.get_string_from_utf8())})
	var reply: String = JSON.stringify({"server_ts": int(Time.get_unix_time_from_system()) + 1000, "enabled": true})
	client.put_data(("HTTP/1.1 %d X\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [_answer, reply.length(), reply]).to_utf8_buffer())
	return true


func _remove(folder: String) -> void:
	for name: String in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(name))
	for name: String in DirAccess.get_directories_at(folder): _remove(folder.path_join(name))
	DirAccess.remove_absolute(folder)
