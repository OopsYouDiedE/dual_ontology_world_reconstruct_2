extends RefCounted
class_name CitadelV2ShortcutKit
## Citadel V2 — Classic Soulslike + 1900 Belle Epoque Unlockable Shortcut Kit.
##
## Uses exclusively AcademyFurnitureCatalog.material(...) presets (and cached
## emissive/copper-tinted duplicates derived from them) for cohesive 1900s
## masonry, wrought iron, antique brass, and aged timber construction.
## Every blocking and walkable structural surface includes a Layer-1 StaticBody3D.
##
## Every builder returns a Dictionary with at least:
##   {
##       "root": Node3D,
##       "id": String,
##       "kind": String,
##       "unlocked": bool,
##       "blocker": StaticBody3D,
##       "moving_part": Node3D,
##       "lever": Node3D,
##       "unlock_pos": Vector3,
##   }
## Call CitadelV2ShortcutKit.unlock_shortcut(entry) to unlock any shortcut.

const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")

const COLOR_LOCKED_RED := Color("ff4430")
const COLOR_UNLOCKED_EMERALD := Color("3ce892")
const COLOR_UNLOCKED_GOLD := Color("ffd66b")
const COLOR_LANTERN_WARM := Color("ffbd66")

static var _mat_cache: Dictionary = {}


# ---------------------------------------------------------------------------
# Material & Geometry Helpers (100% derived from AcademyFurnitureCatalog)
# ---------------------------------------------------------------------------

static func _mat(preset: String) -> StandardMaterial3D:
	return FurnitureCatalog.material(preset)


static func _mat_emissive(key: String, color: Color, energy: float) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := _mat("beeswax_candle").duplicate() as StandardMaterial3D
	m.albedo_color = color
	m.roughness = 0.24
	m.metallic = 0.0
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	_mat_cache[key] = m
	return m


static func _mat_red_copper() -> StandardMaterial3D:
	const KEY := "red_copper"
	if _mat_cache.has(KEY):
		return _mat_cache[KEY] as StandardMaterial3D
	var m := _mat("brass_antique").duplicate() as StandardMaterial3D
	m.albedo_color = Color("c85438")
	m.metallic = 0.86
	m.roughness = 0.30
	m.rim_enabled = true
	m.rim = 0.28
	m.rim_tint = 0.55
	_mat_cache[KEY] = m
	return m


static func _mat_status_locked() -> StandardMaterial3D:
	return _mat_emissive("status_locked_red", COLOR_LOCKED_RED, 2.4)


static func _mat_status_unlocked() -> StandardMaterial3D:
	return _mat_emissive("status_unlocked_emerald", COLOR_UNLOCKED_EMERALD, 2.8)


static func _mat_status_gold() -> StandardMaterial3D:
	return _mat_emissive("status_unlocked_gold", COLOR_UNLOCKED_GOLD, 2.8)


static func _mat_lantern_warm() -> StandardMaterial3D:
	return _mat_emissive("lantern_warm", COLOR_LANTERN_WARM, 2.2)


static func _mat_lantern_off() -> StandardMaterial3D:
	return _mat_emissive("lantern_dim_red", Color("66221a"), 0.25)


