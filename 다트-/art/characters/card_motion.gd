extends RefCounted
## [카드 몸짓 — 2026-12-19 사용자 "카드 효과를 캐릭터에도: 졸림이면 꾸벅꾸벅 조는 모션처럼"] 디자인 담당 소유.
## class_name 을 만들지 않는다(열린 편집기가 새 class_name 을 못 읽는 함정) — preload 로 부른다.
##
## [예전] PlayerView 가 모델 전체를 통나무처럼 조금 기울였다(2026-12-17). 다리까지 같이 기울어 어떤 카드인지 읽히지 않았다.
## [지금] 뼈를 움직인다. 발은 바닥에 붙이고(두 마디 IK) 골반 · 허리 · 가슴 · 고개 · 어깨 · 팔이 따로 논다.
##   ① 걸려 있는 효과: 경기 상태 card_effects 만 읽는다 → 모든 화면이 같은 몸짓을 본다.
##      [2026-12-22] 몸짓은 카드가 걸리는 순간 한 번만 크게 하고(ONCE), 그 뒤로는 소품만 남는다. 예전에는 풀릴 때까지 계속해서
##      서너 장이 걸리면 졸면서 휘청이는 식으로 섞여 어떤 카드인지 알 수 없었다. 거의 같이 걸리면 하나씩 이어서 한다.
##   ② 한 번 하는 손짓(play): 카드를 쓴 순간(MatchController.card_played). 쓴 사람 = CASTER, 당한 사람 = VICTIM 표.
##   ③ 잠깐 거는 상태(hold): 속박 그물 · 끌려감 · 카드에 맞아 기절(game/match/card_world.gd).
## 소품과 떠다니는 표시는 card_props.gd, 손에 든 다트 모양은 game/dart/dart_dress.gd 가 맡는다.
##
## [면이 안 접히게] 여기서 정한 자세는 CharacterPoseLayer 가 자세 안전장치(character_pose_safety.gd) 앞에서 얹는다 →
##   목 · 고개 · 어깨 · 손목 한계와 "팔은 몸통 밖으로" 가 그대로 걸린다. 허리와 가슴은 body_flow.gd BEND_LIMIT 에서 자른다.
## [부드러움] 여기서는 "어디로 가고 싶은가"만 적는다. 마디 시간차 · 팔이 도는 길 · 팔꿈치 · 손목은 body_flow.gd 가 붙인다.
## [좌표] 쉬는 자세 뼈대 공간(m) · 정면 −Z · 오른쪽 +X · 키 1.8. 손 자리는 가슴을 따라 움직인다.
## [각도] Vector3(앞으로 숙임, 왼쪽으로 돌기, 오른쪽으로 기울기) 라디안.

const TackleMotion = preload("res://art/characters/tackle_motion.gd")
## 자세 그릇 · 뼈에 얹는 곳(2026-12-22 부터 모든 몸짓이 같은 곳을 지난다).
const Pose = preload("res://art/characters/body_pose.gd")
const BodyFlow = preload("res://art/characters/body_flow.gd")
const ArmTwist = preload("res://art/characters/arm_twist.gd")
const ScreenDebuff = preload("res://game/card_round/fx/screen_debuff.gd")

## 효과가 걸리고 풀릴 때 몸짓이 바뀌는 시간(초).
const ENTER_SECONDS: float = 0.3
## 남이 쓴 카드가 날아와 몸에 꽂히는 때(카드를 쓴 뒤 초, card_world.gd VICTIM_DELAY). 그 전에는 소품도 몸짓도 나오지 않는다.
## [2026-12-26] 카드를 크게 들어 보이고 던지느라 0.60 → 0.89 로 늦췄다. 되돌리려면 여기와 LINGER 를 같이 줄인다(card_cast.gd GO_AT 이 따라온다).
const ARRIVE_SECONDS: float = 0.89
## 들어 보인 채 멈춰 있는 시간(초). 무엇이 튀어나왔는지 볼 틈.
const LINGER: float = 0.15
## 걸리는 순간 한 번만 하는 몸짓: 상태 → [길이(초), 빠르기]. 느린 몸짓은 짧은 시간에 다 보이게 빨리 돌린다.
## 여기 없는 것은 풀릴 때까지 계속한다: 자세가 곧 효과인 속박 · 끌려가기 · 몸으로 받기 · 3초를 세는 강제 발사, 1.7초마다 튀는 딸꾹질.
const ONCE := {
	"drowsy": [2.6, 1.12], "dizzy": [2.2, 1.0], "drunk": [2.4, 1.7], "confused": [2.3, 1.25], "wind": [2.2, 1.0],
	"heavy": [2.0, 1.6], "strong": [2.0, 1.0], "slow": [2.0, 1.2], "fast": [1.8, 1.0], "scope": [2.4, 2.6],
	"empty": [2.2, 1.3], "dark": [2.3, 1.7], "top_heavy": [1.9, 1.9], "jitter": [1.9, 1.0], "twitchy": [2.0, 1.0],
	"swat": [1.9, 1.0], "spark": [1.8, 1.0],
}
## 앞 몸짓이 끝나기 이만큼 전(초)에 다음 몸짓을 시작한다 · 움찔이 이만큼 지나면(초) 이어서 시작한다.
const ONCE_JOIN: float = 0.35
const FLINCH_JOIN: float = 0.45
## 꽂힌 뒤 몸짓을 시작하기까지 두는 틈(초). 움찔은 다른 신호로 같은 때에 오므로, 한두 프레임 늦어도 움찔이 먼저다.
const ONCE_WAIT: float = 0.12
## [2026-12-26 사용자 "왕대두 카드 효과를 마법을 거는 것처럼"] 물건을 던지지 않고 주문을 거는 카드. 지팡이는 card_gear.gd wand, 빛은 game/match/cast/spell.gd.
const SPELLS: Array[String] = ["big_head"]
## 카드가 지팡이로 바뀌는 때 · 마법진을 그리는 동안(시작, 끝) · 주문이 떠나는 때 · 머리에 닿는 때(카드를 쓴 뒤 초).
const HEX_WAND: float = 0.25
const HEX_DRAW := Vector2(0.32, 0.80)
const HEX_GO: float = 0.96
const HEX_HIT: float = 1.28
## 마법진 가운데(쉬는 자세 좌표)와 반지름(m): 남에게 = 몸 앞에 세운다 · 나에게 = 머리 위에 눕힌다.
const HEX_RING := Vector3(0.10, 1.52, -0.98)
const HEX_CROWN := Vector3(0.0, 2.24, -0.04)
const HEX_RADIUS: float = 0.27
## 왕머리: 주문이 닿은 뒤 세 번에 걸쳐 커진다 [시작하는 때(초), 커지는 몫(합 1)].
const SWELLS: Array = [[0.06, 0.26], [0.26, 0.32], [0.48, 0.42]]
## 걸린 몸짓이 시작되는 때가 다른 상태(없으면 ARRIVE_SECONDS).
const ARRIVALS := {"top_heavy": HEX_HIT}
## 딸꾹질 간격(초) — 화면 효과(card_screen_effects.gd HICCUP_BEAT)와 같은 박.
const HICCUP_BEAT: float = 1.7
## 자주 쓰는 손목 자리와 팔꿈치가 향하는 쪽(오른손 기준, 왼손은 x 를 뒤집는다).
const HAND_WIDE := Vector3(0.60, 1.06, -0.10)
const HAND_CHEST := Vector3(0.20, 1.12, -0.34)
const ELBOW_DOWN := Vector3(0.35, -1.0, 0.25)

## 카드를 쓴 사람의 손짓(카드 id → 손짓). 없으면 대상이 나면 "absorb", 남이면 "cast". 빈 글자 = 다른 몸짓이 이미 있다.
const CASTER := {
	"times_0": "praise", "steal": "snatch", "half": "grab", "pickpocket": "sneak", "swap_turn": "twirl", "skip_turn": "skip",
	"random_card": "twirl", "number_shuffle": "twirl", "board_spin": "twirl", "score_random": "twirl", "mine": "plant",
	"hand_shuffle": "conjure", "oneshot": "toast", "bind": "", "pull": "fish", "tackle": "", "card_throw": "",
}
## 당한 사람의 손짓. 없으면 "flinch"(움찔).
const VICTIM := {
	"timer_cut": "watch", "pickpocket": "pat", "skip_turn": "boing", "hand_shuffle": "robbed", "oneshot": "gulp", "steal": "frisked", "big_head": "hexed",
}
## 당한 사람이 움직이기 시작하는 때(카드를 쓴 뒤 초). 없으면 카드가 날아가 꽂히는 때(card_world.gd VICTIM_DELAY).
## 가로채기 = 늘어난 팔이 닿는 때 · 소매치기 = 카드가 빠져나간 뒤 · 점프 = 발밑에서 용수철이 튀어나오는 때.
const VICTIM_WAIT := {"steal": 0.56, "pickpocket": 1.40, "skip_turn": 0.30, "big_head": HEX_HIT}
## 당한 사람 머리 위에 잠깐 뜨는 표시(card_props.gd SIGNS). 없으면 "hit"(느낌표).
const VICTIM_SIGN := {"timer_cut": "clock", "skip_turn": "", "pickpocket": "lost", "steal": "", "hand_shuffle": "", "big_head": ""}
## 나중에 뜨는 표시 [이름, 카드를 쓴 뒤 초]: 털린 것을 알아챈 뒤 · 용수철에서 떨어져 시무룩해진 뒤.
const LATE_SIGN := {"steal": ["lost", 1.45], "skip_turn": ["dots", 1.85]}
## 대상이 "모두"인 카드 — 쓴 사람 말고 모두가 움찔한다.
const HITS_EVERYONE: Array[String] = ["all_dizzy", "hand_shuffle"]
## 손짓 길이(초).
const GESTURES := {
	"cast": 1.30, "absorb": 1.25, "praise": 2.6, "grab": 0.95, "twirl": 1.1, "plant": 1.2, "conjure": 3.8, "toast": 1.0,
	"blasted": 1.5, "fish": 1.5, "tug": 1.3, "flinch": 0.8, "knocked": 1.0, "robbed": 1.4, "watch": 2.3, "pat": 1.9, "slump": 1.6, "gulp": 1.5,
	"snatch": 2.5, "frisked": 1.9, "sneak": 2.8, "skip": 1.0, "boing": 2.5, "shove": 0.80, "shoved": 0.95,
	"hex": 1.95, "hex_self": 1.80, "hexed": 1.55,
}
## 지뢰가 손을 떠나는 때(카드를 쓴 뒤 초).
const PLANT_LET_GO: float = 0.36
## 오른손을 비우고 하는 손짓(쥐고 있던 다트는 그동안 감춘다). 상대 쪽으로 몸도 돌린다(PlayerView._follow_partner).
const HAND_FREE: Array[String] = ["snatch", "sneak", "shove", "hex", "hex_self"]


## 상태 · 손짓마다 짓는 표정: 이름 → [표정(body_pose.gd MOODS), 세기, 손 모양(-1 = 그대로, 0 편 손 ~ 1 주먹)].
## 표정은 몸짓과 함께 바뀌어야 읽힌다(굳은 얼굴로 놀라면 인형이다).
const FEELS := {
	"drowsy": ["drowsy", 1.0, -1.0], "dizzy": ["pain", 0.6, -1.0], "drunk": ["drowsy", 0.5, -1.0], "hiccup": ["shock", 0.45, -1.0],
	"confused": ["puzzled", 1.0, -1.0], "wind": ["effort", 0.7, -1.0], "heavy": ["effort", 1.0, 0.8], "strong": ["smug", 0.8, 1.0],
	"slow": ["drowsy", 0.4, -1.0], "fast": ["joy", 0.5, -1.0], "scope": ["focus", 1.0, -1.0], "empty": ["shock", 0.5, -1.0],
	"dark": ["scared", 0.8, -1.0], "guard": ["focus", 0.8, 1.0], "top_heavy": ["puzzled", 0.6, -1.0], "bind": ["angry", 0.6, 0.9],
	"pulled": ["shock", 0.8, -1.0], "jitter": ["shock", 0.5, -1.0], "twitchy": ["focus", 0.5, -1.0], "fuse": ["scared", 1.0, 0.9],
	"spark": ["shock", 1.0, -1.0], "swat": ["angry", 0.6, 0.1],
	"cast": ["focus", 0.8, -1.0], "absorb": ["joy", 0.8, -1.0], "praise": ["laugh", 1.0, 0.05], "grab": ["focus", 0.7, -1.0],
	"twirl": ["smug", 0.8, -1.0], "plant": ["smug", 0.7, -1.0], "conjure": ["focus", 0.9, 0.1], "toast": ["joy", 1.0, -1.0],
	"blasted": ["shock", 1.0, 0.15], "fish": ["effort", 0.7, 0.95], "tug": ["effort", 1.0, 1.0], "flinch": ["scared", 1.0, -1.0],
	"knocked": ["pain", 1.0, 0.2], "robbed": ["shock", 0.9, -1.0], "watch": ["calm", 0.8, -1.0], "pat": ["calm", 0.9, -1.0],
	"slump": ["sad", 1.0, 0.35], "gulp": ["scared", 0.7, -1.0], "snatch": ["smug", 0.8, -1.0], "frisked": ["shy", 0.8, -1.0],
	"sneak": ["smug", 0.6, -1.0], "skip": ["joy", 0.8, -1.0], "boing": ["shock", 0.8, 0.1],
	"shove": ["effort", 0.7, 0.0], "shoved": ["shock", 0.9, 0.15],
	"hex": ["smug", 0.7, 0.95], "hex_self": ["focus", 0.7, 0.95], "hexed": ["shock", 1.0, 0.1],
}

