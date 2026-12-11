class_name IslandHUD
extends CanvasLayer

## Minimal Translucent Oriental HUD for Luxnoria Isle (> 88% Clear Sky & Ocean View!)

var world_ref: Node = null
var hero_ref: IslandHero = null

var _zone_label: Label = null
var _weather_label: Label = null
var _fps_label: Label = null
var _mute_btn: Button = null
var _hero_name_lbl: Label = null
var _hero_title_lbl: Label = null
var _stamina_wheel: StaminaWheel = null
var _squad_cards: Array[Dictionary] = []
var _prompt_panel: PanelContainer = null
var _prompt_lbl: Label = null
var _toast_lbl: Label = null
var _toast_t: float = 0.0
var _dlg_backdrop: ColorRect = null
var _dlg_speaker: Label = null
var _dlg_body: Label = null
var _dlg_lines: Array = []
var _dlg_idx: int = 0
var _tp_backdrop: ColorRect = null
var _radar_draw: Control = null
var _hint_lbl: Label = null
var _hint_expanded: bool = false
var _quest_title_lbl: Label = null
var _quest_hint_lbl: Label = null
var _burst_panel: PanelContainer = null
var _burst_title_lbl: Label = null
var _burst_sub_lbl: Label = null
var _burst_t: float = 0.0
var _trial_panel: PanelContainer = null
var _trial_lbl: Label = null
var _debug_tools_btn: Button = null
var _debug_drawer: VBoxContainer = null
var _hud_text_accum: float = 0.0
var _radar_accum: float = 0.0

func _ready() -> void:
	layer = 10

func bind(world: Node, hero: IslandHero) -> void:
	world_ref = world
	hero_ref = hero
	_build_ui()
	hero.hero_switched.connect(_on_hero_switched)
	hero.toast_requested.connect(show_toast)
	hero.burst_banner_requested.connect(show_burst_banner)
	_on_hero_switched(hero.current_hero_idx, IslandHero.PARTY_PRESETS[hero.current_hero_idx])

