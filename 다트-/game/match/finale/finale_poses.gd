extends RefCounted
## 마무리 배우의 자세 모음. p = CardMotion.Pose, t = 시각(초), w = 세기(0~1).
## 손 자리는 가슴을 따라 움직이는 모델 좌표(오른손 기준, 왼손은 저절로 뒤집힌다): x 바깥 · y 높이(어깨 1.25, 눈 1.55) · −z 앞.

const OUT := Vector3(1.0, -0.4, 0.3)
const DOWN := Vector3(0.6, -1.0, 0.2)


static func hands(p: RefCounted, right: Vector3, left: Vector3, w: float, pole: Vector3 = OUT) -> void:
	p.move_hand(0, right, w, pole)
	p.move_hand(1, left, w, pole)


## 겁먹고 바들바들 떤다. 두 손은 입가로.
static func scared(p: RefCounted, t: float, w: float = 1.0) -> void:
	var tremble: float = sin(t * 47.0)
	p.shift += Vector3(0.010 * tremble, -0.07, 0.02) * w
	p.spine += Vector3(0.10, 0.0, 0.015 * tremble) * w
	p.chest += Vector3(0.06, 0.03 * tremble, 0.0) * w
	p.head += Vector3(-0.10, 0.10 * sin(t * 3.0), 0.0) * w
	p.shrug += 0.22 * w
	p.narrow = maxf(p.narrow, 0.8 * w)
	hands(p, Vector3(0.09, 1.30 + 0.006 * tremble, -0.26), Vector3(0.09, 1.30 - 0.006 * tremble, -0.26), w, DOWN)


## 의자에 앉는다: 골반은 방석(0.53m), 두 발은 발판(0.25m), 두 손은 팔걸이. held = false 면 손은 놓는다.
static func sit(p: RefCounted, w: float = 1.0, held: bool = true) -> void:
	p.shift += Vector3(0.0, -0.13, 0.05) * w
	p.lift += Vector2.ONE * 0.24 * w
	p.drag += Vector3(0.0, 0.0, -0.34) * w
	if held:
		hands(p, Vector3(0.33, 0.95, -0.16), Vector3(0.33, 0.95, -0.16), w, OUT)


## 위를 올려다본다(뭔가 떨어진다).
static func look_up(p: RefCounted, w: float) -> void:
	p.head += Vector3(-0.42, 0.0, 0.0) * w
	p.chest += Vector3(-0.12, 0.0, 0.0) * w


## 공중에서 팔다리를 허우적댄다.
static func flail(p: RefCounted, t: float, w: float = 1.0) -> void:
	var a: float = t * 15.0
	p.spine += Vector3(-0.08, 0.0, 0.10 * sin(a * 0.5)) * w
	p.head += Vector3(-0.10, 0.18 * sin(a * 0.5), 0.0) * w
	hands(p, Vector3(0.46 + 0.10 * cos(a), 1.62 + 0.20 * sin(a), -0.12), Vector3(0.46 + 0.10 * cos(a + 2.6), 1.62 + 0.20 * sin(a + 2.6), -0.12), w)
	p.lift += Vector2(0.20 + 0.18 * sin(a), 0.20 - 0.18 * sin(a)) * w
	p.drag += Vector3(0.0, 0.0, 0.10 * sin(a)) * w


## 두 다리만 버둥거린다(거꾸로 박혔을 때).
static func kick(p: RefCounted, t: float, w: float = 1.0) -> void:
	var a: float = t * 13.0
	p.lift += Vector2(0.24 + 0.22 * sin(a), 0.24 - 0.22 * sin(a)) * w
	p.hips += Vector3(0.0, 0.12 * sin(a), 0.0) * w


## 배를 잡고 웃는다.
static func laugh(p: RefCounted, t: float, w: float = 1.0) -> void:
	var shake: float = absf(sin(t * 11.0))
	var slow: float = 0.5 + 0.5 * sin(t * 1.9)
	p.shift += Vector3(0.0, -0.025 * shake, 0.02) * w
	p.spine += Vector3(lerpf(-0.14, 0.30, slow) + 0.03 * shake, 0.0, 0.0) * w
	p.chest += Vector3(lerpf(-0.12, 0.22, slow), 0.0, 0.0) * w
	p.head += Vector3(lerpf(-0.26, 0.06, slow) + 0.05 * shake, 0.10 * sin(t * 2.7), 0.0) * w
	p.shrug += 0.14 * shake * w
	hands(p, Vector3(0.10, 1.02, -0.24), Vector3(0.16, 1.00, -0.22), w, OUT)


