extends "res://game/match/finale/finale_act.gd"
## UFO 납치: 빛에 빨려 올라간 꼴찌를 외계인이 살펴보더니 "반품" 딱지를 붙여 도로 떨어뜨리고 달아난다.

const PROPS: Array[String] = ["ufo", "beam", "tag"]
const Style = preload("res://ui/lounge_style.gd")
const HOVER := Vector3(0.0, 3.05, -1.7)
const BEAM_AT: float = 1.6
const TAKEN_AT: float = 3.7
const RETURN_AT: float = 5.6
const LAND_AT: float = 6.05

var _ship: MeshInstance3D
var _beam: MeshInstance3D


func enter() -> void:
	_ship = prop("ufo", HOVER)
	_beam = prop("beam", HOVER, false)
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seat_crowd(-1.0, 1.9)


func play(t: float, _delta: float) -> void:
	var star: Actor = stars[0]
	# 옆에서 휙 날아 들어왔다가, 반품한 뒤 부리나케 달아난다.
	var come: float = 1.0 - pow(1.0 - clampf((t - 0.3) / 0.9, 0.0, 1.0), 3.0)
	var flee: float = pow(clampf((t - 6.7) / 0.7, 0.0, 1.0), 2.0)
	var shaking: float = bump(t, TAKEN_AT + 0.1, RETURN_AT)
	var at: Vector3 = HOVER + Vector3(-7.0 * (1.0 - come) + 9.0 * flee, 0.05 * sin(t * 2.3) + 0.6 * flee, 0.0)
	at += Vector3(sin(t * 41.0), sin(t * 53.0), 0.0) * 0.045 * shaking
	_ship.position = at
	# 조종석은 늘 카메라 쪽. 빛을 쏘지 않을 때는 앞으로 기울어 조종사가 아래를 내려다본다.
	var peer_down: float = maxf(1.0 - ramp(t, BEAM_AT - 0.45, BEAM_AT), maxf(shaking, ramp(t, LAND_AT + 0.1, LAND_AT + 0.5)))
	_ship.rotation = Vector3(0.10 + 0.62 * peer_down, 0.35 * sin(t * 1.3), 0.0) + Vector3(0.10 * sin(t * 37.0) * shaking, 0.0, 0.45 * (1.0 - come) - 0.5 * flee + 0.10 * sin(t * 31.0) * shaking)
	var light: float = maxf(bump(t, BEAM_AT - 0.1, BEAM_AT + 0.3) if t < BEAM_AT + 0.1 else float(t < TAKEN_AT + 0.1), float(t > RETURN_AT - 0.35 and t < LAND_AT + 0.25))
	_beam.visible = light > 0.02
	_beam.position = at
	_beam.scale = Vector3(light, HOVER.y / 3.4, light)
	_star(star, t)
	for index in range(crowd.size()):
		crowd[index].pose = func(p: RefCounted) -> void:
			var over: float = ramp(t, LAND_AT + 0.2, LAND_AT + 0.6)
			Poses.look_up(p, 1.0 - over)
			Poses.hands(p, Vector3(0.10, 1.50, -0.22), Vector3(0.10, 1.50, -0.22), ramp(t, 0.8, 1.1) * (1.0 - over), Poses.DOWN)
			Poses.laugh(p, t + index * 0.5, over, index)
	_sounds(t)
	var up: float = ramp(t, BEAM_AT, BEAM_AT + 0.8) * (1.0 - ramp(t, LAND_AT - 0.2, LAND_AT + 0.5))
	var close: float = ramp(t, LAND_AT + 0.4, LAND_AT + 1.1)
	var arrive: float = ramp(t, 0.3, 1.3)
	eye = Vector3(0.0, lerpf(1.35, 1.15, close), lerpf(lerpf(1.4, 2.2, arrive), 0.65, close))
	look = CENTER + Vector3(0.0, lerpf(1.45, 2.12, up) - 0.40 * close, 0.0)
	fov = lerpf(lerpf(46.0, 64.0, arrive), 46.0, close)


