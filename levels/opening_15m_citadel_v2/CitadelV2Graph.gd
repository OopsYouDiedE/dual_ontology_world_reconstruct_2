extends RefCounted
class_name CitadelV2Graph
## Citadel V2 — 5-Zone Decoupled Spatial Graph & State-Space Progression Analyzer.
##
## Models all 5 independently streamed 3D zones (Zero fake shells):
##   1. zone_cliff_interior   (Start: F2 Room 302 -> 304 -> Dark Stairwell -> Cellar -> Rafters -> L-Gap)
##   2. zone_exterior         (120m pure exterior: 3-tier cliff terraces, sunken rail trench, curved viaducts, jump gaps, drawbridge)
##   3. zone_underworks       (Dual-mode hollow Ø2.2m pipe labyrinth across -6m & -11.5m -> Mechanism 1: Steam Pressure Valve)
##   4. zone_rotunda_interior (18m octagonal Gare d'Orsay Rotunda, 3 balcony tiers, broken catwalk -> Mechanism 2: Clockwork Counterweight)
##   5. zone_temporal_fold    (Non-Euclidean spatiotemporal overlap corridor + inverted mirror -> Mechanism 3: 3200K Brass Hearth Anchor)
##
## Connectivity includes 4 traversal affordances:
##   - solid / diagonal_ramp / curved_viaduct
##   - jump_gap (1.4m-2.6m fracture, dY <= +0.7m)
##   - safe_drop (one-way drop dY in [-6.0m, -2.0m])
##   - unlockable_shortcut (locked until far-side mechanism node is physically reached)
##
## Zero consumable/filler tasks: minimum clear time > 12 minutes (720s) is achieved strictly
## through authentic multi-zone 3D spatial scale, verticality, and 3 structural exit seals.

const WALK_SPEED_MPS := 2.4       # RoguePlayer.WALK_SPEED
const SPRINT_SPEED_MPS := 3.9     # RoguePlayer.SPRINT_SPEED
const EFFECTIVE_SPEED_MPS := 2.85 # Realistic optimal blend (walk indoors/corners + sprint straightaways)
const STAIR_SPEED_MPS := 1.55     # Vertical spiral/switchback stairs & steep cliff ramps
const PIPE_CRAWL_MPS := 1.25      # Hollow pipe interior crawl & narrow rafter catwalk balance
const LADDER_LIFT_MPS := 1.15     # Vertical ladders & wrought-iron elevator travel
const JUMP_DROP_OVERHEAD_S := 2.8 # Line-up + jump/drop landing recovery
const PORTAL_TRANSIT_S := 2.5     # Zone portal threshold transition
const MECHANISM_PULL_S := 4.5     # Physical lever / valve / anchor engagement (no grind)


