extends RefCounted
## 경기에 들어갈 때 읽는 무거운 장면·모델을 타이틀 화면에 있는 동안 뒤에서(백그라운드 스레드) 미리 읽고, 게임을 끌 때까지 붙잡아 둔다.
## 2026-11-17 밤 사용자 "프로젝트를 실행과 플레이 도중에 나가면 렉이 심하게 걸리네".
##
## 잰 값(창 모드, 이 PC — 스크래치 측정 도구):
##  - 경기 들어가기: 펍 2.2~2.4초 · 네온 오락실(방 설정 기본값) 5.4~5.9초 동안 화면이 멈췄다.
##    대부분 소품 모델(art/props) · 오락기 모델(roundhouse/arcade GLB)을 파일에서 읽는 시간이었다.
##  - 경기에서 나가면 그 모델들이 메모리에서 풀려 → 다시 들어갈 때마다 또 읽었다. 나갈 때 푸는 시간도 0.45초.
##  - app/main.gd 가 game.tscn 을 preload 해서, 첫 화면이 뜨기 전에 1.2초를 더 기다렸다.
##  → 여기서 뒤에서 읽어 붙잡아 두면 들어가기 펍 약 0.9초 · 오락실 약 1.2초, 나가기 0.17초.
##
## 쓰는 곳: app/main.gd — _ready 에서 start(), 매 프레임 poll(), 경기 장면은 scene(GAME_SCENE).
## 소품(prop_looks.gd)·오락기(arcade_room.gd)는 원래대로 load(path) 를 부른다 — 이미 읽어 붙잡아 둔 것을 바로 받는다.
## 새 모델을 경기 중에 load 로 읽게 되면 아래 목록에도 더한다(prop_looks.gd REST · arcade_room.gd 목록과 같아야 한다).
## 목록을 맞춰 보던 확인용 시험 test_asset_warmup.gd 는 2026-11-18 사용자 요청으로 지웠다(커밋 39a459c 에서 꺼내 쓸 수 있다).
##
## 2026-12-02 "카드 섞을 때·처음 방 참가할 때 노트북이 멈춘다":
##  - 카드 그림 59장(art/cards/*.webp)은 방에 들어가는 순간 CardFaces.bake 가 한 프레임에 다 읽어 0.8초 멈췄다
##    → 여기서 다른 모델과 함께 뒤에서 읽는다(bake 의 load 는 붙잡아 둔 것을 바로 받는다).
##  - 효과음은 처음 울릴 때 GDScript 로 합성해서 카드 섞기("riffle"·"deal") 등 첫 소리마다 끊겼다
##    → 파일 읽기가 끝나면 미리 합성한다(art/audio/sfx_synth.gd SECONDS). 녹음 파일은 다른 모델과 함께 뒤에서 읽는다.

const GAME_SCENE := "res://game/game.tscn"
const HUD_SCENE := "res://ui/game_hud.tscn"
## 경기 코드 전체를 끌고 오는 파일이라 preload 하지 않는다(첫 화면이 늦게 뜬다). 경기 장면을 다 읽은 뒤에 부르면 바로 나온다.
const CARD_WORLD := "res://game/match/card_world.gd"
const CharacterLooks = preload("res://art/characters/character_looks.gd")
const CardCatalog = preload("res://game/card_round/rules/card_catalog.gd")
const Language = preload("res://lang/language.gd")
const Sfx = preload("res://art/audio/sfx.gd")
const SfxTable = preload("res://art/audio/sfx_table.gd")
const SfxSynth = preload("res://art/audio/sfx_synth.gd")
const GlassShards = preload("res://art/fx/glass_shards.gd")
const BurstFx = preload("res://art/fx/burst_fx.gd")
const CastFx = preload("res://art/fx/cast_fx.gd")
const FinaleProps = preload("res://game/match/finale/finale_props.gd")
const InkBlot = preload("res://game/board/ink_blot.gd")
const EmoteArt = preload("res://game/card_round/fx/emote_art.gd")
const CardGear = preload("res://art/characters/card_gear.gd")
const DartDress = preload("res://game/dart/dart_dress.gd")
## 손에 드는 소품(prop_looks.gd make → "res://art/props/%s.tscn"). 펍·오락실 모두 경기 방에 처음부터 놓인다.
const PROP_DIR := "res://art/props/%s.tscn"
## 한 프레임에 미리 준비하는 데 쓰는 시간(마이크로초). 넘기면 다음 프레임으로 미룬다.
const STEP_BUDGET: int = 3000
## 방 입장 로딩창이 화면을 덮고 있을 때는 끊겨도 안 보인다 → 한 프레임에 더 많이 한다(마이크로초).
const COVERED_BUDGET: int = 30000
const PROP_KINDS: Array[String] = ["bottle", "mug", "ball", "cue", "hoop_ball", "plush", "capsule"]
## 오락실 디자이너 모델(arcade_room.gd ROUNDHOUSE_ARCADE · CABINET_MODELS · DECO_PLUSHES · 벤치 · 경품 진열장).
const ARCADE_DIR := "res://art/environments/roundhouse/arcade/%s/%s.glb"
const ARCADE_MODELS: Array[String] = ["arcade_cabinet_a", "arcade_cabinet_b", "plush_dart", "plush_dice", "plush_card", "arcade_bench", "prize_showcase"]

