class_name IslandDistricts
extends Node3D

## Anime Open-World Architecture & Diverse Coastal Ecosystem for 《光蚀之屿 · Luxnoria》
## - Detailed half-timbered coastal architecture (stone plinths, diagonal timber framing, shuttered windows, flower boxes, chimneys, awnings)
## - Sculpted 26m Octagonal Refraction Spire with flying buttresses, arched stone gallery & rotating brass astrolabe rings
## - Grand colonnaded sea overlook + 3D stepped mountain staircase with stone balustrades & harbor lanterns
## - 5 distinct anime flora archetypes (Wind-Swept Coastal Pine, Slender Cypress, Cherry/Jacaranda Blossoms, Ancient Layered Oak, Flowering Shrubs)
## - 140+ faceted coastal sea-cliff boulders & mossy trail rocks + 5,800 wind-swept grass tufts (all MultiMesh batched for 120 FPS!)

var mats: Dictionary = {}
var grass_mat: ShaderMaterial = null
var foliage_mats: Array[ShaderMaterial] = []
var _box_mesh_cache: Dictionary = {}
var _cyl_mesh_cache: Dictionary = {}
var _lighthouse_beam_mat: ShaderMaterial = null
var _lantern_halo_mat: StandardMaterial3D = null
var _halo_quad_mesh: QuadMesh = null
var _astrolabe_outer: Node3D = null
var _astrolabe_inner: Node3D = null
var _spire_ring_a: Node3D = null
var _spire_ring_b: Node3D = null
var _windmill_blades: Node3D = null
var _forge_sword: Node3D = null
var _lighthouse_beam: Node3D = null
var _boats: Array[Dictionary] = []
var _night_lights: Array[OmniLight3D] = []
var _shipyard_stages: Array[Node3D] = []
var _revival_lanterns: Array[Node3D] = []
var _elapsed: float = 0.0

var _add_cyl: Callable = Callable()
var _add_box: Callable = Callable()
var _add_interact: Callable = Callable()

func build_all(add_cyl_cb: Callable, add_box_cb: Callable, add_interact_cb: Callable) -> void:
	_add_cyl = add_cyl_cb
	_add_box = add_box_cb
	_add_interact = add_interact_cb
	_init_palette_materials()

	_build_academy_district()
	_build_grand_mountain_staircase()
	_build_forge_district()
	_build_pasture_district()
	_build_harbor_town_and_pier()
	_build_coastal_lighthouse()
	_build_peninsulas_and_outer_isles()
	_build_waterfall_arch_and_suspension_bridge()
	_build_harbor_shipyard_revival()
	_build_coastal_life_props()
	_build_coastal_rocks_and_cliffs()
	_build_diverse_island_flora()

func set_revival_stage(collected_count: int) -> void:
	# Progressive visible island revival as Memory Echoes are recovered (0..6):
	# 1) Feiying's grand white-sailed voyage ship gets built stage-by-stage in Harbor Shipyard!
	for i in range(_shipyard_stages.size()):
		if is_instance_valid(_shipyard_stages[i]):
			_shipyard_stages[i].visible = (collected_count >= i)
	# 2) Harbor festive revival lanterns light up progressively!
	for i in range(_revival_lanterns.size()):
		if is_instance_valid(_revival_lanterns[i]):
			_revival_lanterns[i].visible = (collected_count > i)
	# 3) Refraction Spire star-rings glow brighter with each recovered echo!
	if mats.has("jade") and mats["jade"] is StandardMaterial3D:
		(mats["jade"] as StandardMaterial3D).emission_energy_multiplier = 0.58 + float(collected_count) * 0.22

func set_foliage_snow(snow_w: float) -> void:
	for fm in foliage_mats:
		if fm != null:
			fm.set_shader_parameter("snow_amount", snow_w)

func set_night_lights(weight: float) -> void:
	var w := clampf(weight, 0.0, 1.0)
	for nl in _night_lights:
		if is_instance_valid(nl):
			nl.light_energy = w * 1.85
			nl.visible = w > 0.04
	if _lighthouse_beam_mat != null:
		# Subtle sunlit sea-haze shimmer by day (0.14), warm sweeping golden searchlight at dusk/night (0.72)!
		_lighthouse_beam_mat.set_shader_parameter("intensity", lerpf(0.14, 0.72, w))
	if _lantern_halo_mat != null:
		_lantern_halo_mat.albedo_color = Color(1.0, 0.84, 0.48, lerpf(0.08, 0.62, w))
	if mats.has("lantern") and mats["lantern"] is StandardMaterial3D:
		(mats["lantern"] as StandardMaterial3D).emission_energy_multiplier = lerpf(0.35, 1.15, w)

func tick(delta: float) -> void:
	_elapsed += delta
	if _astrolabe_outer != null:
		_astrolabe_outer.rotation.y += delta * 0.42
		_astrolabe_outer.position.y = 4.6 + sin(_elapsed * 1.4) * 0.14
	if _astrolabe_inner != null:
		_astrolabe_inner.rotation.x += delta * 0.72
		_astrolabe_inner.rotation.z -= delta * 0.48
	if _spire_ring_a != null:
		_spire_ring_a.rotation.y += delta * 0.35
	if _spire_ring_b != null:
		_spire_ring_b.rotation.y -= delta * 0.52
		_spire_ring_b.rotation.z = sin(_elapsed * 0.7) * 0.28 + 0.34
	if _windmill_blades != null:
		_windmill_blades.rotation.z -= delta * 0.75
	if _forge_sword != null:
		_forge_sword.rotation.y += delta * 1.15
		_forge_sword.position.y = 2.65 + sin(_elapsed * 2.4) * 0.12
	if _lighthouse_beam != null:
		_lighthouse_beam.rotation.y += delta * 0.85
	for b in _boats:
		var n: Node3D = b["node"]
		var phase: float = float(b["phase"])
		if is_instance_valid(n):
			n.position.y = IslandMath.SEA_LEVEL + 0.10 + sin(_elapsed * 1.6 + phase) * 0.12
			n.rotation.z = sin(_elapsed * 1.2 + phase) * 0.045
			n.rotation.x = cos(_elapsed * 1.0 + phase) * 0.03

