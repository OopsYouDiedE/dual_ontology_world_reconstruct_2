class_name CitadelMacroGraph
extends RefCounted

## Stage 1 & Stage 2 PCG Macro-Architecture Graph for the 1900 Grand Hotel
## & Metropolitan Transit Citadel ("opening_15m_citadel").
##
## Compact 6x6 horizontal envelope (CELL_SIZE = 6.0m -> 36m x 36m footprint)
## across 3 main stories (B1, F1, F2) + 2 split levels (F1.5, F2.5) + B1 Sump.
##
## Grid coordinate convention: Vector3i(gx, layer_y, gz)
##   gx      in [0..5] (West -> East, 6.0m per cell)
##   gz      in [0..5] (North -> South, 6.0m per cell)
##   layer_y:
##     -2 = B1 Lower Sump Vault (y = -7.5m)
##     -1 = B1 Subterranean Boiler & Riveted Gas-Pipe Maze (y = -4.5m)
##      0 = F1 Main Concourse (y = 0.0m) & F1.5 Split-Level Wings (y = +1.5m)
##      1 = F2 Upper Rooms, Mezzanine Gallery & Atrium Headroom Void (y = +4.5m)
##      2 = F2.5 Roof / Clerestory Wall-Hugging Catwalk (y = +7.5m)

const GRID_W: int = 6
const GRID_D: int = 6
const CELL_SIZE: float = 6.0

const Y_B1_SUMP: float = -7.5
const Y_B1: float = -4.5
const Y_F1: float = 0.0
const Y_F15: float = 1.5
const Y_F2: float = 4.5
const Y_F25: float = 7.5

const VALID_POLARITIES: Array[String] = ["warm", "neutral", "cyan"]
const VALID_EDGE_KINDS: Array[String] = [
	"archway",
	"stair_15",
	"stair_45",
	"window",
	"balcony",
	"one_way_gate",
	"one_way_drop",
	"lift",
	"ladder",
	"pipe",
]
const VALID_PIPE_KINDS: Array[String] = ["I", "L", "T", "S", "H"]
const NON_TRAVERSABLE_EDGE_KINDS: Array[String] = ["window", "balcony"]
const VERTICAL_EDGE_KINDS: Array[String] = ["stair_15", "stair_45", "one_way_drop", "lift", "ladder"]
const ONE_WAY_EDGE_KINDS: Array[String] = ["one_way_gate", "one_way_drop"]

## Reserved 2x2 Atrium cells (gx in 2..3, gz in 2..3)
const ATRIUM_FOOTPRINT: Array[Vector2i] = [
	Vector2i(2, 2),
	Vector2i(3, 2),
	Vector2i(2, 3),
	Vector2i(3, 3),
]

## Reserved vertical spine anchors
const LIFT_SHAFT_XZ: Vector2i = Vector2i(4, 2)
const LIFTSIDE_SAFE_XZ: Vector2i = Vector2i(4, 3)
const STAIRWELL_TOWER_XZ: Vector2i = Vector2i(1, 1)
const PANTRY_STAIR_XZ: Vector2i = Vector2i(0, 3)
const B1_INSPECTION_LADDER_XZ: Vector2i = Vector2i(3, 4)


