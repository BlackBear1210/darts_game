# 현재 프로젝트 구조

사용자가 2026-10-15에 요청한 이동·착석 DART PARTY 프로토타입을 구현한다.
이전 고정 좌석·카드 계획은 `first_idea_plan.md`에 역사적 참고로 남기며 현재 실행 규칙은 README가 기준이다.

문서 경로는 Godot 루트 `다트-/`를 기준으로 한다. 공통 규칙과 실행 안내는 루트의 `AGENTS.md`와 `README.md`, 설계·기능 안내는 `docs/`, 현재 작업·인수인계·개별 작업 기록은 `작업기록/`에서 관리한다.

| 영역 | 현재 책임 |
| --- | --- |
| `app/boot.tscn`, `boot.gd` | 켜면 가장 먼저 뜨는 가벼운 장면(2026-12-21). 로딩창을 띄우고 `main.tscn` 을 뒤에서 읽어 `/root/Main` 으로 붙인 뒤 사라진다. 전용 서버·헤드리스는 바로 읽는다. 여기에 `preload` 를 더하지 않는다 |
| `app/quick_exit.gd` | 끌 때 장면을 닫고 접속을 끊은 뒤 엔진의 마지막 청소 없이 바로 끝낸다(2026-12-24, Godot 4.6.3 버그 때문). 끌 때 할 일은 `_exit_tree` 에 넣는다 |
| `app/stove_gate.gd` | 스토브판(내보내기 "Stove Client", 기능 이름 `stove`)에서만 `boot.gd` 가 읽는다. 산 사람인지 확인하고 이용 시간 알림을 보여 준다(2026-12-30). C++ 연결 파일은 게임 밖 `stove_extension/` 에 있다 |
| `app/main.tscn`, `main.gd` | 지속 연결과 로비/3D 대기실/경기/HUD 조립, 명시적 개발 실행 |
| `network/network_session.gd` | ENet 방 생성·참가·거부 사유·로딩 장벽, 실제 발신자 ID가 붙은 메시지 전달 |
| `lobby/room_state.gd`, `room_player.gd` | 최대 4인 자리/준비/로딩, 사람·봇 공개 신원 |
| `game/game.tscn`, `game.gd` | 로컬 1인칭 시점·이동 입력, 방장 이동 처리 연결, 착석 요청, 다트 환경 레이와 과녁 교차, 확정 비행 표현 |
| `game/player/player.tscn`, `player.gd` | CharacterBody3D 이동·점프·숙이기, 캡슐/방향 표시, 참가자별 렌더 레이어 |
| `game/player/bot_driver.gd` | 봇의 차례 행동 계산(방장 전용): 투척선까지의 조향, 조준 방향, 조준점·충전. 상태를 두지 않는다 |
| `game/table/table.tscn`, `table.gd` | ㄱ자 방·가구·4개 자리·과녁 위치 상수와 충돌 상자(환경 레이어 1·제한 벽 레이어 4), 이동 한계 계산. 보이는 방은 자식 `Pub`(`art/pub/pub_game.tscn`) |
| `game/table/score_wall.gd` | 과녁 벽의 사람별 점수판(3D). 점수·지금 차례·벌칙 대상을 판에 그린다. `TableView`가 `Pub` 밖에 세우므로 테마를 바꿔도 남는다. 2026-11-29 저녁부터 기계 모니터 케이스(볼트 베젤·명판·조작부·경고 띠·배선관), 화면 그림은 `art/dart_machine/score_display.gd` |
| `game/board/` | 공유 표준 섹터/링 데이터, 순수 채점과 기본 도형 표현 |
| `game/throwing/dart_throw_controller.gd` | 마우스 누르기/충전 상한/놓기/입력 취소와 화면 중앙 조준 |
| `game/dart/` | 설정 Resource, 공통 운동식, 확정된 포물선 재생 |
| `game/match/` | 방장 턴·시계·투척 요청 검증·점수·이탈·경기 종료·재경기, 라운드 전 카드 나눠 주기 |
| `ui/game_hud.gd` | 점수·차례·상태·조작·공동 순위, 같은 월드를 보는 봇 SubViewport와 F1~F4 |
| `game/match/finale/` | 경기 마무리(벌칙 8 · 축하 5, 2026-12-21). `finale_rules`(순수 규칙) → `finale_host`(방장 진행) → `MatchState.finale`(동기화) → `finale_stage`(각 화면의 무대) → `acts/*`(막 하나 = 파일 하나). 파이 던지기는 `pie_rules`(순수 규칙) · `pie_game`(방장 심판)이 더 있다. 소품은 `art/props/carved_models.gd` → `art/props/finale/*.res` |
| `art/audio/` | 효과음. `sfx_table`(규칙 표 · 새 소리는 여기) · `sfx`(틀기) · `sfx_synth`(합성) · `sfx_mixer`(음악 줄이기 · 크기 제한) · `pack/`(녹음) |
| `game/cards/card_hand_rules.gd` | 손패 7장 채우기·카드 5분류(연산/다트/과녁/피지컬/특수) 손패·가중치 규칙. F5/F6 공용 |
| `art/` | 디자인 담당의 펍·캐릭터·다트판 그림·몸짓과 F6 아트 쇼케이스. 2026-10-26부터 F5 경기의 외형을 그린다(충돌·채점은 안 함) |
| `ui/pub_theme.gd` | HUD·대기실 공용 색·테두리(PubTheme) |
| `ui/loading_screen.gd` | 켤 때·방 입장 로딩창(CanvasLayer 120층, 단계 = 과녁 다트 한 발). 띄우고 걷는 때는 `main.gd` 가 정하고, 전용 서버·헤드리스에서는 안 뜬다 |

2026-11-12 변경: F5 공용 맵은 중앙 펜스와 진입 제한벽을 없앴다. 투척선 앞 다트 홀 전체가 몸 판정 후보이며 선 뒤에서만 던진다. `RoundRules.Effect.contributors`가 동일 방해카드의 실제 사용자들을 추적하고 2/3인 협동을 계산한다. `MatchCards`는 실제 peer ID·인원·배율을 공개하고, `BoardChaos.boost`와 `BoardLayout.apply_card_change`를 F5/F6가 공유한다.

2026-11-19 선수·봇 외형: `PlayerLook.CHARACTER_SCENE`은 `art/characters/rigged/approved_player.tscn` → `approved_character.glb`를 읽는다. 승인 원본은 저장소 루트 `character_assets/approved_rig_20261119/character_source.blend`이며, `character_assets/approved_game_character_20261119/build_game_character.py`가 균일 배치(키1.8m·정면-Z)만 적용한다. 표시 몸·보라 반팔·남색 긴바지·갈색 신발은 독립 메시4개이고 승인 얼굴/머리/눈은 몸에 포함된 원본 그대로다. 승인22개 변형 뼈에 기존 계약용44개 보조 뼈를 더해66개 이름과27개 동작을 제공한다. 승인 Walk/Sit 회전은 유지하고 게임 의자용 Sit_Stool/Seated_Stool/Stand_Stool은 전체 위치만 맞춘다. 새 모델에서는 기존 낮은 의자 다리 IK를 끄고, 앉은 감정표현은 승인 골반·다리를 고정한다. `PlayerOutfit`은 메타데이터 얼굴 기준점으로 꾸미기를 배치하고, `FirstPersonArm`은 실제 손바닥 소켓과 오른팔 면을 쓴다. 손가락별 변형 가중치는 아직 없다. 기존 NPC 모델, 이동·충돌·음성 규칙은 유지한다. 마이크 입 변형은 아직 연결하지 않았다.

Autoload는 없다. `/root/Main/NetworkSession`은 화면 전환 중 유지한다.
RPC는 이 지속 노드에서만 수신하고, Game/MatchController는 로컬 signal 구독으로 자기 책임의 메시지를 받는다.
화면을 없앤 직후 도착한 이동 패킷도 삭제된 Scene 경로를 조회하지 않는다.
`NetworkSession`은 점수·물리·턴 규칙을 계산하지 않는다.

## 2026-10-30 현재 기본 실행 경로

