extends RefCounted
## [부품] 캐릭터 조립 = **인형 + 헤어 부품** — 꾸미기 칸 "캐릭터"·"헤어"(art/characters/player_outfit.gd SLOTS)가 부른다. 디자인 담당 소유.
## class_name 을 만들지 않고 preload 로 부른다(열린 편집기가 새 class_name 을 못 읽어 파스 오류가 나는 함정).
##
## [어떻게] 승인 모델(approved_player.tscn) 하나를 그대로 쓰고 **메시만 갈아 끼운다**. 뼈·관절·키·충돌·눈높이·판정은 그대로다.
##   - 인형 머리(2026-11-28 v3): Body 의 머리 면(승인 모델에 곱슬이 조각된 6만 면)을 **새 각진 로우폴리 머리**(약 2천 2백 면)로 바꾼다.
##     민머리 두개골 + 캐릭터 얼굴형 + 눈·눈동자·코·귀·입·눈썹 조각. 모양은 자료(character_look_data.res heads)에 구워 두었고
##     여기서는 색(LOOKS)만 칠한다. 목 이음새 정점은 승인 모델 것을 그대로 베껴 목과 틈이 없다.
##   - 헤어: 인형 위에 얹는 닫힌 덩어리 부품(HAIRS). 어느 캐릭터에나 끼우고 색은 캐릭터 머리색. 조각 메시(CharacterParts)에 들어간다.
##   - 몸(목·팔·손) → 피부색 셰이더(character_skin.gdshader) + 두툼한 손(_morph_hands) + 목 앞은 얼굴형과 같은 식(_morph_face)
##   - Top_01 · Bottom_01 · Shoes_01 → 옷 색 구역 셰이더(character_cloth.gdshader). 쉬는 자세 좌표를 정점(UV·UV2)에 구워 칠한다.
##   - 체형(_morph): 쉬는 자세 좌표를 조금 밀고 당긴다 — 솜 = 가슴·허리·골반·엉덩이, 온 = 몸통·상완 두툼
##   - 헤어·소맷단·깃 같은 단단한 조각은 한 메시(CharacterParts)로 묶어 뼈대에 붙인다(드로우콜 +1, 조각마다 한 뼈).
##   - 기본 캐릭터 + "캐릭터 기본" 헤어 = 승인 모델 그대로(조각을 붙이지 않는다). 기본 캐릭터에 다른 헤어를 고르면 기본 인형을 쓴다.
##   게임이 찾는 파츠 이름(Body / Top_01 / Bottom_01 / Shoes_01)과 뼈 이름은 바꾸지 않는다.
## [재사용] 같은 캐릭터 메시는 한 번만 만들어 모든 선수·래그돌·꾸미기 방·1인칭 팔이 같이 쓴다(_meshes 캐시, 게임을 끌 때까지).
##   처음 만들 때 시간이 걸리므로(잰 값은 docs/ARCHITECTURE.md) 타이틀 화면에서 prewarm_step()으로 한 조각씩 미리 만든다(app/asset_warmup.gd).
## [되돌리기] apply(model, 0) = 원래 메시로 돌리고 조각을 뗀다(player_outfit.undress 가 부른다).
## 디자인 기준: 승인 모델 얼굴(눈·코·입·턱 자리). 시안 그림은 참고만 한다(저작권). 사진: 바탕화면 darty_캐릭터_디자인/.

const DATA_PATH := "res://art/characters/character_look_data.res"
const LookData = preload("res://art/characters/character_look_data.gd")
const SKIN_SHADER: Shader = preload("res://art/characters/character_skin.gdshader")
const SKIN_SHADER_TWO_SIDED: Shader = preload("res://art/characters/character_skin_two_sided.gdshader")
const CLOTH_SHADER: Shader = preload("res://art/characters/character_cloth.gdshader")
## 경기 선수 몸은 소품 잡기(character_prop_grip.gd)가 손가락 블렌드 셰이프를 붙인 변환본이다 → 캐릭터 몸도 같은 변환을 거친다.
const PropGrip = preload("res://art/characters/character_prop_grip.gd")
const LegWeights = preload("res://art/characters/leg_weights.gd")
const HandShapes = preload("res://art/characters/character_hand_shapes.gd")
const FaceShapes = preload("res://art/characters/face_shapes.gd")
const PoseSafety = preload("res://art/characters/character_pose_safety.gd")
const PointHand = preload("res://art/characters/point_hand_shape.gd")
const POINT_HAND: PointHand = preload("res://art/characters/point_hand_shape.res")
const Joints = preload("res://art/characters/character_joints.gd")
const Shoulders = preload("res://art/characters/character_shoulders.gd")
const Head = preload("res://art/characters/outfit_head.gd")
const Shirts = preload("res://art/characters/outfit_shirts.gd")
## 손바닥 좌표틀(손 두께 변형). 다트 쥐기 자세 파일의 PALM 과 같다.
const PALM: Basis = preload("res://art/characters/approved_dart_grip.gd").PALM

## 꾸미기 "character" 칸 번호 순서(0 = 기본 = 승인 모델 그대로). 새 캐릭터는 맨 뒤에 붙인다(저장된 번호가 바뀌지 않게).
## 이름은 player_outfit.gd SLOTS 의 "character" 줄과 같은 순서다.
const IDS: Array[String] = ["base", "jun", "som", "on"]

## 꾸미기 "hair" 칸 번호 순서(player_outfit.gd SLOTS 의 "hair" 줄과 같은 순서). 0 = 그 캐릭터의 기본 헤어(HAIR_OF).
## 새 헤어는 맨 뒤에 붙인다(저장된 번호가 바뀌지 않게). 모양 = 자료의 kind "hair" 조각(id = 이 키).
const HAIRS: Array[String] = ["", "wavy", "spiky", "bob", "curls", "crew", "pony", "bun", "sweep", "sidebun", "flattop", "bald"]
## 캐릭터마다 기본 헤어. 기본(base)은 헤어 0 이면 승인 모델 그대로라 이 값은 "기본 인형"을 쓸 때만 본다.
## 솜 기본 = 올림머리(bun, 2026-11-28 밤 — 시안의 틀어 올린 머리). 단발(bob)은 꾸미기에서 고를 수 있다.
## 대머리(2026-11-30): 머리카락 조각 대신 정수리를 둥글린 머리(자료 clean.balds)를 쓴다. 몸 메시 키에 이 꼬리표를 붙여 따로 만든다.
const BALD := "~bald"
## 승인 모델 몸 그대로(기본 캐릭터 + 기본 헤어). 모양 · 그림은 같고 팔 가중치만 보조 관절에 맞춘다(character_shoulders.gd refit_arm).
const APPROVED := "approved"
const HAIR_OF: Dictionary = {"base": "wavy", "jun": "sweep", "som": "sidebun", "on": "flattop"}
## 새 헤어 키 → 자료 clean.hairs 의 키.
const CLEAN_HAIR: Dictionary = {"sweep": "jun", "sidebun": "som", "flattop": "on"}
## 헤어 조각의 고정 색(캐릭터 색표에 없는 키) — 포니테일 · 올림머리 머리끈.
const HAIR_FIXED_COLORS: Dictionary = {"tie": "7d2f3c"}
## 인형 머리 색 키(자료 heads.k): 0 피부 · 1 흰자 · 2 눈동자 · 3 입 · 4 눈썹.
const EYE_WHITE := Color("f3f0e9")
const PUPIL := Color("141313")

## 캐릭터 색표(sRGB 16진). skin = 피부 · hair = 머리 · brow = 눈썹 · mouth = 입 · 나머지는 옷 색 구역.
## 피부는 셋이 한눈에 갈리게 밝기를 벌린다(2026-11-27 v2): 준 = 밝은 살구 · 솜 = 따뜻한 황갈 · 온 = 짙은 갈색.
## base = 기본 인형(기본 캐릭터에 다른 헤어를 골랐을 때) — 승인 모델 피부·머리 색 그대로, 옷은 승인 옷.
const LOOKS: Dictionary = {
	"base": {"skin": "e19461", "hair": "3d2216", "brow": "2b1810", "mouth": "4a2219", "shirt": "4c2a40"},
	"jun": {"skin": "eba57a", "hair": "231f22", "brow": "231d20", "mouth": "4e2420",
		"shirt": "4b2441", "inner": "eadfca", "accent": "d69a3c", "pants": "465068", "shoe": "5c2123", "sole": "cdb88f"},
	"som": {"skin": "c18556", "hair": "232a48", "brow": "1b1d30", "mouth": "5a2627",
		"shirt": "ebe1cb", "panel": "4f8985", "pocket": "2c5754", "pants": "272b3f", "turnup": "a9c9b4", "shoe": "23242d", "sole": "17171c"},
	"on": {"skin": "6b3f29", "hair": "a4532a", "brow": "2a140c", "mouth": "2a120c",
		"shirt": "a5392b", "yoke": "ebdfc3", "tab": "5f6f8c", "pants": "4c4744", "shoe": "2b325c", "sole": "151518", "pull": "b5452f"},
}
## 옷 색 구역 셰이더 칸: 부위 → [무늬 번호, c_main 키, c_a 키, c_b 키, 밑창 줄 높이]. 신발은 면마다(0 = 몸통, 1 = 밑창).
## 무늬 번호는 character_cloth.gdshader 의 pattern 과 같다(0 한 색 · 1 준 상의 · 2 솜 상의 · 3 온 상의 · 4 밑창 줄).
const CLOTH: Dictionary = {
	"base": {"Top_01": [0, "shirt"]},
	"jun": {"Top_01": [1, "shirt", "inner", "accent"], "Bottom_01": [0, "pants"],
		"Shoes_01": [[4, "shoe", "sole", "", 0.018], [0, "sole"]]},
	"som": {"Top_01": [2, "shirt", "panel", "pocket"], "Bottom_01": [0, "pants"],
		"Shoes_01": [[0, "shoe"], [0, "sole"]]},
	"on": {"Top_01": [3, "shirt", "yoke"], "Bottom_01": [0, "pants"],
		"Shoes_01": [[4, "shoe", "sole", "", 0.016], [0, "sole"]]},
}
## 원래 텍스처의 피부·머리 평균색(sRGB, 머리 정점 표본 실측). 새 색 / 이 색 = 바꾸는 비율.
const SKIN_REF := Color("e19461")
const HAIR_REF := Color("3d2216")
## 갈아 끼우는 파츠(게임이 찾는 이름 — 바꾸지 않는다).
const PART_NAMES: Array[String] = ["Body", "Top_01", "Bottom_01", "Shoes_01"]
## 원래 메시를 기억해 두는 메타 키 · 조각 노드 이름(1인칭 팔 first_person_arm.gd ARM_PARTS 도 이 이름을 본다).
const BASE_META := &"character_base_mesh"
const PARTS_NODE := "CharacterParts"
## 모자를 쓰면 이마선(outfit_head.gd hat_level) 위의 헤어를 모자 속으로 모은다(_under_hat).
## 테 밑 이만큼(m) 아래부터 서서히 모으고, 모자 속에서는 위로 갈수록 HAT_HAIR_TOP 배까지 좁힌다. 높이는 HAT_HAIR_TALL 을 넘지 않는다.
const HAT_HAIR_BAND: float = 0.032
const HAT_HAIR_TOP: float = 0.66
const HAT_HAIR_TALL: float = 0.088

