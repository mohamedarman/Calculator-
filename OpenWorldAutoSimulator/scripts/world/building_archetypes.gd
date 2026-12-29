class_name BuildingArchetypes
extends RefCounted
## Generates 7 distinct South Indian / Tamil Nadu multi-surface ArrayMesh building archetypes
## (each with LOD0 detailed geometry and LOD1 crisp silhouette) for ultra-fast MultiMesh batching
## on Android Adreno 710 GPUs.
##
## Surfaces (shared PBR materials; ONLY Surface 0 multiplies MultiMesh instance_color!):
##   0: Main wall plaster (per-instance varied TN paint palette)
##   1: Trim / pillars / cornices / sunshades / compound wall caps (off-white limestone)
##   2: Mangalore terracotta tile roof (textured w/ normal map)
##   3: Teak wood doors, shutters & timber posts
##   4: Tinted reflective window glass, metal gates & balcony railings
##   5: Dark granite plinth, concrete steps, terrace slab & water tank

const SURF_WALL: int = 0
const SURF_TRIM: int = 1
const SURF_TILE: int = 2
const SURF_WOOD: int = 3
const SURF_GLASS: int = 4
const SURF_STONE: int = 5
const SURF_COUNT: int = 6

const NAMES: Array[String] = [
	"tn_traditional",
	"modern_2f",
	"village_tile",
	"three_floor_stairs",
	"apartment_block",
	"luxury_villa",
	"shop_row",
]

# Approximate base footprint (x width, z depth) and height for exact collision boxes
const FOOTPRINTS: Dictionary = {
	"tn_traditional": Vector3(9.6, 5.4, 9.8),
	"modern_2f": Vector3(10.0, 7.6, 9.6),
	"village_tile": Vector3(8.4, 4.7, 8.2),
	"three_floor_stairs": Vector3(10.2, 10.8, 9.4),
	"apartment_block": Vector3(13.2, 13.6, 10.4),
	"luxury_villa": Vector3(12.8, 8.2, 11.4),
	"shop_row": Vector3(12.4, 7.5, 9.0),
}


static func build_all(mats: Array[Material]) -> Dictionary:
	var out: Dictionary = {}
	for nm: String in NAMES:
		out[nm] = {
			"lod0": _build_archetype(nm, mats, false),
			"lod1": _build_archetype(nm, mats, true),
		}
	return out


static func _build_archetype(nm: String, mats: Array[Material], lod1: bool) -> ArrayMesh:
	var sts: Array[SurfaceTool] = []
	for i: int in range(SURF_COUNT):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts.append(st)

	match nm:
		"tn_traditional":
			_gen_tn_traditional(sts, lod1)
		"modern_2f":
			_gen_modern_2f(sts, lod1)
		"village_tile":
			_gen_village_tile(sts, lod1)
		"three_floor_stairs":
			_gen_three_floor_stairs(sts, lod1)
		"apartment_block":
			_gen_apartment_block(sts, lod1)
		"luxury_villa":
			_gen_luxury_villa(sts, lod1)
		"shop_row":
			_gen_shop_row(sts, lod1)

	var mesh: ArrayMesh = ArrayMesh.new()
	for i: int in range(SURF_COUNT):
		var tmp: ArrayMesh = sts[i].commit()
		if tmp != null and tmp.get_surface_count() > 0:
			var arr: Array = tmp.surface_get_arrays(0)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(mesh.get_surface_count() - 1, mats[i])
	return mesh


# ---------------------------------------------------------------------------
# 1. TRADITIONAL TAMIL NADU HOUSE (thinnai veranda, pillars, tile roof, gate)
# ---------------------------------------------------------------------------
static func _gen_tn_traditional(sts: Array[SurfaceTool], lod1: bool) -> void:
	# Plinth + main hall
	_box(sts[SURF_STONE], Vector3(0.0, 0.24, -0.6), Vector3(9.0, 0.48, 6.2))
	_box(sts[SURF_WALL], Vector3(0.0, 2.28, -0.9), Vector3(8.6, 3.6, 5.4))
	_gable_roof(sts[SURF_TILE], Vector3(0.0, 4.08, -0.9), Vector3(9.8, 1.65, 6.8), 0.16)
	_box(sts[SURF_TRIM], Vector3(0.0, 4.05, -0.9), Vector3(9.0, 0.18, 5.8))

	# Front raised thinnai veranda + sloped tile porch
	_box(sts[SURF_STONE], Vector3(0.0, 0.22, 2.7), Vector3(8.8, 0.44, 1.9))
	_box(sts[SURF_TRIM], Vector3(0.0, 3.32, 2.75), Vector3(9.0, 0.18, 2.0))
	_shed_roof(sts[SURF_TILE], Vector3(0.0, 3.45, 2.85), Vector3(9.4, 0.68, 2.3), true)
	# Entry steps
	_box(sts[SURF_STONE], Vector3(0.0, 0.11, 3.82), Vector3(2.2, 0.22, 0.55))

	if lod1:
		return

	# Veranda pillars w/ base plinth & capital
	for px: float in [-3.9, -1.45, 1.45, 3.9]:
		_box(sts[SURF_STONE], Vector3(px, 0.58, 3.35), Vector3(0.42, 0.28, 0.42))
		_box(sts[SURF_TRIM], Vector3(px, 1.92, 3.35), Vector3(0.24, 2.52, 0.24))
		_box(sts[SURF_STONE], Vector3(px, 3.16, 3.35), Vector3(0.40, 0.20, 0.40))
	# Thinnai low benches on left & right of porch
	_box(sts[SURF_TRIM], Vector3(-2.7, 0.64, 2.35), Vector3(2.1, 0.40, 0.85))
	_box(sts[SURF_TRIM], Vector3(2.7, 0.64, 2.35), Vector3(2.1, 0.40, 0.85))

	# Front recessed teak door + frame + decorative lintel
	_door(sts, Vector3(0.0, 0.48, 1.82), 1.38, 2.32, 0.0)
	# Front shuttered windows w/ chajja sunshades
	for wx: float in [-2.65, 2.65]:
		_window(sts, Vector3(wx, 2.08, 1.82), 1.28, 1.24, 0.0, true)
	# Side & rear windows
	for sx: float in [-4.32, 4.32]:
		_window(sts, Vector3(sx, 2.08, -0.9), 1.22, 1.18, 90.0 if sx > 0.0 else -90.0, true)
	_window(sts, Vector3(-2.1, 2.08, -3.62), 1.24, 1.16, 180.0, true)
	_window(sts, Vector3(2.1, 2.08, -3.62), 1.24, 1.16, 180.0, true)

	# Compound wall w/ gate piers & metal gate
	_compound_wall(sts, 9.6, 9.4, 0.0, 1.45, 2.2, true)


