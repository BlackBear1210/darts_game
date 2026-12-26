class_name CharacterMotion
extends RefCounted
## 리깅 캐릭터의 몸짓을 정한다(선수·NPC 모두 approved_character.glb). 디자인 담당 소유.
## PlayerView·로비가 쓰는 겉면은 예전 CharacterRig 와 같다: 매 프레임 animate(), 던질 때 play_throw().
##
## 온몸: AnimationPlayer 가 서기·걷기·숙이기·점프·앉기·일어서기 모션을 튼다.
## 팔: Dart_Throw·Card_Hold_L·Cheer·Point_R·Drink_R 자세를 CharacterPoseLayer 가 팔 뼈에만 덮어쓴다.
##     오른팔 우선순위 = 던지기 > 조준 > 마시기 > 만세 > 가리키기. 왼팔 = 만세 > 카드 들기.
## 기본 몸짓은 위치·자세·속도로 만든다. 선택 모션은 방장이 승인한 감정표현 이벤트로 시작한다.
## 모델 정면은 -Z(PlayerView 와 같다). 생성기: character_assets/.../incoming_tripo_20261107/build_game_character.py

enum Posture { STAND, CROUCH, SEAT }
const MotionEmotes = preload("res://art/characters/motion_emotes.gd")
const WalkClip = preload("res://art/characters/walk_clip.gd")
const LegWeights = preload("res://art/characters/leg_weights.gd")
const TackleMotion = preload("res://art/characters/tackle_motion.gd")
const CardMotion = preload("res://art/characters/card_motion.gd")
const RiseMotion = preload("res://art/characters/rise_motion.gd")
const PoseEase = preload("res://art/characters/pose_ease.gd")
const BodyPose = preload("res://art/characters/body_pose.gd")
const BodyFlow = preload("res://art/characters/body_flow.gd")
const LivingMotion = preload("res://art/characters/living_motion.gd")
const FaceMotion = preload("res://art/characters/face_motion.gd")
const EmotePoses = preload("res://art/characters/emote_poses.gd")

const IDLE := "Idle"
const WALK := "Walk"
const CROUCH_IDLE := "Crouch_Idle"
const CROUCH_WALK := "Crouch_Walk"
const JUMP := "Jump_Air"
const SIT := "Sit_Stool"
const SEATED := "Seated_Stool"
const STAND_UP := "Stand_Stool"
const THROW := "Dart_Throw"
const CARD_HOLD := "Card_Hold_L"
const CHEER := "Cheer"
const POINT := "Point_R"
const DRINK := "Drink_R"
const LOOPS: Array[String] = [IDLE, WALK, CROUCH_IDLE, CROUCH_WALK, SEATED, CARD_HOLD]
const LEFT_ARM: PackedStringArray = ["upper_arm.L", "forearm.L", "hand.L", "thumb_01.L", "thumb_02.L", "thumb_03.L",
	"index_01.L", "index_02.L", "index_03.L", "middle_01.L", "middle_02.L", "middle_03.L",
	"ring_01.L", "ring_02.L", "ring_03.L", "pinky_01.L", "pinky_02.L", "pinky_03.L"]
const RIGHT_ARM: PackedStringArray = ["clavicle.R", "upper_arm.R", "forearm.R", "hand.R", "thumb_01.R", "thumb_02.R", "thumb_03.R",
	"index_01.R", "index_02.R", "index_03.R", "middle_01.R", "middle_02.R", "middle_03.R",
	"ring_01.R", "ring_02.R", "ring_03.R", "pinky_01.R", "pinky_02.R", "pinky_03.R"]

