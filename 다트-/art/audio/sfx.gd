extends RefCounted
## 효과음 트는 곳. 쓰는 법: Sfx.play(부모 노드, "tick", -6.0) 또는 Sfx.play_at(부모 노드, "glass", 위치, -6.0)
## 소리 이름과 규칙은 sfx_table.gd, 녹음이 없는 소리의 합성은 sfx_synth.gd, 음악 줄이기 · 최종 음량 상한은 sfx_mixer.gd.
##
## [2026-12-21] 여럿이 한꺼번에 던지고 카드를 쓰면 소리가 뭉쳐 시끄럽기만 하고 중요한 소리가 묻힌다. 그래서
##  1) 재생기를 정해진 수(MAX_FLAT · MAX_SPACE)만 만들어 돌려쓴다 — 전에는 소리마다 노드를 새로 만들고 지웠다.
##  2) 같은 소리는 표의 most · gap 까지만 겹친다.
##  3) 자리가 모자라면 덜 중요한(rank 가 낮은) 소리를 끊고, 끊을 것이 없으면 새 소리를 버린다.
##  4) 큰 소리(LOUD) 직후 QUIET_SECONDS 동안 잔소리는 QUIET_DB 만큼 작게 튼다.
##  5) 들리지 않을 만큼 먼 소리는 아예 틀지 않는다.
##
## bus 를 비우면 화면 소리(play) = 화면·메뉴 소리(Interface), 공간 소리(play_at) = 다트·경기 효과음(Game).
## 라운지 소품·음식 철퍽은 Props, 투척선 부저·남은 시간 째깍은 Game 을 직접 넘긴다(ui/player_preferences.gd BUS_*).
const Preferences = preload("res://ui/player_preferences.gd")
const Table = preload("res://art/audio/sfx_table.gd")
const Synth = preload("res://art/audio/sfx_synth.gd")

const MAX_FLAT: int = 10
const MAX_SPACE: int = 18
## 공간 소리가 들리는 거리(m).
const REACH: float = 22.0
const QUIET_SECONDS: float = 0.7
const QUIET_DB: float = -7.0
## play() 직후 한두 프레임은 playing 이 아직 false 일 수 있어 이 시간(ms)까지는 울리는 것으로 본다.
const START_MS: int = 60


## 재생기 하나와 지금 틀고 있는 소리.
class Voice:
	var player: Node
	var kind: String = ""
	var rank: int = 0
	var started: int = -100000

	func busy(now: int) -> bool:
		return bool(player.get("playing")) or now - started < START_MS


static var _streams: Dictionary = {}
static var _pool: Node
static var _flat: Array[Voice] = []
static var _space: Array[Voice] = []
## 소리 이름 → 마지막으로 튼 때(ms) · 마지막으로 튼 녹음 번호.
static var _last_at: Dictionary = {}
static var _last_pick: Dictionary = {}
static var _loud_at: int = -100000


## 이 소리의 녹음(또는 합성음) 목록. 처음 부를 때 읽어 붙잡아 둔다 — app/asset_warmup.gd 가 타이틀에서 미리 부른다.
static func streams(kind: String) -> Array[AudioStream]:
	if not _streams.has(kind):
		var found: Array[AudioStream] = []
		for path in Table.files(kind):
			var recorded := load(path) as AudioStream
			if recorded != null: found.append(recorded)
		if found.is_empty(): found.append(Synth.make(kind))
		_streams[kind] = found
	return _streams[kind]


## 화면 소리(UI·1인칭).
static func play(parent: Node, kind: String, volume_db: float = -6.0, pitch: float = 1.0, bus: StringName = &"") -> void:
	if not _can_play(parent):
		return
	var voice: Voice = _take(parent, kind, false)
	if voice != null:
		_start(voice, kind, volume_db, pitch, Preferences.BUS_UI if bus.is_empty() else bus)


## 공간 소리(방 안 위치에서 난다).
static func play_at(parent: Node, kind: String, at: Vector3, volume_db: float = -4.0, pitch: float = 1.0, bus: StringName = &"") -> void:
	if not _can_play(parent):
		return
	var camera: Camera3D = parent.get_viewport().get_camera_3d()
	if camera != null and camera.global_position.distance_squared_to(at) > REACH * REACH:
		return
	var voice: Voice = _take(parent, kind, true)
	if voice != null:
		(voice.player as AudioStreamPlayer3D).global_position = at
		_start(voice, kind, volume_db, pitch, Preferences.BUS_GAME if bus.is_empty() else bus)


static func _can_play(parent: Node) -> bool:
	return parent != null and parent.is_inside_tree() and DisplayServer.get_name() != "headless"


static func _start(voice: Voice, kind: String, volume_db: float, pitch: float, bus: StringName) -> void:
	var now: int = Time.get_ticks_msec()
	voice.kind = kind
	voice.rank = int(Table.rule(kind).rank)
	voice.started = now
	_last_at[kind] = now
	if voice.rank >= Table.LOUD:
		_loud_at = now
	elif voice.rank <= Table.DETAIL and now - _loud_at < int(QUIET_SECONDS * 1000.0):
		volume_db += QUIET_DB
	# AudioStreamPlayer 와 AudioStreamPlayer3D 는 공통 부모가 없어 같은 이름의 속성을 그냥 쓴다.
	var player: Variant = voice.player
	player.stream = _pick(kind)
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.bus = Preferences.bus(bus)
	player.play()


## 녹음이 여럿이면 방금 튼 것을 빼고 고른다.
static func _pick(kind: String) -> AudioStream:
	var list: Array[AudioStream] = streams(kind)
	var index: int = 0
	if list.size() > 1:
		index = (int(_last_pick.get(kind, 0)) + randi_range(1, list.size() - 1)) % list.size()
		_last_pick[kind] = index
	return list[index]


## 이 소리를 틀 재생기. 너무 잦거나 자리가 없으면 null(= 이번에는 틀지 않는다).
static func _take(parent: Node, kind: String, in_space: bool) -> Voice:
	var rule: Dictionary = Table.rule(kind)
	var now: int = Time.get_ticks_msec()
	if now - int(_last_at.get(kind, -100000)) < int(float(rule.gap) * 1000.0):
		return null
	if not is_instance_valid(_pool):
		_make_pool(parent)
	var voices: Array[Voice] = _space if in_space else _flat
	var free: Voice = null
	var weakest: Voice = null
	var oldest_same: Voice = null
	var same: int = 0
	for voice in voices:
		if not voice.busy(now):
			free = voice
			continue
		if voice.kind == kind:
			same += 1
			if oldest_same == null or voice.started < oldest_same.started: oldest_same = voice
		if weakest == null or voice.rank < weakest.rank or (voice.rank == weakest.rank and voice.started < weakest.started):
			weakest = voice
	if same >= int(rule.most):
		return oldest_same
	if free != null:
		return free
	if voices.size() < (MAX_SPACE if in_space else MAX_FLAT):
		return _add_voice(voices, in_space)
	return weakest if weakest.rank <= int(rule.rank) else null


static func _make_pool(parent: Node) -> void:
	_pool = Node.new()
	_pool.name = "SfxPool"
	_flat.clear()
	_space.clear()
	parent.get_tree().root.add_child(_pool)


static func _add_voice(voices: Array[Voice], in_space: bool) -> Voice:
	var voice := Voice.new()
	if in_space:
		var spot := AudioStreamPlayer3D.new()
		spot.max_distance = REACH
		voice.player = spot
	else:
		voice.player = AudioStreamPlayer.new()
	_pool.add_child(voice.player)
	voices.append(voice)
	return voice
