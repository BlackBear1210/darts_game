extends RefCounted
## [자세 그릇 — 2026-12-22] 한 프레임의 온몸 자세. 디자인 담당 소유. class_name 을 만들지 않는다 — preload 로 부른다.
##
## 몸짓을 만드는 함수는 모두 여기에 값을 "더한다"(+=). 뼈에 얹는 일은 body_flow.gd 한 곳이 한다 →
## 새 몸짓은 "몸이 어디로 가고 싶은가"만 적으면 마디 시간차 · 팔이 도는 길 · 팔꿈치 · 손목 끌림은 저절로 붙는다.
## 쓰는 법과 예시: docs/모션_만드는_법.md
##
## [좌표] 쉬는 자세 뼈대 공간(m) · 정면 −Z · 오른쪽 +X · 키 1.8(어깨 1.21 · 눈 1.55 · 허리 0.93). 손 자리는 가슴을 따라 움직인다.
## [각도] Vector3(앞으로 숙임, 왼쪽으로 돌기, 오른쪽으로 기울기) 라디안.

## 팔꿈치 쪽을 정하지 않는다는 표시 → body_flow.gd 가 손 자리에 맞는 사람 팔꿈치 쪽을 고른다. 되도록 이것을 쓴다.
const AUTO := Vector3.ZERO

var shift := Vector3.ZERO
var hips := Vector3.ZERO
var spine := Vector3.ZERO
var chest := Vector3.ZERO
var neck := Vector3.ZERO
var head := Vector3.ZERO
## 어깨 으쓱(+ 위). 두 어깨 함께.
var shrug: float = 0.0
## 어깨 하나씩 위로 [오른쪽, 왼쪽] · 앞으로 내밀기 [오른쪽, 왼쪽](라디안).
var raise := Vector2.ZERO
var fore := Vector2.ZERO
## 발을 드는 높이(m) — 오른발 · 왼발.
var lift := Vector2.ZERO
## 팔을 힘 빼고 늘어뜨리는 정도 — 오른팔 · 왼팔.
var hang := Vector2.ZERO
## 손 자리의 합 · 팔꿈치 쪽의 합 [오른손, 왼손]과 무게의 합. elbow_w = 팔꿈치 쪽을 정한 무게(나머지는 AUTO).
var hand: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var elbow: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var elbow_w := Vector2.ZERO
var reach := Vector2.ZERO
## 바탕 팔 [오른손, 왼손]: 서기 · 걷기처럼 늘 밑에 깔리는 손 자리의 합과 무게. move_hand 로 정한 손이 있으면 그 밑으로 숨는다.
var rest: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var rest_w := Vector2.ZERO
## 지금 팔 자세에서 손을 조금 옮기는 양(m, 오른손 값 아님 — 모델 좌표 그대로) [오른손, 왼손]. 걷기 · 숨쉬기처럼 모션 위에 얹는 것.
var nudge: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## 엄지가 향할 쪽의 합 [오른손, 왼손]과 무게의 합(손바닥은 엄지를 따라온다). 정하지 않으면 손 자리에 맞게 저절로 돌린다.
var thumb: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var roll := Vector2.ZERO
## 손가락 [오른손, 왼손]: 0 = 활짝 편 손 · 0.45 = 힘 뺀 손 · 1 = 주먹. 합과 무게의 합. 정하지 않으면 힘 뺀 손.
var curl := Vector2.ZERO
var curl_w := Vector2.ZERO
## 일부러 몸에 댄 손 [오른손, 왼손](0~1): 뒷짐 · 배 잡기 · 이마 짚기. 손이 그 자리에 다 가면 자세 안전장치가 몸 밖으로 밀지 않는다.
var touch := Vector2.ZERO
## 바탕 팔(rest_hand)이 허벅지 옆을 스치며 흔들리는 정도 [오른손, 왼손](0~1). 닿지 않는 자리라 안전장치가 건드리지 않는다(건드리면 지날 때마다 툭툭 튄다).
var rest_touch := Vector2.ZERO
var hop: float = 0.0
## 발이 바닥 위에서 밀리는 양(m, 끌려갈 때 뒤에 처진다)과 두 발을 모으는 정도(0~1).
var drag := Vector3.ZERO
var narrow: float = 0.0
## 뛰는 발이 디딜 자리(발목, 모델 좌표) · 발끝 각도 · 발이 향하는 각 · 쓰는 정도(0 이면 지금 모션의 발). living_motion.gd 가 넣는다.
var step: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var step_turn := Vector2.ZERO
var step_facing: float = 0.0
## 발 하나씩 더 돌린 각 [오른발, 왼발](step_feet.gd: 딛은 발은 몸이 돌아도 제 방향을 본다).
var step_yaw := Vector2.ZERO
## 발이 바닥에 못 박혀 있다(step_feet.gd).
var planted: bool = false
var step_w: float = 0.0
## 표정(face_motion.gd 가 따라간다): 입꼬리(+ 웃음 · − 울상) · 눈썹 높이 · 눈썹 기울기(+ 화남 · − 슬픔) · 입 벌림 · 감은 정도 · 웃는 눈(아래 눈꺼풀).
var smile: float = 0.0
var brow: float = 0.0
var angry: float = 0.0
var mouth: float = 0.0
var lids: float = 0.0
var squint: float = 0.0
## 눈동자가 보는 쪽(x + 오른쪽 · y + 위, −1~1). 고개를 돌리면 눈이 먼저 가는 것은 저절로 붙는다.
var gaze := Vector2.ZERO
## 팔을 끝까지 곧게 뻗어도 되는 정도(0~1). 평소에는 팔꿈치가 조금 남는다(막대기 팔 방지).
var lock: float = 0.0
## 떨림처럼 빠른 몸짓: 마디 시간차가 떨림을 지우지 않게 이만큼 덜 늦춘다(0~1).
var tight: float = 0.0


