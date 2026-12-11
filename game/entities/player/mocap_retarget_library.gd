class_name MocapRetargetLibrary
extends RefCounted

## Universal Humanoid Mocap Retargeter for Luxnoria (CC0 Quaternius -> godot-vrm Skeleton3D)
## Extracts all 46 mocap clips from AnimationLibrary_Godot_Standard.gltf once, remaps tracks to
## Godot SkeletonProfileHumanoid bone names (matching godot-vrm's auto-renamed Skeleton3D),
## normalizes Hips vertical motion to avatar height, and clears cleanly on exit (zero ObjectDB leaks).

const ANIM_SOURCE_PATH := "res://assets/animations/universal_humanoid/AnimationLibrary_Godot_Standard.gltf"
const LIB_NAME := &"mocap"
# Plan B drop-in external mocap packs per persona (Mixamo / custom anime GLB/GLTF):
# Drop any of these files into game/assets/animations/personas/ and matching clips auto-override the shared CC0 base!
const PERSONA_SOURCE_PATHS := {
	"graceful_maiden": ["res://assets/animations/personas/maiden_locomotion.glb", "res://assets/animations/personas/maiden_locomotion.gltf"],
	"swordsman": ["res://assets/animations/personas/swordsman_locomotion.glb", "res://assets/animations/personas/swordsman_locomotion.gltf"],
	"noble_observer": ["res://assets/animations/personas/observer_locomotion.glb", "res://assets/animations/personas/observer_locomotion.gltf"],
	"lively_boy": ["res://assets/animations/personas/boy_locomotion.glb", "res://assets/animations/personas/boy_locomotion.gltf"],
}
# Only retarget the 15 gameplay-active clips instead of all 46 (cuts animation RAM & startup time by ~68%!)
const CORE_CLIPS := {
	"Idle": true, "Walk": true, "Walk_Formal": true, "Jog_Fwd": true, "Sprint": true,
	"Jump_Start": true, "Jump": true, "Jump_Land": true, "Roll": true,
	"Swim_Idle": true, "Swim_Fwd": true,
	"Sitting_Idle": true, "Sitting_Idle_Loop": true,
	"Sword_Attack": true, "Punch_Cross": true, "Spell_Simple_Enter": true,
}

const MIXAMO_TO_HUMANOID := {
	"Hips": "Hips", "Spine": "Spine", "Spine1": "Chest", "Spine2": "UpperChest",
	"Neck": "Neck", "Head": "Head",
	"LeftShoulder": "LeftShoulder", "LeftArm": "LeftUpperArm", "LeftForeArm": "LeftLowerArm", "LeftHand": "LeftHand",
	"RightShoulder": "RightShoulder", "RightArm": "RightUpperArm", "RightForeArm": "RightLowerArm", "RightHand": "RightHand",
	"LeftUpLeg": "LeftUpperLeg", "LeftLeg": "LeftLowerLeg", "LeftFoot": "LeftFoot", "LeftToeBase": "LeftToes",
	"RightUpLeg": "RightUpperLeg", "RightLeg": "RightLowerLeg", "RightFoot": "RightFoot", "RightToeBase": "RightToes",
	"LeftHandThumb1": "LeftThumbMetacarpal", "LeftHandThumb2": "LeftThumbProximal", "LeftHandThumb3": "LeftThumbDistal",
	"LeftHandIndex1": "LeftIndexProximal", "LeftHandIndex2": "LeftIndexIntermediate", "LeftHandIndex3": "LeftIndexDistal",
	"LeftHandMiddle1": "LeftMiddleProximal", "LeftHandMiddle2": "LeftMiddleIntermediate", "LeftHandMiddle3": "LeftMiddleDistal",
	"LeftHandRing1": "LeftRingProximal", "LeftHandRing2": "LeftRingIntermediate", "LeftHandRing3": "LeftRingDistal",
	"LeftHandPinky1": "LeftLittleProximal", "LeftHandPinky2": "LeftLittleIntermediate", "LeftHandPinky3": "LeftLittleDistal",
	"RightHandThumb1": "RightThumbMetacarpal", "RightHandThumb2": "RightThumbProximal", "RightHandThumb3": "RightThumbDistal",
	"RightHandIndex1": "RightIndexProximal", "RightHandIndex2": "RightIndexIntermediate", "RightHandIndex3": "RightIndexDistal",
	"RightHandMiddle1": "RightMiddleProximal", "RightHandMiddle2": "RightMiddleIntermediate", "RightHandMiddle3": "RightMiddleDistal",
	"RightHandRing1": "RightRingProximal", "RightHandRing2": "RightRingIntermediate", "RightHandRing3": "RightRingDistal",
	"RightHandPinky1": "RightLittleProximal", "RightHandPinky2": "RightLittleIntermediate", "RightHandPinky3": "RightLittleDistal",
}

const FINGER_BONES := {
	"LeftThumbMetacarpal": true, "LeftThumbProximal": true, "LeftThumbDistal": true,
	"LeftIndexProximal": true, "LeftIndexIntermediate": true, "LeftIndexDistal": true,
	"LeftMiddleProximal": true, "LeftMiddleIntermediate": true, "LeftMiddleDistal": true,
	"LeftRingProximal": true, "LeftRingIntermediate": true, "LeftRingDistal": true,
	"LeftLittleProximal": true, "LeftLittleIntermediate": true, "LeftLittleDistal": true,
	"RightThumbMetacarpal": true, "RightThumbProximal": true, "RightThumbDistal": true,
	"RightIndexProximal": true, "RightIndexIntermediate": true, "RightIndexDistal": true,
	"RightMiddleProximal": true, "RightMiddleIntermediate": true, "RightMiddleDistal": true,
	"RightRingProximal": true, "RightRingIntermediate": true, "RightRingDistal": true,
	"RightLittleProximal": true, "RightLittleIntermediate": true, "RightLittleDistal": true,
}

const RIGIFY_TO_HUMANOID := {
	"root": "Root",
	"DEF-hips": "Hips",
	"DEF-spine.001": "Spine",
	"DEF-spine.002": "Chest",
	"DEF-spine.003": "UpperChest",
	"DEF-neck": "Neck",
	"DEF-head": "Head",
	"DEF-shoulder.L": "LeftShoulder",
	"DEF-upper_arm.L": "LeftUpperArm",
	"DEF-forearm.L": "LeftLowerArm",
	"DEF-hand.L": "LeftHand",
	"DEF-shoulder.R": "RightShoulder",
	"DEF-upper_arm.R": "RightUpperArm",
	"DEF-forearm.R": "RightLowerArm",
	"DEF-hand.R": "RightHand",
	"DEF-thigh.L": "LeftUpperLeg",
	"DEF-shin.L": "LeftLowerLeg",
	"DEF-foot.L": "LeftFoot",
	"DEF-toe.L": "LeftToes",
	"DEF-thigh.R": "RightUpperLeg",
	"DEF-shin.R": "RightLowerLeg",
	"DEF-foot.R": "RightFoot",
	"DEF-toe.R": "RightToes",
	"DEF-thumb.01.L": "LeftThumbMetacarpal",
	"DEF-thumb.02.L": "LeftThumbProximal",
	"DEF-thumb.03.L": "LeftThumbDistal",
	"DEF-f_index.01.L": "LeftIndexProximal",
	"DEF-f_index.02.L": "LeftIndexIntermediate",
	"DEF-f_index.03.L": "LeftIndexDistal",
	"DEF-f_middle.01.L": "LeftMiddleProximal",
	"DEF-f_middle.02.L": "LeftMiddleIntermediate",
	"DEF-f_middle.03.L": "LeftMiddleDistal",
	"DEF-f_ring.01.L": "LeftRingProximal",
	"DEF-f_ring.02.L": "LeftRingIntermediate",
	"DEF-f_ring.03.L": "LeftRingDistal",
	"DEF-f_pinky.01.L": "LeftLittleProximal",
	"DEF-f_pinky.02.L": "LeftLittleIntermediate",
	"DEF-f_pinky.03.L": "LeftLittleDistal",
	"DEF-thumb.01.R": "RightThumbMetacarpal",
	"DEF-thumb.02.R": "RightThumbProximal",
	"DEF-thumb.03.R": "RightThumbDistal",
	"DEF-f_index.01.R": "RightIndexProximal",
	"DEF-f_index.02.R": "RightIndexIntermediate",
	"DEF-f_index.03.R": "RightIndexDistal",
	"DEF-f_middle.01.R": "RightMiddleProximal",
	"DEF-f_middle.02.R": "RightMiddleIntermediate",
	"DEF-f_middle.03.R": "RightMiddleDistal",
	"DEF-f_ring.01.R": "RightRingProximal",
	"DEF-f_ring.02.R": "RightRingIntermediate",
	"DEF-f_ring.03.R": "RightRingDistal",
	"DEF-f_pinky.01.R": "RightLittleProximal",
	"DEF-f_pinky.02.R": "RightLittleIntermediate",
	"DEF-f_pinky.03.R": "RightLittleDistal",
}

