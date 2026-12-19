extends RefCounted
## 펍 색표(2026-12-18 사전 테스터 의견 "캐주얼 게임인데 맵과 다트 머신 색이 칙칙한 펍이라 따로 논다" · "과녁과 카드 테이블이 강조되지 않는다").
##
## [무엇] 방 모양 · 자리 · 조명 위치는 그대로 두고 색만 갈아입힌다. 2026-12-19 세 안 가운데 병초록으로 정했다.
##   같은 날 저녁 의견: "너무 따뜻한 색이다 · 캐릭터와 방 색이 비슷해 구분이 어렵다" → 나무 · 벽을 식히고 조명을 낮췄더니
##   밤 의견: "너무 어둡다. 이전 조명에서 쨍한 느낌만 조금 줄이면 따뜻한 펍이 된다" → 밝기는 예전만큼 돌리고 주황기만 덜었다(화면 진하기 평균 33 → 23).
##   사람 구분은 이렇게 지킨다: 사람 허리 뒤에 오는 판벽은 병초록(살구색 피부의 반대색), 얼굴 뒤에 오는 벽은 밝은 크림색.
##   초록은 판벽 · 테이블 · 러그 · 레인, 의자 가죽은 포도주색.
##   방 생성기(art/pub/room/*.gd)에 적힌 색은 이 표가 덮는다 → 색을 바꿀 때는 여기 LOOK 을 고친다.
##
## [색을 나누는 규칙] 기준 = 사용자가 고른 참고 게임 Double Dealers(경매장).
##   ① 방의 넓은 면(벽 · 천장 · 나무 · 바닥)은 채도를 낮춘 크림색과 호두색이다. 진한 주황 · 노랑은 사람 몫이라 방에 넓게 쓰지 않는다.
##   ② 어두운 곳을 남긴다: 나무 · 무대 · 러그는 짙게, 빛은 벽등 둘레와 테이블 · 과녁에만 고이게. 화면의 1/3 쯤이 어두워야 한다.
##      나무색을 밝게 들어 올리면 안개 낀 듯 번지고, 등을 세게 하면 벽이 하얗게 탄다(2026-12-18 둘을 따로 바꿔 확인).
##   ③ 밝은 색은 과녁 몫이다. 과녁 조명이 가장 희고, 펜던트 · 벽등은 노란 전구색, 방 전체를 채우는 은은한 빛은 옅은 아이보리다.
##      전구색 하나로 방을 다 채우면 모든 것이 주황으로 물들어 쨍해진다(2026-12-19 아침 값) → 채우는 빛만 흰 쪽으로 뺐다.
##
## [칠하는 길 둘]
##   방 그림(pub_game.tscn) = paint(): 메시를 묶기 전에 재질을 이름으로 찾아 복제해 칠한다(원본 자원은 안 고친다). TableView._prepare_pub 이 부른다.
##   실행 중에 만드는 것(다트 머신 · 과녁 · 점수판 틀 · 주크박스) = use(): MeshKit 이 나눠 쓰는 재질의 색을 바꾼다. TableView 가 자식을 만들기 전에 부른다.
## 오락실 테마의 방 그림은 칠하지 않는다(네온 색은 game/lounge/lounge_world.gd 가 칠한다).

const MeshKit = preload("res://art/mesh_kit.gd")

