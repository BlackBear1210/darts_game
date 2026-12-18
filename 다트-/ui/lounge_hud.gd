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
##   오른쪽 아래 꺼내 든 카드 설명판(이름 · 한 줄 · [단위] 대상 [● 이름] [Tab] ··· [F]) — 글은 해요체(2026-12-03 사용자 결정)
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
const CardGuide = preload("res://ui/card_guide_line.gd")
const CardWorld = preload("res://game/match/card_world.gd")
## [2026-12-18 유도선] 화면 밖 대상 화살촉이 멈추는 가장자리 여백(px, 높이 1080 기준) · 대상 고리 반지름(m) · 고리 점 수 ·
## 선 끝이 가슴에서 비켜나는 몸 반 너비(m). 나(왼쪽 위 점수 줄) 고리는 TurnHud.GUIDE_RADIUS.
const GUIDE_EDGE: float = 48.0
const GUIDE_RING_STANDING: float = 0.42
const GUIDE_RING_SEATED: float = 0.38
const GUIDE_RING_POINTS: int = 36
const GUIDE_BODY_HALF: float = 0.28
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
var _card_tab: Label
var _card_use: Label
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
## 꺼내 든 카드 → 대상 유도선(2026-12-18). HUD 배율이 걸리지 않게 _root 바깥, 맨 아래에 둔다.
var _guide: CardGuide
## 구역 카드를 든 동안 조준점이 가리키는 과녁 칸(0~19, -1 = 과녁 칸이 아님). 2026-11-28 사용자 요청
## "구역 고르는 HUD 가 불편하다" → 과녁의 칸을 조준하면 그 칸이 파랗게 켜지고 F 로 바로 쓴다(판 팝업 없이).
var aim_sector: int = -1


func _ready() -> void:
	layer = 10
	_guide = CardGuide.new()
	_guide.name = "CardGuide"
	_guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_guide)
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


## 오른쪽 아래 카드 설명판(2026-12-03 HUD 시안): 이름 · 한 줄 효과 · [단위 기호] 대상 [● 이름] [Tab] ··· [F].
## 대상 칩 색: 초록 = 나에게 이로움(내가 좋은 카드를 받거나 남이 나쁜 카드를 받음) · 빨강 = 나에게 손해 · 크림 = 모두.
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
	_card_tab = _key_cap(chips, "Tab")
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips.add_child(spacer)
	_card_use = _key_cap(chips, "F")


## 크림색 키캡 하나(설명판의 [Tab] · [F]).
static func _key_cap(parent: Node, key: String) -> Label:
	var cap := Style.label(parent, key, 17, Style.INK)
	cap.add_theme_stylebox_override("normal", Style.card(Style.CREAM, Style.INK, Vector2(0, 2), 0, 7, 9))
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.custom_minimum_size = Vector2(34, 0)
	return cap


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
	_update_guide(state, delta)
	# 라운드와 남은 시간은 위 배너 한 곳에 둔다.
	_phase_title.visible = waiting
	_phase_detail.visible = waiting
	_phase_panel.visible = waiting
	_room.visible = waiting
	# 충전 중에도 킬로그를 숨기지 않고 옅게만 한다(예전엔 눌렀다 떼면 통째로 껐다 켜져 깜빡였다) — _update_focus.
	_feed.visible = not finished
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
	_result_buttons.visible = game.session.is_room_host()
	# 충전 막대: 조준점 바로 아래.
	var charge: float = -1.0
	if game.throw_input.charging: charge = game.throw_input.timing
	elif game.has_method("prop_charge") and game.prop_charge() >= 0.0: charge = game.prop_charge()
	_reticle.refresh(charge)
	_reticle.visible = not finished
	# [2026-12-18 에임 흔들림] 누르고 있는 동안 조준점이 실제로 겨누는 자리(DartThrowController.sway_offset)로 떠다닌다.
	# 충전 막대는 화면 가운데 그대로 둔다(같이 흔들리면 막대 읽기가 어렵다).
	var reticle_at: Vector2 = (Vector2(width, height) - _reticle.size) * 0.5 + game.throw_input.sway_offset() / ratio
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
		_phase_detail.text = "자기 자리로 돌아와 앉으세요.\n늦으면 슬로우!"
		limit = game.controller.config.table_seconds
		phase = "테이블 집합"
	else:
		var active: MatchPlayer = state.active_player()
		_phase_title.text = "%s의 다트" % (active.display_name if active != null else "대기")
		_phase_detail.text = "%d발 남음 · 누구나 카드 사용\n효과는 지금 던지는 사람에게" % state.darts_left
		limit = game.controller.config.turn_seconds
		phase = "다트 라운드"
		# 차례·남은 다트는 머신 LED·다트 창이 보여 준다(2026-12-03 HUD 시안 "정보마다 한 곳만"). 내 차례면 남은 초만 크게.
		big = active != null and active.peer_id == game.controller.local_peer_id
	_banner.visible = not waiting and not finished
	if _banner.visible:
		_banner.show_state(state.round_number, 1 if game.controller.card_test_active else game.controller.config.rounds, phase, seconds, limit, big, delta)


