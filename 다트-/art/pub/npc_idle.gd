extends Node3D
## 펍 바텐더·오락실 주스 가게 직원 NPC 의 몸짓. 이 노드가 캐릭터를 감싸는 부모다(자식 "Character" = 캐릭터 씬).
##
## [2026-12-04 사용자 "돌아다니는 NPC 와 바 테이블 NPC 전부 지워 · 관련 코드도 지워 가볍게"]
##   손님 NPC 를 모두 지우며 손님에게만 쓰던 몸짓을 걷어냈다: 앉아서 잔 마시기(style 0) · 시가 피우기(style 4) ·
##   돌아다니기(roaming · npc_mischief.gd) · 달려가 싸대기(slap). 남은 것 = 서빙(style 3, pub_service.gd 가 움직인다) ·
##   맞으면 화내고 되던지기(throw) · 다트에 맞으면 화만 내기(angry).
##   바텐더 옷은 새 캐릭터 차림(art/pub/bartender_look.gd)으로 바꿨다 — 옛 점토 조끼(npc_outfit.gd _bartender)는 지웠다.
##
## 2026-11-08 사용자 지적 "바에 사람이 디자인이 다르고 의자에 앉아 있지도 않아":
##   예전 손님은 옛 상자 캐릭터(art/characters/chr_guest_*.tscn)라 선수(리깅 캐릭터)와 생김새가 달랐고,
##   앉는 자세는 옛 모델의 다리 노드 이름에만 맞아서 바 스툴(앉는 면 0.8m) 위에서는 선 채로 스툴을 뚫었다.
##   → 선수와 같은 리깅 캐릭터(지금은 승인 캐릭터 approved_player.tscn)를 쓰고, 선수와 같은 몸짓 도구
##     CharacterMotion 으로 앉기(Seated_Stool)·서기(Idle)·마시기(Drink_R)·가리키기(Point_R)를 튼다.
##     높은 바 스툴은 앉는 면 높이 차이만큼 몸을 올려 앉힌다(spawn 의 seat_top).
## 2026-11-08(오후) 캐릭터가 Tripo 모델로 바뀌어 셔츠 색 바꾸기·안경 부품이 없어졌다 → 옷은 art/pub/npc_outfit.gd 가
##   뼈에 점토 부품을 붙여 입힌다(바텐더 = 중절모·콧수염·나비넥타이·조끼·소매 밴드·어깨 수건·앞치마, 손님 = 모자·안경).
## 걷지도, 부딪히지도, 경기에 끼어들지도 않는다(충돌 없음). 캐릭터 씬은 정적 메시 묶기(art/static_batch.gd)에서 빠진다.
## 만드는 곳: art/pub/room/room_bar.gd(바텐더 → pub_game.tscn 에 저장), game/lounge/arcade/arcade_room.gd(주스 가게 직원).

## NPC 캐릭터 씬. spawn 에 캐릭터를 따로 넘기지 않으면 이것을 쓴다.
## 2026-11-25: 옛 Tripo 캐릭터(player_character.tscn)를 지우고 기본값도 승인 캐릭터로 바꿨다.
const PUB_CHARACTER_SCENE := preload("res://art/characters/rigged/approved_player.tscn")
const SCRIPT_PATH := "res://art/pub/npc_idle.gd"
## 의상 부품(class_name 대신 preload — 열린 편집기가 새 class_name 을 못 읽는 함정).
const NpcOutfit = preload("res://art/pub/npc_outfit.gd")
## Seated_Stool 모션이 맞춰진 앉는 면 높이(m) = 선수 의자(TableView.STOOL_HEIGHT).
const SEAT_TOP := 0.6