func _make_mat(col: Color, rough: float = 0.80, metal: float = 0.0, emit: Color = Color.BLACK, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.01:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	return m

func _init_palette_materials() -> void:
	# Refined Anime Coastal Storybook Palette (PBR-calibrated albedos + triplanar stone so cylinder dais caps never streak!)
	var wall_mat := _make_mat(Color(0.86, 0.84, 0.79), 0.90)
	wall_mat.albedo_texture = StylizedAssets.get_stone_masonry_texture()
	wall_mat.uv1_triplanar = true
	wall_mat.uv1_scale = Vector3(0.38, 0.38, 0.38)

	var dark_stone := _make_mat(Color(0.66, 0.66, 0.65), 0.92)
	dark_stone.albedo_texture = StylizedAssets.get_stone_masonry_texture()
	dark_stone.uv1_triplanar = true
	dark_stone.uv1_scale = Vector3(0.45, 0.45, 0.45)

	var plaster_mat := _make_mat(Color(0.86, 0.83, 0.77), 0.90)
	var wood_mat := _make_mat(Color(0.42, 0.30, 0.22), 0.84)
	wood_mat.albedo_texture = StylizedAssets.get_bark_texture()
	var pier_wood := _make_mat(Color(0.56, 0.45, 0.34), 0.86)

	var acad_roof := ShaderMaterial.new()
	acad_roof.shader = load("res://assets/shaders/camp_roof_tile.gdshader")
	acad_roof.set_shader_parameter("tile_base_color", Color(0.24, 0.38, 0.48))
	acad_roof.set_shader_parameter("tile_highlight_color", Color(0.40, 0.55, 0.64))
	acad_roof.set_shader_parameter("tile_grout_color", Color(0.14, 0.22, 0.30))
	acad_roof.set_shader_parameter("eave_trim_color", Color(0.82, 0.72, 0.50))

	var town_roof := ShaderMaterial.new()
	town_roof.shader = load("res://assets/shaders/camp_roof_tile.gdshader")
	town_roof.set_shader_parameter("tile_base_color", Color(0.66, 0.41, 0.33))
	town_roof.set_shader_parameter("tile_highlight_color", Color(0.80, 0.55, 0.45))
	town_roof.set_shader_parameter("tile_grout_color", Color(0.32, 0.20, 0.16))
	town_roof.set_shader_parameter("eave_trim_color", Color(0.54, 0.42, 0.32))

	var win_mat := _make_mat(Color(0.96, 0.86, 0.64), 0.38, 0.0, Color(0.98, 0.74, 0.36), 0.55)
	win_mat.albedo_texture = StylizedAssets.get_window_lattice_texture()

	var rock_mat := _make_mat(Color(0.66, 0.67, 0.64), 0.94)
	rock_mat.albedo_texture = StylizedAssets.get_stone_masonry_texture()
	rock_mat.uv1_triplanar = true
	rock_mat.uv1_scale = Vector3(0.32, 0.32, 0.32)

	mats = {
		"stone": wall_mat,
		"dark_stone": dark_stone,
		"rock": rock_mat,
		"plaster": plaster_mat,
		"marble": _make_mat(Color(0.84, 0.82, 0.77), 0.78),
		"wood": wood_mat,
		"pier_wood": pier_wood,
		"shutter": _make_mat(Color(0.30, 0.47, 0.56), 0.82),
		"iron": _make_mat(Color(0.22, 0.24, 0.27), 0.42, 0.78),
		"acad_roof": acad_roof,
		"town_roof": town_roof,
		"brass": _make_mat(Color(0.82, 0.68, 0.38), 0.30, 0.82),
		"bronze": _make_mat(Color(0.30, 0.29, 0.28), 0.44, 0.72),
		"jade": _make_mat(Color(0.42, 0.86, 0.84), 0.20, 0.18, Color(0.44, 0.90, 0.88), 0.62),
		"ember": _make_mat(Color(0.98, 0.60, 0.28), 0.32, 0.0, Color(1.0, 0.66, 0.32), 1.15),
		"window": win_mat,
		"lantern": _make_mat(Color(1.0, 0.87, 0.54), 0.30, 0.0, Color(1.0, 0.78, 0.38), 0.95),
		"sail": _make_mat(Color(0.95, 0.93, 0.88), 0.88),
		"awning_teal": _make_mat(Color(0.30, 0.54, 0.62), 0.82),
		"awning_warm": _make_mat(Color(0.76, 0.46, 0.38), 0.82),
		"red_stripe": _make_mat(Color(0.74, 0.38, 0.32), 0.82),
		"flower_pink": _make_mat(Color(0.90, 0.56, 0.64), 0.84),
		"flower_gold": _make_mat(Color(0.94, 0.80, 0.40), 0.84),
		"bush_green": _make_mat(Color(0.26, 0.44, 0.30), 0.88),
	}

# ==============================================================================
# 1) 山顶 · 折光白塔与观星台 (Refraction Spire & Observatory Terrace)
# ==============================================================================
func _build_academy_district() -> void:
	var root := Node3D.new()
	root.name = "AcademyDistrict"
	root.position = IslandMath.ACADEMY_POS
	add_child(root)

	# Tiered octagonal limestone sanctuary dais + inlaid brass compass ring
	var dais_low := _add_cyl_mesh(root, Vector3(0.0, 0.14, 0.0), 10.6, 11.2, 0.28, 8, mats["stone"], false)
	dais_low.rotation.y = PI / 8.0
	var dais := _add_cyl_mesh(root, Vector3(0.0, 0.34, 0.0), 8.6, 9.1, 0.26, 8, mats["marble"], false)
	dais.rotation.y = PI / 8.0
	var inlay := MeshInstance3D.new()
	var im := TorusMesh.new()
	im.inner_radius = 6.2; im.outer_radius = 6.38; im.rings = 48; im.ring_segments = 6
	inlay.mesh = im; inlay.material_override = mats["brass"]
	inlay.position = Vector3(0.0, 0.48, 0.0)
	inlay.scale = Vector3(1.0, 0.22, 1.0)
	root.add_child(inlay)
	# Register exact concentric circular walkable surfaces for both octagonal dais tiers (ZERO foot-sinking at spawn!)
	IslandMath.register_circle_deck(IslandMath.ACADEMY_POS, 11.1, IslandMath.ACADEMY_POS.y + 0.28)
	IslandMath.register_circle_deck(IslandMath.ACADEMY_POS, 8.95, IslandMath.ACADEMY_POS.y + 0.47)

	# Sculpted astrolabe plinth with corner brass finials
	var pedestal := _add_cyl_mesh(root, Vector3(0.0, 1.05, 0.0), 1.25, 1.80, 1.35, 8, mats["dark_stone"], true)
	pedestal.rotation.y = PI / 8.0
	_add_cyl_mesh(root, Vector3(0.0, 1.78, 0.0), 1.50, 1.35, 0.18, 8, mats["marble"], true).rotation.y = PI / 8.0
	_add_cyl.call(IslandMath.ACADEMY_POS, 1.9, 3.0)

	# Rotating Golden Astrolabe Star-Ring hovering over Observatory Terrace
	_astrolabe_outer = Node3D.new()
	_astrolabe_outer.position = Vector3(0.0, 4.6, 0.0)
	root.add_child(_astrolabe_outer)
	var r1 := MeshInstance3D.new()
	var tm1 := TorusMesh.new()
	tm1.inner_radius = 1.65; tm1.outer_radius = 1.82; tm1.rings = 36; tm1.ring_segments = 10
	r1.mesh = tm1; r1.material_override = mats["brass"]; r1.rotation_degrees = Vector3(24.0, 0.0, 12.0)
	_astrolabe_outer.add_child(r1)

	_astrolabe_inner = Node3D.new()
	_astrolabe_outer.add_child(_astrolabe_inner)
	var r2 := MeshInstance3D.new()
	var tm2 := TorusMesh.new()
	tm2.inner_radius = 1.05; tm2.outer_radius = 1.18; tm2.rings = 28; tm2.ring_segments = 8
	r2.mesh = tm2; r2.material_override = mats["jade"]
	_astrolabe_inner.add_child(r2)
	var core_gem := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.40; gm.height = 0.88; gm.radial_segments = 8; gm.rings = 4
	core_gem.mesh = gm; core_gem.material_override = mats["jade"]
	_astrolabe_inner.add_child(core_gem)

	# Sculpted 26m Octagonal Refraction Spire with stone buttresses, viewing gallery & twin rotating rings
	_build_refraction_spire(root, Vector3(11.8, 0.0, -17.5))

	# Grand Observatory Main Hall ("折光白塔 · 观星厅") + Twin Half-Timbered Wing Pavilions
	# (Note: _build_anime_building now auto-registers exact masonry-plinth + porch collisions!)
	_build_anime_building(root, Vector3(0.0, 0.0, -14.2), 0.0, 14.2, 8.6, 5.2, mats["plaster"], mats["acad_roof"], true, "折光白塔 · 观星厅", true)
	_build_anime_building(root, Vector3(-15.8, 0.0, -4.5), 1.12, 8.0, 5.6, 3.8, mats["plaster"], mats["acad_roof"], false, "记风阁", true)
	_build_anime_building(root, Vector3(15.8, 0.0, -4.5), -1.12, 8.0, 5.6, 3.8, mats["plaster"], mats["acad_roof"], false, "回声书斋", true)

	# Connected Classical Stone Overlook Colonnade with top entablature beams & stone balustrades (NO bare lone cylinders!)
	for side: float in [-1.0, 1.0]:
		var pts: Array[Vector3] = []
		for i in range(4):
			var px := side * (6.4 + float(i) * 3.2)
			var pz := 11.4 - float(i) * 1.45
			pts.append(Vector3(px, 0.0, pz))
			# Column plinth, shaft & capital
			_add_box_mesh(root, Vector3(px, 0.25, pz), Vector3(0.84, 0.50, 0.84), mats["stone"], true)
			_add_cyl_mesh(root, Vector3(px, 2.35, pz), 0.26, 0.31, 3.7, 10, mats["marble"], true)
			_add_box_mesh(root, Vector3(px, 4.30, pz), Vector3(0.76, 0.24, 0.76), mats["marble"], true)
			_add_cyl.call(IslandMath.ACADEMY_POS + Vector3(px, 0.0, pz), 0.45, 4.5)
			if i == 0 or i == 3:
				_build_courtyard_lantern(root, Vector3(px - side * 1.05, 0.0, pz + 0.9))
		for i in range(pts.size() - 1):
			var p0: Vector3 = pts[i]
			var p1: Vector3 = pts[i + 1]
			var mid := (p0 + p1) * 0.5
			var seg_l := p0.distance_to(p1)
			var yaw := atan2(p1.x - p0.x, p1.z - p0.z)
			# Upper entablature lintel beam + stepped cornice
			var beam := _add_box_mesh(root, mid + Vector3(0.0, 4.60, 0.0), Vector3(0.68, 0.40, seg_l + 0.55), mats["marble"], true)
			beam.rotation.y = yaw
			var cornice := _add_box_mesh(root, mid + Vector3(0.0, 4.86, 0.0), Vector3(0.92, 0.16, seg_l + 0.72), mats["stone"], true)
			cornice.rotation.y = yaw
			# Low stone balustrade railing connecting columns + collision barrier so player never clips through!
			var rail_bot := _add_box_mesh(root, mid + Vector3(0.0, 0.22, 0.0), Vector3(0.42, 0.44, seg_l), mats["stone"], true)
			rail_bot.rotation.y = yaw
			var rail_top := _add_box_mesh(root, mid + Vector3(0.0, 1.02, 0.0), Vector3(0.46, 0.14, seg_l), mats["marble"], true)
			rail_top.rotation.y = yaw
			_add_box.call(IslandMath.ACADEMY_POS.x + mid.x, IslandMath.ACADEMY_POS.z + mid.z, 0.62, seg_l, yaw, 1.35)
			for b_i in range(1, 4):
				var bp := p0.lerp(p1, float(b_i) / 4.0)
				_add_cyl_mesh(root, bp + Vector3(0.0, 0.70, 0.0), 0.07, 0.09, 0.54, 6, mats["marble"], false)

	_add_interact.call({
		"id": "academy_astrolabe",
		"pos": IslandMath.ACADEMY_POS + Vector3(0.0, 0.5, 2.5),
		"radius": 3.5,
		"prompt": "按 [E] 聆听折光星环回声（回满风帆体力）",
		"type": "astrolabe",
	})

func _build_refraction_spire(parent_n: Node3D, base_pos: Vector3) -> void:
	var sp := Node3D.new()
	sp.name = "RefractionWhiteSpire"
	sp.position = base_pos
	parent_n.add_child(sp)

	# Heavy stepped octagonal masonry base
	_add_cyl_mesh(sp, Vector3(0.0, 1.6, 0.0), 3.7, 4.2, 3.2, 8, mats["dark_stone"], true).rotation.y = PI / 8.0
	_add_cyl_mesh(sp, Vector3(0.0, 3.45, 0.0), 3.9, 3.9, 0.48, 8, mats["marble"], true).rotation.y = PI / 8.0

	# Octagonal tapered chalk shaft with vertical stone ribs & recessed gothic windows
	_add_cyl_mesh(sp, Vector3(0.0, 10.6, 0.0), 2.15, 3.15, 14.2, 8, mats["plaster"], true).rotation.y = PI / 8.0
	for k in range(4):
		var a := float(k) * PI * 0.5 + PI * 0.25
		var dir := Vector3(cos(a), 0.0, sin(a))
		# Flying stone buttresses anchoring the tower base
		var butt := _add_box_mesh(sp, dir * 3.4 + Vector3(0.0, 4.4, 0.0), Vector3(0.75, 7.6, 1.35), mats["stone"], true)
		butt.rotation.y = atan2(dir.x, dir.z)
		butt.rotation.x = -0.14
		# Warm glowing tall lancet windows up the shaft
		for wy in [7.2, 12.4]:
			var w := _add_box_mesh(sp, dir * (2.82 if wy < 10.0 else 2.42) + Vector3(0.0, wy, 0.0), Vector3(0.68, 1.75, 0.14), mats["window"], false)
			w.rotation.y = atan2(dir.x, dir.z)

	# Cantilevered stone viewing balcony with iron railing
	_add_cyl_mesh(sp, Vector3(0.0, 17.8, 0.0), 3.15, 2.35, 0.72, 8, mats["stone"], true).rotation.y = PI / 8.0
	_add_cyl_mesh(sp, Vector3(0.0, 18.28, 0.0), 3.25, 3.25, 0.24, 8, mats["marble"], true).rotation.y = PI / 8.0
	for k in range(8):
		var a := float(k) * (TAU / 8.0)
		var rp := Vector3(cos(a) * 2.95, 18.85, sin(a) * 2.95)
		_add_cyl_mesh(sp, rp, 0.07, 0.08, 1.0, 6, mats["iron"], false)
	var bal_ring := MeshInstance3D.new()
	var brm := TorusMesh.new()
	brm.inner_radius = 2.88; brm.outer_radius = 3.00; brm.rings = 24; brm.ring_segments = 6
	bal_ring.mesh = brm; bal_ring.material_override = mats["iron"]
	bal_ring.position = Vector3(0.0, 19.32, 0.0)
	sp.add_child(bal_ring)

	# Lantern chamber with 8 slender iron mullions framing the Anchor-Light core
	_add_cyl_mesh(sp, Vector3(0.0, 20.6, 0.0), 1.38, 1.38, 4.0, 12, mats["lantern"], false)
	for k in range(8):
		var a := float(k) * (TAU / 8.0)
		_add_cyl_mesh(sp, Vector3(cos(a) * 1.65, 20.6, sin(a) * 1.65), 0.09, 0.10, 4.3, 6, mats["iron"], true)

	# Steep faceted sea-slate spire roof + tall brass astronomical finial
	_add_cyl_mesh(sp, Vector3(0.0, 22.8, 0.0), 2.35, 2.05, 0.38, 8, mats["marble"], true).rotation.y = PI / 8.0
	_add_cyl_mesh(sp, Vector3(0.0, 25.0, 0.0), 0.12, 2.25, 4.2, 8, mats["acad_roof"], true).rotation.y = PI / 8.0
	_add_cyl_mesh(sp, Vector3(0.0, 28.0, 0.0), 0.04, 0.08, 2.4, 6, mats["brass"], false)
	var tip_orb := MeshInstance3D.new()
	var om := SphereMesh.new(); om.radius = 0.24; om.height = 0.48
	tip_orb.mesh = om; tip_orb.material_override = mats["brass"]
	tip_orb.position = Vector3(0.0, 27.3, 0.0)
	sp.add_child(tip_orb)

	# Twin counter-rotating celestial brass rings framing the lantern
	_spire_ring_a = Node3D.new()
	_spire_ring_a.position = Vector3(0.0, 20.6, 0.0)
	sp.add_child(_spire_ring_a)
	var ra := MeshInstance3D.new()
	var rma := TorusMesh.new()
	rma.inner_radius = 3.20; rma.outer_radius = 3.40; rma.rings = 40; rma.ring_segments = 10
	ra.mesh = rma; ra.material_override = mats["brass"]
	ra.rotation_degrees = Vector3(22.0, 0.0, -14.0)
	_spire_ring_a.add_child(ra)

	_spire_ring_b = Node3D.new()
	_spire_ring_b.position = Vector3(0.0, 20.6, 0.0)
	sp.add_child(_spire_ring_b)
	var rb := MeshInstance3D.new()
	var rmb := TorusMesh.new()
	rmb.inner_radius = 2.42; rmb.outer_radius = 2.56; rmb.rings = 32; rmb.ring_segments = 8
	rb.mesh = rmb; rb.material_override = mats["jade"]
	rb.rotation_degrees = Vector3(-28.0, 0.0, 18.0)
	_spire_ring_b.add_child(rb)

	_add_cyl.call(IslandMath.ACADEMY_POS + base_pos, 4.1, 28.0)

# ==============================================================================
# 1B) 立体主山道石阶梯与矮石栏灯柱 (Grand 3D Stepped Mountain Promenade)
# ==============================================================================
func _build_grand_mountain_staircase() -> void:
	var root := Node3D.new()
	root.name = "MountainStairPromenade"
	add_child(root)

	# 24 sculpted broad stone steps & low retaining stone curbs descending from Observatory (z=7) to Harbor (z=35)
	var steps := 24
	for i in range(steps):
		var t := float(i) / float(steps - 1)
		var sz := lerpf(6.5, 35.5, t)
		var sy := IslandMath.get_base_height(0.0, sz)
		_add_box_mesh(root, Vector3(0.0, sy + 0.04, sz), Vector3(6.6, 0.26, 1.32), mats["stone"], false)
		# Note: Continuous smooth stair ramp height is handled in IslandMath.get_ground_height() (zero jerky step-by-step snapping!)
		# Low stone curb borders flanking the stairs + solid curb colliders
		for side: float in [-1.0, 1.0]:
			_add_box_mesh(root, Vector3(side * 3.65, sy + 0.34, sz), Vector3(0.58, 0.68, 1.36), mats["dark_stone"], true)
			_add_box.call(side * 3.65, sz, 0.62, 1.38, 0.0, 1.25)
		if i % 6 == 2:
			for side: float in [-1.0, 1.0]:
				_build_courtyard_lantern(root, Vector3(side * 3.85, sy + 0.62, sz))

# ==============================================================================
# 2) 西坡 · 西风帆坊与风车塔 (Westwind Sail Workshop & Windmill)
# ==============================================================================
func _build_forge_district() -> void:
	var root := Node3D.new()
	root.name = "ForgeDistrict"
	root.position = IslandMath.FORGE_POS
	add_child(root)

	# Detailed Stone & Timber Coastal Windmill Tower with balcony, windows & 4 framed cloth sails
	var tower_pos := Vector3(-8.5, 0.0, -4.5)
	_add_cyl_mesh(root, tower_pos + Vector3(0.0, 1.6, 0.0), 3.2, 3.6, 3.2, 8, mats["dark_stone"], true).rotation.y = PI / 8.0
	_add_cyl_mesh(root, tower_pos + Vector3(0.0, 6.2, 0.0), 2.15, 3.1, 6.6, 8, mats["plaster"], true).rotation.y = PI / 8.0
	_add_cyl_mesh(root, tower_pos + Vector3(0.0, 9.6, 0.0), 2.65, 2.35, 0.45, 8, mats["wood"], true).rotation.y = PI / 8.0
	var cap := _add_cyl_mesh(root, tower_pos + Vector3(0.0, 11.4, 0.0), 0.16, 2.65, 3.2, 8, mats["acad_roof"], true)
	cap.rotation.y = PI / 8.0
	_add_box_mesh(root, tower_pos + Vector3(0.0, 4.8, 2.85), Vector3(1.1, 1.45, 0.16), mats["window"], false)
	_add_cyl.call(IslandMath.FORGE_POS + tower_pos, 3.5, 13.0)

	_windmill_blades = Node3D.new()
	_windmill_blades.position = tower_pos + Vector3(0.0, 8.6, 2.48)
	root.add_child(_windmill_blades)
	_add_cyl_mesh(_windmill_blades, Vector3.ZERO, 0.36, 0.36, 0.56, 8, mats["wood"], false).rotation.x = PI * 0.5
	for b_i in range(4):
		var arm := Node3D.new()
		arm.rotation.z = float(b_i) * PI * 0.5
		_windmill_blades.add_child(arm)
		_add_box_mesh(arm, Vector3(0.0, 2.8, 0.0), Vector3(0.18, 5.6, 0.14), mats["wood"], true)
		_add_box_mesh(arm, Vector3(0.50, 3.2, 0.08), Vector3(0.92, 4.1, 0.05), mats["sail"], false)
		for rung_y in [1.6, 2.7, 3.8, 4.9]:
			_add_box_mesh(arm, Vector3(0.46, rung_y, 0.04), Vector3(1.02, 0.07, 0.08), mats["wood"], false)

	# Warm Brass-Copper Sail Forge Hearth + Hovering Refractive Trial Blade
	var f_pos := Vector3(1.5, 0.0, -1.0)
	_add_cyl_mesh(root, f_pos + Vector3(0.0, 0.65, 0.0), 1.8, 2.3, 1.3, 8, mats["bronze"], true)
	_add_cyl_mesh(root, f_pos + Vector3(0.0, 1.45, 0.0), 1.35, 1.35, 0.35, 12, mats["ember"], false)
	var f_light := OmniLight3D.new()
	f_light.position = f_pos + Vector3(0.0, 2.4, 0.0)
	f_light.light_color = Color(1.0, 0.70, 0.36)
	f_light.light_energy = 1.4
	f_light.omni_range = 10.0
	f_light.shadow_enabled = false
	root.add_child(f_light)
	_add_cyl.call(IslandMath.FORGE_POS + f_pos, 2.35, 3.5)

	_forge_sword = Node3D.new()
	_forge_sword.position = f_pos + Vector3(0.0, 2.65, 0.0)
	root.add_child(_forge_sword)
	_add_box_mesh(_forge_sword, Vector3(0.0, 0.35, 0.0), Vector3(0.09, 1.55, 0.03), mats["jade"], false)
	_add_box_mesh(_forge_sword, Vector3(0.0, -0.42, 0.0), Vector3(0.36, 0.08, 0.09), mats["brass"], false)

	_build_anime_building(root, Vector3(5.8, 0.0, -8.2), -0.35, 8.2, 5.4, 3.8, mats["plaster"], mats["town_roof"], false, "西风帆坊", true)

	for c_off in [Vector3(-4.5, 0.0, 6.5), Vector3(7.5, 0.0, 4.5), Vector3(-9.0, 0.0, 3.2)]:
		_build_crystal_cluster(root, c_off)
		_add_cyl.call(IslandMath.FORGE_POS + c_off, 0.72, 2.0)

	_add_interact.call({
		"id": "forge_furnace",
		"pos": IslandMath.FORGE_POS + f_pos + Vector3(0.0, 0.5, 2.8),
		"radius": 3.8,
		"prompt": "按 [E] 调校折光风帆与风刃",
		"type": "forge",
	})

# ==============================================================================
# 3) 东谷 · 风铃草坡与栖光牧场 (Windchime Meadow & Animal Sanctuary)
# ==============================================================================
func _build_pasture_district() -> void:
	var root := Node3D.new()
	root.name = "PastureDistrict"
	root.position = IslandMath.PASTURE_POS
	add_child(root)

	_build_anime_building(root, Vector3(2.0, 0.0, -13.5), -0.18, 8.4, 5.8, 3.8, mats["plaster"], mats["town_roof"], false, "栖光牧场小屋", true)

	var fence_r := 15.5
	var seg_n := 22
	for i in range(seg_n):
		var a0 := (float(i) / float(seg_n)) * TAU
		var a1 := (float(i + 1) / float(seg_n)) * TAU
		var mid_a := (a0 + a1) * 0.5
		if absf(wrapf(mid_a - PI, -PI, PI)) < 0.36 or absf(wrapf(mid_a - PI * 0.5, -PI, PI)) < 0.36:
			continue
		var p0 := Vector3(cos(a0) * fence_r, 0.0, sin(a0) * fence_r)
		var p1 := Vector3(cos(a1) * fence_r, 0.0, sin(a1) * fence_r)
		var w0 := IslandMath.PASTURE_POS + p0
		var w1 := IslandMath.PASTURE_POS + p1
		p0.y = IslandMath.get_base_height(w0.x, w0.z) - IslandMath.PASTURE_POS.y
		p1.y = IslandMath.get_base_height(w1.x, w1.z) - IslandMath.PASTURE_POS.y
		_add_cyl_mesh(root, p0 + Vector3(0.0, 0.55, 0.0), 0.08, 0.09, 1.15, 6, mats["wood"], true)
		var mid := (p0 + p1) * 0.5
		var seg_l := p0.distance_to(p1)
		var yaw := atan2(p1.x - p0.x, p1.z - p0.z)
		for rail_y in [0.42, 0.84]:
			var rail := _add_box_mesh(root, mid + Vector3(0.0, rail_y, 0.0), Vector3(0.08, 0.08, seg_l), mats["pier_wood"], false)
			rail.rotation.y = yaw
		var w_mid := IslandMath.PASTURE_POS + mid
		_add_box.call(w_mid.x, w_mid.z, 0.30, seg_l + 0.12, yaw, 1.35)

	var nest_p := Vector3(-4.0, 0.0, -7.5)
	_add_cyl_mesh(root, nest_p + Vector3(0.0, 0.22, 0.0), 1.45, 1.65, 0.44, 12, mats["pier_wood"], true)
	_add_cyl.call(IslandMath.PASTURE_POS + nest_p, 1.65, 1.4)
	var egg := MeshInstance3D.new()
	var em := SphereMesh.new()
	em.radius = 0.45; em.height = 1.15; em.radial_segments = 14; em.rings = 8
	egg.mesh = em; egg.material_override = mats["jade"]
	egg.position = nest_p + Vector3(0.0, 0.72, 0.0)
	root.add_child(egg)

	_add_interact.call({
		"id": "pasture_nest",
		"pos": IslandMath.PASTURE_POS + nest_p + Vector3(0.0, 0.5, 2.0),
		"radius": 3.8,
		"prompt": "按 [E] 轻触栖光巢中的夏日遗物",
		"type": "pasture",
	})

# ==============================================================================
# 4) 南湾 · 晴风海港 & 入海木栈桥 & 白帆船 (Harbor Town & Pier)
# ==============================================================================
func _build_harbor_town_and_pier() -> void:
	var root := Node3D.new()
	root.name = "HarborTownDistrict"
	root.position = IslandMath.TOWN_POS
	add_child(root)

	# 5 Varied Half-Timbered Anime Coastal Harbor Houses (mixed heights, double-tier inn, chimneys & awnings!)
	var cottages := [
		{"pos": Vector3(-13.8, 0.0, -5.5), "rot": 0.48, "w": 7.6, "d": 5.6, "h": 3.8, "tier": false, "slate": false, "label": "旧时杂货铺"},
		{"pos": Vector3(13.8, 0.0, -5.5), "rot": -0.48, "w": 8.0, "d": 5.8, "h": 4.2, "tier": true,  "slate": true,  "label": "海风茶馆"},
		{"pos": Vector3(-16.2, 0.0, 7.5), "rot": 1.18, "w": 7.0, "d": 5.2, "h": 3.5, "tier": false, "slate": true,  "label": "船匠工舍"},
		{"pos": Vector3(16.2, 0.0, 7.0), "rot": -1.18, "w": 7.4, "d": 5.4, "h": 3.9, "tier": true,  "slate": false, "label": "锚光旅社"},
		{"pos": Vector3(-8.8, 0.0, 15.2), "rot": 0.25, "w": 5.8, "d": 4.4, "h": 3.2, "tier": false, "slate": false, "label": "栈桥驿站"},
	]
	for c in cottages:
		var cp: Vector3 = c["pos"]
		var wp := IslandMath.TOWN_POS + cp
		cp.y = IslandMath.get_base_height(wp.x, wp.z) - IslandMath.TOWN_POS.y
		var rmat: Material = mats["acad_roof"] if bool(c["slate"]) else mats["town_roof"]
		_build_anime_building(root, cp, float(c["rot"]), float(c["w"]), float(c["d"]), float(c["h"]), mats["plaster"], rmat, bool(c["tier"]), str(c["label"]), true)

	for side: float in [-1.0, 1.0]:
		var sp := Vector3(side * 6.8, 0.0, 3.5)
		_build_market_stall(root, sp, -side * 0.22, side > 0.0)
		_add_box.call(IslandMath.TOWN_POS.x + sp.x, IslandMath.TOWN_POS.z + sp.z, 3.1, 1.6, -side * 0.22, 3.0)
		_build_courtyard_lantern(root, Vector3(side * 4.8, 0.0, -2.0))
		_build_courtyard_lantern(root, Vector3(side * 4.8, 0.0, 11.5))

	# Wooden Harbor Pier stretching 26m out over turquoise water with rope bollards & warm lanterns
	var pier := Node3D.new()
	pier.name = "HarborWoodenPier"
	add_child(pier)
	var pier_len := IslandMath.PIER_END_Z - IslandMath.PIER_START_Z
	var pier_mid_z := (IslandMath.PIER_START_Z + IslandMath.PIER_END_Z) * 0.5
	_add_box_mesh(pier, Vector3(0.0, IslandMath.PIER_Y - 0.14, pier_mid_z), Vector3(6.4, 0.28, pier_len + 2.0), mats["pier_wood"], true)
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(pier, Vector3(side * 3.12, IslandMath.PIER_Y + 0.04, pier_mid_z), Vector3(0.22, 0.16, pier_len + 2.0), mats["wood"], false)
	for z_i in range(6):
		var pz := lerpf(IslandMath.PIER_START_Z + 1.0, IslandMath.PIER_END_Z - 1.0, float(z_i) / 5.0)
		for side: float in [-1.0, 1.0]:
			_add_cyl_mesh(pier, Vector3(side * 2.85, IslandMath.PIER_Y - 1.6, pz), 0.20, 0.22, 4.2, 8, mats["wood"], true)
			_add_cyl_mesh(pier, Vector3(side * 2.85, IslandMath.PIER_Y + 0.34, pz), 0.16, 0.18, 0.68, 8, mats["wood"], true)
			_add_cyl.call(Vector3(side * 2.85, IslandMath.PIER_Y, pz), 0.24, 1.0)
			if z_i == 2 or z_i == 5:
				_build_courtyard_lantern(pier, Vector3(side * 2.85, IslandMath.PIER_Y, pz))

	_build_sailboat(pier, Vector3(-7.6, IslandMath.SEA_LEVEL, IslandMath.PIER_END_Z - 7.5), 0.35, 0.0)
	_build_sailboat(pier, Vector3(8.2, IslandMath.SEA_LEVEL, IslandMath.PIER_END_Z - 2.5), -0.45, 2.3)

func _build_coastal_lighthouse() -> void:
	var root := Node3D.new()
	root.name = "CoastalLighthouse"
	root.position = IslandMath.LIGHTHOUSE_POS
	add_child(root)

	# Sculpted Octagonal Coastal Lighthouse (masonry base + arched porch + tapered striped shaft + iron gallery + glass lantern)
	_add_cyl_mesh(root, Vector3(0.0, 1.5, 0.0), 2.9, 3.3, 3.0, 8, mats["dark_stone"], true).rotation.y = PI / 8.0
	_add_box_mesh(root, Vector3(0.0, 1.35, 2.85), Vector3(1.8, 2.5, 1.2), mats["stone"], true)
	_add_box_mesh(root, Vector3(0.0, 1.15, 3.48), Vector3(1.1, 2.0, 0.12), mats["wood"], false)
	var seg_h := 2.4
	for i in range(5):
		var r_bot := lerpf(2.35, 1.48, float(i) / 5.0)
		var r_top := lerpf(2.35, 1.48, float(i + 1) / 5.0)
		var mat_s: Material = mats["plaster"] if (i % 2 == 0) else mats["red_stripe"]
		_add_cyl_mesh(root, Vector3(0.0, 3.0 + float(i) * seg_h + seg_h * 0.5, 0.0), r_top, r_bot, seg_h, 12, mat_s, true)
	# Small recessed porthole windows on shaft
	for wy in [5.4, 9.8]:
		_add_box_mesh(root, Vector3(0.0, wy, 2.15 if wy < 7.0 else 1.80), Vector3(0.56, 0.88, 0.14), mats["window"], false)
	# Cantilevered iron gallery deck & railings
	_add_cyl_mesh(root, Vector3(0.0, 15.2, 0.0), 2.35, 1.75, 0.48, 12, mats["iron"], true)
	for k in range(8):
		var a := float(k) * (TAU / 8.0)
		_add_cyl_mesh(root, Vector3(cos(a) * 2.18, 15.9, sin(a) * 2.18), 0.05, 0.05, 0.95, 6, mats["iron"], false)
	var gal_r := MeshInstance3D.new()
	var grm := TorusMesh.new(); grm.inner_radius = 2.12; grm.outer_radius = 2.22; grm.rings = 24; grm.ring_segments = 6
	gal_r.mesh = grm; gal_r.material_override = mats["iron"]
	gal_r.position = Vector3(0.0, 16.38, 0.0)
	root.add_child(gal_r)

	# Lantern room with 8 dark iron mullions + copper cupola dome
	_add_cyl_mesh(root, Vector3(0.0, 16.5, 0.0), 1.18, 1.18, 2.2, 12, mats["lantern"], false)
	for k in range(8):
		var a := float(k) * (TAU / 8.0)
		_add_cyl_mesh(root, Vector3(cos(a) * 1.32, 16.5, sin(a) * 1.32), 0.06, 0.06, 2.3, 6, mats["iron"], true)
	_add_cyl_mesh(root, Vector3(0.0, 18.4, 0.0), 0.10, 1.62, 1.85, 12, mats["red_stripe"], true)
	_add_cyl_mesh(root, Vector3(0.0, 19.7, 0.0), 0.03, 0.06, 1.1, 6, mats["brass"], false)
	_add_cyl.call(IslandMath.LIGHTHOUSE_POS, 3.2, 19.5)

	_lighthouse_beam = Node3D.new()
	_lighthouse_beam.position = Vector3(0.0, 16.5, 0.0)
	root.add_child(_lighthouse_beam)
	# Soft volumetric lighthouse searchlight cone: narrow 0.38m source inside lantern expanding smoothly to 5.4m over 42m!
	var b_mi := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.38; bm.bottom_radius = 5.4; bm.height = 42.0; bm.radial_segments = 24; bm.rings = 6; bm.cap_top = false; bm.cap_bottom = false
	b_mi.mesh = bm
	_lighthouse_beam_mat = ShaderMaterial.new()
	_lighthouse_beam_mat.shader = load("res://assets/shaders/lighthouse_beam.gdshader")
	_lighthouse_beam_mat.set_shader_parameter("beam_color", Color(1.0, 0.88, 0.56))
	_lighthouse_beam_mat.set_shader_parameter("intensity", 0.58)
	_lighthouse_beam_mat.set_shader_parameter("edge_power", 2.2)
	_lighthouse_beam_mat.set_shader_parameter("length_power", 2.3)
	b_mi.material_override = _lighthouse_beam_mat
	# -PI/2 around X puts +Y (top_radius=0.38, UV.y=0) at z=0 inside lantern room and -Y (bottom_radius=5.4, UV.y=1) out at z=+42m!
	b_mi.position = Vector3(0.0, 0.0, 21.0)
	b_mi.rotation.x = -PI * 0.5
	b_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lighthouse_beam.add_child(b_mi)
	_attach_lantern_halo(root, Vector3(0.0, 16.5, 0.0), 5.6)

# ==============================================================================
# 4A) Two Expansive Scenic Peninsulas + Landmarks on All 4 Outer Archipelago Islands!
# ==============================================================================
func _build_peninsulas_and_outer_isles() -> void:
	var root := Node3D.new()
	root.name = "ArchipelagoLandmarks"
	add_child(root)

	# 1) SW Peninsula · 望潮古遗迹岬角 (Weathered Chalk Archway Ruins + Broken Colonnade + Ancient Compass Altar)
	var rc := Node3D.new()
	rc.position = IslandMath.RUINS_CAPE_POS
	rc.position.y = IslandMath.get_base_height(rc.position.x, rc.position.z)
	root.add_child(rc)
	_add_cyl_mesh(rc, Vector3(0.0, 0.22, 0.0), 7.5, 8.2, 0.44, 8, mats["stone"], false)
	IslandMath.register_circle_deck(rc.position, 8.0, rc.position.y + 0.44)
	for k in range(6):
		var a := float(k) * (TAU / 6.0) + 0.2
		var ch := 5.2 if k % 2 == 0 else (3.1 if k == 1 else 4.2)
		var cp := Vector3(cos(a) * 6.4, ch * 0.5, sin(a) * 6.4)
		_add_cyl_mesh(rc, cp, 0.42, 0.48, ch, 10, mats["marble"], true)
		_add_cyl.call(rc.position + Vector3(cp.x, 0.0, cp.z), 0.55, ch)
	# Grand twin-pillar ruin arch facing the sunset ocean (with pillar & central altar collisions!)
	for s: float in [-1.0, 1.0]:
		_add_box_mesh(rc, Vector3(s * 2.8, 3.4, -3.5), Vector3(0.95, 6.8, 0.95), mats["stone"], true)
		_add_cyl.call(rc.position + Vector3(s * 2.8, 0.0, -3.5), 0.72, 7.0)
	_add_box_mesh(rc, Vector3(0.0, 6.9, -3.5), Vector3(7.2, 0.95, 1.15), mats["marble"], true)
	_add_cyl_mesh(rc, Vector3(0.0, 1.1, 0.0), 1.05, 1.35, 1.6, 8, mats["dark_stone"], true)
	_add_cyl_mesh(rc, Vector3(0.0, 2.5, 0.0), 0.14, 0.46, 1.5, 6, mats["jade"], false)
	_add_cyl.call(rc.position, 1.5, 3.5)

	# 2) NE Peninsula · 蓝花楹星谷 (Scenic Cliffside Timber Belvedere Pavilion & Hanging Lanterns)
	var jv := Node3D.new()
	jv.position = IslandMath.JACARANDA_VALE_POS
	jv.position.y = IslandMath.get_base_height(jv.position.x, jv.position.z)
	root.add_child(jv)
	_build_anime_building(jv, Vector3(0.0, 0.0, 0.0), -0.75, 8.6, 6.2, 3.8, mats["plaster"], mats["acad_roof"], false, "星谷观风亭", true)
	_build_courtyard_lantern(jv, Vector3(-5.2, 0.0, 4.8))
	_build_courtyard_lantern(jv, Vector3(5.2, 0.0, 4.2))

	# 3) Outer Isle 0 · 西海星礁 (-215, -102): Ancient Celestial Stone Circle & Leaning Prism Obelisk
	var west_p := Vector3(-215.0, 0.0, -102.0)
	west_p.y = IslandMath.get_base_height(west_p.x, west_p.z)
	var wi := Node3D.new()
	wi.position = west_p
	root.add_child(wi)
	var ob := _add_cyl_mesh(wi, Vector3(0.0, 6.5, 0.0), 0.55, 1.65, 13.5, 6, mats["dark_stone"], true)
	ob.rotation_degrees = Vector3(6.0, 0.0, -8.0)
	_add_cyl.call(west_p, 1.85, 14.0)
	var ob_gem := _add_cyl_mesh(wi, Vector3(-0.9, 13.4, 0.6), 0.12, 0.65, 2.2, 6, mats["jade"], false)
	ob_gem.rotation_degrees = Vector3(6.0, 0.0, -8.0)
	for k in range(5):
		var a := float(k) * (TAU / 5.0)
		var sp_off := Vector3(cos(a) * 8.5, 0.0, sin(a) * 8.5)
		var py := IslandMath.get_base_height(west_p.x + sp_off.x, west_p.z + sp_off.z)
		_add_box_mesh(wi, Vector3(sp_off.x, (py - west_p.y) + 2.1, sp_off.z), Vector3(1.1, 5.2, 0.8), mats["stone"], true)
		_add_cyl.call(Vector3(west_p.x + sp_off.x, py, west_p.z + sp_off.z), 0.85, 5.0)

	# 4) Outer Isle 1 · 东海樱岛 (220, -82): Sakura Cliffside Shrine Pavilion & Lantern Steps
	var east_p := Vector3(220.0, 0.0, -82.0)
	east_p.y = IslandMath.get_base_height(east_p.x, east_p.z)
	var ei := Node3D.new()
	ei.position = east_p
	root.add_child(ei)
	_build_anime_building(ei, Vector3(0.0, 0.0, -5.0), 0.45, 9.2, 6.4, 4.0, mats["plaster"], mats["town_roof"], true, "樱岛观海亭", false)
	_build_courtyard_lantern(ei, Vector3(-4.5, 0.0, 3.5))
	_build_courtyard_lantern(ei, Vector3(4.5, 0.0, 3.5))

	# 5) Outer Isle 2 · 北海观风屿 (18, -242): Northern Wind Bell-Tower & High Takeoff Deck
	var north_p := Vector3(18.0, 0.0, -242.0)
	north_p.y = IslandMath.get_base_height(north_p.x, north_p.z)
	var ni := Node3D.new()
	ni.position = north_p
	root.add_child(ni)
	_add_cyl_mesh(ni, Vector3(0.0, 8.5, 0.0), 2.4, 3.4, 17.0, 8, mats["stone"], true)
	_add_cyl_mesh(ni, Vector3(0.0, 18.2, 0.0), 1.5, 1.5, 3.2, 8, mats["lantern"], false)
	_add_cyl_mesh(ni, Vector3(0.0, 21.4, 0.0), 0.14, 2.8, 3.6, 8, mats["acad_roof"], true)
	_add_cyl.call(north_p, 3.6, 22.0)
	_add_box_mesh(ni, Vector3(0.0, 0.4, 9.5), Vector3(7.5, 0.6, 11.0), mats["pier_wood"], true)
	IslandMath.register_deck(north_p + Vector3(0.0, 0.0, 9.5), 3.75, 5.5, 0.0, north_p.y + 0.70)
	_add_interact.call({
		"id": "north_bell_tower",
		"pos": north_p + Vector3(0.0, 1.0, 4.5),
		"radius": 4.2,
		"prompt": "按 [E] 敲响北海守风古钟（惊起海鸥群）",
		"type": "bell",
	})

	# 6) Outer Isle 3 · 南洋雾礁 (-118, 218): Southern Sea-Arch Beacon & Dock
	var south_p := Vector3(-118.0, 0.0, 218.0)
	south_p.y = IslandMath.get_base_height(south_p.x, south_p.z)
	var si := Node3D.new()
	si.position = south_p
	root.add_child(si)
	_build_anime_building(si, Vector3(0.0, 0.0, 0.0), 2.6, 7.6, 5.4, 3.6, mats["plaster"], mats["acad_roof"], false, "南洋守雾站", true)
	_build_courtyard_lantern(si, Vector3(4.2, 0.0, -4.5))
	_build_courtyard_lantern(si, Vector3(-4.2, 0.0, -4.5))

# ==============================================================================
# 4A2) Cliffside Silver Waterfall + European Stone Arch Bridge + SW Timber Suspension Bridge
# ==============================================================================
func _build_waterfall_arch_and_suspension_bridge() -> void:
	var root := Node3D.new()
	root.name = "WaterfallsAndBridges"
	add_child(root)

	# 1) Ground-Hugging Cascading Brook flowing smoothly down the East Academy hillside (x = 22.5, z = 14 -> 31, ZERO floating white slab!)
	var brook_st := SurfaceTool.new()
	brook_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b_segs := 16
	for si in range(b_segs):
		var t0 := float(si) / float(b_segs)
		var t1 := float(si + 1) / float(b_segs)
		var z0 := lerpf(13.5, 31.5, t0)
		var z1 := lerpf(13.5, 31.5, t1)
		var w0 := lerpf(1.4, 2.2, t0)
		var w1 := lerpf(1.4, 2.2, t1)
		var y0 := IslandMath.get_base_height(22.5, z0) + 0.16
		var y1 := IslandMath.get_base_height(22.5, z1) + 0.16
		var p00 := Vector3(22.5 - w0, y0, z0); var p10 := Vector3(22.5 + w0, y0, z0)
		var p01 := Vector3(22.5 - w1, y1, z1); var p11 := Vector3(22.5 + w1, y1, z1)
		brook_st.set_uv(Vector2(0.0, t0 * 4.0)); brook_st.add_vertex(p00)
		brook_st.set_uv(Vector2(1.0, t0 * 4.0)); brook_st.add_vertex(p10)
		brook_st.set_uv(Vector2(0.0, t1 * 4.0)); brook_st.add_vertex(p01)
		brook_st.set_uv(Vector2(1.0, t0 * 4.0)); brook_st.add_vertex(p10)
		brook_st.set_uv(Vector2(1.0, t1 * 4.0)); brook_st.add_vertex(p11)
		brook_st.set_uv(Vector2(0.0, t1 * 4.0)); brook_st.add_vertex(p01)
	brook_st.generate_normals()
	var wf_mi := MeshInstance3D.new()
	wf_mi.mesh = brook_st.commit()
	var brook_mat := StandardMaterial3D.new()
	brook_mat.albedo_color = Color(0.36, 0.78, 0.84, 0.76)
	brook_mat.roughness = 0.14
	brook_mat.metallic = 0.05
	brook_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wf_mi.material_override = brook_mat
	wf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wf_mi)

	var wf_bot := Vector3(22.5, IslandMath.get_base_height(22.5, 29.0) - 0.1, 29.0)
	# Soft turquoise spring pool at the foot of the hillside brook
	var pool := _add_cyl_mesh(root, wf_bot + Vector3(0.0, 0.12, 1.8), 4.2, 4.6, 0.16, 18, brook_mat, false)
	pool.scale.y = 0.4
	var mist_p := GPUParticles3D.new()
	mist_p.amount = 24; mist_p.lifetime = 1.6
	mist_p.position = wf_bot + Vector3(0.0, 0.6, 1.2)
	var ppm := ParticleProcessMaterial.new()
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	ppm.emission_sphere_radius = 2.2
	ppm.direction = Vector3(0.0, 1.0, 0.25)
	ppm.spread = 45.0
	ppm.initial_velocity_min = 0.8; ppm.initial_velocity_max = 2.1
	ppm.gravity = Vector3(0.0, -0.8, 0.0)
	ppm.scale_min = 0.22; ppm.scale_max = 0.48
	mist_p.process_material = ppm
	var ms := SphereMesh.new(); ms.radius = 0.22; ms.height = 0.40; ms.radial_segments = 6; ms.rings = 4
	var msm := StandardMaterial3D.new()
	msm.albedo_color = Color(0.92, 0.98, 1.0, 0.36)
	msm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	msm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ms.material = msm
	mist_p.draw_pass_1 = ms
	root.add_child(mist_p)

	# Charming European Stone Arch Footbridge spanning below the waterfall pool (per-segment curved walkable decks — zero bridge clipping!)
	var br_pos := wf_bot + Vector3(0.0, 0.3, 4.8)
	var br := Node3D.new()
	br.position = br_pos
	root.add_child(br)
	for seg in range(7):
		var t := float(seg) / 6.0
		var bx := lerpf(-4.2, 4.2, t)
		var by := sin(t * PI) * 1.15
		var tilt := cos(t * PI) * 0.34
		var slab := _add_box_mesh(br, Vector3(bx, by + 0.35, 0.0), Vector3(1.58, 0.32, 3.0), mats["stone"], true)
		slab.rotation.z = tilt
		# Register exact curved surface height for each arch segment so walking over the bridge is buttery smooth!
		IslandMath.register_deck(br_pos + Vector3(bx, 0.0, 0.0), 0.92, 1.48, 0.0, br_pos.y + by + 0.52)
		for rz in [-1.38, 1.38]:
			var para := _add_box_mesh(br, Vector3(bx, by + 0.88, rz), Vector3(1.55, 0.72, 0.26), mats["marble"], true)
			para.rotation.z = tilt
			_add_box.call(br_pos.x + bx, br_pos.z + rz, 1.56, 0.32, 0.0, 2.2)
	for pier_x in [-3.8, 3.8]:
		_add_box_mesh(br, Vector3(pier_x, -0.35, 0.0), Vector3(1.4, 1.8, 3.2), mats["dark_stone"], true)

	# 2) Scenic Timber & Rope Suspension Bridge linking Westwind Forge -> SW Ruins Cape!
	var sb_p0 := IslandMath.FORGE_POS + Vector3(-9.5, 0.2, 11.5)
	sb_p0.y = IslandMath.get_base_height(sb_p0.x, sb_p0.z) + 0.3
	var sb_p1 := IslandMath.RUINS_CAPE_POS + Vector3(11.0, 0.2, -10.0)
	sb_p1.y = IslandMath.get_base_height(sb_p1.x, sb_p1.z) + 0.3
	var sb_dir := (sb_p1 - sb_p0)
	var sb_len := Vector2(sb_dir.x, sb_dir.z).length()
	var sb_yaw := atan2(sb_dir.x, sb_dir.z)
	var plank_n := 22
	for pi in range(plank_n):
		var t := float(pi) / float(plank_n - 1)
		var pp := sb_p0.lerp(sb_p1, t)
		pp.y = maxf(pp.y - sin(t * PI) * 1.35, IslandMath.get_base_height(pp.x, pp.z) + 0.45)
		var pl := _add_box_mesh(root, pp, Vector3(2.8, 0.16, (sb_len / float(plank_n)) * 0.92), mats["pier_wood"], true)
		pl.rotation.y = sb_yaw
		IslandMath.register_deck(pp, 1.45, (sb_len / float(plank_n)) * 0.65, sb_yaw, pp.y + 0.08)
		if pi % 4 == 0 or pi == plank_n - 1:
			var side_v := Vector3(cos(sb_yaw), 0.0, -sin(sb_yaw))
			for s: float in [-1.0, 1.0]:
				_add_cyl_mesh(root, pp + side_v * (s * 1.32) + Vector3(0.0, 0.65, 0.0), 0.08, 0.09, 1.35, 6, mats["wood"], true)

