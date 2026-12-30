extends Control
## Modern translucent arc speedometer with segmented RPM LED ticks, glowing sweep,
## tabular digital km/h, gold gear badge, vehicle tag, and integrated health bar arc.

var speed_kmh: int = 0
var rpm_norm: float = 0.14
var gear_text: String = "N"
var vehicle_tag: String = "BIKE"
var health_norm: float = 1.0


func update_telemetry(kmh: int, rpm: float, gear: String, kind_tag: String = "", hp_norm: float = 1.0) -> void:
	var new_rpm: float = clampf(rpm, 0.0, 1.0)
	var new_tag: String = kind_tag.to_upper() if kind_tag != "" else vehicle_tag
	var new_hp: float = clampf(hp_norm, 0.0, 1.0)
	if kmh == speed_kmh and absf(new_rpm - rpm_norm) < 0.008 and gear == gear_text and new_tag == vehicle_tag and absf(new_hp - health_norm) < 0.008:
		return
	speed_kmh = kmh
	rpm_norm = new_rpm
	gear_text = gear
	vehicle_tag = new_tag
	health_norm = new_hp
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.5 - 3.0

	# Smoked obsidian glass backing + crisp hairline rim
	draw_circle(c, r, Color(0.039, 0.055, 0.078, 0.80))
	draw_arc(c, r, 0.0, TAU, 56, Color(1.0, 1.0, 1.0, 0.16), 1.6, true)
	draw_arc(c, r - 2.0, 0.0, TAU, 56, Color(0.957, 0.725, 0.259, 0.22), 1.0, true)

	# 240 deg RPM sweep from 150° to 390°
	var a_start: float = deg_to_rad(150.0)
	var a_end: float = deg_to_rad(390.0)
	var a_val: float = lerpf(a_start, a_end, rpm_norm)
	var a_red: float = lerpf(a_start, a_end, 0.80)

	# Track + subtle redline zone
	draw_arc(c, r - 9.0, a_start, a_end, 44, Color(1.0, 1.0, 1.0, 0.11), 6.0, true)
	draw_arc(c, r - 9.0, a_red, a_end, 16, Color(0.88, 0.29, 0.25, 0.52), 6.0, true)

	# Active glowing RPM arc (teal -> gold -> red)
	var arc_col: Color = Color(0.88, 0.29, 0.25, 0.98) if rpm_norm > 0.80 else (Color(0.957, 0.725, 0.259, 0.98) if rpm_norm > 0.56 else Color(0.184, 0.831, 0.784, 0.96))
	draw_arc(c, r - 9.0, a_start, a_val, 36, Color(arc_col.r, arc_col.g, arc_col.b, 0.26), 10.5, true)
	draw_arc(c, r - 9.0, a_start, a_val, 36, arc_col, 4.8, true)

	# Segmented crisp tick marks
	for i: int in range(13):
		var f: float = float(i) / 12.0
		var ang: float = lerpf(a_start, a_end, f)
		var d: Vector2 = Vector2(cos(ang), sin(ang))
		var inner: float = r - (18.5 if i % 3 == 0 else 15.0)
		var lit: bool = f <= rpm_norm + 0.01
		var col: Color = Color(0.88, 0.29, 0.25, 0.95) if f >= 0.80 else (Color(0.96, 0.97, 0.98, 0.90) if lit else Color(1.0, 1.0, 1.0, 0.24))
		draw_line(c + d * inner, c + d * (r - 12.0), col, 2.0 if i % 3 == 0 else 1.2, true)

	# Bottom integrated vehicle health arc (between 62° and 118°)
	var h_start: float = deg_to_rad(118.0)
	var h_end: float = deg_to_rad(62.0)
	draw_arc(c, r - 9.0, h_end, h_start, 18, Color(1.0, 1.0, 1.0, 0.14), 3.6, true)
	var h_col: Color = Color(0.204, 0.780, 0.431, 0.95) if health_norm > 0.55 else (Color(0.957, 0.725, 0.259, 0.95) if health_norm > 0.28 else Color(0.878, 0.290, 0.247, 0.98))
	draw_arc(c, r - 9.0, h_start - (h_start - h_end) * health_norm, h_start, 18, h_col, 3.6, true)

	var font: Font = ThemeDB.fallback_font
	if font != null:
		# Gold circular gear badge above digital speed
		var gc: Vector2 = Vector2(c.x, c.y - 25.0)
		draw_circle(gc, 11.0, Color(0.957, 0.725, 0.259, 0.18))
		draw_arc(gc, 11.0, 0.0, TAU, 24, Color(0.957, 0.725, 0.259, 0.85), 1.4, true)
		draw_string(font, Vector2(c.x - 12.0, c.y - 20.0), gear_text, HORIZONTAL_ALIGNMENT_CENTER, 24.0, 13, Color(0.957, 0.725, 0.259, 1.0))

		# Bold digital speed readout
		draw_string(font, Vector2(c.x - 36.0, c.y + 12.0), str(speed_kmh), HORIZONTAL_ALIGNMENT_CENTER, 72.0, 34, Color(0.96, 0.97, 0.99, 1.0))
		draw_string(font, Vector2(c.x - 28.0, c.y + 25.0), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 56.0, 10, Color(0.62, 0.68, 0.74, 0.95))
		draw_string(font, Vector2(c.x - 32.0, c.y + 39.0), vehicle_tag, HORIZONTAL_ALIGNMENT_CENTER, 64.0, 9, Color(0.184, 0.831, 0.784, 0.92))
