class_name WorldMath
extends RefCounted

const SPIRIT_TREE_POS := Vector3(0.0, 0.0, -25.0)
const FORGE_FURNACE_POS := Vector3(-11.5, 0.0, -6.5)
const BEAST_PADDOCK_POS := Vector3(12.2, 0.0, -4.5)
const COOKPOT_POS := Vector3(-11.5, 0.0, -6.5) # Alias kept for legacy callers -> West Wing Starfire Forge Furnace!

# 4 Luxnoria Scenic Megastructure & Outer-Zone Biome Anchors (shared single source of truth!)
const NORTH_WIND_NEST_POS := Vector3(0.0, 64.0, -170.0)
const WEST_RELIC_CANYON_POS := Vector3(-188.0, -16.0, 8.0)
const EAST_STAR_TOWER_POS := Vector3(212.0, 82.0, -32.0)
const EAST_SPIRIT_SPRING_POS := Vector3(156.0, 14.0, 18.0)
const SOUTH_RUIN_HEATH_POS := Vector3(16.0, 4.0, 142.0)

static var house_floors: Array[Dictionary] = []

static func clear_house_floors() -> void:
	house_floors.clear()

static func register_house_floor(pos: Vector3, rot_y: float, w: float, d: float, scale_xz: float, floor_h: float, eave_h: float = 4.15, roof_rise: float = 2.05) -> void:
	house_floors.append({
		"pos": pos, "rot_y": rot_y, "cos_r": cos(rot_y), "sin_r": sin(rot_y),
		"w": w, "d": d, "sc": scale_xz, "floor_h": floor_h,
		"eave_h": eave_h, "roof_rise": roof_rise,
	})

static func hash2d(x: float, z: float) -> float:
	var h := sin(x * 127.1 + z * 311.7) * 43758.5453123
	return h - floorf(h)

static func value_noise2d(x: float, z: float) -> float:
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
		val += value_noise2d(x * freq + float(i) * 19.1, z * freq - float(i) * 13.7) * amp
		freq *= 2.04
		amp *= 0.48
	return val

static func ridged2d(x: float, z: float, octaves: int = 3) -> float:
	var total := 0.0
	var amp := 0.55
	var freq := 1.0
	var weight := 1.0
	for i in range(octaves):
		var s := 1.0 - absf(value_noise2d(x * freq + float(i) * 23.7, z * freq - float(i) * 17.3) * 2.0 - 1.0)
		s = s * s * weight
		weight = clampf(s * 1.8, 0.15, 1.0)
		total += s * amp
		freq *= 2.1
		amp *= 0.48
	return total

static func smoothstep_f(edge0: float, edge1: float, x: float) -> float:
	if abs(edge1 - edge0) < 0.00001:
		return 0.0
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## Water basin & meandering river channel depression (0..3.2m)
static func get_water_depression(x: float, z: float) -> float:
	var max_d := 0.0
	# West Spirit Lake (-115, 78)
	var w_dist := Vector2((x + 115.0) / 42.0, (z - 78.0) / 30.0).length()
	if w_dist < 1.25:
		max_d = maxf(max_d, (1.0 - smoothstep_f(0.58, 1.18, w_dist)) * 3.1)

	# Southeast Emerald Lake (145, 130)
	var e_dist := Vector2((x - 145.0) / 62.0, (z - 130.0) / 44.0).length()
	if e_dist < 1.25:
		max_d = maxf(max_d, (1.0 - smoothstep_f(0.60, 1.18, e_dist)) * 3.4)

	# Meandering River connecting West Lake -> South Valley -> SE Lake
	var river_z := 98.0 + sin(x * 0.022) * 24.0 + x * 0.14
	if x > -145.0 and x < 175.0:
		var d_riv := absf(z - river_z)
		if d_riv < 22.0:
			var bank := (1.0 - smoothstep_f(5.5, 20.0, d_riv)) * 2.35
			max_d = maxf(max_d, bank)

	# North Spirit Waterfall Plunge Pool (0, -138) fed by the 118m North Cliff Waterfall!
	var n_pool := Vector2(x / 36.0, (z + 138.0) / 28.0).length()
	if n_pool < 1.25:
		max_d = maxf(max_d, (1.0 - smoothstep_f(0.55, 1.18, n_pool)) * 3.4)

	return max_d

