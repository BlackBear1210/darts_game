extends RefCounted
## F5 경기·F6 시연 공용 카드 목록. CARD_PLAN 승인 규칙과 제안 기본값(2026-11-12).
## 종류(연산·다트·과녁·물리)는 손패 규칙 CardHandRules.Category 5종을 그대로 쓴다.
## 카드 앞면은 art/cards/의 종류별 일러스트를 사용한다.

## 누구에게 거는가: 자신 / 상대 한 명 / 모두 / 카드 쓴 사람 / Tab 으로 고른 사람(PICK, 2026-11-21).
## F5 경기에서는 SELF·OPPONENT 가 모두 "지금 던지는 사람"이다(CARD_PLAN §0-1, MatchCards.MatchRules).
enum Target { SELF, OPPONENT, ALL, CASTER, PICK }
## [2026-12-19 카드 새 조작] F5 펍 경기에서 카드가 날아갈 수 있는 곳(reach). 위 Target 은 F6 시연과 "좋은 카드 · 나쁜 카드" 구분에만 남는다.
## BOARD = 과녁(어디를 겨눠도 지금 던지는 사람의 판에 바로) · NONE = 대상 없음 · OTHERS = 나에게는 못 쓰는 카드 · ANYONE = 누구에게나.
enum Reach { BOARD, NONE, OTHERS, ANYONE }
const NO_TARGET_EFFECTS: Array[String] = ["nullify", "hand_shuffle", "all_dizzy", "random_card", "mine"]
const NOT_ON_SELF_EFFECTS: Array[String] = ["bind", "tackle", "pull", "pickpocket", "steal", "half", "card_throw"]
## [2026-12-31 사용자 결정] "차례 동안" 카드 가운데 화면과 조작을 방해하는 것은 기다리는 사람에게 써도 바로 켜진다(starts_at_once).
## 받은 사람의 차례가 끝날 때까지, 이미 던진 사람이면 라운드가 끝날 때까지 간다. 예전에는 차례가 와야 켜져 카드가 안 먹힌 것처럼 보였다.
## 바람 · 강제 발사는 다트를 던질 때만 뜻이 있어 그대로 차례에 켜진다.
## [2027-01-02 사용자] 정전도 바로 켜진다: 기다리는 동안에는 받은 사람 화면만, 그 사람이 던지는 동안에는 모두의 화면이 어둡다(card_screen_effects.gd in_dark).
const AT_ONCE_EFFECTS: Array[String] = ["drowsy", "dizzy", "reverse", "hiccup", "outbody", "telescope", "oneshot", "caffeine", "dpi_boost", "flyers", "blackout"]
## 언제까지 걸리는가: 다음 다트 한 발 / 대상의 차례 하나 동안 / 이번 라운드 / 쓰는 순간 한 번(INSTANT, 2026-11-21).
enum Timing { NEXT_DART, TURN, ROUND, INSTANT }
## 졸림의 발사 오차. 과녁 반지름 기준 각 축 최대값(F5 경기·F6 시연 공용).
const DROWSY_AIM_SPREAD: float = 0.3
## 2026-11-28 사용자 요청: 1.3배 → 2배.
const POWER_SPEED_MULTIPLIER: float = 2.0


## 2026-11-22 사용자 결정: 협동 시너지(같은 방해카드를 여러 명이 쓰면 1.5~2배)를 없앴다.
## 같은 효과는 한 번만 걸린다 — 이미 걸려 있으면 "이미 걸려 있어요"로 막고 손패도 안 쓴다(MatchCards.duplicate_reason).
## 종류별 바탕색. 팀 카드 그림(연산=남색, 다트=겨자색, 과녁=청록, 물리=보라)에서 골랐다. CardHandRules.Category 순서.
const CATEGORY_COLORS: Array[Color] = [Color("1f4c7e"), Color("c4901f"), Color("1d5e56"), Color("5d3a5e"), Color("9b463d")]

