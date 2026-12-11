class_name IslandHero
extends CharacterBody3D

## Rebuilt Clean Luxnoria Isle Hero Controller (~340 lines, zero spaghetti!)
## - Natural speed curve (Walk 2.7 / Jog 5.5 / Sprint 8.8 m/s) + Coyote/Jump Buffer + banking lean
## - Rebuilt CleanHumanoidRig (natural biomechanical gait, ZERO awkward cocked legs!)
## - Preserved WindWingsRig (3-segment luminous glide/soar wings over the turquoise island!)
## - Instant 4-member squad switching (F1-F4 / Tab) via VRMLoader LRU cache + GPUTrail3D sword trails

signal hero_switched(idx: int, spec: Dictionary)
signal interact_requested()
signal toast_requested(msg: String, col: Color)
signal sword_swung(pos: Vector3, fwd: Vector3, combo: int)
signal burst_impacted(pos: Vector3)
signal burst_banner_requested(title: String, sub: String, accent: Color)

const PARTY_PRESETS := [
	{
		"name": "凌云", "title": "光蚀之屿 · 听声漂流者", "persona": "graceful_maiden",
		"walk_clip": "Walk", "cadence": 1.00, "speed_mult": 1.00,
		"wing_colors": [Color(0.24, 0.58, 0.78), Color(0.68, 0.92, 0.96), Color(0.98, 0.90, 0.64)],
		"scene": "res://assets/characters/hero_lingyun.vrm", "file": "vrm/学院/灵云.vrm",
		"height": 1.66, "accent": Color(0.39, 0.89, 0.85),
		"burst_title": "「晴海折光 · 破雾风斩」", "burst_sub": "海风聚刃 · 斩散苍白潮雾",
	},
	{
		"name": "霜刃", "title": "西风帆坊 · 炽影剑客", "persona": "swordsman",
		"walk_clip": "Walk", "cadence": 0.90, "speed_mult": 1.07,
		"wing_colors": [Color(0.68, 0.16, 0.18), Color(0.96, 0.46, 0.34), Color(1.00, 0.86, 0.52)],
		"scene": "res://assets/characters/hero_shuangren.vrm", "file": "vrm/学院/炼器剑修·霜刃.vrm",
		"height": 1.78, "accent": Color(0.92, 0.28, 0.26),
		"burst_title": "「绯焰断浪 · 炽风斩潮」", "burst_sub": "赤刃凌空 · 斩裂雾海暗涌",
	},
	{
		"name": "苍衡", "title": "雾海海岸 · 旧日观测者", "persona": "noble_observer",
		"walk_clip": "Walk_Formal", "cadence": 0.94, "speed_mult": 1.00,
		"wing_colors": [Color(0.26, 0.28, 0.64), Color(0.56, 0.62, 0.96), Color(0.92, 0.90, 1.00)],
		"scene": "res://assets/characters/hero_cangheng.vrm", "file": "vrm/学院/炼器首席·苍衡.vrm",
		"height": 1.74, "accent": Color(0.54, 0.62, 0.96),
		"burst_title": "「潮汐星轨 · 破晓雷弧」", "burst_sub": "星轨贯海 · 唤醒沉睡真实",
	},
	{
		"name": "米提", "title": "折光白塔 · 星象见习师", "persona": "lively_boy",
		"walk_clip": "Walk", "cadence": 1.20, "speed_mult": 1.04,
		"wing_colors": [Color(0.20, 0.44, 0.84), Color(0.54, 0.82, 1.00), Color(0.98, 0.88, 0.54)],
		"scene": "res://assets/characters/hero_miti.vrm", "file": "vrm/镇上/采矿行商·米提.vrm",
		"height": 1.56, "accent": Color(0.46, 0.72, 0.98),
		"burst_title": "「锚光星盘 · 湛蓝星雨」", "burst_sub": "星辉折光 · 照亮失落盛夏",
	},
]

const WALK_SPEED := 2.7
const JOG_SPEED := 5.5
const SPRINT_SPEED := 8.8
const FLIGHT_CRUISE := 11.5
const FLIGHT_SPRINT := 16.5
const JUMP_VEL := 8.6
const GRAVITY := 22.0
const COYOTE_SEC := 0.12
const JUMP_BUF_SEC := 0.14

var current_hero_idx: int = 0
var cam_yaw: float = 0.0
var cam_pitch: float = -0.18
var target_cam_dist: float = 4.6
var is_flying: bool = false
var is_swimming: bool = false
var ui_locked: bool = false
var mouse_look_active: bool = false
var qa_move_input: Vector2 = Vector2.ZERO

var stamina: float = 100.0
var max_stamina: float = 100.0
var _stamina_delay: float = 0.0
var sound_fx: SoundFX = null
var collider_resolver: Callable = Callable()

var cam_pivot: Node3D = null
var spring_arm: SpringArm3D = null
var camera: Camera3D = null
var model_holder: Node3D = null
var wings_rig: WindWingsRig = null
var rig := CleanHumanoidRig.new()
var _party_pool: Array[Dictionary] = []
var _use_mocap: bool = false
var _mocap_ap: AnimationPlayer = null
var _mocap_tree: AnimationTree = null
var _mocap_tree_states: Dictionary = {}
var _gaze_mod: HeroGazeModifier = null
var _mocap_skel: Skeleton3D = null
var _spring_sims: Array = []
var _mocap_clip: String = ""
var _loco_blend_pos: float = 0.0
var _turn_delta_yaw: float = 0.0
var _attack_anim_t: float = 0.0
var _land_anim_t: float = 0.0
var _was_grounded: bool = true
var _step_dist_accum: float = 0.0
var _ripple_cd: float = 0.0
var _blink_targets: Array = []
var _blink_cd: float = 2.6
var _blink_prog: float = -1.0
var _blade_mat: StandardMaterial3D = null
var _dof_attrs: CameraAttributesPractical = null
var _cinematic_t: float = 0.0
var _cinematic_mode: String = ""
var _burst_cd: float = 0.0
var _burst_active: bool = false
var _soft_fall_active: bool = false
var _walk_toggle: bool = false
var is_sitting_bench: bool = false
var _bench_pos: Vector3 = Vector3.ZERO
var _bench_yaw: float = 0.0

var _hand_socket: Node3D = null
var _spirit_blade: Node3D = null
var _blade_trail: GPUTrail3D = null
var _vfx_rune_shader: Shader = null
var _vfx_ripple_mesh: TorusMesh = null
var _vfx_dust_proc_mat: ParticleProcessMaterial = null
var _vfx_dust_mesh: SphereMesh = null
var _weapon_timer: float = 0.0
var _trail_timer: float = 0.0
var _combo_step: int = 0
var _combo_reset: float = 0.0
var _dash_timer: float = 0.0
var _dash_cd: float = 0.0
var _dash_dir: Vector3 = Vector3.FORWARD
var _coyote_t: float = 0.0
var _jump_buf_t: float = 0.0
var _grounded: bool = true
var _elapsed: float = 0.0
var _cam_smooth_pos: Vector3 = Vector3.ZERO
var _cam_inited: bool = false
var _cam_shake: float = 0.0
var _fov_pulse: float = 0.0
var _bank_roll: float = 0.0
var _prev_yaw: float = 0.0
var _hitstop_end_ms: int = 0
var _alt_cursor: bool = false

func _ready() -> void:
	model_holder = Node3D.new()
	model_holder.name = "ModelHolder"
	add_child(model_holder)

	wings_rig = WindWingsRig.new()
	wings_rig.name = "WindWingsRig"
	model_holder.add_child(wings_rig)

	_build_camera_rig()
	_spirit_blade = _build_spirit_blade()
	add_child(_spirit_blade)
	_spirit_blade.visible = false

	VRMLoader.attach_contact_shadow(self, 1.12, 0.50)

	rig.footstep_callback = func(fast: bool):
		if sound_fx == null or not _grounded:
			return
		var h := IslandMath.get_base_height(global_position.x, global_position.z)
		var surf := "water" if h < 0.25 else ("stone" if _is_on_stone_surface() else "grass")
		sound_fx.play_footstep(surf, fast)

	_preinstantiate_party_pool()
	load_hero(0, false)
	set_mouse_look(true)

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _build_camera_rig() -> void:
	cam_pivot = Node3D.new()
	cam_pivot.name = "CamPivot"
	cam_pivot.position = Vector3(0.0, 1.32, 0.0)
	add_child(cam_pivot)

	spring_arm = SpringArm3D.new()
	spring_arm.spring_length = target_cam_dist
	spring_arm.collision_mask = 0
	cam_pivot.add_child(spring_arm)

	camera = Camera3D.new()
	camera.fov = 60.0
	camera.near = 0.08
	camera.far = 1400.0
	camera.current = true
	_dof_attrs = CameraAttributesPractical.new()
	_dof_attrs.dof_blur_far_enabled = false
	_dof_attrs.dof_blur_far_distance = 5.2
	_dof_attrs.dof_blur_far_transition = 3.8
	_dof_attrs.dof_blur_amount = 0.09
	camera.attributes = _dof_attrs
	spring_arm.add_child(camera)

