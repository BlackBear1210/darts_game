extends CanvasLayer
## [화면 카드] 정전·딸꾹질·유체이탈·망원경·원샷을 내 화면(1인칭 카메라 + 덮개 한 장씩)에 보인다(2026-11-21 새 카드).
##
## GameView 가 자식으로 하나 붙이고(화면 있는 실행만), _process 에서 조준(throw_input.aim_at)보다 먼저 apply 를 부른다
## → 카메라가 흔들리면 조준점(화면 가운데 → 과녁)도 같이 흔들린다. 그게 이 카드들의 방해다. 점수 판정은 건드리지 않는다.
## 효과 값은 경기 상태(card_effects 의 "mod" 이름, RoundRules.MOD_DEFAULTS)만 읽는다 — 여기서 새 상태를 만들지 않는다.
## 덮개는 짧은 셰이더 한 장(ColorRect)이라 그림 파일이 없다. 움직임 큰 효과는 "화면 흔들림 줄이기" 설정을 따른다.

const Preferences = preload("res://ui/player_preferences.gd")
## 정전(2026-11-28 사용자 요청): 펍 불이 다 나가고 **과녁도 안 보인다**(예전엔 과녁만 둥글게 밝혀 정전 의미가 없었다).
## 대신 가끔 불이 지지직 깜빡여 방이 잠깐씩 보인다 — 깜빡임 묶음 사이 간격(초)·한 묶음 길이(초)·초당 깜빡임 수.
## [2026-12-12 사용자 "원래대로 깜빡이게 두고 그걸 조명이 꺼지는 걸로"] 화면 덮개 대신 펍 불을 진짜로 끈다(game/table/pub_light_rig.gd).
##   깜빡이는 때 · 빠르기는 예전 그대로. 불은 탁 꺼지고 탁 켜진다 — 천천히 어두워지는 건 "졸림" 카드라 겹치지 않게 한다.
##   전구 · 벽등 갓 · 점수판 화면도 같이 꺼진다(점수 화면은 깜빡일 때도 켜지지 않는다). HUD(조준점 · 점수)는 그대로 보인다.
## BLACKOUT_LIT = 지지직 켜질 때 불 세기(평소 = 1). 예전 덮개가 화면을 25% 가리던 것과 같은 밝기다.
const FADE_RATE: float = 3.0
const BLACKOUT_LIT: float = 0.75
const FLICKER_GAP := Vector2(1.2, 3.2)
const FLICKER_LENGTH := Vector2(0.25, 0.6)
const FLICKER_RATE := Vector2(12.0, 20.0)
## "화면 흔들림 줄이기"를 켠 사람: 묶음마다 한 번만 짧게(초) 켜진다 — 1초에 크게 번쩍이는 횟수가 3번을 넘지 않는다(광과민 기준).
const CALM_FLASH: float = 0.12
## 딸꾹질(2026-11-28 사용자 요청 "정박으로 가다가 중간에 엇박"): 정박 간격(초) · 정박이 몇 번 이어진 뒤 엇박인가 ·
## 엇박은 빠른 박(정박 × 앞 값)과 느린 박(정박 × 뒤 값)이 번갈아 온다. 위로 튀는 각도(라디안).
const HICCUP_BEAT: float = 1.7
const HICCUP_STEADY := Vector2i(2, 3)
const HICCUP_OFFBEAT := Vector2(0.45, 1.7)
const HICCUP_KICK: float = 0.16
## 유체이탈: 몸 뒤·위로 물러나는 거리(m).
const OUTBODY_BACK: float = 1.4
const OUTBODY_UP: float = 0.8
## 망원경: 시야각(도)과 흔들림(라디안).
const SCOPE_FOV: float = 22.0
const SCOPE_DRIFT: float = 0.018
## 수전증(2026-12-19 사용자 "매 프레임 에임 좌표에 randf_range 오프셋"): 조준점이 흔들리는 폭(화면 높이의 비율).
## 화면이 아니라 조준점만 흔들린다 — 화면까지 흔들면 던지는 사람이 멀미한다. "화면 흔들림 줄이기"면 같은 폭을 천천히 오간다.
const SHAKE_RANGE: float = 0.055
const SHAKE_CALM_RATE: float = 14.0
## 민감도 500%: 휙 돌린 길에 남는 조준점 잔상 수명(초) · 한 개를 남기는 각도(라디안) · 한꺼번에 남는 수.
const TRAIL_SECONDS: float = 0.6
const TRAIL_STEP: float = 0.17
const TRAIL_MOST: int = 16
## 다이너마이트가 터진 뒤 화면 가장자리에 그을음이 남는 시간(초).
const SOOT_SECONDS: float = 2.6
## 원샷: 출렁이는 크기(라디안).
const ONESHOT_ROLL: float = 0.14

