class_name BedroomPropsBuilder
extends RefCounted
## Rich whitebox detective bedroom narrative & pickup props builder for
## `levels/sandbox/test_wake_light_anchor/test_wake_light_anchor.tscn`.
##
## Strictly respects existing bedroom geometry (Bed, Nightstand, SafeSuitcase,
## WestDresser, MainSwitch, DarkZoneProps, VentDroppedGrille), traversal paths,
## and the zero-same-normal-coplanar-overlap rule (>= 0.005m face offsets).
## All decorative props default to with_collision=false to avoid snagging.

const InteractableScript := preload("res://framework/interaction/AcademyInteractable.gd")


static func build(root: Node3D, helpers: Dictionary = {}) -> Dictionary:
	assert(root != null, "BedroomPropsBuilder.build requires a valid root Node3D")

	var props_grp := _get_or_create_group(root, "Props")
	var dyn_grp := _get_or_create_group(root, "DynamicState")
	var dark_zone_grp := _get_or_create_group(dyn_grp, "DarkZoneProps", root)

	# 1. Warm-lit Chessboard Endgame Table + 7 Sculptural Pieces + PickupChessKnight
	var chess_res := _build_chessboard_endgame(root, props_grp, helpers)
	var chess_knight: Node3D = chess_res["chess_knight"]

	# 2. Warm-lit Folded Newspaper Pickup on Nightstand corner
	var newspaper := _build_pickup_newspaper(root, props_grp, helpers)

	# 3. Expandable Backpack Container Pickups (Belt Pouch + Detective Satchel)
	var belt_pouch := _build_pickup_belt_pouch(root, props_grp, helpers)
	var detective_bag := _build_pickup_detective_bag(root, props_grp, helpers)

	# 4. Persistent Bedroom Environment Details (Rug, Coat Rack, Water Glass, Table Clock, 2 Paintings)
	_build_bedroom_rug(root, props_grp, helpers)
	_build_coat_rack(root, props_grp, helpers)
	_build_bedside_water_glass(root, props_grp, helpers)
	_build_table_clock(root, props_grp, helpers)
	_build_wall_paintings(root, props_grp, helpers)

	# 5. Dark-Zone Study Clutter (vanishes automatically on wake with DarkZoneProps)
	var dark_extra_props := _build_dark_extra_props(root, dark_zone_grp, helpers)

	return {
		"chess_knight": chess_knight,
		"newspaper": newspaper,
		"belt_pouch": belt_pouch,
		"detective_bag": detective_bag,
		"dark_extra_props": dark_extra_props,
	}


# ── 1. Chessboard Endgame Table + 7 Pieces + PickupChessKnight ──