# ---------------------------------------------------------------------------
# 2. MODERN INDIAN 2-FLOOR HOUSE (balcony, glass, carport pillar, water tank)
# ---------------------------------------------------------------------------
static func _gen_modern_2f(sts: Array[SurfaceTool], lod1: bool) -> void:
	_box(sts[SURF_STONE], Vector3(0.0, 0.18, -0.4), Vector3(9.4, 0.36, 7.6))
	# Ground floor body + upper floor body stepped back slightly for balcony
	_box(sts[SURF_WALL], Vector3(0.0, 1.96, -0.4), Vector3(9.0, 3.2, 6.8))
	_box(sts[SURF_TRIM], Vector3(0.0, 3.68, -0.05), Vector3(9.6, 0.28, 7.9))
	_box(sts[SURF_WALL], Vector3(0.0, 5.36, -0.85), Vector3(8.8, 3.1, 5.6))
	# Accent vertical fin on left side
	_box(sts[SURF_TRIM], Vector3(-3.3, 3.8, -0.15), Vector3(2.6, 6.88, 7.4))
	# Flat terrace slab & parapet
	_box(sts[SURF_STONE], Vector3(0.0, 7.02, -0.65), Vector3(9.4, 0.28, 6.5))
	_parapet(sts[SURF_TRIM], Vector3(0.0, 7.16, -0.65), 9.2, 6.3, 0.82)

	if lod1:
		return

	# Upper front cantilevered balcony railing + slab accent
	_balcony_front(sts, Vector3(1.1, 3.82, 3.35), 6.2, 1.45)
	# Carport front canopy pillar on right
	_box(sts[SURF_STONE], Vector3(4.15, 0.36, 3.1), Vector3(0.46, 0.36, 0.46))
	_box(sts[SURF_TRIM], Vector3(4.15, 1.98, 3.1), Vector3(0.30, 3.18, 0.30))

	# Front doors & upper balcony sliding glass door
	_door(sts, Vector3(1.1, 0.36, 3.02), 1.42, 2.38, 0.0)
	_glass_door(sts, Vector3(1.1, 3.82, 1.97), 1.85, 2.28, 0.0)

	# Windows on front, accent fin, sides & rear
	_window(sts, Vector3(3.15, 1.98, 3.02), 1.38, 1.32, 0.0, false)
	_window(sts, Vector3(-0.95, 1.98, 3.02), 1.28, 1.28, 0.0, false)
	_window(sts, Vector3(3.15, 5.28, 1.97), 1.38, 1.32, 0.0, false)
	_window(sts, Vector3(-3.3, 5.28, 3.57), 1.42, 1.48, 0.0, false)
	_window(sts, Vector3(-3.3, 1.98, 3.57), 1.15, 1.32, 0.0, false)
	for sx: float in [-4.52, 4.52]:
		_window(sts, Vector3(sx, 1.98, -0.8), 1.35, 1.25, 90.0 if sx > 0.0 else -90.0, false)
		_window(sts, Vector3(sx, 5.28, -0.8), 1.35, 1.25, 90.0 if sx > 0.0 else -90.0, false)
	_window(sts, Vector3(0.8, 1.98, -3.82), 1.45, 1.25, 180.0, false)
	_window(sts, Vector3(0.8, 5.28, -3.67), 1.45, 1.25, 180.0, false)

	# Rooftop stair headroom + overhead water tank
	_box(sts[SURF_WALL], Vector3(-2.6, 8.05, -2.0), Vector3(2.4, 2.0, 2.6))
	_box(sts[SURF_TRIM], Vector3(-2.6, 9.12, -2.0), Vector3(2.65, 0.18, 2.85))
	_water_tank(sts[SURF_STONE], Vector3(2.6, 7.16, -2.2), 0.56, 1.15)
	_box(sts[SURF_STONE], Vector3(0.0, 0.10, 3.92), Vector3(2.2, 0.20, 0.65))
	# Compound wall & sliding gate
	_compound_wall(sts, 10.0, 9.4, 0.0, 1.55, 2.6, true)