## 1 = 가끔 손으로 가리킴 · 2 = 가만히 · 3 = 서빙(art/pub/pub_service.gd 가 걷기·손 뻗기를 넣는다).
## (0 = 앉아서 마시기 · 4 = 시가 피우기는 손님 몸짓이라 2026-12-04 지웠다 — 0 은 이제 가만히 서 있기와 같다.)
@export var style: int = 0
## 사람마다 박자를 다르게 준다(같이 움직이면 기계처럼 보인다).
@export var phase_seconds: float = 0.0
## 한 바퀴 도는 시간(초).
@export var period: float = 7.0
@export var seated: bool = false
## 주스 직원 모자·앞치마 색. 예전 이름 shirt 는 셔츠 색이었다.
@export var shirt: Color = Color("6b8f7a")
@export var glasses: bool = false
## NpcOutfit.Outfit: 0 옷 없음 · 1 바텐더(art/pub/bartender_look.gd) · 2 주스 가게 직원.
@export var outfit: int = 0
## 서빙(style 3): PubService 가 넣는다. walk_ratio = 걷는 빠르기 비율(0 = 서 있음), reaching = 오른팔을 앞으로 뻗는다.
var walk_ratio: float = 0.0
var reaching: bool = false
const BartenderLook = preload("res://art/pub/bartender_look.gd")
var _motion: CharacterMotion
var _time: float = 0.0
## ── 화내기·보복(2026-11-15 "바텐더·NPC 에게 물건을 던지면 화난 이모티콘 → 되던지기 또는 싸대기") ──
## 맞히기 판정·결과(쓰러뜨리기)는 방장 LoungeWorld 가 하고, 여기서는 모든 화면이 같은 박자로 몸짓만 보인다.
## 박자: [화내기 ANGER_SECONDS: 💢 + 손가락질] → 되던지기: 던지는 몸짓(THROW_RELEASE 에 손을 떠남).
const ANGER_SECONDS := 1.1
## 되던지기: 화내기가 끝나고 이만큼 뒤에 물건이 손을 떠난다(던지는 몸짓의 팔이 앞으로 나오는 박자).
const THROW_RELEASE := 0.3
const THROW_FOLLOW := 0.7
## 화만 내기("angry"): 손가락질하며 💢 를 띄우는 시간(ANGER_SECONDS 뒤로 더).
const ANGRY_EXTRA := 0.9
## 화난 표시 크기·높이.
const ANGER_HEIGHT := 2.05
const ANGER_PIXEL := 0.0055
## 지금 보복 중인가(PubService 는 이동 중이면 멈춘다 · LoungeWorld 는 이때 다시 맞아도 새로 화내지 않는다).
var reacting: bool = false
var _react_mode: String = ""
var _react_time: float = 0.0
var _react_target: Node3D
var _home: Transform3D
var _swung: bool = false
var _anger: Sprite3D
static var _anger_texture: Texture2D


## NPC 한 명을 만든다. at = 서 있는(앉은 의자) 바닥 자리, look = 바라볼 곳.
## seat_top = 앉을 의자 윗면 높이(높은 바 스툴이면 그 차이만큼 몸을 올린다).
static func spawn(parent: Node, node_name: String, at: Vector3, look: Vector3, shirt_color: Color, sit: bool,
		act := 0, phase := 0.0, seat_top := SEAT_TOP, wear_glasses := false, dress_as := 0, character_scene: PackedScene = null) -> Node3D:
	var holder := Node3D.new()
	holder.name = node_name
	holder.set_script(load(SCRIPT_PATH))
	holder.set("style", act)
	holder.set("phase_seconds", phase)
	holder.set("seated", sit)
	holder.set("shirt", shirt_color)
	holder.set("glasses", wear_glasses)
	holder.set("outfit", dress_as)
	# 캐릭터를 먼저 넣고 나서 부모에 붙인다: 부모가 이미 화면 트리 안이면(오락실 주스 직원) 붙이는 순간 _ready 가 도는데,
	# 그때 "Character" 가 없으면 몸짓·옷이 꺼진 채 T자 자세로 서 있었다(2026-11-08 미리보기에서 발견).
	if character_scene == null:
		character_scene = PUB_CHARACTER_SCENE
	var model := character_scene.instantiate() as Node3D
	model.name = "Character"
	holder.add_child(model)
	parent.add_child(holder)
	holder.position = at + Vector3(0, (seat_top - SEAT_TOP) if sit else 0.0, 0)
	# 리깅 캐릭터 정면 = -Z → -Z 가 look 을 보도록 돌린다.
	holder.rotation.y = atan2(at.x - look.x, at.z - look.z)
	return holder


