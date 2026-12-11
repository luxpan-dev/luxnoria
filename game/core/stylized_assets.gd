class_name StylizedAssets
extends RefCounted

## Procedural Painterly Textures & Handcrafted Genshin/Liyue-Grade 3D Meshes
## (Alpha-Cutout Leaf-Cluster Trees, Gnarled Willow Deity, Curved Flying-Eave Pavilions!)

static var _tex_cache: Dictionary = {}

static func clear_cache() -> void:
	_tex_cache.clear()

static func _get_or_make_tex(key: String, builder: Callable) -> ImageTexture:
	if _tex_cache.has(key):
		return _tex_cache[key]
	var tex: ImageTexture = builder.call()
	_tex_cache[key] = tex
	return tex

## 1) Hand-Painted Feathery Leaf-Sprig Cluster Texture (Crisp Organic Silhouette for Lush Storybook Trees!)
static func get_leaf_cluster_texture(is_willow: bool = false) -> ImageTexture:
	var key := "leaf_willow_v2" if is_willow else "leaf_storybook_v2"
	return _get_or_make_tex(key, func() -> ImageTexture:
		var sz := 256
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))

		# 96 delicate overlapping painted leaves (smaller & crisp around perimeter for feathery Ghibli crown edges!)
		var leaf_count := 68 if is_willow else 96
		for i in range(leaf_count):
			var seed_f := float(i) * 1.618 + (77.0 if is_willow else 19.0)
			var ang := float(i) * 2.39996 + (WorldMath.hash2d(seed_f, 1.9) - 0.5) * 0.35
			var rad_t := pow(WorldMath.hash2d(seed_f, 3.7), 0.72)
			var rad := rad_t * (78.0 if is_willow else 96.0)
			var cx := 128.0 + cos(ang) * rad
			var cy := 128.0 + sin(ang) * rad * (1.12 if is_willow else 0.94)
			var rot := ang + PI * 0.5 + (WorldMath.hash2d(seed_f, 7.1) - 0.5) * 1.1
			# Outer perimeter leaves are finer & more delicate so tree edges never look like blunt circles!
			var edge_scale := lerpf(1.12, 0.68, rad_t)
			var rx := ((8.5 + WorldMath.hash2d(seed_f, 11.3) * 8.5) if not is_willow else (5.5 + WorldMath.hash2d(seed_f, 11.3) * 5.0)) * edge_scale
			var ry := ((16.0 + WorldMath.hash2d(seed_f, 17.9) * 13.0) if not is_willow else (22.0 + WorldMath.hash2d(seed_f, 17.9) * 14.0)) * edge_scale

			# Depth shading: inner core leaves darker for painterly depth, outer sunlit tips brighter
			var shade := clampf(0.44 + rad_t * 0.24 + (1.0 - cy / 256.0) * 0.26 + WorldMath.hash2d(seed_f, 23.1) * 0.16, 0.36, 1.0)
			var col := Color(shade * 0.92, shade, shade * 0.84, 1.0)
			var cr := cos(rot)
			var sr := sin(rot)
			var max_r := int(ceil(maxf(rx, ry))) + 2
			var x0 := maxi(0, int(cx) - max_r)
			var x1 := mini(sz - 1, int(cx) + max_r)
			var y0 := maxi(0, int(cy) - max_r)
			var y1 := mini(sz - 1, int(cy) + max_r)
			for py in range(y0, y1 + 1):
				var dy := float(py) - cy
				for px in range(x0, x1 + 1):
					var dx := float(px) - cx
					var lx := (dx * cr + dy * sr) / rx
					var ly := (-dx * sr + dy * cr) / ry
					var taper := 1.0 - absf(ly) * 0.48
					var d2 := (lx / maxf(0.18, taper)) * (lx / maxf(0.18, taper)) + ly * ly
					if d2 <= 1.0:
						var midrib := 1.0 - smoothstep_local(0.0, 0.24, absf(lx)) * 0.10
						var edge_a := 1.0 - smoothstep_local(0.74, 1.0, d2)
						if edge_a > 0.32:
							var prev_a := img.get_pixel(px, py).a
							img.set_pixel(px, py, Color(col.r * midrib, col.g * midrib, col.b * midrib, maxf(prev_a, edge_a)))

		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)

## 2) Feathery Multi-Strand Spirit Tree Curtain Texture (3 slender drooping emerald-jade stems)
static func get_spirit_frond_texture() -> ImageTexture:
	return _get_or_make_tex("spirit_frond_curtain_v2", func() -> ImageTexture:
		var w := 256
		var h := 256
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))

		# 3 delicate weeping willow strands per card for airy feathery anime weeping silhouette!
		var strand_xs := [58.0, 128.0, 198.0]
		var strand_lens := [220, 252, 212]
		for st_i in range(3):
			var base_x: float = strand_xs[st_i]
			var max_y: int = strand_lens[st_i]
			var phase := float(st_i) * 1.7
			for py in range(8, max_y):
				var sway_x := base_x + sin(float(py) * 0.036 + phase) * 8.0
				for dx in range(-1, 2):
					var px := clampi(int(sway_x) + dx, 0, w - 1)
					img.set_pixel(px, py, Color(0.24, 0.52, 0.20, 0.96))

			# 20 slender drooping willow leaves alternating down each weeping stem
			var leaf_n := 19 if st_i != 1 else 22
			for i in range(leaf_n):
				var side := -1.0 if (i % 2 == 0) else 1.0
				var cy := 16.0 + float(i) * (float(max_y - 24) / float(leaf_n))
				var cx := base_x + sin(cy * 0.036 + phase) * 8.0 + side * 12.0
				var rot := side * 0.42 # Sleek downward-drooping willow leaf angle!
				var cr := cos(rot)
				var sr := sin(rot)
				var rx := 4.8
				var ry := 17.5
				var shade := 0.62 + (cy / 256.0) * 0.34
				for py in range(maxi(0, int(cy) - 20), mini(h, int(cy) + 21)):
					var dy := float(py) - cy
					for px in range(maxi(0, int(cx) - 18), mini(w, int(cx) + 19)):
						var dx := float(px) - cx
						var lx := (dx * cr + dy * sr) / rx
						var ly := (-dx * sr + dy * cr) / ry
						var taper := 1.0 - absf(ly) * 0.45
						var d2 := (lx / maxf(0.2, taper)) * (lx / maxf(0.2, taper)) + ly * ly
						if d2 <= 1.0:
							var col := Color(0.30 * shade, 0.82 * shade, 0.34 * shade, 1.0)
							img.set_pixel(px, py, col)

		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)

## Soft Teardrop Flame Wisp Alpha Texture (eliminates pixelated square flame blocks on braziers!)
static func get_flame_wisp_texture() -> ImageTexture:
	return _get_or_make_tex("flame_wisp_teardrop", func() -> ImageTexture:
		var sz := 64
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		for py in range(sz):
			var v := float(py) / float(sz - 1) # 0 top tip -> 1 bottom base
			var half_w := sin(pow(v, 0.68) * PI) * 0.44
			for px in range(sz):
				var u := float(px) / float(sz - 1) - 0.5
				var d := absf(u) / maxf(0.02, half_w)
				var radial := clampf(1.0 - d * d, 0.0, 1.0)
				var v_fade := smoothstep_local(0.0, 0.25, v) * (1.0 - smoothstep_local(0.84, 1.0, v))
				var a := pow(radial, 1.35) * v_fade
				var core := pow(radial, 2.5) * smoothstep_local(0.35, 0.85, v)
				var col := Color(lerpf(0.95, 1.0, core), lerpf(0.45, 0.94, core), lerpf(0.85, 0.72, core), a)
				img.set_pixel(px, py, col)
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)

## Soft Radial Dark Contact Shadow Texture (for VRM Hero/NPC/Boss Foot Blob Shadow Decal!)
static func get_contact_shadow_texture() -> ImageTexture:
	return _get_or_make_tex("contact_shadow_blob", func() -> ImageTexture:
		var sz := 128
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		for py in range(sz):
			var ny := (float(py) + 0.5) / float(sz) * 2.0 - 1.0
			for px in range(sz):
				var nx := (float(px) + 0.5) / float(sz) * 2.0 - 1.0
				var r := sqrt(nx * nx + ny * ny)
				var a := pow(clampf(1.0 - smoothstep_local(0.10, 0.96, r), 0.0, 1.0), 1.65)
				img.set_pixel(px, py, Color(0.03, 0.04, 0.08, a))
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)

## 3) Rugged Ancient Blue-Grey Megalithic Stacked Stone Masonry Texture (Authentic Primordial Stone Village!)
static func get_stone_masonry_texture() -> ImageTexture:
	return _get_or_make_tex("stone_masonry_megalith", func() -> ImageTexture:
		var sz := 256
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		var rows := 6
		var row_h := float(sz) / float(rows)

		for py in range(sz):
			var row_idx := int(floorf(float(py) / row_h))
			var ry := fposmod(float(py), row_h) / row_h
			var stagger := 0.42 if (row_idx % 2 == 1) else 0.14
			var cols := 3
			var col_w := float(sz) / float(cols)
			for px in range(sz):
				var sx := fposmod(float(px) + stagger * col_w, float(sz))
				var col_idx := int(floorf(sx / col_w))
				var rx := fposmod(sx, col_w) / col_w

				# Wavy hand-hewn mortar joints instead of rigid machine bricks
				var wobble := (WorldMath.value_noise2d(float(px) * 0.09, float(py) * 0.09) - 0.5) * 0.06
				var mortar_y := 1.0 - smoothstep_local(0.03, 0.12, minf(ry + wobble, 1.0 - ry - wobble))
				var mortar_x := 1.0 - smoothstep_local(0.025, 0.09, minf(rx + wobble, 1.0 - rx - wobble))
				var mortar := maxf(mortar_x, mortar_y)

				var block_h := WorldMath.hash2d(float(col_idx) + float(row_idx) * 17.3, float(row_idx) * 7.1)
				var grain := WorldMath.fbm2d(float(px) * 0.075, float(py) * 0.075, 3)
				var bevel := smoothstep_local(0.08, 0.22, minf(ry, 1.0 - ry)) * smoothstep_local(0.06, 0.18, minf(rx, 1.0 - rx))
				var chisel := 0.80 + bevel * 0.22 + (grain - 0.5) * 0.34
				# Sunlit coastal limestone masonry palette (warm sea-salt ivory-grey, never coal-black under ACES!)
				var base_r := lerpf(0.68, 0.84, block_h) * chisel
				var base_g := lerpf(0.67, 0.82, block_h) * chisel
				var base_b := lerpf(0.63, 0.77, block_h) * chisel

				# Subtle sunlit sage moss nestled in lower mortar seams
				var moss := smoothstep_local(0.68, 0.98, float(py) / float(sz)) * smoothstep_local(0.45, 0.78, grain) * 0.32
				base_r = lerpf(base_r, 0.42, moss)
				base_g = lerpf(base_g, 0.54, moss)
				base_b = lerpf(base_b, 0.36, moss)

				var r := lerpf(base_r, 0.46, mortar * 0.68)
				var g := lerpf(base_g, 0.45, mortar * 0.68)
				var b := lerpf(base_b, 0.42, mortar * 0.68)
				img.set_pixel(px, py, Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0), 1.0))

		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)