static var _raw_clips: Dictionary = {} # StringName -> Animation
static var _src_rest_rots: Dictionary = {} # String -> Quaternion (mapped humanoid bone -> local rest rot)
static var _src_grest_rots: Dictionary = {} # String -> Quaternion (mapped humanoid bone -> global rest rot)
static var _src_fwd_sign: float = 1.0 # +1 if LeftUpperArm.x > RightUpperArm.x (facing +Z), else -1
static var _src_l_arm_from_down: float = PI * 0.5
static var _src_r_arm_from_down: float = PI * 0.5
static var _src_hips_rest_y: float = 0.95
static var _src_idle_hips_track_pos: Vector3 = Vector3.ZERO
static var _persona_packs: Dictionary = {} # persona -> source pack dict
static var _loaded: bool = false
static var _cleanup_hooked: bool = false

static func clear_cache() -> void:
	_raw_clips.clear()
	_src_rest_rots.clear()
	_src_grest_rots.clear()
	_persona_packs.clear()
	_src_fwd_sign = 1.0
	_src_l_arm_from_down = PI * 0.5
	_src_r_arm_from_down = PI * 0.5
	_src_idle_hips_track_pos = Vector3.ZERO
	_loaded = false
	_cleanup_hooked = false

static func _ensure_exit_cleanup() -> void:
	if _cleanup_hooked:
		return
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var root := (ml as SceneTree).root
		if root != null and not root.tree_exiting.is_connected(MocapRetargetLibrary.clear_cache):
			root.tree_exiting.connect(MocapRetargetLibrary.clear_cache, Object.CONNECT_ONE_SHOT)
			_cleanup_hooked = true

static func _map_bone_name(raw_b: String) -> String:
	if RIGIFY_TO_HUMANOID.has(raw_b):
		return String(RIGIFY_TO_HUMANOID[raw_b])
	var clean := raw_b
	if clean.begins_with("mixamorig:"):
		clean = clean.substr(10)
	elif clean.begins_with("mixamorig_"):
		clean = clean.substr(10)
	elif clean.begins_with("mixamorig"):
		var tail := clean.substr(9)
		if MIXAMO_TO_HUMANOID.has(tail):
			return String(MIXAMO_TO_HUMANOID[tail])
	if MIXAMO_TO_HUMANOID.has(clean):
		return String(MIXAMO_TO_HUMANOID[clean])
	return raw_b

static func _load_source_pack(source_path: String, filter_core: bool = true) -> Dictionary:
	var pack := {
		"clips": {}, "rest": {}, "grest": {},
		"fwd_sign": 1.0, "l_arm": PI * 0.5, "r_arm": PI * 0.5,
		"hips_rest_y": 0.95, "idle_hips_pos": Vector3.ZERO,
	}
	if not ResourceLoader.exists(source_path):
		return pack
	var packed := ResourceLoader.load(source_path) as PackedScene
	if packed == null:
		return pack
	var inst := packed.instantiate()
	if inst == null:
		return pack

	var src_skel := _find_skeleton(inst)
	if src_skel != null:
		var mapped_idx := {}
		for i in range(src_skel.get_bone_count()):
			var mapped_b := _map_bone_name(src_skel.get_bone_name(i))
			mapped_idx[mapped_b] = i
			pack["rest"][mapped_b] = src_skel.get_bone_rest(i).basis.get_rotation_quaternion()
			pack["grest"][mapped_b] = src_skel.get_bone_global_rest(i).basis.get_rotation_quaternion()
		var hi: int = int(mapped_idx.get("Hips", -1))
		if hi >= 0:
			var hy := src_skel.get_bone_global_rest(hi).origin.y
			if hy > 0.25:
				pack["hips_rest_y"] = hy
		var li: int = int(mapped_idx.get("LeftUpperArm", -1))
		var ri: int = int(mapped_idx.get("RightUpperArm", -1))
		if li >= 0 and ri >= 0:
			var lx := src_skel.get_bone_global_rest(li).origin.x
			var rx := src_skel.get_bone_global_rest(ri).origin.x
			pack["fwd_sign"] = 1.0 if (lx - rx) > 0.0 else -1.0
		var lli: int = int(mapped_idx.get("LeftLowerArm", -1))
		if li >= 0 and lli >= 0:
			var l_dir := (src_skel.get_bone_global_rest(lli).origin - src_skel.get_bone_global_rest(li).origin).normalized()
			if l_dir.length_squared() > 0.01:
				pack["l_arm"] = acos(clampf(l_dir.dot(Vector3.DOWN), -1.0, 1.0))
		var rli: int = int(mapped_idx.get("RightLowerArm", -1))
		if ri >= 0 and rli >= 0:
			var r_dir := (src_skel.get_bone_global_rest(rli).origin - src_skel.get_bone_global_rest(ri).origin).normalized()
			if r_dir.length_squared() > 0.01:
				pack["r_arm"] = acos(clampf(r_dir.dot(Vector3.DOWN), -1.0, 1.0))

	var src_ap := _find_anim_player(inst)
	if src_ap != null:
		for anim_name in src_ap.get_animation_list():
			var an := String(anim_name)
			if filter_core and not CORE_CLIPS.has(an):
				continue
			var clip := src_ap.get_animation(anim_name)
			if clip != null:
				pack["clips"][StringName(an)] = clip.duplicate(true)
	pack["idle_hips_pos"] = _sample_idle_hips_pos(pack["clips"])
	inst.free()
	return pack

static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_ensure_exit_cleanup()
	if not ResourceLoader.exists(ANIM_SOURCE_PATH):
		push_warning("[MocapRetargetLibrary] Missing animation source: " + ANIM_SOURCE_PATH)
		return
	var base := _load_source_pack(ANIM_SOURCE_PATH, true)
	_raw_clips = base["clips"]
	_src_rest_rots = base["rest"]
	_src_grest_rots = base["grest"]
	_src_fwd_sign = float(base["fwd_sign"])
	_src_l_arm_from_down = float(base["l_arm"])
	_src_r_arm_from_down = float(base["r_arm"])
	_src_hips_rest_y = float(base["hips_rest_y"])
	_src_idle_hips_track_pos = base["idle_hips_pos"] as Vector3

static func _get_persona_override_pack(persona_style: String) -> Dictionary:
	if _persona_packs.has(persona_style):
		return _persona_packs[persona_style]
	var empty := {}
	var candidates: Array = PERSONA_SOURCE_PATHS.get(persona_style, [])
	for cpath in candidates:
		var sp := String(cpath)
		if ResourceLoader.exists(sp):
			var loaded := _load_source_pack(sp, false)
			if not (loaded["clips"] as Dictionary).is_empty():
				_persona_packs[persona_style] = loaded
				return loaded
	_persona_packs[persona_style] = empty
	return empty

static func _sample_idle_hips_pos(clips_dict: Dictionary) -> Vector3:
	var idle_clip: Animation = clips_dict.get(&"Idle", clips_dict.get(&"Idle_Loop", null))
	if idle_clip == null:
		return Vector3.ZERO
	for t in range(idle_clip.get_track_count()):
		if idle_clip.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		var np := idle_clip.track_get_path(t)
		if np.get_subname_count() == 0:
			continue
		var mapped := _map_bone_name(String(np.get_subname(0)))
		if mapped == "Hips" and idle_clip.track_get_key_count(t) > 0:
			return idle_clip.position_track_interpolate(t, 0.0)
	return Vector3.ZERO

static func get_available_clip_names() -> PackedStringArray:
	_ensure_loaded()
	var out := PackedStringArray()
	for k in _raw_clips.keys():
		out.append(String(k))
	out.sort()
	return out