## 온몸 모션이 바뀔 때 섞는 시간(초)과, 팔 자세를 따라가는 빠르기.
const BLEND := 0.18
const FOLLOW := 12.0
## 이 비율(지금 속도 / 최고 속도)을 넘으면 걷는다.
const MOVE_THRESHOLD := 0.05
## 앉은 채 춤에서 엉덩이를 묶는 뼈(CharacterPoseLayer.seat_pin). 다리는 seat_legs 가 맡는다.
const SEAT_PIN_BONES: PackedStringArray = ["root", "hips"]
## 앉은 채 춤으로 바뀌는 빠르기.
const SEAT_PIN_RATE := 10.0
## 걷기 재생 배속 = 속도 비율 × WALK_RATE(MIN~MAX 사이). 최고 속도 3.8m/s 에서 한 걸음 주기 0.4초.
const WALK_RATE := 3.0
const WALK_RATE_MIN := 0.7
const WALK_RATE_MAX := 2.0
## 승인 캐릭터의 걷기(art/characters/walk_clip.gd, 2026-12-02): 배속 = 이동 빠르기 ÷ 클립의 미끄러지지 않는 빠르기.
## speed_ratio 는 "이동 빠르기 ÷ 최고 속도(TOP_SPEED)"다(PlayerView.SPEED · pub_service.PLAYER_TOP_SPEED 와 같은 값).
const TOP_SPEED := 3.8
const CLEAN_WALK_RATE_MIN := 0.5
const CLEAN_WALK_RATE_MAX := 3.0
## 숙여 걷기(Crouch_Walk)의 미끄러지지 않는 빠르기(m/s, 디딘 발이 뒤로 가는 빠르기를 잰 값)와 배속 한계.
## 예전에는 서서 걷는 식을 그대로 써서 발이 몸 속도의 115% 만큼 미끄러졌다. 한계를 넘기면 발이 종종거린다.
const CROUCH_STRIDE := 0.74
const CROUCH_RATE_MAX := 2.4
## 뒤로 걷기: 이동 방향의 뒤쪽 성분이 이보다 크면 걷기를 거꾸로 튼다(되돌아올 때는 EXIT 아래로 — 경계에서 깜빡이지 않게).
const BACK_ENTER := 0.4
const BACK_EXIT := 0.2
## 옆걸음: 하체(골반)를 이동 방향으로 최대 이만큼 돌린다. 윗몸·머리는 CharacterPoseLayer 가 시선 쪽으로 되돌린다.
const HIP_TWIST_MAX := PI / 2.0
## 뛸 때는 골반을 이만큼만 돌리고 나머지는 발이 지나는 길을 돌린다(living_motion.gd) → 허리가 덜 비틀린다.
const HIP_TWIST_RUN := 0.90
const HIP_TWIST_RATE := 10.0
## 숙이면 허벅지가 배 앞까지 올라와 많이 돌리면 팔과 부딪힌다 → 조금만 돌린다.
const CROUCH_TWIST_MAX := 0.8
## Dart_Throw 시각(초, 30fps). 겨누기 = 27프레임, 뒤로 당긴 뒤 휘두름 시작 = 34프레임, 팔로스루 끝 = 60프레임.
## 게임은 던지는 순간 다트를 띄우므로 34프레임부터 빠르게 틀어 39프레임(놓는 순간)을 0.1초 안에 맞춘다.
const AIM_TIME := 0.9
const AIM_RATE := 1.8
## [2026-12-04 요청 ⑥ 다트 들고 다니기 · 충전 · 취소 — 모든 캐릭터 공통, 다른 사람 화면에도 보인다(페이크 모션)]
## Dart_Throw 클립을 시각별로 찍어 보니(실험실 clip_peek): 0.3초 = 아래팔을 허리 높이로 앞으로 내밀어 다트를 쥔 자세,
## 0.9초 = 얼굴 앞 겨누기(준비), 0.9~1.1초 = 다트를 얼굴 쪽으로 더 당기는 구간, 1.133초부터 던지기(THROW_START).
## → 들고 다니기 = 0.3초에 멈춤 · 준비 = 0.9초 · 충전 = 0.9→1.1초를 당긴 만큼 · 던지기는 예전 그대로 1.133초부터.
const CARRY_TIME := 0.3
const WIND_TIME := 1.1
## 충전 값을 따라가는 빠르기(초당). 당길 때는 빠르게, 취소로 풀 때는 조금 천천히(긴장이 풀리며 돌아오는 느낌).
const CHARGE_FOLLOW := 16.0
const CANCEL_FOLLOW := 6.0
## 들고 다닐 때 다트 촉 방향(아래로 기울인 각도, 라디안) — 겨눌 때는 시선 각도를 따른다.
const CARRY_PITCH := -0.3
## 큰 다트를 어깨 바깥으로 옮겨 드는 빠르기(1/초).
const HAUL_RATE := 5.0
## 카드가 걸려 조금 커진 다트(DartView.DRESSED_BODY_SIZE)는 이만큼만 옮긴다 — 깃이 뺨에 닿지 않을 만큼.
const HAUL_DRESSED := 0.45
## 카드를 든 손은 더 바깥으로 — 카드가 얼굴을 가리지 않게.
const HAUL_CARD := 0.85
## 겨누는 동안 손목은 눈 옆으로 끌어당기는 IK(reach)가 정한다 → 클립 시각만 바꿔서는 충전이 거의 안 보였다(실험실 비교).
## 다 당기면 손목 목표를 이만큼(모델 기준 m: 위 · 뒤 = 귀 옆) 옮겨 팔꿈치가 들리고 다트가 얼굴 옆으로 젖혀진다.
const CHARGE_REACH := Vector3(0.0, 0.05, 0.13)
const THROW_START := 34.0 / 30.0
const THROW_END := 2.0
const THROW_RATE := 1.6
## Jump_Air 는 높이 이동을 뺀 모션이다(높이는 PlayerView 물리). 발이 떨어지는 10프레임부터 튼다.
## JUMP_RATE 는 공중 시간(약 0.80초, PlayerView.JUMP_SPEED·FALL_GRAVITY) 동안 착지가 예전과 같은
## 29프레임 근처에 오게 맞춘 배속. 2026-11-27 점프를 높여 공중 시간이 0.68 → 0.80초가 되며 0.95 → 0.79
## (안 바꾸면 33프레임까지 흘러 아직 떠 있는데 착지 자세가 먼저 나온다).
const JUMP_TAKEOFF := 10.0 / 30.0
const JUMP_RATE := 0.79
## 착지 자세 프레임(29)과 배속 한계. 2026-11-30 Space 를 짧게 누르면 낮게 뛰게 되며(공중 0.45초) JUMP_RATE 로는
## 땅에 닿을 때 아직 꼭대기 자세(20프레임 근처)라 다리를 편 채 서 버렸다 → 착지까지 남은 시간(land_in)을 알면
## 그 시간에 착지 프레임이 오게 빨리 튼다. 꾹 눌러 최대로 뛰면 계산값이 JUMP_RATE 근처라 예전과 같다.
const JUMP_LAND := 29.0 / 30.0
const JUMP_RATE_MAX := 3.0
## 마시는 동안 고개를 뒤로 젖히는 각도(라디안).
const DRINK_HEAD_BACK := 0.45
## 손 IK 목표: 두 눈 사이에서 오른손목까지(모델 기준 m — 오른쪽 +X, 위 +Y, 앞 -Z). 눈 메시(Eye_L·Eye_R)가 있는 모델만 쓴다.
## 조준은 다트가 오른눈 앞에 오게, 마시기는 컵이 입에 닿게 잡았다(2026-11-16 원본 디자인 몸 기준).
const AIM_REACH := Vector3(0.10, -0.07, -0.12)
const DRINK_REACH := Vector3(0.13, -0.33, -0.20)
## [2026-11-30 요청 "마시는 모션이 코에 들어간다"] 빈손으로 마시는 몸짓(잔이 없는 손님·시가)에서 엄지와 검지가 닿는 점(입에서, 모델 기준 m).
## 예전엔 손목이 입 자리까지 와서 편 손이 코를 뚫었다 → 잔을 쥔 것처럼 손을 오므려 입 오른쪽 앞에서 멈춘다(잔 쥐기와 같은 IK).
const DRINK_PINCH := Vector3(0.045, -0.020, -0.085)
## 던지기에서 손이 얼굴 앞을 떠나는 순간(놓는 39프레임). 그때까지 IK 를 풀어 휘두름이 모션 그대로 나간다.
const THROW_RELEASE := 39.0 / 30.0
const BLINK_EVERY := 3.4
const BLINK_TIME := 0.12
## 왕머리가 커지는 빠르기.
const HEAD_SCALE_RATE := 8.0
## 앉은 다리 자세(CharacterPoseLayer.seat_legs)로 바뀌는 빠르기. 앉는 모션(Sit_Stool)과 비슷하게 0.5초쯤 걸린다.
## [2026-12-20] 몸이 0.42초에 자리로 옮겨 간다(PlayerView STEP_SECONDS) → 다리도 그 안에 접고 편다. 앉고 서는 모션(2초)도 그만큼 빨리 튼다.
## (예전 5.0 · 원래 빠르기: 일어선 자리에서 앉은 자세로 0.6~1초 동안 공중에 떠 있었다.)
const SEAT_LEGS_RATE := 10.0
const SEAT_CLIP_RATE := 4.5
## 카드 앞면이 보는 방향(모델 기준): 든 사람 쪽(+Z)에서 몸 안쪽(+X)과 위로 비스듬히.
## 눈을 곧바로 보게 하면 손이 눈 바로 아래라 부채가 눕는다. 앉거나 걸어도 같은 각도로 세워 둔다.
const CARD_FAN_FACING := Vector3(0.45, 0.55, 0.7)

