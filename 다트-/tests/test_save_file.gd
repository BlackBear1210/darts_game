extends SceneTree
## 저장 파일(app/save_file.gd)이 어디서 끊겨도 토큰을 되살리는지, 예전 저장과 계정별 저장을 제대로 읽는지.
## 실제 저장을 건드리지 않게 APPDATA 를 임시 폴더로 바꾼 다음에만 쓴다.
const SaveFile = preload("res://app/save_file.gd")
const PlayerWallet = preload("res://app/player_wallet.gd")
const Preferences = preload("res://ui/player_preferences.gd")

var _folder: String
var _path: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_folder = OS.get_temp_dir().path_join("darty_test_save_%d" % OS.get_process_id())
	OS.set_environment("APPDATA", _folder)
	if not ProjectSettings.globalize_path("user://").begins_with(_folder) or not OS.get_data_dir().begins_with(_folder):
		printerr("FAIL: 저장 폴더를 임시 폴더로 돌리지 못했다")
		quit(1)
		return
	assert(OS.get_user_data_dir() == _folder.path_join("DARTY"), "저장 폴더 이름은 게임 이름과 상관없이 DARTY")
	# 게임은 켜질 때 엔진이 만든다.
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	_path = SaveFile.account_path(PlayerWallet.FILE_NAME)
	assert(SaveFile.read(_path) == null, "저장이 없으면 null")
	_check_broken_files()
	_check_old_save()
	_check_accounts()
	_remove(_folder)
	print("PASS: a cut-off save is restored, old saves move over and accounts stay apart")
	quit()


## 저장하는 순서의 어느 자리에서 꺼져도 마지막 또는 그 앞의 값이 남는다.
func _check_broken_files() -> void:
	_save(10)
	_save(20)
	assert(_tokens() == 20, "마지막에 쓴 값을 읽는다")
	assert(not FileAccess.file_exists(_sibling("tmp")), "다 쓰면 새 파일이 남지 않는다")
	var whole: PackedByteArray = FileAccess.get_file_as_bytes(_path)
	# 새 파일을 쓰다가 꺼짐.
	_put(_sibling("tmp"), whole.slice(0, 20))
	assert(_tokens() == 20, "쓰다 만 새 파일은 무시한다")
	# 지금 파일을 백업으로 옮긴 직후에 꺼짐.
	_put(_sibling("tmp"), whole)
	DirAccess.remove_absolute(_path)
	assert(_tokens() == 20, "제자리에 놓기 전이면 새 파일을 읽는다")
	DirAccess.remove_absolute(_sibling("tmp"))
	# 어디서 잘려도, 0 으로 채워져도 백업을 읽는다. 일부러 깬 파일이라 엔진의 오류 글은 끄고, 결과는 모아서 본다.
	var not_restored: Array[int] = []
	Engine.print_error_messages = false
	for length: int in whole.size() - 1:
		_put(_path, whole.slice(0, length))
		if _tokens() != 10:
			not_restored.append(length)
	var zeros := PackedByteArray()
	zeros.resize(whole.size())
	_put(_path, zeros)
	if _tokens() != 10:
		not_restored.append(-1)
	Engine.print_error_messages = true
	assert(not_restored.is_empty(), "이 글자 수에서 잘리면 못 되살린다(-1 = 0 으로 채움): %s" % [not_restored])
	_save(30)
	assert(_tokens() == 30, "되살린 뒤에도 저장된다")
	DirAccess.remove_absolute(_path)
	assert(_tokens() == 10, "깨진 파일이 멀쩡한 백업을 덮지 않았다")
	# 클라우드는 cfg 파일만 올린다.
	_save(40)
	_save(50)
	for file_name: String in DirAccess.get_files_at(_path.get_base_dir()):
		assert(file_name == "wallet.cfg" or file_name.get_extension() != "cfg" and not file_name.contains("wallet.cfg"), "백업은 클라우드에 안 올라가는 이름이다: " + file_name)
	_remove(ProjectSettings.globalize_path("user://saves"))


func _check_old_save() -> void:
	var old: String = _folder.path_join(SaveFile.OLD_FOLDER)
	DirAccess.make_dir_recursive_absolute(old)
	_put(old.path_join("player_wallet.cfg"), "[wallet]\n\ntokens=99\nowned=PackedStringArray(\"hat:2\")\n".to_utf8_buffer())
	_put(old.path_join("player_preferences.cfg"), "[audio]\n\nmaster=0.3\n\n[outfit]\n\nlook={\n\"hat\": 2,\n\"shirt\": 11\n}\n".to_utf8_buffer())
	_load_wallet(SaveFile.LOCAL)
	assert(PlayerWallet.tokens == 99 and PlayerWallet.owns("hat", 2), "예전 폴더의 토큰과 산 물건을 가져온다")
	assert(int(PlayerWallet.look.get("hat", 0)) == 2 and PlayerWallet.owns("shirt", 11), "예전 설정 파일의 차림도 가져오고, 입던 옷은 산 것으로 친다")
	Preferences.loaded = false
	Preferences.load_saved()
	assert(is_equal_approx(Preferences.master, 0.3), "예전 설정도 가져온다")
	assert(PlayerWallet.tutorial_done, "튜토리얼이 생기기 전부터 하던 사람에게는 저절로 띄우지 않는다")
	_save(5)
	_load_wallet(SaveFile.LOCAL)
	assert(PlayerWallet.tokens == 5, "새 저장이 생기면 예전 저장은 다시 읽지 않는다")


func _check_accounts() -> void:
	_load_wallet("stove/111")
	assert(PlayerWallet.tokens == 0 and PlayerWallet.owned.is_empty() and PlayerWallet.look.is_empty(), "새 계정은 남의 토큰 · 옷을 받지 않는다")
	assert(not PlayerWallet.tutorial_done, "처음 켠 계정에는 튜토리얼을 띄운다")
	_path = SaveFile.account_path(PlayerWallet.FILE_NAME)
	_save(70)
	_load_wallet("stove/222")
	assert(PlayerWallet.tokens == 0, "다른 계정은 따로 시작한다")
	_load_wallet("stove/111")
	assert(PlayerWallet.tokens == 70, "돌아오면 그대로 있다")


func _load_wallet(account: String) -> void:
	SaveFile.account = account
	PlayerWallet.tokens = 0
	PlayerWallet.owned.clear()
	PlayerWallet.look = {}
	PlayerWallet.tutorial_done = false
	PlayerWallet.loaded = false
	PlayerWallet.load_saved()


func _save(tokens: int) -> void:
	var file := ConfigFile.new()
	file.set_value("wallet", "tokens", tokens)
	assert(SaveFile.write(file, _path) == OK, "저장된다")


func _tokens() -> int:
	var file: ConfigFile = SaveFile.read(_path)
	return -1 if file == null else int(file.get_value("wallet", "tokens", -1))


func _sibling(extension: String) -> String:
	return _path.get_basename() + "." + extension


func _put(path: String, bytes: PackedByteArray) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_buffer(bytes)


func _remove(folder: String) -> void:
	for file_name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file_name))
	for child: String in DirAccess.get_directories_at(folder):
		_remove(folder.path_join(child))
	DirAccess.remove_absolute(folder)