## 걸린 카드 효과(경기 상태 card_effects). PlayerView 가 매 프레임 넣는다.
var effects: Dictionary = {}
## 지금 몸 상태. CharacterMotion.animate 가 넣는다.
## 손이 바쁜가: 오른손 = 겨누기 · 던지기 · 마시기 · 가리키기, 왼손 = 카드 부채. carrying = 오른손에 다트를 쥐고 다니는 중.
var seated: bool = false
var airborne: bool = false
var moving: float = 0.0
var right_busy: bool = false
var left_busy: bool = false
var carrying: bool = false
## 왼손에 카드 부채만 들고 있는가(춤 · 환호 중이 아님). 그러면 부채를 든 채로 몸짓에 왼손을 쓴다.
var holding: bool = false
## 지금 이 사람이 던질 차례인가(몸으로 받기 과녁판을 내려놓는다).
var on_turn: bool = false
## 끌려가거나 떠밀리는 쪽(쉬는 자세 좌표의 수평 방향, 길이 1). PlayerView.set_card_way 가 넣는다.
var way := Vector3.FORWARD
## 화면 흔들림 줄이기(설정): 떨림 · 튀는 몸짓을 작게.
var calm: bool = false

## 지금 뼈 덧칠 무게(0 이면 아무것도 안 한다).
var weight: float = 0.0
## 모델 전체를 띄우는 높이(m)와 눌림(+ 위아래로 늘어남). PlayerView 가 모델 노드에 넣는다.
var hop: float = 0.0
var squash: float = 0.0
## 왼손이 카드 부채를 든 채 손짓에 쓰이는 정도(0~1) — character_prop_grip.gd 가 부채 팔 무게를 이만큼 뺀다.
var left_take: float = 0.0
## 소품(card_props.gd)이 읽는 값: 잠든 깊이 0~1 · 딸꾹 세기 0~1 · 딸꾹 번호 · 빙글 도는 각.
var sleep: float = 0.0
var hiccup: float = 0.0
var hiccup_count: int = 0
var spin: float = 0.0
## 지금 하는 손짓 이름과 지난 시간. 소품이 같이 읽는다.
var gesture: String = ""
var gesture_time: float = 0.0
## 가로채기: 오른팔이 늘어난 정도(0~1)와 손이 갈 자리(월드, 상대의 주머니). 자리는 PlayerView 가 매 프레임 넣는다.
var stretch: float = 0.0
var goal := Vector3.INF
## 손바닥으로 밀기: 오른 손바닥을 앞으로 세운 정도(0~1). CharacterMotion 이 손목에 넣는다.
var palm: float = 0.0
## 왕머리 주문이 머리에 닿은 뒤 지난 시간(초). 음수 = 아직 안 닿았다.
var _swollen: float = -1.0

## 경기 마무리 무대(game/match/finale/finale_actor.gd)가 넣는다: 자세를 통째로 정하는 함수 func(Pose) 와,
## 맨 끝에 뼈 배율을 만지는 함수 func(Skeleton3D). 경기 중인 몸은 둘 다 비어 있다.
var director := Callable()
var finisher := Callable()

var _rig: Skeleton3D
var _bones: Dictionary = {}
## 상태 이름 → 지금 세기(0~1) · 걸린 뒤 지난 시간.
var _power: Dictionary = {}
var _clock: Dictionary = {}
## 한 번 하는 몸짓: 걸린 상태 → 카드가 꽂히기까지 남은 시간(0 이하 = 꽂혔다) · 차례를 기다리는 이름 · 하는 중 [{name, t}].
var _known: Dictionary = {}
var _line: Array[String] = []
var _acts: Array[Dictionary] = []
var _wait: float = 0.0
var _begun: bool = false
## 잠깐 거는 상태 → 남은 시간.
var _held: Dictionary = {}
## 온몸이 탔는가(지뢰). 아니면 얼굴만 그을린다(강제 발사). 소품(card_gear.gd SOOT_SHADER)이 읽는다.
var charred: bool = false
var _free := Vector2.ONE
var _pose := Pose.new()
var _mirror: bool = false
var _body_scale: float = 1.0
var _pop: float = 10.0
var _sway_time: float = 0.0


func _init(rig: Skeleton3D) -> void:
	_rig = rig
	for bone_name: String in ["hips", "spine", "chest", "neck", "head"]:
		_bones[bone_name] = rig.find_bone(bone_name)
	for side: String in ["R", "L"]:
		for part: String in ["clavicle", "upper_arm", "forearm", "hand", "thigh", "shin", "foot"]:
			_bones["%s.%s" % [part, side]] = rig.find_bone("%s.%s" % [part, side])


## 카드 id 로 쓴 사람 · 당한 사람의 손짓 이름을 고른다. to_self = 나에게 쓰는 카드.
static func caster_gesture(id: String, to_self: bool) -> String:
	if SPELLS.has(id): return "hex_self" if to_self else "hex"
	return CASTER.get(id, "absorb" if to_self else "cast")


static func victim_gesture(id: String) -> String:
	return VICTIM.get(id, "flinch")


## 당한 사람이 움직이기 시작하는 때(카드를 쓴 뒤 초). 표에 없으면 usual.
static func victim_wait(id: String, usual: float) -> float:
	return float(VICTIM_WAIT.get(id, usual))


static func victim_sign(id: String) -> String:
	return VICTIM_SIGN.get(id, "hit")


## 몸으로 받기 보상: 온몸을 가리는 과녁판을 들고 있는가. 오른손이 바빠도(손 흔들기 · 응원) 판은 그대로다 — 맞는 판정(BodyHit)과 같아야 한다.
func plate_up() -> bool:
	return bool(effects.get("body_reward", false)) and not seated and not on_turn


## 오른팔까지 쓰는 큰 손짓을 하는 중인가(무효 · 손패 랜덤 섞기 · 가로채기 · 소매치기). 그 사이에는 움찔하지 않는다.
func grand() -> bool:
	return gesture == "praise" or gesture == "conjure" or HAND_FREE.has(gesture)


## 오른손을 비웠는가(쥐고 있던 다트를 감춘다).
func empties_hand() -> bool:
	return HAND_FREE.has(gesture)


## 상대 쪽으로 몸을 돌리고 있는가. 끝나기 조금 전에 제자리로 돌아간다.
func faces_partner() -> bool:
	return HAND_FREE.has(gesture) and gesture_time < float(GESTURES[gesture]) - 0.45


## 손짓을 한 번 한다(새 손짓이 앞의 것을 끊는다). 시작했으면 true.
func play(name: String) -> bool:
	if not GESTURES.has(name):
		return false
	# 태양 숭배 · 손패 섞기 · 훔치기는 크게 벌이는 연출이라 그 사이에 움찔하지 않는다.
	if name == "flinch" and grand():
		return false
	gesture = name
	gesture_time = 0.0
	# 오른손이 겨누거나 다트를 쥐고 있으면 왼손(카드 쥔 손)으로 한다.
	_mirror = (right_busy or carrying) and not HAND_FREE.has(name)
	return true


## 잠깐 걸리는 상태: "bind"(밧줄에 묶여 꼼짝 못 함) · "pulled"(낚싯줄에 끌려감) · "soot"(터진 뒤 그을림).
func hold(name: String, seconds: float) -> void:
	_held[name] = seconds


func release(name: String) -> void:
	_held.erase(name)


## 지뢰: 바로 온몸이 새까매진다. 쓰러져 있는 동안은 시간이 가지 않고, 일어난 뒤 seconds 초 동안 걷힌다.
func char_now(seconds: float) -> void:
	charred = true
	_held["soot"] = seconds
	_power["soot"] = 1.0


## 쓰러짐 등으로 바로 끝낸다.
func stop() -> void:
	gesture = ""
	charred = false
	_held.clear()
	_power.clear()
	_clock.clear()
	_acts.clear()
	weight = 0.0
	hop = 0.0
	squash = 0.0
	left_take = 0.0
	sleep = 0.0
	hiccup = 0.0
	stretch = 0.0


## 지금 보일 머리 크기. full = 다 커졌을 때의 배율. 주문이 닿기 전에는 그대로다가, 움찔 줄었다가 세 번에 걸쳐 뿅뿅 커진다.
func head_size(full: float) -> float:
	if full <= 1.05: return full
	if _swollen < 0.0: return 1.0
	var grown: float = 0.0
	for step: Array in SWELLS:
		var x: float = maxf(_swollen - float(step[0]), 0.0)
		grown += float(step[1]) * (1.0 - exp(-x * 13.0) * (1.0 if calm else cos(x * 27.0)))
	return 1.0 + (full - 1.0) * grown - (0.0 if calm else 0.14 * sin(clampf(_swollen / 0.09, 0.0, 1.0) * PI))


## 머리가 커지는 중인가(CharacterMotion 이 이때만 크기를 바로 따라간다).
func swelling() -> bool:
	return _swollen >= 0.0 and _swollen < 1.2


## 상태의 지금 세기(0~1). 소품이 켜고 끄는 데도 쓴다.
func power(name: String) -> float:
	return _power.get(name, 0.0)


func held(name: String) -> bool:
	return _held.has(name)


## 손짓에 쓰는 손의 뼈 이름(잔 소품이 따라간다).
func lead_bone() -> String:
	return "hand.L" if _mirror else "hand.R"


## 몸짓에 써도 되는 정도 [오른손, 왼손](0 = 다른 일로 바쁘다). body_flow.gd 가 읽는다.
func free_hands() -> Vector2:
	return Vector2(_free.x, maxf(_free.y, left_take))


## 걸려 있는가. 던질 차례를 기다리는 사람에게 쓴 카드는 값이 그 차례에야 켜진다 → 걸린 이름(active_mods)으로도 본다.
## [2026-12-22] 예전에는 값만 봐서, 기다리는 사람에게 전단지를 쓰면 움찔만 하고 차례가 시작될 때 여러 장이 한꺼번에 나왔다.
func _on(key: String) -> bool:
	return bool(effects.get(key, false)) or key in effects.get("active_mods", [])


func _goals() -> Dictionary:
	var kinds: Array = effects.get("active_kinds", [])
	var pace: float = float(effects.get("move_scale", 1.0))
	var dizzy: float = float(effects.get("dizzy", 0.0))
	if kinds.has("dizzy") or kinds.has("all_dizzy"):
		dizzy = 1.0
	elif dizzy > 0.0 or kinds.has("body_dizzy"):
		dizzy = maxf(dizzy, 0.55)
	return {
		"drowsy": 1.0 if _on("drowsy") or kinds.has("drowsy") else 0.0,
		"dizzy": dizzy,
		"drunk": float(_on("oneshot")),
		"hiccup": float(_on("hiccup")),
		"confused": float(kinds.has("reverse") or (effects.get("reverse_axes", Vector2.ONE) as Vector2) != Vector2.ONE),
		"wind": float(kinds.has("wind") or absf(float(effects.get("push", 0.0))) > 0.001),
		"heavy": float(float(effects.get("drop", 0.0)) > 0.001),
		"strong": float(_on("power")),
		"slow": float(pace < 0.99),
		"fast": float(pace > 1.01),
		"scope": float(_on("telescope")),
		"empty": float(_on("outbody")),
		"dark": float(_on("blackout")),
		"guard": float(_on("body_reward")),
		"top_heavy": float(float(effects.get("head_scale", 1.0)) > 1.05),
		"bind": float(_held.has("bind")),
		"pulled": float(_held.has("pulled")),
		"jitter": float(_on("caffeine")),
		"twitchy": float(float(effects.get("mouse_scale", 1.0)) > 1.05 or "mouse_scale" in effects.get("active_mods", [])),
		# 강제 발사: 기다리는 동안 걸리면 한 번 놀라고(spark), 던질 차례에는 3초 내내 다이너마이트를 멀리 든다(fuse).
		"spark": float(_on("hot_potato") and not bool(effects.get("hot_potato", false))),
		"fuse": float(bool(effects.get("hot_potato", false))),
		"swat": float(_on("flyers")),
		"soot": float(_held.has("soot")),
	}


## 매 프레임(CharacterMotion.animate). 세기 · 시각을 돌리고, 평소 움직임(living_motion.gd)이 담긴 pose 에 이번 프레임 몸짓을 더한다.
## pose 를 주지 않으면(시험 · 혼자 쓰는 곳) 빈 자세에 더한다.
func advance(delta: float, pose: Pose = null) -> void:
	if pose == null:
		pose = Pose.new()
	for name: String in _held.keys():
		_held[name] = float(_held[name]) - delta
		if _held[name] <= 0.0:
			_held.erase(name)
	_free.x = move_toward(_free.x, 0.0 if right_busy else 1.0, delta / 0.25)
	_free.y = move_toward(_free.y, 0.0 if left_busy else 1.0, delta / 0.25)
	var size: float = float(effects.get("body_scale", 1.0))
	if not is_equal_approx(size, _body_scale):
		_body_scale = size
		_pop = 0.0
	_pop += delta
	if _swollen >= 0.0: _swollen += delta
	_sway_time += delta
	if gesture != "":
		gesture_time += delta
		if gesture_time >= float(GESTURES[gesture]):
			gesture = ""
	_pose = pose
	weight = 0.0
	sleep = 0.0
	hiccup = 0.0
	left_take = 0.0
	stretch = 0.0
	palm = 0.0
	var goals: Dictionary = _goals()
	for name: String in goals:
		var goal: float = goals[name]
		# 걸리지 않은 상태는 세지 않는다(_power · _clock 에는 켜진 것만 있다).
		if goal <= 0.0 and not _power.has(name) and not _known.has(name):
			continue
		if ONCE.has(name) or name == "hiccup":
			goal = _arrived(name, goal, delta)
		var now: float = move_toward(_power.get(name, 0.0), goal, delta / ENTER_SECONDS)
		if now > 0.0:
			_power[name] = now
			_clock[name] = float(_clock.get(name, 0.0)) + delta
		else:
			_power.erase(name)
			_clock.erase(name)
	_begun = true
	_play_once(delta)
	# 과녁판은 두 손으로 든다 → 그동안 새로 걸린 카드는 손을 쓰지 않는다.
	if plate_up():
		_pose.drop_hands()
	for name: String in _power:
		if ONCE.has(name):
			continue
		weight = maxf(weight, _power[name])
		call("_" + name, _pose, smoothstep(0.0, 1.0, _power[name]), float(_clock[name]))
	# 몸은 평소대로 서 있어도 눈꺼풀과 코 방울은 계속 존다.
	if _power.has("drowsy"):
		sleep = _sleep_depth(_clock.drowsy) * float(_power.drowsy)
	for name: String in _power:
		if FEELS.has(name):
			_feel(FEELS[name], smoothstep(0.0, 1.0, _power[name]))
	if gesture != "":
		var total: float = GESTURES[gesture]
		var amount: float = smoothstep(0.0, 0.14, gesture_time) * (1.0 - smoothstep(total - 0.24, total, gesture_time))
		weight = maxf(weight, amount)
		call("_act_" + gesture, _pose, amount, gesture_time)
		if FEELS.has(gesture):
			_feel(FEELS[gesture], amount)
	if director.is_valid():
		weight = 1.0
		director.call(_pose)
	hop = _pose.hop if not airborne else 0.0
	# 키가 바뀌는 순간: 위아래로 늘었다 눌리며 출렁인다(1초에 잦아든다).
	squash = sin(_pop * 17.0) * exp(-_pop * 4.5) * (0.05 if calm else 0.16) if _pop < 1.2 else 0.0