static func _build_chessboard_endgame(
	root: Node3D,
	props_grp: Node3D,
	helpers: Dictionary
) -> Dictionary:
	# Placed in the warm bedside light pool at center (0.36, 0.00, 2.26),
	# clear of Nightstand (x <= 0.02), SafeSuitcase (z <= 1.82), and MainSwitch (x >= 0.76, z = 2.95).
	var cx := 0.36
	var cz := 2.26
	var grp := _make_node3d(root, props_grp, "ChessboardEndgame", Vector3(cx, 0.0, cz))

	var walnut_mat := _make_matte_mat(helpers, Color(0.28, 0.18, 0.12), 0.72)
	var board_base_mat := _make_matte_mat(helpers, Color(0.22, 0.14, 0.09), 0.70)
	var frame_mat := _make_matte_mat(helpers, Color(0.38, 0.25, 0.16), 0.68)
	var sq_light_mat := _make_matte_mat(helpers, Color(0.84, 0.78, 0.66), 0.74)
	var sq_dark_mat := _make_matte_mat(helpers, Color(0.20, 0.16, 0.14), 0.76)
	var white_piece_mat := _make_matte_mat(helpers, Color(0.92, 0.89, 0.80), 0.56)
	var black_piece_mat := _make_matte_mat(helpers, Color(0.14, 0.15, 0.18), 0.52)
	var brass_mat := _make_metallic_mat(Color(0.80, 0.63, 0.28), 0.34, 0.58)

	# Small square table (0.54 x 0.54m, height 0.62m)
	_box(root, helpers, grp, "ChessTable_Top", Vector3(-0.27, 0.58, -0.27), Vector3(0.27, 0.62, 0.27), walnut_mat, true)
	_box(root, helpers, grp, "ChessTable_Shelf", Vector3(-0.21, 0.18, -0.21), Vector3(0.21, 0.21, 0.21), walnut_mat, true)
	var leg_offsets := [
		["NW", -0.23, -0.23],
		["NE", 0.19, -0.23],
		["SW", -0.23, 0.19],
		["SE", 0.19, 0.19],
	]
	for lo in leg_offsets:
		var lx: float = lo[1]
		var lz: float = lo[2]
		_box(root, helpers, grp, "ChessTable_Leg_%s" % lo[0], Vector3(lx, 0.0, lz), Vector3(lx + 0.04, 0.58, lz + 0.04), walnut_mat, true)

	# 0.48 x 0.48m Chessboard plinth & outer frame rails (y in [0.620, 0.646])
	var board_node := _make_node3d(root, grp, "Chessboard", Vector3(0.0, 0.620, 0.0))
	_box(root, helpers, board_node, "Board_Plinth", Vector3(-0.240, 0.000, -0.240), Vector3(0.240, 0.014, 0.240), board_base_mat, true)
	# Frame rails inset 0.006m from plinth outer edge (0.234 vs 0.240) to prevent coplanar overlap
	_box(root, helpers, board_node, "Board_Frame_N", Vector3(-0.234, 0.014, -0.234), Vector3(0.234, 0.026, -0.200), frame_mat, true)
	_box(root, helpers, board_node, "Board_Frame_S", Vector3(-0.234, 0.014, 0.200), Vector3(0.234, 0.026, 0.234), frame_mat, true)
	_box(root, helpers, board_node, "Board_Frame_W", Vector3(-0.234, 0.014, -0.200), Vector3(-0.200, 0.026, 0.200), frame_mat, true)
	_box(root, helpers, board_node, "Board_Frame_E", Vector3(0.200, 0.014, -0.200), Vector3(0.234, 0.026, 0.200), frame_mat, true)

	# 8x8 Alternating checkerboard squares inside [-0.192, +0.192], y in [0.014, 0.020]
	var tile_step := 0.048
	var tile_half := 0.023 # 0.002m crisp seam between tiles
	for row in range(8):
		for col in range(8):
			var tx := -0.192 + (float(col) + 0.5) * tile_step
			var tz := -0.192 + (float(row) + 0.5) * tile_step
			var is_light := ((row + col) % 2) == 0
			var sq_mat := sq_light_mat if is_light else sq_dark_mat
			_box(
				root,
				helpers,
				board_node,
				"Sq_%d_%d" % [col, row],
				Vector3(tx - tile_half, 0.014, tz - tile_half),
				Vector3(tx + tile_half, 0.020, tz + tile_half),
				sq_mat,
				true
			)

	# Board-level inspection interactable
	_attach_interactable(
		root,
		board_node,
		"chessboard_endgame",
		"国际象棋残局",
		"Chess Endgame",
		"查看国际象棋残局",
		"Inspect Chess Endgame",
		"inspect_chessboard",
		Vector3(0.0, 0.18, 0.0),
		Vector3(1.5, 2.2, 3.6)
	)

	# 7 Minimalist Sculptural Endgame Pieces resting at board local y = 0.020
	var pieces_grp := _make_node3d(root, board_node, "EndgamePieces", Vector3(0.0, 0.020, 0.0))

	# Helper closure via local coordinates: square (col, row) -> (-0.192 + (col + 0.5)*0.048, 0, ...)
	# White King at (4, 7), White Rook at (0, 4), White Pawns at (5, 6) and (6, 5)
	_build_king_piece(root, helpers, pieces_grp, "WhiteKing", _sq_pos(4, 7), white_piece_mat)
	_build_rook_piece(root, helpers, pieces_grp, "WhiteRook", _sq_pos(0, 4), white_piece_mat)
	_build_pawn_piece(root, helpers, pieces_grp, "WhitePawn_1", _sq_pos(5, 6), white_piece_mat)
	_build_pawn_piece(root, helpers, pieces_grp, "WhitePawn_2", _sq_pos(6, 5), white_piece_mat)

	# Black King at (6, 0), Black Rook at (3, 1)
	_build_king_piece(root, helpers, pieces_grp, "BlackKing", _sq_pos(6, 0), black_piece_mat)
	_build_rook_piece(root, helpers, pieces_grp, "BlackRook", _sq_pos(3, 1), black_piece_mat)

	# Black Knight Pickup at (2, 3) — distinct horse silhouette + brass collar accent
	var knight := _build_pickup_chess_knight(root, helpers, pieces_grp, _sq_pos(2, 3), black_piece_mat, brass_mat)

	return {
		"chessboard": grp,
		"chess_knight": knight,
	}


static func _sq_pos(col: int, row: int) -> Vector3:
	return Vector3(-0.192 + (float(col) + 0.5) * 0.048, 0.0, -0.192 + (float(row) + 0.5) * 0.048)


static func _build_king_piece(root: Node3D, helpers: Dictionary, parent: Node, node_name: String, pos: Vector3, mat: Material) -> Node3D:
	var p := _make_node3d(root, parent, node_name, pos)
	_box(root, helpers, p, "Base", Vector3(-0.017, 0.000, -0.017), Vector3(0.017, 0.012, 0.017), mat, true)
	_box(root, helpers, p, "Shaft", Vector3(-0.011, 0.012, -0.011), Vector3(0.011, 0.068, 0.011), mat, true)
	_box(root, helpers, p, "Collar", Vector3(-0.015, 0.068, -0.015), Vector3(0.015, 0.080, 0.015), mat, true)
	_box(root, helpers, p, "Cross_V", Vector3(-0.004, 0.080, -0.004), Vector3(0.004, 0.105, 0.004), mat, true)
	_box(root, helpers, p, "Cross_Arm_L", Vector3(-0.011, 0.089, -0.003), Vector3(-0.004, 0.096, 0.003), mat, true)
	_box(root, helpers, p, "Cross_Arm_R", Vector3(0.004, 0.089, -0.003), Vector3(0.011, 0.096, 0.003), mat, true)
	return p


