class_name AnimeLocomotionSynthesizer
extends RefCounted

## Anime Keyframe-Grade 24-Key Cubic-Spline Locomotion Synthesizer (Genshin / Wuthering Waves Aesthetics)
## Replaces generic western-soldier mocap for Idle / Walk / Jog_Fwd / Sprint / Graceful_Glide / Graceful_Fall
## with 4 completely distinct, lively, biomechanically-grounded character personalities:
##   1) "graceful_maiden" (凌云): S-curve standing poise, slender catwalk step, soft delayed-phase low flowing arms, gentle head sway
##   2) "swordsman"       (霜刃): Broad proud stance, decisive long stride, rhythmic swept-back blade-arm run, broody lowered gaze
##   3) "noble_observer"  (苍衡): Razor-straight aristocratic posture, calm measured formal step, left arm gracefully behind back, serene lifted chin
##   4) "lively_boy"      (米提): Buoyant springy steps, playful wide dynamic airplane-arm run with lively flap, curious tilted head bob

const SAMPLES := 24

static func build_all_persona_clips(
	skel: Skeleton3D,
	skel_rel: String,
	dst_rest_rots: Dictionary,
	dst_grest_rots: Dictionary,
	dst_hips_base_track: Vector3,
	dst_fwd: Vector3,
	dst_left: Vector3,
	persona: String
) -> Dictionary:
	var rig_info := _measure_avatar_axes(skel, dst_fwd, dst_left)
	var ctx := {
		"skel_rel": skel_rel,
		"rest": dst_rest_rots,
		"grest": dst_grest_rots,
		"hips_base": dst_hips_base_track,
		"fwd": dst_fwd,
		"left": dst_left,
		"rig": rig_info,
		"persona": persona,
	}
	return {
		&"Idle": _build_idle_clip(ctx),
		&"Walk": _build_gait_clip(ctx, "walk"),
		&"Walk_Formal": _build_gait_clip(ctx, "walk"),
		&"Jog_Fwd": _build_gait_clip(ctx, "jog"),
		&"Sprint": _build_gait_clip(ctx, "sprint"),
		&"Graceful_Glide": _build_aerial_clip(ctx, true),
		&"Graceful_Fall": _build_aerial_clip(ctx, false),
	}

## Measures each VRM's exact T-Pose / A-Pose arm drop angle & true anatomical elbow hinge axis!
static func _measure_avatar_axes(skel: Skeleton3D, dst_fwd: Vector3, dst_left: Vector3) -> Dictionary:
	var down := Vector3(0.0, -1.0, 0.0)
	var info := {
		"l_arm_from_down": PI * 0.5,
		"r_arm_from_down": PI * 0.5,
		"l_elbow_axis": Vector3(0.0, -1.0, 0.0),
		"r_elbow_axis": Vector3(0.0, 1.0, 0.0),
		"motion_scale": maxf(0.1, skel.motion_scale),
	}
	var lu := skel.find_bone("LeftUpperArm")
	var ll := skel.find_bone("LeftLowerArm")
	var lh := skel.find_bone("LeftHand")
	if lu >= 0 and ll >= 0:
		var l_dir := (skel.get_bone_global_rest(ll).origin - skel.get_bone_global_rest(lu).origin).normalized()
		if l_dir.length_squared() > 0.01:
			info["l_arm_from_down"] = acos(clampf(l_dir.dot(down), -1.0, 1.0))
			var ea := l_dir.cross(dst_fwd)
			if ea.length_squared() > 0.001:
				info["l_elbow_axis"] = ea.normalized()
		if lh >= 0:
			var lf_dir := (skel.get_bone_global_rest(lh).origin - skel.get_bone_global_rest(ll).origin).normalized()
			var fa := lf_dir.cross(dst_fwd)
			if fa.length_squared() > 0.001:
				info["l_elbow_axis"] = fa.normalized()

	var ru := skel.find_bone("RightUpperArm")
	var rl := skel.find_bone("RightLowerArm")
	var rh := skel.find_bone("RightHand")
	if ru >= 0 and rl >= 0:
		var r_dir := (skel.get_bone_global_rest(rl).origin - skel.get_bone_global_rest(ru).origin).normalized()
		if r_dir.length_squared() > 0.01:
			info["r_arm_from_down"] = acos(clampf(r_dir.dot(down), -1.0, 1.0))
			var ea := r_dir.cross(dst_fwd)
			if ea.length_squared() > 0.001:
				info["r_elbow_axis"] = ea.normalized()
		if rh >= 0:
			var rf_dir := (skel.get_bone_global_rest(rh).origin - skel.get_bone_global_rest(rl).origin).normalized()
			var fa := rf_dir.cross(dst_fwd)
			if fa.length_squared() > 0.001:
				info["r_elbow_axis"] = fa.normalized()

	# Keep safe fallback if dst_left aligns differently
	if dst_left.length_squared() < 0.01:
		info["l_elbow_axis"] = Vector3.DOWN
		info["r_elbow_axis"] = Vector3.UP
	return info

static func _world_to_local_q(ctx: Dictionary, bname: String, q_world: Quaternion) -> Quaternion:
	var d_rest: Quaternion = ctx["rest"][bname]
	var d_grest: Quaternion = ctx["grest"][bname]
	return (d_rest * (d_grest.inverse() * q_world * d_grest)).normalized()

static func _euler_world(ctx: Dictionary, pitch_deg: float, yaw_deg: float = 0.0, roll_deg: float = 0.0) -> Quaternion:
	var q := Quaternion.IDENTITY
	if absf(yaw_deg) > 0.001:
		q = Quaternion(Vector3.UP, deg_to_rad(yaw_deg)) * q
	if absf(pitch_deg) > 0.001:
		q = q * Quaternion(ctx["left"] as Vector3, deg_to_rad(pitch_deg))
	if absf(roll_deg) > 0.001:
		q = q * Quaternion(ctx["fwd"] as Vector3, deg_to_rad(roll_deg))
	return q.normalized()

