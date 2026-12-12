extends "res://art/pub/room/room_kit.gd"
## 과녁 벽「다트 무대」(2026-12-12 펍 시안 A — 사용자 결정). 디자인 담당 소유. 장면 안 묶음 = PubOnly/BoardStage(펍 전용).
##
## [왜 바꿨나] 예전(2026-11-17~12-11) 과녁 벽 양옆은 넓은 크림 벽 칸마다 작은 소품(다트 꽂이·벽시계·트로피·거울 간판·깃발 줄)을
## 하나씩 흩어 달았다. 투척선(벽에서 8.7m)에서 보면 소품이 스티커처럼 작고, 머신 뒤 청록 판넬은 위쪽 띠로만 보였다.
## 시안 세 개(바탕화면 DARTY_프로젝트/DARTY_태클모션_펍벽시안_2026-12-12)를 회의한 뒤 A「다트 무대」로 정했다.
## 바깥 칸 큰 거울 둘은 "어색하다"고 빼기로 했다(같은 날 사용자 피드백).
##
## [모양] 다트 머신 · 왼쪽 벽 점수판 · 오른쪽 투척 안내판을 짙은 월넛 벽감 하나로 묶는다.
##   - 뒤판: 바닥~차양 아래까지 짙은 월넛 + 세로 판자 줄눈. 그 뒤의 청록 판넬·큰 아치·벽 칸 기둥은 뒤판 뒤로 숨는다
##     (오락실 테마에서는 이 묶음이 빠져 그것들이 다시 보인다 — 오락실은 기둥 자리 ±4.55 에 네온 간판이 있다).
##   - 차양: 천장 코니스 높이에서 앞으로 나온 상자 + 마퀴 전구 줄. 차양 아래 핀 조명 4개(점수판 · 안내판 · 트로피 선반 둘).
##   - 양옆 굵은 기둥(충돌 = TableView.STAGE_COLUMN_X / STAGE_COLUMN_SIZE, 펍 전용) + 놋쇠 띠.
##   - 기둥 안쪽은 좌우 같은 트로피 선반 3단(위 = 트로피 잔 · 가운데 = 맥주잔 · 아래 = 술병).
##   - 허리 높이 난간은 바깥 칸 허리 난간과 같은 높이.
##
## [자리 규칙]
##   - 좌표는 모두 과녁 벽 앞면(face = _faces().board_z)에서 방 쪽으로 잰다.
##   - 뒤판 앞면(STAGE_PANEL_FRONT 0.095)은 벽에 붙은 것들(징두리 0.04 · 허리 난간 0.078 · 칸 기둥 머리 0.075 · 큰 아치 0.08)보다 앞이고,
##     칠판 틀(0.05~0.11)·벽 점수판(벽~0.28)보다는 뒤다 → 칠판·점수판은 뒤판 위에 걸린 것처럼 보인다.
##   - 선반 가운데 x(SHELF_X)는 점수판·안내판 바깥 끝(±3.42)과 기둥 안쪽(±4.46) 사이다.
##   - 조명은 그림자를 만들지 않는다(그림자 조명은 방에 둘뿐 — 카드 테이블 펜던트·과녁 스포트, table.gd trim_shadow_casters).

## 뒤판 앞면이 벽에서 떨어진 거리 · 뒤판 두께 · 뒤판 윗끝 높이(차양 아래에 숨는다).
const STAGE_PANEL_FRONT: float = 0.095
const STAGE_PANEL_DEPTH: float = 0.05
const STAGE_PANEL_TOP: float = 4.2
## 세로 판자 줄눈 간격(m).
const GROOVE_STEP: float = 0.3
## 허리 난간 가운데 높이(바깥 칸 허리 난간 WAINSCOT_TOP~RAIL_TOP 와 같은 높이).
const STAGE_RAIL_Y: float = 1.2
## 차양: 가운데 높이 · 높이 · 벽에서 나온 깊이. 마퀴 전구 간격·반지름.
const CANOPY_Y: float = 4.38
const CANOPY_HEIGHT: float = 0.55
const CANOPY_DEPTH: float = 0.62
const MARQUEE_STEP: float = 0.3
const MARQUEE_RADIUS: float = 0.035
## 트로피 선반: 가운데 x(±) · 맨 아래 칸 높이 · 칸 간격 · 크기(폭 · 두께 · 깊이).
const SHELF_X: float = 3.97
const SHELF_Y: float = 1.62
const SHELF_GAP: float = 0.62
const SHELF_SIZE := Vector3(0.9, 0.045, 0.24)