static func _build_rook_piece(root: Node3D, helpers: Dictionary, parent: Node, node_name: String, pos: Vector3, mat: Material) -> Node3D:
	var p := _make_node3d(root, parent, node_name, pos)
	_box(root, helpers, p, "Base", Vector3(-0.017, 0.000, -0.017), Vector3(0.017, 0.012, 0.017), mat, true)
	_box(root, helpers, p, "Tower", Vector3(-0.012, 0.012, -0.012), Vector3(0.012, 0.058, 0.012), mat, true)
	_box(root, helpers, p, "Crown", Vector3(-0.015, 0.058, -0.015), Vector3(0.015, 0.068, 0.015), mat, true)
	# 4 corner merlons (disjoint in X/Z)
	_box(root, helpers, p, "Merlon_NW", Vector3(-0.015, 0.068, -0.015), Vector3(-0.007, 0.078, -0.007), mat, true)
	_box(root, helpers, p, "Merlon_NE", Vector3(0.007, 0.068, -0.015), Vector3(0.015, 0.078, -0.007), mat, true)
	_box(root, helpers, p, "Merlon_SW", Vector3(-0.015, 0.068, 0.007), Vector3(-0.007, 0.078, 0.015), mat, true)
	_box(root, helpers, p, "Merlon_SE", Vector3(0.007, 0.068, 0.007), Vector3(0.015, 0.078, 0.015), mat, true)
	return p


static func _build_pawn_piece(root: Node3D, helpers: Dictionary, parent: Node, node_name: String, pos: Vector3, mat: Material) -> Node3D:
	var p := _make_node3d(root, parent, node_name, pos)
	_box(root, helpers, p, "Base", Vector3(-0.014, 0.000, -0.014), Vector3(0.014, 0.010, 0.014), mat, true)
	_box(root, helpers, p, "Body", Vector3(-0.009, 0.010, -0.009), Vector3(0.009, 0.040, 0.009), mat, true)
	_box(root, helpers, p, "Head", Vector3(-0.011, 0.040, -0.011), Vector3(0.011, 0.056, 0.011), mat, true)
	return p


static func _build_pickup_chess_knight(
	root: Node3D,
	helpers: Dictionary,
	parent: Node,
	pos: Vector3,
	mat: Material,
	accent_mat: Material
) -> Node3D:
	var knight := _make_node3d(root, parent, "PickupChessKnight", pos)
	_box(root, helpers, knight, "Knight_Base", Vector3(-0.018, 0.000, -0.018), Vector3(0.018, 0.012, 0.018), mat, true)
	_box(root, helpers, knight, "Knight_Collar", Vector3(-0.015, 0.012, -0.015), Vector3(0.015, 0.018, 0.015), accent_mat, true)
	_box(root, helpers, knight, "Knight_Neck", Vector3(-0.012, 0.018, -0.008), Vector3(0.012, 0.056, 0.012), mat, true)
	_box(root, helpers, knight, "Knight_Head", Vector3(-0.009, 0.056, -0.018), Vector3(0.009, 0.076, 0.010), mat, true)
	_box(root, helpers, knight, "Knight_Ear_L", Vector3(-0.009, 0.076, 0.000), Vector3(-0.003, 0.088, 0.007), mat, true)
	_box(root, helpers, knight, "Knight_Ear_R", Vector3(0.003, 0.076, 0.000), Vector3(0.009, 0.088, 0.007), mat, true)

	_attach_interactable(
		root,
		knight,
		"pickup_chess_knight",
		"黑马棋子",
		"Black Knight",
		"拾取黑马棋子",
		"Take Black Knight",
		"pickup_chess_knight",
		Vector3(0.0, 0.14, 0.0),
		Vector3(1.4, 2.0, 3.2)
	)
	return knight


# ── 2. Folded Old Newspaper Pickup (Nightstand Front-East Corner) ──

static func _build_pickup_newspaper(root: Node3D, props_grp: Node3D, helpers: Dictionary) -> Node3D:
	# Nightstand top: x in [-0.58, 0.02], y = 0.62, z in [2.25, 2.85].
	# Clear of BedsideLamp_Base (x in [-0.38, -0.18], z in [2.45, 2.65]) and BedsideRuleCard (x <= -0.32).
	var paper := _make_node3d(root, props_grp, "PickupNewspaper", Vector3(-0.08, 0.620, 2.38))

	var sheet_bot_mat := _make_matte_mat(helpers, Color(0.83, 0.81, 0.75), 0.88)
	var sheet_top_mat := _make_matte_mat(helpers, Color(0.89, 0.87, 0.81), 0.86)
	var headline_mat := _make_matte_mat(helpers, Color(0.20, 0.21, 0.23), 0.84)
	var column_mat := _make_matte_mat(helpers, Color(0.46, 0.46, 0.48), 0.88)

	# 2 staggered light-grey newsprint layers + dark grey headline & columns
	_box(root, helpers, paper, "News_SheetBot", Vector3(-0.075, 0.000, -0.105), Vector3(0.075, 0.008, 0.105), sheet_bot_mat, true)
	_box(root, helpers, paper, "News_SheetTop", Vector3(-0.068, 0.008, -0.097), Vector3(0.082, 0.015, 0.113), sheet_top_mat, true)
	_box(root, helpers, paper, "News_Headline", Vector3(-0.058, 0.015, -0.085), Vector3(0.070, 0.021, -0.052), headline_mat, true)
	_box(root, helpers, paper, "News_Col_L", Vector3(-0.058, 0.015, -0.036), Vector3(-0.002, 0.020, 0.088), column_mat, true)
	_box(root, helpers, paper, "News_Col_R", Vector3(0.012, 0.015, -0.036), Vector3(0.068, 0.020, 0.088), column_mat, true)

	_attach_interactable(
		root,
		paper,
		"pickup_newspaper",
		"旧报纸",
		"Old Newspaper",
		"拾取旧报纸",
		"Take Newspaper",
		"pickup_newspaper",
		Vector3(0.0, 0.14, 0.0),
		Vector3(1.4, 2.0, 3.2)
	)
	return paper


