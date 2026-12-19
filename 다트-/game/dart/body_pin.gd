extends Node
## [2026-11-29 사용자 요청 ⑥] "다트를 던져 플레이어를 맞추면 다트가 허공에 꽂혀 있음(어느 정도 시간이 지나면 없어지는 게 좋을 듯)."
##
## [원인] 몸 맞기 판정(game/dart/body_hit.gd)은 반지름 0.3m 캡슐이라 다트가 멈추는 점이 실제 몸 겉면보다 앞이다.
##   그 점에 다트를 그대로 꽂아 두면 ① 몸은 움직이는데 다트는 그 자리에 남고 ② 처음부터 몸 앞 허공에 떠 보인다.
##   2026-11-26 에는 "맞으면 바로 지우기"로 막았지만, 맞았다는 게 눈에 안 보이고 판정에 안 잡힌 다른 길(벽 판정 밖에서 멈춘 다트)은
##   여전히 허공에 남았다.
## [지금 방식] 몸에 맞은 다트는 가장 가까운 **뼈**(머리·몸통·팔·다리)에 붙인다.
##   - 다트가 날아온 줄을 따라 그 뼈 겉면(뼈 축에서 SKIN_DEPTH)까지 밀어 넣어 "몸에 박힌" 자리로 옮긴다.
##   - 뼈 수정이 끝난 뒤(Skeleton3D.skeleton_updated — 래그돌로 쓰러질 때도 온다) 매번 그 뼈를 따라간다 → 걷고 넘어져도 같이 움직인다.
##   - STUCK_SECONDS 뒤 FADE_SECONDS 동안 촉 쪽으로 쏙 빠지듯 작아지며 사라진다(누적·화면 지저분함 방지).
## 같은 부품을 NPC(펍 손님·바텐더)에게도 쓴다 — 캐릭터 노드면 무엇이든 안의 Skeleton3D 를 찾는다.
## 판정과 무관한 보이기 전용이다. 다트 노드의 자식으로 붙어 다트와 같이 지워진다.

const Ragdoll = preload("res://art/characters/ragdoll.gd")

## 몸에 박혀 보이는 시간(초) · 사라지는 시간(초). 기획 제안 5~8초 중 짧은 쪽 — 한 라운드에 여러 발이 쌓이지 않게.
const STUCK_SECONDS: float = 5.5
const FADE_SECONDS: float = 0.8
## 뼈 축에서 다트 촉까지 거리(m) — 캐릭터 팔다리 두께(래그돌 조각 반지름 0.05~0.16)에 맞춰 뼈마다 조각 반지름 × 이 비율.
const SKIN_RATIO: float = 0.85
## 허공 다트(몸 판정 밖에서 멈춘 다트)를 몸에 붙일지 볼 때 몸 캡슐에서 허용하는 거리(m).
const ORPHAN_REACH: float = 0.45

var dart: Node3D
var _skeleton: Skeleton3D
var _bone: int = -1
## 뼈 자세 기준 다트 자세(뼈 공간). 매번 뼈 자세 × 이것 = 다트 자세.
var _offset: Transform3D
var _age: float = 0.0
## 큰 과녁판에 꽂혔으면 그 판(없으면 뼈를 따라간다).
var _board: Node3D
var _visual: Node3D
var _visual_scale: Vector3 = Vector3.ONE


## 다트를 character(안에 Skeleton3D 가 있는 캐릭터) 몸에 붙인다. at = 판정이 멈춘 점(월드).
## 뼈를 못 찾으면 붙이지 않고 그 자리에서 시간이 지나면 사라지게만 한다. 붙인 부품을 돌려준다.
## torso = 몸통에만 꽂는다(날아온 카드처럼 큰 것이 흔드는 팔에 걸리지 않게).
static func attach(target_dart: Node3D, character: Node3D, at: Vector3, torso: bool = false) -> Node:
	var pin: Node = (load("res://game/dart/body_pin.gd") as GDScript).new()
	pin.name = "BodyPin"
	pin.set("dart", target_dart)
	target_dart.add_child(pin)
	pin.call("_stick", character, at, torso)
	return pin


## 몸에 안 붙이고 그 자리에서 seconds 뒤 사라지게만 한다(허공에 멈췄는데 근처에 몸이 없을 때).
static func expire(target_dart: Node3D, seconds: float) -> Node:
	var pin: Node = (load("res://game/dart/body_pin.gd") as GDScript).new()
	pin.name = "BodyPin"
	pin.set("dart", target_dart)
	target_dart.add_child(pin)
	pin.set("_age", STUCK_SECONDS - seconds)
	return pin


