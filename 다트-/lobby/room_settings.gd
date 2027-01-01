class_name RoomSettings
extends Resource
## 방장이 정하는 공개 규칙. 비밀번호·개발자 권한은 이 스냅샷에 넣지 않는다.

const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const PRESETS: Array[String] = ["캐주얼 · 함께 배우기", "파티 · 변수가 가득", "클래식 · 다트에 집중"]
## [2026-12-04 요청 ⑧ 베타 잠금] 베타 테스트(지인 배포) 동안 고를 수 없게 막는 놀이 방식·맵 번호.
## - 클래식(카드 없는 정통 다트, PRESETS 2): 회의에서 "넣어 둘 필요가 없다"로 정리.
## - 네온 오락실(theme_id 1): 펍 맵을 먼저 완성해야 다음 작업이 가능해 잠근다.
## 화면(방 만들기 카드 · 방장 모니터 설정)은 잠긴 칸 위에 글자를 흐리게 하고 "잠김"을 적어 고르지 못하게 하며(ui/sign_parts.gd choice 의 locked),
## 방장 설정 변경(NetworkSession)·방 만들기 버튼도 apply_beta_lock 으로 한 번 더 막는다.
## 풀 때는 아래 두 배열을 비우면 된다(코드로 직접 연 시험 방 — test_arcade 등 — 은 막지 않는다).
const LOCKED_PRESETS: Array[int] = [2]
const LOCKED_THEMES: Array[int] = [1]
const DESCRIPTIONS: Array[String] = [
	"일반 카드로 가볍게 놀아요. 음주와 취기 연출은 꺼져 있어요.",
	"펍에서 모든 카드와 소품으로 서로 방해해요. 취기는 약하게 시작하며 조절할 수 있어요.",
	"카드 없이 다트 실력을 겨뤄요. 정해진 라운드의 누적 점수로 승부해요."]
## 승리 조건 이름(번호 = win_mode). 방 만들기 카드 · 방장 모니터 설정 · 라운지 방 정보가 같은 이름을 쓴다.
## [2026-12-09 사용자] "방에 들어가서야 승리 조건을 알게 된다 · 여러 승리 조건이 있다는 걸 처음부터 보여 주자" → 방 만들기에서 고른다.
const WIN_NAMES: Array[String] = ["라운드 최고점", "목표 점수 먼저", "카운트다운 0"]

@export var social_lobby: bool = false
@export var solo: bool = false
## 튜토리얼 방(game/tutorial/tutorial.gd): 혼자 하는 방에서만 켜진다. 차례 · 카드 · 시간을 튜토리얼이 정한다.
@export var tutorial: bool = false
@export var capacity: int = 4
@export var bot_count: int = 0
@export var room_name: String = "우리들의 DARTY"
@export var private_room: bool = false
@export var theme_id: int = 1
@export var preset: int = 0
@export var win_mode: int = 0 # 0 누적, 1 목표 도달, 2 카운트다운
@export var target_score: int = 300
@export var rounds: int = 5
## 한 사람 다트 차례 제한시간(초). 2026-11-25 사용자 요청으로 30 → 60.
@export var dart_seconds: float = 60.0
@export var cards_enabled: bool = true
@export var special_cards: bool = false
@export var special_chance: float = 12.5
@export var alcohol: bool = false
@export var intoxication: float = 0.0
@export var drink_on_deal: bool = false
@export var props_enabled: bool = true
## (2026-11-29 "손님 NPC 장난" 설정 npc_mischief 는 2026-12-04 손님 NPC 를 모두 지우며 같이 지웠다. 옛 저장값은 FIELDS 에 없어 무시된다.)
## 경기가 끝나면 꼴찌를 과녁판에 묶고 나머지가 던지는 벌칙(2026-11-23). 끄면 바로 결과 화면으로 간다.
@export var punishment: bool = true
@export var hit_stun: float = 1.0
@export var miss_cooldown: float = 2.0
@export var card_weights: Dictionary = {}
@export var disabled_cards: Array[String] = []

const FIELDS: Array[String] = ["social_lobby", "solo", "tutorial", "capacity", "bot_count", "room_name", "private_room", "theme_id", "preset", "win_mode", "target_score", "rounds", "dart_seconds", "cards_enabled", "special_cards", "special_chance", "alcohol", "intoxication", "drink_on_deal", "props_enabled", "punishment", "hit_stun", "miss_cooldown", "card_weights", "disabled_cards"]

