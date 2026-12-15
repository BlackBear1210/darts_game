extends "res://art/pub/room/room_kit.gd"
## 조명: 펜던트 · 벽등 · 과녁 스포트라이트 · 방 환경(WorldEnvironment — 안개·빛 번짐·SSAO).
## 디자인 담당 소유(2026-11-17 game_room_builder.gd 에서 나눔). 장면 안 묶음 = Lights.
## 펜던트·벽등 부품 함수(_pendant·_sconce)는 여러 모듈이 같이 써서 room_kit.gd 에 있다. 전등 규칙은 build_lighting 머리 주석.

## 줄 펜던트 세기(다트 홀 · 손님 테이블 · 당구등 — 바 줄은 0.4) · 벽등 세기(2026-12-12 조명 정리안: 단계마다 한 값).
const ROW_LIGHT := 0.5
const WALL_LIGHT := 0.3
## 뒷벽 벽등 x: 「창(−2.4) · 라운지 점수판(−0.3) · 창(1.8)」 무리 양옆 빈 칸 가운데.
## [2026-12-14 사용자 "테이블 뒤 점수판이 조명이랑 겹쳤다"] 예전 오른쪽 등(x −0.1)이 두 창 사이 칸 = 라운지 점수판
## (TableView.LOUNGE_SCORES_X · 폭 약 1.3m · 높이 1.4~3.2m) 한가운데에 달려 점수판 앞을 가렸다.
## 점수판은 벽 칸 고정물로 등록돼 있지 않아 그 칸이 비어 보였다 → 뒷벽에 등을 더 달 때도 두 창 사이 칸은 쓰지 않는다(tests/test_game_look.gd).
const BACK_SCONCES_X: Array[float] = [-4.9, 3.67]

## 환경(배경색·주변광·톤·SSAO)과 조명. 다트판에 가장 밝은 흰 스포트라이트(기획 2-6), 나머지는 주황빛 펜던트·벽등·코브 빛.
## 2026-11-08: 화면 공간 접촉 그림자(SSAO)를 켠다 — 가구가 바닥·벽에 "붙어" 보이게 하는 점토 느낌의 핵심(요청서 2장 "부드러운 접촉 그림자").
static func build_lighting(p: Node3D) -> void:
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("182924")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c4b59c")
	env.ambient_light_energy = 0.36
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_hdr_threshold = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 0.9
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	env.ssao_detail = 0.4
	world.environment = env
	p.add_child(world, true)
	var fill := DirectionalLight3D.new()
	fill.name = "SoftFill"
	fill.rotation_degrees = Vector3(-55, -25, 0)
	fill.light_color = Color("ffe2b6")
	fill.light_energy = 0.2
	p.add_child(fill, true)
	var ceiling: float = TableView.CEILING_HEIGHT
	var table: Vector3 = TableView.TABLE_CENTER
	# 등 다는 규칙 — 2026-11-08 사용자 "전등이 너무 무규칙적" → 높이 · 크기 규칙,
	# 2026-12-12 사용자 "펍 안 조명들이 너무 무작위로 배치된 느낌"(조명 정리안을 고름) → "가구마다 등 하나" 대신 세 겹으로 묶는다:
	#   ① 주인공: 과녁 스포트 · 과녁 무대 핀 · 카드 테이블 등만 밝고 그림자.
	#   ② 줄 펜던트: 바 3 · 다트 홀 3 · 라운지 가운데 줄(카드 테이블 · 손님 테이블 · 당구등)만. 세기는 줄마다 하나(바 0.4 · 나머지 0.5).
	#   ③ 벽 빛: 같은 높이(2.55m) · 같은 세기(WALL_LIGHT) 벽등. 뒷벽에 한 쌍을 더하고, 안락의자 옆은 천장 등 대신 낮은 스탠드.
	#   혼자 떨어져 있던 등 3개(소파 위 · 입구 앞 · 오른쪽 귀퉁이)와 당구대 동그란 등 둘은 뺐다.
	#   높이: 라운지 펜던트는 모두 갓 아래 끝 LOUNGE_PENDANT_Y(3.2m), 다트 홀은 HALL_PENDANT_Y 한 줄.
	#   크기: 카드 테이블만 큰 갓(1.3), 바 줄은 작은 갓(0.75), 나머지는 모두 0.9.
	# 카드 테이블 등(요청서: 최하단 3.2m 이상). 오락실에서도 남는 유일한 펜던트라 이름 앞머리가 다르다("TablePendant").
	_pendant(p, Vector3(table.x, LOUNGE_PENDANT_Y, table.z), ceiling, 1.05, 7.5, true, 1.3, "TablePendant")
	# 다트 홀: 투척선 뒤 한 줄(가운데 + 양옆 같은 간격). 레인 위에는 달지 않는다.
	for x: float in [-3.6, 0.0, 3.6]:
		_pendant(p, Vector3(x, HALL_PENDANT_Y, HALL_PENDANT_Z), ceiling, ROW_LIGHT, 6.0, false, 0.9)
	# 바: 바 길이를 셋으로 똑같이 나눈 줄(작은 갓).
	var bar: AABB = TableView.BAR_BOX
	for i in range(3):
		_pendant(p, Vector3(bar.get_center().x - 0.1, LOUNGE_PENDANT_Y, bar.position.z + bar.size.z * (i + 0.5) / 3.0), ceiling, 0.4, 4.5, false, 0.75)
	_pendant(p, Vector3(TableView.NPC_TABLE_BOX.get_center().x, LOUNGE_PENDANT_Y, TableView.NPC_TABLE_BOX.get_center().z), ceiling, ROW_LIGHT, 5.5, false, 0.9)
	_pool_lamp(p, ceiling)
	_floor_lamp(p)
	# 뒷벽 벽등 한 쌍(창 · 점수판 · 창 무리 양옆 빈 칸). 다른 벽등과 같은 높이 · 세기.
	for x: float in BACK_SCONCES_X:
		_sconce(p, Vector3(x, 2.55, _faces().back_z), Vector3(0, 0, -1), WALL_LIGHT)
	# 벽등: 벽 칸 나누기에서 고정물이 없는 칸 가운데(다트 홀 양옆 · 라운지 오른쪽 벽).
	for wall: Dictionary in _walls():
		if not bool(wall.sconces):
			continue
		for bay: Dictionary in wall.bays:
			if not (bay.fixture as Dictionary).is_empty() or float(bay.to) - float(bay.from) < 0.9:
				continue
			var u: float = (float(bay.from) + float(bay.to)) / 2.0
			var at: Vector2 = wall.from + wall.along * u
			var inward: Vector2 = wall.inward
			_sconce(p, Vector3(at.x, 2.55, at.y), Vector3(inward.x, 0, inward.y), WALL_LIGHT)
	var spot := SpotLight3D.new()
	spot.name = "BoardSpot"
	spot.position = Vector3(TableView.BOARD_CENTER.x, ceiling - 0.2, TableView.BOARD_CENTER.z + 1.8)
	spot.light_color = Color("ffe6c4")
	spot.light_energy = 2.2
	spot.spot_range = 5.5
	spot.spot_angle = 32
	spot.spot_attenuation = 0.6
	spot.shadow_enabled = true
	# 아직 장면 트리 밖이라 look_at 대신 방향 행렬을 직접 만든다(조명은 -Z 쪽을 비춘다).
	spot.basis = Basis.looking_at(TableView.BOARD_CENTER - spot.position)
	p.add_child(spot, true)