F5는 `Main/FrontDoor`로 시작한다. `RoomSettings`는 공유 규칙, `PlayerPreferences`는 개인 표시·음향 설정이다. `Main`은 `social_lobby` 방에 연결되는 즉시 `Game`과 `LoungeHUD`를 만들고, 방 단계 LOBBY인 동안 `MatchController`는 WAITING이다. 실제 착석 여부를 확인한 준비가 모두 모이면 기존 LOADING 장벽을 거쳐 경기를 시작한다. 재경기는 맵 대기와 준비 초기화로 돌아간다. Main의 `_lounge_memory`가 경기 장면 재생성 사이의 소품·음악·취기를 이어 준다.

- `lobby/front_door.gd`, `ui/lounge_style.gd`, `ui/dart_cursor.gd`: 새 로비와 공용 UI, 다트 커서. 연결은 NetworkSession으로 위임한다.
- 글꼴(2026-11-29): 제목·본문 = 주아(`art/fonts/`, SIL OFL). `Style.font("heading"|"body"|"logo")` 한 곳에서 만든다. `app/main.gd` 가 시작할 때 `Style.use_everywhere()` 로 엔진 기본 테마 글꼴을 바꿔, 글꼴을 따로 안 정한 HUD·Label3D 도 주아로 보인다. 카드 앞면(`card_faces.bold_font`)·카드 라운드 HUD(`regular_font`)도 같은 글꼴.
- `ui/darty_shapes.gd`(2026-11-29, preload): 버튼·판 모양 `ShapeBox`(StyleBox 를 스크립트로 그림 — 다트·팔각·입장권·둥근 판, 카드 체크무늬·경고 띠·안쪽 선)와 `Octagon`(카드 팔각 배지). 어느 버튼이 어떤 모양인지는 `Style.theme()` 한 곳에서 정한다(AccentButton = 다트 · SecondaryButton = 팔각 · DangerButton = 경고 띠 · ChoiceButton = 고르는 카드).
- `lobby/card_fan.gd`(2026-11-29): 로비 왼쪽 "오늘의 방해 카드" 부채 — 실제 카드 그림 3장, 다트로 맞히면 뒤집혀 다른 카드가 된다. 장식(기록·경기와 무관).
- `game/board/board_victim.gd`: 경기 끝 벌칙으로 과녁판에 묶인 꼴찌의 몸 치수와 명중 판정(정규화 과녁 좌표). 방장의 판정과 각 화면의 그림이 같이 쓴다.
- `app/player_wallet.gd`: 토큰 지갑(순위 보상·꾸미기 물건 값·산 물건·입은 차림). 계정마다 `user://saves/<계정>/wallet.cfg` 에 저장한다.
- `game/tutorial/tutorial.gd`, `tutorial_panel.gd`(2027-01-01): 튜토리얼 진행과 안내 화면. 튜토리얼 방(`RoomSettings.tutorial`)에서만 `GameView` 가 붙인다. 차례와 집합은 `MatchController.tutorial_turn` · `tutorial_gather` 로만 열고 나머지는 상태를 읽기만 한다.
- `app/stats/`(2027-01-01): 플레이 기록. `play_stats.gd` 가 경기를 읽어 세고(딴 데로 던진 다트만 `GameView.stray_thrown` 신호로 받는다) `stats_sender.gd` 가 동의를 확인해 보낸다. 묻는 창은 `ui/stats_question.gd`. 키 파일 `app/stats_keys.cfg` 가 없거나 비어 있으면 모두 꺼진다. 쓰는 법은 `docs/플레이_기록_통계.md`.
- `app/save_file.gd`(2027-01-01): 저장 파일을 깨지지 않게 쓰고 백업에서 되살린다. 계정별 폴더도 여기서 정한다. `user://` = `%APPDATA%/DARTY`.
- `lobby/lobby_backdrop.gd`: 타이틀 뒤 3D 펍. 따로 된 World3D(SubViewport)에 경기와 같은 `game/table/table.tscn` 을 띄운다. 타이틀이 1초 넘게 가려지면(경기 중) SubViewport 를 통째로 놓아주고, 돌아오면 붙잡아 둔 PackedScene 으로 다시 짓는다 — 그래서 `_table` 등은 null 일 수 있고 `is_built()` 로 확인한다. 머신 세 화면(윗머리 LED · 남은 다트 · 벽 영사막 연습 점수판)은 `_show_machine()` 이 연습 다트에 맞춰 채운다(2026-11-29).
- `lobby/room_settings.gd`: 공개 설정 Resource. 비밀번호·개발자 권한은 포함하지 않는다. sanitize/허용 카드 풀/상대 가중치가 여기 있다.
- `network/network_session.gd`: 초대/암호 도전 응답, 정원, 설정 발신자 검증, 준비와 자동 시작. 개발자 값은 local server host+debug 개발 플래그 조건을 별도로 확인한다.
- `ui/settings_panel.gd`, `player_preferences.gd`: ESC 개인 설정과 모니터 방장/개발자 설정. 개인 설정은 ConfigFile, 공유 설정은 server 승인만 사용한다.
- `game/match/match_cards.gd`: 실제 peer ID와 기존 순수 RoundRules 자리 인덱스를 변환한다. 다트 턴(조준·비행) 중 누구나 쓰는 카드 선택·사용·대응과 카드 효과/승리를 MatchController로 연결한다. 효과 대상은 기본적으로 현재 투척자이며, 몸 받기·재도전은 사용자, 전체 효과는 전원이다(내부 `MatchRules`가 RoundRules의 대상 검사만 바꾼다). 무효 ×0은 대상 없이 판 전체를 초기화한다(규칙 효과 = `RoundRules.wipeable`, 지뢰·과녁·점프 예약·속박 = `MatchCards._wipe_board`). 점수·과녁 효과는 꽂힐 때 `landing_points`로, 비행 중 궤적 효과는 `MatchController.redirect_flight`로 반영한다. 봇 카드는 방장이 다트 턴마다 `tick_bots`로 정한다. 스냅샷은 hand/pending_card/pending_slot/card_effects/feed를 포함한다.
- `game/match/floor_mines.gd`(2026-12-20): 바닥 지뢰 카드 하나에 필요한 것 전부 — 심을 자리 찾기 · [방장] 밟았는지 보기와 날려 보내기 · 모든 화면의 지뢰/폭발/그을음 · 내 화면의 자리 표시. `CardWorld` 의 자식이고, 깔린 지뢰는 `MatchState.mines`(스냅샷)에 있어 늦게 들어온 사람에게도 보인다.
- `game/lounge/lounge_world.gd`: 모니터·주크박스·소품과 테마. 방장만 물체 소유권/거리/요청 제한/병 궤적/적중/취기·스턴을 갱신한다. 시계는 남은 시간으로 보내 서로 다른 PC의 단조 시계 차이를 피한다. 과거 match_id 이벤트는 무시한다.
- `game/lounge/youtube_bridge.gd`, `youtube_player.html`: 외부 브라우저 공식 임베드. 루프백에 /player·/state 읽기 전용 경로만 제공하고 헤더 크기·시간·동시 요청 수를 제한한다. 영상·전원·볼륨을 전달하고 파일/명령 실행 엔드포인트는 제공하지 않는다.
- `ui/lounge_hud.gd`: 짧은 효과 피드·준비 인원·카드 키·상호작용·공동 순위. 기존 `GameHUD`는 legacy 예시/서버 검증 경로에 남긴다. 경기 결과판은 `ui/result_panel.gd`(2026-12-24 분리), 큰 글자 미리 새기기는 `ui/text_warmup.gd`.
- 점수는 경기 중 화면에 겹쳐 그리지 않는다(2026-11-27). 화면 왼쪽 위는 라운지·경기 모두 이름 목록(`ui/match_roster.gd`, 2026-12-03)이고 `ui/score_list.gd`는 경기 결과 창 줄(`ScoreList.row`)에만 쓴다. 점수는 과녁 벽 점수판(`game/table/score_wall.gd`)이 맡는다.
- `ui/round_banner.gd`: 화면 위 가운데 라운드 점(◆)·남은 초(내 차례 = 크게, 아니면 점 옆 작게)·단계가 바뀔 때 가운데 판. `MatchState` 를 읽기만 한다. 차례·남은 다트는 다트 머신 LED·다트 창이 맡는다(2026-12-03 HUD 시안).
- `ui/match_roster.gd`(2026-12-03): 왼쪽 위 이름 목록 — 라운지(던지는 사람 없음)·경기 공통(자리 기호 + 이름, 던지는 사람 금색, 내 이름 옆 "나"). 점수는 넣지 않는다.
- 다트 머신 표시(2026-11-28 밤): 윗머리 `art/dart_machine/led_marquee.gd`(도트 LED, 같은 글은 다시 안 그림 — 판 전체 번쩍임 금지) · 아래 창 `dart_counter.gd`(남은 다트). `DartMachine.show_turn/show_banner/show_darts` 로만 바꾸고, 경기에서는 `GameView._sync_machine()` 이 상태별 글을 정한다.
- `game/table/token_stacks.gd`(2026-11-28 밤): 테이블 위 토큰 코인 더미(보이기만). 2026-11-29 저녁: 더미마다 자리 색 받침(가운데 자리 기호)과 주인 이름표(`set_pile_owner`). 각 화면이 내 개수를 방장에게 → 방장이 `"tokens"` 이벤트로 모두에게(`GameView._send_tokens/_accept_tokens/_broadcast_tokens`).
- 조준 집중(2026-11-28 밤): 좌클릭 충전 중 `LoungeHUD.aim_focus()`(0~1)만큼 주변 HUD 를 흐리고 1인칭 손패를 내린다(`HandFan.tuck`). 새 HUD 요소는 `_update_focus` 목록에 넣는다.
- `ui/effect_icons.gd`(2026-12-03, 2026-12-26 줄임): 오른쪽 위 효과 아이콘 칸 — **나에게 걸린 것만** 한 줄. 남에게 걸린 효과는 왼쪽 위 점수 줄의 카드 동그라미(`ui/turn_hud.gd` `MAX_DISCS`, 금 테 = 도움 · 빨강 테 = 방해)가 보여 준다. 아이콘 = 카드 그림 가운데 원 + 고리(다음 한 발 = 꽉 찬 고리·다트 배지, 이번 차례 = 남은 다트 칸, 이번 라운드 = 남은 차례 칸·◆ 배지) + 건 사람 자리 기호. 글은 정해진 값(+12 · ×2)만. 방장 `MatchCards._effect_icons` 가 `card_effects["effect_icons"]`(대상 기준 {uid, card, from, timing, label})로 보내고, 남은 칸은 화면이 `MatchState`(darts_left·turn_index)로 센다.
- `ui/card_alert.gd`(2026-12-26 새로 씀): 누가 누구에게 카드를 썼는지 화면 오른쪽 **한 더미**로 — 나에게 온 것 = 큰 더미(토마토색 이름표), 그 밖(내가 쓴 것 · 남끼리) = 그 아래 작은 더미. 글은 여러 장이어도 더미마다 한 줄, 겹치는 카드는 `PILE_MAX` 장까지. `MatchController.card_played` 를 직접 듣고, `SHOW_SECONDS` 뒤 나에게 온 것은 효과 칸 아이콘 자리로 접혀 들어간다(그동안 아이콘은 `EffectIcons` 가 숨긴다 → `landed` 로 풀어 준다). 정전 중에 내가 맞힌 사람은 "누군가".
- `game/match/cast/`(2026-12-26): 카드를 쓰는 순간의 연출. `card_cast.gd` = 카드를 들어 보이면 연기와 함께 그림 속 물건이 튀어나온다(방 안 `start` · 내 화면 `start_mine`), `cast_flight.gd` = 물건이 날아가 부딪히고 튕겨 떨어진다, `cast_props.gd` = 카드 id → 물건 모양 표(`props_*.gd` 가 빚는다). 표에 없는 카드는 카드가 그대로 날아가 꽂힌다(`card_flight.gd`). 마법을 거는 카드(`card_motion.gd SPELLS`, 왕머리)는 던지지 않고 `spell.gd` 가 지팡이 · 마법진 · 빛줄기로 건다(때 = `HEX_*`). 부르는 곳은 `card_world.gd show_use`. 연기 · 물 = `art/fx/cast_fx.gd`. 보이기만 하고 판정은 방장이 따로 한다. **때**는 `card_motion.gd` `ARRIVE_SECONDS`(부딪히는 때) · `LINGER`(들고 멈추는 시간) 두 값이 정한다.
- `ui/dart_formula.gd`(2026-12-03): 카드가 점수를 바꾼 한 발의 계산 줄 "20 ×2 +10 = 50"을 과녁 아래에 잠깐 띄운다. 방장 식(`MatchState.last_hit.reason`)을 나눠 그릴 뿐이다. 값이 정해지는 카드(랜덤 연산·정밀 조정·홀짝·바람·value_names)는 효과 아이콘 이름 칸과 남의 카드 알림 띠에 카드 이름 대신 값을 쓴다(`MatchCards._shows_value`).
- 킬로그(`ui/kill_feed.gd`)는 다른 곳에 안 보이는 사건만 띄운다: 다트 결과(`dart`)·그냥 카드를 쓴 줄(`played`)은 `MatchState.feed` 기록에는 남지만 화면에는 뜨지 않는다.
- `ui/choice_picker.gd`(2026-11-28): 정밀 조정·홀짝 카드를 들면 조준점 아래 큰 두 칸(Z·X). 고른 값은 방장 상태(`card_effects.choice`)를 읽기만 한다. 구역 카드는 `LoungeHud` 가 조준점이 가리키는 과녁 칸을 골라 파랗게 보여 준다.
- `game/match/wind_streaks.gd`(2026-11-29): 바람 카드가 걸린 동안 레인에 흐르는 바람 줄기(모든 화면, 판정과 무관). GameView 가 던지는 사람의 card_effects.push 를 넘긴다.
- `game/table/seat_cards.gd`, `held_cards.gd`: 매트 위 앞면 카드와 다른 캐릭터 왼손 카드 부채. 스냅샷의 hand/pending_slot 을 보여 주기만 한다.
- `game/lounge/emotes.gd`: T 감정표현. 손님 → 방장 `"emote"` 액션, 방장이 간격 확인 후 `"emote"` 이벤트. 봇 반응은 방장이 킬로그로 정한다.
- `network/voice_chat.gd`(2026-11-01): `NetworkSession/VoiceChat`. 마이크 → 16 kHz μ-law 40 ms 묶음 → 손님 `_voice_up`(채널 3) → 방장이 발신자·방·크기·초당 양 검사 후 `_voice_down` 으로 같은 방 사람에게 중계. 말하는 사람마다 AudioStreamGenerator 재생기(버스 `Voice`). `class_name` 없이 `preload` 로 쓴다.
- `lang/`(2027-01-02): 영어. `language.gd` 가 번역표 `en.po` 를 읽어 Godot 번역기에 끼운다. 라벨 · 버튼 · 3D 글자는 저절로 바뀌고 `draw_string` 만 `tr()` 로 감싼다. 언어는 `player_preferences.gd` 가 켤 때 한 번 정한다(처음에는 윈도우 언어). 영어 카드 그림은 `art/cards/en/`(`make_card_art.py` 가 만든다). 고치는 법은 `lang/README.md`.
- `network/ping_meter.gd`(2027-01-01): `NetworkSession/PingMeter`. 방장이 1초마다 번호를 보내고 손님이 돌려준 시간으로 핑을 잰다. 잰 값은 다음 번호에 실어 모두에게 알린다. ENet · EOS · 스팀에서 같은 코드다. 화면은 `ui/player_list.gd`.
- `ui/player_list.gd`(2026-11-01): Tab 플레이어 목록 — 누르는 동안 보기·짧게 = 고정, 점수·핑·말하는 중, 사람마다 목소리 볼륨/음소거(`PlayerPreferences.voice_people`). 무효 대상 고르기가 필요할 때는 `LoungeHUD.tab_picks_target()` 이 Tab 을 가져간다.
- `game/player/bot_social.gd`(2026-11-01): 싱글 플레이 방장 전용 봇 어울리기 — 사람 차례 레인 옆 방해, 카드 라운드 수다, 빗나감·당함 비틱, 감정 답장. `GameView._drive_bot` 이 차례 아닌 봇을 먼저 여기에 맡긴다. 감정은 `Emotes.bot_say` 로 보통 경로를 지난다.
- 방 가구(도면 v3): 보이는 가구는 `art/vendor/rg_poly/`(구운 메시)를 `GameRoomBuilder._furnish` 가 놓고, 충돌은 `TableView.decor_blocks()` 가 만든다. 건드리기 자리는 `LoungeWorld.touch_spots()`.