## effect: round_rules.gd 가 읽는 효과 이름. add/mul = 점수 연산, drop/push = 조준 밀림(과녁 반지름 비율).
## big: 코드로 그리는 카드 가운데의 큰 글자. weight: 같은 종류 안에서 뽑힐 비율.
const CARDS: Array[Dictionary] = [
	{"id": "random_math", "name": "랜덤 연산", "category": CardHandRules.Category.OPERATION,
		"target": Target.SELF, "timing": Timing.NEXT_DART, "effect": "random_math", "weight": 2.0,
		"art": "res://art/cards/card_random_math.webp", "big": "?",
		"text": "더하기 1~20 · 빼기 1~20 · 곱하기 1~3 · 나누기 2~3 중 무작위예요. 사용한 순서대로 계산해요."},
	{"id": "plus_10", "legacy": true, "name": "더하기", "category": CardHandRules.Category.OPERATION,
		"target": Target.SELF, "timing": Timing.NEXT_DART, "effect": "math", "add": 10, "weight": 1.5,
		"art": "res://art/cards/card_plus_10.webp", "big": "+10", "text": "내 다음 다트 점수가 +10 돼요."},
	{"id": "times_2", "legacy": true, "name": "곱하기", "category": CardHandRules.Category.OPERATION,
		"target": Target.SELF, "timing": Timing.NEXT_DART, "effect": "math", "mul": 2.0, "weight": 1.0,
		"art": "res://art/cards/card_times_2.webp", "big": "×2", "text": "내 다음 다트 점수가 ×2 돼요."},
	{"id": "minus_20", "legacy": true, "name": "빼기", "category": CardHandRules.Category.OPERATION,
		"target": Target.OPPONENT, "timing": Timing.NEXT_DART, "effect": "math", "add": -20, "weight": 1.5,
		"art": "res://art/cards/card_minus_20.webp", "big": "−20", "text": "상대의 다음 다트 점수가 −20 돼요(0점 아래로는 안 내려가요)."},
	{"id": "times_0", "name": "무효", "category": CardHandRules.Category.SPECIAL,
		"target": Target.ALL, "timing": Timing.INSTANT, "effect": "nullify", "weight": 1.5,
		"art": "res://art/cards/card_times_0.webp", "big": "×0", "text": "지금까지 쓴 모든 카드의 효과를 모두에게서 지워요(판 초기화). 지뢰·라운드·차례·다음 한 발 효과 모두요. 이미 들어간 점수는 그대로예요."},
	{"id": "special_dart", "name": "특수 다트", "category": CardHandRules.Category.SPECIAL,
		"target": Target.SELF, "timing": Timing.NEXT_DART, "effect": "triple", "weight": 1.0,
		"art": "res://art/cards/card_special_dart.webp", "big": "?",
		"text": "발사 순간 무작위 방식으로 여러 발이 나가요. 명중한 점수를 모두 더해요."},
	# 2026-11-21: CARD_PLAN 에서 "속도 카드"는 없앴다. 이 카드는 이동 속도가 아니라 던지는 힘(비행 빠르기)만 바꾼다 —
	# 이름·글에서 "속도"를 빼서 지운 카드가 살아난 것처럼 보이지 않게 했다. 이동 속도는 새 카드 이속 증가·감소다.
	{"id": "power_up", "name": "투척 힘 증가", "category": CardHandRules.Category.DART,
		"target": Target.SELF, "timing": Timing.TURN, "effect": "power", "weight": 1.0,
		"art": "res://art/cards/card_power_up.webp", "big": "↑",
		"text": "차례 동안 같은 충전으로도 다트가 2배 힘차게 날아가 덜 처져요."},
	# [2026-12-19 사용자 "무게증가는 없애도 될듯"] 번호를 지키려고 자리만 남기고 나오지 않게 한다.
	{"id": "heavy_dart", "available": false, "name": "무게 증가", "category": CardHandRules.Category.DART,
		"target": Target.OPPONENT, "timing": Timing.TURN, "effect": "heavy", "drop": 0.8, "weight": 1.0,
		"art": "res://art/cards/card_heavy_dart.webp", "big": "↓", "text": "차례 동안 다트가 아래로 떨어져요. 위로 조준해 보정할 수 있어요."},
	{"id": "number_shuffle", "name": "숫자 섞기", "category": CardHandRules.Category.BOARD,
		"target": Target.OPPONENT, "timing": Timing.TURN, "effect": "shuffle", "weight": 1.5,
		"art": "res://art/cards/card_number_shuffle.webp", "big": "?",
		"text": "차례 동안 과녁 숫자 배치가 뒤섞여요."},
	{"id": "cover", "name": "셔터", "category": CardHandRules.Category.BOARD,
		"target": Target.OPPONENT, "timing": Timing.TURN, "effect": "cover", "weight": 1.0,
		"art": "res://art/cards/card_cover.webp", "big": "가림", "text": "차례 동안 다트 머신 셔터가 무작위로 정해진 좌우 한쪽 절반을 가려요. 가린 곳은 0점이에요."},
	{"id": "drowsy", "name": "졸림", "category": CardHandRules.Category.PHYSICAL,
		"target": Target.OPPONENT, "timing": Timing.TURN, "effect": "drowsy", "weight": 1.5,
		"art": "res://art/cards/card_drowsy.webp", "big": "Zz",
		"text": "받는 즉시 차례가 끝날 때까지 눈꺼풀이 자꾸 감기고 조준이 흔들려요. 한 번은 완전히 감기고, 한 번은 틈을 남기고 감겨요."},
	{"id": "wind", "name": "바람", "category": CardHandRules.Category.PHYSICAL,
		"target": Target.OPPONENT, "timing": Timing.TURN, "effect": "wind", "push": 0.32, "weight": 1.0,
		"art": "res://art/cards/card_wind.webp", "big": "바람", "text": "차례 동안 다트가 무작위로 정해진 좌우 한쪽으로 밀려요."},
	# 아수라장 다트 머신 카드(2026-11-07). 기존 카드 번호(손패에 든 종류 번호)가 밀리지 않게 맨 뒤에 붙인다.
	# 판정은 game/board/board_chaos.gd 가 화면에 보이는 모양 그대로 센다(숫자는 자기 조각을 따라 돈다).
	# 셔터·숫자 섞기와 겹치면 효과가 함께 걸린다(셔터 → 회전 → 분리 순서로 판정) — 여러 장을 몰아 쓰는 "시너지 방해".
	{"id": "board_spin", "name": "과녁 회전", "category": CardHandRules.Category.BOARD,
		"target": Target.OPPONENT, "timing": Timing.TURN, "effect": "spin", "weight": 1.0,
		"art": "res://art/cards/card_board_spin.webp", "big": "회전", "text": "차례 동안 다트 머신 과녁이 빙글빙글 돌아요. 숫자도 자기 칸을 따라 돌아요."},
	{"id": "board_split", "name": "피자 분리", "category": CardHandRules.Category.BOARD,
		"target": Target.OPPONENT, "timing": Timing.TURN, "effect": "split", "weight": 1.0,
		"art": "res://art/cards/card_board_split.webp", "big": "분리", "text": "차례 동안 과녁이 피자 다섯 조각으로 벌어졌다 모였다 해요. 벌어진 틈은 0점이에요."},
	{"id": "dart_size", "name": "다트 크기 증가", "category": CardHandRules.Category.DART, "target": Target.SELF, "timing": Timing.NEXT_DART, "effect": "large", "weight": 1.0, "art": "res://art/cards/card_dart_size.webp", "big": "크기", "text": "다트가 커져요. 겹친 면적이 가장 큰 구역으로 채점해요."},
	{"id": "vertical_split", "name": "세로 분리", "category": CardHandRules.Category.BOARD, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "vertical", "weight": 1.0, "art": "res://art/cards/card_vertical_split.webp", "big": "좌우", "text": "과녁이 좌우로 갈라져요. 벌어진 틈은 0점이에요."},
	{"id": "horizontal_split", "name": "가로 분리", "category": CardHandRules.Category.BOARD, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "horizontal", "weight": 1.0, "art": "res://art/cards/card_horizontal_split.webp", "big": "상하", "text": "과녁이 위아래로 갈라져요. 벌어진 틈은 0점이에요."},
	{"id": "board_move", "name": "과녁 이동", "category": CardHandRules.Category.BOARD, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "move", "weight": 1.0, "art": "res://art/cards/card_board_move.webp", "big": "이동", "text": "과녁이 무작위 방향으로 왔다 갔다 해요."},
	{"id": "score_random", "name": "점수 랜덤 변경", "category": CardHandRules.Category.BOARD, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "random_scores", "weight": 1.0, "art": "res://art/cards/card_score_random.webp", "big": "랜덤", "text": "숫자·링 배수·불 점수를 무작위로 바꿔요."},
	{"id": "score_lock", "name": "점수 고정", "category": CardHandRules.Category.BOARD, "target": Target.OPPONENT, "timing": Timing.ROUND, "effect": "lock_scores", "weight": 1.0, "art": "res://art/cards/card_score_lock.webp", "big": "고정", "text": "무작위 5~20구역을 1~10점 중 하나로 고정해요. 이번 라운드까지 유지돼요."},
	{"id": "sector_block", "name": "봉쇄 구역", "category": CardHandRules.Category.BOARD, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "block_sector", "weight": 1.0, "art": "res://art/cards/card_sector_block.webp", "big": "봉쇄", "text": "선택한 숫자 구역 전체가 0점이 돼요.", "choice": "sector"},
	{"id": "board_ink", "name": "먹물 얼룩", "category": CardHandRules.Category.BOARD, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "ink_board", "weight": 1.0, "art": "res://art/cards/card_board_ink.webp", "big": "먹물", "text": "무작위 숫자를 먹물로 가려요. 실제 점수는 그대로예요."},
	{"id": "dizzy", "name": "어지러움", "category": CardHandRules.Category.PHYSICAL, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "dizzy", "weight": 1.0, "art": "res://art/cards/card_dizzy.webp", "big": "빙글", "text": "받는 즉시 차례가 끝날 때까지 화면이 크게 기울고 흔들려요."},
	{"id": "reverse", "name": "조작 반전", "category": CardHandRules.Category.PHYSICAL, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "reverse", "weight": 1.0, "art": "res://art/cards/card_reverse.webp", "big": "반전", "text": "좌우·상하·전체 중 무작위로 조준 조작이 반대로 바뀌어요."},
	{"id": "precision", "name": "정밀 조정", "category": CardHandRules.Category.OPERATION, "target": Target.SELF, "timing": Timing.NEXT_DART, "effect": "precision", "weight": 1.0, "art": "res://art/cards/card_precision.webp", "big": "±5", "text": "던지기 전에 +5 또는 −5를 골라요.", "choice": "adjust"},
	{"id": "sector_bid", "name": "구역 지목", "category": CardHandRules.Category.OPERATION, "target": Target.SELF, "timing": Timing.NEXT_DART, "effect": "sector_bid", "weight": 1.0, "art": "res://art/cards/card_sector_bid.webp", "big": "지목", "text": "쓰는 순간 무작위 숫자 구역 하나가 지목돼요(과녁에 표시). 맞히면 +15점, 못 맞히면 그 구역 싱글 점수만큼 깎여요."},
	{"id": "double_or_nothing", "name": "더블 오어 낫싱", "category": CardHandRules.Category.OPERATION, "target": Target.SELF, "timing": Timing.NEXT_DART, "effect": "double_target", "weight": 1.0, "art": "res://art/cards/card_double_or_nothing.webp", "big": "2/0", "text": "고른 구역을 맞히면 2배, 못 맞히면 0점이에요.", "choice": "sector"},
	{"id": "retry", "name": "재도전", "category": CardHandRules.Category.SPECIAL, "target": Target.CASTER, "timing": Timing.ROUND, "effect": "retry", "weight": 1.0, "art": "res://art/cards/card_retry.webp", "big": "한 번 더", "text": "경기당 한 번만 쓸 수 있어요. 받은 사람은 자기 차례 바로 다음에 3발 차례가 하나 더 생겨요."},
	{"id": "hand_shuffle", "name": "손패 랜덤 섞기", "category": CardHandRules.Category.SPECIAL, "target": Target.ALL, "timing": Timing.NEXT_DART, "effect": "hand_shuffle", "weight": 1.0, "art": "res://art/cards/card_hand_shuffle.webp", "big": "섞기", "text": "모두의 남은 손패를 섞어요. 각자 장수는 그대로예요."},
	{"id": "body_reward", "name": "몸으로 받기 보상", "category": CardHandRules.Category.SPECIAL, "target": Target.CASTER, "timing": Timing.ROUND, "effect": "body_reward", "weight": 1.0, "art": "res://art/cards/card_body_reward.webp", "big": "+30", "text": "사용한 뒤 다른 사람의 다트를 몸으로 받으면 +30점을 받아요."},
	{"id": "all_dizzy", "name": "전체 어지러움", "category": CardHandRules.Category.SPECIAL, "target": Target.ALL, "timing": Timing.ROUND, "effect": "all_dizzy", "weight": 1.0, "art": "res://art/cards/card_all_dizzy.webp", "big": "모두 빙글", "text": "사용한 나를 포함해 모두가 이번 라운드 동안 어지러워져요."},
	# ── 2026-11-21 새 카드 28장(사용자 13 + 추천 15). 손패는 종류 번호로 오가므로 반드시 맨 뒤에 붙인다. ──
	# 읽는 곳: 점수 = RoundRules.resolve_dart, 조준·몸·화면 = RoundRules.dart_modifiers 의 "mod" 이름,
	#          쓰는 순간 처리(차례 바꾸기·속박 같은 INSTANT) = game/match/match_card_actions.gd.
	# "mod": dart_modifiers 에 그대로 실리는 이름. "value" 한 값 또는 "values" 중 무작위 하나(Effect.value)가 실린다.
	# "aim": 사람 몸에 직접 닿아야 하는 카드(거리 · 벽을 본다, CardWorld.can_hit). 닿지 않으면 쓰이지 않고 손에 남는다(2026-12-19).
	# "live": F5 펍 경기 전용(사람 몸·목소리·차례가 필요하다). F6 단독 시연은 나눠 주지 않는다.
	# 연산
	{"id": "steal", "name": "가로채기", "category": CardHandRules.Category.OPERATION, "target": Target.OPPONENT, "timing": Timing.NEXT_DART, "effect": "steal", "live": true, "weight": 0.8, "art": "res://art/cards/card_steal.webp", "big": "뺏기", "text": "상대의 다음 다트 점수를 내가 가져와요. 나에게는 쓸 수 없어요."},
	{"id": "half", "name": "반띵", "category": CardHandRules.Category.OPERATION, "target": Target.OPPONENT, "timing": Timing.NEXT_DART, "effect": "half", "live": true, "weight": 1.0, "art": "res://art/cards/card_half.webp", "big": "½", "text": "상대의 다음 다트 점수를 반으로 나눠 절반을 내가 가져와요. 점수가 음수여도 반으로 나눠요(−9점이면 둘 다 −4.5). 나에게는 쓸 수 없어요."},
	{"id": "parity", "name": "홀짝", "category": CardHandRules.Category.OPERATION, "target": Target.SELF, "timing": Timing.NEXT_DART, "effect": "parity", "live": true, "weight": 1.0, "art": "res://art/cards/card_parity.webp", "big": "홀짝", "text": "홀 또는 짝을 골라요(Z·X). 다음 다트 점수가 맞으면 ×2, 틀리면 ÷2예요. 0점은 짝이에요.", "choice": "parity"},
	# 다트
	{"id": "repeat_spot", "name": "좌표 고정", "category": CardHandRules.Category.DART, "target": Target.SELF, "timing": Timing.NEXT_DART, "effect": "repeat_spot", "mod": "repeat", "live": true, "weight": 0.8, "art": "res://art/cards/card_repeat_spot.webp", "big": "고정", "text": "다음 다트가 이번 라운드에 마지막으로 꽂힌 자리로 똑같이 날아가요. 꽂힌 다트가 없으면 쓸 수 없어요."},
	{"id": "pierce", "name": "관통 다트", "category": CardHandRules.Category.DART, "target": Target.SELF, "timing": Timing.TURN, "effect": "pierce", "mod": "pierce", "live": true, "weight": 1.0, "art": "res://art/cards/card_pierce.webp", "big": "관통", "text": "차례 동안 던지는 다트가 모두 몸으로 막는 사람과 셔터를 뚫고 과녁에 꽂혀요."},
	{"id": "rubber", "name": "고무 다트", "category": CardHandRules.Category.DART, "target": Target.OPPONENT, "timing": Timing.NEXT_DART, "effect": "rubber", "mod": "rubber", "live": true, "weight": 1.0, "art": "res://art/cards/card_rubber.webp", "big": "통", "text": "다음 다트가 과녁에 맞고 한 번 튕겨 근처 무작위 자리에 꽂혀요."},
	{"id": "card_throw", "name": "카드 던지기", "category": CardHandRules.Category.DART, "target": Target.CASTER, "timing": Timing.INSTANT, "effect": "card_throw", "aim": true, "live": true, "weight": 1.0, "art": "res://art/cards/card_card_throw.webp", "big": "슝", "text": "겨눈 사람에게 카드를 바로 던져요. 맞은 사람은 살짝 뒤로 밀려나요. 가는 길의 병·잔은 깨져요."},
	# 과녁
	{"id": "board_zoom", "name": "과녁 크기 변화", "category": CardHandRules.Category.BOARD, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "board_zoom", "mod": "board_scale", "values": [0.5, 1.5], "value_names": ["과녁 작게", "과녁 크게"], "live": true, "weight": 1.0, "art": "res://art/cards/card_board_zoom.webp", "big": "줌", "text": "차례 동안 과녁이 무작위로 작아지거나(×0.5) 커져요(×1.5). 숫자·링도 같이 커져요."},
	{"id": "ring_wide", "name": "링 확장", "category": CardHandRules.Category.BOARD, "target": Target.SELF, "timing": Timing.TURN, "effect": "ring_wide", "mod": "ring_scale", "value": 2.5, "live": true, "weight": 1.0, "art": "res://art/cards/card_ring_wide.webp", "big": "링", "text": "차례 동안 트리플·더블 링이 2.5배 두꺼워져요."},
	{"id": "mine", "name": "지뢰 심기", "category": CardHandRules.Category.PHYSICAL, "target": Target.CASTER, "timing": Timing.INSTANT, "effect": "mine", "live": true, "weight": 0.8, "art": "res://art/cards/card_mine.webp", "big": "지뢰", "text": "바라보는 바닥에 지뢰를 심어요. 나를 포함해 누구든 밟으면 천장까지 날아가요. 점프하면 넘을 수 있어요. 바닥에 5개까지 깔려요."},
	# 물리
	{"id": "speed_up", "name": "이속 증가", "category": CardHandRules.Category.PHYSICAL, "target": Target.CASTER, "timing": Timing.ROUND, "effect": "speed_up", "mod": "move_scale", "value": 6.0, "live": true, "weight": 1.0, "art": "res://art/cards/card_speed_up.webp", "big": "빠름", "text": "이번 라운드 동안 이동 속도가 6배가 돼요. 얼음판처럼 미끄러져서 멈추기 어려워요."},
	{"id": "speed_down", "name": "이속 감소", "category": CardHandRules.Category.PHYSICAL, "target": Target.PICK, "timing": Timing.ROUND, "effect": "speed_down", "mod": "move_scale", "value": 0.2, "live": true, "weight": 1.0, "art": "res://art/cards/card_speed_down.webp", "big": "느림", "text": "이번 라운드 동안 이동 속도가 달팽이처럼 느려져요(평소의 5분의 1)."},
	{"id": "bind", "name": "속박", "category": CardHandRules.Category.PHYSICAL, "target": Target.CASTER, "timing": Timing.INSTANT, "effect": "bind", "aim": true, "live": true, "weight": 1.0, "art": "res://art/cards/card_bind.webp", "big": "속박", "text": "겨눈 사람에게 밧줄을 던져요. 팔다리가 묶여 2.5초 동안 못 움직여요."},
	{"id": "pull", "name": "끌어당기기", "category": CardHandRules.Category.PHYSICAL, "target": Target.CASTER, "timing": Timing.INSTANT, "effect": "pull", "aim": true, "live": true, "weight": 1.0, "art": "res://art/cards/card_pull.webp", "big": "당김", "text": "겨눈 사람에게 낚싯대를 휘둘러 내 앞으로 끌어당겨요. 앉아 있으면 일어나서 끌려와요."},
	{"id": "body_size", "name": "키 변화", "category": CardHandRules.Category.PHYSICAL, "target": Target.PICK, "timing": Timing.ROUND, "effect": "body_size", "mod": "body_scale", "values": [1.5, 0.5], "value_names": ["거인", "꼬마"], "live": true, "weight": 1.0, "art": "res://art/cards/card_body_size.webp", "big": "키", "text": "이번 라운드 동안 키가 무작위로 커지거나 작아져요(눈높이도 바뀌어요)."},
	{"id": "blackout", "name": "정전", "category": CardHandRules.Category.PHYSICAL, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "blackout", "mod": "blackout", "live": true, "weight": 1.0, "art": "res://art/cards/card_blackout.webp", "big": "정전", "text": "받는 즉시 차례가 끝날 때까지 펍 불이 꺼져요. 과녁 숫자와 점수가 사라지고, 사람과 다트머신은 흰 윤곽선만 보여요."},
	{"id": "hiccup", "name": "딸꾹질", "category": CardHandRules.Category.PHYSICAL, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "hiccup", "mod": "hiccup", "live": true, "weight": 1.0, "art": "res://art/cards/card_hiccup.webp", "big": "딸꾹", "text": "받는 즉시 차례가 끝날 때까지 딸꾹질로 조준이 위로 툭 튀어요. 박자대로 튀다가 가끔 한 박 빠르거나 느리게 튀어요."},
	{"id": "outbody", "name": "유체이탈", "category": CardHandRules.Category.PHYSICAL, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "outbody", "mod": "outbody", "live": true, "weight": 1.0, "art": "res://art/cards/card_outbody.webp", "big": "유체", "text": "받는 즉시 차례가 끝날 때까지 화면이 내 몸 뒤 위쪽(3인칭)에서 보여요. 조준점은 그대로 화면 가운데예요."},
	{"id": "telescope", "name": "망원경", "category": CardHandRules.Category.PHYSICAL, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "telescope", "mod": "telescope", "live": true, "weight": 1.0, "art": "res://art/cards/card_telescope.webp", "big": "망원", "text": "받는 즉시 차례가 끝날 때까지 크게 확대된 동그란 망원경 화면으로만 봐요. 시야가 천천히 흔들려요."},
	{"id": "oneshot", "name": "원샷", "category": CardHandRules.Category.PHYSICAL, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "oneshot", "mod": "oneshot", "live": true, "weight": 1.0, "art": "res://art/cards/card_oneshot.webp", "big": "원샷", "text": "독한 술을 원샷한 것처럼 받는 즉시 차례가 끝날 때까지 화면이 크게 출렁여요."},
	# 특수
	{"id": "swap_turn", "name": "차례 바꾸기", "category": CardHandRules.Category.SPECIAL, "target": Target.CASTER, "timing": Timing.INSTANT, "effect": "swap_turn", "live": true, "weight": 1.0, "art": "res://art/cards/card_swap_turn.webp", "big": "교대", "text": "아직 안 던진 사람을 겨누면 나와 차례를 바꿔요. 나에게 쓰면 지금 던지는 사람과(내 차례면 다음 사람과) 바꿔요."},
	{"id": "skip_turn", "name": "점프", "category": CardHandRules.Category.SPECIAL, "target": Target.CASTER, "timing": Timing.INSTANT, "effect": "skip_turn", "live": true, "weight": 1.0, "art": "res://art/cards/card_skip_turn.webp", "big": "점프", "text": "겨눈 사람의 다음 차례를 한 번 건너뛰어요."},
	{"id": "timer_cut", "name": "타이머 감소", "category": CardHandRules.Category.SPECIAL, "target": Target.OPPONENT, "timing": Timing.INSTANT, "effect": "timer_cut", "live": true, "weight": 1.0, "art": "res://art/cards/card_timer_cut.webp", "big": "½초", "text": "투척 시간이 절반이 돼요(최소 3초). 던지는 중이면 남은 시간이, 아니면 다음 차례 시간이 줄어요."},
	{"id": "voice_warp", "name": "목소리 변조", "category": CardHandRules.Category.SPECIAL, "target": Target.PICK, "timing": Timing.ROUND, "effect": "voice_warp", "mod": "voice_pitch", "values": [1.55, 0.68], "value_names": ["헬륨 목소리", "괴물 목소리"], "live": true, "weight": 1.0, "art": "res://art/cards/card_voice_warp.webp", "big": "변조", "text": "이번 라운드 동안 목소리가 헬륨(높게) 또는 괴물(낮게) 목소리가 돼요."},
	{"id": "voice_mute", "name": "강제 음소거", "category": CardHandRules.Category.SPECIAL, "target": Target.PICK, "timing": Timing.ROUND, "effect": "voice_mute", "mod": "mute", "live": true, "weight": 1.0, "art": "res://art/cards/card_voice_mute.webp", "big": "쉿", "text": "이번 라운드 동안 마이크가 꺼져요."},
	{"id": "pickpocket", "name": "소매치기", "category": CardHandRules.Category.SPECIAL, "target": Target.PICK, "timing": Timing.INSTANT, "effect": "pickpocket", "live": true, "weight": 1.0, "art": "res://art/cards/card_pickpocket.webp", "big": "슬쩍", "text": "겨눈 사람의 손패에서 무작위 한 장을 훔쳐 내 빈 칸에 넣어요. 내 손패가 7장 가득이면 쓸 수 없어요."},
	{"id": "big_head", "name": "왕머리", "category": CardHandRules.Category.SPECIAL, "target": Target.PICK, "timing": Timing.ROUND, "effect": "big_head", "mod": "head_scale", "value": 2.4, "pick_self": true, "live": true, "weight": 1.0, "art": "res://art/cards/card_big_head.webp", "big": "왕", "text": "이번 라운드 동안 머리가 2.4배로 커져요."},
	{"id": "random_card", "name": "랜덤 카드", "category": CardHandRules.Category.SPECIAL, "target": Target.CASTER, "timing": Timing.INSTANT, "effect": "random_card", "live": true, "weight": 1.0, "art": "res://art/cards/card_random_card.webp", "big": "?!", "text": "게임 안의 카드 중 지금 쓸 수 있는 무작위 한 장이 바로 발동해요."},
	# [2026-12-04 요청 ⑦] 태클: 조준 방향으로 몸을 날려 처음 부딪힌 사람을 넘어뜨린다(쓰러짐 = 래그돌 + 기절 PlayerView.FALL_SECONDS).
	# 던지는 사람도 쓸 수 있다(차례 제한 없음 — 투척선 앞을 몸으로 막는 사람을 치울 수 있다). 앉아 있으면 일어나며 몸을 날린다.
	# 카드 그림은 2026-12-21 에 게임 속 캐릭터 두 명으로 만들었다(그 전에는 글자만 있는 앞면이라 무슨 카드인지 알기 어려웠다).
	{"id": "tackle", "name": "태클", "category": CardHandRules.Category.PHYSICAL, "target": Target.CASTER, "timing": Timing.INSTANT, "effect": "tackle", "aim": true, "live": true, "weight": 1.0, "art": "res://art/cards/card_tackle.webp", "big": "태클", "text": "겨눈 사람에게 몸을 날려 태클해요(4.5m 안). 부딪힌 사람은 넘어져 3초 동안 기절해요."},
	# [2026-12-19 사용자 "추가할 카드" 4장] 받은 사람의 차례 동안 간다.
	#   수전증 = 조준점이 매 프레임 흔들린다(CardScreenEffects.aim_shake) · 민감도 = 마우스 5배(GameView) ·
	#   강제 발사 = 다트마다 3초 안에 안 던지면 손에서 터져 0점(MatchController._tick_fuse) · 전단지 = 닫아야 사라지는 창(ui/flyer_popups.gd).
	{"id": "caffeine", "name": "수전증 유발", "category": CardHandRules.Category.PHYSICAL, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "caffeine", "mod": "caffeine", "live": true, "weight": 1.0, "art": "res://art/cards/card_caffeine.webp", "big": "덜덜", "text": "받는 즉시 차례가 끝날 때까지 커피를 너무 마신 것처럼 조준점이 부들부들 떨려요. 마우스를 가만히 두어도 멈추지 않아요."},
	{"id": "dpi_boost", "name": "민감도 500%", "category": CardHandRules.Category.PHYSICAL, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "dpi_boost", "mod": "mouse_scale", "value": 5.0, "live": true, "weight": 1.0, "art": "res://art/cards/card_dpi_boost.webp", "big": "×5", "text": "받는 즉시 차례가 끝날 때까지 마우스 감도가 5배가 돼요. 살짝만 움직여도 조준점이 휙 날아가요."},
	{"id": "hot_potato", "name": "강제 발사 타이머", "category": CardHandRules.Category.PHYSICAL, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "hot_potato", "mod": "hot_potato", "live": true, "weight": 1.0, "art": "res://art/cards/card_hot_potato.webp", "big": "3초", "text": "차례 동안 다트마다 불붙은 다이너마이트가 달려요. 3초 안에 안 던지면 손에서 터져 그 다트는 0점이에요."},
	{"id": "flyers", "name": "전단지 도배", "category": CardHandRules.Category.PHYSICAL, "target": Target.OPPONENT, "timing": Timing.TURN, "effect": "flyers", "mod": "flyers", "live": true, "weight": 1.0, "art": "res://art/cards/card_flyers.webp", "big": "도배", "text": "화면에 전단지 6장이 붙어 과녁을 가려요. X 를 하나씩 눌러 떼거나 끌어서 치워야 해요."},
]

