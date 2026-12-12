extends "res://art/pub/room/room_kit.gd"
## 다트 홀 과녁 쪽: 과녁 벽(청록 판넬·큰 아치·칠판 두 장) · 레인 매트·투척선 · 럼주통.
## 디자인 담당 소유(2026-11-17 game_room_builder.gd 에서 나눔). 장면 안 묶음 = BoardWall · Lane · Barrels.
## 다트판 자체는 여기 없다 — 다트 머신(art/dart_machine/dart_machine.gd)이 TableView 실행 때 세운다.
## 펍의 과녁 벽 가운데를 묶는 월넛 벽감「다트 무대」(2026-12-12 펍 시안 A)는 room_board_sides.gd(펍 전용 PubOnly/BoardStage).
## 이 파일의 청록 판넬·큰 아치는 오락실 테마에서 보이고, 펍에서는 무대 뒤판 뒤로 숨는다.

# ─────────────────────────────── 과녁 벽·레인·통 ───────────────────────────────

## [2026-12-04] 투척 안내 칠판: 칠판면 크기(m · 예전 1.0×1.7) · 가운데 x(벽 점수 모니터와 좌우 대칭) · 가운데 높이.
## 분필 받침대 깊이 · 분필 굵기·길이 · 분필 [이름, 색, 빛].
## [2026-12-12 펍 시안 A] 왼쪽 벽 점수판(틀 2.07×2.91m · 가운데 높이 2.6 — game/table/score_wall.gd)과 크기·높이를 맞췄다:
## 1.5×2.2 → 1.875×2.75(1.25배), 가운데 높이 2.55 → 2.6. 분필 글씨(chalk_guide.gd)는 칠판 폭에 비례해 같이 커진다.
## 지우개·분필은 실제보다 1.5배쯤 크다 — 투척선(8.7m)에서도 지우개·분필 세 색으로 읽히게.
const GUIDE_SIZE := Vector2(1.875, 2.75)
const GUIDE_X := 2.38
const GUIDE_Y := 2.6
const TRAY_DEPTH := 0.13
const CHALK_RADIUS := 0.015
const CHALK_LENGTH := 0.17
const CHALK_STICKS := [["White", "f2f0e6", 0.0], ["Blue", "3ee3ff", 0.55], ["Yellow", "eaff36", 0.55]]
const CHALK_GUIDE_SCRIPT := "res://art/pub/chalk_guide.gd"

