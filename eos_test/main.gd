extends Control
## 시험판 화면. EOS 연결은 eos_link.gd, 신호 시험은 signal_test.gd 가 맡는다.
## 시험용 실행 인자(-- 뒤): --auto-host · --auto-code=ABC234 · --enet-host · --enet-join · --new-player · --seconds=30

const HELLO_SECONDS := 5.0

var link := EosLink.new()
var test := SignalTest.new()
var _my_name := "참가자 %d" % randi_range(1000, 9999)
var _names := {}
var _waiting := {}  ## 방장이 아직 확인하지 않은 손님: 남은 시간과 인사 내용
var _pings := {}
var _log := RichTextLabel.new()
var _status := Label.new()
var _room := Label.new()
var _table := RichTextLabel.new()
var _code := LineEdit.new()
var _refresh := 0.0
var _seconds := 0.0


func _ready() -> void:
	link.name = "Link"
	test.name = "Test"
	add_child(link)
	add_child(test)
	_build()
	link.log_line.connect(_say)
	link.failed.connect(func(text): _say("[color=#ff9a8a]%s[/color]" % text))
	link.room_changed.connect(_show_room)
	link.hosted.connect(test.begin)
	link.ended.connect(_say)
	# 창을 닫을 때처럼 플러그인이 스스로 방을 나가는 때도 있다. 방이 끝나면 multiplayer_peer 가 비므로 신호를 바로 멈춘다.
	HMultiplayer.ended.connect(func(_reason): _clear())
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	var options := OS.get_cmdline_user_args()
	for option in options:
		if option.begins_with("--seconds="):
			_seconds = option.get_slice("=", 1).to_float()
	if "--enet-host" in options or "--enet-join" in options:
		_status.text = "같은 PC 시험 (EOS 없음)"
		link.start_local(_my_name)
		if "--enet-host" in options:
			link.host()
		else:
			link.join_local()
		return
	if not await link.start(_my_name, "--new-player" in options):
		_status.text = "EOS 에 연결되지 않았어요"
		return
	_status.text = "EOS: 로그인됨   |   내 이름: %s" % _my_name
	for option in options:
		if option == "--auto-host":
			link.host()
		elif option.begins_with("--auto-code="):
			link.join_by_code(option.get_slice("=", 1))


func _process(delta: float) -> void:
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 1.0
		_show_room()
		_show_table()
		for peer_id in _partners():
			_ping.rpc_id(peer_id, Time.get_ticks_msec())
	for peer_id in _waiting.keys():
		_check_guest(peer_id, delta)
	if _seconds > 0.0:
		_seconds -= delta
		if _seconds <= 0.0:
			print("== 결과\n", _plain_report())
			await _leave()
			get_tree().quit()


func _on_peer_connected(peer_id: int) -> void:
	# ENet 은 지연이 흔들리면 unreliable 신호를 일부러 버린다. 같은 PC 시험에서는 코드만 보려고 끈다.
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer and (multiplayer.is_server() or peer_id == 1):
		multiplayer.multiplayer_peer.get_peer(peer_id).throttle_configure(5000, 32, 0)
	if multiplayer.is_server():
		_waiting[peer_id] = {"left": HELLO_SECONDS, "code": null, "name": ""}


func _on_connected() -> void:
	_say("방장과 연결됐어요.")
	_hello.rpc_id(1, link.code, _my_name)
	test.begin()