static var _data: LookData
## 만든 메시(키 "캐릭터/파츠/원본 메시 id" → ArrayMesh). 게임을 끌 때까지 남는다.
static var _meshes: Dictionary = {}
## 재질(키 → Material). 같은 캐릭터·같은 면은 모든 선수가 한 재질을 같이 쓴다(같은 것끼리 한 번에 그려진다).
static var _materials: Dictionary = {}
static var _parts_material: StandardMaterial3D
## 미리 만들기 줄(prewarm_step). [캐릭터, 파츠] 순서.
static var _prewarm_queue: Array = []
static var _prewarm_base: Dictionary = {}
## 0 = 아직 · 1 = 하는 중 · 2 = 끝.
static var _prewarm_state: int = 0
## 파츠별 원본 면 배열(미리 만들기 동안만 들고 있다 — 캐릭터 셋이 같은 원본을 쓰므로 한 번만 꺼낸다).
static var _prewarm_arrays: Dictionary = {}
## 지금 일꾼 스레드가 정점을 계산 중인 일(WorkerThreadPool 번호, 없으면 −1)과 그 일의
## [캐릭터, 파츠, 원본, 결과 면 배열, 손가락 변환 결과(몸만), 뼈마다 감싸는 상자(몸 · 신발), 신발 바깥 점].
static var _prewarm_task: int = -1
static var _prewarm_job: Array = []
## 다음 프레임에 붙일 손가락 변환본 [원래 메시, PropGrip.grip_surfaces 결과].
static var _prewarm_grip: Array = []
## 손가락 변환에 쓰는 승인 모델 스킨·손 쉬는 자세(PropGrip.hand_rests). 미리 만들기 동안만 들고 있다.
static var _prewarm_skin: Skin
static var _prewarm_rests: Array = []
## 조각 메시를 일꾼 스레드에서 만들 때 쓰는 뼈 이름 → 스킨 번호 표(_bind_table).
static var _prewarm_binds: Dictionary = {}
static var _prewarm_cloth: Skin
## 쓰러질 때 쓰는 몸 · 신발 치수를 일꾼 스레드에서 함께 재기 위한 표(파츠 → PoseSafety.bind_table)와 발 뼈 번호.
static var _prewarm_tables: Dictionary = {}
static var _prewarm_feet := PackedInt32Array()
## 손 두께 변형(_morph_hands)에 쓰는 손바닥 좌표틀 [오른손 → 손바닥, 손바닥 → 오른손, 왼손 → 손바닥, 손바닥 → 왼손].
## 승인 모델 뼈의 쉬는 자세에서 한 번 구한다(_hand_frames, 메인 스레드). 스레드는 읽기만 한다.
static var _palm: Array = []


## 칸 번호 → 캐릭터 키(범위 밖이면 가장 가까운 번호).
static func id_at(index: int) -> String:
	return IDS[clampi(index, 0, IDS.size() - 1)]


## 캐릭터 칸 index · 헤어 칸 hair_index → 헤어 키(0 = 그 캐릭터의 기본 헤어).
static func hair_id(index: int, hair_index: int) -> String:
	var chosen: String = HAIRS[clampi(hair_index, 0, HAIRS.size() - 1)]
	return chosen if chosen != "" else str(HAIR_OF[id_at(index)])


## 인형을 쓰는가: 기본 캐릭터 + 기본 헤어만 승인 모델 그대로다.
static func uses_doll(index: int, hair_index: int) -> bool:
	return not (id_at(index) == "base" and clampi(hair_index, 0, HAIRS.size() - 1) == 0)


## model(PlayerLook.character 로 만든 승인 캐릭터)에 캐릭터 index · 헤어 hair_index 를 입힌다. 이미 입은 것은 바꿔 끼운다.
##   hat_on  모자를 쓰는가(헤어 윗부분을 모자 속으로 눌러 넣는다)
##   shirt_color   꾸미기 옷(player_outfit.gd shirt_look): null = 캐릭터 옷 그대로 · Color = 옷 색(같은 색인 깃 조각도 바꾼다) · 표 = 무늬 옷(outfit_shirts.gd).
static func apply(model: Node3D, index: int, hat_on: bool = false, shirt_color: Variant = null, hair_index: int = 0) -> void:
	var id: String = id_at(index)
	var hair: String = hair_id(index, hair_index)
	var doll: bool = uses_doll(index, hair_index)
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var sleeved: bool = false
	for part_name: String in PART_NAMES:
		var instance := model.find_child(part_name, true, false) as MeshInstance3D
		if instance == null or not (instance.mesh is ArrayMesh):
			continue
		# 경기 선수 몸은 소품 잡기가 손가락 셰이프를 붙인 변환본이다(PlayerView: 모션 → 차림 순서).
		# 원래 메시를 기준으로 캐릭터 몸을 만들고, 다시 같은 변환을 붙인다 — 안 붙이면 손가락 셰이프가 없어
		# 매 프레임 set_blend_shape_value 오류가 쏟아지고(2026-11-27 실측 4천 번+) 프레임이 64 → 42 fps 로 떨어졌다.
		var current := instance.mesh as ArrayMesh
		var gripped: bool = current.has_meta(PropGrip.SOURCE_META)
		if not instance.has_meta(BASE_META):
			instance.set_meta(BASE_META, current.get_meta(PropGrip.SOURCE_META) if gripped else current)
		var base: ArrayMesh = instance.get_meta(BASE_META)
		# 기본 캐릭터는 몸(머리) · 바지 · 상의를 새 메시로, 신발은 승인 모델 그대로 쓴다.
		var chosen: ArrayMesh = base
		if doll and part_name == "Body" and _clean_body():
			Joints.install(skeleton, instance)
		if part_name == "Bottom_01" and (doll or id == "base") and _clean_body():
			Joints.install_legs(skeleton, instance)
		if id == "base" and ((part_name == "Top_01" and _own_top()) or (part_name == "Bottom_01" and _clean_body())):
			chosen = part_mesh(id, part_name, base)
		elif doll and (id != "base" or part_name == "Body"):
			var bald: bool = part_name == "Body" and hair == "bald" and _data_resource().clean.has("balds")
			chosen = part_mesh(id + BALD if bald else id, part_name, base)
		elif part_name == "Body" and Shoulders.data() != null:
			Joints.install(skeleton, instance)
			chosen = part_mesh(APPROVED, part_name, base)
		if gripped and skeleton != null:
			chosen = PropGrip.grip_mesh(chosen, instance.skin, skeleton)
		if part_name == "Top_01" and Shoulders.fits_top(chosen, id):
			Shoulders.install(skeleton, instance)
			chosen = Shoulders.fitted_top(chosen, id)
			sleeved = true
		instance.mesh = chosen
		if part_name == "Body":
			# 손가락 변환본의 머리 · 얼굴은 몸 아래 조각이다(character_prop_grip.gd attach_pieces).
			PropGrip.attach_pieces(instance)
		if part_name == "Bottom_01":
			# 바짓단 위쪽은 발이 아니라 정강이를 따라간다(art/characters/leg_weights.gd, 2026-12-02).
			instance.mesh = LegWeights.fixed_mesh(instance.mesh as ArrayMesh, instance.skin, skeleton)
			# 바지 스타일(player_outfit._fit_pants)은 지금 캐릭터의 바지에서 폭·색을 바꾼다.
			instance.set_meta("wardrobe_base_mesh", instance.mesh)
	if skeleton == null:
		return
	var old := skeleton.get_node_or_null(PARTS_NODE)
	if old != null:
		# 바로 떼어 낸다(지우는 중인 조각을 같은 프레임에 다시 찾지 않게).
		skeleton.remove_child(old)
		old.queue_free()
	model.set_meta("character", id)
	model.set_meta("hair", hair if doll else "")
	var body := model.find_child("Body", true, false) as MeshInstance3D
	# 승인 모델 그대로인 기본 캐릭터도 목밴드 조각은 두른다(목과 옷 사이가 벌어져 보이던 것, 2026-12-24).
	if body == null or body.skin == null or not (doll or _data_resource().clean.extras.has(id)):
		return
	var parts := MeshInstance3D.new()
	parts.name = PARTS_NODE
	# 소맷단은 소매 뼈를 따라간다(어깨 자료가 이 상의와 맞을 때만).
	var skin: Skin = Shoulders.cloth_skin(body.skin, skeleton) if sleeved else body.skin
	parts.mesh = _parts_mesh(id, hair if doll else "", hat_on, shirt_color, skin)
	skeleton.add_child(parts)
	parts.skin = skin
	parts.skeleton = parts.get_path_to(skeleton)
	parts.layers = body.layers
	parts.cast_shadow = body.cast_shadow


