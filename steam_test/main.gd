extends Control
## 시험판 화면. 스팀 연결은 steam_link.gd, 신호 시험은 signal_test.gd 가 맡는다.
## 시험용 실행 인자(-- 뒤): --auto-host · --auto-code=ABC234 · --enet-host · --enet-join · --seconds=30

const HELLO_SECONDS := 5.0

var link := SteamLink.new()
var test := SignalTest.new()
var _names := {}
var _waiting := {}
var _log := RichTextLabel.new()
var _status := Label.new()
var _room := Label.new()
var _table := RichTextLabel.new()
var _code := LineEdit.new()
var _friends := OptionButton.new()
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
	link.lobby_changed.connect(_show_room)
	link.connected_as_host.connect(test.begin)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): _say("방장과 연결하지 못했어요."); _leave())
	multiplayer.server_disconnected.connect(func(): _say("방장이 나가서 방이 끝났어요."); _leave())
	var options := OS.get_cmdline_user_args()
	for option in options:
		if option.begins_with("--seconds="):
			_seconds = option.get_slice("=", 1).to_float()
	if "--enet-host" in options or "--enet-join" in options:
		_start_enet("--enet-host" in options)
		return
	if not link.start():
		_status.text = "스팀에 연결되지 않았어요"
		return
	_say("스팀에 연결됐어요: %s" % Steam.getPersonaName())
	_fill_friends()
	if link.join_from_launch(OS.get_cmdline_args()):
		return
	for option in options:
		if option == "--auto-host":
			link.host()
		elif option.begins_with("--auto-code="):
			link.join_by_code(option.get_slice("=", 1))


## 스팀 없이 같은 PC 에서 신호 시험만 확인하는 길.
func _start_enet(as_host: bool) -> void:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(7123, 4) if as_host else peer.create_client("127.0.0.1", 7123)
	_say("같은 PC 시험(스팀 없음): %s" % error_string(error))
	if error == OK:
		multiplayer.multiplayer_peer = peer
		if as_host:
			test.begin()


func _process(delta: float) -> void:
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 1.0
		_show_status()
		_show_table()
	for peer_id in _waiting.keys():
		_waiting[peer_id] -= delta
		if _waiting[peer_id] <= 0.0:
			_kick(peer_id, "인사가 없어서")
	if _seconds > 0.0:
		_seconds -= delta
		if _seconds <= 0.0:
			print("== 결과\n", _plain_report())
			_leave()
			get_tree().quit()


func _on_peer_connected(peer_id: int) -> void:
	# ENet 은 지연이 흔들리면 unreliable 신호를 일부러 버린다. 같은 PC 시험에서는 코드만 보려고 끈다.
	if "--no-throttle" in OS.get_cmdline_user_args() and multiplayer.multiplayer_peer is ENetMultiplayerPeer \
			and (multiplayer.is_server() or peer_id == 1):
		multiplayer.multiplayer_peer.get_peer(peer_id).throttle_configure(5000, 32, 0)
	if multiplayer.is_server():
		_waiting[peer_id] = HELLO_SECONDS


func _on_connected() -> void:
	_say("방장과 연결됐어요.")
	var my_name := Steam.getPersonaName() if link.ready_ok else "시험 손님"
	_hello.rpc_id(1, link.code, my_name)
	test.begin()


