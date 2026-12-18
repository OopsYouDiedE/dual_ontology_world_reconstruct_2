extends RefCounted
const Parts := preload("res://levels/prologue_imperial_tower/PrologueStreetParts.gd")

# A level street prop must stand on a walking kit, not on a roof or another
# floor of the folded city. Restrict the route-relative altitude and kit type.
const HOSTS := ["SteppedAlleyKit", "S2SwitchbackStairs", "OverpassBridge", "CliffBoardwalk",
	"KuixingPlaza", "S7CornerTeaPlaza", "ImperialAvenueKit", "S10_CeremonialForecourt"]

static func mounts(architecture: Node3D, specs: Array) -> Array:
	var issues := []
	for spec in specs:
		var node := architecture.get_node_or_null(spec.name) as Node3D
		if not node:
			issues.append([spec.name, "missing kit"])
			continue
		var rotation: Vector3 = spec.rot_deg
		var expected := Basis.from_euler(rotation * (PI / 180.0)) * Basis.from_scale(spec.scale)
		if node.position.distance_to(spec.pos) > 0.001 or not node.basis.is_equal_approx(expected):
			issues.append([spec.name, "wrong socket transform", str(node.transform)])
	return issues


static func _wall(city, pos: Vector3) -> bool:
	for axis in [Vector3.RIGHT, Vector3.BACK]:
		var hit: Dictionary = city.cast(pos - axis * 0.48, pos + axis * 0.48)
		if hit and absf(hit.normal.y) < 0.6:
			return true
	return false


static func _support(city, item: Dictionary, box: AABB) -> String:
	var xf: Transform3D = item.xf
	var center := box.get_center() * Vector3(1, 0, 1)
	var offsets := [Vector3.ZERO]
	for x in [-0.38, 0.38]:
		for z in [-0.38, 0.38]:
			offsets.append(center + Vector3(x, 0, z) * box.size)
	for offset in offsets:
		var foot: Vector3 = xf * offset
		var hit: Dictionary = city.cast(foot + Vector3.UP * 0.45, foot - Vector3.UP * 0.45)
		if hit.is_empty():
			return "unsupported at %s" % foot
		if not HOSTS.has(String(hit.id).get_slice("/", 1)):
			return "wrong support: %s at %s" % [hit.id, foot]
		var gap: float = foot.y - hit.position.y
		if absf(gap) > 0.065:
			return "%s gap=%.3f at %s" % [hit.id, gap, foot]
		var top := foot + xf.basis.y * (box.size.y - 0.02)
		var obstacle: Dictionary = city.cast(foot + Vector3.UP * 0.07, top)
		if obstacle:
			return "penetration %s at %s" % [obstacle.id, obstacle.position]
	return ""


static func inspect(city, path: PackedVector3Array) -> Array:
	var issues := []
	var occupied := {}
	for item in city.props:
		var xf: Transform3D = item.xf
		var id: String = item.id
		if "CliffRoot" in id or "WallSapling" in id:
			if not _wall(city, xf.origin):
				issues.append([id, "missing wall", str(xf.origin)])
			continue
		var box := Parts.core(id.trim_prefix("MMI_").get_slice("[", 0))
		var reason := _support(city, item, box)
		if not reason.is_empty():
			issues.append([id, reason])
		var bounds := xf * box
		for other in occupied:
			if bounds.intersects(occupied[other]):
				issues.append([id, "core overlap", other])
		occupied[id] = bounds
		var on_storey := false
		for foot in path:
			if absf(foot.y - xf.origin.y) < 1.2 and foot.distance_squared_to(xf.origin) < 144.0:
				on_storey = true
			if bounds.intersects(AABB(foot - Vector3(0.5, 0, 0.5), Vector3(1, 1.85, 1))):
				issues.append([id, "route intrusion", str(foot)])
				break
		if not path.is_empty() and not on_storey:
			issues.append([id, "outside route storey", str(xf.origin)])
	return issues


# Collision ramps cannot see decorative geometry (a rock through a corridor,
# a baluster left across a stair). Test the actual visible route in both axes.
static func passage(city, legs: Array, path: PackedVector3Array) -> Array:
	var issues := []
	for leg in legs:
		for i in range(leg.offset+1,leg.offset+leg.count):
			var a := path[i-1]
			var b := path[i]
			var lateral := (b-a).cross(Vector3.UP).normalized()*0.22
			for shift: Vector3 in [Vector3.ZERO,lateral,-lateral]:
				var foot := a.lerp(b,0.5) + shift
				var hit: Dictionary = city.cast(foot + Vector3.UP*0.38,foot + Vector3.UP*1.75)
				if not hit:
					for h: float in [0.7,1.5]:
						var offset := shift + Vector3.UP*h
						hit = city.cast(a+offset,b+offset)
						if hit:
							break
				if hit:
					issues.append(["visual obstruction",hit.id,str(hit.position)])
					break
	return issues
