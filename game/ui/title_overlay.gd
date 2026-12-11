class_name TitleOverlay
extends CanvasLayer

## Seamless Live-3D Cinematic Title Screen for 《光蚀之屿 · Luxnoria》
## Floats over a slow live aerial orbit camera of the sunlit Refraction Spire, Waterfall & Harbor.
## Clicking "Start / Continue" smoothly fades the overlay and flies the camera straight behind the hero!

signal start_game_requested()

var _root: Control = null
var _start_btn: Button = null
var is_open: bool = false

func _ready() -> void:
	layer = 30
	_build_ui()

func show_title(has_save: bool) -> void:
	is_open = true
	visible = true
	if _root != null:
		_root.modulate.a = 1.0
	if _start_btn != null:
		_start_btn.text = "✦  继续晴海航行" if has_save else "✦  踏入光蚀之屿"

func dismiss_animated() -> void:
	if not is_open:
		return
	is_open = false
	if _root != null:
		var tw := create_tween()
		tw.tween_property(_root, "modulate:a", 0.0, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func(): visible = false)
	else:
		visible = false

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	# Delicate warm-indigo cinematic vignette framing the live 3D island view (clear center!)
	var top_bar := ColorRect.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 86
	top_bar.color = Color(0.05, 0.10, 0.18, 0.28)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(top_bar)

	var bot_bar := ColorRect.new()
	bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_bar.offset_top = -120
	bot_bar.color = Color(0.04, 0.09, 0.16, 0.36)
	bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bot_bar)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	center.add_child(vb)

	var eng := Label.new()
	eng.text = "L U X N O R I A"
	eng.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eng.add_theme_font_size_override("font_size", 58)
	eng.add_theme_color_override("font_color", Color(0.99, 0.97, 0.91))
	eng.add_theme_color_override("font_outline_color", Color(0.07, 0.13, 0.22, 0.82))
	eng.add_theme_constant_override("outline_size", 10)
	vb.add_child(eng)

	var cn := Label.new()
	cn.text = "光 蚀 之 屿  ·  在 海 雾 吞 没 记 忆 之 前"
	cn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cn.add_theme_font_size_override("font_size", 18)
	cn.add_theme_color_override("font_color", Color(0.97, 0.90, 0.66))
	cn.add_theme_color_override("font_outline_color", Color(0.06, 0.11, 0.19, 0.88))
	cn.add_theme_constant_override("outline_size", 5)
	vb.add_child(cn)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 26)
	vb.add_child(spacer)

	var btn_box := HBoxContainer.new()
	btn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(btn_box)

	_start_btn = Button.new()
	_start_btn.text = "✦  踏入光蚀之屿"
	_start_btn.custom_minimum_size = Vector2(240, 48)
	_start_btn.focus_mode = Control.FOCUS_NONE
	_start_btn.add_theme_font_size_override("font_size", 16)
	_start_btn.add_theme_color_override("font_color", Color(0.99, 0.98, 0.93))
	_start_btn.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.16, 0.25, 0.66), Color(0.96, 0.88, 0.60, 0.72)))
	_start_btn.add_theme_stylebox_override("hover", _sb(Color(0.14, 0.28, 0.40, 0.86), Color(1.0, 0.92, 0.66, 0.95)))
	_start_btn.add_theme_stylebox_override("pressed", _sb(Color(0.20, 0.36, 0.46, 0.92), Color(1.0, 0.94, 0.70, 1.0)))
	_start_btn.pressed.connect(func(): emit_signal("start_game_requested"))
	btn_box.add_child(_start_btn)

	var foot := Label.new()
	foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -42; foot.offset_bottom = -16
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.text = "点击按钮或按 [Space / Enter] 开启旅程  ·  Apple Metal Forward+ 120 FPS"
	foot.add_theme_font_size_override("font_size", 12)
	foot.add_theme_color_override("font_color", Color(0.92, 0.95, 0.97, 0.78))
	foot.add_theme_color_override("font_outline_color", Color(0.05, 0.09, 0.15, 0.85))
	foot.add_theme_constant_override("outline_size", 3)
	_root.add_child(foot)

func _sb(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(24)
	sb.content_margin_left = 20; sb.content_margin_right = 20
	return sb

func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		var code := ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
		if code == KEY_SPACE or code == KEY_ENTER or code == KEY_KP_ENTER:
			emit_signal("start_game_requested")
			get_viewport().set_input_as_handled()