## 경기 HUD 카드 설명판의 한 줄 효과(2026-12-03 HUD 시안 "글은 기호와 한두 단어로"). 자세한 규칙은 위 "text".
## 없는 카드는 이름만 보인다(short_text).
const SHORT_TEXTS: Dictionary = {
	"random_math": "점수에 무작위 연산을 해요", "plus_10": "다음 점수가 +10 돼요", "times_2": "다음 점수가 ×2 돼요", "minus_20": "다음 점수가 −20 돼요",
	"times_0": "모든 카드 효과를 지워요", "special_dart": "여러 발이 한꺼번에 날아가요", "power_up": "다트가 덜 처져요",
	"heavy_dart": "다트가 아래로 떨어져요", "number_shuffle": "과녁 숫자가 섞여요", "cover": "셔터가 반쪽을 가려요",
	"drowsy": "눈이 감기고 조준이 흔들려요", "wind": "다트가 옆으로 밀려요", "board_spin": "과녁이 빙글빙글 돌아요",
	"board_split": "과녁이 조각으로 벌어져요", "dart_size": "다트가 커져요", "vertical_split": "과녁이 좌우로 갈라져요",
	"horizontal_split": "과녁이 위아래로 갈라져요", "board_move": "과녁이 왔다 갔다 해요", "score_random": "점수가 무작위로 바뀌어요",
	"score_lock": "구역 점수가 고정돼요", "sector_block": "고른 구역이 0점이 돼요", "board_ink": "숫자가 먹물에 가려져요",
	"dizzy": "화면이 기울고 흔들려요", "reverse": "조준이 반대로 움직여요", "precision": "점수를 +5 또는 −5 해요",
	"sector_bid": "지목 구역을 맞히면 +15점을 받아요", "double_or_nothing": "맞히면 2배, 못 맞히면 0점이에요", "retry": "차례를 한 번 더 해요",
	"hand_shuffle": "모두의 손패가 섞여요", "body_reward": "몸으로 받으면 +30점을 받아요", "all_dizzy": "모두 어지러워져요",
	"steal": "다음 점수를 가져와요", "half": "다음 점수의 절반을 가져와요", "parity": "홀짝을 맞히면 점수가 ×2 돼요",
	"repeat_spot": "지난 자리로 똑같이 날아가요", "pierce": "막는 사람을 뚫고 지나가요", "rubber": "과녁에서 튕겨 나가요",
	"card_throw": "카드를 던져 밀어내요", "board_zoom": "과녁이 작아지거나 커져요", "ring_wide": "배수 링이 넓어져요",
	"mine": "밟으면 천장까지 날아가요", "speed_up": "엄청 빨라지고 미끄러져요", "speed_down": "달팽이처럼 느려져요", "bind": "밧줄로 팔다리를 묶어요",
	"pull": "낚싯대로 끌어당겨요", "body_size": "키가 커지거나 작아져요", "blackout": "불이 꺼져요", "hiccup": "조준이 위로 튀어요",
	"outbody": "3인칭으로 보여요", "telescope": "망원경으로만 보여요", "oneshot": "화면이 출렁여요", "swap_turn": "차례를 바꿔요",
	"skip_turn": "다음 차례를 건너뛰어요", "timer_cut": "남은 시간이 절반이 돼요", "voice_warp": "목소리가 바뀌어요", "voice_mute": "마이크가 꺼져요",
	"pickpocket": "카드 한 장을 훔쳐요", "big_head": "머리가 커져요", "random_card": "무작위 카드가 발동해요",
	"tackle": "몸을 날려 넘어뜨려요", "caffeine": "조준점이 덜덜 떨려요", "dpi_boost": "마우스가 5배 빨라져요",
	"hot_potato": "3초 안에 안 던지면 터져요", "flyers": "전단지가 화면을 가려요",
}

