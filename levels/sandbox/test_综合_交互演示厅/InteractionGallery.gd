extends "res://interactables/PhysicalTableTest.gd"

const Design := preload("GalleryDesign.gd")
const GalleryCast := preload("GalleryCast.gd")
var _gallery_cast := GalleryCast.new()
const Directory := preload("GalleryDirectory.gd")
const TelemetryOverlay := preload("GalleryTelemetryOverlay.gd")
const STYLE := preload("res://framework/rendering/WhiteboxStyle.tres")
const Ladder := preload("res://interactables/props/folding_ladder/FoldingLadder.gd")
const CHESS := &"gallery_chess"
const HAND := SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND
const OPTICS_AISLE_CUTOFF_X := 2.80

const BAY_RESET_NODES := {
	2: ["CrateSmall", "CrateLarge"],
	3: ["SwivelChair"],
	4: ["DeskLamp"],
	5: ["Handcart", "StackCart", "Freight1", "Freight2", "Freight3"],
	6: ["Ball40", "Ball80", "Ball120", "RollingBarrel", "WaterBarrel"],
	7: ["SwingBall", "SwingCrate"],
	8: ["Load0", "Load1", "Load2", "Weight"],
	9: ["Climb", "Folded"],
	11: ["LiftBall0", "LiftCrate0", "LiftBall1", "LiftCrate1"],
}
const GIANT_RESET_NODES := ["GiantBall", "GiantCrate"]

@onready var _directory := Directory.new()
@onready var _telemetry := TelemetryOverlay.new()
@onready var _lantern: Lantern = $Lantern
@onready var _knight := $ChessKnightPickup
@onready var _chair := $SwivelChair
@onready var _board := $ChessboardEndgame
@onready var _small_crate: RigidBody3D = $CrateSmall
var _drawer_ui: Node
var _lantern_slot := &""
var _lamp_was_on := false
var _station := -1
var _elapsed := 0.0
var _optics_dim := 0.0
var _prop_snapshots: Dictionary = {}
var _cargo_origins: Dictionary = {}
var _gauntlet: Dictionary = {
	"cargo_delivery": false,
	"swing_leap": false,
}
var _gauntlet_cargo_loaded := false
var _gauntlet_ball06_mounted := false


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_interaction_gallery", "title": "交互演示厅",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": true, "allow_lamp": true, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [], "interactables": [], "triggers": [], "dialogues": [],
	}


func _ready() -> void:
	_interface.starts_with_tool_belt = false
	super._ready()


func _on_level_ready() -> void:
	super._on_level_ready()
	_snapshot_gallery_props()
	_load_demo_cart()
	for tool in [$Umbrella, $GrappleRope]:
		# The narrow display support folds away at pickup. Only the flush
		# floor tile remains in the path between the equipment and the bed.
		var stand: Node3D = tool._add_cyl(self, str(tool.name) + "Stand",0.058,0.114,0.52,tool.position-Vector3.UP*0.26,STYLE.hardware())
		tool._add_cyl(stand,"Rest",0.225,0.18,0.035,Vector3.UP*0.245,STYLE.hardware())
		var origin: Vector3 = tool.position
		# The inventory emits inside add_item_to_container, before the tool
		# finishes the pickup. Read its final position and storage state.
		_inventory.inventory_changed.connect(func():
			if is_instance_valid(stand) and is_instance_valid(tool):
				stand.visible = not tool._stored and tool.position.is_equal_approx(origin)
		, CONNECT_DEFERRED)
	_surface.recover_small_prop = _recover_small_prop
	_surface.display_desks.assign([$PickupDesk, $LightDesk])
	_surface.display_blockers[$ToolBelt] = Vector2(0.42, 0.38)
	_surface.display_blockers[$Satchel] = Vector2(0.36, 0.16)
	_surface.display_blockers[_knight] = Vector2(0.08, 0.10)
	_drawer_ui = _interface.bind_drawer($DresserDrawer)
	_register($DresserDrawer, "toggle_drawer", "dresser_drawer", Vector3(0, 0.62, 0.25))
	_register($Satchel, "equip_detective_satchel", "detective_satchel", Vector3.UP * 0.24)
	_register($DeskLamp, "toggle_desk_lamp", "desk_lamp", Vector3.UP * 0.28)
	_register(_lantern, "pickup_lantern", "brass_lantern", Vector3.UP * 0.24)
	_board.configure_interactable("play_chess", "[ID:chessboard_endgame]", "[ID:chessboard_play]", "chessboard_endgame", true, Vector3.UP * 0.16)
	_player.allow_lamp_toggle = true
	_player.pitch = deg_to_rad(-5)
	_gallery_cast.setup(_player)
	_inventory.items_dropped_to_world.connect(_drop_exhibit)
	_inventory.inventory_changed.connect(_sync_lantern)
	$PulleyBasket.threshold_crossed.connect(func(active: bool):
		if active:
			runtime.toast("吊篮已锁定，到立柱旁操作拉杆"))
	add_child(_directory)
	_directory.travel.connect(_travel)
	_directory.travel_giant.connect(_travel.bind(7, true))
	_directory.reset_bay_requested.connect(reset_current_bay)
	_directory.toggle_telemetry_requested.connect(toggle_telemetry)
	_telemetry.setup(self, _player)
	add_child(_telemetry)
	_update_lighting(0.0, true)
	_refresh_guide()


