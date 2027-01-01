extends RefCounted
## 개인 표시 설정은 방 규칙과 분리한다. 화면 효과를 꺼도 점수·스턴 판정은 바뀌지 않는다.
const Mixer = preload("res://art/audio/sfx_mixer.gd")
const SaveFile = preload("res://app/save_file.gd")
const SaveGuard = preload("res://app/save_guard.gd")
const Language = preload("res://lang/language.gd")
## 화질 · 소리 장치처럼 이 PC 에 맞춘 값이라 계정 폴더(클라우드에 올라감)에 넣지 않는다. 꾸미기 차림은 app/player_wallet.gd 에 있다.
const PATH: String = "user://player_preferences.cfg"
static var master: float = 0.8
static var music: float = 0.5
## 소품·장난 효과음(병 깨짐·통통 튐·음식 철퍽 — 라운지 소품). 예전 이름 "상호작용 효과음"이라 저장 키는 sfx 그대로다.
static var sfx: float = 0.7
## [2026-12-05 사용자 "소리 설정을 디테일하게"] 종류별 볼륨(0~1). 소리마다 곱하지 않고 오디오 버스(아래 BUS_*) 볼륨으로 건다.
## 경기 효과음 = 다트 휙·꽂힘·카드·토큰·과녁 소리 · 화면 소리 = 메뉴·조준점·남은 시간 째깍 · 감정표현 = 이모트 소리.
static var game_sfx: float = 0.8
static var ui_sfx: float = 0.7
static var emote_volume: float = 0.8
## 창이 뒤로 가면(다른 창을 보면) 소리를 끈다.
static var mute_unfocused: bool = false
## 지금 게임 창이 앞에 있는가(app/main.gd 가 창 알림으로 바꾼다). 저장하지 않는다.
static var window_focused: bool = true
## [2026-12-17 고친 뒤 — 설문 F "너무 다 작다" · E "대상 표시가 작다"] 처음 값 100% → 115%. 이미 저장한 사람은 저장값 그대로.
static var ui_scale: float = 1.15
static var sensitivity: float = 1.0
static var reticle_shape: int = 0
static var reticle_color: Color = Color("ffe6ae")
static var visual_effects: bool = true
static var reduced_motion: bool = false
static var fullscreen: bool = false
static var quality: int = 1
## 계단선 방지를 TAA(여러 장면을 겹쳐 깜빡임을 없앰)로 할지. 기본은 꺼짐 = SMAA(한 장면 안에서만 — 움직여도 번지지 않음).
## 2026-12-05 사용자 "다트판·좌우 안내판이 뿌옇게 보여서 어지럽다" — 아래 apply_3d_quality 설명.
static var smooth_aa: bool = false
## 그림자(2026-12-16): 0 끔 · 1 낮음 · 2 기본(예전 모습 그대로) · 3 높음 — 아래 SHADOW_ATLAS.
static var shadows: int = 2
## 프레임 제한(2026-12-16): 0 = 모니터에 맞춤(예전 그대로) · 초당 장 수 · NO_LIMIT = 제한 없음.
const NO_LIMIT: int = -1
const FRAME_LIMITS: Array[int] = [0, 60, 144, NO_LIMIT]
static var frame_limit: int = 0
## 상호작용·착석 키(F 또는 R). 2026-10-31: Q·E 는 카드 넘기기 전용이라 E 에서 F 로 옮기고 마시기는 좌클릭이 됐다.
static var interact_key: int = KEY_F
## 음성 채팅(2026-11-01). network/voice_chat.gd 가 읽는다.
## 말하기 방식: 눌러서 말하기(기본 — 실수로 소리가 새지 않게) / 음성 감지(소리가 감도를 넘으면 자동으로 보냄).
const PUSH_TO_TALK: int = 0
const VOICE_DETECT: int = 1
## 눌러서 말하기 키 id 와 화면 이름(같은 순서). V 는 F5 에서 비어 있고 F6 시연의 "V 말하기"와도 같다.
const VOICE_KEYS: Array[String] = ["v", "caps", "mouse4", "mouse5"]
const VOICE_KEY_NAMES: Array[String] = ["V", "Caps Lock", "마우스 뒤로 버튼", "마우스 앞으로 버튼"]
static var voice_enabled: bool = true
static var voice_mode: int = PUSH_TO_TALK
static var voice_key: String = "v"
## 마이크 증폭(1 = 그대로, 0~2)과 음성 감지 감도(0 = 큰 소리만, 1 = 작은 소리도).
static var voice_gain: float = 1.0
static var voice_sensitivity: float = 0.55
## 다른 사람 목소리 전체 볼륨(0~1.5).
static var voice_volume: float = 1.0
## 소리 장치 이름(AudioServer 목록의 글자). 목록에 없으면 "Default".
static var input_device: String = "Default"
static var output_device: String = "Default"
## 사람마다 목소리 볼륨·음소거. 표시 이름 → [볼륨(0~2), 음소거]. 다음 판에도 같은 이름이면 그대로 쓴다.
static var voice_people: Dictionary = {}
## 아래 가운데 키 안내 칩·카드 쓰는 법 한 줄을 보일지(2026-11-21 사용자 요청 — 배그처럼 N 키로 숨기기). 저장된다.
static var show_key_hints: bool = true
## 방 조명 조절(2026-12-19, 조명 창 L): 등 밝기 · 구석 밝기 · 빛 색(-1 푸르게 ~ 1 노랗게) · 번짐. 내 화면에만 걸린다(game/table/light_dial.gd).
static var light_lamp: float = 1.0
static var light_corner: float = 1.0
static var light_warmth: float = 0.0
static var light_glow: float = 1.0
## 고른 언어("ko" · "en"). 켤 때 한 번 적용한다 — 바꾸면 다음에 켤 때 바뀐다(지금 켜진 언어는 Language.current).
static var language: String = Language.KOREAN
## 설정에서 직접 고른 언어인가. 고른 적이 없으면 저장하지 않고, 켤 때마다 윈도우 언어를 따른다.
static var language_chosen: bool = false
static var loaded: bool = false
const KEYS: Array[String] = ["master", "music", "sfx", "game_sfx", "ui_sfx", "emote_volume", "mute_unfocused", "smooth_aa", "ui_scale", "sensitivity", "visual_effects", "reduced_motion", "fullscreen", "quality", "shadows", "frame_limit", "interact_key", "language",
	"voice_enabled", "voice_mode", "voice_key", "voice_gain", "voice_sensitivity", "voice_volume", "input_device", "output_device"]