func _update_cards(state: MatchState, waiting: bool, finished: bool) -> void:
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	var holding: bool = me != null and me.pending_card >= 0
	if holding and not _was_holding:
		_card_hints_left = maxi(0, _card_hints_left - 1)
	_was_holding = holding
	_card_panel.visible = false
	_choice_picker.visible = false
	aim_sector = -1
	if waiting or finished or me == null or not _card_phase(state): return
	aim_sector = _aimed_sector(me)
	if me.pending_card >= 0:
		# 카드를 꺼내 들면 오른쪽 아래 설명판이 이름·대상·[F] 를 다 보여 준다 → 아래 키 안내는 숨긴다(겹침 방지).
		_show_card_panel(me)


## [2026-12-18 유도선] 꺼내 든 카드에서 걸릴 사람까지 점선(ui/card_guide_line.gd). 설명판이 떠 있을 때만, 좌클릭 충전 중에는 옅어져 숨는다.
func _update_guide(state: MatchState, delta: float) -> void:
	var quad := PackedVector2Array()
	var targets: Array = []
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	var card: Node3D = game.lifted_card() if _card_panel.visible and me != null and me.pending_card >= 0 else null
	var camera: Camera3D = game.camera
	if card != null and camera != null:
		for corner in card.face_corners():
			quad.append(camera.unproject_position(corner))
		var start: Vector2 = CardGuide.start_point(quad)
		for peer in _guide_peers(state, me):
			var target: Dictionary = _guide_target(peer, me, camera, start)
			if not target.is_empty(): targets.append(target)
	_guide.refresh(quad, targets, 1.0 - _focus, delta)
	var mine: bool = false
	for target: Dictionary in targets:
		if int(target.key) == game.controller.local_peer_id: mine = true
	_turns.show_guide_ring(game.controller.local_peer_id if mine and _focus < 0.5 else 0)


## 유도선이 갈 사람들: 무효 = 없음, 모두 = 나까지 전원, 겨누는 카드 = 지금 조준선에 걸린 사람, 나머지 = 설명판 대상 칩과 같은 사람.
func _guide_peers(state: MatchState, me: MatchPlayer) -> Array[int]:
	var peers: Array[int] = []
	var card: Dictionary = Catalog.card(me.pending_card)
	if str(card.effect) == "nullify":
		return peers
	if int(card.target) == Catalog.Target.ALL:
		for player in state.players: peers.append(player.peer_id)
		return peers
	if bool(card.get("aim", false)):
		var caster: PlayerView = game.actors.get(me.peer_id)
		if caster != null and game.card_world != null:
			var aimed: PlayerView = game.card_world.aimed_player(caster, caster.eye_position(), CardWorld.look_direction(caster))
			if aimed != null: peers.append(aimed.peer_id)
		return peers
	var who: MatchPlayer = _target_player(state, me)
	if who != null: peers.append(who.peer_id)
	return peers