func _ready() -> void:
	# 정전 때 사람들과 같은 흰 선으로 그릴 대상을 찾는 이름표(CardScreenEffects._draw_outlines).
	add_to_group(&"pub_npc")
	var model := get_node_or_null("Character") as Node3D
	if model == null or model.find_children("*", "AnimationPlayer", true, false).is_empty():
		set_process(false)
		return
	if outfit == NpcOutfit.Outfit.BARTENDER:
		# 바텐더 = 선수와 같은 새 캐릭터 차림 → 선수(PlayerView)와 같은 순서로 몸짓을 먼저 붙이고 옷을 입힌다
		# (소품 쥐기가 바꿔 둔 몸 메시를 차림이 기준으로 삼는다 — character_looks.gd apply).
		_motion = CharacterMotion.new(model, phase_seconds)
		BartenderLook.dress(model)
	else:
		_dress(model)
		_motion = CharacterMotion.new(model, phase_seconds)
	_time = phase_seconds


## 옷 입히기(art/pub/npc_outfit.gd — 주스 가게 직원). 캐릭터 GLB·재질은 건드리지 않고 뼈에 부품만 붙인다.
func _dress(model: Node3D) -> void:
	NpcOutfit.dress(model, outfit, shirt, glasses)


func _process(delta: float) -> void:
	_time += delta
	if reacting:
		_react_step(delta)
		return
	var ratio: float = fmod(_time, period) / period
	match style:
		1:
			_motion.pointing = ratio > 0.78 and ratio < 0.9
		3:
			_motion.pointing = reaching
			_motion.drinking = 0.0
	var posture := CharacterMotion.Posture.SEAT if seated else CharacterMotion.Posture.STAND
	# 시선은 아주 천천히 위아래로(살아 있는 느낌만).
	_motion.animate(delta, walk_ratio, posture, false, sin(_time * 0.37) * 0.06, false)


## 보복 시작(모든 화면). mode = "throw"(되던지기) · "angry"(화만 냄 — 손가락질하며 💢, 다트에 맞음),
## target = 던진 사람(PlayerView).
func react(mode: String, target: Node3D) -> void:
	if _motion == null:
		return
	if not reacting:
		_home = transform
	reacting = true
	_react_mode = mode
	_react_time = 0.0
	_react_target = target
	_swung = false
	_motion.drinking = 0.0
	_motion.stop_emote()
	_show_anger(true)


## 보복이 몇 초 걸리는가(방장이 물건을 놓거나 때리는 박자를 맞출 때 쓴다).
static func reaction_seconds(mode: String) -> float:
	if mode == "angry":
		return ANGER_SECONDS + ANGRY_EXTRA
	return ANGER_SECONDS + THROW_RELEASE + THROW_FOLLOW


## 보복 중 한 프레임: 상대를 바라보고 화낸 뒤 던진다(또는 화만 낸다).
func _react_step(delta: float) -> void:
	_react_time += delta
	var t: float = _react_time
	var target: Vector3 = _react_target.global_position if is_instance_valid(_react_target) else global_position
	var walk: float = 0.0
	var face: Vector3 = target
	var anger_end: float = ANGER_SECONDS + (ANGRY_EXTRA if _react_mode == "angry" else 0.0)
	_motion.pointing = t < anger_end
	if _anger != null:
		_anger.scale = Vector3.ONE * (1.0 + 0.18 * absf(sin(t * 11.0)))
		_anger.visible = t < anger_end + 0.4
	if _react_mode == "angry":
		# 화만 낸다: 일어서서(앉아 있었으면 그대로) 상대를 노려보며 손가락질.
		if t >= reaction_seconds("angry"):
			_end_reaction()
			return
	else:
		if t >= ANGER_SECONDS and not _swung:
			_swung = true
			_motion.play_throw()
		if t >= reaction_seconds("throw"):
			_end_reaction()
			return
	_face(face, delta)
	var posture := CharacterMotion.Posture.SEAT if seated else CharacterMotion.Posture.STAND
	_motion.animate(delta, walk, posture, false, 0.0, false)


