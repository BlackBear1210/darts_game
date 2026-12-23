extends "res://game/match/finale/finale_act.gd"
## 꼴찌 동상 제막식: 박수 속에 천이 걷히면 돌이 된 꼴찌가 창피한 자세로 서 있다. 비둘기가 날아와 앉더니 볼일을 본다.

const Style = preload("res://ui/lounge_style.gd")
const PROPS: Array[String] = ["plinth", "cloth", "pigeon", "pigeon_wing", "dropping"]
const UNVEIL_AT: float = 1.7
const PERCH_AT: float = 4.3
const POOP_AT: float = 5.7
const LEAVE_AT: float = 7.0
const TOP: float = 0.55

var _cloths: Array[MeshInstance3D] = []
var _birds: Array[Node3D] = []
var _drops: Array[MeshInstance3D] = []


func enter() -> void:
	for index in range(stars.size()):
		var at: Vector3 = _spot(index)
		var plinth: MeshInstance3D = prop("plinth", at)
		var sign := Label3D.new()
		sign.text = "꼴찌  %s" % stars[index].view.identity.display_name
		sign.font = Style.font("heading")
		sign.font_size = 48
		sign.pixel_size = 0.0014
		sign.modulate = Style.INK
		sign.outline_size = 0
		sign.position = Vector3(0.0, 0.285, 0.470)
		plinth.add_child(sign)
		_cloths.append(prop("cloth", at + Vector3.UP * (TOP - 0.04)))
		var bird := Node3D.new()
		add_child(bird)
		bird.add_child(Props.make("pigeon"))
		for side: float in [-1.0, 1.0]:
			var wing: MeshInstance3D = Props.make("pigeon_wing")
			wing.name = "Wing%d" % int(side)
			wing.position = Vector3(side * 0.055, 0.16, 0.0)
			wing.scale.x = side
			bird.add_child(wing)
		_birds.append(bird)
		_drops.append(prop("dropping", Vector3.ZERO, false))
		stars[index].stand(at + Vector3.UP * TOP, FACE_CAMERA)
		# 비둘기가 머리에 앉는다.
		stars[index].take_off(["hat"])
		stars[index].paint(Props.stone())
	seat_crowd(-0.4, 1.9 + 0.55 * (stars.size() - 1))


func play(t: float, _delta: float) -> void:
	for index in range(stars.size()):
		_statue(index, t - 0.12 * index)
	for index in range(crowd.size()):
		var side: float = -1.0 if index % 2 == 0 else 1.0
		crowd[index].pose = func(p: RefCounted) -> void:
			var over: float = ramp(t, POOP_AT + 0.2, POOP_AT + 0.6)
			Poses.clap(p, t + index * 0.2, 13.0, 1.0 - over, index)
			Poses.jeer(p, t + index * 0.4, side, bump(t, UNVEIL_AT + 0.4, PERCH_AT))
			Poses.laugh(p, t + index * 0.5, over, index)
	if cue("clap", t, 0.2) and not crowd.is_empty(): sound("fin_applause", CENTER, -8.0)
	if cue("unveil", t, UNVEIL_AT):
		sound("fin_cloth", CENTER, -3.0)
		sound("fin_ta_da", CENTER, -6.0)
	for index in range(3):
		if cue("flash%d" % index, t, UNVEIL_AT + 0.7 + index * 0.42):
			sound("fin_shutter", CENTER, -8.0, 1.0 + 0.08 * index)
			burst("stars", CENTER + Vector3(1.3 - 1.3 * index, 1.5, 1.1))
	if cue("coo", t, PERCH_AT + 0.5): sound("fin_coo", CENTER, -4.0)
	if cue("poop", t, POOP_AT): sound("fin_splat", CENTER, -5.0, 1.7)
	if cue("laugh", t, POOP_AT + 0.25) and not crowd.is_empty(): sound("fin_laugh", CENTER, -5.0)
	var close: float = ramp(t, PERCH_AT - 0.3, PERCH_AT + 0.6) if stars.size() == 1 else 0.0
	eye = Vector3(lerpf(0.35, 0.15, close), lerpf(1.35, 1.95, close), lerpf(1.75, 0.35, close) + 0.45 * (stars.size() - 1))
	look = CENTER + Vector3(0.0, lerpf(1.35, 1.92, close), 0.0)
	fov = 50.0


