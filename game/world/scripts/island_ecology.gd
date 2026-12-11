class_name IslandEcology
extends Node3D

## Living Archipelago Ecology for Luxnoria Isle:
##   1) Animated Pasture Animals (Horse, Deer, Stag, Fox, Bull, Wolf, Flamingo, Stork) playing REAL GLB animations!
##   2) Academy & Harbor Town VRM Residents (from vrm/学院/ and vrm/镇上/) using rebuilt CleanHumanoidRig!
##   3) Circling Coastal Seagulls & Sunlit Drifting Blossom Petals

var animals: Array[Dictionary] = []
var residents: Array[Dictionary] = []
var seagulls: Array[Dictionary] = []
var collider_resolver: Callable = Callable()
var _returnees_unlocked: int = 0
var _gull_boost_t: float = 0.0
var _elapsed: float = 0.0

func populate(add_interact_cb: Callable) -> void:
	_spawn_pasture_animals(add_interact_cb)
	_spawn_island_residents(add_interact_cb)
	_spawn_coastal_seagulls()
	_spawn_drifting_petals()

func scatter_seagulls_from(origin: Vector3) -> void:
	_gull_boost_t = 5.5
	for sg in seagulls:
		sg["alt"] = clampf(float(sg["alt"]) + 6.0, 18.0, 44.0)
		sg["cx"] = lerpf(float(sg["cx"]), origin.x, 0.35)
		sg["cz"] = lerpf(float(sg["cz"]), origin.z, 0.35)

func pet_animal(animal_idx: int) -> String:
	if animal_idx < 0 or animal_idx >= animals.size():
		return ""
	var a: Dictionary = animals[animal_idx]
	a["follow_t"] = 18.0
	var node: Node3D = a["node"]
	if is_instance_valid(node):
		var heart := Label3D.new()
		heart.text = "✦ ♡"
		heart.font_size = 38
		heart.pixel_size = 0.0036
		heart.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		heart.modulate = Color(1.0, 0.72, 0.80)
		heart.outline_modulate = Color(0.20, 0.06, 0.10, 0.90)
		heart.outline_size = 6
		heart.position = Vector3(0.0, 1.8, 0.0)
		node.add_child(heart)
		var tw := heart.create_tween()
		tw.set_parallel(true)
		tw.tween_property(heart, "position:y", 2.9, 1.0)
		tw.tween_property(heart, "modulate:a", 0.0, 1.0)
		tw.set_parallel(false)
		tw.tween_callback(func():
			if is_instance_valid(heart):
				heart.queue_free()
		)
	return str(a.get("label", "小动物"))

func unlock_returning_residents(echo_count: int, add_interact_cb: Callable) -> int:
	# Returning lost islanders move back into Sunnywind Harbor as Memory Echoes awaken (1 returnee per 2 echoes)!
	var target_cnt := mini(3, int(echo_count / 2))
	if target_cnt <= _returnees_unlocked:
		return 0
	var pool := [
		{"id": "ret_quqi", "name": "曲奇", "role": "晴风海港 · 归来甜品师", "file": "vrm/镇上/甜品烘焙·曲奇.vrm", "h": 1.60,
		 "pos": IslandMath.TOWN_POS + Vector3(-8.5, 0.0, 1.5), "yaw": 0.4, "strolls": true,
		 "lines": ["海雾散开的那一刻，我突然想起了海盐布丁的配方！以后晴风港的下午茶就包在我身上吧～"]},
		{"id": "ret_aya", "name": "阿雅", "role": "晴风海港 · 星野游商", "file": "vrm/镇上/星野游商·阿雅.vrm", "h": 1.66,
		 "pos": IslandMath.TOWN_POS + Vector3(8.5, 0.0, 2.2), "yaw": -0.5, "strolls": true,
		 "lines": ["谢谢你唤醒了旧物回声！我在码头边重新摆起了星光杂货摊，等你把远航船修好一起出海！"]},
		{"id": "ret_lianyi", "name": "连漪", "role": "折光白塔 · 归来歌姬", "file": "vrm/镇上/溪畔歌姬·连漪.vrm", "h": 1.65,
		 "pos": IslandMath.ACADEMY_POS + Vector3(-7.0, 0.0, 4.0), "yaw": 0.6, "strolls": false,
		 "lines": ["十年前那首被遗忘的夏日歌谣，我终于完整记起来了……白塔的锚光也比从前更温暖了呢。"]},
	]
	var added := 0
	while _returnees_unlocked < target_cnt and _returnees_unlocked < pool.size():
		var sp: Dictionary = pool[_returnees_unlocked]
		_returnees_unlocked += 1
		if _spawn_single_resident(sp, 10 + _returnees_unlocked, add_interact_cb):
			added += 1
	if added > 0:
		VRMLoader.clear_cache()
	return added