## 카드 종류 번호 → 카드 정보(이름·분류·대상·시점·효과값).
static func card(type: int) -> Dictionary:
	return CARDS[type]


## 기다리는 사람이나 이미 던진 사람에게 써도 바로 켜지는가(AT_ONCE_EFFECTS).
static func starts_at_once(type: int) -> bool:
	return str(CARDS[type].effect) in AT_ONCE_EFFECTS


## 카드 설명판의 한 줄 효과(SHORT_TEXTS). 없으면 빈 글자.
static func short_text(type: int) -> String:
	return str(SHORT_TEXTS.get(str(CARDS[type].id), ""))


## 걸린 사람에게 좋은 카드인가(자기에게 거는 카드). HUD 효과 아이콘 고리 금색 = 좋음, 빨강 = 나쁨.
static func helps_target(type: int) -> bool:
	return int(CARDS[type].target) in [Target.SELF, Target.CASTER]


## 카드 종류 수.
static func count() -> int:
	return CARDS.size()


## 종류는 손패 규칙의 가중치로, 같은 종류 안에서는 카드 weight 로 고른다.
## F6 단독 시연(RoundRules.fill_deck)이 부른다 — "live"(펍 경기 전용) 카드는 뺀다. F5 는 RoomSettings.draw_card 를 쓴다.
static func random_type(random: RandomNumberGenerator) -> int:
	var category: int = CardHandRules.draw_category(random)
	var types: Array[int] = []
	var weights := PackedFloat32Array()
	for type in range(CARDS.size()):
		if is_available(type) and not is_live(type) and int(CARDS[type].category) == category:
			types.append(type)
			weights.append(float(CARDS[type].get("weight", 1.0)))
	return types[random.rand_weighted(weights)]


