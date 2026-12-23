extends RefCounted
## 마무리 배우의 자세 모음. p = CardMotion.Pose, t = 시각(초), w = 세기(0~1).
## 손 자리는 가슴을 따라 움직이는 모델 좌표(오른손 기준, 왼손은 저절로 뒤집힌다): x 바깥 · y 높이(어깨 1.25, 눈 1.55) · −z 앞.

## [2026-12-22] 팔꿈치 쪽은 정하지 않는다(body_flow.gd 가 손 자리에 맞는 사람 팔꿈치를 고른다).
## 예전에는 늘 바깥(OUT) · 아래(DOWN)로 정해서 손이 몸 가까이 오면 팔꿈치가 갈고리처럼 접혔다(겁먹기 96 % · 기도 94 %).
const OUT := Vector3.ZERO
const DOWN := Vector3.ZERO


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
	p.feel("scared", w)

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
	p.feel("shock", 0.7 * w)
	p.gaze.y += 0.8 * w

## 공중에서 팔다리를 허우적댄다.
static func flail(p: RefCounted, t: float, w: float = 1.0) -> void:
	var a: float = t * 15.0
	p.spine += Vector3(-0.08, 0.0, 0.10 * sin(a * 0.5)) * w
	p.head += Vector3(-0.10, 0.18 * sin(a * 0.5), 0.0) * w
	hands(p, Vector3(0.46 + 0.10 * cos(a), 1.62 + 0.20 * sin(a), -0.12), Vector3(0.46 + 0.10 * cos(a + 2.6), 1.62 + 0.20 * sin(a + 2.6), -0.12), w)
	p.lift += Vector2(0.20 + 0.18 * sin(a), 0.20 - 0.18 * sin(a)) * w
	p.drag += Vector3(0.0, 0.0, 0.10 * sin(a)) * w
	p.feel("scared", w)

## 두 다리만 버둥거린다(거꾸로 박혔을 때).
static func kick(p: RefCounted, t: float, w: float = 1.0) -> void:
	var a: float = t * 13.0
	p.lift += Vector2(0.24 + 0.22 * sin(a), 0.24 - 0.22 * sin(a)) * w
	p.hips += Vector3(0.0, 0.12 * sin(a), 0.0) * w
	p.feel("scared", 0.8 * w)

## 웃는다. kind = 사람 번호: 0 배 잡기 · 1 허벅지 두드리기 · 2 눈물 닦으며 발 구르기.
## [2026-12-23] 구경하는 셋이 똑같이 배를 잡고 서 있어 복사한 사람처럼 보였다 → 사람마다 다르게 웃는다.
static func laugh(p: RefCounted, t: float, w: float = 1.0, kind: int = 0) -> void:
	laugh_body(p, t, w)
	match kind % 3:
		0:
			hands(p, Vector3(0.10, 1.02, -0.24), Vector3(0.16, 1.00, -0.22), w, OUT)
		1:
			var slap: float = absf(sin(t * 7.6))
			p.shift += Vector3(0.0, -0.035 - 0.020 * (1.0 - slap), 0.03) * w
			p.hips += Vector3(0.16, 0.0, 0.05) * w
			p.head += Vector3(-0.12, 0.0, 0.10 * sin(t * 1.7)) * w
			p.move_hand(0, Vector3(0.235, 0.80 + 0.17 * slap, -0.30 - 0.03 * slap), w)
			p.move_hand(1, Vector3(0.115, 1.010, -0.255), w)
			p.fingers(0, 0.20, w)
		_:
			var stamp: float = pow(maxf(sin(t * 7.0), 0.0), 2.0)
			p.lift.x += 0.09 * stamp * w
			p.shift += Vector3(-0.030, -0.012 * (1.0 - stamp), 0.0) * w
			p.head += Vector3(-0.06, 0.12, 0.10) * w
			p.move_hand(0, Vector3(0.115, 1.470, -0.300), w)
			p.move_hand(1, Vector3(0.115, 1.010, -0.255), w)
			p.fingers(0, 0.62, w)
			p.lids += 0.35 * w


