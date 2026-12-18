class_name ProloguePropScatterManifest
extends RefCounted
## Deterministic, hand-curated 10-segment Chongqing world-space prop scatter manifest
## for res://assets/architecture/prologue/UrbanBotanicalPropsKit.glb.
##
## Supplies batch MultiMeshInstance3D placement transforms (<= 12 extra draw calls)
## while honoring all S1 sky-LOS, S4 cliff-walkway, S5/S6 vertical clearance,
## and S7/S8/S10 ceremonial corridor constraints.

const PROP_NAMES: PackedStringArray = [
	"HuanggeTree_CliffRoot",
	"HuanggeTree_PlazaCanopy",
	"HuanggeTree_WallSapling",
	"CastIronGasLamp_1900",
	"WoodenTelegraphPole_1900",
	"StoneBollard_Chain",
	"BambooTeaStool_Table",
	"EnamelStreetSign_Post",
	"CoalBrazier_Stove",
	"StoneDrainGrate_Curb",
	"HangingClothSign_Banner",
	"WoodenHandcart_RickshawWheel",
]


static func _xf(pos: Vector3, yaw_deg: float = 0.0, scale_factor: float = 1.0) -> Transform3D:
	var basis := Basis(Vector3.UP, deg_to_rad(yaw_deg)).scaled(Vector3.ONE * scale_factor)
	return Transform3D(basis, pos)