## 표 한 줄(FEELS)을 얼굴과 손에 얹는다. 쥐는 손(다트 · 카드)은 소품 쪽이 정한다.
func _feel(row: Array, w: float) -> void:
	_pose.feel(row[0], float(row[1]) * w)
	var closed: float = row[2]
	if closed >= 0.0:
		if not right_busy or HAND_FREE.has(gesture):
			_pose.fingers(0, closed, w)
		if not left_busy:
			_pose.fingers(1, closed, w)


## 새로 걸린 카드는 몸에 꽂힐 때까지 기다렸다가 켜고, 그때 몸짓을 줄 세운다. 돌려주는 값 = 지금 보일 세기.
func _arrived(name: String, goal: float, delta: float) -> float:
	if goal <= 0.0:
		_known.erase(name)
		_line.erase(name)
		if name == "top_heavy": _swollen = -1.0
		return 0.0
	if not _known.has(name):
		# 처음 만들어진 캐릭터(경기 중에 들어온 사람의 화면)에 이미 걸려 있던 카드는 소품만 보인다.
		_known[name] = float(ARRIVALS.get(name, ARRIVE_SECONDS)) if _begun else 0.0
		if not _begun:
			if name == "top_heavy": _swollen = 9.0
			return goal
	if float(_known[name]) > 0.0:
		_known[name] = float(_known[name]) - delta
		if float(_known[name]) > 0.0:
			return 0.0
		if name == "top_heavy": _swollen = 0.0
		if ONCE.has(name):
			_line.append(name)
			_wait = ONCE_WAIT
	return goal


## 줄 선 몸짓을 하나씩 이어서 한다. 묶이거나 끌려가는 동안에는 기다렸다가 풀린 뒤에 한다.
func _play_once(delta: float) -> void:
	if _line.is_empty() and _acts.is_empty():
		return
	_wait -= delta
	var clear: bool = gesture == "" or (gesture == "flinch" and gesture_time > FLINCH_JOIN) or float(GESTURES[gesture]) - gesture_time < ONCE_JOIN
	var last: bool = _acts.is_empty() or float(_acts[-1].t) > float(ONCE[_acts[-1].name][0]) - ONCE_JOIN
	if clear and last and _wait <= 0.0 and not _line.is_empty() and not _held.has("bind") and not _held.has("pulled"):
		_acts.append({"name": _line.pop_front(), "t": 0.0})
	# 무효 등으로 풀린 카드의 몸짓은 거기서 끝난다.
	_acts = _acts.filter(func(act: Dictionary) -> bool: return float(act.t) < float(ONCE[act.name][0]) and _power.has(act.name))
	for act: Dictionary in _acts:
		act.t = float(act.t) + delta
		var name: String = act.name
		var total: float = ONCE[name][0]
		var amount: float = smoothstep(0.0, 0.25, act.t) * (1.0 - smoothstep(total - 0.45, total, act.t)) * float(_power[name])
		_clock[name] = float(act.t) * float(ONCE[name][1])
		var reach: float = _pose.reach.y + _pose.hang.y
		weight = maxf(weight, amount)
		call("_" + name, _pose, amount, float(_clock[name]))
		if holding and _pose.reach.y + _pose.hang.y > reach:
			left_take = maxf(left_take, amount)


# ─────────────────────────── 걸려 있는 효과 ───────────────────────────
# p = 자세 · w = 세기 · t = 시작한 뒤 지난 시간(초, ONCE 는 빠르기를 곱한 값)

## 졸림: 눈꺼풀(화면 효과)과 같은 박자로 고개와 허리가 천천히 떨어졌다가 퍼뜩 깬다. 팔은 축 늘어진다.
func _drowsy(p: Pose, w: float, t: float) -> void:
	var cycle: float = fmod(t, ScreenDebuff.DROWSY_CYCLE) / ScreenDebuff.DROWSY_CYCLE
	var down: float = _sleep_depth(t)
	var jolt: float = smoothstep(0.84, 0.90, cycle) * (1.0 - smoothstep(0.92, 1.0, cycle))
	var drift: float = sin(t * 0.9)
	p.shift += Vector3(drift * 0.012, -0.060 * down, 0.030 * down) * w
	p.spine += Vector3(0.24 * down - 0.10 * jolt, 0.0, 0.05 * drift) * w
	p.chest += Vector3(0.26 * down - 0.10 * jolt, 0.0, 0.07 * drift * down) * w
	p.neck += Vector3(0.14 * down, 0.0, 0.0) * w
	p.head += Vector3(0.34 * down - 0.22 * jolt, sin(t * 31.0) * 0.16 * jolt, 0.16 * drift * down) * w
	p.shrug += (0.26 * jolt - 0.10 * down) * w
	p.hang += Vector2.ONE * 0.9 * w
	if not calm: p.hop += 0.022 * jolt * w


## 잠든 깊이(0~1): 두 번 까딱하며 내려간다 — 조금 → 버티다 → 푹 → 퍼뜩.
static func _sleep_depth(t: float) -> float:
	var cycle: float = fmod(t, ScreenDebuff.DROWSY_CYCLE) / ScreenDebuff.DROWSY_CYCLE
	return (smoothstep(0.04, 0.30, cycle) * 0.38 + smoothstep(0.38, 0.74, cycle) * 0.62) * (1.0 - smoothstep(0.84, 0.90, cycle)) * ScreenDebuff.drowsy_depth(t)


## 어지러움: 골반과 고개가 서로 어긋나며 원을 그리고, 두 팔을 벌려 균형을 잡으며 발을 번갈아 짚는다.
func _dizzy(p: Pose, w: float, t: float) -> void:
	var a: float = t * 3.0
	spin = a
	p.shift += Vector3(cos(a) * 0.055, -0.035, sin(a) * 0.035) * w
	p.hips += Vector3(0.0, 0.0, -cos(a) * 0.06) * w
	p.spine += Vector3(cos(a + 0.8) * 0.10 + 0.04, 0.0, sin(a + 0.8) * 0.13) * w
	p.chest += Vector3(cos(a + 1.3) * 0.09, sin(a) * 0.10, sin(a + 1.3) * 0.11) * w
	p.head += Vector3(cos(a + 2.1) * 0.22, 0.0, sin(a + 2.1) * 0.22) * w
	p.lift += Vector2(maxf(0.0, sin(a)), maxf(0.0, -sin(a))) * 0.05 * w
	p.move_hand(0, HAND_WIDE + Vector3(0.0, sin(a) * 0.13, cos(a) * 0.06), 0.85 * w)
	p.move_hand(1, HAND_WIDE + Vector3(0.0, -sin(a) * 0.13, sin(a) * 0.06), 0.85 * w)


## 원샷: 취해서 앞뒤로 크게 천천히 휘청인다. 고개가 어깨에 걸리고 무릎이 풀린다.
func _drunk(p: Pose, w: float, t: float) -> void:
	var a: float = t * 1.9
	var lurch: float = pow(maxf(0.0, sin(a * 0.5 + 0.6)), 6.0)
	p.shift += Vector3(sin(a) * 0.07, -0.05 - 0.03 * lurch, cos(a * 0.7) * 0.03) * w
	p.hips += Vector3(0.0, 0.0, -sin(a) * 0.08) * w
	p.spine += Vector3(0.10 + 0.14 * cos(a * 0.7) + 0.10 * lurch, 0.0, sin(a + 0.5) * 0.14) * w
	p.chest += Vector3(0.06 * cos(a * 0.7), sin(a * 0.6) * 0.14, sin(a + 0.9) * 0.12) * w
	p.head += Vector3(0.14 - 0.26 * lurch, sin(a * 0.8) * 0.3, 0.20 * clampf(sin(a * 0.5) * 2.5, -1.0, 1.0)) * w
	p.lift += Vector2(maxf(0.0, sin(a + 0.4)), maxf(0.0, -sin(a + 0.4))) * 0.035 * w
	p.hang += Vector2.ONE * 0.6 * w
	p.move_hand(1, HAND_WIDE + Vector3(-0.06, sin(a) * 0.12 - 0.06, 0.0), 0.45 * w)


## 딸꾹질: 박자마다 어깨와 가슴이 튀고 몸이 들썩 뜬다. 사이에는 가슴을 부풀려 참는다.
func _hiccup(p: Pose, w: float, t: float) -> void:
	var beat: float = fmod(t, HICCUP_BEAT)
	hiccup_count = int(t / HICCUP_BEAT)
	var kick: float = smoothstep(0.0, 0.05, beat) * exp(-maxf(beat - 0.05, 0.0) * 7.0)
	var hold_in: float = smoothstep(0.75, HICCUP_BEAT, beat)
	hiccup = kick * w
	p.shrug += (0.30 * kick + 0.12 * hold_in) * w
	p.spine += Vector3(-0.08 * kick, 0.0, 0.0) * w
	p.chest += Vector3(-0.20 * kick - 0.05 * hold_in, 0.0, 0.0) * w
	p.head += Vector3(-0.30 * kick + 0.10 * hold_in, 0.0, 0.10 * kick) * w
	p.hop += (0.015 if calm else 0.055) * kick * w
	p.move_hand(0, Vector3(0.40, 1.00, -0.14), 0.7 * kick * w)
	p.move_hand(1, Vector3(0.40, 1.00, -0.14), 0.7 * kick * w)


## 조작 반전: 몸과 고개가 서로 반대로 돌고, 고개를 갸웃갸웃한다. 빈손이면 머리를 긁적인다.
func _confused(p: Pose, w: float, t: float) -> void:
	var a: float = sin(t * 2.3)
	var tilt: float = clampf(sin(t * 1.15) * 2.2, -1.0, 1.0)
	p.shift += Vector3(a * 0.02, -0.01, 0.0) * w
	p.spine += Vector3(0.0, a * 0.16, 0.0) * w
	p.chest += Vector3(0.0, a * 0.18, 0.0) * w
	# 고개만 크게 돌리면 목 가운데가 비틀려 접힌다 → 목과 나눠 돌리고, 기울일 때는 덜 돌린다.
	p.neck += Vector3(0.0, -a * 0.12, 0.0) * w
	p.head += Vector3(0.06, -a * (0.46 - 0.14 * absf(tilt)), tilt * 0.15) * w
	p.shrug += 0.08 * w
	p.move_hand(1, Vector3(0.235, 1.60 + sin(t * 14.0) * 0.018, -0.12), 0.9 * w, Vector3(1.0, -0.2, -0.2))


## 바람이 부는 쪽(−1 · 1). 던질 차례를 기다리는 동안에는 켜질 값(push_waiting, match_cards.gd modifiers)을 본다.
func blowing() -> float:
	return -1.0 if float(effects.get("push_waiting", effects.get("push", 1.0))) < 0.0 else 1.0


## 바람: 맞바람에 몸을 비스듬히 버티고 돌풍마다 밀린다. 고개를 돌려 피하고 한 손으로 얼굴을 가린다.
func _wind(p: Pose, w: float, t: float) -> void:
	var blow: float = blowing()
	var gust: float = 0.55 + 0.45 * sin(t * 2.7) * sin(t * 1.1 + 0.7)
	var shake: float = sin(t * 23.0) * (0.0 if calm else 0.010)
	p.shift += Vector3(blow * 0.05 * gust, -0.05, 0.0) * w
	p.hips += Vector3(0.0, 0.0, -blow * 0.05) * w
	p.spine += Vector3(0.10, blow * 0.10, -blow * (0.16 - 0.10 * gust) + shake) * w
	p.chest += Vector3(0.08, blow * 0.10, -blow * (0.14 - 0.16 * gust)) * w
	p.head += Vector3(0.12, -blow * 0.35, blow * 0.16 * gust) * w
	p.shrug += 0.14 * w
	p.move_hand(1, Vector3(0.08, 1.60, -0.34), 0.9 * w, Vector3(1.0, -0.5, 0.0))
	p.move_hand(0, HAND_WIDE + Vector3(blow * 0.05 * gust, 0.02, 0.10), 0.5 * w)


## 무게 증가: 오른쪽 어깨가 추에 끌려 내려가고 몸이 그쪽으로 기운다. 팔이 후들거린다.
func _heavy(p: Pose, w: float, t: float) -> void:
	var strain: float = sin(t * 1.7) * 0.5 + 0.5
	var shake: float = sin(t * 27.0) * (0.004 if calm else 0.012)
	p.shift += Vector3(-0.045, -0.055 - 0.02 * strain, 0.0) * w
	p.hips += Vector3(0.0, 0.0, 0.06) * w
	p.spine += Vector3(0.06, 0.0, 0.16 + 0.05 * strain + shake) * w
	p.chest += Vector3(0.08, 0.06, 0.16 + shake) * w
	p.head += Vector3(0.05, 0.0, -0.18) * w
	p.move_hand(0, Vector3(0.36, 0.66, -0.10 + shake), w, ELBOW_DOWN)
	p.move_hand(1, HAND_WIDE + Vector3(0.0, 0.08, 0.0), 0.7 * w)


