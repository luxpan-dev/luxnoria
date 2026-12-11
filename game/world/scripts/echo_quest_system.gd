class_name EchoQuestSystem
extends Node3D

## 《光蚀之屿 · Luxnoria》 Core Gameplay Loop:
## - 6 Collectible "Memory Echo" Relics shrouded in pale Sea-Mist domes across the main island & outer isles
## - Interacting [E] disperses the local mist veil with a refractive pulse, triggers storybook echo dialogue,
##   advances the 6-chapter main questline (synced with res://data/quests.json), and saves cleanly to user://

signal echo_collected(echo_id: String, count: int, total: int, title: String, lines: Array)
signal progress_changed(count: int, total: int, active_title: String, active_hint: String)

const SAVE_PATH := "user://luxnoria_save.json"
const SAVE_BAK_PATH := "user://luxnoria_save.json.bak"
const SAVE_TMP_PATH := "user://luxnoria_save.json.tmp"
const SAVE_SCHEMA_VERSION := 2

var echoes: Array[Dictionary] = []
var collected_ids: Dictionary = {}
var _extra_save: Dictionary = {}
var _elapsed: float = 0.0
var _save_suppressed: bool = false

func setup(add_interact_cb: Callable, suppress_save: bool = false) -> void:
	_save_suppressed = suppress_save
	if not _save_suppressed:
		_load_save()

	var specs := [
		{
			"id": "echo_harbor_watch",
			"name": "停摆的海盐怀表",
			"chapter": "序章 · 潮声初醒",
			"hint": "前往南湾晴风海港木栈桥头，触碰雾中微光",
			"pos": Vector3(0.0, 0.0, IslandMath.PIER_START_Z - 3.5),
			"speaker": "旧物回声 · 停摆的海盐怀表",
			"lines": [
				"（指尖触到微温的表壳，港口弥漫的淡白海雾如退潮般向四周散开……）",
				"「表针停在十年前的 15:42。海风里隐约传来星璃轻声的叮嘱：『别走太远，涨雾前一定要回港口。』」",
				"✦ 晴风港的记忆回声已复苏！沿着中央石阶或西坡风车，去寻找下一缕回声吧。",
			],
		},
		{
			"id": "echo_westwind_blueprint",
			"name": "反复修改的远航船图",
			"chapter": "第一幕 · 迎风之帆",
			"hint": "前往西坡「西风帆坊」风车塔旁寻找回声",
			"pos": IslandMath.FORGE_POS + Vector3(-3.2, 0.0, 4.8),
			"speaker": "旧物回声 · 绯樱的远航船图",
			"lines": [
				"（海风吹翻泛黄的图纸，纸角密密麻麻写满了涂改的龙骨尺寸……）",
				"「『船要是真造好了，大家是不是就会各自驶向不同的海？』——原来绯樱一次次拆船重做，只是舍不得盛夏散场。」",
				"✦ 西风帆坊的雾幕消散了！山崖上升风道已为你点亮。",
			],
		},
		{
			"id": "echo_meadow_harmonica",
			"name": "沾着晨露的旧口琴",
			"chapter": "第二幕 · 无人牧歌",
			"hint": "前往东谷「风铃草坡」牧场深处寻找乐声源头",
			"pos": IslandMath.PASTURE_POS + Vector3(4.5, 0.0, 5.2),
			"speaker": "旧物回声 · 夏日旧口琴",
			"lines": [
				"（清澈的口琴旋律随风响起，草坡上的白马与狐狸齐齐抬起头望向山顶白塔……）",
				"「一张被海雾晕开的四人合照残片从琴盒滑落：盛夏的午后，四个人站在灯塔下约好永不遗忘彼此。」",
				"✦ 东谷风铃草坡重归澄明！去东南海角的锚光灯塔听听苍衡的真相吧。",
			],
		},
		{
			"id": "echo_lighthouse_log",
			"name": "撕去扉页的潮汐手记",
			"chapter": "第二幕 · 光蚀真相",
			"hint": "前往东南海角「锚光灯塔」脚下拾取旧笔记",
			"pos": IslandMath.LIGHTHOUSE_POS + Vector3(-4.2, 0.0, 3.8),
			"speaker": "旧物回声 · 苍衡的潮汐手记",
			"lines": [
				"（苍衡刚劲的字迹映入眼帘，书页间夹着一片干枯的樱花瓣……）",
				"「『光蚀之屿并非天然岛屿，而是十年前由生还者的思念凝固而成的永恒夏日避风港。想要抵达外岛，唯有乘着灯塔风道展帆跨越碧海。』」",
				"✦ 通往外海三岛的空中加速风环已全部激活！跃起展帆，飞向东海樱岛与西海星礁吧！",
			],
		},
		{
			"id": "echo_east_isle_prism",
			"name": "东海樱岛 · 盛夏棱镜",
			"chapter": "第三幕 · 雾外三屿",
			"hint": "乘空中加速风环滑翔至「东海樱岛」山顶寻找棱镜",
			"pos": Vector3(220.0, 0.0, -82.0),
			"speaker": "旧物回声 · 星璃笔记本缺失的一页",
			"lines": [
				"（盛开的樱花雨掠过棱镜，久违的名字终于在记忆深处亮起……）",
				"「『我想起来了——十年前为了不让我们活在离别的痛苦里，是凌云独自登上白塔点燃了锚光，并把自己的过去交给了海雾。』」",
				"✦ 东海樱岛的锚光棱镜已回收！再飞往西海星礁寻回最后一枚回声吧。",
			],
		},
		{
			"id": "echo_west_isle_compass",
			"name": "西海星礁 · 守光罗盘",
			"chapter": "终章 · 黎明出航",
			"hint": "乘风道滑翔至「西海星礁」悬崖之巅找回守光罗盘",
			"pos": Vector3(-215.0, 0.0, -102.0),
			"speaker": "旧物回声 · 十年前的自己",
			"lines": [
				"（六道锚光自全岛升腾，汇聚于山顶 26 米折光白塔之巅，白雾之海尽头露出一线金色晨光！）",
				"「『不必再独自背负永远停滞的盛夏了。这一次，和星璃、绯樱、苍衡一起，扬起白帆驶向真正的明天吧。』」",
				"✦ 全岛 6 处记忆回声已全部复苏！《光蚀之屿》的晴海与星夜将永远为你敞开。",
			],
		},
	]

	for sp in specs:
		var p: Vector3 = sp["pos"]
		p.y = IslandMath.get_ground_height(p.x, p.z, 45.0) + 0.05
		var id_s := str(sp["id"])
		var already := collected_ids.has(id_s)
		var visual := _build_echo_node(p, already)
		var entry := {
			"id": id_s,
			"name": str(sp["name"]),
			"chapter": str(sp["chapter"]),
			"hint": str(sp["hint"]),
			"pos": p,
			"speaker": str(sp["speaker"]),
			"lines": sp["lines"],
			"node": visual["root"],
			"crystal": visual["crystal"],
			"ring": visual["ring"],
			"mist": visual["mist"],
			"collected": already,
		}
		echoes.append(entry)
		add_interact_cb.call({
			"id": "interact_" + id_s,
			"pos": p,
			"radius": 3.8,
			"prompt": "按 [E] 唤醒旧物回声 · %s" % str(sp["name"]),
			"type": "echo",
			"echo_id": id_s,
		})

	_emit_progress()

