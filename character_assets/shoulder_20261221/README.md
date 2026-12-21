# 어깨 · 팔 자료 (2026-12-21)

팔을 들면 겨드랑이 천이 날개처럼 늘어나던 것을 고치는 자료다. 결과물은 `다트-/art/characters/character_shoulder_data.res` 하나이고, 읽는 곳은 `다트-/art/characters/character_shoulders.gd` 다. 옷과 몸의 모양 · 색 · 그림은 바꾸지 않는다(정점의 뼈 무게와, 팔을 든 자세의 보정만 담는다).

## 언제 다시 만드나

- `Top_01` 상의(기본 · 준 · 솜 · 온)의 정점이나 기본 캐릭터 팔의 정점이 바뀌었을 때. 정점 수가 다르면 게임은 이 자료를 쓰지 않고 예전 모양으로 나온다.

## 만드는 법

저장소 맨 위 폴더에서, 빈 작업 폴더 `<작업>` 과 그 안의 `<작업>/draft` 를 만들고 차례로 돌린다. `<작업>` 은 전체 경로로 적는다. numpy 가 필요하다.

1. `godot --headless --path 다트- --script <전체 경로>/dump_tops.gd -- <작업>` → `dump0.json` ~ `dump3.json`
2. `godot --headless --path 다트- --script <전체 경로>/dump_arms.gd -- <작업>` → `bodyarms.json`
3. `python weights.py <작업>` → `draft/top0.json` ~ `top3.json` (상의의 새 뼈 무게. 소매는 위팔이 아니라 `jx_sh_full` 에 붙는다)
4. `python shapes.py <작업> 0` … `3` → `draft/shapes0.bin` ~ `shapes3.bin`, `keys.json` (팔 방향 10개마다 상의 보정. 네 개를 동시에 돌려도 된다)
5. `python base_arm.py <작업>` → `draft/base_arm.json` (기본 캐릭터의 원래 팔 + 준 · 솜 · 온 팔의 뼈 무게 + 소매 속으로 오므릴 살. `dump0.json` 도 읽는다)
6. `godot --headless --path 다트- --script <전체 경로>/bake_shoulders.gd -- <작업>` → 게임 자료를 **덮어쓴다**

번호는 0 기본 · 1 준 · 2 솜 · 3 온. 2026-12-21 에 1~5번을 처음부터 다시 돌려 같은 값이 나오는 것을 확인했다.
