class_name MarudhamMapData
extends RefCounted
## Single source of truth for the whole fictional town "Marudham" (inspired by Kattumannarkoil).
## Coordinates in meters: -Z = North, +Z = South, -X = West, +X = East.
## Used identically by the 3D world builder, collision builder, house exclusion check, and 2D minimap.

const WORLD_HALF_X: float = 340.0
const WORLD_HALF_Z: float = 380.0

const SPAWN_POS: Vector3 = Vector3(6.6, 0.12, -16.0)
const SPAWN_YAW_DEG: float = 98.0

# Hero street zone kept clear of batched houses (already has detailed textured models)
const HERO_ZONE: Rect2 = Rect2(-118.0, -56.0, 178.0, 106.0)

# Grand Temple complex (west of main road, facing east through carved arch)
const TEMPLE_RECT: Rect2 = Rect2(-112.0, -44.0, 64.0, 60.0)
const BUS_STAND_RECT: Rect2 = Rect2(6.0, -18.0, 26.0, 44.0)

# Landmark positions (used for fast-travel pills in MAP overview & minimap icons)
const LANDMARKS: Array[Dictionary] = [
	{"name": "Bus Stand", "pos": Vector3(6.6, 0.12, -16.0), "yaw": 98.0},
	{"name": "Gun Shop", "pos": Vector3(8.5, 0.12, -28.0), "yaw": -90.0},
	{"name": "Food Shop", "pos": Vector3(8.5, 0.12, 32.0), "yaw": -90.0},
	{"name": "General Store", "pos": Vector3(-8.0, 0.12, 15.0), "yaw": 90.0},
	{"name": "Temple", "pos": Vector3(-34.0, 0.12, -14.0), "yaw": 90.0},
	{"name": "Main Pond", "pos": Vector3(8.0, 0.08, 96.0), "yaw": -90.0},
	{"name": "Vellaiyur NW", "pos": Vector3(-128.0, 0.08, -188.0), "yaw": 90.0},
	{"name": "Kizhakkur NE", "pos": Vector3(142.0, 0.08, -188.0), "yaw": -90.0},
	{"name": "Kurunji SW", "pos": Vector3(-175.0, 0.08, 135.0), "yaw": -145.0},
	{"name": "Marudham Lodge", "pos": Vector3(134.0, 0.08, 18.0), "yaw": -90.0},
	{"name": "Petrol Bunk", "pos": Vector3(4.0, 0.08, -88.0), "yaw": -90.0},
	{"name": "Hospital", "pos": Vector3(-5.0, 0.08, -152.0), "yaw": 90.0},
	{"name": "Police Station", "pos": Vector3(105.0, 0.08, 48.0), "yaw": 0.0},
	{"name": "School", "pos": Vector3(105.0, 0.08, -124.0), "yaw": 0.0},
	{"name": "Garage", "pos": Vector3(105.0, 0.08, 62.0), "yaw": 180.0},
]

# Shared exclusion rects for all 7 custom civic & commercial landmarks
const CIVIC_LANDMARK_RECTS: Array[Rect2] = [
	Rect2(144.0, 0.0, 36.0, 38.0),    # MarudhamLodge
	Rect2(-168.0, -348.0, 46.0, 42.0),# DeltaDiner
	Rect2(6.0, -106.0, 36.0, 36.0),   # PetrolBunk
	Rect2(-50.0, -172.0, 44.0, 42.0), # Hospital
	Rect2(86.0, 10.0, 38.0, 36.0),    # PoliceStation
	Rect2(78.0, -178.0, 54.0, 50.0),  # School
	Rect2(86.0, 66.0, 38.0, 34.0),    # Garage
]


static func is_inside_civic_landmark(p: Vector2, pad: float = 0.0) -> bool:
	for r: Rect2 in CIVIC_LANDMARK_RECTS:
		if r.grow(pad).has_point(p):
			return true
	return false

