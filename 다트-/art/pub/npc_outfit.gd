extends RefCounted
## NPC 의상 부품(주스 가게 직원) + 선수 꾸미기가 같이 쓰는 모자·안경·콧수염. 2026-11-08, 디자인 담당 소유.
##
## [2026-12-04] 손님 NPC 를 모두 지우며 손님 옷(비니·야구 모자 손님)을 지웠고, 바텐더는 새 캐릭터 차림
##   (art/pub/bartender_look.gd)으로 바꿔 옛 점토 조끼·셔츠 앞판·어깨 수건·중절모 차림(_bartender)을 지웠다.
##   아래 2026-11-08 설명의 바텐더 부분은 기록으로 남긴다.
##
## 사용자 지적 "바텐더는 의상과 디테일이 살아 있어야 해. 다른 캐릭터들과 구분이 가능해야 하거든":
##   다른 작업자가 캐릭터를 Tripo 리깅 캐릭터(art/characters/rigged/tripo_character.glb, 텍스처 입힌 모델)로 바꾸면서
##   예전 "셔츠 재질 색 바꾸기"(Ref_Shirt_Plum)와 안경 부품(Accessory_Glasses)이 없어졌다 → NPC 가 선수와 똑같이 보였다.
##   → 캐릭터 GLB 는 건드리지 않고, 뼈(BoneAttachment3D)에 점토 부품을 붙여 옷을 입힌다.
##     바텐더 = 중절모(볼러) · 콧수염 · 나비넥타이 · 조끼(단추) · 소매 고정 밴드 · 어깨 수건 · 긴 앞치마.
##     주스 직원 = 야구 모자 + 가슴 앞치마(가게 색). 손님 = 비니·야구 모자·안경 중 골라 쓴다.
##
## 치수는 Tripo 캐릭터를 잰 값이다(2026-11-08, 뼈대 공간 m · 정면 = −Z):
##   몸통 앞면 z ≈ −0.05(허리)~+0.01(가슴 위) · 뒷면 z ≈ 0.21 · 몸통 반폭 0.16~0.20 · 어깨 위 y 1.30
##   얼굴 앞면 z ≈ −0.23(y 1.41 코) · 머리 꼭대기 y 1.78 · 머리 가운데 x ≈ −0.025
##   캐릭터 모델을 바꾸면 이 숫자들을 다시 재야 한다(재는 법: 몸통 메시 꼭짓점을 높이 띠별로 x·z 최소/최대).
## 부품은 실행 중에만 만든다(NpcIdle._ready). 펍 생성물(pub_game.tscn)에는 저장되지 않는다(캐릭터 인스턴스 안이라).

const MeshKit = preload("res://art/mesh_kit.gd")
const RoundKit = preload("res://art/pub/round_kit.gd")

## 0 = 옷 없음(예전 이름 GUEST) · 1 = 바텐더(art/pub/bartender_look.gd 가 입힌다) · 2 = 주스 가게 직원.
## (3 · 4 = 비니·야구 모자 손님은 2026-12-04 지웠다. 번호는 pub_game.tscn 에 저장되므로 앞 번호를 바꾸지 않는다.)
enum Outfit { NONE, BARTENDER, JUICE_VENDOR }

## 머리 가운데(뼈대 공간) — 모자를 씌우는 축.
const HEAD_AXIS := Vector3(-0.025, 0.0, 0.0)
## 모자 밑면 높이(머리 꼭대기 1.78 보다 조금 아래 → 머리에 얹혀 보인다).
const HAT_BASE_Y: float = 1.70
## 머리가 앞뒤로 길다(앞뒤 0.40m · 좌우 0.36m) → 모자를 앞뒤로 이만큼 늘려 머리카락이 뚫고 나오지 않게.
const HAT_DEPTH_SCALE: float = 1.12
## 승인 모델(approved_player.tscn)의 가슴 앞면은 위 Tripo 치수보다 앞·위에 있다 → 가슴에 붙는 옷 부품을 이만큼 옮긴다.
const APPROVED_CHEST_OFFSET := Vector3(0, 0.035, -0.09)


## model(캐릭터 씬)에 outfit 의상을 입힌다. accent = 주스 직원 가게 색. glasses = 안경. 바텐더는 bartender_look.gd 가 입힌다.
static func dress(model: Node3D, outfit: int, accent: Color, glasses: bool) -> void:
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	match outfit:
		Outfit.JUICE_VENDOR:
			_juice_vendor(model, skeleton, accent)
	if glasses:
		_glasses(_fit_head(model, skeleton, "eyes", Vector3(HEAD_AXIS.x, 1.57, -0.245)))



