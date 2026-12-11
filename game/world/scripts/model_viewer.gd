extends Node3D

## 《玄墟》全模型渲染展厅 — game/assets/models 全量 VRM / GLB / glTF 一次收录
## - 画廊模式（默认）：4x3 网格展厅，[←/→] 翻页浏览全部模型，点模型进入检视
## - 检视模式：360° 旋转缩放、赛璐璐/PBR、骨骼动画、线框、访达拖入
## - --render-all：批量把模型逐个渲染成缩略图，合成 contact sheet 出图

# ---------- 常量 ----------
const QuadrupedAnimator = preload("res://entities/companion/quadruped_animator.gd")
const LocomotionProfile = preload("res://entities/player/locomotion_profile.gd")
const MODEL_EXTS := [".vrm", ".glb", ".gltf"]
const GALLERY_COLS := 4
const GALLERY_ROWS := 3
const PER_PAGE := GALLERY_COLS * GALLERY_ROWS          # 12
const TILE_W := 440
const TILE_H := 310
const SHEET_COLS := 5
const SHEET_ROWS := 4
const SHEET_PER := SHEET_COLS * SHEET_ROWS             # 20
const GALLERY_OUT := "../qa/model_gallery"
const CJK_FONT_CANDIDATES := [
	"/System/Library/Fonts/Hiragino Sans GB.ttc",
	"/System/Library/Fonts/STHeiti Medium.ttc",
	"/System/Library/Fonts/PingFang.ttc",
	"/System/Library/Fonts/Supplemental/Songti.ttc",
]

# ---------- 模型数据 ----------
var model_entries: Array[Dictionary] = []
var total_pages := 0
var current_page := 0
var view_mode := 0                       # 0 = gallery, 1 = inspect
var current_index := -1
var current_custom_abs := ""
var unsupported_counts: Dictionary = {}

# ---------- 场景节点 ----------
var gallery_root: Node3D
var inspect_root: Node3D
var slot_roots: Array[Node3D] = []
var slot_labels: Array[Label3D] = []
var cam_pivot: Node3D
var camera: Camera3D
var gallery_group: Node3D

# ---------- 相机 ----------
var cam_yaw := 0.22
var cam_pitch := -0.32
var cam_dist := 13.8
var cam_target_y := 0.92
var dragging_orbit := false
var dragging_pan := false

# ---------- 检视状态 ----------
var use_toon_shader := true
var auto_spin := false
var anim_mode := 0                       # 0 idle, 1 walk, 2 run, 3 glide
var wireframe_on := false
var elapsed := 0.0
var current_model: Node3D = null
var current_anim: HumanoidAnimator = null
var current_quad = null                  # QuadrupedAnimator（无 clip 动物）
var walk_render_mode := false
var current_ap: AnimationPlayer = null
var current_clips: Array[String] = []
var current_clip_idx := 0

# ---------- 字体 ----------
var cjk_font: Font = null

# ---------- UI ----------
var canvas: CanvasLayer
var list_hdr_lbl: Label
var list_sub_lbl: Label
var item_buttons: Array[Button] = []
var page_lbl: Label
var title_lbl: Label
var info_lbl: Label
var btn_toon: Button
var btn_anim: Button
var btn_spin: Button
var btn_wire: Button
var status_lbl: Label

# ---------- 批量渲染 ----------
var batch_render := false
var render_tiles: Array[Image] = []
var render_names: Array[String] = []
var render_failures: Array[String] = []

# =====================================================================
# 生命周期
# =====================================================================
func _ready() -> void:
	_ensure_font()
	var args := OS.get_cmdline_user_args()
	batch_render = args.has("--render-all") or args.has("--render-walk")
	walk_render_mode = args.has("--render-walk")
	DisplayServer.window_set_title("玄墟 · 全模型渲染展厅 (70 VRM / GLB)")
	Engine.max_fps = 120
	if not batch_render:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	_setup_studio_stage()
	_scan_models()

	if batch_render:
		call_deferred("_run_batch_render")
		return

	_setup_ui()
	get_window().files_dropped.connect(_on_files_dropped)
	_refresh_gallery_page()

# =====================================================================
# 字体（中文）
# =====================================================================
func _ensure_font() -> void:
	for path in CJK_FONT_CANDIDATES:
		var fp := str(path)
		if not FileAccess.file_exists(fp):
			continue
		var ff := FontFile.new()
		if ff.load_dynamic_font(fp) == OK:
			cjk_font = ff
			return

