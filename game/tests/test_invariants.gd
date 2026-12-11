extends Node
## 《光蚀之屿 · Luxnoria》核心系统不变量单元测试（无世界实例化，毫秒级，headless 可跑）
## 运行: ./qa/run_qa.sh --unit
## 或:   tools/Godot.app/Contents/MacOS/Godot --headless --path game res://tests/test_runner.tscn

var _fails: Array[String] = []
var _pass_count := 0

func _check(label: String, ok: bool) -> void:
	if ok:
		_pass_count += 1
		print("  PASS  %s" % label)
	else:
		_fails.append(label)
		print("  FAIL  %s" % label)

func _ready() -> void:
	print("[UnitTests] Luxnoria invariant tests (headless)")

	# —— 1) 主角移动/体力/手感常量与 4 人小队配置不变量 ——
	_check("hero speed curve monotonic (walk < jog < sprint < flight_cruise < flight_sprint)",
		IslandHero.WALK_SPEED < IslandHero.JOG_SPEED and
		IslandHero.JOG_SPEED < IslandHero.SPRINT_SPEED and
		IslandHero.SPRINT_SPEED < IslandHero.FLIGHT_CRUISE and
		IslandHero.FLIGHT_CRUISE < IslandHero.FLIGHT_SPRINT)
	_check("hero coyote & jump buffer positive and bounded (0 < t <= 0.25s)",
		IslandHero.COYOTE_SEC > 0.0 and IslandHero.COYOTE_SEC <= 0.25 and
		IslandHero.JUMP_BUF_SEC > 0.0 and IslandHero.JUMP_BUF_SEC <= 0.25)
	_check("hero jump velocity & gravity sane (can clear 1.5m step)",
		IslandHero.JUMP_VEL > 6.0 and IslandHero.GRAVITY > 12.0 and
		(IslandHero.JUMP_VEL * IslandHero.JUMP_VEL) / (2.0 * IslandHero.GRAVITY) >= 1.5)
	_check("party presets count == 4", IslandHero.PARTY_PRESETS.size() == 4)
	var presets_ok := true
	for preset in IslandHero.PARTY_PRESETS:
		var sp: Dictionary = preset
		var scene_p := str(sp.get("scene", ""))
		var h := float(sp.get("height", 0.0))
		var wc: Array = sp.get("wing_colors", [])
		if not ResourceLoader.exists(scene_p) or h < 1.3 or h > 2.1 or wc.size() != 3:
			presets_ok = false
			print("    INVALID PRESET: %s (scene=%s, h=%.2f)" % [str(sp.get("name", "?")), scene_p, h])
	_check("all 4 party presets have existing native VRM scene, valid height & 3 wing colors", presets_ok)

	# —— 2) 群岛地形、踏面注册与外岛几何不变量（IslandMath）——
	IslandMath.clear_decks()
	var h1 := IslandMath.get_base_height(12.5, -34.0)
	var h2 := IslandMath.get_base_height(12.5, -34.0)
	_check("island terrain height deterministic", is_equal_approx(h1, h2))
	_check("island terrain height finite", is_finite(h1))
	var n_test := IslandMath.get_terrain_normal(12.5, -34.0)
	_check("island terrain normal unit length & upward", is_equal_approx(n_test.length(), 1.0) and n_test.y > 0.0)

	var i_acad := IslandMath.get_base_height(IslandMath.ACADEMY_POS.x, IslandMath.ACADEMY_POS.z)
	var i_forge := IslandMath.get_base_height(IslandMath.FORGE_POS.x, IslandMath.FORGE_POS.z)
	var i_pasture := IslandMath.get_base_height(IslandMath.PASTURE_POS.x, IslandMath.PASTURE_POS.z)
	var i_town := IslandMath.get_base_height(IslandMath.TOWN_POS.x, IslandMath.TOWN_POS.z)
	var i_sea := IslandMath.get_base_height(150.0, 150.0)
	_check("island elevation tiers: academy > forge > pasture > town > sea",
		i_acad > i_forge and i_forge > i_pasture and i_pasture > i_town and i_town > 0.5 and i_sea < -1.0)

	var pier_y := IslandMath.get_ground_height(0.0, 86.0, 2.5)
	_check("harbor pier walkable above sea level", is_equal_approx(pier_y, IslandMath.PIER_Y) and pier_y > 1.0)

	var all_isles_above_sea := IslandMath.SATELLITE_ISLES.size() == 4
	for isle in IslandMath.SATELLITE_ISLES:
		var ip: Vector2 = isle["pos"]
		if IslandMath.get_base_height(ip.x, ip.y) <= 5.0:
			all_isles_above_sea = false
	_check("all 4 outer satellite islands rise cleanly above sea (>5m)", all_isles_above_sea)

	IslandMath.register_circle_deck(Vector3(10.0, 0.0, 10.0), 3.0, 25.0)
	IslandMath.register_deck(Vector3(30.0, 0.0, 10.0), 2.0, 2.0, 0.0, 26.0)
	_check("circle deck elevates ground when above deck",
		is_equal_approx(IslandMath.get_ground_height(10.0, 10.0, 26.0), 25.0))
	_check("circle deck ignored when actor is underneath (no ceiling snap)",
		IslandMath.get_ground_height(10.0, 10.0, 15.0) < 20.0)
	_check("rect deck elevates ground when above deck",
		is_equal_approx(IslandMath.get_ground_height(30.0, 10.0, 27.0), 26.0))
	IslandMath.clear_decks()

	# —— 3) CleanHumanoidRig 无翘腿步态不变量 ——
	var stance_l := CleanHumanoidRig.evaluate_leg_angles(5.5, PI)
	var swing_l := CleanHumanoidRig.evaluate_leg_angles(5.5, 0.35)
	_check("clean gait stance knee straight (< 0.16 rad, no awkward cocked leg)", float(stance_l["knee"]) < 0.16)
	_check("clean gait swing knee natural tuck (0.45..1.10 rad)", float(swing_l["knee"]) >= 0.45 and float(swing_l["knee"]) <= 1.10)
	_check("clean gait zero speed = zero stride rate", CleanHumanoidRig.stride_rate_for_speed(0.0) == 0.0)
	_check("clean gait monotonic stride rate",
		CleanHumanoidRig.stride_rate_for_speed(8.8) > CleanHumanoidRig.stride_rate_for_speed(5.5) and
		CleanHumanoidRig.stride_rate_for_speed(5.5) > CleanHumanoidRig.stride_rate_for_speed(2.7))

	# —— 4) 4 位主角 VRM 官方骨骼绑定 & 通用动捕重定向验证 ——
	var req_bones := ["hips", "spine", "head", "l_upper_arm", "l_lower_arm", "r_upper_arm", "r_lower_arm", "l_upper_leg", "l_lower_leg", "r_upper_leg", "r_lower_leg", "l_foot", "r_foot"]
	for preset in IslandHero.PARTY_PRESETS:
		var inst := VRMLoader.load_model_instance(str(preset["file"]), float(preset["height"]), false, false)
		var rig_t := CleanHumanoidRig.new()
		var all_ok := inst != null
		if all_ok:
			rig_t.bind(inst)
			for rk in req_bones:
				if not rig_t.bones.has(rk):
					all_ok = false
					print("    MISSING BONE [%s] on %s" % [rk, str(preset["name"])])
			inst.free()
		_check("vrm rig bound all 13 limb/spine bones: %s" % str(preset["name"]), all_ok)
	VRMLoader.clear_cache()

	# Verify native VRM + MocapRetargetLibrary core clips & zero leak cleanup
	var native_packed := ResourceLoader.load(str(IslandHero.PARTY_PRESETS[0]["scene"])) as PackedScene
	var mocap_ok := false
	var sit_ok := false
	var glide_ok := false
	if native_packed != null:
		var avatar := native_packed.instantiate() as Node3D
		if avatar != null:
			var minfo := MocapRetargetLibrary.bind_to_avatar(avatar, "graceful_maiden")
			var ap: AnimationPlayer = minfo.get("anim_player")
			var lp := String(MocapRetargetLibrary.LIB_NAME) + "/"
			if ap != null:
				mocap_ok = ap.has_animation(lp + "Idle") and ap.has_animation(lp + "Walk") and ap.has_animation(lp + "Jog_Fwd") and ap.has_animation(lp + "Sprint")
				sit_ok = ap.has_animation(lp + "Sitting_Idle") or ap.has_animation(lp + "Sitting_Idle_Loop")
				glide_ok = ap.has_animation(lp + "Graceful_Glide") and ap.has_animation(lp + "Graceful_Fall")
			avatar.free()
	MocapRetargetLibrary.clear_cache()
	_check("mocap retarget library builds Idle/Walk/Jog_Fwd/Sprint on native VRM", mocap_ok)
	_check("mocap retarget library builds Sitting_Idle clip (Loop-strip safe)", sit_ok)
	_check("mocap retarget library synthesizes Graceful_Glide & Graceful_Fall", glide_ok)

	# —— 5) 记忆回声任务 & 蚀影守卫战斗 & 御风风环系统不变量 ——
	var eq := EchoQuestSystem.new()
	add_child(eq)
	var eq_spots: Array = []
	eq.setup(func(sp: Dictionary): eq_spots.append(sp), true)
	_check("echo quest system registers all 6 memory echoes", eq.echoes.size() == 6 and eq_spots.size() == 6)
	var first_id := str(eq.echoes[0]["id"])
	var col_res := eq.collect_echo(first_id)
	var dup_res := eq.collect_echo(first_id)
	_check("echo collection succeeds once and rejects duplicate collection",
		not col_res.is_empty() and dup_res.is_empty() and eq.is_echo_collected(first_id))
	eq.queue_free()

	var ms := MistSentinelSystem.new()
	add_child(ms)
	ms.setup()
	_check("mist sentinel system spawns 4 sentinels with positive HP", ms.sentinels.size() == 4 and int(ms.sentinels[0]["hp"]) > 0)
	var s0_pos: Vector3 = ms.sentinels[0]["pos"]
	var hp_before := int(ms.sentinels[0]["hp"])
	var hits := ms.handle_player_attack(s0_pos, 0, false, null)
	_check("sentinel takes melee damage within hit radius", hits == 1 and int(ms.sentinels[0]["hp"]) < hp_before)
	var miss_hits := ms.handle_player_attack(s0_pos + Vector3(0.0, 20.0, 0.0), 0, false, null)
	_check("sentinel rejects high-altitude air-to-ground slash (vertical limit)", miss_hits == 0)
	ms.queue_free()

	var sw := SkyWindCurrents.new()
	add_child(sw)
	sw.build_all()
	_check("sky wind currents build 6 updrafts and 20 boost rings", sw.updrafts.size() == 6 and sw.boost_rings.size() == 20)
	sw.queue_free()

	# —— 6) PCK 兼容数据完整性 ——
	GameData.ensure_loaded()
	_check("GameData loads quests.json (6 main chapters)", GameData.quests.size() == 6)
	_check("GameData loads lore.json cleanly", GameData.realms.size() > 0 or GameData.companions.size() > 0)

	print("[UnitTests] %d passed, %d failed" % [_pass_count, _fails.size()])
	if _fails.size() > 0:
		print("[UnitTests] FAILED: %s" % "; ".join(_fails))
	call_deferred("_finish_tests")

func _finish_tests() -> void:
	get_tree().quit(1 if _fails.size() > 0 else 0)