func _snapshot_gallery_props() -> void:
	_prop_snapshots.clear()
	_cargo_origins.clear()
	for node in get_children():
		if not (node is Node3D):
			continue
		var pos: Vector3 = node.global_position
		var outside := pos.x < -40.0
		var st := _station_for_position(pos)
		var rec := {
			"transform": node.global_transform,
			"station": st,
			"outside": outside,
		}
		if "is_on" in node:
			rec["is_on"] = node.is_on
		_prop_snapshots[str(node.name)] = rec
		if node is BallProp or node is Crate:
			_cargo_origins[str(node.name)] = {
				"station": st,
				"outside": outside,
				"pos": pos,
				"pool": st == 11 and pos.z < 25.6,
			}


func _load_demo_cart() -> void:
	var heights := [3, 2, 4, 5, 1, 2]
	for cell in heights.size():
		for tier in heights[cell]:
			var box_name := "Stack_%d_%d" % [cell, tier]
			if has_node(box_name):
				continue
			var box := preload("res://interactables/furniture/crate/Crate.tscn").instantiate()
			box.name = box_name
			box.size_preset = "40x40"
			add_child(box)
			$StackCart.secure_cargo(box, cell)
			_cargo_origins[box_name] = {
				"station": 5,
				"outside": false,
				"pos": Vector3(-6.2, 0.25, -20.5),
				"pool": false,
			}


func _register(prop: Node, action: String, id: String, anchor: Vector3) -> void:
	prop.configure_interactable(action, prop.title_key, prop.verb_key, id, true, anchor)


func _exit_tree() -> void:
	if _modal_guard() != null:
		_modal_guard().pop_modal(CHESS)
	super._exit_tree()


# Smoothly attenuate gallery lighting only when entering Bay 04 (strictly outside central aisle).
func _update_lighting(delta := 0.0, snap := false) -> void:
	var pos := _player.global_position
	var volume: LocalEnvironmentVolume3D = $OpticsVolume
	var target_dim := 0.0 if pos.x <= OPTICS_AISLE_CUTOFF_X else volume.sample_weight(pos)
	if snap or delta <= 0.0:
		_optics_dim = target_dim
	else:
		_optics_dim = move_toward(_optics_dim, target_dim, delta * 6.5)
	var dim := _optics_dim
	var env: Environment = $WorldEnvironment.environment
	var energy := lerpf(1.05, 0.038, dim)
	if is_equal_approx($Sun.light_energy, energy) and not snap:
		return
	$Sun.light_energy = energy
	$Sun.light_color = STYLE.sun.lerp(STYLE.night_fill, dim)
	env.background_mode = Environment.BG_COLOR if dim > 0.0 else Environment.BG_SKY
	env.background_color = STYLE.daylight.background_color.lerp(volume.background_color, dim)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if dim > 0.0 else Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = STYLE.daylight.ambient_light_sky_contribution * (1.0 - dim)
	env.ambient_light_color = STYLE.daylight.ambient_light_color.lerp(volume.ambient_light_color, dim)
	env.ambient_light_energy = lerpf(STYLE.daylight.ambient_light_energy, volume.ambient_light_energy, dim)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if dim >= 0.99 else Environment.REFLECTION_SOURCE_BG


func _process(delta: float) -> void:
	_update_lighting(delta, false)
	_elapsed -= delta
	if _elapsed <= 0.0:
		_elapsed = 0.12
		_refresh_guide()


func _physics_process(_dt: float) -> void:
	# The roof is open. Keep long shots and cross-bay throws playable, but give
	# loose cargo back once it has fallen below even the pool and the trench.
	if _player.global_position.x < -40.0 and _player.global_position.y < -4.0:
		_travel(7, true)
	if Engine.get_physics_frames() % 15:
		return
	_update_gauntlet()
	for item in get_children():
		if (item is BallProp or item is Crate) and not item.freeze and item.global_position.y < -4.0:
			_return_lost_cargo(item)


