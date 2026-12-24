class_name ScoreWall
extends Node3D
## 왼쪽 벽의 점수 모니터. 이름·점수·차례가 같은 스냅샷은 화면을 다시 그리지 않는다.
## [2026-11-29 기계 모니터] 사용자 "맵 안 모니터 모양을 기계 같은 모양으로 다듬어 봐". 두루마리 영사막 + 프로젝터를 걷고
##   건메탈 케이스 · 볼트 박힌 베젤 · 위 명판(DARTY SCOREBOARD + 전원/LIVE 램프) · 아래 조작부(스피커 그릴 · 버튼 3 · 다이얼 2 ·
##   경고 띠) · 옆 환기구 · 벽 받침 팔 · 천장으로 올라가는 배선관으로 바꿨다. 화면(SIZE)·자리·점수 그리기(score_display)는 그대로.
##   광원·그림자 패스는 여전히 쓰지 않는다(램프는 발광 재질만).
## [2026-12-04 사용자 요청 ④] "점수판의 크기를 키워서 더 시인성 있게 · 누구 차례인지 전광판처럼 반짝이는 테두리로 이름을 감싸라"
##   → 모니터 전체를 SCALE 배로 키웠다(설계 치수는 그대로 두고 노드 배율만). 오른쪽 끝은 다트 머신 옆판(RIGHT_EDGE)에 붙인 채
##   왼쪽(예전 네온 과녁 자리 — 2026-12-04 지움)으로 자란다. 화면 그림도 SCALE 만큼 촘촘하게(RESOLUTION).
##   차례 테두리(LED 전구가 도는 직사각형)는 화면 그림(art/dart_machine/score_display.gd _marquee)이 그린다.
## [2026-12-11 사용자 "점수판 위 아래에 빨강 노랑 초록 점 없애자" · 팀 의견 "점수판이랑 칠판이 너무 안 어울린다"]
##   색 점(위 램프 3개 · LIVE 빨간 램프 · 아래 누름 버튼 3개)을 없애고, 건메탈 기계 모니터(볼트 베젤 · 조작부 · 경고 띠 · 환기구 ·
##   받침 팔 · 배선관)를 통째로 걷었다. 지금 = 칠판 틀 · 다트 머신 캐비닛과 같은 월넛 틀 + 위 가운데 황동 명판 하나
##   (월넛 틀과 건메탈 틀을 나란히 찍어 보고 사용자가 월넛으로 확정). 칠판과 한 벽의 짝으로 읽힌다.
##   화면 바탕색은 칠판과 같은 먹빛 슬레이트(score_display.gd 팔레트 "slate" · chalk_guide.gd SLATE — 화면에서 같은 색으로 보이게 맞춘 값).
const RoundKit = preload("res://art/pub/round_kit.gd")
const Kit = preload("res://art/mesh_kit.gd")
const Display = preload("res://art/dart_machine/score_display.gd")
const Style = preload("res://ui/lounge_style.gd")
const SIZE := Vector2(1.46, 2.11)
## 월넛 틀 굵기(네 변 같음, 노드 좌표 — 배율 1.3 에서 약 8.5cm = 칠판 틀 8cm 와 같은 굵기).
## 예전 두루마리 봉 끝(±0.795)과 같은 폭이라 오른쪽 끝이 다트 머신 옆판에 붙는다.
const SIDE := 0.065
## 화면이 벽에서 떨어진 거리(노드 좌표 — 실제 거리 = × 배율). 월넛 틀 뒤판은 여기까지(벽) 닿는다.
const WALL_GAP := 0.19
## 월넛 틀 색 = 칠판 틀(art/pub/room/room_kit.gd _walnut "WoodWalnut")과 같은 재질 이름·색.
## 이름이 같아 오락실 테마 색 바꾸기(game/lounge/lounge_world.gd ARCADE_PALETTE)도 칠판 틀과 똑같이 받는다.
const WALNUT := "5b3d2b"
## 키우는 배율 · 케이스 오른쪽 바깥 끝 x(m, 다트 머신 옆판 바로 왼쪽 — 예전 자리 −2.14 + 0.795 와 같다) · 화면 가운데 높이(m).
const SCALE := 1.3
const RIGHT_EDGE := -1.345
const CENTER_Y := 2.6
## 화면 그림 해상도 배율(예전 432×624 px 기준). 커진 만큼 글자가 흐려지지 않게.
const RESOLUTION := 1.5
var wall_z := 0.0
var face := Display.new()
## [2026-12-05 사용자 "벽 한쪽에 점수판 추가"] 같은 모니터를 다른 벽에도 건다(TableView.lounge_scores — 라운지 뒤 벽).
## anchor = 화면 가운데 자리(비우면 과녁 벽 왼쪽 기본 자리) · facing = 화면이 보는 쪽 회전(y, 라디안) ·
## board_scale = 노드 배율 · resolution = 화면 그림 배율. _ready 전에 정한다.
var anchor := Vector3.INF
var facing := 0.0
var board_scale := SCALE
var resolution := RESOLUTION
## 같은 점수를 보이는 다른 벽의 점수판. 정하면 그 그림을 그대로 비추고 따로 그리지 않는다(resolution 은 안 쓴다).
var twin: ScoreWall


