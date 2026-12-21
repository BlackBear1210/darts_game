## 상의 · 뼈대 뽑기: godot --headless --path 다트- --script <이 파일> -- <작업 폴더>  → dump0.json ~ dump3.json
extends SceneTree
const PlayerOutfit = preload("res://art/characters/player_outfit.gd")
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	# 어깨를 고치기 전의 원래 상의를 뽑는다.
	preload("res://art/characters/character_shoulders.gd")._data = preload("res://art/characters/character_shoulder_data.gd").new()
	var out := OS.get_cmdline_user_args()[0]
	for who: int in range(4):
		var model := PlayerLook.character(0)
		root.add_child(model)
		PlayerOutfit.dress(model, {"character": who})
		await process_frame
		var rig := model.find_child("Skeleton3D", true, false) as Skeleton3D
		var data := {"bones": {}, "meshes": {}}
		for b in range(rig.get_bone_count()):
			data.bones[rig.get_bone_name(b)] = [rig.get_bone_global_rest(b).origin.x, rig.get_bone_global_rest(b).origin.y, rig.get_bone_global_rest(b).origin.z]
		for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if m.skin == null: continue
			var names := []
			for i in range(m.skin.get_bind_count()):
				var n := str(m.skin.get_bind_name(i))
				names.append(n if n != "" else rig.get_bone_name(m.skin.get_bind_bone(i)))
			var surfs := []
			for s in range(m.mesh.get_surface_count()):
				var a := m.mesh.surface_get_arrays(s)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var flat := []
				for p in v: flat.append_array([p.x, p.y, p.z])
				surfs.append({"v": flat, "b": Array(a[Mesh.ARRAY_BONES]), "w": Array(a[Mesh.ARRAY_WEIGHTS]), "i": Array(a[Mesh.ARRAY_INDEX])})
			data.meshes[str(m.name)] = {"binds": names, "surfaces": surfs, "shapes": m.mesh.get_blend_shape_count(), "xform": var_to_str(m.transform)}
			print(who, " ", m.name, " surf ", m.mesh.get_surface_count(), " verts ", surfs.map(func(x): return x.v.size()/3), " shapes ", m.mesh.get_blend_shape_count(), " ", m.transform)
		var f := FileAccess.open(out + "/dump%d.json" % who, FileAccess.WRITE)
		f.store_string(JSON.stringify(data))
		f.close()
	quit()
