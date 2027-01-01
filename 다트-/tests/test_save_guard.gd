extends SceneTree
## 시험을 돌려도 실제 지갑 · 설정 파일은 그대로여야 한다(2026-12-25 전체 시험 뒤 토큰 82개가 12개로 바뀌었다).
const SaveGuard = preload("res://app/save_guard.gd")
const PlayerWallet = preload("res://app/player_wallet.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const FILES: Array[String] = ["user://saves/local/wallet.cfg", "user://player_preferences.cfg"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 막는 장치가 고장 나 있으면 파일을 건드리기 전에 여기서 멈춘다.
	if SaveGuard.can_write():
		printerr("FAIL: 시험인데 저장이 허용돼 있다")
		quit(1)
		return
	var before: Array = FILES.map(_read)
	PlayerWallet.loaded = true
	PlayerWallet.tokens = 123456
	PlayerWallet.save()
	PlayerWallet.grant(10)
	assert(PlayerWallet.buy("hat", 2), "메모리에서는 평소처럼 산다")
	assert(PlayerWallet.tokens == 123456, "메모리의 토큰 셈은 그대로 된다")
	Preferences.save()
	assert(FILES.map(_read) == before, "저장 파일이 바뀌거나 새로 생기지 않는다")
	print("PASS: running tests never touches the real wallet or settings")
	quit()


## 파일 내용. 없으면 null.
func _read(path: String) -> Variant:
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