## 3B) Warm Dark-Walnut Carved Wooden Lattice Wall Texture (Replaces plain white plaster walls!)
static func get_walnut_lattice_wall_texture() -> ImageTexture:
	return _get_or_make_tex("walnut_carved_lattice_albedo", func() -> ImageTexture:
		var sz := 256
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		for py in range(sz):
			var vy := float(py) / float(sz)
			for px in range(sz):
				var vx := float(px) / float(sz)
				var grain := WorldMath.fbm2d(float(px) * 0.14, float(py) * 0.03, 3)
				var walnut := Color(0.26 * (0.85 + grain * 0.30), 0.16 * (0.85 + grain * 0.30), 0.10 * (0.85 + grain * 0.30), 1.0)
				var dark_frame := Color(0.16 * (0.88 + grain * 0.24), 0.095 * (0.88 + grain * 0.24), 0.058 * (0.88 + grain * 0.24), 1.0)

				# Lower & upper carved timber wainscoting bands + vertical bay posts
				var in_window_y := (vy > 0.14 and vy < 0.84)
				var bay_u := fposmod(vx * 2.0, 1.0)
				var in_window_x := (bay_u > 0.09 and bay_u < 0.91)
				if in_window_x and in_window_y:
					var lu := (bay_u - 0.09) / 0.82
					var lv := (vy - 0.14) / 0.70
					# Traditional Chinese carved Hui-wen / geometric wooden lattice mullions!
					var gx := absf(fposmod(lu * 6.0 + 0.5, 1.0) - 0.5)
					var gy := absf(fposmod(lv * 5.0 + 0.5, 1.0) - 0.5)
					var is_outer_mullion := (lu < 0.055 or lu > 0.945 or lv < 0.055 or lv > 0.945)
					var is_cross_bar := (absf(lu - 0.5) < 0.035 or absf(lv - 0.5) < 0.038)
					var is_fine_lattice := (gx < 0.095 or gy < 0.105)
					var diag_d := absf(absf(lu - 0.5) + absf(lv - 0.5) - 0.36)
					var is_diamond := diag_d < 0.026
					if is_outer_mullion or is_cross_bar:
						img.set_pixel(px, py, dark_frame)
					elif is_fine_lattice or is_diamond:
						img.set_pixel(px, py, walnut.lightened(0.08))
					else:
						# Warm translucent oiled-paper window pane glowing softly from inside!
						var dist_c := sqrt(pow(lu - 0.5, 2.0) + pow(lv - 0.5, 2.0)) * 1.45
						var paper := Color(0.98, 0.76, 0.40).lerp(Color(0.68, 0.38, 0.14), clampf(dist_c, 0.0, 1.0))
						img.set_pixel(px, py, paper)
				else:
					# Carved horizontal dado/lintel wooden plank paneling with plank seam shadows
					var plank_seam := smoothstep_local(0.0, 0.08, absf(fposmod(vy * 14.0, 1.0) - 0.5))
					var c := walnut.lerp(dark_frame, 1.0 - plank_seam)
					if absf(vy - 0.14) < 0.024 or absf(vy - 0.84) < 0.024:
						c = dark_frame
					img.set_pixel(px, py, c)
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)

## 3C) Matching Emission Mask for Walnut Lattice Walls (ONLY translucent amber paper panes glow!)
static func get_walnut_lattice_emission_texture() -> ImageTexture:
	return _get_or_make_tex("walnut_carved_lattice_emit", func() -> ImageTexture:
		var sz := 256
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 1))
		for py in range(sz):
			var vy := float(py) / float(sz)
			if vy <= 0.14 or vy >= 0.84:
				continue
			for px in range(sz):
				var vx := float(px) / float(sz)
				var bay_u := fposmod(vx * 2.0, 1.0)
				if bay_u <= 0.09 or bay_u >= 0.91:
					continue
				var lu := (bay_u - 0.09) / 0.82
				var lv := (vy - 0.14) / 0.70
				var gx := absf(fposmod(lu * 6.0 + 0.5, 1.0) - 0.5)
				var gy := absf(fposmod(lv * 5.0 + 0.5, 1.0) - 0.5)
				var is_wood := (lu < 0.055 or lu > 0.945 or lv < 0.055 or lv > 0.945 or absf(lu - 0.5) < 0.035 or absf(lv - 0.5) < 0.038 or gx < 0.095 or gy < 0.105 or absf(absf(lu - 0.5) + absf(lv - 0.5) - 0.36) < 0.026)
				if not is_wood:
					var dist_c := clampf(sqrt(pow(lu - 0.5, 2.0) + pow(lv - 0.5, 2.0)) * 1.45, 0.0, 1.0)
					var glow := Color(1.0, 0.72, 0.30).lerp(Color(0.60, 0.30, 0.08), dist_c)
					img.set_pixel(px, py, glow)
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)

## 3D) Ancient Spirit-Obelisk Carved Glowing Rune Mask Texture
static func get_obelisk_rune_mask_texture() -> ImageTexture:
	return _get_or_make_tex("luxnoria_obelisk_runes", func() -> ImageTexture:
		var sz := 256
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 1))
		for py in range(sz):
			var v := float(py) / float(sz)
			for px in range(sz):
				var u := float(px) / float(sz)
				var val := 0.0
				# Horizontal archaic bronze-age border bands (云雷纹框)
				for by in [0.10, 0.15, 0.50, 0.85, 0.90]:
					if absf(v - by) < 0.014:
						val = maxf(val, 0.85)
				# Taotie / Primordial Beast Eye & Brow Totem Motif in upper half (v: 0.20..0.46)
				var eu := absf(u - 0.5)
				var ev := v - 0.33
				# Fierce twin beast eyes
				var eye_d := sqrt(pow((eu - 0.17) * 1.5, 2.0) + pow(ev * 2.2, 2.0))
				if absf(eye_d - 0.10) < 0.022 or eye_d < 0.032:
					val = maxf(val, 1.0)
				# Curved beast horns & fang bridge
				var horn_y := 0.23 + pow(eu * 2.1, 1.8) * 0.12
				if eu > 0.06 and eu < 0.42 and absf(v - horn_y) < 0.018:
					val = maxf(val, 0.92)
				if eu < 0.025 and v > 0.22 and v < 0.46:
					val = maxf(val, 0.95)
				# Archaic Thunder-Spiral Fretwork (雷纹) in lower half (v: 0.56..0.80)
				if v > 0.55 and v < 0.81:
					var cell_u := fposmod(u * 4.0, 1.0) - 0.5
					var cell_v := (v - 0.55) / 0.26 - 0.5
					var box_d := maxf(absf(cell_u), absf(cell_v))
					if absf(box_d - 0.36) < 0.055 or absf(box_d - 0.18) < 0.045:
						val = maxf(val, 0.88)
				if val > 0.01:
					img.set_pixel(px, py, Color(val, val, val, 1.0))
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)

## 4) Classic Liyue Glazed Blue-Slate Ribbed Roof Tile Texture
static func get_roof_tile_texture() -> ImageTexture:
	return _get_or_make_tex("roof_tile", func() -> ImageTexture:
		var sz := 256
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		for py in range(sz):
			var row_f := fposmod(float(py) / 22.0, 1.0)
			var row_step := 1.0 - smoothstep_local(0.0, 0.18, row_f)
			for px in range(sz):
				var rib := sin(float(px) / 16.0 * TAU) * 0.5 + 0.5
				var n := WorldMath.value_noise2d(float(px) * 0.08, float(py) * 0.08)
				var shade := (0.62 + rib * 0.44 - row_step * 0.30) * (0.90 + n * 0.20)
				img.set_pixel(px, py, Color(0.18 * shade, 0.28 * shade, 0.38 * shade, 1.0))
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)

## 5) Warm Painterly Anime Cedar/Willow Bark Texture (NEVER crushed pure black!)
static func get_bark_texture() -> ImageTexture:
	return _get_or_make_tex("wood_bark", func() -> ImageTexture:
		var sz := 256
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		for py in range(sz):
			for px in range(sz):
				var ridge := WorldMath.fbm2d(float(px) * 0.14, float(py) * 0.025, 3)
				var groove := smoothstep_local(0.24, 0.76, ridge)
				var r := lerpf(0.32, 0.54, groove)
				var g := lerpf(0.23, 0.41, groove)
				var b := lerpf(0.17, 0.30, groove)
				img.set_pixel(px, py, Color(r, g, b, 1.0))
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)

## 5B) Hand-Painted Anime Plaster Wall Texture (Soft Watercolor Brushstrokes & Warm Weathered Base!)
static func get_plaster_wall_texture() -> ImageTexture:
	return _get_or_make_tex("anime_plaster_wall", func() -> ImageTexture:
		var sz := 256
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		for py in range(sz):
			var vy := float(py) / float(sz)
			var base_damp := smoothstep_local(0.70, 1.0, vy) * 0.14
			for px in range(sz):
				var n1 := WorldMath.fbm2d(float(px) * 0.035, float(py) * 0.035, 3)
				var brush := WorldMath.value_noise2d(float(px) * 0.18, float(py) * 0.04) * 0.06
				var shade := (0.90 + n1 * 0.12 + brush - base_damp)
				img.set_pixel(px, py, Color(0.86 * shade, 0.81 * shade, 0.72 * shade, 1.0))
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)

## 6) Warm Glowing Eastern Wooden Lattice Window Texture
static func get_window_lattice_texture() -> ImageTexture:
	return _get_or_make_tex("window_lattice", func() -> ImageTexture:
		var sz := 128
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		for py in range(sz):
			var ny := float(py) / float(sz) - 0.5
			for px in range(sz):
				var nx := float(px) / float(sz) - 0.5
				var d := clampf(sqrt(nx * nx + ny * ny) * 1.9, 0.0, 1.0)
				var col := Color(1.0, 0.90, 0.58).lerp(Color(0.72, 0.40, 0.14), d)
				var is_frame := px < 10 or px > sz - 11 or py < 10 or py > sz - 11
				var is_bar := absi(px - 64) < 4 or absi(py - 64) < 4 or absi(px - 36) < 2 or absi(px - 92) < 2 or absi(py - 36) < 2 or absi(py - 92) < 2
				if is_frame or is_bar:
					col = Color(0.24, 0.14, 0.08)
				img.set_pixel(px, py, col)
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)