## 무대 재질. 방의 월넛(_walnut "5b3d2b")보다 짙게 — 크림 벽 사이에서 머신 쪽이 한 덩어리로 읽힌다.
static func _stage_walnut() -> StandardMaterial3D:
	return RoundKit.clay("StageWalnut", "2b1a10", 0.62)

static func _stage_walnut_mid() -> StandardMaterial3D:
	return RoundKit.clay("StageWalnutMid", "3d2617", 0.6)

static func _stage_groove() -> StandardMaterial3D:
	return RoundKit.clay("StageGroove", "1b0f08", 0.8)

static func _marquee_glow() -> StandardMaterial3D:
	return MeshKit.material("MarqueeBulb", "ffd59a", 0.0, 2.6)


## 다트 무대를 만든다. p = PubOnly 아래 "BoardStage" 묶음.
static func build_board_stage(p: Node3D) -> void:
	var face: float = _faces().board_z
	var column_x: float = TableView.STAGE_COLUMN_X
	var column: Vector3 = TableView.STAGE_COLUMN_SIZE
	# 뒤판 반폭 = 기둥 가운데보다 조금 안쪽(뒤판 끝이 기둥 속에 묻힌다).
	var half: float = column_x - 0.08
	_back_panel(p, face, half)
	_canopy(p, face, half)
	for side: float in [-1.0, 1.0]:
		_column(p, Vector3(side * column_x, 0.0, face), column)
		_trophy_shelves(p, Vector3(side * SHELF_X, 0.0, face))
	_pin_lights(p, face)


## 뒤판 + 세로 줄눈(한 메시로 합침) + 허리 난간과 놋쇠 줄.
static func _back_panel(p: Node3D, face: float, half: float) -> void:
	var panel_z: float = face + STAGE_PANEL_FRONT - STAGE_PANEL_DEPTH / 2.0
	MeshKit.box(p, "StageBackPanel", Vector3(half * 2.0, STAGE_PANEL_TOP, STAGE_PANEL_DEPTH), Vector3(0, STAGE_PANEL_TOP / 2.0, panel_z), _stage_walnut())
	var groove := BoxMesh.new()
	groove.size = Vector3(0.018, STAGE_PANEL_TOP, 0.006)
	var parts: Array = []
	var x: float = -half + GROOVE_STEP
	while x < half - 0.1:
		parts.append([groove, Transform3D(Basis(), Vector3(x, 0, 0))])
		x += GROOVE_STEP
	MeshKit.mesh_node(p, "StageGrooves", RoundKit.merge("stage_grooves|%.3f" % half, parts),
		Vector3(0, STAGE_PANEL_TOP / 2.0, face + STAGE_PANEL_FRONT + 0.003), _stage_groove())
	MeshKit.box(p, "StageRail", Vector3(half * 2.0, 0.09, 0.05), Vector3(0, STAGE_RAIL_Y, face + STAGE_PANEL_FRONT + 0.025), _stage_walnut_mid())
	MeshKit.box(p, "StageRailBrass", Vector3(half * 2.0, 0.018, 0.012), Vector3(0, STAGE_RAIL_Y + 0.045, face + STAGE_PANEL_FRONT + 0.05), _brass())


## 차양 상자 + 아래 턱 + 앞면 띠 + 마퀴 전구 줄(한 메시).
static func _canopy(p: Node3D, face: float, half: float) -> void:
	var width: float = half * 2.0 + 0.5
	MeshKit.box(p, "Canopy", Vector3(width, CANOPY_HEIGHT, CANOPY_DEPTH), Vector3(0, CANOPY_Y, face + CANOPY_DEPTH / 2.0), _stage_walnut_mid())
	MeshKit.box(p, "CanopyLip", Vector3(width + 0.06, 0.08, CANOPY_DEPTH + 0.04), Vector3(0, CANOPY_Y - CANOPY_HEIGHT / 2.0 - 0.025, face + CANOPY_DEPTH / 2.0 + 0.02), _stage_walnut())
	MeshKit.box(p, "CanopyBand", Vector3(width, 0.2, 0.02), Vector3(0, CANOPY_Y, face + CANOPY_DEPTH + 0.01), RoundKit.clay("CanopyBand", "1d120b", 0.5))
	var bulb := RoundKit.sphere_mesh(MARQUEE_RADIUS, 8)
	var parts: Array = []
	var x: float = -half
	while x <= half + 0.01:
		parts.append([bulb, Transform3D(Basis(), Vector3(x, 0, 0))])
		x += MARQUEE_STEP
	var bulbs := MeshKit.mesh_node(p, "MarqueeBulbs", RoundKit.merge("marquee_bulbs|%.3f" % half, parts),
		Vector3(0, CANOPY_Y, face + CANOPY_DEPTH + 0.03), _marquee_glow())
	bulbs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 기둥 하나(at = 바닥 가운데, z = 벽 앞면): 몸통 + 받침 + 놋쇠 띠 둘(허리 난간 높이 · 위).