## Binds the 46-clip Humanoid mocap library to an instantiated godot-vrm avatar,
## applying distinct per-character persona posture layers ("graceful_maiden", "swordsman", "noble_observer", "lively_boy")
## plus tailored Graceful_Glide & Graceful_Fall aerial clips.
## Returns {"anim_player": AnimationPlayer, "skeleton": Skeleton3D, "clips": PackedStringArray}.
static func bind_to_avatar(avatar_root: Node3D, persona_or_fem = "graceful_maiden") -> Dictionary:
	var persona_style: String = "graceful_maiden"
	if persona_or_fem is String:
		persona_style = String(persona_or_fem)
	elif persona_or_fem is bool:
		persona_style = "graceful_maiden" if bool(persona_or_fem) else "swordsman"
	_ensure_loaded()
	var skel := _find_skeleton(avatar_root)
	if skel == null:
		push_warning("[MocapRetargetLibrary] No Skeleton3D found under " + avatar_root.name)
		return {"anim_player": null, "skeleton": null, "clips": PackedStringArray()}

	# Always create a dedicated MocapAnimationPlayer so we never collide with VRM's internal expression AnimationPlayer!
	var ap := avatar_root.get_node_or_null("MocapAnimationPlayer") as AnimationPlayer
	if ap == null:
		ap = AnimationPlayer.new()
		ap.name = "MocapAnimationPlayer"
		avatar_root.add_child(ap)
	ap.root_node = ap.get_path_to(avatar_root)

	var skel_rel := String(avatar_root.get_path_to(skel))
	var dst_rest_rots := {}
	var dst_grest_rots := {}
	for i in range(skel.get_bone_count()):
		var bn := skel.get_bone_name(i)
		dst_rest_rots[bn] = skel.get_bone_rest(i).basis.get_rotation_quaternion()
		dst_grest_rots[bn] = skel.get_bone_global_rest(i).basis.get_rotation_quaternion()

	var dst_fwd_sign := 1.0
	var dli := skel.find_bone("LeftUpperArm")
	var dri := skel.find_bone("RightUpperArm")
	if dli >= 0 and dri >= 0:
		var dlx := skel.get_bone_global_rest(dli).origin.x
		var drx := skel.get_bone_global_rest(dri).origin.x
		dst_fwd_sign = 1.0 if (dlx - drx) > 0.0 else -1.0
	var align_q := Quaternion.IDENTITY if (_src_fwd_sign * dst_fwd_sign > 0.0) else Quaternion(Vector3.UP, PI)

	var target_hips_y := _src_hips_rest_y
	var dst_hips_local_rest := Vector3(0.0, _src_hips_rest_y, 0.0)
	var t_hi := skel.find_bone("Hips")
	if t_hi >= 0:
		dst_hips_local_rest = skel.get_bone_rest(t_hi).origin
		var thy := skel.get_bone_global_rest(t_hi).origin.y
		if thy > 0.25:
			target_hips_y = thy
	var motion_sc := maxf(0.1, skel.motion_scale)
	# Godot multiplies TYPE_POSITION_3D skeleton tracks by motion_scale at playback time
	var dst_hips_base_track := dst_hips_local_rest / motion_sc
	var hips_scale := clampf(target_hips_y / maxf(0.25, _src_hips_rest_y), 0.55, 1.45)

	var dst_fwd := Vector3(0.0, 0.0, dst_fwd_sign)
	var dst_left := Vector3.UP.cross(dst_fwd).normalized()
	var dst_rig := AnimeLocomotionSynthesizer._measure_avatar_axes(skel, dst_fwd, dst_left)
	var finger_axes := _measure_finger_axes(skel, dst_fwd, dst_left)

	# 1) Retarget authentic human mocap clips for ALL grounded locomotion & combat (natural weight & momentum!)
	var lib := AnimationLibrary.new()
	var added_names := PackedStringArray()
	var base_src_meta := {
		"rest": _src_rest_rots, "grest": _src_grest_rots,
		"fwd_sign": _src_fwd_sign, "l_arm": _src_l_arm_from_down, "r_arm": _src_r_arm_from_down,
		"hips_rest_y": _src_hips_rest_y, "idle_hips_pos": _src_idle_hips_track_pos,
		"is_persona_override": false,
	}
	var p_pack := _get_persona_override_pack(persona_style)
	var p_clips: Dictionary = p_pack.get("clips", {})
	var p_has_idle := p_clips.has(&"Idle")

	for clip_key in _raw_clips.keys():
		var cname := String(clip_key)
		if cname == "Idle" and not p_has_idle:
			# Use our bespoke restrained 4-persona contrapposto Idle (flat soles, natural weight, relaxed hands)
			continue
		var src_clip: Animation = _raw_clips[clip_key]
		var dst_clip := _retarget_clip(
			src_clip, cname, skel_rel, dst_rest_rots, dst_grest_rots,
			align_q, hips_scale, motion_sc, dst_hips_base_track, persona_style, dst_fwd, dst_left, dst_rig, base_src_meta
		)
		var low_c := cname.to_lower()
		if low_c == "walk" or low_c == "walk_formal" or low_c == "jog_fwd" or low_c == "sprint" or low_c.contains("sitting") or low_c == "idle":
			_append_relaxed_finger_tracks(dst_clip, skel_rel, dst_rest_rots, dst_grest_rots, finger_axes, persona_style)
		if dst_clip.get_track_count() > 0:
			lib.add_animation(clip_key, dst_clip)
			added_names.append(cname)

	# 1b) Apply bespoke restrained 4-persona Idle (unless a dedicated external persona Idle pack overrides it)
	if not p_has_idle:
		var idle_clip := _build_refined_idle_clip(
			skel_rel, dst_rest_rots, dst_grest_rots, dst_hips_base_track, dst_fwd, dst_left, dst_rig, motion_sc, persona_style
		)
		_append_relaxed_finger_tracks(idle_clip, skel_rel, dst_rest_rots, dst_grest_rots, finger_axes, persona_style)
		lib.add_animation(&"Idle", idle_clip)
		added_names.append("Idle")

	# 1c) Plan B drop-in per-persona external mocap overrides (Mixamo / custom anime GLB/GLTF in res://assets/animations/personas/)
	if not p_clips.is_empty():
		var p_fwd := float(p_pack.get("fwd_sign", 1.0))
		var p_align := Quaternion.IDENTITY if (p_fwd * dst_fwd_sign > 0.0) else Quaternion(Vector3.UP, PI)
		var p_hips_scale := clampf(target_hips_y / maxf(0.25, float(p_pack.get("hips_rest_y", 0.95))), 0.55, 1.45)
		var p_meta := {
			"rest": p_pack["rest"], "grest": p_pack["grest"],
			"fwd_sign": p_fwd, "l_arm": float(p_pack.get("l_arm", PI * 0.5)), "r_arm": float(p_pack.get("r_arm", PI * 0.5)),
			"hips_rest_y": float(p_pack.get("hips_rest_y", 0.95)), "idle_hips_pos": p_pack.get("idle_hips_pos", Vector3.ZERO),
			"is_persona_override": true,
		}
		for p_key in p_clips.keys():
			var pc: Animation = p_clips[p_key]
			var pname := String(p_key)
			var dst_pc := _retarget_clip(
				pc, pname, skel_rel, dst_rest_rots, dst_grest_rots,
				p_align, p_hips_scale, motion_sc, dst_hips_base_track, persona_style, dst_fwd, dst_left, dst_rig, p_meta
			)
			if dst_pc.get_track_count() > 0:
				if lib.has_animation(p_key):
					lib.remove_animation(p_key)
				lib.add_animation(p_key, dst_pc)
				if not added_names.has(pname):
					added_names.append(pname)

	# 2) Keep bespoke graceful aerial glide & fall clips + natural relaxed finger poses
	var synth_all := AnimeLocomotionSynthesizer.build_all_persona_clips(
		skel, skel_rel, dst_rest_rots, dst_grest_rots, dst_hips_base_track, dst_fwd, dst_left, persona_style
	)
	for aerial_key in [&"Graceful_Glide", &"Graceful_Fall"]:
		var ac: Animation = synth_all.get(aerial_key, null)
		if ac != null and ac.get_track_count() > 0:
			_append_relaxed_finger_tracks(ac, skel_rel, dst_rest_rots, dst_grest_rots, finger_axes, persona_style)
			lib.add_animation(aerial_key, ac)
			added_names.append(String(aerial_key))

	if ap.has_animation_library(LIB_NAME):
		ap.remove_animation_library(LIB_NAME)
	ap.add_animation_library(LIB_NAME, lib)
	return {"anim_player": ap, "skeleton": skel, "clips": added_names}

static func _find_src_rot_track(src: Animation, target_humanoid_bone: String) -> int:
	for t in range(src.get_track_count()):
		if src.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var np := src.track_get_path(t)
		if np.get_subname_count() == 0:
			continue
		if _map_bone_name(String(np.get_subname(0))) == target_humanoid_bone:
			return t
	return -1

static func _sample_src_world_rot(
	src: Animation,
	track_idx: int,
	kt: float,
	bone_name: String,
	src_rest: Dictionary,
	src_grest: Dictionary,
	align_q: Quaternion,
	align_inv: Quaternion,
	damp: float
) -> Quaternion:
	if track_idx < 0:
		return Quaternion.IDENTITY
	var s_r: Quaternion = src_rest.get(bone_name, Quaternion.IDENTITY)
	var s_g: Quaternion = src_grest.get(bone_name, Quaternion.IDENTITY)
	var q_src := src.rotation_track_interpolate(track_idx, kt)
	var q_w := align_q * (s_g * (s_r.inverse() * q_src) * s_g.inverse()) * align_inv
	if absf(damp - 1.0) > 0.001:
		q_w = Quaternion.IDENTITY.slerp(q_w, clampf(damp, 0.0, 1.25))
	return q_w.normalized()

