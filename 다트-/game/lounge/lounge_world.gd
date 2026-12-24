extends Node3D
## 방 안의 모니터·주크박스·소품·오락실 기계. 입력의 거리/소유권/쿨다운/적중은 방장이 확정한다.
##
## [소품 물리 — 2026-10-30]
## 모든 소품은 던질 수 있다(우클릭 꾹 = 힘 모으기 · 짧게 = 살짝 놓기). 방장이 포물선 + 광선 검사로 한 걸음씩 옮긴다.
## 병·큐대는 깨진다: 세게 부딪힘(BREAK_SPEED) · 높은 곳에서 떨어짐(BREAK_FALL) · 멀리 날아감(BREAK_DISTANCE) · 파워 카드.
## 깨진 소품은 RESPAWN 초 뒤 제자리에 새것으로 돌아온다. 공·농구공·인형·캡슐은 튕긴다.
## 맞은 사람은 잠깐 스턴 + 밀려나고(knockback), 들고 있던 소품을 떨어뜨린다(갱비스트식 몸싸움).
##
## [네온 오락실 — 테마 1]
## 펍의 바·NPC 자리·당구대·럼주통 그림을 빼고 오락실 물건을 세운다(arcade/arcade_room.gd).
## 인형뽑기·가챠·농구 오락기 규칙은 arcade/arcade_rules.gd. 뽑은 인형·캡슐·농구공은 모두 소품이다.
##
## [도면 v3 — 2026-10-31 밤, 에셋 소품]
## 맥주잔(mug): 바 위 컵받침에 놓인 나무 잔(RG Poly). 병처럼 한 모금 마신다. 세게 던지면 깨지지 않고 "쏟아진다"
##   (맥주 웅덩이 + 툭 소리) → 빈 잔은 치워지고 RESPAWN 초 뒤 새로 채운 잔이 바 컵받침에 다시 놓인다.
## 건드리기(touch): 바 종 · 럼주통 · 생맥주 통 · 연습 과녁 · 축음기에 다가가 상호작용 키(F) → 소리 + 그 물건이 흔들린다.
##   모든 화면에서 같은 소리·흔들림(방장이 fx 이벤트로 알린다). 점수·규칙에는 영향이 없는 "만지는 재미"용이다.
const Kit = preload("res://art/mesh_kit.gd")
## 둥근 점토 느낌 모델 도구(물레 깎기·단면 밀기) — 주크박스·모니터를 깎는다(2026-11-08).
const RoundKit = preload("res://art/pub/round_kit.gd")
const HostMonitor = preload("res://art/pub/host_monitor.gd")
const Preferences = preload("res://ui/player_preferences.gd")
const Bridge = preload("res://game/lounge/youtube_bridge.gd")
const Rules = preload("res://game/lounge/arcade/arcade_rules.gd")
## 방 물건 소리(건드리기 · 깨짐 · 맞음)와 기계 버튼 딸깍의 기본 크기(dB). 크기는 각자의 "물건 소리"(설정 소리 탭)로 조절한다.
## 2026-12-14 사용자 "공간 소리를 없애고 소품 소리만" → 방장 설정 object_volume 을 지웠다. 예전 기본값 0.6(-4.4dB)을 여기 더해 두어 들리는 크기는 같다.
const PROP_SOUND_DB: float = -6.4
const CLICK_SOUND_DB: float = -16.4
const ArcadeRoom = preload("res://game/lounge/arcade/arcade_room.gd")
const Looks = preload("res://game/lounge/prop_looks.gd")
const BurstFx = preload("res://art/fx/burst_fx.gd")
const Sfx = preload("res://art/audio/sfx.gd")
const MONITOR := Vector3(-4.35, 1.35, 2.0)
## 2026-11-08 사용자 지적 "주크박스랑 화분이랑 겹친다": 예전 (7.8, 0, 1.1)은 다트 홀 입구 모서리 화분과 몸통이 겹쳤다 →
## 요청서 3.3 표 자리(8.5, 0, 0.6) 근처 오른쪽 앞벽에 붙였다. 펍 생성기(art/pub/room/room_kit.gd JUKEBOX_X)가 이 벽 칸을 비워 둔다.
## 충돌 상자는 TableView.decor_blocks() 의 JUKEBOX_AT·JUKEBOX_SIZE(2026-11-08 — 예전에는 충돌이 없어 사람이 통과했다).
const JUKEBOX := TableView.JUKEBOX_AT
const REACH: float = 2.2
## 꾸미기 방 문 가운데 손잡이 높이. 2026-11-16: 문이 뒷벽(z 8.85)에서 방 안으로 튀어나온 꾸미기 방 상자 앞면으로 옮겨 왔다
## (TableView.FITTING_ROOM_BOX 앞면 z 7.55 · 가운데 x 8.4 — 상자를 옮기면 이 값도 같이 옮긴다).
const WARDROBE_DOOR := Vector3(8.4, 1.15, 7.52)
## 주크박스 볼륨 버튼 한 번에 오르는 양(0 → 25 → 50 → 75 → 100 → 0%).
const VOLUME_STEP: float = 0.25
const GRAVITY: float = 9.8
## 깨짐 기준(병·큐대). 숫자는 "세게 던지면 벽에서 깨지고, 서서 툭 놓으면 안 깨지는" 정도로 맞춘 임시값.
const BREAK_SPEED: float = 8.0
const BREAK_HIT_SPEED: float = 7.0
const BREAK_FALL: float = 1.7
const BREAK_DISTANCE: float = 5.0
const RESPAWN: float = 6.0
const CAPSULE_BURST: float = 4.0
## 마시기 몸짓(2026-10-31 사용자 요청 — 예전엔 킬로그만 뜨고 아무 동작이 없었다).
## 한 모금 = DRINK_SECONDS 동안 병을 입으로 올려(HOLD → MOUTH) 병목이 얼굴 쪽으로 DRINK_TIP 만큼 기울었다가 내려온다.
## 박자는 CharacterRig.drink_curve 하나로 맞춘다(팔·고개·1인칭 카메라·병이 같이 움직인다). 마시기 쿨다운(1.5초)보다 짧아야 한다.
const MugMotion = preload("res://art/characters/mug_motion.gd")
const PropGrip = preload("res://art/characters/character_prop_grip.gd")
const DRINK_SECONDS: float = 1.3
## 든 소품 자리(눈 기준, 몸 방향): 평소 = 오른손 앞 아래, 마실 때 = 입 앞.
const HOLD_OFFSET := Vector3(0.3, -0.25, -0.55)
const MOUTH_OFFSET := Vector3(0.05, -0.1, -0.27)
## 내 화면(1인칭)에서 마실 때 병 자리. 남이 보는 입 앞(MOUTH_OFFSET)을 그대로 쓰면 카메라에 너무 붙어
## 병이 화면 오른쪽 아래를 다 가렸다(2026-10-31 화면 확인) → 조금 더 앞·아래·오른쪽에서 병목만 화면에 들어오게 한다.
const FIRST_PERSON_MOUTH := Vector3(0.12, -0.17, -0.42)
## 병을 기울이는 최대 각도(라디안, 약 110도 — 병 바닥이 하늘로). +X 축으로 돌리면 병목이 얼굴(+Z) 쪽으로 온다.
const DRINK_TIP: float = 1.9
## ── 손에 쥐는 자리(2026-11-29 사용자 요청 ⑤ "병이나 오브젝트 상호작용 시 손으로 잡는 효과 — 지금은 캐릭터 앞에 떠 있어 보임") ──
## 예전: 맥주잔만 오른손이 손잡이를 잡았고, 나머지(병·공·큐대·인형·캡슐)는 눈앞 한 점(HOLD_OFFSET)에 떠 있었다.
##   손은 제 몸짓대로 따로 움직여서 "물건이 몸 앞에 둥둥 떠 있는" 것처럼 보였다.
## 이제: 소품을 "오른손이 들고 다니는 자리"에 두고 오른손을 그 소품의 집는 점까지 뻗게 한다
##   (맥주잔 방식 그대로 — art/characters/character_prop_grip.gd 가 팔을 IK 로 뻗고 손가락을 오므린다).
##   grasp = 소품 자기 좌표에서 손(엄지·검지 사이)이 집는 점 · hand = 그 점이 오는 자리(몸 기준 m: x 오른쪽 · y 눈높이에서 · z 앞이 −)
##   tilt = 들고 있을 때 기울기(라디안, 몸 기준 X 앞뒤 · Y 돌림 · Z 좌우) · wide = 큰 쥐기(공·인형 — 손가락을 덜 오므린다)
##   weight = 무게감(0 가벼움 ~ 1 무거움). 가벼우면 손을 따라 통통 튀고, 무거우면 느리게 따라오며 덜 흔들린다(_hold_frame 의 용수철).
## 1인칭(내 화면)에서는 내 몸이 안 보이므로 1인칭 손(art/characters/first_person_hand_view.gd)이 같은 표의 grasp·tilt·wide 로 쥔다.
## 숫자는 2026-11-29 3인칭·1인칭 사진으로 맞춘 값(소품 크기: 병 0.37m 높이·몸통 반지름 0.07 · 공 반지름 0.06 · 농구공 0.12 · 큐대 1.42m).
const HOLDS := {
	# 맥주잔: 3인칭은 예전 길(MugMotion — 탁자에 내려놓기까지)을 그대로 쓰고, 이 줄은 1인칭 손만 쓴다. grasp = 손잡이(PropGrip.HANDLE).
	"mug": {"grasp": Vector3(0.108, 0.016, 0), "hand": Vector3(0.15, -0.39, -0.38), "tilt": Vector3.ZERO, "wide": false, "weight": 0.5},
	# fp = 1인칭에서 집는 점 자리(카메라 기준, 없으면 first_person_hand_view.prop_carry). 병은 목을 쥐어 몸통이 손 아래로 길게 내려오므로 더 높게.
	"bottle": {"grasp": Vector3(0, 0.13, 0), "hand": Vector3(0.17, -0.45, -0.33), "tilt": Vector3(-0.1, 0, -0.06), "wide": false, "weight": 0.6, "fp": Vector3(0.2, -0.1, -0.46)},
	"ball": {"grasp": Vector3(0.04, 0, 0), "hand": Vector3(0.18, -0.46, -0.33), "tilt": Vector3.ZERO, "wide": true, "weight": 0.5},
	"cue": {"grasp": Vector3(0, -0.3, 0), "hand": Vector3(0.2, -0.52, -0.27), "tilt": Vector3(-0.3, 0, -0.14), "wide": false, "weight": 0.9},
	"hoop_ball": {"grasp": Vector3(0.08, 0, 0), "hand": Vector3(0.2, -0.47, -0.36), "tilt": Vector3.ZERO, "wide": true, "weight": 0.8},
	"plush": {"grasp": Vector3(0.08, 0.06, 0), "hand": Vector3(0.18, -0.45, -0.34), "tilt": Vector3(0, -0.6, 0), "wide": true, "weight": 0.1},
	"capsule": {"grasp": Vector3(0.045, 0, 0), "hand": Vector3(0.18, -0.45, -0.33), "tilt": Vector3.ZERO, "wide": true, "weight": 0.2},
	# 음식(요청 ③). 햄버거·파이는 옆을 쥐고, 핫도그는 가운데를 집어 앞을 보게, 도넛은 고리를 세워 집는다.
	"burger": {"grasp": Vector3(0.06, 0.0, 0), "hand": Vector3(0.18, -0.45, -0.34), "tilt": Vector3.ZERO, "wide": true, "weight": 0.3},
	"fries": {"grasp": Vector3(0.05, -0.02, 0), "hand": Vector3(0.18, -0.45, -0.33), "tilt": Vector3(0, -0.3, 0), "wide": true, "weight": 0.2},
	"hotdog": {"grasp": Vector3(0.03, 0.0, 0), "hand": Vector3(0.17, -0.45, -0.34), "tilt": Vector3(0, 0.15, 0), "wide": false, "weight": 0.2},
	"donut": {"grasp": Vector3(0.055, 0.0, 0), "hand": Vector3(0.17, -0.44, -0.33), "tilt": Vector3(1.35, 0, 0), "wide": false, "weight": 0.1},
	"pie": {"grasp": Vector3(0.085, 0.0, 0), "hand": Vector3(0.19, -0.46, -0.36), "tilt": Vector3(0.2, 0, 0), "wide": true, "weight": 0.35},
	"slushie": {"grasp": Vector3(0.045, 0.0, 0), "hand": Vector3(0.17, -0.45, -0.33), "tilt": Vector3.ZERO, "wide": true, "weight": 0.35},
}
## 집어 드는 순간(초): 처음 GRAB_REACH 비율 동안 손만 소품 쪽으로 뻗고(소품은 제자리), 그 뒤 소품이 손과 함께
## 들고 다니는 자리로 작은 포물선(GRAB_ARC m)을 그리며 올라온다. 예전엔 F 를 누르는 순간 소품이 눈앞으로 순간이동했다.
const GRAB_SECONDS: float = 0.3
const GRAB_REACH: float = 0.4
const GRAB_ARC: float = 0.07
## 손 용수철이 뒤처질 수 있는 최대 거리(m) — 순간이동·빠른 회전 때 소품이 팔에서 떨어져 보이지 않게.
const SWAY_LIMIT: float = 0.07
## 튕김 계수(1 = 그대로 튕김). 없는 종류는 튕기지 않고 바로 멈춘다.
const BOUNCE := {"ball": 0.62, "hoop_ball": 0.66, "capsule": 0.45, "plush": 0.25}
## 누운 소품의 바닥 높이(병·큐대는 떨어지면 눕는다).
const LYING_REST := {"bottle": 0.07, "cue": 0.02}
## 마실 수 있는 소품(한 모금 · 마시는 몸짓 · 취기). 맥주잔은 2026-10-31 밤에 더했다.
const DRINKS: Array[String] = ["bottle", "mug"]
## 세게 부딪히면 깨지거나(병·큐대) 쏟아지는(맥주잔) 소품.
const FRAGILE: Array[String] = ["bottle", "cue", "mug"]
## 건드리면 흔들리는 시간(초)과 흔들림 크기(라디안).
const WOBBLE_SECONDS: float = 0.7
const WOBBLE_ANGLE: float = 0.12
## 오락실 테마에서 펍 그림에서 빼는 묶음(같은 자리에 기계를 세운다).
## Windows(2026-10-31 늦은 밤): 오락실은 창 없는 방 — 창을 빼고 그 벽에 네온 간판을 단다(간판이 창에 겹쳐 잘리던 문제).
## Guests(2026-11-08): 펍 손님은 NPC 테이블 의자·바 스툴에 앉아 있어서, 그 가구가 빠지는 오락실에서는 허공에 앉게 된다 → 같이 뺀다.
## Outside(2026-11-16): 창 밖 3D 거리·밤하늘(art/pub/street_outside.gd) — 창 없는 오락실에서는 안 보이니 통째로 뺀다.
const ARCADE_SKIP: Array[String] = ["Bar", "NpcCorner", "PoolTable", "Barrels", "PubOnly", "Windows", "Outside"]
## 오락실 테마에서 바꾸는 펍 재질 색(재질 이름 → 색). 2026-11-08 라운드하우스 펍 재질(art/pub/room/room_kit.gd)도 포함:
## 누빔 가죽 → 자두색, 코브 → 어두운 보라, 숨은 빛 띠 → 시안(요청서 2장 "시안·마젠타는 얇은 테두리에만").
## 라운드하우스 GLB 가구(안락의자 LeatherTeal · 탁자 WoodWalnut/WoodPanel · 축음기 WoodDark …)도 같은 이름이라 같은 색을 받는다.
const ARCADE_PALETTE := {"PlasterCream": "1d1838", "ForestPanel": "151233", "InsetGreen": "120f2a", "WoodWalnut": "2a2148", "WoodDark": "151126",
	"FloorOak": "1a1530", "TableFelt": "2a1f5c", "LeatherTeal": "382743", "WoodPanel": "2a2148", "CeilingPlaster": "141226", "CovePlaster": "231d40",
	"RugTeal": "1d1838", "CoveGlow": "3be5db"}
