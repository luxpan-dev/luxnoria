class_name HeroGazeModifier
extends SkeletonModifier3D

## Lightweight restrained head/neck look-ahead & gaze SkeletonModifier3D.
## Runs after AnimationTree and before VRMSpringBoneSimulation so hair reacts smoothly to turns!

var target_yaw_rad: float = 0.0
var target_pitch_rad: float = 0.0
var _cur_yaw: float = 0.0
var _cur_pitch: float = 0.0
var _neck_idx: int = -1
var _head_idx: int = -1
var _neck_grest: Quaternion = Quaternion.IDENTITY
var _head_grest: Quaternion = Quaternion.IDENTITY
var _left_axis: Vector3 = Vector3.RIGHT
var _inited: bool = false

func _init_bones(skel: Skeleton3D) -> void:
	_inited = true
	_neck_idx = skel.find_bone("Neck")
	_head_idx = skel.find_bone("Head")
	if _neck_idx >= 0:
		_neck_grest = skel.get_bone_global_rest(_neck_idx).basis.get_rotation_quaternion()
	if _head_idx >= 0:
		_head_grest = skel.get_bone_global_rest(_head_idx).basis.get_rotation_quaternion()
	var dli := skel.find_bone("LeftUpperArm")
	var dri := skel.find_bone("RightUpperArm")
	var fwd_sign := 1.0
	if dli >= 0 and dri >= 0:
		fwd_sign = 1.0 if (skel.get_bone_global_rest(dli).origin.x - skel.get_bone_global_rest(dri).origin.x) > 0.0 else -1.0
	_left_axis = Vector3.UP.cross(Vector3(0.0, 0.0, fwd_sign)).normalized()

func _process_modification() -> void:
	var skel := get_skeleton()
	if skel == null:
		return
	if not _inited:
		_init_bones(skel)
	var step := minf(1.0, get_process_delta_time() * 7.5)
	_cur_yaw = lerpf(_cur_yaw, clampf(target_yaw_rad, -0.24, 0.24), step)
	_cur_pitch = lerpf(_cur_pitch, clampf(target_pitch_rad, -0.10, 0.10), step)
	if absf(_cur_yaw) < 0.001 and absf(_cur_pitch) < 0.001:
		return
	if _neck_idx >= 0:
		var qw_n := (Quaternion(Vector3.UP, _cur_yaw * 0.35) * Quaternion(_left_axis, _cur_pitch * 0.35)).normalized()
		var qd_n := _neck_grest.inverse() * qw_n * _neck_grest
		skel.set_bone_pose_rotation(_neck_idx, (skel.get_bone_pose_rotation(_neck_idx) * qd_n).normalized())
	if _head_idx >= 0:
		var qw_h := (Quaternion(Vector3.UP, _cur_yaw * 0.65) * Quaternion(_left_axis, _cur_pitch * 0.65)).normalized()
		var qd_h := _head_grest.inverse() * qw_h * _head_grest
		skel.set_bone_pose_rotation(_head_idx, (skel.get_bone_pose_rotation(_head_idx) * qd_h).normalized())
