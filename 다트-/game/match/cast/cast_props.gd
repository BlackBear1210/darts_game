extends RefCounted
## [카드 물건 표 · 2026-12-26] 카드 그림 속 물건을 입체로 깎은 것. 카드를 쓰면 이 물건이 튀어나와 날아간다(card_cast.gd · cast_flight.gd).
## 앞면은 +Z, 크기는 가장 긴 쪽이 1 쯤이다(쓰는 쪽에서 줄인다). 모양은 props_*.gd, 함께 쓰는 조각은 prop_parts.gd.
## 새 카드의 물건: props_*.gd 에 static func 하나를 쓰고 아래 표에 한 줄 더한다. 표에 없는 카드는 카드를 그대로 던진다
## (딸꾹질 · 카드 던지기 · 무효 · 손패 섞기 · 차례 바꾸기 · 소매치기 · 랜덤 카드 · 속박 · 끌어당기기 · 태클).
## 왕머리는 던지지 않고 마법을 건다(spell.gd).

const Clay = preload("res://art/characters/outfit_clay.gd")
const Board = preload("res://game/match/cast/props_board.gd")
const Darts = preload("res://game/match/cast/props_dart.gd")
const Body = preload("res://game/match/cast/props_body.gd")
const Special = preload("res://game/match/cast/props_special.gd")

## 카드 id → 물건을 빚는 함수.
static var MAKERS: Dictionary = {
	# 연산
	"random_math": Darts.die, "half": Darts.half_coin, "parity": Darts.two_dice, "precision": Darts.plus_minus,
	"sector_bid": Darts.foam_finger, "double_or_nothing": Darts.two_chips, "steal": Darts.sack,
	# 다트
	"rubber": Darts.plunger_dart, "power_up": Darts.rocket_dart, "dart_size": Darts.giant_dart, "repeat_spot": Darts.locked_aim, "pierce": Darts.pierce,
	# 과녁
	"board_ink": Board.ink_bottle, "number_shuffle": Board.number_shuffle, "cover": Board.cover, "board_spin": Board.board_spin,
	"board_split": Board.pizza, "vertical_split": Board.vertical_split, "horizontal_split": Board.horizontal_split, "board_move": Board.board_move,
	"score_random": Board.slot_machine, "score_lock": Board.score_lock, "sector_block": Board.cone, "board_zoom": Board.board_zoom, "ring_wide": Board.ring_wide,
	# 피지컬
	"speed_down": Body.iron_ball, "reverse": Body.mouse, "caffeine": Body.coffee, "drowsy": Body.pillow, "wind": Body.fan, "dizzy": Special.purple_lollipop,
	"mine": Body.mine, "speed_up": Body.wing_shoe, "body_size": Body.tape, "blackout": Body.bulb, "outbody": Body.ghost, "telescope": Body.spyglass,
	"oneshot": Body.beer, "dpi_boost": Body.cursor, "hot_potato": Body.dynamite, "flyers": Body.flyers,
	# 특수
	"timer_cut": Special.clock, "special_dart": Darts.triple_dart, "retry": Special.retry, "body_reward": Special.medal, "all_dizzy": Special.red_lollipop,
	"skip_turn": Special.spring, "voice_warp": Special.megaphone, "voice_mute": Special.taped_mic,
}
## 들어 보일 때 앞으로 기울이는 각도(라디안). 속이나 윗면이 보여야 읽히는 물건만 적는다.
const LEAN: Dictionary = {"caffeine": 0.75, "oneshot": 0.42, "mine": 0.85, "sector_block": 0.30, "skip_turn": 0.34, "timer_cut": 0.10}
const LEAN_USUAL: float = 0.22

static var _made: Dictionary = {}


static func has(id: String) -> bool:
	return MAKERS.has(id)


static func lean(id: String) -> float:
	return float(LEAN.get(id, LEAN_USUAL))


static func mesh(id: String) -> ArrayMesh:
	if not _made.has(id):
		var clay := Clay.new()
		(MAKERS[id] as Callable).call(clay)
		_made[id] = clay.commit()
	return _made[id]


## 물건 하나를 미리 빚는다(app/asset_warmup.gd). 남은 것이 있으면 true. 안 하면 카드를 처음 쓸 때 그 물건을 빚느라 화면이 멈춘다.
static func prewarm_step() -> bool:
	for id: String in MAKERS:
		if not _made.has(id):
			mesh(id)
			return true
	return false
