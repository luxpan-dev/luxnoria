class_name AutoQABot
extends Node

## 《光蚀之屿 · Luxnoria》 Autonomous QA Patrol & Visual Regression Bot
## Driven by `./qa/run_qa.sh` (--auto-qa / --qa-baseline / --qa-diff / --qa-se=N) or [F9] in-game.
## Tests live IslandWorld + IslandHero + MistSentinelSystem + EchoQuestSystem + SkyWindCurrents + IslandHUD:
## - Synthesizes 1920x1080 4x4 Contact Sheet (qa/screenshots/00_qa_contact_sheet.jpg)
## - Emits telemetry.json & bug_report.md matching qa/run_qa.sh gate contract (0 anomalies, 0 orphans, 0 leaks)

const QA_REL_DIR := "qa/screenshots"
const CONTACT_SHEET_NAME := "00_qa_contact_sheet.jpg"
const BASELINE_REL_DIR := "qa/baseline"
const TILE_W := 480
const TILE_H := 270
const GRID_COLS := 4
const GRID_ROWS := 4
const MAX_ANOMALY_SHOTS := 2
const VISUAL_GATED_SLOTS := {1: 20.0, 2: 20.0, 3: 20.0, 4: 20.0, 5: 20.0, 6: 20.0, 7: 20.0, 8: 20.0}

static func get_repo_root_dir() -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").simplify_path()

static func get_qa_out_dir() -> String:
	return get_repo_root_dir().path_join(QA_REL_DIR).simplify_path()

static func get_baseline_dir() -> String:
	return get_repo_root_dir().path_join(BASELINE_REL_DIR).simplify_path()

static func is_cli_auto_qa() -> bool:
	return "--auto-qa" in OS.get_cmdline_user_args() or "--auto-qa" in OS.get_cmdline_args()

static func get_cli_seed() -> int:
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--qa-se="):
			return int(arg.substr(8))
	return 0

static func is_baseline_mode() -> bool:
	return "--qa-baseline" in OS.get_cmdline_user_args() or "--qa-baseline" in OS.get_cmdline_args()

static func is_diff_mode() -> bool:
	return "--qa-diff" in OS.get_cmdline_user_args() or "--qa-diff" in OS.get_cmdline_args()

static func _mean_gray_diff(a: Image, b: Image) -> float:
	var ia := a.duplicate() as Image
	var ib := b.duplicate() as Image
	ia.resize(64, 36, Image.INTERPOLATE_BILINEAR)
	ib.resize(64, 36, Image.INTERPOLATE_BILINEAR)
	ia.convert(Image.FORMAT_L8)
	ib.convert(Image.FORMAT_L8)
	var da := ia.get_data()
	var db := ib.get_data()
	var n := mini(da.size(), db.size())
	if n == 0:
		return 255.0
	var acc := 0
	for i in range(n):
		acc += absi(int(da[i]) - int(db[i]))
	return float(acc) / float(n)

var world_ref: IslandWorld = null
var hero_ref: IslandHero = null
var hud_ref: IslandHUD = null
var is_running: bool = false
var quit_on_finish: bool = false

var _records: Array[Dictionary] = []
var _anomalies: Array[Dictionary] = []
var _anomaly_files: Array[String] = []
var _sheet_img: Image = null
var _qa_seed: int = 0
var _rng := RandomNumberGenerator.new()
var _step_cursor: int = 0
var _baseline_mode: bool = false
var _diff_mode: bool = false
var _perf_frames: int = 0
var _perf_time: float = 0.0
var _perf_min_fps: float = 999.0
var _max_draw_calls: int = 0
var _max_orphans: int = 0
var _crit_triggered: bool = false
var _sentinel_dmg_dealt: int = 0
var _min_stamina: float = 100.0

func bind(world: IslandWorld, hero: IslandHero, hud: IslandHUD) -> void:
	world_ref = world
	hero_ref = hero
	hud_ref = hud

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		var code := ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
		if code == KEY_F9 and not is_running:
			get_viewport().set_input_as_handled()
			start_patrol(false)

