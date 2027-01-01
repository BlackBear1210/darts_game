extends Translation
## 화면 글자를 영어로 바꾼다(2027-01-02). 코드에는 한국어를 그대로 쓰고, 화면에 낼 때 lang/en.po 에서 영어를 찾는다.
##
## [왜 코드의 문구를 tr("…") % 값 으로 바꾸지 않았나] 방장이 만든 한국어 문구(방해 기록 · 점수 이유 · 알림)가 그대로 네트워크로 가고,
## 판정 코드도 그 한국어를 읽는다("버스트" 로 시작하는가 …). 그래서 값이 이미 들어간 문장("토큰 5개")도 받아서
## 틀("토큰 %d개")을 찾아 옮긴다. 방장과 손님의 언어가 달라도 저마다 자기 언어로 보인다.
##
## 라벨 · 버튼 · 3D 글자(Label3D · TextMesh)는 Godot 이 알아서 이 번역을 거친다. draw_string 으로 직접 그리는 글자만
## 그리기 전에 tr(…) 로 감싼다(static 함수에서는 TranslationServer.translate). 글자 너비도 감싼 글로 잰다.
## 한국어로 켜면 아무것도 등록하지 않는다 — 예전과 똑같이 움직인다.

const TABLE := "res://lang/en.po"
const KOREAN := "ko"
const ENGLISH := "en"
## 번역한 결과를 이만큼 기억한다. 시간 · 점수처럼 계속 바뀌는 글이 끝없이 쌓이지 않게 넘치면 비운다.
const MEMORY_LIMIT: int = 1024

## 지금 켜진 언어. 켤 때 한 번 정하고, 설정에서 바꾼 언어는 다음에 켤 때 적용된다.
static var current: String = KOREAN

var _exact: Dictionary = {}
## 값이 들어가는 문장들: [가장 긴 고정 글자, 한국어 틀, 영어 틀, RegEx(처음 쓸 때 만든다)]. 고정 글자가 많은 것부터.
var _patterns: Array = []
var _memory: Dictionary = {}
var _hangul := RegEx.create_from_string("[ㄱ-ㅎ가-힣]")
var _value := RegEx.create_from_string("%(%|[+]?[0-9.]*[sdf])")
## 이어 붙인 글을 나누는 곳: 줄바꿈 · 가운뎃점 · 쉼표 · 빗금 · 화살표 · 두 칸 넘는 빈칸.
var _joint := RegEx.create_from_string("\\n| *· *|, | +[/→—=] +| {2,}")
var _edge := RegEx.create_from_string("(?s)^([^\\p{L}\\p{N}]*)(.*?)([^\\p{L}\\p{N}]*)$")
## 시험용(`-- --list-untranslated`): 영어를 못 찾은 글을 한 번씩 출력한다.
var _report: bool = OS.get_cmdline_user_args().has("--list-untranslated")
var _reported: Dictionary = {}
## 글자를 만드는 스레드가 여럿일 수 있어 _memory 를 지킨다.
var _lock := Mutex.new()


## 처음 켠 사람의 언어: 윈도우가 한국어면 한국어, 그 밖에는 영어.
static func first_choice(computer: String = OS.get_locale_language()) -> String:
	return KOREAN if computer == KOREAN else ENGLISH


## 게임을 켤 때 한 번 부른다(ui/player_preferences.gd load_saved).
static func start(code: String) -> void:
	current = code
	TranslationServer.set_locale(code)
	if code == ENGLISH:
		var english: Translation = new()
		english.call("_read_table")
		english.locale = ENGLISH
		TranslationServer.add_translation(english)


## 지금 언어의 그림 경로. 글자가 박힌 그림만 쓴다: 같은 폴더의 en/ 에 같은 이름으로 영어 그림이 있으면 그것.
static func picture(path: String) -> String:
	if current != ENGLISH:
		return path
	var english: String = path.get_base_dir().path_join("en").path_join(path.get_file())
	return english if ResourceLoader.exists(english) else path


