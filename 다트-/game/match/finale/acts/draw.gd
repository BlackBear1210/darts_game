extends "res://game/match/finale/finale_act.gd"
## 뽑기: 벌칙 받을 사람이 불빛 아래서 떨고 있는 동안 벌칙 이름이 굴러간다. 나머지는 옆에서 손가락질한다.

const Overlay = preload("res://game/match/finale/finale_overlay.gd")
const PROPS: Array[String] = ["spot"]

var _ticks: int = -1


func enter() -> void:
	prop("spot", CENTER + Vector3(0.0, 4.4, 0.0))
	for index in range(stars.size()):
		var star: Actor = stars[index]
		star.stand(CENTER + Vector3(line_x(index, stars.size(), 1.0), 0.0, 0.0), FACE_CAMERA)
	seat_crowd(-0.7, 1.6 + 0.4 * (stars.size() - 1))


func play(t: float, _delta: float) -> void:
	var stopped: float = t - Overlay.REEL_SECONDS
	for index in range(stars.size()):
		stars[index].pose = func(p: RefCounted) -> void:
			Poses.scared(p, t + index * 0.6)
			# 벌칙이 정해지는 순간 움찔한다.
			var jump: float = bump(stopped, 0.0, 0.45)
			p.shrug += 0.3 * jump
			p.hop += 0.12 * jump
			Poses.look_up(p, 0.7 * (1.0 - ramp(stopped, 0.0, 0.3)))
	for index in range(crowd.size()):
		var side: float = -1.0 if index % 2 == 0 else 1.0
		crowd[index].pose = func(p: RefCounted) -> void:
			var laughing: float = ramp(stopped, 0.1, 0.4)
			Poses.jeer(p, t + index * 0.37, side, 1.0 - laughing)
			Poses.laugh(p, t + index * 0.5, laughing, index)
	eye = Vector3(0.0, 1.5, lerpf(2.1, 1.05, ramp(t, 0.0, 3.2)) + 0.5 * (stars.size() - 1))
	look = CENTER + Vector3(0.0, 1.38, 0.0)
	fov = 44.0
	var now: int = floori(Overlay.reel_at(t))
	if now != _ticks and stopped < 0.0:
		_ticks = now
		sound("tick", eye, -10.0, 0.8 + 0.02 * now)
	if cue("stop", t, Overlay.REEL_SECONDS):
		sound("fin_pick", eye, -4.0)
		shake(0.05)
	if cue("laugh", t, Overlay.REEL_SECONDS + 0.25) and not crowd.is_empty():
		sound("fin_laugh", CENTER, -8.0)
