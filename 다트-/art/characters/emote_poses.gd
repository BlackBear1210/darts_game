extends RefCounted
## [감정표현 몸짓 — 2026-12-22 사용자 "자연스러운 행동과 이모션들이 나오게"] 디자인 담당 소유. class_name 없이 preload 로 부른다.
##
## 피자판(T)의 "몸짓"들. 온몸 클립(춤)과 달리 자세(body_pose.gd)에 더하는 함수라 서서 · 걸으며 · 앉아서 모두 된다.
## 새 몸짓 더하기: ① 여기 LIST 에 [이름, 길이]를, ② 같은 이름의 함수 _이름(p, w, t)를 쓰고 ③ motion_emotes.gd 표에 한 줄.
## 쓰는 법: docs/모션_만드는_법.md
##
## [짜는 순서] 준비(반대로 조금) → 큰 동작 → 여운. 몸통이 먼저 가고 손은 저절로 늦게 따라온다. 두 손은 늘 조금 다르게.

const BodyPose = preload("res://art/characters/body_pose.gd")

## 이름 → 길이(초).
const LIST := {"wave": 2.6, "clap": 2.9, "laugh": 3.8, "kiss": 2.9, "shrug": 2.2, "tease": 2.8, "angry": 3.3, "cry": 3.8, "flex": 3.0, "bow": 2.4}
## 시작하고 끝나며 섞이는 시간(초).
const ENTER: float = 0.22
const LEAVE: float = 0.36
## [2026-12-23 탄력] 몸짓이 늘 같은 빠르기로 시작하고 멈춰 힘이 없어 보였다 → 모든 몸짓의 앞뒤에 저절로 붙는다.
##   준비: 가려는 쪽의 반대로 움찔하며 무릎을 굽히고 눈을 질끈(WIND 초) → 튀어 나가며 조금 지나쳤다가 제자리(_spring) → 손을 내리며 한 번 폭 가라앉는다.
##   손 자리에는 붙이지 않는다. 얼굴 · 배에 대는 손이 지나치면 몸을 뚫는다.
const WIND: float = 0.15
## 준비 때 반대로 가는 양(몸짓 크기의 배수).
const RECOIL: float = 0.30
## 탄력을 덜 줄 몸짓(1 = 다 준다). 우는 사람과 점잖은 인사가 통통 튀면 안 된다.
const LIVELY := {"cry": 0.25, "bow": 0.35, "laugh": 0.8}

## 지금 하는 몸짓(없으면 빈 글자)과 지난 시간.
var now: String = ""
var time: float = 0.0
## 몸을 쓰는 정도(0~1).
var weight: float = 0.0
## 앉아 있으면 다리를 쓰지 않는다.
var seated: bool = false
## 이 몸짓이 가려는 자세(준비 때 반대쪽을 정하는 데 쓴다). 첫 프레임에 한 번 구한다.
var _toward: BodyPose


func play(name: String) -> void:
	now = name
	time = 0.0
	_toward = null


func stop() -> void:
	now = ""


func active() -> bool:
	return not now.is_empty()


## 한 프레임: 지금 몸짓을 p 에 더한다. 멈추면 하던 자세에서 풀려난다(잇기는 body_flow.gd 와 pose_ease.gd).
func advance(delta: float, p: BodyPose) -> void:
	if now.is_empty():
		weight = 0.0
		return
	time += delta
	var span: float = LIST[now]
	# t = 준비가 끝나고 흐른 시간. 몸짓 함수는 준비를 모른다.
	var t: float = time - WIND
	if t >= span:
		now = ""
		weight = 0.0
		return
	var leave: float = smoothstep(span - LEAVE, span, t)
	var lively: float = LIVELY.get(now, 1.0)
	weight = smoothstep(0.0, WIND + ENTER, time) * (1.0 - leave)
	_wind_up(p, smoothstep(0.0, WIND * 0.8, time) * (1.0 - smoothstep(WIND, WIND + 0.12, time)) * lively)
	if t > 0.0:
		var enter: float = smoothstep(0.0, ENTER, t)
		var before: Array = _body_of(p)
		call("_" + now, p, enter * (1.0 - leave), t)
		_stretch(p, before, lerpf(1.0, _spring(t) / maxf(enter, 0.05), lively))
	# 끝: 숨을 내쉬며 폭 가라앉았다 선다.
	var sigh: float = sin(PI * clampf((t - span + LEAVE) / LEAVE, 0.0, 1.0)) * lively
	p.shift.y -= 0.028 * sigh * _legs()
	p.head.x += 0.07 * sigh
	p.shrug -= 0.05 * sigh