func _star(star: Actor, t: float) -> void:
	star.view.visible = t < TAKEN_AT or t > RETURN_AT
	if t < BEAM_AT:
		star.stand(CENTER, FACE_CAMERA)
		star.pose = func(p: RefCounted) -> void:
			Poses.scared(p, t)
			Poses.look_up(p, ramp(t, 0.5, 0.9))
	elif t < RETURN_AT:
		var gone: float = clampf((t - BEAM_AT) / (TAKEN_AT - BEAM_AT), 0.0, 1.0)
		var rise: float = gone * gone
		star.hang(CENTER + Vector3(0.10 * sin(t * 4.0), lerpf(Actor.MIDDLE, HOVER.y + 0.1, rise), 0.0),
			Basis(Vector3.UP, FACE_CAMERA + 3.0 * gone) * Basis(Vector3.BACK, 0.35 * sin(t * 3.1)), lerpf(1.0, 0.30, ramp(gone, 0.72, 1.0)))
		star.pose = func(p: RefCounted) -> void: Poses.flail(p, t)
	elif t < LAND_AT:
		var fall: float = clampf((t - RETURN_AT) / (LAND_AT - RETURN_AT), 0.0, 1.0)
		star.hang(CENTER + Vector3(0.0, lerpf(HOVER.y, 0.55, fall * fall), 0.0), Basis(Vector3.UP, FACE_CAMERA), lerpf(0.3, 1.0, ramp(fall, 0.0, 0.35)))
		star.pose = func(p: RefCounted) -> void: Poses.flail(p, t)
	else:
		var since: float = t - LAND_AT
		star.stand(CENTER, FACE_CAMERA)
		star.squash(1.0 - 0.28 * wobble(since, 0.0, 15.0, 5.0), 1.0 + 0.2 * wobble(since, 0.0, 15.0, 5.0))
		star.pose = func(p: RefCounted) -> void:
			# 고개를 떨구고 딱지를 내려다본다.
			var sad: float = ramp(since, 0.3, 0.8)
			p.shift += Vector3(0.0, -0.05, 0.0) * sad
			p.spine += Vector3(0.10, 0.0, 0.0) * sad
			p.head += Vector3(0.32, 0.16 * sin(t * 2.0), 0.0) * sad
			p.shrug -= 0.18 * sad
			p.hang += Vector2.ONE * sad


func _sounds(t: float) -> void:
	if cue("arrive", t, 0.35): sound("fin_ufo", HOVER, -6.0)
	if cue("beam", t, BEAM_AT): sound("fin_beam", HOVER, -5.0)
	for index in range(4):
		if cue("probe%d" % index, t, TAKEN_AT + 0.25 + index * 0.36):
			sound(["fin_bonk", "squeak", "fin_spring", "buzzer"][index], HOVER, -7.0, 1.2)
			burst("sparks", _ship.position)
			shake(0.03)
	if cue("tag", t, RETURN_AT - 0.1):
		var tag: MeshInstance3D = Props.make("tag")
		_write(tag, "반품", 0.014, 64, Vector3(0.0, 0.005, -0.010), Color("a3262f"))
		_write(tag, "사유 : 다트를 못 던짐", -0.070, 26, Vector3(0.0, 0.0, -0.010), Style.INK)
		stars[0].wear("chest", tag, Transform3D(Basis(Vector3.BACK, 0.10).scaled(Vector3.ONE * 1.15), Vector3(0.0, 1.13, -0.235)))
	if cue("return", t, RETURN_AT): sound("fin_fall", HOVER, -7.0, 1.4)
	if cue("land", t, LAND_AT):
		sound("fin_bonk", CENTER, 0.0, 0.7)
		sound("fin_spring", CENTER, -6.0)
		burst("stars", CENTER + Vector3.UP * 0.3)
		shake(0.10)
	if cue("flee", t, 6.65): sound("fin_ufo", HOVER, -5.0, 1.5)
	if cue("laugh", t, LAND_AT + 0.4) and not crowd.is_empty(): sound("fin_laugh", CENTER, -6.0)


func _write(tag: Node3D, text: String, up: float, size: int, at: Vector3, tint: Color) -> void:
	var line := Label3D.new()
	line.text = text
	line.font = Style.font("heading")
	line.font_size = size
	line.pixel_size = 0.0016
	line.modulate = tint
	line.outline_size = 0
	line.position = at + Vector3.UP * up
	line.rotation.y = PI
	tag.add_child(line)
