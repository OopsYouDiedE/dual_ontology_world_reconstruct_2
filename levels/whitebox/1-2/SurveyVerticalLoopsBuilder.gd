class_name SurveyVerticalLoopsBuilder
extends RefCounted
## Builds Level 1-2's 3D Folded Survey Gallery & Multi-Tier Perimeter Catwalk Network
## (y = 0.0m -> +1.6m -> +3.4m -> +4.8m) completely clear of the 9x9 polyomino board interior.
## Every stair uses non-colliding visual treads + smooth ~24-deg ramp colliders for zero-stuck physics,
## and every elevated/perimeter edge is enclosed with 1.05m+ safety railings to prevent map fall-offs.


const MonolithicStairBuilder := preload("res://levels/_shared/MonolithicStairBuilder.gd")


static func build(parent: Node3D, owner_root: Node, add_box: Callable, make_mat: Callable, make_emissive: Callable) -> void:
	var grp := Node3D.new()
	grp.name = "SurveyVerticalLoops"
	parent.add_child(grp)
	grp.owner = owner_root

	var deck_mat: Material = make_mat.call(Color(0.27, 0.29, 0.33), 0.74, 0.12)
	var upper_mat: Material = make_mat.call(Color(0.32, 0.35, 0.40), 0.68, 0.18)
	var brass_rail: Material = make_mat.call(Color(0.76, 0.58, 0.24), 0.36, 0.78)
	var iron_mat: Material = make_mat.call(Color(0.20, 0.22, 0.26), 0.50, 0.65)
	var copper_pipe: Material = make_mat.call(Color(0.68, 0.28, 0.18), 0.40, 0.68)
	var valve_red: Material = make_mat.call(Color(0.84, 0.14, 0.12), 0.32, 0.35)
	var dial_white: Material = make_mat.call(Color(0.92, 0.94, 0.95), 0.25, 0.05)
	var cyan_strip: Material = make_emissive.call(Color(0.24, 0.88, 0.94), Color(0.18, 0.84, 0.94), 1.45, 0.30, 0.10)
	var gold_strip: Material = make_emissive.call(Color(0.98, 0.82, 0.40), Color(1.0, 0.78, 0.30), 1.45, 0.30, 0.20)

	# ── 1. HB INTERIOR ASCENT RAMP (x=1.55, z: +2.25 -> -2.35, y: 0.0 -> +3.4m, zero overhead collision!) ──
	# HB is 3x3 (x in [-3.6, +3.6], z in [-3.6, +3.6]). Ramp sits cleanly in the open central shaft
	# between PuzzleConsole (x<=0.79) and Oculus_DeckE (x>=2.30), landing flush onto Oculus_DeckN (z<=-2.30).
	MonolithicStairBuilder.build_flight(grp, owner_root, "HB_AscStair", Vector3(1.55, 0.00, 2.25), Vector3(1.55, 3.40, -2.25), 1.20, 14, deck_mat, null, true, 1.20)

	# ── 2. HB UPPER OCULUS RING (y = +3.40m, strictly inside HB 3x3 [-3.6, +3.6], zero overlap with Obstacles!) ──
	add_box.call(grp, "Oculus_DeckN", Vector3(-3.60, 3.24, -3.60), Vector3(3.60, 3.40, -2.30), upper_mat, true)
	add_box.call(grp, "Oculus_DeckS", Vector3(-3.60, 3.24, 2.30), Vector3(3.60, 3.40, 3.60), upper_mat, true)
	add_box.call(grp, "Oculus_DeckW", Vector3(-3.60, 3.24, -2.30), Vector3(-2.30, 3.40, 2.30), upper_mat, true)
	add_box.call(grp, "Oculus_DeckE", Vector3(2.30, 3.24, -2.30), Vector3(3.60, 3.40, 2.30), upper_mat, true)
	# Outer & inner safety railings on Oculus Ring (leaving clean openings for HB_AscRampCol & Skywalk_North)
	add_box.call(grp, "Oculus_RailNW", Vector3(-3.60, 3.40, -3.60), Vector3(1.50, 4.45, -3.52), brass_rail, true)
	add_box.call(grp, "Oculus_RailNE", Vector3(3.30, 3.40, -3.60), Vector3(3.60, 4.45, -3.52), brass_rail, true)
	add_box.call(grp, "Oculus_RailS", Vector3(-3.60, 3.40, 3.52), Vector3(3.60, 4.45, 3.60), brass_rail, true)
	add_box.call(grp, "Oculus_RailW", Vector3(-3.60, 3.40, -3.52), Vector3(-3.52, 4.45, 3.52), brass_rail, true)
	add_box.call(grp, "Oculus_RailE", Vector3(3.52, 3.40, -3.52), Vector3(3.60, 4.45, 3.52), brass_rail, true)
	add_box.call(grp, "Oculus_InnerRailN_W", Vector3(-2.30, 3.40, -2.38), Vector3(0.95, 4.45, -2.30), brass_rail, true)
	add_box.call(grp, "Oculus_InnerRailS", Vector3(-2.30, 3.40, 2.30), Vector3(2.30, 4.45, 2.38), brass_rail, true)
	add_box.call(grp, "Oculus_InnerRailW", Vector3(-2.38, 3.40, -2.30), Vector3(-2.30, 4.45, 2.30), brass_rail, true)
	add_box.call(grp, "Oculus_InnerRailE", Vector3(2.30, 3.40, -2.30), Vector3(2.38, 4.45, 2.30), brass_rail, true)
	# Glowing brass-gold guide strips on Oculus Ring
	add_box.call(grp, "Oculus_GlowN", Vector3(-3.30, 3.42, -3.02), Vector3(3.30, 3.46, -2.90), gold_strip, false)
	add_box.call(grp, "Oculus_GlowS", Vector3(-3.30, 3.42, 2.90), Vector3(3.30, 3.46, 3.02), gold_strip, false)

	# ── 3. UNOBSTRUCTED NORTH CARDINAL SKYWALK (y = +3.40m, x in [1.50, 3.30] along column gx=5!) ──
	# Runs cleanly above empty cells (5,2), (5,0) and level-0 L_GravityAqueduct tail (5,1) (wall top 3.20m),
	# completely avoiding double-height Comp_SkylightAtrium (6,4)-(7,4), EastArchive (8,4), and WestWorkshop (0,4).
	add_box.call(grp, "Skywalk_North", Vector3(1.50, 3.24, -11.40), Vector3(3.30, 3.40, -3.60), upper_mat, true)
	add_box.call(grp, "Skywalk_NorthGlow", Vector3(2.34, 3.42, -11.20), Vector3(2.46, 3.46, -3.80), cyan_strip, false)
	add_box.call(grp, "Skywalk_NorthRailW", Vector3(1.50, 3.40, -11.40), Vector3(1.58, 4.45, -3.60), brass_rail, true)
	add_box.call(grp, "Skywalk_NorthRailE", Vector3(3.22, 3.40, -11.40), Vector3(3.30, 4.45, -3.60), brass_rail, true)

	# ── 4. EAST PERIMETER CATWALK (x in [11.40, 13.40], descends +3.40m -> +1.60m -> 0.0m Southward) ──
	add_box.call(grp, "PerimE_NorthHighDeck", Vector3(11.40, 3.24, -11.40), Vector3(13.40, 3.40, -1.20), upper_mat, true)
	add_box.call(grp, "PerimE_HighPad", Vector3(11.40, 3.24, -1.20), Vector3(13.40, 3.40, 1.20), upper_mat, true)
	MonolithicStairBuilder.build_flight(grp, owner_root, "PerimE_Desc1Stair", Vector3(12.40, 3.40, 1.20), Vector3(12.40, 1.60, 5.12), 1.82, 9, deck_mat, null, true, 1.96)
	# East Mid Mezzanine (y = +1.60m, z in [5.12, 8.20]) — clear unobstructed walkway
	add_box.call(grp, "PerimE_MidDeck", Vector3(11.40, 1.44, 5.12), Vector3(13.40, 1.60, 8.20), deck_mat, true)
	MonolithicStairBuilder.build_flight(grp, owner_root, "PerimE_Desc2Stair", Vector3(12.40, 1.60, 8.20), Vector3(12.40, 0.00, 11.40), 1.82, 8, deck_mat, null, true, 1.96)
	# Continuous East outer & inner safety railings (zero fall-off risk along high deck, ramps, and mid deck)
	add_box.call(grp, "PerimE_OuterRailHigh", Vector3(13.30, 3.40, -13.40), Vector3(13.40, 4.45, 1.20), brass_rail, true)
	add_box.call(grp, "PerimE_OuterRailDesc1", Vector3(13.30, 1.60, 1.20), Vector3(13.40, 4.45, 5.12), brass_rail, true)
	add_box.call(grp, "PerimE_OuterRailMid", Vector3(13.30, 1.60, 5.12), Vector3(13.40, 2.85, 8.20), brass_rail, true)
	add_box.call(grp, "PerimE_OuterRailDesc2", Vector3(13.30, 0.00, 8.20), Vector3(13.40, 2.65, 13.40), brass_rail, true)
	add_box.call(grp, "PerimE_InnerRailHigh", Vector3(11.40, 3.40, -11.40), Vector3(11.48, 4.45, 1.20), brass_rail, true)
	add_box.call(grp, "PerimE_InnerRailDesc1", Vector3(11.40, 1.60, 1.20), Vector3(11.48, 4.45, 5.12), brass_rail, true)
	add_box.call(grp, "PerimE_InnerRailMid", Vector3(11.40, 1.60, 5.12), Vector3(11.48, 2.85, 8.20), brass_rail, true)
	add_box.call(grp, "PerimE_InnerRailDesc2", Vector3(11.40, 0.00, 8.20), Vector3(11.48, 2.65, 11.40), brass_rail, true)

	# ── 5. SOUTH MAINTENANCE TRENCH (y = 0.0m, z in [11.40, 13.40], x in [-13.40, +13.40]) ──
	add_box.call(grp, "PerimS_Floor", Vector3(-13.40, -0.18, 11.40), Vector3(13.40, 0.00, 13.40), deck_mat, true)
	add_box.call(grp, "PerimS_RailS", Vector3(-13.40, 0.00, 13.30), Vector3(13.40, 1.15, 13.40), brass_rail, true)
	add_box.call(grp, "PerimS_RailN", Vector3(-11.40, 0.00, 11.40), Vector3(11.40, 1.05, 11.48), brass_rail, true)
	# South Relay Console landmark (unobstructed trench walkway)
	add_box.call(grp, "PerimS_RelayConsole", Vector3(-0.55, 0.02, 12.82), Vector3(0.55, 1.18, 13.22), brass_rail, true)
	add_box.call(grp, "PerimS_RelayGlow", Vector3(-0.36, 0.90, 12.74), Vector3(0.36, 1.10, 12.80), gold_strip, false)

	# ── 6. WEST WORKSHOP OVERLOOK CATWALK (x in [-13.40, -11.40], ascends 0.0m -> +1.60m -> +3.40m Northward) ──
	MonolithicStairBuilder.build_flight(grp, owner_root, "PerimW_Asc1Stair", Vector3(-12.40, 0.00, 11.40), Vector3(-12.40, 1.60, 8.08), 1.82, 8, deck_mat, null, true, 1.96)
	# West Mid Workshop Overlook (y = +1.60m, z in [3.20, 8.08]) — clear unobstructed walkway
	add_box.call(grp, "PerimW_MidDeck", Vector3(-13.40, 1.44, 3.20), Vector3(-11.40, 1.60, 8.08), deck_mat, true)
	MonolithicStairBuilder.build_flight(grp, owner_root, "PerimW_Asc2Stair", Vector3(-12.40, 1.60, 3.20), Vector3(-12.40, 3.40, -0.72), 1.82, 9, deck_mat, null, true, 1.96)
	# West High Gallery (y = +3.40m, z in [-11.40, -0.72]) connecting North Overpass
	add_box.call(grp, "PerimW_HighDeck", Vector3(-13.40, 3.24, -11.40), Vector3(-11.40, 3.40, -0.72), upper_mat, true)
	# Continuous West outer & inner safety railings
	add_box.call(grp, "PerimW_OuterRailHigh", Vector3(-13.40, 3.40, -13.40), Vector3(-13.30, 4.45, -0.72), brass_rail, true)
	add_box.call(grp, "PerimW_OuterRailAsc2", Vector3(-13.40, 1.60, -0.72), Vector3(-13.30, 4.45, 3.20), brass_rail, true)
	add_box.call(grp, "PerimW_OuterRailMid", Vector3(-13.40, 1.60, 3.20), Vector3(-13.30, 2.85, 8.08), brass_rail, true)
	add_box.call(grp, "PerimW_OuterRailAsc1", Vector3(-13.40, 0.00, 8.08), Vector3(-13.30, 2.65, 13.40), brass_rail, true)
	add_box.call(grp, "PerimW_InnerRailHigh", Vector3(-11.48, 3.40, -11.40), Vector3(-11.40, 4.45, -0.72), brass_rail, true)
	add_box.call(grp, "PerimW_InnerRailAsc2", Vector3(-11.48, 1.60, -0.72), Vector3(-11.40, 4.45, 3.20), brass_rail, true)
	add_box.call(grp, "PerimW_InnerRailMid", Vector3(-11.48, 1.60, 3.20), Vector3(-11.40, 2.85, 8.08), brass_rail, true)
	add_box.call(grp, "PerimW_InnerRailAsc1", Vector3(-11.48, 0.00, 8.08), Vector3(-11.40, 2.65, 11.40), brass_rail, true)

	# ── 7. NORTH HIGH-ALTITUDE OVERPASS (y = +3.40m, z in [-13.40, -11.40], x in [-13.40, +13.40]) ──
	add_box.call(grp, "PerimN_Deck", Vector3(-13.40, 3.24, -13.40), Vector3(13.40, 3.40, -11.40), upper_mat, true)
	add_box.call(grp, "PerimN_RailW", Vector3(-13.40, 3.40, -13.40), Vector3(-10.00, 4.45, -13.30), brass_rail, true)
	add_box.call(grp, "PerimN_RailMid", Vector3(-8.04, 3.40, -13.40), Vector3(8.04, 4.45, -13.30), brass_rail, true)
	add_box.call(grp, "PerimN_RailE", Vector3(10.00, 3.40, -13.40), Vector3(13.40, 4.45, -13.30), brass_rail, true)
	# Inner South railings on North Overpass (leaving clean opening x in [1.50, 3.30] for Skywalk_North)
	add_box.call(grp, "PerimN_InnerRailW", Vector3(-11.40, 3.40, -11.48), Vector3(1.50, 4.45, -11.40), brass_rail, true)
	add_box.call(grp, "PerimN_InnerRailE", Vector3(3.30, 3.40, -11.48), Vector3(11.40, 4.45, -11.40), brass_rail, true)
	add_box.call(grp, "PerimN_CyanGuide", Vector3(-12.80, 3.42, -12.46), Vector3(12.80, 3.46, -12.34), cyan_strip, false)

	# ── 8. UPPER OBSERVATORY CROWN LOOP (y = +3.40m -> +4.80m -> +3.40m, NE -> N-Crown -> NW) ──
	add_box.call(grp, "Crown_EastPad", Vector3(8.04, 3.24, -15.20), Vector3(10.00, 3.40, -13.40), upper_mat, true)
	MonolithicStairBuilder.build_flight(grp, owner_root, "Crown_AscStair", Vector3(8.04, 3.40, -14.30), Vector3(4.10, 4.80, -14.30), 1.62, 7, upper_mat, null, true, 1.76)
	# Observatory Crown Bridge (y = +4.80m, x in [-4.10, +4.10], z in [-15.20, -13.40])
	add_box.call(grp, "Crown_Bridge", Vector3(-4.10, 4.64, -15.20), Vector3(4.10, 4.80, -13.40), upper_mat, true)
	add_box.call(grp, "Crown_GoldGuide", Vector3(-3.80, 4.82, -14.38), Vector3(3.80, 4.86, -14.26), gold_strip, false)
	# Crown Descent Ramp (x: -4.10 -> -8.08, y: 4.80 -> 3.40) -> NW Pad connecting back to PerimN_Deck
	MonolithicStairBuilder.build_flight(grp, owner_root, "Crown_DescStair", Vector3(-4.10, 4.80, -14.30), Vector3(-8.04, 3.40, -14.30), 1.62, 7, upper_mat, null, true, 1.76)
	add_box.call(grp, "Crown_WestPad", Vector3(-10.00, 3.24, -15.20), Vector3(-8.04, 3.40, -13.40), upper_mat, true)
	# Crown outer & inner safety railings
	add_box.call(grp, "Crown_OuterRailN", Vector3(-10.00, 3.40, -15.20), Vector3(10.00, 5.95, -15.10), brass_rail, true)
	add_box.call(grp, "Crown_OuterRailE", Vector3(9.90, 3.40, -15.10), Vector3(10.00, 4.45, -13.40), brass_rail, true)
	add_box.call(grp, "Crown_OuterRailW", Vector3(-10.00, 3.40, -15.10), Vector3(-9.90, 4.45, -13.40), brass_rail, true)
	add_box.call(grp, "Crown_InnerRailS", Vector3(-8.04, 3.40, -13.48), Vector3(8.04, 5.95, -13.40), brass_rail, true)

	# ── 8b. CONTINUOUS OVERHEAD PERIMETER WATER MAINS (Y = floor_y + 2.58m, 100% elbow/flange terminated) ──
	var pipe_hi_y := 3.40 + 2.58 # 5.98m (above +3.40m decks)
	var pipe_mid_y := 1.60 + 2.58 # 4.18m (above +1.60m mid decks)
	var pipe_lo_y := 0.00 + 2.58 # 2.58m (above +0.00m south trench)
	# North Overpass + Skywalk_North overhead main (drops cleanly at rail edge x=1.56, clear of walkway!)
	_add_pipe_run(grp, owner_root, "PerimPipe_North", Vector3(-12.40, pipe_hi_y, -12.40), Vector3(12.40, pipe_hi_y, -12.40), copper_pipe, brass_rail)
	_add_pipe_run(grp, owner_root, "PerimPipe_SkywalkN", Vector3(2.40, pipe_hi_y, -12.40), Vector3(2.40, pipe_hi_y, -3.56), copper_pipe, brass_rail)
	_add_pipe_run(grp, owner_root, "PerimPipe_SkywalkShift", Vector3(2.40, pipe_hi_y, -3.56), Vector3(1.56, pipe_hi_y, -3.56), copper_pipe, brass_rail)
	_add_pipe_run(grp, owner_root, "PerimPipe_SkywalkDrop", Vector3(1.56, pipe_hi_y, -3.56), Vector3(1.56, 3.40, -3.56), copper_pipe, brass_rail)
	# East stepped overhead run (maintains >= 2.58m clearance above High, Desc1, Mid, Desc2, and Low)
	_add_pipe_run(grp, owner_root, "PerimPipe_EastHigh", Vector3(12.40, pipe_hi_y, -12.40), Vector3(12.40, pipe_hi_y, 5.12), copper_pipe, brass_rail)
	_add_pipe_run(grp, owner_root, "PerimPipe_EastDrop1", Vector3(12.40, pipe_hi_y, 5.12), Vector3(12.40, pipe_mid_y, 5.12), copper_pipe, brass_rail)
	_add_pipe_run(grp, owner_root, "PerimPipe_EastMid", Vector3(12.40, pipe_mid_y, 5.12), Vector3(12.40, pipe_mid_y, 11.40), copper_pipe, brass_rail)
	_add_pipe_run(grp, owner_root, "PerimPipe_EastDrop2", Vector3(12.40, pipe_mid_y, 11.40), Vector3(12.40, pipe_lo_y, 11.40), copper_pipe, brass_rail)
	_add_pipe_run(grp, owner_root, "PerimPipe_EastLow", Vector3(12.40, pipe_lo_y, 11.40), Vector3(12.40, pipe_lo_y, 12.40), copper_pipe, brass_rail)
	# South Trench overhead run (2.58m above 0.0m floor)
	_add_pipe_run(grp, owner_root, "PerimPipe_South", Vector3(12.40, pipe_lo_y, 12.40), Vector3(-12.40, pipe_lo_y, 12.40), copper_pipe, brass_rail)
	# West stepped overhead run (maintains >= 2.58m clearance above Low, Asc1, Mid, Asc2, and High)
	_add_pipe_run(grp, owner_root, "PerimPipe_WestLow", Vector3(-12.40, pipe_lo_y, 12.40), Vector3(-12.40, pipe_lo_y, 11.40), copper_pipe, brass_rail)
	_add_pipe_run(grp, owner_root, "PerimPipe_WestRise1", Vector3(-12.40, pipe_lo_y, 11.40), Vector3(-12.40, pipe_mid_y, 11.40), copper_pipe, brass_rail)
	_add_pipe_run(grp, owner_root, "PerimPipe_WestMid", Vector3(-12.40, pipe_mid_y, 11.40), Vector3(-12.40, pipe_mid_y, 3.20), copper_pipe, brass_rail)
	_add_pipe_run(grp, owner_root, "PerimPipe_WestRise2", Vector3(-12.40, pipe_mid_y, 3.20), Vector3(-12.40, pipe_hi_y, 3.20), copper_pipe, brass_rail)
	_add_pipe_run(grp, owner_root, "PerimPipe_WestHigh", Vector3(-12.40, pipe_hi_y, 3.20), Vector3(-12.40, pipe_hi_y, -12.40), copper_pipe, brass_rail)
	# Cast-iron gantry arches supporting overhead perimeter pipes (clear of walkways)
	for gx in [-8.0, 0.0, 8.0]:
		add_box.call(grp, "GantryPostN_L_%d" % int(gx), Vector3(gx - 0.06, 3.40, -13.38), Vector3(gx + 0.06, pipe_hi_y + 0.14, -13.26), iron_mat, false)
		add_box.call(grp, "GantryPostN_R_%d" % int(gx), Vector3(gx - 0.06, 3.40, -11.52), Vector3(gx + 0.06, pipe_hi_y + 0.14, -11.40), iron_mat, false)
		add_box.call(grp, "GantryBeamN_%d" % int(gx), Vector3(gx - 0.05, pipe_hi_y + 0.06, -13.34), Vector3(gx + 0.05, pipe_hi_y + 0.16, -11.44), iron_mat, false)
		add_box.call(grp, "GantryPostS_L_%d" % int(gx), Vector3(gx - 0.06, 0.00, 13.26), Vector3(gx + 0.06, pipe_lo_y + 0.14, 13.38), iron_mat, false)
		add_box.call(grp, "GantryPostS_R_%d" % int(gx), Vector3(gx - 0.06, 0.00, 11.40), Vector3(gx + 0.06, pipe_lo_y + 0.14, 11.52), iron_mat, false)
		add_box.call(grp, "GantryBeamS_%d" % int(gx), Vector3(gx - 0.05, pipe_lo_y + 0.06, 11.44), Vector3(gx + 0.05, pipe_lo_y + 0.16, 13.34), iron_mat, false)
	# Prominent large red/brass spoked handwheel valves & 0.48m high-contrast pressure gauges at key outer nodes
	_add_perimeter_valve_station(grp, owner_root, "PerimS_ValveStation", Vector3(1.10, 0.00, 13.10), 0.0, copper_pipe, iron_mat, brass_rail, valve_red, dial_white)
	_add_perimeter_valve_station(grp, owner_root, "PerimN_ValveStation", Vector3(0.00, 3.40, -13.10), 180.0, copper_pipe, iron_mat, brass_rail, valve_red, dial_white)

	# ── 8c. MAIN-BUILDING OVERHEAD WATER BRANCHES (水管连着主建筑: HB / EastArchive / SouthVault / WestWorkshop / EXIT) ──
	# Overhead water branches tie perimeter mains directly into the fixed main-building landmarks at ceiling height
	_add_pipe_run(grp, owner_root, "MainBranch_Water_SouthVault", Vector3(0.0, pipe_lo_y, 12.40), Vector3(0.0, pipe_lo_y, 9.60), copper_pipe, brass_rail)
	_add_pipe_run(grp, owner_root, "MainBranch_Water_HB_Header", Vector3(1.56, pipe_lo_y, -3.56), Vector3(1.56, pipe_lo_y, 3.56), copper_pipe, brass_rail)
	_add_pipe_run(grp, owner_root, "MainBranch_Water_EastArchive", Vector3(12.40, pipe_mid_y, 5.12), Vector3(9.60, pipe_mid_y, 5.12), copper_pipe, brass_rail)
	_add_pipe_run(grp, owner_root, "MainBranch_Water_WestWorkshop", Vector3(-12.40, pipe_mid_y, 3.20), Vector3(-9.60, pipe_mid_y, 3.20), copper_pipe, brass_rail)
	_add_pipe_run(grp, owner_root, "MainBranch_Water_ExitTower", Vector3(-9.60, pipe_hi_y, -12.40), Vector3(-9.60, pipe_hi_y, -9.60), copper_pipe, brass_rail)

	# ── 8d. FLOOR & WALL-HUGGING BLACK FLAT ELECTRICAL CABLES (电线以黑色扁平线贴附地面与墙壁) ──
	var flat_black_cable: Material = make_mat.call(Color(0.065, 0.070, 0.082), 0.68, 0.14)
	# HB -> SouthVault floor-hugging black flat trunk cable (y = 0.006..0.020m, width 0.12m)
	add_box.call(grp, "FlatCable_HB_To_SouthVault", Vector3(-0.06, 0.006, 3.56), Vector3(0.06, 0.020, 11.40), flat_black_cable, false)
	# HB -> South Trench perimeter floor flat cable
	add_box.call(grp, "FlatCable_SouthTrench_Run", Vector3(-12.40, 0.006, 12.10), Vector3(12.40, 0.020, 12.22), flat_black_cable, false)
	# HB -> EastArchive floor/wall flat cable branch
	add_box.call(grp, "FlatCable_HB_EastStem", Vector3(3.56, 0.006, -0.06), Vector3(6.20, 0.020, 0.06), flat_black_cable, false)
	# Skywalk_North deck-hugging black flat cable (y = 3.404..3.418m) linking HB Oculus -> North Overpass -> EXIT
	add_box.call(grp, "FlatCable_SkywalkN", Vector3(1.74, 3.404, -12.34), Vector3(1.86, 3.418, -3.56), flat_black_cable, false)
	add_box.call(grp, "FlatCable_NorthOverpass", Vector3(-10.20, 3.404, -12.16), Vector3(1.86, 3.418, -12.04), flat_black_cable, false)
	# Wall-hugging vertical flat cable riser along HB inner north-east pilaster (0.014m flush against wall)
	add_box.call(grp, "FlatCable_HB_WallRiser", Vector3(1.74, 0.020, -3.58), Vector3(1.86, 3.418, -3.566), flat_black_cable, false)

	# ── 9. TIER-DIFFERENTIATED ATMOSPHERIC LIGHTING ──
	_add_omni(grp, owner_root, "LoopLight_Oculus", Vector3(0.0, 5.8, -4.0), Color(1.0, 0.86, 0.56), 1.45, 16.0)
	_add_omni(grp, owner_root, "LoopLight_SouthTrench", Vector3(0.0, 2.2, 12.4), Color(1.0, 0.72, 0.36), 1.45, 16.0)
	_add_omni(grp, owner_root, "LoopLight_EastMezz", Vector3(12.4, 3.8, 6.5), Color(0.96, 0.82, 0.52), 1.35, 14.0)
	_add_omni(grp, owner_root, "LoopLight_WestMezz", Vector3(-12.4, 3.8, 4.5), Color(0.96, 0.82, 0.52), 1.35, 14.0)
	_add_omni(grp, owner_root, "LoopLight_NorthOverpass", Vector3(0.0, 6.4, -12.4), Color(0.45, 0.84, 0.96), 1.65, 18.0)
	_add_omni(grp, owner_root, "LoopLight_Crown", Vector3(0.0, 7.2, -14.3), Color(1.0, 0.88, 0.52), 1.60, 16.0)


