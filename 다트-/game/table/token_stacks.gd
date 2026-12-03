extends Node3D
## 테이블 위 토큰 코인 더미(2026-11-28 사용자 요청 "자기 원형 테이블에 황금 코인이 쌓여 가게 · 서로 얼마나 있는지 보이게").
##
## [모양] 자리마다 카드 7칸 오른쪽(앉은 사람 기준) 펠트 위에 코인을 쌓는다.
##   작은 코인 = 1토큰(금색) · 큰 코인 = 10토큰(빨간 테 + 금색 면 + 가운데 불스아이 — 참고 영상의 토큰 코인).
##   작은 코인이 10개가 되면 한데 모여 큰 코인 하나로 바뀐다(크기·색으로 차이가 난다).
##   더미 위에 개수 글자(×12)를 띄운다. 빚(음수)이면 코인 없이 빨간 "빚 N" 글자만.
## [움직임] 늘면 위에서 떨어져 쌓이고 별이 반짝인다 · 물건을 사서 줄면 김처럼 떠오르며 사라진다(증발) ·
##   꼴찌가 벌칙으로 잃으면 위로 튀어 올라 불꽃놀이처럼 팡 터진다. 한 번에 한 개씩 STEP 간격으로 바뀐다.
## [자료] 보이기만 한다. 개수는 GameView 가 방장에게 받은 "tokens" 이벤트(사람별 개수 + 이유)로 넣는다(set_count).
## 화면이 없는 서버·검사에서는 만들지 않는다.
## [2026-11-29 주인 표시] 사용자 "테이블의 코인이 누구 것인지 모르겠다". 더미마다
##   ① 자리 색 테를 두른 코인 받침(펠트 위 둥근 매트, 가운데에 자리 기호 ● ▲ ■ ◆)
##   ② 개수 위에 자리 색 이름표("▲ 불스아이킬러")를 둔다. 이름표·테 색은 그 사람 이름표·다트 깃 색(PlayerLook.COLORS)과 같다.

const Sfx = preload("res://art/audio/sfx.gd")
const Style = preload("res://ui/lounge_style.gd")

## 코인 크기(m). 큰 코인은 지름이 1.5배 · 두께 1.5배라 멀리서도 구별된다.
## (첫 촬영에서 반지름 2.1cm 는 옆자리에서 점으로만 보여 키웠다 — 맞은편 자리에서도 더미 높이가 보인다.)
const SMALL_RADIUS: float = 0.03
const SMALL_HEIGHT: float = 0.0075
const BIG_RADIUS: float = 0.045
const BIG_HEIGHT: float = 0.011
## 작은 코인 몇 개가 큰 코인 하나인가.
const BIG_VALUE: int = 10
## 큰 코인 한 더미 높이(개). 더미는 BIG_SPOTS 수만큼(넘치면 글자만 정확한 개수를 보인다 — 360토큰까지 코인으로 보인다).
const STACK_LIMIT: int = 12
## 자리 좌표(테이블 가운데 원점, 앉은 사람 쪽 = +Z, 앉은 사람 오른쪽 = +X).
## 내 카드 7칸(가운데 x −0.36~0.36, z 0.66 → 가장자리 x 0.41 · z 0.59)과 오른쪽 이웃 카드 줄(내 좌표로 x 0.59~ · z ~0.41)
## 사이의 빈 모서리(대각선)에 둔다. 펠트(반지름 0.93) 안쪽이고 코인끼리 겹치지 않는다(간격 ≥ 지름).
## [2026-12-04 요청 ⑨] 테이블 1.3배에 맞춰 토큰·받침 자리도 1.3배 바깥으로(카드 줄 끝과 겹치지 않게), 받침은 0.139 → 0.16m.
const SMALL_SPOT := Vector2(0.61, 0.61)
const BIG_SPOTS: Array[Vector2] = [Vector2(0.75, 0.65), Vector2(0.65, 0.75), Vector2(0.78, 0.78)]
## 개수 글자 자리(더미들 가운데 위).
const LABEL_SPOT := Vector2(0.70, 0.70)
const LABEL_HEIGHT: float = 0.2
## 이름표는 개수 글자 바로 위(글자 한 줄 높이만큼).
const NAME_HEIGHT: float = 0.27
## 코인 받침(자리 색 테 + 어두운 펠트 안쪽). 가운데 = 더미들 가운데. 반지름은 카드 칸 모서리(가운데에서 0.142m)에
## 닿지 않고 바깥 더미 코인 끝(0.136m)을 덮는 크기. 코인은 받침 두께만큼 올라앉는다.
const COASTER_SPOT := Vector2(0.71, 0.71)
const COASTER_RADIUS: float = 0.16
const COASTER_RIM: float = 0.014
const COASTER_HEIGHT: float = 0.004
## 한 개씩 바뀌는 간격(초). 터질 때는 조금 더 빠르게 연달아 터진다.
const STEP_SECONDS: float = 0.075
const BURST_STEP_SECONDS: float = 0.05
## 한 번에 이보다 많이 바뀌면(처음 들어올 때 등) 하나씩 움직이지 않고 바로 맞춘다.
const INSTANT_DELTA: int = 40
const DROP_HEIGHT: float = 0.24
const GOLD := Color("f3c24f")
const GOLD_DEEP := Color("c58f2a")
const RIM_RED := Color("c3372e")
const DEBT_RED := Color("ff6a5a")