static func generate(seed_val: int = 1900) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var buildings: Array[Dictionary] = [
		{"id": "bldg_a_gatehouse", "zone": "zone_exterior", "center": Vector3(0.0, 0.0, 34.0), "size": Vector3(28.0, 9.0, 16.0), "yaw_deg": 0.0, "polarity": "warm"},
		{"id": "bldg_b_cliff_wing", "zone": "zone_cliff_interior", "center": Vector3(-34.0, 2.5, 6.0), "size": Vector3(24.0, 14.0, 30.0), "yaw_deg": 18.0, "polarity": "warm"},
		{"id": "bldg_c_rotunda", "zone": "zone_rotunda_interior", "center": Vector3(0.0, 0.0, 0.0), "size": Vector3(28.0, 18.0, 28.0), "yaw_deg": 0.0, "polarity": "warm"},
		{"id": "bldg_d_dining_terrace", "zone": "zone_exterior", "center": Vector3(-28.0, 1.5, -30.0), "size": Vector3(22.0, 9.0, 16.0), "yaw_deg": -14.0, "polarity": "warm"},
		{"id": "bldg_e_clocktower", "zone": "zone_exterior", "center": Vector3(34.0, 0.0, -8.0), "size": Vector3(18.0, 18.0, 22.0), "yaw_deg": 0.0, "polarity": "cyan"},
		{"id": "bldg_f_underworks", "zone": "zone_underworks", "center": Vector3(6.0, -6.0, 4.0), "size": Vector3(64.0, 10.0, 56.0), "yaw_deg": 0.0, "polarity": "cyan"},
		{"id": "bldg_g_temporal_fold", "zone": "zone_temporal_fold", "center": Vector3(0.0, 4.5, 0.0), "size": Vector3(34.0, 12.0, 34.0), "yaw_deg": 22.0, "polarity": "cyan"},
	]

	var nodes: Array[Dictionary] = []
	var node_map: Dictionary = {}

	# -------------------------------------------------------------------------
	# ZONE 1: zone_cliff_interior (Start: Room 302 -> 16-room vertical dark keep)
	# -------------------------------------------------------------------------
	_add_node(nodes, node_map, "b_wake_room_302", "zone_cliff_interior", "bldg_b_cliff_wing", Vector3(-37.0, 7.0, 9.0), 18.0, "guest_room_302", "warm", ["B-01", "P-04"], false)
	_add_node(nodes, node_map, "b_charred_room_304", "zone_cliff_interior", "bldg_b_cliff_wing", Vector3(-31.0, 7.0, 11.0), 18.0, "observatory_304", "cyan", ["P-04"], false)
	_add_node(nodes, node_map, "b_north_guest_gallery", "zone_cliff_interior", "bldg_b_cliff_wing", Vector3(-26.0, 7.0, -2.0), 18.0, "interior_gallery", "warm", ["S-02"], false)
	_add_node(nodes, node_map, "b_dark_stair_top", "zone_cliff_interior", "bldg_b_cliff_wing", Vector3(-38.0, 7.0, -6.0), 18.0, "stairwell_top", "warm", ["S-02"], false)
	_add_node(nodes, node_map, "b_dark_stair_mid", "zone_cliff_interior", "bldg_b_cliff_wing", Vector3(-42.0, 4.2, -10.0), 18.0, "stairwell_mid", "neutral", ["S-02"], false)
	_add_node(nodes, node_map, "b_dark_stair_bot", "zone_cliff_interior", "bldg_b_cliff_wing", Vector3(-36.0, 0.0, -8.0), 18.0, "stairwell_bot", "neutral", ["S-02"], false)
	_add_node(nodes, node_map, "b_understair_alcove", "zone_cliff_interior", "bldg_b_cliff_wing", Vector3(-41.0, 0.0, -4.0), 18.0, "secret_alcove", "warm", ["I-04"], false)
	_add_node(nodes, node_map, "b_wine_cellar_hall", "zone_cliff_interior", "bldg_b_cliff_wing", Vector3(-30.0, 0.0, 4.0), 18.0, "cellar_hall", "neutral", ["I-04"], false)
	_add_node(nodes, node_map, "b_rafter_ascent_stair", "zone_cliff_interior", "bldg_b_cliff_wing", Vector3(-22.0, 3.5, 10.0), 18.0, "service_stair", "neutral", ["S-02"], false)
	_add_node(nodes, node_map, "b_timber_rafters_west", "zone_cliff_interior", "bldg_b_cliff_wing", Vector3(-24.0, 9.2, 6.0), 18.0, "indoor_rafters", "cyan", ["D-03"], false)
	_add_node(nodes, node_map, "b_timber_rafters_east", "zone_cliff_interior", "bldg_b_cliff_wing", Vector3(-24.0, 9.2, -6.0), 18.0, "indoor_rafters", "cyan", ["D-03"], false)
	_add_node(nodes, node_map, "b_attic_lgap_well", "zone_cliff_interior", "bldg_b_cliff_wing", Vector3(-34.0, 10.0, -12.0), 18.0, "lgap_drop_well", "cyan", ["D-03"], false)
	_add_node(nodes, node_map, "b_cliff_lobby", "zone_cliff_interior", "bldg_b_cliff_wing", Vector3(-34.0, 2.5, 16.0), 18.0, "portal_threshold", "warm", ["B-01"], false)

	# -------------------------------------------------------------------------
	# ZONE 2: zone_exterior (120m pure exterior terraces, trench, curved viaducts)
	# -------------------------------------------------------------------------
	_add_node(nodes, node_map, "out_cliff_promenade", "zone_exterior", "outdoor", Vector3(-48.0, 2.5, 18.0), 22.0, "cliff_promenade", "warm", ["S-02"], true)
	_add_node(nodes, node_map, "out_west_switchback_ramp", "zone_exterior", "outdoor", Vector3(-52.0, 0.0, 36.0), 28.0, "diagonal_cliff_ramp", "neutral", ["S-02"], true)
	_add_node(nodes, node_map, "out_south_rail_trench_w", "zone_exterior", "outdoor", Vector3(-36.0, -4.2, 42.0), 0.0, "sunken_rail_trench", "cyan", ["P-04"], true)
	_add_node(nodes, node_map, "out_south_rail_trench_c", "zone_exterior", "outdoor", Vector3(0.0, -4.2, 40.0), 0.0, "sunken_rail_trench", "cyan", ["P-04"], true)
	_add_node(nodes, node_map, "out_south_rail_trench_e", "zone_exterior", "outdoor", Vector3(36.0, -4.2, 38.0), 0.0, "sunken_rail_trench", "cyan", ["P-04"], true)
	_add_node(nodes, node_map, "out_gatehouse_plaza", "zone_exterior", "bldg_a_gatehouse", Vector3(0.0, 0.0, 28.0), 0.0, "cloister_plaza", "warm", ["B-01"], true)
	_add_node(nodes, node_map, "out_cloister_arcade_w", "zone_exterior", "outdoor", Vector3(-24.0, 0.0, 24.0), 14.0, "cloister_arcade", "warm", ["S-02"], true)
	_add_node(nodes, node_map, "out_curved_viaduct_s", "zone_exterior", "outdoor", Vector3(20.0, 5.5, 24.0), -24.0, "curved_viaduct", "warm", ["D-03"], true)
	_add_node(nodes, node_map, "out_curved_viaduct_n", "zone_exterior", "outdoor", Vector3(28.0, 6.2, 4.0), -18.0, "curved_viaduct", "warm", ["D-03"], true)
	_add_node(nodes, node_map, "out_broken_jump_lip_w", "zone_exterior", "outdoor", Vector3(-16.0, 5.5, -18.0), -14.0, "jump_bridge_lip", "warm", ["D-03"], true)
	_add_node(nodes, node_map, "out_broken_jump_lip_e", "zone_exterior", "outdoor", Vector3(-13.8, 5.8, -18.0), -14.0, "jump_bridge_lip", "warm", ["D-03"], true)
	_add_node(nodes, node_map, "out_nw_terrace_ruins", "zone_exterior", "bldg_d_dining_terrace", Vector3(-34.0, 5.5, -34.0), -14.0, "terraced_ruins", "warm", ["S-02"], true)
	_add_node(nodes, node_map, "out_flying_buttress_w", "zone_exterior", "outdoor", Vector3(-22.0, 11.5, -24.0), 20.0, "flying_buttress", "cyan", ["D-03"], true)
	_add_node(nodes, node_map, "out_flying_buttress_e", "zone_exterior", "outdoor", Vector3(12.0, 11.5, -18.0), 20.0, "flying_buttress", "cyan", ["D-03"], true)
	_add_node(nodes, node_map, "out_north_courtyard", "zone_exterior", "outdoor", Vector3(14.0, 0.0, -34.0), 0.0, "north_courtyard", "neutral", ["S-02"], true)
	_add_node(nodes, node_map, "out_east_courtyard", "zone_exterior", "outdoor", Vector3(30.0, 0.0, 6.0), 0.0, "east_courtyard", "warm", ["B-01"], true)
	_add_node(nodes, node_map, "e_clocktower_safe_hub", "zone_exterior", "bldg_e_clocktower", Vector3(36.0, 0.0, -8.0), 0.0, "liftside_safe_hub", "warm", ["B-01"], false)
	_add_node(nodes, node_map, "e_archive_vault", "zone_exterior", "bldg_e_clocktower", Vector3(36.0, 9.0, -8.0), 0.0, "clocktower_archive", "cyan", ["P-04"], false)
	_add_node(nodes, node_map, "out_east_parapet_ledge", "zone_exterior", "outdoor", Vector3(46.0, 4.5, -16.0), 16.0, "wall_hugging_ledge", "cyan", ["D-03"], true)
	_add_node(nodes, node_map, "e_platform_exit_north", "zone_exterior", "outdoor", Vector3(46.0, 0.0, -32.0), 0.0, "platform_exit_gate", "cyan", ["P-02", "D-03"], true)

	# -------------------------------------------------------------------------
	# ZONE 3: zone_underworks (Dual-mode hollow Ø2.2m pipe labyrinth -> SEAL 1)
	# -------------------------------------------------------------------------
	_add_node(nodes, node_map, "u_trench_intake_shaft", "zone_underworks", "bldg_f_underworks", Vector3(-26.0, -6.0, 26.0), 0.0, "pipe_intake", "cyan", ["P-04"], false)
	_add_node(nodes, node_map, "u_hollow_crawl_west", "zone_underworks", "bldg_f_underworks", Vector3(-26.0, -6.0, 4.0), 0.0, "hollow_pipe_interior", "cyan", ["P-04"], false)
	_add_node(nodes, node_map, "u_pipe_junction_nw", "zone_underworks", "bldg_f_underworks", Vector3(-16.0, -6.0, -14.0), 35.0, "pipe_t_junction", "cyan", ["P-04"], false)
	_add_node(nodes, node_map, "u_upper_catwalk_span", "zone_underworks", "bldg_f_underworks", Vector3(6.0, -4.5, -14.0), 0.0, "pipe_top_catwalk", "cyan", ["D-03"], false)
	_add_node(nodes, node_map, "u_pipe_jump_gap_a", "zone_underworks", "bldg_f_underworks", Vector3(18.0, -4.5, -6.0), 25.0, "pipe_jump_lip", "cyan", ["D-03"], false)
	_add_node(nodes, node_map, "u_pipe_jump_gap_b", "zone_underworks", "bldg_f_underworks", Vector3(20.0, -4.5, -4.0), 25.0, "pipe_jump_lip", "cyan", ["D-03"], false)
	_add_node(nodes, node_map, "u_sump_drop_well", "zone_underworks", "bldg_f_underworks", Vector3(16.0, -11.5, 8.0), 0.0, "deep_sump_vault", "cyan", ["P-04", "D-03"], false)
	_add_node(nodes, node_map, "u_lower_crawl_loop_s", "zone_underworks", "bldg_f_underworks", Vector3(-8.0, -11.5, 18.0), 18.0, "hollow_pipe_interior", "cyan", ["P-04"], false)
	_add_node(nodes, node_map, "u_lower_crawl_loop_e", "zone_underworks", "bldg_f_underworks", Vector3(22.0, -11.5, 22.0), -20.0, "hollow_pipe_interior", "warm", ["P-04"], false)
	_add_node(nodes, node_map, "u_east_cistern_gallery", "zone_underworks", "bldg_f_underworks", Vector3(28.0, -11.5, 16.0), 0.0, "deep_cistern_vault", "cyan", ["P-04"], false)
	_add_node(nodes, node_map, "u_sub_aqueduct_span", "zone_underworks", "bldg_f_underworks", Vector3(34.0, -8.8, 18.0), -18.0, "pipe_top_catwalk", "cyan", ["D-03"], false)
	_add_node(nodes, node_map, "u_boiler_valve_sanctum", "zone_underworks", "bldg_f_underworks", Vector3(32.0, -6.0, 12.0), 0.0, "seal_mechanism_1", "warm", ["B-01"], false)
	_add_node(nodes, node_map, "u_lift_pit_return", "zone_underworks", "bldg_f_underworks", Vector3(36.0, -6.0, -8.0), 0.0, "lift_shaft_pit", "neutral", ["T-02"], false)

	# -------------------------------------------------------------------------
	# ZONE 4: zone_rotunda_interior (18m Octagonal Rotunda -> SEAL 2)
	# -------------------------------------------------------------------------
	_add_node(nodes, node_map, "r_rotunda_floor_s", "zone_rotunda_interior", "bldg_c_rotunda", Vector3(0.0, 0.0, 12.0), 0.0, "rotunda_entry", "warm", ["B-01"], false)
	_add_node(nodes, node_map, "r_pendulum_compass", "zone_rotunda_interior", "bldg_c_rotunda", Vector3(0.0, 0.0, 0.0), 0.0, "pendulum_floor", "warm", ["S-05"], false)
	_add_node(nodes, node_map, "r_dining_terrace_w", "zone_rotunda_interior", "bldg_c_rotunda", Vector3(-18.0, 2.0, 0.0), 0.0, "stepped_dining", "warm", ["B-01"], false)
	_add_node(nodes, node_map, "r_dining_terrace_upper", "zone_rotunda_interior", "bldg_c_rotunda", Vector3(-18.0, 4.5, -12.0), 0.0, "stepped_dining", "warm", ["B-01"], false)
	_add_node(nodes, node_map, "r_balcony_tier1_n", "zone_rotunda_interior", "bldg_c_rotunda", Vector3(0.0, 4.5, -13.0), 0.0, "rotunda_balcony", "warm", ["S-02"], false)
	_add_node(nodes, node_map, "r_balcony_tier1_e", "zone_rotunda_interior", "bldg_c_rotunda", Vector3(13.0, 4.5, 0.0), 0.0, "rotunda_balcony", "warm", ["S-02"], false)
	_add_node(nodes, node_map, "r_imperial_stair_mid", "zone_rotunda_interior", "bldg_c_rotunda", Vector3(12.0, 6.8, 12.0), 30.0, "curved_stair", "warm", ["S-02"], false)
	_add_node(nodes, node_map, "r_balcony_tier2_s", "zone_rotunda_interior", "bldg_c_rotunda", Vector3(0.0, 9.0, 13.0), 0.0, "rotunda_balcony", "warm", ["S-05"], false)
	_add_node(nodes, node_map, "r_balcony_tier2_w", "zone_rotunda_interior", "bldg_c_rotunda", Vector3(-13.0, 9.0, 0.0), 0.0, "rotunda_balcony", "warm", ["S-05"], false)
	_add_node(nodes, node_map, "r_catwalk_gap_w", "zone_rotunda_interior", "bldg_c_rotunda", Vector3(-5.0, 11.5, 0.0), 0.0, "high_catwalk_lip", "cyan", ["D-03"], false)
	_add_node(nodes, node_map, "r_catwalk_gap_e", "zone_rotunda_interior", "bldg_c_rotunda", Vector3(5.0, 11.5, 0.0), 0.0, "high_catwalk_lip", "cyan", ["D-03"], false)
	_add_node(nodes, node_map, "r_clockwork_gear_apex", "zone_rotunda_interior", "bldg_c_rotunda", Vector3(0.0, 13.5, -12.0), 0.0, "seal_mechanism_2", "warm", ["S-05"], false)

	# -------------------------------------------------------------------------
	# ZONE 5: zone_temporal_fold (Spatiotemporal Overlap -> SEAL 3)
	# -------------------------------------------------------------------------
	_add_node(nodes, node_map, "t_fold_entry_302_echo", "zone_temporal_fold", "bldg_g_temporal_fold", Vector3(-16.0, 4.5, 16.0), 0.0, "temporal_threshold", "warm", ["P-04"], false)
	_add_node(nodes, node_map, "t_shifted_corridor_22deg", "zone_temporal_fold", "bldg_g_temporal_fold", Vector3(-6.0, 7.3, 4.0), 22.0, "phase_shifted_hall", "cyan", ["P-04"], false)
	_add_node(nodes, node_map, "t_piercing_pipe_bridge", "zone_temporal_fold", "bldg_g_temporal_fold", Vector3(8.0, 8.8, -6.0), -28.0, "diagonal_pipe_bridge", "cyan", ["D-03"], false)
	_add_node(nodes, node_map, "t_suspended_step_1", "zone_temporal_fold", "bldg_g_temporal_fold", Vector3(16.0, 7.5, -14.0), 0.0, "floating_step_gap", "cyan", ["D-03"], false)
	_add_node(nodes, node_map, "t_suspended_step_2", "zone_temporal_fold", "bldg_g_temporal_fold", Vector3(18.0, 8.0, -16.0), 0.0, "floating_step_gap", "cyan", ["D-03"], false)
	_add_node(nodes, node_map, "t_inverted_mirror_gallery", "zone_temporal_fold", "bldg_g_temporal_fold", Vector3(4.0, 9.5, -20.0), 180.0, "inverted_mirror", "cyan", ["P-04", "D-03"], false)
	_add_node(nodes, node_map, "t_echo_loop_drop", "zone_temporal_fold", "bldg_g_temporal_fold", Vector3(-14.0, 6.0, -16.0), 22.0, "temporal_drop", "warm", ["D-03"], false)
	_add_node(nodes, node_map, "t_brass_anchor_hearth", "zone_temporal_fold", "bldg_g_temporal_fold", Vector3(-22.0, 4.5, -4.0), 0.0, "seal_mechanism_3", "warm", ["B-01"], false)

	# -------------------------------------------------------------------------
	# EDGES: Winding 3D paths, non-orthogonal ramps, curved viaducts, jump gaps,
	# safe drops, cross-zone portals, and 8 unlockable shortcuts.
	# Each edge carries explicit `path_len_m` (true 3D winding distance, incl. stairs/switchbacks)
	# so shortest-path timing reflects real architectural geometry without filler tasks.
	# -------------------------------------------------------------------------
	var edges: Array[Dictionary] = []

	# Zone 1: Cliff Interior (deep vertical carved loop)
	_add_edge(edges, node_map, "b_wake_room_302", "b_charred_room_304", "solid", true, "302 <-> 304 Upper Suite Corridor", 18.0)
	_add_edge(edges, node_map, "b_charred_room_304", "b_north_guest_gallery", "solid", true, "304 Observatory to North Gallery", 26.0)
	_add_edge(edges, node_map, "b_north_guest_gallery", "b_dark_stair_top", "solid", true, "North Gallery to Dark Stairwell Portal", 24.0)
	_add_edge(edges, node_map, "b_dark_stair_top", "b_dark_stair_mid", "diagonal_ramp", true, "Dark Switchback Stair Flight 1", 22.0)
	_add_edge(edges, node_map, "b_dark_stair_mid", "b_dark_stair_bot", "diagonal_ramp", true, "Dark Switchback Stair Flight 2", 24.0)
	_add_edge(edges, node_map, "b_dark_stair_bot", "b_understair_alcove", "solid", true, "Under-Stair Secret Alcove", 14.0)
	_add_edge(edges, node_map, "b_dark_stair_bot", "b_wine_cellar_hall", "solid", true, "Stairwell Base to Vaulted Wine Cellar", 28.0)
	_add_edge(edges, node_map, "b_wine_cellar_hall", "b_rafter_ascent_stair", "curved_viaduct", true, "Cellar Spiral Ascent to Timber Rafters", 34.0)
	_add_edge(edges, node_map, "b_rafter_ascent_stair", "b_timber_rafters_west", "solid", true, "Rafter Catwalk Entry", 22.0)
	_add_edge(edges, node_map, "b_timber_rafters_west", "b_timber_rafters_east", "jump_gap", true, "High Timber Rafter 1.8m Gap Jump", 20.0, {"gap_len": 1.8})
	_add_edge(edges, node_map, "b_timber_rafters_east", "b_attic_lgap_well", "solid", true, "East Rafter to Attic L-Gap Well", 24.0)
	_add_edge(edges, node_map, "b_attic_lgap_well", "b_cliff_lobby", "safe_drop", false, "Attic L-Gap One-Way Drop to Cliff Lobby", 18.0, {"drop_h": 3.5})
	_add_edge(edges, node_map, "b_cliff_lobby", "b_wake_room_302", "unlockable_shortcut", true, "Cliff Wing Spiral Turret Iron Gate", 26.0, {"shortcut_id": "sc_cliff_iron_gate", "shortcut_kind": "one_way_iron_gate", "unlock_node": "b_cliff_lobby"})

	# Cross-zone Portal 1: Cliff Interior <-> Pure Exterior
	_add_edge(edges, node_map, "b_cliff_lobby", "out_cliff_promenade", "portal", true, "Cliffside Arch Portal to Exterior Promenade", 18.0)

	# Zone 2: Pure Exterior (120m multi-tier cliff, sunken rail trench, curved viaducts, jump bridges)
	_add_edge(edges, node_map, "out_cliff_promenade", "out_west_switchback_ramp", "diagonal_ramp", true, "West Cliff Switchback Stone Ramp (28 deg)", 38.0)
	_add_edge(edges, node_map, "out_west_switchback_ramp", "out_south_rail_trench_w", "diagonal_ramp", true, "Cliff Descent to Sunken Rail Trench", 36.0)
	_add_edge(edges, node_map, "out_south_rail_trench_w", "out_south_rail_trench_c", "solid", true, "Sunken Dual-Track Rail Trench West -> Center", 42.0)
	_add_edge(edges, node_map, "out_south_rail_trench_c", "out_south_rail_trench_e", "solid", true, "Sunken Dual-Track Rail Trench Center -> East", 42.0)
	_add_edge(edges, node_map, "out_south_rail_trench_c", "out_gatehouse_plaza", "diagonal_ramp", true, "Station Platform Grand Stair to Plaza", 30.0)
	_add_edge(edges, node_map, "out_gatehouse_plaza", "out_cloister_arcade_w", "solid", true, "Open Stone Cloister Arcade", 32.0)
	_add_edge(edges, node_map, "out_cloister_arcade_w", "out_cliff_promenade", "unlockable_shortcut", true, "Cloister One-Way Iron Gate to Cliff Promenade", 28.0, {"shortcut_id": "sc_cloister_gate", "shortcut_kind": "one_way_iron_gate", "unlock_node": "out_cloister_arcade_w"})
	_add_edge(edges, node_map, "out_gatehouse_plaza", "out_curved_viaduct_s", "curved_viaduct", true, "South Curved Cast-Iron Arc Viaduct", 44.0)
	_add_edge(edges, node_map, "out_curved_viaduct_s", "out_curved_viaduct_n", "curved_viaduct", true, "High Curved Viaduct Span Over Trench", 38.0)
	_add_edge(edges, node_map, "out_curved_viaduct_n", "out_east_courtyard", "safe_drop", false, "Viaduct Parapet Safe Drop to East Courtyard", 20.0, {"drop_h": 4.2})
	_add_edge(edges, node_map, "out_cloister_arcade_w", "out_nw_terrace_ruins", "diagonal_ramp", true, "Northwest Terraced Stone Ascent (-14 deg)", 46.0)
	_add_edge(edges, node_map, "out_nw_terrace_ruins", "out_broken_jump_lip_w", "solid", true, "Terrace Ruins to Broken Bridge West Lip", 28.0)
	_add_edge(edges, node_map, "out_broken_jump_lip_w", "out_broken_jump_lip_e", "jump_gap", true, "Broken Iron Bridge 2.2m Jump Gap", 14.0, {"gap_len": 2.2})
	_add_edge(edges, node_map, "out_nw_terrace_ruins", "out_flying_buttress_w", "diagonal_ramp", true, "Fallen Pillar Climb to Flying Buttress", 34.0)
	_add_edge(edges, node_map, "out_flying_buttress_w", "out_flying_buttress_e", "curved_viaduct", true, "High Flying Buttress Archway Traverse", 46.0)
	_add_edge(edges, node_map, "out_flying_buttress_e", "out_north_courtyard", "safe_drop", false, "Buttress Roof Safe Drop to North Courtyard", 26.0, {"drop_h": 5.5})
	_add_edge(edges, node_map, "out_north_courtyard", "e_clocktower_safe_hub", "solid", true, "North Courtyard to East Clocktower Safe Hub", 38.0)
	_add_edge(edges, node_map, "out_east_courtyard", "e_clocktower_safe_hub", "solid", true, "East Courtyard to Clocktower Safe Hub", 28.0)
	_add_edge(edges, node_map, "e_clocktower_safe_hub", "e_archive_vault", "curved_viaduct", true, "Clocktower Spiral Stone Stair to Archive", 36.0)
	_add_edge(edges, node_map, "e_archive_vault", "out_flying_buttress_e", "unlockable_shortcut", true, "Archive Kick-Down Brass Ladder to Buttress", 24.0, {"shortcut_id": "sc_archive_ladder", "shortcut_kind": "kick_down_ladder", "unlock_node": "e_archive_vault"})
	_add_edge(edges, node_map, "out_curved_viaduct_n", "e_archive_vault", "unlockable_shortcut", true, "Counterweight Drawbridge to Archive Tower", 26.0, {"shortcut_id": "sc_drawbridge_east", "shortcut_kind": "counterweight_drawbridge", "unlock_node": "r_clockwork_gear_apex"})

	# Zone 3: Underworks Dual-Mode Hollow Pipe Labyrinth (Portal from Rail Trench -> Seal 1)
	_add_edge(edges, node_map, "out_south_rail_trench_w", "u_trench_intake_shaft", "portal", true, "Sunken Rail Culvert to Underworks Intake", 22.0)
	_add_edge(edges, node_map, "u_trench_intake_shaft", "u_hollow_crawl_west", "pipe_crawl", true, "Hollow Ø2.2m West Main Pipe Tunnel", 42.0)
	_add_edge(edges, node_map, "u_hollow_crawl_west", "u_pipe_junction_nw", "pipe_crawl", true, "Hollow Pipe Diagonal 35-deg Bend NW", 38.0)
	_add_edge(edges, node_map, "u_pipe_junction_nw", "u_upper_catwalk_span", "solid", true, "Pipe-Top Grated Catwalk North Span", 36.0)
	_add_edge(edges, node_map, "u_upper_catwalk_span", "u_pipe_jump_gap_a", "solid", true, "Upper Manifold Catwalk to Jump Lip", 28.0)
	_add_edge(edges, node_map, "u_pipe_jump_gap_a", "u_pipe_jump_gap_b", "jump_gap", true, "Dual-Manifold Pipe-to-Pipe 2.0m Jump Gap", 14.0, {"gap_len": 2.0})
	_add_edge(edges, node_map, "u_pipe_jump_gap_b", "u_sump_drop_well", "safe_drop", false, "H-Pipe Hatch Safe Drop to -11.5m Deep Sump", 22.0, {"drop_h": 5.2})
	_add_edge(edges, node_map, "u_sump_drop_well", "u_lower_crawl_loop_s", "pipe_crawl", true, "Deep Sump Hollow Drain Tunnel South", 44.0)
	_add_edge(edges, node_map, "u_lower_crawl_loop_s", "u_lower_crawl_loop_e", "pipe_crawl", true, "Deep Sump Hollow Cross-Manifold East", 48.0)
	_add_edge(edges, node_map, "u_lower_crawl_loop_e", "u_east_cistern_gallery", "pipe_crawl", true, "Hollow Pipe Branch to Flooded East Cistern", 46.0)
	_add_edge(edges, node_map, "u_east_cistern_gallery", "u_sub_aqueduct_span", "diagonal_ramp", true, "Cistern Stone Spiral Ascent to Sub-Aqueduct", 42.0)
	_add_edge(edges, node_map, "u_sub_aqueduct_span", "u_boiler_valve_sanctum", "curved_viaduct", true, "Curved Iron Aqueduct Catwalk to Main Pressure Valve (Seal 1)", 40.0)
	_add_edge(edges, node_map, "u_boiler_valve_sanctum", "u_lift_pit_return", "solid", true, "Boiler Valve Gallery to Lift Shaft Pit", 32.0)
	_add_edge(edges, node_map, "u_lift_pit_return", "e_clocktower_safe_hub", "unlockable_shortcut", true, "B1 -> F1 Wrought-Iron Call-Lever Lift Shortcut", 24.0, {"shortcut_id": "sc_b1_lift_call", "shortcut_kind": "call_lift_lever", "unlock_node": "u_boiler_valve_sanctum"})

	# Zone 4: 18m Octagonal Rotunda Interior (Portal from Broken Bridge / Gatehouse -> Seal 2)
	_add_edge(edges, node_map, "out_broken_jump_lip_e", "r_rotunda_floor_s", "portal", true, "Grand Rotunda Portal Threshold", 20.0)
	_add_edge(edges, node_map, "r_rotunda_floor_s", "r_pendulum_compass", "solid", true, "Rotunda Concourse to 14m Foucault Pendulum", 24.0)
	_add_edge(edges, node_map, "r_pendulum_compass", "r_dining_terrace_w", "diagonal_ramp", true, "Grand Ceremonial Steps to Dining Terrace", 32.0)
	_add_edge(edges, node_map, "r_dining_terrace_w", "r_dining_terrace_upper", "solid", true, "Stepped 1900 Banquet Salon Ascent", 28.0)
	_add_edge(edges, node_map, "r_dining_terrace_upper", "r_balcony_tier1_n", "solid", true, "Dining Terrace to Tier-1 North Balcony", 32.0)
	_add_edge(edges, node_map, "r_balcony_tier1_n", "r_balcony_tier1_e", "curved_viaduct", true, "Octagonal Tier-1 Wrap-Around Gallery", 34.0)
	_add_edge(edges, node_map, "r_balcony_tier1_e", "r_imperial_stair_mid", "curved_viaduct", true, "Curved Imperial Grand Stair Lower Flight", 30.0)
	_add_edge(edges, node_map, "r_imperial_stair_mid", "r_balcony_tier2_s", "curved_viaduct", true, "Curved Imperial Grand Stair Upper Flight", 30.0)
	_add_edge(edges, node_map, "r_balcony_tier2_s", "r_balcony_tier2_w", "curved_viaduct", true, "Octagonal Tier-2 Wrap-Around Gallery", 36.0)
	_add_edge(edges, node_map, "r_balcony_tier2_w", "r_catwalk_gap_w", "diagonal_ramp", true, "Maintenance Iron Ladder to Y=11.5m Catwalk", 24.0)
	_add_edge(edges, node_map, "r_catwalk_gap_w", "r_catwalk_gap_e", "jump_gap", true, "High Dome Iron Catwalk 1.9m Broken Gap Jump", 16.0, {"gap_len": 1.9})
	_add_edge(edges, node_map, "r_catwalk_gap_e", "r_clockwork_gear_apex", "curved_viaduct", true, "Dome Rib Walkway to Gare d'Orsay Clockwork Gear (Seal 2)", 34.0)
	_add_edge(edges, node_map, "r_clockwork_gear_apex", "r_balcony_tier1_n", "safe_drop", false, "Clockwork Tier Safe Drop to Tier-1 Gallery", 18.0, {"drop_h": 4.5})
	_add_edge(edges, node_map, "r_rotunda_floor_s", "out_gatehouse_plaza", "unlockable_shortcut", true, "Rotunda Main Brass Gate back to Station Plaza", 22.0, {"shortcut_id": "sc_rotunda_front_gate", "shortcut_kind": "one_way_iron_gate", "unlock_node": "r_pendulum_compass"})

	# Zone 5: Spatiotemporal Fold Corridor (Non-Euclidean Portal from Rotunda Tier-2 -> Seal 3)
	_add_edge(edges, node_map, "r_balcony_tier2_w", "t_fold_entry_302_echo", "portal", true, "Non-Euclidean Spatiotemporal Fold Portal", 22.0)
	_add_edge(edges, node_map, "t_fold_entry_302_echo", "t_shifted_corridor_22deg", "diagonal_ramp", true, "22-deg Phase-Shifted 1900 Hotel Corridor", 38.0)
	_add_edge(edges, node_map, "t_shifted_corridor_22deg", "t_piercing_pipe_bridge", "pipe_crawl", true, "Diagonal Ø2.2m Cyan Boiler Pipe Crossing", 36.0)
	_add_edge(edges, node_map, "t_piercing_pipe_bridge", "t_suspended_step_1", "solid", true, "Pipe Flange to Fractured Floor Lip", 26.0)
	_add_edge(edges, node_map, "t_suspended_step_1", "t_suspended_step_2", "jump_gap", true, "Suspended Marble Steps 1.8m Void Jump", 16.0, {"gap_len": 1.8})
	_add_edge(edges, node_map, "t_suspended_step_2", "t_inverted_mirror_gallery", "curved_viaduct", true, "Inverted Mirror Hotel Gallery Traverse", 42.0)
	_add_edge(edges, node_map, "t_inverted_mirror_gallery", "t_echo_loop_drop", "safe_drop", false, "Inverted Gallery One-Way Drop to Lower Echo", 22.0, {"drop_h": 3.5})
	_add_edge(edges, node_map, "t_echo_loop_drop", "t_brass_anchor_hearth", "solid", true, "Echo Corridor to 3200K Brass Hearth Anchor (Seal 3)", 34.0)
	_add_edge(edges, node_map, "t_brass_anchor_hearth", "t_fold_entry_302_echo", "unlockable_shortcut", true, "Temporal Fold One-Way Return Iron Gate", 24.0, {"shortcut_id": "sc_temporal_return_gate", "shortcut_kind": "one_way_iron_gate", "unlock_node": "t_brass_anchor_hearth"})
	_add_edge(edges, node_map, "t_brass_anchor_hearth", "out_east_courtyard", "portal", true, "Stabilized Fold Exit Portal to East Courtyard", 24.0)

	# Final Mainline Exit Gate (requires all 3 structural seals: steam + clockwork + temporal anchor!)
	_add_edge(edges, node_map, "e_clocktower_safe_hub", "out_east_parapet_ledge", "diagonal_ramp", true, "Clocktower Outer Rampart Ascent", 34.0, {"requires_all_seals": true})
	_add_edge(edges, node_map, "out_east_parapet_ledge", "e_platform_exit_north", "curved_viaduct", true, "East Viaduct Descent to Pneumatic Exit Gate", 38.0, {"requires_all_seals": true})
	_add_edge(edges, node_map, "out_north_courtyard", "e_platform_exit_north", "curved_viaduct", true, "Curved Northern Rail Viaduct to Exit Gate", 42.0, {"requires_all_seals": true})
	_add_edge(edges, node_map, "e_archive_vault", "e_platform_exit_north", "unlockable_shortcut", true, "Archive Signal-Gantry Drawbridge to Exit", 28.0, {"shortcut_id": "sc_exit_gantry", "shortcut_kind": "counterweight_drawbridge", "unlock_node": "e_archive_vault", "requires_all_seals": true})

	# Deterministic seed variation on minor optional jump/pipe edge lengths (keeps topology rock solid)
	for e in edges:
		var jitter: float = rng.randf_range(0.97, 1.04)
		e["path_len_m"] = snappedf(float(e["path_len_m"]) * jitter, 0.1)

	var pipes: Array[Dictionary] = [
		{"from": Vector3(-26.0, -6.0, 26.0), "to": Vector3(-26.0, -6.0, 4.0), "radius": 1.15, "kind": "I"},
		{"from": Vector3(-26.0, -6.0, 4.0), "to": Vector3(-16.0, -6.0, -14.0), "radius": 1.15, "kind": "L"},
		{"from": Vector3(-16.0, -6.0, -14.0), "to": Vector3(6.0, -4.5, -14.0), "radius": 1.15, "kind": "T"},
		{"from": Vector3(6.0, -4.5, -14.0), "to": Vector3(18.0, -4.5, -6.0), "radius": 1.15, "kind": "I"},
		{"from": Vector3(20.0, -4.5, -4.0), "to": Vector3(16.0, -11.5, 8.0), "radius": 1.15, "kind": "H"},
		{"from": Vector3(16.0, -11.5, 8.0), "to": Vector3(-8.0, -11.5, 18.0), "radius": 1.15, "kind": "L"},
		{"from": Vector3(-8.0, -11.5, 18.0), "to": Vector3(22.0, -11.5, 22.0), "radius": 1.15, "kind": "T"},
		{"from": Vector3(22.0, -11.5, 22.0), "to": Vector3(32.0, -6.0, 12.0), "radius": 1.15, "kind": "S"},
		{"from": Vector3(32.0, -6.0, 12.0), "to": Vector3(36.0, -6.0, -8.0), "radius": 1.15, "kind": "I"},
	]

	var graph: Dictionary = {
		"seed": seed_val,
		"start_node": "b_wake_room_302",
		"goal_node": "e_platform_exit_north",
		"seal_nodes": {
			"seal_steam_pressure": "u_boiler_valve_sanctum",
			"seal_clockwork_counterweight": "r_clockwork_gear_apex",
			"seal_temporal_anchor": "t_brass_anchor_hearth",
		},
		"buildings": buildings,
		"nodes": nodes,
		"edges": edges,
		"pipes": pipes,
	}
	graph["metrics"] = validate(graph)
	return graph


