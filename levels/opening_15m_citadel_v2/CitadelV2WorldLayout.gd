extends RefCounted
class_name CitadelV2WorldLayout
## Citadel V2 world layout: places the five generated zones in one persistent world (UE5-style level streaming)
## so neighbouring zones touch each other through real openings instead of overlapping at identical
## coordinates and swapping by teleport.
##
##   exterior   identity           the open precinct (ground y = 0, trench y = -4.7)
##   rotunda    identity           stands on the precinct; its south door opens onto the plaza at z = 14
##   underworks identity, y -5     the pipe pit under the precinct (open-top pit, floors at y -12)
##   cliff      west of the tower  turned so its entrance hall faces the cliff-tower stair
##   fold       far away           non-Euclidean: reached only through sealed swap booths
##
## Geometry of the exterior that the interior zones occupy is carved out (BoxCarver) so no solid of one
## zone sits inside another; StreamingLayoutAudit proves it.

const ZONE_EXTERIOR := "zone_exterior"
const ZONE_CLIFF := "zone_cliff_interior"
const ZONE_ROTUNDA := "zone_rotunda_interior"
const ZONE_UNDERWORKS := "zone_underworks"
const ZONE_FOLD := "zone_temporal_fold"
const ZONE_CONNECTORS := "connectors"

const ZONE_TITLES := {
	ZONE_EXTERIOR: "外场 · 悬崖广场",
	ZONE_CLIFF: "悬崖暗楼",
	ZONE_ROTUNDA: "奥赛穹顶中庭",
	ZONE_UNDERWORKS: "地下管网",
	ZONE_FOLD: "时空重叠回廊",
}

## Zone placement in the persistent world (zones are built in their own local frame).
const CLIFF_YAW_DEG: float = 0.0
const CLIFF_ORIGIN := Vector3(-39.5, -1.3, 0.0)
const UNDERWORKS_ORIGIN := Vector3(0.0, -5.0, 0.0)
const FOLD_ORIGIN := Vector3(0.0, 0.0, 400.0)

const DetailKit := preload("res://levels/opening_15m_citadel/CitadelDetailKit.gd")

const DOOR_W: float = 2.0
const DOOR_H: float = 2.7


static func placement(zone_id: String) -> Transform3D:
	match zone_id:
		ZONE_CLIFF:
			return Transform3D(Basis(Vector3.UP, deg_to_rad(CLIFF_YAW_DEG)), CLIFF_ORIGIN)
		ZONE_UNDERWORKS:
			return Transform3D(Basis.IDENTITY, UNDERWORKS_ORIGIN)
		ZONE_FOLD:
			return Transform3D(Basis.IDENTITY, FOLD_ORIGIN)
	return Transform3D.IDENTITY


## Where the player wakes: room 302 of the cliff wing (floor y 3.1), facing the wardrobe booth.
const SPAWN_POS := Vector3(-49.0, 3.2, 1.9)
const BOOTH_302 := Vector3(-47.0, 3.1, 4.4)


static func spawn() -> Dictionary:
	var d := BOOTH_302 - SPAWN_POS
	return {"pos": SPAWN_POS, "yaw": atan2(-d.x, -d.z), "zone": ZONE_CLIFF}


## Builds the streaming world from the generated zones in `build_result["zones"]`.
static func apply(build_result: Dictionary, host: Node) -> StreamingWorld:
	var world := StreamingWorld.new()
	world.name = "StreamingWorld"
	host.add_child(world)
	var zones: Dictionary = build_result["zones"]
	var sz := {}
	for zid in zones.keys():
		var z := StreamingZone.new().setup(zid, zones[zid], ZONE_TITLES.get(zid, zid))
		z.place(placement(zid))
		world.register_zone(z)
		sz[zid] = z
	_carve_shared_space(sz)
	var conn_root := Node3D.new()
	conn_root.name = "Connectors"
	host.add_child(conn_root)
	_build_connections(world, sz, conn_root, host)
	_build_swaps(world, sz)
	var conn_zone := StreamingZone.new().setup(ZONE_CONNECTORS, conn_root, "")
	world.register_zone(conn_zone, true)
	for z in sz.values():
		(z as StreamingZone).refresh_bodies()
	build_result["streaming"] = world
	return world