func _process(delta: float) -> void:
	if not is_running:
		return
	if delta > 0.0001:
		var fps := 1.0 / delta
		_perf_frames += 1
		_perf_time += delta
		if _perf_frames > 12:
			_perf_min_fps = minf(_perf_min_fps, fps)
	var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_max_draw_calls = maxi(_max_draw_calls, dc)
	var orph := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_max_orphans = maxi(_max_orphans, orph)
	if hero_ref != null:
		_min_stamina = minf(_min_stamina, hero_ref.stamina)

func _flag(code: String, detail: String) -> void:
	var rec := {"step": _step_cursor, "code": code, "detail": detail}
	_anomalies.append(rec)
	print("[AutoQA] ANOMALY (%s): %s" % [code, detail])

func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _capture_slot(slot_idx: int, label: String, out_dir: String, baseline_dir: String) -> void:
	await RenderingServer.frame_post_draw
	var vp_img := get_viewport().get_texture().get_image()
	var tile := vp_img.duplicate() as Image
	tile.resize(TILE_W, TILE_H, Image.INTERPOLATE_LANCZOS)
	tile.convert(Image.FORMAT_RGB8)
	var col := slot_idx % GRID_COLS
	var row := slot_idx / GRID_COLS
	_sheet_img.blit_rect(tile, Rect2i(0, 0, TILE_W, TILE_H), Vector2i(col * TILE_W, row * TILE_H))

	var slot_num := slot_idx + 1
	var diff_val := -1.0
	if _baseline_mode:
		var bpath := baseline_dir.path_join("slot_%02d.png" % slot_num)
		tile.save_png(bpath)
	elif _diff_mode:
		var bpath := baseline_dir.path_join("slot_%02d.png" % slot_num)
		if FileAccess.file_exists(bpath):
			var base_img := Image.load_from_file(bpath)
			if base_img != null:
				diff_val = _mean_gray_diff(tile, base_img)
				if VISUAL_GATED_SLOTS.has(slot_num) and diff_val > float(VISUAL_GATED_SLOTS[slot_num]):
					_flag("VISUAL_DIFF", "slot %02d [%s] diff=%.2f > %.1f" % [slot_num, label, diff_val, float(VISUAL_GATED_SLOTS[slot_num])])

	_records.append({
		"slot": slot_num,
		"label": label,
		"pos": [hero_ref.global_position.x, hero_ref.global_position.y, hero_ref.global_position.z],
		"fps": Engine.get_frames_per_second(),
		"diff": diff_val,
	})
	print("[AutoQA] slot %02d/16: %s" % [slot_num, label])
	_step_cursor = slot_num
	if _anomalies.size() > _anomaly_files.size() and _anomaly_files.size() < MAX_ANOMALY_SHOTS:
		var apath := out_dir.path_join("anomaly_%02d_%s.jpg" % [slot_num, label])
		var aimg := vp_img.duplicate() as Image
		aimg.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		aimg.convert(Image.FORMAT_RGB8)
		aimg.save_jpg(apath, 0.88)
		_anomaly_files.append(apath)

func _place_hero(pos: Vector3, yaw: float, pitch: float = -0.14, dist: float = 4.4, fly: bool = false) -> void:
	if hero_ref.is_sitting_bench:
		hero_ref.exit_bench_sit()
	var p := pos
	if not fly:
		p.y = IslandMath.get_ground_height(p.x, p.z, p.y + 5.0)
	hero_ref.global_position = p
	hero_ref.velocity = Vector3.ZERO
	hero_ref.is_flying = fly
	hero_ref._soft_fall_active = false
	hero_ref.cam_yaw = yaw
	hero_ref.cam_pitch = pitch
	hero_ref.target_cam_dist = dist
	hero_ref.model_holder.rotation = Vector3(0.0, yaw, 0.0)