const SCOPE_SHADER := """
shader_type canvas_item;
uniform float strength = 0.0;
uniform float aspect = 1.777;
uniform vec2 aim = vec2(0.5);
void fragment() {
	vec2 d = (UV - vec2(0.5)) * vec2(aspect, 1.0);
	float r = length(d);
	float outside = smoothstep(0.40, 0.415, r);
	float rim = smoothstep(0.36, 0.40, r) * (1.0 - outside);
	vec2 c = (UV - aim) * vec2(aspect, 1.0);
	float cross = (1.0 - smoothstep(0.0015, 0.003, abs(c.x))) + (1.0 - smoothstep(0.0015, 0.003, abs(c.y)));
	COLOR = vec4(0.0, 0.0, 0.0, strength * max(max(outside, rim * 0.7), clamp(cross, 0.0, 1.0) * 0.55 * (1.0 - outside)));
}
"""

## 그을음: 터진 순간 주황빛으로 번쩍했다가 가장자리에 검은 얼룩이 남아 옅어진다.
const SOOT_SHADER := """
shader_type canvas_item;
uniform float flash = 0.0;
uniform float soot = 0.0;
uniform float aspect = 1.777;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec2 d = (UV - vec2(0.5)) * vec2(aspect, 1.0);
	float cloud = noise(d * 5.0) * 0.6 + noise(d * 13.0) * 0.4;
	float edge = smoothstep(0.30, 0.78, length(d) + (cloud - 0.5) * 0.55) * soot;
	vec3 fire = mix(vec3(1.0, 0.86, 0.50), vec3(0.95, 0.38, 0.08), clamp(length(d) * 1.4, 0.0, 1.0));
	float light = flash * 0.85;
	float alpha = max(light, edge * 0.92);
	COLOR = vec4(mix(vec3(0.05, 0.04, 0.035), fire, light / max(alpha, 0.001)), alpha);
}
"""

const CardGear = preload("res://art/characters/card_gear.gd")
const LightRig = preload("res://game/table/pub_light_rig.gd")
const BlackoutOutline = preload("res://game/match/blackout_outline.gd")

## 조준점이 화면 가운데에서 벗어난 만큼(화면 높이의 비율). GameView 가 DartThrowController.jitter 로 옮긴다.
var aim_shake := Vector2.ZERO
var _shake_goal := Vector2.ZERO
var _shake_next: float = 0.0
var _trail: CursorTrail
var _soot: ColorRect
var _blast_age: float = INF
var _scope: ColorRect
var _zoom: float = 0.0
var _hiccup: float = 0.0
var _next_hiccup: float = 0.0
## 정박이 몇 번 남았나(0 이 되면 다음 박은 엇박) · 다음 엇박이 빠른 박인가.
var _steady_left: int = 0
var _fast_next: bool = true
## 정전 깜빡임: 다음 묶음 시작 시각 · 지금 묶음 시작·끝 시각 · 초당 깜빡임 수.
var _flicker_next: float = 0.0
var _flicker_from: float = 0.0
var _flicker_until: float = 0.0
var _flicker_rate: float = 16.0
var _base_fov: float = -1.0
var _random := RandomNumberGenerator.new()
var _lights := LightRig.new()
var _outline := BlackoutOutline.new()


func _ready() -> void:
	layer = 4
	_random.randomize()
	_scope = _cover(SCOPE_SHADER, "Telescope")
	_soot = _cover(SOOT_SHADER, "Soot")
	_trail = CursorTrail.new()
	_trail.set_anchors_preset(Control.PRESET_FULL_RECT)
	_trail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_trail)


func _exit_tree() -> void:
	_lights.end()
	_outline.end()


## 정전이 펍 불을 쥐고 있는가(조명 창이 그동안 손대지 않는다).
func holds_lights() -> bool:
	return _lights.active


func _cover(code: String, title: String) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = title
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = code
	var material := ShaderMaterial.new()
	material.shader = shader
	rect.material = material
	rect.visible = false
	add_child(rect)
	return rect


