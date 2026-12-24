extends RefCounted
## 저장 파일(user://)에 써도 되는가. class_name 을 만들지 않고 preload 로 부른다.
##
## [왜] 시험(tests/*.gd)과 촬영 스크립트도 게임과 같은 user:// 폴더를 쓴다. 2026-12-25 에 전체 시험을 돌렸더니
##   test_punishment(토큰 12개로 맞추고 모자를 삼)와 test_score_wall(경기 끝 +10)이 실제 지갑을 82개에서 12개로 덮어썼다.
## [어떻게] 시험은 "--script 파일"로 켜서 메인 루프(SceneTree)에 스크립트가 붙어 있다. 게임(F5 · 내보낸 파일)은 붙어 있지 않다.
##   시험마다 따로 끄지 않아도 되고, 새 시험을 만들 때 잊어버릴 일도 없다. 읽기는 막지 않는다.


static func can_write() -> bool:
	var loop: MainLoop = Engine.get_main_loop()
	return loop != null and loop.get_script() == null