func _panel_sb(bg: Color = Color(0.08, 0.14, 0.21, 0.40), border: Color = Color(0.92, 0.89, 0.78, 0.34), radius: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb

func _btn(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92))
	b.add_theme_stylebox_override("normal", _panel_sb(Color(0.08, 0.14, 0.22, 0.44), Color(0.90, 0.88, 0.78, 0.32), 9))
	b.add_theme_stylebox_override("hover", _panel_sb(Color(0.14, 0.24, 0.34, 0.74), Color(0.96, 0.86, 0.56, 0.78), 9))
	b.add_theme_stylebox_override("pressed", _panel_sb(Color(0.20, 0.30, 0.38, 0.86), Color(0.96, 0.84, 0.48, 0.92), 9))
	b.pressed.connect(cb)
	return b

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 1) Top-Left Slim Single-Strip Location + Weather + FPS
	var tl_p := PanelContainer.new()
	tl_p.position = Vector2(18, 16)
	tl_p.add_theme_stylebox_override("panel", _panel_sb())
	root.add_child(tl_p)
	var tl := HBoxContainer.new()
	tl.add_theme_constant_override("separation", 9)
	tl_p.add_child(tl)

	_zone_label = Label.new()
	_zone_label.text = "山顶 · 折光白塔观星台"
	_zone_label.add_theme_font_size_override("font_size", 13)
	_zone_label.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92))
	tl.add_child(_zone_label)

	var dot1 := Label.new(); dot1.text = "·"; dot1.add_theme_color_override("font_color", Color(0.65, 0.84, 0.80, 0.65))
	tl.add_child(dot1)

	_weather_label = Label.new()
	_weather_label.text = "晴空"
	_weather_label.add_theme_font_size_override("font_size", 12)
	_weather_label.add_theme_color_override("font_color", Color(0.90, 0.96, 0.98, 0.90))
	tl.add_child(_weather_label)

	var dot2 := Label.new(); dot2.text = "·"; dot2.add_theme_color_override("font_color", Color(0.65, 0.84, 0.80, 0.65))
	tl.add_child(dot2)

	_fps_label = Label.new()
	_fps_label.text = "-- FPS"
	_fps_label.add_theme_font_size_override("font_size", 11)
	_fps_label.add_theme_color_override("font_color", Color(0.68, 0.92, 0.90, 0.82))
	tl.add_child(_fps_label)

	# 1B) Subtle Translucent Main Quest & Echo Progress Strip under Top-Left
	var q_p := PanelContainer.new()
	q_p.position = Vector2(18, 52)
	q_p.add_theme_stylebox_override("panel", _panel_sb(Color(0.08, 0.14, 0.21, 0.36), Color(0.96, 0.86, 0.56, 0.32), 10))
	root.add_child(q_p)
	var qv := VBoxContainer.new()
	qv.add_theme_constant_override("separation", 2)
	q_p.add_child(qv)
	_quest_title_lbl = Label.new()
	_quest_title_lbl.text = "✦ 记忆回声 0/6 · 序章"
	_quest_title_lbl.add_theme_font_size_override("font_size", 12)
	_quest_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.90, 0.62))
	qv.add_child(_quest_title_lbl)
	_quest_hint_lbl = Label.new()
	_quest_hint_lbl.text = "前往南湾晴风海港木栈桥头，触碰雾中微光"
	_quest_hint_lbl.add_theme_font_size_override("font_size", 11)
	_quest_hint_lbl.add_theme_color_override("font_color", Color(0.94, 0.96, 0.96, 0.86))
	qv.add_child(_quest_hint_lbl)

	# 2) Top-Right Minimal Quick Actions + Collapsible Drawer
	var tr := VBoxContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.offset_left = -430
	tr.offset_right = -18
	tr.offset_top = 16
	tr.offset_bottom = 140
	tr.add_theme_constant_override("separation", 6)
	root.add_child(tr)

	var q_row := HBoxContainer.new()
	q_row.alignment = BoxContainer.ALIGNMENT_END
	q_row.add_theme_constant_override("separation", 6)
	tr.add_child(q_row)
	q_row.add_child(_btn("🗺️ 环岛传送 [M]", toggle_teleport_menu))
	_mute_btn = _btn("🔊", func():
		var sfx = world_ref.get("sound_fx")
		if sfx != null and sfx.has_method("toggle_mute"):
			var on: bool = bool(sfx.call("toggle_mute"))
			_mute_btn.text = "🔊" if on else "🔇"
	)
	q_row.add_child(_mute_btn)

	_debug_drawer = VBoxContainer.new()
	_debug_drawer.visible = false
	_debug_drawer.add_theme_constant_override("separation", 6)
	# Hidden by default from frontend HUD (weather & time evolve dynamically; press [F10] only if manual debug override is needed)
	_debug_tools_btn = _btn("⚙ 工具", func(): _debug_drawer.visible = not _debug_drawer.visible)
	_debug_tools_btn.visible = false
	q_row.add_child(_debug_tools_btn)
	tr.add_child(_debug_drawer)

	var r1 := HBoxContainer.new()
	r1.alignment = BoxContainer.ALIGNMENT_END; r1.add_theme_constant_override("separation", 5)
	_debug_drawer.add_child(r1)
	r1.add_child(_btn("🌅 晨曦", func(): world_ref.call("set_time_preset", 6.35)))
	r1.add_child(_btn("☀️ 晴午", func(): world_ref.call("set_time_preset", 15.7)))
	r1.add_child(_btn("🌇 晚霞", func(): world_ref.call("set_time_preset", 17.6)))
	r1.add_child(_btn("🌙 雾夜", func(): world_ref.call("set_time_preset", 22.0)))

	var r2 := HBoxContainer.new()
	r2.alignment = BoxContainer.ALIGNMENT_END; r2.add_theme_constant_override("separation", 5)
	_debug_drawer.add_child(r2)
	r2.add_child(_btn("晴空", func(): world_ref.call("set_weather_mode", "sunny")))
	r2.add_child(_btn("细雨", func(): world_ref.call("set_weather_mode", "rain")))
	r2.add_child(_btn("瑞雪", func(): world_ref.call("set_weather_mode", "snow")))
	r2.add_child(_btn("♻️ 重载", func(): HotReloader.trigger_live_scene_reload(["手动热重载"])))

	# 3) Right-Center 4-Member Squad Switcher Cards
	var sq_box := VBoxContainer.new()
	sq_box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	sq_box.offset_left = -168; sq_box.offset_right = -18
	sq_box.offset_top = -100; sq_box.offset_bottom = 110
	sq_box.add_theme_constant_override("separation", 7)
	root.add_child(sq_box)
	_squad_cards.clear()
	for i in range(IslandHero.PARTY_PRESETS.size()):
		var sp: Dictionary = IslandHero.PARTY_PRESETS[i]
		var idx := i
		var b := _btn("[%d]  %s" % [i + 1, str(sp["name"])], func(): hero_ref.load_hero(idx, true))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sq_box.add_child(b)
		_squad_cards.append({"btn": b, "spec": sp})

	# 4) Bottom-Left Subtle Hero Tag + Stamina Wheel (appears automatically during flight/sprint)
	var bl := PanelContainer.new()
	bl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl.offset_left = 18; bl.offset_right = 216
	bl.offset_top = -72; bl.offset_bottom = -18
	bl.add_theme_stylebox_override("panel", _panel_sb())
	root.add_child(bl)
	var blv := VBoxContainer.new()
	blv.add_theme_constant_override("separation", 2)
	bl.add_child(blv)
	_hero_name_lbl = Label.new()
	_hero_name_lbl.add_theme_font_size_override("font_size", 15)
	_hero_name_lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 0.94))
	blv.add_child(_hero_name_lbl)
	_hero_title_lbl = Label.new()
	_hero_title_lbl.add_theme_font_size_override("font_size", 11)
	_hero_title_lbl.add_theme_color_override("font_color", Color(0.56, 0.94, 0.86))
	blv.add_child(_hero_title_lbl)

	_stamina_wheel = StaminaWheel.new()
	_stamina_wheel.set_anchors_preset(Control.PRESET_CENTER)
	_stamina_wheel.offset_left = 84; _stamina_wheel.offset_right = 136
	_stamina_wheel.offset_top = -26; _stamina_wheel.offset_bottom = 26
	_stamina_wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_stamina_wheel)
	_stamina_wheel.bind(hero_ref)

	# 5) Bottom-Right Clean Island Radar Compass
	_radar_draw = Control.new()
	_radar_draw.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_radar_draw.offset_left = -132; _radar_draw.offset_right = -18
	_radar_draw.offset_top = -132; _radar_draw.offset_bottom = -18
	_radar_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radar_draw.draw.connect(_draw_island_radar)
	root.add_child(_radar_draw)

	# 6) Bottom-Center Whisper-Light Key Hint inside translucent dark capsule ([H] toggles full reference)
	var hint_center := CenterContainer.new()
	hint_center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint_center.offset_top = -34; hint_center.offset_bottom = -8
	hint_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint_center)
	var hint_p := PanelContainer.new()
	hint_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_p.add_theme_stylebox_override("panel", _panel_sb(Color(0.06, 0.11, 0.17, 0.48), Color(0.92, 0.89, 0.78, 0.24), 12))
	hint_center.add_child(hint_p)
	_hint_lbl = Label.new()
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.text = "WASD 移动 · V 漫步 · Space 展帆/收帆降落 · Q 终结技(空:爬升) · C 俯冲 · 1-4 切人 · E 交互 · M 航图 · H 说明"
	_hint_lbl.add_theme_font_size_override("font_size", 11)
	_hint_lbl.add_theme_color_override("font_color", Color(0.98, 0.97, 0.93, 0.90))
	hint_p.add_child(_hint_lbl)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_panel.offset_left = -140; _prompt_panel.offset_right = 140
	_prompt_panel.offset_top = 86; _prompt_panel.offset_bottom = 122
	_prompt_panel.visible = false
	_prompt_panel.add_theme_stylebox_override("panel", _panel_sb(Color(0.05, 0.12, 0.14, 0.72), Color(0.36, 0.94, 0.86, 0.72), 14))
	root.add_child(_prompt_panel)
	_prompt_lbl = Label.new()
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_size_override("font_size", 13)
	_prompt_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 0.94))
	_prompt_panel.add_child(_prompt_lbl)

	_toast_lbl = Label.new()
	_toast_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast_lbl.offset_top = 64; _toast_lbl.offset_bottom = 96
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.visible = false
	_toast_lbl.add_theme_font_size_override("font_size", 16)
	_toast_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.08, 0.10, 0.92))
	_toast_lbl.add_theme_constant_override("outline_size", 4)
	root.add_child(_toast_lbl)

	# Cinematic Burst Banner (top-center subtle floating card on [Q]/[R])
	_burst_panel = PanelContainer.new()
	_burst_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_burst_panel.offset_left = -210; _burst_panel.offset_right = 210
	_burst_panel.offset_top = 104; _burst_panel.offset_bottom = 166
	_burst_panel.visible = false
	_burst_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_burst_panel.add_theme_stylebox_override("panel", _panel_sb(Color(0.05, 0.10, 0.17, 0.72), Color(0.96, 0.86, 0.56, 0.72), 12))
	root.add_child(_burst_panel)
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 2)
	_burst_panel.add_child(bvb)
	_burst_title_lbl = Label.new()
	_burst_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_burst_title_lbl.add_theme_font_size_override("font_size", 18)
	bvb.add_child(_burst_title_lbl)
	_burst_sub_lbl = Label.new()
	_burst_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_burst_sub_lbl.add_theme_font_size_override("font_size", 12)
	_burst_sub_lbl.add_theme_color_override("font_color", Color(0.93, 0.96, 0.97, 0.88))
	bvb.add_child(_burst_sub_lbl)

	# Dedicated Aerial Ring Trial Timer Pill (never spams toast notifications!)
	_trial_panel = PanelContainer.new()
	_trial_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_trial_panel.offset_left = -165; _trial_panel.offset_right = 165
	_trial_panel.offset_top = 18; _trial_panel.offset_bottom = 52
	_trial_panel.visible = false
	_trial_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trial_panel.add_theme_stylebox_override("panel", _panel_sb(Color(0.06, 0.16, 0.22, 0.68), Color(0.46, 0.94, 0.90, 0.78), 14))
	root.add_child(_trial_panel)
	_trial_lbl = Label.new()
	_trial_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_trial_lbl.add_theme_font_size_override("font_size", 13)
	_trial_lbl.add_theme_color_override("font_color", Color(0.76, 0.98, 0.95))
	_trial_panel.add_child(_trial_lbl)

	_build_dialogue_modal(root)
	_build_teleport_modal(root)