## Removes exterior solids from the volumes the interior zones occupy.
static func _carve_shared_space(sz: Dictionary) -> void:
	var ext: StreamingZone = sz[ZONE_EXTERIOR]
	# Rotunda: octagon (R 14) + west banquet wing, floor pit to y -4.8, dome to y 18.
	var r_aabb: AABB = (sz[ZONE_ROTUNDA] as StreamingZone).world_aabb().grow(0.2)
	BoxCarver.carve(ext.root, Transform3D(Basis.IDENTITY, r_aabb.get_center()), r_aabb.size)
	# Cliff wing: everything above its floor.
	var c_aabb: AABB = (sz[ZONE_CLIFF] as StreamingZone).world_aabb().grow(0.2)
	var c_box := AABB(Vector3(c_aabb.position.x, CLIFF_ORIGIN.y + 0.05, c_aabb.position.z), Vector3(c_aabb.size.x, c_aabb.end.y - CLIFF_ORIGIN.y - 0.05, c_aabb.size.z))
	BoxCarver.carve(ext.root, Transform3D(Basis.IDENTITY, c_box.get_center()), c_box.size)
	# Underworks pit: everything below the trench floor.
	var u_aabb: AABB = (sz[ZONE_UNDERWORKS] as StreamingZone).world_aabb().grow(0.2)
	var u_top := -4.9
	var u_box := AABB(u_aabb.position, Vector3(u_aabb.size.x, u_top - u_aabb.position.y, u_aabb.size.z))
	BoxCarver.carve(ext.root, Transform3D(Basis.IDENTITY, u_box.get_center()), u_box.size)


# --- openings ---------------------------------------------------------------------------------------------

## Cuts a doorway through whatever solid stands in it (all zones) -- axis is the opening direction in world space.
static func _cut_opening(host: Node, floor_pos: Vector3, axis: Vector3, width: float = DOOR_W, height: float = DOOR_H, depth: float = 1.4) -> void:
	var basis := Basis.looking_at(-axis, Vector3.UP) if absf(axis.y) < 0.99 else Basis.IDENTITY
	var centre := floor_pos + Vector3(0.0, height * 0.5 + 0.02, 0.0)
	BoxCarver.carve(host, Transform3D(basis, centre), Vector3(width, height, depth))


static func _mats() -> Dictionary:
	return {
		"floor": DetailKit._mat("walnut_varnish"),
		"rail": DetailKit._mat("iron_wrought"),
		"frame": DetailKit._mat("slate_honed"),
		"wall": DetailKit._mat("linen_cream"),
	}


