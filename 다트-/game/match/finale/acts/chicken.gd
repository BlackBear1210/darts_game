extends "res://game/match/finale/finale_act.gd"
## 닭춤: 닭 인형 옷을 입고 닭춤을 춘다. 박자에 맞춰 알이 톡톡 나오고, 마지막 알에서 나온 병아리가 엄마인 줄 알고 따라 춘다.

const PROPS: Array[String] = ["chicken_hood", "chicken_body", "chicken_sleeve", "chicken_wing", "chicken_tail", "chicken_foot", "egg", "egg_top", "egg_bottom", "chick"]
## 한 박자(초). 이 박자에 춤 · 박수 · 닭 울음이 모두 맞는다.
const BEAT: float = 0.46
const START: float = 0.9
const EGGS: Array[int] = [4, 7, 10, 12]
const HATCH_AT: float = 6.55
const BIG_EGG: float = 1.9
## 인형 옷 조각 → 다는 뼈. 옷은 쉬는 자세의 몸 좌표로 깎아 두어 그대로 달면 맞는다. 오른쪽만 있는 조각은 왼쪽에 뒤집어 단다.
const SUIT: Dictionary = {"chicken_hood": "head", "chicken_body": "chest", "chicken_tail": "hips"}
const PAIRS: Dictionary = {"chicken_sleeve": "upper_arm", "chicken_wing": "forearm", "chicken_foot": "foot"}

var _eggs: Array[Dictionary] = []
var _chick: MeshInstance3D
var _shell_top: MeshInstance3D
var _shell_low: MeshInstance3D


func enter() -> void:
	for index in range(stars.size()):
		_dress(stars[index])
		for order in range(EGGS.size()):
			var last: bool = order == EGGS.size() - 1 and index == 0
			var egg: MeshInstance3D = prop("egg", Vector3.ZERO, false)
			egg.scale = Vector3.ONE * (BIG_EGG if last else 1.15)
			_eggs.append({"node": egg, "star": index, "at": START + EGGS[order] * BEAT, "side": -0.55 + 0.34 * order, "last": last})
	_chick = prop("chick", Vector3.ZERO, false)
	# 깨진 껍데기 위쪽은 병아리가 모자처럼 쓰고, 아래쪽은 바닥에 남는다.
	_shell_top = Props.make("egg_top")
	_chick.add_child(_shell_top)
	_shell_low = prop("egg_bottom", Vector3.ZERO, false)
	_shell_low.scale = Vector3.ONE * BIG_EGG
	seat_crowd(-0.9, 1.7 + 0.5 * (stars.size() - 1))


func _dress(star: Actor) -> void:
	star.take_off(["hat", "ears"])
	for key: String in SUIT: star.wear(SUIT[key], Props.make(key))
	for key: String in PAIRS:
		star.wear(PAIRS[key] + ".R", Props.make(key))
		star.wear(PAIRS[key] + ".L", Props.make(key), Transform3D(Basis.from_scale(Vector3(-1.0, 1.0, 1.0)), Vector3.ZERO))


func play(t: float, _delta: float) -> void:
	var beat: float = maxf(0.0, (t - START) / BEAT)
	var stare: float = ramp(t, HATCH_AT + 0.3, HATCH_AT + 0.7) * (1.0 - ramp(t, HATCH_AT + 1.25, HATCH_AT + 1.45))
	for index in range(stars.size()):
		var star: Actor = stars[index]
		var spin: float = TAU * (ramp(beat, 8.0, 9.6))
		star.stand(CENTER + Vector3(line_x(index, stars.size()) + 0.16 * sin(beat * PI * 0.5), 0.0, 0.0), FACE_CAMERA + 0.5 * sin(beat * PI * 0.25) + spin)
		star.pose = func(p: RefCounted) -> void:
			Poses.scared(p, t, 1.0 - ramp(t, 0.4, START))
			Poses.chicken(p, beat + index * 0.5, ramp(t, 0.5, START) * (1.0 - stare))
			# 병아리와 눈이 마주쳤다.
			p.head += Vector3(0.50, -0.35, 0.0) * stare
			p.hips += Vector3(0.25, 0.0, 0.0) * stare
	for egg: Dictionary in _eggs:
		_drop_egg(egg, t)
	for index in range(crowd.size()):
		crowd[index].pose = func(p: RefCounted) -> void:
			var over: float = ramp(t, HATCH_AT + 0.3, HATCH_AT + 0.7)
			Poses.clap(p, t, PI / BEAT, ramp(t, 0.6, START) * (1.0 - over), index)
			Poses.laugh(p, t + index * 0.4, over, index)
	var count: int = floori(beat)
	for step in range(1, 16):
		if cue("step%d" % step, t, START + step * BEAT) and count < 15:
			sound("fin_clap", CENTER, -11.0, 1.0 + 0.05 * (step % 2))
			if step % 2 == 0: sound("fin_cluck", CENTER, -4.0, 1.0 + 0.06 * (step % 4))
	if cue("hatch", t, HATCH_AT):
		sound("crack", _chick.position, -6.0, 1.6)
		sound("fin_chick", _chick.position, -3.0)
		burst("stars", _chick.position + Vector3.UP * 0.2)
	if cue("laugh", t, HATCH_AT + 0.6) and not crowd.is_empty(): sound("fin_laugh", CENTER, -7.0)
	var close: float = ramp(t, HATCH_AT - 0.3, HATCH_AT + 0.3) * (1.0 - ramp(t, HATCH_AT + 1.2, HATCH_AT + 1.6))
	eye = Vector3(0.35 * sin(t * 0.7), lerpf(1.35, 1.05, close), lerpf(1.45, 1.15, close) + 0.45 * (stars.size() - 1))
	look = CENTER + Vector3(0.25 * close, lerpf(0.98, 0.78, close), 0.1)
	fov = 47.0