# ==============================================================================
# 4A3) Harbor Shipyard Progressive Revival (Feiying's Voyage Ship grows 0..6 as Echoes awaken!)
# ==============================================================================
func _build_harbor_shipyard_revival() -> void:
	var sy := Node3D.new()
	sy.name = "HarborVoyageShipyard"
	sy.position = Vector3(14.5, IslandMath.SEA_LEVEL + 0.25, IslandMath.PIER_START_Z + 11.5)
	sy.rotation.y = -0.35
	add_child(sy)

	_shipyard_stages.clear()
	_add_box.call(sy.position.x, sy.position.z, 4.1, 11.0, sy.rotation.y, 4.5)
	# Stage 0 (Always visible): Timber dry-dock keel cradle
	var st0 := Node3D.new(); sy.add_child(st0); _shipyard_stages.append(st0)
	_add_box_mesh(st0, Vector3(0.0, 0.20, 0.0), Vector3(0.55, 0.40, 10.5), mats["wood"], true)
	for kz in [-3.6, -1.2, 1.2, 3.6]:
		_add_box_mesh(st0, Vector3(0.0, 0.45, kz), Vector3(2.8, 0.22, 0.28), mats["pier_wood"], false)

	# Stage 1 (1 Echo): Sculpted hull & lower deck
	var st1 := Node3D.new(); st1.visible = false; sy.add_child(st1); _shipyard_stages.append(st1)
	_add_box_mesh(st1, Vector3(0.0, 0.95, 0.0), Vector3(3.6, 1.45, 10.2), mats["pier_wood"], true)
	_add_box_mesh(st1, Vector3(0.0, 1.72, 0.0), Vector3(3.85, 0.22, 10.6), mats["wood"], true)

	# Stage 2 (2 Echoes): Aft captain's cabin with warm glowing windows
	var st2 := Node3D.new(); st2.visible = false; sy.add_child(st2); _shipyard_stages.append(st2)
	_add_box_mesh(st2, Vector3(0.0, 2.55, -3.1), Vector3(3.1, 1.6, 3.4), mats["plaster"], true)
	_add_box_mesh(st2, Vector3(0.0, 2.65, -4.82), Vector3(1.8, 0.85, 0.12), mats["window"], false)
	_add_box_mesh(st2, Vector3(0.0, 3.45, -3.1), Vector3(3.4, 0.22, 3.7), mats["acad_roof"], true)

	# Stage 3 (3 Echoes): Twin tall masts & bowsprit
	var st3 := Node3D.new(); st3.visible = false; sy.add_child(st3); _shipyard_stages.append(st3)
	_add_cyl_mesh(st3, Vector3(0.0, 5.4, 1.2), 0.12, 0.18, 9.2, 8, mats["wood"], true)
	_add_cyl_mesh(st3, Vector3(0.0, 4.4, -2.0), 0.10, 0.15, 7.2, 8, mats["wood"], true)
	var bow := _add_cyl_mesh(st3, Vector3(0.0, 2.2, 6.2), 0.07, 0.14, 3.4, 8, mats["wood"], true)
	bow.rotation.x = 1.25

	# Stage 4 (4 Echoes): Billowing main white sails!
	var st4 := Node3D.new(); st4.visible = false; sy.add_child(st4); _shipyard_stages.append(st4)
	_add_box_mesh(st4, Vector3(0.0, 6.0, 1.45), Vector3(4.8, 4.4, 0.10), mats["sail"], true)
	_add_box_mesh(st4, Vector3(0.0, 4.9, -1.78), Vector3(3.6, 3.2, 0.10), mats["sail"], true)

	# Stage 5 (5+ Echoes): Golden anchor-light prow lantern & festive pennant banner!
	var st5 := Node3D.new(); st5.visible = false; sy.add_child(st5); _shipyard_stages.append(st5)
	_add_box_mesh(st5, Vector3(0.0, 10.2, 1.2), Vector3(0.08, 0.55, 1.8), mats["awning_teal"], false)
	_add_box_mesh(st5, Vector3(0.0, 2.9, 7.4), Vector3(0.45, 0.58, 0.45), mats["lantern"], false)

	# 6 Festive Harbor Revival Lanterns along the bay that light up one by one per Echo!
	_revival_lanterns.clear()
	var rev_pts := [
		IslandMath.TOWN_POS + Vector3(-10.0, 0.0, 12.5),
		IslandMath.TOWN_POS + Vector3(10.0, 0.0, 12.5),
		IslandMath.TOWN_POS + Vector3(-11.5, 0.0, 1.0),
		IslandMath.TOWN_POS + Vector3(11.5, 0.0, 1.0),
		IslandMath.ACADEMY_POS + Vector3(-9.5, 0.0, 6.0),
		IslandMath.ACADEMY_POS + Vector3(9.5, 0.0, 6.0),
	]
	for rp in rev_pts:
		var p: Vector3 = rp
		p.y = IslandMath.get_ground_height(p.x, p.z, p.y + 4.0)
		var holder := Node3D.new()
		holder.position = p
		holder.visible = false
		add_child(holder)
		_build_courtyard_lantern(holder, Vector3.ZERO, false)
		_revival_lanterns.append(holder)

