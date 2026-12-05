extends SceneTree
## Endurance playtest of one liminal_64 structure scene (tools only; batch driver: liminal_soak.py).
##   Godot --headless --audio-driver Dummy --path . --fixed-fps 60 -s res://tools/playtest/liminal_soak.gd -- \
##     --scene=res://levels/liminal_64/batch_01/f01/f01_var_a_canonical.tscn --persona=wanderer --seed=3 \
##     --out=.runtime/liminal_soak/one --max-seconds=300
## User args: --scene=<res path>  --persona=<wanderer|tourist|chaos>  --seed=N  --out=<dir>
##            --max-seconds=<game seconds>  --no-autosave
## Writes <out>/soak.json (contract in tools/playtest/README.md) and prints a last line
##   SOAK_DONE scene=<id> seed=N persona=<p> verdict=<v> seconds=<game s>
## The file is also written every 60 game seconds (partial=true) so a killed long run keeps its data.

const Walker := preload("res://tools/playtest/LiminalWalker.gd")
const PERSONAS := ["wanderer", "tourist", "chaos"]

var scene_path := ""
var persona := "wanderer"
var seed_value := 1
var out_dir := ".runtime/liminal_soak/one"
var max_seconds := 300.0
var autosave := true
var walker
var _t0_ms := 0
var _wall_deadline_ms := 0
var _next_autosave := 60.0
var _done := false

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene_path = a.get_slice("=", 1)
		elif a.begins_with("--persona="):
			persona = a.get_slice("=", 1)
		elif a.begins_with("--seed="):
			seed_value = int(a.get_slice("=", 1))
		elif a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--max-seconds="):
			max_seconds = float(a.get_slice("=", 1))
		elif a == "--no-autosave":
			autosave = false
	_t0_ms = Time.get_ticks_msec()
	_wall_deadline_ms = _t0_ms + int((max_seconds * 3.0 + 240.0) * 1000.0)
	if not PERSONAS.has(persona):
		push_error("unknown persona %s (have %s)" % [persona, str(PERSONAS)])
		quit(2)
		return
	run.call_deferred()

func _scene_id() -> String:
	return scene_path.get_file().get_basename()

func _info() -> Dictionary:
	var id := _scene_id()
	var m := RegEx.create_from_string("^(f\\d+)_(?:var_)?(.*)$").search(id)
	return {"scene": scene_path, "scene_id": id, "structure": m.get_string(1) if m else id,
		"variant": m.get_string(2) if m else "", "seed": seed_value, "persona": persona}

func _process(_dt: float) -> bool:
	if _done:
		return false
	if Time.get_ticks_msec() > _wall_deadline_ms:
		push_error("SOAK_TIMEOUT wall clock")
		_write(true, "error", "wall-clock guard fired")
		print("SOAK_DONE scene=%s seed=%d persona=%s verdict=error seconds=%.1f" % [_scene_id(), seed_value, persona, walker.t if walker else 0.0])
		_done = true
		quit(3)
		return true
	if walker != null and autosave and walker.running and walker.t >= _next_autosave:
		_next_autosave = walker.t + 60.0
		_write(true)
	return false

func run() -> void:
	var t_load := Time.get_ticks_usec()
	var ps := load(scene_path) as PackedScene if scene_path != "" and ResourceLoader.exists(scene_path) else null
	var inst: Node3D = ps.instantiate() as Node3D if ps != null else null
	if inst == null:
		_write(false, "load_fail", "cannot load or instantiate %s" % scene_path)
		print("SOAK_DONE scene=%s seed=%d persona=%s verdict=load_fail seconds=0" % [_scene_id(), seed_value, persona])
		_done = true
		quit(0)
		return
	root.add_child(inst)
	for i in 3:
		await physics_frame
	walker = Walker.new()
	walker.name = "LiminalWalker"
	walker.setup(inst, persona, seed_value, max_seconds, _scene_id())
	root.add_child(walker)
	await walker.start()
	walker.load_s = float(Time.get_ticks_usec() - t_load) / 1e6
	await walker.finished
	_write(false)
	var rep: Dictionary = walker.report()
	print("SOAK_DONE scene=%s seed=%d persona=%s verdict=%s seconds=%.1f" % [_scene_id(), seed_value, persona, rep.verdict, walker.t])
	_done = true
	quit(0)

func _write(partial: bool, override_verdict := "", note := "") -> void:
	var data: Dictionary = _info()
	if walker != null:
		walker.partial = partial
		data.merge(walker.report())
	else:
		data.merge({"game_seconds": 0.0, "frames": 0, "partial": partial, "verdict": "ok", "events": [], "counters": {}, "coverage": {}, "reach": {}, "perf": {}, "track": []})
	if override_verdict != "":
		data["verdict"] = override_verdict
		(data["events"] as Array).append({"t": data.game_seconds, "kind": override_verdict, "severity": "bad", "pos": [0, 0, 0], "detail": note})
	data["perf"]["wall_s"] = snappedf(float(Time.get_ticks_msec() - _t0_ms) / 1000.0, 0.1)
	var dir := ProjectSettings.globalize_path(out_dir) if out_dir.begins_with("res://") else out_dir
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join("soak.json"), FileAccess.WRITE)
	if f == null:
		push_error("cannot write soak.json in %s" % dir)
		return
	f.store_string(JSON.stringify(data))
	f.close()