## 표정 묶음 [입꼬리, 눈썹 높이, 눈썹 기울기, 입 벌림, 감은 정도, 웃는 눈].
const MOODS := {
	"joy": [1.0, 0.55, 0.0, 0.35, 0.15, 0.75], "laugh": [1.0, 0.65, -0.1, 0.95, 0.40, 1.0], "smug": [0.75, 0.10, 0.35, 0.0, 0.50, 0.35],
	"sad": [-1.0, 0.30, -0.95, 0.0, 0.26, 0.0], "cry": [-1.0, 0.35, -1.0, 0.55, 0.62, 0.55], "angry": [-0.7, -0.35, 1.0, 0.25, 0.10, 0.45],
	"scared": [-0.8, 0.90, -0.85, 0.45, 0.0, 0.0], "shock": [-0.2, 1.0, -0.25, 1.0, 0.0, 0.0], "pain": [-0.7, -0.15, 0.65, 0.55, 0.95, 0.60],
	"drowsy": [-0.25, -0.10, -0.35, 0.10, 0.62, 0.0], "focus": [-0.05, -0.30, 0.50, 0.0, 0.16, 0.35], "effort": [-0.55, -0.25, 0.75, 0.35, 0.30, 0.60],
	"shy": [0.35, 0.35, -0.60, 0.0, 0.40, 0.30], "puzzled": [-0.35, 0.55, 0.30, 0.0, 0.0, 0.15], "calm": [0.25, 0.10, 0.0, 0.0, 0.95, 0.0],
}


## 표정을 짓는다(MOODS). 여러 번 부르면 더해진다.
func feel(mood: String, amount: float) -> void:
	var m: Array = MOODS[mood]
	smile += float(m[0]) * amount
	brow += float(m[1]) * amount
	angry += float(m[2]) * amount
	mouth += float(m[3]) * amount
	lids += float(m[4]) * amount
	squint += float(m[5]) * amount


## 손을 쓰지 않은 것으로 되돌린다.
func drop_hands() -> void:
	hand = [Vector3.ZERO, Vector3.ZERO]
	elbow = [Vector3.ZERO, Vector3.ZERO]
	thumb = [Vector3.ZERO, Vector3.ZERO]
	elbow_w = Vector2.ZERO
	reach = Vector2.ZERO
	roll = Vector2.ZERO
	hang = Vector2.ZERO
	curl = Vector2.ZERO
	curl_w = Vector2.ZERO
	touch = Vector2.ZERO


## side = 0 오른손 · 1 왼손. at · pole 은 오른손 값(왼손이면 좌우를 뒤집는다). pole 을 안 주면 팔꿈치는 저절로 정해진다.
func move_hand(side: int, at: Vector3, amount: float, pole: Vector3 = AUTO) -> void:
	if amount <= 0.0:
		return
	var mirror := Vector3(-1.0 if side == 1 else 1.0, 1.0, 1.0)
	hand[side] += at * mirror * amount
	reach[side] += amount
	if pole != AUTO:
		elbow[side] += pole.normalized() * mirror * amount
		elbow_w[side] += amount


## 바탕 팔(living_motion.gd 가 쓴다). 새 몸짓은 move_hand 를 쓴다.
func rest_hand(side: int, at: Vector3, amount: float) -> void:
	if amount <= 0.0:
		return
	rest[side] += at * Vector3(-1.0 if side == 1 else 1.0, 1.0, 1.0) * amount
	rest_w[side] += amount


## 두 손을 함께.
func hands(right: Vector3, left: Vector3, amount: float, pole: Vector3 = AUTO) -> void:
	move_hand(0, right, amount, pole)
	move_hand(1, left, amount, pole)


## 손바닥 돌리기. to = 엄지가 향할 쪽(오른손 값): 뒤(+Z) = 손바닥이 머리 쪽 · 머리 쪽(−X) = 손바닥이 앞.
func turn_palm(side: int, to: Vector3, amount: float) -> void:
	if amount <= 0.0:
		return
	thumb[side] += to * Vector3(-1.0 if side == 1 else 1.0, 1.0, 1.0) * amount
	roll[side] += amount


## 손가락을 오므린다(0 = 활짝 · 1 = 주먹).
func fingers(side: int, closed: float, amount: float) -> void:
	if amount <= 0.0:
		return
	curl[side] += closed * amount
	curl_w[side] += amount


## 이 손이 갈 자리(모델 좌표). reach 가 0 이면 뜻이 없다.
func hand_at(side: int) -> Vector3:
	return hand[side] / maxf(reach[side], 0.0001)
