extends RefCounted
## [태클 몸짓 — 2026-12-12 사용자 "태클 카드를 쓰면 캐릭터가 그냥 꼬라박는다, 태클처럼 가져가 줘"] 디자인 담당 소유.
## class_name 을 만들지 않는다(열린 편집기가 새 class_name 을 못 읽는 함정) — preload 로 부른다.
##
## [예전] 몸 전체를 발끝 축으로 46° 기울인 채 미끄러졌다. 다리·팔은 서 있는 모션 그대로라 널빤지가 넘어지며 박는 모양이었고,
##   머리가 몸(캡슐)보다 1m 앞에 나가 맞는 판정보다 먼저 상대 몸을 뚫었다.
## [지금] 다이빙 태클(몸 날리기). 방장 넉백이 초당 9m/s 씩 줄어드는 미끄러짐이라 배로 미끄러지는 모양과 딱 맞는다.
##   ① 준비  무릎을 굽혀 웅크리고 두 팔을 뒤로 뺀다(상대가 알아챌 틈 — 방장도 TACKLE_WINDUP 만큼 늦게 출발한다).
##   ② 도약  뒷발로 차며 몸을 앞으로 눕히고 팔을 앞으로 휘두른다.
##   ③ 비행  허리 높이로 날아간다. 가까운 상대는 여기서 허리를 감싸 안는다(팔이 안쪽으로 모인다 — WRAP).
##   ④ 착지  배로 떨어져 한 번 눌리고(무릎이 튀어 오름) 발을 동동 차며 미끄러진다. 먼 상대는 이때 다리를 쓸어 넘어뜨린다.
##   ⑤ 일어나기  팔로 바닥을 밀고 → 웅크렸다 → 선다. 헛태클이면 잠깐 엎어져 있다가 일어나 팔을 벌리고 휘청인다.
##
## [두 층]
##   겉(outer) — 모델 노드 전체를 앞으로 눕히는 각도(pitch) · 옆 흔들림(roll) · 가슴 자리(chest = 캡슐 기준 앞뒤 z, 높이 y).
##     PlayerView 가 모델 노드에 넣는다. 가슴을 캡슐 위에 두므로 엎드린 몸이 캡슐 앞뒤로 고르게 걸친다.
##   뼈(bones) — 몸통·목·머리 숙임/젖힘, 손목·발목 목표(두 마디 IK), 손·발끝 방향. CharacterPoseLayer 가 자세 안전장치 전에 부른다.
## [좌표] "몸 기준" = 모델을 눕히기 전 스켈레톤 공간(정면 −Z · 오른쪽 +X · 위 +Y, 쉬는 자세 키 1.8m 단위 m).
##   표의 값은 오른쪽이고 왼쪽은 x 를 뒤집는다(왼쪽 값을 따로 적은 칸은 그대로). feet_world/hands_world 가 1 인 자세는
##   그 손발 목표가 "캡슐 기준"(바닥 기준 높이, 눕히기 전) 좌표다 — 바닥을 딛는 자세(준비·웅크림·팔 짚기)에 쓴다.

## 몸 기준 쉬는 자세의 가슴 뼈 높이(m). 겉의 가슴 자리가 이 점을 옮긴다.
const CHEST_REST := 1.093
## 착지 시각(도약부터) = 미끄러지는 시간 × LAND_SHARE (LAND_MIN~LAND_MAX 초). 방장(CardWorld)도 이 값으로
## 맞은 자리가 허리(비행 중)인지 정강이(착지 뒤)인지 정한다.
const LAND_SHARE := 0.32
const LAND_MIN := 0.16
const LAND_MAX := 0.30
## 엎드려 미끄러질 때 머리 앞끝이 캡슐 가운데보다 앞에 나가는 거리(m, 쉬는 자세 몸 기준 — 시험 촬영으로 잰 값).
## 방장은 상대와의 거리에서 이만큼 빼서 "닿는 순간"을 잡는다(예전 0.45 → 몸을 뚫은 뒤에 맞았다).
const BODY_AHEAD := 0.85
## 손끝까지(벽 앞에서 멈출 때 쓴다).
const HANDS_AHEAD := 1.05