func _apply_font(ctrl: Control) -> void:
	if cjk_font != null:
		ctrl.add_theme_font_override("font", cjk_font)

func _make_label3d(text: String, size: float, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.modulate = color
	if cjk_font != null:
		l.font = cjk_font
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.outline_size = 6
	l.outline_modulate = Color(0.02, 0.03, 0.05, 0.92)
	return l

# =====================================================================
# 舞台 / 灯光 / 相机
# =====================================================================
func _setup_studio_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.085, 0.10, 0.14)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.84, 0.94)
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.97, 0.90)
	key.light_energy = 1.35
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 40.0
	key.look_at_from_position(Vector3(6.0, 9.0, 8.0), Vector3(0.0, 0.8, 0.0), Vector3.UP)
	add_child(key)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.60, 0.82, 1.0)
	rim.light_energy = 0.70
	rim.look_at_from_position(Vector3(-5.0, 6.0, -6.0), Vector3(0.0, 0.9, 0.0), Vector3.UP)
	add_child(rim)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.92, 0.80, 0.62)
	fill.light_energy = 0.35
	fill.look_at_from_position(Vector3(0.0, 3.0, -9.0), Vector3(0.0, 0.9, 0.0), Vector3.UP)
	add_child(fill)

	# 展厅地面
	var floor := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40.0, 40.0)
	floor.mesh = plane
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.11, 0.13, 0.17)
	fmat.roughness = 0.78
	fmat.metallic = 0.12
	floor.material_override = fmat
	floor.position.y = -0.02
	add_child(floor)

	# 画廊层
	gallery_group = Node3D.new()
	gallery_group.name = "GalleryGroup"
	add_child(gallery_group)

	gallery_root = Node3D.new()
	gallery_root.name = "GalleryModels"
	gallery_group.add_child(gallery_root)

	inspect_root = Node3D.new()
	inspect_root.name = "InspectModel"
	add_child(inspect_root)

	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3(0.0, cam_target_y, 0.0)
	add_child(cam_pivot)
	camera = Camera3D.new()
	camera.fov = 46.0
	camera.near = 0.05
	camera.far = 200.0
	cam_pivot.add_child(camera)
	_update_camera_transform()

# =====================================================================
# 模型扫描
# =====================================================================
static func _resolve_shared_models_root(sub: String = "") -> String:
	var proj_dir := ProjectSettings.globalize_path("res://")
	var roots := [
		proj_dir.path_join("assets/models"),
		proj_dir.path_join("../assets/models"),
		OS.get_executable_path().get_base_dir().path_join("../../../game/assets/models"),
	]
	for root_v in roots:
		var r := str(root_v)
		var p := (r.path_join(sub) if not sub.is_empty() else r).simplify_path()
		if DirAccess.dir_exists_absolute(p):
			return p
	return proj_dir.path_join("assets/models").simplify_path()

func _scan_models() -> void:
	model_entries.clear()
	unsupported_counts.clear()
	var base_dir := _resolve_shared_models_root()
	_walk_dir(base_dir, "")
	model_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["rel"]) < str(b["rel"])
	)
	total_pages = maxi(1, ceili(float(model_entries.size()) / float(PER_PAGE)))

func _walk_dir(abs_root: String, rel_prefix: String) -> void:
	var full := abs_root if rel_prefix.is_empty() else abs_root.path_join(rel_prefix)
	var da := DirAccess.open(full)
	if da == null:
		return
	da.list_dir_begin()
	var fn := da.get_next()
	while not fn.is_empty():
		if not fn.begins_with("."):
			var sub_rel := fn if rel_prefix.is_empty() else rel_prefix.path_join(fn)
			var sub_abs := full.path_join(fn)
			if da.current_is_dir():
				_walk_dir(abs_root, sub_rel)
			else:
				var low := fn.to_lower()
				var is_model := false
				for ext in MODEL_EXTS:
					if low.ends_with(ext):
						is_model = true
						break
				if is_model:
					var sz := 0
					var fa := FileAccess.open(sub_abs, FileAccess.READ)
					if fa != null:
						sz = int(fa.get_length())
						fa.close()
					model_entries.append({
						"rel": sub_rel,
						"abs": sub_abs,
						"size_mb": float(sz) / (1024.0 * 1024.0),
						"is_vrm": low.ends_with(".vrm"),
					})
				elif low.ends_with(".fbx") or low.ends_with(".pmx") or low.ends_with(".blend"):
					var ext := fn.get_extension().to_lower()
					unsupported_counts[ext] = int(unsupported_counts.get(ext, 0)) + 1
		fn = da.get_next()
	da.list_dir_end()