## 왼손에 카드를 들고 있는지. 켜면 걷거나 앉아도 왼팔은 카드 든 자세를 유지한다.
var holding_cards := false
var standing_at_attention := false
var mug_weight := 0.0
var mug_frame := Transform3D.IDENTITY
var pointing := false
var cheering := false
## [2026-12-04 요청 ⑥] 손에 다트를 들고 다니는가(PlayerView 가 넣는다: 다트 단계 · 남은 다트 · 소품 안 듦).
## 켜져 있으면 오른팔이 허리 높이에서 다트를 쥐고(CARRY_TIME), 손에 다트가 보인다.
var carrying_dart := false
## [2026-12-04 요청 ⑥] 던지기 충전 0~1(PlayerView 가 넣는다 — 방장 스냅샷으로 모든 화면에 온다).
## 0 보다 크면 팔을 들어 얼굴 쪽으로 당기고, 0 으로 돌아오면(우클릭 취소) 준비 자세로 부드럽게 풀린다.
var charge := 0.0
var _charge_shown := 0.0
## 이번 프레임에 서 있는가(앉기·숙이기가 아님) — animate 가 넣고 _carrying 이 읽는다.
var _standing := true
## 마시는 몸짓 진행(0 = 안 마심, 0~1 = 진행). PlayerView 가 매 프레임 넣는다.
var drinking := 0.0
## 윗몸 기울기·머리 꺾기(라디안, 오른쪽 +). 앉아서 엿볼 때 PlayerView 가 넣는다.
var lean := 0.0
var head_tilt := 0.0
## 왕머리 배율. PlayerView 가 넣고 여기서 부드럽게 따라간다.
var head_scale := 1.0
## [2026-12-04 사용자 요청 ⑤] 머리 꼭대기 점(월드). 화면 이름표(ui/name_plates.gd)가 여기에 붙는다.
##   뼈의 "최종" 자세(skeleton_updated — 애니메이션 + 자세 덧칠 + 래그돌이 다 끝난 뒤)에서 읽으므로
##   왕머리 카드(머리 뼈 배율) · 키 카드(몸 배율) · 앉기 · 숙이기 · 쓰러짐 · 엿보기 기울기를 저절로 따라간다.
##   (예전: 이름표가 발밑에서 고정 높이 2.0m — 왕머리면 머리에 파묻히고, 쓰러지거나 앉으면 허공에 떴다.)
## HEAD_TOP_ABOVE = 쉬는 자세에서 머리 뼈 → 머리카락 꼭대기 높이(m). 실측(2026-12-04): 머리 뼈 1.401m · 꼭대기 1.809m.
const HEAD_TOP_ABOVE := 0.41
var head_top := Vector3.ZERO
var head_top_ready := false
## 머리 가운데(월드) — 주문이 닿고 감기는 곳. HEAD_MID_ABOVE = 쉬는 자세에서 머리 뼈 → 얼굴 가운데 높이(m).
const HEAD_MID_ABOVE := 0.19
var head_mid := Vector3.ZERO
var _skeleton: Skeleton3D
var _head_bone := -1
var _head_top_in_bone := Vector3.ZERO
## 착지까지 남은 시간(초). PlayerView 가 물리로 계산해 넣는다 — 모르면(올라가는 중) INF.
var land_in := INF
## 지금 틀고 있는 온몸 모션.
var clip := ""
## 서서 걸을 때 트는 클립(승인 캐릭터 = walk_clip.gd 의 Walk_Tripo, 그 밖 = Walk).
var walk_clip := WALK
## 이동 방향(모델 기준, x = 오른쪽 +, y = 뒤 +). 정면으로 걸으면 (0, −1). PlayerView 가 넣는다(손님 NPC 는 늘 정면).
var move_direction := Vector2(0, -1)
## 선택한 Tripo 모션. 한 번 재생하고 기본 동작으로 돌아간다.
var emote_clip: String = ""
## 선택한 몸짓(emote_poses.gd): 손 흔들기 · 박수 · 웃기 …
var emote := EmotePoses.new()
## 가리키기(MotionEmotes.POINT) 진행: 0 = 안 가리킴 → 1 = 팔을 다 뻗음. 1인칭 손(game.gd)도 이 값을 읽는다.
var point_progress: float = 0.0
## 가리키는 점(월드). PlayerView 가 시선에서 매 프레임 넣는다.
var point_target := Vector3.ZERO
## 팔을 들거나 내리는 데 걸리는 시간(초).
const POINT_MOVE_SECONDS := 0.28
var _point_left: float = 0.0
## [2026-12-12] 태클 몸짓(art/characters/tackle_motion.gd). 겉 값(눕히기·가슴 자리)은 PlayerView 가 읽어 모델 노드에 넣는다.
var tackle: TackleMotion
## [2026-12-19] 카드 몸짓(art/characters/card_motion.gd): 졸림 · 어지러움 · 원샷 … 과 카드를 쓰고 당하는 손짓.
var card: CardMotion
## [2026-12-22] 평소 움직임(art/characters/living_motion.gd): 숨쉬기 · 무게 옮기기 · 버릇 · 걷기와 뛰기 · 점프 · 던질 때 따라가는 몸.
var living: LivingMotion
var _flow: BodyFlow
## 표정(art/characters/face_motion.gd): 눈 깜빡임 · 시선 · 눈썹 · 입.
var face: FaceMotion
var _since_throw := INF
var _faced := NAN
## [2026-12-20] 쓰러졌다 일어나는 몸짓(art/characters/rise_motion.gd).
var rise: RiseMotion
## [2026-12-20] 몸짓이 끊기는 순간 자세를 이어 준다(art/characters/pose_ease.gd). 값 = 이어 주는 시간(초).
var _joiner: PoseEase
## 던지기 시작: 놓는 순간(약 0.1초 뒤) 전에 끝나야 휘두름이 살아 있다.
const EASE_THROW := 0.09
const EASE_GESTURE := 0.20
const EASE_EMOTE := 0.22
var _tackling := false