func _ready() -> void:
	# 노드 배율로 통째로 키운다. 월넛 틀 뒤판(벽까지)도 커지므로 벽에서 띄우는 거리(WALL_GAP)도 같이 곱한다.
	scale = Vector3.ONE * board_scale
	if anchor.is_finite():
		position = anchor
		rotation.y = facing
	else:
		position = Vector3(RIGHT_EDGE - (SIZE.x * 0.5 + SIDE) * board_scale, CENTER_Y, wall_z + WALL_GAP * board_scale)
	var half := SIZE * 0.5
	_build_wood(half)
	if twin != null:
		face.mirror(twin.face, self, Vector3(0, 0, 0.033), SIZE)
	else:
		face.mount(self, Vector3(0, 0, 0.033), SIZE, resolution)
	# 유리: 화면 위 아주 옅은 반사막(방 조명이 유리에 비친다).
	var glass := MeshInstance3D.new()
	glass.name = "MonitorGlass"
	var quad := QuadMesh.new()
	quad.size = SIZE
	glass.mesh = quad
	var shine := StandardMaterial3D.new()
	shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.albedo_color = Color(0.85, 0.9, 1.0, 0.035)
	shine.roughness = 0.06
	shine.metallic_specular = 0.9
	glass.material_override = shine
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.position = Vector3(0, 0, 0.04)
	add_child(glass)


## [2026-12-11] 월넛 틀: 칠판 틀(art/pub/room/room_board.gd ChalkFrame)·다트 머신 캐비닛과 같은 나무.
##   틀 굵기는 네 변 모두 SIDE(배율 1.3 에서 약 8.5cm — 칠판 틀 8cm 와 같은 굵기) · 위 변 가운데에 황동 명판 하나.
##   뒤판이 벽(z −WALL_GAP)까지 닿는 나무 상자라 받침 팔·배선관·환기구가 필요 없다.
func _build_wood(half: Vector2) -> void:
	var walnut := RoundKit.clay("WoodWalnut", WALNUT, 0.55)
	var brass := Kit.material("MonitorBrass", "c9a25a", 0.6)
	var outer := SIZE + Vector2.ONE * SIDE * 2.0
	# 뒤판: 화면 바로 뒤(z 0.028)부터 벽까지.
	var face_z := 0.028
	Kit.rounded_box(self, "FrameBack", Vector3(outer.x, outer.y, face_z + WALL_GAP), Vector3(0, 0, (face_z - WALL_GAP) * 0.5), walnut, 0.02, 1)
	# 앞 틀 네 변: 화면보다 앞으로 나와 화면이 틀 안에 들어앉아 보인다(칠판처럼).
	var rail_depth := 0.032
	var rail_z := face_z + rail_depth * 0.5
	for side: float in [-1.0, 1.0]:
		Kit.rounded_box(self, "FrameRail", Vector3(outer.x, SIDE, rail_depth), Vector3(0, side * (half.y + SIDE * 0.5), rail_z), walnut, 0.012, 1)
		Kit.rounded_box(self, "FrameRail", Vector3(SIDE, SIZE.y, rail_depth), Vector3(side * (half.x + SIDE * 0.5), 0, rail_z), walnut, 0.012, 1)
	# 위 변 가운데 황동 명판(틀에 박은 판).
	var front := face_z + rail_depth
	var y := half.y + SIDE * 0.5
	Kit.rounded_box(self, "NamePlate", Vector3(0.6, SIDE * 0.78, 0.008), Vector3(0, y, front + 0.002), brass, 0.006, 1)
	var plate := Kit.label(self, "NamePlateText", "DARTY  SCOREBOARD", Vector3(0, y, front + 0.0065), 54, Color("2a2218"), 0.0008)
	plate.font = Style.font("logo")
	plate.double_sided = false
	plate.shaded = true


func show_players(players: Array, active_id: int, punish_id: int) -> void:
	var rows: Array[Dictionary] = []
	for player: MatchPlayer in players:
		var tag := ""
		if player.peer_id == punish_id: tag = "벌칙"
		elif player.peer_id == active_id: tag = "차례"
		rows.append({"seat": player.seat, "label": player.display_name, "score": Display.score_text(player.score),
			"tag": tag, "color": PlayerLook.COLORS[posmod(player.seat, PlayerLook.COLORS.size())]})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.seat < b.seat)
	face.present(rows)


## 경기 밖에서 줄을 그대로 보인다(2026-11-29 로비 연습 점수판 — lobby/lobby_backdrop.gd).
## 줄 = {seat, label, score(글), tag, color}. 같은 줄이면 다시 그리지 않는다(present 가 거른다).
func show_rows(next: Array[Dictionary]) -> void:
	face.present(next)
