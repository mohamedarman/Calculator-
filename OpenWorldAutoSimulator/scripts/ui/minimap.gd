extends Control
## Lightweight 2D circular whole-town minimap drawn with _draw() (zero extra SubViewport GPU cost).
## Reads directly from MarudhamMapData so roads, ponds, temple, bus stand, and town outline stay in sync.

var _player_pos: Vector3 = Vector3.ZERO
var _player_yaw_rad: float = 0.0
var _roads: Array[Dictionary] = []
var _ponds: Array[Dictionary] = []
var _boundary: PackedVector2Array = PackedVector2Array()

const MAP_CENTER: Vector2 = Vector2(0.0, -18.0)
const MAP_SCALE: float = 0.145 # fits ~720x740 m town cleanly inside r=55 px


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roads = MarudhamMapData.get_roads()
	_ponds = MarudhamMapData.get_ponds()
	_boundary = MarudhamMapData.get_boundary_polygon()


func update_player(world_pos: Vector3, yaw_rad: float) -> void:
	_player_pos = world_pos
	_player_yaw_rad = yaw_rad
	queue_redraw()


func _to_map(wx: float, wz: float, center: Vector2, radius: float) -> Vector2:
	var p: Vector2 = Vector2(wx, wz) - MAP_CENTER
	var scaled: Vector2 = p * MAP_SCALE
	return center + scaled.limit_length(radius - 4.0)


func _draw() -> void:
	var r: float = minf(size.x, size.y) * 0.5 - 3.0
	var c: Vector2 = size * 0.5

	# Outer rim & dark green delta background
	draw_circle(c, r + 2.5, Color(0.86, 0.90, 0.88, 0.82))
	draw_circle(c, r, Color(0.11, 0.18, 0.14, 0.86))

	# Town boundary polygon (dashed-style red/white outline)
	var bpts: PackedVector2Array = PackedVector2Array()
	for v: Vector2 in _boundary:
		bpts.append(_to_map(v.x, v.y, c, r))
	if bpts.size() >= 3:
		draw_colored_polygon(bpts, Color(0.20, 0.24, 0.22, 0.82))
		for i: int in range(bpts.size()):
			var a: Vector2 = bpts[i]
			var b: Vector2 = bpts[(i + 1) % bpts.size()]
			draw_line(a, b, Color(0.92, 0.34, 0.30, 0.92) if i % 2 == 0 else Color(0.96, 0.94, 0.92, 0.85), 1.6)

	# All roads from single source of truth
	for rd: Dictionary in _roads:
		var pts: PackedVector2Array = rd["pts"] as PackedVector2Array
		var col: Color = Color(0.76, 0.78, 0.76, 0.94) if bool(rd["is_main"]) else Color(0.54, 0.58, 0.58, 0.82)
		var lw: float = 2.1 if bool(rd["is_main"]) else 1.15
		for i: int in range(pts.size() - 1):
			var p0: Vector2 = _to_map(pts[i].x, pts[i].y, c, r)
			var p1: Vector2 = _to_map(pts[i + 1].x, pts[i + 1].y, c, r)
			draw_line(p0, p1, col, lw)

	# Ponds (blue rectangles)
	for pd: Dictionary in _ponds:
		var rect: Rect2 = pd["rect"] as Rect2
		var tl: Vector2 = _to_map(rect.position.x, rect.position.y, c, r)
		var br: Vector2 = _to_map(rect.end.x, rect.end.y, c, r)
		draw_rect(Rect2(tl, (br - tl).max(Vector2(3.0, 3.0))), Color(0.18, 0.56, 0.78, 0.95))

	# Grand Temple landmark (gold) & Bus Stand (cyan)
	var tr: Rect2 = MarudhamMapData.TEMPLE_RECT
	var t_tl: Vector2 = _to_map(tr.position.x, tr.position.y, c, r)
	var t_br: Vector2 = _to_map(tr.end.x, tr.end.y, c, r)
	draw_rect(Rect2(t_tl, (t_br - t_tl).max(Vector2(4.0, 4.0))), Color(0.92, 0.74, 0.22, 0.95))

	var br_bs: Rect2 = MarudhamMapData.BUS_STAND_RECT
	var b_tl: Vector2 = _to_map(br_bs.position.x, br_bs.position.y, c, r)
	var b_br: Vector2 = _to_map(br_bs.end.x, br_bs.end.y, c, r)
	draw_rect(Rect2(b_tl, (b_br - b_tl).max(Vector2(4.0, 4.0))), Color(0.24, 0.76, 0.88, 0.95))

	# Player directional triangle arrow (facing matches camera/player yaw where -Z is North/up)
	var pp: Vector2 = _to_map(_player_pos.x, _player_pos.z, c, r)
	var fwd: Vector2 = Vector2(-sin(_player_yaw_rad), -cos(_player_yaw_rad))
	var right: Vector2 = Vector2(-fwd.y, fwd.x)
	var arrow: PackedVector2Array = PackedVector2Array([
		pp + fwd * 6.0,
		pp - fwd * 4.0 + right * 4.0,
		pp - fwd * 2.2,
		pp - fwd * 4.0 - right * 4.0,
	])
	draw_colored_polygon(arrow, Color(1.0, 0.92, 0.34, 1.0))
	draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]]), Color(0.1, 0.1, 0.1, 0.9), 1.0)

	# North indicator badge
	var font: Font = ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(c.x - 4.0, c.y - r + 12.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.96, 0.80, 0.95))
