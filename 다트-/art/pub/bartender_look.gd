extends RefCounted
## 바텐더 차림(2026-12-04 새로 만듦). art/pub/npc_idle.gd 가 바텐더(outfit = BARTENDER)를 입힐 때 부른다.
##
## [사용자 "기존 NPC 디자인은 너무 옛날 캐릭터 디자인을 사용했고 바텐더 옷도 아니야. 다시 만들어 줘"]
##   예전: 승인 캐릭터(approved_player.tscn)의 옛 몸 그대로 + 뼈에 점토 조끼·중절모·어깨 수건을 덧붙였다
##         (art/pub/npc_outfit.gd _bartender — 옛 몸 치수로 깎아 새 캐릭터와 생김새가 달랐다).
##   이제: 선수와 같은 새 캐릭터(준 — art/characters/character_looks.gd)를 꾸미기 차림(PlayerOutfit)으로 입히고
##         바텐더 옷을 그 몸에 맞춰 만든다.
##     · 머리 = 앞머리 쓸어올림(포마드) · 말린 콧수염(새 얼굴 윗입술에 맞춰 직접 붙인다 — 아래 MUSTACHE_*) · 나비넥타이(꾸미기 "목" 2번)
##     · 상의 = 흰 셔츠 + 짙은 조끼 + 놋쇠 단추 셋 — 상의 메시 그대로, 옷 색 셰이더 무늬 5(character_cloth.gdshader)가 칠한다.
##       준 캐릭터 덧부품(황토 큰 주머니 · 황토 소매 끝단)은 조끼색 주머니 · 흰 셔츠 소매 끝으로 다시 칠한다(_retint_parts).
##       소매/몸판은 정점마다 "팔 뼈 무게"를 구워(정점 색 알파) 가른다 → 몸통 폭이 달라도 조끼가 몸판에만 칠해진다.
##     · 위팔 소매 고정 밴드(버건디) · 허리부터 무릎 아래까지 긴 검정 앞치마 + 허리끈 + 앞치마에 꽂은 바 수건
##     · 바지 = 차콜 일자(꾸미기 "바지 스타일" 1번)
## 치수(새 캐릭터 쉬는 자세 실측, 2026-12-04 — 정면 −Z, 바닥 y 0): 상의 밑단 0.779 m · 상의 앞면 z −0.115 · 바지 위끝 0.83 m ·
##   바지 앞면 z −0.103(0.75 m) ~ −0.061(0.45 m) · 위팔 뼈 (±0.175, 1.208) → 아래팔 뼈 (±0.367, 0.964).

const PlayerOutfit = preload("res://art/characters/player_outfit.gd")
const NpcOutfit = preload("res://art/pub/npc_outfit.gd")
const Shoulders = preload("res://art/characters/character_shoulders.gd")
const MeshKit = preload("res://art/mesh_kit.gd")
const RoundKit = preload("res://art/pub/round_kit.gd")
const CLOTH_SHADER := preload("res://art/characters/character_cloth.gdshader")

## 꾸미기 차림(PlayerOutfit.SLOTS 번호): 캐릭터 1 = 준 · 헤어 8 = 앞머리 쓸어올림 · 목 2 = 나비넥타이 ·
## 옷 색 7 = 흰색(조끼 무늬가 덮어 쓴다) · 바지 1 = 차콜 일자.
## 콧수염은 꾸미기 칸(mustache)을 쓰지 않는다: 꾸미기 콧수염은 승인 얼굴의 입 자리(y 1.372)에 붙어 새 인형 얼굴에서는
## 머리 속에 묻혀 안 보였다(2026-12-04 실측 — 준 얼굴 윗입술 = y 1.45 · z −0.25). 그래서 아래 MUSTACHE_* 자리에 직접 붙인다.
const LOOK := {"character": 1, "hair": 8, "mustache": 0, "neck": 2, "shirt": 7, "pants": 1}
## 콧수염 가운데(뼈대 공간, 준 얼굴 코 밑 윗입술 앞) · 색(준 머리색과 같은 짙은 갈흑).
const MUSTACHE_MIDDLE := Vector3(0.0, 1.449, -0.259)
const MUSTACHE_COLOR := Color("2a2224")
## 준 덧부품 다시 칠하기: [상자(뼈대 공간), 새 색]. 원래 색(황토 accent)에 대한 밝기 비율(음영)은 그대로 둔다.
const ACCENT := Color("d69a3c")
const SHIRT := Color("efe9de")
const VEST := Color("2b2326")
const BUTTON := Color("c9a24f")
const APRON := Color("1e1b1e")
const GARTER := Color("8e2a33")
const TOWEL := Color("ece3cf")
const TOWEL_STRIPE := Color("b23a3a")
## 앞치마: 위·아래 높이, 앞면 가운데 z(바지·상의 밑단 앞면 −0.115 보다 조금 앞), 감싸는 원호 반지름·각도.
const APRON_TOP: float = 0.83
const APRON_BOTTOM: float = 0.36
const APRON_FRONT_Z: float = -0.125
const APRON_RADIUS: float = 0.4
const APRON_ANGLE: float = 26.0
## 위팔 밴드: 어깨→팔꿈치 사이 자리(비율) · 고리 반지름.
const GARTER_ALONG: float = 0.5
const GARTER_RADIUS: float = 0.058