## 준비 동작: 몸짓의 반대쪽으로 움찔 + 무릎 굽힘 + 눈 질끈.
func _wind_up(p: BodyPose, amount: float) -> void:
	if amount <= 0.0:
		return
	if _toward == null:
		_toward = BodyPose.new()
		call("_" + now, _toward, 1.0, ENTER)
	var back: float = -RECOIL * amount
	p.shift += Vector3(_toward.shift.x * back, -0.050 * amount, 0.0) * _legs()
	p.spine += _toward.spine * back + Vector3(0.05, 0.0, 0.0) * amount
	p.chest += _toward.chest * back + Vector3(0.05, 0.0, 0.0) * amount
	p.head += _toward.head * back + Vector3(0.09, 0.0, 0.0) * amount
	p.shrug += 0.10 * amount
	p.lids += 0.55 * amount


## 0 에서 1 로 튀어 나가 1.2 까지 지나쳤다가 가라앉는다.
static func _spring(t: float) -> float:
	return 1.0 - exp(-7.0 * t) * cos(13.0 * t)


## 툭 튀었다 잦아드는 떨림(from 초에 시작, 0 을 지나 ±).
static func _ring(t: float, from: float, rate: float = 14.0) -> float:
	return exp(-6.0 * (t - from)) * sin(rate * (t - from)) if t > from else 0.0


## 몸통 자세만(손 · 표정은 뺀다). _stretch 가 몸짓이 더한 만큼을 늘리는 데 쓴다.
static func _body_of(p: BodyPose) -> Array:
	return [p.shift, p.hips, p.spine, p.chest, p.neck, p.head, p.shrug]


## before 뒤에 더해진 몸통 자세를 k 배로 한다.
static func _stretch(p: BodyPose, before: Array, k: float) -> void:
	p.shift = (before[0] as Vector3).lerp(p.shift, k)
	p.hips = (before[1] as Vector3).lerp(p.hips, k)
	p.spine = (before[2] as Vector3).lerp(p.spine, k)
	p.chest = (before[3] as Vector3).lerp(p.chest, k)
	p.neck = (before[4] as Vector3).lerp(p.neck, k)
	p.head = (before[5] as Vector3).lerp(p.head, k)
	p.shrug = lerpf(before[6], p.shrug, k)


## from 초에 시작해 to 초에 다 되는 0~1.
static func _on(t: float, from: float, to: float) -> float:
	return smoothstep(from, to, t)


## from~to 사이에만 1(양 끝 edge 초는 부드럽게).
static func _during(t: float, from: float, to: float, edge: float = 0.15) -> float:
	return smoothstep(from, from + edge, t) * (1.0 - smoothstep(to - edge, to, t))


## 다리를 쓰는 양(앉으면 0).
func _legs() -> float:
	return 0.0 if seated else 1.0


## 손 흔들기: 몸을 살짝 옆으로 빼며 팔을 들어 손목째 크게 흔든다. 처음이 가장 크고 점점 잦아든다.
func _wave(p: BodyPose, w: float, t: float) -> void:
	var swing: float = sin((t - 0.18) * 13.5) * lerpf(1.0, 0.45, _on(t, 0.9, 2.2))
	var legs: float = _legs()
	var tilt: float = lerpf(1.0, -0.75, _during(t, 1.15, 2.1, 0.25))
	p.shift += Vector3(-0.045 + 0.016 * swing, 0.010 * _during(t, 0.05, 0.5) - 0.014 * absf(swing), 0.0) * legs * w
	p.hips += Vector3(0.0, 0.0, 0.050 * legs) * w
	p.spine += Vector3(-0.03, 0.05, -0.09) * w
	p.chest += Vector3(-0.05, 0.05, -0.10 + 0.025 * swing) * w
	p.head += Vector3(-0.05 + 0.07 * _during(t, 0.7, 1.25, 0.2), 0.0, 0.17 * tilt - 0.03 * swing) * w
	p.raise.x += 0.16 * w
	p.move_hand(0, Vector3(0.425 + 0.105 * swing, 1.550 - 0.030 * absf(swing) + 0.07 * _ring(t, 0.10), -0.15), w)
	p.turn_palm(0, Vector3(-1.0, 0.25 * swing, 0.1), w)
	p.fingers(0, 0.04, w)
	p.move_hand(1, Vector3(0.27, 0.735, -0.035), 0.6 * w)
	p.feel("joy", w)
	p.brow += 0.45 * _during(t, 0.0, 0.7) * w


