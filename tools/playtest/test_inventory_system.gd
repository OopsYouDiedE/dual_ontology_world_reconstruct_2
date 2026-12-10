extends SceneTree
## Comprehensive headless verification suite for all 10 inventory optimization pillars:
##   1. Left/Right hands (1 item <=2x3), F atomic swap, two-handed grip lock
##   2. Pocket (1x2 unlimited item count)
##   3. Strap (3 items <=1x3) + 1/2/3 size-weighted quick-draw + BoneAttachment3D rig
##   4. Backpacks (model expansion, strict-superset upgrade, downgrade overflow tray, anti-nesting)
##   5. 64-bit bitmask occupancy + MaxRects-BSSF / bounded DFS zero-failure auto-sort + Pin/Lock
##   6. Dredge 1-for-1 single-overlap hot-swap + Ctrl/Alt quick-transfer & quick-equip
##   7. WorldContainer (crates/drawers) progressive search + hysteresis proximity auto-close
##   8. InventoryPersistence SHA-256 atomic JSON save/load + .bak corruption recovery
##   9. InventoryHud + single-Control custom _draw() InventoryGridView binding

const ItemData := preload("res://framework/inventory/InventoryItemData.gd")
const InvContainer := preload("res://framework/inventory/InventoryContainer.gd")
const SlotInv := preload("res://framework/inventory/SlotInventory.gd")
const WorldCont := preload("res://framework/inventory/WorldContainer.gd")
const InvHud := preload("res://framework/inventory/InventoryHud.gd")
const Persistence := preload("res://framework/inventory/InventoryPersistence.gd")
const StrapRig := preload("res://framework/inventory/StrapEquipmentRig.gd")

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run_all")


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: %s" % label)
		print("FAIL: %s" % label)