# ── 3. Expandable Backpack Container Pickups ──

static func _build_pickup_belt_pouch(root: Node3D, props_grp: Node3D, helpers: Dictionary) -> Node3D:
	# Placed on exposed East-South corner of WestDresser top (y = 0.85, x in [-2.42, -2.10], z in [-0.52, 0.52]).
	var pouch := _make_node3d(root, props_grp, "PickupBeltPouch", Vector3(-2.25, 0.850, 0.32))

	var leather_mat := _make_matte_mat(helpers, Color(0.28, 0.17, 0.10), 0.72)
	var flap_mat := _make_matte_mat(helpers, Color(0.22, 0.13, 0.08), 0.70)
	var brass_mat := _make_metallic_mat(Color(0.78, 0.60, 0.24), 0.32, 0.62)

	_box(root, helpers, pouch, "Pouch_Body", Vector3(-0.080, 0.000, -0.100), Vector3(0.080, 0.095, 0.100), leather_mat, true)
	_box(root, helpers, pouch, "Pouch_TopFlap", Vector3(-0.088, 0.095, -0.106), Vector3(0.088, 0.118, 0.106), flap_mat, true)
	_box(root, helpers, pouch, "Pouch_FrontFlap", Vector3(0.080, 0.045, -0.092), Vector3(0.096, 0.095, 0.092), flap_mat, true)
	_box(root, helpers, pouch, "Pouch_BrassBuckle", Vector3(0.096, 0.036, -0.025), Vector3(0.108, 0.072, 0.025), brass_mat, true)
	_box(root, helpers, pouch, "Pouch_BeltLoop", Vector3(-0.102, 0.025, -0.035), Vector3(-0.080, 0.085, 0.035), flap_mat, true)

	_attach_interactable(
		root,
		pouch,
		"pickup_belt_pouch",
		"侦探挂带",
		"Detective Strap",
		"装备侦探挂带 (3件·≤1×3)",
		"Equip Strap (3x <=1x3)",
		"pickup_belt_pouch",
		Vector3(0.0, 0.22, 0.0),
		Vector3(1.5, 2.2, 3.4)
	)
	return pouch


static func _build_pickup_detective_bag(root: Node3D, props_grp: Node3D, helpers: Dictionary) -> Node3D:
	# Placed upright beside SafeSuitcase_Body (x in [-0.48, 0.12], z in [1.48, 1.82]) inside warm bedside light.
	var bag := _make_node3d(root, props_grp, "PickupDetectiveBag", Vector3(0.25, 0.000, 1.65))

	var leather_mat := _make_matte_mat(helpers, Color(0.32, 0.19, 0.11), 0.68)
	var flap_mat := _make_matte_mat(helpers, Color(0.24, 0.14, 0.08), 0.72)
	var brass_mat := _make_metallic_mat(Color(0.80, 0.62, 0.26), 0.30, 0.65)

	_box(root, helpers, bag, "Bag_Body", Vector3(-0.080, 0.000, -0.190), Vector3(0.080, 0.310, 0.190), leather_mat, true)
	_box(root, helpers, bag, "Bag_FlapTop", Vector3(-0.088, 0.310, -0.196), Vector3(0.088, 0.332, 0.196), flap_mat, true)
	_box(root, helpers, bag, "Bag_FlapFront", Vector3(0.080, 0.185, -0.182), Vector3(0.094, 0.310, 0.182), flap_mat, true)
	# Vertical straps & brass clasps on +X side
	_box(root, helpers, bag, "Bag_Strap_N", Vector3(0.080, 0.045, -0.120), Vector3(0.092, 0.185, -0.085), flap_mat, true)
	_box(root, helpers, bag, "Bag_Strap_S", Vector3(0.080, 0.045, 0.085), Vector3(0.092, 0.185, 0.120), flap_mat, true)
	_box(root, helpers, bag, "Bag_Clasp_N", Vector3(0.094, 0.165, -0.116), Vector3(0.106, 0.205, -0.089), brass_mat, true)
	_box(root, helpers, bag, "Bag_Clasp_S", Vector3(0.094, 0.165, 0.089), Vector3(0.106, 0.205, 0.116), brass_mat, true)
	# Top carrying handle
	_box(root, helpers, bag, "Bag_Handle_N", Vector3(-0.020, 0.332, -0.095), Vector3(0.020, 0.380, -0.065), flap_mat, true)
	_box(root, helpers, bag, "Bag_Handle_S", Vector3(-0.020, 0.332, 0.065), Vector3(0.020, 0.380, 0.095), flap_mat, true)
	_box(root, helpers, bag, "Bag_Handle_Grip", Vector3(-0.026, 0.380, -0.100), Vector3(0.026, 0.408, 0.100), leather_mat, true)

	_attach_interactable(
		root,
		bag,
		"pickup_satchel",
		"皮革公文包",
		"Leather Briefcase",
		"装备皮革公文包 (3×3)",
		"Equip Briefcase (3x3)",
		"pickup_satchel",
		Vector3(0.0, 0.48, 0.0),
		Vector3(1.5, 2.2, 3.5)
	)
	return bag


# ── 4. Persistent Bedroom Environment Details ──