## 과녁 벽: 청록 특징 판넬 + 머신을 감싸는 큰 아치 틀 + 양옆 칠판 두 장(점수·하우스 룰).
## 다트판 자체는 여기 없다 — 다트 머신(art/dart_machine/dart_machine.gd)이 TableView 실행 때 세워진다.
## 칠판(ChalkScores — GameView 가 글자를 바꾼다)은 투척선에서 보면 머신 어깨(x ±1.35) 바깥이다(x ±2.05).
static func build_board_wall(p: Node3D) -> void:
	var f := _faces()
	var ceiling: float = TableView.CEILING_HEIGHT
	var center: Vector3 = TableView.BOARD_CENTER
	var face: float = f.board_z
	# 2026-11-15: 판넬 두께 0.05 → 0.042. 판넬 가장자리에 서는 벽 기둥(Pilaster, 앞면이 벽에서 0.05m)과
	# 앞면이 똑같은 평면이라 청록·월넛이 겹쳐 깜빡였다(z-파이팅) → 판넬 앞면을 기둥보다 8mm 뒤로 물렸다.
	var panel_depth: float = 0.05 - WALL_LAYER_GAP
	MeshKit.box(p, "FeaturePanel", Vector3(FEATURE_HALF * 2, ceiling, panel_depth), Vector3(center.x, ceiling / 2, face + panel_depth / 2.0), _teal())
	# 머신 뒤 큰 아치(요청서 콘셉트의 둥근 벽감): 판넬 가장자리(x ±FEATURE_HALF)를 따라 서는 굵은 월넛 틀.
	# 틀 다리가 판넬 옆 징두리·허리 난간·걸레받이의 잘린 끝을 덮는다. 칠판(바깥 끝 x ±2.61)과는 닿지 않는다.
	# 2026-12-12: 틀 깊이 0.11 → 0.08 — 펍의 다트 무대 뒤판(앞면 = 벽 + STAGE_PANEL_FRONT 0.095, room_board_sides.gd) 뒤로 숨게.
	# 허리 난간(가장 나온 곳 0.078)의 잘린 끝은 그대로 덮는다.
	var top: float = ceiling - COVE_R - 0.4
	var outer := RoundKit.arch_path(FEATURE_HALF * 2.0, 0.0, top, 1.3, 12)
	MeshKit.mesh_node(p, "FeatureArch", RoundKit.sweep_mesh("feature_arch", RoundKit.bead_profile(0.13, 0.08),
		RoundKit.wall_path_rails(outer, Vector3.ZERO, Vector3.RIGHT, Vector3.BACK), false, false), Vector3(center.x, 0, face), _walnut())
	# 칠판 두 장: 둥근 나무 틀 + 칠판면. 왼쪽 = 실시간 점수판(벽 점수 모니터 game/table/score_wall.gd 가 앞을 덮는다),
	# 오른쪽 = 투척 안내(2026-12-04 사용자 요청 ④ — 아래 GUIDE_* 로 크게 · 분필 글씨 · 지우개와 분필 3색 받침대).
	var board_size := Vector2(1.0, 1.7)
	var chalk := Color("e6e3d6")
	for side: float in [-1.0, 1.0]:
		var size: Vector2 = board_size if side < 0.0 else GUIDE_SIZE
		var x: float = center.x + (-2.05 if side < 0.0 else GUIDE_X)
		var y: float = center.y - 0.1 if side < 0.0 else GUIDE_Y
		MeshKit.rounded_box(p, "ChalkFrame", Vector3(size.x + 0.12, size.y + 0.12, 0.06), Vector3(x, y, face + 0.08), _walnut(), 0.03)
		MeshKit.rounded_box(p, "ChalkBoard", Vector3(size.x - 0.04, size.y - 0.04, 0.012), Vector3(x, y, face + 0.11), PubParts.chalk_board(), 0.005)
		# 놋쇠 핀: 왼쪽은 위·아래, 오른쪽(안내판)은 아래에 받침대가 붙으므로 위에만.
		for end: float in ([-1.0, 1.0] if side < 0.0 else [1.0]):
			MeshKit.mesh_node(p, "ChalkPin", RoundKit.sphere_mesh(0.025, 12), Vector3(x, y + end * (size.y / 2.0 + 0.03), face + 0.115), _brass())
	var scores := MeshKit.label(p, "ChalkScores", "점 수\n\n―", Vector3(center.x - 2.05, center.y - 0.05, face + 0.12), 28, chalk, 0.0036)
	scores.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_throw_guide(p, Vector3(center.x + GUIDE_X, GUIDE_Y, face))


