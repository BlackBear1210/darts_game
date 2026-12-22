extends Node
## F5 감정표현(2026-10-31 저녁 사용자 요청: "이모티콘이 사라졌다 — T 로 골라서 마이크 없이도 쓰게").
## T 원형 메뉴: 마우스 휠로 이모티콘 8개 / 수신 모션 7개+중지+가리키기 페이지 전환.
##   T 를 누른 채 방향 선택 후 떼기/왼클릭 = 실행 · 짧게 톡 누르기 = 메뉴 유지 · Esc = 취소.
##   보낸 감정은 그 사람 머리 위 말풍선 + 효과음(fx/emote_bubble.gd). 내 것은 내 화면 아래에 크게(ui/emote_wheel.gd show_mine).
## 네트워크: 손님 → 방장 "emote" 요청 → 방장이 간격(EMOTE_GAP)을 확인하고 모두에게 "emote" 이벤트. 방장은 자기 화면에도 바로 띄운다.
## 봇도 킬로그를 보고 반응한다(방장만): 카드를 맞으면 으악/흑흑, 카드를 쓰면 메롱, 다트 고득점이면 최고/ㅋㅋㅋ, 0점이면 흑흑.

const EmoteWheel = preload("res://game/card_round/ui/emote_wheel.gd")
const EmoteBubble = preload("res://game/card_round/fx/emote_bubble.gd")
const EmoteArt = preload("res://game/card_round/fx/emote_art.gd")
const MotionEmotes = preload("res://art/characters/motion_emotes.gd")
const Preferences = preload("res://ui/player_preferences.gd")

## 한 사람이 감정을 다시 보낼 수 있는 간격(초). 도배 방지.
const EMOTE_GAP: float = 1.0
## 감정 번호(fx/emote_art.gd 순서: ㅋㅋㅋ · 최고! · 으악! · 흑흑 · 헉! · 메롱~ · 좋아해 · GG).
const LAUGH: int = 0
const THUMBS: int = 1
const ANGRY: int = 2
const CRY: int = 3
const WOW: int = 4
const TEASE: int = 5
const LOVE: int = 6
const GG: int = 7
## 봇이 반응할 확률과 봇마다 다시 반응하기까지의 시간(초) — 너무 시끄럽지 않게.
const BOT_CHANCE: float = 0.45
const BOT_COOLDOWN: float = 6.0
## 말풍선 자리(m, 캐릭터 발 기준): 앉은 머리 오른쪽 옆, 이름표 PlayerView.LABEL_HEIGHT(2.0) 보다 아래.
## 머리 위(2.4 m)에 두면 테이블 건너편 봇의 말풍선이 위 가운데 라운드 표시에 가려졌다(render_match_ui 06 화면).
const BUBBLE_HEIGHT: float = 1.72
const BUBBLE_SIDE: float = 0.48
## 다트 한 발 점수가 이 이상이면 봇이 좋아한다.
const BOT_HAPPY_POINTS: int = 40
## 모션 재생 중 자기 모습을 보여 주는 카메라 거리(m).
const MOTION_CAMERA_OFFSET := Vector3(1.0, 1.45, -3.0)
## [2026-12-20 피드백 "무효 모션이 안 보인다"] 쓴 사람 본인은 1인칭이라 자기 몸짓을 볼 수 없었다 → 큰 카드 손짓을 하는 동안만 같은 카메라로 내 모습을 보여 준다.
## 다트를 당기거나 걷거나 쓰러지면 바로 1인칭으로 돌아온다. [카메라 자리(몸이 보는 쪽 기준, m), 보여 주는 시간(초)]
## 상대가 있는 손짓(가로채기 · 소매치기)은 두 사람이 함께 보이게 옆뒤에서 비춘다.
const CARD_SHOTS := {"praise": [Vector3(1.1, 1.50, -3.2), 2.45], "conjure": [Vector3(1.3, 2.45, -3.3), 3.65],
	"snatch": [Vector3(1.9, 1.95, 1.9), 2.2], "sneak": [Vector3(1.9, 1.75, 1.9), 2.6]}
