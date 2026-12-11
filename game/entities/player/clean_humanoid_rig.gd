class_name CleanHumanoidRig
extends RefCounted

## Rebuilt Biomechanical Humanoid Animator for all 58 VRM 0.x / VRM 1.0 Avatars
## Fixes the legacy "awkward bent/cocked leg" gait by separating Stance (straight load-bearing leg)
## from Swing (smooth mid-swing knee tuck) + natural ankle flexion + proper pelvis double-step bob,
## while preserving universal skeleton-space axes (zero T-pose, zero flipped-lying avatars).

var skeleton: Skeleton3D = null
var bones: Dictionary = {}
var rest_rots: Dictionary = {}
var global_rest_rots: Dictionary = {}

var skel_fwd: Vector3 = Vector3(0.0, 0.0, -1.0)
var skel_left: Vector3 = Vector3(-1.0, 0.0, 0.0)
var l_drop_axis: Vector3 = Vector3(0.0, 0.0, 1.0)
var r_drop_axis: Vector3 = Vector3(0.0, 0.0, -1.0)
var l_elbow_axis: Vector3 = Vector3(0.0, -1.0, 0.0)
var r_elbow_axis: Vector3 = Vector3(0.0, 1.0, 0.0)
var l_rest_from_down: float = 1.45
var r_rest_from_down: float = 1.45
var hips_rest_pos: Vector3 = Vector3.ZERO

var walk_phase: float = 0.0
var _move_blend: float = 0.0
var _air_blend: float = 0.0
var _glide_blend: float = 0.0
var attack_timer: float = 0.0
var attack_dur: float = 0.40
var attack_combo: int = 0
var look_yaw: float = 0.0
var look_pitch: float = 0.0
var seed_offset: float = 0.0

var blink_shapes: Array[Dictionary] = []
var smile_shapes: Array[Dictionary] = []
var _blink_cd: float = 2.4
var _blink_prog: float = -1.0
var footstep_callback: Callable = Callable()

const VRM_STD_TO_KEY := {
	"hips": "hips",
	"spine": "spine",
	"chest": "chest",
	"upperChest": "chest",
	"neck": "neck",
	"head": "head",
	"leftUpperArm": "l_upper_arm",
	"leftLowerArm": "l_lower_arm",
	"rightUpperArm": "r_upper_arm",
	"rightLowerArm": "r_lower_arm",
	"rightHand": "r_hand",
	"leftUpperLeg": "l_upper_leg",
	"leftLowerLeg": "l_lower_leg",
	"rightUpperLeg": "r_upper_leg",
	"rightLowerLeg": "r_lower_leg",
	"leftFoot": "l_foot",
	"rightFoot": "r_foot",
}

const BONE_PATTERNS := {
	"hips": ["hips", "hipmaster", "pelvis", "root", "センター", "腰"],
	"spine": ["spine", "torso", "上半身"],
	"chest": ["chest", "upperchest", "torso2", "上半身2"],
	"neck": ["neck", "首"],
	"head": ["head", "頭"],
	"l_upper_arm": ["leftupperarm", "left_upper_arm", "upperarml", "upperarm_l", "l_upperarm", "leftarm", "left_arm", "arm_l", "arml", "左腕"],
	"l_lower_arm": ["leftlowerarm", "left_lower_arm", "lowerarml", "lowerarm_l", "l_forearm", "leftelbow", "leftforearm", "forearm_l", "forearml", "左ひじ"],
	"r_upper_arm": ["rightupperarm", "right_upper_arm", "upperarmr", "upperarm_r", "r_upperarm", "rightarm", "right_arm", "arm_r", "armr", "右腕"],
	"r_lower_arm": ["rightlowerarm", "right_lower_arm", "lowerarmr", "lowerarm_r", "r_forearm", "rightelbow", "rightforearm", "forearm_r", "forearmr", "右ひじ"],
	"r_hand": ["righthand", "right_hand", "handr", "hand_r", "r_hand", "右手", "右手首"],
	"l_upper_leg": ["leftupperleg", "left_upper_leg", "upperlegl", "upperleg_l", "lefthip", "left_hip", "leftleg", "left_leg", "thigh_l", "thighl", "leg_l", "legl", "左足"],
	"l_lower_leg": ["leftlowerleg", "left_lower_leg", "lowerlegl", "lowerleg_l", "leftknee", "left_knee", "knee_l", "shin_l", "shinl", "calf_l", "calfl", "左ひざ"],
	"r_upper_leg": ["rightupperleg", "right_upper_leg", "upperlegr", "upperleg_r", "righthip", "right_hip", "rightleg", "right_leg", "thigh_r", "thighr", "leg_r", "legr", "右足"],
	"r_lower_leg": ["rightlowerleg", "right_lower_leg", "lowerlegr", "lowerleg_r", "rightknee", "right_knee", "knee_r", "shin_r", "shinr", "calf_r", "calfr", "右ひざ"],
	"l_foot": ["leftfoot", "left_foot", "footl", "foot_l", "leftankle", "ankle_l", "anklel", "左足首"],
	"r_foot": ["rightfoot", "right_foot", "footr", "foot_r", "rightankle", "ankle_r", "ankler", "右足首"],
}