func _spot(index: int) -> Vector3:
	return CENTER + Vector3(line_x(index, stars.size(), 1.45), 0.0, 0.0)


func _statue(index: int, t: float) -> void:
	var star: Actor = stars[index]
	# 돌이라 꼼짝도 못 한다. 볼일을 맞는 순간에만 부르르 떤다.
	var shiver: float = 0.02 * sin(t * 60.0) * bump(t, POOP_AT + 0.35, POOP_AT + 1.2)
	star.stand(_spot(index) + Vector3(shiver, TOP, 0.0), FACE_CAMERA)
	star.pose = func(p: RefCounted) -> void: Poses.shame(p, index + rng.seed % 3)
	var cloth: MeshInstance3D = _cloths[index]
	var pulled: float = clampf((t - UNVEIL_AT) / 0.55, 0.0, 1.0)
	cloth.visible = pulled < 1.0
	# 큰 모자가 천을 뚫고 나오지 않게, 천이 걷히기 시작할 때부터 보인다.
	star.view.visible = pulled > 0.12
	cloth.position = _spot(index) + Vector3(2.0 * pulled * pulled, TOP - 0.04 + 1.6 * sin(PI * 0.5 * pulled), -0.4 * pulled)
	cloth.scale = Vector3(1.0 - 0.5 * pulled, 1.0 - 0.35 * pulled, 1.0 - 0.5 * pulled)
	cloth.rotation.z = -1.3 * pulled
	_bird(index, t, star)


func _bird(index: int, t: float, star: Actor) -> void:
	var bird: Node3D = _birds[index]
	var perch: Vector3 = star.motion.head_top + Vector3(0.0, 0.0, -0.02) if star.motion.head_top_ready else _spot(index) + Vector3.UP * 2.35
	var come: float = ramp(t, PERCH_AT - 1.5, PERCH_AT)
	var leave: float = pow(clampf((t - LEAVE_AT) / 1.1, 0.0, 1.0), 1.6)
	bird.visible = come > 0.0 and leave < 1.0
	var from: Vector3 = perch + Vector3(-3.4, 1.1, 0.6)
	bird.position = from.lerp(perch, come) + Vector3(0.0, 0.35 * sin(PI * come), 0.0) + Vector3(3.6, 1.5, 0.3) * leave
	var perched: float = float(t >= PERCH_AT and t < LEAVE_AT)
	# 고개를 까딱이며 앉아 있다가 엉덩이를 카메라 쪽으로 돌린다.
	var turned: float = ramp(t, POOP_AT - 0.7, POOP_AT - 0.4)
	bird.rotation = Vector3(0.16 * absf(sin(t * 5.0)) * perched - 0.28 * bump(t, POOP_AT - 0.25, POOP_AT + 0.25), lerpf(-PI / 2.0, 0.0, turned) if t < LEAVE_AT else -PI / 2.0, 0.0)
	for side in [-1, 1]:
		var wing := bird.get_node("Wing%d" % side) as Node3D
		wing.rotation.z = side * (0.9 * sin(t * 34.0) * (1.0 - perched) - 1.25 * perched)
	# 볼일: 엉덩이에서 이마를 타고 얼굴로.
	var drop: MeshInstance3D = _drops[index]
	drop.visible = t > POOP_AT - 0.12
	var brow: Vector3 = perch + Vector3(0.02, -0.17, 0.20)
	drop.position = (perch + Vector3(0.02, 0.05, 0.14)).lerp(brow, ramp(t, POOP_AT - 0.12, POOP_AT)) + Vector3.DOWN * 0.10 * ramp(t, POOP_AT + 0.3, POOP_AT + 2.0)
	drop.rotation.y = PI
	drop.scale = Vector3.ONE * lerpf(0.5, 1.4, ramp(t, POOP_AT - 0.1, POOP_AT + 0.05))
