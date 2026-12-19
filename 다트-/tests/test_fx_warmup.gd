extends SceneTree
## 터지는 효과를 종류별로 미리 만들어 둔다(2026-12-20 사용자 "처음 쓸 때도 렉 안 걸리게").
## 효과를 처음 터뜨릴 때 그 종류의 재질·파편 모양을 그때 깎아서, 카드·다트·소품이 처음 터질 때마다 그 프레임이 멈췄다.
## 로딩 중에 한 프레임에 한 종류씩 만들었다 지워 캐시를 채운다.
const BurstFx = preload("res://art/fx/burst_fx.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := Node3D.new()
	root.add_child(host)
	await process_frame
	# 1) 종류 수만큼 돌고 멈춘다(끝없이 돌지 않는다).
	var steps: int = 0
	while BurstFx.prewarm_step(host):
		steps += 1
		assert(steps <= BurstFx.KINDS.size(), "미리 만들기가 끝나지 않는다")
	assert(steps == BurstFx.KINDS.size(), "종류 %d개를 모두 한 번씩 만든다(실제 %d)" % [BurstFx.KINDS.size(), steps])
	assert(not BurstFx.prewarm_step(host), "다 만든 뒤에는 할 일이 없다")

	# 2) 붙일 곳이 없으면 아무 일도 하지 않는다(터지지 않고 오류도 없다).
	BurstFx._warmed = 0
	assert(not BurstFx.prewarm_step(null), "붙일 곳이 없으면 건너뛴다")
	var loose := Node3D.new()  # 트리에 넣지 않은 노드
	assert(not BurstFx.prewarm_step(loose), "트리 밖 노드에는 만들지 않는다")
	loose.free()

	# 3) 미리 만든 것은 화면에 남지 않는다(그 프레임에 지운다).
	BurstFx._warmed = 0
	while BurstFx.prewarm_step(host):
		pass
	await process_frame
	await process_frame
	assert(host.get_child_count() == 0, "미리 만든 효과는 남지 않는다: %d개" % host.get_child_count())
	print("PASS: every burst effect kind is built once during loading and leaves nothing behind")
	quit()
