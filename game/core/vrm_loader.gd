class_name VRMLoader
extends RefCounted

static var _char_shader: Shader = null
static var _outline_shader: Shader = null
static var _cache: Dictionary = {}
static var _cache_order: Array[String] = []
static var _cache_hits: int = 0
static var _cache_misses: int = 0
static var _cleanup_hooked: bool = false

const MAX_CACHE_ENTRIES := 12

static func clear_cache() -> void:
	_char_shader = null
	_outline_shader = null
	_cache.clear()
	_cache_order.clear()
	_cleanup_hooked = false

static func get_cache_stats() -> Dictionary:
	return {
		"entries": _cache.size(),
		"max": MAX_CACHE_ENTRIES,
		"hits": _cache_hits,
		"misses": _cache_misses,
	}

static func _ensure_exit_cleanup() -> void:
	if _cleanup_hooked:
		return
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var root := (ml as SceneTree).root
		if root != null and not root.tree_exiting.is_connected(VRMLoader.clear_cache):
			root.tree_exiting.connect(VRMLoader.clear_cache, Object.CONNECT_ONE_SHOT)
			_cleanup_hooked = true

static func _ensure_shaders() -> void:
	if _char_shader == null:
		_char_shader = load("res://assets/shaders/luxnoria_character.gdshader")
	if _outline_shader == null:
		_outline_shader = load("res://assets/shaders/luxnoria_outline.gdshader")

static func _join_path_safe(root: String, suffix: String) -> String:
	var clean_suffix := suffix.trim_prefix("/")
	if root.begins_with("res://") or root.begins_with("user://"):
		var scheme := root.substr(0, 6)
		var tail := root.substr(6).path_join(clean_suffix).simplify_path().trim_prefix("/")
		return scheme + tail
	return root.path_join(clean_suffix).simplify_path()

## Resolves an asset path inside assets/models/ (works in editor, standalone & exported PCK!)
static func resolve_shared_model_path(rel_path: String) -> String:
	var proj_dir := ProjectSettings.globalize_path("res://")
	# Support both legacy "beasts/" -> "glb/" and flattened "vrm/school/" -> "vrm/" layouts.
	var suffixes: Array[String] = [rel_path]
	if rel_path.begins_with("beasts/"):
		suffixes.append("glb/" + rel_path.substr("beasts/".length()))
	if rel_path.begins_with("vrm/school/"):
		suffixes.append("vrm/" + rel_path.substr("vrm/school/".length()))
	elif rel_path.begins_with("vrm/"):
		suffixes.append("vrm/school/" + rel_path.substr("vrm/".length()))
	var roots: Array[String] = [
		"res://assets/models",
		proj_dir.path_join("assets/models"),
		proj_dir.path_join("../assets/models"),
		OS.get_executable_path().get_base_dir().path_join("../../../game/assets/models"),
		"res://models",
		proj_dir.path_join("models"),
	]
	for root in roots:
		for suffix in suffixes:
			var p := _join_path_safe(root, suffix)
			if FileAccess.file_exists(p):
				return p
	return ""

static func _set_owner_recursive(node: Node, owner_node: Node) -> void:
	for c in node.get_children():
		c.owner = owner_node
		_set_owner_recursive(c, owner_node)

static func _touch_lru(key: String) -> void:
	var idx := _cache_order.find(key)
	if idx >= 0:
		_cache_order.remove_at(idx)
	_cache_order.append(key)

static func _store_cache(key: String, wrapper: Node3D) -> void:
	_ensure_exit_cleanup()
	_set_owner_recursive(wrapper, wrapper)
	var packed := PackedScene.new()
	var perr := packed.pack(wrapper)
	if perr != OK:
		return
	while _cache_order.size() >= MAX_CACHE_ENTRIES:
		var evict_key: String = _cache_order.pop_front()
		_cache.erase(evict_key)
	_cache[key] = packed
	_touch_lru(key)