## 캐릭터 상의 재질의 큰 면(c_main)만 color 로 바꾼 재질(꾸미기 옷 색). 같은 재질·같은 색은 하나를 같이 쓴다.
static func tinted(material: Material, color: Color) -> Material:
	var key: String = "tint/%d/%s" % [material.get_instance_id(), color.to_html()]
	if not _materials.has(key):
		var copy := material.duplicate() as ShaderMaterial
		copy.set_shader_parameter("c_main", color)
		_materials[key] = copy
	return _materials[key]


## id 캐릭터의 part_name 메시(원본 base 에서 한 번만 만든다). 미리 만들기 전에 필요해지면 여기서 바로 만든다.
static func part_mesh(id: String, part_name: String, base: ArrayMesh) -> ArrayMesh:
	var key: String = _mesh_key(id, part_name, base)
	if not _meshes.has(key):
		_data_resource()
		_hand_frames()
		var surfaces: Array = _surface_arrays(base)
		_shape(id, part_name, surfaces)
		_meshes[key] = _assemble(id, part_name, base, surfaces)
	return _meshes[key]


## 1인칭 팔: 기본 캐릭터(승인 모델 그대로)도 손은 새 손을 쓴다. 다른 캐릭터는 이미 새 몸이라 아무것도 하지 않는다.
static func wear_hand(model: Node3D) -> void:
	var body := model.find_child("Body", true, false) as MeshInstance3D
	if body == null or not (body.mesh is ArrayMesh):
		return
	var current := body.mesh as ArrayMesh
	var base: ArrayMesh = body.get_meta(BASE_META) if body.has_meta(BASE_META) else current
	if _clean_body():
		Joints.install(model.find_child("Skeleton3D", true, false) as Skeleton3D, body)
	if (current == base or current == _meshes.get(_mesh_key(APPROVED, "Body", base))) and _data_resource().clean.has("arms"):
		body.mesh = part_mesh("base", "Body", base)


## 기본 캐릭터 상의도 새 자료(clean.tops.base)를 쓰는가(2026-12-24). 승인 상의 58,800면 → 1만 면: 모양은 같고 주름 · 큰 면을 구웠다.
## 옷 무늬 셰이더(character_cloth.gdshader)를 쓰므로 무늬 셔츠도 입을 수 있다.
static func _own_top() -> bool:
	return _data_resource().clean.has("tops") and (_data_resource().clean.tops as Dictionary).has("base")


## 새 팔(보조 관절에 나눠 붙는 팔) 자료가 있는가.
static func _clean_body() -> bool:
	return _data_resource().clean.has("arms")


static func _mesh_key(id: String, part_name: String, base: ArrayMesh) -> String:
	return "%s/%s/%s" % [id, part_name, _resource_key(base)]


## 캐시 키에 쓰는 원본 이름: 파일(또는 장면 속) 경로 — 장면을 다시 읽어 새 객체가 되어도 같은 키다.
## (2026-11-28 실측: 모델을 모두 지운 뒤 다시 만들면 옷 메시·스킨이 새 객체라 객체 번호 키로는 입힐 때마다 메시를 또 만들었다.)
static func _resource_key(resource: Resource) -> String:
	return resource.resource_path if resource.resource_path != "" else str(resource.get_instance_id())


## 게임을 끌 때 일꾼 스레드가 하던 일을 마저 기다린다(app/asset_warmup.gd finish).
static func finish_prewarm() -> void:
	if _prewarm_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_prewarm_task)
		_prewarm_task = -1


## 타이틀 화면에서 매 프레임 부른다(app/asset_warmup.gd). 남은 일이 있으면 true.
## 만드는 것: 캐릭터 3안 × 파츠 4개 + 기본 인형 몸 + 몸의 손가락 변환본(승인 모델 몸 포함 — 경기 시작 때 첫 선수가 만들며 멈추던 것)
##   + 조각 메시(캐릭터 4 × 헤어 6 × 모자 벗음·씀 — 봇이 아무 헤어를 골라도 경기 시작 때 멈추지 않게).
## 무거운 정점 계산(체형·색 구역 좌표·손가락 셰이프, 파츠 하나 20~300 ms)은 일꾼 스레드(WorkerThreadPool)가 하고,
## 메인 스레드는 원본 배열 꺼내기와 메시 붙이기(몇 ms)만 한다 → 타이틀 화면이 끊기지 않는다.
## 스레드는 배열과 읽기 전용 자료(_data·스킨)만 만진다(노드·RenderingServer 를 건드리지 않는다 — 스레드에서 안전).
## 한 번 부를 때 메인 스레드의 무거운 일은 하나만 한다(모델 읽기 / 원본 배열 꺼내기 / 메시 붙이기 중 하나).
static func prewarm_step() -> bool:
	if _prewarm_state == 2:
		return false
	if _prewarm_state == 0:
		_prewarm_state = 1
		var model: Node3D = (load(PlayerLook.CHARACTER_SCENE) as PackedScene).instantiate()
		for part_name: String in PART_NAMES:
			var instance := model.find_child(part_name, true, false) as MeshInstance3D
			if instance != null and instance.mesh is ArrayMesh:
				_prewarm_base[part_name] = instance.mesh
		var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
		var body := model.find_child("Body", true, false) as MeshInstance3D
		if skeleton != null and body != null and body.skin != null and _prewarm_base.has("Body"):
			_prewarm_skin = body.skin
			_prewarm_rests = PropGrip.hand_rests(skeleton)
			_prewarm_queue.append([APPROVED, "Body"])
		if skeleton != null and _palm.is_empty():
			_palm = _palm_frames(skeleton)
		if _prewarm_skin != null:
			# 조각은 apply() 와 똑같이 보조 뼈를 더한 스킨으로 만들어야 뼈 번호와 캐시 키가 맞는다.
			if _clean_body():
				Joints.install(skeleton, body)
			_prewarm_tables["Body"] = PoseSafety.bind_table(skeleton, body.skin)
			var shoes := model.find_child("Shoes_01", true, false) as MeshInstance3D
			if shoes != null and shoes.skin != null:
				_prewarm_tables["Shoes_01"] = PoseSafety.bind_table(skeleton, shoes.skin)
				for foot: String in ["foot.L", "toe.L", "foot.R", "toe.R"]:
					_prewarm_feet.append(skeleton.find_bone(foot))
			_prewarm_cloth = Shoulders.cloth_skin(body.skin, skeleton)
			_prewarm_binds = _bind_table(_prewarm_cloth)
		model.free()
		for id: String in IDS.slice(1):
			for part_name: String in _prewarm_base:
				_prewarm_queue.append([id, part_name])
		if _prewarm_base.has("Top_01") and _own_top():
			_prewarm_queue.append(["base", "Top_01"])
		if _prewarm_base.has("Bottom_01") and _clean_body():
			_prewarm_queue.append(["base", "Bottom_01"])
		# 기본 인형 = 기본 캐릭터 몸(머리만 인형) — 기본 캐릭터에 다른 헤어를 골랐을 때.
		if _prewarm_base.has("Body"):
			_prewarm_queue.append(["base", "Body"])
			if _data_resource().clean.has("balds"):
				for id: String in IDS:
					_prewarm_queue.append([id + BALD, "Body"])
		if _prewarm_base.has("Top_01"):
			for id: String in IDS:
				_prewarm_queue.append(["shoulders", id])
		if _prewarm_skin != null:
			for hat_on: bool in [false, true]:
				for id: String in IDS:
					for hair: String in HAIRS.slice(1):
						_prewarm_queue.append(["parts", id, hair, hat_on])
		# 자료는 메인 스레드에서 미리 읽어 둔다(스레드는 읽기만 한다).
		_data_resource()
		Shoulders.data()
		return true
	if _prewarm_task >= 0:
		if not WorkerThreadPool.is_task_completed(_prewarm_task):
			return true
		WorkerThreadPool.wait_for_task_completion(_prewarm_task)
		_prewarm_task = -1
		var job: Array = _prewarm_job
		_prewarm_job = []
		if job[0] == "parts":
			var parts_key: String = _parts_key(job[1], job[2], job[3], null, _prewarm_cloth)
			# 그 사이 경기가 먼저 만들었으면(_parts_mesh) 그것을 쓴다.
			if not _meshes.has(parts_key):
				_meshes[parts_key] = _parts_from_arrays(job[4])
			return true
		if job[0] == "shoulders":
			if not Shoulders.is_fitted(job[2], job[1]):
				Shoulders.keep_top(job[2], job[1], job[4])
			return true
		var key: String = _mesh_key(job[0], job[1], job[2])
		# 그 사이 경기가 먼저 만들었으면(part_mesh) 그것을 쓴다.
		if not _meshes.has(key):
			_meshes[key] = _assemble(job[0], job[1], job[2], job[3])
		var source: ArrayMesh = _meshes[key]
		PoseSafety.keep_boxes(source, job[5])
		PoseSafety.keep_outlines(source, job[6])
		if not (job[4] as Array).is_empty():
			# 손가락 변환본은 다음 프레임에 붙인다(한 프레임에 무거운 일 하나).
			_prewarm_grip = [source, job[4]]
		return true
	if not _prewarm_grip.is_empty():
		var plain: ArrayMesh = _prewarm_grip[0]
		if not PropGrip.meshes.has(plain.get_instance_id()):
			PropGrip.meshes[plain.get_instance_id()] = PropGrip.assemble_grip(plain, _prewarm_grip[1])
		_prewarm_grip = []
		return true
	while not _prewarm_queue.is_empty():
		var job: Array = _prewarm_queue.pop_front()
		if job[0] == "parts":
			if _meshes.has(_parts_key(job[1], job[2], job[3], null, _prewarm_cloth)):
				continue
			_prewarm_job = ["parts", job[1], job[2], job[3], []]
			_prewarm_task = WorkerThreadPool.add_task(_prewarm_parts_work.bind(_prewarm_job), false, "캐릭터 조각 미리 만들기")
			return true
		if job[0] == "shoulders":
			var top: ArrayMesh = _prewarm_base["Top_01"]
			if job[1] != "base" or _own_top():
				top = part_mesh(job[1], "Top_01", top)
			if not Shoulders.fits_top(top, job[1]) or Shoulders.is_fitted(top, job[1]):
				continue
			_prewarm_job = ["shoulders", job[1], top, top.surface_get_arrays(0), []]
			_prewarm_task = WorkerThreadPool.add_task(_prewarm_shoulder_work.bind(_prewarm_job), false, "상의 어깨 미리 만들기")
			return true
		var base: ArrayMesh = _prewarm_base[job[1]]
		var grip: bool = job[1] == "Body" and _prewarm_skin != null
		if _meshes.has(_mesh_key(job[0], job[1], base)) and not (grip and PropGrip.meshes.has((_meshes[_mesh_key(job[0], job[1], base)] as ArrayMesh).get_instance_id())):
			continue
		if not _prewarm_arrays.has(job[1]):
			_prewarm_arrays[job[1]] = _surface_arrays(base)
		_prewarm_job = [job[0], job[1], base, [], [], {}, {}]
		_prewarm_task = WorkerThreadPool.add_task(_prewarm_work.bind(_prewarm_job, _prewarm_arrays[job[1]], grip), false, "캐릭터 메시 미리 만들기")
		return true
	# 다 만들었다 — 원본 배열·스킨은 놓아 준다(메모리).
	_prewarm_state = 2
	_prewarm_arrays.clear()
	_prewarm_base.clear()
	_prewarm_skin = null
	_prewarm_cloth = null
	_prewarm_rests = []
	_prewarm_binds = {}
	_prewarm_tables = {}
	return false


