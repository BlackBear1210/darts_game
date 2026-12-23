extends RefCounted
## 사람끼리 겹쳐 서지 않게 떼어 놓는다(2026-12-23 사용자 요청 "움직이거나 모션을 취할 때 겹치지 않게").
##
## 물리 충돌(collision_mask)로 막지 않는 까닭: 둘이 낀 채 못 나오거나 머리 위에 올라서고, 손님 화면이 예측한 자리와
## 방장 자리가 어긋나 몸이 떨린다. 대신 모두 움직인 뒤에 한 번, 가까운 짝만 바닥에서 옆으로 떼어 놓는다.
##
## 누가 비키나(RANK): 앉은 사람 > 던질 차례인 사람 > 서 있는 사람 > 걷는 사람. 낮은 쪽이 다 비키고 같으면 반씩.
##   → 가만히 선 사람은 걸어온 사람에게 밀려나지 않는다. 던지는 사람은 아무도 자리에서 밀어낼 수 없다.
## 방장은 모두를, 손님은 자기 몸만(only) 같은 셈으로 떼어 놓는다 → 네트워크로 더 보내는 것이 없다.

const BotDriver = preload("res://game/player/bot_driver.gd")

## 두 사람 가운데 사이의 거리(m, 키 배율 1 기준). 어깨가 스치는 정도.
const GAP: float = 0.70
## 춤처럼 팔을 크게 쓰는 모션 중이면 이만큼.
const MOTION_GAP: float = 0.90
## 던질 차례인 사람 둘레. 코앞에 서서 던지자마자 막히는 일을 없앤다.
const THROWER_GAP: float = 1.00
## 이미 겹쳐 있던 것(일어섬 · 끌려옴 · 춤 시작)을 푸는 빠르기(m/s). 걸어 들어온 만큼은 바로 되돌린다.
const PART_SPEED: float = 1.8
## 이보다 느리면 가만히 선 것으로 본다(m/s).
const STILL: float = 0.15
## 이보다 빨리 튕겨 나는 사람(태클로 몸을 날림 · 낚싯줄에 끌려옴)은 멈춘 뒤에 떼어 놓는다(m/s).
const FLYING: float = 5.0
## 봇이 사람과 정면으로 만나면 옆으로 돌아가는 빠르기(걷는 빠르기에 곱한다).
const BOT_SIDESTEP: float = 0.7
## 봇이 가려는 자리에 사람이 서 있으면 이 거리(m)까지만 가도 다 온 것으로 본다.
const TAKEN_REACH: float = 1.15

enum Rank {WALKING, STANDING, THROWING, FIXED}


## 가까운 짝을 떼어 놓는다. thrower = 던질 차례인 사람, strapped = 과녁판에 묶인 사람(셈에서 뺀다), only 가 있으면 그 몸만 움직인다.
static func part(actors: Dictionary, delta: float, thrower: int, strapped: int = 0, only: PlayerView = null) -> void:
	var people: Array[PlayerView] = []
	for id: int in actors:
		var actor := actors[id] as PlayerView
		if id != strapped and _counts(actor):
			people.append(actor)
	for first in range(people.size()):
		for second in range(first + 1, people.size()):
			var a: PlayerView = people[first]
			var b: PlayerView = people[second]
			if only == null or a == only or b == only:
				_part_pair(a, b, delta, thrower, only)


## 이 자리에 다 왔나(봇). 누가 이미 서 있으면 그 옆까지만 가도 된다.
static func reached(actor: PlayerView, spot: Vector3, actors: Dictionary) -> bool:
	if BotDriver.arrived(actor.position, spot):
		return true
	if _flat(spot - actor.position).length() > TAKEN_REACH:
		return false
	for other: PlayerView in actors.values():
		if other != actor and _counts(other) and _flat(other.position - spot).length() < GAP:
			return true
	return false


## 둘 사이에 있어야 할 거리(m).
static func gap_between(a: PlayerView, b: PlayerView, thrower: int) -> float:
	var gap: float = GAP
	if not a.emote_clip().is_empty() or not b.emote_clip().is_empty():
		gap = MOTION_GAP
	if not a.seated and not b.seated and (_id(a) == thrower or _id(b) == thrower):
		gap = maxf(gap, THROWER_GAP)
	return gap * (a.body_scale + b.body_scale) * 0.5


