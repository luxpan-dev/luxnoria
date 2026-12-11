class_name MistSentinelSystem
extends Node3D

## 《光蚀之屿 · Luxnoria》 Combat Encounters: 4 Mist-Eclipse Sentinels & Mini-Bosses
## - Guards SW Ruins Cape, West Star Reef, East Sakura Isle & North Wind Bell-Tower
## - Responds to player 3-hit combos & [Q] Cinematic Bursts with floating 3D damage numbers, flash-hit VFX & stamina reward
## - Telegraphs radial ground shockwaves using crisp horizontal PlaneMesh warnings; right-click dash grants Perfect Dodge!

signal sentinel_defeated(sentinel_id: String, sentinel_name: String, defeated_count: int, total_count: int)
signal player_perfect_dodge()

var sentinels: Array[Dictionary] = []
var defeated_ids: Dictionary = {}
var _elapsed: float = 0.0

func setup() -> void:
	var specs := [
		{
			"id": "sentinel_ruins",
			"name": "望潮蚀影 · 残廊守卫",
			"pos": IslandMath.RUINS_CAPE_POS + Vector3(0.0, 0.0, 2.5),
			"max_hp": 1800,
			"scale": 1.0,
			"accent": Color(0.56, 0.44, 0.96),
		},
		{
			"id": "sentinel_east_isle",
			"name": "樱岛执念 · 绯雾灵像",
			"pos": Vector3(220.0, 0.0, -76.0),
			"max_hp": 2400,
			"scale": 1.12,
			"accent": Color(0.92, 0.44, 0.62),
		},
		{
			"id": "sentinel_west_isle",
			"name": "星礁蚀影 · 断碑守卫",
			"pos": Vector3(-215.0, 0.0, -96.0),
			"max_hp": 2600,
			"scale": 1.16,
			"accent": Color(0.38, 0.78, 0.96),
		},
		{
			"id": "sentinel_north_boss",
			"name": "北风巨像 · 旧日守墟者",
			"pos": Vector3(18.0, 0.0, -230.0),
			"max_hp": 3600,
			"scale": 1.38,
			"accent": Color(0.98, 0.74, 0.34),
		},
	]
	for sp in specs:
		var p: Vector3 = sp["pos"]
		p.y = IslandMath.get_ground_height(p.x, p.z, 55.0)
		var sc: float = float(sp["scale"])
		var acc: Color = sp["accent"]
		var vis := _build_sentinel_visual(p, sc, acc, str(sp["name"]))
		sentinels.append({
			"id": str(sp["id"]),
			"name": str(sp["name"]),
			"pos": p,
			"max_hp": int(sp["max_hp"]),
			"hp": int(sp["max_hp"]),
			"scale": sc,
			"accent": acc,
			"alive": true,
			"atk_cd": randf_range(2.5, 4.0),
			"telegraph_t": 0.0,
			"telegraph_pos": p,
			"telegraph_node": null,
			"hit_flash": 0.0,
			"root": vis["root"],
			"core": vis["core"],
			"wings": vis["wings"],
			"ring": vis["ring"],
			"hp_lbl": vis["hp_lbl"],
			"core_mat": vis["core_mat"],
		})

func restore_defeated(ids: Array) -> void:
	for raw_id in ids:
		var sid := str(raw_id)
		defeated_ids[sid] = true
		for s in sentinels:
			if str(s["id"]) == sid:
				s["alive"] = false
				s["hp"] = 0
				var root: Node3D = s["root"]
				if is_instance_valid(root):
					root.visible = false

func handle_player_attack(hit_pos: Vector3, combo: int, is_burst: bool, sound_fx: SoundFX) -> int:
	var hit_radius := 8.2 if is_burst else (4.4 if combo == 2 else 3.6)
	var base_dmg := 1650 if is_burst else (680 if combo == 2 else (360 if combo == 1 else 280))
	var hits := 0
	for s in sentinels:
		if not bool(s["alive"]):
			continue
		var sp: Vector3 = s["pos"]
		var d_xz := Vector2(hit_pos.x - sp.x, hit_pos.z - sp.z).length()
		if d_xz <= hit_radius + float(s["scale"]) * 1.1 and absf(hit_pos.y - sp.y) < 5.5:
			var dmg := int(round(float(base_dmg) * randf_range(0.94, 1.08)))
			s["hp"] = maxi(0, int(s["hp"]) - dmg)
			s["hit_flash"] = 0.22
			hits += 1
			_update_hp_label(s)
			_spawn_damage_popup(sp + Vector3(randf_range(-0.6, 0.6), 2.8 * float(s["scale"]), randf_range(-0.6, 0.6)), dmg, is_burst or combo == 2)
			if sound_fx != null:
				sound_fx.play_hit(is_burst or combo == 2)
			if int(s["hp"]) <= 0:
				_defeat_sentinel(s, sound_fx)
	return hits

