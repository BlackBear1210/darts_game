extends CanvasLayer
## 경기 화면 HUD(2026-10-30 디자인 개편). 자세한 규칙은 ESC/모니터에서만 보여 준다.
## 2026-11-22: 판넬(검정 배경)을 모두 걷어 냈다 — 사용자 요청 "배경을 가리는 걸 최소화". 글자는 잉크 외곽선으로 읽힌다(Style.outline).
##
##   왼쪽 위    점수판(이름 · 점수만) — ui/score_list.gd. 라운지에서만 "DARTY 라운지" 머리글과 준비 안내가 붙는다.
##   오른쪽 위  방 정보(라운지만) + 초대 코드 복사 · 경기 중엔 이번 라운드에 상대가 쓴 카드(사람별) — ui/used_cards.gd,
##              그 아래 킬로그 — ui/kill_feed.gd
##   왼쪽 아래  손패 줄 바로 위 '내가 쓴 카드' — ui/used_cards.gd
##   가운데     조준점 + 충전 막대(다트·소품 던지기)
##   아래 가운데 키 안내 칩(키캡 + 할 일), 대기실이면 준비 현황(✓ 이름)
##   가운데 위  라운드 칸(◆ 카드 충전 · ● 다트) · 지금 단계 → 다음 단계 · 남은 초(큰 숫자 + 막대) — ui/round_banner.gd
##   오른쪽 아래 꺼내 든 카드 설명(그림 · 이름 · 효과 · 대상 · 준비 막대) — 카드 라운드 시연과 같은 자리
##   화면 전체  장난 효과(인형에 얼굴 가림 · 가챠 먹물)
## 2026-11-28 조준 집중(상황별 UI): 좌클릭을 꾹 눌러 충전하는 동안 위 배너·효과 로그·킬로그·카드 그림·키 안내가 옅어지고
##   화면 가장자리가 살짝 어두워진다 → 다트판과 머신 표시창만 또렷하게 남는다. 손을 떼면 다시 돌아온다(_update_focus).
## 글자 크기·색·카드 모양은 ui/lounge_style.gd 한 곳에서 온다. 모듈(score_list · kill_feed · round_banner)은 씬 없이 .new() 로 붙는다.
const Style = preload("res://ui/lounge_style.gd")
const ScoreList = preload("res://ui/score_list.gd")
const KillFeed = preload("res://ui/kill_feed.gd")
const Catalog = preload("res://game/card_round/rules/card_catalog.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const PlayerWallet = preload("res://app/player_wallet.gd")
const VoiceChat = preload("res://network/voice_chat.gd")
const CardFaces = preload("res://game/card_round/cards/card_faces.gd")
const Rules = preload("res://game/card_round/rules/round_rules.gd")
const MatchCards = preload("res://game/match/match_cards.gd")
## 위 가운데 라운드·남은 시간 표시(2026-10-31 저녁 — 다트 라운드 → 다음 카드 충전 라운드).
const RoundBanner = preload("res://ui/round_banner.gd")
const SectorPicker = preload("res://ui/sector_picker.gd")
## 값 고르기 두 칸(정밀 조정·홀짝, 2026-11-28) — 화면 아래 가운데.
const ChoicePicker = preload("res://ui/choice_picker.gd")
const BoardChaos = preload("res://game/board/board_chaos.gd")
## 이번 라운드에 쓴 카드(2026-11-28 A 보완안). 예전 '적용 중' 카드 줄(active_cards.gd)을 대신한다.
const UsedCards = preload("res://ui/used_cards.gd")
const HandFan = preload("res://game/card_round/cards/hand_fan.gd")
## 내 줄과 1인칭 손패 줄 사이 간격(px).
const MINE_ABOVE_FAN: float = 10.0
## 상대 카드가 날아올 자리: 과녁 가운데에서 오른쪽으로 과녁 반지름의 몇 배인가.
const FLIGHT_BOARD_GAP: float = 1.6
## 과녁이 화면 가장자리 이만큼(px) 안쪽에 없으면 대신 조준점 오른쪽 위(화면 비율)로 날린다.
const FLIGHT_MARGIN: float = 80.0
const FLIGHT_FALLBACK := Vector2(0.62, 0.4)
## 값 고르기 두 칸의 자리: 화면 가운데(조준점)에서 아래로(px) · 손패 부채 오른쪽 끝과의 간격(px).
const CHOICE_BELOW_CENTER: float = 112.0
const CHOICE_FAN_GAP: float = 16.0
## 내 차례 알림이 떠 있는 시간(초).
const TURN_POPUP_SECONDS: float = 2.2
## 카드별 "지금 쓸 수 있나" 조건 — 방장(MatchCards._use)과 같은 함수(2026-11-21).
const CardActions = preload("res://game/match/match_card_actions.gd")
## N 키로 키 안내를 숨기거나 다시 켤 때 잠깐 뜨는 알림(초).
const HINT_TOAST_SECONDS: float = 1.6
## 화면 가장자리 여백(px). 왼쪽 위 점수판·오른쪽 위 방 정보·킬로그가 같이 쓴다.
const EDGE: float = 28.0
const TOP: float = 26.0
## 조준 집중(2026-11-28 사용자 요청 "Contextual UI"). 충전 중 주변 HUD 의 불투명도 · 옅어지는/돌아오는 시간 ·
## 가장자리 어둡기(0~1). 카드를 고를 때는 모두 그대로 보이고, 좌클릭을 꾹 누르는 동안만 옅어진다.
## 0.14 = 거의 안 보이지만 "있다"는 것은 알 정도(완전히 지우면 손을 뗐을 때 튀어나와 보인다).
const FOCUS_ALPHA: float = 0.14
const FOCUS_IN_SECONDS: float = 0.18
const FOCUS_OUT_SECONDS: float = 0.35
const FOCUS_VIGNETTE: float = 0.5

var game: GameView
var _root: Control
var _scores: ScoreList
var _phase_title: Label
var _phase_detail: Label
var _effects: Label
## 오른쪽 위 상대 카드(사람별) + 왼쪽 아래 내 카드(2026-11-28).
var _used_cards: UsedCards
var _drowsy_hint: Label
var _timer_bar: ProgressBar
var _banner: RoundBanner
var _room: Label
var _copy: Button
var _feed: KillFeed
var _prompt_box: HBoxContainer
var _prompt_key: String = ""
var _ready_box: HBoxContainer
var _ready_key: String = ""
var _phase_panel: PanelContainer
var _card_panel: PanelContainer
var _card_art: TextureRect
var _card_name: Label
var _card_info: Label
var _card_text: Label
var _card_target: Label
var _choice_label: Label
var _card_bar: ProgressBar
var _card_status: Label
## 지금 꺼내 든 카드(손패 번호·종류)와 꺼낸 시각. 방장의 준비 시간(Rules.READY_SECONDS)을 화면에서 따라 센다.
var _shown_pending: Vector2i = Vector2i(-1, -1)
var _pending_since: float = 0.0
const Reticle = preload("res://ui/aim_reticle.gd")
var _reticle: Reticle
var _charge: ProgressBar
var _result: PanelContainer
var _result_rows: VBoxContainer
## 결과 패널의 토큰 줄(2026-11-23).
var _result_tokens: Label
var _result_buttons: HBoxContainer
var _result_key: String = ""
var _overlay: Control
var _target: int = 0
var _link_dialog: AcceptDialog
var _url: LineEdit
var _link_error: Label
var _time: float = 0.0
## 조준 집중 정도(0 = 평소, 1 = 충전 중). 손 부채(game.gd)도 이 값을 읽어 아래로 비켜 준다.
var _focus: float = 0.0
var _vignette: TextureRect
## Tab 으로 고른 PICK 카드 대상(peer ID).
var _pick: int = 0
var _hint_toast: Label
var _hint_toast_until: float = 0.0
## 내 차례 알림(2026-11-24 사용자 요청 "차례 표시 더 부각되게").
## 차례가 바뀔 때마다 한 번만 뜬다 — 이미 알린 turn_id 를 적어 두고 비교한다.
var _turn_popup: Control
var _turn_popup_title: Label
var _turn_popup_note: Label
var _turn_popup_age: float = TURN_POPUP_SECONDS
## 벌칙 알림을 띄워 준 대상(peer ID). 벌칙 라운드마다 한 번만 뜨게 한다.
var _punish_popup_shown: int = 0
## 구역 고르기 팝업(2026-11-24). 떠 있는 동안 마우스를 풀어 클릭할 수 있게 한다.
var _picker: Control
var _picker_card: int = -1
## 이 카드에 대해서는 이미 고르거나 닫았다 — 카드를 내렸다 다시 꺼낼 때까지 팝업을 다시 띄우지 않는다.
## (2026-11-25: 닫을 때 _picker_card 만 비워서 다음 프레임에 곧바로 다시 열리는 고리가 있었다.)
var _picker_done: int = -1
## F 로 팝업을 부른 구역 카드(-1 = 안 부름). 2026-11-26: Q·E 로 넘기다 구역 카드에 닿을 때마다 팝업이 떠서 불편하다
## → 꺼내 들기만 해서는 안 뜨고, F 를 눌러야 뜬다.
var _picker_request: int = -1
## 칸을 사람이 직접 고른(Z·X 또는 팝업) 구역 카드. 규칙은 꺼내 드는 순간 무작위 칸을 기본값으로 넣으므로
## (round_rules.lift) 값만 보고는 "아직 안 골랐다"를 알 수 없어 따로 기억한다.
var _sector_confirmed: int = -1
## 팝업에서 칸을 고른 카드와 그 칸. 고른 칸이 상태로 돌아오면(손님은 한 박자 늦다) 그 카드를 바로 쓴다.
var _use_after_pick: int = -1
var _use_after_sector: int = -1
## 값 고르기 두 칸(정밀 조정 +5/−5 · 홀짝 홀/짝).
var _choice_picker: ChoicePicker
## 구역 카드를 든 동안 조준점이 가리키는 과녁 칸(0~19, -1 = 과녁 칸이 아님). 2026-11-28 사용자 요청
## "구역 고르는 HUD 가 불편하다" → 과녁의 칸을 조준하면 그 칸이 파랗게 켜지고 F 로 바로 쓴다(판 팝업 없이).
var aim_sector: int = -1


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Style.theme()
	add_child(_root)
	# 장난 효과 덮개는 맨 아래에 깔아 다른 HUD 글자는 보이게 둔다.
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	_root.add_child(_overlay)
	_build_vignette()
	_build_scoreboard()
	_banner = RoundBanner.new()
	_banner.name = "RoundBanner"
	_root.add_child(_banner)
	_build_room_corner()
	_build_bottom()
	_build_turn_popup()
	_build_picker()
	_choice_picker = ChoicePicker.new()
	_choice_picker.name = "ChoicePicker"
	_choice_picker.visible = false
	_root.add_child(_choice_picker)
	_build_result()
	_build_link_dialog()


# ─────────────────────────────── 만들기 ───────────────────────────────

## 왼쪽 위: 점수판(ui/score_list.gd) + 그 아래 단계 안내(라운지 "준비 시간" · 적용 중인 카드 효과). 바탕 없음.
func _build_scoreboard() -> void:
	var column := VBoxContainer.new()
	column.position = Vector2(EDGE, TOP)
	column.add_theme_constant_override("separation", 10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(column)
	_scores = ScoreList.new()
	_scores.name = "ScoreList"
	column.add_child(_scores)
	var phase := PanelContainer.new()
	_phase_panel = phase
	phase.add_theme_stylebox_override("panel", Style.clear())
	phase.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(phase)
	var phase_column := VBoxContainer.new()
	phase_column.add_theme_constant_override("separation", 2)
	phase_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	phase.add_child(phase_column)
	_phase_title = Style.heading(phase_column, "", 22, Style.CREAM)
	_phase_detail = Style.hud_label(phase_column, "", 16, Style.CREAM)
	_phase_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_phase_detail.custom_minimum_size.x = 340
	_timer_bar = _bar(Style.GOLD, 8)
	phase_column.add_child(_timer_bar)
	_effects = Style.hud_label(phase_column, "", 16, Style.PINK)
	_effects.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_effects.custom_minimum_size.x = 340
	_effects.visible = false


## 조준 집중 때 화면 가장자리를 어둡게 하는 둥근 그늘(가운데는 투명). 그림 파일 없이 GradientTexture2D 로 만든다.
func _build_vignette() -> void:
	var shade := Gradient.new()
	shade.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	shade.colors = PackedColorArray([Color(Style.INK, 0.0), Color(Style.INK, 0.0), Color(Style.INK, 1.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = shade
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.05, 1.05)
	texture.width = 256
	texture.height = 256
	_vignette = TextureRect.new()
	_vignette.name = "AimFocusVignette"
	_vignette.texture = texture
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.visible = false
	_root.add_child(_vignette)


## 조준 집중 정도(0~1). game.gd 가 손 부채를 내릴 때 읽는다.
func aim_focus() -> float:
	return _focus


## 오른쪽 위: 방 이름·접속 방식(라운지만) → 초대 코드 복사 버튼(방장·라운지만) → 킬로그(ui/kill_feed.gd).
func _build_room_corner() -> void:
	_room = Style.hud_label(_root, "", 17, Style.CREAM)
	_room.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_room.size = Vector2(440, 0)
	_copy = Style.secondary(_root, "초대 코드 복사", func() -> void:
		DisplayServer.clipboard_set(game.session.invitation())
		_copy.text = "복사했어요 ✓")
	_copy.icon = null
	_copy.custom_minimum_size = Vector2(210, 48)
	_used_cards = UsedCards.new()
	_used_cards.name = "UsedCards"
	_used_cards.visible = false
	_root.add_child(_used_cards)
	_feed = KillFeed.new()
	_feed.name = "KillFeed"
	_root.add_child(_feed)


func _build_bottom() -> void:
	_drowsy_hint = Style.label(_root, "졸림 · 조준 오차가 생길 수 있어요", 16, Style.GOLD)
	_drowsy_hint.visible = false
	_reticle = Reticle.new()
	_root.add_child(_reticle)
	_reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_charge = _bar(Style.PINK, 10)
	_charge.custom_minimum_size = Vector2(180, 10)
	_charge.size = Vector2(180, 10)
	_root.add_child(_charge)
	_build_card_panel()
	_hint_toast = Style.hud_label(_root, "", 20, Style.CREAM)
	_hint_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_toast.visible = false
	_prompt_box = HBoxContainer.new()
	_prompt_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_prompt_box.add_theme_constant_override("separation", 14)
	_prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_prompt_box)
	_ready_box = HBoxContainer.new()
	_ready_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_ready_box.add_theme_constant_override("separation", 22)  # 판 없는 글자라 칸 사이를 넓혀 서로 붙어 보이지 않게(2026-11-22)
	_ready_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_ready_box)


## 오른쪽 아래 '꺼내 든 카드' 패널: 카드 그림 옆에 이름·분류·효과 글·대상·준비 막대·쓰는 키. 바탕 없음(2026-11-22).
func _build_card_panel() -> void:
	_card_panel = PanelContainer.new()
	_card_panel.add_theme_stylebox_override("panel", Style.clear())
	_card_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_panel.visible = false
	_root.add_child(_card_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_card_panel.add_child(row)
	_card_art = TextureRect.new()
	_card_art.custom_minimum_size = Vector2(120, 180)
	_card_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_card_art)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(380, 0)
	column.add_theme_constant_override("separation", 4)
	row.add_child(column)
	_card_name = Style.heading(column, "", 28, Style.GOLD)
	_card_info = Style.hud_label(column, "", 15, Style.MUTED)
	_card_text = Style.hud_label(column, "", 18, Style.CREAM)
	_card_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_text.custom_minimum_size.x = 380
	_card_target = Style.hud_label(column, "", 18, Style.MINT)
	_choice_label = Style.hud_label(column, "", 18, Style.GOLD)
	_card_bar = _bar(Style.MINT, 8)
	column.add_child(_card_bar)
	_card_status = Style.heading(column, "", 24, Style.GOLD)
	_card_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## 구역 고르기 팝업(2026-11-24 사용자 요청). 구역을 고르는 카드를 꺼내 들고 F 를 누르면 다트판을 띄운다(2026-11-26).
## 예전 Z·X 로 넘기는 길은 그대로 둔다(홀짝·정밀 조정처럼 판이 필요 없는 카드가 쓴다).
func _build_picker() -> void:
	_picker = SectorPicker.new()
	_picker.name = "SectorPicker"
	_picker.visible = false
	_picker.picked.connect(func(sector: int) -> void:
		game.controller.request_card("choice", sector)
		_sector_confirmed = _picker_card
		_use_after_pick = _picker_card
		_use_after_sector = sector
		_close_picker())
	_picker.closed.connect(_close_picker)
	_root.add_child(_picker)


## F 로 부른 구역 카드를 들고 있는 동안 팝업을 띄우고, 아니면 닫는다.
## 팝업에서 고른 값이 상태로 돌아오면 그 카드를 바로 쓴다(F → 칸 고르기 → 끝).
func _update_picker(me: MatchPlayer) -> void:
	if me == null or me.pending_card != _sector_confirmed:
		_sector_confirmed = -1
	if me == null or me.pending_card != _use_after_pick:
		_use_after_pick = -1
	elif int(me.card_effects.get("choice", -1)) == _use_after_sector:
		_use_after_pick = -1
		use_lifted_card()
	var wants: int = -1
	if me != null and me.pending_card >= 0 and me.pending_card == _picker_request and _picks_sector(me.pending_card):
		wants = me.pending_card
	if wants < 0:
		# 카드를 넘기거나 내렸다 → 다음에 F 를 누르면 또 띄운다.
		_picker_request = -1
		_picker_done = -1
		_close_picker()
		return
	if not SectorPicker.should_open(wants, _picker_card, _picker_done):
		return
	_picker_card = wants
	var card: Dictionary = Catalog.card(wants)
	var is_bomb: bool = str(card.effect) == "mine"
	var active: MatchPlayer = game.controller.state.active_player()
	var board: Array[int] = active.layout.numbers if active != null else BoardLayout.DEFAULT_NUMBERS
	var hint: String = "왼쪽 버튼으로 칸 선택 · 오른쪽 버튼으로 닫기 · Z · X 로도 고를 수 있어요"
	if is_bomb:
		hint = "지뢰 %d개째 · 같은 칸에 겹쳐 심으면 벌점도 겹칩니다 · %s" % [
			int(me.card_effects.get("mine_count", 0)) + 1, hint]
	# 팝업은 아직 직접 고르지 않았을 때만 뜬다 → 규칙이 넣어 둔 무작위 기본 칸은 표시하지 않는다.
	_picker.chosen = -1
	_picker.show_board(board, is_bomb, "%s · 구역을 고르세요" % str(card.name), hint)
	_picker.visible = true
	# 팝업을 누르려면 마우스가 풀려 있어야 한다. 닫을 때 다시 잡는다.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## 팝업을 닫는다. 닫은 카드는 _picker_done 에 적어 두어 다음 프레임에 다시 열리지 않게 한다.
## 닫혔으면(또는 원래 안 열려 있었으면) false 를 돌려준다 — Esc 를 누가 먹을지 정하는 데 쓴다(GameView.close_popups).
func _close_picker() -> bool:
	if not _picker.visible:
		return false
	_picker.visible = false
	_picker_done = _picker_card
	_picker_card = -1
	_picker_request = -1
	if game != null and game.wardrobe == null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return true


## 바깥(Esc)에서 팝업을 닫을 때 부른다.
func close_sector_picker() -> bool:
	return _close_picker()


## 다트판 팝업으로 칸을 고르는 카드인가(봉쇄 구역·더블 오어 낫싱·지뢰 심기).
func _picks_sector(card_type: int) -> bool:
	return str(Catalog.card(card_type).get("choice", "")) == "sector"


## 꺼내 든 구역 카드의 칸을 아직 직접 고르지 않았다 → F 가 '쓰기' 대신 '구역 고르기'다.
func _needs_sector_pick(me: MatchPlayer) -> bool:
	return me.pending_card >= 0 and _picks_sector(me.pending_card) and me.pending_card != _sector_confirmed


## 구역 카드를 든 동안 조준점(화면 가운데)이 가리키는 과녁 칸(0~19). 숫자 띠까지 칸으로 본다 — 적힌 숫자를 겨눠도 된다.
## 회전·분리·이동 중이면 지금 보이는 모양을 되돌려 원래 칸을 찾는다(점수 판정과 같은 BoardChaos.locate). 가운데 불·과녁 밖 = -1.
func _aimed_sector(me: MatchPlayer) -> int:
	if me.pending_card < 0 or not _picks_sector(me.pending_card) or _picker.visible: return -1
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or game.throw_input == null: return -1
	var aim: Vector2 = game.throw_input.aim_at(get_viewport().get_visible_rect().size * 0.5)
	if not aim.is_finite(): return -1
	var shape: Dictionary = game.controller.chaos_shape()
	shape.cover = false
	var original: Vector2 = BoardChaos.locate(aim, shape, BoardChaos.PRINT_RADIUS)
	if not original.is_finite() or original.length() <= BoardLayout.OUTER_BULL: return -1
	return BoardLayout.sector_at(original)


## 지금 던지는 사람의 과녁 숫자(숫자 섞기 반영). 없으면 기본 배치.
func _board_numbers() -> Array[int]:
	var active: MatchPlayer = game.controller.state.active_player()
	return active.layout.numbers if active != null else BoardLayout.DEFAULT_NUMBERS


## 두 값 카드의 칸 글자(왼쪽 = 0, 오른쪽 = 1). 규칙(RoundRules.use)과 같은 순서다.
static func choice_options(type: int) -> Array[String]:
	match str(Catalog.card(type).get("choice", "")):
		"adjust": return ["+5", "−5"]
		"parity": return ["홀", "짝"]
	return []


## 과녁에 파랗게 표시할 칸(GameView 가 매 프레임 묻는다). 구역 카드를 든 동안은 조준한 칸 → 직접 고른 칸 순서,
## 규칙이 넣어 둔 무작위 기본 칸은 보이지 않는다(고르지도 않은 칸이 켜져 헷갈렸다). 구역 카드가 아니면 -1.
func shown_sector(me: MatchPlayer) -> int:
	if me == null or me.pending_card < 0 or not _picks_sector(me.pending_card): return -1
	if aim_sector >= 0: return aim_sector
	return int(me.card_effects.get("choice", -1)) if me.pending_card == _sector_confirmed else -1


## 내 차례 알림(2026-11-24). 화면 위쪽 1/3 에 크게 뜬다 — 조준점과 아래 키 안내를 가리지 않는 자리다.
func _build_turn_popup() -> void:
	_turn_popup = VBoxContainer.new()
	_turn_popup.name = "TurnPopup"
	_turn_popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(_turn_popup as VBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	(_turn_popup as VBoxContainer).add_theme_constant_override("separation", 2)
	_turn_popup.visible = false
	_root.add_child(_turn_popup)
	_turn_popup_title = Style.heading(_turn_popup, "내 차례!", 64, Style.GOLD)
	_turn_popup_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_popup_note = Style.hud_label(_turn_popup, "", 22, Style.CREAM)
	_turn_popup_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_result() -> void:
	_result = PanelContainer.new()
	_result.add_theme_stylebox_override("panel", Style.card(Style.PANEL, Style.INK, Vector2(0, 10), 4, 22, 28))
	_result.custom_minimum_size = Vector2(560, 0)
	_root.add_child(_result)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_result.add_child(column)
	var title := Style.heading(column, "경기 종료", 46, Style.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := Style.label(column, "좋은 한 판이었어요!", 18, Style.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_rows = VBoxContainer.new()
	_result_rows.add_theme_constant_override("separation", 8)
	column.add_child(_result_rows)
	# 토큰 정산(2026-11-23). 순위 줄 아래에 내 잔액과 이번 판 변화를 적는다.
	_result_tokens = Style.heading(column, "", 24, Style.GOLD)
	_result_tokens.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_buttons = HBoxContainer.new()
	_result_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_result_buttons.add_theme_constant_override("separation", 14)
	column.add_child(_result_buttons)
	Style.button(_result_buttons, "한 판 더  →", func() -> void: game.controller.restart())
	Style.secondary(_result_buttons, "로비로 나가기", func() -> void: game.session.leave_room())


func _build_link_dialog() -> void:
	_link_dialog = AcceptDialog.new()
	_link_dialog.title = "주크박스 · YouTube 링크"
	_link_dialog.dialog_hide_on_ok = false
	_link_dialog.min_size = Vector2i(640, 270)
	_link_dialog.theme = Style.theme()
	_root.add_child(_link_dialog)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	_link_dialog.add_child(content)
	Style.heading(content, "YouTube 링크를 붙여 넣으세요", 24)
	_url = LineEdit.new()
	_url.placeholder_text = "https://www.youtube.com/watch?v=…"
	_url.max_length = 300
	content.add_child(_url)
	Style.label(content, "공식 플레이어가 브라우저에서 열립니다.\n각 참가자는 한 번 재생을 허용해야 소리가 나요.", 17, Style.MUTED)
	_link_error = Style.label(content, "", 17, Style.PINK)
	_link_dialog.confirmed.connect(func() -> void:
		if preload("res://game/lounge/youtube_bridge.gd").video_id(_url.text).is_empty():
			_link_error.text = "YouTube 영상 링크 형식을 확인하세요."
			return
		game.lounge.request("link", _url.text)
		if game.lounge.bridge != null: game.lounge.bridge.open_player()
		_link_dialog.hide()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	_link_dialog.canceled.connect(func() -> void: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)


# ─────────────────────────────── 매 프레임 ───────────────────────────────

func _process(delta: float) -> void:
	if game == null or game.session == null: return
	_time += delta
	var extent := get_viewport().get_visible_rect().size
	var ratio: float = Preferences.ui_scale
	_root.scale = Vector2.ONE * ratio
	_root.size = extent / ratio
	var width: float = _root.size.x
	var height: float = _root.size.y
	var state: MatchState = game.controller.state
	var room: RoomState = game.session.room
	var testing: bool = game.controller.card_test_active
	var waiting: bool = room.phase == RoomState.Phase.LOBBY and not testing
	var finished: bool = state.phase == MatchState.Phase.FINISHED and not testing
	var aiming: bool = game.throw_input.charging or (game.has_method("prop_charge") and game.prop_charge() >= 0.0)
	_focus = move_toward(_focus, 1.0 if aiming else 0.0, delta / (FOCUS_IN_SECONDS if aiming else FOCUS_OUT_SECONDS))
	_update_scores(state, waiting)
	_update_phase(state, room, waiting, finished, delta)
	_banner.position = Vector2((width - _banner.size.x) / 2, 18)
	_update_turn_popup(state, width, height, delta)
	_update_picker(state.find_player(game.controller.local_peer_id))
	# 오른쪽 위: 방 정보 → 초대 버튼 → 킬로그.
	_room.text = "%s\n%s  ·  %s  ·  %d/%d명" % [room.settings.room_name, "초대 전용" if room.settings.private_room else "공개 접속",
		"암호 있음" if room.has_password else "암호 없음", room.players.size(), room.settings.capacity]
	_room.position = Vector2(width - EDGE - _room.size.x, TOP)
	_copy.visible = waiting and game.session.is_room_host() and not room.settings.solo
	_copy.position = Vector2(width - EDGE - _copy.size.x, TOP + _room.size.y + 10)
	_feed.show_feed(state.feed, delta)
	_feed.position = Vector2(width - EDGE - _feed.size.x, TOP + _room.size.y + (72 if _copy.visible else 14))
	_update_cards(state, waiting, finished)
	_update_effects(state, waiting or finished)
	# 라운드와 남은 시간은 위 배너 한 곳에 둔다. 효과와 상태 경고는 조준 중에도 남긴다.
	_phase_title.visible = waiting
	_phase_detail.visible = waiting
	_phase_panel.visible = waiting or _effects.visible
	_room.visible = waiting
	# 충전 중에도 킬로그를 숨기지 않고 옅게만 한다(예전엔 눌렀다 떼면 통째로 껐다 켜져 깜빡였다) — _update_focus.
	_feed.visible = not finished
	if not waiting: _feed.position.y = TOP
	# 오른쪽 위는 위에서부터 "상대가 쓴 카드"(사람별) → 킬로그 순서다(2026-11-28). 카드 묶음이 자리를 먼저 잡는다.
	_update_used_cards(state, extent, ratio, width, waiting or finished)
	if _used_cards.visible and _used_cards.has_opponent_cards():
		_feed.position.y = maxf(_feed.position.y, _used_cards.opponents_bottom() + 12)
	# 키 안내 칩(height - 92) 위에 둔다 — 부채가 열리면 칩이 오른쪽으로 비켜 겹칠 수 있다.
	_card_panel.position = Vector2(width - 28 - _card_panel.size.x, height - 112 - _card_panel.size.y)
	_update_prompt()
	# 손패 부채(왼쪽 아래 3D 카드)가 있으면 키 안내를 오른쪽으로 비켜 겹치지 않게 한다.
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	var fan_open: bool = me != null and not me.hand.is_empty() and not waiting
	var prompt_center: float = maxf(width * 0.5, 900.0 + _prompt_box.size.x * 0.5) if fan_open else width * 0.5
	_prompt_box.position = Vector2(clampf(prompt_center - _prompt_box.size.x / 2, 28, maxf(28, width - 28 - _prompt_box.size.x)), height - 92)
	_update_ready(room, waiting)
	_ready_box.position = Vector2((width - _ready_box.size.x) / 2, height - 170)
	_hint_toast.visible = _time < _hint_toast_until
	_hint_toast.position = Vector2((width - _hint_toast.size.x) / 2, height - 92)
	_result.visible = finished
	if finished: _update_result()
	_result.position = (Vector2(width, height) - _result.size) / 2
	_result_buttons.visible = game.session.is_room_host()
	# 충전 막대: 조준점 바로 아래.
	var charge: float = -1.0
	if game.throw_input.charging: charge = game.throw_input.timing
	elif game.has_method("prop_charge") and game.prop_charge() >= 0.0: charge = game.prop_charge()
	_reticle.refresh(charge)
	_reticle.visible = not finished
	_charge.visible = charge >= 0.0
	_charge.value = charge * 100.0
	_charge.position = Vector2((width - 180) / 2, height / 2 + 34)
	# [2026-11-29 요청 ①] 내 차례인데 투척선을 넘었으면 충전 막대를 회색으로 — 지금 당기는 건 점수 투척이 아니다(경고 배지와 함께).
	_charge.modulate = Color(0.55, 0.55, 0.58, 0.85) if game.has_method("oche_over") and game.oche_over() else Color.WHITE
	# 값 고르기 두 칸: 조준점 아래(과녁 아래 가장자리 밖), 왼쪽 아래 손패 부채와 겹치지 않게 그 오른쪽으로 비킨다.
	_choice_picker.size = _choice_picker.get_combined_minimum_size()
	var fan_right: float = HandFan.HAND_RECT.end.x * width + CHOICE_FAN_GAP
	_choice_picker.position = Vector2(maxf((width - _choice_picker.size.x) / 2, fan_right), height / 2 + CHOICE_BELOW_CENTER)
	_drowsy_hint.visible = Preferences.visual_effects and game.throw_input.enabled and me != null and bool(me.card_effects.get("drowsy", false))
	_drowsy_hint.position = Vector2((width - _drowsy_hint.size.x) / 2, height / 2 + 58)
	var has_overlay := _drowsy_hint.visible
	if game.lounge != null:
		var id: int = game.controller.local_peer_id
		has_overlay = has_overlay or game.lounge.effect_left(id, "ink") > 0 or game.lounge.effect_left(id, "blind") > 0
	_overlay.visible = has_overlay
	if has_overlay:
		_overlay.queue_redraw()
	_update_focus()


## 조준 집중: 주변 HUD 를 옅게, 가장자리를 어둡게. 조준점·충전 막대·졸림 경고(조준점 바로 아래)는 그대로 둔다.
## 차례 알림 팝업은 자기 나타남·사라짐 알파 위에 곱한다(_update_turn_popup 이 매 프레임 새로 정한다).
func _update_focus() -> void:
	var fade: float = lerpf(1.0, FOCUS_ALPHA, smoothstep(0.0, 1.0, _focus))
	for item: CanvasItem in [_banner, _feed, _used_cards, _phase_panel, _prompt_box, _card_panel, _hint_toast]:
		item.modulate.a = fade
	_turn_popup.modulate.a *= fade
	_vignette.visible = _focus > 0.0
	_vignette.modulate.a = smoothstep(0.0, 1.0, _focus) * FOCUS_VIGNETTE


func _update_effects(state: MatchState, hidden: bool) -> void:
	var active: MatchPlayer = state.active_player()
	var details: Array = active.card_effects.get("details", []) if active != null else []
	_effects.visible = not hidden and not details.is_empty()
	if _effects.visible:
		var text: String = "\n".join(details)
		if state.phase == MatchState.Phase.FLIGHT:
			text = text.replace("다음 한 발", "이번 비행")
		_effects.text = "적용 중 · %s\n%s" % [active.display_name, text]


## 이번 라운드에 쓴 카드(2026-11-28 A 보완안): 상대는 오른쪽 위 사람별 묶음, 나는 손패 줄 바로 위.
## 내 줄은 카드를 꺼내 든 동안 숨긴다 — 꺼낸 카드가 그 자리로 올라온다.
## extent = 화면 픽셀 크기, ratio = HUD 배율(_root.scale). 손패 줄·과녁 자리는 픽셀로 재서 HUD 좌표로 나눈다.
func _update_used_cards(state: MatchState, extent: Vector2, ratio: float, width: float, hidden: bool) -> void:
	_used_cards.visible = not hidden
	if hidden:
		return
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	var mine_origin := Vector2(HandFan.HAND_RECT.position.x * extent.x, HandFan.row_top(extent) - MINE_ABOVE_FAN) / ratio
	_used_cards.flight_target = _flight_target(extent) / ratio
	_used_cards.place(width - EDGE, TOP, mine_origin)
	_used_cards.show_round(state.players, game.controller.local_peer_id, me == null or me.pending_card >= 0)


## 상대 카드가 날아올 자리(화면 픽셀): 보이는 과녁의 오른쪽 옆. 과녁이 화면 밖·뒤에 있으면 조준점 오른쪽 위.
func _flight_target(extent: Vector2) -> Vector2:
	var fallback: Vector2 = extent * FLIGHT_FALLBACK
	var camera: Camera3D = game.camera
	if camera == null:
		return fallback
	var side: Vector3 = TableView.BOARD_CENTER + camera.global_basis.x * BoardLayout.RADIUS * TableView.BOARD_SCALE * FLIGHT_BOARD_GAP
	if camera.is_position_behind(side):
		return fallback
	var point: Vector2 = camera.unproject_position(side)
	return point if Rect2(Vector2.ZERO, extent).grow(-FLIGHT_MARGIN).has_point(point) else fallback


## 점수판은 라운지에서만 화면에 띄운다. 경기 중에는 과녁 벽의 사람별 점수판(game/table/score_wall.gd)이 맡는다
## [2026-11-27 사용자 요청 "점수를 따로 UI 로 표시하지 말고 맵에 점수판을 만든다"].
func _update_scores(state: MatchState, waiting: bool) -> void:
	_scores.visible = waiting
	if not waiting:
		return
	_scores.show_players(state.players, null, game.controller.local_peer_id, "라운지")


func _update_phase(state: MatchState, room: RoomState, waiting: bool, finished: bool, delta: float) -> void:
	var seconds: float = game.controller.remaining_seconds()
	var limit: float = 1.0
	# 남은 초·막대는 위 가운데 라운드 표시(_banner)로 옮겼다(2026-10-31 저녁). 왼쪽 단계 카드는 설명만 한다.
	_timer_bar.visible = false
	var stage: int = RoundBanner.Stage.CARDS
	var sub: String = ""
	# 설명 줄은 340px 칸에 들어가도록 뜻이 끊기는 곳에서 직접 줄을 바꾼다(2026-10-31).
	# 자동 줄바꿈만 두면 한글이 글자 사이에서 끊겨 "써\n요." "사\n람에게" 처럼 보였다.
	if game.controller.card_test_active:
		_phase_title.text = "카드 조합 테스트"
		_phase_detail.text = "%d발 남음 · Esc에서 조합 변경" % state.darts_left
		if state.phase in [MatchState.Phase.SETTLING, MatchState.Phase.FINISHED]:
			_phase_detail.text = "%s\nEsc에서 다시 시작" % str(state.last_hit.get("reason", "테스트 턴 종료"))
		if game.controller.notice.begins_with("적용 실패"):
			_phase_detail.text += "\n" + game.controller.notice
		stage = RoundBanner.Stage.DARTS
		sub = "테스트 턴 · %d발 남음" % state.darts_left
		limit = game.controller.config.turn_seconds
	elif waiting:
		_phase_title.text = "준비 시간"
		_phase_detail.text = "자기 색 의자에 %s 로 앉고\nEnter 로 참여" % OS.get_keycode_string(Preferences.interact_key) if Preferences.show_key_hints else "자기 색 의자에 앉아 참여"
		if not room.settings.solo and room.players.size() < 2: _phase_detail.text += "\n친구가 들어오기를 기다리는 중…"
	elif finished:
		_phase_title.text = "경기 종료"
		_phase_detail.text = "결과를 확인하세요."
	elif state.phase == MatchState.Phase.CARDS:
		_phase_title.text = "카드 확인"
		_phase_detail.text = "받은 카드를 확인하세요.\n카드는 다트 턴에 써요."
		limit = MatchCards.VIEW_SECONDS
		sub = "받은 카드 확인 · 쓴 만큼만 7장까지 다시 채운다"
	elif state.phase == MatchState.Phase.TABLE:
		_phase_title.text = "테이블 집합!"
		_phase_detail.text = "자기 자리로 돌아와 앉으세요.\n늦으면 슬로우!"
		limit = game.controller.config.table_seconds
		sub = "테이블 집합! 자리에 앉으세요 · 늦으면 슬로우"
	else:
		var active: MatchPlayer = state.active_player()
		_phase_title.text = "%s의 다트" % (active.display_name if active != null else "대기")
		_phase_detail.text = "%d발 남음 · 누구나 카드 사용\n효과는 지금 던지는 사람에게" % state.darts_left
		limit = game.controller.config.turn_seconds
		stage = RoundBanner.Stage.DARTS
		# 라운드당 다트(2026-11-15): 내 손에 남은 다트도 같이(차례 밖에서 던지면 줄고 다음 라운드에 다시 찬다).
		var mine: MatchPlayer = state.find_player(game.controller.local_peer_id)
		sub = "%s 차례 · %d발 남음 · 내 다트 %d" % [active.display_name if active != null else "대기", state.darts_left, mine.darts if mine != null else 0]
	_banner.visible = not waiting and not finished
	if _banner.visible:
		_banner.show_state(state.round_number, 1 if game.controller.card_test_active else game.controller.config.rounds, stage, sub, seconds, limit, delta)


func _update_cards(state: MatchState, waiting: bool, finished: bool) -> void:
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	_card_panel.visible = false
	_choice_picker.visible = false
	aim_sector = -1
	if waiting or finished or me == null or not _card_phase(state): return
	aim_sector = _aimed_sector(me)
	if me.pending_card >= 0:
		# 카드를 꺼내 들면 오른쪽 아래 카드 패널이 이름·대상·"F 로 쓰기"를 다 보여 준다 → 아래 한 줄 안내는 숨긴다(겹침 방지).
		_show_card_panel(me, _target_name(state, me))


## 카드를 쓸 수 있는 때 = 다트 턴(조준·비행). 2026-10-31부터 따로 카드 턴은 없다.
static func _card_phase(state: MatchState) -> bool:
	return state.phase in [MatchState.Phase.AIMING, MatchState.Phase.FLIGHT]


## Tab 이 대상 바꾸기인지: 무효(×0)·PICK 카드(이속 감소·왕머리 등)를 꺼내 들었고 고를 사람이 둘 이상일 때만.
## 아니면 Tab = 플레이어 목록(ui/player_list.gd).
func tab_picks_target() -> bool:
	if game == null or not _card_phase(game.controller.state): return false
	var state: MatchState = game.controller.state
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	if me == null or me.pending_card < 0: return false
	match int(Catalog.card(me.pending_card).target):
		Catalog.Target.COUNTER: return _counter_targets(state, me).size() >= 2
		Catalog.Target.PICK: return _pick_targets(state, me).size() >= 2
	return false


## 무효(×0)로 막을 수 있는 사람 = 나 말고 카드를 꺼내 들었거나 방금 쓴 카드가 아직 걸려 있는 사람(대기 시간이 없어져서, 2026-11-21).
func _counter_targets(state: MatchState, me: MatchPlayer) -> Array[int]:
	var ids: Array[int] = []
	for player in state.players:
		if player.peer_id != me.peer_id and (player.pending_card >= 0 or bool(player.card_effects.get("cancellable", false))): ids.append(player.peer_id)
	return ids


## PICK 카드 대상 후보 = 나 말고 모두. 처음 고른 사람은 지금 던지는 사람(내가 던지는 중이면 첫 사람).
## 나도 고를 수 있는 카드(왕머리 — 카드 목록 "pick_self")는 맨 끝에 나를 붙인다(2026-11-28).
func _pick_targets(state: MatchState, me: MatchPlayer) -> Array[int]:
	var ids: Array[int] = []
	var active: MatchPlayer = state.active_player()
	if active != null and active.peer_id != me.peer_id: ids.append(active.peer_id)
	for player in state.players:
		if player.peer_id != me.peer_id and not ids.has(player.peer_id): ids.append(player.peer_id)
	if me.pending_card >= 0 and bool(Catalog.card(me.pending_card).get("pick_self", false)): ids.append(me.peer_id)
	return ids


func _pick_target(state: MatchState, me: MatchPlayer) -> int:
	var ids: Array[int] = _pick_targets(state, me)
	if ids.is_empty(): return 0
	if not ids.has(_pick): _pick = ids[0]
	return _pick


## 무효(×0)로 막을 사람. Tab 으로 고른 사람이 카드를 내려놨으면 첫 사람으로 바꾼다. 없으면 0.
func _counter_target(state: MatchState, me: MatchPlayer) -> int:
	var ids: Array[int] = _counter_targets(state, me)
	if ids.is_empty(): return 0
	if not ids.has(_target): _target = ids[0]
	return _target


## 꺼내 든 카드가 걸릴 사람. 무효는 Tab 으로 고른 사람, 나머지는 누가 쓰든 지금 던지는 사람이다.
func _target_name(state: MatchState, me: MatchPlayer) -> String:
	if int(Catalog.card(me.pending_card).target) == Catalog.Target.ALL: return "모든 플레이어 (나 포함)"
	if int(Catalog.card(me.pending_card).target) == Catalog.Target.CASTER: return "나 (카드 사용자)"
	if bool(Catalog.card(me.pending_card).get("aim", false)): return "조준점 방향의 첫 사람 (화면 가운데로 겨누기)"
	if int(Catalog.card(me.pending_card).target) == Catalog.Target.COUNTER:
		var victim: int = _counter_target(state, me)
		return state.find_player(victim).display_name + _tab_hint() if victim != 0 else "막을 카드가 없음"
	if int(Catalog.card(me.pending_card).target) == Catalog.Target.PICK:
		var picked: int = _pick_target(state, me)
		if picked == me.peer_id: return "나" + _tab_hint()
		return state.find_player(picked).display_name + _tab_hint() if picked != 0 else "대상 없음"
	var active: MatchPlayer = state.active_player()
	if active == null: return "대상 없음"
	# 2026-11-28 사용자 요청 "대상 안내를 확실하게": '나에게' 카드를 남의 차례에 쓰면 그 사람을 돕고,
	# 방해 카드를 내 차례에 쓰면 나에게 걸린다 — 그럴 때는 한 번 더 적어 준다(글자색은 _backfires 로 분홍).
	if _backfires(state, me):
		return "나 (내 차례라 나에게 걸려요)" if active == me else "%s (지금 던지는 사람 · 상대를 돕게 돼요)" % active.display_name
	return "나 (지금 던지는 사람)" if active == me else "%s (지금 던지는 사람)" % active.display_name


## 꺼내 든 카드가 쓴 사람에게 손해로 걸리는가: '나에게'(SELF) 카드를 남의 차례에, 방해(OPPONENT) 카드를 내 차례에 쓸 때.
func _backfires(state: MatchState, me: MatchPlayer) -> bool:
	var active: MatchPlayer = state.active_player()
	if active == null or me.pending_card < 0 or bool(Catalog.card(me.pending_card).get("aim", false)): return false
	match int(Catalog.card(me.pending_card).target):
		Catalog.Target.SELF: return active != me
		Catalog.Target.OPPONENT: return active == me and Catalog.usable_on_turn(me.pending_card, true)
	return false


## "(Tab 바꾸기)" 는 정말 바꿀 수 있을 때만 붙인다. 고를 사람이 한 명뿐이면 Tab 은 플레이어 목록이다.
## [2026-11-27 사용자 "Tab 으로 대상 바꾸는 카드가 제대로 작동하지 않는다"] 2인 방이나 막을 카드가 하나뿐일 때
## 안내는 Tab 을 누르라는데 Tab 이 목록을 열어, 대상 바꾸기가 고장 난 것처럼 보였다.
func _tab_hint() -> String:
	return " (Tab 바꾸기)" if tab_picks_target() else ""


func _show_card_panel(me: MatchPlayer, target: String) -> void:
	var pending := Vector2i(me.pending_slot, me.pending_card)
	if pending != _shown_pending:
		_shown_pending = pending
		_pending_since = _time
	var type: int = me.pending_card
	_card_panel.visible = true
	_card_art.texture = CardFaces.face(type)
	_card_name.text = str(Catalog.card(type).name)
	_card_info.text = "%s · %s" % [Catalog.category_name(type), Catalog.timing_text(type)]
	# 차례 제한이 있는 카드는 언제든 한 줄 더(2026-11-28 사용자 요청 "내 차례에 못 쓰는 안내").
	if not Catalog.turn_text(type).is_empty(): _card_info.text += " · " + Catalog.turn_text(type)
	_card_text.text = str(Catalog.card(type).text)
	_card_target.text = "대상 · " + target
	_card_target.add_theme_color_override("font_color", Style.PINK if _backfires(game.controller.state, me) else Style.MINT)
	_choice_label.visible = Catalog.card(type).has("choice")
	var two_way: bool = str(Catalog.card(type).get("choice", "")) in ["adjust", "parity"]
	var use_key: String = OS.get_keycode_string(Preferences.interact_key)
	if _choice_label.visible:
		var choice: int = int(me.card_effects.get("choice", -1))
		if two_way:
			# 두 값 카드는 화면 아래 가운데 큰 두 칸(ChoicePicker)이 보여 준다 — 여기는 고른 값만 짧게.
			var options: Array[String] = choice_options(type)
			_choice_label.text = "고른 값 · %s" % (options[choice] if choice >= 0 else "아직 안 고름 (Z · X)")
			_choice_picker.visible = true
			_choice_picker.show_choice(options, choice,
				"Z · X 로 고르기" if choice < 0 else "%s 로 쓰기 · Z · X 로 바꾸기" % use_key)
		else:
			var board: Array[int] = _board_numbers()
			if aim_sector >= 0:
				_choice_label.text = "조준한 칸 · %d (과녁에 파랗게)" % board[aim_sector]
			elif me.pending_card == _sector_confirmed and choice >= 0:
				_choice_label.text = "고른 칸 · %d" % board[choice]
			else:
				_choice_label.text = "과녁의 칸을 조준하거나 %s 로 판 띄우기" % use_key
	# 2026-11-21: 준비 시간 0(Rules.READY_SECONDS) → 꺼내면 바로 "F 로 쓰기". 0 나누기를 피한다.
	var ratio: float = 1.0 if Rules.READY_SECONDS <= 0.0 else clampf((_time - _pending_since) / Rules.READY_SECONDS, 0.0, 1.0)
	_card_bar.value = ratio * 100.0
	var action: String = "쓰기"
	if _picks_sector(type) and aim_sector >= 0: action = "%d 칸에 쓰기" % _board_numbers()[aim_sector]
	elif _needs_sector_pick(me): action = "구역 고르기"
	_card_status.text = "준비 중…" if ratio < 1.0 else "%s 로 %s" % [use_key, action]
	_card_status.add_theme_color_override("font_color", Style.GOLD if ratio < 1.0 else Style.MINT)
	var blocked: String = _blocked_card_reason(me)
	_card_bar.visible = blocked.is_empty()
	if not blocked.is_empty():
		_card_status.text = blocked.replace(" · ", "\n")
		_card_status.add_theme_color_override("font_color", Style.PINK)


func _blocked_card_reason(me: MatchPlayer) -> String:
	if me.pending_card >= 0 and str(Catalog.card(me.pending_card).effect) == "retry":
		if bool(me.card_effects.get("retry_used", false)): return "재도전은 경기당 한 번만 사용합니다"
		if game.controller.state.active_player() != me: return "자기 차례에 사용하는 카드입니다"
	if me.pending_card >= 0 and Catalog.card(me.pending_card).has("choice"):
		if game.controller.state.phase != MatchState.Phase.AIMING: return "발사 전에 사용하는 카드입니다"
		if int(me.card_effects.get("choice", -1)) < 0: return "Z 또는 X 로 값을 먼저 고르세요"
	var state: MatchState = game.controller.state
	var active: MatchPlayer = state.active_player()
	if active == null or me.pending_card < 0: return ""
	var kind: int = int(Catalog.card(me.pending_card).target)
	var picked: int = _pick_target(state, me) if kind == Catalog.Target.PICK else 0
	var context: String = CardActions.context_problem(me.pending_card, me.peer_id, state, picked)
	if not context.is_empty(): return context + " · 다른 카드를 선택하세요"
	if kind == Catalog.Target.COUNTER: return "" if not _counter_targets(state, me).is_empty() else "막을 카드가 없습니다 · 다른 카드를 선택하세요"
	# 효과가 걸릴 사람의 지금 효과로 중복을 본다(나 = 카드 사용자 카드, 고른 사람 = PICK, 나머지 = 던지는 사람).
	var aimed: MatchPlayer = me if kind == Catalog.Target.CASTER else (state.find_player(picked) if kind == Catalog.Target.PICK else active)
	return MatchCards.duplicate_reason(me.pending_card, aimed.card_effects if aimed != null else {}, me.peer_id)


func _update_prompt() -> void:
	var pairs: Array = _prompt_for(game.lounge.focus(game.controller.local_peer_id) if game.lounge != null else {})
	var room: RoomState = game.session.room
	if not game.controller.card_test_active and room.phase == RoomState.Phase.LOBBY and game.is_seated(game.controller.local_peer_id):
		pairs = [["Enter", "게임 참여"], ["A / D", "훔쳐보기"], ["S", "빙글빙글"], ["Space", "일어서기"], ["T", "감정표현"]] + _voice_keys()
	var stunned: bool = game.lounge != null and game.lounge.is_stunned(game.controller.local_peer_id)
	if stunned:
		pairs = [["✦", "잠깐 어질어질…"]]
	# 벌칙으로 과녁판에 묶인 동안에는 A·D 가 판을 돌리는 방향이다(2026-11-23).
	if game.strapped_id == game.controller.local_peer_id:
		pairs = [["A / D", "판 돌리는 방향 바꾸기"], ["✦", "맞을 때마다 토큰 −%d" % PlayerWallet.PUNISH_COST]]
	# 행동 후보는 실행 가능한 순서다. 충전 중에는 고정 문구와 충전 막대만 갱신한다.
	if game.throw_input.charging and not stunned:
		pairs = [["놓기", "다트 발사"], ["우클릭", "취소"]]
	if pairs.size() > 2: pairs = pairs.slice(0, 2)
	var key := str(pairs)
	# N으로 조작 안내를 숨겨도 기절 등 행동을 막는 상태는 표시한다.
	_prompt_box.visible = stunned or (Preferences.show_key_hints and not pairs.is_empty() and _time >= _hint_toast_until)
	if key == _prompt_key: return
	_prompt_key = key
	for child in _prompt_box.get_children():
		child.queue_free()
	for pair in pairs:
		_prompt_box.add_child(_key_chip(str(pair[0]), str(pair[1])))


## 차례가 바뀌면 크게 알린다. 차례마다 한 번, TURN_POPUP_SECONDS 동안 커졌다가 사라진다.
## 차례는 머신 표시창에서 알린다. 벌칙 대상은 투척선을 보고 있지 않아도 알아볼 수 있게 한다.
func _update_turn_popup(state: MatchState, width: float, height: float, delta: float) -> void:
	var playing: bool = state.phase in MatchController.DART_PHASES
	var victim: MatchPlayer = state.find_player(state.punish_target) if state.punish_target != 0 else null
	if playing and victim != null and _punish_popup_shown != state.punish_target:
		_punish_popup_shown = state.punish_target
		_turn_popup_age = 0.0
		_turn_popup_title.text = "☠ 벌칙 · %s" % PlayerLook.tag(victim.seat, victim.display_name)
		_turn_popup_note.text = "꼴찌라 과녁판에 묶였다 — 나머지가 그 사람에게 던진다"
		_turn_popup_title.add_theme_color_override("font_color", Style.PINK)
	if state.punish_target == 0:
		_punish_popup_shown = 0
	if _turn_popup_age >= TURN_POPUP_SECONDS:
		_turn_popup.visible = false
		return
	_turn_popup_age += delta
	_turn_popup.visible = true
	# 0.18초 동안 커지며 나타나고, 마지막 0.5초 동안 사라진다.
	var grow: float = clampf(_turn_popup_age / 0.18, 0.0, 1.0)
	_turn_popup.scale = Vector2.ONE * lerpf(0.72, 1.0, ease(grow, 0.3))
	_turn_popup.modulate.a = grow * clampf((TURN_POPUP_SECONDS - _turn_popup_age) / 0.5, 0.0, 1.0)
	_turn_popup.size = Vector2(width, 0)
	_turn_popup.pivot_offset = Vector2(width / 2.0, 0)
	_turn_popup.position = Vector2(0, height * 0.22)


## 키캡 + 할 일. 키캡은 크림색 작은 카드, 할 일은 그림자 진 글자.
static func _key_chip(key: String, action: String) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 7)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := Style.label(line, key, 17, Style.INK)
	cap.add_theme_stylebox_override("normal", Style.card(Style.CREAM, Style.INK, Vector2(0, 3), 2, 7, 9))
	var text := Style.label(line, action, 18, Style.CREAM)
	text.add_theme_color_override("font_outline_color", Style.INK)
	text.add_theme_constant_override("outline_size", 7)
	return line


func _update_ready(room: RoomState, waiting: bool) -> void:
	_ready_box.visible = waiting
	if not waiting: return
	var key := PackedStringArray()
	for player in room.players: key.append("%s|%s" % [player.display_name, player.is_ready])
	var joined := ",".join(key)
	if joined == _ready_key: return
	_ready_key = joined
	for child in _ready_box.get_children():
		child.queue_free()
	# 준비 현황: 바탕 없이 글자만(준비 = 청록 ✓, 아직 = 크림 ○).
	for player in room.players:
		Style.hud_label(_ready_box, ("✓ " if player.is_ready else "○ ") + player.display_name, 19, Style.MINT if player.is_ready else Style.CREAM)


func _update_result() -> void:
	var state: MatchState = game.controller.state
	var players: Array[MatchPlayer] = state.players.duplicate()
	var countdown: bool = game.controller.room_settings.win_mode == 2
	players.sort_custom(func(a: MatchPlayer, b: MatchPlayer) -> bool: return a.score < b.score if countdown else a.score > b.score)
	var key := PackedStringArray()
	for player in players: key.append("%s|%.1f|%d" % [player.display_name, player.score, player.punish_hits])
	key.append("%d|%d" % [PlayerWallet.tokens, game.token_change])
	var joined := ",".join(key)
	if joined == _result_key: return
	_result_key = joined
	for child in _result_rows.get_children():
		child.queue_free()
	var rank: int = 1
	for index in range(players.size()):
		if index > 0 and players[index].score != players[index - 1].score: rank = index + 1
		var player: MatchPlayer = players[index]
		var line: HBoxContainer = ScoreList.row(player, rank == 1, player.peer_id == game.controller.local_peer_id, "%d위" % rank, 44.0)
		# 토큰(2026-11-23): 점수 오른쪽에 이번 판 변화. 벌칙에 묶였던 사람은 맞은 횟수도 같이 적는다.
		var punished: bool = player.peer_id == state.punish_target
		var change: int = PlayerWallet.match_reward(rank, punished, player.punish_hits)
		var text: String = "%+d토큰" % change
		if punished:
			text = "벌칙 %d대  %+d토큰" % [player.punish_hits, change]
		var tag := Style.hud_label(line, text, 19, Style.PINK if change < 0 else Style.MINT)
		tag.custom_minimum_size.x = 150
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_result_rows.add_child(line)
	_result_tokens.text = "내 토큰 %d개  (이번 판 %+d)" % [PlayerWallet.tokens, game.token_change]


# ─────────────────────────────── 장난 효과 덮개 ───────────────────────────────

## 인형에 맞으면 얼굴이 인형으로 가려지고, 가챠 먹물을 맞으면 먹물이 튄다. 내 화면에만 그린다.
## 조준점 주변의 졸림 오차 범위를 표시한다. 카메라를 추가로 흔들지 않아 멀미를 피한다.
func _draw_drowsy_range() -> void:
	if game == null or not Preferences.visual_effects or not game.throw_input.enabled:
		return
	var me: MatchPlayer = game.controller.state.find_player(game.controller.local_peer_id)
	if me == null or not bool(me.card_effects.get("drowsy", false)) or not game.throw_input.aim.is_finite():
		return
	var radius: float = BoardLayout.RADIUS * TableView.BOARD_SCALE
	var aim: Vector2 = game.throw_input.aim
	var at: Vector3 = TableView.BOARD_CENTER + Vector3(aim.x, aim.y, 0) * radius
	var spread: float = Catalog.DROWSY_AIM_SPREAD * radius
	var scale_value: float = _root.scale.x
	var center: Vector2 = game.camera.unproject_position(at) / scale_value
	var right: Vector2 = game.camera.unproject_position(at + Vector3.RIGHT * spread) / scale_value
	var top: Vector2 = game.camera.unproject_position(at + Vector3.UP * spread) / scale_value
	var half := Vector2(absf(right.x - center.x), absf(top.y - center.y))
	_overlay.draw_rect(Rect2(center - half, half * 2), Color(Style.GOLD, 0.05))
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			var corner: Vector2 = center + half * Vector2(x, y)
			_overlay.draw_line(corner, corner - Vector2(x * minf(9, half.x), 0), Style.GOLD, 1.5, true)
			_overlay.draw_line(corner, corner - Vector2(0, y * minf(9, half.y)), Style.GOLD, 1.5, true)


func _draw_overlay() -> void:
	_draw_drowsy_range()
	if game == null or game.lounge == null or not game.lounge.has_method("effect_left"): return
	var id: int = game.controller.local_peer_id
	var extent: Vector2 = _overlay.size
	var ink: float = game.lounge.effect_left(id, "ink")
	if ink > 0.0:
		var alpha: float = clampf(ink / 0.8, 0.0, 1.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		for index in range(9):
			var at := Vector2(rng.randf_range(0.1, 0.9) * extent.x, rng.randf_range(0.15, 0.85) * extent.y)
			var radius: float = rng.randf_range(90, 220)
			_overlay.draw_circle(at, radius, Color(0.05, 0.03, 0.08, 0.92 * alpha))
			for drop in range(6):
				var angle: float = rng.randf() * TAU
				_overlay.draw_circle(at + Vector2.from_angle(angle) * radius * rng.randf_range(0.9, 1.4), radius * rng.randf_range(0.12, 0.26), Color(0.05, 0.03, 0.08, 0.92 * alpha))
	var blind: float = game.lounge.effect_left(id, "blind")
	if blind > 0.0:
		# 화면을 거의 덮는 곰 인형 얼굴(눈·코·귀). 끝날 때 아래로 미끄러진다.
		var slide: float = (1.0 - clampf(blind / 0.35, 0.0, 1.0)) * extent.y
		var c := Vector2(extent.x * 0.5, extent.y * 0.55 + slide)
		var r: float = extent.y * 0.62
		var fur := Color("c98a5a")
		_overlay.draw_circle(c + Vector2(-r * 0.78, -r * 0.72), r * 0.3, fur.darkened(0.1))
		_overlay.draw_circle(c + Vector2(r * 0.78, -r * 0.72), r * 0.3, fur.darkened(0.1))
		_overlay.draw_circle(c, r, fur)
		_overlay.draw_circle(c + Vector2(0, r * 0.28), r * 0.36, Color("f1d2b0"))
		_overlay.draw_circle(c + Vector2(-r * 0.34, -r * 0.12), r * 0.08, Style.INK)
		_overlay.draw_circle(c + Vector2(r * 0.34, -r * 0.12), r * 0.08, Style.INK)
		_overlay.draw_circle(c + Vector2(0, r * 0.16), r * 0.1, Style.INK)
		Style.font("heading").draw_string(_overlay.get_canvas_item(), c + Vector2(-140, -r * 0.42), "푹신!", HORIZONTAL_ALIGNMENT_CENTER, 280, 54, Style.INK)


# ─────────────────────────────── 입력·도우미 ───────────────────────────────

## 지금 바라보는 것에 맞는 키 안내. [키, 할 일] 쌍의 목록.
func _prompt_for(focus: Dictionary) -> Array:
	var key: String = OS.get_keycode_string(Preferences.interact_key)
	var lounge = game.lounge
	match str(focus.get("kind", "")):
		"monitor": return [[key, "방장 모니터 열기"]] if game.session.is_room_host() else [["!", "방장만 게임 규칙을 바꿀 수 있어요"]]
		"power": return [[key, "주크박스 전원 켜기 / 끄기"]]
		"volume": return [[key, "주크박스 볼륨 %d%% · 누를 때마다 한 단계" % roundi(float(lounge.music.volume) * 100)]]
		"link": return [[key, "YouTube 링크 넣기"], ["B", "음악 플레이어 열기"]]
		"prop": return [[key, "%s 잡기" % lounge.prop_name(int(focus.get("index", 0)))]]
		# [요청 ④] 돌아다니는 손님이 든 음식·병.
		"steal": return [[key, "손님의 %s 뺏기 · 화낼지도!" % lounge.prop_name(int(focus.get("index", 0)))]]
		"wardrobe": return [[key, "꾸미기 방 들어가기 · 장신구·상의 색·바지"]]
		"claw", "gacha", "hoop": return [[key, lounge.machine_prompt(game.controller.local_peer_id, str(focus.kind))]]
		# 도면 v3 건드리기(종·통·과녁·축음기): 소리 + 흔들림.
		"touch": return [[key, str(lounge.touch_spots()[int(focus.get("index", 0))].text)]]
	if lounge != null and lounge.held(game.controller.local_peer_id) >= 0:
		var index: int = lounge.held(game.controller.local_peer_id)
		var pairs: Array = [["우클릭 꾹", "%s 던지기 (짧게 = 살짝 놓기)" % lounge.prop_name(index)]]
		if lounge.objects[index].kind in lounge.DRINKS: pairs.push_front(["좌클릭", "한 모금"])
		if lounge.objects[index].kind == "capsule": pairs.push_front(["좌클릭", "내가 열어 보기"])
		return pairs
	# 키 배치(2026-10-31 저녁 정리): 카드 = Q·E 로 꺼내고 F 로 쓴다 · 앉으면 A·D 엿보기 · Space 일어서기 · T 감정표현.
	# 카드 칩은 다트 턴(카드를 쓸 수 있을 때)에만 보인다. 꺼내 든 카드가 있으면 F 가 카드 쓰기다.
	var state: MatchState = game.controller.state
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	var card_keys: Array = []
	if me != null and _card_phase(state) and not me.hand.is_empty():
		card_keys = [[key, "%d 칸에 쓰기" % _board_numbers()[aim_sector] if aim_sector >= 0 else ("구역 고르기" if _needs_sector_pick(me) else "카드 쓰기")]] if me.pending_card >= 0 else [["휠 · Q · E", "카드 꺼내기"]]
		if not _blocked_card_reason(me).is_empty(): card_keys = [["Q · E", "다른 카드 선택"]]
	if game.is_seated(game.controller.local_peer_id):
		return card_keys + [["A · D", "옆자리 엿보기"], ["Space", "일어서기"], ["T", "감정표현"]] + _voice_keys()
	# 카드를 들고 있으면 F 는 카드 쓰기라 "착석 · 기계" 칩은 뺀다(한 키에 두 안내가 겹치지 않게).
	var interact: Array = [] if me != null and me.pending_card >= 0 and _card_phase(state) else [[key, "착석 · 기계"]]
	# 라운드당 다트(2026-11-15): 손에 든 다트 수를 함께 보여 준다(차례 밖에서 던지면 그만큼 줄고 다음 라운드에 다시 찬다).
	var darts: Array = [["좌클릭 꾹", "다트 %d개" % me.darts]] if me != null and me.darts > 0 else []
	if game.can_throw_from(game.controller.local_peer_id) and not darts.is_empty():
		return darts + card_keys
	return card_keys + interact


## 음성 채팅 칩(2026-11-01): 눌러서 말하기면 그 키, 말하는 중이면 "말하는 중". 함께하는 사람이 없으면(싱글) 뺀다.
func _voice_keys() -> Array:
	var voice: VoiceChat = game.session.voice if game.session != null else null
	if voice == null or not Preferences.voice_enabled or not voice.has_listeners(): return [["Tab", "플레이어"]]
	if voice.transmitting: return [["●", "말하는 중"], ["Tab", "플레이어"]]
	if Preferences.voice_mode == Preferences.PUSH_TO_TALK:
		return [[Preferences.VOICE_KEY_NAMES[Preferences.VOICE_KEYS.find(Preferences.voice_key)], "말하기"], ["Tab", "플레이어"]]
	return [["Tab", "플레이어"]]


func _unhandled_input(event: InputEvent) -> void:
	# 마우스 휠로도 손패를 넘긴다(2026-11-25 사용자 요청). Q·E 와 같은 동작이다.
	# F5 에서 휠을 쓰는 곳이 여기뿐이라 다른 조작과 부딪히지 않는다.
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var wheel: int = (event as InputEventMouseButton).button_index
		if wheel in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var state_now: MatchState = game.controller.state
			if not _card_phase(state_now): return
			var holder: MatchPlayer = state_now.find_player(game.controller.local_peer_id)
			if holder == null: return
			_browse_card(holder, -1 if wheel == MOUSE_BUTTON_WHEEL_UP else 1)
			get_viewport().set_input_as_handled()
			return
	if not event is InputEventKey or not event.pressed or event.echo or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: return
	var state: MatchState = game.controller.state
	if event.keycode == KEY_B and game.lounge.focus(game.controller.local_peer_id).get("kind") == "link":
		if game.lounge.bridge != null: game.lounge.bridge.open_player()
	if event.keycode == KEY_N:
		toggle_key_hints()
		get_viewport().set_input_as_handled()
		return
	if not _card_phase(state): return
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	if me == null: return
	if event.keycode >= KEY_1 and event.keycode <= KEY_7:
		game.controller.request_card("select", event.keycode - KEY_1)
	elif event.keycode >= KEY_KP_1 and event.keycode <= KEY_KP_7:
		game.controller.request_card("select", event.keycode - KEY_KP_1)
	elif event.keycode in [KEY_Z, KEY_X]:
		_cycle_choice(me, -1 if event.keycode == KEY_Z else 1)
		get_viewport().set_input_as_handled()
	elif event.keycode in [KEY_Q, KEY_E]:
		_browse_card(me, -1 if event.keycode == KEY_Q else 1)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_TAB and tab_picks_target():
		# 대상을 고르는 건 무효(×0)뿐이다. 나머지 카드는 언제나 지금 던지는 사람에게 걸린다.
		# 막을 사람이 둘 이상일 때만 Tab 이 대상 바꾸기다. 그 밖의 Tab 은 플레이어 목록(ui/player_list.gd, 2026-11-01).
		if int(Catalog.card(me.pending_card).target) == Catalog.Target.PICK:
			var picks: Array[int] = _pick_targets(state, me)
			_pick = picks[(picks.find(_pick_target(state, me)) + 1) % picks.size()]
		else:
			var ids: Array[int] = _counter_targets(state, me)
			_target = ids[(ids.find(_target) + 1) % ids.size()]
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		# Enter 는 예전 습관용 예비 키로만 남긴다(화면 안내는 F).
		use_lifted_card()


## 꺼내 든 카드를 쓴다(F · Enter). 다트 턴이 아니거나 든 카드가 없으면 false → GameView 가 F 를 착석·기계로 넘긴다.
## 무효(×0)는 Tab 으로 고른 "카드를 꺼내 든 사람"에게, 나머지는 지금 던지는 사람에게 건다.
func use_lifted_card() -> bool:
	if game == null: return false
	var state: MatchState = game.controller.state
	if not _card_phase(state): return false
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	if me == null or me.pending_card < 0: return false
	if not _blocked_card_reason(me).is_empty(): return true
	# 구역 카드: 과녁의 칸을 조준하고 있으면 그 칸으로 바로 쓴다(값이 상태로 돌아오면 _update_picker 가 이 함수를 다시 불러 쓴다).
	# 이미 그 칸이 상태에 들어와 있으면 다시 보내지 않고 아래로 내려가 쓴다 — 안 그러면 보내기만 되풀이한다.
	var aimed_ready: bool = me.pending_card == _sector_confirmed and int(me.card_effects.get("choice", -1)) == aim_sector
	if _picks_sector(me.pending_card) and aim_sector >= 0 and not aimed_ready:
		game.controller.request_card("choice", aim_sector)
		_sector_confirmed = me.pending_card
		_use_after_pick = me.pending_card
		_use_after_sector = aim_sector
		return true
	# 조준한 칸이 없으면 F 로 판 팝업을 띄운다(칸을 고르면 _update_picker 가 이어서 쓴다).
	# 막힌 카드(발사 뒤·이미 적용 중)는 위에서 걸러 팝업부터 뜨지 않게 한다.
	if _needs_sector_pick(me):
		_picker_request = me.pending_card
		return true
	var kind: int = int(Catalog.card(me.pending_card).target)
	var active: MatchPlayer = state.active_player()
	var value: int = active.peer_id if active != null else 0
	if kind == Catalog.Target.COUNTER: value = _counter_target(state, me)
	elif kind == Catalog.Target.PICK: value = _pick_target(state, me)
	game.controller.request_card("use", value)
	return true


## N 키: 키 안내 칩·카드 쓰는 법 한 줄을 숨기거나 다시 보인다(저장 — 다음 판에도 그대로). 잠깐 알림을 띄운다.
func toggle_key_hints() -> void:
	Preferences.show_key_hints = not Preferences.show_key_hints
	Preferences.save()
	_hint_toast.text = "키 안내 보이기 · N 으로 숨기기" if Preferences.show_key_hints else "키 안내 숨김 · N 으로 다시 보기"
	_hint_toast_until = _time + HINT_TOAST_SECONDS


## Q(-1)·E(+1): 손패를 왼쪽·오른쪽으로 넘기며 꺼내 든다. 끝에서는 반대쪽 끝으로 돈다. 아무것도 안 들었으면 E = 첫 장, Q = 마지막 장.
func _browse_card(me: MatchPlayer, step: int) -> void:
	if me.hand.is_empty(): return
	var index: int = (0 if step > 0 else me.hand.size() - 1) if me.pending_slot < 0 else posmod(me.pending_slot + step, me.hand.size())
	game.controller.request_card("select", index)


func open_link() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_link_error.text = ""
	_link_dialog.popup_centered()
	_url.grab_focus()


func _bar(fill: Color, thickness: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, thickness)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", Style.flat(Color(Style.INK, 0.8), Color(0, 0, 0, 0), 0, thickness / 2, 0, 0))
	bar.add_theme_stylebox_override("fill", Style.flat(fill, Color(0, 0, 0, 0), 0, thickness / 2, 0, 0))
	return bar


func _cycle_choice(me: MatchPlayer, step: int) -> void:
	if me.pending_card < 0 or not Catalog.card(me.pending_card).has("choice"): return
	var two_way: bool = str(Catalog.card(me.pending_card).choice) in ["adjust", "parity"]
	var count: int = 2 if two_way else 20
	var previous: int = int(me.card_effects.get("choice", -1))
	var chosen: int = (0 if step > 0 else count - 1) if previous < 0 else posmod(previous + step, count)
	# 두 값 카드는 넘기기가 아니라 바로 고르기다: Z = 왼쪽 칸(+5 · 홀), X = 오른쪽 칸(−5 · 짝) — 화면 두 칸 아래 키캡과 같다.
	if two_way: chosen = 0 if step < 0 else 1
	game.controller.request_card("choice", chosen)
	# Z·X 로 직접 골랐으면 F 는 팝업 없이 바로 쓴다.
	_sector_confirmed = me.pending_card
