extends RefCounted
## 방장 설정 모니터 — 월넛 액자 모니터(2026-12-15 사용자 결정: 12-14 시안 A "월넛 액자 모니터"로 바꾼다).
## 펍 거울 · 칠판처럼 월넛 액자 + 놋쇠 안쪽 띠 + 위 아치 장식(DARTY 각인), 기둥은 바 의자 다리처럼 깎은 나무 + 놋쇠 띠 두 줄,
## 받침은 무거운 둥근 나무 굽 + 놋쇠 테. 화면은 다트 머신 전광판과 같은 호박색 LED 점(led_matrix.gdshader).
## 예전 모니터(남색 화면 · 가는 막대 · 원판 · 민트 글자)와 같은 자리 · 같은 크기다 — 상호작용 자리(LoungeWorld.MONITOR)는 그대로.
##
## [좌표] center = 화면 가운데(부모 좌표). 앞(방 쪽) = +Z. 기둥 · 받침은 화면 뒤 0.1m 에 선다(화면 글자를 가리지 않게).
## [정전 카드] LED 화면 밝기 · 호박색 빛은 game/table/pub_light_rig.gd 가 저절로 끈다(led_matrix 의 brightness · 빛 노드).
const Kit = preload("res://art/mesh_kit.gd")
const RoundKit = preload("res://art/pub/round_kit.gd")
const LED_SHADER := preload("res://art/dart_machine/led_matrix.gdshader")
## 다트 머신 LED 와 같은 글꼴(주아, OFL) — 전광판 글자와 한 식구로 보이게.
const LED_FONT := preload("res://art/fonts/Jua-Regular.ttf")
const AMBER := Color("ffb347")
const AMBER_DIM := Color("c9822f")
const CREST_GOLD := Color("e0b56a")
## 화면 LED 점 수(가로 · 세로)와 유리 크기(m).
const SCREEN_CELLS := Vector2i(120, 74)
const SCREEN_SIZE := Vector2(0.94, 0.58)


## parent 아래에 모니터를 세운다. key_name = 상호작용 키 이름(설정에서 바꿀 수 있다 — 기본 F).
static func build(parent: Node3D, center: Vector3, key_name: String) -> Node3D:
	var walnut: Material = RoundKit.clay("WoodWalnut", "5b3d2b", 0.7)
	var brass: Material = RoundKit.clay("AgedBrass", "b58a4a", 0.4, 0.75)
	var ink: Material = RoundKit.clay("host_ink", "15110d", 0.6)
	var root := Node3D.new()
	root.name = "HostMonitor"
	root.position = Vector3(center.x, 0, center.z)
	parent.add_child(root)
	var y := center.y
	# 받침 · 놋쇠 테.
	var foot := RoundKit.rounded_profile(PackedVector2Array([Vector2(0, 0), Vector2(0.27, 0), Vector2(0.27, 0.035), Vector2(0.19, 0.06), Vector2(0.09, 0.085), Vector2(0, 0.09)]), 0.012, 3)
	RoundKit.lathe(root, "Foot", foot, Vector3(0, 0, -0.1), walnut, 36)
	Kit.mesh_node(root, "FootBrass", RoundKit.ring_mesh("host_monitor_foot_ring", 0.268, RoundKit.circle_profile(0.012, 6), 48), Vector3(0, 0.02, -0.1), brass)
	# 깎은 나무 기둥(아래 불룩 · 가운데 가늘게 · 위 목) + 놋쇠 띠 두 줄 + 액자를 받치는 멍에.
	var post := PackedVector2Array([Vector2(0, 0.085), Vector2(0.06, 0.085), Vector2(0.06, 0.12), Vector2(0.044, 0.16), Vector2(0.05, 0.24),
		Vector2(0.068, 0.3), Vector2(0.05, 0.36), Vector2(0.034, 0.42), Vector2(0.034, 0.9), Vector2(0.05, 0.93), Vector2(0.05, 0.99), Vector2(0, 0.99)])
	RoundKit.lathe(root, "Post", post, Vector3(0, 0, -0.1), walnut, 24)
	Kit.mesh_node(root, "PostBrassLow", RoundKit.ring_mesh("host_monitor_ring_low", 0.064, RoundKit.circle_profile(0.01, 6), 28), Vector3(0, 0.3, -0.1), brass)
	Kit.mesh_node(root, "PostBrassTop", RoundKit.ring_mesh("host_monitor_ring_top", 0.046, RoundKit.circle_profile(0.009, 6), 28), Vector3(0, 0.93, -0.1), brass)
	Kit.rounded_box(root, "Yoke", Vector3(0.14, 0.12, 0.08), Vector3(0, 1.02, -0.085), walnut, 0.02)
	# 액자 · 놋쇠 안쪽 띠 · 검은 속 · LED 화면.
	Kit.rounded_box(root, "Frame", Vector3(1.1, 0.74, 0.09), Vector3(0, y, -0.02), walnut, 0.04)
	Kit.rounded_box(root, "FrameBrass", Vector3(1.0, 0.64, 0.02), Vector3(0, y, 0.03), brass, 0.02)
	Kit.rounded_box(root, "ScreenBack", Vector3(0.96, 0.6, 0.012), Vector3(0, y, 0.042), ink, 0.012)
	_led_screen(root, Vector3(0, y, 0.0495), [["방장 설정", 24, AMBER], ["%s 키로 열기" % key_name, 17, AMBER_DIM]])
	# 위 아치 장식(펍 벽 아치와 같은 모양) + DARTY 각인.
	var crest := PackedVector2Array([Vector2(-0.3, 0), Vector2(0.3, 0)])
	for step in range(17):
		var angle := PI * step / 16.0
		crest.append(Vector2(cos(angle) * 0.3, sin(angle) * 0.13))
	Kit.mesh_node(root, "Crest", RoundKit.panel_mesh("host_monitor_crest", crest, 0.06), Vector3(0, y + 0.36, -0.05), walnut)
	var mark := Kit.label(root, "CrestMark", "DARTY", Vector3(0, y + 0.42, 0.0125), 34, CREST_GOLD, 0.0015)
	mark.font = LED_FONT
	# 화면이 앞쪽 바닥 · 손님에게 내는 은은한 호박색 빛.
	var light := OmniLight3D.new()
	light.name = "LedGlow"
	light.light_color = Color("ffae5c")
	light.light_energy = 0.3
	light.omni_range = 1.2
	light.position = Vector3(0, y, 0.45)
	root.add_child(light)
	return root