## 투척 힘 증가: 가슴을 펴고 힘을 모은다. 빈손이면 던지는 팔을 옆으로 굽혀 알통(muscle_arm.gd)을 자랑한다.
func _strong(p: Pose, w: float, t: float) -> void:
	var pump: float = sin(t * 5.2)
	var shake: float = sin(t * 33.0) * (0.0 if calm else 0.006)
	p.shift += Vector3(shake, -0.045 + 0.012 * pump, 0.0) * w
	p.spine += Vector3(-0.05, 0.0, shake) * w
	p.chest += Vector3(-0.12 - 0.04 * pump, 0.0, 0.0) * w
	p.head += Vector3(0.10, 0.0, 0.0) * w
	p.shrug += (0.14 + 0.06 * pump) * w
	p.move_hand(1, Vector3(0.34, 0.98, -0.10), 0.8 * w, Vector3(1.0, -0.2, 0.5))
	var show: float = 0.95 * w if not carrying else 0.0
	p.move_hand(0, Vector3(0.40, 1.58 + 0.03 * pump + shake * 2.0, -0.10), show, Vector3(1.0, -0.15, 0.0))
	# 알통은 손바닥이 제 머리를 본다(2026-12-21 피드백 "손바닥이 몸 쪽을 봐야 해").
	p.turn_palm(0, Vector3.BACK, show)


## 이속 감소: 허리가 굽고 팔이 늘어진 채 터벅터벅.
func _slow(p: Pose, w: float, t: float) -> void:
	var step: float = sin(t * 3.2) * clampf(moving * 3.0, 0.15, 1.0)
	p.shift += Vector3(step * 0.03, -0.055, 0.02) * w
	p.hips += Vector3(0.0, 0.0, step * 0.04) * w
	p.spine += Vector3(0.18, 0.0, step * 0.08) * w
	p.chest += Vector3(0.16, 0.0, step * 0.06) * w
	p.head += Vector3(0.10 + 0.06 * absf(step), 0.0, -step * 0.08) * w
	p.shrug -= 0.12 * w
	p.hang += Vector2.ONE * 0.85 * w


## 이속 증가: 서 있으면 제자리 뛰기로 들썩이고, 달리면 몸을 앞으로 숙인다.
func _fast(p: Pose, w: float, t: float) -> void:
	var still: float = 1.0 - clampf(moving * 4.0, 0.0, 1.0)
	var jog: float = sin(t * 13.0)
	p.spine += Vector3(0.14 - 0.08 * still, 0.0, 0.0) * w
	p.chest += Vector3(0.08, jog * 0.08 * still, 0.0) * w
	p.shift += Vector3(0.0, -0.035 + absf(jog) * 0.03, 0.0) * still * w
	p.lift += Vector2(maxf(0.0, jog), maxf(0.0, -jog)) * 0.10 * still * w
	p.move_hand(0, Vector3(0.30, 1.06 + jog * 0.08, -0.24 - jog * 0.10), 0.8 * still * w * (0.0 if carrying else 1.0), ELBOW_DOWN)
	p.move_hand(1, Vector3(0.30, 1.06 - jog * 0.08, -0.24 + jog * 0.10), 0.8 * still * w, ELBOW_DOWN)


## 망원경: 목을 빼고 렌즈로 좌우를 천천히 훑는다.
func _scope(p: Pose, w: float, t: float) -> void:
	var sweep: float = sin(t * 0.9)
	p.shift += Vector3(0.0, -0.03, 0.03) * w
	p.spine += Vector3(0.10, sweep * 0.06, 0.0) * w
	p.chest += Vector3(0.12, sweep * 0.08, 0.0) * w
	p.head += Vector3(-0.10 + sin(t * 1.7) * 0.06, sweep * 0.22, 0.0) * w
	p.move_hand(1, Vector3(0.13, 1.54, -0.42), 0.95 * w, Vector3(1.0, -0.6, 0.0))


## 유체이탈: 혼이 빠진 빈 몸. 고개가 옆으로 떨어지고 팔이 늘어져 조금씩 흔들린다.
func _empty(p: Pose, w: float, t: float) -> void:
	var a: float = sin(t * 1.2)
	p.shift += Vector3(a * 0.015, -0.045, 0.02) * w
	p.spine += Vector3(0.14, 0.0, a * 0.05) * w
	p.chest += Vector3(0.16, 0.0, 0.05 + a * 0.05) * w
	p.neck += Vector3(0.10, 0.0, 0.06) * w
	p.head += Vector3(0.28, 0.12, 0.20) * w
	p.shrug -= 0.16 * w
	p.hang += Vector2.ONE * w


## 정전(던지는 사람): 앞이 안 보여 손을 뻗어 더듬고 고개를 두리번거린다.
func _dark(p: Pose, w: float, t: float) -> void:
	var look: float = sin(t * 1.6)
	p.shift += Vector3(look * 0.02, -0.035, 0.0) * w
	p.spine += Vector3(0.10, look * 0.08, 0.0) * w
	p.head += Vector3(0.0, look * 0.5, 0.0) * w
	p.move_hand(1, Vector3(0.22 - look * 0.16, 1.26 + sin(t * 3.1) * 0.06, -0.50), 0.95 * w)
	p.move_hand(0, Vector3(0.24 + look * 0.14, 1.22 + sin(t * 2.7 + 1.0) * 0.06, -0.48), 0.9 * w * (0.0 if carrying else 1.0))


## 몸으로 받기 보상: 온몸을 가리는 과녁판을 두 손으로 들고 무릎을 굽혀 좌우로 버틴다(판 = card_gear.gd plate).
## 앉아 있거나 내가 던질 차례면 판이 가슴에 다는 작은 것으로 바뀌므로 손은 쓰지 않는다.
func _guard(p: Pose, w: float, t: float) -> void:
	if not plate_up():
		return
	var a: float = sin(t * 3.4)
	p.shift += Vector3(a * 0.04, -0.07, 0.03) * w
	p.hips += Vector3(0.08, 0.0, -a * 0.03) * w
	p.spine += Vector3(0.06, 0.0, a * 0.04) * w
	p.head += Vector3(-0.08, 0.0, -a * 0.05) * w
	p.lift += Vector2(maxf(0.0, a), maxf(0.0, -a)) * 0.025 * w
	p.move_hand(0, Vector3(0.22, 1.16, -0.25), 2.0 * w)
	p.move_hand(1, Vector3(0.22, 1.16, -0.25), 2.0 * w)
	left_take = maxf(left_take, w)


## 왕머리: 무거운 머리가 먼저 기울고 몸이 따라가며 받친다.
func _top_heavy(p: Pose, w: float, t: float) -> void:
	var a: float = sin(t * 1.7)
	var b: float = cos(t * 1.7)
	p.shift += Vector3(-a * 0.035, -0.02, 0.0) * w
	p.spine += Vector3(0.03 * b, 0.0, -a * 0.07) * w
	p.chest += Vector3(0.03 * b, 0.0, a * 0.05) * w
	p.head += Vector3(0.12 * b, 0.0, a * 0.20) * w


## 묶인 손목 자리(쉬는 자세 좌표, 오른손)와 팔꿈치가 향하는 쪽. 팔 길이(약 0.54m)만큼 거의 다 내려야 팔이 곧게 몸에 붙는다.
## 더 높이 두면 남는 길이만큼 팔꿈치가 바깥으로 꺾이고 밧줄이 팔 안쪽을 지나간다(2026-12-20 사용자 지적).
## TUBE = 허리에 튜브를 낀 사람(settle_tied).
const TIED_HAND := Vector3(0.265, 0.690, -0.01)
const TIED_HAND_TUBE := Vector3(0.46, 0.74, 0.0)
const TIED_ELBOW := Vector3(0.3, 0.0, 1.0)

## 속박: 두 팔은 몸통에, 두 다리는 서로 묶였다. 조여 드는 순간에만 비틀고 그 뒤로는 꼼짝 못 한 채 가끔 움찔한다.
func _bind(p: Pose, w: float, t: float) -> void:
	var caught: float = 1.0 - smoothstep(0.15, 0.55, t)
	var twitch: float = pow(maxf(0.0, sin(t * 3.6)), 10.0) * sin(t * 30.0) * (0.0 if calm else 0.35) + caught * sin(t * 24.0) * 0.8
	p.narrow += w
	p.shift += Vector3(twitch * 0.012, -0.012, 0.0) * w
	p.spine += Vector3(0.05, twitch * 0.10, 0.0) * w
	p.chest += Vector3(0.02, twitch * 0.10, twitch * 0.05) * w
	p.head += Vector3(0.12 - 0.20 * caught, -twitch * 0.22, 0.0) * w
	p.shrug += 0.04 * w
	for side in range(2):
		p.move_hand(side, TIED_HAND, 4.0 * w, TIED_ELBOW)
	left_take = maxf(left_take, w)


## dir 쪽으로 기우는 각도(앞뒤와 옆을 한 번에).
static func _lean(dir: Vector3, amount: float) -> Vector3:
	return Vector3(-dir.z * amount, 0.0, dir.x * amount)


## 끌어당기기: 허리에 걸린 낚싯줄이 골반부터 끌고 간다. 두 팔은 만세, 윗몸과 발은 뒤에 남아 몸이 활처럼 휜다.
func _pulled(p: Pose, w: float, t: float) -> void:
	var flap: float = sin(t * 13.0)
	p.shift += way * 0.15 * w
	p.drag -= way * 0.24 * w
	p.lift += Vector2(0.05 + 0.03 * flap, 0.05 - 0.03 * flap) * w
	p.hips += _lean(way, -0.18) * w
	p.spine += _lean(way, -0.28) * w
	p.chest += _lean(way, -0.28) * w
	p.head += (_lean(way, -0.26) + Vector3(0.0, 0.0, flap * 0.06)) * w
	p.shrug += 0.20 * w
	p.hop += 0.07 * w
	for side in range(2):
		var out: float = 1.0 if side == 0 else -1.0
		var trail := Vector3(-way.x * out, 0.0, -way.z) * 0.16
		p.move_hand(side, Vector3(0.28, 1.88 + flap * 0.03 * out, 0.02) + trail, 4.0 * w, Vector3(1.0, 0.1, 0.1))
		p.turn_palm(side, Vector3.LEFT, 4.0 * w)
	left_take = maxf(left_take, w)


## 수전증: 머리부터 무릎까지 온몸이 덜덜 떨린다(둘레의 지그재그 = card_gear.gd shakes). 두 손은 더 크게 떨리고 가끔 움찔한다.
## [2026-12-20 피드백] 커피잔 대신 몸 전체가 떨리는 모습으로 → 폭을 두 배로 키우고 무릎을 맞부딪는다.
func _jitter(p: Pose, w: float, t: float) -> void:
	var size: float = 0.25 if calm else 1.0
	var a: float = sin(t * 47.0) * size
	var b: float = sin(t * 39.0 + 1.3) * size
	var jerk: float = pow(maxf(0.0, sin(t * 2.6)), 12.0) * size
	p.shift += Vector3(a * 0.020, -0.035 + absf(b) * 0.008, b * 0.010) * w
	p.hips += Vector3(0.0, b * 0.05, -a * 0.05) * w
	p.spine += Vector3(0.10, b * 0.07, a * 0.06) * w
	p.chest += Vector3(0.08, a * 0.08, b * 0.06) * w
	p.head += Vector3(0.04 + b * 0.09, a * 0.15, b * 0.11) * w
	p.shrug += (0.22 + 0.16 * jerk + 0.04 * a) * w
	p.narrow += 0.35 * w
	p.lift += Vector2(maxf(0.0, a), maxf(0.0, -a)) * 0.030 * w
	p.tight = maxf(p.tight, 0.8 * w)
	p.move_hand(1, Vector3(0.22 + b * 0.034, 1.16 + a * 0.040, -0.36), 0.9 * w)
	p.move_hand(0, Vector3(0.24 + a * 0.034, 1.14 + b * 0.040, -0.36), 0.9 * w * (0.0 if carrying else 1.0))


## 민감도 500%: 몸이 휙 돌아가 지나치고, 놀라서 다시 반대로 휙 돌아간다.
func _twitchy(p: Pose, w: float, t: float) -> void:
	var beat: float = t * 1.5
	var from: float = _throw_angle(int(beat) - 1)
	var to: float = _throw_angle(int(beat))
	var u: float = fmod(beat, 1.0)
	var go: float = smoothstep(0.0, 0.16, u)
	var over: float = sin(minf(u / 0.5, 1.0) * PI * 3.0) * exp(-u * 6.0) * 0.35
	var turn: float = (lerpf(from, to, go) + over * signf(to - from)) * (0.35 if calm else 1.0)
	p.hips += Vector3(0.0, turn * 0.20, 0.0) * w
	p.spine += Vector3(0.04, turn * 0.30, 0.0) * w
	p.chest += Vector3(0.0, turn * 0.34, -turn * 0.12) * w
	p.neck += Vector3(0.0, turn * 0.14, 0.0) * w
	p.head += Vector3(0.0, turn * 0.34, turn * 0.10) * w
	p.shrug += 0.12 * w
	p.move_hand(1, Vector3(0.44 - turn * 0.12, 1.20 + absf(turn) * 0.12, -0.30), 0.8 * w)


static func _throw_angle(index: int) -> float:
	return (1.0 if index % 2 == 0 else -1.0) * (0.55 + 0.45 * fmod(absf(float(index)) * 0.618, 1.0))


## 다이너마이트: 불붙은 다트를 몸에서 멀리 뻗고 윗몸을 뒤로 뺀 채 고개를 돌린다. 남은 시간이 줄수록 더 떤다.
func _fuse(p: Pose, w: float, t: float) -> void:
	var panic: float = clampf(t / 3.0, 0.2, 1.0)
	var shake: float = sin(t * 40.0) * (0.2 if calm else 1.0) * panic
	p.shift += Vector3(shake * 0.006, -0.045, 0.03) * w
	p.spine += Vector3(-0.10, 0.10, 0.0) * w
	p.chest += Vector3(-0.10, 0.12 + shake * 0.02, 0.0) * w
	p.head += Vector3(0.04, 0.30, -0.14 + shake * 0.04) * w
	p.shrug += 0.24 * w
	p.lift += Vector2(maxf(0.0, sin(t * 16.0)), maxf(0.0, -sin(t * 16.0))) * 0.035 * panic * w
	p.tight = maxf(p.tight, 0.45 * panic * w)
	p.move_hand(1, Vector3(0.205, 1.60, -0.10), 0.9 * w, Vector3(1.0, -0.1, -0.1))