## 웃는 몸(손은 그대로). 손에 물건을 든 사람이 웃을 때 쓴다.
static func laugh_body(p: RefCounted, t: float, w: float = 1.0) -> void:
	var shake: float = absf(sin(t * 11.0))
	var slow: float = 0.5 + 0.5 * sin(t * 1.9)
	p.shift += Vector3(0.0, -0.025 * shake, 0.02) * w
	p.spine += Vector3(lerpf(-0.14, 0.30, slow) + 0.03 * shake, 0.0, 0.0) * w
	p.chest += Vector3(lerpf(-0.12, 0.22, slow), 0.0, 0.0) * w
	p.head += Vector3(lerpf(-0.26, 0.06, slow) + 0.05 * shake, 0.10 * sin(t * 2.7), 0.0) * w
	p.shrug += 0.14 * shake * w
	p.feel("laugh", w)

## 손가락질하며 웃는다. side = 가리키는 쪽(배우 기준 오른쪽 +).
static func jeer(p: RefCounted, t: float, side: float, w: float = 1.0) -> void:
	var shake: float = absf(sin(t * 10.0))
	p.spine += Vector3(-0.05 + 0.04 * shake, -0.25 * side, 0.0) * w
	p.chest += Vector3(-0.05, -0.20 * side, 0.0) * w
	p.head += Vector3(-0.10 + 0.06 * shake, -0.25 * side, 0.0) * w
	p.shrug += 0.10 * shake * w
	p.move_hand(0, Vector3(0.20 + 0.10 * side, 1.34 + 0.02 * shake, -0.60), w, OUT)
	p.move_hand(1, Vector3(0.12, 1.02, -0.24), w, OUT)
	p.feel("laugh", 0.8 * w)

## 손뼉. kind = 사람 번호: 손 높이 · 고개 · 몸 흔드는 쪽이 사람마다 다르다. 칠 때마다 무릎이 통통 튄다.
static func clap(p: RefCounted, t: float, rate: float = 11.0, w: float = 1.0, kind: int = 0) -> void:
	var open: float = absf(sin(t * rate * 0.5))
	var hit: float = pow(1.0 - open, 3.0)
	var sway: float = sin(t * (2.2 + 0.4 * (kind % 3)) + kind)
	var high: float = [0.0, 0.13, -0.05][kind % 3]
	p.head += Vector3(-0.06 + 0.05 * hit, 0.0, 0.11 * sway) * w
	p.chest += Vector3(0.0, 0.0, 0.04 * sway) * w
	p.shift += Vector3(0.022 * sway, -0.022 * hit, 0.0) * w
	hands(p, Vector3(0.05 + 0.14 * open, 1.10 + high, -0.37), Vector3(0.05 + 0.09 * open, 1.085 + high, -0.37), w, DOWN)
	p.feel("joy", w)

## 두 팔을 번쩍. hop = 폴짝폴짝 뛰는 높이.
static func cheer(p: RefCounted, t: float, hop: float = 0.10, w: float = 1.0) -> void:
	var up: float = absf(sin(t * 6.5))
	# 바닥에 닿을 때마다 무릎이 푹 꺼졌다 튀어 오른다. 손은 몸보다 늦게 따라 내려온다. 한 번은 왼쪽, 한 번은 오른쪽으로 기운다.
	var land: float = pow(1.0 - up, 2.0)
	var late: float = absf(sin(t * 6.5 - 0.45))
	var side: float = sin(t * 6.5)
	p.hop += hop * up * w
	p.lift += Vector2.ONE * 0.05 * up * w
	p.shift.y -= (0.020 + 0.5 * hop) * land * w
	p.chest += Vector3(-0.12, 0.0, 0.05 * side) * w
	p.head += Vector3(-0.16 + 0.08 * land, 0.0, 0.08 * sin(t * 3.2) - 0.07 * side) * w
	hands(p, Vector3(0.34, 1.80 + 0.12 * late, -0.08), Vector3(0.34, 1.78 + 0.12 * late, -0.10), w)
	p.feel("laugh", w)