# =====================================================================
# 画廊：全量分页浏览
# =====================================================================
func _clear_gallery() -> void:
	for n in gallery_root.get_children():
		n.queue_free()
	slot_roots.clear()
	slot_labels.clear()

func _refresh_gallery_page() -> void:
	_clear_gallery()
	view_mode = 0
	current_model = null
	current_anim = null
	current_quad = null
	current_ap = null
	current_clips.clear()
	inspect_root.visible = false
	gallery_group.visible = true

	var start := current_page * PER_PAGE
	var count := mini(PER_PAGE, model_entries.size() - start)
	for i in range(count):
		var idx := start + i
		var entry: Dictionary = model_entries[idx]
		var wrapper := _build_gallery_slot(idx, entry, i)
		slot_roots.append(wrapper)

	# 相机对准画廊
	var rows := ceili(float(count) / float(GALLERY_COLS))
	cam_target_y = 0.95
	cam_yaw = 0.0
	cam_pitch = -0.30 if rows <= 3 else -0.38
	cam_dist = 13.6 if rows <= 3 else 15.5
	_update_camera_transform()

	if not batch_render:
		_update_ui_for_gallery()

func _build_gallery_slot(idx: int, entry: Dictionary, slot_i: int) -> Node3D:
	var col := slot_i % GALLERY_COLS
	var row := slot_i / GALLERY_COLS
	var x := (float(col) - float(GALLERY_COLS - 1) * 0.5) * 2.55
	var z := (float(row) - float(GALLERY_ROWS - 1) * 0.5) * 2.65

	var slot := Node3D.new()
	slot.position = Vector3(x, 0.0, z)
	slot.name = "Slot_%03d" % idx
	gallery_root.add_child(slot)

	# 展台
	var ped := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.72; cyl.bottom_radius = 0.80; cyl.height = 0.10; cyl.radial_segments = 32
	ped.mesh = cyl
	ped.position.y = 0.05
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.16, 0.19, 0.25)
	pmat.roughness = 0.42
	pmat.metallic = 0.24
	ped.material_override = pmat
	slot.add_child(ped)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.70; tm.outer_radius = 0.75; tm.rings = 32; tm.ring_segments = 6
	ring.mesh = tm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.86, 0.68, 0.30)
	rmat.metallic = 0.82
	rmat.roughness = 0.26
	ring.material_override = rmat
	ring.position.y = 0.11
	slot.add_child(ring)

	# 模型
	var model := _load_scene_model(str(entry["abs"]))
	if model != null:
		slot.add_child(_wrap_normalized(model, 2.0, bool(entry["is_vrm"]), str(entry["abs"])))

	# 编号 + 名称
	var no_lbl := _make_label3d("#%02d" % (idx + 1), 26, Color(1.0, 0.86, 0.42))
	no_lbl.position = Vector3(0.0, 1.95, 0.0)
	slot.add_child(no_lbl)

	var rel := str(entry["rel"])
	var name_lbl := _make_label3d(rel.get_file().get_basename(), 16, Color(0.90, 0.94, 1.0))
	name_lbl.position = Vector3(0.0, 1.68, 0.0)
	slot.add_child(name_lbl)
	slot_labels.append(name_lbl)

	slot.set_meta("model_idx", idx)
	return slot

