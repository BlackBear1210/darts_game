extends CanvasLayer
## "플레이 기록을 보내 줄래요?" 창. 처음 켰을 때 한 번 묻는다(app/main.gd). 고르기 전에는 아무것도 보내지 않는다.
## 두 단추는 크기와 모양이 같다 — 한쪽을 고르게 떠밀지 않는다. 마음이 바뀌면 설정 → 조작에서 바꾼다.

signal answered(allowed: bool)

const Style = preload("res://ui/lounge_style.gd")
const Sign = preload("res://ui/sign_parts.gd")
const DartCursor = preload("res://ui/dart_cursor.gd")
const WHY := "게임을 더 재미있게 고치는 데 쓸게요."
## "자세히"를 누르지 않아도 늘 보인다. 만 14세 미만은 보호자 동의가 있어야 해서 받지 않는다(개인정보 보호법 제22조의2).
const AGE := "만 14세 이상만 보내 주세요."
## "자세히"를 눌러야 나오는 글. 개인정보 보호법 제15조 · 제28조의8 이 알리라고 하는 것을 담는다(docs/플레이_기록_통계.md).
## 보내는 것을 바꾸면(app/stats/play_stats.gd) 이 글도 같이 고친다.
const WHAT: Array[Array] = [
	["보내는 것", "판 수 · 시간 · 등수 · 던진 다트 · 받은 카드와 쓴 카드 · 방해와 노는 방식 · 튜토리얼 · 윈도우와 게임 버전"],
	["안 보내는 것", "이름 · 스토어 계정 · 대화 · 목소리"],
]
const DETAILS: Array[String] = [
	"누구인지는 무작위 번호로만 구분해요. 게임하는 동안 인터넷으로 통계 회사 GameAnalytics(privacy@gameanalytics.com)에 보내고,",
	"그 회사가 미국 서버에 두고 통계를 만들어요. 접속한 인터넷 주소로 어느 나라인지도 알아내요.",
	"기록은 최대 12개월, 뒤를 자른 인터넷 주소는 최대 30일 보관해요. 하루치로 합친 통계는 더 오래 남아요.",
	"보내지 않아도 게임은 똑같이 할 수 있어요. 설정 → 조작에서 언제든 바꿀 수 있어요.",
]


func _ready() -> void:
	# 첫 화면 위, 설정 창(30) 아래.
	layer = 20
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = Style.theme()
	add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.024, 0.016, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)
	Sign.label(column, "플레이 기록을 보내 줄래요?", 50).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Sign.label(column, WHY, 24).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Sign.label(column, AGE, 24).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var details := VBoxContainer.new()
	details.name = "details"
	details.add_theme_constant_override("separation", 10)
	details.hide()
	column.add_child(details)
	for item: Array in WHAT:
		Sign.label(details, item[0], 22, Sign.LED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Sign.label(details, item[1], 24).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for line: String in DETAILS:
		Sign.label(details, line, 20, Sign.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gap(column)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 70)
	column.add_child(row)
	for word: String in ["send", "keep"]:
		var button := Sign.SignWord.new(word)
		button.name = word
		button.pressed.connect(func() -> void: answered.emit(word == "send"))
		row.add_child(button)
	var more := Sign.SignText.new("자세히", 24)
	more.name = "more"
	more.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	more.pressed.connect(func() -> void: details.visible = not details.visible)
	column.add_child(more)
	root.add_child(DartCursor.new())


func _gap(column: Control) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	column.add_child(gap)


## 답하기 전에 Esc 로 설정 창이 열리지 않게 한다.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