## 스스로 빛나는 색도 같이 바꾸는 재질.
const ARCADE_GLOW := {"CovePlaster": "5a4aa8", "CoveGlow": "3be5db"}
## 라운드하우스 GLB 폴더(2026-11-08). 이 아래 모델의 메시는 면마다 재질이 붙어 있어 _recolor_surfaces 로 따로 칠한다.
const ROUNDHOUSE_DIR := "res://art/environments/roundhouse/"
## 소품 → 킬로그 아이콘.
## ── NPC 보복(2026-11-15) ── 바텐더·직원(NpcIdle)에게 던진 소품이 맞으면 화내고 되던진다.
## [2026-12-04 사용자 "돌아다니는 NPC 와 바 테이블 NPC 전부 지워 · 관련 코드·디자인 파일도 지워 가볍게"]
##   손님 NPC(돌아다니는 손님 game/lounge/npc_mischief.gd · 바 스툴 손님 · 구석 테이블 손님)를 모두 지웠다.
##   남은 NPC 는 카운터 뒤 바텐더(펍)·주스 가게 직원(오락실)뿐 → 달려가 때리는 싸대기·음식 뺏기·장난 던지기는 없앴다.
##   맞으면 늘 되던지고, 다트에 맞으면 "아야!" 말풍선과 화내기만 한다.
const NpcIdle = preload("res://art/pub/npc_idle.gd")
## [2026-12-04 사용자 "바텐더는 바 위 음료·음식이 사라질 때만 채우는 행동"] 바 위 소품(맥주잔·병·음식)이 자리를 비우면
## 방장이 채우기 번호(object.refill)를 붙이고, 모든 화면의 바텐더(art/pub/pub_service.gd)가 그 번호를 보고 같은 몸짓으로
## 꼭지·선반·전자레인지에서 새것을 꺼내 제자리에 놓는다. 방장 화면의 바텐더가 놓는 순간 refill_done → 소품이 제자리로 돌아온다.
## 서빙 노드는 이 묶음(group)으로 찾는다(pub_service.gd GROUP 과 같은 글자).
const BAR_SERVICE_GROUP := "bar_service"
## 바 밖에 놓인(던져서 떨어진 · 내려놓은) 소품을 바텐더가 새로 채우기까지 기다리는 초. 그 전에 다시 집으면 그대로 쓴다.
const REFILL_IDLE: float = 10.0
## 깨지거나 터진 바 소품: 깨진 뒤 이만큼 지나 채우러 간다(튀는 연출을 먼저 보이게).
const REFILL_BROKEN_DELAY: float = 1.0
## 바텐더가 못 놓았을 때(테마 전환 · 보복 중 끊김) 이 초가 지나면 방장이 그냥 제자리에 돌려놓는다.
const REFILL_FALLBACK: float = 18.0
## 바 위 소품을 살펴보는 간격(초). 매 물리 프레임 소품 전부를 볼 일이 아니다.
const REFILL_LOOK: float = 0.2
## 다트에 맞은 바텐더·직원의 말풍선.
const NPC_HIT_LINES: Array[String] = ["아야! 누가 쐈어!", "어이, 조심해!", "으악!"]
## NPC 몸 판정 캡슐 반지름(m). NPC 는 물리 몸이 없어(art/pub/npc_idle.gd — 충돌 없음) 방장이 선분-캡슐 거리로 잰다.
const NPC_RADIUS: float = 0.3
## 이보다 느리게 닿은 물건(발밑에 툭 놓기 · 맞아서 떨어뜨림)에는 화내지 않는다.
const NPC_ANGER_SPEED: float = 2.5
## 되던지는 수평 빠르기(m/s) — 피할 수 있을 만큼. 맞은 사람(옆 사람이어도)을 넘어뜨리는 세기.
const NPC_THROW_SPEED: float = 8.5
const NPC_HIT_PUSH: float = 3.2
const NPC_TITLES := {"Bartender": "바텐더", "JuiceVendor": "주스 가게 직원"}
## [2026-11-16 사용자 "NPC·바텐더가 던질 때 앞의 바 테이블에 막혀서 안 날아온다"]
## 예전 되던지기 = 손 위치에서 낮은 포물선 하나 → 손이 바 윗면(1.2m)보다 낮거나 바로 앞에 있으면 첫 걸음에 바에 걸렸다.
## 이제: ① 손을 머리 위 높이(NPC_RELEASE_*)까지 들어 올려 상대 쪽으로 조금 내민 곳에서 놓고
##       ② 낮은 포물선부터 높은 포물선(체공 NPC_ARC_MAX_FLIGHT 초)까지 NPC_ARC_TRIES 개를 미리 그려 보아
##          벽·바·테이블(충돌 층 1)에 안 걸리는 첫 포물선으로 던진다. 다 막히면 가장 높은 포물선.
## 바텐더·직원은 카운터 뒤에 있어 늘 되던진다.
const NPC_RELEASE_STAND: float = 1.85
const NPC_RELEASE_SEATED: float = 1.6
const NPC_RELEASE_REACH: float = 0.3
const NPC_ARC_TRIES: int = 9
const NPC_ARC_MAX_FLIGHT: float = 2.0
## 포물선 미리 그리기 간격(초) · 상대 몸에 이만큼 가까워지면 그 뒤는 안 본다(맞을 자리).
const NPC_ARC_STEP: float = 0.04
const NPC_ARC_ARRIVE: float = 0.6
var _npc_cache: Array[Node3D] = []
var _npc_cache_theme: int = -2
## 채우기 번호(바텐더가 채우러 가는 바 소품마다 하나씩 늘린다) · 소품 번호 → 채우기를 시작한 시각(방장만).
var _refill_ticket: int = 0
var _refill_started: Dictionary = {}
var _refill_looked: float = -1.0

const FEED_ICONS := {"bottle": "bottle", "mug": "bottle", "ball": "hoop", "cue": "cue", "hoop_ball": "hoop", "plush": "plush", "capsule": "capsule",
	"burger": "food", "fries": "food", "hotdog": "food", "donut": "food", "pie": "food", "slushie": "food"}
## ── 음식 던지기·화면 묻음(2026-11-29 사용자 요청 ③) ──
## 음식은 잡기·던지기가 다른 소품과 같다(F 잡기 · 우클릭 힘 모아 던지기). 다른 점:
##   - 사람에게 맞으면 그 사람 화면에 음식 종류별로 묻는다(ui/screen_splat.gd) — 방장이 "lounge_splat" 이벤트로 알린다.
##   - 맞거나 세게(FOOD_SPLAT_SPEED 이상) 바닥·벽에 떨어지면 철퍽 터져 없어지고 RESPAWN 초 뒤 제자리에 새것이 나온다.
##   - 가볍다: 맞은 사람 스턴은 FOOD_STUN 초로 짧다(웃기게 방해하는 정도 · 넘어뜨리지 않는다).
## 술·음료(병이 깨지거나 맥주잔이 쏟아짐)도 맞은 사람과 FOOD_SPLASH_REACH 안에 있던 사람 화면에 묻는다.
const FOOD: Array[String] = ["burger", "fries", "hotdog", "donut", "pie", "slushie"]
const FOOD_SPLAT_SPEED: float = 3.5
const FOOD_STUN: float = 0.55
const FOOD_SPLASH_REACH: float = 1.3
## 음식이 맞았을 때 킬로그 글.
const FOOD_FEED := {"burger": "햄버거 명중 · 케첩 범벅!", "fries": "감자튀김 세례!", "hotdog": "핫도그 명중 · 머스터드 범벅!",
	"donut": "도넛 철퍽!", "pie": "크림파이 정통으로!", "slushie": "슬러시 샤워!"}
## 음식이 터질 때 튀는 조각 색(BurstFx splash).
const FOOD_TINT := {"burger": Color("c62a1d"), "fries": Color("f1bf4d"), "hotdog": Color("f6c61f"), "donut": Color("ff7fbd"),
	"pie": Color("fff4e2"), "slushie": Color("ff4f8a")}

var game: GameView
var session: NetworkSession
var objects: Array[Dictionary] = []
var visuals: Array[Node3D] = []
var intoxication: Dictionary = {}
var stun_until: Dictionary = {}
## 장난 효과: peer → {이름: 끝나는 시각}. 이름 = bighead(왕머리) · ink(먹물) · blind(인형에 얼굴 가림).
var effects: Dictionary = {}
var _last_action: Dictionary = {}
## 스냅샷에서 빼는 항목: 소품을 만들 때 정해지고 그 뒤로 바뀌지 않는다(모든 화면이 _add_prop 으로 똑같이 만든다).
const FIXED_FIELDS: Array[String] = ["kind", "home", "theme", "slot", "locked"]
## 바뀐 게 없어도 이 간격으로는 한 번 보낸다(늦게 들어온 사람·놓친 꾸러미 보정).
const RESEND_SECONDS: float = 2.0
## [2026-12-04 렉·핑] 기본값과 같으면 스냅샷에서 빼는 항목(받는 쪽은 빠진 항목을 이 값으로 되돌린다 — _receive_event).
##   소품 29개 × 260바이트(대부분 0·false·"")가 한 번에 8.5KB 였다. 빼면 약 3KB. position·holder·rest_at 는 늘 보낸다.
##   소품에 새 항목을 더하면: 기본값이 늘 같은 값이면 여기에 넣고, 아니면 넣지 않는다(넣지 않으면 그냥 늘 보낸다).
const DEFAULT_FIELDS: Dictionary = {"available": 0.0, "broken": 0.0, "lying": false, "spin": 0.0, "effect": "", "machine": 0, "refill": 0}
## [2026-12-04 렉·핑] 취기는 매 프레임 조금씩 준다(1 단계를 35초에). 스냅샷 "바뀌었나" 비교에는 이 간격으로 반올림한 값만 쓴다.
##   전에는 원래 값을 비교해 취기가 있는 동안(술 마심·카드 나눌 때 한 잔) 0.1초마다 라운지 전체가 나갔다
##   (실측: 경기 중 손님 한 명당 초당 38KB, 방장은 손님 2명에 초당 108KB 를 올려 보냄). 줄어드는 건 모든 화면이 같이 계산한다(_decay_intoxication).
const INTOXICATION_STEP: float = 0.5
## 마지막으로 내보낸 원본 상태와 그 시각 — 같으면 다시 보내지 않는다(_publish).
var _sent_state: Array = []
var _sent_at: float = -100.0
var _projectiles: Array[Dictionary] = []
var _elapsed: float = 0.0
## [2026-12-05 사용자 "투척(술·음식·큐대·당구공) 물건이 날아가는 모션이 살짝 뚝뚝 끊김"] 날아가는 소품을 매끄럽게 보인다.
##   원인 ① 방장: 물리는 초당 60번 걷는데 화면은 그 사이에도 그린다 → 걸음이 없는 프레임은 멈춰 보였다.
##        → 지난 걸음 자리(projectile.prev) ~ 지금 자리를 그 프레임의 비율(get_physics_interpolation_fraction)로 섞는다.
##   원인 ② 손님: 방장이 0.1초마다 보내는 자리만 받아 따라갔다(0.1초마다 한 칸씩 툭툭). 회전 각도도 0.1초마다 바뀌었다.
##        → 방장이 자리와 함께 속도(fly)를 보내고, 손님은 받은 뒤 흐른 시간만큼 포물선으로 이어 그린다(_predict_flight).
##           새 꾸러미가 오면 예측과의 차이(_fly_error)를 짧게 녹인다 · 회전은 각 화면이 날아가는 속도로 돌린다(_shown_spin).
##        튕김·멈춤·맞음처럼 속도가 꺾이면 0.1초를 기다리지 않고 그 걸음에 바로 보낸다(_step_projectiles).
##   몸·카메라는 건드리지 않는다(전체 물리 보간을 켜지 않음 — 1인칭 손·카메라 흔들림 시험을 깨지 않게).
var _fly_error: Dictionary = {}
## 지난 프레임에 날고 있던 소품(index → true). 날기 시작한 순간을 알아내는 데 쓴다.
var _fly_seen: Dictionary = {}
var _shown_spin: Dictionary = {}
## 손님이 받은 자리에서 앞으로 이어 그리는 최대 시간(초). 꾸러미가 늦어도 이보다 멀리 혼자 날아가지 않는다.
const FLY_PREDICT_LIMIT: float = 0.35
## 예측과 실제의 차이를 녹이는 빠르기(클수록 빨리 맞춘다 · 18 ≈ 0.1초에 84%).
const FLY_ERROR_FADE: float = 18.0
var _last_deal: int = -1
var _theme_id: int = -1
var _theme_root: Node3D
var _arcade_room: Node3D
var _arcade: RefCounted
var _base_materials: Dictionary = {}
var _base_lights: Dictionary = {}
## 라운드하우스 GLB 재질 → 오락실용 복제 재질(_arcade_variant). 원본 재질 하나에 한 번만 만든다(테마를 몇 번 바꿔도 재사용).
var _arcade_variants: Dictionary = {}
var _drink_labels: Array[Label3D] = []
var _feed_dirty: bool = false
var music: Dictionary = {"video": "", "playing": false, "volume": 0.5}
var bridge: Node
var _audio: AudioStreamPlayer3D
var _sfx: AudioStreamPlayer
var _jukebox_lights: Array[StandardMaterial3D] = []
var _time: float = 0.0
## 흔들리는 물건: 노드 → 흔들기 시작 시각(_time 기준). 원래 회전은 _wobble_base 에.
var _wobbles: Dictionary = {}
var _wobble_base: Dictionary = {}
## [요청 ⑤] 소품 번호 → 지난 프레임에 든 사람(바뀌면 집어 드는 몸짓을 새로 시작한다).
var _held_by: Dictionary = {}
## 소품 번호 → {"from": 집기 전 자세, "at": 시작 시각, "holder": 든 사람}.
var _grabs: Dictionary = {}
## [2026-12-20] 소품 번호 → 방금 손에서 놓은 사람. 그 소품이 이보다 빨리(m/s) 날기 시작하면 던진 것 → 그 사람이 팔을 휘두른다(모든 화면).
## 예전에는 소품만 날아가고 팔은 가슴 앞에서 툭 떨어졌다. 맞아서 떨어뜨리거나 발밑에 살짝 놓는 것은 더 느리다.
var _let_go: Dictionary = {}
const THROWN_SPEED: float = 2.5
## 소품 번호 → [손 자리, 손 빠르기] (무게감 용수철).
var _sway: Dictionary = {}

func configure(owner: GameView) -> void:
	game = owner
	session = game.session
	# 바텐더(art/pub/pub_service.gd)가 채울 소품 목록을 읽으려고 이 묶음으로 찾는다.
	add_to_group("lounge_world")
	session.game_action.connect(_receive_action)
	session.game_event.connect(_receive_event)
	_arcade = Rules.new(self)
	_build()
	# 트리에 들어간 뒤에 걸러야 메시의 세계 좌표가 맞는다.
	_trim_shadows.call_deferred()
	if DisplayServer.get_name() != "headless":
		bridge = Bridge.new()
		add_child(bridge)
		_audio = AudioStreamPlayer3D.new()
		_audio.position = JUKEBOX + Vector3.UP
		_audio.max_distance = 25
		_audio.bus = Preferences.bus(Preferences.BUS_MUSIC)
		_audio.stream = _demo_loop()
		add_child(_audio)
		_sfx = preload("res://art/showcase/synth_audio.gd").new()
		_sfx.bus = Preferences.bus(Preferences.BUS_PROPS)
		add_child(_sfx)

func now() -> float:
	return game.controller._now()

# ─────────────────────────────── 만들기 ───────────────────────────────