## 카드 id 글자 → 종류 번호(없으면 -1).
static func type_of(id: String) -> int:
	for type in range(CARDS.size()):
		if CARDS[type].id == id:
			return type
	return -1


## 카드 분류 이름(연산·다트·과녁·물리, game/cards/card_hand_rules.gd).
static func category_name(type: int) -> String:
	return CardHandRules.CATEGORY_NAMES[int(CARDS[type].category)]


## 카드 분류 색(카드 앞면·HUD 표시에 쓴다).
static func color(type: int) -> Color:
	return CATEGORY_COLORS[int(CARDS[type].category)]


## 카드 대상 설명 글(나 / 상대 1명 / 모두 / Tab 으로 고른 사람 · 무효 ×0 는 판 전체 카드 효과).
## 2026-11-28 사용자 요청 "대상 안내를 확실하게": F5 경기에서 '나에게'·방해 카드는 쓴 사람이 아니라 **지금 던지는 사람**에게 걸린다.
## (F6 단독 시연 화면 card_round_hud.gd 도 이 글을 쓴다 — 시연에서도 차례인 사람에게 거는 규칙은 같다.)
static func target_text(type: int) -> String:
	if bool(CARDS[type].get("aim", false)): return "대상: 조준점 방향의 첫 사람"
	if str(CARDS[type].effect) == "nullify": return "대상: 모두에게 걸린 카드 효과"
	match int(CARDS[type].target):
		Target.SELF: return "대상: 지금 던지는 사람(내 차례면 나)"
		Target.OPPONENT: return "대상: 지금 던지는 사람(내 차례에 쓰면 나)"
		Target.ALL: return "대상: 모든 플레이어"
		Target.CASTER: return "대상: 카드 사용자"
		Target.PICK: return "대상: Tab 으로 고른 사람" + ("(나도 가능)" if bool(CARDS[type].get("pick_self", false)) else "")
	return ""


