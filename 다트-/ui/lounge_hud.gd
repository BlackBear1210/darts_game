extends CanvasLayer
## 경기 화면 HUD(2026-10-30 디자인 개편). 자세한 규칙은 ESC/모니터에서만 보여 준다.
## 2026-11-22: 판넬(검정 배경)을 모두 걷어 냈다 — 사용자 요청 "배경을 가리는 걸 최소화". 글자는 잉크 외곽선으로 읽힌다(Style.outline).
##
## 2026-12-03 HUD 시안 적용(작업기록/2026-12-03_HUD시안.md): 글은 기호와 한두 단어로, 정보마다 한 곳만.
##   왼쪽 위    경기 전 라운지에서만 이름 목록(ui/match_roster.gd) + 그 아래 "준비 시간" 안내.
##              경기 중에는 비운다(2026-12-04 — 차례는 벽 점수판 전광판 테두리 · 다트머신 표시창이 알려 준다)
##   오른쪽 위  방 정보(라운지만) + 초대 코드 복사 · 경기 중엔 효과 아이콘 칸(ui/effect_icons.gd), 그 아래 킬로그(ui/kill_feed.gd)
##   오른쪽     남이 카드를 쓴 순간 카드 알림(ui/card_alert.gd) — 팝업으로 떴다가 2초 뒤 효과 칸으로 작아지며 들어간다
##   과녁 아래  카드가 점수를 바꾼 한 발의 계산 줄 "20 ×2 +10 = 50"(ui/dart_formula.gd)
##   가운데     조준점 + 충전 막대(다트·소품 던지기)
##   아래 가운데 키 안내 칩(키캡 + 할 일), 대기실이면 준비 현황(✓ 이름). 경기 중 카드 안내는 처음 몇 번만
##   가운데 위  라운드 점 + 남은 초(내 차례 = 크게) · 단계가 바뀌면 가운데 판 — ui/round_banner.gd
##   오른쪽 아래 꺼내 든 카드 설명판(이름 · 한 줄 · [단위] 대상 [● 이름] ··· [좌클릭]) — 글은 해요체(2026-12-03 사용자 결정)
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
const MatchCards = preload("res://game/match/match_cards.gd")
## 위 가운데 라운드 점·남은 시간(2026-12-03 HUD 시안).
const RoundBanner = preload("res://ui/round_banner.gd")
const SectorPicker = preload("res://ui/sector_picker.gd")
## 값 고르기 두 칸(정밀 조정·홀짝, 2026-11-28) — 화면 아래 가운데.
const ChoicePicker = preload("res://ui/choice_picker.gd")
const BoardChaos = preload("res://game/board/board_chaos.gd")
## 효과 아이콘 칸 · 남이 쓴 카드 알림 · 경기 중 이름 목록(2026-12-03 HUD 시안).
const EffectIcons = preload("res://ui/effect_icons.gd")
const CardAlert = preload("res://ui/card_alert.gd")
const DartFormula = preload("res://ui/dart_formula.gd")
const MatchRoster = preload("res://ui/match_roster.gd")
const TurnHud = preload("res://ui/turn_hud.gd")
const HandFan = preload("res://game/card_round/cards/hand_fan.gd")
const CardAim = preload("res://ui/card_aim.gd")
## 조준점 아래 "좌클릭 → 민수 · 우클릭 → 나" 줄의 자리: 화면 가운데에서 아래로(px).
const AIM_LABEL_BELOW: float = 56.0
## 경기 중 카드 고르기 키 안내를 보여 줄 횟수(카드를 꺼내 들 때마다 하나씩 준다).
const CARD_HINT_TIMES: int = 3
## 카드 설명판: 화면 오른쪽·아래와의 거리 · 너비.
const CARD_PANEL_RIGHT: float = 30.0
const CARD_PANEL_BOTTOM: float = 80.0
const CARD_PANEL_WIDTH: float = 490.0
## 첫 판 안내(좌클릭 = 다트 / 카드)를 붙이는 라운드 수(_prompt_for).
const FIRST_GUIDE_ROUNDS: int = 1
## 대상 칩 안 자리 기호: 칩 왼쪽 끝에서 기호 가운데까지(px) · 반지름.
const TARGET_BADGE_LEFT: float = 20.0
const TARGET_BADGE_RADIUS: float = 10.0
## 다음 한 발 효과 아이콘이 쓰일 때 날아갈 자리: 과녁 가운데에서 오른쪽으로 과녁 반지름의 몇 배인가.
const FLIGHT_BOARD_GAP: float = 1.6
## 계산 줄 자리: 과녁 가운데에서 아래로 과녁 반지름의 몇 배인가. 과녁이 안 보이면 화면 비율 FORMULA_FALLBACK.
const FORMULA_BOARD_GAP: float = 1.25
const FORMULA_FALLBACK := Vector2(0.5, 0.64)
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
## 라운지에서 이름 목록과 그 아래 "준비 시간" 안내 사이(px).
const LEFT_GAP: float = 14.0
## 조준 집중(2026-11-28 사용자 요청 "Contextual UI"). 충전 중 주변 HUD 의 불투명도 · 옅어지는/돌아오는 시간 ·
## 가장자리 어둡기(0~1). 카드를 고를 때는 모두 그대로 보이고, 좌클릭을 꾹 누르는 동안만 옅어진다.
## 0.14 = 거의 안 보이지만 "있다"는 것은 알 정도(완전히 지우면 손을 뗐을 때 튀어나와 보인다).
const FOCUS_ALPHA: float = 0.14
const FOCUS_IN_SECONDS: float = 0.18
const FOCUS_OUT_SECONDS: float = 0.35
const FOCUS_VIGNETTE: float = 0.5

