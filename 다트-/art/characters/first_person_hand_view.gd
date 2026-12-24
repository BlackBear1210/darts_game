extends Node3D
## [부품 4] F5 1인칭 3D 다트 손 화면 — 경기 카메라 밑 Camera/Hand 에 붙는다(game.tscn).
## 팔과 손에 든 다트는 따로 떨어진 작은 3D 세계(first_person_hand_view.tscn)에 두고, 그 세계의 카메라를
## **내 눈 자리**(경기 카메라와 같은 자리·같은 시야각)에 둔다. 그래서
##   - 다트 촉이 화면 가운데(과녁)를 향하고, 팔이 벽·다른 선수에 묻히거나 남의 화면에 찍히지 않는다.
##   - 놓는 순간 손에 든 다트 촉 자리를 경기 세계의 같은 화면 자리·같은 깊이로 그대로 옮길 수 있다.
##
## 부품: ① 팔 뼈 맞추기 fp_arm_ik.gd · ② 손가락 모양 first_person_arm.gd(쥔 손/큰 다트/편 손)
##       ③ 몸짓 곡선 fp_throw_motion.gd · ④ 이 파일(손목이 지나갈 자리, 팔꿈치 자리, 다트 겨누기, 화면)
## [2026-11-27] 아스트라의 엄지 쪽 옆 구도(손이 휘어 보임)를 사용자 요청으로 바꿨다.
##
## [움직임] 손목 자리를 네 점 사이에서 섞는다 — 겨누기 · 다 당김(내 쪽) · 다 뻗음(과녁 쪽) · 내림(화면 밖).
## 어깨는 화면 밖 한 점에 고정이라, 손이 어깨에 가까워지면(당김) 팔꿈치가 굽고 멀어지면(뻗음) 펴진다.

const Arm = preload("res://art/characters/first_person_arm.gd")
const ArmIK = preload("res://art/characters/fp_arm_ik.gd")
const Motion = preload("res://art/characters/fp_throw_motion.gd")
const Grip = preload("res://art/characters/approved_dart_grip.gd")
const PlayerOutfit = preload("res://art/characters/player_outfit.gd")
const ARM_VIEW: PackedScene = preload("res://art/characters/first_person_hand_view.tscn")
const Preferences = preload("res://ui/player_preferences.gd")
const BlackoutOutline = preload("res://game/match/blackout_outline.gd")
const MuscleArm = preload("res://art/characters/muscle_arm.gd")
const HandLight = preload("res://art/characters/hand_light.gd")

## [조정값 — 카메라 기준, m] 바꾼 뒤 retune() 을 부르면 바로 반영된다(촬영 도구가 여러 값을 비교할 때 쓴다).
## 팔 모델 배율 = 팔 길이. 만화 비율 모델은 손이 크고 팔이 짧아서, 팔은 이 배율로 두고 손만 Arm.HAND_SCALE(0.52)로 줄인다.
var arm_scale: float = 0.8
## 어깨 관절 자리(화면 밖 오른쪽 아래).
var shoulder := Vector3(0.20, -0.30, -0.06)
## 팔꿈치가 튀어나가는 쪽(아래 · 바깥 · 조금 뒤).
var elbow_pole := Vector3(0.35, -1.0, 0.25)
## 손목 자리: 겨누기 · 다 당김(얼굴 쪽으로 같은 화면 자리를 따라 다가온다) · 다 뻗음(과녁 쪽, 팔이 닿는 만큼) · 내림.
var wrist_aim := Vector3(0.14, -0.15, -0.34)
var wrist_back := Vector3(0.11, -0.11, -0.23)
var wrist_reach := Vector3(0.08, -0.08, -0.62)
var wrist_drop := Vector3(0.26, -0.62, -0.24)
## [2026-12-04 요청 ⑥] 들고 다니기 자세의 손목 자리 — 겨누기보다 아래·오른쪽(화면 오른쪽 아래 귀퉁이에 손과 다트가 걸친다).
var wrist_carry := Vector3(0.21, -0.235, -0.38)
## 들고 다닐 때 다트 촉이 향하는 점(카메라 기준): 앞쪽 아래 — 힘을 뺀 손에 다트가 비스듬히 누운 모양.
const CARRY_POINT := Vector3(-0.6, -1.6, -3.0)
## 손목이 가장 덜 꺾이는 방향에서 다트 축 둘레로 손을 더 돌리는 각(도).
## [2026-11-30 사용자 "누가 손목을 저렇게 꺾어서 던지냐 · 관절이 하나 더 있는 것 같다"] −75 는 손목을 40° 넘게 젖혀야 해서
## 엄지 뿌리와 아래팔 사이에 마디가 하나 더 있는 것처럼 보였다 → −10: 아래팔과 손이 거의 일직선.
var roll_offset: float = -10.0
## 카드를 들었을 때의 비틀기(도).
var card_roll: float = 6.0
## 다트 손의 손목(도): [가운데, 굽힘·젖힘 여유, 옆 여유]. 겨누고 당기는 동안은 펴져 있고, 놓은 뒤 손목을 털 때만 조금 굽는다.
## 가운데 −10 = 손등과 아래팔 윗면이 한 줄로 보이는 각(쉬는 자세의 손은 손등이 10° 젖혀져 있다).
## 넘치는 각은 아래팔이 맡는다(팔꿈치·어깨는 화면 밖이라 따라 옮겨도 된다).
var wrist_hold := Vector3(-10.0, 2.5, 2.0)
var wrist_snap := Vector3(-22.0, 6.0, 4.0)
## 놓은 뒤 손목이 앞으로 꺾이는 각(도).
var snap_angle: float = 22.0
## 놓은 뒤 손바닥이 아래를 보게 아래팔을 돌리는 정도(0~1).
var follow_turn: float = 1.0
## 다트가 겨누는 점(카메라 기준) = 화면 가운데의 먼 곳(과녁 거리쯤).
const AIM_POINT := Vector3(0.0, 0.0, -7.0)
## 손에 든 다트의 깃만 줄인다(팀 결정 2026-11-27). 날아가는 다트는 원래 크기.
const HELD_FLIGHT_SCALE: float = 0.6
## 2D 손(DartHand) 경로가 날아가는 다트 출발 깊이로 쓰는 값(game.gd).
const RELEASE_DEPTH: float = 0.55
## 팔 메시 화면 밖 판정 여유(m). 쉬는 자세 상자가 겨누기 자세 손을 못 덮어 손이 사라지던 것을 막는다.
const CULL_MARGIN: float = 8.0

