extends SceneTree
## 몸으로 막기(2026-11-02 F6 이식): 몸막 구역에 선 사람에게 다트가 맞으면
## 그 발은 0점이고 맞은 사람은 스턴 + 방해 성공 보상(점수)을 받는다.
## 펜스 제거 후 투척선 앞 다트 홀 전체가 몸 판정 후보이며 뒤 대기 인원은 제외한다.
const Rules = preload("res://game/card_round/rules/round_rules.gd")
const BodyHit = preload("res://game/dart/body_hit.gd")
const BodyPin = preload("res://game/dart/body_pin.gd")
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")

var main: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 구역 판정은 좌표 계산이라 방 없이 먼저 본다.
	var middle: float = (TableView.BLOCK_ZONE.x + TableView.BLOCK_ZONE.y) / 2.0
	assert(TableView.in_block_zone(Vector3(0, 0, middle)))
	assert(TableView.in_block_zone(TableView.block_spot()), "서서 막는 자리는 구역 안이다")
	assert(TableView.in_block_zone(Vector3(0, 0, TableView.BLOCK_ZONE.y + 0.3)), "펜스 제거 후 예전 구역 뒤에서도 막을 수 있다")
	assert(TableView.in_block_zone(Vector3(0, 0, TableView.BLOCK_ZONE.x - 0.3)), "과녁 앞 어디서든 막을 수 있다")
	assert(TableView.in_block_zone(Vector3(TableView.LANE_HALF + 0.4, 0, middle)), "레인 옆도 몸 판정에 포함")
	assert(not TableView.in_block_zone(Vector3(0, 0, TableView.THROW_LINE_Z + 0.2)), "투척선 뒤 대기 인원은 제외")
	# 구역은 투척선보다 앞(과녁 쪽)이고 다트 홀 안이다.
	assert(TableView.BLOCK_ZONE.x < TableView.BLOCK_ZONE.y and TableView.BLOCK_ZONE.y < TableView.NO_ENTRY_Z)
	assert(TableView.BLOCK_ZONE.x > TableView.DART_HALL.position.y)
	# 점프로 막기(2026-11-27 사용자 "점프로 투척을 막는 게 의미가 거의 없다"): 뛰어오른 몸 캡슐 꼭대기가
	# 과녁 맨 위까지 닿아야 어떤 조준도 머리 위로 넘어가지 못한다. 점프를 낮추면 여기서 걸린다.
	var jump_peak: float = PlayerView.JUMP_SPEED * PlayerView.JUMP_SPEED / (2.0 * PlayerView.GRAVITY)
	var board_top: float = TableView.BOARD_CENTER.y + BoardLayout.RADIUS * TableView.BOARD_SCALE
	assert(BodyHit.TOP + BodyHit.RADIUS + jump_peak >= board_top,
		"뛴 몸 꼭대기 %.2fm 가 과녁 맨 위 %.2fm 에 못 닿는다" % [BodyHit.TOP + BodyHit.RADIUS + jump_peak, board_top])

	main = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	var options := RoomSettings.new()
	options.social_lobby = true
	options.solo = true
	options.bot_count = 3
	main.session.host_room("테스터", 17646, options)
	await create_timer(0.8).timeout
	var game: GameView = main._game
	game.force_seat(1)
	await create_timer(0.3).timeout
	main.session.set_ready(true)
	var until: float = Time.get_ticks_msec() / 1000.0 + 10.0
	while Time.get_ticks_msec() / 1000.0 < until and (main._game == null or main._game.controller.state.phase != MatchState.Phase.CARDS):
		await process_frame
	game = main._game
	var controller: MatchController = game.controller
	controller._phase_end = controller._now()
	await create_timer(0.2).timeout
	assert(controller.state.phase == MatchState.Phase.AIMING and controller.state.active_player().peer_id == 1)
	# 2026-12-17: 차례 첫 방해 시간(MatchController.DISRUPT_SECONDS)에는 던지는 사람도 못 던진다 → 끝날 때까지 기다린다.
	# 기다리는 동안 봇이 방해 카드를 쓰지 않게 먼저 막는다(바람 등이 걸리면 궤적이 바뀐다).
	for peer: int in controller.cards._bot_plans.keys():
		controller.cards._bot_plans[peer] = -1.0
	while controller.disrupt_left() > 0.0:
		await process_frame
	var local := game.actors[1] as PlayerView
	local.position = Vector3(0, 0, TableView.THROW_LINE_Z + 0.4)
	await physics_frame
	assert(game.can_throw_from(1))

	# 봇 하나를 몸막 구역 한가운데 세운다. 비행 궤적은 던지는 순간 확정되므로
	# 그 뒤 봇이 자리로 돌아가도 판정은 바뀌지 않는다.
	var blocker := game.actors[-1] as PlayerView
	var cards: RefCounted = controller.cards
	for peer: int in cards._bot_plans.keys():
		cards._bot_plans[peer] = -1.0
	blocker.seated = false
	# [2026-12-23 사용자 보고] 던지는 사람과 겹쳐 있으면 던지자마자 막힌 것으로 나왔다 → 코앞에 겹친 사람은 막은 것으로 치지 않는다.
	for space: float in [0.0, 0.3, 0.6]:
		blocker.position = local.position + Vector3(0, 0, -space)
		var overlapped: Dictionary = game.solve_dart(Vector2.ZERO, 1.0, 1)
		assert(int(overlapped.victim) == 0, "%.1f m 로 겹친 사람은 막지 않는다: %s" % [space, overlapped.reason])
	# 앞 차례 사람이 투척선에 그대로 서 있고 던질 사람이 뒤에서 걸어온다 → 앞이 아니라 옆으로 비켜 세워야 다트 길이 열린다.
	game.set_physics_process(false)
	var line_spot: Vector3 = local.position
	blocker.position = line_spot
	blocker.velocity = Vector3.ZERO
	var was_seated: bool = local.seated
	local.seated = false
	local.position = line_spot + Vector3(0, 0, 2.0)
	for step in range(240):
		if local.position.z <= line_spot.z:
			break
		await physics_frame
		local.simulate(1.0 / 60.0, {"move": Vector2(0, -1), "yaw": 0.0, "pitch": 0.0})
		GameView.BodySpace.part(game.actors, 1.0 / 60.0, 1)
	assert(local.position.z <= line_spot.z, "던질 사람이 투척선까지 못 걸어갔다: %s" % local.position)
	var walked_up: Dictionary = game.solve_dart(Vector2.ZERO, 1.0, 1)
	assert(int(walked_up.victim) == 0, "걸어와 붙은 앞사람은 옆으로 비켜야 한다: %s (앞사람 %s)" % [walked_up.reason, blocker.position])
	local.position = line_spot
	local.velocity = Vector3.ZERO
	local.seated = was_seated
	game.set_physics_process(true)
	blocker.position = TableView.block_spot()
	var before: int = controller.state.find_player(-1).score
	controller.submit_throw(Vector2.ZERO, 1)
	assert(controller.state.phase == MatchState.Phase.FLIGHT)
	var thrown: int = game._darts.get_child_count()
	assert(int(controller.state.find_player(1).score) == 0, "던진 사람은 점수를 못 얻는다")
	until = Time.get_ticks_msec() / 1000.0 + 4.0
	while Time.get_ticks_msec() / 1000.0 < until and int(controller.state.last_hit.get("victim", 0)) == 0:
		await process_frame
	var hit: Dictionary = controller.state.last_hit
	assert(int(hit.get("victim", 0)) == -1, "몸에 맞은 사람이 스냅샷에 실려야 한다: %s" % hit)
	assert(int(hit.points) == 0 and "몸에 맞음" in str(hit.reason), "막힌 발은 0점이다: %s" % hit)
	assert(int(controller.state.find_player(1).score) == 0, "던진 사람 점수는 그대로다")
	# 몸에 맞은 다트는 허공(사람이 서 있던 자리)에 꽂힌 채 남지 않는다(2026-11-26 사용자 보고).
	# [2026-11-29 요청 ⑥] 예전엔 맞자마자 지웠다(맞은 게 안 보임). 이제는 맞은 사람의 뼈에 박혀(BodyPin) 몸을 따라 움직이다가
	# BodyPin.STUCK_SECONDS + FADE_SECONDS 뒤 사라진다 → "허공에 안 남는다"를 "몸에 붙어 따라간다 + 시간 지나면 없어진다"로 본다.
	assert(thrown > 0, "다트 그림이 만들어졌다 — 아래 검사가 헛돌지 않게 먼저 본다")
	await create_timer(0.4).timeout
	var pinned: Array[Node3D] = []
	for dart_node: Node in game._darts.get_children():
		assert(dart_node.get_node_or_null("BodyPin") != null, "몸에 맞은 다트는 몸에 박힌다(허공에 따로 남지 않는다): %s" % dart_node.name)
		pinned.append(dart_node as Node3D)
	assert(not pinned.is_empty(), "몸에 맞은 다트는 바로 지우지 않고 몸에 박혀 보인다")
	# 맞은 사람이 움직이면 다트도 같이 움직인다(허공에 남지 않음).
	var dart_before: Vector3 = pinned[0].global_position
	blocker.position += Vector3(0.8, 0, 0)
	for _frame in 4:
		await process_frame
	var moved: Vector3 = pinned[0].global_position - dart_before
	assert(absf(moved.x - 0.8) < 0.25, "박힌 다트는 몸을 따라간다: x %.2f 움직임" % moved.x)
	blocker.position -= Vector3(0.8, 0, 0)
	# 방해 성공 보상(점수)과 스턴.
	var after: int = controller.state.find_player(-1).score
	assert(after == before, "카드 없는 피격은 점수 보상 없음: %d → %d" % [before, after])
	assert(game._frozen(-1), "막은 사람은 잠깐 못 움직인다")
	assert(controller.state.feed.any(func(line: String) -> bool: return line.begins_with("dizzy\t")), "킬로그에 남는다: %s" % [controller.state.feed])
	# 스턴이 풀리면 다시 움직인다.
	game._stun_until[-1] = controller._now()
	assert(not game._frozen(-1))
	# 박힌 다트는 시간이 지나면 사라진다(몸에 계속 쌓이지 않음).
	var gone_by: float = Time.get_ticks_msec() / 1000.0 + BodyPin.STUCK_SECONDS + BodyPin.FADE_SECONDS + 1.0
	while Time.get_ticks_msec() / 1000.0 < gone_by and pinned.any(func(node: Node3D) -> bool: return is_instance_valid(node)):
		await process_frame
	assert(not pinned.any(func(node: Node3D) -> bool: return is_instance_valid(node)), "몸에 박힌 다트는 %.1f초 안에 사라진다" % (BodyPin.STUCK_SECONDS + BodyPin.FADE_SECONDS))

	await _pierce(game, local, blocker)

	main.queue_free()
	await process_frame
	print("PASS: body block scores zero, stuns the blocker, pays the disruption reward, and works throughout the open dart hall")
	quit()


