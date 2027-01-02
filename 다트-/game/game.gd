class_name GameView
extends Node3D

## 공간, 로컬 시점, 방장 이동 시뮬레이션과 경기 기능을 조립한다.
## 조명·배경색은 Table/Pub(art/pub/pub_game.tscn)이 가진다. 여기서는 카메라·손·다트·칠판 점수만 연결한다.

signal settings_requested(mode: String)
## 과녁이 아닌 곳으로 그냥 던진 다트(모든 화면). 플레이 기록(app/stats/play_stats.gd)이 센다.
signal stray_thrown(data: Dictionary)
const Preferences = preload("res://ui/player_preferences.gd")
const LoungeWorld = preload("res://game/lounge/lounge_world.gd")
const Sfx = preload("res://art/audio/sfx.gd")
const BurstFx = preload("res://art/fx/burst_fx.gd")
var lounge: Node3D
var lounge_hud: CanvasLayer
var _screen_fx: CanvasLayer
## [2026-11-21 새 카드] 사람·물건에 닿는 카드(속박·끌어당기기·카드 던지기)와 화면 카드(정전·망원경·딸꾹질·유체이탈·원샷).
## 카드별 코드는 이 두 파일에만 있다 — 게임 화면(GameView)은 붙이고 불러 주기만 한다.
const CardWorld = preload("res://game/match/card_world.gd")
const CardScreenEffects = preload("res://game/match/card_screen_effects.gd")
## 바람 카드가 걸린 동안 레인에 흐르는 바람 줄기(2026-11-29).
const WindStreaks = preload("res://game/match/wind_streaks.gd")
var card_world: Node3D
var _card_screen: CanvasLayer
var _wind_streaks: Node3D
var _last_quality: int = -1
## 아수라장 다트 머신(2026-11-07): 과녁 회전·피자 분리·셔터의 모양 계산(판정과 화면이 같은 함수).
## 예전 "가림판" 카드의 파란 상자(_cover)는 머신 셔터가 대신한다.
const BoardChaos = preload("res://game/board/board_chaos.gd")
## 화면에 지금 보이는 머신 모양. 효과가 끝나면 제자리로 부드럽게 돌아가게 따로 들고 있다.
var _shown_chaos: Dictionary = {}
## 제자리로 돌아가는 빠르기(1/초). 효과가 걸려 있는 동안은 방장 모양을 그대로 따른다(판정과 같아야 하므로).
const CHAOS_SETTLE_RATE: float = 4.0

const PLAYER_SCENE: PackedScene = preload("res://game/player/player.tscn")
const DART_SCENE: PackedScene = preload("res://game/dart/dart.tscn")
const CardCatalog = preload("res://game/card_round/rules/card_catalog.gd")
const FIRST_PERSON_HAND_3D: bool = true
const HandView = preload("res://art/characters/first_person_hand_view.gd")
const DartHand = preload("res://art/characters/dart_hand/dart_hand.gd")
## 1인칭 당기기·던지기·팔로 스루 곡선(미리보기 tests/render_fp_arm.gd 도 같은 함수를 쓴다).
const FirstPersonThrow = preload("res://art/characters/first_person_throw.gd")
## 봇의 차례 행동 계산(방장 전용). class_name 이 없는 도구라 preload 로 부른다.
const BotDriver = preload("res://game/player/bot_driver.gd")
const BodySpace = preload("res://game/player/body_space.gd")
const Shove = preload("res://game/player/shove.gd")
## 카드 그림과 1인칭 손 부채는 카드 라운드 시연 것을 그대로 쓴다 — 카드 모양은 한 곳만 유지한다.
const CardFaces = preload("res://game/card_round/cards/card_faces.gd")
const HandFan = preload("res://game/card_round/cards/hand_fan.gd")
const EffectIcons = preload("res://ui/effect_icons.gd")
const CardView = preload("res://game/card_round/cards/card_view.gd")
## 몸으로 막기(2026-11-02): 몸 캡슐 판정과 머리 위 스턴 별은 카드 라운드 시연과 같은 것을 쓴다.
const BodyHit = preload("res://game/dart/body_hit.gd")
## [2026-11-29 요청 ⑥] 몸에 맞은 다트를 가장 가까운 뼈에 박아 따라가게 하고, 몇 초 뒤 사라지게 하는 부품.
const BodyPin = preload("res://game/dart/body_pin.gd")
const DartDress = preload("res://game/dart/dart_dress.gd")
const StunStars = preload("res://game/card_round/fx/stun_stars.gd")
const PlayerWallet = preload("res://app/player_wallet.gd")
## 다트 머신(윗머리 LED 전광판 · 남은 다트 창 — _sync_machine). class_name 이 없어 preload 로 부른다.
const DartMachine = preload("res://art/dart_machine/dart_machine.gd")
## 테이블 위 토큰 코인 더미(2026-11-28 사용자 요청 "자기 원형 테이블에 황금 코인이 쌓여 가게 · 서로 얼마나 있는지 보이게").
## 지갑(PlayerWallet)은 각자 기계에 있어서, 각 화면이 자기 개수를 방장에게 알리고 방장이 모두의 개수를 다시 보낸다(_send_tokens).
const TokenStacks = preload("res://game/table/token_stacks.gd")
## 경기 끝 벌칙 · 축하를 보여 주는 무대(2026-12-21). 화면이 있을 때만 만든다.
const FinaleStage = preload("res://game/match/finale/finale_stage.gd")
## 남에게 보이는 토큰 개수의 범위(이 밖의 값은 잘라서 보인다 — 잘못된 값이 와도 코인을 수만 개 만들지 않는다).
const TOKEN_SHOW_LIMIT: int = 9999
## 벌칙으로 묶였을 때 보는 자리(2026-11-25). 레인 왼쪽 옆, 과녁보다 조금 앞·위에서 판을 본다 —
## 던지는 사람과 날아오는 다트가 함께 보이고, 방이 돌지 않아 어지럽지 않다.
const PUNISH_VIEW := Vector3(-2.9, 2.6, TableView.BOARD_CENTER.z + 3.2)
## 경기 끝 벌칙(2026-11-23): 지금 과녁판에 묶여 있는 사람의 peer id(0 = 없음) · 토큰을 이미 정산한 경기 번호.
## 마지막 경기에서 내 토큰이 얼마나 바뀌었는지(결과 화면이 읽는다).
var strapped_id: int = 0
var token_change: int = 0
var _tokens_claimed_match: int = 0
## 자리마다 보이는 토큰 수(peer id → 개수). 방장이 모아 "tokens" 이벤트로 모두에게 보낸다(보이기만 — 판정 무관).
var token_counts: Dictionary = {}
## 테이블 위 코인 더미(game/table/token_stacks.gd). 화면이 없는 서버·검사에서는 만들지 않는다(null).
var token_stacks: Node3D
## 묶인 동안 방장에게 마지막으로 보낸 회전 방향(0 = 아직 안 보냄). 같은 방향을 거듭 보내지 않는다.
var _punish_turn_sent: int = 0
## 몸으로 막은 사람이 옆으로 튕기는 세기(m/s). 감속 9 m/s² 라 약 0.9m 밀려난다 —
## 다트가 지나는 한가운데에서 벗어나므로 다음 발은 다시 들어와 서야 막을 수 있다(계속 서서 막는 것 방지).
const BODY_KNOCKBACK: float = 4.0
const MOTION_INTERVAL: float = 0.05
## [2026-12-04 요청 ⑥] 봇이 던지기 전에 팔을 당기는 시간(초). BotDriver.AIM_SECONDS 보다 짧아야 준비 자세가 먼저 보인다.
const BOT_WINDUP: float = 0.7
## 손님이 자기 예측을 믿을 최대 어긋남(m). 걷는 동안 스냅샷은 왕복 지연만큼 과거라 늘 뒤처져 온다
## (걷기 PlayerView.SPEED 3.8m/s × 왕복 0.2초 ≈ 0.76m). 이보다 벌어지면 예측이 틀린 것이다.
const PREDICT_TRUST: float = 0.9
## 가만히 선 지 이만큼(초) 지났으면 방장의 지난 스냅샷도 다 왔다. 그래도 자리가 다르면 스냅샷마다 이 비율로 다가간다(_settle_drift).
const SETTLE_AFTER: float = 0.5
const SETTLE_STEP: float = 0.25
const INPUT_TIMEOUT: float = 0.35
const MOUSE_SENSITIVITY: float = 0.0025
## 수전증 카드: 조준점이 흔들린 만큼 1인칭 손이 따라 떨리는 크기(px, 화면 높이 923 기준).
const HAND_SHAKE: float = 190.0
## 자리에 앉는 순간 시선을 테이블 가운데로 돌리고 이만큼 내려다본다(라디안, 약 -27도).
## 2026-10-31: 앉으면 테이블이 아래로 보여 내 매트·옆자리 매트 카드가 한눈에 들어오게(사용자 요청). 그 뒤로는 마우스로 자유롭게 본다.
const SEATED_LOOK_PITCH: float = -0.47
## 다트 충전 확대(2026-11-28 사용자 요청): 당기기 시작하면 3% 확대에서 출발해 꽉 당기면 10%. 놓거나 취소하면 원래대로 줌아웃.
const CHARGE_ZOOM_START: float = 0.03
const CHARGE_ZOOM_FULL: float = 0.10
## 확대가 목표를 따라가는 빠르기(1/초). 12 면 0.25초 안에 목표의 95% 에 닿는다 — 3% 로 툭 튀지 않고 부드럽게 들어간다.
const CHARGE_ZOOM_RATE: float = 12.0
## [2026-12-04 요청 ⑥ 1인칭 팔 — 들고 다니기 · 준비 · 취소 · 걸음 들썩임]
## 들고 다니기 ↔ 준비 자세 전환 빠르기(지수, 초당) — 약 0.3초에 거의 다 바뀐다.
const HAND_READY_RATE: float = 8.0
## 충전 취소 복귀 시간(초). 당긴 손이 풀리며 준비 자리를 살짝 지나쳤다가(OVERSHOOT) 돌아오고,
## 그동안 손이 들고 다니기 쪽으로 잠깐 내려갔다 올라온다(DIP) — "아직 안 던져" 하고 힘을 빼는 몸짓.
const CANCEL_SECONDS: float = 0.45
const CANCEL_OVERSHOOT: float = 0.22
const CANCEL_DIP: float = 0.35
## 가리키기: 진행이 여기까지면 다트를 든 손을 이만큼(m) 내리고, 그 뒤로 가리키는 손을 올린다(다트가 눈앞에서 뿅 사라지지 않게).
const POINT_SWAP: float = 0.4
const POINT_LOWER: float = 0.45
## 태클(2026-12-20): 다트 쥔 손을 TACKLE_SWAP 초 만에 내리고 편 손을 앞으로 뻗는다. 끝나면 다트 쥔 손이 다시 올라온다.
const TACKLE_SWAP: float = 0.12
const TACKLE_BACK: float = 0.30
var _tackle_low: float = 0.0
## [2026-12-18 에임 흔들림] 1인칭 3D 손의 tremble 값 1 = 화면 높이 / 이 값(px) — art/characters/first_person_hand_view.gd animate 의 약속.
## 흔들린 조준점 픽셀(DartThrowController.sway_offset)을 이 단위로 바꿔 손도 같은 만큼 옮긴다.
const HAND_SHIFT_SCREEN: float = 923.0
## 걸음 들썩임(마인크래프트처럼 아주 작게): 걸은 1m 당 위상(한 걸음 약 0.75m 에 반 바퀴) · 좌우 · 위아래 폭(m).
const BOB_PER_METER: float = 4.2
const BOB_SIDE: float = 0.010
const BOB_LIFT: float = 0.008
const SeatCards = preload("res://game/table/seat_cards.gd")
## 다른 사람 캐릭터의 왼손 카드 부채(2026-10-31 저녁). 굽기 뒤에 seat_cards 와 같이 만든다.
const HeldCards = preload("res://game/table/held_cards.gd")
## T 감정표현(2026-10-31 저녁 — F6 시연에만 있던 것을 F5 에 연결).
const Emotes = preload("res://game/lounge/emotes.gd")
## 카드 충전 라운드의 덱 섞기·나눠 주기 연출(2026-10-31 늦은 밤 — F6 시연에만 있던 것을 F5 에 연결). 보이기만 한다.
const DeckShow = preload("res://game/table/deck_show.gd")
## Tab 플레이어 목록(누가 있는지 + 사람마다 목소리 볼륨)과 싱글 플레이 봇의 같이 노는 행동(2026-11-01).
const PlayerList = preload("res://ui/player_list.gd")
const BotSocial = preload("res://game/player/bot_social.gd")
const VoiceChat = preload("res://network/voice_chat.gd")
## 꾸미기 방(2026-11-15): 당구대 옆 문에서 F → 따로 떨어진 3D 탈의실 화면(game/lounge/wardrobe.gd).
## 고른 차림(art/characters/player_outfit.gd)은 방장이 검사해 "looks" 이벤트로 모두에게 보낸다(보이기만 — 판정 무관).
const PlayerOutfit = preload("res://art/characters/player_outfit.gd")
const Wardrobe = preload("res://game/lounge/wardrobe.gd")
## 튜토리얼(2027-01-01). 튜토리얼 방에서만 붙는다(없으면 null).
const Tutorial = preload("res://game/tutorial/tutorial.gd")
var tutorial: Tutorial
var wardrobe: CanvasLayer
## 방장: 꾸미기 방에 들어가 있는 사람(peer ID → true). 이름표 "꾸미는 중"으로 모두에게 보인다.
var _dressing: Dictionary = {}

@onready var controller: MatchController = $MatchController
@onready var throw_input: DartThrowController = $ThrowController
@onready var camera: Camera3D = $Camera
@onready var table: TableView = $Table
@onready var _players_root: Node3D = $Players
@onready var _darts: Node3D = $Darts

var session: NetworkSession
var actors: Dictionary = {}
var developer_enabled: bool = false
var card_test_selection: Dictionary = {}
## 카드 조합 테스트: 쓰는 사람 → 고른 대상(peer ID). 없으면 나에게(MatchController.card_test_target).
var card_test_targets: Dictionary = {}
## 봇에게 걸린 몸짓을 볼 때 봇이 서는 곳(나 기준, m): 온몸이 보이는 거리 · 과녁으로 가는 길과 서로의 조준을 막지 않는 자리.
const CARD_TEST_STAGE: Array[Vector3] = [Vector3(-1.5, 0, -2.8), Vector3(1.5, 0, -2.8), Vector3(2.9, 0, -1.4)]
var _controls: Dictionary = {}
## 몸으로 막기 스턴(방장만 센다). peer ID → 풀리는 시각.
var _stun_until: Dictionary = {}
## 머리 위 별을 이미 띄운 한 발("차례:요청" 글자). 같은 스냅샷이 다시 와도 두 번 띄우지 않는다.
var _shown_block: String = ""
## 3D 점수 팝업(2026-11-15, art/fx/score_popup.gd): 이미 띄운 한 발("경기:요청:던진 사람"). 같은 스냅샷이 다시 와도 한 번만.
const ScorePopup = preload("res://art/fx/score_popup.gd")
## "내 차례가 아니에요!" 알림(2026-11-17, ui/turn_toast.gd): 경기 중 남의 차례에 던지면 던진 사람 화면에 뜬다. 처음 쓸 때 만든다.
const TurnToast = preload("res://ui/turn_toast.gd")
## 알림이 뜨는 단계(다트를 겨누고·날리고·점수를 세는 동안). 대기실·카드 라운드·준비 중에는 그냥 던지기가 놀이라 안 띄운다.
const TURN_TOAST_PHASES: Array[MatchState.Phase] = [MatchState.Phase.AIMING, MatchState.Phase.FLIGHT, MatchState.Phase.SETTLING]
var turn_toast: CanvasLayer
## [2026-11-29 요청 ①] 투척선(Oche)을 넘었다는 알림 — 바닥 빛 띠(모든 화면) + 조준점 아래 경고 배지·붉은 가장자리(나만).
## 화면이 없는 서버·검사에서는 만들지 않는다(null). 판정은 예전 그대로 can_throw_from 이 한다.
const OcheWarning = preload("res://game/throwing/oche_warning.gd")
var oche_warning: Node3D
var finale_stage: FinaleStage
## 이번 프레임에 "내 차례인데 내가 선을 넘었다"인가(HUD 충전 막대를 회색으로 — ui/lounge_hud.gd 가 읽는다).
var _oche_over_me: bool = false
## [2026-11-29 요청 ②] 머리 위 화면 이름표(알약 판 + 자리 모양 + 차례 다트) · NPC 말풍선. 화면이 있을 때만 만든다.
const NamePlates = preload("res://ui/name_plates.gd")
var name_plates: CanvasLayer
## [2026-11-29 요청 ③] 음식·술에 맞으면 내 화면에 묻는 층(ui/screen_splat.gd). LoungeWorld._play_splat 이 부른다.
const ScreenSplat = preload("res://ui/screen_splat.gd")
var screen_splat: CanvasLayer
## [2026-12-19] 조명 창(L): 방 밝기 · 빛 색을 실시간으로 바꿔 본다(내 화면에만). 화면이 없으면 null.
const LightDial = preload("res://game/table/light_dial.gd")
const LightPanel = preload("res://ui/light_panel.gd")
var light_dial: LightDial
var light_panel: CanvasLayer
## [2026-12-19] 전단지 도배 카드: 내 화면을 덮는 전단지(ui/flyer_popups.gd) · 강제 발사 카드의 3 · 2 · 1(ui/fuse_count.gd). 화면이 없으면 null.
const FlyerPopups = preload("res://ui/flyer_popups.gd")
const FuseCount = preload("res://ui/fuse_count.gd")
var flyers: CanvasLayer
var fuse_count: CanvasLayer
var _shown_score: String = ""
## 처음 받은 스냅샷(경기 중간에 들어온 사람)에 남아 있던 지난 한 발은 띄우지 않는다.
var _score_popups_ready: bool = false
var _sequence: int = 0
var _motion_sequence: int = 0
var _last_motion_sequence: int = -1
## [손님] 걷는 조작을 놓은 뒤 지난 시간(초).
var _still_for: float = 0.0
var _send_elapsed: float = 0
var _yaw: float = 0
var _pitch: float = 0
## 카메라 기준 화각(씬에 정한 값). 매 프레임 여기서 다시 시작해 망원경 카드·충전 확대를 얹는다.
var _view_fov: float = 0.0
## 지금 충전 확대 비율(0 = 기본, 0.1 = 10% 확대). 목표를 부드럽게 따라가 줌인·줌아웃한다.
var _charge_zoom: float = 0.0
var _jump: bool = false
var _shown_turn: int = -1
var _was_finished: bool = false
var _last_seat_request: Dictionary = {}
## 지금 차례인 봇이 다음 발을 던질 수 있는 시각. 투척선에 선 뒤부터 센다.
var _bot_ready_at: float = 0.0
## 1인칭 왼손 카드 부채와 거기에 지금 올려둔 손패(같으면 다시 만들지 않는다).
var _fan: HandFan
## 카드를 쓴 직후 좌클릭을 잠그는 시간(초) · 남은 시간 · 지금까지 본 내 사용 기록 장수(늘어나면 방금 쓴 것이다).
const CARD_LOCK_SECONDS: float = 0.4
var card_lock: float = 0.0
var _used_seen: int = 0
## 소품 던지기 힘 모으기: 우클릭을 누른 시각(초). -1 = 안 누름. 꽉 차는 데 PROP_CHARGE_TIME 초.
var _prop_charge_from: float = -1.0
const PROP_CHARGE_TIME: float = 1.0
var _shown_hand: Array[int] = []
## 손맛 연출(보이기만): 1인칭 손 기본 자세, 내가 던진 직후 1→0 으로 줄어드는 반동, 과녁 흔들림.
@onready var _hand: HandView = $Camera/Hand
## 로컬 입력과 방장의 투척 통지가 같은 프레임에 오지 않을 수 있다.
var _score_starts: Array[Vector3] = []
var _stray_starts: Array[Vector3] = []
@onready var _dart_hand: DartHand = $DartHand
var _throw_kick: float = 0.0
## 손에 보이는 당긴 정도. 충전 중엔 충전값, 그 밖엔 천천히 0 으로 돌아간다
## — 놓은 뒤 서버 응답(_throw_kick 시작)을 기다리는 사이 손이 겨누기 자세로 툭 튀지 않는다.
var _held_pull: float = 0.0
## 놓을 때 당겨 있던 정도. 던지기 몸짓이 이 자세에서 출발한다.
var _released_pull: float = 0.0
## 지금 던지기 몸짓이 다트가 아니라 "카드 던지기" 카드인가 · 그때 당겨 있던 것으로 치는 정도.
var _card_kick: bool = false
const CARD_THROW_PULL: float = 0.6
## [2026-12-04 요청 ⑥ 1인칭 팔] 준비 자세 비율(1 = 얼굴 앞 겨누기 · 0 = 허리 높이로 들고 다니기). _animate_hand 가 부드럽게 따라간다.
var _hand_ready: float = 0.0
## 충전 취소 복귀: 남은 비율(1 → 0)과 취소한 순간 당겨 있던 정도.
var _cancel_left: float = 0.0
var _cancel_from: float = 0.0
## 걸음 들썩임: 위상(라디안 — 걸은 거리로 돈다)과 지금 세기(0~1).
var _bob_phase: float = 0.0
var _bob_amount: float = 0.0
var _board_shake: float = 0.0
## 지금 날아가는 다트(궤적 카드로 꽂히는 자리가 바뀌면 이 다트를 휘게 한다).
var _flying_dart: DartView
var _flying_darts: Array[DartView] = []
## [2026-12-15] 방장 판정 결과의 다트 자리: 던짐 번호 → flights 배열(최근 몇 개만). 화면에 다트가 꽂히는 순간과
## 결과가 도착하는 순간 중 무엇이 먼저 와도 짝지을 수 있게 남겨 둔다(_settle_board_darts).
var _board_results: Dictionary = {}
## 과녁 면에 꽂혔지만 아직 방장 결과로 자리를 바로잡지 않은 다트들. 라운드 정리로 지워진 다트가 섞일 수 있어
## 타입 없는 배열이다(지워진 다트를 DartView 칸에 넣으면 "previously freed instance" 오류).
var _unsettled_darts: Array = []
const BOARD_RESULTS_KEPT := 8
## 테이블 자리 매트 위 카드(각자 손패를 앞면으로 깐다 — 2026-10-31 저녁 결정, 엿보면 옆자리 카드가 내 화면에서 크게 펼쳐진다). 화면이 없으면 만들지 않는다.
var seat_cards: Node3D
var held_cards: Node
var emotes: Node
var deck_show: Node3D
var player_list: CanvasLayer
## 싱글 방에서만 있다(방장 = 혼자 하는 사람). 없으면 봇은 예전처럼 차례 행동·자기 반응만 한다.
var bot_social: Node
## 빈손 좌클릭 = 앞사람 밀기.
var shove: Shove
## 지난 프레임에 내가 앉아 있었는지. 앉는 순간만 시선을 테이블로 돌린다(_face_table_on_sit).
var _was_seated: bool = false