## 자리 번호 → Pile
var _piles: Dictionary = {}
static var _materials: Dictionary = {}
static var _meshes: Dictionary = {}
static var _star: Texture2D
static var _glow: Texture2D


## 한 자리의 더미 상태.
class Pile extends RefCounted:
	var seat: int = 0
	## 화면에 쌓인 개수(진행 중인 한 칸 포함) · 앞으로 바뀔 칸들(+1 / −1) · 줄어들 때 모양("vanish" 또는 "burst").
	var count: int = 0
	var queue: Array[int] = []
	var mode: String = "vanish"
	var wait: float = 0.0
	var root: Node3D
	var small: Array[Node3D] = []
	var big: Array[Node3D] = []
	var label: Label3D
	## 자리 색 이름표(이름을 받기 전에는 자리 기호만).
	var owner_tag: Label3D

	## 큐까지 다 끝났을 때의 개수.
	func target() -> int:
		var total := count
		for step in queue: total += step
		return total


## 자리 seat 의 토큰을 count 로 맞춘다. reason: "sync"(처음·다시 맞춤 = 바로) · "match"(경기 정산 — 줄면 터진다) · "shop"(물건 삼 — 증발).
func set_count(seat: int, count: int, reason: String = "sync") -> void:
	var pile: Pile = _piles.get(seat)
	if pile == null:
		pile = _new_pile(seat)
		_rebuild(pile, count)
		return
	var delta: int = count - pile.target()
	if delta == 0:
		return
	if reason == "sync" or absi(delta) > INSTANT_DELTA:
		pile.queue.clear()
		_rebuild(pile, count)
		return
	pile.mode = "burst" if reason == "match" and delta < 0 else "vanish"
	for i in range(absi(delta)):
		pile.queue.append(signi(delta))


## 더미 주인 이름을 정한다(GameView._apply_tokens 가 개수와 같이 넣는다). 같은 이름이면 아무것도 안 한다.
func set_pile_owner(seat: int, display_name: String) -> void:
	var pile: Pile = _piles.get(seat)
	if pile == null:
		pile = _new_pile(seat)
		_rebuild(pile, 0)
	var text: String = PlayerLook.tag(seat, display_name) if not display_name.is_empty() else PlayerLook.SYMBOLS[seat % PlayerLook.SYMBOLS.size()]
	if pile.owner_tag.text != text:
		pile.owner_tag.text = text


## 이름표 글(시험·촬영용).
func owner_tag_text(seat: int) -> String:
	var pile: Pile = _piles.get(seat)
	return pile.owner_tag.text if pile != null else ""


## 나간 사람 자리의 더미를 치운다.
func remove_seat(seat: int) -> void:
	var pile: Pile = _piles.get(seat)
	if pile == null:
		return
	pile.root.queue_free()
	_piles.erase(seat)


## 화면에 보이는 개수(시험·촬영용).
func shown_count(seat: int) -> int:
	var pile: Pile = _piles.get(seat)
	return pile.count if pile != null else 0