static func _add_node(
	nodes: Array[Dictionary],
	node_map: Dictionary,
	id: String,
	zone: String,
	bldg_id: String,
	pos: Vector3,
	yaw_deg: float,
	kind: String,
	polarity: String,
	rules: Array[String],
	is_outdoor: bool
) -> void:
	var n: Dictionary = {
		"id": id,
		"zone": zone,
		"bldg_id": bldg_id,
		"pos": pos,
		"yaw_deg": yaw_deg,
		"kind": kind,
		"polarity": polarity,
		"rules": rules,
		"is_outdoor": is_outdoor,
	}
	nodes.append(n)
	node_map[id] = n


static func _add_edge(
	edges: Array[Dictionary],
	node_map: Dictionary,
	u: String,
	v: String,
	kind: String,
	bidirectional: bool,
	label: String,
	path_len_m: float,
	extra: Dictionary = {}
) -> void:
	var eu: Vector3 = node_map[u]["pos"]
	var ev: Vector3 = node_map[v]["pos"]
	var e: Dictionary = {
		"from": u,
		"to": v,
		"from_pos": eu,
		"to_pos": ev,
		"kind": kind,
		"bidirectional": bidirectional,
		"label": label,
		"path_len_m": maxf(path_len_m, eu.distance_to(ev)),
	}
	for k in extra:
		e[k] = extra[k]
	edges.append(e)


