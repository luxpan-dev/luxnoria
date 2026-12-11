class_name SkyWindCurrents
extends Node3D

## 《光蚀之屿 · Luxnoria》 Aerial Updrafts & Trans-Ocean Boost Rings
## - 4 coastal updraft columns (Academy Terrace overlook, Westwind Windmill cliff, Anchor Lighthouse, Harbor Pier head)
## - 12 glowing sea-teal boost rings forming scenic flight highways out to East Sakura Isle, West Star Reef & North Gale Isle
## - Flying through any ring/updraft refills glider stamina, boosts airspeed & plays a crisp wind-chime pulse!

signal boost_ring_passed(label: String)
signal trial_status_changed(active: bool, passed: int, total: int, time_left: float, best_sec: float)

var updrafts: Array[Dictionary] = []
var boost_rings: Array[Dictionary] = []
var _elapsed: float = 0.0
var trial_active: bool = false
var trial_time_left: float = 0.0
var trial_passed_cnt: int = 0
var trial_best_sec: float = 999.0
var _trial_route_name: String = "东海樱岛风道"
var _trial_rings_hit: Dictionary = {}
var _trial_emit_accum: float = 0.0

func restore_best_sec(best_s: float) -> void:
	if best_s > 0.5 and best_s < trial_best_sec:
		trial_best_sec = best_s

func build_all() -> void:
	# 1) 6 Vertical Coastal Updraft Columns (ride upward effortlessly across the expanded archipelago!)
	var up_specs := [
		{"pos": IslandMath.ACADEMY_POS + Vector3(15.5, 0.0, 15.0), "r": 4.4, "h": 32.0},
		{"pos": IslandMath.FORGE_POS + Vector3(-11.0, 0.0, 8.0), "r": 4.4, "h": 28.0},
		{"pos": IslandMath.LIGHTHOUSE_POS + Vector3(7.0, 0.0, 6.0), "r": 4.6, "h": 34.0},
		{"pos": Vector3(0.0, IslandMath.PIER_Y, IslandMath.PIER_END_Z + 3.0), "r": 4.2, "h": 26.0},
		{"pos": IslandMath.RUINS_CAPE_POS + Vector3(-10.0, 0.0, 10.0), "r": 4.6, "h": 30.0},
		{"pos": IslandMath.JACARANDA_VALE_POS + Vector3(12.0, 0.0, -8.0), "r": 4.6, "h": 30.0},
	]
	for sp in up_specs:
		var p: Vector3 = sp["pos"]
		p.y = maxf(IslandMath.SEA_LEVEL, IslandMath.get_base_height(p.x, p.z))
		var r: float = float(sp["r"])
		var h: float = float(sp["h"])
		var node := _build_updraft_visual(p, r, h)
		updrafts.append({"pos": p, "r": r, "h": h, "node": node})

	# 2) Expansive Scenic Flight Highways connecting Main Island <-> All 4 Outer Archipelago Islands!
	var routes := [
		# Route A: NE Jacaranda Vale -> 东海樱岛 (220, -82)
		{"from": Vector3(88.0, 24.0, -42.0), "to": Vector3(200.0, 32.0, -76.0), "count": 5, "name": "东海樱岛风道"},
		# Route B: Westwind Cliff -> 西海星礁 (-215, -102)
		{"from": Vector3(-62.0, 24.0, -14.0), "to": Vector3(-192.0, 29.0, -92.0), "count": 5, "name": "西海星礁风道"},
		# Route C: Main North Ridge -> 北海观风屿 (18, -242)
		{"from": Vector3(6.0, 30.0, -64.0), "to": Vector3(18.0, 40.0, -214.0), "count": 5, "name": "北海观风风道"},
		# Route D: SW Ruins Cape -> 南洋雾礁 (-118, 218)
		{"from": Vector3(-92.0, 22.0, 84.0), "to": Vector3(-114.0, 26.0, 192.0), "count": 5, "name": "南洋雾礁风道"},
	]
	for rt in routes:
		var p0: Vector3 = rt["from"]
		var p1: Vector3 = rt["to"]
		var cnt: int = int(rt["count"])
		var fwd := (p1 - p0).normalized()
		for i in range(cnt):
			var t := float(i) / float(maxi(1, cnt - 1))
			var rp := p0.lerp(p1, t) + Vector3(0.0, sin(t * PI) * 5.0, 0.0)
			var rnode := _build_boost_ring_visual(rp, fwd)
			boost_rings.append({
				"pos": rp,
				"fwd": fwd,
				"r": 4.8,
				"cd": 0.0,
				"name": str(rt["name"]),
				"node": rnode,
			})