## Generates the complete Stage 1 (vertical spine + macro volume reservation)
## and Stage 2 (interlocking room topology, dual-path loop closure, B1 5-primitive
## pipe graph, and multi-story sightlines) citadel graph deterministically.
static func generate(seed_val: int = 1900) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var cells: Dictionary[Vector3i, Dictionary] = {}
	var room_defs: Dictionary = {}
	var edges: Array[Dictionary] = []

	# -------------------------------------------------------------------------
	# STAGE 1: RESERVE VERTICAL SPINE FIRST
	# -------------------------------------------------------------------------
	# 1A. Central 2x2 double-height Vaulted Foucault Pendulum Atrium (F1 + F2 HEADROOM void)
	_register_room(
		cells,
		room_defs,
		"atrium_pendulum",
		"atrium_hub",
		[
			Vector3i(2, 0, 2),
			Vector3i(3, 0, 2),
			Vector3i(2, 0, 3),
			Vector3i(3, 0, 3),
		],
		Y_F1,
		9.0,
		false,
		"warm",
		["T-01", "P-04", "C-01"],
		"F1"
	)
	_register_room(
		cells,
		room_defs,
		"atrium_pendulum_void",
		"atrium_headroom",
		[
			Vector3i(2, 1, 2),
			Vector3i(3, 1, 2),
			Vector3i(2, 1, 3),
			Vector3i(3, 1, 3),
		],
		Y_F2,
		9.0,
		true,
		"warm",
		[],
		"F2"
	)

	# 1B. Circular Wrought-Iron Vertical Lift Shaft (4,2) across B1, F1, F2
	_register_room(cells, room_defs, "lift_shaft_b1", "lift_shaft", [Vector3i(4, -1, 2)], Y_B1, Y_F1, false, "neutral", ["T-02"], "B1")
	_register_room(cells, room_defs, "lift_shaft_f1", "lift_shaft", [Vector3i(4, 0, 2)], Y_F1, Y_F2, false, "neutral", ["T-02"], "F1")
	_register_room(cells, room_defs, "lift_shaft_f2", "lift_shaft", [Vector3i(4, 1, 2)], Y_F2, 7.35, false, "neutral", ["T-02"], "F2")

	# 1C. Liftside Safe Chamber (4,3) on F1
	_register_room(cells, room_defs, "liftside_safe", "safe_room", [Vector3i(4, 0, 3)], Y_F1, 4.2, false, "warm", ["B-01"], "F1")

	# 1D. Dark Switchback Stairwell Tower (1,1) across F1, F2
	_register_room(cells, room_defs, "stairwell_tower_f1", "stairwell_tower", [Vector3i(1, 0, 1)], Y_F1, Y_F2, false, "neutral", ["S-02", "I-04"], "F1")
	_register_room(cells, room_defs, "stairwell_tower_f2", "stairwell_tower", [Vector3i(1, 1, 1)], Y_F2, 7.35, false, "neutral", ["S-02"], "F2")

	# 1E. Pantry Service Stair (0,3) F1 <-> B1 & Service Pantry Wing
	_register_room(
		cells,
		room_defs,
		"service_pantry",
		"service_pantry",
		[Vector3i(0, 0, 3), Vector3i(1, 0, 3)],
		Y_F1,
		4.0,
		false,
		"neutral",
		["S-03", "U-02"],
		"F1"
	)
	_register_room(
		cells,
		room_defs,
		"b1_pantry_landing",
		"service_stair_landing",
		[Vector3i(0, -1, 3), Vector3i(0, -1, 4)],
		Y_B1,
		-0.5,
		false,
		"neutral",
		["S-03"],
		"B1"
	)

	# -------------------------------------------------------------------------
	# STAGE 2: INTERLOCKING SHARED-WALL ROOMS ACROSS F1, F1.5, F2, F2.5, B1, SUMP
	# -------------------------------------------------------------------------
	# F1 Main Level (y = 0.0m)
	_register_room(
		cells,
		room_defs,
		"gatehouse_entry",
		"gatehouse_entry",
		[Vector3i(2, 0, 0), Vector3i(3, 0, 0), Vector3i(2, 0, 1), Vector3i(3, 0, 1)],
		Y_F1,
		Y_F2,
		false,
		"warm",
		["P-02", "S-01"],
		"F1"
	)
	_register_room(
		cells,
		room_defs,
		"reading_room",
		"reading_room",
		[Vector3i(4, 0, 0), Vector3i(5, 0, 0), Vector3i(4, 0, 1)],
		Y_F1,
		4.2,
		false,
		"warm",
		["C-03", "I-05"],
		"F1"
	)
	_register_room(
		cells,
		room_defs,
		"clocktower_desk",
		"clocktower_desk",
		[Vector3i(1, 0, 4), Vector3i(2, 0, 4), Vector3i(3, 0, 4), Vector3i(4, 0, 4)],
		Y_F1,
		4.5,
		false,
		"cyan",
		["T-01", "T-02", "D-03"],
		"F1"
	)
	_register_room(
		cells,
		room_defs,
		"platform_exit",
		"platform_exit_gate",
		[Vector3i(2, 0, 5), Vector3i(3, 0, 5), Vector3i(4, 0, 5), Vector3i(5, 0, 5), Vector3i(5, 0, 4)],
		Y_F1,
		5.5,
		false,
		"cyan",
		["P-02", "D-03"],
		"F1"
	)

	# F1.5 Split-Level Terraced Wings (y = +1.5m)
	_register_room(
		cells,
		room_defs,
		"dining_salon",
		"terraced_dining_salon",
		[Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, 2), Vector3i(1, 0, 2)],
		Y_F15,
		Y_F2,
		false,
		"warm",
		["S-05", "C-01"],
		"F1.5"
	)
	_register_room(
		cells,
		room_defs,
		"archive_vault",
		"sealed_archive_vault",
		[Vector3i(5, 0, 1), Vector3i(5, 0, 2), Vector3i(5, 0, 3)],
		Y_F15,
		Y_F2,
		false,
		"cyan",
		["I-04", "I-05", "U-02"],
		"F1.5"
	)

	# F2 Upper Story (y = +4.5m)
	_register_room(
		cells,
		room_defs,
		"wake_302",
		"wake_room_302",
		[Vector3i(0, 1, 0), Vector3i(1, 1, 0)],
		Y_F2,
		8.0,
		false,
		"warm",
		["P-02", "S-01"],
		"F2"
	)
	_register_room(
		cells,
		room_defs,
		"charred_304",
		"charred_room_304",
		[Vector3i(2, 1, 0), Vector3i(3, 1, 0)],
		Y_F2,
		8.0,
		false,
		"cyan",
		["S-02", "C-03"],
		"F2"
	)
	_register_room(
		cells,
		room_defs,
		"f2_mezzanine",
		"overlooking_mezzanine",
		[
			Vector3i(2, 1, 1),
			Vector3i(3, 1, 1),
			Vector3i(1, 1, 2),
			Vector3i(1, 1, 3),
			Vector3i(2, 1, 4),
			Vector3i(3, 1, 4),
			Vector3i(4, 1, 3),
		],
		Y_F2,
		7.35,
		false,
		"warm",
		["P-04", "S-05"],
		"F2"
	)

	# F2.5 Roof / Clerestory Wall-Hugging Catwalk (y = +7.5m, never overlaps 2x2 atrium void)
	_register_room(
		cells,
		room_defs,
		"clerestory_catwalk",
		"clerestory_catwalk",
		[
			Vector3i(1, 2, 1),
			Vector3i(2, 2, 1),
			Vector3i(3, 2, 1),
			Vector3i(4, 2, 1),
			Vector3i(4, 2, 2),
			Vector3i(4, 2, 3),
			Vector3i(1, 2, 2),
			Vector3i(1, 2, 3),
		],
		Y_F25,
		10.5,
		false,
		"cyan",
		["P-04", "D-03"],
		"F2.5"
	)

	# B1 Subterranean Boiler & Riveted Gas-Pipe Maze (y = -4.5m)
	_register_room(
		cells,
		room_defs,
		"b1_boiler_room",
		"subterranean_boiler",
		[Vector3i(1, -1, 3), Vector3i(2, -1, 3), Vector3i(2, -1, 2)],
		Y_B1,
		-0.5,
		false,
		"warm",
		["U-02", "C-01"],
		"B1"
	)
	_register_room(
		cells,
		room_defs,
		"b1_pipe_maze",
		"riveted_pipe_maze",
		[Vector3i(3, -1, 2), Vector3i(3, -1, 3), Vector3i(2, -1, 4), Vector3i(1, -1, 4), Vector3i(3, -1, 4)],
		Y_B1,
		-0.5,
		false,
		"cyan",
		["S-05", "T-02", "I-04"],
		"B1"
	)

	# B1 Lower Sump Vault (y = -7.5m)
	_register_room(
		cells,
		room_defs,
		"b1_sump_vault",
		"lower_sump_vault",
		[Vector3i(2, -2, 3), Vector3i(3, -2, 3), Vector3i(2, -2, 4)],
		Y_B1_SUMP,
		-4.8,
		false,
		"cyan",
		["D-03", "U-02"],
		"B1_SUMP"
	)

	# -------------------------------------------------------------------------
	# TOPOLOGY EDGES: DUAL-PATH SPINE + FORCED LOOP CLOSURE (>= 8 CYCLES)
	# -------------------------------------------------------------------------
	# F1 & F1.5 horizontal and split-level connectors
	_add_edge(edges, "gatehouse_entry", "atrium_pendulum", "archway", Vector3i(2, 0, 1), Vector3i(2, 0, 2), true, "Direct Spine under Y+4.5m Overhang")
	_add_edge(edges, "gatehouse_entry", "stairwell_tower_f1", "archway", Vector3i(2, 0, 1), Vector3i(1, 0, 1), true, "Concourse to Dark Stairwell")
	_add_edge(edges, "gatehouse_entry", "reading_room", "archway", Vector3i(3, 0, 0), Vector3i(4, 0, 0), true, "Portico to Reading Room")
	_add_edge(edges, "stairwell_tower_f1", "dining_salon", "stair_15", Vector3i(1, 0, 1), Vector3i(1, 0, 2), true, "Stairwell to F1.5 Dining Terrace")
	_add_edge(edges, "dining_salon", "service_pantry", "stair_15", Vector3i(0, 0, 2), Vector3i(0, 0, 3), true, "Dining Terrace down to Service Pantry")
	_add_edge(edges, "service_pantry", "atrium_pendulum", "one_way_gate", Vector3i(1, 0, 3), Vector3i(2, 0, 3), false, "Pantry to Atrium Back-Latched Gate")
	_add_edge(edges, "service_pantry", "clocktower_desk", "archway", Vector3i(1, 0, 3), Vector3i(1, 0, 4), true, "Pantry Service Passage to Clocktower")
	_add_edge(edges, "atrium_pendulum", "clocktower_desk", "archway", Vector3i(2, 0, 3), Vector3i(2, 0, 4), true, "Atrium South Arch to Clocktower Desk")
	_add_edge(edges, "atrium_pendulum", "lift_shaft_f1", "archway", Vector3i(3, 0, 2), Vector3i(4, 0, 2), true, "Atrium East Grille to Lift Shaft")
	_add_edge(edges, "atrium_pendulum", "liftside_safe", "archway", Vector3i(3, 0, 3), Vector3i(4, 0, 3), true, "Atrium to Liftside Safe Room")
	_add_edge(edges, "lift_shaft_f1", "liftside_safe", "archway", Vector3i(4, 0, 2), Vector3i(4, 0, 3), true, "Lift Vestibule to Safe Room")
	_add_edge(edges, "lift_shaft_f1", "reading_room", "archway", Vector3i(4, 0, 2), Vector3i(4, 0, 1), true, "Lift Shaft to Reading Room Gallery")
	_add_edge(edges, "reading_room", "archive_vault", "stair_15", Vector3i(4, 0, 1), Vector3i(5, 0, 1), true, "Reading Room up to F1.5 Sealed Archive")
	_add_edge(edges, "liftside_safe", "archive_vault", "stair_15", Vector3i(4, 0, 3), Vector3i(5, 0, 3), true, "Liftside Safe up to F1.5 Archive Annex")
	_add_edge(edges, "archive_vault", "platform_exit", "stair_15", Vector3i(5, 0, 3), Vector3i(5, 0, 4), true, "Archive Vault down to Platform Vestibule")
	_add_edge(edges, "liftside_safe", "clocktower_desk", "archway", Vector3i(4, 0, 3), Vector3i(4, 0, 4), true, "Safe Room South Door to Clocktower")
	_add_edge(edges, "clocktower_desk", "platform_exit", "archway", Vector3i(3, 0, 4), Vector3i(3, 0, 5), true, "Clocktower Turnstile to Platform Exit Gate")

	# F2 & F2.5 horizontal and vertical connectors
	_add_edge(edges, "wake_302", "stairwell_tower_f2", "archway", Vector3i(1, 1, 0), Vector3i(1, 1, 1), true, "Wake Room 302 to Dark Stairwell")
	_add_edge(edges, "wake_302", "charred_304", "archway", Vector3i(1, 1, 0), Vector3i(2, 1, 0), true, "302/304 Upper Hallway Door")
	_add_edge(edges, "charred_304", "f2_mezzanine", "archway", Vector3i(2, 1, 0), Vector3i(2, 1, 1), true, "Charred Room 304 to North Mezzanine")
	_add_edge(edges, "stairwell_tower_f2", "f2_mezzanine", "archway", Vector3i(1, 1, 1), Vector3i(1, 1, 2), true, "Dark Stairwell to West Mezzanine")
	_add_edge(edges, "f2_mezzanine", "lift_shaft_f2", "archway", Vector3i(4, 1, 3), Vector3i(4, 1, 2), true, "East Mezzanine to Lift Shaft F2")
	_add_edge(edges, "stairwell_tower_f2", "clerestory_catwalk", "stair_45", Vector3i(1, 1, 1), Vector3i(1, 2, 1), true, "Stairwell Roof Flight to F2.5 Clerestory")
	_add_edge(edges, "f2_mezzanine", "clerestory_catwalk", "ladder", Vector3i(4, 1, 3), Vector3i(4, 2, 3), true, "East Mezzanine Maintenance Ladder to F2.5")

	# Vertical spine & one-way drop/hatch shortcuts
	_add_edge(edges, "stairwell_tower_f1", "stairwell_tower_f2", "stair_45", Vector3i(1, 0, 1), Vector3i(1, 1, 1), true, "Dark Switchback Stairwell F1 <-> F2")
	_add_edge(edges, "lift_shaft_f1", "lift_shaft_f2", "lift", Vector3i(4, 0, 2), Vector3i(4, 1, 2), true, "Wrought-Iron Lift F1 <-> F2")
	_add_edge(edges, "lift_shaft_b1", "lift_shaft_f1", "lift", Vector3i(4, -1, 2), Vector3i(4, 0, 2), true, "Wrought-Iron Lift B1 <-> F1")
	_add_edge(edges, "f2_mezzanine", "dining_salon", "one_way_drop", Vector3i(1, 1, 2), Vector3i(0, 0, 2), false, "L-Gap One-Way Drop (dY = 3.0m to F1.5 Dining Terrace)")
	_add_edge(edges, "service_pantry", "b1_pantry_landing", "stair_45", Vector3i(0, 0, 3), Vector3i(0, -1, 3), true, "Pantry Service Stair F1 <-> B1")
	_add_edge(edges, "b1_pipe_maze", "clocktower_desk", "one_way_gate", Vector3i(3, -1, 4), Vector3i(3, 0, 4), false, "B1 Inspection Ladder & One-Way Hatch to Clocktower")

	# B1 Boiler, Pipe Maze & Lower Sump connectors
	_add_edge(edges, "b1_pantry_landing", "b1_boiler_room", "archway", Vector3i(0, -1, 3), Vector3i(1, -1, 3), true, "Pantry Landing to Boiler Vault")
	_add_edge(edges, "b1_pantry_landing", "b1_pipe_maze", "pipe", Vector3i(0, -1, 4), Vector3i(1, -1, 4), true, "Low Riveted Crawl-Pipe Bypass")
	_add_edge(edges, "b1_boiler_room", "b1_pipe_maze", "pipe", Vector3i(2, -1, 2), Vector3i(3, -1, 2), true, "Primary Riveted Gas-Pipe Bridge")
	_add_edge(edges, "b1_pipe_maze", "lift_shaft_b1", "pipe", Vector3i(3, -1, 2), Vector3i(4, -1, 2), true, "Pipe Manifold to Lift Shaft Pit")
	_add_edge(edges, "b1_boiler_room", "b1_sump_vault", "one_way_drop", Vector3i(2, -1, 3), Vector3i(2, -2, 3), false, "B1 H-Primitive Drop-Hole to Lower Sump (-7.5m)")
	_add_edge(edges, "b1_sump_vault", "b1_pipe_maze", "ladder", Vector3i(2, -2, 4), Vector3i(2, -1, 4), true, "Sump Drainage Ladder back to B1 Pipe Maze")

	# Guaranteed F2.5 L-Gap one-way drop onto F2 West Mezzanine (Stormveil roof-to-gallery loop)
	_add_edge(edges, "clerestory_catwalk", "f2_mezzanine", "one_way_drop", Vector3i(1, 2, 2), Vector3i(1, 1, 2), false, "Clerestory L-Gap Drop onto West Mezzanine")

	# Non-traversable architectural sightline openings (window / balcony)
	_add_edge(edges, "wake_302", "charred_304", "window", Vector3i(1, 1, 0), Vector3i(2, 1, 0), true, "302-to-304 Mullioned Transom Window")
	_add_edge(edges, "f2_mezzanine", "atrium_pendulum", "balcony", Vector3i(2, 1, 1), Vector3i(2, 0, 2), true, "F2 Mezzanine Balustrade over Foucault Pendulum")
	_add_edge(edges, "clerestory_catwalk", "atrium_pendulum", "balcony", Vector3i(2, 2, 1), Vector3i(2, 0, 2), true, "F2.5 Clerestory Overlook into Atrium Vault")
	_add_edge(edges, "charred_304", "f2_mezzanine", "window", Vector3i(3, 1, 0), Vector3i(3, 1, 1), true, "304 Observatory Foreshadowing Window to Atrium")
	_add_edge(edges, "dining_salon", "atrium_pendulum", "balcony", Vector3i(1, 0, 2), Vector3i(2, 0, 2), true, "F1.5 Dining Terrace Balcony overlooking Atrium")
	_add_edge(edges, "dining_salon", "gatehouse_entry", "balcony", Vector3i(1, 0, 0), Vector3i(2, 0, 0), true, "F1.5 Dining Mezzanine Balcony overlooking Gatehouse")
	_add_edge(edges, "f2_mezzanine", "platform_exit", "balcony", Vector3i(2, 1, 4), Vector3i(2, 0, 5), true, "South Mezzanine Vantage to Platform Exit")

	# -------------------------------------------------------------------------
	# B1 5-PRIMITIVE 3D PIPE GRAPH (I, L, T, S, H)
	# -------------------------------------------------------------------------
	var b1_pipes: Array[Dictionary] = _build_b1_pipes(rng)

	# -------------------------------------------------------------------------
	# MULTI-STORY ARCHITECTURAL SIGHTLINES
	# -------------------------------------------------------------------------
	var sightlines: Array[Dictionary] = _build_sightlines()

	# -------------------------------------------------------------------------
	# GRAPH METRICS & INVARIANT COMPUTATION
	# -------------------------------------------------------------------------
	var metrics: Dictionary = _compute_metrics(cells, room_defs, edges, b1_pipes, sightlines, seed_val)

	return {
		"seed": seed_val,
		"envelope": {
			"grid_w": GRID_W,
			"grid_d": GRID_D,
			"cell_size": CELL_SIZE,
			"footprint_m": Vector2(float(GRID_W) * CELL_SIZE, float(GRID_D) * CELL_SIZE),
		},
		"cells": cells,
		"edges": edges,
		"b1_pipes": b1_pipes,
		"sightlines": sightlines,
		"metrics": metrics,
	}