func _build() -> void:
	_build_monitor()
	_build_jukebox()
	# 2026-10-31 밤: 예전 자리(x -4.76, 높이 1.3)는 카운터 앞면(x -4.9) 밖 허공이라 병이 떠 보였다 → 바 윗면 위로.
	for index in range(TableView.BAR_BOTTLES_Z.size()):
		_add_prop("bottle", Vector3(TableView.BAR_BOX.end.x - 0.25, TableView.BAR_TOP_Y + float(Looks.REST.bottle), TableView.BAR_BOTTLES_Z[index]), -1, index)
	# 맥주잔: 바 컵받침 위(펍 테마 — 오락실에서는 바 그림이 빠진다).
	for index in range(TableView.BAR_MUGS.size()):
		_add_prop("mug", TableView.BAR_MUGS[index] + Vector3(0, float(Looks.REST.mug), 0), 0, index)
	# [요청 ③] 음식: 바 윗면 빈자리(병·맥주잔·종 사이). 두 테마 모두 같은 카운터라(오락실 = 생과일 주스 바) 테마 −1,
	# 슬러시만 오락실, 크림파이·핫도그는 두 테마 모두. 자리 z 는 BAR_BOTTLES_Z(3.1~5.02)·BAR_MUGS(1.4·1.9·6.2·6.7)·종(0.55)을 비켜 간다.
	var counter_x: float = TableView.BAR_BOX.end.x - 0.3
	var foods: Array = [["burger", 1.0, -1], ["fries", 2.45, -1], ["pie", 5.6, -1], ["hotdog", 7.12, -1], ["donut", 2.75, -1], ["slushie", 0.98, 1]]
	for index in range(foods.size()):
		var food: Array = foods[index]
		var kind: String = food[0]
		_add_prop(kind, Vector3(counter_x - (0.18 if kind in ["donut", "slushie"] else 0.0), TableView.BAR_TOP_Y + float(Looks.REST[kind]), float(food[1])), int(food[2]), index)
	for index in range(3):
		_add_prop("ball", Vector3(10.65, 0.91, 3.5 + index * 0.15), 0, index)
	# 큐대 홈(당구대 옆에 기대 세움). 2026-11-08: 새 큐대 모델(art/props/cue.tscn)은 원점이 길이 한가운데(손잡이 끝 −0.71m)라
	# 예전 도형 큐대(손잡이 끝 −0.76m)보다 5cm 짧게 내려온다 → 홈 높이를 0.78 → 0.73 으로 내려 손잡이 끝이 예전처럼 바닥 2.5cm 위에 온다.
	_add_prop("cue", Vector3(10.28, 0.73, 4.7), 0, 0)
	for index in range(Rules.BALL_HOMES.size()):
		_add_prop("hoop_ball", Rules.BALL_HOMES[index], 1, index)
	for index in range(Rules.PLUSH_SPOTS.size()):
		_add_prop("plush", Rules.plush_spot(index), 1, index, true)
	for index in range(4):
		var machine: int = index % 2
		_add_prop("capsule", Rules.globe_spot(machine, index), 1, index, true)
		objects[-1].machine = machine
	_theme_root = Node3D.new()
	_theme_root.name = "ThemeRoot"
	add_child(_theme_root)
	apply_theme()

## 방장 설정 모니터 — 월넛 액자 모니터(art/pub/host_monitor.gd).
## [2026-12-15 사용자 "모니터도 A 월넛 액자 모니터로 바꿔줘"] 예전 남색 화면 · 가는 막대 · 민트 글자 모니터를
## 12-14 시안 A(월넛 액자 + 놋쇠 띠 + 깎은 나무 기둥 + 호박색 LED 화면)로 바꿨다. 자리 · 크기 · 상호작용 자리(MONITOR)는 그대로다.
func _build_monitor() -> void:
	HostMonitor.build(self, MONITOR, OS.get_keycode_string(Preferences.interact_key))


## 레트로 주크박스(2026-11-08 다시 깎음): 둥근 머리 월넛 몸통(앞에서 본 아치 모양을 깊이만큼 낸 판) + 크롬 테 +
## 무지개 빛 전구 5개·옆 빛 관 2개(색이 천천히 돈다 — _jukebox_lights) + 노래 창 + 스피커 그릴 + 버튼 2개(전원 · 볼륨).
## 버튼 자리는 상호작용 좌표(focus 의 power·volume)와 같다. 앞면 = +Z(방 쪽).
## [2026-12-16 사용자 요청] YouTube 링크 넣기 버튼은 뺐다 — 노래는 자체 생성 루프만 쓴다.
func _build_jukebox() -> void:
	var wood := RoundKit.clay("jukebox_wood", "6a3326", 0.5)
	var chrome := Kit.material("jukebox_chrome", "d8d8e4", 0.8)
	var grille := RoundKit.clay("jukebox_grille", "1a1420", 0.7)
	var half := 0.66
	var spring := 1.42
	var depth := 0.56
	var face: float = depth / 2.0
	Kit.rounded_box(self, "JukeboxPlinth", Vector3(half * 2.0 + 0.1, 0.12, depth + 0.08), JUKEBOX + Vector3(0, 0.06, 0), RoundKit.clay("jukebox_plinth", "2a1a14", 0.6), 0.04)
	var outline := PackedVector2Array([Vector2(-half, 0.12), Vector2(half, 0.12)])
	for s in range(17):
		var angle := PI * s / 16.0
		outline.append(Vector2(cos(angle) * half, spring + sin(angle) * half))
	Kit.mesh_node(self, "JukeboxCabinet", RoundKit.panel_mesh("jukebox_body", outline, depth), JUKEBOX + Vector3(0, 0, -face), wood)
	var rim := RoundKit.arch_path(half * 2.0, 0.12, spring + half, half, 16)
	Kit.mesh_node(self, "JukeboxRim", RoundKit.sweep_mesh("jukebox_rim", RoundKit.bead_profile(0.07, 0.035),
		RoundKit.wall_path_rails(rim, Vector3.ZERO, Vector3.RIGHT, Vector3.BACK), false, false), JUKEBOX + Vector3(0, 0, face), chrome)
	var inset := PackedVector2Array([Vector2(-0.5, 0.26), Vector2(0.5, 0.26)])
	for s in range(17):
		var angle := PI * s / 16.0
		inset.append(Vector2(cos(angle) * 0.5, spring + sin(angle) * 0.5))
	Kit.mesh_node(self, "JukeboxInset", RoundKit.panel_mesh("jukebox_inset", inset, 0.012), JUKEBOX + Vector3(0, 0, face), RoundKit.clay("jukebox_inset", "3a1d18", 0.6))
	# 노래 창(빛나는 둥근 네모) + 스피커 그릴(어두운 판 + 크롬 살 7개).
	var window := RoundKit.rounded_polygon(PackedVector2Array([Vector2(-0.4, -0.15), Vector2(0.4, -0.15), Vector2(0.4, 0.15), Vector2(-0.4, 0.15)]), PackedFloat32Array([0.06, 0.06, 0.06, 0.06]), 4)
	Kit.mesh_node(self, "JukeboxWindow", RoundKit.panel_mesh("jukebox_window", window, 0.012), JUKEBOX + Vector3(0, 1.62, face + 0.012), Kit.material("jukebox_window", "f6e7b8", 0.0, 0.8))
	Kit.rounded_box(self, "JukeboxGrille", Vector3(0.84, 0.58, 0.03), JUKEBOX + Vector3(0, 0.62, face + 0.02), grille, 0.04)
	for k in range(7):
		var x: float = -0.33 + k * 0.11
		RoundKit.rod(self, "GrilleBar", JUKEBOX + Vector3(x, 0.38, face + 0.04), JUKEBOX + Vector3(x, 0.86, face + 0.04), 0.011, chrome, -1.0, 8)
	# 무지개 빛 전구(아치를 따라 5개) + 옆 빛 관 2개. 색은 _process 에서 천천히 돈다.
	for index in range(5):
		var material := StandardMaterial3D.new()
		material.emission_enabled = true
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_jukebox_lights.append(material)
		var angle: float = PI * (0.1 + index * 0.2)
		var at := JUKEBOX + Vector3(cos(angle) * 0.58, spring + sin(angle) * 0.58, face + 0.03)
		Kit.mesh_node(self, "JukeboxBulb", RoundKit.sphere_mesh(0.055, 14), at, material)
	for side in [-1.0, 1.0]:
		RoundKit.rod(self, "JukeboxTube", JUKEBOX + Vector3(side * 0.58, 0.26, face + 0.03), JUKEBOX + Vector3(side * 0.58, spring, face + 0.03), 0.03,
			_jukebox_lights[0 if side < 0 else 4], -1.0, 12)
	Kit.label(self, "JukeboxTitle", "DARTY / JUKEBOX", JUKEBOX + Vector3(0, 1.9, face + 0.02), 26, Color("ffd34d"), 0.003)
	var buttons := Kit.material("jukebox_button", "ff6b5b", 0.0, 0.6)
	var dome := RoundKit.rounded_profile(PackedVector2Array([Vector2(0, 0), Vector2(0.075, 0), Vector2(0.07, 0.03), Vector2(0.035, 0.055), Vector2(0, 0.06)]), 0.015, 3)
	for spec in [["power", "전원", -0.34], ["volume", "볼륨", 0.34]]:
		var at: Vector3 = JUKEBOX + Vector3(float(spec[2]), 1.2, 0.42)
		Kit.rounded_box(self, str(spec[0]) + "Plate", Vector3(0.3, 0.2, 0.1), at + Vector3(0, 0, -0.08), chrome, 0.03)
		# 둥근 버튼(물레 깎은 돔)이 앞(+Z)을 보게 눕힌다.
		RoundKit.lathe(self, str(spec[0]), dome, at + Vector3(0, 0, -0.03), buttons, 18).rotation.x = PI / 2
		Kit.label(self, str(spec[0]) + "Label", str(spec[1]), at + Vector3(0, 0.17, 0), 24, Color.WHITE, 0.003)


func _add_prop(kind: String, at: Vector3, theme: int, slot: int, locked: bool = false) -> void:
	var node := Looks.make(kind, slot)
	node.name = "Prop_%s_%d" % [kind, slot]
	add_child(node)
	node.position = at
	if kind == "bottle":
		var label := Kit.label(node, "DrinkLabel", "SODA", Vector3(0, -0.02, 0.0695), 20, Color("120c12"), 0.0016)
		_drink_labels.append(label)
	objects.append({"kind": kind, "position": at, "home": at, "holder": 0, "available": 0.0, "theme": theme, "slot": slot,
		"locked": locked, "broken": 0.0, "lying": false, "spin": 0.0, "effect": "", "machine": 0, "rest_at": 0.0, "refill": 0})
	visuals.append(node)

# ─────────────────────────────── 테마 ───────────────────────────────

func apply_theme() -> void:
	for label in _drink_labels: label.text = "PUB" if session.room.settings.alcohol else "SODA"
	var next: int = session.room.settings.theme_id
	if _theme_id == next: return
	var first: bool = _theme_id == -1
	_theme_id = next
	_projectiles.clear()
	for index in range(objects.size()):
		if not _in_theme(objects[index]): _reset_object(index)
	_arcade.reset()
	# 처음 펍 그림은 이미 통째로 있다. 오락실로 가거나 오락실에서 돌아올 때만 다시 만든다.
	if not first or next == 1:
		var skip: Array[String] = []
		if next == 1: skip.assign(ARCADE_SKIP)
		game.table.rebuild_pub(skip, _trim_arcade if next == 1 else Callable())
	_base_materials.clear()
	_base_lights.clear()
	_wobbles.clear()
	_wobble_base.clear()
	var pub: Node = game.table.get_node("Pub")
	_recolor(pub, next == 1)
	# 벽 점수판의 월넛 틀(2026-12-11 — 칠판 틀과 같은 재질 이름)은 방 그림 밖에 있다 → 칠판 틀과 같은 색을 받게 따로 칠한다.
	if game.table.scores != null:
		_recolor(game.table.scores, next == 1)
	_set_glow(pub, next == 1)
	# 다트 머신은 방 그림(Pub) 밖에 있어 위 색 바꾸기가 닿지 않는다 → 스킨을 직접 바꾼다(2026-11-07).
	# 펍 = 월넛·청록 가죽·황동 / 오락실 = 크림 에나멜·남색·시안/마젠타 테두리(디자인 요청서 5장).
	game.table.set_machine_skin(next == 1)
	for child in _theme_root.get_children():
		_theme_root.remove_child(child)
		child.queue_free()
	_arcade_room = null
	if next == 1:
		_arcade_room = ArcadeRoom.new()
		_arcade_room.name = "ArcadeRoom"
		_theme_root.add_child(_arcade_room)
		_arcade_room.build()
	# 테마를 바꾸면 라운지 그림이 통째로 새로 생긴다 → 그림자 걸러내기를 다시 한다.
	_trim_shadows.call_deferred()
	game.refresh_lights()


## 그림자를 만드는 조명(카드 테이블 펜던트 · 과녁 스포트) 사정거리 밖 메시는 그림자를 끈다.
## [2026-11-30 저사양 최적화] 방 그림(Pub)은 예전부터 걸렀는데 라운지는 한 번도 걸러진 적이 없어
## 메시 950개가 전부 그림자를 만들고 있었다 — 걸러 내면 591개가 꺼지고 그리기 호출이 1141 → 1065,
## 프레임 0.55ms 가 줄었다(실측). 조명은 라운지 안이 아니라 방(TableView) 쪽에 있어 그쪽에서 찾는다.
func _trim_shadows() -> void:
	if game == null or game.table == null or not is_inside_tree(): return
	# 손에 들고 옮기는 소품은 테이블 조명 밑으로 들어올 수 있다 → 원래 값을 그대로 되돌린다.
	var kept: Array = []
	for visual: Node3D in visuals: _collect_shadow(visual, kept)
	game.table.trim_shadow_casters(self, game.table)
	for entry: Array in kept: (entry[0] as MeshInstance3D).cast_shadow = entry[1]


func _collect_shadow(node: Node, out: Array) -> void:
	if node is MeshInstance3D: out.append([node, (node as MeshInstance3D).cast_shadow])
	for child in node.get_children(): _collect_shadow(child, out)

## 오락실: 펍 놋쇠 펜던트를 모두 뺀다. 2026-11-08 사용자 "펍과 오락실 전부 전등이 안 어울리거나 무규칙적" —
## 예전엔 x 4m 밖(바·NPC 자리·당구대 위)만 빼서 홀·소파 위 놋쇠 등이 오락실 네온 사이에 띄엄띄엄 남았다.
## 카드 테이블 등("TablePendant…")만 남기고, 오락실 빛은 천장 네온 관 줄 아래에 규칙 간격으로 단다(arcade_room.gd _lights).
## 2026-11-16: 펍 벽에는 창 구멍이 뚫려 있다(창 밖 3D 거리) → 창 없는 오락실은 구멍 메우개(WindowPlugs)를 켠다.
static func _trim_arcade(pub: Node) -> void:
	var plugs := pub.get_node_or_null("WindowPlugs") as Node3D
	if plugs != null: plugs.visible = true
	var lights := pub.get_node_or_null("Lights")
	if lights == null: return
	for node in lights.get_children():
		if str(node.name).begins_with("Pendant"):
			lights.remove_child(node)
			node.free()

func _in_theme(object: Dictionary) -> bool:
	var theme: int = int(object.get("theme", -1))
	return theme == -1 or theme == _theme_id

## 소품을 처음 자리로(인형·캡슐은 기계 안으로) 돌려놓는다.
func _reset_object(index: int) -> void:
	var object: Dictionary = objects[index]
	object.holder = 0
	object.broken = 0.0
	object.lying = false
	object.spin = 0.0
	object.refill = 0
	_refill_started.erase(index)
	match str(object.kind):
		"plush": _arcade.return_plush(index)
		"capsule": _arcade.return_capsule(index)
		_: object.position = object.home

# ─────────────────────────────── 바텐더 채우기(방장) ───────────────────────────────

## 바 윗면에 놓이는 소품인가(맥주잔·병·음식). 제자리(home)가 바 윗면 높이이고 카운터 앞 끝 가까이에 있다.
func _bar_item(object: Dictionary) -> bool:
	var home: Vector3 = object.home
	return (str(object.kind) in ["bottle", "mug"] or str(object.kind) in FOOD) and home.y > TableView.BAR_TOP_Y - 0.02 and absf(home.x - TableView.BAR_BOX.end.x) < 0.8


