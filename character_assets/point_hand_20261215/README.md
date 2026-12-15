# 가리키는 손 모양 (2026-12-15)

T 감정표현 "가리키기"에 쓰는 오른손 모양이다. 새 손은 손목 뼈 하나에 통째로 붙어 있어 손가락 뼈를 돌려도 모양이 안 바뀐다 →
게임 자료의 편 손·쥔 손을 섞고 관절을 굽혀 모양 하나를 구웠다. 결과 = `다트-/art/characters/point_hand_shape.res`.

다시 만들기(`WORK` = 빈 임시 폴더의 절대 경로, 저장소 최상위에서):

1. `godot --headless --path 다트- --script <이 폴더>/dump_hand.gd -- WORK`
2. `python make_point_hand.py WORK`
3. `godot --headless --path 다트- --script <이 폴더>/convert_point_hand.gd -- WORK`

`character_look_data.res` 의 손(정점 순서)을 다시 만들면 이것도 다시 만들어야 한다.
기본 캐릭터의 3인칭 손은 예전 손이라 자료 없이 `approved_dart_grip.gd` 의 POINT_* 각도로 굽힌다.