원형 테이블은 `TableView` 원통 충돌과 `GameRoomBuilder` 생성기의 원형 상판을 같이 바꿨다. `pub_game.tscn`은 생성기로 다시 저장했다. 기존 renderer/physics/project.godot/큰 조립 씬 파일은 유지했다. 이후 절의 자동 호스트·카드 배부만 설명은 기존 legacy 실행 경로의 구조이며 새 기본 경로에서는 위 설명이 우선한다.

## 전용 서버

`Main`은 `dedicated_server` feature 또는 `-- --server`로 전용 서버를 시작한다. 같은 Game/MatchController로 물리·턴·투척·채점을 처리하며 서버에는 로컬 선수와 HUD를 생성하지 않는다.

ENet 서버 ID 1과 선수 방장은 별개다. `NetworkSession.is_host()`는 서버 권한, `is_room_host()`는 `RoomState.host_peer_id`와 일치하는 선수 권한이다. 전용 서버의 첫 접속자가 방장을 맡고 이탈하면 남은 첫 사람에게 이전한다. 일반 방 만들기와 기존 개발 모드는 ID 1이 선수 겸 서버인 방식을 유지한다.

방장 클라이언트의 시작·로비 복귀·재경기 요청도 지속 NetworkSession을 거치며 서버가 실제 RPC 발신자를 검증한다. 로딩 장벽은 선수들에게만 적용한다. 전원 이탈하면 서버는 빈 로비로 돌아가 다음 접속을 받는다. 하나의 서버 프로세스가 하나의 방을 소유한다. 익명 모드는 영구 저장하지 않고 계정 모드는 아래의 로컬 백엔드와 연결한다.

