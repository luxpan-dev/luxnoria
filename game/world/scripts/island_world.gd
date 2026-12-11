class_name IslandWorld
extends Node3D

## Rebuilt Clean Main World Controller for Luxnoria Isle (玄墟浮海灵岛)
## Replaces legacy 3,000-line spaghetti world with clean modular architecture:
##   IslandMath -> IslandTerrain & IslandOcean -> IslandDistricts -> IslandEcology -> IslandHero -> IslandHUD

var world_env: WorldEnvironment = null
var env_res: Environment = null
var sky_mat: ShaderMaterial = null
var sun_light: DirectionalLight3D = null
var fill_light: DirectionalLight3D = null
var terrain_mat: ShaderMaterial = null
var ocean_mat: ShaderMaterial = null

var sound_fx: SoundFX = null
var districts: IslandDistricts = null
var ecology: IslandEcology = null
var echo_quests: EchoQuestSystem = null
var wind_currents: SkyWindCurrents = null
var sentinels: MistSentinelSystem = null
var title_overlay: TitleOverlay = null
var _title_cam: Camera3D = null
var _title_orbit_t: float = 0.0
var _in_title_mode: bool = false
var _title_transitioning: bool = false
var hero: IslandHero = null
var hud: IslandHUD = null

var time_of_day: float = 15.7
var weather_mode: String = "sunny"
var _dynamic_cycle_enabled: bool = true
var _time_speed_hrs_per_sec: float = 0.032 # Full 24h island day-night cycle in ~12.5 minutes
var _weather_timer: float = 85.0
var _rain_blend: float = 0.0
var _snow_blend: float = 0.0
var _env_refresh_accum: float = 0.0
var _sky_wind_phase: float = 0.0
var _rain_particles: GPUParticles3D = null
var _rain_splash_particles: GPUParticles3D = null
var _snow_particles: GPUParticles3D = null
const COLLIDER_CELL_SIZE := 16.0
var _cyl_colliders: Array[Dictionary] = []
var _box_colliders: Array[Dictionary] = []
var _cyl_grid: Dictionary = {}
var _box_grid: Dictionary = {}
var _spark_proc_mat: ParticleProcessMaterial = null
var _spark_mesh_teal: SphereMesh = null
var _spark_mesh_gold: SphereMesh = null
var _interact_spots: Array[Dictionary] = []
var _active_spot: Dictionary = {}

func _ready() -> void:
	Engine.max_fps = 120
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	IslandMath.clear_decks()
	GameData.migrate_legacy_user_data()
	GameData.ensure_loaded()

	sound_fx = SoundFX.new()
	sound_fx.name = "SoundFX"
	add_child(sound_fx)

	_setup_sky_and_lights()
	_build_island_terrain()
	_build_archipelago_ocean()
	_build_weather_particles()

	districts = IslandDistricts.new()
	districts.name = "IslandDistricts"
	add_child(districts)
	districts.build_all(_register_cyl, _register_box, _register_interact)

	ecology = IslandEcology.new()
	ecology.name = "IslandEcology"
	ecology.collider_resolver = _resolve_collision
	add_child(ecology)
	ecology.populate(_register_interact)
	# Release one-shot PackedScene templates for NPCs/animals to keep resident memory lean!
	VRMLoader.clear_cache()

	var is_preview := ("--capture-preview" in OS.get_cmdline_user_args() or "--capture-preview" in OS.get_cmdline_args())
	var is_auto_qa := AutoQABot.is_cli_auto_qa()
	echo_quests = EchoQuestSystem.new()
	echo_quests.name = "EchoQuestSystem"
	add_child(echo_quests)
	echo_quests.setup(_register_interact, is_preview or is_auto_qa or DisplayServer.get_name() == "headless")

	wind_currents = SkyWindCurrents.new()
	wind_currents.name = "SkyWindCurrents"
	add_child(wind_currents)
	wind_currents.build_all()
	var saved_best := float(echo_quests.get_custom_field("trial_best_sec", 999.0))
	wind_currents.restore_best_sec(saved_best)
	wind_currents.boost_ring_passed.connect(func(rname: String):
		if hud != null:
			hud.show_toast("✦ 乘风加速 · %s（风帆体力已回满）" % rname, Color(0.56, 0.96, 0.92))
	)
	wind_currents.trial_status_changed.connect(func(active: bool, passed: int, total: int, t_val: float, best_s: float):
		if hud != null:
			hud.update_trial_banner(active, passed, total, t_val, best_s)
		if not active:
			if passed >= total:
				if echo_quests != null:
					echo_quests.save_custom_field("trial_best_sec", best_s)
				if hud != null:
					hud.show_toast("🏆 东海樱岛风环竞速完赛！用时 %.1fs（最佳 %.1fs）" % [t_val, best_s], Color(1.0, 0.90, 0.44))
			elif hud != null:
				hud.show_toast("✦ 御风竞速超时，随时再次穿过东海风环重新挑战！", Color(0.96, 0.78, 0.54))
	)

	sentinels = MistSentinelSystem.new()
	sentinels.name = "MistSentinelSystem"
	add_child(sentinels)
	sentinels.setup()
	var saved_sentinels = echo_quests.get_custom_field("defeated_sentinels", [])
	if saved_sentinels is Array and not is_preview and not is_auto_qa and DisplayServer.get_name() != "headless":
		sentinels.restore_defeated(saved_sentinels as Array)
	sentinels.sentinel_defeated.connect(func(_sid: String, sname: String, cnt: int, tot: int):
		if echo_quests != null:
			echo_quests.save_custom_field("defeated_sentinels", sentinels.defeated_ids.keys())
		if hud != null:
			hud.show_burst_banner("✦ 蚀影净化 · " + sname, "群岛雾蚀守卫已净化 %d/%d · 风帆体力全满！" % [cnt, tot], Color(0.98, 0.88, 0.50))
		if hero != null:
			hero.stamina = hero.max_stamina
	)
	sentinels.player_perfect_dodge.connect(func():
		if hud != null:
			hud.show_toast("✦ 清风瞬步 · 极限闪避！体力已全满", Color(0.54, 0.98, 0.90))
	)

	hero = IslandHero.new()
	hero.name = "Player"
	hero.sound_fx = sound_fx
	hero.collider_resolver = _resolve_collision
	add_child(hero)
	# Spawn cleanly on the upper white-marble Academy dais overlook (exact deck height, zero foot clipping!)
	var spawn_p := IslandMath.ACADEMY_POS + Vector3(0.0, 1.0, 6.8)
	spawn_p.y = IslandMath.get_ground_height(spawn_p.x, spawn_p.z, spawn_p.y + 4.0)
	hero.global_position = spawn_p
	hero.cam_yaw = PI
	hero.model_holder.rotation.y = PI
	hero.interact_requested.connect(_on_interact)
	hero.sword_swung.connect(_on_sword_swung)
	hero.burst_impacted.connect(func(pos: Vector3):
		if sentinels != null:
			sentinels.handle_player_attack(pos, 2, true, sound_fx)
		_spawn_slash_sparks(pos, 2)
	)

	hud = IslandHUD.new()
	hud.name = "GameHUD"
	add_child(hud)
	hud.bind(self, hero)
	echo_quests.progress_changed.connect(func(cnt: int, tot: int, ch: String, hint: String):
		if hud != null:
			hud.update_quest_tracker(cnt, tot, ch, hint)
		if districts != null:
			districts.set_revival_stage(cnt)
		if ecology != null:
			var newcomers := ecology.unlock_returning_residents(cnt, _register_interact)
			if newcomers > 0 and hud != null:
				hud.show_toast("✦ 雾散归人至！有新的失忆旧友回到了晴风海港", Color(1.0, 0.92, 0.62))
	)
	var obj := echo_quests.get_active_objective()
	var init_cnt := int(obj["count"])
	hud.update_quest_tracker(init_cnt, int(obj["total"]), str(obj["chapter"]), str(obj["hint"]))
	districts.set_revival_stage(init_cnt)
	if init_cnt >= 2:
		ecology.unlock_returning_residents(init_cnt, _register_interact)

	var was_hot_reload := HotReloader.has_saved_state
	if HotReloader.has_saved_state:
		time_of_day = HotReloader.saved_time_of_day
		weather_mode = HotReloader.saved_weather_mode
		hero.global_position = HotReloader.saved_player_pos
		hero.cam_yaw = HotReloader.saved_cam_yaw
		hero.cam_pitch = HotReloader.saved_cam_pitch
		hero.target_cam_dist = HotReloader.saved_cam_dist
		hero.load_hero(HotReloader.saved_hero_idx, false)
		HotReloader.has_saved_state = false

	_rain_blend = 1.0 if weather_mode == "rain" else 0.0
	_snow_blend = 1.0 if weather_mode == "snow" else 0.0
	_apply_lighting_and_weather()
	sound_fx.set_ambient_weather(weather_mode)

	var qa_bot := AutoQABot.new()
	qa_bot.name = "AutoQABot"
	add_child(qa_bot)
	qa_bot.bind(self, hero, hud)

	if is_preview:
		_run_storybook_preview_capture()
	elif is_auto_qa:
		qa_bot.call_deferred("start_patrol", true)
	elif not was_hot_reload and DisplayServer.get_name() != "headless":
		_enter_live_title_screen(init_cnt > 0)
	else:
		hud.show_toast("✦ 欢迎来到光蚀之屿 · 跃出观海台按 [Space] 展开折光风帆", Color(0.96, 0.90, 0.68))