# ==============================================================================
# 4B) Lived-In Coastal Life Props (Barrels, Crates, Benches, Café Parasols, Bunting Flags, Signposts) & Dusk/Night Warm Lamps
# ==============================================================================
func _build_coastal_life_props() -> void:
	var props := Node3D.new()
	props.name = "CoastalLifeProps"
	add_child(props)

	# 1) Harbor Pier & Town Cargo Barrels + Crates (lived-in maritime atmosphere!)
	var cargo_spots := [
		IslandMath.TOWN_POS + Vector3(-9.2, 0.0, 11.8),
		IslandMath.TOWN_POS + Vector3(10.8, 0.0, 10.6),
		IslandMath.TOWN_POS + Vector3(-11.5, 0.0, -0.5),
		IslandMath.FORGE_POS + Vector3(5.2, 0.0, 2.5),
		Vector3(-2.1, IslandMath.PIER_Y, IslandMath.PIER_START_Z + 5.0),
		Vector3(2.2, IslandMath.PIER_Y, IslandMath.PIER_END_Z - 4.0),
	]
	for i in range(cargo_spots.size()):
		var p: Vector3 = cargo_spots[i]
		if p.z < IslandMath.PIER_START_Z:
			p.y = IslandMath.get_ground_height(p.x, p.z, p.y + 4.0)
		var g := Node3D.new()
		g.position = p
		g.rotation.y = float(i) * 1.15
		props.add_child(g)
		_add_box_mesh(g, Vector3(0.0, 0.42, 0.0), Vector3(0.84, 0.84, 0.84), mats["pier_wood"], true)
		_add_box_mesh(g, Vector3(0.74, 0.34, 0.25), Vector3(0.68, 0.68, 0.68), mats["wood"], true)
		_add_cyl_mesh(g, Vector3(-0.62, 0.46, 0.34), 0.30, 0.32, 0.92, 10, mats["wood"], true)
		_add_cyl_mesh(g, Vector3(-0.62, 0.72, 0.34), 0.32, 0.32, 0.07, 10, mats["iron"], false)
		_add_cyl_mesh(g, Vector3(-0.62, 0.22, 0.34), 0.33, 0.33, 0.07, 10, mats["iron"], false)
		_add_cyl.call(p, 1.05, 1.2)

	# 2) Wooden Sea-View Benches at Academy Overlook & Harbor Promenade
	var benches := [
		[IslandMath.ACADEMY_POS + Vector3(-5.0, 0.0, 9.2), 0.15],
		[IslandMath.ACADEMY_POS + Vector3(5.0, 0.0, 9.2), -0.15],
		[IslandMath.TOWN_POS + Vector3(-5.5, 0.0, 14.5), 0.35],
		[IslandMath.TOWN_POS + Vector3(6.2, 0.0, 14.2), -0.35],
	]
	for bspec in benches:
		var bp: Vector3 = bspec[0]
		bp.y = IslandMath.get_ground_height(bp.x, bp.z, bp.y + 4.0)
		var bn := Node3D.new()
		bn.position = bp
		bn.rotation.y = float(bspec[1])
		props.add_child(bn)
		_add_box_mesh(bn, Vector3(0.0, 0.46, 0.0), Vector3(1.95, 0.10, 0.56), mats["pier_wood"], true)
		var back := _add_box_mesh(bn, Vector3(0.0, 0.82, -0.24), Vector3(1.95, 0.44, 0.08), mats["pier_wood"], true)
		back.rotation.x = -0.16
		for sx in [-0.78, 0.78]:
			_add_box_mesh(bn, Vector3(sx, 0.24, 0.0), Vector3(0.10, 0.48, 0.52), mats["iron"], false)
		_add_box.call(bp.x, bp.z, 2.0, 0.68, float(bspec[1]), 1.15)
		_add_interact.call({
			"id": "bench_view_" + str(bp.x) + "_" + str(bp.z),
			"pos": bp,
			"radius": 2.6,
			"prompt": "按 [E] 坐下观海看日落",
			"type": "bench",
			"yaw": float(bspec[1]) + PI,
		})

	# 3) Seaside Café Parasol Tables outside "海风茶馆"
	for side_off: Vector3 in [Vector3(9.4, 0.0, -1.8), Vector3(10.8, 0.0, 2.2)]:
		var tp: Vector3 = IslandMath.TOWN_POS + side_off
		tp.y = IslandMath.get_ground_height(tp.x, tp.z, tp.y + 4.0)
		var tn := Node3D.new()
		tn.position = tp
		props.add_child(tn)
		_add_cyl_mesh(tn, Vector3(0.0, 0.42, 0.0), 0.07, 0.12, 0.84, 8, mats["iron"], false)
		_add_cyl_mesh(tn, Vector3(0.0, 0.86, 0.0), 0.72, 0.72, 0.07, 12, mats["pier_wood"], true)
		_add_cyl_mesh(tn, Vector3(0.0, 1.90, 0.0), 0.04, 0.05, 2.2, 6, mats["wood"], false)
		_add_cyl_mesh(tn, Vector3(0.0, 2.95, 0.0), 0.12, 1.48, 0.55, 8, mats["awning_teal"], true)
		_add_cyl.call(tp, 0.85, 2.4)

	# 4) Festive Overhead Harbor Bunting Garland (curved rope + alternating coastal pennant flags!)
	var p_left := IslandMath.TOWN_POS + Vector3(-11.0, 4.4, -1.5)
	var p_right := IslandMath.TOWN_POS + Vector3(11.0, 4.4, -1.5)
	var flag_mats := [mats["awning_teal"], mats["sail"], mats["awning_warm"], mats["flower_gold"]]
	for fi in range(13):
		var t := float(fi) / 12.0
		var fp := p_left.lerp(p_right, t)
		fp.y -= sin(t * PI) * 1.15
		var flag := _add_box_mesh(props, fp, Vector3(0.42, 0.52, 0.04), flag_mats[fi % flag_mats.size()], false)
		flag.rotation.z = (t - 0.5) * 0.35

	# 5) Wooden Directional Signposts at Harbor Square & Crossroads
	for sg_p in [IslandMath.TOWN_POS + Vector3(-3.8, 0.0, -10.5), IslandMath.ACADEMY_POS + Vector3(4.5, 0.0, 12.8)]:
		var sp: Vector3 = sg_p
		sp.y = IslandMath.get_ground_height(sp.x, sp.z, sp.y + 4.0)
		var sn := Node3D.new()
		sn.position = sp
		props.add_child(sn)
		_add_cyl_mesh(sn, Vector3(0.0, 1.25, 0.0), 0.08, 0.10, 2.5, 6, mats["wood"], true)
		_add_cyl.call(sp, 0.30, 2.5)
		var arm1 := _add_box_mesh(sn, Vector3(0.32, 2.15, 0.0), Vector3(0.95, 0.22, 0.06), mats["pier_wood"], false)
		arm1.rotation.y = 0.25
		var arm2 := _add_box_mesh(sn, Vector3(-0.30, 1.80, 0.0), Vector3(0.88, 0.22, 0.06), mats["pier_wood"], false)
		arm2.rotation.y = -0.35

	# 6) Warm Dusk/Night Amber Point Lights across Harbor, Staircase, Spire & Lighthouse (shadow_enabled=false for 120 FPS!)
	var lamp_positions := [
		IslandMath.ACADEMY_POS + Vector3(0.0, 4.5, -5.0),
		IslandMath.ACADEMY_POS + Vector3(11.8, 21.0, -17.5),
		Vector3(0.0, 8.2, 18.0),
		IslandMath.TOWN_POS + Vector3(-6.0, 3.6, 2.0),
		IslandMath.TOWN_POS + Vector3(6.0, 3.6, 2.0),
		IslandMath.TOWN_POS + Vector3(0.0, 3.5, 13.0),
		Vector3(0.0, IslandMath.PIER_Y + 3.2, IslandMath.PIER_END_Z - 6.0),
		IslandMath.LIGHTHOUSE_POS + Vector3(0.0, 17.0, 0.0),
	]
	_night_lights.clear()
	for lp in lamp_positions:
		var ol := OmniLight3D.new()
		ol.position = lp
		ol.light_color = Color(1.0, 0.78, 0.44)
		ol.light_energy = 0.0
		ol.omni_range = 18.0
		ol.omni_attenuation = 1.4
		ol.shadow_enabled = false
		ol.visible = false
		props.add_child(ol)
		_night_lights.append(ol)

