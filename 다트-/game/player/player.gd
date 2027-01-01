class_name PlayerView
extends CharacterBody3D
## 입력 소유권은 Game에 있고 이 노드는 방장 시뮬레이션과 캐릭터 표현을 소유한다.
## 겉모습(디자인 담당): 리깅 캐릭터(art/player_look.gd) + 모션 재생(art/characters/character_motion.gd).
## 충돌 캡슐·눈높이·속도는 예전 그대로다 → 겉모습을 바꿔도 이동·판정은 바뀌지 않는다.

## 자리 색. 디자인 약속표(PlayerLook) 하나만 보도록 그대로 가져온다.
const COLORS: Array[Color] = PlayerLook.COLORS
const SPEED: float = 3.8
## 이속 카드: 이 배율을 넘으면 미끄러진다 · 미끄러질 때 속도가 바뀌는 빠르기(m/s²) · 봇 배율의 한도(제자리를 지나치거나 차례 안에 못 가지 않게).
const SLIDE_PACE: float = 1.6
## 2026-12-20 피드백 "두 배 더 빠르게"(3배 → 6배): 같은 거리 안에서 서도록 잡아 주는 힘도 올린다.
const SLIDE_GRIP: float = 42.0
const BOT_PACE := Vector2(0.4, 2.0)
## 2026-11-27 사용자 요청 "점프로 투척을 막는 게 의미가 거의 없다": 4.8 → 5.6 (최고 0.96 → 1.31m).
## 2026-12-18 과녁을 10% 키워(맨 위 3.35 → 3.43m) 같은 규칙을 지키려고 5.6 → 5.75 (최고 1.38m).
## 몸 캡슐 꼭대기(body_hit.gd 의 TOP + RADIUS = 2.05m)가 과녁 맨 위(BOARD_CENTER.y + 점수 원 반지름 = 3.43m)에
## 닿는 높이다 → 뛴 사람 머리 위로는 어떤 조준도 지나가지 못한다. 예전 0.96m 로는 과녁 가까이 서서
## 위쪽을 노린 발(필요 1.22m)이 그대로 넘어갔다. 투척선 앞(z −5.2 안쪽)은 서 있어도 거의 다 막혀
## 점프가 쓸 만해지는 자리는 과녁 쪽으로 더 들어간 곳이다.
const JUMP_SPEED: float = 5.75
## 올라갈 때 중력. JUMP_SPEED 와 함께 높이 1.38m · 오르기 0.48초를 만든다(60Hz 실측).
const GRAVITY: float = 12.0
## 꼭대기를 지나 내려올 때 중력(2026-11-26 사용자 요청 — 둥둥 뜨는 느낌을 뺀다).
## 오르기는 그대로라 머리 위 다트를 막는 꼭대기 구간이 거의 줄지 않고, 내려오기만 0.42 → 0.30초로 빨라진다(공중 0.80 → 0.68초).
## 2026-11-27 점프를 높인 뒤 내려오기 0.32초 · 공중 0.80초 — 떨어지는 빠르기는 그대로다.
const FALL_GRAVITY: float = 26.0
## 점프 높이 = Space 를 누른 시간(2026-11-30 사용자 요청 "살짝 누르면 낮은 점프, 길게 누르면 최대 점프").
## 누르는 순간 바로 뛰고(막기 반응은 그대로), 올라가는 도중 떼면 그때부터 내려올 때 중력(FALL_GRAVITY)이라 곧 꼭대기를 찍는다.
## 탁 치면 약 0.65m, 꼭대기까지(약 0.47초) 누르고 있으면 최대 1.31m — 그 사이는 누른 만큼. 한 번 떼면 다시 눌러도 더 오르지 않는다.
## 조작에 "jump_held" 가 없으면(봇·막는 봇·놀리는 봇) 누르고 있는 것으로 본다 → 늘 최대 높이(_jump_cut).
const EYE_HEIGHT: float = 1.55
## 머리가 목에 붙은 높이(m). 왕머리는 여기서부터 커지므로 눈도 그만큼 올라간다(eye_position).
const HEAD_JOINT: float = 1.40
## 앉은 눈높이(m). 스툴 위에 앉은 캐릭터의 눈(character_factory.gd 의 눈 높이 1.34m)과 같게 맞춘다.
## 2026-10-31: 예전 0.95m 는 테이블 윗면(0.85m)보다 10cm 높을 뿐이라 매트 위 카드가 거의 안 보였다(사용자 피드백).
const SEATED_EYE_HEIGHT: float = 1.34
## 엿보기(레인보우 식스 시즈의 Q·E 기울이기처럼, 앉아서 A·D — 2026-10-31 사용자 요청).
## 스툴 위 골반(CharacterRig.HIP_HEIGHT)을 축으로 윗몸을 옆으로 기울이고 엉덩이도 조금 미끄러진다.
## PEEK_ANGLE = 최대 기울기(라디안, 약 24도), PEEK_SLIDE = 엉덩이가 옆으로 가는 거리(m).
## 둘을 합치면 눈이 옆으로 약 0.4m 나가 옆자리 매트의 카드 쪽으로 머리가 들어간다.
const PEEK_ANGLE: float = 0.42
const PEEK_SLIDE: float = 0.1
## 기울이는 빠르기(초당 seat_lean 변화량). 5 = 0.2초 만에 끝까지 기운다.
const PEEK_SPEED: float = 5.0
## 화면이 몸을 따라 기우는 비율(1 = 몸과 같은 각도). 끝까지 같이 기울면 어지러워서 절반 정도만.
const PEEK_ROLL_RATIO: float = 0.55
## 엿볼 때 머리를 몸보다 조금 더 꺾는 각도(라디안). 다른 사람 화면에서 "훔쳐보는" 몸짓이 잘 보이게.
const PEEK_HEAD_TILT: float = 0.2
## 이 정도(0~1) 넘게 기울면 이름표에 "엿보는 중"이 붙는다. game/table/seat_cards.gd 의 PEEK_REVEAL 과 같은 값.
const PEEK_TAG: float = 0.6
## 앉아 있을 때 몸(모델)이 의자 정면에서 돌 수 있는 한계(라디안, 약 55도). 2026-11-08 사용자 지적
## "의자에 등받이가 있는데 왜 등받이를 뚫고 캐릭터들이 뒤를 돌아보는가": 앉은 사람의 몸이 시선(yaw)을 360도 따라 돌았다.
## → 보이는 몸만 이 각도까지 돌고, 1인칭 시선(rotation.y)·엿보기 계산은 그대로다(다른 화면에서만 몸이 덜 돈다).
const SEATED_TURN_LIMIT: float = 0.96
## 가리키는 점까지의 거리(m): 눈에서 시선 방향으로 이만큼 앞을 검지가 향한다(대개 맞은편 사람·과녁 거리).
const POINT_DISTANCE: float = 4.0
## 마시는 중 고개를 젖히는 각도(라디안, 약 17도). 1인칭 카메라(GameView)와 병 위치(LoungeWorld)가 같이 쓴다.
const DRINK_LOOK_UP: float = 0.3
## 머리 위 이름표 높이(m). 캐릭터 키(약 1.6~1.75m) 바로 위. 앉거나 숙이면 LOW_LABEL_RATIO 만큼 내린다.
const LABEL_HEIGHT: float = 2.0
const LOW_LABEL_RATIO: float = 0.72
## [2026-12-04] 화면 이름표: 머리 꼭대기에서 띄우는 높이(m) · 모자별 더 띄울 높이(m, 꾸미기 모자 번호 → 높이).
##   번호 = art/characters/player_outfit.gd 모자 목록(1 중절모 · 4 실크햇 · 6 왕관 · 7 파티 고깔 · 8 요리사 모자 · 9 카우보이 ·
##   11 토끼 귀 · 12 천사 고리). 목록에 없는 모자(야구 모자 · 비니 · 밀짚 · 고양이 귀)는 0.04.
const NAME_GAP: float = 0.17
const HAT_EXTRA := {0: 0.0, 1: 0.12, 4: 0.24, 6: 0.12, 7: 0.24, 8: 0.26, 9: 0.12, 11: 0.22, 12: 0.16}
## 머리 위 이름표 글자 크기(2026-11-15 "머리 위에 작게 닉네임과 마이크 표시"): 예전 32 → 작게. 점수는 왼쪽 위 점수판에 있어 뺐다.
const LABEL_FONT: int = 22
const LABEL_PIXEL: float = 0.0026
## 마이크 그림: 이름표 바로 왼쪽(같은 높이). 크기(m/px) · 이름표와의 틈(m) · 말할 때 커지는 비율.
const SPEAKER_HEIGHT: float = LABEL_HEIGHT
const MIC_PIXEL: float = 0.00075
const MIC_GAP: float = 0.06
const SPEAKER_PULSE: float = 0.3
## 이름표 글자 폭의 절반(m). 글자가 바뀔 때 다시 재서 마이크를 그 왼쪽에 붙인다.
var _label_half: float = 0.2
## [2026-11-29 요청 ②] 화면 이름표(ui/name_plates.gd)가 대신 그리는가. 켜지면 예전 3D 글자(Label3D)·마이크 그림은 숨긴다.
## 글자 내용(_label.text)은 그대로 갱신한다 — 시험(test_score_wall "차례")과 화면 없는 서버가 읽는다.
var screen_plate: bool = false
## 마이크 상태(set_mic 이 넣는다): -1 숨김 · 0 조용 · 1 말하는 중 · 2 음소거. 화면 이름표가 읽는다.
var mic_state: int = -1
var mic_level: float = 0.0

