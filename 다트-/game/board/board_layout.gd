class_name BoardLayout
extends Resource
## 과녁 앞면의 로컬 XY 좌표를 반지름으로 나눠 -1~1로 판정한다.

const DEFAULT_NUMBERS: Array[int] = [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5]
const INNER_BULL: float = 0.037
const OUTER_BULL: float = 0.093
const TRIPLE_INNER: float = 0.582
const TRIPLE_OUTER: float = 0.629
const DOUBLE_INNER: float = 0.953
const RADIUS: float = 0.30

@export var numbers: Array[int] = DEFAULT_NUMBERS.duplicate()
@export var ring_multipliers: Array[int] = [1, 2, 3]
@export var inner_bull_score: int = 50
@export var outer_bull_score: int = 25
var blocked_sectors: Array[int] = []
var hidden_sectors: Array[int] = []
var overrides: Dictionary = {}
## 링 확장 카드(2026-11-21): 트리플·더블 링 두께 배율. 1 = 원래 판. 판정(BoardScorer)과 그림(BoardArt)이 ring_edges 하나를 같이 쓴다.
var ring_scale: float = 1.0


func reset() -> void:
	numbers = DEFAULT_NUMBERS.duplicate()
	ring_multipliers = [1, 2, 3]
	inner_bull_score = 50
	outer_bull_score = 25
	blocked_sectors.clear()
	hidden_sectors.clear()
	overrides.clear()
	ring_scale = 1.0


func shuffle_with(random: RandomNumberGenerator) -> void:
	for index in range(numbers.size() - 1, 0, -1):
		var other := random.randi_range(0, index)
		var number := numbers[index]
		numbers[index] = numbers[other]
		numbers[other] = number


## 값 계열 방해카드의 실제 변화. F5와 F6의 범위가 달라지지 않게 공유한다.
## 2026-11-22 협동 시너지를 없애면서 인원수 배율을 걷어냈다 — 누가 쓰든 한 장 분량으로 걸린다.
## 돌려주는 값 = 이 카드가 바꾼 것(무효로 되돌린 뒤 남은 카드들을 다시 얹을 때 apply_delta 로 쓴다, 2026-11-29).
##   숫자 섞기 = 자리 순서(perm), 점수 랜덤 = 새 숫자·불 점수, 점수 고정 = 더한 고정 칸, 봉쇄·먹물 = 더한 칸. 바꾼 것이 없으면 빈 사전.
func apply_card_change(kind: String, choice: int, random: RandomNumberGenerator) -> Dictionary:
	match kind:
		"shuffle":
			# 위치 i 의 새 숫자 = 예전 perm[i] 자리의 숫자. 자리 순서로 남겨야 앞선 카드를 무효로 지워도 다시 섞을 수 있다.
			var perm: Array[int] = []
			for index in range(numbers.size()): perm.append(index)
			for index in range(perm.size() - 1, 0, -1):
				var other := random.randi_range(0, index)
				var held := perm[index]
				perm[index] = perm[other]
				perm[other] = held
			var delta := {"perm": perm}
			apply_delta(delta)
			return delta
		"random_scores":
			# 2026-11-22: 링 배수까지 무작위로 바꾸면 가장 넓은 싱글 링이 평균 ×2 가 되어
			# "방해" 카드인데 맞는 사람 점수가 오히려 44% 올라갔다(실측). 링은 그대로 두고 숫자와 불만 바꾼다.
			var values: Array[int] = []
			for index in range(20): values.append(random.randi_range(1, 20))
			var delta := {"numbers": values, "inner": random.randi_range(15, 45), "outer": random.randi_range(5, 25)}
			apply_delta(delta)
			return delta
		"lock_scores":
			var regions: Array[int] = []
			for region in range(82):
				if not overrides.has(region): regions.append(region)
			# 2026-11-22: 1~20 중 하나로 고정하면 높은 값이 걸릴 때 맞는 사람 점수가 오히려 올랐다(실측).
			# 방해 카드이므로 낮은 값으로만 고정한다.
			# 2026-11-28 사용자 요청: 1~10점 중 하나.
			var value: int = random.randi_range(1, 10)
			var fixed: Dictionary = {}
			for index in range(mini(regions.size(), random.randi_range(5, 20))):
				var selected: int = random.randi_range(0, regions.size() - 1)
				fixed[regions[selected]] = value
				regions.remove_at(selected)
			var delta := {"overrides": fixed}
			apply_delta(delta)
			return delta
		"block_sector":
			# 2026-11-22 협동 시너지를 없애며 예전 3인 단계(고른 칸 + 양옆)를 기본으로 올렸다.
			if choice < 0: return {}
			var added: Array[int] = []
			for offset: int in [0, 1, -1]:
				var selected: int = posmod(choice + offset, 20)
				if selected not in blocked_sectors and selected not in added: added.append(selected)
			var delta := {"blocked": added}
			apply_delta(delta)
			return delta
		"ink_board":
			var sectors: Array[int] = []
			for index in range(20):
				if index not in hidden_sectors: sectors.append(index)
			# 2026-11-22 협동 시너지를 없애며 예전 2인 단계(8칸)를 기본으로 올렸다.
			var added: Array[int] = []
			while hidden_sectors.size() + added.size() < 8 and not sectors.is_empty():
				var selected: int = random.randi_range(0, sectors.size() - 1)
				added.append(sectors[selected])
				sectors.remove_at(selected)
			var delta := {"hidden": added}
			apply_delta(delta)
			return delta
	return {}


