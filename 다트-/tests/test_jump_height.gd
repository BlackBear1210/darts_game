extends SceneTree
## 점프 높이 = Space 를 누른 시간(2026-11-30 사용자 "살짝 누르면 낮은 점프, 길게 누르면 최대 점프").
## 누르는 순간 바로 뛰고, 올라가는 도중 떼면 내려올 때 중력으로 바뀐다(PlayerView._jump_cut).
## 꾹 누르면 예전 최대 높이 그대로(점프로 다트 막기 — test_body_block), 봇은 늘 최대 높이.
var main: Node
var game: GameView
var mine: PlayerView


func _initialize() -> void:
	_run.call_deferred()


## held_frames 동안 Space 를 누르고 있다가 뗀 점프가 선 자리에서 가장 높이 뜬 높이(m). held_frames < 0 = "jump_held" 를 안 보냄(봇).
## press_again: 뗀 뒤 이 프레임부터 다시 누른다(-1 = 안 누름).
func peak(held_frames: int, press_again: int = -1) -> float:
	# 탁 트인 바닥(테이블·소품이 없는 다트 홀 가운데, 투척선 앞).
	mine.position = Vector3(0, 0, TableView.THROW_LINE_Z - 1.0)
	mine.velocity = Vector3.ZERO
	for i in range(20):
		mine.simulate(1.0 / 60.0, {})
		await physics_frame
	assert(mine.is_on_floor(), "뛰기 전에 바닥에 서 있다")
	var ground: float = mine.position.y
	var top: float = 0.0
	for frame in range(120):
		var controls := {"jump": frame == 0}
		if held_frames >= 0:
			controls["jump_held"] = frame < held_frames or (press_again >= 0 and frame >= press_again)
		mine.simulate(1.0 / 60.0, controls)
		await physics_frame
		top = maxf(top, mine.position.y - ground)
		if frame > 5 and mine.is_on_floor():
			break
	assert(mine.is_on_floor(), "다시 내려와 바닥에 선다")
	return top


func _run() -> void:
	main = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	var options := RoomSettings.new()
	options.social_lobby = true
	options.solo = true
	options.capacity = 2
	options.bot_count = 1
	main.session.host_room("테스터", 17691, options)
	await create_timer(0.8).timeout
	game = main._game
	game.set_physics_process(false)
	mine = game.actors[1] as PlayerView
	mine.seated = false

	var full: float = await peak(999)
	var tap: float = await peak(0)
	var middle: float = await peak(12)
	var bot: float = await peak(-1)
	var again: float = await peak(0, 6)
	print("JUMP full %.2f tap %.2f middle(0.2s) %.2f bot %.2f re-press %.2f" % [full, tap, middle, bot, again])
	# 꾹 누르면 예전 최대 높이(1.31m, test_body_block 의 막기 기준) 그대로.
	assert(absf(full - 1.31) < 0.05, "꾹 누른 점프는 최대 높이 %.2f" % full)
	# 탁 치면 낮게 — 그래도 눈에 띄게 뜬다.
	assert(tap > 0.5 and tap < 0.8, "탁 친 점프는 낮다 %.2f" % tap)
	assert(middle > tap + 0.15 and middle < full - 0.15, "누른 만큼 높이가 사이에 온다 %.2f" % middle)
	assert(absf(bot - full) < 0.01, "jump_held 를 안 보내는 봇은 늘 최대 높이")
	assert(absf(again - tap) < 0.05, "한 번 떼면 다시 눌러도 더 오르지 않는다 %.2f" % again)

	# 손님이 보내는 조작: jump_held 가 bool 이 아니면 버리고, 없으면(예전 손님) 누르고 있는 것으로 받는다.
	var base := {"move": Vector2.ZERO, "yaw": 0.0, "pitch": 0.0, "jump": false, "crouch": false}
	var wrong := base.duplicate()
	wrong["jump_held"] = 1
	game._receive_controls(1, game.controller.state.match_id, 100, wrong)
	assert(int(game._controls.get(1, {}).get("sequence", -1)) != 100, "jump_held 가 bool 이 아니면 버린다")
	game._receive_controls(1, game.controller.state.match_id, 101, base)
	assert(bool(game._controls[1].jump_held), "jump_held 가 없으면 누르고 있는 것")
	var released := base.duplicate()
	released["jump_held"] = false
	game._receive_controls(1, game.controller.state.match_id, 102, released)
	assert(not bool(game._controls[1].jump_held), "뗀 상태가 그대로 들어간다")
	print("PASS: jump height follows how long Space is held (tap low, hold full, bots full, no re-boost) and the host validates jump_held")
	quit()