func _station_for_position(pos: Vector3) -> int:
	if pos.x < -40.0:
		return 7
	if pos.z > 14.5:
		return 10 if pos.x < -4.0 else (11 if pos.x > 4.0 else 0)
	if pos.z < -38.5:
		return 9
	if absf(pos.x) > 2.75 and pos.z < 5.5:
		return clampi(roundi(-pos.z / 11.0), 0, 3) * 2 + (1 if pos.x < 0 else 2)
	return 0


func _resolve_cargo_origin(item: RigidBody3D) -> Dictionary:
	var key := str(item.name)
	if _cargo_origins.has(key):
		return _cargo_origins[key]
	if key.begins_with("Stack_"):
		return {"station": 5, "outside": false, "pos": Vector3(-6.2, 0.25, -20.5), "pool": false}
	var pos := item.global_position
	var st := _station_for_position(pos)
	if st == 0:
		st = _station if _station > 0 else 11
	return {
		"station": st,
		"outside": pos.x < -40.0,
		"pos": _bay_safe_drop_pos(st, pos.x < -40.0),
		"pool": st == 11 and pos.z < 25.6,
	}


func _bay_safe_drop_pos(station: int, outside := false) -> Vector3:
	if outside:
		return $GiantSwing.global_position + Vector3(-1.6, 0.35, 3.2)
	match station:
		2: return Vector3(6.25, 0.35, 1.35)
		4: return Vector3(9.6, 0.35, -12.0)
		5: return Vector3(-6.2, 0.35, -19.5)
		6: return Vector3(6.5, 0.45, -20.5)
		7: return Vector3(-6.0, 0.35, -31.5)
		8: return Vector3(6.2, 0.35, -32.8)
		9: return Vector3(1.4, 0.35, -42.5)
		10: return Vector3(-8.0, 0.35, 19.0)
		11: return Vector3(8.0, 0.35, 28.0)
		_: return Vector3(0.0, 0.35, 9.5)


func _return_lost_cargo(item: RigidBody3D) -> void:
	var origin := _resolve_cargo_origin(item)
	var station: int = int(origin.get("station", 11))
	var outside: bool = bool(origin.get("outside", false))
	var is_pool_item: bool = bool(origin.get("pool", false))

	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	var width: float = item.get_diameter() if item is BallProp else item.get_crate_dimension()
	box.size = Vector3.ONE * (width + 0.08)
	query.shape = box
	query.collision_mask = 7
	var space := get_world_3d().direct_space_state

	if is_pool_item:
		var water: Node3D = $WaterSeesaw.water
		for z in [0.0, -1.4, 1.4]:
			for x in [0.0, -1.6, 1.6]:
				var point := water.to_global(Vector3(x, width * 0.5 + 0.08, z))
				query.transform.origin = point
				if not space.intersect_shape(query, 1).is_empty():
					continue
				_place_recovered_body(item, point, width)
				runtime.toast("越界物品已送回 11 号水池")
				return

	var base: Vector3 = origin.get("pos", _bay_safe_drop_pos(station, outside))
	var offsets := [
		Vector3.ZERO,
		Vector3(0.65, 0, 0),
		Vector3(-0.65, 0, 0),
		Vector3(0, 0, 0.65),
		Vector3(0, 0, -0.65),
		Vector3(1.2, 0, 0),
		Vector3(-1.2, 0, 0),
		Vector3(0, 0.6, 0),
	]
	for off in offsets:
		var point := Vector3(base.x + off.x, maxf(base.y, width * 0.5 + 0.08) + off.y, base.z + off.z)
		query.transform.origin = point
		if not space.intersect_shape(query, 1).is_empty():
			continue
		_place_recovered_body(item, point, width)
		if outside:
			runtime.toast("越界物品已送回 20 米大秋千场")
		elif station >= 1 and station <= Design.BAYS.size():
			runtime.toast("越界物品已送回 %02d 号展位（%s）" % [station, Design.BAYS[station - 1][0]])
		else:
			runtime.toast("越界物品已送回入口区域")
		return


func _place_recovered_body(item: RigidBody3D, point: Vector3, width: float) -> void:
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	var target := point
	if item is Crate:
		target.y -= width * 0.5
	item.global_transform = Transform3D(Basis.IDENTITY, target)
	item.reset_physics_interpolation()
	item.sleeping = false


func toggle_telemetry() -> void:
	var on := _telemetry.toggle()
	runtime.toast("QA 遥测面板已开启 (F3)" if on else "QA 遥测面板已关闭")


func reset_current_bay() -> bool:
	return reset_bay(_station, _player.global_position.x < -40.0)