## 승인 모델의 눈·머리·입 기준점에 기존 의상 부품을 맞춘다.
static func _fit_head(model: Node3D, skeleton: Skeleton3D, kind: String, origin: Vector3) -> Node3D:
	var head := _on_bone(skeleton, "head")
	var anchors: Dictionary = model.get_meta("face_anchors", {})
	if not anchors.has(kind):
		return head
	var fit := Node3D.new()
	fit.name = "Fit_" + kind
	var amount: float = model.get_meta("hat_fit_scale" if kind == "hat" else "face_fit_scale", 1.0)
	var target: Vector3 = anchors[kind]
	fit.transform = Transform3D(Basis.from_scale(Vector3.ONE * amount), target - origin * amount)
	head.add_child(fit)
	return fit


## 뼈 하나에 붙는 "의상 받침" 노드. 이 노드 아래 좌표 = 뼈대 공간(쉬는 자세 기준)이라 위 치수표 숫자를 그대로 쓴다.
## 뼈가 움직이면(몸짓) 받침째 따라 움직인다.
static func _on_bone(skeleton: Skeleton3D, bone: String) -> Node3D:
	var index: int = skeleton.find_bone(bone)
	if index < 0:
		return skeleton
	var holder_name := "Outfit_" + bone.replace(".", "_")
	var existing := skeleton.get_node_or_null(holder_name) as BoneAttachment3D
	if existing != null:
		return existing.get_child(0) as Node3D
	var attach := BoneAttachment3D.new()
	attach.name = holder_name
	attach.bone_name = bone
	skeleton.add_child(attach)
	var rest := Node3D.new()
	rest.name = "Rest"
	rest.transform = skeleton.get_bone_global_rest(index).affine_inverse()
	attach.add_child(rest)
	return rest


