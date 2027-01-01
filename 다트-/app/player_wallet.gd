extends RefCounted
## 토큰 지갑(2026-11-23 사용자 요청). 경기 순위로 토큰을 얻고, 라커룸(꾸미기 방)에서 꾸미기 물건을 산다.
##
## [저장] 이 기계에 계정마다 따로 남는다(user://saves/<계정>/wallet.cfg · app/save_file.gd). 계정 서버는 이 값을 주고받지 않는다 —
## 토큰은 각자 화면에서 각자 계산한다. 방장이 보낸 순위·벌칙 맞은 횟수가 모두에게 같으므로 결과도 같다.
## [빚] 토큰은 음수가 될 수 있다(사용자 요청 "마이너스통장도 가능"). 다만 **살 때는 잔액이 값보다 많아야 한다**.

const PlayerOutfit = preload("res://art/characters/player_outfit.gd")
const SaveFile = preload("res://app/save_file.gd")
const SaveGuard = preload("res://app/save_guard.gd")
const FILE_NAME: String = "wallet.cfg"

## 순위 보상(1위부터). 꼴찌는 이 표를 쓰지 않고 벌칙에서 맞은 만큼 깎인다.
const REWARD_BY_RANK: Array[int] = [10, 5, 0]
## 벌칙 한 발의 토큰(2026-12-05 사용자 "머리 맞추면 토큰을 더 많이, 몸통은 적게").
## 맞힌 사람이 묶인 꼴찌에게서 이만큼 가져온다(꼴찌 −, 맞힌 사람 +). 예전에는 부위와 상관없이 꼴찌만 한 대에 −3 이었다.
const PUNISH_HEAD: int = 5
const PUNISH_BODY: int = 2

## 꾸미기 물건 값. 칸 키 → 번호별 값(art/characters/player_outfit.gd SLOTS 와 같은 순서).
## 번호 0("없음" 또는 기본)은 늘 공짜다. 새 물건은 SLOTS 와 같이 **맨 뒤에** 붙인다.
const PRICES: Dictionary = {
	"hat": [0, 15, 10, 10, 30, 15, 60, 15, 20, 25, 20, 20, 35, 45, 40, 30, 40],
	"eyes": [0, 10, 20, 20, 20, 20, 25, 15, 30, 25],
	"mustache": [0, 10, 10, 25],
	"cigar": [0, 25],
	"watch": [0, 40, 25, 15],
	"shirt": [0, 5, 5, 5, 5, 5, 5, 8, 8, 8, 15, 20, 25, 30, 40, 40],
	"pants": [0, 10, 15],
	# 캐릭터 3안(2026-11-27)·헤어 부품(2026-11-28)은 지금 공짜(모두 0) — 값을 매기려면 0 자리에 값을 넣는다.
	"character": [0, 0, 0, 0],
	"hair": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
	# 꾸미기 소품(2026-11-30): 머리 장식 · 목 · 허리 · 등.
	"ears": [0, 20, 30, 10, 15, 10],
	"neck": [0, 15, 10, 40, 15, 10],
	"waist": [0, 25, 25, 25, 50, 15],
	"back": [0, 20, 45, 45, 30, 25, 40],
}

static var tokens: int = 0
## 산 물건("칸키:번호"). 번호 0 은 넣지 않는다.
static var owned: Array[String] = []
## 내 꾸미기 차림(2026-11-15 꾸미기 방). 다음 판에도 그대로 입고 들어간다. 값 검사는 art/characters/player_outfit.gd sanitize.
## 산 물건과 같은 파일에 둔다(2027-01-01): 설정 파일에 두면 같은 PC 의 다른 계정이 그 옷을 공짜로 받는다.
static var look: Dictionary = {}
## 튜토리얼을 끝냈거나 건너뛰었다. 게임을 처음 켠 계정에서만 저절로 시작한다(app/main.gd).
static var tutorial_done: bool = false
static var loaded: bool = false


static func load_saved() -> void:
	if loaded:
		return
	loaded = true
	var file: ConfigFile = SaveFile.read(SaveFile.account_path(FILE_NAME))
	if file == null and SaveFile.account == SaveFile.LOCAL:
		file = _read_old()
	if file != null:
		# 이 값이 없는 저장은 튜토리얼이 생기기 전부터 하던 사람의 것이다.
		tutorial_done = bool(file.get_value("progress", "tutorial_done", true))
		tokens = int(file.get_value("wallet", "tokens", 0))
		var saved: Variant = file.get_value("wallet", "owned", PackedStringArray())
		if saved is PackedStringArray or saved is Array:
			owned.assign(Array(saved))
		var saved_look: Variant = file.get_value("wallet", "look", {})
		if saved_look is Dictionary:
			look = saved_look
	# 공짜일 때 입은 차림은 값이 생긴 뒤에도 산 것으로 친다(저장된 차림을 빼앗지 않는다).
	for key: Variant in look:
		_mark_owned(str(key), int(look[key]))