## ── [2026-11-29 사용자 요청 ⑤] 1인칭에서 손에 든 소품(병·맥주잔·공·큐대·인형·캡슐·음식) ──
## 예전: 내 화면에서는 소품이 눈앞 한 점(LoungeWorld.HOLD_OFFSET)에 떠 있고 손은 안 보였다("물건이 앞에 떠 있어 보임").
## 이제: 경기 세계 소품을 숨기고(LoungeWorld._process), 같은 모양의 복사본을 이 팔 세계에 두어 1인칭 손이 쥔다.
##   소품 자리를 먼저 정하고(평소·마시기·던지기 힘 모으기·시선 흔들림), 손바닥 가운데(엄지·검지 사이)가 소품의
##   집는 점(LoungeWorld.HOLDS.grasp — 3인칭과 같은 표)에 오게 손목을 놓은 뒤, 다트 손과 같은 팔 맞추기(_place_arm)로 팔을 따라오게 한다.
## 소품 크기: 팔·손을 Arm.HAND_SCALE 로 줄여 보이므로 소품도 1인칭 뷰모델 관례대로 줄인다(PROP_SCALE).
const PROP_SCALE: float = 0.62
## 소품을 쥔 손목의 여유(다트 손 wrist_hold 와 같은 뜻, 도) — 잔을 들어도 손목이 크게 꺾여 보이지 않게(2026-11-30).
var wrist_prop := Vector3(-10.0, 5.0, 14.0)
## 마실 때(잔을 입 앞으로 올릴 때 · 기울여 부을 때)의 손목 여유. 너무 좁히면 팔꿈치가 화면에 드러난다.
var wrist_sip := Vector3(-5.0, 10.0, 14.0)
var wrist_pour := Vector3(-22.0, 10.0, 14.0)
## 집는 점 자리(카메라 기준 m): 평소 = 화면 오른쪽 아래 · 마실 때 = 입 앞 · 힘 모으기(우클릭 누름) = 뒤·위로 젖힘.
var prop_carry := Vector3(0.19, -0.165, -0.45)
var prop_mouth := Vector3(0.07, -0.06, -0.27)
var prop_windup := Vector3(0.06, 0.07, 0.12)
## 손가락이 뻗는 쪽(카메라 기준) — 앞쪽 조금 왼쪽. 손바닥은 소품(왼쪽)을 보고 손등·엄지가 화면에 보인다.
const PROP_FINGERS := Vector3(-0.35, 0.0, -1.0)
## ── [2026-12-15 사용자 요청] 가리키기: 검지와 엄지를 편 손이 화면 오른쪽 아래에서 올라와 화면 가운데 쪽을 가리킨다 ──
## 손목 자리 · 검지가 향하는 점(카메라 기준 m) · 손등이 위로 오게 돌린 각(도) — 사용자 확정 시안 값.
const POINT_WRIST := Vector3(0.165, -0.195, -0.335)
const POINT_DROP := Vector3(0.24, -0.55, -0.22)
const POINT_AT := Vector3(0.0, 0.0, -0.72)
const POINT_ROLL: float = 90.0
## 다트 손(Arm.HAND_SCALE 0.52)보다 크게 — 다트가 없어 작으면 검지가 안 읽힌다.
const POINT_HAND_SCALE: float = 0.68
var _prop: Node3D
var _prop_source: int = 0
## 시선을 돌릴 때 소품이 살짝 늦게 따라오는 흔들림(뷰모델 흔들림) — [자리, 빠르기].
var _prop_sway := Vector3.ZERO
var _prop_sway_speed := Vector3.ZERO
var _last_look := Vector2.INF