## 내 카메라에 화면 카드를 건다. local = 내 캐릭터, active = 지금 던지는 사람(없으면 null), board = 과녁 가운데(월드).
## 정전은 내게 걸리면 바로, 던지는 사람에게 걸리면 모두의 화면이 어두워진다(in_dark). 나머지는 내게 걸린 것만 보인다.
func apply(camera: Camera3D, local: PlayerView, active: MatchPlayer, delta: float) -> void:
	if _base_fov < 0.0:
		_base_fov = camera.fov
	var mine: Dictionary = local.identity.card_effects
	var time: float = Time.get_ticks_msec() / 1000.0
	var motion: float = 0.0 if not Preferences.visual_effects else (0.3 if Preferences.reduced_motion else 1.0)
	var size: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = size.x / maxf(size.y, 1.0)
	# 정전
	var dark: bool = in_dark(mine, active)
	var level: float = blackout_level(time, dark, Preferences.reduced_motion)
	if dark:
		_lights.begin(get_parent(), camera.get_world_3d().environment)
		_lights.set_level(level)
	elif _lights.active:
		_lights.end()
	_draw_outlines(camera, dark, level > 0.0, delta)
	# 딸꾹질: 정박으로 화면(조준)이 위로 툭 튀다가, 가끔 한 박 빠르거나 느리게 튄다(엇박).
	if bool(mine.get("hiccup", false)):
		if time >= _next_hiccup:
			_hiccup = 1.0
			_next_hiccup = time + hiccup_gap()
	else:
		_next_hiccup = time + HICCUP_BEAT
		_steady_left = HICCUP_STEADY.x
		_fast_next = true
	_hiccup = move_toward(_hiccup, 0.0, delta * 3.5)
	camera.rotation.x += sin(_hiccup * PI) * HICCUP_KICK * maxf(motion, 0.5)
	# 원샷: 크게 출렁인다(취한 사람처럼 좌우로 쏠리고 화면이 기운다).
	if bool(mine.get("oneshot", false)) and motion > 0.0:
		camera.rotation.z += sin(time * 1.3) * ONESHOT_ROLL * motion
		camera.rotation.y += sin(time * 0.83 + 1.0) * 0.05 * motion
		camera.rotation.x += sin(time * 1.07) * 0.035 * motion
		camera.h_offset += sin(time * 0.9) * 0.15 * motion
	_shake_aim(bool(mine.get("caffeine", false)), time, delta)
	_trail.follow(camera, float(mine.get("mouse_scale", 1.0)) > 1.05 and Preferences.visual_effects, delta)
	_show_soot(camera, aspect, motion, delta)
	# 망원경: 시야를 확 좁히고 동그란 테두리만 남긴다. 손떨림처럼 천천히 흔들린다.
	_zoom = move_toward(_zoom, 1.0 if bool(mine.get("telescope", false)) else 0.0, delta * FADE_RATE)
	camera.fov = lerpf(_base_fov, SCOPE_FOV, _zoom)
	_scope.visible = _zoom > 0.0
	if _scope.visible:
		var scope := _scope.material as ShaderMaterial
		scope.set_shader_parameter("strength", _zoom)
		scope.set_shader_parameter("aspect", aspect)
		# 십자선은 조준점을 따라간다(2026-12-20 피드백 "망원경과 조준점이 따로 논다"). 조준점 자리 = DartThrowController.aim_screen.
		var game := get_parent() as GameView
		var sway: Vector2 = game.throw_input.sway_offset() if game != null and game.throw_input != null else Vector2.ZERO
		scope.set_shader_parameter("aim", Vector2(0.5, 0.5) + (sway + aim_shake * size.y) / size)
		camera.rotation.x += sin(time * 0.7) * SCOPE_DRIFT * _zoom
		camera.rotation.y += sin(time * 0.53 + 2.0) * SCOPE_DRIFT * _zoom
	# 유체이탈: 내 몸 뒤·위에서 본다(내 몸도 보이게). 벽에 막히면 그 앞까지만.
	if bool(mine.get("outbody", false)) and not local.fallen:
		var eye: Vector3 = camera.position
		var want: Vector3 = eye + camera.basis.z * OUTBODY_BACK + Vector3.UP * OUTBODY_UP
		var wall := camera.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, want, 1))
		if not wall.is_empty():
			want = (wall.position as Vector3) + (eye - (wall.position as Vector3)).normalized() * 0.25
		camera.position = want
		camera.cull_mask = 0xfffff