## 손패에 놓는 순서: 같은 계열(연산 · 다트 · 과녁 · 피지컬 · 특수)끼리, 그 안에서 같은 카드끼리 나란히(2026-12-19).
static func hand_before(a: int, b: int) -> bool:
	var first: int = int(CARDS[a].category)
	var second: int = int(CARDS[b].category)
	return first < second if first != second else a < b


## [F5] 이 카드가 날아갈 수 있는 곳. 방장(MatchCards.MatchRules.valid_targets)과 화면(LoungeHud)이 같은 값을 읽는다.
static func reach(type: int) -> Reach:
	var effect: String = str(CARDS[type].effect)
	if effect in NO_TARGET_EFFECTS: return Reach.NONE
	if effect in NOT_ON_SELF_EFFECTS: return Reach.OTHERS
	return Reach.BOARD if int(CARDS[type].category) == CardHandRules.Category.BOARD else Reach.ANYONE


## 카드 효과 시점 설명 글(다음 다트 한 발 / 대상의 차례 동안).
static func timing_text(type: int) -> String:
	if str(CARDS[type].effect) == "retry": return "경기당 1회 · 추가 3발 차례"
	if int(CARDS[type].timing) == Timing.ROUND: return "이번 라운드 동안"
	if int(CARDS[type].timing) == Timing.INSTANT: return "쓰는 순간 한 번"
	return "다음 다트 한 발" if int(CARDS[type].timing) == Timing.NEXT_DART else "대상의 차례 동안"


