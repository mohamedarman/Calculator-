extends Control
## Modern circular radar minimap drawn with _draw() (zero extra SubViewport GPU cost).
## Shows town roads, ponds, Temple & Bus Stand landmarks, active checkpoint beacon,
## live nearby traffic blips, player heading cone/chevron, and obsidian-gold bezel.

signal map_tapped()

var _player_pos: Vector3 = Vector3.ZERO
var _player_yaw_rad: float = 0.0
var _roads: Array[Dictionary] = []
var _ponds: Array[Dictionary] = []
var _boundary: PackedVector2Array = PackedVector2Array()
var _target_pos: Vector3 = Vector3.ZERO
var _has_target: bool = false
var _traffic_positions: Array[Vector3] = []

const MAP_CENTER: Vector2 = Vector2(0.0, -18.0)
const MAP_SCALE: float = 0.145


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_roads = MarudhamMapData.get_roads()
	_ponds = MarudhamMapData.get_ponds()
	_boundary = MarudhamMapData.get_boundary_polygon()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			map_tapped.emit()
			accept_event()


var _last_draw_pos: Vector3 = Vector3(99999.0, 0.0, 99999.0)
var _last_draw_yaw: float = 99999.0
var _last_draw_msec: int = 0


func update_player(world_pos: Vector3, yaw_rad: float) -> void:
	_player_pos = world_pos
	_player_yaw_rad = yaw_rad
	var now: int = Time.get_ticks_msec()
	var moved: bool = world_pos.distance_squared_to(_last_draw_pos) > 0.12
	var turned: bool = absf(yaw_rad - _last_draw_yaw) > 0.03
	if moved or turned or (now - _last_draw_msec) >= 140:
		_last_draw_pos = world_pos
		_last_draw_yaw = yaw_rad
		_last_draw_msec = now
		queue_redraw()


func update_overlay(has_target: bool, target_pos: Vector3, traffic_pos: Array[Vector3]) -> void:
	_has_target = has_target
	_target_pos = target_pos
	_traffic_positions = traffic_pos
	queue_redraw()


func _to_map(wx: float, wz: float, center: Vector2, radius: float) -> Vector2:
	var p: Vector2 = Vector2(wx, wz) - MAP_CENTER
	var scaled: Vector2 = p * MAP_SCALE
	return center + scaled.limit_length(radius - 5.0)