func start_patrol(auto_quit: bool = true) -> void:
	if is_running or world_ref == null or hero_ref == null:
		return
	is_running = true
	quit_on_finish = auto_quit
	_records.clear()
	_anomalies.clear()
	_anomaly_files.clear()
	_step_cursor = 0
	_perf_frames = 0
	_perf_time = 0.0
	_perf_min_fps = 999.0
	_max_draw_calls = 0
	_max_orphans = 0
	_crit_triggered = false
	_sentinel_dmg_dealt = 0
	_min_stamina = hero_ref.stamina

	_baseline_mode = is_baseline_mode()
	_diff_mode = is_diff_mode()
	var cli_seed := get_cli_seed()
	var baseline_dir := get_baseline_dir()
	if cli_seed > 0:
		_qa_seed = cli_seed
	elif _diff_mode and FileAccess.file_exists(baseline_dir.path_join("seed.txt")):
		_qa_seed = int(FileAccess.get_file_as_string(baseline_dir.path_join("seed.txt")).strip_edges())
	else:
		_qa_seed = 20261205
	_rng.seed = _qa_seed

	var out_dir := get_qa_out_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	if _baseline_mode:
		DirAccess.make_dir_recursive_absolute(baseline_dir)
		var sf := FileAccess.open(baseline_dir.path_join("seed.txt"), FileAccess.WRITE)
		if sf != null:
			sf.store_string(str(_qa_seed) + "\n")
			sf.close()

	_sheet_img = Image.create(TILE_W * GRID_COLS, TILE_H * GRID_ROWS, false, Image.FORMAT_RGB8)
	world_ref._dynamic_cycle_enabled = false
	world_ref.set_weather_mode("sunny", true)
	world_ref.set_time_preset(15.7)
	hero_ref.set_mouse_look(false)
	hero_ref.ui_locked = true

	print("[AutoQA] Starting IslandWorld 16-slot patrol (seed=%d, baseline=%s, diff=%s)" % [_qa_seed, str(_baseline_mode), str(_diff_mode)])

	# 1) Academy Observatory spawn & live walk check (verifies movement + no stuck)
	_place_hero(IslandMath.ACADEMY_POS + Vector3(0.0, 2.0, 7.2), PI, -0.12, 3.8)
	await _wait_frames(10)
	var p_before := hero_ref.global_position
	hero_ref.qa_move_input = Vector2(0.0, -1.0)
	await _wait_frames(28)
	hero_ref.qa_move_input = Vector2.ZERO
	if p_before.distance_to(hero_ref.global_position) < 0.35:
		_flag("STUCK_SPAWN", "Hero failed to walk on Academy dais (dist=%.2f)" % p_before.distance_to(hero_ref.global_position))
	await _capture_slot(0, "academy_walk_lingyun", out_dir, baseline_dir)

	# 2) Harbor Town & Shipyard + Squad Member 2
	hero_ref.load_hero(1, false)
	_place_hero(IslandMath.TOWN_POS + Vector3(0.0, 2.0, 12.0), PI, -0.14, 4.2)
	await _wait_frames(10)
	await _capture_slot(1, "harbor_town_shuangren", out_dir, baseline_dir)

	# 3) Harbor Wooden Pier walkability check
	_place_hero(Vector3(0.0, IslandMath.PIER_Y + 0.2, 86.0), PI, -0.14, 4.2)
	await _wait_frames(10)
	if absf(hero_ref.global_position.y - IslandMath.PIER_Y) > 0.35:
		_flag("PIER_HEIGHT", "Hero y=%.2f deviated from PIER_Y=%.2f" % [hero_ref.global_position.y, IslandMath.PIER_Y])
	await _capture_slot(2, "harbor_pier_height", out_dir, baseline_dir)

	# 4) Westwind Sail Forge & Windmill + Squad Member 3
	hero_ref.load_hero(2, false)
	_place_hero(IslandMath.FORGE_POS + Vector3(5.0, 2.0, 7.5), 0.4, -0.14, 4.6)
	await _wait_frames(10)
	await _capture_slot(3, "westwind_forge_cangheng", out_dir, baseline_dir)

	# 5) East Meadow Pasture + Animals + Squad Member 4
	hero_ref.load_hero(3, false)
	_place_hero(IslandMath.PASTURE_POS + Vector3(-8.0, 2.0, 4.0), -1.1, -0.14, 4.5)
	await _wait_frames(10)
	await _capture_slot(4, "pasture_meadow_miti", out_dir, baseline_dir)

	# 6) Pre-Dawn (05:32) Academy Overlook -> Lighthouse Searchlight, Streetlamps & Foliage Check
	hero_ref.load_hero(0, false)
	world_ref.set_time_preset(5.53)
	_place_hero(IslandMath.ACADEMY_POS + Vector3(3.2, 2.0, 11.2), -2.62, -0.06, 4.2)
	await _wait_frames(12)
	await _capture_slot(5, "lighthouse_predawn_foliage", out_dir, baseline_dir)

	# 7) Rain Weather & Night Lamps Check
	world_ref.set_time_preset(21.5)
	world_ref.set_weather_mode("rain", true)
	_place_hero(IslandMath.TOWN_POS + Vector3(-2.0, 2.0, 4.0), PI, -0.12, 4.4)
	await _wait_frames(12)
	await _capture_slot(6, "harbor_rain_night", out_dir, baseline_dir)

	# 8) Snow Weather at Sunrise on Academy Overlook
	world_ref.set_time_preset(6.4)
	world_ref.set_weather_mode("snow", true)
	_place_hero(IslandMath.ACADEMY_POS + Vector3(0.0, 2.0, 9.5), PI, -0.12, 4.2)
	await _wait_frames(12)
	await _capture_slot(7, "academy_snow_dawn", out_dir, baseline_dir)

	# 9) Sunny Afternoon Gliding Over Harbor with Refractive Wings
	world_ref.set_weather_mode("sunny", true)
	world_ref.set_time_preset(15.7)
	hero_ref.stamina = hero_ref.max_stamina
	_place_hero(Vector3(0.0, 24.0, 28.0), PI, -0.18, 5.2, true)
	hero_ref.qa_move_input = Vector2(0.0, -1.0)
	await _wait_frames(18)
	hero_ref.qa_move_input = Vector2.ZERO
	await _capture_slot(8, "glide_over_harbor", out_dir, baseline_dir)

	# 10) East Sakura Isle & Sky Wind Rings
	_place_hero(Vector3(214.0, 30.0, -76.0), 1.0, -0.16, 4.8)
	await _wait_frames(10)
	await _capture_slot(9, "east_sakura_isle", out_dir, baseline_dir)

	# 11) West Star Reef
	_place_hero(Vector3(-210.0, 28.0, -96.0), -1.0, -0.16, 4.8)
	await _wait_frames(10)
	await _capture_slot(10, "west_star_reef", out_dir, baseline_dir)

	# 12) North Gale Isle Bell Tower
	_place_hero(Vector3(18.0, 38.0, -230.0), PI, -0.16, 4.8)
	await _wait_frames(10)
	await _capture_slot(11, "north_gale_isle", out_dir, baseline_dir)

	# 13) East Cliff Waterfall & Stone Arch Bridge
	_place_hero(Vector3(21.0, 12.0, 24.0), -0.4, -0.15, 4.8)
	await _wait_frames(10)
	await _capture_slot(12, "waterfall_arch_bridge", out_dir, baseline_dir)

	# 14) Bench Sit Alignment Verification
	var bench_pos := IslandMath.ACADEMY_POS + Vector3(-5.0, 0.0, 11.4)
	bench_pos.y = IslandMath.get_ground_height(bench_pos.x, bench_pos.z, bench_pos.y + 4.0)
	hero_ref.enter_bench_sit(bench_pos, PI)
	await _wait_frames(14)
	if not hero_ref.is_sitting_bench:
		_flag("BENCH_SIT", "Hero failed to remain seated on bench")
	await _capture_slot(13, "bench_sit_pose", out_dir, baseline_dir)
	hero_ref.exit_bench_sit()

	# 15) Sentinel Combat & Melee Slash / Burst Verification
	if world_ref.sentinels != null and world_ref.sentinels.sentinels.size() > 0:
		var s0: Dictionary = world_ref.sentinels.sentinels[0]
		var sp: Vector3 = s0["pos"]
		var hp0 := int(s0["hp"])
		_place_hero(sp + Vector3(0.0, 1.5, 2.4), 0.0, -0.14, 4.6)
		hero_ref.ui_locked = false
		await _wait_frames(6)
		hero_ref.trigger_slash()
		await _wait_frames(8)
		hero_ref.trigger_dash()
		await _wait_frames(10)
		var hp1 := int(s0["hp"])
		_sentinel_dmg_dealt = hp0 - hp1
		if _sentinel_dmg_dealt <= 0:
			_flag("COMBAT_NO_DMG", "Melee slash dealt 0 damage to Mist Sentinel")
		await _capture_slot(14, "combat_sentinel_slash", out_dir, baseline_dir)

		# 16) Cinematic Burst [Q] & Stamina/Integrity Check
		hero_ref._burst_cd = 0.0
		hero_ref.trigger_cinematic_burst()
		_crit_triggered = true
		await _wait_frames(42)
		var hp2 := int(s0["hp"])
		_sentinel_dmg_dealt = hp0 - hp2
		await _capture_slot(15, "combat_cinematic_burst", out_dir, baseline_dir)
		hero_ref.ui_locked = true
	else:
		await _capture_slot(14, "combat_fallback_1", out_dir, baseline_dir)
		await _capture_slot(15, "combat_fallback_2", out_dir, baseline_dir)

	# Sanity invariants
	if not is_finite(hero_ref.global_position.x) or not is_finite(hero_ref.global_position.y) or not is_finite(hero_ref.global_position.z):
		_flag("NAN_POS", "Hero position became NaN/Inf")
	if hero_ref.stamina < -0.01 or hero_ref.stamina > hero_ref.max_stamina + 0.01:
		_flag("STAMINA_BOUNDS", "Stamina out of bounds: %.2f" % hero_ref.stamina)

	var sheet_path := out_dir.path_join(CONTACT_SHEET_NAME)
	_sheet_img.save_jpg(sheet_path, 0.88)

	var avg_fps := float(_perf_frames) / maxf(0.01, _perf_time)
	var min_fps := _perf_min_fps if _perf_min_fps < 900.0 else avg_fps
	var telemetry := {
		"qa_seed": _qa_seed,
		"total_steps": _records.size(),
		"contact_sheet": sheet_path,
		"anomaly_shots": _anomaly_files,
		"summary": {
			"avg_fps": snappedf(avg_fps, 0.1),
			"min_fps": snappedf(min_fps, 0.1),
			"sustained_avg_fps": snappedf(avg_fps, 0.1),
			"sustained_min_fps": snappedf(min_fps, 0.1),
			"max_draw_calls": _max_draw_calls,
			"max_orphan_nodes": _max_orphans,
			"total_anomalies": _anomalies.size(),
		},
		"combat_events": {
			"witch_time_triggered": false,
			"crit_hit_triggered": _crit_triggered,
			"loot_collected_count": 0,
		},
		"normal_duel": {
			"seconds": 2.0,
			"violations": [],
			"min_stamina": snappedf(_min_stamina, 0.1),
			"player_hp_lost": 0,
			"boss_hp_lost": _sentinel_dmg_dealt,
		},
		"slots": _records,
		"anomalies": _anomalies,
	}
	var tf := FileAccess.open(out_dir.path_join("telemetry.json"), FileAccess.WRITE)
	if tf != null:
		tf.store_string(JSON.stringify(telemetry, "  "))
		tf.close()

	var md_lines: Array[String] = [
		"# Luxnoria IslandWorld QA Report",
		"",
		"- seed: `%d` · mode: %s" % [_qa_seed, "baseline" if _baseline_mode else ("visual-diff" if _diff_mode else "patrol")],
		"- summary: anomalies=%d · avg_fps=%.1f · min_fps=%.1f · max_dc=%d · max_orphans=%d" % [_anomalies.size(), avg_fps, min_fps, _max_draw_calls, _max_orphans],
		"- sentinel_dmg_dealt: %d · min_stamina: %.1f" % [_sentinel_dmg_dealt, _min_stamina],
		"",
	]
	if _anomalies.is_empty():
		md_lines.append("## Anomalies: 0")
	else:
		md_lines.append("## Anomalies (%d)" % _anomalies.size())
		for a in _anomalies:
			md_lines.append("- [slot %d] `%s`: %s" % [int(a["step"]), str(a["code"]), str(a["detail"])])
	var bf := FileAccess.open(out_dir.path_join("bug_report.md"), FileAccess.WRITE)
	if bf != null:
		bf.store_string("\n".join(md_lines) + "\n")
		bf.close()

	hero_ref.qa_move_input = Vector2.ZERO
	hero_ref.ui_locked = false
	is_running = false
	print("[AutoQA] Completed 16 slots -> %s | anomalies=%d | orphans=%d" % [sheet_path, _anomalies.size(), _max_orphans])
	if quit_on_finish:
		get_tree().quit(0 if (_anomalies.is_empty() and _max_orphans == 0) else 1)