## 조끼 무늬용 상의 메시(원래 메시 → 팔 무게를 구운 메시). 같은 캐릭터 바텐더는 하나를 같이 쓴다.
static var _vest_meshes: Dictionary = {}
static var _vest_material: ShaderMaterial
static var _parts_meshes: Dictionary = {}


## 바텐더 차림을 입힌다. model = 선수와 같은 캐릭터 씬(approved_player.tscn) — CharacterMotion 을 먼저 붙인 뒤 부른다(선수와 같은 순서).
static func dress(model: Node3D) -> void:
	PlayerOutfit.dress(model, LOOK)
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	_vest(model, skeleton)
	_retint_parts(skeleton)
	_mustache(skeleton)
	_garters(skeleton)
	_apron(skeleton)


## 상의를 "흰 셔츠 + 조끼" 무늬로. 상의 메시 정점 색 알파에 팔 뼈(위팔·아래팔·손) 무게를 굽는다.
static func _vest(model: Node3D, skeleton: Skeleton3D) -> void:
	var top := model.find_child("Top_01", true, false) as MeshInstance3D
	if top == null or not (top.mesh is ArrayMesh):
		return
	var base := top.mesh as ArrayMesh
	var key: int = base.get_instance_id()
	if not _vest_meshes.has(key):
		_vest_meshes[key] = _arm_weighted(base, Shoulders.source_of(base), top.skin, skeleton)
	top.mesh = _vest_meshes[key]
	for surface in range(top.mesh.get_surface_count()):
		top.set_surface_override_material(surface, _material())


static func _material() -> ShaderMaterial:
	if _vest_material == null:
		_vest_material = ShaderMaterial.new()
		_vest_material.resource_name = "BartenderVest"
		_vest_material.shader = CLOTH_SHADER
		_vest_material.set_shader_parameter("pattern", 5)
		_vest_material.set_shader_parameter("c_main", SHIRT)
		_vest_material.set_shader_parameter("c_a", VEST)
		_vest_material.set_shader_parameter("c_b", BUTTON)
	return _vest_material