# ==============================================================================
# Unified Clear-Zone Exclusion Helper (prevents trees/rocks/shrubs clipping bridges, waterfalls, ruins or landmarks!)
# ==============================================================================
func _dist_to_seg_2d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)

func _is_in_clear_zone(x: float, z: float, extra: float = 0.0) -> bool:
	var p := Vector2(x, z)
	if p.distance_to(Vector2(IslandMath.ACADEMY_POS.x, IslandMath.ACADEMY_POS.z)) < 24.0 + extra: return true
	if p.distance_to(Vector2(IslandMath.FORGE_POS.x, IslandMath.FORGE_POS.z)) < 17.5 + extra: return true
	if p.distance_to(Vector2(IslandMath.PASTURE_POS.x, IslandMath.PASTURE_POS.z)) < 18.5 + extra: return true
	if p.distance_to(Vector2(IslandMath.TOWN_POS.x, IslandMath.TOWN_POS.z)) < 24.0 + extra: return true
	if p.distance_to(Vector2(IslandMath.LIGHTHOUSE_POS.x, IslandMath.LIGHTHOUSE_POS.z)) < 12.0 + extra: return true
	if p.distance_to(Vector2(IslandMath.RUINS_CAPE_POS.x, IslandMath.RUINS_CAPE_POS.z)) < 16.5 + extra: return true
	if p.distance_to(Vector2(IslandMath.JACARANDA_VALE_POS.x, IslandMath.JACARANDA_VALE_POS.z)) < 15.0 + extra: return true
	# Central Grand Staircase Promenade
	if absf(x) < 8.2 + extra and z > -16.0 and z < 76.0: return true
	# East Cliff Waterfall, Mist Pool & Stone Arch Footbridge corridor
	if x > 13.5 - extra and x < 31.5 + extra and z > 10.0 - extra and z < 41.0 + extra: return true
	# SW Suspension Bridge corridor (Westwind Forge <-> SW Ruins Cape)
	if _dist_to_seg_2d(p, Vector2(IslandMath.FORGE_POS.x - 9.5, IslandMath.FORGE_POS.z + 11.5), Vector2(IslandMath.RUINS_CAPE_POS.x + 11.0, IslandMath.RUINS_CAPE_POS.z - 10.0)) < 6.5 + extra:
		return true
	# Outer Archipelago Landmarks
	for isle in IslandMath.SATELLITE_ISLES:
		if p.distance_to(isle["pos"] as Vector2) < 15.0 + extra:
			return true
	return false

# ==============================================================================
# 5) Faceted Anime Coastal Sea-Cliff Boulders & Mossy Trail Rocks (with Collisions & Clear-Zone Check!)
# ==============================================================================
func _build_coastal_rocks_and_cliffs() -> void:
	var rock_mesh := _build_faceted_boulder_mesh()
	var rock_xforms: Array[Transform3D] = []

	# A) Dramatic rocky sea-stacks & cliff-foot boulders ringing the main island coast
	for i in range(95):
		var a := (float(i) / 95.0) * TAU + IslandMath.hash2d(float(i), 5.3) * 0.08
		var r := 68.0 + IslandMath.hash2d(float(i), 17.1) * 42.0
		var rx := cos(a) * r
		var rz := sin(a) * r + 6.0
		if absf(rx) < 20.0 and rz > 60.0: continue
		if _is_in_clear_zone(rx, rz, 2.0): continue
		var ry := IslandMath.get_base_height(rx, rz)
		if ry < -1.8 or ry > 12.0:
			continue
		var sx := 1.8 + IslandMath.hash2d(float(i), 29.7) * 3.4
		var sy := 1.2 + IslandMath.hash2d(float(i), 37.3) * 2.4
		var sz := 1.6 + IslandMath.hash2d(float(i), 43.9) * 3.0
		var rot := Basis(Vector3.UP, IslandMath.hash2d(float(i), 51.1) * TAU) * Basis(Vector3.RIGHT, (IslandMath.hash2d(float(i), 61.7) - 0.5) * 0.35)
		rock_xforms.append(Transform3D(rot.scaled(Vector3(sx, sy, sz)), Vector3(rx, ry - sy * 0.32, rz)))
		if ry > 0.3:
			_add_cyl.call(Vector3(rx, ry, rz), maxf(sx, sz) * 0.62, sy * 1.1)

	# B) Craggy sea-cliffs & shoreline reefs around all 4 satellite islands
	for isle in IslandMath.SATELLITE_ISLES:
		var ip: Vector2 = isle["pos"]
		var ir: float = float(isle["r"])
		for k in range(16):
			var ka := (float(k) / 16.0) * TAU + IslandMath.hash2d(float(k), ip.x) * 0.25
			var kr := ir * (0.52 + IslandMath.hash2d(float(k), ip.y) * 0.46)
			var rx := ip.x + cos(ka) * kr
			var rz := ip.y + sin(ka) * kr
			if _is_in_clear_zone(rx, rz, 1.5): continue
			var ry := IslandMath.get_base_height(rx, rz)
			if ry < -2.2:
				continue
			var sc := 2.4 + IslandMath.hash2d(float(k), ip.x + 11.0) * 4.2
			var rot := Basis(Vector3.UP, ka * 1.7)
			rock_xforms.append(Transform3D(rot.scaled(Vector3(sc, sc * 0.85, sc * 0.92)), Vector3(rx, ry - sc * 0.30, rz)))
			if ry > 0.3:
				_add_cyl.call(Vector3(rx, ry, rz), sc * 0.62, sc * 0.95)

	# C) Accent mossy boulders flanking hillside trails & cliff ledges on main island
	for i in range(42):
		var a := IslandMath.hash2d(float(i), 81.3) * TAU
		var r := 24.0 + IslandMath.hash2d(float(i), 97.7) * 58.0
		var rx := cos(a) * r
		var rz := sin(a) * r + 6.0
		if _is_in_clear_zone(rx, rz, 1.5): continue
		var ry := IslandMath.get_base_height(rx, rz)
		if ry < 2.2:
			continue
		var sc := 0.85 + IslandMath.hash2d(float(i), 113.1) * 1.55
		var rot := Basis(Vector3.UP, IslandMath.hash2d(float(i), 127.9) * TAU)
		rock_xforms.append(Transform3D(rot.scaled(Vector3(sc * 1.2, sc * 0.72, sc)), Vector3(rx, ry - sc * 0.24, rz)))
		_add_cyl.call(Vector3(rx, ry, rz), sc * 0.75, sc * 0.9)

	_spawn_multimesh("CoastalCragBoulders", rock_mesh, mats["rock"], rock_xforms, true, 360.0)