func _build_dialogue_modal(root: Control) -> void:
	_dlg_backdrop = ColorRect.new()
	_dlg_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dlg_backdrop.color = Color(0.01, 0.03, 0.05, 0.18)
	_dlg_backdrop.visible = false
	root.add_child(_dlg_backdrop)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	card.offset_left = 220; card.offset_right = -220
	card.offset_top = -196; card.offset_bottom = -42
	card.add_theme_stylebox_override("panel", _panel_sb(Color(0.05, 0.09, 0.12, 0.86), Color(0.74, 0.92, 0.84, 0.65), 14))
	_dlg_backdrop.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	_dlg_speaker = Label.new()
	_dlg_speaker.add_theme_font_size_override("font_size", 15)
	_dlg_speaker.add_theme_color_override("font_color", Color(0.42, 0.96, 0.88))
	vb.add_child(_dlg_speaker)

	_dlg_body = Label.new()
	_dlg_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dlg_body.add_theme_font_size_override("font_size", 14)
	_dlg_body.add_theme_color_override("font_color", Color(0.95, 0.97, 0.94))
	vb.add_child(_dlg_body)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.add_theme_constant_override("separation", 8)
	vb.add_child(hb)
	hb.add_child(_btn("继续", _advance_dialogue))
	hb.add_child(_btn("离开", close_dialogue))