## 지금 테마에서 일하는 서빙 노드(바텐더 · 주스 직원). 없으면(바가 빠진 화면 · 시험 장면) null → 예전처럼 깨진 것만 RESPAWN 뒤 제자리.
func bar_service() -> Node:
	for node in get_tree().get_nodes_in_group(BAR_SERVICE_GROUP):
		if is_instance_valid(node) and node.is_inside_tree() and (node as Node3D).is_visible_in_tree() and node.is_processing():
			return node
	return null


## [2026-12-04] 바 위 소품이 자리를 비우면(깨짐 · 터짐 · 다른 곳에 놓인 채 REFILL_IDLE 초) 채우기 번호를 붙인다.
## 채우는 중에 누가 그 소품을 다시 집으면 채우기를 그만둔다. 바텐더가 못 놓으면 REFILL_FALLBACK 초 뒤 그냥 제자리로.
func _step_refill(time: float) -> void:
	if absf(time - _refill_looked) < REFILL_LOOK:
		return
	_refill_looked = time
	var service: Node = bar_service()
	for index in range(objects.size()):
		var object: Dictionary = objects[index]
		if not _bar_item(object) or not _in_theme(object):
			continue
		var ticket: int = int(object.get("refill", 0))
		if ticket > 0:
			if int(object.holder) != 0 or is_flying(index):
				object.refill = 0
				_refill_started.erase(index)
			elif service == null or time - float(_refill_started.get(index, time)) > REFILL_FALLBACK:
				refill_done(index, ticket)
			continue
		if service == null or int(object.holder) != 0 or is_flying(index):
			continue
		var broken: float = float(object.get("broken", 0.0))
		var due: bool = false
		if broken > 0.0:
			due = time >= broken - RESPAWN + REFILL_BROKEN_DELAY
		elif (object.position as Vector3).distance_to(object.home) > 0.08:
			due = time - float(object.get("rest_at", 0.0)) >= REFILL_IDLE
		if not due:
			continue
		_refill_ticket += 1
		object.refill = _refill_ticket
		_refill_started[index] = time
		# 깨진 것은 바텐더가 새것을 놓을 때까지 숨겨 둔다(예전: RESPAWN 초 뒤 제자리에 저절로 나타남).
		if broken > 0.0:
			object.broken = time + REFILL_FALLBACK + 1.0
			object.available = object.broken


## [방장] 바텐더가 새 잔·병·음식을 제자리에 놓았다(pub_service.gd 가 부른다). 번호가 맞을 때만 소품을 제자리로 돌린다.
## 바 밖에 남아 있던 옛것은 이때 사라진다(바텐더가 치운 것).
func refill_done(index: int, ticket: int) -> void:
	if not session.is_host() or index < 0 or index >= objects.size():
		return
	var object: Dictionary = objects[index]
	if int(object.get("refill", 0)) != ticket or int(object.holder) != 0:
		return
	_reset_object(index)
	object.available = now()
	object.rest_at = now()
	_publish()

## 오락실은 네온이 번지도록 빛 번짐(glow)을 키운다. 생성물의 환경 자원은 복사해서 바꾼다(원본은 그대로).
func _set_glow(pub: Node, arcade: bool) -> void:
	var world := pub.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world == null or world.environment == null or not arcade: return
	var environment: Environment = world.environment.duplicate()
	environment.glow_enabled = true
	environment.glow_intensity = 1.05
	environment.glow_bloom = 0.12
	environment.glow_hdr_threshold = 0.85
	environment.ambient_light_energy *= 0.75
	world.environment = environment

# ─────────────────────────────── 조준·조회 ───────────────────────────────

func focus(peer_id: int) -> Dictionary:
	var actor: PlayerView = game.actors.get(peer_id)
	if actor == null: return {}
	# 2026-11-07: 인형뽑기 조종 중이면 고개를 돌려 유리 속을 들여다봐도 상호작용 키는 계속 "집게 내리기"다.
	if _theme_id == 1 and _arcade.operating(peer_id):
		return {"kind": "claw", "at": Rules.CLAW_PANEL}
	var origin: Vector3 = actor.eye_position()
	var forward: Vector3 = Basis(Vector3.UP, actor.rotation.y) * Basis(Vector3.RIGHT, actor.pitch) * Vector3.FORWARD
	var candidates: Array[Dictionary] = [{"kind": "monitor", "at": MONITOR},
		{"kind": "power", "at": JUKEBOX + Vector3(-0.34, 1.2, 0.42)},
		{"kind": "volume", "at": JUKEBOX + Vector3(0.34, 1.2, 0.42)}]
	if _theme_id == 1:
		candidates.append_array(Rules.focus_points())
	else:
		# 2026-11-15: 당구대 옆 문(펍 뒷벽) = 꾸미기 방. 문 손잡이 높이를 본다.
		candidates.append({"kind": "wardrobe", "at": WARDROBE_DOOR})
	var spots: Array[Dictionary] = touch_spots()
	for index in range(spots.size()):
		if int(spots[index].theme) == -1 or int(spots[index].theme) == _theme_id:
			candidates.append({"kind": "touch", "index": index, "at": spots[index].at})
	if session.room.settings.props_enabled:
		for index in range(objects.size()):
			if _usable(index):
				candidates.append({"kind": "prop", "index": index, "at": objects[index].position})
	var best: Dictionary = {}
	var dot: float = 0.9
	for item in candidates:
		var offset: Vector3 = item.at - origin
		var value: float = forward.dot(offset.normalized())
		if offset.length() <= REACH and value > dot:
			dot = value
			best = item
	return best

## 집을 수 있는 소품인가: 지금 테마 · 기계 밖 · 안 깨짐 · 쿨다운 끝 · 아무도 안 듦 · 날아가는 중 아님.
func _usable(index: int) -> bool:
	var object: Dictionary = objects[index]
	return int(object.holder) == 0 and _in_theme(object) and not bool(object.get("locked", false)) \
		and now() >= float(object.get("broken", 0.0)) and now() >= float(object.available) and not is_flying(index)

func held(peer_id: int) -> int:
	for index in range(objects.size()):
		if int(objects[index].holder) == peer_id: return index
	return -1

func is_flying(index: int) -> bool:
	for projectile in _projectiles:
		if int(projectile.index) == index: return true
	return false

func prop_name(index: int) -> String:
	if index < 0 or index >= objects.size(): return "소품"
	var kind: String = objects[index].kind
	if kind == "bottle" and session.room.settings.alcohol: return "술병"
	if kind == "mug": return "맥주잔" if session.room.settings.alcohol else "음료잔"
	return str(Looks.NAMES.get(kind, "소품"))

func machine_prompt(peer_id: int, kind: String) -> String:
	return _arcade.prompt(peer_id, kind)

## 방장(GameView._physics_process): 이 사람이 인형뽑기를 조종 중이면 WASD 를 집게로 돌린다.
## true 를 돌려주면 GameView 가 그 사람의 몸 이동·점프를 막는다(조이스틱을 잡고 서 있는 느낌).
func steer_machine(peer_id: int, controls: Dictionary, delta: float) -> bool:
	return _theme_id == 1 and _arcade.steer(peer_id, controls, delta)

## 장난 효과가 몇 초 남았는지(HUD 덮개·캐릭터 왕머리).
func effect_left(peer_id: int, name: String) -> float:
	var list: Dictionary = effects.get(peer_id, {})
	return maxf(0.0, float(list.get(name, 0.0)) - now())

func is_stunned(peer_id: int) -> bool:
	return now() < float(stun_until.get(peer_id, 0))

# ─────────────────────────────── 입력(방장) ───────────────────────────────

func request(action: String, value: Variant = 0) -> void:
	if session.is_host(): _accept(session.local_peer_id, action, value)
	else: session.request_game_action.rpc_id(1, "lounge", [game.controller.state.match_id, action, value])

func _receive_action(sender: int, action: String, payload: Array) -> void:
	if action == "lounge" and payload.size() == 3 and payload[0] == game.controller.state.match_id and payload[1] is String:
		_accept(sender, payload[1], payload[2])

func _accept(sender: int, action: String, value: Variant) -> void:
	var actor: PlayerView = game.actors.get(sender)
	if actor == null or actor.identity.is_bot: return
	var time: float = now()
	if time - float(_last_action.get(sender, -10.0)) < 0.15 or is_stunned(sender): return
	_last_action[sender] = time
	if action in ["take", "drink", "throw"] and not session.room.settings.props_enabled: return
	var hit: Dictionary = focus(sender)
	var index: int = held(sender)
	if action == "take" and index == -1 and hit.get("kind") == "prop":
		index = int(hit.index)
		objects[index].erase("set_down")
		objects[index].erase("drank")
		objects[index].holder = sender
		objects[index].lying = false
	elif action == "drink" and index >= 0 and objects[index].kind in DRINKS:
		if time - float(objects[index].get("drank", -10.0)) < 1.5: return
		objects[index].drank = time
		if objects[index].kind == "mug":
			var spot := MugMotion.table_spot(actor)
			if spot.is_finite(): objects[index].set_down = spot
		if session.room.settings.alcohol:
			intoxication[sender] = minf(5, float(intoxication.get(sender, 0)) + 1.0)
		feed("drink", actor, "한 모금")
		# 꿀꺽 소리는 병이 입에 닿는 박자(진행 약 0.3)에 맞춰 조금 늦게 낸다.
		get_tree().create_timer(DRINK_SECONDS * 0.3).timeout.connect(_gulp.bind(sender))
	elif action == "drink" and index >= 0 and objects[index].kind == "capsule":
		# 손에 든 캡슐을 직접 연다(라이어스 바처럼 운에 맡기기). 결과는 나에게.
		_burst_capsule(index, actor.eye_position(), sender, sender)
	elif action == "throw" and index >= 0:
		_throw(actor, index, value)
	elif action in ["claw", "gacha", "hoop"]:
		if _theme_id != 1 or hit.get("kind") != action: return
		if not _arcade.accept(sender, action, hit.get("index", 0)): return
	elif action == "touch" and hit.get("kind") == "touch" and int(hit.get("index", -1)) == int(value):
		# 건드리기: 소리 + 흔들림을 모두에게(fx 이벤트). 딸깍 소리는 내지 않는다(물건 소리만).
		var spot: Dictionary = touch_spots()[int(value)]
		var data := {"match_id": game.controller.state.match_id, "kind": "sound", "at": spot.at, "push": Vector3.ZERO,
			"tint": Color.WHITE, "sound": spot.sound, "wobble": spot.node}
		_play_fx(data)
		session.receive_game_event.rpc("lounge_fx", data)
		return
	elif action == "power" and hit.get("kind") == "power": music.playing = not music.playing
	elif action == "volume" and hit.get("kind") == "volume":
		# 상호작용 키 한 번 = 한 단계 올리기, 가장 크면 0 으로 돌아간다(2026-10-31: 볼륨도 상호작용 키 하나로).
		music.volume = 0.0 if float(music.volume) >= 1.0 - 0.001 else minf(1.0, snappedf(float(music.volume), VOLUME_STEP) + VOLUME_STEP)
	else: return
	play_click()
	session.receive_game_event.rpc("lounge_sound", {"match_id": game.controller.state.match_id})
	_publish()
	game.controller._publish()
	_feed_dirty = false

## 꿀꺽 소리(방장이 정하고 모든 화면에서 그 사람 머리 자리에서 난다).
func _gulp(peer_id: int) -> void:
	var actor: PlayerView = game.actors.get(peer_id)
	if actor != null: fx("sound", actor.eye_position(), Vector3.ZERO, Color.WHITE, "gulp")

## 던지기. value = 힘(0~1, 우클릭을 누른 시간). 숫자가 아니면 예전 기본 던지기(시험·구버전 호환).
func _throw(actor: PlayerView, index: int, value: Variant) -> void:
	var direction: Vector3 = Basis(Vector3.UP, actor.rotation.y) * Basis(Vector3.RIGHT, actor.pitch) * Vector3.FORWARD
	var powered: bool = actor.identity.card_effects.get("power", false)
	var velocity: Vector3
	if not (value is float):
		velocity = direction * (9.0 if powered else 3.0) + Vector3.UP
	elif float(value) < 0.12:
		# 짧게 누르면 살짝 놓는다(발밑에 툭). 높은 곳에서 놓으면 그래도 깨진다.
		velocity = direction * 1.2 + Vector3.UP * 0.4
	else:
		var charge: float = clampf(float(value), 0.0, 1.0)
		velocity = direction * lerpf(4.5, 12.0, charge) * (1.35 if powered else 1.0) + Vector3.UP * (0.8 + charge)
		# 2026-11-07: 오락실 농구공을 골대 쪽으로 힘 줘 던지면 오락기처럼 포물선을 보정한다(힘 조절이 맞을수록 골).
		if objects[index].kind == "hoop_ball" and _theme_id == 1:
			velocity = _arcade.assist_throw(actor.eye_position() + direction * 0.4, velocity, charge)
	_launch(index, actor.eye_position() + direction * 0.4, velocity, actor.identity.peer_id, powered)
	objects[index].available = now() + session.room.settings.miss_cooldown

## 소품을 날린다(던지기 · 맞아서 떨어뜨리기 공통).
func _launch(index: int, from: Vector3, velocity: Vector3, owner: int, powered: bool) -> void:
	for projectile in _projectiles.duplicate():
		if int(projectile.index) == index: _projectiles.erase(projectile)
	var object: Dictionary = objects[index]
	object.holder = 0
	object.erase("set_down")
	object.position = from
	object.lying = false
	object.rest_at = now()
	var exclude: Array[RID] = []
	var thrower: PlayerView = game.actors.get(owner)
	if thrower != null: exclude.append(thrower.get_rid())
	_projectiles.append({"index": index, "owner": owner, "velocity": velocity, "until": now() + 5.0, "origin": from,
		"peak": from.y, "powered": powered, "bounces": 0, "exclude": exclude, "scored": false, "prev": from})
	# 손님 화면이 바로 날기 시작하게 다음 물리 걸음에 보낸다(0.1초를 기다리지 않는다).
	_elapsed = maxf(_elapsed, 0.1)

# ─────────────────────────────── 물리(방장) ───────────────────────────────

func _physics_process(delta: float) -> void:
	if game == null: return
	# 취기가 줄어드는 건 손님 화면도 직접 계산한다(방장은 반올림 단계가 바뀔 때만 다시 보낸다 — INTOXICATION_STEP).
	_decay_intoxication(delta)
	if not session.is_host(): return
	var time: float = now()
	# 방장이 소품을 끄면 이미 들었거나 날아가던 소품도 즉시 내려놓는다.
	if not session.room.settings.props_enabled:
		for projectile in _projectiles:
			var object: Dictionary = objects[int(projectile.index)]
			object.position = TableView.clamp_floor(object.position)
			object.position.y = 0.15
		_projectiles.clear()
		for object in objects:
			var holder: PlayerView = game.actors.get(int(object.holder))
			if holder != null:
				object.position = TableView.clamp_floor(holder.position) + Vector3.UP * 0.15
				object.holder = 0
	_step_projectiles(delta)
	_step_refill(time)
	for index in range(objects.size()):
		var object: Dictionary = objects[index]
		var holder_id: int = int(object.holder)
		if holder_id != 0 and not game.actors.has(holder_id): object.holder = 0
		if object.has("set_down"):
			var owner: PlayerView = game.actors.get(int(object.holder))
			var spot: Vector3 = object.set_down
			if owner == null or Vector2(spot.x-owner.position.x,spot.z-owner.position.z).length()>0.68:
				object.erase("set_down")
		if object.has("set_down") and time-float(object.drank)>=DRINK_SECONDS:
			object.position = object.set_down
			object.holder = 0
			object.lying = false
			object.spin = 0.0
			# 탁자에 내려놓은 순간부터 바텐더 채우기 기다림(REFILL_IDLE)을 센다.
			object.rest_at = time
			object.erase("drank")
			object.erase("set_down")
			_publish()
		# 깨진 소품은 잠시 뒤 제자리에 새것으로.
		if float(object.get("broken", 0.0)) > 0.0 and time >= float(object.broken):
			object.broken = 0.0
			object.position = object.home
			object.lying = false
		# 농구 기계 안에 떨어진 공은 앞 받침으로 굴러온다.
		if float(object.get("return_at", 0.0)) > 0.0 and time >= float(object.return_at):
			object.return_at = 0.0
			if int(object.holder) == 0 and not is_flying(index): object.position = object.home
	if _theme_id == 1: _arcade.step(delta)
	if game.controller.state.phase == MatchState.Phase.CARDS and _last_deal != game.controller.state.round_number:
		_last_deal = game.controller.state.round_number
		if session.room.settings.drink_on_deal:
			for peer_id in game.actors: intoxication[peer_id] = minf(5, float(intoxication.get(peer_id, 0)) + 1)
	if _feed_dirty:
		_feed_dirty = false
		game.controller._publish()
	_elapsed += delta
	if _elapsed >= 0.1:
		_elapsed = 0
		_publish()