## Pure biomechanical gait evaluator (unit-testable):
## Stance phase keeps knee nearly straight (<= 0.16 rad); Swing phase tucks knee cleanly behind hip!
static func evaluate_leg_angles(speed: float, phase: float) -> Dictionary:
	var sp := clampf(speed, 0.0, 12.0)
	var t_run := clampf((sp - 2.6) / 6.2, 0.0, 1.0)
	# Restrained natural thigh swing: Walk ~20 deg (0.35), Jog ~31 deg (0.54), Sprint ~41 deg (0.72)
	var hip_amp := lerpf(0.35, 0.72, t_run)
	# Natural mid-swing knee tuck: Walk ~26 deg (0.45), Jog ~44 deg (0.76), Sprint ~58 deg (1.02)
	var knee_amp := lerpf(0.45, 1.02, t_run)

	var hip_pitch := -sin(phase) * hip_amp
	# Peak knee bend occurs cleanly at mid-swing (phase ~ 0.35 rad), nearly 0 during stance (phase ~ PI)
	var swing_tuck := pow(maxf(0.0, cos(phase - 0.35)), 1.65)
	var stance_cushion := 0.05 + 0.04 * t_run
	var knee_pitch := stance_cushion + swing_tuck * knee_amp
	# Natural ankle pitch counters thigh + knee so foot strikes cleanly and pushes off smoothly
	var ankle_pitch := -hip_pitch * 0.30 - knee_pitch * 0.24
	return {
		"hip": hip_pitch,
		"knee": knee_pitch,
		"ankle": ankle_pitch,
		"hip_amp": hip_amp,
		"knee_amp": knee_amp,
	}

static func stride_rate_for_speed(speed: float) -> float:
	if speed <= 0.05:
		return 0.0
	var sp := clampf(speed, 0.0, 12.0)
	var stride_len := lerpf(0.95, 1.75, clampf((sp - 1.5) / 7.5, 0.0, 1.0))
	return clampf((sp / stride_len) * PI, 0.0, 18.5)