## 강제 발사가 걸린 순간(아직 다이너마이트는 없다): 터질 것을 떠올리고 귀를 막으며 몸을 뺀다.
func _spark(p: Pose, w: float, t: float) -> void:
	_fuse(p, w, t + 1.5)


## 전단지 도배: 얼굴에 들러붙는 종이를 두 손으로 번갈아 쳐낸다.
func _swat(p: Pose, w: float, t: float) -> void:
	var a: float = sin(t * 7.5)
	p.shift += Vector3(a * 0.02, -0.03, 0.02) * w
	p.spine += Vector3(-0.04, a * 0.08, 0.0) * w
	p.chest += Vector3(-0.04, a * 0.10, 0.0) * w
	p.head += Vector3(0.08, -a * 0.26, a * 0.08) * w
	p.shrug += 0.10 * w
	p.move_hand(1, Vector3(0.16 + 0.22 * maxf(a, 0.0), 1.52 + 0.06 * a, -0.44), 0.9 * w)
	p.move_hand(0, Vector3(0.16 + 0.22 * maxf(-a, 0.0), 1.52 - 0.06 * a, -0.44), 0.9 * w * (0.0 if carrying else 1.0))


## 그을음(card_gear.gd soot): 겉모습만 있다.
func _soot(_p: Pose, _w: float, _t: float) -> void:
	pass


# ─────────────────────────── 한 번 하는 손짓 ───────────────────────────
# w = 시작과 끝을 부드럽게 한 세기 · t = 시작한 뒤(초). 주로 쓰는 손은 _mirror 가 정한다.

## 주 손을 움직인다. 왼손이면 카드 부채를 든 채로 움직인다(left_take).
func _lead(p: Pose, at: Vector3, w: float, pole: Vector3 = Pose.AUTO) -> void:
	p.move_hand(1 if _mirror else 0, at, w * 2.0, pole)
	if _mirror: left_take = maxf(left_take, w)


func _both(p: Pose, right: Vector3, left: Vector3, w: float, pole: Vector3 = Pose.AUTO) -> void:
	p.move_hand(0, right, w * 2.0, pole)
	p.move_hand(1, left, w * 2.0, pole)
	left_take = maxf(left_take, w)


## 남에게 쓰기: 카드를 머리 위로 번쩍 들어 보이고(0.25 에 물건이 튀어나온다), 뒤로 젖혔다가 0.57 에 내리꽂듯 던진다.
## 카드와 물건은 game/match/cast/ 가 그린다.
func _act_cast(p: Pose, w: float, t: float) -> void:
	var side: float = -1.0 if _mirror else 1.0
	if t > 0.25: t = maxf(0.25, t - LINGER)
	var dip: float = smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.06, 0.15, t))
	var up: float = smoothstep(0.03, 0.15, t) * (1.0 - smoothstep(0.37, 0.45, t))
	var back: float = smoothstep(0.25, 0.36, t) * (1.0 - smoothstep(0.37, 0.45, t))
	var go: float = smoothstep(0.37, 0.45, t)
	var rest: float = smoothstep(0.70, 1.08, t)
	var out: float = go * (1.0 - rest)
	var bounce: float = 0.0 if calm else sin(clampf((t - 0.14) / 0.12, 0.0, 1.0) * PI)
	p.shift += Vector3(side * 0.04 * out, -0.07 * dip + 0.03 * up + 0.02 * bounce - 0.09 * out, 0.05 * back - 0.13 * out) * w
	p.hips += Vector3(0.0, side * (0.14 * back - 0.18 * out), 0.0) * w
	p.spine += Vector3(0.10 * dip - 0.07 * up - 0.05 * back + 0.17 * out, side * (0.24 * back - 0.24 * out), 0.0) * w
	p.chest += Vector3(0.08 * dip - 0.10 * up - 0.08 * back + 0.15 * out, side * (0.28 * back - 0.34 * out), -side * 0.10 * out) * w
	p.head += Vector3(-0.16 * up + 0.10 * back + 0.02 * out, side * (0.12 * up - 0.30 * back + 0.30 * out), 0.0) * w
	p.feel("joy", 0.8 * up * w)
	p.angry += 0.45 * up * w
	p.mouth += 0.45 * up * w
	p.feel("effort", 0.9 * out * w)
	p.shrug += 0.10 * up * w
	var hand: Vector3 = Vector3(0.16, 1.10, -0.28).lerp(Vector3(0.34, 1.80, -0.20), up)
	hand = hand.lerp(Vector3(0.40, 1.74, 0.10), back).lerp(Vector3(0.34, 1.16, -0.58), go)
	_lead(p, hand.lerp(Vector3(0.24, 1.06, -0.34), rest), w, Vector3(1.0, -0.4, 0.1))


## 마법진을 그린 만큼(0~1).
static func hex_drawn(t: float) -> float:
	return smoothstep(HEX_DRAW.x, HEX_DRAW.y, t)


## 마법진 테두리의 한 점(쉬는 자세 좌표): 맨 위에서 시계 방향으로 u(0~1)만큼 간 자리.
static func hex_spot(gesture_name: String, u: float) -> Vector3:
	var a: float = u * TAU
	if gesture_name == "hex_self": return HEX_CROWN + Vector3(sin(a), 0.0, -cos(a)) * HEX_RADIUS
	return HEX_RING + Vector3(sin(a), cos(a), 0.0) * HEX_RADIUS


## 주문을 거는 네 마디의 무게(0~1): x = 그리기 · y = 뒤로 당기기 · z = 내뻗기. 몸짓과 지팡이가 같이 읽는다.
static func hex_beats(t: float) -> Vector3:
	return Vector3(smoothstep(HEX_DRAW.x - 0.07, HEX_DRAW.x + 0.03, t), smoothstep(HEX_DRAW.y, HEX_GO - 0.06, t), smoothstep(HEX_GO - 0.05, HEX_GO + 0.03, t))


## 주문 걸기: 카드를 치켜들고(지팡이로 바뀐다) 허공에 마법진을 한 바퀴 그린 뒤, 뒤로 당겼다가 상대에게 내뻗는다.
func _act_hex(p: Pose, w: float, t: float) -> void:
	var beat: Vector3 = hex_beats(t)
	var rest: float = smoothstep(1.50, 1.88, t)
	var up: float = smoothstep(0.02, 0.15, t) * (1.0 - beat.x)
	var draw: float = beat.x * (1.0 - beat.y)
	var back: float = beat.y * (1.0 - beat.z)
	var out: float = beat.z * (1.0 - rest)
	var round_at := Vector3(sin(hex_drawn(t) * TAU), cos(hex_drawn(t) * TAU), 0.0)
	p.shift += Vector3(0.03 * round_at.x * draw - 0.03 * back, 0.02 * up + 0.02 * round_at.y * draw - 0.02 * back - 0.09 * out, 0.06 * back - 0.14 * out) * w
	p.hips += Vector3(0.0, 0.18 * back - 0.20 * out, 0.0) * w
	p.spine += Vector3(-0.07 * up - 0.10 * back + 0.16 * out, 0.10 * round_at.x * draw + 0.24 * back - 0.24 * out, 0.0) * w
	p.chest += Vector3(-0.10 * up - 0.12 * back + 0.14 * out, 0.14 * round_at.x * draw + 0.28 * back - 0.32 * out, -0.05 * round_at.x * draw) * w
	p.head += Vector3(-0.16 * up - 0.08 * round_at.y * draw + 0.06 * back, 0.14 * up - 0.24 * round_at.x * draw - 0.46 * back + 0.44 * out, 0.0) * w
	p.feel("effort", 0.9 * out * w)
	p.angry += 0.5 * (back + out) * w
	p.mouth += 0.5 * out * w
	var hand: Vector3 = Vector3(0.16, 1.10, -0.28).lerp(Vector3(0.34, 1.80, -0.20), smoothstep(0.02, 0.15, t))
	hand = hand.lerp(Vector3(0.22, 1.42, -0.42) + round_at * 0.10, beat.x).lerp(Vector3(0.42, 1.70, 0.04), beat.y)
	hand = hand.lerp(Vector3(0.15, 1.46, -0.60), beat.z).lerp(Vector3(0.24, 1.06, -0.34), rest)
	p.move_hand(0, hand, w * 2.0, Vector3(1.0, -0.4, 0.1))
	# 내뻗을 때 왼팔은 뒤로 벌려 균형을 잡는다(카드 부채를 든 채로).
	p.move_hand(1, Vector3(0.44, 1.12, 0.06), out * w)
	left_take = maxf(left_take, out * w)


## 나에게 주문 걸기: 고개를 들고 머리 위에 마법진을 한 바퀴 그린 뒤, 지팡이로 제 머리를 톡 친다.
func _act_hex_self(p: Pose, w: float, t: float) -> void:
	var beat: Vector3 = hex_beats(t)
	var draw: float = beat.x * (1.0 - beat.z)
	var tap: float = beat.z * (1.0 - smoothstep(1.35, 1.75, t))
	var a: float = hex_drawn(t) * TAU
	var round_at := Vector3(sin(a), 0.0, -cos(a))
	p.shift += Vector3(-0.02 * round_at.x * draw, -0.03 * beat.y - 0.03 * tap, 0.0) * w
	p.spine += Vector3(-0.08 * draw, 0.0, 0.05 * round_at.x * draw) * w
	p.chest += Vector3(-0.12 * draw + 0.05 * tap, 0.0, 0.05 * round_at.x * draw) * w
	p.head += Vector3(-0.34 * draw + 0.12 * tap, 0.0, -0.06 * round_at.x * draw) * w
	p.shrug += 0.10 * draw * w
	var hand: Vector3 = Vector3(0.16, 1.10, -0.28).lerp(Vector3(0.30, 1.82, -0.18), smoothstep(0.02, 0.15, t))
	hand = hand.lerp(Vector3(0.26, 1.86, -0.12) + round_at * 0.07, beat.x).lerp(Vector3(0.36, 1.88, -0.20), beat.z)
	p.move_hand(0, hand, w * 2.0, Vector3(1.0, -0.3, 0.0))


## 왕머리 주문에 걸렸다: 머리가 커질 때마다 목이 쑥쑥 뽑히고 무릎이 휘청인다. 그 뒤 두 손으로 커진 머리를 더듬는다.
func _act_hexed(p: Pose, w: float, t: float) -> void:
	var kick: float = 0.0
	for step: Array in SWELLS:
		var x: float = t - float(step[0])
		if x > 0.0: kick += float(step[1]) * 2.6 * smoothstep(0.0, 0.05, x) * exp(-maxf(x - 0.05, 0.0) * 11.0)
	var feel: float = smoothstep(0.78, 1.00, t)
	var wave: float = sin(t * 15.0) * (1.0 - feel)
	p.shift += Vector3(0.02 * wave, -0.07 * kick, 0.02 * kick) * w
	p.spine += Vector3(-0.10 * kick, 0.0, 0.04 * wave) * w
	p.chest += Vector3(-0.12 * kick, 0.0, -0.05 * wave) * w
	p.head += Vector3(-0.14 * kick + 0.04 * feel, 0.0, 0.08 * wave) * w
	p.shrug += (0.16 * kick + 0.10 * feel) * w
	p.hop += (0.0 if calm else 0.035) * kick * w
	_both(p, Vector3(0.54, 1.30 + 0.10 * wave, -0.16).lerp(Vector3(0.46, 1.56, -0.20), feel), Vector3(0.54, 1.30 - 0.10 * wave, -0.16).lerp(Vector3(0.46, 1.56, -0.20), feel), w * 0.9)


## 나에게 쓰기: 카드를 머리 위로 치켜들었다가 가슴에 꽝 찍는다. 카드와 연기는 game/match/cast/card_cast.gd 가 그린다.
const ABSORB_HIT: float = 0.52
func _act_absorb(p: Pose, w: float, t: float) -> void:
	var up: float = smoothstep(0.04, 0.26, t)
	var slam: float = smoothstep(ABSORB_HIT - 0.12, ABSORB_HIT, t)
	var burst: float = smoothstep(ABSORB_HIT, ABSORB_HIT + 0.10, t) * (1.0 - smoothstep(0.95, 1.25, t))
	var shake: float = sin(t * 42.0) * (0.0 if calm else 0.02) * burst
	p.shift += Vector3(shake * 0.2, 0.02 * up * (1.0 - slam) - 0.06 * slam * (1.0 - burst), 0.0) * w
	p.spine += Vector3(-0.08 * up * (1.0 - slam) + 0.12 * slam * (1.0 - burst) - 0.10 * burst, 0.0, shake) * w
	p.chest += Vector3(-0.10 * up * (1.0 - slam) + 0.14 * slam * (1.0 - burst) - 0.20 * burst, 0.0, 0.0) * w
	p.head += Vector3(-0.26 * up * (1.0 - slam) + 0.20 * slam * (1.0 - burst) - 0.22 * burst, 0.0, 0.0) * w
	p.shrug += 0.12 * burst * w
	_lead(p, Vector3(0.22, 1.20, -0.30).lerp(Vector3(0.26, 1.86, -0.16), up).lerp(Vector3(0.05, 1.20, -0.25), slam), w, Vector3(1.0, -0.4, 0.1))