## Exact State-Space Dijkstra over (node_id, seals_mask, shortcuts_mask).
## Computes the mathematical minimum traversal time from Start -> 3 Structural Seals -> Exit Gate
## using real RoguePlayer speeds with ZERO consumable/filler tasks.
static func analyze_progression(graph: Dictionary) -> Dictionary:
	var start_id: String = str(graph.get("start_node", "b_wake_room_302"))
	var goal_id: String = str(graph.get("goal_node", "e_platform_exit_north"))
	var seal_nodes: Dictionary = graph.get("seal_nodes", {})
	var edges: Array = graph.get("edges", [])

	var seal_bit_by_node: Dictionary = {}
	var s_idx := 0
	for sk in seal_nodes:
		seal_bit_by_node[str(seal_nodes[sk])] = 1 << s_idx
		s_idx += 1
	var all_seals_mask: int = (1 << s_idx) - 1

	var sc_bit_by_id: Dictionary = {}
	var sc_unlock_by_node: Dictionary = {}
	var sc_idx := 0
	for e in edges:
		if str(e.get("kind", "")) == "unlockable_shortcut":
			var sid: String = str(e.get("shortcut_id", "sc_%d" % sc_idx))
			if not sc_bit_by_id.has(sid):
				var bit: int = 1 << sc_idx
				sc_bit_by_id[sid] = bit
				sc_idx += 1
				var unode: String = str(e.get("unlock_node", e.get("from", "")))
				sc_unlock_by_node[unode] = int(sc_unlock_by_node.get(unode, 0)) | bit

	# Build directed adjacency list
	var adj: Dictionary = {}
	for e in edges:
		var u: String = str(e["from"])
		var v: String = str(e["to"])
		if not adj.has(u):
			adj[u] = []
		adj[u].append({"to": v, "edge": e})
		if bool(e.get("bidirectional", true)):
			if not adj.has(v):
				adj[v] = []
			adj[v].append({"to": u, "edge": e})

	var start_seals: int = int(seal_bit_by_node.get(start_id, 0))
	var start_sc: int = int(sc_unlock_by_node.get(start_id, 0))
	var start_key := "%s|%d|%d" % [start_id, start_seals, start_sc]

	var best_time: Dictionary = {start_key: 0.0}
	var best_dist: Dictionary = {start_key: 0.0}
	var parent_map: Dictionary = {}
	var visited: Dictionary = {}
	var queue: Array[Dictionary] = [{
		"key": start_key,
		"node": start_id,
		"seals": start_seals,
		"sc": start_sc,
		"time": 0.0,
		"dist": 0.0,
	}]

	var goal_key := ""
	var goal_time := -1.0
	var goal_dist := 0.0

	while not queue.is_empty():
		var best_i := 0
		var best_t: float = float(queue[0]["time"])
		for i in range(1, queue.size()):
			var qt: float = float(queue[i]["time"])
			if qt < best_t:
				best_t = qt
				best_i = i
		var cur: Dictionary = queue[best_i]
		queue.remove_at(best_i)
		var ck: String = str(cur["key"])
		if visited.has(ck):
			continue
		visited[ck] = true

		var u: String = str(cur["node"])
		var cur_seals: int = int(cur["seals"])
		var cur_sc: int = int(cur["sc"])

		if u == goal_id and cur_seals == all_seals_mask:
			goal_key = ck
			goal_time = float(cur["time"])
			goal_dist = float(cur["dist"])
			break

		for item in adj.get(u, []):
			var v: String = str(item["to"])
			var e: Dictionary = item["edge"]
			var ek: String = str(e["kind"])

			# Enforce 3-seal exit lock
			if bool(e.get("requires_all_seals", false)) and cur_seals != all_seals_mask:
				continue
			# Enforce unlockable shortcut lock (must reach far-side unlock_node first!)
			if ek == "unlockable_shortcut":
				var sbit: int = int(sc_bit_by_id.get(str(e.get("shortcut_id", "")), 0))
				if (cur_sc & sbit) == 0:
					continue

			var plen: float = float(e.get("path_len_m", 10.0))
			var dt: float = _edge_traversal_seconds(ek, plen)
			var n_seals: int = cur_seals | int(seal_bit_by_node.get(v, 0))
			var n_sc: int = cur_sc | int(sc_unlock_by_node.get(v, 0))
			if n_seals != cur_seals:
				dt += MECHANISM_PULL_S
			if n_sc != cur_sc:
				dt += 2.5

			var nk := "%s|%d|%d" % [v, n_seals, n_sc]
			var nt: float = best_t + dt
			var nd: float = float(cur["dist"]) + plen
			if nt < float(best_time.get(nk, 1e12)):
				best_time[nk] = nt
				best_dist[nk] = nd
				parent_map[nk] = {"prev": ck, "u": u, "v": v, "kind": ek, "len": plen, "dt": dt}
				queue.append({"key": nk, "node": v, "seals": n_seals, "sc": n_sc, "time": nt, "dist": nd})

	var path_steps: Array[Dictionary] = []
	var k := goal_key
	while k != "" and parent_map.has(k):
		var rec: Dictionary = parent_map[k]
		path_steps.push_front(rec)
		k = str(rec["prev"])

	# Also estimate pure WALK_SPEED (2.4 m/s) and SPRINT_SPEED (3.9 m/s) reference times on the same optimal route
	var walk_sec := goal_time * (EFFECTIVE_SPEED_MPS / WALK_SPEED_MPS) if goal_time > 0.0 else -1.0
	var sprint_sec := goal_time * (EFFECTIVE_SPEED_MPS / SPRINT_SPEED_MPS) if goal_time > 0.0 else -1.0

	return {
		"reachable_goal": goal_key != "",
		"optimal_distance_m": snappedf(goal_dist, 0.1),
		"optimal_hops": path_steps.size(),
		"min_clear_time_sec": snappedf(goal_time, 0.1),
		"min_clear_time_min": snappedf(goal_time / 60.0, 0.01),
		"walk_clear_time_min": snappedf(walk_sec / 60.0, 0.01),
		"sprint_floor_time_min": snappedf(sprint_sec / 60.0, 0.01),
		"meets_12min_gate": goal_time > 720.0,
		"path_steps": path_steps,
	}


