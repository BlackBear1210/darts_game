extends SceneTree
## 구역을 고르는 카드(2026-11-24 사용자 요청). 지뢰 심기는 바닥에 심는 카드로 바뀌어 여기서 빠졌다(2026-12-20, test_card_tuning).
## 팝업 그림은 눈으로 확인했고, 여기서는 규칙과 칸 번호 약속만 본다.

const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const SectorPicker = preload("res://ui/sector_picker.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_cards_with_choice()
	_picker_angles()
	_picker_open_close()
	print("PASS: 구역 고르기 카드")
	quit()


## 구역을 고르는 카드는 팝업을 띄우는 쪽이 "sector" 로 알아본다.
func _cards_with_choice() -> void:
	assert(not Catalog.card(Catalog.type_of("mine")).has("choice"), "지뢰 심기는 칸을 고르지 않는다(바닥에 심는다)")
	for id: String in ["sector_block", "double_or_nothing"]:
		assert(str(Catalog.card(Catalog.type_of(id)).get("choice", "")) == "sector", "%s 도 칸 카드" % id)
	# 홀짝·정밀 조정은 판이 필요 없다 — Z·X 로 고른다.
	for id: String in ["parity", "precision"]:
		assert(str(Catalog.card(Catalog.type_of(id)).get("choice", "")) != "sector", "%s 는 판 팝업이 아니다" % id)


## 팝업이 쓰는 칸 번호는 BoardLayout 과 같은 약속이다: 0번이 12시, 시계 방향.
## 화면 y 는 아래로 자라므로 팝업은 뒤집어서 넘긴다 — 그 규칙이 맞는지만 본다.
func _picker_angles() -> void:
	var cases: Array = [[Vector2(0, -1), 0], [Vector2(1, 0), 5], [Vector2(0, 1), 10], [Vector2(-1, 0), 15]]
	for case: Array in cases:
		var screen: Vector2 = case[0]
		var sector: int = BoardLayout.sector_at(Vector2(screen.x, -screen.y))
		assert(sector == int(case[1]), "화면 %s → %d번 칸이어야 한다(실제 %d)" % [str(screen), int(case[1]), sector])
	assert(SectorPicker.RADIUS > 0.0, "팝업 판 반지름")


## 팝업은 고르거나 닫은 뒤 다시 열리지 않아야 한다(2026-11-25 "닫히지도 않아").
func _picker_open_close() -> void:
	var card: int = 7
	var other: int = 9
	# 아무것도 안 띄운 상태에서 구역 카드를 꺼내 들면 띄운다.
	assert(SectorPicker.should_open(card, -1, -1), "처음 꺼내 들면 띄운다")
	# 띄워 둔 동안에는 다시 띄우지 않는다(매 프레임 묻는다).
	assert(not SectorPicker.should_open(card, card, -1), "이미 띄워 둔 카드")
	# 고르거나 닫은 뒤(opened 는 비고 done 에 적힌다) 다시 열리면 안 된다 — 이게 버그였다.
	assert(not SectorPicker.should_open(card, -1, card), "닫은 카드는 다시 안 띄운다")
	# 다른 구역 카드를 꺼내 들면 띄운다.
	assert(SectorPicker.should_open(other, -1, card), "다른 카드는 띄운다")
	# 구역 카드가 아니면 띄우지 않는다.
	assert(not SectorPicker.should_open(-1, -1, -1), "구역 카드가 아니면 안 띄운다")
