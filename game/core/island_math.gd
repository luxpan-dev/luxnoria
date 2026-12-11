class_name IslandMath
extends RefCounted

## Single Source of Truth for Luxnoria Isle (玄墟浮海灵岛)
## A ~240m sunlit fantasy archipelago surrounded by turquoise-blue sea:
##   - North-Center High Terrace: 玄墟灵院 (Academy, y = 10.5m)
##   - West Mid-Slope:            天工炼器坊 (Forge Workshop, y = 5.8m)
##   - East Meadow Valley:        万灵牧场 (Animal Sanctuary, y = 4.2m)
##   - South Harbor Cove:         晴风小镇与码头灯塔 (Harbor Town & Pier, y = 2.2m)

const SEA_LEVEL := 0.0

const ACADEMY_POS := Vector3(0.0, 10.5, -16.0)
const FORGE_POS := Vector3(-44.0, 5.8, 6.0)
const PASTURE_POS := Vector3(44.0, 4.2, 8.0)
const TOWN_POS := Vector3(0.0, 2.2, 54.0)
const LIGHTHOUSE_POS := Vector3(40.0, 5.2, 60.0)
const RUINS_CAPE_POS := Vector3(-92.0, 9.2, 66.0)
const JACARANDA_VALE_POS := Vector3(84.0, 8.2, -52.0)
const PIER_START_Z := 72.0
const PIER_END_Z := 98.0
const PIER_Y := 1.55

const SATELLITE_ISLES := [
	{"pos": Vector2(-215.0, -102.0), "r": 62.0, "h": 24.0, "name": "西海星礁"},
	{"pos": Vector2(220.0, -82.0), "r": 68.0, "h": 27.0, "name": "东海樱岛"},
	{"pos": Vector2(18.0, -242.0), "r": 72.0, "h": 34.0, "name": "北海观风屿"},
	{"pos": Vector2(-118.0, 218.0), "r": 58.0, "h": 21.0, "name": "南洋雾礁"},
]

static var _walkable_decks: Array[Dictionary] = []
static var _circle_decks: Array[Dictionary] = []

static func clear_decks() -> void:
	_walkable_decks.clear()
	_circle_decks.clear()

static func register_deck(center: Vector3, half_w: float, half_d: float, rot_y: float, top_y: float) -> void:
	_walkable_decks.append({
		"x": center.x, "z": center.z,
		"hw": half_w, "hd": half_d,
		"cr": cos(rot_y), "sr": sin(rot_y),
		"top_y": top_y,
	})

static func register_circle_deck(center: Vector3, radius: float, top_y: float) -> void:
	_circle_decks.append({
		"x": center.x, "z": center.z,
		"r2": radius * radius,
		"top_y": top_y,
	})

static func hash2d(x: float, z: float) -> float:
	var h := sin(x * 127.1 + z * 311.7) * 43758.5453123
	return h - floorf(h)

static func noise2d(x: float, z: float) -> float:
	var ix := floorf(x)
	var iz := floorf(z)
	var fx := x - ix
	var fz := z - iz
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uz := fz * fz * (3.0 - 2.0 * fz)
	var a := hash2d(ix, iz)
	var b := hash2d(ix + 1.0, iz)
	var c := hash2d(ix, iz + 1.0)
	var d := hash2d(ix + 1.0, iz + 1.0)
	return a + (b - a) * ux + (c - a) * uz + (a - b - c + d) * ux * uz

static func fbm2d(x: float, z: float, octaves: int = 3) -> float:
	var val := 0.0
	var amp := 0.52
	var freq := 1.0
	for i in range(octaves):
		val += noise2d(x * freq + float(i) * 17.3, z * freq - float(i) * 11.9) * amp
		freq *= 2.03
		amp *= 0.48
	return val

static func ridged_fbm2d(x: float, z: float, octaves: int = 3) -> float:
	var val := 0.0
	var amp := 0.56
	var freq := 1.0
	for i in range(octaves):
		var n := noise2d(x * freq + float(i) * 13.7, z * freq - float(i) * 19.3)
		var ridge := 1.0 - absf(n * 2.0 - 1.0)
		val += ridge * ridge * amp
		freq *= 2.08
		amp *= 0.48
	return val

static func smoothstep_f(e0: float, e1: float, x: float) -> float:
	if absf(e1 - e0) < 0.00001:
		return 0.0
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func _blend_plateau(cur_h: float, x: float, z: float, center: Vector3, flat_r: float, outer_r: float) -> float:
	var d := Vector2(x - center.x, z - center.z).length()
	if d >= outer_r:
		return cur_h
	var w := 1.0 - smoothstep_f(flat_r, outer_r, d)
	return lerpf(cur_h, center.y, w)