## Builds anatomically clean dropped+swung arm quaternion:
## 1) Drops exact delta from T/A-pose rest down to `out_deg` from body vertical
## 2) Applies natural forward/back swing (`pitch_deg`: negative = swing forward, positive = swing back) + yaw twist
static func _arm_world(ctx: Dictionary, is_left: bool, out_deg: float, pitch_deg: float, yaw_deg: float = 0.0) -> Quaternion:
	var rig: Dictionary = ctx["rig"]
	var rest_ang: float = float(rig["l_arm_from_down"] if is_left else rig["r_arm_from_down"])
	var drop_rad := rest_ang - deg_to_rad(out_deg)
	var fwd: Vector3 = ctx["fwd"]
	var left: Vector3 = ctx["left"]
	var q_drop := Quaternion(fwd, -drop_rad if is_left else drop_rad)
	var q_swing := Quaternion(Vector3.UP, deg_to_rad(yaw_deg)) * Quaternion(left, deg_to_rad(pitch_deg))
	return (q_swing * q_drop).normalized()

static func _elbow_world(ctx: Dictionary, is_left: bool, bend_deg: float, inward_deg: float = 0.0) -> Quaternion:
	var rig: Dictionary = ctx["rig"]
	var axis: Vector3 = rig["l_elbow_axis"] if is_left else rig["r_elbow_axis"]
	var q := Quaternion(axis, deg_to_rad(maxf(0.0, bend_deg)))
	if absf(inward_deg) > 0.01:
		q = Quaternion(ctx["fwd"] as Vector3, deg_to_rad(-inward_deg if is_left else inward_deg)) * q
	return q.normalized()

static func _add_rot_track(clip: Animation, ctx: Dictionary, bname: String) -> int:
	if not (ctx["rest"] as Dictionary).has(bname):
		return -1
	var t := clip.add_track(Animation.TYPE_ROTATION_3D)
	clip.track_set_path(t, NodePath(String(ctx["skel_rel"]) + ":" + bname))
	# Use native quaternion SLERP (INTERPOLATION_LINEAR) across 24 keys -> buttery smooth & always unit-normalized!
	clip.track_set_interpolation_type(t, Animation.INTERPOLATION_LINEAR)
	return t