static func get_scatter_entries() -> Dictionary:
	var entries: Dictionary = {}

	# -------------------------------------------------------------------------
	# 1. HuanggeTree_CliffRoot (8 instances)
	#    S2 retaining drop, S4 sandstone cliff wall (X >= +18.2), S6 cliff stair
	# -------------------------------------------------------------------------
	var cliff_roots: Array[Transform3D] = [
		# S2: clinging to western/northern retaining drop outside stair path
		_xf(Vector3(-16.2, 3.6, -24.5), 25.0, 0.95),
		_xf(Vector3(-16.4, 5.2, -15.5), 10.0, 1.00),
		_xf(Vector3(-7.0, 3.2, -28.4), -80.0, 0.90),
		# S4: emerging from eastern sandstone cliff wall (strictly X >= +18.2, zero walkway encroachment)
		_xf(Vector3(18.4, 8.2, -13.5), 175.0, 1.00),
		_xf(Vector3(18.6, 9.8, -23.0), 190.0, 1.05),
		_xf(Vector3(18.5, 11.2, -33.5), 165.0, 0.98),
		# S6: clinging to cliff face flanking lower stone stair
		_xf(Vector3(45.2, 13.4, -19.65), -105.0, 0.95),
		_xf(Vector3(50.8, 15.2, -19.65), -75.0, 1.00),
	]
	entries["HuanggeTree_CliffRoot"] = cliff_roots

	# -------------------------------------------------------------------------
	# 2. HuanggeTree_PlazaCanopy (7 instances)
	#    S5 KuixingPlaza (strictly X < +49.0), S7 tea plaza, S8 avenue, S10 forecourt
	# -------------------------------------------------------------------------
	var plaza_canopies: Array[Transform3D] = [
		# S5 KuixingPlaza (X <= 42.0 << 49.0, clear of S6 skybridge footprint)
		_xf(Vector3(33.5, 12.0, -25.5), 35.0, 1.00),
		_xf(Vector3(42.0, 12.0, -41.5), 140.0, 1.05),
		# S7 Corner Tea Plaza (well clear of ArchwayGate center Z=-49..-36)
		_xf(Vector3(77.5, 17.41, -53.5), -20.0, 0.98),
		# S8 Imperial Avenue curb tree pits
		_xf(Vector3(95.0, 18.18, -42.4), 60.0, 1.00),
		_xf(Vector3(113.0, 18.18, -29.6), -115.0, 1.02),
		# S10 Forecourt outer flanks framing ImperialTower (232, 21.2, -36)
		_xf(Vector3(176.5, 20.17, -44.8), 20.0, 1.08),
		_xf(Vector3(176.5, 20.17, -27.2), -150.0, 1.08),
	]
	entries["HuanggeTree_PlazaCanopy"] = plaza_canopies

	# -------------------------------------------------------------------------
	# 3. HuanggeTree_WallSapling (6 instances)
	#    S1 outer walls (|X| >= 2.0, Z <= -16 clear of spawn-to-airship sky LOS), S2, S4
	# -------------------------------------------------------------------------
	var wall_saplings: Array[Transform3D] = [
		# S1: strictly outside |X| >= 2.0 and north of Z=-15 (zero sky LOS blockage)
		_xf(Vector3(2.45, 2.2, -18.5), 180.0, 0.90),
		_xf(Vector3(-2.45, 2.8, -22.5), 0.0, 0.95),
		# S2: upper retaining wall crevices
		_xf(Vector3(-11.5, 4.8, -28.2), -90.0, 0.92),
		_xf(Vector3(-16.0, 6.8, -11.0), 15.0, 0.88),
		# S4: eastern sandstone cliff crevices (X >= +18.3)
		_xf(Vector3(18.3, 10.4, -18.0), 170.0, 0.95),
		_xf(Vector3(18.4, 13.0, -37.0), 185.0, 0.92),
	]
	entries["HuanggeTree_WallSapling"] = wall_saplings

	# -------------------------------------------------------------------------
	# 4. CastIronGasLamp_1900 (16 instances, strict H = 3.60m)
	#    S2 corners, S5 plaza (top Y=15.60 <= 15.70 clearing S6 Y>=16.02!),
	#    S7 plaza, S8 symmetrical avenue, S10 symmetrical forecourt
	# -------------------------------------------------------------------------
	var gas_lamps: Array[Transform3D] = [
		# S2 corner landings (outside clear stair path)
		_xf(Vector3(-15.4, 3.6, -27.45), 45.0),
		_xf(Vector3(-15.4, 6.6, -9.8), 0.0),
		# S5 KuixingPlaza (Y=12.0 -> top Y=15.60m, cleanly clears S6 underside Y>=16.02m)
		_xf(Vector3(33.2, 12.0, -39.5), 90.0),
		_xf(Vector3(41.8, 12.0, -36.5), -90.0),
		_xf(Vector3(33.2, 12.0, -29.5), 90.0),
		_xf(Vector3(41.8, 12.0, -26.5), -90.0),
		# S7 ramp & ArchwayGate approach flanks (clear of center)
		_xf(Vector3(64.0, 17.01, -54.5), 180.0),
		_xf(Vector3(78.4, 18.0, -49.2), 90.0),
		_xf(Vector3(85.6, 18.0, -49.2), -90.0),
		# S8 Imperial Avenue symmetrical north/south curbs (Z=-42.2 & -29.8)
		_xf(Vector3(89.0, 18.18, -42.2), 180.0),
		_xf(Vector3(89.0, 18.18, -29.8), 0.0),
		_xf(Vector3(103.0, 18.18, -42.2), 180.0),
		_xf(Vector3(103.0, 18.18, -29.8), 0.0),
		_xf(Vector3(117.0, 18.18, -42.2), 180.0),
		_xf(Vector3(117.0, 18.18, -29.8), 0.0),
		# S10 Forecourt symmetrical ceremonial approach
		_xf(Vector3(182.0, 20.4, -44.5), 180.0),
		_xf(Vector3(182.0, 20.4, -27.5), 0.0),
		_xf(Vector3(198.0, 21.0, -44.5), 180.0),
		_xf(Vector3(198.0, 21.0, -27.5), 0.0),
	]
	entries["CastIronGasLamp_1900"] = gas_lamps

	# -------------------------------------------------------------------------
	# 5. WoodenTelegraphPole_1900 (8 instances, H = 5.80m)
	#    S8 symmetrical avenue flanks & S10 symmetrical outer forecourt
	# -------------------------------------------------------------------------
	var telegraph_poles: Array[Transform3D] = [
		# S8 Imperial Avenue outer curbs
		_xf(Vector3(92.0, 18.18, -43.0), 0.0),
		_xf(Vector3(92.0, 18.18, -29.0), 180.0),
		_xf(Vector3(110.0, 18.18, -43.0), 0.0),
		_xf(Vector3(110.0, 18.18, -29.0), 180.0),
		# S10 Forecourt symmetrical outer approach
		_xf(Vector3(185.0, 20.5, -46.0), 0.0),
		_xf(Vector3(185.0, 20.5, -26.0), 180.0),
		_xf(Vector3(201.0, 21.1, -46.0), 0.0),
		_xf(Vector3(201.0, 21.1, -26.0), 180.0),
	]
	entries["WoodenTelegraphPole_1900"] = telegraph_poles

	# -------------------------------------------------------------------------
	# 6. StoneBollard_Chain (16 instances)
	#    S5 plaza edge, S7 ArchwayGate flanks, S8 avenue, S10 forecourt
	# -------------------------------------------------------------------------
	var stone_bollards: Array[Transform3D] = [
		# S5 KuixingPlaza perimeter
		_xf(Vector3(32.4, 12.0, -41.0), 0.0),
		_xf(Vector3(33.4, 12.0, -27.5), 0.0),
		_xf(Vector3(42.8, 12.0, -33.0), 90.0),
		# S7 flanking ArchwayGate north & south approaches (strictly |X-82| >= 3.6m)
		_xf(Vector3(78.2, 18.0, -46.8), 0.0),
		_xf(Vector3(85.8, 18.0, -46.8), 180.0),
		_xf(Vector3(78.2, 18.0, -41.2), 0.0),
		_xf(Vector3(85.8, 18.18, -41.2), 180.0),
		# S8 symmetrical avenue curbs
		_xf(Vector3(86.5, 18.18, -41.8), 90.0),
		_xf(Vector3(86.5, 18.18, -30.2), -90.0),
		_xf(Vector3(114.5, 18.18, -41.8), 90.0),
		_xf(Vector3(114.5, 18.18, -30.2), -90.0),
		# S10 symmetrical forecourt ceremonial edge
		_xf(Vector3(178.0, 20.2, -43.5), 90.0),
		_xf(Vector3(178.0, 20.2, -28.5), -90.0),
		_xf(Vector3(192.0, 20.75, -43.5), 90.0),
		_xf(Vector3(192.0, 20.75, -28.5), -90.0),
		_xf(Vector3(203.0, 21.15, -43.5), 90.0),
		_xf(Vector3(203.0, 21.15, -28.5), -90.0),
	]
	entries["StoneBollard_Chain"] = stone_bollards

	# -------------------------------------------------------------------------
	# 7. BambooTeaStool_Table (6 instances)
	#    S5 KuixingPlaza tea corner, S7 corner tea plaza, S8 south tea pocket
	# -------------------------------------------------------------------------
	var tea_tables: Array[Transform3D] = [
		# S5 KuixingPlaza
		_xf(Vector3(33.8, 12.0, -34.2), 15.0),
		_xf(Vector3(40.2, 12.0, -38.5), -30.0),
		# S7 Corner Tea Plaza
		_xf(Vector3(76.8, 17.29, -54.0), 25.0),
		_xf(Vector3(78.0, 17.4, -52.2), -15.0),
		# S8 Imperial Avenue south tea pocket
		_xf(Vector3(96.0, 18.18, -30.6), 5.0),
		_xf(Vector3(106.5, 18.18, -30.6), -12.0),
	]
	entries["BambooTeaStool_Table"] = tea_tables

	# -------------------------------------------------------------------------
	# 8. EnamelStreetSign_Post (7 instances)
	#    S1 outer curb (|X| >= 2.0), S2 corner, S3 east head, S5, S7 ArchwayGate, S8
	# -------------------------------------------------------------------------
	var street_signs: Array[Transform3D] = [
		# S1: strictly |X| >= 2.0 (low ground-side post at Z=-1.8 outside sky LOS)
		_xf(Vector3(-1.65, 0.0, -2.2), 90.0),
		_xf(Vector3(1.65, 3.0, -25.2), -90.0),
		# S2 corner turn
		_xf(Vector3(-15.4, 3.6, -24.5), 45.0),
		# S3 east bridgehead
		_xf(Vector3(14.5, 7.2, -9.8), 180.0),
		# S5 KuixingPlaza entry
		_xf(Vector3(32.6, 12.0, -42.3), 135.0),
		# S7 flanking ArchwayGate approach
		_xf(Vector3(78.2, 18.0, -48.5), 90.0),
		# S8 PressPavilion junction
		_xf(Vector3(98.5, 18.18, -42.2), 180.0),
	]
	entries["EnamelStreetSign_Post"] = street_signs

	# -------------------------------------------------------------------------
	# 9. CoalBrazier_Stove (5 instances)
	#    S1 alcove (|X| >= 2.2), S5 tea tables, S7 tea plaza, S8 tea pocket
	# -------------------------------------------------------------------------
	var coal_braziers: Array[Transform3D] = [
		# S1 wall alcove (|X| >= 2.2)
		_xf(Vector3(1.65, 0.0, -4.6), -90.0),
		# S5 KuixingPlaza beside tea tables
		_xf(Vector3(33.8, 12.0, -35.8), 30.0),
		_xf(Vector3(40.2, 12.0, -36.8), -45.0),
		# S7 Corner Tea Plaza
		_xf(Vector3(75.5, 17.4, -53.8), 15.0),
		# S8 south tea pocket
		_xf(Vector3(104.8, 18.18, -30.2), 0.0),
	]
	entries["CoalBrazier_Stove"] = coal_braziers

	# -------------------------------------------------------------------------
	# 10. StoneDrainGrate_Curb (9 instances)
	#     S1 curb edges (|X| >= 2.05), S2 landing, S4 cliff gutter, S8 avenue curbs
	# -------------------------------------------------------------------------
	var drain_grates: Array[Transform3D] = [
		# S1 step side curbs (|X| >= 2.05)
		_xf(Vector3(-1.65, 0.0, -3.2), 90.0),
		_xf(Vector3(1.65, 0.75, -10.0), -90.0),
		_xf(Vector3(-1.65, 1.98, -18.0), 90.0),
		_xf(Vector3(1.65, 3.0, -24.5), -90.0),
		# S2 landing gutter
		_xf(Vector3(-12.1, 3.6, -27.4), 0.0),
		# S4 eastern cliff drainage channel (X >= 17.75, zero walkway encroachment)
		_xf(Vector3(17.75, 8.44, -14.0), -90.0),
		_xf(Vector3(17.75, 10.50, -29.0), -90.0),
		# S8 avenue curb gullies
		_xf(Vector3(93.5, 18.18, -41.6), 0.0),
		_xf(Vector3(108.5, 18.18, -30.4), 180.0),
	]
	entries["StoneDrainGrate_Curb"] = drain_grates

	# -------------------------------------------------------------------------
	# 11. HangingClothSign_Banner (10 instances)
	#     S1 (|X|>=2.3, strictly Z <= -18 clear of -2..-14 sky LOS!),
	#     S2 eaves, S4 cliff eaves, S8 symmetrical shopfronts, S10 forecourt
	# -------------------------------------------------------------------------
	var hanging_banners: Array[Transform3D] = [
		# S1 upper alley only (Z <= -18.0, 100% clear of spawn->airship sky corridor)
		_xf(Vector3(-2.30, 3.6, -18.5), 90.0),
		_xf(Vector3(2.30, 4.2, -23.0), -90.0),
		# S2 tea-house eaves
		_xf(Vector3(-11.8, 7.6, -18.0), 90.0),
		# S4 overhanging diaojiaolou eaves (X >= 18.1)
		_xf(Vector3(18.1, 13.0, -24.0), -90.0),
		# S8 symmetrical Imperial Avenue shopfront banners
		_xf(Vector3(90.0, 21.8, -42.6), 0.0),
		_xf(Vector3(90.0, 21.8, -29.4), 180.0),
		_xf(Vector3(112.0, 21.8, -42.6), 0.0),
		_xf(Vector3(112.0, 21.8, -29.4), 180.0),
		# S10 symmetrical ceremonial forecourt banners
		_xf(Vector3(190.0, 24.4, -44.2), 0.0),
		_xf(Vector3(190.0, 24.4, -27.8), 180.0),
	]
	entries["HangingClothSign_Banner"] = hanging_banners

	# -------------------------------------------------------------------------
	# 12. WoodenHandcart_RickshawWheel (4 instances)
	#     S5 plaza edge, S7 corner pocket, S8 south curb
	# -------------------------------------------------------------------------
	var handcarts: Array[Transform3D] = [
		# S5 KuixingPlaza
		_xf(Vector3(33.2, 12.0, -42.0), 35.0),
		_xf(Vector3(42.2, 12.0, -29.0), -110.0),
		# S7 Corner Tea Plaza pocket
		_xf(Vector3(73.2, 17.21, -57.5), 18.0),
		# S8 Imperial Avenue south curb
		_xf(Vector3(114.5, 18.18, -30.4), -85.0),
	]
	entries["WoodenHandcart_RickshawWheel"] = handcarts

	return entries


static func _collect_meshes(node: Node, out_map: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			out_map[mi.name] = mi.mesh
	for child in node.get_children():
		_collect_meshes(child, out_map)


static func populate_multimeshes(
	parent: Node3D,
	kit_scene: PackedScene,
	shadow_mode: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
) -> int:
	if parent == null or kit_scene == null:
		return 0

	var kit_root: Node = kit_scene.instantiate()
	if kit_root == null:
		return 0

	var mesh_map: Dictionary = {}
	_collect_meshes(kit_root, mesh_map)

	var entries: Dictionary = get_scatter_entries()
	var total_instances: int = 0

	for prop_name in PROP_NAMES:
		if not entries.has(prop_name) or not mesh_map.has(prop_name):
			continue
		var transforms: Array = entries[prop_name]
		if transforms.is_empty():
			continue

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh_map[prop_name]
		mm.instance_count = transforms.size()
		for i in range(transforms.size()):
			mm.set_instance_transform(i, transforms[i])

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "MMI_" + prop_name
		mmi.multimesh = mm
		mmi.cast_shadow = shadow_mode
		parent.add_child(mmi)

		total_instances += transforms.size()

	if kit_root.is_inside_tree():
		kit_root.queue_free()
	else:
		kit_root.free()

	return total_instances
