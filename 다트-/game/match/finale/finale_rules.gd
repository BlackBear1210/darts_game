extends RefCounted
## 경기 마무리(벌칙 · 축하)의 순수 규칙(2026-12-21). 화면도 네트워크도 모른다 — 방장 · 손님 · 시험이 같은 값을 쓴다.
##
## [승리 조건마다 정해지는 사람이 다르다]
##   라운드 최고점              → 모두 같은 횟수를 던졌다: 1등과 꼴찌가 둘 다 정해진다.
##   목표 점수 · 카운트다운     → 누가 먼저 닿으면 그 자리에서 끝난다. 남은 사람은 던진 횟수가 달라 꼴찌를 가리면 불공평하다
##                                → 1등만 정해진다: 나머지 전원이 함께 받는 벌칙(group)만 뽑는다.
##   목표 점수 · 카운트다운인데 아무도 못 닿고 라운드가 끝남 → 진짜 1등이 없다: 꼴찌 벌칙만 하고 축하는 없다.
##   꼴찌가 동점                → 자리 번호로 한 명을 고르지 않고 함께 받는다. 전원 동점이면 전원이 받는다.
##
## 단계: 뽑기(DRAW) → 벌칙(ACT) → 축하(CHEER) → 결과 화면. "과녁 묶기"만 다트 단계를 그대로 쓴다(MatchController._begin_punish).

const PieRules = preload("res://game/match/finale/pie_rules.gd")
const DRAW := "draw"
const ACT := "act"
const CHEER := "cheer"
const DRAW_SECONDS: float = 3.4
## 과녁 묶기: 연출이 아니라 실제로 다트를 던지는 벌칙이다.
const WHEEL := "wheel"
## 파이 던지기: 모두가 직접 던지고 피하는 벌칙이다. 심판은 pie_game.gd.
const PIE := "pie"

## 벌칙 표. seconds = 길이(초) · group = 여럿이 한꺼번에 받을 수 있는가 · throws = 모두가 직접 던지고 피하는가.
const PENALTIES: Dictionary = {
	"wheel": {"name": "과녁 묶기", "seconds": 0.0, "group": false},
	"hammer": {"name": "뿅망치", "seconds": 10.2, "group": true},
	"balloon": {"name": "풍선 인간", "seconds": 8.6, "group": false},
	"human_dart": {"name": "인간 다트", "seconds": 8.2, "group": false},
	"pie": {"name": "파이 던지기", "seconds": PieRules.SECONDS, "group": true, "throws": true},
	"chicken": {"name": "닭춤", "seconds": 8.6, "group": true},
	"ufo": {"name": "UFO 납치", "seconds": 8.8, "group": false},
	"statue": {"name": "꼴찌 동상", "seconds": 8.6, "group": true},
}
const CHEERS: Dictionary = {
	"boss": {"name": "형님 오셨습니까", "seconds": 7.4},
	"champagne": {"name": "샴페인 세례", "seconds": 7.0},
	"giant": {"name": "거인", "seconds": 7.6},
	"toss": {"name": "헹가래", "seconds": 8.0},
	"ascend": {"name": "승천", "seconds": 7.8},
}


## 누가 1등이고 누가 벌칙을 받는가. rows = MatchState.ranking() · goal = 목표에 닿아야 이기는 규칙인가 · reached = 누가 목표에 닿아 끝났는가.
static func outcome(rows: Array[Dictionary], goal: bool, reached: bool) -> Dictionary:
	var winners: Array[int] = []
	var losers: Array[int] = []
	if rows.size() < 2:
		return {"winners": winners, "losers": losers}
	if reached:
		winners.append((rows[0].player as MatchPlayer).peer_id)
		for index in range(1, rows.size()):
			losers.append((rows[index].player as MatchPlayer).peer_id)
		return {"winners": winners, "losers": losers}
	var last: int = int(rows[-1].rank)
	for row: Dictionary in rows:
		var id: int = (row.player as MatchPlayer).peer_id
		if int(row.rank) == last:
			losers.append(id)
		elif int(row.rank) == 1 and not goal:
			winners.append(id)
	return {"winners": winners, "losers": losers}


## 뽑을 수 있는 벌칙(여럿이 받을 때는 group 만). 바로 앞 경기에 나온 것(before)은 뺀다.
static func penalties_for(losers: int, before: String = "") -> Array[String]:
	var pool: Array[String] = []
	for id: String in PENALTIES:
		if (losers == 1 or bool(PENALTIES[id].group)) and id != before:
			pool.append(id)
	return pool


static func cheers_for(before: String = "") -> Array[String]:
	var pool: Array[String] = []
	for id: String in CHEERS:
		if id != before:
			pool.append(id)
	return pool


## 지금 단계의 길이(초).
static func seconds(finale: Dictionary) -> float:
	match str(finale.get("stage", "")):
		DRAW: return DRAW_SECONDS
		ACT: return float(PENALTIES.get(finale.get("act", ""), {}).get("seconds", 0.0))
		CHEER: return float(CHEERS.get(finale.get("cheer", ""), {}).get("seconds", 0.0))
	return 0.0


static func penalty_name(id: String) -> String:
	return str(PENALTIES.get(id, {}).get("name", ""))


static func cheer_name(id: String) -> String:
	return str(CHEERS.get(id, {}).get("name", ""))