func _draw() -> void:
	var r: float = minf(size.x, size.y) * 0.5 - 3.0
	var c: Vector2 = size * 0.5

	# Obsidian outer bezel + deep slate radar field
	draw_circle(c, r + 2.5, Color(0.039, 0.055, 0.078, 0.90))
	draw_circle(c, r, Color(0.067, 0.098, 0.133, 0.92))

	# Subtle radar range rings
	draw_arc(c, r * 0.36, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.06), 1.0, true)
	draw_arc(c, r * 0.68, 0.0, TAU, 44, Color(1.0, 1.0, 1.0, 0.06), 1.0, true)

	# Town boundary polygon
	var bpts: PackedVector2Array = PackedVector2Array()
	for v: Vector2 in _boundary:
		bpts.append(_to_map(v.x, v.y, c, r))
	if bpts.size() >= 3:
		draw_colored_polygon(bpts, Color(0.11, 0.15, 0.18, 0.90))
		for i: int in range(bpts.size()):
			draw_line(bpts[i], bpts[(i + 1) % bpts.size()], Color(0.957, 0.725, 0.259, 0.42), 1.2, true)

	# Roads hierarchy
	for rd: Dictionary in _roads:
		var pts: PackedVector2Array = rd["pts"] as PackedVector2Array
		var is_main: bool = bool(rd["is_main"])
		var col: Color = Color(0.58, 0.66, 0.74, 0.96) if is_main else Color(0.28, 0.35, 0.43, 0.85)
		var lw: float = 2.4 if is_main else 1.25
		for i: int in range(pts.size() - 1):
			draw_line(_to_map(pts[i].x, pts[i].y, c, r), _to_map(pts[i + 1].x, pts[i + 1].y, c, r), col, lw, true)

	# Ponds (rich teal-blue water)
	for pd: Dictionary in _ponds:
		var rect: Rect2 = pd["rect"] as Rect2
		var tl: Vector2 = _to_map(rect.position.x, rect.position.y, c, r)
		var br: Vector2 = _to_map(rect.end.x, rect.end.y, c, r)
		draw_rect(Rect2(tl, (br - tl).max(Vector2(3.5, 3.5))), Color(0.14, 0.50, 0.72, 0.94))

	# Landmarks: Grand Temple (gold) & Bus Stand (teal)
	var tr: Rect2 = MarudhamMapData.TEMPLE_RECT
	var t_tl: Vector2 = _to_map(tr.position.x, tr.position.y, c, r)
	var t_br: Vector2 = _to_map(tr.end.x, tr.end.y, c, r)
	draw_rect(Rect2(t_tl, (t_br - t_tl).max(Vector2(4.5, 4.5))), Color(0.957, 0.725, 0.259, 0.95))

	var br_bs: Rect2 = MarudhamMapData.BUS_STAND_RECT
	var b_tl: Vector2 = _to_map(br_bs.position.x, br_bs.position.y, c, r)
	var b_br: Vector2 = _to_map(br_bs.end.x, br_bs.end.y, c, r)
	draw_rect(Rect2(b_tl, (b_br - b_tl).max(Vector2(4.5, 4.5))), Color(0.184, 0.831, 0.784, 0.95))

	# Live nearby traffic blips
	for tp: Vector3 in _traffic_positions:
		var mp: Vector2 = _to_map(tp.x, tp.z, c, r)
		draw_circle(mp, 2.0, Color(0.86, 0.90, 0.95, 0.65))

	# Active tour checkpoint beacon marker (pulsing gold ring)
	if _has_target:
		var gp: Vector2 = _to_map(_target_pos.x, _target_pos.z, c, r)
		var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
		draw_arc(gp, 4.5 + pulse * 3.0, 0.0, TAU, 20, Color(0.957, 0.725, 0.259, 0.85 - pulse * 0.4), 1.8, true)
		draw_circle(gp, 3.2, Color(1.0, 0.85, 0.28, 1.0))

	# Player view cone + crisp chevron arrow
	var pp: Vector2 = _to_map(_player_pos.x, _player_pos.z, c, r)
	var fwd: Vector2 = Vector2(-sin(_player_yaw_rad), -cos(_player_yaw_rad))
	var right: Vector2 = Vector2(-fwd.y, fwd.x)
	var cone: PackedVector2Array = PackedVector2Array([
		pp,
		pp + fwd * 14.0 + right * 7.0,
		pp + fwd * 14.0 - right * 7.0,
	])
	draw_colored_polygon(cone, Color(0.957, 0.725, 0.259, 0.20))

	var arrow: PackedVector2Array = PackedVector2Array([
		pp + fwd * 6.5,
		pp - fwd * 4.2 + right * 4.2,
		pp - fwd * 2.0,
		pp - fwd * 4.2 - right * 4.2,
	])
	draw_colored_polygon(arrow, Color(1.0, 0.94, 0.48, 1.0))
	draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]]), Color(0.05, 0.07, 0.09, 0.95), 1.1, true)

	# Outer crisp bezel + North badge
	draw_arc(c, r, 0.0, TAU, 56, Color(0.957, 0.725, 0.259, 0.62), 2.0, true)
	draw_arc(c, r + 2.5, 0.0, TAU, 56, Color(1.0, 1.0, 1.0, 0.16), 1.2, true)
	var nc: Vector2 = Vector2(c.x, c.y - r + 1.0)
	draw_circle(nc, 7.5, Color(0.04, 0.06, 0.09, 0.95))
	draw_arc(nc, 7.5, 0.0, TAU, 16, Color(0.957, 0.725, 0.259, 0.85), 1.2, true)
	var font: Font = ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(nc.x - 4.0, nc.y + 4.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.957, 0.725, 0.259, 1.0))
