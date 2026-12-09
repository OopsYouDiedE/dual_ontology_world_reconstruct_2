extends SceneTree
## Builds levels/sandbox_multi_rules_b/test_riddle_corridor_m01_c02_b01/test_riddle_corridor_m01_c02_b01.tscn
## Riddle-style prototype: M-01 (Hilbert shift) × C-02 (Wainscot chain) × B-01 (Brass balance scale).
##   godot --headless --path . -s res://levels/sandbox_multi_rules_b/test_riddle_corridor_m01_c02_b01/build_riddle_corridor_m01_c02_b01.gd

const OUT := "res://levels/sandbox_multi_rules_b/test_riddle_corridor_m01_c02_b01/test_riddle_corridor_m01_c02_b01.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const UiStyle := preload("res://framework/ui/UiTheme.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_multi_rules_b/test_riddle_corridor_m01_c02_b01/RiddleCorridorM01C02B01Level.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Corridor := preload("res://world/matter/HilbertCorridor3D.gd")
const Slot := preload("res://world/matter/DoorplateSlot3D.gd")
const Chain := preload("res://world/transaction/WainscotChain3D.gd")
const Ward := preload("res://world/transaction/OminousWard3D.gd")
const Scale := preload("res://world/balance/BrassBalanceScale3D.gd")
const Beacon := preload("res://world/balance/LiquidationBeacon3D.gd")

const WEST_DOOR_W := 1.7
const WEST_DOOR_H := 2.3
const EAST_DOOR_W := 2.0
const EAST_DOOR_H := 2.55

var scene: Node3D
var kit: Kit

func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()

