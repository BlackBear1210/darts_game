extends RefCounted
## 감정표현 모션의 순서. 원형 메뉴 · 게임 요청(방장 확인) · 애니메이션이 같은 표를 쓴다. 번호가 그대로 네트워크로 간다.
## 세 가지: 온몸 클립(CLIPS — 춤) · 자세로 만든 몸짓(POSES — emote_poses.gd, 걷거나 앉은 채로도 된다) ·
##   가리키기(POINT — 오른팔만, 1인칭이 유지된다. CharacterMotion.point_progress).
## [2026-12-22] 0.75초짜리 반복이던 "코믹 동작"과 "제자리 걷기"를 빼고 몸짓 열 가지를 넣었다.

const CLIPS: PackedStringArray = ["Tripo_dance_02", "Tripo_dance_03", "Tripo_dance_05", "Tripo_cheer", "Tripo_afraid"]
const POSES: PackedStringArray = ["wave", "clap", "laugh", "kiss", "shrug", "tease", "angry", "cry", "flex", "bow"]
const NAMES: PackedStringArray = ["댄스 02", "댄스 03", "댄스 05", "환호", "겁먹기",
	"손 흔들기", "박수", "웃기", "손 키스", "글쎄", "놀리기", "화내기", "울기", "힘자랑", "인사"]
## 몸짓이 시작하는 번호.
const FIRST_POSE: int = 5
const STOP: int = 15
const POINT: int = 16
const COUNT: int = 17
## 원판 한 쪽에 놓이는 번호(맨 위부터 시계 방향).
const GESTURE_PAGE: PackedInt32Array = [5, 6, 7, 8, 9, 10, 11, 12, 16]
const DANCE_PAGE: PackedInt32Array = [0, 1, 2, 3, 13, 14, 4, 15]
## 클립마다 짓는 표정(body_pose.gd MOODS).
const CLIP_MOODS: PackedStringArray = ["joy", "joy", "joy", "laugh", "scared"]
## 가리키고 있는 시간(초, 팔을 드는 시간 포함).
const POINT_SECONDS: float = 2.0


static func label(index: int) -> String:
	if index == POINT:
		return "가리키기"
	return "중지" if index == STOP else NAMES[index]


## 춤처럼 여럿이 따라 할 수 있는 번호인가(싱글 봇이 따라 춘다).
static func is_dance(index: int) -> bool:
	return index >= 0 and index < 4
