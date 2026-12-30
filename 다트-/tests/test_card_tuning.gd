extends SceneTree
## 2026-11-28 카드 정리 피드백으로 바뀐 규칙·연출을 확인한다(창 없이, 경기 장면 없이).
##   반띵: 음수 점수도 반으로 나눈다 · 가로채기는 음수면 안 가져간다
##   대상(2026-12-20): 과녁 13장 = 과녁 · 대상 없음 5장(지뢰 포함) · 나에게 못 쓰는 7장 · 나머지 = 누구에게나
##   졸림: 한 번은 완전히 감고(1), 한 번은 틈을 남긴다(0.82) — 번갈아
##   딸꾹질: 정박 2~3번 뒤 엇박 한 번, 엇박은 빠른 박·느린 박이 번갈아
##   몸짓(2026-12-22): 카드가 꽂힌 뒤 한 번만 하고 소품만 남는다 · 여러 장이면 하나씩 · 기다리는 사람에게도 바로
##   정전: 과녁만 밝히는 구멍 없이 어둡고, 깜빡일 때만 잠깐 밝다 · 밝은 순간에는 검은 윤곽 대신 원래 모습(2026-12-20)
const Rules = preload("res://game/card_round/rules/round_rules.gd")
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const ScreenDebuff = preload("res://game/card_round/fx/screen_debuff.gd")
const CardScreenEffects = preload("res://game/match/card_screen_effects.gd")
const CardMotion = preload("res://art/characters/card_motion.gd")
const Actions = preload("res://game/match/match_card_actions.gd")

var _failed: bool = false


func _check(ok: bool, reason: String) -> void:
	if not ok:
		_failed = true
		push_error("FAIL: " + reason)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_half_and_steal()
	_reach_rules()
	_hiccup_rhythm()
	_blackout_flicker()
	_blackout_flash_look()
	await _drowsy_depth()
	await _aim_then_use()
	_nullify_rules()
	_same_card_limit()
	_motion_once()
	await _nullify_in_match()
	await _shuffle_hop()
	await _developer_hold_pull()
	await _floor_mine()
	print("FAIL: card tuning" if _failed else "PASS: card tuning — half splits negatives, card reach, drowsy alternates, hiccup off-beat, card motion plays once then props stay, blackout without a lit board, flashes show real materials (hand too), nullify wipes every card effect for everyone (board·mines·jump·round·all-dizzy, not penalties or spent time), max 2 same cards")
	quit(1 if _failed else 0)


## 자리 0 이 던지고 자리 1 이 카드를 쓴다. −20 을 걸어 5점 다트를 −15점으로 만든 뒤 나눈다.
func _half_and_steal() -> void:
	for id: String in ["half", "steal"]:
		var rules := Rules.new(["던지는 사람", "카드 쓴 사람"], [false, false])
		rules.order = [0, 1]
		rules.begin_turn(0)
		var minus := Rules.Effect.new()
		minus.kind = "math"
		minus.target = 0
		minus.source = 0
		minus.add = -20.0
		minus.timing = Catalog.Timing.NEXT_DART
		minus.state = Rules.EffectState.QUEUED
		rules.effects.append(minus)
		rules.seats[1].slots[0] = rules.new_card(Catalog.type_of(id))
		rules.lift(1, 0, 0.0)
		_check(not rules.use(1, 0, 0.0).is_empty(), "%s 를 쓸 수 있어야 한다" % id)
		var result: Dictionary = rules.resolve_dart(0, 5.0)
		var transfers: Array = result.transfers
		if id == "half":
			_check(is_equal_approx(float(result.points), -7.5), "반띵: −15점이면 던진 사람 −7.5 (지금 %s)" % result.points)
			_check(transfers.size() == 1 and is_equal_approx(float(transfers[0].points), -7.5), "반띵: 카드 쓴 사람도 −7.5 (지금 %s)" % [transfers])
			rules.give_points(1, float(transfers[0].points))
			_check(is_equal_approx(rules.seats[1].score, -7.5), "반띵 음수는 카드 쓴 사람 점수에서 깎인다")
		else:
			_check(is_equal_approx(float(result.points), -15.0) and transfers.is_empty(), "가로채기: 음수는 가져가지 않는다")


func _reach_rules() -> void:
	var counts: Dictionary = {}
	for type in range(Catalog.count()):
		if not Catalog.is_available(type): continue
		var reach: int = Catalog.reach(type)
		counts[reach] = int(counts.get(reach, 0)) + 1
		for old: String in ["Tab", "던지는 사람도 쓸 수"]:
			_check(not old in str(Catalog.card(type).text), "%s 설명에 예전 규칙이 남았다" % Catalog.card(type).name)
	_check(counts[Catalog.Reach.BOARD] == 13 and counts[Catalog.Reach.NONE] == 5 and counts[Catalog.Reach.OTHERS] == 7, "대상 종류별 장수: %s" % [counts])
	for id: String in ["wind", "power_up", "big_head", "retry", "timer_cut", "body_reward", "double_or_nothing"]:
		_check(Catalog.reach(Catalog.type_of(id)) == Catalog.Reach.ANYONE, "%s 는 나에게도 남에게도" % id)
	_check(Catalog.reach(Catalog.type_of("mine")) == Catalog.Reach.NONE, "지뢰는 바라보는 바닥에 심는다(대상 없음)")