func _step_projectiles(delta: float) -> void:
	if _projectiles.is_empty(): return
	var space := game.get_world_3d().direct_space_state
	# 중력만 받은 속도 — 걸음이 끝나고 이와 다르면(튕김·멈춤·맞음) 바로 보낸다.
	var falling: Dictionary = {}
	for projectile in _projectiles.duplicate():
		var index: int = projectile.index
		var object: Dictionary = objects[index]
		var from: Vector3 = object.position
		projectile.prev = from
		var velocity: Vector3 = projectile.velocity
		velocity += Vector3.DOWN * GRAVITY * delta
		projectile.velocity = velocity
		falling[index] = velocity
		var to: Vector3 = from + velocity * delta
		var exclude: Array[RID] = projectile.exclude
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 3, exclude))
		var end: Vector3 = hit.position if not hit.is_empty() else to
		# NPC 에 먼저 닿았는가(벽·사람보다 가까우면). NPC 가 되던진 물건은 NPC 를 맞히지 않는다.
		if not bool(projectile.get("npc", false)) and velocity.length() > NPC_ANGER_SPEED:
			var npc_hit: Array = _npc_on_path(from, end)
			if not npc_hit.is_empty():
				_hit_npc(projectile, npc_hit[0], npc_hit[1])
				continue
		# 림에 걸린 공은 규칙이 속도를 바꿔 튕겨 냈다 → 림 위에 두고 다음 걸음부터 새 속도로 난다(2026-11-07).
		if object.kind == "hoop_ball" and _theme_id == 1 and _arcade.ball_moved(projectile, from, end):
			object.position = projectile.rim_at
			continue
		object.spin = float(object.get("spin", 0.0)) + delta * minf(velocity.length(), 14.0) * 1.6
		if hit.is_empty():
			object.position = to
			projectile.peak = maxf(float(projectile.peak), to.y)
			if to.y <= 0.0:
				_hit_world(projectile, Vector3(to.x, 0.0, to.z), Vector3.UP)
			elif now() >= float(projectile.until):
				_settle(projectile, Vector3(TableView.clamp_floor(to).x, 0.0, TableView.clamp_floor(to).z), Vector3.UP)
			continue
		var victim := hit.collider as PlayerView
		if victim != null: _hit_player(projectile, victim, hit.position)
		else: _hit_world(projectile, hit.position, hit.normal)
	var flying: Dictionary = {}
	for projectile in _projectiles: flying[int(projectile.index)] = projectile.velocity
	for index: int in falling:
		if not flying.has(index) or flying[index] != falling[index]:
			_elapsed = maxf(_elapsed, 0.1)
			break


## 날아가는 소품 하나(index)의 방장 쪽 기록(없으면 빈 사전).
func _projectile_of(index: int) -> Dictionary:
	for projectile in _projectiles:
		if int(projectile.index) == index: return projectile
	return {}


## 손님 화면: 방장이 보낸 자리 + 속도로 받은 뒤 흐른 시간만큼 포물선을 이어 그린다.
## 시간은 프레임 delta 를 더한 _time 으로 잰다 — now()(ms 단위 벽시계)로 재면 144Hz 화면에서 프레임마다 ±1ms 가 튀어 속도가 흔들렸다.
## 벽·사람에 먼저 닿으면 그 앞에서 기다린다(곧 방장의 튕김 꾸러미가 온다) · 바닥 아래로는 가지 않는다.
func _predict_flight(object: Dictionary) -> Vector3:
	var start: Vector3 = object.position
	var t: float = clampf(_time - float(object.get("fly_at", _time)), 0.0, FLY_PREDICT_LIMIT)
	var spot: Vector3 = start + (object.fly as Vector3) * t + Vector3.DOWN * (0.5 * GRAVITY * t * t)
	spot.y = maxf(spot.y, 0.05)
	if t > 0.0 and start.distance_squared_to(spot) > 0.0001:
		var hit := game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start, spot, 3))
		if not hit.is_empty(): spot = hit.position + hit.normal * 0.03
	return spot

func _hit_world(projectile: Dictionary, at: Vector3, normal: Vector3) -> void:
	var index: int = projectile.index
	var object: Dictionary = objects[index]
	var kind: String = object.kind
	var velocity: Vector3 = projectile.velocity
	var speed: float = velocity.length()
	var fall: float = float(projectile.peak) - at.y
	var origin: Vector3 = projectile.origin
	var powered: bool = projectile.powered
	var owner: int = projectile.owner
	if kind in FRAGILE and (powered or speed > BREAK_SPEED or fall > BREAK_FALL or origin.distance_to(at) > BREAK_DISTANCE):
		var reason: String = "파워 카드" if powered else ("세게 던짐" if speed > BREAK_SPEED else ("높은 곳에서 떨어짐" if fall > BREAK_FALL else "멀리 날아감"))
		_break(index, at, velocity, owner, null, reason)
		_projectiles.erase(projectile)
		return
	if kind == "capsule" and (powered or speed > CAPSULE_BURST):
		_burst_capsule(index, at, owner, 0)
		_projectiles.erase(projectile)
		return
	# [요청 ③] 음식은 세게 떨어지면 철퍽 터진다(살짝 놓은 것은 그대로 내려놓기).
	if kind in FOOD and (powered or speed > FOOD_SPLAT_SPEED):
		_splat_food(index, at, velocity)
		_projectiles.erase(projectile)
		return
	# 농구 기계 경사판에 떨어진 공은 튕기지 않고 바로 앞 받침으로 굴러 내려온다(진짜 오락기처럼 빨리 다시 던지게).
	if kind == "hoop_ball" and normal.y > 0.5 and Rules.in_hoop_machine(at):
		_settle(projectile, at, normal)
		return
	var bounce: float = float(BOUNCE.get(kind, 0.0))
	# 벽에 맞은 소품은 그 자리에 붙지 않고 힘 빠지게 튕겨 바닥으로 떨어진다.
	if normal.y < 0.5: bounce = maxf(bounce, 0.25)
	if bounce > 0.0 and (speed > 1.6 or normal.y < 0.5) and int(projectile.bounces) < 6:
		projectile.velocity = velocity.bounce(normal) * bounce
		projectile.bounces = int(projectile.bounces) + 1
		object.position = at + normal * 0.03
		if normal.y > 0.5: projectile.peak = at.y
		if speed > 3.0 and kind in ["ball", "hoop_ball"]: fx("sound", at, Vector3.ZERO, Color.WHITE, "bounce")
		return
	_settle(projectile, at, normal)

## 멈춘 자리에 내려놓는다. 병·큐대는 눕는다.
func _settle(projectile: Dictionary, at: Vector3, normal: Vector3) -> void:
	var index: int = projectile.index
	var object: Dictionary = objects[index]
	var kind: String = object.kind
	if normal.y < 0.5: at = Vector3(at.x, 0.0, at.z) + Vector3(normal.x, 0, normal.z) * 0.1
	var lying: bool = LYING_REST.has(kind)
	object.lying = lying
	object.position = at + Vector3.UP * float(LYING_REST.get(kind) if lying else Looks.REST.get(kind, 0.1))
	object.rest_at = now()
	if kind == "hoop_ball" and Rules.in_hoop_machine(at): object.return_at = now() + 0.8
	_projectiles.erase(projectile)

func _hit_player(projectile: Dictionary, victim: PlayerView, at: Vector3) -> void:
	var index: int = projectile.index
	var object: Dictionary = objects[index]
	var kind: String = object.kind
	var velocity: Vector3 = projectile.velocity
	var speed: float = velocity.length()
	var owner: int = projectile.owner
	var victim_id: int = victim.identity.peer_id
	var time: float = now()
	var exclude: Array[RID] = projectile.exclude
	exclude.append(victim.get_rid())
	var stun: float = session.room.settings.hit_stun
	# [요청 ③] 음식·음료는 맞은 사람 화면에 묻는다(병은 깨질 때만 — 아래 _break 가 묻힌다). 날아온 쪽에 크게.
	if kind in FOOD or kind == "mug":
		_send_splat(victim_id, splat_look(object), _splat_side(victim, velocity))
	if kind in FOOD:
		stun = minf(stun, FOOD_STUN)
	if bool(projectile.get("npc", false)):
		# NPC 가 되던진 물건: 던진 사람이든 옆에 있던 사람이든 맞으면 넘어진다(줄 끊긴 인형 — GameView.knock_down).
		var shove: Vector3 = Vector3(velocity.x, 0, velocity.z).normalized() * NPC_HIT_PUSH + Vector3.UP * 1.0
		game.knock_down(victim_id, shove)
		feed(str(FEED_ICONS.get(kind, "bottle")), null, "%s의 반격! 쓰러짐" % str(projectile.get("npc_title", "NPC")), victim)
	else:
		if kind == "plush":
			# 인형은 아프지 않다 — 대신 얼굴을 푹 덮는다(앞이 안 보임).
			stun = 0.35
			_set_effect(victim_id, "blind", 1.6)
		stun_until[victim_id] = maxf(float(stun_until.get(victim_id, 0.0)), time + stun)
		if not victim.seated:
			var push := Vector3(velocity.x, 0, velocity.z).normalized()
			victim.knockback = push * clampf(1.2 + speed * 0.32, 1.2, 5.0)
		_drop_held(victim_id)
	# 임시 밸런스: 맞히면 스턴 시간만큼 소품 회수도 더 늦어진다. 점수 벌점은 팀 확정 전이다.
	object.available = time + session.room.settings.miss_cooldown + session.room.settings.hit_stun
	fx("stars", victim.eye_position() + Vector3.UP * 0.25, Vector3.UP, Color.WHITE, "thunk")
	if kind in FRAGILE and (bool(projectile.powered) or speed > BREAK_HIT_SPEED):
		_break(index, at, velocity, owner, victim, "")
		_projectiles.erase(projectile)
		return
	if kind == "capsule":
		_burst_capsule(index, at, owner, victim_id)
		_projectiles.erase(projectile)
		return
	if kind in FOOD:
		# [요청 ③] 음식은 맞으면 터져 없어진다(잠시 뒤 제자리에 새것).
		if not bool(projectile.get("npc", false)):
			feed("food", game.actors.get(owner), str(FOOD_FEED.get(kind, "음식 명중!")), victim)
		_splat_food(index, at, velocity)
		_projectiles.erase(projectile)
		return
	if not bool(projectile.get("npc", false)):
		feed(str(FEED_ICONS.get(kind, "bottle")), game.actors.get(owner), "얼굴 덮기!" if kind == "plush" else "명중 · 스턴", victim)
	# 맞고 튕겨 나와 아래로 떨어진다.
	projectile.velocity = Vector3(-velocity.x * 0.2, minf(velocity.y, 0.0), -velocity.z * 0.2)
	object.position = at

## 들고 있던 소품을 떨어뜨린다(맞았을 때). 손 높이에서 떨어지므로 보통은 안 깨진다.
func _drop_held(peer_id: int) -> void:
	var index: int = held(peer_id)
	var actor: PlayerView = game.actors.get(peer_id)
	if index < 0 or actor == null: return
	var forward: Vector3 = Basis(Vector3.UP, actor.rotation.y) * Vector3.FORWARD
	_launch(index, actor.eye_position() + forward * 0.35 + Vector3.DOWN * 0.3, forward * 0.8 + Vector3.UP * 1.2, peer_id, false)

# ─────────────────────────────── NPC 보복(방장) ───────────────────────────────

## 지금 테마에 보이는 NPC 들(펍 손님·바텐더, 오락실 직원). 테마가 바뀔 때만 다시 찾는다.
func _npcs() -> Array[Node3D]:
	if _npc_cache_theme != _theme_id:
		_npc_cache_theme = _theme_id
		_npc_cache.clear()
		for node in game.find_children("*", "Node3D", true, false):
			if node.get_script() == NpcIdle:
				_npc_cache.append(node as Node3D)
	var shown: Array[Node3D] = []
	for npc in _npc_cache:
		# [요청 ④] 트리 밖(테마 전환으로 지워질 차례)인 손님은 빼야 한다 — 트리 밖 노드는 is_visible_in_tree 가 true 일 수 있다.
		if is_instance_valid(npc) and npc.is_inside_tree() and npc.is_visible_in_tree():
			shown.append(npc)
	return shown


## from → to 사이에서 처음 닿는 NPC 와 닿은 자리. 없으면 빈 배열.
## NPC 몸 = 바닥(앉았으면 의자)에서 머리까지 세운 캡슐(반지름 NPC_RADIUS).
func _npc_on_path(from: Vector3, to: Vector3) -> Array:
	var best: Array = []
	var best_distance: float = INF
	for npc in _npcs():
		if bool(npc.get("reacting")):
			continue
		var base: Vector3 = npc.global_position
		var sitting: bool = bool(npc.get("seated"))
		var bottom: Vector3 = base + Vector3.UP * (0.55 if sitting else 0.25)
		var top: Vector3 = base + Vector3.UP * (1.35 if sitting else 1.6)
		var points := Geometry3D.get_closest_points_between_segments(from, to, bottom, top)
		if points[0].distance_to(points[1]) > NPC_RADIUS:
			continue
		var distance: float = from.distance_to(points[0])
		if distance < best_distance:
			best_distance = distance
			best = [npc, points[0]]
	return best


static func _npc_title(npc: Node3D) -> String:
	return str(NPC_TITLES.get(String(npc.name), "손님"))


## 소품이 NPC(바텐더·직원)를 맞혔다: NPC 가 물건을 받아 들고 화낸 뒤 던진 사람에게 되던진다.
## 되던진 물건은 피할 수 있고, 옆 사람이 대신 맞으면 그 사람이 쓰러진다.
func _hit_npc(projectile: Dictionary, npc: Node3D, at: Vector3) -> void:
	var index: int = projectile.index
	var object: Dictionary = objects[index]
	var owner: int = projectile.owner
	_projectiles.erase(projectile)
	fx("stars", npc.global_position + Vector3.UP * 1.95, Vector3.UP, Color.WHITE, "thunk")
	var offender: PlayerView = game.actors.get(owner)
	var title: String = _npc_title(npc)
	# 물건은 깨지지 않고 NPC 손에 잡힌다(되던질 수 있게). 그동안 아무도 못 집는다.
	object.holder = 0
	object.lying = false
	object.position = npc.call("hand_point")
	object.rest_at = now()
	if offender == null or offender.fallen:
		object.available = now() + 1.0
		_settle({"index": index}, Vector3(at.x, 0.0, at.z), Vector3.UP)
		return
	var mode: String = "throw"
	object.available = now() + NpcIdle.reaction_seconds(mode) + 0.5
	# 킬로그 글자에는 이모지를 넣지 않는다(글꼴에 없으면 네모로 보인다) — 화난 표시는 NPC 머리 위 그림으로.
	feed(str(FEED_ICONS.get(str(object.kind), "bottle")), offender, "%s 명중! 화났다" % title)
	var data := {"match_id": game.controller.state.match_id, "npc": String(game.get_path_to(npc)), "mode": mode, "target": owner}
	_play_npc_react(data)
	session.receive_game_event.rpc("npc_react", data)
	get_tree().create_timer(NpcIdle.ANGER_SECONDS + NpcIdle.THROW_RELEASE).timeout.connect(_npc_throw_back.bind(npc, index, owner, title))


## [요청 ④·⑥] 다트 몸 판정·허공 다트 정리에 쓰는 손님 몸들(지금 테마에 보이는 NPC 전부).
func npc_bodies() -> Array[Node3D]:
	return _npcs()


