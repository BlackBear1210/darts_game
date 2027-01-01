extends Node
## 사람마다 핑(방장까지 갔다 오는 시간, ms)을 잰다. NetworkSession 이 자식으로 붙여 쓴다.
## 연결 방식(ENet · 에픽 EOS · 스팀)과 상관없이 우리 신호를 주고받아 잰다 — EOS 와 스팀 연결은 왕복 시간을 알려 주지 않는다.
##
## 방장이 1초마다 번호를 보내고 손님은 그 번호를 바로 돌려준다. 방장이 잰 값을 다음 번호에 같이 실어서 모두가 모두의 핑을 본다.

const INTERVAL: float = 1.0
## 마지막 몇 번의 가운데 값을 보인다. 한 번 튄 값(화면을 읽느라 멈춘 순간 등)에 숫자가 흔들리지 않는다.
const SAMPLES: int = 5
## 이만큼 소식이 없으면 잰 값 대신 기다린 시간을 보인다(연결이 막히면 숫자가 계속 커진다).
const QUIET_MS: int = 3000
## 보낸 번호를 기억하는 개수. 이보다 늦은 대답은 버린다.
const REMEMBER: int = 10

var session: NetworkSession
var _number: int = 0
## [방장] 번호 → 보낸 때(ms).
var _sent: Dictionary[int, int] = {}
## [방장] 사람 → {"samples": Array[int], "number": 마지막으로 받은 번호, "at": 받은 때}
var _answers: Dictionary[int, Dictionary] = {}
## [손님] 방장이 알려 준 모두의 핑과 그것을 받은 때.
var _shared: Dictionary[int, int] = {}
var _heard_at: int = 0


func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = INTERVAL
	timer.autostart = true
	timer.timeout.connect(_send)
	add_child(timer)


func reset() -> void:
	_sent.clear()
	_answers.clear()
	_shared.clear()


## 그 사람의 핑(ms). 방장 · 봇이거나 아직 모르면 -1.
func of(peer_id: int) -> int:
	var now: int = Time.get_ticks_msec()
	if not session.is_host():
		if not _shared.has(peer_id): return -1
		var quiet: int = now - _heard_at
		return quiet if peer_id == session.local_peer_id and quiet > QUIET_MS else _shared[peer_id]
	if not _answers.has(peer_id): return -1
	var answer: Dictionary = _answers[peer_id]
	var silent: int = now - int(answer.at)
	if silent > QUIET_MS: return silent
	var sorted: Array = answer.samples.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]


func _send() -> void:
	if not session.is_host(): return
	var guests: Array[int] = []
	for peer_id: int in multiplayer.get_peers():
		if session.room.find_player(peer_id) != null: guests.append(peer_id)
	for peer_id: int in _answers.keys():
		if peer_id not in guests: _answers.erase(peer_id)
	if guests.is_empty(): return
	var ids := PackedInt32Array()
	var values := PackedInt32Array()
	for peer_id: int in guests:
		var value: int = of(peer_id)
		if value < 0: continue
		ids.append(peer_id)
		values.append(value)
	_number += 1
	_sent[_number] = Time.get_ticks_msec()
	_sent.erase(_number - REMEMBER)
	for peer_id: int in guests:
		_ask.rpc_id(peer_id, _number, ids, values)


@rpc("authority", "call_remote", "unreliable", 5)
func _ask(number: int, ids: PackedInt32Array, values: PackedInt32Array) -> void:
	_answer.rpc_id(NetworkSession.HOST_ID, number)
	if ids.size() != values.size(): return
	_heard_at = Time.get_ticks_msec()
	_shared.clear()
	for index: int in ids.size(): _shared[ids[index]] = values[index]


@rpc("any_peer", "call_remote", "unreliable", 5)
func _answer(number: int) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if not session.is_host() or not _sent.has(number) or session.room.find_player(sender) == null: return
	var answer: Dictionary = _answers.get_or_add(sender, {"samples": [], "number": 0, "at": 0})
	# 같은 번호로 두 번 대답하거나 순서가 바뀌어 늦게 온 것은 버린다.
	if number <= int(answer.number): return
	answer.number = number
	answer.at = Time.get_ticks_msec()
	answer.samples.append(int(answer.at) - _sent[number])
	if answer.samples.size() > SAMPLES: answer.samples.pop_front()