## Loads a .vrm or .glb/.gltf model at runtime using Godot 4's native C++ GLTFDocument parser,
## caches normalized PackedScene templates (LRU) to eliminate hero-swap frame spikes,
## uses buffer loading for PCK export compatibility, normalizes height to `target_height`
## with feet at y = 0, and optionally upgrades materials to Luxnoria Cel-Shader + Outline.
static func load_model_instance(
	rel_path: String,
	target_height: float = 1.78,
	apply_cel_toon: bool = true,
	cast_shadow: bool = true
) -> Node3D:
	var cache_key := "%s|%.3f|%d|%d" % [
		rel_path, target_height,
		1 if apply_cel_toon else 0,
		1 if cast_shadow else 0,
	]
	if _cache.has(cache_key):
		var cached_scene := _cache[cache_key] as PackedScene
		if cached_scene != null:
			var inst := cached_scene.instantiate() as Node3D
			if inst != null:
				_cache_hits += 1
				_touch_lru(cache_key)
				return inst

	var resolved_path := resolve_shared_model_path(rel_path)
	if resolved_path.is_empty():
		push_warning("[VRMLoader] Asset not found: " + rel_path)
		return null

	_cache_misses += 1
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var lower_path := resolved_path.to_lower()
	var base_dir := resolved_path.get_base_dir()
	var err := ERR_CANT_OPEN
	var is_vrm1 := false
	var vrm_bone_map: Dictionary = {}

	# Binary self-contained .vrm / .glb load via FileAccess buffer -> 100% compatible with exported PCK!
	if lower_path.ends_with(".vrm") or lower_path.ends_with(".glb"):
		var raw_bytes := FileAccess.get_file_as_bytes(resolved_path)
		if raw_bytes.is_empty():
			push_warning("[VRMLoader] Empty or unreadable buffer: %s" % resolved_path)
			return null
		if lower_path.ends_with(".vrm"):
			var vrm_meta := _parse_vrm_header_meta(raw_bytes)
			is_vrm1 = bool(vrm_meta.get("is_vrm1", false))
			vrm_bone_map = vrm_meta.get("humanoid_bones", {})
		err = doc.append_from_buffer(raw_bytes, base_dir, state)
	else:
		# Text .gltf may reference external .bin/textures; prefer globalized path when outside PCK
		var fs_path := ProjectSettings.globalize_path(resolved_path) if resolved_path.begins_with("res://") else resolved_path
		if FileAccess.file_exists(fs_path):
			err = doc.append_from_file(fs_path, state, 0, fs_path.get_base_dir())
		if err != OK:
			var raw_bytes := FileAccess.get_file_as_bytes(resolved_path)
			if not raw_bytes.is_empty():
				err = doc.append_from_buffer(raw_bytes, base_dir, state)

	if err != OK:
		push_warning("[VRMLoader] Failed to parse GLTF/VRM (%d): %s" % [err, resolved_path])
		return null

	var scene_root: Node = doc.generate_scene(state)
	if scene_root == null or not (scene_root is Node3D):
		return null

	var model := scene_root as Node3D
	var wrapper := Node3D.new()
	wrapper.name = rel_path.get_file().get_basename()
	wrapper.add_child(model)

	# Apply Luxnoria Ghibli Cel-Shading + Outline pass onto character meshes, or smooth-normal PBR for wildlife!
	if apply_cel_toon:
		_ensure_shaders()
		_downscale_pbr_textures_recursive(model, 512)
		_upgrade_materials_recursive(model, cast_shadow)
	else:
		_downscale_pbr_textures_recursive(model, 512)
		_configure_pbr_shadows_recursive(model, cast_shadow)
		if rel_path.begins_with("beasts/"):
			_smooth_mesh_normals_recursive(model)

	# Compute exact visual bounds so character soles sit FLUSH at y = 0.0 (ZERO floating in mid-air!)
	var bounds := _compute_bounds(model, Transform3D.IDENTITY)
	if bounds.size.y > 0.01:
		var s := target_height / bounds.size.y
		model.scale = Vector3.ONE * s
		var center_xz := Vector2(bounds.position.x + bounds.size.x * 0.5, bounds.position.z + bounds.size.z * 0.5)
		var ground_y_off := -bounds.position.y * s + 0.005
		if is_vrm1:
			model.rotation.y = PI
			model.position = Vector3(center_xz.x * s, ground_y_off, center_xz.y * s)
		else:
			model.position = Vector3(-center_xz.x * s, ground_y_off, -center_xz.y * s)

	if not vrm_bone_map.is_empty():
		wrapper.set_meta("vrm_humanoid_bones", vrm_bone_map)
	_store_cache(cache_key, wrapper)
	return wrapper