func _ready() -> void:
	# 테이블은 언제나 원점이다. 자리·카드 매트·손 카드·다트 판정이 모두 TableView 상수(원점 기준)로 놓인다.
	# 2026-11-08 사용자 지적 "왜 공중에 카드가 떠 있지?": 에디터에서 game.tscn 의 Table 이 실수로 17cm 아래로
	# 끌려 저장돼 테이블만 내려가고 카드는 제자리에 떠 있었다 → 씬에서 끌려도 실행 때 제자리로 되돌린다.
	table.transform = Transform3D.IDENTITY
	controller.changed.connect(_apply_state)
	controller.dart_thrown.connect(_show_throw)
	controller.dart_redirected.connect(_redirect_throw)
	# [2026-12-19] 카드를 쓴 사람 · 당한 사람의 손짓(카드 시험판은 card_world 를 새로 만들므로 부를 때 찾는다).
	controller.card_played.connect(func(data: Dictionary) -> void: card_world.show_use(data))
	# 왼쪽 버튼을 놓으면: 내 차례 + 던지는 칸 + 과녁 조준이면 점수 투척, 아니면 "그냥 던지기"(_on_throw_requested).
	throw_input.throw_requested.connect(_on_throw_requested)
	# [요청 ⑥] 우클릭 취소 → 1인칭 손이 풀리며 돌아오는 몸짓(_animate_hand).
	throw_input.charge_cancelled.connect(_on_charge_cancelled)
	throw_input.camera = camera
	throw_input.board = table.board
	_view_fov = camera.fov
	$TrajectoryPreview.hide()
	_hand.hide()
	_prepare_hand_fan()


func configure(room: RoomState, local_peer_id: int, connection: NetworkSession = null) -> void:
	session = connection
	controller.configure(room, local_peer_id, session)
	if session != null:
		session.movement_input.connect(_receive_controls)
		session.movement_snapshot.connect(_receive_motion)
		session.game_action.connect(_receive_action)
		session.game_event.connect(_receive_game_event)
	controller.solve_throw = solve_dart
	controller.rebound_contact = _rebound_contact
	controller.check_seated = is_seated
	controller.force_seat = force_seat
	controller.in_throw_zone = can_throw_from
	controller.stun_player = stun_player
	controller.throw_stray = throw_stray
	controller.knock_down = knock_down
	# [요청 ④] 다트가 손님(NPC) 몸에 맞았을 때 손님 반응(방장 LoungeWorld.npc_dart_hit).
	controller.npc_hit = _npc_dart_hit
	_setup_card_world()
	emotes = Emotes.new()
	emotes.name = "Emotes"
	add_child(emotes)
	emotes.setup(self)
	shove = Shove.new()
	shove.name = "Shove"
	add_child(shove)
	shove.setup(self)
	_make_bot_social(room)
	if DisplayServer.get_name() != "headless":
		player_list = PlayerList.new()
		player_list.name = "PlayerList"
		player_list.game = self
		add_child(player_list)
		# 2026-11-28: 자리마다 토큰 코인 더미. 개수는 방장이 보내는 "tokens" 이벤트로 채운다(_apply_tokens).
		token_stacks = TokenStacks.new()
		token_stacks.name = "TokenStacks"
		add_child(token_stacks)
		oche_warning = OcheWarning.new()
		add_child(oche_warning)
		name_plates = NamePlates.new()
		name_plates.game = self
		add_child(name_plates)
		screen_splat = ScreenSplat.new()
		add_child(screen_splat)
		light_dial = LightDial.new()
		light_panel = LightPanel.new()
		light_panel.name = "LightPanel"
		light_panel.dial = light_dial
		add_child(light_panel)
		finale_stage = FinaleStage.new()
		finale_stage.name = "FinaleStage"
		finale_stage.game = self
		add_child(finale_stage)
		controller.finale_event.connect(finale_stage.receive)
	for player in controller.state.players:
		var view := PLAYER_SCENE.instantiate() as PlayerView
		view.name = "Player_%d" % player.peer_id
		_players_root.add_child(view)
		# 차림: 방 정보(봇 무작위 차림 · 방장이 받은 사람 차림). 나는 저장해 둔 내 차림을 바로 입는다(방장에게도 곧 보낸다).
		var room_player: RoomPlayer = room.find_player(player.peer_id)
		view.look = PlayerOutfit.sanitize(room_player.look if room_player != null else {})
		if player.peer_id == local_peer_id and not player.is_bot:
			view.look = PlayerOutfit.sanitize(PlayerWallet.look)
		view.configure(player, 0.0, false, _bots_waiting_in_lobby())
		actors[player.peer_id] = view
		if player.peer_id == local_peer_id:
			camera.cull_mask = 0xfffff & ~(1 << (player.seat + 1))
			if FIRST_PERSON_HAND_3D and DisplayServer.get_name() != "headless":
				_hand.equip(player.seat, int(view.look.shirt), int(view.look.character))
			else:
				_dart_hand.set_seat(player.seat)
	if room.settings.social_lobby:
		lounge = LoungeWorld.new()
		lounge.name = "LoungeWorld"
		add_child(lounge)
		lounge.configure(self)
		if DisplayServer.get_name() != "headless":
			_screen_fx = preload("res://game/card_round/fx/screen_debuff.gd").new()
			add_child(_screen_fx)
			_card_screen = CardScreenEffects.new()
			_card_screen.name = "CardScreenEffects"
			add_child(_card_screen)
			fuse_count = FuseCount.new()
			fuse_count.name = "FuseCount"
			add_child(fuse_count)
			flyers = FlyerPopups.new()
			flyers.name = "FlyerPopups"
			add_child(flyers)
			_wind_streaks = WindStreaks.new()
			_wind_streaks.name = "WindStreaks"
			add_child(_wind_streaks)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if room.settings.tutorial and (session == null or session.is_host()):
		tutorial = Tutorial.new()
		tutorial.name = "Tutorial"
		tutorial.game = self
		add_child(tutorial)
	refresh_lights()
	_apply_state()
	# 내 차림을 방장에게 알린다 → 방장이 모두의 차림을 다시 보낸다(늦게 들어온 사람도 남의 차림을 받는다).
	var me := actors.get(local_peer_id) as PlayerView
	if me != null and not me.identity.is_bot:
		_send_look.call_deferred(me.look, false)
		# 내 토큰 수도 알린다 → 방장이 모두의 개수를 다시 보낸다(늦게 들어온 사람도 남의 코인 더미를 받는다).
		_send_tokens.call_deferred("sync")


## 싱글 플레이(연습 방) 방장만: 봇 수다·헤클링 담당을 붙인다. 튜토리얼에서는 배우는 사람을 방해하지 않게 뺀다.
func _make_bot_social(room: RoomState) -> void:
	if room.settings.solo and not room.settings.tutorial and (session == null or session.is_host()):
		bot_social = BotSocial.new()
		bot_social.name = "BotSocial"
		bot_social.game = self
		add_child(bot_social)


## [2026-11-18 "방 만든 뒤 대기 없애기"] 화면(펍·오락실·사람·소품)은 그대로 두고 새 경기를 맞는다.
## app/main.gd 가 경기 번호가 바뀔 때(경기 시작)와 로비로 돌아올 때 부른다.
## 예전엔 그때마다 경기 화면을 지우고 새로 만들어 펍 1.2초 · 오락실 1.9초 멈췄다.
## 지난 경기 흔적(꽂힌 다트·과녁 배치·손패·쓰러짐·봇 헤클링)만 치운다. 라운지 소품·음악·취기는 그대로 이어진다.
func begin_match(room: RoomState) -> void:
	controller.reset_match(room)
	_clear_darts()
	_flying_dart = null
	_shown_turn = controller.state.turn_id
	_shown_block = ""
	_was_finished = false
	_bot_ready_at = 0.0
	_stun_until.clear()
	_controls.clear()
	# 움직임 번호는 받는 쪽만 처음으로 돌린다(보내는 쪽 번호는 계속 오른다).
	# 방장 화면을 새로 만든 경우(전용 서버)에도 1번부터 다시 받는다.
	_last_motion_sequence = -1
	_throw_kick = 0.0
	_score_starts.clear()
	_stray_starts.clear()
	_held_pull = 0.0
	_released_pull = 0.0
	_cancel_left = 0.0
	_hand_ready = 0.0
	_bob_amount = 0.0
	_board_shake = 0.0
	table.board.show_layout(BoardLayout.new())
	table.board.show_choice(-1)
	for actor: PlayerView in actors.values():
		actor.get_up()
		actor.knockback = Vector3.ZERO
	# 킬로그 반응·카드 받을 때 한 잔: 지난 경기에서 본 줄·라운드를 잊는다(새 경기 1라운드에도 반응하게).
	if emotes != null: emotes._seen_feed.clear()
	if shove != null: shove.reset()
	if lounge != null: lounge._last_deal = -1
	if bot_social != null:
		remove_child(bot_social)
		bot_social.queue_free()
		bot_social = null
	_make_bot_social(room)
	if room.phase != RoomState.Phase.LOBBY:
		# 경기가 시작되면 모두 테이블에 앉아 카드 턴을 맞는다(예전 새로 만들 때와 같다).
		for player in room.players:
			force_seat(player.peer_id)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_apply_state()


## 1인칭 왼손 카드 부채를 카메라에 붙인다. 화면이 없는 서버·검사에서는 만들지 않는다.
func _prepare_hand_fan() -> void:
	if DisplayServer.get_name() == "headless":
		return
	await CardFaces.bake(self)
	if not is_inside_tree():
		return
	_fan = HandFan.new()
	_fan.name = "HandFan"
	camera.add_child(_fan)
	_fan.configure_screen_row(camera)
	_sync_hand_fan()
	# 테이블 매트 카드도 카드 그림을 쓰므로 굽기 뒤에 만든다(굽기 전에 그림을 부르면 단색 그림으로 굳는다).
	seat_cards = SeatCards.new()
	seat_cards.name = "SeatCards"
	add_child(seat_cards)
	seat_cards.show_hands(controller.state.players)
	deck_show = DeckShow.new()
	deck_show.name = "DeckShow"
	deck_show.seat_cards = seat_cards
	add_child(deck_show)
	deck_show.sync(controller.state)
	# 2026-11-08: 덱에서 카드가 닿을 때마다 손 부채(내 것·남의 것)에 그 한 장을 넣는다.
	deck_show.dealt.connect(_on_card_dealt)
	held_cards = HeldCards.new()
	held_cards.name = "HeldCards"
	held_cards.deck_show = deck_show
	add_child(held_cards)
	held_cards.sync(actors, controller.state.players, controller.local_peer_id)
	_warm_card_pipelines()


## 카드가 처음 화면에 나올 때의 멈춤을 방에 들어오는 순간(어차피 읽는 중)으로 당긴다(2026-12-02 "카드 섞을 때 렉").
## 대기실에서는 손패가 비어 있어, 첫 카드 충전 라운드에 앞면·어두운 면·1인칭(조명 없음)·두께 띠·그림자 판·후광 재질이
## 한꺼번에 처음 나왔다 → 그 순간 (1) 띠·그림자 판·후광 텍스처를 GDScript 로 한 픽셀씩 그리고 (2) 재질 종류마다
## 그래픽 파이프라인을 새로 컴파일해서 섞기·나눠 주기 도중 0.1~1.3초 멈췄다(측정: 섞기 단계 파이프라인 컴파일 16번).
## 종류마다 한 장씩 숨긴 카드를 잠깐 붙였다 지운다 — 숨긴 메시도 장면에 들어오면 엔진이 그 재질의 파이프라인을 준비한다.
func _warm_card_pipelines() -> void:
	var holder := Node3D.new()
	holder.name = "CardWarmup"
	holder.visible = false
	add_child(holder)
	for lit: bool in [true, false]:
		var card := CardView.new()
		holder.add_child(card)
		card.set_type(0)
		if not lit:
			card.set_lit(false)
			card.add_depth_cues()
		card.set_glow(1.0)
	# 다 쓴 카드 표시: 페인트 X 판 · 그을림 셰이더(설정에서 고른다).
	for material: Material in [CardView.paint_material(), _burn_material()]:
		var sheet := MeshInstance3D.new()
		sheet.mesh = CardView.plane_mesh()
		sheet.material_override = material
		holder.add_child(sheet)
	# 몇 프레임 뒤 지운다. 이 노드에 묶인 트윈이라 그 사이 방을 나가도 같이 사라진다.
	var tween := holder.create_tween()
	tween.tween_interval(1.0)
	tween.tween_callback(holder.queue_free)


func _burn_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = CardView.burn_shader()
	material.set_shader_parameter("face", CardFaces.face(0))
	return material


## 내 손패를 부채에 맞추고 꺼내 든 카드를 위로 올린다. 스냅샷마다 부르지만 카드가 그대로면 다시 만들지 않는다.
func _sync_hand_fan() -> void:
	if _fan == null:
		return
	var me := controller.state.find_player(controller.local_peer_id)
	var hand: Array[int] = []
	if me != null: hand.assign(me.hand)
	# 카드 충전 라운드: 덱에서 아직 안 날아온 카드(-1)는 부채에 넣지 않는다 → 섞기 뒤 한 장씩 손에 들어온다.
	if me != null and deck_show != null:
		hand = deck_show.visible_hand(me.seat, hand)
	if hand != _shown_hand:
		# 한 장만 빠졌으면(쓰기·뺏김) 그 카드만 치우고 뒤 카드는 옆으로 당긴다. 꺼내 들고 있던 카드면 오른쪽 위 효과 칸으로 날린다.
		var gone: int = _single_removal(_shown_hand, hand)
		# 같은 카드가 붙어 있으면 어느 쪽이 빠졌는지 모른다 → 꺼내 들고 있던 카드가 그 묶음 안이면 그 카드로 본다.
		if gone >= 0:
			var first: int = gone
			while first > 0 and _shown_hand[first - 1] == _shown_hand[gone]:
				first -= 1
			if _fan.lifted_slot >= first and _fan.lifted_slot <= gone:
				gone = _fan.lifted_slot
		if gone >= 0 and _fan.has_card(gone):
			var used_count: int = (me.card_effects.get("used_cards", []) as Array).size() if me != null else 0
			if gone == _fan.lifted_slot and used_count > 0 and lounge_hud != null and lounge_hud.has_method("card_landing"):
				# 카드를 들어 보이는 연출(game/match/cast/card_cast.gd)이 받아 가고, 자기 연출이 따로 있는 카드만 효과 칸으로 날린다.
				if card_world != null and card_world.take_mine(_fan.row_camera, _fan.cards[gone]):
					_fan.cards.erase(gone)
					_fan.lifted_slot = -1
				else:
					_fan.discard(gone, lounge_hud.card_landing(), EffectIcons.LAND_SECONDS)
			else:
				_fan.remove_card(gone)
			_fan.close_gap(gone)
		_shown_hand = hand.duplicate()
		for slot in range(CardHandRules.HAND_LIMIT):
			if slot < hand.size() and hand[slot] >= 0:
				# 바뀐 칸만 새로 놓는다(예전에는 매번 7장을 다 새로 만들어 한꺼번에 튀어 들어왔다).
				if not _fan.has_card(slot) or _fan.cards[slot].type != hand[slot]:
					_fan.set_card(slot, hand[slot])
			else:
				_fan.remove_card(slot)
	var pending_slot: int = me.pending_slot if me != null else -1
	if pending_slot != _fan.lifted_slot:
		if pending_slot >= 0: _fan.lift(pending_slot)
		else: _fan.lower()


## after 가 before 에서 한 장만 빠진 것이면 빠진 자리, 아니면 -1.
static func _single_removal(before: Array[int], after: Array[int]) -> int:
	if after.size() != before.size() - 1:
		return -1
	var gone: int = after.size()
	for i in range(after.size()):
		if before[i] != after[i]:
			gone = i
			break
	for i in range(gone, after.size()):
		if before[i + 1] != after[i]:
			return -1
	return gone


## 덱에서 카드 한 장이 닿았다 → 내 손 부채와 남이 든 부채를 다시 맞춘다(바뀐 칸만 새로 들어온다).
func _on_card_dealt(_seat: int, _index: int) -> void:
	_sync_hand_fan()
	if held_cards != null:
		held_cards.sync(actors, controller.state.players, controller.local_peer_id)


## 다트를 당기거나 던지는 중인가. 이때는 손에 든 카드 소품보다 다트 손이 먼저다(card_world.gd 지팡이).
func throwing_dart() -> bool:
	return throw_input.charging or _throw_kick > 0.0


## 소품 던질 힘(0~1). 우클릭을 안 누르고 있으면 -1. HUD 충전 막대도 이 값을 쓴다.
func prop_charge() -> float:
	if _prop_charge_from < 0.0: return -1.0
	return clampf((Time.get_ticks_msec() / 1000.0 - _prop_charge_from) / PROP_CHARGE_TIME, 0.0, 1.0)


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_jump = false
		_prop_charge_from = -1.0


## 내 손에서 다이너마이트가 터졌다(CardWorld): 화면이 번쩍하고 가장자리가 그을린다.
func show_blast() -> void:
	if _card_screen != null: _card_screen.blast()


## 화면을 클릭했을 때 마우스를 다시 잡아야 하는가.
## [2026-11-26 사용자 "클릭 빼고는 아무 키도 안 먹는다"] 예전에는 '보이는' 상태에서만 다시 잡았다.
## 이동·시점·Space 는 모두 '잡힘'일 때만 듣는데, 포인터 연출(ui/dart_cursor.gd)이 쓰는 '숨김'으로
## 남으면 클릭으로도 빠져나올 수 없어 조작이 통째로 잠겼다 → 잡혀 있지만 않으면 언제든 다시 잡는다.
## 경기 결과 화면에서는 버튼을 눌러야 하므로 포인터를 그대로 둔다.
static func wants_capture(mode: int, phase: int) -> bool:
	return mode != Input.MOUSE_MODE_CAPTURED and phase != MatchState.Phase.FINISHED


