class_name HumanoidAnimator
extends RefCounted

const LP = preload("res://entities/player/locomotion_profile.gd")

## Living Anime Humanoid Animator for Godot 4 VRM 0.x / VRM 1.0 / Blender glTF Rigs:
## - Universal Skeleton-Space Kinematics via get_bone_global_rest() (100% immune to Blender/VRM 1.0 rotated bone axes!)
## - Real VRM BlendShape Auto-Blinking (natural randomized blinks + occasional double-blink!)
## - Real VRM Smile & Mouth Lip-Sync BlendShapes during greetings & dialogues
## - Lively breathing, gentle hip weight-shift, head look-at tracking, hand-wave greetings, run/glide/attack!

var skeleton: Skeleton3D = null
var anim_player: AnimationPlayer = null
var has_native_idle: bool = false
var bones: Dictionary = {}
var rest_rots: Dictionary = {}
var global_rest_rots: Dictionary = {}

# Auto-derived universal skeleton-space axes (valid on BOTH VRM 0.x -Z & VRM 1.0 +Z & Blender Y-bone rigs!)
var skel_fwd: Vector3 = Vector3(0.0, 0.0, -1.0)
var skel_left: Vector3 = Vector3(-1.0, 0.0, 0.0)
var l_drop_axis: Vector3 = Vector3(0.0, 0.0, 1.0)
var r_drop_axis: Vector3 = Vector3(0.0, 0.0, -1.0)
var l_elbow_axis: Vector3 = Vector3(0.0, -1.0, 0.0)
var r_elbow_axis: Vector3 = Vector3(0.0, 1.0, 0.0)
var l_rest_from_down: float = 1.50
var r_rest_from_down: float = 1.50
var hips_rest_pos: Vector3 = Vector3.ZERO

var walk_phase: float = 0.0
var attack_timer: float = 0.0
var attack_max_dur: float = 0.45
var attack_combo_idx: int = 0
var hurt_timer: float = 0.0
var greet_timer: float = 0.0
var talk_timer: float = 0.0
var is_swimming_pose: bool = false
var is_falling_fast: bool = false
var boss_pose: String = ""
var look_yaw: float = 0.0
var look_pitch: float = 0.0
var personality_seed: float = 0.0

# --- P0/P1: 步态配置（男/女/长者/灵童）与脚部贴地 ---
var profile: Dictionary = {}
## 脚骨位置补偿默认关闭：历史上此功能逐帧累加导致脚骨漂移十几米（腿被扯歪）。
## 行走迈步由腿骨旋转驱动（已验证有效），无需改脚骨位置。需要时可手动开启（已修为从基准重算+限幅）。
var foot_ik_enabled: bool = false
var _ground_y_local: float = 0.0       # 模型局部空间里的地面高度（由脚骨 rest 推出）
var _foot_ik_blend: float = 0.0        # 平滑启用，避免首帧跳变
var foot_base_pos: Dictionary = {}     # 脚骨 pose position 基准（每帧从这里重算，禁止累加！）
var footstep_callback: Callable = Callable()
var secondary_bones: Array[int] = []
var _spring_pos: Array[float] = []
var _spring_vel: Array[float] = []

# BlendShape targets: Array of {"mesh": MeshInstance3D, "idx": int}
var blink_shapes: Array[Dictionary] = []
var smile_shapes: Array[Dictionary] = []
var mouth_shapes: Array[Dictionary] = []

var _blink_cooldown: float = 2.6
var _blink_prog: float = -1.0
var _double_blink_queued: bool = false

const BONE_PATTERNS := {
	"hips": ["hips", "hipmaster", "pelvis", "root", "センター", "腰"],
	"spine": ["spine", "torso", "上半身"],
	"chest": ["chest", "upperchest", "torso2", "上半身2"],
	"neck": ["neck", "首"],
	"head": ["head", "頭"],
	"l_upper_arm": ["leftupperarm", "left_upper_arm", "leftarm", "left_arm", "l_upperarm", "upperarm_l", "upper_arm_l", "arm_l", "upperarml", "arm_l", "左腕"],
	"l_lower_arm": ["leftlowerarm", "left_lower_arm", "leftelbow", "left_elbow", "leftforearm", "l_forearm", "lowerarm_l", "lower_arm_l", "forearm_l", "lowerarml", "左ひじ"],
	"r_upper_arm": ["rightupperarm", "right_upper_arm", "rightarm", "right_arm", "r_upperarm", "upperarm_r", "upper_arm_r", "arm_r", "upperarmr", "右腕"],
	"r_lower_arm": ["rightlowerarm", "right_lower_arm", "rightelbow", "right_elbow", "rightforearm", "r_forearm", "lowerarm_r", "lower_arm_r", "forearm_r", "lowerarmr", "右ひじ"],
	"r_hand": ["righthand", "right_hand", "r_hand", "hand_r", "handr", "右手", "右手首"],
	"l_upper_leg": ["leftupperleg", "left_upper_leg", "lefthip", "left_hip", "leftleg", "left_leg", "upperleg_l", "upper_leg_l", "upperlegl", "thighl", "l_thigh", "thigh_l", "leg_l", "左足"],
	"l_lower_leg": ["leftlowerleg", "left_lower_leg", "leftknee", "left_knee", "lowerleg_l", "lower_leg_l", "lowerlegl", "calfl", "shinl", "knee_l", "l_shin", "calf_l", "左ひざ"],
	"r_upper_leg": ["rightupperleg", "right_upper_leg", "righthip", "right_hip", "rightleg", "right_leg", "upperleg_r", "upper_leg_r", "upperlegr", "thighr", "r_thigh", "thigh_r", "leg_r", "右足"],
	"r_lower_leg": ["rightlowerleg", "right_lower_leg", "rightknee", "right_knee", "lowerleg_r", "lower_leg_r", "lowerlegr", "calfr", "shinr", "knee_r", "r_shin", "calf_r", "右ひざ"],
	"l_foot": ["leftfoot", "left_foot", "leftankle", "left_ankle", "l_ankle", "ankle_l", "foot_l", "footl", "anklel", "左足首"],
	"r_foot": ["rightfoot", "right_foot", "rightankle", "right_ankle", "r_ankle", "ankle_r", "foot_r", "footr", "ankler", "右足首"],
	"l_toe": ["lefttoe", "left_toe", "l_toe", "toe_l", "toel", "左つま先"],
	"r_toe": ["righttoe", "right_toe", "r_toe", "toe_r", "toer", "右つま先"],
}

