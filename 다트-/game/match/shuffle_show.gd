extends Node3D
## [손패 랜덤 섞기 연출 — 2026-12-19 사용자 "상대 카드를 다 가져와 머리 위에서 섞고, 마지막에 손에서 섞은 뒤 다시 배분. 마법사처럼"]
## [2026-12-20 피드백 "카드 여러 장이 몸을 둘러싸고 원형으로 돌며 차르륵 섞이게"] 손 사이에서 섞던 것을 몸 둘레의 큰 고리로 바꿨다.
## 보이기만 한다. 손패는 방장이 카드를 쓴 순간 이미 섞었다. 모든 화면이 각자 그린다. class_name 없이 preload 로 부른다.
##   ORBIT  모두의 왼손에서 빠져나온 카드가 쓴 사람 둘레에 큰 고리를 이루어 돈다. 뒤집히는 물결이 차르륵 지나간다
##   RISE   고리가 좁아지며 머리 위로 빠르게 감겨 올라간다
##   DEAL   한 장씩 주인들 손으로 날아간다(장식 카드는 흩어지며 사라진다)
## 쓴 사람의 몸짓(art/characters/card_motion.gd _act_conjure)이 같은 시각에 맞춰 움직인다.
## 카드는 뒷면뿐이라 누구 손에 무엇이 갔는지는 드러나지 않는다. 한 덩어리(MultiMesh)로 그려 가볍다.

const CardFaces = preload("res://game/card_round/cards/card_faces.gd")
const CardView = preload("res://game/card_round/cards/card_view.gd")
const BurstFx = preload("res://art/fx/burst_fx.gd")
const Sfx = preload("res://art/audio/sfx.gd")

const ORBIT: float = 0.75
const RISE: float = 2.05
const DEAL: float = 2.78
const END: float = 3.60
## 한 단계에서 다음 단계로 옮겨 가는 시간(초)과 카드마다 늦게 떠나는 폭(초).
const BLEND: float = 0.45
const STAGGER: float = 0.32
const CARD_SIZE: float = 1.75
## 고리를 이루는 카드 수(손패가 모자라면 장식 카드로 채운다) · 반지름 · 높이(m, 서 있을 때와 앉아 있을 때).
const RING_CARDS: int = 30
const RING_STAND := Vector2(1.02, 1.22)
const RING_SEAT := Vector2(0.72, 1.52)
## 도는 빠르기(라디안/초) · 뒤집히는 물결이 한 바퀴 도는 시간(초).
const SPIN: float = 2.5
const RIPPLE: float = 0.80

var _caster: PlayerView
## 카드마다 주인(왼손을 따라간다). null = 장식 카드.
var _owners: Array[PlayerView] = []
var _fans: Array[Node3D] = []
var _cards: MultiMesh
var _time: float = 0.0
var _sounds: Array = [[0.0, "whoosh", 0.7], [ORBIT - 0.1, "riffle", 0.8], [ORBIT + 0.45, "riffle", 0.95], [ORBIT + 0.95, "riffle", 1.15], [RISE, "riffle", 1.4], [DEAL, "whoosh", 1.2], [DEAL + 0.2, "deal", 0.9], [DEAL + 0.36, "deal", 1.0], [END - 0.1, "deal", 1.1]]


## people = 손패를 섞은 사람들(PlayerView → 카드 장수). fans = 그들의 왼손 부채(날아다니는 동안 감춘다).
func start(caster: PlayerView, people: Dictionary, fans: Array[Node3D]) -> void:
	_caster = caster
	_fans = fans
	for person: PlayerView in people:
		for k in range(mini(int(people[person]), 7)):
			_owners.append(person)
	while _owners.size() < RING_CARDS:
		_owners.append(null)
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
		if sound[0] == DEAL:
			BurstFx.spawn(self, "sparks", _top(), Vector3.UP, Color("c9a6ff"))
	for index in range(_owners.size()):
		_cards.set_instance_transform(index, _spot(index))