# =====================================================================
# 模型加载 / 归一化
# =====================================================================
func _load_scene_model(abs_path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(abs_path, state, 0, abs_path.get_base_dir())
	if err != OK:
		return null
	var scn: Node = doc.generate_scene(state)
	if scn == null or not (scn is Node3D):
		return null
	return scn as Node3D

## 把模型归一化到 target_span 最大跨度、脚底贴地 y=0、水平居中。
## 按最大维度（而非高度）缩放：很多野兽 GLB 是极端长条（恐龙纵深可达高度的 4 倍），
## 只按高度缩放会让它们冲出相机视野变成头部特写。
## 不改模型根节点自身 scale（GLB 常自带缩放），先平移让包围盒中心落原点、底部贴地，再用 wrapper 统一缩放。
func _wrap_normalized(model: Node3D, target_span: float, is_vrm: bool, abs_path: String) -> Node3D:
	var wrapper := Node3D.new()
	wrapper.name = "NormalizedModel"
	wrapper.add_child(model)
	var bounds := VRMLoader._compute_bounds(model, Transform3D.IDENTITY)
	var max_dim := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	if max_dim > 0.005:
		var center := bounds.get_center()
		model.position -= center
		model.position.y += bounds.size.y * 0.5
		wrapper.scale = Vector3.ONE * (target_span / max_dim)
	if is_vrm:
		# VRM 0.x 默认 -Z 朝前，需转 180° 面向 +Z 相机；VRM 1.0 是 +Z 朝前，保持原样
		wrapper.rotation.y = 0.0 if VRMLoader._is_vrm1_file(abs_path) else PI
	return wrapper

# =====================================================================
# 检视模式
# =====================================================================
func _inspect_at(idx: int) -> void:
	if idx < 0 or idx >= model_entries.size():
		return
	var entry: Dictionary = model_entries[idx]
	current_index = idx
	current_custom_abs = ""
	use_toon_shader = bool(entry["is_vrm"])
	_load_abs_file(str(entry["abs"]), str(entry["rel"]), float(entry["size_mb"]), bool(entry["is_vrm"]))

func _on_files_dropped(files: PackedStringArray) -> void:
	if files.is_empty() or batch_render:
		return
	var fp := str(files[0])
	var low := fp.to_lower()
	var ok := false
	for ext in MODEL_EXTS:
		if low.ends_with(ext):
			ok = true
			break
	if not ok:
		status_lbl.text = "仅支持 .vrm / .glb / .gltf"
		return
	var sz := 0
	var fa := FileAccess.open(fp, FileAccess.READ)
	if fa != null:
		sz = int(fa.get_length())
		fa.close()
	current_index = -1
	current_custom_abs = fp
	use_toon_shader = low.ends_with(".vrm")
	_load_abs_file(fp, fp.get_file(), float(sz) / (1024.0 * 1024.0), low.ends_with(".vrm"))

func _load_abs_file(abs_path: String, display_name: String, size_mb: float, is_vrm: bool) -> void:
	_clear_gallery()
	gallery_group.visible = false
	inspect_root.visible = true
	view_mode = 1
	for n in inspect_root.get_children():
		n.queue_free()

	current_model = null
	current_anim = null
	current_quad = null
	current_ap = null
	current_clips.clear()
	current_clip_idx = 0
	anim_mode = 0

	# 检视展台
	var ped := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.55; cyl.bottom_radius = 1.68; cyl.height = 0.12; cyl.radial_segments = 48
	ped.mesh = cyl
	ped.position.y = 0.06
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.15, 0.18, 0.23)
	pmat.roughness = 0.40
	pmat.metallic = 0.26
	ped.material_override = pmat
	inspect_root.add_child(ped)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.50; tm.outer_radius = 1.58; tm.rings = 48; tm.ring_segments = 8
	ring.mesh = tm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.88, 0.70, 0.32)
	rmat.metallic = 0.80
	rmat.roughness = 0.26
	rmat.emission_enabled = true
	rmat.emission = Color(0.90, 0.72, 0.28)
	rmat.emission_energy_multiplier = 0.35
	ring.material_override = rmat
	ring.position.y = 0.13
	inspect_root.add_child(ring)

	var model := _load_scene_model(abs_path)
	if model == null:
		title_lbl.text = "加载失败：" + display_name
		info_lbl.text = "无法解析该模型"
		return

	if use_toon_shader:
		VRMLoader._ensure_shaders()
		VRMLoader._upgrade_materials_recursive(model, true)
	else:
		VRMLoader._configure_pbr_shadows_recursive(model, true)

	var wrapper := _wrap_normalized(model, 2.45, is_vrm, abs_path)
	wrapper.name = "InspectTarget"
	inspect_root.add_child(wrapper)
	current_model = wrapper

	var stats := _inspect_hierarchy(wrapper)
	if is_vrm and int(stats["bones"]) > 0:
		current_anim = HumanoidAnimator.new()
		current_anim.bind(wrapper, 0.0)
		current_anim.set_profile(LocomotionProfile.for_hint(abs_path))
	else:
		current_quad = QuadrupedAnimator.new()
		current_quad.bind(wrapper)
		if not current_quad.is_effective():
			current_quad = null
	current_ap = _find_ap(wrapper)
	if current_ap != null:
		for an in current_ap.get_animation_list():
			current_clips.append(String(an))
		if current_clips.size() > 0:
			_play_clip(0)

	cam_target_y = 0.92
	cam_yaw = 0.22
	cam_pitch = -0.12
	cam_dist = 3.4
	_update_camera_transform()
	_update_anim_button_text()

	var fmt := "VRM" if is_vrm else abs_path.get_extension().to_upper()
	title_lbl.text = display_name
	info_lbl.text = "格式：%s\n体积：%.2f MB\n网格：%d（顶点 %d）\n骨骼：%d\n表情：%d\n动画：%d\n\n[←/→] 翻页 · [G] 返回画廊" % [
		fmt, size_mb,
		int(stats["meshes"]), int(stats["verts"]),
		int(stats["bones"]), int(stats["morphs"]),
		current_clips.size(),
	]
	_update_item_highlight()

