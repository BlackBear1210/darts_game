extends RefCounted
## [표정 모양 — 2026-12-22 사용자 "자연스러운 행동과 이모션들이 나오게"] 디자인 담당 소유. class_name 없이 preload 로 부른다.
##
## 승인된 얼굴에서 표정 블렌드 셰이프를 셈한다. 평소 얼굴은 점 하나도 바뀌지 않는다.
## 눈꺼풀만 새 면이다: 평소에는 눈 위아래에 넓이 0 으로 접혀 있어 보이지 않고, 감을 때 눈알 겉을 돌아 내려온다.
## 언제 어떤 표정을 짓는가는 face_motion.gd. 배열만 다뤄서 일꾼 스레드(character_looks.gd 미리 만들기)에서 불러도 된다.

const HeadParts = preload("res://art/characters/approved_head_parts.gd")
## 승인 모델 머리(기본 캐릭터 + 기본 헤어)의 정점 부위 번호. 얼굴 그림 색에서 한 번 구해 두었다.
const APPROVED: HeadParts = preload("res://art/characters/approved_head_parts.res")

## 얼굴 조각 메시(character_prop_grip.gd FACE_META)에 붙는 순서 — face_motion.gd weights 와 같은 순서라 바꾸지 않는다.
const NAMES: Array[String] = ["Lid1", "Lid2", "Lid3", "Low1", "Low2", "LookX", "LookY", "BrowUp", "BrowAngry", "MouthOpen", "Smile"]
enum Shape { LID1, LID2, LID3, LOW1, LOW2, LOOK_X, LOOK_Y, BROW_UP, BROW_ANGRY, OPEN, SMILE }
## 정점 부위 번호(자료의 k).
enum Part { SKIN, WHITE, PUPIL, MOUTH, BROW, LIP_UP, LIP_LOW }

## 눈알 가운데(오른눈, 쉬는 자세 뼈대 좌표)와 반지름. 눈꺼풀은 LID_OUT 만큼 바깥을 돈다(m).
const EYE := Vector3(0.063, 1.590, -0.1935)
const EYE_RADIUS: float = 0.0352
const LID_OUT: float = 0.0025
## 눈꺼풀 한 장의 칸 수 [가로, 세로]. 그 밑에 속눈썹 선(어두운 색) 한 칸이 따로 붙는다(정점을 나눠 쓰면 색이 번진다).
const LID_COLUMNS: int = 16
const LID_ROWS: int = 9
const LID_LINES: int = LID_ROWS + 3
const LID_POINTS: int = (LID_COLUMNS + 1) * LID_LINES
## 눈꺼풀 넉 장: 오른 위 · 왼 위 · 오른 아래 · 왼 아래.
const LIDS: int = 4
const ADDED: int = LID_POINTS * LIDS
## 다 감았을 때 도는 각(라디안): 위 눈꺼풀 끝 · 웃을 때 아래 눈꺼풀 끝 · 눈 뒤쪽으로 덮는 각.
const UPPER_TURN: float = 2.20
const LOWER_TURN: float = 1.25
const BACK_TURN: float = 1.62
## 눈꺼풀이 도는 축은 눈구석(코 쪽 앞)에서 눈꼬리(귀 쪽 뒤)로 이어진다: 가로축을 바깥 뒤로 돌린 각(라디안).
## [2026-12-22 사용자 "옆에서 보면 좌우로 공간이 남아서 흰자가 보인다"] 눈알은 바깥 옆으로 뒤쪽 120도까지 살 밖에 드러나 있는데
## 축이 똑바로 가로여서(90도) 감은 눈도 옆 · 뒤에서 보면 흰 쐐기가 남았다.
const CORNER: float = 0.50
## 아래 눈꺼풀은 위 눈꺼풀보다 이만큼 안쪽을 돈다(m) → 감으면 위 눈꺼풀 밑으로 들어가 틈이 없다.
const LOW_IN: float = 0.0012
## 속눈썹 선 두께(라디안).
const LASH: float = 0.075
## 눈동자가 가는 거리(m).
const LOOK: float = 0.0125
## 눈썹: 놀라 올라가는 높이 · 화날 때 안쪽이 내려가고 바깥이 올라가는 높이(m).
const BROW_UP: float = 0.0120
const BROW_ANGRY := Vector2(0.0115, 0.0050)
## 눈썹이 얼굴 면에 붙어 있는 머리(승인 모델)에서 둘레 살이 같이 끌려가는 폭 [위, 아래](m)과 내려가는 정도.
const BROW_SOFT := Vector2(0.026, 0.013)
const BROW_DOWN: float = 0.62
## 눈썹보다 아래(이 높이 밑)의 눈썹색 정점은 속눈썹이다(솜).
const LASH_BELOW: float = 1.6262
## 속눈썹을 가로로 나누는 칸 수.
const LASH_SLOTS: int = 24
## 입: 벌리는 높이 · 웃을 때 입꼬리가 올라가는 높이 · 벌릴 때 입꼬리가 모이는 거리(m).
const OPEN: float = 0.026
const OPEN_IN: float = 0.0085
const SMILE: float = 0.0115
const MOUTH_HALF: float = 0.043
## 승인 모델은 머리와 목이 다른 면이고 턱 밑에서 맞닿는다. 벌릴 때 턱은 그 테두리 앞에서부터 이 길이(m)에 걸쳐 내려간다.
## 테두리 깊이(−z) [가운데, 옆]. 테두리까지 같이 내리면 목은 그대로라 턱 밑이 최대 16mm 벌어졌다(2026-12-24).
const JAW_RIM := Vector2(0.121, 0.143)
const JAW_RAMP: float = 0.062
## 입 띠를 재는 가로 칸 [한 칸 폭(m), 한쪽 칸 수].
const SLOT: float = 0.002
const SLOTS: int = 22