func _hiccup_rhythm() -> void:
	var screen := CardScreenEffects.new()
	var gaps: Array[float] = []
	for index in range(16): gaps.append(screen.hiccup_gap())
	screen.free()
	var offbeats: Array[float] = []
	var steady_run: int = 0
	for gap in gaps:
		if is_equal_approx(gap, CardScreenEffects.HICCUP_BEAT):
			steady_run += 1
			continue
		_check(offbeats.is_empty() or steady_run >= CardScreenEffects.HICCUP_STEADY.x, "엇박 사이에는 정박이 %d번 이상: %s" % [CardScreenEffects.HICCUP_STEADY.x, gaps])
		offbeats.append(gap)
		steady_run = 0
	_check(offbeats.size() >= 3, "16박 안에 엇박이 여러 번 온다: %s" % [gaps])
	for index in range(1, offbeats.size()):
		_check((offbeats[index] < CardScreenEffects.HICCUP_BEAT) != (offbeats[index - 1] < CardScreenEffects.HICCUP_BEAT), "빠른 엇박·느린 엇박이 번갈아: %s" % [offbeats])


func _blackout_flicker() -> void:
	var screen := CardScreenEffects.new()
	for calm: bool in [false, true]:
		var dark: int = 0
		var lit: int = 0
		var flashes: Array[float] = []
		var was_lit := false
		var time: float = 100.0
		screen.blackout_level(time, false)
		for step in range(600):
			time += 1.0 / 60.0
			var value: float = screen.blackout_level(time, true, calm)
			_check(value < 1.0, "정전 중에는 불이 평소만큼 켜지지 않는다(과녁이 다 보이지 않는다)")
			if is_zero_approx(value): dark += 1
			elif is_equal_approx(value, CardScreenEffects.BLACKOUT_LIT): lit += 1
			if value > 0.0 and not was_lit: flashes.append(time)
			was_lit = value > 0.0
		_check(lit > 0, "10초 동안 한 번은 깜빡여 잠깐 밝아진다")
		_check(dark > lit * 3, "대부분은 깜깜하다(어둠 %d · 밝음 %d)" % [dark, lit])
		if calm:
			for i in range(flashes.size()):
				var within: int = flashes.filter(func(t: float) -> bool: return t >= flashes[i] and t < flashes[i] + 1.0).size()
				_check(within <= 3, "흔들림 줄이기: 1초에 번쩍이는 횟수 3번 이하(%d번)" % within)
	screen.free()
	# 불 세기를 낮췄다가 되돌리면 빛 · 발광 재질 · 방 환경이 처음 값으로 돌아온다.
	var root := Node3D.new()
	var lamp := OmniLight3D.new()
	lamp.light_energy = 0.6
	root.add_child(lamp)
	var bulb := MeshInstance3D.new()
	bulb.mesh = BoxMesh.new()
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	glow.emission_energy_multiplier = 1.6
	bulb.material_override = glow
	root.add_child(bulb)
	var env := Environment.new()
	env.ambient_light_energy = 0.36
	var rig = preload("res://game/table/pub_light_rig.gd").new()
	rig.begin(root, env)
	rig.set_level(0.0)
	_check(is_zero_approx(lamp.light_energy) and is_zero_approx(glow.emission_energy_multiplier), "정전: 빛과 전구가 같이 꺼진다")
	rig.end()
	_check(is_equal_approx(lamp.light_energy, 0.6) and is_equal_approx(glow.emission_energy_multiplier, 1.6) and is_equal_approx(env.ambient_light_energy, 0.36), "정전이 끝나면 불이 처음 세기로 돌아온다")
	root.free()