## 박수: 왼손은 받치고 오른손이 친다. 신이 날수록 빨라지다가 끝에 두 손을 모은다.
func _clap(p: BodyPose, w: float, t: float) -> void:
	var beat: float = t * 4.6 + 0.9 * maxf(t - 0.9, 0.0)
	var open: float = pow(absf(sin(beat * PI * 0.5)), 1.3) * lerpf(0.75, 1.0, _on(t, 0.4, 1.2))
	var hit: float = pow(1.0 - absf(sin(beat * PI * 0.5)), 3.0)
	var bounce: float = sin(beat * PI * 0.5)
	p.shift += Vector3(0.030 * sin(t * 3.4), -0.026 * hit, 0.0) * w * _legs()
	p.spine += Vector3(0.05 + 0.02 * hit, 0.03 * sin(t * 3.4), 0.0) * w
	p.chest += Vector3(-0.03 + 0.03 * hit, 0.0, 0.03 * sin(t * 3.4)) * w
	p.head += Vector3(-0.07 + 0.07 * hit, 0.05 * sin(t * 2.1), 0.13 * sin(t * 3.4)) * w
	p.shrug += (0.08 + 0.03 * bounce) * w
	p.move_hand(0, Vector3(0.060 + 0.170 * open, 1.165 + 0.035 * open, -0.370 + 0.030 * open), w)
	p.move_hand(1, Vector3(0.060 + 0.085 * open, 1.145 - 0.015 * open, -0.375), w)
	p.turn_palm(0, Vector3(-0.25, 1.0, 0.45), w)
	p.turn_palm(1, Vector3(0.10, 1.0, 0.45), w)
	p.tight = maxf(p.tight, 0.55 * w)
	p.fingers(0, 0.08, w)
	p.fingers(1, 0.16, w)
	p.feel("joy", w)


## 배꼽 잡고 웃기: 들이쉬며 젖혔다가 → 배를 잡고 접히며 허벅지를 치고 → 일어나며 눈물을 닦는다.
func _laugh(p: BodyPose, w: float, t: float) -> void:
	var fold: float = _during(t, 0.55, 2.75, 0.45)
	var back: float = _during(t, 0.0, 0.75, 0.3) + 0.6 * _during(t, 2.45, 3.3, 0.3)
	var wipe: float = _during(t, 2.75, 3.75, 0.30)
	# 웃음은 한 숨에 너덧 번씩 터지고 숨을 들이쉰다.
	var burst: float = 0.35 + 0.65 * absf(sin(t * 2.2 + 0.3))
	var ha: float = sin(t * 27.0) * burst * (1.0 - 0.7 * wipe)
	var legs: float = _legs()
	p.shift += Vector3(0.012 * sin(t * 3.1), (-0.055 * fold - 0.006 * ha), 0.055 * fold) * w * legs
	p.hips += Vector3(0.24 * fold - 0.04 * back, 0.0, 0.03 * sin(t * 3.1)) * w * legs
	p.spine += Vector3(0.17 * fold - 0.10 * back + 0.022 * ha, 0.06 * fold, 0.0) * w
	p.chest += Vector3(0.09 * fold - 0.13 * back + 0.022 * ha, 0.04 * fold, 0.05 * sin(t * 3.1)) * w
	# 접혀도 얼굴은 앞을 본다(웃는 얼굴이 보이게).
	p.neck += Vector3(-0.05 * fold, 0.0, 0.0) * w
	p.head += Vector3(-0.20 * fold - 0.26 * back + 0.035 * ha, 0.12 * sin(t * 2.3) * fold, 0.10 * sin(t * 1.7)) * w
	p.shrug += (0.13 + 0.09 * ha) * w
	# 왼손은 내내 배, 오른손은 배 → 허벅지 두드리기 → 눈가.
	var slap: float = absf(sin(maxf(t - 1.05, 0.0) * 7.6))
	var belly := Vector3(0.100, 0.985, -0.265)
	var thigh := Vector3(0.235, 0.80 + 0.17 * slap, -0.30 - 0.03 * slap)
	var at: Vector3 = belly.lerp(thigh, _during(t, 0.95, 2.60, 0.25)).lerp(Vector3(0.115, 1.470, -0.300), wipe)
	p.move_hand(0, at, w)
	p.fingers(0, lerpf(0.20, 0.62, wipe), w)
	p.move_hand(1, Vector3(0.115, 1.010, -0.255), w)
	p.fingers(1, 0.30, w)
	p.feel("laugh", w * (1.0 - 0.45 * wipe))
	p.lids += (0.62 * fold + 0.55 * wipe) * w