# ==============================================================================
# 1) 4-Persona Expressive Anime Idle Cycles (3.2s smooth breathing & character poise)
# ==============================================================================
static func _build_idle_clip(ctx: Dictionary) -> Animation:
	var clip := Animation.new()
	var dur := 3.2
	clip.length = dur
	clip.loop_mode = Animation.LOOP_LINEAR
	var persona: String = str(ctx["persona"])
	var hips_base: Vector3 = ctx["hips_base"]
	var mscale: float = float(ctx["rig"]["motion_scale"])

	var bones_used := [
		"Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
		"LeftShoulder", "RightShoulder",
		"LeftUpperArm", "LeftLowerArm", "LeftHand",
		"RightUpperArm", "RightLowerArm", "RightHand",
		"LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
		"RightUpperLeg", "RightLowerLeg", "RightFoot",
	]
	var tracks := {}
	for bn in bones_used:
		var ti := _add_rot_track(clip, ctx, bn)
		if ti >= 0:
			tracks[bn] = ti

	var hp_t := -1
	if (ctx["rest"] as Dictionary).has("Hips"):
		hp_t = clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(hp_t, NodePath(String(ctx["skel_rel"]) + ":Hips"))
		clip.track_set_interpolation_type(hp_t, Animation.INTERPOLATION_CUBIC)

	for i in range(SAMPLES + 1):
		var u := float(i) / float(SAMPLES)
		var kt := u * dur
		var br := sin(u * TAU)          # primary breath wave
		var sw := sin(u * TAU + 0.8)    # subtle secondary sway
		var sw2 := cos(u * TAU)

		var hip_off := Vector3.ZERO
		var poses := {}

		match persona:
			"graceful_maiden":
				# Genshin-style delicate maiden S-curve contrapposto: weight gently on right hip, left toe poised forward!
				hip_off = Vector3(0.018 / mscale, (br * 0.008 - 0.004) / mscale, 0.0)
				poses["Hips"] = _euler_world(ctx, 1.5, -5.0 + sw * 1.2, -3.2 + sw * 0.8)
				poses["Spine"] = _euler_world(ctx, -1.8 + br * 1.1, 3.5 - sw * 0.8, 2.2 - sw * 0.5)
				poses["Chest"] = _euler_world(ctx, -2.0 + br * 1.5, 2.5, 1.4)
				poses["UpperChest"] = _euler_world(ctx, br * 0.9, 0.0, 0.0)
				poses["Neck"] = _euler_world(ctx, -1.0 - br * 0.6, -1.5, -1.2)
				poses["Head"] = _euler_world(ctx, -2.5 - br * 1.0, 2.5 + sw * 2.4, -3.0 + sw2 * 1.4)
				poses["LeftShoulder"] = _euler_world(ctx, 0.0, 0.0, -br * 1.6)
				poses["RightShoulder"] = _euler_world(ctx, 0.0, 0.0, br * 1.6)
				poses["LeftUpperArm"] = _arm_world(ctx, true, 12.5 + br * 1.5, 3.5 + sw * 1.2, 4.0)
				poses["LeftLowerArm"] = _elbow_world(ctx, true, 14.0 - br * 2.0)
				poses["LeftHand"] = _euler_world(ctx, 4.0, 0.0, 6.0)
				poses["RightUpperArm"] = _arm_world(ctx, false, 11.5 + br * 1.5, 2.0 - sw * 1.0, -4.0)
				poses["RightLowerArm"] = _elbow_world(ctx, false, 16.0 - br * 2.0)
				poses["RightHand"] = _euler_world(ctx, 4.0, 0.0, -6.0)
				# Graceful slightly staggered feet (left foot delicately half-step forward, knees close)
				poses["LeftUpperLeg"] = _euler_world(ctx, -5.5, 4.0, -4.2)
				poses["LeftLowerLeg"] = _euler_world(ctx, 8.5, 0.0, 0.0)
				poses["LeftFoot"] = _euler_world(ctx, -2.5, 0.0, 0.0)
				poses["RightUpperLeg"] = _euler_world(ctx, 2.0, -3.0, 2.8)
				poses["RightLowerLeg"] = _euler_world(ctx, 2.0, 0.0, 0.0)
				poses["RightFoot"] = _euler_world(ctx, -3.5, 0.0, 0.0)

			"swordsman":
				# Cool crimson swordsman: angled heroic stance, right hand poised near waist hilt, sharp low gaze
				hip_off = Vector3(0.0, (br * 0.007 - 0.008) / mscale, 0.0)
				poses["Hips"] = _euler_world(ctx, 2.0, -10.0, 0.5)
				poses["Spine"] = _euler_world(ctx, 1.5 + br * 1.2, 4.0, 0.0)
				poses["Chest"] = _euler_world(ctx, -1.0 + br * 1.6, 4.0, 0.0)
				poses["UpperChest"] = _euler_world(ctx, br * 1.0, 0.0, 0.0)
				poses["Neck"] = _euler_world(ctx, 3.0, 4.0, 0.0)
				poses["Head"] = _euler_world(ctx, 5.5 - br * 1.0, 5.0 + sw * 1.8, -1.5)
				poses["LeftShoulder"] = _euler_world(ctx, 0.0, 0.0, -br * 1.5)
				poses["RightShoulder"] = _euler_world(ctx, 0.0, 0.0, br * 1.5)
				poses["LeftUpperArm"] = _arm_world(ctx, true, 16.0 + br * 1.4, -2.0 + sw * 1.2, 0.0)
				poses["LeftLowerArm"] = _elbow_world(ctx, true, 16.0)
				poses["LeftHand"] = _euler_world(ctx, 0.0, 0.0, 0.0)
				# Right hand resting near imaginary sword hilt at hip!
				poses["RightUpperArm"] = _arm_world(ctx, false, 18.0 + br * 1.2, 16.0, -10.0)
				poses["RightLowerArm"] = _elbow_world(ctx, false, 34.0 + br * 2.0)
				poses["RightHand"] = _euler_world(ctx, -8.0, 0.0, 0.0)
				poses["LeftUpperLeg"] = _euler_world(ctx, -6.0, 8.0, 2.5)
				poses["LeftLowerLeg"] = _euler_world(ctx, 6.0, 0.0, 0.0)
				poses["LeftFoot"] = _euler_world(ctx, 0.0, 0.0, 0.0)
				poses["RightUpperLeg"] = _euler_world(ctx, 5.0, -10.0, -3.0)
				poses["RightLowerLeg"] = _euler_world(ctx, 4.0, 0.0, 0.0)
				poses["RightFoot"] = _euler_world(ctx, -6.0, 0.0, 0.0)

			"noble_observer":
				# Aloof composed aristocrat: razor-straight posture, left hand neatly behind back, elevated serene chin
				hip_off = Vector3(0.0, (br * 0.006) / mscale, 0.0)
				poses["Hips"] = _euler_world(ctx, 0.0, 4.0, 0.0)
				poses["Spine"] = _euler_world(ctx, -1.5 + br * 0.8, -2.0, 0.0)
				poses["Chest"] = _euler_world(ctx, -2.0 + br * 1.1, -2.0, 0.0)
				poses["UpperChest"] = _euler_world(ctx, br * 0.7, 0.0, 0.0)
				poses["Neck"] = _euler_world(ctx, -2.5, 0.0, 0.0)
				poses["Head"] = _euler_world(ctx, -5.5 - br * 0.8, sw * 2.2, 0.0)
				poses["LeftShoulder"] = _euler_world(ctx, 0.0, 0.0, -br * 1.0)
				poses["RightShoulder"] = _euler_world(ctx, 0.0, 0.0, br * 1.0)
				# Left arm gracefully tucked behind back
				poses["LeftUpperArm"] = _arm_world(ctx, true, 10.0, 22.0 + br * 1.2, 18.0)
				poses["LeftLowerArm"] = _elbow_world(ctx, true, 36.0, 22.0)
				poses["LeftHand"] = _euler_world(ctx, 0.0, 0.0, 0.0)
				# Right arm relaxed & poised
				poses["RightUpperArm"] = _arm_world(ctx, false, 11.0 + br * 1.0, -4.0, -4.0)
				poses["RightLowerArm"] = _elbow_world(ctx, false, 20.0 - br * 1.5)
				poses["RightHand"] = _euler_world(ctx, 3.0, 0.0, 0.0)
				poses["LeftUpperLeg"] = _euler_world(ctx, -2.0, 4.0, -1.8)
				poses["LeftLowerLeg"] = _euler_world(ctx, 2.5, 0.0, 0.0)
				poses["LeftFoot"] = _euler_world(ctx, 0.0, 0.0, 0.0)
				poses["RightUpperLeg"] = _euler_world(ctx, 2.0, -4.0, 1.8)
				poses["RightLowerLeg"] = _euler_world(ctx, 2.0, 0.0, 0.0)
				poses["RightFoot"] = _euler_world(ctx, -2.0, 0.0, 0.0)

			_:
				# "lively_boy" (米提): playful bouncy idle, curious tilted head looking around, springy arms!
				hip_off = Vector3(sw * 0.022 / mscale, (absf(br) * 0.014 - 0.006) / mscale, 0.0)
				poses["Hips"] = _euler_world(ctx, 2.0, sw * 5.0, sw * 2.5)
				poses["Spine"] = _euler_world(ctx, -1.0 + br * 1.6, -sw * 3.0, -sw * 1.5)
				poses["Chest"] = _euler_world(ctx, -2.0 + br * 2.0, -sw * 2.0, 0.0)
				poses["UpperChest"] = _euler_world(ctx, br * 1.2, 0.0, 0.0)
				poses["Neck"] = _euler_world(ctx, -1.5, sw * 4.0, 2.5)
				poses["Head"] = _euler_world(ctx, -4.5 + br * 2.0, sw * 9.0, 8.5 + sw2 * 3.5)
				poses["LeftShoulder"] = _euler_world(ctx, 0.0, 0.0, -br * 2.2)
				poses["RightShoulder"] = _euler_world(ctx, 0.0, 0.0, br * 2.2)
				poses["LeftUpperArm"] = _arm_world(ctx, true, 18.0 + br * 2.5, -6.0 + sw * 4.5, 4.0)
				poses["LeftLowerArm"] = _elbow_world(ctx, true, 22.0 + br * 4.0)
				poses["LeftHand"] = _euler_world(ctx, 6.0, 0.0, 8.0)
				poses["RightUpperArm"] = _arm_world(ctx, false, 18.0 + br * 2.5, -6.0 - sw * 4.5, -4.0)
				poses["RightLowerArm"] = _elbow_world(ctx, false, 22.0 - br * 4.0)
				poses["RightHand"] = _euler_world(ctx, 6.0, 0.0, -8.0)
				poses["LeftUpperLeg"] = _euler_world(ctx, -3.5, 4.0, -1.5)
				poses["LeftLowerLeg"] = _euler_world(ctx, 5.5, 0.0, 0.0)
				poses["LeftFoot"] = _euler_world(ctx, -1.5, 0.0, 0.0)
				poses["RightUpperLeg"] = _euler_world(ctx, 3.0, -4.0, 1.5)
				poses["RightLowerLeg"] = _euler_world(ctx, 4.5, 0.0, 0.0)
				poses["RightFoot"] = _euler_world(ctx, -4.0, 0.0, 0.0)

		if hp_t >= 0:
			clip.position_track_insert_key(hp_t, kt, hips_base + hip_off)
		for bn in poses.keys():
			if tracks.has(bn):
				clip.rotation_track_insert_key(int(tracks[bn]), kt, _world_to_local_q(ctx, bn, poses[bn]))

	return clip