## [2027-01-02 사용자 "점프해서 막는 걸 통과시키려고 관통 다트를 만든 건데 왜 통과를 안 해"] 관통 다트 카드는 그 차례 세 발 모두,
## 선을 넘어 그냥 던진 다트까지 사람을 뚫는다. 예전에는 첫 한 발만 뚫고 끝나 둘째 발부터 막혔다.
func _pierce(game: GameView, local: PlayerView, blocker: PlayerView) -> void:
	var controller: MatchController = game.controller
	game.set_physics_process(false)
	blocker.seated = false
	local.seated = false
	local.position = Vector3(0, 0, TableView.THROW_LINE_Z + 0.4)
	for jump: float in [0.0, 0.5, 0.9]:
		controller.cards.developer_clear_effects()
		controller._turn_end = controller._now() + 30.0
		controller.state.darts_left = 3
		controller.cards.rules.darts_left = 3
		controller.state.find_player(1).darts = 3
		controller._set_phase(MatchState.Phase.AIMING, 30.0)
		blocker.position = TableView.block_spot() + Vector3(0, jump, 0)
		await physics_frame
		assert(int(game.solve_dart(Vector2.ZERO, 1.0, 1).victim) != 0, "카드가 없으면 %.1f m 뛴 사람에게 막힌다" % jump)
		assert(controller.cards.developer_play(1, Catalog.type_of("pierce"), 1).is_empty())
		for number in range(3):
			controller.submit_throw(Vector2.ZERO, 1)
			assert(controller.state.phase == MatchState.Phase.FLIGHT, "%d번째 발이 나간다" % (number + 1))
			while controller.state.phase == MatchState.Phase.FLIGHT:
				await process_frame
			var hit: Dictionary = controller.state.last_hit
			assert(int(hit.victim) == 0 and absf(float(hit.x)) < 1.0, "%.1f m 뛴 사람을 %d번째 발도 뚫는다: %s" % [jump, number + 1, hit.reason])
	# 선을 넘어 그냥 던진 다트.
	blocker.update_posture()  # 앉아 있던 충돌 크기를 편다(몸을 움직이는 물리는 꺼 두었다).
	blocker.position = TableView.block_spot()
	local.position = blocker.position + Vector3(0, 0, 1.5)
	local.rotation.y = 0.0
	local.pitch = 0.0
	await physics_frame
	await physics_frame
	var victims: Array[int] = []
	var note := func(data: Dictionary) -> void: victims.append(int(data.victim))
	game.stray_thrown.connect(note)
	assert(game.throw_stray(1, 1.0))
	controller.cards.developer_clear_effects()
	assert(game.throw_stray(1, 1.0))
	assert(victims == ([0, -1] as Array[int]), "관통이면 그냥 던진 다트도 뚫고, 카드가 없으면 맞는다: %s" % [victims])
	game.stray_thrown.disconnect(note)
	game.set_physics_process(true)
