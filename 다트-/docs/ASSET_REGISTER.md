# 에셋 출처·고지 기록

게임 프로젝트(`다트-/`) 안에 들어가는 에셋의 출처를 적는다. **새 외부 에셋(모델·텍스처·폰트·음원·플러그인)을 넣을 때는 이 표에 한 줄을 먼저 추가한다.**
비상업용·출처 불명 에셋은 배포물에 넣지 않는다. 이 문서는 법적 무위험 보증서가 아니다.

## 현재 등록부 (2026-10-25, 10-31 갱신)

| 항목 | 경로 | 출처·제작 방법 | 외부 에셋 | 비고 |
|---|---|---|---|---|
| 펍 환경 | `art/pub/pub.tscn`, `art/pub/pub_builder.gd` | 아스트라 AI 도움으로 작성한 GDScript 도형 조합 | 아니오 | 외부 3D 파일·텍스처·로고 없음 |
| 플레이어·봇 캐릭터 | `art/characters/rigged/approved_character.glb` (2026-11-19 부터. 예전 `character_library.glb` 는 2026-12-21 에 지움 — 원본은 `character_assets/reference_character_20261105/`) | 팀 캐릭터 시트 기준 Tripo 생성 후 Blender 로 다듬고 리깅(v18). 게임 모션은 `character_assets/.../game_ready_v19/build_game_motions.py` 로 추가 | 아니오 | 텍스처 없이 단색 재질. Tripo 생성물 이용 조건은 팀 확인 필요 |
| 펍 NPC(손님·바텐더) | `art/characters/` | 디자인 문서의 비율로 만든 매개변수 모델 | 아니오 | 참고 이미지 임포트 없음 |
| 다트판(아트) | `art/pub/pub_builder.gd`, `art/board_spec.gd` | 표준 규격 수치 + 팀 `BoardLayout` 비율 | 아니오 | 기존 판 이미지 없음 |
| 쇼케이스 효과음 | `art/showcase/synth_audio.gd` | 사인파·난수 즉석 합성 | 아니오 | 녹음·샘플 없음 |
| 경기 효과음 녹음 (2026-12-21) | `art/audio/pack/*` 85개 가운데 녹음을 다듬은 것 (규칙: `art/audio/sfx_table.gd`) | **CC0** — OpenGameArt: rubberduck(100 CC0 metal and wood SFX · 100 CC0 SFX · 100 CC0 SFX #2 · 25 CC0 bang / firework SFX · 40 CC0 water / splash / slime SFX · 75 CC0 breaking / falling / hit SFX · 80 CC0 creature SFX) · Kenney(54 Casino sound effects · 50 RPG sound effects) · expl0it3r(Applause in a large hall or church) · antumdeluge(Balloon Sounds) · aeva(BOING!) · starninjas(Crowd Shouting) · supergeek(Do you remember laughter?) · nocturnalvanguard(Group giggling) · silly-sound-effects(uah) · ferk(Girly Scream, 여러 조건 중 CC0 선택) | 예 | 잘라 내기 · 크기 맞추기 · 섞기를 했다. CC0 라 표기 의무는 없지만 남긴다 |
| 경기 효과음 합성 (2026-12-21) | `art/audio/sfx_synth.gd`(실행 중) · `art/audio/pack/` 의 my_turn · high_score · bust · spell_draw · spell_hit(2026-12-26 왕머리 주문) · fin_pick · fin_squeak · fin_stretch · fin_raspberry · fin_fuse · fin_whistle · fin_fall · fin_clap · fin_cluck · fin_chick · fin_ufo · fin_beam · fin_ta_da · fin_shutter · fin_coo · fin_boss · fin_slip · fin_grow · fin_shrink · fin_whistle_tune · fin_choir · fin_spring_3 | 수식으로 직접 만든 소리 | 아니오 | 녹음·샘플 없음 |
| 태클 카드 그림 (2026-12-21) | `art/cards/card_tackle.webp` | 게임 속 캐릭터 두 명을 자세 잡아 찍고 배경을 그려 합침 | 아니오 | 외부 그림 없음 |
| 벌칙 · 축하 소품 47개 (2026-12-21) | `art/props/finale/*.res` · 읽는 곳 `art/props/carved_models.gd` → `game/match/finale/finale_props.gd` | 앞 · 옆 · 위 윤곽 도면을 그려 파이썬으로 깎고(정점 색, 2026-12-24 면을 이어 다시 구움) Godot 메시로 구웠다. 원본 도면과 깎는 코드는 저장소 밖 `DARTY_프로젝트/DARTY_마무리_소리_속도_2026-12-21/7_소품_깎기/` | 아니오 | 외부 3D 파일 · 텍스처 없음. 그림자 · 빛기둥 · 빨간 고리는 `finale_props.gd` 가 그린다. 원점과 방향은 아래 "마무리 소품 모델" 표 |
| 다트 · 병 · 맥주잔 부품 11개 (2026-12-24, 면을 이어 다시 구움) | `art/props/faceted/*.res` · 쓰는 곳 `game/dart/dart.tscn` · `game/lounge/prop_looks.gd` | 원래 부품의 크기를 재서 8각 · 10각 도형으로 Claude 가 코드로 다시 짬 | 아니오 | 외부 모델 · 텍스처 없음. 병 · 잔의 재질은 원래 GLB 것 |
| 새 의상 14개와 무늬 옷 (2026-12-24) | `art/characters/outfit_hats.gd` · `outfit_extras.gd` · `outfit_shirts.gd` · `character_cloth.gdshader` | 코드로 짠 도형과 셰이더 무늬(Claude) | 아니오 | 실제 상표 · 로고 없음. 옷 주름은 팀 캐릭터 상의에 직접 구움 |
| 게임 아이콘 (2027-01-01) | `icon.png` | 다트가 꽂힌 과녁. 코드로 그린 도형(Claude) | 아니오 | 외부 그림 없음. 예전 `icon.svg` 는 Godot 기본 그림이라 지움 |
| 화면 글꼴 — 주아(Jua) (2026-11-29) | `art/fonts/Jua-Regular.ttf` (+ `OFL.txt`, 안내 `art/fonts/README.md`) · 연결 `ui/lounge_style.gd` `FONT_FILES` · `use_everywhere()` | 배달의민족(우아한형제들) 디자인 · Google Fonts 배포본(`google/fonts` `ofl/jua`) | 예 (**SIL OFL 1.1** — 상업 게임 동봉 가능) | **배포물에 저작권 줄 + `OFL.txt` 동봉** · 글꼴만 따로 판매 금지 · 수정 배포 시 이름 변경. fsType 0(임베딩 제한 없음). 주아에 없는 글자(●▲■◆ ×·화살표·드문 음절)는 OS 글꼴(맑은 고딕)로 대체 표시. 로고 영문은 OS 글꼴(Impact 계열) 그대로 |
| 칠판 글꼴 — 나눔손글씨 펜(Nanum Pen Script) (2026-12-04) | `art/fonts/NanumPenScript-Regular.ttf` (+ `OFL_NanumPenScript.txt`, 안내 `art/fonts/README.md`) · 연결 `ui/lounge_style.gd` `FONT_FILES["chalk"]` → `art/pub/chalk_guide.gd` | NHN(네이버)·산돌커뮤니케이션 디자인 · Google Fonts 배포본(`google/fonts` `ofl/nanumpenscript`) | 예 (**SIL OFL 1.1** — 상업 게임 동봉 가능) | **예약 글꼴 이름(Nanum·NanumPen 등) 있음** → 글꼴 파일을 고쳐 내면 이름 변경. 그대로 쓰는 지금은 해당 없음. 저작권 줄 + OFL 전문 동봉(`export_presets.cfg` include_filter `art/fonts/*.txt`). fsType 0. SHA-256 6f0d1ab2… |
| 캐릭터 V08 원본 | 저장소 `output/character_v08/` | 팀원 블렌더 작업 | 별도 확인 | 게임 리소스 아님(Godot 프로젝트 밖) |
| 엔진 | Godot 4.8.stable.official.6b1d9928d | 공식 배포본 | 예 (MIT + 구성요소) | 아래 고지 참고 |
| 펍 가구 41종 (도면 v3, 2026-10-31 · 안 쓰는 메시 40개는 2026-12-21 에 지움, 목록은 `작업기록/2026-12-21_벌칙축하_효과음_첫화면_정리.md`) | `art/vendor/rg_poly/meshes/*.res` (굽기: `rg_poly_baker.gd`, 목록: `rg_poly_catalog.gd`) | **RG Poly** — Kitchen & Restaurant Pack · Medieval Megapack (itch.io Creator Bundle Vol.1, 다른 작업자가 전달한 `에셋.zip`) | 예 (**CC0** — 묶음 안내 `plan.txt` 기준. zip 안에는 라이선스 파일이 없어 itch.io 팩 페이지에서 한 번 더 확인할 것) | 원본 `.glb`·텍스처는 저장소에 넣지 않는다. 쓰는 모델만 면마다 한 색(정점 색, 펍 팔레트로 당김)으로 구운 메시만 넣었다. 목록·측정값: `docs/MAP_PLAN_2026-10-31.md` |
| 네온 오락실 소품 21종 + 펍 냉장고 병 (방 넓히기 v4, 2026-10-31 늦은 밤) | `art/vendor/rg_poly/meshes/*.res` (주스 가게·인형뽑기 코너: `game/lounge/arcade/arcade_room.gd`) | **RG Poly** — Cartoon City Massive Pack(차양·다이너 의자·컵·병조림·오리 인형·화분·휴지통) · Kitchen & Restaurant Pack(과일·우유·음료 캔·싱크대·금속 선반·와플·그릇) — 같은 `에셋.zip` | 예 (**CC0** — 위 행과 같은 근거, itch.io 팩 페이지 재확인 필요) | 원본은 저장소 밖. 오락실용은 팔레트 당김 0~0.15(원래 만화 색 유지). 음료 캔 4색은 빨간 몸통만 바꿔 구웠다(`SODA_COLORS`). 상표·실제 제품 모델 없음(캔·우유팩은 무지) |
| 사용자가 고른 RG Poly 모델 47종 (펍 서빙·오락실 매점, 2026-11-08 밤) | `art/vendor/rg_poly/meshes/*.res` (목록: `rg_poly_catalog.gd` 2026-11-08 묶음 · 쓰는 곳: `art/pub/room/*.gd`(펍 방 모듈) · `art/pub/pub_service.gd` · `art/pub/npc_idle.gd` · `game/lounge/arcade/arcade_room.gd`) | **RG Poly** — Kitchen & Restaurant Pack(축음기 Gramophone · 시가 · 커피 머신 · 토스터 · 전자레인지 2색 · 캔 음료 5색 · 접시 · 음식 13 · 접시째 요리 6 · 음식 봉투 · 커피잔 2 · 소스·양념 4 · 피클 병 · 서랍장 4 · 금속 진열대 2 · 조리대) · Cartoon City Massive Pack(A형 카페 간판) — 같은 `에셋.zip`, 디자인 담당이 에셋 구경판(`DARTY_프로젝트/에셋구경`, `고른_모델.txt`)에서 고름 | 예 (**CC0** — 위 행과 같은 근거) | 원본은 저장소 밖(구운 메시만). 팔레트 당김 0~0.15(구경판에서 본 색 유지), 펍 전자레인지만 0.6(펍 벽돌색·크림). 상표·실제 제품 없음(캔은 무지). 시가 연기·불씨는 코드 입자(`art/pub/cigar_smoke.gd`) |
| 펍 만화 그림 — 벽 포스터 3장 (2026-11-08. 창 밖 층 4장 `window_*` 은 2026-11-16 3D 거리로 바꾸며 지움) | `art/pub/pictures/poster_*.svg` | 디자인 담당 요청으로 Claude 가 도형·선(SVG path)으로 직접 그린 오리지널 그림. 참고 이미지·외부 그림 없음 | 아니오 | 글자("180!", "CHEERS!", "LUCKY!")도 글꼴 없이 선으로 그렸다. 실존 브랜드·캐릭터·로고 없음 |
| 창 밖 3D 거리 모델 48종 — 건물 25 · 차 7 · 가로등 2 · 나무·덤불 6 · 화분 2 · 분수·벤치·소화전·우체통·휴지통·매점 (2026-11-16) | `art/vendor/rg_poly/meshes/street_*.res` (목록: `rg_poly_catalog.gd` `street_models` · 쓰는 곳: `art/pub/street_outside.gd`) | **RG Poly** — Cartoon City Massive Pack(같은 `에셋.zip`). 누운 건물 폴더(Building_2·3·19)는 굽는 도구가 세워서 구움(`stand_up`) | 예 (**CC0** — 위 RG Poly 행과 같은 근거) | 원본은 저장소 밖(구운 메시만). 색 당김 0 — 밤 색은 셰이더 `art/pub/street_night.gdshader`. 간판 글자·상표 없음 |
| 라운드하우스 펍 가구 9종 — 묶음 1 v2 (2026-11-08) | `art/environments/roundhouse/pub/<이름>/<이름>.glb` — sofa · armchair · side_table · gramophone · curtain_pair · plant_small · plant_medium · plant_large · coat_rack | 디자인 담당 요청으로 **OpenAI Codex** 가 만든 스크립트가 모양(결정적 코드)과 PBR 텍스처(시드 고정 절차 생성)를 만들었다. Claude 가 생성기(`art/pub/game_room_builder.gd`, 2026-11-17부터 `art/pub/room/room_kit.gd` `_model`)에 연결 | 아니오 (묶음 `asset_rights_manifest.csv`: external_assets=none) | 출처 기록 = 묶음 안 `asset_rights_manifest.csv`(Codex 스크립트가 쓴 AI 사용 기록이다. 법적 보증이 아니다). 원본 묶음은 바탕화면 `DARTY_프로젝트/디자인_2026-11-08_v2/`. 파일 SHA-256 은 `2026-11-08_DARTY_모델통합_파일목록.csv` 와 일치 확인 |
| 라운드하우스 오락실 7종 — 묶음 2 (2026-11-08) | `art/environments/roundhouse/arcade/<이름>/<이름>.glb` — arcade_cabinet_a · arcade_cabinet_b · prize_showcase · arcade_bench · plush_dart · plush_dice · plush_card | 위와 같음(Codex 결정적 스크립트 · 절차 UV/PBR). 연결: `game/lounge/arcade/arcade_room.gd` | 아니오 (manifest external_assets=none) | 원본 묶음 `DARTY_프로젝트/디자인_2026-11-08_묶음2/`. 오락기 화면 글자·간판 글자는 게임이 Label3D 로 얹는다(모델 안에 상표 없음) |
| 라운드하우스 손 소품 7종 — 묶음 3 (2026-11-08) | `art/environments/roundhouse/common/props/<이름>/<이름>.glb` + 래퍼 `art/props/<kind>.tscn` — bottle · mug · ball · cue · hoop_ball · plush · capsule | 위와 같음(Codex 결정적 스크립트 · 외부 입력 없는 절차 PBR. plush 는 묶음 2 인형을 다시 씀). 연결: `game/lounge/prop_looks.gd` | 아니오 (manifest external_assets=none) | 원본 묶음 `DARTY_프로젝트/디자인_2026-11-08_묶음3/`. 병 라벨은 게임이 글자(SODA/PUB)를 얹는다 |

### 마무리 소품 모델 (2026-12-21)

단위 m, 위 +y, **정면 -z**. 색은 정점에 들어 있고, 메시 표면의 이름이 마감 번호다(0 무광 · 1 반들 · 2 빛남 · 3 유리 · 4 쇠, `art/characters/outfit_clay.gd`).
"몸 좌표" = 캐릭터가 가만히 선 자세에서 발밑이 0 인 좌표. 뼈에 달 때 그대로 `wear(뼈, 소품)` 하면 제자리에 붙는다.

| 이름 | 무엇 | 원점 · 방향 |
|---|---|---|
| hammer · glove · lattice | 뿅망치 · 그것을 쥔 장갑 · 늘어나는 가위팔 | 손잡이 쥐는 곳. 가위팔은 아래 끝에서 위로 1m(노드 배율로 늘린다) |
| bump · star3d | 혹 · 머리 위를 도는 별 | 혹 = 정수리, 별 = 가운데 |
| pump · pump_handle | 바람 펌프 · 손잡이 | 바닥 가운데. 손잡이만 위아래로 움직인다 |
| cannon · cannon_wheels | 포신 · 포가와 바퀴 | 포신 = 받침 축(포구 -z), 바퀴 = 바퀴 축(높이 0.42) |
| pie · pie_crate · big_pie · cream_mound · cherry_top | 크림파이 · 쌓아 둔 상자 · 대형 파이 · 크림 산 · 체리 | 파이 크림은 -z 쪽. 대형 파이 = 크림 높이 가운데(뒤집힌 채). 크림 산 = 바닥(가운데 1.02 위로 머리가 나온다) |
| cream · cream_small · cream_face · puddle | 몸 · 얼굴 옆에 붙는 크림 · 얼굴 크림 · 바닥 크림 | 붙은 자리(-z 가 바깥). 얼굴 크림 = 머리 뼈 몸 좌표. 바닥 크림 = 바닥 |
| rail · rail_chair · belt | 바닥 레일 · 과녁 등받이 의자 · 안전띠 | 바닥 가운데. 의자 앉는 면 0.52. 안전띠는 의자 좌표 |
| chicken_hood · chicken_body · chicken_tail · chicken_sleeve · chicken_wing · chicken_foot | 닭 옷 | 몸 좌표(머리 · 가슴 · 골반 · 위팔 · 아래팔 · 발). 팔과 발은 오른쪽 것을 뒤집어 왼쪽에 쓴다 |
| egg · egg_top · egg_bottom · chick | 알 · 깨진 껍데기 위아래 · 병아리 | 바닥 가운데 |
| ufo · tag | 고물 UFO · 반품 꼬리표 | UFO = 아래 구멍. 꼬리표 = 가운데, 앞면 -z |
| plinth · cloth · pigeon · pigeon_wing · dropping | 동상 받침 · 천 · 비둘기 · 날개 · 똥 자국 | 받침 윗면 0.55, 이름판은 +z 쪽. 날개 = 어깨에서 +x. 똥 = 이마, -z 가 바깥 |
| carpet · rug | 레드 카펫 · 둥근 깔개 | 카펫 = 가까운 끝에서 -z 로 7m. 깔개 = 가운데 |
| shades · crown · wing · champagne | 선글라스 · 왕관 · 천사 날개 · 샴페인 병 | 선글라스 = 머리 뼈 몸 좌표. 왕관 = 테 아래 가운데. 날개 = 어깨 뒤에서 +x |
| foam · foam_beard · foam_mound | 튀는 거품 · 거품 수염과 모자 · 거품 산 | 덩이 가운데 · 머리 뼈 몸 좌표 · 바닥 |

### 카드에서 튀어나오는 물건 49개 · 왕머리 마법 (2026-12-26)

- `game/match/cast/props_*.gd` 가 실행 때 코드로 빚는다. 연기 · 먹물 셰이더와 얼룩 그림(`art/fx/cast_fx.gd` · `puff_smoke` · `paint_splat`)도 코드다. 외부 모델 · 그림 · 소리는 없다(AI 사용: Claude 작성 코드).
- 왕머리 카드의 지팡이(`card_gear.gd`) · 마법진과 빛줄기(`spell.gd` · `magic_circle` · `spell_ribbon`)도 코드다.

### 라운드하우스 모델 그림 줄이기 (2026-12-04)

- 라운드하우스 23종(`art/environments/roundhouse/**/*.glb`) 안에 넣어 둔 그림 327장을 **768px → 512px** 로 줄였다(모양·머티리얼·애니메이션은 그대로, 그림 바이트만).
  이유: 그래픽 메모리 실측에서 이 23종이 **469MB**(첫 화면 텍스처의 절반)를 썼다 → 줄인 뒤 165MB. 첫 화면 전체 1,794MB → 1,504MB(2GB 그래픽카드 기준).
- 파일 해시가 바뀌었다 → 묶음 `asset_rights_manifest.csv`·`2026-11-08_DARTY_모델통합_파일목록.csv` 의 SHA-256 과 더는 같지 않다(출처·권리는 그대로).
  같은 모델을 다시 받을 때는 512px 로 만들어 달라고 한다(`docs/개발_주의사항_렉과_핑.md` §4). 원래 파일은 Git 기록(이 변경 직전 커밋)에 있다.

### 라운드하우스 모델 그림 나눠 쓰기 (2026-12-29)

- 라운드하우스 23종 안의 그림 330장에서 겹치는 것을 빼 151장을 `art/environments/roundhouse/_textures/` 로 옮겼다. 그림 바이트는 그대로이고, 출처와 권리는 위 표의 23종과 같다(외부 자산 없음).
- GLB 파일 해시가 또 바뀌었다. 그림이 든 이전 파일은 Git 기록(이 변경 직전 커밋)에 있다.

### 에셋 묶음(`에셋.zip`, 2026-10-31) 쓰는 규칙

- **RG Poly 팩(CC0)** 만 게임에 넣는다. CC0 라 출처 표기 의무는 없지만 위 표에 남긴다.
- **EmaceArt 팩**(Food & Packaging, Analog Memory)은 라이선스상 원본 재배포 금지 → 공개 저장소에 넣지 않는다.
- 실존 브랜드·영화 포스터·게임기(Atari·C64·SNES·GameBoy 등) 모양 모델은 쓰지 않는다.
- 묶음에 있는 다른 팩을 새로 쓸 때도 이 표에 한 줄 먼저 추가하고 라이선스 파일을 확인한다.

저장소 밖의 `디자인_레퍼런스/`, `캐릭터_예시안_v1·v2/`, 기획 PDF·PNG·HTML은 런타임 리소스가 아니다. 재배포 권리를 확인한 것으로 간주하지 않는다. **ref1·ref2 원본 이미지는 AI에 첨부하지 않는다.**

## Godot 고지

Godot는 MIT 라이선스로 상업 게임에 쓸 수 있지만, 배포물 안에 엔진과 구성요소의 저작권·라이선스 고지가 있어야 한다.
고지 텍스트는 실행 중인 엔진에서 `Engine.get_license_text()`, `Engine.get_copyright_info()`, `Engine.get_license_info()`로 얻는다.
아트 쇼케이스의 CREDITS 버튼이 이 방식으로 보여 준다. 게임은 첫 화면 오른쪽 아래 **크레딧 → 라이선스 전문**에서 보여 준다(글 = `lobby/credits.gd`). **외부 에셋을 새로 넣으면 이 표와 그 파일을 같이 고친다.**

- [Godot 라이선스](https://godotengine.org/license/) · [라이선스 준수 안내](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html)

## 스팀 사전 출시 저작권 점검 (2026-12-04)

사용자 요청 "스팀에 사전 출시하려니 저작권 문제 없는지". 아래는 확인한 사실과 **팀이 직접 확인해야 하는 것**이다(법률 자문 아님).

| 항목 | 상태 | 할 일 |
|---|---|---|
| 글꼴 주아·나눔손글씨 펜 | OFL 1.1 — 게임에 넣어 팔아도 됨 | 고지 파일은 내보내기에 들어가게 했다(위 표). 스팀 빌드 폴더에 `licenses/` 로도 꺼내 두기 · 크레딧 화면에 두 줄 |
| 운영체제 글꼴(맑은 고딕·Impact) | 게임에 **넣지 않고** 실행 중 컴퓨터에 있는 것을 빌려 씀 → 재배포 아님 | 스팀 덱·리눅스에는 없다 → 기호·드문 글자·로고 글씨가 다른 글꼴로 보인다. 로고를 그림으로 굳혀 스토어 이미지에 쓸 때 Impact 를 쓰면 상업 라이선스 확인 필요 |
| `art/fonts/darty_logo.ttf` | 코드(`lounge_style.gd`)는 찾지만 **파일이 없다** → 지금은 Impact 계열 운영체제 글꼴 | 로고 글꼴을 넣을 거면 라이선스 확인 후 이 표에 등록 |
| RG Poly 모델(CC0) | CC0 — 표기 의무 없음 | zip 안에 라이선스 파일이 없다 → itch.io 팩 페이지 화면을 캡처해 `docs/` 에 남기기 |
| EmaceArt 팩 | 재배포 금지 → 게임에 없음(확인) | 계속 넣지 않기 |
| 캐릭터(Tripo 생성 → Blender 수정) | **위험 높음 · 팀 확인 필요**. Tripo 도움말: 무료 플랜으로 만든 모델은 상업 이용 불가(약관 5.2.1, 무료 사용자 출력물 권리는 Tripo 소유). 유료 플랜이면 상업 이용 가능 | 생성할 때 **유료 플랜 계정이었는지** 결제 기록·생성 날짜로 확인. 무료였다면 유료 플랜에서 다시 만들거나 직접 모델링으로 교체 |
| AI 로 만든 그림·모델·코드(아스트라/GPT 이미지 카드 그림, Codex 라운드하우스 모델, Claude 작성 SVG·코드) | 스팀은 금지하지 않지만 **스팀웍스 콘텐츠 설문에 "사전 생성 AI 콘텐츠"로 밝혀야 한다**(상점 페이지에 표시). 2026-01 개정으로 플레이어가 보는 결과물이 대상 | 설문에 카드 그림·3D 모델·포스터를 적는다. 게임 실행 중 AI 생성(실시간)은 없음 |
| Godot 엔진 고지 | MIT — 고지 필요 | 첫 화면 크레딧에 넣었다(2027-01-01). 에픽 온라인 서비스 SDK 안에 든 다른 프로그램의 고지 파일은 아직 없다 → SDK 를 받은 압축 파일에서 확인 |
| 실존 브랜드 | 모델·포스터·캔에 상표 없음(위 표) | 새 소품도 같은 규칙 |
| 이름 "DARTY" | 상표 검색 안 함 | 스팀 페이지 열기 전에 KIPRIS(한국)·USPTO 등에서 게임 분류(9·41류) 검색 |
| 음주 묘사 | 스팀 콘텐츠 설문의 성인 콘텐츠/연령 등급 항목 | 설문에 음주 묘사 표시 · 국가별 등급(한국 게임물관리위원회 자율등급 등) 확인 |

## 출시 전에 따로 정할 것

- 배포 zip 에 글꼴 고지(`art/fonts/OFL.txt`·`OFL_NanumPenScript.txt`, 저작권 줄) 넣기 — 2026-12-04 부터 내보내기(include_filter)에 `art/fonts/*.txt` 가 들어간다.
- DARTY / The Social Club 이름과 로고의 상표 사용 가능성(검색·등록 안 함).
- 팀원 작업물·AI 생성 서비스·외부 에셋의 상업 이용·재배포 조건.
- 판매 국가·스토어의 연령 등급(음주 묘사 포함)과 정책.
- 계정·서버가 들어간 뒤의 개인정보·보안 요구사항.
