extends SceneTree
## Builds levels/sandbox_multi_rules_b/test_gauntlet_corridor_m01_c02_b01/test_gauntlet_corridor_m01_c02_b01.tscn
## Tri-rule gauntlet: M-01 (Hilbert shift) × C-02 (Wainscot chain) × B-01 (Brass balance scale).
##   godot --headless --path . -s res://levels/sandbox_multi_rules_b/test_gauntlet_corridor_m01_c02_b01/build_gauntlet_corridor_m01_c02_b01.gd

const OUT := "res://levels/sandbox_multi_rules_b/test_gauntlet_corridor_m01_c02_b01/test_gauntlet_corridor_m01_c02_b01.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const UiStyle := preload("res://framework/ui/UiTheme.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_multi_rules_b/test_gauntlet_corridor_m01_c02_b01/GauntletCorridorM01C02B01Level.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Corridor := preload("res://world/matter/HilbertCorridor3D.gd")
const Slot := preload("res://world/matter/DoorplateSlot3D.gd")
const Chain := preload("res://world/transaction/WainscotChain3D.gd")
const Ward := preload("res://world/transaction/OminousWard3D.gd")
const Scale := preload("res://world/balance/BrassBalanceScale3D.gd")
const Beacon := preload("res://world/balance/LiquidationBeacon3D.gd")
const FactSw := preload("res://world/topology/FactSwitch3D.gd")

const DOOR_W := 1.4
const DOOR_H := 2.2

var scene: Node3D
var kit: Kit

func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()