## Averages normals across shared vertex positions on low-poly faceted beast meshes (eliminates origami flat shading!)
static func _smooth_mesh_normals_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_blend_shape_count() == 0:
			var src_mesh := mi.mesh as ArrayMesh
			var new_mesh := ArrayMesh.new()
			for s_idx in range(src_mesh.get_surface_count()):
				var arrays := src_mesh.surface_get_arrays(s_idx)
				if arrays.size() <= Mesh.ARRAY_VERTEX:
					continue
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				if verts.size() > 0 and norms.size() == verts.size():
					var accum: Dictionary = {}
					for i in range(verts.size()):
						var v := verts[i]
						var key := Vector3i(int(roundf(v.x * 200.0)), int(roundf(v.y * 200.0)), int(roundf(v.z * 200.0)))
						if accum.has(key):
							accum[key] = (accum[key] as Vector3) + norms[i]
						else:
							accum[key] = norms[i]
					var smooth_norms := PackedVector3Array()
					smooth_norms.resize(verts.size())
					for i in range(verts.size()):
						var v := verts[i]
						var key := Vector3i(int(roundf(v.x * 200.0)), int(roundf(v.y * 200.0)), int(roundf(v.z * 200.0)))
						var avg_n: Vector3 = accum[key]
						smooth_norms[i] = avg_n.normalized() if avg_n.length_squared() > 0.0001 else norms[i]
					arrays[Mesh.ARRAY_NORMAL] = smooth_norms
				var mat := src_mesh.surface_get_material(s_idx)
				new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				if mat != null:
					new_mesh.surface_set_material(s_idx, mat)
			mi.mesh = new_mesh
	for c in node.get_children():
		_smooth_mesh_normals_recursive(c)

## Parses VRM binary glTF JSON header (<1ms) to extract VRM 1.0 flag AND exact official humanoid bone names!
static func _parse_vrm_header_meta(raw_bytes: PackedByteArray) -> Dictionary:
	var out := {"is_vrm1": false, "humanoid_bones": {}}
	if raw_bytes.size() < 28:
		return out
	var chunk_len := int(raw_bytes.decode_u32(12))
	if chunk_len <= 0 or chunk_len > 8 * 1024 * 1024:
		return out
	var end_idx := mini(raw_bytes.size(), 20 + mini(chunk_len, 4 * 1024 * 1024))
	var txt := raw_bytes.slice(20, end_idx).get_string_from_utf8()
	var parsed = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		out["is_vrm1"] = txt.contains("\"VRMC_vrm\"")
		return out
	var root_d: Dictionary = parsed
	var nodes_arr: Array = root_d.get("nodes", [])
	var exts: Dictionary = root_d.get("extensions", {})
	var bone_map: Dictionary = {}
	if exts.has("VRMC_vrm"):
		out["is_vrm1"] = true
		var hb: Dictionary = (exts["VRMC_vrm"] as Dictionary).get("humanoid", {}).get("humanBones", {})
		for bkey in hb.keys():
			var nidx := int((hb[bkey] as Dictionary).get("node", -1))
			if nidx >= 0 and nidx < nodes_arr.size():
				var bname := str((nodes_arr[nidx] as Dictionary).get("name", ""))
				if not bname.is_empty():
					bone_map[str(bkey)] = bname
	elif exts.has("VRM"):
		var hb_arr: Array = (exts["VRM"] as Dictionary).get("humanoid", {}).get("humanBones", [])
		for entry in hb_arr:
			if entry is Dictionary:
				var bkey := str(entry.get("bone", ""))
				var nidx := int(entry.get("node", -1))
				if not bkey.is_empty() and nidx >= 0 and nidx < nodes_arr.size():
					var bname := str((nodes_arr[nidx] as Dictionary).get("name", ""))
					if not bname.is_empty():
						bone_map[bkey] = bname
	out["humanoid_bones"] = bone_map
	return out

