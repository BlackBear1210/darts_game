# 2027-01-02 · 영어

- **새 한국어 문구를 쓰면 `lang/en.po` 에 영어도 넣는다.** 빠뜨리면 `tests/test_language.gd` 가 파일과 줄 번호를 알려 주며 실패한다. 고치는 법은 `lang/README.md`.
- 코드의 한국어를 영어로 바꾸지 않는다. 판정 코드와 네트워크가 그 한국어를 그대로 쓴다.
- `draw_string` 으로 그리는 글자만 `tr(…)` 로 감싼다. 키 그림을 끼우려고 나누는 글은 나누기 전에 감싼다.
- 영어는 한국어보다 길다. 칸이 정해진 곳(전단지 · 칠판 · 점수판 이름)은 글자를 줄여 맞춘다. 새 칸을 만들면 `tests/render_language.gd` 로 찍어 본다.
- 카드 그림이나 카드의 영어 이름을 바꾸면 `python lang/make_card_art.py` 로 영어 그림을 다시 만든다.

---

# 2027-01-01 · 플레이 기록 통계

- **출시한 뒤에는 기록 이름(`card:used:…`)과 카드 id 를 바꾸지 않는다.** 바꾸면 예전 기록과 이어지지 않는다.
- 보내는 것을 늘리면 묻는 창 글(`ui/stats_question.gd WHAT`)과 설정 설명도 같이 고친다. 이름 · 계정 · 채팅은 보내지 않는다.
- 기록 이름에 시각 · 좌표 · 사람 번호를 넣지 않는다. 그런 값은 `value` 로 보낸다. 한 사람이 하루 500개까지다.
- 에디터로 켠 게임과 시험은 보내지 않는다. 확인은 내보낸 게임으로 한다.

---

# 2027-01-01 · 실행 파일 이름 · 버전

- 새 판을 나눠 줄 때마다 `project.godot` 의 `config/version` 을 올린다. 내보내기 설정의 버전 칸은 비워 둔다(비우면 이 값을 쓴다).
- 저장 폴더 이름(`custom_user_dir_name`)은 게임 이름과 상관없다. 이름을 바꿔도 이것은 그대로 둔다.

---

# 2027-01-01 · 튜토리얼

- **조작이나 카드 규칙을 바꾸면 `game/tutorial/tutorial.gd` 의 글도 같이 고친다.** 단계는 `Step`, 글은 `_show`, 나눠 주는 카드는 `BOT_CARDS` · `SELF_CARDS`.
- 튜토리얼에 줄 카드는 걸린 것이 바로 보이고 숫자 칸을 따로 고르지 않는 것만 넣는다.
- 경기 규칙은 `RoomSettings.tutorial` 일 때만 달라진다: 차례를 `MatchController.tutorial_turn` 이 열고, 시간 초과 · 봇 카드 · 카드 나누기 · 다음 차례로 저절로 넘어가기가 없다.
- 자동 시작은 `app/main.gd _offer_first_tutorial`. 시험(`--script`)과 개발자 모드에서는 뜨지 않는다. 다시 보려면 메뉴에서 연다.

---

# 2027-01-01 · 토큰 저장

- **`user://` 저장은 `app/save_file.gd` 로만 쓴다.** `ConfigFile.save` 로 바로 덮어쓰면 그 순간 꺼졌을 때 파일이 비어 버린다.
- **출시한 뒤에는 저장 경로(`DARTY/saves/…/wallet.cfg`)를 바꾸지 않는다.** 스토브 런처가 지워진 파일로 보고 플레이어의 저장을 지울 수 있다(스토브 문서).
- 계정에 딸린 값(토큰 · 산 물건 · 차림)은 지갑 파일에, 이 PC 에 맞춘 값(화질 · 소리 장치)은 설정 파일에 둔다. 클라우드에는 지갑만 올린다.
- 스팀판을 만들 때: 지갑을 읽기 전에 `SaveFile.account = "steam/<SteamID64>"`. Auto-Cloud 는 `WinAppDataRoaming` · `DARTY/saves/steam/{64BitSteamID}` · `*.cfg`.

---

# 2027-01-01 · 켜질 때 멈춤

- **`load_threaded_request` 의 셋째 값(`use_sub_threads`)을 켜지 않는다.** 켜면 내보낸 게임이 가끔 켜지다 멈춘다. 빨라지지도 않는다.
- 파일 읽는 방식을 바꾸면 내보낸 게임을 20번 넘게 켜 본다. 한 번에 하나씩 켠다. 여러 개를 함께 켜면 느린 것과 멈춘 것을 구분할 수 없다. 새로 만든 exe 의 첫 실행은 백신 검사로 늦으니 뺀다.

---

# 2026-12-31 · 스토브판에 인터넷 방 합치기

- 스토브에 올릴 판은 **`stove_extension/export_stove.py` 로만** 만든다. 내보내기 창에서 "Stove Client" 를 누르면 인터넷 방과 연결 파일이 빠진다.

---

# 2026-12-31 · 방해 카드가 받는 즉시 켜지게

- **카드가 언제 켜지는지는 두 가지로 정해진다**: `CARDS` 의 `timing` 과 `card_catalog.gd AT_ONCE_EFFECTS`. 화면이나 조작을 방해하는 카드를 새로 만들면 목록에 넣는다. 다트를 던질 때만 뜻이 있는 카드는 넣지 않는다.
- 정전은 `card_screen_effects.gd in_dark` 하나로 정한다: 내가 받았거나, 던지는 사람이 받았거나(2027-01-02).
- 켜져 있는지는 `card_effects` 만 본다. 화면 쪽에 "내 차례일 때만" 조건을 다시 넣지 않는다.
- 라운드나 경기가 끝나는 길을 새로 만들면 `cards.end_round()` 를 부른다. 안 부르면 결과 화면에 전단지가 남는다.

---

# 2026-12-30 · 인터넷 방 (에픽 EOS)

- **플러그인을 `다트-/addons/` 에 넣지 않는다.** 자동 실행 노드가 15개라 플러그인이 없는 팀원에게 오류가 난다. `eos_test/export_game.py` 가 복사본에만 넣는다.
- `app/eos_keys.cfg` 는 git 에 올리지 않는다. 키가 든 묶음은 팀원에게만 준다.
- 방이 끝나면 플러그인이 `multiplayer_peer` 를 비운다. `eos_room.gd lost` 를 받은 자리에서 바로 닫아야 한다. 미루면 경기 화면이 빈 연결에 신호를 보낸다.
- 자주 보내는 신호에 `unreliable_ordered` 를 쓰지 않는다(`docs/개발_주의사항_렉과_핑.md`).
- 상세 = `작업기록/2026-12-30_인터넷_방_EOS.md`.

---

# 2026-12-30 · 스토브 연결 파일

- **연결 DLL 은 게임 폴더 밖 `stove_extension/` 에 있다.** `다트-/addons/` 로 옮기지 않는다 — 모든 판이 켤 때마다 읽게 된다.
- `app/boot.gd` 에서 `stove_gate.gd` 를 preload 하지 않는다. 스토브판에서만 `load` 한다.
- SDK 는 `stove_gate.gd _exit_tree` 에서 끝낸다. `quick_exit.gd` 가 그 뒤에 바로 끝내서 DLL 쪽 정리는 불리지 않는다.
- `app/stove_keys.cfg`(게임 번호 · 키)와 `BaseSDK.dll` 은 git 에 올리지 않는다. 저장소가 공개다.
- 상세 = `작업기록/2026-12-30_스토브_연결파일.md`, 쓰는 법 = `stove_extension/README.md`.

---

# 2026-12-29 · 끌 때 멈춤 · 메뉴 모양 · 나눠 쓰는 그림

- **메뉴 모양은 스티커 하나다.** 색 · 글꼴 · 판은 `ui/ui_look.gd`, 부품은 `ui/sign_parts.gd`. 정해진 낱말을 더하려면 `sign_parts.gd WORDS` 에 글자와 크기를 한 줄 적는다(그림은 필요 없다).
- **끌 때 멈춤은 엔진 4.6.3 버그**다. `app/quick_exit.gd` 가 끄는 순간을 막는다. 엔진을 4.7 이상으로 정하기 전에는 지우지 않는다.
- **라운드하우스 모델의 그림은 `art/environments/roundhouse/_textures/` 한 벌이다.** GLB 에는 모양과 재질만 있다. 그림이 속에 든 새 GLB 로 바꿀 때는 그 모델만 `embedded_image_handling=2`(`art/README.md`).
- `--script` 로 켜는 도구는 `boot.tscn` 을 거치지 않아 바로 끄기가 없다. 그런 도구가 끌 때 멈추면 이 버그다.
- 상세 = `작업기록/2026-12-29_끌때멈춤확인_메뉴모양없앰.md`.

---

# 2026-12-24 · 면 뭉개기 · 최적화 · 코드 정리

- **경기 중 처음 나오는 소품은 미리 만든다.** `prewarm_step()` 을 만들어 `app/asset_warmup.gd _prepare_rest` 에 더한다. 갑자기 뜨는 큰 글자는 `ui/text_warmup.gd TEXTS` 에 더한다.
- **끌 때 할 일은 `_exit_tree` 에만 넣는다.** `app/quick_exit.gd` 가 그 뒤에 바로 끝내므로 `NOTIFICATION_PREDELETE` 는 불리지 않는다. 엔진을 4.7 로 올리면 이 파일을 지워도 된다.
- 새 꾸미기와 소품은 면마다 빛을 따로 받게 하지 않는다. `outfit_clay.gd` 로 만들면 이웃한 면이 저절로 이어진다.
- 캐릭터 자료 `.res` 세 개와 소품 `.res` 는 디자인 담당 PC 의 도구로 굽는다. 손으로 고치지 않는다.
- **상의마다 목밴드 조각이 있다**(`outfit_shirts.gd ROLES` 의 `neck`, 기본 캐릭터와 온은 이번에 생겼다). 새 무늬 옷을 만들 때 `neck` 색을 같이 정한다. `clean.neck_tuck` · `clean.neck_weights` 는 승인 모델의 정점 번호로 적혀 있으므로 모델을 다시 내보내면 함께 다시 굽는다.
- **그림자를 만드는 등을 새로 달면 `shadow_normal_bias` 를 `table.gd SHADOW_LIFT` 로 맞춘다**(방 안의 등은 `_prepare_pub` 이 저절로 맞춘다). 엔진 처음 값으로 두면 얼굴에 비늘 같은 점무늬가 생긴다.
- 기본 캐릭터 머리의 점 개수는 `clean.edge_split` 만큼 늘어난다. 그 표와 `approved_head_parts.res` 는 늘 같이 굽는다.
- `_build_…` · `_move_…` · `_act_…` · `_fidget_…` 함수는 이름을 글자로 이어 부른다. 안 쓰는 것처럼 보여도 지우지 않는다.
- 상세 = `작업기록/2026-12-24_면뭉개기_최적화_코드정리.md`.

---

# 2026-12-24 · 의상 · 꾸미기 (새 의상 14개)

- **꾸미기 번호는 네트워크와 저장 파일로 간다.** 새 물건은 `player_outfit.gd SLOTS` 의 그 칸 맨 뒤에만 붙이고 `player_wallet.gd PRICES` 도 같은 자리에 값을 더한다. 중간에 끼우면 남의 차림이 바뀐다.
- 버전이 다른 게임끼리 만나면 옛 게임에는 새 의상이 그 칸의 옛 마지막 물건으로 보인다(오류는 아님). 같이 시험할 때는 모두 새로 받을 것.
- **머리에 붙는 것은 자리를 숫자로 적지 말고 `outfit_head.gd` 로 잰다.** 머리와 얼굴은 `Body` 아래 조각(`BodyHead` · `BodyFace`)이라 `Body` 만 재면 틀린다.
- 뼈 자리를 `get_bone_global_pose` 로 바로 읽으면 몸짓 층이 빠진 자세가 나올 수 있다. 그려진 자리가 필요하면 `BoneAttachment3D` 를 쓴다(꾸미기 방 시계 그림이 이것 때문에 어긋났다).
- 다트 재질은 `art/props/faceted/dart_*.res` 메시 안에 있다. 각진 메시에 외곽선을 부풀려 두를 때는 `ui/dart_cursor.gd _shell` 처럼 이어진 껍질을 따로 만든다(그냥 부풀리면 조각조각 벌어진다).
- 상세 = `작업기록/2026-12-24_의상_꾸미기_각살리기_새의상.md`.

---

# 2026-12-24 · 경기를 망치던 버그 네 개

- **차례인 사람이 무언가 하는 새 기능**을 만들면 방장 쪽에서 `controller.note_activity(peer_id)` 를 부른다. 안 부르면 그 조작만 하는 사람은 자리를 비운 것으로 센다(걷기 · 시점 · 카드 · 던지기 · 일어서기는 이미 부른다).
- 차례 시간을 바꾸는 코드는 `_turn_end` 와 `_full_turn_end`(자리 비움으로 줄이기 전의 끝)를 함께 본다. `cut_timer` 처럼.
- 과녁 묶기(`punish_target != 0`)는 다트 단계를 빌려 쓴다. 사람이 나가는 처리를 `sync_roster` 에 더할 때 라운드 규칙보다 먼저 갈라야 한다.
- 화면 갱신 함수(`_process` 에서 부르는 것) 안에서 방장에게 요청을 보낼 때는 "없음"을 뜻하는 −1 끼리 같아지는 조건이 없는지 볼 것.
- 상세 = `작업기록/2026-12-24_앉은채던지기_방장나가기_자리비움_벌칙이탈.md`.

---

# 2026-12-23 · 겹침 막기 · 손바닥으로 밀기

- **사람끼리 떼어 놓는 곳은 `body_space.gd part` 하나다.** 방장 루프 끝과 손님 `_predict_local` 에서 같은 셈으로 부른다. 플레이어의 `collision_mask` 에 플레이어 층(2)을 넣지 말 것 — 끼고, 머리 위에 올라서고, 손님 화면이 떨린다.
- **사람을 옮기는 새 기능**은 `knockback` 이나 `velocity` 로 옮기면 저절로 떼어진다. 일부러 붙어야 하는 장면(업기 · 끌고 가기)을 만들면 `_counts` 에서 빼야 한다.
- 봇이 어떤 자리로 걸어가는 코드는 `BotDriver.arrived` 대신 `BodySpace.reached` 를 쓴다. 그 자리에 사람이 서 있으면 영영 도착하지 못한다.
- 던지는 사람 앞에 겹친 사람은 **옆으로** 비킨다(`_clear_lane`). 앞으로 밀면 다트 길 위에 남는다. 던지는 사람이 걸어와 붙은 몫도 마찬가지다.
- **밀기**(`shove.gd`)의 거리 · 간격 · 세기는 파일 위쪽 숫자다. 밀리는 거리 = 세기² ÷ 18. 닿는 때 `TOUCH_AT` 을 바꾸면 `card_motion.gd SHOVE_TOUCH` 와 `push_palm` 도 같이 바꾼다.
- 뒤에서 읽은 장면(`load_threaded_get`)을 바로 `instantiate()` 하지 말 것. 스크립트가 덜 읽힌 채 넘어올 수 있다 → `AssetWarmup.scene(경로)` 를 쓴다.
- 상세 = `작업기록/2026-12-23_겹침막기_밀기.md`.

---

# 2026-12-23 · 디테일 다듬기 (테두리 빛 · 몸짓 탄력 · 관중 · 원판)

- **캐릭터 재질을 새로 만들면** `character_rim.gdshaderinc` 를 넣고 `RIM = rim_edge(…)` 를 적는다(안 넣으면 그 부분만 어둡게 묻힌다). EMISSION 으로 바꾸지 말 것 — 정전 때 혼자 빛난다.
- **감정표현 몸짓의 준비 · 반동 · 마무리는 `emote_poses.gd advance` 가 붙인다.** `_이름` 함수 안에 또 넣지 말 것(두 번 움찔한다).
- 구경꾼 웃기 · 손뼉은 `Poses.laugh(…, index)` · `Poses.clap(…, index)` 로 사람 번호를 넘긴다.
- 상세 = `작업기록/2026-12-23_디테일_다듬기.md`.

---

# 2026-12-22 · 사람 팔 관절 · 딛는 걸음 (dev_1)

- **팔 비틀림을 지난 프레임에 이어서 세지 말 것.** `arm_twist.gd` 는 이제 각마다 끝이 있는 값만 쓴다. `face()` = 손바닥 돌리기(바로 적용), `settle()` = 모든 팔 자세의 맨 끝에서 사람 팔로 맞춤(`CharacterPoseLayer`). 예전 `ease()` 는 없어졌다.
- 일부러 몸에 댄 손(뒷짐 · 배)은 `p.touch[side] = 1`. 안 적으면 안전장치가 손을 20 cm 넘게 민다.
- 벌칙 · 축하에서 걷기: `stand(자리, 방향)` 만 부드럽게 옮기면 `step_feet.gd` 가 걸음을 만든다. `pace` 는 뛰는 장면에만(값의 크기는 안 쓴다). 초당 1.3 m 보다 빨리 옮기면 다리가 못 따라온다.
- 물건을 받치는 손은 쥔 손이 `settle` 된 다음 `prop_grip.reseat()` 가 맞춘다. 순서를 바꾸면 받친 손이 15 cm 벗어난다.
- 래그돌 다리 한계(`ragdoll.gd PIECES`)와 화면 안전장치(`character_pose_safety.gd _limit_local_turn`)는 함께 고칠 것 — 다르면 누운 몸이 떠 보인다.

---

# 2026-12-22 · 승리 · 패자 모션 물건 쥐기 (dev_1)

- **벌칙 · 축하에서 물건을 손에 쥐일 때** `wear("hand.R", …)` 로 어림 좌표에 붙이지 말 것(손 앞에 뜬다). `Actor.hold(side, 물건, 쥘 점, 축, 굵기)` · `support(…)` · `tray(…)` 를 쓴다. 표와 함정 = `docs/모션_만드는_법.md` 5-1.
- `move_hand` 는 같은 손에 두 번 부르면 평균이다. 자리가 바뀌면 lerp 로 한 번만.
- `Actor.reset()` 이 막마다 쥔 것 · 받침 · 쟁반 · 자세 잇기를 푼다. 막 안에서 놓을 땐 `let_go`.
- 여러 사람이 함께 움직이는 막은 사람끼리 몸 캡슐 겹침을 재 볼 것(`docs/모션_만드는_법.md` 5-2 에 겪은 것 다섯 가지).

---

# 2026-12-22 · 캐릭터 모션 다시 짜기 (dev_1)

- **몸짓은 값을 더하기만 한다.** `BodyPose`(`art/characters/body_pose.gd`)에 `+=` 로 적고, 뼈에 얹는 일은 `body_flow.gd` 한 곳이 한다. 뼈를 직접 돌리는 새 코드를 만들지 말 것 — 마디 시간차 · 팔꿈치 · 손 길 · 안전 한계가 빠진다. 쓰는 법과 함정 = `docs/모션_만드는_법.md`.
- **팔꿈치는 `BodyPose.AUTO`.** `finale_poses.gd` 의 `OUT` · `DOWN` 도 이제 AUTO 다(갈고리 팔의 원인이었다). 꼭 정해야 할 때만 방향을 준다.
- **감정표현 번호가 바뀌었다**(`motion_emotes.gd`): 0~4 춤 클립 · 5~14 몸짓(`emote_poses.gd`) · 15 중지 · 16 가리키기 · COUNT 17. 번호가 네트워크로 가므로 새 몸짓은 STOP 앞에 넣고 STOP · POINT · COUNT 를 함께 고친다. 모든 사람이 같은 판이어야 한다.
- `PlayerView.emote_clip()` 은 이제 춤 **또는 몸짓**의 이름을 돌려준다(빈 글자 = 가리키기 또는 없음). 3인칭 카메라 · 중단 조건이 춤과 몸짓에 똑같이 걸린다.
- **머리는 몸 메시 밖의 두 조각이다.** 손가락 변환본(`character_prop_grip.gd grip_mesh`)은 몸 메시에서 머리 면을 빼고(그 자리엔 넓이 0 삼각형) 몸 아래 자식 `BodyHead`(셰이프 없음) · `BodyFace`(표정 셰이프 11개, `face_shapes.gd NAMES`)로 붙인다(`attach_pieces`). 몸 메시를 바꾸는 새 코드는 바꾼 뒤 `PropGrip.attach_pieces(몸)` 을 부를 것(안 불러도 다음 프레임에 `show_face` 가 붙이지만 한 프레임 머리가 빈다). 몸 메시의 손 · 팔 셰이프 0~9 번호는 그대로. 셰이프는 그 메시의 모든 정점마다 영상 메모리를 쓴다 — 몸 하나에 다 두었을 때 네 사람 경기에서 +105 MB 였고, 조각으로 나눠 +5 MB 가 됐다. 새 셰이프도 닿는 조각에만 둘 것. 표정이 모두 0 이면 얼굴은 승인 모양 그대로다.
- 카드 상태 · 손짓을 더하면 `card_motion.gd FEELS` 에 표정 한 줄도 더한다(없으면 굳은 얼굴).
- `CardMotion.advance(delta, pose = null)` — pose 없이 부르면 빈 자세에 더한다(시험용).
- 이름을 글자로 이어 부르는 함수(`emote_poses.gd _wave` …, `card_motion.gd _act_*`)는 검색에 안 걸려도 쓰인다.

---

# 2026-12-21 · 벌칙 · 축하 막, 효과음, 첫 화면 속도, 정리 (dev_1)

- **편집기가 열려 있었다면 프로젝트를 닫았다가 다시 연다.** 첫 장면이 `app/boot.tscn` 으로 바뀌었다. `boot.gd` 에 `preload` 를 더하면 그만큼 첫 화면이 늦어진다.
- **경기 끝은 `MatchController.finale`(`finale_host.gd`)이 맡는다.** `FINISHED` 로 바로 가지 않고 `FINALE` 을 거친다. 새 코드에서 "경기가 끝났나"를 볼 때 두 단계를 다 생각할 것. 과녁 묶기만 예전처럼 `punish_target` + 다트 단계다(아래 2026-11-23 항목은 그 벌칙 이야기).
- **벌칙을 더하려면** `finale_rules.gd PENALTIES` 한 줄 + `acts/이름.gd` 한 파일. 빼려면 표에서 한 줄만 지운다. 움직임은 `play(t, delta)` 의 t(막이 시작되고 흐른 초)만 보고 정한다 → 프레임 수가 달라도 같은 순간에 같은 장면.
- **누가 도중에 나가면** 무대가 남은 사람으로 막을 다시 차린다(`finale_stage.gd _drop_missing` → `_raise`). 결과 화면 뒤에서 마지막 장면이 이어지는 동안에도 확인한다. 파이 던지기만 `leave()` 에서 그 사람만 뺀다.
- **소품을 바꾸려면** `art/props/finale/<이름>.res` 를 같은 이름으로 바꿔 넣는다. 원점 · 방향은 `docs/ASSET_REGISTER.md` "마무리 소품 모델" 표. 메시 표면 이름이 마감 번호(0 무광 ~ 4 쇠)다.
- **천장 등을 옮기면** `game/table/table.gd _mark_stage_lamp`(x = 0, z < 0 인 등을 무대 등으로 본다)가 여전히 맞는지 본다.
- 무대 배우는 `PlayerView.lend_body` 로 빌린 경기 몸이다. 막이 끝나면 `return_body` 가 되돌린다. 몸을 직접 옮기는 새 기능은 `phase == FINALE` 에서 쉬어야 한다.
- 꼴찌 한 명 = `state.punished_id()`(예전 `punish_target` 을 직접 보던 곳). 단체 벌칙이면 0 이고 토큰은 순위대로 받는다.
- **효과음을 더하려면** `sfx_table.gd` 한 줄. 짧은 소리는 wav, 1초가 넘으면 ogg. `art/audio/<이름>.ogg` 를 넣으면 그 소리만 쓴다(들어 보며 바꾸기 쉽다).
- 트윈은 움직일 노드에 붙인다(`card.create_tween()`). `docs/개발_주의사항_렉과_핑.md` 10~13번이 이번에 더한 규칙이다.
- 이름을 글자로 이어 부르는 함수(`_build_*` · `_move_*` · `_act_*`)는 검색에 안 걸려도 쓰인다. 지우지 말 것. 음료 캔 메시 `soda_can_0~3` 도 `"soda_can_%d"` 로 부른다.

---

# 2026-12-20 · 바닥 지뢰 (dev_1)

- **지뢰는 다트판이 아니라 바닥에 있다.** 깔린 것은 `MatchState.mines`(`{"id", "at", "by"}`) 하나가 기준이고 스냅샷에 실린다. 그림은 `game/match/floor_mines.gd _reconcile` 이 그 목록에 맞춰 만들고 지운다 → 지우려면 목록에서만 빼면 된다(무효 · 경기 끝이 그렇게 한다).
- `"mine_set"` · `"mine_boom"` 이벤트는 연출만 맡는다. 이벤트를 놓쳐도 지뢰는 맞게 보인다.
- **순서**: `GameView.knock_down(…, launch = true)` 를 먼저 부르고 `"mine_boom"` 을 보낸다. 쓰러짐이 카드 몸짓을 지우므로 반대로 하면 그을음이 바로 사라진다.
- 화면의 자리 고리와 방장이 심는 자리는 같은 함수(`spot_of`)를 쓴다. 심을 수 있는 조건을 바꾸려면 `_free` 한 곳만 고친다.
- `_walks` 에서 빠지는 사람(앉음 · 쓰러짐 · 방금 날아감 · 묶임)은 지뢰를 밟지 않는다. 사람을 옮기는 새 기능이 한 프레임에 1.5m(`STRIDE`)보다 멀리 옮기면 중간의 지뢰는 안 터진다(순간이동으로 본다).
- 벌점용 `MINE_PENALTY` · `mine_hits` · `card_effects["mine_count"]` · 구역 팝업의 폭탄 포인터는 없앴다.

---

# 2026-12-20 · 카드 몸짓 규칙 더하기 (dev_1)

- **상대가 있는 손짓**은 `PlayerView.play_card_gesture(손짓, 표시, 카드, 상대)` 로 부른다. 몸이 상대를 보고(`CardMotion.faces_partner`) 늘어나는 팔은 `pocket_at` 자리로 간다. 상대는 손짓이 정말 시작했을 때만 바뀐다(`CardMotion.play` 가 true).
- 늘어나는 팔(`CardMotion.stretch_arm`)은 자세 잇기(`pose_ease`) **뒤**, 소품 놓기 **앞**에서 뼈 자리를 옮긴다. 순서를 바꾸면 팔이 잘려 보인다.
- 당한 사람이 움직이는 때는 `CardMotion.victim_wait(카드)` 하나로 맞춘다(손이 닿는 순간 · 용수철이 튀는 순간). 늦게 뜨는 표시는 `LATE_SIGN`.
- **내 모습을 밖에서 비추는 카드**는 `emotes.gd CARD_SHOTS` 에 카메라 자리와 초를 적는다. 다트를 당기거나 걷거나 쓰러지면 바로 1인칭으로 돌아온다. 다른 사람이 앞을 가리면 `SHOT_TURNS` 차례로 자리를 바꾼다.
- 혼(`spirit_body.gd`)은 뼈대와 옷을 한 번 복사해 매 프레임 자세만 따라간다. 새 꾸미기를 더해도 손댈 것은 없다.
- 이속 증가 배율을 바꾸면 손님 화면의 순간이동 판정(`player.gd MOTION_SNAP_SECONDS`)도 같이 볼 것. 6배까지 확인했다.

---

# 2026-12-20 · 라운드 사이 테이블 집합 다시 켬 (dev_1)

- **카드는 모두 자리에 앉은 다음에 나눈다.** 라운드 끝 → `TABLE`(최대 `table_seconds` 10초) → `CARDS`. 스위치는 `match_controller.gd TABLE_BETWEEN_ROUNDS` 하나다(12-17 에 껐다가 사용자 신고로 다시 켰다).
- 사람은 앉을 때까지 · 봇은 `BOT_SEAT_WAIT`(4초)까지 기다린다. 시간이 다 되면 `_close_table` 이 앉힌다. 지각 벌칙(이동 50%)은 사람만 받는다.
- 화면 안내는 `ui/round_banner.gd ask` 에 글을 넣으면 단계 판이 사라지지 않고 그 글을 보인다(비우면 1.8초 뒤 사라짐). 지금 쓰는 곳은 집합 중 서 있을 때뿐이다.
- 시험에서 라운드를 넘길 때는 모두 `force_seat` 하거나 `config.table_seconds` 를 줄일 것.