func is_echo_collected(echo_id: String) -> bool:
	return collected_ids.has(echo_id)

func collect_echo(echo_id: String) -> Dictionary:
	for e in echoes:
		if str(e["id"]) == echo_id:
			if bool(e["collected"]):
				return {}
			e["collected"] = true
			collected_ids[echo_id] = true
			_play_disperse_vfx(e)
			if not _save_suppressed:
				_write_save()
			_emit_progress()
			emit_signal("echo_collected", echo_id, collected_ids.size(), echoes.size(), str(e["speaker"]), e["lines"])
			return e
	return {}

func get_active_objective() -> Dictionary:
	for e in echoes:
		if not bool(e["collected"]):
			return {
				"chapter": str(e["chapter"]),
				"title": str(e["name"]),
				"hint": str(e["hint"]),
				"pos": e["pos"],
				"count": collected_ids.size(),
				"total": echoes.size(),
			}
	return {
		"chapter": "终章已启 · 自由航行",
		"title": "盛夏重逢",
		"hint": "全岛 6 处记忆回声已复苏，尽情御风探索光蚀之屿",
		"pos": IslandMath.ACADEMY_POS,
		"count": collected_ids.size(),
		"total": echoes.size(),
	}

func get_uncollected_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for e in echoes:
		if not bool(e["collected"]):
			out.append(e["pos"] as Vector3)
	return out