func _enter_live_title_screen(has_save: bool) -> void:
	_in_title_mode = true
	hero.ui_locked = true
	hero.set_mouse_look(false)
	hud.visible = false

	_title_cam = Camera3D.new()
	_title_cam.name = "TitleOrbitCamera"
	_title_cam.fov = 52.0
	_title_cam.near = 0.1
	_title_cam.far = 1400.0
	add_child(_title_cam)
	_title_cam.current = true

	title_overlay = TitleOverlay.new()
	title_overlay.name = "TitleOverlay"
	add_child(title_overlay)
	title_overlay.start_game_requested.connect(_exit_title_screen_smoothly)
	title_overlay.show_title(has_save)

func _exit_title_screen_smoothly() -> void:
	if not _in_title_mode or _title_transitioning:
		return
	_title_transitioning = true
	if sound_fx != null:
		sound_fx.play_breakthrough()
	if title_overlay != null:
		title_overlay.dismiss_animated()
	# Smooth cinematic camera swoop from aerial orbit directly behind the hero!
	var dest_xf := hero.camera.global_transform
	if _title_cam != null and is_instance_valid(_title_cam):
		var tw := create_tween()
		tw.tween_property(_title_cam, "global_transform", dest_xf, 1.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(func():
			_in_title_mode = false
			_title_transitioning = false
			if is_instance_valid(_title_cam):
				_title_cam.current = false
				_title_cam.queue_free()
				_title_cam = null
			hero.camera.current = true
			hero.ui_locked = false
			hero.set_mouse_look(true)
			hud.visible = true
			hud.show_toast("✦ 欢迎来到光蚀之屿 · 跃出观海台按 [Space] 展开折光风帆", Color(0.96, 0.90, 0.68))
		)

func _exit_tree() -> void:
	VRMLoader.clear_cache()
	MocapRetargetLibrary.clear_cache()
	StylizedAssets.clear_cache()
	IslandMath.clear_decks()

func set_time_preset(hour: float) -> void:
	time_of_day = fposmod(hour, 24.0)
	_apply_lighting_and_weather()

func set_weather_mode(mode: String, instant: bool = false) -> void:
	weather_mode = mode
	if instant:
		_rain_blend = 1.0 if weather_mode == "rain" else 0.0
		_snow_blend = 1.0 if weather_mode == "snow" else 0.0
	_apply_lighting_and_weather()
	if sound_fx != null:
		sound_fx.set_ambient_weather(weather_mode)

func _setup_sky_and_lights() -> void:
	world_env = WorldEnvironment.new()
	env_res = Environment.new()
	env_res.background_mode = Environment.BG_SKY

	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://assets/shaders/luxnoria_sky.gdshader")
	sky.sky_material = sky_mat
	# Incremental 128px sky radiance baking prevents per-frame cubemap rebuild stalls and restores locked 120 FPS!
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env_res.sky = sky

	# Sunlit Sea-Salt Storybook Atmosphere + Crisp Cobalt Sky + Subtle Sea-Mist (zero whiteout!)
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env_res.ambient_light_sky_contribution = 0.85
	env_res.ambient_light_energy = 0.38
	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.tonemap_exposure = 0.86

	env_res.adjustment_enabled = true
	env_res.adjustment_brightness = 0.98
	env_res.adjustment_contrast = 1.07
	env_res.adjustment_saturation = 1.02

	env_res.glow_enabled = true
	env_res.glow_intensity = 0.18
	env_res.glow_strength = 0.48
	env_res.glow_bloom = 0.07
	env_res.glow_hdr_threshold = 1.52

	env_res.fog_enabled = true
	env_res.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env_res.fog_light_color = Color(0.68, 0.83, 0.94)
	env_res.fog_density = 0.00072
	env_res.fog_sun_scatter = 0.22
	env_res.fog_sky_affect = 0.08
	env_res.fog_height = 1.8
	env_res.fog_height_density = 0.006

	env_res.ssao_enabled = true
	env_res.ssao_radius = 1.15
	env_res.ssao_intensity = 1.38
	env_res.ssao_power = 1.50
	env_res.ssao_detail = 0.50
	env_res.ssao_horizon = 0.08

	world_env.environment = env_res
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "SunLight"
	sun_light.light_color = Color(1.0, 0.92, 0.80)
	sun_light.light_energy = 1.14
	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 1.8
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun_light.directional_shadow_max_distance = 135.0
	sun_light.directional_shadow_fade_start = 0.78
	sun_light.shadow_bias = 0.032
	sun_light.shadow_normal_bias = 1.25
	add_child(sun_light)

	fill_light = DirectionalLight3D.new()
	fill_light.name = "SkyFillLight"
	fill_light.light_color = Color(0.48, 0.74, 0.98)
	fill_light.light_energy = 0.22
	fill_light.rotation_degrees = Vector3(-36.0, -145.0, 0.0)
	add_child(fill_light)

func _build_island_terrain() -> void:
	# High-resolution non-linear warped mesh: crisp main-island detail sweeping smoothly out to 460m archipelago!
	var segs := 168
	var half_max := 460.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var pts: Array[Vector3] = []
	pts.resize((segs + 1) * (segs + 1))
	for iz in range(segs + 1):
		var uz := (float(iz) / float(segs)) * 2.0 - 1.0
		var wz := signf(uz) * (absf(uz) * 0.42 + pow(absf(uz), 2.0) * 0.58) * half_max
		for ix in range(segs + 1):
			var ux := (float(ix) / float(segs)) * 2.0 - 1.0
			var wx := signf(ux) * (absf(ux) * 0.42 + pow(absf(ux), 2.0) * 0.58) * half_max
			pts[iz * (segs + 1) + ix] = Vector3(wx, IslandMath.get_base_height(wx, wz), wz)

	for iz in range(segs):
		for ix in range(segs):
			var i00 := iz * (segs + 1) + ix
			var i10 := i00 + 1
			var i01 := i00 + (segs + 1)
			var i11 := i01 + 1
			var p00 := pts[i00]; var p10 := pts[i10]; var p01 := pts[i01]; var p11 := pts[i11]
			st.set_uv(Vector2(p00.x * 0.05, p00.z * 0.05)); st.add_vertex(p00)
			st.set_uv(Vector2(p10.x * 0.05, p10.z * 0.05)); st.add_vertex(p10)
			st.set_uv(Vector2(p01.x * 0.05, p01.z * 0.05)); st.add_vertex(p01)
			st.set_uv(Vector2(p10.x * 0.05, p10.z * 0.05)); st.add_vertex(p10)
			st.set_uv(Vector2(p11.x * 0.05, p11.z * 0.05)); st.add_vertex(p11)
			st.set_uv(Vector2(p01.x * 0.05, p01.z * 0.05)); st.add_vertex(p01)

	st.generate_normals()
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = load("res://assets/shaders/island_terrain.gdshader")
	var mi := MeshInstance3D.new()
	mi.name = "LuxnoriaIslandTerrain"
	mi.mesh = st.commit()
	mi.material_override = terrain_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _make_normal_tex(freq: float, seed_val: int) -> ImageTexture:
	var fn := FastNoiseLite.new()
	fn.seed = seed_val
	fn.frequency = freq
	fn.fractal_octaves = 3
	var img := fn.get_seamless_image(128, 128)
	img.bump_map_to_normal_map(2.2)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_archipelago_ocean() -> void:
	ocean_mat = ShaderMaterial.new()
	ocean_mat.shader = load("res://assets/shaders/island_ocean.gdshader")
	ocean_mat.set_shader_parameter("normal_a", _make_normal_tex(0.055, 101))
	ocean_mat.set_shader_parameter("normal_b", _make_normal_tex(0.085, 202))

	var ocean := MeshInstance3D.new()
	ocean.name = "ArchipelagoOcean"
	var pm := PlaneMesh.new()
	pm.size = Vector2(2400.0, 2400.0)
	pm.subdivide_width = 64
	pm.subdivide_depth = 64
	ocean.mesh = pm
	ocean.material_override = ocean_mat
	ocean.position = Vector3(0.0, IslandMath.SEA_LEVEL, 0.0)
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ocean)

