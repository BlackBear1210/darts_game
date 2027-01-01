extends Node3D
## [2026-12-04 사용자 요청 ④] 과녁 벽 오른쪽 "투척 안내"판을 칠판으로.
##   "옆 점수판은 디지털이지만 안내판은 칠판 느낌. 글씨도 칠판에 분필로 쓴 느낌, 아래 지우개와 분필 3색(흰색 · 형광 파랑 · 형광 노랑).
##    크기를 기존 안내판보다 키우고, 글씨도 더 크게 형광 노란색으로."
##
## 이 노드는 방 생성기(art/pub/room/room_board.gd build_board_wall)가 칠판면 바로 앞에 놓고, 게임을 켤 때(_ready) 글씨를 그린다:
##   SubViewport(2D) 두 겹에 한 번 그려 그림(ImageTexture)으로 굳힌 뒤 칠판면 크기 판(QuadMesh)에 붙인다(_bake — 처음 한 번만).
##   생성 장면(pub_game.tscn)에는 이 노드와 board_size 만 저장된다.
##   ① 칠판 바탕(_Slate): 짙은 청록 슬레이트 + 지우개로 문지른 뿌연 자국(가로로 길게) + 가장자리 분필 가루.
##   ② 분필 글씨(_Chalk, CHALK_SHADER): 손글씨 글꼴(나눔손글씨 펜)을 한 글자씩 살짝 기울이고 높낮이를 흔들어 손글씨처럼 쓰고,
##      셰이더가 획을 가로 결 무늬로 군데군데 비워 분필 긁힌 느낌을 낸다. 글씨 둘레에는 옅은 가루 번짐을 한 번 더 그린다.
##      글씨 = 형광 노랑(CHALK_YELLOW). 밑줄·마우스 그림·작은 다트 낙서는 흰색·형광 파랑 분필.
##   칠판 아래 받침대 · 지우개 · 분필 3개(3D)는 room_board.gd 가 만든다(이 노드 밖 — 묶기 대상).
## [2026-12-04 오후] 글씨체 = 나눔손글씨 펜(Style.font("chalk") · SIL OFL 1.1 · art/fonts/README.md). 사용자 허락으로 받아 넣었다.
##   펜 글씨는 같은 크기에서 주아보다 작고 가늘어 → 크기 PEN_SCALE 배 · 획 굵게(lounge_style CHALK_EMBOLDEN).
##   1인칭 거리(던지는 선)에서 작은 줄이 안 읽혀 둘째 줄(하는 일)을 70 → 90 으로 키웠다(사진 비교 후).
##   키운 둘째 줄이 마우스 그림에 닿지 않게, 마우스 왼쪽 끝 앞까지만 들어가는 크기로 줄인다(_spread_width).
##   글꼴이 없으면(파일을 지웠을 때) Style.font 가 운영체제 글꼴로 대신 쓴다.
## 실행 중에 만든 판이라 메시 묶기(art/static_batch.gd)에서 뺀다(NO_BATCH_NAMES "ThrowGuide").

const Style = preload("res://ui/lounge_style.gd")

## 칠판면 크기(m) — 생성기가 정해 저장한다. 그림 촘촘함(px/m).
@export var board_size := Vector2(1.5, 2.2)
const PX_PER_M := 420.0
## [2026-12-11 사용자 "점수판 배경과 오른쪽 칠판 배경을 같은 색으로, 더 어둡게"] 짙은 청록(1f2b27) → 먹빛 슬레이트.
##   벽 점수판 바탕(art/dart_machine/score_display.gd 팔레트 "slate" bg)과 같은 색이다. 둘 중 하나를 바꾸면 같이 바꾼다.
## [2026-12-19] 펍 색을 병초록으로 정하면서 초록 기운이 도는 먹색으로 바꿨다(점수판은 같은 어둡기의 밤색 "mahogany").
const SLATE := Color("1e241d")
## 분필 색: 마른 노랑(글씨) · 마른 파랑 · 흰색. 예전 형광색은 "네온이라 눈이 아프다"는 의견으로 바꿨다(2026-12-18).
const CHALK_YELLOW := Color("ecd08a")
const CHALK_BLUE := Color("a9c3c4")
const CHALK_WHITE := Color("f2f0e6")
## 안내 줄: [누르는 것, 하는 일, 마우스에서 칠할 단추(-1 왼쪽 · 1 오른쪽)].
## 나눔손글씨 펜은 같은 글자 크기에서 주아보다 글자가 작게 보인다 → 이만큼 키워 쓴다(칠판 폭 안에 들어가는 값).
const PEN_SCALE := 1.22
const LINES := [["좌클릭", "꾹 눌러 던지기", -1], ["우클릭", "충전 취소", 1]]
## 칠판 글씨를 조금 빛나게(어두운 펍에서도 형광이 산다). 바탕 슬레이트도 같이 아주 살짝 밝아진다.
const GLOW := 0.32