var _approved_walk_sit: bool = false
var _walk_stride := 0.0
var _walking_back := false
var _hip_yaw := 0.0
## 빈손 마시기 손 무게(0~1).
var _bare_drink: float = 0.0
var _model: Node3D
var _player: AnimationPlayer
var _layer: CharacterPoseLayer
var _card_socket: Node3D
var _card_fan: Node3D
var _eyes: Array[MeshInstance3D] = []
var _pupils: Array[Node3D] = []
var _skin: Material
var _eyes_closed := false
var _seed := 0.0
var _time := 0.0
var _aim_time := 0.0
var _throw_time := -1.0
var _next_blink := 0.0


## model = PlayerLook.character() 로 만든 캐릭터. 트리에 붙인 뒤에 만든다.
func _init(model: Node3D, seed_offset := 0.0) -> void:
	_model = model
	_approved_walk_sit = bool(model.get_meta("approved_walk_sit", false))
	_player = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var rig := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_card_socket = model.find_child("Socket_Card_L", true, false) as Node3D
	# Tripo 얼굴은 눈과 피부가 하나의 텍스처 메시다. 분리된 눈이 있을 때만 기존 깜빡임을 쓴다.
	var head := model.find_child("Head_Base", true, false) as MeshInstance3D
	if head == null:
		head = model.find_child("Body", true, false) as MeshInstance3D
	if head != null and model.find_child("Eye_L", true, false) is MeshInstance3D and model.find_child("Eye_R", true, false) is MeshInstance3D:
		_eyes.assign([model.find_child("Eye_L", true, false), model.find_child("Eye_R", true, false)])
		_pupils.assign([model.find_child("Pupil_L", true, false), model.find_child("Pupil_R", true, false)])
		_skin = head.mesh.surface_get_material(0)
	for name: String in LOOPS:
		_player.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	if _approved_walk_sit and WalkClip.install(_player):
		walk_clip = WalkClip.CLIP
		_walk_stride = WalkClip.stride_speed(_player, 0.82)
		_player.get_animation(walk_clip).loop_mode = Animation.LOOP_LINEAR
	if _approved_walk_sit:
		LegWeights.apply(model)
	for name: String in MotionEmotes.CLIPS:
		if _player.has_animation(name):
			_player.get_animation(name).loop_mode = Animation.LOOP_NONE
	var path := String(_player.get_node(_player.root_node).get_path_to(rig))
	_layer = CharacterPoseLayer.new()
	rig.add_child(_layer)
	_layer.setup(rig, CharacterPoseLayer.Arm.new(rig, LEFT_ARM, path), CharacterPoseLayer.Arm.new(rig, RIGHT_ARM, path))
	if _approved_walk_sit:
		_layer.pose_safety = preload("res://art/characters/character_pose_safety.gd").new(rig,model)
		_layer.prop_grip = preload("res://art/characters/character_prop_grip.gd").new(rig,model)
		_layer.seat_pose = preload("res://art/characters/character_seat_pose.gd").new(rig, _layer.prop_grip)
	tackle = TackleMotion.new(rig)
	_layer.tackle = tackle
	card = CardMotion.new(rig)
	_layer.card = card
	rise = RiseMotion.new(rig)
	_layer.rise = rise
	living = LivingMotion.new(seed_offset)
	face = FaceMotion.new(seed_offset)
	_flow = BodyFlow.new(rig)
	_layer.flow = _flow
	_joiner = PoseEase.new(rig)
	_layer.joiner = _joiner
	_setup_seat_pin(rig, path)
	_setup_reach(rig)
	_setup_head_top(rig)
	# 네 명이 같은 박자로 숨쉬고 깜빡이지 않게 자리마다 시작 시각을 다르게 준다.
	_seed = seed_offset
	_time = seed_offset
	_next_blink = seed_offset + BLINK_EVERY


## 머리 꼭대기 점을 머리 뼈 공간으로 한 번 옮겨 두고, 뼈 최종 자세가 나올 때마다 월드 점을 다시 읽는다.
func _setup_head_top(rig: Skeleton3D) -> void:
	_skeleton = rig
	_head_bone = rig.find_bone("head")
	if _head_bone < 0:
		return
	var rest := rig.get_bone_global_rest(_head_bone)
	_head_top_in_bone = rest.affine_inverse() * (rest.origin + Vector3.UP * HEAD_TOP_ABOVE)
	rig.skeleton_updated.connect(_read_head_top)


## 지금 보이는 머리 배율.
func shown_head_scale() -> float:
	return _layer.head_scale


func _read_head_top() -> void:
	if _skeleton == null or not _skeleton.is_inside_tree():
		return
	var head: Transform3D = _skeleton.global_transform * _skeleton.get_bone_global_pose(_head_bone)
	head_top = head * _head_top_in_bone
	head_mid = head * (_head_top_in_bone * (HEAD_MID_ABOVE / HEAD_TOP_ABOVE))
	head_top_ready = true


## 카드 부채를 왼손에 든다. 위치는 매 프레임 왼손 소켓을 따라가고 방향은 몸 기준으로 고정이다.
func attach_cards(fan: Node3D) -> void:
	_model.add_child(fan)
	fan.basis = Basis.looking_at(-CARD_FAN_FACING, Vector3.UP)
	_card_fan = fan
	if _layer.prop_grip != null: _layer.prop_grip.fan = fan


## 던지기 동작을 재생한다(GameView 가 다트를 띄우는 순간에 부른다).
func play_throw() -> void:
	stop_emote()
	_throw_time = THROW_START
	_since_throw = (THROW_START - THROW_RELEASE) / THROW_RATE


## [2026-12-12] 태클 몸짓을 시작한다(PlayerView.play_tackle). 시각 뜻은 TackleMotion.start 와 같다.
func play_tackle(windup: float, slide: float, hit_at: float, missed: bool) -> void:
	stop_emote()
	_throw_time = -1.0
	tackle.start(windup, slide, hit_at, missed)


func play_emote(index: int) -> bool:
	if index == MotionEmotes.STOP:
		stop_emote()
		return true
	if index == MotionEmotes.POINT:
		stop_emote()
		_point_left = MotionEmotes.POINT_SECONDS
		return true
	if index >= MotionEmotes.FIRST_POSE and index < MotionEmotes.STOP:
		stop_emote()
		emote.play(MotionEmotes.POSES[index - MotionEmotes.FIRST_POSE])
		return true
	if index < 0 or index >= MotionEmotes.CLIPS.size():
		return false
	var name: String = MotionEmotes.CLIPS[index]
	if not _player.has_animation(name):
		return false
	stop_emote()
	_joiner.soften(EASE_EMOTE)
	emote_clip = name
	clip = name
	_player.speed_scale = 1.0
	_player.play(name, BLEND)
	_player.seek(0.0, true)
	return true