func reset_bay(station: int, giant := false) -> bool:
	if station <= 0:
		runtime.toast("请先进入具体展位再按 F5 复位")
		return false

	var node_names: Array = GIANT_RESET_NODES if giant else BAY_RESET_NODES.get(station, [])
	# If player is mounted on a prop in this bay, dismount cleanly first.
	if _player.is_mounted_on_prop() and is_instance_valid(_player.mounted_prop):
		if str(_player.mounted_prop.name) in node_names or (station == 7 and _player.mounted_prop in [$Swing, $GiantSwing]):
			if _player.has_method("dismount_interactive_prop"):
				_player.dismount_interactive_prop()

	match station:
		1:
			if $DresserDrawer.is_open:
				$DresserDrawer.set_open(false, false)
		3:
			_board.reset_current_board()
		5:
			_reset_cart_bay()
		8:
			if $PulleyBasket.has_method("reset_mechanism"):
				$PulleyBasket.reset_mechanism()

	for prop_name in node_names:
		var node := get_node_or_null(str(prop_name)) as Node3D
		if not is_instance_valid(node) or not _prop_snapshots.has(str(prop_name)):
			continue
		if node == _player.held_two_handed or node == _player.held_lantern or node == _player.field_tool:
			continue
		_restore_prop_snapshot(node, _prop_snapshots[str(prop_name)])

	if giant:
		runtime.toast("已复位：20 米大秋千")
	elif station >= 1 and station <= Design.BAYS.size():
		runtime.toast("已复位展位：%02d %s" % [station, Design.BAYS[station - 1][0]])
	runtime.refresh_interactions()
	_refresh_guide()
	return true


func _reset_cart_bay() -> void:
	for cart in [$Handcart, $StackCart]:
		if not is_instance_valid(cart):
			continue
		for body in cart.get_cargo_bodies().duplicate():
			if is_instance_valid(body):
				cart.unregister_cargo_body(body)
	for child in get_children().duplicate():
		if str(child.name).begins_with("Stack_") and child != _player.held_two_handed:
			child.queue_free()
	if _prop_snapshots.has("StackCart"):
		_restore_prop_snapshot($StackCart, _prop_snapshots["StackCart"])
	_load_demo_cart()


func _restore_prop_snapshot(node: Node3D, snap: Dictionary) -> void:
	if node is Crate and node.is_table_placed():
		if is_instance_valid(_table) and _table.has_method("remove_object"):
			_table.remove_object(node)
	for cart in [$Handcart, $StackCart]:
		if is_instance_valid(cart) and node is RigidBody3D and node in cart.get_cargo_bodies():
			cart.unregister_cargo_body(node)
	if node.get_parent() != self:
		node.reparent(self, true)
	if node is RigidBody3D:
		node.freeze = false
		node.linear_velocity = Vector3.ZERO
		node.angular_velocity = Vector3.ZERO
	if node is Ladder:
		if node.is_climbing() or node.is_transitioning():
			return
	node.global_transform = snap["transform"]
	if node is RigidBody3D:
		node.reset_physics_interpolation()
		node.sleeping = false
	if node.has_method("is_horizontal") and node.is_horizontal() and node.has_method("stand_up"):
		node.stand_up(true)
	if snap.has("is_on") and "is_on" in node:
		if node.is_on != bool(snap["is_on"]) and node.has_method("toggle"):
			node.toggle()


func _update_gauntlet() -> void:
	if not _gauntlet["cargo_delivery"]:
		if is_instance_valid(_small_crate):
			if _small_crate in $Handcart.get_cargo_bodies() or _small_crate in $StackCart.get_cargo_bodies():
				_gauntlet_cargo_loaded = true
			if _gauntlet_cargo_loaded and not _small_crate.freeze:
				var p := _small_crate.global_position
				if p.x > 3.0 and p.z < -27.5 and p.z > -38.5:
					_complete_gauntlet("cargo_delivery", "02→05→08 跨区物流")

	if not _gauntlet["swing_leap"]:
		if _player.is_mounted_on_prop() and _player.mounted_prop in [$Swing, $GiantSwing]:
			if is_instance_valid(_player.held_two_handed) and str(_player.held_two_handed.name) in ["Ball40", "Ball80", "Ball120"]:
				_gauntlet_ball06_mounted = true
		elif _gauntlet_ball06_mounted:
			if _player.global_position.y > 0.75 or not _player.is_on_floor():
				_complete_gauntlet("swing_leap", "06→07 高空惯性跳离")
			else:
				_gauntlet_ball06_mounted = false


func _complete_gauntlet(challenge_id: String, label: String) -> void:
	if _gauntlet.get(challenge_id, false):
		return
	_gauntlet[challenge_id] = true
	var done := get_gauntlet_completed_count()
	if done >= _gauntlet.size():
		runtime.toast("★ 全部跨展位试炼通关！(%d/%d)" % [done, _gauntlet.size()])
	else:
		runtime.toast("★ 跨展位挑战完成：%s (%d/%d)" % [label, done, _gauntlet.size()])
	_update_hud()