## 일꾼 스레드: 원본 면 배열(source, 읽기만)을 복사해 정점을 계산하고 job[3] 에 담는다.
## 정점 배열은 그 자리에서 고치므로 꼭 새로 복사한다(원본은 다음 캐릭터도 쓴다). 인형 머리는 새 배열로 통째로 바꾼다.
## grip 이면 그 결과에 손가락 셰이프를 계산해 job[4] 에 담는다.
static func _prewarm_work(job: Array, source: Array, grip: bool) -> void:
	var out: Array = job[3]
	for surface in range(source.size()):
		var arrays: Array = (source[surface] as Array).duplicate()
		arrays[Mesh.ARRAY_VERTEX] = (source[surface][Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
		out.append(arrays)
	_shape(job[0], job[1], out)
	if _prewarm_tables.has(job[1]):
		job[5] = PoseSafety.boxes_of(out, _prewarm_tables[job[1]])
		if job[1] == "Shoes_01":
			job[6] = PoseSafety.outlines_of(out, _prewarm_tables[job[1]], _prewarm_feet)
	if grip:
		job[4] = PropGrip.grip_surfaces(out, _prewarm_skin, _prewarm_rests)


## 일꾼 스레드: 조각 메시 배열(job = ["parts", 캐릭터, 헤어, 모자, 결과]). 메시 붙이기는 메인 스레드(_parts_from_arrays).
static func _prewarm_parts_work(job: Array) -> void:
	job[4] = _parts_arrays(job[1], job[2], job[3], null, _prewarm_binds)


## 일꾼 스레드: 상의 어깨 보정(job = ["shoulders", 캐릭터, 상의, 면 배열, 결과]).
static func _prewarm_shoulder_work(job: Array) -> void:
	job[4] = Shoulders.top_shapes(job[3], job[1])


# ─────────────────────────────── 몸(피부·머리 그림) ───────────────────────────────

static func _data_resource() -> LookData:
	if _data == null:
		_data = load(DATA_PATH) as LookData
		HandShapes.arms = _data.clean.get("arms", {})
		FaceShapes.heads = _data.clean.get("heads", {})
		if not HandShapes.arms.is_empty():
			HandShapes.arms.shapes["point"] = {"v": POINT_HAND.v, "n": POINT_HAND.n}
	return _data


## 원본 메시의 면별 정점 배열(메인 스레드에서 꺼낸다).
static func _surface_arrays(base: ArrayMesh) -> Array:
	var surfaces: Array = []
	for surface in range(base.get_surface_count()):
		surfaces.append(base.surface_get_arrays(surface))
	return surfaces


## 정점 계산만 한다(메인 스레드든 일꾼 스레드든 같은 결과). surfaces 를 그 자리에서 바꾼다. _data 는 미리 읽혀 있어야 한다.
static func _shape(key: String, part_name: String, surfaces: Array) -> void:
	var id: String = key.trim_suffix(BALD)
	if id == APPROVED:
		_soften(part_name, surfaces)
		if Shoulders.fits_arm(surfaces[0]):
			surfaces[0] = Shoulders.refit_arm(surfaces[0])
		# 승인 머리에도 눈꺼풀(평소에는 접혀 안 보인다).
		for arrays: Array in surfaces:
			var parts: PackedByteArray = FaceShapes.head_keys((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
			if not parts.is_empty():
				FaceShapes.add_lids(arrays, parts)
		return
	for surface in range(surfaces.size()):
		if part_name == "Body":
			_shape_body(id, surface, surfaces[surface], id != key)
		else:
			_shape_cloth(id, part_name, surface, surfaces[surface])


## 승인 모델 면의 빛 방향값을 부드럽게 구운 것(clean.soft)으로 바꾼다. 점 자리는 그대로라 모양은 안 변한다.
static func _soften(part_name: String, surfaces: Array) -> void:
	var soft: Array = (_data.clean.get("soft", {}) as Dictionary).get(part_name, [])
	var same: bool = soft.size() == surfaces.size()
	for surface in range(mini(soft.size(), surfaces.size())):
		if (soft[surface] as PackedVector3Array).size() == (surfaces[surface][Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			surfaces[surface][Mesh.ARRAY_NORMAL] = soft[surface]
		else:
			same = false
	# 아래 두 표는 정점 번호로 적혀 있다. 모델이 다시 나와 점 수가 달라졌으면 쓰지 않는다.
	if part_name != "Body" or not same:
		return
	# 목 피부의 들쭉날쭉한 밑동을 목밴드 속으로 넣는다(clean.neck_tuck: 면 번호 → [정점 번호, 새 자리]).
	var tuck: Dictionary = _data.clean.get("neck_tuck", {})
	for surface: int in tuck:
		var verts: PackedVector3Array = surfaces[surface][Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = tuck[surface][0]
		for k in range(order.size()):
			verts[order[k]] = tuck[surface][1][k]
		surfaces[surface][Mesh.ARRAY_VERTEX] = verts
	# 턱 밑에서 머리 뼈와 목 뼈가 뚝 갈리던 것을 고르게 잇는다(고개를 숙이면 그 줄이 찢어졌다).
	# clean.neck_weights: 면 번호 → [정점 번호, 뼈 번호 4개씩, 무게 4개씩].
	var weigh: Dictionary = _data.clean.get("neck_weights", {})
	for surface: int in weigh:
		var bones: PackedInt32Array = surfaces[surface][Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = surfaces[surface][Mesh.ARRAY_WEIGHTS]
		var ids: PackedInt32Array = weigh[surface][0]
		for k in range(ids.size()):
			for q in range(4):
				bones[ids[k] * 4 + q] = weigh[surface][1][k * 4 + q]
				weights[ids[k] * 4 + q] = weigh[surface][2][k * 4 + q]
		surfaces[surface][Mesh.ARRAY_BONES] = bones
		surfaces[surface][Mesh.ARRAY_WEIGHTS] = weights
	# 코 · 아랫입술의 꺾인 모서리는 면마다 점을 따로 갖는다. 점 하나를 같이 쓰면 앞면 빛이 옆면으로 번져 모서리가 톱니처럼 보였다.
	var split: Dictionary = _data.clean.get("edge_split", {})
	for surface: int in split:
		_split_edges(surfaces[surface], split[surface])


## 점을 베껴 맨 뒤에 붙이고(앞 번호는 그대로) 삼각형 꼭짓점 몇 개를 새 점으로 돌린다. 모양은 안 변한다.
## split = [베낄 점 번호, 바꿀 삼각형 꼭짓점 자리, 그 자리의 새 번호, 새 점의 빛 방향].
static func _split_edges(arrays: Array, split: Array) -> void:
	var from: PackedInt32Array = split[0]
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for slot: int in range(Mesh.ARRAY_INDEX):
		if arrays[slot] == null:
			continue
		var values: Variant = arrays[slot]
		if slot == Mesh.ARRAY_NORMAL:
			values = values.duplicate()
			values.append_array(split[3])
		else:
			var stride: int = values.size() / count
			for source: int in from:
				values.append_array(values.slice(source * stride, (source + 1) * stride))
		arrays[slot] = values
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for k in range((split[1] as PackedInt32Array).size()):
		index[split[1][k]] = split[2][k]
	arrays[Mesh.ARRAY_INDEX] = index


## 계산한 배열로 메시를 붙이고 재질을 단다(메인 스레드).
static func _assemble(key: String, part_name: String, base: ArrayMesh, surfaces: Array) -> ArrayMesh:
	var id: String = key.trim_suffix(BALD)
	var result := ArrayMesh.new()
	for surface in range(surfaces.size()):
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surfaces[surface], [], {}, base.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		var material: Material
		if id == APPROVED:
			material = base.surface_get_material(surface)
		elif part_name == "Body":
			# 인형 머리로 바뀐 면(정점 수가 원본과 다르다) = 정점 색 재질. 나머지 면 = 피부색 셰이더(기본 인형도 — 목이 머리와 같은 단색).
			var doll_head: bool = surface == _data.head_surface and (surfaces[surface][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() != base.surface_get_array_len(surface)
			if doll_head:
				material = _doll_head_material()
			else:
				material = _skin_material(id, surface, base.surface_get_material(surface))
		elif id == "base" and part_name != "Top_01":
			material = base.surface_get_material(surface)
		else:
			material = _cloth_material(id, part_name, surface)
		result.surface_set_material(surface, material)
	return result


## 몸: 머리 면은 인형 머리(자료 heads)로 통째로 바꾸고, 나머지 면(목·몸·팔·손)은 체형·목 앞 얼굴형·손 두께를 민다.
static func _shape_body(id: String, surface: int, arrays: Array, bald: bool = false) -> void:
	var data: LookData = _data
	if _clean(id):
		if surface == data.head_surface:
			_clean_head(id, arrays, bald)
			return
		if surface in [1, 3, 4]:
			_blank(arrays)      # 목 잇기 조각 3장은 새 머리·목 한 장이 대신한다.
			return
		if surface == 0:
			_clean_arms(id, arrays)
			return
	if surface == data.head_surface:
		if (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == data.head_vertex_count and data.heads.has(id):
			_doll_head(id, arrays)
			return
		push_warning("캐릭터 조립: 승인 모델 머리 정점 수가 자료와 달라 인형 머리를 건너뜁니다(character_look_data.res 를 다시 만드세요).")
	arrays[Mesh.ARRAY_VERTEX] = _morph(id, "Body", arrays[Mesh.ARRAY_VERTEX])


## 인형 머리: 승인 모델 머리 면(arrays)을 자료의 새 머리로 바꾼다(그 자리에서 배열을 갈아 끼운다).
##   v6(2026-11-28 밤): 얼굴은 승인 모델 면을 그대로(좌우 거울 대칭) 쓰고 두피만 둥근 인형 머리 — 정점을 나눠 쓴다(i 번호 목록).
##   뼈 가중치: w(정점마다 승인 모델 원본 정점 번호)가 있으면 그것을, 없으면(v5 자료) 이음새 정점은 그 원래 정점 것을,
##   나머지는 머리 뼈 하나(head_rigid_src 정점 것)를 베낀다.
##   이음새 법선(seam ≥ 0)은 원래 것을 베낀다 → 목과 빛이 끊기지 않는다.
##   색: 정점 색 키(0 피부 · 1 흰자 · 2 눈동자 · 3 입 · 4 눈썹) → 캐릭터 색(sRGB). 알파 = 거칠기(눈은 조금 반짝).
static func _doll_head(id: String, arrays: Array) -> void:
	var head: Dictionary = _data.heads[id]
	var points: PackedVector3Array = head["v"]
	var normals: PackedVector3Array = (head["n"] as PackedVector3Array).duplicate()
	var keys: PackedByteArray = head["k"]
	var seam: PackedInt32Array = head["seam"]
	var bone_src: PackedInt32Array = head.get("w", PackedInt32Array())
	var old_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var old_bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var old_weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride: int = old_bones.size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var look: Dictionary = LOOKS[id]
	var palette: Array[Color] = [Color(str(look.skin)), EYE_WHITE, PUPIL, Color(str(look.mouth)), Color(str(look.brow))]
	for k in range(palette.size()):
		palette[k].a = HEAD_ROUGHNESS[k]
	var count: int = points.size()
	var colors := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var shared: bool = head.has("i")
	var index: PackedInt32Array = head["i"] if shared else PackedInt32Array()
	colors.resize(count)
	bones.resize(count * stride)
	weights.resize(count * stride)
	if not shared:
		index.resize(count)
	for i in range(count):
		colors[i] = palette[mini(keys[i], palette.size() - 1)]
		var src: int = seam[i]
		if src >= 0:
			normals[i] = old_normals[src]
		elif not shared:
			src = _data.head_rigid_src
		if shared:
			src = bone_src[i]
		for j in range(stride):
			bones[i * stride + j] = old_bones[src * stride + j]
			weights[i * stride + j] = old_weights[src * stride + j]
		if not shared:
			index[i] = i
	arrays.fill(null)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = index


# ─────────────────────────────── 새 메시(2026-11-30) ───────────────────────────────

static func _clean(id: String) -> bool:
	return not _data.clean.is_empty() and (_data.clean.heads as Dictionary).has(id)


## 음영(0~1) → 살·천·머리카락마다 다른 그늘 색(검게 죽지 않게 살은 따뜻하게, 천은 조금 차갑게).
const SHADE_SKIN := Color(0.60, 0.46, 0.40)
const SHADE_CLOTH := Color(0.56, 0.55, 0.60)
const SHADE_HAIR := Color(0.42, 0.42, 0.48)
## 새 헤어는 윗면이 밝고 아랫면이 어둡게 구워져 있어 전체를 조금 올린다(어두운 머리색에서 큰 면이 읽히게).
const HAIR_LIGHT := 1.35


static func _shade(ao: float, dark: Color) -> Color:
	var t: float = clampf((ao - 0.12) / 0.80, 0.0, 1.0)
	return dark.lerp(Color.WHITE, t)


## 입술 판 색: 윗입술 = 살색에 입색을 이만큼 섞음 · 아랫입술 = 살색에 따뜻한 붉은기.
## [윗입술에 섞는 색, 정도, 아랫입술에 섞는 색, 정도]. 온은 살이 어두워 윗입술은 자줏빛으로, 아랫입술은 밝게 해야 모양이 읽힌다.
const LIPS: Dictionary = {
	"base": ["4a2219", 0.30, "b9543c", 0.20],
	"jun": ["4e2420", 0.30, "b9543c", 0.26],
	"som": ["5a2627", 0.44, "b9543c", 0.20],
	"on": ["2e0d14", 0.42, "c86a4e", 0.34],
}


static func _clean_head(id: String, arrays: Array, bald: bool = false) -> void:
	var head: Dictionary = _data.clean.heads[id]
	var shape: Dictionary = _data.clean.balds[id] if bald else head
	var look: Dictionary = LOOKS[id]
	var palette: Array[Color] = [Color(str(look.skin)), EYE_WHITE, PUPIL, Color(str(look.mouth)), Color(str(look.brow)),
		Color(str(look.skin)).lerp(Color(str(LIPS[id][0])), float(LIPS[id][1])), Color(str(look.skin)).lerp(Color(str(LIPS[id][2])), float(LIPS[id][3]))]
	var keys: PackedByteArray = head.k
	var ao: PackedFloat32Array = shape.ao
	var colors := PackedColorArray()
	colors.resize(keys.size())
	for i in range(keys.size()):
		var c: Color = palette[keys[i]] * _shade(ao[i], SHADE_SKIN if keys[i] != 1 else SHADE_CLOTH)
		c.a = HEAD_ROUGHNESS[keys[i] if keys[i] < 5 else 0]
		colors[i] = c
	arrays.fill(null)
	arrays[Mesh.ARRAY_VERTEX] = shape.v
	arrays[Mesh.ARRAY_NORMAL] = shape.n
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_BONES] = head.b
	arrays[Mesh.ARRAY_WEIGHTS] = head.w
	arrays[Mesh.ARRAY_INDEX] = head.i
	# 눈꺼풀(평소에는 접혀 안 보인다 — 표정은 face_motion.gd).
	var lid: Color = palette[0] * Color(0.90, 0.87, 0.86)
	lid.a = HEAD_ROUGHNESS[0]
	var lash: Color = palette[4]
	lash.a = HEAD_ROUGHNESS[4]
	FaceShapes.add_lids(arrays, keys, lid, lash)


## 면을 비운다(한 점에 모인 삼각형 하나 — 면 번호와 재질 자리는 그대로).
static func _blank(arrays: Array) -> void:
	var bones: PackedInt32Array = (arrays[Mesh.ARRAY_BONES] as PackedInt32Array).slice(0, 4)
	var weights: PackedFloat32Array = (arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).slice(0, 4)
	var p: Vector3 = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)[0]
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	for k in range(3):
		b.append_array(bones)
		w.append_array(weights)
	arrays.fill(null)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([p, p, p])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	arrays[Mesh.ARRAY_BONES] = b
	arrays[Mesh.ARRAY_WEIGHTS] = w
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])


## 팔·손: 승인 팔에 새 손(마디 고리가 있는 짜임)을 이어 붙인 한 장. 체형만 밀고 법선을 다시 구한다(손 모양은 character_hand_shapes.gd).
static func _clean_arms(id: String, arrays: Array) -> void:
	var arm: Dictionary = _data.clean.arms
	var verts: PackedVector3Array = (arm.v as PackedVector3Array).duplicate()
	if id == "som":
		verts = _morph_som(verts, "Body")
	elif id == "on":
		verts = _morph_on(verts)
	arrays.fill(null)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = arm.i
	var grip: Array = Shoulders.arm_weights(arm.b, arm.w)
	arrays[Mesh.ARRAY_BONES] = grip[0]
	arrays[Mesh.ARRAY_WEIGHTS] = grip[1]
	arrays[Mesh.ARRAY_NORMAL] = arm.n
	var ao: PackedFloat32Array = arm.ao[id]
	var colors := PackedColorArray()
	colors.resize(ao.size())
	for i in range(ao.size()):
		colors[i] = _shade(ao[i], SHADE_SKIN)
	arrays[Mesh.ARRAY_COLOR] = colors


static func _clean_cloth(id: String, part_name: String, surface: int, arrays: Array) -> void:
	var tint: PackedFloat32Array
	if part_name == "Shoes_01":
		arrays[Mesh.ARRAY_VERTEX] = _morph(id, part_name, arrays[Mesh.ARRAY_VERTEX])
		tint = _data.clean.shoes[id][surface]
	else:
		var part: Dictionary = _data.clean.tops[id] if part_name == "Top_01" else _data.clean.bottoms[id]
		arrays.fill(null)
		arrays[Mesh.ARRAY_VERTEX] = part.v
		arrays[Mesh.ARRAY_NORMAL] = part.n
		arrays[Mesh.ARRAY_BONES] = part.b
		arrays[Mesh.ARRAY_WEIGHTS] = part.w
		arrays[Mesh.ARRAY_INDEX] = part.i
		tint = part.ao
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var colors := PackedColorArray()
	uv.resize(verts.size())
	uv2.resize(verts.size())
	colors.resize(verts.size())
	for i in range(verts.size()):
		uv[i] = Vector2(verts[i].x, verts[i].y)
		uv2[i] = Vector2(verts[i].z, float(surface))
		colors[i] = _shade(tint[i], SHADE_CLOTH)
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_COLOR] = colors


## 인형 머리 색 키별 거칠기(정점 색 알파): 피부 · 흰자 · 눈동자 · 입 · 눈썹.
const HEAD_ROUGHNESS: Array[float] = [0.86, 0.42, 0.3, 0.7, 0.95]


## 인형 머리 재질(모든 캐릭터가 하나를 같이 쓴다 — 색은 정점에). 몸과 같은 피부 셰이더를 써서 목 이음새 빛이 같다.
static func _doll_head_material() -> Material:
	var key := "skin/doll_head"
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.resource_name = "CharacterDollHead"
		material.shader = SKIN_SHADER
		material.set_shader_parameter("vertex_paint", true)
		_materials[key] = material
	return _materials[key]


static func _skin_material(id: String, surface: int, original: Material) -> Material:
	var key: String = "skin/%s/%d" % [id, surface]
	if _materials.has(key):
		return _materials[key]
	var look: Dictionary = LOOKS[id]
	var source := original as BaseMaterial3D
	var material := ShaderMaterial.new()
	material.resource_name = "CharacterSkin_%s_%d" % [id, surface]
	material.shader = SKIN_SHADER_TWO_SIDED if source != null and source.cull_mode == BaseMaterial3D.CULL_DISABLED else SKIN_SHADER
	if source != null:
		material.set_shader_parameter("albedo_tex", source.albedo_texture)
	material.set_shader_parameter("skin_mul", _linear(Color(look.skin)) / _linear(SKIN_REF))
	material.set_shader_parameter("skin_new", _linear(Color(look.skin)))
	material.set_shader_parameter("hair_new", _linear(Color(look.hair)))
	material.set_shader_parameter("brow_new", _linear(Color(look.brow)))
	material.set_shader_parameter("hair_ref_lum", _linear(HAIR_REF).dot(Vector3(0.2126, 0.7152, 0.0722)))
	# 면 0 = 얼굴·몸 그림(피부와 머리카락이 섞임), 머리 면 = 머리 그림 — 나머지 면(목·팔·손)은 그림 전체가 피부.
	material.set_shader_parameter("all_skin", (surface != 0 or _clean(id)) and surface != _data.head_surface)
	_materials[key] = material
	return material


# ─────────────────────────────── 옷(쉬는 자세 좌표로 색 구역) ───────────────────────────────

## 옷: 체형을 같이 밀고, 쉬는 자세 좌표를 UV(x, y)·UV2(z, 면 번호)에 굽는다(character_cloth.gdshader 가 읽는다).
static func _shape_cloth(id: String, part_name: String, surface: int, arrays: Array) -> void:
	if _clean(id) and (id != "base" or part_name == "Bottom_01" or (part_name == "Top_01" and _own_top())):
		_clean_cloth(id, part_name, surface, arrays)
		return
	var verts: PackedVector3Array = _morph(id, part_name, arrays[Mesh.ARRAY_VERTEX])
	arrays[Mesh.ARRAY_VERTEX] = verts
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	uv.resize(verts.size())
	uv2.resize(verts.size())
	for i in range(verts.size()):
		uv[i] = Vector2(verts[i].x, verts[i].y)
		uv2[i] = Vector2(verts[i].z, float(surface))
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2


static func _cloth_material(id: String, part_name: String, surface: int) -> Material:
	var key: String = "cloth/%s/%s/%d" % [id, part_name, surface]
	if _materials.has(key):
		return _materials[key]
	var look: Dictionary = LOOKS[id]
	var spec: Array = CLOTH[id][part_name]
	if spec[0] is Array:
		spec = spec[mini(surface, spec.size() - 1)]
	var material := ShaderMaterial.new()
	material.resource_name = "CharacterCloth_%s_%s_%d" % [id, part_name, surface]
	material.shader = CLOTH_SHADER
	material.set_shader_parameter("pattern", int(spec[0]))
	for slot in range(1, mini(spec.size(), 4)):
		var color_key: String = str(spec[slot])
		if color_key != "":
			material.set_shader_parameter(["", "c_main", "c_a", "c_b"][slot], Color(look[color_key]))
	if spec.size() > 4:
		material.set_shader_parameter("sole_line", float(spec[4]))
	_materials[key] = material
	return material


# ─────────────────────────────── 체형(쉬는 자세 좌표 변형) ───────────────────────────────
# 모든 파츠(몸·상의·바지·신발)에 같은 변형 장(場)을 써서 옷과 살이 같이 움직인다(서로 뚫지 않게).
# 정면 −Z, 캐릭터 오른쪽 +X, 바닥 y = 0. 관절 높이: 어깨 1.208 · 팔꿈치 0.964 · 손목 0.777 · 골반(다리 뿌리) 0.753 · 무릎 0.385.
# 승인 모델은 옷 속에 몸통 살이 없다(상의·바지가 곧 몸통). 상의 = 0.779~1.0 m 곧은 상자(반폭 0.16) · 바지 위끝 0.828 m.

## 솜 상의 밑단·바지 허리 높이(m). 승인 상의 밑단 0.779 → 0.865(허리선에서 끝나는 짧은 상의),
## 승인 바지 위끝 0.828 → 0.92(허리까지 오는 바지). 상의가 바지 위를 5 cm 덮는다(사이로 빈 속이 보이지 않게).
const SOM_TOP_HEM := Vector2(0.779, 0.865)
const SOM_PANTS_TOP := Vector2(0.828, 0.92)
## 위 두 줄의 기준 높이: 상의는 1.0 m 위(소매·가슴)를, 바지는 0.6 m 아래(허벅지 아래)를 그대로 둔다.
const SOM_TOP_KEEP: float = 1.0
const SOM_PANTS_KEEP: float = 0.6


static func _morph(id: String, part_name: String, verts: PackedVector3Array) -> PackedVector3Array:
	if id == "som":
		verts = _morph_som(verts, part_name)
	elif id == "on":
		verts = _morph_on(verts)
	if part_name == "Body":
		# 목 앞(턱 밑)은 인형 머리 얼굴형과 같은 식 → 이음새가 맞는다. 기본 인형은 승인 몸 그대로(손도).
		verts = _morph_face(id, verts)
		if id != "base":
			verts = _morph_hands(verts)
	return verts


# ─────────────────────────────── 얼굴형 · 손 (2026-11-27 v2) ───────────────────────────────
# 승인 모델 얼굴: 좁은 턱 · 긴 쐐기 코(끝 y 1.48, z −0.295) · 입술선 y 1.43~1.44 · 턱 밑 1.344 · 눈 1.56~1.62.
# 눈·이마·두개골(1.56 m 위)은 건드리지 않는다 → 모자·안경·헤어 자리가 그대로 맞는다.
# 인형 머리(v3)는 이 식을 자료에 구워 두었다(hair_geo.py morph_face — 숫자를 고치면 둘 다) → 여기서는 목 앞 면만 민다.
# 얼굴 앞(z < −0.02)만 민다 → 뒤통수·목 뒤는 그대로. 같은 자리 정점(면 경계)은 같은 함수로 움직여 틈이 생기지 않는다.

## 캐릭터별 얼굴형: [턱 폭(+넓게/−좁게), 턱끝 위아래(m, +위), 턱끝 폭, 볼 볼륨, 코 길이 줄임(0~1), 코 폭].
const FACE: Dictionary = {
	"jun": [-0.05, -0.006, -0.03, 0.0, 0.0, -0.06],   # 길고 좁은 얼굴 · 긴 턱 · 곧은 긴 코
	"som": [0.03, 0.012, 0.12, 0.14, 0.0, 0.0],       # 둥근 볼 · 짧고 둥근 턱 · 코는 다른 캐릭터처럼 높게(2026-11-28 밤 — 예전 0.80 짧은 코)
	"on": [0.16, -0.004, 0.14, 0.0, 0.15, 0.38],      # 넓고 각진 턱 · 넓은 코
}


static func _morph_face(id: String, verts: PackedVector3Array) -> PackedVector3Array:
	if not FACE.has(id):
		return verts
	var f: Array = FACE[id]
	for i in range(verts.size()):
		var p: Vector3 = verts[i]
		# 얼굴 아래쪽(턱 밑 목 1.30 ~ 광대 1.56)·앞쪽만.
		if p.y < 1.30 or p.y > 1.56 or absf(p.x) > 0.2 or p.z > -0.02:
			continue
		var ax: float = absf(p.x)
		var front: float = smoothstep(0.02, 0.12, -p.z)
		# 턱 밑(1.30~1.345)은 목에서 서서히 — 목·깃 쪽은 그대로.
		var under: float = smoothstep(1.30, 1.345, p.y)
		var jaw: float = (1.0 - smoothstep(1.42, 1.54, p.y)) * front * under
		var chin: float = (1.0 - smoothstep(1.36, 1.44, p.y)) * front * under
		var cheek: float = _bump(p.y, 1.38, 1.47, 1.55) * front
		p.x *= 1.0 + float(f[0]) * jaw + float(f[2]) * chin + float(f[3]) * cheek
		p.y += float(f[1]) * chin
		# 코: 가운데 좁은 띠(|x| < 3.5 cm), 콧방울 1.455 ~ 콧등 1.60.
		var nose: float = (1.0 - smoothstep(0.022, 0.036, ax)) * smoothstep(1.455, 1.47, p.y) * (1.0 - smoothstep(1.57, 1.61, p.y))
		if nose > 0.0 and p.z < -0.235:
			p.z = -0.235 + (p.z + 0.235) * (1.0 - float(f[4]) * nose)
		var wide: float = (1.0 - smoothstep(0.03, 0.045, ax)) * _bump(p.y, 1.455, 1.49, 1.56)
		p.x *= 1.0 + float(f[5]) * wide
		verts[i] = p
	return verts


## 손: 승인 손은 손바닥·손가락이 얇아 옆(엄지 쪽·새끼 쪽)에서 보면 납작한 판처럼 보인다(2026-11-27 사용자 피드백).
## 손바닥 좌표(approved_dart_grip.PALM: x = 손가락 가로, y = 손목 → 손끝, z = 손바닥 두께)에서 두께(z)만 키운다.
## 손목(손바닥 y 0 ~ 3.5 cm)은 서서히 — 아래팔과 이어지는 곳은 그대로. 손가락 쥐기 셰이프는 이 모양에서 다시 계산된다.
const HAND_THICKEN: float = 0.35


static func _morph_hands(verts: PackedVector3Array) -> PackedVector3Array:
	if _palm.size() < 4:
		return verts
	for side in [0, 2]:
		var to_palm: Transform3D = _palm[side]
		var from_palm: Transform3D = _palm[side + 1]
		var wrist: Vector3 = from_palm.origin
		for i in range(verts.size()):
			var p: Vector3 = verts[i]
			# 손목에서 25 cm 밖은 바로 건너뛴다(몸 정점 대부분).
			if absf(p.x - wrist.x) > 0.25 or absf(p.y - wrist.y) > 0.25:
				continue
			var q: Vector3 = to_palm * p
			if q.y < 0.0 or q.y > 0.24 or absf(q.x) > 0.13 or absf(q.z) > 0.1:
				continue
			# 두께 가운데: 손바닥은 거의 평평(0.002), 손가락은 안으로 굽어 끝으로 갈수록 손바닥 쪽(0.028).
			var center: float = lerpf(0.002, 0.028, smoothstep(0.12, 0.20, q.y))
			q.z = center + (q.z - center) * (1.0 + HAND_THICKEN * smoothstep(0.0, 0.035, q.y))
			verts[i] = from_palm * q
	return verts


## 손바닥 좌표틀을 한 번 구한다(메인 스레드 — 승인 모델을 잠깐 만든다). 이미 있으면 아무것도 안 한다.
static func _hand_frames() -> void:
	if not _palm.is_empty():
		return
	var model: Node3D = (load(PlayerLook.CHARACTER_SCENE) as PackedScene).instantiate()
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton != null:
		_palm = _palm_frames(skeleton)
	model.free()


## [오른손 → 손바닥, 손바닥 → 오른손, 왼손 → 손바닥, 손바닥 → 왼손] (PropGrip.hand_rests 와 같은 틀).
static func _palm_frames(skeleton: Skeleton3D) -> Array:
	var rests: Array = PropGrip.hand_rests(skeleton)
	var right: Transform3D = (rests[0] as Transform3D) * Transform3D(PALM, Vector3.ZERO)
	var left: Transform3D = (rests[1] as Transform3D) * Transform3D(rests[2], Vector3.ZERO)
	return [right.affine_inverse(), right, left.affine_inverse(), left]


## 솜: 2026-11-27 사용자 "가슴·허리·골반이 너무 남자 같다" → 시안(신규_캐릭터_도안/02_솜)을 다시 보고 고침.
##   시안의 여성 실루엣 = 짧은 상의 + 허리까지 오는 바지 + 잘록한 허리 + 바지 위로 둥근 골반·엉덩이 + 앞으로 나온 가슴.
##   1) 상의 밑단을 허리선으로 올리고 바지 허리를 올린다(파츠마다 높이만 옮김 — 뼈 가중치는 그대로).
##   2) 같은 변형 장으로 허리를 조이고, 골반·엉덩이를 바지 위에서 넓히고, 가슴을 앞으로 낸다.
## 어깨 관절(뼈) 자리는 그대로라 팔 움직임·판정은 같다. 손(A 자세에서 |x| > 0.3)은 건드리지 않는다.
static func _morph_som(verts: PackedVector3Array, part_name: String) -> PackedVector3Array:
	var top_scale: float = (SOM_TOP_KEEP - SOM_TOP_HEM.y) / (SOM_TOP_KEEP - SOM_TOP_HEM.x)
	var pants_scale: float = (SOM_PANTS_TOP.y - SOM_PANTS_KEEP) / (SOM_PANTS_TOP.x - SOM_PANTS_KEEP)
	for i in range(verts.size()):
		var p: Vector3 = verts[i]
		var ax: float = absf(p.x)
		# 변형이 닿는 높이(0.56~1.34 m) 밖 · 손은 바로 건너뛴다(머리 정점 3만 개를 계산하지 않게 — 미리 만들기 시간 절약).
		if ax > 0.3 or p.y <= 0.56 or p.y >= 1.34:
			continue
		# 1) 짧은 상의(몸통 상자만, 소매는 1.0 m 위라 그대로) · 높은 허리 바지.
		if part_name == "Top_01" and p.y < SOM_TOP_KEEP and ax < 0.2:
			p.y = SOM_TOP_KEEP - (SOM_TOP_KEEP - p.y) * top_scale
		elif part_name == "Bottom_01" and p.y > SOM_PANTS_KEEP:
			p.y = SOM_PANTS_KEEP + (p.y - SOM_PANTS_KEEP) * pants_scale
			# 상의 밑단 위(상의 속)로 올라간 바지 허리는 8 % 안으로 — 앞 모서리가 상의를 뚫고 나오지 않게(실측 0.8 mm 뚫림).
			var tuck: float = smoothstep(SOM_TOP_HEM.y - 0.006, SOM_TOP_HEM.y + 0.012, p.y)
			p.x *= 1.0 - 0.08 * tuck
			p.z *= 1.0 - 0.08 * tuck
		# 몸통(팔 제외) 가중치: 가운데 1 → 옆구리 바깥 0.
		var trunk: float = 1.0 - smoothstep(0.17, 0.22, ax)
		# 2) 허리: 갈비 아래부터 상의 밑단·바지 허리띠(0.92 m)까지 점점 잘록하게. 앞뒤도 조금.
		var waist: float = _bump(p.y, 0.80, 0.92, 1.12) * trunk
		p.x *= 1.0 - 0.16 * waist
		p.z *= 1.0 - 0.06 * waist
		# 골반·허벅지 윗부분: 바지 위에서 옆으로 둥글게(가장 넓은 곳 0.75 m).
		var hip: float = _bump(p.y, 0.56, 0.75, 0.88) * (1.0 - smoothstep(0.24, 0.30, ax))
		p.x *= 1.0 + 0.23 * hip
		# 어깨·상완: 어깨 관절(뼈)은 그대로 두고, 상완 둘레(소매와 살 같이)를 팔 축 쪽으로 가늘게 → 어깨선이 좁고 처져 보인다.
		# 몸통 상자(|x| ≤ 0.165)는 건드리지 않는다(팔 축 쪽으로 끌려 나가지 않게). 팔꿈치 쪽(|x| > 0.29)은 이미 0.
		if ax > 0.145:
			var side: float = signf(p.x)
			var joint := Vector3(0.175 * side, 1.208, 0.006)
			var axis: Vector3 = Vector3(0.367 * side, 0.964, 0.028) - joint
			var along: float = (p - joint).dot(axis) / axis.length_squared()
			if along > -0.25 and along < 0.6:
				var on_axis: Vector3 = joint + axis * clampf(along, 0.0, 1.0)
				var radial: Vector3 = p - on_axis
				var fit: float = smoothstep(0.145, 0.200, ax) * (1.0 - smoothstep(0.070, 0.110, radial.length()))
				p = on_axis + radial * (1.0 - 0.13 * _bump(along, -0.25, 0.1, 0.55) * fit)
		# 엉덩이: 뒤(+Z)로 둥글게(양쪽 두 덩이).
		if p.z > 0.0:
			var seat: float = _bump(p.y, 0.60, 0.76, 0.90) * exp(-pow((ax - 0.075) / 0.085, 2.0))
			p.z += 0.06 * seat * smoothstep(0.0, 0.05, p.z)
		# 가슴: 상의 앞 두 덩어리를 앞(−Z)으로, 아래쪽이 더 나오게.
		if p.z < -0.02 and ax < 0.17:
			var chest: float = _bump(p.y, 0.98, 1.09, 1.19) * exp(-pow((ax - 0.068) / 0.055, 2.0))
			p.z -= 0.036 * chest
		verts[i] = p
	return verts


## 온: 몸통(어깨~골반)과 상완을 두툼하게.
static func _morph_on(verts: PackedVector3Array) -> PackedVector3Array:
	for i in range(verts.size()):
		var p: Vector3 = verts[i]
		# 변형이 닿는 높이(몸통 0.76~1.30 m · 상완 0.89~1.33 m) 밖은 건너뛴다.
		if p.y < 0.76 or p.y > 1.33:
			continue
		var trunk: float = _bump(p.y, 0.76, 1.02, 1.30) * (1.0 - smoothstep(0.15, 0.21, absf(p.x)))
		if trunk > 0.0:
			p.x *= 1.0 + 0.055 * trunk
			p.z = -0.004 + (p.z + 0.004) * (1.0 + 0.07 * trunk)
		for side: float in [1.0, -1.0]:
			if p.x * side <= 0.13:
				continue
			var shoulder := Vector3(0.175 * side, 1.208, 0.006)
			var axis: Vector3 = Vector3(0.367 * side, 0.964, 0.028) - shoulder
			var t: float = (p - shoulder).dot(axis) / axis.length_squared()
			if t > -0.15 and t < 1.0:
				var on_axis: Vector3 = shoulder + axis * clampf(t, 0.0, 1.0)
				var radial: Vector3 = p - on_axis
				var fit: float = smoothstep(0.13, 0.19, p.x * side) * (1.0 - smoothstep(0.058, 0.095, radial.length()))
				p = on_axis + radial * (1.0 + 0.16 * _bump(t, -0.1, 0.4, 0.95) * fit)
		verts[i] = p
	return verts


## a~b 사이에서 peak 일 때 1 인 부드러운 언덕(밖은 0).
static func _bump(x: float, a: float, peak: float, b: float) -> float:
	if x <= a or x >= b:
		return 0.0
	var t: float = (x - a) / (peak - a) if x < peak else (b - x) / (b - peak)
	return t * t * (3.0 - 2.0 * t)


# ─────────────────────────────── 덧붙이는 단단한 조각 ───────────────────────────────

## 헤어·소맷단·깃·탭 등을 한 메시로 묶는다. 조각마다 한 뼈에 통째로(가중치 1) 붙는다.
## 헤어 조각(kind "hair")은 헤어 키(hair)로, 캐릭터 조각(kind "extra")은 캐릭터 키(id)로 고른다 → 어느 캐릭터에 어느 헤어든 끼운다.
## 면마다 밝기를 조금 흔들어 낮은 다각형 느낌을 살린다. 1인칭 팔이 오른팔 면만 골라내므로 번호(인덱스) 배열을 갖는다.
static func _parts_mesh(id: String, hair: String, hat_on: bool, shirt_color: Variant, skin: Skin) -> ArrayMesh:
	var key: String = _parts_key(id, hair, hat_on, shirt_color, skin)
	if not _meshes.has(key):
		_data_resource()
		_meshes[key] = _parts_from_arrays(_parts_arrays(id, hair, hat_on, shirt_color, _bind_table(skin)))
	return _meshes[key]


static func _parts_key(id: String, hair: String, hat_on: bool, shirt_color: Variant, skin: Skin) -> String:
	var shirt_key: String = str(shirt_color) if shirt_color is Color else (str(shirt_color.name) if shirt_color is Dictionary else "-")
	return "parts/%s/%s/%s/%s/%s" % [id, hair, hat_on, shirt_key, _resource_key(skin)]


## 뼈 이름 → 스킨 바인드 번호.
static func _bind_table(skin: Skin) -> Dictionary:
	var binds: Dictionary = {}
	for bind in range(skin.get_bind_count()):
		binds[str(skin.get_bind_name(bind))] = bind
	return binds


## 조각 메시의 면 배열(정점 계산만 — 일꾼 스레드에서도 부른다. _data 는 미리 읽혀 있어야 한다).
static func _parts_arrays(id: String, hair: String, hat_on: bool, shirt_color: Variant, binds: Dictionary) -> Array:
	var look: Dictionary = LOOKS[id]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	var clean: bool = _clean(id)
	if clean:
		_clean_parts(id, hair, hat_on, shirt_color, binds, [verts, normals, colors, bones, weights, indices])
	for part: Dictionary in _data.parts:
		var is_hair: bool = str(part.kind) == "hair"
		if clean and not is_hair:
			continue
		if str(part.id) != (hair if is_hair else id) or not binds.has(str(part.bone)):
			continue
		var color_key: String = str(part.color)
		var color := Color(str(look.get(color_key, HAIR_FIXED_COLORS.get(color_key, "ff00ff"))))
		if color_key == "shirt" and shirt_color is Color:
			color = shirt_color
		var bind: int = binds[str(part.bone)]
		var points: PackedVector3Array = part.v
		if hat_on and is_hair:
			points = _under_hat(points)
		var triangles: PackedInt32Array = part.t
		var shade: float = float(part.shade)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(part.bone) + str(points.size()))
		for k in range(0, triangles.size(), 3):
			var a: Vector3 = points[triangles[k]]
			var b: Vector3 = points[triangles[k + 1]]
			var c: Vector3 = points[triangles[k + 2]]
			var n: Vector3 = (c - a).cross(b - a)
			if n.length_squared() < 1e-14:
				continue
			n = n.normalized()
			var lit: float = 1.0 + rng.randf_range(-shade, shade)
			var face := Color(color.r * lit, color.g * lit, color.b * lit)
			for point: Vector3 in [a, b, c]:
				indices.append(verts.size())
				verts.append(point)
				normals.append(n)
				colors.append(face)
				bones.append_array([bind, 0, 0, 0])
				weights.append_array([1.0, 0.0, 0.0, 0.0])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


## 새 헤어·깃·소맷단: 매끈한 법선과 음영을 갖고, 천 조각은 밑의 옷과 같은 뼈 가중치로 같이 휜다.
static func _clean_parts(id: String, hair: String, hat_on: bool, shirt_color: Variant, binds: Dictionary, out: Array) -> void:
	var look: Dictionary = LOOKS[id]
	var head_bind: int = int(binds.get("head", 0))
	var list: Array = (_data.clean.extras.get(id, []) as Array).duplicate()
	if CLEAN_HAIR.has(hair):
		list.append(_data.clean.hairs[CLEAN_HAIR[hair]])
	for order in range(list.size()):
		var part: Dictionary = list[order]
		var is_hair: bool = not part.has("b")
		var key: String = "hair" if is_hair else str(part.color)
		var color := Color(str(look.get(key, HAIR_FIXED_COLORS.get(key, "ff00ff"))))
		if key == "shirt" and shirt_color is Color:
			color = shirt_color
		elif shirt_color is Dictionary and not is_hair:
			var dyed: Variant = Shirts.part_color(shirt_color, id, order)
			if dyed is String:
				continue
			if dyed is Color:
				color = dyed
		var points: PackedVector3Array = part.v
		if hat_on and is_hair:
			points = _under_hat(points)
		var ao: PackedFloat32Array = part.ao
		var first: int = (out[0] as PackedVector3Array).size()
		var shades := PackedColorArray()
		shades.resize(points.size())
		for i in range(points.size()):
			shades[i] = color * _shade(ao[i], SHADE_HAIR if is_hair else SHADE_CLOTH) * (HAIR_LIGHT if is_hair else 1.0)
			shades[i].a = 1.0
		out[0].append_array(points)
		out[1].append_array(part.n)
		out[2].append_array(shades)
		if is_hair:
			# 머리카락은 모두 머리 뼈 하나에 붙는다(빈 배열은 0 으로 채워진다).
			var binds_of := PackedInt32Array()
			var weights_of := PackedFloat32Array()
			binds_of.resize(points.size() * 4)
			weights_of.resize(points.size() * 4)
			for i in range(0, binds_of.size(), 4):
				binds_of[i] = head_bind
				weights_of[i] = 1.0
			out[3].append_array(binds_of)
			out[4].append_array(weights_of)
		else:
			var grip: Array = Shoulders.cuff_weights(part.b, part.w, binds)
			out[3].append_array(grip[0])
			out[4].append_array(grip[1])
		var order_of: PackedInt32Array = (part.i as PackedInt32Array).duplicate()
		if first > 0:
			for i in range(order_of.size()):
				order_of[i] += first
		out[5].append_array(order_of)


## 면 배열 → 메시(메인 스레드).
static func _parts_from_arrays(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if arrays.size() == Mesh.ARRAY_MAX and not (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, _parts_shared_material())
	return mesh


## 모자 밑으로 들어갈 머리: 모자는 이마선에 비스듬히 걸친다(outfit_head.gd HAT_*). 그 면 위의 헤어는 모자 속 타원 안으로 모으고
## 낮게 누른다. 면 아래의 옆 · 뒤 머리와 묶음머리는 그대로 보인다.
static func _under_hat(points: PackedVector3Array) -> PackedVector3Array:
	var result := points.duplicate()
	for i in range(result.size()):
		var p: Vector3 = result[i]
		var above: float = p.y - Head.hat_level(p.z)
		if above <= -HAT_HAIR_BAND:
			continue
		var flat := Vector2(p.x / Head.HAT_RADII.x, (p.z - Head.HAT_Z) / Head.HAT_RADII.y)
		var reach: float = flat.length()
		var limit: float = lerpf(0.985, HAT_HAIR_TOP, clampf(above / HAT_HAIR_TALL, 0.0, 1.0))
		if reach > limit:
			flat *= lerpf(reach, limit, smoothstep(-HAT_HAIR_BAND, -0.004, above)) / reach
		p.x = flat.x * Head.HAT_RADII.x
		p.z = Head.HAT_Z + flat.y * Head.HAT_RADII.y
		if above > 0.0:
			p.y += HAT_HAIR_TALL * (1.0 - exp(-above / HAT_HAIR_TALL)) - above
		result[i] = p
	return result


static func _parts_shared_material() -> StandardMaterial3D:
	if _parts_material == null:
		_parts_material = StandardMaterial3D.new()
		_parts_material.resource_name = "CharacterParts"
		_parts_material.vertex_color_use_as_albedo = true
		_parts_material.vertex_color_is_srgb = true
		_parts_material.roughness = 0.9
		_parts_material.metallic_specular = 0.3
		_parts_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		# 검은 머리가 어두운 벽에 묻히지 않게 가장자리에 등 빛을 얹는다(몸 · 옷은 character_rim.gdshaderinc).
		_parts_material.rim_enabled = true
		_parts_material.rim = 0.4
		_parts_material.rim_tint = 0.35
	return _parts_material


static func _linear(color: Color) -> Vector3:
	var value: Color = color.srgb_to_linear()
	return Vector3(value.r, value.g, value.b)