## 무효: 태양을 받들듯 낮게 움츠렸다가 두 팔을 하늘로 활짝 펼치고 가슴을 젖힌다. 몸에서 빛이 난다(card_gear.gd sun).
const PRAISE_RISE: float = 0.42
func _act_praise(p: Pose, w: float, t: float) -> void:
	var rise: float = smoothstep(PRAISE_RISE - 0.10, PRAISE_RISE + 0.16, t)
	var low: float = smoothstep(0.0, 0.26, t) * (1.0 - rise)
	var sway: float = sin(t * 3.0) * rise
	p.shift += Vector3(0.0, -0.16 * low + 0.01 * rise, -0.02 * rise) * w
	p.hips += Vector3(0.10 * low - 0.06 * rise, 0.0, 0.0) * w
	p.spine += Vector3(0.26 * low - 0.16 * rise, 0.0, sway * 0.03) * w
	p.chest += Vector3(0.24 * low - 0.22 * rise, 0.0, 0.0) * w
	p.neck += Vector3(-0.08 * rise, 0.0, 0.0) * w
	p.head += Vector3(0.26 * low - 0.26 * rise, 0.0, 0.0) * w
	p.hop += 0.03 * rise * (1.0 + 0.4 * sin(t * 3.0)) * w * (0.0 if seated else 1.0)
	var open := Vector3(0.48, 1.80 + 0.02 * sway, 0.02)
	_both(p, Vector3(0.18, 1.02, -0.36).lerp(open, rise), Vector3(0.18, 1.02, -0.34).lerp(open, rise), w, Vector3(1.0, -0.5, 0.2))
	# 해를 받드는 손바닥은 안쪽 위를 본다(2026-12-21 피드백 "손바닥 방향을 반대로").
	for side in range(2):
		p.turn_palm(side, Vector3(-0.35, 0.0, 1.0), 2.0 * w * rise)


## 가로채기: 오른팔이 고무처럼 쭉 늘어나 상대 주머니를 뒤지다가, 카드를 쥔 채 탁 튕겨 돌아온다(2026-12-20 피드백).
## 늘어나는 것은 자세를 다 정한 뒤 stretch_arm 이 한다. 여기서는 몸과, 늘어나지 않았을 때의 손 자리만 정한다.
const SNATCH_OUT: float = 0.54
const SNATCH_BACK: float = 1.28
func _act_snatch(p: Pose, w: float, t: float) -> void:
	var wind: float = smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.24, 0.36, t))
	var far: float = smoothstep(0.24, SNATCH_OUT, t) * (1.0 - smoothstep(SNATCH_BACK, SNATCH_BACK + 0.20, t))
	var snap: float = smoothstep(SNATCH_BACK + 0.10, SNATCH_BACK + 0.20, t) * exp(-maxf(t - SNATCH_BACK - 0.20, 0.0) * 7.0)
	var glad: float = smoothstep(SNATCH_BACK + 0.24, SNATCH_BACK + 0.50, t)
	var rub: float = sin(t * 21.0) * far * smoothstep(SNATCH_OUT, SNATCH_OUT + 0.1, t)
	stretch = far * w
	p.shift += Vector3(0.012 * rub, -0.06 * wind - 0.07 * far - 0.03 * snap, 0.06 * wind - 0.09 * far + 0.09 * snap) * w
	p.hips += Vector3(0.0, -0.16 * wind + 0.14 * far, 0.0) * w
	p.spine += Vector3(0.05 * wind + 0.10 * far - 0.16 * snap, -0.20 * wind + 0.16 * far, 0.03 * rub) * w
	p.chest += Vector3(0.04 * wind + 0.10 * far - 0.14 * snap - 0.06 * glad, -0.24 * wind + 0.24 * far, 0.04 * rub) * w
	p.head += Vector3(-0.06 * far + 0.18 * glad, 0.10 * wind - 0.14 * far, 0.10 * glad * sin(t * 6.0)) * w
	p.shrug += (0.08 * far + 0.20 * glad * absf(sin(t * 10.0))) * w
	p.lift += Vector2(0.0, 0.06 * snap) * w
	var near: Vector3 = Vector3(0.28, 1.06, -0.28).lerp(Vector3(0.40, 1.02, 0.10), wind).lerp(Vector3(0.22, 1.26, -0.46), smoothstep(0.24, 0.40, t))
	p.move_hand(0, near.lerp(Vector3(0.13, 1.33 + 0.02 * sin(t * 12.0), -0.34), smoothstep(SNATCH_BACK + 0.16, SNATCH_BACK + 0.36, t)), w * 2.0)
	p.move_hand(1, Vector3(0.46, 1.02, 0.06).lerp(Vector3(0.24, 0.98, -0.16), glad), w)


## 늘어난 팔: 어깨와 손 사이를 팔꿈치 하나로 이어 활처럼 처지게 뻗는다. 뼈 길이만 늘려 팔 굵기와 손 크기는 그대로다.
## CharacterPoseLayer 가 팔 자세를 다 정한 뒤(자세 잇기 뒤)에 부른다.
func stretch_arm(layer: SkeletonModifier3D) -> void:
	if finisher.is_valid():
		finisher.call(_rig)
	var reach: float = stretch * _free.x
	if reach < 0.001 or layer.prop_grip == null:
		return
	var upper: int = _bones["upper_arm.R"]
	var fore: int = _bones["forearm.R"]
	var hand: int = _bones["hand.R"]
	var t: float = gesture_time
	var root: Vector3 = _rig.get_bone_global_pose(upper).origin
	var deep: float = smoothstep(SNATCH_OUT, SNATCH_OUT + 0.08, t)
	# 주머니 속을 이리저리 뒤적인다. 손목은 주머니보다 손바닥 하나만큼 앞에 멈춘다(손가락이 주머니에 들어간다).
	var pocket: Vector3 = _rig.global_transform.affine_inverse() * goal if goal.is_finite() else root + Vector3(0.0, -0.4, -1.4)
	pocket += -root.direction_to(pocket) * 0.12 + Vector3(sin(t * 17.0) * 0.045, sin(t * 25.0) * 0.050, 0.0) * deep * (0.4 if calm else 1.0)
	var wrist: Vector3 = _rig.get_bone_global_pose(hand).origin.lerp(pocket, reach)
	var span: Vector3 = wrist - root
	var side: Vector3 = span.cross(Vector3.UP).normalized()
	var length: float = span.length()
	var wave: Vector3 = Vector3.DOWN * minf(length * 0.11, 0.30) + side * sin(t * 15.0) * length * (0.012 if calm else 0.035)
	var elbow: Vector3 = _rig.get_bone_global_pose(fore).origin.lerp(root + span * 0.5 + wave, reach)
	_pull_bone(layer, upper, fore, elbow)
	_pull_bone(layer, fore, hand, wrist)
	layer.prop_grip._roll_palm(fore, hand, layer.prop_grip.Grip.PALM, Vector3.UP.rotated(span.normalized(), 0.5 * sin(t * 19.0) * deep), reach)


## bone 이 at 쪽을 보게 돌리고, 다음 마디(next)를 그 자리까지 밀어 놓는다.
func _pull_bone(layer: SkeletonModifier3D, bone: int, next: int, at: Vector3) -> void:
	var way: Vector3 = at - _rig.get_bone_global_pose(bone).origin
	layer._aim(_rig, bone, next, way, 1.0)
	_rig.set_bone_pose_position(next, _rig.get_bone_pose_position(next).normalized() * way.length())


## 주머니를 털리는 사람: 간지러워 몸을 배배 꼬다가, 손이 빠져나가면 화들짝 놀라 주머니를 더듬는다.
const FRISK_END: float = SNATCH_BACK - 0.56
func _act_frisked(p: Pose, w: float, t: float) -> void:
	var tickle: float = 1.0 - smoothstep(FRISK_END, FRISK_END + 0.12, t)
	var gone: float = smoothstep(FRISK_END + 0.02, FRISK_END + 0.16, t)
	var jump: float = gone * exp(-maxf(t - FRISK_END - 0.16, 0.0) * 5.0)
	var a: float = sin(t * 23.0)
	var b: float = sin(t * 17.0 + 0.8)
	p.shift += Vector3(a * 0.045, -0.06 - 0.02 * absf(b), 0.0) * tickle * w
	p.hips += Vector3(0.0, b * 0.16, -a * 0.12) * tickle * w
	p.spine += Vector3(0.10 * b - 0.10 * jump + 0.12 * gone, -b * 0.16, a * 0.18) * Vector3(1.0, tickle, tickle) * w
	p.chest += Vector3(-0.08 * tickle - 0.10 * jump + 0.12 * gone, -b * 0.12 * tickle, a * 0.16 * tickle) * w
	p.head += Vector3(-0.22 * tickle + 0.34 * gone, 0.16 * b * tickle + 0.20 * sin(t * 13.0) * gone, -a * 0.16 * tickle) * w
	p.shrug += (0.26 * tickle + 0.24 * jump) * w
	p.lift += Vector2(maxf(0.0, a), maxf(0.0, -a)) * 0.05 * tickle * w
	p.hop += (0.0 if calm else 0.05) * jump * w
	var pat: float = sin(t * 15.0)
	_both(p, Vector3(0.36, 1.36 + 0.08 * a, -0.22).lerp(Vector3(0.25 - 0.03 * maxf(pat, 0.0), 0.82, -0.17), gone),
		Vector3(0.36, 1.36 - 0.08 * a, -0.22).lerp(Vector3(0.25 - 0.03 * maxf(-pat, 0.0), 0.82, -0.17), gone), w)


## 소매치기: 몸을 낮추고 발끝으로 살금살금 → 손을 휙 → 날아온 카드(card_world.gd)를 받아 등 뒤에 감추고 딴청을 피운다.
## SNEAK_SWIPE = 손을 휘두르는 때 · SNEAK_CATCH = 카드가 손에 들어오는 때.
const SNEAK_SWIPE: float = 1.12
const SNEAK_CATCH: float = 1.62
func _act_sneak(p: Pose, w: float, t: float) -> void:
	var low: float = smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(SNEAK_CATCH, SNEAK_CATCH + 0.28, t))
	var creep: float = smoothstep(0.10, 0.28, t) * (1.0 - smoothstep(SNEAK_SWIPE - 0.16, SNEAK_SWIPE - 0.06, t))
	var swipe: float = smoothstep(SNEAK_SWIPE - 0.05, SNEAK_SWIPE + 0.09, t) * (1.0 - smoothstep(SNEAK_CATCH, SNEAK_CATCH + 0.14, t))
	var hide: float = smoothstep(SNEAK_CATCH + 0.06, SNEAK_CATCH + 0.34, t)
	var step: float = sin(t * 8.4)
	var look: float = sin(t * 5.2)
	p.shift += Vector3(step * 0.030 * creep, -0.15 * low + 0.03 * absf(step) * creep, -0.05 * low - 0.06 * swipe) * w
	p.hips += Vector3(0.10 * low, 0.10 * step * creep, 0.0) * w
	p.spine += Vector3(0.26 * low - 0.05 * hide, 0.06 * step * creep + 0.14 * swipe, 0.0) * w
	p.chest += Vector3(0.22 * low - 0.06 * hide, 0.08 * step * creep + 0.20 * swipe, 0.03 * sin(t * 4.0) * hide) * w
	p.neck += Vector3(-0.12 * low, 0.0, 0.0) * w
	p.head += Vector3(-0.22 * low - 0.16 * hide, 0.40 * look * creep + 0.34 * sin(t * 2.6) * hide, 0.16 * sin(t * 5.0) * hide) * w
	p.shrug += (0.22 * low + 0.05 * hide) * w
	p.lift += Vector2(maxf(0.0, step), maxf(0.0, -step)) * 0.13 * creep * w
	p.lift += Vector2(0.0, maxf(0.0, sin(t * 11.0)) * 0.035 * hide) * w
	# 두 손을 가슴 앞에 고양이처럼 모았다가, 오른손만 휙 뻗어 받아서 등 뒤로 감춘다.
	var paw := Vector3(0.17, 1.22 + 0.03 * step * creep, -0.36)
	p.move_hand(0, paw.lerp(Vector3(0.20, 1.12, -0.54), swipe).lerp(Vector3(0.17, 0.93, 0.21), hide), w * 2.0, Vector3(0.6, -1.0, 0.3).lerp(Vector3(1.0, 0.1, 0.6), hide))
	p.move_hand(1, Vector3(0.17, 1.22 - 0.03 * step * creep, -0.36).lerp(Vector3(0.30, 0.92, 0.02), hide), w)


## 점프를 쓴 사람: 두 발로 폴짝 뛰며 손가락을 위로 튕긴다.
func _act_skip(p: Pose, w: float, t: float) -> void:
	var crouch: float = smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.18, 0.28, t)) + 0.7 * smoothstep(0.58, 0.64, t) * (1.0 - smoothstep(0.66, 0.84, t))
	var up: float = sin(clampf((t - 0.22) / 0.38, 0.0, 1.0) * PI)
	p.shift += Vector3(0.0, -0.13 * crouch, 0.03 * crouch) * w
	p.spine += Vector3(0.16 * crouch - 0.06 * up, 0.0, 0.0) * w
	p.chest += Vector3(0.12 * crouch - 0.10 * up, 0.0, 0.0) * w
	p.head += Vector3(-0.14 * up, 0.0, 0.0) * w
	p.hop += (0.04 if calm or seated else 0.20) * up * w
	p.lift += Vector2.ONE * 0.07 * up * w
	_lead(p, Vector3(0.28, 1.02, -0.24).lerp(Vector3(0.30, 1.80, -0.12), smoothstep(0.16, 0.34, t)), w, Vector3(1.0, -0.4, 0.2))