---

# 2026-12-20 · 자세를 이어 주는 규칙 (dev_1)

- **자리(`position`)는 한 번에 바뀌어도 되고, 보이는 몸만 이어 준다.** 충돌 · 판정 · 네트워크는 예전 그대로다. 앉기 · 서기는 `PlayerView._advance_step`, 몸 방향은 `_turn_body`(`_body_yaw`), 1인칭 눈은 `step_view_offset()`.
  카메라는 `PlayerView._process` 보다 먼저 계산된다 → 자리를 순간 옮기는 기능을 새로 만들면 카메라에도 같은 프레임에 이어 주는 값을 줘야 한 프레임 깜빡이지 않는다.
- **자세가 갑자기 바뀌는 몸짓은 `CharacterMotion` 에서 `_joiner.soften(초)` 를 부른다**(`pose_ease.gd`). 부르는 때는 자세가 실제로 바뀌는 프레임이어야 한다. 한 프레임 일찍 부르면 효과가 없다.
  부르지 않아도 한 프레임에 크게 튀면 0.12초 이어 주는 그물이 있다. 원래 빠른 몸짓(던지기 · 태클)은 `quick` 으로 뺀다.
- **일어나기**: `fallen` 은 다 일어설 때까지 true 이고, 마지막 1.15초 동안 `rising` 도 true 다. 쓰러진 자리는 `_start_rising` 이 `fallen` 을 끄기 전에 읽는다. 골반은 월드 자리로 기억한다(`ragdoll.gd _fallen_hips`).
- **래그돌은 화면에 보이던 자세에서 출발한다**(`pose_ease.gd hold_shown`). 뼈대의 자세는 덧칠하기 전 값이라 그대로 쓰면 손이 튄다.
- 앉기 · 서기 클립은 빠르게(`SEAT_CLIP_RATE`) 튼다. 섞는 시간도 같은 배로 짧아지므로 곱해서 넘긴다.
- 확인 단계: `tests/test_game_look.gd _check_body_follows` · 먹물은 `_check_board_follows_layout`.

---

# 2026-12-20 · 정전 깜빡임 규칙 (dev_1)

- 정전 중 불이 지지직 켜진 순간에는 `BlackoutOutline.flash(true)` 가 덮개를 벗겨 머신 · 사람 · 손이 방과 같이 환해진다. 꺼지면 `flash(false)` 로 다시 덮는다. 부르는 곳은 `card_screen_effects.gd _draw_outlines` 하나다.
- 과녁 숫자와 점수 화면(`_nothing` 재질 · `_hidden_text`)은 켜진 순간에도 벗기지 않는다. 새로 가릴 것이 "정전 내내" 안 보여야 하면 이 둘에 넣고, 사람 차림처럼 켜진 순간에 보여도 되면 `_hidden` 에 넣는다.
- 1인칭 손의 등은 0.1초마다만 방 등을 본다. 한순간에 바뀌는 불은 `GameView.flash_lights()`(→ `HandLight.snap`)로 같은 프레임에 맞춰야 손만 어둡게 남지 않는다.

---

# 2026-12-20 · 카드 새 조작과 카드 몸짓을 합친 뒤의 규칙 (dev_1 병합 ae748cc)

- 카드가 누구에게 가는지는 방장에게 온 `target` 하나다. 예전의 `victim` 따로 보내기는 없앴다.
- `CardWorld.host_action`: `bind` · `pull` · `tackle` · `card_throw` 는 `target` 이 있어야 한다. `blast`(강제 발사 터짐)만 대상이 없어 먼저 처리한다.
- 사람 몸의 `material_overlay` 는 메시마다 하나뿐이다. 겨눈 사람 금색 윤곽선(`ui/card_aim.gd`)이 먼저이고, 카드 그을음 · 빛(`art/characters/card_gear.gd _cover`)은 비어 있을 때만 쓴다. 새 덧칠을 더할 때도 같은 규칙을 지킨다.
- 손에 든 것의 겉모습은 `DartDress.held_look(player)` 로 묻는다(카드 던지기를 꺼내 들었으면 카드). 날아가는 다트는 `DartDress.look(card_effects)`.
- 정전(`GameView.lights_out`) 동안에는 화면 글에 사람 이름을 쓰지 않는다.
- **내린 팔은 자세 안전장치가 바깥으로 민다.** 팔을 몸에 딱 붙여야 하는 몸짓(속박)은 안전장치 뒤에 다시 놓는다(`card_motion.gd settle_tied`). 손 자리는 편 팔 길이(약 0.54m)에 맞춘다. 더 가까우면 팔꿈치가 꺾인다.

---

# 2026-12-19 밤 · 조명 · 1인칭 팔 색 · 정전 과녁 (dev_1 커밋 bff1289)

- **1인칭 손은 방과 다른 세계(SubViewport)에 그린다.** 손의 빛은 `art/characters/hand_light.gd` 가 방 등을 복제해 카메라 기준 자리로 옮긴 것이다. `first_person_hand_view.tscn` 의 RoomLight · FillLight 는 실행 중에 꺼진다 — 그 값을 고쳐도 화면에 안 보인다.
  방 등을 새로 만들거나 지우면 `game.gd refresh_lights()` 를 불러야 손에도 반영된다. 6cm 걷거나 4도 돌면 다시 맞추고, 등 세기는 0.1초마다 본다.
- **등 종류별 색**: `LOOK.lights` 에 `board_color` · `fill_color` 처럼 "이름_color" 를 적으면 그 등만 다른 색을 쓴다. 채움빛까지 전구색으로 하면 방이 다시 주황으로 쨍해진다.
- **정전 과녁**(`blackout_outline.gd`): 둥근 틀은 번호 `BOARD` 와 머신 번호가 만나는 경계선이다. 과녁 숫자는 매 프레임 다시 켜지므로 숨기지 말고 `nothing()` 재질로 덮을 것. 과녁을 새로 만들면 `board_changed()` → `cover_board()`.

---

# 2026-12-19 저녁 · 새 카드 4장 · 조명 조절 · 밧줄 · 낚싯대 (dev_1 커밋 bff1289)

- **조준점은 `DartThrowController.aim_screen()` 하나다**(화면 가운데 + 에임 흔들림 + `jitter`). 조준 · 구역 고르기 · 조준점 그림이 모두 이 값을 쓴다. 화면 가운데를 직접 쓰면 수전증 카드에서 어긋난다.
- **강제 발사 타이머**는 방장이 센다(`MatchController._tick_fuse` · `_blow_dart`). 손님은 스냅샷 `"fuse"`(남은 초, 없으면 −1)만 본다. 겉모습의 남은 시간은 `DartDress.fuse` 한 곳이다.
- **전단지**(`ui/flyer_popups.gd`)가 붙어 있는 동안만 마우스가 풀린다. 빈 곳을 누르면 조준, Esc 로 다시 떼기. 설정 창이 떠 있으면 마우스를 잡지 않는다(묶음 이름 `settings_panel`).
  `draw_colored_polygon` 은 그림을 붙잡아 두지 않는다 — 그림은 변수에 들고 있어야 한다(안 그러면 하얗게 빈다).
- **과녁판 판정과 모양은 `BodyHit.PLATE_*` 한 곳**이다. `card_gear.gd` 도 이 값을 쓴다. 판을 안 보이게 하는 조건(`CardMotion.plate_up`)을 바꾸면 `game.gd _dart_bodies` 도 같이 바꿀 것.
- 몸 소품은 `card_gear.gd`(이번에 늘어난 것)가 `card_props.gd` 를 이어받는다. 얼굴 그을음은 `material_overlay` 한 겹이라 원래 재질은 그대로다.
- **빠른 손님**: 이속 증가가 3배라 예측을 믿는 거리(`PREDICT_TRUST`)도 배율만큼 늘렸다. 봇은 `BOT_PACE` 로 0.4~2배만 받는다.
- **무효 외침**(`art/audio/nullify.ogg`)은 컴퓨터로 합성한 소리다. 사람 목소리로 바꾸려면 같은 이름으로 덮어쓰면 된다.

---

# 2026-12-19 · 카드 몸짓 · 정전 흰 선 · 다트 겉모습 (dev_1 커밋 bff1289)

- **새 카드를 만들 때**: 몸에 보일 것 = `card_motion.gd`(`_goals()` 에 상태를 더하고 `_이름()` 자세를 쓴다. 쓴 사람 손짓은 `CASTER`, 맞은 사람은 `VICTIM` 표),
  몸에 붙을 소품 = `card_props.gd`(`_wants()` · `_build_이름` · `_move_이름`), 다트 모양 = `dart_dress.gd`(`look()` 에 효과 이름).
- 카드 몸짓은 `CharacterPoseLayer` 에서 맨 뒤쪽에 얹힌다. 태클 · 쓰러짐이 먼저고, 그 뒤 `pose_safety` 가 손이 몸에 들어가는 것을 막는다.
- **뼈 자리를 재려면** `skeleton_updated` 신호 안에서 읽을 것. 그 밖에서 `get_bone_global_pose` 를 부르면 덧씌우기 전 자세가 나와 "문제 없음"으로 잘못 보인다.
- 손을 어깨보다 높이 또는 몸 안쪽 깊이 보내면 겨드랑이 천이 겹친다. 고개는 목과 나눠 돌릴 것(고개 하나로 35도 넘게 돌리면 목 가운데가 접힌다).
- **정전 중 새 물건**: `blackout_outline.gd` 가 0.12초마다 새로 생긴 다트 · 소품을 찾아 덮는다(머신은 0.6초). 꾸미기 부품 이름은 `Outfit_` · `CharacterParts`, 다트 불꽃 · 바람은 `DartAir` 로 시작해야 숨겨진다. 이름을 바꾸면 정전 중에 누구인지 드러난다.
- **3D 글자(Label3D) 색을 매 프레임 바꾸지 말 것** — 글자 메시를 새로 만들어 개당 2~3ms 걸린다. 어둡게 하려면 `transparency` 를 쓴다(`pub_light_rig.gd`).
- 큰 다트 배율 세 개(`dart.gd`): 1인칭 1.8 · 남이 보는 손 3.46 · 날아갈 때 `LARGE_FLIGHT_SIZE`. 손가락 모양(RightLarge)이 앞 두 값에 맞춰져 있으니 같이 바꿀 것.

---

# 2026-12-18 · 펍 색 (12-19 병초록 확정 · dev_1 커밋 bff1289)

- **펍 색은 `art/pub/pub_colors.gd` 의 `LOOK` 이 덮는다.** 방 생성기(`art/pub/room/*.gd`)의 색을 고쳐도 화면에는 안 보인다 → 색은 여기서 고칠 것.
  재질 이름(`resource_name`)과 물체 이름(`parts`)으로 찾으므로 그 이름을 바꾸면 색이 안 입혀진다.
- 방 그림은 메시를 묶기 전에(`TableView._prepare_pub`) 칠한다. 머신 · 과녁처럼 실행 중에 만드는 것은 `MeshKit.dye()` 가 재질 이름으로 칠한다.
- **색을 고칠 때**: 나무 · 무대 · 러그를 밝게 하지 말 것(안개 낀 듯 번진다). 등 배율(`lights`)을 크게 올리지 말 것(벽이 하얗게 탄다). 화면의 1/3 쯤은 어두워야 한다.
- 오락실은 방 그림을 칠하지 않고 머신 · 과녁 · 점수판만 같은 색을 따른다.
- 과녁 배율은 `BoardChaos.BOARD_SCALE` 하나뿐이다. 바꾸면 방 그림을 다시 만들고(`pub_builder.gd -- --game-room-only`), 점프 높이(`test_body_block`)와 받침 높이(`DECK_DROP`)를 같이 볼 것.


---

# 2026-12-19 · 카드 새 조작 규칙

- 대상 종류는 `CardCatalog.reach` 하나에서 온다(BOARD · NONE · OTHERS · ANYONE). 새 카드는 `NO_TARGET_EFFECTS` · `NOT_ON_SELF_EFFECTS` 만 보면 된다. 예전 "turn" 규칙은 없앴다.
- 화면: `ui/card_aim.gd` 가 겨눈 사람(`target`, 0 = 없음 · 봇은 음수)을 고르고 `LoungeHud._click_target` → `request_card("use", peer ID)`. 방장은 `MatchCards._use` 에서 다시 검사한다.
- 다트 · 카드 바꿔 들기: `pending_card >= 0` 이면 `GameView` 가 `throw_input.enabled` 를 끈다(손의 다트도 같이 내려감). Q = `request_card("lower")`.
- 아래 "유도선" 항목들은 이 변경으로 없어졌다(파일은 커밋 76ffb89 에 있음).

# 2026-12-18 · 유도선 대상 규칙

- 대상 칩 · 유도선은 `LoungeHud._target_player` 하나에서 온다. 지금 차례에 쓸 수 없는 카드(`_wrong_turn`, 카드 목록 `turn_rule`)는 대상 없음.
- 겨누는 카드는 `_guide_peers` 가 아니라 `_aim_guide` 가 선 끝을 만든다 — `CardWorld._aim_card · _tackle` 의 출발점 · 방향 · 거리를 바꾸면 여기도 같이 바꿀 것.
  사람에 안 걸린 선 끝의 열쇠는 `GUIDE_AIM_KEY`(-1000000, 봇 peer ID 가 음수라 -1 을 못 쓴다).

# 2026-12-18 · 카드 유도선

- 그리기는 `ui/card_guide_line.gd` 한 곳(LoungeHud 의 CanvasLayer 바로 아래 · `_root` 밖 · HUD 배율 없음 · 뷰포트 픽셀 좌표).
  색 · 굵기 · 점 간격 · 흐름 빠르기 · 휘는 높이는 파일 위 상수(높이 1080 기준 px). 매 프레임 `draw_multiline` 두 번(그림자 · 크림)만 쓴다 — 원을 찍지 말 것(렉 규칙 8).
- 누구에게 긋는지는 `LoungeHud._guide_peers`(설명판 대상 칩 `_target_player` 와 같은 규칙), 화면 자리는 `_guide_target`.
  나에게 걸리면 선은 왼쪽 위 점수 판 밑으로 들어가고 고리는 `TurnHud.show_guide_ring` 이 판 위에 그린다(바뀔 때만 다시 그림).
- 선이 "카드 뒤에서 나오는" 것은 앞면 네 모서리(`CardView.face_corners`)를 화면에 투영해 그 안쪽을 잘라서 만든다. 손패 배치를 바꿔도 따라간다.
- 다음 작업(카드 날아가는 모션)에서 같은 곡선을 쓰려면 `CardGuide.curve_points(start, end, s)` 를 부르면 된다.

# 2026-12-18 · 과녁 크기 카드 = 판 전체 배율

- `BoardChaos.fit_window` 는 이제 `petal = 0`, `scale = 배율`(최대 WINDOW_RADIUS / PRINT_RADIUS ≈ 1.565). 칸을 벌리는 확대 연출은 없앴다.
  `petal` 키 · `_locate_pizza` 의 petal 갈래 · `dart_drive.gd` 의 보조판 잎은 남아 있다(값이 0 이라 아무것도 하지 않는다). 다시 벌리고 싶으면 사용자에게 먼저 물을 것 — 0점 틈이 생긴다.

# 2026-12-18 · 에임 흔들림

- 값은 `DartThrowController` 위쪽 상수 한 곳: `SWAY_STRENGTH`(0 = 끔 · 세기 배율) · `SWAY_YAW` / `SWAY_PITCH`(라디안, 초당 번) · `SWAY_FADE_IN`.
  각도는 `sway_angles()`(정적 · 시험용), 화면 픽셀은 `sway_offset()`, 조준점 자리는 `aim_screen()`. 누르고 있을 때(`charging`)만 0 이 아니다.
- 조준값을 화면 가운데로 다시 재는 곳은 `aim_at(aim_screen())` 를 쓸 것 — 가운데를 직접 쓰면 조준점과 꽂히는 자리가 어긋난다.
  예외: `lounge_hud._aimed_sector`(구역 카드 칸 고르기)는 가운데 그대로(누르고 있을 때 고르지 않는다).
- 1인칭 3D 손은 `art/` 를 건드리지 않고 `game.gd _animate_hand` 가 tremble 에 흔들림을 더해 옮긴다(`HAND_SHIFT_SCREEN` = 손 화면 단위 923).
- 정확한 자리에 꽂혀야 하는 시험은 `throw_input.sway_enabled = false`. 직접 `controller.submit_throw()` 를 부르는 시험은 영향 없다.
- 실제 화면 확인 때 봇이 쓴 화면 확대 카드(망원경 등)가 걸리면 같은 각도라도 픽셀이 커 보인다 — 촬영 도구는 `cards._bot_plans.clear()` 로 봇 카드를 끈다.

---

# 2026-12-17 · 메뉴 모양 · 경기 규칙 스위치 · 스티커 HUD (dev_1 커밋)

- 메뉴 모양 고르기는 2026-12-29 에 없앴다(맨 위 항목). 지금은 스티커 하나다.
- **경기 규칙 스위치**(`match_controller.gd` 위쪽 상수): `OTHERS_TURN_DARTS` · `TABLE_BETWEEN_ROUNDS`(2026-12-20 다시 켬 — 맨 위 항목) · `DISRUPT_SECONDS`, 카드 차례 `CardCatalog.turn_by_target`.
  방해 시간 동안은 `_accept_throw` · `bot_throw` · `_accept_stray` 가 거절한다. 시험에서 바로 던지려면 `_begin_turn()` 뒤 `_throw_open_at = 0.0`.
  카드 효과만 보는 시험은 `Catalog.turn_by_target = false` 로 예전 차례 규칙을 고정해 둔다(test_card_plan 등).
- **카드 알림**은 `MatchController.announce_card()` → 신호 `card_played` + 방장 "card" 이벤트. 화면은 `ui/card_alert.gd`(오른쪽 더미)와 `game/match/card_world.gd show_use`(물건 던지기)가 그린다(2026-12-26).
- **왼쪽 위 흐린 판**(`TurnHud` 자식 `ScoreFrost`)은 화면 복사 셰이더라 경기 중 계속 켜져 있다. 프레임을 잴 때 이것도 넣어서 볼 것.
- `round_banner.gd` 는 그리기만 스티커로 바뀌었다. 자리 상수는 그대로 — `TurnHud` 차례 판이 `PHASE_TOP + PHASE_SIZE.y` / `BIG_TOP + BIG_SIZE.y` 아래에 선다.

---

# 2026-12-16 · 그림자 · 프레임 제한 설정

- 값과 적용은 `ui/player_preferences.gd`(shadows · frame_limit · apply_frame_limit), 줄은 `ui/settings_panel.gd` `_screen`.
- 그림자 단계는 조명을 건드리지 않고 화면(Viewport)의 그림자 그림 크기만 바꾼다(0 = 안 그림). 새 3D 화면을 만들면 `apply_3d_quality` 를 부를 것.
- 프레임 제한은 바로 적용되고, 저장은 다른 항목처럼 "적용"이 한다. 모니터보다 높은 값이면 수직동기화를 끈다.
- 프레임을 재는 도구는 `Preferences.apply()` 뒤에 수직동기화를 꺼야 한다(설정을 읽을 때 다시 켜진다).

---

# 2026-12-16 · 안 바뀌면 다시 넣지 않기

- `BoardView.show_chaos` 는 같은 모양이면 건너뛴다(`_placed`). 조각 · 숫자를 새로 만드는 코드를 더하면 **`_placed = {}` 로 비워야** 다시 놓인다. 머신은 `_place`.
- 팔 검사는 카메라에 안 보이는 몸을 건너뛴다(`character_pose_safety.gd` `seen()`). 뼈 자리를 **판정**에 쓰는 코드를 만들면 이것 때문에 화면마다 값이 달라질 수 있다(지금은 보이기에만 쓴다).
- 라운드 표시(`round_banner.gd`)는 `_look()` 값이 달라질 때만 그린다. 그림에 새 값을 쓰면 `_look()` 에도 넣을 것.
- 키 안내가 보는 물건은 초당 30번 잰다(`lounge_hud.gd` LOOK_SECONDS). 벽 점수판 전구는 화면에 들어와 있을 때만 돈다.

---

# 2026-12-16 · 팔 검사(`character_pose_safety.gd`) 가볍게 (dev_1 커밋)

- 팔 부분(위팔 · 아래팔 · 손)을 감싸는 공에 안 닿는 기둥은 미리 뺀다(`_near_capsules` → `_push`). 닿으면 예전과 같은 `_outside` 로 푼다 → **결과는 그대로**.
  옛 코드와 자세 11,200가지(실제 클립 · 무작위 · 튜브 · 쓰러짐 × 캐릭터 4)를 비교해 차이 0. 이 파일을 또 고치면 같은 방식으로 옛 결과와 비교할 것.
- 프레임을 잴 때는 동기화를 끄고(`VSYNC_DISABLED`) 화면 있는 실행으로 잰다 — 60Hz 모니터에서도 60 넘는 값이 나온다.

---

# 2026-12-15 · 가리키기 (dev_1 커밋)

- **가리키기는 클립이 아니다.** `MotionEmotes.POINT`(8, 네트워크 번호 16) → `CharacterMotion._point_left` · `point_progress`(0~1). `emote_clip` 은 비어 있어
  3인칭 모션 카메라로 안 바뀌고 걷기가 이어진다. "몸짓 중인가"는 `emoting()`, "춤 클립이 도는가"는 `emote_clip()`. 네트워크에 새로 보내는 것은 없다(방향 = 이미 오는 yaw · pitch).
  예전 `CharacterMotion.pointing` 은 F6 카드 라운드 · NPC 가 쓰는 다른 것이다.
- 막는 조건이 춤과 다르다: 춤 = `PlayerView.can_emote`(겨누는 자세면 안 됨) + 내 차례 전체, 가리키기 = `can_point`(`hand_pull` > 0 일 때만 안 됨).
  `CharacterMotion.animate` 는 가리키는 동안 겨누는 팔(`aiming`)을 끄고, 당기기(`charge`)가 시작되면 가리키기를 멈춘다.
- 3인칭 팔: `character_prop_grip._point` 가 마지막에 오른팔을 `point_target`(눈에서 시선 4m 앞)으로 뻗는다. 몸을 뚫지 않게 각도 제한 `POINT_LEFT · RIGHT · HEIGHT`.
- 손 모양: 새 손 = `art/characters/point_hand_shape.res`(생성물, `character_assets/point_hand_20261215/README.md` 로 다시 만든다 — `character_look_data.res` 손을 바꾸면 같이).
  예전 손(기본 캐릭터 3인칭) = `approved_dart_grip.point_pose`(POINT_* 각도 + 소매 가리기 SLEEVE_*).
  몸 셰이프 순서에 "RightPoint"(3번)가 들어갔다 — 팔꿈치 셰이프는 이름으로 찾는다. 1인칭 셰이프는 `HandShapes.POINT`(9번).
- 1인칭: `first_person_hand_view.point_finger` + `game.gd _animate_hand`(다트 손 내리기 → 올리기 = `POINT_SWAP`). 자리 · 크기 값은 사용자 확정 시안.
- 시간 · 속도: `MotionEmotes.POINT_SECONDS` 2.0 · `CharacterMotion.POINT_MOVE_SECONDS` 0.28. 시안 그림은 `output/point_draft_20261215/`(39MB 라 커밋하지 않음 — 작업한 PC 에만 있다).

---

# 2026-12-15 · 카운트다운 순위 · 다트를 방장이 센 자리에 붙이기 · 월넛 액자 모니터 (dev_1 커밋 · 푸시)

- **등수는 `MatchState.ranking()` 한 곳.** 카운트다운(win_mode 2)이면 `lower_wins` 로 적은 점수가 앞(동점은 seat 순). 새로 등수를 쓰는 곳도
  `score` 로 직접 줄 세우지 말고 `ranking()` 을 쓴다(봇 반응 `bot_social._finish_reaction` 도 바꿈). F6 `round_rules.win_text()`(COUNTDOWN_START 500)는 손대지 않았다.
- **점수 주고받기는 `rules.give_points` 로.** 카운트다운에서 점수를 "주는" 것은 남은 점수를 빼는 것이다(`owner.score += n` 금지 — 몸으로 받기 +30 이 벌이 됐던 원인).
- **꽂힌 다트 자리 = 방장이 점수를 센 원래 판 좌표.** 흐름: `MatchController._launch` 가 `throw_id` 를 붙임 → `MatchCards.landing_points` 가 발마다
  `on_board` · `board_at`(BoardChaos.locate(aim, 그 순간 shape, BACKING_RATIO))을 적음 → last_hit(스냅샷) → `GameView._remember_board_result` →
  `_settle_board_darts` 가 `DartView.throw_id/flight_index` 로 짝지어 `BoardView.pin_at`. 화면이 먼저 `pin()` 으로 붙여 두고 결과가 오면 옮긴다(보통 같은 자리).
  - 결과 · 꽂힘 어느 쪽이 먼저 와도 된다(`_board_results` 최근 8개 · `_unsettled_darts` 는 지워진 다트가 섞여 타입 없는 배열).
  - on_board 가 없는 결과(카드 없는 경기 · 벌칙)는 빈 목록 = 손대지 않음. 셔터 · 보조판 발도 손대지 않음.
  - 방장은 틈인데 화면은 조각에 붙였으면 `unpin` → `drop_out`. 화면도 못 붙였으면 원래대로 그 자리.
  - 측정 도구(저장소 밖): `C:/Users/Public/darty_probe_1215/board_pin_probe.gd` — 판 카드 8종 × 30발, `HITCH=1` 이면 0.04~0.14초 멈춤 흉내.
- **방장 모니터 = `art/pub/host_monitor.gd`**(`HostMonitor.build(parent, 화면 가운데, 키 이름)`). 예전 Monitor* 노드 이름은 없어졌다(`HostMonitor/…`).
  화면은 `led_matrix.gdshader` + SubViewport(UPDATE_ONCE). 글자를 바꾸려면 `_led_screen` 의 lines.

---

# 2026-12-14 오후 · 칸 막대 · 숫자 칸 · 흰 기본 글자 (커밋 전)

- **숫자 조절 부품은 `Sign.LevelBar`(칸 막대) · `Sign.NumberPick`(숫자 칸) 둘.** 끄는 `LedSlider` 는 지웠다(사용자: 다트와 안 맞음).
  - LevelBar 칸 수 = 단계 수(최솟값 0 이면 단계 수, 아니면 +1). `MAX_CELLS`(24) 넘으면 한 칸이 여러 단계. 칸은 `LevelCell`(BaseButton) → 다트 포인터가 던져서 누른다.
  - 숫자 창 `LedEntry` = 투명 LineEdit 위에 LED 를 그린다 → 다트 포인터는 입력칸으로 보고 바로 동작. Esc 는 입력 중일 때 `_input` 에서 먼저 받아 설정 창이 안 닫힌다.
  - 값이 4개 이하면 NumberPick. 못 고르는 칸은 `unavailable`.
- **기본 글자 = 흰색.** 상수는 `sign_parts.gd` 위쪽(ROW_TEXT · FACE_OFF · MUTED). 3D 간판 꺼진 그림은 `Kit.white_sign`(SIGN_WHITE_GAIN 1.38)으로 실행 때 하얗게 —
  디자인팀이 `_off.png` 를 흰색으로 다시 찍으면 `white_sign` 을 빼고 `load` 로 되돌린다. 켜진 그림(`_on` · `_glow`)은 그대로.
- **확인 버튼 = `Sign.BullButton` 작은 다트판**(그림 파일 없이 8칸 · `TURN` 0.2 — 로딩창 과녁 `loading_screen._draw_board` 와는 별개, 그쪽은 20칸 그대로).
  판에는 meta "lights_on_hit" → 다트 포인터가 꽂혀도 흰 빛 퍼짐(`dart_cursor._bursts`)을 안 그린다. 다른 버튼은 그대로 그린다. `attach(word)` 가 낱말에 meta "dart_board" 를 달아,
  다트 포인터(`dart_cursor._input`)가 낱말을 맞혀도 판 가운데로 던진다. 확인 도구: `.godot/design_pass/render_confirm.gd`(진짜 클릭 → 입장 신호 수).
