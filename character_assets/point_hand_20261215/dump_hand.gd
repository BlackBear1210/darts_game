extends SceneTree
## 1단계: 게임 자료에서 오른손 모양(편 손·쥔 손)과 뼈 자리를 꺼내 인자로 받은 폴더에 쓴다.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] + "/"
	var arms: Dictionary = load("res://art/characters/character_look_data.res").clean.arms
	FileAccess.open(out + "hand_index.bin", FileAccess.WRITE).store_buffer((arms.i as PackedInt32Array).to_byte_array())
	for key: String in ["open", "grip"]:
		FileAccess.open(out + "hand_%s.bin" % key, FileAccess.WRITE).store_buffer((arms.shapes[key].v as PackedVector3Array).to_byte_array())
	var model: Node3D = PlayerLook.character(0)
	root.add_child(model)
	var rig := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var bones: Dictionary = {}
	for bone_name: String in ["hand.R", "middle_01.R"]:
		var at: Vector3 = rig.get_bone_global_rest(rig.find_bone(bone_name)).origin
		bones[bone_name] = [at.x, at.y, at.z]
	bones["first"] = int(arms.hand[0])
	bones["count"] = int(arms.hand[1])
	FileAccess.open(out + "bones.json", FileAccess.WRITE).store_string(JSON.stringify(bones))
	print("DUMPED")
	quit()