## 열쇠 자세. w = 뼈 덧칠 무게(0 = 원래 모션). spine = (골반, 허리, 가슴) 앞으로 숙이는 각도(라디안, + 앞) · head = (목, 머리).
## wr/wl = 오른/왼 손목 · ar/al = 오른/왼 발목 · elbow/knee = 팔꿈치·무릎이 향하는 쪽(오른쪽 값) · toes 0 = 발바닥 평평, 1 = 발끝 쭉.
## flutter = 발 동동(미끄러질 때) · wobble = 휘청(헛태클 끝).
const POSES := {
	"stand": {"w": 0.0, "pitch": 0.0, "chest": Vector2(0.0, CHEST_REST), "spine": Vector3.ZERO, "head": Vector2.ZERO,
		"wr": Vector3(0.50, 0.78, 0.02), "wl": Vector3(-0.50, 0.78, 0.02), "elbow": Vector3(1.0, 0.0, 0.3), "hands_world": 0.0,
		"ar": Vector3(0.15, 0.086, 0.024), "al": Vector3(-0.15, 0.086, 0.024), "knee": Vector3(0.1, 0.0, -1.0), "feet_world": 1.0,
		"toes": 0.0, "flutter": 0.0, "wobble": 0.0},
	"windup": {"w": 1.0, "pitch": -0.20, "chest": Vector2(-0.17, 0.86), "spine": Vector3(0.15, 0.15, 0.10), "head": Vector2(-0.08, -0.22),
		"wr": Vector3(0.28, 0.82, 0.34), "wl": Vector3(-0.28, 0.84, 0.32), "elbow": Vector3(0.6, 0.0, 1.0), "hands_world": 0.0,
		"ar": Vector3(0.15, 0.086, 0.30), "al": Vector3(-0.14, 0.086, -0.18), "knee": Vector3(0.15, 0.1, -1.0), "feet_world": 1.0,
		"toes": 0.0, "flutter": 0.0, "wobble": 0.0},
	"takeoff": {"w": 1.0, "pitch": -1.0, "chest": Vector2(-0.18, 0.80), "spine": Vector3(0.0, -0.05, -0.05), "head": Vector2(-0.15, -0.32),
		"wr": Vector3(0.40, 1.38, -0.45), "wl": Vector3(-0.38, 1.42, -0.42), "elbow": Vector3(1.0, -0.3, 0.2), "hands_world": 0.0,
		"ar": Vector3(0.12, 0.10, 0.10), "al": Vector3(-0.13, 0.38, -0.20), "knee": Vector3(0.1, 0.2, -1.0), "feet_world": 0.0,
		"toes": 0.6, "flutter": 0.0, "wobble": 0.0},
	"fly": {"w": 1.0, "pitch": -1.38, "chest": Vector2(-0.06, 0.62), "spine": Vector3(-0.10, -0.18, -0.18), "head": Vector2(-0.18, -0.35),
		"wr": Vector3(0.44, 1.66, -0.18), "wl": Vector3(-0.44, 1.63, -0.16), "elbow": Vector3(1.0, -0.4, 0.4), "hands_world": 0.0,
		"ar": Vector3(0.12, 0.08, 0.06), "al": Vector3(-0.12, 0.30, 0.28), "knee": Vector3(0.1, -0.2, -1.0), "feet_world": 0.0,
		"toes": 1.0, "flutter": 0.0, "wobble": 0.0},
	"land": {"w": 1.0, "pitch": -1.46, "chest": Vector2(0.0, 0.26), "spine": Vector3(-0.12, -0.22, -0.22), "head": Vector2(-0.18, -0.35),
		"wr": Vector3(0.46, 1.60, -0.20), "wl": Vector3(-0.46, 1.58, -0.20), "elbow": Vector3(1.0, -0.4, 0.4), "hands_world": 0.0,
		"ar": Vector3(0.15, 0.38, 0.33), "al": Vector3(-0.13, 0.44, 0.28), "knee": Vector3(0.1, -0.3, -1.0), "feet_world": 0.0,
		"toes": 1.0, "flutter": 0.0, "wobble": 0.0},
	"squash": {"w": 1.0, "pitch": -1.48, "chest": Vector2(0.0, 0.21), "spine": Vector3(-0.08, -0.15, -0.15), "head": Vector2(-0.16, -0.30),
		"wr": Vector3(0.46, 1.48, -0.22), "wl": Vector3(-0.46, 1.46, -0.22), "elbow": Vector3(1.0, -0.4, 0.4), "hands_world": 0.0,
		"ar": Vector3(0.15, 0.46, 0.30), "al": Vector3(-0.13, 0.50, 0.25), "knee": Vector3(0.1, -0.3, -1.0), "feet_world": 0.0,
		"toes": 1.0, "flutter": 0.0, "wobble": 0.0},
	"slide": {"w": 1.0, "pitch": -1.46, "chest": Vector2(0.0, 0.24), "spine": Vector3(-0.12, -0.22, -0.22), "head": Vector2(-0.18, -0.35),
		"wr": Vector3(0.46, 1.60, -0.20), "wl": Vector3(-0.46, 1.58, -0.20), "elbow": Vector3(1.0, -0.4, 0.4), "hands_world": 0.0,
		"ar": Vector3(0.15, 0.38, 0.33), "al": Vector3(-0.13, 0.44, 0.28), "knee": Vector3(0.1, -0.3, -1.0), "feet_world": 0.0,
		"toes": 1.0, "flutter": 1.0, "wobble": 0.0},
	"facedown": {"w": 1.0, "pitch": -1.50, "chest": Vector2(0.0, 0.27), "spine": Vector3(0.0, 0.0, 0.0), "head": Vector2(-0.10, -0.15),
		"wr": Vector3(0.55, 1.35, -0.18), "wl": Vector3(-0.55, 1.33, -0.18), "elbow": Vector3(1.0, -0.5, 0.3), "hands_world": 0.0,
		"ar": Vector3(0.14, 0.10, 0.08), "al": Vector3(-0.14, 0.10, 0.08), "knee": Vector3(0.1, -0.3, -1.0), "feet_world": 0.0,
		"toes": 1.0, "flutter": 0.0, "wobble": 0.0},
	"pushup": {"w": 1.0, "pitch": -0.95, "chest": Vector2(0.02, 0.55), "spine": Vector3(0.15, 0.08, 0.0), "head": Vector2(-0.10, -0.28),
		"wr": Vector3(0.26, 0.06, -0.32), "wl": Vector3(-0.26, 0.06, -0.32), "elbow": Vector3(1.0, 0.0, 0.6), "hands_world": 1.0,
		"ar": Vector3(0.14, 0.10, 0.55), "al": Vector3(-0.14, 0.10, 0.52), "knee": Vector3(0.1, -1.0, -0.3), "feet_world": 1.0,
		"toes": 0.5, "flutter": 0.0, "wobble": 0.0},
	"crouch": {"w": 1.0, "pitch": -0.30, "chest": Vector2(-0.12, 0.84), "spine": Vector3(0.22, 0.12, 0.05), "head": Vector2(-0.10, -0.22),
		"wr": Vector3(0.40, 0.75, -0.25), "wl": Vector3(-0.40, 0.75, -0.25), "elbow": Vector3(1.0, -0.2, 0.3), "hands_world": 0.0,
		"ar": Vector3(0.16, 0.086, 0.12), "al": Vector3(-0.15, 0.086, -0.08), "knee": Vector3(0.15, 0.0, -1.0), "feet_world": 1.0,
		"toes": 0.0, "flutter": 0.0, "wobble": 0.0},
	"stagger": {"w": 1.0, "pitch": -0.06, "chest": Vector2(0.0, 1.06), "spine": Vector3(0.05, 0.03, 0.0), "head": Vector2.ZERO,
		"wr": Vector3(0.58, 0.98, -0.10), "wl": Vector3(-0.58, 0.98, -0.05), "elbow": Vector3(1.0, 0.0, 0.2), "hands_world": 0.0,
		"ar": Vector3(0.20, 0.086, 0.05), "al": Vector3(-0.20, 0.086, -0.05), "knee": Vector3(0.1, 0.0, -1.0), "feet_world": 1.0,
		"toes": 0.0, "flutter": 0.0, "wobble": 1.0},
}
## 맞는 순간 두 팔이 상대 허리를 감싸 안는 자세(팔만 덮어쓴다).
const WRAP_WR := Vector3(0.16, 1.18, -0.42)
const WRAP_WL := Vector3(-0.16, 1.20, -0.40)
const WRAP_ELBOW := Vector3(1.0, 0.0, 0.0)
## 쉬는 자세 발 → 발끝 방향(바닥 기준, 오른발). 발바닥을 평평하게 둘 때 쓴다.
const TOE_FLAT := Vector3(0.034, -0.064, -0.125)