static func _build_bedroom_rug(root: Node3D, props_grp: Node3D, helpers: Dictionary) -> Node3D:
	# Center woven rug strictly within y in [0.004, 0.014], clear of all floor props.
	var rug := _make_node3d(root, props_grp, "BedroomRug")
	var outer_mat := _make_matte_mat(helpers, Color(0.36, 0.22, 0.20), 0.94)
	var inner_mat := _make_matte_mat(helpers, Color(0.56, 0.48, 0.38), 0.92)
	_box(root, helpers, rug, "Rug_Base", Vector3(-1.45, 0.004, -0.85), Vector3(1.15, 0.009, 1.15), outer_mat, true)
	_box(root, helpers, rug, "Rug_Field", Vector3(-1.31, 0.009, -0.71), Vector3(1.01, 0.014, 1.01), inner_mat, true)
	return rug


static func _build_coat_rack(root: Node3D, props_grp: Node3D, helpers: Dictionary) -> Node3D:
	# Wooden coat rack hugging the South wall east of MainSwitch at (1.85, 0.00, 2.58).
	var rack := _make_node3d(root, props_grp, "CoatRack", Vector3(1.85, 0.000, 2.58))

	var wood_mat := _make_matte_mat(helpers, Color(0.34, 0.21, 0.13), 0.74)
	var coat_mat := _make_matte_mat(helpers, Color(0.58, 0.50, 0.39), 0.88)
	var lapel_mat := _make_matte_mat(helpers, Color(0.45, 0.37, 0.28), 0.86)
	var hat_mat := _make_matte_mat(helpers, Color(0.19, 0.19, 0.22), 0.86)
	var band_mat := _make_matte_mat(helpers, Color(0.34, 0.14, 0.15), 0.82)

	# Staggered cross-foot base (disjoint in Y)
	_box(root, helpers, rack, "Rack_Base_EW", Vector3(-0.23, 0.000, -0.03), Vector3(0.23, 0.045, 0.03), wood_mat, true)
	_box(root, helpers, rack, "Rack_Base_NS", Vector3(-0.03, 0.045, -0.23), Vector3(0.03, 0.085, 0.23), wood_mat, true)
	_box(root, helpers, rack, "Rack_Pole", Vector3(-0.026, 0.085, -0.026), Vector3(0.026, 1.760, 0.026), wood_mat, true)

	# 4 Staggered hooks (different Y bands so zero coplanar overlap)
	_box(root, helpers, rack, "Rack_Hook_N", Vector3(-0.014, 1.580, -0.140), Vector3(0.014, 1.612, -0.026), wood_mat, true)
	_box(root, helpers, rack, "Rack_Hook_S", Vector3(-0.014, 1.622, 0.026), Vector3(0.014, 1.654, 0.140), wood_mat, true)
	_box(root, helpers, rack, "Rack_Hook_W", Vector3(-0.140, 1.664, -0.014), Vector3(-0.026, 1.696, 0.014), wood_mat, true)
	_box(root, helpers, rack, "Rack_Hook_E", Vector3(0.026, 1.540, -0.014), Vector3(0.140, 1.572, 0.014), wood_mat, true)

	# Hanging detective trench coat silhouette on room-facing (-Z) hook
	_box(root, helpers, rack, "TrenchCoat_Shoulders", Vector3(-0.165, 1.460, -0.175), Vector3(0.165, 1.565, -0.055), coat_mat, true)
	_box(root, helpers, rack, "TrenchCoat_Torso", Vector3(-0.150, 0.560, -0.165), Vector3(0.150, 1.460, -0.065), coat_mat, true)
	_box(root, helpers, rack, "TrenchCoat_Lapel", Vector3(-0.075, 1.360, -0.185), Vector3(0.075, 1.555, -0.165), lapel_mat, true)
	_box(root, helpers, rack, "TrenchCoat_Belt", Vector3(-0.158, 1.030, -0.174), Vector3(0.158, 1.080, -0.056), lapel_mat, true)

	# Fedora hat perched on top of pole (y = 1.760)
	_box(root, helpers, rack, "Fedora_Brim", Vector3(-0.155, 1.760, -0.155), Vector3(0.155, 1.786, 0.155), hat_mat, true)
	_box(root, helpers, rack, "Fedora_Crown", Vector3(-0.092, 1.786, -0.092), Vector3(0.092, 1.898, 0.092), hat_mat, true)
	_box(root, helpers, rack, "Fedora_Band", Vector3(-0.098, 1.794, -0.098), Vector3(0.098, 1.824, 0.098), band_mat, true)

	return rack


static func _build_bedside_water_glass(root: Node3D, props_grp: Node3D, helpers: Dictionary) -> Node3D:
	# Back-left corner of Nightstand top (x in [-0.58, 0.02], y = 0.62, z in [2.25, 2.85]).
	var grp := _make_node3d(root, props_grp, "BedsideWaterGlass", Vector3(-0.48, 0.620, 2.72))
	var cork_mat := _make_matte_mat(helpers, Color(0.56, 0.42, 0.28), 0.88)
	var glass_mat := _make_translucent_mat(Color(0.76, 0.88, 0.94, 0.34), 0.10, 0.08)
	var water_mat := _make_translucent_mat(Color(0.54, 0.78, 0.90, 0.46), 0.12, 0.04)

	_box(root, helpers, grp, "Coaster", Vector3(-0.052, 0.000, -0.052), Vector3(0.052, 0.008, 0.052), cork_mat, true)
	_box(root, helpers, grp, "Tumbler", Vector3(-0.036, 0.008, -0.036), Vector3(0.036, 0.122, 0.036), glass_mat, true)
	_box(root, helpers, grp, "Water", Vector3(-0.028, 0.016, -0.028), Vector3(0.028, 0.086, 0.028), water_mat, true)
	return grp


