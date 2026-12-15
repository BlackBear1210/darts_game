extends RefCounted
## 수신한 Tripo 모션의 순서. 원형 메뉴·게임 요청·애니메이션이 같은 표를 쓴다.
## 가리키기(POINT)는 클립이 아니라 오른팔만 쓰는 몸짓이다 — 걷거나 앉은 채로 되고 1인칭이 유지된다(CharacterMotion.point_progress).

const CLIPS: PackedStringArray = ["Tripo_dance_02", "Tripo_dance_03", "Tripo_dance_05",
	"Tripo_cheer", "Tripo_afraid", "Tripo_freaky", "Tripo_walk"]
const NAMES: PackedStringArray = ["댄스 02", "댄스 03", "댄스 05", "환호", "겁먹기", "코믹 동작", "제자리 걷기"]
const STOP: int = 7
const POINT: int = 8
const COUNT: int = 9
## 가리키고 있는 시간(초, 팔을 드는 시간 포함).
const POINT_SECONDS: float = 2.0


static func label(index: int) -> String:
	if index == POINT:
		return "가리키기"
	return "중지" if index == STOP else NAMES[index]