# ==============================================================================
# 2) Asymmetric Biomechanical Anime Leg Evaluator (Zero Frog / Zero High-Knee Soldier!)
#    phase u in [0, 1):
#      0.00 = Heel/Toe Contact (front leg straight & graceful)
#      0.14 = Recoil / Weight Absorb (gentle 10-16 deg cushion)
#      0.28 = Mid-Stance (tall straight load-bearing leg)
#      0.45 = Push-Off (graceful extended trail leg, pointed toe)
#      0.72 = Mid-Swing (clean tuck passing under hip, pointed ankle!)
# ==============================================================================
static func _eval_anime_leg(u: float, hip_fwd_deg: float, hip_back_deg: float, swing_knee_deg: float, stance_cushion_deg: float, is_run: bool) -> Dictionary:
	var ph := fposmod(u, 1.0)
	var s := sin(ph * TAU)
	var c := cos(ph * TAU)
	# Asymmetric thigh arc: crisp reach forward, sweeping graceful push back
	var hip_deg := 0.0
	if c >= 0.0:
		hip_deg = -pow(c, 0.88) * hip_fwd_deg
	else:
		hip_deg = pow(-c, 0.92) * hip_back_deg

	# Smooth non-jerky knee flexion:
	# - Stance cushion right after contact (ph ~ 0.10)
	# - Main graceful mid-swing fold behind hip (ph ~ 0.68)
	var contact_cush := exp(-pow((ph - 0.11) / 0.10, 2.0)) * stance_cushion_deg
	var d_swing := absf(ph - 0.68)
	if d_swing > 0.5:
		d_swing = 1.0 - d_swing
	var swing_fold := exp(-pow(d_swing / (0.18 if is_run else 0.16), 2.0)) * swing_knee_deg
	var knee_deg := 3.5 + contact_cush + swing_fold

	# Graceful ankle: tiny soft dorsiflexion at contact, lovely pointed-toe sweep during push-off & swing!
	var toe_point := exp(-pow((ph - 0.54) / 0.19, 2.0)) * (26.0 if is_run else 16.0)
	var heel_prep := exp(-pow(minf(ph, 1.0 - ph) / 0.09, 2.0)) * (-7.0 if not is_run else -2.0)
	var ankle_deg := toe_point + heel_prep + (s * 4.0)

	return {"hip": hip_deg, "knee": knee_deg, "ankle": ankle_deg}