모든 요청은 서버로 보내므로 `SceneMultiplayer.server_relay`를 끈다. 참가자 목록은 RoomState 스냅샷으로 전달하며 참가자끼리 직접 RPC를 보내지 않는다. 여러 연결이 같은 poll에서 종료될 때는 이탈 처리 후 방 상태를 한 번 갱신한다.

`export_presets.cfg`는 Windows 서버·플레이어 Release와 검증 전용 Debug 빌드를 정의한다. 검증 preset만 `verification` 시작 Scene override와 테스트 스크립트를 포함한다. 결과물은 `output/builds/`에 생성하고 Git에서 제외한다.

기본 자동 파일 로그는 끄고 콘솔 출력을 유지한다. 4.6.3 엔진의 로그 파일 열기 실패 시 접근 위반을 피하기 위해서다. 파일 저장이 필요하면 쓰기 가능한 경로를 `--log-file`로 명시한다. 서버 시험은 별도 로그 경로로 기본 시작 문제를 우회하지 않는다.

## 로컬 계정과 경기 저장

`backend/server.py`는 loopback HTTP API와 SQLite 계정/전적 저장을 담당한다. `backend/run_local.ps1`이 개발 API·경기 서버·계정 모드 플레이어를 각각 실행한다. 서비스는 `--dev`와 서버 환경 키가 있어야 시작하며 외부 주소로 바인딩하지 않는다.

Main이 `--backend-url`을 받으면 자식 `BackendConnection`을 생성한다. 해당 Node는 HTTPRequest로 로그인·프로필·서버 토큰 검증을 수행하고, 서버의 완료 경기 결과를 디스크 대기 파일과 함께 전송한다. 새로운 Autoload는 없다. API를 지정하지 않으면 기존 익명/개발자 봇 모드를 유지한다.

NetworkSession은 인증 모드에서 실제 발신자의 토큰을 API로 검증한 뒤 계정 ID를 서버 전용 account_ids에 연결한다. 표시 이름은 API에서 확인된 값을 사용한다. 토큰·서버 키·계정 ID 매핑을 공개 로비 스냅샷에 넣지 않는다.

BackendConnection은 MatchController의 변경을 관찰하며 정상 완주 결과만 전송한다. 물리/점수는 계속 MatchController가 확정한다. 재경기마다 새 결과 ID를 만들고, 서버/API 재시작 시에도 같은 대기 결과 ID를 재사용한다. 백엔드는 동일 ID의 중복을 트랜잭션으로 방지하며 프로필 통계를 저장된 결과에서 집계한다.

실행/데이터 경로·완주/승수 정책·남은 범위는 docs/BACKEND_DEV.md를 따른다. Steam 인증과 운영 배포는 아직 없다.

## 사람과 봇

`RoomPlayer.is_bot`, `MatchPlayer.is_bot`으로 구분한다. 양수 ID는 실제 ENet 피어이고 음수 ID는 방 내부의 봇 참가자 식별자다.
봇 ID로 `rpc_id`를 호출하거나 가짜 네트워크 연결을 만들지 않는다.
같은 CharacterBody3D 표현·자리·점수·턴 배열을 사용한다. 호스트만 사람의 입력을 시뮬레이션한다.

봇의 차례 행동도 호스트만 돌린다(`GameView._drive_bot`). 자기 차례(AIMING/FLIGHT/SETTLING)면 자리에서 일어나
`BotDriver.throw_spot()`(투척선 바로 뒤, 레인 한가운데)까지 걸어가고, 도착해 과녁을 보고 서면 `AIM_SECONDS` 간격으로
`MatchController.bot_throw()`를 부른다. 차례가 아니면 자기 자리로 걸어가 앉고, 앉아 있는 봇은 건드리지 않는다.
조작값은 사람이 보내는 것과 같은 모양이라 `PlayerView.simulate`의 같은 이동·충돌·속도 규칙을 지나며,
결과 위치는 기존 이동 스냅샷으로 전달된다. 봇 전용 네트워크 메시지나 가짜 피어는 없다.
`BotDriver`는 테이블에 막히는 길이면 옆으로 비껴 선 지점을 보고 돌아간다(기억하는 경로 없이 매 프레임 다시 계산).
`bot_throw`는 네트워크 발신자가 없으므로 차례·발수·시간·값 범위만 확인하고, 사람 요청과 같은 `_launch`로 비행을 확정한다.
대기실에서 실제 사람이 등록하면 봇 하나를 제거하고 빈 자리를 재사용한다. 진행 중 등록은 거부한다.

## 권한과 통신

- 이동 입력: 실제 RPC 발신자가 자기 캐릭터에만 요청할 수 있다. 유한 값·방향 길이·각도·시퀀스·경기 ID를 검증한다.
- 서버 이동: CharacterBody3D `move_and_slide`, 중력/점프/숙이기, 환경 레이어 1과 제한 벽 레이어 4에 충돌한다.
- 이동은 20Hz `unreliable_ordered` 채널로 전송한다. 서버는 0.35초간 입력이 없으면 정지시킨다.
- 클라이언트는 위치·방향·수직 속도·숙이기·착석 상태를 받는다. 현재 LAN 프로토타입은 위치 예측/보간을 추가하지 않았다.
- 좌석 요청: 자기 자리 1m 이내이고 점프 중이 아니어야 앉는다. 어느 차례에도 일어날 수 있다.
- 투척 요청: 실제 신원·경기 ID·턴 ID·요청 ID·차례·남은 발수·마감 시각·충전/좌표 범위를 방장이 검증한다. 서 있거나 앉아 있는 상태는 투척 조건이 아니다.
- 투척 구역: 2026-10-28부터 **다트 홀 안이면서 투척선 뒤에서만** 던질 수 있다. 라운지(테이블·바)에서도, 레인 옆을 지나 과녁 옆에 서 있을 때도 거부한다.
  판정은 `TableView.in_throw_zone()`이고, `MatchController.in_throw_zone`은 GameView가 주입하는 Callable이다(`check_seated`와 같은 방식 — 컨트롤러는 씬을 모른다).
  로컬 화면도 같은 조건으로 조준·충전을 잠근다. 씬 없는 시험에서는 주입이 없어 위치를 보지 않는다.