func _unhandled_input(event: InputEvent) -> void:
	# 꾸미기 방이 열려 있으면 펍 조작(F·T·Tab·Enter·클릭)은 모두 쉰다 — 방 화면이 자기 입력을 받는다.
	if wardrobe_open():
		return
	# 경기 마무리(벌칙 · 축하) 중에는 건너뛰기 · 던지기만 받는다.
	if finale_stage != null and finale_stage.handle(event):
		get_viewport().set_input_as_handled()
		return
	# T 감정표현 피자판이 먼저 받는다(열려 있으면 마우스 클릭·Esc 도 피자판 것).
	if emotes != null and emotes.handle(event):
		get_viewport().set_input_as_handled()
		return
	if player_list != null and player_list.handle(event):
		get_viewport().set_input_as_handled()
		return
	if lounge != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var id: int = controller.local_peer_id
		var hit: Dictionary = lounge.focus(id)
		if event is InputEventMouseButton and event.pressed:
			# 병·캡슐을 든 채 좌클릭 = 한 모금 / 내가 열기(2026-10-31: 상호작용을 F 로 옮기며 마시기 키를 없앴다).
			# 들고 있으면 다트 투척 입력이 꺼져 있어 겹치지 않는다 → 다트를 던지려면 먼저 내려놓는다.
			if event.button_index == MOUSE_BUTTON_LEFT and lounge.held(id) >= 0:
				lounge.request("drink")
				get_viewport().set_input_as_handled()
				return
			# [2026-12-19 카드 새 조작] 든 카드 쓰기: 좌클릭 = 겨눈 사람에게 · 우클릭 = 나에게(소품을 들고 있으면 소품 던지기가 먼저).
			# 다트를 들고 있는 동안(throw_input.enabled)은 투척 입력이 먼저 받아 여기까지 오지 않는다.
			# 빈손이면 앞사람을 민다. 카드를 들고 있거나 앉아 있으면 아래 카드 쓰기로 넘어간다.
			if event.button_index == MOUSE_BUTTON_LEFT and not throw_input.enabled and shove.click():
				get_viewport().set_input_as_handled()
				return
			if event.button_index == MOUSE_BUTTON_LEFT and not throw_input.enabled and lounge_hud != null and lounge_hud.has_method("click_card"):
				if lounge_hud.click_card():
					get_viewport().set_input_as_handled()
					return
			if event.button_index == MOUSE_BUTTON_RIGHT and lounge.held(id) >= 0:
				# 우클릭을 누르는 동안 힘을 모은다(놓을 때 던진다). 짧게 누르면 살짝 놓기.
				_prop_charge_from = Time.get_ticks_msec() / 1000.0
				get_viewport().set_input_as_handled()
				return
			if event.button_index == MOUSE_BUTTON_RIGHT and not throw_input.enabled and lounge_hud != null and lounge_hud.has_method("click_card"):
				if lounge_hud.click_card(true):
					get_viewport().set_input_as_handled()
					return
		if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and _prop_charge_from >= 0.0:
			lounge.request("throw", prop_charge())
			_prop_charge_from = -1.0
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			# 2026-11-15: 소품 잡기도 F(상호작용 키). 좌클릭은 다트 던지기 전용이 됐다(라운드당 다트 — 아무 때나 던질 수 있다).
			# [요청 ④] "steal" = 돌아다니는 손님 손의 음식·병 뺏기(잡기와 같은 키 · 같은 요청 — 방장이 구별한다).
			if event.keycode == Preferences.interact_key and hit.get("kind") in ["prop", "steal"] and lounge.held(id) < 0:
				lounge.request("take")
				get_viewport().set_input_as_handled()
				return
			if event.keycode == KEY_ENTER and session.room.phase == RoomState.Phase.LOBBY:
				if controller.card_test_active:
					return
				var player: RoomPlayer = session.room.find_player(id)
				if player != null and is_seated(id): session.set_ready(not player.is_ready)
				get_viewport().set_input_as_handled()
				return
			if event.keycode == Preferences.interact_key and not hit.is_empty() and hit.get("kind") not in ["prop", "steal"]:
				match str(hit.kind):
					"monitor":
						if session.is_room_host(): settings_requested.emit("room")
					"power": lounge.request("power")
					"volume": lounge.request("volume")
					"claw", "gacha", "hoop": lounge.request(str(hit.kind), int(hit.get("index", 0)))
					# 도면 v3: 종·럼주통·생맥주 통·연습 과녁·축음기 건드리기(소리 + 흔들림).
					"touch": lounge.request("touch", int(hit.get("index", 0)))
					# 2026-11-15: 당구대 옆 문 = 꾸미기 방.
					"wardrobe": open_wardrobe()
				get_viewport().set_input_as_handled()
				return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if wants_capture(Input.mouse_mode, controller.state.phase):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		if event.keycode == KEY_L and light_panel != null:
			light_panel.toggle()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == Preferences.interact_key and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			request_seat()
		if event.keycode == KEY_SPACE and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			# 앉아 있으면 Space = 일어서기(점프 대신). 
			if is_seated(controller.local_peer_id): request_seat()
			else: _jump = true
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var actor: PlayerView = actors.get(controller.local_peer_id)
		var axes: Vector2 = actor.identity.card_effects.get("reverse_axes", Vector2.ONE) if actor != null else Vector2.ONE
		if _screen_fx != null: axes *= _screen_fx.mouse_factor
		# 민감도 500% 카드: 걸려 있는 동안 마우스가 5배로 움직인다.
		if actor != null: axes *= float(actor.identity.card_effects.get("mouse_scale", 1.0))
		_yaw -= event.relative.x * MOUSE_SENSITIVITY * Preferences.sensitivity * axes.x
		_pitch = clampf(_pitch - event.relative.y * MOUSE_SENSITIVITY * Preferences.sensitivity * axes.y, -1.25, 1.25)


func _physics_process(delta: float) -> void:
	if actors.is_empty():
		return
	_send_elapsed += delta
	if _send_elapsed >= MOTION_INTERVAL:
		_send_elapsed = 0
		var axis := Vector2.ZERO
		var crouch: bool = false
		# Space 를 아직 누르고 있는가 — 떼면 올라가기를 멈춘다(PlayerView._jump_cut, 짧게 = 낮은 점프).
		var jump_held: bool = false
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			axis = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
				float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length()
			crouch = Input.is_physical_key_pressed(KEY_CTRL)
			jump_held = Input.is_physical_key_pressed(KEY_SPACE)
		# 벌칙으로 과녁판에 묶였으면 A·D 가 판을 돌리는 방향이 된다(2026-11-23 사용자 요청).
		# D = 시계 방향(각도가 줄어든다) · A = 반시계. 방향이 바뀔 때만 방장에게 보낸다.
		if strapped_id == controller.local_peer_id:
			var turn: int = -signi(roundi(axis.x))
			if turn != 0 and turn != _punish_turn_sent:
				_punish_turn_sent = turn
				controller.request_punish_spin(turn)
			axis = Vector2.ZERO
		var local: PlayerView = actors.get(controller.local_peer_id)
		if local != null and local.seated and axis.y > 0:
			_yaw -= MOTION_INTERVAL * 0.65
		if is_processing_unhandled_input():
			# [요청 ⑥ 페이크 모션] 충전 정도도 같이 보낸다 → 방장 스냅샷으로 다른 사람 화면의 내 팔이 당겨지고 풀린다.
			send_controls(axis, _yaw, _pitch, _jump, crouch, jump_held, throw_input.timing if throw_input.charging else 0.0)
		_jump = false
		if multiplayer.is_server():
			_motion_sequence += 1
			var poses: Array[Dictionary] = []
			for actor: PlayerView in actors.values():
				poses.append(actor.to_motion())
			if session != null:
				# [2026-12-04 렉·핑] 숫자 배열로 묶어 보낸다(사람당 234 → 48바이트 · NetworkSession.pack_motions).
				var packed: Array = NetworkSession.pack_motions(poses)
				session.receive_movement.rpc(controller.state.match_id, _motion_sequence, packed[0], packed[1])
	if multiplayer.is_server():
		for id: int in actors:
			var actor := actors[id] as PlayerView
			if actor.identity.is_bot:
				if _frozen(id) or (controller.card_test_active and controller.state.active_player().peer_id != id):
					actor.simulate(delta, {})
				else: _drive_bot(actor, delta)
				continue
			var controls: Dictionary = _controls.get(id, {})
			if controller._now() - float(controls.get("at", 0)) > INPUT_TIMEOUT:
				controls = {}
			if _frozen(id): controls = {}
			# 2026-11-07 오락실: 인형뽑기를 조종 중이면 WASD 가 집게 조이스틱이 된다 → 몸은 제자리(고개는 그대로 돌릴 수 있다).
			if lounge != null and lounge.steer_machine(id, controls, delta):
				controls = controls.duplicate()
				controls.move = Vector2.ZERO
				controls.jump = false
			actor.simulate(delta, controls)
			if _controls.has(id):
				_controls[id]["jump"] = false
		# 모두 움직인 뒤에 한 번, 겹친 사람끼리 떼어 놓는다(무대에 나간 몸은 막이 옮긴다).
		if controller.state.phase != MatchState.Phase.FINALE:
			BodySpace.part(actors, delta, _throwing_id(), strapped_id)
	else:
		_predict_local(delta)


## [손님 화면 예측 — 2026-11-26 사용자 "방장 빼면 다 렉 걸린다"] 손님은 자기 몸조차 방장이 보내 줄 때까지
## 움직이지 못했다(조작 전송 0.05초 + 왕복 지연 + 스냅샷 0.05초). 방장과 똑같은 PlayerView.simulate 를
## 자기 화면에서 먼저 돌려 키를 누른 프레임에 바로 걷게 한다. 방장 자리와 크게 어긋나면 _receive_motion 이
## 되돌린다 — 점수·몸 맞기 같은 판정은 여전히 방장 계산 그대로다.
func _predict_local(delta: float) -> void:
	var mine := actors.get(controller.local_peer_id) as PlayerView
	if mine == null or mine.identity.is_bot:
		return
	mine.predicted = true
	var controls: Dictionary = {} if _frozen(controller.local_peer_id) else _controls.get(controller.local_peer_id, {})
	# 쓰러져 있던 시간은 세지 않는다 — 막 일어났을 때 늦게 온 방장의 옛 자리로 끌려가지 않게.
	_still_for = _still_for + delta if (controls.get("move", Vector2.ZERO) as Vector2).is_zero_approx() and not mine.fallen else 0.0
	mine.simulate(delta, controls)
	# 방장과 같은 셈으로 내 몸만 떼어 놓는다 → 사람에게 막혀도 방장 자리와 어긋나지 않는다.
	if controller.state.phase != MatchState.Phase.FINALE:
		BodySpace.part(actors, delta, _throwing_id(), strapped_id, mine)
	if _controls.has(controller.local_peer_id):
		_controls[controller.local_peer_id]["jump"] = false


## 지금 던질 차례인 사람의 peer ID(다트 단계가 아니면 0).
func _throwing_id() -> int:
	var active: MatchPlayer = controller.state.active_player()
	return active.peer_id if active != null and controller.state.phase in MatchController.DART_PHASES else 0


## 봇의 차례 행동(방장만). 자리에서 일어나 투척선까지 걸어가 던지고, 차례가 끝나면 자리로 돌아가 앉는다.
## 사람과 같은 PlayerView.simulate 를 거치므로 이동·충돌·속도 규칙이 같다.
func _drive_bot(actor: PlayerView, delta: float) -> void:
	var state := controller.state
	if _bots_waiting_in_lobby():
		if actor.seated:
			actor.seated = false
			actor.position = TableView.standing_spot(actor.identity.seat)
			actor.look_at(Vector3(TableView.TABLE_CENTER.x, actor.position.y, TableView.TABLE_CENTER.z))
			actor.update_posture()
		actor.simulate(delta, {})
		return
	var active := state.active_player()
	var mine: bool = active != null and active.peer_id == actor.identity.peer_id
	var playing: bool = mine and state.phase in [MatchState.Phase.AIMING, MatchState.Phase.FLIGHT, MatchState.Phase.SETTLING]
	if not playing:
		# 싱글 플레이: 헤클링하러 나간 봇은 bot_social 이 움직인다(앉은 봇은 말 거는 쪽으로 몸만 돌린다).
		if bot_social != null and bot_social.drive(actor, delta):
			return
		_walk_bot_home(actor, delta)
		return
	if actor.seated:
		actor.seated = false
		actor.position = TableView.standing_spot(actor.identity.seat)
		actor.update_posture()
	var spot: Vector3 = BotDriver.throw_spot()
	if not BotDriver.arrived(actor.position, spot):
		# 걸어가는 동안에는 조준 시간을 계속 미룬다 — 선에 선 뒤부터 센다.
		actor.simulate(delta, BotDriver.walk_controls(actor.position, spot))
		_bot_ready_at = controller._now() + BotDriver.AIM_SECONDS
		return
	var controls: Dictionary = BotDriver.aim_controls(actor.position)
	# [2026-12-04 요청 ⑥] 봇도 던지기 직전 BOT_WINDUP 초 동안 팔을 당긴다(사람과 같은 충전 몸짓 — 모든 화면에 보인다).
	if state.phase == MatchState.Phase.AIMING:
		controls["pull"] = clampf(1.0 - (_bot_ready_at - controller._now()) / BOT_WINDUP, 0.0, 1.0)
	actor.simulate(delta, controls)
	if tutorial != null and tutorial.holds_bot():
		_bot_ready_at = controller._now() + BotDriver.AIM_SECONDS
	# 방해 시간에는 던지지 않고 기다린다(방장도 거부한다). 끝나면 그때부터 조준 시간을 센다.
	if state.phase == MatchState.Phase.AIMING and controller.disrupt_left() > 0.0:
		_bot_ready_at = maxf(_bot_ready_at, controller._now() + controller.disrupt_left() + BOT_WINDUP)
	if state.phase == MatchState.Phase.AIMING and controller._now() >= _bot_ready_at:
		controller.bot_throw(BotDriver.random_aim(), BotDriver.random_charge())
		_bot_ready_at = controller._now() + BotDriver.AIM_SECONDS


## 차례가 아닌 봇은 자기 자리로 걸어가 앉는다. 이미 앉아 있으면 건드리지 않는다.
func _walk_bot_home(actor: PlayerView, delta: float) -> void:
	if actor.seated:
		return
	# 의자 한가운데까지 걸어 들어가면 다리가 의자를 뚫는다 → 의자 뒤(일어서는 자리)까지 가서 앉는다(PlayerView STEP_ 이 옮겨 준다).
	var seat: Vector3 = TableView.standing_spot(actor.identity.seat)
	if BodySpace.reached(actor, seat, actors):
		_sit(actor)
		actor.rotation.y = BotDriver.facing_board(actor.position)
		return
	actor.simulate(delta, BotDriver.walk_controls(actor.position, seat))


## jump_held: Space 를 누르고 있는가(빼면 누르고 있는 것 = 최대 높이 점프).
## pull: 던지기 충전 0~1(2026-12-04 — 보이기만. 다른 사람 화면의 팔 자세에 쓴다).
func send_controls(axis: Vector2, yaw: float, pitch: float, jump: bool, crouch: bool, jump_held: bool = true, pull: float = 0.0) -> void:
	_sequence += 1
	# 손님도 자기 조작을 바로 들고 있는다 — 방장 응답을 기다리지 않고 _predict_local 이 먼저 걷게 한다.
	_accept_controls(controller.local_peer_id, _sequence, axis, yaw, pitch, jump, crouch, jump_held, pull)
	if not multiplayer.is_server():
		session.request_movement.rpc_id(1, controller.state.match_id, _sequence, {"move": axis, "yaw": yaw, "pitch": pitch, "jump": jump, "crouch": crouch, "jump_held": jump_held, "pull": pull})


func _receive_controls(sender: int, match_id: int, sequence: int, controls: Dictionary) -> void:
	if match_id != controller.state.match_id:
		return
	if not (controls.get("move") is Vector2 and controls.get("yaw") is float and controls.get("pitch") is float and controls.get("jump") is bool and controls.get("crouch") is bool
			and controls.get("jump_held", true) is bool and controls.get("pull", 0.0) is float):
		return
	_accept_controls(sender, sequence, controls.move, controls.yaw, controls.pitch, controls.jump, controls.crouch, controls.get("jump_held", true),
		controls.get("pull", 0.0))


func _accept_controls(sender: int, sequence: int, axis: Vector2, yaw: float, pitch: float, jump: bool, crouch: bool, jump_held: bool = true,
		pull: float = 0.0) -> void:
	var actor := actors.get(sender) as PlayerView
	if actor == null or actor.identity.is_bot or not axis.is_finite() or not is_finite(yaw) or not is_finite(pitch) or not is_finite(pull):
		return
	var previous: Dictionary = _controls.get(sender, {})
	if sequence <= int(previous.get("sequence", -1)):
		return
	# 자리 비움 확인(MatchController.note_activity): 걷기 · 점프 · 숙이기 · 당기기 · 시점 돌리기 중 하나라도 있으면 조작한 것이다.
	if not axis.is_zero_approx() or jump or crouch or pull > 0.0 \
			or not is_equal_approx(wrapf(yaw, -PI, PI), float(previous.get("yaw", wrapf(yaw, -PI, PI)))) \
			or not is_equal_approx(clampf(pitch, -1.25, 1.25), float(previous.get("pitch", clampf(pitch, -1.25, 1.25)))):
		controller.note_activity(sender)
	_controls[sender] = {"sequence": sequence, "move": axis.limit_length(), "yaw": wrapf(yaw, -PI, PI),
		"pitch": clampf(pitch, -1.25, 1.25), "jump": jump or bool(previous.get("jump", false)),
		"crouch": crouch, "jump_held": jump_held, "pull": clampf(pull, 0.0, 1.0), "at": controller._now()}


func _receive_motion(match_id: int, sequence: int, poses: Array) -> void:
	if match_id != controller.state.match_id or sequence <= _last_motion_sequence:
		return
	_last_motion_sequence = sequence
	for pose: Dictionary in poses:
		var id: int = int(pose.id)
		if not actors.has(id):
			continue
		var actor := actors[id] as PlayerView
		if id == controller.local_peer_id and not multiplayer.is_server() and _trusts_prediction(actor, pose):
			actor.keep_predicted_motion(pose)
			_settle_drift(actor, pose)
		else:
			actor.apply_motion(pose)


## 내가 예측한 자리를 그대로 믿어도 되는가. 걷는 동안 스냅샷은 늘 왕복 지연만큼 뒤처져 오므로
## 그 정도 차이는 정상이다. 가만히 서 있는데 어긋났거나 그보다 크게 벌어졌으면 내가 모르는 일이
## 벌어진 것이다(피격으로 밀림·스턴·자리 앉기·쓰러짐) → 방장 자리를 따른다.
func _trusts_prediction(actor: PlayerView, pose: Dictionary) -> bool:
	if actor.fallen or actor.seated or bool(pose.get("seated", false)):
		return false
	# 이속 증가 카드로 빨라진 만큼 스냅샷도 더 뒤처져 온다.
	return actor.position.distance_to(pose.position as Vector3) <= PREDICT_TRUST * maxf(1.0, float(actor.identity.card_effects.get("move_scale", 1.0)))


## 나도 방장 쪽 나도 멈춰 섰는데 자리가 다르면(걷는 사이 어느 한쪽이 끊겼다) 방장 자리로 스르르 다가간다.
## 2026-12-21 전용 서버 시험에서 0.8m 어긋난 채 그대로 남았다 — 다트와 투척선 판정은 방장이 아는 자리로 하므로
## 내 눈에는 선 뒤인데 못 던지거나 다트가 옆에서 나간다. 위아래는 건드리지 않는다(제자리 점프를 끌어내리지 않게).
func _settle_drift(actor: PlayerView, pose: Dictionary) -> void:
	if _still_for < SETTLE_AFTER or (pose.velocity as Vector3).length() > 0.05:
		return
	var gap: Vector3 = (pose.position as Vector3) - actor.position
	actor.position += Vector3(gap.x, 0.0, gap.z) * SETTLE_STEP


func request_seat() -> void:
	if multiplayer.is_server():
		_accept_seat(controller.local_peer_id)
	else:
		session.request_game_action.rpc_id(1, "seat", [controller.state.match_id])


func _receive_action(sender: int, action: String, payload: Array) -> void:
	if action == "seat" and payload.size() == 1 and payload[0] == controller.state.match_id:
		_accept_seat(sender)
	elif action == "look":
		_accept_look(sender, payload)
	elif action == "tokens":
		_accept_tokens(sender, payload)