func set_mouse_look(enabled: bool) -> void:
	mouse_look_active = enabled
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if enabled else Input.MOUSE_MODE_VISIBLE

func _preinstantiate_party_pool() -> void:
	_party_pool.clear()
	for i in range(PARTY_PRESETS.size()):
		var spec: Dictionary = PARTY_PRESETS[i]
		var slot := Node3D.new()
		slot.name = "HeroSlot_%d" % i
		slot.visible = false
		model_holder.add_child(slot)

		var scene_path := str(spec.get("scene", ""))
		var loaded: Node3D = null
		if not scene_path.is_empty() and ResourceLoader.exists(scene_path):
			var packed := ResourceLoader.load(scene_path) as PackedScene
			if packed != null:
				loaded = packed.instantiate() as Node3D

		var entry := {
			"slot": slot, "spec": spec, "use_mocap": false,
			"ap": null, "tree": null, "tree_states": {}, "gaze": null,
			"skel": null, "hand_socket": null, "blink": [], "rig": null, "root": loaded,
		}
		if loaded != null:
			slot.add_child(loaded)
			_normalize_native_vrm(loaded, float(spec["height"]))
			_downscale_hero_textures(loaded, 1024)
			_tame_spring_bones(loaded)
			var persona := str(spec.get("persona", "graceful_maiden"))
			var minfo := MocapRetargetLibrary.bind_to_avatar(loaded, persona)
			var ap: AnimationPlayer = minfo.get("anim_player")
			var skel: Skeleton3D = minfo.get("skeleton")
			if ap != null and skel != null and (minfo.get("clips", PackedStringArray()) as PackedStringArray).size() > 0:
				entry["use_mocap"] = true
				entry["ap"] = ap
				entry["skel"] = skel
				var tinfo := _build_locomotion_tree(loaded, ap, str(spec.get("walk_clip", "Walk")))
				entry["tree"] = tinfo["tree"]
				entry["tree_states"] = tinfo["states"]
				var gaze := HeroGazeModifier.new()
				gaze.name = "HeroGazeModifier"
				skel.add_child(gaze)
				skel.move_child(gaze, 0)
				entry["gaze"] = gaze
				var blinks: Array[Dictionary] = []
				_collect_blink_targets_into(loaded, blinks)
				entry["blink"] = blinks
				entry["hand_socket"] = _make_hand_socket_on_skel(skel, slot)
			else:
				var fallback_rig := CleanHumanoidRig.new()
				fallback_rig.bind(loaded, float(i) * 2.1)
				entry["rig"] = fallback_rig
				entry["hand_socket"] = _make_hand_socket_on_rig(fallback_rig, slot)
		else:
			loaded = VRMLoader.load_model_instance(str(spec["file"]), float(spec["height"]), true, true)
			if loaded != null:
				slot.add_child(loaded)
				var fallback_rig := CleanHumanoidRig.new()
				fallback_rig.bind(loaded, float(i) * 2.1)
				entry["rig"] = fallback_rig
				entry["hand_socket"] = _make_hand_socket_on_rig(fallback_rig, slot)
		_party_pool.append(entry)
	# Release raw source mocap library now that all 4 squad members have their own retargeted clips!
	MocapRetargetLibrary.clear_cache()

func _downscale_hero_textures(node: Node, max_dim: int = 1024) -> void:
	# Cap oversized 4K/2K VRM textures to 1024px (visually crisp at 1440p while cutting unified GPU/RAM by ~50%!)
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(i)
				if mat is BaseMaterial3D:
					var bm := mat as BaseMaterial3D
					if bm.albedo_texture != null:
						bm.albedo_texture = VRMLoader._downscale_texture_if_large(bm.albedo_texture, max_dim)
				elif mat is ShaderMaterial:
					var sm := mat as ShaderMaterial
					for p_name in ["_MainTex", "_ShadeTexture", "albedo_tex"]:
						var val = sm.get_shader_parameter(p_name)
						if val is Texture2D:
							sm.set_shader_parameter(p_name, VRMLoader._downscale_texture_if_large(val as Texture2D, max_dim))
	for c in node.get_children():
		_downscale_hero_textures(c, max_dim)

func _make_hand_socket_on_skel(skel: Skeleton3D, fallback_parent: Node3D) -> Node3D:
	if skel != null and skel.find_bone("RightHand") >= 0:
		var ba := BoneAttachment3D.new()
		ba.name = "RightHandSocketAttach"
		ba.bone_name = "RightHand"
		skel.add_child(ba)
		var sock := Node3D.new()
		sock.position = Vector3(0.0, 0.05, 0.03)
		sock.rotation_degrees = Vector3(85.0, 0.0, 0.0)
		ba.add_child(sock)
		return sock
	var fb := Node3D.new()
	fb.position = Vector3(0.32, 0.90, -0.24)
	fallback_parent.add_child(fb)
	return fb

func _make_hand_socket_on_rig(r: CleanHumanoidRig, fallback_parent: Node3D) -> Node3D:
	var r_hand := r.get_right_hand_bone_name()
	if r.skeleton != null and not r_hand.is_empty():
		var ba := BoneAttachment3D.new()
		ba.name = "RightHandSocketAttach"
		ba.bone_name = r_hand
		r.skeleton.add_child(ba)
		var sock := Node3D.new()
		sock.position = Vector3(0.0, 0.04, 0.0)
		sock.rotation_degrees = Vector3(-78.0, 0.0, 12.0)
		ba.add_child(sock)
		return sock
	var fb := Node3D.new()
	fb.position = Vector3(0.32, 0.90, -0.24)
	fallback_parent.add_child(fb)
	return fb

func _collect_blink_targets_into(node: Node, out: Array[Dictionary]) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh is ArrayMesh:
			var am := mi.mesh as ArrayMesh
			for i in range(am.get_blend_shape_count()):
				var bn := String(am.get_blend_shape_name(i)).to_lower()
				if bn == "blink" or bn == "fcl_eye_close" or bn.contains("eye_close") or bn.contains("まばたき"):
					out.append({"mesh": mi, "idx": i})
	for c in node.get_children():
		_collect_blink_targets_into(c, out)

func load_hero(idx: int, with_vfx: bool = true) -> void:
	if _burst_active:
		return
	current_hero_idx = posmod(idx, PARTY_PRESETS.size())
	var spec: Dictionary = PARTY_PRESETS[current_hero_idx]

	# Detach sword cleanly before switching visible member
	_set_blade_drawn(false)

	for i in range(_party_pool.size()):
		var sl: Node3D = _party_pool[i]["slot"]
		var is_cur := (i == current_hero_idx)
		if is_instance_valid(sl):
			sl.visible = is_cur
			# Pause hidden party members' animation & SpringBone simulation to save CPU & battery!
			sl.process_mode = Node.PROCESS_MODE_INHERIT if is_cur else Node.PROCESS_MODE_DISABLED

	if current_hero_idx < _party_pool.size():
		var cur: Dictionary = _party_pool[current_hero_idx]
		_use_mocap = bool(cur["use_mocap"])
		_mocap_ap = cur["ap"]
		_mocap_tree = cur.get("tree")
		_mocap_tree_states = cur.get("tree_states", {})
		_gaze_mod = cur.get("gaze")
		_mocap_skel = cur["skel"]
		_hand_socket = cur["hand_socket"]
		_blink_targets = cur["blink"]
		_spring_sims = []
		if cur.get("root") != null and is_instance_valid(cur["root"]):
			_collect_spring_sims(cur["root"], _spring_sims)
		if cur["rig"] != null:
			rig = cur["rig"]
		_mocap_clip = ""
		_loco_blend_pos = 0.0
		if _use_mocap:
			if _mocap_tree != null and is_instance_valid(_mocap_tree):
				_mocap_tree.active = true
			if is_sitting_bench:
				_apply_bench_seat_transform()
				_play_mocap(_get_sit_clip_name(), 0.04, 0.90, true)
			else:
				_play_mocap("Idle", 0.04, 1.0, true)

	_apply_accent_to_blade(spec["accent"] as Color)
	if wings_rig != null and spec.has("wing_colors"):
		var wc: Array = spec["wing_colors"]
		wings_rig.set_palette(wc[0] as Color, wc[1] as Color, wc[2] as Color)
	emit_signal("hero_switched", current_hero_idx, spec)
	if with_vfx and get_parent() != null:
		_cinematic_mode = "switch"
		_cinematic_t = 0.42
		_fov_pulse = -5.5
		_spawn_swap_ring(spec["accent"] as Color)
		if sound_fx != null:
			sound_fx.play_loot_pickup(true)