## 카메라 자리에 곱하는 비율: 정한 자리 · 좌우를 뒤집은 자리 · 더 가까운 자리.
const SHOT_TURNS: Array[Vector3] = [Vector3.ONE, Vector3(-1, 1, 1), Vector3(0.8, 1.0, 0.68), Vector3(-0.8, 1.0, 0.68)]
## 이보다 빨리 걸으면 카드 카메라를 끈다(m/s).
const CARD_SHOT_PACE: float = 0.6
## 싱글: 사람이 춤추면 봇 한 명이 따라 출 확률과, 따라 출 때 고르는 모션 수(MotionEmotes.CLIPS 앞쪽 = 댄스 3·환호).
const BOT_DANCE_CHANCE: float = 0.6
const BOT_DANCE_CLIPS: int = 4

var game: GameView
var wheel: EmoteWheel
## peer_id → 마지막으로 감정을 보낸 시각(방장 기준).
var _last_sent: Dictionary = {}
## 봇 반응: 이미 본 킬로그 줄 · 봇마다 다음 반응 가능 시각.
var _seen_feed: Dictionary = {}
var _bot_ready: Dictionary = {}
var _random := RandomNumberGenerator.new()
var _motion_camera: Camera3D
## 이번 손짓은 그만 보여 준다(중간에 움직이거나 다트를 당겼다).
var _shot_over: bool = false
## 이번 손짓에서 고른 카메라 자리 비율(SHOT_TURNS 중 하나, 0 = 아직 안 고름).
var _shot_turn := Vector3.ZERO
var _shot_time: float = 0.0


func setup(view: GameView) -> void:
	game = view
	_random.randomize()
	if game.session != null:
		game.session.game_action.connect(_receive_action)
		game.session.game_event.connect(_receive_event)
	if DisplayServer.get_name() == "headless":
		return
	wheel = EmoteWheel.new()
	wheel.name = "EmoteWheel"
	add_child(wheel)
	wheel.chosen.connect(request)
	wheel.closed.connect(func() -> void:
		if is_inside_tree(): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)


## T 키·피자판 입력. GameView._unhandled_input 보다 먼저 받도록 GameView 가 넘겨준다. 처리했으면 true.
func handle(event: InputEvent) -> bool:
	if wheel == null:
		return false
	if event is InputEventKey and (event as InputEventKey).keycode == KEY_T and not event.echo:
		if event.pressed and not wheel.is_open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			# 열려 있는 동안만 마우스 포인터를 보이고 화면 가운데로 옮긴다(시연 local_input.gd 와 같게).
			wheel.open()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_viewport().warp_mouse(get_viewport().get_visible_rect().size * 0.5)
			return true
		if not event.pressed:
			wheel.release_key()
			return true
	if not wheel.is_open:
		return false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		wheel.pick()
		return true
	if event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		wheel.close()
		return true
	return false


## 내가 index 감정을 보낸다.
func request(index: int) -> void:
	var point: bool = index == EmoteArt.COUNT + MotionEmotes.POINT
	if index >= EmoteArt.COUNT and index != EmoteArt.COUNT + MotionEmotes.STOP and not _can_motion(game.controller.local_peer_id, point):
		if wheel != null:
			wheel.show_notice("%s·숙인 채·소품을 든 채로는 못 해요" % ("던지는 중" if point else "조준 중"))
		return
	if game.session == null or game.session.is_host():
		_accept(game.controller.local_peer_id, index)
	else:
		game.session.request_game_action.rpc_id(1, "emote", [game.controller.state.match_id, index])


func _receive_action(sender: int, action: String, payload: Array) -> void:
	if action == "emote" and payload.size() == 2 and payload[0] == game.controller.state.match_id and payload[1] is int:
		_accept(sender, int(payload[1]))


