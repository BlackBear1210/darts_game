class_name ScoreWall
extends Node3D
## 왼쪽 벽의 점수 모니터. 이름·점수·차례가 같은 스냅샷은 화면을 다시 그리지 않는다.
## [2026-11-29 기계 모니터] 사용자 "맵 안 모니터 모양을 기계 같은 모양으로 다듬어 봐". 두루마리 영사막 + 프로젝터를 걷고
##   건메탈 케이스 · 볼트 박힌 베젤 · 위 명판(DARTY SCOREBOARD + 전원/LIVE 램프) · 아래 조작부(스피커 그릴 · 버튼 3 · 다이얼 2 ·
##   경고 띠) · 옆 환기구 · 벽 받침 팔 · 천장으로 올라가는 배선관으로 바꿨다. 화면(SIZE)·자리·점수 그리기(score_display)는 그대로.
##   광원·그림자 패스는 여전히 쓰지 않는다(램프는 발광 재질만).
## [2026-12-04 사용자 요청 ④] "점수판의 크기를 키워서 더 시인성 있게 · 누구 차례인지 전광판처럼 반짝이는 테두리로 이름을 감싸라"
##   → 모니터 전체를 SCALE 배로 키웠다(설계 치수는 그대로 두고 노드 배율만). 오른쪽 끝은 다트 머신 옆판(RIGHT_EDGE)에 붙인 채
##   왼쪽(예전 네온 과녁 자리 — art/pub/room/room_board_sides.gd 에서 지움)으로 자란다. 화면 그림도 SCALE 만큼 촘촘하게(RESOLUTION).
##   차례 테두리(LED 전구가 도는 직사각형)는 화면 그림(art/dart_machine/score_display.gd _marquee)이 그린다.
const Kit = preload("res://art/mesh_kit.gd")
const Display = preload("res://art/dart_machine/score_display.gd")
const Style = preload("res://ui/lounge_style.gd")
const SIZE := Vector2(1.46, 2.11)
## 케이스가 화면 밖으로 나온 폭(m): 옆 · 위 명판 · 아래 조작부. 옆 폭은 예전 두루마리 봉 끝(±0.795)과 같다(오른쪽 = 다트 머신 옆판).
const SIDE := 0.065
const HEADER := 0.13
const CHIN := 0.24
const DEPTH := 0.12
## 키우는 배율 · 케이스 오른쪽 바깥 끝 x(m, 다트 머신 옆판 바로 왼쪽 — 예전 자리 −2.14 + 0.795 와 같다) · 화면 가운데 높이(m).
const SCALE := 1.3
const RIGHT_EDGE := -1.345
const CENTER_Y := 2.6
## 화면 그림 해상도 배율(예전 432×624 px 기준). 커진 만큼 글자가 흐려지지 않게.
const RESOLUTION := 1.5
## 경고 띠(노랑·검정 사선) — 화면 UI 의 경고 띠(darty_shapes)와 같은 무늬를 3D 로.
const HAZARD_SHADER := "shader_type spatial;
uniform vec4 base_color : source_color = vec4(0.93, 0.71, 0.22, 1.0);
uniform vec4 stripe_color : source_color = vec4(0.07, 0.07, 0.08, 1.0);
uniform vec2 stripes = vec2(25.0, 0.57);
void fragment() {
	float band = step(0.5, fract(UV.x * stripes.x + UV.y * stripes.y));
	ALBEDO = mix(base_color.rgb, stripe_color.rgb, band);
	ROUGHNESS = 0.55;
}
"
var wall_z := 0.0
var face := Display.new()
## [2026-12-05 사용자 "벽 한쪽에 점수판 추가"] 같은 모니터를 다른 벽에도 건다(TableView.lounge_scores — 라운지 뒤 벽).
## anchor = 화면 가운데 자리(비우면 과녁 벽 왼쪽 기본 자리) · facing = 화면이 보는 쪽 회전(y, 라디안) ·
## board_scale = 노드 배율 · resolution = 화면 그림 배율. _ready 전에 정한다.
var anchor := Vector3.INF
var facing := 0.0
var board_scale := SCALE
var resolution := RESOLUTION