func _drop_egg(egg: Dictionary, t: float) -> void:
	var node: MeshInstance3D = egg.node
	var since: float = t - float(egg.at)
	node.visible = since >= 0.0 and not (bool(egg.last) and t > HATCH_AT)
	if since < 0.0:
		return
	var from: Vector3 = stars[int(egg.star)].global_position + Vector3(0.0, 0.62, 0.0)
	var to: Vector3 = CENTER + Vector3(line_x(int(egg.star), stars.size()) + float(egg.side), 0.0, 0.62 if bool(egg.last) else 0.50)
	if bool(egg.last): to.x = CENTER.x + line_x(0, stars.size()) + 0.46
	var gone: float = clampf(since / 0.42, 0.0, 1.0)
	node.position = from.lerp(to, gone) + Vector3.UP * (0.30 * sin(PI * gone) + 0.10 * absf(sin(PI * clampf((since - 0.42) / 0.25, 0.0, 1.0))))
	# 데굴데굴 구르다 선다. 마지막 알은 깨지기 전에 들썩인다.
	node.rotation.z = 2.2 * (1.0 - gone) + 0.22 * wobble(since, 0.42, 12.0, 3.5) + (0.18 * sin(t * 30.0) * ramp(t, HATCH_AT - 0.6, HATCH_AT) if bool(egg.last) else 0.0)
	if cue("egg%s" % node.get_instance_id(), t, float(egg.at)):
		sound("pop", from, -5.0, 1.0 + 0.1 * float(egg.side))
	if bool(egg.last): _hatch(t, to)


func _hatch(t: float, at: Vector3) -> void:
	_chick.visible = t > HATCH_AT
	_shell_low.visible = _chick.visible
	_shell_low.position = at
	_shell_low.rotation.z = 0.10 * wobble(t, HATCH_AT, 14.0, 4.0)
	var out: float = ramp(t, HATCH_AT + 0.05, HATCH_AT + 0.35)
	var dance: float = ramp(t, HATCH_AT + 1.2, HATCH_AT + 1.45)
	var up: float = absf(sin((t - START) / BEAT * PI)) * dance
	# 껍데기 속에서 쏙 올라왔다가, 폴짝 나와 엄마를 따라 춘다.
	var step_out: float = ramp(t, HATCH_AT + 0.95, HATCH_AT + 1.2)
	_chick.position = at + Vector3(0.0, lerpf(-0.12, 0.05, out) * (1.0 - step_out) + 0.14 * up + 0.12 * bump(t, HATCH_AT + 0.95, HATCH_AT + 1.2), 0.16 * step_out)
	_chick.scale = Vector3.ONE * 1.25 * Vector3(1.0 + 0.12 * (1.0 - up) * dance, 1.0 + 0.1 * up, 1.0)
	_chick.rotation.y = FACE_CAMERA + 0.5 - 1.2 * ramp(t, HATCH_AT + 0.35, HATCH_AT + 0.6) + 1.2 * dance
	_shell_top.position = Vector3(0.0, 0.20 - 0.08 * 1.25, -0.02)
	_shell_top.scale = Vector3.ONE * 1.25
	_shell_top.rotation = Vector3(0.0, 0.0, 0.16 + 0.10 * sin(t * 9.0) * dance)