var game: GameView
var _root: Control
## 왼쪽 위 단계 안내 줄(라운지 "준비 시간"). 라운지에서는 이름 목록 바로 아래로 내린다.
var _left_column: VBoxContainer
var _phase_title: Label
var _phase_detail: Label
var _roster: MatchRoster
## [2026-12-17 고친 뒤] 경기 중 점수 목록 · 차례 알림 · 카드 날리기(ui/turn_hud.gd).
var _turns: TurnHud
var _effect_icons: EffectIcons
var _alert: CardAlert
var _formula: DartFormula
## 남은 카드 안내 횟수 · 지난 프레임에 카드를 꺼내 들고 있었나.
var _card_hints_left: int = CARD_HINT_TIMES
var _was_holding: bool = false
var _drowsy_hint: Label
var _timer_bar: ProgressBar
var _banner: RoundBanner
var _room: Label
var _copy: Button
var _feed: KillFeed
var _prompt_box: HBoxContainer
var _prompt_key: String = ""
## 키 안내가 보는 "지금 바라보는 물건" — 후보 수십 개를 재므로 초당 30번이면 충분하다(집기 판정은 누를 때 방장이 다시 잰다).
const LOOK_SECONDS: float = 1.0 / 30.0
var _looked: Dictionary = {}
var _look_at_time: float = -1.0
var _ready_box: HBoxContainer
var _ready_key: String = ""
var _phase_panel: PanelContainer
var _card_panel: PanelContainer
var _card_name: Label
var _card_line: Label
var _choice_label: Label
var _card_unit: Control
var _card_unit_timing: int = -1
var _card_target: Label
## 대상 칩 앞에 그릴 자리 기호(이름 목록과 같은 ●▲■◆). -1 = 모두·조준·없음(기호 없음).
var _card_target_seat: int = -1
var _card_use: Label
const Reticle = preload("res://ui/aim_reticle.gd")
var _reticle: Reticle
var _charge: ProgressBar
var _result: PanelContainer
var _result_rows: VBoxContainer
## 결과 패널의 토큰 줄(2026-11-23).
var _result_tokens: Label
var _result_buttons: HBoxContainer
## 결과판 아래 한 줄(손님 = 기다리는 중 · 방장 = 나가면 어떻게 되는지)과 단추들. 방장은 나가기를 누르면 한 번 더 묻는다.
var _result_note: Label
var _result_again: Button
var _result_leave: Button
var _result_cancel: Button
var _leave_asked: bool = false
var _result_key: String = ""
var _overlay: Control
var _time: float = 0.0
## 조준 집중 정도(0 = 평소, 1 = 충전 중). 손 부채(game.gd)도 이 값을 읽어 아래로 비켜 준다.
var _focus: float = 0.0
var _vignette: TextureRect
## 마지막으로 들었던 카드 번호 — Q · 휠로 다시 들 때 이 카드부터(2026-12-19).
var _last_slot: int = 0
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
## 클릭으로 팝업을 부른 구역 카드(-1 = 안 부름). 2026-11-26: 넘기다 구역 카드에 닿을 때마다 팝업이 떠서 불편하다
## → 꺼내 들기만 해서는 안 뜨고, 쓰려고 클릭해야 뜬다.
var _picker_request: int = -1
## 칸을 사람이 직접 고른(Z·X 또는 팝업) 구역 카드. 규칙은 꺼내 드는 순간 무작위 칸을 기본값으로 넣으므로
## (round_rules.lift) 값만 보고는 "아직 안 골랐다"를 알 수 없어 따로 기억한다.
var _sector_confirmed: int = -1
## 팝업에서 칸을 고른 카드와 그 칸. 고른 칸이 상태로 돌아오면(손님은 한 박자 늦다) 그 카드를 바로 쓴다.
var _use_after_pick: int = -1
var _use_after_sector: int = -1
## 칸을 고른 뒤 카드가 날아갈 사람(peer ID) — 클릭하던 순간에 겨눈 사람(우클릭이면 나).
var _use_after_target: int = 0
## 값 고르기 두 칸(정밀 조정 +5/−5 · 홀짝 홀/짝).
var _choice_picker: ChoicePicker
## 겨눈 사람 고르기와 금색 표시(2026-12-19). HUD 배율이 걸리지 않게 _root 바깥, 맨 아래에 둔다.
var _aim: CardAim
var _aim_label: Label
var _aim_note: Label
## 구역 카드를 든 동안 조준점이 가리키는 과녁 칸(0~19, -1 = 과녁 칸이 아님). 2026-11-28 사용자 요청
## "구역 고르는 HUD 가 불편하다" → 과녁의 칸을 조준하면 그 칸이 파랗게 켜지고 클릭으로 바로 쓴다(판 팝업 없이).
var aim_sector: int = -1


func _ready() -> void:
	layer = 10
	_aim = CardAim.new()
	_aim.name = "CardAim"
	_aim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_aim)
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
	_roster = MatchRoster.new()
	_roster.name = "MatchRoster"
	_roster.position = Vector2(22, 22)
	_root.add_child(_roster)
	_turns = TurnHud.new()
	_turns.name = "TurnHud"
	_turns.game = game
	_root.add_child(_turns)
	_build_room_corner()
	_build_bottom()
	_build_turn_popup()
	_build_picker()
	_choice_picker = ChoicePicker.new()
	_choice_picker.name = "ChoicePicker"
	_choice_picker.visible = false
	_root.add_child(_choice_picker)
	_build_result()


# ─────────────────────────────── 만들기 ───────────────────────────────