func _inspect_hierarchy(root: Node) -> Dictionary:
	var out := {"meshes": 0, "verts": 0, "bones": 0, "morphs": 0}
	_inspect_rec(root, out)
	return out

func _inspect_rec(n: Node, out: Dictionary) -> void:
	if n is Skeleton3D:
		out["bones"] = int(out["bones"]) + (n as Skeleton3D).get_bone_count()
	elif n is MeshInstance3D:
		var mi := n as MeshInstance3D
		out["meshes"] = int(out["meshes"]) + 1
		if mi.mesh != null:
			out["morphs"] = int(out["morphs"]) + mi.mesh.get_blend_shape_count()
			for s in range(mi.mesh.get_surface_count()):
				var arr := mi.mesh.surface_get_arrays(s)
				if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
					out["verts"] = int(out["verts"]) + (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for c in n.get_children():
		_inspect_rec(c, out)

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var found := _find_ap(c)
		if found != null:
			return found
	return null

func _play_clip(ci: int) -> void:
	if current_ap == null or current_clips.is_empty():
		return
	current_clip_idx = posmod(ci, current_clips.size())
	var name_c := current_clips[current_clip_idx]
	var clip := current_ap.get_animation(name_c)
	if clip != null:
		clip.loop_mode = Animation.LOOP_LINEAR
	current_ap.play(name_c)

func _page_step(delta: int) -> void:
	if total_pages <= 1:
		return
	current_page = posmod(current_page + delta, total_pages)
	_refresh_gallery_page()

# =====================================================================
# UI
# =====================================================================
func _make_glass_panel(bg: Color = Color(0.07, 0.09, 0.14, 0.86), border: Color = Color(0.85, 0.72, 0.38, 0.35)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

func _setup_ui() -> void:
	canvas = CanvasLayer.new()
	add_child(canvas)

	# 左侧浏览器
	var left := PanelContainer.new()
	left.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left.offset_left = 16; left.offset_top = 16
	left.offset_right = 300; left.offset_bottom = -16
	left.add_theme_stylebox_override("panel", _make_glass_panel())
	canvas.add_child(left)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 7)
	left.add_child(lv)

	list_hdr_lbl = Label.new()
	list_hdr_lbl.text = "玄墟 · 全模型展厅"
	list_hdr_lbl.add_theme_font_size_override("font_size", 16)
	list_hdr_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.52))
	_apply_font(list_hdr_lbl)
	lv.add_child(list_hdr_lbl)

	list_sub_lbl = Label.new()
	list_sub_lbl.text = "点击模型检视 · 拖入文件预览"
	list_sub_lbl.add_theme_font_size_override("font_size", 11)
	list_sub_lbl.add_theme_color_override("font_color", Color(0.68, 0.76, 0.86))
	list_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(list_sub_lbl)
	lv.add_child(list_sub_lbl)

	page_lbl = Label.new()
	page_lbl.add_theme_font_size_override("font_size", 12)
	page_lbl.add_theme_color_override("font_color", Color(0.72, 0.92, 0.86))
	_apply_font(page_lbl)
	lv.add_child(page_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(scroll)
	var list_vbox := VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 3)
	scroll.add_child(list_vbox)

	for i in range(model_entries.size()):
		var e: Dictionary = model_entries[i]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%02d  %s" % [i + 1, str(e["rel"])]
		btn.add_theme_font_size_override("font_size", 11)
		_apply_font(btn)
		var idx := i
		btn.pressed.connect(func(): _inspect_at(idx))
		list_vbox.add_child(btn)
		item_buttons.append(btn)

	# 右上信息卡
	var right := PanelContainer.new()
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -330; right.offset_top = 16
	right.offset_right = -16; right.offset_bottom = 232
	right.add_theme_stylebox_override("panel", _make_glass_panel())
	canvas.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	right.add_child(rv)

	title_lbl = Label.new()
	title_lbl.text = "画廊总览"
	title_lbl.add_theme_font_size_override("font_size", 15)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62))
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(title_lbl)
	rv.add_child(title_lbl)

	info_lbl = Label.new()
	info_lbl.add_theme_font_size_override("font_size", 12)
	info_lbl.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
	info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(info_lbl)
	rv.add_child(info_lbl)

	# 底部工具栏
	var bot := PanelContainer.new()
	bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot.offset_left = 318; bot.offset_top = -70
	bot.offset_right = -16; bot.offset_bottom = -16
	bot.add_theme_stylebox_override("panel", _make_glass_panel())
	canvas.add_child(bot)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 6)
	bot.add_child(bh)

	_add_button(bh, "上一页 [←]", func(): _page_step(-1))
	_add_button(bh, "下一页 [→]", func(): _page_step(1))
	_add_button(bh, "画廊 [G]", func(): _refresh_gallery_page())

	btn_toon = _add_button(bh, "着色 [T]", _toggle_toon)
	btn_anim = _add_button(bh, "动作 [A]", _cycle_anim)
	btn_spin = _add_button(bh, "旋转 [Space]", _toggle_spin)
	btn_wire = _add_button(bh, "线框 [W]", _toggle_wireframe)
	_add_button(bh, "重置 [R]", _reset_camera)
	_add_button(bh, "批量出图", func(): _run_batch_render())

	status_lbl = Label.new()
	status_lbl.text = "左键旋转 · 滚轮缩放 · 右键平移"
	status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_lbl.add_theme_font_size_override("font_size", 11)
	status_lbl.add_theme_color_override("font_color", Color(0.68, 0.78, 0.88))
	_apply_font(status_lbl)
	bh.add_child(status_lbl)

	_update_ui_for_gallery()

