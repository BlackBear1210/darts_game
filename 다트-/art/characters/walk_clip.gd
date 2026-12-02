extends RefCounted
## [걷기 클립] 승인 캐릭터가 걸을 때 쓰는 클립(2026-12-02 사용자 결정 "Tripo_walk 로 하자"). 디자인 담당 소유.
## class_name 을 만들지 않는다 — preload 로 부른다.
##
## [왜] 승인 Walk 는 발이 앞뒤로 ±12cm 만 움직이는 종종걸음이라(배속 1 에서 0.33m/s) 게임 속도에서 발이 심하게 미끄러졌다
##   (최고 속도 3.8m/s 에서 발 미끄러짐 몸 속도의 78~122%). Tripo_walk 는 보폭이 2.5배(0.83m/s)다.
## [정리] Tripo_walk 는 예전 Tripo 캐릭터용이라 지금 뼈대에서 무릎이 옆으로 꺾이고 정강이가 비틀렸다(왼쪽 무릎 3.7cm 휨).
##   → 프레임마다 엉덩이·발목 자리와 발 각도는 그대로 두고, 무릎을 승인 리그처럼 정강이 지역 Z 축 경첩으로만 굽혀
##     엉덩이–발목 직선 위(몸 정면 쪽)로 다시 놓는다(2관절 IK). 발끝 바깥 회전은 승인 Walk 와 같은 15°로 맞춘다.
##   결과는 미리 구워 둔다(BAKED) — 게임 중 계산 없음. 다시 구우려면 walk_clip_builder.gd 를 돌린다.

const SOURCE := "Tripo_walk"
const CLIP := "Walk_Tripo"
const BAKED := "res://art/characters/rigged/walk_tripo_clean.res"
## 구운 클립에 적어 두는 값: 배속 1 에서 발이 미끄러지지 않는 이동 빠르기(m/s).
const STRIDE_META := &"stride_speed"
const SAMPLE_FPS := 30.0
## 발끝 바깥 회전(도). 승인 Walk 실측 14~16°.
const TOE_OUT_DEGREES := 15.0


## 캐릭터의 AnimationPlayer 에 구운 걷기를 넣는다. 원본 Tripo_walk 가 없거나(다른 모델) 구운 파일이 없으면 false.
static func install(player: AnimationPlayer) -> bool:
	if not player.has_animation(SOURCE):
		return false
	if player.has_animation(CLIP):
		return true
	if not ResourceLoader.exists(BAKED):
		return false
	var library_name: StringName = player.get_animation_library_list()[0]
	player.get_animation_library(library_name).add_animation(CLIP, load(BAKED) as Animation)
	return true


## 구운 걷기의 미끄러지지 않는 빠르기(m/s). 없으면 fallback.
static func stride_speed(player: AnimationPlayer, fallback: float) -> float:
	if not player.has_animation(CLIP):
		return fallback
	return float(player.get_animation(CLIP).get_meta(STRIDE_META, fallback))


## Tripo_walk 를 위 규칙으로 다시 푼 클립을 만든다(walk_clip_builder.gd 가 부른다). player 가 쓰는 뼈대(sk)로 자세를 읽는다.
static func bake(player: AnimationPlayer, sk: Skeleton3D) -> Animation:
	var source := player.get_animation(SOURCE)
	var out := source.duplicate(true) as Animation
	out.loop_mode = Animation.LOOP_LINEAR
	var length := source.length
	var count := int(ceil(length * SAMPLE_FPS))
	var keys := {}
	for side in ["L", "R"]:
		for bone_name in ["thigh." + side, "shin." + side, "foot." + side]:
			keys[bone_name] = []
	player.play(SOURCE)
	for i in count + 1:
		var time: float = minf(float(i) / SAMPLE_FPS, length)
		player.seek(time, true)
		sk.force_update_all_bone_transforms()
		for side in ["L", "R"]:
			var solved := _solve_leg(sk, side)
			for bone_name: String in solved:
				keys[bone_name].append([time, solved[bone_name]])
	for bone_name: String in keys:
		var track := _rotation_track(out, bone_name)
		if track < 0:
			continue
		while out.track_get_key_count(track) > 0:
			out.track_remove_key(track, 0)
		for pair: Array in keys[bone_name]:
			out.rotation_track_insert_key(track, pair[0], pair[1])
	return out


static func _rotation_track(anim: Animation, bone_name: String) -> int:
	for i in anim.get_track_count():
		if anim.track_get_type(i) == Animation.TYPE_ROTATION_3D and String(anim.track_get_path(i)).ends_with(":" + bone_name):
			return i
	return -1