# ---------------------------------------------------------------------------
# 3. SMALL VILLAGE HOUSE (compact tiled roof, timber posts, lean-to shed)
# ---------------------------------------------------------------------------
static func _gen_village_tile(sts: Array[SurfaceTool], lod1: bool) -> void:
	_box(sts[SURF_STONE], Vector3(0.0, 0.18, -0.2), Vector3(7.4, 0.36, 5.6))
	_box(sts[SURF_WALL], Vector3(0.0, 1.76, -0.45), Vector3(7.0, 2.8, 4.6))
	_gable_roof(sts[SURF_TILE], Vector3(0.0, 3.16, -0.45), Vector3(8.2, 1.48, 6.0), 0.14)
	# Rear lean-to utility shed
	_box(sts[SURF_WALL], Vector3(-1.4, 1.28, -3.35), Vector3(3.6, 2.2, 1.6))
	_shed_roof(sts[SURF_TILE], Vector3(-1.4, 2.48, -3.45), Vector3(4.0, 0.45, 2.0), false)
	# Front low sit-out porch
	_box(sts[SURF_STONE], Vector3(0.0, 0.15, 2.28), Vector3(6.6, 0.30, 1.35))
	_shed_roof(sts[SURF_TILE], Vector3(0.0, 2.58, 2.38), Vector3(7.4, 0.52, 1.65), true)

	if lod1:
		return

	# Timber porch posts
	for px: float in [-2.95, -0.95, 0.95, 2.95]:
		_box(sts[SURF_WOOD], Vector3(px, 1.42, 2.75), Vector3(0.16, 2.24, 0.16))
	_door(sts, Vector3(0.0, 0.36, 1.87), 1.16, 2.02, 0.0)
	for wx: float in [-2.05, 2.05]:
		_window(sts, Vector3(wx, 1.75, 1.87), 1.02, 0.96, 0.0, true)
	for sx: float in [-3.52, 3.52]:
		_window(sts, Vector3(sx, 1.75, -0.45), 0.98, 0.92, 90.0 if sx > 0.0 else -90.0, true)
	# Low white-washed courtyard rim
	_compound_wall(sts, 8.2, 7.9, -0.2, 0.92, 2.0, false)


# ---------------------------------------------------------------------------
# 4. 3-FLOOR HOUSE WITH EXTERIOR STAIRCASE & STACKED BALCONIES
# ---------------------------------------------------------------------------
static func _gen_three_floor_stairs(sts: Array[SurfaceTool], lod1: bool) -> void:
	_box(sts[SURF_STONE], Vector3(-0.4, 0.20, -0.4), Vector3(8.6, 0.40, 7.6))
	_box(sts[SURF_WALL], Vector3(-0.55, 4.95, -0.6), Vector3(8.0, 9.1, 6.6))
	for fy: float in [3.42, 6.52, 9.58]:
		_box(sts[SURF_TRIM], Vector3(-0.55, fy, -0.4), Vector3(8.5, 0.24, 7.2))
	_parapet(sts[SURF_TRIM], Vector3(-0.55, 9.70, -0.4), 8.3, 7.0, 0.85)

	if lod1:
		return

	# Stacked balconies on front face (floors 1 & 2)
	_balcony_front(sts, Vector3(-0.55, 3.54, 3.15), 5.6, 1.25)
	_balcony_front(sts, Vector3(-0.55, 6.64, 3.15), 5.6, 1.25)
	# Exterior concrete staircase climbing right side (+X)
	_exterior_stair_run(sts, Vector3(4.02, 0.40, 2.1), Vector3(4.02, 3.42, -1.8), 1.08, 10)
	_box(sts[SURF_STONE], Vector3(4.02, 3.34, -2.35), Vector3(1.22, 0.20, 1.15))
	_exterior_stair_run(sts, Vector3(4.02, 3.52, -1.8), Vector3(4.02, 6.52, 2.1), 1.08, 10)
	_box(sts[SURF_STONE], Vector3(4.02, 6.44, 2.65), Vector3(1.22, 0.20, 1.15))
	_exterior_stair_run(sts, Vector3(4.02, 6.62, 2.1), Vector3(4.02, 9.58, -1.8), 1.08, 10)

	# Doors & windows across all 3 floors
	_door(sts, Vector3(-0.55, 0.40, 2.72), 1.35, 2.25, 0.0)
	for fy: float in [3.54, 6.64]:
		_glass_door(sts, Vector3(-0.55, fy, 2.72), 1.55, 2.22, 0.0)
	for fy: float in [1.95, 5.05, 8.15]:
		_window(sts, Vector3(-3.05, fy, 2.72), 1.22, 1.22, 0.0, false)
		_window(sts, Vector3(1.95, fy, 2.72), 1.22, 1.22, 0.0, false)
		_window(sts, Vector3(-4.57, fy, -0.6), 1.35, 1.20, -90.0, false)
		_window(sts, Vector3(-2.1, fy, -3.92), 1.32, 1.20, 180.0, false)
		_window(sts, Vector3(1.4, fy, -3.92), 1.32, 1.20, 180.0, false)

	_water_tank(sts[SURF_STONE], Vector3(-2.8, 9.70, -2.0), 0.62, 1.25)
	_box(sts[SURF_WALL], Vector3(1.6, 10.65, -2.0), Vector3(2.2, 1.9, 2.4))
	_box(sts[SURF_TRIM], Vector3(1.6, 11.68, -2.0), Vector3(2.5, 0.16, 2.7))
	_compound_wall(sts, 10.0, 9.2, 0.0, 1.50, 2.4, true)