## 손님이 방장에게: 코드가 맞고 이 방에 들어온 사람이어야 신호를 주고받는다.
@rpc("any_peer", "call_remote", "reliable", 0)
func _hello(code: String, player_name: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and _waiting.has(sender):
		_waiting[sender].code = code
		_waiting[sender].name = player_name.left(32)


func _check_guest(peer_id: int, delta: float) -> void:
	var guest: Dictionary = _waiting[peer_id]
	guest.left -= delta
	# 같은 PC 시험에는 방 코드가 없다(손님이 빈 글자를 보낸다).
	var expected := link.code if HMultiplayer.transport == HMultiplayer.Transport.EOS else ""
	if guest.code != null and guest.code != expected:
		_kick(peer_id, "방 코드가 달라서")
	elif guest.code != null and link.is_member(peer_id):
		_waiting.erase(peer_id)
		_names[peer_id] = guest.name
		test.allowed.append(peer_id)
		_say("%s 님이 들어왔어요." % _safe(guest.name))
	elif guest.left <= 0.0:
		_kick(peer_id, "인사가 없거나 방에 없는 사람이라서")


func _kick(peer_id: int, reason: String) -> void:
	_waiting.erase(peer_id)
	_say("%s 연결을 끊었어요." % reason)
	multiplayer.multiplayer_peer.disconnect_peer(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	_waiting.erase(peer_id)
	_pings.erase(peer_id)
	test.allowed.erase(peer_id)
	if _names.has(peer_id):
		_say("%s 님이 나갔어요." % _safe(_names[peer_id]))
		_names.erase(peer_id)


@rpc("any_peer", "call_remote", "unreliable", 0)
func _ping(sent_at: int) -> void:
	_pong.rpc_id(multiplayer.get_remote_sender_id(), sent_at)


@rpc("any_peer", "call_remote", "unreliable", 0)
func _pong(sent_at: int) -> void:
	_pings[multiplayer.get_remote_sender_id()] = Time.get_ticks_msec() - sent_at


func _clear() -> void:
	test.stop()
	_names.clear()
	_waiting.clear()
	_pings.clear()


func _leave() -> void:
	_clear()
	await link.leave()


## 지금 신호를 주고받는 상대: 방장은 확인을 마친 손님들, 손님은 방장.
func _partners() -> Array[int]:
	if not HMultiplayer.is_active():
		return []
	var connected := multiplayer.get_peers()
	var candidates: Array[int] = [1]
	if multiplayer.is_server():
		candidates = test.allowed
	return candidates.filter(func(peer_id): return connected.has(peer_id))


func _show_room() -> void:
	if not HMultiplayer.is_active():
		_room.text = "방에 들어가 있지 않아요"
		return
	_room.text = "방 코드 %s   |   %s   |   %d명" % [link.code, "방장" if HMultiplayer.is_host() else "손님", link.member_count()]


func _show_table() -> void:
	var text := ""
	for peer_id in _partners():
		var relayed: Variant = link.is_relayed(peer_id)
		text += "%s   중계 %s   핑 %d ms\n" % [_safe(_who(peer_id)), "모름" if relayed == null else _mark(relayed), _pings.get(peer_id, -1)]
	var rows := test.report()
	if not rows.is_empty():
		text += "\n[table=6][cell][b]신호[/b]   [/cell][cell][b]보낸 사람[/b]   [/cell][cell][b]받은 수[/b]   [/cell][cell][b]빠짐[/b]   [/cell][cell][b]가장 긴 끊김[/b]   [/cell][cell][b]결과[/b][/cell]"
		for row in rows:
			text += "[cell]%s   [/cell][cell]%s   [/cell][cell]%d   [/cell][cell]%d (%.1f%%)   [/cell][cell]%d ms   [/cell][cell]%s[/cell]" % [row.label, _safe(_who(row.speaker)), row.count, row.lost, row.percent, row.gap, _mark(row.ok)]
		text += "[/table]"
	_table.text = text if text != "" else "친구가 들어오면 여기에 결과가 나와요."


func _plain_report() -> String:
	var text := ""
	for peer_id in _partners():
		text += "연결 %s | 중계 %s | 핑 %d\n" % [_who(peer_id), link.is_relayed(peer_id), _pings.get(peer_id, -1)]
	for row in test.report():
		text += "%s | %s | 받음 %d | 빠짐 %d (%.1f%%) | 늦음 %d | 끊김 %dms | %s\n" % [row.label, _who(row.speaker), row.count, row.lost, row.percent, row.late, row.gap, "좋음" if row.ok else "나쁨"]
	return text


func _who(peer_id: int) -> String:
	return "방장" if peer_id == 1 else str(_names.get(peer_id, "손님 %d" % (peer_id % 1000)))


func _mark(good: bool) -> String:
	return "[color=#8fe0a0]좋음[/color]" if good else "[color=#ff9a8a]나쁨[/color]"


func _safe(text: String) -> String:
	return text.replace("[", "[lb]")


func _say(text: String) -> void:
	print(text)
	_log.append_text("%s  %s\n" % [Time.get_time_string_from_system(), text])


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 40
	button.pressed.connect(action)
	return button


## 로그인 전에 누르면 까닭을 알려 준다.
func _when_ready(action: Callable) -> void:
	if link.ready_ok:
		_clear()
		action.call()
	else:
		_say("아직 EOS 에 로그인하지 않았어요.")


func _build() -> void:
	var look := Theme.new()
	var letters := SystemFont.new()
	letters.font_names = PackedStringArray(["Malgun Gothic"])
	look.default_font = letters
	look.default_font_size = 17
	theme = look
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	_status.text = "EOS 에 연결하는 중"
	column.add_child(_status)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	column.add_child(top)
	top.add_child(_button("방 만들기", _when_ready.bind(link.host)))
	_code.placeholder_text = "방 코드"
	_code.max_length = EosLink.CODE_LENGTH
	_code.custom_minimum_size.x = 130
	top.add_child(_code)
	top.add_child(_button("코드로 들어가기", _when_ready.bind(func(): link.join_by_code(_code.text))))
	top.add_child(_button("코드 복사", func(): DisplayServer.clipboard_set(link.code)))
	top.add_child(_button("방 나가기", _leave))
	_room.text = "방에 들어가 있지 않아요"
	column.add_child(_room)
	_table.bbcode_enabled = true
	_table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_table.size_flags_stretch_ratio = 2.0
	column.add_child(_table)
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_log)