# ==============================================================================
# 3) 4-Persona Custom Walk / Jog / Sprint Cycles (24 Cubic Keys + Follow-Through Arms!)
# ==============================================================================
static func _build_gait_clip(ctx: Dictionary, mode: String) -> Animation:
	var clip := Animation.new()
	var persona: String = str(ctx["persona"])
	var is_run := (mode != "walk")
	var is_sprint := (mode == "sprint")
	var dur := 1.06 if mode == "walk" else (0.74 if mode == "jog" else 0.56)
	if persona == "lively_boy":
		dur *= 0.88
	elif persona == "swordsman":
		dur *= 1.06
	elif persona == "noble_observer":
		dur *= 1.08
	clip.length = dur
	clip.loop_mode = Animation.LOOP_LINEAR

	var hips_base: Vector3 = ctx["hips_base"]
	var mscale: float = float(ctx["rig"]["motion_scale"])

	var bones_used := [
		"Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
		"LeftShoulder", "RightShoulder",
		"LeftUpperArm", "LeftLowerArm", "LeftHand",
		"RightUpperArm", "RightLowerArm", "RightHand",
		"LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
		"RightUpperLeg", "RightLowerLeg", "RightFoot",
	]
	var tracks := {}
	for bn in bones_used:
		var ti := _add_rot_track(clip, ctx, bn)
		if ti >= 0:
			tracks[bn] = ti

	var hp_t := -1
	if (ctx["rest"] as Dictionary).has("Hips"):
		hp_t = clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(hp_t, NodePath(String(ctx["skel_rel"]) + ":Hips"))
		clip.track_set_interpolation_type(hp_t, Animation.INTERPOLATION_CUBIC)

	# Persona-tuned gait parameters
	var hip_fwd := 19.0 if not is_run else (31.0 if not is_sprint else 40.0)
	var hip_back := 16.0 if not is_run else (25.0 if not is_sprint else 33.0)
	var swing_knee := 32.0 if not is_run else (54.0 if not is_sprint else 70.0)
	var stance_cush := 8.5 if not is_run else 14.0
	var leg_adduct := 2.2
	var torso_lean := 3.0 if not is_run else (10.0 if not is_sprint else 16.0)
	var hip_sway_x := 0.016
	var hip_roll_deg := 2.4
	var hip_yaw_deg := 4.5
	var bob_amp := 0.022 if not is_run else (0.044 if not is_sprint else 0.056)

	match persona:
		"graceful_maiden":
			# Slender dainty Genshin maiden catwalk / light airy run
			hip_fwd *= 0.88; hip_back *= 0.90; swing_knee *= 0.90
			leg_adduct = 4.6 if not is_run else 3.8
			torso_lean = 2.0 if not is_run else (8.5 if not is_sprint else 13.5)
			hip_sway_x = 0.024 if not is_run else 0.015
			hip_roll_deg = 4.2 if not is_run else 2.8
			hip_yaw_deg = 5.5 if not is_run else 4.5
		"swordsman":
			# Long decisive masculine stride, strong forward charge on run, zero hip-sway
			hip_fwd *= 1.08; hip_back *= 1.08; swing_knee *= 1.02
			leg_adduct = 0.8
			torso_lean = 3.5 if not is_run else (15.5 if not is_sprint else 22.0)
			hip_sway_x = 0.008
			hip_roll_deg = 1.2
			hip_yaw_deg = 5.0
		"noble_observer":
			# Ultra-composed aristocratic glide-walk & measured calm run
			hip_fwd *= 0.92; hip_back *= 0.92; swing_knee *= 0.84
			leg_adduct = 2.4
			torso_lean = 0.5 if not is_run else (6.5 if not is_sprint else 11.0)
			hip_sway_x = 0.008
			hip_roll_deg = 1.0
			hip_yaw_deg = 3.2
			bob_amp *= 0.72
		"lively_boy":
			# Bouncy energetic boyish stride with cheerful extra vertical bounce!
			hip_fwd *= 0.98; hip_back *= 0.96; swing_knee *= 1.04
			leg_adduct = 1.6
			torso_lean = 4.5 if not is_run else (14.5 if not is_sprint else 19.5)
			hip_sway_x = 0.014
			hip_roll_deg = 2.6
			hip_yaw_deg = 6.2
			bob_amp *= 1.26

	for i in range(SAMPLES + 1):
		var u := float(i) / float(SAMPLES)
		var kt := u * dur
		var ph_l := u
		var ph_r := fposmod(u + 0.5, 1.0)

		var leg_l := _eval_anime_leg(ph_l, hip_fwd, hip_back, swing_knee, stance_cush, is_run)
		var leg_r := _eval_anime_leg(ph_r, hip_fwd, hip_back, swing_knee, stance_cush, is_run)

		# Double-frequency pelvis vertical bob: dips smoothly on recoil (u~0.12 & 0.62), lifts on mid-stance/flight (u~0.37 & 0.87)
		var bob := -cos((u - 0.12) * TAU * 2.0) * bob_amp - (0.016 if is_run else 0.006)
		var sway_lat := sin(u * TAU) * hip_sway_x
		var hip_yaw := cos(u * TAU) * hip_yaw_deg
		var hip_roll := sin(u * TAU) * hip_roll_deg

		# Delayed secondary wave for organic arm follow-through (eliminates wooden robot arms!)
		var arm_w := cos(u * TAU)                  # +1 when left leg forward -> right arm forward, left arm back
		var elbow_delay := cos((u - 0.11) * TAU)   # forearms lag ~40 deg behind upper arms!
		var wrist_delay := cos((u - 0.20) * TAU)   # hands lag further for silky anime whip!

		var poses := {}
		poses["Hips"] = _euler_world(ctx, torso_lean * 0.22, hip_yaw, hip_roll)
		# Counter-rotating spine & chest create fluid S-wave grace!
		poses["Spine"] = _euler_world(ctx, torso_lean * 0.42 + sin(u * TAU * 2.0) * 1.4, -hip_yaw * 0.65, -hip_roll * 0.55)
		poses["Chest"] = _euler_world(ctx, torso_lean * 0.36 + sin(u * TAU * 2.0) * 1.6, -hip_yaw * 0.65, -hip_roll * 0.45)
		poses["UpperChest"] = _euler_world(ctx, sin(u * TAU * 2.0) * 1.0, -hip_yaw * 0.25, 0.0)

		# Legs with subtle toe-out / catwalk alignment
		poses["LeftUpperLeg"] = _euler_world(ctx, float(leg_l["hip"]), 0.0, -leg_adduct)
		poses["LeftLowerLeg"] = _euler_world(ctx, float(leg_l["knee"]), 0.0, 0.0)
		poses["LeftFoot"] = _euler_world(ctx, float(leg_l["ankle"]), 0.0, 0.0)
		poses["RightUpperLeg"] = _euler_world(ctx, float(leg_r["hip"]), 0.0, leg_adduct)
		poses["RightLowerLeg"] = _euler_world(ctx, float(leg_r["knee"]), 0.0, 0.0)
		poses["RightFoot"] = _euler_world(ctx, float(leg_r["ankle"]), 0.0, 0.0)

		# 4 Completely Distinct Head + Shoulder + Arm + Elbow + Hand Personalities!
		match persona:
			"graceful_maiden":
				# Genshin maiden: gentle uplifted face, soft low flowing arms with fluid delayed elbow extension (NEVER chest-fist!)
				poses["Neck"] = _euler_world(ctx, -torso_lean * 0.45, hip_yaw * 0.15, 0.0)
				poses["Head"] = _euler_world(ctx, -torso_lean * 0.55 - 4.5 + sin(u * TAU * 2.0) * 1.6, sin(u * TAU) * 3.0, -3.2 + sin(u * TAU) * 2.2)
				poses["LeftShoulder"] = _euler_world(ctx, 0.0, arm_w * -3.5, 0.0)
				poses["RightShoulder"] = _euler_world(ctx, 0.0, arm_w * 3.5, 0.0)
				var a_amp := 16.0 if not is_run else (26.0 if not is_sprint else 34.0)
				var a_out := 13.0 if not is_run else 21.0
				var l_pitch := arm_w * a_amp + (10.0 if is_run else 3.0)
				var r_pitch := -arm_w * a_amp + (10.0 if is_run else 3.0)
				poses["LeftUpperArm"] = _arm_world(ctx, true, a_out, l_pitch, 8.0 if is_run else 3.0)
				poses["RightUpperArm"] = _arm_world(ctx, false, a_out, r_pitch, -8.0 if is_run else -3.0)
				# Soft ribbon-like delayed elbow flex (bends gently ~26-38 deg on forward swing, opens smoothly ~12 deg on back swing)
				poses["LeftLowerArm"] = _elbow_world(ctx, true, (18.0 if not is_run else 28.0) - elbow_delay * (10.0 if not is_run else 16.0))
				poses["RightLowerArm"] = _elbow_world(ctx, false, (18.0 if not is_run else 28.0) + elbow_delay * (10.0 if not is_run else 16.0))
				poses["LeftHand"] = _euler_world(ctx, wrist_delay * 10.0, 0.0, 8.0)
				poses["RightHand"] = _euler_world(ctx, -wrist_delay * 10.0, 0.0, -8.0)

			"swordsman":
				# Cool crimson blade-hunter: brooding lowered chin, left arm cuts forward, right arm sweeps dynamically back like trailing a katana!
				poses["Neck"] = _euler_world(ctx, -torso_lean * 0.35 + 3.0, 4.0, 0.0)
				poses["Head"] = _euler_world(ctx, -torso_lean * 0.35 + 6.5 + sin(u * TAU * 2.0) * 1.4, 5.5 - sin(u * TAU) * 2.0, -1.5)
				poses["LeftShoulder"] = _euler_world(ctx, 0.0, arm_w * -5.0, 0.0)
				poses["RightShoulder"] = _euler_world(ctx, 0.0, 6.0 + arm_w * 2.5, 0.0)
				var l_amp := 22.0 if not is_run else (38.0 if not is_sprint else 48.0)
				poses["LeftUpperArm"] = _arm_world(ctx, true, 16.0, arm_w * l_amp, 0.0)
				poses["LeftLowerArm"] = _elbow_world(ctx, true, (22.0 if not is_run else 48.0) - elbow_delay * (14.0 if not is_run else 22.0))
				poses["LeftHand"] = _euler_world(ctx, wrist_delay * 8.0, 0.0, 0.0)
				if is_run:
					# Dynamic breathing swept-back blade arm (NOT frozen — rides the wind rhythmically!)
					var r_sweep := (42.0 if not is_sprint else 54.0) - arm_w * 11.0
					poses["RightUpperArm"] = _arm_world(ctx, false, 24.0 + sin(u * TAU * 2.0) * 3.0, r_sweep, -14.0)
					poses["RightLowerArm"] = _elbow_world(ctx, false, 16.0 + elbow_delay * 8.0)
					poses["RightHand"] = _euler_world(ctx, 10.0 - wrist_delay * 8.0, 0.0, 0.0)
				else:
					# Cool swordsman walk: right arm swings subtly near hilt
					poses["RightUpperArm"] = _arm_world(ctx, false, 15.0, 12.0 - arm_w * 9.0, -6.0)
					poses["RightLowerArm"] = _elbow_world(ctx, false, 28.0 + elbow_delay * 6.0)
					poses["RightHand"] = _euler_world(ctx, -4.0, 0.0, 0.0)

			"noble_observer":
				# Serene aristocratic observer: elevated chin, razor-stable head, left arm poised behind back with subtle living breath!
				poses["Neck"] = _euler_world(ctx, -torso_lean * 0.50 - 2.0, 0.0, 0.0)
				poses["Head"] = _euler_world(ctx, -torso_lean * 0.50 - 6.0 + sin(u * TAU * 2.0) * 0.8, sin(u * TAU) * 1.2, 0.0)
				poses["LeftShoulder"] = _euler_world(ctx, 0.0, -5.0, 0.0)
				poses["RightShoulder"] = _euler_world(ctx, 0.0, arm_w * 3.0, 0.0)
				# Left arm gracefully tucked behind back (gently breathes with stride, never frozen)
				var l_back := (24.0 if not is_run else 32.0) + arm_w * 4.5
				poses["LeftUpperArm"] = _arm_world(ctx, true, 10.0, l_back, 18.0)
				poses["LeftLowerArm"] = _elbow_world(ctx, true, 38.0 - elbow_delay * 4.0, 22.0)
				poses["LeftHand"] = _euler_world(ctx, 0.0, 0.0, 0.0)
				# Right arm composed & understated
				var r_amp := 14.0 if not is_run else (28.0 if not is_sprint else 36.0)
				poses["RightUpperArm"] = _arm_world(ctx, false, 12.0, -arm_w * r_amp, -3.0)
				poses["RightLowerArm"] = _elbow_world(ctx, false, (20.0 if not is_run else 42.0) + elbow_delay * 14.0)
				poses["RightHand"] = _euler_world(ctx, -wrist_delay * 6.0, 0.0, 0.0)

			_:
				# "lively_boy" (米提): cheerful tilted head bobbing with energy + joyful flapping airplane-wing run!
				poses["Neck"] = _euler_world(ctx, -torso_lean * 0.40, sin(u * TAU) * 4.0, 3.0)
				poses["Head"] = _euler_world(ctx, -torso_lean * 0.45 - 4.5 + sin(u * TAU * 2.0) * 3.8, sin(u * TAU) * 7.5, 9.0 + sin(u * TAU) * 5.0)
				poses["LeftShoulder"] = _euler_world(ctx, 0.0, arm_w * -5.5, -sin(u * TAU * 2.0) * 2.5)
				poses["RightShoulder"] = _euler_world(ctx, 0.0, arm_w * 5.5, sin(u * TAU * 2.0) * 2.5)
				if is_run:
					# Joyful Klee/Qiqi wide airplane-arm run with lively bouncy wing-flap & wrist ripple!
					var flap := sin(u * TAU * 2.0) * 7.5
					var sway_b := arm_w * 8.0
					poses["LeftUpperArm"] = _arm_world(ctx, true, 56.0 + flap, 24.0 + sway_b, 14.0)
					poses["RightUpperArm"] = _arm_world(ctx, false, 56.0 + flap, 24.0 - sway_b, -14.0)
					poses["LeftLowerArm"] = _elbow_world(ctx, true, 16.0 - elbow_delay * 8.0)
					poses["RightLowerArm"] = _elbow_world(ctx, false, 16.0 + elbow_delay * 8.0)
					poses["LeftHand"] = _euler_world(ctx, 10.0 + wrist_delay * 12.0, 0.0, 12.0)
					poses["RightHand"] = _euler_world(ctx, 10.0 - wrist_delay * 12.0, 0.0, -12.0)
				else:
					# Energetic wide cheerful boyish walk swing!
					var b_amp := 26.0
					poses["LeftUpperArm"] = _arm_world(ctx, true, 17.0, arm_w * b_amp, 0.0)
					poses["RightUpperArm"] = _arm_world(ctx, false, 17.0, -arm_w * b_amp, 0.0)
					poses["LeftLowerArm"] = _elbow_world(ctx, true, 24.0 - elbow_delay * 16.0)
					poses["RightLowerArm"] = _elbow_world(ctx, false, 24.0 + elbow_delay * 16.0)
					poses["LeftHand"] = _euler_world(ctx, wrist_delay * 12.0, 0.0, 6.0)
					poses["RightHand"] = _euler_world(ctx, -wrist_delay * 12.0, 0.0, -6.0)

		if hp_t >= 0:
			clip.position_track_insert_key(hp_t, kt, hips_base + Vector3(sway_lat / mscale, bob / mscale, 0.0))
		for bn in poses.keys():
			if tracks.has(bn):
				clip.rotation_track_insert_key(int(tracks[bn]), kt, _world_to_local_q(ctx, bn, poses[bn]))

	return clip

