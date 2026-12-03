@tool
extends RefCounted
## Declarative ArchBuilder assembly of Notre-Dame de Paris.
## Instantiates the 11 parametric RecipeCathedral* pieces via ComponentFactory
## from world/building/catalog.json, groups them into 4 StructureAssembly3D
## sub-assemblies with exposed parameters, and packs the complete LevelStructure3D
## into a caller-supplied PackedScene path.

const ComponentFactory := preload("res://world/building/recipes/Shared/ComponentFactory.gd")
const LevelStructureScript := preload("res://world/structure/LevelStructure3D.gd")
const StructureAssemblyScript := preload("res://world/structure/StructureAssembly3D.gd")
const LevelAnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const SmartFloorScript := preload("res://world/building/recipes/Floors/SmartFloorZone3D.gd")



static func _catalog_index() -> Dictionary:
	var catalog := ComponentFactory.load_catalog()
	var index := {}
	for entry in catalog.get("items", []):
		if entry is Dictionary and entry.has("id"):
			index[str(entry.id)] = entry
	return index


static func _spawn(index: Dictionary, id: String, node_name: String, pos: Vector3, rot_y: float, overrides: Dictionary, parent: Node3D) -> Node3D:
	var entry: Dictionary = index.get(id, {})
	if entry.is_empty():
		push_error("NotreDameAssembly: missing catalog entry '%s'" % id)
		return null
	var node := ComponentFactory.create_entry(entry, overrides)
	if node == null:
		return null
	node.name = node_name
	node.position = pos
	node.rotation = Vector3(0.0, rot_y, 0.0)
	parent.add_child(node)
	return node


static func _make_assembly(name_str: String, parent: Node3D) -> Node3D:
	var asm := StructureAssemblyScript.new() as Node3D
	asm.name = name_str
	parent.add_child(asm)
	return asm


static func _make_anchor(name_str: String, anchor_id: String, pos: Vector3, parent: Node3D) -> Node3D:
	var a := LevelAnchorScript.new() as Node3D
	a.name = name_str
	a.set("anchor_id", anchor_id)
	a.position = pos
	parent.add_child(a)
	return a