func _add_button(parent: HBoxContainer, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 12)
	_apply_font(b)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _update_ui_for_gallery() -> void:
	if list_hdr_lbl == null:
		return
	var vrm_n := 0
	var glb_n := 0
	for e in model_entries:
		if bool(e["is_vrm"]): vrm_n += 1
		else: glb_n += 1
	list_hdr_lbl.text = "玄墟 · 全模型展厅（%d）" % model_entries.size()
	list_sub_lbl.text = "VRM %d · GLB %d · 点击模型检视 · 拖入文件预览" % [vrm_n, glb_n]
	page_lbl.text = "第 %d / %d 页   ·   本页 %d 个模型" % [
		current_page + 1, total_pages,
		clampi(model_entries.size() - current_page * PER_PAGE, 0, PER_PAGE),
	]
	title_lbl.text = "画廊总览"
	var vrm_s := "VRM（学院 / 镇上）"
	var glb_s := "GLB（野兽 / 道具）"
	info_lbl.text = "共收录 %d 个模型：\n• %s\n• %s\n\n[←/→] 翻页\n[G] 返回画廊\n点击模型进入检视" % [
		model_entries.size(), vrm_s, glb_s,
	]
	_update_item_highlight()

func _update_item_highlight() -> void:
	for i in range(item_buttons.size()):
		item_buttons[i].modulate = Color(1.0, 0.90, 0.45) if i == current_index else Color(0.86, 0.88, 0.92)

# =====================================================================
# 工具栏动作
# =====================================================================
func _toggle_toon() -> void:
	if view_mode != 1:
		return
	use_toon_shader = not use_toon_shader
	btn_toon.text = "着色：" + ("赛璐璐 [T]" if use_toon_shader else "PBR [T]")
	if current_index >= 0:
		var e: Dictionary = model_entries[current_index]
		_load_abs_file(str(e["abs"]), str(e["rel"]), float(e["size_mb"]), bool(e["is_vrm"]))
	elif not current_custom_abs.is_empty():
		_load_abs_file(current_custom_abs, current_custom_abs.get_file(), 0.0, current_custom_abs.to_lower().ends_with(".vrm"))

func _cycle_anim() -> void:
	if current_anim != null or current_quad != null:
		anim_mode = (anim_mode + 1) % 4
		# 有自带 clip 时同步切到对应状态的片段
		if current_clips.size() > 0:
			var wanted: String = String(["idle", "walk", "run", "fly"][anim_mode % 4])
			for i in range(current_clips.size()):
				var cn := String(current_clips[i]).to_lower()
				if cn.contains(wanted) or (wanted == "run" and cn.contains("gallop")):
					_play_clip(i)
					break
	elif current_clips.size() > 0:
		_play_clip(current_clip_idx + 1)
	_update_anim_button_text()