## [2026-12-20 사용자 "밝아질 때 머신이랑 손만 꺼매진다"] 깜빡여 불이 켜진 순간에는 물건이 원래 재질로 보이고, 꺼지면 다시 검은 윤곽이다.
## 과녁 숫자처럼 정전 내내 감추는 것은 그대로 감춘다. 1인칭 손의 등은 방 불과 같은 프레임에 켜지고 꺼진다.
func _blackout_flash_look() -> void:
	const Outline = preload("res://game/match/blackout_outline.gd")
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	world.add_child(camera)
	var paint := StandardMaterial3D.new()
	var body := MeshInstance3D.new()
	body.mesh = BoxMesh.new()
	body.material_override = paint
	world.add_child(body)
	var hair := Node3D.new()
	hair.name = "CharacterParts"
	body.add_child(hair)
	var number := MeshInstance3D.new()
	number.mesh = BoxMesh.new()
	world.add_child(number)
	var outline := Outline.new()
	outline.begin(camera)
	outline.cover(body, Outline.MACHINE)
	outline._cover_mesh(number, Outline.nothing())
	_check(body.material_override == Outline.mark(Outline.MACHINE) and not hair.visible, "정전: 깜깜할 때는 윤곽만")
	outline.flash(true)
	_check(body.material_override == paint and hair.visible, "깜빡여 밝아진 순간에는 원래 모습(까만 덩어리가 아니다)")
	_check(number.material_override == Outline.nothing(), "과녁 숫자는 밝아진 순간에도 보이지 않는다")
	# 밝은 순간에 새로 생긴 물건(던진 다트)도 검게 덮지 않고, 어두워지면 같이 윤곽이 된다.
	var late := MeshInstance3D.new()
	late.mesh = BoxMesh.new()
	world.add_child(late)
	outline.cover(late, Outline.DART)
	_check(late.material_override == null, "밝은 순간에 생긴 물건은 바로 검어지지 않는다")
	outline.flash(false)
	_check(body.material_override == Outline.mark(Outline.MACHINE) and late.material_override == Outline.mark(Outline.DART) and not hair.visible, "다시 꺼지면 모두 윤곽")
	outline.flash(true)
	outline.end()
	_check(body.material_override == paint and late.material_override == null and hair.visible and number.material_override == null, "정전이 끝나면 모두 처음 재질")
	# 1인칭 손의 등: 0.1초를 기다리지 않고 같은 프레임에 따라온다.
	var lamp := OmniLight3D.new()
	lamp.light_energy = 0.8
	world.add_child(lamp)
	var room := WorldEnvironment.new()
	room.environment = Environment.new()
	world.add_child(room)
	var hand_world := Node3D.new()
	world.add_child(hand_world)
	var hand_camera := Camera3D.new()
	hand_camera.environment = Environment.new()
	hand_world.add_child(hand_camera)
	var hand = preload("res://art/characters/hand_light.gd").new(hand_world, hand_camera)
	hand.collect([lamp] as Array[Light3D], room)
	hand.follow(camera, 1.0)
	hand.follow(camera, 0.001)
	lamp.light_energy = 0.0
	hand.snap(camera)
	_check(not hand._twins[0].visible, "정전: 손의 등도 바로 꺼진다")
	lamp.light_energy = 0.6
	hand.snap(camera)
	_check(hand._twins[0].visible and is_equal_approx(hand._twins[0].light_energy, 0.6), "깜빡여 켜지면 손의 등도 같은 프레임에 켜진다")
	world.free()


## 화면 덮개를 실제로 붙여 두 주기를 돌린다. 짝수 번째는 완전히 감고 홀수 번째는 틈을 남긴다.
func _drowsy_depth() -> void:
	var debuff := ScreenDebuff.new()
	root.add_child(debuff)
	await process_frame
	debuff.drowsy = true
	var deepest := [0.0, 0.0]
	var time: float = 0.0
	var step: float = 1.0 / 60.0
	while time < ScreenDebuff.DROWSY_CYCLE * 2.0:
		debuff._process(step)
		time += step
		var cycle: int = int(floor(debuff._time / ScreenDebuff.DROWSY_CYCLE)) % 2
		deepest[cycle] = maxf(deepest[cycle], debuff.eyelid)
	debuff.queue_free()
	_check(deepest[0] > 0.99, "첫 졸림은 완전히 감는다(%.2f)" % deepest[0])
	_check(absf(deepest[1] - ScreenDebuff.DROWSY_PARTIAL) < 0.03, "둘째 졸림은 틈을 남긴다(%.2f)" % deepest[1])


## 구역 카드: 과녁 칸을 조준한 채 클릭 → 그 칸 값을 보내고, 상태로 돌아오면 바로 쓴다(보내기만 되풀이하지 않는다).
## 창 없는 실행이라 조준점 → 칸 계산(마우스 잡힘 필요)은 건너뛰고 조준한 칸만 직접 넣는다.
func _aim_then_use() -> void:
	var main: Node = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	var options := RoomSettings.new()
	options.social_lobby = true
	options.solo = true
	options.bot_count = 1
	options.special_cards = true
	options.rounds = 9
	main.session.host_room("테스터", 17951, options)
	var until: float = Time.get_ticks_msec() / 1000.0 + 10.0
	while Time.get_ticks_msec() / 1000.0 < until and main._game == null:
		await process_frame
	var game: GameView = main._game
	game.force_seat(1)
	await create_timer(0.3).timeout
	main.session.set_ready(true)
	until = Time.get_ticks_msec() / 1000.0 + 10.0
	while Time.get_ticks_msec() / 1000.0 < until and game.controller.state.phase != MatchState.Phase.AIMING:
		await process_frame
	var controller: MatchController = game.controller
	_check(controller.state.phase == MatchState.Phase.AIMING, "조준 단계까지 가지 못했다")
	controller.set_process(false)
	var cards: RefCounted = controller.cards
	var seat: int = cards.peers.find(1)
	controller.state.turn_index = controller.state.players.find(controller.state.find_player(1))
	cards.begin_dart_turn()
	cards.rules.seats[seat].slots[0] = cards.rules.new_card(Catalog.type_of("sector_block"))
	cards.rules.lift(seat, 0, controller._now())
	cards._sync()
	controller._publish()
	await create_timer(0.2).timeout
	var hud = game.lounge_hud
	var me: MatchPlayer = controller.state.find_player(1)
	var wanted: int = (int(me.card_effects.get("choice", 0)) + 7) % 20
	hud.aim_sector = wanted
	hud.use_lifted_card()
	for frame in range(10):
		await process_frame
	var used: bool = controller.state.find_player(1).pending_card != Catalog.type_of("sector_block")
	var blocked: Array = controller.state.active_player().layout.blocked_sectors
	_check(controller.state.find_player(1).pending_card < 0, "내 차례에 쓰면 바로 다트를 든다")
	_check(used, "조준한 칸으로 클릭하면 카드가 쓰여야 한다(값 보내기만 되풀이하면 안 된다)")
	_check(blocked.has(wanted), "조준한 칸(%d)이 봉쇄되어야 한다: %s" % [wanted, blocked])
	main.queue_free()
	await process_frame


