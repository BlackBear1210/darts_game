extends Resource
## [어깨 자료] 팔을 들 때 겨드랑이가 날개처럼 늘어나지 않게 하는 상의 가중치 · 보정 모양과, 기본 캐릭터 팔의 관절 가중치.
## 생성물이라 손으로 고치지 않는다. 파일: art/characters/character_shoulder_data.res (압축 이진). 읽는 곳: character_shoulders.gd.
## 만드는 법: ../character_assets/shoulder_20261221/README.md
## class_name 을 만들지 않는다 — preload 로 부른다.

## 보정 모양이 딱 맞는 팔 방향(오른팔, 쉬는 자세 모델 좌표). 0번 = 쉬는 자세(보정 없음), 1번부터 tops 의 shapes 순서.
@export var dirs: PackedVector3Array
## 캐릭터 키(base · jun · som · on) → {"count" 정점 수, "b" 뼈 번호(정점마다 넷), "w" 가중치,
##   "shapes" [오른팔 보정들 …, 왼팔 보정들 …] 마다 {"i" 정점 번호, "v" 옮길 거리, "n" 법선 차이}}
@export var tops: Dictionary = {}
## 기본 캐릭터 몸 면 0(팔): {"count", "b", "w"(덧댄 살까지), "extra" 소매 속 살 정점, "src" 그 살이 그림을 베낄 정점, "tri" 덧댄 면,
##   "elbow" [오른팔, 왼팔] 굽힌 팔 차이 {"i", "v", "n"}, "tuck" · "tuck_at" 소매 속으로 오므릴 정점과 그 자리}
@export var arm: Dictionary = {}
## 준 · 솜 · 온 팔(character_look_data.res 의 arms): {"b", "w"} — 비틀림을 팔꿈치에서 손목까지 고르게 나눈 뼈 번호 · 가중치.
@export var looks_arm: Dictionary = {}