func bind(root: Node, p_seed: float = 0.0) -> void:
	seed_offset = p_seed
	_blink_cd = 1.5 + fposmod(p_seed * 1.9, 2.8)
	skeleton = _find_skeleton(root)
	bones.clear()
	rest_rots.clear()
	global_rest_rots.clear()
	blink_shapes.clear()
	smile_shapes.clear()
	_collect_blend_shapes(root)

	if skeleton == null:
		return

	# Disable any conflicting native idle AnimationPlayer so our clean gait never fights it
	var ap := _find_anim_player(root)
	if ap != null:
		ap.stop()

	# 1) Exact Official VRM Humanoid Bone Map FIRST (100% immune to IK/twist helper bones & arbitrary naming!)
	if root.has_meta("vrm_humanoid_bones"):
		var vmap: Dictionary = root.get_meta("vrm_humanoid_bones")
		for std_key in VRM_STD_TO_KEY.keys():
			var internal_key: String = VRM_STD_TO_KEY[std_key]
			if bones.has(internal_key) or not vmap.has(std_key):
				continue
			var exact_name: String = str(vmap[std_key])
			var bidx := skeleton.find_bone(exact_name)
			if bidx >= 0:
				bones[internal_key] = bidx
				rest_rots[internal_key] = skeleton.get_bone_rest(bidx).basis.get_rotation_quaternion()
				global_rest_rots[internal_key] = skeleton.get_bone_global_rest(bidx).basis.get_rotation_quaternion()

	# 2) Fallback fuzzy matching (skipping IK / twist / helper bones!)
	var count := skeleton.get_bone_count()
	for i in range(count):
		var bname := skeleton.get_bone_name(i)
		var low_raw := bname.to_lower()
		if low_raw.contains("ik") or low_raw.contains("twist") or low_raw.contains("parent") or low_raw.contains("shoulderc") or low_raw.contains("shoulderp") or low_raw.begins_with("!"):
			continue
		var norm := low_raw.replace(" ", "").replace(".", "_").replace("-", "_").replace("j_bip_c_", "").replace("j_bip_l_", "left").replace("j_bip_r_", "right")
		for key in BONE_PATTERNS:
			if bones.has(key):
				continue
			for pat in BONE_PATTERNS[key]:
				if norm == pat or norm.ends_with(pat) or (pat.length() >= 5 and norm.contains(pat)):
					bones[key] = i
					rest_rots[key] = skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
					global_rest_rots[key] = skeleton.get_bone_global_rest(i).basis.get_rotation_quaternion()
					break

	skel_fwd = Vector3(0.0, 0.0, -1.0)
	if bones.has("l_upper_arm") and bones.has("r_upper_arm"):
		var lp := skeleton.get_bone_global_rest(int(bones["l_upper_arm"])).origin
		var rp := skeleton.get_bone_global_rest(int(bones["r_upper_arm"])).origin
		skel_fwd = Vector3(0.0, 0.0, 1.0) if (lp.x - rp.x) > 0.0 else Vector3(0.0, 0.0, -1.0)
	skel_left = Vector3.UP.cross(skel_fwd).normalized()

	var down_v := Vector3(0.0, -1.0, 0.0)
	if bones.has("l_upper_arm") and bones.has("l_lower_arm"):
		var l_dir := (skeleton.get_bone_global_rest(int(bones["l_lower_arm"])).origin - skeleton.get_bone_global_rest(int(bones["l_upper_arm"])).origin).normalized()
		l_rest_from_down = acos(clampf(l_dir.dot(down_v), -1.0, 1.0))
		var la := l_dir.cross(down_v)
		l_drop_axis = la.normalized() if la.length_squared() > 0.001 else skel_fwd
		var le := l_dir.cross(skel_fwd)
		l_elbow_axis = le.normalized() if le.length_squared() > 0.001 else Vector3.DOWN
	if bones.has("r_upper_arm") and bones.has("r_lower_arm"):
		var r_dir := (skeleton.get_bone_global_rest(int(bones["r_lower_arm"])).origin - skeleton.get_bone_global_rest(int(bones["r_upper_arm"])).origin).normalized()
		r_rest_from_down = acos(clampf(r_dir.dot(down_v), -1.0, 1.0))
		var ra := r_dir.cross(down_v)
		r_drop_axis = ra.normalized() if ra.length_squared() > 0.001 else -skel_fwd
		var re := r_dir.cross(skel_fwd)
		r_elbow_axis = re.normalized() if re.length_squared() > 0.001 else Vector3.UP

	if bones.has("hips"):
		hips_rest_pos = skeleton.get_bone_rest(int(bones["hips"])).origin

func get_right_hand_bone_name() -> String:
	if skeleton != null and bones.has("r_hand"):
		return skeleton.get_bone_name(int(bones["r_hand"]))
	return ""

func trigger_attack(dur: float, combo: int) -> void:
	attack_dur = maxf(0.22, dur)
	attack_timer = attack_dur
	attack_combo = combo

