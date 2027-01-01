extends Node
## 지속되는 연결 노드와 교체되는 화면을 조립한다.

## 경기 장면(game.tscn)·소품·오락기 모델은 타이틀 화면에서 뒤에서 미리 읽어 붙잡아 둔다(2026-11-17 밤 "실행·나갈 때 렉").
## 예전 preload 는 첫 화면이 뜨기 전에 1.2초를 더 기다리게 했다.
const AssetWarmup = preload("res://app/asset_warmup.gd")
## 경기 화면(GameView) · 경기 HUD(GameHUD)는 여기서 이름을 쓰거나 preload 하지 않는다(2026-12-21 "F5 가 오래 걸린다"):
## 클래스 이름을 적기만 해도 그 스크립트와 딸린 스크립트 2만 4천 줄을 첫 화면 전에 읽는다. 뒤에서 읽는 AssetWarmup 장면으로만 만든다.
## 로딩창(2026-12-03 "렉을 로딩창으로 대체"). 화면이 멈추는 일(펍 짓기 · 경기 장면 만들기 · 첫 그리기)을 덮는다.
## 실측(이 PC): 켤 때 펍을 짓는 순간 1.2초 · 방 만들기 0.75초 멈춤. 경기 모델 파일은 펍을 지은 직후 다 읽히고,
## 그 뒤 캐릭터 · 효과음 미리 만들기(약 7초)는 멈춤 없이 뒤에서 이어지므로 켤 때 로딩창은 그것까지 기다리지 않는다.
const LoadingScreen = preload("res://ui/loading_screen.gd")
## 켤 때 로딩창이 아무리 늦어도 걷히는 시간(초) — 첫 실행 · 느린 PC 에서 영영 안 걷히지 않게.
const BOOT_LOADING_LIMIT: float = 12.0

@onready var session: NetworkSession = $NetworkSession
@onready var lobby: LobbyView = $Lobby

@export var developer_mode: bool = false