- **설정 창 켜고 끄기 = `_switch` → `Sign.choice(["켬", "끔"])`**. 새 켜고 끄기 줄도 `_switch` 로 만들면 같은 모양이 된다.
- **방장 "공간 소리"(object_volume)는 지웠다.** 방 물건 소리 크기 = `lounge_world.PROP_SOUND_DB` · `CLICK_SOUND_DB` × 각자 "소품 소리"(Props 버스).
- **설정 줄 "?" 설명 = `settings_panel.HELP`(줄 이름 → 설명 줄들) + `_row` 가 `Sign.HelpMark` 를 붙인다.** 줄 이름을 바꾸면 HELP 열쇠도 같이.
  설명 창은 스크롤에 안 잘리게 설정 창 바탕(`_root`)에 붙고, "?"·이름 글자는 MOUSE_FILTER_PASS(휠 스크롤 유지).
  이름 + "?" 가 줄 이름 칸보다 길면 HelpMark 가 그 이름 칸 최소 폭만 늘린다.
- 화면 이름(2026-12-14 확정): "물건 소리"(Props 버스, 예전 소품 소리) · "다른 창 보면 음소거"(mute_unfocused) · "라운드마다 한 잔"(drink_on_deal).
- 방 만들기 방 공개: `front_door._privacy_rows` · 비밀번호 줄은 비공개일 때만, 공개 방은 빈 비밀번호로 연다.
- 검토 도구(Git 제외): `.godot/design_pass/render_interact.gd`(칸 맞히기 · 입력 · 비공개 전환 자동 확인 + 방장 탭 촬영).

---

# 2026-12-14 · 로고 그림자 (dev_1 커밋 · 푸시) · 점수판 시안 보류

- **로고 그림(`art/ui/logo_darty.png`)은 `darty_logo.gd` 가 색을 낮추고(IMAGE_TINT) 흐린 실루엣 그림자(_soft, 시작 때 한 번 만듦)를 깐다.**
  그림을 다시 찍어 넣어도 그림자는 알파에서 자동으로 나온다. 그림 로고는 등장 1초 뒤 `_process` 를 끈다 — 다시 띄우려면 `replay()`.
- 첫 화면 로고 자리 = `front_door.gd` LOGO_RECT. 왼쪽 끝은 메뉴 글자(x 117)에, 오른쪽 다트 끝은 점수판 캐비닛 전구 줄 앞(x 556)에서 멈춘다.
- **점수판 정리 시안은 게임에 없다**(사용자 "아직 수정이 필요 — 적용하지 마"). 이어서 할 때 `.godot/design_pass/scoreboard_draft_2026-12-14.patch`
  를 `git apply` 하면 된다(장식 걷기 · 잉크 두 가지 · 간판 고딕 · 베젤 유리 · 벌칙 빨간 LED · 줄 묶음 세로 가운데).
  점수판은 던지는 선에서 화면의 약 140×200px — 장식을 붙이기 전에 그 크기로 줄여 읽히는지 볼 것.
- 검토 도구(Git 제외): `.godot/design_pass/render_home.gd`(첫 화면) · `render_board.gd`(로비 점수판에 4인 · 2인 줄을 넣어 장면 + 평면 그림).

---

# 2026-12-11 · 벽 점수판 숫자 · 바탕색 · 월넛 틀 (dev_1 커밋 · 푸시)

- **점수 숫자는 `ScoreDisplay.draw_cells`(칸 수 고정).** 판 전체가 `SCORE_CELLS`(3) 이상 같은 칸 수라 자리 수가 달라도 크기가 같다. 남은 다트 창은 예전 `draw_digits` 그대로.
- **점수판 화면과 칠판의 바탕은 화면에서 같은 색으로 보이게 맞춘 값이다(코드 값은 다르다).** 화면 = 팔레트 `"slate"` bg `#0C1011`(조명 안 받음) · 칠판 = `chalk_guide.SLATE` `#1B1F22`(조명 받음). 하나만 바꾸면 어긋난다.
- **점수판 틀 = 월넛 틀 하나(`ScoreWall._build_wood`).** 건메탈 기계 모니터(볼트 · 조작부 · 경고 띠 · 배선관)는 월넛과 나란히 찍어 본 뒤 사용자가 월넛으로 확정해 코드를 지웠다.
- 월넛 틀 재질 이름 = `"WoodWalnut"`(칠판 틀과 같음) → 오락실 색 바꾸기를 받으려고 `lounge_world` 가 `game.table.scores` 도 `_recolor` 한다. [파일별 기록](2026-12-11_점수판_칠판_맞춤.md)

---

# 2026-12-09 · 방 만들기 승리 조건 · 머신 명판 · 토큰 받침 (2026-12-11 커밋 · 푸시)

- **승리 조건 이름 · 설명 · 요약은 `RoomSettings` 한 곳.**
  - `WIN_NAMES`: 카드 · 방장 모니터 목록
  - `win_detail(mode)`: 방 만들기 카드 설명
  - `win_summary()`: 라운지 방 정보 셋째 줄
  - 새 승리 조건을 더하면 이 셋과 `front_door.gd` 의 `WIN_ICONS` 를 같이 늘린다.
- **방 만들기에서 놀이 방식 카드(`apply_preset`)는 승리 조건을 기본값으로 되돌린다.** 그래서 `_create` 가 win_mode · target_score · rounds 를 지켜 두었다가 되돌린다. 프리셋에 새 값을 넣을 때도 이 줄을 볼 것.
- 방 만들기 3칸 폭 = `CREATE_COLUMN_WIDTHS`(480 · 440 · 500). 1920×1080 에서 멀티가 가장 길다. 칸을 더하면 화면 아래로 넘치는지 촬영으로 볼 것.
- `_stepper(value, low, high, action, step := 1)`: 점수는 `SCORE_STEP`(50)씩.
- 카운트다운 시작 점수 = `settings.target_score`(경기 시작 때 모두 그 점수). 목표 점수 · 카운트다운도 `config.rounds` 가 지나면 끝난다.
- 머신 명판 `MarqueeFrame` · `Marquee` · `TaskLight` 높이는 위 LED 머리(`ScoreHeader`, 15° 숙임) 아래 앞 모서리(4.338m · z −0.333)보다 아래 · 앞이어야 안 가려진다. 머리 각도를 바꾸면 다시 볼 것.
- 토큰 받침(`token_stacks._build_coaster`)에는 이제 도형이 없다. 누구 자리인지는 테 색 · 이름표("▲ 이름")가 알린다.
- UI 색 시안 값은 저장소 밖 `C:\Users\Public\darty_lab_1209\tools\palettes.py`. 팀이 한 안을 고르면 `ui/lounge_style.gd` · `ui/darty_logo.gd` · `ui/darty_shapes.gd` 의 상수 값만 바꾼다. [파일별 기록](2026-12-09_머신명판_토큰받침_승리조건_UI색상시안.md)

---

# 2026-12-05 · 흐림 · 점수판 새 디자인 · 벌칙 명중 · 소리 버스 · 던진 물건 (사용자 점검 두 번 반영 후 dev_1 푸시)

- **화질 기본은 TAA 가 아니다.** 기본 = 100% + SMAA, 높음 = + MSAA 4배, 가벼움 = 65% + FXAA. TAA 는 설정 "부드럽게"(`Preferences.smooth_aa`)일 때만. 화질 바뀜을 알아채려면 `Preferences.quality` 가 아니라 `Preferences.render_key()` 를 비교할 것.
- **살아 있는 2D 그림판(SubViewport)을 3D 면에 붙일 때는 `ScoreDisplay.crisp_material(surface)` 를 쓴다** — SubViewport 그림엔 밉맵이 없어 멀리서 지글거린다. 셰이더의 `texture_pixels` 는 그림판 크기에 맞춘다.
- 점수판 색은 `score_display.gd` 의 `palette`(pub_green · olive_cream · oxblood) 한 줄. 새 색이 필요하면 `PALETTES` 에 한 벌 더하고 키(bg · head · row · accent · text · punish)를 다 채울 것.
- 점수판은 두 개다(과녁 벽 `scores` · 라운지 뒤 벽 `lounge_scores`). 점수를 바꿀 때는 `TableView.show_scores` 한 곳으로. 숨길 때는 `visible` 만 끄지 말고 `face.set_shown(false)` — 숨긴 판도 전구 테두리를 다시 그린다. 점수판 줄의 플레이어 아이콘(●▲■◆)은 `ui/name_plates.gd` `SeatMark.outline_of` 를 그대로 쓴다 — 이름표 모양을 바꾸면 점수판도 같이 바뀐다(줄 dict 의 `seat` 로 고름). 등수 숫자는 도형 안(`MARK_DIGITS` 가 도형별 크기 · 자리). 점수판 영문 · 숫자는 `Style.font("logo")`(Impact 계열), 한글은 주아 — 글자는 `_text_font` 로 그려야 그림자가 같이 깔린다.
- 벌칙 토큰: `PlayerWallet.punish_tokens(part)`(머리 5 · 몸통 2) · `MatchPlayer.punish_tokens`(꼴찌 −, 맞힌 사람 +). 예전 `punish_hits` 는 맞은 횟수 표시용으로만 남았다. 정산은 `match_reward(rank, is_loser, punish_tokens)`.
- 점수 팝업에 다른 글 · 색을 쓰려면 `ScorePopup.spawn(..., note, ceiling, tint, stars)`.
- **소리를 새로 낼 때 버스를 고른다**: `Sfx.play`(기본 화면) · `Sfx.play_at`(기본 경기) 마지막 인자에 `Preferences.BUS_*`. 직접 `AudioStreamPlayer` 를 만들면 `bus = Preferences.bus(Preferences.BUS_…)`. 볼륨에 `Preferences.sfx` 같은 설정값을 곱하지 말 것(버스가 이미 건다 — 두 번 줄어든다).
- **사람 전용 충돌 층 = 값 4**(`TableView.PLAYER_ONLY_LAYER`, 사람 마스크 5). 레인을 막는 벽은 여전히 금지(test_game_look). 머신 올라서기 막는 벽 `MachineClimbGuard` 만 예외로 시험이 따로 본다.
- 던진 물건 그리기: 방장 = 물리 걸음 사이 섞기(`prev` + fraction), 손님 = `fly` 속도로 포물선 외삽 + `_fly_error` 녹이기. 소품 중력은 `LoungeWorld.GRAVITY` 한 상수를 방장 물리와 손님 예측(`_predict_flight`)이 같이 쓴다 — 따로 두지 말 것. 규칙: `docs/개발_주의사항_렉과_핑.md` 9번. [파일별 기록](2026-12-05_흐림_점수판_벌칙명중_소리_던진물건.md)

---

# 2026-12-03 · 경기 HUD 를 시안대로 바꿈

- 오른쪽 위 효과 아이콘은 `card_effects["effect_icons"]`(방장 `MatchCards._effect_icons`)를 그린다. **새 카드가 효과(`rules.effects`)를 남기면 저절로 아이콘이 생긴다** — 카드 그림 가운데 원을 오리므로(`EffectIcons.ART_UV`) 카드 그림 구도가 바뀌면 이 값을 맞출 것.
- 아이콘 고리 색(좋음/나쁨)은 `CardCatalog.helps_target`(대상 SELF·CASTER = 좋음). 설명판 한 줄은 `CardCatalog.SHORT_TEXTS` — **새 카드를 넣으면 여기에도 한 줄**(없으면 빈 줄).
- 킬로그에 띄우고 싶지 않은 새 줄은 `KillFeed.HIDDEN_ICONS` 아이콘으로 보낼 것. 그냥 카드를 쓴 줄은 `played` 아이콘이다(봇 반응 `bot_social._react` 는 `card` 와 같게 본다).
- 남이 쓴 카드 알림은 카드 그림만 화면 오른쪽 가로 줄(`CardAlert.ROW_RIGHT` = 가장 오래된 카드 칸, 왼쪽으로 `SPACING`)에 뜬다. 알림이 다 접혀 들어오면 `landed` → `EffectIcons.release` 로 아이콘을 바로 보인다. 나이(`age`)는 프레임 delta 로 센다 — 촬영 스크립트처럼 프레임을 붙잡으면 벽시계보다 늦게 간다.
- UI 문장은 해요체로 통일한다(카드 효과 한 줄·못 쓰는 이유 · 2026-12-03 사용자 결정). 새 카드의 `SHORT_TEXTS`·긴 설명 `text`·새 막힘 이유도 "~해요/~없어요"로.
- 계산 줄(`ui/dart_formula.gd`)은 `RoundRules.resolve_dart` 의 formula 모양("20.0 → ×2 = 40.0" + "점")에 기댄다. 그 식 글을 바꾸면 `DartFormula.steps` 도 같이.
- 쓴 카드가 날아가는 곳 = `LoungeHUD.card_landing()`(효과 칸 오른쪽 끝 새 칸). 효과 칸 배치(`EffectIcons.SLOT`·`PAD`)를 바꾸면 `landing_rect` 계산도 같이.
- 새 HUD 요소는 여전히 `LoungeHUD._update_focus` 목록에 넣는다(조준 집중 때 흐려짐). 화면 확인 도구 `.godot/render_hud_apply.gd`(Git 제외). [시안·적용 기록](2026-12-03_HUD시안.md)

---

# 2026-12-01 · 캐릭터 재제작(준·솜·온)

- 준·솜·온의 몸 모양은 이제 `character_look_data.res` 의 `clean` 칸(머리·팔·상의·바지·깃·헤어·대머리 두피·손 모양)에서 온다. 승인 모델은 뼈·애니메이션·소켓만 쓰고 메시는 통째로 갈아 끼운다(`CharacterLooks._clean_*`). `.res` 는 생성물 — 손으로 고치지 않는다. 굽는 도구는 저장소 밖(디자인 담당 PC `C:\Users\Public\darty_char_lab`)이다.
- **보조 관절 `jx_*`** (`character_joints.gd`)는 실행 중에 뼈대에 붙는다. 뼈 이름으로 팔·다리를 고르는 코드를 새로 쓰면 `Joints.owner_of(이름)` 으로 원래 뼈 이름을 얻을 것(안 그러면 팔꿈치·손목 살이 빠진다). `BONES`·`LEG_BONES` 순서는 자료와 묶여 있어 바꾸지 않는다.
- 손 모양은 블렌드 셰이프다. 3인칭 = RightGrip·LeftPinch·RightLarge·ElbowR·ElbowL, 1인칭 = `HandShapes.VIEW_SHAPES` 9개 + ElbowR. 한 메시의 면은 셰이프 수가 같아야 한다(`HandShapes.same` 으로 채움).
- **1인칭 손목을 더 꺾지 말 것.** 한계는 `first_person_hand_view.gd` 의 `wrist_hold`·`wrist_snap`·`wrist_prop`·`wrist_sip`·`wrist_pour`. 모양이 마음에 안 들면 손이 아니라 아래팔(팔꿈치 자리)을 옮긴다. `roll_offset` 을 크게 돌리면 다시 손목이 40도 넘게 젖혀진다.
- 앉은 자세는 `character_seat_pose.gd` 한 곳. 발바닥 높이 `SOLE_DROP` 과 `RoomKit.SEATED_SOLE_DROP` 은 **같은 값**이어야 한다. 바꾸면 `pub_game.tscn` 의 FootRing 9개도 다시 만들 것.
- 꾸미기 칸(`PlayerOutfit.SLOTS`)과 헤어(`CharacterLooks.HAIRS`)는 **뒤에만** 붙인다(저장·네트워크 번호). 새 소품 = `outfit_extras.gd` 함수 하나 + `SLOTS` 이름 + `PlayerWallet.PRICES` 값. 새 칸이면 `wardrobe.gd ICON_SHOTS` 도.
- 몸통에서 튀어나온 소품은 `outfit_extras.gd GUARDS` 에 막대를 적어야 팔이 피한다.
- 남은 것: 기본 캐릭터·펍 손님의 3인칭 팔·윗바지와 예전 헤어 7개는 예전 방식 · 온 피부색 결정 · 소품 가격은 어림값. [파일별 기록](2026-12-01_캐릭터재제작_손목_앉은자세_대머리_꾸미기31종.md)

---

# 2026-11-30 · 점프 높이 = Space 누른 시간

- 조작 dict 의 `"jump_held"`(bool)가 높이를 정한다. **봇·자동 점프는 이 키를 넣지 말 것** — 없으면 최대 높이다. 사람 입력(GameView·F6 local_input)만 Space 누름 상태를 넣는다.
- 최대 높이(JUMP_SPEED·GRAVITY)는 점프로 다트 막기 기준(test_body_block)이라 그대로다. 낮은 점프 높이를 바꾸려면 떼었을 때 쓰는 중력(지금 FALL_GRAVITY)을 바꾼다 — 떨어지는 빠르기도 같이 바뀌니 따로 상수를 둘 것.
- 점프 모션 배속은 `CharacterMotion.land_in`(PlayerView 가 매 프레임 넣음)을 본다. 다른 화면은 `_jump_cut` 을 몰라 꼭대기를 지난 뒤부터 맞춘다.

---

# 2026-11-30 · 화질별 계단선 방지

- 화질(가벼움·기본·높음)의 3D 설정은 `PlayerPreferences.apply_3d_quality` 한 곳(`RENDER_SCALE`·`USE_TAA`·`SCREEN_AA`·`MSAA` 표). 기본·높음 = TAA, 가벼움 = FXAA, 1 미만 배율은 FSR1 확대.
- 다트판 숫자는 `BoardView.RaisedText`(3D 글자 + 넓힌 윤곽 테두리). **TextMesh 에 FontVariation 굵게를 쓰지 말 것** — 4·8 등에서 앞면이 안 생긴다. 시험은 `as BoardView.RaisedText` 로 `.text` 를 읽는다.
- MSAA 는 '높음'(성능 좋은 컴퓨터용, 4배)에만 둔다 — 내장 그래픽에서 2배만으로 GPU +10ms(측정). 가벼움·기본에 넣지 말 것. FSR2 도 +12ms.
- TAA 는 빠르게 움직이는 작은 물체에 잔상을 남길 수 있다. 날아가는 다트가 번져 보이면 그 노드에만 처리하거나 기본 화질을 SMAA 로 내릴 것.
- 지글거림 점검 도구(Git 제외): `.godot/shimmer_qa.gd`(차이 그림 + 같은 평면 겹침 검사) · `.godot/aa_fps_bench.gd`·`aa_taa_bench.gd`(설정별 프레임). 펍 테마로 찍으려면 `theme_id = 0` + `lounge.apply_theme()`.

---

# 2026-11-30 · 무효(×0) = 판 초기화

- 무효는 대상이 없다(카드 목록 `Target.ALL` · `Timing.INSTANT`). 규칙 쪽은 `RoundRules.wipeable(effect)` 한 곳이 "지울 효과"를 정한다 — 카드가 아닌 벌칙은 `NOT_CARD_KINDS` 에 넣는다.
- **새 카드가 효과 목록(`rules.effects`) 밖에 상태를 남기면**(지뢰처럼 `MatchState.mines`·속박처럼 CardWorld) `MatchCards._wipe_board` 에서 지우고 `_has_board_traces` 에도 넣을 것. 안 넣으면 무효로 안 지워지고, 그것만 남았을 때 무효를 못 쓴다.
- 이미 끝난 결과(점수·손패·차례·시간)는 되돌리지 않는 것이 사용자 결정이다 — 되돌리기 장치(`Effect.undo`)를 다시 만들지 말 것.
- 화면 쪽 "쓸 수 있나"는 `card_effects["nullify_ready"]`(방장 `_sync`) → `MatchCardActions.context_problem`. 방장은 `RoundRules.use_problem` 에서 `has_wipeable()`(F5 는 `MatchRules` 가 경기 쪽 흔적까지 본다)로 다시 확인한다.

---

# 2026-11-29 밤 · 6가지 요청

- 투척선 알림은 `game/throwing/oche_warning.gd`(보이기 전용). 넘은 채 던지기를 **막으려면** `GameView.can_throw_from` 을 고칠 것(팀 결정 대기).
- 이름표는 `ui/name_plates.gd`(CanvasLayer)가 그린다. `PlayerView.use_screen_plate(true)` 면 3D `_label` 은 숨지만 `text` 는 계속 갱신 — 시험·화면 없는 서버가 읽는다.
- 음식 목록 `LoungeWorld.FOOD`, 묻는 모양은 `ui/screen_splat.gd` `LOOKS` 표 한 곳. 새 음식 = 표 한 줄 + `prop_looks` 모양 + `FOOD_FEED` 문구.
- 손님 방해는 `game/lounge/npc_mischief.gd` 하나(방장만 결정 · 상태 "roam" · 이벤트 `npc_plan`/`npc_react`). 손님이 든 소품 holder = `NPC_HOLDER(−100) − 손님 번호`.
  **다트는 머리 꼭대기 높이(1.6~1.7m)로 지나간다** — 다트를 막게 할 NPC 는 투척선 바로 앞(z −3.95~−4.5) · 던지는 줄 위(±20cm)에 있어야 한다(`BLOCK_POINTS` · `_lane_x`).
- 몸에 맞은 다트는 `game/dart/body_pin.gd`(뼈에 붙음 · `STUCK_SECONDS` 5.5 + `FADE_SECONDS` 0.8). 다트를 바로 지우는 코드를 새로 넣지 말 것(허공 다트 원인).
- 손님 위치를 시험에서 직접 옮길 땐 `_roams[npc]` 의 `pos`·`seated` 를 같이 바꿀 것(단계를 건너뛰면 `seated` 가 남아 앉은 자세로 뜬다).
- 2인 접속에서 참가자는 방 설정(테마)을 받으면 라운지를 다시 만든다 — 시험에서 손님 노드를 미리 잡아 두지 말고 이름으로 다시 찾을 것. [변경·검증 기록](2026-11-29_밤_6가지요청_선알림_이름표_음식_NPC방해_손잡기_몸다트.md)

---

# 2026-11-29 인수인계 — 무효 되돌리기 구조(Git 에 안 올림)

- 새 카드가 쓰는 순간 무언가를 바꾼다면(과녁·손패·사람·시간) **`effect.undo` 에 되돌릴 값을 적고 `MatchCards._undo` 에 한 갈래**를 더할 것.
  안 그러면 무효가 상태만 NULLIFIED 로 바꾸고 흔적이 남는다. 끝난 뒤에도 되돌릴 카드면 `RoundRules.UNDO_AFTER_DONE` 에 이름을 넣는다.
- 과녁 카드는 `BoardLayout.apply_card_change` 의 반환값(perm·numbers·overrides·blocked·hidden)으로 다시 쌓는다 — 숫자 섞기는 자리 순서(perm)라
  앞 카드를 지워도 뒤 섞기를 다시 걸 수 있다.
- 차례 바꾸기는 차례를 다시 시작해 다트 턴 번호가 바뀌므로, 쓴 뒤 `effect.turn_serial` 을 새 번호로 고쳐 둔다(`_swap_turn`).
- 멀티 테스트(`tests/run_multiplayer.py`)는 팀원 11-29 커밋 뒤로 방장이 켜지는 데 ~15초라 기본 12초 대기에서 실패한다(코드 오류 아님).

---

# 2026-11-29 인수인계 — 다트 머신 받침 낮춤(Git 에 안 올림)

- 받침 높이는 `DartPedestal.DECK_DROP`(0.33m) 하나로 내린다. 과녁이 가장 크게·멀리 움직일 때 아래 끝(0.98m)보다 데크(0.95m)가 낮아야
  과녁이 받침에 묻히지 않는다. `BoardChaos.WINDOW_RADIUS` 나 `BOARD_Y` 를 바꾸면 이 높이도 다시 맞출 것.

---

# 2026-11-29 인수인계 — 과녁 크게 ×1.5 · 기본 방 파티(Git 에 안 올림)

- "머신 구멍"은 그림이 아니라 `BoardChaos.WINDOW_RADIUS`(2.16) 원이다. 과녁 크기·분리·이동이 이 안에 들도록 `fit_window` 가
  분리·이동 폭을 줄인다(판정도 줄어든 모양 그대로). 캐비닛 폭(양옆 1.2m)보다 커서 화면상으로는 캐비닛 밖으로 나갈 수 있다.
- 방 만들기 기본 = 파티(`FrontDoor.DEFAULT_PRESET`). 다른 곳의 `RoomSettings.new()` 는 여전히 캐주얼 기본값이다.

---

# 2026-11-28 인수인계 — 카드 정리 피드백 반영(Git 에 안 올림)

- **사용자 지시: 깃에 올리지 말 것.** 작업 트리에만 있다(커밋·푸시 안 함).
- 차례 제한은 `CardCatalog.turn_rule()`("others"·"mine") 한 곳이다. `MatchCardActions.context_problem`·손패 어둡게(`GameView._sync_hand_fan` →
  `HandFan.dimmed_slots` → `CardView.set_dim`)·카드 설명(`turn_text`)이 같이 읽는다. 새 차례 제한 카드는 카드 목록에 `"turn"` 만 적으면 된다.
- `CardView.set_dim` 은 앞면 재질을 어두운 짝(`dim_material_for`)으로 바꾼다 — `material_overlay` 는 1인칭 부채에서 안 보였다.
- 구역 카드 조준 고르기: `LoungeHud.aim_sector`(매 프레임 `_aimed_sector`) → 과녁 표시는 `LoungeHud.shown_sector` 를 `GameView` 가 읽는다.
  규칙이 꺼낼 때 넣는 무작위 기본 칸은 이제 과녁에 안 보인다(직접 고르거나 조준한 칸만).
- 두 값 카드 Z·X 는 넘기기가 아니라 바로 고르기다(Z = 0번 +5·홀, X = 1번 −5·짝 — `RoundRules.use` 의 choice 순서와 같다).
- 비행 계산이 과녁 모양을 볼 시각: `MatchController.solve_landing_in`(다시 계산할 때만 ≥ 0). `GameView.solve_dart` 가 읽는다.
- 화면 확인 스크립트: `.godot/card_fix_capture.gd`(Git 제외) → `output/card-fix-20261128/*.png`.
- 카드 정리 페이지: `output/card-catalog-v01/`(`src/build.py` 의 CHANGED·LATER 표), 카드 JSON 은 `.godot/export_cards.gd` 로 뽑는다.

---

# 2026-11-29 저녁 · 글꼴 · 손 관절 · 코인 · 모니터

- **글꼴은 `ui/lounge_style.gd` `font(kind)` 한 곳**(heading·body = 주아, logo = Impact 계열). 새 UI 는 `Style.font(...)` 를 쓰고 SystemFont 를 새로 만들지 말 것.
  글꼴을 안 정한 Control·Label3D 는 `Style.use_everywhere()`(main.gd 시작 시)로 주아가 된다 — F6 단독 장면처럼 main.gd 를 안 거치면 엔진 기본 글꼴이다.
- 주아에 없는 글자(●▲■◆ × · 화살표 · 드문 한글)는 맑은 고딕으로 대체된다. **배포 zip 에 `art/fonts/OFL.txt` 를 꼭 넣을 것**(Godot 내보내기가 .txt 를 안 넣음).
- 1인칭 손 손목 범위는 `fp_arm_ik.gd` `WRIST_FLEX/EXTEND/RADIAL/ULNAR`. 자세를 새로 넣으면 `FirstPersonHandView.last_wrist`(굽힘, 옆 °)로 범위 끝에 붙는지 볼 것.
  손가락 굽힘은 `approved_dart_grip._turn_part`(관절 중심 둘레 회전) — 정점을 직선으로 섞으면 면이 다시 말려 들어간다.
- 코인 주인: `TokenStacks.set_pile_owner(seat, 이름)`(Node.set_owner 와 다른 이름). 받침 반지름은 카드 칸에 닿지 않는 0.139m.
- 벽 점수판 케이스는 `score_wall.gd` `_ready`·`_build_header`·`_build_chin`. 옆 폭(SIDE 0.065)을 늘리면 오른쪽이 다트 머신 옆판에 묻힌다. [변경·검증 기록](2026-11-29_저녁_코인주인_손관절_주아글꼴_기계모니터.md)