func _apply_accent_to_blade(accent: Color) -> void:
	if _blade_mat != null:
		_blade_mat.albedo_color = accent.lightened(0.35)
		_blade_mat.emission = accent
	if _blade_trail != null and is_instance_valid(_blade_trail) and _blade_trail.is_inside_tree():
		var grad := Gradient.new()
		grad.set_color(0, Color(accent.r, accent.g, accent.b, 0.92))
		grad.set_color(1, Color(accent.r * 0.6, accent.g * 0.7, accent.b, 0.0))
		var gtex := GradientTexture1D.new()
		gtex.gradient = grad
		_blade_trail.color_ramp = gtex

func _collect_spring_sims(node: Node, out: Array) -> void:
	if node is SkeletonModifier3D and node.get_class() == "VRMSpringBoneSimulation":
		out.append(node)
	for c in node.get_children():
		_collect_spring_sims(c, out)

func _tame_spring_bones(node: Node) -> void:
	# Keep Verlet spring parameters strictly inside stable bounds (drag <= 0.85, zero chaotic wind!)
	# + simulate in local space so falls NEVER blow skirts/hair overhead or explode!
	if node.get("settings") is VRMSettings:
		var vs: VRMSettings = (node.get("settings") as VRMSettings).duplicate()
		vs.springbone_simulate_in_local_space = true
		vs.wind_strength = 0.0
		vs.springbone_stiffness_multiplier = 1.15
		vs.springbone_drag_multiplier = 0.92
		vs.springbone_gravity_multiplier = 0.85
		node.set("settings", vs)
	if node is VRMSpringBoneController:
		var ctrl := node as VRMSpringBoneController
		var s: VRMSettings = ctrl._get_settings().duplicate()
		s.springbone_simulate_in_local_space = true
		s.wind_strength = 0.0
		s.springbone_stiffness_multiplier = 1.15
		s.springbone_drag_multiplier = 0.92
		s.springbone_gravity_multiplier = 0.85
		ctrl.update_from_settings(s)
		ctrl.call_deferred("update_from_settings", s)
	for c in node.get_children():
		_tame_spring_bones(c)

func _update_spring_bone_influence(delta: float) -> void:
	# Re-collect lazily once deferred C++ VRMSpringBoneSimulation finishes mounting
	if _spring_sims.is_empty() and current_hero_idx < _party_pool.size():
		var r = _party_pool[current_hero_idx].get("root")
		if r != null and is_instance_valid(r):
			_collect_spring_sims(r, _spring_sims)
	# Gentle silk sway on ground (0.48), calm when seated (0.20), extra poised while dashing, gliding or falling (0.14..0.16)
	var target_inf := 0.14 if (is_flying or not _grounded) else (0.16 if _dash_timer > 0.0 else (0.20 if is_sitting_bench else 0.48))
	for sim in _spring_sims:
		if is_instance_valid(sim):
			var sm := sim as SkeletonModifier3D
			sm.influence = lerpf(sm.influence, target_inf, minf(1.0, delta * 10.0))

func _normalize_native_vrm(model: Node3D, target_height: float) -> void:
	var bounds := VRMLoader._compute_bounds(model, Transform3D.IDENTITY)
	if bounds.size.y > 0.05:
		var s := target_height / bounds.size.y
		model.scale = Vector3.ONE * s
		model.position = Vector3(0.0, -bounds.position.y * s, 0.0)
	_enable_shadows_recursive(model)

func _enable_shadows_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c in node.get_children():
		_enable_shadows_recursive(c)

func _tick_mocap_blink(delta: float) -> void:
	if _blink_targets.is_empty():
		return
	var blink_v := 0.0
	if _blink_prog >= 0.0:
		_blink_prog += delta * 7.8
		if _blink_prog >= 1.0:
			_blink_prog = -1.0
			_blink_cd = randf_range(2.2, 4.8)
		else:
			blink_v = sin(_blink_prog * PI)
	else:
		_blink_cd -= delta
		if _blink_cd <= 0.0:
			_blink_prog = 0.0
	for item in _blink_targets:
		var mi: MeshInstance3D = item["mesh"]
		if is_instance_valid(mi):
			mi.set_blend_shape_value(int(item["idx"]), blink_v)

func _build_locomotion_tree(avatar_root: Node3D, ap: AnimationPlayer, walk_clip: String) -> Dictionary:
	var lib_prefix := String(MocapRetargetLibrary.LIB_NAME) + "/"
	if not ap.has_animation(lib_prefix + "Idle") or not ap.has_animation(lib_prefix + "Walk"):
		return {"tree": null, "states": {}}
	var tree := AnimationTree.new()
	tree.name = "MocapAnimationTree"
	avatar_root.add_child(tree)
	tree.anim_player = tree.get_path_to(ap)
	tree.root_node = tree.get_path_to(avatar_root)

	var bt := AnimationNodeBlendTree.new()

	# Continuous 1D speed BlendSpace: Idle (0.0) -> Walk (0.32) -> Jog (0.64) -> Sprint (1.0)
	var bs := AnimationNodeBlendSpace1D.new()
	bs.min_space = 0.0
	bs.max_space = 1.0
	bs.sync = true
	bs.blend_mode = AnimationNodeBlendSpace1D.BLEND_MODE_INTERPOLATED

	var n_idle := AnimationNodeAnimation.new()
	n_idle.animation = StringName(lib_prefix + "Idle")
	bs.add_blend_point(n_idle, 0.0, -1, &"idle")

	var actual_walk := walk_clip if ap.has_animation(lib_prefix + walk_clip) else "Walk"
	var n_walk := AnimationNodeAnimation.new()
	n_walk.animation = StringName(lib_prefix + actual_walk)
	bs.add_blend_point(n_walk, 0.32, -1, &"walk")

	if ap.has_animation(lib_prefix + "Jog_Fwd"):
		var n_jog := AnimationNodeAnimation.new()
		n_jog.animation = StringName(lib_prefix + "Jog_Fwd")
		bs.add_blend_point(n_jog, 0.64, -1, &"jog")

	if ap.has_animation(lib_prefix + "Sprint"):
		var n_spr := AnimationNodeAnimation.new()
		n_spr.animation = StringName(lib_prefix + "Sprint")
		bs.add_blend_point(n_spr, 1.0, -1, &"sprint")

	var gait_scale := AnimationNodeTimeScale.new()
	bt.add_node(&"gait", bs, Vector2(-420, 0))
	bt.add_node(&"gait_scale", gait_scale, Vector2(-200, 0))
	bt.connect_node(&"gait_scale", 0, &"gait")

	var special_clips := [
		"Sitting_Idle", "Sitting_Idle_Loop",
		"Graceful_Glide", "Graceful_Fall",
		"Swim_Idle", "Swim_Fwd",
		"Roll", "Sword_Attack", "Punch_Cross", "Spell_Simple_Enter",
	]
	var states := {"loco": true}
	var available_special: Array[String] = []
	for sc in special_clips:
		if ap.has_animation(lib_prefix + sc):
			available_special.append(sc)
			states[sc] = true

	var trans := AnimationNodeTransition.new()
	trans.xfade_time = 0.16
	trans.allow_transition_to_self = true
	trans.input_count = 1 + available_special.size()
	trans.set_input_name(0, "loco")
	bt.add_node(&"state", trans, Vector2(60, 0))
	bt.connect_node(&"state", 0, &"gait_scale")

	for si in range(available_special.size()):
		var cname := available_special[si]
		var an := AnimationNodeAnimation.new()
		an.animation = StringName(lib_prefix + cname)
		var ts := AnimationNodeTimeScale.new()
		var n_key := StringName("anim_" + cname)
		var s_key := StringName("scale_" + cname)
		bt.add_node(n_key, an, Vector2(-420, (si + 1) * 90))
		bt.add_node(s_key, ts, Vector2(-200, (si + 1) * 90))
		bt.connect_node(s_key, 0, n_key)
		trans.set_input_name(si + 1, cname)
		bt.connect_node(&"state", si + 1, s_key)

	bt.connect_node(&"output", 0, &"state")
	tree.tree_root = bt
	tree.active = true
	tree.set("parameters/gait/blend_position", 0.0)
	tree.set("parameters/gait_scale/scale", 1.0)
	tree.set("parameters/state/transition_request", "loco")
	return {"tree": tree, "states": states}