static func _build_table_clock(root: Node3D, props_grp: Node3D, helpers: Dictionary) -> Node3D:
	# Standing wooden mantle/desk clock on North-East ledge of WestDresser (y = 0.85).
	var clk := _make_node3d(root, props_grp, "DeskTableClock", Vector3(-2.25, 0.850, -0.33))
	var mahogany_mat := _make_matte_mat(helpers, Color(0.28, 0.15, 0.10), 0.66)
	var dial_mat := _make_matte_mat(helpers, Color(0.92, 0.89, 0.80), 0.72)
	var hand_mat := _make_matte_mat(helpers, Color(0.12, 0.12, 0.14), 0.50)

	_box(root, helpers, clk, "Clock_Base", Vector3(-0.080, 0.000, -0.100), Vector3(0.080, 0.025, 0.100), mahogany_mat, true)
	_box(root, helpers, clk, "Clock_Body", Vector3(-0.066, 0.025, -0.082), Vector3(0.066, 0.185, 0.082), mahogany_mat, true)
	_box(root, helpers, clk, "Clock_Cap", Vector3(-0.074, 0.185, -0.092), Vector3(0.074, 0.205, 0.092), mahogany_mat, true)
	_box(root, helpers, clk, "Clock_Dial", Vector3(0.066, 0.055, -0.050), Vector3(0.074, 0.155, 0.050), dial_mat, true)
	_box(root, helpers, clk, "Clock_Hand_Hour", Vector3(0.074, 0.102, -0.004), Vector3(0.080, 0.136, 0.004), hand_mat, true)
	_box(root, helpers, clk, "Clock_Hand_Min", Vector3(0.080, 0.102, 0.004), Vector3(0.086, 0.110, 0.038), hand_mat, true)
	return clk


static func _build_wall_paintings(root: Node3D, props_grp: Node3D, helpers: Dictionary) -> void:
	var frame_mat := _make_matte_mat(helpers, Color(0.26, 0.18, 0.12), 0.70)
	var mat_board := _make_matte_mat(helpers, Color(0.86, 0.83, 0.76), 0.88)
	var sky_mat := _make_matte_mat(helpers, Color(0.22, 0.28, 0.36), 0.86)
	var hill_mat := _make_matte_mat(helpers, Color(0.15, 0.17, 0.21), 0.88)
	var moon_mat := _make_matte_mat(helpers, Color(0.88, 0.82, 0.66), 0.75)

	# 1) South Wall Painting above Bed (z inner wall face = 3.00, y in [1.58, 2.22])
	var p_south := _make_node3d(root, props_grp, "WallPainting_South", Vector3(-1.65, 1.90, 2.972))
	# Disjoint 4 frame rails (z in [-0.018, 0.022], world z in [2.954, 2.994] -> 0.006m off wall)
	_box(root, helpers, p_south, "Frame_Top", Vector3(-0.48, 0.28, -0.018), Vector3(0.48, 0.32, 0.022), frame_mat, true)
	_box(root, helpers, p_south, "Frame_Bot", Vector3(-0.48, -0.32, -0.018), Vector3(0.48, -0.28, 0.022), frame_mat, true)
	_box(root, helpers, p_south, "Frame_L", Vector3(-0.48, -0.28, -0.018), Vector3(-0.44, 0.28, 0.022), frame_mat, true)
	_box(root, helpers, p_south, "Frame_R", Vector3(0.44, -0.28, -0.018), Vector3(0.48, 0.28, 0.022), frame_mat, true)
	# Mat board & minimalist nocturne art (each depth layer >= 0.006m apart)
	_box(root, helpers, p_south, "MatBoard", Vector3(-0.432, -0.272, 0.004), Vector3(0.432, 0.272, 0.016), mat_board, true)
	_box(root, helpers, p_south, "Canvas_Sky", Vector3(-0.370, -0.210, -0.002), Vector3(0.370, 0.210, 0.004), sky_mat, true)
	_box(root, helpers, p_south, "Canvas_Ridge", Vector3(-0.350, -0.195, -0.008), Vector3(0.350, -0.020, -0.002), hill_mat, true)
	_box(root, helpers, p_south, "Canvas_Moon", Vector3(0.120, 0.050, -0.008), Vector3(0.210, 0.140, -0.002), moon_mat, true)

	# 2) West Wall Painting north of WestDresser (x inner wall face = -3.00, y in [1.58, 2.22])
	var p_west := _make_node3d(root, props_grp, "WallPainting_West", Vector3(-2.972, 1.90, -1.75))
	var ochre_mat := _make_matte_mat(helpers, Color(0.56, 0.42, 0.28), 0.86)
	var arch_mat := _make_matte_mat(helpers, Color(0.24, 0.20, 0.18), 0.86)

	_box(root, helpers, p_west, "Frame_Top", Vector3(-0.022, 0.28, -0.44), Vector3(0.018, 0.32, 0.44), frame_mat, true)
	_box(root, helpers, p_west, "Frame_Bot", Vector3(-0.022, -0.32, -0.44), Vector3(0.018, -0.28, 0.44), frame_mat, true)
	_box(root, helpers, p_west, "Frame_N", Vector3(-0.022, -0.28, -0.44), Vector3(0.018, 0.28, -0.40), frame_mat, true)
	_box(root, helpers, p_west, "Frame_S", Vector3(-0.022, -0.28, 0.40), Vector3(0.018, 0.28, 0.44), frame_mat, true)
	_box(root, helpers, p_west, "MatBoard", Vector3(-0.016, -0.272, -0.392), Vector3(-0.004, 0.272, 0.392), mat_board, true)
	_box(root, helpers, p_west, "Canvas_BG", Vector3(-0.004, -0.210, -0.330), Vector3(0.002, 0.210, 0.330), ochre_mat, true)
	_box(root, helpers, p_west, "Canvas_Pillar_L", Vector3(0.002, -0.190, -0.220), Vector3(0.008, 0.150, -0.100), arch_mat, true)
	_box(root, helpers, p_west, "Canvas_Pillar_R", Vector3(0.002, -0.190, 0.060), Vector3(0.008, 0.185, 0.190), arch_mat, true)