func _build_teleport_modal(root: Control) -> void:
	_tp_backdrop = ColorRect.new()
	_tp_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tp_backdrop.color = Color(0.02, 0.05, 0.08, 0.56)
	_tp_backdrop.visible = false
	root.add_child(_tp_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tp_backdrop.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 0)
	card.add_theme_stylebox_override("panel", _panel_sb(Color(0.05, 0.10, 0.13, 0.90), Color(0.46, 0.92, 0.84, 0.65), 14))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "✦ 光蚀之屿 · 晴海航图传送"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 16)
	hdr.add_theme_color_override("font_color", Color(0.97, 0.91, 0.68))
	vb.add_child(hdr)

	var spots := [
		{"name": "🔭 山顶 · 折光白塔观星台", "pos": IslandMath.ACADEMY_POS + Vector3(0.0, 0.2, 8.5), "yaw": PI},
		{"name": "⛵ 西坡 · 西风帆坊与风车塔", "pos": IslandMath.FORGE_POS + Vector3(5.0, 0.2, 7.5), "yaw": 0.4},
		{"name": "🌿 东谷 · 风铃草坡与栖光牧场", "pos": IslandMath.PASTURE_POS + Vector3(-11.0, 0.2, 4.0), "yaw": -1.2},
		{"name": "⚓ 南湾 · 晴风海港与木栈桥", "pos": IslandMath.TOWN_POS + Vector3(0.0, 0.2, 12.0), "yaw": PI},
		{"name": "🏛️ 西南半岛 · 望潮古遗迹", "pos": IslandMath.RUINS_CAPE_POS + Vector3(9.5, 0.2, -9.5), "yaw": 0.6},
		{"name": "🌸 东北半岛 · 蓝花楹星谷", "pos": IslandMath.JACARANDA_VALE_POS + Vector3(-8.5, 0.2, 8.5), "yaw": -0.6},
		{"name": "🌺 外海 · 东海樱岛观海亭", "pos": Vector3(214.0, 26.0, -76.0), "yaw": 1.1},
		{"name": "⭐ 外海 · 西海星礁断碑", "pos": Vector3(-210.0, 24.0, -96.0), "yaw": -1.1},
		{"name": "🗼 外海 · 北海观风屿钟楼", "pos": Vector3(18.0, 34.0, -230.0), "yaw": PI},
		{"name": "🌊 外海 · 南洋雾礁守雾站", "pos": Vector3(-112.0, 20.0, 209.0), "yaw": 0.3},
	]
	for sp in spots:
		var base_dest: Vector3 = sp["pos"]
		var dyaw: float = float(sp["yaw"])
		var label_s := str(sp["name"])
		vb.add_child(_btn(label_s, func():
			if hero_ref.is_sitting_bench:
				hero_ref.exit_bench_sit()
			var p := Vector3(base_dest.x, IslandMath.get_ground_height(base_dest.x, base_dest.z, base_dest.y + 4.0) + 0.1, base_dest.z)
			hero_ref.global_position = p
			hero_ref.velocity = Vector3.ZERO
			hero_ref.is_flying = false
			hero_ref._soft_fall_active = false
			hero_ref.cam_yaw = dyaw
			toggle_teleport_menu()
			show_toast("已抵达 · " + label_s, Color(0.46, 0.96, 0.88))
		))
	vb.add_child(_btn("关闭 [M]", toggle_teleport_menu))