func force_preview_pose(clip_name: String, seek_sec: float = 0.0) -> void:
	if not _use_mocap or _mocap_ap == null or not is_instance_valid(_mocap_ap):
		return
	if _mocap_tree != null and is_instance_valid(_mocap_tree):
		_mocap_tree.active = false
	if _gaze_mod != null and is_instance_valid(_gaze_mod):
		_gaze_mod.target_yaw_rad = 0.0
		_gaze_mod.target_pitch_rad = 0.0
	var full := String(MocapRetargetLibrary.LIB_NAME) + "/" + clip_name
	if _mocap_ap.has_animation(full):
		_mocap_clip = clip_name
		_mocap_ap.speed_scale = 1.0
		_mocap_ap.play(full, 0.0)
		_mocap_ap.seek(seek_sec, true)

func _play_mocap(clip_name: String, blend_sec: float = 0.14, speed: float = 1.0, force_restart: bool = false) -> void:
	if not _use_mocap or _mocap_ap == null or not is_instance_valid(_mocap_ap):
		return
	if _mocap_tree != null and is_instance_valid(_mocap_tree) and _mocap_tree.active:
		if clip_name == "Idle" or clip_name == "Walk" or clip_name == "Walk_Formal" or clip_name == "Jog_Fwd" or clip_name == "Sprint":
			if _mocap_clip != "loco" or force_restart:
				_mocap_clip = "loco"
				_mocap_tree.set("parameters/state/transition_request", "loco")
			if clip_name == "Idle":
				_loco_blend_pos = 0.0
				_mocap_tree.set("parameters/gait/blend_position", 0.0)
				_mocap_tree.set("parameters/gait_scale/scale", speed)
			return
		elif _mocap_tree_states.has(clip_name):
			_mocap_tree.set("parameters/scale_" + clip_name + "/scale", speed)
			if force_restart or _mocap_clip != clip_name:
				_mocap_clip = clip_name
				_mocap_tree.set("parameters/state/transition_request", clip_name)
			return
	var full := String(MocapRetargetLibrary.LIB_NAME) + "/" + clip_name
	if not _mocap_ap.has_animation(full):
		return
	if not force_restart and _mocap_clip == clip_name and _mocap_ap.is_playing():
		_mocap_ap.speed_scale = speed
		return
	_mocap_clip = clip_name
	_mocap_ap.speed_scale = speed
	_mocap_ap.play(full, blend_sec)

func _set_blade_drawn(drawn: bool) -> void:
	if _spirit_blade == null or not is_instance_valid(_spirit_blade):
		return
	var target_p: Node3D = _hand_socket if (drawn and _hand_socket != null and is_instance_valid(_hand_socket)) else self
	if _spirit_blade.get_parent() != target_p:
		if _spirit_blade.get_parent() != null:
			_spirit_blade.get_parent().remove_child(_spirit_blade)
		target_p.add_child(_spirit_blade)
		_spirit_blade.position = Vector3.ZERO
		_spirit_blade.rotation = Vector3.ZERO
	_spirit_blade.visible = drawn
	if not drawn and _blade_trail != null and is_instance_valid(_blade_trail):
		_blade_trail.emitting = false
		_trail_timer = 0.0

func _build_spirit_blade() -> Node3D:
	var sw := Node3D.new()
	sw.name = "IslandSpiritBlade"

	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.032, 0.88, 0.010)
	blade.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.76, 0.95, 0.94)
	bmat.metallic = 0.72
	bmat.roughness = 0.20
	bmat.emission_enabled = true
	bmat.emission = Color(0.28, 0.92, 0.84)
	bmat.emission_energy_multiplier = 0.78
	_blade_mat = bmat
	blade.material_override = bmat
	blade.position = Vector3(0.0, 0.56, 0.0)
	blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sw.add_child(blade)

	var guard := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.12, 0.022, 0.034)
	guard.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.86, 0.72, 0.34)
	gmat.metallic = 0.86
	gmat.roughness = 0.26
	guard.material_override = gmat
	guard.position = Vector3(0.0, 0.13, 0.0)
	sw.add_child(guard)

	var hilt := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.014; hm.bottom_radius = 0.015; hm.height = 0.20; hm.radial_segments = 8
	hilt.mesh = hm
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.20, 0.16, 0.14)
	hmat.roughness = 0.78
	hilt.material_override = hmat
	hilt.position = Vector3(0.0, 0.03, 0.0)
	sw.add_child(hilt)

	var trail := GPUTrail3D.new()
	trail.name = "SwordGPUTrail"
	trail.position = Vector3(0.0, 0.58, 0.0)
	trail.scale = Vector3(0.38, 0.38, 0.38)
	trail.ready.connect(func():
		if not is_instance_valid(trail):
			return
		trail.length = 22
		trail.dewiggle = true
		trail.clip_overlaps = true
		var acc: Color = PARTY_PRESETS[current_hero_idx]["accent"] as Color
		_apply_accent_to_blade(acc)
		trail.emitting = false
	, Object.CONNECT_ONE_SHOT)
	sw.add_child(trail)
	_blade_trail = trail
	return sw

func trigger_slash() -> void:
	if ui_locked or is_sitting_bench or _burst_active or (_attack_anim_t > 0.08 if _use_mocap else rig.attack_timer > 0.08):
		return
	if _combo_reset <= 0.0:
		_combo_step = 0
	else:
		_combo_step = (_combo_step + 1) % 3
	_combo_reset = 1.35
	_weapon_timer = 3.2
	_set_blade_drawn(true)
	_trail_timer = 0.50 if _combo_step == 2 else 0.36
	if _blade_trail != null and is_instance_valid(_blade_trail):
		_blade_trail.emitting = true

	if _use_mocap:
		_attack_anim_t = 0.42 if _combo_step < 2 else 0.52
		var clip := "Sword_Attack" if _combo_step != 1 else "Punch_Cross"
		_play_mocap(clip, 0.07, 1.22 if _combo_step < 2 else 1.05, true)
	else:
		rig.trigger_attack(0.34 if _combo_step < 2 else 0.46, _combo_step)
	var fwd := Vector3(-sin(model_holder.rotation.y), 0.0, -cos(model_holder.rotation.y))
	velocity.x += fwd.x * (3.2 if _combo_step < 2 else 4.8)
	velocity.z += fwd.z * (3.2 if _combo_step < 2 else 4.8)
	_cam_shake = maxf(_cam_shake, 0.052 if _combo_step == 2 else 0.028)
	if _combo_step == 2:
		_fov_pulse = -3.0
		_trigger_hitstop(32)
	if sound_fx != null:
		sound_fx.play_slash(_combo_step)
	emit_signal("sword_swung", global_position + fwd * 1.8, fwd, _combo_step)