## base 메시를 복사해 정점 색 알파 = 팔 뼈 무게(0 = 몸판, 1 = 소매)로 바꾼 메시.
## 무게는 어깨를 고치기 전 상의(plain)에서 잰다 → 셔츠와 조끼의 경계가 그대로다. 어깨 보정 모양도 같이 베낀다.
static func _arm_weighted(base: ArrayMesh, plain: ArrayMesh, skin: Skin, skeleton: Skeleton3D) -> ArrayMesh:
	var arm_bone: Dictionary = {}
	for bone in range(skeleton.get_bone_count()):
		var name_: String = skeleton.get_bone_name(bone)
		if name_.begins_with("upper_arm") or name_.begins_with("forearm") or name_.begins_with("hand") or name_.begins_with("jx_elbow") \
				or name_.begins_with("jx_fore") or name_.begins_with("jx_wrist"):
			arm_bone[bone] = true
	var result := ArrayMesh.new()
	for shape in range(base.get_blend_shape_count()):
		result.add_blend_shape(base.get_blend_shape_name(shape))
	result.blend_shape_mode = base.blend_shape_mode
	for surface in range(base.get_surface_count()):
		var arrays: Array = base.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var worn: Array = arrays if plain == base else plain.surface_get_arrays(surface)
		var bones: PackedInt32Array = worn[Mesh.ARRAY_BONES] if worn[Mesh.ARRAY_BONES] != null else PackedInt32Array()
		var weights: PackedFloat32Array = worn[Mesh.ARRAY_WEIGHTS] if worn[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		if colors.size() != points.size():
			colors.resize(points.size())
			colors.fill(Color.WHITE)
		var per: int = bones.size() / maxi(points.size(), 1)
		for i in range(points.size()):
			var arm: float = 0.0
			for k in range(per):
				var bind: int = bones[i * per + k]
				var bone: int = bind
				if skin != null and bind < skin.get_bind_count():
					bone = skin.get_bind_bone(bind)
					if bone < 0:
						bone = skeleton.find_bone(skin.get_bind_name(bind))
				if arm_bone.has(bone):
					arm += weights[i * per + k]
			colors[i].a = clampf(arm, 0.0, 1.0)
		arrays[Mesh.ARRAY_COLOR] = colors
		var flags: int = base.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		result.add_surface_from_arrays(base.surface_get_primitive_type(surface), arrays, base.surface_get_blend_shape_arrays(surface), {}, flags)
		result.surface_set_material(surface, base.surface_get_material(surface))
	return result


## 준 캐릭터 덧부품(CharacterLooks 의 "CharacterParts" — 깃·주머니·소매 끝단·헤어가 한 메시)에서
## 황토(accent) 큰 주머니는 조끼색으로, 황토 소매 끝단은 흰 셔츠색으로 다시 칠한 복사본으로 바꾼다(다른 선수가 쓰는 원본은 그대로).
static func _retint_parts(skeleton: Skeleton3D) -> void:
	var parts := skeleton.get_node_or_null("CharacterParts") as MeshInstance3D
	if parts == null or not (parts.mesh is ArrayMesh):
		return
	var base := parts.mesh as ArrayMesh
	var key: int = base.get_instance_id()
	if not _parts_meshes.has(key):
		var result := ArrayMesh.new()
		for surface in range(base.get_surface_count()):
			var arrays: Array = base.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			if colors.size() == points.size():
				for i in range(points.size()):
					var p: Vector3 = points[i]
					var target: Color
					if absf(p.x) >= 0.19 and p.y > 0.99 and p.y < 1.16:
						target = SHIRT
					elif p.x < -0.03 and p.x > -0.15 and p.y > 0.84 and p.y < 1.02 and p.z < -0.06:
						target = VEST
					else:
						continue
					var c: Color = colors[i]
					var shade: float = (c.r / ACCENT.r + c.g / ACCENT.g + c.b / ACCENT.b) / 3.0
					colors[i] = Color(target.r * shade, target.g * shade, target.b * shade, c.a)
				arrays[Mesh.ARRAY_COLOR] = colors
			var flags: int = base.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			result.add_surface_from_arrays(base.surface_get_primitive_type(surface), arrays, [], {}, flags)
			result.surface_set_material(surface, base.surface_get_material(surface))
		_parts_meshes[key] = result
	parts.mesh = _parts_meshes[key]


## 끝이 말려 올라간 콧수염(가운데 → 양옆 → 볼 쪽으로 말림). 머리뼈에 붙여 고개를 따라 움직인다.
static func _mustache(skeleton: Skeleton3D) -> void:
	var head := NpcOutfit.on_bone(skeleton, "head")
	var hair := RoundKit.clay("bartender_mustache", MUSTACHE_COLOR.to_html(false), 0.7)
	var middle: Vector3 = MUSTACHE_MIDDLE
	for side: float in [-1.0, 1.0]:
		var mid := middle + Vector3(side * 0.046, -0.01, 0.014)
		var tip := middle + Vector3(side * 0.084, 0.012, 0.044)
		RoundKit.rod(head, "BartenderMustache", middle + Vector3(side * 0.004, 0, 0), mid, 0.0155, hair, 0.011, 10)
		RoundKit.rod(head, "BartenderMustacheCurl", mid, tip, 0.011, hair, 0.005, 8)


## 위팔 소매 고정 밴드(옛 바텐더의 상징) — 소매 뼈(없으면 위팔 뼈)에 붙여 소매와 같이 움직인다.
static func _garters(skeleton: Skeleton3D) -> void:
	var garter := RoundKit.clay("bartender_garter", GARTER.to_html(false), 0.5)
	for side: String in ["L", "R"]:
		var arm := skeleton.find_bone("upper_arm." + side)
		var below := skeleton.find_bone("forearm." + side)
		if arm < 0 or below < 0:
			continue
		var a: Vector3 = skeleton.get_bone_global_rest(arm).origin
		var b: Vector3 = skeleton.get_bone_global_rest(below).origin
		var band := MeshKit.mesh_node(NpcOutfit.on_bone(skeleton, ("jx_sh_full." if skeleton.find_bone("jx_sh_full." + side) >= 0 else "upper_arm.") + side), "SleeveGarter",
			RoundKit.ring_mesh("bartender_garter", GARTER_RADIUS, RoundKit.rounded_rect_profile(Vector2(0.012, 0.026), 0.005, 3), 22), a.lerp(b, GARTER_ALONG), garter)
		band.basis = _basis_along((b - a).normalized())


## 긴 앞치마(허리 → 무릎 아래, 다리 앞을 크게 감싸는 원호) + 허리끈 + 오른쪽 허리에 꽂은 바 수건. 엉덩이 뼈에 붙인다.
## 바 카운터(높이 1.1 m) 뒤에 서 있어 방에서는 대부분 가린다 — 바 끝이나 카운터 옆에서 보인다.
static func _apron(skeleton: Skeleton3D) -> void:
	var hips := NpcOutfit.on_bone(skeleton, "hips")
	var cloth := RoundKit.clay("bartender_apron", APRON.to_html(false), 0.82)
	var center_z: float = APRON_FRONT_Z + APRON_RADIUS
	var rails: Array = []
	for k in range(11):
		var angle: float = deg_to_rad(lerpf(-APRON_ANGLE, APRON_ANGLE, k / 10.0))
		var out := Vector3(sin(angle), 0, -cos(angle))
		rails.append([Vector3(0, (APRON_TOP + APRON_BOTTOM) / 2.0, center_z) + out * APRON_RADIUS, out, Vector3.UP])
	var profile := RoundKit.rounded_rect_profile(Vector2(0.01, APRON_TOP - APRON_BOTTOM), 0.004, 3)
	MeshKit.mesh_node(hips, "Apron", RoundKit.sweep_mesh("bartender_apron", profile, rails), Vector3.ZERO, cloth)
	# 허리끈: 바지 허리를 한 바퀴 두르는 납작한 고리(앞뒤로 눌린 타원).
	var tie := MeshKit.mesh_node(hips, "ApronTie", RoundKit.ring_mesh("bartender_apron_tie", 0.162, RoundKit.rounded_rect_profile(Vector2(0.01, 0.028), 0.004, 3), 32),
		Vector3(0, APRON_TOP - 0.012, -0.004), cloth)
	tie.scale = Vector3(1.02, 1.0, 0.77)
	# 바 수건: 앞치마 끈 오른쪽(캐릭터 오른쪽 = +X)에 끼워 늘어뜨린 흰 행주 + 빨간 줄 두 개.
	var towel := RoundKit.clay("bartender_towel", TOWEL.to_html(false), 0.95)
	var stripe := RoundKit.clay("bartender_towel_stripe", TOWEL_STRIPE.to_html(false), 0.9)
	var at := Vector3(0.11, APRON_TOP - 0.1, APRON_FRONT_Z - 0.012)
	var piece := MeshKit.rounded_box(hips, "BarTowel", Vector3(0.085, 0.2, 0.012), at, towel, 0.005)
	piece.rotation.z = 0.06
	for k in range(2):
		var line := MeshKit.rounded_box(hips, "BarTowelStripe", Vector3(0.088, 0.012, 0.014), at + Vector3(0, -0.055 - k * 0.028, 0), stripe, 0.004)
		line.rotation.z = 0.06


## +Y 축이 direction 을 보게 돌리는 회전(고리를 팔 방향에 맞춘다).
static func _basis_along(direction: Vector3) -> Basis:
	var up := direction.normalized()
	var side := up.cross(Vector3.FORWARD)
	if side.length() < 0.01:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	return Basis(side, up, side.cross(up).normalized())
