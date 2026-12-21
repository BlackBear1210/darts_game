class_name MatchState
extends RefCounted
## 방장이 확정해 모든 화면에 보내는 경기 상태 스냅샷(단계·라운드·차례·남은 발수·참가자).

## TABLE(라운드 사이 테이블 집합)은 기존 숫자 값이 바뀌지 않게 맨 뒤에 둔다. 시험과 저장 결과가 2=AIMING, 6=FINISHED 를 쓴다.
## FINALE(2026-12-21) = 경기 끝 벌칙 · 축하 막(game/match/finale). 끝나면 FINISHED(결과 화면)로 간다.
enum Phase { WAITING, PREPARING, AIMING, FLIGHT, SETTLING, CARDS, FINISHED, TABLE, FINALE }

var match_id: int = 0
var revision: int = 0
var phase: Phase = Phase.WAITING
var round_number: int = 1
var turn_index: int = 0
var turn_id: int = 0
var darts_left: int = 0
var players: Array[MatchPlayer] = []
var last_hit: Dictionary = {}
var feed: Array[String] = []
## 경기 끝 벌칙(2026-11-23): 과녁판에 묶인 꼴찌의 peer id. 0 = 벌칙 없음.
## 벌칙이 끝나도 지우지 않는다 — 결과 화면이 "누가 몇 대 맞았는지" 를 이 값으로 찾는다.
## 벌칙이 **진행 중**인지는 `punish_target != 0 and phase in DART_PHASES` 로 본다.
var punish_target: int = 0
## 벌칙 회전(2026-11-23): 지금 각도(라디안) · 각속도(라디안/초) · 묶인 사람이 고른 방향(-1 왼쪽 / 1 오른쪽).
## 카드 회전과 달리 **방장이 적분해서 보낸다** — 묶인 사람이 도중에 방향을 바꾸므로 "걸린 지 몇 초" 공식으로는 못 센다.
var punish_angle: float = 0.0
var punish_spin: float = 0.0
var punish_dir: int = 1
## 남은 점수가 적을수록 잘한 것인가(승리 조건 "카운트다운 0", RoomSettings.win_mode == 2). 방장이 경기 시작 때 정하고(MatchCards._init)
## 스냅샷으로 모든 화면에 보낸다 → 결과 화면 · 토큰 · 벌칙 대상(꼴찌) · 머신 전광판이 같은 순위를 본다.
## [2026-12-15 사용자 "210 → 0 에서 5점 남은 내가 51점 남은 상대보다 졌다"] 예전 ranking 은 늘 점수 높은 순이라
## 카운트다운에서 0 에 가까운 사람이 꼴찌가 되고, 0 을 딱 맞혀 이긴 사람이 벌칙판에 묶였다.
var lower_wins: bool = false
## [2026-12-20] 바닥에 깔린 지뢰: {"id": 번호, "at": 바닥 자리(월드), "by": 심은 사람 peer ID}. 밟을 때까지 라운드가 바뀌어도 남는다.
## 심기 · 밟기 · 그림은 game/match/floor_mines.gd, 지우는 때는 무효(MatchCards._wipe_board)와 경기 끝(MatchController).
var mines: Array[Dictionary] = []
## [2026-12-21] 경기 마무리: {stage, act, cheer, losers, winners, seed, skips}. 비어 있으면 마무리가 없는 경기다.
## 방장이 단계가 바뀔 때만 보낸다(FinaleHost). 흐른 시간은 남은 시간(remaining_seconds)으로 센다.
var finale: Dictionary = {}


## 순위 보상을 못 받고 벌칙 토큰만 정산하는 사람 = 혼자 꼴찌로 뽑힌 사람. 단체 벌칙이나 벌칙 없는 경기는 0.
func punished_id() -> int:
	if punish_target != 0:
		return punish_target
	var losers: Array = finale.get("losers", [])
	return int(losers[0]) if losers.size() == 1 else 0


func names_of(ids: Array) -> Array[String]:
	var names: Array[String] = []
	for id: int in ids:
		var player: MatchPlayer = find_player(id)
		if player != null: names.append(player.display_name)
	return names


func active_player() -> MatchPlayer:
	return players[turn_index] if not players.is_empty() else null


## 잘한 순(보통은 점수 높은 순 · 카운트다운은 남은 점수 낮은 순 — lower_wins).
## 원소 = {"player": MatchPlayer, "rank": 1부터(동점은 같은 순위)}.
## 결과 화면과 토큰 보상이 같은 순위를 쓰도록 여기 한 곳에서만 센다.
func ranking() -> Array[Dictionary]:
	var sorted: Array[MatchPlayer] = players.duplicate()
	var low_first: bool = lower_wins
	sorted.sort_custom(func(a: MatchPlayer, b: MatchPlayer) -> bool:
		if is_equal_approx(a.score, b.score): return a.seat < b.seat
		return a.score < b.score if low_first else a.score > b.score)
	var rows: Array[Dictionary] = []
	var rank: int = 0
	var previous: float = NAN
	for index in range(sorted.size()):
		if not is_equal_approx(sorted[index].score, previous):
			rank = index + 1
		previous = sorted[index].score
		rows.append({"player": sorted[index], "rank": rank})
	return rows


func find_player(peer_id: int) -> MatchPlayer:
	for player in players:
		if player.peer_id == peer_id: return player
	return null


func to_snapshot() -> Dictionary:
	var roster: Array[Dictionary] = []
	for player in players: roster.append(player.to_snapshot())
	var data := {"match_id": match_id, "revision": revision, "phase": phase,
		"round": round_number, "turn_index": turn_index, "turn_id": turn_id,
		"feed": feed, "darts_left": darts_left, "players": roster, "last_hit": last_hit,
		"punish_target": punish_target, "punish_angle": punish_angle,
		"punish_spin": punish_spin, "punish_dir": punish_dir, "lower_wins": lower_wins}
	# 깔린 지뢰가 있을 때만 싣는다(docs/개발_주의사항_렉과_핑.md — 기본값은 빼고 보낸다).
	if not mines.is_empty(): data["mines"] = mines
	if not finale.is_empty(): data["finale"] = finale
	return data


static func from_snapshot(data: Dictionary) -> MatchState:
	var state := MatchState.new()
	state.match_id = data.match_id
	state.revision = data.revision
	state.phase = data.phase
	state.round_number = data.round
	state.turn_index = data.turn_index
	state.turn_id = data.turn_id
	state.darts_left = data.darts_left
	state.last_hit = data.last_hit
	state.punish_target = int(data.get("punish_target", 0))
	state.punish_angle = float(data.get("punish_angle", 0.0))
	state.punish_spin = float(data.get("punish_spin", 0.0))
	state.punish_dir = int(data.get("punish_dir", 1))
	state.lower_wins = bool(data.get("lower_wins", false))
	state.feed.assign(data.get("feed", []))
	state.mines.assign(data.get("mines", []))
	state.finale = data.get("finale", {})
	for player: Dictionary in data.players: state.players.append(MatchPlayer.from_snapshot(player))
	return state
