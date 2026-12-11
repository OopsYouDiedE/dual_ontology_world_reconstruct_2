extends Node
class_name AcademyLevelRuntime
## THE single runtime composition root every level installs (Public Hall, campaign rooms,
## Expedition-01, AcademyLevelBase levels, and every future level).
##
##   var rt := AcademyLevelRuntime.install(self, ui_parent, AcademyLevelPipeline.capabilities_hall())
##   rt.set_view_provider(func(): return {camera=..., rect=..., vp_size=..., player_pos=..., can_show=...})
##   rt.interactions.register_provider("hall", _hall_groups)      # or place AcademyInteractable nodes
##   teammates: put a TeammateInteractable under each teammate node (orders = hotspots)
##   func _input(e): if rt.handle_input(e): get_viewport().set_input_as_handled()
##
## Layering (each layer only knows the one below it):
##   level logic ─▶ AcademyLevelRuntime ─▶ { AcademyInteractionDirector ─▶ DualModeInteractionHud,
##                                            UnifiedDialoguePresenter }
## Teammates are not a separate UI: each one is a TeammateInteractable group in the same HUD;
## Q only calls the nearest one up (force-selects his group).
##   rendering   ─▶ AcademyLevelPipeline.bootstrap_viewport ─▶ AcademyStage (env / ink / essence)
## Levels must not instantiate those UI nodes or render passes themselves; the architecture
## audit (AcademyArchitectureAudit) fails CI when they do.

const LevelPipeline := preload("res://framework/level/AcademyLevelPipeline.gd")
const Director := preload("res://framework/interaction/AcademyInteractionDirector.gd")
const Schema := preload("res://framework/interaction/AcademyInteractionSchema.gd")
const Teammate := preload("res://framework/interaction/TeammateInteractable.gd")
const R18n := preload("res://framework/ui/R18n.gd")

## Q found a teammate to call (or none: teammate == null).
signal teammate_called(teammate: Node)

const NODE_NAME := "AcademyLevelRuntime"

var capabilities: Dictionary = {}
var dual_ui        # DualModeInteractionHud (presenter only)
var dialogue       # UnifiedDialoguePresenter
var interactions: AcademyInteractionDirector

## Install (or fetch the already installed) runtime on `host`.
## opts: mode_pill_y (float), caption_bottom (float), auto_refresh (bool),
##       caption_auto_advance (bool; false when the host advances captions itself)
static func install(host: Node, ui_parent: Node, caps: Dictionary, opts := {}) -> AcademyLevelRuntime:
	var existing := host.get_node_or_null(NODE_NAME) as AcademyLevelRuntime
	if existing != null:
		existing.set_capabilities(caps)
		return existing
	var rt := AcademyLevelRuntime.new()
	rt.name = NODE_NAME
	host.add_child(rt)
	rt._build(host, ui_parent, caps, opts)
	return rt

static func find(host: Node) -> AcademyLevelRuntime:
	return host.get_node_or_null(NODE_NAME) as AcademyLevelRuntime if host != null else null

func _build(host: Node, ui_parent: Node, caps: Dictionary, opts: Dictionary) -> void:
	capabilities = caps.duplicate(true)
	var stack := LevelPipeline.bootstrap_ui_stack(self, ui_parent, capabilities,
		float(opts.get("mode_pill_y", 62.0)), float(opts.get("caption_bottom", -96.0)))
	dual_ui = stack.dual_ui
	dialogue = stack.dialogue
	if is_instance_valid(dialogue) and opts.has("caption_auto_advance"):
		dialogue.auto_advance = bool(opts.caption_auto_advance)
	interactions = Director.new()
	interactions.name = "InteractionDirector"
	interactions.presenter = dual_ui
	interactions.auto_refresh = bool(opts.get("auto_refresh", true)) and dual_ui != null
	interactions.add_scan_root(host)
	add_child(interactions)

func set_capabilities(caps: Dictionary) -> void:
	capabilities = caps.duplicate(true)

func allows(capability: String, default_value := false) -> bool:
	return bool(capabilities.get(capability, default_value))

func set_view_provider(provider: Callable) -> void:
	interactions.view_provider = provider

func refresh_interactions() -> void:
	interactions.refresh()

## True while a pointed teammate order waits for its place.
func is_pointing() -> bool:
	return Teammate.current_pointing() != null

## Q: call the nearest teammate (his orders come up in the HUD). Returns the teammate or null.
func call_teammate() -> Node:
	var best: Node = null
	var best_d := INF
	var pos: Vector3 = interactions.view().get("player_pos", Vector3.ZERO)
	for t in interactions.teammates():
		if not t.enabled or not t.is_visible_in_tree() or t.orders().is_empty():
			continue
		var d: float = t.global_position.distance_to(pos)
		if d < best_d:
			best_d = d
			best = t
	if best != null:
		best.summon()
		interactions.refresh()
	teammate_called.emit(best)
	return best

func is_interaction_active() -> bool:
	return is_instance_valid(dual_ui) and dual_ui.active_enabled

## Unified input routing: Q calls a teammate (Esc / Q cancels choosing a place), then the
## interaction UI (E / V / 1-4 / mouse wheel). Returns true when consumed.
func handle_input(event: InputEvent, allow_interact := true) -> bool:
	var guard := get_tree().root.get_node_or_null("WindowFocusMouseGuard") if is_inside_tree() else null
	if guard != null and bool(guard.call("has_modal")):
		return false
	if event is InputEventKey and event.pressed and not event.echo:
		var code := (event as InputEventKey).physical_keycode
		if code in [KEY_ESCAPE, KEY_Q] and Teammate.cancel_pointing():
			toast(R18n.pick("已取消", "Cancelled"), 1.2)
			return true
		if code == KEY_Q and allows("allow_teammate_call", true):
			if call_teammate() == null:
				toast(R18n.pick("附近没有队友", "No teammate nearby"), 1.6)
			return true
	if is_instance_valid(dual_ui) and dual_ui.active_enabled:
		return dual_ui.handle_input(event, allow_interact)
	return false

func toggle_ui_mode() -> void:
	if is_instance_valid(dual_ui):
		dual_ui.toggle_mode()

func toast(text: String, duration := 2.4) -> void:
	if is_instance_valid(dual_ui):
		dual_ui.show_toast(text, duration)

func say(id: String, speaker: String, text: String, voice_profile := "resident") -> void:
	if is_instance_valid(dialogue):
		dialogue.say(id, speaker, text, voice_profile)

func thought(id: String, text: String) -> void:
	if is_instance_valid(dialogue):
		dialogue.thought(id, text)

func interaction_snapshot() -> Dictionary:
	var snap: Dictionary = dual_ui.get_state_snapshot() if is_instance_valid(dual_ui) else {}
	snap["capabilities"] = capabilities.duplicate()
	snap["group_ids"] = interactions.last_groups().map(func(g): return str(g.get("id", "")))
	return snap
