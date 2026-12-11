@tool
class_name GothicArchitecturalShell3D
extends "res://world/structure/StructurePiece3D.gd"
## Complete 360-degree architectural exterior shell for Gothic structures
## (notre_dame_cathedral and public_nave): foundation plinth, thick exterior cladding walls,
## pitched outer roof / vault caps, and portal / end-wall seals with no single-sided gaps.

@export_enum("notre_dame_cathedral", "public_nave") var shell_profile: int = 0:
	set(v):
		shell_profile = v
		shape_changed()
@export_range(1, 32) var count: int = 6:
	set(v):
		count = maxi(1, v)
		shape_changed()
@export_range(1.0, 20.0, 0.1) var spacing: float = 4.0:
	set(v):
		spacing = maxf(1.0, v)
		shape_changed()
@export var seed: int = 17:
	set(v):
		seed = v
		mesh_changed()
@export var part_scene: PackedScene:
	set(v):
		part_scene = v
		mesh_changed()

@export_group("Shell Dimensions")
@export_range(0.15, 2.5, 0.05) var wall_thickness: float = 0.55:
	set(v):
		wall_thickness = maxf(0.15, v)
		shape_changed()
@export_range(0.2, 4.0, 0.05) var plinth_depth: float = 1.0:
	set(v):
		plinth_depth = maxf(0.2, v)
		shape_changed()
@export_range(1.0, 16.0, 0.1) var roof_pitch_height: float = 4.2:
	set(v):
		roof_pitch_height = maxf(1.0, v)
		shape_changed()

@export_group("Palette")
@export var wall_color: Color = Color(0.32, 0.36, 0.42, 1.0):
	set(v):
		wall_color = v
		mesh_changed()
@export var roof_color: Color = Color(0.18, 0.21, 0.26, 1.0):
	set(v):
		roof_color = v
		mesh_changed()
@export var plinth_color: Color = Color(0.22, 0.25, 0.30, 1.0):
	set(v):
		plinth_color = v
		mesh_changed()
@export var with_collision: bool = true:
	set(v):
		with_collision = v
		mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [shell_profile, count, spacing, wall_thickness, plinth_depth, roof_pitch_height]