## 손 키스: 손끝을 입에 댔다가 앞으로 날려 보낸다. 오른손, 이어서 왼손.
func _kiss(p: BodyPose, w: float, t: float) -> void:
	for side in range(2):
		var from: float = 0.10 + 1.25 * side
		var up: float = _during(t, from, from + 1.45, 0.22)
		var out: float = _on(t, from + 0.52, from + 0.84)
		var pucker: float = _during(t, from + 0.12, from + 0.66, 0.12)
		var turn: float = 1.0 if side == 0 else -1.0
		var at: Vector3 = Vector3(0.115, 1.330, -0.325).lerp(Vector3(0.265, 1.315, -0.530), out) + Vector3(0.05, 0.060, 0.0) * sin(PI * out)
		p.move_hand(side, at, w * up)
		p.turn_palm(side, Vector3(-0.2, 0.9, 0.5).lerp(Vector3(1.0, 0.35, 0.0), out), w * up)
		p.fingers(side, lerpf(0.30, 0.02, out), w * up)
		p.chest += Vector3(-0.05 * pucker + 0.07 * out, 0.12 * turn * out - 0.06 * turn * pucker, 0.0) * w * up
		p.spine += Vector3(0.05 * out, 0.05 * turn * out, 0.0) * w * up
		p.head += Vector3(0.05 * pucker - 0.08 * out, 0.0, 0.12 * turn * (pucker - 0.6 * out)) * w * up
		p.shift += Vector3(0.020 * turn, 0.0, -0.025 * out) * w * up * _legs()
		p.lids += 0.85 * pucker * w
		p.mouth += 0.18 * pucker * w
		p.smile += (-0.35 * pucker + 0.9 * out) * w * up
		p.squint += 0.8 * out * w * up
		p.raise[side] += 0.22 * _ring(t, from + 0.66, 11.0) * w * up
		p.brow += 0.5 * w * up


## 글쎄: 고개를 갸웃하며 어깨를 귀까지 올리고 손바닥을 위로 벌린다. 숨을 내쉬며 툭 떨어뜨린다.
func _shrug(p: BodyPose, w: float, t: float) -> void:
	var up: float = _during(t, 0.08, 1.70, 0.26) * (1.0 + 0.10 * sin(clampf((t - 0.3) / 0.35, 0.0, 1.0) * PI))
	var shake: float = sin(t * 7.0) * _during(t, 0.65, 1.5, 0.2)
	var drop: float = _ring(t, 1.55, 10.0)
	p.shrug += (0.34 * up - 0.16 * drop) * w
	p.shift.y -= 0.035 * drop * w * _legs()
	p.head.x += 0.16 * drop * w
	p.shift += Vector3(0.012, -0.012 * up, 0.02 * up) * w * _legs()
	p.spine += Vector3(-0.03, 0.0, 0.05) * up * w
	p.chest += Vector3(-0.05, 0.05, 0.05) * up * w
	p.head += Vector3(0.03, 0.10 * shake, 0.24 - 0.10 * _during(t, 0.75, 1.25)) * up * w
	p.move_hand(0, Vector3(0.415, 1.075 + 0.01 * shake, -0.255), w * up)
	p.move_hand(1, Vector3(0.390, 1.030 - 0.01 * shake, -0.285), w * up)
	for side in range(2):
		p.turn_palm(side, Vector3(1.0, 0.10, 0.25), w * up)
		p.fingers(side, 0.12 + 0.08 * side, w * up)
	p.feel("puzzled", w)
	p.gaze += Vector2(0.55, 0.45) * _during(t, 0.35, 1.2) * w
	p.lids += 0.45 * _during(t, 1.5, 2.0) * w