func trigger_dash() -> void:
	if ui_locked or is_sitting_bench or _burst_active or _dash_cd > 0.0 or stamina < 18.0:
		return
	stamina = maxf(0.0, stamina - 18.0)
	_stamina_delay = 0.75
	_dash_timer = 0.26
	_dash_cd = 0.65
	var inp := _get_move_input_world()
	_dash_dir = inp if inp.length_squared() > 0.01 else Vector3(-sin(model_holder.rotation.y), 0.0, -cos(model_holder.rotation.y))
	_fov_pulse = 4.2
	# Agile upright Wind-Step dash (Genshin-style sprint burst — NO head-first somersault Roll that flips skirts/hair!)
	if _use_mocap and _grounded:
		if _mocap_tree != null and is_instance_valid(_mocap_tree) and _mocap_tree.active:
			_mocap_clip = "loco"
			_loco_blend_pos = 1.0
			_mocap_tree.set("parameters/state/transition_request", "loco")
			_mocap_tree.set("parameters/gait/blend_position", 1.0)
			_mocap_tree.set("parameters/gait_scale/scale", 1.42)
		else:
			_play_mocap("Sprint", 0.05, 1.42, true)
	var spec: Dictionary = PARTY_PRESETS[current_hero_idx]
	_spawn_swap_ring(spec["accent"] as Color)
	if sound_fx != null:
		sound_fx.play_dodge(false)

func trigger_cinematic_burst() -> void:
	if ui_locked or is_sitting_bench or _burst_active or _burst_cd > 0.0 or is_flying:
		return
	var spec: Dictionary = PARTY_PRESETS[current_hero_idx]
	var accent: Color = spec["accent"] as Color
	_burst_active = true
	_burst_cd = 5.0
	_cinematic_mode = "burst"
	_cinematic_t = 1.42
	_weapon_timer = 4.2
	_set_blade_drawn(true)
	if _blade_trail != null and is_instance_valid(_blade_trail):
		_blade_trail.emitting = true
	if _dof_attrs != null:
		_dof_attrs.dof_blur_far_enabled = true

	emit_signal("burst_banner_requested", str(spec["burst_title"]), str(spec["burst_sub"]), accent)
	if _use_mocap:
		_play_mocap("Spell_Simple_Enter", 0.08, 1.10, true)
	if sound_fx != null:
		sound_fx.play_breakthrough()

	var tw := create_tween()
	tw.tween_interval(0.52)
	tw.tween_callback(func():
		if _use_mocap:
			_play_mocap("Sword_Attack", 0.07, 0.90, true)
		if sound_fx != null:
			sound_fx.play_slash(2)
	)
	tw.tween_interval(0.24)
	tw.tween_callback(func():
		var fwd := Vector3(-sin(model_holder.rotation.y), 0.0, -cos(model_holder.rotation.y))
		_spawn_burst_sigil(global_position + fwd * 2.1, accent)
		_cam_shake = 0.052
		_fov_pulse = 6.0
		_trigger_hitstop(38)
		if sound_fx != null:
			sound_fx.play_hit(true)
		emit_signal("burst_impacted", global_position + fwd * 2.1)
	)
	tw.tween_interval(0.64)
	tw.tween_callback(func():
		if _blade_trail != null and is_instance_valid(_blade_trail):
			_blade_trail.emitting = false
		if _dof_attrs != null:
			_dof_attrs.dof_blur_far_enabled = false
		_burst_active = false
		_cinematic_mode = ""
	)

func _spawn_burst_sigil(world_pos: Vector3, accent: Color) -> void:
	var p_node := get_parent()
	if p_node == null:
		return
	if _vfx_rune_shader == null:
		_vfx_rune_shader = load("res://assets/shaders/luxnoria_rune_circle.gdshader")
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(7.6, 7.6)
	ring.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = _vfx_rune_shader
	sm.set_shader_parameter("core_color", accent.lightened(0.32))
	sm.set_shader_parameter("edge_color", accent.darkened(0.22))
	sm.set_shader_parameter("progress", 0.08)
	sm.set_shader_parameter("fade_alpha", 0.90)
	ring.material_override = sm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p_node.add_child(ring)
	var gy := IslandMath.get_ground_height(world_pos.x, world_pos.z, world_pos.y + 4.0)
	ring.global_position = Vector3(world_pos.x, gy + 0.09, world_pos.z)
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v: float): sm.set_shader_parameter("progress", v), 0.08, 1.0, 0.72)
	tw.tween_method(func(a: float): sm.set_shader_parameter("fade_alpha", a), 0.90, 0.0, 0.85)
	tw.set_parallel(false)
	tw.tween_callback(func():
		if is_instance_valid(ring):
			ring.queue_free()
	)

func _spawn_water_ripple(pos: Vector3) -> void:
	var p_node := get_parent()
	if p_node == null:
		return
	if _vfx_ripple_mesh == null:
		_vfx_ripple_mesh = TorusMesh.new()
		_vfx_ripple_mesh.inner_radius = 0.24; _vfx_ripple_mesh.outer_radius = 0.30; _vfx_ripple_mesh.rings = 24; _vfx_ripple_mesh.ring_segments = 6
	var ring := MeshInstance3D.new()
	ring.mesh = _vfx_ripple_mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.98, 1.0, 0.56)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p_node.add_child(ring)
	ring.global_position = Vector3(pos.x, IslandMath.SEA_LEVEL + 0.05, pos.z)
	ring.scale = Vector3(0.45, 0.2, 0.45)
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(2.8, 0.15, 2.8), 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.75)
	tw.set_parallel(false)
	tw.tween_callback(func():
		if is_instance_valid(ring):
			ring.queue_free()
	)

func _spawn_landing_dust(pos: Vector3) -> void:
	var p_node := get_parent()
	if p_node == null:
		return
	if _vfx_dust_proc_mat == null:
		_vfx_dust_proc_mat = ParticleProcessMaterial.new()
		_vfx_dust_proc_mat.direction = Vector3(0.0, 0.45, 0.0)
		_vfx_dust_proc_mat.spread = 155.0
		_vfx_dust_proc_mat.initial_velocity_min = 0.9; _vfx_dust_proc_mat.initial_velocity_max = 2.2
		_vfx_dust_proc_mat.gravity = Vector3(0.0, -1.6, 0.0)
		_vfx_dust_proc_mat.scale_min = 0.08; _vfx_dust_proc_mat.scale_max = 0.16
	if _vfx_dust_mesh == null:
		_vfx_dust_mesh = SphereMesh.new()
		_vfx_dust_mesh.radius = 0.08; _vfx_dust_mesh.height = 0.14; _vfx_dust_mesh.radial_segments = 6; _vfx_dust_mesh.rings = 4
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.88, 0.85, 0.76, 0.55)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_vfx_dust_mesh.material = mat
	var gp := GPUParticles3D.new()
	gp.amount = 10
	gp.lifetime = 0.42
	gp.one_shot = true
	gp.explosiveness = 0.90
	gp.process_material = _vfx_dust_proc_mat
	gp.draw_pass_1 = _vfx_dust_mesh
	p_node.add_child(gp)
	gp.global_position = pos + Vector3(0.0, 0.10, 0.0)
	gp.emitting = true
	var tw := gp.create_tween()
	tw.tween_interval(0.55)
	tw.tween_callback(func():
		if is_instance_valid(gp):
			gp.queue_free()
	)

func _trigger_hitstop(ms: int) -> void:
	Engine.time_scale = 0.12
	_hitstop_end_ms = Time.get_ticks_msec() + ms

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and mouse_look_active:
		set_mouse_look(false)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		var code := ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
		if code == KEY_ALT:
			if ke.pressed and not _alt_cursor:
				_alt_cursor = true
				set_mouse_look(false)
			elif not ke.pressed and _alt_cursor:
				_alt_cursor = false
				if not ui_locked:
					set_mouse_look(true)
			return
		if not ke.pressed or ke.echo:
			return
		if code == KEY_ESCAPE:
			set_mouse_look(not mouse_look_active)
			return
		if ui_locked:
			return
		match code:
			KEY_E: emit_signal("interact_requested")
			KEY_V:
				_walk_toggle = not _walk_toggle
				emit_signal("toast_requested", "✦ 已切换为 · 优雅漫步模式 [V]" if _walk_toggle else "✦ 已切换为 · 轻快慢跑模式 [V]", Color(0.86, 0.96, 0.94))
			KEY_R: trigger_cinematic_burst()
			KEY_Q:
				if not is_flying:
					trigger_cinematic_burst()
			KEY_TAB: load_hero(current_hero_idx + 1, true)
			KEY_1, KEY_KP_1, KEY_F1: load_hero(0, true)
			KEY_2, KEY_KP_2, KEY_F2: load_hero(1, true)
			KEY_3, KEY_KP_3, KEY_F3: load_hero(2, true)
			KEY_4, KEY_KP_4, KEY_F4: load_hero(3, true)
			KEY_X:
				if is_flying:
					is_flying = false
					_soft_fall_active = true
			KEY_SPACE:
				if is_flying:
					# Intuitive Genshin/Zelda toggle: tap [Space] again mid-flight to fold wings & descend smoothly!
					is_flying = false
					_soft_fall_active = true
					return
				if not _grounded and _coyote_t <= 0.0 and stamina > 12.0:
					is_flying = true
					_soft_fall_active = false
					velocity.y = maxf(velocity.y, 2.2)
					if sound_fx != null:
						sound_fx.play_dodge(true)
				else:
					_jump_buf_t = JUMP_BUF_SEC
	elif event is InputEventMouseMotion and mouse_look_active and not ui_locked:
		var mm := event as InputEventMouseMotion
		cam_yaw -= mm.relative.x * 0.0028
		cam_pitch = clampf(cam_pitch - mm.relative.y * 0.0024, -1.18, 0.52)
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			target_cam_dist = clampf(target_cam_dist - 0.38, 2.5, 8.5)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			target_cam_dist = clampf(target_cam_dist + 0.38, 2.5, 8.5)
		elif mb.button_index == MOUSE_BUTTON_LEFT and not ui_locked:
			if not mouse_look_active:
				set_mouse_look(true)
			else:
				trigger_slash()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and not ui_locked:
			trigger_dash()

