extends Node3D
## [손패 랜덤 섞기 연출 — 2026-12-19 사용자 "상대 카드를 다 가져와 머리 위에서 섞고, 마지막에 손에서 섞은 뒤 다시 배분. 마법사처럼"]
## 보이기만 한다. 손패는 방장이 카드를 쓴 순간 이미 섞었다. 모든 화면이 각자 그린다. class_name 없이 preload 로 부른다.
##   GATHER  모두의 왼손에서 카드가 빠져나와 쓴 사람 머리 위로 모인다
##   SWIRL   머리 위에서 회오리친다
##   RIFFLE  두 손 사이를 아치로 오가며 섞인다
##   DEAL    주인들 손으로 다시 날아간다
## 쓴 사람의 몸짓(art/characters/card_motion.gd _act_conjure)이 같은 시각에 맞춰 움직인다.
## 카드는 뒷면뿐이라 누구 손에 무엇이 갔는지는 드러나지 않는다. 한 덩어리(MultiMesh)로 그려 가볍다.

const CardFaces = preload("res://game/card_round/cards/card_faces.gd")
const CardView = preload("res://game/card_round/cards/card_view.gd")
const BurstFx = preload("res://art/fx/burst_fx.gd")
const Sfx = preload("res://art/audio/sfx.gd")

const SWIRL: float = 0.70
const RIFFLE: float = 1.90
const DEAL: float = 2.75
const END: float = 3.45
## 한 단계에서 다음 단계로 옮겨 가는 시간(초)과 카드마다 늦게 떠나는 폭(초).
const BLEND: float = 0.34
const STAGGER: float = 0.28
const CARD_SIZE: float = 1.35

var _caster: PlayerView
## 카드마다 주인(왼손을 따라간다).
var _owners: Array[PlayerView] = []
var _fans: Array[Node3D] = []
var _cards: MultiMesh
var _time: float = 0.0
var _sounds: Array = [[0.0, "whoosh", 0.7], [SWIRL, "riffle", 0.8], [1.25, "riffle", 0.95], [RIFFLE, "riffle", 1.15], [2.3, "riffle", 1.3], [DEAL, "whoosh", 1.2], [END - 0.1, "deal", 1.0]]


## people = 손패를 섞은 사람들(PlayerView → 카드 장수). fans = 그들의 왼손 부채(날아다니는 동안 감춘다).
func start(caster: PlayerView, people: Dictionary, fans: Array[Node3D]) -> void:
	_caster = caster
	_fans = fans
	for person: PlayerView in people:
		for k in range(mini(int(people[person]), 7)):
			_owners.append(person)
	if _owners.is_empty():
		queue_free()
		return
	# 주인이 다른 카드가 서로 섞여 돌게 순서를 흩는다(모든 화면이 같은 순서).
	var order := RandomNumberGenerator.new()
	order.seed = 7
	for k in range(_owners.size() - 1, 0, -1):
		var other: int = order.randi_range(0, k)
		var keep: PlayerView = _owners[k]
		_owners[k] = _owners[other]
		_owners[other] = keep
	var face := QuadMesh.new()
	face.size = CardView.SIZE * CARD_SIZE
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	look.albedo_texture = CardFaces.back()
	face.material = look
	_cards = MultiMesh.new()
	_cards.transform_format = MultiMesh.TRANSFORM_3D
	_cards.mesh = face
	_cards.instance_count = _owners.size()
	var view := MultiMeshInstance3D.new()
	view.name = "ShuffleCards"
	view.multimesh = _cards
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.custom_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 15, 60))
	add_child(view)
	_show_fans(false)


func _exit_tree() -> void:
	_show_fans(true)


func _show_fans(on: bool) -> void:
	for fan in _fans:
		if is_instance_valid(fan): fan.visible = on


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_caster) or _time >= END + STAGGER:
		queue_free()
		return
	while not _sounds.is_empty() and _time >= float(_sounds[0][0]):
		var sound: Array = _sounds.pop_front()
		Sfx.play_at(self, sound[1], _caster.global_position + Vector3.UP * 1.6, -3.0, sound[2])
		if sound[0] == RIFFLE:
			BurstFx.spawn(self, "sparks", _caster.global_position + Vector3.UP * 2.2, Vector3.UP, Color("c9a6ff"))
	for index in range(_owners.size()):
		_cards.set_instance_transform(index, _spot(index))


func _spot(index: int) -> Transform3D:
	var late: float = STAGGER * fmod(index * 0.618, 1.0)
	var owner_hand: Transform3D = _in_hand(_owners[index])
	var to_swirl: float = smoothstep(late, SWIRL + late * 0.4, _time)
	var to_riffle: float = smoothstep(RIFFLE - BLEND, RIFFLE, _time)
	var to_owner: float = smoothstep(DEAL + late, DEAL + late + 0.42, _time)
	if to_owner >= 1.0:
		return Transform3D(Basis.from_scale(Vector3.ONE * 0.001), owner_hand.origin)
	var place: Transform3D = _in_swirl(index)
	if to_swirl < 1.0:
		place = _between(owner_hand, place, to_swirl, 0.7)
	if to_riffle > 0.0:
		place = _between(place, _in_riffle(index), to_riffle, 0.1)
	if to_owner > 0.0:
		place = _between(place, owner_hand, to_owner, 0.6)
	return place


static func _between(a: Transform3D, b: Transform3D, u: float, arc: float) -> Transform3D:
	var at: Vector3 = a.origin.lerp(b.origin, u) + Vector3.UP * sin(u * PI) * arc
	return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), u)), at)


func _in_hand(person: PlayerView) -> Transform3D:
	if not is_instance_valid(person):
		return Transform3D(Basis.IDENTITY, _caster.global_position + Vector3.UP)
	return Transform3D(Basis(Vector3.UP, person.rotation.y), person.hand_at(false))


## 머리 위 회오리: 세 겹 고리가 위로 갈수록 넓어지고 서로 반대로 돈다.
func _in_swirl(index: int) -> Transform3D:
	var layer: int = index % 3
	var count: float = ceilf(_owners.size() / 3.0)
	var way: float = 1.0 if layer != 1 else -1.0
	var angle: float = TAU * float(index / 3) / count + way * _time * (5.2 + layer * 0.6)
	var size: float = _caster.body_scale
	var out: float = (0.30 + 0.13 * layer) * size * (1.0 + 0.10 * sin(_time * 4.0 + index))
	var at: Vector3 = _caster.global_position + Vector3(cos(angle) * out, (2.12 + 0.20 * layer) * size + 0.05 * sin(_time * 6.0 + index * 1.7), sin(angle) * out)
	return Transform3D(Basis(Vector3.UP, -angle + PI / 2.0) * Basis(Vector3.RIGHT, 0.35) * Basis(Vector3.BACK, sin(_time * 5.0 + index) * 0.4), at)


## 두 손 사이: 왼손에서 오른손으로 아치를 그리며 한 장씩 쏟아진다.
func _in_riffle(index: int) -> Transform3D:
	var left: Vector3 = _caster.hand_at(false)
	var right: Vector3 = _caster.hand_at(true)
	var u: float = fmod(_time * 1.9 + float(index) / _owners.size(), 1.0)
	var across: Vector3 = right - left
	var at: Vector3 = left + across * u + Vector3.UP * (0.10 + sin(u * PI) * 0.16)
	var front: Vector3 = Basis(Vector3.UP, _caster.rotation.y) * Vector3.FORWARD
	var lean := Basis(front, lerpf(0.9, -0.9, u))
	return Transform3D(lean * Basis(Vector3.UP, _caster.rotation.y) * Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.RIGHT, 0.2), at)