## LED 점 화면: 작은 SubViewport(점 하나 = 픽셀 하나)에 글자를 그리고 led_matrix 셰이더로 점을 찍는다.
## 글자가 바뀌지 않으므로 한 번만 그린다(UPDATE_ONCE) — 매 프레임 그리면 렉(2026-12-04 점수판 LED 교훈).
## lines = [[글, 글자 높이(점), 색], ...] 위에서 아래로 가운데 정렬. 가장자리에 옅은 점선 테두리.
static func _led_screen(parent: Node3D, at: Vector3, lines: Array) -> MeshInstance3D:
	var surface := SubViewport.new()
	surface.name = "LedCells"
	surface.size = SCREEN_CELLS
	surface.disable_3d = true
	surface.transparent_bg = false
	surface.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(surface)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.size = Vector2(SCREEN_CELLS)
	surface.add_child(back)
	var frame := ReferenceRect.new()
	frame.border_color = Color(AMBER_DIM, 0.55)
	frame.border_width = 1.0
	frame.editor_only = false
	frame.position = Vector2(2, 2)
	frame.size = Vector2(SCREEN_CELLS) - Vector2(4, 4)
	surface.add_child(frame)
	var total := 0.0
	for line: Array in lines:
		total += float(line[1])
	var gap: float = (float(SCREEN_CELLS.y) - total) / float(lines.size() + 1)
	var top := gap
	for line: Array in lines:
		var label := Label.new()
		label.text = str(line[0])
		label.add_theme_font_override("font", LED_FONT)
		label.add_theme_font_size_override("font_size", int(line[1]))
		label.add_theme_color_override("font_color", line[2])
		label.add_theme_constant_override("line_spacing", 0)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.position = Vector2(0, top - float(line[1]) * 0.12)
		label.size = Vector2(SCREEN_CELLS.x, float(line[1]) * 1.25)
		surface.add_child(label)
		top += float(line[1]) + gap
	var material := ShaderMaterial.new()
	material.shader = LED_SHADER
	material.set_shader_parameter("cells", surface.get_texture())
	material.set_shader_parameter("grid", Vector2(SCREEN_CELLS))
	var quad := QuadMesh.new()
	quad.size = SCREEN_SIZE
	var screen := MeshInstance3D.new()
	screen.name = "LedGlass"
	screen.mesh = quad
	screen.material_override = material
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.position = at
	parent.add_child(screen)
	return screen