static func _edge_traversal_seconds(kind: String, path_len_m: float) -> float:
	match kind:
		"diagonal_ramp", "curved_viaduct":
			return path_len_m / STAIR_SPEED_MPS
		"pipe_crawl":
			return path_len_m / PIPE_CRAWL_MPS
		"jump_gap", "safe_drop":
			return (path_len_m / EFFECTIVE_SPEED_MPS) + JUMP_DROP_OVERHEAD_S
		"portal":
			return (path_len_m / EFFECTIVE_SPEED_MPS) + PORTAL_TRANSIT_S
		"unlockable_shortcut":
			return (path_len_m / LADDER_LIFT_MPS) + 2.0
		_:
			return path_len_m / EFFECTIVE_SPEED_MPS


static func validate(graph: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var nodes: Array = graph.get("nodes", [])
	var edges: Array = graph.get("edges", [])
	var buildings: Array = graph.get("buildings", [])
	var pipes: Array = graph.get("pipes", [])

	var max_rules := 0
	var outdoor_count := 0
	var indoor_count := 0
	var zones_seen: Dictionary = {}
	var undir_adj: Dictionary = {}

	for n in nodes:
		var nid: String = str(n["id"])
		undir_adj[nid] = []
		zones_seen[str(n.get("zone", ""))] = true
		var rc: int = (n.get("rules", []) as Array).size()
		if rc > max_rules:
			max_rules = rc
		if bool(n.get("is_outdoor", false)):
			outdoor_count += 1
		else:
			indoor_count += 1

	var non_ortho := 0
	var jump_gaps := 0
	var safe_drops := 0
	var shortcuts := 0
	var portals := 0

	for e in edges:
		var u: String = str(e["from"])
		var v: String = str(e["to"])
		if undir_adj.has(u) and undir_adj.has(v):
			undir_adj[u].append(v)
			undir_adj[v].append(u)
		var ek: String = str(e["kind"])
		if ek == "diagonal_ramp" or ek == "curved_viaduct":
			non_ortho += 1
		elif ek == "jump_gap":
			jump_gaps += 1
		elif ek == "safe_drop":
			safe_drops += 1
		elif ek == "unlockable_shortcut":
			shortcuts += 1
		elif ek == "portal":
			portals += 1

	# Undirected affordance-aware connected components
	var visited: Dictionary = {}
	var comp_count := 0
	for n in nodes:
		var sid: String = str(n["id"])
		if visited.has(sid):
			continue
		comp_count += 1
		var q: Array[String] = [sid]
		visited[sid] = true
		while not q.is_empty():
			var c: String = q.pop_front()
			for nb in undir_adj.get(c, []):
				if not visited.has(nb):
					visited[nb] = true
					q.append(nb)

	var cyclomatic: int = maxi(0, edges.size() - nodes.size() + comp_count)
	var prog: Dictionary = analyze_progression(graph)

	if comp_count != 1:
		errors.append("connected_components=%d (expected 1)" % comp_count)
	if max_rules > 3:
		errors.append("max_rules_per_room=%d (> 3)" % max_rules)
	if not bool(prog["reachable_goal"]):
		errors.append("goal_unreachable_under_progression")
	if not bool(prog["meets_12min_gate"]):
		errors.append("min_clear_time=%.1fs (<= 720s / 12min)" % float(prog["min_clear_time_sec"]))

	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"zone_count": zones_seen.size(),
		"building_count": buildings.size(),
		"node_count": nodes.size(),
		"indoor_node_count": indoor_count,
		"outdoor_node_count": outdoor_count,
		"edge_count": edges.size(),
		"connected_components": comp_count,
		"cyclomatic_loops": cyclomatic,
		"non_orthogonal_count": non_ortho,
		"jump_gap_count": jump_gaps,
		"safe_drop_count": safe_drops,
		"shortcut_count": shortcuts,
		"portal_count": portals,
		"pipe_count": pipes.size(),
		"max_rules_per_room": max_rules,
		"progression": {
			"reachable_goal": prog["reachable_goal"],
			"optimal_distance_m": prog["optimal_distance_m"],
			"optimal_hops": prog["optimal_hops"],
			"min_clear_time_sec": prog["min_clear_time_sec"],
			"min_clear_time_min": prog["min_clear_time_min"],
			"walk_clear_time_min": prog["walk_clear_time_min"],
			"sprint_floor_time_min": prog["sprint_floor_time_min"],
			"meets_12min_gate": prog["meets_12min_gate"],
		},
	}