## Base smooth terrain height (seafloor down to -9m, island hills up to +25m).
static func get_base_height(x: float, z: float) -> float:
	var p := Vector2(x, z - 6.0)
	var ang := atan2(p.y, p.x)
	# Organic coastline radius: sculpted anime archipelago headlands, sea-cliff coves & south harbor bay
	var coast_r := 105.0 + sin(ang * 3.0 + 0.5) * 12.0 + cos(ang * 5.0 - 0.8) * 7.5 + sin(ang * 9.0 + 1.4) * 3.8
	# Carve gentle sandy south harbor bay around +Z
	var south_bay := exp(-pow(x / 34.0, 2.0)) * smoothstep_f(32.0, 74.0, z)
	coast_r -= south_bay * 22.0
	# Extend small headland SE for the coastal lighthouse + 2 expansive scenic peninsulas (SW Ruins Cape & NE Jacaranda Vale!)
	var lh_headland := exp(-pow((x - 40.0) / 22.0, 2.0) - pow((z - 60.0) / 22.0, 2.0))
	var sw_peninsula := exp(-pow((x - RUINS_CAPE_POS.x) / 38.0, 2.0) - pow((z - RUINS_CAPE_POS.z) / 34.0, 2.0))
	var ne_peninsula := exp(-pow((x - JACARANDA_VALE_POS.x) / 40.0, 2.0) - pow((z - JACARANDA_VALE_POS.z) / 36.0, 2.0))

	var r := p.length()
	# Steeper rocky coastal drop-offs on West/North/East cliffs while keeping South harbor beach gentle
	var cliff_steep := lerpf(0.76, 0.56, smoothstep_f(18.0, 56.0, z))
	var island_mask := 1.0 - smoothstep_f(coast_r * cliff_steep, coast_r, r)
	var sea_floor := -8.5 + (1.0 - smoothstep_f(coast_r * 0.90, coast_r * 1.45, r)) * 6.5

	# Sculpted ridged elevation: layered hills & anime-open-world craggy ridges instead of smooth blobs
	var north_slope := clampf((-z + 55.0) / 115.0, 0.0, 1.0)
	var rolling := (fbm2d(x * 0.020 + 2.1, z * 0.020 - 1.4, 3) - 0.45) * 7.2
	var crag := (ridged_fbm2d(x * 0.032 - 3.7, z * 0.032 + 5.1, 3) - 0.35) * 6.0 * smoothstep_f(0.20, 0.72, r / maxf(1.0, coast_r))
	var island_h := 1.5 + north_slope * 10.8 + (rolling + crag) * smoothstep_f(0.12, 0.60, island_mask)

	# Dramatic northern craggy sea-cliff backdrop behind the Refraction Tower (z < -38)
	var north_ridge := exp(-pow(x / 66.0, 2.0)) * smoothstep_f(-34.0, -68.0, z) * (1.0 - smoothstep_f(72.0, 98.0, -z))
	var ridge_peaks := ridged_fbm2d(x * 0.038 + 4.2, z * 0.038 - 2.6, 3)
	island_h += north_ridge * (13.0 + ridge_peaks * 15.0)

	var h := lerpf(sea_floor, island_h, island_mask)
	h = maxf(h, lerpf(-6.0, 5.2, lh_headland))
	h = maxf(h, lerpf(-7.5, RUINS_CAPE_POS.y + 3.2 * ridged_fbm2d(x * 0.05, z * 0.05, 2), sw_peninsula))
	h = maxf(h, lerpf(-7.5, JACARANDA_VALE_POS.y + 2.6 * fbm2d(x * 0.04, z * 0.04, 2), ne_peninsula))

	# Blend the major flat playable districts & new scenic peninsula plateaus cleanly into the island
	h = _blend_plateau(h, x, z, ACADEMY_POS, 21.0, 36.0)
	h = _blend_plateau(h, x, z, FORGE_POS, 14.5, 27.0)
	h = _blend_plateau(h, x, z, PASTURE_POS, 19.0, 34.0)
	h = _blend_plateau(h, x, z, TOWN_POS, 21.0, 34.0)
	h = _blend_plateau(h, x, z, LIGHTHOUSE_POS, 8.5, 17.5)
	h = _blend_plateau(h, x, z, RUINS_CAPE_POS, 12.0, 24.0)
	h = _blend_plateau(h, x, z, JACARANDA_VALE_POS, 14.0, 26.0)

	# Gentle grand stone promenade ramp connecting South Harbor Town (z=34) -> Academy Terrace (z=4)
	if absf(x) < 12.0 and z >= 0.0 and z <= 42.0:
		var road_w := 1.0 - smoothstep_f(4.2, 11.5, absf(x))
		var t_ramp := smoothstep_f(36.0, 4.0, z)
		var ramp_y := lerpf(TOWN_POS.y, ACADEMY_POS.y, t_ramp)
		h = lerpf(h, ramp_y, road_w * 0.92)

	# Sculpted craggy satellite islands (jagged sea-cliffs & terraced rock spires — ZERO smooth pudding mounds!)
	for isle in SATELLITE_ISLES:
		var ip: Vector2 = isle["pos"]
		var ir: float = float(isle["r"])
		var ih: float = float(isle["h"])
		var dv := Vector2(x - ip.x, z - ip.y)
		var d_i := dv.length()
		if d_i < ir * 1.55:
			var ia := atan2(dv.y, dv.x)
			var warped_r := ir * (0.86 + sin(ia * 3.0 + ip.x * 0.1) * 0.24 + cos(ia * 5.0 - ip.y * 0.1) * 0.14)
			var m := 1.0 - smoothstep_f(warped_r * 0.45, warped_r, d_i)
			var crag_s := ridged_fbm2d(x * 0.055 + ip.x * 0.02, z * 0.055 - ip.y * 0.02, 3)
			var terrace := floorf(m * 3.4) * 0.22 + m * 0.78
			var sat_h := -8.5 + terrace * (ih * 0.85 + 8.5 + crag_s * 14.0)
			h = maxf(h, sat_h)

	return h

