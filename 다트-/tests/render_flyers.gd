extends SceneTree
## 전단지 카드의 영어 그림에 쓸 전단지 셋을 PNG 로 저장한다. 쓰는 법: lang/make_card_art.py 맨 위.

const Preferences = preload("res://ui/player_preferences.gd")
const FlyerPopups = preload("res://ui/flyer_popups.gd")
const KINDS: Array[String] = ["menu", "lesson", "beer"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[args.find("--out") + 1]
	Preferences.load_saved()
	await process_frame
	for entry: Array in FlyerPopups.SHEETS:
		var kind: String = entry[0]
		if not KINDS.has(kind): continue
		var viewport := SubViewport.new()
		viewport.size = Vector2i(entry[1])
		viewport.transparent_bg = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var sheet: Control = FlyerPopups.Sheet.new()
		sheet.set("kind", kind)
		sheet.size = entry[1]
		viewport.add_child(sheet)
		for _frame in range(3):
			await RenderingServer.frame_post_draw
		viewport.get_texture().get_image().save_png(folder.path_join(kind + ".png"))
	quit()