## apply_card_change 가 돌려준 변화를 다시 얹는다(무효로 앞 카드를 지운 뒤 남은 카드를 순서대로 다시 건다).
func apply_delta(delta: Dictionary) -> void:
	if delta.has("perm"):
		var before: Array[int] = numbers.duplicate()
		var perm: Array = delta.perm
		for index in range(mini(perm.size(), numbers.size())): numbers[index] = before[int(perm[index])]
	if delta.has("numbers"): numbers.assign(delta.numbers)
	if delta.has("inner"): inner_bull_score = int(delta.inner)
	if delta.has("outer"): outer_bull_score = int(delta.outer)
	for region in delta.get("overrides", {}): overrides[int(region)] = int(delta.overrides[region])
	for sector in delta.get("blocked", []):
		if int(sector) not in blocked_sectors: blocked_sectors.append(int(sector))
	for sector in delta.get("hidden", []):
		if int(sector) not in hidden_sectors: hidden_sectors.append(int(sector))


static func sector_at(point: Vector2) -> int:
	# 20 구역은 위쪽을 중심으로 하고, 각도는 시계 방향으로 증가한다.
	var angle := fposmod(atan2(point.x, point.y) + PI / 20.0, TAU)
	return int(floor((angle + 0.0000001) / (TAU / 20.0))) % 20


## 20섹터 × 4개 물리 링 + 내불·외불의 점수 표.
func region_score(region: int) -> int:
	if region < 0: return 0
	if overrides.has(region): return int(overrides[region])
	if region == 80: return inner_bull_score
	if region == 81: return outer_bull_score
	var sector: int = region / 4
	if sector in blocked_sectors: return 0
	var ring: int = region % 4
	var multiplier: int = ring_multipliers[2] if ring == 1 else (ring_multipliers[1] if ring == 3 else ring_multipliers[0])
	return numbers[sector] * multiplier


func to_snapshot() -> Dictionary:
	return {"numbers": numbers.duplicate(), "multipliers": ring_multipliers.duplicate(), "inner": inner_bull_score,
		"outer": outer_bull_score, "blocked": blocked_sectors.duplicate(), "hidden": hidden_sectors.duplicate(), "overrides": overrides.duplicate(), "ring": ring_scale}


func apply_snapshot(data: Dictionary) -> void:
	if data.get("numbers", []).size() == 20: numbers.assign(data.numbers)
	if data.get("multipliers", []).size() == 3: ring_multipliers.assign(data.multipliers)
	inner_bull_score = int(data.get("inner", 50))
	outer_bull_score = int(data.get("outer", 25))
	blocked_sectors.assign(data.get("blocked", []))
	hidden_sectors.assign(data.get("hidden", []))
	overrides.clear()
	for key in data.get("overrides", {}): overrides[int(key)] = int(data.overrides[key])
	ring_scale = clampf(float(data.get("ring", 1.0)), 1.0, 4.0)


## 링 경계(정규화 반지름): x = 트리플 안쪽, y = 트리플 바깥, z = 더블 안쪽.
## 트리플은 가운데(0.6055)를 축으로, 더블은 판 바깥 끝(1.0)을 축으로 두께가 scale 배가 된다(링 확장 카드).
static func ring_edges(scale: float = 1.0) -> Vector3:
	var middle: float = (TRIPLE_INNER + TRIPLE_OUTER) * 0.5
	var half: float = (TRIPLE_OUTER - TRIPLE_INNER) * 0.5 * scale
	return Vector3(middle - half, middle + half, 1.0 - (1.0 - DOUBLE_INNER) * scale)