- 수락 즉시 AIMING → FLIGHT로 전환하므로 같은 프레임의 중복 투척/시간 초과/F3/F4가 다시 점수를 만들 수 없다.
- 방장이 확정한 비행 시간이 끝날 때 1회 채점한다. 턴당 3발이며 남은 발수와 시간이 있으면 같은 턴의 AIMING으로 돌아간다. 모두 던지거나 시간이 끝나면 SETTLING → 다음 차례로 간다.
- 이탈: 활성 투척자의 미완료 비행은 취소하고 다음 차례로 간다. 마지막 차례 이탈은 라운드를 넘긴다. 종료 상태의 이탈은 경기를 재개하지 않는다.
- 카드 나눠 주기(CARDS): 경기 시작과 매 라운드의 다트 전에 방장이 `MatchPlayer.hand`(카드 종류 번호)를 `CardHandRules.HAND_LIMIT`(7장)까지 채운다.
  쓴 만큼만 채우므로 한 장도 안 썼으면 한 장도 받지 않는다. 카드 목록은 `game/card_round/rules/card_catalog.gd` 하나만 쓴다(시연 장면과 같은 카드).
  손패는 기존 경기 스냅샷에 실려 모든 화면이 같은 값을 본다. 라운지 경기의 CARDS는 받은 카드를 보는 `MatchCards.VIEW_SECONDS`(5초)이고, 그 밖은 `MatchConfig.card_seconds`다.
  순서: 시작 → CARDS → AIMING …, 라운드가 넘어가면 TABLE → CARDS → AIMING. 카드는 CARDS가 아니라 다트 턴(AIMING·FLIGHT)에 쓴다.
- 테이블 집합(TABLE): 라운드가 넘어갈 때(마지막 라운드 제외) MatchController가 `TABLE` 단계를 `table_seconds`(기본 10초) 동안 연다. 집합이 시작되면 모든 `MatchPlayer.speed_scale`을 1.0으로 되돌린다. 사람 전원이 앉으면 즉시, 아니면 시간이 끝날 때 닫는다. 못 앉은 사람은 `force_seat`로 자기 자리에 앉히고 `speed_scale = slow_speed_scale`(기본 0.5)을 걸어 다음 라운드 동안 이동이 느려진다. 봇은 검사하지 않는다.
- MatchController는 씬을 모른다. 착석 확인·강제 착석은 GameView가 주입하는 Callable(`check_seated` = `GameView.is_seated`, `force_seat` = `GameView.force_seat`)로 한다(`solve_throw`와 같은 방식). 주입이 없으면 전원 착석으로 보고 바로 다음 라운드로 간다.
- `speed_scale`은 MatchState 스냅샷에 실려 모든 화면이 같은 값을 본다. 이동 시뮬레이션은 방장만 하므로 실제 속도 적용은 방장 쪽 `PlayerView.simulate`(SPEED × 숙이기 × speed_scale)다.
- `MatchState.Phase.TABLE`은 enum 맨 뒤(7)에 추가했다. 기존 값(2=AIMING, 6=FINISHED)을 쓰는 시험·외부 도구가 바뀌지 않게 하려는 것이다.

## 좌표와 적중

1단위는 1m다. 방은 2026-10-28 도면의 ㄱ자이고 두 사각형의 합집합이다(`TableView.DART_HALL`, `LOUNGE`).
위쪽 **다트 홀** x −6.6~+6.6 · z −11.1~0.0, 아래쪽 **라운지** x −8.4~+13.6 · z 0.0~+9.0 ("좁다"는 요청으로 도면 비율을 유지한 채 1.5배로 넓히고, 그 뒤 두 번 더 넓혔다. 가구 크기는 그대로다).
**보호 레인**: 과녁 앞은 가운데 복도(x ±`LANE_HALF` = ±1.2)만 막는다. 레인 바깥 양옆은 뚫려 있어 걸어 들어가 구경하거나 방해할 수 있다.
**몸막 구역**(`TableView.BLOCK_ZONE`, 투척선 0.9~1.6m 앞): 레인 옆벽이 이만큼 끊겨 있다. 여기로 들어와 날아오는 다트를 몸으로 가로막는다 — 그 발은 0점이고 막은 사람은 스턴 + 방해 성공 보상을 받는다.
네모 카드 테이블 중심은 (0, 0, 4.4)·2.15 × 1.55m, 자리 4개는 TableView.SEATS에 고정한다. 바·NPC 자리·당구대·럼주통도 TableView 상수다.
과녁 중심은 (0, 2.9, −10.8), 실제 반지름은 BoardLayout.RADIUS × 2.5 = 0.75m다. 투척선(z = −3.6)에서 과녁 면까지 **7.2m**다.
방이 사각형이 아니므로 이동 한계는 `TableView.clamp_floor()`가 두 칸(`walkable_halls()`)의 합집합으로 처리한다.
카메라는 차례와 관계없이 로컬 캐릭터의 눈 위치와 마우스 방향을 따른다. 자기 턴에도 서서 이동·점프·숙이며 조준할 수 있다.
발사 원점은 방장이 소유하는 실제 발신자 캐릭터의 눈 위치다. 로컬 카메라 위치나 고정된 공용 원점을 원격 투척 판정에 사용하지 않는다.
다트는 벽(층 1 광선)보다 **사람 몸을 먼저** 본다(`game/dart/body_hit.gd` 캡슐 — F5 실제 경기와 F6 카드 라운드 시연이 같이 쓴다).
던진 사람은 빼고 보며, **몸막 구역 안에 선 사람만** 센다(던지는 칸에는 차례를 기다리는 사람이 몰려 서기 때문이다).
맞으면 거기서 비행이 끝나고 `MatchState.last_hit.victim` 에 맞은 사람 peer ID 가 실려 모든 화면이 같은 값을 본다.
과녁 크기(2.5배)와 높이(2.9m)는 원래 "앉은 자리에서도 던진다"는 규칙 때문이었다. 2026-10-28 도면에서 테이블이 라운지로 멀어졌지만
다트 홀 입구가 넓어 자리에서도 과녁이 보이기는 해서, 라운지 투척을 규칙으로 막았다(위 "권한과 통신").
투척 거리는 설계값 3.6m → (도면 적용) 2.0m → (방 1.5배) 3.15m → 3.6m → **7.2m** 로 바뀌어 왔다.
마지막 두 번은 "너무 가깝다"는 사용자 요청이고, 7.2m 는 **투척선을 두고 다트 홀을 과녁 쪽으로 3.6m 늘려서** 만들었다 —
투척선을 라운지 쪽으로 밀면 "다트 홀 안 + 투척선 뒤"라는 투척 규칙이 설 자리를 잃는다.
다트 힘은 거리를 따라가지만(아래 "충전") 과녁이 화면에서 차지하는 각은 절반이 되었다. 과녁 규격(2.5배·높이 2.9m)과
마우스 감도를 같이 손볼지는 **팀 확정 대기**다. 실제 규격(`art/board_spec.gd` 0.17m·1.73m)으로 바꿀지도 아직 팀이 정한다.
과녁 로컬 앞면은 XY, 법선 +Z, 다트 끝은 -Z다.
다트 루트는 방장이 확정한 궤적을 유지한다. 자식 `Visual`만 손 위치의 오프셋에서 시작해 비행 종료 시 루트에 합류한다.
조준·충전 중에는 카메라의 손/다트를 표시하고, 발사 후에는 비행 다트로 교체한다. 외형 오프셋과 꼬리 날개는 채점에 영향을 주지 않는다.

충전은 0~1로 포화한다. 속도는 DartConfig의 최소/최대 속도를 보간한다.
최대 세기는 현재 위치에서 조준한 과녁 좌표에 도착하도록 중력을 보정하며 낮은 세기는 더 아래로 떨어진다.
방장은 해석적 포물선을 1/120초 구간으로 나눠 환경 레이(마스크 1)를 검사하고, 과녁 평면 교차 시각은 해석적으로 계산한다.
캐릭터 레이어 2와 제한 벽 레이어 4는 다트 레이에서 제외한다.
과녁 내 착탄, 벽/바닥, 비행 제한의 시작점·종점·시간을 공유한다. 클라이언트 물리는 채점 근거가 아니다.

BoardScorer는 Node·입력·UI에 의존하지 않는다.
불 경계는 안쪽 불, 더블/트리플 경계는 특수 링, 각도 경계는 시계 방향 다음 섹터다.
Vector2 float32 경계의 반올림에는 정규화 1e-7 허용 오차를 적용한다.

## 개발자 모드와 보조 카메라

