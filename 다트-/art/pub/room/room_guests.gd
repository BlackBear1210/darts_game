extends "res://art/pub/room/room_kit.gd"
## 구석 자리 · 둥근 탁자 · 재떨이 · 당구대.
## 디자인 담당 소유(2026-11-17 game_room_builder.gd 에서 나눔). 장면 안 묶음 = NpcCorner · PoolTable.
## 2026-11-21 사용자 요청: 카드 테이블 뒤 벽쪽 비스트로 테이블 2개 + 손님 4명을 지웠다(맵을 줄이기 전 정리).
## [2026-12-04 사용자 "돌아다니는 NPC 와 바 테이블 NPC 전부 지워"] 남은 손님 5명(구석 테이블 둘 · 바 끝 시가 하나 · 바 스툴 둘,
##   build_guests)과 손님 앞 랜덤 음식(art/pub/npc_table_food.gd)을 지웠다. 구석 탁자·의자·재떨이는 가구로 남긴다.

const RoomSeating = preload("res://art/pub/room/room_seating.gd")

# ─────────────────────────────── 구석 자리·당구대 ───────────────────────────────

## 도면의 "npc 자리": 둥근 비스트로 테이블(물레 받침) + 클럽 의자 2개. 충돌은 TableView.NPC_TABLE_BOX / NPC_STOOLS.
static func build_npc_corner(p: Node3D) -> void:
	var box: AABB = TableView.NPC_TABLE_BOX
	var center := box.get_center()
	var height: float = box.size.y
	var top_r: float = minf(box.size.x, box.size.z) / 2.0 - 0.03
	_round_table(p, "NpcTable", center, top_r, height)
	for i in range(TableView.NPC_STOOLS.size()):
		var chair_at: Vector3 = TableView.NPC_STOOLS[i]
		var away := Vector2(chair_at.x - center.x, chair_at.z - center.z).normalized()
		RoomSeating.club_chair(p, chair_at, _yaw(away), "NpcStool_%d" % (i + 1), _brass())


## 둥근 테이블(물레 받침 + 둥근 상판). 원점 = 테이블 가운데 바닥. 이름 + "Top" / "Stem" 이 상판·받침 노드 이름이다.
## NPC 구석 테이블(상판 반지름 0.72)을 기준 모양으로, 더 작은 테이블은 받침 폭을 같은 비율로 줄인다.
static func _round_table(p: Node3D, node_name: String, at: Vector3, top_r: float, height: float) -> Node3D:
	var table := Node3D.new()
	table.name = node_name
	table.position = Vector3(at.x, 0, at.z)
	p.add_child(table, true)
	var k: float = top_r / 0.72
	var top := RoundKit.rounded_profile(PackedVector2Array([Vector2(0, height - 0.06), Vector2(top_r - 0.05, height - 0.06), Vector2(top_r, height - 0.03),
		Vector2(top_r - 0.01, height), Vector2(0, height)]), 0.02, 4)
	RoundKit.lathe(table, node_name + "Top", top, Vector3.ZERO, _walnut(), 48)
	var stem := RoundKit.rounded_profile(PackedVector2Array([Vector2(0, 0), Vector2(0.4 * k, 0), Vector2(0.4 * k, 0.035), Vector2(0.18 * k, 0.1), Vector2(0.07, 0.25),
		Vector2(0.06, height - 0.2), Vector2(0.12 * k, height - 0.1), Vector2(0.3 * k, height - 0.065), Vector2(0, height - 0.06)]), 0.035 * minf(k, 1.0), 4)
	RoundKit.lathe(table, node_name + "Stem", stem, Vector3.ZERO, _walnut_dark(), 32)
	return table


## 재떨이(물레로 깎은 낮은 유리 그릇 + 재 한 줌). 바 끝 장식.
static func ashtray(p: Node3D, at: Vector3, node_name: String) -> void:
	var dish := RoundKit.rounded_profile(PackedVector2Array([Vector2(0, 0), Vector2(0.068, 0), Vector2(0.072, 0.014), Vector2(0.068, 0.03),
		Vector2(0.052, 0.032), Vector2(0.046, 0.012), Vector2(0, 0.012)]), 0.006, 2)
	RoundKit.lathe(p, node_name, dish, at, MeshKit.material("AshtrayGlass", "3d4441", 0.25), 22)
	var ash := MeshKit.mesh_node(p, node_name + "Ash", RoundKit.sphere_mesh(0.024, 10), at + Vector3(0.008, 0.012, -0.006), MeshKit.material("CigarAsh", "8f8b84"))
	ash.scale = Vector3(1.0, 0.35, 1.0)