# ---------------------------------------------------------------------------
# 5. APARTMENT BLOCK (4-floor mid-rise, stilt entry, recessed balconies, core)
# ---------------------------------------------------------------------------
static func _gen_apartment_block(sts: Array[SurfaceTool], lod1: bool) -> void:
	_box(sts[SURF_STONE], Vector3(0.0, 0.18, 0.0), Vector3(12.8, 0.36, 9.4))
	# Ground floor recessed lobby + stilt columns
	_box(sts[SURF_WALL], Vector3(0.0, 1.78, -0.4), Vector3(12.0, 2.84, 7.6))
	for fx: float in [-5.85, -2.0, 2.0, 5.85]:
		_box(sts[SURF_TRIM], Vector3(fx, 1.78, 3.85), Vector3(0.46, 2.84, 0.46))
	# Upper 3 residential floors
	_box(sts[SURF_WALL], Vector3(0.0, 7.82, -0.2), Vector3(12.6, 9.2, 8.6))
	for fy: float in [3.26, 6.32, 9.38, 12.46]:
		_box(sts[SURF_TRIM], Vector3(0.0, fy, 0.0), Vector3(13.1, 0.28, 9.4))
	_parapet(sts[SURF_TRIM], Vector3(0.0, 12.60, 0.0), 12.8, 9.2, 0.96)
	# Lift machine room
	_box(sts[SURF_WALL], Vector3(0.0, 13.78, -1.6), Vector3(3.2, 2.36, 3.2))
	_box(sts[SURF_TRIM], Vector3(0.0, 15.05, -1.6), Vector3(3.55, 0.20, 3.55))

	if lod1:
		return

	# Central glass stairwell shaft on front face
	_box(sts[SURF_TRIM], Vector3(0.0, 7.90, 4.22), Vector3(2.55, 9.2, 0.42))
	for fy: float in [4.75, 7.82, 10.9]:
		_box(sts[SURF_GLASS], Vector3(0.0, fy, 4.44), Vector3(1.55, 2.25, 0.08))
	_glass_door(sts, Vector3(0.0, 0.36, 3.42), 2.35, 2.48, 0.0)

	# Repeated balcony bays & framed windows on all 3 upper floors
	for fy: float in [3.40, 6.46, 9.52]:
		_balcony_front(sts, Vector3(-3.95, fy, 4.55), 3.6, 1.05)
		_balcony_front(sts, Vector3(3.95, fy, 4.55), 3.6, 1.05)
		_glass_door(sts, Vector3(-3.95, fy, 4.12), 1.45, 2.15, 0.0)
		_glass_door(sts, Vector3(3.95, fy, 4.12), 1.45, 2.15, 0.0)
		for bx: float in [-4.0, 0.0, 4.0]:
			_window(sts, Vector3(bx, fy + 1.45, -4.52), 1.45, 1.28, 180.0, false)
		for sx: float in [-6.32, 6.32]:
			_window(sts, Vector3(sx, fy + 1.45, -1.8), 1.32, 1.22, 90.0 if sx > 0.0 else -90.0, false)
			_window(sts, Vector3(sx, fy + 1.45, 1.6), 1.32, 1.22, 90.0 if sx > 0.0 else -90.0, false)

	_water_tank(sts[SURF_STONE], Vector3(-4.2, 12.60, -2.4), 0.72, 1.45)
	_water_tank(sts[SURF_STONE], Vector3(4.2, 12.60, -2.4), 0.72, 1.45)
	_compound_wall(sts, 13.4, 10.4, 0.2, 1.40, 3.6, true)


# ---------------------------------------------------------------------------
# 6. LUXURY COMPOUND VILLA (double-height portico, hipped accent roof, pergola)
# ---------------------------------------------------------------------------
static func _gen_luxury_villa(sts: Array[SurfaceTool], lod1: bool) -> void:
	_box(sts[SURF_STONE], Vector3(0.0, 0.22, -0.4), Vector3(11.6, 0.44, 8.6))
	_box(sts[SURF_WALL], Vector3(-0.6, 2.14, -0.6), Vector3(10.0, 3.4, 7.2))
	_box(sts[SURF_TRIM], Vector3(-0.6, 3.96, -0.4), Vector3(10.8, 0.30, 8.0))
	# Upper floor stepped right for L-shaped terrace
	_box(sts[SURF_WALL], Vector3(-1.4, 5.76, -0.9), Vector3(7.6, 3.3, 6.0))
	_box(sts[SURF_TRIM], Vector3(-1.4, 7.52, -0.9), Vector3(8.4, 0.28, 6.8))
	_parapet(sts[SURF_TRIM], Vector3(-1.4, 7.66, -0.9), 8.2, 6.6, 0.68)
	# Grand hipped portico canopy over entrance
	_hip_roof(sts[SURF_TILE], Vector3(1.6, 4.12, 3.2), Vector3(4.8, 1.28, 3.2))
	for px: float in [-0.25, 3.45]:
		_box(sts[SURF_STONE], Vector3(px, 0.56, 4.25), Vector3(0.55, 0.36, 0.55))
		_box(sts[SURF_TRIM], Vector3(px, 2.38, 4.25), Vector3(0.36, 3.30, 0.36))

	if lod1:
		return

	# Upper wrap-around terrace balustrade & pergola beams
	_balcony_front(sts, Vector3(3.15, 4.11, 2.85), 3.3, 1.1)
	for bz: float in [-2.6, -1.8, -1.0, -0.2, 0.6]:
		_box(sts[SURF_WOOD], Vector3(3.1, 7.28, bz), Vector3(2.8, 0.14, 0.14))
	_box(sts[SURF_WOOD], Vector3(4.2, 5.68, -2.5), Vector3(0.20, 3.15, 0.20))
	_box(sts[SURF_WOOD], Vector3(4.2, 5.68, 0.5), Vector3(0.20, 3.15, 0.20))

	_door(sts, Vector3(1.6, 0.44, 3.02), 1.85, 2.55, 0.0)
	_glass_door(sts, Vector3(-1.4, 4.11, 2.12), 2.15, 2.38, 0.0)
	_window(sts, Vector3(-3.3, 2.16, 3.02), 2.35, 1.55, 0.0, false)
	_window(sts, Vector3(-3.9, 5.72, 2.12), 1.55, 1.48, 0.0, false)
	for sx: float in [-5.62, 4.42]:
		_window(sts, Vector3(sx, 2.16, -0.6), 1.85, 1.45, 90.0 if sx > 0.0 else -90.0, false)
	_window(sts, Vector3(-1.8, 2.16, -4.22), 2.1, 1.45, 180.0, false)
	_window(sts, Vector3(-1.4, 5.72, -3.92), 1.9, 1.42, 180.0, false)
	_box(sts[SURF_STONE], Vector3(1.6, 0.14, 4.78), Vector3(2.8, 0.28, 0.9))
	_compound_wall(sts, 12.6, 11.2, 0.1, 1.65, 3.4, true)