static func _add_box(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	node_name: String = "Box",
	rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_cyl(
	parent: Node3D,
	radius: float,
	height: float,
	pos: Vector3,
	mat: Material,
	node_name: String = "Cyl",
	rot: Vector3 = Vector3.ZERO,
	radial_segments: int = 16
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = radial_segments
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_sphere(
	parent: Node3D,
	radius: float,
	pos: Vector3,
	mat: Material,
	node_name: String = "Sphere",
	radial_segments: int = 16
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = radial_segments
	mesh.rings = maxi(8, radial_segments / 2)
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _add_torus(
	parent: Node3D,
	inner_r: float,
	outer_r: float,
	pos: Vector3,
	mat: Material,
	node_name: String = "Torus",
	rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = 20
	mesh.ring_segments = 10
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_box_collider(
	parent: Node3D,
	size: Vector3,
	pos: Vector3,
	node_name: String = "Collider",
	rot: Vector3 = Vector3.ZERO,
	enabled: bool = true
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1 if enabled else 0
	if body.has_meta("zone_layer"):
		body.set_meta("zone_layer", body.collision_layer)
	body.collision_mask = 1 if enabled else 0
	body.position = pos
	body.rotation = rot
	var col := CollisionShape3D.new()
	col.name = "Shape"
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.disabled = not enabled
	body.add_child(col)
	parent.add_child(body)
	return body


static func _add_cyl_collider(
	parent: Node3D,
	radius: float,
	height: float,
	pos: Vector3,
	node_name: String = "CylCollider",
	enabled: bool = true
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1 if enabled else 0
	if body.has_meta("zone_layer"):
		body.set_meta("zone_layer", body.collision_layer)
	body.collision_mask = 1 if enabled else 0
	body.position = pos
	var col := CollisionShape3D.new()
	col.name = "Shape"
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	col.shape = shape
	col.disabled = not enabled
	body.add_child(col)
	parent.add_child(body)
	return body


static func _set_body_enabled(body: StaticBody3D, enabled: bool) -> void:
	if body == null:
		return
	body.collision_layer = 1 if enabled else 0
	if body.has_meta("zone_layer"):
		body.set_meta("zone_layer", body.collision_layer)
	body.collision_mask = 1 if enabled else 0
	for child in body.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = not enabled


static func _add_status_lamp(
	parent: Node3D,
	pos: Vector3,
	node_name: String = "StatusLamp",
	initial_mat: Material = null,
	light_color: Color = COLOR_LOCKED_RED,
	light_energy: float = 1.6,
	light_range: float = 4.5
) -> Dictionary:
	var lamp_root := Node3D.new()
	lamp_root.name = node_name
	lamp_root.position = pos
	parent.add_child(lamp_root)

	var iron := _mat("iron_wrought")
	var brass := _mat("brass_antique")

	# 1900 caged brass lantern housing
	_add_cyl(lamp_root, 0.13, 0.05, Vector3(0.0, 0.16, 0.0), iron, "CapTop")
	_add_cyl(lamp_root, 0.12, 0.04, Vector3(0.0, -0.15, 0.0), brass, "CapBase")
	for i in range(4):
		var a := float(i) * PI * 0.5
		_add_cyl(
			lamp_root,
			0.012,
			0.30,
			Vector3(cos(a) * 0.11, 0.0, sin(a) * 0.11),
			brass,
			"CageBar_%d" % i,
			Vector3.ZERO,
			8
		)

	var mat_globe: Material = initial_mat if initial_mat != null else _mat_status_locked()
	var globe := _add_sphere(lamp_root, 0.095, Vector3.ZERO, mat_globe, "Globe")

	var light := OmniLight3D.new()
	light.name = "LampLight"
	light.light_color = light_color
	light.light_energy = light_energy
	light.omni_range = light_range
	light.shadow_enabled = false
	lamp_root.add_child(light)

	return {"root": lamp_root, "globe": globe, "light": light}


static func _build_brass_lever_box(
	parent: Node3D,
	pos: Vector3,
	node_name: String = "LeverBox",
	yaw_deg: float = 0.0
) -> Dictionary:
	var box_root := Node3D.new()
	box_root.name = node_name
	box_root.position = pos
	box_root.rotation_degrees.y = yaw_deg
	parent.add_child(box_root)

	var iron := _mat("iron_wrought")
	var brass := _mat("brass_antique")
	var walnut := _mat("walnut_varnish")
	var slate := _mat("slate_honed")

	# Pedestal + cast-iron gearbox + brass quadrant plate
	_add_box(box_root, Vector3(0.42, 0.12, 0.42), Vector3(0.0, 0.06, 0.0), slate, "Plinth")
	_add_box(box_root, Vector3(0.28, 0.88, 0.28), Vector3(0.0, 0.56, 0.0), iron, "Column")
	_add_box(box_root, Vector3(0.36, 0.34, 0.32), Vector3(0.0, 1.06, 0.0), iron, "GearBox")
	_add_box(box_root, Vector3(0.38, 0.05, 0.34), Vector3(0.0, 1.24, 0.0), brass, "TopBezel")
	_add_box(box_root, Vector3(0.16, 0.24, 0.04), Vector3(0.0, 1.06, 0.17), brass, "QuadrantPlate")

	# Pivoting lever handle (throws from -32 deg locked to +32 deg unlocked)
	var handle_pivot := Node3D.new()
	handle_pivot.name = "LeverHandle"
	handle_pivot.position = Vector3(0.0, 1.16, 0.0)
	handle_pivot.rotation_degrees.x = -32.0
	box_root.add_child(handle_pivot)

	_add_cyl(handle_pivot, 0.024, 0.46, Vector3(0.0, 0.23, 0.0), brass, "Rod", Vector3.ZERO, 12)
	_add_cyl(handle_pivot, 0.042, 0.16, Vector3(0.0, 0.48, 0.0), walnut, "Grip", Vector3.ZERO, 12)
	_add_sphere(handle_pivot, 0.048, Vector3(0.0, 0.57, 0.0), brass, "Pommel", 12)

	# Solid Layer-1 pedestal collider
	_add_box_collider(box_root, Vector3(0.42, 1.26, 0.42), Vector3(0.0, 0.63, 0.0), "LeverCollider")

	return {"root": box_root, "handle": handle_pivot}


static func _local_to_parent(origin: Vector3, yaw_deg: float, local_offset: Vector3) -> Vector3:
	return origin + Basis(Vector3.UP, deg_to_rad(yaw_deg)) * local_offset


# ---------------------------------------------------------------------------
# 1. One-Way Wrought-Iron Gate
# ---------------------------------------------------------------------------

static func build_one_way_iron_gate(
	parent: Node3D,
	pos: Vector3,
	yaw_deg: float,
	shortcut_id: String
) -> Dictionary:
	var root := Node3D.new()
	root.name = "ShortcutGate_%s" % shortcut_id
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)

	var slate := _mat("slate_honed")
	var cream := _mat("linen_cream")
	var iron := _mat("iron_wrought")
	var brass := _mat("brass_antique")

	var clear_w := 2.20
	var half_w := clear_w * 0.5
	var pier_w := 0.44
	var pier_h := 3.15
	var pier_d := 0.54

	# Stone archway piers + plinths + capitals
	for side in [-1.0, 1.0]:
		var px: float = side * (half_w + pier_w * 0.5)
		var tag := "L" if side < 0.0 else "R"
		_add_box(root, Vector3(pier_w + 0.12, 0.28, pier_d + 0.12), Vector3(px, 0.14, 0.0), slate, "Plinth_%s" % tag)
		_add_box(root, Vector3(pier_w, pier_h, pier_d), Vector3(px, pier_h * 0.5, 0.0), slate, "Pier_%s" % tag)
		_add_box(root, Vector3(pier_w + 0.14, 0.18, pier_d + 0.14), Vector3(px, pier_h + 0.09, 0.0), cream, "Capital_%s" % tag)
		_add_box_collider(root, Vector3(pier_w, pier_h + 0.2, pier_d), Vector3(px, (pier_h + 0.2) * 0.5, 0.0), "PierCol_%s" % tag)

	# Segmented stone arch & keystone + top entablature
	var arch_center_y := 2.55
	var arch_r := half_w + 0.16
	var segments := 9
	for i in range(segments):
		var t := (float(i) + 0.5) / float(segments)
		var ang := lerpf(PI, 0.0, t)
		var vx := cos(ang) * arch_r
		var vy := arch_center_y + sin(ang) * (arch_r * 0.62)
		var is_keystone := (i == segments / 2)
		var v_size := Vector3(0.42, 0.42, pier_d + 0.12) if is_keystone else Vector3(0.36, 0.28, pier_d)
		var v_mat := cream if is_keystone else slate
		_add_box(root, v_size, Vector3(vx, vy, 0.0), v_mat, "ArchVoussoir_%d" % i, Vector3(0.0, 0.0, ang - PI * 0.5))

	_add_box(root, Vector3(clear_w + pier_w * 2.0 + 0.24, 0.26, pier_d + 0.16), Vector3(0.0, 3.48, 0.0), slate, "ArchCornice")
	_add_box_collider(root, Vector3(clear_w + pier_w * 2.0, 0.55, pier_d), Vector3(0.0, 3.35, 0.0), "ArchTopCol")

	# Wrought-iron gate leaf (hinged at left pier inner edge, rotates 95 deg on unlock)
	var gate_pivot := Node3D.new()
	gate_pivot.name = "GateLeafPivot"
	gate_pivot.position = Vector3(-half_w + 0.04, 0.0, 0.0)
	root.add_child(gate_pivot)

	var leaf_w := clear_w - 0.08
	var leaf_h := 2.72
	# Outer iron stiles and rails
	_add_box(gate_pivot, Vector3(0.08, leaf_h, 0.08), Vector3(0.04, leaf_h * 0.5, 0.0), iron, "StileHinge")
	_add_box(gate_pivot, Vector3(0.08, leaf_h, 0.08), Vector3(leaf_w - 0.04, leaf_h * 0.5, 0.0), iron, "StileLatch")
	_add_box(gate_pivot, Vector3(leaf_w, 0.10, 0.08), Vector3(leaf_w * 0.5, 0.12, 0.0), iron, "RailBottom")
	_add_box(gate_pivot, Vector3(leaf_w, 0.09, 0.08), Vector3(leaf_w * 0.5, 1.32, 0.0), iron, "RailMid")
	_add_box(gate_pivot, Vector3(leaf_w, 0.10, 0.08), Vector3(leaf_w * 0.5, leaf_h - 0.05, 0.0), iron, "RailTop")

	# Vertical wrought-iron pickets + brass spear finials
	var picket_count := 9
	for i in range(picket_count):
		var px := lerpf(0.22, leaf_w - 0.22, float(i) / float(picket_count - 1))
		_add_cyl(gate_pivot, 0.022, leaf_h - 0.16, Vector3(px, leaf_h * 0.5, 0.0), iron, "Picket_%d" % i, Vector3.ZERO, 10)
		_add_sphere(gate_pivot, 0.038, Vector3(px, leaf_h + 0.04, 0.0), brass, "Finial_%d" % i, 10)

	# Central wrought-iron medallion & brass lock escutcheon + 3 brass strap hinges
	_add_torus(gate_pivot, 0.16, 0.22, Vector3(leaf_w * 0.5, 1.32, 0.0), brass, "CenterRing", Vector3(PI * 0.5, 0.0, 0.0))
	_add_box(gate_pivot, Vector3(0.18, 0.34, 0.11), Vector3(leaf_w - 0.14, 1.18, 0.0), brass, "LockPlate")
	for hy in [0.42, 1.38, 2.34]:
		_add_box(gate_pivot, Vector3(0.26, 0.07, 0.11), Vector3(0.12, hy, 0.0), brass, "StrapHinge_%d" % int(hy * 10.0))

	# Blocking Layer-1 StaticBody3D across the doorway
	var blocker := _add_box_collider(
		root,
		Vector3(clear_w, leaf_h + 0.15, 0.24),
		Vector3(0.0, (leaf_h + 0.15) * 0.5, 0.0),
		"GateBlocker",
		Vector3.ZERO,
		true
	)

	# Far-side (-Z) brass slide-bolt lever box
	var lever_local := Vector3(half_w + 0.14, 0.0, -0.62)
	var lever_info := _build_brass_lever_box(root, lever_local, "FarSideBoltLever", 180.0)
	var lever_node := lever_info["root"] as Node3D
	# Brass bolt bar linking lever box toward the gate latch
	_add_cyl(
		lever_node,
		0.022,
		0.52,
		Vector3(0.0, 1.06, -0.34),
		brass,
		"SlideBoltRod",
		Vector3(PI * 0.5, 0.0, 0.0),
		10
	)

	# Overhead status lamp above keystone
	var lamp := _add_status_lamp(root, Vector3(0.0, 3.82, 0.0), "GateStatusLamp")
	_add_cyl(root, 0.025, 0.24, Vector3(0.0, 3.65, 0.0), iron, "LampStem", Vector3.ZERO, 10)

	var unlock_pos := _local_to_parent(pos, yaw_deg, lever_local + Vector3(0.0, 1.05, 0.0))

	return {
		"root": root,
		"id": shortcut_id,
		"kind": "one_way_iron_gate",
		"unlocked": false,
		"blocker": blocker,
		"moving_part": gate_pivot,
		"lever": lever_node,
		"unlock_pos": unlock_pos,
		"lever_handles": [lever_info["handle"]],
		"status_lamps": [lamp["globe"]],
		"status_lights": [lamp["light"]],
	}


# ---------------------------------------------------------------------------
# 2. Counterweight Drawbridge
# ---------------------------------------------------------------------------

static func build_counterweight_drawbridge(
	parent: Node3D,
	hinge_pos: Vector3,
	yaw_deg: float,
	span_len: float = 6.5,
	width: float = 2.6,
	shortcut_id: String = "drawbridge"
) -> Dictionary:
	var root := Node3D.new()
	root.name = "ShortcutDrawbridge_%s" % shortcut_id
	root.position = hinge_pos
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)

	var slate := _mat("slate_honed")
	var iron := _mat("iron_wrought")
	var brass := _mat("brass_antique")
	var oak := _mat("oak_aged")

	var half_w := width * 0.5
	var tower_x := half_w + 0.36
	var tower_h := 4.4
	var counterweights: Array = []

	# Twin brass pulley towers with suspended iron counterweights
	for side in [-1.0, 1.0]:
		var tx: float = side * tower_x
		var tag := "L" if side < 0.0 else "R"
		_add_box(root, Vector3(0.68, 0.55, 0.78), Vector3(tx, 0.275, 0.0), slate, "TowerPlinth_%s" % tag)
		_add_box(root, Vector3(0.46, tower_h, 0.52), Vector3(tx, tower_h * 0.5, 0.0), iron, "TowerColumn_%s" % tag)
		_add_box(root, Vector3(0.58, 0.22, 0.64), Vector3(tx, tower_h + 0.11, 0.0), brass, "TowerCap_%s" % tag)
		# Overhead brass pulley wheel
		_add_torus(root, 0.24, 0.34, Vector3(tx, tower_h - 0.35, 0.14), brass, "PulleyWheel_%s" % tag, Vector3(0.0, 0.0, PI * 0.5))
		_add_cyl(root, 0.07, 0.42, Vector3(tx, tower_h - 0.35, 0.14), iron, "PulleyAxle_%s" % tag, Vector3(0.0, 0.0, PI * 0.5), 12)
		# Counterweight block hanging behind tower (rises when bridge drops)
		var cw := _add_box(root, Vector3(0.36, 0.85, 0.36), Vector3(tx, 1.25, -0.46), iron, "Counterweight_%s" % tag)
		_add_box(cw, Vector3(0.38, 0.10, 0.38), Vector3(0.0, 0.34, 0.0), brass, "WeightBand")
		counterweights.append(cw)
		# Vertical chain behind tower to counterweight
		_add_cyl(root, 0.025, tower_h - 1.2, Vector3(tx, (tower_h + 0.8) * 0.5, -0.46), iron, "RearChain_%s" % tag, Vector3.ZERO, 8)
		# Solid Layer-1 tower pier collider
		_add_box_collider(root, Vector3(0.64, tower_h + 0.2, 0.74), Vector3(tx, (tower_h + 0.2) * 0.5, 0.0), "TowerCol_%s" % tag)

	# Overhead crossbeam & status lamp
	_add_box(root, Vector3(tower_x * 2.0 + 0.5, 0.30, 0.40), Vector3(0.0, tower_h + 0.28, 0.0), iron, "TowerCrossbeam")
	var top_lamp := _add_status_lamp(root, Vector3(0.0, tower_h + 0.66, 0.0), "BridgeStatusLamp")

	# Heavy hinge axle at y = 0, z = 0
	_add_cyl(root, 0.11, width + 0.4, Vector3(0.0, -0.06, 0.0), brass, "HingeAxle", Vector3(0.0, 0.0, PI * 0.5), 16)

	# Moving bridge deck pivot (initially raised 82 deg upward around -X, flat at 0 deg on unlock)
	var deck_pivot := Node3D.new()
	deck_pivot.name = "DrawbridgeDeckPivot"
	deck_pivot.position = Vector3.ZERO
	deck_pivot.rotation_degrees.x = -82.0
	root.add_child(deck_pivot)

	# Steel-wood bridge deck geometry along +Z from 0 to span_len
	_add_box(deck_pivot, Vector3(width, 0.14, span_len), Vector3(0.0, -0.07, span_len * 0.5), oak, "DeckPlanks")
	for side in [-1.0, 1.0]:
		var sx: float = side * (half_w - 0.08)
		var tag := "L" if side < 0.0 else "R"
		_add_box(deck_pivot, Vector3(0.16, 0.28, span_len), Vector3(sx, -0.06, span_len * 0.5), iron, "Stringer_%s" % tag)
		_add_box(deck_pivot, Vector3(0.10, 0.20, span_len), Vector3(sx, 0.10, span_len * 0.5), iron, "Curb_%s" % tag)
		# Brass chain anchor rings near outer end of bridge
		_add_torus(deck_pivot, 0.08, 0.13, Vector3(sx, 0.24, span_len * 0.72), brass, "ChainRing_%s" % tag, Vector3(0.0, 0.0, PI * 0.5))
		# Diagonal iron tension chain visual attached to deck
		var chain_len := maxf(2.0, span_len * 0.55)
		_add_cyl(
			deck_pivot,
			0.024,
			chain_len,
			Vector3(sx, 1.35, span_len * 0.36),
			iron,
			"DeckChain_%s" % tag,
			Vector3(deg_to_rad(52.0), 0.0, 0.0),
			8
		)

	# Transverse iron cross-ribs & brass tread strips
	var rib_count := maxi(4, int(round(span_len / 0.9)))
	for i in range(rib_count):
		var rz := lerpf(0.35, span_len - 0.35, float(i) / float(maxi(1, rib_count - 1)))
		_add_box(deck_pivot, Vector3(width - 0.18, 0.12, 0.12), Vector3(0.0, -0.16, rz), iron, "CrossRib_%d" % i)
		_add_box(deck_pivot, Vector3(width - 0.28, 0.02, 0.06), Vector3(0.0, 0.01, rz), brass, "BrassStrip_%d" % i)

	# Walkable deck Layer-1 StaticBody3D (inactive while raised, activated on unlock)
	var walkable_body := _add_box_collider(
		deck_pivot,
		Vector3(width, 0.24, span_len),
		Vector3(0.0, -0.12, span_len * 0.5),
		"DeckWalkableCol",
		Vector3.ZERO,
		false
	)

	# Initial chasm blocker while drawbridge is raised vertically
	var blocker := _add_box_collider(
		root,
		Vector3(width, 3.6, 0.45),
		Vector3(0.0, 1.8, 0.22),
		"DrawbridgeBlocker",
		Vector3.ZERO,
		true
	)

	# Far-side counterweight release lever
	var lever_local := Vector3(tower_x + 0.55, 0.0, -0.82)
	var lever_info := _build_brass_lever_box(root, lever_local, "CounterweightLever", 180.0)
	var lever_node := lever_info["root"] as Node3D
	var lever_lamp := _add_status_lamp(lever_node, Vector3(0.0, 1.52, 0.0), "LeverStatusLamp")

	var unlock_pos := _local_to_parent(hinge_pos, yaw_deg, lever_local + Vector3(0.0, 1.05, 0.0))

	return {
		"root": root,
		"id": shortcut_id,
		"kind": "counterweight_drawbridge",
		"unlocked": false,
		"blocker": blocker,
		"moving_part": deck_pivot,
		"lever": lever_node,
		"unlock_pos": unlock_pos,
		"walkable_body": walkable_body,
		"counterweights": counterweights,
		"lever_handles": [lever_info["handle"]],
		"status_lamps": [top_lamp["globe"], lever_lamp["globe"]],
		"status_lights": [top_lamp["light"], lever_lamp["light"]],
	}


# ---------------------------------------------------------------------------
# 3. Kick-Down Folding Copper-Iron Ladder
# ---------------------------------------------------------------------------

static func build_kick_down_ladder(
	parent: Node3D,
	top_pos: Vector3,
	yaw_deg: float,
	drop_h: float = 5.0,
	shortcut_id: String = "ladder"
) -> Dictionary:
	var root := Node3D.new()
	root.name = "ShortcutLadder_%s" % shortcut_id
	root.position = top_pos
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)

	var slate := _mat("slate_honed")
	var iron := _mat("iron_wrought")
	var brass := _mat("brass_antique")
	var copper := _mat_red_copper()

	# Top stone ledge anchor plate
	_add_box(root, Vector3(1.05, 0.14, 0.56), Vector3(0.0, -0.07, -0.14), slate, "LedgeAnchor")
	_add_box(root, Vector3(0.84, 0.06, 0.34), Vector3(0.0, 0.03, -0.08), iron, "IronBasePlate")

	# Prominent red-copper curved hooks over the ledge edge (+Z faces drop-off)
	for side in [-1.0, 1.0]:
		var hx: float = side * 0.28
		var tag := "L" if side < 0.0 else "R"
		_add_cyl(root, 0.032, 0.38, Vector3(hx, 0.18, 0.02), copper, "CopperHookStem_%s" % tag, Vector3.ZERO, 12)
		_add_torus(root, 0.07, 0.11, Vector3(hx, 0.34, 0.12), copper, "CopperHookArch_%s" % tag, Vector3(0.0, 0.0, PI * 0.5))

	# Warm hanging lantern on wrought-iron crook beside top ledge (always warm-lit landmark)
	var crook_x := 0.58
	_add_cyl(root, 0.026, 1.12, Vector3(crook_x, 0.56, -0.10), iron, "LanternPost", Vector3.ZERO, 10)
	_add_box(root, Vector3(0.05, 0.05, 0.34), Vector3(crook_x, 1.10, 0.04), iron, "LanternArm")
	_add_status_lamp(
		root,
		Vector3(crook_x, 0.90, 0.18),
		"TopWarmLantern",
		_mat_lantern_warm(),
		COLOR_LANTERN_WARM,
		1.8,
		5.5
	)

	# Top kick-release lever / foot-latch
	var lever_local := Vector3(-0.56, 0.0, -0.32)
	var lever_info := _build_brass_lever_box(root, lever_local, "KickReleaseLatch", 0.0)
	var lever_node := lever_info["root"] as Node3D
	var top_status := _add_status_lamp(lever_node, Vector3(0.0, 1.52, 0.0), "LadderTopStatusLamp")

	# Moving ladder container (holds StowedCoil initially, swaps to ExtendedLadder on unlock)
	var ladder_root := Node3D.new()
	ladder_root.name = "FoldingLadderAssembly"
	ladder_root.position = Vector3(0.0, 0.0, 0.20)
	root.add_child(ladder_root)

	# Stowed coiled bundle hanging tightly at the top edge
	var stowed := Node3D.new()
	stowed.name = "StowedCoil"
	stowed.visible = true
	ladder_root.add_child(stowed)
	_add_cyl(stowed, 0.22, 0.66, Vector3(0.0, -0.16, 0.06), iron, "RolledBundle", Vector3(0.0, 0.0, PI * 0.5), 14)
	for sx in [-0.20, 0.0, 0.20]:
		_add_torus(stowed, 0.20, 0.24, Vector3(sx, -0.16, 0.06), copper, "CopperStrap_%d" % int((sx + 1.0) * 10.0), Vector3(0.0, 0.0, PI * 0.5))

	# Extended vertical copper-iron ladder reaching down drop_h
	var extended := Node3D.new()
	extended.name = "ExtendedLadder"
	extended.visible = false
	ladder_root.add_child(extended)

	var rail_h := maxf(1.2, drop_h + 0.18)
	var rail_center_y := 0.18 - rail_h * 0.5
	for side in [-1.0, 1.0]:
		var rx: float = side * 0.28
		var tag := "L" if side < 0.0 else "R"
		_add_cyl(extended, 0.028, rail_h, Vector3(rx, rail_center_y, 0.0), iron, "LadderRail_%s" % tag, Vector3.ZERO, 12)
		_add_box(extended, Vector3(0.09, 0.06, 0.14), Vector3(rx, -drop_h + 0.03, -0.02), brass, "FootPad_%s" % tag)

	var rung_spacing := 0.32
	var rung_count := maxi(4, int(floor(drop_h / rung_spacing)))
	for i in range(rung_count):
		var ry := -0.18 - float(i) * rung_spacing
		if ry < -drop_h + 0.16:
			break
		var rung_mat := copper if (i % 3 == 0) else brass
		_add_cyl(extended, 0.020, 0.56, Vector3(0.0, ry, 0.0), rung_mat, "Rung_%d" % i, Vector3(0.0, 0.0, PI * 0.5), 10)

	# Wall standoff brackets every ~1.6m
	var standoff_y := -1.2
	var s_idx := 0
	while standoff_y > -drop_h + 0.4:
		for side in [-1.0, 1.0]:
			_add_box(extended, Vector3(0.05, 0.05, 0.22), Vector3(side * 0.28, standoff_y, -0.11), iron, "Standoff_%d_%d" % [s_idx, int(side + 2.0)])
		standoff_y -= 1.6
		s_idx += 1

	# Bottom guide lamp post at y = -drop_h (dim/off until ladder is kicked down)
	var bottom_post_pos := Vector3(0.56, -drop_h, 0.24)
	_add_cyl(root, 0.05, 0.72, bottom_post_pos + Vector3(0.0, 0.36, 0.0), iron, "BottomGuidePost", Vector3.ZERO, 12)
	var bottom_lamp := _add_status_lamp(
		root,
		bottom_post_pos + Vector3(0.0, 0.86, 0.0),
		"BottomGuideLamp",
		_mat_lantern_off(),
		COLOR_UNLOCKED_GOLD,
		0.0,
		5.5
	)

	# Blocker at stowed top edge (disabled on unlock)
	var blocker := _add_box_collider(
		root,
		Vector3(0.82, 0.72, 0.32),
		Vector3(0.0, 0.20, 0.16),
		"LadderStowedBlocker",
		Vector3.ZERO,
		true
	)

	# Extended climbable/solid Layer-1 StaticBody3D along the deployed ladder (activated on unlock)
	var ladder_body := _add_box_collider(
		ladder_root,
		Vector3(0.68, rail_h, 0.18),
		Vector3(0.0, rail_center_y, 0.0),
		"LadderExtendedCol",
		Vector3.ZERO,
		false
	)

	var unlock_pos := _local_to_parent(top_pos, yaw_deg, lever_local + Vector3(0.0, 1.05, 0.0))

	return {
		"root": root,
		"id": shortcut_id,
		"kind": "kick_down_ladder",
		"unlocked": false,
		"blocker": blocker,
		"moving_part": ladder_root,
		"lever": lever_node,
		"unlock_pos": unlock_pos,
		"drop_h": drop_h,
		"stowed_node": stowed,
		"extended_node": extended,
		"walkable_body": ladder_body,
		"lever_handles": [lever_info["handle"]],
		"status_lamps": [top_status["globe"]],
		"status_lights": [top_status["light"]],
		"bottom_lamp": bottom_lamp["globe"],
		"bottom_light": bottom_lamp["light"],
	}


# ---------------------------------------------------------------------------
# 4. Multi-Floor Circular Wrought-Iron Shortcut Lift & Call Levers
# ---------------------------------------------------------------------------

static func build_shortcut_lift_call(
	parent: Node3D,
	shaft_pos: Vector3,
	y_min: float,
	y_max: float,
	shortcut_id: String = "lift"
) -> Dictionary:
	var root := Node3D.new()
	root.name = "ShortcutLift_%s" % shortcut_id
	root.position = Vector3(shaft_pos.x, 0.0, shaft_pos.z)
	parent.add_child(root)

	var slate := _mat("slate_honed")
	var iron := _mat("iron_wrought")
	var brass := _mat("brass_antique")
	var oak := _mat("oak_aged")
	var walnut := _mat("walnut_varnish")

	var low_y := minf(y_min, y_max)
	var high_y := maxf(y_min, y_max)
	var shaft_r := 1.48
	var cab_r := 1.28
	var shaft_top_y := high_y + 3.15
	var shaft_h := maxf(3.6, shaft_top_y - low_y)
	var shaft_mid_y := low_y + shaft_h * 0.5

	# Stone landing thresholds at bottom and top (solid Layer-1 floors)
	for floor_y in [low_y, high_y]:
		var ftag := "Low" if is_equal_approx(floor_y, low_y) else "High"
		_add_box(root, Vector3(2.2, 0.18, 0.72), Vector3(0.0, floor_y - 0.09, shaft_r + 0.30), slate, "Landing_%s" % ftag)
		_add_box_collider(root, Vector3(2.2, 0.18, 0.72), Vector3(0.0, floor_y - 0.09, shaft_r + 0.30), "LandingCol_%s" % ftag)

	# 6 vertical wrought-iron guide columns around circular shaft (leaving +Z doorway open)
	var col_angles_deg := [38.0, 92.0, 146.0, 214.0, 268.0, 322.0]
	for i in range(col_angles_deg.size()):
		var ang := deg_to_rad(col_angles_deg[i])
		var cx := sin(ang) * shaft_r
		var cz := cos(ang) * shaft_r
		_add_cyl(root, 0.065, shaft_h, Vector3(cx, shaft_mid_y, cz), iron, "ShaftCol_%d" % i, Vector3.ZERO, 12)
		_add_cyl(root, 0.095, 0.14, Vector3(cx, low_y + 0.07, cz), brass, "ShaftColBase_%d" % i, Vector3.ZERO, 12)

	# Horizontal iron shaft hoops every 1.65m + overhead crown & brass hoist wheel
	var hoop_y := low_y + 0.25
	var h_idx := 0
	while hoop_y <= shaft_top_y:
		_add_torus(root, shaft_r - 0.04, shaft_r + 0.04, Vector3(0.0, hoop_y, 0.0), iron, "ShaftHoop_%d" % h_idx)
		hoop_y += 1.65
		h_idx += 1

	_add_torus(root, shaft_r - 0.08, shaft_r + 0.08, Vector3(0.0, shaft_top_y, 0.0), brass, "ShaftCrownRing")
	_add_box(root, Vector3(shaft_r * 2.0, 0.16, 0.18), Vector3(0.0, shaft_top_y + 0.12, 0.0), iron, "CrownBeamX")
	_add_box(root, Vector3(0.18, 0.16, shaft_r * 2.0), Vector3(0.0, shaft_top_y + 0.12, 0.0), iron, "CrownBeamZ")
	_add_torus(root, 0.26, 0.36, Vector3(0.0, shaft_top_y + 0.36, 0.0), brass, "HoistSheave", Vector3(PI * 0.5, 0.0, 0.0))
	# Central hoist cable
	_add_cyl(root, 0.022, shaft_h, Vector3(0.0, shaft_mid_y, 0.0), iron, "HoistCable", Vector3.ZERO, 8)

	# Layer-1 StaticBody3D perimeter cage walls on the back/sides (5 chords, +Z front remains open)
	var wall_angles_deg := [65.0, 119.0, 180.0, 241.0, 295.0]
	for i in range(wall_angles_deg.size()):
		var ang := deg_to_rad(wall_angles_deg[i])
		var wx := sin(ang) * (shaft_r + 0.06)
		var wz := cos(ang) * (shaft_r + 0.06)
		_add_box_collider(
			root,
			Vector3(1.38, shaft_h, 0.14),
			Vector3(wx, shaft_mid_y, wz),
			"ShaftWallCol_%d" % i,
			Vector3(0.0, ang, 0.0),
			true
		)

	# Lift Cabin / Platform (moving_part): starts parked at high_y until unlocked
	var cabin := Node3D.new()
	cabin.name = "LiftCabin"
	cabin.position = Vector3(0.0, high_y, 0.0)
	root.add_child(cabin)

	_add_cyl(cabin, cab_r, 0.16, Vector3(0.0, -0.08, 0.0), oak, "CabinFloor", Vector3.ZERO, 24)
	_add_torus(cabin, cab_r - 0.06, cab_r + 0.04, Vector3(0.0, 0.0, 0.0), walnut, "CabinFloorRim")
	_add_cyl_collider(cabin, cab_r, 0.18, Vector3(0.0, -0.09, 0.0), "CabinFloorCol", true)

	# Ornate Belle Epoque cabin railing posts & canopy ring
	for i in range(col_angles_deg.size()):
		var ang := deg_to_rad(col_angles_deg[i])
		var px := sin(ang) * (cab_r - 0.08)
		var pz := cos(ang) * (cab_r - 0.08)
		_add_cyl(cabin, 0.026, 2.35, Vector3(px, 1.175, pz), iron, "CabPost_%d" % i, Vector3.ZERO, 10)
		_add_sphere(cabin, 0.044, Vector3(px, 1.05, pz), brass, "CabKnob_%d" % i, 10)
	_add_torus(cabin, cab_r - 0.12, cab_r - 0.04, Vector3(0.0, 1.05, 0.0), brass, "CabHandrail")
	_add_torus(cabin, cab_r - 0.12, cab_r - 0.04, Vector3(0.0, 2.35, 0.0), iron, "CabCanopyRing")
	_add_status_lamp(cabin, Vector3(0.0, 2.48, 0.0), "CabinCeilingLantern", _mat_lantern_warm(), COLOR_LANTERN_WARM, 1.4, 4.2)

	# Lower shaft entrance barrier (scissor gate mesh + Layer-1 StaticBody3D blocker)
	var gate_visual := Node3D.new()
	gate_visual.name = "LowerShaftBarrierVisual"
	gate_visual.position = Vector3(0.0, low_y, shaft_r - 0.04)
	root.add_child(gate_visual)
	_add_box(gate_visual, Vector3(1.56, 0.08, 0.08), Vector3(0.0, 0.10, 0.0), iron, "BarrierBottom")
	_add_box(gate_visual, Vector3(1.56, 0.08, 0.08), Vector3(0.0, 2.25, 0.0), iron, "BarrierTop")
	for i in range(7):
		var bx := lerpf(-0.68, 0.68, float(i) / 6.0)
		_add_cyl(gate_visual, 0.018, 2.15, Vector3(bx, 1.18, 0.0), iron, "BarrierBar_%d" % i, Vector3.ZERO, 8)

	var blocker := _add_box_collider(
		root,
		Vector3(1.64, 2.45, 0.22),
		Vector3(0.0, low_y + 1.225, shaft_r),
		"LiftLowerBlocker",
		Vector3.ZERO,
		true
	)

	# Bottom & Top brass call levers with status lamps
	var bot_lever_local := Vector3(1.58, low_y, 1.24)
	var top_lever_local := Vector3(1.58, high_y, 1.24)

	var bot_lever_info := _build_brass_lever_box(root, bot_lever_local, "BottomCallLever", 0.0)
	var bot_lamp := _add_status_lamp(bot_lever_info["root"] as Node3D, Vector3(0.0, 1.52, 0.0), "BottomCallStatusLamp")

	var top_lever_info := _build_brass_lever_box(root, top_lever_local, "TopUnlockCallLever", 0.0)
	var top_lever_node := top_lever_info["root"] as Node3D
	var top_lamp := _add_status_lamp(top_lever_node, Vector3(0.0, 1.52, 0.0), "TopCallStatusLamp")

	var unlock_pos := Vector3(shaft_pos.x, 0.0, shaft_pos.z) + top_lever_local + Vector3(0.0, 1.05, 0.0)

	return {
		"root": root,
		"id": shortcut_id,
		"kind": "shortcut_lift_call",
		"unlocked": false,
		"blocker": blocker,
		"moving_part": cabin,
		"lever": top_lever_node,
		"unlock_pos": unlock_pos,
		"y_min": low_y,
		"y_max": high_y,
		"barrier_visual": gate_visual,
		"bottom_lever": bot_lever_info["root"],
		"lever_handles": [bot_lever_info["handle"], top_lever_info["handle"]],
		"status_lamps": [bot_lamp["globe"], top_lamp["globe"]],
		"status_lights": [bot_lamp["light"], top_lamp["light"]],
	}


# ---------------------------------------------------------------------------
# Unified Unlock Controller
# ---------------------------------------------------------------------------

static func unlock_shortcut(entry: Dictionary) -> void:
	if entry.is_empty():
		return
	if bool(entry.get("unlocked", false)):
		return

	entry["unlocked"] = true

	var kind := String(entry.get("kind", ""))
	var blocker := entry.get("blocker") as StaticBody3D
	var moving_part := entry.get("moving_part") as Node3D

	# 1. Disable initial blocking collider
	if blocker != null:
		_set_body_enabled(blocker, false)

	# 2. Throw all associated brass lever handles
	for h in entry.get("lever_handles", []):
		if h is Node3D:
			(h as Node3D).rotation_degrees.x = 32.0

	# 3. Switch all status lamps from warm red to emerald green / golden bright
	var unlocked_mat := _mat_status_unlocked()
	for g in entry.get("status_lamps", []):
		if g is MeshInstance3D:
			(g as MeshInstance3D).material_override = unlocked_mat
	for l in entry.get("status_lights", []):
		if l is OmniLight3D:
			var light := l as OmniLight3D
			light.light_color = COLOR_UNLOCKED_EMERALD
			light.light_energy = 2.4

	# 4. Execute shortcut-specific mechanical transformation
	match kind:
		"one_way_iron_gate":
			if moving_part != null:
				moving_part.rotation_degrees.y = 95.0

		"counterweight_drawbridge":
			if moving_part != null:
				moving_part.rotation_degrees.x = 0.0
			var walkable := entry.get("walkable_body") as StaticBody3D
			if walkable != null:
				_set_body_enabled(walkable, true)
			for cw in entry.get("counterweights", []):
				if cw is Node3D:
					(cw as Node3D).position.y = 3.05

		"kick_down_ladder":
			var stowed := entry.get("stowed_node") as Node3D
			if stowed != null:
				stowed.visible = false
			var extended := entry.get("extended_node") as Node3D
			if extended != null:
				extended.visible = true
			var ladder_body := entry.get("walkable_body") as StaticBody3D
			if ladder_body != null:
				_set_body_enabled(ladder_body, true)
			var bottom_globe := entry.get("bottom_lamp") as MeshInstance3D
			if bottom_globe != null:
				bottom_globe.material_override = _mat_status_gold()
			var bottom_light := entry.get("bottom_light") as OmniLight3D
			if bottom_light != null:
				bottom_light.light_color = COLOR_UNLOCKED_GOLD
				bottom_light.light_energy = 2.4

		"shortcut_lift_call":
			var barrier_vis := entry.get("barrier_visual") as Node3D
			if barrier_vis != null:
				barrier_vis.visible = false
			if moving_part != null:
				moving_part.position.y = float(entry.get("y_min", moving_part.position.y))


static func move_lift_to_floor(entry: Dictionary, to_top: bool) -> void:
	if entry.is_empty() or not bool(entry.get("unlocked", false)):
		return
	if String(entry.get("kind", "")) != "shortcut_lift_call":
		return
	var cabin := entry.get("moving_part") as Node3D
	if cabin == null:
		return
	cabin.position.y = float(entry.get("y_max", cabin.position.y)) if to_top else float(entry.get("y_min", cabin.position.y))