## 방장: 간격·번호를 확인하고 모두에게 알린다.
func _accept(sender: int, index: int) -> void:
	if index < 0 or index >= EmoteArt.COUNT + MotionEmotes.COUNT or not game.actors.has(sender):
		return
	var motion: bool = index >= EmoteArt.COUNT
	var stop: bool = index == EmoteArt.COUNT + MotionEmotes.STOP
	var point: bool = index == EmoteArt.COUNT + MotionEmotes.POINT
	var actor: PlayerView = game.actors[sender]
	if motion and not stop and not _can_motion(sender, point):
		return
	if stop and not actor.emoting():
		return
	var now: float = game.controller._now()
	if not stop and now - float(_last_sent.get(sender, -10.0)) < EMOTE_GAP:
		return
	if not stop:
		_last_sent[sender] = now
	var data := {"match_id": game.controller.state.match_id, "peer": sender, "index": index}
	if game.session != null and game.session.is_host() and game.multiplayer.has_multiplayer_peer():
		game.session.receive_game_event.rpc("emote", data)
	show_emote(sender, index)
	# 싱글 플레이: 사람이 보낸 감정에 봇이 답한다(game/player/bot_social.gd, 2026-11-01).
	if not motion and game.bot_social != null and not actor.identity.is_bot:
		game.bot_social.heard(sender, index)
	# 싱글 플레이: 사람이 춤을 추면 봇도 몇 명 따라 춘다(2026-11-08 사용자 지적 "춤이 싱글에서 안 보인다").
	if motion and MotionEmotes.is_dance(index - EmoteArt.COUNT) and game.bot_social != null and not actor.identity.is_bot:
		_bots_join_dance()


## 싱글 방장: 봇마다 BOT_DANCE_CHANCE 확률로 잠깐 뒤에 아무 춤을 따라 춘다.
## 조준 중인 봇·소품 든 봇은 _accept 의 _can_motion 이 거른다.
func _bots_join_dance() -> void:
	for actor: PlayerView in game.actors.values():
		if not actor.identity.is_bot or not actor.emote_clip().is_empty() or _random.randf() > BOT_DANCE_CHANCE:
			continue
		var peer: int = actor.identity.peer_id
		var index: int = EmoteArt.COUNT + _random.randi_range(0, BOT_DANCE_CLIPS - 1)
		get_tree().create_timer(_random.randf_range(0.5, 1.6)).timeout.connect(func() -> void:
			if is_instance_valid(game) and game.actors.has(peer):
				_accept(peer, index))


## 방장: 봇이 감정을 보낸다(싱글 플레이 봇 행동 bot_social.gd). 사람과 같은 간격 확인을 지난다.
func bot_say(peer: int, index: int) -> void:
	_accept(peer, index)


func _receive_event(kind: String, data: Dictionary) -> void:
	if kind == "emote" and int(data.get("match_id", -1)) == game.controller.state.match_id:
		show_emote(int(data.get("peer", 0)), int(data.get("index", 0)))


## 이모티콘은 말풍선/소리, 모션은 실제 캐릭터에서 재생한다. 화면 없는 서버에도 모션 상태를 반영한다.
func show_emote(peer: int, index: int) -> void:
	var actor: PlayerView = game.actors.get(peer)
	if actor == null or index < 0 or index >= EmoteArt.COUNT + MotionEmotes.COUNT:
		return
	# 벌칙 · 축하 무대에서는 말풍선이 주인공을 가린다.
	if game.finale_stage != null and game.finale_stage.live:
		return
	if index >= EmoteArt.COUNT:
		var motion_index: int = index - EmoteArt.COUNT
		actor.play_emote(motion_index)
		# 가리키기는 내 손이 바로 보이고, 글자가 가리키는 상대 이름표를 가려서 띄우지 않는다.
		if wheel != null and peer == game.controller.local_peer_id and motion_index != MotionEmotes.POINT:
			wheel.show_notice(MotionEmotes.label(motion_index))
		return
	if wheel == null:
		return
	if peer == game.controller.local_peer_id:
		wheel.show_mine(index)
		var sound := AudioStreamPlayer.new()
		sound.stream = EmoteArt.sound(index)
		sound.volume_db = -6.0
		sound.bus = Preferences.bus(Preferences.BUS_EMOTE)
		add_child(sound)
		sound.finished.connect(sound.queue_free)
		sound.play()
		return
	var bubble := EmoteBubble.new()
	bubble.index = index
	bubble.side = BUBBLE_SIDE
	# 캐릭터와 같은 레이어 → 그 사람 본인 화면에서는 안 보인다(본인 것은 화면 아래에 크게 보인다).
	bubble.layer_mask = 1 << (actor.identity.seat + 1)
	actor.bubble_holder().add_child(bubble)
	# 시연(F6) 높이 2.78 m·머리 위 2.4 m 는 F5 화면에서 위 가운데 라운드 표시에 가려졌다 → 머리 옆으로 내린다.
	bubble.position.y = BUBBLE_HEIGHT