func bind(root: Node, seed_offset: float = 0.0) -> void:
	personality_seed = seed_offset
	_blink_cooldown = 1.4 + fposmod(seed_offset * 1.73, 2.8)
	skeleton = _find_skeleton(root)
	bones.clear()
	rest_rots.clear()
	global_rest_rots.clear()
	blink_shapes.clear()
	smile_shapes.clear()
	mouth_shapes.clear()

	_collect_blend_shapes(root)

	anim_player = _find_anim_player(root)
	has_native_idle = false
	if anim_player != null:
		for an in anim_player.get_animation_list():
			if an.to_lower().contains("idle") or an.to_lower().contains("stand"):
				var clip := anim_player.get_animation(an)
				if clip != null:
					clip.loop_mode = Animation.LOOP_LINEAR
				anim_player.play(an)
				has_native_idle = true
				break

	if skeleton == null:
		return

	var count := skeleton.get_bone_count()
	secondary_bones.clear()
	_spring_pos.clear()
	_spring_vel.clear()
	for i in range(count):
		var bname := skeleton.get_bone_name(i)
		var lower_name := String(bname).to_lower()
		if secondary_bones.size() < 8 and (
			lower_name.contains("hair") or lower_name.contains("skirt") or lower_name.contains("dress")
			or lower_name.contains("ribbon") or lower_name.contains("cape") or lower_name.contains("髪")
			or lower_name.contains("スカート") or lower_name.contains("裙")
		):
			secondary_bones.append(i)
			_spring_pos.append(0.0)
			_spring_vel.append(0.0)
		var norm := bname.to_lower().replace(" ", "").replace(".", "_").replace("-", "_").replace("j_bip_c_", "").replace("j_bip_l_", "left").replace("j_bip_r_", "right")
		for key in BONE_PATTERNS:
			if bones.has(key):
				continue
			for pat in BONE_PATTERNS[key]:
				if norm == pat or norm.ends_with(pat) or (pat.length() >= 5 and norm.contains(pat)):
					bones[key] = i
					rest_rots[key] = skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
					global_rest_rots[key] = skeleton.get_bone_global_rest(i).basis.get_rotation_quaternion()
					break

	# Auto-derive exact skeleton-space facing (+Z for VRM 1.0, -Z for VRM 0.x) & true arm-drop axes!
	skel_fwd = Vector3(0.0, 0.0, -1.0)
	if bones.has("l_upper_arm") and bones.has("r_upper_arm"):
		var lp := skeleton.get_bone_global_rest(int(bones["l_upper_arm"])).origin
		var rp := skeleton.get_bone_global_rest(int(bones["r_upper_arm"])).origin
		var lr_dx := lp.x - rp.x
		# If left shoulder is at +X relative to right shoulder, skeleton faces +Z (VRM 1.0); else -Z (VRM 0.x)
		skel_fwd = Vector3(0.0, 0.0, 1.0) if lr_dx > 0.0 else Vector3(0.0, 0.0, -1.0)
	skel_left = Vector3.UP.cross(skel_fwd).normalized()

	l_drop_axis = skel_left.cross(Vector3.DOWN).normalized()
	r_drop_axis = (-skel_left).cross(Vector3.DOWN).normalized()
	l_elbow_axis = skel_left.cross(skel_fwd).normalized()
	r_elbow_axis = (-skel_left).cross(skel_fwd).normalized()
	l_rest_from_down = 1.50
	r_rest_from_down = 1.50
	if bones.has("hips"):
		hips_rest_pos = skeleton.get_bone_rest(int(bones["hips"])).origin

	if bones.has("l_upper_arm") and bones.has("l_lower_arm"):
		var l_u := skeleton.get_bone_global_rest(int(bones["l_upper_arm"])).origin
		var l_l := skeleton.get_bone_global_rest(int(bones["l_lower_arm"])).origin
		var l_dir := (l_l - l_u).normalized()
		if l_dir.length_squared() > 0.001:
			l_rest_from_down = acos(clampf(l_dir.dot(Vector3.DOWN), -1.0, 1.0))
			var ax := l_dir.cross(Vector3.DOWN)
			if ax.length_squared() > 0.0001:
				l_drop_axis = ax.normalized()
			var eax := l_dir.cross(skel_fwd)
			if eax.length_squared() > 0.0001:
				l_elbow_axis = eax.normalized()

	if bones.has("r_upper_arm") and bones.has("r_lower_arm"):
		var r_u := skeleton.get_bone_global_rest(int(bones["r_upper_arm"])).origin
		var r_l := skeleton.get_bone_global_rest(int(bones["r_lower_arm"])).origin
		var r_dir := (r_l - r_u).normalized()
		if r_dir.length_squared() > 0.001:
			r_rest_from_down = acos(clampf(r_dir.dot(Vector3.DOWN), -1.0, 1.0))
			var ax := r_dir.cross(Vector3.DOWN)
			if ax.length_squared() > 0.0001:
				r_drop_axis = ax.normalized()
			var eax := r_dir.cross(skel_fwd)
			if eax.length_squared() > 0.0001:
				r_elbow_axis = eax.normalized()

	# P0: 由模型文件名推断步态原型（外部可在 bind 后 set_profile 覆盖）
	if profile.is_empty():
		profile = LP.for_hint(root.name)
	# 脚底贴地基准：取双脚/脚趾 rest 全局高度的最低点
	var lowest_foot := 9999.0
	for key in ["l_foot", "r_foot", "l_toe", "r_toe"]:
		if bones.has(key):
			var fy: float = skeleton.get_bone_global_rest(int(bones[key])).origin.y
			lowest_foot = minf(lowest_foot, fy)
	_ground_y_local = 0.0 if lowest_foot > 9000.0 else lowest_foot
	_foot_ik_blend = 0.0
	# 记录脚骨初始 pose position：IK 每帧必须从基准重算，绝不能在上一帧结果上累加，
	# 否则脚骨会逐帧漂移十几米（截图里腿被扯到小腿上的根因）。
	foot_base_pos.clear()
	for side in ["l", "r"]:
		var fk: String = String(side) + "_foot"
		if bones.has(fk):
			foot_base_pos[side] = skeleton.get_bone_pose_position(int(bones[fk]))