---

# 2026-11-29 · 버튼 모양 · 로비 머신

- 버튼·판 모양은 `ui/darty_shapes.gd` 의 `ShapeBox`(StyleBox 를 스크립트로 그림)이고, 어느 버튼이 어떤 모양인지는 `ui/lounge_style.gd` `theme()` 한 곳에서 정한다.
  새 버튼은 `theme_type_variation` 만 고르면 된다(AccentButton = 다트 · SecondaryButton = 팔각 · DangerButton = 경고 띠 · ChoiceButton = 고르는 카드).
  한 버튼만 입장권으로 바꿀 때는 `Style.ticket(button, 색)`.
- `ShapeBox` 에 값을 더하면 `@export` 로 둔다 — 테마가 hover/pressed 를 `duplicate()` 로 만들어서, export 가 아니면 복사본에 안 넘어간다.
- 다트 포인터는 마우스를 올린 버튼의 `rotation` 을 0 으로 되돌린다. 버튼을 기울이려면 감싼 Control 을 기울일 것(`front_door._choice_card` 참고).
- 로비 머신·영사막은 `lobby_backdrop._show_machine()` 이 채운다. 경기 밖에서 영사막에 줄을 띄울 때는 `ScoreWall.show_rows(줄들)`.
- 좌클릭 충전 중에는 팀의 화면 확대(`_apply_charge_zoom`, 3→10%)와 내 조준 집중(HUD 흐리기 · 1인칭 손패 내리기 `HandFan.tuck`)이 같이 걸린다.
  조준 집중 목록(`LoungeHUD._update_focus`)의 예전 `_active_cards` 는 병합 때 `_used_cards` 로 바꿨다.
- 로비 카메라를 바꾸면 윗머리 전광판(화면 위)과 아래 창 남은 다트(화면 오른쪽 아래)가 둘 다 보이는지 확인할 것. [변경·검증 기록](2026-11-29_로비머신_모양다양화_방해카드부채.md)

---

# 2026-11-28 밤 · LED 전광판 · 토큰 코인 더미

- 머신 윗머리 표시기는 `led_marquee.gd`(LED 전광판), 아래 창은 `dart_counter.gd`(남은 다트)로 바뀌었다. 예전 `StatusText`·`ScoreText` Label3D 는 없다.
  글은 `DartMachine.show_turn` / `show_banner` 로만 바꾸고, 판 전체를 번쩍이는 연출은 넣지 않는다(사용자가 "깜빡임"으로 싫어함).
- 좌클릭 충전 중 `LoungeHUD.aim_focus()` 만큼 HUD 가 흐려진다. 새 HUD 요소는 `_update_focus` 목록에 넣는다.
- 토큰 개수는 방장이 모아 "tokens" 이벤트로 뿌린다. 토큰이 바뀌는 새 길이면 `GameView._send_tokens("match"|"shop"|"sync")`.
- UI 색은 `ui/lounge_style.gd` 상수만 쓴다(차콜 네이비·파치먼트·샌드 골드·세이지·브론즈·슬레이트·버건디). [변경·검증 기록](2026-11-28_LED전광판_조준집중_토큰코인_차분한UI.md)

---


---

# 2026-11-28 인수인계 — 다트 충전 확대

- **게임 카메라 화각은 `GameView._process` 가 매 프레임 `_view_fov` 로 되돌린 뒤 얹는다**(망원경 카드 → 충전 확대 순서).
  화각을 바꾸는 효과를 새로 넣으면 이 사이에 넣을 것 — 한 번만 바꾸고 두면 다음 프레임에 지워진다.
- 확대 수치는 `GameView.CHARGE_ZOOM_START`(3%)·`CHARGE_ZOOM_FULL`(10%)·`CHARGE_ZOOM_RATE`(12/초). `tests/test_charge_zoom.gd` 가 같은 상수를 본다.

---

# 2026-11-28 인수인계 — 카드 사용 HUD(A 보완안)

- **'적용 중' 카드 줄(`ui/active_cards.gd`)은 지웠다.** 오른쪽 위는 이제 `ui/used_cards.gd` 의 상대 사람별 묶음이고,
  걸려 있는 카드는 밝게 남아서 그 역할을 겸한다. 아래 11-25 메모의 `active_cards`·`CARD_SIZE`·`MAX_CARDS` 는 더는 없다.
- **기록 원본은 `MatchCards._used_cards`**(방장) → `card_effects["used_cards"]` = `Vector2i(카드 번호, MatchCards.UsedCard)`.
  "카드를 쓴 기록" = `rules.effects` 중 `uid > 0` 이고 `kind != "hit_penalty"` 인 것(쓴 카드·무효로 사라진 꺼낸 카드).
  `RoundRules` 에 uid 를 안 매기는 효과(몸 명중 어지러움·모두 어지러움 나눔)나 카드 아닌 효과를 새로 만들면 여기서 걸러지는지 볼 것.
- 기록은 `rules.effects` 와 같이 **라운드 단위**다(`begin_round` 가 비운다).
- **새로 쓴 카드는 "같은 사람의 기록 길이가 늘었다"로 안다**(`UsedCards.show_round`). 처음 보는 사람·라운드가 바뀌어 줄어든 경우는 날리지 않는다.
- 손패 위 내 줄 자리는 `HandFan.row_top()` 이 1인칭 부채와 같은 식(`row_card_size`)으로 잰다. 부채 줄 크기·높이를 바꾸면 따라온다.
- 날아갈 자리는 `LoungeHUD._flight_target` — 과녁 오른쪽 옆, 과녁이 화면 밖이면 조준점 오른쪽 위. '움직임 줄이기' 설정이면 날리지 않는다.

---

# 2026-11-28 · 조준점과 다트머신

점수 표시기는 스냅샷 변경 시에만 그린다. 펍 옷장 코너나 오른쪽 안내판을 편집한 뒤에는 pub_builder.gd의 --game-room-only로 경기 방을 다시 생성한다. [변경·검증 기록](2026-11-28_조준점_전자점수판.md)

---

# 2026-11-26 인수인계 — 왼팔 카드 자세

- **`deck_show.visible_hand()` 는 길이를 줄이지 않는다** — 아직 안 닿은 칸은 `-1` 이다. "카드가 있다"를 볼 때는
  `is_empty()` 가 아니라 `>= 0` 인 칸이 있는지로 볼 것(`game/table/held_cards.gd`).

---

# 2026-11-26 인수인계 — 구역 카드 F 고르기

- **구역 팝업은 이제 F 로만 뜬다.** `use_lifted_card()` 가 `_picker_request` 를 적고, `_update_picker` 가 그 카드를 들고 있는 동안만 띄운다.
  11-24 인수인계의 "choice: sector 를 주면 자동으로 뜬다"는 이제 "F 를 누르면 뜬다"로 읽을 것.
- **"아직 안 골랐다"는 `card_effects.choice` 로 알 수 없다** — `round_rules.lift` 가 꺼내는 순간 무작위 칸을 넣는다.
  사람이 직접 고른 카드는 `_sector_confirmed` 로 따로 기억한다(Z·X `_cycle_choice` 와 팝업 `picked` 가 적는다).
- 팝업에서 고른 뒤 바로 쓰는 것은 **고른 칸이 상태로 돌아왔을 때**(`_use_after_sector` 와 같아졌을 때) 한다 — 손님은 한 박자 늦어서다.
- 막힘 검사(`_blocked_card_reason`)는 팝업보다 **먼저** 한다. 순서를 바꾸면 이미 막힌 카드도 팝업부터 뜬다.
- 휠 넘기기는 팀원 것(`_unhandled_input` 맨 앞, 11-25)이다. 구역 카드 흐름은 휠·Q·E 어느 쪽으로 넘겨도 같다.

---

# 2026-11-26 인수인계 — 1인칭 손패 입체감

- **입체감 판(두께 띠·그림자)은 1인칭 손패만 붙인다.** `HandFan.depth_cues` 가 true 일 때 `set_card` 가 `CardView.add_depth_cues()` 를 부른다.
  `set_layers` 보다 **먼저** 불러야 판들도 같은 레이어를 받는다.
- **그림자 판 거리는 줄 간격(`ROW_STACK_STEP` 3mm)보다 짧아야** 바로 뒤 카드 앞면 위에 보인다. 카드 크기 배율이 거리에도 곱해지므로
  `_follow_contact_shadow` 가 `size` 로 나눠 세상 거리로 맞춘다. 줄 간격을 바꾸면 그림자도 같이 볼 것.
- `CardView.clear_mark()` 는 `_edge`·`_contact_shadow` 를 지우지 않는다(사용 표시만 지운다).
- 부채꼴을 키우면 카드 아래가 화면 밖으로 나간다 → `ROW_ARC_RAISE` 로 줄을 올린다.

---

# 2026-11-25 인수인계 — 피드백 네 가지

- **벌칙 카메라는 `GameView.PUNISH_VIEW` 고정 자리**다. 1인칭(판과 함께 도는 눈)은 어지러워서 버렸고
  `BoardView.victim_eye` 와 `BoardVictim.EYE_FORWARD` 는 지웠다 — 되살리지 말 것.
- **휠은 손패 넘기기에 쓴다**(`ui/lounge_hud.gd _unhandled_input` 맨 앞). F5 에서 휠을 쓰는 곳이 여기뿐이니
  새로 휠을 쓰려면 여기와 부딪히지 않는지 먼저 볼 것.
- 적용 카드 크기는 `ui/active_cards.gd CARD_SIZE` 하나다. 키우면 `MAX_CARDS` 도 같이 줄여야 줄이 화면을 안 넘는다.
- 턴 제한시간은 `RoomSettings.dart_seconds`(기본 60)에서 `MatchConfig.turn_seconds` 로 넘어간다.
  기본값을 또 바꾸면 `tests/test_lounge_rules.gd` 의 되돌림 값 검사도 같이 고쳐야 한다.
- ⚠️ **`tests/test_arcade.gd` 가 깨져 있다**(큐대가 안 부러진다). 팀원 커밋 `de2b4c5`(소품 잡기)부터다.
  선행 런타임 오류 없이 `lounge._launch` 뒤 0.8초 안에 `broken` 이 서지 않는다 — `lounge_world.gd` 의
  `_launch` / `_physics_process` / `_process` 변경을 볼 것.

---

# 2026-11-25 인수인계 — 구역 팝업과 적용 카드 줄

- **팝업을 다시 띄울지는 `SectorPicker.should_open(wants, opened, done)` 하나가 정한다.**
  닫을 때 `opened` 만 비우면 다음 프레임에 되살아난다(겪은 버그). 닫은 카드는 반드시 `done` 에 남길 것.
- **Esc 는 `GameView.close_popups()` 가 먼저 먹는다.** 화면 위 팝업을 더 만들면 여기에 같이 넣어야
  Esc 가 설정 창을 열어 버리지 않는다.
- **`lounge_hud` 는 GameView 가 아니라 GameHUD 의 자식**이다(`ui/game_hud.gd` 가 만든다).
  `game.find_child("LoungeHUD")` 로는 못 찾는다 — `game.lounge_hud` 를 쓸 것.
- **적용 중 카드 그림은 `card_effects["active_cards"]`**(카드 번호 배열, 겹치면 여러 번)를 본다.
  글 줄(`details`)과 같은 조건으로 고르므로 둘이 어긋나지 않게 `_effect_cards` 와 `_effect_details` 를 같이 고칠 것.
- 오른쪽 위 자리 순서는 **카드 그림 → 킬로그**다. `_process` 에서 카드 줄이 먼저 자리를 잡고 킬로그를 민다.

---

# 2026-11-24 인수인계 — 구역 팝업과 다섯 가지 수치

- **구역 카드는 `ui/sector_picker.gd` 팝업을 쓴다.** 새 구역 카드를 만들면 `"choice": "sector"` 를 주면 자동으로 뜬다.
  팝업이 떠 있는 동안 마우스가 풀리고(`MOUSE_MODE_VISIBLE`) 닫으면 다시 잡는다.
  **그림은 팝업의 `_draw` 한 곳에서 그린다** — 자식 Control 의 draw 신호나 자식 ColorRect 막을 쓰면 어긋난다(겪어 봤다).
- (2026-12-20 부터 지뢰는 다트판이 아니라 바닥에 심는다 — 맨 위 "바닥 지뢰" 항목.)
- **`DartMachine.BOARD_Y` 를 바꾸면 `layout_signature` 가 바뀐다.** 반드시
  `pub_builder.gd -- --game-room-only` 로 `pub_game.tscn` 을 다시 만들 것.
- **투척 중력은 `game/dart/dart_config.gd` 한 곳**이다(판정·그림·F6 시연이 같이 쓴다). 올리면 포물선이 커지는 대신
  충전 부족 벌이 같이 커진다 — `.godot/check_arc.gd` 로 재 보고 고를 것.
- 차례 팝업은 라운지 HUD 에만 있다(실제 경기는 늘 사교 방이다). 예전 `ui/game_hud.gd` 에는 없다.

---

# 2026-11-24 인수인계 — 저사양 최적화

- **묶은 원본은 이제 지워진다**(`art/static_batch.gd`). 묶인 메시를 이름으로 찾아 쓰면 안 된다.
  묶기에서 빼야 하는 소품은 `NO_BATCH_NAMES` / `NO_BATCH_PREFIXES` 에 넣을 것.
- **그림자는 `TableView.trim_shadow_casters()` 가 묶기 직후에 걸러낸다.**
  새로 넣은 소품이 그림자를 꼭 만들어야 하면 `SHADOW_MIN_SIZE`(0.2m)보다 크거나 그림자 조명 사정거리 안에 있어야 한다.
  방에 그림자 `DirectionalLight3D` 를 추가하면 거리 기준은 저절로 꺼진다(크기 기준만 남는다).
- **성능을 잴 때는 전체 프레임 시간이 아니라 GPU 시간을 따로 볼 것** — 이 PC 는 CPU 쪽에 묻혀서 GPU 변화가 안 보인다.
  `RenderingServer.viewport_set_measure_render_time(rid, true)` 뒤 `viewport_get_measured_render_time_gpu(rid)`.
- 아직 안 본 것: 런타임 텍스처 약 1GB(디스크 임포트는 194MB) · 조명 24개 · 실제 저사양 PC.

---

# 2026-11-24 인수인계 — 벌칙 회전 조종 · 토큰 표시

- **결과 창은 두 개다.** 타이틀 화면에서 만든 방은 늘 `social_lobby = true` 이므로 실제로 보이는 것은
  `ui/lounge_hud.gd` `_update_result()` 다. `ui/game_hud.gd ranking_text()` 는 사교 방이 아닌 경로용이다.
  **결과 화면에 무언가를 더할 때는 두 곳 다 고칠 것.**
- **벌칙 회전각은 공식이 아니라 상태다.** `MatchState.punish_angle`·`punish_spin`·`punish_dir` 을 방장이 적분해 보내고
  방장·손님이 `MatchController._tick_punish_spin` 으로 같이 굴린다. 방향이 바뀌면 `_publish()` 로 다시 맞춘다.
  과녁 모양이 필요하면 `BoardChaos.from_ages(...)` 가 아니라 **`controller.chaos_shape()` / `shape_at(elapsed)`** 를 쓸 것.
- **묶인 사람 몸통이 판 한가운데를 지나므로 정중앙(불)은 각도와 상관없이 맞는다.** 피할 수 있게 하려면
  `game/board/board_victim.gd` 의 `BODY_HALF_X`·`FEET_Y` 를 줄여 가운데를 비워야 한다.
- **라커룸 구매는 두 단계다**: 잠긴 카드 누르기(`_buying` 에 담김) → 아래 "토큰으로 사기" 버튼. 카드만 눌러서는 사지 않는다.

---

# 최신 인수인계 — 꼴찌 벌칙 · 토큰 (2026-11-23)

- 상세: `작업기록/2026-11-23_꼴찌벌칙_토큰_라커룸.md`.
- **벌칙은 새 Phase 가 아니다.** `MatchState.punish_target != 0` 이면 벌칙이고, 단계는 그대로 AIMING/FLIGHT/SETTLING 이다.
  벌칙이 **진행 중**인지는 `punish_target != 0 and phase in MatchController.DART_PHASES` 로 본다
  (FINISHED 뒤에도 `punish_target` 은 남는다 — 결과 화면이 누가 묶였는지 읽는다).
- **묶인 몸 치수는 `game/board/board_victim.gd` 한 곳**이다. 방장 판정과 화면 그림이 같이 쓰므로 한쪽만 고치지 말 것.
- **벌칙 회전은 카드가 아니라 `MatchController.board_ages()`** 가 소유한다. 과녁 모양이 필요하면
  `cards.shape_now(...)` 대신 **`controller.shape_at(elapsed)`** 를 부를 것(벌칙 회전이 빠진다).
- **토큰 규칙은 `app/player_wallet.gd match_reward()` 한 곳.** 결과 화면·실제 지급이 같은 함수를 쓴다.
  토큰은 스냅샷으로 주고받지 않는다 — 각 화면이 같은 순위·맞은 횟수로 각자 계산한다.
- **꾸미기 물건 값표도 지갑에 있다.** `art/characters/player_outfit.gd` SLOTS 에 물건을 더하면
  `PlayerWallet.PRICES` 의 같은 칸에도 값을 **맨 뒤에** 더할 것 — `tests/test_punishment.gd` 가 길이를 검사한다.
- 아직 없는 것: 꼴찌가 회전을 조종하는 2단계, 꼴찌 전용 카메라, 계정 서버에 토큰 올리기.

---

# 2026-11-23 · 로비 배경 놓아주기

- 상세: `작업기록/2026-11-23_로비배경_놓아주기.md`.
- **타이틀 뒤 펍은 경기 중에 살아 있지 않다.** `lobby/lobby_backdrop.gd` 가 타이틀이 `RELEASE_AFTER`(1초) 넘게 가려지면 `_release()` 로 SubViewport 를 통째로 지운다.
  - 그래서 `_table`·`_camera`·`_viewport`·`_thrower`·`_rig` 는 **null 일 수 있다.** 이 노드들을 밖에서 쓸 때는 `is_built()` 로 먼저 확인한다.
  - 돌아오면 `_process` 가 붙잡아 둔 `_packed` 으로 다시 짓는다. 펍 파일(`TABLE_PATH`)은 처음 한 번만 읽는다.
  - 로비 연습 다트는 놓아줄 때 함께 사라진다(의도된 동작 — 경기 뒤 돌아오면 깨끗한 과녁).
- **이 게임은 GPU 가 아니라 CPU·장면 복잡도에 묶여 있다.** 1인칭에서 해상도를 65% 로 낮춰도 안 빨라졌다.
  최적화를 할 때 해상도·후처리를 건드리지 말고 **노드 수와 그림자 던지는 메시**를 줄일 것.
- 아직 손대지 않은 것: 그림자 던지는 메시 2,104개 대 그림자 조명 2개 · 묶기로 숨긴 원본 473~568개가 트리에 남음 · "그래픽 품질 · 가벼움" 이 효과 없음.

---

# 최신 인수인계 — 경기 HUD 판 제거 · 카드 칸 흰 선 (2026-11-22 밤)

- 상세: `작업기록/2026-11-22_HUD배경제거_카드칸흰선.md`.
- **경기 HUD 에 새 판(배경)을 넣지 말 것.** 글자는 `Style.hud_label(parent, text, size, color)` 로 만든다(잉크 외곽선 + 그림자). 이미 만든 Label 은 `Style.outline(label, size)`. 판을 지울 때는 `Style.clear()`.
  - 판이 꼭 필요한 곳(경기가 멈추는 결과 창 등)만 `Style.card()` 를 쓴다. 이 판은 `SKEW` 만큼 기운다 — 곧게 하려면 `lounge_style.gd` `SKEW = 0.0`.
- **점수판 = `ui/score_list.gd`**: `show_players(players, active, me, title)`. `title` 을 비우면 제목(로고+"라운지")이 숨는다 — `LoungeHUD._update_scores` 가 대기 중에만 "라운지" 를 넘긴다. 결과 창 순위 줄도 `ScoreList.row(...)` 를 같이 쓴다.
- **킬로그 = `ui/kill_feed.gd`**: `show_feed(state.feed, delta)`. 줄 형식은 여전히 `MatchController.feed_entry` 가 정한다.
- **카드 칸 흰 선 = `room_seating.gd` `CARD_SPOT_*` 상수 + `art/pub/card_spot_line.gdshader`**. 칸 자리는 `TableCards.SLOT_X0/SLOT_GAP/SLOT_Z` 를 따른다 — 손패 칸 위치를 바꾸면 선도 같이 따라온다. 바꾼 뒤 `pub_builder.gd -- --game-room-only` 로 `pub_game.tscn` 재생성.
  - 선을 메시로 다시 만들지 말 것 — 프로젝트에 MSAA·FXAA 가 없어서 멀리서 점선처럼 끊긴다(셰이더가 fwidth 로 1화소 밑은 옅게 만든다).
  - `SeatMat_N` 노드 이름은 `TableView.show_seats` 가 쓰므로 유지. 예전 `PlayerMat`·`CardSlot`·`ReserveSlot`·`SeatSymbol` 은 없다.
- `TableCards.MAT_TOP` 0.017 → 0.006(매트 없음, 펠트 위). F6 예약 2칸은 선 없이 펠트 위에 놓인다.
- `tests/render_match_ui.gd` 는 이번 작업 전부터 "봇이 카드를 꺼내 들었다" 에서 실패한다(원인 미조사).

---

# 2026-11-22 · 펍 투척선과 월넛 다트머신 경계 분리

씬은 `art/dart_machine/dart_machine.tscn` 하나로 설치한다. 기구는 `dart_drive.gd`와 `flip_guard.gd`, 호스트·클라이언트 공통 변환은 `game/board/board_chaos.gd`, 번호와 꽂힌 다트는 `game/board/board.gd`, HUD 우선순위는 `ui/lounge_hud.gd`가 담당한다.

세로는 20번 양옆, 가로는 6번 양옆의 기존 섹터 경계 중 하나를 사용한다. 호스트가 카드당 한 번 방향을 정한다. 단독 사용 시 0.34초 동안 9도 정렬하고 두 덩어리를 벌린다. 숫자·불 조각·꽂힌 다트와 채점 기준이 같은 변환을 따른다. 원래 칸의 점수를 보존하고 노출된 보조판과 일반 다트의 가림막 착탄은 0점이다. 팀 변경 4db4d94까지 반영했으며 서로 다른 카드의 합성과 동일 카드 중복 제한을 함께 유지한다.

확대는 0.70초 동안 표면 20칸이 벌어지고 다음 0.38초 동안 후면 잎이 앞으로 결합하는 순서다. 연속 원형 받침이 전 구간에서 기계 내부를 가린다. 월넛 하부는 고정되고 후면 캐리지와 판이 움직인다. 좌우 수납함은 확대 크기에 맞게 바깥 레일로 이동한다. 왼쪽 잎은 녹색 착색, 오른쪽은 적갈색 착색이며 양쪽 모두 나뭇결과 금속 경첩을 쓴다.

펍 시험은 `--script res://art/dart_machine/oche_preview.gd`로 연다. 1·2 좌우 가림, 3·4 세로 경계, 5·6 가로 경계, 7·8 확대·축소, 9 다섯 조각, 0 기본, R 같은 턴 다시 시작이다. 마우스 왼쪽 버튼을 눌렀다 놓으면 실제 다트를 던진다.

펍에서 기본과 단독 효과 10개 상태로 한 발씩 던지고 화면을 저장했다. 확대와 왼쪽·오른쪽 가림을 함께 적용한 두 조건에서도 일반 다트의 가림면 착탄은 0점이었다. 판정·카드 기획·카드 균형·개발자 시험·일반 규칙·게임 외형 검사가 통과했다. 일부 SceneTree 시험 종료 때 Godot가 리소스 3개 잔류를 보고했다.

---

# 2026-11-22 월넛 폴딩 가림막 2차

머신 씬 진입점은 `art/dart_machine/dart_machine.tscn`이다. `dart_pedestal.gd`의 하부 외곽으로 보이는 월넛 몸체와 `TableView`의 볼록 충돌체를 함께 만든다. `flip_guard.gd`의 강판은 한 번 만들고 경첩 변환만 갱신한다. 판정은 `BoardChaos.shutter_spread`, `covered`, `shutter_depth`를 따른다. 일반 가림은 0.72초, 합성 좌우 교대에서는 앞쪽이 접힌 뒤 다음 쪽이 펼쳐진다. `BoardView`는 가림 경계에 걸린 번호를 같은 구역 안에서 조정한다. 바탕화면 2차 검토 폴더에서 19개 대화형 장면, 펍 투척선 사진과 독립 좌우 GLB 클립을 확인한다.

# 2026-11-22 캡스턴 보조판과 플립 가림판

`dart_pedestal.gd`는 고정 캐비닛·월넛과 차례 표시, `dart_drive.gd`는 캐리지·회전부·보조판, `flip_guard.gd`는 포켓 문과 분할 장갑판을 담당한다. 정상 득점판에는 구역별 숫자 하나를 배치한다. `BoardChaos.infill_radius`와 `shutter_radius/shutter_edge`를 그림·판정에서 공유한다. 호스트에서 보조판은 이동하는 뒤쪽 평면으로 막고 0점을 정산하며, 관통은 기존대로 카드의 가림 앞판을 통과한다. 검토 시연은 조립 경로와 정비 보기를 제공한다.

# 2026-11-22 머신 검토와 다음 맵 작업

외형과 부품 수정은 `art/dart_machine/`, 숫자·부착물은 `board.gd`, 합성 변환과 역변환은 `board_chaos.gd`를 확인한다. 사용할 수 있는 카드 56개와 이전 데이터용 3개를 검토 폴더의 카드별 연동표에 정리했다. 두 경기장의 좌표 제안·도면은 바탕화면 `DARTY_맵배치도_2026-11-21/codex_재배치_2026-11-22/`에 있다. 맵 재구성은 사용자 승인 후 진행한다.

# 최신 인수인계 — 방해 카드 수치 (2026-11-22)

- 상세: `작업기록/2026-11-22_방해카드_수치조정.md`.
- **수치를 바꾸기 전에 재는 도구가 있다**: `.godot/check_balance.gd`(카드마다 평균 점수) · `check_sweep.gd`(밀림 폭별 점수). Git 에는 안 넣었지만 같은 방법을 `tests/test_card_balance.gd` 가 쓴다.
- **방해 카드가 상대를 도와주면 안 된다**는 규칙을 `tests/test_card_balance.gd` 가 지킨다. 과녁 값을 바꾸는 카드를 만들 때 주의할 것:
  - **링 배수(`ring_multipliers`)를 무작위로 바꾸지 말 것** — 가장 넓은 싱글 링이 평균 ×2 가 되어 점수가 올라간다(점수 랜덤 변경이 +44% 였던 이유).
  - **고정·치환 값은 낮게** — 점수 고정이 1~20 이던 때는 높은 값이 걸리면 상대를 도와줬다.
- **조준을 미는 카드는 0.7 이상이라야 점수가 깎인다**(과녁이 위아래·좌우로 대칭이라 그냥 옮겨 가기만 한다). 실측: drop 0.45 → ±0%, 0.75 → −19%, 0.90 → −45%.
- 숫자 섞기·과녁 회전·어지러움은 **무작위 조준 기준으로 0%** 가 정상이다(노려 던지는 사람 전용). 이 숫자를 보고 수치를 올리지 말 것.

---

# 최신 인수인계 — 카드 시너지 제거 · 개발자 모드 (2026-11-22)