## 놀리기: 두 손을 귀에 대고 손가락을 팔랑이며 좌우로 까딱까딱.
func _tease(p: BodyPose, w: float, t: float) -> void:
	var sway: float = sin(t * 6.6)
	var legs: float = _legs()
	p.shift += Vector3(0.062 * sway, -0.045 + 0.030 * absf(sway), -0.01 - 0.035 * _during(t, 1.1, 2.0, 0.25)) * w * legs
	p.hips += Vector3(0.10, 0.0, -0.09 * sway) * w * legs
	p.spine += Vector3(0.10, 0.0, 0.10 * sway) * w
	p.chest += Vector3(0.04, 0.0, 0.10 * sway) * w
	p.neck += Vector3(0.10, 0.0, 0.0) * w
	p.head += Vector3(-0.10 - 0.08 * _during(t, 1.1, 2.0, 0.25), 0.0, -0.23 * sway) * w
	p.shrug += 0.10 * w
	p.hands(Vector3(0.232, 1.470, -0.090), Vector3(0.232, 1.455, -0.080), w)
	for side in range(2):
		p.turn_palm(side, Vector3(-1.0, 0.1, 0.35), w)
		p.fingers(side, 0.26 + 0.24 * sin(t * 21.0 + 1.9 * side), w)
	p.tight = maxf(p.tight, 0.35 * w)
	p.feel("smug", 0.55 * w)
	p.mouth += (0.45 + 0.25 * sway) * w
	p.smile += 0.5 * w


## 화내기: 주먹을 움켜쥐고 부르르 떨다가 발을 구르며 두 주먹을 내리친다.
func _angry(p: BodyPose, w: float, t: float) -> void:
	var boil: float = _during(t, 0.0, 0.85, 0.2)
	var shake: float = sin(t * 47.0) * 0.006 * (0.4 + 0.6 * boil)
	var legs: float = _legs()
	var stomp: float = 0.0
	var fists: float = 0.0
	for k in range(3):
		var at: float = 0.78 + 0.74 * k
		var foot: float = _during(t, at - 0.02, at + 0.36, 0.14)
		if k % 2 == 0: p.lift.x += 0.15 * foot * w * legs
		else: p.lift.y += 0.15 * foot * w * legs
		p.shift.x += (-0.030 if k % 2 == 0 else 0.030) * foot * w * legs
		fists += foot
		stomp += _on(t, at + 0.30, at + 0.38) * (1.0 - _on(t, at + 0.44, at + 0.68))
	p.shift += Vector3(shake, -0.030 - 0.050 * stomp * legs + 0.018 * minf(fists, 1.0) * legs, 0.0) * w
	p.spine += Vector3(0.10 + 0.13 * stomp - 0.05 * fists, 0.0, shake * 2.0) * w
	p.chest += Vector3(0.05 + 0.08 * stomp - 0.06 * fists, 0.0, 0.0) * w
	p.head += Vector3(-0.05 + 0.12 * stomp - 0.05 * fists, 0.12 * sin(t * 9.0) * _on(t, 0.85, 1.1), 0.0) * w
	p.shrug += (0.20 * boil + 0.16 * fists) * w
	# 주먹은 가슴 앞에 쥐고 있다가 발을 구를 때마다 아래로 내리친다.
	var high := Vector3(0.270, 1.270 + 0.05 * fists, -0.300)
	var pound := Vector3(0.320, 0.960, -0.230)
	var hit: float = clampf(stomp, 0.0, 1.0)
	p.move_hand(0, high.lerp(pound, hit) + Vector3(shake, shake, 0.0), w)
	p.move_hand(1, (high - Vector3(0.0, 0.04, 0.0)).lerp(pound, hit * 0.9) + Vector3(-shake, shake, 0.02), w)
	for side in range(2):
		p.fingers(side, 1.0, w)
	p.tight = maxf(p.tight, 0.60 * w)
	p.feel("angry", w)
	p.mouth += 0.45 * clampf(stomp, 0.0, 1.0) * w


## 울기: 고개를 떨구고 어깨를 들썩이며 주먹으로 눈을 비빈다. 끝에 한 번 훌쩍.
func _cry(p: BodyPose, w: float, t: float) -> void:
	var sob: float = pow(absf(sin(t * 5.2)), 0.7) * lerpf(1.0, 0.5, _on(t, 2.2, 3.2))
	var sniff: float = _during(t, 2.95, 3.5, 0.16)
	var legs: float = _legs()
	p.shift += Vector3(0.008 * sin(t * 2.1), -0.045 - 0.010 * sob, 0.020) * w * legs
	p.narrow = maxf(p.narrow, 0.5 * w * legs)
	p.spine += Vector3(0.17 + 0.03 * sob, 0.0, 0.03 * sin(t * 2.1)) * w
	p.chest += Vector3(0.13 - 0.05 * sob - 0.08 * sniff, 0.0, 0.0) * w
	p.neck += Vector3(0.08, 0.0, 0.0) * w
	p.head += Vector3(0.20 - 0.05 * sob - 0.20 * sniff, 0.07 * sin(t * 3.7), 0.06) * w
	p.shrug += (0.08 + 0.17 * sob + 0.20 * sniff) * w
	var rub: float = t * 8.5
	p.move_hand(0, Vector3(0.118 + 0.016 * cos(rub), 1.440 + 0.018 * sin(rub), -0.315), w)
	# 왼손은 조금 늦게 올라왔다가 먼저 내려가 오른팔을 붙잡는다.
	var both: float = _during(t, 0.25, 2.45, 0.35)
	p.move_hand(1, Vector3(0.050, 1.020, -0.300).lerp(Vector3(0.118 + 0.016 * cos(rub + 2.0), 1.432 + 0.018 * sin(rub + 2.0), -0.315), both), w)
	p.fingers(0, 0.82, w)
	p.fingers(1, lerpf(0.35, 0.82, both), w)
	p.feel("cry", w)
	p.lids += 0.30 * w