# ---------------------------------------------------------------------------
# 7. COMMERCIAL SHOP ROW (3 shuttered bays, sloped awning, upper flat)
# ---------------------------------------------------------------------------
static func _gen_shop_row(sts: Array[SurfaceTool], lod1: bool) -> void:
	# Raised concrete apron pavement
	_box(sts[SURF_STONE], Vector3(0.0, 0.14, 0.6), Vector3(12.2, 0.28, 8.6))
	_box(sts[SURF_WALL], Vector3(0.0, 1.94, -0.5), Vector3(11.8, 3.32, 6.4))
	# Projecting signboard fascia strip
	_box(sts[SURF_TRIM], Vector3(0.0, 3.74, 2.95), Vector3(12.1, 0.88, 0.55))
	# Sloped corrugated metal awning
	_shed_roof(sts[SURF_STONE], Vector3(0.0, 3.16, 3.55), Vector3(12.2, 0.42, 1.65), true)
	# Upper residential flat floor
	_box(sts[SURF_WALL], Vector3(0.0, 5.38, -0.9), Vector3(11.2, 2.86, 5.6))
	_box(sts[SURF_TRIM], Vector3(0.0, 6.90, -0.8), Vector3(11.8, 0.26, 6.2))
	_parapet(sts[SURF_TRIM], Vector3(0.0, 7.03, -0.8), 11.6, 6.0, 0.72)

	if lod1:
		return

	# 3 ground-floor shop bays with rolling shutters (center bay half-open showing dark glass showcase!)
	for i: int in range(3):
		var bx: float = float(i - 1) * 3.75
		_box(sts[SURF_TRIM], Vector3(bx, 1.66, 2.74), Vector3(3.15, 2.68, 0.18))
		if i == 1:
			_box(sts[SURF_GLASS], Vector3(bx, 1.25, 2.79), Vector3(2.82, 1.92, 0.08))
			_box(sts[SURF_STONE], Vector3(bx, 2.52, 2.83), Vector3(2.85, 0.68, 0.12))
		else:
			_box(sts[SURF_STONE], Vector3(bx, 1.62, 2.82), Vector3(2.84, 2.48, 0.12))
			# Horizontal shutter slats accent
			for sy: float in [0.85, 1.35, 1.85, 2.35]:
				_box(sts[SURF_GLASS], Vector3(bx, sy, 2.89), Vector3(2.80, 0.04, 0.03))
	# Upper flat balcony & windows
	_balcony_front(sts, Vector3(0.0, 3.96, 2.25), 5.6, 0.92)
	_glass_door(sts, Vector3(0.0, 3.96, 1.92), 1.55, 2.15, 0.0)
	_window(sts, Vector3(-3.65, 5.42, 1.92), 1.35, 1.22, 0.0, false)
	_window(sts, Vector3(3.65, 5.42, 1.92), 1.35, 1.22, 0.0, false)
	_window(sts, Vector3(-3.2, 5.42, -3.72), 1.32, 1.18, 180.0, false)
	_window(sts, Vector3(3.2, 5.42, -3.72), 1.32, 1.18, 180.0, false)
	_water_tank(sts[SURF_STONE], Vector3(3.8, 7.03, -2.1), 0.56, 1.12)


# ---------------------------------------------------------------------------
# SHARED ARCHITECTURAL COMPONENT HELPERS
# ---------------------------------------------------------------------------
static func _door(sts: Array[SurfaceTool], base_pos: Vector3, w: float, h: float, yaw_deg: float) -> void:
	var b: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_box_xf(sts[SURF_TRIM], base_pos + b * Vector3(0.0, h * 0.5, 0.04), Vector3(w + 0.24, h + 0.16, 0.14), b)
	_box_xf(sts[SURF_WOOD], base_pos + b * Vector3(0.0, h * 0.5, 0.09), Vector3(w, h, 0.08), b)
	_box_xf(sts[SURF_TRIM], base_pos + b * Vector3(0.0, h + 0.20, 0.22), Vector3(w + 0.58, 0.14, 0.44), b)