## 무효(×0) = 판 초기화(2026-11-30): 지금까지 쓴 모든 카드 효과를 모두에게서 지운다(다음 한 발 반띵·차례 바람·라운드 이속 감소·모두 어지러움).
## 카드가 아닌 벌칙(몸 명중 어지러움·투척자 벌칙)과 이미 끝난 결과(재도전 차례)는 남고, 쓴 뒤 새 카드는 다시 걸린다.
func _nullify_rules() -> void:
	var rules := Rules.new(["가", "나", "다"], [false, false, false])
	rules.order = [0, 1, 2]
	rules.begin_turn(0)
	rules.seats[1].slots[6] = rules.new_card(Catalog.type_of("times_0"))
	rules.lift(1, 6, 0.0)
	_check(rules.use_problem(1, 0, 0.0) == "지울 카드 효과가 없어요", "지울 카드 효과가 없으면 무효를 못 쓴다")
	rules.lower(1)
	_use_card(rules, 1, "half", 0)
	_use_card(rules, 2, "wind", 0)
	_use_card(rules, 1, "speed_down", 2)
	_use_card(rules, 0, "all_dizzy", 0)
	_use_card(rules, 0, "retry", 0)
	rules.disrupt(2)
	rules.penalize_thrower(0)
	_check(float(rules.dart_modifiers(1).dizzy) > 0.0 and float(rules.dart_modifiers(2).move_scale) < 1.0, "무효 전: 모두 어지러움·이속 감소가 걸려 있다")
	# 던지는 사람(가)이 아닌 나가 남의 차례에 쓴다.
	_use_card(rules, 1, "times_0", 0)
	for effect in rules.effects:
		if effect.kind in Rules.NOT_CARD_KINDS:
			_check(effect.state == Rules.EffectState.ACTIVE, "카드가 아닌 벌칙(%s)은 남는다" % effect.kind)
		else:
			_check(effect.state not in [Rules.EffectState.QUEUED, Rules.EffectState.ACTIVE], "카드 효과(%s)는 모두 지워진다" % effect.kind)
	var thrower: Dictionary = rules.dart_modifiers(0)
	_check(is_zero_approx(float(thrower.push)) and float(rules.dart_modifiers(1).dizzy) == 0.0, "바람·모두 어지러움이 사라진다")
	_check(is_equal_approx(float(rules.dart_modifiers(2).move_scale), 1.0), "다른 사람에게 건 라운드 효과(이속 감소)도 사라진다")
	_check(is_equal_approx(float(rules.dart_modifiers(2).dizzy), 0.25), "몸 명중 약한 어지러움은 남는다")
	_check(rules.resolve_dart(0, 30.0).points == 30.0, "다음 한 발 반띵도 사라진다")
	_check(rules.seats[0].extra_turn, "예약된 재도전 차례는 남는다")
	_use_card(rules, 2, "wind", 0)
	_check(not is_zero_approx(float(rules.dart_modifiers(0).push)), "무효 뒤에 새로 쓴 카드는 다시 걸린다")


## 같은 카드는 손패에 2장까지(2026-11-29): 소매치기·손패 섞기·나눠 주기.
func _same_card_limit() -> void:
	var rules := Rules.new(["가", "나"], [false, false])
	var wind: int = Catalog.type_of("wind")
	rules.seats[0].slots[0] = rules.new_card(wind)
	rules.seats[0].slots[1] = rules.new_card(wind)
	rules.seats[1].slots[0] = rules.new_card(wind)
	_check(rules.steal_card(1, 0) == null, "이미 바람 2장이면 바람을 훔치지 못한다")
	var settings := RoomSettings.new()
	settings.apply_preset(1)
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for draw in range(300):
		var type: int = settings.draw_card(random, [wind])
		if type == wind:
			_check(false, "제외한 카드(바람)가 나왔다")
			break
	# 섞기: 같은 카드 3장이 한쪽에 몰리지 않는 배치를 찾는다.
	var shuffled := Rules.new(["가", "나"], [false, false])
	for seat in range(2):
		for slot in range(3): shuffled.seats[seat].slots[slot] = shuffled.new_card(wind if slot < 2 else Catalog.type_of("dizzy"))
	shuffled._shuffle_hands()
	_check(shuffled.type_count(0, wind) <= 2 and shuffled.type_count(1, wind) <= 2, "손패 섞기 뒤에도 같은 카드는 2장까지")


## 자리 seat 의 빈 칸에 카드 id 를 넣고 꺼내 들어 target 자리에 쓴다.
func _use_card(rules, seat: int, id: String, target: int) -> void:
	var free: Array[int] = rules.empty_slots(seat)
	var slot: int = free[0] if not free.is_empty() else 0
	rules.seats[seat].slots[slot] = rules.new_card(Catalog.type_of(id))
	rules.lift(seat, slot, 0.0)
	var result: Dictionary = rules.use(seat, target, 0.0)
	_check(not result.is_empty(), "%s 를 쓸 수 있어야 한다" % id)