func open_dialogue(speaker: String, lines: Array) -> void:
	_dlg_lines = lines
	_dlg_idx = 0
	_dlg_speaker.text = speaker
	_dlg_body.text = str(lines[0]) if lines.size() > 0 else ""
	_dlg_backdrop.visible = true
	hero_ref.ui_locked = true
	hero_ref.set_mouse_look(false)

func _advance_dialogue() -> void:
	_dlg_idx += 1
	if _dlg_idx >= _dlg_lines.size():
		close_dialogue()
	else:
		_dlg_body.text = str(_dlg_lines[_dlg_idx])

func close_dialogue() -> void:
	_dlg_backdrop.visible = false
	if hero_ref != null:
		hero_ref.ui_locked = false
		hero_ref.set_mouse_look(true)

func toggle_teleport_menu() -> void:
	if _tp_backdrop == null or hero_ref == null:
		return
	if _dlg_backdrop.visible:
		close_dialogue()
	_tp_backdrop.visible = not _tp_backdrop.visible
	hero_ref.ui_locked = _tp_backdrop.visible
	hero_ref.set_mouse_look(not _tp_backdrop.visible)

func set_prompt(text: String) -> void:
	if _prompt_panel == null:
		return
	_prompt_panel.visible = not text.is_empty()
	_prompt_lbl.text = text

