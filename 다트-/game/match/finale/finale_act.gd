extends Node3D
## 막 하나(벌칙이나 축하)의 틀. 모든 화면이 같은 시각 t 로 같은 장면을 그린다 → 자세와 자리는 t 만 보고 정한다.
## 한 번만 나야 하는 것(소리 · 터지는 효과)은 cue() 로 감싼다.
##   PROPS 쓰는 소품 이름(뽑기가 도는 동안 한 프레임에 하나씩 미리 읽는다) · enter() 막이 오를 때 한 번 · play(t, delta) 매 프레임
## 결과 화면이 떠도 play 는 계속 불린다 → 마지막 자세를 t 가 아무리 커도 유지해야 한다.

const Actor = preload("res://game/match/finale/finale_actor.gd")
const Props = preload("res://game/match/finale/finale_props.gd")
const Poses = preload("res://game/match/finale/finale_poses.gd")
const BurstFx = preload("res://art/fx/burst_fx.gd")
const Sfx = preload("res://art/audio/sfx.gd")
const Preferences = preload("res://ui/player_preferences.gd")

## 무대 한가운데(테이블과 투척선 사이 빈 바닥). 카메라는 테이블 쪽에서 다트 머신을 뒤에 두고 본다.
const CENTER := Vector3(0.0, 0.0, -1.7)
const FACE_CAMERA := PI

var stage: Node3D
## 이 막의 주인공(벌칙 받는 사람 · 1등)과 구경하는 사람들.
var stars: Array[Actor] = []
var crowd: Array[Actor] = []
var rng := RandomNumberGenerator.new()
## 이번 프레임 카메라: 자리 · 보는 곳 · 화각. play() 가 넣는다.
var eye := Vector3(0.0, 1.55, 2.3)
var look := Vector3(0.0, 1.0, -1.7)
var fov: float = 46.0
## 지금 내가 클릭으로 던질 수 있다(파이 던지기). 무대가 조준점을 띄울 때 본다.
var open: bool = false
## 지금 A · D 로 움직일 수 있다(파이 던지기의 의자).
var riding: bool = false
## 무대 조명이 비추는 바닥.
var lit: Vector3 = CENTER
var _cues: Dictionary = {}


func enter() -> void:
	pass


func play(_t: float, _delta: float) -> void:
	pass


## 배우 한 명이 경기를 나갔다. true = 이 막이 그 사람만 뺐다.
## false = 무대가 남은 사람으로 막을 새로 차린다. 장면이 시각 t 로만 정해지므로 보던 순간부터 그대로 이어진다.
func leave(_actor: Actor) -> bool:
	return false


## 방장이 확인한 사건(파이 던지기). 모양은 pie_game.gd 머리 주석을 본다.
func event(_data: Dictionary) -> void:
	pass


## 마우스를 움직였다(라디안). 직접 겨누는 막만 쓴다.
func steer(_turn: Vector2) -> void:
	pass


## 클릭했다. 던질 곳을 돌려준다(던질 수 없으면 Vector2.INF).
func fire() -> Vector2:
	return Vector2.INF


## A · D 방향이 바뀌었다(−1 · 0 · 1). 내 화면에서는 방장 답을 기다리지 않고 바로 움직인다.
func lean(_way: float) -> void:
	pass


## at 초를 지나는 프레임에 한 번만 true. 늦게 들어와 이미 한참 지났으면 울리지 않는다.
func cue(key: String, t: float, at: float) -> bool:
	if t < at or _cues.has(key):
		return false
	_cues[key] = true
	return t - at < 0.5


func sound(kind: String, at: Vector3, volume: float = -4.0, pitch: float = 1.0) -> void:
	Sfx.play_at(self, kind, at, volume, pitch)


func burst(kind: String, at: Vector3, push: Vector3 = Vector3.ZERO, tint: Color = Color.WHITE) -> void:
	BurstFx.spawn(self, kind, at, push, tint)


func shake(amount: float) -> void:
	stage.shake(amount)


## 소품 하나를 무대에 놓는다.
func prop(key: String, at: Vector3 = Vector3.ZERO, seen: bool = true) -> MeshInstance3D:
	var item: MeshInstance3D = Props.make(key)
	add_child(item)
	item.position = at
	item.visible = seen
	return item


## 구경하는 사람들을 무대 뒤 좌우에 세우고 한가운데를 보게 한다.
func seat_crowd(depth: float = -1.0, wide: float = 1.55) -> void:
	for index in range(crowd.size()):
		var side: float = -1.0 if index % 2 == 0 else 1.0
		var at := CENTER + Vector3(side * (wide + 0.75 * floorf(index / 2.0)), 0.0, depth - 0.35 * floorf(index / 2.0))
		crowd[index].stand(at, FACE_CAMERA - side * 0.7)


## 여러 명이 벌칙을 받으면 옆으로 늘어선다.
func line_x(index: int, count: int, gap: float = 1.35) -> float:
	return (float(index) - (count - 1) * 0.5) * gap


static func ramp(t: float, from: float, to: float) -> float:
	return smoothstep(from, to, t)


## from~to 사이에 0 → 1 → 0.
static func bump(t: float, from: float, to: float) -> float:
	return sin(PI * clampf((t - from) / (to - from), 0.0, 1.0))


## at 뒤에 출렁이며 잦아드는 값(1 에서 시작).
static func wobble(t: float, at: float, rate: float = 18.0, fade: float = 5.0) -> float:
	return cos((t - at) * rate) * exp(-(t - at) * fade) if t >= at else 0.0