func _make_rain_streak_texture() -> ImageTexture:
	# Soft vertical tapered raindrop streak (feathered top & bottom ends, glowing slender water core)
	var w := 16
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for py in range(h):
		var v := float(py) / float(h - 1) # 0 top -> 1 bottom drop head
		var v_fade := pow(smoothstep(0.0, 0.72, v), 1.35) * (1.0 - smoothstep(0.86, 1.0, v))
		for px in range(w):
			var u := absf(float(px) / float(w - 1) - 0.5) * 2.0
			var h_fade := pow(clampf(1.0 - u, 0.0, 1.0), 2.0)
			var a := clampf(v_fade * h_fade * 0.62, 0.0, 0.72)
			img.set_pixel(px, py, Color(0.86, 0.94, 1.0, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _make_splash_ring_texture() -> ImageTexture:
	# Hairline translucent water-drop ripple (no solid center dot, never looks like white stickers!)
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for py in range(sz):
		var dy := (float(py) / float(sz - 1) - 0.5) * 2.0
		for px in range(sz):
			var dx := (float(px) / float(sz - 1) - 0.5) * 2.0
			var r := sqrt(dx * dx + dy * dy)
			var ring := exp(-pow((r - 0.78) / 0.08, 2.0)) * 0.52
			var a := clampf(ring * (1.0 - smoothstep(0.88, 1.0, r)), 0.0, 0.50)
			img.set_pixel(px, py, Color(0.86, 0.94, 1.0, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_weather_particles() -> void:
	# 1) Realistic Shinkai-style slanted tapered rain streaks (huge visibility_aabb so looking down NEVER culls rain!)
	_rain_particles = GPUParticles3D.new()
	_rain_particles.name = "IslandRainStreaks"
	_rain_particles.amount = 1400
	_rain_particles.lifetime = 1.15
	_rain_particles.preprocess = 1.0
	_rain_particles.visibility_aabb = AABB(Vector3(-42.0, -34.0, -42.0), Vector3(84.0, 56.0, 84.0))
	_rain_particles.emitting = false
	var rpm := ParticleProcessMaterial.new()
	rpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rpm.emission_box_extents = Vector3(24.0, 4.0, 24.0)
	rpm.direction = Vector3(-0.14, -1.0, 0.06)
	rpm.spread = 2.5
	rpm.initial_velocity_min = 20.0; rpm.initial_velocity_max = 26.0
	rpm.gravity = Vector3(0.0, -4.0, 0.0)
	_rain_particles.process_material = rpm
	var rm := QuadMesh.new()
	rm.size = Vector2(0.045, 0.92)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_texture = _make_rain_streak_texture()
	rmat.albedo_color = Color(0.88, 0.95, 1.0, 0.58)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rm.material = rmat
	_rain_particles.draw_pass_1 = rm
	_rain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rain_particles)

	# 2) Subtle expanding & fading micro raindrop splashes near feet (hairline ripple, expands 0.15->1.0 & fades out!)
	_rain_splash_particles = GPUParticles3D.new()
	_rain_splash_particles.name = "IslandRainSplashes"
	_rain_splash_particles.amount = 110
	_rain_splash_particles.lifetime = 0.24
	_rain_splash_particles.visibility_aabb = AABB(Vector3(-18.0, -4.0, -18.0), Vector3(36.0, 10.0, 36.0))
	_rain_splash_particles.emitting = false
	var sp_pm := ParticleProcessMaterial.new()
	sp_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sp_pm.emission_box_extents = Vector3(8.5, 0.04, 8.5)
	sp_pm.direction = Vector3(0.0, 1.0, 0.0)
	sp_pm.spread = 8.0
	sp_pm.initial_velocity_min = 0.02; sp_pm.initial_velocity_max = 0.08
	sp_pm.gravity = Vector3.ZERO
	var sc_curve := Curve.new()
	sc_curve.add_point(Vector2(0.0, 0.18))
	sc_curve.add_point(Vector2(1.0, 1.0))
	var sc_tex := CurveTexture.new(); sc_tex.curve = sc_curve
	sp_pm.scale_curve = sc_tex
	var col_grad := Gradient.new()
	col_grad.set_color(0, Color(0.90, 0.96, 1.0, 0.36))
	col_grad.set_color(1, Color(0.90, 0.96, 1.0, 0.0))
	var col_tex := GradientTexture1D.new(); col_tex.gradient = col_grad
	sp_pm.color_ramp = col_tex
	_rain_splash_particles.process_material = sp_pm
	var sp_m := PlaneMesh.new()
	sp_m.size = Vector2(0.22, 0.22)
	var sp_mat := StandardMaterial3D.new()
	sp_mat.albedo_texture = _make_splash_ring_texture()
	sp_mat.vertex_color_use_as_albedo = true
	sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sp_m.material = sp_mat
	_rain_splash_particles.draw_pass_1 = sp_m
	_rain_splash_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rain_splash_particles)

	# 3) Soft drifting snow (expanded visibility_aabb so looking down never culls snow!)
	_snow_particles = GPUParticles3D.new()
	_snow_particles.amount = 650
	_snow_particles.lifetime = 4.6
	_snow_particles.preprocess = 2.0
	_snow_particles.visibility_aabb = AABB(Vector3(-42.0, -32.0, -42.0), Vector3(84.0, 56.0, 84.0))
	_snow_particles.emitting = false
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(26.0, 3.0, 26.0)
	spm.direction = Vector3(0.2, -1.0, 0.1)
	spm.initial_velocity_min = 2.0; spm.initial_velocity_max = 3.6
	_snow_particles.process_material = spm
	var sm := SphereMesh.new(); sm.radius = 0.045; sm.height = 0.09; sm.radial_segments = 6; sm.rings = 4
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.96, 0.98, 1.0, 0.85); smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = smat; _snow_particles.draw_pass_1 = sm
	_snow_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_snow_particles)