func update(delta: float, elapsed: float, speed_mps: float, is_airborne: bool, is_gliding: bool) -> void:
	_update_face(delta, elapsed)
	if skeleton == null or not is_instance_valid(skeleton):
		return

	if attack_timer > 0.0:
		attack_timer = maxf(0.0, attack_timer - delta)

	var is_moving := speed_mps > 0.25 and not is_airborne
	_move_blend = lerpf(_move_blend, clampf(speed_mps / 2.4, 0.0, 1.0) if is_moving else 0.0, minf(1.0, delta * 11.0))
	_air_blend = lerpf(_air_blend, 1.0 if (is_airborne and not is_gliding) else 0.0, minf(1.0, delta * 10.0))
	_glide_blend = lerpf(_glide_blend, 1.0 if is_gliding else 0.0, minf(1.0, delta * 9.0))

	var prev_phase := walk_phase
	if is_moving:
		walk_phase += delta * stride_rate_for_speed(speed_mps)
		if footstep_callback.is_valid():
			if int(floorf((prev_phase + PI * 0.5) / PI)) != int(floorf((walk_phase + PI * 0.5) / PI)):
				footstep_callback.call(speed_mps > 6.2)
	else:
		# Gently settle phase to neutral standing when stopping
		walk_phase = lerpf(walk_phase, roundf(walk_phase / PI) * PI, minf(1.0, delta * 8.0))

	var t := elapsed + seed_offset
	var breath := sin(t * 2.1) * 0.020
	var idle_sway := sin(t * 1.15) * 0.024 * (1.0 - _move_blend)
	var t_run := clampf((speed_mps - 2.6) / 6.2, 0.0, 1.0)

	# 1) Ground biomechanical legs (ZERO cocked-leg artifact!)
	var leg_l := evaluate_leg_angles(speed_mps, walk_phase)
	var leg_r := evaluate_leg_angles(speed_mps, walk_phase + PI)
	var l_hip := float(leg_l["hip"]) * _move_blend
	var l_knee := float(leg_l["knee"]) * _move_blend
	var l_ankle := float(leg_l["ankle"]) * _move_blend
	var r_hip := float(leg_r["hip"]) * _move_blend
	var r_knee := float(leg_r["knee"]) * _move_blend
	var r_ankle := float(leg_r["ankle"]) * _move_blend

	# Blend cleanly into Jump / Glide poses
	if _air_blend > 0.01:
		l_hip = lerpf(l_hip, -0.32, _air_blend)
		l_knee = lerpf(l_knee, 0.52, _air_blend)
		r_hip = lerpf(r_hip, 0.14, _air_blend)
		r_knee = lerpf(r_knee, 0.24, _air_blend)
	if _glide_blend > 0.01:
		var sw_g := sin(t * 2.8) * 0.06
		l_hip = lerpf(l_hip, 0.16 + sw_g, _glide_blend)
		l_knee = lerpf(l_knee, 0.26, _glide_blend)
		r_hip = lerpf(r_hip, 0.24 - sw_g, _glide_blend)
		r_knee = lerpf(r_knee, 0.38, _glide_blend)
		l_ankle = lerpf(l_ankle, 0.22, _glide_blend)
		r_ankle = lerpf(r_ankle, 0.22, _glide_blend)

	_set_skel_rot("l_upper_leg", _q_euler(l_hip))
	_set_skel_rot("l_lower_leg", _q_euler(l_knee))
	_set_skel_rot("l_foot", _q_euler(l_ankle))
	_set_skel_rot("r_upper_leg", _q_euler(r_hip))
	_set_skel_rot("r_lower_leg", _q_euler(r_knee))
	_set_skel_rot("r_foot", _q_euler(r_ankle))

	# 2) Pelvis & Spine: natural downward dip at widest stride (authentic weight!)
	var stride_dip := -absf(sin(walk_phase)) * lerpf(0.022, 0.042, t_run) * _move_blend
	if bones.has("hips"):
		skeleton.set_bone_pose_position(int(bones["hips"]), hips_rest_pos + Vector3(0.0, stride_dip, 0.0))

	var s_wave := sin(walk_phase)
	var lean_fwd := lerpf(0.0, lerpf(0.05, 0.18, t_run), _move_blend) + _glide_blend * 0.22
	var twist := s_wave * lerpf(0.06, 0.13, t_run) * _move_blend + idle_sway * 0.5
	_set_skel_rot("hips", _q_euler(lean_fwd * 0.20, -twist * 0.55, s_wave * 0.032 * _move_blend))
	_set_skel_rot("spine", _q_euler(lean_fwd * 0.45 + breath, twist * 0.45, -idle_sway * 0.25))
	_set_skel_rot("chest", _q_euler(lean_fwd * 0.35 + breath * 1.1, twist * 0.45, 0.0))
	_set_skel_rot("neck", _q_euler(-lean_fwd * 0.35 + look_pitch * 0.30, look_yaw * 0.35, 0.0))
	_set_skel_rot("head", _q_euler(-lean_fwd * 0.45 + look_pitch * 0.65, look_yaw * 0.65, sin(t * 0.8) * 0.022 * (1.0 - _move_blend)))

	# 3) Natural relaxed arms swinging opposite to legs (or graceful spread when gliding)
	var l_drop := maxf(0.0, l_rest_from_down - 0.18) - breath * 0.5
	var r_drop := maxf(0.0, r_rest_from_down - 0.18) - breath * 0.5
	var arm_amp := lerpf(0.28, 0.62, t_run) * _move_blend
	var l_arm_pitch := s_wave * arm_amp
	var r_arm_pitch := -s_wave * arm_amp
	var l_elbow := 0.16 + _move_blend * lerpf(0.18, 0.56, t_run) + maxf(0.0, -s_wave) * 0.16 * _move_blend
	var r_elbow := 0.16 + _move_blend * lerpf(0.18, 0.56, t_run) + maxf(0.0, s_wave) * 0.16 * _move_blend

	if _glide_blend > 0.01:
		l_drop = lerpf(l_drop, maxf(0.0, l_rest_from_down - 1.12), _glide_blend)
		r_drop = lerpf(r_drop, maxf(0.0, r_rest_from_down - 1.12), _glide_blend)
		l_arm_pitch = lerpf(l_arm_pitch, 0.22, _glide_blend)
		r_arm_pitch = lerpf(r_arm_pitch, 0.22, _glide_blend)
		l_elbow = lerpf(l_elbow, 0.24, _glide_blend)
		r_elbow = lerpf(r_elbow, 0.24, _glide_blend)

	if attack_timer > 0.0:
		var prog := clampf(1.0 - (attack_timer / attack_dur), 0.0, 1.0)
		var env := sin(prog * PI)
		r_drop = maxf(0.0, r_rest_from_down - 1.05 * env - 0.22)
		r_arm_pitch = lerpf(-1.05, 0.92, prog) if attack_combo != 1 else lerpf(0.75, -1.15, prog)
		r_elbow = 0.25 + 0.45 * (1.0 - env)

	_set_skel_rot("l_upper_arm", _q_euler(l_arm_pitch) * Quaternion(l_drop_axis, l_drop))
	_set_skel_rot("r_upper_arm", _q_euler(r_arm_pitch) * Quaternion(r_drop_axis, r_drop))
	_set_skel_rot("l_lower_arm", Quaternion(l_elbow_axis, l_elbow))
	_set_skel_rot("r_lower_arm", Quaternion(r_elbow_axis, r_elbow))