## 한 다리: {허벅지·정강이·발: 지역 회전}. 축은 모델 기준(정면 −Z).
static func _solve_leg(sk: Skeleton3D, side: String) -> Dictionary:
	var thigh := sk.find_bone("thigh." + side)
	var shin := sk.find_bone("shin." + side)
	var foot := sk.find_bone("foot." + side)
	var parent_pose := sk.get_bone_global_pose(sk.get_bone_parent(thigh))
	var thigh_pose := sk.get_bone_global_pose(thigh)
	var foot_pose := sk.get_bone_global_pose(foot)
	var shin_rest := sk.get_bone_rest(shin)
	var foot_rest := sk.get_bone_rest(foot)
	var upper: float = shin_rest.origin.length()
	var lower: float = foot_rest.origin.length()
	var hip: Vector3 = thigh_pose.origin
	var reach: Vector3 = foot_pose.origin - hip
	var dist: float = clampf(reach.length(), 0.05, upper + lower - 0.0005)
	var along: Vector3 = reach.normalized()
	var ankle: Vector3 = hip + along * dist
	# 무릎은 몸 정면(−Z)으로 굽는다 → 앞에서 보면 엉덩이–발목 직선 위.
	var front := Vector3(0, 0, -1)
	var bend: Vector3 = (front - along * front.dot(along)).normalized()
	var a: float = (upper * upper - lower * lower + dist * dist) / (2.0 * dist)
	var knee: Vector3 = hip + along * a + bend * sqrt(maxf(upper * upper - a * a, 0.0))
	var plane_normal: Vector3 = (knee - hip).cross(ankle - knee)
	if plane_normal.length() < 0.000001:
		plane_normal = along.cross(bend)
	plane_normal = plane_normal.normalized()
	# 허벅지: 지역 (무릎 쪽, 경첩 축) → 세계 (무릎 방향, 굽는 면의 법선). 원래 허벅지에 가까운 쪽 부호.
	var toward_knee: Vector3 = shin_rest.origin.normalized()
	var hinge_local: Vector3 = shin_rest.basis * Vector3(0, 0, 1)
	hinge_local = (hinge_local - toward_knee * hinge_local.dot(toward_knee)).normalized()
	var local_frame := Basis(toward_knee, hinge_local, toward_knee.cross(hinge_local))
	var thigh_dir: Vector3 = (knee - hip).normalized()
	var thigh_global := Basis()
	var best_score := -INF
	for sign in [1.0, -1.0]:
		var normal: Vector3 = plane_normal * sign
		var candidate: Basis = Basis(thigh_dir, normal, thigh_dir.cross(normal)) * local_frame.inverse()
		var score: float = candidate.x.dot(thigh_pose.basis.x) + candidate.y.dot(thigh_pose.basis.y) + candidate.z.dot(thigh_pose.basis.z)
		if score > best_score:
			best_score = score
			thigh_global = candidate.orthonormalized()
	# 정강이: 쉬는 자세에서 지역 Z(경첩) 둘레로만 돌려 발목을 맞춘다.
	var shin_zero: Basis = thigh_global * shin_rest.basis
	var hinge: Vector3 = (shin_zero * Vector3(0, 0, 1)).normalized()
	var angle: float = (shin_zero * foot_rest.origin).normalized().signed_angle_to((ankle - knee).normalized(), hinge)
	var shin_local: Basis = shin_rest.basis * Basis(Vector3(0, 0, 1), angle)
	var shin_global: Basis = thigh_global * shin_local
	# 발: 원래 기울기는 두고 수평 방향만 발끝 바깥 TOE_OUT_DEGREES 로.
	var foot_global: Basis = foot_pose.basis
	var ahead: Vector3 = foot_global * sk.get_bone_rest(sk.find_bone("toe." + side)).origin
	var outward: float = deg_to_rad(TOE_OUT_DEGREES) * (1.0 if side == "L" else -1.0)
	foot_global = Basis(Vector3.UP, wrapf(PI + outward - atan2(ahead.x, ahead.z), -PI, PI)) * foot_global
	return {
		"thigh." + side: (parent_pose.basis.inverse() * thigh_global).orthonormalized().get_rotation_quaternion(),
		"shin." + side: shin_local.orthonormalized().get_rotation_quaternion(),
		"foot." + side: (shin_global.inverse() * foot_global).orthonormalized().get_rotation_quaternion(),
	}