# ==============================================================================
# 6) 5 Distinct Anime Flora Archetypes + Lush Shrubs + 5,800 Grass Tufts (Zero Copy-Paste Trees!)
# ==============================================================================
func _build_diverse_island_flora() -> void:
	var leaf_tex := StylizedAssets.get_leaf_cluster_texture(false)

	# 1) Ancient Broadleaf Oak (rich warm sunlit olive-green)
	var oak_foliage := _make_foliage_mat(leaf_tex, Color(0.46, 0.59, 0.34), Color(0.19, 0.35, 0.32), Color(0.75, 0.80, 0.46))
	# 2) Coastal Wind-Swept Pine (deep sea-pine emerald-teal)
	var pine_foliage := _make_foliage_mat(leaf_tex, Color(0.28, 0.46, 0.36), Color(0.12, 0.25, 0.27), Color(0.50, 0.66, 0.46))
	# 3) Slender Mediterranean Cypress (sculptural dark cypress green)
	var cypress_foliage := _make_foliage_mat(leaf_tex, Color(0.24, 0.42, 0.33), Color(0.11, 0.22, 0.24), Color(0.46, 0.62, 0.44))
	# 4) Blooming Sakura / Pink Blossom Trees (anime storybook accent!)
	var cherry_foliage := _make_foliage_mat(leaf_tex, Color(0.92, 0.66, 0.74), Color(0.58, 0.36, 0.48), Color(1.00, 0.84, 0.88))
	# 5) Blooming Jacaranda / Lavender-Blue Trees (echoes Luxnoria's coastal mist!)
	var jacaranda_foliage := _make_foliage_mat(leaf_tex, Color(0.62, 0.62, 0.88), Color(0.32, 0.34, 0.58), Color(0.84, 0.82, 0.98))
	# 6) Flowering Coastal Shrubs
	var shrub_foliage := _make_foliage_mat(leaf_tex, Color(0.42, 0.56, 0.34), Color(0.18, 0.33, 0.28), Color(0.76, 0.82, 0.52))

	var bark_oak := _make_mat(Color(0.46, 0.35, 0.26), 0.90)
	bark_oak.albedo_texture = StylizedAssets.get_bark_texture()
	var bark_pine := _make_mat(Color(0.38, 0.32, 0.28), 0.92)
	bark_pine.albedo_texture = StylizedAssets.get_bark_texture()

	var oak_parts := StylizedAssets.build_stylized_tree_meshes()
	var pine_parts := _build_coastal_pine_meshes()
	var cypress_parts := _build_slender_cypress_meshes()
	var blossom_parts := _build_spreading_blossom_meshes()
	var shrub_mesh := _build_coastal_shrub_mesh()

	var oak_xf: Array[Transform3D] = []
	var pine_xf: Array[Transform3D] = []
	var cypress_xf: Array[Transform3D] = []
	var cherry_xf: Array[Transform3D] = []
	var jaca_xf: Array[Transform3D] = []
	var shrub_xf: Array[Transform3D] = []

	# Hand-curated Cypress avenues lining the Grand Staircase, Observatory Terrace & Harbor
	var curated_cypress := [
		Vector2(-8.0, 12.0), Vector2(8.0, 12.0), Vector2(-7.5, 22.0), Vector2(7.5, 22.0),
		Vector2(-8.2, 32.0), Vector2(8.2, 32.0), Vector2(-21.0, -14.0), Vector2(22.5, -14.0),
		Vector2(-23.0, -4.0), Vector2(23.0, -4.0), Vector2(-20.0, 48.0), Vector2(20.0, 48.0),
	]
	for cp in curated_cypress:
		var cy := IslandMath.get_base_height(cp.x, cp.y)
		if cy > 1.8:
			var sc := 0.95 + IslandMath.hash2d(cp.x, cp.y) * 0.42
			cypress_xf.append(Transform3D(Basis(Vector3.UP, cp.x * 0.7).scaled(Vector3(sc * 0.9, sc * 1.15, sc * 0.9)), Vector3(cp.x, cy - 0.35, cp.y)))
			_add_cyl.call(Vector3(cp.x, cy, cp.y), 0.38, 4.0)

	# Hand-curated Blossom Trees framing Observatory, Windchime Meadow & Harbor Overlook
	var curated_blossom := [
		[Vector2(-19.5, -18.0), true], [Vector2(21.0, -21.0), false],
		[Vector2(-11.0, 17.0), true], [Vector2(11.5, 27.0), false],
		[Vector2(30.0, -4.0), true], [Vector2(56.0, 16.0), true],
		[Vector2(35.0, 22.0), false], [Vector2(-32.0, -8.0), false],
		[Vector2(-22.0, 56.0), true], [Vector2(23.5, 58.0), false],
	]
	for cb in curated_blossom:
		var bp: Vector2 = cb[0]
		var is_cherry: bool = cb[1]
		var by := IslandMath.get_base_height(bp.x, bp.y)
		if by > 1.8:
			var sc := 0.95 + IslandMath.hash2d(bp.x, bp.y) * 0.38
			var xf := Transform3D(Basis(Vector3.UP, IslandMath.hash2d(bp.y, bp.x) * TAU).scaled(Vector3.ONE * sc), Vector3(bp.x, by - 0.45, bp.y))
			if is_cherry:
				cherry_xf.append(xf)
			else:
				jaca_xf.append(xf)
			_add_cyl.call(Vector3(bp.x, by, bp.y), 0.42, 3.8)

	# Biome-zoned island forest scattering (strictly respects all bridges, waterfall, ruins, vales & plazas!)
	for i in range(1100):
		if oak_xf.size() + pine_xf.size() + cypress_xf.size() + cherry_xf.size() + jaca_xf.size() >= 235:
			break
		var a := IslandMath.hash2d(float(i), 11.3) * TAU
		var r := 22.0 + pow(IslandMath.hash2d(float(i), 23.7), 0.80) * 84.0
		var tx := cos(a) * r
		var tz := sin(a) * r + 6.0
		if _is_in_clear_zone(tx, tz, 0.0): continue
		var ty := IslandMath.get_base_height(tx, tz)
		if ty < 2.0 or ty > 28.0:
			continue
		var n := IslandMath.get_terrain_normal(tx, tz)
		if n.y < 0.68:
			continue

		var species_r := IslandMath.hash2d(float(i), 33.9)
		var sc := 0.78 + IslandMath.hash2d(float(i), 41.9) * 0.72
		var rot := IslandMath.hash2d(float(i), 57.1) * TAU
		var y_sc := sc * (0.86 + IslandMath.hash2d(float(i), 71.3) * 0.32)
		var xf := Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(sc, y_sc, sc)), Vector3(tx, ty - 0.50, tz))

		if r > 66.0 or n.y < 0.80:
			pine_xf.append(xf)
		elif species_r < 0.34:
			pine_xf.append(xf)
		elif species_r < 0.52:
			cypress_xf.append(xf)
		elif species_r < 0.63:
			cherry_xf.append(xf)
		elif species_r < 0.70:
			jaca_xf.append(xf)
		else:
			oak_xf.append(xf)
		_add_cyl.call(Vector3(tx, ty, tz), 0.36, 3.0)

	# Satellite islands get lush biome-distinct silhouettes (strict slope check + deep root planting = ZERO floating trees!)
	for isle_i in range(IslandMath.SATELLITE_ISLES.size()):
		var isle: Dictionary = IslandMath.SATELLITE_ISLES[isle_i]
		var ip: Vector2 = isle["pos"]
		for k in range(26):
			var ka := float(k) * 2.39996
			var kr := 15.5 + IslandMath.hash2d(float(k), ip.x) * (float(isle["r"]) * 0.42)
			var sx := ip.x + cos(ka) * kr
			var sz := ip.y + sin(ka) * kr
			if _is_in_clear_zone(sx, sz, 0.0): continue
			var sy := IslandMath.get_base_height(sx, sz)
			var sn := IslandMath.get_terrain_normal(sx, sz)
			if sy > 4.2 and sn.y >= 0.72:
				var sc := 0.95 + IslandMath.hash2d(float(k), ip.y) * 0.65
				var xf := Transform3D(Basis(Vector3.UP, ka).scaled(Vector3.ONE * sc), Vector3(sx, sy - 0.85, sz))
				if isle_i == 1 and k % 2 == 0:
					cherry_xf.append(xf)
				elif isle_i == 2 and k % 3 == 0:
					cypress_xf.append(xf)
				elif isle_i == 3 and k % 3 == 0:
					jaca_xf.append(xf)
				else:
					pine_xf.append(xf)
				_add_cyl.call(Vector3(sx, sy, sz), 0.40 * sc, 3.6)

	# Extra Jacaranda & Sakura groves blanketing the new NE Jacaranda Vale & SW Ruins Cape (slope-checked, zero floating!)
	for k in range(22):
		var ka := float(k) * 2.39996
		var kr := 15.5 + IslandMath.hash2d(float(k), 401.3) * 20.0
		var jx := IslandMath.JACARANDA_VALE_POS.x + cos(ka) * kr
		var jz := IslandMath.JACARANDA_VALE_POS.z + sin(ka) * kr
		if _is_in_clear_zone(jx, jz, 0.0): continue
		var jy := IslandMath.get_base_height(jx, jz)
		if jy > 3.2 and IslandMath.get_terrain_normal(jx, jz).y >= 0.72:
			var sc := 0.90 + IslandMath.hash2d(float(k), 419.7) * 0.55
			var xf := Transform3D(Basis(Vector3.UP, ka).scaled(Vector3.ONE * sc), Vector3(jx, jy - 0.75, jz))
			if k % 3 == 0:
				cherry_xf.append(xf)
			else:
				jaca_xf.append(xf)
			_add_cyl.call(Vector3(jx, jy, jz), 0.38 * sc, 3.5)
	for k in range(16):
		var ka := float(k) * 2.39996
		var kr := 16.5 + IslandMath.hash2d(float(k), 503.1) * 18.0
		var rx := IslandMath.RUINS_CAPE_POS.x + cos(ka) * kr
		var rz := IslandMath.RUINS_CAPE_POS.z + sin(ka) * kr
		if _is_in_clear_zone(rx, rz, 0.0): continue
		var ry := IslandMath.get_base_height(rx, rz)
		if ry > 3.4 and IslandMath.get_terrain_normal(rx, rz).y >= 0.72:
			var sc := 0.92 + IslandMath.hash2d(float(k), 521.9) * 0.55
			var xf := Transform3D(Basis(Vector3.UP, ka).scaled(Vector3.ONE * sc), Vector3(rx, ry - 0.75, rz))
			if k % 3 == 0:
				cypress_xf.append(xf)
			else:
				pine_xf.append(xf)
			_add_cyl.call(Vector3(rx, ry, rz), 0.38 * sc, 3.5)

	_spawn_multimesh("OakTrunks", oak_parts["trunk"], bark_oak, oak_xf, true, 360.0)
	_spawn_multimesh("OakCanopies", oak_parts["canopy"], oak_foliage, oak_xf, false, 360.0)
	_spawn_multimesh("PineTrunks", pine_parts["trunk"], bark_pine, pine_xf, true, 400.0)
	_spawn_multimesh("PineCanopies", pine_parts["canopy"], pine_foliage, pine_xf, false, 400.0)
	_spawn_multimesh("CypressTrunks", cypress_parts["trunk"], bark_pine, cypress_xf, true, 380.0)
	_spawn_multimesh("CypressCanopies", cypress_parts["canopy"], cypress_foliage, cypress_xf, false, 380.0)
	_spawn_multimesh("CherryTrunks", blossom_parts["trunk"], bark_oak, cherry_xf, true, 400.0)
	_spawn_multimesh("CherryCanopies", blossom_parts["canopy"], cherry_foliage, cherry_xf, false, 400.0)
	_spawn_multimesh("JacarandaTrunks", blossom_parts["trunk"], bark_oak, jaca_xf, true, 400.0)
	_spawn_multimesh("JacarandaCanopies", blossom_parts["canopy"], jacaranda_foliage, jaca_xf, false, 400.0)
	_spawn_multimesh("CoastalShrubs", shrub_mesh, shrub_foliage, shrub_xf, false, 165.0)

	# Lush Dense Wind-Swept Meadow Grass (3,800 tufts covering hillsides right up to the stone curbs!)
	grass_mat = ShaderMaterial.new()
	grass_mat.shader = load("res://assets/shaders/luxnoria_grass.gdshader")
	var g_mesh := _build_grass_tuft_mesh()
	var g_xforms: Array[Transform3D] = []
	for i in range(9500):
		if g_xforms.size() >= 3800:
			break
		var a := IslandMath.hash2d(float(i), 93.1) * TAU
		var r := 9.0 + sqrt(IslandMath.hash2d(float(i), 107.3)) * 95.0
		var gx := cos(a) * r
		var gz := sin(a) * r + 6.0
		if _is_in_clear_zone(gx, gz, -2.0): continue
		var gy := IslandMath.get_base_height(gx, gz)
		if gy < 2.05 or gy > 24.0:
			continue
		if IslandMath.get_terrain_normal(gx, gz).y < 0.74:
			continue
		var gs := 0.85 + IslandMath.hash2d(float(i), 131.7) * 0.85
		var gb := Basis(Vector3.UP, IslandMath.hash2d(float(i), 149.1) * TAU).scaled(Vector3(gs, gs * 1.05, gs))
		g_xforms.append(Transform3D(gb, Vector3(gx, gy - 0.04, gz)))
	_spawn_multimesh("IslandMeadowGrass", g_mesh, grass_mat, g_xforms, false, 130.0)

func _make_foliage_mat(leaf_tex: Texture2D, warm: Color, cool: Color, sss: Color) -> ShaderMaterial:
	var fm := ShaderMaterial.new()
	fm.shader = load("res://assets/shaders/luxnoria_foliage.gdshader")
	fm.set_shader_parameter("leaf_tex", leaf_tex)
	fm.set_shader_parameter("canopy_warm", warm)
	fm.set_shader_parameter("canopy_cool", cool)
	fm.set_shader_parameter("canopy_sss", sss)
	foliage_mats.append(fm)
	return fm

