class_name WindWingsRig
extends Node3D

## Preserved & Polished 3-Segment M-Shaped Luminous Wind-Spirit Wings ("风灵光翼")
## - Articulated golden M/S-curve wing bone (R = 2.2m rear embrace)
## - 3 layered cambered feather decks (Coverts / Secondary / Primary Pinions)
## - Dual-pass wind_wings_base (blend_mix) + wind_wings (blend_add) feathery tip dissolve

var left_pivot: Node3D = null
var right_pivot: Node3D = null
var _shader_mats: Array[ShaderMaterial] = []
var _open_weight: float = 0.0
var _elapsed: float = 0.0

func _ready() -> void:
	position = Vector3(0.0, 1.24, 0.14)
	_build_wings()
	visible = false
	scale = Vector3.ONE * 0.05

func set_palette(root_col: Color, mid_col: Color, tip_col: Color) -> void:
	for sm in _shader_mats:
		if sm != null:
			sm.set_shader_parameter("root_color", root_col)
			sm.set_shader_parameter("mid_color", mid_col)
			sm.set_shader_parameter("tip_color", tip_col)

func update_wings(delta: float, is_flying: bool, is_moving: bool, bank_input: float) -> void:
	_elapsed += delta
	var target_w := 1.0 if is_flying else 0.0
	_open_weight = lerpf(_open_weight, target_w, minf(1.0, delta * (11.0 if is_flying else 14.0)))
	visible = _open_weight > 0.02
	if not visible:
		return

	scale = Vector3.ONE * lerpf(0.20, 1.0, _open_weight)
	var flap_amp := 0.20 if is_moving else 0.13
	var flap_freq := 4.2 if is_moving else 2.5
	var flap_y := sin(_elapsed * flap_freq) * flap_amp
	var flap_z := cos(_elapsed * flap_freq) * (flap_amp * 0.62)
	var sweep_back := deg_to_rad(16.0 if is_moving else 9.0)
	var bank := clampf(bank_input * 0.18, -0.18, 0.18)

	if left_pivot != null:
		left_pivot.rotation.y = sweep_back + flap_y
		left_pivot.rotation.z = bank + flap_z
	if right_pivot != null:
		right_pivot.rotation.y = -sweep_back - flap_y
		right_pivot.rotation.z = bank - flap_z

func _eval_wing_bone(side: float, s: float) -> Vector3:
	var t := clampf(s, 0.0, 1.0)
	var x_mag := 0.0
	var y_val := 0.0
	if t <= 0.36:
		var u := t / 0.36
		var su := u * u * (3.0 - 2.0 * u)
		x_mag = lerpf(0.0, 0.64, u)
		y_val = lerpf(0.0, 0.58, pow(su, 0.85))
	elif t <= 0.74:
		var u := (t - 0.36) / 0.38
		var su := u * u * (3.0 - 2.0 * u)
		x_mag = lerpf(0.64, 1.42, u)
		y_val = lerpf(0.58, 0.43, su) + sin(u * PI) * 0.06
	else:
		var u := (t - 0.74) / 0.26
		var su := u * u * (3.0 - 2.0 * u)
		x_mag = lerpf(1.42, 1.92, u)
		y_val = lerpf(0.43, 0.60, su)
	var r_arc := 2.2
	var cx := minf(x_mag, r_arc - 0.14)
	var z_val := r_arc - sqrt(maxf(0.02, r_arc * r_arc - cx * cx))
	return Vector3(side * x_mag, y_val, z_val)