static func load_saved() -> void:
	if loaded: return
	loaded = true
	var file: ConfigFile = SaveFile.read(PATH)
	if file == null:
		file = SaveFile.read_old("player_preferences.cfg")
	_load_language(file)
	if file != null:
		master = clampf(float(file.get_value("audio", "master", 0.8)), 0, 1)
		music = clampf(float(file.get_value("audio", "music", 0.5)), 0, 1)
		sfx = clampf(float(file.get_value("audio", "sfx", 0.7)), 0, 1)
		game_sfx = clampf(float(file.get_value("audio", "game_sfx", 0.8)), 0, 1)
		ui_sfx = clampf(float(file.get_value("audio", "ui_sfx", 0.7)), 0, 1)
		emote_volume = clampf(float(file.get_value("audio", "emote", 0.8)), 0, 1)
		mute_unfocused = bool(file.get_value("audio", "mute_unfocused", false))
		ui_scale = clampf(float(file.get_value("display", "ui_scale", 1.15)), 0.8, 1.3)
		sensitivity = clampf(float(file.get_value("display", "sensitivity", 1.0)), 0.3, 2.0)
		visual_effects = bool(file.get_value("display", "visual_effects", true))
		reduced_motion = bool(file.get_value("display", "reduced_motion", false))
		fullscreen = bool(file.get_value("display", "fullscreen", false))
		quality = clampi(int(file.get_value("display", "quality", _first_quality())), 0, 2)
		smooth_aa = bool(file.get_value("display", "smooth_aa", false))
		shadows = clampi(int(file.get_value("display", "shadows", 2)), 0, 3)
		frame_limit = int(file.get_value("display", "frame_limit", 0))
		if not FRAME_LIMITS.has(frame_limit): frame_limit = 0
		reticle_shape = clampi(int(file.get_value("display", "reticle_shape", 0)), 0, 1)
		reticle_color = Color.from_string(str(file.get_value("display", "reticle_color", "ffe6ae")), Color("ffe6ae"))
		reticle_color.a = 1.0
		# 예전에 저장한 E(이제 카드 키)는 F 로 옮긴다.
		interact_key = KEY_R if int(file.get_value("keys", "interact", KEY_F)) == KEY_R else KEY_F
		voice_enabled = bool(file.get_value("voice", "enabled", true))
		voice_mode = clampi(int(file.get_value("voice", "mode", PUSH_TO_TALK)), PUSH_TO_TALK, VOICE_DETECT)
		voice_key = str(file.get_value("voice", "key", "v"))
		if not VOICE_KEYS.has(voice_key): voice_key = "v"
		voice_gain = clampf(float(file.get_value("voice", "gain", 1.0)), 0, 2)
		voice_sensitivity = clampf(float(file.get_value("voice", "sensitivity", 0.55)), 0, 1)
		voice_volume = clampf(float(file.get_value("voice", "volume", 1.0)), 0, 1.5)
		input_device = str(file.get_value("voice", "input_device", "Default"))
		output_device = str(file.get_value("voice", "output_device", "Default"))
		var people: Variant = file.get_value("voice", "people", {})
		if people is Dictionary: voice_people = people
		show_key_hints = bool(file.get_value("display", "key_hints", true))
		light_lamp = clampf(float(file.get_value("display", "light_lamp", 1.0)), 0.2, 2.0)
		light_corner = clampf(float(file.get_value("display", "light_corner", 1.0)), 0.0, 2.5)
		light_warmth = clampf(float(file.get_value("display", "light_warmth", 0.0)), -1.0, 1.0)
		light_glow = clampf(float(file.get_value("display", "light_glow", 1.0)), 0.0, 2.5)
	else:
		quality = _first_quality()
	apply()