func tick(delta: float, player_pos: Vector3, weather_mode: String = "sunny", is_night: bool = false) -> void:
	_elapsed += delta
	if _gull_boost_t > 0.0:
		_gull_boost_t = maxf(0.0, _gull_boost_t - delta)

	# 1) Living Pasture Animals (walk, graze & happily follow player after petting!)
	for a in animals:
		var node: Node3D = a["node"]
		if not is_instance_valid(node):
			continue
		if float(a.get("follow_t", 0.0)) > 0.0:
			a["follow_t"] = maxf(0.0, float(a["follow_t"]) - delta)
			var to_p := Vector2(player_pos.x - node.position.x, player_pos.z - node.position.z)
			if to_p.length() > 3.2 and to_p.length() < 32.0:
				var dir := to_p.normalized()
				var spd := float(a["speed"]) * 1.35
				node.position.x += dir.x * spd * delta
				node.position.z += dir.y * spd * delta
				if collider_resolver.is_valid():
					node.position = collider_resolver.call(node.position, 0.65)
				var gy := IslandMath.get_ground_height(node.position.x, node.position.z, node.position.y + 0.6)
				node.position.y = lerpf(node.position.y, maxf(0.35, gy), minf(1.0, delta * 10.0))
				node.rotation.y = lerp_angle(node.rotation.y, atan2(dir.x, dir.y), minf(1.0, delta * 6.0))
				_play_animal_clip(a, "walk")
			else:
				_play_animal_clip(a, "idle")
			continue
		a["timer"] = float(a["timer"]) - delta
		var state: String = str(a["state"])
		if float(a["timer"]) <= 0.0:
			if state == "walk":
				a["state"] = "idle"
				a["timer"] = randf_range(2.2, 4.8)
				_play_animal_clip(a, "idle")
			else:
				a["state"] = "walk"
				a["timer"] = randf_range(3.0, 6.0)
				var home: Vector3 = a["home"]
				var rad: float = float(a["roam_r"])
				var ang := randf() * TAU
				var dist := randf_range(2.0, rad)
				a["target"] = Vector3(home.x + cos(ang) * dist, 0.0, home.z + sin(ang) * dist)
				_play_animal_clip(a, "walk")

		if str(a["state"]) == "walk":
			var tgt: Vector3 = a["target"]
			var diff := Vector2(tgt.x - node.position.x, tgt.z - node.position.z)
			if diff.length() < 0.65:
				a["state"] = "idle"
				a["timer"] = randf_range(2.0, 4.2)
				_play_animal_clip(a, "idle")
			else:
				var dir := diff.normalized()
				var spd: float = float(a["speed"])
				node.position.x += dir.x * spd * delta
				node.position.z += dir.y * spd * delta
				if collider_resolver.is_valid():
					node.position = collider_resolver.call(node.position, 0.65)
				var gy := IslandMath.get_ground_height(node.position.x, node.position.z, node.position.y + 0.6)
				node.position.y = lerpf(node.position.y, maxf(0.35, gy), minf(1.0, delta * 10.0))
				var want_yaw := atan2(dir.x, dir.y)
				node.rotation.y = lerp_angle(node.rotation.y, want_yaw, minf(1.0, delta * 5.0))

	# 2) Academy & Harbor Town Residents (clean gait + friendly head-turn when player walks near!)
	for r in residents:
		var node: Node3D = r["node"]
		var rig: CleanHumanoidRig = r["rig"]
		if not is_instance_valid(node):
			continue
		var d_player := Vector2(player_pos.x - node.position.x, player_pos.z - node.position.z)
		var speed_now := 0.0
		if d_player.length() < 5.2:
			# Pause, warmly face the approaching player, and make gentle eye contact
			var face_yaw := atan2(-d_player.x, -d_player.y)
			node.rotation.y = lerp_angle(node.rotation.y, face_yaw, minf(1.0, delta * 4.5))
			rig.look_yaw = lerpf(rig.look_yaw, clampf(wrapf(face_yaw - node.rotation.y, -PI, PI), -0.45, 0.45), minf(1.0, delta * 6.0))
			rig.look_pitch = lerpf(rig.look_pitch, sin(_elapsed * 1.6) * 0.05, minf(1.0, delta * 5.0))
		elif weather_mode == "rain" and bool(r["strolls"]):
			# Seek shelter under nearest awning / porch during rain!
			var sh: Vector3 = r.get("shelter", r["home"])
			var diff_s := Vector2(sh.x - node.position.x, sh.z - node.position.z)
			if diff_s.length() > 0.75:
				var dir_s := diff_s.normalized()
				speed_now = 2.65
				node.position.x += dir_s.x * speed_now * delta
				node.position.z += dir_s.y * speed_now * delta
				if collider_resolver.is_valid():
					node.position = collider_resolver.call(node.position, 0.45)
				node.position.y = IslandMath.get_ground_height(node.position.x, node.position.z, node.position.y + 0.5)
				node.rotation.y = lerp_angle(node.rotation.y, atan2(-dir_s.x, -dir_s.y), minf(1.0, delta * 7.0))
		elif is_night and bool(r["strolls"]) and r.has("night_spot"):
			# Gather near warm Harbor lamps at night!
			var ns: Vector3 = r["night_spot"]
			var diff_n := Vector2(ns.x - node.position.x, ns.z - node.position.z)
			if diff_n.length() > 1.1:
				var dir_n := diff_n.normalized()
				speed_now = 1.65
				node.position.x += dir_n.x * speed_now * delta
				node.position.z += dir_n.y * speed_now * delta
				if collider_resolver.is_valid():
					node.position = collider_resolver.call(node.position, 0.45)
				node.position.y = IslandMath.get_ground_height(node.position.x, node.position.z, node.position.y + 0.5)
				node.rotation.y = lerp_angle(node.rotation.y, atan2(-dir_n.x, -dir_n.y), minf(1.0, delta * 5.0))
		elif bool(r["strolls"]):
			rig.look_yaw = lerpf(rig.look_yaw, sin(_elapsed * 0.65 + float(r["base_yaw"])) * 0.18, minf(1.0, delta * 2.5))
			rig.look_pitch = lerpf(rig.look_pitch, 0.0, minf(1.0, delta * 3.0))
			r["timer"] = float(r["timer"]) - delta
			if float(r["timer"]) <= 0.0:
				r["walking"] = not bool(r["walking"])
				r["timer"] = randf_range(3.0, 6.0)
				if bool(r["walking"]):
					var home: Vector3 = r["home"]
					var a_r := randf() * TAU
					var d_r := randf_range(2.5, 6.5)
					r["target"] = Vector3(home.x + cos(a_r) * d_r, 0.0, home.z + sin(a_r) * d_r)
			if bool(r["walking"]):
				var tgt: Vector3 = r["target"]
				var diff := Vector2(tgt.x - node.position.x, tgt.z - node.position.z)
				if diff.length() < 0.55:
					r["walking"] = false
					r["timer"] = randf_range(2.4, 5.0)
				else:
					var dir := diff.normalized()
					speed_now = 1.85
					node.position.x += dir.x * speed_now * delta
					node.position.z += dir.y * speed_now * delta
					if collider_resolver.is_valid():
						node.position = collider_resolver.call(node.position, 0.45)
					node.position.y = IslandMath.get_ground_height(node.position.x, node.position.z, node.position.y + 0.5)
					node.rotation.y = lerp_angle(node.rotation.y, atan2(-dir.x, -dir.y), minf(1.0, delta * 6.0))
		else:
			node.rotation.y = lerp_angle(node.rotation.y, float(r["base_yaw"]), minf(1.0, delta * 2.5))

		rig.update(delta, _elapsed, speed_now, false, false)

	# 3) Soaring Coastal Seagulls (speed up dramatically when North Bell rings!)
	var gull_spd_k := 2.2 if _gull_boost_t > 0.0 else 1.0
	for sg in seagulls:
		var node: Node3D = sg["node"]
		if not is_instance_valid(node):
			continue
		var ang: float = _elapsed * float(sg["omega"]) * gull_spd_k + float(sg["phase"])
		var rad: float = float(sg["radius"])
		var cx: float = float(sg["cx"])
		var cz: float = float(sg["cz"])
		var nx := cx + cos(ang) * rad
		var nz := cz + sin(ang) * rad
		var ny := float(sg["alt"]) + sin(_elapsed * 1.4 + float(sg["phase"])) * 1.8
		var dir := Vector2(nx - node.position.x, nz - node.position.z)
		node.position = Vector3(nx, ny, nz)
		if dir.length_squared() > 0.0001:
			node.rotation.y = atan2(-dir.x, -dir.y)
		var lw: Node3D = sg["lw"]
		var rw: Node3D = sg["rw"]
		var flap := sin(_elapsed * 6.5 + float(sg["phase"])) * 0.42
		if is_instance_valid(lw): lw.rotation.z = flap
		if is_instance_valid(rw): rw.rotation.z = -flap