# ── 5. Dark-Zone Study Clutter (Disappears Post-Wake with DarkZoneProps) ──

static func _build_dark_extra_props(
	root: Node3D,
	dark_zone_grp: Node3D,
	helpers: Dictionary
) -> Node3D:
	# DarkDesk_Top: x in [1.30, 2.50], y = 0.80, z in [-2.55, -1.75].
	# DarkParcel occupies x in [1.58, 2.06], z in [-2.32, -1.96].
	var extra := _make_node3d(root, dark_zone_grp, "DarkExtraProps")

	# 5a. Coffee Cup & Saucer (front-right desk corner)
	var cup := _make_node3d(root, extra, "DarkCoffeeCup", Vector3(2.24, 0.800, -1.87))
	var ceramic_mat := _make_matte_mat(helpers, Color(0.88, 0.86, 0.82), 0.42)
	var coffee_mat := _make_matte_mat(helpers, Color(0.14, 0.08, 0.05), 0.32)
	_box(root, helpers, cup, "Saucer", Vector3(-0.075, 0.000, -0.075), Vector3(0.075, 0.012, 0.075), ceramic_mat, true)
	_box(root, helpers, cup, "Cup_Body", Vector3(-0.044, 0.012, -0.044), Vector3(0.044, 0.092, 0.044), ceramic_mat, true)
	_box(root, helpers, cup, "Cup_Coffee", Vector3(-0.036, 0.092, -0.036), Vector3(0.036, 0.098, 0.036), coffee_mat, true)
	_box(root, helpers, cup, "Cup_Handle", Vector3(0.044, 0.032, -0.012), Vector3(0.070, 0.074, 0.012), ceramic_mat, true)

	# 5b. Open Case Notebook & Fountain Pen (left side of desk & front strip)
	var nb := _make_node3d(root, extra, "DarkCaseNotebook", Vector3(1.44, 0.800, -2.03))
	var cover_mat := _make_matte_mat(helpers, Color(0.20, 0.16, 0.14), 0.78)
	var page_mat := _make_matte_mat(helpers, Color(0.91, 0.88, 0.80), 0.88)
	var ink_mat := _make_matte_mat(helpers, Color(0.22, 0.24, 0.28), 0.86)
	var pen_mat := _make_matte_mat(helpers, Color(0.12, 0.14, 0.20), 0.44)
	var nib_mat := _make_metallic_mat(Color(0.80, 0.65, 0.30), 0.30, 0.65)

	_box(root, helpers, nb, "Cover", Vector3(-0.100, 0.000, -0.170), Vector3(0.100, 0.008, 0.170), cover_mat, true)
	_box(root, helpers, nb, "Page_N", Vector3(-0.092, 0.008, -0.162), Vector3(0.092, 0.016, -0.006), page_mat, true)
	_box(root, helpers, nb, "Page_S", Vector3(-0.092, 0.008, 0.006), Vector3(0.092, 0.016, 0.162), page_mat, true)
	_box(root, helpers, nb, "Ink_Line1", Vector3(-0.070, 0.016, -0.132), Vector3(0.062, 0.022, -0.116), ink_mat, true)
	_box(root, helpers, nb, "Ink_Line2", Vector3(-0.070, 0.016, 0.036), Vector3(0.048, 0.022, 0.052), ink_mat, true)

	# Fountain pen resting on desk front strip (clear of DarkParcel z <= -1.96)
	var pen := _make_node3d(root, extra, "DarkFountainPen", Vector3(1.72, 0.800, -1.86))
	_box(root, helpers, pen, "Pen_Barrel", Vector3(-0.090, 0.000, -0.008), Vector3(0.060, 0.014, 0.008), pen_mat, true)
	_box(root, helpers, pen, "Pen_Nib", Vector3(0.060, 0.003, -0.005), Vector3(0.096, 0.011, 0.005), nib_mat, true)

	# 5c. Stack of 3 Case-File Books (back-right desk corner, staggered edges)
	var books := _make_node3d(root, extra, "DarkBookStack", Vector3(2.29, 0.800, -2.34))
	var b1_mat := _make_matte_mat(helpers, Color(0.18, 0.22, 0.30), 0.80)
	var b2_mat := _make_matte_mat(helpers, Color(0.38, 0.17, 0.16), 0.80)
	var b3_mat := _make_matte_mat(helpers, Color(0.20, 0.30, 0.22), 0.80)

	_box(root, helpers, books, "Book_1_Navy", Vector3(-0.170, 0.000, -0.155), Vector3(0.170, 0.046, 0.145), b1_mat, true)
	_box(root, helpers, books, "Book_2_Burgundy", Vector3(-0.150, 0.046, -0.130), Vector3(0.150, 0.090, 0.155), b2_mat, true)
	_box(root, helpers, books, "Book_3_Forest", Vector3(-0.130, 0.090, -0.105), Vector3(0.130, 0.128, 0.165), b3_mat, true)

	# 5d. Wooden Wastebasket on floor beside East side of DarkDesk (x in [2.56, 2.86], z in [-2.38, -2.08])
	var bin := _make_node3d(root, extra, "DarkWastebasket", Vector3(2.71, 0.000, -2.23))
	var bin_mat := _make_matte_mat(helpers, Color(0.36, 0.24, 0.15), 0.82)
	var paper_ball_mat := _make_matte_mat(helpers, Color(0.84, 0.82, 0.76), 0.90)

	_box(root, helpers, bin, "Bin_Base", Vector3(-0.130, 0.000, -0.130), Vector3(0.130, 0.025, 0.130), bin_mat, true)
	_box(root, helpers, bin, "Bin_Wall_N", Vector3(-0.150, 0.025, -0.150), Vector3(0.150, 0.340, -0.126), bin_mat, true)
	_box(root, helpers, bin, "Bin_Wall_S", Vector3(-0.150, 0.025, 0.126), Vector3(0.150, 0.340, 0.150), bin_mat, true)
	_box(root, helpers, bin, "Bin_Wall_W", Vector3(-0.150, 0.025, -0.126), Vector3(-0.126, 0.340, 0.126), bin_mat, true)
	_box(root, helpers, bin, "Bin_Wall_E", Vector3(0.126, 0.025, -0.126), Vector3(0.150, 0.340, 0.126), bin_mat, true)
	_box(root, helpers, bin, "Bin_Paper", Vector3(-0.048, 0.025, -0.042), Vector3(0.042, 0.115, 0.048), paper_ball_mat, true)

	return extra