## [방장] 다트가 바텐더·직원 몸에 맞았다. "아야!" 말풍선 + 화내기(모든 화면 — npc_react 이벤트에 말을 실어 보낸다).
func npc_dart_hit(path: String, thrower_id: int) -> void:
	var npc := game.get_node_or_null(NodePath(path)) as Node3D
	if npc == null or bool(npc.get("reacting")):
		return
	var thrower: PlayerView = game.actors.get(thrower_id)
	var data := {"match_id": game.controller.state.match_id, "npc": path, "mode": "angry", "target": thrower_id,
		"say": NPC_HIT_LINES[randi() % NPC_HIT_LINES.size()]}
	_play_npc_react(data)
	session.receive_game_event.rpc("npc_react", data)
	feed("dizzy", thrower, "%s 몸에 다트! 화났다" % _npc_title(npc))


## 모든 화면: NPC 보복 몸짓을 튼다(판정은 방장).
func _play_npc_react(data: Dictionary) -> void:
	var npc := game.get_node_or_null(NodePath(str(data.get("npc", "")))) as Node3D
	if npc == null or not npc.has_method("react"):
		return
	npc.call("react", str(data.get("mode", "throw")), game.actors.get(int(data.get("target", 0))))
	# 다트에 맞았을 때 말풍선(방장이 고른 말 — 모든 화면이 같은 말을 띄운다).
	if game.name_plates != null and not str(data.get("say", "")).is_empty():
		game.name_plates.call("say", npc, str(data.say), 2.4, Color("ff6b6b"))


## [방장] 받아 든 물건을 던진 사람 가슴 쪽으로 포물선으로 되던진다(빠르기 일정 → 피할 수 있다).
func _npc_throw_back(npc: Node3D, index: int, target_id: int, title: String) -> void:
	if not is_instance_valid(npc) or index >= objects.size():
		return
	var object: Dictionary = objects[index]
	var target: PlayerView = game.actors.get(target_id)
	if int(object.holder) != 0 or is_flying(index) or float(object.get("broken", 0.0)) > 0.0:
		return
	var from: Vector3 = npc.call("hand_point")
	if target == null:
		_settle({"index": index}, Vector3(from.x, 0.0, from.z), Vector3.UP)
		return
	var aim: Vector3 = target.eye_position() + Vector3.DOWN * 0.4
	from = npc_release_point(npc, from, aim)
	var skip: Array[RID] = [target.get_rid()]
	var velocity: Vector3 = npc_throw_velocity(from, aim, skip)
	_launch(index, from, velocity, 0, false)
	_projectiles[-1]["npc"] = true
	_projectiles[-1]["npc_title"] = title
	object.available = now() + session.room.settings.miss_cooldown
	fx("sound", from, Vector3.ZERO, Color.WHITE, "whoosh")


## 되던질 물건을 놓는 자리: 손 위치를 머리 위 높이까지 올리고 상대 쪽으로 조금 내민다(바 윗면·테이블 위로 출발).
func npc_release_point(npc: Node3D, hand: Vector3, aim: Vector3) -> Vector3:
	var base: Vector3 = npc.global_position
	var lift: float = NPC_RELEASE_SEATED if bool(npc.get("seated")) else NPC_RELEASE_STAND
	var toward := Vector3(aim.x - base.x, 0.0, aim.z - base.z)
	var reach: Vector3 = toward.normalized() * NPC_RELEASE_REACH if toward.length() > 0.01 else Vector3.ZERO
	return Vector3(base.x + reach.x, maxf(hand.y, base.y + lift), base.z + reach.z)


## 되던지기 처음 속도: 빠르기 일정한 낮은 포물선부터 차례로 높여 보며 벽·바·테이블에 안 걸리는 첫 포물선.
## exclude = 미리 그릴 때 무시할 몸(맞힐 사람). 방장 물리(_step_projectiles)와 같은 중력이다.
func npc_throw_velocity(from: Vector3, aim: Vector3, exclude: Array[RID]) -> Vector3:
	var space := game.get_world_3d().direct_space_state
	var flat := Vector3(aim.x - from.x, 0.0, aim.z - from.z)
	var quickest: float = clampf(flat.length() / NPC_THROW_SPEED, 0.25, 1.2)
	var velocity := Vector3.ZERO
	for step in range(NPC_ARC_TRIES):
		var flight: float = lerpf(quickest, maxf(NPC_ARC_MAX_FLIGHT, quickest), float(step) / float(NPC_ARC_TRIES - 1))
		velocity = flat / flight
		velocity.y = (aim.y - from.y + 0.5 * GRAVITY * flight * flight) / flight
		if _arc_clear(space, from, velocity, flight, aim, exclude):
			return velocity
	return velocity


## 포물선이 상대 몸에 닿기 전에 벽·가구(충돌 층 1)에 걸리지 않는가.
func _arc_clear(space: PhysicsDirectSpaceState3D, from: Vector3, velocity: Vector3, flight: float, aim: Vector3, exclude: Array[RID]) -> bool:
	var last := from
	var t := NPC_ARC_STEP
	while t <= flight + NPC_ARC_STEP:
		var spot: Vector3 = from + velocity * t + Vector3.DOWN * (0.5 * GRAVITY * t * t)
		if spot.distance_to(aim) < NPC_ARC_ARRIVE:
			return true
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(last, spot, 1, exclude)).is_empty():
			return false
		last = spot
		t += NPC_ARC_STEP
	return true


func _break(index: int, at: Vector3, velocity: Vector3, owner: int, victim: PlayerView, reason: String) -> void:
	var object: Dictionary = objects[index]
	var kind: String = object.kind
	var time: float = now()
	object.broken = time + RESPAWN
	object.available = time + RESPAWN
	object.holder = 0
	object.position = object.home
	object.lying = false
	var thrower: PlayerView = game.actors.get(owner)
	# [요청 ③] 병이 깨지거나 잔이 쏟아지면 맞은 사람 + 바로 옆(FOOD_SPLASH_REACH m 안, 머리 높이 기준)에 있던 사람 화면에 술·음료가 튄다.
	# 맥주잔에 맞은 사람은 _hit_player 가 이미 묻혔다.
	if kind in ["bottle", "mug"]:
		for peer_id in game.actors:
			var near: PlayerView = game.actors[peer_id]
			if near == null or (kind == "mug" and near == victim): continue
			if near == victim or near.eye_position().distance_to(at) <= FOOD_SPLASH_REACH:
				_send_splat(int(peer_id), splat_look(object), _splat_side(near, velocity))
	if kind == "bottle":
		var tint: Color = [Color("3f9e5a"), Color("8a5a2b"), Color("4fa3c7")][int(object.slot) % 3]
		fx("glass", at, velocity * 0.3, tint, "glass")
		fx("splash", at, velocity * 0.2, Color("e8b84a") if session.room.settings.alcohol else Color("7fd8ff"), "")
	elif kind == "mug":
		# 나무 맥주잔은 깨지지 않는다 — 내용물만 쏟아지고(웅덩이) 툭 소리. 빈 잔은 치워졌다가 RESPAWN 초 뒤 채워져 돌아온다(위 broken 시각).
		fx("splash", at, velocity * 0.25, Color("e8b84a") if session.room.settings.alcohol else Color("7fd8ff"), "thunk")
		if victim != null: feed("broken", thrower, "맥주 세례!", victim)
		else: feed("broken", thrower, "맥주 와르르! · %s" % reason)
		return
	else:
		fx("wood", at, velocity * 0.3, Color.WHITE, "crack")
	var name: String = "병" if kind == "bottle" else "큐대"
	if victim != null: feed("broken", thrower, "%s 와장창!" % name, victim)
	else: feed("broken", thrower, "%s 와장창! · %s" % [name, reason])

## [요청 ③] 음식이 철퍽 터진다: 조각이 튀고(종류별 색) 소품은 잠시 사라졌다가 RESPAWN 초 뒤 제자리에 새것으로.
func _splat_food(index: int, at: Vector3, velocity: Vector3) -> void:
	var object: Dictionary = objects[index]
	var time: float = now()
	object.broken = time + RESPAWN
	object.available = time + RESPAWN
	object.holder = 0
	object.position = object.home
	object.lying = false
	fx("splash", at, velocity * 0.25, FOOD_TINT.get(object.kind, Color.WHITE), "pop")


## [요청 ③] 묻는 모양 이름(ui/screen_splat.gd LOOKS 키). 병·잔은 술 설정이면 맥주, 아니면 탄산음료.
func splat_look(object: Dictionary) -> String:
	var kind: String = object.kind
	if kind in ["bottle", "mug"]:
		return "beer" if session.room.settings.alcohol else "soda"
	return kind


## [요청 ③] 날아온 쪽: 맞은 사람 기준 왼쪽에서 왔으면 −1(왼쪽 화면에 크게) · 오른쪽 +1 · 정면 0.
static func _splat_side(victim: PlayerView, velocity: Vector3) -> int:
	var right: Vector3 = Basis(Vector3.UP, victim.rotation.y) * Vector3.RIGHT
	var flat := Vector3(velocity.x, 0, velocity.z)
	if flat.length() < 0.5: return 0
	var across: float = flat.normalized().dot(right)
	if absf(across) < 0.35: return 0
	# 오른쪽(+right)으로 날아가는 것은 왼쪽에서 온 것이다.
	return -1 if across > 0.0 else 1


## [방장 → 모두] 화면 묻음 알림. 맞은 사람 화면에서만 그려진다(_play_splat).
func _send_splat(victim_id: int, look: String, side: int) -> void:
	var data := {"match_id": game.controller.state.match_id, "victim": victim_id, "look": look, "side": side, "seed": randi()}
	_play_splat(data)
	session.receive_game_event.rpc("lounge_splat", data)


func _play_splat(data: Dictionary) -> void:
	if int(data.get("victim", 0)) != game.controller.local_peer_id: return
	if game.screen_splat == null: return
	game.screen_splat.splat(str(data.get("look", "")), int(data.get("side", 0)), int(data.get("seed", 0)))


## [방장] 카드 던지기 카드(2026-11-21, game/match/card_world.gd): 카드가 지나간 길(from → to) 가까이 놓인 병·잔·큐대를 깬다.
## 들고 있거나 이미 깨진 것·다른 테마 소품은 그대로. 깬 개수를 돌려준다(킬로그는 _break 가 적는다).
const CARD_SHATTER_RADIUS: float = 0.3
func shatter_on_path(from: Vector3, to: Vector3, owner: int) -> int:
	var broken: int = 0
	var time: float = now()
	for index in range(objects.size()):
		var object: Dictionary = objects[index]
		if str(object.kind) not in FRAGILE or int(object.holder) != 0 or time < float(object.get("broken", 0.0)) or not _in_theme(object):
			continue
		var at: Vector3 = object.position
		var closest: Vector3 = Geometry3D.get_closest_point_to_segment(at, from, to)
		if closest.distance_to(at) <= CARD_SHATTER_RADIUS:
			_break(index, at, (to - from).normalized() * 6.0, owner, null, "카드 던지기")
			broken += 1
	if broken > 0:
		_publish()
	return broken


## 캡슐이 터진다: 맞은 사람(없으면 1.6m 안 가장 가까운 사람)에게 안에 든 효과.
func _burst_capsule(index: int, at: Vector3, owner: int, target_id: int) -> void:
	var object: Dictionary = objects[index]
	var effect: String = str(object.get("effect", ""))
	if effect.is_empty(): effect = _arcade._pick_effect()
	if target_id == 0:
		var best: float = 1.6
		for peer_id in game.actors:
			var distance: float = (game.actors[peer_id] as PlayerView).eye_position().distance_to(at)
			if distance < best:
				best = distance
				target_id = int(peer_id)
	var color: Color = Looks.CAPSULE_COLORS[int(object.slot) % Looks.CAPSULE_COLORS.size()]
	fx("confetti" if effect == "confetti" else "sparks", at, Vector3.UP, color, "pop")
	var thrower: PlayerView = game.actors.get(owner)
	var target: PlayerView = game.actors.get(target_id)
	var text: String = str(Rules.EFFECT_TEXT.get(effect, "꽝!"))
	if target != null:
		_apply_effect(target_id, effect)
		feed("capsule", thrower, "캡슐 → " + text, target if target_id != owner else null)
	else:
		feed("capsule", thrower, "캡슐 펑! · %s · 아무도 없음" % text)
	_arcade.return_capsule(index)

func _apply_effect(peer_id: int, effect: String) -> void:
	var actor: PlayerView = game.actors.get(peer_id)
	match effect:
		"bighead": _set_effect(peer_id, "bighead", 9.0)
		"ink": _set_effect(peer_id, "ink", 4.5)
		"dizzy":
			stun_until[peer_id] = maxf(float(stun_until.get(peer_id, 0.0)), now() + 1.6)
			if actor != null: fx("stars", actor.eye_position() + Vector3.UP * 0.25, Vector3.UP, Color.WHITE, "")
		"confetti":
			if actor != null: fx("confetti", actor.eye_position() + Vector3.UP * 0.3, Vector3.UP, Color.WHITE, "fanfare")

func _set_effect(peer_id: int, name: String, seconds: float) -> void:
	if not effects.has(peer_id): effects[peer_id] = {}
	effects[peer_id][name] = now() + seconds

# ─────────────────────────────── 로그·효과 방송 ───────────────────────────────

## 킬로그 한 줄. who/target 은 PlayerView 나 MatchPlayer(없으면 null).
func feed(icon: String, who: Variant, text: String, target: Variant = null) -> void:
	game.controller.add_feed(game.controller.feed_entry(icon, _identity(who), text, _identity(target)))
	_feed_dirty = true

static func _identity(value: Variant) -> MatchPlayer:
	if value is PlayerView: return (value as PlayerView).identity
	if value is MatchPlayer: return value
	return null

## 보이기만 하는 효과(파편·폭죽·소리). 방장이 정하고 모두의 화면에서 각자 재생한다.
func fx(kind: String, at: Vector3, push: Vector3, tint: Color, sound: String) -> void:
	var data := {"match_id": game.controller.state.match_id, "kind": kind, "at": at, "push": push, "tint": tint, "sound": sound}
	_play_fx(data)
	session.receive_game_event.rpc("lounge_fx", data)

func _play_fx(data: Dictionary) -> void:
	if DisplayServer.get_name() == "headless": return
	var at: Vector3 = data.get("at", Vector3.ZERO)
	var kind: String = str(data.get("kind", ""))
	if kind != "sound": BurstFx.spawn(self, kind, at, data.get("push", Vector3.ZERO), data.get("tint", Color.WHITE))
	# 건드리기: 이름이 같은 방 노드를 찾아 흔든다(_shake). 묶음 그리기로 숨은 도형은 못 흔든다 — static_batch.gd NO_BATCH.
	var wobble: String = str(data.get("wobble", ""))
	if not wobble.is_empty():
		var pub: Node = game.table.get_node_or_null("Pub")
		var target := pub.find_child(wobble, true, false) as Node3D if pub != null else null
		if target != null:
			if not _wobble_base.has(target): _wobble_base[target] = target.rotation
			_wobbles[target] = _time
	var sound: String = str(data.get("sound", ""))
	# 볼륨은 각자의 "물건 소리"(Preferences.BUS_PROPS 버스)가 건다.
	if not sound.is_empty():
		Sfx.play_at(self, sound, at, PROP_SOUND_DB, randf_range(0.92, 1.08), Preferences.BUS_PROPS)

# ─────────────────────────────── 네트워크 ───────────────────────────────

func _publish() -> void:
	var time: float = now()
	# [2026-11-26 멀티 지연 줄이기] 바뀐 게 없으면 보내지 않는다. 가만히 놓인 소품 23개를 초당 10번
	# 내보내느라 사람당 91KB/s(전체 전송량의 83%)가 나갔고, 이 길은 reliable 이라 중계를 거치면
	# 꾸러미 하나가 늦을 때마다 뒤가 전부 밀려 끊김으로 느껴졌다.
	# 비교는 "남은 초"로 바꾸기 전 원본 값으로 한다 — 환산한 값(to_public)은 시간이 흘러 늘 달라지므로
	# 오락실도 원본(claw·gacha·hoop)을 본다.
	var signature: Array = [objects, music, _intoxication_steps(), stun_until, effects,
		_arcade.claw, _arcade.gacha, _arcade.hoop]
	if signature != _sent_state or time - _sent_at >= RESEND_SECONDS:
		_sent_state = signature.duplicate(true)
		_sent_at = time
		# [2026-12-04 렉·핑] 라운지 스냅샷은 전용 길(NetworkSession.receive_lounge_state · reliable 채널 4)로 보낸다.
		# 경기·카드 이벤트(채널 0)와 같은 줄에 서면, 큰 꾸러미 한 조각이 늦을 때 다트·카드 소식까지 같이 멈춘다.
		session.receive_lounge_state.rpc(public_state())