## [2026-12-04 사용자 요청 ④] 투척 안내 칠판: 분필 글씨(art/pub/chalk_guide.gd — 게임을 켤 때 그린다) + 아래 분필 받침대
## (월넛 선반 + 앞 턱 + 분필 가루 줄) 위에 지우개 하나와 분필 3개(흰색 · 형광 파랑 · 형광 노랑).
## 예전: 같은 자리 1.0×1.7m 칠판에 Label3D 글씨(크림색 "투 척 안 내" · 흰 "좌클릭/우클릭" · 연초록 설명).
static func _throw_guide(p: Node3D, at: Vector3) -> void:
	var face: float = at.z
	var guide := (load(CHALK_GUIDE_SCRIPT) as GDScript).new() as Node3D
	guide.name = "ThrowGuide"
	guide.set("board_size", GUIDE_SIZE - Vector2(0.04, 0.04))
	p.add_child(guide)
	# 칠판면(face + 0.116) 바로 앞 4mm — 겹쳐 깜빡이지 않게.
	guide.position = Vector3(at.x, at.y, face + 0.12)
	var bottom: float = at.y - GUIDE_SIZE.y * 0.5 - 0.06
	var tray_z: float = face + 0.11 + TRAY_DEPTH * 0.5
	var tray_top: float = bottom + 0.012
	MeshKit.rounded_box(p, "ChalkTray", Vector3(GUIDE_SIZE.x + 0.08, 0.035, TRAY_DEPTH), Vector3(at.x, bottom - 0.0055, tray_z), _walnut(), 0.01, 2)
	# 앞 턱은 낮게(윗면 = 받침대 + 1.3cm) — 투척선 눈높이에서 분필이 턱에 가리지 않게.
	MeshKit.rounded_box(p, "ChalkTrayLip", Vector3(GUIDE_SIZE.x + 0.08, 0.018, 0.014), Vector3(at.x, tray_top + 0.004, tray_z + TRAY_DEPTH * 0.5 - 0.007), _walnut(), 0.005, 1)
	MeshKit.box(p, "ChalkDust", Vector3(GUIDE_SIZE.x - 0.1, 0.002, TRAY_DEPTH - 0.03), Vector3(at.x, tray_top + 0.001, tray_z - 0.004), MeshKit.material("ChalkDust", "c9cbc4"))
	# 지우개: 나무 등 + 회색 펠트 바닥(분필 가루가 묻어 밝다). 받침대 왼쪽에 살짝 비스듬히.
	var eraser := Node3D.new()
	eraser.name = "ChalkEraser"
	p.add_child(eraser)
	eraser.position = Vector3(at.x - GUIDE_SIZE.x * 0.26, tray_top, tray_z - 0.005)
	eraser.rotation.y = 0.12
	MeshKit.rounded_box(eraser, "EraserFelt", Vector3(0.31, 0.03, 0.1), Vector3(0, 0.015, 0), MeshKit.material("EraserFelt", "8d8f8c"), 0.008, 1)
	MeshKit.rounded_box(eraser, "EraserBack", Vector3(0.32, 0.06, 0.105), Vector3(0, 0.058, 0), MeshKit.material("EraserWood", "b98a55"), 0.016, 2)
	MeshKit.box(eraser, "EraserBand", Vector3(0.322, 0.012, 0.107), Vector3(0, 0.038, 0), MeshKit.material("EraserBand", "2d3a35"))
	# 분필 3개: 받침대 오른쪽에 나란히 누워 있다. 형광 두 색은 조금 빛난다(어두운 펍에서도 색이 산다).
	for i in CHALK_STICKS.size():
		var stick := Node3D.new()
		stick.name = "Chalk_%s" % CHALK_STICKS[i][0]
		p.add_child(stick)
		stick.position = Vector3(at.x + GUIDE_SIZE.x * (0.05 + i * 0.14), tray_top + CHALK_RADIUS, tray_z - 0.015 + i * 0.008)
		stick.rotation = Vector3(0, -0.08 + i * 0.09, PI * 0.5)
		var paint := MeshKit.material("Chalk" + CHALK_STICKS[i][0], CHALK_STICKS[i][1], 0.0, CHALK_STICKS[i][2])
		MeshKit.cylinder(stick, "ChalkStick", CHALK_RADIUS, CHALK_LENGTH, Vector3.ZERO, paint, 10)
		# 쓴 쪽 끝은 둥글게 닳았다.
		MeshKit.sphere(stick, "ChalkTip", CHALK_RADIUS * 0.98, Vector3(0, CHALK_LENGTH * 0.5, 0), paint, Vector3(1, 0.6, 1))


## 레인: 벨벳 매트와 놋쇠 투척선. 중앙 펜스·출입 금지판은 사용자 요청으로 제거(2026-11-12).
static func build_lane(p: Node3D) -> void:
	var f := _faces()
	var line_z: float = TableView.THROW_LINE_Z
	var mat_end_z: float = TableView.NO_ENTRY_Z - 0.15
	# 레인 매트는 과녁 벽이 아니라 다트 머신 받침 앞(과녁 면 바로 아래)에서 끝난다.
	var lane_end: float = TableView.BOARD_CENTER.z
	var lane_length: float = mat_end_z - lane_end
	var lane_center: float = (mat_end_z + lane_end) / 2.0
	var lane_half: float = TableView.LANE_HALF
	MeshKit.mesh_node(p, "LaneMat", RoundKit.rounded_slab_mesh(Vector2(lane_half * 2, lane_length), 0.02, 0.12), Vector3(0, 0.01, lane_center), MeshKit.material("LaneVelvet", "244d43"))
	for side: float in [-1.0, 1.0]:
		MeshKit.box(p, "LanePinstripe", Vector3(0.02, 0.006, lane_length - 0.3), Vector3(side * (lane_half - 0.1), 0.033, lane_center), _brass())
	# 투척선(Oche): 다트 홀 전체 폭. 이 선 뒤에서 던진다.
	MeshKit.rounded_box(p, "Oche", Vector3(f.hall_x1 - f.hall_x0 - 0.1, 0.03, 0.07), Vector3(0, 0.025, line_z), _brass(), 0.012)
	var oche_text := MeshKit.label(p, "OcheText", "투 척 선", Vector3(0, 0.045, line_z + 0.34), 48, Color("dcc68f"), 0.004)
	oche_text.rotation.x = -PI / 2