- 상세: `작업기록/2026-11-22_시너지제거_개발자모드.md`.
- **카드 협동 시너지는 없다.** `Effect.contributors`·`synergy_factor`·`BoardChaos.boost` 모두 삭제했다. 같은 효과는 한 번만 걸리고, 중복 거절은 `MatchCards.duplicate_reason` **한 곳**이 화면 안내와 방장 검증에 같이 쓰인다 — 새 카드를 넣을 때 여기만 보면 된다.
- `BoardLayout.apply_card_change(kind, choice, random)` 에서 **인원수 인자가 빠졌다**(옛 호출부를 복사하지 말 것). `BoardChaos.boost` 를 부르던 자리는 `pose()` 를 바로 쓴다.
- 카드 목록의 `"solo"` 표시는 없앴다(이제 모든 카드가 그 규칙이다). `"mod"`·`"aim"`·`"live"` 는 그대로.
- **개발자 모드는 ESC 개인 설정에서 켠다**(개발 빌드만, `Main.set_developer_mode`). `--developer` 실행도 그대로 된다.
  - 카드 시험대 = `MatchController.developer_card` → `MatchCards.developer_play`. 손패만 건너뛰고 **사용 경로는 진짜와 같다** — 새 카드를 만들면 여기서 바로 눌러 볼 수 있다.
  - 경기 조작 = `developer_set_score` · `developer_skip` · `developer_clear_effects` · `GameView.developer_teleport`.
  - 모든 치트가 방장에서 `is_server() and developer_enabled` 를 다시 본다. 새 치트를 넣을 때도 같은 줄을 넣을 것.
- 남은 판단: 시너지가 사라져 방해 카드가 약해졌다 — 수치 재조정은 팀 몫. `CARD_PLAN` 문서의 시너지 표도 정리 대상.

---

# 최신 인수인계 — 카드 59장 · 쓰는 순간 카드 모듈 · 다트 머신 (2026-11-21)

- **새 카드는 카드 목록(`card_catalog.gd` `CARDS`) 맨 뒤에만 붙인다.** 손패가 종류 번호로 오가서 순서를 바꾸면 저장·네트워크 손패가 다른 카드가 된다.
  - 조준·몸·화면에 걸리는 값은 `"mod"` 이름 하나로(`RoundRules.dart_modifiers` 에 실림, 기본값은 `MOD_DEFAULTS`). 쓰는 순간 끝나는 카드는 `Timing.INSTANT` + `match_card_actions.gd` 의 `context_problem`/`apply` 에 한 칸.
  - `"live"` 카드는 F5 펍 경기 전용(F6 단독 시연에서는 안 나눠 줌). `"solo"` 는 협동 강화 없음.
- **카드를 쓸 수 있는지**는 방장(`match_card_actions.gd context_problem`)과 HUD(`lounge_hud.gd _blocked_card_reason`)가 같은 함수를 쓴다. 한쪽만 고치지 않는다.
- **판 효과는 그림과 판정이 같은 함수**(`BoardChaos` shape · `BoardLayout.ring_edges`). 새 판 효과도 여기에. 남은 머신 오류와 고칠 순서는 바탕화면 `다트머신_디자인/03`·`05`.
- **시험에 `--fixed-fps` 를 붙이지 않는다**(타이머 시험이 실패). 팀 공용 시험 22개는 APPDATA 를 임시 폴더로 돌려서 돌린다.
- 상세: `작업기록/2026-11-21_새카드28장_N키_맵정리_다트머신문서.md`.

---

# 2026-11-19 모션 검수 후 인수인계

현재 배포용 플레이어는 `art/characters/rigged/approved_character.glb`다. 다시 내보낼 때 생성기 옆의 `motion_review_patch.py`와 `reviewed_clips.npz`를 함께 사용한다. [검사 범위·게임 캡처·재현 절차](2026-11-19_전체모션_외형검수.md).

---

# 최신 인수인계 — 경기 화면 재사용 (2026-11-18)

- **라운지 방은 경기 화면(GameView)을 경기마다 새로 만들지 않는다.** 경기 시작·로비로 돌아오기 때 `app/main.gd` 가 `_game.begin_match(room)` 을 부른다(전용 서버만 예전처럼 새로 만든다).
  - 경기마다 처음으로 돌아가야 하는 값을 `GameView`·`MatchController` 에 새로 더하면 `begin_match`(game.gd) 나 `reset_match`(match_controller.gd) 에서도 되돌린다. 안 그러면 두 번째 경기에 지난 경기 값이 남는다.
  - 경기 안에서 붙였다 떼는 노드(봇 수다 담당 같은 것)는 `begin_match` 에서 새로 붙인다.
  - 보내는 쪽 번호(`_motion_sequence` · `_sequence` · `_request_number`)는 되돌리지 않는다. 받는 쪽(`_last_motion_sequence` · `_controls`)만 되돌린다.
  - `tests/run_lounge.py`(방장+손님 실제 연결)가 두 번째 경기가 깨끗한지 본다. 한 프로세스 확인용 시험 `test_match_reuse.gd` 는 커밋하지 않았다(사용자 요청).
- **확인용 시험은 저장소에 남기지 않는다**(2026-11-18 사용자 요청 "검증용 gd 나 스크립트 … 용량만 차지하는 거면 삭제"). 작업 중 확인용으로 만든 시험은 스크래치에 두고, 팀 공용·README 에 적힌 시험만 저장소에 둔다.
  - 이번에 지운 것: `test_asset_warmup` · `test_bot_walk`(커밋 39a459c) · `test_fp_grip`(커밋 445f67d). 필요하면 그 커밋에서 꺼낸다.
- **화면 없는 실행(헤드리스)에서는 스레드로 읽지 않는다.** 엔진의 가짜 그리기 장치가 여러 스레드 메시 만들기에 깨진다(`asset_warmup.gd start` · `lobby_backdrop.gd _ready`).
- 상세: `작업기록/2026-11-18_경기시작_대기없애기_화면재사용.md`.

---

# 최신 인수인계 — 봇 걷기 · 미리 읽기 · 타이틀 펍 (2026-11-17 밤 2)

- **봇 걷기를 고치면** 좌우로 떨지 않는지 본다(재던 시험 `test_bot_walk.gd` 는 11-18 에 지움 — 커밋 39a459c 에서 꺼낼 수 있다). 몸막 구역은 `TableView.in_block_zone`(투척선 앞 다트 홀 전체)이다.
- **연출에서 기다릴 때** `get_tree().create_timer` 를 쓰지 않는다. 그 노드에 묶인 트윈(`ShuffleMotions.pause(노드, 초)`)으로 기다린다. 경기에서 나가면 연출 노드가 먼저 트리에서 빠지기 때문이다.
- **경기 중에 새 모델을 load 하면** `app/asset_warmup.gd` 목록에도 더한다. 안 더하면 들어갈 때 다시 렉이 난다. 소품은 `prop_looks.gd` `REST`, 오락기는 `arcade_room.gd` 목록과 같아야 한다(맞춰 보던 `test_asset_warmup.gd` 는 11-18 에 지움).
- **타이틀 펍**(`lobby/lobby_backdrop.gd`)은 뒤에서 읽은 뒤 짓는다. 다 지으면 `built` 신호가 오고 `is_built()` 가 true 가 된다. 그 전엔 `_table`·`_camera` 가 비어 있다.
  - 시험·화면 찍기는 `built` 를 기다린다.
  - 경기 모델 미리 읽기는 펍 파일을 다 읽은 다음(`loaded` 신호) 시작한다(`main._start_warmup`).
- **메시 묶기 나누기**(`StaticBatch.optimize_spread`, `TableView.spread_batching`)는 타이틀 펍 전용이다. 경기 방에 켜면 오락실 색 바꾸기(`_recolor`)가 늦게 생긴 묶음을 놓친다.
- 상세: `작업기록/2026-11-17_밤2_봇좌우떨림_렉정리.md`.

---

# 최신 인수인계 — 다트 그립 · 크기 카드 · 힘 카드 바람 (2026-11-17 밤)

- **손 모양을 바꾸면** `tests/render_fp_arm.gd` 로 찍어 **손이 다트를 뚫는지 꼭 본다**(mm 로 재던 `test_fp_grip.gd` 는 11-18 에 지움 — 커밋 445f67d 에서 꺼낼 수 있다). 엄지 1~2° 차이로 뚫린다.
  - 값: `first_person_arm.gd` `GRIP_BEND` · `PINCH_NUDGE`(집는 자리 보정) · `LARGE_NUDGE`(큰 다트 비켜 두기) · `GRIP_ROLL` · `ELBOW_OPEN`. `GRIP_BEND` 를 바꾸면 두 NUDGE 도 다시 재야 한다.
  - 아래 오후 칸의 펜 쥐기 값(검지 30/50/20 · 엄지 20/15/10 · 45°)은 옛 값이다.
- **손에 든 다트 크기**: `HeldDart` 에 직접 배율을 걸지 않는다. `FirstPersonArm.held_dart(_held_dart_base, 배율)` 로 만든다. 팔에는 늘 `_held_dart_base`(배율 없는 자세)를 준다.
- **크기 배율**은 `DartView.LARGE_SIZE` 한 곳(손에 든 다트·날아가는 다트 F5·F6).
- **힘 카드 바람**: `dart.gd` `WIND_LAYERS`(길이·반지름·줄기 수·빠르기) · `WIND_SHADER_CODE` · `WIND_FADE_SECONDS`. 켜는 곳 = 비행 정보 `power`(`match_controller.gd _solve`) → `game.gd _show_throw`·`_redirect_throw`, F6 은 `dart_actions.gd _spawn_dart`.
- 상세: `작업기록/2026-11-17_밤_다트그립_크기힘카드.md`.

---

# 최신 인수인계 — 1인칭 다트 그립 · 던지기 몸짓 · 소품 얼굴 방향 (2026-11-17 오후)

- **1인칭 손 모양**: `art/characters/first_person_arm.gd`.
  - `GRIP_BEND`(손가락별 굽힘 각) · `GRIP_ROLL`(손을 다트 축 둘레로 돌림) · `_pinch_frame`(엄지·검지 끝마디 가운데 = 집는 자리).
  - 손에 든 다트 방향은 장면 `HeldDart`(game.tscn · card_round.tscn 둘 다)에 있다.
- **던지기 몸짓**: `art/characters/first_person_throw.gd`.
  - 위쪽 상수가 길이·구간·각이다.
  - 게임 `game.gd _animate_hand` 와 미리보기 `tests/render_fp_arm.gd`(→ `.godot/fp_arm/`)가 같은 함수를 쓴다.
  - 뼈 돌리기 = `FirstPersonArm.swing(아래팔, 손목)`. 다트를 쥔 동안엔 0 이어야 한다.
- **소품 방향**: 앞이 있는 RG Poly 소품은 `room_kit.gd` `FACE_YAW` 에 얼굴 돌림각을 적는다(로컬 +Z = 방 안쪽). 4면 렌더로 앞을 확인하고 적는다.
  - 고친 뒤 `pub_builder.gd -- --game-room-only` 로 다시 만든다.
- 상세: `작업기록/2026-11-17_1인칭다트그립_던지기몸짓_소품방향.md`.

---

# 최신 인수인계 — 경기 방 모듈 · 창밖 3D · 차례 아님 알림 (2026-11-16~17)

- **경기 방 고치기**: `art/pub/room/README.md`(모듈 지도)부터 본다. `game_room_builder.gd` 는 조립표(어느 구역을 어떤 순서로)만 있다.
  - 편집기에서 `pub_game.tscn` 묶음 노드에 마우스를 올리면 만든 파일·함수가 보인다(`GROUP_SOURCES`). 묶음을 새로 만들면 거기에 한 줄 더한다.
  - 노드는 `add_child(node, true)` 로 붙인다(읽히는 이름). class_name 대신 preload, 모듈끼리 서로 부르지 않게 한 방향.
  - 다시 만들기: `pub_builder.gd -- --game-room-only`. 생성기와 생성물을 같은 커밋에.
- **창밖**: `art/pub/street_outside.gd`(배치) · `street_night.gdshader`(재질 하나, instance 파라미터) · `street_motion.gd`(움직임, 메타 `motion`). 새 거리 모델은 `rg_poly_catalog.gd` `street_models` 에 더하고 굽는다(`stand_up`·`mark_glass`). 옛 `window_*` 그림·셰이더는 지웠다 — 아래 11-08·11-15 칸의 창밖 설명은 옛 방식이다.
- **오락실**: `Outside` 는 `ARCADE_SKIP`, 창 구멍은 `WindowPlugs`(펍에서는 숨김, `_trim_arcade` 가 켬). 셋 다 정적 묶기 제외.
- **NPC 던지기**: `lounge_world.gd` `npc_release_point`·`npc_throw_velocity`·`_arc_clear`(`NPC_RELEASE_*`·`NPC_ARC_*` 상수).
- **꾸미기 방 자리**: 그림 `room_fitting.gd` · 충돌 `TableView.FITTING_ROOM_BOX` · F 자리 `lounge_world.WARDROBE_DOOR` — 셋을 같이 옮긴다.
- **옷장 사진**: `wardrobe.gd` `ICON_SHOTS`(칸별 카메라). 새 칸을 더하면 여기에도 거리·방향을 더한다. 헤드리스에서는 안 찍는다.
- **차례 아님 알림**: `ui/turn_toast.gd`(모양·시간 상수), 띄우는 곳 `game.gd` `_warn_not_your_turn`(단계 = `TURN_TOAST_PHASES`).
- 상세: `작업기록/2026-11-16~17_창밖3D_꾸미기방_다트판양옆_차례알림_모듈정리.md`.

---

# 최신 인수인계 — 라운드당 다트 · 래그돌 · 꾸미기 방 · 맵 채우기 · 점수 팝업 (2026-11-15~16)

- 다트 수: `MatchPlayer.darts`(라운드 시작에 채움). 차례 밖 투척 = `MatchController.submit_stray` → `GameView.throw_stray`(방장 궤적) → `stray_dart` 이벤트.
- 쓰러짐: `player_fall` 이벤트 → `PlayerView` 가 애니메이터 끄고 `art/characters/ragdoll.gd`. NPC 보복은 `art/pub/npc_idle.gd` "화내기·보복" 묶음.
- 꾸미기: 목록·입히기 = `art/characters/player_outfit.gd`(preload 전용, class_name 없음), 화면 = `game/lounge/wardrobe.gd`, 네트워크 = `GameView._send_look`/`_accept_look`/`_apply_looks`(`look`/`looks`). 새 칸을 더할 때는 `SLOTS` 끝에 붙인다(저장된 번호가 밀리지 않게).
- 맵 장식: `game_room_builder.gd` `_indie_decor` → 반드시 `pub_builder.gd -- --game-room-only` 로 `pub_game.tscn` 다시 생성. 새 모델은 `rg_poly_catalog.gd` `used()` 에 키를 더하고 스크래치 원본 폴더(팩별 `Models/…` + `Textures/*atlas.png`, `.import` 없이)로 `rg_poly_baker.gd --bake --keys=…`.
- 창밖 그림: `art/pub/window_street_baker.gd --source=<Cartoon City 폴더>` 로 PNG 를 다시 굽는다.
- 점수 팝업: `art/fx/score_popup.gd`, 띄우는 곳 `GameView._show_score_popup`(스냅샷 `last_hit`). 크기·색 표는 파일 위 상수.
- 상세: `작업기록/2026-11-15_래그돌_라운드다트_꾸미기방_맵채우기_점수팝업.md`.

---

# 커밋 정리 기록 2026년 11월 12일

사용자가 카드 28종, 중앙 펜스 제거, 협동 시너지, 팔·졸림·NPC 수정과 테스트·공유용 PDF의 커밋 및 푸시를 승인했다. 아래의 미커밋·푸시 보류 표기는 각 작업을 기록하던 당시 상태다. 최종 커밋과 원격 반영 여부는 Git 이력을 기준으로 확인한다. 공유용 요약은 `output/pdf/DARTY_작업정리_2026-11-12.pdf`에 있다.

---

# 최신 작업 — 중앙 펜스 제거·협동 시너지 (2026-11-12)

- 사용자 승인 방식: 서로 다른 사용자가 같은 투척자에게 동일 방해카드 사용 → 2인 1.5배/3인 2배. 최대 3명, 자기 중복은 손패를 소모하지 않는다.
- 방해 16종을 처리하고 셔터·반전·값 카드에는 카드에 맞는 단계 변화를 적용했다. 방장 규칙이 기여자 peer ID와 배율을 확정한다. HUD/피드/비행 중 판정/원격 과녁에 반영한다.
- F5 공용 맵의 로프·기둥·금지판·투명 제한벽 6개 제거. 투척선 앞 다트 홀 전체에서 몸 판정. 바닥 매트·투척선은 유지. F6 시연의 별도 투척 보호 구역은 유지한다.
- `pub_builder.gd -- --game-room-only`로 F5 맵만 생성할 수 있다. `pub_game.tscn` 재생성 완료.
- 실제 4인 시너지 동기화·기본 멀티플레이·154개 스크립트 로드·규칙/아트 검사와 F5 렌더 확인 완료. 최종 run_first_idea의 2/3/4인 5라운드·시간 초과·봇 교체·오류 로그 검사까지 모두 PASS.
- 상세: `작업기록/2026-11-12_중앙펜스제거_협동시너지.md`. 미커밋, 푸시 보류.

---

# 최신 작업 — CARD_PLAN 28종 반영 (2026-11-12)

- 사용자 승인: 미정 네 항목의 기본안, 제안 수치, 연산의 현재 투척자 대상 적용.
- 활성 카드 28종 / 5개 분류. 삭제된 +10·×2·−20은 번호 보존용 비활성 항목만 남기고 지급·사용 제외. 안정 다트는 기존 활성 목록에 없음.
- 점수: 카드 사용 순서대로 계산, 음수·소수 한 자리. 점수판·순위·스냅샷·백엔드까지 전달. 카운트다운은 0.1점 정수 단위로 정확히 0/버스트 계산.
- Z/X로 정밀 조정의 ±5 또는 물리 구역(20칸)을 선택한 뒤 투척 전에 사용. 선택 칸은 과녁에서 금색으로 강조.
- 점수 고정: 82개 물리 구역 중 5~20개, 1~20점 중 한 값, 현재 라운드 전체에 유지. 나머지 과녁 값·움직임은 차례 종료에 복원.
- 재도전: 사용자별 경기당 1회, 자기 차례에만, 현재 차례 바로 뒤 3발 추가. 구역 지목: 성공 +15 / 실패 현재 선택 구역 싱글 점수 감점(미스도 감점).
- 몸 받기: 기본 15점·보상 카드 제거, 카드 없는 피격은 이번 라운드 약한 어지러움. 보상 카드 사용 뒤 피격마다 +30. 투척자는 차례 동안 취기/감도/난시 중 하나와 음성 피치 변조.
- 특수 다트: 30/30/30/10% 패턴, 실제 2~3발 생성·합산. 힘 증가는 속도 ×1.3. 큰 다트는 반지름 0.06 원의 4096개 표본 중 가장 많이 겹친 물리 구역(동률 방장 추첨).
- 최종 run_first_idea·run_multiplayer·run_lounge, 순수 규칙·153개 스크립트 로드·백엔드 4개 검사 모두 PASS.
- 실제 F5 HUD·분리·점수 변경·먹물·다중 다트 렌더 확인: `.godot/card_plan/`. 테스트 및 남은 확인 범위는 `작업기록/2026-11-12_CARD_PLAN_구현.md`.
- 미커밋. 푸시는 사용자 요청대로 보류. 시너지/조합 보상은 추가하지 않음.

---

# 최신 인수인계 — 카드 피드백·손·NPC 종료 (2026-11-11)

- `MatchCards.duplicate_reason`을 방장과 HUD가 같이 사용한다. 중첩되지 않는 6종은 손패를 소모하지 않는다. 봇도 중복 카드를 피하거나 내려놓는다.
- `card_effects.details`에 활성 효과·지속 범위·중첩 횟수를 보낸다. HUD는 비행 중 `다음 한 발`을 `이번 비행`으로 바꿔 표시한다.
- 졸림의 공용 강도는 0.18로 줄였다. HUD의 금색 표시는 조준 오차 예고이며 탄착점 예측이 아니다.
- 1인칭 손은 엄지·검지 끝을 그립 기준으로 쓰고 놓을 때 나머지 손가락까지 편다. `HAND_CHARGE_OFFSET`은 실제 경기/미리보기 공용.
- NPC 시가·서빙의 skeleton_updated 콜백은 트리 이탈 뒤 전역 좌표를 조회하지 않는다.
- 상세: `작업기록/2026-11-11_카드피드백_손연출_NPC종료.md`. 미커밋, 푸시 보류. 1번 카드 조합 판정은 건드리지 않는다.

---

# 최신 인수인계 — F5 졸림 카드 적용 (2026-11-11)

- `CardCatalog.DROWSY_AIM_SPREAD = 0.3`을 F5/F6가 함께 읽는다. 눈꺼풀 가림에 더해 각 발의 조준 오차도 적용한다.
- `MatchController._flight_input`은 `_solve` 전에 초기화하고 `drowsy_offset`을 저장한다. 비행 재계산마다 난수를 다시 뽑으면 안 된다.
- `MatchCards.FLIGHT_KINDS`에 drowsy를 포함해 비행 중 사용도 반영한다. 화면 설정과 상관없이 서버 판정에 적용한다.
- `tests/test_drowsy.gd`와 실제 F5 렌더 확인 완료. 상세: `작업기록/2026-11-11_졸림카드_F5적용.md`. 미커밋, 푸시 보류.

---

# 최신 인수인계 — F5 1인칭 팔 재조정 (2026-11-11)

- `render_fp_arm.gd`는 실제 game.tscn의 카메라·손·다트를 추출한다. tscn의 Transform3D 숫자를 Basis(Vector3, ...)로 베껴 쓰면 행/열이 뒤바뀌므로 복제하지 않는다.
- `first_person_arm.gd`: 4cm 하향 보정 제거, 자루 뒤쪽 쥐기·손목 회전. part_0은 오른팔 뼈 가중치로 면을 걸러 몸통을 제거한다(3인칭 원본 불변).
- F6 `gestures.gd`의 가리키는 손도 같은 리깅 팔을 사용한다. Point_R의 실제 검지 뼈 방향을 앞쪽으로 맞춘다.
- 실제 검증과 남은 범위: `작업기록/2026-11-11_1인칭팔_재수정.md`. 커밋 `05d52da` 완료, 푸시는 사용자 요청으로 보류.

---

# 최신 작업 — 1인칭 팔을 리깅 캐릭터 오른팔로 (2026-11-09)

- 상태: 헤드리스 검사 진행, 1인칭 팔 화면 확인(`tests/render_fp_arm.gd`). 사람이 F5 로 직접 던져 보지는 않았다. **미커밋**.
- 실제 경기에 남아 있던 마지막 옛 프로토타입 아트였다: `character_factory.create_hand()`(구 + 막대 벙어리장갑·소매).
- 이제 선수 몸과 같은 리깅 캐릭터의 오른팔을 쓴다(`art/characters/first_person_arm.gd`).
  스킨드 메시 9조각 중 오른팔 2조각만 켜고, 몸통은 카메라 뒤로 보내 근평면에서 자른다(뼈·메시를 건드리지 않는다).
  자세는 `Dart_Throw` 겨누기 한 장면 고정. 충전·반동 연출(`GameView._animate_hand`)은 그대로다.
- 다트 쥐기는 씬의 `HeldDart.transform` 을 받아 맞춘다(회전 숫자를 베껴 적지 않는다).
- 새 도구 `tests/render_fp_arm.gd`: 1인칭 팔만 몇 초 만에 찍는다(`.godot/fp_arm/`). 경기 전체 렌더는 이 PC 에서 10분 넘게 걸린다.
- **F6 가리키는 손(`card_round/flow/gestures.gd`)은 아직 옛 도형 손이다** — 그 코드가 옛 손 내부 노드를 쓰고 있어 따로 맞춰야 한다.
- 상세: `작업기록/2026-11-09_1인칭팔_리깅교체.md`.

---

# 최신 인수인계 — 바텐더 서빙 · 랜덤 음식 · 시가 · 비스트로 테이블 · 오락실 매점 · 전등 규칙 (2026-11-08 밤 늦게)

- 상세: `작업기록/2026-11-08_펍서빙_시가_오락실매점_전등.md`. 결정: `docs/DECISIONS.md` 2026-11-08(밤 늦게).

## 다이빙 태클 · 펍 과녁 벽「다트 무대」(2026-12-12)

- 태클 몸짓은 `art/characters/tackle_motion.gd` 한 곳의 열쇠 자세 표(`POSES`)와 시각표(`start`)다. 자세를 고칠 때는 표 숫자만 바꾼다.
  - 방장 판정(`game/match/card_world.gd` `_tackle`)이 이 파일의 `BODY_AHEAD`(엎드린 머리 앞끝) · `HANDS_AHEAD`(손끝) · `land_time()` 을 같이 읽는다.
    엎드린 자세 길이를 바꾸면 이 두 값도 다시 재야 "몸을 뚫은 뒤에 맞는" 문제가 다시 안 생긴다.
  - 모델 노드 눕히기는 `PlayerView._place_tackle_body()`, 1인칭 눈 높이는 `tackle_view_offset()`(최저 `TACKLE_VIEW_FLOOR`).
- 펍 과녁 벽 무대는 `art/pub/room/room_board_sides.gd`(펍 전용 `PubOnly/BoardStage`). 기둥 충돌은 `TableView.STAGE_COLUMN_X` · `STAGE_COLUMN_SIZE`.
  - 무대 뒤판 앞면(`STAGE_PANEL_FRONT` = 벽 + 0.095m)보다 앞으로 나오는 것을 과녁 벽에 새로 붙이면 펍에서 뒤판을 뚫고 보인다.
    오락실용 청록 판넬 · 큰 아치(`room_board.gd`)도 이 규칙으로 뒤판 뒤에 숨는다.
  - 고친 뒤에는 `pub_builder.gd -- --game-room-only` 로 `art/pub/pub_game.tscn` 을 다시 만든다(방 서명에 무대 기둥 값이 들어 있다).

## 섞은 안 UI(간판 낱말 메뉴 · 설정 창)

- 부품은 `ui/sign_parts.gd` 한 곳. 첫 화면(`lobby/front_door.gd`)과 설정 창(`ui/settings_panel.gd`)이 `const Sign = preload(...)` 로 쓴다.
  - 안쪽 클래스끼리 같이 쓰는 함수는 안쪽 클래스 `Kit` 에 둔다(안쪽 클래스에서는 바깥 파일의 static 함수를 이름 없이 못 부른다).
- **버튼은 꼭 `BaseButton`(슬라이더는 `Range`)을 이어받는다.** 다트 포인터(`ui/dart_cursor.gd`)는 그냥 `Control` · `Label` · `TextureRect` 를 바탕으로 보고 지나간다.
- 새 간판 낱말이 필요하면 그림부터: 실험실 `sign_assets.py`(저장소 밖)로 찍어 `art/ui/sign/<이름>_off/_on/_glow.png` 로 넣는다.
  그때그때 바뀌는 글은 `Sign.SignText`(같은 글꼴로 실행 중에 그림)를 쓴다.
- 설정 창 줄 칸 `BODY` 아래 끝은 방 안 "계속하기"(y 약 834) 위에서 멈춘다. 줄을 늘리면 스크롤로 넘어간다 — 칸을 키우지 말 것.
- 확인 버튼(적용 · 입장 · 참가)은 `Sign.BullButton`(코드로 그리는 과녁 불, 2026-12-12 — 전원 버튼 그림은 지움). 낱말 옆에 붙일 때는 `bull.attach(word)` 로 낱말 클릭도 받게 하고, 자리는 빛 번짐을 뺀 `body_rect()` 로 맞춘다.
- 방 만들기 · 참가 화면도 같은 부품이다(`front_door._clear(title)` · `_row` · `_page_bottom`). 입력 칸은 `Sign.field()`, 뒤 흐림은 `Sign.blur_backdrop()` 하나만 쓴다.
- 빛 번짐 그림(`*_glow.png`) 둘레는 알파 0 이어야 한다 — 조금이라도 남으면 어두운 바탕에 사각형이 보인다.
- 설정 창이 열리면 `front.set_covered(true)` 로 첫 화면 메뉴 · 모서리 글을 숨긴다(닫히면 되돌림). 첫 화면에 새 모서리 글을 붙이면 `_covered_nodes` 에 넣을 것.

## 노드 이름과 실행 중 노드

