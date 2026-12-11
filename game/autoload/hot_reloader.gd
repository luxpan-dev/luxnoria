extends Node

## Bulletproof Live Hot Reloader (Works even under macOS Chinese IME & UI Focus!)
## - Uses _input() + physical_keycode so Cmd+R / F5 ALWAYS triggers even with Chinese IME or focused HUD buttons!
## - .gdshader edits: instant live GPU hot-swap in-place (zero blink, zero camera reset!)
## - .gd edits / Manual Cmd+R: reloads ALL .gdshader & .gd files from disk while preserving player pos/camera/hero/time/weather.
## - Automatic seamless relaunch fallback: if Godot cannot hot-reload a structural script change (new signal/enum/class_name),
##   persists state to user://hot_state.json and cleanly relaunches the Godot window in ~1s!

const STATE_FILE := "user://luxnoria_hot_state.json"

var has_saved_state: bool = false
var saved_player_pos: Vector3 = Vector3.ZERO
var saved_cam_yaw: float = 0.0
var saved_cam_pitch: float = -0.22
var saved_cam_dist: float = 5.4
var saved_hero_idx: int = 0
var saved_time_of_day: float = 10.5
var saved_weather_mode: String = "sunny"

var _file_mtimes: Dictionary = {}
var _poll_accum: float = 0.0
var _reloading: bool = false

func _ready() -> void:
	if OS.has_feature("template"):
		# 导出包禁用热重载（纯开发工具）：玩家按 F5 绝不能重建会话。开发期工作流不变。
		set_process(false)
		set_process_input(false)
		return
	# 必须在读 STATE_FILE 之前：旧项目名下的热重载状态要搬过来
	GameData.migrate_legacy_user_data()
	_load_persisted_state_if_any()
	_scan_all_files(true)

func _load_persisted_state_if_any() -> void:
	if not FileAccess.file_exists(STATE_FILE):
		return
	var txt := FileAccess.get_file_as_string(STATE_FILE)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(STATE_FILE))
	var parsed = JSON.parse_string(txt)
	if parsed is Dictionary:
		var d: Dictionary = parsed
		saved_player_pos = Vector3(float(d.get("px", 0.0)), float(d.get("py", 0.0)), float(d.get("pz", 8.0)))
		saved_cam_yaw = float(d.get("yaw", 0.0))
		saved_cam_pitch = float(d.get("pitch", -0.22))
		saved_cam_dist = float(d.get("dist", 5.4))
		saved_hero_idx = int(d.get("hero", 0))
		saved_time_of_day = float(d.get("tod", 10.5))
		saved_weather_mode = str(d.get("weather", "sunny"))
		has_saved_state = true

func _persist_state_to_disk() -> void:
	var d := {
		"px": saved_player_pos.x, "py": saved_player_pos.y, "pz": saved_player_pos.z,
		"yaw": saved_cam_yaw, "pitch": saved_cam_pitch, "dist": saved_cam_dist,
		"hero": saved_hero_idx, "tod": saved_time_of_day, "weather": saved_weather_mode,
	}
	var fa := FileAccess.open(STATE_FILE, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(d))
		fa.close()

const SKIP_DIRS := {".godot": true, "addons": true, "models": true, "audio": true, "characters": true, "animations": true}

func _scan_dir_recursive(res_dir: String, ext: String, initial: bool, out_list: Array[String], collect_all: bool = false) -> void:
	var abs_dir := ProjectSettings.globalize_path(res_dir)
	var da := DirAccess.open(abs_dir)
	if da == null:
		return
	da.list_dir_begin()
	var fname := da.get_next()
	while not fname.is_empty():
		if fname.begins_with("."):
			fname = da.get_next()
			continue
		var res_path := (res_dir + fname) if res_dir.ends_with("/") else res_dir.path_join(fname)
		if da.current_is_dir():
			if not SKIP_DIRS.has(fname):
				_scan_dir_recursive(res_path, ext, initial, out_list, collect_all)
		elif fname.ends_with(ext):
			if collect_all:
				out_list.append(res_path)
			else:
				var abs_path := abs_dir.path_join(fname)
				var mt := FileAccess.get_modified_time(abs_path)
				if initial:
					_file_mtimes[res_path] = mt
				else:
					var prev: int = _file_mtimes.get(res_path, 0)
					if mt != prev and mt > 0:
						_file_mtimes[res_path] = mt
						out_list.append(res_path)
		fname = da.get_next()
	da.list_dir_end()

func _scan_all_files(initial: bool) -> Dictionary:
	var shaders_changed: Array[String] = []
	var scripts_changed: Array[String] = []
	_scan_dir_recursive("res://assets/shaders", ".gdshader", initial, shaders_changed)
	_scan_dir_recursive("res://", ".gd", initial, scripts_changed)
	return {"shaders": shaders_changed, "scripts": scripts_changed}

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		var is_r := (ke.keycode == KEY_R or ke.physical_keycode == KEY_R)
		var is_f5 := (ke.keycode == KEY_F5 or ke.physical_keycode == KEY_F5)
		if is_f5 or (is_r and (ke.meta_pressed or ke.ctrl_pressed)):
			get_viewport().set_input_as_handled()
			trigger_live_scene_reload(["⌘R 手动热重载"], true)