## 한 사람의 선 끝 · 고리(화면 좌표). 나 = 왼쪽 위 점수 줄의 내 자리 표시, 화면 밖 = 가장자리 + 화살촉. 못 그리면 빈 사전.
func _guide_target(peer: int, me: MatchPlayer, camera: Camera3D, start: Vector2) -> Dictionary:
	var extent: Vector2 = get_viewport().get_visible_rect().size
	var unit: float = extent.y / 1080.0
	if peer == me.peer_id:
		var badge: Vector2 = _turns.row_badge(peer)
		if not badge.is_finite(): return {}
		# 선은 점수 판 밑으로 들어가고, 고리는 TurnHud 가 판 위에 그린다(show_guide_ring).
		var radius: float = TurnHud.GUIDE_RADIUS * Preferences.ui_scale
		return {"key": peer, "end": badge + (start - badge).normalized() * (radius + 6.0 * unit), "edge": false}
	var actor: PlayerView = game.actors.get(peer)
	if actor == null or not actor.visible: return {}
	var body: float = actor.body_scale
	var chest: Vector3 = actor.eye_position() - Vector3.UP * 0.35 * body if actor.seated else actor.global_position + Vector3.UP * 1.1 * body
	var area := Rect2(Vector2.ZERO, extent).grow(-GUIDE_EDGE * unit)
	var point: Vector2 = camera.unproject_position(chest)
	if camera.is_position_behind(chest) or not area.has_point(point):
		# 화면 밖: 카메라 기준 좌우 · 위아래 방향으로 가장자리까지(뒤에 있으면 주로 좌우를 가리킨다).
		var local: Vector3 = camera.global_transform.affine_inverse() * chest
		var toward := Vector2(local.x, -local.y * (0.3 if local.z > 0.0 else 1.0))
		if local.z < 0.0: toward = point - area.get_center()
		return {"key": peer, "end": CardGuide.edge_point(area, toward), "edge": true}
	var half: float = camera.unproject_position(chest + camera.global_basis.x * GUIDE_BODY_HALF * body).distance_to(point)
	var center: Vector3 = actor.global_position + Vector3.UP * (CharacterRig.HIP_HEIGHT * body if actor.seated else 0.02)
	var radius: float = (GUIDE_RING_SEATED if actor.seated else GUIDE_RING_STANDING) * body
	var ring := PackedVector2Array()
	for index in range(GUIDE_RING_POINTS):
		var angle: float = TAU * index / GUIDE_RING_POINTS
		var spot: Vector3 = center + Vector3(cos(angle), 0.0, sin(angle)) * radius
		if camera.is_position_behind(spot):
			ring.clear()
			break
		ring.append(camera.unproject_position(spot))
	return {"key": peer, "end": point + (start - point).normalized() * half, "ring": ring, "edge": false}


## 카드를 쓸 수 있는 때 = 다트 턴(조준·비행). 2026-10-31부터 따로 카드 턴은 없다.
static func _card_phase(state: MatchState) -> bool:
	return state.phase in [MatchState.Phase.AIMING, MatchState.Phase.FLIGHT]


## Tab 이 대상 바꾸기인지: PICK 카드(이속 감소·왕머리 등)를 꺼내 들었고 고를 사람이 둘 이상일 때만.
## 아니면 Tab = 플레이어 목록(ui/player_list.gd).
func tab_picks_target() -> bool:
	if game == null or not _card_phase(game.controller.state): return false
	var state: MatchState = game.controller.state
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	if me == null or me.pending_card < 0: return false
	return int(Catalog.card(me.pending_card).target) == Catalog.Target.PICK and _pick_targets(state, me).size() >= 2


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


## 꺼내 든 카드가 걸릴 사람(설명판 "대상" 칩). PICK 은 Tab 으로 고른 사람, 무효·모두 카드는 "모두",
## 겨누는 카드는 "조준", 나머지는 누가 쓰든 지금 던지는 사람이다.
func _target_label(state: MatchState, me: MatchPlayer) -> String:
	var card: Dictionary = Catalog.card(me.pending_card)
	if str(card.effect) == "nullify" or int(card.target) == Catalog.Target.ALL: return "모두"
	if bool(card.get("aim", false)): return "조준"
	var who: MatchPlayer = _target_player(state, me)
	if who == null: return "없음"
	return "나" if who == me else who.display_name


## 대상이 한 사람이면 그 사람(모두·조준 카드는 null).
func _target_player(state: MatchState, me: MatchPlayer) -> MatchPlayer:
	var card: Dictionary = Catalog.card(me.pending_card)
	if str(card.effect) == "nullify" or int(card.target) == Catalog.Target.ALL or bool(card.get("aim", false)): return null
	if int(card.target) == Catalog.Target.CASTER: return me
	if int(card.target) == Catalog.Target.PICK:
		var picked: int = _pick_target(state, me)
		return state.find_player(picked) if picked != 0 else null
	return state.active_player()