func set_profile(p: Dictionary) -> void:
	profile = p.duplicate(true)

func get_profile_key() -> String:
	return String(profile.get("key", "fem"))

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var f := _find_anim_player(c)
		if f != null:
			return f
	return null

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var found := _find_skeleton(c)
		if found != null:
			return found
	return null

func _collect_blend_shapes(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh is ArrayMesh:
			var am := mi.mesh as ArrayMesh
			var bcount := am.get_blend_shape_count()
			var has_unified_blink := false
			var lr_blinks: Array[Dictionary] = []
			for i in range(bcount):
				var bname: String = String(am.get_blend_shape_name(i)).to_lower()
				if (bname == "blink" or bname.contains("eye_close") or bname.contains("eyeclose") or bname.contains("まばたき") or bname.contains("闭眼")) and not bname.contains("left") and not bname.contains("right") and not bname.ends_with("_l") and not bname.ends_with("_r"):
					blink_shapes.append({"mesh": mi, "idx": i})
					has_unified_blink = true
				elif bname.contains("blink") or bname.contains("eye_close") or bname.contains("wink") or bname.contains("ウィンク"):
					# Avoid picking secondary wink variants (ウィンク２) when primary left/right wink exists
					if not bname.contains("２") and not bname.contains("2"):
						lr_blinks.append({"mesh": mi, "idx": i})
				if bname == "joy" or bname == "fun" or bname == "happy" or bname.contains("all_joy") or bname.contains("eye_joy") or bname.contains("smile") or bname.contains("にっこり") or bname.contains("にこり") or bname.contains("にやり") or bname.contains("微笑"):
					if smile_shapes.size() < 3:
						smile_shapes.append({"mesh": mi, "idx": i})
				if bname == "a" or bname == "aa" or bname.ends_with("_a") or bname.contains("mth_a") or bname.contains("mouth_a") or bname == "あ" or bname.ends_with(".あ"):
					if mouth_shapes.size() < 2:
						mouth_shapes.append({"mesh": mi, "idx": i})
			if not has_unified_blink and lr_blinks.size() > 0:
				for item in lr_blinks:
					if blink_shapes.size() < 2:
						blink_shapes.append(item)
	for c in node.get_children():
		_collect_blend_shapes(c)

func get_right_hand_bone_name() -> String:
	if skeleton == null or not bones.has("r_hand"):
		return ""
	return skeleton.get_bone_name(int(bones["r_hand"]))

func trigger_attack(duration: float = 0.45, combo_idx: int = 0) -> void:
	attack_max_dur = maxf(0.18, duration)
	attack_timer = maxf(attack_timer, duration)
	attack_combo_idx = clampi(combo_idx, 0, 2)

func trigger_hurt(duration: float = 0.34) -> void:
	hurt_timer = maxf(hurt_timer, duration)

func trigger_greet(duration: float = 2.4) -> void:
	greet_timer = maxf(greet_timer, duration)
	talk_timer = maxf(talk_timer, duration * 0.9)

func trigger_talk(duration: float = 2.8) -> void:
	talk_timer = maxf(talk_timer, duration)

func set_look_target_angles(yaw: float, pitch: float = 0.0) -> void:
	look_yaw = clampf(yaw, -0.78, 0.78)
	look_pitch = clampf(pitch, -0.35, 0.35)

func set_boss_pose(pose_name: String) -> void:
	boss_pose = pose_name

func set_swimming(swimming: bool) -> void:
	is_swimming_pose = swimming

func set_falling_fast(falling: bool) -> void:
	is_falling_fast = falling

## Applies a skeleton-space rotation Quaternion to any bone regardless of Blender/VRM local bone roll!
func _set_bone_skel_quat(key: String, q_skel: Quaternion) -> void:
	if skeleton == null or not bones.has(key):
		return
	var idx: int = bones[key]
	var base_q: Quaternion = rest_rots[key]
	var g_q: Quaternion = global_rest_rots[key]
	var local_delta: Quaternion = g_q.inverse() * q_skel * g_q
	skeleton.set_bone_pose_rotation(idx, (base_q * local_delta).normalized())

## Helper: builds skeleton-space quaternion from pitch (around skel_left: +leans fwd / swings limb back), yaw (around UP), roll (around skel_fwd)
func _skel_q(pitch: float, yaw: float = 0.0, roll: float = 0.0) -> Quaternion:
	var q := Quaternion.IDENTITY
	if absf(yaw) > 0.0001:
		q = Quaternion(Vector3.UP, yaw) * q
	if absf(pitch) > 0.0001:
		q = Quaternion(skel_left, pitch) * q
	if absf(roll) > 0.0001:
		q = Quaternion(skel_fwd, roll) * q
	return q

func _update_facial_expressions(delta: float, elapsed: float) -> void:
	# 1) Natural Human Randomized Auto-Blink (every 2.2 .. 4.8s + occasional cute double-blink!)
	var blink_val := 0.0
	if _blink_prog >= 0.0:
		_blink_prog += delta
		var dur := 0.22
		if _blink_prog >= dur:
			_blink_prog = -1.0
			if _double_blink_queued:
				_double_blink_queued = false
				_blink_cooldown = 0.14
			else:
				_blink_cooldown = 2.2 + randf() * 2.6
				_double_blink_queued = randf() < 0.22
		else:
			var t := _blink_prog / dur
			if t < 0.36:
				blink_val = t / 0.36
			elif t < 0.52:
				blink_val = 1.0
			else:
				blink_val = 1.0 - (t - 0.52) / 0.48
	else:
		_blink_cooldown -= delta
		if _blink_cooldown <= 0.0:
			_blink_prog = 0.0

	for bs in blink_shapes:
		var m: MeshInstance3D = bs["mesh"]
		if is_instance_valid(m):
			m.set_blend_shape_value(bs["idx"], clampf(blink_val, 0.0, 1.0))

	# 2) Warm Smile during greetings / chatting
	var smile_val := 0.14 + 0.08 * sin(elapsed * 0.9 + personality_seed)
	if greet_timer > 0.0 or talk_timer > 0.0:
		smile_val = 0.68
	for ss in smile_shapes:
		var m: MeshInstance3D = ss["mesh"]
		if is_instance_valid(m):
			m.set_blend_shape_value(ss["idx"], clampf(smile_val, 0.0, 0.85))

	# 3) Animated Lip-Sync Mouth Movement while talking
	var mouth_val := 0.0
	if talk_timer > 0.0:
		var syl := sin(elapsed * 16.0 + personality_seed) * 0.5 + 0.5
		var syl2 := cos(elapsed * 9.5 - personality_seed * 1.3) * 0.5 + 0.5
		mouth_val = clampf(syl * syl2 * 0.88, 0.0, 0.82)
	for ms in mouth_shapes:
		var m: MeshInstance3D = ms["mesh"]
		if is_instance_valid(m):
			m.set_blend_shape_value(ms["idx"], mouth_val)

## 速度匹配步态参数（纯函数，可单测）：由「步幅模型」推导步频与大腿摆幅，
## 使视觉步幅 ≈ 实际位移，消除滑步。leg_len≈0.85m，视觉步幅=2*0.85*sin(amp)。
## 步行(2.8m/s)≈2.6步/秒 零滑步；冲刺(13m/s)为风格化快频（滑步<20%）。
static func gait_params(speed: float) -> Dictionary:
	var sp := clampf(speed, 0.0, 14.0)
	var target_stride := lerpf(0.9, 1.9, clampf((sp - 1.2) / 9.0, 0.0, 1.0))
	var stride_rate := clampf(sp / target_stride * PI, 0.0, 22.0)
	var leg_amp := clampf(asin(clampf(target_stride / 1.7, 0.0, 0.94)), 0.0, 1.25)
	return {
		"stride_rate": stride_rate,
		"leg_amp": leg_amp,
		"knee_peak": leg_amp * 1.05,
		"arm_swing": leg_amp * 0.82,
		"target_stride": target_stride,
	}

func update(delta: float, elapsed: float, speed_ratio: float, is_airborne: bool, is_gliding: bool, actual_speed: float = -1.0) -> void:
	if attack_timer > 0.0:
		attack_timer = maxf(0.0, attack_timer - delta)
	if hurt_timer > 0.0:
		hurt_timer = maxf(0.0, hurt_timer - delta)
	if greet_timer > 0.0:
		greet_timer = maxf(0.0, greet_timer - delta)
	if talk_timer > 0.0:
		talk_timer = maxf(0.0, talk_timer - delta)

	_update_facial_expressions(delta, elapsed)

	if skeleton == null:
		return

	# 每帧先把脚骨复位到绑定时的基准，保证空中/游泳/滑翔等提前 return 分支也不残留上一帧的 IK 位移。
	if foot_ik_enabled and skeleton != null:
		for side in ["l", "r"]:
			if foot_base_pos.has(side) and bones.has(String(side) + "_foot"):
				skeleton.set_bone_pose_position(int(bones[String(side) + "_foot"]), foot_base_pos[side])

	var moving := speed_ratio > 0.06
	var prev_phase := walk_phase
	# 速度匹配步频：actual_speed 由控制器传入（m/s）；旧调用方回退 ratio*6.2 保持兼容
	var gait_speed := actual_speed if actual_speed >= 0.0 else speed_ratio * 6.2
	var gp := gait_params(gait_speed)
	var stride_rate := float(gp["stride_rate"]) * float(profile.get("rate_mul", 1.0))
	if moving and not is_airborne:
		walk_phase += delta * stride_rate
	else:
		walk_phase = lerpf(walk_phase, roundf(walk_phase / TAU) * TAU, minf(1.0, delta * 8.0))
	# P3: 每半周期（左右脚交替落地）触发一次脚步特效回调
	if moving and not is_airborne and footstep_callback.is_valid():
		if floorf(prev_phase / PI) != floorf(walk_phase / PI):
			footstep_callback.call(int(floorf(walk_phase / PI)) % 2)

	var s := sin(walk_phase)
	var c := cos(walk_phase)
	var move_w := clampf(speed_ratio, 0.0, 1.45)
	var run_w := clampf(speed_ratio, 0.0, 1.0)

	# Reset vertical hips stride bounce cleanly unless actively running on ground
	if bones.has("hips"):
		var bob_y := (absf(s) - 0.5) * 0.05 * run_w * float(profile.get("bob_mul", 1.0)) if (moving and not is_airborne and not is_gliding and boss_pose.is_empty()) else 0.0
		skeleton.set_bone_pose_position(int(bones["hips"]), hips_rest_pos + Vector3(0.0, bob_y, 0.0))

	var t_off := elapsed + personality_seed
	var breath := sin(t_off * 2.0) * 0.032
	var hip_sway := float(profile.get("hip_sway", 0.02))
	var idle_sway := (sin(t_off * 1.15) * 0.040 + s * hip_sway * 0.35) * (1.0 - minf(1.0, move_w))

	# Target relaxed angle from straight-down (~24° = 0.42 rad) -> automatically adapts to BOTH T-Pose (90°) and A-Pose (55°)!
	var target_idle_from_down := 0.42
	var l_idle_drop := maxf(0.18, l_rest_from_down - target_idle_from_down)
	var r_idle_drop := maxf(0.18, r_rest_from_down - target_idle_from_down)

	# Crisp physical hit-flinch recoil pose when hero takes damage!
	if hurt_timer > 0.0 and boss_pose.is_empty():
		var hw := sin(clampf(hurt_timer / 0.34, 0.0, 1.0) * PI)
		_set_bone_skel_quat("spine", _skel_q(-0.34 * hw, 0.14 * hw))
		_set_bone_skel_quat("chest", _skel_q(-0.22 * hw))
		_set_bone_skel_quat("head", _skel_q(-0.24 * hw, -0.18 * hw))
		_set_bone_skel_quat("l_upper_arm", _skel_q(-0.55 * hw) * Quaternion(l_drop_axis, lerpf(l_idle_drop, 0.35, hw)))
		_set_bone_skel_quat("r_upper_arm", _skel_q(-0.55 * hw) * Quaternion(r_drop_axis, lerpf(r_idle_drop, 0.35, hw)))
		_set_bone_skel_quat("l_lower_arm", _skel_q(-0.72 * hw))
		_set_bone_skel_quat("r_lower_arm", _skel_q(-0.72 * hw))
		return

	# Dedicated Expressive Boss Sovereign Casting Poses (100% eliminates T-Pose during Boss skills!)
	if not boss_pose.is_empty():
		var pulse_osc := sin(t_off * 6.5) * 0.06
		if boss_pose == "charge_raise":
			# Arms raised dramatically high overhead channeling cosmic power!
			_set_bone_skel_quat("hips", Quaternion.IDENTITY)
			_set_bone_skel_quat("spine", _skel_q(-0.14))
			_set_bone_skel_quat("chest", _skel_q(-0.12))
			_set_bone_skel_quat("head", _skel_q(-0.18, sin(t_off * 2.4) * 0.06))
			_set_bone_skel_quat("l_upper_arm", _skel_q(-0.32) * Quaternion(l_drop_axis, -(1.18 + pulse_osc)))
			_set_bone_skel_quat("r_upper_arm", _skel_q(-0.32) * Quaternion(r_drop_axis, -(1.18 + pulse_osc)))
			_set_bone_skel_quat("l_lower_arm", _skel_q(-0.34))
			_set_bone_skel_quat("r_lower_arm", _skel_q(-0.34))
			_set_bone_skel_quat("l_upper_leg", _skel_q(0.18))
			_set_bone_skel_quat("r_upper_leg", _skel_q(0.32))
			_set_bone_skel_quat("l_lower_leg", _skel_q(0.30))
			_set_bone_skel_quat("r_lower_leg", _skel_q(0.52))
			return
		elif boss_pose == "charge_push":
			# Right arm thrust dead-forward pointing straight at player, left arm swept majestically back!
			_set_bone_skel_quat("hips", _skel_q(0.0, -0.18))
			_set_bone_skel_quat("spine", _skel_q(0.06, 0.24))
			_set_bone_skel_quat("chest", _skel_q(0.04, 0.14))
			_set_bone_skel_quat("head", _skel_q(-0.06, -0.18))
			_set_bone_skel_quat("r_upper_arm", _skel_q(-1.52 + pulse_osc) * Quaternion(r_drop_axis, r_rest_from_down - 0.12))
			_set_bone_skel_quat("r_lower_arm", _skel_q(-0.12))
			_set_bone_skel_quat("l_upper_arm", _skel_q(0.42, -0.22) * Quaternion(l_drop_axis, l_idle_drop * 0.80))
			_set_bone_skel_quat("l_lower_arm", _skel_q(-0.32))
			_set_bone_skel_quat("l_upper_leg", _skel_q(-0.12))
			_set_bone_skel_quat("r_upper_leg", _skel_q(0.24))
			_set_bone_skel_quat("l_lower_leg", _skel_q(0.20))
			_set_bone_skel_quat("r_lower_leg", _skel_q(0.36))
			return
		elif boss_pose == "slam_release":
			# Violent downward cleave / release swing!
			_set_bone_skel_quat("hips", _skel_q(0.08))
			_set_bone_skel_quat("spine", _skel_q(0.28))
			_set_bone_skel_quat("chest", _skel_q(0.16))
			_set_bone_skel_quat("head", _skel_q(-0.12))
			_set_bone_skel_quat("l_upper_arm", _skel_q(-0.56) * Quaternion(l_drop_axis, l_rest_from_down - 0.16))
			_set_bone_skel_quat("r_upper_arm", _skel_q(-0.62) * Quaternion(r_drop_axis, r_rest_from_down - 0.16))
			_set_bone_skel_quat("l_lower_arm", _skel_q(-0.42))
			_set_bone_skel_quat("r_lower_arm", _skel_q(-0.42))
			_set_bone_skel_quat("l_upper_leg", _skel_q(0.12))
			_set_bone_skel_quat("r_upper_leg", _skel_q(-0.18))
			_set_bone_skel_quat("l_lower_leg", _skel_q(0.28))
			_set_bone_skel_quat("r_lower_leg", _skel_q(0.36))
			return
		elif boss_pose == "stagger":
			# Vulnerable broken-guard stagger pose
			_set_bone_skel_quat("hips", _skel_q(0.10))
			_set_bone_skel_quat("spine", _skel_q(0.36, sin(t_off * 4.0) * 0.08))
			_set_bone_skel_quat("chest", _skel_q(0.22))
			_set_bone_skel_quat("head", _skel_q(0.34, sin(t_off * 3.0) * 0.12))
			_set_bone_skel_quat("l_upper_arm", _skel_q(-0.22) * Quaternion(l_drop_axis, l_rest_from_down - 0.14))
			_set_bone_skel_quat("r_upper_arm", _skel_q(-0.22) * Quaternion(r_drop_axis, r_rest_from_down - 0.14))
			_set_bone_skel_quat("l_lower_arm", _skel_q(-0.18))
			_set_bone_skel_quat("r_lower_arm", _skel_q(-0.18))
			_set_bone_skel_quat("l_upper_leg", _skel_q(-0.24))
			_set_bone_skel_quat("r_upper_leg", _skel_q(-0.20))
			_set_bone_skel_quat("l_lower_leg", _skel_q(0.52))
			_set_bone_skel_quat("r_lower_leg", _skel_q(0.46))
			return

	if is_gliding:
		# Elegant anime aerial gliding posture (arms swept gracefully back & down ~52°, NEVER T-Pose!)
		var l_glide_drop := maxf(0.10, l_rest_from_down - 0.68) + sin(t_off * 3.0) * 0.05
		var r_glide_drop := maxf(0.10, r_rest_from_down - 0.68) + sin(t_off * 3.0) * 0.05
		_set_bone_skel_quat("hips", Quaternion.IDENTITY)
		_set_bone_skel_quat("spine", _skel_q(0.18))
		_set_bone_skel_quat("chest", _skel_q(0.12))
		_set_bone_skel_quat("head", _skel_q(-0.18, sin(t_off * 1.1) * 0.06))
		_set_bone_skel_quat("l_upper_arm", _skel_q(0.28, -0.22) * Quaternion(l_drop_axis, l_glide_drop))
		_set_bone_skel_quat("r_upper_arm", _skel_q(0.28, 0.22) * Quaternion(r_drop_axis, r_glide_drop))
		_set_bone_skel_quat("l_lower_arm", _skel_q(-0.28))
		_set_bone_skel_quat("r_lower_arm", _skel_q(-0.28))
		_set_bone_skel_quat("l_upper_leg", _skel_q(0.22))
		_set_bone_skel_quat("r_upper_leg", _skel_q(0.38))
		_set_bone_skel_quat("l_lower_leg", _skel_q(0.42))
		_set_bone_skel_quat("r_lower_leg", _skel_q(0.62))
		return

	# Graceful anime breaststroke swimming pose when wading/swimming in Spirit Lakes!
	if is_swimming_pose and not is_gliding and boss_pose.is_empty():
		var stroke := t_off * (4.6 if moving else 2.2)
		var arm_sweep := sin(stroke) * (0.72 if moving else 0.25)
		var arm_fwd := -0.85 + cos(stroke) * (0.45 if moving else 0.14)
		var kick := sin(stroke * 2.0) * (0.38 if moving else 0.14)
		_set_bone_skel_quat("hips", _skel_q(0.28, sin(stroke) * 0.08))
		_set_bone_skel_quat("spine", _skel_q(0.24))
		_set_bone_skel_quat("chest", _skel_q(0.14))
		_set_bone_skel_quat("head", _skel_q(-0.46, sin(t_off * 1.2) * 0.08))
		_set_bone_skel_quat("l_upper_arm", _skel_q(arm_fwd, -0.35 - arm_sweep) * Quaternion(l_drop_axis, l_idle_drop * 0.55))
		_set_bone_skel_quat("r_upper_arm", _skel_q(arm_fwd, 0.35 + arm_sweep) * Quaternion(r_drop_axis, r_idle_drop * 0.55))
		_set_bone_skel_quat("l_lower_arm", Quaternion(l_elbow_axis, 0.42 + maxf(0.0, arm_sweep) * 0.35))
		_set_bone_skel_quat("r_lower_arm", Quaternion(r_elbow_axis, 0.42 + maxf(0.0, arm_sweep) * 0.35))
		_set_bone_skel_quat("l_upper_leg", _skel_q(0.32 + kick))
		_set_bone_skel_quat("r_upper_leg", _skel_q(0.32 - kick))
		_set_bone_skel_quat("l_lower_leg", _skel_q(0.34 + maxf(0.0, -kick) * 0.4))
		_set_bone_skel_quat("r_lower_leg", _skel_q(0.34 + maxf(0.0, kick) * 0.4))
		return

	if is_airborne:
		if is_falling_fast:
			# Visceral high-speed free-fall plummet pose: arms thrown up flailing against wind rush, legs kicking!
			var flail := sin(t_off * 14.0) * 0.34
			_set_bone_skel_quat("hips", _skel_q(-0.22, 0.0, sin(t_off * 9.0) * 0.08))
			_set_bone_skel_quat("spine", _skel_q(-0.26))
			_set_bone_skel_quat("head", _skel_q(0.28))
			_set_bone_skel_quat("l_upper_arm", _skel_q(-2.15 + flail, -0.35) * Quaternion(l_drop_axis, -0.35))
			_set_bone_skel_quat("r_upper_arm", _skel_q(-2.15 - flail, 0.35) * Quaternion(r_drop_axis, -0.35))
			_set_bone_skel_quat("l_lower_arm", Quaternion(l_elbow_axis, 0.45))
			_set_bone_skel_quat("r_lower_arm", Quaternion(r_elbow_axis, 0.45))
			_set_bone_skel_quat("l_upper_leg", _skel_q(-0.55 + flail * 0.8))
			_set_bone_skel_quat("r_upper_leg", _skel_q(-0.25 - flail * 0.8))
			_set_bone_skel_quat("l_lower_leg", _skel_q(0.85))
			_set_bone_skel_quat("r_lower_leg", _skel_q(0.65))
			return
		var l_air_drop := maxf(0.10, l_rest_from_down - 0.60)
		var r_air_drop := maxf(0.10, r_rest_from_down - 0.60)
		_set_bone_skel_quat("hips", Quaternion.IDENTITY)
		_set_bone_skel_quat("spine", _skel_q(0.08))
		_set_bone_skel_quat("l_upper_arm", _skel_q(-0.22) * Quaternion(l_drop_axis, l_air_drop))
		_set_bone_skel_quat("r_upper_arm", _skel_q(-0.22) * Quaternion(r_drop_axis, r_air_drop))
		_set_bone_skel_quat("l_lower_arm", _skel_q(-0.26))
		_set_bone_skel_quat("r_lower_arm", _skel_q(-0.26))
		_set_bone_skel_quat("l_upper_leg", _skel_q(-0.34))
		_set_bone_skel_quat("r_upper_leg", _skel_q(0.20))
		_set_bone_skel_quat("l_lower_leg", _skel_q(0.52))
		_set_bone_skel_quat("r_lower_leg", _skel_q(0.26))
		return

	# Grounded lively anime jog/run gait + natural knee lift + anatomically true elbow curl (ZERO screwdriver twist!)
	var lean_fwd := minf(0.22, move_w * 0.13)
	var torso_twist := s * (0.10 + hip_sway) * minf(1.0, move_w) + idle_sway * 0.55
	var shoulder_roll := float(profile.get("shoulder_roll", 0.02))
	_set_bone_skel_quat("hips", _skel_q(0.0, -torso_twist * 0.5 + idle_sway * 0.40, s * 0.045 * minf(1.0, move_w) + idle_sway * 0.25))
	_set_bone_skel_quat("spine", _skel_q(lean_fwd + breath * 0.45, torso_twist, -idle_sway * 0.18 + s * shoulder_roll * minf(1.0, move_w)))
	_set_bone_skel_quat("chest", _skel_q(breath * 1.0, torso_twist * 0.55))

	var idle_head_y := sin(t_off * 0.75) * 0.14 * (1.0 - minf(1.0, move_w))
	var head_tilt := sin(t_off * 0.95) * 0.055 * (1.0 - minf(1.0, move_w))
	var target_head_y := look_yaw if absf(look_yaw) > 0.01 else idle_head_y
	_set_bone_skel_quat("neck", _skel_q(look_pitch * 0.35, target_head_y * 0.38, head_tilt * 0.4))
	_set_bone_skel_quat("head", _skel_q(-lean_fwd * 0.45 + look_pitch * 0.65 + sin(t_off * 1.6) * 0.03 * float(profile.get("head_bob_mul", 1.0)), target_head_y * 0.62, head_tilt))

	# Full graceful anime stride: -pitch swings leg forward, +pitch swings back; +pitch bends knee smoothly backward during recovery!
	# 步幅模型驱动摆幅（随速度增长），起步/停步用 move_w 平滑混合
	var amp_blend := clampf(move_w * 1.6, 0.0, 1.0)
	var leg_amp := float(gp["leg_amp"]) * amp_blend * float(profile.get("stride_mul", 1.0))
	# 支撑/摆动相不对称（二次谐波）：摆动腿快速前摆，支撑腿缓慢后移，更像真实步态
	var asym := 0.16 * sin(walk_phase * 2.0)
	var l_leg_pitch := -(s + asym) * leg_amp
	var r_leg_pitch := (s - asym) * leg_amp
	var knee_peak := float(gp["knee_peak"]) * amp_blend * float(profile.get("knee_mul", 1.0))
	var l_knee_pitch := maxf(0.0, c * 0.85 + s * 0.35) * knee_peak
	var r_knee_pitch := maxf(0.0, -c * 0.85 - s * 0.35) * knee_peak
	_set_bone_skel_quat("l_upper_leg", _skel_q(l_leg_pitch))
	_set_bone_skel_quat("r_upper_leg", _skel_q(r_leg_pitch))
	_set_bone_skel_quat("l_lower_leg", _skel_q(l_knee_pitch))
	_set_bone_skel_quat("r_lower_leg", _skel_q(r_knee_pitch))

	# Arms swing naturally opposite legs with true anatomical elbow curl around l_elbow_axis / r_elbow_axis!
	var arm_swing := float(gp["arm_swing"]) * amp_blend * float(profile.get("arm_mul", 1.0))
	var l_arm_pitch := s * arm_swing
	var r_arm_pitch := -s * arm_swing
	var l_drop_ang := l_idle_drop - breath * 0.55
	var r_drop_ang := r_idle_drop - breath * 0.55
	var l_elbow_bend := 0.22 + clampf(move_w, 0.0, 1.3) * 0.52 + maxf(0.0, -s) * 0.26 * minf(1.0, move_w)
	var r_elbow_bend := 0.22 + clampf(move_w, 0.0, 1.3) * 0.52 + maxf(0.0, s) * 0.26 * minf(1.0, move_w)

	if attack_timer > 0.0:
		var atk_t := clampf(1.0 - (attack_timer / maxf(0.18, attack_max_dur)), 0.0, 1.0)
		var slash := sin(atk_t * PI)
		if attack_combo_idx == 0:
			# Hit 1: Crisp right-to-left diagonal downward cleave!
			var sweep := lerpf(-0.95, 0.72, atk_t)
			r_arm_pitch = -1.35 * slash
			r_drop_ang = lerpf(r_idle_drop, 0.18, slash)
			_set_bone_skel_quat("spine", _skel_q(0.14 * slash, sweep * 0.42))
		elif attack_combo_idx == 1:
			# Hit 2: Left-to-right fiery rising uppercut slash!
			var rise := lerpf(0.85, -1.05, atk_t)
			r_arm_pitch = (-1.65 + atk_t * 0.45) * slash
			r_drop_ang = lerpf(r_idle_drop, -0.35, slash)
			r_elbow_bend = lerpf(r_elbow_bend, 0.45, slash)
			_set_bone_skel_quat("spine", _skel_q(-0.10 * slash, rise * 0.48))
		else:
			# Hit 3 (Heavy Finisher): Leaping overhead spinning cleave slam!
			var overhead := lerpf(-2.15, 0.65, pow(atk_t, 1.35))
			r_arm_pitch = overhead * maxf(0.35, slash)
			l_arm_pitch = -0.75 * slash
			r_drop_ang = lerpf(r_idle_drop, -0.55, slash)
			_set_bone_skel_quat("spine", _skel_q(0.32 * slash, sin(atk_t * TAU) * 0.42))
	elif greet_timer > 0.0:
		var wave_w := minf(1.0, greet_timer * 1.4)
		var wave_osc := sin(elapsed * 8.5) * 0.24
		r_arm_pitch = lerpf(r_arm_pitch, -0.35, wave_w)
		r_drop_ang = lerpf(r_drop_ang, -(0.45 + wave_osc), wave_w)
		r_elbow_bend = lerpf(r_elbow_bend, 0.78, wave_w)

	_set_bone_skel_quat("l_upper_arm", _skel_q(l_arm_pitch, 0.06) * Quaternion(l_drop_axis, l_drop_ang))
	_set_bone_skel_quat("r_upper_arm", _skel_q(r_arm_pitch, -0.06) * Quaternion(r_drop_axis, r_drop_ang))
	_set_bone_skel_quat("l_lower_arm", Quaternion(l_elbow_axis, l_elbow_bend))
	_set_bone_skel_quat("r_lower_arm", Quaternion(r_elbow_axis, r_elbow_bend))

	# P1: 脚底贴地补偿（从基准重算、静止不抬脚、硬限幅，杜绝漂移）
	_apply_foot_ground_ik(delta, c, move_w)
	# P3: 头发 / 裙摆弹簧陪随
	_update_secondary(delta, move_w)

## 发梢 / 裙摆的轻量阻尼弹簧，随步态滞后摆动，停下时有过冲回弹。
func _update_secondary(delta: float, move_w: float) -> void:
	if secondary_bones.is_empty() or skeleton == null:
		return
	var amp := float(profile.get("cloth_sway", 0.10))
	var dt := minf(delta, 0.05)
	for i in range(secondary_bones.size()):
		var idx: int = secondary_bones[i]
		var target := sin(walk_phase * 0.55 + float(i) * 0.9) * amp * (0.25 + minf(1.0, move_w) * 0.75)
		var stiffness := 24.0
		var damping := 7.5
		_spring_vel[i] += ((target - _spring_pos[i]) * stiffness - _spring_vel[i] * damping) * dt
		_spring_pos[i] += _spring_vel[i] * dt
		var axis := Vector3(1, 0, 0) if i % 2 == 0 else Vector3(0, 0, 1)
		var base: Quaternion = skeleton.get_bone_rest(idx).basis.get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(idx, (base * Quaternion(axis, _spring_pos[i])).normalized())

## 脚底贴地：摆动相小幅抬脚，支撑相回基准。
## 关键：每帧从 foot_base_pos 重算，禁止在上一帧结果上累加（旧版累加导致脚骨漂移十几米）；
## 抬脚量必须乘以 move_w，静止站立时双脚保持 rest 姿态。
func _apply_foot_ground_ik(delta: float, c: float, move_w: float) -> void:
	if not foot_ik_enabled or skeleton == null:
		return
	_foot_ik_blend = minf(1.0, _foot_ik_blend + delta * 4.0)
	if _foot_ik_blend <= 0.001:
		return
	# 静止时不抬脚：swing 归零，双脚回到基准，避免站着时一只脚悬空
	var move_factor := clampf(move_w, 0.0, 1.0)
	if move_factor < 0.05:
		return
	var lift := minf(float(profile.get("foot_lift", 0.09)), 0.06) * move_factor * _foot_ik_blend
	for side in ["l", "r"]:
		var fk: String = String(side) + "_foot"
		if not bones.has(fk) or not foot_base_pos.has(side):
			continue
		var fi := int(bones[fk])
		var base: Vector3 = foot_base_pos[side]
		# 从基准重算（update 开头已复位，这里再确保一次）
		skeleton.set_bone_pose_position(fi, base)
		# 与 knee 抬起同相：左腿 cos(phase)>0 抬脚，右腿相反
		var swing := clampf(maxf(0.0, c if side == "l" else -c) * 1.15, 0.0, 1.0)
		if swing < 0.001:
			continue
		var dy := lift * swing
		var parent := skeleton.get_bone_parent(fi)
		var local_off := Vector3(0.0, dy, 0.0)
		if parent >= 0:
			local_off = skeleton.get_bone_global_pose(parent).basis.inverse() * local_off
		local_off = local_off.limit_length(0.08)  # 硬限幅：任何骨骼变换都不会把脚扯飞
		skeleton.set_bone_pose_position(fi, base + local_off)