## 이 화면이 정전인가: 내가 받았으면 내 차례를 기다리지 않고 바로, 던지는 사람이 받았으면 모두(2027-01-02 사용자 "B 에게 썼는데 B 차례가 돼서야 걸린다").
static func in_dark(mine: Dictionary, active: MatchPlayer) -> bool:
	return bool(mine.get("blackout", false)) or (active != null and bool(active.card_effects.get("blackout", false)))


func _shake_aim(on: bool, time: float, delta: float) -> void:
	if not on:
		aim_shake = Vector2.ZERO
		return
	if not Preferences.reduced_motion:
		aim_shake = Vector2(_random.randf_range(-SHAKE_RANGE, SHAKE_RANGE), _random.randf_range(-SHAKE_RANGE, SHAKE_RANGE))
		return
	if time >= _shake_next:
		_shake_next = time + 0.12
		_shake_goal = Vector2(_random.randf_range(-SHAKE_RANGE, SHAKE_RANGE), _random.randf_range(-SHAKE_RANGE, SHAKE_RANGE))
	aim_shake = aim_shake.lerp(_shake_goal, 1.0 - exp(-SHAKE_CALM_RATE * delta))


## 내 손에서 다이너마이트가 터졌다(CardWorld).
func blast() -> void:
	_blast_age = 0.0


func _show_soot(camera: Camera3D, aspect: float, motion: float, delta: float) -> void:
	_blast_age += delta
	_soot.visible = _blast_age < SOOT_SECONDS
	if not _soot.visible:
		return
	var kick: float = exp(-_blast_age * 5.0) * motion
	camera.rotation.x += kick * 0.10
	camera.rotation.z += sin(_blast_age * 34.0) * kick * 0.06
	var cover := _soot.material as ShaderMaterial
	# 번쩍임은 한 번뿐이고, 화면 흔들림 줄이기면 거의 밝아지지 않는다.
	cover.set_shader_parameter("flash", exp(-_blast_age * 7.0) * (1.0 if motion >= 1.0 else 0.25))
	cover.set_shader_parameter("soot", 1.0 - smoothstep(0.6, SOOT_SECONDS, _blast_age))
	cover.set_shader_parameter("aspect", aspect)


## [2026-12-19 사용자 요청] 정전 동안 사람 · 바텐더 · 다트 · 다트머신을 흰 테두리 선으로만 보인다(blackout_outline.gd).
## [2026-12-20 사용자 요청] 불이 지지직 켜진 순간(lit)에는 사람 · 머신 · 손도 방과 같이 환해진다. 이름표 · 과녁 숫자 · 점수는 그때도 안 보인다.
func _draw_outlines(camera: Camera3D, dark: bool, lit: bool, delta: float) -> void:
	var game := get_parent() as GameView
	if game == null:
		return
	if not dark:
		if _outline.active:
			_outline.end()
			game.show_lights_out(false)
			game.flash_lights(true)
		return
	var began: bool = not _outline.active
	if began:
		_outline.begin(camera)
		game.show_lights_out(true)
	if began or _outline.lit != lit:
		_outline.flash(lit)
		game.flash_lights(lit)
	if _outline.board_changed(game.table.board):
		_outline.cover_board(game.table.board)
	if not _outline.due(delta):
		return
	for actor: PlayerView in game.actors.values():
		_outline.cover_person(actor, actor.identity.seat + 1)
	for npc: Node in get_tree().get_nodes_in_group(&"pub_npc"):
		_outline.cover_person(npc, BlackoutOutline.BARTENDER)
	if _outline.machine_due():
		_outline.cover(game.table.machine, BlackoutOutline.MACHINE)
	_outline.cover(game.thrown_darts(), BlackoutOutline.DART)


## 정전 중 불 세기(1 = 평소, 0 = 꺼짐). 묶음마다 불이 몇 번 지지직 켜졌다(BLACKOUT_LIT) 꺼진다 — 묶음 사이는 깜깜하다.
## calm = 화면 흔들림 줄이기: 묶음마다 CALM_FLASH 초 한 번만 켜진다.
func blackout_level(time: float, dark: bool, calm: bool = false) -> float:
	if not dark:
		_flicker_next = time + _random.randf_range(FLICKER_GAP.x * 0.5, FLICKER_GAP.y * 0.5)
		return 1.0
	if time >= _flicker_next:
		_flicker_from = time
		_flicker_until = time + _random.randf_range(FLICKER_LENGTH.x, FLICKER_LENGTH.y)
		_flicker_rate = _random.randf_range(FLICKER_RATE.x, FLICKER_RATE.y)
		_flicker_next = _flicker_until + _random.randf_range(FLICKER_GAP.x, FLICKER_GAP.y)
	if time >= _flicker_until:
		return 0.0
	var lit: bool = (time - _flicker_from) < CALM_FLASH if calm else sin((time - _flicker_from) * _flicker_rate * TAU) > 0.3
	return BLACKOUT_LIT if lit else 0.0