func tick(delta: float) -> void:
	_elapsed += delta
	for i in range(echoes.size()):
		var e: Dictionary = echoes[i]
		if bool(e["collected"]):
			continue
		var crys: Node3D = e["crystal"]
		var ring: Node3D = e["ring"]
		var mist: Node3D = e["mist"]
		var ph := float(i) * 1.1
		if is_instance_valid(crys):
			crys.rotation.y += delta * 1.4
			crys.position.y = 1.25 + sin(_elapsed * 2.2 + ph) * 0.16
		if is_instance_valid(ring):
			ring.rotation.y -= delta * 0.9
		if is_instance_valid(mist):
			mist.rotation.y += delta * 0.25

func _build_echo_node(pos: Vector3, collected: bool) -> Dictionary:
	var root := Node3D.new()
	root.position = pos
	root.visible = not collected
	add_child(root)

	# Anchor-Gold Floating Prism Crystal
	var crys := Node3D.new()
	crys.position = Vector3(0.0, 1.25, 0.0)
	root.add_child(crys)
	var c_mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.01; cm.bottom_radius = 0.26; cm.height = 0.56; cm.radial_segments = 4
	c_mi.mesh = cm
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.98, 0.86, 0.48)
	cmat.emission_enabled = true
	cmat.emission = Color(1.0, 0.82, 0.40)
	cmat.emission_energy_multiplier = 1.35
	cmat.roughness = 0.22
	c_mi.material_override = cmat
	c_mi.position.y = 0.28
	c_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crys.add_child(c_mi)

	var c_mi2 := MeshInstance3D.new()
	var cm2 := CylinderMesh.new()
	cm2.top_radius = 0.26; cm2.bottom_radius = 0.01; cm2.height = 0.56; cm2.radial_segments = 4
	c_mi2.mesh = cm2; c_mi2.material_override = cmat
	c_mi2.position.y = -0.28
	c_mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crys.add_child(c_mi2)

	# Delicate Sea-Teal Ground Halo
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.92; rm.outer_radius = 1.02; rm.rings = 32; rm.ring_segments = 6
	ring.mesh = rm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.45, 0.92, 0.90, 0.72)
	rmat.emission_enabled = true; rmat.emission = Color(0.42, 0.90, 0.88); rmat.emission_energy_multiplier = 0.95
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rmat
	ring.position.y = 0.12
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)

	# Delicate Ground Sea-Mist & Refractive Rune Ring (clean horizontal PlaneMesh — zero blocky white spheres!)
	var mist := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4.6, 4.6)
	mist.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/luxnoria_rune_circle.gdshader")
	sm.set_shader_parameter("core_color", Color(0.86, 0.94, 0.98))
	sm.set_shader_parameter("edge_color", Color(0.46, 0.86, 0.90))
	sm.set_shader_parameter("progress", 0.72)
	sm.set_shader_parameter("fade_alpha", 0.52)
	mist.material_override = sm
	mist.position.y = 0.08
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mist)

	# Airy Rising Anchor-Gold & Sea-Mist Motes
	var motes := GPUParticles3D.new()
	motes.amount = 18
	motes.lifetime = 2.4
	motes.position.y = 0.35
	var ppm := ParticleProcessMaterial.new()
	ppm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	ppm.emission_ring_radius = 1.4
	ppm.emission_ring_inner_radius = 0.2
	ppm.emission_ring_height = 0.3
	ppm.direction = Vector3(0.0, 1.0, 0.0)
	ppm.spread = 18.0
	ppm.initial_velocity_min = 0.45
	ppm.initial_velocity_max = 1.15
	ppm.gravity = Vector3(0.0, 0.15, 0.0)
	ppm.scale_min = 0.05
	ppm.scale_max = 0.11
	motes.process_material = ppm
	var m_sph := SphereMesh.new(); m_sph.radius = 0.06; m_sph.height = 0.12; m_sph.radial_segments = 6; m_sph.rings = 4
	var m_mat := StandardMaterial3D.new()
	m_mat.albedo_color = Color(1.0, 0.92, 0.64, 0.82)
	m_mat.emission_enabled = true; m_mat.emission = Color(1.0, 0.88, 0.52); m_mat.emission_energy_multiplier = 1.25
	m_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_sph.material = m_mat
	motes.draw_pass_1 = m_sph
	root.add_child(motes)

	# Soft volumetric beacon spire fading smoothly to 0 at top & edges (never looks like a stiff yellow stick!)
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.36; bm.bottom_radius = 0.14; bm.height = 10.5; bm.radial_segments = 14; bm.cap_top = false; bm.cap_bottom = false
	beam.mesh = bm
	var bmat := ShaderMaterial.new()
	bmat.shader = load("res://assets/shaders/lighthouse_beam.gdshader")
	bmat.set_shader_parameter("beam_color", Color(1.0, 0.90, 0.56))
	bmat.set_shader_parameter("intensity", 0.32)
	bmat.set_shader_parameter("edge_power", 1.8)
	bmat.set_shader_parameter("length_power", 1.8)
	beam.material_override = bmat
	beam.position.y = 5.35
	beam.rotation.x = PI
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)

	return {"root": root, "crystal": crys, "ring": ring, "mist": mist}