## 쓰는 사람이 직접 겨누거나(속박·끌어당기기) 값을 골라야(정밀 조정·홀짝·구역 카드) 하는 카드인가. 지뢰는 바라보는 바닥에 심으므로 여기 든다.
## 개발자 모드는 이런 카드를 바로 쓰지 않고 손에 들려 준다 — 창을 닫고 직접 조준·선택한 뒤 클릭으로 쓴다(2026-11-29).
static func player_picks(type: int) -> bool:
	return bool(CARDS[type].get("aim", false)) or CARDS[type].has("choice") or str(CARDS[type].effect) == "mine"


## 펍 경기(F5) 전용 카드인가 — 사람 몸·목소리·차례 순서가 있어야 하는 카드(2026-11-21 새 카드).
static func is_live(type: int) -> bool:
	return bool(CARDS[type].get("live", false))


## 이전 카드 번호는 보존하되 삭제·미확정 카드는 지급하지 않는다.
static func is_available(type: int) -> bool:
	return type >= 0 and type < CARDS.size() and not bool(CARDS[type].get("legacy", false)) and bool(CARDS[type].get("available", true))


## 결과는 발사 순간에만 뽑는다. 앞서 꺼내 들었을 때는 공개하지 않는다.
static func special_offsets(random: RandomNumberGenerator) -> Array[Vector2]:
	var pattern: int = random.rand_weighted(PackedFloat32Array([0.3, 0.3, 0.3, 0.1]))
	match pattern:
		0: return [Vector2.ZERO, Vector2(-0.09, 0.03), Vector2(0.09, 0.03)]
		1: return [Vector2(-0.09, 0), Vector2(0.09, 0)]
		2: return [Vector2(0, -0.09), Vector2(0, 0.09)]
	return [Vector2.ZERO, Vector2(random.randf_range(-0.35, 0.35), random.randf_range(-0.35, 0.35))]