static func smoothstep_local(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / maxf(0.0001, e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## Builds a REAL Genshin-style Stylized Tree:
## - Organic tapered curved trunk + 5 splayed boughs + root flares
## - 44 overlapping tilted alpha-cutout leaf-cluster cards arranged in lush layered Liyue canopy tiers!
static func build_stylized_tree_meshes() -> Dictionary:
	var trunk_st := SurfaceTool.new()
	trunk_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1) Main slightly curved tapered trunk (3 stacked curved segments)
	var segs := [
		{"y": 1.2, "h": 2.6, "rb": 0.52, "rt": 0.36, "off": Vector3(0.0, 0.0, 0.0), "rot": Vector3(0.02, 0.0, -0.03)},
		{"y": 3.5, "h": 2.5, "rb": 0.37, "rt": 0.24, "off": Vector3(-0.08, 0.0, 0.05), "rot": Vector3(-0.03, 0.0, 0.05)},
		{"y": 5.7, "h": 2.3, "rb": 0.25, "rt": 0.12, "off": Vector3(0.04, 0.0, -0.04), "rot": Vector3(0.02, 0.0, -0.04)},
	]
	for s in segs:
		var cm := CylinderMesh.new()
		cm.bottom_radius = s["rb"]; cm.top_radius = s["rt"]; cm.height = s["h"]; cm.radial_segments = 8
		var xf := Transform3D(Basis.from_euler(s["rot"]), s["off"] + Vector3(0.0, s["y"], 0.0))
		trunk_st.append_from(cm, 0, xf)

	# 2) 4 flared surface roots + 5 spreading upper branches
	for r_idx in range(4):
		var a := (float(r_idx) / 4.0) * TAU + 0.35
		var root_m := CylinderMesh.new()
		root_m.bottom_radius = 0.22; root_m.top_radius = 0.10; root_m.height = 1.45; root_m.radial_segments = 6
		var r_basis := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 1.05)
		trunk_st.append_from(root_m, 0, Transform3D(r_basis, Vector3(cos(a) * 0.42, 0.22, sin(a) * 0.42)))

	var bough_specs := [
		{"y": 4.2, "a": 0.3, "tilt": 0.85, "len": 2.4},
		{"y": 4.7, "a": 1.6, "tilt": 0.78, "len": 2.3},
		{"y": 5.1, "a": 2.9, "tilt": 0.82, "len": 2.2},
		{"y": 5.5, "a": 4.2, "tilt": 0.72, "len": 2.0},
		{"y": 6.1, "a": 5.4, "tilt": 0.65, "len": 1.8},
	]
	for bs in bough_specs:
		var bm := CylinderMesh.new()
		bm.bottom_radius = 0.15; bm.top_radius = 0.06; bm.height = bs["len"]; bm.radial_segments = 6
		var a: float = bs["a"]
		var tilt: float = bs["tilt"]
		var l: float = bs["len"]
		var b_basis := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, tilt)
		var pos := Vector3(sin(a) * l * 0.36, bs["y"] + cos(tilt) * l * 0.25, cos(a) * l * 0.36)
		trunk_st.append_from(bm, 0, Transform3D(b_basis, pos))

	trunk_st.generate_normals()
	var trunk_mesh := trunk_st.commit()

	# 3) 100% Pure Layered Foliage-Card Canopy (66 Overlapping Crossed Leaf Quads — ZERO SphereMesh balls!)
	var leaf_st := SurfaceTool.new()
	leaf_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var card_centers: Array[Dictionary] = [
		# Inner lush core leaf clusters hiding upper trunk branches naturally
		{"p": Vector3(0.0, 5.4, 0.0), "s": 3.4}, {"p": Vector3(0.7, 5.7, 0.5), "s": 3.1},
		{"p": Vector3(-0.7, 5.6, -0.5), "s": 3.1}, {"p": Vector3(0.0, 7.1, 0.0), "s": 3.2},
		# Lower sweeping bough leaf clusters
		{"p": Vector3(0.0, 4.9, 2.0), "s": 3.1}, {"p": Vector3(1.9, 5.1, 0.7), "s": 3.0},
		{"p": Vector3(1.5, 5.3, -1.6), "s": 3.0}, {"p": Vector3(-1.4, 5.0, -1.7), "s": 3.1},
		{"p": Vector3(-2.1, 4.8, 0.6), "s": 3.0}, {"p": Vector3(-0.9, 5.2, 1.7), "s": 2.9},
		{"p": Vector3(1.0, 5.4, 1.5), "s": 2.9}, {"p": Vector3(-1.8, 5.5, -0.5), "s": 2.9},
		# Mid lush canopy ring
		{"p": Vector3(0.0, 6.5, 1.5), "s": 3.0}, {"p": Vector3(1.6, 6.7, 0.2), "s": 2.9},
		{"p": Vector3(0.9, 6.9, -1.4), "s": 2.9}, {"p": Vector3(-1.3, 6.6, -1.2), "s": 2.9},
		{"p": Vector3(-1.6, 6.5, 0.5), "s": 2.9}, {"p": Vector3(0.8, 6.6, 1.2), "s": 2.8},
		# Upper sunlit crown tiers
		{"p": Vector3(0.6, 8.1, 0.7), "s": 2.6}, {"p": Vector3(-0.7, 8.2, -0.6), "s": 2.6},
		{"p": Vector3(0.7, 8.3, -0.6), "s": 2.5}, {"p": Vector3(-0.6, 8.0, 0.7), "s": 2.5},
		{"p": Vector3(0.0, 9.2, 0.0), "s": 2.6},
	]

	var crown_center := Vector3(0.0, 5.6, 0.0)
	for c_idx in range(card_centers.size()):
		var cc: Dictionary = card_centers[c_idx]
		var center: Vector3 = cc["p"]
		var sz: float = cc["s"]
		var sph_n := (center - crown_center + Vector3(0.0, 0.8, 0.0)).normalized()
		# 3 intersecting rosette Foliage Cards per cluster with smooth outward spherical crown normals!
		for k in range(3):
			var yaw := float(c_idx) * 1.17 + float(k) * (TAU / 3.0)
			var pitch := 0.55 if k == 0 else (-0.42 if k == 1 else 0.25)
			var roll := sin(float(c_idx) * 2.1 + float(k) * 1.4) * 0.32
			var rot := Basis.from_euler(Vector3(pitch, yaw, roll))
			var rv := rot.x * (sz * 0.5)
			var uv := rot.y * (sz * 0.5)
			var p0 := center - rv - uv
			var p1 := center + rv - uv
			var p2 := center + rv + uv
			var p3 := center - rv + uv
			leaf_st.set_normal(sph_n); leaf_st.set_uv(Vector2(0, 1)); leaf_st.add_vertex(p0)
			leaf_st.set_normal(sph_n); leaf_st.set_uv(Vector2(1, 1)); leaf_st.add_vertex(p1)
			leaf_st.set_normal(sph_n); leaf_st.set_uv(Vector2(1, 0)); leaf_st.add_vertex(p2)
			leaf_st.set_normal(sph_n); leaf_st.set_uv(Vector2(0, 1)); leaf_st.add_vertex(p0)
			leaf_st.set_normal(sph_n); leaf_st.set_uv(Vector2(1, 0)); leaf_st.add_vertex(p2)
			leaf_st.set_normal(sph_n); leaf_st.set_uv(Vector2(0, 0)); leaf_st.add_vertex(p3)

	var canopy_mesh := leaf_st.commit()

	return {"trunk": trunk_mesh, "canopy": canopy_mesh}

## Scorched Lightning Impact Crater Texture (for [3] 曜炎星坠 ground Decal)
static func get_scorch_crater_texture() -> ImageTexture:
	return _get_or_make_tex("lightning_scorch_crater", func() -> ImageTexture:
		var sz := 256
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		for py in range(sz):
			var ny := (float(py) + 0.5) / float(sz) * 2.0 - 1.0
			for px in range(sz):
				var nx := (float(px) + 0.5) / float(sz) * 2.0 - 1.0
				var r := sqrt(nx * nx + ny * ny)
				var ang := atan2(ny, nx)
				var crack := pow(absf(sin(ang * 7.0 + WorldMath.fbm2d(nx * 5.0, ny * 5.0, 2) * 3.5)), 8.0)
				var char_a := (1.0 - smoothstep_local(0.25, 0.96, r)) * 0.85
				var crack_a := (1.0 - smoothstep_local(0.10, 0.92, r)) * crack * 0.95
				var a := clampf(maxf(char_a, crack_a), 0.0, 0.92)
				var ember := crack * (1.0 - smoothstep_local(0.0, 0.55, r)) * 0.35
				img.set_pixel(px, py, Color(0.06 + ember * 0.9, 0.05 + ember * 0.5, 0.08 + ember * 1.0, a))
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)

## Weathered Ancient Behemoth Bone Texture (Ivory-Ochre Cracks & Moss Crevices!)
static func get_weathered_bone_texture() -> ImageTexture:
	return _get_or_make_tex("weathered_behemoth_bone", func() -> ImageTexture:
		var sz := 256
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		for py in range(sz):
			var vy := float(py) / float(sz)
			for px in range(sz):
				var n1 := WorldMath.fbm2d(float(px) * 0.04, float(py) * 0.09, 3)
				var streak := WorldMath.value_noise2d(float(px) * 0.22, float(py) * 0.03)
				var crack := 1.0 - smoothstep_local(0.0, 0.09, absf(n1 - 0.52))
				var r := lerpf(0.60, 0.82, streak) * (1.0 - crack * 0.42)
				var g := lerpf(0.55, 0.76, streak) * (1.0 - crack * 0.44)
				var b := lerpf(0.45, 0.64, streak) * (1.0 - crack * 0.48)
				# Subtle weathered greenish moss near bone root base
				var moss := (1.0 - smoothstep_local(0.0, 0.32, vy)) * smoothstep_local(0.45, 0.78, n1) * 0.52
				img.set_pixel(px, py, Color(lerpf(r, 0.26, moss), lerpf(g, 0.38, moss), lerpf(b, 0.20, moss), 1.0))
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)

## Sculpted Symmetric Interlocking Behemoth Rib/Horn Arch Mesh (crosses cleanly at x = 0 apex!)
static func build_behemoth_bone_arch_mesh(side: float) -> ArrayMesh:
	var segs_len := 28
	var segs_rad := 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rings: Array[Array] = []
	for i in range(segs_len + 1):
		var t := float(i) / float(segs_len)
		# Symmetric sweeping curve: starts on pier (x = +/-6.4) and extends 15% further to interlock cleanly across x = 0!
		var x := side * (6.35 + sin(t * PI * 0.65) * 0.75 - pow(t, 1.28) * 7.65)
		var y := 3.8 + sin(t * PI * 0.56) * 5.35 + t * 0.45
		var z := sin(t * PI) * 0.35 + (side * 0.16 * pow(t, 2.0)) # Slight front/back offset at crossing apex so bones interlock cleanly!
		var center := Vector3(x, y, z)

		var t_next := minf(1.0, t + 0.03)
		var nx := side * (6.35 + sin(t_next * PI * 0.65) * 0.75 - pow(t_next, 1.28) * 7.65)
		var ny := 3.8 + sin(t_next * PI * 0.56) * 5.35 + t_next * 0.45
		var nz := sin(t_next * PI) * 0.35 + (side * 0.16 * pow(t_next, 2.0))
		var tangent := (Vector3(nx, ny, nz) - center).normalized()
		if tangent.length_squared() < 0.01:
			tangent = Vector3(-side, 0.15, 0.0).normalized()
		var binorm := tangent.cross(Vector3.FORWARD).normalized()
		if binorm.length_squared() < 0.01:
			binorm = Vector3.UP
		var norm := binorm.cross(tangent).normalized()

		# Symmetric vertebrate joint ridges + organic tapering
		var joint_bulge := 1.0 + sin(t * TAU * 4.5) * 0.13 * (1.0 - t * 0.45)
		var base_rad := lerpf(0.56, 0.16, pow(t, 0.85)) * joint_bulge

		var ring_pts: Array[Vector3] = []
		for j in range(segs_rad + 1):
			var a := (float(j) / float(segs_rad)) * TAU
			var v_noise := (WorldMath.fbm2d(t * 7.0 + cos(a) * 1.4, sin(a) * 1.4, 2) - 0.5) * 0.22
			var r_local := base_rad * (1.0 + v_noise)
			var pt := center + (binorm * cos(a) * r_local * 1.15) + (norm * sin(a) * r_local * 0.86)
			ring_pts.append(pt)
		rings.append(ring_pts)

	for i in range(segs_len):
		var v0 := float(i) / float(segs_len)
		var v1 := float(i + 1) / float(segs_len)
		for j in range(segs_rad):
			var u0 := float(j) / float(segs_rad)
			var u1 := float(j + 1) / float(segs_rad)
			var p00: Vector3 = rings[i][j]
			var p10: Vector3 = rings[i][j + 1]
			var p01: Vector3 = rings[i + 1][j]
			var p11: Vector3 = rings[i + 1][j + 1]
			st.set_uv(Vector2(u0, v0 * 3.0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0 * 3.0)); st.add_vertex(p10)
			st.set_uv(Vector2(u0, v1 * 3.0)); st.add_vertex(p01)

			st.set_uv(Vector2(u1, v0 * 3.0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1 * 3.0)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1 * 3.0)); st.add_vertex(p01)

	st.generate_normals()
	return st.commit()

