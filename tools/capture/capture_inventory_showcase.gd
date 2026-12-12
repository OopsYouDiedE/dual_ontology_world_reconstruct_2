extends SceneTree
## Captures three real-renderer screenshots of the redesigned wordless radial + menu inventory HUD:
##   1. 01_hud_no_strap_50pct.png: Normal gameplay HUD (50% opacity, bottom-left, NO strap -> 0 quick slots)
##   2. 02_hud_with_strap_50pct.png: Normal gameplay HUD (50% opacity, bottom-left, WITH strap -> 3 quick slots on back arc)
##   3. 03_menu_open_crate_and_equipment.png: Inventory menu OPEN with crate + pocket + strap + backpack

const LEVEL_SCENE := "res://levels/sandbox/test_controller_showcase/test_controller_showcase.tscn"
const WorldCont := preload("res://framework/inventory/WorldContainer.gd")
const InvContainer := preload("res://framework/inventory/InventoryContainer.gd")
const SlotInv := preload("res://framework/inventory/SlotInventory.gd")
const OUT_DIR := "res://.runtime/inventory_showcase/"

var _scene_root: Node3D = null
var _level: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _save_shot(filename: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	if img == null:
		push_error("No rendered frame for %s" % filename)
		return
	var out_abs := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(out_abs)
	var full_path := out_abs.path_join(filename)
	img.save_png(full_path)
	print("SAVED_SHOT %s %dx%d" % [full_path, img.get_width(), img.get_height()])


func _run() -> void:
	var packed := load(LEVEL_SCENE) as PackedScene
	if packed == null:
		push_error("Failed to load scene: " + LEVEL_SCENE)
		quit(1)
		return

	_scene_root = packed.instantiate() as Node3D
	root.add_child(_scene_root)
	current_scene = _scene_root
	_level = _scene_root.get_node_or_null("Level")

	await _wait(1.0)
	if _level != null and _level.has_method("reset_testbed"):
		_level.call("reset_testbed")
	await _wait(0.8)

	# Ensure main light is on for a clear, bright bedroom showcase
	if _level != null and _level.has_method("_set_main_light"):
		_level.call("_set_main_light", true, false)
	await _wait(0.3)

	var inv: Node = _level.get("_inventory") if _level != null else null
	var hud: CanvasLayer = _level.get("_inventory_hud") if _level != null else null
	if hud != null:
		hud.visible = true
		if hud.has_method("set_menu_open"):
			hud.call("set_menu_open", false)

	# --- SHOT 1: Normal gameplay HUD, 50% opacity, NO strap (only Right 2x at -X & Left 1.5x at -Y) ---
	if inv != null and inv.has_method("clear_all"):
		inv.call("clear_all")
		inv.call("add_item_to_container", SlotInv.SLOT_POCKET, {"id": "chess_knight", "name": "黑马棋子", "grid_size": Vector2i(1, 1)})
		inv.call("add_item_to_container", SlotInv.SLOT_POCKET, {"id": "newspaper", "name": "旧报纸", "grid_size": Vector2i(1, 1)})
		inv.call("add_item_to_container", SlotInv.SLOT_RIGHT_HAND, {"id": "oil_lantern", "name": "煤油提灯", "grid_size": Vector2i(2, 3)})
		inv.call("add_item_to_container", SlotInv.SLOT_LEFT_HAND, {"id": "brass_key", "name": "黄铜钥匙", "grid_size": Vector2i(1, 1)})

	await _wait(0.35)
	await _save_shot("01_hud_no_strap_50pct.png")

	# --- SHOT 2: Normal gameplay HUD, 50% opacity, WITH strap (3 small 1x quick-select boxes on back arc) ---
	if inv != null:
		inv.call("equip_container", SlotInv.CONTAINER_STRAP, {"id": "belt_pouch", "name": "侦探挂带", "container_model": "belt_pouch"})
		inv.call("add_item_to_container", SlotInv.CONTAINER_STRAP, {"id": "crowbar", "name": "短撬棍", "grid_size": Vector2i(1, 3)})
		inv.call("add_item_to_container", SlotInv.CONTAINER_STRAP, {"id": "torch", "name": "手电筒", "grid_size": Vector2i(1, 2)})
		inv.call("equip_container", SlotInv.CONTAINER_BAG, {"id": "detective_bag", "name": "皮革公文包", "container_model": "detective_bag"})
		inv.call("add_item_to_container", SlotInv.CONTAINER_BAG, {"id": "toolbox", "name": "工具箱", "grid_size": Vector2i(2, 2)})
		inv.call("add_item_to_container", SlotInv.CONTAINER_BAG, {"id": "flask", "name": "银酒壶", "grid_size": Vector2i(1, 2)})
	if hud != null and hud.has_method("set_menu_open"):
		hud.call("set_menu_open", false)

	await _wait(0.35)
	await _save_shot("02_hud_with_strap_50pct.png")

	# --- SHOT 3: Inventory Menu OPEN with Testbed Crate + Equipment ---
	var player: Node3D = _level.get("player") as Node3D if _level != null else null
	var crate_prop := _build_test_crate_prop()
	_scene_root.add_child(crate_prop)
	if player != null:
		var fwd := -player.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length_squared() < 0.001:
			fwd = Vector3(0.0, 0.0, -1.0)
		fwd = fwd.normalized()
		var right := fwd.cross(Vector3.UP).normalized()
		crate_prop.global_position = player.global_position + fwd * 1.45 + right * 0.72
		crate_prop.look_at(Vector3(player.global_position.x, crate_prop.global_position.y, player.global_position.z), Vector3.UP)

	var world_crate := WorldCont.new()
	world_crate.configure(&"test_supply_crate", InvContainer.KIND_CRATE, "crate_medium", "测试储物木箱")
	crate_prop.add_child(world_crate)
	world_crate.add_item({"id": "ledger", "name": "学院账本", "grid_size": Vector2i(2, 2)})
	world_crate.add_item({"id": "prybar", "name": "长铁撬", "grid_size": Vector2i(1, 3)})
	world_crate.add_item({"id": "oil_can", "name": "机油壶", "grid_size": Vector2i(2, 1)})
	world_crate.add_item({"id": "medkit", "name": "急救包", "grid_size": Vector2i(2, 2)})
	world_crate.add_item({"id": "fuse", "name": "保险丝", "grid_size": Vector2i(1, 1)})

	if inv != null:
		inv.call("equip_container", SlotInv.CONTAINER_BAG, {"id": "canvas_backpack", "name": "帆布双肩包", "container_model": "canvas_backpack"})
		world_crate.open_for_inventory(inv)

	await _wait(0.45)
	await _save_shot("03_menu_open_crate_and_equipment.png")

	quit(0)


func _build_test_crate_prop() -> Node3D:
	var root_prop := Node3D.new()
	root_prop.name = "TestSupplyCrate"

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.42, 0.28, 0.16)
	wood_mat.roughness = 0.78

	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.18, 0.19, 0.22)
	iron_mat.metallic = 0.55
	iron_mat.roughness = 0.45

	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.76, 0.56, 0.58)
	body.mesh = box
	body.material_override = wood_mat
	body.position = Vector3(0.0, 0.28, 0.0)
	root_prop.add_child(body)

	var lid := MeshInstance3D.new()
	var lid_box := BoxMesh.new()
	lid_box.size = Vector3(0.78, 0.07, 0.58)
	lid.mesh = lid_box
	lid.material_override = wood_mat
	lid.position = Vector3(0.0, 0.76, -0.34)
	lid.rotation_degrees = Vector3(-68.0, 0.0, 0.0)
	root_prop.add_child(lid)

	for sx in [-0.36, 0.36]:
		var strap := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(0.06, 0.58, 0.60)
		strap.mesh = sbox
		strap.material_override = iron_mat
		strap.position = Vector3(sx, 0.29, 0.0)
		root_prop.add_child(strap)

	return root_prop