## 저장된 언어를 켠다. 고른 적이 없으면 윈도우 언어를 따른다. 실행 인자 `-- --language en` 은 저장하지 않고 이번만 바꾼다(시험).
static func _load_language(file: ConfigFile) -> void:
	language_chosen = file != null and str(file.get_value("display", "language", "")) in [Language.KOREAN, Language.ENGLISH]
	language = str(file.get_value("display", "language")) if language_chosen else Language.first_choice()
	var args := OS.get_cmdline_user_args()
	var at: int = args.find("--language") + 1
	Language.start(args[at] if at > 0 and at < args.size() else language)


static func _save_language(file: ConfigFile) -> void:
	if language_chosen:
		file.set_value("display", "language", language)


## 화질을 고른 적이 없는 사람의 처음 화질. 그래픽 카드가 따로 없는(내장) PC 는 가벼움으로 시작한다 — 설정에서 언제든 바꾼다.
## [2026-12-24] 내장 그래픽(Iris Xe)에서 "기본"은 평균 19 ms(초당 52장)라 60장을 못 지켰다.
static func _first_quality() -> int:
	return 0 if is_built_in_gpu(RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_type()) else 1


## 내장 그래픽인가. 윈도우(D3D12)의 엔진은 내장도 "따로 달린 카드"로 알려 주므로 이름도 본다.
## 인텔은 Arc 말고 모두, AMD 는 모델 이름에 RX·Pro 가 없는 "Radeon … Graphics" 가 내장이다.
static func is_built_in_gpu(gpu_name: String, type: int) -> bool:
	var words: String = gpu_name.to_lower()
	if type == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		return true
	if words.contains("intel"):
		return not words.contains("arc")
	return words.contains("radeon") and words.contains("graphics") and not words.contains(" rx ") and not words.contains(" pro ")


