extends RefCounted
## 저장 파일을 깨지지 않게 쓰고, 깨졌으면 백업에서 되살린다. 토큰 지갑 · 설정이 같이 쓴다. class_name 을 만들지 않고 preload 로 부른다.
##
## [왜] ConfigFile.save 는 있던 파일을 비우고 다시 쓴다. 그 사이에 게임이나 PC 가 꺼지면 토큰이 통째로 사라진다(2027-01-01).
## [쓰는 순서] 새 파일(.tmp)에 다 쓰고 읽어 본다 → 지금 파일을 백업(.bak)으로 → 새 파일을 제자리로. 어디서 꺼져도 온전한 파일이 하나는 남는다.
## [백업 확장자] 클라우드는 cfg 파일만 올린다. 백업을 wallet.cfg.bak 처럼 지으면 "이름에 wallet.cfg 가 든 파일"로 같이 올라간다.

## 저장 폴더 이름. 스토브 · 스팀 계정이면 "stove/<번호>" · "steam/<번호>"(app/stove_gate.gd 가 지갑을 읽기 전에 정한다).
## 한 PC 를 여럿이 써도 토큰이 섞이지 않는다. **출시한 뒤에는 이 경로를 바꾸지 않는다** — 스토브 런처가 저장 파일을 지울 수 있다.
const LOCAL: String = "local"
static var account: String = LOCAL
## 저장 폴더 이름을 DARTY 로 고정하기 전(2027-01-01)의 폴더. 게임 이름을 따라가서, 이름을 바꾸면 저장을 못 찾았다.
const OLD_FOLDER: String = "Godot/app_userdata/다트"
## 끝까지 쓴 파일인지 보는 표시. 늘 맨 뒤에 쓴다 — 잘린 파일은 이것이 없다.
const END_SECTION: String = "save"
const END_KEY: String = "complete"


## 이 계정의 저장 파일 위치.
static func account_path(file_name: String) -> String:
	return "user://saves/%s/%s" % [account, file_name]


## 온전한 저장을 읽는다. 깨졌으면 쓰다 만 새 파일 · 백업 순서로 찾고, 아무것도 없으면 null.
static func read(path: String) -> ConfigFile:
	for candidate: String in [path, _temp(path), _backup(path)]:
		var file: ConfigFile = _read_whole(candidate)
		if file != null:
			if candidate != path:
				printerr("Save file %s was missing or broken. Restored from %s." % [path, candidate.get_file()])
			return file
	return null


## 저장 폴더를 고정하기 전의 파일을 읽는다. 없으면 null. 끝 표시가 없던 때라 그대로 읽는다.
static func read_old(file_name: String) -> ConfigFile:
	var path: String = OS.get_data_dir().path_join(OLD_FOLDER).path_join(file_name)
	var file := ConfigFile.new()
	return file if FileAccess.file_exists(path) and file.load(path) == OK else null


static func write(file: ConfigFile, path: String) -> Error:
	var error: Error = _write(file, path)
	if error != OK:
		printerr("Could not save %s: %s" % [path, error_string(error)])
	return error


static func _write(file: ConfigFile, path: String) -> Error:
	var error: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if error != OK:
		return error
	file.set_value(END_SECTION, END_KEY, true)
	error = file.save(_temp(path))
	if error != OK:
		return error
	if _read_whole(_temp(path)) == null:
		return ERR_FILE_CORRUPT
	# 깨진 파일로 멀쩡한 백업을 덮지 않는다.
	if _read_whole(path) != null:
		error = DirAccess.rename_absolute(path, _backup(path))
		if error != OK:
			return error
	return DirAccess.rename_absolute(_temp(path), path)


static func _read_whole(path: String) -> ConfigFile:
	var file := ConfigFile.new()
	if not FileAccess.file_exists(path) or file.load(path) != OK:
		return null
	return file if file.has_section_key(END_SECTION, END_KEY) else null


static func _temp(path: String) -> String:
	return path.get_basename() + ".tmp"


static func _backup(path: String) -> String:
	return path.get_basename() + ".bak"
