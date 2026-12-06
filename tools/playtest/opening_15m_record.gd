extends SceneTree
## Windowed recorder for the Opening15m AI playthrough (use with Godot Movie Maker).
## Usage:
##   godot --path . --write-movie out.avi --fixed-fps 30 --resolution 1280x720 \
##         -s res://tools/playtest/opening_15m_record.gd -- --seed=1003 --speed=4 [--max-sec=60]
## Pass --no-boxes to hide the debug boxes. Adds debug-visible boxes for the otherwise invisible vision markers and a HUD overlay.

const LevelScript := preload("res://levels/opening_15m/Opening15mLevel.gd")
const PilotScript := preload("res://tools/playtest/Opening15mPilot.gd")

const TAG_COLORS := {
	"gas_lamp": Color(0.2, 1.0, 0.8), "copper_pipe": Color(0.85, 0.5, 0.2), "warm_tile": Color(1.0, 0.6, 0.2),
	"companion_hale": Color(0.3, 0.6, 1.0), "i04_stranger": Color(0.7, 0.2, 0.9), "foucault_pendulum": Color(1.0, 1.0, 0.4),
	"brouwer_pin": Color(1.0, 0.3, 0.3), "t01_gate": Color(0.4, 1.0, 0.4), "t01_exit_gate": Color(0.4, 1.0, 0.4),
	"relay_seal_1": Color(1.0, 0.9, 0.2), "relay_seal_2": Color(1.0, 0.9, 0.2), "s05_lift": Color(0.6, 0.6, 1.0),
}

var run_seed := 1003
var time_scale := 4.0
var max_sec := 0.0
var show_boxes := true
var lvl
var hud: Label

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			run_seed = int(a.substr(7))
		elif a.begins_with("--speed="):
			time_scale = clampf(float(a.substr(8)), 1.0, 20.0)
		elif a == "--no-boxes":
			show_boxes = false
		elif a.begins_with("--max-sec="):
			max_sec = float(a.substr(10))
	_run.call_deferred()

func _run() -> void:
	Engine.physics_ticks_per_second = 20
	Engine.max_physics_steps_per_frame = 16
	Engine.time_scale = time_scale

	lvl = LevelScript.new()
	lvl.run_seed = run_seed
	root.add_child(lvl)
	await physics_frame
	await physics_frame

	if show_boxes:
		_add_debug_markers()
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	hud = Label.new()
	hud.position = Vector2(16, 12)
	hud.add_theme_font_size_override("font_size", 22)
	hud.add_theme_color_override("font_color", Color(1, 1, 0.85))
	hud.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	hud.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud)

	var pilot := PilotScript.new()
	pilot.setup(lvl, run_seed)
	lvl.add_child(pilot)

	var wall_start := Time.get_ticks_msec()
	var tail := 0.0
	while true:
		await process_frame
		var s = lvl.sim
		_update_hud(s, pilot)
		if show_boxes:
			_recolor_markers()
		if s.finished:
			tail += 1.0
			if tail > 90.0:
				break
		if max_sec > 0.0 and s.sim_time >= max_sec:
			break
		if (Time.get_ticks_msec() - wall_start) / 1000.0 > 7200.0:
			break
	var s2 = lvl.sim
	print("RECORD_DONE won=%s reason=%s sim=%.1f phase=%s" % [s2.won, s2.fail_reason, s2.sim_time, pilot._plan_phase])
	quit(0)

func _add_debug_markers() -> void:
	for id in lvl.vision_nodes:
		var body: StaticBody3D = lvl.vision_nodes[id]
		var cs: CollisionShape3D = body.get_child(0)
		var sz: Vector3 = (cs.shape as BoxShape3D).size
		var mi := MeshInstance3D.new()
		mi.name = "DebugVis"
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = TAG_COLORS.get(str(body.get_meta("vision_tag")), Color(0.8, 0.8, 0.8))
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = 0.55
		mi.material_override = m
		body.add_child(mi)

func _recolor_markers() -> void:
	for id in lvl.vision_nodes:
		var body: StaticBody3D = lvl.vision_nodes[id]
		var st := str(body.get_meta("vision_state"))
		var mi := body.get_node_or_null("DebugVis") as MeshInstance3D
		if mi == null:
			continue
		var m := mi.material_override as StandardMaterial3D
		var a := 0.55
		if st in ["collected", "done", "returned", "anchored", "anchored_open", "read", "signed", "persuaded", "transcribed", "broken"]:
			a = 0.12
		elif st in ["double_tick", "shift_active", "imminent", "blank_dots", "phase_locked", "locked"]:
			m.albedo_color = Color(1.0, 0.2, 0.2, 0.8)
			continue
		m.albedo_color.a = a

func _update_hud(s, pilot) -> void:
	var t := int(s.sim_time)
	var lines := PackedStringArray()
	lines.append("AI 3-ray pilot | seed %d | x%.0f | game time %02d:%02d" % [run_seed, time_scale, t / 60, t % 60])
	lines.append("room: %s | plan: %s | action: %s" % [s.current_room, pilot._plan_phase, s.busy_action if s.busy_action != "" else "-"])
	lines.append("HP %.0f  Warmth %.0f  Sanity %.0f  Deficit %d  Coins %d  Bandages %d" % [s.hp, s.warmth, s.sanity, s.causal_deficit, s.copper_coins, s.bandages])
	var done := PackedStringArray()
	for pair in [["notice", s.read_notice], ["304page", s.has_304_page], ["hale", s.hale_persuaded], ["boot", s.boot_returned], ["seal1", s.seal_1_dining], ["seal2", s.seal_2_archive], ["telegraph", s.telegraph_sent], ["tally/lift", s.tally_waiting or s.used_lift_shortcut], ["watch", s.watch_calibrated], ["symmetry", s.symmetry_broken], ["checkout", s.checkout_done], ["ledger", s.ledger_signed]]:
		done.append(("[x]" if pair[1] else "[ ]") + pair[0])
	lines.append(" ".join(done))
	if s.finished:
		lines.append("RESULT: %s %s" % ["CLEARED" if s.won else "FAILED", s.fail_reason])
	hud.text = "\n".join(lines)
