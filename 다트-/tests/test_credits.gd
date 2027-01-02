extends SceneTree
## 첫 화면에 로그인이 없고(개발 계정 서버일 때만 있다) 크레딧 · 라이선스 전문이 열리고 닫히는지 본다.
const FrontDoor = preload("res://lobby/front_door.gd")
const Credits = preload("res://lobby/credits.gd")
var failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if ok: return
	failed = true
	push_error("FAIL: " + what)


func _run() -> void:
	var front := FrontDoor.new()
	root.add_child(front)
	var links: Control = front.get_node("CornerLinks")
	check(links.get_child_count() == 1 and links.visible, "크레딧만 있다")
	links.get_node("Credits").pressed.emit()
	check(front._page == "credits" and not links.visible and not front._home.visible, "크레딧 화면")
	front._pages.get_node("Licenses").pressed.emit()
	check(front._page == "licenses" and front._pages.has_node("LicenseText"), "라이선스 전문")
	front.set_covered(true)
	front.set_covered(false)
	check(not links.visible and not front._home.visible, "설정 창을 닫아도 첫 화면 글자가 겹치지 않는다")
	check(front.close_page() and front._page == "credits", "전문에서 뒤로 가면 크레딧")
	check(front.close_page() and front._page == "home" and links.visible, "크레딧에서 뒤로 가면 첫 화면")
	check(not front.close_page(), "첫 화면에서는 닫을 것이 없다")
	front.queue_free()
	var developer := FrontDoor.new()
	developer.accounts = true
	root.add_child(developer)
	var asked: Array[bool] = []
	developer.login_requested.connect(func() -> void: asked.append(true))
	developer.get_node("CornerLinks").get_child(0).pressed.emit()
	check(asked.size() == 1, "개발 계정 서버에서는 로그인이 있다")
	developer.queue_free()
	# 고지할 글이 빠지지 않았는가.
	var offline: String = Credits.licenses(false)
	var online: String = Credits.licenses(true)
	for needed: String in ["Godot Engine contributors", "The Jua Project Authors", "NHN Corporation", "Adobe (http", "SIL OPEN FONT LICENSE", "FreeType", "Apache"]:
		check(offline.contains(needed), "고지가 있다: " + needed)
	for license: String in Engine.get_license_info():
		check(offline.contains(str(Engine.get_license_info()[license]).strip_edges()), "라이선스 본문: " + license)
	check(online.contains(Credits.ONLINE_COPYRIGHT) and not offline.contains(Credits.ONLINE_COPYRIGHT), "인터넷 방 고지는 그 판에만 있다")
	check(str(Credits.right(true)).contains("Epic Games") and not str(Credits.right(false)).contains("Epic"), "인터넷 방 재료는 그 판에만 있다")
	var folder: String = OS.get_cache_dir().path_join("darty_notice_test")
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open(folder.path_join("sample.txt"), FileAccess.WRITE)
	file.store_string("NOTICE OF A SAMPLE LIBRARY")
	file.close()
	check(Credits.licenses(true, folder).contains("NOTICE OF A SAMPLE LIBRARY") and not Credits.licenses(false, folder).contains("SAMPLE"), "에픽 SDK 고지는 인터넷 방이 든 판에만 나온다")
	DirAccess.remove_absolute(folder.path_join("sample.txt"))
	DirAccess.remove_absolute(folder)
	await process_frame
	if not failed: print("PASS: no dead login button, credits and full licenses open and close")
	quit(1 if failed else 0)