func _init() -> void:
	for entry: Dictionary in Catalog.CARDS: card_weights[str(entry.id)] = 1.0

## 튜토리얼 방: 펍에서 봇 1명과. 술과 벌칙은 배울 것이 아니라 끈다.
static func tutorial_room() -> RoomSettings:
	var room := RoomSettings.new()
	room.apply_preset(1)
	room.social_lobby = true
	room.solo = true
	room.tutorial = true
	room.capacity = 2
	room.bot_count = 1
	room.room_name = "튜토리얼"
	room.alcohol = false
	room.punishment = false
	room.sanitize()
	return room


func apply_preset(index: int) -> void:
	preset = clampi(index, 0, 2)
	# 잠긴 프리셋은 고를 수 없다 → 첫 번째 열린 프리셋으로.
	if preset_locked(preset): preset = _first_open(PRESETS.size(), LOCKED_PRESETS)
	theme_id = 0 if preset == 1 else 1
	# (캐주얼은 원래 네온 오락실이었다 — 오락실이 잠겨 있으면 펍으로.)
	if theme_locked(theme_id): theme_id = _first_open(2, LOCKED_THEMES)
	cards_enabled = preset != 2
	special_cards = preset == 1
	alcohol = preset == 1
	intoxication = 1.0 if alcohol else 0.0
	drink_on_deal = alcohol
	win_mode = 0
	rounds = 5
	card_weights.clear()
	disabled_cards.clear()

## 승리 조건 설명 한 줄(방 만들기 카드). 목표 점수·카운트다운도 최대 라운드가 끝나면 그때 순위로 끝난다(match_controller).
func win_detail(mode: int) -> String:
	match mode:
		1:
			return "%d점에 먼저 닿는 사람이 그 자리에서 이겨요." % target_score
		2:
			return "%d점에서 깎아 내려 딱 0점을 먼저 맞히면 승리. 0 아래로 넘치면 버스트!" % target_score
	return "%d라운드가 끝났을 때 점수가 가장 높은 사람이 이겨요." % rounds


## 지금 승리 조건을 짧게(라운지 방 정보 줄). 예: "5라운드 최고점" · "300점 먼저 · 최대 5라운드".
func win_summary() -> String:
	match win_mode:
		1:
			return "%d점 먼저 · 최대 %d라운드" % [target_score, rounds]
		2:
			return "%d → 0 딱 맞히기 · 최대 %d라운드" % [target_score, rounds]
	return "%d라운드 최고점" % rounds


## [요청 ⑧] 이 놀이 방식(프리셋 번호)이 베타 잠금인가.
static func preset_locked(index: int) -> bool:
	return index in LOCKED_PRESETS


## [요청 ⑧] 이 맵(theme_id)이 베타 잠금인가.
static func theme_locked(index: int) -> bool:
	return index in LOCKED_THEMES


static func _first_open(count: int, locked: Array[int]) -> int:
	for index in range(count):
		if index not in locked: return index
	return 0


## [요청 ⑧] 사람이 고른 설정에서 잠긴 프리셋·맵을 걷어낸다(방 만들기 버튼 · 방장 설정 변경이 부른다).
## 잠긴 프리셋이면 열린 프리셋의 규칙으로 바꾸고, 잠긴 맵이면 첫 번째 열린 맵(펍)으로 옮긴다.
func apply_beta_lock() -> void:
	if preset_locked(preset): apply_preset(preset)
	if theme_locked(theme_id): theme_id = _first_open(2, LOCKED_THEMES)


