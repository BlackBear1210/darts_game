extends RefCounted
## 파이 던지기의 순수 규칙(2026-12-21). 방장의 심판(pie_game.gd) · 모든 화면(acts/pie.gd) · 시험이 같은 값을 쓴다.
##
## 꼴찌는 다트판 앞 레일 의자에 묶여 A · D 로 좌우로만 움직이고, 나머지는 투척선에서 마우스로 겨눠 직접 던진다.
## 파이는 겨눈 자리에 FLY 초 뒤에 닿는다 → 움직이는 쪽을 미리 노려야 맞는다. 덜 맞고 버티면 마지막 대형 파이는 던진 사람들에게 떨어진다.

## 시간표(초): 던지기 시작 · 끝 · 대형 파이가 떨어지는 때 · 막 길이.
const OPEN_AT: float = 2.0
const CLOSE_AT: float = 12.0
const DROP_AT: float = 13.1
const SECONDS: float = 15.8
const FLY: float = 0.55
## 한 사람이 다시 던질 수 있을 때까지(초).
const REST: float = 0.6
## 모두 합쳐 던질 파이 수를 사람 수로 나눈다. 아무리 많아도 한 사람 MIN_EACH 개는 던진다.
const PIES: int = 12
const MIN_EACH: int = 4
## 맞은 부위마다 오가는 토큰. 과녁 묶기(머리 5 · 몸 2, 여섯 발)와 기대값이 비슷하다. 여럿이 함께 받는 벌칙이면 토큰은 오가지 않는다.
const FACE_TOKENS: int = 3
const BODY_TOKENS: int = 1
## 레일(의자)과 던지는 사람이 서는 z.
const CHAIR_Z: float = -7.2
const THROW_Z: float = -3.4
## 의자 빠르기(m/s)와 밀리는 힘(m/s²). 힘이 있어서 홱 뒤집히지 않는다.
const SPEED: float = 1.9
const PUSH: float = 7.0
## 앉은 사람의 얼굴 가운데 높이.
const FACE_Y: float = 1.44


static func each(throwers: int) -> int:
	return maxi(MIN_EACH, ceili(float(PIES) / maxf(throwers, 1.0)))


## 의자 하나가 다니는 구간: x = 가운데, y = 좌우로 갈 수 있는 거리(m).
static func lane(index: int, count: int) -> Vector2:
	match count:
		1: return Vector2(0.0, 1.75)
		2: return Vector2(-1.2 + 2.4 * index, 0.74)
	return Vector2((index - (count - 1) * 0.5) * 1.9, 0.52)


static func thrower_x(index: int, count: int) -> float:
	return (index - (count - 1) * 0.5) * 1.7


## from = {x, v, way}: dt 초 뒤의 자리와 빠르기. 끝에 닿으면 멈춘다. 식 하나로 풀리므로 화면마다 프레임이 달라도 같은 자리다.
static func slide(from: Dictionary, reach: float, dt: float) -> Vector2:
	var gap: float = float(from.way) * SPEED - float(from.v)
	var turning: float = minf(absf(gap) / PUSH, dt)
	var speed: float = float(from.v) + signf(gap) * PUSH * turning
	var x: float = float(from.x) + (float(from.v) + speed) * 0.5 * turning + speed * (dt - turning)
	if absf(x) >= reach:
		return Vector2(signf(x) * reach, 0.0 if signf(speed) == signf(x) else speed)
	return Vector2(x, speed)


## 의자에서 off 만큼 떨어진 곳에 닿은 파이가 맞힌 것: "face" · "body" · "chair"(등받이 과녁) · ""(빗나감). off.y 는 바닥에서 잰 높이.
static func part(off: Vector2) -> String:
	if off.distance_to(Vector2(0.0, FACE_Y)) < 0.29:
		return "face"
	if absf(off.x) < 0.36 and off.y > 0.50 and off.y < 1.27:
		return "body"
	return "chair" if off.distance_to(Vector2(0.0, 1.30)) < 0.42 else ""


static func tokens(hit: String) -> int:
	return FACE_TOKENS if hit == "face" else BODY_TOKENS if hit == "body" else 0


## 이만큼만 맞았으면 잘 피한 것이다 → 대형 파이가 던진 사람들에게 떨어진다.
static func escaped(hits: int, victims: int) -> bool:
	return hits <= (2 if victims == 1 else victims)