## 대상 칩 색: 초록 = 나에게 이로움 · 빨강 = 나에게 손해 · 크림 = 모두에게.
func _target_color(state: MatchState, me: MatchPlayer, label: String) -> Color:
	var card: Dictionary = Catalog.card(me.pending_card)
	if label == "모두" or label == "없음": return Style.CREAM
	if bool(card.get("aim", false)): return EffectIcons.GREEN
	return EffectIcons.GREEN if (label == "나") == Catalog.helps_target(me.pending_card) else EffectIcons.BAD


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
	var color: Color = _target_color(state, me, label)
	var who: MatchPlayer = _target_player(state, me)
	var seat: int = who.seat if who != null else -1
	_card_target.text = label
	var chip: StyleBoxFlat = Style.flat(Color(color, 0.24), color, 2, 15, 12, 2)
	if seat >= 0: chip.content_margin_left = TARGET_BADGE_LEFT + TARGET_BADGE_RADIUS + 8.0
	_card_target.add_theme_stylebox_override("normal", chip)
	if seat != _card_target_seat:
		_card_target_seat = seat
		_card_target.queue_redraw()
	# 대상 칩 바로 옆 [Tab] 은 정말 바꿀 수 있을 때만(고를 사람이 한 명뿐이면 Tab 은 플레이어 목록이다, 2026-11-27).
	_card_tab.visible = tab_picks_target()
	_card_use.text = OS.get_keycode_string(Preferences.interact_key)
	# 한 줄 효과 자리에 막힌 이유(빨강)를 대신 쓴다. 막혔으면 [F] 도 흐리게.
	var blocked: String = _blocked_card_reason(me)
	_card_line.text = Catalog.short_text(type) if blocked.is_empty() else blocked.replace(" · 다른 카드를 선택하세요", "")
	_card_line.add_theme_color_override("font_color", EffectIcons.SOFT if blocked.is_empty() else Style.PINK)
	_card_use.modulate.a = 1.0 if blocked.is_empty() else 0.35
	_choice_label.visible = false
	var choice_kind: String = str(Catalog.card(type).get("choice", ""))
	var choice: int = int(me.card_effects.get("choice", -1))
	if choice_kind in ["adjust", "parity"]:
		# 두 값 카드는 화면 아래 가운데 큰 두 칸(ChoicePicker)이 보여 준다.
		_choice_picker.visible = true
		var use_key: String = OS.get_keycode_string(Preferences.interact_key)
		_choice_picker.show_choice(choice_options(type), choice, "Z · X" if choice < 0 else "%s 쓰기" % use_key)
	elif choice_kind == "sector":
		var board: Array[int] = _board_numbers()
		_choice_label.visible = true
		if aim_sector >= 0:
			_choice_label.text = "◎ %d" % board[aim_sector]
		elif me.pending_card == _sector_confirmed and choice >= 0:
			_choice_label.text = "◎ %d" % board[choice]
		else:
			_choice_label.text = "◎ 과녁 칸 조준"