static func _glass_door(sts: Array[SurfaceTool], base_pos: Vector3, w: float, h: float, yaw_deg: float) -> void:
	var b: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_box_xf(sts[SURF_TRIM], base_pos + b * Vector3(0.0, h * 0.5, 0.04), Vector3(w + 0.24, h + 0.16, 0.14), b)
	_box_xf(sts[SURF_GLASS], base_pos + b * Vector3(0.0, h * 0.5, 0.09), Vector3(w, h, 0.06), b)
	_box_xf(sts[SURF_TRIM], base_pos + b * Vector3(0.0, h * 0.5, 0.12), Vector3(0.08, h, 0.06), b)


static func _window(sts: Array[SurfaceTool], center: Vector3, w: float, h: float, yaw_deg: float, shutters: bool) -> void:
	var b: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	# Outer frame + dark reflective glass
	_box_xf(sts[SURF_TRIM], center + b * Vector3(0.0, 0.0, 0.04), Vector3(w + 0.22, h + 0.22, 0.12), b)
	_box_xf(sts[SURF_GLASS], center + b * Vector3(0.0, 0.0, 0.09), Vector3(w - 0.04, h - 0.04, 0.05), b)
	# Cross mullions
	_box_xf(sts[SURF_WOOD if shutters else SURF_TRIM], center + b * Vector3(0.0, 0.0, 0.12), Vector3(0.06, h, 0.04), b)
	_box_xf(sts[SURF_WOOD if shutters else SURF_TRIM], center + b * Vector3(0.0, 0.0, 0.12), Vector3(w, 0.06, 0.04), b)
	# Chajja sunshade overhang + sill ledge
	_box_xf(sts[SURF_TRIM], center + b * Vector3(0.0, h * 0.5 + 0.18, 0.26), Vector3(w + 0.44, 0.12, 0.46), b)
	_box_xf(sts[SURF_STONE], center + b * Vector3(0.0, -h * 0.5 - 0.08, 0.12), Vector3(w + 0.28, 0.10, 0.22), b)
	if shutters:
		for s: float in [-1.0, 1.0]:
			_box_xf(sts[SURF_WOOD], center + b * Vector3(s * (w * 0.5 + 0.22), 0.0, 0.13), Vector3(0.32, h, 0.05), b)


static func _balcony_front(sts: Array[SurfaceTool], base_center: Vector3, w: float, d: float) -> void:
	_box(sts[SURF_STONE], base_center + Vector3(0.0, -0.08, 0.0), Vector3(w, 0.16, d))
	var fy: float = base_center.y + 0.92
	var fz: float = base_center.z + d * 0.5 - 0.06
	# Top handrail + low curb + vertical balusters
	_box(sts[SURF_GLASS], Vector3(base_center.x, fy, fz), Vector3(w, 0.07, 0.07))
	_box(sts[SURF_TRIM], Vector3(base_center.x, base_center.y + 0.16, fz), Vector3(w, 0.32, 0.14))
	_box(sts[SURF_GLASS], Vector3(base_center.x - w * 0.5 + 0.04, fy, base_center.z), Vector3(0.07, 0.07, d))
	_box(sts[SURF_GLASS], Vector3(base_center.x + w * 0.5 - 0.04, fy, base_center.z), Vector3(0.07, 0.07, d))
	var posts: int = maxi(4, int(round(w / 0.85)))
	for i: int in range(posts + 1):
		var px: float = lerpf(base_center.x - w * 0.5 + 0.06, base_center.x + w * 0.5 - 0.06, float(i) / float(posts))
		_box(sts[SURF_GLASS], Vector3(px, base_center.y + 0.58, fz), Vector3(0.05, 0.72, 0.05))


static func _compound_wall(sts: Array[SurfaceTool], w: float, d: float, cz: float, h: float, gate_w: float, metal_gate: bool) -> void:
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	var t: float = 0.24
	# Left, right, back walls + coping caps
	_box(sts[SURF_TRIM], Vector3(-hw, h * 0.5, cz), Vector3(t, h, d))
	_box(sts[SURF_STONE], Vector3(-hw, h + 0.07, cz), Vector3(t + 0.10, 0.14, d + 0.10))
	_box(sts[SURF_TRIM], Vector3(hw, h * 0.5, cz), Vector3(t, h, d))
	_box(sts[SURF_STONE], Vector3(hw, h + 0.07, cz), Vector3(t + 0.10, 0.14, d + 0.10))
	_box(sts[SURF_TRIM], Vector3(0.0, h * 0.5, cz - hd), Vector3(w, h, t))
	_box(sts[SURF_STONE], Vector3(0.0, h + 0.07, cz - hd), Vector3(w + 0.10, 0.14, t + 0.10))
	# Split front wall around gate opening
	var seg_w: float = maxf(0.8, (w - gate_w) * 0.5)
	for s: float in [-1.0, 1.0]:
		var sx: float = s * (gate_w * 0.5 + seg_w * 0.5)
		_box(sts[SURF_TRIM], Vector3(sx, h * 0.5, cz + hd), Vector3(seg_w, h, t))
		_box(sts[SURF_STONE], Vector3(sx, h + 0.07, cz + hd), Vector3(seg_w + 0.10, 0.14, t + 0.10))
		# Twin gate piers
		_box(sts[SURF_TRIM], Vector3(s * (gate_w * 0.5 + 0.18), (h + 0.38) * 0.5, cz + hd), Vector3(0.46, h + 0.38, 0.46))
		_box(sts[SURF_STONE], Vector3(s * (gate_w * 0.5 + 0.18), h + 0.44, cz + hd), Vector3(0.58, 0.14, 0.58))
	if metal_gate:
		_box(sts[SURF_GLASS], Vector3(0.0, h * 0.46, cz + hd), Vector3(gate_w - 0.16, h * 0.78, 0.07))
		_box(sts[SURF_TRIM], Vector3(0.0, h * 0.46, cz + hd), Vector3(0.06, h * 0.80, 0.10))