static func get_base_terrain_height(x: float, z: float) -> float:
	var r_camp := Vector2(x, z + 10.0).length()
	var d_altar := Vector2(x - SPIRIT_TREE_POS.x, z - SPIRIT_TREE_POS.z).length()

	if d_altar < 12.5 or r_camp < 28.0:
		return 0.0

	var micro := (fbm2d(x * 0.05, z * 0.05, 2) - 0.5) * 0.24 * smoothstep_f(28.0, 48.0, r_camp)
	if r_camp < 50.0:
		return maxf(0.0, micro)

	# Keep water basins & main south road valley flat so water sits cleanly in sculpted banks
	var d_w_lake := Vector2(x + 115.0, z - 78.0).length()
	var d_e_lake := Vector2(x - 145.0, z - 130.0).length()
	var d_n_pool := Vector2(x, z + 138.0).length()
	var river_z := 98.0 + sin(x * 0.022) * 24.0 + x * 0.14
	var d_river := absf(z - river_z) if (x > -155.0 and x < 185.0) else 999.0
	var south_corridor := (1.0 - smoothstep_f(22.0, 46.0, absf(x))) if (z > 0.0 and z < 115.0) else 0.0

	var flat_mask := maxf(
		maxf(1.0 - smoothstep_f(48.0, 82.0, d_w_lake), 1.0 - smoothstep_f(68.0, 112.0, d_e_lake)),
		maxf(maxf(1.0 - smoothstep_f(24.0, 52.0, d_river), south_corridor), 1.0 - smoothstep_f(28.0, 52.0, d_n_pool))
	)

	# Rolling hills outside safe basin (r > 82m ramps into scenic ridged & terraced elevation!)
	var hill_rise := smoothstep_f(52.0, 145.0, r_camp) * (1.0 - flat_mask)
	var raw_ridge := fbm2d(x * 0.011 + 1.7, z * 0.011 - 2.3, 3) * 18.0 + ridged2d(x * 0.0085, z * 0.0085, 3) * 28.0
	var terrace_w := smoothstep_f(95.0, 160.0, r_camp) * 0.42
	var terraced := floorf(raw_ridge / 9.0) * 9.0 + smoothstep_f(0.18, 0.82, fposmod(raw_ridge, 9.0) / 9.0) * 9.0
	var hills := hill_rise * lerpf(raw_ridge, terraced, terrace_w)

	# Towering scenic perimeter mountain range (185m .. 580m -> peaks up to +180m!)
	var mtn_rise := smoothstep_f(185.0, 460.0, r_camp) * (1.0 - flat_mask * 0.70)
	var angle := atan2(x, z)
	var pass_mod := 0.52 + 0.48 * pow(sin(angle * 3.0 + 0.7), 2.0)
	var peaks := mtn_rise * pass_mod * (34.0 + pow(ridged2d(x * 0.0055 + 3.2, z * 0.0055 - 1.9, 3), 1.25) * 145.0)

	# 1) NORTH BIOME: 118m Sheer Whispering Falls Cliff Wall at z < -158m!
	var north_cliff := 0.0
	if z < -135.0 and absf(x) < 165.0:
		var lat_w := 1.0 - smoothstep_f(68.0, 155.0, absf(x))
		var wall_ramp := smoothstep_f(162.0, 206.0, -z)
		var crag := ridged2d(x * 0.018, z * 0.018, 3) * 26.0
		north_cliff = lat_w * wall_ramp * (116.0 + crag)

	# 2) WEST BIOME: -24m Relic Rib Canyon Gorge along x ~ -188, z ~ -68..+78!
	var west_canyon_carve := 0.0
	var west_canyon_rim := 0.0
	# No hard x cut here: rim/carve fade to zero via dx_c's smoothstep (dx_c <= 96 => x >= -92).
	# A hard `x < -110` boundary used to slice through the still-51m-tall rim, creating a 51m vertical cliff.
	if absf(z - 8.0) < 115.0:
		var z_w := 1.0 - smoothstep_f(68.0, 108.0, absf(z - 8.0))
		var dx_c := absf(x - (-188.0 + sin(z * 0.035) * 14.0))
		west_canyon_carve = z_w * (1.0 - smoothstep_f(22.0, 44.0, dx_c)) * 32.0
		west_canyon_rim = z_w * smoothstep_f(34.0, 56.0, dx_c) * (1.0 - smoothstep_f(66.0, 96.0, dx_c)) * 52.0

	# 3) EAST BIOME: +82m Star-Watcher Peak Plateau for the 95m Ancient Star Tower at (212, -32)!
	var east_peak := 0.0
	var d_ep := Vector2(x - EAST_STAR_TOWER_POS.x, z - EAST_STAR_TOWER_POS.z).length()
	if d_ep < 96.0:
		east_peak = (1.0 - smoothstep_f(24.0, 92.0, d_ep)) * 78.0

	# 4) SOUTH BIOME: Ancient Ruin Heath ridges beyond z > 118m
	var south_ruins := 0.0
	if z > 118.0 and absf(x) < 170.0:
		var sw := smoothstep_f(118.0, 165.0, z) * (1.0 - smoothstep_f(80.0, 165.0, absf(x)))
		south_ruins = sw * ridged2d(x * 0.015, z * 0.015, 3) * 28.0

	var raw_h := maxf(0.0, micro + hills + peaks + north_cliff + west_canyon_rim + east_peak + south_ruins)
	if west_canyon_carve > 0.01:
		raw_h = maxf(-24.0, raw_h * (1.0 - clampf(west_canyon_carve / 32.0, 0.0, 0.88)) - west_canyon_carve * 0.58)
	return raw_h - get_water_depression(x, z)