func update_quest_tracker(count: int, total: int, chapter: String, hint: String) -> void:
	if _quest_title_lbl != null:
		_quest_title_lbl.text = "✦ 记忆回声 %d/%d · %s" % [count, total, chapter]
	if _quest_hint_lbl != null:
		_quest_hint_lbl.text = hint

func update_trial_banner(active: bool, passed: int, total: int, time_left: float, best_sec: float) -> void:
	if _trial_panel == null or _trial_lbl == null:
		return
	_trial_panel.visible = active
	if active:
		var best_txt := (" · 最佳 %.1fs" % best_sec) if best_sec < 900.0 else ""
		_trial_lbl.text = "⏱ 御风竞速 %d/%d · 剩余 %.1fs%s" % [passed, total, time_left, best_txt]

func show_burst_banner(title: String, sub: String, accent: Color) -> void:
	if _burst_panel == null:
		return
	_burst_title_lbl.text = title
	_burst_title_lbl.add_theme_color_override("font_color", accent.lightened(0.28))
	_burst_sub_lbl.text = sub
	_burst_panel.add_theme_stylebox_override("panel", _panel_sb(Color(0.05, 0.10, 0.17, 0.76), Color(accent.r, accent.g, accent.b, 0.85), 12))
	_burst_panel.visible = true
	_burst_panel.modulate.a = 1.0
	_burst_t = 1.65

func _show_toast(msg: String, col: Color = Color(0.95, 0.96, 0.82)) -> void:
	show_toast(msg, col)

func show_toast(msg: String, col: Color = Color(0.95, 0.96, 0.82)) -> void:
	if _toast_lbl == null:
		return
	_toast_lbl.text = msg
	_toast_lbl.add_theme_color_override("font_color", col)
	_toast_lbl.visible = true
	_toast_lbl.modulate.a = 1.0
	_toast_t = 2.6

func _on_hero_switched(idx: int, spec: Dictionary) -> void:
	if _hero_name_lbl != null:
		_hero_name_lbl.text = str(spec["name"])
		_hero_title_lbl.text = str(spec["title"])
	for i in range(_squad_cards.size()):
		var item: Dictionary = _squad_cards[i]
		var b: Button = item["btn"]
		var sp: Dictionary = item["spec"]
		var acc: Color = sp["accent"]
		var sel := (i == idx)
		b.add_theme_stylebox_override("normal", _panel_sb(Color(0.07, 0.14, 0.17, 0.78 if sel else 0.40), Color(acc.r, acc.g, acc.b, 0.88 if sel else 0.30), 9))

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		var code := ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
		if _dlg_backdrop != null and _dlg_backdrop.visible:
			if code == KEY_SPACE or code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_E:
				_advance_dialogue()
				get_viewport().set_input_as_handled()
				return
		if code == KEY_M:
			toggle_teleport_menu()
			get_viewport().set_input_as_handled()
		elif code == KEY_F10 and _debug_tools_btn != null and _debug_drawer != null:
			var show_dbg := not _debug_tools_btn.visible
			_debug_tools_btn.visible = show_dbg
			_debug_drawer.visible = show_dbg
			get_viewport().set_input_as_handled()
		elif code == KEY_H and _hint_lbl != null:
			_hint_expanded = not _hint_expanded
			_hint_lbl.text = (
				"WASD 移动 · Shift 冲刺 · Space 跳跃/展帆 · Q 终结技(空:爬升) · C 俯冲 · X 收帆 · 左键折光斩 · 右键闪避 · 1-4/Tab 切人 · M 航图 · Alt 光标 · H 收起"
				if _hint_expanded else
				"WASD 移动 · V 漫步 · Space 展帆/收帆降落 · Q 终结技(空:爬升) · C 俯冲 · 1-4 切人 · E 交互 · M 航图 · H 说明"
			)
			get_viewport().set_input_as_handled()
		elif code == KEY_ESCAPE and (_dlg_backdrop.visible or _tp_backdrop.visible):
			if _dlg_backdrop.visible:
				close_dialogue()
			if _tp_backdrop.visible:
				toggle_teleport_menu()
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	_hud_text_accum += delta
	if _hud_text_accum >= 0.20:
		_hud_text_accum = 0.0
		if _fps_label != null:
			_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
		if hero_ref != null and _zone_label != null:
			_zone_label.text = IslandMath.get_zone_name(hero_ref.global_position)
		if world_ref != null and _weather_label != null:
			var wm := str(world_ref.get("weather_mode"))
			var tod := float(world_ref.get("time_of_day"))
			var w_cn := "晴空" if wm == "sunny" else ("细雨" if wm == "rain" else "瑞雪")
			_weather_label.text = "%s · %02d:%02d" % [w_cn, int(tod) % 24, int(fposmod(tod, 1.0) * 60.0)]
	if _toast_t > 0.0 and _toast_lbl != null:
		_toast_t = maxf(0.0, _toast_t - delta)
		if _toast_t < 0.5:
			_toast_lbl.modulate.a = _toast_t / 0.5
		if _toast_t <= 0.0:
			_toast_lbl.visible = false
	if _burst_t > 0.0 and _burst_panel != null:
		_burst_t = maxf(0.0, _burst_t - delta)
		if _burst_t < 0.35:
			_burst_panel.modulate.a = _burst_t / 0.35
		if _burst_t <= 0.0:
			_burst_panel.visible = false
	_radar_accum += delta
	if _radar_draw != null and _radar_accum >= 0.066:
		_radar_accum = 0.0
		_radar_draw.queue_redraw()