static func build_cathedral_structure() -> Node3D:
	var idx := _catalog_index()
	var root := LevelStructureScript.new() as Node3D
	root.name = "NotreDameCathedralStructure"
	root.set("template_id", "notre_dame_cathedral")
	root.set("room_label", "Notre-Dame de Paris")

	# Base Cathedral Floor Footprint (SmartFloorZone3D in Godot XZ plan)
	var floors := Node3D.new()
	floors.name = "Floors"
	root.add_child(floors)
	var floor_zone := SmartFloorScript.new() as Node3D
	floor_zone.name = "CathedralFloor"
	var floor_poly := PackedVector2Array([
		Vector2(-67.0, -24.0),
		Vector2(31.0, -24.0),
	])
	for i in range(1, 10):
		var a := -PI * 0.5 + PI * float(i) / 10.0
		floor_poly.append(Vector2(31.0 + 23.0 * cos(a), 23.5 * sin(a)))
	floor_poly.append(Vector2(31.0, 24.0))
	floor_poly.append(Vector2(-67.0, 24.0))
	floor_zone.set("polygon", floor_poly)
	floor_zone.set("floor_thickness", 0.20)
	floor_zone.set("show_grid", false)
	floors.add_child(floor_zone)

	# ── 1. West Facade & Twin Bell Towers Sub-Assembly ────────────────────────
	var west := _make_assembly("WestFacadeAssembly", root)
	# Three asymmetric West Portals facing West (-X => rot_y = -PI/2)
	_spawn(idx, "RecipeCathedralPortalBay", "Portal_LastJudgment_Center",
		Vector3(-65.4, 0.0, 0.61), -PI * 0.5,
		{"span": 12.6, "height": 19.8, "depth": 3.2, "orders": 6, "has_gable": false, "door_width": 4.9, "door_height": 5.2}, west)
	_spawn(idx, "RecipeCathedralPortalBay", "Portal_Virgin_North",
		Vector3(-65.4, 0.0, -14.30), -PI * 0.5,
		{"span": 11.6, "height": 19.8, "depth": 3.0, "orders": 5, "has_gable": true, "door_width": 4.0, "door_height": 4.6}, west)
	_spawn(idx, "RecipeCathedralPortalBay", "Portal_StAnne_South",
		Vector3(-65.4, 0.0, 14.90), -PI * 0.5,
		{"span": 11.0, "height": 19.8, "depth": 3.0, "orders": 5, "has_gable": false, "door_width": 3.9, "door_height": 4.6}, west)
	# Gallery of Kings (28 statues at Y = 20.0 m)
	_spawn(idx, "RecipeCathedralKingsGallery", "GalleryOfKings",
		Vector3(-65.6, 20.0, 0.0), -PI * 0.5,
		{"width": 43.5, "height": 4.6, "depth": 2.6, "statue_count": 28, "has_balustrade": true}, west)
	# West Rose Window Tier (4 continuous buttresses, 9.6m upright Rose, twin lancets & flank walls)
	_spawn(idx, "RecipeCathedralWestRoseTier", "WestRoseTier",
		Vector3(-65.6, 24.6, 0.0), -PI * 0.5,
		{"width": 43.5, "tier_height": 15.0, "rose_radius": 4.8, "flank_depth": 12.0}, west)
	# Grand Gallery & Chimera Parapet (Y = 39.5 -> 45.0 m)
	_spawn(idx, "RecipeCathedralGrandGallery", "GrandGallery",
		Vector3(-65.6, 39.5, 0.0), -PI * 0.5,
		{"width": 43.5, "depth": 3.0, "height": 5.5, "bay_count": 24, "has_chimeras": true}, west)
	# Asymmetric North (14.91 m) & South (13.69 m) Twin Bell Towers (Y = 45.0 -> 69.0 m)
	_spawn(idx, "RecipeCathedralBellTower", "NorthBellTower",
		Vector3(-61.0, 45.0, -14.30), -PI * 0.5,
		{"width": 14.91, "depth": 11.4, "height": 24.0, "louver_count": 12, "pinnacle_height": 3.2}, west)
	_spawn(idx, "RecipeCathedralBellTower", "SouthBellTower",
		Vector3(-61.0, 45.0, 14.90), -PI * 0.5,
		{"width": 13.69, "depth": 11.4, "height": 24.0, "louver_count": 12, "pinnacle_height": 3.2}, west)
	# Interior West Grand Organ facing East (+X => rot_y = +PI/2)
	_spawn(idx, "RecipeCathedralGrandOrgan", "WestGrandOrgan",
		Vector3(-63.2, 11.5, 0.0), PI * 0.5,
		{"width": 10.0, "height": 13.5, "depth": 4.2, "tower_count": 5}, west)
	west.expose("tower_height", "NorthBellTower", "height")
	west.expose("tower_height", "SouthBellTower", "height")

	# ── 2. Nave, Double Aisles & Sexpartite Vaults Sub-Assembly ───────────────
	var nave := _make_assembly("NaveAssembly", root)
	for i in 4:
		var cx := -49.0 + float(i) * 12.0
		var bname := "NaveSexpartiteBay_%d" % (i + 1)
		_spawn(idx, "RecipeCathedralNaveBay", bname,
			Vector3(cx, 0.0, 0.0), 0.0,
			{"bay_length": 12.0, "nave_width": 13.0, "aisle_width": 5.9, "vault_height": 33.0, "include_pews": true}, nave)
		nave.expose("vault_height", bname, "vault_height")

	# ── 3. Crossing, Transept 13.1 m Rose Facades & 96 m Spire Sub-Assembly ───
	var transept := _make_assembly("TranseptSpireAssembly", root)
	_spawn(idx, "RecipeCathedralCrossingBay", "CrossingAndHighAltar",
		Vector3(0.0, 0.0, 0.0), 0.0,
		{"width": 14.0, "length": 13.0, "vault_height": 33.0, "include_altar": true}, transept)
	# South Transept Facade (Z = +23.8 m, facing South +Z => rot_y = 0)
	_spawn(idx, "RecipeCathedralTranseptFacade", "SouthTranseptRoseFacade",
		Vector3(0.0, 0.0, 23.8), 0.0,
		{"width": 14.5, "height": 34.0, "rose_radius": 6.55, "gable_height": 11.0}, transept)
	# North Transept Facade (Z = -23.8 m, facing North -Z => rot_y = PI)
	_spawn(idx, "RecipeCathedralTranseptFacade", "NorthTranseptRoseFacade",
		Vector3(0.0, 0.0, -23.8), PI,
		{"width": 14.5, "height": 34.0, "rose_radius": 6.55, "gable_height": 11.0}, transept)
	# Viollet-le-Duc 96 m Crossing Spire (mounted at roof ridge Y = 42.0 m)
	_spawn(idx, "RecipeCathedralCrossingSpire", "ViolletLeDucSpire",
		Vector3(0.0, 42.0, 0.0), 0.0,
		{"base_width": 7.6, "spire_height": 54.0, "stage_count": 2, "include_apostles": true}, transept)
	transept.expose("spire_height", "ViolletLeDucSpire", "spire_height")
	transept.expose("rose_radius", "SouthTranseptRoseFacade", "rose_radius")
	transept.expose("rose_radius", "NorthTranseptRoseFacade", "rose_radius")

	# ── 4. Choir, Semicircular Apse & Flying Buttresses Sub-Assembly ──────────
	var east := _make_assembly("ChoirApseButtressAssembly", root)
	# 4 Choir Straight Bays (2 double-bays: X in [+7, +31])
	for i in 2:
		var cx := 13.0 + float(i) * 12.0
		_spawn(idx, "RecipeCathedralNaveBay", "ChoirSexpartiteBay_%d" % (i + 1),
			Vector3(cx, 0.0, 0.0), 0.0,
			{"bay_length": 12.0, "nave_width": 13.0, "aisle_width": 5.9, "vault_height": 33.0, "include_pews": false}, east)
	# Semicircular Apse / Chevet centered at X = +31.0
	_spawn(idx, "RecipeCathedralApseChevet", "ApseChevet",
		Vector3(31.0, 0.0, 0.0), 0.0,
		{"inner_radius": 6.5, "outer_radius": 23.0, "vault_height": 33.0, "segments": 5, "include_golden_cross": true}, east)
	# 7 Radial Single-Span 15 m Chevet Flying Buttresses around Apse
	for deg: float in [-72.0, -36.0, 0.0, 36.0, 72.0]:
		var rad := deg_to_rad(deg)
		var px := 31.0 + 6.8 * cos(rad)
		var pz := -6.8 * sin(rad)
		_spawn(idx, "RecipeCathedralFlyingButtress", "ChevetButtress_%d" % int(deg + 90.0),
			Vector3(px, 0.0, pz), rad,
			{"span": 15.2, "pier_height": 28.0, "spring_height": 22.0, "target_height": 32.0, "double_tier": false, "pinnacle_height": 8.5}, east)
	# Double-Tier Flying Buttresses along Nave & Choir North/South flanks
	var flank_xs: Array[float] = [-49.0, -43.0, -37.0, -31.0, -25.0, -19.0, -13.0, 13.0, 19.0, 25.0, 31.0]
	for x_pos in flank_xs:
		_spawn(idx, "RecipeCathedralFlyingButtress", "Buttress_S_%d" % int(x_pos + 100.0),
			Vector3(x_pos, 0.0, 6.8), -PI * 0.5,
			{"span": 16.0, "pier_height": 28.0, "spring_height": 21.5, "target_height": 31.8, "double_tier": true, "pinnacle_height": 8.0}, east)
		_spawn(idx, "RecipeCathedralFlyingButtress", "Buttress_N_%d" % int(x_pos + 100.0),
			Vector3(x_pos, 0.0, -6.8), PI * 0.5,
			{"span": 16.0, "pier_height": 28.0, "spring_height": 21.5, "target_height": 31.8, "double_tier": true, "pinnacle_height": 8.0}, east)

	# Key Navigation / Gameplay Anchors
	var anchors := Node3D.new()
	anchors.name = "Anchors"
	root.add_child(anchors)
	_make_anchor("Anchor_WestEntrance", "spawn", Vector3(-58.0, 0.0, 0.0), anchors)
	_make_anchor("Anchor_HighAltar", "high_altar", Vector3(0.0, 0.0, 0.0), anchors)
	_make_anchor("Anchor_ApseSanctuary", "apse_sanctuary", Vector3(35.0, 0.0, 0.0), anchors)

	return root


static func _set_owner_recursive(node: Node, owner_root: Node) -> void:
	for child in node.get_children():
		if child.name == "Generated":
			continue
		child.owner = owner_root
		_set_owner_recursive(child, owner_root)


static func save_scene(path: String) -> Error:
	var root := build_cathedral_structure()
	_set_owner_recursive(root, root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	root.free()
	if err != OK:
		push_error("NotreDameAssembly: failed to pack scene (%d)" % err)
		return err
	return ResourceSaver.save(packed, path)