# Three ponds/tanks matching the uploaded whole-map silhouette
static func get_ponds() -> Array[Dictionary]:
	return [
		{
			"name": "Pond1Main",
			"rect": Rect2(12.0, 72.0, 48.0, 46.0), # East-south of main crossroad & bus stand
			"style": "tank",
		},
		{
			"name": "Pond2Lower",
			"rect": Rect2(-72.0, 118.0, 46.0, 38.0), # SW lower pond surrounded by trees
			"style": "natural",
		},
		{
			"name": "Pond3NorthEast",
			"rect": Rect2(118.0, -264.0, 48.0, 40.0), # NE boundary corner pond
			"style": "natural",
		},
	]


# Town perimeter outline (dashed red/white line on minimap, inspired by uploaded map)
static func get_boundary_polygon() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-155.0, -280.0),
		Vector2(-45.0, -298.0),
		Vector2(90.0, -294.0),
		Vector2(195.0, -275.0),
		Vector2(246.0, -195.0),
		Vector2(248.0, -40.0),
		Vector2(236.0, 130.0),
		Vector2(192.0, 244.0),
		Vector2(45.0, 266.0),
		Vector2(-115.0, 250.0),
		Vector2(-232.0, 206.0),
		Vector2(-282.0, 62.0),
		Vector2(-262.0, -110.0),
		Vector2(-225.0, -205.0),
	])


# Single-source road polylines: {width: float, pts: PackedVector2Array, is_main: bool}
# Vector2(x, z)
static func get_roads() -> Array[Dictionary]:
	return [
		# Central N-S Arterial Highway
		{"width": 10.0, "is_main": true, "pts": PackedVector2Array([Vector2(0.0, -520.0), Vector2(0.0, 520.0)])},
		# Northern curved highway (Chidambaram-inspired E-W north bypass)
		{"width": 8.6, "is_main": true, "pts": PackedVector2Array([
			Vector2(-420.0, -268.0), Vector2(-210.0, -278.0), Vector2(-45.0, -292.0),
			Vector2(65.0, -292.0), Vector2(180.0, -280.0), Vector2(420.0, -262.0),
		])},
		# Main E-W Temple/Bus Stand crossroad (passes cleanly south of Bus Stand & north of Pond 1)
		{"width": 8.6, "is_main": true, "pts": PackedVector2Array([Vector2(-440.0, 56.0), Vector2(440.0, 56.0)])},
		# Temple lane connecting main road centerline (x=0) straight into Gopuram gateway (x=-48)
		{"width": 7.6, "is_main": false, "pts": PackedVector2Array([Vector2(0.0, -14.0), Vector2(-48.0, -14.0)])},
		# Central cross E-W road (north end of hero street) — connected cleanly between outer avenues
		{"width": 7.0, "is_main": false, "pts": PackedVector2Array([Vector2(-204.0, -58.0), Vector2(218.0, -58.0)])},
		# Mid-north & north-central residential grid E-W roads — connected cleanly between outer avenues
		{"width": 6.4, "is_main": false, "pts": PackedVector2Array([Vector2(-204.0, -118.0), Vector2(218.0, -118.0)])},
		{"width": 6.4, "is_main": false, "pts": PackedVector2Array([Vector2(-204.0, -188.0), Vector2(218.0, -188.0)])},
		# Lower east E-W street (south of Pond 1) — connected between x=0 and x=218
		{"width": 6.6, "is_main": false, "pts": PackedVector2Array([Vector2(0.0, 134.0), Vector2(218.0, 134.0)])},
		# South perimeter E-W road — connected cleanly from x=-86 across x=0, 68 to x=142
		{"width": 6.4, "is_main": false, "pts": PackedVector2Array([Vector2(-86.0, 240.0), Vector2(142.0, 240.0)])},
		# West N-S district streets (Vellaiyur)
		{"width": 6.4, "is_main": false, "pts": PackedVector2Array([Vector2(-128.0, -286.0), Vector2(-128.0, 56.0)])},
		{"width": 6.4, "is_main": false, "pts": PackedVector2Array([Vector2(-204.0, -278.0), Vector2(-204.0, 56.0)])},
		# East N-S avenues (Bus stand east, Kizhakkur, Marudham Lodge)
		{"width": 6.8, "is_main": false, "pts": PackedVector2Array([Vector2(68.0, -290.0), Vector2(68.0, 500.0)])},
		{"width": 6.6, "is_main": false, "pts": PackedVector2Array([Vector2(142.0, -214.0), Vector2(142.0, 240.0)])},
		{"width": 6.4, "is_main": false, "pts": PackedVector2Array([Vector2(218.0, -188.0), Vector2(218.0, 134.0)])},
		# SW Kurunji curving approach road & south loop
		{"width": 7.6, "is_main": true, "pts": PackedVector2Array([
			Vector2(-320.0, 340.0), Vector2(-232.0, 208.0), Vector2(-175.0, 134.0), Vector2(-128.0, 56.0),
		])},
		{"width": 6.8, "is_main": false, "pts": PackedVector2Array([
			Vector2(-232.0, 208.0), Vector2(-122.0, 248.0), Vector2(0.0, 258.0),
		])},
		# Inner link west of Pond 2 back to SW south loop (exact junction at z=251)
		{"width": 5.8, "is_main": false, "pts": PackedVector2Array([Vector2(-86.0, 56.0), Vector2(-86.0, 251.0)])},
		# NE curved loop routed cleanly OUTSIDE Pond 3 embankment (rect x=[118..166], z=[-264..-224])
		{"width": 6.0, "is_main": false, "pts": PackedVector2Array([
			Vector2(142.0, -214.0), Vector2(174.0, -214.0), Vector2(188.0, -238.0), Vector2(212.0, -278.0),
		])},
	]