func build() -> void:
	scene = Structure.new()
	scene.name = "RiddleCorridorM01C02B01"
	scene.template_id = "riddle_corridor_m01_c02_b01"
	scene.room_label = "Riddle Prototype M-01 x C-02 x B-01"
	scene.lot_size = 28
	kit = Kit.new(scene, 3.3)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("120e18")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("4a3d52")
	we.ambient_light_energy = 0.58
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("d2c6b4", 0.84)
	var ward_wall := Kit.finish("544366", 0.82)
	var ward_floor := Kit.finish("34224a", 0.68, true)
	var corr_floor := Kit.finish("523f32", 0.72, true)
	var exit_floor := Kit.finish("ede6d8", 0.55)
	var exit_wall := Kit.finish("f7f1e3", 0.72)
	var ceil_mat := Kit.finish("5b535e", 0.92)
	var exit_ceil := Kit.finish("faf5ea", 0.75)
	var bronze := Kit.finish("5e452a", 0.36)
	var brass_leaf := Kit.finish("b58b43", 0.30)
	var gold_trim := Kit.flat("f2c86b", 0.75)

	# 1) West Purple-Mist Ward (0..4, 0.5..5.5), Main Hall (4..14, 0..6), Sunlit East Exit Corridor (14..20, 1.2..4.8)
	kit.floor_room("purple_mist_ward", 0.0, 0.5, 4.0, 5.5, ward_floor, ceil_mat)
	kit.floor_room("main_corridor", 4.0, 0.0, 14.0, 6.0, corr_floor, ceil_mat)
	kit.floor_room("sunlit_exit_corridor", 14.0, 1.2, 20.0, 4.8, exit_floor, exit_ceil)

	kit.wall("N_Ward", Vector2(0, 0.5), Vector2(4, 0.5), ward_wall)
	kit.wall("S_Ward", Vector2(0, 5.5), Vector2(4, 5.5), ward_wall)
	kit.wall("W_Ward", Vector2(0, 0.5), Vector2(0, 5.5), ward_wall)
	kit.wall("Mid_Ward", Vector2(4, 0), Vector2(4, 6), plaster, [[3.0, WEST_DOOR_W, 0.0, WEST_DOOR_H]])
	kit.wall("N_Corr", Vector2(4, 0), Vector2(14, 0), plaster)
	kit.wall("S_Corr", Vector2(4, 6), Vector2(14, 6), plaster)
	kit.wall("E_Corr", Vector2(14, 0), Vector2(14, 6), plaster, [[3.0, EAST_DOOR_W, 0.0, EAST_DOOR_H]])
	kit.wall("N_Exit", Vector2(14, 1.2), Vector2(20, 1.2), exit_wall)
	kit.wall("S_Exit", Vector2(14, 4.8), Vector2(20, 4.8), exit_wall)
	kit.wall("E_Exit", Vector2(20, 1.2), Vector2(20, 4.8), exit_wall)

	var shell := kit.group("Shell")
	# Warm daylight glow wall at the end of the exterior exit corridor
	kit.mesh_box(shell, "ExitDaylightWall", Vector3(0.08, 3.2, 3.5), Vector3(19.85, 1.6, 3.0), Kit.flat("fff6de", 2.0), false)
	# Lighting: purple mist ward, warm main hall, bright warm-white exit corridor
	kit.put(shell, _omni("c57dff", 2.1, 8.5), "PurpleMistLight", Vector3(2.0, 2.75, 3.0))
	kit.put(shell, _omni("ffe0b2", 1.8, 12.0), "CorridorLightWest", Vector3(7.0, 2.8, 3.0))
	kit.put(shell, _omni("ffe3ba", 1.8, 12.0), "CorridorLightEast", Vector3(11.5, 2.8, 3.0))
	kit.put(shell, _omni("fff5dc", 2.8, 10.0), "ExitLightNear", Vector3(15.6, 2.7, 3.0))
	kit.put(shell, _omni("fff8e8", 3.0, 11.0), "ExitLightFar", Vector3(18.5, 2.7, 3.0))

	# West archway dark bronze frame
	kit.mesh_box(shell, "WestFrameN", Vector3(0.26, WEST_DOOR_H, 0.14), Vector3(4.0, WEST_DOOR_H * 0.5, 3.0 - WEST_DOOR_W * 0.5), bronze, false)
	kit.mesh_box(shell, "WestFrameS", Vector3(0.26, WEST_DOOR_H, 0.14), Vector3(4.0, WEST_DOOR_H * 0.5, 3.0 + WEST_DOOR_W * 0.5), bronze, false)
	kit.mesh_box(shell, "WestFrameTop", Vector3(0.28, 0.16, WEST_DOOR_W + 0.24), Vector3(4.0, WEST_DOOR_H + 0.06, 3.0), bronze, false)

	var rooms := kit.group("Rooms")
	var hall := kit.group("HilbertMistCorridor", rooms)

	# 2) Three minimalist 1900 weird-tale brass plaques (zero keybinds or step spoilers)
	_plaque(hall, "PlaqueRule1", Vector3(7.4, 2.05, 5.84), PI,
		"「客栈规约 · 壹」\n借号生室者，必偿其衡。", Color("f5d78e"))
	_plaque(hall, "PlaqueRule2", Vector3(4.16, 2.72, 3.0), PI * 0.5,
		"「客栈规约 · 贰」\n离墙一步，雾不留客。", Color("e2c4ff"))
	_plaque(hall, "PlaqueRule3", Vector3(13.84, 2.15, 4.95), -PI * 0.5,
		"「客栈规约 · 叁」\n衡平钥合，方启归门。", Color("f5d78e"))

	# 3) M-01 HilbertCorridor3D (on south wall, completely clear of west doorway & wainscot lane)
	var corr := Corridor.new()
	corr.corridor_id = "riddle_hall"
	corr.max_shift = 1
	corr.debt_per_shift = 4
	corr.secret_room_bounds = Vector3(3.6, 3.2, 4.8)
	corr.secret_room_offset = Vector3(-5.4, 1.6, -2.15)
	kit.put(hall, corr, "MistHallCorridor", Vector3(7.4, 0.0, 5.15))

	for i in range(3):
		var sl := Slot.new()
		sl.corridor_id = "riddle_hall"
		sl.base_number = i + 1
		kit.put(hall, sl, "Doorplate_%d" % (i + 1), Vector3(7.0 + float(i) * 2.2, 0.0, 0.16))

	# 4) C-02 WainscotChain3D (clearly visible gap at west threshold, bridged by M-01 shift)
	var evict := Marker3D.new()
	kit.put(hall, evict, "WardEvictMarker", Vector3(5.8, 0.0, 3.0))

	var chain := Chain.new()
	chain.chain_id = "riddle_rail"
	chain.start_is_auspicious = true
	chain.reach_radius = 1.35
	chain.coyote_seconds = 0.45
	chain.points = PackedVector3Array([
		Vector3(5.0, 0.0, 0.65),
		Vector3(4.55, 0.0, 2.18),
		Vector3(3.15, 0.0, 2.18),
		Vector3(1.5, 0.0, 2.18),
	])
	chain.bridge_segment_index = 1
	chain.bridge_expression = "hilbert_room1_open_riddle_hall"
	kit.put(hall, chain, "RiddleWainscotChain", Vector3.ZERO)

	var ward := Ward.new()
	ward.ward_id = "purple_ward"
	ward.required_chain_id = "riddle_rail"
	ward.box_size = Vector3(3.6, 3.2, 4.8)
	ward.box_offset = Vector3(0.0, 1.6, 0.0)
	ward.penalty_grace = 0.35
	kit.put(hall, ward, "PurpleMistWard", Vector3(2.0, 0.0, 3.0))
	ward.evict_marker = ward.get_path_to(evict)

	# 5) Floating glowing large brass key inside Purple Mist Ward (directly visible through west doorway!)
	var key_ped := kit.put(hall, Node3D.new(), "WardKeyPedestal", Vector3(1.5, 0.0, 3.0)) as Node3D
	kit.solid_box(key_ped, "PedestalBase", Vector3(0.56, 0.78, 0.56), Vector3(0.0, 0.39, 0.0), Kit.finish("3d2f52", 0.48))
	kit.mesh_box(key_ped, "PedestalTrim", Vector3(0.62, 0.08, 0.62), Vector3(0.0, 0.80, 0.0), brass_leaf, false)
	var key_pivot := kit.put(key_ped, Node3D.new(), "KeyPivot", Vector3(0.0, 1.24, 0.0)) as Node3D
	var key_gold := Kit.flat("ffd75e", 1.9)
	# Ornate oversized brass key silhouette (bow ring + shaft + teeth)
	kit.mesh_box(key_pivot, "KeyBowTop", Vector3(0.24, 0.06, 0.07), Vector3(-0.22, 0.11, 0.0), key_gold, false)
	kit.mesh_box(key_pivot, "KeyBowBot", Vector3(0.24, 0.06, 0.07), Vector3(-0.22, -0.11, 0.0), key_gold, false)
	kit.mesh_box(key_pivot, "KeyBowL", Vector3(0.06, 0.24, 0.07), Vector3(-0.31, 0.0, 0.0), key_gold, false)
	kit.mesh_box(key_pivot, "KeyBowR", Vector3(0.06, 0.24, 0.07), Vector3(-0.13, 0.0, 0.0), key_gold, false)
	kit.mesh_box(key_pivot, "KeyShaft", Vector3(0.42, 0.07, 0.07), Vector3(0.10, 0.0, 0.0), key_gold, false)
	kit.mesh_box(key_pivot, "KeyBit1", Vector3(0.06, 0.13, 0.07), Vector3(0.18, -0.09, 0.0), key_gold, false)
	kit.mesh_box(key_pivot, "KeyBit2", Vector3(0.06, 0.16, 0.07), Vector3(0.28, -0.10, 0.0), key_gold, false)
	kit.put(key_ped, _omni("ffd970", 2.0, 4.5), "KeyHaloLight", Vector3(0.0, 1.32, 0.0))
	kit.interactable(key_ped, "riddle_ward_key_pedestal", "黄铜钥匙", "Brass Key",
		"拾取钥匙", "Take Key", "riddle_take_ward_key", Vector3(0.0, 1.18, 0.0), "Interactable", Vector3(1.8, 2.4, 3.6))

	# 6) B-01 BrassBalanceScale3D + LiquidationBeacon3D (positioned beside the east double doors)
	var scale := Scale.new()
	scale.scale_id = "riddle_scale"
	scale.debt_limit = 4
	scale.initial_debt = 0
	kit.put(hall, scale, "RiddleBalanceScale", Vector3(11.8, 0.0, 4.95))

	var beacon := Beacon.new()
	kit.put(hall, beacon, "RiddleLiquidationBeacon", Vector3(13.55, 2.82, 3.0))

	# 7) Physical Crimson Liquidation Iron Portcullis (directly in front of east double doors)
	var portcullis := kit.put(hall, Node3D.new(), "IronPortcullis", Vector3(13.68, 2.38, 3.0)) as Node3D
	var crimson_iron := Kit.flat("a8242c", 0.55)
	var dark_iron := Kit.finish("4a181c", 0.38)
	for i in range(7):
		var bz := -0.90 + float(i) * 0.30
		kit.mesh_box(portcullis, "Bar_%d" % i, Vector3(0.065, 2.45, 0.065), Vector3(0.0, 1.28, bz), crimson_iron, false)
		kit.mesh_box(portcullis, "Spike_%d" % i, Vector3(0.04, 0.14, 0.04), Vector3(0.0, 0.02, bz), dark_iron, false)
	for y_bar in [0.35, 1.25, 2.15]:
		kit.mesh_box(portcullis, "Cross_%d" % int(y_bar * 10), Vector3(0.09, 0.08, 1.98), Vector3(0.0, y_bar, 0.0), dark_iron, false)
	# Portcullis collision body (enabled when lowered)
	var p_body := kit.put(portcullis, StaticBody3D.new(), "PortcullisBody") as StaticBody3D
	var p_shape := CollisionShape3D.new()
	var p_box := BoxShape3D.new()
	p_box.size = Vector3(0.18, 2.45, 2.0)
	p_shape.shape = p_box
	kit.put(p_body, p_shape, "Shape", Vector3(0.0, 1.25, 0.0))

	# 8) Grand Double-Leaf Brass Return Doors (swing outward into warm-white exit corridor)
	var east_door := kit.put(hall, Node3D.new(), "EastDoubleDoor", Vector3(14.0, 0.0, 3.0)) as Node3D
	# Ornate arch frame
	kit.mesh_box(east_door, "FrameN", Vector3(0.32, EAST_DOOR_H, 0.18), Vector3(0.0, EAST_DOOR_H * 0.5, -1.04), bronze, false)
	kit.mesh_box(east_door, "FrameS", Vector3(0.32, EAST_DOOR_H, 0.18), Vector3(0.0, EAST_DOOR_H * 0.5, 1.04), bronze, false)
	kit.mesh_box(east_door, "FrameTop", Vector3(0.36, 0.22, 2.34), Vector3(0.0, EAST_DOOR_H + 0.08, 0.0), bronze, false)
	kit.mesh_box(east_door, "FrameGoldLine", Vector3(0.38, 0.05, 2.18), Vector3(0.0, EAST_DOOR_H - 0.01, 0.0), gold_trim, false)

	_build_door_leaf(east_door, "LeftLeafPivot", Vector3(0.0, 0.0, -0.96), 0.47, brass_leaf, bronze, gold_trim)
	_build_door_leaf(east_door, "RightLeafPivot", Vector3(0.0, 0.0, 0.96), -0.47, brass_leaf, bronze, gold_trim)

	kit.interactable(east_door, "riddle_east_return_door", "黄铜归门", "Brass Return Doors",
		"推开归门", "Open Return Doors", "riddle_open_return_door", Vector3(-0.35, 1.25, 0.0), "Interactable", Vector3(2.4, 3.0, 4.6))

	# 9) Single-room 3-rule probe (max_rules = 3)
	kit.rule_probe(hall, "riddle_m01_c02_b01", Vector3(9.0, 0.0, 3.0), 3)

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(8.4, 0.0, 3.0))
	Kit.finalize_variants(scene)

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