func build() -> void:
	scene = Structure.new()
	scene.name = "GauntletCorridorM01C02B01"
	scene.template_id = "gauntlet_corridor_m01_c02_b01"
	scene.room_label = "Gauntlet M-01 x C-02 x B-01 Hilbert Purple Mist"
	scene.lot_size = 24
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("100b14")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("3f3246")
	we.ambient_light_energy = 0.5
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("d4ccc0", 0.84)
	var ward_floor := Kit.finish("3a284d", 0.68, true)
	var corr_floor := Kit.finish("584538", 0.72, true)
	var exit_floor := Kit.finish("3d6e56", 0.76)
	var ceil_mat := Kit.finish("706972", 0.94)
	var opening := DOOR_W + 0.1

	# West Purple Mist Secret Room (0..4, 0.5..5.5), Main Corridor (4..14, 0..6), East Exit (14..17, 1.5..4.5)
	kit.floor_room("purple_secret_room", 0.0, 0.5, 4.0, 5.5, ward_floor, ceil_mat)
	kit.floor_room("main_corridor", 4.0, 0.0, 14.0, 6.0, corr_floor, ceil_mat)
	kit.floor_room("east_exit", 14.0, 1.5, 17.0, 4.5, exit_floor, ceil_mat)

	kit.wall("N_Ward", Vector2(0, 0.5), Vector2(4, 0.5), plaster)
	kit.wall("S_Ward", Vector2(0, 5.5), Vector2(4, 5.5), plaster)
	kit.wall("W_Ward", Vector2(0, 0.5), Vector2(0, 5.5), plaster)
	kit.wall("Mid_Ward", Vector2(4, 0), Vector2(4, 6), plaster, [[3.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Corr", Vector2(4, 0), Vector2(14, 0), plaster)
	kit.wall("S_Corr", Vector2(4, 6), Vector2(14, 6), plaster)
	kit.wall("E_Corr", Vector2(14, 0), Vector2(14, 6), plaster, [[3.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Exit", Vector2(14, 1.5), Vector2(17, 1.5), plaster)
	kit.wall("S_Exit", Vector2(14, 4.5), Vector2(17, 4.5), plaster)
	kit.wall("E_Exit", Vector2(17, 1.5), Vector2(17, 4.5), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("c684ff", 1.9, 8.0), "PurpleMistLight", Vector3(2.0, 2.7, 3.0))
	kit.put(shell, _omni("ffe2b5", 1.9, 13.0), "CorridorLight", Vector3(9.0, 2.7, 3.0))
	kit.put(shell, _omni("7affb2", 1.7, 7.0), "ExitLight", Vector3(15.5, 2.6, 3.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("HilbertMistCorridor", rooms)

	# High-contrast wall plaques
	_plaque(hall, "PlaqueTitle", Vector3(9.0, 2.35, 0.16), 0.0,
		"M-01 × C-02 × B-01 希尔伯特紫雾长廊\n1. 顺移门牌挤出1号密室(补通墙裙 / 触发清算)\n2. 吉位起手扶墙入紫雾取钥 → 3. 退回逆移平账通关", Color("f7d98c"))
	_plaque(hall, "PlaqueAuspicious", Vector3(5.3, 2.15, 0.16), 0.0,
		"C-02 吉位起手\n先顺移门牌补通缺口，再扶墙入紫雾", Color("7cf2b4"))
	_plaque(hall, "PlaqueBalance", Vector3(9.0, 2.15, 5.84), PI,
		"B-01 铜天平 · 红线 4\n顺移赤字=4 锁死主出口，归位即核销", Color("ff9e7d"))
	_plaque(hall, "PlaqueExit", Vector3(13.82, 2.35, 3.0), -PI * 0.5,
		"主出口\n需【紫雾禁区铜钥】+ B-01 零清算", Color("7affb2"))

	# 1) M-01 HilbertCorridor3D + 3 DoorplateSlot3D
	var corr := Corridor.new()
	corr.corridor_id = "mist_hall"
	corr.max_shift = 2
	corr.debt_per_shift = 4
	corr.secret_room_bounds = Vector3(3.6, 3.2, 5.0)
	corr.secret_room_offset = Vector3(-4.6, 1.6, -2.2)
	kit.put(hall, corr, "MistHallCorridor", Vector3(6.6, 0.0, 5.2))

	for i in range(3):
		var sl := Slot.new()
		sl.corridor_id = "mist_hall"
		sl.base_number = i + 1
		kit.put(hall, sl, "Doorplate_%d" % (i + 1), Vector3(6.2 + float(i) * 2.5, 0.0, 0.16))

	# 2) C-02 WainscotChain3D (gap bridged by M-01 hilbert_room1_open_mist_hall) + OminousWard3D
	var evict := Marker3D.new()
	kit.put(hall, evict, "WardEvictMarker", Vector3(5.4, 0.0, 1.2))

	var chain := Chain.new()
	chain.chain_id = "mist_rail"
	chain.start_is_auspicious = true
	chain.reach_radius = 1.25
	chain.coyote_seconds = 0.45
	chain.points = PackedVector3Array([
		Vector3(4.8, 0.0, 1.0),
		Vector3(4.8, 0.0, 2.6),
		Vector3(3.2, 0.0, 2.6),
		Vector3(1.6, 0.0, 2.6),
		Vector3(1.6, 0.0, 4.4),
	])
	chain.bridge_segment_index = 1
	chain.bridge_expression = "hilbert_room1_open_mist_hall"
	kit.put(hall, chain, "MistWainscotChain", Vector3.ZERO)

	var ward := Ward.new()
	ward.ward_id = "purple_ward"
	ward.required_chain_id = "mist_rail"
	ward.box_size = Vector3(3.6, 3.2, 4.8)
	ward.box_offset = Vector3(0.0, 1.6, 0.0)
	ward.penalty_grace = 0.6
	kit.put(hall, ward, "PurpleMistWard", Vector3(2.0, 0.0, 3.0))
	ward.evict_marker = ward.get_path_to(evict)

	# Ward Key Pedestal inside Purple Mist Ward
	var key_ped := kit.put(hall, Node3D.new(), "WardKeyPedestal", Vector3(1.6, 0.0, 4.4)) as Node3D
	kit.solid_box(key_ped, "PedestalBase", Vector3(0.55, 0.9, 0.55), Vector3(0.0, 0.45, 0.0), Kit.finish("48385c", 0.5))
	kit.mesh_box(key_ped, "KeyProp", Vector3(0.32, 0.14, 0.18), Vector3(0.0, 1.02, 0.0), Kit.flat("ffd45c", 1.4), false)
	kit.interactable(key_ped, "packb_ward_key_pedestal", "紫雾禁区铜钥", "Purple Ward Brass Key",
		"取走禁区钥匙", "Take Ward Key", "packb_take_ward_key", Vector3(0, 1.05, 0), "Interactable", Vector3(1.6, 2.2, 3.4))

	# 3) B-01 BrassBalanceScale3D + LiquidationBeacon3D
	var scale := Scale.new()
	scale.scale_id = "mist_scale"
	scale.debt_limit = 4
	scale.initial_debt = 0
	kit.put(hall, scale, "MistBalanceScale", Vector3(9.0, 0.0, 5.2))

	var beacon := Beacon.new()
	kit.put(hall, beacon, "MistLiquidationBeacon", Vector3(13.2, 2.5, 3.0))

	# Secret Room 1 Door (opens when M-01 shifted)
	var r1_door := FactSw.new()
	r1_door.swap_unseen = false
	r1_door.expression = "hilbert_room1_open_mist_hall"
	r1_door.variant_names = PackedStringArray(["Wall", "OpenDoor"])
	r1_door.index = 0
	kit.put(hall, r1_door, "SecretRoom1Door", Vector3(3.85, 0.0, 3.0))
	var d_wall := kit.put(r1_door, Node3D.new(), "Wall") as Node3D
	kit.solid_box(d_wall, "SolidWall", Vector3(0.24, 2.15, 1.35), Vector3(0.0, 1.075, 0.0), Kit.finish("5c4a3e", 0.65))
	var d_open := kit.put(r1_door, Node3D.new(), "OpenDoor") as Node3D
	kit.solid_box(d_open, "OpenSill", Vector3(0.24, 0.16, 1.35), Vector3(0.0, 0.08, 0.0), Kit.flat("c484ff", 0.6))

	# Main Exit Gate (locks while B-01 balance_liquidation is true)
	var exit_gate := FactSw.new()
	exit_gate.swap_unseen = false
	exit_gate.expression = "not balance_liquidation"
	exit_gate.variant_names = PackedStringArray(["Locked", "Unlocked"])
	exit_gate.index = 1
	kit.put(hall, exit_gate, "MainExitGate", Vector3(13.75, 0.0, 3.0))
	var eg_lock := kit.put(exit_gate, Node3D.new(), "Locked") as Node3D
	kit.solid_box(eg_lock, "SealedExit", Vector3(0.24, 2.15, 1.35), Vector3(0.0, 1.075, 0.0), Kit.flat("a83232", 0.45))
	var eg_open := kit.put(exit_gate, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(eg_open, "OpenExit", Vector3(0.24, 0.16, 1.35), Vector3(0.0, 0.08, 0.0), Kit.flat("48c882", 0.65))

	var exit_post := kit.put(hall, Node3D.new(), "MainExitTrigger", Vector3(14.8, 0.0, 3.0)) as Node3D
	kit.solid_box(exit_post, "ExitPlinth", Vector3(0.48, 1.10, 0.48), Vector3(0.0, 0.55, 0.0), Kit.finish("2f5c46", 0.5))
	kit.mesh_box(exit_post, "ExitLamp", Vector3(0.26, 0.26, 0.26), Vector3(0.0, 1.26, 0.0), Kit.flat("7affb2", 1.5), false)
	kit.interactable(exit_post, "packb_m01_exit_door", "长廊主出口", "Corridor Main Exit",
		"开启主出口通关", "Unlock Main Exit", "packb_m01_exit", Vector3(0, 1.18, 0), "Interactable", Vector3(2.4, 3.0, 4.5))

	# Single-room 3-rule probe (max_rules = 3)
	kit.rule_probe(hall, "gauntlet_m01_c02_b01", Vector3(9.0, 0.0, 3.0), 3)

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(6.8, 0.0, 3.0))
	Kit.finalize_variants(scene)

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

func _plaque(parent: Node, node_name: String, pos: Vector3, yaw: float, text: String, col: Color) -> void:
	var p := kit.put(parent, Node3D.new(), node_name, pos, yaw) as Node3D
	kit.mesh_box(p, "Trim", Vector3(2.68, 0.86, 0.03), Vector3(0.0, 0.0, -0.012), Kit.flat("8c7042", 0.25), false)
	kit.mesh_box(p, "Board", Vector3(2.6, 0.78, 0.05), Vector3.ZERO, Kit.finish("241f2a", 0.55), false)
	var lbl := Label3D.new()
	lbl.font = UiStyle.make_font()
	lbl.text = text
	lbl.font_size = 34
	lbl.pixel_size = 0.0036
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