static func _parapet(st: SurfaceTool, base_center: Vector3, w: float, d: float, h: float) -> void:
	var t: float = 0.22
	var y: float = base_center.y + h * 0.5
	_box(st, Vector3(base_center.x, y, base_center.z + d * 0.5 - t * 0.5), Vector3(w, h, t))
	_box(st, Vector3(base_center.x, y, base_center.z - d * 0.5 + t * 0.5), Vector3(w, h, t))
	_box(st, Vector3(base_center.x - w * 0.5 + t * 0.5, y, base_center.z), Vector3(t, h, d - t * 2.0))
	_box(st, Vector3(base_center.x + w * 0.5 - t * 0.5, y, base_center.z), Vector3(t, h, d - t * 2.0))


static func _exterior_stair_run(sts: Array[SurfaceTool], p0: Vector3, p1: Vector3, w: float, steps: int) -> void:
	for i: int in range(steps):
		var t: float = (float(i) + 0.5) / float(steps)
		var p: Vector3 = p0.lerp(p1, t)
		var step_h: float = absf(p1.y - p0.y) / float(steps) + 0.08
		var step_d: float = absf(p1.z - p0.z) / float(steps) + 0.06
		_box(sts[SURF_STONE], p - Vector3(0.0, step_h * 0.5, 0.0), Vector3(w, step_h, step_d))
	# Outer metal handrail
	var mid: Vector3 = (p0 + p1) * 0.5 + Vector3(w * 0.45, 0.85, 0.0)
	var span: float = absf(p1.z - p0.z)
	_box(sts[SURF_GLASS], mid, Vector3(0.06, 0.07, span))


static func _water_tank(st: SurfaceTool, base_pos: Vector3, r: float, h: float) -> void:
	_box(st, base_pos + Vector3(0.0, 0.22, 0.0), Vector3(r * 1.9, 0.44, r * 1.9))
	_box(st, base_pos + Vector3(0.0, 0.44 + h * 0.5, 0.0), Vector3(r * 1.75, h, r * 1.75))
	_box(st, base_pos + Vector3(0.0, 0.44 + h + 0.08, 0.0), Vector3(r * 1.1, 0.16, r * 1.1))


# ---------------------------------------------------------------------------
# GEOMETRY PRIMITIVES (strictly CLOCKWISE outward winding for Godot 4 CULL_BACK)
# ---------------------------------------------------------------------------
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward_n: Vector3, uv_scale: float = 0.35) -> void:
	var n: Vector3 = outward_n.normalized()
	var uv0: Vector2 = Vector2(0.0, uv_scale)
	var uv1: Vector2 = Vector2(uv_scale, uv_scale)
	var uv2: Vector2 = Vector2(uv_scale, 0.0)
	var uv3: Vector2 = Vector2(0.0, 0.0)
	st.set_color(Color.WHITE)
	st.set_normal(n)
	# Godot 4 front-face winding is CLOCKWISE from outside => (b - a).cross(c - a).dot(n) < 0
	if (b - a).cross(c - a).dot(n) <= 0.0:
		st.set_uv(uv0); st.add_vertex(a)
		st.set_uv(uv1); st.add_vertex(b)
		st.set_uv(uv2); st.add_vertex(c)
		st.set_uv(uv0); st.add_vertex(a)
		st.set_uv(uv2); st.add_vertex(c)
		st.set_uv(uv3); st.add_vertex(d)
	else:
		st.set_uv(uv0); st.add_vertex(a)
		st.set_uv(uv3); st.add_vertex(d)
		st.set_uv(uv2); st.add_vertex(c)
		st.set_uv(uv0); st.add_vertex(a)
		st.set_uv(uv2); st.add_vertex(c)
		st.set_uv(uv1); st.add_vertex(b)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward_n: Vector3) -> void:
	var n: Vector3 = outward_n.normalized()
	st.set_color(Color.WHITE)
	st.set_normal(n)
	if (b - a).cross(c - a).dot(n) <= 0.0:
		st.set_uv(Vector2(0, 1)); st.add_vertex(a)
		st.set_uv(Vector2(1, 1)); st.add_vertex(b)
		st.set_uv(Vector2(0.5, 0)); st.add_vertex(c)
	else:
		st.set_uv(Vector2(0, 1)); st.add_vertex(a)
		st.set_uv(Vector2(0.5, 0)); st.add_vertex(c)
		st.set_uv(Vector2(1, 1)); st.add_vertex(b)


static func _box(st: SurfaceTool, center: Vector3, sz: Vector3) -> void:
	_box_xf(st, center, sz, Basis.IDENTITY)