const CHALK_SHADER := """
shader_type canvas_item;
uniform float seed = 3.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233)) + seed) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
void fragment() {
	// 분필 결: 가로로 길쭉한 무늬(분필을 옆으로 끈 자국) + 낱알. 결이 비는 곳은 칠판이 비친다.
	vec2 p = FRAGCOORD.xy;
	float streak = noise(p * vec2(0.09, 0.55));
	float fine = noise(p * 0.9);
	float grain = hash(floor(p));
	float keep = smoothstep(0.22, 0.62, streak * 0.55 + fine * 0.3 + grain * 0.25);
	COLOR.a *= mix(0.38, 1.0, keep);
	COLOR.rgb *= mix(0.86, 1.06, grain);
}
"""


## 한 번 그린 칠판 그림(모든 방·테마 다시 만들기가 같이 쓴다). 다시 만들 때마다 그리지 않는다.
static var _baked: ImageTexture


func _ready() -> void:
	if _baked == null:
		await _bake()
	if _baked == null or not is_inside_tree():
		# 화면 없는 서버(헤드리스)는 그림을 읽을 수 없다 — 뒤의 빈 칠판면(ChalkBoard 메시)만 남는다.
		return
	# 칠판면 판: 방 조명을 받는 재질(칠판처럼) + 글씨만 살짝 빛나게(emission = 같은 그림).
	var face := MeshInstance3D.new()
	face.name = "ChalkFace"
	var quad := QuadMesh.new()
	quad.size = board_size
	face.mesh = quad
	var look := StandardMaterial3D.new()
	look.albedo_texture = _baked
	look.roughness = 0.96
	look.emission_enabled = true
	look.emission_texture = _baked
	look.emission_energy_multiplier = GLOW
	look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	face.material_override = look
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)


## 2D 그림판(SubViewport)에 한 번 그려 그림(ImageTexture)으로 굳히고 그림판은 지운다.
## (살아 있는 ViewportTexture 는 방 그림을 복제할 때 "Viewport Texture must be set" 오류를 내고, 매 프레임 메모리도 잡는다.)
func _bake() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var size_px := Vector2i(board_size * PX_PER_M)
	var viewport := SubViewport.new()
	viewport.name = "ChalkTexture"
	viewport.size = size_px
	viewport.disable_3d = true
	viewport.transparent_bg = false
	viewport.msaa_2d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var slate := _Slate.new()
	slate.area = Vector2(size_px)
	viewport.add_child(slate)
	var chalk := _Chalk.new()
	chalk.area = Vector2(size_px)
	var shader := Shader.new()
	shader.code = CHALK_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	chalk.material = material
	viewport.add_child(chalk)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if _baked == null and is_instance_valid(viewport):
		var image := viewport.get_texture().get_image()
		if image != null and not image.is_empty():
			image.generate_mipmaps()
			_baked = ImageTexture.create_from_image(image)
	if is_instance_valid(viewport):
		viewport.queue_free()


## 칠판 바탕: 슬레이트 + 지우개 자국 + 가장자리 가루.
class _Slate extends Node2D:
	var area := Vector2(630, 924)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, area), SLATE)
		var rng := RandomNumberGenerator.new()
		rng.seed = 2412
		# 지우개로 가로로 문지른 넓은 자국(옅은 흰 타원 여러 겹).
		for i in range(9):
			var center := Vector2(rng.randf_range(0.15, 0.85) * area.x, rng.randf_range(0.08, 0.95) * area.y)
			var stretch := Vector2(rng.randf_range(2.6, 4.2), 1.0)
			draw_set_transform(center, rng.randf_range(-0.12, 0.12), stretch)
			var radius := rng.randf_range(34.0, 70.0)
			for k in range(4):
				draw_circle(Vector2.ZERO, radius * (1.0 - k * 0.2), Color(1, 1, 1, 0.022))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# 가장자리(받침대 쪽 아래)에 분필 가루가 뿌옇게.
		for i in range(5):
			draw_rect(Rect2(0, area.y - 10.0 - i * 9.0, area.x, 10.0), Color(1, 1, 1, 0.03 - i * 0.005))