## 다음 딸꾹까지 걸리는 시간(초). 정박 HICCUP_STEADY 번 → 엇박 한 번(빠른 박·느린 박이 번갈아) → 다시 정박.
func hiccup_gap() -> float:
	if _steady_left > 0:
		_steady_left -= 1
		return HICCUP_BEAT
	_steady_left = _random.randi_range(HICCUP_STEADY.x, HICCUP_STEADY.y)
	var factor: float = HICCUP_OFFBEAT.x if _fast_next else HICCUP_OFFBEAT.y
	_fast_next = not _fast_next
	return HICCUP_BEAT * factor


## 민감도 500%: 시점이 휙 지나간 길에 조준점 잔상을 남긴다. 조준점은 늘 화면 가운데라, 얼마나 크게 돌았는지가 이걸로 보인다.
## [2026-12-20 피드백] 마우스 화살표 → 조준점(ui/aim_reticle.gd)과 같은 모양. 오래된 잔상일수록 색이 바뀌며 옅어진다.
class CursorTrail extends Control:
	const Reticle = preload("res://ui/aim_reticle.gd")
	var _marks: Array[Vector3] = []
	var _look := Vector2.ZERO
	var _scale: float = 1.0

	func follow(camera: Camera3D, on: bool, delta: float) -> void:
		var look := Vector2(camera.rotation.y, camera.rotation.x)
		if not on and _marks.is_empty():
			_look = look
			visible = false
			return
		visible = true
		for index in range(_marks.size() - 1, -1, -1):
			_marks[index].z += delta
			if _marks[index].z > TRAIL_SECONDS: _marks.remove_at(index)
		var turn := Vector2(angle_difference(_look.x, look.x), look.y - _look.y)
		if on and turn.length() > TRAIL_STEP:
			var steps: int = mini(int(turn.length() / TRAIL_STEP), 6)
			for k in range(steps):
				var at: Vector2 = _look + turn * float(k) / steps
				_marks.append(Vector3(at.x, at.y, 0.0))
			while _marks.size() > TRAIL_MOST: _marks.pop_front()
			_look = look
		elif not on:
			_look = look
		_scale = size.y * 0.5 / tan(deg_to_rad(camera.fov) * 0.5)
		queue_redraw()

	func _draw() -> void:
		for index in range(_marks.size()):
			var mark: Vector3 = _marks[index]
			var away := Vector2(angle_difference(_look.x, mark.x), mark.y - _look.y)
			if absf(away.x) > 1.2 or absf(away.y) > 1.0:
				continue
			var left: float = 1.0 - mark.z / TRAIL_SECONDS
			# 새 잔상부터 차례로 색이 바뀐다 → 길을 따라 색띠가 이어진다.
			var tint: Color = CardGear.TRAIL_COLORS[1 + (_marks.size() - 1 - index) % (CardGear.TRAIL_COLORS.size() - 1)]
			# 휙 지나가도 조준점 모양으로 읽히게 네 줄을 길고 굵게 그린다.
			draw_set_transform(size * 0.5 - Vector2(tan(away.x), tan(away.y)) * _scale, 0.0, Vector2.ONE * size.y / 900.0)
			for width: float in [9.0, 5.0]:
				var color: Color = Color(Reticle.INK, 0.75 * left) if width > 6.0 else Color(tint, minf(1.4 * left, 1.0))
				var edge: float = 2.0 if width > 6.0 else 0.0
				if Preferences.reticle_shape == 1:
					draw_arc(Vector2.ZERO, Reticle.OPEN_RADIUS * 1.5, 0.0, TAU, 28, color, width, true)
					continue
				for way: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
					draw_line(way * (Reticle.OPEN_RADIUS * 0.7 - edge), way * (Reticle.OPEN_RADIUS * 0.7 + Reticle.ARM * 3.0 + edge), color, width, true)