var identity: MatchPlayer
var seated: bool = false
var crouched: bool = false
var pitch: float = 0.0
var color: Color
## 지금 이 사람이 조준 중인지. GameView 가 매 프레임 넣고, 몸짓이 오른팔을 든다(모든 화면에서 보인다).
var aiming: bool = false
## [2026-12-04 요청 ⑥ 페이크 모션] 던지기 충전 0~1. 방장 시뮬레이션이 그 사람의 조작("pull")에서 받아
## 스냅샷(to_motion)으로 모두에게 보낸다 → 다른 사람 화면에서도 팔을 당기고, 우클릭 취소면 풀리는 모습이 보인다.
var hand_pull: float = 0.0
## [2026-12-04 요청 ⑥] 손에 다트를 들고 다니는가. GameView 가 매 프레임 넣는다(다트 단계 · 남은 다트 · 소품 안 듦).
var carrying_dart: bool = false
## 지금 이 사람의 차례인가(GameView 가 넣는다).
var on_turn: bool = false
var ready_pose: bool = false
var waiting_at_attention := false
## 봇이 사람을 약 올리는 중(두 팔 번쩍). 싱글 플레이 봇 행동(game/player/bot_social.gd)이 넣는다 — 보이기만.
var taunting: bool = false
## 앉아서 A·D 로 기울인 양(-1 = 왼쪽 끝, +1 = 오른쪽 끝). 방장이 정하고 위치와 함께 모두에게 보낸다.
var seat_lean: float = 0.0
## 화면에 쓰는 기울기. seat_lean 은 초당 20번 오므로 그대로 쓰면 카메라가 계단처럼 튄다 → 매 프레임 부드럽게 따라간다.
var _shown_lean: float = 0.0
## [손님 화면 보간 — 2026-11-26 사용자 "사람들이 막 덜덜덜 떨려"] 자리·각도도 seat_lean 과 같은 문제가 있었다.
## 방장만 simulate 를 돌리고 손님 화면은 스냅샷(GameView.MOTION_INTERVAL = 초당 20번)으로만 사람을 옮긴다 →
## 그대로 꽂으면 144Hz 화면에서 일곱 프레임 멈췄다 한 번 순간이동하기를 되풀이해 모두가 덜덜 떨렸다.
## 받은 자리를 목표로 두고 매 프레임 그쪽으로 좁혀 간다. 방장 화면은 이 경로를 타지 않아(call_remote) 그대로다.
const MOTION_FOLLOW: float = 18.0
## 이보다 멀리 떨어진 스냅샷은 보간하지 않고 바로 붙인다(자리 앉기·쓰러진 뒤 복귀 같은 순간이동).
const MOTION_SNAP: float = 1.5
## 아주 빠른 사람(이속 6배 = 초당 약 23m)은 스냅샷 사이에 1.5m 넘게 움직인다 → 그만큼은 순간이동으로 보지 않는다(초).
const MOTION_SNAP_SECONDS: float = 0.2
## [2026-11-27 사용자 "중간중간 툭툭 끊긴다"] 스냅샷 사이(0.05초)를 보간만으로 메우면 목표가 "멈춰 있는 점"이라
## 매 구간 감속했다가 다음 스냅샷에 튄다 — 일정하게 3.8m/s 로 걷는 사람이 화면에서는 2.0~6.4m/s 로 출렁였다(실측).
## 받은 속도로 목표를 계속 밀어 주어 그 사이를 메운다. 꾸러미가 늦어도 이만큼까지만 밀어 본다 —
## 더 밀면 빗나갔을 때 되돌림이 커진다(그 뒤로는 목표에 멈춰 다음 스냅샷을 기다린다).
const MOTION_LEAD: float = 0.12
var _motion_lead: float = 0.0
## 방장이 보내온 자리·좌우 각도. INF = 아직 스냅샷을 받은 적 없음(방장 화면).
var _motion_to: Vector3 = Vector3.INF
var _motion_yaw: float = 0.0
## 지금 이 사람 차례인가(이름표 꼬리표). GameView 가 스냅샷마다 show_state 로 넣는다.
var _throwing_turn: bool = false
## 이 몸은 내 화면에서 직접 예측해 움직인다(손님의 내 캐릭터 — GameView._predict_local).
## [2026-11-26 사용자 "그냥 걸어다니는데 밀리는 느낌"] 예측과 보간이 둘 다 자리를 쓰면 매 프레임
## 앞으로 밀고 뒤로 당기는 줄다리기가 된다 → 걸음이 밀리고, 춤 카메라(Emotes)는 그 떨림을 그대로 비춘다.
var predicted: bool = false
## 이름표에 "엿보는 중"을 붙였는지(SeatCards.PEEK_REVEAL 만큼 기울면 켠다).
var _peek_tagged: bool = false
## 마시는 몸짓 진행(0 = 안 마심, 0~1 = 병을 입에 대고 기울이는 중). LoungeWorld 가 매 프레임 넣는다(보이기만).
var drink_pose: float = 0.0
## 맞아서 밀려나는 속도(방장 시뮬레이션에서만 쓰고 위치로 모두에게 반영된다). 매 프레임 줄어든다.
var knockback: Vector3 = Vector3.ZERO
## 걸어서 나는 속도(이속 증가로 미끄러지는 동안만 조작보다 늦게 바뀐다).
var _glide: Vector3 = Vector3.ZERO
## 이번 점프에서 Space 를 뗐다 → 남은 오르기도 FALL_GRAVITY(낮은 점프). 다시 뛸 때 지운다.
var _jump_cut: bool = false
## 가챠 "왕머리" 같은 장난 효과(보이기만). LoungeWorld 가 매 프레임 넣는다.
var head_scale: float = 1.0
## 왕머리로 올라간 눈높이(m). 머리가 커지는 동안 카메라가 튀지 않게 천천히 따라간다.
var _eye_lift: float = 0.0
## 지금 카드 손짓의 상대(가로채기 · 소매치기). 그쪽으로 몸을 돌리고 팔을 뻗는다.
var _card_partner: PlayerView
## 카드 키 변화(2026-11-21): 지금 보이는 몸 배율(경기 상태 card_effects.body_scale 로 부드럽게 따라간다).
## 겉모습·눈높이·이름표만 바뀐다. 충돌 캡슐·몸으로 막기 판정은 그대로(작아져도 막는 판정이 쉬워지지 않게).
var body_scale: float = 1.0
## [쓰러지기 — 2026-11-15] 다트 두 번 · NPC 반격 · 싸대기에 맞으면 애니메이터를 끄고 래그돌(줄 끊긴 인형)을 켠다.
## 모든 화면이 GameView 의 "player_fall" 이벤트를 받고 각자 물리로 쓰러뜨린다(보이기만 — 위치는 방장 몸이 정한다).
const Preferences = preload("res://ui/player_preferences.gd")
const Ragdoll = preload("res://art/characters/ragdoll.gd")
## 쓰러져 있는 시간(초). 이 시간이 지나면 일어난다(애니메이션으로 섞여 돌아온다). 방장은 그동안 조작을 막는다.
const FALL_SECONDS: float = 3.2
## [2026-12-20] 그 가운데 마지막 RISE_SECONDS 는 쓰러진 자리에서 일어나는 몸짓(art/characters/rise_motion.gd)이다.
## 앞 RISE_BLEND 초 동안 누운 자세가 쪼그린 자세로 섞이고, 나머지 동안 다리로 밀고 일어선다.
const RISE_SECONDS: float = 1.15
## [2026-12-20] 지뢰를 밟아 천장까지 날아갔을 때 쓰러져 있는 시간(초): 솟구쳐 천장에 붙었다 떨어지는 데 2초쯤 더 걸린다.
const LAUNCH_SECONDS: float = 4.4
const RISE_BLEND: float = 0.56
var fallen: bool = false
## 쓰러진 끝에 일어나는 중인가(fallen 도 아직 true — 조작 · 카메라 · 카드 겨누기는 다 일어선 뒤에 돌아온다).
var rising: bool = false
## 일어나기 시작할 때 떠난 자리. 손님 화면에서 늦게 온 옛 스냅샷이 몸을 도로 끌고 가지 않게 한다.
var _rise_from := Vector3.INF
## [태클 — 2026-12-04 요청 ⑦ · 2026-12-12 다이빙 태클로 다시] 몸짓은 CharacterMotion.tackle(art/characters/tackle_motion.gd)이 정하고,
## 여기서는 그 겉 값(눕히는 각도 · 가슴 자리)을 모델 노드에 넣는다. 보이기만 — 몸이 미끄러져 가는 것은 방장 넉백.
## 1인칭이면 카메라도 엎드린 머리 자리로 내려간다(tackle_view_offset → GameView). TACKLE_VIEW_FLOOR = 카메라 최저 높이(m).
const TACKLE_VIEW_FLOOR: float = 0.32
var _tackle_placed: bool = false
var _fall_left: float = 0.0
var _ragdoll: Node
## [꾸미기 — 2026-11-15] 모자·안경·콧수염·시가·시계·옷 색(art/characters/player_outfit.gd). 보이기만 한다.
## 값은 방장이 모두에게 보낸다(GameView "looks" 이벤트). dressing = 꾸미기 방에 들어가 있는 중(이름표에 표시).
const PlayerOutfit = preload("res://art/characters/player_outfit.gd")
var look: Dictionary = {}
var dressing: bool = false
var _model: Node3D
## [앉고 설 때 폴짝 — 2026-12-20] 앉기 · 서기는 자리가 한 번에 0.8m 옮겨진다(충돌 · 판정은 그대로 둔다). 보이는 몸과 1인칭 카메라만
## 옛 자리에서 새 자리로 STEP_SECONDS 동안 옮긴다 — 등받이를 뚫지 않게 옆(STEP_SIDE)으로 돌아 살짝 뛴다(STEP_HOP).
const STEP_SECONDS: float = 0.42
const STEP_HOP: float = 0.10
const STEP_SIDE: float = 0.42
## 이보다 멀리 옮겨졌으면 걸어온 것이 아니다(경기 시작 · 강제 집합) → 바로 나타난다.
const STEP_REACH: float = 2.6
var _step_time: float = INF
var _step_from := Vector3.ZERO
var _step_side := Vector3.ZERO
var _step_offset := Vector3.ZERO
## 1인칭 눈: 자리와 함께 눈높이(앉으면 낮아진다)도 이어 준다. _shown_eye = 마지막으로 보인 눈 자리(월드).
var _step_eye: float = 0.0
var _eye_offset := Vector3.ZERO
var _shown_eye := Vector3.INF
var _shown_at := Vector3.INF
var _shown_seated: bool = false
## [몸 돌리기 — 2026-12-20] 보이는 몸의 방향(월드). 봇은 걷는 방향이 한 번에 160~180도 바뀌고, 방장 화면의 손님은 시선이 1초에 20번만 온다
## → 몸은 시선을 TURN_FOLLOW 빠르기로 따라가되 1초에 TURN_SPEED(라디안)보다 빨리 돌지 않는다. 조작 · 판정이 쓰는 rotation.y 는 그대로다.
const TURN_FOLLOW: float = 20.0
const TURN_SPEED: float = 11.0
var _body_yaw: float = INF
var _rig: CharacterMotion
## 카드 효과 소품 · 머리 위 표시(잠 글자 · 별 · 추 · 풍선 …). 화면이 있을 때만 그린다.
const DartDress = preload("res://game/dart/dart_dress.gd")
const CardProps = preload("res://art/characters/card_gear.gd")
var _props: CardProps
## 힘 증가 카드: 던지는 팔 근육을 부풀린다.
const MuscleArm = preload("res://art/characters/muscle_arm.gd")
var _muscle: MuscleArm
var _label: Label3D
var _collision: CollisionShape3D
var _speaker: Sprite3D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 5
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = LABEL_HEIGHT
	_label.font_size = LABEL_FONT
	_label.pixel_size = LABEL_PIXEL
	_label.outline_size = 6
	_label.outline_modulate = Color("122b27")
	add_child(_label)
	_collision = CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.7
	_collision.shape = shape
	_collision.position.y = 0.85
	add_child(_collision)