static func get_district_name(pos: Vector3) -> String:
	var p2: Vector2 = Vector2(pos.x, pos.z)
	if TEMPLE_RECT.grow(10.0).has_point(p2):
		return "Temple Precinct"
	if Rect2(-18.0, -52.0, 54.0, 102.0).has_point(p2):
		return "Marudham Central"
	if Rect2(-10.0, 62.0, 88.0, 118.0).has_point(p2):
		return "South Tanks"
	if Rect2(-88.0, 106.0, 86.0, 72.0).has_point(p2):
		return "Lower Pond"
	if p2.x < -115.0 and p2.y > 60.0:
		return "Kurunji Road"
	if p2.x < -15.0 and p2.y < -52.0 and p2.y > -300.0:
		return "Vellaiyur"
	if p2.x > 15.0 and p2.y < -52.0 and p2.y > -300.0:
		return "Kizhakkur"
	if p2.x > 64.0 and p2.y >= -52.0 and p2.y < 250.0:
		return "East Avenue"
	if p2.y < -290.0:
		return "North Highway"
	return "Delta Paddy Fields"


# Distance from point p to segment a-b (2D)
const WATER_SURFACE_Y: float = 0.14
const POND_FLOOR_Y: float = -1.6

static func get_pond_at(p: Vector2) -> Dictionary:
	for pd: Dictionary in get_ponds():
		var r: Rect2 = pd["rect"] as Rect2
		if r.has_point(p):
			return pd
	return {}


static func is_point_in_pond(p: Vector2) -> bool:
	return not get_pond_at(p).is_empty()


static func dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq < 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func is_near_road(p: Vector2, margin: float, roads: Array[Dictionary]) -> bool:
	for rd: Dictionary in roads:
		var hw: float = float(rd["width"]) * 0.5 + margin
		var pts: PackedVector2Array = rd["pts"] as PackedVector2Array
		for i: int in range(pts.size() - 1):
			if dist_to_segment(p, pts[i], pts[i + 1]) < hw:
				return true
	return false
