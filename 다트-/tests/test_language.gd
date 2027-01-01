extends SceneTree
## 영어 번역(lang/language.gd) 시험: 값이 든 문장 · 이어 붙인 문장 · 이름 · 기호가 붙은 글이 제대로 바뀌는지.

const Language = preload("res://lang/language.gd")
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const Preferences = preload("res://ui/player_preferences.gd")

const CASES: Dictionary = {
	"혼자 하기": "Play Solo",
	"토큰 12개": "Tokens: 12",
	"  ·  내 핑 41ms": "  ·  My ping 41ms",
	"철수의 다음 차례를 건너뜀": "철수's next turn is skipped",
	"봇 2 차례": "Bot 2's turn",
	"● 봇 2": "● Bot 2",
	"● 철수 · ▶ 차례 · 슬로우": "● 철수 · ▶ Turn · Slowed",
	"방장  ·  사람 2 · 봇 1  ·  내 핑 30ms": "Host  ·  Players 2 · Bots 1  ·  My ping 30ms",
	"몸에 막힘 · 방해 성공 +5점": "Blocked by a body · block bonus +5 pts",
	"9 −20 ×2 = 0점": "9 −20 ×2 = 0 pts",
	"고무 다트 튕김 · 12점 적중": "Rubber dart bounce · Hit for 12",
	"주크박스 볼륨 50% · 누를 때마다 한 단계": "Jukebox volume 50% · one step per press",
	"농구공 던지기 (짧게 = 살짝 놓기)": "Throw basketball (short press = put down)",
	"철수 · 이번 라운드에 이미 던졌어요 · 효과 없음": "철수 · already threw this round · no effect",
	"나는 이번 라운드에 이미 던졌어요 · 효과 없음": "You already threw this round · no effect",
	"단체 벌칙  봇 2, 철수, 봇 3": "Group penalty  Bot 2, 철수, Bot 3",
	"DARTY": "DARTY",
	"번역표에 없는 글": "번역표에 없는 글",
	"연결 실패 인터넷이나 방장 쪽 연결을 확인하세요.": "연결 실패 Check your internet or the host's connection.",
}

## 소스 훑기: 여기 있는 폴더 · 파일의 한국어는 사는 사람에게 보이지 않는다(개발자 도구 · 시연 · 화면에 안 뜨는 옛 HUD · 생성기).
const NOT_SHOWN: Array[String] = ["tests/", "addons/", "docs/", "lang/", "eos_test/", "stove_extension/", "output/",
	"art/showcase/", "art/pub/game_room_builder.gd", "art/pub/pub_builder.gd", "art/dart_machine/oche_preview.gd",
	"game/flow_preview/", "game/card_round/card_round.gd", "game/card_round/flow/", "game/card_round/ui/card_round_hud.gd",
	"game/card_round/ui/round_tracker.gd", "game/cards/card_definition.gd", "ui/game_hud.gd", "ui/text_warmup.gd",
	"network/backend_connection.gd", "lobby/lobby.gd"]
## 화면 글이 아니라 견주는 값 · 노드 이름 · 작업 이름 · 개발자 모드에서만 나오는 글.
const NOT_TEXT: Array[String] = ["Godot/app_userdata/다트", "캐릭터 조각 미리 만들기", "상의 어깨 미리 만들기", "캐릭터 메시 미리 만들기", "테", "정수리",
	"버스트", "점", "불", "트리플", "게임을 다시 켜면 한국어로 바뀌어요.", "적용 실패", "카드 조합 테스트", "테스트 턴 종료", "%s\\nEsc에서 다시 시작",
	"%d발 남음 · Esc에서 조합 변경", "카드 조합 테스트 · Esc에서 다시 시작", "개발자 모드를 %s. 설정을 다시 열면 개발자 탭이 보여요.", "켰어요", "껐어요",
	"방장의 개발자 모드에서만 쓸 수 있습니다", "이 방은 카드를 쓰지 않습니다", "개발자: 카드 효과를 모두 지웠습니다",
	"F4 시험: 봇 차례로 변경했습니다. 정상 경기 순서와 달라질 수 있습니다"]
## 이 함수부터 파일 끝까지는 개발자 탭이다(ui/settings_panel.gd).
const DEVELOPER_PART := "func _developer() -> void:"


