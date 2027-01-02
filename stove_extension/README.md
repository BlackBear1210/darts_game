# 스토브 연결 파일

스토브 PC SDK 를 Godot 에서 부르게 잇는 작은 DLL 이에요. 산 사람인지 확인하고, 국내에서 꼭 보여 줘야 하는 이용 시간 알림을 받아요.

**평소 개발에는 필요 없어요.** 스토브판이 아니면 게임은 이 폴더를 읽지 않아요. 팀원은 아무것도 깔지 않아도 돼요.

| 파일 | 내용 |
|---|---|
| `src/` | C++ 소스 (`StoveClient`) |
| `bin/` | 다 만든 연결 파일. `BaseSDK.dll` 은 git 에 없어요 |
| `build.py` | DLL 만들기 |
| `export_stove.py` | 스토브판 내보내기 |
| `../다트-/app/stove_gate.gd` | 게임을 켤 때 확인하는 화면. `app/boot.gd` 가 스토브판에서만 불러요 |

## 1. DLL 다시 만들기 (C++ 코드를 고친 사람만)

1. Visual Studio 2022 Build Tools 에서 **MSVC x64/x86 빌드 도구**와 **Windows 11 SDK** 를 깔아요.
2. [스토브 SDK 내려받기](https://developers.onstove.com/en/docs/stove-studio/integration/pcsdk-docs/pcsdk-gameengine/pcsdk-native/pcsdk-native-download)에서 `StovePCSDK_Full_C_3.5.3.0_x64.zip` 을 받아 `sdk/` 에 풀어요. `sdk/Include/stove_api.h` 가 있어야 해요.
3. `python build.py`

## 2. 시험하기

1. `stove_keys.example.cfg` 를 `다트-/app/stove_keys.cfg` 로 복사하고 게임 번호와 키를 넣어요.
2. 스토브 앱을 켜고 로그인해요.
3. 에디터에서는 실행 인자에 `-- --stove` 를 넣고 켜요. SDK 는 스토브 앱에서 켠 게임에서만 끝까지 동작해요.
4. 스토브 앱 없이 하는 자동 시험: `tests/test_stove_gate.gd`

## 3. 스토브판 내보내기

`python export_stove.py --godot <Godot 4.8 경로>` → `stove_extension/build/game/` 폴더를 통째로 올려요. exe 만 보내면 켜지지 않아요.

- 구매 확인과 **인터넷 방(EOS)** 이 같이 들어가요. 그래서 에픽 플러그인과 키도 있어야 해요. 준비하는 법은 [사용법](../eos_test/사용법.md)에 있어요.
- 출시판(`LIVE`)은 에픽 SDK 의 고지 폴더가 있어야 만들어져요. 넣는 법도 [사용법](../eos_test/사용법.md)에 있어요.
- Godot 의 내보내기 창에서 "Stove Client" 를 바로 누르지 마세요. 인터넷 방과 연결 파일이 빠져요.
- 결과를 게임 폴더(`다트-`) 안에 두지 않아요. 에디터가 연결 파일을 찾아 평소 개발 때도 읽어요.

## 4. 클라우드 세이빙 (출시 전에 스토브 스튜디오에서)

[게임 서비스] > [클라우드 세이빙]에 이렇게 등록해요. 스토브가 토큰 파일을 계정마다 보관해서, PC 를 바꿔도 토큰이 남아요.

| 칸 | 값 |
|---|---|
| 기본 경로 | `($APPDATA_ROAMING)` |
| 상세 경로 | `DARTY\saves\stove\($MEMBER_NO)` |
| 저장 대상 파일 | 확장자 지정 `cfg` (백업 파일은 빼요) |

**등록하기 전에 꼭 확인할 것:** `($MEMBER_NO)` 는 스토브 **회원번호**이고, 게임이 폴더 이름으로 쓰는 것은 SDK 가 주는 **GameUserId** 예요. 두 번호가 같다는 말이 스토브 문서에 없어요. 다르면 클라우드가 빈 폴더를 봐서 토큰이 올라가지 않아요.
1. 진짜 게임 번호로 켠 뒤 `%APPDATA%\DARTY\saves\stove\` 안의 폴더 이름을 봐요(옷을 사거나 한 판을 끝내면 생겨요).
2. 그 숫자가 내 스토브 회원번호와 같은지 스토브(store.support@smilegate.com)에 물어봐요.
3. 다르면 출시 전에 폴더 이름 정하는 법을 고쳐요. 계정을 나누지 않고 `DARTY\saves` 전체를 올리면 안 돼요. 한 PC 에서 계정을 바꿀 때 남의 옛 저장이 새 저장을 덮을 수 있어요.

출시한 뒤에는 이 경로를 바꾸지 않아요. 런처가 플레이어의 저장 파일을 지울 수 있어요. ([스토브 안내](https://developers.onstove.com/docs/stove-studio/release/game-services/cloud-save))

## 지킬 것

- `stove_keys.cfg` 와 스토브 SDK 파일은 올리지 않아요. 저장소가 공개예요.
- 출시할 때는 `environment="LIVE"` 로 바꿔요.
- `StoveClient.State` 순서를 바꾸면 `stove_gate.gd` 의 `State` 도 같이 바꿔요.
- SDK 는 `stove_gate.gd` 의 `_exit_tree` 에서 끝내요. `app/quick_exit.gd` 가 그 뒤에 게임을 바로 끝내서 DLL 쪽 정리는 불리지 않아요.

## 아직 안 한 것

- 스토브 앱이 없는 PC 에서 켜면 "스토브에서 확인하지 못했어요" 가 늦게(이 PC 에서 0.4초~88초) 떠요. SDK 가 앱을 부르는 주소를 여는 동안 화면이 멎어요. 앱이 있는 PC 에서도 그런지는 아직 몰라요
- 진짜 게임 번호와 스토브 앱으로 하는 시험 (산 계정, 안 산 계정, 앱을 끈 때)
- **Signature Verifier**: 파는 게임은 꼭 넣어야 해요. 출시판에만 넣으라고 해서 게임 번호를 받은 뒤 넣어요.
- 스토브의 고도용 공식 SDK 가 나오면 이 폴더 대신 쓸지 정하기