func _update_anim_button_text() -> void:
	if btn_anim == null:
		return
	if current_anim != null or current_quad != null:
		var labels := ["待机", "行走", "奔跑", "御空"]
		var txt: String = "动作：" + String(labels[anim_mode % 4])
		if current_clips.size() > 0:
			txt += " · " + String(current_clips[current_clip_idx]).get_basename()
		btn_anim.text = txt + " [A]"
	elif current_clips.size() > 0:
		btn_anim.text = "动画：" + current_clips[current_clip_idx] + " [A]"
	else:
		btn_anim.text = "静态 [A]"

func _toggle_spin() -> void:
	auto_spin = not auto_spin
	if btn_spin != null:
		btn_spin.text = "旋转：" + ("开 [Space]" if auto_spin else "关 [Space]")

func _toggle_wireframe() -> void:
	wireframe_on = not wireframe_on
	get_viewport().debug_draw = Viewport.DEBUG_DRAW_WIREFRAME if wireframe_on else Viewport.DEBUG_DRAW_DISABLED
	if btn_wire != null:
		btn_wire.text = "线框：" + ("开 [W]" if wireframe_on else "关 [W]")

func _reset_camera() -> void:
	if view_mode == 0:
		cam_yaw = 0.0; cam_pitch = -0.32; cam_dist = 13.8; cam_target_y = 0.95
	else:
		cam_yaw = 0.22; cam_pitch = -0.12; cam_dist = 3.4; cam_target_y = 0.92
	_update_camera_transform()

func _update_camera_transform() -> void:
	if cam_pivot == null or camera == null:
		return
	cam_pivot.position = Vector3(0.0, cam_target_y, 0.0)
	cam_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0.0)
	camera.position = Vector3(0.0, 0.0, cam_dist)

# =====================================================================
# 输入
# =====================================================================
func _unhandled_input(event: InputEvent) -> void:
	if batch_render:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			dragging_orbit = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			dragging_pan = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			cam_dist = clampf(cam_dist * 0.90, 0.8, 30.0)
			_update_camera_transform()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			cam_dist = clampf(cam_dist * 1.11, 0.8, 30.0)
			_update_camera_transform()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if dragging_orbit:
			cam_yaw -= mm.relative.x * 0.006
			cam_pitch = clampf(cam_pitch - mm.relative.y * 0.005, -1.30, 0.95)
			_update_camera_transform()
		elif dragging_pan:
			cam_target_y = clampf(cam_target_y + mm.relative.y * 0.004, 0.1, 3.0)
			_update_camera_transform()
	elif event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_LEFT:
			_page_step(-1)
		elif ke.keycode == KEY_RIGHT:
			_page_step(1)
		elif ke.keycode == KEY_G:
			_refresh_gallery_page()
		elif ke.keycode == KEY_SPACE:
			_toggle_spin()
		elif ke.keycode == KEY_T:
			_toggle_toon()
		elif ke.keycode == KEY_A:
			_cycle_anim()
		elif ke.keycode == KEY_W:
			_toggle_wireframe()
		elif ke.keycode == KEY_R:
			_reset_camera()
		elif ke.keycode == KEY_ENTER and view_mode == 0:
			var start := current_page * PER_PAGE
			if start < model_entries.size():
				_inspect_at(start)

func _process(delta: float) -> void:
	elapsed += delta
	if auto_spin and current_model != null and is_instance_valid(current_model):
		current_model.rotation.y += delta * 0.6
	if current_anim != null:
		if anim_mode == 0:
			current_anim.update(delta, elapsed, 0.0, false, false)
		elif anim_mode == 1:
			current_anim.update(delta, elapsed, 0.45, false, false)
		elif anim_mode == 2:
			current_anim.update(delta, elapsed, 1.4, false, false)
		else:
			current_anim.update(delta, elapsed, 0.4, true, true)
	elif current_quad != null and current_quad.is_effective():
		var speeds: Array[float] = [0.0, 0.35, 1.0, 0.6]
		var modes: Array[String] = ["idle", "walk", "gallop", "fly"]
		current_quad.update(delta, speeds[anim_mode % 4], elapsed, modes[anim_mode % 4])