var arm: Arm
var _muscle: MuscleArm
@onready var held: DartView = $HeldDart
var _viewport: SubViewport
var _camera: Camera3D
var _screen: Sprite2D
## 방의 등을 손 세계로 옮기는 부품(hand_light.gd) — 1인칭 팔과 남이 보는 내 팔이 같은 색이 된다.
var _light: HandLight
var _pose: Node3D
var _rig: Skeleton3D
var _chain: ArmIK.Chain
var _upper_length: float
var _fore_length: float
## 어깨 관절 자리(모델 자기 좌표, 배율 전). 어깨를 매 프레임 옮길 때 모델을 이만큼 맞춰 민다.
var _joint_model: Vector3
## 마지막 자세의 손목 꺾임 [손바닥·손등 굽힘, 엄지·새끼 옆 꺾임](도) — 시험·조정용(fp_arm_ik.wrist_angles).
var last_wrist: Vector2 = Vector2.ZERO
var _large: bool = false
var _last_key: Array = []
## 불꽃 · 회오리 · 드릴 · 다이너마이트처럼 가만히 있어도 움직이는 다트를 들었는가(그동안은 쉬지 않고 그린다).
## [2026-12-20 피드백] 다이너마이트가 빠져 있어, 한 번 터진 뒤 다시 붙은 다이너마이트가 내 손에 그려지지 않았다(숫자만 셌다).
var _moving_dart: bool = false
## 뼈를 바꾼 프레임에는 스킨이 다음 프레임에야 따라온다 → 바뀐 뒤 몇 프레임 더 그린다.
var _settle: int = 0


## seat = 자리(다트 깃 색) · shirt = 꾸미기 옷 색 번호 · character = 꾸미기 캐릭터 번호(character_looks.gd IDS).
## 처음 한 번 팔 세계·화면을 만들고, 자리·캐릭터가 바뀌면 팔만 새로 만든다(피부·소매·손가락 모양이 캐릭터 메시에서 나온다).
func equip(seat: int, shirt: int, character: int = 0) -> void:
	if _viewport == null:
		_viewport = ARM_VIEW.instantiate() as SubViewport
		add_child(_viewport)
		_pose = _viewport.get_node("Pose")
		_camera = _viewport.get_node("Camera")
		var eye: Camera3D = _eye()
		if eye != null:
			_camera.fov = eye.fov
		_light = HandLight.new(_viewport, _camera)
		held.reparent(_pose, false)
		held.set_flight_scale(HELD_FLIGHT_SCALE)
		_screen = Sprite2D.new()
		_screen.centered = false
		_screen.texture = _viewport.get_texture()
		add_child(_screen)
		get_viewport().size_changed.connect(_resize)
		visibility_changed.connect(_sync_visibility)
		_resize()
		_sync_visibility()
	# 무늬 옷(outfit_shirts.gd)은 소맷단 조각 색도 달라서 한 색 옷과 달리 팔을 새로 만든다.
	var pattern: bool = arm != null and arm.shirt != shirt and maxi(arm.shirt, shirt) >= PlayerOutfit.Shirts.FIRST
	if arm == null or arm.seat != seat or arm.character != character or pattern:
		_build_arm(seat, shirt, character)
	arm.set_shirt(shirt)
	held.paint(PlayerLook.COLORS[seat])
	_warm()


## 방의 등이 새로 생겼다(game.gd refresh_lights).
func light_from(lights: Array[Light3D], world: WorldEnvironment) -> void:
	if _light != null:
		_light.collect(lights, world)
		_light.follow(_eye(), 0.0)
		_warm()


## 손이 안 보여도 한 번 그려 둔다. 방에 들어오는 동안 해 두지 않으면 첫 차례에 손이 처음 그려지는 순간 40~50ms 멈춘다(2026-12-24 실측).
func _warm() -> void:
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## 손이 보이는 동안 매 프레임: 내가 선 자리의 빛을 손에 옮긴다(game.gd _animate_hand).
func follow_light(eye: Camera3D, delta: float) -> void:
	if _light != null and _light.follow(eye, delta):
		_redraw()


## 정전 불이 지지직 켜지거나 꺼진 순간(game.gd flash_lights): 손도 같은 프레임에 밝아지고, 밝은 동안은 흰 선 대신 원래 모습이다.
func flash(lit: bool, eye: Camera3D) -> void:
	_outline.flash(lit)
	if _light != null:
		_light.snap(eye)
	_redraw()


## 꾸미기 방에서 나오거나 방장 "looks" 이벤트로 차림이 바뀌었을 때(game.gd). 옷 색만 바뀌면 소매만 다시 칠한다.
func set_look(shirt: int, character: int) -> void:
	if arm == null: return
	equip(arm.seat, shirt, character)


## 걸린 카드에 맞춰 손에 든 다트의 겉모습을 바꾼다(game.gd _animate_hand 가 매 프레임 부른다 — 바뀔 때만 다시 만든다).
func wear_dart(looks: Dictionary) -> void:
	if looks == held._look:
		return
	held.wear(looks)
	_cover_outline()
	_last_key = []
	_moving_dart = looks.has("power") or looks.has("wind") or looks.has("pierce") or looks.has("heavy") or looks.has("dynamite")