Main.developer_mode는 개발 빌드에서만 동작한다. `-- --normal`로 실행 시 자동 호스트·단축키·보조 화면을 끈다.
2026-11-22부터 실행 플래그 없이도 **ESC 개인 설정의 「개발자 모드」 토글**로 켜고 끈다(`Main.set_developer_mode`, 개발 빌드만).
켜면 방장 화면의 설정에 「개발자」 탭이 생긴다: **카드 시험대**(손패와 상관없이 아무 카드나 바로 사용 — `MatchController.developer_card` → `MatchCards.developer_play`,
진짜 사용 경로를 그대로 지나므로 시험대에서 본 것이 경기에서 보는 것과 같다)와 **경기 조작**(점수 직접 넣기·차례 끝내기·카드 효과 모두 지우기·투척선으로 옮기기).
치트는 모두 `multiplayer.is_server() and developer_enabled` 를 방장 쪽에서 다시 확인한다 — 클라이언트가 토글을 켜도 남의 경기를 바꾸지 못한다.
F3은 기존 시간 초과 함수를, F4는 시간 초과 후 기존 턴 시작 함수를 사용한다. 비행/정산 중 강제 변경은 무시한다.
HUD의 SubViewport는 Game.get_world_3d()를 공유하고 Camera3D만 추가한다.
각 캐릭터는 2~5번 시각 레이어 중 하나를 사용하며, 카메라는 자기 몸 레이어만 cull_mask에서 제외한다.
TextureRect와 안내 Label은 마우스 입력을 무시하고 SubViewport.gui_disable_input을 켠다.
숨길 때는 렌더 갱신도 끈다.

## 흐름도 시연 (2026-10-16)

`game/flow_preview/flow_preview.tscn`은 F6으로 실행하는 독립적인 로컬 청사진이다. `game_flow.gd`가 단계·분기·임시 카드 수량·목표 근접 순위를 소유하고 `flow_preview.gd`가 버튼 UI를 제공한다. 실제 경기·NetworkSession·백엔드에는 연결하지 않는다. 전체 순서와 팀원의 후속 연결 위치는 [GAME_FLOW_BLUEPRINT.md](GAME_FLOW_BLUEPRINT.md)를 따른다.

2026-10-25부터 카드는 `CardHandRules`가 손패를 계산한다. 라운드 시작 전 7장까지 채우고, 쓴 만큼만 받는다. 흐름에 특수 합동 라운드(`JOINT_ROUND`)와 조준 중 다른 참가자의 방해(`jam_<번호>`) 분기가 있다. 카드 효과 수치는 아직 적용하지 않는다.

## 아트 폴더 (2026-10-25)

`art/`는 디자인 담당이 소유한다. `art/pub/pub_builder.gd`가 `mesh_kit.gd`, `board_spec.gd`, `characters/character_factory.gd`로 `art/pub/pub.tscn`과 `art/characters/chr_*.tscn`을 생성한다. 생성물은 직접 편집하지 않는다.
`art/showcase/showcase.tscn`은 펍을 인스턴스로 불러 카메라·조준·3발·연산 카드 예시를 보여 주는 F6 데모다. 점수는 `BoardScorer.score(BoardSpec.to_board_point(오프셋), BoardLayout)`로 팀 채점을 그대로 쓴다. 별도 채점 규칙은 없다.
아트 다트판은 실제 규격(반지름 0.17m, 중심 높이 1.73m, 투척 거리 2.37m)이고 실제 경기 과녁(2.5배, 높이 2.9m)과 다르다. 캐릭터 정면은 +Z다. 상세: `art/README.md`, `docs/ART_DIRECTION.md`.

## 실제 경기 외형 연결 (2026-10-26)

- **방**: `TableView`(`game/table/table.gd`)는 충돌 상자만 만든다(바닥·벽·천장·제한 벽·테이블·바·주크박스·스툴 3개 = StaticBody3D 13개, 메시 없음). 보이는 펍은 `pub_builder.gd` → `art/pub/game_room_builder.gd`(조립표) → `art/pub/room/*.gd`(구역 모듈, 지도 `art/pub/room/README.md`)가 TableView 상수를 읽어 만든 `art/pub/pub_game.tscn`이고 `table.tscn`의 자식 `Pub`으로 붙는다. 방 루트의 `layout_signature` 메타가 `TableView.layout_signature()`와 다르면 시작 때 경고, `test_game_look` 실패. 화면이 있을 때만 `StaticBatch`로 정적 메시를 묶는다.
- **과녁**: `BoardView`가 `BoardArt.build(Face, layout.numbers, BoardLayout.RADIUS, …)`로 그린다. 카드로 숫자 배치가 바뀌면 `show_layout()`이 다시 그린다. 채점은 그대로 `BoardScorer`.
- **캐릭터**: `PlayerView._dress()`가 `PlayerLook.character(seat)`를 `Model`로 붙이고 180° 돌린다(캐릭터 +Z 정면). `CharacterRig`가 피벗(LegL/LegR/Body/ArmL/ArmR/Neck)을 돌려 서기·걷기·숙이기·앉기·점프·조준·던지기를 만든다. 몸짓은 각 화면에서 위치·자세·속도로 계산하며 네트워크로 보내지 않는다. 충돌 캡슐·눈높이·속도는 바뀌지 않았다.
- **다트와 오른손** — F5 경기의 내 오른팔은 승인 모델에서 가져와 독립된 3D 세계(`first_person_hand_view.tscn`)에 두고, 그 세계 카메라를 내 눈 자리(경기 카메라와 같은 시야각)에 둬 HUD 아래에 그린다(`first_person_hand_view.gd`). 팔 뼈는 `fp_arm_ik.gd`(어깨 고정·팔꿈치 한 평면 굽힘), 몸짓 곡선은 `fp_throw_motion.gd`(차징 = 손을 눈 쪽으로 당겨 팔꿈치 굽힘 · 놓기 = 팔꿈치·손가락 펴짐 · 내림 · 다음 다트 쥐고 올라옴). F6 카드 라운드의 팔(`first_person_arm.gd`, `ik_driven` 꺼짐)은 예전처럼 모델을 다트에 맞춘다. `GameView.FIRST_PERSON_HAND_3D`를 끄면 `art/characters/dart_hand/`의 2D 손을 쓴다. 로컬 투척 때 손에 보인 촉의 화면 자리·깊이를 경기 세계로 그대로 옮기고(2D 손은 깊이 0.55m) 투척 이벤트로 상대 캐릭터의 3D 모션을 재생한다. 비행 다트 깃은 던진 사람 색이며 과녁에 꽂힌 외형은 2.2배 크기로 보인다. 2026-11-29 저녁: 팔은 손목 먼저 정하는 IK(손목 관절 범위 굽힘·폄 40° · 엄지쪽 10° · 새끼쪽 20°, 넘치는 몫은 어깨 자리가 흡수 · 비틀림은 아래팔)이고, 손가락 마디는 관절 중심 둘레 회전(`approved_dart_grip._turn_part`)으로 굽혀 면이 말리지 않는다.
- **카드 충전 라운드 연출(2026-10-31 늦은 밤)**: `game/table/deck_show.gd`(`GameView.deck_show`)가 스냅샷이 CARDS 단계로 들어올 때마다 테이블 가운데 덱으로 돌아옴 → 섞기(`ShuffleMotions`, 방식 = `match_id + 라운드`) → 한 바퀴씩 나눠 주기를 재생한다. 새 카드는 `SeatCards.hold()`로 숨겼다가 날아와 닿을 때 `release()`로 뒤집혀 나타난다. 화면이 있을 때만 만들고(헤드리스 서버엔 없음) 규칙·네트워크는 건드리지 않는다. 손님 화면 확인 = `tests/run_deck_show_remote.py`.
- **방 크기(방 넓히기 v4 → 2026-11-07)**: 다트 홀 13.2×12.5 m(11-02 과녁 7.2m · 11-07 다트 머신 자리 1.4m), 라운지 22×9 m, 층고 4.8 m(`TableView` 상수). 바 끝 냉장고는 `BAR_FRIDGE_AT`(장식 충돌 `decor_blocks()`). 네온 오락실(`game/lounge/arcade/arcade_room.gd`)은 펍 그림에서 `Bar·NpcCorner·PoolTable·Barrels·PubOnly·Windows` 묶음을 빼고(`LoungeWorld.ARCADE_SKIP`) 같은 자리에 주스 가게·가챠·농구·인형뽑기 코너를 세운다. 움직이지 않는 오락실 메시는 `Static` 아래 모아 `StaticBatch`로 묶는다.
- **아수라장 다트 머신(2026-11-07)**: 그림 `art/dart_machine/dart_machine.gd`(`TableView.machine`, 펍/오락실 스킨 `set_machine_skin`). 과녁 모양 계산은 `game/board/board_chaos.gd` 한 곳(순수 계산, age → 회전각·벌어짐·셔터) — `MatchCards.landing_points`(방장 점수), `BoardView.show_chaos`(`Face/Spin/SectorGroup0~4`), `DartMachine.show_chaos` 가 같은 값을 쓴다. 효과 시작 시각은 `MatchCards._chaos_from`, 스냅샷에는 age 만 싣는다(`MatchController.chaos_shape`). 꽂힌 다트는 `BoardView.pin/clear_pins`.
- **빈자리 숨기기(2026-11-07)**: `RoomState.shown_seats()` → `TableView.show_seats()` 가 `SeatMat/SeatRug/SeatStool/SeatLabel_n` 을 숨긴다. `Seat` 로 시작하는 노드는 `StaticBatch` 에서 빠진다.
- **오락실 기계 조종(2026-11-07)**: 방장 `GameView._physics_process` → `LoungeWorld.steer_machine` → `ArcadeRules.steer`(인형뽑기 WASD). 농구 보정 `ArcadeRules.assist_throw`, 림 `ball_moved`, 가챠 굴러 나옴 `_step_gacha`.
- **칠판·HUD**: `GameView._chalk_text()` → `TableView.set_chalk_scores()`가 과녁 왼쪽 칠판에 점수를 쓴다. HUD·대기실은 `PubTheme.build()`를 쓴다.