func _apply_lighting_and_weather() -> void:
	var day_t := clampf((time_of_day - 5.5) / 13.0, 0.0, 1.0)
	var sun_elev := sin(day_t * PI)
	var is_night := time_of_day < 5.5 or time_of_day > 19.2
	var night_w := 1.0 if is_night else (1.0 - smoothstep(0.0, 0.16, sun_elev))
	var dawn_w := clampf(1.0 - absf(time_of_day - 6.3) / 1.4, 0.0, 1.0) * (1.0 - night_w)
	var dusk_w := clampf(1.0 - absf(time_of_day - 17.5) / 1.7, 0.0, 1.0) * (1.0 - night_w)
	var warm_aft := clampf(1.0 - absf(time_of_day - 15.7) / 2.2, 0.0, 1.0) * (1.0 - night_w)
	var day_w := clampf(1.0 - night_w - dawn_w * 0.75 - dusk_w * 0.85, 0.0, 1.0)

	# Keep golden-hour diagonal elevation crisp (24°..46°) for long storybook shadows
	var pitch_deg := -lerpf(14.0, 48.0, sun_elev) if not is_night else -34.0
	var yaw_deg := lerpf(-62.0, 118.0, day_t)
	sun_light.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)

	var base_sun := Color(1.0, 0.96, 0.89).lerp(Color(1.0, 0.90, 0.76), warm_aft * 0.75)
	var sun_col := base_sun.lerp(Color(1.0, 0.74, 0.56), dawn_w * 0.75).lerp(Color(1.0, 0.62, 0.38), dusk_w * 0.88).lerp(Color(0.56, 0.74, 0.98), night_w)
	var rain_dim := lerpf(1.0, 0.72, _rain_blend)
	sun_light.light_color = sun_col
	sun_light.light_energy = lerpf(1.14, 0.34, night_w) * rain_dim
	fill_light.light_color = Color(0.48, 0.74, 0.98).lerp(Color(0.68, 0.56, 0.86), dusk_w * 0.55).lerp(Color(0.22, 0.36, 0.64), night_w)
	fill_light.light_energy = lerpf(0.22, 0.14, night_w) * rain_dim
	env_res.ambient_light_energy = lerpf(0.38, 0.22, night_w) * rain_dim

	# Sea-salt horizon mist: crisp azure by day, rose-apricot at dusk, rising pale indigo mist at night
	var fog_day := Color(0.68, 0.83, 0.94).lerp(Color(0.80, 0.86, 0.91), warm_aft * 0.45)
	env_res.fog_light_color = fog_day.lerp(Color(0.94, 0.74, 0.62), dawn_w * 0.7).lerp(Color(0.95, 0.64, 0.48), dusk_w * 0.84).lerp(Color(0.12, 0.20, 0.36), night_w)
	env_res.fog_density = lerpf(0.00072, 0.0018, night_w) * lerpf(1.0, 1.45, _rain_blend)
	env_res.fog_height_density = lerpf(0.006, 0.028, night_w)

	if sky_mat != null:
		var sdir := sun_light.global_transform.basis.z.normalized()
		sky_mat.set_shader_parameter("sun_dir", sdir)
		sky_mat.set_shader_parameter("day_amount", day_w)
		sky_mat.set_shader_parameter("dawn_amount", dawn_w)
		sky_mat.set_shader_parameter("dusk_amount", dusk_w)
		sky_mat.set_shader_parameter("night_amount", night_w)
		sky_mat.set_shader_parameter("overcast", _rain_blend * 0.75 + _snow_blend * 0.32)
	if terrain_mat != null:
		terrain_mat.set_shader_parameter("wetness", _rain_blend * 0.75)
		terrain_mat.set_shader_parameter("snow_amount", _snow_blend * 0.82)
	if districts != null and districts.grass_mat != null:
		districts.grass_mat.set_shader_parameter("snow_amount", _snow_blend * 0.82)
	if districts != null:
		districts.set_foliage_snow(_snow_blend * 0.82)
	if ocean_mat != null:
		ocean_mat.set_shader_parameter("night_amount", night_w)
	if districts != null:
		districts.set_night_lights(clampf(night_w + dusk_w * 0.72 + dawn_w * 0.35, 0.0, 1.0))
	if _rain_particles != null:
		_rain_particles.emitting = (_rain_blend > 0.25)
	if _rain_splash_particles != null:
		_rain_splash_particles.emitting = (_rain_blend > 0.25)
	if _snow_particles != null:
		_snow_particles.emitting = (_snow_blend > 0.25)