## 점프에 당한 사람: 발밑에서 용수철(card_gear.gd spring)이 튀어나와 높이 튕겼다가, 쿵 떨어지고 시무룩해진다.
const BOING_UP: float = 0.24
const BOING_DOWN: float = 1.02
func _act_boing(p: Pose, w: float, t: float) -> void:
	var air: float = clampf((t - BOING_UP) / (BOING_DOWN - BOING_UP), 0.0, 1.0)
	var again: float = clampf((t - BOING_DOWN - 0.10) / 0.32, 0.0, 1.0)
	var high: float = 4.0 * air * (1.0 - air)
	var flying: float = smoothstep(0.0, 0.12, air) * (1.0 - smoothstep(0.86, 1.0, air))
	var squat: float = smoothstep(0.06, 0.20, t) * (1.0 - smoothstep(BOING_UP, BOING_UP + 0.10, t)) \
		+ smoothstep(BOING_DOWN - 0.03, BOING_DOWN + 0.05, t) * (1.0 - smoothstep(BOING_DOWN + 0.08, BOING_DOWN + 0.20, t)) \
		+ 0.6 * smoothstep(BOING_DOWN + 0.40, BOING_DOWN + 0.46, t) * (1.0 - smoothstep(BOING_DOWN + 0.48, BOING_DOWN + 0.62, t))
	var sad: float = smoothstep(BOING_DOWN + 0.46, BOING_DOWN + 0.78, t)
	var flap: float = sin(t * 24.0)
	p.hop += ((0.16 if calm or seated else 0.66) * high + (0.03 if calm or seated else 0.12) * 4.0 * again * (1.0 - again)) * w
	p.shift += Vector3(0.0, -0.17 * squat - 0.05 * sad, 0.03 * squat + 0.02 * sad) * w
	p.spine += Vector3(0.18 * squat - 0.12 * flying + 0.20 * sad, 0.0, 0.05 * flap * flying) * w
	p.chest += Vector3(0.14 * squat - 0.14 * flying + 0.22 * sad, 0.0, 0.0) * w
	p.head += Vector3(0.30 * smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.16, 0.26, t)) - 0.10 * flying + 0.34 * sad, 0.12 * flap * flying, 0.0) * w
	p.shrug += (0.26 * flying - 0.22 * sad) * w
	p.lift += (Vector2.ONE * 0.16 + Vector2(flap, -flap) * 0.06) * flying * w
	p.hang += Vector2.ONE * sad * w
	var arms: float = (1.0 - sad) * w
	var up := Vector3(0.50, 1.60 + 0.10 * flap, -0.10)
	_both(p, Vector3(0.42, 1.06, -0.18).lerp(up, flying), Vector3(0.42, 1.06, -0.18).lerp(Vector3(up.x, 1.60 - 0.10 * flap, up.z), flying), arms)


## 반띵: 몸을 낮춰 손을 뻗었다가 가슴으로 낚아챈다.
func _act_grab(p: Pose, w: float, t: float) -> void:
	var side: float = -1.0 if _mirror else 1.0
	var out: float = smoothstep(0.10, 0.34, t)
	var pull: float = smoothstep(0.46, 0.60, t)
	var far: float = out * (1.0 - pull)
	p.shift += Vector3(0.0, -0.06 * out, -0.05 * far + 0.03 * pull) * w
	p.spine += Vector3(0.16 * far, side * 0.16 * far, 0.0) * w
	p.chest += Vector3(0.14 * far - 0.06 * pull, side * (0.20 * far - 0.14 * pull), 0.0) * w
	p.head += Vector3(-0.12 * far, side * 0.3 * pull, 0.0) * w
	p.shrug += 0.14 * pull * w
	_lead(p, HAND_CHEST.lerp(Vector3(0.22, 1.30, -0.58), out).lerp(Vector3(0.10, 1.12, -0.27), pull), w)


## 차례 바꾸기 · 건너뛰기 · 섞기: 머리 위로 손가락을 빙빙 돌린다.
func _act_twirl(p: Pose, w: float, t: float) -> void:
	var a: float = t * 15.0
	p.chest += Vector3(-0.06, 0.0, sin(a) * 0.04) * w
	p.head += Vector3(-0.14, 0.0, 0.0) * w
	p.shift += Vector3(sin(a) * 0.012, 0.0, 0.0) * w
	_lead(p, Vector3(0.34 + cos(a) * 0.085, 1.62 + sin(a) * 0.03, -0.24 + sin(a) * 0.085), w, Vector3(1.0, -0.5, 0.1))


## 지뢰 심기: 몸을 낮춰 팔을 뒤로 뺐다가, 앞 바닥으로 낮게 휙 굴려 놓는다(PLANT_LET_GO 에 손을 떠난다 — game/match/floor_mines.gd).
func _act_plant(p: Pose, w: float, t: float) -> void:
	var back: float = smoothstep(0.02, 0.24, t) * (1.0 - smoothstep(0.26, PLANT_LET_GO, t))
	var swing: float = smoothstep(0.26, PLANT_LET_GO + 0.04, t) * (1.0 - smoothstep(0.66, 1.0, t))
	var low: float = maxf(back, swing)
	var side: float = -1.0 if _mirror else 1.0
	p.shift += Vector3(0.0, -0.20 * low, 0.05 * back - 0.05 * swing) * w
	p.hips += Vector3(0.18 * low, -0.10 * side * back, 0.0) * w
	p.spine += Vector3(0.20 * low, (-0.16 * back + 0.14 * swing) * side, 0.0) * w
	p.chest += Vector3(0.18 * low, (-0.18 * back + 0.16 * swing) * side, 0.0) * w
	p.head += Vector3(-0.10 * low, (0.20 * back - 0.12 * swing) * side, 0.0) * w
	_lead(p, Vector3(0.26, 0.84, -0.16) + Vector3(0.10, -0.06, 0.34) * back + Vector3(-0.06, 0.10, -0.36) * swing, w, ELBOW_DOWN)


## 손패 랜덤 섞기(쓴 사람): 카드를 끌어모아 → 머리 위에서 휘젓고 → 두 손 사이에서 섞은 뒤 → 다시 흩뿌린다.
## 시각은 game/match/shuffle_show.gd 의 ORBIT · RISE · DEAL 과 같다.
## [2026-12-20 피드백] 손 사이에서 섞는 대신, 한 손을 높이 들어 몸 둘레를 도는 카드 고리를 지휘하고 → 두 팔을 걷어 올려 모은 뒤 → 확 펼쳐 뿌린다.
func _act_conjure(p: Pose, w: float, t: float) -> void:
	var gather: float = 1.0 - smoothstep(0.45, 0.72, t)
	var orbit: float = smoothstep(0.45, 0.72, t) * (1.0 - smoothstep(2.05, 2.30, t))
	var lift: float = smoothstep(2.05, 2.30, t) * (1.0 - smoothstep(2.74, 2.86, t))
	var deal: float = smoothstep(2.74, 2.88, t)
	var a: float = t * 4.4
	var sway: float = sin(a) * orbit
	p.spine += Vector3(-0.06 * orbit + 0.12 * lift - 0.10 * deal, 0.16 * sway, 0.05 * sway) * w
	p.chest += Vector3(-0.10 * orbit + 0.06 * lift - 0.14 * deal, 0.18 * sway, 0.05 * sway) * w
	p.hips += Vector3(0.0, 0.08 * sway, 0.0) * w
	p.head += Vector3(-0.12 * orbit - 0.22 * lift - 0.06 * deal, 0.20 * sway, -0.06 * sway) * w
	p.shift += Vector3(0.02 * sway, -0.03 * orbit - 0.08 * lift + 0.01 * deal, -0.03 * deal) * w
	p.shrug += 0.10 * lift * w
	# 지휘하는 손은 머리 높이에서 크게 원을 그리고, 다른 손은 허리 높이에서 반대로 돈다.
	var pull: float = smoothstep(0.08, 0.40, t)
	for side in range(2):
		var high: bool = side == (1 if _mirror else 0)
		var at: Vector3 = Vector3(0.46, 1.24, -0.46).lerp(Vector3(0.26, 1.42, -0.26), pull) * gather
		if high:
			at += Vector3(0.36 + cos(a) * 0.16, 1.66 + sin(a * 2.0) * 0.04, -0.30 + sin(a) * 0.14) * orbit
		else:
			at += Vector3(0.48 + cos(a + PI) * 0.08, 1.14 + sin(a * 2.0) * 0.04, -0.28 + sin(a + PI) * 0.12) * orbit
		at += Vector3(0.24, 1.02, -0.36).lerp(Vector3(0.22, 1.84, -0.16), smoothstep(2.24, 2.62, t)) * lift
		at += Vector3(0.54, 1.40 + 0.03 * sin(t * 9.0), -0.34) * deal
		p.move_hand(side, at / maxf(gather + orbit + lift + deal, 0.001), w * 2.0)
	left_take = maxf(left_take, w)


## 손패가 날아가 버린 사람: 빈손을 허우적거리며 카드를 붙잡으려 한다.
func _act_robbed(p: Pose, w: float, t: float) -> void:
	var a: float = sin(t * 12.0)
	p.chest += Vector3(-0.08, a * 0.08, 0.0) * w
	p.head += Vector3(-0.24, 0.0, a * 0.06) * w
	p.shrug += 0.16 * w
	_both(p, Vector3(0.26, 1.50 + a * 0.08, -0.40), Vector3(0.26, 1.50 - a * 0.08, -0.40), w)


## 원샷을 권한 사람: 잔을 높이 들어 건배한다.
func _act_toast(p: Pose, w: float, t: float) -> void:
	p.chest += Vector3(-0.08, 0.0, 0.0) * w
	p.head += Vector3(-0.12, 0.0, 0.10) * w
	_lead(p, Vector3(0.28, 1.50 + sin(t * 8.0) * 0.03, -0.38), w)


## 원샷을 받은 사람: 잔을 단숨에 들이켜고 부르르 떤다.
func _act_gulp(p: Pose, w: float, t: float) -> void:
	var up: float = smoothstep(0.12, 0.40, t) * (1.0 - smoothstep(0.86, 1.02, t))
	var shiver: float = smoothstep(0.92, 1.0, t) * sin(t * 48.0) * (0.3 if calm else 1.0)
	p.spine += Vector3(-0.08 * up, 0.0, 0.0) * w
	p.chest += Vector3(-0.12 * up, 0.04 * shiver, 0.0) * w
	p.head += Vector3(-0.34 * up + 0.16 * absf(shiver), 0.14 * shiver, 0.0) * w
	p.shrug += 0.24 * smoothstep(0.92, 1.0, t) * w
	_lead(p, Vector3(0.26, 1.16, -0.36).lerp(Vector3(0.15, 1.345, -0.37), up), w, Vector3(1.0, -0.5, 0.0))


## 끌어당기기를 쓴 사람: 낚싯대를 뒤로 크게 젖혔다가 앞으로 휘둘러 찌를 날린다(FISH_CAST 초에 찌가 떠난다).
const FISH_CAST: float = 0.40
func _act_fish(p: Pose, w: float, t: float) -> void:
	var side: float = -1.0 if _mirror else 1.0
	var go: float = smoothstep(FISH_CAST - 0.10, FISH_CAST + 0.06, t)
	var back: float = smoothstep(0.0, 0.26, t) * (1.0 - go)
	p.shift += Vector3(0.0, -0.03, 0.06 * back - 0.08 * go) * w
	p.hips += Vector3(0.0, side * (-0.14 * back + 0.10 * go), 0.0) * w
	p.spine += Vector3(-0.16 * back + 0.14 * go, side * (-0.18 * back + 0.10 * go), 0.0) * w
	p.chest += Vector3(-0.16 * back + 0.12 * go, side * (-0.22 * back + 0.14 * go), 0.0) * w
	p.head += Vector3(0.10 * back - 0.08 * go, side * 0.20 * back, 0.0) * w
	_lead(p, Vector3(0.24, 1.20, -0.36).lerp(Vector3(0.36, 1.66, 0.02), back).lerp(Vector3(0.16, 1.28, -0.52), go), w, Vector3(1.0, -0.3, 0.2))


## 걸렸다: 낚싯대를 세우며 온몸으로 뒤로 버텨 감아올린다.
func _act_tug(p: Pose, w: float, t: float) -> void:
	var pull: float = 0.55 + 0.45 * absf(sin(t * 5.0))
	p.shift += Vector3(0.0, -0.09, 0.08 * pull) * w
	p.hips += Vector3(-0.10 * pull, 0.0, 0.0) * w
	p.spine += Vector3(-0.16 * pull, 0.0, 0.0) * w
	p.chest += Vector3(-0.14 * pull, 0.0, 0.0) * w
	p.head += Vector3(0.16, 0.0, 0.0) * w
	_lead(p, Vector3(0.16, 1.26, -0.44).lerp(Vector3(0.18, 1.34, -0.30), pull), w, Vector3(1.0, -0.6, 0.0))


## 카드에 맞아 떠밀린다: 가슴이 먼저 밀려나고 팔과 고개가 맞은 쪽에 남는다.
func _act_knocked(p: Pose, w: float, t: float) -> void:
	var hit: float = smoothstep(0.0, 0.06, t) * exp(-maxf(t - 0.12, 0.0) * 2.6)
	var step: float = sin(t * 15.0) * (1.0 - smoothstep(0.5, 0.8, t))
	p.shift += (way * 0.10 + Vector3(0.0, -0.06, 0.0)) * hit * w
	p.drag -= way * 0.10 * hit * w
	p.lift += Vector2(maxf(0.0, step), maxf(0.0, -step)) * 0.07 * w
	p.hips += _lean(way, 0.10 * hit) * w
	p.spine += _lean(way, 0.30 * hit) * w
	p.chest += _lean(way, 0.30 * hit) * w
	p.head += _lean(way, -0.34 * hit) * w
	p.shrug += 0.26 * hit * w
	p.hop += (0.0 if calm else 0.06) * sin(clampf(t / 0.30, 0.0, 1.0) * PI) * w
	for side in range(2):
		var out: float = 1.0 if side == 0 else -1.0
		p.move_hand(side, Vector3(0.34 - way.x * out * 0.34, 1.34, -0.04 - way.z * 0.42), w * hit * 3.0)
	left_take = maxf(left_take, w * hit)