## 팔(승인 모델 오른팔 + 캐릭터 메시)을 새로 만들어 팔 세계에 놓는다. 예전 팔은 지운다.
func _build_arm(seat: int, shirt: int, character: int) -> void:
	if arm != null:
		_pose.remove_child(arm)
		arm.queue_free()
	arm = Arm.new()
	arm.seat = seat
	arm.shirt = shirt
	arm.character = character
	arm.ik_driven = true
	_pose.add_child(arm)
	_rig = arm.skeleton()
	_muscle = MuscleArm.new(arm, _rig, true)
	_chain = null
	# [2026-11-29] 스킨드 메시의 화면 밖 판정 상자는 쉬는 자세(A 자세) 기준이라, 겨누기 자세에서는
	# 손이 화면 안에 있어도 "밖"으로 보고 안 그렸다(다트만 떠 보이는 프레임). 팔 세계는 팔 하나뿐이니 판정을 넉넉히 끈다.
	for mesh: Node in arm.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).extra_cull_margin = CULL_MARGIN
	if _rig != null:
		_chain = ArmIK.chain(_rig)
		_place_model()
	_last_key = []
	animate(0.0, 0.0, 0.0, 0.0, true, _large, 1.0, Vector2.ZERO)


## 모델을 arm_scale 로 두고 어깨 관절이 shoulder 에 오게 옮긴다.
func _place_model() -> void:
	var model: Node3D = arm.body_model()
	model.transform = Transform3D(Basis.from_scale(Vector3.ONE * arm_scale), Vector3.ZERO)
	_upper_length = _chain.upper_length * arm_scale
	_fore_length = _chain.fore_length * arm_scale
	var joint: Vector3 = _rig.get_bone_global_pose(_chain.upper).origin
	var skeleton_to_model: Transform3D = model.transform.affine_inverse() * _rig.global_transform
	_joint_model = skeleton_to_model * joint
	_move_shoulder(shoulder)


## 어깨 관절이 at(팔 세계 좌표)에 오게 모델을 민다. 팔 뼈 회전만 바꾸므로 어깨는 모델과 같이 움직인다.
func _move_shoulder(at: Vector3) -> void:
	var model: Node3D = arm.body_model()
	model.position = at - model.basis * _joint_model


func _resize() -> void:
	var screen_size: Vector2 = get_viewport().get_visible_rect().size
	var pixels: Vector2 = get_viewport().get_texture().get_size()
	_viewport.size = Vector2i(pixels.ceil()).max(Vector2i.ONE)
	_screen.position = Vector2.ZERO
	_screen.scale = screen_size / Vector2(_viewport.size)
	_redraw()


func _sync_visibility() -> void:
	_screen.visible = is_visible_in_tree()
	if _screen.visible:
		_redraw()
	else:
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _eye() -> Camera3D:
	return get_parent() as Camera3D


func _redraw() -> void:
	if _screen != null and _screen.visible:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func set_shirt(index: int) -> void:
	if arm == null or arm.shirt == index: return
	arm.set_shirt(index)
	_redraw()


## game.gd _animate_hand 가 매 프레임 부른다. pull = 당긴 정도 · kick = 놓은 뒤 1 → 0 · released = 놓을 때 당긴 정도
## reload = 다음 다트가 있는가 · large = 크기 카드 · motion = 움직임 크기 · tremble = 다 당겼을 때 떨림(화면 이동)
## carry = 들고 다니기 자세 0~1 · bob = 걸을 때 손 들썩임(2026-12-04 요청 ⑥ — 둘 다 game.gd 가 계산한다)
func animate(_delta: float, pull: float, kick: float, released: float, reload: bool,
		large: bool, motion: float, tremble: Vector2, carry: float = 0.0, bob: Vector3 = Vector3.ZERO) -> void:
	if _rig == null or _chain == null or not _chain.valid():
		return
	# 힘 증가 카드: 팔 살만 부풀린다(손 · 다트 자리는 그대로라 자세는 다시 풀지 않는다).
	if _muscle != null and _muscle.flex(1.0 if held._look.has("power") else 0.0, _delta, Preferences.reduced_motion):
		_redraw()
	var p := Motion.at(pull, kick, released, reload, motion)
	p.carry = clampf(carry, 0.0, 1.0)
	p.bob = bob
	# 다 당긴 손의 미세 떨림은 화면 이동만 바꾼다(정지한 팔을 다시 그리지 않는다).
	_screen.position = tremble * get_viewport().get_visible_rect().size.y / 923.0
	# 걷는 동안·자세가 바뀌는 동안에는 키가 매 프레임 달라져 다시 그린다(멈춰 서면 예전처럼 그리기를 쉰다).
	var key: Array = [p.back, p.reach, p.drop, p.snap, p.open, p.aim, p.holding, large, snappedf(p.carry, 0.002), p.bob.snapped(Vector3.ONE * 0.0002)]
	if key == _last_key:
		if _settle > 0 or (_moving_dart and held.visible):
			_settle = maxi(0, _settle - 1)
			_redraw()
		return
	_last_key = key
	_settle = 2
	# 카드를 들면 손 모양은 작은 다트와 같고 카드만 손가락 사이에 끼운다.
	_large = large and not held.holds_card()
	_drop_prop()
	_pose_arm(p)
	arm.set_fingers(p.open, _large)
	held.visible = p.holding
	_redraw()