func _process(delta: float) -> void:
	for seat: int in _piles:
		var pile: Pile = _piles[seat]
		# 인원수에 맞춰 자리가 돌면(TableView.seat_spot) 더미도 같이 돈다.
		pile.root.transform = _seat_transform(seat)
		if pile.queue.is_empty():
			continue
		pile.wait -= delta
		if pile.wait > 0.0:
			continue
		var step: int = pile.queue.pop_front()
		if step > 0:
			_add_one(pile)
		else:
			_take_one(pile)
		pile.wait = BURST_STEP_SECONDS if pile.mode == "burst" and step < 0 else STEP_SECONDS
		_update_label(pile)


func _new_pile(seat: int) -> Pile:
	var pile := Pile.new()
	pile.seat = seat
	pile.root = Node3D.new()
	pile.root.name = "TokenPile_%d" % (seat + 1)
	add_child(pile.root)
	pile.root.transform = _seat_transform(seat)
	pile.label = Label3D.new()
	pile.label.name = "TokenCount"
	pile.label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pile.label.font = Style.font("body")
	# 글자 높이 약 7cm — 맞은편 자리(약 1.9m)에서도 읽힌다.
	pile.label.font_size = 48
	pile.label.pixel_size = 0.0015
	pile.label.outline_size = 12
	pile.label.outline_modulate = Color(Style.INK, 0.85)
	pile.label.shaded = false
	pile.label.no_depth_test = false
	pile.label.position = Vector3(LABEL_SPOT.x, LABEL_HEIGHT, LABEL_SPOT.y)
	pile.root.add_child(pile.label)
	# 주인 이름표: 자리 색 글자 + 어두운 외곽선(그 사람 머리 위 이름표와 같은 색).
	var color: Color = PlayerLook.COLORS[seat % PlayerLook.COLORS.size()]
	pile.owner_tag = Label3D.new()
	pile.owner_tag.name = "TokenOwner"
	pile.owner_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pile.owner_tag.font = Style.font("heading")
	pile.owner_tag.font_size = 34
	pile.owner_tag.pixel_size = 0.0015
	pile.owner_tag.outline_size = 12
	pile.owner_tag.outline_modulate = Color(Style.INK, 0.9)
	pile.owner_tag.modulate = color.lightened(0.18)
	pile.owner_tag.shaded = false
	pile.owner_tag.position = Vector3(LABEL_SPOT.x, NAME_HEIGHT, LABEL_SPOT.y)
	pile.owner_tag.text = PlayerLook.SYMBOLS[seat % PlayerLook.SYMBOLS.size()]
	pile.root.add_child(pile.owner_tag)
	_build_coaster(pile.root, seat, color)
	_piles[seat] = pile
	return pile


## 코인 받침: 자리 색 테 원판 위에 어두운 펠트 원판을 살짝 높게 얹어 테만 고리로 보이게 하고,
## 가운데(코인이 안 놓이는 빈 곳)에 자리 기호를 눕혀 찍는다. 그림자는 끈다(펠트에 붙어 있다).
func _build_coaster(root: Node3D, seat: int, color: Color) -> void:
	var rim := MeshInstance3D.new()
	rim.name = "TokenCoaster"
	var rim_mesh := CylinderMesh.new()
	rim_mesh.radial_segments = 40
	rim_mesh.rings = 1
	_size(rim_mesh, COASTER_RADIUS, COASTER_HEIGHT)
	rim.mesh = rim_mesh
	var rim_material := StandardMaterial3D.new()
	rim_material.albedo_color = color
	rim_material.roughness = 0.75
	rim_material.emission_enabled = true
	rim_material.emission = color.darkened(0.3)
	rim_material.emission_energy_multiplier = 0.35
	rim.material_override = rim_material
	rim.position = Vector3(COASTER_SPOT.x, COASTER_HEIGHT * 0.5, COASTER_SPOT.y)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rim)
	var felt := MeshInstance3D.new()
	felt.name = "TokenCoasterFelt"
	var felt_mesh := CylinderMesh.new()
	felt_mesh.radial_segments = 40
	felt_mesh.rings = 1
	_size(felt_mesh, COASTER_RADIUS - COASTER_RIM, 0.0012)
	felt.mesh = felt_mesh
	var felt_material := StandardMaterial3D.new()
	felt_material.albedo_color = color.darkened(0.62)
	felt_material.roughness = 0.95
	felt.material_override = felt_material
	felt.position = Vector3(0.0, COASTER_HEIGHT * 0.5 + 0.0006, 0.0)
	felt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim.add_child(felt)
	# 자리 기호: 받침 가운데에서 앉은 사람 쪽(+Z)으로 읽히게 눕힌다.
	var mark := Label3D.new()
	mark.name = "TokenCoasterMark"
	mark.text = PlayerLook.SYMBOLS[seat % PlayerLook.SYMBOLS.size()]
	mark.font = Style.font("heading")
	mark.font_size = 64
	mark.pixel_size = 0.0011
	mark.modulate = Color(color.lightened(0.1), 0.85)
	mark.outline_size = 0
	mark.shaded = false
	mark.double_sided = false
	mark.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	mark.position = Vector3(0.0, COASTER_HEIGHT * 0.5 + 0.0016, 0.0)
	rim.add_child(mark)