func plan_outline() -> PackedVector2Array:
	if shell_profile == 0:
		return PackedVector2Array([
			to_plan(Vector3(-68.5, 0.0, -25.5)),
			to_plan(Vector3(56.5, 0.0, -25.5)),
			to_plan(Vector3(56.5, 0.0, 25.5)),
			to_plan(Vector3(-68.5, 0.0, 25.5)),
		])
	return PackedVector2Array([
		to_plan(Vector3(1.2, 0.0, 4.2)),
		to_plan(Vector3(30.8, 0.0, 4.2)),
		to_plan(Vector3(30.8, 0.0, 25.8)),
		to_plan(Vector3(1.2, 0.0, 25.8)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var m_wall := _make_stone_mat(wall_color, 0.88)
	var m_roof := _make_stone_mat(roof_color, 0.72)
	var m_plinth := _make_stone_mat(plinth_color, 0.90)

	if shell_profile == 0:
		_build_notre_dame_shell(m_wall, m_roof, m_plinth)
	else:
		_build_public_nave_shell(m_wall, m_roof, m_plinth)

func _build_notre_dame_shell(m_wall: Material, m_roof: Material, m_plinth: Material) -> void:
	var plinth_group := _make_group("FoundationPlinth")
	var pd := maxf(plinth_depth, 2.2)
	_add_box(plinth_group, "PlinthMain", Vector3(-18.0, -pd * 0.5, 0.0), Vector3(101.0, pd, 51.0), m_plinth)
	var apse_plinth := MeshInstance3D.new()
	apse_plinth.name = "PlinthApse"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 25.5
	cyl.bottom_radius = 26.2
	cyl.height = pd
	cyl.radial_segments = 24
	apse_plinth.mesh = cyl
	apse_plinth.position = Vector3(31.0, -pd * 0.5, 0.0)
	apse_plinth.material_override = m_plinth
	plinth_group.add_child(apse_plinth)
	_attach_cylinder_collider(apse_plinth, maxf(cyl.top_radius, cyl.bottom_radius), cyl.height)

	var walls_group := _make_group("OuterCladdingWalls")
	var wt := maxf(wall_thickness, 0.85)
	# North & South aisle outer cladding (nave section X=-65..-7.5, choir X=7.5..31.0)
	_add_box(walls_group, "NaveOuterWallNorth", Vector3(-36.25, 11.5, -24.1), Vector3(57.5, 23.0, wt), m_wall)
	_add_box(walls_group, "NaveOuterWallSouth", Vector3(-36.25, 11.5, 24.1), Vector3(57.5, 23.0, wt), m_wall)
	_add_box(walls_group, "ChoirOuterWallNorth", Vector3(19.25, 11.5, -24.1), Vector3(23.5, 23.0, wt), m_wall)
	_add_box(walls_group, "ChoirOuterWallSouth", Vector3(19.25, 11.5, 24.1), Vector3(23.5, 23.0, wt), m_wall)
	# Upper clerestory outer backing walls along nave and choir
	_add_box(walls_group, "ClerestoryShellNorth", Vector3(-36.25, 28.5, -6.95), Vector3(57.5, 13.0, wt), m_wall)
	_add_box(walls_group, "ClerestoryShellSouth", Vector3(-36.25, 28.5, 6.95), Vector3(57.5, 13.0, wt), m_wall)
	_add_box(walls_group, "ChoirClerestoryShellNorth", Vector3(19.25, 28.5, -6.95), Vector3(23.5, 13.0, wt), m_wall)
	_add_box(walls_group, "ChoirClerestoryShellSouth", Vector3(19.25, 28.5, 6.95), Vector3(23.5, 13.0, wt), m_wall)
	# Transept side return walls (East/West flanks of North & South transept arms)
	for sx in [-7.35, 7.35]:
		var side_tag := "W" if sx < 0.0 else "E"
		_add_box(walls_group, "TranseptFlankN_%s" % side_tag, Vector3(sx, 17.5, -15.6), Vector3(wt, 35.0, 16.8), m_wall)
		_add_box(walls_group, "TranseptFlankS_%s" % side_tag, Vector3(sx, 17.5, 15.6), Vector3(wt, 35.0, 16.8), m_wall)
	# Apse semicircular outer masonry drum segments
	var segs := maxi(count, 8)
	var apse_r := 23.6
	for i in segs:
		var a0 := -PI * 0.5 + PI * float(i) / float(segs)
		var a1 := -PI * 0.5 + PI * float(i + 1) / float(segs)
		var am := 0.5 * (a0 + a1)
		var seg_len := 2.0 * apse_r * sin(0.5 * (a1 - a0)) + wt * 0.6
		var seg_pos := Vector3(31.0 + cos(am) * apse_r, 11.5, sin(am) * apse_r)
		var seg := _add_box(walls_group, "ApseShellSeg_%d" % i, seg_pos, Vector3(wt, 23.0, seg_len), m_wall)
		seg.rotation.y = -am

	var roof_group := _make_group("OuterRoofShell")
	var rh := maxf(roof_pitch_height, 9.5)
	# Main nave-to-choir high pitched roof
	_add_prism(roof_group, "MainRidgeRoof", Vector3(-16.0, 34.5 + rh * 0.5, 0.0), Vector3(14.8, rh, 95.0), PI * 0.5, m_roof)
	# Transept cross ridge roof
	_add_prism(roof_group, "TranseptRidgeRoof", Vector3(0.0, 34.5 + rh * 0.5, 0.0), Vector3(14.8, rh, 48.2), 0.0, m_roof)
	# Side aisle outer roof decks (closing nave & choir aisle tops)
	_add_box(roof_group, "AisleRoofNaveN", Vector3(-36.25, 22.8, -15.5), Vector3(58.0, 1.2, 17.5), m_roof)
	_add_box(roof_group, "AisleRoofNaveS", Vector3(-36.25, 22.8, 15.5), Vector3(58.0, 1.2, 17.5), m_roof)
	_add_box(roof_group, "AisleRoofChoirN", Vector3(19.25, 22.8, -15.5), Vector3(24.0, 1.2, 17.5), m_roof)
	_add_box(roof_group, "AisleRoofChoirS", Vector3(19.25, 22.8, 15.5), Vector3(24.0, 1.2, 17.5), m_roof)
	# Apse conical roof cap & ambulatory roof disk
	var apse_cap := MeshInstance3D.new()
	apse_cap.name = "ApseConicalRoof"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.2
	cone.bottom_radius = 7.8
	cone.height = rh
	cone.radial_segments = 16
	apse_cap.mesh = cone
	apse_cap.position = Vector3(31.0, 34.5 + rh * 0.5, 0.0)
	apse_cap.material_override = m_roof
	roof_group.add_child(apse_cap)
	_attach_cylinder_collider(apse_cap, maxf(cone.top_radius, cone.bottom_radius), cone.height)
	var amb_roof := MeshInstance3D.new()
	amb_roof.name = "ApseAmbulatoryRoof"
	var amb := CylinderMesh.new()
	amb.top_radius = 24.2
	amb.bottom_radius = 24.6
	amb.height = 1.2
	amb.radial_segments = 24
	amb_roof.mesh = amb
	amb_roof.position = Vector3(31.0, 22.8, 0.0)
	amb_roof.material_override = m_roof
	roof_group.add_child(amb_roof)
	_attach_cylinder_collider(amb_roof, maxf(amb.top_radius, amb.bottom_radius), amb.height)

	var seals_group := _make_group("PortalEndWallSeals")
	# West facade flanking corner seals & upper lintel closure above portals (keeping Y=0..5.2 doors open)
	_add_box(seals_group, "WestCornerSealN", Vector3(-66.4, 22.5, -23.0), Vector3(2.2, 45.0, 3.0), m_wall)
	_add_box(seals_group, "WestCornerSealS", Vector3(-66.4, 22.5, 23.0), Vector3(2.2, 45.0, 3.0), m_wall)
	_add_box(seals_group, "WestPortalLintelSeal", Vector3(-66.2, 12.6, 0.0), Vector3(1.6, 14.4, 44.0), m_wall)
	# Transept end-wall outer backing slabs above rose portals
	_add_box(seals_group, "NorthTranseptSeal", Vector3(0.0, 17.0, -24.25), Vector3(15.2, 34.0, wt), m_wall)
	_add_box(seals_group, "SouthTranseptSeal", Vector3(0.0, 17.0, 24.25), Vector3(15.2, 34.0, wt), m_wall)

func _build_public_nave_shell(m_wall: Material, m_roof: Material, m_plinth: Material) -> void:
	var plinth_group := _make_group("FoundationPlinth")
	var pd := maxf(plinth_depth, 0.8)
	_add_box(plinth_group, "PlinthNave", Vector3(16.0, -pd * 0.5, 15.0), Vector3(17.6, pd, 21.6), m_plinth)
	_add_box(plinth_group, "PlinthWestWing", Vector3(4.6, -pd * 0.5, 17.0), Vector3(6.8, pd, 9.6), m_plinth)
	_add_box(plinth_group, "PlinthEastWing", Vector3(27.4, -pd * 0.5, 17.0), Vector3(6.8, pd, 9.6), m_plinth)

	var walls_group := _make_group("OuterCladdingWalls")
	var wt := wall_thickness
	# Nave outer aisle wall cladding (West X=7.62, East X=24.38) - north & south of side wings
	_add_box(walls_group, "NaveCladdingWNorth", Vector3(7.62, 2.75, 9.0), Vector3(wt, 5.5, 8.2), m_wall)
	_add_box(walls_group, "NaveCladdingWSouth", Vector3(7.62, 2.75, 23.0), Vector3(wt, 5.5, 4.2), m_wall)
	_add_box(walls_group, "NaveCladdingENorth", Vector3(24.38, 2.75, 9.0), Vector3(wt, 5.5, 8.2), m_wall)
	_add_box(walls_group, "NaveCladdingESouth", Vector3(24.38, 2.75, 23.0), Vector3(wt, 5.5, 4.2), m_wall)
	# Upper clerestory outer shell walls (Y=5.2..12.6) along full 20m nave
	_add_box(walls_group, "ClerestoryOuterWallW", Vector3(11.18, 8.9, 15.0), Vector3(wt, 7.4, 20.6), m_wall)
	_add_box(walls_group, "ClerestoryOuterWallE", Vector3(20.82, 8.9, 15.0), Vector3(wt, 7.4, 20.6), m_wall)
	# West Wing outer enclosure (X=1.72..7.8, Z=12.72..21.28, Y=0..5.4)
	_add_box(walls_group, "WestWingOuterW", Vector3(1.72, 2.7, 17.0), Vector3(wt, 5.4, 8.6), m_wall)
	_add_box(walls_group, "WestWingOuterN", Vector3(4.75, 2.7, 12.72), Vector3(6.4, 5.4, wt), m_wall)
	_add_box(walls_group, "WestWingOuterS", Vector3(4.75, 2.7, 21.28), Vector3(6.4, 5.4, wt), m_wall)
	# East Wing outer enclosure (X=24.2..30.28, Z=12.72..21.28, Y=0..5.4)
	_add_box(walls_group, "EastWingOuterE", Vector3(30.28, 2.7, 17.0), Vector3(wt, 5.4, 8.6), m_wall)
	_add_box(walls_group, "EastWingOuterN", Vector3(27.25, 2.7, 12.72), Vector3(6.4, 5.4, wt), m_wall)
	_add_box(walls_group, "EastWingOuterS", Vector3(27.25, 2.7, 21.28), Vector3(6.4, 5.4, wt), m_wall)
	# Exterior rhythmic buttress pilasters along nave flanks (driven by count/spacing)
	for i in count:
		var z := 5.0 + float(i) * spacing
		if z > 25.1:
			break
		_add_box(walls_group, "OuterPilasterW_%d" % i, Vector3(10.85, 8.8, z), Vector3(0.45, 7.6, 0.55), m_plinth)
		_add_box(walls_group, "OuterPilasterE_%d" % i, Vector3(21.15, 8.8, z), Vector3(0.45, 7.6, 0.55), m_plinth)

	var roof_group := _make_group("OuterRoofShell")
	var rh := minf(roof_pitch_height, 4.4)
	# Main nave high pitched roof above vault crown (Y=12.6)
	_add_prism(roof_group, "NavePitchedRoof", Vector3(16.0, 12.6 + rh * 0.5, 15.0), Vector3(10.4, rh, 21.0), 0.0, m_roof)
	# Side aisle outer roofs covering aisle vaults (Y=5.15..6.15)
	_add_box(roof_group, "AisleRoofW", Vector3(9.45, 5.65, 15.0), Vector3(4.1, 0.9, 20.8), m_roof)
	_add_box(roof_group, "AisleRoofE", Vector3(22.55, 5.65, 15.0), Vector3(4.1, 0.9, 20.8), m_roof)
	# Side wing pitched roofs (Y=5.3..7.1)
	_add_prism(roof_group, "WestWingRoof", Vector3(4.75, 6.2, 17.0), Vector3(9.0, 1.8, 6.6), PI * 0.5, m_roof)
	_add_prism(roof_group, "EastWingRoof", Vector3(27.25, 6.2, 17.0), Vector3(9.0, 1.8, 6.6), PI * 0.5, m_roof)

	var seals_group := _make_group("PortalEndWallSeals")
	# North end-wall outer thick seal (keeping portals at X=12..13, 15.2..16.8, 19..20 open below Y=2.8)
	_add_box(seals_group, "NorthEndUpperSeal", Vector3(16.0, 7.75, 4.68), Vector3(17.2, 9.8, wt), m_wall)
	_add_box(seals_group, "NorthEndPierW", Vector3(9.7, 1.45, 4.68), Vector3(4.6, 2.9, wt), m_wall)
	_add_box(seals_group, "NorthEndPierMidW", Vector3(14.1, 1.45, 4.68), Vector3(2.2, 2.9, wt), m_wall)
	_add_box(seals_group, "NorthEndPierMidE", Vector3(17.9, 1.45, 4.68), Vector3(2.2, 2.9, wt), m_wall)
	_add_box(seals_group, "NorthEndPierE", Vector3(22.3, 1.45, 4.68), Vector3(4.6, 2.9, wt), m_wall)
	# South end-wall outer thick seal (keeping South entry at X=16..17 open below Y=2.8)
	_add_box(seals_group, "SouthEndUpperSeal", Vector3(16.0, 7.75, 25.32), Vector3(17.2, 9.8, wt), m_wall)
	_add_box(seals_group, "SouthEndPierW", Vector3(11.7, 1.45, 25.32), Vector3(8.6, 2.9, wt), m_wall)
	_add_box(seals_group, "SouthEndPierE", Vector3(20.8, 1.45, 25.32), Vector3(7.6, 2.9, wt), m_wall)
	_add_box(seals_group, "SouthEntryArchHeader", Vector3(16.5, 3.05, 25.32), Vector3(1.6, 0.5, wt + 0.16), m_plinth)

func _make_group(group_name: String) -> Node3D:
	var g := Node3D.new()
	g.set_meta(GENERATED_META, true)
	g.name = group_name
	add_child(g)
	return g

func _add_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat_res: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	if with_collision:
		var body := StaticBody3D.new()
		body.name = "ColBody"
		body.collision_layer = 1
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = sz
		col.shape = shape
		body.add_child(col)
		mi.add_child(body)
	return mi

func _add_prism(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, rot_y: float, mat_res: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var p := PrismMesh.new()
	p.size = sz
	mi.mesh = p
	mi.position = pos
	mi.rotation.y = rot_y
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	if with_collision:
		var body := StaticBody3D.new()
		body.name = "ColBody"
		body.collision_layer = 1
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		col.shape = p.create_convex_shape()
		body.add_child(col)
		mi.add_child(body)
	return mi

func _attach_cylinder_collider(mi: MeshInstance3D, radius: float, height: float) -> void:
	if not with_collision:
		return
	var body := StaticBody3D.new()
	body.name = "ColBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	col.shape = shape
	body.add_child(col)
	mi.add_child(body)

func _make_stone_mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m