## 색표. 값은 색 글자, 또는 [색, 금속성, 거칠기].
##   room   = 방 그림 재질 이름 → 색       parts  = 물체(노드) 이름 → 색(같은 재질을 쓰는 물체 하나만 따로 칠할 때 — room 보다 먼저)
##   models = 가구 모델(GLB) 재질 이름 → 색  glow   = 빛나는 재질 이름 → [발광 색, 세기]
##   floor  = 마룻바닥 판자 색 [가운데, 밝은, 짙은, 이음매]      labels = 방 안 3D 글자 이름 → 색
##   lights = 전등 색과 세기 배율(table 카드 테이블 등 · board 과녁 등 · wall 벽등 · rest 나머지 등 · fill 방 전체 은은한 빛 — "이름_color" 가 있으면 그 색을 쓴다), ambient = 그늘 색과 세기
##   machine = MeshKit 재질 이름 → 색
##   점수판 바탕은 ScoreDisplay.PALETTES "mahogany", 칠판은 ChalkGuide 에 같은 계열로 적혀 있다.
##   props  = 통 · 상자 · 안주 소품의 밝기 배율
const LOOK: Dictionary = {
	"room": {"PlasterCream": "d9c9a9", "CeilingPlaster": "826b52", "CovePlaster": "d8c8a8", "LeatherTeal": "33493c",
		"ForestPanel": "2d4a3d", "WoodWalnut": "704e39", "WoodDark": "422c21", "WoodPanel": "89654b",
		"AgedBrass": ["c9a05c", 0.4, 0.42], "BarMarble": "d4c7aa", "TableFelt": "356048", "LaneVelvet": "315443",
		"RugTeal": "2a4738", "RugStripe": "b99862", "PoolFelt": "356048", "ChalkBoard": "1c2421",
		"ChalkYellow": "ecd69a", "ChalkBlue": "a9c3c4", "StageWalnut": "382519", "StageWalnutMid": "49311f",
		"StageGroove": "1d120c", "CanopyBand": "315443", "FittingWallpaper": "d8c8a8", "FittingStripe": "d9c9a9",
		"EraserBand": "49311f", "PlayerColor_0": "a8503f", "PlayerColor_1": "4a728a", "PlayerColor_2": "b8924a",
		"PlayerColor_3": "7a628e"},
	"parts": {"Cushion": "6f2b26", "Backrest": "6f2b26", "TableRim": "8d6246", "RimInlay": "c9a05c", "Pedestal": "704e39",
		"BarBody": "573a2a", "BarPanel": "74533e", "ShelfBack": "36241b", "LanePinstripe": "b99862", "Oche": "b99862"},
	"models": {"LeatherTeal": "6f2b26", "LeatherPiping": "c9a05c", "WoodWalnut": "704e39", "WoodPanel": "89654b",
		"WoodDark": "422c21", "AgedBrass": "c9a05c", "CurtainFabric": "6f2b26", "TableFelt": "6f2b26"},
	"glow": {"CovePlaster": ["f4d8ae", 0.05], "CoveGlow": ["f8cf98", 0.95], "WarmLight": ["ffd6a2", 1.15]},
	"labels": {"OcheText": "e6d2a6", "SeatLabel": "e2d4b6", "FridgeSign": "e2d4b6"},
	"machine": {"MachineWalnut": ["8c6148", 0.0, 0.5], "MachineDoor": "704e39", "MachineBackboard": "cfbd9a",
		"BoardMachineCoal": "1d120c", "BoardMachineBronze": ["c9a05c", 0.4, 0.42], "BoardMachineFrame": ["422c21", 0.0, 0.55],
		"BoardMachineSteel": ["948b7c", 0.4, 0.45], "FoldedBluedSteel": ["422c21", 0.1, 0.5], "FoldedGunmetal": ["1d120c", 0.1, 0.5],
		"CatchPatina": "49311f", "ShutterLeft": "704e39", "ShutterRight": "704e39",
		"BoardRim": ["c9a05c", 0.4, 0.42], "WoodWalnut": "704e39", "AgedBrass": ["c9a05c", 0.4, 0.42],
		"MonitorBrass": ["c9a05c", 0.4, 0.42], "jukebox_wood": "315443", "jukebox_plinth": "422c21",
		"jukebox_inset": "d9c9a9", "jukebox_grille": "1d120c"},
	"floor": ["785841", "826049", "66482f", "462f1f"],
	"lights": {"color": "ffd6a8", "board_color": "fff4e4", "fill_color": "fff0dc", "table": 1.9, "board": 1.2, "wall": 2.1, "rest": 1.5, "fill": 1.55},
	"ambient": ["b7a38b", 0.41, "15100c"],
	"props": 0.95,
}

## 실행 중에 만드는 머신 · 과녁 · 주크박스 재질의 색을 맞춘다. TableView 가 자식을 만들기 전에 부른다.
static func use() -> void:
	MeshKit.dye(LOOK.machine)


## 방 그림(Pub)을 칠한다. 메시 묶기(StaticBatch) 전에 부른다 — 묶은 뒤에는 물체 이름으로 나눠 칠할 수 없다.
static func paint(pub: Node3D) -> void:
	_paint(pub, LOOK, {})