## seconds 초 동안 60fps 로 돌리며 하는 몸짓 이름을 처음 나온 순서로 모은다. 한꺼번에 셋이 겹치면 안 된다.
func _run_motion(card: CardMotion, seconds: float) -> Array[String]:
	var played: Array[String] = []
	for k in range(roundi(seconds * 60.0)):
		card.advance(1.0 / 60.0)
		_check(card._acts.size() <= 2, "몸짓은 이어지는 순간에만 둘이 겹친다: %s" % [card._acts])
		for act: Dictionary in card._acts:
			if not played.has(act.name): played.append(act.name)
	return played


## 카드 몸짓(2026-12-22): 꽂힌 뒤 한 번만 크게 하고 소품만 남는다. 여러 장이면 하나씩 이어서 한다.
func _motion_once() -> void:
	var rig := Skeleton3D.new()
	var card := CardMotion.new(rig)
	_run_motion(card, 0.1)
	# 던질 차례를 기다리는 사람: 값은 아직 꺼져 있고 이름만 걸려 있다.
	card.effects = {"flyers": false, "active_mods": ["flyers"]}
	_run_motion(card, 0.5)
	_check(card.power("swat") == 0.0 and card.weight == 0.0, "카드가 날아와 꽂히기 전에는 아무것도 안 보인다")
	_run_motion(card, CardMotion.ARRIVE_SECONDS - 0.5 + 0.4)
	_check(card.power("swat") == 1.0 and card.weight > 0.9, "기다리는 사람에게 쓴 전단지도 꽂히면 바로 쳐낸다")
	_run_motion(card, 2.0)
	_check(card.power("swat") == 1.0 and card.weight == 0.0, "몸짓은 한 번으로 끝나고 종이만 남는다")
	card.effects = {"flyers": true, "active_mods": ["flyers"]}
	_check(_run_motion(card, 2.0).is_empty(), "던질 차례가 되어도 몸짓을 되풀이하지 않는다")
	card.stop()
	_check(_run_motion(card, 2.0).is_empty() and card.power("swat") == 1.0, "쓰러졌다 일어나면 소품만 돌아온다")
	# 무효 → 다시 걸리면 또 한다.
	card.effects = {}
	_run_motion(card, 0.5)
	_check(card.power("swat") == 0.0, "무효를 쓰면 소품도 사라진다")
	card.effects = {"flyers": true, "drowsy": true, "active_kinds": ["dizzy"]}
	var all: Array[String] = _run_motion(card, 9.0)
	_check(all.size() == 3 and all.has("swat") and all.has("drowsy") and all.has("dizzy"), "한꺼번에 걸린 세 장을 하나씩 모두 한다: %s" % [all])
	_check(card.weight == 0.0 and card.power("dizzy") == 1.0 and card._line.is_empty(), "다 하고 나면 소품만 남는다")
	# 묶여 있는 동안에는 기다린다.
	card.effects = {"oneshot": true}
	card.hold("bind", 2.0)
	_check(_run_motion(card, 1.9).is_empty(), "묶인 동안에는 새 몸짓을 하지 않는다")
	_check(_run_motion(card, 1.5) == ["drunk"], "풀리면 밀린 몸짓을 한다")
	# 딸꾹질 · 몸으로 받기는 풀릴 때까지 계속한다.
	card.effects = {"hiccup": true, "body_reward": true}
	_run_motion(card, 6.0)
	_check(card.weight > 0.9 and card.power("guard") == 1.0 and card.power("hiccup") == 1.0, "과녁판과 딸꾹질은 계속된다")
	# 경기 중에 들어온 사람의 화면: 이미 걸려 있던 카드는 소품만 보인다.
	var late := CardMotion.new(rig)
	late.effects = {"dizzy": 1.0}
	_check(_run_motion(late, 3.0).is_empty() and late.power("dizzy") == 1.0, "이미 걸려 있던 카드는 몸짓 없이 소품만")
	rig.free()