func _grid_insert(grid: Dictionary, min_x: float, max_x: float, min_z: float, max_z: float, idx: int) -> void:
	var cx0 := int(floorf(min_x / COLLIDER_CELL_SIZE))
	var cx1 := int(floorf(max_x / COLLIDER_CELL_SIZE))
	var cz0 := int(floorf(min_z / COLLIDER_CELL_SIZE))
	var cz1 := int(floorf(max_z / COLLIDER_CELL_SIZE))
	for cx in range(cx0, cx1 + 1):
		for cz in range(cz0, cz1 + 1):
			var key := Vector2i(cx, cz)
			if not grid.has(key):
				grid[key] = PackedInt32Array([idx])
			else:
				var arr: PackedInt32Array = grid[key]
				arr.append(idx)
				grid[key] = arr

func _register_cyl(pos: Vector3, radius: float, max_h: float) -> void:
	var by := maxf(IslandMath.get_base_height(pos.x, pos.z), pos.y)
	var idx := _cyl_colliders.size()
	_cyl_colliders.append({"pos": pos, "r": radius, "bot_y": by - 2.5, "top_y": by + max_h})
	_grid_insert(_cyl_grid, pos.x - radius, pos.x + radius, pos.z - radius, pos.z + radius, idx)

func _register_box(x: float, z: float, w: float, d: float, rot_y: float, max_h: float) -> void:
	var by := IslandMath.get_ground_height(x, z, 99.0)
	var hw := w * 0.5
	var hd := d * 0.5
	var cr := cos(rot_y)
	var sr := sin(rot_y)
	var idx := _box_colliders.size()
	_box_colliders.append({"x": x, "z": z, "hw": hw, "hd": hd, "cr": cr, "sr": sr, "bot_y": by - 2.5, "top_y": by + max_h})
	var ext_x := absf(cr) * hw + absf(sr) * hd
	var ext_z := absf(sr) * hw + absf(cr) * hd
	_grid_insert(_box_grid, x - ext_x, x + ext_x, z - ext_z, z + ext_z, idx)

func _register_interact(spot: Dictionary) -> void:
	_interact_spots.append(spot)