func _ready() -> void:
	# 노드 배율로 통째로 키운다. 벽 받침 팔(뒤로 0.18m)도 커지므로 앞으로 빼는 거리도 같이 곱한다.
	scale = Vector3.ONE * board_scale
	if anchor.is_finite():
		position = anchor
		rotation.y = facing
	else:
		position = Vector3(RIGHT_EDGE - (SIZE.x * 0.5 + SIDE) * board_scale, CENTER_Y, wall_z + 0.19 * board_scale)
	var half := SIZE * 0.5
	var case_metal := Kit.material("MonitorCase", "454a52", 0.45)
	var bezel_metal := Kit.material("MonitorBezel", "22252a", 0.35)
	var brass := Kit.material("MonitorBrass", "c9a25a", 0.6)
	var slot := Kit.material("MonitorSlot", "0b0c0e")
	# 케이스: 화면보다 옆 SIDE · 위 HEADER · 아래 CHIN 만큼 큰 건메탈 상자. 앞면 z = 0.03(화면 바로 뒤).
	var outer := Vector2(SIZE.x + SIDE * 2.0, SIZE.y + HEADER + CHIN)
	var case_y := (HEADER - CHIN) * 0.5
	Kit.rounded_box(self, "MonitorCase", Vector3(outer.x, outer.y, DEPTH), Vector3(0, case_y, 0.03 - DEPTH * 0.5), case_metal, 0.03, 2)
	var top := half.y + HEADER
	var bottom := -half.y - CHIN
	# 베젤: 화면 둘레 각진 테(화면이 4cm 들어가 보인다) + 안쪽 황동 선.
	var rim := 0.05
	for side: float in [-1.0, 1.0]:
		Kit.box(self, "Bezel", Vector3(SIZE.x + rim * 2.0, rim, 0.04), Vector3(0, side * (half.y + rim * 0.5), 0.05), bezel_metal)
		Kit.box(self, "Bezel", Vector3(rim, SIZE.y, 0.04), Vector3(side * (half.x + rim * 0.5), 0, 0.05), bezel_metal)
		Kit.box(self, "BezelLip", Vector3(SIZE.x + 0.012, 0.006, 0.006), Vector3(0, side * (half.y + 0.003), 0.071), brass)
		Kit.box(self, "BezelLip", Vector3(0.006, SIZE.y, 0.006), Vector3(side * (half.x + 0.003), 0, 0.071), brass)
	# 볼트: 베젤 네 모서리 + 케이스 네 모서리(육각 머리).
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_bolt(Vector3(corner.x * (half.x + rim * 0.5), corner.y * (half.y + rim * 0.5), 0.07), 0.016, brass)
		_bolt(Vector3(corner.x * (outer.x * 0.5 - 0.035), (top - 0.035) if corner.y > 0 else (bottom + 0.035), 0.03), 0.014, brass)
	_build_header(half, brass, slot)
	_build_chin(half, bottom, brass, slot, bezel_metal)
	# 옆 환기구: 케이스 양옆에 가로 홈 7줄.
	for side: float in [-1.0, 1.0]:
		for i in range(7):
			Kit.box(self, "Vent", Vector3(0.006, 0.014, DEPTH * 0.6), Vector3(side * outer.x * 0.5, 0.62 - i * 0.055, 0.03 - DEPTH * 0.5), slot)
	# 벽 받침 팔(케이스 뒤 → 벽) 두 개와 벽 판.
	for y: float in [0.62, -0.62]:
		Kit.box(self, "WallArm", Vector3(0.09, 0.09, 0.1), Vector3(0, y, -0.135), bezel_metal)
		Kit.box(self, "WallPlate", Vector3(0.24, 0.2, 0.015), Vector3(0, y, -0.18), case_metal)
	# 배선관: 케이스 위 접속함에서 천장 쪽으로(방 천장 4.8m 안쪽에서 끝난다).
	var cable_x := outer.x * 0.5 - 0.2
	Kit.rounded_box(self, "JunctionBox", Vector3(0.18, 0.07, 0.09), Vector3(cable_x, top + 0.035, -0.03), bezel_metal, 0.012, 1)
	Kit.cylinder(self, "Conduit", 0.022, 1.0, Vector3(cable_x, top + 0.57, -0.05), case_metal, 8)
	Kit.cylinder(self, "ConduitClamp", 0.03, 0.03, Vector3(cable_x, top + 0.4, -0.05), brass, 8)
	face.mount(self, Vector3(0, 0, 0.033), SIZE, resolution)
	# 유리: 화면 위 아주 옅은 반사막(램프·조명이 유리에 비친다).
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