func stop_emote() -> void:
	if not emote_clip.is_empty() and _throw_time < 0.0:
		_joiner.soften(EASE_EMOTE)
	emote_clip = ""
	emote.stop()
	_point_left = 0.0


## 춤이든 가리키기든 고른 몸짓을 하고 있는가(팔을 내리는 중은 아니다).
func emoting() -> bool:
	return not emote_clip.is_empty() or emote.active() or _point_left > 0.0


## 지금 하는 춤 · 몸짓의 이름(가리키기는 빈 글자 — 1인칭 그대로다).
func emote_name() -> String:
	return emote_clip if not emote_clip.is_empty() else emote.now


## 애니메이터(온몸 모션 + 팔·머리 몸짓)를 끄거나 켠다(2026-11-15 래그돌: "맞는 순간 애니메이터를 끄고 래그돌을 켠다").
## 끈 동안에는 animate() 를 부르지 않는다. 다시 켜면 다음 animate() 가 지금 자세에 맞는 모션을 처음부터 튼다.
func set_animator_enabled(on: bool) -> void:
	_player.active = on
	_layer.active = on
	if on:
		_joiner.release_shown()
	else:
		_joiner.hold_shown()
	_joiner.forget()
	_layer.forget_arms()
	if on:
		clip = ""
		stop_emote()
		_throw_time = -1.0
	else:
		point_progress = 0.0
		_flow.reset()
		_faced = NAN
		tackle.stop()
		card.stop()
		rise.stop()


## 매 프레임 호출. speed_ratio = 지금 이동 속도 / 최고 속도, look_pitch = 위아래 시선(라디안, 위 +).
func animate(delta: float, speed_ratio: float, posture: Posture, airborne: bool, look_pitch: float, aiming: bool) -> void:
	_time += delta
	rise.advance(delta)
	tackle.advance(delta)
	# 던지기와 태클은 원래 빠른 몸짓이다 → 튐으로 보지 않는다.
	# 대신 시작하는 프레임에 한 번 이어 준다(부른 때가 아니라 자세가 바뀌는 이 프레임이어야 한다). 끝은 _update_right_arm 과 아래에서.
	_joiner.quick = _throw_time >= 0.0 or tackle.active()
	if _throw_time == THROW_START or tackle.active() != _tackling:
		_joiner.soften(EASE_THROW)
	_tackling = tackle.active()
	if tackle.active():
		# 태클 중에는 감정표현·조준이 끼어들지 않는다(팔다리는 TackleMotion 이 덮어쓴다).
		stop_emote()
	# 내 다트 차례에 가리키면 겨누던 팔 대신 가리킨다. 다트를 당기기 시작하면 겨누기가 이겨 아래에서 바로 멈춘다.
	if charge <= 0.0 and (_point_left > 0.0 or point_progress > 0.0):
		aiming = false
	var amount := 1.0 - exp(-FOLLOW * delta)
	# 점프 중에도 다트는 쥐고 있다(팔만 허리 높이에 남는다) — 앉기·숙이기만 뺀다.
	_standing = posture == Posture.STAND
	# 앉아 있어도 모션은 계속된다(엉덩이·다리는 의자에 묶고 윗몸만 춘다). 숙이기·점프·조준·마시기·던지기는 멈춘다.
	if posture == Posture.CROUCH or airborne or aiming or drinking > 0.0 or _throw_time >= 0.0:
		stop_emote()
	_point_left = maxf(0.0, _point_left - delta)
	point_progress = move_toward(point_progress, 1.0 if _point_left > 0.0 else 0.0, delta / POINT_MOVE_SECONDS)
	var pin_target: float = 1.0 if posture == Posture.SEAT and not emote_clip.is_empty() else 0.0
	_layer.seat_pin = lerpf(_layer.seat_pin, pin_target, 1.0 - exp(-SEAT_PIN_RATE * delta))
	_update_walk_direction(delta, speed_ratio, posture, airborne)
	_update_body(speed_ratio, posture, airborne)
	var rest_arms := _approved_walk_sit and standing_at_attention and posture != Posture.SEAT and emote_clip.is_empty()
	_layer.seated_arms = lerpf(_layer.seated_arms, float(rest_arms), amount)
	# 앉아서 놀고 있는 손은 허벅지 위에(character_seat_pose.gd). 만세·가리키기는 오른팔 무게가, 카드는 왼팔 무게가 이긴다.
	var rest_hands: bool = posture == Posture.SEAT and emote_clip.is_empty()
	_layer.seat_hands = lerpf(_layer.seat_hands, float(rest_hands), 1.0 - exp(-SEAT_LEGS_RATE * delta))
	var drink: Vector2 = CharacterRig.drink_curve(drinking)
	if not emote_clip.is_empty():
		_layer.right.follow(_layer.right.pose, 0.0, amount)
		_layer.reach = lerpf(_layer.reach, 0.0, amount)
	else:
		_update_right_arm(delta, amount, aiming, drink.x)
	_update_left_arm(amount)
	_update_card_motion(delta, speed_ratio, posture, airborne, aiming, drink.x)
	if _layer.pose_safety != null:
		_layer.pose_safety.wrist_limit = lerpf(1.13, deg_to_rad(16.0),
			maxf(maxf(_layer.seated_arms, _layer.seat_hands), maxf(_layer.left.weight, _layer.right.weight)))
	var head_pitch: float = 0.0 if not emote_clip.is_empty() else clampf(look_pitch * 0.6, -0.45, 0.5) + drink.y * DRINK_HEAD_BACK
	_layer.look_pitch = lerpf(_layer.look_pitch, head_pitch, amount)
	_layer.lean = lean
	_layer.head_tilt = head_tilt
	# 앉아 있으면 허벅지는 방석 위 수평, 발은 의자 발걸이 위(2026-11-08 — 모션 그대로면 무릎이 방석을 뚫는다).
	# 승인 몸은 character_seat_pose.gd 가 다리·윗몸·손을 놓는다(2026-11-30).
	var seat_leg_target: float = 1.0 if posture == Posture.SEAT else 0.0
	_layer.seat_legs = lerpf(_layer.seat_legs, seat_leg_target, 1.0 - exp(-SEAT_LEGS_RATE * delta))
	# 주문에 걸려 커지는 동안은 크기를 card_motion.gd head_size 가 이미 정했다 → 늦추지 않는다.
	_layer.head_scale = head_scale if card.swelling() else lerpf(_layer.head_scale, head_scale, minf(1.0, delta * HEAD_SCALE_RATE))
	if _layer.prop_grip != null:
		var grip := _layer.prop_grip
		grip.card = _layer.left.weight if holding_cards else lerpf(grip.card,0.0,amount)
		grip.card_arm = 1.0 - card.left_take
		# 손에 보이는 다트: 겨눌 때 + 들고 다닐 때(2026-12-04 요청 ⑥ — 예전에는 겨눌 때만 손에 다트가 나타났다).
		var shows_dart: bool = (aiming or _carrying(aiming, drink.x)) and _throw_time < 0 and mug_weight == 0.0 and not card.empties_hand()
		grip.dart = _layer.right.weight if shows_dart else 0.0
		grip.raised = clampf((_aim_time - CARRY_TIME) / (AIM_TIME - CARRY_TIME), 0.0, 1.0)
		var haul: float = 0.0 if not shows_dart else (HAUL_CARD if grip.projectile != null and grip.projectile.holds_card() else 1.0 if grip.large else (HAUL_DRESSED if grip.projectile != null and grip.projectile.body_size() > 1.0 else 0.0))
		grip.haul = move_toward(grip.haul, haul, delta * HAUL_RATE)
		# 던진 뒤 손가락: 예전엔 다트를 놓는 첫 프레임에 손이 확 펴졌다 → 휘두르며 놓는 순간(THROW_RELEASE)까지 부드럽게 편다.
		grip.opening = 1.0 - smoothstep(THROW_START, THROW_RELEASE, _throw_time) if _throw_time >= 0.0 else 0.0
		# 들고 다닐 때는 촉을 살짝 아래로, 들어 올릴수록(준비 0.9초) 시선 각도를 따른다.
		grip.pitch = lerpf(CARRY_PITCH, look_pitch, clampf(_aim_time / AIM_TIME, 0.0, 1.0)) if _aim_time > CARRY_TIME * 0.5 else CARRY_PITCH
		grip.point = point_progress
		grip.point_target = point_target
		grip.mug = mug_weight
		grip.mug_frame = mug_frame
		grip.fold_fingers(_layer.pose, delta)
		face.advance(delta, _layer.pose, _flow.head_lead)
		grip.show_face(face.weights)
		_bare_drink = 0.0 if mug_weight > 0.0 else lerpf(_bare_drink, drink.x if emote_clip.is_empty() and not aiming else 0.0, amount)
		if _bare_drink > 0.01:
			# 손에 든 것이 없을 때만: 잔이 있다고 치고 입 앞에 손을 둔다.
			var facing: Basis = _model.global_basis.orthonormalized()
			var at: Vector3 = preload("res://art/characters/mug_motion.gd").mouth(self) + _model.global_basis * DRINK_PINCH
			grip.mug = _bare_drink
			grip.mug_frame = Transform3D(facing, at - facing * grip.handle)
			grip.hold_up = Vector3(-0.15, 1.0, 0.12 + 0.35 * drink.y)
			grip.wide = false
			grip.bare = true
		elif grip.bare:
			grip.bare = false
			grip.hold_up = Vector3.UP
	elif is_instance_valid(_card_fan):
		_card_fan.position = _model.to_local(_card_socket.global_position)
	_blink()


