extends SceneTree
## 경기 상태 스냅샷 줄이기(2026-12-04 렉·핑 규칙 3·4): 기본값과 같은 카드 효과는 보내지 않고,
## 숫자 배치는 board_values 안에 있으니 따로 보내지 않는다. 보낸 것을 되살리면 값이 똑같아야 한다.
## 줄이기 전에는 사람 한 명이 2,244바이트(card_effects 만 1,188)였다 — 4인 경기 스냅샷 9.4KB.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 1) 기본값만 든 카드 효과는 통째로 빠진다.
	var plain: Dictionary = MatchPlayer.EFFECT_DEFAULTS.duplicate(true)
	assert(MatchPlayer.pack_effects(plain).is_empty(), "기본값뿐이면 아무것도 안 보낸다")

	# 2) 기본과 다른 항목만 실린다.
	var changed: Dictionary = plain.duplicate(true)
	changed["move_scale"] = 0.5
	changed["power"] = true
	var packed: Dictionary = MatchPlayer.pack_effects(changed)
	assert(packed.size() == 2 and packed.move_scale == 0.5 and packed.power, "바뀐 것만 보낸다: %s" % packed)

	# 3) 되살리면 빠진 항목이 기본값으로 돌아온다.
	var back: Dictionary = MatchPlayer.unpack_effects(packed)
	for key: String in changed:
		assert(back.has(key), "되살린 뒤에도 항목이 다 있다: %s" % key)
		assert(typeof(back[key]) == typeof(changed[key]) and back[key] == changed[key],
			"%s: %s → %s" % [key, changed[key], back[key]])

	# 4) 목록에 없는 새 항목은 그냥 보낸다(줄지 않을 뿐 값은 정확하다).
	var extra: Dictionary = {"새_효과": 7}
	assert(MatchPlayer.pack_effects(extra) == extra, "모르는 항목은 그대로 보낸다")

	# 5) 사람 한 명 왕복: 숫자 배치와 카드 효과가 그대로 살아난다.
	var player := MatchPlayer.new()
	player.peer_id = 7
	player.display_name = "테스터"
	player.seat = 1
	player.layout.numbers.assign([5, 20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12])
	player.card_effects = changed
	var wire: Dictionary = player.to_snapshot()
	assert(not wire.has("numbers"), "숫자 배치는 board_values 안에만 있다")
	var copy: MatchPlayer = MatchPlayer.from_snapshot(wire)
	assert(copy.layout.numbers == player.layout.numbers, "숫자 배치가 그대로 살아난다")
	assert(copy.card_effects.move_scale == 0.5 and copy.card_effects.power, "카드 효과가 그대로 살아난다")
	assert(float(copy.card_effects.body_scale) == 1.0, "빠진 항목은 기본값이다")

	# 6) 크기가 실제로 줄었다(기본값만 든 사람 기준).
	player.card_effects = plain
	var small: int = var_to_bytes(player.to_snapshot()).size()
	var old: Dictionary = player.to_snapshot()
	old["numbers"] = player.layout.numbers
	old["card_effects"] = plain
	assert(small < var_to_bytes(old).size() / 2, "절반 아래로 줄어든다: %d → %d" % [var_to_bytes(old).size(), small])
	print("PASS: match snapshot drops default card effects and the duplicate board numbers, and round-trips")
	quit()
