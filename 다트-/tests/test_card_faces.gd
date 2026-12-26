extends SceneTree
## 첫 화면에서 카드 소품을 미리 만들어도 카드 그림은 모두 나와야 한다(2026-12-25 사용자 "카드 그림이 색깔 직사각형으로 나온다").
## 미리 만들기가 굽기 전에 카드 뒷면을 부르면 임시 단색이 들어가는데, 굽기가 그것을 "다 구웠다"로 보고 그림 64장을 건너뛰었다.
const CardFaces = preload("res://game/card_round/cards/card_faces.gd")
const CardCatalog = preload("res://game/card_round/rules/card_catalog.gd")
const CardGear = preload("res://art/characters/card_gear.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := Node3D.new()
	root.add_child(host)
	await process_frame
	# 1) 첫 화면처럼 소품을 먼저 다 만든다. 이때 카드 뒷면은 임시 단색이다.
	var steps: int = 0
	while CardGear.prewarm_step(host):
		steps += 1
		assert(steps < 1000, "미리 만들기가 끝나지 않는다")
	var early: Texture2D = CardFaces.back()
	var early_face: Texture2D = CardFaces.face(0)
	assert(not CardFaces.is_baked(), "미리 만들기만으로는 구운 것이 아니다")

	# 2) 경기에 들어가 굽는다 → 그림이 있는 카드는 모두 그 그림이다.
	await CardFaces.bake(host)
	assert(CardFaces.is_baked(), "굽기가 끝났다")
	assert(CardFaces.back() != early and CardFaces.face(0) != early_face, "임시 단색은 진짜 그림으로 바뀐다")
	var drawn: int = 0
	for type in range(CardCatalog.count()):
		var art: String = CardCatalog.card(type).art
		if not art.is_empty():
			drawn += 1
			assert(CardFaces.face(type).resource_path == art, "%s 카드가 제 그림이 아니다" % CardCatalog.card(type).name)
	assert(drawn > 0, "그림이 있는 카드가 있다")

	# 3) 미리 만든 소품의 단색 뒷면이 경기까지 남지 않는다.
	assert((CardGear._card_face(-1) as StandardMaterial3D).albedo_texture == CardFaces.back(), "소품 카드도 구운 뒷면을 쓴다")

	# 4) 두 번째 굽기는 아무것도 새로 만들지 않는다.
	var back: Texture2D = CardFaces.back()
	await CardFaces.bake(host)
	assert(CardFaces.back() == back, "한 번만 굽는다")
	print("PASS: %d card pictures survive the title-screen prewarm" % drawn)
	quit()