func _spawn_pasture_animals(add_interact_cb: Callable) -> void:
	var specs := [
		{"file": "glb/Horse_White.glb", "label": "晴风白马", "h": 1.65, "pos": IslandMath.PASTURE_POS + Vector3(-5.0, 0.0, 2.0), "r": 9.5, "spd": 1.85},
		{"file": "glb/Horse_White.glb", "label": "云蹄小白马", "h": 1.55, "pos": IslandMath.PASTURE_POS + Vector3(4.5, 0.0, -3.5), "r": 9.5, "spd": 1.75},
		{"file": "glb/Deer.glb", "label": "草坡梅花鹿", "h": 1.35, "pos": IslandMath.PASTURE_POS + Vector3(6.0, 0.0, 4.0), "r": 10.0, "spd": 1.65},
		{"file": "glb/Stag.glb", "label": "森林牡鹿", "h": 1.60, "pos": IslandMath.PASTURE_POS + Vector3(-2.0, 0.0, 7.5), "r": 10.5, "spd": 1.70},
		{"file": "glb/Fox.glb", "label": "栖光小狐狸", "h": 0.68, "pos": IslandMath.PASTURE_POS + Vector3(-8.0, 0.0, -4.0), "r": 8.0, "spd": 1.90},
		{"file": "glb/Fox.glb", "label": "海港小狐狸", "h": 0.65, "pos": IslandMath.TOWN_POS + Vector3(8.5, 0.0, 12.0), "r": 5.5, "spd": 1.60},
		{"file": "glb/Bull.glb", "label": "牧场耕牛", "h": 1.50, "pos": IslandMath.PASTURE_POS + Vector3(9.0, 0.0, -1.5), "r": 7.5, "spd": 1.25},
		{"file": "glb/Wolf.glb", "label": "西风灰狼", "h": 0.92, "pos": IslandMath.FORGE_POS + Vector3(8.0, 0.0, 7.0), "r": 6.5, "spd": 1.80},
		{"file": "glb/Flamingo.glb", "label": "浅滩火烈鸟", "h": 1.05, "pos": Vector3(24.0, 0.0, 62.0), "r": 5.0, "spd": 1.05},
		{"file": "glb/Stork.glb", "label": "海湾白鹳", "h": 1.05, "pos": Vector3(-26.0, 0.0, 64.0), "r": 5.0, "spd": 1.05},
	]
	for sp in specs:
		var inst := VRMLoader.load_model_instance(str(sp["file"]), float(sp["h"]), false, true)
		if inst == null:
			continue
		var p: Vector3 = sp["pos"]
		p.y = maxf(0.35, IslandMath.get_base_height(p.x, p.z))
		inst.position = p
		inst.rotation.y = randf() * TAU
		add_child(inst)
		VRMLoader.attach_contact_shadow(inst, float(sp["h"]) * 0.9, 0.45)

		var ap := _find_anim_player(inst)
		var clips := _classify_animal_clips(ap)
		var a_idx := animals.size()
		var entry := {
			"node": inst,
			"label": str(sp["label"]),
			"ap": ap,
			"clips": clips,
			"home": p,
			"target": p,
			"roam_r": float(sp["r"]),
			"speed": float(sp["spd"]),
			"state": "idle",
			"timer": randf_range(0.8, 3.2),
			"follow_t": 0.0,
		}
		_play_animal_clip(entry, "idle")
		animals.append(entry)
		add_interact_cb.call({
			"id": "pet_animal_%d" % a_idx,
			"node": inst,
			"pos": p,
			"radius": 2.8,
			"prompt": "按 [E] 轻抚 %s" % str(sp["label"]),
			"type": "animal",
			"animal_idx": a_idx,
		})