## 화질(가벼움·기본·높음)별 계단선 방지(2026-11-30 지글거림 점검 → 2026-12-05 다시 고침).
## 2026-11-30: 계단선 방지가 꺼져 있어 가는 물체·다트판 철사가 깜빡였다 → 기본·높음 = TAA 로 했다.
## 2026-12-05 사용자 "다트판·좌우 안내판(점수판·칠판)이 뿌옇게 보여서 어지럽다 · 잘 안 보인다":
##   TAA 는 지난 장면들을 겹쳐 그린다 → 조준하며 마우스를 움직이는 동안 글자·숫자가 옆으로 번진다(투척선 1인칭에서 사진으로 확인).
##   거기에 기본 화질은 85% 로 줄여 그린 뒤 늘려서(FSR1) 먼 글자가 더 흐렸다.
##   → 기본 = 100% + SMAA(한 장면 안에서만 계단을 다듬는다 — 움직여도 번지지 않는다), 높음 = 100% + SMAA + MSAA 4배.
##   이 노트북(MX450, 1600×900)에서 GPU 시간: 85%+TAA 8.8ms · 100%+SMAA 8.8ms · 100%+SMAA+MSAA4 9.1ms(차이 없음).
##   가는 선이 조금 깜빡이는 게 더 싫으면 설정의 "부드럽게(TAA)"를 켠다(smooth_aa — 기본·높음만, 움직일 때 번짐이 돌아온다).
## 가벼움은 그대로 65% + FXAA(빠르기 우선). 줄여 그린 화면은 FSR1 로 선명하게 늘린다(+1.9ms).
const SCREEN_AA: Array[Viewport.ScreenSpaceAA] = [Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_SMAA, Viewport.SCREEN_SPACE_AA_SMAA]
const MSAA: Array[Viewport.MSAA] = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_4X]
const RENDER_SCALE: Array[float] = [0.65, 1.0, 1.0]
## 그림자 단계별 그림자 그림 크기(본 화면, 픽셀)와 가장자리 다듬기. 크기 0 = 그림자를 안 그린다.
## 기본의 가장자리는 엔진 처음 값(SOFT_LOW)보다 한 단계 위다: 그 값은 목 · 볼의 흐린 그림자에 점무늬를 남겼고, 화면 비용은 같다(2026-12-25).
const SHADOW_ATLAS: Array[int] = [0, 2048, 4096, 8192]
const SHADOW_FILTER: Array[RenderingServer.ShadowQuality] = [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH]

## 메뉴의 3D 배경과 옷장도 경기에서 고른 렌더 해상도를 따른다. 2D 글자는 원 해상도로 남는다.
## turning_preview: 옷장 미리보기처럼 캐릭터가 빙글 도는 작은 화면 — TAA 잔상이 남지 않게 늘 SMAA 를 쓴다.
static func apply_3d_quality(viewport: Viewport, turning_preview: bool = false) -> void:
	viewport.scaling_3d_scale = RENDER_SCALE[quality]
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if RENDER_SCALE[quality] < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	viewport.msaa_3d = MSAA[quality]
	var taa: bool = smooth_aa and quality > 0 and not turning_preview
	viewport.use_taa = taa
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if taa else SCREEN_AA[quality]
	# 작은 3D 화면(첫 화면 배경 · 옷장)은 엔진 처음 값이 본 화면의 절반이다 → 그 비율을 지킨다.
	viewport.positional_shadow_atlas_size = SHADOW_ATLAS[shadows] if viewport is Window else SHADOW_ATLAS[shadows] / 2
	RenderingServer.positional_soft_shadow_filter_set_quality(SHADOW_FILTER[shadows])


## 화질 설정이 바뀌었는지 보는 값(화질 · TAA · 그림자). 화면들이 지난 값과 다를 때만 apply_3d_quality 를 다시 부른다.
static func render_key() -> int:
	return (quality * 2 + int(smooth_aa)) * SHADOW_ATLAS.size() + shadows


static func apply() -> void:
	apply_audio()
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	apply_frame_limit()
	apply_devices()


## 프레임 제한을 건다. 모니터보다 빠르게 그리려면 수직동기화를 꺼야 한다(켜 두면 모니터 주사율에서 멈춘다).
static func apply_frame_limit() -> void:
	if DisplayServer.get_name() == "headless": return
	var refresh: float = DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
	var cap: int = frame_limit
	# 60Hz 모니터에서 60 을 고르면 모니터에 맞춤과 같다(둘 다 걸면 가끔 한 장씩 늦는다). 주사율을 모르면 -1 이 온다.
	if cap > 0 and absf(refresh - cap) <= 1.5: cap = 0
	Engine.max_fps = maxi(cap, 0)
	var sync := DisplayServer.VSYNC_ENABLED if cap == 0 or (cap > 0 and cap < refresh) else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != sync:
		DisplayServer.window_set_vsync_mode(sync)

## 소리 종류별 오디오 버스(모두 Master 로 보낸다). 효과음 재생기(art/audio/sfx.gd)·주크박스·감정표현이 bus 로 고른다.
const BUS_MUSIC: StringName = &"Music"
const BUS_GAME: StringName = &"Game"
const BUS_PROPS: StringName = &"Props"
const BUS_UI: StringName = &"Interface"
const BUS_EMOTE: StringName = &"Emote"