## 몸짓 없이 clip_name 자세로 굳힌다(벌칙 원판처럼 움직이지 않는 캐릭터). 트리에 붙인 뒤에 부른다.
static func freeze(model: Node3D, clip_name: String) -> void:
	var player := model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	player.play(clip_name)


## 앉은 자세(Seated_Stool 첫 장면)의 엉덩이 뼈 위치·회전을 꺼내 CharacterPoseLayer 에 넣는다.
func _setup_seat_pin(rig: Skeleton3D, path: String) -> void:
	var seated := _player.get_animation(SEATED)
	var bones := PackedInt32Array()
	var positions: Array[Vector3] = []
	var rotations: Array[Quaternion] = []
	var pin_names := SEAT_PIN_BONES.duplicate()
	if _approved_walk_sit:
		# 앉은 감정표현에서도 승인한 다리 자세를 고정한다.
		pin_names.append_array(PackedStringArray(["thigh.L", "shin.L", "foot.L", "toe.L", "thigh.R", "shin.R", "foot.R", "toe.R"]))
	for bone_name: String in pin_names:
		var bone := rig.find_bone(bone_name)
		var position_track := seated.find_track(NodePath("%s:%s" % [path, bone_name]), Animation.TYPE_POSITION_3D)
		var rotation_track := seated.find_track(NodePath("%s:%s" % [path, bone_name]), Animation.TYPE_ROTATION_3D)
		if bone < 0 or position_track < 0 or rotation_track < 0:
			continue
		bones.append(bone)
		positions.append(seated.position_track_interpolate(position_track, 0.0))
		rotations.append(seated.rotation_track_interpolate(rotation_track, 0.0))
	_layer.set_seat_pin(bones, positions, rotations)


## 눈 메시가 따로 있으면 두 눈 사이(쉬는 자세)를 손 IK 기준점으로 넘긴다.
func _setup_reach(rig: Skeleton3D) -> void:
	var anchors: Dictionary = _model.get_meta("face_anchors", {})
	if anchors.has("eyes"):
		_layer.setup_reach(rig, anchors["eyes"] as Vector3)
		return
	var center := Vector3.ZERO
	for eye_name: String in ["Eye_L", "Eye_R"]:
		var eye := _model.find_child(eye_name, true, false) as MeshInstance3D
		if eye == null:
			return
		center += rig.global_transform.affine_inverse() * eye.global_transform * eye.get_aabb().get_center()
	_layer.setup_reach(rig, center * 0.5)