## 유지한 기존 파일 (실제 경기)

카드/얼굴 효과와 TrajectoryPreview 등 이전 계획의 파일은 남아 있지만 현재 경기에서 활성화하지 않는다.
새 확장 시스템, 외부 에셋, 전역 매니저를 추가하지 않았다.

## 검증

`tests/run_multiplayer.py`: 실제 2·3·4인 로비·시작·로딩·최대 인원·중도 접속·이탈·방장 종료.
`tests/run_first_idea.py`: 실제 이동·입력 소유권·착석·5라운드·동일 채점·중복·재경기·20초 시간 초과·봇 교체.
`tests/test_rules.gd`: 표준 과녁의 정확한 경계·실패·상태 왕복.
`tests/test_throwing.gd`: 충전 포화·입력 취소·운동식·Dart Scene 종점.
`tests/test_prototype.gd`: 실제 자동 입장과 봇/카메라, 개발자 키, 서버 물리/제한 구역, 충돌/실패·시한 경쟁·순위,
봇의 기립→투척선 도착→3발 투척(판정 원점이 투척선)→자리 복귀.
`tests/render_first_idea.gd`: 실제 D3D12 렌더링과 입력 이벤트, 봇 화면 변화·비행·결과·노트북 크기 저장.
`tests/test_game_flow.gd`: 흐름도 시연의 2·3·4인 완주, 손패 7장 보충·카드 사용·방해·합동 라운드.
`tests/test_art_showcase.gd`: 아트 쇼케이스의 투척·채점·카메라·HUD 입력, `-- --render`로 네 시점 렌더.
`tests/test_game_look.gd`: F5 외형 연결 — 방 서명·충돌 없는 방·칠판·관절 몸짓·렌더 레이어·과녁 숫자 재배치·다트 색/크기.
`tests/render_game_look.gd`: 실제 F5 장면 10장 + 던지기 낱장 30장(`output/game_look/`).

## 승인 캐릭터의 모션 보정 (2026-11-19)

승인 캐릭터는 23개 게임용 클립과 발목 가중치를 GLB 내보내기 마지막에 적용한다. 원본 Walk, Sit_Down, Sit_Idle, Stand_Up 클립은 내보낸 데이터를 보존한다. `CharacterPoseLayer`는 팔 동작과 시선 등 게임 입력을 합친 뒤 승인 모델 전용 `character_pose_safety.gd`를 실행해 손목, 팔꿈치 위치, 목과 다리를 조정한다. 넘어짐에서는 `Ragdoll`이 물리 뼈 결과와 일어나기 보간 뒤에 같은 보정을 적용한다. 승인 모델의 물리 조각은 가슴과 양발을 포함한 13개다.

## 꾸미기 캐릭터 3안 — 준·솜·온 (2026-11-27) · 인형 + 헤어 부품 (2026-11-28 v3 · v4 · v5 · v6)

꾸미기 칸 `character`(0 기본 · 1 준 · 2 솜 · 3 온)와 `hair`(0 캐릭터 기본 · 1 웨이브 · 2 삐죽 숏컷 · 3 단발 · 4 짧은 곱슬 · 5 스포츠 컷 · 6 포니테일 · 7 올림머리, `player_outfit.gd SLOTS`)가 `art/characters/character_looks.gd`를 부른다. 승인 모델(`approved_player.tscn`) 하나를 그대로 쓰고 **메시만 갈아 끼운다** — 뼈·키·충돌 캡슐·눈높이·자리·판정은 그대로다. 옛 저장(칸 없음)은 0으로 읽는다. 값표(`PlayerWallet.PRICES`)는 두 칸 모두 0(공짜). `dress`는 캐릭터를 먼저 입히고 그 위에 모자·안경 같은 소품을 올린다. `undress`는 원래 메시로 돌리고 조각(`CharacterParts`)을 뗀다.