## 볼륨을 버스에 건다. 소리를 낼 때마다 곱하지 않으므로 슬라이더를 움직이면 이미 나고 있는 소리도 바로 바뀐다.
static func apply_audio() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master, 0.0001)))
	AudioServer.set_bus_mute(0, master <= 0 or (mute_unfocused and not window_focused))
	for pair: Array in [[BUS_MUSIC, music], [BUS_GAME, game_sfx], [BUS_PROPS, sfx], [BUS_UI, ui_sfx], [BUS_EMOTE, emote_volume]]:
		var index: int = ensure_bus(pair[0])
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(float(pair[1]), 0.0001)))
		AudioServer.set_bus_mute(index, float(pair[1]) <= 0.0)
	ensure_bus(Mixer.VOICE_BUS)
	Mixer.apply(ensure_bus(BUS_MUSIC), BUS_GAME, game_sfx > 0.0)


## 재생기에 걸 버스 이름. 아직 없으면(설정을 읽기 전 · 시험 도구) Master 로 낸다 — 없는 이름을 걸면 Godot 가 경고를 찍는다.
static func bus(bus_name: StringName) -> StringName:
	return bus_name if AudioServer.get_bus_index(bus_name) >= 0 else &"Master"


## 버스가 없으면 맨 뒤에 만들어 Master 로 보낸다. 버스 번호를 돌려준다.
static func ensure_bus(bus_name: StringName) -> int:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, &"Master")
	return index


## 마이크·스피커 장치. 저장한 장치가 빠져 있으면(헤드셋을 뺐을 때) 기본 장치로 돌아간다.
static func apply_devices() -> void:
	AudioServer.input_device = input_device if AudioServer.get_input_device_list().has(input_device) else "Default"
	AudioServer.output_device = output_device if AudioServer.get_output_device_list().has(output_device) else "Default"

## 이 사람 목소리 볼륨(0~2, 기본 1)과 음소거.
static func person_volume(person: String) -> float:
	return float((voice_people.get(person, [1.0, false]) as Array)[0])

static func person_muted(person: String) -> bool:
	return bool((voice_people.get(person, [1.0, false]) as Array)[1])

static func set_person(person: String, volume: float, muted: bool) -> void:
	voice_people[person] = [clampf(volume, 0.0, 2.0), muted]

## 시험(--script)에서는 쓰지 않는다 — 실제 설정을 덮어쓰지 않게(app/save_guard.gd).
static func save() -> void:
	if not SaveGuard.can_write():
		return
	var file := ConfigFile.new()
	file.set_value("audio", "master", master)
	file.set_value("audio", "music", music)
	file.set_value("audio", "sfx", sfx)
	file.set_value("audio", "game_sfx", game_sfx)
	file.set_value("audio", "ui_sfx", ui_sfx)
	file.set_value("audio", "emote", emote_volume)
	file.set_value("audio", "mute_unfocused", mute_unfocused)
	_save_language(file)
	file.set_value("display", "ui_scale", ui_scale)
	file.set_value("display", "sensitivity", sensitivity)
	file.set_value("display", "visual_effects", visual_effects)
	file.set_value("display", "reduced_motion", reduced_motion)
	file.set_value("display", "fullscreen", fullscreen)
	file.set_value("display", "quality", quality)
	file.set_value("display", "smooth_aa", smooth_aa)
	file.set_value("display", "shadows", shadows)
	file.set_value("display", "frame_limit", frame_limit)
	file.set_value("display", "reticle_shape", reticle_shape)
	file.set_value("display", "reticle_color", reticle_color.to_html(false))
	file.set_value("display", "key_hints", show_key_hints)
	file.set_value("display", "light_lamp", light_lamp)
	file.set_value("display", "light_corner", light_corner)
	file.set_value("display", "light_warmth", light_warmth)
	file.set_value("display", "light_glow", light_glow)
	file.set_value("keys", "interact", interact_key)
	file.set_value("voice", "enabled", voice_enabled)
	file.set_value("voice", "mode", voice_mode)
	file.set_value("voice", "key", voice_key)
	file.set_value("voice", "gain", voice_gain)
	file.set_value("voice", "sensitivity", voice_sensitivity)
	file.set_value("voice", "volume", voice_volume)
	file.set_value("voice", "input_device", input_device)
	file.set_value("voice", "output_device", output_device)
	file.set_value("voice", "people", voice_people)
	SaveFile.write(file, PATH)
	apply()