## Builds a true Concave Curved Flying-Eave Oriental Roof Mesh ("反宇飞檐") with Quadrant-Aligned Barrel-Tile UVs!
static func build_curved_flying_eave_roof(roof_w: float, roof_d: float, rise: float, corner_flare: float = 0.62) -> ArrayMesh:
	var seg_x := 20
	var seg_z := 16
	var half_w := roof_w * 0.5
	var half_d := roof_d * 0.5
	var ridge_half_x := maxf(0.15, half_w - half_d * 0.52)

	var pts: Array[Vector3] = []
	var slopes: PackedFloat32Array = PackedFloat32Array()
	pts.resize((seg_x + 1) * (seg_z + 1))
	slopes.resize((seg_x + 1) * (seg_z + 1))

	for iz in range(seg_z + 1):
		var vz := float(iz) / float(seg_z)
		var z := lerpf(-half_d, half_d, vz)
		for ix in range(seg_x + 1):
			var vx := float(ix) / float(seg_x)
			var x := lerpf(-half_w, half_w, vx)
			var ax := absf(x)
			var az := absf(z)

			var dx_r := maxf(0.0, ax - ridge_half_x) / maxf(0.01, half_w - ridge_half_x)
			var dz_r := az / maxf(0.01, half_d)
			var slope_t := minf(1.0, maxf(dx_r, dz_r))

			# Concave Eastern sweeping curve
			var y := pow(1.0 - slope_t, 1.56) * rise

			# Upturned 4 flying-eave corners ("飞檐翘角")
			var nx := ax / maxf(0.01, half_w)
			var nz := az / maxf(0.01, half_d)
			var corner_w := pow(nx * nz, 1.65) * smoothstep_local(0.48, 1.0, slope_t)
			y += corner_w * corner_flare

			var flare := 1.0 + corner_w * 0.09
			var idx := iz * (seg_x + 1) + ix
			pts[idx] = Vector3(x * flare, y, z * flare)
			slopes[idx] = slope_t

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ratio_dw := roof_d / maxf(0.5, roof_w)
	for iz in range(seg_z):
		for ix in range(seg_x):
			var i00 := iz * (seg_x + 1) + ix
			var i10 := i00 + 1
			var i01 := i00 + (seg_x + 1)
			var i11 := i01 + 1
			var p00 := pts[i00]; var p10 := pts[i10]; var p01 := pts[i01]; var p11 := pts[i11]
			var c := (p00 + p10 + p01 + p11) * 0.25
			var cdx := maxf(0.0, absf(c.x) - ridge_half_x) / maxf(0.01, half_w - ridge_half_x)
			var cdz := absf(c.z) / maxf(0.01, half_d)
			var is_fb := cdz >= cdx

			var uv00 := Vector2((p00.x / roof_w + 0.5) if is_fb else (p00.z / roof_d + 0.5) * ratio_dw, slopes[i00])
			var uv10 := Vector2((p10.x / roof_w + 0.5) if is_fb else (p10.z / roof_d + 0.5) * ratio_dw, slopes[i10])
			var uv01 := Vector2((p01.x / roof_w + 0.5) if is_fb else (p01.z / roof_d + 0.5) * ratio_dw, slopes[i01])
			var uv11 := Vector2((p11.x / roof_w + 0.5) if is_fb else (p11.z / roof_d + 0.5) * ratio_dw, slopes[i11])

			st.set_uv(uv00); st.add_vertex(p00)
			st.set_uv(uv10); st.add_vertex(p10)
			st.set_uv(uv01); st.add_vertex(p01)

			st.set_uv(uv10); st.add_vertex(p10)
			st.set_uv(uv11); st.add_vertex(p11)
			st.set_uv(uv01); st.add_vertex(p01)

	st.generate_normals()
	return st.commit()

## Sculpted Sweeping Gilt-Bronze Chiwei Ridge Beast Ornament ("古铜鎏金鸱尾 / 瑞兽角")!
static func build_chiwei_beast_finial(side: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 10
	var rad_segs := 6
	var rings: Array[Array] = []
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		# Sweeping dragon-fish tail curve rising up and curling gracefully inward!
		var cx := side * (sin(t * PI * 0.92) * 0.34 - pow(t, 2.2) * 0.18)
		var cy := t * 0.96 + sin(t * PI) * 0.14
		var cz := 0.0
		var r_x := lerpf(0.22, 0.04, pow(t, 0.85))
		var r_z := lerpf(0.14, 0.03, pow(t, 0.85))
		var ring: Array[Vector3] = []
		for j in range(rad_segs + 1):
			var a := (float(j) / float(rad_segs)) * TAU
			ring.append(Vector3(cx + cos(a) * r_x, cy, cz + sin(a) * r_z))
		rings.append(ring)
	for i in range(segs):
		for j in range(rad_segs):
			var p00: Vector3 = rings[i][j]
			var p10: Vector3 = rings[i][j + 1]
			var p01: Vector3 = rings[i + 1][j]
			var p11: Vector3 = rings[i + 1][j + 1]
			st.set_uv(Vector2(float(j) / float(rad_segs), float(i) / float(segs))); st.add_vertex(p00)
			st.set_uv(Vector2(float(j + 1) / float(rad_segs), float(i) / float(segs))); st.add_vertex(p10)
			st.set_uv(Vector2(float(j) / float(rad_segs), float(i + 1) / float(segs))); st.add_vertex(p01)
			st.set_uv(Vector2(float(j + 1) / float(rad_segs), float(i) / float(segs))); st.add_vertex(p10)
			st.set_uv(Vector2(float(j + 1) / float(rad_segs), float(i + 1) / float(segs))); st.add_vertex(p11)
			st.set_uv(Vector2(float(j) / float(rad_segs), float(i + 1) / float(segs))); st.add_vertex(p01)
	st.generate_normals()
	return st.commit()

## Hanging Warm-Orange Beast-Hide Palace Lantern ("兽皮宫灯" — swings in wind via group 'swaying_lanterns'!)
static func build_swaying_palace_lantern(mats: Dictionary, with_light: bool = false) -> Node3D:
	var piv := Node3D.new()
	piv.add_to_group("swaying_lanterns")
	piv.set_meta("sway_phase", randf() * TAU)

	var cord := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.022; cm.bottom_radius = 0.022; cm.height = 0.48; cm.radial_segments = 6
	cord.mesh = cm
	cord.material_override = mats["bronze_dark"]
	cord.position.y = -0.24
	piv.add_child(cord)

	# Hexagonal dark walnut roof cap + bottom collar
	for cap_y in [-0.48, -0.96]:
		var cap := MeshInstance3D.new()
		var hc := CylinderMesh.new()
		hc.top_radius = 0.24 if cap_y > -0.6 else 0.16
		hc.bottom_radius = 0.28 if cap_y > -0.6 else 0.20
		hc.height = 0.09; hc.radial_segments = 6
		cap.mesh = hc
		cap.material_override = mats["timber"]
		cap.position.y = cap_y
		piv.add_child(cap)

	# Warm Orange Glowing Beast-Hide Hexagonal Shade
	var shade := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.21; sc.bottom_radius = 0.17; sc.height = 0.44; sc.radial_segments = 6
	shade.mesh = sc
	shade.material_override = mats["beast_lantern"]
	shade.position.y = -0.72
	piv.add_child(shade)

	# Gold Trim Ring + Crimson Tassel
	var tassel := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.045; tc.bottom_radius = 0.015; tc.height = 0.30; tc.radial_segments = 6
	tassel.mesh = tc
	tassel.material_override = mats["crimson_timber"]
	tassel.position.y = -1.14
	piv.add_child(tassel)

	if with_light:
		var ol := OmniLight3D.new()
		ol.light_color = Color(1.0, 0.62, 0.26)
		ol.light_energy = 1.45
		ol.omni_range = 8.5
		ol.distance_fade_enabled = true
		ol.distance_fade_begin = 24.0
		ol.distance_fade_length = 12.0
		ol.position.y = -0.75
		piv.add_child(ol)

	return piv

## Builds Windhaven Camp Sunlit Warm Terracotta Pitched Gable Roof ("风栖营地人字暖陶屋顶")
static func build_camp_gable_roof(roof_w: float, roof_d: float, rise: float) -> ArrayMesh:
	var seg_x := 14
	var seg_z := 12
	var half_w := roof_w * 0.5
	var half_d := roof_d * 0.5
	var thick := 0.22

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Build top surface & underside thickness for both front (+Z) and back (-Z) slopes
	var top_pts: Array[Vector3] = []
	var top_uvs: Array[Vector2] = []
	top_pts.resize((seg_x + 1) * (seg_z + 1))
	top_uvs.resize((seg_x + 1) * (seg_z + 1))
	for iz in range(seg_z + 1):
		var vz := float(iz) / float(seg_z)
		var z := lerpf(-half_d, half_d, vz)
		var slope_t := absf(z) / maxf(0.01, half_d) # 0 at center ridge -> 1 at front/back drip eave
		for ix in range(seg_x + 1):
			var vx := float(ix) / float(seg_x)
			var x := lerpf(-half_w, half_w, vx)
			# Natural hand-built timber slope with very gentle organic sag near center of ridge
			var sag := -sin(vx * PI) * 0.14 * (1.0 - slope_t * 0.5)
			var y := (1.0 - pow(slope_t, 1.06)) * rise + sag
			var idx := iz * (seg_x + 1) + ix
			top_pts[idx] = Vector3(x, y, z)
			top_uvs[idx] = Vector2(vx, slope_t)

	for iz in range(seg_z):
		for ix in range(seg_x):
			var i00 := iz * (seg_x + 1) + ix
			var i10 := i00 + 1
			var i01 := i00 + (seg_x + 1)
			var i11 := i01 + 1
			# Top roof slope face
			st.set_uv(top_uvs[i00]); st.add_vertex(top_pts[i00])
			st.set_uv(top_uvs[i10]); st.add_vertex(top_pts[i10])
			st.set_uv(top_uvs[i01]); st.add_vertex(top_pts[i01])
			st.set_uv(top_uvs[i10]); st.add_vertex(top_pts[i10])
			st.set_uv(top_uvs[i11]); st.add_vertex(top_pts[i11])
			st.set_uv(top_uvs[i01]); st.add_vertex(top_pts[i01])
			# Underside soffit (offset down by thick) so roof looks chunky & solid from below!
			var b00 := top_pts[i00] - Vector3(0.0, thick, 0.0)
			var b10 := top_pts[i10] - Vector3(0.0, thick, 0.0)
			var b01 := top_pts[i01] - Vector3(0.0, thick, 0.0)
			var b11 := top_pts[i11] - Vector3(0.0, thick, 0.0)
			st.set_uv(top_uvs[i00]); st.add_vertex(b00)
			st.set_uv(top_uvs[i01]); st.add_vertex(b01)
			st.set_uv(top_uvs[i10]); st.add_vertex(b10)
			st.set_uv(top_uvs[i10]); st.add_vertex(b10)
			st.set_uv(top_uvs[i01]); st.add_vertex(b01)
			st.set_uv(top_uvs[i11]); st.add_vertex(b11)

	# Close front/back drip-eave fascia strips and left/right gable bargeboard edges
	for ix in range(seg_x):
		for edge_iz: int in [0, seg_z]:
			var i0: int = edge_iz * (seg_x + 1) + ix
			var i1: int = i0 + 1
			var t0 := top_pts[i0]; var t1 := top_pts[i1]
			var b0 := t0 - Vector3(0.0, thick, 0.0); var b1 := t1 - Vector3(0.0, thick, 0.0)
			st.set_uv(Vector2(0.0, 0.96)); st.add_vertex(t0)
			st.set_uv(Vector2(1.0, 0.96)); st.add_vertex(t1)
			st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(b0)
			st.set_uv(Vector2(1.0, 0.96)); st.add_vertex(t1)
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(b1)
			st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(b0)

	for iz in range(seg_z):
		for edge_ix: int in [0, seg_x]:
			var i0: int = iz * (seg_x + 1) + edge_ix
			var i1: int = (iz + 1) * (seg_x + 1) + edge_ix
			var t0 := top_pts[i0]; var t1 := top_pts[i1]
			var b0 := t0 - Vector3(0.0, thick, 0.0); var b1 := t1 - Vector3(0.0, thick, 0.0)
			st.set_uv(Vector2(0.0, 0.96)); st.add_vertex(t0)
			st.set_uv(Vector2(1.0, 0.96)); st.add_vertex(t1)
			st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(b0)
			st.set_uv(Vector2(1.0, 0.96)); st.add_vertex(t1)
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(b1)
			st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(b0)

	st.generate_normals()
	return st.commit()

## Builds Triangular Stone Gable End-Walls sealing the left/right peaks under the pitched gable roof!
static func _build_gable_triangle_mesh(d: float, rise: float, wall_w: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_w := wall_w * 0.5
	var half_d := d * 0.5
	for side: float in [-1.0, 1.0]:
		var x := side * half_w
		var p_back := Vector3(x, 0.0, -half_d)
		var p_front := Vector3(x, 0.0, half_d)
		var p_peak := Vector3(x, rise, 0.0)
		if side > 0.0:
			st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p_front)
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p_back)
			st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_peak)
		else:
			st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p_back)
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p_front)
			st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_peak)
	st.generate_normals()
	return st.commit()