## 손목이 지금 있을 자리.
## [2026-12-04] 당기기·뻗기는 "지금 기준 자리"(준비 ↔ 들고 다니기를 carry 로 섞은 자리)에서 더하고, 걸음 들썩임을 얹는다.
func _wrist_at(p: Motion.Pose) -> Vector3:
	var base: Vector3 = wrist_aim.lerp(wrist_carry, p.carry)
	var wrist: Vector3 = base + (wrist_back - wrist_aim) * p.back + (wrist_reach - wrist_aim) * p.reach
	return wrist.lerp(wrist_drop, p.drop) + p.bob


## 두 마디 팔: 어깨·손목 자리와 팔꿈치가 튀어나가는 쪽으로 팔꿈치 자리를 구한다.
## 돌려주는 값 = [팔꿈치, 손목(팔이 닿지 않으면 닿는 데까지 당긴 자리), 팔꿈치를 굽히는 축]
func _solve_elbow(target: Vector3) -> Array[Vector3]:
	var to_wrist: Vector3 = target - shoulder
	var along: Vector3 = to_wrist.normalized()
	var reach: float = clampf(to_wrist.length(), absf(_upper_length - _fore_length) + 0.002, (_upper_length + _fore_length) * 0.995)
	var wrist: Vector3 = shoulder + along * reach
	var a: float = (_upper_length * _upper_length - _fore_length * _fore_length + reach * reach) / (2.0 * reach)
	var h: float = sqrt(maxf(0.0, _upper_length * _upper_length - a * a))
	var side: Vector3 = elbow_pole - along * elbow_pole.dot(along)
	if side.length() < 0.0001:
		side = Vector3.DOWN - along * along.y
	side = side.normalized()
	return [shoulder + along * a + side * h, wrist, side.cross(along).normalized()]


## [2026-11-29] 손이 먼저, 팔이 따라온다(1인칭 뷰모델 방식).
##   1) 어깨를 고정해 두 마디 팔을 풀어 "팔이 가고 싶은" 팔꿈치 쪽을 얻는다.
##   2) 그 방향과 다트 겨누기로 손 방향을 정한다(예전과 같다).
##   3) 손목이 사람 손목 한계(fp_arm_ik WRIST_*) 안에서만 꺾이도록 아래팔 방향을 자르고, 팔꿈치를 거기에 둔다.
##   4) 어깨는 화면 밖이라 팔꿈치에서 위팔 길이만큼, 원래 어깨 쪽으로 옮긴다(모델을 민다).
## 예전에는 2) 의 손 방향과 1) 의 팔꿈치를 그대로 써서, 둘이 어긋난 만큼(최대 약 90°)을 손목이 떠안고 살이 접혔다.
func _pose_arm(p: Motion.Pose) -> void:
	var solved: Array[Vector3] = _solve_elbow(_wrist_at(p))
	var wrist: Vector3 = solved[1]
	var toward_elbow: Vector3 = (solved[0] - wrist).normalized()
	var barrel: Transform3D = Grip.card_aim() if held.holds_card() else Grip.barrel(_large)
	# 들고 다닐수록 촉이 과녁 대신 앞쪽 아래(CARRY_POINT)를 본다.
	var aimed: Basis = _aimed_hand(wrist, toward_elbow, barrel, AIM_POINT.lerp(CARRY_POINT, p.carry), card_roll if held.holds_card() else roll_offset)
	var hand: Basis = aimed
	if p.aim < 1.0:
		var follow: Basis = _follow_hand(aimed, toward_elbow, p.snap)
		hand = Basis(aimed.get_rotation_quaternion().slerp(follow.get_rotation_quaternion(), 1.0 - p.aim))
	_place_arm(wrist, hand, toward_elbow, wrist_snap.lerp(wrist_hold, p.aim))
	# 손에 든 다트: 손 뼈 × 쥐는 자리(approved_dart_grip.barrel) — 3인칭 손과 같은 약속.
	if held.holds_card():
		var size: float = DartView.LARGE_CARD if held._look.has("large") else 1.0
		var card: Transform3D = Grip.card(DartView.CARD_SIZE * size / Arm.HAND_SCALE)
		held.transform = Transform3D((hand * card.basis).scaled(Vector3.ONE * size), wrist + hand * (card.origin * Arm.HAND_SCALE)) \
			* Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -held.grip_at()))
		return
	var grip := Transform3D(hand * barrel.basis, wrist + hand * (barrel.origin * Arm.HAND_SCALE))
	var dart: Transform3D = grip * Transform3D(Basis.IDENTITY, -Arm.GRIP_PIVOT)
	held.transform = Arm.held_dart(dart, DartView.LARGE_SIZE if _large else 1.0, held.grip_at())