func _resolve_collision(pos: Vector3, r_actor: float) -> Vector3:
	var out := pos
	for _p in range(4):
		var moved := false
		var cx0 := int(floorf((out.x - r_actor) / COLLIDER_CELL_SIZE))
		var cx1 := int(floorf((out.x + r_actor) / COLLIDER_CELL_SIZE))
		var cz0 := int(floorf((out.z - r_actor) / COLLIDER_CELL_SIZE))
		var cz1 := int(floorf((out.z + r_actor) / COLLIDER_CELL_SIZE))
		for cx in range(cx0, cx1 + 1):
			for cz in range(cz0, cz1 + 1):
				var key := Vector2i(cx, cz)
				if _cyl_grid.has(key):
					var cyl_ids: PackedInt32Array = _cyl_grid[key]
					for ci in cyl_ids:
						var c: Dictionary = _cyl_colliders[ci]
						if out.y > float(c["top_y"]) or out.y < float(c["bot_y"]):
							continue
						var cp: Vector3 = c["pos"]
						var min_d := float(c["r"]) + r_actor
						var dx := out.x - cp.x
						var dz := out.z - cp.z
						var d2 := dx * dx + dz * dz
						if d2 < min_d * min_d:
							var d := sqrt(maxf(d2, 0.0001))
							var push := min_d - d
							out.x += (dx / d) * push
							out.z += (dz / d) * push
							moved = true
				if _box_grid.has(key):
					var box_ids: PackedInt32Array = _box_grid[key]
					for bi in box_ids:
						var b: Dictionary = _box_colliders[bi]
						if out.y > float(b["top_y"]) or out.y < float(b["bot_y"]):
							continue
						var dx := out.x - float(b["x"])
						var dz := out.z - float(b["z"])
						var cr: float = b["cr"]
						var sr: float = b["sr"]
						var lx := dx * cr - dz * sr
						var lz := dx * sr + dz * cr
						var ex := float(b["hw"]) + r_actor
						var ez := float(b["hd"]) + r_actor
						if absf(lx) < ex and absf(lz) < ez:
							var pen_x := ex - absf(lx)
							var pen_z := ez - absf(lz)
							var plx := 0.0
							var plz := 0.0
							if pen_x < pen_z:
								plx = pen_x if lx >= 0.0 else -pen_x
							else:
								plz = pen_z if lz >= 0.0 else -pen_z
							out.x += plx * cr + plz * sr
							out.z += -plx * sr + plz * cr
							moved = true
		if not moved:
			break
	return out

func _on_interact() -> void:
	if hero != null and hero.is_sitting_bench:
		hero.exit_bench_sit()
		return
	if _active_spot.is_empty() or hud == null:
		return
	var t := str(_active_spot.get("type", ""))
	if t == "npc":
		hud.open_dialogue(str(_active_spot["speaker"]), _active_spot["lines"])
	elif t == "echo" and echo_quests != null:
		var eid := str(_active_spot.get("echo_id", ""))
		var collected := echo_quests.collect_echo(eid)
		if not collected.is_empty():
			sound_fx.play_breakthrough()
			hud.open_dialogue(str(collected["speaker"]), collected["lines"])
			hud.show_toast("✦ 已复苏旧物回声 · %s (%d/%d)" % [str(collected["name"]), echo_quests.collected_ids.size(), echo_quests.echoes.size()], Color(0.98, 0.89, 0.56))
	elif t == "astrolabe":
		hero.stamina = hero.max_stamina
		sound_fx.play_breakthrough()
		hud.show_toast("✦ 折光星环响起温柔回声 · 风帆体力已满，跃出露台即可乘风滑翔！", Color(0.96, 0.89, 0.62))
	elif t == "forge":
		sound_fx.play_cauldron_gong()
		hud.show_toast("⛵ 西风帆坊调校完成 · 折光风刃与滑翔翼已焕然一新！", Color(0.98, 0.82, 0.52))
	elif t == "pasture":
		sound_fx.play_loot_pickup(true)
		hud.show_toast("🌿 栖光巢散发淡淡海盐花香，泛黄的夏日记忆在微风中闪烁。", Color(0.76, 0.94, 0.82))
	elif t == "bench":
		if hero.is_sitting_bench:
			hero.exit_bench_sit()
		else:
			hero.enter_bench_sit(_active_spot["pos"] as Vector3, float(_active_spot.get("yaw", PI)))
			hud.show_toast("🌅 坐下吹吹海风、看看日落与潮声吧（按 WASD 或 [E] 随时起身）", Color(0.98, 0.90, 0.66))
	elif t == "bell":
		sound_fx.play_cauldron_gong()
		if ecology != null:
			ecology.scatter_seagulls_from(_active_spot["pos"] as Vector3)
		hud.show_toast("🔔 北海守风古钟响彻群岛，漫天海鸥迎风振翅高飞！", Color(0.98, 0.92, 0.62))
	elif t == "animal" and ecology != null:
		var aname := ecology.pet_animal(int(_active_spot.get("animal_idx", -1)))
		if not aname.is_empty():
			sound_fx.play_loot_pickup(false)
			hud.show_toast("♡ %s 开心蹭了蹭你的手心，决定跟着你一起散步！" % aname, Color(1.0, 0.84, 0.88))

func _on_sword_swung(pos: Vector3, _fwd: Vector3, combo: int) -> void:
	if sentinels != null:
		sentinels.handle_player_attack(pos, combo, false, sound_fx)
	_spawn_slash_sparks(pos, combo)

