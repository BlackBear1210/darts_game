class_name MatchPlayer
extends RefCounted
## 로비의 신원과 경기의 가변 상태를 분리한다.

var peer_id: int
var display_name: String
var seat: int
var score: float = 0.0
var is_bot: bool = false
var layout := BoardLayout.new()
var bonus: int = 0
var multiplier: int = 1
## 손패. 원소는 카드 종류 번호(game/card_round/rules/card_catalog.gd).
## 2026-10-28부터 방장이 라운드 시작 전에 7장까지 채워 스냅샷으로 모두에게 보낸다(CardHandRules 규칙).
var hand: Array[int] = []
## 이동 속도 배율. 테이블 집합에 늦으면 다음 라운드 동안 MatchConfig.slow_speed_scale 이 된다.
var speed_scale: float = 1.0
## 손에 든 다트 수(2026-11-15 "턴마다가 아니라 라운드마다 모두가 다트를 받는다").
## 라운드가 시작될 때(카드 나눠 주기) MatchConfig.darts_per_turn 만큼 다시 채운다. 자기 차례가 아닐 때 던져도 줄고,
## 그렇게 쓴 다트는 다음 라운드까지 돌려받지 못한다 → 자기 차례에 던질 다트가 그만큼 모자란다.
var darts: int = 0
## 이번 라운드에 다트에 맞은 횟수. MatchController.DART_HITS_TO_FALL(2)번이면 쓰러진다(래그돌) → 0 으로 돌아간다.
var dart_hits: int = 0
## 경기 끝 벌칙에서 과녁판에 묶인 채 몸에 맞은 횟수(2026-11-23)와 그중 머리(2026-12-05).
var punish_hits: int = 0
var punish_heads: int = 0
## 벌칙에서 오간 토큰(2026-12-05): 묶인 꼴찌는 맞은 만큼 음수, 맞힌 사람은 가져온 만큼 양수(PlayerWallet.punish_tokens).
var punish_tokens: int = 0
var pending_card: int = -1
## 꺼내 든 카드의 손패 번호(hand 의 몇 번째). -1 = 안 꺼냄. 같은 종류가 여러 장이어도 부채의 어느 카드인지 알려 준다.
var pending_slot: int = -1
var card_effects: Dictionary = {}


func score_hit(base_score: float) -> float:
	return base_score * multiplier + bonus if base_score > 0 else 0


func clear_effects() -> void:
	layout.reset()
	bonus = 0
	multiplier = 1


func effects_text() -> String:
	var effects := PackedStringArray()
	if multiplier != 1: effects.append("×%d" % multiplier)
	if bonus != 0: effects.append("+%d" % bonus)
	if layout.numbers != BoardLayout.DEFAULT_NUMBERS: effects.append("점수 섞임")
	return " · ".join(effects) if not effects.is_empty() else "기본 과녁"


## [2026-12-04 렉·핑 규칙 3·4] 숫자 배치는 board_values 안에도 그대로 들어 있어 따로 보내지 않고(사람당 −172바이트),
## 카드 효과는 기본값과 같은 항목을 빼고 보낸다(카드가 하나도 안 걸렸을 때 사람당 −1,180바이트).
## 보내지 않고 받는 쪽이 되돌리는 카드 효과 기본값(위 to_snapshot 의 pack_effects).
## 항목 45개가 거의 늘 기본값인데, 사전으로 보내면 값(8바이트)만이 아니라 키 글자까지 매번 실려
## 사람 한 명이 1,188바이트였다 — 4인이면 경기 스냅샷 9.4KB 의 절반이다(2026-12-04 실측).
## 값을 만드는 곳: RoundRules.dart_modifiers(MOD_DEFAULTS 포함)와 MatchCards._sync.
## 여기 없는 새 항목은 그냥 늘 보낸다 — 크기만 안 줄 뿐 값은 정확하다.
const EFFECT_DEFAULTS := {
	"drop": 0.0, "push": 0.0, "power": false, "triple": false, "shuffle": false, "cover": false, "drowsy": false,
	"spin": false, "split": false, "vertical": false, "horizontal": false, "move": false, "large": false,
	"dizzy": 0.0, "reverse_axes": Vector2.ONE, "body_reward": false, "hit_penalty": 0, "marked_sector": -1,
	"move_scale": 1.0, "body_scale": 1.0, "head_scale": 1.0, "voice_pitch": 1.0, "board_scale": 1.0, "ring_scale": 1.0,
	"mute": false, "repeat": false, "pierce": false, "rubber": false, "card_throw": false, "blackout": false,
	"hiccup": false, "outbody": false, "telescope": false, "oneshot": false,
	"caffeine": false, "mouse_scale": 1.0, "hot_potato": false, "flyers": false,
	"active_kinds": [], "active_mods": [], "details": [], "used_cards": [], "effect_icons": [],
	"choice": -1, "retry_used": false, "extra_turn": false, "nullify_ready": false, "repeat_ready": false,
	"mine_count": 0,
}


