extends RefCounted
class_name CitadelBuilder
## Stage 4 & 5 PCG Assembler for the 1900 Stormveil/Leyndell-grade Citadel (Polished Pass 2).
## Builds deduplicated shared-wall 3D interiors, flicker-free coffered ceilings, Gare d'Orsay skylights,
## F1.5 split-level terrace balconies, F2.5 L-gap drop well & roof skylight trusses, L-switchback dark stairwell,
## circular vertical lift shaft, B1 dual-manifold 5-primitive riveted boiler pipes with cyan rim lighting,
## double-faced Gare d'Orsay golden clock, 9m Foucault pendulum, 1900 furniture with Layer-1 colliders,
## and 3-polarity lighting (ZERO floating text).

const MacroGraph := preload("res://levels/opening_15m_citadel/CitadelMacroGraph.gd")
const DetailKit := preload("res://levels/opening_15m_citadel/CitadelDetailKit.gd")
const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")
const Roster := preload("res://gameplay/crossing/Roster.gd")

const CS := MacroGraph.CELL_SIZE  # 6.0m


static func build_citadel(parent: Node3D, seed_val: int = 1900) -> Dictionary:
	var graph: Dictionary = MacroGraph.generate(seed_val)
	var cells: Dictionary = graph["cells"]
	var edges: Array = graph["edges"]
	var b1_pipes: Array = graph["b1_pipes"]

	var root := Node3D.new()
	root.name = "CitadelWorld3D"
	parent.add_child(root)

	var arch := Node3D.new(); arch.name = "Architecture"; root.add_child(arch)
	var cutaway_ceilings := Node3D.new(); cutaway_ceilings.name = "CutawayCeilings"; arch.add_child(cutaway_ceilings)
	var cutaway_front_walls := Node3D.new(); cutaway_front_walls.name = "CutawayFrontWalls"; arch.add_child(cutaway_front_walls)
	var cutaway_b1_reveal := Node3D.new(); cutaway_b1_reveal.name = "CutawayB1Reveal"; arch.add_child(cutaway_b1_reveal)

	var vertical := Node3D.new(); vertical.name = "VerticalSpine"; root.add_child(vertical)
	var pipes_root := Node3D.new(); pipes_root.name = "B1PipeMaze"; root.add_child(pipes_root)
	var furn := Node3D.new(); furn.name = "Furniture1900"; root.add_child(furn)
	var lights_root := Node3D.new(); lights_root.name = "PolarityLights"; root.add_child(lights_root)

	# Index edges by unordered cell-pair key for O(1) opening lookup & track vertical drops
	var edge_map: Dictionary = {}
	var drop_from_cells: Dictionary = {}
	var skip_ceil_cells: Dictionary = {}
	for e in edges:
		var fc: Vector3i = e["from_cell"]
		var tc: Vector3i = e["to_cell"]
		var k := _pair_key(fc, tc)
		edge_map[k] = e
		if str(e["kind"]) == "one_way_drop":
			if fc.x == tc.x and fc.z == tc.z and fc.y == tc.y + 1:
				drop_from_cells[fc] = true
				skip_ceil_cells[tc] = true
			elif fc.y == tc.y + 1:
				skip_ceil_cells[tc] = true

	var mat_slate := FurnitureCatalog.material("slate_honed")
	var mat_oak := FurnitureCatalog.material("oak_aged")
	var mat_walnut := FurnitureCatalog.material("walnut_varnish")
	var mat_brass := FurnitureCatalog.material("brass_antique")
	var mat_iron := FurnitureCatalog.material("iron_wrought")
	var mat_carpet := FurnitureCatalog.material("leather_oxblood")

	var placed_rooms: Dictionary = {}
	var built_edges: Dictionary = {}
	var light_count := 0

	# 1. Floor slabs, specialized ceilings, carpets & polarity fixtures per cell
	for coord: Vector3i in cells:
		var c: Dictionary = cells[coord]
		var floor_y: float = float(c["floor_y"])
		var ceil_y: float = float(c["ceiling_y"])
		var is_void: bool = bool(c["is_atrium_void"])
		var pol: String = str(c["polarity"])
		var rid: String = str(c["room_id"])
		var center_xz := Vector2((float(coord.x) + 0.5) * CS, (float(coord.z) + 0.5) * CS)

		# Floor slab (0.14m thin slab so lower coffered ceilings are never swallowed!)
		if not is_void:
			var is_b1_cover := (coord.y == 0 and coord.x >= 0 and coord.x <= 3 and coord.z >= 3 and coord.z <= 4)
			var floor_parent: Node3D = cutaway_b1_reveal if is_b1_cover else arch
			var fmat: Material = mat_oak if coord.y >= 1 else mat_slate

			if drop_from_cells.has(coord):
				# F2.5 Asymmetric L-Gap open drop well!
				DetailKit.build_lgap_floor_drop(floor_parent, Vector2(coord.x * CS, coord.z * CS), floor_y, CS)
			elif rid == "stairwell_tower_f2":
				# Open stairwell shaft with 3 perimeter landings (N/S/E) so F1 looks up to F2 warm portal!
				_add_solid_box(floor_parent, "StairLandingS", Vector3(center_xz.x, floor_y - 0.08, center_xz.y + 2.45), Vector3(5.66, 0.16, 1.05), fmat)
				_add_solid_box(floor_parent, "StairLandingN", Vector3(center_xz.x, floor_y - 0.08, center_xz.y - 2.45), Vector3(5.66, 0.16, 1.05), fmat)
				_add_solid_box(floor_parent, "StairLandingE", Vector3(center_xz.x + 2.30, floor_y - 0.08, center_xz.y), Vector3(1.25, 0.16, 3.85), fmat)
			else:
				_add_solid_box(floor_parent, "Floor_%d_%d_%d" % [coord.x, coord.y, coord.z],
					Vector3(center_xz.x, floor_y - 0.07, center_xz.y),
					Vector3(CS + 0.08, 0.14, CS + 0.08), fmat)

		# Specialized ceilings (grouped into cutaway_ceilings for Bird's-Eye Cutaway view)
		var need_ceiling := not skip_ceil_cells.has(coord)
		if rid == "stairwell_tower_f1":
			need_ceiling = false  # Open 2-story dark stairwell shaft!
		if coord.y == 0 and cells.has(Vector3i(coord.x, 1, coord.z)):
			var above: Dictionary = cells[Vector3i(coord.x, 1, coord.z)]
			if bool(above["is_atrium_void"]):
				need_ceiling = false  # True double-height 9m atrium!
		if need_ceiling:
			if coord.y < 0:
				DetailKit.build_b1_vault_ceiling(cutaway_ceilings, Vector3(center_xz.x, ceil_y, center_xz.y), Vector2(CS, CS))
			elif coord.y == 2:
				DetailKit.build_roof_skylight_truss(cutaway_ceilings, Vector3(center_xz.x, ceil_y, center_xz.y), Vector2(CS, CS), ceil_y)
			elif rid == "gatehouse_entry":
				DetailKit.build_orsay_skylight_ceiling(cutaway_ceilings, Vector3(center_xz.x, ceil_y, center_xz.y), Vector2(CS, CS), coord.z == 0)
			else:
				DetailKit.build_coffered_ceiling(cutaway_ceilings, Vector3(center_xz.x, ceil_y, center_xz.y), Vector2(CS, CS), ceil_y)

		# 3-Polarity Lighting Fixture (flush to beam bottom at ceil_y - 0.24)
		if not is_void:
			if coord.y < 0:
				# B1 industrial lighting: clear-of-pipe overhead + strong cyan rim + warm lift-pit backlight
				var top_l := DetailKit.build_lighting_fixture(lights_root, Vector3(center_xz.x, ceil_y - 0.28, center_xz.y + 1.35), pol, true)
				if top_l != null:
					top_l.light_color = Color("5ec8e8") if pol == "cyan" else Color("ffaa52")
					top_l.light_energy = 1.85 if pol == "cyan" else 2.20
					top_l.omni_range = 11.8
					top_l.omni_attenuation = 1.20
					light_count += 1
				if pol == "cyan" or rid == "lift_shaft_b1":
					var rim_l := OmniLight3D.new()
					rim_l.name = "B1CyanRim_%d_%d" % [coord.x, coord.z]
					rim_l.position = Vector3(center_xz.x - 1.4, floor_y + 1.85, center_xz.y + 1.95)
					rim_l.light_color = Color("38e2ff")
					rim_l.light_energy = 3.60
					rim_l.omni_range = 12.5
					rim_l.omni_attenuation = 1.15
					lights_root.add_child(rim_l)
					light_count += 1
				if rid == "lift_shaft_b1":
					var lift_back := OmniLight3D.new()
					lift_back.name = "B1LiftWarmBack"
					lift_back.position = Vector3(center_xz.x + 1.2, floor_y + 2.85, center_xz.y - 1.2)
					lift_back.light_color = Color("ff9d42")
					lift_back.light_energy = 4.20
					lift_back.omni_range = 13.0
					lift_back.omni_attenuation = 1.15
					lights_root.add_child(lift_back)
					var lift_fill := OmniLight3D.new()
					lift_fill.name = "B1LiftPitFill"
					lift_fill.position = Vector3(center_xz.x - 0.4, floor_y + 0.95, center_xz.y - 0.6)
					lift_fill.light_color = Color("ffb968")
					lift_fill.light_energy = 2.40
					lift_fill.omni_range = 9.5
					lift_fill.omni_attenuation = 1.25
					lights_root.add_child(lift_fill)
			elif rid == "stairwell_tower_f1" or rid == "stairwell_tower_f2":
				# Dark stairwell compression: keep interior ultra-dim so the 3200K F2 doorway shines (>=8:1 contrast!)
				var dim_l := OmniLight3D.new()
				dim_l.name = "StairDimRim_%d" % coord.y
				dim_l.position = Vector3(center_xz.x, floor_y + 2.4, center_xz.y)
				dim_l.light_color = Color("5a6b82")
				dim_l.light_energy = 0.14
				dim_l.omni_range = 4.8
				dim_l.omni_attenuation = 2.0
				lights_root.add_child(dim_l)
				light_count += 1
			else:
				var lpos := Vector3(center_xz.x, ceil_y - 0.24, center_xz.y)
				var l := DetailKit.build_lighting_fixture(lights_root, lpos, pol, true)
				if l != null:
					light_count += 1
					if rid.contains("302"):
						l.light_energy = 0.95
						l.omni_range = 7.8
					elif rid.contains("304"):
						l.light_energy = 1.25
						l.omni_range = 8.5
					elif rid.contains("liftside"):
						l.light_energy = 1.20
						l.omni_range = 8.5
					elif pol == "warm":
						l.light_energy = 1.85
					elif pol == "cyan":
						l.light_energy = 1.75
					else:
						l.light_energy = 1.55

		# 2. Deduplicated Shared Walls on 4 cardinal directions
		var dirs := [
			[Vector3i(1, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1)],
			[Vector3i(-1, 0, 0), Vector3(0, 0, 0), Vector3(0, 0, 1)],
			[Vector3i(0, 0, 1), Vector3(0, 0, 1), Vector3(1, 0, 1)],
			[Vector3i(0, 0, -1), Vector3(0, 0, 0), Vector3(1, 0, 0)],
		]
		for d in dirs:
			var ncoord: Vector3i = coord + d[0]
			var pk := _pair_key(coord, ncoord)
			if built_edges.has(pk):
				continue
			built_edges[pk] = true

			var a := Vector3((float(coord.x) + d[1].x) * CS, 0.0, (float(coord.z) + d[1].z) * CS)
			var b := Vector3((float(coord.x) + d[2].x) * CS, 0.0, (float(coord.z) + d[2].z) * CS)

			var wall_pol := pol
			if coord.y < 0:
				wall_pol = "industrial"
			elif rid.contains("stairwell"):
				wall_pol = "dark_stairwell"

			if cells.has(ncoord):
				var nc: Dictionary = cells[ncoord]
				var nrid: String = str(nc["room_id"])
				if nrid == rid:
					continue  # Same room interior -> no wall!

				var y_bot := minf(floor_y, float(nc["floor_y"]))
				var y_high := maxf(floor_y, float(nc["floor_y"]))
				var y_top := maxf(ceil_y, float(nc["ceiling_y"]))

				# CRITICAL FIX (View 03): Truncate F1 walls bordering Atrium to Y_F2 (4.5m) when F2 exists above
				# so F2 wrought-iron balconies are completely open!
				if coord.y == 0 and (rid == "atrium_pendulum" or nrid == "atrium_pendulum"):
					var adj_coord: Vector3i = ncoord if rid == "atrium_pendulum" else coord
					if cells.has(Vector3i(adj_coord.x, 1, adj_coord.z)):
						y_top = MacroGraph.Y_F2

				var opening := "solid"
				if edge_map.has(pk):
					var ek := str(edge_map[pk]["kind"])
					match ek:
						"archway", "stair_15", "stair_45", "lift", "ladder", "pipe":
							opening = "archway"
						"window":
							opening = "window"
						"balcony":
							opening = "balcony_rail"
						"one_way_gate":
							opening = "one_way_gate"
						"one_way_drop":
							opening = "l_gap"
				elif (is_void and not bool(nc["is_atrium_void"])) or (bool(nc["is_atrium_void"]) and not is_void):
					opening = "balcony_rail"

				var is_front_solid_divider: bool = (opening == "solid" and (d[0] == Vector3i(-1, 0, 0) or d[0] == Vector3i(0, 0, 1)) and coord.x <= 2 and coord.z >= 3)
				var wall_parent: Node3D = cutaway_front_walls if is_front_solid_divider else arch

				# Split-level terrace balcony (e.g. F1.5 Dining Salon overlooking F1 Atrium or Gatehouse)
				if opening == "balcony_rail" and (y_high - y_bot) > 0.5:
					DetailKit.build_terrace_balcony_wall(wall_parent, a, b, y_bot, y_high, y_top)
				else:
					DetailKit.build_detailed_wall(wall_parent, a, b, y_bot, y_top, opening, wall_pol)
			else:
				var ext_opening := "solid"
				if coord.y == 2:
					# F2.5 Clerestory Catwalk: open stone+iron parapet overlooking Atrium & West Dining roof!
					var below_n := Vector3i(ncoord.x, 1, ncoord.z)
					if cells.has(below_n) and bool(cells[below_n]["is_atrium_void"]):
						ext_opening = "parapet"
					elif ncoord.x == 0 and coord.z == 2:
						ext_opening = "parapet"
				var lower_pk := _pair_key(coord, Vector3i(ncoord.x, ncoord.y - 1, ncoord.z))
				if edge_map.has(lower_pk) and str(edge_map[lower_pk]["kind"]) == "one_way_drop":
					ext_opening = "l_gap"
				var is_front_ext: bool = (ext_opening == "solid" and (d[0] == Vector3i(-1, 0, 0) or d[0] == Vector3i(0, 0, 1)))
				var ext_parent: Node3D = cutaway_front_walls if is_front_ext else arch
				DetailKit.build_detailed_wall(ext_parent, a, b, floor_y, ceil_y, ext_opening, wall_pol)

		if not is_void and not placed_rooms.has(rid):
			placed_rooms[rid] = {"coord": coord, "center": Vector3(center_xz.x, floor_y, center_xz.y), "cell": c}

	# 3. Vertical Spine: 9m Grand Foucault Pendulum + Double-Faced Gare d'Orsay Golden Clock + Circular Lift Shaft
	var atrium_center := Vector2(3.0 * CS, 3.0 * CS)  # (18.0, 18.0)
	var pendulum := DetailKit.build_foucault_pendulum_grand(vertical, atrium_center, MacroGraph.Y_F1, MacroGraph.Y_F2 + 4.5)
	# Mounted on South Atrium edge (z = 23.55) so north F2 gallery looks straight at the glowing golden clock!
	_build_gare_dorsay_clock(vertical, Vector3(atrium_center.x, MacroGraph.Y_F2 + 2.60, 4.0 * CS - 0.45), mat_brass, mat_walnut, mat_iron)

	var lift_xz := Vector2((float(MacroGraph.LIFT_SHAFT_XZ.x) + 0.5) * CS, (float(MacroGraph.LIFT_SHAFT_XZ.y) + 0.5) * CS)
	var lift_shaft := DetailKit.build_vertical_lift_shaft(vertical, lift_xz, MacroGraph.Y_B1, MacroGraph.Y_F2 + 4.5)

	# 4. Split-Level & Multi-Story Staircases (including L-shaped 2-flight Dark Stairwell Tower!)
	var built_stairs: Dictionary = {}
	for e in edges:
		var ek := str(e["kind"])
		if ek == "stair_15" or ek == "stair_45":
			var fc: Vector3i = e["from_cell"]
			var tc: Vector3i = e["to_cell"]
			var sk := _pair_key(fc, tc)
			if built_stairs.has(sk):
				continue
			built_stairs[sk] = true
			if cells.has(fc) and cells.has(tc):
				var p1 := MacroGraph.cell_center_world(fc, float(cells[fc]["floor_y"]))
				var p2 := MacroGraph.cell_center_world(tc, float(cells[tc]["floor_y"]))
				if fc == Vector3i(1, 0, 1) and tc == Vector3i(1, 1, 1):
					# Iconic Stormveil 2-flight L-switchback Dark Stairwell (33°-35° slope)
					DetailKit.build_split_stair(vertical, Vector3(10.6, 0.0, 7.1), Vector3(7.4, 2.1, 7.1), 1.55)
					_add_solid_box(vertical, "StairwellMidLanding", Vector3(7.1, 2.02, 7.1), Vector3(1.80, 0.16, 1.80), mat_slate)
					DetailKit.build_split_stair(vertical, Vector3(7.1, 2.1, 8.0), Vector3(7.1, 4.5, 11.4), 1.65)
					# 3200K warm portal SpotLight3D pouring down from F2 South doorway!
					var portal_spot := SpotLight3D.new()
					portal_spot.name = "StairwellWarmPortalSpot"
					portal_spot.position = Vector3(8.8, 7.05, 12.60)
					portal_spot.light_color = Color("ffb463")
					portal_spot.light_energy = 6.2
					portal_spot.spot_range = 10.0
					portal_spot.spot_angle = 44.0
					portal_spot.spot_attenuation = 1.6
					lights_root.add_child(portal_spot)
					portal_spot.look_at(Vector3(7.2, 3.3, 8.6), Vector3.UP)
					var portal_back := OmniLight3D.new()
					portal_back.name = "StairwellWarmPortalBack"
					portal_back.position = Vector3(9.0, 6.1, 13.6)
					portal_back.light_color = Color("ffbc70")
					portal_back.light_energy = 3.4
					portal_back.omni_range = 8.0
					lights_root.add_child(portal_back)
				elif fc == Vector3i(1, 1, 1) and tc == Vector3i(1, 2, 1):
					# F2 -> F2.5 roof access flight tucked along east stairwell wall
					DetailKit.build_split_stair(vertical, Vector3(11.1, 4.5, 7.2), Vector3(11.1, 7.5, 10.8), 1.15)
				elif fc == Vector3i(0, 0, 3) and tc == Vector3i(0, -1, 3):
					# 2-flight L-switchback pantry service stair (34 deg playable slope!)
					DetailKit.build_split_stair(vertical, Vector3(4.6, -4.5, 19.2), Vector3(1.4, -2.25, 19.2), 1.55)
					_add_solid_box(vertical, "PantryMidLanding", Vector3(1.1, -2.33, 19.2), Vector3(1.75, 0.16, 1.75), mat_slate)
					DetailKit.build_split_stair(vertical, Vector3(1.1, -2.25, 20.1), Vector3(1.1, 0.0, 23.3), 1.55)
				elif absf(p1.x - p2.x) < 0.1 and absf(p1.z - p2.z) < 0.1:
					DetailKit.build_split_stair(vertical, p1 + Vector3(-1.4, 0, -1.8), p2 + Vector3(-1.4, 0, 1.8), 2.0)
				else:
					var mid := (p1 + p2) * 0.5
					var dir := (Vector3(p2.x, 0, p2.z) - Vector3(p1.x, 0, p1.z)).normalized()
					DetailKit.build_split_stair(vertical, Vector3(mid.x, p1.y, mid.z) - dir * 2.0, Vector3(mid.x, p2.y, mid.z) + dir * 2.0, 2.2)

	# 5. B1 Subterranean 5-Primitive Dual-Manifold Boiler Pipe Maze
	for p in b1_pipes:
		DetailKit.build_pipe_primitive(
			pipes_root,
			str(p["kind"]),
			p["pos"],
			float(p["rot_y"]),
			bool(p["has_catwalk_top"]),
			p.get("opts", {})
		)

	# 6. Rich 1900 Furniture, Hearths, Gatehouse Colonnade, Dining Terrace, L-Gap Target & Hale 6.5-Head Rig
	_dress_1900_rooms(arch, furn, lights_root, placed_rooms, mat_brass, mat_iron, mat_carpet)

	return {
		"root": root,
		"graph": graph,
		"pendulum": pendulum,
		"lift_shaft": lift_shaft,
		"light_count": light_count,
		"cutaway_nodes": [cutaway_ceilings, cutaway_front_walls, cutaway_b1_reveal],
		"lights_root": lights_root,
		"pipes_root": pipes_root,
		"vertical_root": vertical,
	}