- **실행 중에 생기는 노드는 안쪽(internal) 자식으로 붙인다** — `add_child(node, false, Node.INTERNAL_MODE_BACK)`.
  - 대상: 서빙 잔·접시, 랜덤 차림, 시가·연기.
  - 방 생성기는 `_ready` 를 돌린 뒤 장면을 저장한다. 그냥 붙이면 그때 생긴 잔·음식이 `pub_game.tscn` 에 같이 굳는다.
- **같은 부모 아래 같은 이름은 엔진이 `@MeshInstance3D@12` 로 바꾼다.**
  - 이름으로 찾는 부품(예: 오락실이 빼는 `Pendant*`)은 겹치지 않는 묶음 노드 아래 둔다.
  - 펜던트는 `_pendant` 가 `Pendant_<자식 수>` 묶음을 만든다.
  - 남은 겹침: 벽등 `Sconce` 는 아직 `@Node3D@4xx` 로 바뀐다. 이름으로 찾는 곳이 없어 그대로 두었다.

## 뼈와 손 위치

- **뼈 수정기(CharacterPoseLayer: 마시기·가리키기 팔)가 바꾼 손 위치는 `Skeleton3D.skeleton_updated` 신호에서만 맞다.**
  - `_process` 에서 읽으면 수정 전 자세(허리께)다.
  - 시가(`npc_idle._place_cigar`)와 든 물건(`pub_service._on_skeleton_updated`)이 이 신호를 쓴다.

## 테이블 고정 · 서빙 동선

- `GameView._ready` 가 `table.transform = IDENTITY` 로 둔다.
  - 경기 규칙 좌표가 모두 원점 기준이라, 테이블을 옮기려면 TableView 상수를 고친다(씬에서 끌지 말 것).
- 서빙 동선은 `PubService.make(parent, server, lane, serve, lane_z, facing, sources, customers)` 한 곳에 숫자로 있다.
  - 바·조리대·스툴을 옮기면 `game_room_builder.gd` 의 `BAR_*`·`MICROWAVE_Z`·`COFFEE_Z`·`TableView.BAR_STOOLS_Z` 를 같이 본다.
  - 오락실은 `arcade_room.gd` 의 `SHOP_*`·`RACK_*`·`KITCHEN_*` 를 같이 본다.

## 테마별 가구 · 축음기

- 비스트로 테이블 충돌은 meta `pub_only` 상자다. 오락실에서는 `rebuild_pub` 가 `collision_layer = 0` 으로 끈다(`ARCADE_SKIP` 에 `BistroTables`).
- 축음기는 RG Poly `gramophone_classic` 이다.
  - Codex 축음기 GLB(`art/environments/roundhouse/pub/gramophone/`)는 안 쓰지만 남겨 두었다.

## 남은 판단

- NPC 4명·직원 1명 증가와 랜덤 음식(묶기 제외)의 그리기 비용 측정.
- 오락실 카드 테이블 위 놋쇠 등을 네온 등으로 바꿀지.
- 사람이 직접 보는 서빙·연기 느낌.

---

# 최신 인수인계 — 라운드하우스 모델 23종 (2026-11-08 늦은 밤)

- 상세: `작업기록/2026-11-08_라운드하우스_모델23종_통합.md`. 고치는 법: `art/README.md` "라운드하우스 모델(GLB)". 결정: `docs/DECISIONS.md` 2026-11-08(늦은 밤).
- **GLB 는 받은 원본이다** — 고치지 말고 같은 경로·이름으로 통째 교체만 한다.
  - 새 GLB 의 `.glb.import` 도 `gltf/embedded_image_handling=2` 로 둔다.
  - 열린 편집기 옆에서는 스크래치 사본에서 `--import` 한 뒤 `.import` + `.godot/imported/<이름>.glb-*` 만 옮긴다.
- **정적 묶기 제외 조건은 `scene_file_path` 가 `res://art/environments/roundhouse/` 로 시작하는 것**이다(`static_batch.gd` `ROUNDHOUSE_DIR`).
  - 다른 폴더에 텍스처 GLB 를 두면 묶기가 텍스처를 지운다. 이 조건을 넓힐 것.
- **오락실 덮개**: `LoungeWorld._recolor` 가 GLB 메시마다 `set_surface_override_material` 을 쓴다.
  - 펍이면 null 로 지운다.
  - 같은 메시에 다른 이유로 면 덮개를 쓰면 테마 전환 때 지워진다.
  - 대상은 `owner.scene_file_path` 가 roundhouse 인 메시뿐이다.
- 노드 이름으로 개수를 세지 말 것.
  - 같은 부모 아래 같은 이름은 `@Cabinet@2` 처럼 바뀐다.
  - GLB 안 뿌리 노드도 같은 이름이다(`CurtainPair/CurtainPair`).
  - `scene_file_path` 로 센다.
- 오락기 크기가 바뀌면 `CABINET_SIZE`·`CABINETS` 좌표(벽에서 0.04m)·`_fit_sign` 비율을 같이 본다. 진열장 글자는 `SHOWCASE_SIGN_Y`.
- 큐대 홈 높이 0.73 은 "중심 원점 + 반길이 0.71 + 바닥 여유 0.025" 에서 나온 값이다.
- 안 쓰게 된 RG Poly 구운 메시(`sofa`·`armchair`·`side_table`·`gramophone`·`hook` .res)는 남아 있다. 정리할지 팀이 정한다.
- 남은 판단:
  - GLB 105MB → 2026-11-08 밤 늦게 사용자 요청("푸시해")으로 커밋했다
  - 펍 그리기 호출 증가량 측정
  - 오락실 덮개 밝기
  - 선반 위 단 인형이 네온 간판 글자를 가리는 것

---

# 최신 인수인계 — 펍 만화 그림(창 밖 층 · 벽 포스터) (2026-11-08 밤)

- 상세: `작업기록/2026-11-08_만화그림_창밖_포스터.md`. 고치는 법: `art/README.md` "펍 만화 그림 고치기". 결정: `docs/DECISIONS.md` 2026-11-08(밤).
- **그림 원본은 `art/pub/pictures/*.svg`** 다. 같은 이름으로 고쳐 저장하면 방을 다시 만들 필요 없다(`pub_game.tscn` 이 경로로 참조). 새 그림을 더할 때만 `game_room_builder.gd` 의 `WINDOW_PICTURES`·`POSTER_PICTURES` 를 고치고 방을 다시 만든다.
- 창 밖 층의 실제 크기(깊이·폭·높이 m)는 셰이더 `far_size`·`street_size`·`front_size` 다. SVG 크기를 바꾸면 같이 바꾼다. 층 그림은 좌우로 이어 붙으니 양 끝에 걸친 물체를 두지 않는다.
- `.import` 는 `mipmaps/generate=true`·`detect_3d/compress_to=0`(무손실) — 기본값으로 되돌리면 멀리서 깜빡이거나, 편집기가 `.import` 를 혼자 바꾼다.
- 열린 편집기 옆에서 새 그림을 넣을 때: 스크래치 복사본에서 `--import` → `.import` 와 `.godot/imported/<이름>.svg-*` 만 옮긴다(실제 프로젝트에서 `--import` 금지).
- SVG `<text>`·blur 는 Godot(ThorVG)가 못 그린다 — 글자는 선(path), 빛무리는 투명해지는 방사형 그라데이션.
- 남은 판단: 창 밖 밝기(`brightness`, 지금 1.0 — 밤치고 알록달록), 포스터 문구 한글화 여부.

---

# 최신 인수인계 — 인원수만큼 자리 똑같이 나누기 · 앉은 다리 · 발걸이 (2026-11-08 저녁)

- 상세: `작업기록/2026-11-08_자리균등배치_앉은자세_발걸이.md`. 결정: `docs/DECISIONS.md` 2026-11-08(저녁).
- **경기 자리는 `TableView.seat_spot(자리)` 로 읽는다.** `SEATS[자리]` 를 직접 쓰면 3인·2인 방에서 의자와 어긋난다. `SEATS` 는 이제 4인 기본 자리(모두 반지름 1.4m)이고 F6 카드 라운드 시연과 방 생성기만 쓴다.
- 배치는 `GameView.sync_room` 이 방 상태가 올 때마다 `TableView.arrange_seats(room.shown_seats())` 로 정한다(정적 변수 — 방장·손님 모두 같은 방 상태로 같은 계산). 시험에서 배치를 바꿨으면 끝에 `arrange_seats([0,1,2,3])` 로 되돌릴 것.
- `seat_layout` 은 1μm 로 반올림한다. 안 하면 4.4+1.4 같은 float 끝자리 때문에 4인 자리가 `SEATS` 와 `==` 로 안 같아져 `test_prototype` 이 실패한다.
- **의자 옮기기**: `_apply_seats` 가 자리 노드(`SeatMat/SeatRug/SeatStool/SeatLabel_n`)의 생성 때 변환을 메타 `built_transform` 에 한 번 저장하고, 거기서 테이블 가운데 축으로 (새 방향 − 4인 방향)만큼 돌린다. 방을 다시 만들면 메타도 새로 잡힌다. `Seat` 로 시작하는 노드는 정적 묶기에서 빠져 있어야 움직인다.
- **앉은 다리**는 `CharacterPoseLayer._seat_leg` 가 AnimationPlayer 뒤에 허벅지·정강이를 `SEAT_THIGH`·`SEAT_SHIN` 방향으로 돌리고 발은 원래 방향을 지킨다. 세기 `seat_legs` 는 `CharacterMotion` 이 앉기 자세면 1 로(약 0.5초), 처음부터 앉아 있으면 바로 1.
- **발걸이 높이는 다리 각도에서 나온 값**이다: 고리 윗면 = 앉는 면 − `SEATED_SOLE_DROP`(0.378m). `SEAT_THIGH`·`SEAT_SHIN` 이나 캐릭터를 바꾸면 발바닥 높이를 다시 재서 이 값을 고치고 `pub_game.tscn` 만 다시 만든다(`pub_builder.gd` 통째 실행 금지).
- 남은 판단: 직접 앉았다 일어설 때 다리 바뀌는 속도(`SEAT_LEGS_RATE` 5), 3인 첫 자리 방향(`SEAT_START_YAW`), 발걸이 색.

---

# 최신 인수인계 — 카드 한 장씩 분배 · 앉은 몸 · 웅덩이 Decal · 창밖 셰이더 · 인원수 다시 정하기 · NPC 옷 (2026-11-08)

- 상세: `작업기록/2026-11-08_맵리디자인_롤셔터_NPC_감정표시.md`(오전) · `작업기록/2026-11-08_카드분배_바텐더옷_창풍경_인원수.md`(오후). 결정: `docs/DECISIONS.md` 2026-11-08.
- **손 부채는 덱 연출 뒤에 맞춘다.** `GameView._apply_state` 에서 `deck_show.sync` → `_sync_hand_fan` 순서다. 바꾸면 카드 7장이 한꺼번에 보인다. 아직 안 닿은 칸은 `DeckShow.visible_hand()` 가 -1 로 돌려주고, 한 장 닿을 때마다 `dealt` 신호가 온다. 새로 손패를 보여 주는 곳도 `visible_hand` 를 거칠 것.
- **앉은 몸 돌리기**는 `PlayerView._turn_body_in_chair` 가 `Model` 노드의 `rotation.y` 만 바꾼다(±`SEATED_TURN_LIMIT`). `PlayerView.rotation.y`(시선)는 건드리지 않는다. 모델 루트의 `rotation.y` 를 다른 데서 쓰면 서로 덮으니 주의.
- **창밖 그림 `WindowView`** 는 정적 묶기에서 빠진다(`StaticBatch.NO_BATCH_NAMES`). 묶이면 로컬 좌표(VERTEX)가 사라져 시차가 깨진다. 이름을 바꾸면 목록도 같이 바꿀 것. 원화 그림을 쓰려면 같은 메시에 텍스처 재질을 붙이면 된다.
- **웅덩이는 Decal** 이다(`BurstFx` splash). 바닥 높이 ±0.08m(`PUDDLE_DEPTH` 0.16)만 찍힌다 — 테이블 위처럼 높은 곳에는 안 찍힌다.
- **주크박스 충돌**은 `TableView.decor_blocks()` 의 `JUKEBOX_AT`·`JUKEBOX_SIZE`. `LoungeWorld.JUKEBOX` 는 이 상수를 가리킨다 — 주크박스를 옮기면 table.gd 한 곳만 바꾸고 방을 다시 만든다(`pub_game.tscn` 만, `pub_builder.gd` 통째 실행 금지).
- **인원수 바꾸기**: 대기실에서만 `RoomState.resize(capacity, bot_count)`. 서버 `_accept_settings` 는 방 종류(solo·private·social)는 잠그고 인원·봇 수만 `resize` 로 넣는다. 사람 수보다 적게는 못 줄이고, 넘치는 봇은 번호 큰 봇부터 뺀다. 빈 의자는 `shown_seats()` 가 `seat_order` 로 다시 고른다(2인 = 0·2번 마주 보기).
- **NPC 옷** `art/pub/npc_outfit.gd`: 뼈마다 `BoneAttachment3D "Outfit_<뼈>"` + 자식 `"Rest"`(그 뼈 쉬는 자세의 역변환) 아래에 메시를 둔다 → 옷 좌표는 **뼈대 공간**(서 있는 몸 기준 m)으로 적는다. Tripo 몸 치수는 오후 작업기록 8절. 차림은 `NpcIdle.spawn(..., dress_as)` 와 `@export outfit` 으로 고른다.
  - `MeshKit.own_tree` 는 인스턴스 씬 안으로 안 내려가서 옷 노드는 `pub_game.tscn` 에 저장되지 않는다 — 실행 때 `NpcIdle._ready` 가 입힌다.
  - `NpcIdle.spawn` 은 캐릭터를 홀더에 넣은 **뒤에** 장면에 붙인다(반대면 `_ready` 가 일찍 끝나 T 자세·옷 없음).
- **Tripo 캐릭터(8091f9c)**: 조각 9개 `tripo_part_0~8`, 셔츠 색 칠하기 없음. 자리 구분은 이름표·매트·HUD. 새 GLB·텍스처는 에디터가 다시 훑기 전까지 "invalid UID" 경고가 난다(실행 지장 없음).
- **시험 주의**: 사용자가 게임을 띄워 두면 포트 7000 이 잡혀 `test_prototype`(개발자 시작)이 멈춘다. 그 게임을 끄지 말고 포트를 바꾼 사본으로 돌린다.
- 남은 판단: 창밖을 셰이더 밤거리로 둘지 원화 이미지로 바꿀지, 앉은 몸 한계 55도가 손맛에 맞는지, 바텐더·손님 옷 색.

---

# 최신 인수인계 — 아수라장 다트 머신 · 인원수 좌석 · 오락실 기계 조작 (2026-11-07)

- 상세: `작업기록/2026-11-07_로비배경_인원좌석_다트머신_오락실기계.md`. 결정: `docs/DECISIONS.md` 2026-11-07.
- **과녁 모양은 `game/board/board_chaos.gd` 한 곳에서 계산한다.** 그림(`BoardView.show_chaos`, `DartMachine.show_chaos`)과 방장 점수(`MatchCards.landing_points`)가 같은 `BoardChaos.pose/locate/score` 를 쓴다. 회전·분리·셔터 숫자를 다른 곳에 다시 적지 말 것.
- **과녁 노드 경로가 바뀌었다**: 숫자·칸은 `Board/Face/Spin/SectorGroup0~4` 아래에 있다(불·뒤판은 `Spin` 바로 아래). 이름으로 찾을 때는 `find_child(..., true, false)` 로 재귀 검색.
- 꽂힌 다트는 `BoardView.pin()` 으로 조각에 붙고 `clear_pins()` 로 지운다(`GameView._clear_darts`). 셔터에 맞은 다트는 셔터 앞면(`BoardChaos.SHUTTER_FRONT`)에 박힌다.
- **카드 번호**: `board_spin`·`board_split` 은 `CardCatalog` 맨 뒤다. 새 카드도 맨 뒤에 붙일 것(손패를 종류 번호로 보낸다). `cover`(9번)는 이름만 "셔터".
- F6 카드 라운드 시연(`round_rules.gd`)은 spin/split 을 읽기만 하고 그림이 없다 → 시연에서는 효과 없는 카드다.
- **다트 홀이 1.4m 깊어졌다**(`TableView.DART_HALL` z −12.5). 머신 충돌 상자는 과녁 면 −0.12m ~ 뒷벽. 배치 상수를 바꾸면 방을 다시 만들어야 하는데, `art/pub/pub_builder.gd` 를 통째로 돌리면 다른 작업자가 바꾼 `chr_*.tscn`(7cd1130)까지 덮는다 — `pub_game.tscn` 만 다시 만드는 쪽을 쓸 것.
- **빈자리 숨기기**: `RoomState.shown_seats()` → `TableView.show_seats()`. `Seat` 로 시작하는 노드는 정적 묶기(`StaticBatch.NO_BATCH_PREFIXES`)에서 빠진다 — 새 자리 소품도 `Seat…_n` 이름을 쓰면 같이 숨는다.
- **오락실 인형뽑기 조종**: 방장 `GameView._physics_process` 가 `lounge.steer_machine()` 을 먼저 부르고, true 면 그 사람의 `move`·`jump` 를 0 으로 바꿔 시뮬레이션한다. 새 "몸 대신 무언가를 조종하는" 기능은 같은 자리에 붙일 것. 조종 중 `LoungeWorld.focus()` 는 언제나 인형뽑기를 돌려준다.
- 가챠 캡슐은 굴러 나오는 동안 `locked` + `dropping` 이다(`_capsule_in` 이 건너뜀). 농구 보정은 `ArcadeRules.assist_throw`, 림 튕김은 `ball_moved` 가 true 를 돌려주면 `LoungeWorld` 가 공을 `projectile.rim_at` 에 둔다.
- 새 스크립트 3개의 `.uid` 는 열린 에디터 때문에 `--import` 대신 `ResourceUID` 로 직접 만들었다(내용 형식 같음). 에디터가 다시 훑으면 그대로 읽는다.
- 남은 판단: 집게 속도·조종 시간·농구 보정 세기·회전 속도·분리 주기(모두 시작값), 요청서의 GLB 교체·홀 새 치수·소품 7종, 가챠 받침대를 요청서 좌표로 옮길지(펍 NPC 식탁 충돌과 공용).

---

# 최신 인수인계 — 리깅 캐릭터(v18) 게임 적용 (2026-11-06)

- 상세: `작업기록/2026-11-06_리깅캐릭터_게임적용.md`. 다시 만드는 법은 `art/README.md` "리깅 캐릭터 다시 만들기".
- `PlayerView._rig` 는 이제 `CharacterMotion` 이다. 겉면(`holding_cards`, `pointing`, `cheering`, `drinking`, `animate`, `play_throw`)은 같다.
- **`Model/Body/...` 경로는 없어졌다.** 카드 부채는 `rig.attach_cards(fan)`, 찾을 때는 `find_child("LeftHandCards", true, false)`.
- 에디터에서 볼 때는 `art/characters/rigged/player_character.tscn` 을 연다. 게임도 이 씬을 쓴다(`chr_*.tscn` 은 펍 쇼케이스·NPC 용).
- 캐릭터 정면은 `-Z` 다(예전 `+Z`). `PlayerLook.character()` 를 새로 쓰는 곳은 돌리는 방향에 주의한다.
- 모디파이어로 얹은 팔·머리는 `get_bone_global_pose` 로 안 읽힌다. `BoneAttachment3D`(`hand_L`, `hand_R`, `head`)로 읽는다.
- `CharacterRig` 는 펍 NPC 용으로 남았다. `drink_curve` 와 `HIP_HEIGHT` 는 플레이어 쪽도 아직 쓴다.
- `character_assets/` 는 GLB 를 다시 만드는 데 필요한 파일만 git 에 있다. 전체를 `git add` 하면 700MB 가 올라가니 조심한다.
- 남은 판단: 펍 NPC·1인칭 손 교체, 키 1.85m 와 판정 높이 1.75m 차이, 달리기 클립.

---

# 최신 인수인계 — 몸으로 다트 막기 F5 이식 (2026-11-02)

- 상세: `작업기록/2026-11-02_몸으로_막기_F5이식.md`.
- **다트가 이제 사람 몸에 맞는다.** `GameView.solve_dart` 가 벽보다 몸을 먼저 본다. 몸 크기·캡슐 계산은 `game/dart/body_hit.gd` **한 곳**이고 F6 `card_round/rules/dart_solver.gd` 도 이걸 쓴다 — 숫자를 두 군데 두지 말 것.
- **몸막 구역 안에 선 사람만 막는다**(`GameView._dart_bodies`). 던지는 칸에는 여럿이 몰려 서기 때문에 거기까지 세면 서로 끊임없이 막혀 경기가 안 된다 — 네트워크 시험이 잡아낸 것이니 되돌리지 말 것.
- 결과에 `victim`(맞은 사람 peer ID, 0 = 안 맞음)이 생겼다. `MatchState.last_hit` 에 그대로 실려 모든 화면이 본다(새 RPC 없음). 머리 위 별은 각 화면이 그 값을 보고 띄운다(`GameView._show_body_hit`).
- **몸막 구역** `TableView.BLOCK_ZONE`(투척선 0.9~1.6m 앞): 레인 옆벽이 이만큼 끊겨 있다. 숫자를 바꾸려면 **다트가 그 자리에서 지나는 높이를 다시 재야 한다** — 몸 캡슐 윗끝 1.75m, 판정 반지름 0.3m. 더 앞으로 옮기면 서서는 못 막는다(중력 보정 때문에 다트가 앞으로 갈수록 빠르게 높아진다). 바꾼 뒤 `art/pub/pub_builder.gd` 재실행 필수.
- 못 움직이는 판정은 `GameView._frozen` 한 곳에서 본다(소품 스턴 `LoungeWorld.is_stunned` + 몸막 스턴 `_stun_until`). 새 스턴을 넣으면 여기 합칠 것.
- 방해 성공 보상은 `MatchCards.disrupt` → `RoundRules.disrupt`. 경기는 `reward_mode = SCORE` 고정이다(카드 보상은 손패 7칸 구조상 F6 전용).
- 남은 판단: 던진 사람 벌(F6 `turn_effects.penalize`)을 넣을지, 35%·3초·+15점이 적당한지, 맞은 사람이 소품을 떨어뜨릴지.

---

# 최신 인수인계 — 손 카드 밝기 · 포인터 · 과녁 거리 7.2m · 펍 NPC (2026-11-02)

- 상세: `작업기록/2026-11-02_손카드밝기_커서_과녁거리_NPC.md`.
- **투척선과 과녁 사이가 7.2m 가 됐다**(사용자 "두 배는 늘리자"). `THROW_LINE_Z` 는 −3.6 그대로고 **다트 홀을 과녁 쪽으로 3.6m 늘렸다**: `DART_HALL` 깊이 **11.1m**, `BOARD_CENTER.z` **−10.8**. 투척선을 라운지 쪽으로 밀면 던질 칸이 사라지고 F6 방해 구역과 겹쳐서 이렇게 했다.
  - 과녁 벽에 붙어 있던 것만 따라갔다(큰 통 둘·작은 통 하나·연습 과녁). 사람이 서는 곳·봇 길·규칙·라운지·테이블·자리·바는 그대로다.
  - 천장 보 자리는 이제 `game_room_builder.ceiling_beams()` 한 곳에서 나온다 — **오락실(`arcade_room._ceiling_neon`)도 이 함수를 쓴다.** 숫자를 다시 적지 말 것.
  - **다트가 지나는 길(레인) 위에는 펜던트를 달지 않는다.** 홀 조명을 더 넣을 일이 있으면 옆벽 벽등(`PubParts.sconce`)으로 넣는다.
  - (2026-12-12 저녁) 다트 머신 앞 사람 전용 벽(`MachineClimbGuard`)은 받침 앞면보다 `TableView.MACHINE_KEEP_OUT`(0.5m) 앞까지 덮는다. 받침에 딱 붙이면 바로 앞 점프가 받침 위에 선 것처럼 보인다. 더 내밀면 레인을 막는다.
  - (2026-12-14) 라운지 뒷벽 두 창 사이 칸은 라운지 점수판 자리다 — 벽등 · 액자 · 선반을 그 칸 앞에 달지 말 것(벽 칸 나누기는 이 점수판을 모른다). `tests/test_game_look.gd` 가 벽등을 본다.
  - (2026-12-12) 펍 조명은 세 층 규칙이다 — `art/pub/room/room_lights.gd` 맨 위 주석. 홀 줄 등은 `ROW_LIGHT`, 벽등은 `WALL_LIGHT` 한 값만 쓰고, 앉는 곳마다 등 하나. 아무 데나 등을 하나 더 달지 말 것.
  - (2026-12-12) 정전 카드는 방의 빛을 직접 끈다(`game/table/pub_light_rig.gd`). 새 빛 · 빛나는 재질은 저절로 따라 꺼진다. 꺼지면 안 되는 재질은 `KEEP` 에 이름을 넣는다. 새 화면 셰이더가 정전 때 꺼져야 하면 `uniform float power` 를 두면 된다.
  - 로비 배경(`lobby/lobby_backdrop.gd`)은 이 방을 그대로 띄운다. 과녁을 또 옮기면 시야각이 따라 좁혀진다(`_framed_fov`) — 구도 기준은 `FRAME_DISTANCE`·`FRAME_FOV`.
  - **F6 카드 라운드 시연은 제 좌표(`flow/throw_zone.gd`, 옛 맵 숫자)를 쓰므로 거리가 9.85m 가 됐다.** 점수·시험은 그대로지만 몸으로 막는 간격은 다시 재야 한다.
- 배치 상수를 바꿨으므로 `art/pub/pub_builder.gd` 를 돌려 방을 재생성했다.
- 카드 재질에 **조명 없는 짝**이 생겼다(`CardView.material_for(texture, lit)`). 1인칭 부채만 `lit = false` 다 — 새 부채를 만들 때 이 값을 잊지 말 것.
- 펍 손님 NPC 는 `chr_guest_a~d.tscn`(생성물) + `art/pub/game_room_builder.gd` `_guests()` + `art/pub/npc_idle.gd`(제자리 동작). 캐릭터 씬은 정적 메시 묶기에서 빠지므로 실행 중 움직여도 된다.
- 남은 판단: 7.2m 에 맞춰 마우스 감도·`BOARD_SCALE`·봇 `AIM_SPREAD` 를 손볼지(사람만 어려워졌다 — 과녁 각지름 23° → 11.9°), NPC 반응·오락실 손님을 넣을지, 포인터 연타 고침이 도형의 의도와 맞는지.

---

# 최신 인수인계 — 음성 채팅 · Tab 플레이어 목록 · 싱글 봇 (2026-11-01)

- 상세: [2026-11-01_음성채팅_Tab목록_싱글봇.md](2026-11-01_음성채팅_Tab목록_싱글봇.md).
- `VoiceChat` 은 `NetworkSession` 이 `_ready` 에서 만든다(`session.voice`). `class_name` 이 없으니 쓰는 파일에서 `const VoiceChat = preload("res://network/voice_chat.gd")`.
- 보내기 `_voice_up`(any_peer, unreliable_ordered, 채널 3) → 방장 `_relay` → `_voice_down`(authority). 방장 검사: 같은 방 사람·봇 아님·묶음 ≤ 1280 B·초당 양(`_within_budget`). 새 음성 기능도 이 길을 지나게 한다.
- 마이크는 `project.godot` `[audio] driver/enable_input=true` 가 있어야 열린다. headless 실행은 마이크가 없으니 `VoiceChat.feed(frames, rate)` 로 소리를 넣어 시험한다.
- 머리 옆 스피커: `PlayerView.set_speaking(level)`(음수 = 숨김). `GameView._process` 가 `voice.is_speaking/level` 로 매 프레임 부른다.
- Tab 순서: `GameView._unhandled_input` 에서 감정표현 다음 `player_list.handle`. 무효 대상 고르기 조건은 `LoungeHUD.tab_picks_target()`(LoungeHUD 가 먼저 받는다).
- 봇 어울리기 `BotSocial` 은 싱글(solo) 방장에서만 만든다. 차례 아닌 봇을 `GameView._drive_bot` 이 먼저 `bot_social.drive()` 에 맡긴다. 레인 벽 끝 돌아가기는 `BotDriver._around_lane`.
- 개인 설정 `[voice]` 칸: enabled·mode·key·gain·sensitivity·volume·input/output 장치·people(표시 이름 → [볼륨, 음소거]).