func _spawn_island_residents(add_interact_cb: Callable) -> void:
	var roster := [
		# 山顶 · 折光白塔观星台
		{"id": "dean_baize", "name": "白泽先生", "role": "折光白塔 · 旧钟表匠", "file": "vrm/学院/玄墟院长·白泽.vrm", "h": 1.78, "pos": IslandMath.ACADEMY_POS + Vector3(0.0, 0.0, -7.8), "yaw": 0.0, "strolls": false,
		 "lines": ["醒来了吗，漂流者？这座山顶白塔的锚光已经微弱了十年，只有听得见回声的人才能唤醒它。", "站到南侧观海露台跃起，空中按 [Space] 展开折光风帆，就能乘海风俯瞰晴风港与三座雾外孤岛。"]},
		{"id": "senior_muyu", "name": "沐羽", "role": "观星台 · 记风学姐", "file": "vrm/学院/总务学姐·沐羽.vrm", "h": 1.68, "pos": IslandMath.ACADEMY_POS + Vector3(7.2, 0.0, 2.5), "yaw": -0.7, "strolls": true,
		 "lines": ["总觉得昨天下午的海风和十年前一模一样……可我怎么也记不起，当年是谁陪我们在露台看日落了。", "按 [1-4] 或 [Tab] 可以零卡顿切换同行的四位伙伴；岛上的晴空、细雨、晚霞与雾夜也会随海风悄然流转。"]},
		{"id": "student_qingya", "name": "青芽", "role": "风铃草坡 · 绘本画师", "file": "vrm/学院/生态学员·青芽.vrm", "h": 1.62, "pos": IslandMath.PASTURE_POS + Vector3(-2.5, 0.0, -8.5), "yaw": 0.35, "strolls": true,
		 "lines": ["怕白雾又把谁的笑脸抹掉，我每天都来风铃草坡把白马、梅花鹿和阳光画进水彩本里。", "刚才听见草坡深处飘过一段口琴声，像极了很久以前的夏天……"]},
		# 西坡 · 西风帆坊
		{"id": "master_moshu", "name": "墨枢", "role": "西风帆坊 · 老帆匠", "file": "vrm/学院/炼器司匠·墨枢.vrm", "h": 1.75, "pos": IslandMath.FORGE_POS + Vector3(3.8, 0.0, -4.2), "yaw": -0.5, "strolls": false,
		 "lines": ["西坡风车日夜鼓风，为工坊的折光风帆与渡海白帆船提供风压。", "绯樱那丫头嘴上喊着造好船就离开白雾之海，可每次快完工又偷偷把船骨拆掉重磨。"]},
		# 南湾 · 晴风海港
		{"id": "town_zibai", "name": "子白", "role": "晴风海港 · 守港旅人", "file": "vrm/镇上/巡镇侠客·子白.vrm", "h": 1.72, "pos": IslandMath.TOWN_POS + Vector3(-5.2, 0.0, 5.5), "yaw": 0.65, "strolls": true,
		 "lines": ["退潮时木栈桥尽头总能捡到不属于这个时代的旧物件，摸上去还有余温。", "等黄昏海雾升起时，东南海角的锚光灯塔会把光柱打向雾外的三座孤岛。"]},
		{"id": "town_rongwei", "name": "绒尾", "role": "晴风海港 · 茶馆少女", "file": "vrm/镇上/牧场保育·绒尾.vrm", "h": 1.63, "pos": IslandMath.TOWN_POS + Vector3(5.8, 0.0, 7.2), "yaw": -0.8, "strolls": true,
		 "lines": ["海风茶馆刚泡好海盐柠檬茶～只要港口还亮着灯，走失在雾里的人就总能找到回来的路。"]},
	]

	for i in range(roster.size()):
		_spawn_single_resident(roster[i], i, add_interact_cb)