## 손목 자리·손 방향이 정해지면 팔을 따라오게 한다(다트 손·소품 손 공통 — 2026-11-29 _pose_arm 에서 떼어 냈다, 결과는 같다).
## 손목이 사람 손목 한계 안에서만 꺾이도록 아래팔 방향을 자르고, 팔꿈치를 거기에 둔 뒤 화면 밖 어깨를 위팔 길이만큼 옮긴다.
func _place_arm(wrist: Vector3, hand: Basis, toward_elbow: Vector3, limit: Vector3 = ArmIK.FREE, hand_scale: float = Arm.HAND_SCALE) -> void:
	var forearm: Vector3 = ArmIK.limit_forearm(hand, toward_elbow, _chain.wrist_neutral, Grip.PALM, limit)
	var elbow: Vector3 = wrist + forearm * _fore_length
	var shoulder_now: Vector3 = elbow + (shoulder - elbow).normalized() * _upper_length
	_move_shoulder(shoulder_now)
	last_wrist = ArmIK.wrist_angles(hand, forearm, _chain.wrist_neutral, Grip.PALM)
	# 팔꿈치를 굽히는 축 = 어깨·팔꿈치·손목이 이루는 면의 법선(예전 _solve_elbow 와 같은 방향 약속).
	var along: Vector3 = (wrist - shoulder_now).normalized()
	var side: Vector3 = elbow - shoulder_now - along * (elbow - shoulder_now).dot(along)
	if side.length() < 0.0005:
		side = elbow_pole - along * elbow_pole.dot(along)
	var hinge: Vector3 = side.normalized().cross(along).normalized()
	var to_skeleton: Transform3D = _rig.global_transform.affine_inverse()
	ArmIK.pose(_rig, _chain, to_skeleton * elbow, to_skeleton * wrist, (to_skeleton.basis * hinge).normalized(),
		to_skeleton.basis.orthonormalized() * hand, hand_scale / arm_scale, 1.0)


## 가리키는 1인칭 손(game.gd _animate_hand 가 가리키는 동안 매 프레임 부른다). raise 0 = 화면 밖 → 1 = 다 올림 · bob = 걸음 들썩임.
func point_finger(raise: float, bob: Vector3) -> void:
	if _rig == null or _chain == null or not _chain.valid():
		return
	_drop_prop()
	held.visible = false
	_last_key = []
	var wrist: Vector3 = POINT_DROP.lerp(POINT_WRIST, smoothstep(0.0, 1.0, raise)) + bob
	var finger: Vector3 = wrist.direction_to(POINT_AT)
	var thumb: Vector3 = Vector3.UP.slide(finger).normalized().rotated(finger, -deg_to_rad(POINT_ROLL))
	var solved: Array[Vector3] = _solve_elbow(wrist)
	_place_arm(wrist, Basis(thumb, finger, thumb.cross(finger)) * Grip.PALM.inverse(),
		(solved[0] - solved[1]).normalized(), wrist_hold, POINT_HAND_SCALE)
	arm.point_fingers()
	_redraw()


## 몸을 날릴 때(태클) 앞으로 뻗는 손목 자리와 손가락 방향. raise 0 이면 화면 밖.
const REACH_WRIST := Vector3(0.150, -0.150, -0.480)
const REACH_FINGERS := Vector3(-0.12, 0.30, -1.0)


## [2026-12-20] 태클하는 1인칭 손(game.gd _animate_hand 가 태클하는 동안 매 프레임 부른다): 다트를 감추고 편 손바닥을 앞으로 뻗는다.
## 예전에는 몸을 날려 미끄러지는 내내 다트를 얌전히 쥔 손이 그대로 떠 있었다.
func reach_out(raise: float, bob: Vector3) -> void:
	if _rig == null or _chain == null or not _chain.valid():
		return
	_drop_prop()
	held.visible = false
	_last_key = []
	_screen.position = Vector2.ZERO
	var wrist: Vector3 = POINT_DROP.lerp(REACH_WRIST, raise) + bob
	var finger: Vector3 = REACH_FINGERS.normalized()
	var thumb: Vector3 = Vector3.LEFT.slide(finger).normalized()
	var solved: Array[Vector3] = _solve_elbow(wrist)
	_place_arm(wrist, Basis(thumb, finger, thumb.cross(finger)) * Grip.PALM.inverse(),
		(solved[0] - solved[1]).normalized(), wrist_hold, POINT_HAND_SCALE)
	arm.set_fingers(1.0, false)
	_redraw()


## 손바닥으로 밀기(2026-12-23): 가슴 옆에서 앞으로 뻗는 손목 자리 · 손끝 방향(손바닥은 앞을 본다).
const PALM_WRIST := Vector3(0.200, -0.235, -0.300)
const PALM_REACH := Vector3(0.060, -0.190, -0.560)
const PALM_FINGERS := Vector3(-0.20, 1.0, -0.22)