static func _retarget_clip(
	src: Animation,
	clip_name: String,
	skel_rel: String,
	dst_rest_rots: Dictionary,
	dst_grest_rots: Dictionary,
	align_q: Quaternion,
	hips_scale: float,
	motion_sc: float,
	dst_hips_base_track: Vector3,
	persona_style: String,
	dst_fwd: Vector3,
	dst_left: Vector3,
	dst_rig: Dictionary,
	src_meta: Dictionary
) -> Animation:
	var dst := Animation.new()
	dst.length = src.length
	var low := clip_name.to_lower()
	var should_loop := (
		low.ends_with("_loop")
		or low.contains("idle")
		or low == "walk"
		or low == "walk_formal"
		or low == "jog_fwd"
		or low == "sprint"
		or low == "jump"
		or low == "swim_fwd"
		or low == "crouch_fwd"
		or low == "dance"
	)
	dst.loop_mode = Animation.LOOP_LINEAR if should_loop else Animation.LOOP_NONE
	var align_inv := align_q.inverse()
	var src_rest: Dictionary = src_meta["rest"]
	var src_grest: Dictionary = src_meta["grest"]
	var idle_hips_pos: Vector3 = src_meta["idle_hips_pos"]
	var is_override := bool(src_meta.get("is_persona_override", false))
	var is_loco := (not is_override) and (low == "idle" or low == "walk" or low == "walk_formal" or low == "jog_fwd" or low == "sprint")
	var is_run := (low == "jog_fwd" or low == "sprint")
	var is_sit := low.contains("sitting")
	var arm_ctx := {"fwd": dst_fwd, "left": dst_left, "rig": dst_rig}
	var arm_diff_l := float(dst_rig.get("l_arm_from_down", PI * 0.5)) - float(src_meta.get("l_arm", PI * 0.5))
	var arm_diff_r := float(dst_rig.get("r_arm_from_down", PI * 0.5)) - float(src_meta.get("r_arm", PI * 0.5))
	var x_sign := 1.0 if (align_q.is_equal_approx(Quaternion.IDENTITY)) else -1.0

	# Pre-locate stride & torso chain tracks for opposite-phase flowing arms and world-space steady gaze!
	var leg_track := _find_src_rot_track(src, "LeftUpperLeg") if (is_loco and low != "idle") else -1
	var leg_s_rest_inv: Quaternion = (src_rest.get("LeftUpperLeg", Quaternion.IDENTITY) as Quaternion).inverse()
	var leg_s_grest: Quaternion = src_grest.get("LeftUpperLeg", Quaternion.IDENTITY)
	var leg_s_grest_inv := leg_s_grest.inverse()
	var t_hips := _find_src_rot_track(src, "Hips") if is_loco else -1
	var t_spine := _find_src_rot_track(src, "Spine") if is_loco else -1
	var t_chest := _find_src_rot_track(src, "Chest") if is_loco else -1
	var t_uchest := _find_src_rot_track(src, "UpperChest") if is_loco else -1

	var hips_damp := 0.82 if not is_run else 0.78
	var spine_damp := 0.72
	var chest_damp := 0.66
	var uchest_damp := 0.58

	var chest_pitch_bias := 0.0
	var gaze_pitch_bias := -1.5
	match persona_style:
		"graceful_maiden":
			chest_pitch_bias = -2.4 if not is_run else 0.0
			gaze_pitch_bias = -2.0
		"swordsman":
			chest_pitch_bias = 3.2 if is_run else 0.5
			gaze_pitch_bias = 1.8
		"noble_observer":
			chest_pitch_bias = -2.8 if not is_run else -1.0
			gaze_pitch_bias = -3.0
		"lively_boy":
			chest_pitch_bias = 2.4 if is_run else 0.5
			gaze_pitch_bias = -1.2

	for t in range(src.get_track_count()):
		var ttype := src.track_get_type(t)
		if ttype != Animation.TYPE_ROTATION_3D and ttype != Animation.TYPE_POSITION_3D:
			continue
		var np := src.track_get_path(t)
		if np.get_subname_count() == 0:
			continue
		var mapped_bone := _map_bone_name(String(np.get_subname(0)))
		if mapped_bone == "Root":
			continue
		if not dst_rest_rots.has(mapped_bone):
			continue
		if ttype == Animation.TYPE_POSITION_3D and mapped_bone != "Hips":
			continue
		# Skip raw flat finger tracks on locomotion/sitting so our anatomical gradient finger curl owns them cleanly
		if (is_loco or is_sit) and FINGER_BONES.has(mapped_bone):
			continue

		var dst_t := dst.add_track(ttype)
		dst.track_set_path(dst_t, NodePath(skel_rel + ":" + mapped_bone))
		dst.track_set_interpolation_type(dst_t, src.track_get_interpolation_type(t))
		var kc := src.track_get_key_count(t)
		if ttype == Animation.TYPE_ROTATION_3D:
			var s_rest: Quaternion = src_rest.get(mapped_bone, Quaternion.IDENTITY)
			var s_grest: Quaternion = src_grest.get(mapped_bone, Quaternion.IDENTITY)
			var d_rest: Quaternion = dst_rest_rots[mapped_bone]
			var d_grest: Quaternion = dst_grest_rots[mapped_bone]
			var s_rest_inv := s_rest.inverse()
			var s_grest_inv := s_grest.inverse()
			var d_grest_inv := d_grest.inverse()

			var pose_offset := Quaternion.IDENTITY
			var damp_factor := 1.0
			var override_loco_arm := false
			var stabilize_head := false
			if is_loco:
				if mapped_bone == "Neck" or mapped_bone == "Head":
					stabilize_head = true
				elif mapped_bone == "Hips":
					damp_factor = hips_damp
				elif mapped_bone == "Spine":
					damp_factor = spine_damp
				elif mapped_bone == "Chest":
					damp_factor = chest_damp
					if absf(chest_pitch_bias) > 0.05:
						pose_offset = Quaternion(dst_left, deg_to_rad(chest_pitch_bias))
				elif mapped_bone == "UpperChest":
					damp_factor = uchest_damp
				elif mapped_bone == "LeftShoulder" or mapped_bone == "RightShoulder" \
					or mapped_bone == "LeftUpperArm" or mapped_bone == "RightUpperArm" \
					or mapped_bone == "LeftLowerArm" or mapped_bone == "RightLowerArm" \
					or mapped_bone == "LeftHand" or mapped_bone == "RightHand":
					override_loco_arm = true
				elif persona_style == "graceful_maiden":
					# Subtle feminine runway foot-line narrowing (keeps knees straight & soles 100% flat!)
					if mapped_bone == "LeftUpperLeg":
						pose_offset = Quaternion(dst_fwd, deg_to_rad(-2.0))
					elif mapped_bone == "RightUpperLeg":
						pose_offset = Quaternion(dst_fwd, deg_to_rad(2.0))
					elif mapped_bone == "LeftFoot":
						pose_offset = Quaternion(dst_fwd, deg_to_rad(2.0))
					elif mapped_bone == "RightFoot":
						pose_offset = Quaternion(dst_fwd, deg_to_rad(-2.0))
			elif is_sit:
				if mapped_bone == "Neck" or mapped_bone == "Head":
					damp_factor = 0.22

			for k in range(kc):
				var kt := src.track_get_key_time(t, k)
				var q_aligned := Quaternion.IDENTITY
				if stabilize_head:
					# World-space torso counter-stabilization: hips & chest flow naturally while head gaze stays rock-steady!
					var q_h := _sample_src_world_rot(src, t_hips, kt, "Hips", src_rest, src_grest, align_q, align_inv, hips_damp)
					var q_s := _sample_src_world_rot(src, t_spine, kt, "Spine", src_rest, src_grest, align_q, align_inv, spine_damp)
					var q_c := _sample_src_world_rot(src, t_chest, kt, "Chest", src_rest, src_grest, align_q, align_inv, chest_damp)
					if absf(chest_pitch_bias) > 0.05:
						q_c = (Quaternion(dst_left, deg_to_rad(chest_pitch_bias)) * q_c).normalized()
					var q_u := _sample_src_world_rot(src, t_uchest, kt, "UpperChest", src_rest, src_grest, align_q, align_inv, uchest_damp)
					var q_torso := (q_h * q_s * q_c * q_u).normalized()
					var comp_w := 0.44 if mapped_bone == "Neck" else 0.50
					var q_counter := Quaternion.IDENTITY.slerp(q_torso.inverse(), comp_w)
					var q_bias := Quaternion(dst_left, deg_to_rad(gaze_pitch_bias * (0.35 if mapped_bone == "Neck" else 0.65)))
					q_aligned = (q_bias * q_counter).normalized()
				elif override_loco_arm:
					var is_left := mapped_bone.begins_with("Left")
					var leg_fwd := 0.0
					var leg_fwd_lag := 0.0
					if leg_track >= 0:
						var q_leg_src := src.rotation_track_interpolate(leg_track, kt)
						var q_leg_w := align_q * (leg_s_grest * (leg_s_rest_inv * q_leg_src) * leg_s_grest_inv) * align_inv
						leg_fwd = clampf((q_leg_w * Vector3.DOWN).dot(dst_fwd) / 0.42, -1.0, 1.0)
						var kt_lag := fposmod(kt - 0.08 * maxf(0.1, src.length), maxf(0.1, src.length))
						var q_lag_src := src.rotation_track_interpolate(leg_track, kt_lag)
						var q_lag_w := align_q * (leg_s_grest * (leg_s_rest_inv * q_lag_src) * leg_s_grest_inv) * align_inv
						leg_fwd_lag = clampf((q_lag_w * Vector3.DOWN).dot(dst_fwd) / 0.42, -1.0, 1.0)
					var is_maiden := (persona_style == "graceful_maiden")
					if mapped_bone == "LeftShoulder" or mapped_bone == "RightShoulder":
						# Gentle horizontal shoulder follow (zero vertical shrugging!)
						var sh_yaw := (-leg_fwd if is_left else leg_fwd) * (2.6 if not is_run else 3.8)
						q_aligned = Quaternion(Vector3.UP, deg_to_rad(sh_yaw))
					elif mapped_bone == "LeftUpperArm" or mapped_bone == "RightUpperArm":
						var out_deg := 9.5 if is_maiden else 10.8
						var pitch_deg := 1.5
						var yaw_in := 3.2 if is_left else -3.2
						if low == "walk" or low == "walk_formal":
							out_deg = 9.5 if is_maiden else 10.8
							var amp := 7.0 if low == "walk_formal" else 10.0
							pitch_deg = (leg_fwd if is_left else -leg_fwd) * amp + 1.5
						elif low == "jog_fwd":
							out_deg = 11.4 if is_maiden else 12.6
							pitch_deg = (leg_fwd if is_left else -leg_fwd) * 16.5 + 3.0
							yaw_in = 4.8 if is_left else -4.8
						else: # sprint
							out_deg = 12.8 if is_maiden else 14.0
							pitch_deg = (leg_fwd if is_left else -leg_fwd) * 22.0 + 4.5
							yaw_in = 5.5 if is_left else -5.5
						q_aligned = AnimeLocomotionSynthesizer._arm_world(arm_ctx, is_left, out_deg, pitch_deg, yaw_in)
					elif mapped_bone == "LeftLowerArm" or mapped_bone == "RightLowerArm":
						# Phase-delayed soft elbow bend keeps arms hanging comfortably low while flowing organically!
						var fwd_swing := maxf(0.0, (-leg_fwd_lag if is_left else leg_fwd_lag))
						var bend_deg := 10.0
						if low == "walk" or low == "walk_formal":
							bend_deg = 11.0 + fwd_swing * 6.5
						elif low == "jog_fwd":
							bend_deg = 20.0 + fwd_swing * 14.0
						elif low == "sprint":
							bend_deg = 26.0 + fwd_swing * 16.0
						q_aligned = AnimeLocomotionSynthesizer._elbow_world(arm_ctx, is_left, bend_deg)
					else: # LeftHand / RightHand — soft relaxed wrist drape with subtle follow-through
						var drape_roll := 5.0 if is_left else -5.0
						var lag_pitch := (leg_fwd_lag if is_left else -leg_fwd_lag) * (4.0 if not is_run else 6.0)
						q_aligned = (Quaternion(dst_left, deg_to_rad(lag_pitch)) * Quaternion(dst_fwd, deg_to_rad(drape_roll))).normalized()
				else:
					var q_src := src.rotation_track_interpolate(t, kt)
					var q_world_delta := s_grest * (s_rest_inv * q_src) * s_grest_inv
					q_aligned = align_q * q_world_delta * align_inv
					if absf(damp_factor - 1.0) > 0.001:
						q_aligned = Quaternion.IDENTITY.slerp(q_aligned, clampf(damp_factor, 0.0, 1.25))
					if mapped_bone == "LeftUpperArm" and absf(arm_diff_l) > 0.01:
						q_aligned = (q_aligned * Quaternion(dst_fwd, -arm_diff_l)).normalized()
					elif mapped_bone == "RightUpperArm" and absf(arm_diff_r) > 0.01:
						q_aligned = (q_aligned * Quaternion(dst_fwd, arm_diff_r)).normalized()
					if pose_offset != Quaternion.IDENTITY:
						q_aligned = (pose_offset * q_aligned).normalized()
				var q_dst := (d_rest * (d_grest_inv * q_aligned * d_grest)).normalized()
				dst.rotation_track_insert_key(dst_t, kt, q_dst)
		else:
			var lat_w := 0.55 if (low == "walk" or low == "walk_formal") else (0.35 if is_run else 0.0)
			var vert_w := 0.80 if persona_style == "noble_observer" else (0.88 if persona_style == "graceful_maiden" else 1.0)
			for k in range(kc):
				var kt := src.track_get_key_time(t, k)
				var p := src.position_track_interpolate(t, kt)
				var dx := ((p.x - idle_hips_pos.x) * x_sign * hips_scale * lat_w) / motion_sc
				var dy := ((p.y - idle_hips_pos.y) * hips_scale * vert_w) / motion_sc
				dst.position_track_insert_key(dst_t, kt, Vector3(dst_hips_base_track.x + dx, dst_hips_base_track.y + dy, dst_hips_base_track.z))

	return dst