# ==============================================================================
# Detailed Half-Timbered Anime Coastal Architecture Builders
# ==============================================================================
func _build_anime_building(
	parent_n: Node3D, pos: Vector3, rot_y: float,
	w: float, d: float, h: float,
	wall_mat: Material, roof_mat: Material,
	double_tier: bool, sign_text: String, has_chimney: bool
) -> Node3D:
	var b := Node3D.new()
	b.position = pos
	b.rotation.y = rot_y
	parent_n.add_child(b)

	# 1) Substantial Stone Masonry Foundation Plinth & Lower Wainscot Band
	var plinth_h := 0.95
	_add_box_mesh(b, Vector3(0.0, plinth_h * 0.5, 0.0), Vector3(w + 0.75, plinth_h, d + 0.75), mats["stone"], true)
	_add_box_mesh(b, Vector3(0.0, plinth_h + 0.08, 0.0), Vector3(w + 0.92, 0.16, d + 0.92), mats["marble"], true)
	# Auto-register exact masonry-plinth + porch collision footprint in world space (eliminates wall/planter clipping!)
	if _add_box.is_valid():
		var wp := b.global_position
		var wyaw := b.global_rotation.y
		_add_box.call(wp.x, wp.z, w + 1.15, d + 1.25, wyaw, h + (5.2 if double_tier else 3.4))

	# 2) Plaster Upper Wall Body + Half-Timbered Exposed Beams & Diagonal Braces (Mondstadt / Ghibli Coastal Craft!)
	var body_h := h - 0.35
	var body_y := plinth_h + body_h * 0.5
	_add_box_mesh(b, Vector3(0.0, body_y, 0.0), Vector3(w, body_h, d), wall_mat, true)

	# Corner heavy timber posts + horizontal sill/mid/eave beams
	for sx in [-w * 0.5, w * 0.5]:
		for sz in [-d * 0.5, d * 0.5]:
			_add_box_mesh(b, Vector3(sx, body_y, sz), Vector3(0.28, body_h + 0.12, 0.28), mats["wood"], true)
	for by_f in [0.02, 0.52, 0.98]:
		_add_box_mesh(b, Vector3(0.0, plinth_h + body_h * by_f, 0.0), Vector3(w + 0.26, 0.20, d + 0.26), mats["wood"], true)

	# Exposed diagonal half-timber braces on front, back & side bays
	for fz in [d * 0.5 + 0.04, -d * 0.5 - 0.04]:
		for side: float in [-1.0, 1.0]:
			var bx := side * (w * 0.38)
			var br := _add_box_mesh(b, Vector3(bx, plinth_h + body_h * 0.74, fz), Vector3(0.14, body_h * 0.52, 0.10), mats["wood"], false)
			br.rotation.z = side * 0.52
	for fx in [-w * 0.5 - 0.04, w * 0.5 + 0.04]:
		for side: float in [-1.0, 1.0]:
			var bz := side * (d * 0.34)
			var sbr := _add_box_mesh(b, Vector3(fx, plinth_h + body_h * 0.74, bz), Vector3(0.10, body_h * 0.52, 0.14), mats["wood"], false)
			sbr.rotation.x = -side * 0.48

	# 3) Recessed Windows with Wooden Shutters, Projecting Sills & Blooming Flower Boxes!
	var win_n := maxi(2, int(w / 2.8))
	for i in range(win_n):
		var wx := lerpf(-w * 0.35, w * 0.35, float(i) / float(maxi(1, win_n - 1)))
		if absf(wx) < 1.35:
			continue
		var wy := plinth_h + body_h * 0.56
		_build_shuttered_window(b, Vector3(wx, wy, d * 0.5 + 0.04), 0.0, i % 2 == 0)
		_build_shuttered_window(b, Vector3(wx, wy, -d * 0.5 - 0.04), PI, i % 2 == 1)
	# Side windows
	_build_shuttered_window(b, Vector3(-w * 0.5 - 0.04, plinth_h + body_h * 0.56, 0.0), -PI * 0.5, true)
	_build_shuttered_window(b, Vector3(w * 0.5 + 0.04, plinth_h + body_h * 0.56, 0.0), PI * 0.5, false)

	# 4) Grand Recessed Entry Doorway, Timber Gable Porch, Stepped Stone Entry & Hanging Lantern
	var door_h := minf(2.55, body_h * 0.76)
	_add_box_mesh(b, Vector3(0.0, plinth_h + door_h * 0.5, d * 0.5 + 0.06), Vector3(1.88, door_h, 0.16), mats["wood"], false)
	_add_box_mesh(b, Vector3(0.0, plinth_h + door_h + 0.12, d * 0.5 + 0.14), Vector3(2.35, 0.22, 0.34), mats["wood"], true)
	# Porch support posts & pitched awning canopy (with world-space colliders so hero never clips porch columns!)
	for ps: float in [-1.0, 1.0]:
		var post_l := Vector3(ps * 1.25, plinth_h + door_h * 0.52, d * 0.5 + 1.15)
		_add_box_mesh(b, post_l, Vector3(0.18, door_h + 0.15, 0.18), mats["wood"], true)
		if _add_cyl.is_valid():
			var pw := b.to_global(Vector3(post_l.x, 0.0, post_l.z))
			_add_cyl.call(pw, 0.24, door_h + plinth_h)
	var canopy := _add_box_mesh(b, Vector3(0.0, plinth_h + door_h + 0.28, d * 0.5 + 0.78), Vector3(3.1, 0.14, 1.65), roof_mat, true)
	canopy.rotation.x = 0.26
	# 3-step stone porch stairs (register walkable decks so stepping onto front porch never sinks!)
	for st_i in range(3):
		var step_y := plinth_h * (1.0 - float(st_i + 1) / 3.2)
		var st_l := Vector3(0.0, step_y * 0.5, d * 0.5 + 0.65 + float(st_i) * 0.42)
		_add_box_mesh(b, st_l, Vector3(2.85, step_y + 0.08, 0.46), mats["marble"], true)
		var sw := b.to_global(Vector3(0.0, 0.0, st_l.z))
		IslandMath.register_deck(sw, 1.44, 0.26, b.global_rotation.y, b.global_position.y + step_y + 0.04)
	# Iron bracket hanging lantern beside entrance
	_add_box_mesh(b, Vector3(1.52, plinth_h + door_h - 0.15, d * 0.5 + 0.34), Vector3(0.06, 0.06, 0.55), mats["iron"], false)
	_add_box_mesh(b, Vector3(1.52, plinth_h + door_h - 0.40, d * 0.5 + 0.56), Vector3(0.24, 0.34, 0.24), mats["lantern"], false)

	# Flanking planter boxes with lush shrubs & blooms (with world-space colliders!)
	for p_side: float in [-1.0, 1.0]:
		var px := p_side * 1.95
		_add_box_mesh(b, Vector3(px, 0.44, d * 0.5 + 0.68), Vector3(0.76, 0.56, 0.72), mats["stone"], true)
		if _add_box.is_valid():
			var plw := b.to_global(Vector3(px, 0.0, d * 0.5 + 0.68))
			_add_box.call(plw.x, plw.z, 0.84, 0.80, b.global_rotation.y, 1.25)
		var bush := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.38; bm.height = 0.56; bm.radial_segments = 8; bm.rings = 5
		bush.mesh = bm; bush.material_override = mats["bush_green"]
		bush.position = Vector3(px, 0.84, d * 0.5 + 0.68)
		b.add_child(bush)

	# 5) Sweeping Overhanging Eave Roof with Exposed Rafter Corbels & Optional Upper Timber Dormer Tier
	var roof_y := plinth_h + body_h + 0.08
	var roof_h := 2.45 if not double_tier else 2.95
	# Exposed timber corbel brackets under eaves
	var corb_n := maxi(4, int(w / 1.5))
	for ci in range(corb_n):
		var cx := lerpf(-w * 0.46, w * 0.46, float(ci) / float(corb_n - 1))
		for cz in [d * 0.5 + 0.38, -d * 0.5 - 0.38]:
			_add_box_mesh(b, Vector3(cx, roof_y - 0.14, cz), Vector3(0.14, 0.16, 0.68), mats["wood"], false)
	_build_pitched_roof(b, Vector3(0.0, roof_y, 0.0), w + 2.1, d + 2.1, roof_h, roof_mat)

	if double_tier:
		var up_w := w * 0.64
		var up_d := d * 0.62
		var up_h := 2.25
		var up_y := roof_y + 1.55
		_add_box_mesh(b, Vector3(0.0, up_y + up_h * 0.5, 0.0), Vector3(up_w, up_h, up_d), wall_mat, true)
		for sx in [-up_w * 0.5, up_w * 0.5]:
			for sz in [-up_d * 0.5, up_d * 0.5]:
				_add_box_mesh(b, Vector3(sx, up_y + up_h * 0.5, sz), Vector3(0.22, up_h, 0.22), mats["wood"], true)
		_build_shuttered_window(b, Vector3(0.0, up_y + up_h * 0.54, up_d * 0.5 + 0.04), 0.0, true)
		_build_pitched_roof(b, Vector3(0.0, up_y + up_h, 0.0), up_w + 1.9, up_d + 1.9, 2.35, roof_mat)
		# Brass ridge finials at both ends of upper roof
		for rs: float in [-1.0, 1.0]:
			var fin := MeshInstance3D.new()
			var fm := SphereMesh.new(); fm.radius = 0.22; fm.height = 0.48
			fin.mesh = fm; fin.material_override = mats["brass"]
			fin.position = Vector3(rs * up_w * 0.36, up_y + up_h + 2.55, 0.0)
			b.add_child(fin)

	# 6) Stone Masonry Chimney rising organically through the roof slope
	if has_chimney:
		var ch_x := w * 0.30
		var ch_z := -d * 0.18
		var ch_top := roof_y + roof_h + (2.4 if double_tier else 0.75)
		_add_box_mesh(b, Vector3(ch_x, ch_top * 0.5 + 1.0, ch_z), Vector3(0.95, ch_top - 1.2, 0.95), mats["stone"], true)
		_add_box_mesh(b, Vector3(ch_x, ch_top + 0.52, ch_z), Vector3(1.18, 0.20, 1.18), mats["dark_stone"], true)
		_add_cyl_mesh(b, Vector3(ch_x, ch_top + 0.82, ch_z), 0.22, 0.26, 0.46, 8, mats["red_stripe"], false)

	if not sign_text.is_empty():
		var lbl := Label3D.new()
		lbl.text = sign_text
		lbl.font_size = 32
		lbl.pixel_size = 0.0030
		lbl.modulate = Color(1.0, 0.94, 0.74)
		lbl.outline_modulate = Color(0.12, 0.09, 0.06, 0.92)
		lbl.outline_size = 7
		lbl.position = Vector3(0.0, plinth_h + body_h - 0.24, d * 0.5 + 0.22)
		b.add_child(lbl)
	return b

func _build_shuttered_window(parent_n: Node3D, pos: Vector3, rot_y: float, warm_bloom: bool) -> void:
	var wn := Node3D.new()
	wn.position = pos
	wn.rotation.y = rot_y
	parent_n.add_child(wn)
	# Outer dark timber frame + glowing warm lattice glass
	_add_box_mesh(wn, Vector3(0.0, 0.0, 0.0), Vector3(1.24, 1.46, 0.12), mats["wood"], false)
	_add_box_mesh(wn, Vector3(0.0, 0.0, 0.04), Vector3(1.04, 1.26, 0.08), mats["window"], false)
	# Sea-slate hinged side shutters
	for s: float in [-1.0, 1.0]:
		var sh := _add_box_mesh(wn, Vector3(s * 0.78, 0.0, 0.08), Vector3(0.42, 1.38, 0.06), mats["shutter"], false)
		sh.rotation.y = -s * 0.24
	# Projecting wooden window sill & flower box
	_add_box_mesh(wn, Vector3(0.0, -0.78, 0.16), Vector3(1.38, 0.14, 0.34), mats["wood"], false)
	_add_box_mesh(wn, Vector3(0.0, -0.62, 0.20), Vector3(1.08, 0.24, 0.26), mats["pier_wood"], false)
	var fl_mat: Material = mats["flower_pink"] if warm_bloom else mats["flower_gold"]
	for fx in [-0.32, 0.0, 0.32]:
		var bl := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 0.13; sm.height = 0.18; sm.radial_segments = 6; sm.rings = 4
		bl.mesh = sm; bl.material_override = fl_mat
		bl.position = Vector3(fx, -0.45, 0.22)
		wn.add_child(bl)