# ─────────────────────────────── 꾸미기 방(2026-11-15) ───────────────────────────────

## 꾸미기 방에 들어갈 수 없는(또는 있으면 바로 나와야 하는) 때: 쓰러짐 · 앉음 · 내 조준 차례 · 테이블 집합 · 경기 끝.
## → 방에 있느라 차례·집합을 놓치는 일이 없다(게임에 지장 없게).
func _wardrobe_blocked(local: PlayerView) -> bool:
	var state := controller.state
	var own_turn: bool = state.active_player() != null and state.active_player().peer_id == controller.local_peer_id
	return local.fallen or local.seated or state.phase in [MatchState.Phase.TABLE, MatchState.Phase.FINISHED, MatchState.Phase.FINALE] \
		or (own_turn and state.phase == MatchState.Phase.AIMING)


## 문에서 F: 화면이 검게 바뀌며 탈의실로 들어간다. 몸은 문 앞에 남고(마우스가 풀려 이동 입력 0) 이름표에 "꾸미는 중".
func open_wardrobe() -> void:
	var local := actors.get(controller.local_peer_id) as PlayerView
	if wardrobe_open() or local == null or _wardrobe_blocked(local):
		return
	wardrobe = Wardrobe.new()
	wardrobe.name = "Wardrobe"
	wardrobe.seat = local.identity.seat
	wardrobe.look = local.look.duplicate()
	wardrobe.closed.connect(_on_wardrobe_closed)
	# 페이드가 끝나 closed 가 오는 길 말고도, 어떤 이유로든 노드가 트리에서 빠지면 참조를 놓는다.
	wardrobe.tree_exited.connect(_forget_wardrobe)
	add_child(wardrobe)
	_prop_charge_from = -1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_send_look(local.look, true)


## 탈의실에서 나왔다: 내 화면에 바로 입히고 · 다음 판을 위해 저장하고 · 방장에게 보낸다.
## 꾸미기 방이 지금 정말로 열려 있는가. 지워진 노드는 GDScript 에서 null 이 아니므로 꼭 이걸로 본다.
## [2026-11-26 사용자 "앉아서 엔터 누르는 순간 다트 던지기 빼고 아무 키도 안 먹는다"]
## 방이 닫히는 길은 _process 페이드가 끝나며 보내는 closed 신호 하나뿐이었다(close_now 는 부르는 데가 없다).
## 그 신호 없이 노드가 지워지면 wardrobe 가 지워진 객체를 가리킨 채 남아 _unhandled_input 이 통째로 쉬었다
## → 시점·이동·Space·F·Enter 가 전부 죽고, _input 으로 받는 다트 던지기만 살아남는다.
func wardrobe_open() -> bool:
	if wardrobe != null and not is_instance_valid(wardrobe):
		wardrobe = null
	return wardrobe != null


## 꾸미기 방 노드가 트리에서 빠지면 참조를 놓는다(페이드가 끝나지 못한 경우까지).
func _forget_wardrobe() -> void:
	wardrobe = null


func _on_wardrobe_closed(look: Dictionary) -> void:
	wardrobe = null
	var clean: Dictionary = PlayerOutfit.sanitize(look)
	PlayerWallet.look = clean
	PlayerWallet.save()
	var local := actors.get(controller.local_peer_id) as PlayerView
	if local != null:
		local.wear(clean)
		# 1인칭 팔도 같은 차림(옷 색 소매 · 캐릭터 피부).
		_hand.set_look(int(clean.shirt), int(clean.character))
	_send_look(clean, false)
	# 꾸미기 방에서 물건을 샀으면 토큰이 줄었다 → 내 코인 더미가 김처럼 증발하며 줄어든다(모두의 화면에서).
	if PlayerWallet.tokens != int(token_counts.get(controller.local_peer_id, PlayerWallet.tokens)):
		_send_tokens("shop")
	if is_inside_tree() and DisplayServer.get_name() != "headless" and controller.state.phase != MatchState.Phase.FINISHED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _send_look(look: Dictionary, in_wardrobe: bool) -> void:
	var payload: Array = [controller.state.match_id, PlayerOutfit.sanitize(look), in_wardrobe]
	if multiplayer.is_server():
		_accept_look(controller.local_peer_id, payload)
	elif session != null:
		session.request_game_action.rpc_id(1, "look", payload)


## 방장: 차림 하나를 받아 검사(칸 번호를 목록 안으로)하고 모두의 차림 + 꾸미는 중 명단을 다시 보낸다.
func _accept_look(sender: int, payload: Array) -> void:
	if payload.size() != 3 or int(payload[0]) != controller.state.match_id or not (payload[1] is Dictionary):
		return
	var actor := actors.get(sender) as PlayerView
	if actor == null or actor.identity.is_bot:
		return
	var clean: Dictionary = PlayerOutfit.sanitize(payload[1])
	if bool(payload[2]): _dressing[sender] = true
	else: _dressing.erase(sender)
	var looks: Dictionary = {}
	for id: int in actors:
		looks[id] = clean if id == sender else (actors[id] as PlayerView).look
	var data := {"match_id": controller.state.match_id, "looks": looks, "dressing": _dressing.keys()}
	_apply_looks(data)
	if session != null:
		session.receive_game_event.rpc("looks", data)


## 모든 화면: 방장이 보낸 차림을 입히고(바뀐 사람만 부품을 갈아 끼운다) "꾸미는 중" 표시를 맞춘다.
func _apply_looks(data: Dictionary) -> void:
	var looks: Variant = data.get("looks", {})
	var dressing: Variant = data.get("dressing", [])
	if not (looks is Dictionary) or not (dressing is Array):
		return
	for key: Variant in looks:
		var id: int = int(key)
		var actor := actors.get(id) as PlayerView
		if actor == null:
			continue
		var clean: Dictionary = PlayerOutfit.sanitize(looks[key])
		actor.wear(clean)
		if id == controller.local_peer_id:
			_hand.set_look(int(clean.shirt), int(clean.character))
		var room_player: RoomPlayer = session.room.find_player(id) if session != null else null
		if room_player != null:
			room_player.look = clean
	for id: int in actors:
		(actors[id] as PlayerView).set_dressing((dressing as Array).has(id))


func _accept_seat(sender: int) -> void:
	var actor := actors.get(sender) as PlayerView
	if actor == null or actor.identity.is_bot or actor.fallen:
		return
	controller.note_activity(sender)
	var now: float = controller._now()
	if now - float(_last_seat_request.get(sender, -1.0)) < 0.2:
		return
	_last_seat_request[sender] = now
	if actor.seated:
		actor.seated = false
		if session != null and session.room.phase == RoomState.Phase.LOBBY:
			session._accept_ready(sender, false)
		actor.position = TableView.standing_spot(actor.identity.seat)
		actor.update_posture()
	elif can_sit(sender):
		_sit(actor)


## 테이블 집합 제한시간이 끝났을 때 방장이 거리와 관계없이 자리로 옮긴다(MatchController._close_table).
func _bots_waiting_in_lobby() -> bool:
	return session != null and session.room.phase == RoomState.Phase.LOBBY and controller.state.phase == MatchState.Phase.WAITING and not controller.card_test_active


func force_seat(id: int) -> void:
	var actor := actors.get(id) as PlayerView
	if actor != null and not actor.seated:
		_sit(actor)


func _sit(actor: PlayerView) -> void:
	actor.seated = true
	actor.crouched = false
	actor.position = TableView.seat_spot(actor.identity.seat)
	actor.velocity = Vector3.ZERO
	actor.update_posture()


## 내가 앉는 순간 한 번: 테이블 가운데를 보고 SEATED_LOOK_PITCH 만큼 내려다본다(매트 카드가 화면에 들어온다).
## 앉아 있는 동안에는 건드리지 않는다 — 고개는 마우스로 자유롭게 돌린다.
func _face_table_on_sit(local: PlayerView) -> void:
	if local.seated and not _was_seated:
		var toward: Vector3 = TableView.TABLE_CENTER - local.global_position
		# 이 노드들의 정면은 -Z 다 → 정면이 toward 를 보게 하는 yaw = atan2(-x, -z).
		_yaw = atan2(-toward.x, -toward.z)
		_pitch = SEATED_LOOK_PITCH
	_was_seated = local.seated


func can_sit(id: int) -> bool:
	var actor := actors.get(id) as PlayerView
	if actor == null:
		return false
	return actor.position.distance_to(TableView.seat_spot(actor.identity.seat)) <= TableView.SEAT_DISTANCE and absf(actor.velocity.y) < 0.5


func is_seated(id: int) -> bool:
	var actor := actors.get(id) as PlayerView
	return actor != null and actor.seated


## 지금 서 있는 자리에서 던질 수 있는지. 라운지(테이블 쪽)에서는 못 던진다.
func can_throw_from(id: int) -> bool:
	var actor := actors.get(id) as PlayerView
	return actor != null and TableView.in_throw_zone(actor.position) and (lounge == null or not lounge.is_stunned(id))


## 1인칭 손: 충전하면 팔꿈치를 축으로 얼굴 쪽으로 당겨 촉이 들리고(최대 충전이면 살짝 떨림),
## 놓으면 아래팔을 뻗으며 손목을 꺾고 손가락을 편 뒤 아래로 떨어진다(곡선 = art/characters/first_person_throw.gd).
## 다음 다트가 있으면 그 다트를 쥐고 다시 올라온다.
## 과녁도 다트가 꽂히면 잠깐 움찔한다. 둘 다 내 화면 연출이고 판정 좌표는 그대로다.
## [2026-12-04 요청 ⑥] ready = 지금 겨눌 수 있는가(내 차례 · 투척 구역). 아니면 다트를 허리 높이로 들고 다니고,
## 걸으면 손이 아주 조금 들썩이며, 우클릭 취소면 당긴 손이 부드럽게 풀려 돌아온다.
func _animate_hand(delta: float, ready: bool = true) -> void:
	_throw_kick = maxf(0.0, _throw_kick - delta / FirstPersonThrow.KICK_SECONDS)
	# 거절되거나 경기 전환 중 사라진 발의 촉을 다음 투척에 쓰지 않는다.
	if _throw_kick <= 0.0:
		_score_starts.clear()
		_stray_starts.clear()
	_board_shake = maxf(0.0, _board_shake - delta * 4.0)
	var me: MatchPlayer = controller.state.find_player(controller.local_peer_id)
	# "카드 던지기"를 꺼내 들면 다트 대신 그 카드를 오른손에 던질 자세로 든다(_carries_dart 와 같은 조건 — 남이 보는 몸도 같다).
	var local := actors.get(controller.local_peer_id) as PlayerView
	var throw_card: bool = DartDress.holds_throw_card(me) and local != null and _carries_dart(local)
	var reload: bool = throw_input.enabled or throw_card
	if throw_input.charging:
		_held_pull = throw_input.timing
		_cancel_left = 0.0
		# 팔로 스루 중에 다음 다트를 당기기 시작하면 바로 다시 쥐고 올라오는 구간으로 넘긴다.
		_throw_kick = minf(_throw_kick, 1.0 - FirstPersonThrow.RISE_START)
	elif _cancel_left > 0.0 and _throw_kick <= 0.0:
		_cancel_left = maxf(0.0, _cancel_left - delta / CANCEL_SECONDS)
		_held_pull = _cancel_curve(1.0 - _cancel_left) * _cancel_from
	elif _throw_kick <= 0.0:
		_held_pull = move_toward(_held_pull, 0.0, delta * 4.0)
	var pull: float = throw_input.timing if throw_input.charging else 0.0
	# 준비 자세: 겨눌 수 있거나 · 충전 중이거나 · 던지는 몸짓 중. 취소하는 동안은 잠깐 들고 다니기 쪽으로 내려간다.
	var ready_goal: float = 1.0 if ready or throw_card or throw_input.charging or _throw_kick > 0.0 else 0.0
	_hand_ready = lerpf(_hand_ready, ready_goal, 1.0 - exp(-HAND_READY_RATE * delta))
	var dip: float = CANCEL_DIP * sin(PI * (1.0 - _cancel_left)) if _cancel_left > 0.0 else 0.0
	var carry: float = clampf(1.0 - _hand_ready + dip, 0.0, 1.0)
	var motion: float = 0.3 if Preferences.reduced_motion else 1.0
	var large: bool = me != null and bool(me.card_effects.get("large", false))
	var first_person: bool = first_person_view()
	# [요청 ⑤] 소품을 들고 있으면(그동안 다트 입력은 꺼진다 — hands_free) 1인칭 손이 그 소품을 쥔다.
	var prop_pose: Dictionary = _held_prop_pose() if first_person_prop_hand() else {}
	var dart_hand: bool = reload or _throw_kick > 0.0
	# 가리키기(T): 충전·던지기가 늘 먼저다. 다트를 들고 있었으면 그 손을 먼저 내리고(POINT_SWAP 까지) 가리키는 손을 올린다.
	var pointing: float = local.point_progress() if local != null and prop_pose.is_empty() and not throw_input.charging and _throw_kick <= 0.0 else 0.0
	var diving: bool = local != null and local.tackling()
	_tackle_low = move_toward(_tackle_low, float(diving), delta / (TACKLE_SWAP if diving else TACKLE_BACK)) if dart_hand or diving else 0.0
	var pushing: Array = local.card_gesture() if local != null else ["", 0.0]
	var shoving: bool = pushing[0] == "shove" and not dart_hand
	var show_hand: bool = is_visible_in_tree() and first_person and (diving or dart_hand or shoving or pointing > 0.0 or not prop_pose.is_empty())
	_hand.visible = FIRST_PERSON_HAND_3D and _hand.arm != null and show_hand
	_dart_hand.visible = not FIRST_PERSON_HAND_3D and show_hand
	var now: float = Time.get_ticks_msec() / 1000.0
	var tremble := Vector2.ZERO
	if throw_input.charging and not Preferences.reduced_motion:
		tremble = Vector2(sin(now * 36.0), cos(now * 41.0)) * pull * pull
	# 수전증이면 손도 조준점과 같이 떨린다.
	tremble += throw_input.jitter * HAND_SHAKE
	var shown_pull: float = _held_pull if _throw_kick <= 0.0 else pull
	if _hand.visible:
		_hand.follow_light(camera, delta)
	if _hand.visible and not prop_pose.is_empty():
		_hand.hold_prop(prop_pose, delta)
	elif _hand.visible and diving and (_tackle_low >= 1.0 or not dart_hand):
		_hand.reach_out(local.tackle_reach(), Vector3.ZERO)
	elif _hand.visible and shoving:
		_hand.push_palm(float(pushing[1]), _walk_bob(delta, motion))
	elif _hand.visible and pointing > (POINT_SWAP if dart_hand else 0.0):
		var raise: float = inverse_lerp(POINT_SWAP, 1.0, pointing) if dart_hand else pointing
		_hand.point_finger(raise, _walk_bob(delta, motion))
	elif _hand.visible:
		# 비행 중에는 입력이 잠겨도 여분이 있으면 0.52초부터 다음 다트를 들어 올린다.
		var next_dart: bool = me.darts > 0 if _throw_kick > 0.0 and not _card_kick else reload
		# 카드를 던진 손은 놓는 순간까지 그 카드를 쥐고 있다(카드는 이미 손패에서 빠졌다).
		_hand.wear_dart({"card": true} if _card_kick and _throw_kick > 1.0 - FirstPersonThrow.RISE_START else DartDress.held_look(me))
		# 에임 흔들림: 다트를 쥔 손이 조준점과 같이 떠다닌다(놓을 때 다트 촉 자리 release_start 도 따라간다).
		var sway: Vector2 = throw_input.sway_offset() * HAND_SHIFT_SCREEN / maxf(get_viewport().get_visible_rect().size.y, 1.0)
		_hand.animate(delta, shown_pull, _throw_kick, _released_pull, next_dart, large, motion, tremble + sway, carry,
			_walk_bob(delta, motion) + Vector3.DOWN * POINT_LOWER * maxf(smoothstep(0.0, POINT_SWAP, pointing), smoothstep(0.0, 1.0, _tackle_low)))
	elif _dart_hand.visible:
		_dart_hand.pose(maxf(shown_pull, 0.0), _throw_kick, _released_pull, reload, large, motion)
		_dart_hand.position += tremble * _dart_hand.scale.x * 3.0
	camera.rotation.x += FirstPersonThrow.recoil(_throw_kick) * 0.02 * motion
	# 흔들릴 때만 옮긴다 — 같은 자리라도 다시 넣으면 판 부품 약 380개의 자리를 매 프레임 새로 셈한다(2026-12-16 렉).
	var board_at: Vector3 = Vector3.UP * TableView.BOARD_CENTER.y + Vector3.FORWARD * 0.003 * _board_shake
	if table.board.position != board_at:
		table.board.position = board_at


## [요청 ①] 투척선 알림에 이번 프레임 상태를 넣는다(보이기만 — 판정은 can_throw_from).
##   바닥 띠 = 지금 겨누는 차례인 사람의 발 위치(모든 화면 같은 모습) · 배지 = 내 차례인데 내가 넘었을 때만.
##   남의 차례에 선 앞에 선 사람은 몸으로 막는 중이라 반칙이 아니다 → 작은 민트 글자만.
func _show_oche_warning(local: PlayerView, own_turn: bool, delta: float) -> void:
	var state := controller.state
	var aiming_phase: bool = state.phase == MatchState.Phase.AIMING and state.punish_target != controller.local_peer_id
	var floor_level: int = OcheWarning.Level.CLEAR
	var active := state.active_player()
	if aiming_phase and active != null and actors.has(active.peer_id):
		var thrower := actors[active.peer_id] as PlayerView
		if not thrower.seated:
			floor_level = OcheWarning.level_of(thrower.position)
	var standing: bool = not local.seated and not local.fallen
	_oche_over_me = own_turn and aiming_phase and standing and OcheWarning.level_of(local.position) == OcheWarning.Level.OVER
	var blocking: bool = not own_turn and standing and state.phase in MatchController.DART_PHASES and TableView.in_block_zone(local.position)
	if oche_warning != null:
		oche_warning.show_state(delta, floor_level, _oche_over_me, blocking)


## HUD 가 읽는다: 내 차례인데 투척선을 넘어 서 있는가(충전 막대를 회색으로 바꿔 "점수 투척이 아님"을 보인다).
func oche_over() -> bool:
	return _oche_over_me


## 내가 던졌다는 응답이 오면 1인칭 던지기 몸짓을 시작한다(놓을 때 당긴 자세에서 출발).
## 1인칭 시선 각도(x = 좌우, y = 위아래). 마우스가 움직이는 대로 매 프레임 갱신되며 카메라가 쓰는 값 그대로다.
## 몸 각도(PlayerView.rotation.y·pitch)는 조작 전송 주기(MOTION_INTERVAL)에만 갱신되므로, 눈앞에 크게 보이는 것은
## 몸이 아니라 이 값을 따라야 화면과 같이 돈다.
func look_angles() -> Vector2:
	return Vector2(_yaw, _pitch)


## 내 화면이 1인칭인가(경기 카메라가 켜져 있고 내 몸 렌더 층을 빼고 그린다).
func first_person_view() -> bool:
	var me: MatchPlayer = controller.state.find_player(controller.local_peer_id) if controller != null else null
	return me != null and camera.is_current() and not camera.get_cull_mask_value(me.seat + 2)


## [요청 ⑤] 1인칭 손이 소품을 쥐어 보여 줄 수 있는가. true 면 LoungeWorld 가 경기 세계의 내 소품을 숨긴다
## (1인칭 3D 손이 없는 실행 — 헤드리스·2D 손 설정 — 에서는 예전처럼 눈앞에 떠 있는 소품을 그대로 둔다).
func first_person_prop_hand() -> bool:
	return FIRST_PERSON_HAND_3D and _hand != null and _hand.arm != null and is_visible_in_tree() and first_person_view()


## 내 1인칭 손이 든 낚싯대 끝(월드). 안 들고 있으면 INF.
func first_person_rod_tip() -> Vector3:
	return _hand.prop_point(camera, "Tip") if first_person_prop_hand() and _hand.visible else Vector3.INF


