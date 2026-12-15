extends SceneTree
## 3단계: make_point_hand.py 가 쓴 point.bin → art/characters/point_hand_shape.res (법선은 게임과 같은 식으로 구한다).


func _initialize() -> void:
	var source: String = OS.get_cmdline_user_args()[0] + "/point.bin"
	var arms: Dictionary = load("res://art/characters/character_look_data.res").clean.arms
	var first: int = arms.hand[0]
	var count: int = arms.hand[1]
	var floats: PackedFloat32Array = FileAccess.get_file_as_bytes(source).to_float32_array()
	assert(floats.size() == count * 3)
	var all: PackedVector3Array = (arms.v as PackedVector3Array).duplicate()
	for i in range(count):
		all[first + i] = Vector3(floats[i * 3], floats[i * 3 + 1], floats[i * 3 + 2])
	var normals: PackedVector3Array = load("res://art/characters/character_looks.gd")._welded_normals(all, arms.i)
	var shape: Resource = load("res://art/characters/point_hand_shape.gd").new()
	shape.v = all.slice(first, first + count)
	shape.n = normals.slice(first, first + count)
	var error: Error = ResourceSaver.save(shape, "res://art/characters/point_hand_shape.res", ResourceSaver.FLAG_COMPRESS)
	print("SAVED ", error_string(error))
	quit()