static func _column(p: Node3D, at: Vector3, size: Vector3) -> void:
	var body := Vector3(size.x - 0.08, size.y, size.z - 0.06)
	MeshKit.box(p, "StageColumn", body, Vector3(at.x, body.y / 2.0, at.z + body.z / 2.0), _stage_walnut_mid())
	MeshKit.box(p, "StageColumnBase", Vector3(size.x, 0.22, size.z), Vector3(at.x, 0.11, at.z + size.z / 2.0), _stage_walnut())
	for y: float in [STAGE_RAIL_Y, size.y - 0.2]:
		MeshKit.box(p, "StageColumnBand", Vector3(body.x + 0.02, 0.03, body.z + 0.02), Vector3(at.x, y, at.z + body.z / 2.0 + 0.01), _brass())


## 트로피 선반 3단(at = 선반 가운데 x, z = 벽 앞면). 위 = 트로피 잔 셋(가운데 큰 것) · 가운데 = 맥주잔 둘 · 아래 = 술병 셋.
## 좌우가 같은 물건이다(무대 양옆이 대칭으로 읽히게).
static func _trophy_shelves(p: Node3D, at: Vector3) -> void:
	var z: float = at.z + STAGE_PANEL_FRONT + SHELF_SIZE.z / 2.0
	var tops: Array[float] = []
	for row in range(3):
		var y: float = SHELF_Y + row * SHELF_GAP
		MeshKit.box(p, "TrophyShelf", SHELF_SIZE, Vector3(at.x, y, z), _stage_walnut_mid())
		MeshKit.box(p, "TrophyShelfLip", Vector3(SHELF_SIZE.x, 0.012, 0.01), Vector3(at.x, y + 0.012, z + SHELF_SIZE.z / 2.0 + 0.002), _brass())
		tops.append(y + SHELF_SIZE.y / 2.0)
	for item: Array in [["goblet", 0.0, 2, 0.0, 2.1], ["goblet", -0.26, 2, 0.3, 1.5], ["goblet", 0.26, 2, -0.3, 1.5],
			["mug", -0.2, 1, 0.4, 1.3], ["mug", 0.18, 1, -0.6, 1.3],
			["shelf_bottle_0", -0.25, 0, 0.0, 1.0], ["shelf_bottle_2", 0.0, 0, 0.0, 1.0], ["shelf_bottle_1", 0.25, 0, 0.0, 1.0]]:
		PubParts.asset(p, str(item[0]), Vector3(at.x + float(item[1]), tops[int(item[2])], z), float(item[3]), Vector3.ONE * float(item[4]), "ShelfItem")


## 차양 아래 핀 조명: 점수판 · 안내판 · 양옆 트로피 선반. 그림자 없음(가볍게). 이름이 다 달라야 엔진이 바꿔 붙이지 않는다.
## 닿는 거리(마지막 값)는 바닥(약 4m 아래)에 닿지 않게 짧게 둔다 — 빛이 칠하는 화면 칸이 줄어 프레임 시간이 덜 는다(2026-12-12 실측).
static func _pin_lights(p: Node3D, face: float) -> void:
	var y: float = CANOPY_Y - CANOPY_HEIGHT / 2.0 - 0.08
	for spec: Array in [["PinScore", -2.38, 0.6, 2.5, 0.1, "ffcf9a", 1.6, 30.0, 3.4], ["PinGuide", 2.38, 0.6, 2.5, 0.1, "ffcf9a", 1.6, 30.0, 3.4],
			["PinShelfLeft", -SHELF_X, 0.5, 2.0, 0.15, "ffc78a", 1.4, 22.0, 3.6], ["PinShelfRight", SHELF_X, 0.5, 2.0, 0.15, "ffc78a", 1.4, 22.0, 3.6]]:
		var light := SpotLight3D.new()
		light.name = str(spec[0])
		light.position = Vector3(float(spec[1]), y, face + float(spec[2]))
		light.light_color = Color(str(spec[5]))
		light.light_energy = float(spec[6])
		light.spot_angle = float(spec[7])
		light.spot_range = float(spec[8])
		light.spot_attenuation = 0.8
		light.spot_angle_attenuation = 1.6
		light.shadow_enabled = false
		# 아직 장면 트리 밖이라 look_at 대신 방향 행렬을 직접 만든다(조명은 -Z 쪽을 비춘다).
		light.basis = Basis.looking_at(Vector3(float(spec[1]), float(spec[3]), face + float(spec[4])) - light.position)
		p.add_child(light, true)
