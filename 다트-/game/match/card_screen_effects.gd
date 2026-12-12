extends CanvasLayer
## [화면 카드] 정전·딸꾹질·유체이탈·망원경·원샷을 내 화면(1인칭 카메라 + 덮개 한 장씩)에 보인다(2026-11-21 새 카드).
##
## GameView 가 자식으로 하나 붙이고(화면 있는 실행만), _process 에서 조준(throw_input.aim_at)보다 먼저 apply 를 부른다
## → 카메라가 흔들리면 조준점(화면 가운데 → 과녁)도 같이 흔들린다. 그게 이 카드들의 방해다. 점수 판정은 건드리지 않는다.
## 효과 값은 경기 상태(card_effects 의 "mod" 이름, RoundRules.MOD_DEFAULTS)만 읽는다 — 여기서 새 상태를 만들지 않는다.
## 덮개는 짧은 셰이더 한 장(ColorRect)이라 그림 파일이 없다. 움직임 큰 효과는 "화면 흔들림 줄이기" 설정을 따른다.

const Preferences = preload("res://ui/player_preferences.gd")
## 정전(2026-11-28 사용자 요청): 펍 불이 다 나가고 **과녁도 안 보인다**(예전엔 과녁만 둥글게 밝혀 정전 의미가 없었다).
## 대신 가끔 불이 지지직 깜빡여 잠깐씩만 보인다 — 깜빡임 묶음 사이 간격(초)·한 묶음 길이(초)·초당 깜빡임 수.
## [2026-12-12 사용자 "원래대로 깜빡이게 두고 그걸 조명이 꺼지는 걸로"] 화면 덮개 대신 펍 불을 진짜로 끈다(game/table/pub_light_rig.gd).
##   깜빡이는 때 · 빠르기는 예전 그대로. 불은 탁 꺼지고 탁 켜진다 — 천천히 어두워지는 건 "졸림" 카드라 겹치지 않게 한다.
##   전구 · 벽등 갓 · 점수판 화면도 같이 꺼진다(화면은 대기 불빛만). HUD(조준점 · 점수)는 그대로 보인다.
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
## 원샷: 출렁이는 크기(라디안).
const ONESHOT_ROLL: float = 0.14

const SCOPE_SHADER := """
shader_type canvas_item;
uniform float strength = 0.0;
uniform float aspect = 1.777;
void fragment() {
	vec2 d = (UV - vec2(0.5)) * vec2(aspect, 1.0);
	float r = length(d);
	float outside = smoothstep(0.40, 0.415, r);
	float rim = smoothstep(0.36, 0.40, r) * (1.0 - outside);
	float cross = (1.0 - smoothstep(0.0015, 0.003, abs(d.x))) + (1.0 - smoothstep(0.0015, 0.003, abs(d.y)));
	COLOR = vec4(0.0, 0.0, 0.0, strength * max(max(outside, rim * 0.7), clamp(cross, 0.0, 1.0) * 0.35 * (1.0 - outside)));
}
"""

const LightRig = preload("res://game/table/pub_light_rig.gd")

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


func _ready() -> void:
	layer = 4
	_random.randomize()
	_scope = _cover(SCOPE_SHADER, "Telescope")


func _exit_tree() -> void:
	_lights.end()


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
## 정전은 던지는 사람에게 걸리면 모두의 화면이 어두워진다(펍 불이 나간다). 나머지는 내게 걸린 것만 보인다.
func apply(camera: Camera3D, local: PlayerView, active: MatchPlayer, delta: float) -> void:
	if _base_fov < 0.0:
		_base_fov = camera.fov
	var mine: Dictionary = local.identity.card_effects
	var time: float = Time.get_ticks_msec() / 1000.0
	var motion: float = 0.0 if not Preferences.visual_effects else (0.3 if Preferences.reduced_motion else 1.0)
	var size: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = size.x / maxf(size.y, 1.0)
	# 정전
	var dark: bool = active != null and bool(active.card_effects.get("blackout", false))
	var level: float = blackout_level(time, dark, Preferences.reduced_motion)
	if dark:
		_lights.begin(get_parent(), camera.get_world_3d().environment)
		_lights.set_level(level)
	elif _lights.active:
		_lights.end()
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
	# 망원경: 시야를 확 좁히고 동그란 테두리만 남긴다. 손떨림처럼 천천히 흔들린다.
	_zoom = move_toward(_zoom, 1.0 if bool(mine.get("telescope", false)) else 0.0, delta * FADE_RATE)
	camera.fov = lerpf(_base_fov, SCOPE_FOV, _zoom)
	_scope.visible = _zoom > 0.0
	if _scope.visible:
		var scope := _scope.material as ShaderMaterial
		scope.set_shader_parameter("strength", _zoom)
		scope.set_shader_parameter("aspect", aspect)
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