## 카드가 감겨 올라가 모이는 곳(머리 위).
func _top() -> Vector3:
	return _caster.global_position + Vector3.UP * (1.98 if _caster.seated else 2.22) * _caster.body_scale


func _spot(index: int) -> Transform3D:
	var late: float = STAGGER * fmod(index * 0.618, 1.0)
	var owner: PlayerView = _owners[index]
	var join: float = smoothstep(late, ORBIT + late * 0.5, _time)
	var gather: float = smoothstep(RISE, RISE + BLEND, _time)
	var leave: float = smoothstep(DEAL + late, DEAL + late + 0.46, _time)
	var home: Transform3D = _in_hand(owner)
	if leave >= 1.0:
		return Transform3D(Basis.from_scale(Vector3.ONE * 0.001), home.origin)
	var place: Transform3D = _in_ring(index, gather)
	if join < 1.0:
		place = _between(home, place, join, 0.55)
	if leave > 0.0:
		if owner == null:
			# 장식 카드: 위로 흩어지며 작아진다.
			var out: Vector3 = (place.origin - _top()) * 2.2 + Vector3.UP * 0.35
			return Transform3D(place.basis.orthonormalized().scaled(Vector3.ONE * maxf(1.0 - leave, 0.001)), place.origin + out * leave)
		place = _between(place, home, leave, 0.55)
	elif owner == null and join < 1.0:
		place.basis = place.basis.scaled(Vector3.ONE * maxf(join, 0.001))
	return place


static func _between(a: Transform3D, b: Transform3D, u: float, arc: float) -> Transform3D:
	var at: Vector3 = a.origin.lerp(b.origin, u) + Vector3.UP * sin(u * PI) * arc
	return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), u)), at)


## 주인의 왼손. 장식 카드는 쓴 사람의 두 손에서 나온다.
func _in_hand(person: PlayerView) -> Transform3D:
	if not is_instance_valid(person):
		return Transform3D(Basis(Vector3.UP, _caster.rotation.y), _caster.hand_at(true))
	return Transform3D(Basis(Vector3.UP, person.rotation.y), person.hand_at(false))


## 몸 둘레의 고리. gather = 0 큰 고리 → 1 머리 위에 감긴 기둥.
func _in_ring(index: int, gather: float) -> Transform3D:
	var count: int = _owners.size()
	var size: float = _caster.body_scale
	var ring: Vector2 = RING_SEAT if _caster.seated else RING_STAND
	# 감겨 올라가며 점점 빨리 돈다.
	var fast: float = maxf(_time - RISE, 0.0)
	var angle: float = TAU * index / count + _time * SPIN + fast * fast * 7.0
	var tall: float = float(index % 5) / 4.0 - 0.5
	var out: float = lerpf(ring.x * (1.0 + 0.04 * sin(_time * 3.0 + index)), 0.24 + 0.05 * tall, gather) * size
	# 고리가 살짝 기울어 앞뒤가 함께 보인다.
	var lift: float = lerpf(ring.y * size + 0.20 * size * sin(angle * 1.0 + _time * 1.1) + 0.03 * sin(index * 2.4 + _time * 5.0), _top().y - _caster.global_position.y + 0.42 * tall * size, gather)
	var at: Vector3 = _caster.global_position + Vector3(cos(angle) * out, lift, sin(angle) * out)
	# 차르륵: 뒤집히는 물결이 고리를 따라 돈다.
	var wave: float = fposmod(float(index) / count - _time / RIPPLE, 1.0)
	var flip: float = PI * smoothstep(0.0, 0.34, wave) if wave < 0.34 else 0.0
	return Transform3D(Basis(Vector3.UP, PI / 2.0 - angle) * Basis(Vector3.BACK, 0.16 + 0.10 * sin(_time * 5.0 + index)) * Basis(Vector3.UP, flip), at)