## 허리를 접어 인사한다. w = 1 이면 직각, 1 을 넘기면 이마가 무릎까지 간다.
static func bow(p: RefCounted, w: float) -> void:
	p.hips += Vector3(0.95, 0.0, 0.0) * w
	p.shift += Vector3(0.0, -0.05, 0.14) * w
	p.spine += Vector3(0.34, 0.0, 0.0) * w
	p.chest += Vector3(0.20, 0.0, 0.0) * w
	p.head += Vector3(0.10, 0.0, 0.0) * w
	hands(p, Vector3(0.21, 0.80, -0.06), Vector3(0.21, 0.80, -0.06), minf(w * 1.6, 1.0), Vector3(1.0, 0.0, 0.6))
	p.feel("calm", minf(w, 1.0))

## 십자가처럼 두 팔을 벌리고 떠오른다.
static func rise(p: RefCounted, t: float, w: float = 1.0) -> void:
	p.chest += Vector3(-0.16, 0.0, 0.0) * w
	p.head += Vector3(-0.30, 0.0, 0.03 * sin(t * 1.4)) * w
	p.narrow = maxf(p.narrow, w)
	# 팔은 어깨보다 조금 낮고 앞으로(곧게 옆으로 뻗으면 T 자 인형이다), 손바닥은 앞, 손가락은 힘을 뺀다.
	hands(p, Vector3(0.57, 1.21 + 0.02 * sin(t * 1.4), -0.22), Vector3(0.56, 1.19 - 0.02 * sin(t * 1.4), -0.20), w)
	p.fingers(0, 0.10, w)
	p.fingers(1, 0.16, w)
	p.feel("calm", w)
	p.lids += 0.45 * w

## 슈퍼맨: 두 손을 머리 위로 모아 뻗는다.
static func dive(p: RefCounted, w: float = 1.0) -> void:
	p.head += Vector3(-0.25, 0.0, 0.0) * w
	p.narrow = maxf(p.narrow, w)
	hands(p, Vector3(0.12, 2.02, -0.10), Vector3(0.12, 2.02, -0.10), w)
	p.feel("effort", w)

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
	# 주먹을 가슴 옆(겨드랑이 앞)에 붙이고 팔꿈치만 옆으로 들썩인다. 손을 겨드랑이 바로 밑에 두면 어깨가 돌 수 없는 자리라 팔이 뒤집혔다.
	var elbow := Vector3(1.0, lerpf(-0.80, 0.35, flap), 0.28)
	hands(p, Vector3(0.120, 1.085, -0.135), Vector3(0.120, 1.085, -0.135), w, elbow)
	p.turn_palm(0, Vector3(-0.2, 1.0, 0.0), w)
	p.turn_palm(1, Vector3(-0.2, 1.0, 0.0), w)
	p.fingers(0, 0.85, w)
	p.fingers(1, 0.85, w)
	p.feel("shock", 0.6 * w)

## 엎드려 빌듯 두 손을 모은다.
static func pray(p: RefCounted, t: float, w: float = 1.0) -> void:
	p.shift += Vector3(0.0, -0.20, 0.03) * w
	p.hips += Vector3(0.30, 0.0, 0.0) * w
	p.spine += Vector3(0.16 + 0.05 * sin(t * 4.0), 0.0, 0.0) * w
	p.head += Vector3(-0.40, 0.0, 0.0) * w
	hands(p, Vector3(0.03, 1.34, -0.30), Vector3(0.03, 1.34, -0.30), w, DOWN)
	p.feel("sad", 0.6 * w)
	p.feel("scared", 0.4 * w)