## Reads the binary glTF JSON header chunk from memory bytes (<0.5ms) to detect VRM 1.0 ("VRMC_vrm", +Z forward)
static func _is_vrm1_bytes(raw_bytes: PackedByteArray) -> bool:
	if raw_bytes.size() < 28:
		return false
	var chunk_len := int(raw_bytes.decode_u32(12))
	if chunk_len <= 0 or chunk_len > 8 * 1024 * 1024:
		return false
	var end_idx := mini(raw_bytes.size(), 20 + mini(chunk_len, 4 * 1024 * 1024))
	var txt := raw_bytes.slice(20, end_idx).get_string_from_utf8()
	return txt.contains("\"VRMC_vrm\"")

## Reads the binary glTF JSON header chunk (<1ms) to detect VRM 1.0 ("VRMC_vrm", +Z forward) vs VRM 0.x (-Z forward)
static func _is_vrm1_file(abs_path: String) -> bool:
	if not abs_path.to_lower().ends_with(".vrm"):
		return false
	var f := FileAccess.open(abs_path, FileAccess.READ)
	if f == null or f.get_length() < 28:
		return false
	f.seek(12)
	var chunk_len := f.get_32()
	var _chunk_type := f.get_32()
	if chunk_len <= 0 or chunk_len > 8 * 1024 * 1024:
		return false
	var header_bytes := f.get_buffer(mini(chunk_len, 4 * 1024 * 1024))
	var txt := header_bytes.get_string_from_utf8()
	return txt.contains("\"VRMC_vrm\"")

## Mounts a grounded downward-projecting Contact Shadow Decal (Blob Shadow) beneath any character!
static func attach_contact_shadow(target: Node3D, diameter: float = 1.18, opacity: float = 0.56) -> Decal:
	var dec := Decal.new()
	dec.name = "ContactShadowDecal"
	dec.texture_albedo = StylizedAssets.get_contact_shadow_texture()
	dec.size = Vector3(diameter, 0.85, diameter)
	dec.modulate = Color(1.0, 1.0, 1.0, opacity)
	dec.albedo_mix = 1.0
	dec.position = Vector3(0.0, 0.08, 0.0)
	target.add_child(dec)
	return dec

static func _find_lowest_foot_bone_y(node: Node) -> float:
	var skel := _find_skel(node)
	if skel == null:
		return 9999.0
	var lowest := 9999.0
	for i in range(skel.get_bone_count()):
		var bname := skel.get_bone_name(i).to_lower()
		if bname.contains("foot") or bname.contains("toe") or bname.contains("足首") or bname.contains("つま先"):
			var pose := skel.get_bone_global_rest(i)
			lowest = minf(lowest, pose.origin.y)
	return lowest