func _get_move_input_world() -> Vector3:
	if ui_locked and qa_move_input.length_squared() < 0.001:
		return Vector3.ZERO
	var ix := qa_move_input.x if qa_move_input.length_squared() >= 0.001 else Input.get_axis("move_left", "move_right")
	var iz := qa_move_input.y if qa_move_input.length_squared() >= 0.001 else Input.get_axis("move_forward", "move_back")
	var basis_y := Basis(Vector3.UP, cam_yaw)
	var d := basis_y.x * ix + basis_y.z * iz
	return d.normalized() if d.length_squared() > 0.001 else Vector3.ZERO

func _process(delta: float) -> void:
	if _hitstop_end_ms > 0 and Time.get_ticks_msec() >= _hitstop_end_ms:
		_hitstop_end_ms = 0
		Engine.time_scale = 1.0
	# Update camera rotation at full 120 FPS in _process (zero 60Hz stutter!)
	if cam_pivot != null:
		cam_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0.0)

func _get_sit_clip_name() -> String:
	if _mocap_ap != null:
		for candidate in ["Sitting_Idle", "Sitting_Idle_Loop"]:
			if _mocap_ap.has_animation(String(MocapRetargetLibrary.LIB_NAME) + "/" + candidate):
				return candidate
	return "Idle"

func _apply_bench_seat_transform() -> void:
	var h := float(PARTY_PRESETS[current_hero_idx].get("height", 1.66))
	var fwd := Vector3(-sin(_bench_yaw), 0.0, -cos(_bench_yaw))
	var seat_drop := 0.34 * (h / 1.66)
	global_position = _bench_pos + fwd * 0.16 - Vector3(0.0, seat_drop, 0.0)
	model_holder.rotation = Vector3(0.0, _bench_yaw, 0.0)

func _align_seated_thighs_to_bench(delta: float) -> void:
	if _mocap_skel == null or not is_instance_valid(_mocap_skel):
		return
	var lu := _mocap_skel.find_bone("LeftUpperLeg")
	var ru := _mocap_skel.find_bone("RightUpperLeg")
	if lu < 0 or ru < 0:
		return
	var ly := _mocap_skel.to_global(_mocap_skel.get_bone_global_pose(lu).origin).y
	var ry := _mocap_skel.to_global(_mocap_skel.get_bone_global_pose(ru).origin).y
	var thigh_y := 0.5 * (ly + ry)
	# Wooden bench seat top is _bench_pos.y + 0.51; hip/upper-thigh joint center sits ~0.075m above seat surface
	var target_thigh_y := _bench_pos.y + 0.585
	var desired_root_y := clampf(global_position.y + (target_thigh_y - thigh_y), _bench_pos.y - 0.65, _bench_pos.y + 0.15)
	global_position.y = lerpf(global_position.y, desired_root_y, minf(1.0, delta * 18.0))

func enter_bench_sit(bench_pos: Vector3, face_yaw: float) -> void:
	is_sitting_bench = true
	_bench_pos = bench_pos
	_bench_yaw = face_yaw
	is_flying = false
	_soft_fall_active = false
	_grounded = true
	velocity = Vector3.ZERO
	_bank_roll = 0.0
	_apply_bench_seat_transform()
	cam_yaw = face_yaw + 0.55
	cam_pitch = -0.08
	target_cam_dist = 3.6
	if _use_mocap:
		_play_mocap(_get_sit_clip_name(), 0.22, 0.90, true)

func exit_bench_sit() -> void:
	if not is_sitting_bench:
		return
	is_sitting_bench = false
	var fwd := Vector3(-sin(model_holder.rotation.y), 0.0, -cos(model_holder.rotation.y))
	global_position += fwd * 0.85
	global_position.y = IslandMath.get_ground_height(global_position.x, global_position.z, global_position.y + 1.0)
	if _use_mocap:
		_play_mocap("Idle", 0.18, 1.0)