static func _dress_1900_rooms(
	arch: Node3D,
	furn: Node3D,
	lights_root: Node3D,
	rooms: Dictionary,
	mat_brass: Material,
	mat_iron: Material,
	mat_carpet: Material
) -> void:
	for rid: String in rooms:
		var pos: Vector3 = rooms[rid]["center"]
		if rid.contains("302"):
			# Wall-hugging hearth + suite study desk + bordered rug + twin sconces + east-cell dressing
			DetailKit.build_hearth_alcove(furn, pos + Vector3(0.0, 0.0, -2.35), 0.0)
			DetailKit.build_bordered_rug(arch, pos + Vector3(0.0, 0.0, 0.1), Vector2(4.3, 3.7))
			_spawn_furn(furn, "recipe", "bed_turned_down", pos + Vector3(-1.85, 0.0, 1.3), 0.0, Vector3(1.6, 0.9, 2.1))
			_spawn_furn(furn, "recipe", "pedestal_desk", pos + Vector3(1.65, 0.0, 1.15), -PI * 0.5, Vector3(1.5, 0.85, 0.85))
			_spawn_furn(furn, "glb", "manor_chair", pos + Vector3(0.95, 0.0, 1.15), -PI * 0.5 + 0.18, Vector3(0.6, 0.9, 0.6))
			_spawn_furn(furn, "recipe", "banker_lamp", pos + Vector3(1.65, 0.86, 1.0), 0.0, Vector3(0.3, 0.4, 0.3))
			_spawn_furn(furn, "recipe", "book_stack", pos + Vector3(1.70, 0.86, 1.45), 0.2, Vector3(0.35, 0.3, 0.35))
			_spawn_furn(furn, "glb", "manor_chair", pos + Vector3(-0.6, 0.0, -0.4), PI - 0.35, Vector3(0.6, 0.9, 0.6))
			_spawn_furn(furn, "glb", "brass_candle_triple", pos + Vector3(-0.55, 1.55, -2.30), 0.0, Vector3(0.25, 0.35, 0.25))
			# Twin warm wall sconces flanking hearth
			for sx: float in [-1.55, 1.55]:
				var sc := DetailKit.build_lighting_fixture(lights_root, pos + Vector3(sx, 1.95, -2.72), "warm", false)
				if sc != null:
					sc.light_energy = 0.70
					sc.omni_range = 4.8
			# East cell (1,1,0) dressing
			_spawn_furn(furn, "recipe", "bookshelf", pos + Vector3(5.6, 0.0, -2.4), 0.0, Vector3(2.0, 2.3, 0.6))
			_spawn_furn(furn, "recipe", "bench", pos + Vector3(6.0, 0.0, 1.8), 0.0, Vector3(1.8, 0.6, 0.6))
			_spawn_furn(furn, "recipe", "potted_plant", pos + Vector3(4.3, 0.0, -2.2), 0.0, Vector3(0.6, 1.2, 0.6))

		elif rid.contains("304"):
			# Compact 1900 Observatory Room: Desk + Hale + Copper Gas Pipe + Cyan Wall Sconce
			DetailKit.build_bordered_rug(arch, pos + Vector3(0.0, 0.0, -0.2), Vector2(4.4, 4.0))
			_spawn_furn(furn, "recipe", "pedestal_desk", pos + Vector3(-1.3, 0.0, -0.6), 0.15, Vector3(1.5, 0.85, 0.85))
			_spawn_furn(furn, "recipe", "pocket_watch", pos + Vector3(-1.05, 0.86, -0.45), 0.0, Vector3(0.2, 0.1, 0.2))
			_spawn_furn(furn, "recipe", "book_stack", pos + Vector3(-1.72, 0.86, -0.78), 0.25, Vector3(0.35, 0.3, 0.35))
			_spawn_furn(furn, "recipe", "banker_lamp", pos + Vector3(-1.55, 0.86, -0.35), -0.3, Vector3(0.3, 0.4, 0.3))
			_spawn_furn(furn, "glb", "manor_chair", pos + Vector3(-1.25, 0.0, 0.30), PI + 0.2, Vector3(0.6, 0.9, 0.6))
			_spawn_furn(furn, "recipe", "chalkboard", pos + Vector3(-1.1, 0.0, -2.65), 0.0, Vector3(1.6, 2.0, 0.25))
			_spawn_furn(furn, "recipe", "bookshelf", pos + Vector3(2.35, 0.0, -2.50), 0.0, Vector3(2.0, 2.3, 0.6))
			_spawn_furn(furn, "recipe", "privacy_screen", pos + Vector3(2.45, 0.0, 1.55), -0.5, Vector3(1.5, 1.9, 0.25))
			# Real 6.5-head Hale standing in 3/4 view reaching toward copper valve
			var hale_host := Node3D.new()
			hale_host.name = "CompanionHale304"
			hale_host.position = pos + Vector3(0.75, 0.0, -1.65)
			hale_host.rotation.y = -PI * 0.20
			furn.add_child(hale_host)
			if not Roster.attach(hale_host, "hale"):
				_add_visual_box(hale_host, "HaleFallback", Vector3(0, 0.9, 0), Vector3(0.45, 1.8, 0.35), mat_iron)
			_add_solid_box(furn, "Pipe304", pos + Vector3(0.30, 1.8, -2.55), Vector3(0.16, 3.6, 0.16), mat_brass)
			_add_visual_box(furn, "Valve304", pos + Vector3(0.30, 1.35, -2.38), Vector3(0.36, 0.36, 0.09), mat_carpet)
			var cyan_sc := DetailKit.build_lighting_fixture(lights_root, pos + Vector3(1.15, 2.05, -2.56), "cyan", false)
			if cyan_sc != null:
				cyan_sc.light_energy = 2.6
				cyan_sc.omni_range = 7.8

		elif rid.contains("liftside"):
			# Stormveil Liftside Safe Hub: bordered rug, twin warm sconces flanking lift arch, hearth & bench
			DetailKit.build_bordered_rug(arch, pos + Vector3(0.0, 0.0, -0.3), Vector2(4.2, 4.4))
			DetailKit.build_hearth_alcove(furn, pos + Vector3(1.6, 0.0, 1.6), -PI * 0.75)
			_spawn_furn(furn, "recipe", "bench", pos + Vector3(-1.6, 0.0, 1.5), 0.0, Vector3(1.8, 0.6, 0.6))
			_spawn_furn(furn, "glb", "brass_candle_triple", pos + Vector3(-2.1, 0.0, -1.7), 0.0, Vector3(0.35, 0.9, 0.35))
			for sx: float in [-1.55, 1.55]:
				var lsc := DetailKit.build_lighting_fixture(lights_root, pos + Vector3(sx, 2.15, -2.72), "warm", false)
				if lsc != null:
					lsc.light_energy = 1.35
					lsc.omni_range = 5.8

		elif rid.contains("dining"):
			# All 5 cells of F1.5 Dining Terrace (Leyndell stepped terrace + 1900 Grand Hotel salon!)
			# Cell (0,0,0) Hearth corner
			DetailKit.build_hearth_alcove(furn, Vector3(1.1, 1.5, 1.3), PI * 0.25)
			_spawn_furn(furn, "recipe", "privacy_screen", Vector3(4.5, 1.5, 2.4), -0.4, Vector3(1.5, 1.9, 0.25))
			# Long bordered oxblood carpet runner along (0,0,0) -> (0,0,1) -> (0,0,2)
			DetailKit.build_bordered_rug(arch, Vector3(3.2, 1.5, 8.6), Vector2(3.6, 12.6))
			# Cell (0,0,1) Main Banquet Gallery (View 07 hero centerpiece!)
			_spawn_furn(furn, "glb", "manor_table_long", Vector3(3.4, 1.5, 7.9), 0.0, Vector3(1.1, 0.8, 2.0))
			_spawn_furn(furn, "glb", "manor_table_long", Vector3(3.4, 1.5, 10.1), 0.0, Vector3(1.1, 0.8, 2.0))
			for ci in range(3):
				var cz := 7.6 + float(ci) * 1.4
				_spawn_furn(furn, "glb", "manor_chair", Vector3(4.25, 1.5, cz), -PI * 0.5 + (float(ci) - 1.0) * 0.12, Vector3(0.5, 0.85, 0.5))
				_spawn_furn(furn, "glb", "manor_chair", Vector3(2.55 - (0.22 if ci == 1 else 0.0), 1.5, cz), PI * 0.5 + (0.32 if ci == 1 else -0.08), Vector3(0.5, 0.85, 0.5))
			_spawn_furn(furn, "glb", "brass_candle_triple", Vector3(3.4, 2.30, 7.9), 0.0, Vector3(0.3, 0.4, 0.3))
			_spawn_furn(furn, "recipe", "banker_lamp", Vector3(3.4, 2.30, 9.0), 0.0, Vector3(0.3, 0.4, 0.3))
			_spawn_furn(furn, "glb", "brass_candle_triple", Vector3(3.4, 2.30, 10.1), 0.0, Vector3(0.3, 0.4, 0.3))
			for wz: float in [7.5, 10.5]:
				var dsc := DetailKit.build_lighting_fixture(lights_root, Vector3(5.72, 3.55, wz), "warm", false)
				if dsc != null:
					dsc.light_energy = 1.15
					dsc.omni_range = 5.2
			# Cell (0,0,2) Stair landing & pantry framing
			_spawn_furn(furn, "recipe", "crockery_shelf", Vector3(0.7, 1.5, 14.5), PI * 0.5, Vector3(0.55, 2.0, 1.4))
			_spawn_furn(furn, "recipe", "floor_lamp", Vector3(1.1, 1.5, 16.7), 0.0, Vector3(0.4, 1.7, 0.4))
			_spawn_furn(furn, "recipe", "potted_plant", Vector3(4.9, 1.5, 16.7), 0.0, Vector3(0.6, 1.2, 0.6))
			# Cell (1,0,2) Atrium Overlook Terrace + Cell (1,0,0) Gatehouse Mezzanine
			DetailKit.build_bordered_rug(arch, Vector3(9.2, 1.5, 15.0), Vector2(4.0, 4.0))
			_spawn_furn(furn, "recipe", "dining_table", Vector3(10.0, 1.5, 14.2), 0.0, Vector3(1.3, 0.8, 0.9))
			_spawn_furn(furn, "glb", "manor_chair", Vector3(9.3, 1.5, 14.2), PI * 0.5, Vector3(0.5, 0.85, 0.5))
			_spawn_furn(furn, "glb", "manor_table_long", Vector3(9.0, 1.5, 3.0), PI * 0.5, Vector3(2.0, 0.8, 1.1))

		elif rid.contains("pantry"):
			_spawn_furn(furn, "recipe", "work_counter", pos + Vector3(-1.8, 0.0, -1.5), 0.0, Vector3(1.8, 0.95, 0.8))
			_spawn_furn(furn, "recipe", "stove", pos + Vector3(1.8, 0.0, -1.6), 0.0, Vector3(1.1, 1.2, 0.9))
			_spawn_furn(furn, "glb", "supply_crates", pos + Vector3(1.7, 0.0, 1.6), 0.3, Vector3(1.1, 1.0, 1.1))

		elif rid.contains("reading") or rid.contains("archive"):
			_spawn_furn(furn, "recipe", "bookshelf", pos + Vector3(-2.1, 0.0, -1.5), PI * 0.5, Vector3(0.6, 2.3, 2.0))
			_spawn_furn(furn, "recipe", "bookshelf", pos + Vector3(2.1, 0.0, -1.5), -PI * 0.5, Vector3(0.6, 2.3, 2.0))
			_spawn_furn(furn, "recipe", "pedestal_desk", pos + Vector3(0.0, 0.0, 1.4), 0.0, Vector3(1.5, 0.85, 0.85))
			_spawn_furn(furn, "recipe", "book_stack", pos + Vector3(0.3, 0.86, 1.4), 0.2, Vector3(0.35, 0.3, 0.35))
			_spawn_furn(furn, "recipe", "chalkboard", pos + Vector3(0.0, 0.0, -2.4), 0.0, Vector3(1.6, 2.0, 0.25))

		elif rid.contains("clocktower") or rid.contains("desk"):
			DetailKit.build_bordered_rug(arch, pos, Vector2(4.4, 4.0))
			DetailKit.build_hearth_alcove(furn, pos + Vector3(-2.0, 0.0, 1.6), PI * 0.5)
			_spawn_furn(furn, "recipe", "reception_desk", pos + Vector3(0.0, 0.0, 0.6), 0.0, Vector3(2.2, 1.1, 0.9))
			_spawn_furn(furn, "glb", "brass_candle_triple", pos + Vector3(2.1, 0.9, 0.2), 0.0, Vector3(0.35, 0.5, 0.35))
			_spawn_furn(furn, "recipe", "bench", pos + Vector3(1.8, 0.0, -1.9), 0.0, Vector3(1.8, 0.6, 0.6))

		elif rid == "gatehouse_entry":
			_dress_gatehouse_vestibule(arch, furn, mat_carpet, mat_brass)

		elif rid.contains("platform"):
			_spawn_furn(furn, "recipe", "bench", pos + Vector3(-2.0, 0.0, 0.0), PI * 0.5, Vector3(0.6, 0.6, 1.8))
			_spawn_furn(furn, "recipe", "floor_lamp", pos + Vector3(2.0, 0.0, -1.8), 0.0, Vector3(0.4, 1.7, 0.4))

	# Warm Landing Target on F2 (1,1,2) directly below F2.5 L-Gap Drop Well (View 08 focal target!)
	var drop_target := Vector3(8.0, MacroGraph.Y_F2, 16.0)
	DetailKit.build_bordered_rug(arch, drop_target, Vector2(2.8, 2.8))
	_spawn_furn(furn, "recipe", "floor_lamp", drop_target + Vector3(-1.1, 0.0, 0.9), 0.0, Vector3(0.4, 1.7, 0.4))
	_spawn_furn(furn, "glb", "supply_crates", drop_target + Vector3(-1.2, 0.0, -0.8), 0.25, Vector3(1.0, 0.9, 1.0))
	_spawn_furn(furn, "recipe", "bench", drop_target + Vector3(1.1, 0.0, 1.0), -PI * 0.5, Vector3(0.6, 0.6, 1.6))
	var landing_glow := OmniLight3D.new()
	landing_glow.name = "LGapWarmLandingBeacon"
	landing_glow.position = drop_target + Vector3(0.0, 1.85, 0.0)
	landing_glow.light_color = Color("ff9e44")
	landing_glow.light_energy = 3.2
	landing_glow.omni_range = 9.0
	lights_root.add_child(landing_glow)