## Builds Windhaven Camp Cozy Sunlit Stone-Timber Cottage ("风栖营地 · 暖石木屋"):
static func build_camp_cottage(w: float, d: float, h: float, mats: Dictionary, _skip_upper_roof: bool = false) -> Node3D:
	var hg := Node3D.new()
	var plinth_top := 0.72

	# 1) Rough-Hewn Megalithic Stone Foundation Base + 3 Simple Weathered Stone Front Steps
	var plinth := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(w + 1.55, plinth_top, d + 2.35)
	plinth.mesh = pb
	plinth.material_override = mats["stone_wall"]
	plinth.position = Vector3(0.0, plinth_top * 0.5, 0.48)
	hg.add_child(plinth)

	for st_i in range(3):
		var step_m := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(2.85, 0.24, 0.56)
		step_m.mesh = sb
		step_m.material_override = mats["stone_wall"]
		step_m.position = Vector3(0.0, 0.12 + float(st_i) * 0.23, d * 0.5 + 2.15 - float(st_i) * 0.40)
		hg.add_child(step_m)

	# 2) REAL HOLLOW 4-WALL ENTERABLE STONE COTTAGE (Open 1.88m Doorway + Warm Timber Interior Floor!)
	var wall_t := 0.34
	var door_w := 1.88
	var door_h := 2.38
	var side_front_w := maxf(0.4, (w - door_w) * 0.5)

	# Warm Cedar Plank Interior Floor
	var int_floor := MeshInstance3D.new()
	var ifb := BoxMesh.new()
	ifb.size = Vector3(w - wall_t * 1.4, 0.06, d - wall_t * 1.4)
	int_floor.mesh = ifb
	int_floor.material_override = mats["timber"]
	int_floor.position = Vector3(0.0, plinth_top + 0.03, 0.0)
	hg.add_child(int_floor)

	# Back Wall
	var back_w := MeshInstance3D.new()
	var bwb := BoxMesh.new()
	bwb.size = Vector3(w, h, wall_t)
	back_w.mesh = bwb
	back_w.material_override = mats["stone_wall"]
	back_w.position = Vector3(0.0, plinth_top + h * 0.5, -d * 0.5 + wall_t * 0.5)
	hg.add_child(back_w)

	# Left & Right Side Walls
	for sx: float in [-1.0, 1.0]:
		var sw := MeshInstance3D.new()
		var swb := BoxMesh.new()
		swb.size = Vector3(wall_t, h, d - wall_t * 2.0)
		sw.mesh = swb
		sw.material_override = mats["stone_wall"]
		sw.position = Vector3(sx * (w * 0.5 - wall_t * 0.5), plinth_top + h * 0.5, 0.0)
		hg.add_child(sw)

	# Front Left & Front Right Walls flanking the Real Open Doorway!
	for sx: float in [-1.0, 1.0]:
		var fw := MeshInstance3D.new()
		var fwb := BoxMesh.new()
		fwb.size = Vector3(side_front_w, h, wall_t)
		fw.mesh = fwb
		fw.material_override = mats["stone_wall"]
		fw.position = Vector3(sx * (door_w * 0.5 + side_front_w * 0.5), plinth_top + h * 0.5, d * 0.5 - wall_t * 0.5)
		hg.add_child(fw)

	# Upper Stone Wall Lintel above the Open Doorway
	var lintel_h := maxf(0.28, h - door_h)
	var front_top := MeshInstance3D.new()
	var ftb := BoxMesh.new()
	ftb.size = Vector3(door_w, lintel_h, wall_t)
	front_top.mesh = ftb
	front_top.material_override = mats["stone_wall"]
	front_top.position = Vector3(0.0, plinth_top + door_h + lintel_h * 0.5, d * 0.5 - wall_t * 0.5)
	hg.add_child(front_top)

	# Cozy Warm Interior Hearth OmniLight3D (distance-faded, shadow_enabled = false -> 120 FPS!)
	var int_light := OmniLight3D.new()
	int_light.light_color = Color(1.0, 0.74, 0.38)
	int_light.light_energy = 1.85
	int_light.omni_range = 8.5
	int_light.shadow_enabled = false
	int_light.distance_fade_enabled = true
	int_light.distance_fade_begin = 16.0
	int_light.distance_fade_length = 8.0
	int_light.position = Vector3(0.0, plinth_top + h * 0.62, -0.3)
	hg.add_child(int_light)

	# Protruding 3D Corner Megalithic Boulders (chunky tactile stacked stone corners all the way up!)
	for cx_s: float in [-1.0, 1.0]:
		for cz_s: float in [-1.0, 1.0]:
			for tier in range(4):
				var quoin := MeshInstance3D.new()
				var qb := BoxMesh.new()
				var is_wide := (tier % 2 == 0)
				qb.size = Vector3(0.86 if is_wide else 0.58, h * 0.23, 0.58 if is_wide else 0.86)
				quoin.mesh = qb
				quoin.material_override = mats["stone_wall"]
				quoin.position = Vector3(
					cx_s * (w * 0.5 + 0.04),
					plinth_top + h * (0.13 + float(tier) * 0.245),
					cz_s * (d * 0.5 + 0.04)
				)
				hg.add_child(quoin)

	# Heavy Horizontal Dark Timber Ring Beam & Top Eave Wall Plate
	var top_beam := MeshInstance3D.new()
	var tbb := BoxMesh.new()
	tbb.size = Vector3(w + 0.45, 0.28, d + 0.45)
	top_beam.mesh = tbb
	top_beam.material_override = mats["timber"]
	top_beam.position = Vector3(0.0, plinth_top + h - 0.08, 0.0)
	hg.add_child(top_beam)

	# 3) Sturdy Raw Timber Front Porch Log Columns + Stone Footings + Simple Crossbeam
	var porch_z := d * 0.5 + 1.32
	for px: float in [-w * 0.48, -1.52, 1.52, w * 0.48]:
		var pbase := MeshInstance3D.new()
		var pbm := CylinderMesh.new()
		pbm.top_radius = 0.24; pbm.bottom_radius = 0.30; pbm.height = 0.24; pbm.radial_segments = 8
		pbase.mesh = pbm
		pbase.material_override = mats["stone_wall"]
		pbase.position = Vector3(px, plinth_top + 0.12, porch_z)
		hg.add_child(pbase)

		var pcol := MeshInstance3D.new()
		var pcc := CylinderMesh.new()
		pcc.top_radius = 0.18; pcc.bottom_radius = 0.21; pcc.height = h + 0.10; pcc.radial_segments = 8
		pcol.mesh = pcc
		pcol.material_override = mats["timber"]
		pcol.position = Vector3(px, plinth_top + h * 0.5 + 0.05, porch_z)
		hg.add_child(pcol)

	var porch_beam := MeshInstance3D.new()
	var pbeam_m := BoxMesh.new()
	pbeam_m.size = Vector3(w + 0.60, 0.24, 0.26)
	porch_beam.mesh = pbeam_m
	porch_beam.material_override = mats["timber"]
	porch_beam.position = Vector3(0.0, plinth_top + h - 0.02, porch_z)
	hg.add_child(porch_beam)

	# 4) Warm Terracotta Pitched Gable Roof + Gable End Stone Triangles + Crossed Timber Ridge
	var roof_w := w + 2.2
	var roof_d := d + 4.0
	var roof_rise := 2.45
	var roof_z_off := 0.58

	var gable_ends := MeshInstance3D.new()
	gable_ends.mesh = _build_gable_triangle_mesh(d + 0.10, roof_rise * 0.86, w + 0.04)
	gable_ends.material_override = mats["stone_wall"]
	gable_ends.position = Vector3(0.0, plinth_top + h, 0.0)
	hg.add_child(gable_ends)

	var roof := MeshInstance3D.new()
	roof.mesh = build_camp_gable_roof(roof_w, roof_d, roof_rise)
	roof.material_override = mats["roof_tile"]
	roof.position = Vector3(0.0, plinth_top + h - 0.18, roof_z_off)
	hg.add_child(roof)

	# Projecting Heavy Round Raw Timber Ridge Log + X-Crossed Primordial Gable Timber Horns at Both Ends!
	var ridge_log := MeshInstance3D.new()
	var rlm := CylinderMesh.new()
	rlm.top_radius = 0.19; rlm.bottom_radius = 0.21; rlm.height = roof_w + 0.95; rlm.radial_segments = 8
	ridge_log.mesh = rlm
	ridge_log.material_override = mats["timber"]
	ridge_log.position = Vector3(0.0, plinth_top + h - 0.18 + roof_rise + 0.04, roof_z_off)
	ridge_log.rotation.z = PI * 0.5
	hg.add_child(ridge_log)

	for end_s: float in [-1.0, 1.0]:
		var gx := end_s * (roof_w * 0.5 - 0.08)
		var gy := plinth_top + h - 0.18 + roof_rise + 0.18
		for cross_s: float in [-1.0, 1.0]:
			var horn := MeshInstance3D.new()
			var hm := CylinderMesh.new()
			hm.top_radius = 0.07; hm.bottom_radius = 0.12; hm.height = 1.45; hm.radial_segments = 6
			horn.mesh = hm
			horn.material_override = mats["timber"]
			horn.position = Vector3(gx, gy, roof_z_off + cross_s * 0.14)
			horn.rotation.x = cross_s * 0.56
			hg.add_child(horn)

	# 5) Rustic Stone Hearth Chimney Rising Through Roof + Gentle Wispy Village Cooking Smoke!
	var chim_x := w * 0.34
	var chim_z := -d * 0.24
	var chim_h := h + roof_rise + 1.15
	var chimney := MeshInstance3D.new()
	var chb := BoxMesh.new()
	chb.size = Vector3(0.92, chim_h, 0.92)
	chimney.mesh = chb
	chimney.material_override = mats["stone_wall"]
	chimney.position = Vector3(chim_x, plinth_top + chim_h * 0.5, chim_z)
	hg.add_child(chimney)

	var smoke := GPUParticles3D.new()
	smoke.amount = 14
	smoke.lifetime = 3.6
	smoke.position = Vector3(chim_x, plinth_top + chim_h + 0.15, chim_z)
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	spm.emission_sphere_radius = 0.22
	spm.direction = Vector3(0.25, 1.0, 0.15)
	spm.spread = 16.0
	spm.initial_velocity_min = 0.55
	spm.initial_velocity_max = 1.05
	spm.gravity = Vector3(0.18, 0.15, 0.05)
	spm.scale_min = 0.28
	spm.scale_max = 0.72
	smoke.process_material = spm
	var s_sp := SphereMesh.new()
	s_sp.radius = 0.32; s_sp.height = 0.64; s_sp.radial_segments = 6; s_sp.rings = 4
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.86, 0.88, 0.90, 0.24)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s_sp.material = smat
	smoke.draw_pass_1 = s_sp
	hg.add_child(smoke)

	# 6) True Hollow 3-Piece Wooden Door Frame + Real Hinged Swinging Double Cedar Plank Doors (Auto-Opens on Approach!)
	var door_z := d * 0.5 - wall_t * 0.5
	for sx: float in [-1.0, 1.0]:
		var jamb := MeshInstance3D.new()
		var jb := BoxMesh.new()
		jb.size = Vector3(0.16, door_h, wall_t + 0.08)
		jamb.mesh = jb
		jamb.material_override = mats["timber"]
		jamb.position = Vector3(sx * (door_w * 0.5 + 0.04), plinth_top + door_h * 0.5, door_z)
		hg.add_child(jamb)

	var header := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(door_w + 0.28, 0.18, wall_t + 0.12)
	header.mesh = hb
	header.material_override = mats["timber"]
	header.position = Vector3(0.0, plinth_top + door_h + 0.05, door_z)
	hg.add_child(header)

	# Low Smooth Threshold Step (flush with interior floor)
	var sill := MeshInstance3D.new()
	var silb := BoxMesh.new()
	silb.size = Vector3(door_w + 0.16, 0.06, wall_t + 0.14)
	sill.mesh = silb
	sill.material_override = mats["timber"]
	sill.position = Vector3(0.0, plinth_top + 0.03, door_z)
	hg.add_child(sill)

	# Hinged Left & Right Swinging Double Cedar Doors (swing cleanly 95 deg inward when player walks up!)
	var door_pivots: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.position = Vector3(side * (door_w * 0.5 - 0.04), plinth_top, door_z)
		hg.add_child(piv)
		door_pivots.append(piv)

		var leaf_w := door_w * 0.5 - 0.06
		var leaf := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(leaf_w, door_h - 0.06, 0.09)
		leaf.mesh = lb
		leaf.material_override = mats["timber"]
		leaf.position = Vector3(-side * (leaf_w * 0.5), (door_h - 0.06) * 0.5 + 0.03, 0.0)
		piv.add_child(leaf)

		# Carved wooden & iron cross-bracing battens + bronze knockers visible on BOTH front & back!
		for by_off in [0.42, 1.18, 1.94]:
			var brace := MeshInstance3D.new()
			var brb := BoxMesh.new()
			brb.size = Vector3(leaf_w - 0.06, 0.12, 0.13)
			brace.mesh = brb
			brace.material_override = mats["bronze_dark"] if by_off == 1.18 else mats["crimson_timber"]
			brace.position = Vector3(-side * (leaf_w * 0.5), by_off, 0.0)
			piv.add_child(brace)

		for face_z: float in [-0.07, 0.07]:
			var ring_k := MeshInstance3D.new()
			var rkm := TorusMesh.new()
			rkm.inner_radius = 0.055; rkm.outer_radius = 0.088; rkm.rings = 10; rkm.ring_segments = 6
			ring_k.mesh = rkm
			ring_k.material_override = mats["gold_trim"]
			ring_k.position = Vector3(-side * (leaf_w - 0.16), 1.18, face_z)
			ring_k.rotation.x = PI * 0.5
			piv.add_child(ring_k)

	hg.set_meta("left_door", door_pivots[0])
	hg.set_meta("right_door", door_pivots[1])
	hg.set_meta("door_local_pos", Vector3(0.0, plinth_top, d * 0.5))

	# 7) Cozy Small Warm-Lit Wooden Lattice Windows (Restrained Village Hearth Warmth — NEVER huge glowing lightboxes!)
	for side: float in [-1.0, 1.0]:
		var wx := side * (w * 0.32)
		var wy := plinth_top + h * 0.54
		var wframe := MeshInstance3D.new()
		var wfb := BoxMesh.new()
		wfb.size = Vector3(1.22, 1.02, 0.24)
		wframe.mesh = wfb
		wframe.material_override = mats["timber"]
		wframe.position = Vector3(wx, wy, d * 0.5 + 0.05)
		hg.add_child(wframe)

		var win := MeshInstance3D.new()
		var wb := BoxMesh.new()
		wb.size = Vector3(1.00, 0.82, 0.14)
		win.mesh = wb
		win.material_override = mats["window"]
		win.position = Vector3(wx, wy, d * 0.5 + 0.11)
		hg.add_child(win)

		var whood := MeshInstance3D.new()
		var whb := BoxMesh.new()
		whb.size = Vector3(1.42, 0.10, 0.42)
		whood.mesh = whb
		whood.material_override = mats["timber"]
		whood.position = Vector3(wx, wy + 0.56, d * 0.5 + 0.18)
		whood.rotation.x = 0.28
		hg.add_child(whood)

		# Side-wall cozy small window too
		var sframe := MeshInstance3D.new()
		var sfb := BoxMesh.new()
		sfb.size = Vector3(0.24, 0.96, 1.14)
		sframe.mesh = sfb
		sframe.material_override = mats["timber"]
		sframe.position = Vector3(side * (w * 0.5 + 0.04), wy, 0.0)
		hg.add_child(sframe)

		var swin := MeshInstance3D.new()
		var swb := BoxMesh.new()
		swb.size = Vector3(0.14, 0.76, 0.92)
		swin.mesh = swb
		swin.material_override = mats["window"]
		swin.position = Vector3(side * (w * 0.5 + 0.10), wy, 0.0)
		hg.add_child(swin)

		# Small modest swaying warm beast-hide lantern under front porch eave
		var lantern := build_swaying_palace_lantern(mats, true)
		lantern.scale = Vector3.ONE * 0.78
		lantern.position = Vector3(side * 1.52, plinth_top + h - 0.14, porch_z + 0.26)
		hg.add_child(lantern)

	# 8) Stacked Firewood Log Pile beside front steps for authentic lived-in Stone Village warmth!
	for row_i in range(3):
		for log_i in range(3 - row_i):
			var log_m := MeshInstance3D.new()
			var lm := CylinderMesh.new()
			lm.top_radius = 0.085; lm.bottom_radius = 0.095; lm.height = 0.82; lm.radial_segments = 6
			log_m.mesh = lm
			log_m.material_override = mats["timber"]
			log_m.position = Vector3(
				-w * 0.34 + (float(log_i) + float(row_i) * 0.5) * 0.19,
				plinth_top + 0.10 + float(row_i) * 0.16,
				d * 0.5 + 0.55
			)
			log_m.rotation.x = PI * 0.5
			hg.add_child(log_m)

	return hg

