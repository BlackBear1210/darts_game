extends RefCounted
## [표정 — 2026-12-22 사용자 "자연스러운 행동과 이모션들이 나오게"] 디자인 담당 소유. class_name 없이 preload 로 부른다.
##
## 자세(body_pose.gd)에 적힌 표정을 부드럽게 따라가며 얼굴 셰이프(face_shapes.gd)의 세기를 정한다.
## 여기서 저절로 붙는 것: 눈 깜빡임 · 눈이 고개보다 먼저 가는 것 · 가만히 있을 때 작은 눈 움직임.
## 새 몸짓은 자세에 p.feel("joy", 세기) 한 줄만 적으면 된다.

const BodyPose = preload("res://art/characters/body_pose.gd")
const FaceShapes = preload("res://art/characters/face_shapes.gd")

## 부위마다 따라가는 빠르기(1초에 e 배로): 눈꺼풀 · 눈동자 · 눈썹 · 입.
const LID_RATE: float = 24.0
const LOOK_RATE: float = 30.0
const BROW_RATE: float = 11.0
const MOUTH_RATE: float = 15.0
## 깜빡임 [감는 시간, 감고 있는 시간, 뜨는 시간](초)과 사이 간격 [가장 짧게, 더해지는 폭].
const BLINK := Vector3(0.055, 0.030, 0.105)
const BLINK_GAP := Vector2(1.6, 3.6)
## 고개가 갈 자리와 지금 자리의 차이(라디안)를 눈동자가 먼저 메우는 정도.
const LEAD: float = 2.6

## 셰이프 세기(face_shapes.gd NAMES 순서).
var weights := PackedFloat32Array()

var _lids: float = 0.0
var _squint: float = 0.0
var _look := Vector2.ZERO
var _brow := Vector2.ZERO
var _open: float = 0.0
var _smile: float = 0.0
var _blink: float = -1.0
var _next: float = 1.0
var _dart := Vector2.ZERO
var _next_dart: float = 0.5
var _time: float = 0.0
var _dice := RandomNumberGenerator.new()


func _init(seed_offset: float) -> void:
	weights.resize(FaceShapes.NAMES.size())
	_dice.seed = int(seed_offset * 1700.0) + 31
	_next = 0.6 + _dice.randf() * BLINK_GAP.y


## head_lead = 고개가 갈 자리 − 지금 자리(body_flow.gd head_lead). calm = 0 이면 눈을 가만히 둔다.
func advance(delta: float, p: BodyPose, head_lead: Vector3, calm: float = 1.0) -> void:
	_time += delta
	if _time >= _next_dart:
		_next_dart = _time + _dice.randf_range(0.5, 2.2)
		_dart = Vector2(_dice.randf_range(-0.30, 0.30), _dice.randf_range(-0.16, 0.16)) if _dice.randf() < 0.6 else Vector2.ZERO
	var gaze: Vector2 = p.gaze + _dart * calm + Vector2(-head_lead.y, -head_lead.x) * LEAD
	gaze = gaze.limit_length(1.0)
	# 눈이 멀리 옮겨 갈 때 사람은 깜빡인다.
	if gaze.distance_to(_look) > 0.85 and _blink < 0.0 and _time > _next - BLINK_GAP.y:
		_next = _time
	if _time >= _next and _blink < 0.0:
		_blink = 0.0
		_next = _time + (0.28 if _dice.randf() < 0.14 else BLINK_GAP.x + _dice.randf() * BLINK_GAP.y)
	var shut: float = 0.0
	if _blink >= 0.0:
		_blink += delta
		shut = smoothstep(0.0, BLINK.x, _blink) * (1.0 - smoothstep(BLINK.x + BLINK.y, BLINK.x + BLINK.y + BLINK.z, _blink))
		if _blink > BLINK.x + BLINK.y + BLINK.z:
			_blink = -1.0
	# 눈꺼풀은 처음 1/3 이 흰자 위만 덮어 잘 안 보인다 → 조금만 내려도 눈동자에 닿게 굽힌다.
	_lids = lerpf(_lids, pow(clampf(p.lids, 0.0, 1.0), 0.8), 1.0 - exp(-LID_RATE * delta))
	_squint = lerpf(_squint, clampf(p.squint, 0.0, 1.0), 1.0 - exp(-LID_RATE * 0.6 * delta))
	_look = _look.lerp(gaze, 1.0 - exp(-LOOK_RATE * delta))
	_brow = _brow.lerp(Vector2(clampf(p.brow, -0.6, 1.0), clampf(p.angry, -1.0, 1.0)), 1.0 - exp(-BROW_RATE * delta))
	_open = lerpf(_open, clampf(p.mouth, 0.0, 1.0), 1.0 - exp(-MOUTH_RATE * delta))
	_smile = lerpf(_smile, clampf(p.smile, -1.0, 1.0), 1.0 - exp(-MOUTH_RATE * 0.7 * delta))
	var close: float = maxf(_lids, shut)
	var lid: Vector3 = FaceShapes.lid_weights(close)
	# 눈을 감으면 아래 눈꺼풀도 조금 올라와 맞닿는다.
	var low: Vector2 = FaceShapes.low_weights(maxf(_squint, close * 0.84))
	weights[FaceShapes.Shape.LID1] = lid.x
	weights[FaceShapes.Shape.LID2] = lid.y
	weights[FaceShapes.Shape.LID3] = lid.z
	weights[FaceShapes.Shape.LOW1] = low.x
	weights[FaceShapes.Shape.LOW2] = low.y
	weights[FaceShapes.Shape.LOOK_X] = _look.x
	weights[FaceShapes.Shape.LOOK_Y] = _look.y
	weights[FaceShapes.Shape.BROW_UP] = _brow.x
	weights[FaceShapes.Shape.BROW_ANGRY] = _brow.y
	weights[FaceShapes.Shape.OPEN] = _open
	weights[FaceShapes.Shape.SMILE] = _smile