## 방장 매 프레임: 새 킬로그 줄을 보고 봇이 감정으로 반응한다.
func _process(_delta: float) -> void:
	# 서버와 화면 모두 같은 자세/턴 조건으로 중단한다. 전용 서버에는 로컬 카메라가 없다.
	if game != null:
		for actor: PlayerView in game.actors.values():
			# 클립 없이 몸짓 중이면 가리키기다.
			if actor.emoting() and not _can_motion(actor.identity.peer_id, actor.emote_clip().is_empty()):
				actor.play_emote(MotionEmotes.STOP)
	_sync_motion_camera()
	# 싱글 플레이는 bot_social.gd 가 봇 반응(놀리기·수다 포함)을 모두 맡는다.
	if game == null or game.session == null or not game.session.is_host() or game.bot_social != null:
		return
	var state: MatchState = game.controller.state
	for entry: String in state.feed:
		if _seen_feed.has(entry):
			continue
		_seen_feed[entry] = true
		_bot_react(state, entry.split(MatchController.FEED_SEPARATOR))
	if _seen_feed.size() > 200:
		_seen_feed.clear()
		for entry: String in state.feed: _seen_feed[entry] = true


## 춤(온몸)은 내 다트 차례에 막고, 가리키기(point)는 다트를 당기는 동안만 막는다.
func _can_motion(peer: int, point: bool) -> bool:
	var actor: PlayerView = game.actors.get(peer)
	var active: MatchPlayer = game.controller.state.active_player()
	if not point and active != null and active.peer_id == peer and game.controller.state.phase == MatchState.Phase.AIMING:
		return false
	return actor != null and (actor.can_point() if point else actor.can_emote()) and not game._frozen(peer) \
		and (game.lounge == null or game.lounge.held(peer) < 0)


func _sync_motion_camera() -> void:
	if game == null or DisplayServer.get_name() == "headless":
		return
	var actor: PlayerView = game.actors.get(game.controller.local_peer_id)
	var playing: bool = actor != null and not actor.emote_clip().is_empty()
	var shot: Array = [] if playing or actor == null else _card_shot(actor)
	if playing or not shot.is_empty():
		if _motion_camera == null:
			_motion_camera = Camera3D.new()
			_motion_camera.name = "MotionCamera"
			_motion_camera.fov = 55.0
			add_child(_motion_camera)
		var target: Vector3 = actor.global_position + Vector3.UP * 0.95
		var destination: Vector3 = actor.global_position + actor.global_basis * MOTION_CAMERA_OFFSET
		if not shot.is_empty():
			var partner: PlayerView = actor.card_partner()
			var facing: Basis = actor.global_basis
			# 위쪽 안내 글이 머리를 덮지 않게 몸을 화면 아래쪽에 둔다.
			target = actor.global_position + Vector3.UP * 1.42
			if partner != null:
				var way: Vector3 = partner.global_position - actor.global_position
				facing = Basis(Vector3.UP, atan2(-way.x, -way.z))
				target = actor.global_position.lerp(partner.global_position, 0.35) + Vector3.UP
			# 다른 사람이 앞을 가리면 반대쪽 옆, 그래도 가리면 더 가까이에서 비춘다.
			if _shot_turn == Vector3.ZERO:
				_shot_turn = Vector3.ONE
				for turn: Vector3 in SHOT_TURNS:
					if not _blocked(actor, partner, target, actor.global_position + facing * ((shot[0] as Vector3) * turn)):
						_shot_turn = turn
						break
			destination = actor.global_position + facing * ((shot[0] as Vector3) * _shot_turn)
		var query := PhysicsRayQueryParameters3D.create(target, destination, 1)
		var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
		_motion_camera.global_position = destination if hit.is_empty() else hit.position + hit.normal * 0.15
		_motion_camera.look_at(target)
		# 1인칭 부채·손은 기존 카메라 자식이므로 함께 숨긴다.
		game.camera.visible = false
		_motion_camera.make_current()
	elif _motion_camera != null and _motion_camera.current:
		game.camera.visible = true
		game.camera.make_current()


