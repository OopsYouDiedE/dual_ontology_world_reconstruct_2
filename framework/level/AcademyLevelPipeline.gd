extends RefCounted
class_name AcademyLevelPipeline
## Single unified level construction & capability pipeline for ALL current and future levels
## in The Sleeping Academy (Public Hall, Campaign Rooms, Expedition-01, and Chapters 2+).
##
## Everything (rendering, camera feel, keybinds, dual-mode 3-state interaction UI,
## bottom subtitle dialogue, and teammate orders through the same interaction HUD with Q to call
## the nearest teammate) is unified by default.
## Only explicit level-specific exceptions (e.g. `allow_jump = false` in Public Hall)
## are declared in the level capability profile.

const Stage := preload("res://framework/rendering/AcademyStage.gd")
const UnifiedInput := preload("res://framework/level/AcademyUnifiedInput.gd")
const DualHud := preload("res://framework/ui/DualModeInteractionHud.gd")
const DialoguePresenter := preload("res://framework/ui/UnifiedDialoguePresenter.gd")

static func capabilities_hall() -> Dictionary:
	return {
		"level_kind": "hall",
		"is_safe_hub": true,
		"allow_jump": false,         # Explicit exception: cannot jump inside Public Hall
		"allow_lamp": false,         # Explicit exception: lit safe hub
		"allow_stomp": false,        # Explicit exception: safe hub
		"allow_teammate_call": true, # Q calls the nearest teammate into the interaction HUD
		"allow_dialogue_captions": true,
		"allow_dual_interaction_ui": true,
		"attach_ink": true,
		"attach_essence": true,
		"render_look": "",           # a level's own AcademyLook (.tres); "" = shared stage look
	}

static func capabilities_campaign_room() -> Dictionary:
	return {
		"level_kind": "campaign_room",
		"is_safe_hub": false,
		"allow_jump": false,
		"allow_lamp": false,
		"allow_stomp": false,
		"allow_teammate_call": true,
		"allow_dialogue_captions": true,
		"allow_dual_interaction_ui": true,
		"attach_ink": true,
		"attach_essence": true,
		"render_look": "",           # a level's own AcademyLook (.tres); "" = shared stage look
	}

static func capabilities_expedition() -> Dictionary:
	return {
		"level_kind": "expedition",
		"is_safe_hub": false,
		"allow_jump": true,
		"allow_lamp": true,
		"allow_stomp": true,
		"allow_teammate_call": true,
		"allow_dialogue_captions": true,
		"allow_dual_interaction_ui": true,
		"attach_ink": true,
		"attach_essence": true,
		"render_look": "",           # a level's own AcademyLook (.tres); "" = shared stage look
	}

## Known level kinds. Every level declares one of these (plus explicit overrides) — never a hand-made dict.
static func capabilities_for(level_kind: String, overrides := {}) -> Dictionary:
	var base: Dictionary
	match level_kind:
		"hall": base = capabilities_hall()
		"campaign_room": base = capabilities_campaign_room()
		_: base = capabilities_expedition()
	return with_overrides(base, overrides)

## Explicit, auditable per-level exceptions on top of a standard profile.
static func with_overrides(base: Dictionary, overrides: Dictionary) -> Dictionary:
	var caps := base.duplicate(true)
	for k in overrides:
		if not caps.has(k):
			push_error("AcademyLevelPipeline: unknown capability '%s' (declare it in the standard profiles first)" % k)
			continue
		caps[k] = overrides[k]
	return caps

## Unified viewport & rendering stage bootstrap (environment, MSAA/shadows, ink, essence post).
## The ONLY sanctioned way a level gets its render stage. `attach_parent` receives the
## post-process meshes when the viewport itself is busy (e.g. the root window during _ready).
static func bootstrap_viewport(vp: Viewport, world_env: WorldEnvironment, capabilities: Dictionary, attach_parent: Node = null) -> Dictionary:
	return Stage.apply_to_viewport(
		vp,
		world_env,
		bool(capabilities.get("attach_ink", true)),
		bool(capabilities.get("attach_essence", false)),
		attach_parent,
		str(capabilities.get("render_look", ""))
	)

## Unified UI and dialogue stack bootstrap (teammates are interaction groups in the same HUD).
## Internal to AcademyLevelRuntime.install(): levels must install the runtime instead.
static func bootstrap_ui_stack(owner: Node, ui_parent: Node, capabilities: Dictionary, mode_pill_y := 62.0, caption_bottom := -96.0) -> Dictionary:
	UnifiedInput.ensure_default_actions()
	var stack := {
		"capabilities": capabilities.duplicate(true),
		"dual_ui": null,
		"dialogue": null,
	}
	if bool(capabilities.get("allow_dual_interaction_ui", true)):
		var hud := DualHud.new()
		hud.mode_pill_y = mode_pill_y
		ui_parent.add_child(hud)
		stack.dual_ui = hud
	if bool(capabilities.get("allow_dialogue_captions", true)):
		var dlg := DialoguePresenter.new()
		owner.add_child(dlg)
		dlg.setup(ui_parent, caption_bottom)
		stack.dialogue = dlg
	return stack
