class_name SignalTest
extends Node
## 우리 게임과 같은 크기 · 간격 · 채널로 신호를 보내고, 받은 쪽에서 빠진 개수와 가장 길게 끊긴 시간을 센다.
## EOS 플러그인은 unreliable_ordered 를 reliable 로 바꾸므로 1 · 2 · 3번은 unreliable 로 보내고, 번호로 늦은 것을 버린다.

const STREAMS := {
	"event": {"label": "점수 · 카드 (채널 0)", "size": 100, "every": 0.5, "reliable": true},
	"input": {"label": "손님 조작 (채널 1)", "size": 270, "every": 0.05, "reliable": false},
	"motion": {"label": "몸 움직임 (채널 2)", "size": 220, "every": 0.05, "reliable": false},
	"voice": {"label": "음성 (채널 3)", "size": 640, "every": 0.04, "reliable": false},
	"lounge": {"label": "라운지 소품 (채널 4)", "size": 3700, "every": 2.0, "reliable": true},
}
const HOST := 1

var allowed: Array[int] = []  ## 방장이 확인을 마친 손님
var running := false
var _next := {}
var _sequence := {}
var _payload := {}
var _stats := {}


func _ready() -> void:
	for kind in STREAMS:
		var bytes := PackedByteArray()
		bytes.resize(STREAMS[kind].size)
		_payload[kind] = bytes


func begin() -> void:
	_stats.clear()
	for kind in STREAMS:
		_next[kind] = 0.0
		_sequence[kind] = 0
	running = true


func stop() -> void:
	running = false
	allowed.clear()


func _process(delta: float) -> void:
	if not running or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	for kind in STREAMS:
		_next[kind] -= delta
		if _next[kind] > 0.0:
			continue
		_next[kind] = maxf(_next[kind] + STREAMS[kind].every, 0.0)
		_send(kind)


func _send(kind: String) -> void:
	var from_host := multiplayer.is_server()
	if (kind == "input" and from_host) or (kind in ["motion", "lounge"] and not from_host):
		return
	var targets: Array[int] = [HOST]
	if from_host:
		targets = allowed
	if targets.is_empty():
		return
	_sequence[kind] += 1
	var connected := multiplayer.get_peers()
	for target in targets:
		if connected.has(target):
			_method(kind).rpc_id(target, multiplayer.get_unique_id(), _sequence[kind], _payload[kind])


func _method(kind: String) -> Callable:
	return {"event": _event, "input": _input_signal, "motion": _motion, "voice": _voice, "lounge": _lounge}[kind]


@rpc("any_peer", "call_remote", "reliable", 0)
func _event(speaker: int, sequence: int, data: PackedByteArray) -> void:
	_count("event", speaker, sequence, data)

@rpc("any_peer", "call_remote", "unreliable", 1)
func _input_signal(speaker: int, sequence: int, data: PackedByteArray) -> void:
	_count("input", speaker, sequence, data)

@rpc("any_peer", "call_remote", "unreliable", 2)
func _motion(speaker: int, sequence: int, data: PackedByteArray) -> void:
	_count("motion", speaker, sequence, data)

@rpc("any_peer", "call_remote", "unreliable", 3)
func _voice(speaker: int, sequence: int, data: PackedByteArray) -> void:
	_count("voice", speaker, sequence, data)

@rpc("any_peer", "call_remote", "reliable", 4)
func _lounge(speaker: int, sequence: int, data: PackedByteArray) -> void:
	_count("lounge", speaker, sequence, data)


func _count(kind: String, speaker: int, sequence: int, data: PackedByteArray) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if multiplayer.is_server():
		if sender not in allowed or speaker != sender:
			return
	elif sender != HOST:
		return
	if data.size() != STREAMS[kind].size:
		return
	# 게임과 똑같이 목소리는 방장이 다른 손님에게 전달한다.
	if kind == "voice" and multiplayer.is_server():
		var connected := multiplayer.get_peers()
		for other in allowed:
			if other != sender and connected.has(other):
				_voice.rpc_id(other, speaker, sequence, data)
	var key := "%s|%d" % [kind, speaker]
	var now := Time.get_ticks_msec()
	if not _stats.has(key):
		_stats[key] = {"kind": kind, "speaker": speaker, "first": sequence, "last": sequence, "count": 1, "late": 0, "at": now, "gap": 0}
		return
	var entry: Dictionary = _stats[key]
	entry.count += 1
	if sequence <= entry.last:
		entry.late += 1
		return
	entry.last = sequence
	entry.gap = maxi(entry.gap, now - entry.at)
	entry.at = now


func report() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for key in _stats:
		var entry: Dictionary = _stats[key]
		var expected: int = entry.last - entry.first + 1
		var lost := maxi(expected - int(entry.count), 0)
		var rule: Dictionary = STREAMS[entry.kind]
		var percent := 100.0 * lost / expected
		rows.append({"label": rule.label, "speaker": entry.speaker, "count": entry.count, "lost": lost, "percent": percent,
			"late": entry.late, "gap": entry.gap, "ok": lost == 0 if rule.reliable else percent <= 3.0})
	rows.sort_custom(func(a, b): return [a.speaker, a.label] < [b.speaker, b.label])
	return rows