## 지금 값(겉). PlayerView 가 읽는다.
var pitch := 0.0
var roll := 0.0
var chest := Vector2(0.0, CHEST_REST)
## 지금 뼈 덧칠 무게(0 이면 아무것도 안 한다).
var weight := 0.0

var _time := -1.0
var _end := 0.0
## [[시각, 자세 이름], ...] 시각 순.
var _keys: Array = []
var _hit_time := -1.0
var _pose: Dictionary = {}
var _rig: Skeleton3D
var _bones: Dictionary = {}


func _init(rig: Skeleton3D) -> void:
	_rig = rig
	for bone_name: String in ["hips", "spine", "chest", "neck", "head"]:
		_bones[bone_name] = rig.find_bone(bone_name)
	for side: String in ["L", "R"]:
		for part: String in ["upper_arm", "forearm", "hand", "thigh", "shin", "foot", "toe"]:
			_bones["%s.%s" % [part, side]] = rig.find_bone("%s.%s" % [part, side])


## 도약부터 착지까지(초). 방장(CardWorld)도 쓴다.
static func land_time(slide: float) -> float:
	return clampf(slide * LAND_SHARE, LAND_MIN, LAND_MAX)


## 태클을 시작한다(모든 화면). windup = 준비 시간 · slide = 미끄러지는 시간(도약부터) · hit_at = 도약부터 닿는 시각(−1 = 헛태클).
func start(windup: float, slide: float, hit_at: float, missed: bool) -> void:
	var land: float = land_time(slide)
	_keys = [[0.0, "stand"], [windup * 0.85, "windup"], [windup + minf(0.09, land * 0.5), "takeoff"],
		[windup + land * 0.8, "fly"], [windup + land, "land"], [windup + land + 0.07, "squash"], [windup + land + 0.16, "slide"]]
	var last: float = float(_keys[-1][0])
	if missed:
		var down: float = maxf(windup + slide, last + 0.03)
		for key: Array in [[0.0, "slide"], [0.10, "facedown"], [0.28, "facedown"], [0.46, "pushup"], [0.64, "crouch"],
				[0.78, "stagger"], [0.95, "stagger"], [1.05, "stand"]]:
			_keys.append([down + float(key[0]), key[1]])
	else:
		var up: float = maxf(windup + slide - 0.06, last + 0.03)
		for key: Array in [[0.0, "slide"], [0.14, "pushup"], [0.28, "crouch"], [0.42, "stand"]]:
			_keys.append([up + float(key[0]), key[1]])
	_end = float(_keys[-1][0])
	_hit_time = windup + hit_at if hit_at >= 0.0 else -1.0
	_time = 0.0
	advance(0.0)


