extends Control
## Custom-drawn circular analog/digital speedometer with redline arc, RPM needle, gear badge, and km/h readout.

var speed_kmh: int = 0
var rpm_norm: float = 0.14
var gear_text: String = "N"


func update_telemetry(kmh: int, rpm: float, gear: String) -> void:
	speed_kmh = kmh
	rpm_norm = clampf(rpm, 0.0, 1.0)
	gear_text = gear
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.5 - 4.0

	# Sleek dark translucent dial face + chrome ring
	draw_circle(c, r, Color(0.06, 0.07, 0.09, 0.78))
	draw_arc(c, r, 0.0, TAU, 48, Color(0.86, 0.88, 0.92, 0.72), 2.5, true)

	# Start/end angles (225 deg sweep from bottom-left 135° to bottom-right 405°)
	var a_start: float = deg_to_rad(135.0)
	var a_end: float = deg_to_rad(405.0)
	var a_red: float = lerp(a_start, a_end, 0.78)

	# Background track + redline arc
	draw_arc(c, r - 8.0, a_start, a_end, 40, Color(0.28, 0.30, 0.34, 0.75), 5.0, true)
	draw_arc(c, r - 8.0, a_red, a_end, 16, Color(0.92, 0.22, 0.18, 0.95), 5.5, true)

	# Active RPM glow arc
	var a_val: float = lerp(a_start, a_end, rpm_norm)
	var arc_col: Color = Color(0.98, 0.32, 0.16, 0.95) if rpm_norm > 0.78 else Color(0.96, 0.94, 0.90, 0.92)
	draw_arc(c, r - 8.0, a_start, a_val, 32, arc_col, 4.0, true)

	# Tick marks
	for i: int in range(13):
		var f: float = float(i) / 12.0
		var ang: float = lerp(a_start, a_end, f)
		var d: Vector2 = Vector2(cos(ang), sin(ang))
		var inner: float = r - (18.0 if i % 2 == 0 else 14.0)
		var col: Color = Color(0.95, 0.28, 0.22, 0.95) if f >= 0.78 else Color(0.92, 0.94, 0.96, 0.85)
		draw_line(c + d * inner, c + d * (r - 10.5), col, 2.0 if i % 2 == 0 else 1.2, true)

	# Sweeping orange needle
	var n_dir: Vector2 = Vector2(cos(a_val), sin(a_val))
	draw_line(c - n_dir * 6.0, c + n_dir * (r - 16.0), Color(1.0, 0.30, 0.12, 1.0), 3.0, true)
	draw_circle(c, 4.5, Color(0.92, 0.92, 0.94, 1.0))

	var font: Font = ThemeDB.fallback_font
	if font != null:
		# Gear indicator above center
		draw_string(font, Vector2(c.x - 10.0, c.y - 16.0), gear_text, HORIZONTAL_ALIGNMENT_CENTER, 20.0, 15, Color(1.0, 0.84, 0.38, 1.0))
		# Digital speed readout below center
		var spd_str: String = str(speed_kmh)
		draw_string(font, Vector2(c.x - 28.0, c.y + 24.0), spd_str, HORIZONTAL_ALIGNMENT_CENTER, 56.0, 26, Color(1.0, 1.0, 1.0, 1.0))
		draw_string(font, Vector2(c.x - 22.0, c.y + 39.0), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 44.0, 10, Color(0.76, 0.80, 0.84, 0.92))