---

# 최신 인수인계 — 카드 섞기 복원 · 방 넓히기 v4 · 네온 오락실 (2026-10-31 늦은 밤)

- 상세: [2026-10-31_카드섞기복원_방넓히기_네온오락실.md](2026-10-31_카드섞기복원_방넓히기_네온오락실.md) · 도면 6장: `docs/MAP_PLAN_2026-10-31.md`.
- 덱 연출 `game/table/deck_show.gd` 는 `GameView._apply_state` 에서 `sync(state)` 로만 움직인다(스냅샷 CARDS 진입 + 키 `match_id:round`). 화면 없는 실행(서버·헤드리스 시험)에는 노드가 없다. 섞기 속도는 `ShuffleMotions` 의 host 메타 `shuffle_speed`(F6 시연은 메타가 없어 1배).
- 매트 카드 숨기기/보이기: `SeatCards.hold(seat, 칸들)` · `release(seat, 칸)` · `release_all()`. 손님 화면 확인: `tests/run_deck_show_remote.py`(`network_probe.gd` 상태에 `deck_show`, 명령 `shot`).
- 방 크기 상수는 `TableView`(`DART_HALL`·`LOUNGE`·`CEILING_HEIGHT`) — 바꾸면 `pub_builder.gd` 를 다시 돌린다. 새 장식 충돌 `BAR_FRIDGE_AT`/`BAR_FRIDGE_SIZE`(바 끝 냉장고).
- 펍 생성물 묶음에 `Windows` 가 생겼다. 오락실은 `ARCADE_SKIP` 에 `Windows` 를 넣어 창 없는 방이 된다. 다트 홀 벽 선반·옷걸이 고리·뒤 구석 화분은 `PubOnly`.
- 오락실 그림 `game/lounge/arcade/arcade_room.gd`: 정적 메시는 `Static` 아래(화면 있을 때 `StaticBatch`), 움직이는 것(진짜 인형뽑기·가챠·농구·오락기 화면·직원)은 자기 아래. 간판은 `_neon_sign`(글자 크기 = 판 크기). `_bear(..., shared)` 의 shared 는 장식용만.
- 에셋 굽기: Cartoon City 는 zip 안의 zip. `v/city/Models/<분류>/*.glb` + `v/city/Textures/` 로 풀어야 한다(glb 가 `../../Textures` 를 본다). `--sheet --only=a,b,c`.

---

# 최신 인수인계 — 경기 UI · 감정표현 · 맵 도면 v3 (2026-10-31 저녁~밤)

- 상세: [2026-10-31_경기UI_감정표현_맵도면v3.md](2026-10-31_경기UI_감정표현_맵도면v3.md) · 도면·에셋 측정표: `docs/MAP_PLAN_2026-10-31.md`.
- F 키 순서(`GameView._unhandled_input`): 꺼내 든 카드가 있고 다트 턴이면 `LoungeHUD.use_lifted_card()` → 아니면 기계·건드리기·착석.
- 봇 손 부채·매트 카드·라운드 표시·감정은 모두 보이기만 하는 노드다(스냅샷의 hand/pending_slot/phase 를 읽음). 감정만 새 RPC 액션 `"emote"`(손님 → 방장)와 이벤트 `"emote"` 를 쓴다.
- 건드리기는 `lounge.request("touch", 번호)` → 방장 `_accept` → `lounge_fx` 이벤트의 `"wobble": 노드 이름`. 자리 목록은 `LoungeWorld.touch_spots()`.
- 에셋 메시는 `art/vendor/rg_poly/meshes/*.res`(원본 `.glb` 는 저장소 밖). 새 모델: `rg_poly_catalog.gd used()` 에 한 줄 → `rg_poly_baker.gd --bake --source=<푼 폴더>` → `game_room_builder.gd` 에서 `PubParts.asset()` → `pub_builder.gd`.
- 새 가구 충돌은 `TableView.decor_blocks()`. 자리 상수를 바꾸면 `pub_builder.gd` 다시 실행. 오락실과 겹치는 가구는 `PubOnly` 묶음(`LoungeWorld.ARCADE_SKIP`).
- 창 모드 시험: `render_match_ui.gd`(포트 17642) · `render_map_tour.gd`(포트 17652). 펍 가구를 보려면 `theme_id = 0`.

---

# 최신 인수인계 — 앉은 시점 · 엿보기 · 무효 한 장 · 마시기 · 유리 파편 (2026-10-31 오후)

- 상세: [2026-10-31_앉은시점_엿보기_마시기_유리파편.md](2026-10-31_앉은시점_엿보기_마시기_유리파편.md).
- 엿보기는 보이기만 하는 것이다: 손패는 원래 모든 스냅샷(`MatchPlayer.hand`)에 있고 `seat_lean` 도 원래 20Hz 로 간다. 규칙·RPC 는 그대로.
- 엿보기 판정은 자리 위치 기준(`SeatCards.peeked_seat`). 눈 위치로 재면 기울였을 때 옆 매트가 정면에 놓여 실패한다.
- 무효 한 장은 `MatchController._draw_card`·`_deal_single_nullify`. 경기마다 컨트롤러를 새로 만들므로 재경기 때 다시 한 장 들어간다. F6 `round_rules.gd` 는 그대로.
- 펍 매트의 크림색 가짜 카드를 `game_room_builder.gd` 에서 지우고 `pub_builder.gd` 로 `pub_game.tscn` 을 다시 만들었다(큰 diff 는 생성물).
- 창 모드 시험 `tests/render_seat_peek.gd` 는 포트 17641 · 화면 `.godot/seat_peek_render/`.

---

# 최신 인수인계 — 다트 턴 카드 사용 (2026-10-31)

- 규칙 연결은 `game/match/match_cards.gd` 한 곳. F6 시연과 함께 쓰는 `round_rules.gd`는 건드리지 않았고, 안쪽 클래스 `MatchRules`가 `valid_targets`만 "지금 던지는 사람"으로 바꾼다.
- 점수는 꽂힐 때 `MatchCards.landing_points`로 다시 센다(섞기·가림판 반영). 비행 중 궤적 카드는 `MatchController.redirect_flight` → `redirect` 게임 이벤트 → `DartView.redirect`로 모든 화면의 다트가 휜다.
- `MatchState.card_peer`(카드 턴 차례)와 방 설정 `RoomSettings.card_seconds`는 지웠다. `MatchConfig.card_seconds`는 개발자 F5 예시 경기용으로 남아 있다.
- 봇 카드: `MatchCards.tick_bots`(방장 매 프레임, 조준·비행 중). 확률 `BOT_USE_CHANCE`·시간 `BOT_THINK_SECONDS`는 시연값. 검사: `tests/test_bot_cards.gd`.
- 키 설정 파일에 예전 E가 저장돼 있으면 불러올 때 F로 바꾼다(`ui/player_preferences.gd`).
- 남이 카드를 꺼내 든 알림이 없어서 사람은 무효 ×0을 쓸 때를 알기 어렵다(봇은 상태를 보고 막는다) — 다음 작업 후보.

---

# 최신 인수인계 — 네온 오락실 · 깨지는 소품 · UI 개편 (2026-10-30 오후)

- 상세: [2026-10-30_오락실_깨지는소품_UI개편.md](2026-10-30_오락실_깨지는소품_UI개편.md).
- 소품 규칙·네트워크: `game/lounge/lounge_world.gd`(방장 판정, 10Hz 공개). 오락기 규칙은 `arcade/arcade_rules.gd`, 그림은 `arcade/arcade_room.gd` — 규칙과 그림을 섞지 말 것.
- 테마를 바꾸면 `TableView.rebuild_pub(skip, trim)` 으로 펍 그림을 다시 만든다(`StaticBatch` 가 메시를 합쳐서 그룹만 숨길 수 없다).
- 디자이너 파일 자리(있으면 자동 사용): `art/fonts/darty_*.ttf`, `art/ui/logo_darty.png`, `art/ui/icons/<이름>.png`, `art/audio/<이름>.ogg`, `art/props/<kind>.tscn`(재질 `M_Variant` = 변형 색), `art/arcade/carpet_blacklight.png`.
- 함정: 킬로그 칸 구분에 제어 글자(U+001F 등)를 쓰지 말 것 — Godot JSON 이 이스케이프하지 않아 네트워크 시험 파이썬이 상태를 못 읽는다. `MatchController.FEED_SEPARATOR`(탭)만 쓴다.
- 창 모드 시험(`render_*.gd`)은 assert 가 실패하면 창이 멈춰 있다 — 시간 제한을 두고 돌린다.

---

# 최신 작업 — F5 로비·라운지·게임 설정 (2026-10-30)

- 상태: 실제 저장소 반영 및 2/3/4인 전체 경기 검증 완료. 에디터와 스크립트 106개 로딩 PASS. 커밋·푸시 없음.
- F5는 로비 → 싱글/멀티 → 3D 대기실 → E 착석/Enter 참여 → 카드/다트 경기로 바뀌었다. 기본 예시 자동 실행을 끄고 `--developer --quick-test`로만 유지한다.
- 상세 변경·검증·미완성 범위: [2026-10-30_로비_라운지_게임설정_고도화.md](2026-10-30_로비_라운지_게임설정_고도화.md). 카드 사용도 F5 서버 경기에 연결했다. 아래 과거 기록의 “카드 사용 불가”는 현재에는 해당하지 않는다.
- 새 책임: `RoomSettings`, `FrontDoor`, `SettingsPanel`, `LoungeHUD`, `MatchCards`, `LoungeWorld`, `YouTubeBridge`. RPC는 기존 `/root/Main/NetworkSession`을 유지한다.
- 검증: 실제 다중 프로세스 기존 2종+새 라운지, 새 규칙/소품/HTTP, 기존 규칙/카드/투척/프로토타입, D3D12 화면 확인. Git 커밋·푸시는 수행하지 않는다.
- 운영 로그인/공개 방 목록·인터넷 중계, 외부 YouTube 실재생/다른 PC, F6 전체 보상·벌칙 연출의 F5 이식, 최종 아트·밸런스는 남아 있다. 자세한 한계는 상세 기록 참조.

---

아래는 당시 상태를 보존한 이전 작업 기록이다.

# 최신 인수인계 — 카드 라운드 시연 단독 장면 (2026-10-28)

- 상세 기록: `작업기록/2026-10-28_카드라운드_시연.md`. 흐름표·조작·시연값: `docs/CARD_ROUND_PROTOTYPE.md`. 결정: `docs/DECISIONS.md` 2026-10-28.
- `game/card_round/` 단독 장면(F6). **F5 경기·네트워크와 연결 안 함.** 규칙 계산은 노드 없는 `round_rules.gd`라 나중에 방장 쪽으로 옮길 수 있다.
- 바깥 변경: `art/characters/character_rig.gd`에 `holding_cards`(기본 꺼짐), `art/cards/*.webp` 밉맵, `darty_launch.cmd cards` + `실행_카드라운드.cmd`.
- 함정: 카드 재질에 발광을 넣으면 펍 글로우에 색이 바랜다. HUD는 앵커 프리셋 대신 고정 위치·`CenterContainer`. `CardFaces.bake`는 `CardView`를 만들기 전에. 펍 생성물의 `CardBack` 자리표시는 `add_child` 전에 지운다(`StaticBatch`가 합치기 전).
- 검증: test_card_round(`--play`) PASS, 기존 test_rules / test_throwing / test_game_flow / test_art_showcase / test_game_look / test_prototype PASS, D3D12 캡처 15장 확인. **사람의 직접 조작은 미검증.**

---

# 최신 인수인계 — F5 실제 경기에 카드 나눠 주기 (2026-10-28)

- 상세: `작업기록/2026-10-28_F5_카드_나눠주기.md`. 결정: `docs/DECISIONS.md` 2026-10-28 "F5 실제 경기에서도 …".
- 경기 단계가 **시작 → CARDS → AIMING**, 라운드가 넘어가면 **TABLE → CARDS → AIMING** 이 됐다(`MatchController._begin_cards`).
- `MatchPlayer.hand` 가 옛 `CardDefinition` 배열에서 **카드 종류 번호 배열**(`Array[int]`, `game/card_round/rules/card_catalog.gd` 기준)로 바뀌었다. 스냅샷 키는 그대로 `hand` 다.
- 카드 목록·그림·손 부채는 **카드 라운드 시연 것을 그대로 쓴다**(`card_catalog.gd`·`card_faces.gd`·`hand_fan.gd`). 카드 모양을 두 벌로 만들지 말 것.
- 1인칭 부채는 `GameView._prepare_hand_fan()` 이 카메라에 붙인다. 화면 없는 서버·검사(`--headless`)에서는 만들지 않는다.
- **아직 카드를 쓰지는 못한다.** 나눠 주기까지다.
- 검증: 헤드리스 7종 PASS(`test_prototype` 에 "다트 전에 모두 7장" 검사 추가), 실제 화면으로 손 부채·HUD 확인.

---

# 최신 인수인계 — 카드 라운드에 카드 턴 (2026-10-28)

- 상세: `작업기록/2026-10-28_카드턴_추가.md`. 결정: `docs/DECISIONS.md` 2026-10-28 "카드 라운드에 카드 턴을 둔다".
- 라운드 순서가 **카드 단계 → 카드 턴 → 다트**가 됐다(`card_round.gd` `_run`). 카드 턴은 자리 순서대로 한 명씩 **한 장 또는 패스**(사람 Enter, 봇 자동).
- **다트 중에는 카드를 못 쓴다**(`_dart_stage` 시작에서 `ctx.cards_open = false`).
- 누가 낼 수 있는지는 `card_actions.can_lift()` 한 곳이다: 자기 카드 턴이면 아무 카드, 남의 턴이면 **대응 카드(무효 ×0)만**. 이 예외는 ×0 카드와 1.2초 심리전을 살리려고 넣었다 — 팀 확정 필요.
- 봇 판단 기준이 `darts_phase` → `my_card_turn` 으로 바뀌었다(`bot_brain.decide`).
- `flow/seat_mover.gd` 의 던지는 자리를 `TableView.THROW_LINE_Z + 1.2` 로 바꿨다(옛 맵 좌표 −1.9가 박혀 있었다). 1.2m 는 막는 사람이 앞에 설 자리이고 보호 레인에 들어가지 않는다.
- 검증: `test_card_round.gd`(+`-- --play`) PASS — 새 검사 "카드 턴 단계가 돈다", "다트 중에는 카드를 낼 수 없다". 봇 4명 한 라운드 실행으로 단계 전환도 확인했다. 사람이 직접 낸 조작감은 미검증.

---

# 최신 인수인계 — 맵을 도면의 ㄱ자 방으로 (2026-10-28)

- 상세 기록: `작업기록/2026-10-28_도면_맵_재작성.md`. 결정: `docs/DECISIONS.md` 2026-10-28 "방을 도면의 ㄱ자로".
- 방이 **사각형 하나 → 사각형 둘의 합집합**이 됐다: `TableView.DART_HALL`(x −6~+6, z −7.5~0 · 과녁·투척선·럼주통)과 `TableView.LOUNGE`(x −8.4~+12.1, z 0~+7.5 · 바·플레이어 테이블·NPC 자리·당구대). 도면을 스툴 지름 0.6m 로 환산한 뒤, "좁다"는 피드백으로 **전체를 1.5배**로 넓혔다(가구 크기는 그대로).
- **과녁 앞은 가운데 복도만 막는다**(x ±`LANE_HALF` = ±1.2, 앞·양옆 세 면). 레인 바깥 양옆은 뚫려 있어 과녁 옆까지 걸어가 구경·방해할 수 있다. 그래서 `in_throw_zone` 은 "다트 홀 안 **그리고** 투척선 뒤"다.
- 없어진 상수: `ROOM_HALF`, `TABLE_RADIUS`(테이블이 네모 `TABLE_SIZE` 가 됨), `OBSTACLES`, `JUKEBOX_BOX`. 새 상수: `BARRELS`/`SMALL_BARRELS`, `NPC_TABLE_BOX`/`NPC_STOOLS`, `POOL_TABLE_BOX`, `FRONT_LIMIT_Z`, `BODY_MARGIN`.
- **이동 한계는 이제 `TableView.clamp_floor()`** 다. `clampf` 두 줄로는 ㄱ자를 가둘 수 없다. 자리 생성 위치·일어설 때 밀려나는 거리도 이 함수를 통과시킨다(2번 자리가 뒷벽에 붙어 있다).
- 과녁은 (0, 2.9, −7.2), 투척선 z = −4.05 → **투척 거리 3.15m**(원래 3.6m). 과녁 규격(2.5배·2.9m)은 팀 확정 대기라 그대로다.
- `art/pub/game_room_builder.gd`(김도형 담당 폴더)를 같이 고쳤다(사용자 승인). 배치 상수를 바꾸면 `art/pub/pub_builder.gd` 재실행 필수.
- **라운지에서는 못 던진다**: 방만 바꿔서는 부족했다(입구가 8m라 자리에서도 과녁이 보이고 맞았다). 그래서 투척을 다트 홀 안으로 제한했다 — `TableView.in_throw_zone()`, `MatchController.in_throw_zone`(GameView 가 주입하는 Callable, `check_seated` 와 같은 방식), 로컬 `throw_input.enabled` 잠금, HUD 안내.
- 그래서 **시험 시나리오가 바뀌었다**: `run_first_idea.py` 는 차례마다 테이블을 피해 옆길로 투척선까지 실제로 걸어가 던지고 돌아온다. 시험 집합 시간이 1초(`fast_match`)라 **라운드의 마지막 투척자만 지각**하며, 그 사람만 자동 착석 + 슬로우를 받는지 검사한다.
- 투척 거리가 2m로 짧아 **비행이 약 1초 → 0.3초**가 됐다. 고정 대기로 착탄을 기다리던 시험은 정산까지 끝나 버리므로 조건 대기로 바꿨고(`test_prototype`),
  `run_first_idea.py` 의 "비행 중 중복 요청" 검사는 명령 왕복(~0.2초)이 비행보다 길어 재현이 안 되므로 `test_prototype`(같은 프로세스)에 맡겼다.
- 검증: test_rules / test_throwing / test_game_look / test_prototype / test_game_flow / test_art_showcase / test_card_round PASS, run_multiplayer.py · run_first_idea.py 실제 다중 프로세스 10항목 PASS. 실제 화면으로 평면도·투척선 시야·라운지·자리 시야 확인.
- 미검증: 사람이 직접 걸어 본 동선, 다른 PC·LAN, 전용 서버 재내보내기. `output/game_look/` 의 팀 공유 그림은 아직 옛 방이다(`tests/render_game_look.gd` 재실행 필요).

---

# 최신 인수인계 — 봇이 투척선까지 걸어가 던진다 (2026-10-27)

- 상세 기록: `작업기록/2026-10-27_봇_투척선.md`. 결정: `docs/DECISIONS.md` 2026-10-27.
- 전까지 봇은 **앉은 채 조준 자세만** 하고 20초 뒤 0점이었다(`_accept_throw`가 봇 거부, `simulate`가 봇이면 즉시 반환, 그런데 `aiming`은 켜짐).
- 이제 봇은 자기 차례에 일어나 **투척선(`TableView.THROW_LINE_Z`) 바로 뒤 레인 한가운데**까지 걸어가 3발을 던지고 자리로 돌아가 앉는다. 걸어가는 동안에는 팔을 들지 않는다.
- 새 파일 `game/player/bot_driver.gd`: 상태 없는 계산만 한다(조향·조준 방향·조준점·충전). 호출은 `GameView._drive_bot`(방장 전용). 자리 `(0,0,5.5)`의 봇은 테이블에 정면으로 막히므로 `_steer`가 테이블을 비껴간다.
- `MatchController`: `_accept_throw` 뒷부분을 `_launch`로 분리하고 `bot_throw(aim, charge)`를 더했다. **사람 요청의 발신자 검증·봇 거부는 그대로다.** 봇 전용 RPC·가짜 피어는 없고 위치는 기존 이동 스냅샷으로 전달된다.
- 봇 난이도(`AIM_SPREAD` 0.4 / 충전 0.95~1.0 / `AIM_SECONDS` 1.2초)는 **시연값 — 팀 확정 필요**. z=-0.6 `StandMarker`는 여전히 의미 미정이고 이번에 쓰지 않았다.
- 검증: test_prototype PASS ×2(새 검사: 기립→투척선 도착→3발 투척→자리 복귀, 판정 원점이 투척선), test_rules / test_throwing / test_game_flow / test_art_showcase / test_game_look PASS. 실제 D3D12 화면으로 봇이 테이블을 돌아 선에 서서 던지고 돌아오는 것을 확인했다.
- 미검증: 사람의 직접 플레이, 다른 PC·LAN, 전용 서버 빌드 재내보내기. 봇이 넷 다 같은 자리에 서는 것(캐릭터끼리 충돌 없음)은 아직 정하지 않았다.

---

# 최신 인수인계 — 디자인 외형 F5 연결 · 팀 피드백 빌드 (2026-10-26 저녁)

- 상세 기록: `작업기록/2026-10-26_게임통합_디자인.md`. 결정: `docs/DECISIONS.md` 2026-10-26 "디자인 외형을 F5 실제 경기에 연결". 파일 지도: `art/README.md` 첫 표.
- F5에 펍 방(`art/pub/pub_game.tscn`, `table.tscn`의 자식 `Pub`)·다트판 그림(`BoardArt`)·자리 캐릭터 + 코드 몸짓(`PlayerLook`, `CharacterRig`)·자리 색 다트/손·칠판 점수·HUD 테마(`PubTheme`)가 들어갔다.
- **TableView는 이제 충돌 상자만 만든다**(메시 없음, 13개). 배치 상수를 바꾸면 `art/pub/pub_builder.gd`로 방을 다시 만들어야 한다 — 안 하면 시작 경고 + `test_game_look` 실패(`layout_signature`).
- 채점·이동 속도·충돌 캡슐·눈높이·네트워크 메시지는 그대로다. 몸짓은 각 화면에서 계산(동기화 안 함).
- 검증: test_rules / test_throwing / test_game_flow / test_prototype / test_art_showcase / test_game_look / render_first_idea / render_game_look / run_multiplayer.py / run_first_idea.py PASS. 사람의 직접 플레이·다른 PC·60fps 측정은 미검증.
- 팀 확인 대기: 테이블 지름 2.1m(기획 2.4m), 관전 구역, 스툴 장애물 3개 위치, 바닥 놋쇠 `StandMarker`(z=-0.6) 의미, 바텐더·주크박스 자리, 팀원 V08 블렌더 캐릭터 채택 여부.

---

# 최신 인수인계 — 테이블 집합·지각 슬로우·충전 취소·한글화 (2026-10-26)

- 상세 기록: `작업기록/2026-10-26_테이블집합_슬로우_한글화.md`. 결정: `docs/DECISIONS.md` 2026-10-26.
- F5 실제 경기: 라운드가 넘어갈 때 `MatchState.Phase.TABLE`(enum 맨 뒤 = 7) 10초. 못 앉은 사람은 자동 착석 + 다음 라운드 `speed_scale` 0.5. MatchController는 `check_seated`/`force_seat` Callable만 안다. 충전 중 오른쪽 버튼 = `charge_cancelled`.
- 쇼케이스(F6): 투척 시점 1인칭 시선·A/D·꾹 충전·오른쪽 취소, 착탄은 F5 `solve_dart`와 같은 식. 한국어 UI·3D 간판(`pub_builder.gd`로 재생성).
- 이 PC 설정(저장소 밖): `%APPDATA%\Godot\projects.cfg`에 `다트-` 추가, GitHub Desktop에 `darts_game` 추가. 다른 팀원 PC는 Godot에서 Import로 `다트-/project.godot`을 고른다.
- 한글은 Godot 기본 글꼴 + 시스템 대체 글꼴로 그린다. 배포 전 한글 글꼴 지정 필요. 사람의 직접 조작은 미검증.

---

# 최신 인수인계 — 아트 통합·카드 7장 규칙·협업 규칙 (2026-10-25)

- 상세 기록: `작업기록/2026-10-25_아트통합_카드규칙.md`. 협업 규칙: `docs/COLLABORATION.md`. 아트: `art/README.md`, `docs/ART_DIRECTION.md`.
- `art/`는 디자인 담당 폴더다. 실제 경기(F5)와 연결하지 않았고 지워도 F5·서버는 동작한다. `art/pub/pub.tscn`, `art/characters/chr_*.tscn`은 `art/pub/pub_builder.gd`로만 다시 만든다(같은 코드 → 같은 파일).
- 쇼케이스 점수는 팀 `BoardScorer`를 쓴다. 아트 다트판은 실제 규격(0.17m, 높이 1.73m), 실제 경기 과녁은 2.5배·높이 2.9m — 바꿔 끼우기 전에 팀 결정.
- 카드: `CardHandRules`(7장 채우기, 안 쓰면 0장, 연산/다트/과녁/물리). 흐름도 시연에 사용·방해(`jam_<번호>`)·합동 라운드(`JOINT_ROUND`) 추가, 교환 단계 제거. 실제 MatchController 연결·효과 수치는 미구현.
- 검증: test_rules / test_throwing / test_prototype / test_game_flow(+render) / test_art_showcase(+render) / run_first_idea.py PASS. 네트워크 코드 미변경으로 run_multiplayer·전용 서버·백엔드 시험은 재실행 안 함. 사람의 직접 조작·다른 PC 실행은 미검증.
- 저장소 최상위 `*.cmd`는 ASCII·CRLF다. 한글을 넣지 않는다.

---

# 최신 인수인계 — 게임 진행 청사진 (2026-10-16)

- 사용자 요청: 첨부 흐름도의 단순한 내용만 큰 틀로 구현하고 상세 구현은 팀원이 진행한다.
- `game/flow_preview/flow_preview.tscn`을 열고 F6으로 실행한다. 기존 F5 3D 경기와 별개인 버튼 시연이다. 가상 참가자를 실제 네트워크 클라이언트로 해석하지 않는다.
- `game_flow.gd`는 UI 독립 단계·반복 모델, `flow_preview.gd`는 표시/설정/버튼이다. 방 입장부터 카드 사용/미사용, 매 차례 3발, 페이크/취소, 전원 테이블 복귀, 카드 정비·선택적 2장→1장 교환, 목표 점수 차이 순위까지 연결했다.
- 이동/복귀/카드 효과/방해/투척 물리는 단계 표시와 점수 입력으로 대체한다. 시작 3장·중간 1장, 고정 순서, 교환 각자 1회, 2라운드, 공동 순위는 모두 임시값이다. 이전 카드 구현을 활성화하지 않았다.
- 팀원 분담과 실제 MatchController/NetworkSession/Game/카드/백엔드 연결 위치는 `docs/GAME_FLOW_BLUEPRINT.md`를 읽는다. 실제 경기 권한·네트워크·백엔드 정책 변경은 이번에 하지 않았다.
- `tests/test_game_flow.gd`: 실제 2·3·4인 진행 모델 완주, 카드 양쪽 분기, 취소 발수 유지, 중복/잘못된 점수 거부, 교환 횟수/수량, 빈 손패, 목표 차이 공동 순위와 초기화 PASS. 시연 씬 headless 실행 PASS.
- `-- --render` 실행: 실제 D3D12 시작/4인 조준/결과, 960×540 창 렌더 PASS. `.godot/flow_preview_render/` 이미지를 직접 열어 확인하고 설정 제목 줄바꿈을 보정했다. 화면은 OS 창 크기 보정으로 큰 창의 실제 캡처가 1875×1055다.
- 기존 `tests/test_rules.gd` PASS. Windows 인증서 저장소 읽기와 import의 작업 영역 밖 에디터 설정 저장 오류는 기존 환경 로그다. 사람 수동 조작, LAN/인터넷, 실제 경기와 이 청사진의 통합은 미검증이다.
- 기존 `tests/run_first_idea.py` 전체 PASS: 실제 2·3·4인 이동/착석/입력 소유권/5라운드·각 15발·750점/동일 착탄과 점수/중복·잘못된 요청 거부/재경기/실제 20초 시간 초과/사람 3명의 봇 교체. 로그 `.godot/prototype_tests/1792112100698013800/`. Git diff 자체 검토와 diff --check 완료. 네트워크 코드를 수정하지 않아 별도의 로비/전용 서버/계정 전체 시험은 재실행하지 않았다.
- 기존 실행 파일은 다시 내보내지 않았다. 현재 씬을 Godot 에디터에서 실행한다.