## 취기는 1 단계를 35초에 걸쳐 줄인다 — 방장·손님 화면이 같이 돌린다(손님은 방장 스냅샷이 오면 그 값으로 맞춘다).
func _decay_intoxication(delta: float) -> void:
	for peer_id in intoxication: intoxication[peer_id] = maxf(0, float(intoxication[peer_id]) - delta / 35.0)


## "바뀌었나" 비교용 취기(INTOXICATION_STEP 로 반올림). 마시기·카드 나누기처럼 크게 바뀌면 바로 다르게 나온다.
func _intoxication_steps() -> Dictionary:
	var steps: Dictionary = {}
	for peer_id in intoxication: steps[peer_id] = snappedf(float(intoxication[peer_id]), INTOXICATION_STEP)
	return steps


## 지금 라운지 상태를 보낼 모양으로 만든다. 시각은 모두 "남은 초 · 몇 초 전"으로 바꾸고
## (컴퓨터마다 시계가 다르다) 바뀌지 않는 항목(FIXED_FIELDS)은 뺀다.
func public_state() -> Dictionary:
	var time: float = now()
	var public_objects: Array = []
	for object: Dictionary in objects:
		# 만들 때 정해져 바뀌지 않는 항목은 빼고 보낸다(받는 쪽도 _add_prop 으로 똑같이 갖고 있다).
		var copy: Dictionary = object.duplicate()
		for field in FIXED_FIELDS: copy.erase(field)
		copy.available = maxf(0, float(copy.available) - time)
		copy.broken = maxf(0, float(copy.get("broken", 0.0)) - time)
		copy.rest_at = time - float(copy.get("rest_at", time))
		copy.erase("return_at")
		# 마신 시각도 "몇 초 전"으로 보낸다(컴퓨터마다 시계가 달라 그대로 보내면 다른 화면에서 마시는 몸짓이 안 나온다).
		if copy.has("drank"): copy.drank = time - float(copy.drank)
		# 기본값과 같은 항목은 뺀다(DEFAULT_FIELDS — 받는 쪽이 되돌린다).
		for field: String in DEFAULT_FIELDS:
			if copy.has(field) and copy[field] == DEFAULT_FIELDS[field]: copy.erase(field)
		# 날아가는 중이면 지금 속도도 보낸다 → 손님 화면이 다음 꾸러미까지 포물선으로 이어 그린다(2026-12-05).
		var projectile: Dictionary = _projectile_of(public_objects.size())
		if not projectile.is_empty(): copy.fly = projectile.velocity
		public_objects.append(copy)
	var data := {"match_id": game.controller.state.match_id, "objects": public_objects, "music": music, "intoxication": intoxication,
		"stun": {}, "effects": {}, "arcade": _arcade.to_public()}
	# 시각/스턴 시간은 남은 초로 전달한다. 컴퓨터마다 다른 단조 시계를 공유하지 않는다.
	for id in stun_until: data.stun[id] = maxf(0, float(stun_until[id]) - time)
	for id in effects:
		var list: Dictionary = {}
		for name in effects[id]: list[name] = maxf(0.0, float(effects[id][name]) - time)
		data.effects[id] = list
	return data

func _receive_event(kind: String, data: Dictionary) -> void:
	if int(data.get("match_id", -1)) != game.controller.state.match_id: return
	if kind == "lounge_sound":
		play_click()
		return
	if kind == "lounge_fx":
		_play_fx(data)
		return
	if kind == "npc_react":
		_play_npc_react(data)
		return
	if kind == "lounge_splat":
		_play_splat(data)
		return
	if kind != "lounge": return
	var time: float = now()
	# 방장은 바뀌는 값만 보낸다(FIXED_FIELDS 는 내 쪽에 이미 있다) → 통째로 바꾸지 않고 덮어쓴다.
	# 방장이 지운 값(마시는 중·내려놓을 자리)도 따라 지워야 하므로 먼저 비운다.
	var incoming: Array = data.objects
	# 날던 소품은 바꾸기 전 예측 자리를 기억해 둔다 → 새 자리와의 차이를 _fly_error 에 더해 화면에서 툭 끊기지 않게 녹인다.
	# (새 꾸러미의 자리부터 다시 그리면 그 프레임만 앞으로 못 나가 멈칫했다 — 2026-12-05 측정)
	var predicted: Dictionary = {}
	for index in range(mini(objects.size(), incoming.size())):
		if objects[index].has("fly"): predicted[index] = _predict_flight(objects[index])
	for index in range(mini(objects.size(), incoming.size())):
		var object: Dictionary = objects[index]
		object.erase("drank")
		object.erase("set_down")
		object.erase("fly")
		# 빠진 항목 = 기본값(보내는 쪽이 DEFAULT_FIELDS 와 같아서 뺐다).
		for field: String in DEFAULT_FIELDS: object[field] = DEFAULT_FIELDS[field]
		for key: String in incoming[index]:
			object[key] = incoming[index][key]
		object.available = time + float(object.available)
		object.broken = time + float(object.broken) if float(object.get("broken", 0.0)) > 0.0 else 0.0
		object.rest_at = time - float(object.get("rest_at", 0.0))
		if object.has("drank"): object.drank = time - float(object.drank)
		# 날아가는 소품: 받은 시각부터 포물선을 이어 그린다(_predict_flight).
		if object.has("fly"):
			object.fly_at = _time
			if predicted.has(index):
				var error: Vector3 = (_fly_error.get(index, Vector3.ZERO) as Vector3) + (predicted[index] as Vector3) - (object.position as Vector3)
				_fly_error[index] = error if error.length() < 1.5 else Vector3.ZERO
		else: object.erase("fly_at")
	music = data.music
	intoxication = data.intoxication
	for id in data.stun: stun_until[int(id)] = time + float(data.stun[id])
	effects.clear()
	for id in data.get("effects", {}):
		var list: Dictionary = {}
		for name in data.effects[id]: list[name] = time + float(data.effects[id][name])
		effects[int(id)] = list
	_arcade.from_public(data.get("arcade", {}))

# ─────────────────────────────── 보이기(모든 화면) ───────────────────────────────

func _process(delta: float) -> void:
	if game == null: return
	_time += delta
	var time: float = now()
	# 마시는 몸짓은 병을 든 사람에게만 아래에서 다시 넣는다.
	for view: PlayerView in game.actors.values():
		view.drink_pose = 0.0
		if view._rig != null:
			view._rig.mug_weight = 0.0
			# [요청 ⑤] 쥐는 자리 값은 맥주잔 기본값으로 되돌려 두고, 소품을 든 사람만 아래에서 다시 넣는다.
			var grip: RefCounted = view._rig._layer.prop_grip
			if grip != null:
				grip.handle = PropGrip.HANDLE
				grip.wide = false
				grip.hold_up = Vector3.UP
	for index in range(mini(objects.size(), visuals.size())):
		var object: Dictionary = objects[index]
		var visual: Node3D = visuals[index]
		visual.visible = _in_theme(object) and time >= float(object.get("broken", 0.0))
		# [요청 ⑤] 든 사람이 바뀐 순간 = 집어 드는 순간. 지금(집기 전) 자세에서 손으로 올라오기 시작한다.
		var holder_id: int = int(object.holder)
		if int(_held_by.get(index, 0)) != holder_id:
			if holder_id == 0: _let_go[index] = int(_held_by.get(index, 0))
			else: _let_go.erase(index)
			_held_by[index] = holder_id
			_sway.erase(index)
			if holder_id != 0: _grabs[index] = {"from": visual.global_transform, "at": time, "holder": holder_id}
			else: _grabs.erase(index)
		if not visual.visible: continue
		var actor: PlayerView = game.actors.get(int(object.holder))
		if actor != null:
			var progress: float = drink_progress(object, time)
			actor.drink_pose = progress
			# [요청 ⑤] 내 화면이 1인칭이면 내 몸은 안 보이니(렌더 층) 경기 세계의 소품도 숨기고
			# 1인칭 손(game.gd _animate_hand → first_person_hand_view.hold_prop)이 같은 소품을 손에 쥐어 보여 준다.
			var mine: bool = actor.identity != null and actor.identity.peer_id == game.controller.local_peer_id
			if mine and game.first_person_prop_hand():
				visual.visible = false
				continue
			if object.kind == "mug" and actor._rig != null and actor._rig._layer.prop_grip != null:
				var carry := actor._model.to_global(Vector3(0.15,actor.eye_position().y-actor.global_position.y-0.39,-0.38))
				var base := carry
				if object.has("set_down"):
					base = carry.lerp(object.set_down,smoothstep(0.38,0.61,progress))
				var grasp := 1.0
				if object.has("set_down"):
					grasp -= smoothstep(0.92,1.0,progress)
				visual.global_transform = _picked_mug(actor._rig, index, MugMotion.place(actor,actor._rig,base,progress,grasp))
			elif mine and game.first_person_view():
				# 1인칭인데 3D 손이 없는 실행(헤드리스 · 2D 손 설정): 예전처럼 카메라 기준 자리에 둔다.
				# 몸 기준 쥐기(_hold_frame)는 몸 각도가 0.05초마다만 바뀌어 화면에서 소품이 떨린다(2026-11-26 깜빡임 수정 유지 —
				# tests/test_lounge_props.gd "고개를 돌려도 손에 든 병은 화면에서 제자리").
				visual.transform = _held_transform(actor, progress)
			elif actor._rig != null and actor._rig._layer.prop_grip != null and HOLDS.has(object.kind):
				visual.global_transform = _hold_frame(actor, index, object, progress, delta)
			else:
				visual.transform = _held_transform(actor, progress)
			continue
		var target: Vector3 = object.position
		var spin: float = float(object.get("spin", 0.0))
		# 날아가는 중(2026-12-05 끊김 수정 — 위 _fly_error 설명): 방장은 물리 걸음 사이를 섞고, 손님은 포물선을 이어 그린다.
		var speed: float = -1.0
		if session.is_host():
			var projectile: Dictionary = _projectile_of(index)
			if not projectile.is_empty():
				target = (projectile.get("prev", target) as Vector3).lerp(object.position, Engine.get_physics_interpolation_fraction())
				speed = (projectile.velocity as Vector3).length()
		elif object.has("fly"):
			target = _predict_flight(object)
			speed = (object.fly as Vector3).length()
		if speed >= 0.0:
			# 날기 시작했다(손에서 놓음) → 지금 보이는 자리와의 차이를 기억해 두고 녹인다. 새 꾸러미가 올 때는 _receive_event 가 더한다.
			# 손에서 막 떠난 순간은 0.8m 안쪽만 이어 준다(1인칭으로 숨겨 들고 있던 소품은 예전 자리가 남아 있어 그쪽에서 끌려오면 안 된다).
			if not _fly_seen.has(index):
				var gap: Vector3 = visual.position - target
				_fly_error[index] = gap if gap.length() < 0.8 else Vector3.ZERO
				_fly_seen[index] = true
				var thrower: PlayerView = game.actors.get(int(_let_go.get(index, 0)))
				if thrower != null and speed > THROWN_SPEED and not thrower.fallen: thrower.play_throw()
				_let_go.erase(index)
			var error: Vector3 = (_fly_error.get(index, Vector3.ZERO) as Vector3) * exp(-delta * FLY_ERROR_FADE)
			_fly_error[index] = error
			visual.position = target + error
			_shown_spin[index] = float(_shown_spin.get(index, spin)) + delta * minf(speed, 14.0) * 1.6
			spin = _shown_spin[index]
		else:
			if _fly_seen.has(index):
				_fly_seen.erase(index)
				_fly_error.erase(index)
			var spot: Vector3 = target if visual.position.distance_to(target) > 1.5 else visual.position.lerp(target, minf(1.0, delta * 20.0))
			if visual.position != spot: visual.position = spot
			# 내려앉으면 방장이 정한 각도로 살며시 맞춘다(따로 돌리던 각도에서 툭 바뀌지 않게).
			if _shown_spin.has(index):
				var settle: float = lerp_angle(float(_shown_spin[index]), spin, minf(1.0, delta * 12.0))
				if absf(angle_difference(settle, spin)) < 0.01: _shown_spin.erase(index)
				else:
					_shown_spin[index] = settle
					spin = settle
		var turn := Vector3.ZERO
		if bool(object.get("lying", false)):
			turn = Vector3(0, float(object.slot) * 1.3, PI / 2)
		elif object.kind == "cue" and object.position == object.home:
			turn = Vector3(0, 0, 0.12)
		elif speed >= 0.0 or spin > 0.0 or _shown_spin.has(index):
			turn = Vector3(spin, 0, 0)
		# 가만히 있는 소품에는 같은 값을 다시 넣지 않는다(넣을 때마다 소품 부품 자리와 그림자를 다시 셈한다).
		if visual.rotation != turn: visual.rotation = turn
	# 장난 효과: 왕머리.
	for peer_id in game.actors:
		var view: PlayerView = game.actors[peer_id]
		view.head_scale = 1.9 if effect_left(int(peer_id), "bighead") > 0.0 else 1.0
	if _arcade_room != null: _arcade_room.show_state(_arcade, time, delta)
	_shake()
	for index in range(_jukebox_lights.size()):
		# 펍에서는 무지개 대신 호박색 ~ 붉은색 사이만 천천히 오간다(2026-12-18 "네온이라 눈이 아프다"). 오락실은 무지개.
		var hue: float = fmod(_time * 0.12 + index * 0.18, 1.0)
		var color := Color.from_hsv(0.055 + 0.05 * sin(hue * TAU), 0.7, 1.0) if _arcade_room == null else Color.from_hsv(hue, 0.75, 1.0)
		_jukebox_lights[index].albedo_color = color
		_jukebox_lights[index].emission = color
		_jukebox_lights[index].emission_energy_multiplier = 1.6 if music.playing else 0.5
	if _audio != null:
		var audible: bool = music.playing and str(music.video).is_empty()
		if audible and not _audio.playing: _audio.play()
		if not audible and _audio.playing: _audio.stop()
		# 내 음악 볼륨은 Music 버스가 건다(설정에서 움직이면 바로 바뀐다) — 여기서는 주크박스 자체 볼륨만.
		_audio.volume_db = linear_to_db(maxf(0.0001, float(music.volume)))
	if bridge != null:
		bridge.state = music.duplicate()
		bridge.state.volume = float(music.volume) * Preferences.music * Preferences.master

## 건드린 물건 흔들기: 점점 줄어드는 사인(종은 딸랑, 통은 덜컹). 끝나면 원래 회전으로 돌아간다.
func _shake() -> void:
	# 테마를 바꾸면 방이 다시 만들어져 예전 노드가 지워진다 → 타입 없이 꺼내 살아 있는지 먼저 본다.
	for key: Variant in _wobbles.keys():
		if not is_instance_valid(key):
			_wobbles.erase(key)
			_wobble_base.erase(key)
			continue
		var target := key as Node3D
		var age: float = _time - float(_wobbles[target])
		var base: Vector3 = _wobble_base[target]
		if age >= WOBBLE_SECONDS:
			target.rotation = base
			_wobbles.erase(target)
			continue
		var fade: float = 1.0 - age / WOBBLE_SECONDS
		target.rotation = base + Vector3(sin(age * 31.0), 0, cos(age * 27.0)) * WOBBLE_ANGLE * fade * fade