## 미는 1인칭 손(game.gd _animate_hand 가 미는 동안 매 프레임 부른다). t = 누른 뒤 지난 초. 때는 3인칭 몸짓(card_motion.gd _act_shove)과 같다.
func push_palm(t: float, bob: Vector3) -> void:
	if _rig == null or _chain == null or not _chain.valid():
		return
	_drop_prop()
	held.visible = false
	_last_key = []
	_screen.position = Vector2.ZERO
	var raise: float = smoothstep(-0.03, 0.07, t) * (1.0 - smoothstep(0.42, 0.66, t))
	var out: float = smoothstep(0.04, 0.17, t) * (1.0 - smoothstep(0.34, 0.60, t))
	var wrist: Vector3 = POINT_DROP.lerp(PALM_WRIST.lerp(PALM_REACH, out), raise) + bob
	var finger: Vector3 = PALM_FINGERS.normalized()
	var thumb: Vector3 = Vector3.LEFT.slide(finger).normalized()
	var solved: Array[Vector3] = _solve_elbow(wrist)
	_place_arm(wrist, Basis(thumb, finger, thumb.cross(finger)) * Grip.PALM.inverse(),
		(solved[0] - solved[1]).normalized(), wrist_hold, POINT_HAND_SCALE)
	arm.set_fingers(1.0, false)
	_redraw()


## [요청 ⑤] 소품을 쥔 1인칭 손(game.gd _animate_hand 가 소품을 든 동안 매 프레임 부른다 — 다트 손 animate 대신).
## pose = {"source": 경기 세계 소품 노드(복사해 쓴다), "grasp": 집는 점, "tilt": 기울기, "wide": 큰 쥐기, "weight": 무게감,
##         "drink": CharacterRig.drink_curve 값(x 올리기·y 기울이기), "charge": 던지기 힘(0~1, 안 누르면 0), "look": 시선 각도}
func hold_prop(pose: Dictionary, delta: float) -> void:
	if _rig == null or _chain == null or not _chain.valid():
		return
	var source: Node3D = pose.source
	if _prop == null or _prop_source != source.get_instance_id():
		_drop_prop()
		# 경기 세계 소품을 그대로 복사한다(병 글씨·오락실 색·변형 색까지 같다). 판정·스크립트 없는 겉모습뿐이다.
		_prop = source.duplicate() as Node3D
		_prop_source = source.get_instance_id()
		_pose.add_child(_prop)
		for mesh: Node in _prop.find_children("*", "VisualInstance3D", true, false):
			(mesh as VisualInstance3D).layers = 1
		_cover_outline()
	_prop.visible = true
	held.visible = false
	_last_key = []
	var weight: float = float(pose.get("weight", 0.5))
	var drink: Vector2 = pose.get("drink", Vector2.ZERO)
	var charge: float = maxf(0.0, float(pose.get("charge", 0.0)))
	# 시선 흔들림: 고개를 돌리면 소품이 반대쪽으로 살짝 늦게 따라온다(무거울수록 더 늦고 덜 튄다). 줄인 움직임 설정이면 줄인다.
	var look: Vector2 = pose.get("look", Vector2.ZERO)
	var step: float = clampf(delta, 0.001, 1.0 / 30.0)
	var turn := Vector2.ZERO if not _last_look.is_finite() else Vector2(wrapf(look.x - _last_look.x, -PI, PI), look.y - _last_look.y) / step
	_last_look = look
	var motion: float = 0.3 if Preferences.reduced_motion else 1.0
	var sway_target := Vector3(clampf(turn.x * 0.008, -0.04, 0.04), clampf(-turn.y * 0.008, -0.04, 0.04), 0.0) * lerpf(0.8, 1.4, weight) * motion
	_prop_sway_speed += ((sway_target - _prop_sway) * lerpf(260.0, 120.0, weight) - _prop_sway_speed * lerpf(14.0, 22.0, weight)) * step
	_prop_sway += _prop_sway_speed * step
	# 소품 자세: 기울기 → 마시기(입 앞으로 올라오며 윗부분이 얼굴 쪽으로) → 힘 모으기(뒤로 젖힘).
	var basis: Basis = Basis.from_euler(pose.get("tilt", Vector3.ZERO))
	var carry: Variant = pose.get("fp")
	var at: Vector3 = (carry if carry is Vector3 else prop_carry) + _prop_sway
	if drink.x > 0.0:
		at = at.lerp(prop_mouth, drink.x)
		basis = basis.slerp(Basis(Vector3.RIGHT, drink.x * 0.4 + drink.y * 1.05), drink.x)
	at += prop_windup * charge
	basis = (Basis(Vector3.RIGHT, 0.55 * charge) * Basis(Vector3.FORWARD, -0.25 * charge) * basis).orthonormalized()
	var grasp: Vector3 = pose.get("grasp", Vector3.ZERO)
	_prop.transform = Transform3D(basis * PROP_SCALE, at - basis * (grasp * PROP_SCALE))
	# 손: 엄지 = 소품 축 · 손가락 = 앞쪽 조금 왼쪽 · 손바닥 = 소품 쪽. 손바닥 가운데(쥐는 점)가 집는 점에 오도록 손목을 둔다.
	var thumb: Vector3 = basis.y.normalized()
	var fingers: Vector3 = PROP_FINGERS.slide(thumb).normalized()
	var hand: Basis = Basis(thumb, fingers, thumb.cross(fingers)) * Grip.PALM.inverse()
	if pose.has("bend"):
		# 낚싯대: 마디마다 같은 각으로 휜다.
		for joint: Node in _prop.find_children("Joint*", "Node3D", true, false):
			(joint as Node3D).rotation.x = float(pose.bend)
	var wide: bool = bool(pose.get("wide", false))
	var wrist: Vector3 = at - hand * (Grip.barrel(wide).origin * Arm.HAND_SCALE)
	var solved: Array[Vector3] = _solve_elbow(wrist)
	_place_arm(wrist, hand, (solved[0] - solved[1]).normalized(), wrist_prop.lerp(wrist_sip.lerp(wrist_pour, drink.y), drink.x))
	arm.set_fingers(0.0, wide)
	_redraw()


