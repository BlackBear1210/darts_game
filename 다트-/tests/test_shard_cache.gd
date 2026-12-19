extends SceneTree
## 유리 파편 묶음을 미리 깎아 두고 돌려 쓴다(2026-12-19 사용자 "병 집어서 던지면 순간 프레임이 확 떨어진다").
## 깰 때마다 조각 50여 개를 새로 깎던 것이 원인이었다 — 처음 한 번 41ms, 그 뒤로도 매번 4~9ms(실측).
const GlassShards = preload("res://art/fx/glass_shards.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 1) 미리 깎기: LAYOUTS 벌을 채우면 더 할 일이 없다.
	var steps: int = 0
	while GlassShards.prewarm_step():
		steps += 1
		assert(steps <= GlassShards.LAYOUTS, "미리 깎기가 끝나지 않는다")
	assert(GlassShards._layouts.size() == GlassShards.LAYOUTS, "묶음 %d벌을 미리 깎는다" % GlassShards.LAYOUTS)

	# 2) 깰 때는 미리 깎아 둔 것을 그대로 돌려 쓴다(새로 깎지 않는다).
	var rng := RandomNumberGenerator.new()
	rng.seed = 1219
	var first: Array[Dictionary] = GlassShards.pieces(rng)
	assert(not first.is_empty(), "조각이 나와야 한다")
	assert(GlassShards._layouts.has(first), "미리 깎아 둔 묶음 가운데 하나다")
	for round_index in range(20):
		var again: Array[Dictionary] = GlassShards.pieces(rng)
		assert(GlassShards._layouts.has(again), "항상 미리 깎아 둔 것을 쓴다")
	assert(GlassShards._layouts.size() == GlassShards.LAYOUTS, "쓰는 동안 묶음이 늘지 않는다")

	# 3) 조각 하나하나는 BurstFx 가 읽는 항목을 다 갖고 있다.
	for shard: Dictionary in first:
		for key: String in ["mesh", "origin", "basis", "lie", "lift", "kind"]:
			assert(shard.has(key), "조각에 %s 가 있어야 한다" % key)
		assert(shard.mesh is Mesh, "조각 모양이 메시다")
		assert(str(shard.kind) in ["glass", "paper", "cap"], "조각 종류: %s" % shard.kind)

	# 4) 묶음끼리는 모양이 다르다(한 벌만 쓰면 매번 똑같아 보인다).
	if GlassShards.LAYOUTS >= 2:
		assert(GlassShards._layouts[0] != GlassShards._layouts[1], "묶음마다 조각 배치가 다르다")
	print("PASS: glass shards are carved once up front and reused, so breaking a bottle builds no new meshes")
	quit()