## 손가락질하며 웃는다. side = 가리키는 쪽(배우 기준 오른쪽 +).
static func jeer(p: RefCounted, t: float, side: float, w: float = 1.0) -> void:
	var shake: float = absf(sin(t * 10.0))
	p.spine += Vector3(-0.05 + 0.04 * shake, -0.25 * side, 0.0) * w
	p.chest += Vector3(-0.05, -0.20 * side, 0.0) * w
	p.head += Vector3(-0.10 + 0.06 * shake, -0.25 * side, 0.0) * w
	p.shrug += 0.10 * shake * w
	p.move_hand(0, Vector3(0.20 + 0.10 * side, 1.34 + 0.02 * shake, -0.60), w, OUT)
	p.move_hand(1, Vector3(0.12, 1.02, -0.24), w, OUT)


static func clap(p: RefCounted, t: float, rate: float = 11.0, w: float = 1.0) -> void:
	var open: float = absf(sin(t * rate * 0.5))
	p.head += Vector3(-0.06, 0.0, 0.05 * sin(t * 2.2)) * w
	p.shift += Vector3(0.0, -0.012 * open, 0.0) * w
	hands(p, Vector3(0.05 + 0.14 * open, 1.10, -0.37), Vector3(0.05 + 0.14 * open, 1.10, -0.37), w, DOWN)


## 두 팔을 번쩍. hop = 폴짝폴짝 뛰는 높이.
static func cheer(p: RefCounted, t: float, hop: float = 0.10, w: float = 1.0) -> void:
	var up: float = absf(sin(t * 6.5))
	p.hop += hop * up * w
	p.lift += Vector2.ONE * 0.05 * up * w
	p.chest += Vector3(-0.12, 0.0, 0.0) * w
	p.head += Vector3(-0.16, 0.0, 0.08 * sin(t * 3.2)) * w
	hands(p, Vector3(0.34, 1.86 + 0.05 * up, -0.08), Vector3(0.34, 1.86 + 0.05 * up, -0.08), w)


## 허리를 접어 인사한다. w = 1 이면 직각, 1 을 넘기면 이마가 무릎까지 간다.
static func bow(p: RefCounted, w: float) -> void:
	p.hips += Vector3(0.95, 0.0, 0.0) * w
	p.shift += Vector3(0.0, -0.05, 0.14) * w
	p.spine += Vector3(0.34, 0.0, 0.0) * w
	p.chest += Vector3(0.20, 0.0, 0.0) * w
	p.head += Vector3(0.10, 0.0, 0.0) * w
	hands(p, Vector3(0.21, 0.80, -0.06), Vector3(0.21, 0.80, -0.06), minf(w * 1.6, 1.0), Vector3(1.0, 0.0, 0.6))


## 십자가처럼 두 팔을 벌리고 떠오른다.
static func rise(p: RefCounted, t: float, w: float = 1.0) -> void:
	p.chest += Vector3(-0.16, 0.0, 0.0) * w
	p.head += Vector3(-0.30, 0.0, 0.03 * sin(t * 1.4)) * w
	p.narrow = maxf(p.narrow, w)
	hands(p, Vector3(0.62, 1.30 + 0.02 * sin(t * 1.4), -0.14), Vector3(0.62, 1.30 - 0.02 * sin(t * 1.4), -0.14), w)


## 슈퍼맨: 두 손을 머리 위로 모아 뻗는다.
static func dive(p: RefCounted, w: float = 1.0) -> void:
	p.head += Vector3(-0.25, 0.0, 0.0) * w
	p.narrow = maxf(p.narrow, w)
	hands(p, Vector3(0.12, 2.02, -0.10), Vector3(0.12, 2.02, -0.10), w)