func tick(delta: float, hero: IslandHero, sound_fx: SoundFX) -> void:
	_elapsed += delta
	for i in range(sentinels.size()):
		var s: Dictionary = sentinels[i]
		if not bool(s["alive"]):
			continue
		var core: Node3D = s["core"]
		var wings: Node3D = s["wings"]
		var ring: Node3D = s["ring"]
		var ph := float(i) * 1.3
		if is_instance_valid(core):
			core.rotation.y += delta * 1.15
			core.position.y = 2.0 + sin(_elapsed * 2.1 + ph) * 0.24
		if is_instance_valid(wings):
			wings.rotation.y -= delta * 0.85
		if is_instance_valid(ring):
			ring.rotation.y += delta * 1.4
			ring.rotation.x = sin(_elapsed * 1.3 + ph) * 0.26

		# Hit flash decay
		if float(s["hit_flash"]) > 0.0:
			s["hit_flash"] = maxf(0.0, float(s["hit_flash"]) - delta)
			var cm: StandardMaterial3D = s["core_mat"]
			if cm != null:
				var f := float(s["hit_flash"]) / 0.22
				cm.emission_energy_multiplier = lerpf(1.25, 3.6, f)

		if hero == null:
			continue
		var sp: Vector3 = s["pos"]
		var d_hero := hero.global_position.distance_to(sp)

		# Active ground shockwave telegraph countdown -> detonation
		if float(s["telegraph_t"]) > 0.0:
			s["telegraph_t"] = float(s["telegraph_t"]) - delta
			var tn: MeshInstance3D = s["telegraph_node"]
			if is_instance_valid(tn):
				var prog := clampf(1.0 - float(s["telegraph_t"]) / 1.25, 0.0, 1.0)
				var sm := tn.material_override as ShaderMaterial
				if sm != null:
					sm.set_shader_parameter("progress", prog)
			if float(s["telegraph_t"]) <= 0.0:
				if is_instance_valid(tn):
					tn.queue_free()
				s["telegraph_node"] = null
				var tp: Vector3 = s["telegraph_pos"]
				_spawn_shockwave_burst(tp, s["accent"] as Color)
				if hero.global_position.distance_to(tp) < 3.4:
					if hero._dash_timer > 0.0:
						# Perfect Dodge! Refill stamina & chime!
						hero.stamina = hero.max_stamina
						if sound_fx != null:
							sound_fx.play_dodge(true)
						emit_signal("player_perfect_dodge")
					else:
						# Gentle knockback + camera shake (no harsh instant death!)
						var kb := (hero.global_position - tp)
						kb.y = 0.0
						kb = kb.normalized() if kb.length_squared() > 0.01 else Vector3.BACK
						hero.velocity += kb * 7.5 + Vector3(0.0, 3.2, 0.0)
						hero._cam_shake = 0.055
						if sound_fx != null:
							sound_fx.play_hit(false)
		elif d_hero < 22.0:
			s["atk_cd"] = float(s["atk_cd"]) - delta
			if float(s["atk_cd"]) <= 0.0:
				s["atk_cd"] = 4.4
				s["telegraph_t"] = 1.25
				var tp := hero.global_position
				tp.y = IslandMath.get_ground_height(tp.x, tp.z, tp.y + 4.0) + 0.08
				s["telegraph_pos"] = tp
				s["telegraph_node"] = _spawn_ground_telegraph(tp)

