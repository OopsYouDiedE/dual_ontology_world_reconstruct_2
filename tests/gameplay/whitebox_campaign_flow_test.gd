extends SceneTree
## Headless unit tests for WhiteboxCampaignFlow:
##   - 1-1 -> 1-2 -> 1-3 level chain & level code extraction
##   - Monotonic tar-cycle elapsed offsets across levels
##   - Inventory carryover save/load/clear via InventoryPersistence (including chess_knight & containers)
##   - Headless-safe transition_to_next_level behavior
##
## Run:
##   /home/spark/tools/godot4 --headless --path . -s res://tests/gameplay/whitebox_campaign_flow_test.gd

const Flow := preload("res://gameplay/campaign/WhiteboxCampaignFlow.gd")
const _SlotInventory := preload("res://framework/inventory/SlotInventory.gd")

const TEST_SAVE_PATH := "user://whitebox_campaign_flow_test_carryover.json"

var fails: int = 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	if ok:
		print("  ok  " + what)
	else:
		push_error("FAIL " + what)
		fails += 1


func run() -> void:
	Flow.clear_carryover(TEST_SAVE_PATH)
	_test_level_chain_and_codes()
	_test_tar_offset_monotonicity()
	_test_inventory_carryover_save_load_clear()
	_test_headless_safe_transition()
	Flow.clear_carryover(TEST_SAVE_PATH)
	print("WHITEBOX_CAMPAIGN_FLOW_TEST fails=%d" % fails)
	quit(0 if fails == 0 else 1)


func _test_level_chain_and_codes() -> void:
	check(Flow.LEVEL_CHAIN.size() == 3, "LEVEL_CHAIN has 3 whitebox levels")
	var p1: String = Flow.LEVEL_CHAIN[0]
	var p2: String = Flow.LEVEL_CHAIN[1]
	var p3: String = Flow.LEVEL_CHAIN[2]

	check(Flow.get_level_code(p1) == "1-1", "get_level_code(1-1.tscn) == '1-1'")
	check(Flow.get_level_code(p2) == "1-2", "get_level_code(1-2.tscn) == '1-2'")
	check(Flow.get_level_code(p3) == "1-3", "get_level_code(1-3.tscn) == '1-3'")
	check(Flow.get_level_code("1-2") == "1-2", "get_level_code accepts bare level code")
	check(Flow.get_level_code("res://levels/unknown.tscn") == "", "get_level_code returns '' for unknown scene") # path-guard: ignore

	check(Flow.get_next_level_path(p1) == p2, "1-1 -> 1-2 next level path")
	check(Flow.get_next_level_path(p2) == p3, "1-2 -> 1-3 next level path")
	check(Flow.get_next_level_path(p3) == "", "1-3 -> '' end of campaign chain")
	check(Flow.get_next_level_path("res://levels/unknown.tscn") == "", "unknown scene -> ''") # path-guard: ignore


func _test_tar_offset_monotonicity() -> void:
	# Default offsets with no carryover (-1.0)
	check(is_equal_approx(Flow.get_initial_tar_elapsed("1-1"), 0.0), "1-1 default tar offset is 0.0")
	check(is_equal_approx(Flow.get_initial_tar_elapsed("1-2"), 600.0), "1-2 default tar offset is 600.0")
	check(is_equal_approx(Flow.get_initial_tar_elapsed("1-3"), 900.0), "1-3 default tar offset is 900.0")

	# Carried elapsed smaller than next level floor -> advances to floor
	check(is_equal_approx(Flow.get_initial_tar_elapsed("1-2", 240.0), 600.0), "1-2 clamps early 1-1 finish (240s) up to 600s")
	check(is_equal_approx(Flow.get_initial_tar_elapsed("1-3", 750.0), 900.0), "1-3 clamps 750s up to 900s")

	# Carried elapsed larger than next level floor -> preserves monotonic progress
	check(is_equal_approx(Flow.get_initial_tar_elapsed("1-2", 725.5), 725.5), "1-2 preserves carried elapsed > 600s (725.5s)")
	check(is_equal_approx(Flow.get_initial_tar_elapsed("1-3", 1080.0), 1080.0), "1-3 preserves carried elapsed > 900s (1080s)")

	# Full chain monotonicity simulation: 1-1 (420s) -> 1-2 (+360s = 960s) -> 1-3 (960s >= 900s)
	var t1_start: float = Flow.get_initial_tar_elapsed("1-1")
	var t1_end: float = t1_start + 420.0
	var t2_start: float = Flow.get_initial_tar_elapsed("1-2", t1_end)
	var t2_end: float = t2_start + 360.0
	var t3_start: float = Flow.get_initial_tar_elapsed("1-3", t2_end)
	check(t1_start <= t2_start and t2_start <= t3_start, "tar elapsed is monotonically non-decreasing across 1-1 -> 1-2 -> 1-3")
	check(is_equal_approx(t2_start, 600.0) and is_equal_approx(t3_start, 960.0), "chain simulation yields 1-2@600s and 1-3@960s")


