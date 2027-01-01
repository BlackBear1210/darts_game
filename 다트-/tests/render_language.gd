extends SceneTree
## 글자가 나오는 화면을 모두 찍는다(2027-01-02): 영어로 바꿨을 때 넘치거나 잘리는 글자, 번역이 빠진 글자를 찾는 용도.
## 실행(화면 필요): Godot --path . --script res://tests/render_language.gd -- --language en --list-untranslated --part menus
##   --part menus | room | tutorial | match | finale (하나에 1분 안쪽). --language ko 로 찍으면 한국어 화면과 견줄 수 있다.
## 결과: .godot/language_render/<언어>/*.png (Git 제외). 번역이 빠진 글은 출력에 "UNTRANSLATED: …" 로 나온다.
const Language = preload("res://lang/language.gd")
const Tutorial = preload("res://game/tutorial/tutorial.gd")
const StatsQuestion = preload("res://ui/stats_question.gd")
const CardCatalog = preload("res://game/card_round/rules/card_catalog.gd")
const Rules = preload("res://game/lounge/arcade/arcade_rules.gd")
const PORTS: Dictionary = {"menus": 17971, "room": 17972, "tutorial": 17973, "match": 17974, "finale": 17975}

var main: Node
var game: GameView
var output: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var part: String = args[args.find("--part") + 1]
	main = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	output = ProjectSettings.globalize_path("res://.godot/language_render/%s" % Language.current)
	DirAccess.make_dir_recursive_absolute(output)
	main.front.port = PORTS[part]
	match part:
		"menus": await _menus()
		"room": await _room()
		"tutorial": await _tutorial()
		"match": await _match()
		"finale": await _finale()
	main.queue_free()
	await process_frame
	print("PASS: language screenshots (%s) in %s" % [part, output])
	quit()


func capture(label: String, wait: float = 0.35) -> void:
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label + ".png"))


func _until(done: Callable, seconds: float = 20.0) -> bool:
	var end: int = Time.get_ticks_msec() + int(seconds * 1000)
	while not done.call() and Time.get_ticks_msec() < end:
		await process_frame
	return done.call()


func _menus() -> void:
	var front: Control = main.front
	if not front._backdrop.is_built():
		await front._backdrop.built
	await capture("menu_home", 2.0)
	front._create(true)
	await capture("menu_solo")
	front.settings.win_mode = 2
	front.settings.private_room = true
	front._create(false, false)
	await capture("menu_create_private")
	front.settings.win_mode = 1
	front.settings.private_room = false
	front._create(false, false)
	await capture("menu_create_public")
	front._join()
	await capture("menu_join")
	front.show_credits()
	await capture("menu_credits")
	front._show_licenses()
	await capture("menu_licenses")
	front.show_home()
	for tab: String in ["sound", "screen", "controls", "voice"]:
		main.open_settings(tab)
		await capture("settings_" + tab)
		main.settings_panel._close()
		await process_frame
	var question := StatsQuestion.new()
	front.set_covered(true)
	main.add_child(question)
	await capture("menu_stats_question")
	question.queue_free()


func _host(bots: int = 3) -> void:
	var options := RoomSettings.new()
	options.social_lobby = true
	options.solo = true
	options.bot_count = bots
	options.theme_id = 0
	main.session.host_room(tr("플레이어"), main.front.port, options)
	await _enter()


## 방이 열리고 로딩창이 걷힐 때까지 기다린다.
func _enter() -> void:
	await _until(func() -> bool: return main._game != null)
	game = main._game
	await _until(func() -> bool: return main._loading == null)
	await create_timer(0.8).timeout


func _look(from: Vector3, at: Vector3) -> void:
	game.set_process(false)
	game.set_physics_process(false)
	game.camera.cull_mask = 0xfffff
	game.camera.look_at_from_position(from, at, Vector3.UP)


func _room() -> void:
	await _host()
	await capture("room_standing")
	game.player_list._open()
	await capture("room_player_list")
	game.player_list.close()
	main.open_settings("rules")
	await capture("settings_rules")
	main.settings_panel._close()
	game.light_panel.toggle()
	await capture("room_light_panel")
	game.light_panel.close()
	game.open_wardrobe()
	await capture("room_wardrobe", 3.0)
	game.wardrobe.queue_free()
	await create_timer(0.5).timeout
	for text: Array in [["broken", 1, "병 와장창!", -1], ["hoop", 1, "골! +3  (합계 9)", 0], ["capsule", -3, "캡슐 → 왕머리!", 1]]:
		game.lounge.feed(text[0], game.actors[text[1]], text[2], game.actors.get(text[3]))
	game.force_seat(1)
	await capture("room_seated_feed", 0.8)
	game.lounge_hud.hide()
	_look(Vector3(0, 2.2, 3.0), Vector3(0, 2.0, TableView.BOARD_CENTER.z))
	await capture("wall_board")
	var wall: float = TableView.BOARD_CENTER.z
	_look(Vector3(-1.9, 2.0, wall + 2.3), Vector3(-1.9, 1.95, wall))
	await capture("wall_score")
	_look(Vector3(1.9, 2.0, wall + 2.3), Vector3(1.9, 1.95, wall))
	await capture("wall_chalk")
	_look(Vector3(-2.5, 1.65, 3.3), Vector3(-4.35, 1.2, 2))
	await capture("wall_monitor")
	_look(Vector3(-2.2, 1.9, 1.2), Vector3(-6.5, 1.3, 4.6))
	await capture("wall_left")
	_look(Vector3(0, 2.0, 0), Vector3(0, 1.8, 9.0))
	await capture("wall_back")
	_look(Vector3(2.0, 2.0, 2.0), Vector3(9.0, 1.5, 2.5))
	await capture("wall_right")
	_look(Rules.CLAW_AT + Vector3(-0.9, 1.6, -2.2), Rules.CLAW_AT + Vector3(0, 1.2, 0))
	await capture("wall_claw")