## made = 이번에 만든 복제 재질("원본 번호|색" → 재질). 같은 색은 한 재질을 나눠 써야 메시가 예전만큼 묶인다.
static func _paint(node: Node, spec: Dictionary, made: Dictionary) -> void:
	# 바텐더(캐릭터)와 창 밖 거리는 그대로 둔다.
	if node.scene_file_path.contains("/characters/") or node.name == "Outside":
		return
	if node is MeshInstance3D:
		_paint_mesh(node, spec, made)
	elif node is Label3D:
		var tone: Variant = (spec.labels as Dictionary).get(_plain_name(node))
		if tone != null:
			(node as Label3D).modulate = Color(str(tone))
	elif node is Light3D and spec.has("lights"):
		_paint_light(node, spec.lights)
	elif node is WorldEnvironment and spec.has("ambient"):
		var world := node as WorldEnvironment
		var environment := world.environment.duplicate() as Environment
		environment.ambient_light_color = Color(str(spec.ambient[0]))
		environment.ambient_light_energy = float(spec.ambient[1])
		environment.background_color = Color(str(spec.ambient[2]))
		world.environment = environment
	for child in node.get_children():
		_paint(child, spec, made)


static func _paint_mesh(node: MeshInstance3D, spec: Dictionary, made: Dictionary) -> void:
	var material: Material = node.material_override
	if material is StandardMaterial3D:
		var tone: Variant = (spec.parts as Dictionary).get(_plain_name(node), (spec.room as Dictionary).get(material.resource_name))
		var glow: Variant = (spec.glow as Dictionary).get(material.resource_name)
		if tone != null or glow != null:
			node.material_override = _dyed(material, tone, glow, made)
	elif material is ShaderMaterial and material.resource_name == "RoundhouseFloor":
		var key := str(material.get_instance_id())
		if not made.has(key):
			var planks := material.duplicate() as ShaderMaterial
			for i in range(4):
				planks.set_shader_parameter(["oak", "oak_light", "oak_dark", "seam_color"][i], Color(str(spec.floor[i])))
			made[key] = planks
		node.material_override = made[key]
	elif material == null and node.mesh != null:
		# 가구 모델(GLB)은 면마다 재질이 붙어 있고 색이 바탕 그림에 구워져 있다. 그 그림은 명암 차이가 거의 없어 빼고 단색으로 칠한다
		# (주름과 나뭇결은 노멀 그림에 남는다).
		for surface in range(node.mesh.get_surface_count()):
			var base := node.mesh.surface_get_material(surface) as StandardMaterial3D
			if base != null and base.resource_name == "RgPolyVertexColor":
				# 통 · 상자 · 안주는 색이 꼭짓점에 칠해져 있다 → 색은 그대로 두고 밝기만 올린다.
				node.set_surface_override_material(surface, _dyed(base, [Color.WHITE * float(spec.props), base.metallic, base.roughness], null, made))
			elif base != null and (spec.models as Dictionary).has(base.resource_name):
				var plain := _dyed(base, spec.models[base.resource_name], null, made)
				plain.albedo_texture = null
				node.set_surface_override_material(surface, plain)


static func _dyed(base: StandardMaterial3D, tone: Variant, glow: Variant, made: Dictionary) -> StandardMaterial3D:
	var key := "%d|%s|%s" % [base.get_instance_id(), tone, glow]
	if made.has(key):
		return made[key]
	var material := base.duplicate() as StandardMaterial3D
	if tone is Array:
		material.albedo_color = Color(tone[0])
		material.metallic = float(tone[1])
		material.roughness = float(tone[2])
	elif tone != null:
		material.albedo_color = Color(str(tone))
	if glow != null:
		material.emission = Color(str(glow[0]))
		material.emission_energy_multiplier = float(glow[1])
	made[key] = material
	return material


static func _paint_light(light: Light3D, tones: Dictionary) -> void:
	var share: String = "rest"
	if light.name == "SoftFill": share = "fill"
	elif light.name == "BoardSpot": share = "board"
	elif str(light.get_parent().name).begins_with("TablePendant"): share = "table"
	elif str(light.get_parent().name).begins_with("Sconce"): share = "wall"
	light.light_color = Color(str(tones.get(share + "_color", tones.color)))
	light.light_energy *= float(tones[share])


## 물체 이름에서 겹침 번호를 뗀다("WallArch12" → "WallArch", "SeatLabel_3" → "SeatLabel").
static func _plain_name(node: Node) -> String:
	return str(node.name).rstrip("0123456789").trim_suffix("_")