## 건드리면 소리 나고 흔들리는 물건(도면 v3). node = 방(pub_game.tscn) 안 노드 이름(art/pub/room/*.gd 가 붙인 이름 — 지도 art/pub/room/README.md).
## theme: -1 = 두 테마 모두, 0 = 펍만(오락실에서는 바·럼주통 그림이 빠진다). at = 바라봐야 하는 자리(손 닿는 높이).
static func touch_spots() -> Array[Dictionary]:
	var bar: AABB = TableView.BAR_BOX
	var spots: Array[Dictionary] = [
		{"node": "Bell", "at": Vector3(bar.end.x - 0.25, 1.2, bar.position.z + 0.55), "sound": "ding", "text": "종 울리기 · 딩!", "theme": 0},
		{"node": "Keg", "at": TableView.KEG_AT + Vector3(0.5, 0.75, 0), "sound": "thunk", "text": "생맥주 통 두드리기", "theme": 0},
		{"node": "Gramophone", "at": TableView.SIDE_TABLE_AT + Vector3(0, 0.8, 0), "sound": "pop_up", "text": "축음기 나팔 톡 건드리기", "theme": -1},
	]
	for i in range(TableView.BARRELS.size()):
		spots.append({"node": "RumBarrel_%d" % (i + 1), "at": TableView.BARRELS[i] + Vector3(0, 0.75, 0),
			"sound": "thunk", "text": "럼주통 두드리기 · 통통", "theme": 0})
	return spots


## 병 마시기 진행(0~1). 마지막 한 모금에서 DRINK_SECONDS 가 지났거나 병이 아니면 0.
func drink_progress(object: Dictionary, time: float) -> float:
	if object.kind not in DRINKS or not object.has("drank"): return 0.0
	var progress: float = (time - float(object.drank)) / DRINK_SECONDS
	return progress if progress > 0.0 and progress < 1.0 else 0.0


## [요청 ⑤] 손에 쥔 소품 자세(3인칭 — 남의 화면, 내가 3인칭 카메라일 때). 오른손도 여기에 맞춰 뻗는다.
##   1) 들고 다니는 자리: HOLDS.hand(몸 기준)에 집는 점이 오게, HOLDS.tilt 만큼 기울여 둔다.
##   2) 마실 때(병): 집는 점이 입 앞으로 올라가고 병 윗부분이 얼굴 쪽으로 넘어간다(CharacterRig.drink_curve 박자 — 머리·몸짓과 같은 박자).
##   3) 무게감: 손 자리를 용수철로 따라가게 해 걷거나 돌 때 살짝 뒤처졌다 따라온다. 뒤처진 쪽 반대로 소품 윗부분이 기운다.
##   4) 집는 순간(_grabs): 손이 먼저 소품까지 뻗은 뒤 같이 올라온다.
## 결과 자세를 캐릭터 손 IK(character_prop_grip.gd: mug_frame·handle·wide·hold_up)에 넘기면 손이 소품의 집는 점에 붙는다.
func _hold_frame(actor: PlayerView, index: int, object: Dictionary, progress: float, delta: float) -> Transform3D:
	return _hold_frame_for(actor._rig, actor._model, actor.eye_position().y - actor.global_position.y, index, object, progress, delta)


## 쥐기 자세 본체. motion = 몸짓 도구, model = 캐릭터 모델, eye_y = 발에서 눈까지 높이.
func _hold_frame_for(motion: CharacterMotion, model: Node3D, eye_y: float, index: int, object: Dictionary, progress: float, delta: float) -> Transform3D:
	var spec: Dictionary = HOLDS[object.kind]
	var body: Basis = model.global_basis.orthonormalized()
	var grasp: Vector3 = spec.grasp
	var hand: Vector3 = model.to_global(spec.hand + Vector3(0, eye_y, 0))
	var prop_basis: Basis = body * Basis.from_euler(spec.tilt)
	var curve: Vector2 = CharacterRig.drink_curve(progress)
	if curve.x > 0.0:
		# 병: 손이 입 앞 13cm 로 올라오고(병목 길이만큼), 병 윗부분이 얼굴(+Z) 쪽으로 최대 약 100° 넘어간다.
		var mouth: Vector3 = MugMotion.mouth(motion)
		hand = hand.lerp(mouth + body * Vector3(0.02, 0.03, -0.13), curve.x)
		var tip: float = curve.x * 0.35 + curve.y * 1.4 + sin(progress * 38.0) * 0.04 * curve.y
		prop_basis = prop_basis.slerp(body * Basis(Vector3.RIGHT, tip), curve.x)
	# 무게감 용수철(가벼울수록 단단하고 덜 감쇠 → 통통, 무거울수록 무르고 많이 감쇠 → 느릿).
	var weight: float = float(spec.weight)
	var state: Array = _sway.get(index, [])
	if state.is_empty() or (state[0] as Vector3).distance_to(hand) > 0.6:
		state = [hand, Vector3.ZERO]
	var step: float = minf(delta, 1.0 / 30.0)
	var stiffness: float = lerpf(340.0, 140.0, weight)
	var damping: float = lerpf(12.0, 24.0, weight)
	var velocity: Vector3 = state[1] + ((hand - state[0]) * stiffness - state[1] * damping) * step
	var lag: Vector3 = (state[0] + velocity * step - hand).limit_length(SWAY_LIMIT * (1.0 - curve.x * 0.8))
	_sway[index] = [hand + lag, velocity]
	var lean := Basis.IDENTITY
	if lag.length() > 0.002:
		# 잡은 점 아래쪽이 뒤처지는 진자처럼, 윗부분은 움직이는 쪽(뒤처진 쪽 반대)으로 기운다.
		lean = Basis(lag.cross(Vector3.UP).normalized(), minf(0.28, lag.length() * lerpf(5.0, 2.0, weight)))
	var basis: Basis = (lean * prop_basis).orthonormalized()
	var frame := Transform3D(basis, hand + lag - basis * grasp)
	# 집어 드는 몸짓: 손 무게(reach)를 먼저 올리고, 그다음 소품이 원래 자리에서 손 자리로 포물선을 그린다.
	var reach: float = _grab_reach(index)
	if reach >= 0.0:
		frame = _grab_frame(index, frame)
		_sway[index] = [frame * grasp, Vector3.ZERO]
	else:
		reach = 1.0
	# 캐릭터 손 IK 에 넘긴다(맥주잔과 같은 통로). 엄지는 소품 축 방향 — 병을 기울이면 손목도 같이 돈다.
	var grip: RefCounted = motion._layer.prop_grip
	grip.handle = grasp
	grip.wide = bool(spec.wide)
	grip.hold_up = (motion._layer.get_skeleton().global_basis.inverse() * frame.basis.y).normalized()
	motion.mug_frame = frame
	motion.mug_weight = reach
	# 스켈레톤 수정기가 이번 프레임 값으로 손을 뻗게 바로 넣는다(CharacterMotion._process 가 먼저 돌았어도 1프레임 늦지 않게).
	grip.mug_frame = frame
	grip.mug = reach
	return frame


## 집어 드는 중이면 손이 소품으로 뻗은 정도(0~1), 아니면 -1.
func _grab_reach(index: int) -> float:
	if not _grabs.has(index): return -1.0
	var t: float = (now() - float(_grabs[index].at)) / GRAB_SECONDS
	if t >= 1.0:
		_grabs.erase(index)
		return -1.0
	return smoothstep(0.0, GRAB_REACH, t)


## 집어 드는 중인 소품 자리: 있던 자리에서 손에 드는 자리(held)로.
func _grab_frame(index: int, held: Transform3D) -> Transform3D:
	var grab: Dictionary = _grabs[index]
	var lift: float = smoothstep(GRAB_REACH * 0.7, 1.0, (now() - float(grab.at)) / GRAB_SECONDS)
	var from: Transform3D = grab.from
	return Transform3D(from.basis.orthonormalized().slerp(held.basis.orthonormalized(), lift), from.origin.lerp(held.origin, lift) + Vector3.UP * sin(PI * lift) * GRAB_ARC)


## 맥주잔도 다른 소품처럼 손을 뻗어 집는다(2026-12-20 — 예전에는 잔을 쥐는 순간 손이 51cm 튀었다).
func _picked_mug(motion: CharacterMotion, index: int, held: Transform3D) -> Transform3D:
	var reach: float = _grab_reach(index)
	if reach < 0.0:
		return held
	var frame: Transform3D = _grab_frame(index, held)
	motion.mug_frame = frame
	motion.mug_weight = reach
	motion._layer.prop_grip.mug_frame = frame
	motion._layer.prop_grip.mug = reach
	return frame


## 손에 든 소품 자리. 평소엔 오른손 앞(몸 방향만 따른다).
## 마시는 중엔 입 앞으로 올라오며 고개 각도를 따라가고, 병목이 얼굴 쪽으로 기울며 꿀꺽할 때 살짝 흔들린다.
func _held_transform(actor: PlayerView, progress: float) -> Transform3D:
	var curve: Vector2 = CharacterRig.drink_curve(progress)
	# 내 캐릭터면 1인칭 카메라 기준 자리(FIRST_PERSON_MOUTH), 남이면 3인칭으로 보기 좋은 입 앞.
	var mine: bool = actor.identity != null and actor.identity.peer_id == game.controller.local_peer_id
	# [2026-11-26 사용자 "병 집어들면 깜빡깜빡거려"] 몸 각도는 조작 전송 주기(GameView.MOTION_INTERVAL 0.05초)에만
	# 갱신되는데 화면은 매 프레임 그려진다 → 내 손의 소품을 몸 각도로 놓으면 마우스를 돌릴 때 화면만 돌고 소품은
	# 0.05초마다 끊겨 따라와, 눈앞 0.7m 에서 수십 픽셀씩 되돌아가며 떨린다. 내 것은 카메라와 같은 시선 각도를 쓴다.
	var angles: Vector2 = game.look_angles()
	var yaw: float = angles.x if mine else actor.rotation.y
	var aim: float = angles.y if mine else actor.pitch
	var look: float = (aim + curve.y * PlayerView.DRINK_LOOK_UP) * curve.x
	var frame := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, look)
	var tip: float = curve.x * 0.6 + curve.y * (DRINK_TIP - 0.6) + sin(progress * 38.0) * 0.05 * curve.y
	var mouth: Vector3 = FIRST_PERSON_MOUTH if mine else MOUTH_OFFSET
	return Transform3D(frame * Basis(Vector3.RIGHT, tip), actor.eye_position() + frame * HOLD_OFFSET.lerp(mouth, curve.x))


func intoxication_amount(peer_id: int) -> float:
	return minf(1, float(intoxication.get(peer_id, 0)) / 5.0) * session.room.settings.intoxication if session.room.settings.alcohol else 0.0

func play_click() -> void:
	if _sfx == null: return
	_sfx.cue("hit")
	_sfx.volume_db = CLICK_SOUND_DB

func _demo_loop() -> AudioStreamWAV:
	# 링크를 고르기 전 들을 수 있는 자체 생성 4초 루프. 외부 음원을 포함하지 않는다.
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = 88200
	var data := PackedByteArray()
	data.resize(176400)
	for index in range(88200):
		var time: float = float(index) / 22050
		var beat: float = fmod(time, 0.5)
		var note: float = [220.0, 261.63, 329.63, 293.66][int(time) % 4]
		var sample: float = sin(TAU * note * time) * exp(-beat * 8) * 0.12 + sin(TAU * 60 * time) * exp(-beat * 28) * 0.18
		data.encode_s16(index * 2, int(sample * 32767))
	wav.data = data
	return wav

func _recolor(node: Node, arcade: bool) -> void:
	# 배치된 런타임 메시도 인스턴스 재질로 바꾼다. 생성물과 공유 원본 재질은 수정하지 않는다.
	if node is MeshInstance3D and node.material_override is StandardMaterial3D:
		if not _base_materials.has(node): _base_materials[node] = node.material_override
		var base: StandardMaterial3D = _base_materials[node]
		if arcade and ARCADE_PALETTE.has(base.resource_name):
			var tinted: StandardMaterial3D = base.duplicate()
			tinted.albedo_color = Color(ARCADE_PALETTE[base.resource_name])
			if ARCADE_GLOW.has(base.resource_name):
				tinted.emission = Color(ARCADE_GLOW[base.resource_name])
			node.material_override = tinted
		else: node.material_override = base
	elif node is MeshInstance3D and node.owner != null and node.owner.scene_file_path.begins_with(ROUNDHOUSE_DIR):
		# 펍으로 돌아올 때는 방 그림을 새로 만들므로 걷을 덮개가 없다 — 펍 색(art/pub/pub_colors.gd)이 칠한 면을 지우지 않게 건너뛴다.
		if arcade: _recolor_surfaces(node)
	if node is Light3D:
		if not _base_lights.has(node): _base_lights[node] = [node.light_color, node.light_energy]
		node.light_color = Color("a58cff") if arcade else _base_lights[node][0]
		node.light_energy = float(_base_lights[node][1]) * (0.55 if arcade else 1.0)
	for child in node.get_children(): _recolor(child, arcade)


## 라운드하우스 GLB 메시(2026-11-08 Codex 묶음 1 v2 — 안락의자·낮은 탁자·축음기·화분 등 오락실에도 남는 가구).
## 재질이 material_override 가 아니라 메시 면(surface)마다 붙어 있고, 원래 색(청록 가죽·월넛)이 바탕 그림에 구워져 있다.
## 오락실: 팔레트에 있는 재질 면만 복제 재질로 덮는다(공유 원본은 고치지 않는다).
func _recolor_surfaces(mesh_node: MeshInstance3D) -> void:
	if mesh_node.mesh == null: return
	for surface in range(mesh_node.mesh.get_surface_count()):
		var base := mesh_node.mesh.surface_get_material(surface) as StandardMaterial3D
		if base != null and ARCADE_PALETTE.has(base.resource_name):
			mesh_node.set_surface_override_material(surface, _arcade_variant(base))


## 오락실용 복제 재질. 구워진 청록·갈색 그림에 자두·남색을 그냥 곱하면 거의 검게 뭉개지므로,
## 바탕 그림을 회색 명암판(_neutral_shade)으로 바꾸고 그 평균이 팔레트 색이 되게 색을 곱한다 → 나뭇결·가죽 명암은 남는다.
## 노멀·거칠기·금속성·UV 는 원본 그대로다. 그림을 읽지 못하면(화면 없는 시험 등) 바탕 그림만 빼고 팔레트 단색.
func _arcade_variant(base: StandardMaterial3D) -> StandardMaterial3D:
	if _arcade_variants.has(base): return _arcade_variants[base]
	var tinted := base.duplicate() as StandardMaterial3D
	var target: Color = Color(ARCADE_PALETTE[base.resource_name])
	var shade: Dictionary = _neutral_shade(base.albedo_texture)
	if shade.is_empty():
		tinted.albedo_texture = null
		tinted.albedo_color = target
	else:
		# 셰이더는 선형 공간에서 (그림 × 색)을 곱한다 → 색(선형) = 팔레트(선형) / 명암판 평균(선형).
		var linear: Color = target.srgb_to_linear()
		var mean: float = float(shade.mean)
		tinted.albedo_texture = shade.texture
		tinted.albedo_color = Color(linear.r / mean, linear.g / mean, linear.b / mean).linear_to_srgb()
	_arcade_variants[base] = tinted
	return tinted


## 바탕 그림 → 회색(밝기만) 그림 + 그 평균 밝기(선형). 실패하면 빈 사전.
static func _neutral_shade(texture: Texture2D) -> Dictionary:
	if texture == null: return {}
	var image := texture.get_image()
	if image == null or image.is_empty(): return {}
	image = image.duplicate() as Image
	if image.is_compressed() and image.decompress() != OK: return {}
	image.clear_mipmaps()
	image.convert(Image.FORMAT_L8)
	# 평균: 16×16 으로 줄여(란초스 = 넓은 범위 평균) 256칸만 더한다 — 768×768 칸을 하나씩 더하면 느리다.
	var small := image.duplicate() as Image
	small.resize(16, 16, Image.INTERPOLATE_LANCZOS)
	var total := 0.0
	for y in range(16):
		for x in range(16):
			total += small.get_pixel(x, y).srgb_to_linear().r
	image.generate_mipmaps()
	return {"texture": ImageTexture.create_from_image(image), "mean": maxf(total / 256.0, 0.02)}