## Universal ground height matching Spirit Tree Terrace front stairs, octagonal 3-tier ledges,
## South Ancient Altar deck, AND solid pitched cottage rooftops when landing from flight!
static func get_terrain_height(x: float, z: float, current_y: float = -999.0) -> float:
	var base_y := get_base_terrain_height(x, z)

	# 1) Spirit Tree Sanctuary Terrace at (0, 0, -25)
	var lx := x - SPIRIT_TREE_POS.x
	var lz := z - SPIRIT_TREE_POS.z
	var altar_h := 0.0

	if absf(lx) <= 1.92 and lz >= 4.75 and lz <= 10.75:
		var edge_fade := 1.0 - smoothstep_f(1.76, 1.92, absf(lx))
		var stair_t := clampf((10.70 - lz) / 5.75, 0.0, 1.0)
		altar_h = maxf(altar_h, stair_t * 2.25 * edge_fade)

	var ax := absf(lx)
	var az := absf(lz)
	var oct_r := maxf(maxf(ax, az), (ax + az) * 0.70710678) / 0.9238795
	if oct_r < 10.1:
		var t1 := (1.0 - smoothstep_f(9.45, 9.75, oct_r)) * 0.75
		var t2 := (1.0 - smoothstep_f(6.95, 7.25, oct_r)) * 0.75
		var t3 := (1.0 - smoothstep_f(4.75, 5.05, oct_r)) * 0.75
		altar_h = maxf(altar_h, t1 + t2 + t3)

	if altar_h > 0.001:
		return maxf(base_y, altar_h)

	# 2) South Ancient Altar Platform at (0, 72)
	var d_arena := Vector2(x, z - 72.0).length()
	if d_arena < 17.2:
		var arena_base := get_base_terrain_height(0.0, 72.0)
		var deck := (1.0 - smoothstep_f(16.2, 17.0, d_arena)) * 0.24
		return maxf(base_y, arena_base + deck)

	# 2B) Walkable Cantilevered North Cliff Wind-Nest Platform at (0, 64.0, -170.0)
	var d_nest := Vector2(x - NORTH_WIND_NEST_POS.x, z - NORTH_WIND_NEST_POS.z).length()
	if d_nest <= 15.0 and current_y >= NORTH_WIND_NEST_POS.y - 3.5:
		return maxf(base_y, NORTH_WIND_NEST_POS.y)

	# 3) Walkable Windhaven Camp Cottage Front Steps, Porches, Hollow Interiors & Pitched Rooftops!
	for hf in house_floors:
		var hp: Vector3 = hf["pos"]
		var dx := x - hp.x
		var dz := z - hp.z
		if dx * dx + dz * dz > 144.0:
			continue
		var cr: float = hf["cos_r"]
		var sr: float = hf["sin_r"]
		var sc: float = hf["sc"]
		var hlx := (dx * cr - dz * sr) / sc
		var hlz := (dx * sr + dz * cr) / sc
		var hw: float = float(hf["w"]) * 0.5
		var hd: float = float(hf["d"]) * 0.5
		var fh: float = float(hf["floor_h"])
		var eave_h: float = float(hf.get("eave_h", 4.15))
		var r_rise: float = float(hf.get("roof_rise", 2.05))
		if current_y >= hp.y + eave_h - 0.65 and absf(hlx) <= hw + 1.15 and absf(hlz) <= hd + 1.35:
			var slope_t := clampf(1.0 - absf(hlz) / maxf(0.5, hd + 1.35), 0.0, 1.0)
			return maxf(base_y, hp.y + eave_h + slope_t * r_rise)
		if absf(hlx) <= hw + 0.85 and hlz >= -(hd + 0.65) and hlz <= hd + 1.65:
			return maxf(base_y, hp.y + fh)
		if absf(hlx) <= 1.60 and hlz > hd + 1.65 and hlz <= hd + 2.65:
			var st_t := clampf((hd + 2.60 - hlz) / 0.95, 0.0, 1.0)
			return maxf(base_y, hp.y + fh * st_t)

	return base_y

static func get_terrain_normal(x: float, z: float) -> Vector3:
	var eps := 0.6
	var hl := get_base_terrain_height(x - eps, z)
	var hr := get_base_terrain_height(x + eps, z)
	var hd := get_base_terrain_height(x, z - eps)
	var hu := get_base_terrain_height(x, z + eps)
	return Vector3(hl - hr, 2.0 * eps, hd - hu).normalized()