static func _dress_gatehouse_vestibule(arch: Node3D, furn: Node3D, mat_carpet: Material, mat_brass: Material) -> void:
	# Main oxblood carpet runner with brass trim straight down X = 15.0 to Atrium Archway
	_add_visual_box(arch, "GatehouseMainRunner", Vector3(15.0, 0.015, 6.0), Vector3(2.5, 0.03, 11.4), mat_carpet)
	for sx: float in [13.72, 16.28]:
		_add_visual_box(arch, "RunnerBrassTrim", Vector3(sx, 0.02, 6.0), Vector3(0.07, 0.032, 11.4), mat_brass)
	_add_visual_box(arch, "GatehouseEastRunner", Vector3(19.5, 0.015, 3.0), Vector3(6.6, 0.03, 2.0), mat_carpet)
	# Cast-iron colonnade (Gare d'Orsay vestibule rhythm)
	for cpos: Vector3 in [
		Vector3(13.2, 0.0, 5.8), Vector3(16.8, 0.0, 5.8), Vector3(20.8, 0.0, 5.8),
		Vector3(13.2, 0.0, 11.1), Vector3(16.8, 0.0, 11.1), Vector3(20.8, 0.0, 11.1),
	]:
		DetailKit.build_cast_iron_column(arch, cpos, 4.5)
	# Stormveil 04:00 overhanging riveted iron girder & corbel gallery at Z = 6.2
	DetailKit.build_gatehouse_overhang_gallery(arch, 18.0, 6.2, 11.2, 4.5)
	# Waiting benches, luggage trolleys & paired potted plants framing the archway
	_spawn_furn(furn, "recipe", "bench", Vector3(19.6, 0.0, 8.2), 0.0, Vector3(1.8, 0.6, 0.6))
	_spawn_furn(furn, "recipe", "bench", Vector3(19.6, 0.0, 9.0), PI, Vector3(1.8, 0.6, 0.6))
	_spawn_furn(furn, "recipe", "floor_lamp", Vector3(21.4, 0.0, 8.6), 0.0, Vector3(0.4, 1.7, 0.4))
	DetailKit.build_luggage_trolley(furn, Vector3(17.7, 0.0, 4.4), -0.35)
	DetailKit.build_luggage_trolley(furn, Vector3(13.2, 0.0, 7.6), 0.22)
	_spawn_furn(furn, "recipe", "potted_plant", Vector3(13.4, 0.0, 10.2), 0.0, Vector3(0.6, 1.2, 0.6))
	_spawn_furn(furn, "recipe", "potted_plant", Vector3(16.6, 0.0, 10.2), 0.0, Vector3(0.6, 1.2, 0.6))
	_spawn_furn(furn, "recipe", "bench", Vector3(12.8, 0.0, 3.0), PI * 0.5, Vector3(0.6, 0.6, 1.8))
	_spawn_furn(furn, "recipe", "floor_lamp", Vector3(12.8, 0.0, 1.2), 0.0, Vector3(0.4, 1.7, 0.4))