## 닭: 손을 겨드랑이에 끼고 팔꿈치를 파닥, 무릎을 굽히고 목을 쭉쭉. beat = 박자 수(정수 자리마다 한 번).
static func chicken(p: RefCounted, beat: float, w: float = 1.0) -> void:
	var half: float = beat * PI
	var flap: float = absf(sin(half * 2.0))
	var peck: float = pow(absf(sin(half)), 3.0)
	var sway: float = sin(half)
	p.shift += Vector3(0.09 * sway, -0.15 - 0.05 * absf(cos(half)), 0.06) * w
	p.hips += Vector3(0.24, 0.18 * sway, 0.10 * sway) * w
	p.spine += Vector3(0.08, -0.12 * sway, 0.0) * w
	p.neck += Vector3(0.30 * peck, 0.0, 0.0) * w
	p.head += Vector3(0.34 * peck - 0.30, 0.0, 0.0) * w
	p.shrug += 0.24 * flap * w
	p.lift += Vector2(maxf(sway, 0.0), maxf(-sway, 0.0)) * 0.16 * w
	var elbow := Vector3(1.0, lerpf(-0.7, 0.9, flap), 0.5)
	hands(p, Vector3(0.17, 1.16, -0.05), Vector3(0.17, 1.16, -0.05), w, elbow)


## 엎드려 빌듯 두 손을 모은다.
static func pray(p: RefCounted, t: float, w: float = 1.0) -> void:
	p.shift += Vector3(0.0, -0.20, 0.03) * w
	p.hips += Vector3(0.30, 0.0, 0.0) * w
	p.spine += Vector3(0.16 + 0.05 * sin(t * 4.0), 0.0, 0.0) * w
	p.head += Vector3(-0.40, 0.0, 0.0) * w
	hands(p, Vector3(0.03, 1.34, -0.30), Vector3(0.03, 1.34, -0.30), w, DOWN)


## 남을 던져 올리는 사람. up = 0 이면 받을 준비(무릎 굽힘), 1 이면 두 팔을 쭉 뻗어 올렸다.
static func heave(p: RefCounted, up: float, w: float = 1.0) -> void:
	p.shift += Vector3(0.0, lerpf(-0.18, 0.0, up), 0.0) * w
	p.spine += Vector3(lerpf(0.16, -0.10, up), 0.0, 0.0) * w
	p.head += Vector3(-0.30, 0.0, 0.0) * w
	var at := Vector3(0.22, lerpf(1.18, 1.92, up), lerpf(-0.44, -0.22, up))
	hands(p, at, at, w)


## 딴청: 뒷짐 지고 먼 산을 보며 휘파람.
static func whistle(p: RefCounted, t: float, side: float, w: float = 1.0) -> void:
	p.chest += Vector3(-0.08, 0.10 * side, 0.0) * w
	p.head += Vector3(-0.24, 0.55 * side + 0.06 * sin(t * 1.8), 0.0) * w
	p.shift += Vector3(0.015 * sin(t * 2.4), 0.0, 0.0) * w
	hands(p, Vector3(0.10, 0.92, 0.20), Vector3(0.10, 0.92, 0.20), w, Vector3(1.0, 0.0, 0.8))


## 동상 자세 세 가지: 0 = 이마를 짚은 실패자 · 1 = 오리 궁둥이 · 2 = 엄지를 아래로.
static func shame(p: RefCounted, kind: int, w: float = 1.0) -> void:
	match kind % 3:
		0:
			p.spine += Vector3(0.22, 0.0, 0.0) * w
			p.head += Vector3(0.34, 0.12, 0.0) * w
			p.move_hand(0, Vector3(0.06, 1.42, -0.24), w, DOWN)
			p.move_hand(1, Vector3(0.24, 0.98, 0.06), w, OUT)
		1:
			p.shift += Vector3(0.0, -0.22, 0.10) * w
			p.hips += Vector3(0.62, 0.20, 0.0) * w
			p.spine += Vector3(-0.10, 0.0, 0.0) * w
			p.head += Vector3(-0.50, 0.30, 0.0) * w
			hands(p, Vector3(0.44, 1.16, 0.10), Vector3(0.44, 1.16, 0.10), w, OUT)
		_:
			p.chest += Vector3(-0.08, 0.0, 0.10) * w
			p.head += Vector3(0.10, 0.0, 0.16) * w
			p.move_hand(0, Vector3(0.52, 1.30, -0.30), w, OUT)
			p.move_hand(1, Vector3(0.24, 0.98, 0.04), w, OUT)