func _build_door_leaf(parent: Node, pivot_name: String, hinge_pos: Vector3, z_center: float, brass: Material, bronze: Material, gold: Material) -> void:
	var pivot := kit.put(parent, Node3D.new(), pivot_name, hinge_pos) as Node3D
	kit.mesh_box(pivot, "LeafPanel", Vector3(0.11, 2.48, 0.92), Vector3(0.0, 1.24, z_center), brass, false)
	kit.mesh_box(pivot, "InsetTop", Vector3(0.13, 0.85, 0.64), Vector3(0.0, 1.82, z_center), bronze, false)
	kit.mesh_box(pivot, "InsetBot", Vector3(0.13, 0.85, 0.64), Vector3(0.0, 0.66, z_center), bronze, false)
	var handle_z := z_center + (0.34 if z_center > 0.0 else -0.34)
	kit.mesh_box(pivot, "Handle", Vector3(0.20, 0.24, 0.05), Vector3(0.0, 1.18, handle_z), gold, false)
	var body := kit.put(pivot, StaticBody3D.new(), "DoorLeafBody") as StaticBody3D
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.16, 2.50, 0.94)
	col.shape = box
	kit.put(body, col, "Shape", Vector3(0.0, 1.25, z_center))

func _plaque(parent: Node, node_name: String, pos: Vector3, yaw: float, text: String, col: Color) -> void:
	var p := kit.put(parent, Node3D.new(), node_name, pos, yaw) as Node3D
	kit.mesh_box(p, "Trim", Vector3(2.38, 0.78, 0.03), Vector3(0.0, 0.0, -0.012), Kit.flat("9c7c46", 0.3), false)
	kit.mesh_box(p, "Board", Vector3(2.30, 0.70, 0.05), Vector3.ZERO, Kit.finish("211b26", 0.52), false)
	var lbl := Label3D.new()
	lbl.font = UiStyle.make_font()
	lbl.text = text
	lbl.font_size = 38
	lbl.pixel_size = 0.0038
	lbl.shaded = false
	lbl.double_sided = true
	lbl.render_priority = 4
	lbl.modulate = col
	lbl.outline_size = 8
	lbl.outline_modulate = Color("0a080c")
	kit.put(p, lbl, "Label", Vector3(0.0, 0.0, 0.06))

static func _omni(color: String, energy: float, reach: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.light_color = Color(color)
	o.light_energy = energy
	o.omni_range = reach
	o.omni_attenuation = 1.2
	o.shadow_enabled = false
	return o