func _ensure_spark_resources() -> void:
	if _spark_proc_mat == null:
		_spark_proc_mat = ParticleProcessMaterial.new()
		_spark_proc_mat.direction = Vector3(0.0, 1.0, 0.0)
		_spark_proc_mat.spread = 150.0
		_spark_proc_mat.initial_velocity_min = 2.4
		_spark_proc_mat.initial_velocity_max = 6.0
		_spark_proc_mat.gravity = Vector3(0.0, -8.0, 0.0)
		_spark_proc_mat.scale_min = 0.03
		_spark_proc_mat.scale_max = 0.07
	if _spark_mesh_teal == null:
		_spark_mesh_teal = SphereMesh.new()
		_spark_mesh_teal.radius = 0.05; _spark_mesh_teal.height = 0.10; _spark_mesh_teal.radial_segments = 6; _spark_mesh_teal.rings = 4
		var mat_t := StandardMaterial3D.new()
		var ct := Color(0.34, 0.96, 0.88)
		mat_t.albedo_color = ct; mat_t.emission_enabled = true; mat_t.emission = ct; mat_t.emission_energy_multiplier = 1.5
		mat_t.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_spark_mesh_teal.material = mat_t
	if _spark_mesh_gold == null:
		_spark_mesh_gold = SphereMesh.new()
		_spark_mesh_gold.radius = 0.05; _spark_mesh_gold.height = 0.10; _spark_mesh_gold.radial_segments = 6; _spark_mesh_gold.rings = 4
		var mat_g := StandardMaterial3D.new()
		var cg := Color(0.96, 0.84, 0.38)
		mat_g.albedo_color = cg; mat_g.emission_enabled = true; mat_g.emission = cg; mat_g.emission_energy_multiplier = 1.5
		mat_g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_spark_mesh_gold.material = mat_g

func _spawn_slash_sparks(pos: Vector3, combo: int) -> void:
	_ensure_spark_resources()
	var sp := GPUParticles3D.new()
	sp.amount = 14 if combo < 2 else 24
	sp.lifetime = 0.36
	sp.one_shot = true
	sp.explosiveness = 0.92
	sp.process_material = _spark_proc_mat
	sp.draw_pass_1 = _spark_mesh_gold if combo == 2 else _spark_mesh_teal
	add_child(sp)
	sp.global_position = pos + Vector3(0.0, 1.0, 0.0)
	sp.emitting = true
	var tw := sp.create_tween()
	tw.tween_interval(0.5)
	tw.tween_callback(func():
		if is_instance_valid(sp):
			sp.queue_free()
	)

func _process(delta: float) -> void:
	_sky_wind_phase += delta
	if _dynamic_cycle_enabled:
		time_of_day = fposmod(time_of_day + delta * _time_speed_hrs_per_sec, 24.0)
		_weather_timer -= delta
		if _weather_timer <= 0.0:
			_pick_next_dynamic_weather()
		var tgt_rain := 1.0 if weather_mode == "rain" else 0.0
		var tgt_snow := 1.0 if weather_mode == "snow" else 0.0
		_rain_blend = move_toward(_rain_blend, tgt_rain, delta * 0.14)
		_snow_blend = move_toward(_snow_blend, tgt_snow, delta * 0.12)
		# Throttle sky/sun/fog uniform updates to 4 Hz (imperceptible visually, eliminates 120Hz sky radiance stalls!)
		_env_refresh_accum += delta
		if _env_refresh_accum >= 0.25:
			_env_refresh_accum = 0.0
			if sky_mat != null:
				sky_mat.set_shader_parameter("wind_phase", _sky_wind_phase)
			_apply_lighting_and_weather()
	if _in_title_mode and not _title_transitioning and _title_cam != null and is_instance_valid(_title_cam):
		_title_orbit_t += delta * 0.14
		var pivot := Vector3(4.0, 18.0, 12.0)
		var cam_p := pivot + Vector3(cos(_title_orbit_t) * 76.0, 24.0 + sin(_title_orbit_t * 0.7) * 3.0, sin(_title_orbit_t) * 82.0)
		_title_cam.global_position = cam_p
		_title_cam.look_at(Vector3(4.0, 12.0, -4.0), Vector3.UP)
	if districts != null:
		districts.tick(delta)
	if echo_quests != null:
		echo_quests.tick(delta)
	if wind_currents != null and hero != null:
		wind_currents.tick(delta, hero, sound_fx)
	if sentinels != null and hero != null:
		sentinels.tick(delta, hero, sound_fx)
	var is_night_now := time_of_day < 5.8 or time_of_day > 18.8
	if ecology != null and hero != null:
		ecology.tick(delta, hero.global_position, weather_mode, is_night_now)
	if sound_fx != null and hero != null:
		var base_h := IslandMath.get_base_height(hero.global_position.x, hero.global_position.z)
		var coast_p := clampf(1.0 - (base_h - 0.5) / 14.0, 0.0, 1.0)
		sound_fx.update_spatial_ambience(coast_p, hero.is_flying, is_night_now, delta)
	if hero != null:
		if districts != null and districts.grass_mat != null:
			districts.grass_mat.set_shader_parameter("player_pos", hero.global_position)
		if _rain_particles != null and _rain_particles.emitting:
			_rain_particles.global_position = hero.global_position + Vector3(0.0, 12.0, 0.0)
		if _rain_splash_particles != null and _rain_splash_particles.emitting:
			var gy_s := IslandMath.get_ground_height(hero.global_position.x, hero.global_position.z, hero.global_position.y + 2.0)
			_rain_splash_particles.global_position = Vector3(hero.global_position.x, gy_s + 0.07, hero.global_position.z)
		if _snow_particles != null and _snow_particles.emitting:
			_snow_particles.global_position = hero.global_position + Vector3(0.0, 13.0, 0.0)
		_update_nearest_interact()

func _update_nearest_interact() -> void:
	_active_spot = {}
	var best_d := 999.0
	for sp in _interact_spots:
		if str(sp.get("type", "")) == "echo" and echo_quests != null and echo_quests.is_echo_collected(str(sp.get("echo_id", ""))):
			continue
		var p: Vector3 = sp["pos"]
		var n = sp.get("node", null)
		if n is Node3D and is_instance_valid(n):
			p = (n as Node3D).global_position
		var d := hero.global_position.distance_to(p)
		if d <= float(sp["radius"]) and d < best_d:
			best_d = d
			_active_spot = sp
	if hud != null:
		if hero.is_sitting_bench:
			hud.set_prompt("按 [E] 或 WASD 起身")
		else:
			hud.set_prompt(str(_active_spot.get("prompt", "")) if not _active_spot.is_empty() else "")