## 왼쪽 위 단계 안내(라운지 "준비 시간"). 바탕 없음. 예전 점수판(ui/score_list.gd)은 2026-12-03 부터 이름 목록(_roster)이 대신한다.
func _build_scoreboard() -> void:
	var column := VBoxContainer.new()
	column.position = Vector2(EDGE, TOP)
	column.add_theme_constant_override("separation", 10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(column)
	_left_column = column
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


## 오른쪽 위: 방 이름·접속 방식(라운지만) → 초대 코드 복사 버튼(방장·라운지만) · 경기 중 효과 칸 → 킬로그(ui/kill_feed.gd).
func _build_room_corner() -> void:
	_room = Style.hud_label(_root, "", 17, Style.CREAM)
	_room.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_room.size = Vector2(440, 0)
	_copy = Style.secondary(_root, "초대 코드 복사", func() -> void:
		DisplayServer.clipboard_set(game.session.invitation())
		_copy.text = "복사했어요 ✓")
	_copy.icon = null
	_copy.custom_minimum_size = Vector2(210, 48)
	_effect_icons = EffectIcons.new()
	_effect_icons.name = "EffectIcons"
	_effect_icons.visible = false
	_root.add_child(_effect_icons)
	_alert = CardAlert.new()
	_alert.name = "CardAlert"
	_alert.find_slot = _effect_icons.rect_for
	_alert.landed = _effect_icons.release
	_root.add_child(_alert)
	_formula = DartFormula.new()
	_formula.name = "DartFormula"
	_root.add_child(_formula)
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
	_aim_label = Style.hud_label(_root, "", 22, Style.CREAM)
	_aim_note = Style.hud_label(_root, "", 18, Style.GOLD)
	for line: Label in [_aim_label, _aim_note]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_theme_constant_override("outline_size", 10)
		line.visible = false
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


## 오른쪽 아래 카드 설명판(2026-12-03 HUD 시안): 이름 · 한 줄 효과 · [단위 기호] 대상 [● 이름] ··· [좌클릭].
## 대상 칩 색: 금색 = 지금 빛나는 사람 · 과녁 · 크림 = 아직 안 겨눔 · 모두.
func _build_card_panel() -> void:
	_card_panel = PanelContainer.new()
	_card_panel.add_theme_stylebox_override("panel", Style.flat(EffectIcons.PLATE, Color(0, 0, 0, 0), 0, 16, 26, 18))
	_card_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_panel.custom_minimum_size = Vector2(CARD_PANEL_WIDTH, 0)
	_card_panel.visible = false
	_root.add_child(_card_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_panel.add_child(column)
	_card_name = Style.heading(column, "", 34, Style.CREAM)
	_card_line = Style.hud_label(column, "", 24, EffectIcons.SOFT)
	_choice_label = Style.hud_label(column, "", 18, Style.GOLD)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 10)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(chips)
	_card_unit = Control.new()
	_card_unit.custom_minimum_size = Vector2(30, 30)
	_card_unit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_unit.draw.connect(func() -> void: CardAlert.draw_unit(_card_unit, _card_unit.size * 0.5, _card_unit_timing, EffectIcons.SOFT))
	chips.add_child(_card_unit)
	# "대상" 글자(작고 흐리게) + 칩[자리 기호 · 이름] — 2026-12-03 사용자 결정: 화살표("→ 이름")보다 "대상"이 한눈에 읽힌다.
	Style.hud_label(chips, "대상", 16, Color(EffectIcons.SOFT, 0.75))
	_card_target = Style.hud_label(chips, "", 22, Style.CREAM)
	_card_target.draw.connect(func() -> void:
		if _card_target_seat >= 0:
			EffectIcons.draw_seat_badge(_card_target, Vector2(TARGET_BADGE_LEFT, _card_target.size.y * 0.5), _card_target_seat, TARGET_BADGE_RADIUS))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips.add_child(spacer)
	_card_use = _key_cap(chips, "좌클릭")


## 크림색 키캡 하나(설명판의 [좌클릭]).
static func _key_cap(parent: Node, key: String) -> Label:
	var cap := Style.label(parent, key, 17, Style.INK)
	cap.add_theme_stylebox_override("normal", Style.card(Style.CREAM, Style.INK, Vector2(0, 2), 0, 7, 9))
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.custom_minimum_size = Vector2(34, 0)
	return cap


## 구역 고르기 팝업(2026-11-24 사용자 요청). 구역을 고르는 카드를 꺼내 들고 클릭하면 다트판을 띄운다(2026-11-26).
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


## 클릭으로 부른 구역 카드를 들고 있는 동안 팝업을 띄우고, 아니면 닫는다.
## 팝업에서 고른 값이 상태로 돌아오면 그 카드를 바로 쓴다(클릭 → 칸 고르기 → 끝).
func _update_picker(me: MatchPlayer) -> void:
	if me == null or me.pending_card != _sector_confirmed:
		_sector_confirmed = -1
	# [2026-12-24] 카드를 안 들었으면(둘 다 −1) 여기서 멈춘다. 예전엔 아래로 내려가 손님이 "카드 쓰기" 요청을 매 프레임 방장에게 보냈다.
	if me == null or _use_after_pick < 0 or me.pending_card != _use_after_pick:
		_use_after_pick = -1
	elif int(me.card_effects.get("choice", -1)) == _use_after_sector:
		_use_after_pick = -1
		_send_use(me, _use_after_target)
	var wants: int = -1
	if me != null and me.pending_card >= 0 and me.pending_card == _picker_request and _picks_sector(me.pending_card):
		wants = me.pending_card
	if wants < 0:
		# 카드를 넘기거나 내렸다 → 다음에 클릭하면 또 띄운다.
		_picker_request = -1
		_picker_done = -1
		_close_picker()
		return
	if not SectorPicker.should_open(wants, _picker_card, _picker_done):
		return
	_picker_card = wants
	var card: Dictionary = Catalog.card(wants)
	var active: MatchPlayer = game.controller.state.active_player()
	var board: Array[int] = active.layout.numbers if active != null else BoardLayout.DEFAULT_NUMBERS
	var hint: String = "왼쪽 버튼으로 칸 선택 · 오른쪽 버튼으로 닫기 · Z · X 로도 고를 수 있어요"
	# 팝업은 아직 직접 고르지 않았을 때만 뜬다 → 규칙이 넣어 둔 무작위 기본 칸은 표시하지 않는다.
	_picker.chosen = -1
	_picker.show_board(board, "%s · 구역을 고르세요" % str(card.name), hint)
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


## 다트판 팝업으로 칸을 고르는 카드인가(봉쇄 구역·더블 오어 낫싱).
func _picks_sector(card_type: int) -> bool:
	return str(Catalog.card(card_type).get("choice", "")) == "sector"


## 꺼내 든 구역 카드의 칸을 아직 직접 고르지 않았다 → 클릭이 '쓰기' 대신 '구역 고르기'다.
func _needs_sector_pick(me: MatchPlayer) -> bool:
	return me.pending_card >= 0 and _picks_sector(me.pending_card) and me.pending_card != _sector_confirmed


## 구역 카드를 든 동안 조준점(화면 가운데)이 가리키는 과녁 칸(0~19). 숫자 띠까지 칸으로 본다 — 적힌 숫자를 겨눠도 된다.
## 회전·분리·이동 중이면 지금 보이는 모양을 되돌려 원래 칸을 찾는다(점수 판정과 같은 BoardChaos.locate). 가운데 불·과녁 밖 = -1.
func _aimed_sector(me: MatchPlayer) -> int:
	if me.pending_card < 0 or not _picks_sector(me.pending_card) or _picker.visible: return -1
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or game.throw_input == null: return -1
	var aim: Vector2 = game.throw_input.aim_at(game.throw_input.aim_screen())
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
	_result_note = Style.label(column, "", 20, Style.CREAM)
	_result_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_buttons = HBoxContainer.new()
	_result_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_result_buttons.add_theme_constant_override("separation", 14)
	column.add_child(_result_buttons)
	_result_again = Style.button(_result_buttons, "한 판 더  →", func() -> void: game.controller.restart())
	_result_leave = Style.secondary(_result_buttons, "방 나가기", _leave_from_result)
	_result_cancel = Style.secondary(_result_buttons, "취소", func() -> void: _leave_asked = false)


## 결과판의 나가기. 방장이 나가면 방이 닫혀 모두 튕기므로 다른 사람이 있을 때는 한 번 묻고 나간다(2026-12-24).
func _leave_from_result() -> void:
	if _closes_room() and not _leave_asked:
		_leave_asked = true
		return
	game.session.leave_room()


## 지금 나가면 다른 사람까지 모두 나가게 되는가(내가 방을 연 컴퓨터이고 나 말고 사람이 더 있다).
func _closes_room() -> bool:
	return game.session.is_host() and game.session.human_count() > 1


func _update_result_buttons(finished: bool) -> void:
	var host: bool = game.session.is_room_host()
	# 결과판을 벗어났거나 그사이 손님이 모두 나갔으면 묻던 것을 거둔다.
	_leave_asked = _leave_asked and finished and _closes_room()
	_result_again.visible = host and not _leave_asked
	_result_cancel.visible = _leave_asked
	_result_leave.text = "나가기" if _leave_asked else "방 나가기"
	_result_note.visible = _leave_asked or not host
	_result_note.text = "나가면 방이 닫히고 모두 나가게 돼요" if _leave_asked else "방장이 다음 판을 고르는 중이에요"


# ─────────────────────────────── 매 프레임 ───────────────────────────────

func _process(delta: float) -> void:
	if game == null or game.session == null: return
	# 마무리 무대(벌칙 · 축하)가 도는 동안에는 무대 글자만 보인다.
	_root.visible = game.controller.state.phase != MatchState.Phase.FINALE
	if not _root.visible: return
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
	_update_phase(state, room, waiting, finished, delta)
	_banner.size = Vector2(width, height)
	# 이름 목록은 경기 전 라운지에서만(2026-12-03 사용자: "엔터 치기 전 왼쪽 위가 옛날 버전"). 라운지에는 던지는 사람이 없다.
	# [2026-12-04 사용자 요청 ④] "경기 중 왼쪽 위 목록은 필요 없다 — 다트머신 위 이름 · 벽 점수판 · 목록까지 세 번 알려 준다."
	#   → 경기 중에는 숨긴다. 누구 차례인지는 벽 점수판의 전광판 테두리(game/table/score_wall.gd)와 다트머신 표시창이 맡는다.
	_roster.visible = waiting and not finished
	if _roster.visible:
		_roster.show_players(state.players, null if waiting else state.active_player(), game.controller.local_peer_id)
	_left_column.position.y = _roster.position.y + _roster.size.y + LEFT_GAP if waiting else TOP
	_turns.game = game
	# 위 라운드 표시 아래 끝: "2 라운드" 단계 판이 떠 있으면 그 아래, 아니면 내 차례 큰 초 칸 아래(남의 차례에도 같은 자리 — 위치가 흔들리지 않게).
	var top_clear: float = RoundBanner.PHASE_TOP + RoundBanner.PHASE_SIZE.y if _banner.phase_showing() else RoundBanner.BIG_TOP + RoundBanner.BIG_SIZE.y
	_turns.refresh(state, game.controller.local_peer_id, Vector2(width, height), ratio, not waiting and not finished, delta, top_clear)
	_update_turn_popup(state, width, height, delta)
	_update_picker(state.find_player(game.controller.local_peer_id))
	# 오른쪽 위: 방 정보 → 초대 버튼 → 킬로그.
	# 셋째 줄 = 승리 조건(2026-12-09 사용자 "방에 들어가서도 어떤 승리 조건인지 모른다").
	_room.text = "%s\n%s  ·  %s  ·  %d/%d명\n승리 조건  ·  %s" % [room.settings.room_name, "초대 전용" if room.settings.private_room else "공개 접속",
		"암호 있음" if room.has_password else "암호 없음", room.players.size(), room.settings.capacity, room.settings.win_summary()]
	_room.position = Vector2(width - EDGE - _room.size.x, TOP)
	_copy.visible = waiting and game.session.is_room_host() and not room.settings.solo
	_copy.position = Vector2(width - EDGE - _copy.size.x, TOP + _room.size.y + 10)
	_feed.show_feed(state.feed, delta)
	_feed.position = Vector2(width - EDGE - _feed.size.x, TOP + _room.size.y + (72 if _copy.visible else 14))
	_update_cards(state, waiting, finished)
	var holder: MatchPlayer = state.find_player(game.controller.local_peer_id)
	_aim.game = game
	_aim.refresh(holder.pending_card if _card_panel.visible else -1, delta)
	_update_aim_label(state, holder, width, height)
	# 라운드와 남은 시간은 위 배너 한 곳에 둔다.
	_phase_title.visible = waiting
	_phase_detail.visible = waiting
	_phase_panel.visible = waiting
	_room.visible = waiting
	# 충전 중에도 킬로그를 숨기지 않고 옅게만 한다(예전엔 눌렀다 떼면 통째로 껐다 켜져 깜빡였다) — _update_focus.
	# 정전 동안에는 누가 누구인지 모르게 이름이 나오는 킬로그를 감춘다(2026-12-20, 이름표 · 겨눈 사람 이름과 같은 규칙).
	_feed.visible = not finished and not game.lights_out
	if not waiting: _feed.position.y = TOP
	# 오른쪽 위는 위에서부터 효과 아이콘 칸 → 킬로그 순서다. 효과 칸이 자리를 먼저 잡는다.
	_update_card_effects(state, extent, ratio, width, waiting or finished, delta)
	if _effect_icons.visible:
		_feed.position.y = maxf(_feed.position.y, _effect_icons.bottom() + 12)
	_card_panel.size = Vector2(CARD_PANEL_WIDTH, 0)
	_card_panel.position = Vector2(width - CARD_PANEL_RIGHT - _card_panel.size.x, height - CARD_PANEL_BOTTOM - _card_panel.size.y)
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
	_update_result_buttons(finished)
	# 충전 막대: 조준점 바로 아래.
	var charge: float = -1.0
	if game.throw_input.charging: charge = game.throw_input.timing
	elif game.has_method("prop_charge") and game.prop_charge() >= 0.0: charge = game.prop_charge()
	_reticle.refresh(charge)
	_reticle.visible = not finished
	# [2026-12-18 에임 흔들림] 누르고 있는 동안 조준점이 실제로 겨누는 자리(DartThrowController.aim_screen)로 떠다닌다. 수전증 카드가 걸리면 늘 떨린다.
	# 충전 막대는 화면 가운데 그대로 둔다(같이 흔들리면 막대 읽기가 어렵다).
	var reticle_at: Vector2 = (Vector2(width, height) - _reticle.size) * 0.5 + game.throw_input.sway_offset() / ratio + game.throw_input.jitter * height
	if _reticle.position != reticle_at:
		_reticle.position = reticle_at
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


## 조준 집중: 주변 HUD(오른쪽 카드 알림 포함 · 2026-12-03)를 옅게, 가장자리를 어둡게. 조준점·충전 막대·졸림 경고(조준점 바로 아래)는 그대로 둔다.
## 차례 알림 팝업은 자기 나타남·사라짐 알파 위에 곱한다(_update_turn_popup 이 매 프레임 새로 정한다).
func _update_focus() -> void:
	var fade: float = lerpf(1.0, FOCUS_ALPHA, smoothstep(0.0, 1.0, _focus))
	for item: CanvasItem in [_banner, _feed, _effect_icons, _alert, _formula, _roster, _phase_panel, _prompt_box, _card_panel, _hint_toast]:
		item.modulate.a = fade
	_turn_popup.modulate.a *= fade
	_vignette.visible = _focus > 0.0
	_vignette.modulate.a = smoothstep(0.0, 1.0, _focus) * FOCUS_VIGNETTE


## 오른쪽 위 효과 아이콘 칸 + 화면 오른쪽 카드 알림(2026-12-03 HUD 시안). 남이 쓴 카드의 아이콘은 알림이 접혀 들어올 때 보인다.
## extent = 화면 픽셀 크기, ratio = HUD 배율(_root.scale). 과녁 자리는 픽셀로 재서 HUD 좌표로 나눈다.
func _update_card_effects(state: MatchState, extent: Vector2, ratio: float, width: float, hidden: bool, delta: float) -> void:
	_effect_icons.visible = not hidden
	_alert.visible = not hidden
	_formula.visible = not hidden
	if hidden:
		return
	var me: int = game.controller.local_peer_id
	var side: Vector2 = _flight_target(extent) / ratio
	_effect_icons.right = width - 22.0
	_effect_icons.top = 22.0
	_effect_icons.flight_target = side
	_effect_icons.show_effects(state, me, game.controller.config.darts_per_turn, CardAlert.total_seconds(), delta)
	_alert.watch(state.players, me, delta)
	_formula.anchor = _below_board(extent) / ratio
	_formula.watch(state.match_id, state.last_hit, delta)


## 내가 방금 쓴 카드가 날아갈 자리(화면 픽셀) — 오른쪽 위 효과 칸에 새로 생길 아이콘의 동그라미.
## 1인칭 손패의 그 카드가 여기로 날아가 작아진다(GameView._sync_hand_fan) — 쓴 카드가 한 장만 보이게(2026-12-03).
func card_landing() -> Rect2:
	var ratio: float = Preferences.ui_scale
	var spot: Rect2 = _effect_icons.landing_rect()
	return Rect2(spot.position * ratio, spot.size * ratio)


## 다음 한 발 효과 아이콘이 쓰일 때 날아갈 자리(화면 픽셀): 보이는 과녁의 오른쪽 옆. 과녁이 화면 밖·뒤에 있으면 조준점 오른쪽 위.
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


## 계산 줄 자리(화면 픽셀): 보이는 과녁의 아래. 과녁이 화면 밖·뒤에 있으면 화면 가운데 아래쪽.
func _below_board(extent: Vector2) -> Vector2:
	var fallback: Vector2 = extent * FORMULA_FALLBACK
	var camera: Camera3D = game.camera
	if camera == null:
		return fallback
	var below: Vector3 = TableView.BOARD_CENTER - camera.global_basis.y * BoardLayout.RADIUS * TableView.BOARD_SCALE * FORMULA_BOARD_GAP
	if camera.is_position_behind(below):
		return fallback
	var point: Vector2 = camera.unproject_position(below)
	return point if Rect2(Vector2.ZERO, extent).grow(-FLIGHT_MARGIN).has_point(point) else fallback


## 점수판은 라운지에서만 화면에 띄운다. 경기 중에는 과녁 벽의 사람별 점수판(game/table/score_wall.gd)이 맡는다
## [2026-11-27 사용자 요청 "점수를 따로 UI 로 표시하지 말고 맵에 점수판을 만든다"].
func _update_phase(state: MatchState, room: RoomState, waiting: bool, finished: bool, delta: float) -> void:
	var seconds: float = game.controller.remaining_seconds()
	var limit: float = 1.0
	# 남은 초·막대는 위 가운데 라운드 표시(_banner)로 옮겼다(2026-10-31 저녁). 왼쪽 단계 카드는 설명만 한다.
	_timer_bar.visible = false
	var phase: String = "카드 나눠 주기" if state.round_number <= 1 else "카드 충전"
	var big: bool = false
	# 설명 줄은 340px 칸에 들어가도록 뜻이 끊기는 곳에서 직접 줄을 바꾼다(2026-10-31).
	# 자동 줄바꿈만 두면 한글이 글자 사이에서 끊겨 "써\n요." "사\n람에게" 처럼 보였다.
	if game.controller.card_test_active:
		_phase_title.text = "카드 조합 테스트"
		_phase_detail.text = "%d발 남음 · Esc에서 조합 변경" % state.darts_left
		if state.phase in [MatchState.Phase.SETTLING, MatchState.Phase.FINISHED]:
			_phase_detail.text = "%s\nEsc에서 다시 시작" % str(state.last_hit.get("reason", "테스트 턴 종료"))
		if game.controller.notice.begins_with("적용 실패"):
			_phase_detail.text += "\n" + game.controller.notice
		phase = "카드 조합 테스트"
		big = true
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
	elif state.phase == MatchState.Phase.TABLE:
		_phase_title.text = "테이블 집합!"
		_phase_detail.text = "모두 앉으면 카드를 나눠요.\n늦으면 슬로우!"
		limit = game.controller.config.table_seconds
		phase = "테이블 집합"
	else:
		var active: MatchPlayer = state.active_player()
		_phase_title.text = "%s의 다트" % (active.display_name if active != null else "대기")
		_phase_detail.text = "%d발 남음 · 누구나 카드 사용\n겨눈 사람에게 · 우클릭은 나에게" % state.darts_left
		limit = game.controller.config.turn_seconds
		phase = "다트 라운드"
		# 차례·남은 다트는 머신 LED·다트 창이 보여 준다(2026-12-03 HUD 시안 "정보마다 한 곳만"). 내 차례면 남은 초만 크게.
		big = active != null and active.peer_id == game.controller.local_peer_id
	_banner.visible = not waiting and not finished
	if _banner.visible:
		_banner.ask = "자리에 앉으세요" if state.phase == MatchState.Phase.TABLE and not game.is_seated(game.controller.local_peer_id) else ""
		_banner.show_state(state.round_number, 1 if game.controller.card_test_active else game.controller.config.rounds, phase, seconds, limit, big, delta)


func _update_cards(state: MatchState, waiting: bool, finished: bool) -> void:
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	var holding: bool = me != null and me.pending_card >= 0
	if holding: _last_slot = me.pending_slot
	if holding and not _was_holding:
		_card_hints_left = maxi(0, _card_hints_left - 1)
	_was_holding = holding
	_card_panel.visible = false
	_choice_picker.visible = false
	aim_sector = -1
	if waiting or finished or me == null or not _card_phase(state): return
	aim_sector = _aimed_sector(me)
	if me.pending_card >= 0:
		# 카드를 꺼내 들면 오른쪽 아래 설명판이 이름·대상을 다 보여 준다.
		_show_card_panel(me)


## 조준점 아래 한 줄: 지금 클릭하면 카드가 어디로 가는가. 둘째 줄 = 언제 켜지는가 · 못 쓰는 이유(빨강).
func _update_aim_label(state: MatchState, me: MatchPlayer, width: float, height: float) -> void:
	_aim_label.visible = _card_panel.visible and not _picker.visible
	_aim_note.visible = _aim_label.visible
	if not _aim_label.visible: return
	var target: int = _click_target(me, false)
	_aim_label.text = _aim_text(state, me, target)
	# 겨눈 사람이 없으면 우클릭(나)이 언제 켜지는지 알려 준다.
	var told: int = target if target != 0 or Catalog.reach(me.pending_card) == Catalog.Reach.OTHERS else me.peer_id
	var blocked: String = _blocked_card_reason(me, told) if told != 0 else ""
	var note: String = "" if game.lights_out and told != me.peer_id else start_note(state, me.pending_card, told, me.peer_id)
	_aim_note.text = blocked.get_slice(" · 다른 카드", 0) if not blocked.is_empty() else note
	_aim_note.add_theme_color_override("font_color", Style.GOLD if blocked.is_empty() else Style.PINK)
	for line: Label in [_aim_label, _aim_note]:
		line.size = Vector2.ZERO
		line.position = Vector2((width - line.get_combined_minimum_size().x) * 0.5, height * 0.5 + AIM_LABEL_BELOW + (30.0 if line == _aim_note else 0.0))


func _aim_text(state: MatchState, me: MatchPlayer, target: int) -> String:
	match Catalog.reach(me.pending_card):
		Catalog.Reach.NONE: return "클릭 → 심기" if _plants_mine(me) else "클릭 → 쓰기"
		Catalog.Reach.BOARD:
			if not _picks_sector(me.pending_card): return "클릭 → 과녁"
			return "클릭 → %d번 칸" % _board_numbers()[aim_sector] if aim_sector >= 0 else "클릭 → 구역 고르기"
	var aimed: MatchPlayer = state.find_player(target)
	var left: String = "좌클릭 → %s" % _shown_name(aimed) if aimed != null else "사람을 겨누고 좌클릭"
	# 소품을 들고 있으면 우클릭은 소품 던지기다.
	var throwing_prop: bool = game.lounge != null and game.lounge.held(me.peer_id) >= 0
	if Catalog.reach(me.pending_card) == Catalog.Reach.OTHERS or throwing_prop: return left
	return left + "  ·  우클릭 → 나"


## 겨눈 사람의 이름. 정전 동안에는 윤곽만 보이고 누구인지는 몰라야 하므로 이름 대신 "누군가" 로 적는다(GameView.lights_out).
func _shown_name(who: MatchPlayer) -> String:
	return "누군가" if game.lights_out else who.display_name


## 이 카드를 target 에게 쓰면 언제 켜지는가. 바로 끝나는 카드 · 라운드 카드 · 과녁 카드는 빈 글자(늘 바로다).
static func start_note(state: MatchState, type: int, target: int, me: int) -> String:
	var who: MatchPlayer = state.find_player(target)
	var waits: bool = int(Catalog.card(type).timing) in [Catalog.Timing.TURN, Catalog.Timing.NEXT_DART] or str(Catalog.card(type).effect) == "retry"
	if who == null or not waits or Catalog.reach(type) in [Catalog.Reach.BOARD, Catalog.Reach.NONE]: return ""
	var order: int = state.players.find(who)
	if order == state.turn_index: return "지금 바로 시작"
	var name: String = "나" if target == me else who.display_name
	if order < state.turn_index: return "%s 이번 라운드에 이미 던졌어요 · 효과 없음" % ("나는" if target == me else name + " ·")
	return "내 차례에 시작" if target == me else "%s 차례에 시작" % name


## 클릭하면 카드가 날아갈 사람(peer ID, 0 = 아무도 안 겨눔). 과녁 카드 = 지금 던지는 사람, 대상 없는 카드 = 나(방장은 보지 않는다).
func _click_target(me: MatchPlayer, on_self: bool) -> int:
	match Catalog.reach(me.pending_card):
		Catalog.Reach.BOARD: return game.controller.state.active_player().peer_id
		Catalog.Reach.NONE: return me.peer_id
	return me.peer_id if on_self else _aim.target


## 지뢰 심기를 들고 있는가(바라보는 바닥에 심는다 — 심을 자리 표시는 game/match/floor_mines.gd).
func _plants_mine(me: MatchPlayer) -> bool:
	return me.pending_card >= 0 and str(Catalog.card(me.pending_card).effect) == "mine"


## 카드를 쓸 수 있는 때 = 다트 턴(조준·비행). 2026-10-31부터 따로 카드 턴은 없다.
static func _card_phase(state: MatchState) -> bool:
	return state.phase in [MatchState.Phase.AIMING, MatchState.Phase.FLIGHT]


## 꺼내 든 카드가 날아갈 곳(설명판 "대상" 칩).
func _target_label(state: MatchState, me: MatchPlayer) -> String:
	match Catalog.reach(me.pending_card):
		Catalog.Reach.BOARD: return "과녁"
		Catalog.Reach.NONE:
			if _plants_mine(me): return "바닥"
			return "무작위" if str(Catalog.card(me.pending_card).effect) == "random_card" else "모두"
	var who: MatchPlayer = state.find_player(_aim.target)
	return _shown_name(who) if who != null else "겨눈 사람"


func _show_card_panel(me: MatchPlayer) -> void:
	var type: int = me.pending_card
	var state: MatchState = game.controller.state
	_card_panel.visible = true
	_card_name.text = str(Catalog.card(type).name)
	var timing: int = int(Catalog.card(type).timing)
	if timing != _card_unit_timing:
		_card_unit_timing = timing
		_card_unit.queue_redraw()
	_card_unit.visible = timing != Catalog.Timing.INSTANT
	var label: String = _target_label(state, me)
	var who: MatchPlayer = state.find_player(_aim.target)
	var color: Color = Style.GOLD if who != null or Catalog.reach(type) == Catalog.Reach.BOARD else Style.CREAM
	var seat: int = who.seat if who != null and not game.lights_out else -1
	_card_target.text = label
	var chip: StyleBoxFlat = Style.flat(Color(color, 0.24), color, 2, 15, 12, 2)
	if seat >= 0: chip.content_margin_left = TARGET_BADGE_LEFT + TARGET_BADGE_RADIUS + 8.0
	_card_target.add_theme_stylebox_override("normal", chip)
	if seat != _card_target_seat:
		_card_target_seat = seat
		_card_target.queue_redraw()
	_card_line.text = Catalog.short_text(type)
	_choice_label.visible = false
	var choice_kind: String = str(Catalog.card(type).get("choice", ""))
	var choice: int = int(me.card_effects.get("choice", -1))
	if choice_kind in ["adjust", "parity"]:
		# 두 값 카드는 화면 아래 가운데 큰 두 칸(ChoicePicker)이 보여 준다.
		_choice_picker.visible = true
		_choice_picker.show_choice(choice_options(type), choice, "Z · X 로 고르기")
	elif choice_kind == "sector":
		var board: Array[int] = _board_numbers()
		_choice_label.visible = true
		if aim_sector >= 0:
			_choice_label.text = "◎ %d" % board[aim_sector]
		elif me.pending_card == _sector_confirmed and choice >= 0:
			_choice_label.text = "◎ %d" % board[choice]
		else:
			_choice_label.text = "◎ 과녁 칸 조준"


## 든 카드를 target(peer ID)에게 지금 쓸 수 없는 이유(쓸 수 있으면 빈 글자). 방장(MatchCards._use)과 같은 조건이다.
func _blocked_card_reason(me: MatchPlayer, target: int) -> String:
	var state: MatchState = game.controller.state
	if me.pending_card < 0 or state.active_player() == null: return ""
	if str(Catalog.card(me.pending_card).effect) == "retry" and bool(me.card_effects.get("retry_used", false)):
		return "재도전은 경기당 한 번만 쓸 수 있어요"
	if Catalog.card(me.pending_card).has("choice") and int(me.card_effects.get("choice", -1)) < 0: return "Z 또는 X 로 값을 먼저 고르세요"
	var context: String = CardActions.context_problem(me.pending_card, me.peer_id, state, target)
	if not context.is_empty(): return context
	if _plants_mine(me) and game.card_world != null and not game.card_world.mines.has_spot(): return "여기엔 심을 바닥이 없어요"
	var aimed: MatchPlayer = state.find_player(target)
	return MatchCards.duplicate_reason(me.pending_card, aimed.card_effects if aimed != null else {}, me.peer_id)


func _update_prompt() -> void:
	if _time - _look_at_time >= LOOK_SECONDS or _look_at_time < 0.0:
		_look_at_time = _time
		_looked = game.lounge.focus(game.controller.local_peer_id) if game.lounge != null else {}
	var pairs: Array = _prompt_for(_looked)
	var room: RoomState = game.session.room
	if not game.controller.card_test_active and room.phase == RoomState.Phase.LOBBY and game.is_seated(game.controller.local_peer_id):
		# 2026-12-17: 안내 칩은 앞의 두 개만 보인다(아래 slice) → "Space 일어서기" 가 늘 잘렸다(설문). 일어서기를 둘째로 올렸다.
		pairs = [["Enter", "게임 참여"], ["Space", "일어서기"], ["A / D", "훔쳐보기"], ["S", "빙글빙글"], ["T", "감정표현"]] + _voice_keys()
	var stunned: bool = game.lounge != null and game.lounge.is_stunned(game.controller.local_peer_id)
	if stunned:
		pairs = [["✦", "잠깐 어질어질…"]]
	# 벌칙으로 과녁판에 묶인 동안에는 A·D 가 판을 돌리는 방향이다(2026-11-23).
	if game.strapped_id == game.controller.local_peer_id:
		pairs = [["A / D", "판 돌리는 방향 바꾸기"], ["✦", "머리 −%d · 몸통 −%d 토큰" % [PlayerWallet.PUNISH_HEAD, PlayerWallet.PUNISH_BODY]]]
	# 마무리 무대의 마지막 장면이 결과 창 뒤에 남아 있는 동안에는 내 몸으로 할 수 있는 일이 없다.
	if game.finale_stage != null and game.finale_stage.live: pairs = []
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
	var rows: Array[Dictionary] = state.ranking()
	var key := PackedStringArray()
	for row: Dictionary in rows:
		var each: MatchPlayer = row.player
		key.append("%s|%.1f|%d|%d" % [each.display_name, each.score, each.punish_hits, each.punish_tokens])
	key.append("%d|%d" % [PlayerWallet.tokens, game.token_change])
	var joined := ",".join(key)
	if joined == _result_key: return
	_result_key = joined
	for child in _result_rows.get_children():
		child.queue_free()
	for row: Dictionary in rows:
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
	if game.flyers != null and not game.flyers.keys().is_empty():
		return game.flyers.keys()
	# 키 배치(2026-12-19): 카드 = 휠로 꺼내고 좌클릭(겨눈 사람) · 우클릭(나), Q = 카드 ↔ 다트 · 앉으면 A·D 엿보기 · Space 일어서기 · T 감정표현.
	# 카드 칩은 다트 턴(카드를 쓸 수 있을 때)에만 보인다.
	var state: MatchState = game.controller.state
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	# 2026-12-03 HUD 시안: 카드를 든 동안은 조준점 아래 줄(_update_aim_label)이 안내다. 카드 고르기 안내는 처음 몇 번만(CARD_HINT_TIMES).
	var card_keys: Array = []
	if me != null and _card_phase(state) and not me.hand.is_empty() and me.pending_card < 0 and _card_hints_left > 0:
		card_keys = [["휠", "카드 고르기"]]
	# [2026-12-17 고친 뒤 — 첫 판 안내(설문 A·B·D·F 가 처음에 헤맸다)] 첫 FIRST_GUIDE_ROUNDS 라운드 동안
	# 내 차례에 다트를 들고 있으면 좌클릭 = 다트 던지기라고 앞에 붙인다.
	var must_stand: bool = _must_stand(state, me)
	if me != null and _card_phase(state) and me.pending_card >= 0:
		card_keys = [["Q", "다트 들기" if state.active_player() == me else "카드 내리기"]]
	elif me != null and _card_phase(state) and state.round_number <= FIRST_GUIDE_ROUNDS and state.punish_target == 0:
		var throwing: bool = state.active_player() == me and game.controller.disrupt_left() <= 0.0
		# [2026-12-24] 투척선에 서기 전에 누르면 다트만 버린다 → 그 전에는 갈 곳을 먼저 알려 준다.
		if throwing and not must_stand: card_keys = [["좌클릭", "다트 던지기"] if game.can_throw_from(me.peer_id) else ["WASD", "투척선으로 가기"]] + card_keys
	if must_stand: return [["Space", "일어서기"]] + card_keys
	if game.is_seated(game.controller.local_peer_id):
		return card_keys + [["A · D", "옆자리 엿보기"], ["Space", "일어서기"], ["T", "감정표현"]] + _voice_keys()
	# 2026-11-30 사용자 요청: 늘 떠 있으면 시선을 뺏는다 → 내 의자 옆(앉을 수 있을 때)에서만 띄운다.
	# 기계·소품·꾸미기 방은 가까이 가면 위의 focus 안내가 따로 뜬다.
	var interact: Array = [[key, "착석"]] if game.can_sit(game.controller.local_peer_id) else []
	# 빈손으로 사람 앞에 섰을 때만: 좌클릭 = 밀기.
	if not game.throw_input.enabled and game.shove != null and game.shove.aimed() != null:
		return [["좌클릭", "밀기"]] + card_keys + interact
	# 남은 다트는 다트 창이 보여 준다(2026-12-03 HUD 시안) — 던질 수 있을 때는 카드 안내만.
	if game.can_throw_from(game.controller.local_peer_id) and me != null and me.darts > 0:
		return card_keys
	return card_keys + interact


## 내 차례인데 아직 의자에 앉아 있는가 — 앉은 채로는 다트를 못 던지므로 일어서기부터 알려 준다.
func _must_stand(state: MatchState, me: MatchPlayer) -> bool:
	return me != null and state.active_player() == me and state.phase == MatchState.Phase.AIMING and game.is_seated(me.peer_id)


## 음성 채팅 칩(2026-11-01): 눌러서 말하기면 그 키, 말하는 중이면 "말하는 중". 함께하는 사람이 없으면(싱글) 뺀다.
func _voice_keys() -> Array:
	var voice: VoiceChat = game.session.voice if game.session != null else null
	if voice == null or not Preferences.voice_enabled or not voice.has_listeners(): return [["Tab", "플레이어"]]
	if voice.transmitting: return [["●", "말하는 중"], ["Tab", "플레이어"]]
	if Preferences.voice_mode == Preferences.PUSH_TO_TALK:
		return [[Preferences.VOICE_KEY_NAMES[Preferences.VOICE_KEYS.find(Preferences.voice_key)], "말하기"], ["Tab", "플레이어"]]
	return [["Tab", "플레이어"]]


func _unhandled_input(event: InputEvent) -> void:
	# 휠 = 카드 고르기(다트를 들고 있었으면 바로 카드를 든다, 2026-12-19). 다트를 당기는 동안은 잠근다.
	# F5 에서 휠을 쓰는 곳이 여기뿐이라 다른 조작과 부딪히지 않는다.
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var wheel: int = (event as InputEventMouseButton).button_index
		if wheel in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var state_now: MatchState = game.controller.state
			if not _card_phase(state_now) or game.throw_input.charging: return
			var holder: MatchPlayer = state_now.find_player(game.controller.local_peer_id)
			if holder == null: return
			_browse_card(holder, -1 if wheel == MOUSE_BUTTON_WHEEL_UP else 1)
			get_viewport().set_input_as_handled()
			return
	if not event is InputEventKey or not event.pressed or event.echo or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: return
	var state: MatchState = game.controller.state
	if event.keycode == KEY_N:
		toggle_key_hints()
		get_viewport().set_input_as_handled()
		return
	if not _card_phase(state) or game.throw_input.charging: return
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	if me == null: return
	if event.keycode >= KEY_1 and event.keycode <= KEY_7:
		game.controller.request_card("select", event.keycode - KEY_1)
	elif event.keycode >= KEY_KP_1 and event.keycode <= KEY_KP_7:
		game.controller.request_card("select", event.keycode - KEY_KP_1)
	elif event.keycode in [KEY_Z, KEY_X]:
		_cycle_choice(me, -1 if event.keycode == KEY_Z else 1)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_Q:
		_toggle_card(me)
		get_viewport().set_input_as_handled()


## Q = 이전으로 돌아가기: 카드를 들고 있으면 내리고(내 차례면 다트가 다시 올라온다), 아니면 마지막에 든 카드를 다시 든다.
func _toggle_card(me: MatchPlayer) -> void:
	if me.pending_card >= 0:
		game.controller.request_card("lower", 0)
	elif not me.hand.is_empty():
		game.controller.request_card("select", clampi(_last_slot, 0, me.hand.size() - 1))


## 꺼내 든 카드를 쓴다. 좌클릭(on_self = false) = 겨눈 사람에게, 우클릭 = 나에게. 과녁 카드 · 대상 없는 카드는 어느 쪽이든 같다.
## 다트 턴이 아니거나 든 카드가 없으면 false. 못 쓰면 이유를 잠깐 띄우고 카드는 손에 남는다.
func use_lifted_card(on_self: bool = false) -> bool:
	if game == null: return false
	var state: MatchState = game.controller.state
	if not _card_phase(state): return false
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	if me == null or me.pending_card < 0: return false
	var target: int = _click_target(me, on_self)
	var sector_card: bool = _picks_sector(me.pending_card)
	var on_person: bool = Catalog.reach(me.pending_card) == Catalog.Reach.ANYONE
	if target == 0:
		if sector_card and aim_sector >= 0:
			# 사람에게 쓰는 구역 카드(더블 오어 낫싱): 과녁을 겨누고 누르면 칸만 고른다 → 이어서 사람을 겨누고 쓴다.
			game.controller.request_card("choice", aim_sector)
			_sector_confirmed = me.pending_card
			_toast("%d번 칸 · 이제 쓸 사람을 겨누세요" % _board_numbers()[aim_sector])
		else:
			_toast("쓸 사람을 겨누고 누르세요")
		return true
	var blocked: String = _blocked_card_reason(me, target)
	if not blocked.is_empty():
		_toast(blocked)
		return true
	# 구역 카드: 과녁의 칸을 조준하고 있으면 그 칸으로 바로 쓴다(값이 상태로 돌아오면 _update_picker 가 이어서 쓴다).
	var chosen: bool = me.pending_card == _sector_confirmed and (on_person or int(me.card_effects.get("choice", -1)) == aim_sector)
	if sector_card and aim_sector >= 0 and not chosen:
		game.controller.request_card("choice", aim_sector)
		_sector_confirmed = me.pending_card
		_use_after_pick = me.pending_card
		_use_after_sector = aim_sector
		_use_after_target = target
		return true
	# 조준한 칸이 없으면 판 팝업을 띄운다(칸을 고르면 _update_picker 가 이어서 쓴다).
	if _needs_sector_pick(me):
		_picker_request = me.pending_card
		_use_after_target = target
		return true
	_send_use(me, target)
	return true


func _send_use(me: MatchPlayer, target: int) -> void:
	var blocked: String = _blocked_card_reason(me, target)
	if not blocked.is_empty():
		_toast(blocked)
		return
	# 다음에 들 카드가 같은 종류여도 칸은 새로 고른다.
	_sector_confirmed = -1
	game.controller.request_card("use", target)


## 좌클릭 · 우클릭(GameView — 다트를 당길 수 있는 동안은 투척 입력이 먼저 받는다): 든 카드가 있으면 쓴다.
## 좌클릭인데 든 카드가 없으면 "휠로 카드 고르기" 를 잠깐 띄운다. 할 일이 없으면 false.
func click_card(on_self: bool = false) -> bool:
	if game == null: return false
	var state: MatchState = game.controller.state
	if not _card_phase(state): return false
	# 방금 카드를 썼으면 이어진 클릭은 삼킨다(GameView.card_lock).
	if game.card_lock > 0.0: return true
	if use_lifted_card(on_self): return true
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	if not on_self and _must_stand(state, me):
		_toast("Space로 먼저 일어나세요")
		return true
	if on_self or me == null or me.hand.is_empty(): return false
	_toast("휠로 카드 고르기")
	return true


func _toast(text: String) -> void:
	_hint_toast.text = text
	_hint_toast.reset_size()
	_hint_toast_until = _time + HINT_TOAST_SECONDS


## N 키: 키 안내 칩·카드 쓰는 법 한 줄을 숨기거나 다시 보인다(저장 — 다음 판에도 그대로). 잠깐 알림을 띄운다.
func toggle_key_hints() -> void:
	Preferences.show_key_hints = not Preferences.show_key_hints
	Preferences.save()
	_toast("키 안내 보이기 · N 으로 숨기기" if Preferences.show_key_hints else "키 안내 숨김 · N 으로 다시 보기")


## 휠: 손패를 왼쪽(-1)·오른쪽(+1)으로 넘기며 꺼내 든다. 끝에서는 반대쪽 끝으로 돈다. 아무것도 안 들었으면 마지막에 든 카드부터.
func _browse_card(me: MatchPlayer, step: int) -> void:
	if me.hand.is_empty(): return
	var index: int = clampi(_last_slot, 0, me.hand.size() - 1) if me.pending_slot < 0 else posmod(me.pending_slot + step, me.hand.size())
	game.controller.request_card("select", index)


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
	# Z·X 로 직접 골랐으면 클릭은 팝업 없이 바로 쓴다.
	_sector_confirmed = me.pending_card