static func _build_connections(world: StreamingWorld, sz: Dictionary, conn: Node3D, host: Node) -> void:
	var m := _mats()
	var cliff_xf := placement(ZONE_CLIFF)
	# ---- C1 exterior <-> rotunda: the rotunda's own south doorway opens onto the plaza (nothing to build).
	world.add_link("ext_rotunda_south_door", ZONE_EXTERIOR, ZONE_ROTUNDA, Vector3(0.0, 0.0, 14.0))

	# ---- C2 exterior <-> cliff wing: entrance hall south door, three steps up to the plaza.
	var door2 := cliff_xf * Vector3(0.0, 0.0, 6.0)
	_cut_opening(host, door2, Vector3(0, 0, 1))
	StreamingPassage.build_door_frame(conn, Transform3D(Basis.IDENTITY, door2), DOOR_W, DOOR_H, 0.6, m["frame"], "CliffDoorFrame")
	var slot := Vector3(door2.x, 0.0, door2.z + 2.0)
	BoxCarver.carve(host, Transform3D(Basis.IDENTITY, Vector3(door2.x, -0.45, door2.z + 1.7)), Vector3(DOOR_W + 0.4, 1.7, 3.2))
	StreamingPassage.build_walkway(conn, Vector3(door2.x, door2.y, door2.z + 0.2), Vector3(door2.x, 0.0, door2.z + 3.2), DOOR_W, m["floor"], m["rail"], false, "CliffDoorSteps")
	world.add_link("ext_cliff_south_door", ZONE_EXTERIOR, ZONE_CLIFF, door2)
	slot += Vector3.ZERO

	# ---- C4 cliff F2 gallery <-> rotunda west banquet hall (both floors at y 4.5): a short gangway.
	var gal := cliff_xf * Vector3(12.0, 5.82, 0.0)
	var hall_z := -3.2
	var hall_wall := Vector3(-24.17, 4.5, hall_z)
	_cut_opening(host, hall_wall, Vector3(1, 0, 0), DOOR_W, DOOR_H, 1.2)
	StreamingPassage.build_walkway(conn, Vector3(gal.x - 0.3, gal.y, hall_z), Vector3(hall_wall.x - 0.3, hall_wall.y, hall_z), DOOR_W, m["floor"], m["rail"], true, "CliffRotundaGangway")
	StreamingPassage.build_door_frame(conn, Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), hall_wall), DOOR_W, DOOR_H, 0.5, m["frame"], "HallWestDoorFrame")
	world.add_link("cliff_rotunda_gangway", ZONE_CLIFF, ZONE_ROTUNDA, hall_wall, [gal])

	# ---- C7 rotunda lift well -> underworks east trunk: the car is gone, the shaft is an open drop.
	var rot: StreamingZone = sz[ZONE_ROTUNDA]
	var deck := rot.root.find_child("LiftPlatform", true, false)
	if deck is Node3D:
		(deck as Node3D).visible = false
		for cs in (deck as Node3D).find_children("*", "CollisionShape3D", true, false):
			(cs as CollisionShape3D).disabled = true
	BoxCarver.carve(host, Transform3D(Basis.IDENTITY, Vector3(11.15, -4.7, 0.0)), Vector3(3.6, 1.2, 3.6))
	world.add_link("rotunda_lift_well", ZONE_ROTUNDA, ZONE_UNDERWORKS, Vector3(11.15, 0.0, 0.0), [Vector3(11.15, -12.04, 0.0)])

	# ---- C3 exterior plaza -> underworks west trunk: stair flight in the pit, mouth cut in the ground slab.
	var stair_top := Vector3(-18.5, 0.0, 19.5)
	var stair_bot := Vector3(-18.5, UNDERWORKS_ORIGIN.y - 7.04, 1.6)
	BoxCarver.carve(host, Transform3D(Basis.IDENTITY, Vector3(-18.5, -0.5, 15.0)), Vector3(2.6, 1.8, 9.0))
	StreamingPassage.build_walkway(conn, stair_top, stair_bot, 1.6, m["floor"], m["rail"], true, "PitStair")
	StreamingPassage.build_walkway(conn, stair_bot, Vector3(-17.58, stair_bot.y, 0.0), 1.4, m["floor"], m["rail"], false, "PitStairLanding")
	world.add_link("ext_pit_stair", ZONE_EXTERIOR, ZONE_UNDERWORKS, stair_top, [stair_bot])


# ---- non-Euclidean joins: sealed twin booths ------------------------------------------------------------------

## [id, zone_a, pos_a, yaw_a, zone_b, pos_b, yaw_b]  (positions are floor centres in world space; the booth door
## faces Basis(UP, yaw) * +Z). Spots were found with tools/playtest/citadel_v2_layout/citadel_v2_booth_search.gd.
const SWAPS := [
	["swap_302_wardrobe_fold", ZONE_CLIFF, Vector3(-47.0, 3.1, 4.4), 180.0, ZONE_FOLD, Vector3(-2.0, 0.0, 413.4), 180.0],
	["swap_valve_fold", ZONE_UNDERWORKS, Vector3(0.0, -12.04, 17.9), 180.0, ZONE_FOLD, Vector3(1.4, 0.0, 389.0), 270.0],
	["swap_dome_clock_fold", ZONE_ROTUNDA, Vector3(0.1, 13.5, -11.1), 90.0, ZONE_FOLD, Vector3(0.2, 0.24, 385.4), 90.0],
]


static func _build_swaps(world: StreamingWorld, sz: Dictionary) -> void:
	var wall := DetailKit._mat("walnut_varnish")
	var trim := DetailKit._mat("iron_wrought")
	# the wardrobe booth stands where furniture used to be
	var c302: Vector3 = BOOTH_302
	BoxCarver.carve((sz[ZONE_CLIFF] as StreamingZone).root, Transform3D(Basis.IDENTITY, c302 + Vector3(0.0, 0.05 + 1.425, 0.0)), Vector3(2.72, 2.85, 2.92))
	for def in SWAPS:
		var booths: Array[StreamingBooth] = []
		for side in range(2):
			var zid: String = def[1 + side * 3]
			var zone: StreamingZone = sz[zid]
			var b := StreamingBooth.new()
			b.name = "Booth_%s_%d" % [def[0], side]
			zone.root.add_child(b)
			b.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(def[3 + side * 3]))), def[2 + side * 3])
			b.build(wall, trim, Color(1.0, 0.72, 0.4))
			booths.append(b)
		world.add_swap(def[0], def[1], booths[0], def[4], booths[1])
