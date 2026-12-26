extends RefCounted
## 효과음마다의 규칙 한 표. 소리를 더하거나 바꿀 때 여기만 고친다(트는 일은 sfx.gd, 합성은 sfx_synth.gd).
##
## files = art/audio/pack/<이름>_1 … _N 녹음 개수(0 이면 합성음). 여러 개면 번갈아 틀어 기계처럼 똑같이 들리지 않는다.
## most  = 동시에 울릴 수 있는 수. 넘으면 가장 오래된 같은 소리를 끊고 새로 튼다.
## gap   = 같은 소리 사이 최소 간격(초). 이보다 빨리 또 부르면 새로 틀지 않는다(한 소리로 뭉쳐 들려 크기만 커진다).
## rank  = 자리가 모자랄 때 남길 순서. 3 꼭 들려야 함(내 차례 · 폭발) · 2 경기(다트 · 카드) · 1 소품 · 화면 · 0 잔소리(카드 나눔 · 동전)
##
## 녹음은 모두 CC0(출처는 docs/ASSET_REGISTER.md). 알맞은 녹음이 없던 것은 수식으로 만들어 같은 폴더에 넣었다.
##
## 1초 안팎의 짧은 소리는 wav, 긴 소리만 ogg 로 넣는다: ogg 는 틀 때마다 해독기를 준비하느라 1ms 가 걸리고
## wav 는 0.04ms 다(2026-12-21 실측). 여럿이 한꺼번에 던지면 이 차이가 끊김이 된다.
const PACK := "res://art/audio/pack/%s_%d"
const LOUD: int = 3
const GAME: int = 2
const DETAIL: int = 1
const SMALL: int = 0
const DEFAULT: Dictionary = {"files": 0, "most": 3, "gap": 0.04, "rank": GAME}
const RULES: Dictionary = {
	# 경기
	"thunk": {"files": 4, "most": 4, "gap": 0.03, "rank": GAME},
	"whoosh": {"files": 3, "most": 3, "gap": 0.04, "rank": GAME},
	"body": {"files": 3, "most": 3, "gap": 0.05, "rank": GAME},
	"boom": {"files": 2, "most": 2, "gap": 0.12, "rank": LOUD},
	"my_turn": {"files": 1, "most": 1, "gap": 0.5, "rank": LOUD},
	"high_score": {"files": 1, "most": 1, "gap": 0.3, "rank": GAME},
	"bust": {"files": 1, "most": 1, "gap": 0.5, "rank": GAME},
	"card_hit": {"files": 1, "most": 2, "gap": 0.08, "rank": GAME},
	"spell_draw": {"files": 1, "most": 2, "gap": 0.1, "rank": GAME},
	"spell_hit": {"files": 1, "most": 2, "gap": 0.1, "rank": GAME},
	"nullify": {"files": 0, "most": 1, "gap": 0.5, "rank": LOUD},
	"buzzer": {"files": 0, "most": 1, "gap": 0.3, "rank": LOUD},
	"tick": {"files": 0, "most": 2, "gap": 0.03, "rank": DETAIL},
	# 카드 · 토큰(한꺼번에 많이 난다)
	"riffle": {"files": 2, "most": 2, "gap": 0.1, "rank": DETAIL},
	"deal": {"files": 4, "most": 4, "gap": 0.03, "rank": SMALL},
	"coin": {"files": 0, "most": 4, "gap": 0.035, "rank": SMALL},
	"ding": {"files": 0, "most": 2, "gap": 0.06, "rank": DETAIL},
	# 라운지 소품
	"glass": {"files": 3, "most": 3, "gap": 0.05, "rank": DETAIL},
	"crack": {"files": 2, "most": 2, "gap": 0.05, "rank": DETAIL},
	"bounce": {"files": 0, "most": 3, "gap": 0.05, "rank": DETAIL},
	"pop": {"files": 0, "most": 3, "gap": 0.05, "rank": DETAIL},
	# 벌칙 · 축하(game/match/finale)
	"fin_pick": {"files": 1, "most": 1, "gap": 0.1, "rank": LOUD},
	"fin_laugh": {"files": 3, "most": 1, "gap": 0.8, "rank": DETAIL},
	"fin_squeak": {"files": 2, "most": 2, "gap": 0.05, "rank": GAME},
	"fin_bonk": {"files": 3, "most": 3, "gap": 0.04, "rank": LOUD},
	"fin_spring": {"files": 3, "most": 2, "gap": 0.06, "rank": GAME},
	"fin_pump": {"files": 1, "most": 2, "gap": 0.1, "rank": GAME},
	"fin_stretch": {"files": 1, "most": 1, "gap": 0.2, "rank": GAME},
	"fin_balloon": {"files": 1, "most": 1, "gap": 0.2, "rank": LOUD},
	"fin_raspberry": {"files": 1, "most": 1, "gap": 0.2, "rank": GAME},
	"fin_splat": {"files": 4, "most": 3, "gap": 0.05, "rank": GAME},
	"fin_fuse": {"files": 1, "most": 1, "gap": 0.3, "rank": DETAIL},
	"fin_cannon": {"files": 1, "most": 1, "gap": 0.3, "rank": LOUD},
	"fin_scream": {"files": 2, "most": 1, "gap": 0.3, "rank": GAME},
	"fin_cork": {"files": 2, "most": 3, "gap": 0.04, "rank": GAME},
	"fin_whistle": {"files": 1, "most": 1, "gap": 0.3, "rank": GAME},
	"fin_fall": {"files": 1, "most": 1, "gap": 0.2, "rank": GAME},
	"fin_clap": {"files": 2, "most": 2, "gap": 0.05, "rank": SMALL},
	"fin_cluck": {"files": 3, "most": 2, "gap": 0.08, "rank": GAME},
	"fin_chick": {"files": 2, "most": 2, "gap": 0.08, "rank": GAME},
	"fin_ufo": {"files": 1, "most": 1, "gap": 0.3, "rank": GAME},
	"fin_beam": {"files": 1, "most": 1, "gap": 0.3, "rank": GAME},
	"fin_applause": {"files": 1, "most": 1, "gap": 1.0, "rank": DETAIL},
	"fin_cheer": {"files": 1, "most": 1, "gap": 1.0, "rank": DETAIL},
	"fin_cloth": {"files": 1, "most": 1, "gap": 0.2, "rank": GAME},
	"fin_ta_da": {"files": 1, "most": 1, "gap": 0.3, "rank": GAME},
	"fin_shutter": {"files": 1, "most": 2, "gap": 0.05, "rank": SMALL},
	"fin_coo": {"files": 1, "most": 1, "gap": 0.3, "rank": GAME},
	"fin_boss": {"files": 1, "most": 1, "gap": 0.5, "rank": GAME},
	"fin_step": {"files": 2, "most": 2, "gap": 0.08, "rank": SMALL},
	"fin_hey": {"files": 3, "most": 3, "gap": 0.05, "rank": GAME},
	"fin_slip": {"files": 1, "most": 1, "gap": 0.2, "rank": GAME},
	"fin_shake": {"files": 1, "most": 1, "gap": 0.3, "rank": GAME},
	"fin_spray": {"files": 1, "most": 1, "gap": 0.3, "rank": GAME},
	"fin_grow": {"files": 1, "most": 2, "gap": 0.08, "rank": GAME},
	"fin_shrink": {"files": 1, "most": 1, "gap": 0.2, "rank": GAME},
	"fin_stomp": {"files": 2, "most": 2, "gap": 0.1, "rank": LOUD},
	"fin_whistle_tune": {"files": 1, "most": 1, "gap": 0.5, "rank": DETAIL},
	"fin_choir": {"files": 1, "most": 1, "gap": 0.5, "rank": GAME},
}


static func rule(kind: String) -> Dictionary:
	return RULES.get(kind, DEFAULT)


## 이 소리의 녹음 파일들. art/audio/<이름>.ogg 를 넣으면 그것만 쓴다(녹음을 바꿔 들어 볼 때 가장 쉬운 방법).
static func files(kind: String) -> Array[String]:
	var single: String = "res://art/audio/%s.ogg" % kind
	if ResourceLoader.exists(single):
		return [single]
	var result: Array[String] = []
	for index in range(int(rule(kind).files)):
		var path: String = PACK % [kind, index + 1]
		result.append(path + (".wav" if ResourceLoader.exists(path + ".wav") else ".ogg"))
	return result


## 미리 읽어 둘 녹음 전부(app/asset_warmup.gd).
static func all_files() -> Array[String]:
	var result: Array[String] = []
	for kind: String in RULES:
		result.append_array(files(kind))
	return result