# =====================================================================
# 批量渲染：70 个模型 -> 缩略图 -> contact sheet
# =====================================================================
func _run_batch_render() -> void:
	if model_entries.is_empty():
		return
	batch_render = true
	if canvas != null:
		canvas.visible = false
	for child in gallery_group.get_children():
		if child is Label3D:
			child.visible = false

	render_tiles.clear()
	render_names.clear()
	render_failures.clear()

	var out_abs := ProjectSettings.globalize_path("res://").path_join(GALLERY_OUT).simplify_path()
	DirAccess.make_dir_recursive_absolute(out_abs)

	# 用检视展台逐个渲染，统一构图
	gallery_group.visible = false
	inspect_root.visible = true

	for i in range(model_entries.size()):
		var e: Dictionary = model_entries[i]
		var abs := str(e["abs"])
		var rel := str(e["rel"])
		await _render_single_tile(abs, rel, bool(e["is_vrm"]))
		if i % 10 == 9:
			print("[RENDER] %d / %d" % [i + 1, model_entries.size()])

	# 合成 contact sheets（每 20 个一张）
	var sheets: Array[String] = []
	var sheet_count := ceili(float(render_tiles.size()) / float(SHEET_PER))
	for s in range(sheet_count):
		var start := s * SHEET_PER
		var cnt := mini(SHEET_PER, render_tiles.size() - start)
		var rows := ceili(float(cnt) / float(SHEET_COLS))
		var sheet := Image.create(SHEET_COLS * TILE_W, rows * TILE_H, false, Image.FORMAT_RGB8)
		sheet.fill(Color(0.05, 0.06, 0.08, 1.0))
		for k in range(cnt):
			var tile := render_tiles[start + k]
			var col := k % SHEET_COLS
			var row := k / SHEET_COLS
			sheet.blit_rect(tile, Rect2i(0, 0, tile.get_width(), tile.get_height()), Vector2i(col * TILE_W, row * TILE_H))
		var prefix := "walk_sheet" if walk_render_mode else "gallery_sheet"
		var sp := out_abs.path_join("%s_%02d.jpg" % [prefix, s + 1])
		sheet.save_jpg(sp, 0.86)
		sheets.append(sp)
		print("[RENDER] sheet -> ", sp)

	# 报告
	var report := {
		"total_models": model_entries.size(),
		"rendered": render_tiles.size(),
		"failed": render_failures.size(),
		"failures": render_failures,
		"names": render_names,
		"sheets": sheets,
		"tile_size": "%dx%d" % [TILE_W, TILE_H],
	}
	var report_name := "walk_render_report.json" if walk_render_mode else "render_report.json"
	var f := FileAccess.open(out_abs.path_join(report_name), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	print("[RENDER] DONE rendered=%d failed=%d sheets=%d" % [render_tiles.size(), render_failures.size(), sheets.size()])
	if not OS.has_feature("editor"):
		get_tree().quit()

func _render_single_tile(abs_path: String, display_name: String, is_vrm: bool) -> void:
	for n in inspect_root.get_children():
		if n.name.begins_with("TileTarget"):
			inspect_root.remove_child(n)
			n.free()

	var model := _load_scene_model(abs_path)
	if model == null:
		render_failures.append(display_name)
		return

	if is_vrm:
		VRMLoader._ensure_shaders()
		VRMLoader._upgrade_materials_recursive(model, true)
	else:
		VRMLoader._configure_pbr_shadows_recursive(model, true)
	var wrapper := _wrap_normalized(model, 2.45, is_vrm, abs_path)
	wrapper.name = "TileTarget"
	inspect_root.add_child(wrapper)

	cam_yaw = 0.85 if walk_render_mode else 0.20
	cam_pitch = -0.14
	cam_dist = 3.5
	cam_target_y = 0.95
	_update_camera_transform()

	# P5: --render-walk 模式下先把模型驱动到行走中段再截图
	if walk_render_mode:
		var tile_anim = null
		var tile_quad = null
		if is_vrm:
			tile_anim = HumanoidAnimator.new()
			tile_anim.bind(wrapper, 0.0)
			tile_anim.set_profile(LocomotionProfile.for_hint(abs_path))
		else:
			tile_quad = QuadrupedAnimator.new()
			tile_quad.bind(wrapper)
			if not tile_quad.is_effective():
				tile_quad = null
		for k in range(12):
			var t := float(k) * 0.033
			if tile_anim != null:
				tile_anim.update(0.033, 0.62, t, false, false)
			if tile_quad != null:
				tile_quad.update(0.033, 0.55, t, "walk")

	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw

	var img := get_viewport().get_texture().get_image()
	if img == null:
		render_failures.append(display_name + " (no frame)")
		return
	if img.get_format() != Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGB8)
	img.resize(TILE_W, TILE_H, Image.INTERPOLATE_BILINEAR)
	render_tiles.append(img)
	render_names.append(display_name)