func _read_table() -> void:
	var table: Translation = load(TABLE)
	for korean: String in table.get_message_list():
		var english: String = table.get_message(korean)
		if _value.search(korean) == null:
			_exact[korean] = english
			continue
		var fixed: PackedStringArray = _value.sub(korean.replace("%%", "%"), "\u0001", true).split("\u0001", false)
		var longest: String = ""
		var letters: int = 0
		for part in fixed:
			letters += part.length()
			if part.length() > longest.length(): longest = part
		_patterns.append([longest, korean, english, null, letters])
	_patterns.sort_custom(func(a: Array, b: Array) -> bool: return a[4] > b[4])


func _get_message(source: StringName, _context: StringName) -> StringName:
	var text: String = source
	if _hangul.search(text) == null:
		return source
	_lock.lock()
	if not _memory.has(text):
		if _memory.size() >= MEMORY_LIMIT: _memory.clear()
		_memory[text] = StringName(_translate(text))
	var result: StringName = _memory[text]
	_lock.unlock()
	return result


func _translate(text: String) -> String:
	if _hangul.search(text) == null:
		return text
	if _exact.has(text):
		return _exact[text]
	for pattern: Array in _patterns:
		if text.contains(pattern[0]):
			var found: RegExMatch = _regex_of(pattern).search(text)
			if found != null:
				return _fill(pattern[2], found)
	return _translate_parts(text)


func _regex_of(pattern: Array) -> RegEx:
	if pattern[3] == null:
		var source: String = ""
		var at: int = 0
		var korean: String = pattern[1]
		for value: RegExMatch in _value.search_all(korean):
			source += _escape(korean.substr(at, value.get_start() - at))
			var kind: String = value.get_string().right(1)
			source += "%" if kind == "%" else ("(.*?)" if kind == "s" else "([+−-]?[0-9.]+)")
			at = value.get_end()
		pattern[3] = RegEx.create_from_string("(?s)^" + source + _escape(korean.substr(at)) + "$")
	return pattern[3]


## 정규식에서 뜻이 있는 글자를 그냥 글자로 만든다.
static func _escape(text: String) -> String:
	var result: String = ""
	for letter in text:
		result += ("\\" + letter) if letter in "\\^$.|?*+()[]{}" else letter
	return result


## 영어 틀에 값을 넣는다. 차례대로 %s %d … 또는 자리를 바꿀 때 {1} {2}. 값 안의 한국어(물건 이름 · 카드 이름)도 옮긴다.
func _fill(english: String, found: RegExMatch) -> String:
	var values: PackedStringArray = []
	for index in range(1, found.get_group_count() + 1):
		values.append(_translate(found.get_string(index)))
	var numbered: bool = english.contains("{1}")
	var result: String = ""
	var at: int = 0
	var next: int = 0
	for value: RegExMatch in _value.search_all(english):
		result += english.substr(at, value.get_start() - at)
		at = value.get_end()
		if value.get_string() == "%%":
			result += "%"
		else:
			result += values[next]
			next += 1
	result += english.substr(at)
	if numbered:
		for index in values.size():
			result = result.replace("{%d}" % (index + 1), values[index])
	return result


## 통째로는 번역표에 없는 글: 이어 붙인 조각으로 나누거나, 앞뒤 기호(▶ · ☠ · 자리 모양)를 떼고 다시 찾는다.
func _translate_parts(text: String) -> String:
	var joints: Array[RegExMatch] = _joint.search_all(text)
	if not joints.is_empty():
		var result: String = ""
		var at: int = 0
		for joint in joints:
			result += _translate(text.substr(at, joint.get_start() - at)) + joint.get_string()
			at = joint.get_end()
		return result + _translate(text.substr(at))
	var edge: RegExMatch = _edge.search(text)
	if edge != null and edge.get_string(2).length() < text.length():
		return edge.get_string(1) + _translate(edge.get_string(2)) + edge.get_string(3)
	if _report and not _reported.has(text):
		_reported[text] = true
		print("UNTRANSLATED: ", text)
	return text