## Builds an Irregular Chiseled Archaic Stone Totem Pillar ("苍古图腾石柱", 2.5m ~ 3.5m tall)!
static func build_ruin_obelisk_pillar_mesh(height: float, base_r: float, seed_val: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v_segs := 10
	var r_segs := 9
	var rings: Array[Array] = []
	for iv in range(v_segs + 1):
		var t := float(iv) / float(v_segs)
		var y := t * height
		# Stepped megalithic root, slightly tapered shaft, carved collar groove near top, crowned bevel!
		var root_flare := pow(1.0 - t, 3.0) * 0.22
		var collar_notch := -exp(-pow((t - 0.80) * 14.0, 2.0)) * 0.08
		var crown_flare := exp(-pow((t - 0.90) * 12.0, 2.0)) * 0.10
		var top_taper := (1.0 - smoothstep_local(0.92, 1.0, t) * 0.25)
		var r_base := (lerpf(base_r, base_r * 0.72, t) + root_flare + collar_notch + crown_flare) * top_taper
		var ring: Array[Vector3] = []
		for ir in range(r_segs + 1):
			var a := (float(ir) / float(r_segs)) * TAU
			var chiseled := (WorldMath.fbm2d(cos(a) * 1.9 + seed_val, sin(a) * 1.9 + t * 2.8, 2) - 0.5) * 0.18
			var rad := maxf(0.18, r_base * (1.0 + chiseled))
			ring.append(Vector3(cos(a) * rad, y, sin(a) * rad))
		rings.append(ring)

	for iv in range(v_segs):
		var v0 := float(iv) / float(v_segs)
		var v1 := float(iv + 1) / float(v_segs)
		for ir in range(r_segs):
			var u0 := float(ir) / float(r_segs)
			var u1 := float(ir + 1) / float(r_segs)
			var p00: Vector3 = rings[iv][ir]
			var p10: Vector3 = rings[iv][ir + 1]
			var p01: Vector3 = rings[iv + 1][ir]
			var p11: Vector3 = rings[iv + 1][ir + 1]
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)

	# Cap the beveled top cleanly
	var top_center := Vector3(0.0, height + 0.14, 0.0)
	for ir in range(r_segs):
		st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(top_center)
		st.set_uv(Vector2(float(ir) / float(r_segs), 1.0)); st.add_vertex(rings[v_segs][ir + 1])
		st.set_uv(Vector2(float(ir + 1) / float(r_segs), 1.0)); st.add_vertex(rings[v_segs][ir])

	st.generate_normals()
	return st.commit()