## 경기 안에서 판 초기화: 과녁 카드·점수 고정(모두의 과녁)·지뢰·점프 예약·남에게 건 라운드 효과가 모두 사라진다.
## 이미 줄어든 시간은 그대로 · 지울 게 없으면 못 쓴다 · 쓴 뒤 새 카드는 다시 걸린다 · 나눠 주기 2장 제한.
func _nullify_in_match() -> void:
	var main: Node = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	var options := RoomSettings.new()
	options.apply_preset(1)
	options.social_lobby = true
	options.solo = true
	options.bot_count = 2
	options.rounds = 9
	main.session.host_room("테스터", 17952, options)
	var until: float = Time.get_ticks_msec() / 1000.0 + 15.0
	while Time.get_ticks_msec() / 1000.0 < until and main._game == null:
		await process_frame
	var game: GameView = main._game
	game.force_seat(1)
	await create_timer(0.3).timeout
	main.session.set_ready(true)
	until = Time.get_ticks_msec() / 1000.0 + 15.0
	while Time.get_ticks_msec() / 1000.0 < until and game.controller.state.phase != MatchState.Phase.AIMING:
		await process_frame
	var controller: MatchController = game.controller
	_check(controller.state.phase == MatchState.Phase.AIMING, "경기 조준 단계까지 가지 못했다")
	controller.set_process(false)
	var cards: RefCounted = controller.cards
	# 나눠 주기: 같은 카드는 2장까지
	for player in controller.state.players:
		for type: int in player.hand:
			_check(player.hand.count(type) <= CardHandRules.SAME_CARD_LIMIT, "%s 손패에 같은 카드가 3장 이상: %s" % [player.display_name, player.hand])
	controller.state.turn_index = controller.state.players.find(controller.state.find_player(1))
	cards.begin_dart_turn()
	var me: MatchPlayer = controller.state.find_player(1)
	var bot_a: int = controller.state.players[(controller.state.turn_index + 1) % 3].peer_id
	var bot_b: int = controller.state.players[(controller.state.turn_index + 2) % 3].peer_id
	var nullify: int = Catalog.type_of("times_0")
	_check(not cards.developer_play(1, nullify, 0).is_empty(), "지울 카드 효과가 없으면 무효를 못 쓴다")
	# 다음 차례 사람에게 점프를 쓸 수는 없으니, 다음 차례가 아닌 봇이 점프를 쓴다.
	var next: MatchPlayer = Actions.next_player(controller.state)
	var jumper: int = bot_b if next.peer_id == bot_a else bot_a
	_check(cards.developer_play(bot_a, Catalog.type_of("number_shuffle"), 1).is_empty(), "봇 A 숫자 섞기")
	_check(cards.developer_play(bot_b, Catalog.type_of("sector_block"), 1).is_empty(), "봇 B 봉쇄 구역")
	_check(cards.developer_play(bot_a, Catalog.type_of("score_lock"), 1).is_empty(), "봇 A 점수 고정")
	_check(cards.developer_play(bot_b, Catalog.type_of("mine"), 1).is_empty(), "봇 B 지뢰 심기")
	_check(cards.developer_play(jumper, Catalog.type_of("skip_turn"), 1).is_empty(), "점프 예약")
	_check(cards.developer_play(bot_b, Catalog.type_of("speed_down"), bot_a).is_empty(), "봇 B 가 봇 A 에게 이속 감소")
	_check(cards.developer_play(bot_b, Catalog.type_of("flyers"), bot_a).is_empty() and cards.developer_play(bot_b, Catalog.type_of("wind"), bot_a).is_empty(), "기다리는 봇 A 에게 전단지와 바람")
	var waiting: Dictionary = controller.state.find_player(bot_a).card_effects
	_check(bool(waiting.flyers) and is_zero_approx(float(waiting.push)) and "wind" in waiting.active_kinds, "전단지는 바로 켜지고, 바람은 아직 안 켜지고 이름만 걸린다")
	_check(not is_zero_approx(float(waiting.get("push_waiting", 0.0))), "기다리는 사람 둘레에 보일 바람의 방향을 알린다")
	var left_before: float = controller.time_left()
	_check(cards.developer_play(bot_b, Catalog.type_of("timer_cut"), 1).is_empty(), "봇 B 타이머 감소")
	var left_cut: float = controller.time_left()
	_check(left_cut < left_before - 1.0, "타이머가 줄었다")
	_check(me.layout.numbers != BoardLayout.DEFAULT_NUMBERS and not me.layout.blocked_sectors.is_empty() and not me.layout.overrides.is_empty(), "과녁 카드가 걸렸다")
	_check(controller.state.mines.size() == 1 and not cards.actions.skips.is_empty(), "지뢰·점프 예약이 있다")
	_check(bool(me.card_effects.get("nullify_ready", false)), "지울 효과가 있으면 무효를 쓸 수 있다고 알린다")
	_check(cards.developer_play(1, nullify, 0).is_empty(), "무효로 판을 초기화한다")
	_check(me.layout.numbers == BoardLayout.DEFAULT_NUMBERS and me.layout.blocked_sectors.is_empty(), "숫자 섞기·봉쇄가 사라진다: %s / %s" % [me.layout.numbers, me.layout.blocked_sectors])
	for player in controller.state.players:
		_check(player.layout.overrides.is_empty(), "%s 과녁의 점수 고정도 사라진다" % player.display_name)
		_check(not bool(player.card_effects.get("nullify_ready", true)), "판 초기화 뒤에는 지울 효과가 없다고 알린다")
	_check(controller.state.mines.is_empty() and cards.actions.skips.is_empty(), "지뢰·점프 예약이 사라진다")
	_check(not controller.state.find_player(bot_a).card_effects.has("push_waiting"), "기다리던 바람도 사라진다")
	_check(is_equal_approx(float(cards.modifiers(bot_a).move_scale), 1.0), "다른 사람에게 건 이속 감소도 사라진다")
	_check(controller.time_left() < left_before - 1.0, "이미 줄어든 시간은 되돌리지 않는다(%.1f → %.1f)" % [left_before, controller.time_left()])
	_check(cards.developer_play(bot_b, Catalog.type_of("sector_block"), 1).is_empty() and not me.layout.blocked_sectors.is_empty(), "무효 뒤에 쓴 봉쇄는 다시 걸린다")
	main.queue_free()
	await process_frame


