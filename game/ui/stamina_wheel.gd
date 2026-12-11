class_name StaminaWheel
extends Control

## Authentic Genshin-Style Circular Stamina Wheel beside the Hero (+125px right of screen center)
## Smoothly fades in ONLY when stamina < 100 or is_flying; auto-hides cleanly when full!

var player_ref: Node = null
var _vis_alpha: float = 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(54, 54)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func bind(player: Node) -> void:
	player_ref = player

func _process(delta: float) -> void:
	if player_ref == null or not is_instance_valid(player_ref):
		return
	var flying: bool = bool(player_ref.get("is_flying"))
	var stam: float = float(player_ref.get("stamina"))
	var max_s: float = maxf(1.0, float(player_ref.get("max_stamina")))
	var show_want := flying or (stam < max_s - 0.5)
	var target_a := 1.0 if show_want else 0.0
	_vis_alpha = lerpf(_vis_alpha, target_a, minf(1.0, delta * (9.0 if show_want else 4.5)))
	visible = _vis_alpha > 0.015
	if visible:
		queue_redraw()

func _draw() -> void:
	if player_ref == null or not is_instance_valid(player_ref) or _vis_alpha <= 0.01:
		return
	var stam: float = float(player_ref.get("stamina"))
	var max_s: float = maxf(1.0, float(player_ref.get("max_stamina")))
	var ratio := clampf(stam / max_s, 0.0, 1.0)
	var c := size * 0.5
	var rad := 19.0
	var thick := 5.5

	# Subtle dark translucent ring track
	draw_arc(c, rad, 0.0, TAU, 40, Color(0.05, 0.08, 0.12, 0.62 * _vis_alpha), thick + 2.5, true)
	draw_arc(c, rad, 0.0, TAU, 40, Color(0.95, 0.88, 0.64, 0.22 * _vis_alpha), 1.2, true)

	# Luminous cyan-gold stamina arc (turns warm amber -> crimson when stamina < 25%!)
	var arc_col := Color(0.32, 0.94, 0.82, 0.92 * _vis_alpha)
	if ratio < 0.25:
		var pulse := 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.014)
		arc_col = Color(1.0, 0.34, 0.22, 0.95 * pulse * _vis_alpha)
	elif ratio < 0.50:
		arc_col = Color(0.98, 0.82, 0.32, 0.92 * _vis_alpha)

	var start_ang := -PI * 0.5
	var end_ang := start_ang + TAU * ratio
	if ratio > 0.01:
		draw_arc(c, rad, start_ang, end_ang, maxi(8, int(ratio * 44.0)), arc_col, thick, true)
		# Small luminous head bead
		var tip_pos := c + Vector2(cos(end_ang), sin(end_ang)) * rad
		draw_circle(tip_pos, 3.2, Color(1.0, 0.98, 0.84, 0.95 * _vis_alpha))