func _spawn_single_resident(sp: Dictionary, idx: int, add_interact_cb: Callable) -> bool:
	var inst := VRMLoader.load_model_instance(str(sp["file"]), float(sp["h"]), true, true)
	if inst == null:
		return false
	var p: Vector3 = sp["pos"]
	p.y = IslandMath.get_ground_height(p.x, p.z, p.y + 4.0)
	inst.position = p
	inst.rotation.y = float(sp["yaw"])
	add_child(inst)
	VRMLoader.attach_contact_shadow(inst, 1.05, 0.48)

	var rig := CleanHumanoidRig.new()
	rig.bind(inst, float(idx) * 1.7 + 0.5)

	var lbl := Label3D.new()
	lbl.text = "%s\n%s" % [str(sp["name"]), str(sp["role"])]
	lbl.font_size = 24
	lbl.pixel_size = 0.0024
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(0.96, 0.97, 0.92)
	lbl.outline_modulate = Color(0.08, 0.12, 0.14, 0.90)
	lbl.outline_size = 6
	lbl.position.y = float(sp["h"]) + 0.28
	lbl.visibility_range_end = 22.0
	inst.add_child(lbl)

	# Rain shelter & warm nighttime gathering spot
	var shelter_p := p + Vector3(0.0, 0.0, -3.5)
	var night_p := IslandMath.TOWN_POS + Vector3(sin(float(idx) * 1.3) * 4.5, 0.0, 3.5 + cos(float(idx)) * 2.5)
	if p.distance_to(IslandMath.TOWN_POS) > 36.0:
		night_p = p

	residents.append({
		"node": inst,
		"rig": rig,
		"home": p,
		"target": p,
		"shelter": shelter_p,
		"night_spot": night_p,
		"base_yaw": float(sp["yaw"]),
		"strolls": bool(sp["strolls"]),
		"walking": false,
		"timer": randf_range(1.5, 4.0),
	})
	add_interact_cb.call({
		"id": str(sp["id"]),
		"node": inst,
		"pos": p,
		"radius": 3.4,
		"prompt": "按 [E] 与 %s 交谈" % str(sp["name"]),
		"type": "npc",
		"speaker": "%s · %s" % [str(sp["name"]), str(sp["role"])],
		"lines": sp["lines"],
	})
	return true