## 자리 기준 좌표계: 테이블 가운데 + 펠트 높이, +Z 가 그 자리 쪽(seat_cards.gd _seat_basis 와 같은 식).
func _seat_transform(seat: int) -> Transform3D:
	var spot: Vector3 = TableView.seat_spot(seat)
	var toward := Vector3(spot.x - TableView.TABLE_CENTER.x, 0, spot.z - TableView.TABLE_CENTER.z).normalized()
	var height: float = TableView.TABLE_HEIGHT + 0.006
	return Transform3D(Basis(Vector3.UP, atan2(toward.x, toward.z)), TableView.TABLE_CENTER + Vector3.UP * height)


## 움직임 없이 개수에 맞춰 다시 쌓는다.
func _rebuild(pile: Pile, count: int) -> void:
	for coin in pile.small + pile.big:
		coin.queue_free()
	pile.small.clear()
	pile.big.clear()
	pile.count = count
	var bigs: int = mini(maxi(count, 0) / BIG_VALUE, STACK_LIMIT * BIG_SPOTS.size())
	for i in range(bigs):
		pile.big.append(_spawn(pile, true, pile.big.size()))
	for i in range(maxi(count, 0) % BIG_VALUE):
		pile.small.append(_spawn(pile, false, pile.small.size()))
	_update_label(pile)