func _update_body(speed_ratio: float, posture: Posture, airborne: bool) -> void:
	if not emote_clip.is_empty():
		if _player.is_playing():
			_player.speed_scale = 1.0
			return
		stop_emote()
	var moving := speed_ratio > MOVE_THRESHOLD and posture != Posture.SEAT and not airborne
	var next := _next_clip(moving, posture, airborne)
	if next != clip:
		var first := clip.is_empty()
		clip = next
		# 섞는 시간은 재생 배속만큼 짧아진다 → 빨리 트는 모션은 그만큼 길게 넣어야 BLEND 초가 된다.
		_player.play(next, 0.0 if first else BLEND * (SEAT_CLIP_RATE if next == SIT or next == STAND_UP else 1.0))
		if next == JUMP:
			_player.seek(JUMP_TAKEOFF, true)
		elif first:
			_player.seek(fmod(_seed, _player.get_animation(next).length), true)
			# 처음부터 앉아 있던 사람(봇·NPC)은 다리도 바로 앉은 자세다.
			if next == SEATED:
				_layer.seat_legs = 1.0
				_layer.seat_hands = 1.0
	if moving and next == walk_clip and _walk_stride > 0.0:
		var rate := clampf(LivingMotion.cycles(speed_ratio * TOP_SPEED, _walk_stride) * LivingMotion.WALK_CYCLE, CLEAN_WALK_RATE_MIN, CLEAN_WALK_RATE_MAX)
		_player.speed_scale = -rate if _walking_back else rate
	elif moving and next == CROUCH_WALK and _approved_walk_sit:
		var pace := clampf(speed_ratio * TOP_SPEED / CROUCH_STRIDE, CLEAN_WALK_RATE_MIN, CROUCH_RATE_MAX)
		_player.speed_scale = -pace if _walking_back else pace
	elif moving:
		_player.speed_scale = clampf(speed_ratio * WALK_RATE, WALK_RATE_MIN, WALK_RATE_MAX)
	else:
		_player.speed_scale = _jump_rate() if next == JUMP else (SEAT_CLIP_RATE if next == SIT or next == STAND_UP else 1.0)


func _jump_rate() -> float:
	if not is_finite(land_in) or land_in <= 0.0:
		return JUMP_RATE
	return clampf((JUMP_LAND - _player.current_animation_position) / land_in, JUMP_RATE, JUMP_RATE_MAX)


func _next_clip(moving: bool, posture: Posture, airborne: bool) -> String:
	if posture == Posture.SEAT:
		# 처음부터 앉아 있던 사람(봇)은 앉는 동작 없이 시작한다.
		# 앉은 채 춤추고 나서도 앉는 동작을 다시 하지 않는다.
		if clip.is_empty() or clip == SEATED or (clip == SIT and not _player.is_playing()) or MotionEmotes.CLIPS.has(clip):
			return SEATED
		return SIT
	if clip == SIT or clip == SEATED:
		return STAND_UP
	if airborne:
		return JUMP
	if clip == STAND_UP and _player.is_playing() and not moving:
		return STAND_UP
	if posture == Posture.CROUCH:
		return CROUCH_WALK if moving else CROUCH_IDLE
	return walk_clip if moving else IDLE


## 뒤로 걷기(거꾸로 재생)와 옆걸음(하체만 이동 방향으로) — 승인 걷기만. 2026-12-02 사용자 결정(시안 GIF).
## 예전에는 어느 방향이든 앞 걷기를 그대로 틀어 옆으로 갈 때 몸이 옆으로 미끄러지고(발 미끄러짐 103%),
## 뒤로 갈 때는 다리와 몸이 반대로 움직였다(122%).
func _update_walk_direction(delta: float, speed_ratio: float, posture: Posture, airborne: bool) -> void:
	var target := 0.0
	var walking := _walk_stride > 0.0 and speed_ratio > MOVE_THRESHOLD and posture != Posture.SEAT and not airborne and emote_clip.is_empty()
	if walking and move_direction.length() > 0.01:
		var direction := move_direction.normalized()
		if _walking_back and direction.y < BACK_EXIT:
			_walking_back = false
		elif not _walking_back and direction.y > BACK_ENTER:
			_walking_back = true
		var legs: Vector2 = -direction if _walking_back else direction
		# 다리 정면(모델 −Z)을 legs 쪽으로 돌리는 Y 축 각도.
		var most: float = lerpf(HIP_TWIST_MAX, HIP_TWIST_RUN, living.run) if posture == Posture.STAND else CROUCH_TWIST_MAX
		target = clampf(atan2(-legs.x, -legs.y), -most, most)
	else:
		_walking_back = false
	_hip_yaw = lerp_angle(_hip_yaw, target, 1.0 - exp(-HIP_TWIST_RATE * delta))
	_layer.hip_yaw = _hip_yaw


## [2026-12-04 요청 ⑥] 오른팔 시각(_aim_time) 목표: 겨누기 = 준비(0.9초) + 충전만큼 더 당김(→1.1초) ·
## 들고 다니기 = 0.3초(허리 높이) · 그 밖 = 0(팔 내림, 무게도 0 으로 풀린다).
func _arm_goal(aiming: bool, carry: bool) -> float:
	if aiming:
		return AIM_TIME + _charge_shown * (WIND_TIME - AIM_TIME)
	return CARRY_TIME if carry else 0.0


func _update_right_arm(delta: float, amount: float, aiming: bool, drink_lift: float) -> void:
	var arm := _layer.right
	var follow: float = CHARGE_FOLLOW if charge > _charge_shown else CANCEL_FOLLOW
	_charge_shown = lerpf(_charge_shown, charge if aiming else 0.0, 1.0 - exp(-follow * delta))
	var carry: bool = _carrying(aiming, drink_lift)
	_aim_time = move_toward(_aim_time, _arm_goal(aiming, carry), delta * AIM_RATE)
	if _throw_time >= 0.0:
		_layer.cheer.x = 0.0
		_throw_time += delta * THROW_RATE
		if _throw_time < THROW_END:
			arm.pose = arm.sample(_player.get_animation(THROW), _throw_time)
			arm.weight = 1.0
			_layer.reach_offset = Vector3(0.20,-0.13,-0.17) if _approved_walk_sit else AIM_REACH
			_layer.reach = 1.0 - smoothstep(THROW_START, THROW_RELEASE, _throw_time)
			return
		_throw_time = -1.0
		_aim_time = 0.0
		_joiner.soften(EASE_GESTURE)
	var reach_goal := 0.0
	if aiming:
		_layer.reach_offset = (Vector3(0.20,-0.13,-0.17) if _approved_walk_sit else AIM_REACH) + CHARGE_REACH * _charge_shown
		reach_goal = 1.0
	elif drink_lift > 0.0:
		_layer.reach_offset = DRINK_REACH
		reach_goal = drink_lift
	_layer.reach = lerpf(_layer.reach, reach_goal, amount)
	_layer.cheer.x = lerpf(_layer.cheer.x, 1.0 if cheering and not aiming and not carry and drink_lift <= 0.0 else 0.0, amount)
	if aiming or carry:
		arm.follow(arm.sample(_player.get_animation(THROW), _aim_time), 1.0, amount)
	elif drink_lift > 0.0:
		arm.follow(arm.sample(_player.get_animation(DRINK), 0.0), drink_lift, amount)
	elif pointing:
		arm.follow(arm.sample(_player.get_animation(POINT), 0.0), 1.0, amount)
	else:
		arm.follow(arm.pose, 0.0, amount)


