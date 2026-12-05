@tool
class_name F07TrainShedArchComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F07 · 单跨拱棚站台与下沉轨槽（S01-01，巴黎奥赛，32x24x48m）复合建筑构件：
## 1) 30m 净跨三铰铆接钢拱大棚（6 跨 x 8.0m = 48.0m，7 榀主拱肋、拱顶 +23m、纵向桁架檩条、封闭侧翼顶壳 + 顶部 38% 玻璃天窗带 cast_shadow = OFF）
## 2) 1.0m 厚巴黎学院派浅暖灰石灰岩东西外墙与南北端墙（拱形高窗、壁柱、石腰线，并在四向精准留出站台与轨槽贯通拱洞，全带 StaticBody3D 碰撞体）
## 3) MultiMeshInstance3D 批量合批拱肋铆钉/檩条接头（168）与三股道铁轨枕木（180），共 348 实例（>= 200）

const F07Mats := preload("res://levels/liminal_64/batch_01/f07/F07Materials.gd")

@export_group("Train Shed Envelope")
@export var shed_width: float = 32.0:
	set(v):
		shed_width = maxf(24.0, v)
		shape_changed()
@export var shed_length: float = 48.0:
	set(v):
		shed_length = maxf(32.0, v)
		shape_changed()
@export var base_y: float = -4.0:
	set(v):
		base_y = v
		shape_changed()
@export var spring_y: float = 11.0:
	set(v):
		spring_y = maxf(6.0, v)
		shape_changed()