## Builds a Heavy Drooping Catenary Iron Chain / Coiled Vine Linking Village Gate & Totem Pillars!
static func build_catenary_chain_mesh(p0: Vector3, p1: Vector3, sag: float = 0.65, radius: float = 0.055) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 14
	var rad_segs := 6
	var rings: Array[Array] = []
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var c := p0.lerp(p1, t)
		c.y -= sin(t * PI) * sag
		var tn := minf(1.0, t + 0.04)
		var cn := p0.lerp(p1, tn)
		cn.y -= sin(tn * PI) * sag
		var tang := (cn - c).normalized()
		if tang.length_squared() < 0.001:
			tang = (p1 - p0).normalized()
		var side_v := tang.cross(Vector3.UP)
		if side_v.length_squared() < 0.001:
			side_v = Vector3.RIGHT
		side_v = side_v.normalized()
		var up_v := side_v.cross(tang).normalized()
		# Alternating thick chain-link bulge along the cable
		var link_r := radius * (1.0 + 0.34 * sin(t * TAU * 11.0))
		var ring: Array[Vector3] = []
		for j in range(rad_segs + 1):
			var a := (float(j) / float(rad_segs)) * TAU
			ring.append(c + (side_v * cos(a) + up_v * sin(a)) * link_r)
		rings.append(ring)

	for i in range(segs):
		for j in range(rad_segs):
			var p00: Vector3 = rings[i][j]
			var p10: Vector3 = rings[i][j + 1]
			var p01: Vector3 = rings[i + 1][j]
			var p11: Vector3 = rings[i + 1][j + 1]
			st.set_uv(Vector2(float(j) / float(rad_segs), float(i) / float(segs) * 4.0)); st.add_vertex(p00)
			st.set_uv(Vector2(float(j + 1) / float(rad_segs), float(i) / float(segs) * 4.0)); st.add_vertex(p10)
			st.set_uv(Vector2(float(j) / float(rad_segs), float(i + 1) / float(segs) * 4.0)); st.add_vertex(p01)
			st.set_uv(Vector2(float(j + 1) / float(rad_segs), float(i) / float(segs) * 4.0)); st.add_vertex(p10)
			st.set_uv(Vector2(float(j + 1) / float(rad_segs), float(i + 1) / float(segs) * 4.0)); st.add_vertex(p11)
			st.set_uv(Vector2(float(j) / float(rad_segs), float(i + 1) / float(segs) * 4.0)); st.add_vertex(p01)
	st.generate_normals()
	return st.commit()

## Builds a Primordial Timber & Behemoth-Bone Cheval-de-Frise Palisade ("巨木兽骨拒马栅栏") Between Two Points!
static func build_timber_bone_palisade(p0: Vector3, p1: Vector3, timber_mat: Material, bone_mat: Material, iron_mat: Material) -> Node3D:
	var grp := Node3D.new()
	var mid := (p0 + p1) * 0.5
	var delta := p1 - p0
	var span := Vector2(delta.x, delta.z).length()
	var yaw := atan2(delta.x, delta.z)
	grp.position = mid
	grp.rotation.y = yaw

	# Heavy Horizontal Ramming Cross-Logs (2 stacked sturdy logs spanning pillar to pillar)
	for bar_y in [0.58, 1.18]:
		var beam := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.13; bm.bottom_radius = 0.15; bm.height = span * 0.94; bm.radial_segments = 8
		beam.mesh = bm
		beam.material_override = timber_mat
		beam.position = Vector3(0.0, bar_y, 0.0)
		beam.rotation.x = PI * 0.5
		grp.add_child(beam)

	# Sharpened Crossed Anti-Beast Timber Cheval-de-Frise Stakes + Curved Primordial Beast Bone Ribs/Fangs!
	var stake_count := maxi(3, int(span / 1.15))
	for i in range(stake_count):
		var frac := (float(i) + 0.5) / float(stake_count) - 0.5
		var local_z := frac * (span * 0.80)
		var tilt_dir := 1.0 if (i % 2 == 0) else -1.0

		# Sharpened Heavy Timber Stake tilting outward to repel giant wasteland beasts!
		var stake := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.03; sm.bottom_radius = 0.13; sm.height = 2.05 + float(i % 2) * 0.25; sm.radial_segments = 7
		stake.mesh = sm
		stake.material_override = timber_mat
		stake.position = Vector3(tilt_dir * 0.12, 0.88, local_z)
		stake.rotation = Vector3(0.08 * tilt_dir, 0.0, tilt_dir * 0.48)
		grp.add_child(stake)

		# Lashed Curved Primordial Beast Rib / Tusk Spike jutting menacingly outward!
		var bone := MeshInstance3D.new()
		var bcm := CylinderMesh.new()
		bcm.top_radius = 0.02; bcm.bottom_radius = 0.095; bcm.height = 1.55; bcm.radial_segments = 7
		bone.mesh = bcm
		bone.material_override = bone_mat
		bone.position = Vector3(-tilt_dir * 0.16, 1.06, local_z + 0.10)
		bone.rotation = Vector3(-0.12, 0.15 * tilt_dir, -tilt_dir * 0.66)
		grp.add_child(bone)

		# Iron/Hide lashing collar tying the X-cross together
		var lash := MeshInstance3D.new()
		var lm := TorusMesh.new()
		lm.inner_radius = 0.12; lm.outer_radius = 0.18; lm.rings = 8; lm.ring_segments = 6
		lash.mesh = lm
		lash.material_override = iron_mat
		lash.position = Vector3(0.0, 0.90, local_z)
		grp.add_child(lash)

	return grp