func _defeat_sentinel(s: Dictionary, sound_fx: SoundFX) -> void:
	s["alive"] = false
	defeated_ids[str(s["id"])] = true
	var tn: Node = s["telegraph_node"]
	if tn != null and is_instance_valid(tn):
		tn.queue_free()
	s["telegraph_node"] = null
	var root: Node3D = s["root"]
	if is_instance_valid(root):
		var tw := root.create_tween()
		tw.set_parallel(true)
		tw.tween_property(root, "scale", Vector3.ONE * 0.02, 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_property(root, "position:y", root.position.y + 2.2, 0.65)
		tw.set_parallel(false)
		tw.tween_callback(func():
			if is_instance_valid(root):
				root.visible = false
		)
	_spawn_shockwave_burst(s["pos"] as Vector3, Color(0.98, 0.88, 0.52))
	if sound_fx != null:
		sound_fx.play_breakthrough()
	emit_signal("sentinel_defeated", str(s["id"]), str(s["name"]), defeated_ids.size(), sentinels.size())

func _build_sentinel_visual(pos: Vector3, sc: float, accent: Color, title: String) -> Dictionary:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * sc
	add_child(root)

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.18, 0.19, 0.28)
	dark_mat.metallic = 0.68
	dark_mat.roughness = 0.34

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.84, 0.70, 0.36)
	gold_mat.metallic = 0.82
	gold_mat.roughness = 0.28

	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = accent
	core_mat.emission_enabled = true
	core_mat.emission = accent
	core_mat.emission_energy_multiplier = 1.25
	core_mat.roughness = 0.22

	# Floating faceted crystal core
	var core := Node3D.new()
	core.position.y = 2.0
	root.add_child(core)
	for dir_y in [1.0, -1.0]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04 if dir_y > 0.0 else 0.52
		cm.bottom_radius = 0.52 if dir_y > 0.0 else 0.04
		cm.height = 1.15; cm.radial_segments = 6
		mi.mesh = cm; mi.material_override = core_mat
		mi.position.y = dir_y * 0.57
		core.add_child(mi)

	# 4 Orbiting Armored Stone-Gold Shield Petals
	var wings := Node3D.new()
	wings.position.y = 2.0
	root.add_child(wings)
	for k in range(4):
		var a := float(k) * PI * 0.5
		var petal := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.42, 1.55, 0.14)
		petal.mesh = bm; petal.material_override = dark_mat
		petal.position = Vector3(cos(a) * 1.25, 0.0, sin(a) * 1.25)
		petal.rotation.y = -a + PI * 0.5
		petal.rotation.x = 0.16
		wings.add_child(petal)

	# Rotating Brass Halo Ring
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 1.55; tm.outer_radius = 1.68; tm.rings = 32; tm.ring_segments = 8
	ring.mesh = tm; ring.material_override = gold_mat
	ring.position.y = 2.0
	root.add_child(ring)

	# Floating 3D Title & HP Bar Label
	var hp_lbl := Label3D.new()
	hp_lbl.text = "%s\n██████████ 100%%" % title
	hp_lbl.font_size = 26
	hp_lbl.pixel_size = 0.0032
	hp_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hp_lbl.modulate = Color(0.98, 0.92, 0.78)
	hp_lbl.outline_modulate = Color(0.08, 0.06, 0.14, 0.92)
	hp_lbl.outline_size = 7
	hp_lbl.position.y = 4.1
	hp_lbl.visibility_range_end = 36.0
	root.add_child(hp_lbl)

	return {"root": root, "core": core, "wings": wings, "ring": ring, "hp_lbl": hp_lbl, "core_mat": core_mat}

func _update_hp_label(s: Dictionary) -> void:
	var lbl: Label3D = s["hp_lbl"]
	if not is_instance_valid(lbl):
		return
	var ratio := clampf(float(s["hp"]) / maxf(1.0, float(s["max_hp"])), 0.0, 1.0)
	var bars := int(round(ratio * 10.0))
	var bar_s := "█".repeat(bars) + "░".repeat(10 - bars)
	lbl.text = "%s\n%s %d%%" % [str(s["name"]), bar_s, int(round(ratio * 100.0))]

func _spawn_ground_telegraph(pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6.8, 6.8)
	mi.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/boss_telegraph.gdshader")
	sm.set_shader_parameter("progress", 0.05)
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = pos
	return mi

func _spawn_shockwave_burst(pos: Vector3, col: Color) -> void:
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(7.2, 7.2)
	ring.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://assets/shaders/luxnoria_rune_circle.gdshader")
	sm.set_shader_parameter("core_color", col.lightened(0.25))
	sm.set_shader_parameter("edge_color", col.darkened(0.25))
	sm.set_shader_parameter("progress", 0.1)
	sm.set_shader_parameter("fade_alpha", 0.88)
	ring.material_override = sm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.global_position = pos + Vector3(0.0, 0.12, 0.0)
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v: float): sm.set_shader_parameter("progress", v), 0.1, 1.0, 0.55)
	tw.tween_method(func(a: float): sm.set_shader_parameter("fade_alpha", a), 0.88, 0.0, 0.62)
	tw.set_parallel(false)
	tw.tween_callback(func():
		if is_instance_valid(ring):
			ring.queue_free()
	)

func _spawn_damage_popup(pos: Vector3, dmg: int, is_crit: bool) -> void:
	var lbl := Label3D.new()
	lbl.text = ("✦ %d!" % dmg) if is_crit else str(dmg)
	lbl.font_size = 44 if is_crit else 32
	lbl.pixel_size = 0.0040
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(1.0, 0.88, 0.36) if is_crit else Color(0.95, 0.98, 1.0)
	lbl.outline_modulate = Color(0.14, 0.06, 0.04, 0.94)
	lbl.outline_size = 8
	add_child(lbl)
	lbl.global_position = pos
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", pos.y + 1.45, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.72).set_delay(0.25)
	tw.set_parallel(false)
	tw.tween_callback(func():
		if is_instance_valid(lbl):
			lbl.queue_free()
	)