## 처음 켠 언어: 윈도우가 한국어면 한국어, 그 밖에는 영어. 직접 고른 언어만 저장한다.
func _choice() -> int:
	var failed: int = 0
	for computer: String in ["ko", "en", "ja", "zh", "de"]:
		if Language.first_choice(computer) != ("ko" if computer == "ko" else "en"):
			failed += 1
			printerr("FAIL first language on a %s computer" % computer)
	var file := ConfigFile.new()
	Preferences._load_language(file)
	Preferences._save_language(file)
	if Preferences.language != Language.first_choice() or file.has_section_key("display", "language"):
		failed += 1
		printerr("FAIL a language nobody chose was saved")
	for code: String in ["ko", "en"]:
		file = ConfigFile.new()
		Preferences.language = code
		Preferences.language_chosen = true
		Preferences._save_language(file)
		Preferences._load_language(file)
		if Preferences.language != code or Language.current != code:
			failed += 1
			printerr("FAIL chosen language %s was not kept" % code)
	return failed


func _initialize() -> void:
	Language.start(Language.KOREAN)
	var failed: int = 0
	failed += _expect("토큰 12개", "토큰 12개")
	Language.start(Language.ENGLISH)
	for korean: String in CASES:
		failed += _expect(korean, CASES[korean])
	var hangul := RegEx.create_from_string("[가-힣]")
	for type in range(Catalog.count()):
		var card: Dictionary = Catalog.card(type)
		for key: String in ["name", "big", "text"]:
			if hangul.search(TranslationServer.translate(str(card[key]))) != null:
				failed += 1
				printerr("FAIL card %s has no English %s" % [card.id, key])
	failed += _scan_source()
	failed += _choice()
	var started: int = Time.get_ticks_usec()
	for number in range(500):
		TranslationServer.translate("%d발 남음 · 누구나 카드 사용\n겨눈 사람에게 · 우클릭은 나에게" % number)
	print("new sentence: %.3f ms" % ((Time.get_ticks_usec() - started) / 500000.0))
	started = Time.get_ticks_usec()
	for number in range(500):
		TranslationServer.translate("처음 보는 이름%d" % number)
	print("unknown text: %.3f ms" % ((Time.get_ticks_usec() - started) / 500000.0))
	print("test_language: ", "PASS" if failed == 0 else "FAIL %d" % failed)
	quit(mini(failed, 1))


func _expect(korean: String, english: String) -> int:
	var shown: String = TranslationServer.translate(korean)
	if shown == english:
		return 0
	printerr("FAIL %s => %s (expected %s)" % [korean, shown, english])
	return 1


## 코드에 새 한국어 문구를 쓰고 lang/en.po 에 영어를 안 넣으면 여기서 걸린다.
func _scan_source() -> int:
	var known: Dictionary = {}
	for korean: String in (load(Language.TABLE) as Translation).get_message_list():
		known[_core(korean)] = true
	for text in NOT_TEXT:
		known[_core(text.c_unescape())] = true
	var quoted := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var comment := RegEx.create_from_string("\\s#.*$")
	var quiet := RegEx.create_from_string("^\\s*(#|(print|printerr|push_error|push_warning|assert)\\b)")
	var hangul := RegEx.create_from_string("[가-힣]")
	var missing: int = 0
	var files: int = 0
	for path in _scripts("res://"):
		files += 1
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for index in lines.size():
			if lines[index].begins_with(DEVELOPER_PART):
				break
			if hangul.search(lines[index]) == null or quiet.search(lines[index]) != null:
				continue
			for found in quoted.search_all(comment.sub(lines[index], "")):
				var text: String = found.get_string(1).c_unescape()
				if hangul.search(text) != null and not known.has(_core(text)):
					missing += 1
					printerr("FAIL %s:%d has no English: %s" % [path.trim_prefix("res://"), index + 1, text])
	print("scanned %d scripts" % files)
	if files < 100:
		printerr("FAIL source scan found too few scripts")
		missing += 1
	return missing


## 앞뒤의 기호 · 빈칸과 맨 앞 %s 를 뗀 글. "  ·  내 핑 %dms" 처럼 이어 붙이는 조각도 번역표에서 찾으려고.
func _core(text: String) -> String:
	var trim := RegEx.create_from_string("(?s)^(?:%s)?[^\\p{L}\\p{N}%]*(.*?)[^\\p{L}\\p{N}]*$")
	return trim.search(text).get_string(1)


func _scripts(folder: String) -> PackedStringArray:
	var result := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		var path: String = folder.path_join(file)
		if file.ends_with(".gd") and not _hidden(path): result.append(path)
	for each in DirAccess.get_directories_at(folder):
		var path: String = folder.path_join(each)
		if not each.begins_with(".") and not _hidden(path + "/"): result.append_array(_scripts(path))
	return result


func _hidden(path: String) -> bool:
	return NOT_SHOWN.any(func(each: String) -> bool: return path.trim_prefix("res://").begins_with(each))