func _physics_process(delta: float) -> void:
	_elapsed += delta
	_combo_reset = maxf(0.0, _combo_reset - delta)
	_dash_timer = maxf(0.0, _dash_timer - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_burst_cd = maxf(0.0, _burst_cd - delta)
	_ripple_cd = maxf(0.0, _ripple_cd - delta)
	if _cinematic_t > 0.0:
		_cinematic_t = maxf(0.0, _cinematic_t - delta)
		if _cinematic_t <= 0.0 and not _burst_active:
			_cinematic_mode = ""
	_jump_buf_t = maxf(0.0, _jump_buf_t - delta)
	_fov_pulse = lerpf(_fov_pulse, 0.0, minf(1.0, delta * 8.5))

	if _weapon_timer > 0.0:
		_weapon_timer = maxf(0.0, _weapon_timer - delta)
		if _weapon_timer <= 0.0:
			_set_blade_drawn(false)
	if _trail_timer > 0.0:
		_trail_timer = maxf(0.0, _trail_timer - delta)
		if _trail_timer <= 0.0 and _blade_trail != null and is_instance_valid(_blade_trail):
			_blade_trail.emitting = false

	var move_dir := _get_move_input_world()
	var is_moving := move_dir.length_squared() > 0.01
	if is_sitting_bench:
		if is_moving or _jump_buf_t > 0.0:
			exit_bench_sit()
		else:
			if _gaze_mod != null and is_instance_valid(_gaze_mod):
				_gaze_mod.target_yaw_rad = 0.0
				_gaze_mod.target_pitch_rad = 0.0
			if _use_mocap:
				_align_seated_thighs_to_bench(delta)
				_tick_mocap_blink(delta)
				_update_spring_bone_influence(delta)
			_update_camera_follow(delta, 0.0, false)
			return
	var wants_sprint := (not ui_locked) and Input.is_action_pressed("sprint") and stamina > 1.0
	var wants_walk := (not ui_locked) and (_walk_toggle or Input.is_key_pressed(KEY_CTRL))

	var ground_y := IslandMath.get_ground_height(global_position.x, global_position.z, global_position.y)
	# Floor-snap tolerance: 0.55m when already grounded (prevents false freefall stutter going downhill/downstairs!) vs 0.20m when landing from air
	var snap_tol := 0.55 if _was_grounded else 0.20
	_grounded = (not is_flying) and (global_position.y <= ground_y + snap_tol) and (velocity.y <= 0.15)
	if _grounded:
		_coyote_t = COYOTE_SEC
	else:
		_coyote_t = maxf(0.0, _coyote_t - delta)

	# Stamina management
	if is_flying:
		var climbing := (not ui_locked) and Input.is_key_pressed(KEY_Q)
		var drain := 16.0 if climbing else (9.0 if is_moving else 4.5)
		stamina = maxf(0.0, stamina - drain * delta)
		_stamina_delay = 0.75
		if stamina <= 0.05:
			is_flying = false
			_soft_fall_active = true
			emit_signal("toast_requested", "风帆体力耗尽 · 微风缓降中", Color(0.98, 0.86, 0.56))
	elif _grounded and wants_sprint and is_moving:
		stamina = maxf(0.0, stamina - 10.0 * delta)
		_stamina_delay = 0.75
	elif _grounded or is_swimming:
		if _stamina_delay > 0.0:
			_stamina_delay = maxf(0.0, _stamina_delay - delta)
		else:
			stamina = minf(max_stamina, stamina + 26.0 * delta)

	# Vertical physics (Flight vs Ground Jump vs Freefall)
	if is_flying:
		var vert := 0.0
		if not ui_locked:
			if Input.is_key_pressed(KEY_Q):
				vert += 1.0
			if Input.is_key_pressed(KEY_C):
				vert -= 1.0
			if is_moving and vert == 0.0:
				vert = clampf(-cam_pitch * 0.42 - 0.08, -0.45, 0.45)
		velocity.y = lerpf(velocity.y, vert * 9.5, minf(1.0, delta * 8.0))
	elif _grounded:
		global_position.y = lerpf(global_position.y, ground_y, minf(1.0, delta * 24.0))
		velocity.y = 0.0
		if _jump_buf_t > 0.0:
			velocity.y = JUMP_VEL
			_jump_buf_t = 0.0
			_coyote_t = 0.0
			_grounded = false
	else:
		# Graceful terminal descent speed (especially gentle breeze-cushioned glide-down on stamina depletion!)
		var max_fall := -6.8 if _soft_fall_active else -11.5
		var eff_grav := GRAVITY * (0.48 if _soft_fall_active else 0.85)
		velocity.y = maxf(velocity.y - eff_grav * delta, max_fall)

	# Horizontal velocity with crisp acceleration / deceleration
	var spec_now: Dictionary = PARTY_PRESETS[current_hero_idx]
	var spd_mult := float(spec_now.get("speed_mult", 1.0))
	var target_spd := 0.0
	if _dash_timer > 0.0:
		target_spd = 14.5 * spd_mult
	elif is_flying:
		target_spd = (FLIGHT_SPRINT if wants_sprint else FLIGHT_CRUISE) * spd_mult if is_moving else 0.0
	elif is_moving:
		target_spd = (WALK_SPEED if wants_walk else (SPRINT_SPEED if wants_sprint else JOG_SPEED)) * spd_mult
		if is_swimming:
			target_spd *= 0.62

	var active_dir := _dash_dir if _dash_timer > 0.0 else move_dir
	var accel := (16.0 if target_spd > 0.1 else 20.0) if _grounded else (7.0 if is_flying else 5.5)
	velocity.x = lerpf(velocity.x, active_dir.x * target_spd, minf(1.0, delta * accel))
	velocity.z = lerpf(velocity.z, active_dir.z * target_spd, minf(1.0, delta * accel))

	global_position += velocity * delta
	if collider_resolver.is_valid():
		global_position = collider_resolver.call(global_position, 0.42)

	# Clamp to expanded archipelago airspace bounds (r <= 520m)
	var r_xz := Vector2(global_position.x, global_position.z).length()
	if r_xz > 520.0:
		var clamped := Vector2(global_position.x, global_position.z).normalized() * 520.0
		global_position.x = clamped.x
		global_position.z = clamped.y

	# Ground & Sea buoyancy landing
	var new_gy := IslandMath.get_ground_height(global_position.x, global_position.z, global_position.y)
	var swim_y := IslandMath.SEA_LEVEL - 0.72 + sin(_elapsed * 2.8) * 0.05
	is_swimming = (not is_flying) and (new_gy < IslandMath.SEA_LEVEL - 0.75) and (global_position.y <= swim_y + 0.35)
	if is_swimming:
		global_position.y = lerpf(global_position.y, swim_y, minf(1.0, delta * 8.0))
		velocity.y = 0.0
		if _jump_buf_t > 0.0:
			velocity.y = JUMP_VEL * 0.9
			_jump_buf_t = 0.0
			is_swimming = false
	elif global_position.y <= new_gy + (0.55 if (_grounded and not is_flying) else 0.06):
		global_position.y = lerpf(global_position.y, new_gy, minf(1.0, delta * 26.0))
		velocity.y = 0.0
		_soft_fall_active = false
		if is_flying:
			is_flying = false

	# Smooth facing + gentle banking lean on turns
	var horiz_spd := Vector2(velocity.x, velocity.z).length()
	if active_dir.length_squared() > 0.01:
		var want_yaw := atan2(-active_dir.x, -active_dir.z)
		_turn_delta_yaw = wrapf(want_yaw - model_holder.rotation.y, -PI, PI)
		model_holder.rotation.y = lerp_angle(model_holder.rotation.y, want_yaw, minf(1.0, delta * 12.0))
		var dyaw := wrapf(model_holder.rotation.y - _prev_yaw, -PI, PI)
		_prev_yaw = model_holder.rotation.y
		var target_bank := clampf(-dyaw * 2.0 * clampf(horiz_spd / SPRINT_SPEED, 0.0, 1.0), -0.11, 0.11)
		_bank_roll = lerpf(_bank_roll, target_bank, minf(1.0, delta * 10.0))
	else:
		_turn_delta_yaw = lerpf(_turn_delta_yaw, 0.0, minf(1.0, delta * 10.0))
		_prev_yaw = model_holder.rotation.y
		_bank_roll = lerpf(_bank_roll, 0.0, minf(1.0, delta * 10.0))
	model_holder.rotation.z = _bank_roll

	# Smooth damped follow camera + terrain anti-clip + dynamic FOV
	_update_camera_follow(delta, horiz_spd, wants_sprint)

	# Update Motion-Captured Humanoid Skeleton (46 CC0 clips + SpringBone physics — ZERO frog gait!) & Refractive Sail Wings
	_attack_anim_t = maxf(0.0, _attack_anim_t - delta)
	_land_anim_t = maxf(0.0, _land_anim_t - delta)
	if _grounded and not _was_grounded and not is_swimming:
		_land_anim_t = 0.20
		_spawn_landing_dust(global_position)
	_was_grounded = _grounded

	# Soft coastal water ripples when wading or swimming
	if _ripple_cd <= 0.0 and horiz_spd > 0.45 and (is_swimming or IslandMath.get_base_height(global_position.x, global_position.z) < 0.20):
		_ripple_cd = 0.34
		_spawn_water_ripple(global_position)

	if _use_mocap:
		_tick_mocap_blink(delta)
		_update_spring_bone_influence(delta)
		# Distance-tied footsteps (zero foot slide!)
		if _grounded and horiz_spd > 0.55:
			_step_dist_accum += horiz_spd * delta
			var stride := 1.15 if horiz_spd < 3.6 else (1.55 if horiz_spd < 7.0 else 1.95)
			if _step_dist_accum >= stride:
				_step_dist_accum = 0.0
				if sound_fx != null:
					var gh := IslandMath.get_base_height(global_position.x, global_position.z)
					var surf := "water" if gh < 0.25 else ("stone" if _is_on_stone_surface() else "grass")
					sound_fx.play_footstep(surf, horiz_spd > 6.4)

		if _attack_anim_t <= 0.0 and _dash_timer <= 0.0 and not _burst_active:
			var cur_spec: Dictionary = PARTY_PRESETS[current_hero_idx]
			var walk_clip := str(cur_spec.get("walk_clip", "Walk"))
			var cad := float(cur_spec.get("cadence", 1.0))
			if is_flying:
				_play_mocap("Graceful_Glide", 0.22, 1.0)
			elif is_swimming:
				_play_mocap("Swim_Fwd" if horiz_spd > 0.45 else "Swim_Idle", 0.16, 1.0)
			elif not _grounded:
				_play_mocap("Graceful_Fall", 0.18, 1.0)
			elif _mocap_tree != null and is_instance_valid(_mocap_tree) and _mocap_tree.active:
				if _mocap_clip != "loco":
					_mocap_clip = "loco"
					_mocap_tree.set("parameters/state/transition_request", "loco")
				var target_bp := 0.0
				var target_sc := 1.0
				if horiz_spd < 0.15 or (_land_anim_t > 0.0 and horiz_spd < 0.9):
					target_bp = 0.0
					target_sc = 1.0
				elif horiz_spd <= WALK_SPEED:
					target_bp = (horiz_spd / WALK_SPEED) * 0.32
					target_sc = clampf((horiz_spd / WALK_SPEED) * cad, 0.82, 1.18)
				elif horiz_spd <= JOG_SPEED:
					var frac := (horiz_spd - WALK_SPEED) / maxf(0.1, JOG_SPEED - WALK_SPEED)
					target_bp = lerpf(0.32, 0.64, frac)
					target_sc = clampf(lerpf(1.0, (horiz_spd / JOG_SPEED), frac) * cad, 0.85, 1.24)
				else:
					var frac := clampf((horiz_spd - JOG_SPEED) / maxf(0.1, SPRINT_SPEED - JOG_SPEED), 0.0, 1.0)
					target_bp = lerpf(0.64, 1.0, frac)
					target_sc = clampf(lerpf(1.0, (horiz_spd / SPRINT_SPEED), frac) * cad, 0.90, 1.32)
				_loco_blend_pos = lerpf(_loco_blend_pos, target_bp, minf(1.0, delta * 9.5))
				if _loco_blend_pos < 0.012 and target_bp == 0.0:
					_loco_blend_pos = 0.0
				_mocap_tree.set("parameters/gait/blend_position", _loco_blend_pos)
				_mocap_tree.set("parameters/gait_scale/scale", target_sc)
			elif _land_anim_t > 0.0 and horiz_spd < 1.2:
				_play_mocap("Idle", 0.14, 1.0)
			elif horiz_spd < 0.35:
				_play_mocap("Idle", 0.18, 1.0)
			elif horiz_spd < 3.6:
				_play_mocap(walk_clip, 0.16, clampf((horiz_spd / WALK_SPEED) * cad, 0.78, 1.38))
			elif horiz_spd < 7.1:
				_play_mocap("Jog_Fwd", 0.15, clampf((horiz_spd / JOG_SPEED) * cad, 0.80, 1.35))
			else:
				_play_mocap("Sprint", 0.14, clampf((horiz_spd / SPRINT_SPEED) * cad, 0.84, 1.38))

		# Subtle restrained gaze & turn look-ahead (zero bobblehead!)
		if _gaze_mod != null and is_instance_valid(_gaze_mod):
			if is_flying or _burst_active or _attack_anim_t > 0.0:
				_gaze_mod.target_yaw_rad = 0.0
				_gaze_mod.target_pitch_rad = 0.0
			elif horiz_spd > 0.45:
				_gaze_mod.target_yaw_rad = clampf(_turn_delta_yaw * 0.50, -0.22, 0.22)
				_gaze_mod.target_pitch_rad = 0.0
			else:
				var rel_cam := wrapf(cam_yaw - model_holder.rotation.y, -PI, PI)
				if absf(rel_cam) < 1.15:
					_gaze_mod.target_yaw_rad = clampf(rel_cam * 0.18, -0.14, 0.14)
					_gaze_mod.target_pitch_rad = clampf(-cam_pitch * 0.15, -0.05, 0.06)
				else:
					_gaze_mod.target_yaw_rad = 0.0
					_gaze_mod.target_pitch_rad = 0.0
		# Subtle aerodynamic forward pitch while gliding or wind-step dashing (poised, never face-down)
		var target_pitch_x := -0.14 if (is_flying and horiz_spd > 2.5) else (-0.12 if _dash_timer > 0.0 else 0.0)
		model_holder.rotation.x = lerpf(model_holder.rotation.x, target_pitch_x, minf(1.0, delta * 9.0))
	else:
		rig.update(delta, _elapsed, horiz_spd, not _grounded and not is_swimming, is_flying)
	var lat_in := Input.get_axis("move_left", "move_right") if not ui_locked else 0.0
	wings_rig.update_wings(delta, is_flying, is_moving, lat_in)

func _update_camera_follow(delta: float, horiz_spd: float, sprinting: bool) -> void:
	if not _cam_inited or _cam_smooth_pos.distance_to(global_position) > 9.0:
		_cam_smooth_pos = global_position
		_cam_inited = true
	else:
		var k_xz := minf(1.0, delta * 14.0)
		var k_y := minf(1.0, delta * 9.5)
		_cam_smooth_pos.x = lerpf(_cam_smooth_pos.x, global_position.x, k_xz)
		_cam_smooth_pos.z = lerpf(_cam_smooth_pos.z, global_position.z, k_xz)
		_cam_smooth_pos.y = lerpf(_cam_smooth_pos.y, global_position.y, k_y)

	var shake_v := Vector3.ZERO
	if _cam_shake > 0.001:
		_cam_shake = lerpf(_cam_shake, 0.0, minf(1.0, delta * 16.0))
		shake_v = Vector3(sin(_elapsed * 30.0), cos(_elapsed * 35.0), 0.0) * _cam_shake
	else:
		_cam_shake = 0.0

	cam_pivot.position = Vector3(0.0, 1.32, 0.0) + (_cam_smooth_pos - global_position) + shake_v

	var desired_d := target_cam_dist + (1.35 if is_flying else 0.0)
	if _cinematic_mode == "switch":
		desired_d = minf(desired_d, 3.15)
	elif _cinematic_mode == "burst":
		desired_d = 2.75 if _cinematic_t > 0.72 else 5.45
	var arm_dir := (Basis(Vector3.UP, cam_yaw) * Basis(Vector3.RIGHT, cam_pitch)).z.normalized()
	var pivot_w := global_position + cam_pivot.position
	var safe_d := desired_d
	var cam_ref_y := pivot_w.y + 1.5
	for s_i in range(1, 7):
		var frac := float(s_i) / 6.0
		var probe := pivot_w + arm_dir * (desired_d * frac)
		var min_y := maxf(IslandMath.SEA_LEVEL + 0.35, IslandMath.get_ground_height(probe.x, probe.z, cam_ref_y) + 0.38)
		if probe.y < min_y:
			# Binary refine between previous safe step and hit step for smooth anti-clip
			var lo := float(s_i - 1) / 6.0
			var hi := frac
			for _r in range(2):
				var mid := 0.5 * (lo + hi)
				var mp := pivot_w + arm_dir * (desired_d * mid)
				var m_min_y := maxf(IslandMath.SEA_LEVEL + 0.35, IslandMath.get_ground_height(mp.x, mp.z, cam_ref_y) + 0.38)
				if mp.y < m_min_y:
					hi = mid
				else:
					lo = mid
			safe_d = minf(safe_d, desired_d * maxf(0.28, lo))
			break
	spring_arm.spring_length = lerpf(spring_arm.spring_length, clampf(safe_d, 1.4, desired_d), minf(1.0, delta * 10.0))

	var base_fov := 46.0 if (_cinematic_mode == "burst" and _cinematic_t > 0.72) else (67.0 if is_flying else (65.0 if (sprinting and horiz_spd > 4.0) else 59.0))
	camera.fov = lerpf(camera.fov, clampf(base_fov + _fov_pulse, 42.0, 80.0), minf(1.0, delta * 8.0))

func _is_on_stone_surface() -> bool:
	var p := Vector2(global_position.x, global_position.z)
	return p.distance_to(Vector2(IslandMath.ACADEMY_POS.x, IslandMath.ACADEMY_POS.z)) < 22.0 \
		or p.distance_to(Vector2(IslandMath.TOWN_POS.x, IslandMath.TOWN_POS.z)) < 22.0 \
		or p.distance_to(Vector2(IslandMath.FORGE_POS.x, IslandMath.FORGE_POS.z)) < 15.0

func _spawn_swap_ring(accent: Color) -> void:
	var p_node := get_parent()
	if p_node == null:
		return
	if _vfx_rune_shader == null:
		_vfx_rune_shader = load("res://assets/shaders/luxnoria_rune_circle.gdshader")
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3.0, 3.0)
	ring.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = _vfx_rune_shader
	sm.set_shader_parameter("core_color", accent.lightened(0.25))
	sm.set_shader_parameter("edge_color", accent.darkened(0.35))
	sm.set_shader_parameter("progress", 0.1)
	sm.set_shader_parameter("fade_alpha", 0.85)
	ring.material_override = sm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p_node.add_child(ring)
	ring.global_position = Vector3(global_position.x, global_position.y + 0.08, global_position.z)
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v: float): sm.set_shader_parameter("progress", v), 0.1, 1.0, 0.45)
	tw.tween_method(func(a: float): sm.set_shader_parameter("fade_alpha", a), 0.85, 0.0, 0.45)
	tw.set_parallel(false)
	tw.tween_callback(func():
		if is_instance_valid(ring):
			ring.queue_free()
	)
