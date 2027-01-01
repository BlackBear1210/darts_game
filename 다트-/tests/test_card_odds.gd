extends SceneTree
## 카드가 정한 비율대로 골고루 나오는가: 진짜 나눠 주기와 같은 추첨을 많이 해 보고 종류마다 세어 본다.
## 종류(연산 · 다트 · 과녁 · 피지컬 · 특수)의 비율은 CardHandRules.DRAW_WEIGHTS · 특수 확률이 정하고, 같은 종류 안에서는 카드 weight 만큼 나온다.
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const DRAWS: int = 40000


func _initialize() -> void:
	for preset: int in [0, 1]:
		_check(preset)
	print("PASS: every card comes up as often as its weight says")
	quit()


func _check(preset: int) -> void:
	var settings := RoomSettings.new()
	settings.apply_preset(preset)
	var random := RandomNumberGenerator.new()
	random.seed = 20270101 + preset
	var counts: Dictionary[int, int] = {}
	for i: int in DRAWS:
		var type: int = settings.draw_card(random)
		counts[type] = counts.get(type, 0) + 1
	var special: float = settings.special_chance / 100.0 if settings.special_cards else 0.0
	var wanted: Dictionary[int, float] = {}
	_share(wanted, settings.allowed_types(false), 1.0 - special)
	if special > 0.0: _share(wanted, settings.allowed_types(true), special)
	var worst: float = 0.0
	var rows: Array[Array] = []
	for type: int in wanted:
		var got: float = float(counts.get(type, 0)) / DRAWS
		# 우연히 벗어나는 크기(표준편차)의 5배까지.
		var slack: float = 5.0 * sqrt(wanted[type] * (1.0 - wanted[type]) / DRAWS)
		worst = maxf(worst, absf(got - wanted[type]) / wanted[type])
		rows.append([got, Catalog.card(type).id, int(Catalog.card(type).category)])
		if absf(got - wanted[type]) > slack:
			printerr("FAIL: %s 나온 비율 %.3f%% · 정한 비율 %.3f%%" % [Catalog.card(type).id, got * 100.0, wanted[type] * 100.0])
			quit(1)
			assert(false)
	assert(counts.size() == wanted.size(), "나오면 안 되는 카드가 나왔거나 안 나온 카드가 있다")
	rows.sort()
	print("preset %d: %d kinds, off by at most %.1f%%" % [preset, wanted.size(), worst * 100.0])
	for category: int in CardHandRules.CATEGORY_NAMES.size():
		var mine: Array = rows.filter(func(row: Array) -> bool: return row[2] == category)
		if mine.is_empty(): continue
		print("  category %d: %d kinds, one card %.2f%% ~ %.2f%% (%s ~ %s)" % [category, mine.size(), mine[0][0] * 100.0, mine[-1][0] * 100.0, mine[0][1], mine[-1][1]])


## types 가 나눠 갖는 몫: 종류 비율 × 그 종류 안에서의 카드 비율.
func _share(into: Dictionary[int, float], types: Array[int], part: float) -> void:
	var inside: Dictionary[int, float] = {}
	for type: int in types:
		var category: int = int(Catalog.card(type).category)
		inside[category] = inside.get(category, 0.0) + float(Catalog.card(type).get("weight", 1.0))
	var whole: float = 0.0
	for category: int in inside: whole += CardHandRules.DRAW_WEIGHTS[category]
	for type: int in types:
		var category: int = int(Catalog.card(type).category)
		into[type] = part * CardHandRules.DRAW_WEIGHTS[category] / whole * float(Catalog.card(type).get("weight", 1.0)) / inside[category]
