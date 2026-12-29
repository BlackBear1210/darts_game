extends Node
## 게임을 켜면(F5) 가장 먼저 뜨는 가벼운 장면. 로딩창만 바로 띄우고, 본 게임(app/main.tscn)은 뒤에서(백그라운드 스레드) 읽는다.
##
## [왜 따로 두나 · 2026-12-21 "F5 를 누르면 실행까지 오래 걸린다"] main.tscn 은 게임 스크립트 6만 줄을 모두 물고 있다.
## 그것을 첫 장면으로 두면 엔진이 뜬 뒤 약 3.4초 동안 스크립트를 읽느라 로딩창조차 그리지 못하고 멈춰 있었다.
## 스크립트 읽기는 CPU 한 코어의 일이라 그래픽카드 · 램을 더 써도 빨라지지 않는다 → 화면을 먼저 띄우고 다른 코어에서 읽는다.
## 그래서 이 파일은 무거운 것을 preload 하지 않는다. 여기에 preload 를 더하면 첫 화면이 그만큼 늦게 뜬다.
##
## [넘겨주기] 다 읽으면 main 을 루트에 "Main" 으로 붙이고(멀티플레이 RPC 경로 = /root/Main/…) 이 장면은 사라진다.
## 로딩창은 그대로 main 이 이어받아(boot_screen) 펍 짓기까지 덮는다.
## 화면 없는 실행(시험 · 전용 서버)은 로딩창 없이 바로 읽는다 — 엔진의 가짜 그리기 장치는 스레드 읽기에 깨진다(app/asset_warmup.gd start).

const LoadingScreen = preload("res://ui/loading_screen.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const QuickExit = preload("res://app/quick_exit.gd")
const MAIN_SCENE := "res://app/main.tscn"
## 스토브판에서만 읽으므로 preload 하지 않는다.
const STOVE_GATE := "res://app/stove_gate.gd"
## 이만큼(0~1) 읽었으면 첫 다트를 던진다 — 다 읽은 뒤에 던지면 본 게임을 붙이는 순간(약 0.3초)과 겹쳐 날아가다 멈춘다.
const FIRST_DART_PROGRESS: float = 0.5


func _ready() -> void:
	var dedicated: bool = OS.has_feature("dedicated_server") or OS.get_cmdline_user_args().has("--server")
	if dedicated or DisplayServer.get_name() == "headless":
		_open.call_deferred(load(MAIN_SCENE), null)
		return
	get_tree().root.add_child.call_deferred(QuickExit.new())
	# 저장된 창 크기 · 전체 화면을 먼저 맞춘다(로딩 도중 창이 바뀌지 않게).
	Preferences.load_saved()
	var screen: LoadingScreen = LoadingScreen.new()
	screen.name = "LoadingScreen"
	add_child(screen)
	# 로딩창이 한 번 그려진 다음에 읽기 시작한다.
	await RenderingServer.frame_post_draw
	if _is_stove_build():
		var gate: Node = load(STOVE_GATE).new()
		get_tree().root.add_child(gate)
		if not await gate.passed():
			return
	_open(await _read_main(screen), screen)


## 스토브판(내보내기 설정 "Stove Client")인지. 에디터에서는 실행 인자 `-- --stove` 로 시험한다.
func _is_stove_build() -> bool:
	return OS.has_feature("stove") or (OS.has_feature("editor") and OS.get_cmdline_user_args().has("--stove"))


## 본 게임을 뒤에서 읽는다. 읽는 동안 로딩창은 계속 움직인다.
func _read_main(screen: LoadingScreen) -> PackedScene:
	if ResourceLoader.load_threaded_request(MAIN_SCENE) != OK:
		return load(MAIN_SCENE)
	var progress: Array = []
	while ResourceLoader.load_threaded_get_status(MAIN_SCENE, progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if float(progress[0]) >= FIRST_DART_PROGRESS:
			screen.reach(1)
		await get_tree().process_frame
	screen.reach(1)
	return ResourceLoader.load_threaded_get(MAIN_SCENE)


## 읽는 도중에 창을 닫으면 마저 읽고 끈다(길어야 2초). 그냥 끄면 읽던 그림과 메시가 그리기 장치가 꺼진 뒤에 지워지며
## 오류가 쏟아지고, 가끔 창이 안 꺼진다(2026-12-21 내보낸 파일에서 확인). lobby_backdrop.gd · asset_warmup.gd 도 같은 까닭으로 기다린다.
func _exit_tree() -> void:
	if ResourceLoader.load_threaded_get_status(MAIN_SCENE) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_get(MAIN_SCENE)


## 본 게임으로 바꾼다. screen = 이어받을 로딩창(없으면 null).
func _open(packed: PackedScene, screen: LoadingScreen) -> void:
	var main: Node = packed.instantiate()
	main.boot_screen = screen
	var tree := get_tree()
	tree.root.add_child(main)
	tree.current_scene = main
	queue_free()