## 모델 정면(-Z)이 point 를 보도록 몸을 돌린다(부드럽게).
func _face(point: Vector3, delta: float) -> void:
	var offset: Vector3 = global_position - point
	if Vector2(offset.x, offset.z).length() < 0.05:
		return
	var yaw: float = atan2(offset.x, offset.z)
	global_rotation.y = lerp_angle(global_rotation.y, yaw, 1.0 - exp(-10.0 * delta))


## 보복을 마치고 제자리 · 원래 자세로 돌아간다.
func _end_reaction() -> void:
	reacting = false
	transform = _home
	_motion.pointing = false
	_show_anger(false)


## 머리 위 화난 표시(💢). 글꼴에 이모지가 없을 수 있어 그림을 직접 그려 붙인다.
func _show_anger(on: bool) -> void:
	if on and _anger == null:
		_anger = Sprite3D.new()
		_anger.name = "Anger"
		_anger.texture = anger_texture()
		_anger.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_anger.pixel_size = ANGER_PIXEL
		_anger.shaded = false
		_anger.render_priority = 2
		_anger.position = Vector3(0.18, ANGER_HEIGHT, 0)
		# 실행 중에 생기는 노드는 안쪽 자식(방 생성기가 장면을 저장할 때 같이 저장되지 않게).
		add_child(_anger, false, Node.INTERNAL_MODE_BACK)
	if _anger != null:
		_anger.visible = on


## 💢 모양: 가운데를 향해 꺾인 빨간 ㄱ자 네 개(진한 테두리). 한 번만 그려 모든 NPC 가 함께 쓴다.
static func anger_texture() -> Texture2D:
	if _anger_texture != null:
		return _anger_texture
	var size := 72
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var middle := size / 2
	for pass_index in range(2):
		var grow: int = 3 if pass_index == 0 else 0
		var color: Color = Color("4a0d0d") if pass_index == 0 else Color("ff3b3b")
		for sx: int in [-1, 1]:
			for sy: int in [-1, 1]:
				# 가로 막대(가운데 쪽 끝에서 바깥으로)와 세로 막대가 가운데 가까운 모서리에서 만난다.
				var near := 7
				var far := 30
				var thick := 7
				var x0: int = middle + sx * near
				var x1: int = middle + sx * far
				var y0: int = middle + sy * near
				var y1: int = middle + sy * far
				image.fill_rect(Rect2i(mini(x0, x1) - grow, mini(y0, y0 + sy * thick) - grow, absi(x1 - x0) + grow * 2, thick + grow * 2), color)
				image.fill_rect(Rect2i(mini(x0, x0 + sx * thick) - grow, mini(y0, y1) - grow, thick + grow * 2, absi(y1 - y0) + grow * 2), color)
	_anger_texture = ImageTexture.create_from_image(image)
	return _anger_texture


## 손 위치(되던질 물건을 쥐는 곳). 뼈를 못 찾으면 가슴 앞.
func hand_point() -> Vector3:
	var model := get_node_or_null("Character") as Node3D
	var rig: Skeleton3D = null
	if model != null:
		var found := model.find_children("*", "Skeleton3D", true, false)
		if not found.is_empty(): rig = found[0]
	if rig != null:
		var bone: int = rig.find_bone("hand.R")
		if bone >= 0:
			return (rig.global_transform * rig.get_bone_global_pose(bone)).origin
	return global_position + global_basis * Vector3(0.25, 1.3, -0.3)