# ==============================================================================
# 4) 4-Persona Custom Aerial Glide & Graceful Fall Clips (24 Cubic Keys)
# ==============================================================================
static func _build_aerial_clip(ctx: Dictionary, is_glide: bool) -> Animation:
	var clip := Animation.new()
	var dur := 2.4 if is_glide else 1.8
	clip.length = dur
	clip.loop_mode = Animation.LOOP_LINEAR
	var persona: String = str(ctx["persona"])
	var hips_base: Vector3 = ctx["hips_base"]
	var mscale: float = float(ctx["rig"]["motion_scale"])

	var bones_used := [
		"Hips", "Spine", "Chest", "Neck", "Head",
		"LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm",
		"LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
		"RightUpperLeg", "RightLowerLeg", "RightFoot",
	]
	var tracks := {}
	for bn in bones_used:
		var ti := _add_rot_track(clip, ctx, bn)
		if ti >= 0:
			tracks[bn] = ti

	var hp_t := -1
	if (ctx["rest"] as Dictionary).has("Hips"):
		hp_t = clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(hp_t, NodePath(String(ctx["skel_rel"]) + ":Hips"))
		clip.track_set_interpolation_type(hp_t, Animation.INTERPOLATION_CUBIC)

	for i in range(SAMPLES + 1):
		var u := float(i) / float(SAMPLES)
		var kt := u * dur
		var w := sin(u * TAU)
		var w2 := cos(u * TAU)
		var bob := w * (0.026 if is_glide else 0.016)
		var poses := {}

		if is_glide:
			match persona:
				"swordsman":
					poses["Hips"] = _euler_world(ctx, 14.0 + w * 1.5, 0.0, 0.0)
					poses["Spine"] = _euler_world(ctx, -4.0, 0.0, 0.0)
					poses["Chest"] = _euler_world(ctx, -6.0, 0.0, 0.0)
					poses["Neck"] = _euler_world(ctx, -5.0, 0.0, 0.0)
					poses["Head"] = _euler_world(ctx, -6.0, 0.0, 0.0)
					poses["LeftUpperArm"] = _arm_world(ctx, true, 26.0 + w * 2.5, 42.0, 14.0)
					poses["LeftLowerArm"] = _elbow_world(ctx, true, 16.0)
					poses["RightUpperArm"] = _arm_world(ctx, false, 26.0 + w * 2.5, 42.0, -14.0)
					poses["RightLowerArm"] = _elbow_world(ctx, false, 16.0)
					poses["LeftUpperLeg"] = _euler_world(ctx, 22.0 + w * 3.0, 0.0, -2.0)
					poses["LeftLowerLeg"] = _euler_world(ctx, 20.0, 0.0, 0.0)
					poses["LeftFoot"] = _euler_world(ctx, 34.0, 0.0, 0.0)
					poses["RightUpperLeg"] = _euler_world(ctx, -4.0 - w * 2.0, 0.0, 2.0)
					poses["RightLowerLeg"] = _euler_world(ctx, 42.0, 0.0, 0.0)
					poses["RightFoot"] = _euler_world(ctx, 30.0, 0.0, 0.0)
				"noble_observer":
					poses["Hips"] = _euler_world(ctx, 3.0 + w * 1.0, 0.0, 0.0)
					poses["Spine"] = _euler_world(ctx, -2.0, 0.0, 0.0)
					poses["Chest"] = _euler_world(ctx, -3.0, 0.0, 0.0)
					poses["Neck"] = _euler_world(ctx, -2.0, 0.0, 0.0)
					poses["Head"] = _euler_world(ctx, -4.0, 0.0, 0.0)
					poses["LeftUpperArm"] = _arm_world(ctx, true, 32.0 + w * 2.0, 14.0, 10.0)
					poses["LeftLowerArm"] = _elbow_world(ctx, true, 26.0)
					poses["RightUpperArm"] = _arm_world(ctx, false, 32.0 + w * 2.0, 14.0, -10.0)
					poses["RightLowerArm"] = _elbow_world(ctx, false, 26.0)
					poses["LeftUpperLeg"] = _euler_world(ctx, 10.0 + w * 2.0, 0.0, -2.8)
					poses["LeftLowerLeg"] = _euler_world(ctx, 16.0, 0.0, 0.0)
					poses["LeftFoot"] = _euler_world(ctx, 28.0, 0.0, 0.0)
					poses["RightUpperLeg"] = _euler_world(ctx, 14.0 - w * 2.0, 0.0, 2.8)
					poses["RightLowerLeg"] = _euler_world(ctx, 24.0, 0.0, 0.0)
					poses["RightFoot"] = _euler_world(ctx, 30.0, 0.0, 0.0)
				"lively_boy":
					poses["Hips"] = _euler_world(ctx, 12.0 + w * 2.0, 0.0, 0.0)
					poses["Spine"] = _euler_world(ctx, -5.0, 0.0, 0.0)
					poses["Chest"] = _euler_world(ctx, -7.0, 0.0, 0.0)
					poses["Neck"] = _euler_world(ctx, -4.0, 0.0, 0.0)
					poses["Head"] = _euler_world(ctx, -6.0, w * 5.0, 5.0 + w2 * 3.0)
					poses["LeftUpperArm"] = _arm_world(ctx, true, 66.0 + w * 5.0, 10.0, 6.0)
					poses["LeftLowerArm"] = _elbow_world(ctx, true, 14.0)
					poses["RightUpperArm"] = _arm_world(ctx, false, 66.0 + w * 5.0, 10.0, -6.0)
					poses["RightLowerArm"] = _elbow_world(ctx, false, 14.0)
					poses["LeftUpperLeg"] = _euler_world(ctx, 16.0 + w * 6.0, 0.0, -2.4)
					poses["LeftLowerLeg"] = _euler_world(ctx, 28.0 + w * 10.0, 0.0, 0.0)
					poses["LeftFoot"] = _euler_world(ctx, 32.0, 0.0, 0.0)
					poses["RightUpperLeg"] = _euler_world(ctx, 16.0 - w * 6.0, 0.0, 2.4)
					poses["RightLowerLeg"] = _euler_world(ctx, 28.0 - w * 10.0, 0.0, 0.0)
					poses["RightFoot"] = _euler_world(ctx, 32.0, 0.0, 0.0)
				_:
					# Graceful Maiden (凌云)
					poses["Hips"] = _euler_world(ctx, 8.0 + w * 1.2, 0.0, 0.0)
					poses["Spine"] = _euler_world(ctx, -5.0, 0.0, 0.0)
					poses["Chest"] = _euler_world(ctx, -7.0, 0.0, 0.0)
					poses["Neck"] = _euler_world(ctx, -3.0, 0.0, 0.0)
					poses["Head"] = _euler_world(ctx, -5.0, 0.0, -2.5 + w * 1.5)
					poses["LeftUpperArm"] = _arm_world(ctx, true, 38.0 + w * 3.0, 20.0, 12.0)
					poses["LeftLowerArm"] = _elbow_world(ctx, true, 18.0)
					poses["RightUpperArm"] = _arm_world(ctx, false, 38.0 + w * 3.0, 20.0, -12.0)
					poses["RightLowerArm"] = _elbow_world(ctx, false, 18.0)
					poses["LeftUpperLeg"] = _euler_world(ctx, 15.0 + w * 2.5, 0.0, -4.5)
					poses["LeftLowerLeg"] = _euler_world(ctx, 20.0 + w * 2.0, 0.0, 0.0)
					poses["LeftFoot"] = _euler_world(ctx, 34.0, 0.0, 0.0)
					poses["RightUpperLeg"] = _euler_world(ctx, 20.0 - w * 2.5, 0.0, 4.5)
					poses["RightLowerLeg"] = _euler_world(ctx, 32.0 - w * 2.0, 0.0, 0.0)
					poses["RightFoot"] = _euler_world(ctx, 32.0, 0.0, 0.0)
		else:
			# Poised controlled descent (knees neatly together, zero awkward splay or flipped skirts!)
			var adduct := 4.5 if persona == "graceful_maiden" else 2.2
			poses["Hips"] = _euler_world(ctx, 3.0 + w * 1.0, 0.0, 0.0)
			poses["Spine"] = _euler_world(ctx, 2.0, 0.0, 0.0)
			poses["Chest"] = _euler_world(ctx, -2.0, 0.0, 0.0)
			poses["Neck"] = _euler_world(ctx, 2.0, 0.0, 0.0)
			poses["Head"] = _euler_world(ctx, 4.0, 0.0, 0.0)
			poses["LeftUpperArm"] = _arm_world(ctx, true, 30.0 + w * 3.0, 12.0, 6.0)
			poses["LeftLowerArm"] = _elbow_world(ctx, true, 24.0)
			poses["RightUpperArm"] = _arm_world(ctx, false, 30.0 + w * 3.0, 12.0, -6.0)
			poses["RightLowerArm"] = _elbow_world(ctx, false, 24.0)
			poses["LeftUpperLeg"] = _euler_world(ctx, 5.0 + w * 1.8, 0.0, -adduct)
			poses["LeftLowerLeg"] = _euler_world(ctx, 22.0 + w * 2.0, 0.0, 0.0)
			poses["LeftFoot"] = _euler_world(ctx, 24.0, 0.0, 0.0)
			poses["RightUpperLeg"] = _euler_world(ctx, 9.0 - w * 1.8, 0.0, adduct)
			poses["RightLowerLeg"] = _euler_world(ctx, 32.0 - w * 2.0, 0.0, 0.0)
			poses["RightFoot"] = _euler_world(ctx, 26.0, 0.0, 0.0)

		if hp_t >= 0:
			clip.position_track_insert_key(hp_t, kt, hips_base + Vector3(0.0, bob / mscale, 0.0))
		for bn in poses.keys():
			if tracks.has(bn):
				clip.rotation_track_insert_key(int(tracks[bn]), kt, _world_to_local_q(ctx, bn, poses[bn]))

	return clip