func get_gauntlet_completed_count() -> int:
	var count := 0
	for completed in _gauntlet.values():
		if completed:
			count += 1
	return count


func _refresh_guide() -> void:
	var pos := _player.global_position
	var outside := pos.x < -40.0
	_station = _station_for_position(pos)
	var title := "交互演示厅"
	var hint := "M  分区索引     F3  遥测     WASD  移动     E  交互     F7  男女     Y  渲染"
	if _station:
		var bay: Array = Design.BAYS[_station - 1]
		title = "%02d    %s" % [_station, bay[0]]
		hint = bay[3] + "     F5  复位     M  索引"
	if outside:
		title = "07    20 米大秋千"
		hint = "E  抱球 / 入座     F  返回室内     F5  复位     M  索引"
	if _station == 11 and pos.z > 25.6:
		title = "11    陆地跷跷板"
		hint = TestHud.HINTS.seesaw[1] + "     F5  复位     M  索引"
	var mounted := "E  离开"
	if _player.is_mounted_on_prop():
		var kind: String = _player.mounted_prop.get_prop_kind()
		mounted = TestHud.MOUNT.get(kind, mounted)
		title = TestHud.HINTS[kind][0]
		if _player.mounted_prop == $GiantSwing:
			title = "20 米大秋千"
	_test_hud.set_guide(title, hint, mounted)
	_update_hud()


func _update_hud() -> void:
	if not is_instance_valid(_status_label):
		return
	var copy := "前方是 01 至 09。转身探索 10 至 11 的移动与穿越。\n按 M 打开分区展位索引，按 F3 开关 QA 遥测。"
	if _station > 0:
		copy = Design.BAYS[_station - 1][2]
		if _station == 8:
			copy += "\n载重 %.1f kg    配重 %.1f kg" % [$PulleyBasket.get_total_mass(), $PulleyBasket.counterweight_mass]
		elif _station == 11:
			copy += "\n左键保留手中物，低头长按右键投球打水漂。\n游进回流圈按空格回台，接物盘满时先取走物品。"
		elif _station == 10:
			copy += "\n开伞瞬间能把球弹回，撑开后格挡会受损，收伞修补。\n钩索命中自动收绳，再点左键松钩。"
		elif _station == 2:
			copy += "\n桌面已放置 %d 件" % _table.get_placed_count()
	var done := get_gauntlet_completed_count()
	var m_cargo := "[✓]" if _gauntlet["cargo_delivery"] else "[ ]"
	var m_swing := "[✓]" if _gauntlet["swing_leap"] else "[ ]"
	_status_label.text = (
		copy
		+ "\n\nF5  复位本展位    ·    F3  QA 遥测    ·    Shift + Backspace  重置展厅"
		+ "\n\n跨展位试炼 (%d/2)" % done
		+ "\n%s 把 02 的小箱运到 05 装车，推到 08 再卸货。" % m_cargo
		+ "\n%s 带着 06 的球到 07，抱球荡到高处再跳离。" % m_swing
	)


func _travel(station: int, giant := false) -> void:
	var to := Vector3(-0.46, 0.02, 11.4)
	var yaw := 0.0
	if giant:
		to = $GiantSwing.global_position + Vector3(0, 0.02, 5.5)
	elif station >= 10:
		to = [Vector3(-8, 0.02, 17.55), Vector3(8, 2.95, 18.25)][station - 10]
		yaw = PI
	elif station == 9:
		to = Vector3(-0.46, 0.02, -38.85)
	elif station:
		var side := -1 if station % 2 else 1
		to = Vector3(side * 3.25, 0.02, -11.0 * ((station - 1) >> 1))
		yaw = -side * PI / 2.0
		if station in [2, 5, 6]:
			to.z -= side * 0.75
		elif station == 3:
			to.z -= 0.45
		elif station == 4:
			to.z -= 0.65
		elif station == 8:
			to = Vector3(4.8, 0.03, -31.8)
			yaw = -1.51
	# A parked cart or a dropped crate may now occupy the original arrival point.
	var query := PhysicsShapeQueryParameters3D.new()
	var clearance := CapsuleShape3D.new()
	clearance.radius = 0.39
	clearance.height = 1.92
	query.shape = clearance
	query.collision_mask = 5
	query.exclude = [_player.get_rid()]
	var space := _player.get_world_3d().direct_space_state
	for offset in [0, 1, -1, 2, -2]:
		var candidate: Vector3 = to + Vector3.RIGHT.rotated(Vector3.UP, yaw) * offset
		query.transform.origin = candidate + Vector3.UP
		if space.intersect_shape(query, 1).is_empty():
			to = candidate
			break
		if offset == -2:
			runtime.toast("展位入口被挡住了，请选择相邻展位")
			return
	dual_ui.show_toast("", 0.0)
	var pitch := -5 if station in [0, 9, 10] else (-18 if station == 8 else (-21 if station == 11 else -11))
	_player.fast_travel_to(to, yaw, deg_to_rad(8 if giant else pitch))
	_update_lighting(0.0, true)
	_refresh_guide()
	runtime.refresh_interactions()


