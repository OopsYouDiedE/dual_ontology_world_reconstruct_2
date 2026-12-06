extends SceneTree
## Headless single-seed runner for the 15-minute standard opening level (Opening15mLevel + Opening15mPilot).
## Usage:
##   godot --headless --path . -s res://tools/playtest/opening_15m_run.gd -- --seed=101 --speed=20

const ScenePath := "res://levels/opening_15m/opening_15m_structure.tscn"
const PilotScript := preload("res://tools/playtest/Opening15mPilot.gd")

var run_seed := 101
var time_scale := 20.0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			run_seed = int(a.substr(7))
		elif a.begins_with("--speed="):
			time_scale = clampf(float(a.substr(8)), 1.0, 40.0)
	_run.call_deferred()

func _run() -> void:
	Engine.physics_ticks_per_second = 20
	Engine.max_physics_steps_per_frame = 12
	Engine.time_scale = time_scale

	var structure := (load(ScenePath) as PackedScene).instantiate()
	var lvl = structure.get_node("Level")
	lvl.run_seed = run_seed
	root.add_child(structure)
	await physics_frame
	await physics_frame

	var pilot := PilotScript.new()
	pilot.setup(lvl, run_seed)
	lvl.add_child(pilot)

	var max_wall_sec := 120.0
	var start_ms := Time.get_ticks_msec()
	while not lvl.sim.finished:
		await physics_frame
		if (Time.get_ticks_msec() - start_ms) / 1000.0 > max_wall_sec:
			lvl.sim._fail("wall_timeout")
			break

	var sim = lvl.sim
	var result := {
		"seed": run_seed,
		"won": sim.won,
		"fail_reason": sim.fail_reason,
		"sim_time_sec": snappedf(sim.sim_time, 0.1),
		"has_loss": sim.has_loss(),
		"loss_reasons": sim.loss_reasons,
		"hp": snappedf(sim.hp, 0.1),
		"warmth": snappedf(sim.warmth, 0.1),
		"sanity": snappedf(sim.sanity, 0.1),
		"causal_deficit": sim.causal_deficit,
		"ray_hits": pilot._ray_hits_total,
		"events": sim.events_count,
		"audit_ok": lvl.audit_report.ok,
		"phase": pilot._plan_phase,
		"room": sim.current_room,
		"south_route": pilot._chosen_south_route,
		"spiral": pilot._use_spiral,
		"russell": pilot._use_russell,
	}
	print("RUN_JSON " + JSON.stringify(result))
	structure.queue_free()
	await process_frame
	quit(0)