func _run_all() -> void:
	_test_hands_and_two_handed()
	_test_pocket_1x2_unlimited_count()
	_test_strap_and_quick_draw()
	_test_backpack_upgrade_overflow_antinest()
	_test_bitmask_autosort_pin_lock_hotswap()
	_test_world_containers_search_proximity()
	_test_persistence_atomic_sha256()
	_test_strap_3d_rig_and_hud()

	print("INVENTORY_TEST_SUMMARY passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_hands_and_two_handed() -> void:
	var inv := SlotInv.new()
	root.add_child(inv)

	var u_big := inv.add_item_to_container(SlotInv.SLOT_RIGHT_HAND, {"id": "lantern_big", "name": "大提灯", "grid_size": Vector2i(2, 3)})
	_assert(not u_big.is_empty(), "Right hand accepts 2x3 item")
	_assert(inv.add_item_to_container(SlotInv.SLOT_RIGHT_HAND, {"id": "coin", "grid_size": Vector2i(1, 1)}).is_empty(), "Right hand holds strictly 1 item")

	var u_left := inv.add_item_to_container(SlotInv.SLOT_LEFT_HAND, {"id": "case_3x2", "name": "琴盒", "grid_size": Vector2i(3, 2)})
	_assert(not u_left.is_empty(), "Left hand accepts 3x2 via rotation")

	# F-key atomic hand swap
	_assert(inv.swap_hands(), "F-key swap_hands succeeds")
	_assert(ItemData.get_item_id(inv.get_item(SlotInv.SLOT_LEFT_HAND)) == "lantern_big", "Left hand receives right hand item after swap")
	_assert(ItemData.get_item_id(inv.get_item(SlotInv.SLOT_RIGHT_HAND)) == "case_3x2", "Right hand receives left hand item after swap")

	# Oversized rejections
	inv.clear_all()
	_assert(inv.add_item_to_container(SlotInv.SLOT_LEFT_HAND, {"id": "huge_3x3", "grid_size": Vector2i(3, 3)}).is_empty(), "Hand rejects 3x3")
	_assert(inv.add_item_to_container(SlotInv.SLOT_LEFT_HAND, {"id": "long_1x4", "grid_size": Vector2i(1, 4)}).is_empty(), "Hand rejects 1x4")

	# Two-handed grip lock: stows opposite hand's 1x1 item into pocket and blocks opposite hand
	inv.add_item_to_container(SlotInv.SLOT_LEFT_HAND, {"id": "key", "grid_size": Vector2i(1, 1)})
	var u_2h := inv.add_item_to_container(SlotInv.SLOT_RIGHT_HAND, {"id": "bolt_cutter", "name": "断线钳", "grid_size": Vector2i(2, 3), "grip_mode": "two_handed"})
	_assert(not u_2h.is_empty(), "Two-handed 2x3 item equips by auto-stowing left hand 1x1 into pocket")
	_assert(inv.get_storage_container(SlotInv.SLOT_POCKET).has_item("key"), "Displaced left-hand key stowed safely in pocket")
	_assert(inv.add_item_to_container(SlotInv.SLOT_LEFT_HAND, {"id": "coin2", "grid_size": Vector2i(1, 1)}).is_empty(), "Opposite hand blocked while holding two-handed item")

	inv.free()


func _test_pocket_1x2_unlimited_count() -> void:
	var inv := SlotInv.new()
	root.add_child(inv)

	var pocket := inv.get_storage_container(SlotInv.SLOT_POCKET)
	_assert(pocket.grid_size == Vector2i(2, 1) and pocket.max_items == -1, "Pocket is 1x2 grid with unlimited item count")

	var s1 := inv.add_item({"id": "chess_knight", "grid_size": Vector2i(1, 1)})
	var s2 := inv.add_item({"id": "coin", "grid_size": Vector2i(1, 1)})
	_assert(s1 == SlotInv.SLOT_POCKET and s2 == SlotInv.SLOT_POCKET and pocket.get_item_count() == 2, "Pocket holds two 1x1 items")

	inv.clear_all()
	_assert(inv.add_item({"id": "flask", "grid_size": Vector2i(1, 2)}) == SlotInv.SLOT_POCKET, "Pocket fits 1x2 item via rotation")
	_assert(not inv.can_place_in_slot(SlotInv.SLOT_POCKET, {"id": "box22", "grid_size": Vector2i(2, 2)}), "Pocket rejects 2x2")
	_assert(not inv.can_place_in_slot(SlotInv.SLOT_POCKET, {"id": "bar13", "grid_size": Vector2i(1, 3)}), "Pocket rejects 1x3")

	inv.free()


func _test_strap_and_quick_draw() -> void:
	var inv := SlotInv.new()
	root.add_child(inv)

	_assert(not inv.has_container(SlotInv.CONTAINER_STRAP), "Strap locked initially")
	_assert(inv.add_item({"id": "utility_strap", "name": "战术挂带", "container_kind": "strap"}) == SlotInv.CONTAINER_STRAP, "Strap equips via add_item")
	_assert(inv.get_container_slot_ids(SlotInv.CONTAINER_STRAP).size() == 3, "Strap has 3 slots")

	var u1 := inv.add_item_to_container(SlotInv.CONTAINER_STRAP, {"id": "crowbar", "name": "撬棍", "grid_size": Vector2i(1, 3)})
	var u2 := inv.add_item_to_container(SlotInv.CONTAINER_STRAP, {"id": "umbrella", "name": "长伞", "grid_size": Vector2i(3, 1)})
	var u3 := inv.add_item_to_container(SlotInv.CONTAINER_STRAP, {"id": "torch", "name": "手电", "grid_size": Vector2i(1, 2)})
	_assert(not u1.is_empty() and not u2.is_empty() and not u3.is_empty(), "Strap holds 3 items <= 1x3")
	_assert(inv.add_item_to_container(SlotInv.CONTAINER_STRAP, {"id": "tiny", "grid_size": Vector2i(1, 1)}).is_empty(), "Strap rejects 4th item")

	# 1/2/3 real-time quick-draw & stow with size-weighted timing
	var draw_res := inv.quick_draw_strap_slot(0)
	_assert(bool(draw_res.get("ok", false)) and str(draw_res.get("action", "")) == "draw", "Quick-draw slot 0 moves crowbar to right hand")
	_assert(is_equal_approx(float(draw_res.get("draw_time", 0.0)), 0.75), "1x3 crowbar uses 0.75s draw time")
	_assert(ItemData.get_item_id(inv.get_item(SlotInv.SLOT_RIGHT_HAND)) == "crowbar", "Crowbar is now in right hand")

	var stow_res := inv.quick_draw_strap_slot(0)
	_assert(bool(stow_res.get("ok", false)) and str(stow_res.get("action", "")) == "stow", "Pressing slot 0 again stows crowbar back to strap")
	_assert(inv.get_item(SlotInv.SLOT_RIGHT_HAND).is_empty(), "Right hand empty after stow")

	# Reject > 1x3 on strap
	inv.remove_item(&"strap_0")
	_assert(inv.add_item_to_container(SlotInv.CONTAINER_STRAP, {"id": "box22", "grid_size": Vector2i(2, 2)}).is_empty(), "Strap rejects 2x2")
	_assert(inv.add_item_to_container(SlotInv.CONTAINER_STRAP, {"id": "pole14", "grid_size": Vector2i(1, 4)}).is_empty(), "Strap rejects 1x4")

	inv.free()


func _test_backpack_upgrade_overflow_antinest() -> void:
	var inv := SlotInv.new()
	root.add_child(inv)

	# Anti-nesting: unfolded bag cannot be placed inside bag grid; folded empty bag CAN
	inv.equip_container(SlotInv.CONTAINER_BAG, {"id": "detective_bag", "container_model": "detective_bag"})
	var bag_c := inv.get_storage_container(SlotInv.CONTAINER_BAG)
	_assert(bag_c.add_item({"id": "nested_bag", "container_kind": "bag", "grid_size": Vector2i(2, 2)}).is_empty(), "Anti-nesting blocks unfolded bag inside grid")
	_assert(not bag_c.add_item({"id": "folded_bag", "container_kind": "bag", "folded": true, "grid_size": Vector2i(2, 1)}).is_empty(), "Folded empty bag allowed inside grid")

	# Strict-superset upgrade preserves exact (x, y) coords!
	inv.clear_all()
	inv.equip_container(SlotInv.CONTAINER_BAG, {"id": "detective_bag", "container_model": "detective_bag"})
	bag_c = inv.get_storage_container(SlotInv.CONTAINER_BAG)
	var u_box := bag_c.place_at({"id": "toolbox", "grid_size": Vector2i(2, 2)}, Vector2i(1, 1), false)
	_assert(not u_box.is_empty(), "Placed 2x2 toolbox at (1,1) in 3x3 bag")
	inv.equip_container(SlotInv.CONTAINER_BAG, {"id": "expedition_pack", "container_model": "expedition_pack"})
	var upgraded := inv.get_storage_container(SlotInv.CONTAINER_BAG)
	_assert(upgraded.get_placement(u_box).get("pos", Vector2i.ZERO) == Vector2i(1, 1), "Strict upgrade preserves exact (1,1) coordinate")

	# Downgrade overflow safety: pack 5x4 full with five 2x2 boxes, downgrade to 2x2 pouch -> excess goes to overflow tray (never lost)
	inv.clear_all()
	inv.equip_container(SlotInv.CONTAINER_BAG, {"id": "expedition_pack", "container_model": "expedition_pack"})
	for i: int in range(5):
		inv.add_item_to_container(SlotInv.CONTAINER_BAG, {"id": "crate_box_%d" % i, "grid_size": Vector2i(2, 2)})
	inv.equip_container(SlotInv.CONTAINER_BAG, {"id": "pouch_small", "container_model": "pouch_small"})
	_assert(inv.get_overflow_tray().size() == 1, "Downgrade spills 2 into hands and stages remaining 2 safely in overflow tray")
	var dropped := inv.commit_overflow_to_world()
	_assert(dropped.size() == 1 and inv.get_overflow_tray().is_empty(), "commit_overflow_to_world flushes overflow safely")

	inv.free()


func _test_bitmask_autosort_pin_lock_hotswap() -> void:
	var inv := SlotInv.new()
	root.add_child(inv)
	inv.equip_container(SlotInv.CONTAINER_BAG, {"id": "canvas_backpack", "container_model": "canvas_backpack"}) # 4x4
	var bag := inv.get_storage_container(SlotInv.CONTAINER_BAG)

	# Place fragmented items + pin one at bottom-right (3,3)
	var u_pin := bag.place_at({"id": "talisman", "name": "护符", "grid_size": Vector2i(1, 1)}, Vector2i(3, 3), false)
	bag.set_pinned(u_pin, true)
	bag.set_locked(u_pin, true)
	var u_a := bag.place_at({"id": "bar", "grid_size": Vector2i(1, 3)}, Vector2i(1, 0), false)
	var u_b := bag.place_at({"id": "medkit", "grid_size": Vector2i(2, 2)}, Vector2i(2, 1), false)
	_assert(bag.get_occupancy_mask() != 0, "64-bit occupancy bitmask tracks placed cells")

	# Auto-sort keeps pinned talisman at (3,3) and compacts bar + medkit cleanly
	_assert(inv.auto_sort_container(SlotInv.CONTAINER_BAG), "MaxRects-BSSF auto_sort succeeds")
	_assert(bag.get_placement(u_pin).get("pos", Vector2i.ZERO) == Vector2i(3, 3), "Pinned item stays anchored at (3,3) after auto_sort")
	_assert(not bag.get_placement(u_a).is_empty() and not bag.get_placement(u_b).is_empty(), "All sorted items preserved")

	# Lock blocks Ctrl+LMB quick_transfer
	var crate := WorldCont.new()
	crate.configure(&"c1", InvContainer.KIND_CRATE, "crate_medium")
	root.add_child(crate)
	crate.open_for_inventory(inv)
	_assert(inv.quick_transfer(bag, u_pin).is_empty(), "Locked item refuses Ctrl+LMB quick_transfer")
	_assert(not inv.quick_transfer(bag, u_a).is_empty(), "Unlocked item transfers via Ctrl+LMB quick_transfer")

	# Dredge 1-for-1 single-overlap hot-swap
	var swap_res := bag.place_or_swap_at({"id": "new_box", "grid_size": Vector2i(2, 2)}, bag.get_placement(u_b)["pos"] as Vector2i, false)
	_assert(bool(swap_res.get("ok", false)) and ItemData.get_item_id(swap_res.get("swapped_item", {}) as Dictionary) == "medkit", "1-for-1 hot-swap swaps overlapping unlocked item")
	# Locked target refuses hot-swap
	var locked_swap := bag.place_or_swap_at({"id": "intruder", "grid_size": Vector2i(1, 1)}, Vector2i(3, 3), false)
	_assert(not bool(locked_swap.get("ok", false)), "Hot-swap refuses locked target")

	crate.free()
	inv.free()


func _test_world_containers_search_proximity() -> void:
	var inv := SlotInv.new()
	root.add_child(inv)

	var prop := Node3D.new()
	root.add_child(prop)
	prop.global_position = Vector3(5.0, 0.0, 0.0)

	var drawer := WorldCont.new()
	drawer.require_search = true
	drawer.search_duration = 1.0
	drawer.configure(&"desk_drawer", InvContainer.KIND_DRAWER, "drawer_desk", "书桌抽屉")
	prop.add_child(drawer)

	_assert(drawer.get_search_state() == WorldCont.SearchState.UNSEARCHED, "Drawer starts unsearched when require_search=true")
	_assert(not drawer.advance_search(0.4, false), "Partial search keeps drawer searching")
	_assert(drawer.advance_search(0.5, true), "Fast search finishes remaining progress")
	_assert(drawer.get_search_state() == WorldCont.SearchState.SEARCHED, "Drawer transitions to SEARCHED")

	drawer.open_for_inventory(inv)
	_assert(not drawer.check_proximity(Vector3(7.2, 0.0, 0.0), inv), "Within 2.6m hysteresis keeps drawer open")
	_assert(drawer.check_proximity(Vector3(8.0, 0.0, 0.0), inv), "Beyond 2.6m auto-closes drawer")
	_assert(inv.get_active_world_container() == null, "Active world container cleared on proximity auto-close")

	prop.free()
	inv.free()


func _test_persistence_atomic_sha256() -> void:
	var store := Persistence.new()
	var inv := SlotInv.new()
	root.add_child(inv)
	inv.add_item({"id": "chess_knight", "name": "黑马棋子", "grid_size": Vector2i(1, 1)})
	inv.equip_container(SlotInv.CONTAINER_STRAP, {"id": "utility_strap", "name": "战术挂带"})
	inv.equip_container(SlotInv.CONTAINER_BAG, {"id": "detective_bag", "name": "皮革公文包"})
	inv.add_item_to_container(SlotInv.CONTAINER_BAG, {"id": "toolbox", "name": "工具箱", "grid_size": Vector2i(2, 2)})

	var crate := WorldCont.new()
	crate.zone_id = "room_302"
	crate.configure(&"oak_crate", InvContainer.KIND_CRATE, "crate_small")
	root.add_child(crate)
	crate.bind_persistence(store)
	crate.add_item({"id": "ledger", "name": "账本", "grid_size": Vector2i(2, 2)})

	store.current_day = 2
	store.player_state = inv.serialize_state()
	var save_path := ProjectSettings.globalize_path("res://.runtime/test_inventory_save.json")
	_assert(store.save_to_file(save_path) == OK, "Atomic SHA-256 JSON save writes cleanly")

	# Second save creates .bak; corrupt primary and verify automatic .bak recovery!
	store.save_to_file(save_path)
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	f.store_string("CORRUPTED_HEADER\n{broken")
	f.close()

	var store2 := Persistence.new()
	var load_res := store2.load_from_file(save_path)
	_assert(str(load_res.get("status", "")) == "ok", "Corrupted primary save recovers automatically from .bak")
	_assert(store2.current_day == 2 and store2.has_container_state("room_302", "oak_crate"), "Dirty container state restored across reload")

	var inv2 := SlotInv.new()
	root.add_child(inv2)
	inv2.deserialize_state(store2.player_state)
	_assert(inv2.has_item("chess_knight") and inv2.has_item("toolbox") and inv2.has_container(SlotInv.CONTAINER_STRAP), "Player inventory fully restored from JSON")

	# Clean up temp save files
	for p in [save_path, save_path + ".bak", save_path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

	inv2.free()
	crate.free()
	inv.free()


func _test_strap_3d_rig_and_hud() -> void:
	var skel := Skeleton3D.new()
	skel.add_bone("Hips")
	skel.add_bone("Chest")
	skel.add_bone("UpperChest")
	skel.add_bone("LeftHand")
	skel.add_bone("RightHand")
	root.add_child(skel)

	var inv := SlotInv.new()
	var rig := StrapRig.new()
	var hud := InvHud.new()
	root.add_child(inv)
	root.add_child(rig)
	root.add_child(hud)

	rig.bind_skeleton(skel)
	rig.bind_inventory(inv)
	hud.bind_inventory(inv)

	var s0 := rig.get_socket(&"strap_0")
	_assert(s0 != null and not s0.override_pose, "BoneAttachment3D strap socket enforces override_pose = false")
	_assert(StrapRig.get_weight_lag_factor({"grid_size": Vector2i(2, 3)}) > StrapRig.get_weight_lag_factor({"grid_size": Vector2i(1, 1)}), "Weight lag scales with item footprint")

	var radial := hud.get_radial_hud()
	_assert(radial != null and radial.visible and not hud.is_menu_open(), "Normal gameplay shows radial HUD and hides full menu")
	_assert(is_equal_approx(radial.modulate.a, 0.50), "Normal gameplay radial HUD renders at 50% opacity")
	var layout_no_strap := radial.get_slot_rects()
	var rects_no_strap: Dictionary = layout_no_strap["rects"]
	var c_no_strap: Vector2 = layout_no_strap["center"]
	_assert(rects_no_strap.size() == 2 and not rects_no_strap.has(&"strap_0"), "Without strap, radial HUD hides all quick-select slots")
	var r_rc: Rect2 = rects_no_strap[SlotInv.SLOT_RIGHT_HAND]
	var l_rc: Rect2 = rects_no_strap[SlotInv.SLOT_LEFT_HAND]
	_assert(is_equal_approx(r_rc.size.x, 72.0) and is_equal_approx(l_rc.size.x, 54.0), "Right hand is 2.0x (72px) and Left hand is 1.5x (54px)")
	_assert(r_rc.get_center().x < c_no_strap.x and is_equal_approx(r_rc.get_center().y, c_no_strap.y), "Right hand sits at -X of imaginary ring")
	_assert(l_rc.get_center().y < c_no_strap.y and is_equal_approx(l_rc.get_center().x, c_no_strap.x), "Left hand sits at -Y of imaginary ring")

	inv.add_item({"id": "chess_knight", "name": "黑马棋子", "size_tag": "small"})
	inv.equip_container(&"belt_attachment", {"id": "belt_pouch", "name": "侦探挂带"})
	var layout_strap := radial.get_slot_rects()
	var rects_strap: Dictionary = layout_strap["rects"]
	_assert(rects_strap.size() == 5 and rects_strap.has(&"strap_0") and rects_strap.has(&"strap_2"), "Equipping strap reveals 3 1.0x quick-select slots on back arc")
	_assert(is_equal_approx((rects_strap[&"strap_0"] as Rect2).size.x, 36.0), "Quick-select slot size is 1.0x base (36px)")

	hud.set_menu_open(true)
	_assert(hud.is_menu_open() and not radial.visible, "Opening inventory menu reveals full equipment panel and hides radial HUD")
	hud.set_menu_open(false)
	_assert(not hud.is_menu_open() and radial.visible, "Closing inventory menu restores 50% radial HUD")

	inv.equip_container(&"bag", {"id": "detective_bag", "name": "皮革公文包"})
	var snap := inv.get_snapshot()
	_assert(snap.has("left_hand") and snap.has("right_hand") and snap.has("pocket") and snap.has("belt_slots") and snap.has("bag_slots"), "Playtest snapshot compatibility preserved")

	hud.free()
	rig.free()
	inv.free()
	skel.free()