## [요청 ⑤] 내가 든 소품을 1인칭 손에 넘길 값(first_person_hand_view.hold_prop). 안 들고 있으면 빈 사전.
func _held_prop_pose() -> Dictionary:
	var me := actors.get(controller.local_peer_id) as PlayerView
	if me != null and card_world != null:
		var rod: Dictionary = card_world.first_person_rod(me)
		if not rod.is_empty(): return rod
	if lounge == null: return {}
	var index: int = lounge.held(controller.local_peer_id)
	if index < 0 or index >= lounge.visuals.size(): return {}
	var object: Dictionary = lounge.objects[index]
	var spec: Dictionary = lounge.HOLDS.get(object.kind, {})
	if spec.is_empty(): return {}
	return {"source": lounge.visuals[index], "grasp": spec.grasp, "tilt": spec.tilt, "wide": spec.wide, "weight": spec.weight, "fp": spec.get("fp", null),
		"drink": CharacterRig.drink_curve(lounge.drink_progress(object, lounge.now())), "charge": prop_charge(), "look": look_angles()}


## [2026-12-04 요청 ⑥] 우클릭으로 충전을 취소했다 → 그때 당긴 정도에서 풀리기 시작한다.
func _on_charge_cancelled() -> void:
	_cancel_from = _held_pull
	_cancel_left = 1.0 if _cancel_from > 0.02 else 0.0


## 취소 복귀 곡선(u = 0 → 1): 1 에서 빠르게 풀려 0 을 살짝 지나(음수 = 준비 자리보다 앞으로) 0 으로 가라앉는다.
static func _cancel_curve(u: float) -> float:
	var t: float = clampf(u, 0.0, 1.0)
	var release: float = pow(1.0 - t, 3.0)
	return release - CANCEL_OVERSHOOT * sin(PI * t) * (1.0 - t) * 2.0


## [2026-12-04 요청 ⑥] 걸을 때 1인칭 손이 들썩이는 양(마인크래프트 손 흔들림처럼 아주 작게).
## 위상은 걷는 속도 × 시간(= 걸은 거리)으로 돈다 → 속도 카드·숙이기에도 걸음과 맞고, 화면이 잠깐 끊겨도 튀지 않는다.
## 멈추면 세기가 줄어 제자리로 돌아오고, 충전 중에는 겨누기가 흔들리지 않게 거의 멈춘다. '움직임 줄이기'면 motion(0.3)만큼.
func _walk_bob(delta: float, motion: float) -> Vector3:
	var mine := actors.get(controller.local_peer_id) as PlayerView
	if mine == null or delta <= 0.0:
		return Vector3.ZERO
	var speed: float = Vector2(mine.velocity.x, mine.velocity.z).length()
	var walking: bool = not mine.seated and not mine.fallen and mine.is_on_floor() and speed > 0.3
	_bob_phase = fmod(_bob_phase + speed * delta * BOB_PER_METER, TAU)
	_bob_amount = lerpf(_bob_amount, minf(1.0, speed / PlayerView.SPEED) if walking else 0.0, 1.0 - exp(-6.0 * delta))
	var steady: float = 1.0 - 0.8 * (throw_input.timing if throw_input.charging else 0.0)
	var amount: float = _bob_amount * steady * motion
	return Vector3(sin(_bob_phase) * BOB_SIDE, -absf(cos(_bob_phase)) * BOB_LIFT + BOB_LIFT * 0.5, 0.0) * amount


func _start_throw_kick() -> void:
	_released_pull = _held_pull
	_throw_kick = 1.0
	_card_kick = false


## 내가 "카드 던지기"를 썼다(CardWorld._launch): 1인칭 손이 다트를 던질 때와 같은 몸짓으로 카드를 놓는다.
func show_card_throw() -> void:
	_released_pull = CARD_THROW_PULL
	_throw_kick = 1.0
	_card_kick = true


## 충전 확대(줌인·줌아웃). 망원경 카드가 정한 화각 위에 곱한다 — 화각은 매 프레임 _view_fov 에서 다시 시작하므로 쌓이지 않는다.
## N% 확대 = 같은 장면이 (1 + N)배로 보인다 → 화각 절반의 tan 을 (1 + N)으로 나눈다. 조준은 화면 가운데 광선이라 화각과 무관하다.
## '움직임 줄이기' 설정이면 확대하지 않는다.
func _apply_charge_zoom(delta: float) -> void:
	var target: float = 0.0
	if throw_input.charging and not Preferences.reduced_motion:
		target = lerpf(CHARGE_ZOOM_START, CHARGE_ZOOM_FULL, throw_input.timing)
	_charge_zoom = lerpf(target, _charge_zoom, exp(-CHARGE_ZOOM_RATE * delta))
	if _charge_zoom > 0.0001:
		camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(camera.fov) * 0.5) / (1.0 + _charge_zoom)))


func _process(delta: float) -> void:
	var local := actors.get(controller.local_peer_id) as PlayerView
	if local == null:
		return
	var state := controller.state
	var own_turn: bool = state.active_player() != null and state.active_player().peer_id == controller.local_peer_id
	# 꾸미기 방에 있는데 내 차례·테이블 집합·쓰러짐이 오면 바로 나온다(고른 것은 입고 나온다).
	if wardrobe_open() and _wardrobe_blocked(local):
		wardrobe.close()
	_face_table_on_sit(local)
	# 태클 중이면 엎드려 미끄러지는 머리 자리로 내려간다(2026-12-12, PlayerView.tackle_view_offset).
	# 앉고 설 때는 보이는 몸과 같이 옮겨 간다(2026-12-20, step_view_offset).
	camera.position = local.eye_position() + local.tackle_view_offset() + local.step_view_offset()
	# 엿보기(앉아서 A·D): 몸이 기운 쪽으로 화면도 기운다(레식 기울이기). 마시는 중이면 고개가 뒤로 젖혀진다.
	camera.h_offset = 0.0
	camera.rotation = Vector3(_pitch + local.drink_pose_tilt() * PlayerView.DRINK_LOOK_UP, _yaw, local.peek_roll() + shove.view_roll(delta))
	camera.fov = _view_fov
	# 쓰러진 동안: 1인칭을 잠깐 3인칭으로 — 쓰러진 내 몸을 뒤에서 내려다본다(내 몸 레이어도 보이게).
	camera.cull_mask = 0xfffff if local.fallen else 0xfffff & ~(1 << (local.identity.seat + 1))
	if local.fallen:
		var center: Vector3 = local.fallen_center()
		# 지뢰에 날아가 높이 떠 있으면 조금 더 물러나 사람 눈높이에서 올려다본다(카메라가 천장 속으로 따라 올라가지 않게).
		var high: float = smoothstep(1.2, 3.0, center.y)
		var want: Vector3 = center + Basis(Vector3.UP, _yaw) * Vector3.BACK * lerpf(FALL_CAMERA_BACK, FALL_CAMERA_FAR, high)
		want.y = lerpf(center.y + FALL_CAMERA_UP, FALL_CAMERA_EYE, high)
		# 벽·바 카운터에 막히면 그 앞까지만 물러난다(카메라가 벽 속에 들어가 화면이 한 색으로 덮이지 않게).
		var from := Vector3(center.x, minf(center.y + 0.4, TableView.CEILING_HEIGHT - 0.3), center.z)
		var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, want, 1))
		if not wall.is_empty():
			want = wall.position + (from - (wall.position as Vector3)).normalized() * 0.25
		camera.position = want
		camera.look_at(center, Vector3.UP)
	var dizzy: float = float(local.identity.card_effects.get("dizzy", 0.0))
	if Preferences.visual_effects and dizzy > 0:
		var strength: float = dizzy * (0.15 if Preferences.reduced_motion else 1.0)
		var time: float = Time.get_ticks_msec() / 1000.0
		# 2026-11-28 사용자 요청: 좌우로 20% 더 기울게(15° → 18°).
		camera.rotation.z += sin(time * 1.7) * deg_to_rad(18.0) * strength
		camera.h_offset = sin(time * 1.13) * 0.12 * strength
	# 화면 카드(정전·딸꾹질·유체이탈·망원경·원샷). 조준(아래 aim_at)보다 먼저 — 카메라가 흔들리면 조준도 흔들린다.
	if _card_screen != null:
		_card_screen.apply(camera, local, state.active_player(), delta)
		# 수전증: 조준점이 화면 가운데에서 벗어난다(조준 · 구역 고르기 · 조준점 그림이 같이 움직인다).
		throw_input.jitter = _card_screen.aim_shake
		DartDress.fuse = controller.fuse_left()
		fuse_count.show_left(DartDress.fuse if own_turn and not local.fallen else -1.0)
		flyers.watch(bool(local.identity.card_effects.get("flyers", false)), wardrobe_open())
	if light_dial != null:
		light_dial.tick(_card_screen != null and _card_screen.holds_lights())
	if _wind_streaks != null:
		var thrower: MatchPlayer = state.active_player() if state.phase in MatchController.DART_PHASES else null
		var push: float = float(thrower.card_effects.get("push", 0.0)) if thrower != null and Preferences.visual_effects else 0.0
		_wind_streaks.show_wind(push, delta)
	_apply_charge_zoom(delta)
	_punish_camera()
	if seat_cards != null:
		seat_cards.show_peek(local, delta)
	if lounge != null:
		var amount: float = lounge.intoxication_amount(controller.local_peer_id)
		if Preferences.visual_effects and not Preferences.reduced_motion:
			camera.rotation.z += sin(Time.get_ticks_msec() / 780.0) * amount * 0.025
		if _screen_fx != null:
			_screen_fx.drowsy = Preferences.visual_effects and bool(local.identity.card_effects.get("drowsy", false))
			_screen_fx.penalty = (3 if amount > 1.4 else int(local.identity.card_effects.get("hit_penalty", 0))) if Preferences.visual_effects else 0
			if Preferences.visual_effects and not Preferences.reduced_motion: camera.rotation.z += sin(Time.get_ticks_msec() / 800.0) * _screen_fx.sway * 0.035
		if _last_quality != Preferences.render_key():
			_last_quality = Preferences.render_key()
			Preferences.apply_3d_quality(get_viewport())
		for actor: PlayerView in actors.values():
			var identity: RoomPlayer = session.room.find_player(actor.identity.peer_id)
			actor.ready_pose = session.room.phase == RoomState.Phase.LOBBY and identity != null and identity.is_ready and not identity.is_bot
		var current: MatchPlayer = state.active_player()
		if current != null:
			table.board.show_layout(current.layout)
	_show_chaos(delta)
	# 마무리 무대가 켜져 있으면 화면은 무대 카메라가 맡는다 → 조준과 1인칭 손을 쉬게 하고 나머지는 하지 않는다.
	if finale_stage != null and finale_stage.live:
		throw_input.enabled = false
		_animate_hand(delta, false)
		_free_mouse_at_result(state)
		return
	# 구역 카드를 든 동안: 조준한 칸 → 직접 고른 칸(LoungeHud.shown_sector, 2026-11-28 조준해서 고르기).
	var marked_sector: int = lounge_hud.shown_sector(local.identity) if lounge_hud != null else -1
	# 이미 쓴 지목 카드(구역 지목 = 무작위 · 더블 오어 낫싱)가 노리는 칸 — 모두의 화면에 보인다.
	if marked_sector < 0 and state.active_player() != null:
		marked_sector = int(state.active_player().card_effects.get("marked_sector", -1))
	table.board.show_choice(marked_sector)
	# 다트 홀 밖(라운지)에서는 조준·충전 자체를 잠근다 — 방장도 같은 조건으로 거부한다.
	# [2026-12-17] 방해 시간(MatchController.DISRUPT_SECONDS)에는 던지는 사람도 기다린다 — 방장도 같은 조건으로 거부한다.
	var disrupting: bool = own_turn and controller.disrupt_left() > 0.0
	var can_aim: bool = own_turn and state.phase == MatchState.Phase.AIMING and can_throw_from(controller.local_peer_id) and not disrupting
	# 라운드당 다트(2026-11-15): 다트 단계에 다트가 남아 있으면 차례가 아니어도 아무 데나 던질 수 있다(점수 없음 · 사람이 맞으면 2번에 쓰러짐).
	# 내 다트가 날아가는 중(비행·정산)에는 막는다 — 방장도 같은 조건으로 거부한다(MatchController._accept_stray).
	var dart_phase: bool = state.phase in MatchController.DART_PHASES and not (own_turn and state.phase != MatchState.Phase.AIMING)
	# [2026-12-17] 남의 차례 다트는 MatchController.OTHERS_TURN_DARTS 가 켜져 있을 때만(지금은 꺼짐 — 좌클릭은 카드 쓰기).
	# [2026-12-24] 앉은 채로는 못 던진다(먼저 일어서기) — 앉아서 누르면 다트가 0점으로 버려졌다. 방장도 같은 조건으로 거부한다.
	var can_stray: bool = dart_phase and local.identity.darts > 0 and not disrupting and not local.seated and (own_turn or MatchController.OTHERS_TURN_DARTS)
	# [2026-12-19] 카드를 들고 있으면 다트는 내려간다 — 좌클릭은 손에 든 것 하나만 쓴다(Q 로 바꿔 든다).
	var holding_card: bool = local.identity.pending_card >= 0
	# 카드를 쓰면 바로 다트를 든다 → 빠르게 두 번 누른 둘째 클릭이 다트로 나가지 않게 잠깐 잠근다(다음 카드도 안 쓰인다: LoungeHud.click_card).
	card_lock = maxf(0.0, card_lock - delta)
	var used: int = (local.identity.card_effects.get("used_cards", []) as Array).size()
	if used > _used_seen: card_lock = CARD_LOCK_SECONDS
	_used_seen = used
	var hands_free: bool = lounge == null or (lounge.held(controller.local_peer_id) < 0 and not lounge.is_stunned(controller.local_peer_id))
	throw_input.enabled = (can_aim or can_stray) and not holding_card and card_lock <= 0.0 and not local.fallen and hands_free and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	throw_input.free_aim = true
	_show_oche_warning(local, own_turn, delta)
	_animate_hand(delta, can_aim and not holding_card)
	# 조준 집중(2026-11-28): 좌클릭 충전 중에는 1인칭 손패가 화면 아래로 비켜 과녁을 가리지 않는다(HUD 와 같은 값).
	if _fan != null and lounge_hud != null and lounge_hud.has_method("aim_focus"):
		_fan.tuck = lounge_hud.aim_focus()
	# 머리 위 이름표 왼쪽 마이크(보이기만, 화면마다 따로): 조용 · 말하는 중 · 내가 음소거한 사람. 봇은 목소리가 없어 숨긴다.
	var voice: VoiceChat = session.voice if session != null else null
	for id: int in actors:
		var actor := actors[id] as PlayerView
		var effects: Dictionary = actor.identity.card_effects
		actor.waiting_at_attention = actor.identity.is_bot and _bots_waiting_in_lobby()
		# 목소리 변조·강제 음소거 카드(2026-11-21) → 재생 높낮이·중계 차단. 마이크 그림도 꺼진 모양.
		if voice != null: voice.set_card_voice(id, float(effects.get("voice_pitch", 1.0)), bool(effects.get("mute", false)))
		var mic: int = -1
		if not actor.identity.is_bot:
			mic = 2 if Preferences.person_muted(actor.identity.display_name) or bool(effects.get("mute", false)) else (1 if voice != null and voice.is_speaking(id) else 0)
		actor.set_mic(mic, voice.level(id) if mic == 1 else 0.0)
		if voice != null: voice.set_warped(id, int(effects.get("hit_penalty", 0)) > 0)
	# 지금 차례인 사람이 조준 중이면 그 캐릭터가 오른팔을 든다(다른 사람 화면에도 보인다).
	var active := state.active_player()
	for actor: PlayerView in actors.values():
		var turn: bool = active != null and actor.identity.peer_id == active.peer_id and state.phase == MatchState.Phase.AIMING
		# 봇은 투척선까지 걸어가는 동안에는 아직 팔을 들지 않는다.
		# [2026-12-04 요청 ⑥ 준비 자세 분리] 사람도 투척 구역에 들어서야 준비 자세(얼굴 앞 겨누기)로 든다 —
		# 그 전에는 다트를 허리 높이로 쥐고 다닌다(1인칭 손과 같은 기준: can_throw_from).
		actor.aiming = turn and (BotDriver.arrived(actor.position, BotDriver.throw_spot()) if actor.identity.is_bot else TableView.in_throw_zone(actor.position))
		actor.carrying_dart = _carries_dart(actor)
		actor.on_turn = active != null and actor.identity.peer_id == active.peer_id
	if throw_input.enabled:
		throw_input.aim = throw_input.aim_at(throw_input.aim_screen())
	_free_mouse_at_result(state)


## 경기 결과가 뜨면 버튼을 누를 수 있게 마우스를 푼다(한 번만).
func _free_mouse_at_result(state: MatchState) -> void:
	if state.phase == MatchState.Phase.FINISHED and not _was_finished:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_was_finished = state.phase == MatchState.Phase.FINISHED


## [2026-12-04 요청 ⑥] 이 사람이 손에 다트를 쥐고 다니는가(3인칭 팔 자세 · 손에 보이는 다트).
## 다트 단계이고 손에 다트가 남아 있으며, 앉아 있거나 쓰러져 있거나 소품을 들고 있지 않을 때.
func _carries_dart(actor: PlayerView) -> bool:
	var player: MatchPlayer = actor.identity
	if player == null or actor.seated or actor.fallen or not controller.state.phase in MatchController.DART_PHASES:
		return false
	var id: int = player.peer_id
	return (player.darts > 0 or DartDress.holds_throw_card(player)) and (lounge == null or lounge.held(id) < 0)


func _apply_state() -> void:
	_remember_board_result(controller.state.last_hit)
	var turn_id: int = controller.state.active_player().peer_id if controller.state.active_player() != null else 0
	for id: int in actors.keys():
		var player := controller.state.find_player(id)
		if player == null:
			var actor := actors[id] as PlayerView
			_players_root.remove_child(actor)
			actor.queue_free()
			actors.erase(id)
			_controls.erase(id)
			# 나간 사람 자리의 코인 더미도 치운다.
			token_counts.erase(id)
			if token_stacks != null:
				token_stacks.remove_seat(actor.identity.seat)
		else:
			(actors[id] as PlayerView).show_state(player, id == turn_id and controller.state.phase in MatchController.DART_PHASES)
	if seat_cards != null:
		seat_cards.show_hands(controller.state.players)
	# 카드 충전 라운드로 들어오면 덱 섞기·나눠 주기를 각 화면에서 재생한다(새 카드는 닿을 때까지 매트에서 숨김).
	if deck_show != null:
		deck_show.sync(controller.state)
	# 손 부채는 덱 연출이 "아직 안 닿은 칸"을 정한 뒤에 맞춘다(2026-11-08 — 순서가 반대면 7장이 한꺼번에 보인다).
	_sync_hand_fan()
	if held_cards != null:
		held_cards.sync(actors, controller.state.players, controller.local_peer_id)
	var state := controller.state
	var shooter := state.active_player() if state.phase in MatchController.DART_PHASES else null
	table.show_scores(state.players, shooter.peer_id if shooter != null else 0, state.punish_target)
	if table.machine != null:
		_sync_machine(table.machine, state, shooter)
	if _shown_turn != controller.state.turn_id:
		_shown_turn = controller.state.turn_id
		_clear_darts()
	_sync_punishment()
	if finale_stage != null:
		finale_stage.sync(controller.state)
	_claim_tokens()
	# 몸으로 막힌 한 발: 모든 화면이 같은 스냅샷을 보고 맞은 사람 머리 위에 별을 띄운다.
	var hit: Dictionary = controller.state.last_hit
	var victim_id: int = int(hit.get("victim", 0))
	var key := "%s:%s" % [hit.get("request_id", 0), victim_id]
	if victim_id != 0 and key != _shown_block:
		_shown_block = key
		_show_body_hit(victim_id, hit.get("target", Vector3.ZERO))
	_show_score_popup(hit)