## 한 개 늘린다: 작은 코인이 떨어져 쌓이고, 10개째면 9개가 모여 큰 코인으로 바뀐다.
func _add_one(pile: Pile) -> void:
	pile.count += 1
	if pile.count <= 0:
		return  # 빚을 갚는 중 — 코인은 아직 없다.
	if pile.small.size() < BIG_VALUE - 1:
		var coin := _spawn(pile, false, pile.small.size())
		pile.small.append(coin)
		_drop_in(coin)
		Sfx.play_at(self, "coin", coin.global_position, -16.0, randf_range(1.15, 1.35))
		return
	# 10개째: 쌓인 9개가 큰 코인 자리로 빨려 들어가고, 큰 코인이 튀어나온다.
	var index: int = pile.big.size()
	var rest: Vector3 = _rest_position(true, index)
	for coin in pile.small:
		var gather := coin.create_tween()
		gather.set_parallel(true)
		gather.tween_property(coin, "position", rest + Vector3.UP * 0.03, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		gather.tween_property(coin, "scale", Vector3.ONE * 0.2, 0.2)
		gather.chain().tween_callback(coin.queue_free)
	pile.small.clear()
	if index >= STACK_LIMIT * BIG_SPOTS.size():
		return
	var big := _spawn(pile, true, index)
	pile.big.append(big)
	big.scale = Vector3.ONE * 0.01
	var pop := big.create_tween()
	pop.tween_interval(0.18)
	pop.tween_property(big, "scale", Vector3.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flash(pile.root, rest + Vector3.UP * 0.02, 0.18)
	_sparkle(pile.root, rest + Vector3.UP * 0.03, 10, 0.18)
	Sfx.play_at(self, "ding", pile.root.to_global(rest), -14.0, 1.25)


## 한 개 줄인다: 작은 코인이 없으면 큰 코인 하나를 작은 코인 10개로 바꾼 뒤 하나를 뺀다.
func _take_one(pile: Pile) -> void:
	pile.count -= 1
	if pile.count < 0:
		return  # 빚이 늘어나는 중 — 뺄 코인이 없다.
	if pile.small.is_empty() and not pile.big.is_empty():
		var broken: Node3D = pile.big.pop_back()
		var at: Vector3 = broken.position
		broken.queue_free()
		for i in range(BIG_VALUE):
			var coin := _spawn(pile, false, pile.small.size())
			coin.scale = Vector3.ONE * 0.3
			coin.create_tween().tween_property(coin, "scale", Vector3.ONE, 0.12)
			pile.small.append(coin)
		_flash(pile.root, at, 0.12)
	if pile.small.is_empty():
		return
	var coin: Node3D = pile.small.pop_back()
	if pile.mode == "burst":
		_burst(pile, coin)
	else:
		_vanish(pile, coin)


## 떨어져 쌓이기: 위에서 내려와 한 번 튄다 + 별 반짝.
func _drop_in(coin: Node3D) -> void:
	var rest: Vector3 = coin.position
	coin.position = rest + Vector3.UP * DROP_HEIGHT
	var fall := coin.create_tween()
	fall.tween_property(coin, "position", rest, 0.34).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_sparkle(coin.get_parent(), rest + Vector3.UP * 0.02, 4, 0.1)


## 증발(물건을 샀다): 김처럼 떠오르며 작아지고 금빛 먼지가 위로 흩어진다.
func _vanish(pile: Pile, coin: Node3D) -> void:
	var rise := coin.create_tween()
	rise.set_parallel(true)
	rise.tween_property(coin, "position", coin.position + Vector3(randf_range(-0.02, 0.02), 0.16, randf_range(-0.02, 0.02)), 0.55).set_ease(Tween.EASE_OUT)
	rise.tween_property(coin, "rotation", coin.rotation + Vector3(0.0, TAU, 0.6), 0.55)
	rise.tween_property(coin, "scale", Vector3.ONE * 0.05, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	rise.chain().tween_callback(coin.queue_free)
	_mist(pile.root, coin.position + Vector3.UP * 0.04)
	Sfx.play_at(self, "swish", pile.root.to_global(coin.position), -20.0, 1.6)


## 불꽃놀이(꼴찌 벌칙): 위로 튀어 올라 빙글 돌다가 꼭대기에서 팡 터진다.
func _burst(pile: Pile, coin: Node3D) -> void:
	var apex: Vector3 = coin.position + Vector3(randf_range(-0.12, 0.12), randf_range(0.32, 0.45), randf_range(-0.12, 0.12))
	var launch := coin.create_tween()
	launch.set_parallel(true)
	launch.tween_property(coin, "position", apex, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	launch.tween_property(coin, "rotation", coin.rotation + Vector3(TAU * 2.0, 0.0, TAU), 0.32)
	launch.chain().tween_callback(func() -> void:
		_firework(pile.root, coin.position)
		Sfx.play_at(self, "pop", coin.global_position, -10.0, randf_range(0.9, 1.3))
		coin.queue_free())


## 코인 하나를 쌓인 자리(index 번째)에 만든다. 큰 코인 = 빨간 테 + 금색 면 + 가운데 빨간 점.
func _spawn(pile: Pile, big: bool, index: int) -> Node3D:
	var coin := Node3D.new()
	coin.name = "BigToken" if big else "Token"
	var body := MeshInstance3D.new()
	body.mesh = _mesh("big_body" if big else "small_body")
	body.material_override = _material("rim" if big else "gold")
	coin.add_child(body)
	var face := MeshInstance3D.new()
	face.mesh = _mesh("big_face" if big else "small_face")
	face.material_override = _material("gold" if big else "deep")
	coin.add_child(face)
	if big:
		var eye := MeshInstance3D.new()
		eye.mesh = _mesh("big_eye")
		eye.material_override = _material("rim")
		coin.add_child(eye)
	for part: Node in coin.get_children():
		(part as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	coin.position = _rest_position(big, index)
	# 손으로 쌓은 것처럼 조금씩 돌리고 어긋나게(같은 자리면 늘 같은 모양 — index 로 정한다).
	coin.rotation = Vector3(0.0, fmod(index * 2.4, TAU), 0.0)
	coin.position += Vector3(sin(index * 1.7), 0.0, cos(index * 2.3)) * 0.0018
	pile.root.add_child(coin)
	return coin


## index 번째 코인이 쌓이는 자리(자리 좌표). 큰 코인은 STACK_LIMIT 개마다 다음 더미로 넘어간다.
func _rest_position(big: bool, index: int) -> Vector3:
	if big:
		var spot: Vector2 = BIG_SPOTS[mini(index / STACK_LIMIT, BIG_SPOTS.size() - 1)]
		return Vector3(spot.x, COASTER_HEIGHT + (index % STACK_LIMIT + 0.5) * BIG_HEIGHT, spot.y)
	return Vector3(SMALL_SPOT.x, COASTER_HEIGHT + (index + 0.5) * SMALL_HEIGHT, SMALL_SPOT.y)


func _update_label(pile: Pile) -> void:
	pile.label.visible = pile.count != 0
	if pile.count < 0:
		pile.label.text = "빚 %d" % -pile.count
		pile.label.modulate = DEBT_RED
	else:
		pile.label.text = "×%d" % pile.count
		pile.label.modulate = GOLD


# ───────────────────────── 반짝임 · 증발 · 불꽃 ─────────────────────────

## 별 반짝임(참고 영상의 코인 주위 별). count 개가 조금 퍼졌다가 사라진다.
func _sparkle(parent: Node3D, at: Vector3, count: int, spread: float) -> void:
	var stars := _particles(_star_texture(), count, 0.55)
	stars.position = at
	stars.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	stars.emission_sphere_radius = spread * 0.3
	stars.direction = Vector3.UP
	stars.spread = 70.0
	stars.initial_velocity_min = 0.15
	stars.initial_velocity_max = spread * 2.5 + 0.2
	stars.gravity = Vector3.ZERO
	stars.damping_min = 1.0
	stars.damping_max = 2.0
	stars.scale_amount_min = 0.6
	stars.scale_amount_max = 1.1
	stars.color_initial_ramp = _ramp([Color("fff3b0"), Color("9ff0d8"), Color("ffd35a")])
	parent.add_child(stars)
	stars.emitting = true


## 증발 김: 금빛 먼지가 천천히 위로.
func _mist(parent: Node3D, at: Vector3) -> void:
	var dust := _particles(_glow_texture(), 8, 0.8)
	dust.position = at
	dust.explosiveness = 0.6
	dust.direction = Vector3.UP
	dust.spread = 25.0
	dust.initial_velocity_min = 0.08
	dust.initial_velocity_max = 0.22
	dust.gravity = Vector3(0, 0.05, 0)
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.0
	dust.color_initial_ramp = _ramp([Color("ffe7a6"), Color("f6d071")])
	parent.add_child(dust)
	dust.emitting = true


## 불꽃놀이: 여러 색 불똥이 사방으로 터지고 떨어지며 꺼진다.
func _firework(parent: Node3D, at: Vector3) -> void:
	var sparks := _particles(_star_texture(), 26, 1.0)
	sparks.position = at
	sparks.direction = Vector3.UP
	sparks.spread = 180.0
	# 첫 촬영에서 화면 끝까지 날아가 너무 산만했다 → 테이블 위에서 터지는 크기로 줄였다.
	sparks.initial_velocity_min = 0.45
	sparks.initial_velocity_max = 0.95
	sparks.gravity = Vector3(0, -1.2, 0)
	sparks.damping_min = 0.6
	sparks.damping_max = 1.2
	sparks.scale_amount_min = 0.7
	sparks.scale_amount_max = 1.4
	sparks.color_initial_ramp = _ramp([Color("ffd35a"), Color("ff6b5b"), Color("9ff0d8"), Color("fff3dc"), Color("ffb347")])
	parent.add_child(sparks)
	sparks.emitting = true
	_flash(parent, at, 0.2)


## 한 번 터지고 스스로 사라지는 입자. 빛을 받지 않는 별/점 그림을 카메라 쪽으로 돌려 그린다.
func _particles(texture: Texture2D, amount: int, life: float) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.emitting = false
	particles.amount = amount
	particles.lifetime = life
	particles.explosiveness = 1.0
	particles.local_coords = false
	var quad := QuadMesh.new()
	quad.size = Vector2(0.03, 0.03)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = texture
	quad.material = material
	particles.mesh = quad
	# 살아 있는 동안 커졌다가 작아지며 꺼진다.
	var size := Curve.new()
	size.add_point(Vector2(0.0, 0.4))
	size.add_point(Vector2(0.25, 1.0))
	size.add_point(Vector2(1.0, 0.0))
	particles.scale_amount_curve = size
	particles.finished.connect(particles.queue_free)
	return particles


## 순간 빛(큰 코인이 생길 때 · 불꽃 가운데). 둥근 빛 그림이 커지며 옅어진다.
func _flash(parent: Node3D, at: Vector3, size: float) -> void:
	var light := Sprite3D.new()
	light.texture = _glow_texture()
	light.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	light.shaded = false
	light.pixel_size = size / 64.0
	light.modulate = Color(1.0, 0.86, 0.45, 0.9)
	light.position = at
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(light)
	var fade := light.create_tween()
	fade.set_parallel(true)
	fade.tween_property(light, "pixel_size", light.pixel_size * 2.2, 0.35).set_ease(Tween.EASE_OUT)
	fade.tween_property(light, "modulate:a", 0.0, 0.35)
	fade.chain().tween_callback(light.queue_free)


static func _ramp(colors: Array[Color]) -> Gradient:
	var gradient := Gradient.new()
	var offsets := PackedFloat32Array()
	for i in range(colors.size()):
		offsets.append(float(i) / maxf(1.0, colors.size() - 1))
	gradient.offsets = offsets
	gradient.colors = PackedColorArray(colors)
	return gradient


# ───────────────────────── 모양 · 재질(한 번만 만들어 같이 쓴다) ─────────────────────────

static func _mesh(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 24
	mesh.rings = 1
	match kind:
		"small_body": _size(mesh, SMALL_RADIUS, SMALL_HEIGHT)
		# 면 안쪽 원판: 몸통보다 살짝 두꺼워 위아래 면에 테두리 고리가 생긴다.
		"small_face": _size(mesh, SMALL_RADIUS * 0.68, SMALL_HEIGHT + 0.0008)
		"big_body": _size(mesh, BIG_RADIUS, BIG_HEIGHT)
		"big_face": _size(mesh, BIG_RADIUS * 0.74, BIG_HEIGHT + 0.0009)
		"big_eye": _size(mesh, BIG_RADIUS * 0.22, BIG_HEIGHT + 0.0016)
	_meshes[kind] = mesh
	return mesh


static func _size(mesh: CylinderMesh, radius: float, height: float) -> void:
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height


## 금속 코인 재질. 펍 조명이 어두워 금속만으로는 갈색으로 죽어 보여 약하게 스스로 빛나게 한다.
static func _material(kind: String) -> StandardMaterial3D:
	if _materials.has(kind):
		return _materials[kind]
	var material := StandardMaterial3D.new()
	var color: Color = {"gold": GOLD, "deep": GOLD_DEEP, "rim": RIM_RED}[kind]
	material.albedo_color = color
	material.metallic = 0.55 if kind != "rim" else 0.25
	material.roughness = 0.3 if kind != "rim" else 0.42
	material.emission_enabled = true
	material.emission = color.darkened(0.35)
	material.emission_energy_multiplier = 0.45
	_materials[kind] = material
	return material


## 네 갈래 별(아스트로이드 |x|^⅔ + |y|^⅔ ≤ 1) — 참고 영상의 반짝 별 모양. 그림 파일 없이 만든다.
static func _star_texture() -> Texture2D:
	if _star != null:
		return _star
	var size := 32
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var p := (Vector2(x + 0.5, y + 0.5) / size - Vector2(0.5, 0.5)) * 2.0
			var shape: float = pow(absf(p.x), 2.0 / 3.0) + pow(absf(p.y), 2.0 / 3.0)
			var alpha: float = clampf((1.0 - shape) * 3.0, 0.0, 1.0) + clampf(0.5 - p.length(), 0.0, 0.5)
			image.set_pixel(x, y, Color(1, 1, 1, clampf(alpha, 0.0, 1.0)))
	_star = ImageTexture.create_from_image(image)
	return _star


## 가운데가 밝고 가장자리로 사라지는 둥근 빛.
static func _glow_texture() -> Texture2D:
	if _glow != null:
		return _glow
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	_glow = texture
	return _glow