---

# 이전 인수인계 — 로컬 개발 로그인·프로필·전적 (2026-10-16)

## 현재 구현과 실행

- 사용자 확인: 아직 Steam App ID가 없어 로컬 개발 로그인부터 연결했다. Steam 인증을 구현/검증한 것으로 취급하지 않는다.
- docs/BACKEND_DEV.md를 읽는다. backend/run_local.ps1의 api → server → player를 별도 PowerShell 창에서 실행한다. API/서버 키 파일은 최초 실행 시 backend/data/server_key.txt에 생성하고 콘솔에 출력하지 않는다. Python 3.10+ 필요, pip 의존성 없음. 실행 스크립트는 문법 검사만 수행했고 사람의 직접 실행은 미검증이다.
- API는 127.0.0.1:8080의 개발 전용 HTTP/SQLite 서비스다. --dev와 DART_SERVER_KEY(ASCII 32자 이상)가 없으면 시작하지 않는다. DB/키는 backend/data/, 결과 대기 파일은 output/builds/server/data/results/이며 Git 제외다. backend/*는 모든 export preset에서 제외했다.
- Main --backend-url 지정 시 자식 BackendConnection을 생성한다. 로그인/프로필, 서버 토큰 검증, 정상 완주 결과 디스크 대기/전송을 담당하며 게임 물리·점수는 기존 MatchController가 소유한다. API 미지정이면 기존 익명/봇 모드를 유지한다. 계정 모드에서는 전용 서버에 참가한다.
- NetworkSession은 토큰 검증 응답의 계정 ID·이름을 실제 RPC 발신자에 묶는다. 계정 ID 매핑은 서버 전용이고 공개 스냅샷에 키/토큰을 넣지 않는다. 같은 계정 중복 입장은 거부한다. 비밀번호는 salt+PBKDF2-SHA256, 토큰은 SHA256 해시/24시간 만료로 저장한다.
- 전적 정책: 현재 5라운드·턴당 3발의 정상 완주/사람 경기만 집계한다. 중도 이탈/봇/다른 규칙은 제외한다. 최고 점수 공동 승리다. 미구현 목표 점수 근접 모드의 출시 규칙을 확정한 것은 아니다.
- 결과 ID는 경기/재경기마다 새 무작위 128bit다. 파일을 먼저 기록하고 저장 ACK 후 삭제한다. API 장애는 5초 재시도, 서버 재시작 후도 복구한다. 백엔드는 같은 ID·같은 결과를 1회만 반영하며 내용 충돌은 409다. Godot JSON 재로드의 정수→실수 차이를 정규화했다.

## 실제 확인

- tests/test_backend.py: 실제 HTTP/SQLite 로그인 재사용/비밀번호/토큰 해시·만료/서버 권한/점수 경계/동시 중복·충돌·롤백 PASS (.godot/backend_unit.log).
- tests/run_backend_game.py: 내보낸 서버+2개 실제 클라이언트의 로그인→익명·동일 계정 거부→5라운드 각 15발/750점→API 중단→서버/API 재시작→대기 JSON 복구/삭제→동일 계정/중복 없는 전적→Godot 프로필 갱신 PASS. 최종: .godot/backend_tests/1792079791521200600/.
- 기존 실제 2·3·4인 로비/연결·로딩 장벽 PASS: .godot/network_tests/1792079489041638500/. 기본 EXE/콘솔/D3D12 플레이어 시작과 명시적 로그 PASS: .godot/startup_tests/1792079973260617600/.
- tests/render_accounts.gd: 실제 로그인 UI·마스킹/비밀번호 삭제·프로필, 1920×1080와 960×540 PASS. .godot/accounts_render/01_account_profile.png, 02_account_small.png를 열어 확인했다. 작은 창 포트 입력 최소 폭 160 보정.
- GDScript parse/runtime 오류 없음, Git diff self-review·diff --check 완료. 인증서/셰이더 캐시/editor_settings 저장 환경 오류는 남는다. API 장애 시험의 HTTP 0 재시도 로그는 의도한 실패다.

## 이후 범위

- Steam 티켓/보유권 검증, 외부 HTTPS·운영 DB·서버 배정/다중 방·부하 시험은 아직 없다. 현재 계정 API는 localhost 전용이며 개발 계정을 Steam 계정으로 간주하지 않는다.
- 사람이 직접 실행 스크립트/마우스로 조작한 수동 시험, 다른 PC/LAN/외부 인터넷은 미검증이다.
- 기존 기본 파일 로그 비활성화 설정을 유지한다. 새로운 데이터·키를 Git에 추가하거나 이전 인증서/엔진 로그 오류를 게임 코드 오류로 혼동하지 않는다. Git 반영은 사용자의 후속 요청에 따라 dev_1에서 진행한다.

---

아래는 이전 작업 기록이다. 계정/DB/저장 관련 상태는 위 최신 인수인계를 우선한다.

# 최신 수정 — Windows 기본 실행 접근 위반 (2026-10-16)

- 사용자 화면의 메모리 접근 위반과 같은 0xC0000005를 재현했다. 기본 user 로그 파일 열기 실패 뒤 Godot 4.6.3의 RotatedFileLogger가 null FileAccess를 사용한다. 게임 코드 진입 전 문제다. 이전 --log-file 시험으로는 기본 실행을 검증할 수 없었다.
- project.godot에서 자동 파일 로그(기본/PC)를 끄고 콘솔 출력을 유지했다. 서버·플레이어·검증 빌드를 같은 output/builds/ 경로로 다시 내보냈다. AGENTS.md 및 게임/네트워크 코드는 이번 수정에서 바꾸지 않았다.
- 서버 EXE와 console EXE 기본 실행, 실제 D3D12 플레이어 기본 실행, 쓰기 가능한 --log-file 저장 PASS: .godot/startup_tests/1792078467088929800/. 회귀 실행기: tests/check_export_startup.py.
- tests/run_dedicated.py는 이제 서버에 --log-file/--headless를 추가하지 않는다. 콘솔 출력을 server.log에 수집한다. 실제 2인 5라운드·각 15발/750점·재경기·이전·재사용 PASS: .godot/dedicated_tests/1792078394644677000/. 실제 4인 접속/권한/참가 거부/이탈/재접속 PASS: .godot/dedicated_tests/1792078398802200100/.
- GDScript parse/runtime 오류 없음. Git diff self-review 및 diff --check 완료. Windows 인증서와 셰이더 캐시 저장 환경 오류는 남는다. 셰이더 캐시 오류는 정확히 _save_to_cache(shader_rd.cpp) 출처만 환경 항목으로 따로 보고한다.
- 파일 로그가 필요하면 docs/DEDICATED_SERVER.md의 쓰기 가능한 경로 예제를 따른다. --log-file로 쓰기 불가능한 경로를 강제할 때의 엔진 자체 버그는 고치지 않았다.
- 사람이 직접 Explorer에서 더블클릭하는 조작, 다른 PC/LAN/외부 인터넷은 미검증이다. 동일 기본 인자의 별도 프로세스 실행은 검증했다. 다음 Steam/DB 구현은 이 문제 해결 후 별도 단계다.

---

아래는 이전 기록이다. 자동 파일 로그와 기본 실행 검증은 위 최신 수정 내용을 우선한다.

# 최신 인수인계 — 전용 서버 첫 번째 목표 (2026-10-16)

## 구현과 실행

- Godot 루트는 `다트-/`다. 기존 AGENTS.md는 수정하지 않았다. 현재 서버 실행 방법은 `docs/DEDICATED_SERVER.md`를 읽는다.
- `output/builds/server/DartPartyServer.console.exe` 실행, 플레이어는 `output/builds/client/DartParty.exe` 실행 후 서버 IP·UDP 7000으로 **방 참가**. EXE와 같은 이름의 PCK를 함께 둔다.
- `dedicated_server` feature 또는 `-- --server`로 Main이 서버를 부팅한다. 서버는 선수/HUD를 생성하지 않는다. 서버 빌드는 자동 headless다. 소스에서 실행할 때는 `--headless`도 전달한다.
- `NetworkSession.is_host()`는 서버 ID 1 권한, `is_room_host()`는 `RoomState.host_peer_id`와 일치하는 선수 방장 권한이다. 처음 접속한 사람이 방장이고 이탈하면 남은 첫 사람으로 이전한다.
- 서버는 기존 Game/MatchController로 물리·자유 이동·투척·채점·턴을 소유한다. 시작/로비/재경기 요청도 실제 RPC 발신자로 검증한다. 로딩 장벽에 서버 자신을 포함하지 않는다. 전원 이탈하면 빈 로비로 돌아간다.
- 모든 메시지는 서버를 통하므로 SceneMultiplayer.server_relay=false다. 참가자끼리의 직접 RPC나 자동 peer 목록을 사용하지 않고 RoomState 스냅샷을 사용한다. 다중 이탈은 ENet poll 이후 방 상태를 한 번 갱신한다.
- Windows Client/Server는 Release, Windows Verification은 별도 Debug preset이다. 검증 preset만 verification feature로 network_probe.tscn에서 시작한다. 배포본에서는 tests/를 제외한다. export template의 CLI script/Scene override는 지원되지 않으므로 사용하지 않는다.
- tests/network_peer.gd는 에디터 CLI 래퍼다. 실제 공통 검증 로직은 tests/network_probe.gd로 이동했다. tests/run_dedicated.py는 내보낸 실행 파일만 사용하며 --players, --lifecycle-only로 범위를 좁힐 수 있다.

## 실제 검증 결과

- 최종 내보낸 서버 + 실제 2·3·4개 클라이언트: 자기 턴 이동, 턴당 3발, 5라운드 각자 15발·750점·동일 착탄, 비방장 RPC 거부, 재경기, 방장 이전, 전원 이탈·재접속 PASS. 4인 최대 인원·중도 접속 거부 PASS.
- 최종 로그: `.godot/dedicated_tests/1792077521511862500/`. 중간 실행의 닫힌 ENet 채널 오류는 수정 전 로그다. 현재 결과는 이 최종 폴더 기준이다.
- 4인 동시 이탈·재접속 3회 연속 PASS: `.godot/dedicated_lifecycle_stress_final.log`. 고정 0.4초 대기 대신 실제 정지 명령 처리와 전원 위치 수렴을 기다린다.
- 기존 로비 회귀 PASS: `.godot/network_tests/1792077542322216400/`. 기존 실제 2·3·4인 게임 완주 PASS: `.godot/prototype_tests/1792077017663105500/`.
- 규칙·투척·개발 모드 통합·실제 D3D12 1920×1080 렌더링 PASS. `.godot/dedicated_{rules,throwing,prototype,render}.log`. 렌더 이미지를 직접 열어 확인했다. 플레이어 Release 시작과 잘못된 포트의 종료 코드 1도 확인했다.
- GDScript parse/runtime 오류 없음. Git diff self-review와 diff --check 완료. Windows 인증서 저장소 및 에디터 설정 저장 권한 환경 오류는 남는다. 기본 user 로그 경로에서는 저장 오류/엔진 크래시가 발생한 적이 있어 검증 명령에는 작업 영역 안의 --log-file 절대 경로를 지정한다.

## 다음 작업과 범위

- 다른 PC LAN·외부 인터넷·사람의 수동 조작감은 미검증이다. 이번 결과는 로컬 loopback의 실제 별도 프로세스 자동 검증이다.
- Steam 인증·초대·중계·서버 검색, 프로필 API/DB, 다중 방 할당·자동 확장은 아직 구현하지 않았다. 지금은 서버 프로세스 1개 = 방 1개다.
- 빌드는 output/builds/에서 관리하며 Git 제외다. 기존 output/ PDF는 유지했다. 이 작업에서 commit/push하지 않았다.

---

아래는 이전 작업 기록이다. 서버 권한/실행 방식은 위 최신 인수인계를 우선한다.

# 작업 인계 — 이동·착석 DART PARTY

## 최신 변경: 자유 이동 투척·턴당 3발

- 공용 투척 카메라와 THROW_ORIGIN을 제거했다. 자기 턴에도 카메라는 캐릭터의 눈 위치와 마우스 방향을 따르며 WASD/점프/숙이기로 이동한다. 선택적으로 앉으면 기존대로 일어서야 걷는다.
- 방장은 요청 발신자의 실제 캐릭터 눈 위치에서 비행을 계산한다. solve_throw는 aim, charge, sender를 전달하며 Game.solve_dart의 선택적 세 번째 인자는 peer_id다.
- MatchConfig/default_match는 턴당 3발이다. 수락 시 한 발 차감, 착탄 후 발수/20초 제한이 남으면 같은 턴의 AIMING으로 복귀한다. 모두 소모/시간 초과 후에만 정산하고 다음 사람으로 간다. HUD에 남은 발수를 표시한다.
- 실제 2·3·4인 5라운드 각 15발·750점·전원 적중 데이터 일치·중복 거부·재경기 PASS. 로그: .godot/prototype_tests/1792054521183994000/.
- 실제 로비/연결 회귀 PASS: .godot/network_tests/1792054553960218800/.
- free_move_parse.log, free_move_throwing.log, free_move_rules.log, free_move_prototype.log, free_move_render.log PASS. 통합 시험은 원격 캐릭터 발사 원점, 3발 연속·남은 발수·마감 시한 경쟁을 검사한다. 실제 렌더 시험은 자기 차례 WASD 이동 후 카메라가 눈 위치를 따라가는지 확인했다. 저장 이미지도 열어 확인했다.
- Git diff self-review와 diff --check 완료. GDScript parse/runtime 오류 없음. 인증서 저장소 오류는 남아 있다. 사람의 수동 플레이와 LAN/외부 인터넷은 미검증이다.

## 최우선 규칙 정정: 착석과 투척은 독립

- 사용자 확인: 자신의 차례라면 서 있든 앉아 있든 던질 수 있다. 아래 과거 기록의 "E 착석 후 투척" 조건은 폐기한다.
- Game의 투척 입력·카메라 및 HUD 게이지에서 seated 조건을 제거했다. MatchController의 seat_check와 착석 검증도 제거했다.
- 실제 시작 위치에서 서 있는 PLAYER가 E 입력 없이 충전 게이지·손 다트를 표시하고, 마우스 누름/해제로 발사·50점 적중하는 렌더 시험 PASS. 이미지: .godot/prototype_render/00_standing_charged.png, 00_standing_flight.png.
- 서 있는 참가자와 앉은 참가자를 섞은 실제 2·3·4인 5라운드·동일 채점·권한·중복·재경기·20초 무입력·봇 교체 PASS. 로그: .godot/prototype_tests/1792054211065023100/.
- standing_parse.log, standing_throwing.log, standing_rules.log, standing_render.log에서 parse·투척·규칙·실제 화면 확인 PASS. 인증서 저장소 오류는 남아 있다. 수동 플레이·LAN/외부 인터넷은 미검증이다.
- standing_prototype.log 통합 시험 및 실제 2·3·4인 로비/연결 회귀 PASS: .godot/network_tests/1792054262795045400/. Git diff self-review와 diff --check 완료.

## 최신 확인: 다트 발사 가시성

- 기존 마우스 충전·해제와 50점 채점 경로는 동작했지만, 카메라 원점의 6mm 축만 정면으로 보이고 손/다트가 숨겨져 발사 여부를 알기 어려웠다.
- `dart.tscn`의 Visual 아래에 축·팁·주황색 꼬리 날개를 묶었다. `DartView.fly`에 선택적 release_offset 인자를 추가했다. 판정 루트는 유지하며 외형만 손에서 출발해 착탄점에 합류한다.
- Game은 투척 가능할 때 Hand를 표시하고 발사 후 숨긴다. 손 위치는 (0.2, -0.14, -0.55)다.
- HUD에 착석 필요·다른 사람 차례·마우스 복귀·충전·발사 상태를 구분해 표시하고 조준점을 화면 중앙에 맞췄다.
- 실제 Godot 4.6.3 D3D12 렌더링: 누르기/0.8초 충전/놓기 → 비행 → 50점 적중 PASS. 다트를 숨긴 동일 프레임 비교에서 비행 다트 영역의 354픽셀 차이를 확인했다. 손에 든 다트와 발사 다트의 저장 화면도 열어 확인했다.
- 검증: dart_visual_parse.log, dart_visual_throwing.log, dart_visual_rules.log, dart_visual_render.log PASS. 실제 2·3·4인 5라운드·동일 적중/점수·권한·재경기·20초·봇 교체 PASS: .godot/prototype_tests/1792053811401013800/.
- Git diff self-review 및 diff --check 완료. 최종 GDScript parse/runtime 오류 없음. 인증서 저장소 오류는 남아 있다. 물리 마우스를 사람이 조작하는 수동 플레이와 LAN/외부 접속은 미검증이다.
- 기존 실행 인스턴스는 종료하고 F5로 다시 실행해야 새 외형/Scene을 확실히 적용할 수 있다.

## 최신 수정: 발사 입력 복구와 1920×1080

- 규칙 파일은 프로젝트 루트 `AGENTS.md` 하나만 유지한다. 상위 폴더의 안내용 `AGENTS.md`는 사용자의 요청으로 삭제했다.
- 수정 전 재현: 창 포커스 이탈로 마우스가 해제된 뒤 클릭으로 복귀되지 않아 투척 입력이 비활성화된 채 유지됐다. 기존 렌더 시험은 마우스 모드를 직접 설정해 이 경로를 건너뛰었다.
- 수정: 게임 화면 첫 클릭은 마우스만 다시 잡는다. 다음 누름/놓기가 충전/발사다. captured 상태의 왼쪽 버튼은 `_input`에서 한 번 처리하고 GUI 전파를 종료한다. 결과 화면과 마우스 해제 상태의 UI 버튼은 기존 동작을 유지한다.
- 화면: `project.godot`의 viewport·기본 창 크기 1920×1080, `canvas_items`/`keep`. 렌더 시험에서만 전체 화면으로 전환해 Windows의 창 테두리 보정 없이 실제 1920×1080 이미지도 확인한다.
- 실제 검증: `dart_fix_parse.log`, `dart_fix_throwing.log`, `dart_fix_rules.log`에서 parse/투척/규칙 PASS. `dart_fix_render.log`에서 창 전환·클릭 복귀·중앙 GUI 차단·충전·비행·50점 적중·1920×1080·960×540·메뉴 PASS.
- 실제 2·3·4인 5라운드·이동·착석·동일 채점·권한·재경기, 20초 시간 초과와 실제 참가자의 봇 교체 PASS. 로그: `.godot/prototype_tests/1792050125194293800/`.
- `dart_fix_prototype.log`: 실제 시작 Scene, 정지 봇·공유 월드·개발자 키·이동 물리·착석·적중/실패·시한 경쟁·중복·순위·메뉴 통합 시험 PASS. Git diff self-review와 diff --check 완료.
- 최종 GDScript runtime 오류는 발견되지 않았다. Windows root certificate store 읽기 오류는 남아 있다. LAN/외부 인터넷과 사람의 직접 조작감 평가는 이번에도 수행하지 않았다.
- 이번 변경은 `game/game.gd`, `game/throwing/dart_throw_controller.gd`, `project.godot`, 렌더 회귀 시험, README와 작업 기록에 한정했다. 아래는 이전 구현의 인수인계 기록이다.

## 현재 목적과 구현

사용자의 붙여넣은 요구 전체(2~4인 이동·착석·충전 투척·5라운드 + 개발자 봇 모드)를 기존 프로젝트에 구현했다.
실행 엔진은 Godot 4.6.3.stable.official.7d41c59c4, Forward Plus/D3D12, Jolt를 유지한다.
프로젝트 루트는 `다트-/`다. 별도 프로젝트·Autoload·외부 에셋·가짜 봇 클라이언트는 만들지 않았다.

- Main.developer_mode 기본 true: 개발 빌드 F5에서 호스트 + 봇 3명 자동 입장. `-- --normal` 또는 Inspector false로 일반 로비.
- 네모난 방, 원형 테이블, 4개 색 자리, 고정 벽 과녁, 캐릭터 기본 도형과 방향 표시.
- WASD/마우스/Space/Ctrl, 자기 자리 1m 이내 E 착석/일어서기, 투척 시 카메라만 공용 투척 원점으로 변경.
- 방장이 실제 발신자 입력으로 CharacterBody3D 이동·물리를 계산, 20Hz 상태 공유. 위치 예측/보간은 없음.
- 제한 구역은 이동 충돌 레이어 4, 환경은 1, 캐릭터는 2. 캐릭터끼리 밀지 않으며 다트 레이는 레이어 1만 검사.
- 최대 충전 0.8초, 속도/중력/비행 제한 Resource. 방장이 포물선 환경 레이와 과녁 평면 교차를 확정.
- 5라운드·턴당 1발·즉시 20초, 미착석/만료/타인 차례 거부, 비행 중 중복/개발자 종료 방지.
- 점수·공동 순위·재경기·참가자 이탈·호스트 종료 처리.
- 봇 3명은 자기 자리에 정지하고 과녁 방향을 유지한다. 대기실 실제 참가자는 봇을 대체한다.
- 같은 World3D의 SubViewport/Camera3D, 자기 몸 레이어 제외, F1/F2 시야 조작, F3/F4 기존 턴 처리 경로.
- 과녁/투척 시점 중심 높이 2.9m, 테이블은 투척 시점 뒤에 둬 평지 점프 머리(약 2.66m)로 과녁 전체를 가리지 못하게 했다.
- 기존 카드/얼굴 방해/변형 과녁 파일은 현재 경기 경로에서 사용하지 않는다.

## 실제 검증

다음은 실제 Godot 실행 결과이며 봇 관찰을 네트워크 검증으로 간주하지 않는다.

1. Headless editor import 및 실제 시작 씬: 변경 스크립트의 parse 오류 없음.
2. `tests/run_multiplayer.py`: 실제 2·3·4개 ENet 프로세스, 인원/시작 권한/로딩 장벽/재입장/이탈/호스트 종료 통과.
   5번째와 경기 중 신규 접속은 구체적인 이유 문자열까지 확인.
   로그: `.godot/network_tests/1792043043149199500/`.
3. `tests/run_first_idea.py`: 실제 2·3·4개 ENet 프로세스가 각자 입력으로 이동·점프·숙이기, 자기 캐릭터 소유권, 착석을 검증.
   5라운드 각자 5발(중앙 불) 완주, 전원의 적중 데이터/점수 일치, 중복 투척 1회 득점, 타인/오래된 경기 요청 거부, 재경기 통과.
   실제 20초 미착석 시간 초과 → 0점/다음 턴, 실제 3클라이언트가 로비 봇 3명 대체 통과.
   로그: `.godot/prototype_tests/1792043197016279800/`.
4. 서버 없는 포트로 실제 접속: 실패/시간 초과 안내와 시작 화면 유지 확인.
   로그: `.godot/connection_failure/1792043246487344200/`.
5. `tests/test_rules.gd`: 표준 싱글/더블/트리플/불, 링의 정확한 경계·양옆, 각도 양옆, 비유한 값, 상태 스냅샷과 기본 수치 통과.
   float32의 정확한 링 경계가 틀리던 기존 비교를 정규화 1e-7 허용 오차로 수정했다.
6. `tests/test_throwing.gd`: 실제 Dart Scene 비행/정지/제거, 운동식, 충전 포화, 마우스 해제·중복 해제·포커스/비활성 취소 통과.
7. `tests/test_prototype.gd`: 실제 F5 자동 입장, 정지 봇, 월드 공유/시각 레이어, F1~F4, 실제 봇 20초 시간 초과,
   바닥/벽/제한 구역, 멀리서 착석 거부, 바닥/벽/최대 비행시간 실패, 캐릭터 다트 비차단, 마감 시한 경쟁,
   마지막 순서/종료 후 이탈, 중복/비행 잠금, 공동 순위, 시작 화면 복귀 통과.
8. `tests/render_first_idea.gd`: AMD Radeon D3D12 실제 렌더링에서 Input 이벤트 WASD/Space/Ctrl/마우스 회전,
   F1/F2/F4/E, 최대 충전 후 버튼 해제, 화면상 비행, 50점 적중, 결과, 960×600 레이아웃, 일반 메뉴 통과.
   같은 봇 카메라의 이미지가 사람 서기/숙이기에 따라 달라지는지 비교했다.
   실제 저장 이미지를 열어 HUD/봇 시야/결과를 확인하고 화면 밖 안내와 겹친 결과 버튼을 수정했다.
   이미지: `.godot/prototype_render/01_f5_room.png` ~ `13_normal_menu.png`.
9. Git diff self-review 및 diff --check 수행.

마지막 과녁 높이 조정 후에는 렌더링, 개발자/물리 통합 시험과 실제 4인 5라운드를 다시 실행했다.
세부 로그: `.godot/prototype_final_import.log`, `prototype_rules.log`, `prototype_throwing.log`, `prototype_unit.log`, `prototype_render.log`, `prototype_final_four/1792043357788534700/`.

## 환경 로그와 검증 한계

GDScript parse/runtime 오류는 최종 실행에서 발견되지 않았다.
엔진 환경 로그에는 Windows root certificate store 읽기 실패가 남는다.
실제 D3D12 렌더링에는 shader_rd.cpp의 셰이더 캐시 저장 실패가 남는다. import에는 작업 영역 밖 editor_settings 저장 실패가 기록될 수 있다.
이들을 게임 스크립트 오류로 분류하지 않았으며 제거했다고 보고하지 않는다.

실제 LAN 다른 PC, 외부 인터넷, 지연/손실 주입, 사람이 직접 평가한 조작감/산만함은 검증하지 않았다.
봇 3명은 별도 네트워크 클라이언트가 아니다. 실제 4인 자동 검증은 서로 다른 ENet 프로세스의 loopback 시험이다.

## 사람이 확인할 재현 순서

- 혼자: project.godot 열기 → Main Developer Mode true → F5 → 자기 색 자리 근처 E → 0.8초 충전 후 놓기.
- 방해/시야: F2로 관찰할 봇 선택 → F4로 그 봇 차례 → E로 일어나 봇 앞/주변을 WASD/Space/Ctrl로 움직임 → 보조 시야와 조작감 확인.
- 4인 창: Developer Mode false → 실행 인스턴스 4개 → 한 창 방 생성 → 나머지는 127.0.0.1:7000 참가 → 전원 준비 → 방장 시작.
- 직접 복귀: 자리에서 멀리 이동 → 자기 턴에도 자동 이동하지 않는지 → 20초까지 앉지 않으면 0점인지 → 다시 돌아와 E 착석.
- LAN: 두 PC 같은 프로젝트/엔진에서 일반 모드 실행 → 방장 내부 IP와 UDP 포트로 참가 → 독립 키 입력·턴·점수 비교.
- 봇 교체: 개발 모드 F5 → Esc → 대기실/봇 교체 → 다른 일반 창에서 참가 → 봇 감소·4인 유지 확인.
- 재경기/이탈: 종료까지 플레이 → 공동 순위 확인 → 방장 재경기 → 모든 점수/다트 초기화 → 클라이언트 종료/호스트 종료 확인.

## 이어서 수정할 때

- 사용자 요청 이전의 작업 트리에 이미 미커밋 수정이 있었다. 루트 AGENTS.md나 기존 파일 삭제를 이번 작업의 변경으로 오인해 복구하지 않는다.
- NetworkSession의 지속 RPC 수명과 실제 발신자 검증을 유지한다.
- 활성 경기의 규칙은 README와 현재 MatchController 기준이다. 역사적 first_idea_plan의 카드·4라운드·2발·12초를 복원하지 않는다.
- 개발자 시험과 렌더 시험은 기본 포트 7000을 함께 사용하므로 동시에 실행하지 않는다.
- 현재 상수/설정 및 구조 변경 이유는 docs/ARCHITECTURE.md, docs/DECISIONS.md에 반영했다.