static func _part_pair(a: PlayerView, b: PlayerView, delta: float, thrower: int, only: PlayerView) -> void:
	var away: Vector3 = _flat(a.position - b.position)
	var distance: float = away.length()
	var overlap: float = gap_between(a, b, thrower) - distance
	if overlap <= 0.0:
		return
	var rank_a: Rank = _rank(a, thrower)
	var rank_b: Rank = _rank(b, thrower)
	if rank_a == Rank.FIXED and rank_b == Rank.FIXED:
		return
	# 똑같은 자리에 서 있으면 방향이 없다 → 번호로 정한다(모든 화면이 같은 쪽으로).
	var out: Vector3 = away / distance if distance > 0.01 else (Vector3.RIGHT if _id(a) > _id(b) else Vector3.LEFT)
	if rank_a == Rank.THROWING and rank_b != Rank.FIXED and _in_lane(a, b):
		if only != a:
			_clear_lane(a, b, -out, overlap, delta)
		return
	if rank_b == Rank.THROWING and rank_a != Rank.FIXED and _in_lane(b, a):
		if only != b:
			_clear_lane(b, a, out, overlap, delta)
		return
	# 서로 다가온 만큼은 바로 되돌리고, 원래 겹쳐 있던 것은 천천히 푼다.
	var closing: float = maxf(0.0, -_flat(a.velocity - b.velocity).dot(out))
	var step: float = minf(overlap, (closing + PART_SPEED) * delta)
	var share: float = 0.5 if rank_a == rank_b else (1.0 if rank_a < rank_b else 0.0)
	var left: float = step
	if share > 0.0 and (only == null or a == only):
		left = step * (1.0 - share) + _push(a, out, step * share, delta)
	if left > 0.0 and rank_b != Rank.FIXED and (only == null or b == only):
		# 벽에 막혀 a 가 못 간 만큼은 b 가 물러난다.
		left = _push(b, -out, left if only == null else step * (1.0 - share), delta)
		if left > 0.001 and only == null and rank_a != Rank.FIXED:
			_push(a, out, left, delta)


## other 가 던지는 사람과 과녁 사이(던지는 사람 앞쪽)에 있나.
static func _in_lane(thrower: PlayerView, other: PlayerView) -> bool:
	return _flat(other.position - thrower.position).dot(_lane(thrower)) > 0.0


static func _lane(thrower: PlayerView) -> Vector3:
	return _flat(TableView.BOARD_CENTER - thrower.position).normalized()


## 던지는 사람 코앞에 겹친 사람은 앞이 아니라 옆으로 비켜 세운다. 앞으로 밀어내면 다트 길 위에 남아 그대로 막힌다.
## 던지는 사람이 걸어와 붙은 만큼도 옆으로 비킨다(앞 차례 사람이 투척선에 그대로 서 있을 때).
## 상대가 걸어 들어온 만큼만 온 쪽으로 되돌린다 → 일부러 1m 앞에 버티고 서서 막는 것은 예전처럼 된다.
static func _clear_lane(thrower: PlayerView, other: PlayerView, out: Vector3, overlap: float, delta: float) -> void:
	var back: float = minf(overlap, maxf(0.0, -_flat(other.velocity).dot(out)) * delta)
	_push(other, out, back, delta)
	var aside: Vector3 = _lane(thrower).cross(Vector3.UP)
	var along: float = _flat(other.position - thrower.position).dot(aside)
	if along < -0.02 or (absf(along) <= 0.02 and _id(other) % 2 == 0):
		aside = -aside
	var coming: float = maxf(0.0, _flat(thrower.velocity).dot(out))
	var left: float = _push(other, aside, minf(overlap - back, (coming + PART_SPEED) * delta), delta)
	if left > 0.001:
		_push(other, out, left, delta)


## 벽 · 가구를 뚫지 않고 옆으로 옮긴다. 못 간 거리(m)를 돌려준다.
static func _push(actor: PlayerView, way: Vector3, distance: float, delta: float) -> float:
	if distance <= 0.0:
		return 0.0
	var before: Vector3 = actor.position
	var motion: Vector3 = way * distance
	if actor.identity.is_bot:
		motion += _around(actor, way, delta)
	# 바닥에 닿은 채로 옮기면 바닥에 걸린다 → 살짝 들었다가 내린다.
	actor.position.y += 0.04
	actor.move_and_collide(motion)
	actor.position.y = before.y
	var spot: Vector3 = TableView.clamp_floor(actor.position)
	if actor.position != spot:
		actor.position = spot
	return maxf(0.0, distance - _flat(actor.position - before).dot(way))


## 걷는 봇은 앞에 선 사람을 옆으로 돌아간다(사람은 스스로 돌아간다).
static func _around(actor: PlayerView, way: Vector3, delta: float) -> Vector3:
	var going: Vector3 = _flat(actor.velocity)
	var pace: float = going.length()
	if pace < STILL or going.dot(way) > 0.0:
		return Vector3.ZERO
	var side: Vector3 = way.cross(Vector3.UP)
	var along: float = going.dot(side)
	return side * (1.0 if along >= 0.0 else -1.0) * maxf(0.0, BOT_SIDESTEP * pace - absf(along)) * delta


static func _rank(actor: PlayerView, thrower: int) -> Rank:
	if actor.seated or actor.rising:
		return Rank.FIXED
	if _id(actor) == thrower:
		return Rank.THROWING
	return Rank.STANDING if _flat(actor.velocity).length() < STILL else Rank.WALKING


## 셈에 넣는 사람: 보이고, 쓰러져 있지 않고(일어나는 중은 넣는다), 튕겨 날아가는 중이 아니다.
static func _counts(actor: PlayerView) -> bool:
	return actor != null and actor.visible and actor.identity != null and (not actor.fallen or actor.rising) \
		and not actor.tackling() and actor.knockback.length() < FLYING


static func _id(actor: PlayerView) -> int:
	return actor.identity.peer_id


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