## Measures exact anatomical inward palm-curl axes for all fingers & thumbs of a VRM avatar!
static func _measure_finger_axes(skel: Skeleton3D, dst_fwd: Vector3, dst_left: Vector3) -> Dictionary:
	var res := {
		"l_curl": (-dst_fwd).normalized(),
		"r_curl": dst_fwd.normalized(),
		"l_thumb": (dst_left.cross(Vector3.DOWN) * 0.5 + Vector3.DOWN * 0.5).normalized(),
		"r_thumb": ((-dst_left).cross(Vector3.DOWN) * 0.5 + Vector3.DOWN * 0.5).normalized(),
	}
	for side: String in ["Left", "Right"]:
		var is_l: bool = (side == "Left")
		var mp := skel.find_bone(side + "MiddleProximal")
		var md := skel.find_bone(side + "MiddleDistal")
		var fdir := dst_left if is_l else -dst_left
		if mp >= 0 and md >= 0:
			var d := (skel.get_bone_global_rest(md).origin - skel.get_bone_global_rest(mp).origin)
			if d.length_squared() > 0.0001:
				fdir = d.normalized()
		var palm := Vector3.DOWN
		var tp := skel.find_bone(side + "ThumbProximal")
		var lp := skel.find_bone(side + "LittleProximal")
		if tp >= 0 and lp >= 0:
			var tside := (skel.get_bone_global_rest(tp).origin - skel.get_bone_global_rest(lp).origin).normalized()
			var p_est := fdir.cross(tside) if is_l else tside.cross(fdir)
			if p_est.length_squared() > 0.01:
				palm = p_est.normalized()
		var caxis := fdir.cross(palm)
		if caxis.length_squared() > 0.01:
			res["l_curl" if is_l else "r_curl"] = caxis.normalized()

		var tm := skel.find_bone(side + "ThumbMetacarpal")
		var td := skel.find_bone(side + "ThumbDistal")
		var tdir := ((dst_left if is_l else -dst_left) * 0.65 + dst_fwd * 0.75).normalized()
		if tm >= 0 and td >= 0:
			var tdv := (skel.get_bone_global_rest(td).origin - skel.get_bone_global_rest(tm).origin)
			if tdv.length_squared() > 0.0001:
				tdir = tdv.normalized()
		var t_target := (palm * 0.82 - dst_fwd * 0.35).normalized()
		var taxis := tdir.cross(t_target)
		if taxis.length_squared() > 0.01:
			res["l_thumb" if is_l else "r_thumb"] = taxis.normalized()
	return res

## Appends natural gradient finger-curl tracks (eliminates stiff flat VRoid cardboard hands!)
static func _append_relaxed_finger_tracks(
	clip: Animation,
	skel_rel: String,
	dst_rest_rots: Dictionary,
	dst_grest_rots: Dictionary,
	finger_axes: Dictionary,
	persona_style: String
) -> void:
	var spec := {
		"Index": [14.0, 18.0, 12.0],
		"Middle": [20.0, 24.0, 16.0],
		"Ring": [26.0, 30.0, 18.0],
		"Little": [32.0, 34.0, 20.0],
		"Thumb": [15.0, 13.0, 9.0],
	}
	match persona_style:
		"graceful_maiden":
			spec = {
				"Index": [10.0, 14.0, 10.0],
				"Middle": [16.0, 20.0, 14.0],
				"Ring": [24.0, 28.0, 18.0],
				"Little": [30.0, 32.0, 20.0],
				"Thumb": [14.0, 12.0, 8.0],
			}
		"swordsman":
			spec = {
				"Index": [22.0, 28.0, 18.0],
				"Middle": [28.0, 34.0, 22.0],
				"Ring": [34.0, 38.0, 24.0],
				"Little": [38.0, 42.0, 26.0],
				"Thumb": [18.0, 16.0, 12.0],
			}
		"noble_observer":
			spec = {
				"Index": [13.0, 16.0, 10.0],
				"Middle": [18.0, 22.0, 14.0],
				"Ring": [24.0, 28.0, 18.0],
				"Little": [28.0, 30.0, 20.0],
				"Thumb": [14.0, 12.0, 8.0],
			}

	var dur := maxf(0.05, clip.length)
	for side: String in ["Left", "Right"]:
		var is_l: bool = (side == "Left")
		var caxis: Vector3 = finger_axes["l_curl" if is_l else "r_curl"]
		var taxis: Vector3 = finger_axes["l_thumb" if is_l else "r_thumb"]
		for fname in ["Index", "Middle", "Ring", "Little", "Thumb"]:
			var degs: Array = spec[fname]
			var segs := ["Metacarpal", "Proximal", "Distal"] if fname == "Thumb" else ["Proximal", "Intermediate", "Distal"]
			var axis := taxis if fname == "Thumb" else caxis
			for si in range(3):
				var bname: String = side + fname + segs[si]
				if not dst_rest_rots.has(bname):
					continue
				var np := NodePath(skel_rel + ":" + bname)
				if clip.find_track(np, Animation.TYPE_ROTATION_3D) >= 0:
					continue
				var d_rest: Quaternion = dst_rest_rots[bname]
				var d_grest: Quaternion = dst_grest_rots[bname]
				var q_world := Quaternion(axis, deg_to_rad(float(degs[si]))).normalized()
				var q_dst := (d_rest * (d_grest.inverse() * q_world * d_grest)).normalized()
				var rt := clip.add_track(Animation.TYPE_ROTATION_3D)
				clip.track_set_path(rt, np)
				clip.track_set_interpolation_type(rt, Animation.INTERPOLATION_LINEAR)
				clip.rotation_track_insert_key(rt, 0.0, q_dst)
				clip.rotation_track_insert_key(rt, dur, q_dst)

