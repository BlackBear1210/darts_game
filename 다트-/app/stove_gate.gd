extends CanvasLayer
## 스토브판에서만 쓰는 문지기. 산 사람인지 확인하고, 스토브가 보내는 이용 시간 알림을 보여 준다.
## app/boot.gd 가 본 게임을 읽기 전에 루트에 붙이고, 게임을 끌 때까지 남는다.
##
## [스토브판이 아닐 때] boot.gd 가 이 파일을 읽지도 않는다. 연결 DLL 은 게임 폴더 밖(stove_extension/bin)에 있어서
## 평소 개발 · 시험 · 다른 스토어판은 DLL 이 없어도 그대로 켜진다.
## [끌 때] SDK 는 _exit_tree 에서 끝낸다. app/quick_exit.gd 가 그 뒤에 프로세스를 바로 끝내기 때문이다.

const Style = preload("res://ui/lounge_style.gd")
const SaveFile = preload("res://app/save_file.gd")

## 게임 번호와 키. 저장소가 공개라서 올리지 않는다(견본 = stove_extension/stove_keys.example.cfg).
const KEYS_PATH := "res://app/stove_keys.cfg"
const ENVIRONMENTS: Array[String] = ["SANDBOX", "LIVE"]
## StoveClient.State 와 같은 순서(stove_extension/src/stove_client.h). DLL 이 없는 PC 에서도 읽히게 숫자로 둔다.
enum State { IDLE, CHECKING, READY, RESTARTING, NOT_OWNED, FAILED }
## 스토브가 끝내 대답하지 않을 때 기다리는 시간(초). SDK 가 스스로 기다리는 60초보다 길어야 한다.
const ANSWER_SECONDS: float = 90.0
## 로딩창(120)보다 위.
const LAYER: int = 130
## 화면에서 게임 판단이 모두 끝난 뒤 마우스를 보이게 한다.
const LAST: int = 1000

## StoveClient. 시험은 가짜를 넣는다(tests/test_stove_gate.gd).
var client: Object

var _notice: Label
var _notice_seconds: float = 0.0
var _stop_screen: Control


func _ready() -> void:
	name = "StoveGate"
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = LAST


## 산 사람이면 true. 아니면 까닭을 띄우거나 게임을 끄고 false.
func passed() -> bool:
	var keys: ConfigFile = ConfigFile.new()
	if keys.load(KEYS_PATH) != OK:
		_stop("스토브 게임 번호와 키가 들어 있지 않아요.", KEYS_PATH)
		return false
	return await check(str(keys.get_value("stove", "environment", "")),
			str(keys.get_value("stove", "game_id", "")), str(keys.get_value("stove", "app_key", "")))


func check(environment: String, game_id: String, app_key: String) -> bool:
	# SDK 는 모르는 환경 이름을 오류 없이 SANDBOX 로 바꿔 쓴다 → 출시판이 시험 환경으로 나가지 않게 여기서 막는다.
	if environment not in ENVIRONMENTS or game_id.is_empty() or app_key.is_empty():
		_stop("스토브 게임 번호와 키가 잘못 들어 있어요.", KEYS_PATH)
		return false
	if client == null:
		client = _load_client()
	if client == null:
		_stop("스토브 연결 파일을 열지 못했어요. 게임을 다시 설치해 주세요.", library_path().get_file())
		return false
	client.connect("notice_received", _show_notice)
	client.call("start", environment, game_id, app_key, true)
	var deadline: int = Time.get_ticks_msec() + int(ANSWER_SECONDS * 1000.0)
	while _state() == State.CHECKING and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	match _state():
		State.READY:
			# 계정을 모르는 채로 들어가면 토큰이 사라진 것처럼 보이고 엉뚱한 파일에 저장된다.
			var user_id: String = client.call("get_user_id")
			if not user_id.is_empty():
				SaveFile.account = "stove/" + user_id
				return true
			_stop("스토브 계정을 읽지 못했어요. 스토브 앱을 껐다 켜고 다시 실행해 주세요.", "Stove_GetUser")
		State.RESTARTING:
			# 스토브 앱이 게임을 다시 켠다.
			get_tree().quit()
		State.NOT_OWNED:
			_stop("이 스토브 계정에는 게임이 없어요. 게임을 산 계정으로 로그인해 주세요.", "")
		State.CHECKING:
			_stop("스토브가 대답하지 않아요. 스토브 앱을 켜고 다시 실행해 주세요.", "")
		_:
			_stop("스토브에서 확인하지 못했어요. 스토브 앱과 인터넷을 확인하고 다시 실행해 주세요.", str(client.call("get_error")))
	return false


## 에디터에서는 저장소의 파일을, 내보낸 게임에서는 exe 옆 stove 폴더의 파일을 쓴다.
static func library_path() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://").path_join("../stove_extension/bin/darty_stove.gdextension").simplify_path()
	return OS.get_executable_path().get_base_dir().path_join("stove/darty_stove.gdextension")


func _load_client() -> Object:
	var path: String = library_path()
	if not FileAccess.file_exists(path):
		return null
	if not GDExtensionManager.is_extension_loaded(path) and GDExtensionManager.load_extension(path) != GDExtensionManager.LOAD_STATUS_OK:
		return null
	return ClassDB.instantiate(&"StoveClient")


func _state() -> State:
	return client.call("get_state") as State


func _process(delta: float) -> void:
	if client != null:
		client.call("poll")
	if _stop_screen != null:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif _notice != null:
		_notice_seconds -= delta
		if _notice_seconds <= 0.0:
			_notice.queue_free()
			_notice = null


func _exit_tree() -> void:
	if client != null:
		client.call("stop")


## 경기 중에는 마우스가 잡혀 있어 버튼을 못 누를 수 있다 → 엔터로도 끈다.
func _input(event: InputEvent) -> void:
	if _stop_screen != null and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		get_tree().quit()


## 과몰입 방지 · 게임시간 선택제 알림. 글은 스토브가 준 그대로 보여 준다(SDK 문서).
func _show_notice(message: String, seconds: int, must_quit: bool) -> void:
	if must_quit:
		_stop(message, "")
		return
	if _notice == null:
		_notice = Style.label(self, "", 26)
		_notice.add_theme_stylebox_override("normal", Style.panel_box(Style.BURGUNDY, 12, 20))
		_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		_notice.anchor_left = 0.1
		_notice.anchor_right = 0.9
		_notice.offset_top = 20.0
	_notice.text = message
	_notice_seconds = float(seconds)


## 더 진행할 수 없을 때 화면을 덮고 끄기만 남긴다. detail = 문의할 때 쓸 작은 글(없으면 빈 글자).
func _stop(message: String, detail: String) -> void:
	if _stop_screen != null:
		return
	if not detail.is_empty():
		printerr("Stove: %s" % detail)
	_stop_screen = ColorRect.new()
	_stop_screen.name = "StopScreen"
	(_stop_screen as ColorRect).color = Style.BG
	_stop_screen.theme = Style.theme()
	_stop_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_stop_screen)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 28)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stop_screen.add_child(column)
	for line: Label in [Style.label(column, message, 32), Style.label(column, detail, 18, Style.MUTED)]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.visible = not line.text.is_empty()
	var button: Button = Style.button(column, "게임 끄기", get_tree().quit)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size.x = 280.0