func _build_wing_bone_mesh(side: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 18
	var rad_segs := 8
	var rings: Array[Array] = []
	for i in range(segs + 1):
		var s := float(i) / float(segs)
		var c := _eval_wing_bone(side, s)
		var c_next := _eval_wing_bone(side, minf(1.0, s + 0.03))
		var tang := (c_next - c).normalized()
		if tang.length_squared() < 0.001:
			tang = Vector3(side, 0.1, 0.2).normalized()
		var up_v := tang.cross(Vector3.BACK)
		if up_v.length_squared() < 0.001:
			up_v = Vector3.UP
		up_v = up_v.normalized()
		var fwd_v := up_v.cross(tang).normalized()
		var elbow_swell := exp(-pow((s - 0.36) * 7.5, 2.0)) * 0.018
		var wrist_swell := exp(-pow((s - 0.74) * 8.0, 2.0)) * 0.010
		var r := lerpf(0.056, 0.013, pow(s, 0.78)) + elbow_swell + wrist_swell
		var ring: Array[Vector3] = []
		for j in range(rad_segs + 1):
			var a := (float(j) / float(rad_segs)) * TAU
			ring.append(c + (up_v * cos(a) * r * 1.15) + (fwd_v * sin(a) * r * 0.78))
		rings.append(ring)

	for i in range(segs):
		for j in range(rad_segs):
			var p00: Vector3 = rings[i][j]
			var p10: Vector3 = rings[i][j + 1]
			var p01: Vector3 = rings[i + 1][j]
			var p11: Vector3 = rings[i + 1][j + 1]
			st.set_uv(Vector2(float(j) / float(rad_segs), float(i) / float(segs))); st.add_vertex(p00)
			st.set_uv(Vector2(float(j + 1) / float(rad_segs), float(i) / float(segs))); st.add_vertex(p10)
			st.set_uv(Vector2(float(j) / float(rad_segs), float(i + 1) / float(segs))); st.add_vertex(p01)
			st.set_uv(Vector2(float(j + 1) / float(rad_segs), float(i) / float(segs))); st.add_vertex(p10)
			st.set_uv(Vector2(float(j + 1) / float(rad_segs), float(i + 1) / float(segs))); st.add_vertex(p11)
			st.set_uv(Vector2(float(j) / float(rad_segs), float(i + 1) / float(segs))); st.add_vertex(p01)

	var elbow_p := _eval_wing_bone(side, 0.36)
	for sp_i in range(2):
		var sp_m := CylinderMesh.new()
		sp_m.top_radius = 0.005; sp_m.bottom_radius = 0.026 - float(sp_i) * 0.006
		sp_m.height = 0.30 - float(sp_i) * 0.08; sp_m.radial_segments = 6
		var sp_basis := Basis.from_euler(Vector3(-0.22, side * -0.25, side * (-0.42 - float(sp_i) * 0.24)))
		var sp_pos := elbow_p + Vector3(side * (0.04 + float(sp_i) * 0.08), 0.14 - float(sp_i) * 0.03, 0.02)
		st.append_from(sp_m, 0, Transform3D(sp_basis, sp_pos))

	st.generate_normals()
	return st.commit()

func _append_curved_3d_feather(
	st: SurfaceTool,
	root_pos: Vector3,
	dir: Vector3,
	f_len: float,
	f_w: float,
	tip_curl_y: float,
	cup_z: float,
	feather_index: float,
	max_len_ref: float,
	side: float
) -> void:
	var segs := 8
	var fwd := dir.normalized()
	var back_hint := Vector3(side * -0.18, 0.0, 1.0).normalized()
	var across := fwd.cross(back_hint)
	if across.length_squared() < 0.001:
		across = Vector3.UP
	across = across.normalized()
	var blade_n := across.cross(fwd).normalized()
	if blade_n.z < 0.0:
		blade_n = -blade_n

	var vcol := Color(clampf(feather_index / 24.0, 0.0, 1.0), clampf(f_len / max_len_ref, 0.25, 1.0), 0.5 + side * 0.5, 1.0)
	var rows: Array[Array] = []
	for i in range(segs + 1):
		var v := float(i) / float(segs)
		var spine := root_pos + fwd * (v * f_len) + blade_n * (pow(v, 1.65) * cup_z) + Vector3.UP * (pow(v, 2.2) * tip_curl_y)
		var w_half := f_w * 0.5
		var camber := sin(v * PI) * 0.028 * (f_w / 0.28)
		rows.append([spine - across * w_half, spine + blade_n * camber, spine + across * w_half])

	for i in range(segs):
		var v0 := float(i) / float(segs)
		var v1 := float(i + 1) / float(segs)
		var r0: Array = rows[i]
		var r1: Array = rows[i + 1]
		st.set_color(vcol); st.set_uv(Vector2(0.0, v0)); st.add_vertex(r0[0])
		st.set_color(vcol); st.set_uv(Vector2(0.5, v0)); st.add_vertex(r0[1])
		st.set_color(vcol); st.set_uv(Vector2(0.0, v1)); st.add_vertex(r1[0])
		st.set_color(vcol); st.set_uv(Vector2(0.5, v0)); st.add_vertex(r0[1])
		st.set_color(vcol); st.set_uv(Vector2(0.5, v1)); st.add_vertex(r1[1])
		st.set_color(vcol); st.set_uv(Vector2(0.0, v1)); st.add_vertex(r1[0])
		st.set_color(vcol); st.set_uv(Vector2(0.5, v0)); st.add_vertex(r0[1])
		st.set_color(vcol); st.set_uv(Vector2(1.0, v0)); st.add_vertex(r0[2])
		st.set_color(vcol); st.set_uv(Vector2(0.5, v1)); st.add_vertex(r1[1])
		st.set_color(vcol); st.set_uv(Vector2(1.0, v0)); st.add_vertex(r0[2])
		st.set_color(vcol); st.set_uv(Vector2(1.0, v1)); st.add_vertex(r1[2])
		st.set_color(vcol); st.set_uv(Vector2(0.5, v1)); st.add_vertex(r1[1])

func _make_wing_layer_material(
	noise_tex: ImageTexture,
	base_root: Color, base_mid: Color, base_tip: Color,
	add_root: Color, add_mid: Color, add_tip: Color,
	base_alpha: float, add_alpha: float, add_energy: float
) -> ShaderMaterial:
	var base_mat := ShaderMaterial.new()
	base_mat.shader = load("res://assets/shaders/wind_wings_base.gdshader")
	base_mat.set_shader_parameter("noise_tex", noise_tex)
	base_mat.set_shader_parameter("root_color", base_root)
	base_mat.set_shader_parameter("mid_color", base_mid)
	base_mat.set_shader_parameter("tip_color", base_tip)
	base_mat.set_shader_parameter("wing_alpha", base_alpha)
	base_mat.set_shader_parameter("flap_wave_amp", 1.0)

	var add_mat := ShaderMaterial.new()
	add_mat.shader = load("res://assets/shaders/wind_wings.gdshader")
	add_mat.set_shader_parameter("noise_tex", noise_tex)
	add_mat.set_shader_parameter("root_color", add_root)
	add_mat.set_shader_parameter("mid_color", add_mid)
	add_mat.set_shader_parameter("tip_color", add_tip)
	add_mat.set_shader_parameter("wing_alpha", add_alpha)
	add_mat.set_shader_parameter("energy", add_energy)
	add_mat.set_shader_parameter("flap_wave_amp", 1.0)

	base_mat.next_pass = add_mat
	_shader_mats.append(base_mat)
	_shader_mats.append(add_mat)
	return base_mat

func _build_wings() -> void:
	_shader_mats.clear()
	var fnl := FastNoiseLite.new()
	fnl.seed = 2026
	fnl.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fnl.frequency = 0.036
	fnl.fractal_type = FastNoiseLite.FRACTAL_FBM
	fnl.fractal_octaves = 4
	var wing_noise := ImageTexture.create_from_image(fnl.get_seamless_image(256, 256, false, false))

	# Sunlit Sea-Salt Refractive Prism Sail Wings (translucent azure-mint glass + moonlight white + subtle anchor gold)
	var covert_mat := _make_wing_layer_material(
		wing_noise,
		Color(0.28, 0.58, 0.76), Color(0.68, 0.88, 0.94), Color(0.96, 0.88, 0.64),
		Color(0.36, 0.72, 0.88), Color(0.76, 0.94, 0.98), Color(0.98, 0.90, 0.66),
		0.56, 0.44, 0.52
	)
	var secondary_mat := _make_wing_layer_material(
		wing_noise,
		Color(0.22, 0.56, 0.74), Color(0.58, 0.88, 0.90), Color(0.96, 0.90, 0.66),
		Color(0.28, 0.74, 0.90), Color(0.68, 0.96, 0.96), Color(0.98, 0.92, 0.68),
		0.52, 0.48, 0.56
	)
	var primary_mat := _make_wing_layer_material(
		wing_noise,
		Color(0.18, 0.46, 0.72), Color(0.52, 0.84, 0.90), Color(0.98, 0.92, 0.70),
		Color(0.24, 0.66, 0.92), Color(0.64, 0.94, 0.98), Color(1.0, 0.94, 0.72),
		0.48, 0.54, 0.62
	)

	var gold_bone_mat := StandardMaterial3D.new()
	gold_bone_mat.albedo_color = Color(0.84, 0.74, 0.48)
	gold_bone_mat.metallic = 0.78
	gold_bone_mat.roughness = 0.28
	gold_bone_mat.emission_enabled = true
	gold_bone_mat.emission = Color(0.92, 0.82, 0.54)
	gold_bone_mat.emission_energy_multiplier = 0.36

	var clasp := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.095; cm.height = 0.24
	clasp.mesh = cm
	clasp.material_override = gold_bone_mat
	add_child(clasp)

	for side: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side * 0.11, 0.04, 0.04)
		add_child(pivot)
		if side < 0.0:
			left_pivot = pivot
		else:
			right_pivot = pivot

		var bone_mi := MeshInstance3D.new()
		bone_mi.mesh = _build_wing_bone_mesh(side)
		bone_mi.material_override = gold_bone_mat
		bone_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(bone_mi)

		var pri_st := SurfaceTool.new()
		pri_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for f_i in range(10):
			var t := float(f_i) / 9.0
			var anchor := _eval_wing_bone(side, lerpf(0.46, 1.00, t)) + Vector3(0.0, -0.02, 0.055)
			var ang := lerpf(-1.08, 0.16, pow(t, 0.92))
			var dir := Vector3(side * cos(ang), sin(ang), lerpf(0.18, 0.34, t)).normalized()
			_append_curved_3d_feather(pri_st, anchor, dir, lerpf(0.98, 1.80, pow(t, 0.82)), lerpf(0.30, 0.23, t), lerpf(0.05, 0.32, pow(t, 1.2)), lerpf(0.20, 0.36, t), 12.0 + float(f_i), 1.80, side)
		pri_st.generate_normals()
		var pri_mi := MeshInstance3D.new()
		pri_mi.mesh = pri_st.commit()
		pri_mi.material_override = primary_mat
		pri_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(pri_mi)

		var sec_st := SurfaceTool.new()
		sec_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for s_i in range(12):
			var t := float(s_i) / 11.0
			var anchor := _eval_wing_bone(side, lerpf(0.12, 0.78, t)) + Vector3(0.0, -0.01, 0.015)
			var ang := lerpf(-1.58, -0.78, t)
			var dir := Vector3(side * cos(ang), sin(ang), lerpf(0.14, 0.26, t)).normalized()
			_append_curved_3d_feather(sec_st, anchor, dir, lerpf(0.64, 1.18, sin(t * PI * 0.72 + 0.22)), lerpf(0.26, 0.33, sin(t * PI)), -0.15, 0.20, 4.0 + float(s_i) * 0.9, 1.80, side)
		sec_st.generate_normals()
		var sec_mi := MeshInstance3D.new()
		sec_mi.mesh = sec_st.commit()
		sec_mi.material_override = secondary_mat
		sec_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(sec_mi)

		var cov_st := SurfaceTool.new()
		cov_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for c_i in range(14):
			var t := float(c_i) / 13.0
			var anchor := _eval_wing_bone(side, lerpf(0.04, 0.68, t)) + Vector3(0.0, 0.02, -0.025)
			var ang := lerpf(-1.46, -0.66, t)
			var dir := Vector3(side * cos(ang), sin(ang), lerpf(0.10, 0.20, t)).normalized()
			_append_curved_3d_feather(cov_st, anchor, dir, lerpf(0.28, 0.50, sin(t * PI * 0.85 + 0.14)), 0.22, -0.07, 0.11, float(c_i) * 0.65, 1.80, side)
		cov_st.generate_normals()
		var cov_mi := MeshInstance3D.new()
		cov_mi.mesh = cov_st.commit()
		cov_mi.material_override = covert_mat
		cov_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(cov_mi)

	for p_i in range(2):
		var motes := GPUParticles3D.new()
		motes.amount = 14
		motes.lifetime = 1.15
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(1.6, 0.42, 0.32)
		pm.direction = Vector3(0.0, -0.30, 1.0)
		pm.spread = 26.0
		pm.initial_velocity_min = 0.6
		pm.initial_velocity_max = 1.5
		pm.gravity = Vector3(0.0, -0.28, 0.0)
		pm.scale_min = 0.035
		pm.scale_max = 0.075
		motes.process_material = pm
		var sp := SphereMesh.new()
		sp.radius = 0.055; sp.height = 0.11; sp.radial_segments = 6; sp.rings = 4
		var smat := StandardMaterial3D.new()
		var c := Color(1.0, 0.88, 0.42) if p_i == 0 else Color(0.32, 0.94, 1.0)
		smat.albedo_color = c
		smat.emission_enabled = true
		smat.emission = c
		smat.emission_energy_multiplier = 1.45
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sp.material = smat
		motes.draw_pass_1 = sp
		add_child(motes)