func _input(event: InputEvent) -> void:
	var key := KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.physical_keycode if event.physical_keycode else event.keycode
	if _board.is_playing and _modal_guard().is_top_modal(CHESS):
		if key == KEY_R:
			_board.reset_current_board()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var cam := _player.camera
			_board.handle_click_ray(cam.project_ray_origin(event.position), cam.project_ray_normal(event.position))
			if _board.is_awaiting_promotion():
				_board.select_promotion("queen")
			get_viewport().set_input_as_handled()
		return
	if not _has_active_modal() and _player.state == ShoulderPlayer3D.EXPLORE:
		if _handle_world_input(event, key):
			get_viewport().set_input_as_handled()
			return
	super._input(event)


func _handle_world_input(event: InputEvent, key: Key) -> bool:
	if key == KEY_F7:
		runtime.toast(_gallery_cast.switch_role())
		return true
	if key == KEY_Y:
		_gallery_cast.mode = (_gallery_cast.mode + 1) % GalleryCast.MODES.size()
		runtime.toast(_gallery_cast.refresh())
		return true
	if key == KEY_O:
		_gallery_cast.mode = 3
		_player.handle_player_key(key)
		runtime.toast(_gallery_cast.refresh())
		return true
	if key == KEY_F3:
		toggle_telemetry()
		return true
	if key == KEY_F5:
		reset_current_bay()
		return true
	if key == KEY_M:
		_directory.open(_station, _player.global_position.x < -40.0)
		return true
	if _player.is_mounted_on_prop():
		if _player.mounted_prop is SwivelChairProp and key in [KEY_R, KEY_F]:
			_player.mounted_prop.drive_height(key == KEY_R)
			return true
		return false
	if _player.is_riding_ball():
		return false
	if key == KEY_F and _station == 7 and _player.is_on_floor() and not _player.held_two_handed is Ladder:
		_travel(7, _player.global_position.x > -40.0)
		return true
	var pos := _player.global_position
	if event.is_action_pressed("jump"):
		for cart in [$Handcart, $StackCart]:
			if cart.can_mount_deck_from(pos, _forward()):
				return _player.mount_interactive_prop(cart)
	var interact := event.is_action_pressed("interact")
	if not interact and key not in [KEY_F, KEY_R, KEY_J, KEY_K]:
		return false
	if _player.is_carrying_two_handed():
		if _player.held_two_handed is Ladder and (key == KEY_F or interact):
			deploy_carried_ladder()
			return true
		return false
	var nearest: Ladder
	var reach := 2.5
	for ladder: Ladder in [$Climb, $Folded]:
		if ladder.is_carryable():
			continue
		if interact and ladder.get_ladder_state() == Ladder.LadderState.DEPLOYED_CLIMB and pos.distance_to(ladder.get_top_dismount_pos()) < 1.05:
			_climb(ladder)
			return true
		if key == KEY_R:
			var distance := pos.distance_to(ladder.global_position)
			if ladder.is_passable_bridge():
				var far_end := pos.distance_to(ladder.get_bridge_endpoints().end)
				if far_end < 1.2:
					distance = minf(distance, far_end)
			if distance < reach:
				nearest = ladder
				reach = distance
	if nearest:
		_fold(nearest)
		return true
	if key in [KEY_J, KEY_K]:
		var lamp: DeskLamp
		var distance := 2.6
		for node in find_children("*", "DeskLamp", true, false):
			var d := pos.distance_to(node.global_position)
			if d < distance:
				lamp = node
				distance = d
		if lamp:
			lamp.rotate_head(15 if key == KEY_J else -15)
			return true
	return false