func configure(player: MatchPlayer, _angle: float = 0.0, _is_local: bool = false, lobby_wait: bool = false) -> void:
	identity = player
	# 자리 뒤에 선 채로 시작한다. 뒷벽에 붙은 자리도 있어 방 안으로 당긴다.
	position = TableView.standing_spot(player.seat)
	color = COLORS[player.seat]
	_dress(player.seat)
	# 캐릭터마다 고유 렌더 레이어. 각 카메라에서 자기 몸만 제외한다(모델의 모든 조각 + 이름표).
	_set_layers(self, 1 << (player.seat + 1))
	if player.is_bot:
		waiting_at_attention = lobby_wait
		seated = not lobby_wait
		if seated:
			position = TableView.seat_spot(player.seat)
		var target := TableView.TABLE_CENTER if lobby_wait else TableView.BOARD_CENTER
		look_at(Vector3(target.x, position.y, target.z))
	show_state(player)


## active_turn = 지금 이 사람 차례인가. 이름표에 "▶ 차례" 를 붙이고 이름을 더 밝게 칠한다
## (2026-11-27 사용자 요청 "누구 차례인지 알기가 쉽지 않다" — 과녁 벽 점수판을 안 보고 있어도 알게).
func show_state(player: MatchPlayer, active_turn: bool = false) -> void:
	identity = player
	_throwing_turn = active_turn
	_refresh_label()


## 이름표: 자리 표식(●▲■◆)을 붙이고 자리 색으로 칠한다(색약이어도 모양으로 구분 — 기획 2-4).
## 엿보는 중이면 "엿보는 중"을 붙인다 → 들여다보이는 옆 사람도 눈치채고 견제할 수 있다(모든 화면).
func _refresh_label() -> void:
	var tags: String = (" · ▶ 차례" if _throwing_turn else "") + (" · 슬로우" if identity.speed_scale < 1.0 else "") + (" · 엿보는 중" if _peek_tagged else "") + (" · 꾸미는 중" if dressing else "")
	_label.text = "%s%s" % [PlayerLook.tag(identity.seat, identity.display_name), tags]
	_label.modulate = COLORS[identity.seat].lightened(0.7 if _throwing_turn else 0.35)
	var font: Font = _label.font if _label.font != null else ThemeDB.fallback_font
	_label_half = font.get_string_size(tr(_label.text), HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT).x * LABEL_PIXEL * 0.5
	_label.visible = not screen_plate


## [요청 ②] 화면 이름표용: 이름 옆 꼬리표(차례 · 슬로우 · 엿보는 중 · 꾸미는 중). 3D 글자와 같은 기준이다.
func plate_tags() -> PackedStringArray:
	var tags := PackedStringArray()
	if identity == null:
		return tags
	if identity.speed_scale < 1.0: tags.append("슬로우")
	if _peek_tagged: tags.append("엿보는 중")
	if dressing: tags.append("꾸미는 중")
	return tags


## [요청 ②] 지금 차례인가(화면 이름표가 금빛 테두리 + 다트 표시로 강조한다).
func is_throwing_turn() -> bool:
	return _throwing_turn