func _q_euler(pitch: float, yaw: float = 0.0, roll: float = 0.0) -> Quaternion:
	var q := Quaternion.IDENTITY
	if absf(yaw) > 0.0001:
		q = Quaternion(Vector3.UP, yaw) * q
	if absf(pitch) > 0.0001:
		q = q * Quaternion(skel_left, pitch)
	if absf(roll) > 0.0001:
		q = q * Quaternion(skel_fwd, roll)
	return q

func _set_skel_rot(key: String, skel_q: Quaternion) -> void:
	if not bones.has(key):
		return
	var idx: int = int(bones[key])
	var rest_q: Quaternion = rest_rots[key]
	var g_rest: Quaternion = global_rest_rots[key]
	var local_delta := g_rest.inverse() * skel_q * g_rest
	skeleton.set_bone_pose_rotation(idx, (rest_q * local_delta).normalized())

func _update_face(delta: float, elapsed: float) -> void:
	var blink_v := 0.0
	if _blink_prog >= 0.0:
		_blink_prog += delta * 7.8
		if _blink_prog >= 1.0:
			_blink_prog = -1.0
			_blink_cd = randf_range(2.2, 5.0)
		else:
			blink_v = sin(_blink_prog * PI)
	else:
		_blink_cd -= delta
		if _blink_cd <= 0.0:
			_blink_prog = 0.0
	for b in blink_shapes:
		var mi: MeshInstance3D = b["mesh"]
		if is_instance_valid(mi):
			mi.set_blend_shape_value(int(b["idx"]), blink_v)
	var smile_v := clampf(0.18 + sin((elapsed + seed_offset) * 0.6) * 0.06, 0.0, 0.30)
	for s in smile_shapes:
		var mi: MeshInstance3D = s["mesh"]
		if is_instance_valid(mi):
			mi.set_blend_shape_value(int(s["idx"]), smile_v)

func _collect_blend_shapes(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh is ArrayMesh:
			var am := mi.mesh as ArrayMesh
			for i in range(am.get_blend_shape_count()):
				var bn := String(am.get_blend_shape_name(i)).to_lower()
				if bn == "blink" or bn == "fcl_eye_close" or bn.contains("eye_close") or bn.contains("まばたき"):
					blink_shapes.append({"mesh": mi, "idx": i})
				elif bn == "joy" or bn == "happy" or bn == "fcl_all_joy" or bn.contains("smile") or bn.contains("にこり"):
					smile_shapes.append({"mesh": mi, "idx": i})
	for c in node.get_children():
		_collect_blend_shapes(c)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var f := _find_anim_player(c)
		if f != null:
			return f
	return null