func _draw_island_radar() -> void:
	var c := _radar_draw.size * 0.5
	var r := minf(c.x, c.y) - 3.0
	_radar_draw.draw_circle(c, r, Color(0.06, 0.18, 0.28, 0.70))
	var scale_k := (r * 0.86) / 285.0
	# Main island + 4 outer archipelago islands silhouette on radar
	_radar_draw.draw_circle(c, 108.0 * scale_k, Color(0.24, 0.44, 0.32, 0.78))
	for isle in IslandMath.SATELLITE_ISLES:
		var ip: Vector2 = isle["pos"]
		var dp := Vector2(ip.x, ip.y) * scale_k
		if dp.length() < r - 5.0:
			_radar_draw.draw_circle(c + dp, maxf(4.5, float(isle["r"]) * scale_k * 0.78), Color(0.28, 0.48, 0.38, 0.78))
	_radar_draw.draw_arc(c, r, 0.0, TAU, 48, Color(0.86, 0.88, 0.78, 0.48), 1.5)

	var landmarks := [
		[IslandMath.ACADEMY_POS, Color(0.36, 0.96, 0.88)],
		[IslandMath.FORGE_POS, Color(1.0, 0.62, 0.30)],
		[IslandMath.PASTURE_POS, Color(0.64, 0.92, 0.44)],
		[IslandMath.TOWN_POS, Color(0.98, 0.84, 0.46)],
		[IslandMath.RUINS_CAPE_POS, Color(0.82, 0.84, 0.94)],
		[IslandMath.JACARANDA_VALE_POS, Color(0.74, 0.66, 0.98)],
	]
	for lm in landmarks:
		var wp: Vector3 = lm[0]
		var dp := Vector2(wp.x, wp.z - 6.0) * scale_k
		if dp.length() < r - 5.0:
			_radar_draw.draw_circle(c + dp, 3.0, lm[1])

	# Uncollected Memory Echo golden beacons on radar (zero per-frame array allocation)
	if world_ref != null:
		var eq = world_ref.get("echo_quests")
		if eq != null and eq.get("echoes") is Array:
			var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.005)
			for e in eq.get("echoes"):
				if bool(e["collected"]):
					continue
				var ep: Vector3 = e["pos"]
				var edp := Vector2(ep.x, ep.z - 6.0) * scale_k
				if edp.length() > r - 6.0:
					edp = edp.normalized() * (r - 6.0)
				_radar_draw.draw_circle(c + edp, 2.5 + pulse * 1.4, Color(1.0, 0.88, 0.42, 0.90))

	if hero_ref != null:
		var hp := Vector2(hero_ref.global_position.x, hero_ref.global_position.z - 6.0) * scale_k
		if hp.length() > r - 6.0:
			hp = hp.normalized() * (r - 6.0)
		_radar_draw.draw_circle(c + hp, 4.0, Color(1.0, 1.0, 1.0))