func _blocked_card_reason(me: MatchPlayer) -> String:
	if me.pending_card >= 0 and str(Catalog.card(me.pending_card).effect) == "retry":
		if bool(me.card_effects.get("retry_used", false)): return "재도전은 경기당 한 번만 쓸 수 있어요"
		if game.controller.state.active_player() != me: return "내 차례에 쓰는 카드예요"
	if me.pending_card >= 0 and Catalog.card(me.pending_card).has("choice"):
		if game.controller.state.phase != MatchState.Phase.AIMING: return "던지기 전에 쓰는 카드예요"
		if int(me.card_effects.get("choice", -1)) < 0: return "Z 또는 X 로 값을 먼저 고르세요"
	var state: MatchState = game.controller.state
	var active: MatchPlayer = state.active_player()
	if active == null or me.pending_card < 0: return ""
	var kind: int = int(Catalog.card(me.pending_card).target)
	var picked: int = _pick_target(state, me) if kind == Catalog.Target.PICK else 0
	var context: String = CardActions.context_problem(me.pending_card, me.peer_id, state, picked, game.controller.card_test_active)
	if not context.is_empty(): return context + " · 다른 카드를 선택하세요"
	# 효과가 걸릴 사람의 지금 효과로 중복을 본다(나 = 카드 사용자 카드, 고른 사람 = PICK, 나머지 = 던지는 사람).
	var aimed: MatchPlayer = me if kind == Catalog.Target.CASTER else (state.find_player(picked) if kind == Catalog.Target.PICK else active)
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
	for player in players: key.append("%s|%.1f|%d|%d" % [player.display_name, player.score, player.punish_hits, player.punish_tokens])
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
		var change: int = PlayerWallet.match_reward(rank, punished, player.punish_tokens)
		var text: String = "%+d토큰" % change
		if punished:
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
	# 키 배치(2026-10-31 저녁 정리): 카드 = Q·E 로 꺼내고 F 로 쓴다 · 앉으면 A·D 엿보기 · Space 일어서기 · T 감정표현.
	# 카드 칩은 다트 턴(카드를 쓸 수 있을 때)에만 보인다. 꺼내 든 카드가 있으면 F 가 카드 쓰기다.
	var state: MatchState = game.controller.state
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	# 2026-12-03 HUD 시안: 카드를 든 동안은 설명판의 [F] 가 안내다. 카드 고르기 안내는 처음 몇 번만(CARD_HINT_TIMES).
	var card_keys: Array = []
	if me != null and _card_phase(state) and not me.hand.is_empty() and me.pending_card < 0 and _card_hints_left > 0:
		card_keys = [["휠", "카드 고르기"]]
	# [2026-12-17 고친 뒤 — 첫 판 안내(설문 A·B·D·F 가 처음에 헤맸다)] 첫 FIRST_GUIDE_ROUNDS 라운드 동안
	# 좌클릭이 지금 무엇인지 앞에 붙인다: 내 차례(방해 시간 뒤) = 다트 · 남의 차례 · 방해 시간 = 카드.
	if me != null and _card_phase(state) and state.round_number <= FIRST_GUIDE_ROUNDS and state.punish_target == 0:
		var throwing: bool = state.active_player() == me and game.controller.disrupt_left() <= 0.0
		card_keys = [["좌클릭", "다트 던지기" if throwing else "카드 쓰기"]] + card_keys
	if game.is_seated(game.controller.local_peer_id):
		return card_keys + [["A · D", "옆자리 엿보기"], ["Space", "일어서기"], ["T", "감정표현"]] + _voice_keys()
	# 카드를 들고 있으면 F 는 카드 쓰기라 "착석" 칩은 뺀다(한 키에 두 안내가 겹치지 않게).
	# 2026-11-30 사용자 요청: 늘 떠 있으면 시선을 뺏는다 → 내 의자 옆(앉을 수 있을 때)에서만 띄운다.
	# 기계·소품·꾸미기 방은 가까이 가면 위의 focus 안내가 따로 뜬다.
	var holding_card: bool = me != null and me.pending_card >= 0 and _card_phase(state)
	var interact: Array = [[key, "착석"]] if not holding_card and game.can_sit(game.controller.local_peer_id) else []
	# 남은 다트는 다트 창이 보여 준다(2026-12-03 HUD 시안) — 던질 수 있을 때는 카드 안내만.
	if game.can_throw_from(game.controller.local_peer_id) and me != null and me.darts > 0:
		return card_keys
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
		# 대상을 고르는 건 PICK 카드뿐이다. 나머지 카드는 언제나 지금 던지는 사람에게 걸린다(무효는 판 전체).
		# 고를 사람이 둘 이상일 때만 Tab 이 대상 바꾸기다. 그 밖의 Tab 은 플레이어 목록(ui/player_list.gd, 2026-11-01).
		var picks: Array[int] = _pick_targets(state, me)
		_pick = picks[(picks.find(_pick_target(state, me)) + 1) % picks.size()]
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		# Enter 는 예전 습관용 예비 키로만 남긴다(화면 안내는 F).
		use_lifted_card()


## 꺼내 든 카드를 쓴다(F · Enter). 다트 턴이 아니거나 든 카드가 없으면 false → GameView 가 F 를 착석·기계로 넘긴다.
## PICK 카드는 Tab 으로 고른 사람에게, 나머지는 지금 던지는 사람에게 건다(무효는 대상 없이 판 전체).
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
	if kind == Catalog.Target.PICK: value = _pick_target(state, me)
	game.controller.request_card("use", value)
	return true


## [2026-12-17 고친 뒤] 남의 차례 좌클릭(GameView): 꺼내 든 카드가 있으면 쓴다. 없으면 "휠로 카드 고르기" 를 잠깐 띄운다.
## 다트 단계가 아니면 false(좌클릭은 원래 하던 일 — 마우스 잡기 등 — 로 넘어간다).
func click_card() -> bool:
	if game == null: return false
	var state: MatchState = game.controller.state
	if not _card_phase(state): return false
	if use_lifted_card(): return true
	var me: MatchPlayer = state.find_player(game.controller.local_peer_id)
	if me == null or me.hand.is_empty(): return false
	_hint_toast.text = "휠로 카드 고르기"
	_hint_toast_until = _time + HINT_TOAST_SECONDS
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