func _on_level_action(action: String, ctx: Dictionary) -> void:
	if $PulleyBasket.handle_interact_action(action):
		return
	var id := action.get_slice("::", 1)
	var prop := instance_from_id(int(id)) as Node3D if id.is_valid_int() else null
	if id.is_valid_int() and (not is_instance_valid(prop) or not is_ancestor_of(prop)):
		return
	var busy := _player.is_carrying_two_handed()
	match action.get_slice("::", 0):
		"equip_tool_belt":
			if _interface.equip_tool_belt():
				var belt := $ToolBelt as MeshInstance3D
				_surface.display_blockers.erase(belt)
				belt.get_node("Interactable").enabled = false
				_player.wear_tool_belt(belt)
				runtime.toast("已戴上工具腰带，解锁 3 个挂载点。Tab 切换工具")
		"equip_detective_satchel":
			if $Satchel.equip_to_inventory(_inventory, _player) > 0:
				_surface.display_blockers.erase($Satchel)
				runtime.toast("已装备挎包，增加 8 格")
		"toggle_desk_lamp":
			$DeskLamp.toggle()
		"mount_swing":
			_player.mount_interactive_prop(prop)
		"tip_barrel":
			prop.tip_over(_forward())
		"stand_barrel":
			if not prop.stand_up():
				runtime.toast("请给木桶留出起身空间")
		"enter_grid_table", "pickup_table_item", "carry_crate", "carry_ball":
			if action == "enter_grid_table" and busy and not _cargo is CrateScript:
				runtime.toast("先放下手中物品，试试搬小箱上桌")
			else:
				super._on_level_action(action, ctx)
		_:
			if busy:
				runtime.toast("请先腾出双手")
			else:
				_free_hand_action(action.get_slice("::", 0), prop)


func _free_hand_action(action: String, prop: Node3D) -> void:
	match action:
		"collect_knight":
			runtime.toast("已拾取黑马棋子" if _knight.collect(_inventory) else "背包已满")
		"toggle_drawer":
			$DresserDrawer.set_open(true, false)
			_drawer_ui._enter_gaze_mode()
		"play_chess":
			_board.set_playing_external(true)
			var feet: Vector3 = _board.to_global(Vector3(0, 0, 0.94))
			feet.y = _player.global_position.y
			_player.enter_table_focus(_board.get_camera_anchor_transform(), feet, _board.global_rotation.y, false)
			_modal_guard().push_modal(CHESS, _leave_chess)
		"pickup_lantern":
			var item := _lantern.make_inventory_item()
			if _inventory.add_item_to_container(HAND, item).is_empty() and _inventory.add_item_to_container(&"left_hand", item).is_empty():
				runtime.toast("请先腾出一只手")
		"sit_swivel_chair":
			if prop is SwivelChairProp and prop.can_sit() and _player.mount_interactive_prop(prop):
				_player.global_position = prop.get_seat_world_transform().origin
		"push_handcart":
			var result: Dictionary = prop.resolve_interact_action(_player, _player.global_position)
			if result.action != "grab_handle":
				runtime.toast("靠近车后扶手")
			elif not _player.mount_interactive_prop(prop):
				prop.end_push()
		"climb_ladder":
			_climb(prop)
		"fold_ladder":
			_fold(prop)
		"carry_ladder", "carry_swivel_chair":
			_lift(prop)


func surface_title() -> String:
	if _board.is_playing:
		return "国际象棋"
	return "桌面摆放" if _surface._placing_mode else "抽屉收纳"


func surface_hint() -> String:
	if _board.is_playing:
		return "左键  选子 / 落子     R  重开     右键 / Esc  返回"
	return super.surface_hint() if _surface._placing_mode else "单击  取放     长按  拖动     R  旋转     右键 / Esc  返回"


func _leave_chess() -> void:
	_board.set_playing_external(false)
	_player.leave_focus()
	_modal_guard().pop_modal(CHESS)
	runtime.refresh_interactions()


func _build_prop_node(item: Dictionary) -> Node3D:
	match item.get("id"):
		"chess_knight":
			_knight.visual_state = "idle"
			return _knight
		"brass_lantern":
			_lantern.show()
			_lantern.set_carrier_exclude_rid(RID())
			_lantern.set_lamp_on(_lamp_was_on)
			return _lantern
	return super._build_prop_node(item)


func _rollback_surface_prop(prop: Node3D) -> void:
	if prop is CrateScript:
		super._rollback_surface_prop(prop)
	else:
		_recover_small_prop(prop)


func _recover_small_prop(prop: Node3D) -> void:
	if prop.get_parent() == null:
		add_child(prop)
	if prop == _knight:
		_knight.visual_state = "collected"
	elif prop == _lantern:
		_lamp_was_on = _lantern.is_on
		_lantern.set_lamp_on(false)
		_lantern.hide()
		_lantern.set_world_collision_enabled(false)
		_lantern.get_interactable().enabled = false
		_lantern_slot = &""
		_sync_lantern()