const FrontDoor = preload("res://lobby/front_door.gd")
const SettingsPanel = preload("res://ui/settings_panel.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const PlayerWallet = preload("res://app/player_wallet.gd")
const SaveGuard = preload("res://app/save_guard.gd")
const PlayStats = preload("res://app/stats/play_stats.gd")
const StatsQuestion = preload("res://ui/stats_question.gd")
const Style = preload("res://ui/lounge_style.gd")
var front: Control
var settings_panel: CanvasLayer
var stats := PlayStats.new()
var _account_open: bool = false
var _lounge_memory: Dictionary = {}
## 경기 화면(game/game.gd GameView)과 경기 HUD(ui/game_hud.gd GameHUD) — 위 설명 때문에 바탕 형으로 적는다.
var _game: Node3D
var _hud: CanvasLayer
var _loaded_match_id: int = 0
var _dedicated: bool = false
var _backend: BackendConnection
## 켤 때 app/boot.gd 가 먼저 띄워 둔 로딩창 — 붙이기 전에 넘겨받는다. main.tscn 을 바로 열면(시험 · F6) null.
var boot_screen: LoadingScreen
## 지금 덮고 있는 로딩창(없으면 null)과, 방 입장 로딩창이 다 덮여 경기 장면을 만들어도 되는지.
var _loading: LoadingScreen
var _loading_covered: bool = false
## 경기 모델 미리 읽기를 시작했는지(= 펍 파일을 다 읽었다 · 켤 때 로딩창 1발).
var _warmup_started: bool = false


## 창이 앞에 있는지(2026-12-05 설정 "창이 뒤에 있으면 소리 끄기"). 켜 두지 않았으면 소리는 그대로다.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Preferences.window_focused = what == NOTIFICATION_APPLICATION_FOCUS_IN
		Preferences.apply_audio()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	# 2026-11-29: 글꼴을 따로 안 정한 HUD·로비·맵 안 3D 글자도 주아(본문 글꼴)로 보이게 한다.
	Style.use_everywhere()
	Preferences.load_saved()
	# 토큰 지갑(2026-11-23). 스토브판은 app/stove_gate.gd 가 계정을 정한 뒤라 그 계정의 지갑을 읽는다.
	PlayerWallet.load_saved()
	stats.name = "PlayStats"
	add_child(stats)
	front = FrontDoor.new()
	front.name = "FrontDoor"
	front.online = session.is_online_build()
	front.accounts = args.has("--backend-url")
	add_child(front)
	# 경기 모델 미리 읽기는 타이틀 뒤 펍 파일을 다 읽은 다음에 시작한다(같이 읽으면 펍이 2초 넘게 늦게 뜬다).
	var backdrop: Node = front.get("_backdrop")
	if backdrop != null and not backdrop.call("is_built"):
		backdrop.connect("loaded", _start_warmup, CONNECT_ONE_SHOT)
	else:
		_start_warmup()
	front.host_requested.connect(func(options: RoomSettings, player_name: String, password: String, port: int) -> void:
		session.host_room(player_name, port, options, password))
	front.join_requested.connect(func(player_name: String, address: String, port: int, code: String, password: String) -> void:
		session.join_room(player_name, address, port, code, password))
	front.connect_cancelled.connect(session.leave_room)
	front.settings_requested.connect(open_settings)
	front.tutorial_requested.connect(start_tutorial)
	front.login_requested.connect(func() -> void:
		_account_open = true
		front.hide()
		lobby.show())
	_dedicated = OS.has_feature("dedicated_server") or args.has("--server")
	if not _dedicated:
		stats.sender.setup(PlayStats.StatsSender.load_keys(), PlayStats.StatsSender.default_path())
	if _shows_loading():
		_boot_loading(backdrop)
	if not _dedicated and args.has("--port"):
		var port_index := args.find("--port") + 1
		if port_index < args.size() and args[port_index].is_valid_int():
			lobby.get_node("%PortInput").value = int(args[port_index])
	if args.has("--backend-url") and not _configure_backend(args):
		get_tree().quit(1)
		return
	lobby.host_requested.connect(session.host_room)
	lobby.join_requested.connect(_join_room)
	lobby.ready_requested.connect(session.set_ready)
	lobby.start_requested.connect(session.start_match)
	lobby.leave_requested.connect(session.leave_room)
	session.changed.connect(_refresh_screen)
	_refresh_screen()
	developer_mode = (developer_mode or args.has("--developer")) and not _dedicated and _backend == null and OS.is_debug_build() and not args.has("--normal") and not args.has("--role")
	if _dedicated:
		var port: int = NetworkSession.DEFAULT_PORT
		if args.has("--port"):
			var index := args.find("--port") + 1
			if index >= args.size() or not args[index].is_valid_int():
				printerr("--port requires an integer (1024~65535)")
				get_tree().quit(1)
				return
			port = int(args[index])
		var error := session.host_dedicated(port)
		if error != OK:
			printerr("Dedicated server startup failed: %s" % error_string(error))
			get_tree().quit(1)
			return
		print("Dedicated server listening on UDP %d (2~4 players)" % port)
	session.developer_authorized = developer_mode
	if developer_mode and args.has("--quick-test"):
		_boot_developer.call_deferred()


func _boot_developer() -> void:
	session.host_room("플레이어", NetworkSession.DEFAULT_PORT)
	if not session.is_host():
		return
	session.enable_bots()
	session.set_ready(true)
	session.start_match()


func _refresh_screen() -> void:
	var social: bool = session.room.settings.social_lobby
	var in_game: bool = session.room.phase != RoomState.Phase.LOBBY or (social and session.local_peer_id != 0 and not session.is_connecting)
	lobby.visible = not in_game and not _dedicated and _account_open
	if front != null:
		front.visible = not in_game and not _dedicated and not _account_open
		front.show_status(session.message if session.local_peer_id == 0 else "", session.is_connecting)
	lobby.render(session.room, session.local_peer_id, session.is_connecting, session.message)
	if not in_game:
		_remove_game()
		_drop_room_loading()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if _game != null and (_game.controller.state.match_id != session.room.match_id or (session.room.phase == RoomState.Phase.LOBBY and _game.controller.state.phase != MatchState.Phase.WAITING and not _game.controller.card_test_active)):
		# 경기 시작(경기 번호가 바뀜)·로비로 돌아오기: 라운지 방에서는 화면을 그대로 두고 경기 상태만 새로 한다
		# (2026-11-18 "방 만든 뒤 대기 없애기" — 지우고 새로 만들면 펍 1.2초 · 오락실 1.9초 멈췄다).
		# 전용 서버는 경기마다 계정 기록(_backend.watch_match)을 새로 묶어야 해서 예전처럼 새로 만든다.
		if social and not _dedicated:
			_game.begin_match(session.room)
		else:
			_remove_game()
	if _game == null:
		# 경기 장면을 만드는 동안 화면이 멈춘다 → 먼저 로딩창을 덮고, 덮인 화면이 그려진 뒤 다시 이 함수로 온다(_cover_room).
		if not _covered_for_game():
			return
		_game = AssetWarmup.scene(AssetWarmup.GAME_SCENE).instantiate()
		_game.name = "Game"
		add_child(_game)
		_game.developer_enabled = developer_mode
		_game.controller.developer_enabled = developer_mode
		_game.configure(session.room, session.local_peer_id, session)
		if social and session.room.phase != RoomState.Phase.LOBBY:
			# 로딩 장면을 교체해도 참여한 사람은 테이블에 앉아서 카드 턴을 맞는다.
			for player in session.room.players:
				_game.force_seat(player.peer_id)
		if _game.lounge != null and not _lounge_memory.is_empty():
			_game.lounge.objects.assign(_lounge_memory.objects)
			_game.lounge.music = _lounge_memory.music.duplicate(true)
			_game.lounge.intoxication = _lounge_memory.intoxication.duplicate(true)
		_game.settings_requested.connect(open_settings)
		stats.watch(_game)
		if _game.tutorial != null: _game.tutorial.finished.connect(_end_tutorial, CONNECT_DEFERRED)
		session.check_ready = _game.is_seated
		if _dedicated and _backend != null:
			_backend.watch_match(_game.controller, session.account_ids)
		if _dedicated:
			_game.set_process_unhandled_input(false)
			_game.camera.current = false
		else:
			_hud = AssetWarmup.scene(AssetWarmup.HUD_SCENE).instantiate()
			_hud.name = "GameHUD"
			add_child(_hud)
			_hud.leave_requested.connect(session.leave_room)
			_hud.lobby_requested.connect(session.return_to_lobby)
			_hud.configure(_game.controller, _game.throw_input)
	_game.sync_room(session.room)
	if session.room.phase == RoomState.Phase.PLAYING:
		_game.controller.start()
	if not _dedicated and session.room.phase == RoomState.Phase.LOADING and _loaded_match_id != session.room.match_id:
		_loaded_match_id = session.room.match_id
		# 화면 생성과 signal 처리를 끝낸 뒤 로딩 완료를 알린다.
		session.confirm_loaded.call_deferred(_loaded_match_id)


## 펍에서 봇 1명과 하는 튜토리얼 방을 연다(첫 화면 메뉴 · 처음 켰을 때).
func start_tutorial() -> void:
	session.host_room(front.player_name, front.port, RoomSettings.tutorial_room())


## 게임을 처음 켠 사람이면 메뉴 대신 바로 튜토리얼로 들어간다. 그사이 다른 것을 눌렀으면 방해하지 않는다.
func _offer_first_tutorial() -> void:
	if not PlayerWallet.tutorial_done and SaveGuard.can_write() and _backend == null and _is_idle():
		start_tutorial()


## 첫 화면에서 아직 아무것도 누르지 않았는가.
func _is_idle() -> bool:
	return not developer_mode and session.local_peer_id == 0 and not session.is_connecting and front.at_home() and not is_instance_valid(settings_panel)


## 플레이 기록을 보내도 되는지 한 번 묻고 답을 기다린다. 그사이 다른 것을 눌렀으면 다음에 켤 때 묻는다.
func _ask_about_stats() -> void:
	if not stats.sender.configured or stats.sender.answered or not _is_idle():
		return
	var question := StatsQuestion.new()
	question.name = "StatsQuestion"
	front.set_covered(true)
	add_child(question)
	stats.sender.set_allowed(await question.answered)
	question.queue_free()
	front.set_covered(false)


func _end_tutorial(next: String) -> void:
	session.leave_room()
	if next == "solo": front.open_solo()


func _remove_game() -> void:
	if _game != null:
		stats.unwatch()
		# 끝냈든 건너뛰었든 방을 나오면 다음부터 저절로 뜨지 않는다.
		if _game.tutorial != null: PlayerWallet.finish_tutorial()
		if _game.lounge != null and session.local_peer_id != 0:
			_lounge_memory = {"objects": _game.lounge.objects.duplicate(true), "music": _game.lounge.music.duplicate(true), "intoxication": _game.lounge.intoxication.duplicate(true)}
		else: _lounge_memory.clear()
		remove_child(_game)
		_game.queue_free()
		_game = null
	if _hud != null:
		remove_child(_hud)
		_hud.queue_free()
		_hud = null
	_loaded_match_id = 0
	if session.local_peer_id == 0: _lounge_memory.clear()


func _configure_backend(args: PackedStringArray) -> bool:
	_backend = BackendConnection.new()
	_backend.name = "Backend"
	add_child(_backend)
	var url_index := args.find("--backend-url") + 1
	var url: String = args[url_index] if url_index < args.size() else ""
	var data_dir: String = ""
	if args.has("--outbox-dir"):
		var index := args.find("--outbox-dir") + 1
		data_dir = args[index] if index < args.size() else ""
	var error := _backend.configure(url, _dedicated, data_dir)
	if error != OK:
		printerr("Backend configuration failed: ", error_string(error))
		return false
	session.backend = _backend
	if _dedicated:
		_backend.result_saved.connect(func() -> void: session.receive_game_event.rpc("profile_saved", {}))
	else:
		lobby.enable_accounts()
		lobby.login_requested.connect(_login)
		lobby.profile_requested.connect(_backend.refresh_profile)
		_backend.changed.connect(_refresh_account_view)
		session.game_event.connect(func(kind: String, _data: Dictionary) -> void:
			if kind == "profile_saved":
				_backend.refresh_profile())
		_refresh_account_view()
	return true


func _login(display_name: String, password: String) -> void:
	if session.local_peer_id != 0 or session.is_connecting:
		return
	await _backend.login(display_name, password)


func _refresh_account_view() -> void:
	lobby.render_account(_backend.status, _backend.profile, _backend.busy)


func _join_room(display_name: String, address: String, port: int) -> void:
	if _backend != null:
		if _backend.token.is_empty() or _backend.busy:
			session.message = "먼저 개발 계정으로 로그인하세요."
			session.changed.emit()
			return
		display_name = str(_backend.profile.name)
	session.join_room(display_name, address, port)


func open_settings(mode: String = "personal") -> void:
	if is_instance_valid(settings_panel): return
	settings_panel = SettingsPanel.new()
	settings_panel.session = session
	settings_panel.developer = developer_mode
	settings_panel.game = _game
	settings_panel.stats = stats.sender
	settings_panel.developer_changed.connect(set_developer_mode)
	settings_panel.mode = mode
	settings_panel.closed.connect(func() -> void:
		settings_panel = null
		# [2026-12-11 섞은 안] 첫 화면 위에 연 설정 창 뒤에는 펍만 보인다 → 닫으면 메뉴를 다시 보인다.
		if front != null: front.set_covered(false)
		if _game != null: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	settings_panel.leave_requested.connect(session.leave_room)
	if front != null and front.visible: front.set_covered(true)
	add_child(settings_panel)

## 개발자 모드를 켜고 끈다(2026-11-22: 예전에는 --developer 로 실행해야만 켤 수 있었다).
## 개발 빌드에서만 켜진다 — 내보낸 게임에서는 설정에 항목이 보이지 않고 여기서도 꺼진다.
## 로컬 화면만 열어 준다. 방장 권한이 필요한 것(방 규칙·치트)은 방장 쪽에서 다시 확인한다.
func set_developer_mode(on: bool) -> void:
	developer_mode = on and OS.is_debug_build()
	session.developer_authorized = developer_mode
	if _game != null:
		if not developer_mode:
			_game.stop_card_test()
		_game.developer_enabled = developer_mode
		_game.controller.developer_enabled = developer_mode


## 경기 모델을 뒤에서 읽기 시작한다(app/asset_warmup.gd).
func _start_warmup() -> void:
	_warmup_started = true
	AssetWarmup.start()
	set_process(true)


## 로딩창은 화면이 있는 플레이어 실행에서만 띄운다(전용 서버 · 화면 없는 시험은 예전처럼 바로 만든다).
func _shows_loading() -> bool:
	return not _dedicated and DisplayServer.get_name() != "headless"


func _show_loading(mode: String) -> LoadingScreen:
	var screen: LoadingScreen = LoadingScreen.new()
	screen.name = "LoadingScreen"
	screen.mode = mode
	add_child(screen)
	return screen


## 켤 때 로딩창: 게임 스크립트 읽기 → 1발 "펍 여는 중"(app/boot.gd) → 펍 파일 읽기 → 2발 "펍 짓는 중" → 펍 짓기 · 첫 그리기(멈춤)
## → 3발(그동안 경기 파일을 마저 읽는다) → 걷기. 펍은 2발이 꽂힌 모습이 그려진 다음에 짓는다(lobby_backdrop.gd build_allowed).
## 개발자 --quick-test 처럼 경기가 먼저 열리면 펍(타이틀 배경)은 안 기다린다. 늦어도 BOOT_LOADING_LIMIT 에 걷는다.
func _boot_loading(backdrop: Node) -> void:
	var screen := boot_screen
	if screen == null:
		screen = _show_loading("boot")
	else:
		screen.reparent(self)
	_loading = screen
	var deadline: int = Time.get_ticks_msec() + roundi(BOOT_LOADING_LIMIT * 1000.0)
	screen.reach(1)
	if backdrop != null and not backdrop.call("is_built"):
		backdrop.set("build_allowed", false)
		await _wait_until(func() -> bool: return backdrop.call("is_loaded") or _game != null, deadline)
		await _landed_on_screen(screen, 2)
		backdrop.set("build_allowed", true)
		await _wait_until(func() -> bool: return backdrop.call("is_built") or _game != null, deadline)
		# 지은 프레임과 다음 첫 그리기가 멈춤이다 — 지나간 뒤 3발을 던진다(간격은 로딩창이 보이는 시간으로 센다).
		await get_tree().process_frame
		await get_tree().process_frame
	# 마지막 발이 날아가 꽂히는 1.3초 동안 경기 파일 읽기가 뒤에서 끝난다 — 다 읽은 뒤에 던지면 그만큼 더 기다린다.
	screen.reach(3)
	await _wait_until(func() -> bool: return (_warmup_started and AssetWarmup.files_left() == 0) or _game != null, deadline)
	if _loading == screen:
		_lift_loading()
		if is_instance_valid(screen): await screen.tree_exited
		await _ask_about_stats()
		_offer_first_tutorial()


## condition 이 참이 되거나 deadline(ms) 이 지날 때까지 프레임을 넘긴다.
func _wait_until(condition: Callable, deadline: int) -> void:
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame


## 로딩창의 darts 번째 발이 꽂힌 모습이 화면에 그려질 때까지 기다린다 — 이 뒤에 화면을 멈추게 할 일을 한다.
## 그사이 로딩창이 바뀌었으면(방을 나감 등) false.
func _landed_on_screen(screen: LoadingScreen, darts: int) -> bool:
	screen.reach(darts)
	while _loading == screen and not screen.landed(darts):
		await get_tree().process_frame
	if _loading != screen:
		return false
	await RenderingServer.frame_post_draw
	return _loading == screen


## 경기 장면을 지금 만들어도 되는가. 아니면 방 입장 로딩창을 덮기 시작하고 false.
## 켤 때 로딩창이 아직 덮고 있으면(개발자 --quick-test) 그 밑에서 바로 만든다.
func _covered_for_game() -> bool:
	if not _shows_loading():
		return true
	if _loading == null:
		_cover_room(_show_loading("room"))
		return false
	return _loading.mode == "boot" or _loading_covered


## 방 입장: 1발 "펍 짓는 중"이 꽂힌 모습이 그려진 뒤 경기 장면을 만든다(멈춤) → 2발 "자리 잡는 중" → 3발 · 걷기.
## 2 · 3발 사이 간격 동안 경기 화면의 첫 그리기 · 셰이더 준비 끊김도 로딩창 밑에서 지나간다.
func _cover_room(screen: LoadingScreen) -> void:
	_loading = screen
	if not await _landed_on_screen(screen, 1):
		return
	_loading_covered = true
	_refresh_screen()
	if _loading != screen or _game == null:
		return
	screen.reach(2)
	if await _landed_on_screen(screen, 2):
		_lift_loading()


## 마지막 발(불스아이)을 꽂고 "준비 완료"를 잠깐 보인 뒤 걷는다(loading_screen.gd finish).
func _lift_loading() -> void:
	var screen := _loading
	_loading = null
	_loading_covered = false
	screen.finish()


## 경기 장면을 만들기 전에 방을 나갔다(접속 실패 등) — 방 입장 로딩창을 바로 치운다.
func _drop_room_loading() -> void:
	if _loading != null and _loading.mode == "room":
		_loading.queue_free()
		_loading = null
		_loading_covered = false


## 뒤에서 읽던 모델이 다 오면 붙잡아 두고, 남은 게 없으면 이 프레임 처리를 끈다.
func _process(_delta: float) -> void:
	set_process(AssetWarmup.poll(self))


func _exit_tree() -> void:
	AssetWarmup.finish()


func _input(event: InputEvent) -> void:
	# 로딩창 밑에서 설정 창이 열리지 않게 한다(걷히는 중에도).
	if is_instance_valid(settings_panel) or has_node("LoadingScreen"): return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _game != null and _game.tutorial != null:
			_game.tutorial.toggle_pause()
			get_viewport().set_input_as_handled()
			return
		# 화면 위 팝업(구역 고르기)이 떠 있으면 설정 대신 그것부터 닫는다.
		if _game != null and _game.close_popups():
			get_viewport().set_input_as_handled()
			return
		# 첫 화면의 방 만들기·같이 하기 화면에서는 Esc 가 "뒤로"다(설정 창은 메뉴로 연다).
		if front != null and front.visible and front.close_page():
			get_viewport().set_input_as_handled()
			return
		if _account_open:
			_account_open = false
			_refresh_screen()
		elif _game != null and _game.controller.card_test_active:
			open_settings("developer")
		else:
			open_settings()
		get_viewport().set_input_as_handled()