## 남을 던져 올리는 사람. up = 0 이면 받을 준비(무릎 굽힘), 1 이면 두 팔을 쭉 뻗어 올렸다.
## low = 받치고 있을 때 손 높이(누운 사람의 등 밑) · reach = 그때 손이 몸 앞으로 나간 거리. 던질 때(up 1)는 손이 머리 위로 올라간다.
static func heave(p: RefCounted, up: float, w: float = 1.0, low: float = 1.18, reach: float = 0.44) -> void:
	p.shift += Vector3(0.0, lerpf(-0.10, 0.0, up), 0.0) * w
	p.spine += Vector3(lerpf(0.06, -0.10, up), 0.0, 0.0) * w
	p.head += Vector3(lerpf(-0.10, -0.32, up), 0.0, 0.0) * w
	# 손바닥을 위로 펴 등을 떠받친다(엄지는 바깥 · 손끝은 앞).
	# 손 자리는 가슴을 따라간다 → 무릎을 굽혀 내려간 만큼(0.10) 손을 더 들어야 손이 low 높이에 있다.
	var at := Vector3(0.20, lerpf(low + 0.14, 1.92, up), lerpf(-reach, -0.22, up))
	hands(p, at, at, w)
	p.turn_palm(0, Vector3(1.0, 0.25, 0.0), w * (1.0 - up))
	p.turn_palm(1, Vector3(1.0, 0.25, 0.0), w * (1.0 - up))
	p.fingers(0, 0.15, w)
	p.fingers(1, 0.15, w)
	p.feel("effort", w)

## 딴청: 뒷짐 지고 먼 산을 보며 휘파람.
static func whistle(p: RefCounted, t: float, side: float, w: float = 1.0) -> void:
	p.chest += Vector3(-0.08, 0.10 * side, 0.0) * w
	p.head += Vector3(-0.24, 0.55 * side + 0.06 * sin(t * 1.8), 0.0) * w
	p.shift += Vector3(0.015 * sin(t * 2.4), 0.0, 0.0) * w
	# 뒷짐: 오른손등을 허리 뒤에 대고 왼손이 그 손목을 쥔다(엄지 위 · 손바닥 뒤).
	hands(p, Vector3(0.080, 0.900, 0.150), Vector3(0.060, 0.930, 0.185), w)
	p.turn_palm(0, Vector3(0.0, 1.0, 0.1), w)
	p.turn_palm(1, Vector3(0.0, 1.0, 0.1), w)
	p.touch = p.touch.max(Vector2.ONE * w)
	p.fingers(0, 0.55, w)
	p.fingers(1, 0.30, w)
	# 입을 오므려 휘파람.
	p.smile -= 0.35 * w
	p.mouth += 0.22 * w
	p.lids += 0.35 * w
	p.gaze += Vector2(0.6 * side, 0.4) * w


## 동상 자세 세 가지: 0 = 이마를 짚은 실패자 · 1 = 오리 궁둥이 · 2 = 엄지를 아래로.
static func shame(p: RefCounted, kind: int, w: float = 1.0) -> void:
	match kind % 3:
		0:
			p.spine += Vector3(0.22, 0.0, 0.0) * w
			p.head += Vector3(0.34, 0.12, 0.0) * w
			p.move_hand(0, Vector3(0.06, 1.42, -0.24), w, DOWN)
			p.move_hand(1, Vector3(0.24, 0.98, 0.06), w, OUT)
			p.fingers(0, 0.15, w)
			p.feel("sad", w)
		1:
			p.shift += Vector3(0.0, -0.22, 0.10) * w
			p.hips += Vector3(0.62, 0.20, 0.0) * w
			p.spine += Vector3(-0.10, 0.0, 0.0) * w
			p.head += Vector3(-0.50, 0.30, 0.0) * w
			hands(p, Vector3(0.42, 1.12, 0.10), Vector3(0.40, 1.09, 0.12), w, OUT)
			p.fingers(0, 0.05, w)
			p.fingers(1, 0.05, w)
			p.feel("shy", w)
		_:
			p.chest += Vector3(-0.08, 0.0, 0.10) * w
			p.head += Vector3(0.10, 0.0, 0.16) * w
			p.move_hand(0, Vector3(0.52, 1.30, -0.30), w, OUT)
			p.move_hand(1, Vector3(0.24, 0.98, 0.04), w, OUT)
			p.fingers(0, 1.0, w)
			p.feel("angry", 0.6 * w)