## 쓰러짐 등으로 바로 끝낸다.
func stop() -> void:
	_time = -1.0
	weight = 0.0
	pitch = 0.0
	roll = 0.0
	chest = Vector2(0.0, CHEST_REST)


func active() -> bool:
	return _time >= 0.0


## 매 프레임(CharacterMotion.animate). 겉 값과 이번 프레임 뼈 목표를 정한다.
func advance(delta: float) -> void:
	if _time < 0.0:
		return
	_time += delta
	if _time >= _end:
		stop()
		return
	var index: int = 0
	while index < _keys.size() - 2 and _time >= float(_keys[index + 1][0]):
		index += 1
	var from: Dictionary = POSES[_keys[index][1]]
	var to: Dictionary = POSES[_keys[index + 1][1]]
	var span: float = maxf(float(_keys[index + 1][0]) - float(_keys[index][0]), 0.001)
	var u: float = smoothstep(0.0, 1.0, clampf((_time - float(_keys[index][0])) / span, 0.0, 1.0))
	pitch = lerpf(from.pitch, to.pitch, u)
	chest = (from.chest as Vector2).lerp(to.chest, u)
	weight = lerpf(from.w, to.w, u)
	_pose = {
		"spine": (from.spine as Vector3).lerp(to.spine, u),
		"head": (from.head as Vector2).lerp(to.head, u),
		"elbow": (from.elbow as Vector3).lerp(to.elbow, u),
		"knee": (from.knee as Vector3).lerp(to.knee, u),
		"toes": lerpf(from.toes, to.toes, u),
	}
	for limb: String in ["wr", "wl"]:
		_pose[limb] = _limb(from, limb, "hands_world").lerp(_limb(to, limb, "hands_world"), u)
	for limb: String in ["ar", "al"]:
		_pose[limb] = _limb(from, limb, "feet_world").lerp(_limb(to, limb, "feet_world"), u)
	# 발 동동: 미끄러지는 동안 두 발이 엇갈려 위아래로.
	var flutter: float = lerpf(from.flutter, to.flutter, u)
	if flutter > 0.0:
		var kick: float = sin(_time * 18.0) * 0.06 * flutter
		_pose["ar"] = (_pose["ar"] as Vector3) + Vector3(0.0, kick, -kick * 0.5)
		_pose["al"] = (_pose["al"] as Vector3) + Vector3(0.0, -kick, kick * 0.5)
	# 휘청: 몸이 좌우로 흔들리며 잦아든다(헛태클 끝).
	var wobble: float = lerpf(from.wobble, to.wobble, u)
	roll = sin(_time * 11.0) * 0.10 * wobble
	_pose["tilt"] = sin(_time * 11.0 + 1.2) * 0.18 * wobble
	# 맞는 순간: 두 팔이 안쪽으로 모여 허리를 감싼다.
	if _hit_time >= 0.0:
		var wrap: float = smoothstep(_hit_time - 0.04, _hit_time + 0.05, _time) * (1.0 - smoothstep(_hit_time + 0.30, _hit_time + 0.45, _time))
		if wrap > 0.0:
			_pose["wr"] = (_pose["wr"] as Vector3).lerp(WRAP_WR, wrap)
			_pose["wl"] = (_pose["wl"] as Vector3).lerp(WRAP_WL, wrap)
			_pose["elbow"] = (_pose["elbow"] as Vector3).lerp(WRAP_ELBOW, wrap)