## 장면이 쓰는 스크립트가 다 읽히기를 기다리는 가장 긴 시간(밀리초). 이 PC 에서 1.9초까지 걸렸다 → 느린 컴퓨터를 생각해 넉넉히 둔다.
const SCRIPT_WAIT_MS: int = 10000

## 읽기 끝나 붙잡아 둔 것(경로 → 자원)과 아직 읽는 중인 경로.
static var _held: Dictionary = {}
static var _loading: Array[String] = []
## 다음에 미리 합성할 효과음 번호(SfxSynth.SECONDS 순서). 합성이 끝나면 녹음도 한 번에 물려 둔다.
static var _sound_index: int = 0


## 미리 읽을 경로 전부.
static func paths() -> Array[String]:
	var result: Array[String] = [GAME_SCENE, HUD_SCENE]
	for kind in PROP_KINDS:
		result.append(PROP_DIR % kind)
	for key in ARCADE_MODELS:
		result.append(ARCADE_DIR % [key, key])
	# 카드 그림은 화면이 있을 때만 쓴다(game.gd _prepare_hand_fan 은 화면 없는 실행에서 굽지 않는다).
	# 화면 없는 실행(시험·전용 서버)은 start() 가 바로 읽으므로 넣으면 시작이 1.5초 늘어난다.
	if DisplayServer.get_name() == "headless":
		return result
	for type in range(CardCatalog.count()):
		var art: String = Language.picture(CardCatalog.card(type).art)
		if not art.is_empty():
			result.append(art)
	result.append_array(SfxTable.all_files())
	return result


## 뒤에서 읽기 시작한다. 여러 번 불러도 한 번만 읽는다.
static func start() -> void:
	# 화면 없는 실행(시험·전용 서버)은 바로 읽는다: 엔진의 가짜 그리기 장치(dummy)는 여러 스레드가 메시를 동시에 만들면 깨진다
	# (2026-11-18 tests/run_lounge.py 손님 로그 "Attempting to initialize the wrong RID"). 멈춰 보일 화면도 없다.
	var threaded: bool = DisplayServer.get_name() != "headless"
	for path in paths():
		if _held.has(path) or _loading.has(path) or not ResourceLoader.exists(path):
			continue
		if not threaded:
			_held[path] = load(path)
		# 셋째 값 use_sub_threads 를 켜지 않는다(2027-01-01): 켜면 엔진의 읽기 스레드끼리 서로 기다려
		# 내보낸 게임이 24번 중 10번 켜지다 멈췄다. 끄면 24번 중 0번이고 켜지는 시간은 같다(약 5.5초).
		elif ResourceLoader.load_threaded_request(path) == OK:
			_loading.append(path)