## Walkable surface height including Wooden Harbor Pier & registered architectural decks.
static func get_ground_height(x: float, z: float, current_y: float = 99.0) -> float:
	var h := get_base_height(x, z)

	# Smooth continuous invisible ramp hugging the nosing of the 24 Grand Mountain Staircase steps (zero jerky step-snaps & zero leg clipping!)
	if absf(x) <= 3.35 and z >= 5.6 and z <= 36.8:
		var edge_w := smoothstep_f(5.6, 6.8, z) * (1.0 - smoothstep_f(35.4, 36.8, z))
		var stair_y := get_base_height(0.0, clampf(z - 0.50, 6.5, 35.5)) + 0.18
		if current_y >= stair_y - 1.45:
			h = maxf(h, lerpf(h, stair_y, edge_w))

	# South Harbor Wooden Pier extending over turquoise water
	if absf(x) <= 3.35 and z >= PIER_START_Z - 3.0 and z <= PIER_END_Z + 0.5:
		if current_y >= PIER_Y - 0.85:
			var ramp_t := smoothstep_f(PIER_START_Z - 3.0, PIER_START_Z + 0.5, z)
			h = maxf(h, lerpf(TOWN_POS.y, PIER_Y, ramp_t))

	for cd in _circle_decks:
		var cdx := x - float(cd["x"])
		var cdz := z - float(cd["z"])
		if cdx * cdx + cdz * cdz <= float(cd["r2"]):
			var cty: float = float(cd["top_y"])
			if current_y >= cty - 1.45:
				h = maxf(h, cty)

	for dk in _walkable_decks:
		var dx := x - float(dk["x"])
		var dz := z - float(dk["z"])
		if dx * dx + dz * dz > 900.0:
			continue
		var cr: float = dk["cr"]
		var sr: float = dk["sr"]
		var lx := dx * cr - dz * sr
		var lz := dx * sr + dz * cr
		if absf(lx) <= float(dk["hw"]) and absf(lz) <= float(dk["hd"]):
			var ty: float = float(dk["top_y"])
			if current_y >= ty - 1.45:
				h = maxf(h, ty)

	return h

static func get_terrain_normal(x: float, z: float) -> Vector3:
	var eps := 0.65
	var hl := get_base_height(x - eps, z)
	var hr := get_base_height(x + eps, z)
	var hd := get_base_height(x, z - eps)
	var hu := get_base_height(x, z + eps)
	return Vector3(hl - hr, 2.0 * eps, hd - hu).normalized()

static func get_zone_name(pos: Vector3) -> String:
	if pos.y > 38.0:
		return "晴海天穹 · 折光风道"
	for isle in SATELLITE_ISLES:
		var ip: Vector2 = isle["pos"]
		if Vector2(pos.x - ip.x, pos.z - ip.y).length() < float(isle["r"]) * 1.08:
			return "外海孤岛 · " + str(isle["name"])
	if Vector2(pos.x - ACADEMY_POS.x, pos.z - ACADEMY_POS.z).length() < 28.0:
		return "山顶 · 折光白塔观星台"
	if Vector2(pos.x - FORGE_POS.x, pos.z - FORGE_POS.z).length() < 24.0:
		return "西坡 · 西风帆坊"
	if Vector2(pos.x - PASTURE_POS.x, pos.z - PASTURE_POS.z).length() < 28.0:
		return "东谷 · 风铃草坡"
	if Vector2(pos.x - RUINS_CAPE_POS.x, pos.z - RUINS_CAPE_POS.z).length() < 26.0:
		return "西南半岛 · 望潮古遗迹"
	if Vector2(pos.x - JACARANDA_VALE_POS.x, pos.z - JACARANDA_VALE_POS.z).length() < 28.0:
		return "东北半岛 · 蓝花楹星谷"
	if Vector2(pos.x - LIGHTHOUSE_POS.x, pos.z - LIGHTHOUSE_POS.z).length() < 16.0:
		return "东南海角 · 锚光灯塔"
	if absf(pos.x) < 6.0 and pos.z > PIER_START_Z - 2.0 and pos.z < PIER_END_Z + 4.0:
		return "晴风港 · 入海木栈桥"
	if Vector2(pos.x - TOWN_POS.x, pos.z - TOWN_POS.z).length() < 30.0:
		return "南湾 · 晴风海港"
	if get_base_height(pos.x, pos.z) < 0.25:
		return "白雾浅海"
	return "光蚀之屿 · 海风山径"
