## 기본 캐릭터 팔과 새 팔 뽑기: godot --headless --path 다트- --script <이 파일> -- <작업 폴더>  → bodyarms.json
extends SceneTree
const Looks = preload("res://art/characters/character_looks.gd")
func _initialize() -> void:
	var m := PlayerLook.character(0)
	var body := m.find_child("Body", true, false) as MeshInstance3D
	var rig := m.find_child("Skeleton3D", true, false) as Skeleton3D
	var out := {}
	for s in range(body.mesh.get_surface_count()):
		var a := body.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[0]
		var lo := v[0]; var hi := v[0]
		for p in v: lo = lo.min(p); hi = hi.max(p)
		print("body s", s, " n", v.size(), " tri", (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, " ", lo, hi, " fmt8 ", (body.mesh as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS, " bones/v ", (a[Mesh.ARRAY_BONES] as PackedInt32Array).size() / v.size(), " mat ", body.mesh.surface_get_material(s))
	var arms: Dictionary = Looks._data_resource().clean.arms
	print("arms keys ", arms.keys(), " v", (arms.v as PackedVector3Array).size(), " hand ", arms.hand, " elbow first ", arms.elbow.R.first, " n ", (arms.elbow.R.v as PackedVector3Array).size(), " w/v ", (arms.w as PackedFloat32Array).size() / (arms.v as PackedVector3Array).size())
	for id: String in ["base","jun","som","on"]:
		var t: Dictionary = Looks._data_resource().clean.tops.get(id, {})
		if not t.is_empty(): print(id, " top n", (t.v as PackedVector3Array).size(), " b/v ", (t.b as PackedInt32Array).size() / (t.v as PackedVector3Array).size(), " keys ", t.keys())
	var names := []
	for i in range(body.skin.get_bind_count()): names.append(str(body.skin.get_bind_name(i)))
	var a0 := body.mesh.surface_get_arrays(0)
	var f := FileAccess.open(OS.get_cmdline_user_args()[0] + "/bodyarms.json", FileAccess.WRITE)
	var flat := func(p: PackedVector3Array) -> Array:
		var r := []
		for q in p: r.append_array([q.x, q.y, q.z])
		return r
	f.store_string(JSON.stringify({"names": names, "v": flat.call(a0[0]), "n": flat.call(a0[1]), "b": Array(a0[Mesh.ARRAY_BONES]), "w": Array(a0[Mesh.ARRAY_WEIGHTS]), "i": Array(a0[Mesh.ARRAY_INDEX]),
		"av": flat.call(arms.v), "ab": Array(arms.b), "aw": Array(arms.w), "ai": Array(arms.i), "eR": {"first": arms.elbow.R.first, "v": flat.call(arms.elbow.R.v), "n": flat.call(arms.elbow.R.n)}, "eL": {"first": arms.elbow.L.first, "v": flat.call(arms.elbow.L.v), "n": flat.call(arms.elbow.L.n)}}))
	f.close()
	quit()
