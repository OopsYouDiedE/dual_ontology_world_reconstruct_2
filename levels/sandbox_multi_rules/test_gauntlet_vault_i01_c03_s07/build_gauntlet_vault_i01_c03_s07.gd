extends SceneTree
## Builds levels/sandbox_multi_rules/test_gauntlet_vault_i01_c03_s07/test_gauntlet_vault_i01_c03_s07.tscn — I-01 × C-03 × S-07 gauntlet.
##   godot --headless --path . -s res://levels/sandbox_multi_rules/test_gauntlet_vault_i01_c03_s07/build_gauntlet_vault_i01_c03_s07.gd

const OUT := "res://levels/sandbox_multi_rules/test_gauntlet_vault_i01_c03_s07/test_gauntlet_vault_i01_c03_s07.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_multi_rules/test_gauntlet_vault_i01_c03_s07/GauntletVaultI01C03S07Level.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Port := preload("res://world/topology/PortalPort3D.gd")
const GuestLedger := preload("res://world/cognition/GuestLedger3D.gd")
const NotaryDesk := preload("res://world/cognition/NotaryReissueDesk3D.gd")
const LiteralPlaque := preload("res://world/transaction/LiteralPlaque3D.gd")
const BndNode := preload("res://world/topology/BoundaryNode3D.gd")
const Busbar := preload("res://world/topology/BoundaryBusbar3D.gd")
const BulkLock := preload("res://world/topology/BulkLock3D.gd")

const DOOR_W := 1.4
const DOOR_H := 2.3

var scene: Node3D
var kit: Kit

func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()