## Double-faced 1900 Gare d'Orsay ornate golden station clock visible from both N gallery and SW cutaway.
static func _build_gare_dorsay_clock(parent: Node3D, pos: Vector3, mat_brass: Material, mat_walnut: Material, mat_iron: Material) -> void:
	var clk := Node3D.new()
	clk.name = "GareDOrsayGoldenClock"
	clk.position = pos
	parent.add_child(clk)

	var bezel := MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 1.32; tm.outer_radius = 1.58
	bezel.mesh = tm
	bezel.rotation.x = PI * 0.5
	bezel.material_override = mat_brass
	clk.add_child(bezel)

	var face := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 1.35; cm.bottom_radius = 1.35; cm.height = 0.16
	face.mesh = cm
	face.rotation.x = PI * 0.5
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("f6e7c1")
	fmat.emission_enabled = true
	fmat.emission = Color("ffcf7d")
	fmat.emission_energy_multiplier = 1.35
	face.material_override = fmat
	clk.add_child(face)

	# Double-sided ticks & hands so both north gallery (View 03) and south cutaway (View 10) see the ornate dial!
	for side_z: float in [-1.0, 1.0]:
		for i in 12:
			var a := float(i) * TAU / 12.0
			_add_visual_box(clk, "Tick_%d_%d" % [int(side_z), i], Vector3(sin(a) * 1.10, cos(a) * 1.10, side_z * 0.10), Vector3(0.075, 0.22, 0.04), mat_iron)
		_add_visual_box(clk, "HourHand_%d" % int(side_z), Vector3(0.24 * side_z, 0.20, side_z * 0.13), Vector3(0.68, 0.09, 0.04), mat_walnut)
		_add_visual_box(clk, "MinuteHand_%d" % int(side_z), Vector3(-0.07 * side_z, 0.46, side_z * 0.14), Vector3(0.075, 1.02, 0.04), mat_iron)

	_add_visual_box(clk, "ClockSuspensionRod", Vector3(0.0, 1.95, 0.0), Vector3(0.14, 1.30, 0.14), mat_iron)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0.0, 0.0, -1.1)
	glow.light_color = Color("ffd082")
	glow.light_energy = 2.6
	glow.omni_range = 16.0
	clk.add_child(glow)