func _process(delta: float) -> void:
	if _reloading:
		return
	_poll_accum += delta
	if _poll_accum < 0.70:
		return
	_poll_accum = 0.0

	var diff := _scan_all_files(false)
	var sh_list: Array[String] = diff["shaders"]
	var gd_list: Array[String] = diff["scripts"]

	if sh_list.size() > 0:
		for res_path in sh_list:
			_hot_swap_shader(res_path)

	var reloadable_gd: Array[String] = []
	for p in gd_list:
		if not p.ends_with("hot_reloader.gd"):
			reloadable_gd.append(p)

	if reloadable_gd.size() > 0:
		var needs_relaunch := false
		for res_path in reloadable_gd:
			if not _reload_gdscript(res_path):
				needs_relaunch = true
		if needs_relaunch:
			_relaunch_process_cleanly()
		else:
			trigger_live_scene_reload(reloadable_gd, false)

func _hot_swap_shader(res_path: String) -> void:
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return
	var code := FileAccess.get_file_as_string(abs_path)
	if code.is_empty():
		return
	var res := ResourceLoader.load(res_path)
	if res is Shader:
		(res as Shader).code = code
		_notify_hud("🔥 着色器已实时热更新：" + res_path.get_file())

func _reload_gdscript(res_path: String) -> bool:
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return true
	var src := FileAccess.get_file_as_string(abs_path)
	if src.is_empty():
		return true
	var res := ResourceLoader.load(res_path)
	if res is GDScript:
		var scr := res as GDScript
		scr.source_code = src
		return scr.reload(true) == OK
	return true

func capture_world_state() -> void:
	var cur := get_tree().current_scene
	if cur == null:
		return
	if cur.get("time_of_day") != null:
		saved_time_of_day = float(cur.get("time_of_day"))
	if cur.get("weather_mode") != null:
		saved_weather_mode = str(cur.get("weather_mode"))
	var p := cur.get_node_or_null("Player")
	if p != null and p is Node3D:
		saved_player_pos = (p as Node3D).global_position
		if p.get("cam_yaw") != null:
			saved_cam_yaw = float(p.get("cam_yaw"))
		if p.get("cam_pitch") != null:
			saved_cam_pitch = float(p.get("cam_pitch"))
		if p.get("target_cam_dist") != null:
			saved_cam_dist = float(p.get("target_cam_dist"))
		if p.get("current_hero_idx") != null:
			saved_hero_idx = int(p.get("current_hero_idx"))
		has_saved_state = true

func _relaunch_process_cleanly() -> void:
	if _reloading:
		return
	_reloading = true
	capture_world_state()
	_persist_state_to_disk()
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	var args := PackedStringArray(["--path", proj])
	var cur := get_tree().current_scene
	if cur != null and not cur.scene_file_path.is_empty() and not cur.scene_file_path.ends_with("main.tscn"):
		args.append(cur.scene_file_path)
	OS.create_process(exe, args)
	get_tree().quit()

func trigger_live_scene_reload(changed_paths: Array[String], reload_all_scripts: bool = true) -> void:
	if OS.has_feature("template") or _reloading:
		return
	_reloading = true
	capture_world_state()

	# Refresh every .gdshader on disk
	var all_shaders: Array[String] = []
	_scan_dir_recursive("res://assets/shaders", ".gdshader", false, all_shaders, true)
	for sh_path in all_shaders:
		_hot_swap_shader(sh_path)

	# Also reload all .gd scripts on manual Cmd+R! If any structural change (new signal/enum/class) fails hot-reload, seamlessly relaunch!
	if reload_all_scripts:
		var all_scripts: Array[String] = []
		_scan_dir_recursive("res://", ".gd", false, all_scripts, true)
		var any_failed := false
		for sc_path in all_scripts:
			if not sc_path.ends_with("hot_reloader.gd"):
				if not _reload_gdscript(sc_path):
					any_failed = true
		if any_failed:
			_reloading = false
			_relaunch_process_cleanly()
			return

	StylizedAssets.clear_cache()
	VRMLoader.clear_cache()
	MocapRetargetLibrary.clear_cache()
	IslandMath.clear_decks()

	var names: Array[String] = []
	for p in changed_paths:
		names.append(p.get_file())
	var label := ", ".join(names)
	get_tree().reload_current_scene()
	await get_tree().process_frame
	await get_tree().process_frame
	_reloading = false
	_notify_hud("♻️ 已自动热更新（免重启）：" + label)

func _notify_hud(msg: String) -> void:
	var cur := get_tree().current_scene
	if cur == null:
		return
	var hud := cur.get_node_or_null("GameHUD")
	if hud != null:
		if hud.has_method("show_toast"):
			hud.call("show_toast", msg, Color(0.55, 0.96, 0.72))
		elif hud.has_method("_show_toast"):
			hud.call("_show_toast", msg, Color(0.55, 0.96, 0.72))
