extends SceneTree
## [2026-12-18] 꺼내 든 카드 → 대상 유도선(ui/card_guide_line.gd — 시안 A 고친 판 · 크림 흰색).
##   godot --headless --path . --script res://tests/test_card_guide.gd
## 확인: 선은 카드 윗변 안쪽에서 시작해 앞면 밖부터만 그린다(카드 뒤에서 나옴) · 위로 휜다 · 세로로 오르면 화면 안쪽으로 휜다 ·
##       점선이 흐른다 · 화면 밖 대상은 가장자리에서 멈춘다 · 대상이 바뀌면 선 끝이 미끄러진다 · 대상이 없거나 충전 중이면 옅어져 사라진다.

const CardGuide = preload("res://ui/card_guide_line.gd")

## 1920×1080 에서 꺼내 든 카드 앞면(실제 게임 촬영 자리와 비슷하게).
const QUAD := [Vector2(48, 716), Vector2(246, 716), Vector2(238, 1030), Vector2(36, 1030)]


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, message: String) -> void:
	if not value:
		printerr("FAIL: ", message)
		quit(1)
		assert(value, message)


func _run() -> void:
	var quad := PackedVector2Array(QUAD)
	var start: Vector2 = CardGuide.start_point(quad)
	check(Geometry2D.is_point_in_polygon(start, quad) and start.y > 716.0 and start.y < 800.0, "시작점은 카드 윗변 바로 안쪽 %s" % start)

	# 1) 투척선의 상대(화면 가운데 조금 위): 위로 휘고, 앞면 밖부터만 그린다.
	var end := Vector2(922, 452)
	var points: PackedVector2Array = CardGuide.curve_points(start, end)
	check(points[0].is_equal_approx(start) and points[points.size() - 1].is_equal_approx(end), "곡선 양 끝")
	var lowest_y: float = INF
	for point in points: lowest_y = minf(lowest_y, point.y)
	check(lowest_y < end.y - 30.0, "곡선이 위로 휜다(가장 높은 곳 %.0f)" % lowest_y)
	var exit: float = CardGuide.exit_length(points, quad)
	check(exit > 0.0, "카드 앞면 안쪽은 잘린다")
	var segments := PackedVector2Array()
	CardGuide.add_dashes(points, exit, 0.0, 14.0, 10.0, segments)
	check(segments.size() >= 40, "점선 조각이 충분하다(%d)" % (segments.size() / 2))
	check(segments[0].y <= 716.5 and segments[0].y > 716.0 - 24.0, "첫 점은 카드 윗변에서 한 무늬 안에 나온다 %s" % segments[0])
	for point in segments:
		check(not Geometry2D.is_point_in_polygon(point + Vector2(0, -0.01), quad) or point.y <= 716.5, "카드 앞면 위에는 점선이 없다 %s" % point)
	var drawn: float = 0.0
	for index in range(0, segments.size(), 2): drawn += segments[index].distance_to(segments[index + 1])
	var total: float = 0.0
	for index in range(1, points.size()): total += points[index - 1].distance_to(points[index])
	var ratio: float = drawn / (total - exit)
	check(ratio > 0.5 and ratio < 0.68, "점과 빈칸 비율 14:10 (%.2f)" % ratio)

	# 2) 흐름: 무늬가 밀리면 첫 점 자리가 바뀐다.
	var moved := PackedVector2Array()
	CardGuide.add_dashes(points, exit, 7.0, 14.0, 10.0, moved)
	check(not moved[1].is_equal_approx(segments[1]), "점선이 흐른다")

	# 3) 나(왼쪽 위 점수 줄): 거의 세로로 오르면 화면 안쪽(오른쪽)으로 휜다.
	var row := Vector2(70, 120)
	var climb: PackedVector2Array = CardGuide.curve_points(start, row)
	var middle: Vector2 = climb[climb.size() / 2]
	check(middle.x > (start.x + row.x) * 0.5 + 20.0, "세로 선은 오른쪽으로 휜다 %s" % middle)

	# 4) 화면 밖: 가장자리에서 멈춘다.
	var area := Rect2(0, 0, 1920, 1080).grow(-48)
	var right: Vector2 = CardGuide.edge_point(area, Vector2(1, 0))
	check(right.is_equal_approx(Vector2(1872, 540)), "오른쪽 가장자리 %s" % right)
	var corner: Vector2 = CardGuide.edge_point(area, Vector2(-3, -1))
	check(is_equal_approx(corner.x, 48.0) and corner.y > 48.0 and corner.y < 540.0, "왼쪽 위 방향은 왼쪽 가장자리 %s" % corner)

	# 5) 노드: 나타나기 · 대상 바꾸면 미끄러짐 · 충전 중 / 대상 없음이면 사라짐.
	var guide: Control = CardGuide.new()
	root.add_child(guide)
	guide.size = Vector2(1920, 1080)
	var ring := PackedVector2Array()
	for index in range(36): ring.append(Vector2(958, 578) + Vector2.from_angle(TAU * index / 36.0) * Vector2(62, 17))
	var first: Array = [{"key": 11, "end": end, "ring": ring, "edge": false}]
	for frame in range(20): guide.refresh(quad, first, 1.0, 1.0 / 60.0)
	check(guide.visible and guide.segment_count() > 40, "카드를 들면 보인다(%d 조각)" % guide.segment_count())
	var other := Vector2(1500, 500)
	guide.refresh(quad, [{"key": 22, "end": other, "ring": PackedVector2Array(), "edge": false}], 1.0, 1.0 / 60.0)
	var sliding: Vector2 = guide.get("_last_end")
	check(sliding.distance_to(end) < sliding.distance_to(other), "대상을 바꾸면 옛 자리에서 출발한다 %s" % sliding)
	for frame in range(20): guide.refresh(quad, [{"key": 22, "end": other, "ring": PackedVector2Array(), "edge": false}], 1.0, 1.0 / 60.0)
	check((guide.get("_last_end") as Vector2).is_equal_approx(other), "0.2초 뒤에는 새 대상에 닿는다")
	for frame in range(20): guide.refresh(quad, first, 0.0, 1.0 / 60.0)
	check(not guide.visible, "좌클릭 충전 중에는 사라진다")
	for frame in range(20): guide.refresh(quad, first, 1.0, 1.0 / 60.0)
	check(guide.visible, "충전을 놓으면 다시 보인다")
	for frame in range(20): guide.refresh(PackedVector2Array(), [], 1.0, 1.0 / 60.0)
	check(not guide.visible, "카드를 내리면 사라진다")
	var edge_target: Array = [{"key": 33, "end": right, "edge": true}]
	for frame in range(20): guide.refresh(quad, edge_target, 1.0, 1.0 / 60.0)
	check(guide.visible and guide.segment_count() > 20, "화면 밖 대상도 가장자리까지 그린다")
	guide.queue_free()
	print("PASS: card guide line — starts behind the lifted card's top edge, arcs up, flows, stops at the screen edge, slides to a new target, hides while charging")
	quit(0)