- **인형 = 캐릭터**: Body 의 머리 면(승인 모델에 곱슬이 조각된 6만 면)을 **새 각진 로우폴리 머리**(약 2천 6백 면 — 민머리 두개골 + 눈·눈동자·코·귀·입·눈썹 조각)로 통째로 바꾼다(`_doll_head`). 모양은 `character_look_data.res heads`에 캐릭터마다 구워져 있고(얼굴형 `FACE` 포함), 게임은 색(`LOOKS`: skin·brow·mouth)만 정점 색으로 칠한다. 목 이음새 정점은 승인 모델 것을 그대로 베끼고(뼈 가중치·법선), 나머지는 머리 뼈 하나에 붙는다. 재질은 몸과 같은 피부 셰이더(`vertex_paint`) — 목 면은 단색 피부(`all_skin`)라 이음새에 밝기 띠가 없다.
- **v4(11-28 시안 피드백)**: 인형 귀 뒤·목덜미를 깎았다(두개골 밑선 아래를 잘라 목기둥과 합침). 헤어는 두께를 옆 1~1.5 cm · 위 2.5~3.5 cm 로 키우고(꼭대기 상한 1.835 m) 점·대각선·다발 결·이마선 톱니를 불규칙하게 했다.
- **v5(11-28 저녁 피드백)**: 민머리 뒤통수를 두개골 모양에서 **둥근 인형 뒤통수**로 바꿨다(`hair_geo.py _round_back` — 위에서도 옆에서도 타원 호, 가장 튀어나온 곳 3.5 cm 줄임, 아래는 목으로 공처럼 말려 들어감). 뒤쪽 세로줄을 한쪽 3 → 8개로 늘려(인형 머리 약 2천 6백 면) 각이 덜 진다. 헤어 두께는 ×1.15, 뒤통수 자리에 5 mm 더.
- **v6(11-28 밤 피드백 — "점이 많아 자글자글" → 면 줄이기 시안을 보고 "승인 원본으로 · 각이 얼굴을 구성하는 게 포인트")**: 얼굴은 **승인 머리 면 그대로**(머리카락 면만 빼고 매끈한 선으로 잘라 오른쪽 반을 거울로 붙인 정확한 대칭), 두피는 v5 둥근 인형 머리 위에 고른 점으로 새로 잇고, 귀는 승인 귀 전체를 두피 위에 얹는다. 법선은 승인 모델과 같은 넓이 가중 평균. 머리 하나 약 2만 6천 면 · 정점 1만 5천(나눠 쓰는 정점 — 자료 `heads` 에 `i` 삼각형 번호 · `w` 뼈 가중치 원본 정점 키). 면 줄이기(QEM)는 큰 판이 무너져 버렸다. 새 헤어 7번 **올림머리**(`bun` — 왼쪽 뒤 귀 높이 똬리 + 머리끈 + 옆으로 넘긴 앞 볼륨)가 솜 기본.
- **헤어 = 부품**: 인형 위에 얹는 닫힌 덩어리(`parts` kind `hair`). 어느 캐릭터에나 끼우고 색은 그 캐릭터 머리색. 기본 헤어는 `HAIR_OF`(기본 인형 = 웨이브 · 준 = 삐죽 · 솜 = 올림머리(v6, 단발은 꾸미기에서) · 온 = 곱슬). 기본 캐릭터 + 헤어 0 은 승인 모델 그대로(인형을 쓰지 않는다), 다른 헤어를 고르면 기본 인형(승인 옷·승인 색).
- **캐릭터마다 다른 것**: 인형 얼굴형(`FACE`: 턱·턱끝·볼·코 길이·코 폭 — 목 앞 면은 게임이 같은 식으로 민다), 눈썹 모양, 피부·머리·눈썹·입 색(`LOOKS`), 체형(솜 = 가슴·허리·골반 · 온 = 몸통·상완), 옷 조각(소맷단·깃·탭…). 손은 셋 다 손바닥 좌표에서 두께 1.35배(`HAND_THICKEN`).
- **모자**: 모자 5종은 승인 모델 머리에 맞춰져 있다 → 모자를 쓰면 `_under_hat()`이 이마~정수리 아래 띠(1.72~1.785 m) 헤어를 승인 모델 옛 머리 바깥선(`HAT_FIT_OUTLINE`)에 맞추고(좁으면 부풀리고 넓으면 좁힌다 — 모자 띠를 뚫지 않게) 그 위는 눌러 모자 속에 넣는다.
- **1인칭 팔**: `first_person_arm.gd`가 캐릭터 메시를 먼저 입힌 뒤 오른팔 면만 골라낸다(인형 머리·헤어 면은 머리 뼈라 빠진다) → 피부·소매·두툼한 손이 3인칭과 같다.
- **캐시 키**: 원본 메시·스킨의 **파일 경로**(`_resource_key`). 객체 번호로 하면 장면을 다시 읽을 때 번호가 바뀌어 입힐 때마다 메시를 또 만들었다(2026-11-28 실측: 미리 만든 뒤에도 입히기 30~70 ms → 경로 키로 0.2~0.4 ms).
- **자료 다시 만들기**: 저장소 밖 도구 `character_assets/character_looks_20261127/`(README · `hair_geo.py`). 게임 실행에는 필요 없다.

잰 값(노트북 MX450, 2026-11-28 · 헤드리스 — 정점은 v5, 처음 만들기·갈아입기 시간은 v4 측정):

| | 정점(몸 전체, 헤어 포함) | 드로우콜 | 처음 만들기 | 갈아입기(캐시) |
|---|---|---|---|---|
| 기본(승인 모델) | 77,718 | 9 | — | — |
| 준 | 61,087 | 10 | 25 ms | 2.6 ms |
| 솜 | 65,371 | 10 | 65 ms | 2.8 ms |
| 온 | 66,985 | 10 | 60 ms | 2.8 ms |

- 인형 머리가 승인 머리(3만 3천 정점)보다 가벼워(v5 7천 9백 → v6 1만 5천 — 승인 얼굴 면을 그대로 써서 늘었다) 캐릭터 몸 전체가 v2보다 1만 1천~1만 7천 정점 적다. 헤어 조각은 4천 3백(스포츠 컷)~1만 4천 6백(곱슬) 정점(v4 에서 볼륨·다발을 늘려 v3보다 조금 많다).
- 처음 만들기는 타이틀 화면 `asset_warmup.gd → CharacterLooks.prewarm_step()`이 일꾼 스레드로 미리 한다 — 캐릭터 3안 × 파츠 4 + 기본 인형 몸 + 조각 메시(캐릭터 4 × 헤어 7 × 모자 벗음·씀) · 약 200프레임·1.4초 · 메인 스레드 일은 첫 장면 읽기 한 번(약 60 ms) 말고는 12 ms 아래(v5 실측). v6 창 모드 실측: 170프레임·2.9초 · 메인 스레드 합계 286 ms · 가장 긴 한 번 95 ms. 미리 만든 뒤 아무 캐릭터·헤어를 입혀도 새로 만드는 메시가 없다(입히기 0.2 ms 이하).
- 경기 중(봇 4명 모두 캐릭터, v2 잰 값): 평균 13.7 ms(73 fps) — 기본 차림 14.2 ms와 같다.
- **알려진 멈칫**: 꾸미기 방에서 새 캐릭터를 처음 골라 나올 때 1인칭 팔을 새로 만드느라 약 0.1초(`first_person_arm._extract_right_arm` — 몸 4만 6천 정점에서 오른팔 면 고르기 + 손가락 셰이프 3개). 캐릭터마다 한 번이고 그다음은 캐시(`_right_arm_meshes`). 이번 작업 전에도 0.11~0.14초였다. 줄이려면 고른 면 번호를 원본 메시 기준으로 캐시하거나 타이틀에서 미리 만든다.

### 새 메시(2026-12-01 재제작)

준·솜·온은 승인 모델의 점을 미는 대신 **새로 짠 메시**를 쓴다. 자료 = `character_look_data.res` 의 `clean`(머리·목 한 장 · 팔·손 · 상의 · 바지 · 깃·소맷단 · 새 헤어 3 · 대머리 두피 · 손 모양 · 굽힌 팔 모양). 조립은 `character_looks.gd` 의 `_clean_head/_clean_arms/_clean_cloth/_clean_parts`, 목 잇기 조각 3장은 `_blank` 로 비운다. 기본 캐릭터는 헤어 0 이면 승인 모델 그대로, 다른 헤어·대머리를 고르면 새 머리를 쓴다. 위 절의 v6 인형 머리 조립은 자료에 `clean` 이 없을 때의 예비 길로 남아 있다. 뼈·애니메이션·소켓·충돌은 그대로다.

- `character_joints.gd`(SkeletonModifier3D, 뼈대의 맨 뒤 자식): 팔꿈치·아래팔·손목·골반·무릎 보조 뼈(`jx_*`)를 실행 중에 붙이고, 원래 뼈를 읽어 굽힘·비틀림을 나눈다. 원래 뼈에는 쓰지 않는다.
- `character_hand_shapes.gd`: 관절에서 굽혀 구워 둔 손 모양과 굽힌 팔 모양(블렌드 셰이프). 1인칭은 가까운 두 모양만 섞는다.
- `character_seat_pose.gd`: 앉은 다리·윗몸·손. `CharacterPoseLayer.seat_pose` 로 불린다. 발 높이는 `RoomKit.SEATED_SOLE_DROP`(0.319m)과 같다.
- `outfit_extras.gd` + `outfit_clay.gd`: 꾸미기 소품 31개. 입은 메시의 바깥선을 재서 얹고 소품 하나 = 메시 하나. 칸 `ears·neck·waist·back` 이 새로 생겼다.
- 삼각형(몸 전체): 준 95,326 · 솜 101,044 · 온 98,538.
- **목과 옷(2026-12-24)**: 목에 붙는 밴드 조각이 네 캐릭터 모두에 있다(`clean.extras`, 기본 캐릭터는 이 조각 하나만). 기본 캐릭터의 목은 `_soften` 이 밑동 자리(`clean.neck_tuck`)와 뼈 무게(`clean.neck_weights`)를 바꿔 끼운다. 정점 수가 다른 모델이면 아무것도 바꾸지 않는다.
- **꺾인 모서리(2026-12-25)**: 코와 아랫입술의 모서리는 면마다 점을 따로 갖는다(같이 쓰면 빛이 옆 면으로 번져 톱니처럼 보인다). 준 · 솜 · 온은 `clean.heads` · `clean.balds` 안에 이미 나뉘어 있고, 기본 캐릭터는 `_split_edges` 가 `clean.edge_split` 표를 보고 맨 뒤에 점을 붙인다. 붙인 뒤의 점 개수가 `approved_head_parts.res` 와 같아야 눈꺼풀과 표정이 붙는다.