func _spawn_coastal_seagulls() -> void:
	var g_mat := StandardMaterial3D.new()
	g_mat.albedo_color = Color(0.96, 0.97, 0.98)
	g_mat.roughness = 0.72
	for i in range(8):
		var root := Node3D.new()
		add_child(root)
		var body := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.16; bm.height = 0.52; bm.radial_segments = 8; bm.rings = 4
		body.mesh = bm; body.material_override = g_mat; body.rotation.x = PI * 0.5
		root.add_child(body)

		var lw := Node3D.new()
		var rw := Node3D.new()
		root.add_child(lw); root.add_child(rw)
		for side_pair in [[lw, -1.0], [rw, 1.0]]:
			var wn: Node3D = side_pair[0]
			var s: float = side_pair[1]
			var wm := MeshInstance3D.new()
			var wb := BoxMesh.new()
			wb.size = Vector3(0.75, 0.04, 0.24)
			wm.mesh = wb; wm.material_override = g_mat; wm.position.x = s * 0.38
			wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wn.add_child(wm)

		seagulls.append({
			"node": root, "lw": lw, "rw": rw,
			"cx": randf_range(-25.0, 25.0),
			"cz": randf_range(20.0, 82.0),
			"radius": randf_range(22.0, 52.0),
			"alt": randf_range(16.0, 32.0),
			"omega": randf_range(0.18, 0.32) * (1.0 if i % 2 == 0 else -1.0),
			"phase": float(i) * 0.9,
		})