## Builds 4 restrained, natural, high-taste standing poses (subtle contrapposto weight shift, grounded soles, calm breath, low hanging arms!)
static func _build_refined_idle_clip(
	skel_rel: String,
	dst_rest_rots: Dictionary,
	dst_grest_rots: Dictionary,
	dst_hips_base_track: Vector3,
	dst_fwd: Vector3,
	dst_left: Vector3,
	dst_rig: Dictionary,
	motion_sc: float,
	persona_style: String
) -> Animation:
	var clip := Animation.new()
	var dur := 3.6
	clip.length = dur
	clip.loop_mode = Animation.LOOP_LINEAR
	var ctx := {
		"skel_rel": skel_rel,
		"rest": dst_rest_rots,
		"grest": dst_grest_rots,
		"hips_base": dst_hips_base_track,
		"fwd": dst_fwd,
		"left": dst_left,
		"rig": dst_rig,
		"persona": persona_style,
	}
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
		if not dst_rest_rots.has(bn):
			continue
		var ti := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(ti, NodePath(skel_rel + ":" + bn))
		clip.track_set_interpolation_type(ti, Animation.INTERPOLATION_LINEAR)
		tracks[bn] = ti

	var hp_t := -1
	if dst_rest_rots.has("Hips"):
		hp_t = clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(hp_t, NodePath(skel_rel + ":Hips"))
		clip.track_set_interpolation_type(hp_t, Animation.INTERPOLATION_CUBIC)

	const SAMPLES := 16
	for i in range(SAMPLES + 1):
		var u := float(i) / float(SAMPLES)
		var kt := u * dur
		var br := sin(u * TAU)         # gentle 3.6s calm breath
		var sw := sin(u * TAU + 0.6)   # barely perceptible living ease
		var hip_off := Vector3.ZERO
		var poses := {}

		match persona_style:
			"graceful_maiden":
				# Refined anime heroine contrapposto: soft weight on right hip, left knee delicately unlocked, flat soles, relaxed low arms!
				hip_off = Vector3(0.015 / motion_sc, (br * 0.005 - 0.004) / motion_sc, 0.0)
				poses["Hips"] = AnimeLocomotionSynthesizer._euler_world(ctx, 1.0, -4.0 + sw * 0.6, -2.2)
				poses["Spine"] = AnimeLocomotionSynthesizer._euler_world(ctx, -1.2 + br * 0.8, 2.5 - sw * 0.4, 1.4)
				poses["Chest"] = AnimeLocomotionSynthesizer._euler_world(ctx, -1.6 + br * 1.1, 1.5, 0.8)
				poses["UpperChest"] = AnimeLocomotionSynthesizer._euler_world(ctx, br * 0.7, 0.0, 0.0)
				poses["Neck"] = AnimeLocomotionSynthesizer._euler_world(ctx, -0.5 - br * 0.5, 0.0, -0.6)
				poses["Head"] = AnimeLocomotionSynthesizer._euler_world(ctx, -1.5 - br * 0.6, sw * 1.2, -1.4)
				poses["LeftShoulder"] = AnimeLocomotionSynthesizer._euler_world(ctx, 0.0, 0.0, -br * 1.0)
				poses["RightShoulder"] = AnimeLocomotionSynthesizer._euler_world(ctx, 0.0, 0.0, br * 1.0)
				poses["LeftUpperArm"] = AnimeLocomotionSynthesizer._arm_world(ctx, true, 9.2 + br * 0.8, 2.0 + sw * 0.6, 3.0)
				poses["LeftLowerArm"] = AnimeLocomotionSynthesizer._elbow_world(ctx, true, 11.5 - br * 1.2)
				poses["LeftHand"] = AnimeLocomotionSynthesizer._euler_world(ctx, 2.0, 0.0, 5.5)
				poses["RightUpperArm"] = AnimeLocomotionSynthesizer._arm_world(ctx, false, 9.6 + br * 0.8, 1.5 - sw * 0.5, -3.0)
				poses["RightLowerArm"] = AnimeLocomotionSynthesizer._elbow_world(ctx, false, 13.0 - br * 1.2)
				poses["RightHand"] = AnimeLocomotionSynthesizer._euler_world(ctx, 2.0, 0.0, -5.5)
				poses["LeftUpperLeg"] = AnimeLocomotionSynthesizer._euler_world(ctx, -4.5, 3.0, -2.8)
				poses["LeftLowerLeg"] = AnimeLocomotionSynthesizer._euler_world(ctx, 7.5, 0.0, 0.0)
				poses["LeftFoot"] = AnimeLocomotionSynthesizer._euler_world(ctx, -3.0, 0.0, 2.8)
				poses["RightUpperLeg"] = AnimeLocomotionSynthesizer._euler_world(ctx, 1.0, -2.0, 2.0)
				poses["RightLowerLeg"] = AnimeLocomotionSynthesizer._euler_world(ctx, 1.5, 0.0, 0.0)
				poses["RightFoot"] = AnimeLocomotionSynthesizer._euler_world(ctx, -2.5, 0.0, -2.0)

			"swordsman":
				# Cool grounded swordsman: subtly angled stance, calm chest, low poised hands
				hip_off = Vector3(0.0, (br * 0.005 - 0.005) / motion_sc, 0.0)
				poses["Hips"] = AnimeLocomotionSynthesizer._euler_world(ctx, 1.0, -6.5, 0.4)
				poses["Spine"] = AnimeLocomotionSynthesizer._euler_world(ctx, 0.5 + br * 0.8, 3.0, -0.3)
				poses["Chest"] = AnimeLocomotionSynthesizer._euler_world(ctx, -0.8 + br * 1.1, 3.5, 0.0)
				poses["UpperChest"] = AnimeLocomotionSynthesizer._euler_world(ctx, br * 0.7, 0.0, 0.0)
				poses["Neck"] = AnimeLocomotionSynthesizer._euler_world(ctx, 0.8 - br * 0.4, 1.0, 0.0)
				poses["Head"] = AnimeLocomotionSynthesizer._euler_world(ctx, 1.8 - br * 0.6, 1.8 + sw * 0.9, -0.5)
				poses["LeftShoulder"] = AnimeLocomotionSynthesizer._euler_world(ctx, 0.0, 0.0, -br * 0.9)
				poses["RightShoulder"] = AnimeLocomotionSynthesizer._euler_world(ctx, 0.0, 0.0, br * 0.9)
				poses["LeftUpperArm"] = AnimeLocomotionSynthesizer._arm_world(ctx, true, 11.2 + br * 0.7, 1.0 + sw * 0.5, 2.5)
				poses["LeftLowerArm"] = AnimeLocomotionSynthesizer._elbow_world(ctx, true, 13.0 - br * 1.0)
				poses["LeftHand"] = AnimeLocomotionSynthesizer._euler_world(ctx, 0.0, 0.0, 3.5)
				poses["RightUpperArm"] = AnimeLocomotionSynthesizer._arm_world(ctx, false, 11.8 + br * 0.7, 3.5 - sw * 0.4, -4.0)
				poses["RightLowerArm"] = AnimeLocomotionSynthesizer._elbow_world(ctx, false, 17.5 - br * 1.0)
				poses["RightHand"] = AnimeLocomotionSynthesizer._euler_world(ctx, -2.0, 0.0, -4.0)
				poses["LeftUpperLeg"] = AnimeLocomotionSynthesizer._euler_world(ctx, -3.5, 5.0, 1.2)
				poses["LeftLowerLeg"] = AnimeLocomotionSynthesizer._euler_world(ctx, 4.5, 0.0, 0.0)
				poses["LeftFoot"] = AnimeLocomotionSynthesizer._euler_world(ctx, -1.0, 0.0, -1.2)
				poses["RightUpperLeg"] = AnimeLocomotionSynthesizer._euler_world(ctx, 3.5, -6.0, -1.5)
				poses["RightLowerLeg"] = AnimeLocomotionSynthesizer._euler_world(ctx, 3.0, 0.0, 0.0)
				poses["RightFoot"] = AnimeLocomotionSynthesizer._euler_world(ctx, -6.5, 0.0, 1.5)

			"noble_observer":
				# Composed aristocratic stillness: tall upright spine, serene elevated gaze, slender balanced stance
				hip_off = Vector3(0.0, (br * 0.004 - 0.002) / motion_sc, 0.0)
				poses["Hips"] = AnimeLocomotionSynthesizer._euler_world(ctx, 0.0, 3.0, 0.0)
				poses["Spine"] = AnimeLocomotionSynthesizer._euler_world(ctx, -1.2 + br * 0.6, -1.5, 0.0)
				poses["Chest"] = AnimeLocomotionSynthesizer._euler_world(ctx, -1.8 + br * 0.8, -1.5, 0.0)
				poses["UpperChest"] = AnimeLocomotionSynthesizer._euler_world(ctx, br * 0.5, 0.0, 0.0)
				poses["Neck"] = AnimeLocomotionSynthesizer._euler_world(ctx, -1.0 - br * 0.3, 0.0, 0.0)
				poses["Head"] = AnimeLocomotionSynthesizer._euler_world(ctx, -2.8 - br * 0.4, sw * 1.0, 0.0)
				poses["LeftShoulder"] = AnimeLocomotionSynthesizer._euler_world(ctx, 0.0, 0.0, -br * 0.7)
				poses["RightShoulder"] = AnimeLocomotionSynthesizer._euler_world(ctx, 0.0, 0.0, br * 0.7)
				poses["LeftUpperArm"] = AnimeLocomotionSynthesizer._arm_world(ctx, true, 9.5 + br * 0.6, 2.0, 3.0)
				poses["LeftLowerArm"] = AnimeLocomotionSynthesizer._elbow_world(ctx, true, 12.0 - br * 0.8)
				poses["LeftHand"] = AnimeLocomotionSynthesizer._euler_world(ctx, 1.5, 0.0, 4.5)
				poses["RightUpperArm"] = AnimeLocomotionSynthesizer._arm_world(ctx, false, 10.0 + br * 0.6, 1.0, -3.0)
				poses["RightLowerArm"] = AnimeLocomotionSynthesizer._elbow_world(ctx, false, 14.0 - br * 0.8)
				poses["RightHand"] = AnimeLocomotionSynthesizer._euler_world(ctx, 1.5, 0.0, -4.5)
				poses["LeftUpperLeg"] = AnimeLocomotionSynthesizer._euler_world(ctx, -2.0, 3.0, -1.5)
				poses["LeftLowerLeg"] = AnimeLocomotionSynthesizer._euler_world(ctx, 2.5, 0.0, 0.0)
				poses["LeftFoot"] = AnimeLocomotionSynthesizer._euler_world(ctx, -0.5, 0.0, 1.5)
				poses["RightUpperLeg"] = AnimeLocomotionSynthesizer._euler_world(ctx, 1.5, -3.0, 1.5)
				poses["RightLowerLeg"] = AnimeLocomotionSynthesizer._euler_world(ctx, 1.5, 0.0, 0.0)
				poses["RightFoot"] = AnimeLocomotionSynthesizer._euler_world(ctx, -3.0, 0.0, -1.5)

			_:
				# "lively_boy" (米提): light natural youthful weight shift, relaxed low arms, bright forward gaze
				hip_off = Vector3(-0.012 / motion_sc, (br * 0.006 - 0.004) / motion_sc, 0.0)
				poses["Hips"] = AnimeLocomotionSynthesizer._euler_world(ctx, 1.2, 4.5 + sw * 0.8, 1.5)
				poses["Spine"] = AnimeLocomotionSynthesizer._euler_world(ctx, -0.8 + br * 0.9, -2.5, -1.0)
				poses["Chest"] = AnimeLocomotionSynthesizer._euler_world(ctx, -1.2 + br * 1.2, -2.0, -0.5)
				poses["UpperChest"] = AnimeLocomotionSynthesizer._euler_world(ctx, br * 0.8, 0.0, 0.0)
				poses["Neck"] = AnimeLocomotionSynthesizer._euler_world(ctx, -0.6 - br * 0.5, 0.0, 0.4)
				poses["Head"] = AnimeLocomotionSynthesizer._euler_world(ctx, -1.2 - br * 0.6, sw * 1.6, 1.2)
				poses["LeftShoulder"] = AnimeLocomotionSynthesizer._euler_world(ctx, 0.0, 0.0, -br * 1.1)
				poses["RightShoulder"] = AnimeLocomotionSynthesizer._euler_world(ctx, 0.0, 0.0, br * 1.1)
				poses["LeftUpperArm"] = AnimeLocomotionSynthesizer._arm_world(ctx, true, 11.0 + br * 0.9, 1.0 + sw * 0.7, 3.0)
				poses["LeftLowerArm"] = AnimeLocomotionSynthesizer._elbow_world(ctx, true, 13.0 - br * 1.2)
				poses["LeftHand"] = AnimeLocomotionSynthesizer._euler_world(ctx, 2.0, 0.0, 4.5)
				poses["RightUpperArm"] = AnimeLocomotionSynthesizer._arm_world(ctx, false, 11.4 + br * 0.9, 1.5 - sw * 0.7, -3.0)
				poses["RightLowerArm"] = AnimeLocomotionSynthesizer._elbow_world(ctx, false, 15.0 - br * 1.2)
				poses["RightHand"] = AnimeLocomotionSynthesizer._euler_world(ctx, 2.0, 0.0, -4.5)
				poses["LeftUpperLeg"] = AnimeLocomotionSynthesizer._euler_world(ctx, 1.0, 3.0, -1.2)
				poses["LeftLowerLeg"] = AnimeLocomotionSynthesizer._euler_world(ctx, 2.0, 0.0, 0.0)
				poses["LeftFoot"] = AnimeLocomotionSynthesizer._euler_world(ctx, -3.0, 0.0, 1.2)
				poses["RightUpperLeg"] = AnimeLocomotionSynthesizer._euler_world(ctx, -3.8, -3.5, 1.8)
				poses["RightLowerLeg"] = AnimeLocomotionSynthesizer._euler_world(ctx, 6.2, 0.0, 0.0)
				poses["RightFoot"] = AnimeLocomotionSynthesizer._euler_world(ctx, -2.4, 0.0, -1.8)

		if hp_t >= 0:
			clip.position_track_insert_key(hp_t, kt, dst_hips_base_track + hip_off)
		for bn in poses.keys():
			if tracks.has(bn):
				var d_rest: Quaternion = dst_rest_rots[bn]
				var d_grest: Quaternion = dst_grest_rots[bn]
				var q_dst := (d_rest * (d_grest.inverse() * (poses[bn] as Quaternion) * d_grest)).normalized()
				clip.rotation_track_insert_key(int(tracks[bn]), kt, q_dst)

	return clip