@export var crown_y: float = 23.0:
	set(v):
		crown_y = maxf(spring_y + 6.0, v)
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [shed_width, shed_length, base_y, spring_y, crown_y]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(shed_width, 0.0, 0.0)),
		to_plan(Vector3(shed_width, 0.0, shed_length)),
		to_plan(Vector3(0.0, 0.0, shed_length)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var m_iron := F07Mats.smoked_arch_iron()
	var m_stone := F07Mats.warm_limestone()
	var m_curb := F07Mats.pale_granite_curb()
	var m_brass := F07Mats.brass_lever_clock()
	var m_glass := F07Mats.skylight_glass()
	var m_basalt := F07Mats.basalt_platform()

	var root := _make_group("F07TrainShedArchRoot")
	_build_three_hinged_arch_vault(root, m_iron, m_brass, m_glass)
	_build_beaux_arts_perimeter_walls(root, m_stone, m_curb, m_iron, m_glass)
	_build_multimesh_rivets_and_sleepers(root, m_iron, m_brass, m_basalt)

func _arch_point(u: float) -> Vector2:
	# u in [0, 1] maps across 30m clear span (x = 1.0 .. 31.0), rising from spring_y to crown_y
	var ang := lerpf(PI, 0.0, u)
	var half_span := (shed_width - 2.0) * 0.5  # 15.0m
	var rise := crown_y - spring_y  # 12.0m
	var x := shed_width * 0.5 + cos(ang) * half_span
	var y := spring_y + sin(ang) * rise
	return Vector2(x, y)

# ── 1. 7 Three-Hinged Riveted Steel Arch Ribs + Purlins + 38% Skylight Band ──

func _build_three_hinged_arch_vault(
	root: Node3D,
	m_iron: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_glass: StandardMaterial3D
) -> void:
	var vault := Node3D.new()
	vault.name = "ThreeHingedSteelVault"
	root.add_child(vault)

	var rib_zs: Array[float] = [0.8, 8.0, 16.0, 24.0, 32.0, 40.0, 47.2]
	var segs := 12

	for r_idx in rib_zs.size():
		var rz: float = rib_zs[r_idx]
		var rnode := Node3D.new()
		rnode.name = "ArchRib_%02d" % r_idx
		vault.add_child(rnode)

		# Twin vertical steel haunch columns supporting arch hinges (x = 1.35 & 30.65, y = 0..spring_y)
		_add_solid_box(rnode, "HaunchColW", Vector3(1.35, spring_y * 0.5, rz), Vector3(0.65, spring_y, 0.72), m_iron)
		_add_solid_box(rnode, "HaunchColE", Vector3(shed_width - 1.35, spring_y * 0.5, rz), Vector3(0.65, spring_y, 0.72), m_iron)
		# Brass hinge pins at springings & crown (three-hinged arch signature)
		_add_mesh_cyl(rnode, "HingePinW", Vector3(1.25, spring_y, rz), 0.24, 0.88, Vector3(PI * 0.5, 0.0, 0.0), m_brass, 12)
		_add_mesh_cyl(rnode, "HingePinE", Vector3(shed_width - 1.25, spring_y, rz), 0.24, 0.88, Vector3(PI * 0.5, 0.0, 0.0), m_brass, 12)
		_add_mesh_cyl(rnode, "HingePinCrown", Vector3(shed_width * 0.5, crown_y - 0.35, rz), 0.26, 0.92, Vector3(PI * 0.5, 0.0, 0.0), m_brass, 12)

		# 12 double-chord riveted lattice segments per arch rib
		for s in segs:
			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			var p0 := _arch_point(u0)
			var p1 := _arch_point(u1)
			var mid := (p0 + p1) * 0.5
			var delta := p1 - p0
			var chord_len := delta.length() + 0.12
			var rot_z := atan2(delta.y, delta.x)
			var norm_in := Vector2(delta.y, -delta.x).normalized()
			# Outer chord + inner chord + radial web strut
			var p_out := mid - norm_in * 0.38
			var p_in := mid + norm_in * 0.42
			_add_mesh_box(rnode, "ChordOut_%02d" % s, Vector3(p_out.x, p_out.y, rz), Vector3(chord_len, 0.28, 0.58), Vector3(0.0, 0.0, rot_z), m_iron)
			_add_mesh_box(rnode, "ChordIn_%02d" % s, Vector3(p_in.x, p_in.y, rz), Vector3(chord_len, 0.24, 0.48), Vector3(0.0, 0.0, rot_z), m_iron)
			_add_mesh_box(rnode, "WebStrut_%02d" % s, Vector3(mid.x, mid.y, rz), Vector3(0.20, 0.84, 0.32), Vector3(0.0, 0.0, rot_z), m_iron)

	# Longitudinal purlin girders + enclosed side-wing roof shells (62%) + central 38% skylight glass band
	var roof_len := shed_length - 1.2
	var roof_cz := shed_length * 0.5
	for s in segs:
		var u0 := float(s) / float(segs)
		var u1 := float(s + 1) / float(segs)
		var p0 := _arch_point(u0)
		var p1 := _arch_point(u1)
		var mid := (p0 + p1) * 0.5
		var delta := p1 - p0
		var panel_w := delta.length() + 0.08
		var rot_z := atan2(delta.y, delta.x)
		var norm_out := Vector2(-delta.y, delta.x).normalized()
		var p_roof := mid + norm_out * 0.56

		# Longitudinal purlin at every node
		_add_mesh_box(vault, "Purlin_%02d" % s, Vector3(p0.x, p0.y + 0.25, roof_cz), Vector3(0.28, 0.36, roof_len), Vector3(0.0, 0.0, rot_z), m_iron)

		# Central 4 segments (s in 4..7 -> ~38% crown band) = translucent skylight glass (cast_shadow = OFF)
		# Outer 8 segments (s in 0..3 and 8..11 -> ~62%) = enclosed opaque side-wing roof shell
		if s >= 4 and s <= 7:
			var gl_mi := _add_mesh_box(vault, "SkylightGlassBand_%02d" % s, Vector3(p_roof.x, p_roof.y, roof_cz), Vector3(panel_w, 0.10, roof_len), Vector3(0.0, 0.0, rot_z), m_glass)
			gl_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			_add_mesh_box(vault, "SideRoofShell_%02d" % s, Vector3(p_roof.x, p_roof.y, roof_cz), Vector3(panel_w, 0.22, roof_len), Vector3(0.0, 0.0, rot_z), m_iron)

# ── 2. 1.0m Thick Paris Beaux-Arts Warm-Limestone Perimeter & End Walls ──────

func _build_beaux_arts_perimeter_walls(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_curb: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_glass: StandardMaterial3D
) -> void:
	var walls := Node3D.new()
	walls.name = "BeauxArtsLimestoneWalls"
	root.add_child(walls)

	var wt := 1.0
	var w := shed_width
	var l := shed_length

	# East (x = 31.5) & West (x = 0.5) Facades:
	# Large central AP_Chasm(24x12) opening (z: 12..36, y: 0..10.6) + Beaux-Arts flanking bays (z: 0..12 & 36..48)
	for side_cfg in [{"tag": "West", "xc": wt * 0.5, "in_x": 1.0}, {"tag": "East", "xc": w - wt * 0.5, "in_x": -1.0}]:
		var tag: String = side_cfg["tag"]
		var xc: float = side_cfg["xc"]
		var in_x: float = side_cfg["in_x"]
		# Sub-platform masonry foundation wall below E0 (y = -4..0m, full 48m length)
		_add_solid_box(walls, "FacadeSub_%s" % tag, Vector3(xc, -2.0, l * 0.5), Vector3(wt, 4.0, l), m_stone)
		# Flanking solid Beaux-Arts piers (z: 0..12 & 36..48, y: 0..12m) with tall arched high windows
		for bay_z: float in [6.0, 42.0]:
			var btag := "N" if bay_z < 24.0 else "S"
			_add_solid_box(walls, "FacadeBayLow_%s%s" % [tag, btag], Vector3(xc, 2.0, bay_z), Vector3(wt, 4.0, 12.0), m_stone)
			_add_solid_box(walls, "FacadeBayPierA_%s%s" % [tag, btag], Vector3(xc, 7.0, bay_z - 4.2), Vector3(wt, 6.0, 3.6), m_stone)
			_add_solid_box(walls, "FacadeBayPierB_%s%s" % [tag, btag], Vector3(xc, 7.0, bay_z + 4.2), Vector3(wt, 6.0, 3.6), m_stone)
			_add_solid_box(walls, "FacadeBayTop_%s%s" % [tag, btag], Vector3(xc, 11.0, bay_z), Vector3(wt, 2.0, 12.0), m_stone)
			# Tall arched Beaux-Arts window glazing (cast_shadow = OFF) + stone sill
			var win_mi := _add_mesh_box(walls, "HighWindow_%s%s" % [tag, btag], Vector3(xc, 7.0, bay_z), Vector3(0.12, 5.6, 4.6), Vector3.ZERO, m_glass)
			win_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_add_mesh_box(walls, "WindowSill_%s%s" % [tag, btag], Vector3(xc, 4.10, bay_z), Vector3(wt + 0.24, 0.24, 5.2), Vector3.ZERO, m_curb)
		# Chasm lintel cornice spanning z = 12..36 at y = 10.6..12.0m
		_add_solid_box(walls, "ChasmLintel_%s" % tag, Vector3(xc, 11.3, 24.0), Vector3(wt, 1.4, 24.0), m_stone)
		_add_mesh_box(walls, "FacadeCornice_%s" % tag, Vector3(xc + in_x * 0.20, 11.85, l * 0.5), Vector3(wt + 0.45, 0.42, l), Vector3.ZERO, m_curb)
		_add_mesh_box(walls, "FacadeBeltE0_%s" % tag, Vector3(xc + in_x * 0.14, 4.0, l * 0.5), Vector3(wt + 0.28, 0.28, l), Vector3.ZERO, m_curb)

	# North (z = 0.5) & South (z = 47.5) End Walls:
	# North: AP_Nave(12x8) at E0 (x:10..22, y:0..8) + E1 gallery (x:13..19, y:8..11.6)
	# South: Rail tunnel + AP_Nave at E-1/E0 (x:10..22, y:-4..8) + E1 gallery (x:13..19, y:8..11.6)
	for end_cfg in [{"tag": "North", "zc": wt * 0.5, "open_pit": false}, {"tag": "South", "zc": l - wt * 0.5, "open_pit": true}]:
		var tag: String = end_cfg["tag"]
		var zc: float = end_cfg["zc"]
		var open_pit: bool = end_cfg["open_pit"]
		# Flanking solid limestone end towers (x: 1..10 & 22..31, y: -4..12m)
		_add_solid_box(walls, "EndTowerW_%s" % tag, Vector3(5.5, 4.0, zc), Vector3(9.0, 16.0, wt), m_stone)
		_add_solid_box(walls, "EndTowerE_%s" % tag, Vector3(26.5, 4.0, zc), Vector3(9.0, 16.0, wt), m_stone)
		if not open_pit:
			_add_solid_box(walls, "EndPitFill_%s" % tag, Vector3(16.0, -2.0, zc), Vector3(12.0, 4.0, wt), m_stone)
		# Upper gallery flanking piers (x: 10..13 & 19..22, y: 8..12m) + lintel
		_add_solid_box(walls, "EndGalPierW_%s" % tag, Vector3(11.5, 10.0, zc), Vector3(3.0, 4.0, wt), m_stone)
		_add_solid_box(walls, "EndGalPierE_%s" % tag, Vector3(20.5, 10.0, zc), Vector3(3.0, 4.0, wt), m_stone)
		_add_mesh_box(walls, "EndMainArchLintel_%s" % tag, Vector3(16.0, 8.15, zc), Vector3(12.8, 0.45, wt + 0.24), Vector3.ZERO, m_curb)
		_add_mesh_box(walls, "EndTopCornice_%s" % tag, Vector3(16.0, 11.85, zc), Vector3(w, 0.42, wt + 0.36), Vector3.ZERO, m_curb)

		# Giant semi-circular Beaux-Arts glazed lunette fanlight (y: 12..22.6m, cast_shadow = OFF)
		var lunette := _add_mesh_box(walls, "LunetteGlass_%s" % tag, Vector3(16.0, 16.8, zc), Vector3(22.0, 9.6, 0.12), Vector3.ZERO, m_glass)
		lunette.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Radial iron mullions across lunette fanlight
		for m_idx in 7:
			var ang := lerpf(-1.25, 1.25, float(m_idx) / 6.0)
			_add_mesh_box(walls, "LunetteMullion_%s_%d" % [tag, m_idx], Vector3(16.0 + sin(ang) * 5.2, 12.2 + cos(ang) * 5.2, zc), Vector3(0.16, 10.2, 0.22), Vector3(0.0, 0.0, -ang), m_iron)

# ── 3. MultiMeshInstance3D Batches: Arch Rivets/Gussets (168) + Track Sleepers (180)

func _build_multimesh_rivets_and_sleepers(
	root: Node3D,
	m_iron: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_basalt: StandardMaterial3D
) -> void:
	var mm_group := Node3D.new()
	mm_group.name = "MultiMeshHardwareAndTracks"
	root.add_child(mm_group)

	# A) 168 Arch Rib Rivet-Gusset Plates & Purlin Connectors (7 ribs x 24 connectors)
	var rib_zs: Array[float] = [0.8, 8.0, 16.0, 24.0, 32.0, 40.0, 47.2]
	var rivets_mmi := MultiMeshInstance3D.new()
	rivets_mmi.name = "ArchRibRivetsMM"
	rivets_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rivets_mmi.material_override = m_brass
	var gusset_mesh := BoxMesh.new()
	gusset_mesh.size = Vector3(0.24, 0.24, 0.70)
	var mm_riv := MultiMesh.new()
	mm_riv.transform_format = MultiMesh.TRANSFORM_3D
	mm_riv.mesh = gusset_mesh
	var per_rib := 24
	mm_riv.instance_count = rib_zs.size() * per_rib
	var idx := 0
	for rz: float in rib_zs:
		for k in per_rib:
			var u := (float(k) + 0.5) / float(per_rib)
			var pt := _arch_point(u)
			mm_riv.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(pt.x, pt.y, rz)))
			idx += 1
	rivets_mmi.multimesh = mm_riv
	mm_group.add_child(rivets_mmi)

	# B) 180 Iron/Timber Rail Sleepers across 3 Sunken Tracks (x = 11.5, 16.0, 20.5; 60 per track)
	var track_xs: Array[float] = [11.5, 16.0, 20.5]
	var sleepers_per_track := 60
	var sleepers_mmi := MultiMeshInstance3D.new()
	sleepers_mmi.name = "TrackSleepersMM"
	sleepers_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sleepers_mmi.material_override = m_iron
	var sl_mesh := BoxMesh.new()
	sl_mesh.size = Vector3(2.40, 0.14, 0.26)
	var mm_sl := MultiMesh.new()
	mm_sl.transform_format = MultiMesh.TRANSFORM_3D
	mm_sl.mesh = sl_mesh
	mm_sl.instance_count = track_xs.size() * sleepers_per_track
	var s_idx := 0
	for tx: float in track_xs:
		for k in sleepers_per_track:
			var sz := lerpf(2.0, shed_length - 2.0, float(k) / float(sleepers_per_track - 1))
			mm_sl.set_instance_transform(s_idx, Transform3D(Basis.IDENTITY, Vector3(tx, base_y + 0.08, sz)))
			s_idx += 1
		# Pair of continuous steel rails per track (standard gauge ~1.435m)
		_add_mesh_box(mm_group, "RailL_%d" % int(tx * 10.0), Vector3(tx - 0.72, base_y + 0.20, shed_length * 0.5), Vector3(0.10, 0.14, shed_length - 1.0), Vector3.ZERO, m_iron)
		_add_mesh_box(mm_group, "RailR_%d" % int(tx * 10.0), Vector3(tx + 0.72, base_y + 0.20, shed_length * 0.5), Vector3(0.10, 0.14, shed_length - 1.0), Vector3.ZERO, m_iron)
	sleepers_mmi.multimesh = mm_sl
	mm_group.add_child(sleepers_mmi)

	# Flat smooth ballast clip bed under tracks (y = -4.0m) preventing player jitter on sleepers
	_add_solid_box(mm_group, "TrackBallastFlatClip", Vector3(shed_width * 0.5, base_y - 0.30, shed_length * 0.5), Vector3(18.0, 0.60, shed_length), m_basalt)

# ── Helpers ───────────────────────────────────────────────────────────────────

func _make_group(group_name: String) -> Node3D:
	var g := Node3D.new()
	g.set_meta(GENERATED_META, true)
	g.name = group_name
	add_child(g)
	return g

func _add_solid_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat_res: Material) -> Node3D:
	var mi := _add_mesh_box(parent, node_name, pos, sz, Vector3.ZERO, mat_res)
	var sb := StaticBody3D.new()
	sb.name = node_name + "_Body"
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)
	mi.add_child(sb)
	return mi

func _add_mesh_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, rot: Vector3, mat_res: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return mi

func _add_mesh_cyl(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, rot: Vector3, mat_res: Material, segs: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = segs
	mi.mesh = c
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return mi