## 당구등(2026-12-12 조명 정리안): 동그란 펜던트 둘 대신 당구대 긴 쪽(z)을 따라 긴 놋쇠 갓 하나 + 아래 빛 띠 + 천장 줄 둘.
## 빛은 한 등 안에 둘(당구대 양 끝). 이름 앞머리 "Pendant" — 오락실은 이 묶음도 뺀다(lounge_world._trim_arcade).
static func _pool_lamp(p: Node3D, ceiling: float) -> void:
	var lamp := Node3D.new()
	lamp.name = "Pendant_Pool"
	p.add_child(lamp, true)
	var pool: Vector3 = TableView.POOL_TABLE_BOX.get_center()
	var at := Vector3(pool.x, LOUNGE_PENDANT_Y + 0.1, pool.z)
	MeshKit.rounded_box(lamp, "PoolHood", Vector3(0.36, 0.14, 1.75), at, _brass(), 0.03)
	MeshKit.rounded_box(lamp, "PoolHoodTop", Vector3(0.22, 0.05, 1.6), at + Vector3(0, 0.09, 0), _brass(), 0.015)
	MeshKit.box(lamp, "PoolGlow", Vector3(0.3, 0.01, 1.66), at + Vector3(0, -0.071, 0), _warm_glow())
	for dz: float in [-0.6, 0.6]:
		RoundKit.rod(lamp, "PoolCable", at + Vector3(0, 0.11, dz), Vector3(at.x, ceiling - 0.04, at.z + dz), 0.007, _walnut_dark(), -1.0, 6)
		var light := OmniLight3D.new()
		light.name = "PendantLight"
		light.position = at + Vector3(0, -0.2, dz)
		light.light_color = Color("ffdbad")
		light.light_energy = 0.45
		light.omni_range = 5.0
		light.omni_attenuation = 1.2
		lamp.add_child(light, true)


## 안락의자 옆 낮은 스탠드(2026-12-12 조명 정리안 — 오른쪽 귀퉁이 천장 등 대신). 자리 · 충돌 = TableView.FLOOR_LAMP_AT.
static func _floor_lamp(p: Node3D) -> void:
	var lamp := Node3D.new()
	lamp.name = "FloorLamp"
	p.add_child(lamp, true)
	var at: Vector3 = TableView.FLOOR_LAMP_AT
	MeshKit.cylinder(lamp, "LampBase", 0.17, 0.03, at + Vector3(0, 0.015, 0), _brass(), 20)
	MeshKit.cylinder(lamp, "LampPole", 0.012, 1.42, at + Vector3(0, 0.74, 0), _brass(), 8)
	MeshKit.cylinder(lamp, "LampShade", 0.22, 0.3, at + Vector3(0, 1.5, 0), MeshKit.material("LampShade", "e9c48f", 0.0, 0.9), 20, 0.13)
	var light := OmniLight3D.new()
	light.name = "FloorLampLight"
	light.position = at + Vector3(-0.1, 1.38, 0.1)
	light.light_color = Color("ffc98c")
	light.light_energy = 0.5
	light.omni_range = 3.6
	light.omni_attenuation = 1.4
	lamp.add_child(light, true)