## [요청 ②] 이름표를 띄울 머리 위 점(월드).
## [2026-12-04 사용자 요청 ⑤] "대두 · 키 커짐 · 키 작아짐 카드를 쓰면 판정(몸 크기)에 따라 닉네임 위치도 바뀌어야 한다."
##   → 머리 뼈 최종 자세의 꼭대기(CharacterMotion.head_top)에서 NAME_GAP 만큼 위. 왕머리는 머리 뼈 배율로, 키 카드는 몸 배율로,
##   앉기·숙이기·쓰러짐은 뼈 자리로 저절로 따라간다. 높은 모자(HAT_EXTRA)는 그만큼 더 띄운다(모자도 머리 배율만큼 커진다).
##   뼈를 아직 못 읽었으면(첫 프레임 · 화면 없는 서버) 예전 3D 글자 자리.
func name_anchor() -> Vector3:
	if _rig == null or not _rig.head_top_ready:
		return _label.global_position
	var hat: float = float(HAT_EXTRA.get(int(look.get("hat", 0)), 0.04))
	return _rig.head_top + Vector3.UP * (NAME_GAP + hat * _rig.head_scale) * body_scale


## 몸 · 옷의 메시들(카드로 겨눴을 때 금색 윤곽선, ui/card_aim.gd).
func body_meshes() -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	if _model != null:
		for node in _model.find_children("*", "MeshInstance3D", true, false):
			if (node as MeshInstance3D).is_visible_in_tree(): meshes.append(node)
	return meshes


## [요청 ②] 화면 이름표로 바꾼다(GameView 가 화면이 있을 때 켠다). 3D 글자·마이크 그림을 숨긴다.
func use_screen_plate(on: bool) -> void:
	screen_plate = on
	_label.visible = not on
	if _speaker != null and on: _speaker.visible = false


## 기본 몸짓은 위치·자세·속도로 만들고, 선택 모션은 방장이 승인한 감정표현 이벤트로 시작한다.
func _process(delta: float) -> void:
	_follow_motion(delta)
	_eye_lift = move_toward(_eye_lift, (EYE_HEIGHT - HEAD_JOINT) * (_head_size() - 1.0), delta * 0.7)
	if _rig == null:
		return
	if fallen:
		_process_fallen(delta)
		if fallen and not rising:
			return
	var tackling: bool = _rig.tackle.active()
	var posture := CharacterMotion.Posture.SEAT if seated else (CharacterMotion.Posture.CROUCH if crouched else CharacterMotion.Posture.STAND)
	var ground_speed := Vector2(velocity.x, velocity.z).length() / SPEED if not rising else 0.0
	var airborne := not seated and not rising and position.y > 0.05
	_rig.standing_at_attention = waiting_at_attention
	_rig.cheering = (ready_pose or taunting) and not waiting_at_attention
	_rig.drinking = drink_pose
	if _rig._layer.prop_grip != null and identity != null:
		_rig._layer.prop_grip.large = bool(identity.card_effects.get("large",false))
		# 쇠 추는 이 손목에 더 큰 것이 매달린다(card_props.gd) → 다트에는 달지 않는다.
		var looks: Dictionary = DartDress.held_look(identity)
		looks.erase("heavy")
		_rig._layer.prop_grip.projectile.wear(looks)
	if identity != null:
		_rig.card.effects = identity.card_effects
	_rig.card.calm = Preferences.reduced_motion
	_rig.card.goal = _card_partner.pocket_at(global_position) if is_instance_valid(_card_partner) and _card_partner.visible else Vector3.INF
	_shown_lean = lerpf(_shown_lean, seat_lean if seated else 0.0, 1.0 - exp(-18.0 * delta))
	# 왕머리·엿보기는 시각 표현만 바꾼다. 충돌 캡슐은 움직이지 않는다.
	# 오락실 캡슐 왕머리(head_scale)와 왕머리 카드(card_effects.head_scale) 중 큰 쪽.
	_rig.head_scale = _head_size()
	var want_body: float = _card_value("body_scale")
	if not is_equal_approx(body_scale, want_body):
		body_scale = move_toward(body_scale, want_body, delta * 1.6)
		_label.position.y = LABEL_HEIGHT * (LOW_LABEL_RATIO if crouched else 1.0) * body_scale
	# 엿보기: 윗몸·팔·머리가 함께 기운다(eye_position 과 같은 각도).
	var peek: float = peek_amount()
	_rig.lean = peek * PEEK_ANGLE
	_rig.head_tilt = peek * PEEK_HEAD_TILT
	_advance_step(delta)
	_turn_body(delta)
	_rig.land_in = _landing_in() if airborne else INF
	# 이동 방향(모델 기준) — 뒤로 걸으면 걷기를 거꾸로, 옆으로 걸으면 하체만 그쪽으로(CharacterMotion, 2026-12-02).
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length() > 0.05:
		var local: Vector3 = _model.global_basis.orthonormalized().inverse() * flat
		_rig.move_direction = Vector2(local.x, local.z)
	# [요청 ⑥] 충전 중이면 내 차례가 아니어도(아무 데나 던지기) 팔을 든다. 다트를 쥐고 다니는 자세도 여기서 넘긴다.
	# 태클 중에는 걷기·조준·다트 쥐기를 끈다(미끄러지는 넉백 속도로 걷기 모션이 돌지 않게).
	_rig.charge = 0.0 if tackling else hand_pull
	# 큰 과녁판은 두 손으로 든다 → 그동안 다트는 손에 없다.
	_rig.card.on_turn = on_turn
	_rig.carrying_dart = carrying_dart and not tackling and not rising and not _rig.card.plate_up()
	_rig.point_target = eye_position() + Basis.from_euler(Vector3(pitch, rotation.y, 0.0)) * Vector3.FORWARD * POINT_DISTANCE
	_rig.animate(delta, 0.0 if tackling else ground_speed, posture, airborne and not tackling, pitch, (aiming or hand_pull > 0.0) and not tackling and not rising)
	_place_tackle_body()
	_show_card_effects(delta, tackling)
	# 옆자리 카드가 뒤집힐 만큼 기울었을 때만 이름표에 표시한다(SeatCards 와 같은 기준).
	var tagged: bool = absf(peek) >= PEEK_TAG
	if tagged != _peek_tagged and identity != null:
		_peek_tagged = tagged
		_refresh_label()


## 쓰러져 있는 동안: 애니메이터는 꺼져 있고 래그돌 물리가 뼈를 움직인다. 이름표·스피커는 쓰러진 몸을 따라간다.
func _process_fallen(delta: float) -> void:
	_fall_left -= delta
	var center: Vector3 = fallen_center()
	_label.global_position = center + Vector3.UP * 0.75
	if _speaker != null: _speaker.global_position = center + Vector3.UP * 0.75
	if not rising and _fall_left <= RISE_SECONDS:
		_start_rising(true)
	if _fall_left <= 0.0:
		get_up()


## 쓰러진다. push = 날아가는 방향과 세기(m/s). 이미 쓰러져 있으면 무시한다(겹쳐 맞아도 한 번만).
## hit_height = 맞은 높이(발밑에서 m, 0 = 가슴 1.1m) — 래그돌이 그 근처 조각을 더 세게 민다.
## launch = 지뢰: 온몸이 같은 빠르기로 천장까지 솟구친다(Ragdoll.launch).
func fall(push: Vector3, hit_height: float = 0.0, launch: bool = false) -> void:
	if fallen or _model == null:
		return
	if _ragdoll == null or not is_instance_valid(_ragdoll):
		_ragdoll = Ragdoll.attach(_model)
	if _ragdoll == null:
		return
	fallen = true
	rising = false
	_fall_left = LAUNCH_SECONDS if launch else FALL_SECONDS
	# 태클하다 맞아 쓰러지면 눕혀 둔 모델을 먼저 바로 세운다(래그돌은 모델 자세에서 시작한다).
	_rig.tackle.stop()
	_rig.card.stop()
	_place_tackle_body()
	_model.scale = Vector3.ONE * body_scale
	knockback = Vector3.ZERO
	velocity = Vector3.ZERO
	aiming = false
	# 쓰러진 동안 충돌 캡슐을 끈다: 바닥에 누운 몸 대신 빈 자리에 서 있는 캡슐에 사람·소품이 걸리지 않게.
	_collision.set_deferred("disabled", true)
	# 1) 애니메이터 끄기 → 2) 래그돌 켜기(순서가 반대면 첫 프레임에 애니메이션이 물리 자세를 덮는다).
	_rig.set_animator_enabled(false)
	if _rig._layer.prop_grip != null: _rig._layer.prop_grip.projectile.hide()
	if launch:
		_ragdoll.launch(push, TableView.CEILING_HEIGHT)
	else:
		_ragdoll.start(push, global_position + Vector3.UP * (hit_height if hit_height > 0.0 else 1.1))