func _stick(character: Node3D, at: Vector3, torso: bool) -> void:
	_visual = dart.get_node_or_null("Visual") as Node3D
	if _visual != null:
		_visual_scale = _visual.scale
	if character == null:
		return
	# 몸으로 받기 보상의 큰 과녁판에 맞았으면 판에 꽂힌다(art/characters/card_gear.gd).
	var plate: Node3D = (character as PlayerView).body_plate() if character is PlayerView else null
	if plate != null:
		var on: Vector3 = plate.to_local(at)
		if Vector2(on.x, on.y).length() <= 1.05 and absf(on.z) < 0.25:
			_board = plate
			_offset = plate.global_transform.orthonormalized().affine_inverse() * dart.global_transform
			_match_layers(character)
			return
	var found := character.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return
	_skeleton = found[0] as Skeleton3D
	_match_layers(character)
	# 다트 앞(-Z) = 날아온 방향. 촉이 원점이다(game/dart/dart.tscn).
	var forward: Vector3 = -dart.global_basis.z.normalized()
	var best: float = INF
	var tip: Vector3 = at
	for piece: Array in Ragdoll.PIECES:
		if torso and piece[0] not in ["hips", "extra_Spine1"]:
			continue
		var from_bone: int = _skeleton.find_bone(str(piece[0]))
		var to_bone: int = _skeleton.find_bone(str(piece[1]))
		if from_bone < 0 or to_bone < 0:
			continue
		var a: Vector3 = _skeleton.global_transform * _skeleton.get_bone_global_pose(from_bone).origin
		var b: Vector3 = _skeleton.global_transform * _skeleton.get_bone_global_pose(to_bone).origin
		# 다트가 날아온 줄(맞은 점에서 앞뒤 0.6m)과 이 뼈 마디 사이 가장 가까운 두 점.
		var closest := Geometry3D.get_closest_points_between_segments(at - forward * 0.6, at + forward * 0.6, a, b)
		var gap: float = closest[0].distance_to(closest[1])
		if gap < best:
			best = gap
			_bone = from_bone
			# 겉면 자리: 뼈 마디를 반지름 radius 원기둥으로 보고, 날아온 줄이 그 원기둥에 처음 들어가는 점에 촉을 둔다.
			# 줄이 원기둥을 비껴가면(gap > radius) 뼈 축에서 줄 쪽으로 radius 만큼 나온 겉면 점으로 당긴다.
			var radius: float = float(piece[2]) * SKIN_RATIO
			if gap <= radius:
				tip = closest[0] - forward * sqrt(radius * radius - gap * gap)
			else:
				tip = closest[1] + (closest[0] - closest[1]).normalized() * radius
	if _bone < 0:
		return
	var placed := Transform3D(dart.global_basis, tip)
	var bone_world: Transform3D = _skeleton.global_transform * _skeleton.get_bone_global_pose(_bone)
	_offset = bone_world.affine_inverse() * placed
	dart.global_transform = placed
	_skeleton.skeleton_updated.connect(_follow)


## 다트도 그 캐릭터와 같은 렌더 레이어로 — 1인칭에서 자기 몸이 안 보이듯 내 몸에 박힌 다트가 내 눈앞에 떠 보이지 않는다.
func _match_layers(character: Node3D) -> void:
	var skin := character.find_children("*", "MeshInstance3D", true, false)
	if skin.is_empty():
		return
	for part: Node in dart.find_children("*", "VisualInstance3D", true, false):
		(part as VisualInstance3D).layers = (skin[0] as VisualInstance3D).layers


## 뼈 수정이 끝난 자세로 다트를 옮긴다(BoneAttachment3D 와 같은 박자).
func _follow() -> void:
	if not is_instance_valid(dart) or not is_instance_valid(_skeleton) or not _skeleton.is_inside_tree() or not dart.is_inside_tree():
		return
	dart.global_transform = _skeleton.global_transform * _skeleton.get_bone_global_pose(_bone) * _offset


func _process(delta: float) -> void:
	if not is_instance_valid(dart):
		return
	_age += delta
	if is_instance_valid(_board):
		dart.global_transform = _board.global_transform.orthonormalized() * _offset
		# 판을 내려놓으면 꽂힌 다트도 같이 사라진다.
		if not _board.is_visible_in_tree(): _age = maxf(_age, STUCK_SECONDS)
	if _age < STUCK_SECONDS:
		return
	if _visual == null:
		_visual = dart.get_node_or_null("Visual") as Node3D
		if _visual != null: _visual_scale = _visual.scale
	var fade: float = clampf((_age - STUCK_SECONDS) / FADE_SECONDS, 0.0, 1.0)
	if _visual != null:
		# 촉(원점)을 축으로 쏙 줄어든다 — 몸에서 빠져 사라지는 느낌. 끝 무렵 더 빨리(제곱).
		_visual.scale = _visual_scale * (1.0 - fade * fade)
	if fade >= 1.0:
		dart.queue_free()


func _exit_tree() -> void:
	if is_instance_valid(_skeleton) and _skeleton.skeleton_updated.is_connected(_follow):
		_skeleton.skeleton_updated.disconnect(_follow)


## 허공 다트인가: 촉 바로 앞뒤(날아온 줄 ±8cm)에 벽·바닥·가구(충돌 층 1)가 없고 바닥보다 위.
static func floating(dart_node: Node3D) -> bool:
	if dart_node.global_position.y < 0.06 or not dart_node.is_inside_tree():
		return false
	var forward: Vector3 = -dart_node.global_basis.z.normalized()
	var from: Vector3 = dart_node.global_position - forward * 0.08
	var to: Vector3 = dart_node.global_position + forward * 0.08
	var hit := dart_node.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	return hit.is_empty()