## 자료의 머리 표(character_looks.gd 가 자료를 읽을 때 넣는다).
static var heads: Dictionary = {}


## 눈꺼풀까지 붙은 머리면 부위 번호를, 아니면 빈 배열을 돌려준다.
static func keys_of(arrays: Array) -> PackedByteArray:
	return head_keys((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() - ADDED)


## 정점 수로 머리를 알아본다.
static func head_keys(count: int) -> PackedByteArray:
	if APPROVED.parts.size() == count:
		return APPROVED.parts
	for id: String in heads:
		var keys: PackedByteArray = heads[id].k
		if keys.size() == count:
			return keys
	return PackedByteArray()


## 머리 면에 접힌 눈꺼풀을 붙인다(자료의 배열은 건드리지 않게 복사해서 늘린다).
## 살 · 속눈썹 색은 볼 · 눈썹 정점의 것(색 · 그림 자리)을 베낀다. skin 이 있으면 그 색을 쓴다(정점 색만 쓰는 머리).
static func add_lids(arrays: Array, keys: PackedByteArray, skin: Variant = null, lash: Variant = null) -> void:
	var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var first: int = rest.size()
	var from := [_nearest(rest, keys, Part.SKIN, Vector3(EYE.x, EYE.y - 0.050, -0.20)), _nearest(rest, keys, Part.BROW, Vector3(EYE.x, EYE.y + 0.055, -0.21))]
	var eye: int = keys.find(Part.WHITE)
	var points: PackedVector3Array = rest.duplicate()
	var normals: PackedVector3Array = (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var index: PackedInt32Array = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
	var source := PackedInt32Array()
	for lid in range(LIDS):
		var sheet: Array = _lid(lid, 0.0)
		points.append_array(sheet[0])
		normals.append_array(sheet[1])
		var start: int = first + lid * LID_POINTS
		for row in range(LID_LINES):
			for column in range(LID_COLUMNS + 1):
				source.append(from[1] if row > LID_ROWS else from[0])
		# 앞면이 바깥을 보게: 오른 위 · 왼 아래 장은 나머지와 도는 쪽이 반대다.
		var flip: bool = (lid % 2 == 0) != (lid >= 2)
		for row in range(LID_LINES - 1):
			if row == LID_ROWS:
				continue
			for column in range(LID_COLUMNS):
				var a: int = start + row * (LID_COLUMNS + 1) + column
				var b: int = a + 1
				var c: int = a + LID_COLUMNS + 1
				var d: int = c + 1
				index.append_array(PackedInt32Array([a, c, b, b, c, d] if flip else [a, b, c, b, d, c]))
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	for slot: int in [Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		if arrays[slot] == null:
			continue
		var values: Variant = arrays[slot].duplicate()
		var stride: int = values.size() / first
		for i in range(source.size()):
			# 뼈는 눈 정점과 같게(머리 뼈 하나).
			var at: int = eye if slot in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS] else source[i]
			for k in range(stride):
				values.append(values[at * stride + k])
		if slot == Mesh.ARRAY_COLOR and skin != null:
			for i in range(source.size()):
				values[first + i] = lash if source[i] == from[1] else skin
		arrays[slot] = values


static func _nearest(points: PackedVector3Array, keys: PackedByteArray, part: int, to: Vector3) -> int:
	var best: int = 0
	var far: float = INF
	for i in range(keys.size()):
		if keys[i] == part and points[i].distance_squared_to(to) < far:
			far = points[i].distance_squared_to(to)
			best = i
	return best


## 눈꺼풀 한 장의 [점, 법선]. close = 0 접힘 ~ 1 다 감음(아래 장은 1 = 웃는 눈). 눈알 가로축을 도는 껍질이다.
static func _lid(lid: int, close: float) -> Array:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var side: float = 1.0 if lid % 2 == 0 else -1.0
	var up: float = -1.0 if lid >= 2 else 1.0
	var edge: float = (LOWER_TURN if lid >= 2 else UPPER_TURN) * close
	for row in range(LID_LINES):
		var turn: float = lerpf(-BACK_TURN * minf(close * 1.6, 1.0), edge, minf(float(row) / LID_ROWS, 1.0))
		var out: float = EYE_RADIUS + LID_OUT - (LOW_IN if lid >= 2 else 0.0)
		if row == LID_LINES - 1:
			turn += LASH * minf(close * 3.0, 1.0)
		if row > LID_ROWS and lid < 2:
			out += 0.0003
		for column in range(LID_COLUMNS + 1):
			var across: float = (float(column) / LID_COLUMNS - 0.5) * PI
			var way: Vector3 = _around_eye(across, turn, up)
			points.append(Vector3((EYE.x + way.x * out) * side, EYE.y + way.y * out, EYE.z + way.z * out))
			normals.append(Vector3(way.x * side, way.y, way.z))
	return [points, normals]


## 눈 가운데에서 눈꺼풀 껍질 쪽(오른눈). across = 눈구석(−90도) ~ 눈꼬리(+90도) · turn = 위(아래)에서 앞으로 돈 각.
static func _around_eye(across: float, turn: float, up: float) -> Vector3:
	return Vector3(sin(across), cos(across) * cos(turn) * up, -cos(across) * sin(turn)).rotated(Vector3.UP, -CORNER)


## 속눈썹(솜) 정점의 [가로 각, 위에서 앞으로 돈 각, 눈 가운데에서 거리].
static func _lash_at(p: Vector3) -> Vector3:
	var arm: Vector3 = (Vector3(absf(p.x), p.y, p.z) - EYE).rotated(Vector3.UP, CORNER)
	return Vector3(asin(clampf(arm.x / maxf(arm.length(), 0.0001), -1.0, 1.0)), atan2(-arm.z, arm.y), arm.length())


## 속눈썹의 가로 칸마다 가장 앞(눈꺼풀 끝에 닿는 쪽) 각.
static func _lash_line(rest: PackedVector3Array, keys: PackedByteArray) -> PackedFloat32Array:
	var line := PackedFloat32Array()
	line.resize(LASH_SLOTS)
	line.fill(-INF)
	for i in range(keys.size()):
		if keys[i] == Part.BROW and rest[i].y < LASH_BELOW:
			var at: Vector3 = _lash_at(rest[i])
			var slot: int = clampi(int((at.x / PI + 0.5) * LASH_SLOTS), 0, LASH_SLOTS - 1)
			line[slot] = maxf(line[slot], at.y)
	for i in range(1, LASH_SLOTS):
		if line[i] == -INF: line[i] = line[i - 1]
	for i in range(LASH_SLOTS - 2, -1, -1):
		if line[i] == -INF: line[i] = line[i + 1]
	return line


## 표정 셰이프(NAMES 순서). 셰이프마다 [점 · 법선]만 담는다.
static func shapes(arrays: Array, keys: PackedByteArray) -> Array[Array]:
	var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var count: int = keys.size()
	var moved: Array[PackedVector3Array] = []
	var turned: Array[PackedVector3Array] = []
	for i in range(NAMES.size()):
		moved.append(rest.duplicate())
		turned.append(normals.duplicate() if i <= Shape.LOW2 else normals)
	for lid in range(LIDS):
		var steps: int = 3 if lid < 2 else 2
		for step in range(steps):
			var shape: int = step if lid < 2 else Shape.LOW1 + step
			var sheet: Array = _lid(lid, float(step + 1) / steps)
			for i in range(LID_POINTS):
				moved[shape][count + lid * LID_POINTS + i] = sheet[0][i]
				turned[shape][count + lid * LID_POINTS + i] = sheet[1][i]
	var welded: bool = keys == APPROVED.parts
	var brow_line: PackedVector2Array = _brow_line(rest, keys) if welded else PackedVector2Array()
	var lash_line: PackedFloat32Array = _lash_line(rest, keys)
	for i in range(count):
		var p: Vector3 = rest[i]
		if p.z > -0.08 or p.y < 1.52 or p.y > 1.70:
			continue
		var side: float = signf(p.x) if p.x != 0.0 else 1.0
		var ax: float = absf(p.x)
		match keys[i]:
			Part.WHITE, Part.PUPIL:
				# 앞면만 민다(뒷면은 z 가 얕다).
				var r: float = Vector2(ax - EYE.x, p.y - EYE.y).length()
				if r < 0.029 and p.z < -0.205:
					var share: float = 1.0 - clampf((r - 0.0078) / 0.0212, 0.0, 1.0)
					moved[Shape.LOOK_X][i].x += LOOK * share
					moved[Shape.LOOK_Y][i].y += LOOK * 0.85 * share
			Part.BROW, Part.SKIN:
				if keys[i] == Part.BROW and p.y < LASH_BELOW:
					# 속눈썹(솜)은 눈꺼풀 끝에 붙어 다닌다. 눈꺼풀 껍질보다 안에 있으면 살을 뚫고 듬성듬성 보였다(엉킨 금) → 껍질 바로 밖으로 뺀다.
					var at: Vector3 = _lash_at(p)
					var behind: float = clampf(lash_line[clampi(int((at.x / PI + 0.5) * LASH_SLOTS), 0, LASH_SLOTS - 1)] - at.y, 0.0, 0.12)
					for step in range(3):
						var turn: float = UPPER_TURN * (step + 1) / 3.0 + LASH - behind
						var way: Vector3 = _around_eye(at.x, turn, 1.0)
						var far: float = EYE_RADIUS + LID_OUT + 0.0006 + clampf(at.z - 0.0325, 0.0, 0.004) * 0.35
						moved[step][i] = Vector3((EYE.x + way.x * far) * side, EYE.y + way.y * far, EYE.z + way.z * far)
						turned[step][i] = Vector3(way.x * side, way.y, way.z)
					continue
				var pull: float = 1.0
				if keys[i] == Part.SKIN:
					if not welded or ax > 0.112:
						continue
					var line: Vector2 = brow_line[clampi(int(ax / SLOT), 0, brow_line.size() - 1)]
					pull = 1.0 - (smoothstep(line.y, line.y + BROW_SOFT.x, p.y) if p.y > line.y else smoothstep(0.0, BROW_SOFT.y, line.x - p.y))
					pull *= smoothstep(0.004, 0.026, ax) * (1.0 - smoothstep(0.094, 0.112, ax))
					if pull <= 0.0:
						continue
				var inner: float = 1.0 - smoothstep(0.028, 0.100, ax)
				moved[Shape.BROW_UP][i] += Vector3(0.0, BROW_UP * (0.80 + 0.20 * sin(PI * clampf((ax - 0.028) / 0.072, 0.0, 1.0))), 0.0015) * pull
				moved[Shape.BROW_ANGRY][i] += Vector3(-0.004 * inner * side, (-BROW_ANGRY.x * inner + BROW_ANGRY.y * (1.0 - inner)) * (BROW_DOWN if welded else 1.0), 0.0) * pull
	_mouth(rest, keys, moved[Shape.OPEN], moved[Shape.SMILE], welded)
	var out: Array[Array] = []
	for i in range(NAMES.size()):
		var shape: Array = []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = moved[i]
		shape[Mesh.ARRAY_NORMAL] = turned[i]
		if arrays[Mesh.ARRAY_TANGENT] != null:
			shape[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
		out.append(shape)
	return out


## 눈썹의 가로 칸(가운데에서 바깥으로)마다 [아래 y, 위 y]. 빈 칸은 옆 칸 것.
static func _brow_line(rest: PackedVector3Array, keys: PackedByteArray) -> PackedVector2Array:
	var line := PackedVector2Array()
	line.resize(60)
	line.fill(Vector2(INF, -INF))
	for i in range(keys.size()):
		if keys[i] == Part.BROW:
			var slot: int = clampi(int(absf(rest[i].x) / SLOT), 0, 59)
			line[slot] = Vector2(minf(line[slot].x, rest[i].y), maxf(line[slot].y, rest[i].y))
	return _fill_gaps(line)


## 입 띠의 가로 칸(왼쪽 끝에서 오른쪽 끝으로)마다 [아래 y, 위 y].
static func _mouth_line(rest: PackedVector3Array, keys: PackedByteArray) -> PackedVector2Array:
	var line := PackedVector2Array()
	line.resize(SLOTS * 2 + 1)
	line.fill(Vector2(INF, -INF))
	for i in range(keys.size()):
		if keys[i] == Part.MOUTH:
			var slot: int = clampi(roundi(rest[i].x / SLOT) + SLOTS, 0, SLOTS * 2)
			line[slot] = Vector2(minf(line[slot].x, rest[i].y), maxf(line[slot].y, rest[i].y))
	return _fill_gaps(line)


static func _fill_gaps(line: PackedVector2Array) -> PackedVector2Array:
	for i in range(1, line.size()):
		if line[i].x == INF:
			line[i] = line[i - 1]
	for i in range(line.size() - 2, -1, -1):
		if line[i].x == INF:
			line[i] = line[i + 1]
	return line


static func _mouth(rest: PackedVector3Array, keys: PackedByteArray, open: PackedVector3Array, smile: PackedVector3Array, welded: bool) -> void:
	var line: PackedVector2Array = _mouth_line(rest, keys)
	for i in range(keys.size()):
		var p: Vector3 = rest[i]
		if p.y < 1.29 or p.y > 1.52 or p.z > -0.05 or absf(p.x) > 0.13:
			continue
		var ax: float = absf(p.x)
		var side: float = signf(p.x)
		var at: float = clampf(p.x / SLOT + SLOTS, 0.0, SLOTS * 2.0)
		var here: Vector2 = line[int(at)].lerp(line[mini(int(at) + 1, SLOTS * 2)], at - int(at))
		var middle: float = (here.x + here.y) * 0.5
		var part: int = keys[i]
		var rim: float = lerpf(JAW_RIM.x, JAW_RIM.y, smoothstep(0.034, 0.060, ax))
		# 벌리기: 입 띠의 아래 줄과 그 밑(아랫입술 · 턱)이 내려가고 윗입술은 조금 올라간다. 입꼬리는 가운데로 모인다.
		var wide: float = maxf(0.0, 1.0 - pow(ax / MOUTH_HALF, 2.0))
		var under: float = 0.0
		var over: float = 0.0
		if part == Part.MOUTH:
			under = wide * clampf((here.y - p.y) / maxf(here.y - here.x, 0.0005), 0.0, 1.0)
			over = wide - under
		elif part == Part.LIP_LOW or (part == Part.SKIN and p.y < middle):
			var chin: float = smoothstep(1.300, 1.350, p.y)
			chin *= smoothstep(rim, rim + JAW_RAMP, -p.z) if welded else smoothstep(0.050, 0.115, -p.z)
			var near: float = 1.0 - smoothstep(0.0, 0.055, middle - p.y)
			under = lerpf(0.62 * (1.0 - smoothstep(0.035, 0.115, ax)), wide, near) * chin
		else:
			over = wide * (1.0 - smoothstep(0.0, 0.020, p.y - middle))
		open[i].y += -OPEN * under + OPEN * 0.13 * over
		open[i].z += OPEN * 0.16 * under
		var corner: float = exp(-(pow((ax - MOUTH_HALF) / 0.021, 2.0) + pow((p.y - middle) / 0.024, 2.0)))
		if welded:
			corner *= smoothstep(rim, rim + JAW_RAMP * 0.5, -p.z)
		open[i].x -= OPEN_IN * side * corner
		open[i].z -= OPEN_IN * 0.55 * corner
		# 웃기: 입꼬리가 위 · 바깥으로, 볼이 조금 부푼다. 가운데는 살짝 내려가 곡선이 된다.
		var center: float = exp(-(pow(ax / 0.020, 2.0) + pow((p.y - middle) / 0.016, 2.0)))
		smile[i] += Vector3(0.0050 * side * corner, SMILE * corner - 0.0022 * center, 0.0016 * corner)


## 감은 정도 → 위 눈꺼풀 셋의 세기(네 자리를 부드럽게 잇는 곡선 — 곧게 섞으면 눈꺼풀이 눈알을 파고든다).
static func lid_weights(close: float) -> Vector3:
	var t: float = clampf(close, 0.0, 1.0) * 3.0
	return Vector3(t * (t - 2.0) * (t - 3.0) * 0.5, -t * (t - 1.0) * (t - 3.0) * 0.5, t * (t - 1.0) * (t - 2.0) / 6.0)


## 아래 눈꺼풀 둘의 세기.
static func low_weights(close: float) -> Vector2:
	var t: float = clampf(close, 0.0, 1.0)
	return Vector2(4.0 * t * (1.0 - t), t * (2.0 * t - 1.0))


## 머리 면을 [표정에 안 움직이는 조각, 움직이는 조각, 움직이는 조각의 셰이프, 빈 자리]로 나눈다(2026-12-22).
## 셰이프는 그 메시의 모든 정점마다 영상 메모리를 차지한다 → 표정이 닿는 얼굴 조각에만 둔다
## (몸 전체에 두었더니 네 사람 경기에서 영상 메모리가 105 MB 늘었다).
## 셰이프 하나에서라도 자리 · 법선이 바뀌는 정점은 움직이는 조각에만 들어간다 → 두 조각 사이가 벌어지지 않는다.
## 빈 자리 = 넓이 0 삼각형 하나(몸 메시의 면 번호를 그대로 두려고 그 자리에 넣는다).
static func split(arrays: Array, shaped: Array[Array]) -> Array:
	var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var count: int = rest.size()
	var moving := PackedByteArray()
	moving.resize(count)
	for shape: Array in shaped:
		var points: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
		var turned: PackedVector3Array = shape[Mesh.ARRAY_NORMAL]
		var turns: bool = turned != normals
		for i in range(count):
			if moving[i] == 0 and (points[i] != rest[i] or (turns and turned[i] != normals[i])):
				moving[i] = 1
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var still := PackedInt32Array()
	var live := PackedInt32Array()
	for t in range(0, indices.size(), 3):
		var a: int = indices[t]
		var b: int = indices[t + 1]
		var c: int = indices[t + 2]
		if moving[a] == 1 or moving[b] == 1 or moving[c] == 1:
			live.append(a)
			live.append(b)
			live.append(c)
		else:
			still.append(a)
			still.append(b)
			still.append(c)
	var face: Array = _pick(arrays, live)
	var face_shapes: Array[Array] = []
	for shape: Array in shaped:
		var one: Array = []
		one.resize(Mesh.ARRAY_MAX)
		for slot: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT]:
			if shape[slot] != null:
				one[slot] = _gather(shape[slot], count, face[1])
		face_shapes.append(one)
	var stub: Array = _pick(arrays, PackedInt32Array([indices[0], indices[0], indices[0]]), true)[0]
	return [_pick(arrays, still)[0] if not still.is_empty() else null, face[0], face_shapes, stub]


## kept 삼각형이 쓰는 정점만 모아 번호를 다시 매긴다 → [배열, 원래 정점 번호 순서]. apart = 같은 정점도 따로 넣는다(빈 자리용).
static func _pick(source: Array, kept: PackedInt32Array, apart: bool = false) -> Array:
	var count: int = (source[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var remap := PackedInt32Array()
	remap.resize(count)
	remap.fill(-1)
	var order := PackedInt32Array()
	var indices := PackedInt32Array()
	indices.resize(kept.size())
	for i in range(kept.size()):
		var vertex: int = kept[i]
		if remap[vertex] < 0 or apart:
			remap[vertex] = order.size()
			order.append(vertex)
		indices[i] = remap[vertex]
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	for slot in range(Mesh.ARRAY_MAX):
		if slot != Mesh.ARRAY_INDEX and source[slot] != null:
			out[slot] = _gather(source[slot], count, order)
	out[Mesh.ARRAY_INDEX] = indices
	return [out, order]


## 정점마다 stride 칸씩 있는 Packed 배열에서 order 의 정점만 같은 종류의 배열로 모은다.
static func _gather(data: Variant, count: int, order: PackedInt32Array) -> Variant:
	var stride: int = data.size() / count
	var result: Variant = data.duplicate()
	result.resize(order.size() * stride)
	for i in range(order.size()):
		var from: int = order[i] * stride
		var to: int = i * stride
		for k in range(stride):
			result[to + k] = data[from + k]
	return result
