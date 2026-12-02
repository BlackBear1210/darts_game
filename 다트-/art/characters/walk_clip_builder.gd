extends SceneTree
## [생성기] walk_clip.gd 규칙으로 Tripo_walk 를 다시 풀어 art/characters/rigged/walk_tripo_clean.res 로 굽는다.
## 실행: Godot --headless --path . --script res://art/characters/walk_clip_builder.gd
## 미끄러지지 않는 빠르기(발이 땅에 닿은 동안 몸 뒤로 가는 빠르기, 배속 1)를 재서 클립 meta(stride_speed)에 적는다.

const WalkClip = preload("res://art/characters/walk_clip.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var model: Node3D = (load("res://art/characters/rigged/approved_player.tscn") as PackedScene).instantiate()
	root.add_child(model)
	await process_frame
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var sk := model.find_child("Skeleton3D", true, false) as Skeleton3D
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var clip := WalkClip.bake(player, sk)
	var library_name: StringName = player.get_animation_library_list()[0]
	player.get_animation_library(library_name).add_animation("Baked", clip)
	var speed := _stride_speed(player, sk, "Baked")
	clip.set_meta(WalkClip.STRIDE_META, snappedf(speed, 0.001))
	var error := ResourceSaver.save(clip, WalkClip.BAKED)
	print("walk clip baked: %s · stride %.3f m/s · error %d" % [WalkClip.BAKED, speed, error])
	quit(error)


## 발이 땅에 닿은 동안(가장 낮은 높이 + 2cm 안) 발이 몸 뒤로 가는 평균 빠르기. 왼발·오른발 평균.
func _stride_speed(player: AnimationPlayer, sk: Skeleton3D, clip_name: String) -> float:
	player.play(clip_name)
	var length := player.get_animation(clip_name).length
	var steps := 240
	var total := 0.0
	for foot_name in ["foot.L", "foot.R"]:
		var bone := sk.find_bone(foot_name)
		var points: Array[Vector3] = []
		for i in steps + 1:
			player.seek(length * i / steps, true)
			sk.force_update_all_bone_transforms()
			points.append(sk.get_bone_global_pose(bone).origin)
		var low := INF
		for point in points:
			low = minf(low, point.y)
		var moved := 0.0
		var time := 0.0
		for i in steps:
			if points[i].y < low + 0.02 and points[i + 1].y < low + 0.02:
				moved += points[i + 1].z - points[i].z
				time += length / steps
		total += moved / maxf(time, 0.001)
	return total / 2.0
