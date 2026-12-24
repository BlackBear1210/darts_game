extends PanelContainer
## 경기가 끝나면 가운데에 뜨는 결과판: 순위 · 이번 판 토큰 · 한 판 더 / 방 나가기. class_name 을 만들지 않고 preload 로 부른다.
## 2026-12-24 ui/lounge_hud.gd 에서 떼어 냈다 — 결과판의 줄과 단추는 여기만 고치면 된다.
##
## [붙이는 법] ResultPanel.new() 에 game 을 넣어 add_child 하고, 매 프레임 refresh(끝났나, 화면 크기) 를 부른다.
## 순위 줄은 내용이 바뀔 때만 새로 만든다. 글자는 ui/text_warmup.gd 가 미리 새겨 둔다 → 크기나 문구를 바꾸면 그 목록도 고친다.

const Style = preload("res://ui/lounge_style.gd")
const ScoreList = preload("res://ui/score_list.gd")
const PlayerWallet = preload("res://app/player_wallet.gd")

var game: Node
var _rows: VBoxContainer
var _tokens: Label
## 아래 한 줄(손님 = 기다리는 중 · 방장 = 나가면 어떻게 되는지)과 단추들. 방장은 나가기를 누르면 한 번 더 묻는다.
var _note: Label
var _again: Button
var _leave: Button
var _cancel: Button
var _leave_asked: bool = false
var _key: String = ""


func _ready() -> void:
	visible = false
	add_theme_stylebox_override("panel", Style.card(Style.PANEL, Style.INK, Vector2(0, 10), 4, 22, 28))
	custom_minimum_size = Vector2(560, 0)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	var title := Style.heading(column, "경기 종료", 46, Style.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := Style.label(column, "좋은 한 판이었어요!", 18, Style.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	column.add_child(_rows)
	# 토큰 정산(2026-11-23). 순위 줄 아래에 내 잔액과 이번 판 변화를 적는다.
	_tokens = Style.heading(column, "", 24, Style.GOLD)
	_tokens.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note = Style.label(column, "", 20, Style.CREAM)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	column.add_child(buttons)
	_again = Style.button(buttons, "한 판 더  →", func() -> void: game.controller.restart())
	_leave = Style.secondary(buttons, "방 나가기", _on_leave)
	_cancel = Style.secondary(buttons, "취소", func() -> void: _leave_asked = false)


## 매 프레임. finished = 결과 화면인가 · area = 화면 크기(가운데에 놓는다).
func refresh(finished: bool, area: Vector2) -> void:
	visible = finished
	if finished:
		_show_rows()
		position = (area - size) / 2
	_show_buttons(finished)


## 방장이 나가면 방이 닫혀 모두 튕기므로 다른 사람이 있을 때는 한 번 묻고 나간다(2026-12-24).
func _on_leave() -> void:
	if _closes_room() and not _leave_asked:
		_leave_asked = true
		return
	game.session.leave_room()


## 지금 나가면 다른 사람까지 모두 나가게 되는가(내가 방을 연 컴퓨터이고 나 말고 사람이 더 있다).
func _closes_room() -> bool:
	return game.session.is_host() and game.session.human_count() > 1


func _show_buttons(finished: bool) -> void:
	var host: bool = game.session.is_room_host()
	# 결과판을 벗어났거나 그사이 손님이 모두 나갔으면 묻던 것을 거둔다.
	_leave_asked = _leave_asked and finished and _closes_room()
	_again.visible = host and not _leave_asked
	_cancel.visible = _leave_asked
	_leave.text = "나가기" if _leave_asked else "방 나가기"
	_note.visible = _leave_asked or not host
	_note.text = "나가면 방이 닫히고 모두 나가게 돼요" if _leave_asked else "방장이 다음 판을 고르는 중이에요"


func _show_rows() -> void:
	var state: MatchState = game.controller.state
	var ranking: Array[Dictionary] = state.ranking()
	var parts := PackedStringArray()
	for row: Dictionary in ranking:
		var each: MatchPlayer = row.player
		parts.append("%s|%.1f|%d|%d" % [each.display_name, each.score, each.punish_hits, each.punish_tokens])
	parts.append("%d|%d" % [PlayerWallet.tokens, game.token_change])
	var joined := ",".join(parts)
	if joined == _key:
		return
	_key = joined
	for child in _rows.get_children():
		child.queue_free()
	for row: Dictionary in ranking:
		var rank: int = row.rank
		var player: MatchPlayer = row.player
		var line: HBoxContainer = ScoreList.row(player, rank == 1, player.peer_id == game.controller.local_peer_id, "%d위" % rank, 44.0)
		# 토큰(2026-11-23): 점수 오른쪽에 이번 판 변화. 벌칙에 묶였던 사람은 맞은 횟수도 같이 적는다.
		var change: int = PlayerWallet.match_reward(rank, player.peer_id == state.punished_id(), player.punish_tokens)
		var text: String = "%+d토큰" % change
		if player.peer_id == state.punish_target:
			text = "벌칙 %d대(머리 %d)  %+d토큰" % [player.punish_hits, player.punish_heads, change]
		var tag := Style.hud_label(line, text, 19, Style.PINK if change < 0 else Style.MINT)
		tag.custom_minimum_size.x = 150
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_rows.add_child(line)
	_tokens.text = "내 토큰 %d개  (이번 판 %+d)" % [PlayerWallet.tokens, game.token_change]