## 도면의 당구대(요청서 P08 "곡면 모서리"). 충돌은 TableView.POOL_TABLE_BOX.
## 높이는 예전과 같다(펠트 윗면 = 높이 − 0.04, 쿠션 윗면 = 높이 + 0.04) — 공·큐대 소품 자리(LoungeWorld)가 이 높이에 맞춰져 있다.
static func build_pool_table(p: Node3D) -> void:
	var box: AABB = TableView.POOL_TABLE_BOX
	var height: float = box.size.y
	var table := Node3D.new()
	table.name = "PoolTable"
	table.position = Vector3(box.get_center().x, 0, box.get_center().z)
	p.add_child(table, true)
	var half := Vector2(box.size.x / 2.0, box.size.z / 2.0)
	var felt := RoundKit.clay("PoolFelt", "1f6b4a", 0.95)
	MeshKit.rounded_box(table, "PoolBody", Vector3(box.size.x - 0.06, 0.3, box.size.z - 0.06), Vector3(0, height - 0.21, 0), _walnut(), 0.08)
	MeshKit.rounded_box(table, "PoolBed", Vector3(box.size.x - 0.2, 0.04, box.size.z - 0.2), Vector3(0, height - 0.06, 0), felt, 0.015)
	# 쿠션(네 변 레일): 둥근 월넛 띠 + 안쪽 펠트 쿠션.
	for sx: float in [-1.0, 1.0]:
		MeshKit.rounded_box(table, "PoolRail", Vector3(0.13, 0.11, box.size.z), Vector3(sx * (half.x - 0.065), height - 0.015, 0), _walnut(), 0.04)
		MeshKit.rounded_box(table, "PoolCushion", Vector3(0.04, 0.05, box.size.z - 0.26), Vector3(sx * (half.x - 0.14), height - 0.025, 0), felt, 0.018)
	for sz: float in [-1.0, 1.0]:
		MeshKit.rounded_box(table, "PoolRail", Vector3(box.size.x, 0.11, 0.13), Vector3(0, height - 0.015, sz * (half.y - 0.065)), _walnut(), 0.04)
		MeshKit.rounded_box(table, "PoolCushion", Vector3(box.size.x - 0.26, 0.05, 0.04), Vector3(0, height - 0.025, sz * (half.y - 0.14)), felt, 0.018)
	var pocket := PackedVector2Array([Vector2(0, 0), Vector2(0.075, 0), Vector2(0.075, 0), Vector2(0.075, 0.012), Vector2(0.075, 0.012), Vector2(0, 0.012)])
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 0.0, 1.0]:
			RoundKit.lathe(table, "PoolPocket", pocket, Vector3(sx * (half.x - 0.08), height + 0.035, sz * (half.y - 0.08)), PubParts.dark(), 20)
	# 다리 넷: 물레로 깎은 굵은 다리(아래가 부풀었다가 좁아짐) + 놋쇠 발.
	var leg := RoundKit.rounded_profile(PackedVector2Array([Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, 0.05), Vector2(0.075, 0.08), Vector2(0.12, 0.2),
		Vector2(0.085, 0.34), Vector2(0.1, height - 0.32), Vector2(0, height - 0.32)]), 0.03, 4)
	var foot := PackedVector2Array([Vector2(0, 0), Vector2(0.105, 0), Vector2(0.105, 0), Vector2(0.105, 0.05), Vector2(0.105, 0.05), Vector2(0, 0.05)])
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var at := Vector3(sx * (half.x - 0.2), 0, sz * (half.y - 0.25))
			RoundKit.lathe(table, "PoolLeg", leg, at, _walnut_dark(), 24)
			RoundKit.lathe(table, "PoolFoot", foot, at, _brass(), 24)
	# 공 몇 개와 큐대(세워 놓음).
	var balls := [[Vector2(-0.2, -0.5), "f0e6cf"], [Vector2(0.1, 0.4), "cf594f"], [Vector2(0.25, 0.62), "e4c45a"]]
	for i in range(balls.size()):
		var spot: Vector2 = balls[i][0]
		MeshKit.mesh_node(table, "PoolBall_%d" % (i + 1), RoundKit.sphere_mesh(0.055, 18), Vector3(spot.x, height - 0.04 + 0.055, spot.y), RoundKit.clay("PoolBall_" + str(i), balls[i][1], 0.3))
	RoundKit.rod(table, "PoolCue", Vector3(half.x + 0.1, 0.02, -half.y + 0.2), Vector3(half.x + 0.3, 1.45, -half.y + 0.1), 0.017, _walnut(), 0.008, 10)