func _tutorial() -> void:
	main.start_tutorial()
	await _enter()
	var guide: Tutorial = game.tutorial
	for index: int in Tutorial.Step.size():
		if index == Tutorial.Step.STAND:
			game.force_seat(1)
			main.session.set_ready(true)
			await _until(func() -> bool: return game.controller.state.phase == MatchState.Phase.AIMING)
			(game.actors[1] as PlayerView).seated = false
		guide._go(index)
		await capture("tutorial_%02d_%s" % [index, str(Tutorial.Step.keys()[index]).to_lower()], 0.6)
	guide._go(Tutorial.Step.THROW)
	guide._retry("힘이 모자랐어요. 아래 막대가 다 찰 때까지 누르고 있어요.")
	guide.toggle_pause()
	await capture("tutorial_pause")


func _match() -> void:
	await _host()
	game.force_seat(1)
	main.session.set_ready(true)
	await _until(func() -> bool: return main._game != null and main._game.controller.state.phase == MatchState.Phase.CARDS)
	game = main._game
	await create_timer(5.0).timeout
	var controller: MatchController = game.controller
	controller._phase_end = controller._now()
	await _until(func() -> bool: return controller.state.phase == MatchState.Phase.AIMING)
	controller._phase_end = controller._now() + 999.0
	controller.developer_enabled = true
	var me: MatchPlayer = controller.state.find_player(controller.local_peer_id)
	controller.cards._bot_plans.clear()
	# 일어나서 투척선 뒤에 선다(앉아 있으면 조준 화면이 나오지 않는다).
	var body: PlayerView = game.actors[me.peer_id]
	body.seated = false
	body.position = Vector3(0, 0, TableView.THROW_LINE_Z + 0.6)
	await capture("match_aiming", 1.0)
	# 카드마다 들어 올린 모습: 손패 · 고르기 · 누구에게 쓸지 안내.
	for type_id: String in ["sector_bid", "parity", "mine", "flyers"]:
		controller.developer_hold_card(me.peer_id, CardCatalog.type_of(type_id))
		controller.request_card("select", 0)
		await capture("match_card_" + type_id, 1.2)
	controller.request_card("select", -1)
	# 나에게 걸린 카드(효과 칸 · 받은 카드 알림).
	var bot: int = controller.state.players[1].peer_id
	for type_id: String in ["double_or_nothing", "dizzy", "sector_block", "hot_potato", "flyers"]:
		print("%s: %s" % [type_id, controller.developer_card(bot, CardCatalog.type_of(type_id), me.peer_id)])
		await capture("match_on_me_" + type_id, 0.5)
	await capture("match_effects", 2.0)
	controller.developer_clear_effects()
	game.emotes.wheel.preview(1)
	await capture("match_emote_wheel")
	game.emotes.wheel.close()
	for player: MatchPlayer in controller.state.players:
		player.score = 40.0 + 13.0 * controller.state.players.find(player)
	controller._begin_punish(controller.state.players[2])
	await capture("match_punish", 2.0)
	controller._set_phase(MatchState.Phase.TABLE, 20.0)
	controller._publish()
	await capture("match_gather", 1.0)
	controller._set_phase(MatchState.Phase.FINISHED, 0.0)
	controller._publish()
	await capture("match_result", 1.5)


## 벌칙 · 축하 장면의 글자(뽑기 · 제목 · 누를 것 안내).
func _finale() -> void:
	await _host()
	game.force_seat(1)
	main.session.set_ready(true)
	await _until(func() -> bool: return main._game != null and main._game.controller.state.phase == MatchState.Phase.CARDS)
	game = main._game
	var controller: MatchController = game.controller
	for player: MatchPlayer in controller.state.players:
		player.score = 20.0 + 10.0 * player.seat
	controller.finale.only_act = "pie"
	controller.finale.only_cheer = "champagne"
	controller.finale.begin(true)
	await capture("finale_draw", 1.0)
	controller.finale._enter("act")
	await capture("finale_act", 1.2)
	await capture("finale_act_keys", 3.0)
	controller.finale.after_act()
	await capture("finale_cheer", 1.2)