func _test_inventory_carryover_save_load_clear() -> void:
	# Loading when missing returns ok=false cleanly
	var missing: Dictionary = Flow.load_carryover(null, TEST_SAVE_PATH)
	check(not bool(missing.get("ok", true)), "load_carryover returns ok=false when no save exists")

	# Populate a SlotInventory with chess_knight and a lantern
	var src_inv := _SlotInventory.new()
	var added_knight := src_inv.add_item({
		"id": "chess_knight",
		"name": "Chess Knight",
		"size": Vector2i(1, 1),
	})
	var added_lantern := src_inv.add_item({
		"id": "brass_lantern",
		"name": "Brass Lantern",
		"size": Vector2i(1, 2),
	})
	check(added_knight != &"", "source inventory accepted chess_knight")
	check(added_lantern != &"", "source inventory accepted brass_lantern")

	var saved: bool = Flow.save_carryover(src_inv, 645.25, "1-1", TEST_SAVE_PATH)
	check(saved, "save_carryover succeeded")

	# Load into a fresh SlotInventory
	var dst_inv := _SlotInventory.new()
	check(not dst_inv.has_item("chess_knight"), "fresh inventory does not have chess_knight before load")
	var loaded: Dictionary = Flow.load_carryover(dst_inv, TEST_SAVE_PATH)
	check(bool(loaded.get("ok", false)), "load_carryover returns ok=true")
	check(is_equal_approx(float(loaded.get("tar_elapsed", -1.0)), 645.25), "load_carryover restored tar_elapsed=645.25")
	check(str(loaded.get("from_level", "")) == "1-1", "load_carryover restored from_level='1-1'")
	check(dst_inv.has_item("chess_knight"), "restored inventory contains chess_knight")
	check(dst_inv.has_item("brass_lantern"), "restored inventory contains brass_lantern")

	# Overwrite once to generate a .bak file, then clear_carryover must wipe primary + .bak
	var saved_again: bool = Flow.save_carryover(src_inv, 912.0, "1-2", TEST_SAVE_PATH)
	check(saved_again, "second save_carryover succeeded (rotates .bak)")
	Flow.clear_carryover(TEST_SAVE_PATH)
	var after_clear: Dictionary = Flow.load_carryover(null, TEST_SAVE_PATH)
	check(not bool(after_clear.get("ok", true)), "clear_carryover removes primary and .bak so load_carryover returns ok=false")

	src_inv.free()
	dst_inv.free()


func _test_headless_safe_transition() -> void:
	var inv := _SlotInventory.new()
	inv.add_item({"id": "chess_knight", "name": "Chess Knight", "size": Vector2i(1, 1)})

	# Step 1-1 -> 1-2 in headless mode (allow_scene_change=true must still not call change_scene_to_file)
	var res_1_to_2: Dictionary = Flow.transition_to_next_level(
		self,
		Flow.LEVEL_CHAIN[0],
		inv,
		510.0,
		true,
		TEST_SAVE_PATH
	)
	check(bool(res_1_to_2.get("saved", false)), "transition 1-1 -> 1-2 saved carryover")
	check(str(res_1_to_2.get("next_path", "")) == Flow.LEVEL_CHAIN[1], "transition 1-1 -> 1-2 resolves next_path=1-2.tscn")
	check(not bool(res_1_to_2.get("transitioned", true)), "transition 1-1 -> 1-2 is headless-safe (transitioned=false)")

	# Verify persisted state from transition
	var inv_1_2 := _SlotInventory.new()
	var load_1_2: Dictionary = Flow.load_carryover(inv_1_2, TEST_SAVE_PATH)
	check(bool(load_1_2.get("ok", false)) and str(load_1_2.get("from_level", "")) == "1-1", "1-2 loaded carryover from 1-1")
	check(inv_1_2.has_item("chess_knight"), "1-2 inherited chess_knight from 1-1")
	var start_1_2: float = Flow.get_initial_tar_elapsed("1-2", float(load_1_2.get("tar_elapsed", -1.0)))
	check(is_equal_approx(start_1_2, 600.0), "1-2 initial tar_elapsed advances from 510s to 600s")

	# Step 1-2 -> 1-3 with allow_scene_change=false
	var res_2_to_3: Dictionary = Flow.transition_to_next_level(
		self,
		Flow.LEVEL_CHAIN[1],
		inv_1_2,
		940.0,
		false,
		TEST_SAVE_PATH
	)
	check(bool(res_2_to_3.get("saved", false)), "transition 1-2 -> 1-3 saved carryover")
	check(str(res_2_to_3.get("next_path", "")) == Flow.LEVEL_CHAIN[2], "transition 1-2 -> 1-3 resolves next_path=1-3.tscn")
	check(not bool(res_2_to_3.get("transitioned", true)), "transition 1-2 -> 1-3 respects allow_scene_change=false")

	# Step 1-3 -> end of campaign
	var res_end: Dictionary = Flow.transition_to_next_level(
		self,
		Flow.LEVEL_CHAIN[2],
		inv_1_2,
		1120.0,
		true,
		TEST_SAVE_PATH
	)
	check(bool(res_end.get("saved", false)), "transition at 1-3 still saves final carryover")
	check(str(res_end.get("next_path", "nonempty")) == "", "transition at 1-3 returns empty next_path")
	check(not bool(res_end.get("transitioned", true)), "transition at 1-3 returns transitioned=false")

	inv.free()
	inv_1_2.free()