## 숫자 섞기 연출 A(2026-11-29): 자리 바꿈이면 칸마다 원래 칸을 기억해 날아가고, 값이 바뀐 것(점수 랜덤)은 연출하지 않는다.
func _shuffle_hop() -> void:
	var board := (load("res://game/board/board.tscn") as PackedScene).instantiate() as BoardView
	root.add_child(board)
	await process_frame
	var shuffled := BoardLayout.new()
	shuffled.numbers = BoardLayout.DEFAULT_NUMBERS.duplicate()
	shuffled.numbers.reverse()
	board.show_layout(shuffled)
	var hops: Array[int] = board._hop_from
	_check(board._hop_started >= 0.0 and hops.size() == 20, "숫자 섞기면 날아가는 연출이 시작된다")
	var mapped: bool = true
	for sector in range(20):
		if BoardLayout.DEFAULT_NUMBERS[hops[sector]] != shuffled.numbers[sector]: mapped = false
	_check(mapped, "칸마다 그 숫자가 원래 있던 칸에서 출발한다: %s" % [hops])
	var rolled := BoardLayout.new()
	rolled.numbers.assign([7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7])
	board.show_layout(rolled)
	_check(board._hop_from.is_empty(), "값이 바뀐 배치(점수 랜덤)는 날아가는 연출을 하지 않는다")
	board.queue_free()
	await process_frame


## 개발자 모드(2026-11-29 사용자 요청): 끌어당기기처럼 직접 겨누는 카드는 바로 쓰지 않고 손에 들려 준다 →
## 서 있는 사람을 겨누고 좌클릭(use_lifted_card)하면 그 사람이 끌려온다.
func _developer_hold_pull() -> void:
	var main: Node = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	var options := RoomSettings.new()
	options.apply_preset(1)
	options.social_lobby = true
	options.solo = true
	options.bot_count = 1
	options.rounds = 9
	main.session.host_room("테스터", 17953, options)
	var until: float = Time.get_ticks_msec() / 1000.0 + 15.0
	while Time.get_ticks_msec() / 1000.0 < until and main._game == null:
		await process_frame
	var game: GameView = main._game
	game.developer_enabled = true
	game.force_seat(1)
	await create_timer(0.3).timeout
	main.session.set_ready(true)
	until = Time.get_ticks_msec() / 1000.0 + 15.0
	while Time.get_ticks_msec() / 1000.0 < until and game.controller.state.phase != MatchState.Phase.AIMING:
		await process_frame
	var controller: MatchController = game.controller
	controller.developer_enabled = true
	controller.set_process(false)
	controller.state.turn_index = controller.state.players.find(controller.state.find_player(1))
	controller.cards.begin_dart_turn()
	var pull: int = Catalog.type_of("pull")
	_check(controller.developer_hold_card(1, pull).is_empty(), "개발자 모드에서 끌어당기기를 손에 들 수 있다")
	var me: MatchPlayer = controller.state.find_player(1)
	_check(me.pending_card == pull, "끌어당기기는 바로 쓰지 않고 꺼내 든 상태여야 한다")
	# 봇 하나를 레인에 세우고 그쪽을 조준한다.
	var bot_id: int = controller.state.players[1 - controller.state.players.find(me)].peer_id
	var bot := game.actors[bot_id] as PlayerView
	var mine := game.actors[1] as PlayerView
	mine.seated = false
	mine.update_posture()
	mine.position = Vector3(0, 0, -4.2)
	bot.seated = false
	bot.update_posture()
	for frame in range(3): await process_frame
	# 봇은 차례가 아니면 자리로 걸어가므로 세운 직후에 쓴다. 물리 상태가 새 자리를 반영하도록 물리 프레임 하나만 기다린다.
	# 몸 방향은 실제 게임에서 마우스 조작(yaw·pitch)이 정하는 값이라 여기서는 캐릭터에 직접 넣는다.
	bot.position = Vector3(0, 0, -8.6)
	await physics_frame
	# 봇 AI 가 그사이 자리에 앉혔을 수 있다(앉은 사람은 끌려오지 않는다) → 다시 세운다.
	bot.seated = false
	bot.update_posture()
	bot.position = Vector3(0, 0, -8.6)
	var to: Vector3 = bot.global_position + Vector3.UP * 1.0 - mine.eye_position()
	mine.rotation.y = atan2(-to.x, -to.z)
	mine.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	var before: float = bot.global_position.distance_to(mine.global_position)
	var hand_before: int = me.hand.size()
	game.lounge_hud._aim.target = bot_id
	game.lounge_hud.use_lifted_card()
	await create_timer(1.6).timeout
	var after: float = bot.global_position.distance_to(mine.global_position)
	var pulled: bool = controller.state.feed.any(func(line) -> bool: return "끌어당김" in str(line))
	_check(me.hand.size() == hand_before - 1, "좌클릭하면 끌어당기기를 쓴다")
	_check(pulled, "조준한 봇에게 걸려 끌어당겼다는 기록이 있어야 한다: %s" % [controller.state.feed.slice(-3)])
	_check(after < before - 1.0, "봇이 내 쪽으로 끌려왔다(%.1fm → %.1fm)" % [before, after])
	main.queue_free()
	await process_frame