## 기본값과 똑같은 항목을 뺀다. 종류까지 같을 때만 뺀다 — 0 과 0.0 을 섞어 되돌리지 않기 위해서다.
static func pack_effects(effects: Dictionary) -> Dictionary:
	var packed: Dictionary = {}
	for key: String in effects:
		var value: Variant = effects[key]
		if EFFECT_DEFAULTS.has(key):
			var fallback: Variant = EFFECT_DEFAULTS[key]
			if typeof(fallback) == typeof(value) and fallback == value: continue
		packed[key] = value
	return packed


## 빠진 항목을 기본값으로 되돌린다.
static func unpack_effects(packed: Dictionary) -> Dictionary:
	var effects: Dictionary = EFFECT_DEFAULTS.duplicate(true)
	effects.merge(packed, true)
	return effects


func to_snapshot() -> Dictionary:
	var data := {"peer_id": peer_id, "name": display_name, "seat": seat, "score": score, "bot": is_bot,
		"board_values": layout.to_snapshot(), "bonus": bonus, "multiplier": multiplier, "hand": hand,
		"speed_scale": speed_scale, "pending_card": pending_card, "pending_slot": pending_slot,
		"card_effects": pack_effects(card_effects),
		"darts": darts, "dart_hits": dart_hits, "punish_hits": punish_hits}
	# 벌칙 때만 생기는 값은 0 이면 싣지 않는다(docs/개발_주의사항_렉과_핑.md — 기본값은 빼고 보낸다).
	if punish_heads != 0: data.punish_heads = punish_heads
	if punish_tokens != 0: data.punish_tokens = punish_tokens
	return data


static func from_snapshot(data: Dictionary) -> MatchPlayer:
	var player := MatchPlayer.new()
	player.peer_id = data.peer_id
	player.display_name = data.name
	player.seat = data.seat
	player.score = data.score
	player.is_bot = data.get("bot", false)
	# 숫자 배치는 board_values 안에 있다(apply_snapshot). 옛 스냅샷에는 따로도 들어 있어 그때만 쓴다.
	if data.has("numbers"): player.layout.numbers.assign(data.numbers)
	if data.has("board_values"): player.layout.apply_snapshot(data.board_values)
	player.bonus = data.bonus
	player.multiplier = data.multiplier
	player.speed_scale = data.get("speed_scale", 1.0)
	player.hand.assign(data.get("hand", []))
	player.pending_card = int(data.get("pending_card", -1))
	player.pending_slot = int(data.get("pending_slot", -1))
	player.card_effects = unpack_effects(data.get("card_effects", {}))
	player.darts = int(data.get("darts", 0))
	player.dart_hits = int(data.get("dart_hits", 0))
	player.punish_hits = int(data.get("punish_hits", 0))
	player.punish_heads = int(data.get("punish_heads", 0))
	player.punish_tokens = int(data.get("punish_tokens", 0))
	return player