func _sync_lantern() -> void:
	if _lantern.is_belt_mounted() and not _inventory.is_item_stowed_in_strap("brass_lantern"):
		_inventory.clear_belt_light_source(_lantern)
		_lantern.set_belt_mounted(false)
	if _lantern.is_table_placed():
		return
	var slot: StringName = _inventory.find_item_slot("brass_lantern")
	var mounted := String(slot).begins_with("strap_")
	if not mounted and slot not in [HAND, &"left_hand"]:
		slot = &""
	if slot == _lantern_slot:
		return
	_lantern_slot = slot
	if slot == &"":
		_lamp_was_on = _lantern.is_on
		_lantern.set_lamp_on(false)
		_lantern.hide()
		_lantern.reparent(self, true)
		_player.held_lantern = null
		return
	if not _lantern.visible:
		_lantern.set_lamp_on(_lamp_was_on)
	_lantern.show()
	_lantern.interact_enabled = false
	_lantern.get_interactable().enabled = false
	_lantern.set_world_collision_enabled(false)
	_lantern.set_carrier_exclude_rid(_player.get_rid())
	var index := String(slot).trim_prefix("strap_").to_int() if mounted else 0
	_player.hold_lantern(_lantern, ShoulderPlayer3D.LANTERN_RING_GRIP, slot != &"left_hand", mounted, index)
	if mounted:
		_inventory.register_belt_light_source(_lantern)
	_player.lantern_lit = _lantern.is_on


func _drop_exhibit(items: Array[Dictionary]) -> void:
	for item in items:
		if item.get("id") == "chess_knight":
			_knight.global_transform = _player.compute_drop_transform(0.75, 0.001)
			_knight.visual_state = "idle"
		elif item.get("id") == "brass_lantern":
			_sync_lantern()
			_lantern.global_transform = _player.compute_drop_transform(0.85, 0.0)
			_lantern.show()
			_lantern.set_lamp_on(_lamp_was_on)
			_lantern.set_world_collision_enabled(true)
			_lantern.set_carrier_exclude_rid(RID())
			_register(_lantern, "pickup_lantern", "brass_lantern", Vector3.UP * 0.24)
		elif _player.is_carrying_two_handed() and item.get("prop_instance_id") == _player.held_two_handed.get_instance_id():
			var prop := _player.release_two_handed()
			prop.reparent(self, true)
			prop.global_transform = _player.compute_drop_transform(0.9, 0)
			prop.set_carried_state(false)
			_restore_stowed_hands()


func _lift(prop: Node3D) -> void:
	if not prop.is_carryable():
		return
	_prepare_hands_for_two_handed()
	if _inventory.add_item_to_container(HAND, prop.make_inventory_item()).is_empty():
		_restore_stowed_hands()
		runtime.toast("请先腾出双手")
		return
	prop.set_carried_state(true)
	_player.hold_two_handed(prop)


func _forward() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _player.yaw)


func _climb(ladder: Ladder) -> void:
	if ladder.is_transitioning():
		runtime.toast("等待梯子展开")
	elif _player.mount_interactive_prop(ladder):
		_player.global_position = ladder.get_climb_position_at(ladder.get_climb_progress())
		_player.velocity = Vector3.ZERO


func _fold(ladder: Ladder) -> void:
	if ladder.is_climbing() or ladder.is_transitioning():
		return
	if ladder.is_passable_bridge():
		var at := ladder.to_local(_player.global_position)
		if at.z < -0.3 and at.z > -ladder.get_deployed_length() + 0.3 and absf(at.x) < 0.46:
			runtime.toast("先走到岸上，再收梯")
			return
	# Check both hands while the bridge still supports anything on the crossing.
	if not _inventory.can_prepare_hands_for_two_handed().ok:
		runtime.toast("先解锁手中物品或腾出双手，再收梯")
		return
	if ladder.stow_and_fold(true).ok:
		_lift(ladder)


func deploy_carried_ladder() -> void:
	var ladder := _player.held_two_handed as Ladder
	if not is_instance_valid(ladder):
		return
	if _player.is_hand_item_locked():
		runtime.toast("梯子已锁定，在背包中指向梯子按 L 解锁")
		return
	var exclude: Array[RID] = [_player.get_rid()]
	var plan := ladder.plan_deployment(_player.global_position, _forward(), exclude, true, true)
	if not plan.ok:
		runtime.toast(deployment_hint(plan))
		return
	_player.release_two_handed()
	ladder.reparent(self, true)
	if not ladder.apply_deployment(plan, false, exclude).ok:
		ladder.set_carried_state(true)
		_player.hold_two_handed(ladder)
		return
	_inventory.remove_item(HAND)
	_restore_stowed_hands()
	runtime.toast("过桥后按 R 收梯" if ladder.is_passable_bridge() else "按 E 攀爬，W 上行，S 下行")


func deployment_hint(plan: Dictionary) -> String:
	return Ladder.deployment_hint(plan)