static func _box_xf(st: SurfaceTool, center: Vector3, sz: Vector3, basis: Basis) -> void:
	var h: Vector3 = sz * 0.5
	var p000: Vector3 = center + basis * Vector3(-h.x, -h.y, -h.z)
	var p100: Vector3 = center + basis * Vector3(h.x, -h.y, -h.z)
	var p110: Vector3 = center + basis * Vector3(h.x, h.y, -h.z)
	var p010: Vector3 = center + basis * Vector3(-h.x, h.y, -h.z)
	var p001: Vector3 = center + basis * Vector3(-h.x, -h.y, h.z)
	var p101: Vector3 = center + basis * Vector3(h.x, -h.y, h.z)
	var p111: Vector3 = center + basis * Vector3(h.x, h.y, h.z)
	var p011: Vector3 = center + basis * Vector3(-h.x, h.y, h.z)
	var nx: Vector3 = basis.x
	var ny: Vector3 = basis.y
	var nz: Vector3 = basis.z
	_quad(st, p001, p101, p111, p011, nz, maxf(sz.x, sz.y) * 0.35)
	_quad(st, p100, p000, p010, p110, -nz, maxf(sz.x, sz.y) * 0.35)
	_quad(st, p101, p100, p110, p111, nx, maxf(sz.z, sz.y) * 0.35)
	_quad(st, p000, p001, p011, p010, -nx, maxf(sz.z, sz.y) * 0.35)
	_quad(st, p011, p111, p110, p010, ny, maxf(sz.x, sz.z) * 0.35)
	_quad(st, p000, p100, p101, p001, -ny, maxf(sz.x, sz.z) * 0.35)


static func _gable_roof(st: SurfaceTool, base_center: Vector3, sz: Vector3, thick: float) -> void:
	var hx: float = sz.x * 0.5
	var hz: float = sz.z * 0.5
	var y0: float = base_center.y
	var y1: float = base_center.y + sz.y
	var fl: Vector3 = base_center + Vector3(-hx, 0.0, hz)
	var fr: Vector3 = base_center + Vector3(hx, 0.0, hz)
	var bl: Vector3 = base_center + Vector3(-hx, 0.0, -hz)
	var br: Vector3 = base_center + Vector3(hx, 0.0, -hz)
	var rl: Vector3 = Vector3(base_center.x - hx, y1, base_center.z)
	var rr: Vector3 = Vector3(base_center.x + hx, y1, base_center.z)
	# Front & back slopes
	_quad(st, fl, fr, rr, rl, Vector3(0.0, hz, sz.y), 2.2)
	_quad(st, br, bl, rl, rr, Vector3(0.0, hz, -sz.y), 2.2)
	# Left & right gable triangles + closed bottom soffit
	_tri(st, bl, fl, rl, Vector3(-1.0, 0.0, 0.0))
	_tri(st, fr, br, rr, Vector3(1.0, 0.0, 0.0))
	_quad(st, bl, br, fr, fl, Vector3(0.0, -1.0, 0.0), 1.5)
	# Ridge cap bar
	_box(st, Vector3(base_center.x, y1 + thick * 0.35, base_center.z), Vector3(sz.x + 0.16, thick, 0.28))


static func _hip_roof(st: SurfaceTool, base_center: Vector3, sz: Vector3) -> void:
	var hx: float = sz.x * 0.5
	var hz: float = sz.z * 0.5
	var y1: float = base_center.y + sz.y
	var inset: float = minf(hx, hz) * 0.72
	var fl: Vector3 = base_center + Vector3(-hx, 0.0, hz)
	var fr: Vector3 = base_center + Vector3(hx, 0.0, hz)
	var bl: Vector3 = base_center + Vector3(-hx, 0.0, -hz)
	var br: Vector3 = base_center + Vector3(hx, 0.0, -hz)
	var rl: Vector3 = Vector3(base_center.x - (hx - inset), y1, base_center.z)
	var rr: Vector3 = Vector3(base_center.x + (hx - inset), y1, base_center.z)
	_quad(st, fl, fr, rr, rl, Vector3(0.0, hz, sz.y), 1.6)
	_quad(st, br, bl, rl, rr, Vector3(0.0, hz, -sz.y), 1.6)
	_tri(st, bl, fl, rl, Vector3(-sz.y, inset, 0.0))
	_tri(st, fr, br, rr, Vector3(sz.y, inset, 0.0))
	_quad(st, bl, br, fr, fl, Vector3(0.0, -1.0, 0.0), 1.2)


static func _shed_roof(st: SurfaceTool, base_center: Vector3, sz: Vector3, slope_front: bool) -> void:
	var hx: float = sz.x * 0.5
	var hz: float = sz.z * 0.5
	var y_hi: float = base_center.y + sz.y
	var y_lo: float = base_center.y
	var fl: Vector3 = Vector3(base_center.x - hx, y_lo if slope_front else y_hi, base_center.z + hz)
	var fr: Vector3 = Vector3(base_center.x + hx, y_lo if slope_front else y_hi, base_center.z + hz)
	var bl: Vector3 = Vector3(base_center.x - hx, y_hi if slope_front else y_lo, base_center.z - hz)
	var br: Vector3 = Vector3(base_center.x + hx, y_hi if slope_front else y_lo, base_center.z - hz)
	var ny: float = 1.0
	var nz: float = (sz.y / maxf(sz.z, 0.1)) * (1.0 if slope_front else -1.0)
	_quad(st, fl, fr, br, bl, Vector3(0.0, ny, nz), 2.0)
	_quad(st, bl, br, fr, fl, Vector3(0.0, -ny, -nz), 2.0)