## 위 명판: 가운데 황동판 "DARTY SCOREBOARD", 왼쪽 전원·대기 램프 3개, 오른쪽 빨간 LIVE 램프.
func _build_header(half: Vector2, brass: Material, slot: Material) -> void:
	var y := half.y + 0.05 + (HEADER - 0.05) * 0.5
	Kit.rounded_box(self, "NamePlate", Vector3(0.66, 0.062, 0.012), Vector3(0, y, 0.036), brass, 0.008, 1)
	var plate := Kit.label(self, "NamePlateText", "DARTY  SCOREBOARD", Vector3(0, y, 0.0435), 64, Color("2a2218"), 0.0008)
	plate.font = Style.font("logo")
	plate.double_sided = false
	plate.shaded = true
	var lamps := [["LampPower", "57d37a"], ["LampReady", "ffb347"], ["LampSignal", "ffb347"]]
	for i in lamps.size():
		var x: float = -half.x + 0.03 + i * 0.05
		Kit.cylinder(self, "LampRing", 0.017, 0.012, Vector3(x, y, 0.034), slot, 10).rotation.x = PI / 2.0
		var lamp := Kit.sphere(self, lamps[i][0], 0.012, Vector3(x, y, 0.04), Kit.material("Monitor" + lamps[i][0], lamps[i][1], 0.0, 2.4 if i == 0 else 1.2))
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var live_x := half.x - 0.13
	Kit.rounded_box(self, "LivePlate", Vector3(0.2, 0.05, 0.01), Vector3(live_x, y, 0.035), slot, 0.008, 1)
	var live_lamp := Kit.sphere(self, "LiveLamp", 0.012, Vector3(live_x - 0.065, y, 0.041), Kit.material("MonitorLive", "ff4b3e", 0.0, 2.6))
	live_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var live := Kit.label(self, "LiveText", "LIVE", Vector3(live_x + 0.02, y, 0.041), 48, Color("ff6a5a"), 0.0008)
	live.font = Style.font("logo")
	live.shaded = false
	live.double_sided = false


## 아래 조작부: 왼쪽 스피커 그릴, 가운데 누름 버튼 3개(빨강·호박·초록), 오른쪽 다이얼 2개, 맨 아래 경고 띠.
func _build_chin(half: Vector2, bottom: float, brass: Material, slot: Material, dark: Material) -> void:
	var y := -half.y - 0.05 - (CHIN - 0.05) * 0.5 + 0.015
	Kit.rounded_box(self, "SpeakerGrille", Vector3(0.5, 0.12, 0.008), Vector3(-0.43, y, 0.034), dark, 0.01, 1)
	for i in range(6):
		Kit.box(self, "GrilleSlot", Vector3(0.44, 0.009, 0.004), Vector3(-0.43, y + 0.045 - i * 0.018, 0.039), slot)
	var buttons := ["d1493c", "e8a33a", "5fae6c"]
	for i in buttons.size():
		var x: float = -0.06 + i * 0.1
		Kit.cylinder(self, "ButtonCollar", 0.034, 0.012, Vector3(x, y, 0.035), brass, 12).rotation.x = PI / 2.0
		var button := Kit.cylinder(self, "PushButton", 0.025, 0.026, Vector3(x, y, 0.045), Kit.material("MonitorButton%d" % i, buttons[i], 0.0, 0.25), 12)
		button.rotation.x = PI / 2.0
	var tick_angles := [-0.7, 0.9]
	for i in range(2):
		var x: float = 0.36 + i * 0.17
		var knob := Kit.cylinder(self, "Dial", 0.04, 0.034, Vector3(x, y, 0.047), dark, 10)
		knob.rotation.x = PI / 2.0
		Kit.cylinder(self, "DialCap", 0.022, 0.006, Vector3(x, y, 0.066), brass, 10).rotation.x = PI / 2.0
		# 눈금 표시선(다이얼마다 다른 각도).
		var angle: float = tick_angles[i]
		var tick := Kit.box(self, "DialTick", Vector3(0.006, 0.03, 0.004), Vector3(x - sin(angle) * 0.012, y + cos(angle) * 0.012, 0.07),
			Kit.material("MonitorTick", "efe8d8"))
		tick.rotation.z = angle
	# 경고 띠: 조작부 맨 아래 노랑·검정 사선(QuadMesh UV 0~1 이라 셰이더 무늬가 늘어나지 않는다).
	var stripe := MeshInstance3D.new()
	stripe.name = "HazardStripe"
	var quad := QuadMesh.new()
	quad.size = Vector2(SIZE.x + SIDE * 2.0 - 0.1, 0.034)
	stripe.mesh = quad
	var shader := Shader.new()
	shader.code = HAZARD_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("stripes", Vector2(quad.size.x / 0.06, quad.size.y / 0.06))
	stripe.material_override = material
	stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stripe.position = Vector3(0, bottom + 0.032, 0.0315)
	add_child(stripe)


## 육각 볼트 머리(앞을 본다).
func _bolt(at: Vector3, radius: float, brass: Material) -> void:
	var bolt := Kit.cylinder(self, "Bolt", radius, 0.01, at, brass, 6)
	bolt.rotation.x = PI / 2.0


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