## 분필 글씨 · 낙서. 셰이더(CHALK_SHADER)가 획을 거칠게 만든다.
class _Chalk extends Node2D:
	var area := Vector2(630, 924)
	var _rng := RandomNumberGenerator.new()

	func _draw() -> void:
		_rng.seed = 1204
		var font: Font = Style.font("chalk")
		var unit := area.x / 630.0
		var pen := unit * PEN_SCALE
		# 제목(가운데) + 파란 물결 밑줄.
		_write(font, "투척 안내", Vector2(area.x * 0.5, 150.0 * unit), int(112 * pen), CHALK_YELLOW, true)
		_wavy(Vector2(70, 188) * unit, Vector2(area.x - 70 * unit, 188 * unit), 8.0 * unit, CHALK_BLUE, 7.0 * unit)
		# 안내 두 줄: 누르는 것(크게) + 하는 일 + 오른쪽 마우스 그림(누르는 단추를 형광 파랑으로).
		# 하는 일 줄은 마우스 그림 왼쪽 끝 앞에서 멈추게 크기를 맞춘다(두 줄 같은 크기 — 긴 줄 기준).
		var task_size := int(90 * pen)
		var room := area.x - (112 + 44 + 16) * unit - 56 * unit
		for line in LINES:
			while task_size > 40 and _spread_width(font, line[1], task_size) > room:
				task_size -= 2
		for i in LINES.size():
			var top := (262.0 + i * 300.0) * unit
			_write(font, LINES[i][0], Vector2(52 * unit, top + 82 * unit), int(96 * pen), CHALK_YELLOW, false)
			_write(font, LINES[i][1], Vector2(56 * unit, top + 182 * unit), task_size, CHALK_YELLOW, false)
			_mouse(Vector2(area.x - 112 * unit, top + 64 * unit), unit, int(LINES[i][2]))
			if i < LINES.size() - 1:
				_dashes(Vector2(60 * unit, top + 236 * unit), Vector2(area.x - 60 * unit, top + 236 * unit), CHALK_WHITE, unit)
		# 아래 오른쪽: 과녁으로 날아가는 작은 다트 낙서(흰 분필 과녁 · 파란 다트).
		_doodle(Vector2(area.x - 110 * unit, area.y - 80 * unit), unit)

	## 손글씨처럼: 한 글자씩 기울기 · 높낮이를 살짝 흔든다. 먼저 옅은 가루 번짐(조금씩 어긋나게 세 번) → 본 획.
	func _write(font: Font, text: String, at: Vector2, size: int, color: Color, centered: bool) -> void:
		# 가운데 글은 칠판 폭, 왼쪽 글은 마우스 그림 앞까지만 쓴다(영어는 더 길어서 줄여야 들어간다).
		var unit := area.x / 630.0
		var room := area.x - 60.0 * unit if centered else area.x - 172.0 * unit - at.x
		var needed := _spread_width(font, text, size)
		if needed > room:
			size = int(size * room / needed)
		text = tr(text)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var x := at.x - width * 0.5 if centered else at.x
		for letter in text:
			var advance := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			if letter == " ":
				x += advance
				continue
			var tilt := _rng.randf_range(-0.07, 0.07)
			var lift := _rng.randf_range(-size * 0.04, size * 0.04)
			var origin := Vector2(x + advance * 0.5, at.y + lift)
			draw_set_transform(origin, tilt, Vector2.ONE)
			var offset := Vector2(-advance * 0.5, 0)
			for k in range(3):
				var dust := Vector2(_rng.randf_range(-2.5, 2.5), _rng.randf_range(-2.5, 2.5)) * (size / 96.0)
				draw_string(font, offset + dust, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(color, 0.16))
			draw_string(font, offset, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(color, 0.97))
			x += advance + size * 0.02
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	## _write 가 실제로 차지하는 폭(글자 사이 간격 포함).
	func _spread_width(font: Font, text: String, size: int) -> float:
		var width := 0.0
		for letter in tr(text):
			width += font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			if letter != " ":
				width += size * 0.02
		return width

	## 물결 밑줄(분필로 한 번에 그은 듯 굵기가 조금씩 다르다).
	func _wavy(from: Vector2, to: Vector2, wave: float, color: Color, thick: float) -> void:
		var points := PackedVector2Array()
		var steps := 48
		for i in range(steps + 1):
			var t := float(i) / steps
			points.append(from.lerp(to, t) + Vector2(0, sin(t * TAU * 3.0) * wave))
		draw_polyline(points, Color(color, 0.25), thick * 1.8, true)
		draw_polyline(points, Color(color, 0.95), thick, true)

	## 점선(줄 나눔).
	func _dashes(from: Vector2, to: Vector2, color: Color, unit: float) -> void:
		var length := from.distance_to(to)
		var d := 0.0
		while d < length:
			var a := from.lerp(to, d / length)
			var b := from.lerp(to, minf(d + 22.0 * unit, length) / length)
			draw_line(a + Vector2(0, _rng.randf_range(-1.5, 1.5)), b, Color(color, 0.7), 4.0 * unit, true)
			d += 38.0 * unit

	## 분필 마우스 그림: 흰 테두리 + 가운데 선 + 누르는 쪽 단추만 형광 파랑으로 칠한다.
	func _mouse(center: Vector2, unit: float, button: int) -> void:
		var half := Vector2(44, 66) * unit
		var body := PackedVector2Array()
		for i in range(33):
			var a := float(i) / 32.0 * TAU
			# 위가 조금 좁은 달걀 모양.
			var squeeze := 0.86 if sin(a) < 0.0 else 1.0
			body.append(center + Vector2(cos(a) * half.x * squeeze, sin(a) * half.y))
		# 누르는 쪽 단추(위 절반의 왼쪽/오른쪽).
		# 가운데 선 아래 끝 → 위 꼭대기(−90°)에서 누르는 쪽 옆(왼쪽 −180° · 오른쪽 0°)까지 둘레를 따라.
		var fill := PackedVector2Array([center + Vector2(0, -half.y * 0.08)])
		for i in range(13):
			var a := -PI * 0.5 + button * (float(i) / 12.0) * PI * 0.5
			fill.append(center + Vector2(cos(a) * half.x * 0.86, sin(a) * half.y))
		draw_colored_polygon(fill, Color(CHALK_BLUE, 0.85))
		body.append(body[0])
		draw_polyline(body, Color(CHALK_WHITE, 0.92), 6.0 * unit, true)
		draw_line(center + Vector2(0, -half.y), center + Vector2(0, -half.y * 0.08), Color(CHALK_WHITE, 0.9), 5.0 * unit, true)
		draw_line(center + Vector2(-half.x * 0.86, -half.y * 0.08), center + Vector2(half.x * 0.86, -half.y * 0.08), Color(CHALK_WHITE, 0.9), 5.0 * unit, true)

	## 작은 과녁(흰 동그라미 셋 + 가운데 점)과 날아가는 파란 다트(선 세 개 꼬리).
	func _doodle(center: Vector2, unit: float) -> void:
		for r: float in [46.0, 30.0, 14.0]:
			draw_arc(center, r * unit, 0.0, TAU, 40, Color(CHALK_WHITE, 0.85), 4.5 * unit, true)
		draw_circle(center, 5.0 * unit, Color(CHALK_YELLOW, 0.95))
		var tip := center + Vector2(-8, -6) * unit
		var tail := tip + Vector2(-118, -30) * unit
		draw_line(tail, tip, Color(CHALK_BLUE, 0.95), 6.0 * unit, true)
		for side: float in [-1.0, 1.0]:
			draw_line(tail, tail + Vector2(-22, side * 20 - 6) * unit, Color(CHALK_BLUE, 0.95), 5.0 * unit, true)
		# 날아가는 줄(점 세 개).
		for k in range(3):
			draw_circle(tail + Vector2(-36 - k * 24, -6 - k * 4) * unit, 3.5 * unit, Color(CHALK_WHITE, 0.6))
