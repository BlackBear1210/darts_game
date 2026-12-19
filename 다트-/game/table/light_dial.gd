extends RefCounted
## 조명 조절(2026-12-19 사용자 "밝기를 바꿀 수 있게 버튼으로 만들어봐. 실시간으로 바뀌는 걸 보면서 비교해볼 거야").
##
## 방의 전등 · 그늘 빛 · 번짐에 배율을 곱한다. 값은 내 화면에만 걸리고 저장된다(Preferences.light_*). 창은 ui/light_panel.gd.
##   lamp   등 밝기   : 펜던트 · 벽등 · 과녁 등 · 무대 핀(모든 Light3D)
##   corner 구석 밝기 : 등이 안 닿는 곳의 밝기(방 환경의 주변광)
##   warmth 빛 색     : -1 푸르게 ~ 0 그대로 ~ 1 노랗게
##   glow   번짐      : 전구 · 간판 둘레가 번지는 정도
## 원래 값은 등마다 메타(BASE)에 적어 두고 늘 거기서 다시 계산한다 → 여러 번 움직여도 값이 쌓이지 않는다.
## 정전 카드(pub_light_rig.gd)가 불을 쥐고 있는 동안에는 손대지 않고, 돌려준 뒤에 건다.

const Preferences = preload("res://ui/player_preferences.gd")
const BASE := &"dial_base"
const COOL := Vector3(0.74, 0.92, 1.22)
const WARM := Vector3(1.10, 0.93, 0.64)
## 처음 값: [등 밝기, 구석 밝기, 빛 색, 번짐].
const DEFAULTS: Array[float] = [1.0, 1.0, 0.0, 1.0]
## 고르기 낱말 → 값. 팀이 나란히 비교할 네 가지.
const PRESETS: Dictionary = {
	"은은하게": [1.0, 1.0, 0.0, 1.0],
	"어둡게": [0.75, 0.55, 0.05, 1.1],
	"밝게": [1.3, 1.6, 0.0, 0.9],
	"노랗게": [1.1, 1.1, 0.75, 1.1],
}

var _lights: Array[Light3D] = []
var _world: WorldEnvironment
var _pending: bool = false


## 지금 저장된 네 값.
static func values() -> Array[float]:
	return [Preferences.light_lamp, Preferences.light_corner, Preferences.light_warmth, Preferences.light_glow]


static func store(next: Array) -> void:
	Preferences.light_lamp = clampf(float(next[0]), 0.2, 2.0)
	Preferences.light_corner = clampf(float(next[1]), 0.0, 2.5)
	Preferences.light_warmth = clampf(float(next[2]), -1.0, 1.0)
	Preferences.light_glow = clampf(float(next[3]), 0.0, 2.5)


## 방 그림이 새로 생겼을 때(테마 바꾸기 포함) 등을 다시 모으고 지금 값을 건다.
func collect(roots: Array[Node]) -> void:
	_lights.clear()
	_world = null
	for root: Node in roots:
		if root == null: continue
		for node in root.find_children("*", "Light3D", true, false):
			# 꺼져 있는 등(카메라 플래시처럼 잠깐 켜는 것)은 그 물건이 세기를 직접 정한다.
			if (node as Light3D).light_energy > 0.0 or node.has_meta(BASE): _lights.append(node)
		if _world == null:
			_world = root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	_pending = true


## 모은 등과 방 환경(1인칭 손 세계가 똑같이 비춘다 — art/characters/hand_light.gd).
func lights() -> Array[Light3D]:
	return _lights


func world() -> WorldEnvironment:
	return _world


## 값이 바뀌었다 → 다음 tick 에서 건다.
func mark() -> void:
	_pending = true


## 매 프레임. busy = 정전 카드가 불을 쥐고 있는가.
func tick(busy: bool) -> void:
	if busy or not _pending:
		return
	_pending = false
	apply(values())


func apply(now: Array) -> void:
	var tint := _tint(float(now[2]))
	for light in _lights:
		if not is_instance_valid(light): continue
		if not light.has_meta(BASE): light.set_meta(BASE, [light.light_energy, light.light_color])
		var base: Array = light.get_meta(BASE)
		light.light_energy = float(base[0]) * float(now[0])
		light.light_color = _mixed(base[1], tint)
	if not is_instance_valid(_world) or _world.environment == null:
		return
	var env := _world.environment
	if not env.has_meta(BASE): env.set_meta(BASE, [env.ambient_light_energy, env.ambient_light_color, env.glow_intensity])
	var base: Array = env.get_meta(BASE)
	env.ambient_light_energy = float(base[0]) * float(now[1])
	env.ambient_light_color = _mixed(base[1], tint)
	env.glow_intensity = float(base[2]) * float(now[3])


static func _tint(warmth: float) -> Vector3:
	return Vector3.ONE.lerp(WARM if warmth > 0.0 else COOL, absf(warmth))


static func _mixed(color: Color, tint: Vector3) -> Color:
	return Color(color.r * tint.x, color.g * tint.y, color.b * tint.z, color.a)
