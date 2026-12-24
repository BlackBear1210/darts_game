extends Node
## 게임을 끌 때 저장과 방 나가기까지만 하고, 엔진의 마지막 청소는 건너뛴다. app/boot.gd 가 루트에 붙인다.
##
## [왜 · 2026-12-24] 끌 때 100번에 다섯 번쯤 창만 사라지고 프로그램이 남아 오류를 끝없이 적었다(기록 파일 4.6GB).
## 원인은 Godot 4.6.3 의 버그다: 그림을 여러 스레드로 읽는 동안 재질 목록이 깨지면, 마지막 청소가 그 목록을 돌다 못 빠져나온다.
##   https://github.com/godotengine/godot/issues/114896 (4.7 에서 고침). 끄는 순간 메모리는 윈도우가 모두 거둬 가므로 청소는 없어도 된다.
## [순서] 장면이 닫힐 때 _exit_tree 는 뒤 자식부터 불린다 → 루트의 첫 자식인 이 노드가 맨 마지막이다.
##   다른 노드가 _exit_tree 에서 하는 저장 · 정리는 모두 끝난 뒤다. 노드를 지울 때(PREDELETE)에는 저장을 넣지 않는다 — 불리지 않는다.
## [되돌리기] 엔진을 4.7 이상으로 올리면 이 파일과 boot.gd 의 한 줄을 지워도 된다.


func _ready() -> void:
	get_parent().move_child.call_deferred(self, 0)


func _exit_tree() -> void:
	# 접속을 닫아야 남은 사람 화면에서 바로 나간 것으로 보인다(안 닫으면 신호가 끊길 때까지 몇 초 서 있다).
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	if peer != null:
		peer.close()
	OS.kill(OS.get_process_id())