## 손님이 방장에게: 코드가 맞아야 신호를 주고받는다.
@rpc("any_peer", "call_remote", "reliable", 0)
func _hello(code: String, player_name: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if not _waiting.has(sender):
		return
	if code != link.code or not _in_lobby(sender):
		_kick(sender, "방 코드가 달라서")
		return
	_waiting.erase(sender)
	_names[sender] = player_name.left(32)
	test.allowed.append(sender)
	_say("%s 님이 들어왔어요." % _safe(_names[sender]))


func _in_lobby(peer_id: int) -> bool:
	var peer := multiplayer.multiplayer_peer as SteamMultiplayerPeer
	return peer == null or peer.get_steam_id_for_peer_id(peer_id) in link.members()


func _kick(peer_id: int, reason: String) -> void:
	_waiting.erase(peer_id)
	_say("%s 연결을 끊었어요." % reason)
	multiplayer.multiplayer_peer.disconnect_peer(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	_waiting.erase(peer_id)
	test.allowed.erase(peer_id)
	if _names.has(peer_id):
		_say("%s 님이 나갔어요." % _safe(_names[peer_id]))
		_names.erase(peer_id)


func _leave() -> void:
	test.stop()
	_names.clear()
	_waiting.clear()
	if link.ready_ok:
		link.leave()
	elif multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()


func _invite_overlay() -> void:
	if link.lobby_id == 0:
		_say("먼저 방을 만들어 주세요.")
	elif not Steam.isOverlayEnabled():
		_say("스팀 초대 창(오버레이)이 이 실행에서는 안 떠요. 옆의 친구 목록으로 초대해 주세요.")
	else:
		Steam.activateGameOverlayInviteDialog(link.lobby_id)


func _invite_friend() -> void:
	if link.lobby_id == 0:
		_say("먼저 방을 만들어 주세요.")
	elif _friends.selected >= 0 and _friends.item_count > 0:
		var sent := Steam.inviteUserToLobby(link.lobby_id, int(_friends.get_selected_metadata()))
		_say("초대를 %s" % ("보냈어요. 친구의 스팀 채팅에 떠요." if sent else "보내지 못했어요."))


func _fill_friends() -> void:
	_friends.clear()
	for i in Steam.getFriendCount(4):  # 4 = 서로 친구인 사람
		var id: int = Steam.getFriendByIndex(i, 4)
		if Steam.getFriendPersonaState(id) == 0:
			continue
		_friends.add_item(Steam.getFriendPersonaName(id))
		_friends.set_item_metadata(_friends.item_count - 1, id)


func _show_status() -> void:
	if not link.ready_ok:
		return
	var relay: int = Steam.getRelayNetworkStatus()
	var words := "준비됨" if relay == Steam.NETWORKING_AVAILABILITY_CURRENT else ("실패 (%d)" % relay if relay < 0 else "준비 중")
	_status.text = "스팀: %s   |   스팀 중계: %s" % [Steam.getPersonaName(), words]


func _show_room() -> void:
	if link.lobby_id == 0:
		_room.text = "방에 들어가 있지 않아요"
		return
	var people: Array[String] = []
	for id in link.members():
		people.append(Steam.getFriendPersonaName(id))
	_room.text = "방 코드 %s   |   %s   |   %d명: %s" % [link.code, "방장" if link.is_host else "손님", people.size(), ", ".join(people)]


func _connection_lines() -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	for peer_id in (test.allowed if multiplayer.is_server() else [1]):
		var info := link.connection_report(peer_id)
		if not info.is_empty():
			info.who = _who(peer_id)
			lines.append(info)
	return lines


func _show_table() -> void:
	var text := ""
	for info in _connection_lines():
		text += "%s   중계 %s   IP %s   핑 %d ms\n" % [_safe(info.who), _mark(info.relayed), _mark(info.address_hidden, "안 보임", "보임"), info.ping]
	var rows := test.report()
	if not rows.is_empty():
		text += "\n[table=6][cell][b]신호[/b]   [/cell][cell][b]보낸 사람[/b]   [/cell][cell][b]받은 수[/b]   [/cell][cell][b]빠짐[/b]   [/cell][cell][b]가장 긴 끊김[/b]   [/cell][cell][b]결과[/b][/cell]"
		for row in rows:
			text += "[cell]%s   [/cell][cell]%s   [/cell][cell]%d   [/cell][cell]%d (%.1f%%)   [/cell][cell]%d ms   [/cell][cell]%s[/cell]" % [row.label, _safe(_who(row.speaker)), row.count, row.lost, row.percent, row.gap, _mark(row.ok)]
		text += "[/table]"
	_table.text = text if text != "" else "친구가 들어오면 여기에 결과가 나와요."


func _plain_report() -> String:
	var text := ""
	for info in _connection_lines():
		text += "연결 %s | 중계 %s | IP 숨김 %s | 핑 %d\n" % [info.who, info.relayed, info.address_hidden, info.ping]
	for row in test.report():
		text += "%s | %s | 받음 %d | 빠짐 %d (%.1f%%) | 늦음 %d | 끊김 %dms | %s\n" % [row.label, _who(row.speaker), row.count, row.lost, row.percent, row.late, row.gap, "좋음" if row.ok else "나쁨"]
	return text


func _who(peer_id: int) -> String:
	return "방장" if peer_id == 1 else str(_names.get(peer_id, "손님 %d" % (peer_id % 1000)))


func _mark(good: bool, yes := "좋음", no := "나쁨") -> String:
	return "[color=#8fe0a0]%s[/color]" % yes if good else "[color=#ff9a8a]%s[/color]" % no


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
	_status.text = "스팀에 연결하는 중"
	column.add_child(_status)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	column.add_child(top)
	top.add_child(_button("방 만들기", func(): _leave(); link.host()))
	_code.placeholder_text = "방 코드"
	_code.max_length = SteamLink.CODE_LENGTH
	_code.custom_minimum_size.x = 130
	top.add_child(_code)
	top.add_child(_button("코드로 들어가기", func(): var text := _code.text; _leave(); link.join_by_code(text)))
	top.add_child(_button("코드 복사", func(): DisplayServer.clipboard_set(link.code)))
	top.add_child(_button("방 나가기", _leave))
	var invite := HBoxContainer.new()
	invite.add_theme_constant_override("separation", 10)
	column.add_child(invite)
	invite.add_child(_button("스팀 초대 창 열기", _invite_overlay))
	_friends.custom_minimum_size.x = 260
	invite.add_child(_friends)
	invite.add_child(_button("이 친구 초대", _invite_friend))
	invite.add_child(_button("친구 목록 새로 고침", func(): if link.ready_ok: _fill_friends()))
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


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_leave()