## 손바닥으로 밀기(game/player/shove.gd): 손을 가슴 옆으로 당겼다가 몸을 실어 앞으로 뻗는다. SHOVE_TOUCH 에 손바닥이 닿는다(shove.gd TOUCH_AT).
## 상대가 멀면 왼발을 내디디며 그만큼 더 들어간다.
const SHOVE_TOUCH: float = 0.17
## 팔만 뻗어 손바닥이 닿는 거리(m, 가슴 앞).
const SHOVE_ARM: float = 0.60
func _act_shove(p: Pose, w: float, t: float) -> void:
	var out: float = smoothstep(0.05, SHOVE_TOUCH, t) * (1.0 - smoothstep(0.38, 0.66, t))
	var wind: float = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.05, SHOVE_TOUCH, t))
	# 닿은 뒤에도 상대가 밀려나는 만큼 조금 더 따라 민다.
	var follow: float = smoothstep(SHOVE_TOUCH, 0.32, t) * out
	# 손바닥이 닿아야 할 거리(가슴 겉면). 팔로 못 닿는 만큼만 몸이 들어간다.
	var span: float = 0.62
	if goal.is_finite():
		var at: Vector3 = _rig.global_transform.affine_inverse() * goal
		span = clampf(Vector2(at.x, at.z).length() - 0.04, 0.45, 1.05)
	var lunge: float = maxf(span - SHOVE_ARM - 0.08, 0.0)
	p.shift += Vector3(0.0, -0.03 * out - 0.06 * lunge * out, 0.04 * wind - (0.02 + lunge) * out - 0.03 * follow) * w
	p.drag += Vector3(0.0, 0.0, -lunge * 0.6 * out) * w
	p.lift += Vector2(0.0, (0.04 + lunge * 0.12) * sin(clampf(t / 0.20, 0.0, 1.0) * PI)) * w
	p.hips += Vector3(0.0, -0.10 * wind + 0.14 * out, 0.0) * w
	p.spine += Vector3(0.03 * out, -0.12 * wind + 0.14 * out, 0.0) * w
	p.chest += Vector3(-0.03 * out, -0.14 * wind + 0.20 * out, 0.0) * w
	p.head += Vector3(0.0, 0.18 * wind - 0.36 * out, 0.0) * w
	p.fore += Vector2(0.20 * out, 0.0) * w
	p.move_hand(0, Vector3(0.27, 1.08, -0.17).lerp(Vector3(0.32, 1.21, -minf(span, SHOVE_ARM)), out), w * 3.0)
	p.move_hand(1, Vector3(0.34, 1.00, -0.02), w)
	p.lock = maxf(p.lock, 0.6 * out * w)
	palm = smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.42, 0.66, t)) * w


## 떠밀렸다: 가슴부터 밀려나고 고개와 두 팔이 뒤에 남는다. 팔을 휘저으며 균형을 잡고 선다.
func _act_shoved(p: Pose, w: float, t: float) -> void:
	var hit: float = smoothstep(0.0, 0.07, t) * exp(-maxf(t - 0.13, 0.0) * 3.4)
	var flap: float = sin(t * 17.0) * exp(-t * 2.6) * (0.4 if calm else 1.0)
	p.shift += (way * 0.10 + Vector3(0.0, -0.05, 0.0)) * hit * w
	p.drag -= way * 0.08 * hit * w
	p.hips += _lean(way, 0.08 * hit) * w
	p.spine += _lean(way, 0.22 * hit) * w
	p.chest += _lean(way, 0.20 * hit) * w
	p.head += _lean(way, -0.26 * hit) * w
	p.shrug += 0.18 * hit * w
	for side in range(2):
		var out: float = 1.0 if side == 0 else -1.0
		p.move_hand(side, Vector3(0.46 - way.x * out * 0.18, 1.18 + 0.12 * flap * out, -0.12 - way.z * 0.24), w * hit * 2.6)
	left_take = maxf(left_take, w * hit)


## 다이너마이트가 손에서 터졌다: 뒤로 크게 튕겼다가 그을린 채 비틀거리며 기침한다.
func _act_blasted(p: Pose, w: float, t: float) -> void:
	var hit: float = smoothstep(0.0, 0.05, t) * exp(-maxf(t - 0.18, 0.0) * 3.4)
	var daze: float = smoothstep(0.35, 0.60, t)
	var cough: float = pow(maxf(0.0, sin((t - 0.55) * 11.0)), 3.0) * daze
	p.shift += Vector3(sin(t * 7.0) * 0.03 * daze, -0.07 * hit - 0.03 * daze, 0.12 * hit) * w
	p.hips += Vector3(-0.10 * hit, 0.0, 0.0) * w
	p.spine += Vector3(-0.30 * hit + 0.14 * daze + 0.10 * cough, 0.0, sin(t * 7.0) * 0.05 * daze) * w
	p.chest += Vector3(-0.28 * hit + 0.10 * daze + 0.12 * cough, 0.0, 0.0) * w
	p.head += Vector3(-0.20 * hit + 0.10 * daze + 0.14 * cough, sin(t * 9.0) * 0.10 * daze, 0.0) * w
	p.shrug += (0.34 * hit + 0.12 * cough) * w
	p.hop += (0.0 if calm else 0.07) * sin(clampf(t / 0.28, 0.0, 1.0) * PI) * w
	var wide := Vector3(0.62, 1.42, -0.10)
	var limp := Vector3(0.30, 0.98, -0.20)
	_both(p, wide.lerp(limp, daze), wide.lerp(Vector3(0.08, 1.34, -0.30), daze), w)


## 당했다: 어깨가 튀고 윗몸이 뒤로 젖혀지며 두 손이 올라온다.
func _act_flinch(p: Pose, w: float, t: float) -> void:
	var hit: float = smoothstep(0.0, 0.08, t) * exp(-maxf(t - 0.10, 0.0) * 3.2)
	p.shift += Vector3(0.0, -0.05 * hit, 0.05 * hit) * w
	p.spine += Vector3(-0.14 * hit, 0.0, 0.0) * w
	p.chest += Vector3(-0.16 * hit, 0.0, 0.0) * w
	p.head += Vector3(0.10 * hit, 0.0, sin(t * 30.0) * 0.06 * hit) * w
	p.shrug += 0.30 * hit * w
	p.hop += (0.0 if calm else 0.045) * sin(clampf(t / 0.22, 0.0, 1.0) * PI) * w
	var reach: float = w * hit * 0.9
	p.move_hand(0, Vector3(0.28, 1.30, -0.30), reach)
	p.move_hand(1, Vector3(0.28, 1.30, -0.30), reach)
	left_take = maxf(left_take, reach * 0.6)


## 타이머 감소: 손목시계를 들여다보고 화들짝 놀라 제자리에서 발을 구른다.
func _act_watch(p: Pose, w: float, t: float) -> void:
	var see: float = 1.0 - smoothstep(0.95, 1.09, t)
	var panic: float = smoothstep(0.95, 1.09, t)
	var jog: float = sin(t * 26.0) * panic
	p.spine += Vector3(0.08 * see - 0.08 * panic, 0.0, 0.0) * w
	p.head += Vector3(0.30 * see - 0.12 * panic, 0.22 * see, 0.0) * w
	p.shrug += 0.26 * panic * w
	p.lift += Vector2(maxf(0.0, jog), maxf(0.0, -jog)) * 0.07 * w
	p.move_hand(1, Vector3(0.02, 1.22, -0.36).lerp(Vector3(0.34, 1.40 + jog * 0.05, -0.22), panic), w * 2.0)
	left_take = maxf(left_take, w)


## 소매치기당한 사람: 주머니를 번갈아 더듬고 두 손을 벌린다.
func _act_pat(p: Pose, w: float, t: float) -> void:
	var search: float = 1.0 - smoothstep(1.10, 1.28, t)
	var pat: float = sin(t * 15.0)
	p.spine += Vector3(0.12 * search, 0.0, 0.05 * pat * search) * w
	p.chest += Vector3(0.08 * search, 0.10 * pat * search, 0.0) * w
	p.head += Vector3(0.30 * search - 0.06, 0.24 * pat * search, 0.12 * (1.0 - search)) * w
	p.shrug += 0.28 * (1.0 - search) * w
	_both(p, Vector3(0.25 - 0.03 * maxf(pat, 0.0), 0.82, -0.17).lerp(Vector3(0.50, 1.06, -0.26), 1.0 - search),
		Vector3(0.25 - 0.03 * maxf(-pat, 0.0), 0.82, -0.17).lerp(Vector3(0.50, 1.06, -0.26), 1.0 - search), w)


## 차례를 건너뛰인 사람: 어깨가 축 처지며 고개를 떨군다.
func _act_slump(p: Pose, w: float, _t: float) -> void:
	p.shift += Vector3(0.0, -0.05, 0.02) * w
	p.spine += Vector3(0.20, 0.0, 0.0) * w
	p.chest += Vector3(0.22, 0.0, 0.0) * w
	p.head += Vector3(0.34, 0.0, 0.0) * w
	p.shrug -= 0.22 * w
	p.hang += Vector2.ONE * w


# ─────────────────────────── 자세 안전장치 뒤에 맞추는 팔 ───────────────────────────

## 묶인 두 팔을 몸 옆에 곧게 붙이고 손목을 편 채 손바닥을 허벅지에 댄다(엄지가 앞).
## CharacterPoseLayer 가 자세 안전장치 뒤에 부른다 — 안전장치는 손 크기를 넉넉히 잡아 내린 팔을 10cm 쯤 바깥으로 민다.
## tube = 허리에 튜브를 낀 사람: 팔이 튜브를 뚫지 않게 곧게 편 채로 살짝 벌린다.
func settle_tied(layer: SkeletonModifier3D, tube: bool) -> void:
	var tied: float = smoothstep(0.0, 1.0, power("bind"))
	if tied < 0.001 or layer.prop_grip == null:
		return
	var body: Transform3D = _rig.get_bone_global_pose(_bones.chest) * _rig.get_bone_global_rest(_bones.chest).affine_inverse()
	var turn: Basis = body.basis.orthonormalized()
	for index in range(2):
		var side: String = "R" if index == 0 else "L"
		var amount: float = tied * free_hands()[index]
		if amount < 0.001:
			continue
		var fore: int = _bones["forearm." + side]
		var hand: int = _bones["hand." + side]
		var mirror := Vector3(1.0 if index == 0 else -1.0, 1.0, 1.0)
		TackleMotion.bend(layer, _rig, _bones["upper_arm." + side], fore, hand, body * ((TIED_HAND_TUBE if tube else TIED_HAND) * mirror), turn * (TIED_ELBOW * mirror), amount)
		layer.prop_grip._roll_palm(fore, hand, layer.prop_grip.Grip.PALM if index == 0 else layer.prop_grip.left_palm, turn * Vector3.FORWARD, amount)


var _palms := ArmTwist.new()


## 손바닥이 볼 쪽을 정한 팔을 비튼다(arm_twist.gd). 자세 안전장치가 팔을 옮긴 뒤에 불러야 손바닥이 맞는다.
func settle_palms(on: bool) -> void:
	var turn: Basis = (_rig.get_bone_global_pose(_bones.chest).basis * _rig.get_bone_global_rest(_bones.chest).basis.inverse()).orthonormalized()
	for index in range(2):
		var used: float = maxf(_pose.reach[index], _pose.rest_w[index])
		if not on or used <= 0.0:
			continue
		# 손바닥 쪽을 정하지 않은 몫은 손 자리에 맞는 쪽으로 돌린다(예전에는 앞 동작의 비틀림이 그대로 남아 손바닥이 아무 데나 봤다).
		var side: String = "R" if index == 0 else "L"
		var mirror := Vector3(1.0 if index == 0 else -1.0, 1.0, 1.0)
		var rel: Vector3 = turn.inverse() * (_rig.get_bone_global_pose(_bones["hand." + side]).origin - _rig.get_bone_global_pose(_bones["upper_arm." + side]).origin)
		var thumb: Vector3 = _pose.thumb[index] + BodyFlow.natural_thumb(rel * mirror) * mirror * maxf(used - _pose.roll[index], 0.0)
		_palms.face(_rig, index, turn * thumb, clampf(used, 0.0, 1.0) * free_hands()[index])


## 힘없이 늘어진 손목 자리(어깨에서 잰 거리, 오른손 · 중력 쪽이라 몸이 숙어도 바로 아래) · 팔꿈치가 굽는 쪽 · 엄지가 향하는 쪽.
const HANG_WRIST := Vector3(0.115, -0.500, -0.035)
const HANG_WRIST_TUBE := Vector3(0.275, -0.440, 0.0)
const HANG_ELBOW := Vector3(0.45, 0.0, 1.0)
const HANG_THUMB := Vector3(-0.35, 0.0, -1.0)


## 이 팔이 힘없이 늘어진 정도(0~1). 손을 쓰는 다른 몸짓이 있으면 그만큼 줄어든다.
func _slack(index: int) -> float:
	var free: float = free_hands()[index]
	return 0.0 if seated else clampf(_pose.hang[index], 0.0, 1.0) * (1.0 - clampf(_pose.reach[index], 0.0, 1.0)) * free


## 다트를 쥔 오른팔이 늘어진 정도(character_prop_grip.gd limp).
func limp() -> float:
	return _slack(0) if weight > 0.001 else 0.0


## [2026-12-20 피드백 "오른팔이 안쪽으로 돌아가 있음, 물리적으로 불가능"] 늘어진 팔을 어깨 밑으로 곧게 내리고 엄지가 앞을 보게 손을 바로 돌린다.
## 예전에는 팔 방향만 아래로 돌리고 비틀림은 그 전 동작(팔짱 · 다트 쥐기) 것이 남았다. settle_tied 처럼 자세 안전장치 뒤에 부른다.
func settle_hang(layer: SkeletonModifier3D, tube: bool) -> void:
	if layer.prop_grip == null:
		return
	for index in range(2):
		var amount: float = _slack(index)
		if amount < 0.001:
			continue
		var side: String = "R" if index == 0 else "L"
		var upper: int = _bones["upper_arm." + side]
		var fore: int = _bones["forearm." + side]
		var hand: int = _bones["hand." + side]
		var mirror := Vector3(1.0 if index == 0 else -1.0, 1.0, 1.0)
		for bone: int in [upper, fore, hand]:
			_rig.set_bone_pose_rotation(bone, _rig.get_bone_pose_rotation(bone).slerp(_rig.get_bone_rest(bone).basis.get_rotation_quaternion(), amount))
		# 숨을 쉬듯 조금씩 흔들린다. 두 팔이 같이 움직이지 않게 어긋나게 둔다.
		var sway := Vector3(0.0, 0.0, 0.022 * sin(_sway_time * 1.7 + index * 1.9)) * (0.3 if calm else 1.0)
		var wrist: Vector3 = _rig.get_bone_global_pose(upper).origin + ((HANG_WRIST_TUBE if tube else HANG_WRIST) + sway) * mirror
		TackleMotion.bend(layer, _rig, upper, fore, hand, wrist, HANG_ELBOW * mirror, amount)
		layer.prop_grip._roll_palm(fore, hand, layer.prop_grip.Grip.PALM if index == 0 else layer.prop_grip.left_palm, HANG_THUMB * mirror, amount)