## 저장 폴더를 고정하기 전(2027-01-01)의 지갑. 차림은 그때 설정 파일에 있었다. 둘 다 없으면 null.
static func _read_old() -> ConfigFile:
	var wallet: ConfigFile = SaveFile.read_old("player_wallet.cfg")
	var settings: ConfigFile = SaveFile.read_old("player_preferences.cfg")
	if settings != null:
		if wallet == null:
			wallet = ConfigFile.new()
		wallet.set_value("wallet", "look", settings.get_value("outfit", "look", {}))
	return wallet


## 시험(--script)에서는 쓰지 않는다 — 실제 지갑을 덮어쓰지 않게(app/save_guard.gd).
static func save() -> void:
	if not SaveGuard.can_write():
		return
	var file := ConfigFile.new()
	file.set_value("wallet", "tokens", tokens)
	file.set_value("wallet", "owned", PackedStringArray(owned))
	file.set_value("wallet", "look", look)
	file.set_value("progress", "tutorial_done", tutorial_done)
	SaveFile.write(file, SaveFile.account_path(FILE_NAME))


## 튜토리얼이 다음부터 저절로 뜨지 않게 적어 둔다.
static func finish_tutorial() -> void:
	if tutorial_done:
		return
	tutorial_done = true
	save()


## 칸의 이 번호가 얼마인가. 값표에 없는 칸·번호는 공짜로 본다(아트 쪽에 물건이 먼저 늘어나도 막히지 않게).
static func price(key: String, index: int) -> int:
	if index <= 0 or not PRICES.has(key):
		return 0
	var list: Array = PRICES[key]
	return int(list[index]) if index < list.size() else 0


## 이 물건을 쓸 수 있는가(공짜이거나 이미 샀다).
static func owns(key: String, index: int) -> bool:
	return price(key, index) <= 0 or _tag(key, index) in owned


## 산다. 토큰이 모자라면 아무것도 바꾸지 않고 false.
static func buy(key: String, index: int) -> bool:
	if owns(key, index):
		return true
	var cost: int = price(key, index)
	if tokens < cost:
		return false
	tokens -= cost
	_mark_owned(key, index)
	save()
	return true


## 벌칙 한 발이 옮기는 토큰 수. part = BoardVictim.part 결과("head" · "body" · "").
static func punish_tokens(part: String) -> int:
	if part == "head":
		return PUNISH_HEAD
	return PUNISH_BODY if part == "body" else 0


## 경기 한 판의 토큰 변화. rank 는 1부터, is_loser 는 벌칙에 묶인 꼴찌인가,
## punish_tokens 는 그 벌칙에서 오간 토큰(MatchPlayer.punish_tokens — 꼴찌는 맞은 만큼 음수, 맞힌 사람은 양수).
## 꼴찌는 순위 보상 대신 맞은 만큼만 깎인다(한 대도 안 맞으면 0). 나머지는 순위 보상 + 맞혀서 가져온 토큰.
static func match_reward(rank: int, is_loser: bool, punish_tokens: int) -> int:
	if is_loser:
		return mini(punish_tokens, 0)
	return REWARD_BY_RANK[clampi(rank - 1, 0, REWARD_BY_RANK.size() - 1)] + maxi(punish_tokens, 0)


static func grant(amount: int) -> void:
	tokens += amount
	save()


## 지금 차림에서 아직 사지 않은 물건을 "없음"(0)으로 되돌린다. 저장된 차림이 남의 기계에서 공짜로 입히지 않게.
static func clamp_look(look: Dictionary) -> Dictionary:
	var clean: Dictionary = PlayerOutfit.sanitize(look)
	for slot: Array in PlayerOutfit.SLOTS:
		var key: String = slot[0]
		if not owns(key, int(clean[key])):
			clean[key] = 0
	return clean


static func _tag(key: String, index: int) -> String:
	return "%s:%d" % [key, index]


static func _mark_owned(key: String, index: int) -> void:
	if index <= 0 or price(key, index) <= 0:
		return
	var tag: String = _tag(key, index)
	if tag not in owned:
		owned.append(tag)