## 자세 하나의 손발 목표를 몸 기준으로. world 칸이 1 이면 캡슐 기준 좌표를 지금 겉 값으로 몸 기준에 옮긴다.
func _limb(pose: Dictionary, limb: String, world_key: String) -> Vector3:
	var point: Vector3 = pose[limb]
	if float(pose[world_key]) < 0.5:
		return point
	return Basis(Vector3.RIGHT, pitch).inverse() * (point - Vector3(0.0, chest.y, chest.x)) + Vector3(0.0, CHEST_REST, 0.0)


## 뼈 덧칠(CharacterPoseLayer._process_modification 이 자세 안전장치 전에 부른다). layer 의 _turn·_aim 을 빌려 쓴다.
func apply_bones(layer: SkeletonModifier3D) -> void:
	if weight < 0.001 or _pose.is_empty():
		return
	var w: float = weight
	var spine: Vector3 = _pose.spine
	var head: Vector2 = _pose.head
	layer._turn(_rig, _bones.hips, Vector3.RIGHT, -spine.x * w)
	layer._turn(_rig, _bones.spine, Vector3.RIGHT, -spine.y * w)
	layer._turn(_rig, _bones.chest, Vector3.RIGHT, -spine.z * w)
	layer._turn(_rig, _bones.neck, Vector3.RIGHT, -head.x * w)
	layer._turn(_rig, _bones.head, Vector3.RIGHT, -head.y * w)
	if absf(float(_pose.tilt)) > 0.001:
		layer._turn(_rig, _bones.neck, Vector3.BACK, float(_pose.tilt) * w)
	for side: String in ["R", "L"]:
		var mirror := Vector3(1.0 if side == "R" else -1.0, 1.0, 1.0)
		var knee: int = _bones["shin." + side]
		var foot: int = _bones["foot." + side]
		bend(layer, _rig, _bones["thigh." + side], knee, foot, _pose["a" + side.to_lower()], (_pose.knee as Vector3) * mirror, w)
		# 발끝: 바닥을 디딜 때는 평평하게, 날 때는 정강이 방향으로 쭉.
		var flat: Vector3 = Basis(Vector3.RIGHT, pitch).inverse() * (TOE_FLAT * mirror)
		var shin_dir: Vector3 = (_rig.get_bone_global_pose(foot).origin - _rig.get_bone_global_pose(knee).origin).normalized()
		var toes: Vector3 = flat.normalized().slerp(shin_dir, clampf(float(_pose.toes), 0.0, 1.0) * 0.85)
		layer._aim(_rig, foot, _bones["toe." + side], toes, w)
	for side: String in ["R", "L"]:
		var mirror := Vector3(1.0 if side == "R" else -1.0, 1.0, 1.0)
		var hand: int = _bones["hand." + side]
		bend(layer, _rig, _bones["upper_arm." + side], _bones["forearm." + side], hand, _pose["w" + side.to_lower()], (_pose.elbow as Vector3) * mirror, w)
		# 손목은 곧게(애니메이션의 꺾인 손목을 펴서 쭉 뻗은 팔로).
		var rest: Quaternion = _rig.get_bone_rest(hand).basis.get_rotation_quaternion()
		_rig.set_bone_pose_rotation(hand, _rig.get_bone_pose_rotation(hand).slerp(rest, w))


## 두 마디를 굽혀 끝(발목·손목)을 target(몸 기준)으로 옮긴다. pole = 무릎·팔꿈치가 향하는 쪽. 카드 몸짓(card_motion.gd)도 쓴다.
static func bend(layer: SkeletonModifier3D, rig: Skeleton3D, first: int, second: int, last: int, target: Vector3, pole: Vector3, amount: float) -> void:
	var root: Vector3 = rig.get_bone_global_pose(first).origin
	var middle: Vector3 = rig.get_bone_global_pose(second).origin
	var a: float = root.distance_to(middle)
	var b: float = middle.distance_to(rig.get_bone_global_pose(last).origin)
	var axis: Vector3 = root.direction_to(target)
	var d: float = clampf(root.distance_to(target), absf(a - b) + 0.001, a + b - 0.001)
	var along: float = (a * a - b * b + d * d) / (2.0 * d)
	var bend: Vector3 = pole.slide(axis).normalized()
	layer._aim(rig, first, second, axis * along + bend * sqrt(maxf(0.0, a * a - along * along)), amount)
	layer._aim(rig, second, last, root + axis * d - rig.get_bone_global_pose(second).origin, amount)