## 지뢰에 날아가는 중 어디까지 갔나(Ragdoll.Flight). 날아가는 중이 아니면 0.
func flight_stage() -> int:
	return int(_ragdoll.flight) if fallen and _ragdoll != null and is_instance_valid(_ragdoll) else 0


## 지뢰가 터져 온몸이 새까맣게 탔다. 날아가는 동안에도 보이고, 일어난 뒤 seconds 초 동안 걷힌다.
func char_body(seconds: float) -> void:
	if _rig == null or _props == null:
		return
	_rig.card.char_now(seconds)
	_props.blacken_now()


## 쓰러진 자리에서 일어나기 시작한다. 몸(뿌리)을 쓰러진 골반 밑으로 옮기고, 래그돌이 기억한 월드 자리에서 섞여 일어난다.
## [2026-12-20] 예전에는 fallen 을 먼저 꺼서 쓰러진 자리를 못 읽었다 → 늘 맞기 전 자리로 1.8~2m 끌려가며 일어났다.
## 자리는 방장이 정한다. 손님 화면은 자기 래그돌 자리에서 시작해 방장 자리로 부드럽게 따라간다.
func _start_rising(with_motion: bool) -> void:
	rising = true
	_rise_from = position
	if not seated:
		var center: Vector3 = fallen_center()
		position = TableView.clamp_floor(Vector3(center.x, 0.0, center.z))
		if _motion_to.is_finite():
			_motion_to = position
	_shown_seated = seated
	_shown_at = position
	_body_yaw = rotation.y + (_model.rotation.y if _model != null else 0.0)
	if _ragdoll != null and is_instance_valid(_ragdoll):
		if seated:
			_ragdoll.stop(RISE_SECONDS if with_motion else Ragdoll.GET_UP_BLEND, 0.22)
		else:
			_ragdoll.stop(RISE_BLEND if with_motion else Ragdoll.GET_UP_BLEND)
	_rig.set_animator_enabled(true)
	if with_motion and not seated:
		_rig.rise.start(RISE_SECONDS)


## 다 일어섰다(시간이 되었거나, 경기를 다시 시작할 때 game.gd 가 부른다).
func get_up() -> void:
	if not fallen:
		return
	if not rising:
		_start_rising(false)
	fallen = false
	rising = false
	_rise_from = Vector3.INF
	_collision.set_deferred("disabled", false)
	_label.position = Vector3(0, LABEL_HEIGHT * (LOW_LABEL_RATIO if crouched else 1.0), 0)
	if _speaker != null: _speaker.position = Vector3(0, SPEAKER_HEIGHT, 0)


## [2026-12-21] 경기 마무리 무대(game/match/finale/finale_actor.gd)가 보이는 몸을 빌려 간다. 복사본을 새로 만들지 않으므로
## 옷 입히기로 화면이 멈추지 않는다. 빌려준 동안 이 노드는 몸을 움직이지 않는다 — 자리 · 충돌 · 판정은 그대로 방장 계산이다.
func lend_body() -> void:
	get_up()
	_rig.tackle.stop()
	_place_tackle_body()
	_rig.card.stop()
	_rig.stop_emote()
	_muscle.stop()
	_rig.charge = 0.0
	_rig.drinking = 0.0
	_rig.lean = 0.0
	_rig.head_tilt = 0.0
	_rig.head_scale = 1.0
	_rig.carrying_dart = false
	_rig.cheering = false
	_rig.standing_at_attention = false
	_rig.move_direction = Vector2(0.0, -1.0)
	_model.top_level = true
	set_process(false)


## 감정 말풍선을 붙일 곳. 몸이 무대에 나가 있으면 그 몸을 따라간다.
func bubble_holder() -> Node3D:
	return _model if _model.top_level else self


## 빌려준 몸을 한 프레임 움직인다. 걸려 있던 카드 효과의 소품도 여기서 스르르 걷힌다.
func drive_lent_body(delta: float, pace: float) -> void:
	if fallen:
		return
	_rig.card.effects = identity.card_effects
	_rig.animate(delta, pace, CharacterMotion.Posture.STAND, false, 0.0, false)
	if _props != null:
		_props.advance(delta)


func return_body() -> void:
	get_up()
	_rig.card.director = Callable()
	_rig.card.finisher = Callable()
	_rig.stop_emote()
	_model.top_level = false
	_model.transform = Transform3D(Basis.from_scale(Vector3.ONE * body_scale), Vector3.ZERO)
	_body_yaw = INF
	_shown_at = Vector3.INF
	set_process(true)


## 쓰러진 몸 가운데(골반). 안 쓰러졌으면 허리 높이. 1인칭 카메라가 쓰러진 동안 이곳을 내려다본다.
func fallen_center() -> Vector3:
	if fallen and _ragdoll != null and is_instance_valid(_ragdoll):
		return _ragdoll.center()
	return global_position + Vector3.UP * 0.9


## 앉거나 일어서서 자리가 옮겨졌으면 보이는 몸만 옛 자리에서 폴짝 옮겨 간다(위 STEP_ 설명).
func _advance_step(delta: float) -> void:
	if fallen:
		_step_time = INF
	elif seated != _shown_seated and _shown_at.is_finite() and identity != null:
		var gap: Vector3 = _shown_at - position
		if gap.length() <= STEP_REACH:
			var out: Vector3 = TableView.seat_spot(identity.seat) - TableView.TABLE_CENTER
			out.y = 0.0
			out = out.normalized()
			var side: Vector3 = out.cross(Vector3.UP)
			_step_from = gap
			_step_side = side * (-1.0 if gap.dot(side) < -0.05 else 1.0) * STEP_SIDE * absf(Vector3(gap.x, 0.0, gap.z).normalized().dot(out))
			_step_time = 0.0
			_step_eye = _shown_eye.y - eye_position().y - gap.y if _shown_eye.is_finite() else 0.0
	_shown_seated = seated
	_step_offset = Vector3.ZERO
	_eye_offset = Vector3.ZERO
	if _step_time < STEP_SECONDS:
		var u: float = smoothstep(0.0, 1.0, _step_time / STEP_SECONDS)
		_step_offset = _step_from * (1.0 - u) + (_step_side + Vector3.UP * STEP_HOP) * sin(PI * u)
		_eye_offset = _step_offset + Vector3.UP * _step_eye * (1.0 - u)
		_step_time += delta
	_shown_at = position + _step_offset
	_shown_eye = eye_position() + _eye_offset


## 1인칭 카메라도 같이 옮긴다(GameView 가 eye_position() 에 더한다). 보이기만 — 조준 · 판정은 eye_position() 그대로다.
## 카메라는 이 몸의 _process 보다 먼저 계산된다 → 방금 앉거나 일어선 프레임에는 아직 옛 눈 자리에 둔다(안 그러면 한 프레임 깜빡인다).
func step_view_offset() -> Vector3:
	if not fallen and seated != _shown_seated and _shown_eye.is_finite() and _shown_at.distance_to(position) <= STEP_REACH:
		return _shown_eye - eye_position()
	# 점프 카드에 당해 튕겨 오르면 내 화면도 같이 떠오른다.
	if _rig != null and _rig.card.gesture == "boing":
		return _eye_offset + Vector3.UP * _rig.card.hop * body_scale
	return _eye_offset