func tick(delta: float, hero: IslandHero, sound_fx: SoundFX) -> void:
	_elapsed += delta
	for u in updrafts:
		var un: Node3D = u["node"]
		if is_instance_valid(un):
			un.rotation.y += delta * 1.65
		if hero != null:
			var up_p: Vector3 = u["pos"]
			var d_xz := Vector2(hero.global_position.x - up_p.x, hero.global_position.z - up_p.z).length()
			if d_xz < float(u["r"]) and hero.global_position.y >= up_p.y - 1.0 and hero.global_position.y <= up_p.y + float(u["h"]):
				if hero.is_flying or not hero._grounded:
					hero.is_flying = true
					hero.velocity.y = maxf(hero.velocity.y, 9.2)
					hero.stamina = minf(hero.max_stamina, hero.stamina + 48.0 * delta)

	for br in boost_rings:
		br["cd"] = maxf(0.0, float(br["cd"]) - delta)
		var rn: Node3D = br["node"]
		if is_instance_valid(rn):
			rn.get_child(0).rotation.z += delta * 1.4
		if hero != null and float(br["cd"]) <= 0.0:
			var bp: Vector3 = br["pos"]
			if hero.global_position.distance_to(bp) < float(br["r"]):
				br["cd"] = 2.5
				hero.is_flying = true
				hero.stamina = hero.max_stamina
				var boost_dir: Vector3 = (hero.velocity * Vector3(1, 0, 1)).normalized()
				if boost_dir.length_squared() < 0.1:
					boost_dir = br["fwd"]
				hero.velocity = boost_dir * 20.5 + Vector3(0.0, 4.2, 0.0)
				hero._fov_pulse = 6.5
				if sound_fx != null:
					sound_fx.play_loot_pickup(true)
				emit_signal("boost_ring_passed", str(br["name"]))
				# Passing any ring on East Sakura Isle highway starts/advances the timed Aerial Ring Trial!
				if str(br["name"]) == _trial_route_name:
					if not trial_active:
						trial_active = true
						trial_time_left = 45.0
						trial_passed_cnt = 0
						_trial_rings_hit.clear()
					var rkey := str(br["pos"])
					if not _trial_rings_hit.has(rkey):
						_trial_rings_hit[rkey] = true
						trial_passed_cnt += 1
						if trial_passed_cnt >= 5:
							var used := 45.0 - trial_time_left
							trial_best_sec = minf(trial_best_sec, used)
							trial_active = false
							if sound_fx != null:
								sound_fx.play_breakthrough()
							emit_signal("trial_status_changed", false, 5, 5, used, trial_best_sec)
						else:
							emit_signal("trial_status_changed", true, trial_passed_cnt, 5, trial_time_left, trial_best_sec)

	if trial_active:
		trial_time_left -= delta
		if trial_time_left <= 0.0:
			trial_active = false
			_trial_emit_accum = 0.0
			emit_signal("trial_status_changed", false, trial_passed_cnt, 5, 0.0, trial_best_sec)
		else:
			_trial_emit_accum += delta
			if _trial_emit_accum >= 0.15:
				_trial_emit_accum = 0.0
				emit_signal("trial_status_changed", true, trial_passed_cnt, 5, trial_time_left, trial_best_sec)

func _build_updraft_visual(pos: Vector3, radius: float, height: float) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	add_child(root)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.56, 0.94, 0.94, 0.24)
	mat.emission_enabled = true
	mat.emission = Color(0.46, 0.92, 0.92)
	mat.emission_energy_multiplier = 0.72
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# 4 delicate rising spiral wind rings (airy, zero noisy clutter)
	for i in range(4):
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		var r_i := radius * (0.55 + float(i) * 0.12)
		tm.inner_radius = r_i - 0.08; tm.outer_radius = r_i + 0.08; tm.rings = 28; tm.ring_segments = 6
		ring.mesh = tm; ring.material_override = mat
		ring.position.y = lerpf(1.4, height * 0.85, float(i) / 3.0)
		ring.rotation_degrees = Vector3(sin(float(i)) * 7.0, float(i) * 45.0, cos(float(i)) * 7.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)

	return root

func _build_boost_ring_visual(pos: Vector3, fwd: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	if fwd.length_squared() > 0.001:
		root.look_at(pos + fwd, Vector3.UP)

	var spin := Node3D.new()
	root.add_child(spin)

	var r_mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 3.55; tm.outer_radius = 3.82; tm.rings = 36; tm.ring_segments = 8
	r_mi.mesh = tm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.52, 0.95, 0.92, 0.72)
	rmat.emission_enabled = true; rmat.emission = Color(0.46, 0.92, 0.90); rmat.emission_energy_multiplier = 0.92
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	r_mi.material_override = rmat
	r_mi.rotation.x = PI * 0.5
	r_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spin.add_child(r_mi)

	# 4 delicate anchor-gold compass pips around ring perimeter
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.98, 0.88, 0.52)
	gmat.emission_enabled = true; gmat.emission = Color(0.98, 0.86, 0.48); gmat.emission_energy_multiplier = 1.05
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for k in range(4):
		var a := float(k) * PI * 0.5
		var pip := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.24, 0.24, 0.52)
		pip.mesh = bm; pip.material_override = gmat
		pip.position = Vector3(cos(a) * 3.7, sin(a) * 3.7, 0.0)
		pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spin.add_child(pip)

	return root
