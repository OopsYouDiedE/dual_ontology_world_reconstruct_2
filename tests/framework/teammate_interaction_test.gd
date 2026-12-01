extends SceneTree
## Teammates use the object interaction contract (framework/interaction/TeammateInteractable):
## one HUD group per teammate whose hotspots are his current orders (parts on his body), larger
## distances and aim cone, urgent orders force-select, Q (summon) force-selects, pointed orders
## publish a "send him here" target group, activation reaches the provider and the director.
##   Godot --headless --path . -s res://tests/framework/teammate_interaction_test.gd

const Teammate := preload("res://framework/interaction/TeammateInteractable.gd")
const Director := preload("res://framework/interaction/AcademyInteractionDirector.gd")
const Schema := preload("res://framework/interaction/AcademyInteractionSchema.gd")
const Runtime := preload("res://framework/level/AcademyLevelRuntime.gd")
const Pipeline := preload("res://framework/level/AcademyLevelPipeline.gd")

var failed := 0
var received: Array = []
var urgent := false

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

class Mate extends Node3D:
	var test
	func teammate_orders() -> Array:
		if test.urgent:
			return [{"id": "stop", "verb_zh": "停下！", "verb_en": "Stop!", "part": "hand", "urgent": true}]
		return [
			{"id": "follow", "verb_zh": "跟随我", "verb_en": "Follow me", "part": "shoulder"},
			{"id": "go_here", "verb_zh": "去那里", "verb_en": "Go there", "part": "body", "needs_point": true},
			{"id": "ask", "verb_zh": "问他", "verb_en": "Ask", "part": "head"},
		]
	func on_teammate_order(id: String, ctx: Dictionary) -> void:
		test.received.append([id, ctx])

func run() -> void:
	var host := Node3D.new()
	root.add_child(host)
	var ui := CanvasLayer.new()
	host.add_child(ui)
	var rt := Runtime.install(host, ui, Pipeline.capabilities_for("expedition"))
	var cam := Camera3D.new()
	host.add_child(cam)
	cam.global_position = Vector3(0, 1.6, 6)
	cam.look_at(Vector3(0, 0, 0))
	cam.current = true
	rt.set_view_provider(func(): return {"camera": cam, "rect": Rect2(0, 0, 1280, 720), "vp_size": Vector2(1280, 720), "player_pos": Vector3(0, 0, 6), "can_show": true})
	var mate := Mate.new()
	mate.test = self
	mate.name = "Hale"
	host.add_child(mate)
	var t := Teammate.new()
	t.interactable_id = "hale"
	t.title_zh = "霍铎"
	t.title_en = "Hale"
	mate.add_child(t)
	await process_frame
	var groups := rt.interactions.collect()
	var g: Dictionary = groups.filter(func(x): return x.id == "hale")[0] if groups.any(func(x): return x.id == "hale") else {}
	check(not g.is_empty() and Schema.validate_groups(groups).is_empty(), "the teammate is a valid interaction group (%s)" % str(Schema.validate_groups(groups)))
	check(g.hotspots.size() == 3 and g.hotspots.map(func(h): return h.order_id) == ["follow", "go_here", "ask"], "his orders are the group's hotspots")
	check(float(g.dist_selected) == 6.0 and float(g.dist_potential) == 14.0 and float(g.aim_half_angle) > 24.0, "teammate distances 6 / 9 / 14 m and a wider aim cone")
	var head: Vector3 = g.hotspots[2].world_pos
	var shoulder: Vector3 = g.hotspots[0].world_pos
	check(head.y > shoulder.y and head.y > 1.5, "Detroit: hotspots sit on body parts (head above shoulder)")
	check(not bool(g.force_selected), "not selected unless aimed at or summoned")
	# Q: call the nearest teammate.
	var q := InputEventKey.new()
	q.physical_keycode = KEY_Q
	q.pressed = true
	check(rt.handle_input(q) and t.summoned(), "Q calls him: his group is force-selected")
	rt.interactions.refresh()
	check(rt.interaction_snapshot().cplus_focus_group == "hale", "the HUD focuses his group")
	# Activation goes to the provider (and to the level as teammate:<id>).
	var level_actions := []
	rt.interactions.action_requested.connect(func(a, _c): level_actions.append(a))
	g.hotspots[0].callback.call()
	check(received.size() == 1 and received[0][0] == "follow" and level_actions == ["teammate:follow"], "E on a hotspot runs the order (provider + level action)")
	# Pointed order: choose a place.
	g.hotspots[1].callback.call()
	check(rt.is_pointing() and received.size() == 1, "'Go there' switches to choosing a place (no order yet)")
	rt.interactions.refresh()
	var target := rt.interactions.last_groups().filter(func(x): return x.id == "hale.target")
	check(target.size() == 1 and bool(target[0].force_selected), "a 'send him here' target group appears at the aim point")
	target[0].hotspots[0].callback.call()
	check(received.size() == 2 and received[1][0] == "go_here" and received[1][1].point is Vector3 and not rt.is_pointing(), "E on the target sends him there (point %s)" % str(received[1][1].get("point")))
	g.hotspots[1].callback.call()
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	check(rt.handle_input(esc) and not rt.is_pointing(), "Esc cancels choosing a place")
	# Urgent order force-selects.
	urgent = true
	t._summoned_until = 0.0
	g = rt.interactions.collect().filter(func(x): return x.id == "hale")[0]
	check(g.hotspots.size() == 1 and bool(g.force_selected) and bool(g.hotspots[0].force_selected), "an urgent order (Stop!) force-selects his group wherever you look")
	print("teammate_interaction_test: %d failed" % failed)
	quit(1 if failed > 0 else 0)