func _pick_next_dynamic_weather() -> void:
	var roll := randf()
	var next_mode := "sunny"
	if weather_mode != "sunny":
		# Always return gently to sunlit clear sky after rain or snow
		next_mode = "sunny"
		_weather_timer = randf_range(95.0, 150.0)
	else:
		var is_cool_hour := (time_of_day < 7.5 or time_of_day > 19.0)
		if roll < 0.52:
			next_mode = "sunny"
			_weather_timer = randf_range(85.0, 130.0)
		elif roll < (0.78 if is_cool_hour else 0.90):
			next_mode = "rain"
			_weather_timer = randf_range(55.0, 90.0)
		else:
			next_mode = "snow"
			_weather_timer = randf_range(55.0, 85.0)
	if next_mode != weather_mode:
		set_weather_mode(next_mode, false)
		if hud != null:
			if next_mode == "rain":
				hud.show_toast("✦ 海风渐润，光蚀之屿飘起细雨", Color(0.76, 0.92, 1.0))
			elif next_mode == "snow":
				hud.show_toast("✦ 雾海微凉，晴风港飘落轻雪", Color(0.92, 0.96, 1.0))
			else:
				hud.show_toast("✦ 云开雾散，海岛重归澄澈晴空", Color(0.98, 0.92, 0.68))

func _run_storybook_preview_capture() -> void:
	_dynamic_cycle_enabled = false
	hero.set_mouse_look(false)
	hero.ui_locked = true
	var out_dir := ProjectSettings.globalize_path("res://").path_join("../qa/screenshots").simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)

	var shots: Array[Dictionary] = [
		# 1) Lingyun refined Idle close-up (verify contrapposto stance, flat soles, natural curved fingers!)
		{"hero_idx": 0, "pos": IslandMath.ACADEMY_POS + Vector3(0.0, 2.0, 10.5), "yaw": 0.36, "model_yaw": PI, "pitch": -0.06, "dist": 2.45, "tod": 15.8, "weather": "sunny", "fly": false, "mode": "idle"},
		# 2) Lingyun Walk mid-stride close-up (verify coherent pelvis/spine/legs, natural low arms & curved fingers!)
		{"hero_idx": 0, "pos": IslandMath.ACADEMY_POS + Vector3(0.0, 2.0, 10.5), "yaw": 0.62, "model_yaw": PI, "pitch": -0.08, "dist": 2.55, "tod": 15.8, "weather": "sunny", "fly": false, "mode": "walk"},
		# 3) Shuangren Jog mid-stride close-up (verify connected torso/hips, relaxed low arms, semi-curled swordsman hands!)
		{"hero_idx": 1, "pos": IslandMath.ACADEMY_POS + Vector3(0.0, 2.0, 10.5), "yaw": -0.58, "model_yaw": PI, "pitch": -0.08, "dist": 2.65, "tod": 15.8, "weather": "sunny", "fly": false, "mode": "run"},
		# 4) Cangheng refined Idle close-up (verify distinct aristocratic standing silhouette & natural hands!)
		{"hero_idx": 2, "pos": IslandMath.ACADEMY_POS + Vector3(0.0, 2.0, 10.5), "yaw": -0.34, "model_yaw": PI, "pitch": -0.06, "dist": 2.55, "tod": 16.0, "weather": "sunny", "fly": false, "mode": "idle"},
	]

	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	for i in range(shots.size()):
		var s: Dictionary = shots[i]
		hero.set_physics_process(true)
		hero.is_sitting_bench = false
		hero.load_hero(int(s.get("hero_idx", 0)), false)
		set_weather_mode(str(s.get("weather", "sunny")), true)
		set_time_preset(float(s["tod"]))
		var mode := str(s["mode"])
		if mode == "title":
			_enter_live_title_screen(false)
			_title_orbit_t = 0.85
			for _f in range(10):
				await get_tree().process_frame
		else:
			if _in_title_mode:
				_in_title_mode = false
				if is_instance_valid(_title_cam):
					_title_cam.current = false
					_title_cam.queue_free()
					_title_cam = null
				if is_instance_valid(title_overlay):
					title_overlay.visible = false
				hero.camera.current = true
				hud.visible = true
			if mode == "shipyard":
				districts.set_revival_stage(5)
			var p: Vector3 = s["pos"]
			if mode == "sit":
				hero.enter_bench_sit(p, float(s["model_yaw"]))
				hero.cam_yaw = float(s["yaw"])
				hero.cam_pitch = float(s["pitch"])
				hero.target_cam_dist = float(s["dist"])
				for _f in range(16):
					await get_tree().process_frame
			else:
				if mode == "idle" or mode == "walk" or mode == "run" or mode == "shipyard":
					p.y = IslandMath.get_ground_height(p.x, p.z, p.y + 4.0)
				hero.global_position = p
				hero.velocity = Vector3.ZERO
				hero.is_flying = bool(s["fly"])
				hero._soft_fall_active = (mode == "fall")
				hero._land_anim_t = 0.0
				hero._was_grounded = true
				hero.cam_yaw = float(s["yaw"])
				hero.cam_pitch = float(s["pitch"])
				hero.target_cam_dist = float(s["dist"])
				hero.model_holder.rotation = Vector3(0.0, float(s["model_yaw"]), 0.0)
				if mode == "walk" or mode == "run":
					for _f in range(6):
						await get_tree().process_frame
					hero.set_physics_process(false)
					var clip := "Walk" if mode == "walk" else "Jog_Fwd"
					hero.force_preview_pose(clip, 0.28)
					for _f in range(8):
						await get_tree().process_frame
				else:
					for _f in range(12):
						await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		img.convert(Image.FORMAT_RGB8)
		var ox := (i % 2) * 960
		var oy := (i / 2) * 540
		sheet.blit_rect(img, Rect2i(0, 0, 960, 540), Vector2i(ox, oy))
	var out_path := out_dir.path_join("luxnoria_storybook_preview.jpg")
	sheet.save_jpg(out_path, 0.90)
	var mem_mb := float(OS.get_static_memory_usage()) / (1024.0 * 1024.0)
	var vram_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
	print("[PreviewCapture] Saved 2x2 preview -> %s | StaticRAM=%.1fMB | VideoRAM=%.1fMB" % [out_path, mem_mb, vram_mb])
	get_tree().quit(0)