func sanitize() -> void:
	tutorial = tutorial and solo
	capacity = clampi(capacity, 1 if solo else 2, 4)
	bot_count = clampi(bot_count, 0, capacity - 1) if solo else 0
	room_name = room_name.strip_escapes().strip_edges().left(32)
	if room_name.is_empty(): room_name = "우리들의 DARTY"
	theme_id = clampi(theme_id, 0, 1)
	preset = clampi(preset, 0, 2)
	win_mode = clampi(win_mode, 0, 2)
	target_score = clampi(target_score, 50, 1000)
	rounds = clampi(rounds, 1, 20)
	dart_seconds = clampf(dart_seconds, 5, 120) if is_finite(dart_seconds) else 60.0
	special_chance = clampf(special_chance, 0, 100) if is_finite(special_chance) else 12.5
	intoxication = clampf(intoxication, 0, 3) if alcohol and is_finite(intoxication) else 0.0
	drink_on_deal = drink_on_deal and alcohol
	hit_stun = clampf(hit_stun, 0, 3) if is_finite(hit_stun) else 1.0
	miss_cooldown = clampf(miss_cooldown, 0.5, 10) if is_finite(miss_cooldown) else 2.0
	var weights: Dictionary = {}
	var disabled: Array[String] = []
	for entry: Dictionary in Catalog.CARDS:
		var id: String = entry.id
		var raw: Variant = card_weights.get(id, 1.0)
		var value: float = float(raw) if raw is float or raw is int else 1.0
		weights[id] = clampf(value, 0.01, 100) if is_finite(value) else 1.0
		if disabled_cards.has(id): disabled.append(id)
	card_weights = weights
	disabled_cards = disabled
	# 모든 카드를 제거해도 무한 추첨이 생기지 않도록 카드를 끈다.
	if allowed_types(false).is_empty() and (not special_cards or allowed_types(true).is_empty()): cards_enabled = false

func allowed_types(special: bool) -> Array[int]:
	var result: Array[int] = []
	for index in range(Catalog.count()):
		var entry: Dictionary = Catalog.card(index)
		if disabled_cards.has(str(entry.id)) or not Catalog.is_available(index): continue
		if (int(entry.category) == CardHandRules.Category.SPECIAL) == special: result.append(index)
	return result

## exclude = 이번에는 뽑지 않을 카드(손패에 이미 같은 카드가 CardHandRules.SAME_CARD_LIMIT 장인 것, 2026-11-29).
## 빼고 나면 고를 카드가 없을 때(방장이 카드를 거의 다 끈 방)만 빼지 않고 뽑는다.
func draw_card(random: RandomNumberGenerator, exclude: Array[int] = []) -> int:
	var special: bool = special_cards and random.randf() * 100.0 < special_chance
	var types: Array[int] = _without(allowed_types(special), exclude)
	if types.is_empty(): types = _without(allowed_types(false), exclude)
	if types.is_empty() and special_cards: types = _without(allowed_types(true), exclude)
	if types.is_empty(): types = allowed_types(false)
	if types.is_empty() and special_cards: types = allowed_types(true)
	if types.is_empty(): return -1
	var weights := PackedFloat32Array()
	var totals: Dictionary = {}
	for type in types:
		var entry: Dictionary = Catalog.card(type)
		var weight: float = float(entry.get("weight", 1.0)) * float(card_weights.get(str(entry.id), 1.0))
		totals[int(entry.category)] = float(totals.get(int(entry.category), 0)) + weight
	for type in types:
		var entry: Dictionary = Catalog.card(type)
		var category: int = int(entry.category)
		var weight: float = float(entry.get("weight", 1.0)) * float(card_weights.get(str(entry.id), 1.0))
		weights.append(weight / float(totals[category]) * CardHandRules.DRAW_WEIGHTS[category])

	return types[random.rand_weighted(weights)]

static func _without(types: Array[int], exclude: Array[int]) -> Array[int]:
	return types.filter(func(type: int) -> bool: return type not in exclude)


func to_snapshot() -> Dictionary:
	var data: Dictionary = {}
	for key in FIELDS: data[key] = get(key)
	return data.duplicate(true)

static func from_snapshot(data: Dictionary) -> RoomSettings:
	var settings := RoomSettings.new()
	for key in FIELDS:
		if not data.has(key): continue
		if key == "disabled_cards":
			if data[key] is Array:
				for item in data[key].slice(0, Catalog.count()):
					if item is String: settings.disabled_cards.append(item)
		elif (settings.get(key) is int or settings.get(key) is float) and (data[key] is int or data[key] is float):
			if is_finite(float(data[key])):
				settings.set(key, int(data[key]) if settings.get(key) is int else float(data[key]))
		elif typeof(data[key]) == typeof(settings.get(key)):
			settings.set(key, data[key])
	settings.sanitize()
	return settings