## [2026-12-04 요청 ⑥] 다트를 쥐고 다니는 자세를 쓸 때: 서 있고(앉기·숙이기 아님 — 점프 중에는 쥔 채로) 다른 몸짓(마시기·만세·가리키기·
## 차렷·잔 들기)이 없을 때만. 앉아 있을 때는 손이 허벅지 위(character_seat_pose)라 그대로 둔다.
func _carrying(aiming: bool, drink_lift: float) -> bool:
	var free: bool = not aiming and drink_lift <= 0.0 and not cheering and not pointing and point_progress <= 0.0 and mug_weight == 0.0 and not standing_at_attention and not emote.active()
	# 묶인 손에는 다트가 없다(다트를 앞으로 향하게 쥐면 내린 손목이 바깥으로 꺾인다).
	return carrying_dart and free and _standing and not card.held("bind") and not card.empties_hand()


func _update_left_arm(amount: float) -> void:
	var arm := _layer.left
	_layer.cheer.y = lerpf(_layer.cheer.y, 1.0 if cheering and emote_clip.is_empty() else 0.0, amount)
	if holding_cards:
		var hold := _player.get_animation(CARD_HOLD)
		arm.follow(arm.sample(hold, fmod(_time, hold.length)), 1.0, amount)
	else:
		arm.follow(arm.pose, 0.0, amount)


## [2026-12-19] 카드 몸짓에 지금 몸 상태를 알려 주고 한 프레임 돌린다. 춤을 추거나 다른 일을 하는 팔은 건드리지 않는다.
const PALM_FACE := Vector3(0.0, -0.36, -0.93)
const PALM_TIPS := Vector3(-0.10, 0.93, -0.36)
var _palm_out: bool = false
func _update_card_motion(delta: float, speed_ratio: float, posture: Posture, airborne: bool, aiming: bool, drink_lift: float) -> void:
	var dancing: bool = not emote_clip.is_empty()
	card.seated = posture == Posture.SEAT
	card.airborne = airborne
	card.moving = speed_ratio
	# 무효 · 손패 섞기처럼 두 팔을 크게 쓰는 손짓은 겨누는 차례라도 다트를 당기기 전이면 오른팔까지 쓴다.
	var ready_only: bool = aiming and not (card.grand() and charge <= 0.02)
	card.right_busy = dancing or ready_only or pointing or _throw_time >= 0.0 or drink_lift > 0.0 or mug_weight > 0.0 or point_progress > 0.0
	card.left_busy = dancing or holding_cards
	card.holding = holding_cards and not dancing and not cheering
	card.carrying = _carrying(aiming, drink_lift)
	var pose := BodyPose.new()
	_live(delta, pose, speed_ratio, posture, airborne, aiming, drink_lift)
	emote.seated = card.seated
	emote.advance(delta, pose)
	if dancing:
		pose.feel(MotionEmotes.CLIP_MOODS[maxi(MotionEmotes.CLIPS.find(emote_clip), 0)], 1.0)
	card.advance(delta, pose)
	# 손바닥으로 밀기: 손끝을 세우고 손바닥이 앞을 보게 손목을 젖힌다(사람 손목 한계 안).
	if _layer.prop_grip != null and (card.palm > 0.0 or _palm_out):
		_palm_out = card.palm > 0.0
		_layer.prop_grip.tray(0, PALM_FACE, PALM_TIPS, card.palm)
	if emote.active():
		# 카드 쥔 왼손도 몸짓에 쓴다(부채는 손을 따라간다).
		card.left_take = maxf(card.left_take, emote.weight)
	_flow.free = card.free_hands()
	_flow.seated = card.seated
	_flow.airborne = airborne
	_layer.pose = pose


## [2026-12-22] 평소 움직임에 지금 상태를 알려 주고 이번 프레임 자세를 받는다.
func _live(delta: float, pose: BodyPose, speed_ratio: float, posture: Posture, airborne: bool, aiming: bool, drink_lift: float) -> void:
	var dancing: bool = not emote_clip.is_empty()
	living.speed = speed_ratio * TOP_SPEED
	living.direction = move_direction
	living.hip_yaw = _hip_yaw
	living.backward = _walking_back
	living.seated = posture == Posture.SEAT
	living.crouched = posture == Posture.CROUCH
	living.airborne = airborne
	living.walk_time = _player.current_animation_position if clip == walk_clip and _walk_stride > 0.0 and not dancing else -1.0
	living.busy = maxf(maxf(card.weight, emote.weight), 1.0 if dancing or tackle.active() or rise.active() else 0.0)
	living.hands_free = Vector2(float(not card.right_busy and not card.carrying), float(not card.left_busy))
	living.aiming = aiming
	living.charge = _charge_shown
	living.since_throw = _since_throw
	living.cheering = cheering and not aiming and not dancing
	living.point = point_progress
	if point_progress > 0.0:
		living.point_way = (_model.global_transform.affine_inverse() * point_target - Vector3(0.175, 1.21, 0.0)).normalized()
	living.drink = CharacterRig.drink_curve(drinking) if drink_lift > 0.0 else Vector2.ZERO
	living.holding = holding_cards
	living.attention = standing_at_attention
	living.calm = card.calm
	_since_throw += delta
	var facing: float = _model.global_rotation.y
	living.turning = 0.0 if is_nan(_faced) or delta <= 0.0 else lerpf(living.turning, wrapf(facing - _faced, -PI, PI) / delta, 1.0 - exp(-14.0 * delta))
	_faced = facing
	living.advance(delta, pose)


## 눈꺼풀 조각이 없어 감는 동안 흰자를 피부색으로 칠하고 눈동자를 숨긴다.
## 눈을 눌러 납작하게 만들면 뒤의 눈구멍이 검게 드러난다.
func _blink() -> void:
	var closed := _time >= _next_blink and _time < _next_blink + BLINK_TIME
	if _time >= _next_blink + BLINK_TIME:
		_next_blink = _time + BLINK_EVERY + fmod(_time * 7.3, 1.6)
	if closed == _eyes_closed:
		return
	_eyes_closed = closed
	for eye in _eyes:
		eye.material_override = _skin if closed else null
	for pupil in _pupils:
		pupil.visible = not closed