## 보이는 몸(Model)을 시선 쪽으로 돌린다. 앉아 있으면 의자 정면(테이블 쪽) ± SEATED_TURN_LIMIT 안에 남는다.
func _turn_body(delta: float) -> void:
	if _model == null:
		return
	var look: float = rotation.y
	if _rig != null and _rig.card.faces_partner() and is_instance_valid(_card_partner):
		var way: Vector3 = _card_partner.global_position - global_position
		look = atan2(-way.x, -way.z)
	var want: float = look
	var in_chair: bool = seated and identity != null
	var chair_yaw: float = 0.0
	if in_chair:
		var to_table: Vector3 = TableView.TABLE_CENTER - TableView.seat_spot(identity.seat)
		# 모델 정면 = -Z. -Z 가 테이블을 보는 yaw.
		chair_yaw = atan2(-to_table.x, -to_table.z)
		want = chair_yaw + clampf(wrapf(look - chair_yaw, -PI, PI), -SEATED_TURN_LIMIT, SEATED_TURN_LIMIT)
	if not is_finite(_body_yaw):
		_body_yaw = want
	if in_chair and _step_time >= STEP_SECONDS:
		# 의자에서 왼쪽 끝 ↔ 오른쪽 끝으로 갈 때 등받이 쪽으로 돌아가지 않게, 의자 정면에서 잰 각도로 움직인다.
		# 시선이 한 번에 크게 돌아도(마우스를 휙) 몸이 잠깐이라도 한계를 넘지 않는다.
		var now_at: float = clampf(wrapf(_body_yaw - chair_yaw, -PI, PI), -SEATED_TURN_LIMIT, SEATED_TURN_LIMIT)
		_body_yaw = chair_yaw + now_at + _turn_step(wrapf(want - chair_yaw, -PI, PI) - now_at, delta)
	else:
		_body_yaw = wrapf(_body_yaw + _turn_step(wrapf(want - _body_yaw, -PI, PI), delta), -PI, PI)
	var model_turn: float = wrapf(_body_yaw - rotation.y, -PI, PI)
	# 그대로면 다시 넣지 않는다(몸 · 옷 · 손패의 자리를 모두 다시 셈한다). 벡터는 32비트라 거의 같은지로 본다.
	if not is_equal_approx(_model.rotation.y, model_turn):
		_model.rotation.y = model_turn


static func _turn_step(left: float, delta: float) -> float:
	return clampf(left * (1.0 - exp(-TURN_FOLLOW * delta)), -TURN_SPEED * delta, TURN_SPEED * delta)


## 모델 노드에 넣는 자리 차이는 몸(뿌리) 기준이다.
func _step_local() -> Vector3:
	return _step_offset.rotated(Vector3.UP, -rotation.y)


## 이름표 왼쪽 마이크 표시(2026-11-15). GameView 가 매 프레임 넣는다.
## state: -1 숨김(봇 — 목소리가 없다) · 0 조용 · 1 말하는 중(level 0~1 = 목소리 크기만큼 커진다) · 2 내가 음소거한 사람.
## 캐릭터와 같은 레이어라 내 마이크는 내 화면에 안 보인다(내 상태는 Tab 목록·HUD).
func set_mic(state: int, level: float = 0.0) -> void:
	mic_state = state
	mic_level = level
	# 화면 이름표가 마이크를 같이 그린다(3D 그림은 만들지 않는다).
	if state < 0 or screen_plate:
		if _speaker != null: _speaker.visible = false
		return
	if _speaker == null:
		_speaker = Sprite3D.new()
		_speaker.name = "Mic"
		_speaker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_speaker.pixel_size = MIC_PIXEL
		_speaker.shaded = false
		_speaker.render_priority = 2
		_speaker.layers = 1 << (identity.seat + 1) if identity != null else 1
		add_child(_speaker)
	_speaker.texture = preload("res://ui/ui_icon.gd").mic_texture(state)
	_speaker.visible = true
	# offset 은 그림 면 기준 픽셀이라 빌보드면 늘 화면 가로 방향 = 어디서 봐도 이름표 바로 왼쪽.
	_speaker.offset.x = -(_label_half + MIC_GAP) / MIC_PIXEL
	if not fallen:
		_speaker.position.y = _label.position.y
	_speaker.scale = Vector3.ONE * (1.0 + (clampf(level, 0.0, 1.0) * SPEAKER_PULSE if state == 1 else 0.0))


## [태클] 몸짓을 시작한다(CardWorld._play_tackle 이 모든 화면에서 부른다). seconds = 미끄러지는 시간(도약부터) ·
## hit_at = 도약부터 닿는 시각(−1 = 헛태클) · windup = 준비(웅크리기) 시간.
func play_tackle(seconds: float, hit_at: float = -1.0, windup: float = 0.0, missed: bool = false) -> void:
	if _rig != null and not fallen:
		_rig.play_tackle(windup, maxf(seconds, 0.1), hit_at, missed or hit_at < 0.0)


func tackling() -> bool:
	return _rig != null and _rig.tackle.active()


## [2026-12-17 설문 "누가 무슨 카드에 당했는지 몰라요" → 2026-12-19 사용자 "캐릭터에도 적용시키자"]
## 걸린 카드 효과를 온몸 몸짓(art/characters/card_motion.gd)과 소품(card_props.gd)으로 모든 화면에 보인다.
## 경기 상태(card_effects)만 읽어 손님 화면도 같게 보인다. 태클 중에는 태클 몸짓(_place_tackle_body)이 모델을 맡는다.
## 내 몸은 내 카메라에 안 보이므로 남들 눈에만 보인다(내 화면에는 화면 효과가 따로 있다).
func _show_card_effects(delta: float, tackling: bool) -> void:
	if not tackling:
		# 키가 바뀌며 출렁이는 눌림 · 딸꾹질로 들썩이는 높이만 모델 노드에 넣는다. 나머지는 뼈가 움직인다.
		var squash: float = _rig.card.squash
		_model.scale = Vector3(1.0 - squash * 0.6, 1.0 + squash, 1.0 - squash * 0.6) * body_scale
		_model.position = Vector3(0.0, _rig.card.hop * body_scale, 0.0) + _step_local()
	if _props != null:
		_props.advance(delta)
	if _muscle != null:
		_muscle.flex(1.0 if bool(_rig.card.effects.get("power", false)) else 0.0, delta, Preferences.reduced_motion)


## 카드를 쓰거나(쓴 사람) 당한 순간의 손짓을 한 번 한다(game/match/card_world.gd 가 모든 화면에서 부른다).
## sign = 머리 위에 잠깐 뜨는 표시(card_props.gd SIGNS), 없으면 빈 글자.
## partner = 손을 뻗는 상대(가로채기 · 소매치기).
func play_card_gesture(gesture: String, sign_name: String = "", partner: PlayerView = null) -> void:
	if _rig == null or fallen or not visible:
		return
	# 무시된 손짓(훔치는 중의 움찔)이 손을 뻗던 상대를 지우지 않게, 정말 시작했을 때만 바꾼다.
	if _rig.card.play(gesture): _card_partner = partner
	if _props != null and not sign_name.is_empty():
		_props.flash(sign_name)


## 머리 위 표시만 띄운다(손짓보다 늦게 뜨는 표시 — CardMotion.LATE_SIGN).
func show_card_sign(sign_name: String) -> void:
	if _props != null and visible and not fallen:
		_props.flash(sign_name)


## 바지 주머니 자리(월드): from 에서 볼 때 가까운 쪽 골반 겉면. 가로채기의 손이 닿고 소매치기의 카드가 빠져나오는 곳.
func pocket_at(from: Vector3) -> Vector3:
	var hip: Vector3 = global_position + Vector3.UP * (CharacterRig.HIP_HEIGHT if seated else 0.70) * body_scale
	var toward := Vector3(from.x - hip.x, 0.0, from.z - hip.z).normalized()
	return hip + (toward * 0.14 + toward.cross(Vector3.UP) * 0.10) * body_scale


## 잠깐 걸리는 몸 상태("bind" · "pulled" · "soot"). seconds 0 이하면 바로 푼다.
func hold_card_state(state: String, seconds: float) -> void:
	if _rig == null:
		return
	if seconds <= 0.0:
		_rig.card.release(state)
	else:
		_rig.card.hold(state, seconds)


## 끌려가거나 떠밀리는 쪽(월드 방향)을 몸짓에 알린다.
func set_card_way(direction: Vector3) -> void:
	if _rig == null:
		return
	var local: Vector3 = _model.global_basis.orthonormalized().inverse() * direction
	local.y = 0.0
	if local.length_squared() > 0.0001:
		_rig.card.way = local.normalized()


## 낚싯대 끝(월드). 안 들고 있으면 INF.
func rod_tip() -> Vector3:
	return _props.rod_tip() if _props != null else Vector3.INF


## 마법 지팡이 끝(월드). 안 들고 있으면 INF.
func wand_tip() -> Vector3:
	return _props.wand_tip() if _props != null else Vector3.INF


## 보이는 몸 기준 자리(쉬는 자세 좌표, 정면 −Z)를 월드로 · 그 방향.
func body_point(at: Vector3) -> Vector3:
	return _model.global_transform * at if _model != null else global_transform * at


func body_basis() -> Basis:
	return _model.global_basis.orthonormalized() if _model != null else global_basis


## 머리 가운데(월드)와 반지름(m, 머리카락까지). 왕머리 · 키 카드 · 앉기를 그대로 따라간다.
func head_center() -> Vector3:
	return _rig.head_mid if _rig != null and _rig.head_top_ready else eye_position()