## 다 읽은 것을 붙잡는다. 아직 할 일이 남았으면 true(매 프레임 부른다 — 다 끝나면 그만 불러도 된다).
## 파일 읽기가 다 끝나면 캐릭터 3안(준·솜·온) 메시를 미리 만든다(character_looks.gd prewarm_step)
## → 경기 시작·꾸미기 방에서 처음 고를 때 멈추지 않는다. 화면 없는 실행(시험·전용 서버)은 필요할 때 만든다.
## 캐릭터는 일꾼 스레드의 계산을 기다리는 프레임이 많다 → 그사이에 나머지(_prepare_rest)를 STEP_BUDGET 만큼씩 한다.
## 차례로 하나씩 하면 5.6초가 걸려, 방에 바로 들어간 사람은 경기 첫 1초에 33ms 짜리 프레임을 5장쯤 봤다(2026-12-21 실측).
## host = 미리 만들 효과를 잠깐 붙일 곳(app/main.gd 가 자기를 넘긴다). 없으면 효과 미리 만들기만 건너뛴다.
static func poll(host: Node = null) -> bool:
	for path in _loading.duplicate():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_loading.erase(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_held[path] = ResourceLoader.load_threaded_get(path)
	if not _loading.is_empty():
		return true
	if DisplayServer.get_name() == "headless":
		return false
	var until: int = Time.get_ticks_usec() + (COVERED_BUDGET if _is_covered(host) else STEP_BUDGET)
	var looks_left: bool = CharacterLooks.prewarm_step()
	var rest_left: bool = true
	while rest_left and Time.get_ticks_usec() < until:
		rest_left = _prepare_rest(host, looks_left)
	return looks_left or rest_left


## 방 입장 로딩창이 떠 있고 첫 발이 꽂혔는가(그 뒤로는 경기 장면을 만드느라 원래 멈춘다). 켤 때 로딩창은 다트가 날아가므로 뺀다.
static func _is_covered(host: Node) -> bool:
	var screen: Node = host.get_node_or_null("LoadingScreen") if host != null else null
	return screen != null and screen.mode == "room" and screen.landed(1)


## 캐릭터 말고 미리 만들 것 하나를 만든다. 더 없으면 false. 소리가 가장 무거워(하나에 5~20ms) 먼저 끝낸다.
## looks_left = 캐릭터 메시를 아직 만드는 중(카드 소품은 다 만든 몸에 입혀 빚으므로 그 뒤에 한다).
static func _prepare_rest(host: Node, looks_left: bool) -> bool:
	if _sound_index < SfxSynth.SECONDS.size():
		Sfx.streams(SfxSynth.SECONDS.keys()[_sound_index])
		_sound_index += 1
		if _sound_index == SfxSynth.SECONDS.size():
			for kind: String in SfxTable.RULES: Sfx.streams(kind)
		return true
	# 유리 파편 묶음 — 안 하면 처음 병이 깨질 때 그 프레임이 41ms 멈춘다(2026-12-19 실측).
	# 터지는 효과(불꽃·폭발·색종이·별·나무 조각 …) — 종류별로 한 번씩.
	# 경기 마무리(벌칙 · 축하) 소품 — 안 하면 벌칙 뽑기 첫 0.5초 동안 5~30ms 씩 여러 번 끊긴다(2026-12-21 실측).
	# 먹물 얼룩 · 감정표현 소리 · 카드 소품 — 안 하면 카드를 처음 쓸 때마다 10~100ms 씩 멈춘다(2026-12-24 실측).
	return GlassShards.prewarm_step() or BurstFx.prewarm_step(host) or FinaleProps.prewarm_step() or InkBlot.prewarm_step() \
		or EmoteArt.prewarm_step() or DartDress.prewarm_step() or CastFx.prewarm_step(host) or (load(CARD_WORLD) as GDScript).call("prewarm_step", host) or (not looks_left and CardGear.prewarm_step(host))


## path 의 장면. 붙잡아 둔 게 있으면 바로, 읽는 중이면 끝날 때까지 기다려(이 프레임만 멈춤), 아니면 지금 읽는다.
static func scene(path: String) -> PackedScene:
	if not _held.has(path):
		if _loading.has(path):
			_loading.erase(path)
			_held[path] = ResourceLoader.load_threaded_get(path)
		else:
			_held[path] = load(path)
	_wait_for_scripts(_held[path] as PackedScene)
	return _held[path] as PackedScene


## 여러 스레드로 읽은 장면은 스크립트가 아직 덜 읽힌 채 넘어올 때가 있다(2026-12-23: 켜자마자 방을 만들면 14번 중 2번).
## 그대로 만들면 스크립트 없는 빈 노드가 되어 경기가 뜨지 않는다 → 다 읽힐 때까지 잠깐 기다린다.
## 장면에 붙은 스크립트만 보면 모자란다(2026-12-26): game.gd 는 다 됐는데 그 안에서 preload 한 shove.gd 등 25개가 덜 읽혀,
## 밀기(Shove.new())가 실패하고 매 프레임 오류가 나 시야가 돌아가지 않았다 → preload 한 것 · 부모 스크립트까지 따라가며 기다린다.
## root = 장면 · 스크립트 · 그 묶음(Array · Dictionary). 돌려주는 값 = 확인한 스크립트들.
static func _wait_for_scripts(root: Variant) -> Array[Script]:
	var until: int = Time.get_ticks_msec() + SCRIPT_WAIT_MS
	var checked: Array[Script] = []
	var seen: Dictionary = {}
	var left: Array = [root]
	while not left.is_empty():
		var item: Variant = left.pop_back()
		if item is Array:
			left.append_array(item)
		elif item is Dictionary:
			left.append_array((item as Dictionary).values())
		elif (item is PackedScene or item is Script) and not seen.has(item):
			seen[item] = true
			if item is PackedScene:
				left.append_array(_scene_parts((item as PackedScene).get_state()))
				continue
			var script := item as Script
			# 덜 읽힌 스크립트는 상수도 아직 없다 → 다 읽힌 뒤에 그 안을 본다.
			while not script.can_instantiate():
				if Time.get_ticks_msec() >= until:
					push_warning("스크립트가 다 읽히지 않았다: %s" % script.resource_path)
					return checked
				OS.delay_msec(2)
			checked.append(script)
			left.append(script.get_base_script())
			left.append_array(script.get_script_constant_map().values())
	return checked


## 장면에 붙은 스크립트와 그 안에 넣은 다른 장면.
static func _scene_parts(state: SceneState) -> Array:
	var parts: Array = []
	for node in range(state.get_node_count()):
		parts.append(state.get_node_instance(node))
		for property in range(state.get_node_property_count(node)):
			if state.get_node_property_name(node, property) == &"script":
				parts.append(state.get_node_property_value(node, property))
	return parts


## 미리 읽는 도중에 게임을 끌 때 부른다. 읽던 것을 마저 읽어 놓아준다(app/boot.gd _exit_tree 와 같은 까닭).
static func finish() -> void:
	for path in _loading:
		ResourceLoader.load_threaded_get(path)
	_loading.clear()
	CharacterLooks.finish_prewarm()


## 아직 뒤에서 읽는 중인 파일 수. 0 이 되면 남은 일은 캐릭터 · 효과음 미리 만들기다(app/main.gd 로딩창 2단계).
static func files_left() -> int:
	return _loading.size()