## 다트 머신 표시창 두 개(2026-11-28 사용자 요청). 모든 화면이 같은 스냅샷을 보고 같은 글을 만든다.
## 윗머리 LED 전광판: 차례 = 던지는 사람 이름만 · 카드 라운드 = 라운드 안내 · 과녁 묶기 = 꼴찌 이름 · 다른 벌칙과 축하 = 꺼짐 · 경기 끝 = 1위와 꼴찌.
## 아래 창: 차례 = 남은 다트(던질 때마다 하나씩 사라진다) · 그 밖 = 짧은 안내 글.
func _sync_machine(machine: DartMachine, state: MatchState, shooter: MatchPlayer) -> void:
	var amber: Color = DartMachine.Pedestal.Marquee.AMBER
	var warning: Color = DartMachine.Pedestal.Marquee.WARNING
	if shooter != null:
		var mine: bool = shooter.peer_id == controller.local_peer_id
		var loser: MatchPlayer = state.find_player(state.punish_target) if state.punish_target != 0 else null
		if loser != null:
			# 벌칙 라운드: 누가 졌는지와 지금 던지는 사람을 번갈아 보인다.
			machine.show_banner([{"text": "꼴찌 · %s" % loser.display_name, "color": warning},
				{"text": shooter.display_name, "color": DartMachine.Pedestal.Marquee.led_color(PlayerLook.COLORS[shooter.seat]), "chase": mine}])
		else:
			machine.show_turn(shooter.display_name, PlayerLook.COLORS[shooter.seat], mine)
		machine.show_darts(state.darts_left, Vector2i(state.match_id, state.turn_id))
		return
	match state.phase:
		MatchState.Phase.TABLE, MatchState.Phase.CARDS:
			var gather: String = "테이블로 모여요!" if state.phase == MatchState.Phase.TABLE else "ROUND %d / %d" % [state.round_number, controller.config.rounds]
			machine.show_banner([{"text": "카드 충전 라운드", "color": amber}, {"text": gather, "color": amber}])
			machine.show_counter_caption("카드 고르는 중")
		MatchState.Phase.FINALE:
			# 이름과 막 제목은 화면 글자(FinaleOverlay)가 전광판 바로 앞에 띄운다 → 뒤에서 같은 말을 하면 글자가 겹쳐 읽기 어렵다.
			machine.show_banner([])
			machine.show_counter_caption("축하" if state.finale.get("stage") == "cheer" else "벌칙")
		MatchState.Phase.FINISHED:
			var ranking: Array[Dictionary] = state.ranking()
			var lines: Array[Dictionary] = []
			if not ranking.is_empty():
				lines.append({"text": "1위 · %s" % (ranking[0].player as MatchPlayer).display_name, "color": amber})
				if ranking.size() > 1:
					lines.append({"text": "꼴찌 · %s" % (ranking[-1].player as MatchPlayer).display_name, "color": warning})
			machine.show_banner(lines if not lines.is_empty() else [{"text": "경기 끝", "color": amber}])
			machine.show_counter_caption("경기 끝")
		_:
			machine.show_banner([{"text": "DARTY", "color": amber}])
			machine.show_counter_caption("READY")


## 벌칙(2026-11-23 사용자 요청): 꼴찌를 돌아가는 점수 과녁판에 묶는다.
## 모든 화면이 같은 스냅샷(state.punish_target)을 보고 같은 그림을 만든다 — 묶는 것은 방장이 정한다.
## 묶인 사람의 실제 몸은 숨긴다: 판 위의 복사본만 남아 다트가 두 번 맞지 않는다.
func _sync_punishment() -> void:
	var state := controller.state
	var target: int = state.punish_target if state.phase in MatchController.DART_PHASES else 0
	if target == strapped_id:
		return
	if strapped_id != 0:
		if table != null and table.board != null:
			table.board.release_victim()
		var freed := actors.get(strapped_id) as PlayerView
		if freed != null:
			freed.visible = true
	strapped_id = target
	_punish_turn_sent = 0
	if target == 0:
		return
	var victim := actors.get(target) as PlayerView
	if victim == null or victim.identity == null or table == null or table.board == null:
		strapped_id = 0
		return
	victim.visible = false
	var model: Node3D = PlayerLook.character(victim.identity.seat)
	PlayerOutfit.dress(model, victim.look)
	table.board.strap_victim(model)
	# 팔다리를 벌린 자세로 굳힌다(트리에 붙인 뒤에 불러야 한다 — character_motion.gd freeze).
	CharacterMotion.freeze(model, "Wheel_Spread")


## Esc 로 닫을 수 있는 화면 위 팝업을 닫는다(2026-11-25). 닫은 게 있으면 true —
## 그러면 Main 은 설정 창을 열지 않는다(app/main.gd _input).
func close_popups() -> bool:
	if light_panel != null and light_panel.visible:
		light_panel.close()
		return true
	# 전단지를 남겨 두고 조준하던 중이면 Esc 로 다시 마우스를 꺼낸다.
	if flyers != null and flyers.grab_back():
		return true
	if lounge_hud != null and lounge_hud.has_method("close_sector_picker"):
		return bool(lounge_hud.close_sector_picker())
	return false


## 방 그림이 새로 생긴 뒤(시작 · 테마 바꾸기) 조명 창 값을 다시 건다.
func refresh_lights() -> void:
	if light_dial == null: return
	var roots: Array[Node] = [table, lounge]
	light_dial.collect(roots)
	_hand.light_from(light_dial.lights(), light_dial.world())


## 벌칙으로 묶였으면 내 시점을 과녁판 위로 옮긴다 — 판이 돌면 펍이 통째로 돈다(2026-11-23).
## 내 몸은 숨겨져 있고 판 위의 복사본이 돌고 있으므로, 그 복사본의 눈에서 던지는 쪽을 본다.
func _punish_camera() -> void:
	if strapped_id != controller.local_peer_id or table == null or table.board == null:
		return
	# 2026-11-25 사용자 요청: 예전에는 묶인 사람 눈에서 봐서 화면이 통째로 빙글빙글 돌아 어지러웠다.
	# 이제 레인 옆에 고정한 자리에서 3인칭으로 본다 — 방은 가만히 있고 판 위의 내 몸만 돈다.
	camera.global_position = PUNISH_VIEW
	camera.look_at(TableView.BOARD_CENTER, Vector3.UP)
	# 3인칭이므로 내 몸 레이어도 보이게 둔다(판 위 복사본은 보통 레이어다).
	camera.cull_mask = 0xfffff


## 경기가 끝나면 내 토큰을 한 번만 정산한다(app/player_wallet.gd).
## 순위·벌칙 맞은 횟수는 방장이 보낸 같은 값이므로 모든 화면이 같은 결과를 낸다.
## 2026-11-28: 정산한 뒤 바뀐 개수를 방장에게 알린다("match" → 늘면 코인이 떨어져 쌓이고, 꼴찌가 잃으면 불꽃처럼 터진다).
## 방장은 지갑이 없는 봇의 코인 더미도 같은 보상표로 바꿔 보낸다(_settle_bot_tokens).
func _claim_tokens() -> void:
	var state := controller.state
	if state.phase != MatchState.Phase.FINISHED or state.match_id == _tokens_claimed_match:
		return
	_tokens_claimed_match = state.match_id
	if multiplayer.is_server():
		_settle_bot_tokens(state)
	if controller.local_peer_id == 0:
		return  # 전용 서버: 내 지갑은 없다(봇 정산만).
	for row: Dictionary in state.ranking():
		var player: MatchPlayer = row.player
		if player.peer_id != controller.local_peer_id:
			continue
		token_change = PlayerWallet.match_reward(int(row.rank), player.peer_id == state.punished_id(), player.punish_tokens)
		PlayerWallet.grant(token_change)
		_send_tokens("match")
		return


# ─────────────────────────── 토큰 코인 더미(2026-11-28) ───────────────────────────
# 흐름: 각 화면 _send_tokens(내 개수) → 방장 _accept_tokens(범위 자르기) → _broadcast_tokens(모두의 개수 + 이유)
#       → 모든 화면 _apply_tokens → token_stacks.set_count(자리, 개수, 이유). 판정·점수와는 관계없다(보이기만).

## 내 토큰 수를 방장에게 알린다. reason: "sync"(들어올 때 = 움직임 없이 맞춤) · "match"(경기 정산) · "shop"(물건 삼 = 증발).
func _send_tokens(reason: String) -> void:
	if controller.local_peer_id == 0:
		return
	var payload: Array = [controller.state.match_id, PlayerWallet.tokens, reason]
	if multiplayer.is_server():
		_accept_tokens(controller.local_peer_id, payload)
	elif session != null:
		session.request_game_action.rpc_id(1, "tokens", payload)


## 방장: 한 사람의 토큰 수를 받는다. 지갑은 그 사람 기계에 있어 값을 그대로 믿고, 보이는 범위만 자른다.
func _accept_tokens(sender: int, payload: Array) -> void:
	if payload.size() != 3 or int(payload[0]) != controller.state.match_id:
		return
	var actor := actors.get(sender) as PlayerView
	if actor == null or actor.identity.is_bot:
		return
	var reason := str(payload[2])
	if not reason in ["sync", "match", "shop"]:
		reason = "sync"
	token_counts[sender] = clampi(int(payload[1]), -TOKEN_SHOW_LIMIT, TOKEN_SHOW_LIMIT)
	_broadcast_tokens({sender: reason})


## 방장: 경기가 끝나면 봇 코인 더미도 사람과 같은 보상표로 바꾼다(봇은 지갑이 없다 — 보이기만).
func _settle_bot_tokens(state: MatchState) -> void:
	var reasons: Dictionary = {}
	for row: Dictionary in state.ranking():
		var player: MatchPlayer = row.player
		var actor := actors.get(player.peer_id) as PlayerView
		if actor == null or not actor.identity.is_bot:
			continue
		var before: int = int(token_counts.get(player.peer_id, _bot_start_tokens(player.peer_id)))
		var change: int = PlayerWallet.match_reward(int(row.rank), player.peer_id == state.punished_id(), player.punish_tokens)
		token_counts[player.peer_id] = clampi(before + change, -TOKEN_SHOW_LIMIT, TOKEN_SHOW_LIMIT)
		reasons[player.peer_id] = "match"
	if not reasons.is_empty():
		_broadcast_tokens(reasons)


## 봇이 처음 들고 있는 토큰(4~26개). peer id 로 정해서 같은 봇은 늘 같은 개수다.
func _bot_start_tokens(peer_id: int) -> int:
	return 4 + absi(peer_id * 7919) % 23


## 방장: 모두의 개수(+ 이번에 바뀐 사람의 이유)를 보낸다. 아직 개수가 없는 봇은 시작 개수를 넣는다.
func _broadcast_tokens(reasons: Dictionary) -> void:
	for id: int in actors:
		if (actors[id] as PlayerView).identity.is_bot and not token_counts.has(id):
			token_counts[id] = _bot_start_tokens(id)
	for id: Variant in token_counts.keys():
		if not actors.has(id):
			token_counts.erase(id)
	var data := {"match_id": controller.state.match_id, "counts": token_counts.duplicate(), "reasons": reasons}
	_apply_tokens(data)
	if session != null:
		session.receive_game_event.rpc("tokens", data)


## 모든 화면: 방장이 보낸 개수로 자리마다 코인 더미를 맞춘다. 이유가 없는 사람은 "sync"(움직임 없이 — 이미 맞으면 그대로).
func _apply_tokens(data: Dictionary) -> void:
	var counts: Variant = data.get("counts", {})
	var reasons: Variant = data.get("reasons", {})
	if not (counts is Dictionary) or not (reasons is Dictionary):
		return
	for key: Variant in counts:
		var id: int = int(key)
		var actor := actors.get(id) as PlayerView
		if actor == null:
			continue
		var count: int = clampi(int(counts[key]), -TOKEN_SHOW_LIMIT, TOKEN_SHOW_LIMIT)
		token_counts[id] = count
		if token_stacks != null:
			# 2026-11-29: 더미 옆에 주인 이름표(자리 색)를 같이 단다 — "코인이 누구 것인지 모르겠다".
			token_stacks.set_pile_owner(actor.identity.seat, actor.identity.display_name)
			token_stacks.set_count(actor.identity.seat, count, str((reasons as Dictionary).get(key, "sync")))


## 과녁(또는 벽)에 꽂힌 한 발의 점수를 그 자리에 3D 글자로 띄운다. 판정은 방장이 이미 끝냈다(MatchState.last_hit = 결과).
## 몸에 막힌 발(별이 뜬다)·다트 없음/시간 초과 기록(request_id ≤ 0, 꽂힌 자리 없음)은 띄우지 않는다.
## 벌칙에서 묶인 사람을 맞힌 발(punish_part)은 점수 0 이지만 "MISS" 대신 가져온 토큰을 띄운다(2026-12-05 사용자 "사람 맞추면 hit가 아니라 miss가 뜸").
func _show_score_popup(hit: Dictionary) -> void:
	var key := "%s:%s:%s" % [controller.state.match_id, hit.get("request_id", 0), hit.get("peer_id", 0)]
	if not _score_popups_ready:
		_score_popups_ready = true
		_shown_score = key
		return
	if key == _shown_score:
		return
	_shown_score = key
	if hit.is_empty() or int(hit.get("request_id", 0)) <= 0 or not (hit.get("target") is Vector3):
		return
	for flight: Dictionary in hit.get("flights", [hit]):
		if int(flight.get("victim", 0)) != 0 or not str(flight.get("npc_victim", "")).is_empty():
			return
	if DisplayServer.get_name() == "headless" or table == null or table.board == null:
		return
	var punish_part: String = str(hit.get("punish_part", ""))
	if not punish_part.is_empty():
		var head: bool = punish_part == "head"
		ScorePopup.spawn(self, hit.target, float(PlayerWallet.punish_tokens(punish_part)), table.board.global_basis.z, false,
			"HEADSHOT!" if head else "HIT!", TableView.CEILING_HEIGHT, Color("ff4d6d") if head else Color("ff9a3d"), head)
		Sfx.play_at(self, "fin_bonk" if head else "fin_squeak", hit.target, 0.0)
		return
	var bust: bool = str(hit.get("reason", "")).begins_with("버스트")
	# 점수를 뺏겼으면(가로채기·반띵) 한마디를 바꿔 "MISS"로 보이지 않게 한다(2026-11-21).
	var note: String = ""
	if float(hit.get("taken", 0.0)) > 0.0: note = "%s TAKEN" % ScorePopup.number_text(-float(hit.taken))
	# 갈라진 과녁의 틈(보조판)에 꽂혔다 → "MISS" 대신 "GAP!"(2026-11-28 사용자 요청 "피자 분리 판정을 확실하게").
	elif (hit.get("flights", [hit]) as Array).all(func(flight: Dictionary) -> bool: return bool(flight.get("infill_hit", false))): note = "GAP!"
	ScorePopup.spawn(self, hit.target, float(hit.get("points", 0)), table.board.global_basis.z, bust, note, TableView.CEILING_HEIGHT)
	# 결과를 눈으로 읽기 전에 귀로 먼저 안다: 버스트 · 큰 점수(별이 튀는 점수와 같은 기준).
	if bust: Sfx.play(self, "bust", -8.0, 1.0, Preferences.BUS_GAME)
	elif float(hit.get("points", 0)) >= ScorePopup.BIG_POINTS: Sfx.play(self, "high_score", -8.0, 1.0, Preferences.BUS_GAME)


## [개발자 모드] 나를 투척선 뒤로 옮긴다. 방장이 자리를 소유하므로 방장 화면에서만 뜻이 있다.
func developer_teleport(peer_id: int) -> bool:
	if not multiplayer.is_server() or not developer_enabled:
		return false
	var actor := actors.get(peer_id) as PlayerView
	if actor == null:
		return false
	actor.seated = false
	actor.update_posture()
	actor.position = Vector3(0, 0, TableView.THROW_LINE_Z + 0.4)
	return true


func can_start_card_test() -> bool:
	return developer_enabled and session != null and session.is_host() and session.room.settings.solo \
		and session.room.phase == RoomState.Phase.LOBBY and is_instance_valid(actors.get(controller.local_peer_id)) \
		and session.room.players.all(func(player: RoomPlayer) -> bool: return player.is_bot or player.peer_id == controller.local_peer_id) \
		and (controller.state.phase == MatchState.Phase.WAITING or controller.card_test_active)


func start_card_test() -> void:
	if not can_start_card_test():
		return
	_reset_card_test()
	var thrower := actors[controller.local_peer_id] as PlayerView
	if lounge != null:
		lounge._drop_held(controller.local_peer_id)
	thrower.crouched = false
	developer_teleport(controller.local_peer_id)
	thrower.velocity = Vector3.ZERO
	var to_board: Vector3 = TableView.BOARD_CENTER - thrower.eye_position()
	_yaw = atan2(-to_board.x, -to_board.z)
	_pitch = atan2(to_board.y, Vector2(to_board.x, to_board.z).length())
	_was_seated = false
	var targets: Dictionary = _card_test_resolved()
	# 봇에게 걸리는 카드가 있으면 그 봇의 몸짓이 보이게 앞에 세우고 바라본다. 없으면 조준형 방해 카드도 같은 위치에서
	# 비교할 수 있게 투척선 바깥쪽에 세운다.
	var watched: PlayerView
	for source: int in targets:
		if targets[source] != controller.local_peer_id:
			watched = actors.get(targets[source]) as PlayerView
			break
	var sides: Array[float] = [-1.8, 1.8, 3.6]
	var bot_index: int = 0
	for player: MatchPlayer in controller.state.players:
		if not player.is_bot:
			continue
		var bot := actors.get(player.peer_id) as PlayerView
		if bot == null:
			continue
		bot.seated = false
		bot.crouched = false
		bot.velocity = Vector3.ZERO
		bot.position = thrower.position + (CARD_TEST_STAGE[bot_index] if watched != null else Vector3(sides[bot_index], 0, -0.8))
		bot.update_posture()
		_aim_test_actor(bot, thrower)
		bot_index += 1
	# 조준형 카드(속박 · 태클 …)를 쓰는 봇은 대상을 바라본다.
	for source: int in targets:
		var caster := actors.get(source) as PlayerView
		var victim := actors.get(targets[source]) as PlayerView
		if caster != null and victim != null and caster != victim and bool(CardCatalog.card(int(card_test_selection[source])).get("aim", false)):
			_aim_test_actor(caster, victim)
	if watched != null:
		var to_watched: Vector3 = watched.global_position + Vector3.UP * 0.9 - thrower.eye_position()
		_yaw = atan2(-to_watched.x, -to_watched.z)
		_pitch = atan2(to_watched.y, Vector2(to_watched.x, to_watched.z).length())
	controller.start_card_test(card_test_selection, card_test_targets)
	thrower.rotation.y = _yaw
	thrower.pitch = _pitch


## 카드를 고른 사람 → 그 카드가 실제로 걸리는 사람(자리 순서).
func _card_test_resolved() -> Dictionary:
	var resolved: Dictionary = {}
	for player: MatchPlayer in controller.state.players:
		var type: int = int(card_test_selection.get(player.peer_id, -1))
		if CardCatalog.is_available(type):
			resolved[player.peer_id] = controller.card_test_target(player.peer_id, type, int(card_test_targets.get(player.peer_id, 0)))
	return resolved


static func _aim_test_actor(actor: PlayerView, target: PlayerView) -> void:
	var direction: Vector3 = target.global_position + Vector3.UP * 0.9 - actor.eye_position()
	actor.rotation.y = atan2(-direction.x, -direction.z)
	actor.pitch = atan2(direction.y, Vector2(direction.x, direction.z).length())


func stop_card_test() -> void:
	if controller.card_test_active:
		_reset_card_test()


func _reset_card_test() -> void:
	# 이전에 날린 카드의 지연 판정도 다음 테스트 턴에 들어오지 않게 한다.
	var mouse_mode := Input.mouse_mode
	remove_child(card_world)
	card_world.free()
	_setup_card_world()
	throw_input.enabled = false
	begin_match(session.room)
	Input.mouse_mode = mouse_mode


func _setup_card_world() -> void:
	card_world = CardWorld.new()
	card_world.name = "CardWorld"
	add_child(card_world)
	card_world.setup(self)
	controller.card_world = card_world.host_action


## [2026-12-19 정전] 사람·다트를 흰 테두리 선으로만 보이는 동안인가. 이름표(ui/name_plates.gd)가 이 값을 보고 숨는다.
var lights_out: bool = false


## 정전 선 그림이 켜지고 꺼질 때(CardScreenEffects._draw_outlines): 이름표를 감추고 1인칭 손도 같은 선으로 바꾼다.
func show_lights_out(on: bool) -> void:
	lights_out = on
	if _hand != null and _hand.arm != null:
		_hand.set_outline(on)


## 정전 중 불이 지지직 켜지거나(lit) 꺼졌다 · 정전이 끝났다. 1인칭 손의 빛을 같은 프레임에 맞춘다.
func flash_lights(lit: bool) -> void:
	if _hand != null and _hand.arm != null:
		_hand.flash(lit, camera)


## 날아가거나 바닥·벽에 꽂힌 다트를 담은 노드(정전 선 그림이 쓴다). 과녁에 꽂힌 것은 과녁 조각 밑에 있다.
func thrown_darts() -> Node3D:
	return _darts


## 못 움직이는 상태인가: 소품에 맞은 스턴(LoungeWorld)과 몸으로 막은 스턴을 함께 본다.
## [방장] 넉백 없이 잠깐 못 움직이게 한다(속박·끌어당기기·카드 맞음 — CardWorld). 이미 더 길게 묶여 있으면 그대로.
func freeze_player(peer_id: int, seconds: float) -> void:
	if multiplayer.is_server():
		_stun_until[peer_id] = maxf(float(_stun_until.get(peer_id, 0.0)), controller._now() + seconds)