func _play_disperse_vfx(entry: Dictionary) -> void:
	var root: Node3D = entry["node"]
	if not is_instance_valid(root):
		return
	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(root, "scale", Vector3(2.2, 2.6, 2.2), 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "position:y", root.position.y + 2.8, 0.72)
	tw.set_parallel(false)
	tw.tween_callback(func():
		if is_instance_valid(root):
			root.visible = false
	)

func _emit_progress() -> void:
	var obj := get_active_objective()
	emit_signal("progress_changed", int(obj["count"]), int(obj["total"]), str(obj["chapter"]), str(obj["hint"]))

func get_custom_field(key: String, default_val = null):
	return _extra_save.get(key, default_val)

func save_custom_field(key: String, value) -> void:
	_extra_save[key] = value
	if not _save_suppressed:
		_write_save()

func _try_parse_save_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var txt := FileAccess.get_file_as_string(path)
	if txt.is_empty():
		return {}
	var parsed = JSON.parse_string(txt)
	return parsed as Dictionary if parsed is Dictionary else {}

func _load_save() -> void:
	var data := _try_parse_save_file(SAVE_PATH)
	if data.is_empty():
		data = _try_parse_save_file(SAVE_BAK_PATH)
	if data.is_empty():
		return
	if data.has("collected_echoes") and data["collected_echoes"] is Array:
		for item in data["collected_echoes"]:
			collected_ids[str(item)] = true
	for k in data.keys():
		if k != "collected_echoes" and k != "schema_version":
			_extra_save[k] = data[k]

func _write_save() -> void:
	var data := _extra_save.duplicate(true)
	data["schema_version"] = SAVE_SCHEMA_VERSION
	data["collected_echoes"] = collected_ids.keys()
	var f := FileAccess.open(SAVE_TMP_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "  "))
	f.flush()
	f.close()
	var abs_save := ProjectSettings.globalize_path(SAVE_PATH)
	var abs_bak := ProjectSettings.globalize_path(SAVE_BAK_PATH)
	var abs_tmp := ProjectSettings.globalize_path(SAVE_TMP_PATH)
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(abs_save, abs_bak)
	var err := DirAccess.rename_absolute(abs_tmp, abs_save)
	if err != OK:
		# Fallback if cross-device or platform rename failed
		DirAccess.copy_absolute(abs_tmp, abs_save)
		DirAccess.remove_absolute(abs_tmp)
