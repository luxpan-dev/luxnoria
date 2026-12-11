class_name QuadrupedAnimator
extends RefCounted

## 四足 / 两足野兽程序化步态（P2）。
## 当 GLB 没有可用动画片段时接管：按 Walk / Trot / Gallop 三种步态驱动腿骨，
## 并给尾巴、头部加陪随摆动。骨骼命名走模糊匹配，覆盖 Quaternius 风格
## （FrontUpperLeg.L / BackLowerLeg.R）与 Trex 风格（FrontUpLeg.L / BackLowLeg.R）。
##
## 用法：
##   var q := QuadrupedAnimator.new()
##   q.bind(inst)
##   q.update(delta, speed_ratio, elapsed, "walk")

const LP = preload("res://entities/player/locomotion_profile.gd")

var skeleton: Skeleton3D = null
var bones: Dictionary = {}
var rest_rots: Dictionary = {}
var phase: float = 0.0
var profile: Dictionary = {}
var leg_count: int = 0

const PATTERNS := {
	"fl_upper": ["frontupperleg_l", "frontupleg_l", "frontleg_l", "foreleg_l", "frontupperlegl", "frontuplegl"],
	"fl_lower": ["frontlowerleg_l", "frontlowleg_l", "frontlowerlegl", "frontlowlegl"],
	"fr_upper": ["frontupperleg_r", "frontupleg_r", "frontleg_r", "foreleg_r", "frontupperlegr", "frontuplegr"],
	"fr_lower": ["frontlowerleg_r", "frontlowleg_r", "frontlowerlegr", "frontlowlegr"],
	"rl_upper": ["backupperleg_l", "backupleg_l", "backleg_l", "hindupperleg_l", "backupperlegl", "backuplegl"],
	"rl_lower": ["backlowerleg_l", "backlowleg_l", "backlowerlegl", "backlowlegl"],
	"rr_upper": ["backupperleg_r", "backupleg_r", "backleg_r", "hindupperleg_r", "backupperlegr", "backuplegr"],
	"rr_lower": ["backlowerleg_r", "backlowleg_r", "backlowerlegr", "backlowlegr"],
	"tail1": ["tail1"], "tail2": ["tail2"], "tail3": ["tail3"],
	"head": ["head"], "neck": ["neck1", "neck", "neck2"],
}

const LEGS := ["fl", "fr", "rl", "rr"]

func bind(root: Node, profile_key: String = "beast_quad") -> void:
	profile = LP.get_profile(profile_key)
	skeleton = _find_skel(root)
	bones.clear()
	rest_rots.clear()
	leg_count = 0
	phase = 0.0
	if skeleton == null:
		return
	for i in range(skeleton.get_bone_count()):
		var raw := String(skeleton.get_bone_name(i)).to_lower()
		var norm := raw.replace(" ", "").replace(".", "_").replace("-", "_")
		for key in PATTERNS:
			if bones.has(key):
				continue
			for pat in PATTERNS[key]:
				if norm == pat or norm.ends_with(pat):
					bones[key] = i
					rest_rots[key] = skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
					break
	for leg in LEGS:
		if bones.has(leg + "_upper") and bones.has(leg + "_lower"):
			leg_count += 1

func is_effective() -> bool:
	return skeleton != null and leg_count >= 2

func set_profile_key(key: String) -> void:
	profile = LP.get_profile(key)

func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var found := _find_skel(c)
		if found != null:
			return found
	return null

func _set_bone_angle(key: String, axis: Vector3, angle: float) -> void:
	if not bones.has(key):
		return
	var idx: int = bones[key]
	var base: Quaternion = rest_rots[key]
	skeleton.set_bone_pose_rotation(idx, (base * Quaternion(axis, angle)).normalized())

func _offsets_for(mode: String) -> Array[float]:
	match mode:
		"trot":
			return [0.0, PI, PI, 0.0]
		"gallop":
			return [0.0, 0.42, 0.72, 1.12]
		"fly":
			return [0.35, -0.35, 0.35, -0.35]
		_:
			return [0.0, PI * 0.5, PI, PI * 1.5]

func update(delta: float, speed_ratio: float, elapsed: float, mode: String = "") -> void:
	if not is_effective():
		return
	var use_mode := mode
	if use_mode.is_empty():
		use_mode = "walk" if speed_ratio < 0.35 else ("trot" if speed_ratio < 0.75 else "gallop")
	var rate := lerpf(4.0, 10.0, clampf(speed_ratio, 0.0, 1.5)) * float(profile.get("rate_mul", 1.0))
	phase += delta * rate
	var amps := {"walk": 0.34, "trot": 0.52, "gallop": 0.78, "fly": 0.30}
	var knee_amps := {"walk": 0.42, "trot": 0.62, "gallop": 0.86, "fly": 0.22}
	var upper_amp: float = float(amps.get(use_mode, 0.34))
	var knee_amp: float = float(knee_amps.get(use_mode, 0.42))
	var offs := _offsets_for(use_mode)

	for i in range(LEGS.size()):
		var leg: String = LEGS[i]
		var ph := phase + offs[i]
		var swing := sin(ph)
		var lift := maxf(0.0, cos(ph))
		# 局部 X 轴为俯仰：GLTF/Quaternius 风格骨骼通用
		_set_bone_angle(leg + "_upper", Vector3(1, 0, 0), swing * upper_amp)
		_set_bone_angle(leg + "_lower", Vector3(1, 0, 0), lift * knee_amp)

	# 尾巴与头部陪随
	var tail_wag := sin(elapsed * 2.4 + phase * 0.25) * 0.13 * float(profile.get("cloth_sway", 0.10))
	for i in range(1, 4):
		_set_bone_angle("tail" + str(i), Vector3(0, 1, 0), tail_wag * (1.0 + float(i) * 0.25))
	_set_bone_angle("head", Vector3(1, 0, 0), sin(elapsed * 1.3) * 0.045)
