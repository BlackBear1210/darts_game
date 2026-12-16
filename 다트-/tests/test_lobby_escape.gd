extends SceneTree
## [2026-12-16 사용자 지적] "로비에서 Esc 누르면 다른 설정이 켜진다" ·
## "주크박스에 링크 넣기 버튼이 있는데 아예 없애 달라".
##   ① 첫 화면의 방 만들기·같이 하기 화면에서 Esc 는 "뒤로"다(설정 창이 열리지 않는다).
##      첫 화면에서는 예전처럼 Esc 가 설정 창을 연다.
##   ② 주크박스 버튼은 전원·볼륨 둘뿐이고, "link" 상호작용은 어디에도 남아 있지 않다.

var main: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	main = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	var until: float = Time.get_ticks_msec() / 1000.0 + 25.0
	while Time.get_ticks_msec() / 1000.0 < until and main.has_node("LoadingScreen"):
		await process_frame
	await create_timer(0.8).timeout
	var front: Control = main.front
	assert(front != null, "첫 화면이 떠야 한다")

	# ① 첫 화면에서는 닫을 화면이 없다 → Esc 는 설정 창 몫이다.
	assert(front._page == "home")
	assert(not front.close_page(), "첫 화면에서는 Esc 가 뒤로가 아니다")
	# 방 만들기 화면으로 들어가면 Esc 가 뒤로다.
	front._create(false)
	await create_timer(0.5).timeout
	assert(front._page != "home", "방 만들기 화면으로 들어갔다: %s" % front._page)
	assert(front.close_page(), "하위 화면에서는 Esc 가 뒤로다")
	assert(front._page == "home", "뒤로 간 뒤에는 첫 화면이다: %s" % front._page)
	assert(not is_instance_valid(main.settings_panel), "뒤로 갈 때 설정 창이 열리면 안 된다")

	# ② 주크박스: 링크 버튼과 상호작용을 모두 뺐다.
	var options := RoomSettings.new()
	options.social_lobby = true
	options.solo = true
	options.bot_count = 1
	options.theme_id = 0
	main.session.host_room("테스터", 17694, options)
	until = Time.get_ticks_msec() / 1000.0 + 20.0
	while Time.get_ticks_msec() / 1000.0 < until and main._game == null:
		await process_frame
	assert(main._game != null, "경기 화면이 열리지 않았다")
	await create_timer(0.8).timeout
	var lounge: Node3D = main._game.lounge
	for name_: String in ["link", "linkPlate", "linkLabel"]:
		assert(lounge.get_node_or_null(NodePath(name_)) == null, "링크 버튼 그림이 남아 있다: %s" % name_)
	assert(lounge.get_node_or_null("power") != null and lounge.get_node_or_null("volume") != null,
		"전원·볼륨 버튼은 그대로다")
	# 주크박스 앞에 서서 둘러봐도 "link" 는 잡히지 않는다.
	var actor: PlayerView = main._game.actors[1]
	actor.seated = false
	actor.position = TableView.JUKEBOX_AT + Vector3(0, 0, 1.1)
	var kinds: Dictionary = {}
	# 캐릭터 정면은 -Z 다 → 주크박스(내 앞 -Z)를 보려면 몸 각도 0 둘레를 훑는다.
	for step in range(40):
		actor.rotation.y = (step % 8 - 4) * 0.06
		actor.pitch = -0.5 + (step / 8) * 0.2
		await physics_frame
		var hit: Dictionary = lounge.focus(1)
		if not hit.is_empty(): kinds[str(hit.get("kind", ""))] = true
	assert(not kinds.has("link"), "링크 상호작용이 남아 있다: %s" % [kinds.keys()])
	assert(kinds.has("power") or kinds.has("volume"), "주크박스 버튼은 잡혀야 한다: %s" % [kinds.keys()])
	# 혹시 남은 호출이 있어도 아무 일도 하지 않는다.
	var before: Variant = lounge.music.video
	lounge.request("link", "https://www.youtube.com/watch?v=dQw4w9WgXcQ")
	await create_timer(0.3).timeout
	assert(lounge.music.video == before, "링크 요청은 아무것도 바꾸지 않는다")
	print("PASS: Esc goes back on lobby sub-pages, and the jukebox link button is gone")
	quit()