func _spawn_drifting_petals() -> void:
	var p := GPUParticles3D.new()
	p.name = "IslandBreezePetals"
	p.amount = 54
	p.lifetime = 7.0
	p.position = IslandMath.ACADEMY_POS + Vector3(0.0, 6.0, 12.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(45.0, 6.0, 45.0)
	pm.direction = Vector3(0.7, -0.25, 0.35)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.8
	pm.gravity = Vector3(0.0, -0.22, 0.0)
	pm.scale_min = 0.05
	pm.scale_max = 0.09
	p.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.16, 0.10)
	var qmat := StandardMaterial3D.new()
	qmat.albedo_color = Color(1.0, 0.96, 0.84, 0.72)
	qmat.emission_enabled = true
	qmat.emission = Color(1.0, 0.90, 0.64)
	qmat.emission_energy_multiplier = 0.45
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = qmat
	p.draw_pass_1 = qm
	add_child(p)

func _classify_animal_clips(ap: AnimationPlayer) -> Dictionary:
	var out := {}
	if ap == null:
		return out
	for an in ap.get_animation_list():
		var s := String(an)
		var low := s.to_lower()
		# Never pick death/hit/attack clips for peaceful pasture animals!
		if low.contains("death") or low.contains("die") or low.contains("dead") or low.contains("attack") or low.contains("hit"):
			continue
		var clip := ap.get_animation(s)
		if clip != null:
			clip.loop_mode = Animation.LOOP_LINEAR
		if (low.contains("idle") or low.contains("eat") or low.contains("graze")) and not out.has("idle"):
			out["idle"] = s
		elif (low.contains("walk") or low.contains("trot")) and not out.has("walk"):
			out["walk"] = s
		elif (low.contains("run") or low.contains("gallop")) and not out.has("run"):
			out["run"] = s
	if not out.has("idle") and out.has("walk"):
		out["idle"] = out["walk"]
	if not out.has("walk") and out.has("idle"):
		out["walk"] = out["idle"]
	return out

func _play_animal_clip(a: Dictionary, mode: String) -> void:
	var ap: AnimationPlayer = a["ap"]
	var clips: Dictionary = a["clips"]
	if ap == null or not clips.has(mode):
		return
	var cname := str(clips[mode])
	if ap.current_animation != cname:
		ap.play(cname, 0.25)

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var f := _find_anim_player(c)
		if f != null:
			return f
	return null