func head_radius() -> float:
	return 0.175 * (_rig.shown_head_scale() if _rig != null else 1.0) * body_scale


## 지금 보일 머리 배율: 오락실 캡슐 왕머리와 왕머리 카드 중 큰 쪽. 카드는 주문이 닿은 뒤부터 커진다.
func _head_size() -> float:
	var full: float = _card_value("head_scale")
	return maxf(head_scale, _rig.card.head_size(full) if _rig != null else full)


## 지금 하는 카드 손짓 [이름, 지난 시간].
func card_gesture() -> Array:
	return [_rig.card.gesture, _rig.card.gesture_time] if _rig != null else ["", 0.0]


## 지금 카드 손짓을 하는 상대(없으면 null).
func card_partner() -> PlayerView:
	return _card_partner if is_instance_valid(_card_partner) and _card_partner.visible else null


## 손바닥 자리(월드). right = 오른손.
func hand_at(right: bool) -> Vector3:
	return _props.palm("hand.R" if right else "hand.L") if _props != null else global_position + Vector3.UP * 1.2 * body_scale


## 지금 손짓에 쓰는 손의 자리(월드).
func lead_hand_at() -> Vector3:
	return hand_at(_rig == null or _rig.card.lead_bone() == "hand.R")


## 들고 있는 큰 과녁판. 없으면 null.
func body_plate() -> Node3D:
	return _props.plate_node() if _props != null else null


## 태클 겉 값을 모델 노드에 넣는다: 가슴 점(쉬는 자세 높이 CHEST_REST)이 chest 자리로 가게 눕히고 옮긴다. 끝나면 되돌린다.
func _place_tackle_body() -> void:
	var motion := _rig.tackle
	if not motion.active():
		if _tackle_placed:
			_tackle_placed = false
			_model.rotation.x = 0.0
			_model.rotation.z = 0.0
			_model.position = Vector3.ZERO
		return
	_tackle_placed = true
	var lay := Basis(Vector3.RIGHT, motion.pitch)
	var chest: Vector2 = motion.chest
	var offset: Vector3 = Vector3(0.0, chest.y, chest.x) - lay * Vector3(0.0, CharacterMotion.TackleMotion.CHEST_REST, 0.0)
	_model.rotation.x = motion.pitch
	_model.rotation.z = motion.roll
	_model.position = Basis(Vector3.UP, _model.rotation.y) * offset * body_scale + _step_local()


## 태클하며 팔을 앞으로 뻗은 정도(0~1). 1인칭 손(GameView._animate_hand)이 읽는다.
func tackle_reach() -> float:
	return smoothstep(0.25, 1.15, -_rig.tackle.pitch) if tackling() else 0.0


## 1인칭 카메라를 태클한 몸의 눈 자리로 옮기는 양(월드, m). 태클 중이 아니면 0. GameView 가 eye_position() 에 더한다.
func tackle_view_offset() -> Vector3:
	if not _tackle_placed or _model == null:
		return Vector3.ZERO
	var plain: Vector3 = eye_position()
	var moved: Vector3 = _model.global_transform * Vector3(0.0, EYE_HEIGHT, -0.08)
	moved.y = maxf(moved.y, global_position.y + TACKLE_VIEW_FLOOR)
	return moved - plain


## 던지기 몸짓을 한 번 재생한다(GameView._show_throw 가 부른다).
func play_throw() -> void:
	if _rig != null:
		_rig.play_throw()


## 모션(춤)을 틀 수 있는가. 앉아 있어도 된다(2026-11-08 — 엉덩이·다리는 의자에 두고 윗몸만 춘다, CharacterMotion).
func can_emote() -> bool:
	return can_point() and not aiming


## 가리킬 수 있는가. 춤과 달리 내 다트 차례에도 되고, 다트를 당기는 동안만 막는다(2026-12-15 사용자 지적).
func can_point() -> bool:
	return _rig != null and not fallen and not crouched and hand_pull <= 0.0 and drink_pose <= 0.0 \
		and (seated or position.y <= 0.05)


func play_emote(index: int) -> bool:
	return _rig != null and _rig.play_emote(index)


## 춤이든 가리키기든 고른 몸짓을 하고 있는가.
func emoting() -> bool:
	return _rig != null and _rig.emoting()


## 가리키기 진행(0~1). 내 화면의 1인칭 손(game.gd)이 같은 때에 올라오고 내려간다.
func point_progress() -> float:
	return _rig.point_progress if _rig != null else 0.0


## 지금 하는 춤 · 몸짓의 이름. 가리키기는 비어 있다 → 3인칭 카메라로 바뀌지 않는다.
func emote_clip() -> String:
	return _rig.emote_name() if _rig != null else ""


## 자리 캐릭터를 입힌다. 캐릭터 정면과 이 노드 정면이 둘 다 -Z 라 돌리지 않는다.
func _dress(seat: int) -> void:
	if _model != null:
		remove_child(_model)
		_model.queue_free()
	# 래그돌은 모델의 뼈대 아래에 붙어 있어 모델과 함께 사라진다 → 다음에 쓰러질 때 새 모델에 다시 붙인다.
	_ragdoll = null
	fallen = false
	rising = false
	_model = PlayerLook.character(seat)
	_model.name = "Model"
	add_child(_model)
	_model.scale = Vector3.ONE * body_scale
	# 네 명이 같은 박자로 움직이지 않게 자리마다 시작 시각을 다르게 준다.
	_rig = CharacterMotion.new(_model, seat * 0.9)
	if _rig._layer.prop_grip != null:
		_rig._layer.prop_grip.enable_dart(_model,color)
	PlayerOutfit.dress(_model, look)
	_props = CardProps.new(_model, _rig)
	_muscle = MuscleArm.new(_model, _model.find_child("Skeleton3D", true, false) as Skeleton3D)


## 차림을 바꾼다(꾸미기 방에서 나올 때 · 방장 "looks" 이벤트). 캐릭터는 그대로 두고 옷 부품만 갈아 끼운다
## → 쓰러져 있어도·카드를 들고 있어도 바로 바뀐다. 같은 차림이면 아무것도 하지 않는다.
func wear(new_look: Dictionary) -> void:
	var clean: Dictionary = PlayerOutfit.sanitize(new_look)
	if clean == look:
		return
	look = clean
	if _model == null:
		return
	_muscle.stop()
	PlayerOutfit.undress(_model)
	PlayerOutfit.dress(_model, look)
	if identity != null:
		_set_layers(_model, 1 << (identity.seat + 1))


## 꾸미기 방에 들어갔는지(이름표에 "꾸미는 중"). 모든 화면이 방장 이벤트로 같이 바꾼다.
func set_dressing(on: bool) -> void:
	if dressing == on:
		return
	dressing = on
	if identity != null:
		_refresh_label()