## 힘자랑: 두 팔 알통 → 몸을 틀어 한 팔은 알통, 한 손은 옆구리.
func _flex(p: BodyPose, w: float, t: float) -> void:
	var second: float = _on(t, 1.35, 1.75)
	var pump: float = _during(t, 0.45, 0.80, 0.14) + _during(t, 0.85, 1.20, 0.14) + _during(t, 1.95, 2.30, 0.14)
	var shake: float = sin(t * 41.0) * 0.004 * pump
	var legs: float = _legs()
	p.shift += Vector3(-0.035 * second, -0.030 - 0.030 * pump, 0.0) * w * legs
	p.hips += Vector3(0.0, 0.16 * second, 0.05 * second) * w * legs
	p.spine += Vector3(-0.05, 0.12 * second, 0.05 * second) * w
	p.chest += Vector3(-0.10 - 0.04 * pump, 0.12 * second, 0.09 * second) * w
	p.head += Vector3(0.06 - 0.12 * pump * second, lerpf(0.0, -0.42, second), -0.04 + 0.09 * pump) * w
	p.shrug += (0.08 + 0.06 * pump) * w
	var up := Vector3(0.385, 1.520 + 0.030 * pump + shake, -0.075)
	p.move_hand(0, up, w)
	p.move_hand(1, (up - Vector3(0.0, 0.025, 0.0)).lerp(Vector3(0.262, 0.965, -0.045), second), w)
	p.turn_palm(0, Vector3.BACK, w)
	p.turn_palm(1, Vector3.BACK, w * (1.0 - second))
	p.fingers(0, 1.0, w)
	p.fingers(1, lerpf(1.0, 0.70, second), w)
	p.feel("effort", w * (1.0 - second) * 0.8)
	p.feel("smug", w * second)
	p.gaze += Vector2(-0.4, 0.0) * second * w


## 인사: 한 손을 크게 돌려 배에 얹고 다른 손은 등 뒤로, 허리부터 숙였다가 고개가 마지막에 든다.
func _bow(p: BodyPose, w: float, t: float) -> void:
	var down: float = _during(t, 0.42, 1.78, 0.42)
	var head: float = _during(t, 0.50, 1.98, 0.42)
	var sweep: float = _on(t, 0.05, 0.62)
	var legs: float = _legs()
	p.hips += Vector3(0.40 * down, 0.0, 0.0) * w * legs
	p.shift += Vector3(0.0, -0.025 * down, 0.075 * down) * w * legs
	p.spine += Vector3((0.20 + 0.12 * (1.0 - legs)) * down - 0.05 * _during(t, 0.0, 0.45), 0.0, 0.0) * w
	p.chest += Vector3(0.14 * down - 0.05 * _during(t, 0.0, 0.45), 0.0, 0.0) * w
	p.neck += Vector3(0.06 * head, 0.0, 0.0) * w
	p.head += Vector3(0.16 * head, 0.0, 0.04) * w
	p.move_hand(0, Vector3(0.430, 1.300, -0.260).lerp(Vector3(0.095, 1.045, -0.265), sweep) + Vector3(0.02, -0.06, -0.10) * sin(PI * sweep), w)
	p.turn_palm(0, Vector3(1.0, 0.4, 0.0).lerp(Vector3(0.0, 1.0, 0.1), sweep), w)
	p.fingers(0, 0.12, w)
	p.move_hand(1, Vector3(0.330, 0.900, 0.180), w * _on(t, 0.10, 0.60))
	p.fingers(1, 0.25, w)
	p.lids += 0.8 * down * w
	p.smile += 0.5 * w