func build() -> void:
	scene = Structure.new()
	scene.name = "GauntletVaultI01C03S07"
	scene.template_id = "gauntlet_vault_i01_c03_s07"
	scene.room_label = "Gauntlet I-01 x C-03 x S-07 Deregistered Notary Vault"
	scene.lot_size = 24
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0c1014")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("323f4a")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("d0cabd", 0.85)
	var foyer_floor := Kit.finish("5c4a3c", 0.72, true)
	var vault_floor := Kit.finish("3e4a4c", 0.76)
	var exit_floor := Kit.finish("4a6e52", 0.80)
	var ceil_mat := Kit.finish("7b7d7a", 0.95)
	var opening := DOOR_W + 0.1

	# South Foyer (0..10, 8..13) + Central Vault Hall (0..10, 0..8) + North Vestibule (0..10, -4..0) + North Exit (3.5..6.5, -7..-4)
	kit.floor_room("foyer", 0.0, 8.0, 10.0, 13.0, foyer_floor, ceil_mat)
	kit.floor_room("vault_hall", 0.0, 0.0, 10.0, 8.0, vault_floor, ceil_mat)
	kit.floor_room("vestibule", 0.0, -4.0, 10.0, 0.0, foyer_floor, ceil_mat)
	kit.floor_room("north_exit", 3.5, -7.0, 6.5, -4.0, exit_floor, ceil_mat)

	kit.wall("S_Foyer", Vector2(0, 13), Vector2(10, 13), plaster)
	kit.wall("W_All", Vector2(0, -4), Vector2(0, 13), plaster)
	kit.wall("E_All", Vector2(10, -4), Vector2(10, 13), plaster)
	kit.wall("N_Vestibule", Vector2(0, -4), Vector2(10, -4), plaster, [[5.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("W_Exit", Vector2(3.5, -7), Vector2(3.5, -4), plaster)
	kit.wall("E_Exit", Vector2(6.5, -7), Vector2(6.5, -4), plaster)
	kit.wall("N_Exit", Vector2(3.5, -7), Vector2(6.5, -7), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe6c4", 1.7, 11.0), "FoyerLight", Vector3(5.0, 2.8, 10.5))
	kit.put(shell, _omni("b8e8e0", 1.8, 12.0), "VaultLight", Vector3(5.0, 2.8, 4.0))
	kit.put(shell, _omni("ffe6c4", 1.6, 10.0), "VestibuleLight", Vector3(5.0, 2.8, -2.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(5.0, 2.6, -5.5))

	var rooms := kit.group("Rooms")
	var foyer := kit.group("Foyer", rooms)
	var vault := kit.group("VaultHall", rooms)
	var vest := kit.group("Vestibule", rooms)

	# ── Rule 1 (I-01): South Foyer GuestLedger3D on floor facing South (yaw=0.0) toward player ──
	var ledger := GuestLedger.new()
	ledger.ledger_id = "vault_register"
	kit.put(foyer, ledger, "VaultGuestLedger", Vector3(2.8, 0.0, 9.8), 0.0)
	kit.enamel_sign(foyer, "LedgerSign", "GUEST LEDGER · SIGN DECEASED NAME TO DEREGISTER", Vector3(0.14, 2.3, 10.5), PI * 0.5, Vector2(3.4, 0.24), "1d2d4a", "d4e4ff")

	var eject_m := kit.put(foyer, Marker3D.new(), "PlaqueEjectMarker", Vector3(5.0, 0.0, 10.6)) as Marker3D

	# Reset Bell in SE Foyer
	kit.solid_box(foyer, "ResetStand", Vector3(0.45, 0.78, 0.45), Vector3(8.4, 0.39, 11.6), Kit.finish("5c422c", 0.7))
	var reset_bell := kit.mesh_box(foyer, "ResetBell", Vector3(0.12, 0.10, 0.12), Vector3(8.4, 0.83, 11.6), Kit.flat("6ec4e8", 1.1)) as Node3D
	kit.interactable(reset_bell, "reset_bell", "复位铃", "Reset bell", "复位三规则试炼", "Reset gauntlet", "g3_reset", Vector3(0.0, 0.10, 0.0))

	# ── Rule 2 (C-03): Central Vault Hall NO_LIVING_ENTRY LiteralPlaque3D ──
	var plaque := LiteralPlaque.new()
	plaque.plaque_id = "vault_plaque"
	plaque.clause_type = LiteralPlaque.ClauseType.NO_LIVING_ENTRY
	plaque.zone_size = Vector3(9.4, 3.2, 7.2)
	plaque.zone_offset = Vector3(0.0, 1.6, 0.0)
	plaque.grace_seconds = 0.35
	plaque.plaque_text_zh = "严禁活人入内"
	plaque.plaque_text_en = "NO LIVING ENTRY BEYOND THIS LINE"
	kit.put(vault, plaque, "NotaryIronPlaque", Vector3(5.0, 0.0, 4.0))
	plaque.eject_marker = plaque.get_path_to(eject_m)
	kit.enamel_sign(vault, "PlaqueWallSign", "NOTARY CLAUSE · NO LIVING ENTRY (GHOSTS PERMITTED)", Vector3(5.0, 2.65, 7.85), PI, Vector2(3.55, 0.26), "4a2e14", "ffe49a")

	# ── Rule 3 (S-07): BulkLock3D Vault + 2 Copper Busbars & Boundary Nodes ──
	var bulk := BulkLock.new()
	bulk.room_id = "vault_hall"
	bulk.solve_mode = BulkLock.SolveMode.ALL_ZERO
	bulk.variant_names = PackedStringArray(["Locked", "Unlocked"])
	bulk.index = 0
	kit.put(vault, bulk, "VaultBulkLock", Vector3(5.0, 0.0, 4.0))
	var b_lock := kit.put(bulk, Node3D.new(), "Locked") as Node3D
	kit.solid_box(b_lock, "SealedIronSafe", Vector3(1.1, 0.95, 1.1), Vector3(0.0, 0.475, 0.0), Kit.finish("4a403a", 0.5))
	kit.mesh_box(b_lock, "LockBand", Vector3(1.14, 0.14, 1.14), Vector3(0.0, 0.48, 0.0), Kit.flat("f0a836", 1.2), false)
	var b_open := kit.put(bulk, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(b_open, "OpenSafe", Vector3(1.1, 0.50, 1.1), Vector3(0.0, 0.25, 0.0), Kit.finish("3a6e5c", 0.6))
	var stamp := kit.mesh_box(b_open, "VaultSealStamp", Vector3(0.30, 0.22, 0.30), Vector3(0.0, 0.68, 0.0), Kit.flat("ffd24a", 1.8), false) as Node3D
	kit.interactable(stamp, "vault_seal_stamp", "公证铜印信", "Notary Seal Stamp", "取走印信", "Take seal stamp", "g3_take_stamp", Vector3(0.0, 0.28, 0.0))

	_add_bnd_and_bar(vault, "vault_hall", "west_bus", BndNode.BoundaryKind.SKIRTING_COPPER, PackedInt32Array([1, 0]), Vector3(0.35, 0.0, 5.8), Vector3(5.0, 0.0, 4.0))
	_add_bnd_and_bar(vault, "vault_hall", "east_bus", BndNode.BoundaryKind.FLOOR_DRAIN, PackedInt32Array([1, 0]), Vector3(9.65, 0.0, 5.8), Vector3(5.0, 0.0, 4.0))

	# ── North Vestibule: NotaryReissueDesk3D directly on floor + LivingExitGate ──
	var notary := NotaryDesk.new()
	notary.desk_id = "notary_desk"
	kit.put(vest, notary, "NotaryReissueDesk", Vector3(2.8, 0.0, -2.0), PI * 0.5)
	kit.enamel_sign(vest, "NotarySign", "NOTARY REISSUE · RESTORE LIVING STATUS TO EXIT", Vector3(0.14, 2.3, -2.0), PI * 0.5, Vector2(3.35, 0.24), "1d4a2c", "d4ffe0")

	var exit_gate := Port.new()
	exit_gate.port_id = "living_exit_gate"
	exit_gate.zone = "vestibule"
	exit_gate.leads_to = "north_exit"
	exit_gate.expression = "identity_living and boundary_solved_vault_hall"
	exit_gate.swap_unseen = false
	exit_gate.opening = Vector2(DOOR_W, DOOR_H)
	exit_gate.variant_names = PackedStringArray(["Shut", "Open"])
	exit_gate.index = 0
	kit.put(vest, exit_gate, "LivingExitGate", Vector3(5.0, 0.0, -4.0), 0.0)
	var e_shut := kit.put(exit_gate, Node3D.new(), "Shut") as Node3D
	kit.solid_box(e_shut, "IronLeaf", Vector3(DOOR_W, DOOR_H, 0.18), Vector3(0.0, DOOR_H * 0.5, 0.0), Kit.finish("5c3a3a", 0.55))
	kit.mesh_box(e_shut, "LockBar", Vector3(DOOR_W * 0.85, 0.12, 0.24), Vector3(0.0, 1.1, 0.0), Kit.flat("ef3b3b", 1.8), false)
	var e_open := kit.put(exit_gate, Node3D.new(), "Open") as Node3D
	kit.door_frame(e_open, DOOR_W, DOOR_H, 75.0)
	kit.enamel_sign(vest, "LivingExitSign", "LIVING-ONLY EXIT (REQUIRES REISSUE + VAULT UNSEALED)", Vector3(5.0, 2.75, -3.86), 0.0, Vector2(3.6, 0.24), "1d4a2c", "d4ffe0")

	# Rule probe (3 concurrent rules: I-01 + C-03 + S-07)
	var probe := kit.rule_probe(vault, "vault_hall", Vector3(5.0, 0.0, 6.2))
	probe.max_rules = 3

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(5.0, 0.0, 10.6))
	Kit.finalize_variants(scene)

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

func _add_bnd_and_bar(parent: Node3D, rk: String, nk: String, kind: int, states: PackedInt32Array, pos: Vector3, bulk_pos: Vector3) -> void:
	var bn := BndNode.new()
	bn.room_id = rk
	bn.node_id = nk
	bn.kind = kind
	bn.states = states
	bn.state_index = 0
	bn.interact_radius = 1.6
	kit.put(parent, bn, "Boundary_" + nk.to_pascal_case(), pos)

	var bar := Busbar.new()
	bar.room_id = rk
	bar.expression = "boundary_%s_%s != 0" % [rk, nk]
	bar.start_point = bulk_pos
	bar.end_point = pos
	kit.put(parent, bar, "Busbar_" + nk.to_pascal_case())

static func _omni(color: String, energy: float, reach: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.light_color = Color(color)
	o.light_energy = energy
	o.omni_range = reach
	o.omni_attenuation = 1.25
	o.shadow_enabled = false
	return o
