extends Node
class_name StreamingWorld
## Persistent-level manager (UE5 Level Streaming): owns the streamed zones, the openings that join them and the
## sealed swap booths that join non-Euclidean ones. Every physics frame it finds the zone under the player and
## keeps only that zone plus the neighbours the player can currently see through an opening switched on.
##
## Rigid openings (door frames, bridges, shafts): both zones sit in one world, the opening is real geometry, so
## nothing here ever moves the player. Swap booths: the one place where the player is moved, hidden inside a
## closed identical booth (see StreamingBooth).

signal zone_entered(zone_id: String, title: String)
signal swapped(swap_id: String, from_zone: String, to_zone: String)

const SWAP_COOLDOWN: float = 0.8
const DOOR_CLOSE_DEPTH: float = 0.9
const FLOOR_RAY_UP: float = 0.6
const FLOOR_RAY_DOWN: float = 8.0

var zones: Dictionary = {}              # id -> StreamingZone
var always_on: Array[String] = []       # zones that stay switched on whatever the player does (connectors)
var links: Array[Dictionary] = []       # {id, a, b, pos: Vector3 (world)}
var swaps: Array[Dictionary] = []       # {id, a_zone, a: StreamingBooth, b_zone, b: StreamingBooth}
var player: Node3D = null
var current_zone: String = ""
var preload_radius: float = 24.0
var unload_radius: float = 30.0
var stream_log: Array[String] = []
var swap_count: int = 0
var _cooldown: float = 0.0
var _want: Dictionary = {}


func register_zone(zone: StreamingZone, always: bool = false) -> void:
	zones[zone.id] = zone
	if always:
		always_on.append(zone.id)


## An opening between two zones. `world_pos` is where it starts; a long connector (stair, gangway) lists its
## other end(s) in `extra_pos` so the neighbour stays loaded while the player is anywhere along it.
func add_link(link_id: String, zone_a: String, zone_b: String, world_pos: Vector3, extra_pos: Array[Vector3] = []) -> void:
	var pts: Array[Vector3] = [world_pos]
	pts.append_array(extra_pos)
	links.append({"id": link_id, "a": zone_a, "b": zone_b, "pos": world_pos, "pts": pts})


func add_swap(swap_id: String, zone_a: String, booth_a: StreamingBooth, zone_b: String, booth_b: StreamingBooth) -> void:
	swaps.append({"id": swap_id, "a_zone": zone_a, "a": booth_a, "b_zone": zone_b, "b": booth_b})


## Starts streaming around `start_zone`: that zone and its linked neighbours near the player are on, all else off.
func begin(p: Node3D, start_zone: String) -> void:
	player = p
	current_zone = start_zone
	_want = {start_zone: true}
	_refresh_active(true)
	var z: StreamingZone = zones.get(start_zone)
	zone_entered.emit(start_zone, z.title if z != null else start_zone)
	stream_log.append("begin %s" % start_zone)


## Audit / tool view: freezes streaming and shows exactly one zone.
func focus_only(zone_id: String) -> void:
	set_physics_process(false)
	current_zone = zone_id
	for id in zones.keys():
		(zones[id] as StreamingZone).set_active(id == zone_id or always_on.has(id))


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	_detect_current_zone()
	_update_swaps(delta)
	_refresh_active(false)


func _detect_current_zone() -> void:
	var space := player.get_world_3d().direct_space_state
	var from := player.global_position + Vector3(0, FLOOR_RAY_UP, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -FLOOR_RAY_DOWN, 0), 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var zid := StreamingZone.zone_of(hit["collider"] as Node)
	if zid.is_empty() or zid == current_zone or not zones.has(zid) or always_on.has(zid):   # connectors belong to both sides
		return
	var prev := current_zone
	current_zone = zid
	stream_log.append("%s -> %s" % [prev, zid])
	zone_entered.emit(zid, (zones[zid] as StreamingZone).title)


func _refresh_active(force: bool) -> void:
	var want := {current_zone: true}
	for id in always_on:
		want[id] = true
	var pos := player.global_position
	for l in links:
		var other := ""
		if l["a"] == current_zone:
			other = l["b"]
		elif l["b"] == current_zone:
			other = l["a"]
		if other.is_empty():
			continue
		var d := INF
		for q: Vector3 in l["pts"]:
			d = minf(d, pos.distance_to(q))
		var already: bool = (zones[other] as StreamingZone).active
		if d < (unload_radius if already else preload_radius):
			want[other] = true
	for s in swaps:
		for side in ["a", "b"]:
			var booth: StreamingBooth = s[side]
			if s[side + "_zone"] != current_zone:
				continue
			var partner: String = s["b_zone"] if side == "a" else s["a_zone"]
			var local := booth.to_local_point(pos)
			if absf(local.x) < 4.0 and local.z > -2.0 and local.z < 6.0:
				want[partner] = true
	if not force and _same(want, _want):
		return
	_want = want
	for id in zones.keys():
		(zones[id] as StreamingZone).set_active(want.has(id))


func _same(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for k in a.keys():
		if not b.has(k):
			return false
	return true


# --- swap booths ------------------------------------------------------------------------------------------

func _update_swaps(delta: float) -> void:
	var pos := player.global_position
	for s in swaps:
		(s["a"] as StreamingBooth).step(delta)
		(s["b"] as StreamingBooth).step(delta)
	for s in swaps:
		for side in ["a", "b"]:
			var booth: StreamingBooth = s[side]
			if s[side + "_zone"] != current_zone:
				booth.target_open = 0.0
				continue
			var local := booth.to_local_point(pos)
			var half_l := booth.size.z * 0.5
			var depth := half_l - local.z                      # metres inside from the door plane
			var near := absf(local.x) < 2.2 and local.y > -0.6 and local.y < booth.size.y + 0.3
			var outside_near := near and local.z >= half_l and local.z < half_l + 3.0
			var inside_open := near and local.z < half_l and depth < DOOR_CLOSE_DEPTH
			booth.target_open = 1.0 if (outside_near or inside_open) else 0.0
			if _cooldown <= 0.0 and near and absf(local.x) < booth.size.x * 0.5 and local.z < -0.05 and local.z > -half_l:
				_do_swap(s, side)
				return


func _do_swap(s: Dictionary, from_side: String) -> void:
	var to_side := "b" if from_side == "a" else "a"
	var src: StreamingBooth = s[from_side]
	var dst: StreamingBooth = s[to_side]
	var dst_zone: String = s[to_side + "_zone"]
	var src_zone: String = s[from_side + "_zone"]
	var t := dst.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * src.global_transform.affine_inverse()
	var snap: Dictionary = player.snapshot() if player.has_method("snapshot") else {}
	var yaw: float = float(snap.get("yaw", 0.0)) + atan2(-t.basis.x.z, t.basis.x.x)
	(zones[dst_zone] as StreamingZone).set_active(true)
	var new_pos := t * player.global_position
	if player.has_method("spawn_at"):
		player.spawn_at(new_pos, wrapf(yaw, -PI, PI), NAN)
	else:
		player.global_position = new_pos
	dst.open_amount = 0.0
	dst.target_open = 0.0
	dst.hold_closed = 0.45
	src.target_open = 0.0
	_cooldown = SWAP_COOLDOWN
	swap_count += 1
	current_zone = dst_zone
	_want = {}
	_refresh_active(true)
	stream_log.append("swap %s: %s -> %s" % [s["id"], src_zone, dst_zone])
	swapped.emit(s["id"], src_zone, dst_zone)
	zone_entered.emit(dst_zone, (zones[dst_zone] as StreamingZone).title)