## 《玄墟》 Ancient Living Spirit Tree ("栖灵古树"):
## - Warm ancient buttressed trunk w/ 16 sweeping 3D parabolic living emerald branches & feathery spirit curtains
static func build_ancient_spirit_tree_mesh() -> Dictionary:
	var trunk_st := SurfaceTool.new()
	trunk_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1) Massive Lightning-Charred Gnarled Trunk (flared root buttresses r=3.1m -> lightning-shattered asymmetric top y=11.4m!)
	var v_segs := 20
	var r_segs := 18
	var trunk_rings: Array[Array] = []
	for iv in range(v_segs + 1):
		var t := float(iv) / float(v_segs)
		var y := 1.95 + t * 9.45
		# Dramatic ancient slight lean + sinuous gnarl
		var bend_x := sin(t * PI * 0.95) * 0.78 + pow(t, 2.0) * 0.45
		var bend_z := cos(t * PI * 0.75) * 0.38 - 0.25 + pow(t, 1.8) * 0.35
		var root_flare := pow(1.0 - t, 3.0) * 1.45
		var base_r := lerpf(1.85, 0.72, pow(t, 0.80)) + root_flare
		var ring: Array[Vector3] = []
		for ir in range(r_segs + 1):
			var a := (float(ir) / float(r_segs)) * TAU
			var twist_a := a + t * 1.15
			var root_ridge := maxf(0.0, cos(twist_a * 7.0)) * pow(1.0 - t, 2.0) * 0.72
			var burl := (WorldMath.fbm2d(cos(twist_a) * 2.4 + t * 3.8, sin(twist_a) * 2.4 - t * 2.2, 2) - 0.5) * 0.42
			# Deep jagged lightning-strike gash carved into the upper-back side!
			var strike_gash := -smoothstep_local(0.45, 0.95, t) * maxf(0.0, cos(a - 2.3)) * 0.52
			var jagged_y := y + smoothstep_local(0.84, 1.0, t) * sin(a * 3.0 + 0.8) * 0.95
			var rad := maxf(0.28, base_r + root_ridge + burl + strike_gash)
			ring.append(Vector3(bend_x + cos(a) * rad, jagged_y, bend_z + sin(a) * rad))
		trunk_rings.append(ring)

	for iv in range(v_segs):
		var v0 := float(iv) / float(v_segs) * 3.0
		var v1 := float(iv + 1) / float(v_segs) * 3.0
		for ir in range(r_segs):
			var u0 := float(ir) / float(r_segs) * 2.0
			var u1 := float(ir + 1) / float(r_segs) * 2.0
			var p00: Vector3 = trunk_rings[iv][ir]
			var p10: Vector3 = trunk_rings[iv][ir + 1]
			var p01: Vector3 = trunk_rings[iv + 1][ir]
			var p11: Vector3 = trunk_rings[iv + 1][ir + 1]
			trunk_st.set_uv(Vector2(u0, v0)); trunk_st.add_vertex(p00)
			trunk_st.set_uv(Vector2(u1, v0)); trunk_st.add_vertex(p10)
			trunk_st.set_uv(Vector2(u0, v1)); trunk_st.add_vertex(p01)
			trunk_st.set_uv(Vector2(u1, v0)); trunk_st.add_vertex(p10)
			trunk_st.set_uv(Vector2(u1, v1)); trunk_st.add_vertex(p11)
			trunk_st.set_uv(Vector2(u0, v1)); trunk_st.add_vertex(p01)

	# 1B) 5 Jagged Lightning-Charred Dead Crown Limbs (iconic scorched ancient silhouette!)
	var dead_specs := [
		{"az": 2.4, "y": 9.8, "reach": 3.4, "rise": 2.6, "r0": 0.42},
		{"az": 3.3, "y": 10.4, "reach": 2.8, "rise": 3.1, "r0": 0.36},
		{"az": 1.6, "y": 9.2, "reach": 3.8, "rise": 1.9, "r0": 0.38},
		{"az": 4.4, "y": 9.6, "reach": 3.2, "rise": 2.4, "r0": 0.34},
		{"az": 5.5, "y": 8.9, "reach": 3.5, "rise": 1.7, "r0": 0.35},
	]
	for ds in dead_specs:
		var az: float = ds["az"]
		var reach: float = ds["reach"]
		var rise: float = ds["rise"]
		var r0: float = ds["r0"]
		var start_p := Vector3(0.45 + cos(az) * 0.55, ds["y"], 0.15 + sin(az) * 0.55)
		var d_rings: Array[Array] = []
		for j in range(9):
			var s := float(j) / 8.0
			var c_pt := start_p + Vector3(cos(az) * s * reach + sin(s * PI * 2.0) * 0.24, s * rise + sin(s * PI) * 0.42, sin(az) * s * reach)
			var br := lerpf(r0, 0.06, pow(s, 0.78))
			var ring: Array[Vector3] = []
			for k in range(7):
				var ka := (float(k) / 6.0) * TAU
				ring.append(c_pt + Vector3(cos(ka) * br, sin(ka) * br * 0.85, sin(ka + 0.8) * br))
			d_rings.append(ring)
		for j in range(8):
			for k in range(6):
				trunk_st.set_uv(Vector2(float(k) / 6.0, float(j) / 8.0)); trunk_st.add_vertex(d_rings[j][k])
				trunk_st.set_uv(Vector2(float(k + 1) / 6.0, float(j) / 8.0)); trunk_st.add_vertex(d_rings[j][k + 1])
				trunk_st.set_uv(Vector2(float(k) / 6.0, float(j + 1) / 8.0)); trunk_st.add_vertex(d_rings[j + 1][k])
				trunk_st.set_uv(Vector2(float(k + 1) / 6.0, float(j) / 8.0)); trunk_st.add_vertex(d_rings[j][k + 1])
				trunk_st.set_uv(Vector2(float(k + 1) / 6.0, float(j + 1) / 8.0)); trunk_st.add_vertex(d_rings[j + 1][k + 1])
				trunk_st.set_uv(Vector2(float(k) / 6.0, float(j + 1) / 8.0)); trunk_st.add_vertex(d_rings[j + 1][k])

	trunk_st.generate_normals()

	# 2) "枯木逢春" — 16 Living Sweeping Parabolic Emerald Willow Branches + Lush Cascading Willow Foliage Cards!
	var branch_st := SurfaceTool.new()
	branch_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foliage_st := SurfaceTool.new()
	foliage_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var vine_anchors: Array[Dictionary] = []
	for b_i in range(16):
		# Concentrate more lush living branches facing the village plaza (+Z) & sweeping all around the crown!
		var base_az := (float(b_i) / 16.0) * TAU + 0.15
		var is_front_hero := (sin(base_az) > -0.25)
		var reach := (6.4 if is_front_hero else 5.0) + float(b_i % 3) * 1.05
		var arch_h := 2.4 + float(b_i % 3) * 0.72
		var droop := (3.8 if is_front_hero else 3.0) + float((b_i + 1) % 3) * 0.70
		var start_y := 8.8 + float(b_i % 4) * 0.55
		var start_p := Vector3(0.45 + cos(base_az) * 0.65, start_y, 0.15 + sin(base_az) * 0.65)

		var b_segs := 14
		var b_rad := 6
		var b_rings: Array[Array] = []
		for j in range(b_segs + 1):
			var s := float(j) / float(b_segs)
			var horiz := pow(s, 0.88) * reach
			var vy := start_p.y + sin(s * PI * 0.72) * arch_h - pow(s, 2.15) * droop
			var wobble := sin(s * PI * 1.8 + float(b_i) * 1.3) * 0.30
			var c_pt := Vector3(start_p.x + cos(base_az) * horiz - sin(base_az) * wobble, vy, start_p.z + sin(base_az) * horiz + cos(base_az) * wobble)

			var s_n := minf(1.0, s + 0.05)
			var nh := pow(s_n, 0.88) * reach
			var nvy := start_p.y + sin(s_n * PI * 0.72) * arch_h - pow(s_n, 2.15) * droop
			var n_pt := Vector3(start_p.x + cos(base_az) * nh, nvy, start_p.z + sin(base_az) * nh)
			var tang := (n_pt - c_pt).normalized()
			if tang.length_squared() < 0.001:
				tang = Vector3(cos(base_az), -0.7, sin(base_az)).normalized()
			var side_v := tang.cross(Vector3.UP)
			if side_v.length_squared() < 0.001:
				side_v = Vector3.RIGHT
			side_v = side_v.normalized()
			var up_v := side_v.cross(tang).normalized()
			var br := lerpf(0.20, 0.032, pow(s, 0.78))
			var br_pts: Array[Vector3] = []
			for k in range(b_rad + 1):
				var ka := (float(k) / float(b_rad)) * TAU
				br_pts.append(c_pt + (side_v * cos(ka) + up_v * sin(ka)) * br)
			b_rings.append(br_pts)

			# Hang slender feathery vertical weeping-willow curtains along the arching branches (ZERO blocky cabbage slabs!)
			if j >= 5 and j <= 14 and (j % 2 == 1 or j >= 12):
				var cur_w := lerpf(1.45, 0.95, s)
				var cur_h := lerpf(2.2, 3.4, s) * (1.12 if is_front_hero else 0.95)
				for c_k in range(2):
					var qm := QuadMesh.new()
					qm.size = Vector2(cur_w, cur_h)
					var yaw := base_az + float(c_k) * PI * 0.5 + float(j) * 0.35
					var pitch := 0.08 * (1.0 - s) # Hangs cleanly vertical like real weeping willow curtains!
					var leaf_pos := c_pt + Vector3(0.0, -cur_h * 0.44, 0.0)
					foliage_st.append_from(qm, 0, Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), leaf_pos))

			if j == 13 and b_i % 2 == 0:
				vine_anchors.append({"pos": c_pt, "az": base_az})

		for j in range(b_segs):
			for k in range(b_rad):
				var p00: Vector3 = b_rings[j][k]
				var p10: Vector3 = b_rings[j][k + 1]
				var p01: Vector3 = b_rings[j + 1][k]
				var p11: Vector3 = b_rings[j + 1][k + 1]
				branch_st.set_uv(Vector2(float(k) / float(b_rad), float(j) / float(b_segs) * 2.0)); branch_st.add_vertex(p00)
				branch_st.set_uv(Vector2(float(k + 1) / float(b_rad), float(j) / float(b_segs) * 2.0)); branch_st.add_vertex(p10)
				branch_st.set_uv(Vector2(float(k) / float(b_rad), float(j + 1) / float(b_segs) * 2.0)); branch_st.add_vertex(p01)
				branch_st.set_uv(Vector2(float(k + 1) / float(b_rad), float(j) / float(b_segs) * 2.0)); branch_st.add_vertex(p10)
				branch_st.set_uv(Vector2(float(k + 1) / float(b_rad), float(j + 1) / float(b_segs) * 2.0)); branch_st.add_vertex(p11)
				branch_st.set_uv(Vector2(float(k) / float(b_rad), float(j + 1) / float(b_segs) * 2.0)); branch_st.add_vertex(p01)

	branch_st.generate_normals()
	foliage_st.generate_normals()
	return {
		"trunk": trunk_st.commit(),
		"branches": branch_st.commit(),
		"foliage": foliage_st.commit(),
		"vine_anchors": vine_anchors,
	}

## Sculpted Ancient Three-Legged Bronze Ding Vessel Body ("青铜古鼎曲腹炉身" — replaces flat smooth cone buckets!)
static func build_ancient_ding_body_mesh(radius: float = 1.15, height: float = 1.25) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Profile points (r_scale, y_frac): rounded sacrificial cauldron belly -> waist rib -> constricted neck -> flared bronze lip -> hollow interior
	var profile := [
		Vector2(0.02, 0.00),
		Vector2(0.58, 0.04),
		Vector2(0.92, 0.22),
		Vector2(1.04, 0.48),
		Vector2(1.08, 0.56), # Decorative horizontal bronze waist rib!
		Vector2(1.01, 0.63),
		Vector2(0.90, 0.80),
		Vector2(0.94, 0.92),
		Vector2(1.10, 1.00), # Thickened flared cauldron lip
		Vector2(0.96, 1.00),
		Vector2(0.86, 0.84), # Hollow inner basin rim
		Vector2(0.02, 0.78),
	]
	var segs := 20
	var rings: Array = []
	for p_i in range(profile.size()):
		var prof: Vector2 = profile[p_i]
		var r := prof.x * radius
		var y := prof.y * height
		var ring: Array[Vector3] = []
		for j in range(segs + 1):
			var a := (float(j) / float(segs)) * TAU
			# Subtle 8-lobe ancient bronze casting relief ribbing along belly
			var lobe := 1.0 + (sin(a * 8.0) * 0.022 if (p_i >= 2 and p_i <= 6) else 0.0)
			ring.append(Vector3(cos(a) * r * lobe, y, sin(a) * r * lobe))
		rings.append(ring)

	for p_i in range(profile.size() - 1):
		var v0 := float(p_i) / float(profile.size() - 1)
		var v1 := float(p_i + 1) / float(profile.size() - 1)
		for j in range(segs):
			var u0 := float(j) / float(segs)
			var u1 := float(j + 1) / float(segs)
			var p00: Vector3 = rings[p_i][j]
			var p10: Vector3 = rings[p_i][j + 1]
			var p01: Vector3 = rings[p_i + 1][j]
			var p11: Vector3 = rings[p_i + 1][j + 1]
			st.set_uv(Vector2(u0 * 3.0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1 * 3.0, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u0 * 3.0, v1)); st.add_vertex(p01)
			st.set_uv(Vector2(u1 * 3.0, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1 * 3.0, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0 * 3.0, v1)); st.add_vertex(p01)

	st.generate_normals()
	return st.commit()

## Carved Ancient Stone Lantern Pavilion ("风栖古石灯柱")
static func build_stone_lantern_pavilion(stone_mat: Material, timber_mat: Material, lantern_mat: Material, bronze_mat: Material) -> Node3D:
	var grp := Node3D.new()

	# 1) Stepped Octagonal Carved Bluestone Pedestal
	var base := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 0.42; bc.bottom_radius = 0.52; bc.height = 0.28; bc.radial_segments = 8
	base.mesh = bc
	base.material_override = stone_mat
	base.position.y = 0.14
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(base)

	# 2) Fluted Tapered Hexagonal Stone Shaft
	var shaft := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.19; sc.bottom_radius = 0.28; sc.height = 1.48; sc.radial_segments = 6
	shaft.mesh = sc
	shaft.material_override = stone_mat
	shaft.position.y = 1.00
	grp.add_child(shaft)

	# 3) Flared Carved Stone Lotus Tray supporting the lantern chamber
	var tray := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.42; tc.bottom_radius = 0.22; tc.height = 0.18; tc.radial_segments = 6
	tray.mesh = tc
	tray.material_override = stone_mat
	tray.position.y = 1.80
	tray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(tray)

	# 4) Warm-Amber Translucent Paper-Screen Fire Chamber framed by 4 Dark Walnut Corner Mullions (NO white sphere!)
	var core := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(0.42, 0.50, 0.42)
	core.mesh = cb
	core.material_override = lantern_mat
	core.position.y = 2.14
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(core)

	for sx: float in [-0.21, 0.21]:
		for sz: float in [-0.21, 0.21]:
			var post := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(0.06, 0.54, 0.06)
			post.mesh = pb
			post.material_override = timber_mat
			post.position = Vector3(sx, 2.14, sz)
			post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			grp.add_child(post)

	# 5) Overhanging Hexagonal Dark-Slate Pagoda Roof Cap + Bronze Lotus Finial
	var roof := MeshInstance3D.new()
	var rc := CylinderMesh.new()
	rc.top_radius = 0.08; rc.bottom_radius = 0.62; rc.height = 0.34; rc.radial_segments = 6
	roof.mesh = rc
	roof.material_override = bronze_mat
	roof.position.y = 2.56
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(roof)

	var finial := MeshInstance3D.new()
	var fc := CylinderMesh.new()
	fc.top_radius = 0.02; fc.bottom_radius = 0.09; fc.height = 0.22; fc.radial_segments = 6
	finial.mesh = fc
	finial.material_override = bronze_mat
	finial.position.y = 2.82
	finial.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(finial)

	return grp