static func _clay(key: String, color: String, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	return RoundKit.clay("outfit_" + key, color, rough, metal)


# ─────────────────────── 선수 꾸미기에서도 쓰는 부품(art/characters/player_outfit.gd) ───────────────────────
# 2026-11-15 꾸미기 방: 바텐더 모자·콧수염과 손님 모자·안경을 선수도 고를 수 있게 따로 부를 수 있는 함수로 뺐다.
# head = on_bone(skeleton, "head") 가 돌려준 받침(뼈대 공간 좌표).

## 뼈 받침(선수 꾸미기가 부른다). 같은 뼈는 받침 하나를 같이 쓴다.
static func on_bone(skeleton: Skeleton3D, bone: String) -> Node3D:
	return _on_bone(skeleton, bone)


static func cap(head: Node3D, accent: Color) -> void:
	_cap(head, accent)


static func beanie(head: Node3D, accent: Color) -> void:
	_beanie(head, accent)


static func glasses(head: Node3D) -> void:
	_glasses(head)


## 중절모(볼러): 둥근 머리 + 말린 챙 + 빨간 띠. 살짝 기울여 쓴다.
static func bowler(head: Node3D) -> void:
	var hat_root := Node3D.new()
	hat_root.name = "BowlerHat"
	hat_root.position = HEAD_AXIS + Vector3(0, HAT_BASE_Y, 0.0)
	hat_root.rotation = Vector3(-0.08, 0, 0.06)
	hat_root.scale = Vector3(1, 1, HAT_DEPTH_SCALE)
	head.add_child(hat_root)
	var felt := _clay("bowler", "1e1b20", 0.55)
	var crown := RoundKit.rounded_profile(PackedVector2Array([Vector2(0, -0.012), Vector2(0.17, -0.012), Vector2(0.235, -0.004), Vector2(0.25, 0.012),
		Vector2(0.215, 0.016), Vector2(0.178, 0.026), Vector2(0.182, 0.09), Vector2(0.162, 0.15), Vector2(0.1, 0.185), Vector2(0, 0.192)]), 0.02, 3)
	RoundKit.lathe(hat_root, "Bowler", crown, Vector3.ZERO, felt, 36)
	MeshKit.mesh_node(hat_root, "BowlerBand", RoundKit.ring_mesh("outfit_bowler_band", 0.18, RoundKit.rounded_rect_profile(Vector2(0.01, 0.032), 0.004, 3), 36),
		Vector3(0, 0.046, 0), _clay("bowler_band", "7d1d26", 0.5))


## 콧수염(끝이 말려 올라간 손잡이 모양): 코끝 바로 아래 윗입술 앞 → 양옆 → 볼 쪽으로 말려 올라감.
static func mustache(head: Node3D) -> void:
	# 코가 길게 아래로 내려온 얼굴이라 코끝(z −0.23)보다 안쪽(윗입술 z ≈ −0.2)에 붙인다.
	var hair := _clay("mustache", "3a2418", 0.7)
	var middle := Vector3(-0.012, 1.372, -0.205)
	for side: float in [-1.0, 1.0]:
		var mid := middle + Vector3(side * 0.045, -0.01, 0.012)
		var tip := middle + Vector3(side * 0.08, 0.012, 0.04)
		RoundKit.rod(head, "Mustache", middle + Vector3(side * 0.006, 0, 0), mid, 0.016, hair, 0.012, 10)
		RoundKit.rod(head, "MustacheCurl", mid, tip, 0.012, hair, 0.006, 8)


## 다리 앞을 둥글게 감싸는 앞치마(아래 y0 → 위 y1). 몸 앞면(z −0.085)을 지나는 큰 원호(반지름 0.35m, ±25°)라
## 옆 가장자리도 다리 앞에 남는다(작은 원호면 다리가 앞치마 옆을 뚫고 나왔다).
static func _curved_apron(parent: Node3D, name_: String, y0: float, y1: float, cloth: Material) -> MeshInstance3D:
	var radius: float = 0.35
	var center_z: float = -0.085 + radius
	var rails: Array = []
	for k in range(9):
		var angle: float = deg_to_rad(lerpf(-25.0, 25.0, k / 8.0))
		var out := Vector3(sin(angle), 0, -cos(angle))
		rails.append([Vector3(0, (y0 + y1) / 2.0, center_z) + out * radius, out, Vector3.UP])
	var profile := RoundKit.rounded_rect_profile(Vector2(0.012, y1 - y0), 0.005, 3)
	return MeshKit.mesh_node(parent, name_, RoundKit.sweep_mesh("outfit_apron_%.2f_%.2f" % [y0, y1], profile, rails), Vector3.ZERO, cloth)


# ─────────────────────────────── 주스 가게 직원 ───────────────────────────────

static func _juice_vendor(model: Node3D, skeleton: Skeleton3D, accent: Color) -> void:
	_cap(_fit_head(model, skeleton, "hat", Vector3(HEAD_AXIS.x, HAT_BASE_Y, 0.0)), accent)
	var chest := _on_bone(skeleton, "chest")
	if model.has_meta("face_anchors"):
		# 승인 모델은 가슴이 기존 모델보다 앞쪽에 있다 → 가슴판·목끈을 그만큼 옮긴다.
		var fitted_chest := Node3D.new()
		fitted_chest.name = "ApprovedApron"
		fitted_chest.position = APPROVED_CHEST_OFFSET
		chest.add_child(fitted_chest)
		chest = fitted_chest
	var cloth := RoundKit.clay("outfit_juice_apron_" + accent.to_html(false), accent.to_html(false), 0.85)
	# 가슴 앞치마: 아래 치마(허리 앞) + 가슴판(위로 갈수록 몸에 붙게 뒤로 기운다) + 목끈 두 줄 + 앞주머니.
	_curved_apron(_on_bone(skeleton, "hips"), "ApronSkirt", 0.47, 0.9, cloth)
	# 가슴판: 위가 몸 쪽(+Z)으로 눕게 기울인다(rotation.x 양수 = 위쪽이 뒤로). 몸통 앞면(1.0m −0.045 → 1.18m −0.005)보다 1.5cm 앞.
	var bib := MeshKit.rounded_box(chest, "ApronBib", Vector3(0.22, 0.25, 0.012), Vector3(0, 1.06, -0.062), cloth, 0.012)
	bib.rotation.x = 0.25
	var pocket := _clay("juice_pocket", "f3efe2", 0.9)
	MeshKit.rounded_box(_on_bone(skeleton, "hips"), "ApronPocket", Vector3(0.16, 0.08, 0.008), Vector3(0, 0.74, -0.097), pocket, 0.006)
	for side: float in [-1.0, 1.0]:
		RoundKit.rod(chest, "ApronStrap", Vector3(side * 0.1, 1.17, -0.012), Vector3(side * 0.07, 1.29, 0.07), 0.009, cloth, -1.0, 6)


# ─────────────────────────────── 모자 · 안경 ───────────────────────────────

## 야구 모자: 둥근 머리 + 앞(−Z) 챙 + 꼭대기 단추.
static func _cap(head: Node3D, accent: Color) -> void:
	var root := Node3D.new()
	root.name = "Cap"
	root.position = HEAD_AXIS + Vector3(0, HAT_BASE_Y - 0.01, 0.0)
	root.scale = Vector3(1, 1, HAT_DEPTH_SCALE)
	head.add_child(root)
	var cloth := RoundKit.clay("outfit_cap_" + accent.to_html(false), accent.to_html(false), 0.75)
	var dome := RoundKit.rounded_profile(PackedVector2Array([Vector2(0, 0), Vector2(0.19, 0), Vector2(0.185, 0.07), Vector2(0.14, 0.135), Vector2(0, 0.155)]), 0.03, 3)
	RoundKit.lathe(root, "CapDome", dome, Vector3.ZERO, cloth, 32)
	# 챙: 앞(−Z)으로 길게 + 앞 끝이 아래로 숙인다(rotation.x 음수 = 앞 끝이 내려감). 짧으면 앞에서 베레모처럼 보였다.
	var visor := MeshKit.mesh_node(root, "CapVisor", RoundKit.rounded_slab_mesh(Vector2(0.26, 0.2), 0.012, 0.07), Vector3(0, 0.0, -0.25), cloth)
	visor.rotation.x = -0.22
	MeshKit.mesh_node(root, "CapButton", RoundKit.sphere_mesh(0.016, 10), Vector3(0, 0.155, 0), cloth)


## 비니(털모자): 둥근 머리 + 접은 단 + 방울.
static func _beanie(head: Node3D, accent: Color) -> void:
	var root := Node3D.new()
	root.name = "Beanie"
	root.position = HEAD_AXIS + Vector3(0, HAT_BASE_Y - 0.05, 0.0)
	root.scale = Vector3(1.03, 1, HAT_DEPTH_SCALE)
	head.add_child(root)
	var knit := RoundKit.clay("outfit_beanie_" + accent.to_html(false), accent.to_html(false), 0.97)
	var dome := RoundKit.rounded_profile(PackedVector2Array([Vector2(0, 0), Vector2(0.195, 0), Vector2(0.19, 0.08), Vector2(0.15, 0.16), Vector2(0, 0.19)]), 0.04, 3)
	RoundKit.lathe(root, "BeanieDome", dome, Vector3.ZERO, knit, 32)
	MeshKit.mesh_node(root, "BeanieCuff", RoundKit.ring_mesh("outfit_beanie_cuff", 0.197, RoundKit.rounded_rect_profile(Vector2(0.03, 0.06), 0.012, 3), 32), Vector3(0, 0.03, 0), knit)
	MeshKit.mesh_node(root, "BeaniePom", RoundKit.sphere_mesh(0.045, 12), Vector3(0, 0.2, 0), _clay("beanie_pom", "f1ece0", 0.98))


## 둥근 안경: 테 두 개 + 코다리 + 다리(귀 쪽으로).
static func _glasses(head: Node3D) -> void:
	var frame := _clay("glasses", "2a2420", 0.4, 0.3)
	# 눈 가운데 y 1.57 · 머리 가운데에서 좌우 ±0.1 · 큰 눈알(반지름 ≈0.045)이 앞으로 튀어나와 테를 그 앞(z −0.245)에 둔다(2026-11-08 미리보기에서 잼).
	var eye_y: float = 1.57
	var eye_x: float = 0.1
	var front_z: float = -0.245
	var lens: float = 0.056
	for side: float in [-1.0, 1.0]:
		var center := Vector3(HEAD_AXIS.x + side * eye_x, eye_y, front_z)
		var rim := MeshKit.mesh_node(head, "GlassesRim", RoundKit.ring_mesh("outfit_glasses_rim", lens, RoundKit.circle_profile(0.006, 6), 24), center, frame)
		rim.rotation.x = PI / 2
		RoundKit.rod(head, "GlassesTemple", center + Vector3(side * lens, 0.0, 0.0), Vector3(HEAD_AXIS.x + side * 0.19, eye_y - 0.01, -0.03), 0.005, frame, -1.0, 6)
	var inner: float = eye_x - lens
	RoundKit.rod(head, "GlassesBridge", Vector3(HEAD_AXIS.x - inner, eye_y + 0.01, front_z), Vector3(HEAD_AXIS.x + inner, eye_y + 0.01, front_z), 0.005, frame, -1.0, 6)