## [방장] 무효로 속박을 되돌렸다 — 바로 다시 움직일 수 있다.
func unfreeze_player(peer_id: int) -> void:
	if multiplayer.is_server():
		_stun_until.erase(peer_id)


func _frozen(peer_id: int) -> bool:
	# 벌칙으로 과녁판에 묶인 사람은 움직일 수 없다(2026-11-23).
	if peer_id == strapped_id or controller.state.phase == MatchState.Phase.FINALE:
		return true
	if controller._now() < float(_stun_until.get(peer_id, 0.0)):
		return true
	return lounge != null and lounge.is_stunned(peer_id)


## 몸으로 막혔다(MatchController 가 방장에서 부른다): 맞은 사람이 seconds 동안 못 움직이고
## 레인 옆으로 튕겨 난다. 머리 위 별은 각 화면이 스냅샷을 보고 띄운다(_apply_state).
func stun_player(peer_id: int, seconds: float) -> void:
	if not multiplayer.is_server():
		return
	_stun_until[peer_id] = controller._now() + seconds
	var actor := actors.get(peer_id) as PlayerView
	if actor == null or actor.seated:
		return
	# 다음 발을 연속으로 막지 않도록 궤적 옆으로 튕긴다.
	var away: float = signf(actor.global_position.x)
	actor.knockback = Vector3(away if away != 0.0 else 1.0, 0, 0) * BODY_KNOCKBACK


## 쓰러진 동안 3인칭 카메라: 쓰러진 몸에서 뒤로 · 위로 떨어진 거리(m).
const FALL_CAMERA_BACK: float = 1.9
const FALL_CAMERA_UP: float = 1.5
## 천장까지 날아갔을 때: 뒤로 물러나는 거리와 카메라 높이(m).
const FALL_CAMERA_FAR: float = 3.0
const FALL_CAMERA_EYE: float = 1.6
## 따로 세기를 안 받으면(다트 두 번) 쓰러지는 세기: 뒤로 FALL_PUSH m/s + 위로 조금.
const FALL_PUSH: float = 2.6
## 그냥 던진 다트: 힘(0~1)에 따른 빠르기(m/s)와 떨어지는 정도. 과녁 투척(DartConfig)보다 단순한 직선 + 가벼운 중력.
const STRAY_MIN_SPEED: float = 7.0
const STRAY_MAX_SPEED: float = 17.0
const STRAY_GRAVITY: float = 4.5
const STRAY_MAX_TIME: float = 1.6
## 그냥 던진 다트에 맞은 사람이 밀려나는 세기(m/s).
const STRAY_PUSH: float = 2.4


## 왼쪽 버튼을 놓았다: 내 차례에 던지는 칸에서 과녁을 겨눴으면 점수 투척, 아니면 그냥 던지기(다트만 쓴다).
func _on_throw_requested(aim: Vector2, timing: float) -> void:
	var id: int = controller.local_peer_id
	var state := controller.state
	var active := state.active_player()
	var own: bool = active != null and active.peer_id == id and state.phase == MatchState.Phase.AIMING
	var scoring: bool = own and aim.is_finite() and can_throw_from(id)
	var me: MatchPlayer = state.find_player(id)
	if _hand.visible and me != null:
		var starts: Array[Vector3] = _score_starts if scoring else _stray_starts
		# 점수 투척은 한 발씩, 연속 자유 투척은 보유한 발수까지 입력 순서로 대응한다.
		var available: int = 1 if scoring else me.darts
		if starts.size() < available:
			starts.append(_hand.release_start(camera))
			_start_throw_kick()
	if scoring:
		controller.submit_throw(aim, timing)
	else:
		controller.submit_stray(timing)
		_warn_not_your_turn(state, active, id)
		# [요청 ①] 내 차례인데 선을 넘은 채 던졌다 → 경고 배지에서 점수 안내를 강조한다.
		if own and _oche_over_me and oche_warning != null:
			oche_warning.nudge()
	# 방장은 같은 호출에서 승인 통지를 받는다. 남아 있으면 거절된 요청이다.
	if multiplayer.is_server():
		_score_starts.clear()
		_stray_starts.clear()


## 경기 중(다트 단계)에 남의 차례인데 던졌으면 내 화면에 "내 차례가 아니에요!"를 띄운다(다트는 그냥 던진 다트로 날아간다 — 점수 없음).
func _warn_not_your_turn(state: MatchState, active: MatchPlayer, id: int) -> void:
	if active == null or active.peer_id == id or not state.phase in TURN_TOAST_PHASES:
		return
	if turn_toast == null:
		turn_toast = TurnToast.new()
		turn_toast.name = "TurnToast"
		add_child(turn_toast)
	var color: Color = PlayerLook.COLORS[active.seat % PlayerLook.COLORS.size()].lightened(0.3)
	turn_toast.show_not_your_turn(PlayerLook.tag(active.seat, active.display_name), color)


## [방장] 그냥 던진 다트를 날린다: 던진 사람 눈에서 보는 방향으로 날아가 처음 닿는 곳(벽·바닥·사람)에 꽂힌다.
## 모든 화면에 "stray_dart" 로 보이고, 사람이 맞았으면 꽂히는 시각에 MatchController.stray_hit 가 횟수를 센다.
func throw_stray(peer_id: int, charge: float) -> bool:
	var actor := actors.get(peer_id) as PlayerView
	if actor == null or actor.fallen or _frozen(peer_id):
		return false
	var aim_basis := Basis(Vector3.UP, actor.rotation.y) * Basis(Vector3.RIGHT, actor.pitch)
	var direction: Vector3 = aim_basis * Vector3.FORWARD
	var start: Vector3 = actor.eye_position() + direction * 0.35 + aim_basis * Vector3(0.12, -0.1, 0.0)
	var velocity: Vector3 = direction * lerpf(STRAY_MIN_SPEED, STRAY_MAX_SPEED, clampf(charge, 0.0, 1.0))
	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = [actor.get_rid()]
	# 관통 다트 카드는 선을 넘어 그냥 던진 다트에도 걸린다: 사람(층 2)과 손님을 지나 벽 · 바닥에만 꽂힌다.
	var pierce: bool = controller.cards != null and bool(controller.cards.modifiers(peer_id).get("pierce", false))
	var at: Vector3 = start
	var time: float = 0.0
	var victim_id: int = 0
	var npc_path: String = ""
	var step: float = 1.0 / 60.0
	while time < STRAY_MAX_TIME:
		var next: Vector3 = at + velocity * step
		velocity.y -= STRAY_GRAVITY * step
		time += step
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, next, 1 if pierce else 1 | 2, exclude))
		# [요청 ④] 손님(NPC)은 물리 몸이 없다 → 벽·사람보다 먼저 손님 캡슐에 닿으면 거기 꽂힌다(손님이 화낸다).
		var npc_hit: Array = lounge._npc_on_path(at, hit.position if not hit.is_empty() else next) if lounge != null and not pierce else []
		if not npc_hit.is_empty():
			at = npc_hit[1]
			npc_path = String(get_path_to(npc_hit[0]))
			break
		if not hit.is_empty():
			at = hit.position
			if hit.collider is PlayerView:
				victim_id = (hit.collider as PlayerView).identity.peer_id
			break
		at = next
		if at.y <= 0.0:
			at.y = 0.0
			break
	var data := {"match_id": controller.state.match_id, "peer_id": peer_id, "start": start, "target": at,
		"duration": maxf(time, 0.08), "victim": victim_id, "npc_victim": npc_path}
	_show_stray(data)
	if session != null:
		session.receive_game_event.rpc("stray_dart", data)
	if victim_id != 0:
		var push: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized() * STRAY_PUSH + Vector3.UP * 0.6
		get_tree().create_timer(float(data.duration)).timeout.connect(controller.stray_hit.bind(victim_id, push))
	if not npc_path.is_empty():
		get_tree().create_timer(float(data.duration)).timeout.connect(_npc_dart_hit.bind(npc_path, peer_id))
	return true


## 그냥 던진 다트를 보인다(모든 화면). 던진 사람은 던지기 몸짓, 다트는 꽂힌 곳에 남는다(차례가 바뀌면 치운다).
## 사람에게 꽂힌 다트는 "툭" 소리와 함께 사라진다(움직이는 몸에 붙여 두지 않는다).
func _show_stray(data: Dictionary) -> void:
	stray_thrown.emit(data)
	var thrower := actors.get(int(data.get("peer_id", 0))) as PlayerView
	var visual_start: Vector3 = _local_throw_start(thrower, _stray_starts)
	if thrower != null:
		thrower.play_throw()
	if DisplayServer.get_name() == "headless":
		return
	var dart := DART_SCENE.instantiate() as DartView
	_darts.add_child(dart)
	dart.fly(data.start, data.target, float(data.duration))
	if visual_start.is_finite():
		dart.set_visual_start(visual_start)
	if thrower != null:
		dart.paint(thrower.color)
	dart.landed.connect(_on_stray_landed.bind(dart, int(data.get("victim", 0)), str(data.get("npc_victim", ""))))
	Sfx.play_at(self, "whoosh", data.start, -8.0)


func _on_stray_landed(at: Vector3, _hit_board: bool, dart: Node3D, victim_id: int, npc_path: String = "") -> void:
	if victim_id != 0:
		Sfx.play_at(self, "thunk", at, -1.0, 1.15)
		BurstFx.spawn(self, "sparks", at, Vector3.UP, Color.WHITE)
		_pin_to_body(dart, victim_id, at)
	elif not npc_path.is_empty():
		# [요청 ④] 손님 몸에 꽂힌 다트도 사람처럼 몸(가장 가까운 뼈)에 박혔다가 몇 초 뒤 사라진다(요청 ⑥과 같은 BodyPin).
		Sfx.play_at(self, "thunk", at, -1.0, 1.15)
		BurstFx.spawn(self, "sparks", at, Vector3.UP, Color.WHITE)
		var npc := get_node_or_null(NodePath(npc_path)) as Node3D
		if npc != null and is_instance_valid(dart): BodyPin.attach(dart, npc, at)
		elif is_instance_valid(dart): dart.queue_free()
	else:
		Sfx.play_at(self, "bounce", at, -6.0)
		_catch_floating_dart(dart, at)


## [2026-11-29 요청 ⑥] 몸에 맞은 다트: 예전엔 바로 지웠다(맞은 게 안 보였다). 이제 맞은 사람의 가장 가까운 뼈에 박아
## 그 사람을 따라 움직이게 하고, 몇 초 뒤 쏙 빠지듯 사라진다(game/dart/body_pin.gd). 맞은 사람이 없으면 예전처럼 지운다.
func _pin_to_body(dart: Node3D, victim_id: int, at: Vector3) -> void:
	if not is_instance_valid(dart):
		return
	var victim := actors.get(victim_id) as PlayerView
	if victim == null:
		dart.queue_free()
		return
	BodyPin.attach(dart, victim, at)


## [요청 ⑥ 안전망] 몸 판정 밖에서 멈췄는데 벽·바닥·가구에도 안 닿은 다트(= 허공에 떠 있는 다트)를 찾아 정리한다.
## 근처에 사람(또는 NPC)이 있으면 그 몸에 박고, 아무도 없으면 잠깐 뒤 사라지게 한다. 판정·점수는 바꾸지 않는다.
func _catch_floating_dart(dart: Node3D, at: Vector3) -> void:
	if not is_instance_valid(dart) or not BodyPin.floating(dart):
		return
	var nearest: Node3D = null
	var best: float = BodyPin.ORPHAN_REACH
	var candidates: Array[Node3D] = []
	for actor: PlayerView in actors.values():
		candidates.append(actor)
	if lounge != null and lounge.has_method("npc_bodies"):
		candidates.append_array(lounge.npc_bodies())
	for body: Node3D in candidates:
		var base: Vector3 = body.global_position
		var axis := Geometry3D.get_closest_point_to_segment(at, base + Vector3.UP * 0.1, base + Vector3.UP * 1.8)
		var gap: float = axis.distance_to(at)
		if gap < best:
			best = gap
			nearest = body
	if nearest != null:
		BodyPin.attach(dart, nearest, at)
	else:
		BodyPin.expire(dart, 2.5)


## [방장] 쓰러뜨린다(다트 두 번 · NPC 반격 · 싸대기). 그동안 조작을 막고, 모든 화면에 "player_fall" 을 보낸다.
## push = 날아가는 방향과 세기. 0 이면 바라보는 반대쪽(뒤)으로 넘어진다.
## hit_height = 맞은 높이(발밑에서 m) — 그 근처 몸 조각이 더 세게 밀린다(태클: 허리 · 정강이). 0 이면 예전처럼 가슴(1.1m).
## launch = 지뢰를 밟아 천장까지 솟구친다(온몸이 같은 빠르기로 재주넘기 · 더 오래 누워 있는다 — PlayerView.LAUNCH_SECONDS).
func knock_down(peer_id: int, push: Vector3 = Vector3.ZERO, hit_height: float = 0.0, launch: bool = false) -> void:
	if not multiplayer.is_server():
		return
	var actor := actors.get(peer_id) as PlayerView
	if actor == null or actor.fallen:
		return
	if push == Vector3.ZERO:
		push = Basis(Vector3.UP, actor.rotation.y) * Vector3.BACK * FALL_PUSH + Vector3.UP * 0.8
	_stun_until[peer_id] = maxf(float(_stun_until.get(peer_id, 0.0)), controller._now() + (PlayerView.LAUNCH_SECONDS if launch else PlayerView.FALL_SECONDS))
	# 들고 있던 소품은 손에서 떨어진다.
	if lounge != null:
		lounge._drop_held(peer_id)
	var data := {"match_id": controller.state.match_id, "peer_id": peer_id, "push": push}
	if hit_height > 0.0:
		data["height"] = hit_height
	if launch:
		data["launch"] = true
	_play_fall(data)
	if session != null:
		session.receive_game_event.rpc("player_fall", data)


func _play_fall(data: Dictionary) -> void:
	var actor := actors.get(int(data.get("peer_id", 0))) as PlayerView
	if actor == null:
		return
	var launch: bool = bool(data.get("launch", false))
	actor.fall(data.get("push", Vector3.ZERO), float(data.get("height", 0.0)), launch)
	if DisplayServer.get_name() != "headless" and not launch:
		Sfx.play_at(self, "body", actor.global_position + Vector3.UP * 0.8, 0.0, randf_range(0.9, 1.05))


## 방장이 모두에게 보낸 GameView 이벤트(그냥 던진 다트 · 쓰러짐). 다른 판의 이벤트는 버린다.
func _receive_game_event(kind: String, data: Dictionary) -> void:
	if int(data.get("match_id", -1)) != controller.state.match_id:
		return
	match kind:
		"stray_dart": _show_stray(data)
		"player_fall": _play_fall(data)
		"card_fx": card_world.play(data)
		"looks": _apply_looks(data)
		"tokens": _apply_tokens(data)


## 몸에 맞은 사람 머리 위의 스턴 별과 소리. 판정은 방장이 했고 여기서는 보이기만 한다.
func _show_body_hit(victim_id: int, at: Vector3) -> void:
	var actor := actors.get(victim_id) as PlayerView
	if actor == null or DisplayServer.get_name() == "headless":
		return
	var stars := StunStars.new()
	stars.seconds = MatchController.BODY_STUN_SECONDS
	actor.add_child(stars)
	Sfx.play_at(self, "body", at, -2.0, 1.15)


func _local_throw_start(actor: PlayerView, starts: Array[Vector3]) -> Vector3:
	if actor == null or actor.identity.peer_id != controller.local_peer_id:
		return Vector3.INF
	if not starts.is_empty():
		return starts.pop_front()
	_start_throw_kick()
	if _hand.visible: return _hand.release_start(camera)
	if _dart_hand.visible: return camera.project_position(_dart_hand.tip_on_screen(), HandView.RELEASE_DEPTH)
	return Vector3.INF


func _show_throw(data: Dictionary) -> void:
	_flying_darts.clear()
	var color: Color = PlayerLook.COLORS[0]
	var actor := actors.get(int(data.get("peer_id", 0))) as PlayerView
	if actor != null: color = actor.color
	var visual_start: Vector3 = _local_throw_start(actor, _score_starts)
	var flight_index: int = 0
	for flight: Dictionary in data.get("flights", [data]):
		var dart := DART_SCENE.instantiate() as DartView
		_darts.add_child(dart)
		dart.throw_id = int(data.get("throw_id", 0))
		dart.flight_index = flight_index
		flight_index += 1
		dart.size_multiplier = DartView.LARGE_FLIGHT_SIZE if bool(flight.get("large", false)) else 1.0
		# 손에서 보이던 크기에서 출발한다: 내 1인칭 손은 작게 그린 손이고, 남의 손은 몸 크기 그대로다.
		dart.wear(_flight_look(actor, flight))
		if visual_start.is_finite():
			dart.launch_size = DartView.LARGE_SIZE if bool(flight.get("large", false)) else 1.0
		else:
			dart.launch_size = dart.body_size()
		# 힘 증가 카드: 다트 뒤로 바람 줄기가 빨려 들어가듯 흐른다(겉모습 — 빠르기는 방장 계산 그대로).
		dart.powered = bool(flight.get("power", false))
		dart.pierced = bool(flight.get("pierce", false))
		dart.victim_id = int(flight.get("victim", 0))
		dart.npc_victim = str(flight.get("npc_victim", ""))
		if flight.has("bounce_at"):
			# 고무 다트: 처음 닿는 곳까지 날아가 판에서 튕겨 나왔다가 새 자리에 꽂힌다(방장 계산 그대로 보이기만).
			var bounce_at: Vector3 = flight.bounce_at
			dart.fly(flight.start, bounce_at, float(flight.bounce_time), true, $Camera/Hand.position)
			dart.queue_hops(flight.hops)
		else:
			dart.fly(flight.start, flight.target, flight.duration, true, $Camera/Hand.position)
		if visual_start.is_finite():
			dart.set_visual_start(visual_start)
		dart.paint(color)
		dart.landed.connect(_on_dart_landed.bind(dart))
		_flying_darts.append(dart)
	_flying_dart = _flying_darts[0]

	# 깃 = 던진 사람 자리 색, 그 캐릭터는 던지기 몸짓을 한다.
	var thrower := actors.get(int(data.get("peer_id", 0))) as PlayerView
	if thrower != null:
		thrower.play_throw()
	# 힘 증가면 바람 소리도 더 크고 높게(빠르게 가르는 느낌).
	if bool(data.get("power", false)):
		Sfx.play_at(self, "whoosh", data.start, -2.0, 1.35)
	else:
		Sfx.play_at(self, "whoosh", data.start, -8.0)


## 날아가는 다트의 겉모습(dart_dress.gd): 던진 사람에게 걸린 카드 + 방장이 이 한 발에 적어 보낸 값.
## 트리플은 다트가 정말 세 개 날아가므로 옆 다트를 달지 않는다.
func _flight_look(actor: PlayerView, flight: Dictionary) -> Dictionary:
	var looks: Dictionary = DartDress.look(actor.identity.card_effects) if actor != null and actor.identity != null else {}
	looks.merge(DartDress.look(flight), true)
	if flight.has("bounce_at"):
		looks["rubber"] = true
	looks.erase("triple")
	return looks


func _redirect_throw(data: Dictionary) -> void:
	var flights: Array = data.get("flights", [])
	if flights.is_empty():
		if is_instance_valid(_flying_dart): _flying_dart.redirect(data.target, float(data.remaining))
		return
	for index in range(flights.size()):
		var flight: Dictionary = flights[index]
		if index >= _flying_darts.size():
			var dart := DART_SCENE.instantiate() as DartView
			_darts.add_child(dart)
			var from: Vector3 = _flying_dart.global_position if is_instance_valid(_flying_dart) else flight.start
			dart.throw_id = int(data.get("throw_id", 0))
			dart.flight_index = index
			dart.powered = bool(flight.get("power", false))
			dart.fly(from, flight.target, float(data.remaining))
			var actor := actors.get(int(data.get("peer_id", 0))) as PlayerView
			if actor != null: dart.paint(actor.color)
			dart.landed.connect(_on_dart_landed.bind(dart))
			_flying_darts.append(dart)
		var dart: DartView = _flying_darts[index]
		if is_instance_valid(dart):
			dart.size_multiplier = DartView.LARGE_FLIGHT_SIZE if bool(flight.get("large", false)) else 1.0
			dart.wear(_flight_look(actors.get(int(data.get("peer_id", 0))) as PlayerView, flight))
			dart.pierced = bool(flight.get("pierce", false))
			dart.victim_id = int(flight.get("victim", 0))
			dart.npc_victim = str(flight.get("npc_victim", ""))
			var remaining := float(data.remaining)
			if flight.has("hops"):
				var elapsed := maxf(float(flight.duration) - remaining, 0.0)
				var segments: Array = [[flight.bounce_at, flight.bounce_time]]
				segments.append_array(flight.hops)
				while segments.size() > 1 and elapsed >= float(segments[0][1]):
					elapsed -= float(segments.pop_front()[1])
				var next: Array = segments.pop_front()
				dart.redirect(next[0], maxf(0.01, float(next[1]) - elapsed))
				dart.queue_hops(segments)
			else:
				dart.redirect(flight.target, remaining)
	while _flying_darts.size() > flights.size():
		var extra: DartView = _flying_darts.pop_back()
		if is_instance_valid(extra): extra.queue_free()



