extends Control
## [글자 미리 새기기] 경기에서 크게 뜨는 글자를 라운지에 있는 동안 조금씩 미리 그려 둔다. class_name 을 만들지 않고 preload 로 부른다.
##
## [왜] 엔진은 글자를 "글꼴 · 크기 · 외곽선 두께 · 글자"마다 처음 쓸 때 그림으로 새긴다. 한글은 한 글자에 0.2~1ms 라서
##   "내 차례!"(56px + 외곽선 10) 한 번에 6~10ms, 차례 판 · 단계 판 · 키 안내가 같은 순간에 처음 뜨면 25~30ms 멈칫했다(2026-12-24).
## [어떻게] 화면 밖 자리에 한 프레임에 PER_FRAME 글자씩 그린다. 한 번 새긴 글자는 게임을 끌 때까지 남는다.
## [주의] 여기 없는 문구도 잘 나온다 — 처음 한 번 조금 느릴 뿐이다. 경기 중 갑자기 뜨는 큰 글자를 새로 만들면 TEXTS 에 한 줄 더한다.
##   글자 크기를 매 프레임 바꾸면 크기마다 새로 새긴다 → 커졌다 작아지는 글자는 크기 대신 draw_set_transform 배율로 키운다.

const Style = preload("res://ui/lounge_style.gd")
const Language = preload("res://lang/language.gd")
const PER_FRAME: int = 2
## 영어로 켰으면 아래 TEXTS 의 글자 대신 알파벳을 같은 크기로 새긴다.
const LATIN := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789!'+−#:"
## 화면에 보이지 않는 자리.
const AWAY := Vector2(-4000, -4000)
## [글꼴, 크기, 외곽선(0 = 없음), 글자들]. 크기는 그리는 쪽(괄호 안)과 같아야 한다.
const TEXTS: Array = [
	["heading", 56, 0, "내 차례!"], ["heading", 56, 10, "내 차례!"],          # 차례 판(turn_hud.gd BANNER_SIZE)
	["heading", 24, 0, "방해시간카드쓸Space로일어나세요!투척선으가던지"], ["heading", 24, 7, "방해시간카드쓸Space로일어나세요!투척선으가던지"],
	["heading", 54, 0, "테이블집합다트라운드"],                                  # 단계 판(round_banner.gd)
	["heading", 50, 0, "0123456789"], ["heading", 28, 0, "0123456789"], ["heading", 21, 0, "0123456789라운드"],
	["heading", 25, 0, "자리에앉으세요"], ["heading", 19, 0, "0123456789/"],
	["heading", 58, 0, "과녁묶기뿅망치풍선인간다트파이던지닭춤UFO납꼴찌동상"], ["heading", 58, 14, "과녁묶기뿅망치풍선인간다트파이던지닭춤UFO납꼴찌동상"],  # 벌칙 뽑기(finale_overlay.gd)
	["heading", 46, 0, "경기종료"], ["heading", 46, 3, "경기종료"], ["heading", 46, 5, "경기종료"],  # 결과판(result_panel.gd)
	["heading", 24, 0, "내토큰개이번판()+-0123456789"], ["heading", 24, 3, "내토큰개이번판()+-0123456789"], ["heading", 24, 4, "내토큰개이번판()+-0123456789"],
	["logo", 24, 0, "0123456789."], ["logo", 24, 3, "0123456789."], ["logo", 24, 4, "0123456789."], ["body", 18, 0, "좋은한판이었어요!"],
	["body", 19, 0, "토큰벌칙대머리()+-0123456789"], ["body", 19, 5, "토큰벌칙대머리()+-0123456789"], ["body", 16, 0, "1234위"], ["body", 16, 5, "1234위"],
	["body", 17, 0, "SpaceEnterTabWASDTQ·/휠좌우클릭놓기"],                      # 키 안내(lounge_hud.gd _key_chip)
	["body", 18, 0, "일어서기카드고르기다트던지들내리옆자엿보감정표현이동발사취소게임참여플레이착석밀"],
	["body", 18, 7, "일어서기카드고르기다트던지들내리옆자엿보감정표현이동발사취소게임참여플레이착석밀"],
]
## 선수 이름이 뜨는 곳: [글꼴, 크기, 외곽선].
const NAMES: Array = [["heading", 56, 0], ["heading", 27, 0], ["body", 20, 0], ["body", 20, 5]]

var _left: Array = []
var _seen: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for line: Array in TEXTS:
		_ask(line[0], line[1], line[2], LATIN if Language.current == Language.ENGLISH else line[3])


## 새로 들어온 사람의 이름도 미리 새긴다(차례 판 "○○ 차례" · 카드 알림).
func add_name(text: String) -> void:
	for line: Array in NAMES:
		_ask(line[0], line[1], line[2], text + " 차례")


func _ask(kind: String, font_size: int, outline: int, text: String) -> void:
	for index in range(text.length()):
		var job: Array = [kind, font_size, outline, text[index]]
		if text[index] == " " or _seen.has(job):
			continue
		_seen[job] = true
		_left.append(job)
	set_process(not _left.is_empty())


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	for _count in range(mini(PER_FRAME, _left.size())):
		var job: Array = _left.pop_front()
		var font: Font = Style.font(job[0])
		if int(job[2]) > 0:
			draw_string_outline(font, AWAY, job[3], HORIZONTAL_ALIGNMENT_LEFT, -1, job[1], job[2])
		else:
			draw_string(font, AWAY, job[3], HORIZONTAL_ALIGNMENT_LEFT, -1, job[1])
	if _left.is_empty():
		set_process(false)