## Validates all Stage 1 & Stage 2 architectural invariants.
## Returns an empty Array[String] on success, or a list of error strings.
static func validate(graph: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var cells: Dictionary = graph.get("cells", {})
	var edges: Array = graph.get("edges", [])
	var b1_pipes: Array = graph.get("b1_pipes", [])
	var sightlines: Array = graph.get("sightlines", [])
	var metrics: Dictionary = graph.get("metrics", {})

	# 1. Compact 6x6 horizontal bounds & valid cell schema
	for coord in cells.keys():
		if not (coord is Vector3i):
			errors.append("Non-Vector3i cell key found.")
			continue
		var c: Vector3i = coord
		if c.x < 0 or c.x >= GRID_W or c.z < 0 or c.z >= GRID_D:
			errors.append("Cell out of 6x6 bounds: %s" % str(c))
		var data: Dictionary = cells[c]
		var pol: String = str(data.get("polarity", ""))
		if not VALID_POLARITIES.has(pol):
			errors.append("Invalid polarity '%s' at %s" % [pol, str(c)])
		var rules: Array = data.get("rules", [])
		if rules.size() > 3:
			errors.append("Room '%s' exceeds 3 rules (%d)" % [str(data.get("room_id", "")), rules.size()])

	# 2. Reserved Atrium Headroom Mask (F2 cells (2..3, 1, 2..3) must be is_atrium_void = true)
	for xz in ATRIUM_FOOTPRINT:
		var f2_coord := Vector3i(xz.x, 1, xz.y)
		if not cells.has(f2_coord) or not bool(cells[f2_coord].get("is_atrium_void", false)):
			errors.append("Missing F2 atrium headroom void at %s" % str(f2_coord))
		var f25_coord := Vector3i(xz.x, 2, xz.y)
		if cells.has(f25_coord) and not bool(cells[f25_coord].get("is_atrium_void", false)):
			errors.append("F2.5 structure clips into reserved atrium void at %s" % str(f25_coord))

	# 3. Reserved vertical spines exist
	for ly in [-1, 0, 1]:
		if not cells.has(Vector3i(LIFT_SHAFT_XZ.x, ly, LIFT_SHAFT_XZ.y)):
			errors.append("Missing lift shaft cell at layer %d" % ly)
	if not cells.has(Vector3i(LIFTSIDE_SAFE_XZ.x, 0, LIFTSIDE_SAFE_XZ.y)):
		errors.append("Missing F1 Liftside Safe Room at (4,0,3)")
	for ly in [0, 1]:
		if not cells.has(Vector3i(STAIRWELL_TOWER_XZ.x, ly, STAIRWELL_TOWER_XZ.y)):
			errors.append("Missing stairwell tower at layer %d" % ly)
	if not cells.has(Vector3i(PANTRY_STAIR_XZ.x, 0, PANTRY_STAIR_XZ.y)) or not cells.has(Vector3i(PANTRY_STAIR_XZ.x, -1, PANTRY_STAIR_XZ.y)):
		errors.append("Missing Pantry Service Stair at (0,3)")
	if not cells.has(Vector3i(B1_INSPECTION_LADDER_XZ.x, -1, B1_INSPECTION_LADDER_XZ.y)) or not cells.has(Vector3i(B1_INSPECTION_LADDER_XZ.x, 0, B1_INSPECTION_LADDER_XZ.y)):
		errors.append("Missing B1 Inspection Ladder anchor at (3,4)")

	# 4. Edge kinds & cyclomatic complexity >= 8
	var one_way_count: int = 0
	for e in edges:
		var k: String = str(e.get("kind", ""))
		if not VALID_EDGE_KINDS.has(k):
			errors.append("Invalid edge kind: %s" % k)
		if ONE_WAY_EDGE_KINDS.has(k):
			one_way_count += 1
	if int(metrics.get("cyclomatic_loops", 0)) < 8:
		errors.append("Cyclomatic loops < 8: %d" % int(metrics.get("cyclomatic_loops", 0)))
	if one_way_count < 2:
		errors.append("One-way shortcuts < 2: %d" % one_way_count)
	if int(metrics.get("connected_components", 99)) != 1:
		errors.append("Graph is not a single connected component: %d" % int(metrics.get("connected_components", 0)))
	if int(metrics.get("max_rules_per_room", 99)) > 3:
		errors.append("max_rules_per_room exceeds 3: %d" % int(metrics.get("max_rules_per_room", 0)))

	# 5. All 5 B1 pipe primitives (I, L, T, S, H) present
	var seen_pipes: Dictionary = {}
	for p in b1_pipes:
		var pk: String = str(p.get("kind", ""))
		if not VALID_PIPE_KINDS.has(pk):
			errors.append("Invalid B1 pipe primitive kind: %s" % pk)
		seen_pipes[pk] = true
	for req_k in VALID_PIPE_KINDS:
		if not seen_pipes.has(req_k):
			errors.append("Missing required B1 pipe primitive: %s" % req_k)

	if sightlines.size() < 4:
		errors.append("Too few sightlines: %d" % sightlines.size())

	return errors


static func cell_center_world(coord: Vector3i, floor_y: float) -> Vector3:
	return Vector3(
		(float(coord.x) + 0.5) * CELL_SIZE,
		floor_y,
		(float(coord.z) + 0.5) * CELL_SIZE
	)


static func _register_room(
	cells: Dictionary[Vector3i, Dictionary],
	room_defs: Dictionary,
	room_id: String,
	role: String,
	coords: Array[Vector3i],
	floor_y: float,
	ceiling_y: float,
	is_atrium_void: bool,
	polarity: String,
	rules: Array[String],
	story: String
) -> void:
	var clamped_rules: Array[String] = []
	for i in range(mini(rules.size(), 3)):
		clamped_rules.append(rules[i])

	room_defs[room_id] = {
		"room_id": room_id,
		"role": role,
		"story": story,
		"is_atrium_void": is_atrium_void,
		"polarity": polarity,
		"rules": clamped_rules,
		"cells": coords.duplicate(),
	}

	for c in coords:
		cells[c] = {
			"room_id": room_id,
			"role": role,
			"story": story,
			"floor_y": floor_y,
			"ceiling_y": ceiling_y,
			"is_atrium_void": is_atrium_void,
			"headroom_reserved": is_atrium_void,
			"polarity": polarity,
			"rules": clamped_rules.duplicate(),
		}


static func _add_edge(
	edges: Array[Dictionary],
	from_room: String,
	to_room: String,
	kind: String,
	from_cell: Vector3i,
	to_cell: Vector3i,
	bidirectional: bool,
	label: String
) -> void:
	edges.append({
		"from": from_room,
		"to": to_room,
		"kind": kind,
		"from_cell": from_cell,
		"to_cell": to_cell,
		"bidirectional": bidirectional,
		"label": label,
	})


static func _build_b1_pipes(rng: RandomNumberGenerator) -> Array[Dictionary]:
	# 5-primitive riveted gas-pipe graph (I, L, T, S, H) spanning B1 (-4.5m)
	# with catwalk tops and drop-holes (H) into the Lower Sump Vault (-7.5m).
	var pipe_y: float = Y_B1 + 1.2
	var upper_pipe_y: float = Y_B1 + 2.4
	var alt_catwalk: bool = rng.randi_range(0, 1) == 1

	var specs: Array[Dictionary] = [
		# Pantry landing -> Boiler intake
		_pipe_node(Vector3i(0, -1, 3), pipe_y, 0.0, "L", true, "b1_pantry_landing"),
		_pipe_node(Vector3i(1, -1, 3), pipe_y, 90.0, "T", true, "b1_boiler_room"),
		# Boiler main manifold with H drop-hole to Lower Sump (-7.5m)
		_pipe_node(Vector3i(2, -1, 3), pipe_y, 0.0, "H", false, "b1_boiler_room"),
		_pipe_node(Vector3i(2, -1, 2), upper_pipe_y, 0.0, "S", true, "b1_boiler_room"),
		# Central gas-pipe bridge into Pipe Maze & Lift Shaft Pit (Leyndell dual-manifold + drop offset)
		_pipe_node(Vector3i(3, -1, 2), upper_pipe_y, 0.0, "T", true, "b1_pipe_maze", {"radius": 0.90, "parallel_twin": true, "twin_dy": -1.15, "twin_z_offset": 2.25, "cross_elbow_dy": -1.25}),
		_pipe_node(Vector3i(4, -1, 2), upper_pipe_y, 0.0, "I", true, "lift_shaft_b1", {"radius": 0.86, "parallel_twin": true, "twin_dy": -1.15, "twin_z_offset": 2.25}),
		# Pipe Maze south branch with secondary H drop-hole and S riser to Clocktower hatch
		_pipe_node(Vector3i(3, -1, 3), pipe_y, 180.0, "H", alt_catwalk, "b1_pipe_maze", {"radius": 0.88, "cross_elbow_dy": 1.25, "cross_x": 0.9}),
		_pipe_node(Vector3i(3, -1, 4), pipe_y, 270.0, "S", true, "b1_pipe_maze"),
		# West return crawl-pipe loop back to Pantry landing
		_pipe_node(Vector3i(2, -1, 4), pipe_y, 90.0, "I", true, "b1_pipe_maze"),
		_pipe_node(Vector3i(1, -1, 4), pipe_y, 90.0, "I", alt_catwalk, "b1_pipe_maze"),
		_pipe_node(Vector3i(0, -1, 4), pipe_y, 270.0, "L", true, "b1_pantry_landing"),
	]
	return specs


static func _pipe_node(
	cell: Vector3i,
	pipe_y: float,
	rot_y: float,
	kind: String,
	has_catwalk_top: bool,
	room_id: String,
	opts: Dictionary = {}
) -> Dictionary:
	return {
		"pos": cell_center_world(cell, pipe_y),
		"rot_y": rot_y,
		"kind": kind,
		"has_catwalk_top": has_catwalk_top,
		"cell": cell,
		"room_id": room_id,
		"opts": opts,
	}


static func _build_sightlines() -> Array[Dictionary]:
	return [
		{
			"from_pos": cell_center_world(Vector3i(2, 1, 1), Y_F2 + 1.6),
			"to_pos": Vector3(3.0 * CELL_SIZE, Y_F1 + 1.8, 3.0 * CELL_SIZE),
			"label": "F2 Mezzanine to F1 Foucault Pendulum",
			"from_room": "f2_mezzanine",
			"to_room": "atrium_pendulum",
		},
		{
			"from_pos": cell_center_world(Vector3i(2, 1, 4), Y_F2 + 1.6),
			"to_pos": cell_center_world(Vector3i(3, 0, 5), Y_F1 + 1.6),
			"label": "F2 South Mezzanine to Platform Exit Gate",
			"from_room": "f2_mezzanine",
			"to_room": "platform_exit",
		},
		{
			"from_pos": cell_center_world(Vector3i(1, 1, 2), Y_F2 + 1.5),
			"to_pos": cell_center_world(Vector3i(0, 0, 2), Y_F15 + 1.0),
			"label": "F2 L-Gap Overlook to F1.5 Dining Terrace (dY = 3.0m)",
			"from_room": "f2_mezzanine",
			"to_room": "dining_salon",
		},
		{
			"from_pos": cell_center_world(Vector3i(1, 1, 0), Y_F2 + 1.5),
			"to_pos": cell_center_world(Vector3i(2, 1, 0), Y_F2 + 1.5),
			"label": "Wake Room 302 to Charred Room 304 Window",
			"from_room": "wake_302",
			"to_room": "charred_304",
		},
		{
			"from_pos": cell_center_world(Vector3i(2, 2, 1), Y_F25 + 1.5),
			"to_pos": Vector3(3.0 * CELL_SIZE, Y_F1 + 1.2, 3.0 * CELL_SIZE),
			"label": "F2.5 Clerestory Catwalk to F1 Pendulum Pit",
			"from_room": "clerestory_catwalk",
			"to_room": "atrium_pendulum",
		},
		{
			"from_pos": cell_center_world(Vector3i(2, 0, 0), Y_F1 + 1.6),
			"to_pos": Vector3(3.0 * CELL_SIZE, Y_F1 + 2.5, 3.0 * CELL_SIZE),
			"label": "Gatehouse Entry under Y+4.5m Overhang to Atrium Pendulum",
			"from_room": "gatehouse_entry",
			"to_room": "atrium_pendulum",
		},
		{
			"from_pos": cell_center_world(Vector3i(1, 0, 2), Y_F15 + 1.5),
			"to_pos": Vector3(3.0 * CELL_SIZE, Y_F1 + 1.8, 3.0 * CELL_SIZE),
			"label": "F1.5 Terraced Dining Overlook to Atrium Floor",
			"from_room": "dining_salon",
			"to_room": "atrium_pendulum",
		},
		{
			"from_pos": cell_center_world(Vector3i(2, -1, 3), Y_B1 + 1.2),
			"to_pos": cell_center_world(Vector3i(2, -2, 3), Y_B1_SUMP + 0.8),
			"label": "B1 Boiler H-Drop-Hole to Lower Sump Vault (-7.5m)",
			"from_room": "b1_boiler_room",
			"to_room": "b1_sump_vault",
		},
	]


static func _compute_metrics(
	cells: Dictionary[Vector3i, Dictionary],
	room_defs: Dictionary,
	edges: Array[Dictionary],
	b1_pipes: Array[Dictionary],
	sightlines: Array[Dictionary],
	seed_val: int
) -> Dictionary:
	# Walkable rooms exclude reserved headroom void volumes
	var walkable_rooms: Array[String] = []
	var max_rules_per_room: int = 0
	for rid in room_defs.keys():
		var rd: Dictionary = room_defs[rid]
		var r_count: int = (rd.get("rules", []) as Array).size()
		if r_count > max_rules_per_room:
			max_rules_per_room = r_count
		if not bool(rd.get("is_atrium_void", false)):
			walkable_rooms.append(str(rid))

	# Build undirected simple-graph adjacency over traversable edges for cyclomatic complexity
	var adj: Dictionary = {}
	for rid in walkable_rooms:
		adj[rid] = []

	var unique_traversable_pairs: Dictionary = {}
	var vertical_connectors: int = 0
	var one_way_shortcuts: int = 0

	for e in edges:
		var k: String = str(e.get("kind", ""))
		if VERTICAL_EDGE_KINDS.has(k):
			vertical_connectors += 1
		if ONE_WAY_EDGE_KINDS.has(k):
			one_way_shortcuts += 1
		if NON_TRAVERSABLE_EDGE_KINDS.has(k):
			continue
		var u: String = str(e.get("from", ""))
		var v: String = str(e.get("to", ""))
		if not adj.has(u) or not adj.has(v) or u == v:
			continue
		var pair_key: String = ("%s|%s" % [u, v]) if u < v else ("%s|%s" % [v, u])
		if not unique_traversable_pairs.has(pair_key):
			unique_traversable_pairs[pair_key] = true
			(adj[u] as Array).append(v)
			(adj[v] as Array).append(u)

	# Connected components via BFS
	var visited: Dictionary = {}
	var components: int = 0
	for rid in walkable_rooms:
		if visited.has(rid):
			continue
		components += 1
		var queue: Array[String] = [rid]
		visited[rid] = true
		while not queue.is_empty():
			var curr: String = queue.pop_front()
			for nxt in adj[curr]:
				if not visited.has(nxt):
					visited[nxt] = true
					queue.append(str(nxt))

	var v_count: int = walkable_rooms.size()
	var e_trav_count: int = unique_traversable_pairs.size()
	var cyclomatic_loops: int = e_trav_count - v_count + components

	var pipe_primitives: Dictionary = {}
	for p in b1_pipes:
		pipe_primitives[str(p.get("kind", ""))] = true

	return {
		"seed": seed_val,
		"room_count": v_count,
		"cell_count": cells.size(),
		"edge_count": edges.size(),
		"traversable_edge_count": e_trav_count,
		"connected_components": components,
		"cyclomatic_loops": cyclomatic_loops,
		"vertical_connectors": vertical_connectors,
		"one_way_shortcuts": one_way_shortcuts,
		"sightline_count": sightlines.size(),
		"max_rules_per_room": max_rules_per_room,
		"b1_pipe_count": b1_pipes.size(),
		"b1_pipe_primitives_used": pipe_primitives.size(),
	}