static func _add_ramp_collider(parent: Node, owner_root: Node, nm: String, p_start: Vector3, p_end: Vector3, width: float) -> void:
	var body := StaticBody3D.new()
	body.name = nm
	var diff := p_end - p_start
	var length := diff.length()
	var mid := (p_start + p_end) * 0.5
	var forward := diff.normalized()
	var right := forward.cross(Vector3.UP).normalized()
	if right.length() < 0.01:
		right = Vector3.RIGHT
	var up := right.cross(forward).normalized()
	var basis := Basis(right, up, -forward)
	body.transform = Transform3D(basis, mid - up * 0.08)
	var cs := CollisionShape3D.new()
	cs.name = "Col"
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, 0.16, length + 0.18)
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)
	cs.owner = owner_root
	body.owner = owner_root


static func _add_pipe_run(parent: Node, owner_root: Node, nm: String, p0: Vector3, p1: Vector3, pipe_mat: Material, flange_mat: Material) -> void:
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.05:
		return
	var mi := MeshInstance3D.new()
	mi.name = nm
	var cm := CylinderMesh.new()
	cm.top_radius = 0.058
	cm.bottom_radius = 0.058
	cm.height = length
	cm.radial_segments = 10
	mi.mesh = cm
	mi.material_override = pipe_mat
	mi.set_meta("whitebox_preserve", true)
	var mid := (p0 + p1) * 0.5
	var up_axis := diff / length
	var ref := Vector3.RIGHT if absf(up_axis.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x_axis := up_axis.cross(ref).normalized()
	var z_axis := x_axis.cross(up_axis).normalized()
	mi.transform = Transform3D(Basis(x_axis, up_axis, z_axis), mid)
	parent.add_child(mi)
	mi.owner = owner_root
	# 90-degree brass elbow/flange spheres at both ends (100% zero open cut ends)
	for ei in range(2):
		var pt := p0 if ei == 0 else p1
		var j := MeshInstance3D.new()
		j.name = "%s_Joint_%d" % [nm, ei]
		var sm := SphereMesh.new()
		sm.radius = 0.088
		sm.height = 0.176
		sm.radial_segments = 10
		sm.rings = 6
		j.mesh = sm
		j.material_override = flange_mat
		j.position = pt
		j.set_meta("whitebox_preserve", true)
		parent.add_child(j)
		j.owner = owner_root


static func _add_perimeter_valve_station(
	parent: Node,
	owner_root: Node,
	nm: String,
	pos: Vector3,
	yaw_deg: float,
	pipe_mat: Material,
	iron_mat: Material,
	brass_mat: Material,
	red_mat: Material,
	dial_mat: Material
) -> void:
	var st := Node3D.new()
	st.name = nm
	st.position = pos
	st.rotation_degrees.y = yaw_deg
	st.set_meta("whitebox_preserve", true)
	parent.add_child(st)
	st.owner = owner_root
	# Vertical riser connecting deck flange to overhead pipe (y = 2.58m)
	_add_cyl_local(st, owner_root, "DeckFlange", Vector3(0.0, 0.03, 0.0), 0.16, 0.06, iron_mat, Vector3.ZERO)
	_add_cyl_local(st, owner_root, "Riser", Vector3(0.0, 1.29, 0.0), 0.055, 2.58, pipe_mat, Vector3.ZERO)
	_add_cyl_local(st, owner_root, "TopElbow", Vector3(0.0, 2.58, 0.0), 0.095, 0.14, brass_mat, Vector3.ZERO)
	_add_cyl_local(st, owner_root, "TopTie", Vector3(0.0, 2.58, -0.35), 0.052, 0.70, pipe_mat, Vector3(90.0, 0.0, 0.0))
	# Prominent large red/brass spoked handwheel (diameter 0.60m)
	_add_cyl_local(st, owner_root, "WheelStem", Vector3(0.0, 1.05, -0.14), 0.03, 0.24, brass_mat, Vector3(90.0, 0.0, 0.0))
	for i in range(8):
		var a := float(i) * TAU / 8.0
		var seg := MeshInstance3D.new()
		seg.name = "WheelRim_%d" % i
		var bm := BoxMesh.new()
		bm.size = Vector3(0.24, 0.052, 0.048)
		seg.mesh = bm
		seg.material_override = red_mat
		seg.position = Vector3(cos(a) * 0.28, 1.05 + sin(a) * 0.28, -0.24)
		seg.rotation.z = a + PI * 0.5
		seg.set_meta("whitebox_preserve", true)
		st.add_child(seg)
		seg.owner = owner_root
	for i in range(4):
		var sp := MeshInstance3D.new()
		sp.name = "WheelSpoke_%d" % i
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(0.54, 0.032, 0.028)
		sp.mesh = bm2
		sp.material_override = brass_mat
		sp.position = Vector3(0.0, 1.05, -0.24)
		sp.rotation.z = float(i) * PI * 0.25
		sp.set_meta("whitebox_preserve", true)
		st.add_child(sp)
		sp.owner = owner_root
	# High-contrast pressure gauge (diameter 0.48m -> radius 0.24m)
	_add_cyl_local(st, owner_root, "GaugeCasing", Vector3(0.0, 1.78, -0.12), 0.24, 0.09, brass_mat, Vector3(90.0, 0.0, 0.0))
	_add_cyl_local(st, owner_root, "GaugeDial", Vector3(0.0, 1.78, -0.17), 0.205, 0.014, dial_mat, Vector3(90.0, 0.0, 0.0))
	var ndl := MeshInstance3D.new()
	ndl.name = "GaugeNeedle"
	var nbm := BoxMesh.new()
	nbm.size = Vector3(0.024, 0.17, 0.016)
	ndl.mesh = nbm
	ndl.material_override = red_mat
	ndl.position = Vector3(0.04, 1.82, -0.184)
	ndl.rotation_degrees.z = -35.0
	ndl.set_meta("whitebox_preserve", true)
	st.add_child(ndl)
	ndl.owner = owner_root


static func _add_cyl_local(parent: Node, owner_root: Node, nm: String, pos: Vector3, rad: float, h: float, mat: Material, rot_deg: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nm
	var cm := CylinderMesh.new()
	cm.top_radius = rad
	cm.bottom_radius = rad
	cm.height = h
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.set_meta("whitebox_preserve", true)
	parent.add_child(mi)
	mi.owner = owner_root


static func _add_omni(parent: Node, owner_root: Node, nm: String, pos: Vector3, col: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.name = nm
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 0.65
	l.shadow_enabled = false
	parent.add_child(l)
	l.owner = owner_root