func _build_pitched_roof(parent_n: Node3D, base_pos: Vector3, rw: float, rd: float, rh: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := rw * 0.5
	var hd := rd * 0.5
	var rw_top := hw * 0.72
	var fl := Vector3(-hw, 0.0, hd); var fr := Vector3(hw, 0.0, hd)
	var bl := Vector3(-hw, 0.0, -hd); var br := Vector3(hw, 0.0, -hd)
	var tl := Vector3(-rw_top, rh, 0.0); var tr := Vector3(rw_top, rh, 0.0)
	st.set_uv(Vector2(0, 1)); st.add_vertex(fl); st.set_uv(Vector2(1, 1)); st.add_vertex(fr); st.set_uv(Vector2(1, 0)); st.add_vertex(tr)
	st.set_uv(Vector2(0, 1)); st.add_vertex(fl); st.set_uv(Vector2(1, 0)); st.add_vertex(tr); st.set_uv(Vector2(0, 0)); st.add_vertex(tl)
	st.set_uv(Vector2(0, 1)); st.add_vertex(br); st.set_uv(Vector2(1, 1)); st.add_vertex(bl); st.set_uv(Vector2(1, 0)); st.add_vertex(tl)
	st.set_uv(Vector2(0, 1)); st.add_vertex(br); st.set_uv(Vector2(1, 0)); st.add_vertex(tl); st.set_uv(Vector2(0, 0)); st.add_vertex(tr)
	st.set_uv(Vector2(0, 1)); st.add_vertex(bl); st.set_uv(Vector2(1, 1)); st.add_vertex(fl); st.set_uv(Vector2(0.5, 0)); st.add_vertex(tl)
	st.set_uv(Vector2(0, 1)); st.add_vertex(fr); st.set_uv(Vector2(1, 1)); st.add_vertex(br); st.set_uv(Vector2(0.5, 0)); st.add_vertex(tr)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = base_pos
	parent_n.add_child(mi)

func _ensure_lantern_halo() -> void:
	if _lantern_halo_mat != null:
		return
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for py in range(sz):
		var dy := (float(py) / float(sz - 1) - 0.5) * 2.0
		for px in range(sz):
			var dx := (float(px) / float(sz - 1) - 0.5) * 2.0
			var r := sqrt(dx * dx + dy * dy)
			var g := pow(clampf(1.0 - r, 0.0, 1.0), 2.4)
			img.set_pixel(px, py, Color(1.0, 0.90, 0.62, g))
	img.generate_mipmaps()
	_lantern_halo_mat = StandardMaterial3D.new()
	_lantern_halo_mat.albedo_texture = ImageTexture.create_from_image(img)
	_lantern_halo_mat.albedo_color = Color(1.0, 0.84, 0.48, 0.42)
	_lantern_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lantern_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_lantern_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lantern_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_lantern_halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_lantern_halo_mat.no_depth_test = false
	_halo_quad_mesh = QuadMesh.new()
	_halo_quad_mesh.size = Vector2(1.0, 1.0)

func _attach_lantern_halo(parent_n: Node3D, pos: Vector3, halo_size: float) -> void:
	_ensure_lantern_halo()
	var halo := MeshInstance3D.new()
	halo.mesh = _halo_quad_mesh
	halo.material_override = _lantern_halo_mat
	halo.position = pos
	halo.scale = Vector3.ONE * halo_size
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.visibility_range_end = 190.0
	parent_n.add_child(halo)

func _build_courtyard_lantern(parent_n: Node3D, pos: Vector3, with_col: bool = true) -> void:
	var n := Node3D.new()
	n.position = pos
	parent_n.add_child(n)
	if with_col and _add_cyl.is_valid():
		_add_cyl.call(n.global_position, 0.34, 3.0)
	_add_cyl_mesh(n, Vector3(0.0, 0.25, 0.0), 0.24, 0.30, 0.50, 6, mats["dark_stone"], true)
	_add_cyl_mesh(n, Vector3(0.0, 1.35, 0.0), 0.08, 0.11, 1.80, 6, mats["iron"], true)
	_add_box_mesh(n, Vector3(0.0, 2.38, 0.0), Vector3(0.32, 0.42, 0.32), mats["lantern"], false)
	# Delicate iron lantern frame corner posts so glass never looks like a bare solid block
	for sx: float in [-0.17, 0.17]:
		for sz: float in [-0.17, 0.17]:
			_add_box_mesh(n, Vector3(sx, 2.38, sz), Vector3(0.04, 0.44, 0.04), mats["iron"], false)
	_add_cyl_mesh(n, Vector3(0.0, 2.74, 0.0), 0.05, 0.48, 0.34, 4, mats["iron"], true).rotation.y = PI * 0.25
	_attach_lantern_halo(n, Vector3(0.0, 2.38, 0.0), 2.15)

func _build_market_stall(parent_n: Node3D, pos: Vector3, rot_y: float, warm_awning: bool) -> void:
	var s := Node3D.new()
	s.position = pos
	s.rotation.y = rot_y
	parent_n.add_child(s)
	_add_box_mesh(s, Vector3(0.0, 0.52, 0.0), Vector3(2.9, 1.04, 1.35), mats["pier_wood"], true)
	for sx in [-1.32, 1.32]:
		for sz in [-0.58, 0.58]:
			_add_cyl_mesh(s, Vector3(sx, 1.4, sz), 0.06, 0.06, 2.8, 6, mats["wood"], true)
	var canopy := _add_box_mesh(s, Vector3(0.0, 2.76, 0.0), Vector3(3.3, 0.12, 1.92), mats["awning_warm"] if warm_awning else mats["awning_teal"], true)
	canopy.rotation.x = 0.18

func _build_sailboat(parent_n: Node3D, pos: Vector3, rot_y: float, phase: float) -> void:
	var boat := Node3D.new()
	boat.position = pos
	boat.rotation.y = rot_y
	parent_n.add_child(boat)
	_add_box_mesh(boat, Vector3(0.0, 0.25, 0.0), Vector3(1.85, 0.72, 4.8), mats["pier_wood"], true)
	_add_box_mesh(boat, Vector3(0.0, 0.64, 0.0), Vector3(1.98, 0.14, 4.95), mats["wood"], false)
	_add_cyl_mesh(boat, Vector3(0.0, 2.6, 0.2), 0.06, 0.09, 5.0, 8, mats["wood"], true)
	var sail := _add_box_mesh(boat, Vector3(0.0, 2.9, 0.0), Vector3(0.06, 3.3, 2.5), mats["sail"], true)
	sail.rotation.y = 0.18
	_boats.append({"node": boat, "phase": phase})

func _build_crystal_cluster(parent_n: Node3D, pos: Vector3) -> void:
	var c := Node3D.new()
	c.position = pos
	parent_n.add_child(c)
	for i in range(4):
		var a := float(i) * 1.55
		var h := 1.1 + float(i % 2) * 0.65
		var shard := _add_cyl_mesh(c, Vector3(cos(a) * 0.35, h * 0.45, sin(a) * 0.35), 0.04, 0.24, h, 5, mats["jade"], false)
		shard.rotation = Vector3(sin(a) * 0.28, a, -cos(a) * 0.28)

# ==============================================================================
# Procedural Multi-Species Anime Tree, Shrub & Faceted Boulder Mesh Builders
# ==============================================================================
func _build_faceted_boulder_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 5
	var segs := 8
	var verts: Array[Array] = []
	for r in range(rings + 1):
		var v := float(r) / float(rings)
		var phi := v * PI
		var row: Array[Vector3] = []
		for s in range(segs):
			var u := float(s) / float(segs)
			var theta := u * TAU
			var dir := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			# Faceted angular rock deformation (chiseled anime sea-cliff planes, NOT round spheres!)
			var j := 0.72 + IslandMath.hash2d(float(r) * 7.3 + float(s) * 2.1, float(s) * 11.7) * 0.46
			var flat_top := 0.82 if dir.y > 0.35 else 1.0
			row.append(Vector3(dir.x * j, dir.y * j * flat_top, dir.z * j))
		verts.append(row)
	for r in range(rings):
		for s in range(segs):
			var s1 := (s + 1) % segs
			var p00: Vector3 = verts[r][s]
			var p10: Vector3 = verts[r][s1]
			var p01: Vector3 = verts[r + 1][s]
			var p11: Vector3 = verts[r + 1][s1]
			st.set_uv(Vector2(float(s) / segs, float(r) / rings)); st.add_vertex(p00)
			st.set_uv(Vector2(float(s + 1) / segs, float(r) / rings)); st.add_vertex(p10)
			st.set_uv(Vector2(float(s) / segs, float(r + 1) / rings)); st.add_vertex(p01)
			st.set_uv(Vector2(float(s + 1) / segs, float(r) / rings)); st.add_vertex(p10)
			st.set_uv(Vector2(float(s + 1) / segs, float(r + 1) / rings)); st.add_vertex(p11)
			st.set_uv(Vector2(float(s) / segs, float(r + 1) / rings)); st.add_vertex(p01)
	st.generate_normals()
	return st.commit()

func _append_canopy_card(st: SurfaceTool, center: Vector3, sz: float, seed_v: float, norm_center: Vector3 = Vector3(0.0, 4.2, 0.0)) -> void:
	# Organic 3-plane fluffy foliage rosette (angled horizontal + diagonal cards, NEVER stark upright vertical slices!)
	var n := (center - norm_center + Vector3(0.0, 0.65, 0.0)).normalized()
	var pitches := [0.68, -0.52, 0.28]
	for plane_i in range(3):
		var yaw := seed_v * TAU + float(plane_i) * (TAU / 3.0)
		var pitch: float = float(pitches[plane_i]) + (IslandMath.hash2d(seed_v, float(plane_i) * 5.3) - 0.5) * 0.24
		var roll := (IslandMath.hash2d(seed_v * 1.9, float(plane_i) * 8.1) - 0.5) * 0.36
		var rot := Basis.from_euler(Vector3(pitch, yaw, roll))
		var r_v := rot.x * (sz * 0.5)
		var u_v := rot.y * (sz * 0.5)
		var p0 := center - r_v - u_v
		var p1 := center + r_v - u_v
		var p2 := center + r_v + u_v
		var p3 := center - r_v + u_v
		st.set_normal(n); st.set_uv(Vector2(0, 1)); st.add_vertex(p0)
		st.set_normal(n); st.set_uv(Vector2(1, 1)); st.add_vertex(p1)
		st.set_normal(n); st.set_uv(Vector2(1, 0)); st.add_vertex(p2)
		st.set_normal(n); st.set_uv(Vector2(0, 1)); st.add_vertex(p0)
		st.set_normal(n); st.set_uv(Vector2(1, 0)); st.add_vertex(p2)
		st.set_normal(n); st.set_uv(Vector2(0, 0)); st.add_vertex(p3)

func _build_coastal_pine_meshes() -> Dictionary:
	# Wind-swept Japanese/Mediterranean Coastal Pine: curved leaning trunk + wide flat layered needle pads!
	var tr_st := SurfaceTool.new()
	tr_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 6
	var prev_c := Vector3.ZERO
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var c1 := Vector3(sin(t1 * 1.9) * 0.85, t1 * 6.2, cos(t1 * 1.3) * 0.35 - 0.35)
		var cm := CylinderMesh.new()
		cm.bottom_radius = lerpf(0.36, 0.11, t0)
		cm.top_radius = lerpf(0.36, 0.11, t1)
		cm.height = prev_c.distance_to(c1) + 0.08
		cm.radial_segments = 7
		var dir := (c1 - prev_c).normalized()
		var up_b := Basis(Quaternion(Vector3.UP, dir))
		tr_st.append_from(cm, 0, Transform3D(up_b, (prev_c + c1) * 0.5))
		prev_c = c1
	# 3 sweeping horizontal pine boughs
	for bi in range(3):
		var ba := float(bi) * 2.1 + 0.4
		var b_start := Vector3(0.42, 3.6 + float(bi) * 0.95, 0.0)
		var b_end := b_start + Vector3(cos(ba) * 2.1, 0.55, sin(ba) * 2.1)
		var bm := CylinderMesh.new(); bm.bottom_radius = 0.13; bm.top_radius = 0.05; bm.height = b_start.distance_to(b_end); bm.radial_segments = 6
		tr_st.append_from(bm, 0, Transform3D(Basis(Quaternion(Vector3.UP, (b_end - b_start).normalized())), (b_start + b_end) * 0.5))
	tr_st.generate_normals()

	var cn_st := SurfaceTool.new()
	cn_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pads := [
		[Vector3(0.7, 6.4, -0.1), 2.9], [Vector3(-0.6, 5.8, 0.5), 2.5],
		[Vector3(2.2, 4.3, 0.8), 2.6], [Vector3(-1.5, 4.9, 1.3), 2.4],
		[Vector3(0.8, 5.1, -1.9), 2.5], [Vector3(1.6, 5.7, -0.9), 2.2],
	]
	for pi in range(pads.size()):
		var p: Vector3 = pads[pi][0]
		var sz: float = pads[pi][1]
		for sub in range(3):
			var off := Vector3(cos(float(sub) * 2.1 + float(pi)) * sz * 0.28, (float(sub) - 1.0) * 0.24, sin(float(sub) * 2.1 + float(pi)) * sz * 0.28)
			_append_canopy_card(cn_st, p + off, sz * 0.92, float(pi * 3 + sub) * 0.17)
	return {"trunk": tr_st.commit(), "canopy": cn_st.commit()}

func _build_slender_cypress_meshes() -> Dictionary:
	# Smooth sculptural Mediterranean Cypress (continuous tapered flame silhouette — ZERO pinched neck or floating top ball!)
	var tr_st := SurfaceTool.new()
	tr_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cm := CylinderMesh.new(); cm.bottom_radius = 0.22; cm.top_radius = 0.05; cm.height = 7.6; cm.radial_segments = 7
	tr_st.append_from(cm, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 3.8, 0.0)))
	tr_st.generate_normals()

	var cn_st := SurfaceTool.new()
	cn_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cypress_center := Vector3(0.0, 4.4, 0.0)
	for tier in range(11):
		var t := float(tier) / 10.0
		var y := lerpf(1.5, 8.2, t)
		# Continuous full flame profile: swells at t=0.28, smoothly tapers to 0.42m pointed spire tip at t=1.0
		var rad := lerpf(0.92, 0.42, pow(t, 1.35)) + sin(clampf(t * 1.15, 0.0, 1.0) * PI) * 0.58
		var cluster_n := 1 if tier >= 9 else 3
		for k in range(cluster_n):
			var a := float(tier) * 2.1 + float(k) * (TAU / float(cluster_n))
			var off_r := 0.0 if cluster_n == 1 else rad * 0.34
			var pos := Vector3(cos(a) * off_r, y, sin(a) * off_r)
			_append_canopy_card(cn_st, pos, rad * 1.55, float(tier * 4 + k) * 0.23, cypress_center)
	return {"trunk": tr_st.commit(), "canopy": cn_st.commit()}

func _build_spreading_blossom_meshes() -> Dictionary:
	# Graceful Spreading Sakura / Jacaranda Tree (wide forked branches + airy cloud blossom canopy)
	var tr_st := SurfaceTool.new()
	tr_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := CylinderMesh.new(); base.bottom_radius = 0.34; base.top_radius = 0.22; base.height = 3.2; base.radial_segments = 8
	tr_st.append_from(base, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.6, 0.0)))
	for b_i in range(4):
		var a := float(b_i) * (TAU / 4.0) + 0.3
		var p0 := Vector3(0.0, 2.7, 0.0)
		var p1 := Vector3(cos(a) * 2.2, 4.9 + float(b_i % 2) * 0.55, sin(a) * 2.2)
		var br := CylinderMesh.new(); br.bottom_radius = 0.16; br.top_radius = 0.07; br.height = p0.distance_to(p1); br.radial_segments = 6
		tr_st.append_from(br, 0, Transform3D(Basis(Quaternion(Vector3.UP, (p1 - p0).normalized())), (p0 + p1) * 0.5))
	tr_st.generate_normals()

	var cn_st := SurfaceTool.new()
	cn_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blobs := [
		[Vector3(0.0, 6.0, 0.0), 3.1], [Vector3(2.1, 5.1, 0.7), 2.7], [Vector3(-2.1, 5.3, -0.6), 2.7],
		[Vector3(0.6, 5.0, -2.1), 2.6], [Vector3(-0.7, 5.2, 2.2), 2.6],
		[Vector3(1.4, 5.8, -1.3), 2.3], [Vector3(-1.4, 5.7, 1.3), 2.3],
	]
	for i in range(blobs.size()):
		var p: Vector3 = blobs[i][0]
		var sz: float = blobs[i][1]
		for sub in range(2):
			var off := Vector3(cos(float(i * 2 + sub) * 1.7) * 0.45, float(sub) * 0.32, sin(float(i * 2 + sub) * 1.7) * 0.45)
			_append_canopy_card(cn_st, p + off, sz, float(i * 2 + sub) * 0.29)
	return {"trunk": tr_st.commit(), "canopy": cn_st.commit()}

func _build_coastal_shrub_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shrub_center := Vector3(0.0, 0.35, 0.0)
	for i in range(5):
		var a := float(i) * (TAU / 5.0)
		var c := Vector3(cos(a) * 0.42, 0.48 + float(i % 2) * 0.18, sin(a) * 0.42)
		_append_canopy_card(st, c, 1.15, float(i) * 0.31, shrub_center)
	_append_canopy_card(st, Vector3(0.0, 0.68, 0.0), 1.32, 0.77, shrub_center)
	return st.commit()

func _build_grass_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in range(7):
		var ang := float(b) * (TAU / 7.0) + IslandMath.hash2d(float(b), 3.1) * 0.4
		var rad := 0.06 + IslandMath.hash2d(float(b), 7.7) * 0.16
		var cx := cos(ang) * rad
		var cz := sin(ang) * rad
		var h := 0.28 + IslandMath.hash2d(float(b), 13.3) * 0.20
		var bw := 0.025
		var lean_x := cos(ang) * (0.06 + h * 0.24)
		var lean_z := sin(ang) * (0.06 + h * 0.24)
		var tx := -sin(ang) * bw
		var tz := cos(ang) * bw
		var p0 := Vector3(cx - tx, 0.0, cz - tz)
		var p1 := Vector3(cx + tx, 0.0, cz + tz)
		var pm0 := Vector3(cx - tx * 0.55 + lean_x * 0.35, h * 0.55, cz - tz * 0.55 + lean_z * 0.35)
		var pm1 := Vector3(cx + tx * 0.55 + lean_x * 0.35, h * 0.55, cz + tz * 0.55 + lean_z * 0.35)
		var tip := Vector3(cx + lean_x, h, cz + lean_z)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p1)
		st.set_uv(Vector2(1.0, 0.45)); st.add_vertex(pm1)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 0.45)); st.add_vertex(pm1)
		st.set_uv(Vector2(0.0, 0.45)); st.add_vertex(pm0)
		st.set_uv(Vector2(0.0, 0.45)); st.add_vertex(pm0)
		st.set_uv(Vector2(1.0, 0.45)); st.add_vertex(pm1)
		st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(tip)
	st.generate_normals()
	return st.commit()

func _spawn_multimesh(node_name: String, mesh: Mesh, mat: Material, xforms: Array[Transform3D], cast_shd: bool, vis_end: float) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shd else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = vis_end
	add_child(mmi)

func _add_box_mesh(p: Node3D, pos: Vector3, sz: Vector3, mat: Material, shd: bool) -> MeshInstance3D:
	var key := "%d_%d_%d" % [int(roundf(sz.x * 100.0)), int(roundf(sz.y * 100.0)), int(roundf(sz.z * 100.0))]
	var bm: BoxMesh = _box_mesh_cache.get(key)
	if bm == null:
		bm = BoxMesh.new()
		bm.size = sz
		_box_mesh_cache[key] = bm
	var mi := MeshInstance3D.new()
	mi.mesh = bm; mi.material_override = mat; mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shd else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	return mi

func _add_cyl_mesh(p: Node3D, pos: Vector3, rt: float, rb: float, h: float, segs: int, mat: Material, shd: bool) -> MeshInstance3D:
	var key := "%d_%d_%d_%d" % [int(roundf(rt * 100.0)), int(roundf(rb * 100.0)), int(roundf(h * 100.0)), segs]
	var cm: CylinderMesh = _cyl_mesh_cache.get(key)
	if cm == null:
		cm = CylinderMesh.new()
		cm.top_radius = rt; cm.bottom_radius = rb; cm.height = h; cm.radial_segments = segs
		_cyl_mesh_cache[key] = cm
	var mi := MeshInstance3D.new()
	mi.mesh = cm; mi.material_override = mat; mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shd else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	return mi
