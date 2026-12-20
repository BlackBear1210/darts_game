extends RefCounted
## 1인칭 손을 방의 등으로 비춘다(2026-12-19 사용자 "1인칭으로 보면 팔이 조명을 안 받는 것처럼 색이 다르고, 다른 플레이어가 보면 또 다르다").
##
## [왜 달랐나] 1인칭 손은 방과 떨어진 작은 3D 세계에서 그린다(first_person_hand_view.gd). 그 세계의 등은 고정값이라
##   방 색을 바꾸든 어두운 구석에 서든 손은 늘 같은 밝은 살구색이었고, 남이 보는 내 팔(방 안의 몸)은 방 등을 받아 따로 놀았다.
## [어떻게] 내 눈 둘레에 빛이 닿는 방의 등을 손 세계에 같은 자리 · 같은 색 · 같은 세기로 하나씩 세우고(쌍둥이 등),
##   그늘 색과 화면 톤(Environment)도 방의 것을 따른다. 그래서 조명 창(L)이나 방 색표를 바꾸면 손도 같이 바뀐다.
## 손 세계의 좌표는 카메라 기준이므로, 걷거나 고개를 돌리면 등 자리를 다시 놓는다.

## 등이 이만큼 더 가까워지면 켠다(m) — 손이 눈앞으로 뻗는 거리.
const ARM_REACH: float = 0.8
## 이만큼 걷거나(m) 고개를 돌렸을 때만(도) 다시 놓는다. 가만히 서 있으면 손 그리기를 쉰다.
const MOVE_STEP: float = 0.06
const TURN_STEP: float = 4.0
## 등 세기가 바뀌었는지 보는 간격(초) — 조명 창을 움직이는 동안에도 손이 따라온다.
const CHECK: float = 0.1

var _holder: Node3D
var _hand_env: Environment
var _world: WorldEnvironment
var _lights: Array[Light3D] = []
var _twins: Array[Light3D] = []
var _seen_at := Transform3D(Basis.IDENTITY, Vector3.INF)
var _seen_tone: float = -1.0
var _wait: float = 0.0


## viewport = 손 세계 · camera = 손 세계의 카메라. 씬에 들어 있던 고정 등은 방 등을 받은 뒤(collect) 끈다.
func _init(viewport: Node, camera: Camera3D) -> void:
	_holder = Node3D.new()
	_holder.name = "RoomTwins"
	viewport.add_child(_holder)
	_hand_env = camera.environment.duplicate() as Environment
	camera.environment = _hand_env


## 방 그림이 새로 생겼을 때(시작 · 테마 바꾸기) 등을 모아 쌍둥이를 세운다(game.gd refresh_lights).
func collect(lights: Array[Light3D], world: WorldEnvironment) -> void:
	for twin: Light3D in _twins:
		twin.queue_free()
	_twins.clear()
	_lights.clear()
	_world = world
	for light: Light3D in lights:
		var twin := light.duplicate(0) as Light3D
		for child: Node in twin.get_children():
			child.free()
		# 손 세계에는 벽도 가구도 없다 → 그림자는 필요 없다.
		twin.shadow_enabled = false
		twin.visible = false
		_holder.add_child(twin)
		_lights.append(light)
		_twins.append(twin)
	for fixed: String in ["RoomLight", "FillLight"]:
		var lamp := _holder.get_parent().get_node_or_null(fixed) as Light3D
		if lamp != null:
			lamp.visible = _lights.is_empty()
	_seen_tone = -1.0


## 매 프레임(손이 보일 때). 등을 다시 놓았으면 true → 손을 다시 그린다.
func follow(eye: Camera3D, delta: float) -> bool:
	if _lights.is_empty() or not is_instance_valid(_world) or _world.environment == null:
		return false
	var now: Transform3D = eye.global_transform
	var moved: bool = now.origin.distance_to(_seen_at.origin) > MOVE_STEP \
		or now.basis.z.angle_to(_seen_at.basis.z) > deg_to_rad(TURN_STEP)
	_wait -= delta
	if not moved:
		if _wait > 0.0:
			return false
		_wait = CHECK
		if is_equal_approx(_tone(), _seen_tone):
			return false
	_seen_at = now
	_seen_tone = _tone()
	_place(now)
	return true


## 방 불이 한순간에 꺼지거나 켜졌다(정전): CHECK(0.1초)를 기다리지 않고 이번 프레임에 맞춘다.
## 깜빡임 한 번은 0.04초라, 기다리면 방은 밝은데 손만 어두운 채로 지나간다(2026-12-20).
func snap(eye: Camera3D) -> void:
	_wait = 0.0
	_seen_tone = -1.0
	follow(eye, 0.0)


## 등과 그늘의 지금 세기를 한 숫자로(바뀌었는지만 본다).
func _tone() -> float:
	var env := _world.environment
	var sum: float = env.ambient_light_energy * (1.0 + env.ambient_light_color.r * 3.0 + env.ambient_light_color.b * 7.0)
	for i in range(_lights.size()):
		var light := _lights[i]
		if is_instance_valid(light) and light.is_visible_in_tree():
			sum += light.light_energy * (1.0 + light.light_color.r * 3.0 + light.light_color.b * 7.0) * (1.0 + i * 0.13)
	return sum


func _place(eye: Transform3D) -> void:
	var to_eye: Transform3D = eye.affine_inverse()
	for i in range(_lights.size()):
		var light := _lights[i]
		var twin := _twins[i]
		if not is_instance_valid(light):
			twin.visible = false
			continue
		var reach: float = INF
		if light is OmniLight3D: reach = (light as OmniLight3D).omni_range
		elif light is SpotLight3D: reach = (light as SpotLight3D).spot_range
		twin.visible = light.light_energy > 0.0 and light.is_visible_in_tree() \
			and light.global_position.distance_to(eye.origin) < reach + ARM_REACH
		if not twin.visible:
			continue
		twin.transform = to_eye * light.global_transform
		twin.light_color = light.light_color
		twin.light_energy = light.light_energy
	var room := _world.environment
	_hand_env.ambient_light_color = room.ambient_light_color
	_hand_env.ambient_light_energy = room.ambient_light_energy
	_hand_env.tonemap_mode = room.tonemap_mode
	_hand_env.tonemap_white = room.tonemap_white
	_hand_env.tonemap_exposure = room.tonemap_exposure