## 바닥 지뢰(2026-12-20): 바라보는 바닥에 심는다 · 켜지기 전과 점프로 넘을 때는 안 터진다 · 밟으면 지뢰가 없어지고 쓰러진다 ·
## 심을 때 그 위에 있던 사람은 벗어난 뒤부터 밟는다 · 의자 바로 옆에는 못 심는다 · 손님에게 보내는 상태에 실린다.
func _floor_mine() -> void:
	var main: Node = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	var options := RoomSettings.new()
	options.apply_preset(1)
	options.social_lobby = true
	options.solo = true
	options.bot_count = 1
	options.rounds = 9
	main.session.host_room("테스터", 17954, options)
	var until: float = Time.get_ticks_msec() / 1000.0 + 15.0
	while Time.get_ticks_msec() / 1000.0 < until and main._game == null:
		await process_frame
	var game: GameView = main._game
	game.developer_enabled = true
	game.force_seat(1)
	await create_timer(0.3).timeout
	main.session.set_ready(true)
	until = Time.get_ticks_msec() / 1000.0 + 15.0
	while Time.get_ticks_msec() / 1000.0 < until and game.controller.state.phase != MatchState.Phase.AIMING:
		await process_frame
	var controller: MatchController = game.controller
	controller.set_process(false)
	controller.state.turn_index = controller.state.players.find(controller.state.find_player(1))
	controller.cards.begin_dart_turn()
	game.set_physics_process(false)
	game.set_process(false)
	var floor_mines: Node3D = game.card_world.mines
	floor_mines.set_physics_process(false)
	var mines: Array[Dictionary] = controller.state.mines
	var me := game.actors[1] as PlayerView
	var type: int = Catalog.type_of("mine")
	# 앉은 채로 테이블을 봐도 옆 빈 바닥에 심긴다. 일어서자마자 밟는 자리는 아니다.
	_check(controller.cards.developer_play(1, type, 0).is_empty() and mines.size() == 1, "앉아서도 지뢰를 심는다")
	for player in controller.state.players:
		var chair: Vector3 = TableView.seat_spot(player.seat)
		_check(Vector2(mines[0].at.x - chair.x, mines[0].at.z - chair.z).length() >= floor_mines.SEAT_GAP, "의자 바로 옆에는 안 심는다: %s" % mines[0].at)
	mines.clear()
	# 서서 앞바닥을 내려다보면 그 자리에 심긴다.
	me.seated = false
	me.update_posture()
	me.position = Vector3(2.5, 0, -1.0)
	me.rotation.y = 0.0
	me.pitch = -atan2(me.eye_position().y, 2.0)
	await physics_frame
	_check(controller.cards.developer_play(1, type, 0).is_empty() and mines.size() == 1, "바라보는 바닥에 지뢰를 심는다")
	var at: Vector3 = mines[0].at
	_check(at.distance_to(Vector3(2.5, 0, -3.0)) < 0.05, "바라보는 자리에 심긴다: %s" % at)
	_check(MatchState.from_snapshot(controller.state.to_snapshot()).mines.size() == 1, "지뢰 자리가 손님에게 가는 상태에 실린다")
	var walk := func(from: Vector3, to: Vector3) -> void:
		for step in range(11):
			me.position = from.lerp(to, step / 10.0)
			floor_mines._physics_process(1.0 / 60.0)
	var before := Vector3(at.x, 0, at.z + 0.9)
	var after := Vector3(at.x, 0, at.z - 0.9)
	walk.call(before, after)
	_check(mines.size() == 1, "켜지기 전(1초)에는 밟아도 안 터진다")
	await create_timer(1.6).timeout
	walk.call(before + Vector3.UP * 0.6, after + Vector3.UP * 0.6)
	_check(mines.size() == 1, "점프로 넘으면 안 터진다")
	walk.call(before + Vector3.RIGHT * 0.7, after + Vector3.RIGHT * 0.7)
	_check(mines.size() == 1, "옆으로 비켜 가면 안 터진다")
	me.position = at + Vector3.BACK * 0.6
	floor_mines._physics_process(1.0 / 60.0)
	me.position = at + Vector3.FORWARD * 0.6
	floor_mines._physics_process(1.0 / 60.0)
	_check(mines.is_empty(), "한 프레임에 훌쩍 지나가도 밟은 것이다")
	_check(game._frozen(1), "밟은 사람은 날아가 있는 동안 조작이 막힌다")
	_check(controller.state.feed.any(func(line) -> bool: return "자기 지뢰를 밟음" in str(line)), "킬로그에 남는다: %s" % [controller.state.feed.slice(-2)])
	# 심을 때 이미 위에 서 있던 사람.
	game.begin_match(main.session.room)
	mines = controller.state.mines
	me.seated = false
	game._stun_until.clear()
	floor_mines._blown.clear()
	me.position = at
	floor_mines._physics_process(1.0 / 60.0)
	mines.append({"id": 900, "at": at, "by": 1})
	floor_mines._physics_process(1.0 / 60.0)
	await create_timer(1.6).timeout
	floor_mines._physics_process(1.0 / 60.0)
	_check(mines.size() == 1, "심을 때 위에 있던 사람은 바로 안 터진다")
	walk.call(at, before)
	_check(mines.size() == 1, "벗어나는 동안에도 안 터진다")
	walk.call(before, at)
	_check(mines.is_empty(), "벗어났다 다시 밟으면 터진다")
	main.queue_free()
	await process_frame
