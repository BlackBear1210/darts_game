extends SceneTree
## 어깨 자료 굽기: godot --headless --path 다트- --script <이 파일> -- <작업 폴더>
const ShoulderData = preload("res://art/characters/character_shoulder_data.gd")
const IDS := ["base", "jun", "som", "on"]

func _vec(list: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, list.size(), 3): out.append(Vector3(list[i], list[i + 1], list[i + 2]))
	return out

func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0] + "/draft/"
	var keys: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "keys.json"))
	var data := ShoulderData.new()
	for d: Array in keys.dirs: data.dirs.append(Vector3(d[0], d[1], d[2]).normalized())
	for who in range(4):
		var top: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "top%d.json" % who))
		var raw := FileAccess.get_file_as_bytes(dir + "shapes%d.bin" % who).to_vector3_array()
		var count: int = (top.w as Array).size() / 4
		var shapes: Array[Dictionary] = []
		var total: int = raw.size() / count / 2
		for k in range(total):
			var which := PackedInt32Array()
			var v := PackedVector3Array()
			var n := PackedVector3Array()
			for i in range(count):
				var dv: Vector3 = raw[k * count + i]
				var dn: Vector3 = raw[(total + k) * count + i]
				if dv.length_squared() < 0.00000004 and dn.length_squared() < 0.0004: continue
				which.append(i)
				v.append(dv.snappedf(0.00005))
				n.append(dn.snappedf(0.005))
			shapes.append({"i": which, "v": v, "n": n})
		data.tops[IDS[who]] = {"count": count, "b": PackedInt32Array(top.b), "w": PackedFloat32Array(top.w), "shapes": shapes}
		print(IDS[who], " ", count, " ", shapes.map(func(s: Dictionary) -> int: return s.i.size()))
	var arm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "base_arm.json"))
	var elbow: Array[Dictionary] = []
	for side: String in ["R", "L"]:
		elbow.append({"i": PackedInt32Array(arm["elbow" + side].i), "v": _vec(arm["ev" + side]), "n": _vec(arm["en" + side])})
	data.arm = {"count": int(arm.count), "b": PackedInt32Array(arm.b), "w": PackedFloat32Array(arm.w), "extra": _vec(arm.extra),
		"src": PackedInt32Array(arm.src), "tri": PackedInt32Array(arm.tri), "elbow": elbow,
		"tuck": PackedInt32Array(arm.tuck), "tuck_at": _vec(arm.tuckv)}
	data.looks_arm = {"b": PackedInt32Array(arm.lb), "w": PackedFloat32Array(arm.lw)}
	print("save ", ResourceSaver.save(data, "res://art/characters/character_shoulder_data.res", ResourceSaver.FLAG_COMPRESS))
	quit()