static func _spawn_furn(parent: Node3D, kind: String, cid: String, pos: Vector3, yaw: float, col_sz: Vector3) -> void:
	var n: Node3D = null
	if kind == "glb":
		n = FurnitureCatalog.spawn_glb(parent, cid, pos, yaw, 0.85, "")
	else:
		n = FurnitureCatalog.spawn_recipe(parent, cid, pos, yaw, {}, "")
	if n != null:
		var body := StaticBody3D.new()
		body.name = "Col_" + cid
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = pos + Vector3(0.0, col_sz.y * 0.5, 0.0)
		body.rotation.y = yaw
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new(); sh.size = col_sz
		cs.shape = sh
		body.add_child(cs)
		parent.add_child(body)


static func _add_solid_box(parent: Node3D, n: String, center: Vector3, sz: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.name = n
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new(); sh.size = sz
	cs.shape = sh
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	parent.add_child(body)


static func _add_visual_box(parent: Node3D, n: String, center: Vector3, sz: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.position = center
	var bm := BoxMesh.new(); bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	parent.add_child(mi)


static func _pair_key(a: Vector3i, b: Vector3i) -> String:
	if a.x < b.x or (a.x == b.x and (a.y < b.y or (a.y == b.y and a.z < b.z))):
		return "%d,%d,%d|%d,%d,%d" % [a.x, a.y, a.z, b.x, b.y, b.z]
	return "%d,%d,%d|%d,%d,%d" % [b.x, b.y, b.z, a.x, a.y, a.z]