## 소품 복사본을 치운다(내려놓기·던지기·다트로 돌아갈 때).
func _drop_prop() -> void:
	if _prop != null:
		_prop.queue_free()
		_prop = null
		_prop_source = 0
		_prop_sway = Vector3.ZERO
		_prop_sway_speed = Vector3.ZERO
		_last_look = Vector2.INF


## 다트 깃 쪽 축이 AIM_POINT 반대를 보고(촉이 과녁을 겨눔), 그 축 둘레로는 손목이 덜 꺾이는 쪽 + roll_offset 만큼 돌린 손 방향.
## target = 촉이 향하는 점(기본 AIM_POINT · 들고 다니기면 CARRY_POINT 쪽으로 섞인 점).
func _aimed_hand(wrist: Vector3, toward_elbow: Vector3, barrel: Transform3D, target: Vector3 = AIM_POINT, roll_extra: float = roll_offset) -> Basis:
	var elbow_in_hand: Vector3 = Grip.ELBOW_DIRECTION.normalized()
	var hand := Basis.IDENTITY
	var center: Vector3 = wrist
	for _i in range(3):
		var back: Vector3 = (center - target).normalized()
		var turn := Basis(ArmIK.arc(barrel.basis.z.normalized(), back))
		var roll: float = ArmIK.twist_to(turn * elbow_in_hand, toward_elbow, back)
		hand = Basis(back, roll + deg_to_rad(roll_extra)) * turn
		center = wrist + hand * (barrel.origin * Arm.HAND_SCALE)
	return hand


## 놓은 뒤: 손목을 아래팔과 나란히 펴고, 손바닥이 아래를 보게 아래팔을 돌리고, snap 만큼 앞으로 꺾는다.
func _follow_hand(aimed: Basis, toward_elbow: Vector3, snap: float) -> Basis:
	var straight := Basis(ArmIK.arc((aimed * Grip.ELBOW_DIRECTION).normalized(), toward_elbow)) * aimed
	var palm: Vector3 = straight * Grip.PALM.z
	var turn: float = ArmIK.twist_to(palm, Vector3(-0.3, -1.0, 0.0), toward_elbow) * follow_turn
	straight = Basis(toward_elbow, turn) * straight
	var across: Vector3 = (straight * Grip.PALM.x).normalized()
	return Basis(across, deg_to_rad(snap_angle) * snap) * straight


## [2026-12-19 정전] 1인칭 손 · 다트 · 들고 있는 소품도 방 안 사람들처럼 검은 덩어리에 흰 선으로 보인다.
## 손 세계는 따로 있어 선 판도 여기 카메라에 하나 더 세운다. 선 번호: 팔 1 · 다트와 소품 2.
var _outline := BlackoutOutline.new()


func set_outline(on: bool) -> void:
	if on:
		_outline.begin(_camera)
		_cover_outline()
	else:
		_outline.end()
	_redraw()


func _cover_outline() -> void:
	if not _outline.active:
		return
	_outline.cover(arm, 1)
	_outline.cover(held, 2)
	if _prop != null:
		_outline.cover(_prop, 2)


## 들고 있는 소품의 한 점(노드 이름)을 경기 세계 좌표로. 없으면 INF.
func prop_point(camera: Camera3D, point_name: String) -> Vector3:
	var point: Node3D = _prop.find_child(point_name, true, false) as Node3D if _prop != null else null
	return _to_world(camera, point.global_position) if point != null else Vector3.INF


func _to_world(camera: Camera3D, at: Vector3) -> Vector3:
	var screen: Vector2 = _camera.unproject_position(at) * _screen.scale + _screen.position
	return camera.project_position(screen, maxf(-at.z, camera.near * 2.0))


## 놓는 순간: 손에 든 다트 촉을 경기 세계 좌표로 돌려주고 손에서 숨긴다.
## 팔 카메라와 경기 카메라는 같은 자리·같은 시야각이라 화면 자리와 깊이를 그대로 옮기면 같은 점이다.
func release_start(camera: Camera3D) -> Vector3:
	var world_tip: Vector3 = _to_world(camera, held.global_position)
	held.hide()
	_redraw()
	return world_tip