## 지금 내 카드 손짓을 밖에서 보여 줄까(CARD_SHOTS). 아니면 빈 목록.
func _card_shot(actor: PlayerView) -> Array:
	var gesture: Array = actor.card_gesture()
	var shot: Array = CARD_SHOTS.get(gesture[0], [])
	if shot.is_empty() or float(gesture[1]) < _shot_time:
		_shot_over = false
		_shot_turn = Vector3.ZERO
	_shot_time = float(gesture[1])
	if shot.is_empty():
		return []
	var pace: float = Vector2(actor.velocity.x, actor.velocity.z).length()
	if game.throw_input.charging or pace > CARD_SHOT_PACE or actor.fallen or not game.is_visible_in_tree() or bool(actor.identity.card_effects.get("outbody", false)):
		_shot_over = true
	return [] if _shot_over or float(gesture[1]) > float(shot[1]) else shot


## 카메라(from)와 보는 점(to) 사이에 다른 사람이 서 있는가.
func _blocked(actor: PlayerView, partner: PlayerView, to: Vector3, from: Vector3) -> bool:
	for other: PlayerView in game.actors.values():
		if other == actor or other == partner or not other.visible:
			continue
		var head: Vector3 = other.global_position + Vector3.UP * (1.2 if other.seated else 1.5)
		if Geometry3D.get_closest_point_to_segment(head, to, from).distance_to(head) < 0.7:
			return true
	return false


## 킬로그 한 줄(아이콘 · 주체 자리 · 주체 · 내용 · 대상 자리 · 대상)에 봇이 반응한다.
func _bot_react(state: MatchState, parts: PackedStringArray) -> void:
	if parts.size() < 6:
		return
	var actor: MatchPlayer = _player_at(state, int(parts[1]))
	var target: MatchPlayer = _player_at(state, int(parts[4]))
	match parts[0]:
		"card":
			# 카드를 맞은 봇은 화내거나 울고, 쓴 봇은 놀린다.
			_bot_emote(target, [ANGRY, CRY, WOW])
			_bot_emote(actor, [TEASE, LAUGH])
		"dart":
			var points: int = _points(parts[3])
			if points >= BOT_HAPPY_POINTS: _bot_emote(actor, [THUMBS, LAUGH])
			elif points == 0: _bot_emote(actor, [CRY, WOW])


func _bot_emote(player: MatchPlayer, choices: Array[int]) -> void:
	if player == null or not player.is_bot or _random.randf() > BOT_CHANCE:
		return
	var now: float = game.controller._now()
	if now < float(_bot_ready.get(player.peer_id, 0.0)):
		return
	_bot_ready[player.peer_id] = now + BOT_COOLDOWN
	_accept(player.peer_id, choices[_random.randi_range(0, choices.size() - 1)])


## 다트 킬로그 내용에서 최종 점수만 읽는다: "12점" → 12, "9 −20 ×2 = 0점" → 0, 점수가 없으면(빗나감 등) -1.
static func _points(text: String) -> int:
	if not text.ends_with("점"):
		return -1
	var words: PackedStringArray = text.trim_suffix("점").split(" ", false)
	return words[words.size() - 1].to_int() if not words.is_empty() else -1


static func _player_at(state: MatchState, seat: int) -> MatchPlayer:
	for player in state.players:
		if player.seat == seat: return player
	return null