static func _build_graceful_aerial_clip(
	skel_rel: String,
	dst_rest_rots: Dictionary,
	dst_grest_rots: Dictionary,
	dst_hips_base_track: Vector3,
	dst_fwd: Vector3,
	dst_left: Vector3,
	is_glide: bool,
	persona_style: String
) -> Animation:
	var clip := Animation.new()
	var dur := 2.4 if is_glide else 1.8
	clip.length = dur
	clip.loop_mode = Animation.LOOP_LINEAR

	if dst_rest_rots.has("Hips"):
		var hp_t := clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(hp_t, NodePath(skel_rel + ":Hips"))
		for si in range(5):
			var frac := float(si) / 4.0
			var bob := sin(frac * TAU) * (0.025 if is_glide else 0.015)
			clip.position_track_insert_key(hp_t, frac * dur, Vector3(dst_hips_base_track.x, dst_hips_base_track.y + bob, dst_hips_base_track.z))

	var bone_specs: Dictionary = {}
	if is_glide:
		match persona_style:
			"swordsman":
				# Cool aerodynamic swordsman sky-dive: arms swept back like blade wings, heroic knee bend
				bone_specs = {
					"Hips":          [Vector3(14.0, 0.0, 0.0),  Vector3(16.0, 0.0, 0.0)],
					"Spine":         [Vector3(-4.0, 0.0, 0.0),  Vector3(-2.0, 0.0, 0.0)],
					"Chest":         [Vector3(-6.0, 0.0, 0.0),  Vector3(-4.0, 0.0, 0.0)],
					"Head":          [Vector3(-12.0, 0.0, 0.0), Vector3(-10.0, 0.0, 0.0)],
					"LeftUpperLeg":  [Vector3(24.0, 0.0, -2.0), Vector3(28.0, 0.0, -2.0)],
					"LeftLowerLeg":  [Vector3(18.0, 0.0, 0.0),  Vector3(22.0, 0.0, 0.0)],
					"LeftFoot":      [Vector3(34.0, 0.0, 0.0),  Vector3(38.0, 0.0, 0.0)],
					"RightUpperLeg": [Vector3(-8.0, 0.0, 2.0),  Vector3(-4.0, 0.0, 2.0)],
					"RightLowerLeg": [Vector3(46.0, 0.0, 0.0),  Vector3(40.0, 0.0, 0.0)],
					"RightFoot":     [Vector3(30.0, 0.0, 0.0),  Vector3(26.0, 0.0, 0.0)],
					"LeftUpperArm":  [Vector3(0.0, 38.0, -62.0), Vector3(0.0, 42.0, -58.0)],
					"LeftLowerArm":  [Vector3(-12.0, 0.0, 0.0),  Vector3(-16.0, 0.0, 0.0)],
					"RightUpperArm": [Vector3(0.0, -38.0, 62.0), Vector3(0.0, -42.0, 58.0)],
					"RightLowerArm": [Vector3(-12.0, 0.0, 0.0),  Vector3(-16.0, 0.0, 0.0)],
				}
			"noble_observer":
				# Serene levitating observer: nearly vertical composed posture, legs poised, hands gracefully conducting the wind
				bone_specs = {
					"Hips":          [Vector3(3.0, 0.0, 0.0),   Vector3(5.0, 0.0, 0.0)],
					"Spine":         [Vector3(-3.0, 0.0, 0.0),  Vector3(-1.0, 0.0, 0.0)],
					"Chest":         [Vector3(-4.0, 0.0, 0.0),  Vector3(-2.0, 0.0, 0.0)],
					"Head":          [Vector3(-5.0, 0.0, 0.0),  Vector3(-3.0, 0.0, 0.0)],
					"LeftUpperLeg":  [Vector3(10.0, 0.0, -3.0), Vector3(13.0, 0.0, -3.0)],
					"LeftLowerLeg":  [Vector3(14.0, 0.0, 0.0),  Vector3(18.0, 0.0, 0.0)],
					"LeftFoot":      [Vector3(28.0, 0.0, 0.0),  Vector3(32.0, 0.0, 0.0)],
					"RightUpperLeg": [Vector3(14.0, 0.0, 3.0),  Vector3(11.0, 0.0, 3.0)],
					"RightLowerLeg": [Vector3(24.0, 0.0, 0.0),  Vector3(20.0, 0.0, 0.0)],
					"RightFoot":     [Vector3(30.0, 0.0, 0.0),  Vector3(26.0, 0.0, 0.0)],
					"LeftUpperArm":  [Vector3(0.0, 12.0, -56.0), Vector3(0.0, 15.0, -52.0)],
					"LeftLowerArm":  [Vector3(-26.0, 0.0, 0.0),  Vector3(-30.0, 0.0, 0.0)],
					"RightUpperArm": [Vector3(0.0, -12.0, 56.0), Vector3(0.0, -15.0, 52.0)],
					"RightLowerArm": [Vector3(-26.0, 0.0, 0.0),  Vector3(-30.0, 0.0, 0.0)],
				}
			"lively_boy":
				# Cheerful playful sky-glider: joyful wide airplane arms & playful alternating trailing kicks!
				bone_specs = {
					"Hips":          [Vector3(12.0, 0.0, 0.0),  Vector3(15.0, 0.0, 0.0)],
					"Spine":         [Vector3(-5.0, 0.0, 0.0),  Vector3(-3.0, 0.0, 0.0)],
					"Chest":         [Vector3(-8.0, 0.0, 0.0),  Vector3(-6.0, 0.0, 0.0)],
					"Head":          [Vector3(-8.0, 0.0, 4.0),  Vector3(-6.0, 0.0, -4.0)],
					"LeftUpperLeg":  [Vector3(14.0, 0.0, -2.5), Vector3(26.0, 0.0, -2.5)],
					"LeftLowerLeg":  [Vector3(22.0, 0.0, 0.0),  Vector3(44.0, 0.0, 0.0)],
					"LeftFoot":      [Vector3(30.0, 0.0, 0.0),  Vector3(36.0, 0.0, 0.0)],
					"RightUpperLeg": [Vector3(26.0, 0.0, 2.5),  Vector3(14.0, 0.0, 2.5)],
					"RightLowerLeg": [Vector3(44.0, 0.0, 0.0),  Vector3(22.0, 0.0, 0.0)],
					"RightFoot":     [Vector3(36.0, 0.0, 0.0),  Vector3(30.0, 0.0, 0.0)],
					"LeftUpperArm":  [Vector3(0.0, 8.0, -24.0),  Vector3(0.0, 14.0, -18.0)],
					"LeftLowerArm":  [Vector3(-12.0, 0.0, 0.0),  Vector3(-16.0, 0.0, 0.0)],
					"RightUpperArm": [Vector3(0.0, -8.0, 24.0),  Vector3(0.0, -14.0, 18.0)],
					"RightLowerArm": [Vector3(-12.0, 0.0, 0.0),  Vector3(-16.0, 0.0, 0.0)],
				}
			_:
				# Graceful Maiden (凌云): neat legs swept together behind, airy fairy arms
				bone_specs = {
					"Hips":          [Vector3(8.0, 0.0, 0.0),   Vector3(10.0, 0.0, 0.0)],
					"Spine":         [Vector3(-6.0, 0.0, 0.0),  Vector3(-4.0, 0.0, 0.0)],
					"Chest":         [Vector3(-8.0, 0.0, 0.0),  Vector3(-6.0, 0.0, 0.0)],
					"Head":          [Vector3(-6.0, 0.0, 0.0),  Vector3(-4.0, 0.0, 0.0)],
					"LeftUpperLeg":  [Vector3(15.0, 0.0, -4.5), Vector3(19.0, 0.0, -4.5)],
					"LeftLowerLeg":  [Vector3(20.0, 0.0, 0.0),  Vector3(24.0, 0.0, 0.0)],
					"LeftFoot":      [Vector3(32.0, 0.0, 0.0),  Vector3(36.0, 0.0, 0.0)],
					"RightUpperLeg": [Vector3(21.0, 0.0, 4.5),  Vector3(17.0, 0.0, 4.5)],
					"RightLowerLeg": [Vector3(34.0, 0.0, 0.0),  Vector3(28.0, 0.0, 0.0)],
					"RightFoot":     [Vector3(34.0, 0.0, 0.0),  Vector3(30.0, 0.0, 0.0)],
					"LeftUpperArm":  [Vector3(0.0, 20.0, -48.0), Vector3(0.0, 24.0, -44.0)],
					"LeftLowerArm":  [Vector3(-18.0, 0.0, 0.0),  Vector3(-22.0, 0.0, 0.0)],
					"RightUpperArm": [Vector3(0.0, -20.0, 48.0), Vector3(0.0, -24.0, 44.0)],
					"RightLowerArm": [Vector3(-18.0, 0.0, 0.0),  Vector3(-22.0, 0.0, 0.0)],
				}
	else:
		var adduct := 4.5 if persona_style == "graceful_maiden" else 2.2
		bone_specs = {
			"Hips":          [Vector3(3.0, 0.0, 0.0),   Vector3(5.0, 0.0, 0.0)],
			"Spine":         [Vector3(3.0, 0.0, 0.0),   Vector3(5.0, 0.0, 0.0)],
			"Chest":         [Vector3(-3.0, 0.0, 0.0),  Vector3(-1.0, 0.0, 0.0)],
			"Head":          [Vector3(4.0, 0.0, 0.0),   Vector3(6.0, 0.0, 0.0)],
			"LeftUpperLeg":  [Vector3(4.0, 0.0, -adduct),  Vector3(7.0, 0.0, -adduct)],
			"LeftLowerLeg":  [Vector3(22.0, 0.0, 0.0),     Vector3(26.0, 0.0, 0.0)],
			"LeftFoot":      [Vector3(24.0, 0.0, 0.0),     Vector3(28.0, 0.0, 0.0)],
			"RightUpperLeg": [Vector3(10.0, 0.0, adduct),  Vector3(7.0, 0.0, adduct)],
			"RightLowerLeg": [Vector3(34.0, 0.0, 0.0),     Vector3(30.0, 0.0, 0.0)],
			"RightFoot":     [Vector3(28.0, 0.0, 0.0),     Vector3(24.0, 0.0, 0.0)],
			"LeftUpperArm":  [Vector3(0.0, 10.0, -56.0),   Vector3(0.0, 14.0, -52.0)],
			"LeftLowerArm":  [Vector3(-24.0, 0.0, 0.0),    Vector3(-28.0, 0.0, 0.0)],
			"RightUpperArm": [Vector3(0.0, -10.0, 56.0),   Vector3(0.0, -14.0, 52.0)],
			"RightLowerArm": [Vector3(-24.0, 0.0, 0.0),    Vector3(-28.0, 0.0, 0.0)],
		}

	for bname in bone_specs.keys():
		if not dst_rest_rots.has(bname):
			continue
		var pair: Array = bone_specs[bname]
		var deg_a: Vector3 = pair[0]
		var deg_b: Vector3 = pair[1]
		var d_rest: Quaternion = dst_rest_rots[bname]
		var d_grest: Quaternion = dst_grest_rots[bname]
		var d_grest_inv := d_grest.inverse()
		var rt := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(rt, NodePath(skel_rel + ":" + bname))
		for si in range(5):
			var frac := float(si) / 4.0
			var w := 0.5 - 0.5 * cos(frac * TAU)
			var deg := deg_a.lerp(deg_b, w)
			var q_world := (
				Quaternion(Vector3.UP, deg_to_rad(deg.y))
				* Quaternion(dst_fwd, deg_to_rad(deg.z))
				* Quaternion(dst_left, deg_to_rad(deg.x))
			).normalized()
			var q_dst := (d_rest * (d_grest_inv * q_world * d_grest)).normalized()
			clip.rotation_track_insert_key(rt, frac * dur, q_dst)

	return clip

static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var found := _find_skeleton(c)
		if found != null:
			return found
	return null

static func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found != null:
			return found
	return null