# ── Internal Helpers ──

static func _get_or_create_group(parent: Node3D, group_name: String, owner_root: Node3D = null) -> Node3D:
	var own := owner_root if owner_root != null else parent
	var existing := parent.get_node_or_null(group_name) as Node3D
	if existing != null:
		return existing
	return _make_node3d(own, parent, group_name)


static func _make_node3d(root: Node3D, parent: Node, node_name: String, pos := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	parent.add_child(n)
	n.owner = root
	return n


static func _attach_interactable(
	root: Node3D,
	host: Node3D,
	id: String,
	title_zh: String,
	title_en: String,
	verb_zh: String,
	verb_en: String,
	action_id: String,
	anchor: Vector3,
	dists := Vector3(1.4, 2.0, 3.2)
) -> Node3D:
	var it := InteractableScript.new()
	it.name = "Interactable"
	it.interactable_id = id
	it.title_zh = title_zh
	it.title_en = title_en
	it.verb_zh = verb_zh
	it.verb_en = verb_en
	it.action_id = action_id
	it.anchor_offset = anchor
	it.dist_selected = dists.x
	it.dist_activatable = dists.y
	it.dist_potential = dists.z
	host.add_child(it)
	it.owner = root
	return it


static func _make_matte_mat(helpers: Dictionary, albedo: Color, rough := 0.82) -> StandardMaterial3D:
	for key in ["make_mat", "make_matte_mat"]:
		var fn: Variant = helpers.get(key, null)
		if fn is Callable:
			var res: Variant = (fn as Callable).call(albedo, rough)
			if res is StandardMaterial3D:
				return res as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = 0.04
	return m


static func _make_metallic_mat(albedo: Color, rough := 0.34, metallic := 0.60) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metallic
	return m


static func _make_translucent_mat(albedo: Color, rough := 0.10, metallic := 0.08) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metallic
	return m


static func _box(
	root: Node3D,
	helpers: Dictionary,
	parent: Node,
	node_name: String,
	bmin: Vector3,
	bmax: Vector3,
	mat: Material,
	preserve := true,
	with_collision := false
) -> Node3D:
	var node: Node3D = null
	for key in ["add_box", "box_bounds"]:
		var fn: Variant = helpers.get(key, null)
		if fn is Callable:
			var res: Variant = (fn as Callable).call(parent, node_name, bmin, bmax, mat, with_collision)
			if res is Node3D:
				node = res as Node3D
				break

	if node == null:
		var size := bmax - bmin
		assert(size.x > 0.001 and size.y > 0.001 and size.z > 0.001, "Invalid box bounds for %s" % node_name)
		var center := (bmin + bmax) * 0.5
		var bm := BoxMesh.new()
		bm.size = size
		if with_collision:
			var body := StaticBody3D.new()
			body.name = node_name
			body.position = center
			var mi := MeshInstance3D.new()
			mi.name = "Mesh"
			mi.mesh = bm
			if mat != null:
				mi.material_override = mat
			body.add_child(mi)
			var cs := CollisionShape3D.new()
			cs.name = "Col"
			var bs := BoxShape3D.new()
			bs.size = size
			cs.shape = bs
			body.add_child(cs)
			parent.add_child(body)
			mi.owner = root
			cs.owner = root
			body.owner = root
			node = body
		else:
			var mi := MeshInstance3D.new()
			mi.name = node_name
			mi.position = center
			mi.mesh = bm
			if mat != null:
				mi.material_override = mat
			parent.add_child(mi)
			mi.owner = root
			node = mi

	if preserve and node != null:
		node.set_meta("whitebox_preserve", true)
	return node
