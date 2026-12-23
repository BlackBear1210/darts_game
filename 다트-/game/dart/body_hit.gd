extends RefCounted
## 날아가는 다트가 사람 몸에 맞았는지 보는 판정. F5 실제 경기(GameView.solve_dart)와
## F6 카드 라운드 시연(game/card_round/rules/dart_solver.gd)이 같은 몸 크기를 쓰도록 여기 한 곳에 둔다.
##
## 몸 = 발에서 머리끝까지 세운 캡슐(큰 머리 포함). 던진 사람은 목록에서 빼고 넘긴다.
## 캐릭터는 다트 판정 광선(층 1)에 없다 — 몸 맞기는 이 계산으로만 난다.

const RADIUS: float = 0.3
const BOTTOM: float = 0.15
const TOP: float = 1.75
## [2026-12-19 사용자 "다트판을 캐릭터를 덮을 정도로 크게, 판정은 그 다트판에 닿으면 인정"] 몸으로 받기 보상의 과녁판(m, 몸 크기에 곱한다):
## 반지름 · 발밑에서 가운데까지 높이 · 몸 앞으로 나온 거리. 보이는 판(art/characters/card_gear.gd)도 이 값을 쓴다.
const PLATE_RADIUS: float = 0.95
const PLATE_CENTER: float = 0.98
const PLATE_AHEAD: float = 0.42
## [2026-12-23 사용자 "겹쳐 있으면 던지자마자 방해 처리가 된다"] 던지는 사람 코앞(m, 옆 거리)에 있는 사람은 막은 것으로 치지 않는다.
## 평소에는 game/player/body_space.gd 가 1m 떨어뜨려 놓는다. 이 값은 벽에 끼는 등 못 떨어졌을 때를 위한 안전장치다.
const TOO_CLOSE: float = 0.85


static func too_close(thrower: Vector3, other: Vector3) -> bool:
	return Vector2(other.x - thrower.x, other.z - thrower.z).length() < TOO_CLOSE


## previous → point 한 구간에서 처음 맞는 몸. bodies = [{"position": 발 밑 좌표, ...}] (순서대로 본다).
## 과녁판을 든 사람은 "plate"(몸 크기 배율)와 "facing"(몸이 보는 각도)이 같이 온다 → 판에 닿아도 몸에 맞은 것이다.
## 맞으면 {"index", "point", "ratio"}(ratio = 구간 안에서 맞은 지점 비율), 아니면 빈 사전.
static func first(previous: Vector3, point: Vector3, bodies: Array) -> Dictionary:
	for index in range(bodies.size()):
		var base: Vector3 = bodies[index].position
		var plate: float = float(bodies[index].get("plate", 0.0))
		if plate > 0.0:
			var at: float = plate_ratio(previous, point, base, plate, float(bodies[index].facing))
			if at >= 0.0:
				return {"index": index, "point": previous.lerp(point, at), "ratio": at}
		var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(previous, point,
			base + Vector3.UP * BOTTOM, base + Vector3.UP * TOP)
		if closest[0].distance_to(closest[1]) <= RADIUS:
			var ratio: float = previous.distance_to(closest[0]) / maxf(previous.distance_to(point), 0.0001)
			return {"index": index, "point": closest[0], "ratio": ratio}
	return {}


## previous → point 가 몸 앞에 세운 둥근 판을 지나는 비율(0~1). 안 지나면 −1.
static func plate_ratio(previous: Vector3, point: Vector3, base: Vector3, size: float, facing: float) -> float:
	var ahead: Vector3 = Basis(Vector3.UP, facing) * Vector3.FORWARD
	var middle: Vector3 = base + (Vector3.UP * PLATE_CENTER + ahead * PLATE_AHEAD) * size
	var from: float = (previous - middle).dot(ahead)
	var to: float = (point - middle).dot(ahead)
	if from * to > 0.0 or is_equal_approx(from, to):
		return -1.0
	var ratio: float = from / (from - to)
	return ratio if previous.lerp(point, ratio).distance_to(middle) <= PLATE_RADIUS * size else -1.0