## 다트가 멈춘 순간의 손맛: 과녁이 움찔하고 코르크 가루가 튀며 "턱" 소리가 난다. 판정과 무관하다.
## 2026-11-07: 과녁 면에 꽂힌 다트는 맞은 조각에 붙인다(BoardView.pin) — 판이 돌거나 벌어지면 다트도 같이 움직인다.
## 셔터 앞면·머신 몸체·벽에 박힌 다트는 과녁 면(z)에서 떨어져 있으므로 붙이지 않는다.
func _on_dart_landed(at: Vector3, hit_board: bool, dart: DartView = null) -> void:
	# 몸에 맞은 다트는 과녁이 아니라 사람 자리에서 멈춘다 → "툭" 소리·불꽃과 함께 맞은 사람 몸(가장 가까운 뼈)에 박고,
	# 그 사람을 따라 움직이다 몇 초 뒤 사라진다(2026-11-29 요청 ⑥ — 예전엔 바로 지워서 맞은 게 안 보였다).
	# NPC 몸에 맞은 다트(요청 ④ 방해꾼 손님)도 같은 처리다(npc_victim = NPC 노드 경로).
	if dart != null and is_instance_valid(dart) and (dart.victim_id != 0 or not dart.npc_victim.is_empty()):
		Sfx.play_at(self, "thunk", at, -1.0, 1.15)
		BurstFx.spawn(self, "sparks", at, Vector3.UP, Color.WHITE)
		if dart.victim_id != 0:
			_pin_to_body(dart, dart.victim_id, at)
		else:
			var npc := get_node_or_null(NodePath(dart.npc_victim)) as Node3D
			if npc != null: BodyPin.attach(dart, npc, at)
			else: dart.queue_free()
		return
	if dart != null and is_instance_valid(dart) and absf(at.z - TableView.BOARD_CENTER.z) < 0.03:
		var radius: float = BoardLayout.RADIUS * TableView.BOARD_SCALE
		# 우선 이 화면의 판 모양으로 붙이고(바로 꽂힌 느낌), 방장 판정 결과가 있으면 그 자리로 바로잡는다.
		table.board.pin(dart, Vector2(at.x - TableView.BOARD_CENTER.x, at.y - TableView.BOARD_CENTER.y) / radius, dart.pierced)
		dart.on_face = true
		if dart.throw_id != 0:
			_unsettled_darts.append(dart)
			_settle_board_darts()
	elif dart != null and is_instance_valid(dart) and hit_board and _in_board_gap(at):
		# 머신 구멍 안, 과녁 면보다 뒤(갈라진 틈 사이 보조판)에 꽂힌 0점 다트는 빠져 떨어진다 — 모인 조각에 꽂힌 것처럼 보이지 않게.
		dart.drop_out()
	elif dart != null:
		# 과녁 면이 아닌 곳에서 멈춘 다트 중 허공에 뜬 것(비행 제한시간으로 멈춘 발 등)을 정리한다(요청 ⑥ 안전망).
		_catch_floating_dart(dart, at)
	if hit_board:
		_board_shake = 1.0
		BurstFx.spawn(self, "cork", at, table.board.global_basis.z)
		Sfx.play_at(self, "thunk", at, 0.0, randf_range(0.92, 1.08))
	else:
		Sfx.play_at(self, "bounce", at, -4.0)


## [2026-12-15] 방장 판정 결과(state.last_hit)의 다트 자리를 던짐 번호로 적어 둔다. 방장 화면은 _land_dart 직후,
## 손님 화면은 스냅샷이 올 때 _apply_state 가 부른다.
func _remember_board_result(hit: Dictionary) -> void:
	var id: int = int(hit.get("throw_id", 0))
	if id == 0 or _board_results.has(id):
		return
	var flights: Array = hit.get("flights", [hit])
	# 판 자리를 세지 않은 던짐(카드 없는 경기 등)은 빈 목록 = 손대지 않음(기다리던 다트도 끝낸다).
	if not flights.any(func(flight: Variant) -> bool: return flight is Dictionary and (flight as Dictionary).has("on_board")):
		flights = []
	_board_results[id] = flights
	while _board_results.size() > BOARD_RESULTS_KEPT:
		_board_results.erase(_board_results.keys().min())
	_settle_board_darts()


## 과녁 면에 꽂힌 다트를 방장이 점수를 센 자리로 옮긴다(BoardView.pin_at).
## 이 화면은 조각에 붙였는데 방장은 갈라진 틈이라고 센 다트는 떼어 떨어뜨린다(틈 다트는 빠져 떨어지는 원래 규칙 — _on_dart_landed).
## 이 화면도 못 붙인 다트(틈 · 판 밖)는 원래대로 그 자리에 둔다.
## "보이는 칸 = 점수 칸" 을 모든 화면에서 맞춘다 — 이 화면의 꽂힌 프레임과 방장의 판정 순간이 달라도(끊김 · 지연) 같다.
func _settle_board_darts() -> void:
	var waiting: Array = []
	for entry: Variant in _unsettled_darts:
		if not is_instance_valid(entry):
			continue
		var dart := entry as DartView
		if dart.board_settled:
			continue
		if not _board_results.has(dart.throw_id):
			waiting.append(dart)
			continue
		var flights: Array = _board_results[dart.throw_id]
		dart.board_settled = true
		if dart.flight_index >= flights.size():
			continue
		var flight: Dictionary = flights[dart.flight_index]
		if not flight.has("on_board"):
			continue  # 셔터 · 보조판 발: 과녁 면에 꽂힌 다트가 아니다.
		if bool(flight.on_board) and flight.get("board_at") is Vector2:
			table.board.pin_at(dart, flight.board_at)
		elif table.board.unpin(dart, _darts):
			dart.drop_out()
	_unsettled_darts = waiting


## 다트가 멈춘 자리가 머신 구멍 안이면서 과녁 면보다 뒤(갈라진 틈 사이 보조판)인가.
func _in_board_gap(at: Vector3) -> bool:
	var from_center := Vector2(at.x - TableView.BOARD_CENTER.x, at.y - TableView.BOARD_CENTER.y)
	return at.z < TableView.BOARD_CENTER.z - 0.03 and from_center.length() <= BoardChaos.WINDOW_RADIUS * BoardLayout.RADIUS * TableView.BOARD_SCALE


func _clear_darts() -> void:
	_flying_darts.clear()
	for child in _darts.get_children():
		_darts.remove_child(child)
		child.queue_free()
	# 과녁 조각에 붙여 둔 다트(BoardView.pin)도 함께 지운다.
	table.board.clear_pins()


## 다트 머신 모양(회전·분리·셔터)을 과녁과 머신 그림에 옮긴다. 모든 화면에서 매 프레임.
## 효과가 걸린 동안은 방장 모양(MatchController.chaos_shape)을 그대로 쓰고 — 꽂힌 자리 판정과 같아야 한다 —
## 효과가 끝나면 제자리로 부드럽게 돌아간다(차례가 바뀔 때 판이 덜컥 튀지 않게).
func _show_chaos(delta: float) -> void:
	var target: Dictionary = controller.chaos_shape()
	var active: bool = absf(float(target.angle)) > 0.0 or float(target.split) > 0.0 or float(target.shutter) > 0.0 or float(target.get("vertical", 0)) > 0 or float(target.get("horizontal", 0)) > 0 or Vector2(target.get("move", Vector2.ZERO)).length() > 0 or not is_equal_approx(float(target.get("scale", 1.0)), 1.0)
	if active or _shown_chaos.is_empty() or controller.state.phase in [MatchState.Phase.AIMING, MatchState.Phase.FLIGHT]:
		_shown_chaos = target.duplicate()
	else:
		var weight: float = 1.0 - exp(-CHAOS_SETTLE_RATE * delta)
		_shown_chaos.angle = lerp_angle(float(_shown_chaos.angle), 0.0, weight)
		_shown_chaos.split = lerpf(float(_shown_chaos.split), 0.0, weight)
		_shown_chaos.shutter = lerpf(float(_shown_chaos.shutter), 0.0, weight)
		_shown_chaos.cover = false
		_shown_chaos.vertical = lerpf(float(_shown_chaos.get("vertical", 0)), 0, weight)
		_shown_chaos.horizontal = lerpf(float(_shown_chaos.get("horizontal", 0)), 0, weight)
		_shown_chaos.move = Vector2(_shown_chaos.get("move", Vector2.ZERO)).lerp(Vector2.ZERO, weight)
		_shown_chaos.scale = lerpf(float(_shown_chaos.get("scale", 1.0)), 1.0, weight)
		# 턴 종료 때 타일 사이 간격과 후면 보조판도 같은 속도로 접는다.
		_shown_chaos["petal"] = lerpf(float(_shown_chaos.get("petal", 0.0)), 0.0, weight)
		_shown_chaos["insert"] = lerpf(float(_shown_chaos.get("insert", 0.0)), 0.0, weight)
	table.board.show_chaos(_shown_chaos)
	if table.machine != null:
		table.machine.show_chaos(_shown_chaos, delta)


## 방장이 한 발을 확정한다. 과녁까지 가는 길에 사람 몸이 있으면 거기서 멈춘다(몸으로 막기 — 0점 + 맞은 사람 스턴).
## pierce = 관통 다트 카드(2026-11-21): 몸을 뚫고 지나간다(막는 사람을 세지 않는다). 2027-01-02부터 한 발이 아니라 차례 내내다.
func solve_dart(aim: Vector2, charge: float, peer_id: int = 0, speed_multiplier: float = 1.0, pierce: bool = false) -> Dictionary:
	var config := throw_input.config
	var thrower_id: int = peer_id if peer_id != 0 else controller.local_peer_id
	var actor: PlayerView = actors[thrower_id] as PlayerView
	var start: Vector3 = actor.eye_position()
	var bodies: Array = [] if pierce else _dart_bodies(thrower_id)
	var radius: float = BoardLayout.RADIUS * TableView.BOARD_SCALE
	var aim_target := TableView.BOARD_CENTER + Vector3(aim.x * radius, aim.y * radius, 0)
	var speed: float = lerpf(config.minimum_speed, config.maximum_speed, charge) * speed_multiplier
	var direction: Vector3 = (aim_target - start).normalized()
	var nominal_time: float = start.distance_to(aim_target) / config.maximum_speed
	if controller.cards != null and bool(controller.cards.modifiers(thrower_id).get("repeat", false)) and controller.cards.last_landing.is_finite():
		nominal_time = start.distance_to(aim_target) / speed
	var initial: Vector3 = direction * speed + Vector3.UP * config.gravity * nominal_time * 0.5
	var board_time: float = (TableView.BOARD_CENTER.z - start.z) / initial.z
	var infill_time: float = board_time + BoardChaos.INFILL_FRONT / initial.z
	var previous: Vector3 = start
	var previous_time: float = 0
	var step: float = 1.0 / 120.0
	while previous_time < config.flight_limit:
		var time: float = minf(previous_time + step, config.flight_limit)
		var crosses_board: bool = board_time > previous_time and board_time <= time
		var crosses_infill := not crosses_board and infill_time > previous_time and infill_time <= time
		if crosses_board:
			time = board_time
		elif crosses_infill:
			time = infill_time
		var point: Vector3 = config.position_at(start, initial, time)
		# 몸이 먼저다: 벽보다 앞에 있는 사람에게 맞으면 거기서 끝난다.
		var body: Dictionary = BodyHit.first(previous, point, bodies)
		if not body.is_empty():
			var entry: Dictionary = bodies[int(body.index)]
			var stop_time: float = maxf(lerpf(previous_time, time, float(body.ratio)), 0.02)
			if entry.player == null:
				# [요청 ④] 과녁 앞을 가로지르던 손님에게 맞았다: 0점 · 손님이 화낸다(MatchController._land_dart → npc_hit).
				var npc_stop: Dictionary = _flight_result(start, body.point, stop_time, Vector2.INF, 0, "손님 몸에 맞음!")
				npc_stop["npc_victim"] = str(entry.npc)
				return npc_stop
			var victim: MatchPlayer = entry.player
			return _flight_result(start, body.point, stop_time,
				Vector2.INF, 0, "%s 몸에 맞음!" % victim.display_name, victim.peer_id)
		var query := PhysicsRayQueryParameters3D.create(previous, point, 1)
		var collision: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if not collision.is_empty():
			var ratio: float = previous.distance_to(collision.position) / maxf(previous.distance_to(point), 0.0001)
			var hit_time: float = lerpf(previous_time, time, ratio)
			var reason: String = "바닥 · 실패" if collision.normal.y > 0.5 else "벽 · 실패"
			return _flight_result(start, collision.position, maxf(hit_time, 0.01), Vector2.INF, 0, reason)
		if crosses_board or crosses_infill:
			var hit := Vector2(point.x - TableView.BOARD_CENTER.x, point.y - TableView.BOARD_CENTER.y) / radius
			var shape_time: float = controller.solve_landing_in if controller.solve_landing_in >= 0.0 else time
			var shape: Dictionary = controller.cards.shape_now(shape_time) if controller.cards != null and controller.state.active_player() != null else BoardChaos.rest()
			if crosses_board:
				var guarded := not pierce and BoardChaos.covered(hit, shape)
				shape.cover = false
				var on_tile := BoardChaos.locate(hit, shape, BoardView.BoardArt.BACKING_RATIO).is_finite()
				if guarded or on_tile:
					var points: int = 0 if guarded else BoardChaos.score(hit, shape, actor.identity.layout)
					return _flight_result(start, point, time, hit, points, "%d점 적중" % points)
			elif BoardChaos.on_infill(hit, shape):
				var stop := _flight_result(start, point, time, hit, 0, "보조판 · 0점")
				stop["infill_hit"] = true
				return stop
		previous = point
		previous_time = time
	return _flight_result(start, previous, config.flight_limit, Vector2.INF, 0, "비행 제한시간 · 실패")


## 튕겨 나온 두 구간을 실제 그리는 포물선 위에서 검사한다. 관통 카드도 벽·바닥에는 막힌다.
func _rebound_contact(start: Vector3, end: Vector3, duration: float, peer: int, pierce: bool) -> Dictionary:
	var config := throw_input.config
	var velocity := config.initial_velocity(start, end, duration)
	var bodies: Array = [] if pierce else _dart_bodies(peer)
	var previous := start
	var time := 0.0
	while time < duration:
		var next := minf(time + 1.0 / 120.0, duration)
		var point := config.position_at(start, velocity, next)
		var body := BodyHit.first(previous, point, bodies)
		var ray := PhysicsRayQueryParameters3D.create(previous, point, 1)
		var wall := get_world_3d().direct_space_state.intersect_ray(ray)
		var wall_ratio := INF
		if not wall.is_empty(): wall_ratio = previous.distance_to(wall.position) / maxf(previous.distance_to(point), 0.00001)
		if not body.is_empty() and float(body.ratio) <= wall_ratio:
			var entry: Dictionary = bodies[int(body.index)]
			if entry.player == null:
				var npc_stop: Dictionary = _flight_result(start, body.point, maxf(0.001, lerpf(time, next, body.ratio)), Vector2.INF, 0, "손님 몸에 맞음")
				npc_stop["npc_victim"] = str(entry.npc)
				return npc_stop
			var victim: MatchPlayer = entry.player
			return _flight_result(start, body.point, maxf(0.001, lerpf(time, next, body.ratio)), Vector2.INF, 0, "몸에 맞음", victim.peer_id)
		if not wall.is_empty():
			return _flight_result(start, wall.position, maxf(0.001, lerpf(time, next, wall_ratio)), Vector2.INF, 0, "벽에 맞음")
		time = next
		previous = point
	return {}


## 투척선 앞 다트 홀에 선 사람들. 펜스 제거 후 앞 공간 전체에서 실제 몸과 교차하면 막힌다.
## 투척선 뒤 던지는 칸에는 여럿이 몰려 서기 때문에(차례를 기다리거나 구경하거나) 거기까지 세면
## 대기 인원이 발사를 막지 않도록 투척선 뒤는 제외한다.
func _dart_bodies(thrower_id: int) -> Array:
	var bodies: Array = []
	var thrower := actors.get(thrower_id) as PlayerView
	for id: int in actors:
		var other := actors[id] as PlayerView
		if id == thrower_id or not other.visible or other.identity == null or other.seated:
			continue
		if thrower != null and BodyHit.too_close(thrower.global_position, other.global_position):
			continue
		if TableView.in_block_zone(other.global_position):
			bodies.append({"player": other.identity, "position": other.global_position,
				"plate": other.body_scale if bool(other.identity.card_effects.get("body_reward", false)) else 0.0, "facing": other.rotation.y})
	# [요청 ④] 과녁 앞 다트 홀을 비틀비틀 가로지르는 손님(NPC)도 다트를 막는다. 물리 몸이 없어 사람과 같은 캡슐(BodyHit)로 잰다.
	if lounge != null and lounge.has_method("npc_bodies"):
		for npc: Node3D in lounge.npc_bodies():
			if TableView.in_block_zone(npc.global_position):
				bodies.append({"player": null, "npc": String(get_path_to(npc)), "position": npc.global_position})
	return bodies


## [요청 ④ · 방장] MatchController 가 손님에게 막힌 발을 확정한 순간 부른다.
func _npc_dart_hit(path: String, thrower_id: int) -> void:
	if lounge != null and lounge.has_method("npc_dart_hit"):
		lounge.npc_dart_hit(path, thrower_id)


## victim = 몸에 맞은 사람의 peer ID(0 = 사람에게 안 맞음). 스냅샷으로 모든 화면이 같은 값을 본다.
func _flight_result(start: Vector3, target: Vector3, duration: float, hit: Vector2, points: int, reason: String,
		victim: int = 0) -> Dictionary:
	# 실패의 무한 좌표는 네트워크/JSON에 넣지 않는다.
	return {"start": start, "target": target, "duration": duration, "x": hit.x if hit.is_finite() else 99.0,
		"y": hit.y if hit.is_finite() else 99.0, "points": points, "base": points, "reason": reason, "victim": victim}


func sync_room(room: RoomState) -> void:
	if controller.card_test_active and not can_start_card_test():
		stop_card_test()
	controller.room_settings = room.settings
	if room.settings.social_lobby:
		controller.config.rounds = room.settings.rounds
		controller.config.turn_seconds = room.settings.dart_seconds
	controller.sync_roster(room)
	# 방 인원수만큼만 의자·매트를 깐다(2인 방 = 마주 보는 두 자리). 사람이 들고 나도 빈자리는 남는다.
	# 2026-11-08: 깔린 자리 수만큼 원형 테이블을 똑같이 나눈 자리로 옮긴다(3인 = 120도씩). 앉기·봇 자리·카드 매트가 모두 이 배치를 본다.
	# 배우(PlayerView)를 만들기 전에 정해야 봇이 처음부터 새 자리에 앉는다.
	var seats: Array[int] = room.shown_seats()
	TableView.arrange_seats(seats)
	table.show_seats(seats)
	# 대기실에서 인원수가 바뀌면 이미 앉아 있던 사람·봇도 옮겨진 의자로 같이 옮겨 앉는다.
	for view: PlayerView in actors.values():
		if view.seated and view.identity != null:
			view.position = TableView.seat_spot(view.identity.seat)
	if room.phase == RoomState.Phase.LOBBY:
		for player in controller.state.players:
			if actors.has(player.peer_id): continue
			var view := PLAYER_SCENE.instantiate() as PlayerView
			_players_root.add_child(view)
			view.configure(player, 0.0, false, _bots_waiting_in_lobby())
			actors[player.peer_id] = view
	_apply_state()
	if lounge != null: lounge.apply_theme()