## 도면의 럼주통. 큰 통 4개와 곁의 작은 통. 충돌은 TableView.BARRELS / SMALL_BARRELS.
static func build_barrels(p: Node3D) -> void:
	var sets := [[TableView.BARRELS, TableView.BARREL_RADIUS, TableView.BARREL_HEIGHT, "RumBarrel"],
		[TableView.SMALL_BARRELS, TableView.SMALL_BARREL_RADIUS, TableView.SMALL_BARREL_HEIGHT, "SmallBarrel"]]
	for entry in sets:
		var spots: Array = entry[0]
		var radius: float = entry[1]
		var height: float = entry[2]
		for i in range(spots.size()):
			var at: Vector3 = spots[i]
			var node_name: String = "%s_%d" % [entry[3], i + 1]
			# RG Poly 나무통(테·나뭇결 있는 모델)을 충돌 원기둥 크기에 맞춰 놓는다. 통마다 조금씩 돌려 똑같아 보이지 않게.
			var big: bool = entry[3] == "RumBarrel"
			var source: Vector3 = Vector3(0.864, 0.907, 0.887) if big else Vector3(0.864, 0.878, 0.887)
			var fit := Vector3(radius * 2.0 / source.x, height / source.y, radius * 2.0 / source.z)
			if PubParts.asset(p, "barrel" if big else "barrel_small", at, i * 1.3 + 0.4, fit, node_name) != null:
				continue
			# 모델이 없으면 배가 부른 통을 물레로 깎는다.
			var belly := RoundKit.rounded_profile(PackedVector2Array([Vector2(0, 0), Vector2(radius * 0.86, 0), Vector2(radius, height * 0.5),
				Vector2(radius * 0.86, height), Vector2(0, height)]), radius * 0.2, 4)
			RoundKit.lathe(p, node_name, belly, at, _walnut(), 24)
	# 큰 통 넷 모두 뚜껑을 덮어 "서서 마시는 탁자"로 쓴다: 맥주잔·잔 + 투척 구역 쪽 둘(3·4번)은 치즈/빵.
	# (2026-12-12 펍 시안 A: 과녁 벽 쪽 둘(1·2번)도 무대 기둥 바깥 통 탁자가 됐다 — 음식은 없이 잔만.)
	for i: int in range(TableView.BARRELS.size()):
		var top: Vector3 = TableView.BARRELS[i] + Vector3(0, TableView.BARREL_HEIGHT, 0)
		var side: float = -1.0 if TableView.BARRELS[i].x < 0 else 1.0
		if PubParts.asset(p, "barrel_lid", top, 0.3, Vector3(1.0, 0.5, 1.0), "BarrelTableLid_%d" % (i + 1)) == null:
			continue
		var surface: Vector3 = top + Vector3(0, 0.06, 0)
		PubParts.asset(p, "mug", surface + Vector3(0.12 * side, 0, -0.1), 2.2 * side, Vector3.ONE * 0.6)
		PubParts.asset(p, "goblet", surface + Vector3(-0.1 * side, 0, 0.14), 0.0, Vector3.ONE * 0.7)
		if i >= 2:
			PubParts.asset(p, "cheese" if i == 2 else "bread", surface + Vector3(-0.12 * side, 0, -0.15), 0.6, Vector3.ONE * 0.6)