static func _find_skel(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skel(c)
		if f != null:
			return f
	return null

static func _is_hidden_or_stencil_mat(orig_mat: Material) -> bool:
	if orig_mat is BaseMaterial3D:
		var bm := orig_mat as BaseMaterial3D
		if bm.albedo_color.a < 0.02:
			return true
		var rn := bm.resource_name.strip_edges().to_lower()
		# MMD/Blender-exported 'TM' (透明 = eye-through-hair stencil mask) lacks alphaMode in glTF and would cover eyes!
		if rn == "tm" or rn == "touming_mask":
			return true
	return false

static func _downscale_texture_if_large(tex: Texture2D, max_dim: int = 512) -> Texture2D:
	if tex == null:
		return null
	var w := tex.get_width()
	var h := tex.get_height()
	if w <= max_dim and h <= max_dim:
		return tex
	var img := tex.get_image()
	if img == null or img.is_empty():
		return tex
	var scale_k := float(max_dim) / float(maxi(w, h))
	var nw := maxi(16, int(round(float(w) * scale_k)))
	var nh := maxi(16, int(round(float(h) * scale_k)))
	if img.is_compressed():
		img.decompress()
	img.resize(nw, nh, Image.INTERPOLATE_BILINEAR)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _downscale_pbr_textures_recursive(node: Node, max_dim: int = 512) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(i)
				if mat is BaseMaterial3D:
					var bm := mat as BaseMaterial3D
					if bm.albedo_texture != null:
						bm.albedo_texture = _downscale_texture_if_large(bm.albedo_texture, max_dim)
					if bm.normal_texture != null:
						bm.normal_texture = _downscale_texture_if_large(bm.normal_texture, max_dim)
	for c in node.get_children():
		_downscale_pbr_textures_recursive(c, max_dim)

static func _upgrade_materials_recursive(node: Node, cast_shadow: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null:
			var surf_count := mi.mesh.get_surface_count()
			var hidden_count := 0
			for i in range(surf_count):
				var orig_mat: Material = mi.get_active_material(i)
				if _is_hidden_or_stencil_mat(orig_mat):
					hidden_count += 1
					var invis := StandardMaterial3D.new()
					invis.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
					invis.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					invis.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
					mi.set_surface_override_material(i, invis)
				else:
					var toon := _convert_to_cel_toon(orig_mat, mi.name)
					mi.set_surface_override_material(i, toon)
			# If every surface on a prop/stencil mesh is hidden (e.g. An'an's hidden book prop or FatFish's 'TM' eye cover), hide the whole MeshInstance3D!
			if surf_count > 0 and hidden_count == surf_count:
				mi.visible = false
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_upgrade_materials_recursive(child, cast_shadow)

static func _configure_pbr_shadows_recursive(node: Node, cast_shadow: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null:
			var surf_count := mi.mesh.get_surface_count()
			var hidden_count := 0
			for i in range(surf_count):
				if _is_hidden_or_stencil_mat(mi.get_active_material(i)):
					hidden_count += 1
			if surf_count > 0 and hidden_count == surf_count:
				mi.visible = false
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_configure_pbr_shadows_recursive(child, cast_shadow)

static func _convert_to_cel_toon(orig_mat: Material, mesh_name: String) -> Material:
	var base_col := Color(1.0, 1.0, 1.0, 1.0)
	var albedo_tex: Texture2D = null
	var emit_tex: Texture2D = null
	var emit_col := Color(0.0, 0.0, 0.0)
	var emit_str := 0.0
	var is_face_or_eye := false
	var is_alpha_blend := false
	var m_low := ""
	var low_name := mesh_name.to_lower()
	if low_name.contains("face") or low_name.contains("head") or low_name.contains("eye") or low_name.contains("brow") or low_name.contains("lash") or low_name.contains("mouth"):
		is_face_or_eye = true

	if orig_mat is BaseMaterial3D:
		var bm := orig_mat as BaseMaterial3D
		base_col = bm.albedo_color
		albedo_tex = bm.albedo_texture
		m_low = bm.resource_name.to_lower()
		# Compensate MMD-to-VRM 0.6038 (0.8^2.2) neutral grey diffuse dampening on textured VRM models (e.g. Klee!)
		if albedo_tex != null and absf(base_col.r - base_col.g) < 0.03 and absf(base_col.g - base_col.b) < 0.03 and base_col.r > 0.45 and base_col.r < 0.85:
			base_col = Color(1.0, 1.0, 1.0, base_col.a)
		if bm.emission_enabled and bm.emission_texture != null:
			emit_tex = bm.emission_texture
			emit_col = bm.emission
			emit_str = clampf(bm.emission_energy_multiplier * 0.55, 0.0, 1.4)
		if m_low.contains("face") or m_low.contains("head") or m_low.contains("eye") or m_low.contains("brow") or m_low.contains("lash") or m_low.contains("skin") or m_low.contains("expression") or m_low.contains("meshiro") or m_low.contains("gansei") or m_low.contains("hyoujou"):
			is_face_or_eye = true
		if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			is_alpha_blend = true

	# Preserve silky true alpha-blending for translucent VRM overlays (expression, blush, tears, sheer hair bangs, lace)
	# WITHOUT slapping solid inverted-hull outlines on top of them!
	if is_alpha_blend:
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = base_col * Color(0.94, 0.90, 0.90, 1.0)
		tmat.albedo_texture = albedo_tex
		tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		tmat.roughness = 0.90
		tmat.metallic = 0.0
		tmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		tmat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		# Semi-transparent hair layers still benefit from depth-prepass so back strands don't sort strangely
		if m_low.contains("hair") and not m_low.contains("touming") and not m_low.contains("faying"):
			tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		return tmat

	var sm := ShaderMaterial.new()
	sm.shader = _char_shader
	sm.set_shader_parameter("base_color", base_col)
	if albedo_tex != null:
		sm.set_shader_parameter("use_albedo_tex", true)
		sm.set_shader_parameter("albedo_tex", albedo_tex)
	else:
		sm.set_shader_parameter("use_albedo_tex", false)

	if emit_tex != null and emit_str > 0.01:
		sm.set_shader_parameter("use_emissive_tex", true)
		sm.set_shader_parameter("emissive_tex", emit_tex)
		sm.set_shader_parameter("emissive_color", emit_col)
		sm.set_shader_parameter("emissive_strength", emit_str)
	else:
		sm.set_shader_parameter("use_emissive_tex", false)
		sm.set_shader_parameter("emissive_strength", 0.0)

	# Keep faces/heads warm peach-porcelain (NEVER chalk white!) and NEVER add outline hull over face/eyes!
	var is_hair := (not is_face_or_eye) and (
		low_name.contains("hair") or m_low.contains("hair") or m_low.contains("kami") or m_low.contains("toufa") or m_low.contains("发")
	)
	if is_face_or_eye:
		sm.set_shader_parameter("albedo_tint", Color(0.95, 0.89, 0.86))
		sm.set_shader_parameter("shadow_tint", Color(0.84, 0.68, 0.66))
		sm.set_shader_parameter("shadow_shift", 0.06)
		sm.set_shader_parameter("shadow_softness", 0.18)
		sm.set_shader_parameter("rim_strength", 0.02)
		sm.set_shader_parameter("specular_strength", 0.04)
		sm.set_shader_parameter("hair_highlight", 0.0)
	else:
		sm.set_shader_parameter("albedo_tint", Color(0.92, 0.88, 0.88))
		sm.set_shader_parameter("shadow_tint", Color(0.76, 0.64, 0.74))
		sm.set_shader_parameter("shadow_shift", 0.04)
		sm.set_shader_parameter("shadow_softness", 0.18)
		sm.set_shader_parameter("rim_strength", 0.18)
		sm.set_shader_parameter("specular_strength", 0.04)
		sm.set_shader_parameter("hair_highlight", 0.24 if is_hair else 0.0)
		# Detect thin single-sided cloth/cape/skirt/ribbon meshes -> enable smooth billowing & skip inverted-hull outline
		var is_thin_cloth := low_name.contains("cape") or low_name.contains("cloak") or low_name.contains("mantle") or low_name.contains("skirt") or low_name.contains("dress") or low_name.contains("ribbon") or low_name.contains("cloth") or low_name.contains("coat") or low_name.contains("body")
		if m_low.contains("cape") or m_low.contains("cloak") or m_low.contains("skirt") or m_low.contains("dress") or m_low.contains("cloth") or m_low.contains("ribbon") or m_low.contains("coat") or m_low.contains("mantle") or m_low.contains("qunzi"):
			is_thin_cloth = true
		sm.set_shader_parameter("cloth_flutter", 1.0 if is_thin_cloth else 0.0)
		if not is_thin_cloth:
			var outline := ShaderMaterial.new()
			outline.shader = _outline_shader
			var o_col := Color(
				clampf(base_col.r * 0.24, 0.08, 0.22),
				clampf(base_col.g * 0.19, 0.06, 0.18),
				clampf(base_col.b * 0.18, 0.06, 0.18),
				1.0
			)
			outline.set_shader_parameter("outline_color", o_col)
			outline.set_shader_parameter("outline_width", 0.0012)
			sm.next_pass = outline

	return sm

static func _compute_bounds(node: Node, parent_xform: Transform3D) -> AABB:
	var cur_xform := parent_xform
	if node is Node3D:
		cur_xform = parent_xform * (node as Node3D).transform

	var combined := AABB()
	var has_box := false
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var b := cur_xform * mi.mesh.get_aabb()
			combined = b
			has_box = true

	for child in node.get_children():
		var cb := _compute_bounds(child, cur_xform)
		if cb.size.length_squared() > 0.00001:
			if has_box:
				combined = combined.merge(cb)
			else:
				combined = cb
				has_box = true
	return combined