func _set_layers(node: Node, layer: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layer
	for child in node.get_children():
		_set_layers(child, layer)


func eye_position() -> Vector3:
	if seated:
		# 골반을 축으로 윗몸이 기운다 → 눈은 원을 그리며 옆으로 나가고 살짝 내려간다(그냥 옆으로 미끄러지지 않는다).
		var peek: float = peek_amount()
		var tilt: float = peek * PEEK_ANGLE
		var torso: float = SEATED_EYE_HEIGHT - CharacterRig.HIP_HEIGHT + _eye_lift
		return global_position + Vector3.UP * (CharacterRig.HIP_HEIGHT + cos(tilt) * torso) * body_scale 			+ basis.x * (sin(tilt) * torso + peek * PEEK_SLIDE) * body_scale
	return global_position + Vector3.UP * ((0.95 if crouched else EYE_HEIGHT) + _eye_lift) * body_scale


## 경기 카드가 건 배율(이동·몸·머리). 경기 밖이거나 카드가 없으면 1.
func _card_value(key: String) -> float:
	if identity == null:
		return 1.0
	return float(identity.card_effects.get(key, 1.0))


## 엿보기 정도(-1~1). 끝에서 천천히 멈추도록 부드럽게 꺾은 값이다(smoothstep).
func peek_amount() -> float:
	return signf(_shown_lean) * smoothstep(0.0, 1.0, absf(_shown_lean))


## 엿볼 때 1인칭 화면이 기우는 각도(카메라 rotation.z). 오른쪽(+)으로 기울면 화면 오른쪽이 내려간다(음수).
func peek_roll() -> float:
	return -peek_amount() * PEEK_ANGLE * PEEK_ROLL_RATIO


## 마시는 중 고개가 뒤로 젖혀진 정도(0~1). 1인칭 카메라(GameView)가 같은 값만큼 위를 본다.
func drink_pose_tilt() -> float:
	return CharacterRig.drink_curve(drink_pose).y


## 착지까지 남은 시간(초). 내려오는 중이거나 Space 를 떼 FALL_GRAVITY 로 바뀐 뒤에만 안다(올라가는 중 = INF).
## 다른 사람 화면은 _jump_cut 을 모르므로 꼭대기를 지난 뒤부터 맞춘다. 바닥 높이는 0(airborne 과 같은 기준).
func _landing_in() -> float:
	if velocity.y > 0.0 and not _jump_cut:
		return INF
	return (velocity.y + sqrt(velocity.y * velocity.y + 2.0 * FALL_GRAVITY * maxf(position.y, 0.0))) / FALL_GRAVITY


## 조작은 방장만 넣는다. 사람은 자기 입력(GameView._accept_controls), 봇은 GameView._drive_bot 이 만든 값이다.
func simulate(delta: float, controls: Dictionary) -> void:
	var yaw: float = float(controls.get("yaw", rotation.y))
	if not is_equal_approx(rotation.y, yaw):
		rotation.y = yaw
	pitch = float(controls.get("pitch", pitch))
	crouched = bool(controls.get("crouch", false)) and not seated
	# [요청 ⑥] 충전 정도(보이기만 — 투척 판정은 throw 요청의 timing 그대로). 쓰러져 있으면 0.
	hand_pull = 0.0 if fallen else clampf(float(controls.get("pull", 0.0)), 0.0, 1.0)
	seat_lean = move_toward(seat_lean, float((controls.get("move", Vector2.ZERO) as Vector2).x) if seated else 0.0, delta * PEEK_SPEED)
	if fallen:
		# 쓰러진 동안은 몸(캡슐)이 움직이지 않는다. 일어날 때 get_up 이 쓰러진 자리로 옮긴다.
		velocity = Vector3.ZERO
		knockback = Vector3.ZERO
		seat_lean = 0.0
	elif seated:
		velocity = Vector3.ZERO
		knockback = Vector3.ZERO
		_glide = Vector3.ZERO
		var chair: Vector3 = TableView.seat_spot(identity.seat)
		if position != chair:
			position = chair
	else:
		var axis: Vector2 = controls.get("move", Vector2.ZERO)
		var direction := Basis(Vector3.UP, rotation.y) * Vector3(axis.x, 0, axis.y)
		# speed_scale: 테이블 집합 지각 페널티(슬로우). 방장 시뮬레이션에만 적용되고 위치로 모든 화면에 반영된다.
		# move_scale: 이속 증가·감소 카드(2026-11-21). 방장만 돌리는 계산이라 위치로 모든 화면에 반영된다.
		var pace: float = _card_value("move_scale")
		if identity.is_bot: pace = clampf(pace, BOT_PACE.x, BOT_PACE.y)
		var speed := SPEED * (0.5 if crouched else 1.0) * identity.speed_scale * pace
		# [2026-12-19 사용자 "컨트롤 하기 어려울 정도로"] 빠르면 바로 서거나 꺾지 못하고 미끄러진다.
		if pace > SLIDE_PACE and not identity.is_bot:
			_glide = _glide.move_toward(direction * speed, SLIDE_GRIP * delta)
		else:
			_glide = direction * speed
		velocity.x = _glide.x + knockback.x
		velocity.z = _glide.z + knockback.z
		knockback = knockback.move_toward(Vector3.ZERO, delta * 9.0)
		if not is_on_floor():
			if velocity.y > 0.0 and not bool(controls.get("jump_held", true)):
				_jump_cut = true
			velocity.y -= (GRAVITY if velocity.y > 0.0 and not _jump_cut else FALL_GRAVITY) * delta
		elif bool(controls.get("jump", false)):
			velocity.y = JUMP_SPEED
			_jump_cut = false
		else:
			velocity.y = 0
		move_and_slide()
		# 추가 좌표 경계는 네트워크 입력과 접촉 오차에도 경기장을 벗어나지 않게 한다(ㄱ자 방 두 칸).
		var spot: Vector3 = TableView.clamp_floor(position)
		spot.y = maxf(spot.y, 0)
		if position != spot:
			position = spot
	update_posture()


func update_posture() -> void:
	# 충돌 캡슐은 예전처럼 0.58배로 줄인다. 보이는 몸은 _process 의 몸짓이 따로 낮춘다.
	var height_scale: float = 0.58 if crouched or seated else 1.0
	# 앉아도 스툴 위라 머리 높이가 그대로다 → 숙일 때만 이름표를 내린다.
	var label_height: float = LABEL_HEIGHT * (LOW_LABEL_RATIO if crouched else 1.0) * body_scale
	if not is_equal_approx(_label.position.y, label_height):
		_label.position.y = label_height
	# 자세가 바뀔 때만 캡슐을 바꾼다(값을 넣을 때마다 물리 엔진이 충돌 모양을 새로 만든다).
	var shape := _collision.shape as CapsuleShape3D
	if not is_equal_approx(shape.height, 1.7 * height_scale) or not is_equal_approx(_collision.position.y, 0.85 * height_scale):
		shape.height = 1.7 * height_scale
		_collision.position.y = shape.height * 0.5


func to_motion() -> Dictionary:
	return {"id": identity.peer_id, "position": position, "yaw": rotation.y, "pitch": pitch,
		"seat_lean": seat_lean, "seated": seated, "crouched": crouched, "velocity": velocity, "pull": hand_pull}


func apply_motion(data: Dictionary) -> void:
	var to: Vector3 = data.position
	if rising and to.distance_to(_rise_from) < 0.05:
		to = position
	# 처음 받은 스냅샷 · 멀리 건너뛴 자리 · 앉고 서기는 보간하지 않고 바로 옮긴다.
	var jump: bool = not _motion_to.is_finite() or position.distance_to(to) > maxf(MOTION_SNAP, Vector3(data.velocity).length() * MOTION_SNAP_SECONDS) or bool(data.seated) != seated
	_motion_to = to
	_motion_yaw = float(data.yaw)
	_motion_lead = MOTION_LEAD
	if jump:
		position = to
		rotation.y = _motion_yaw
	pitch = data.pitch
	seated = data.seated
	seat_lean = float(data.get("seat_lean", 0))
	crouched = data.crouched
	velocity = data.velocity
	hand_pull = clampf(float(data.get("pull", 0.0)), 0.0, 1.0)
	update_posture()


## [손님 화면 — 내 몸] 방장 스냅샷에서 자세·앉기 같은 상태는 그대로 따르되, 자리는 내가 예측해 둔 쪽을 지킨다.
## 스냅샷은 왕복 지연만큼 과거라, 걷는 동안 그대로 따르면 매번 뒤로 끌려가 걸음이 미끄러진다.
func keep_predicted_motion(data: Dictionary) -> void:
	var predicted: Vector3 = position
	var yaw: float = rotation.y
	var pull: float = hand_pull
	apply_motion(data)
	position = predicted
	rotation.y = yaw
	# 내 충전도 내가 먼저 안다(방장 값은 왕복 지연만큼 늦다).
	hand_pull = pull
	_motion_to = predicted
	_motion_yaw = yaw
	_motion_lead = 0.0


## 스냅샷으로 받은 자리·좌우 각도로 매 프레임 조금씩 다가간다. 방장 화면에서는 _motion_to 가 비어 있어 아무 일도 없다.
## 보이기만 하는 보정이다 — 점수·몸 맞기 판정은 방장이 자기 시뮬레이션으로 하므로 영향받지 않는다.
func _follow_motion(delta: float) -> void:
	if ((predicted or fallen) and not rising) or not _motion_to.is_finite():
		return
	# 다음 스냅샷이 올 때까지 목표를 받은 속도로 밀어 둔다(위아래는 빼고 — 바닥에 파묻히지 않게).
	if _motion_lead > 0.0:
		var lead: float = minf(delta, _motion_lead)
		_motion_to += Vector3(velocity.x, 0.0, velocity.z) * lead
		_motion_lead -= lead
	var weight: float = 1.0 - exp(-MOTION_FOLLOW * delta)
	position = position.lerp(_motion_to, weight)
	rotation.y = lerp_angle(rotation.y, _motion_yaw, weight)
