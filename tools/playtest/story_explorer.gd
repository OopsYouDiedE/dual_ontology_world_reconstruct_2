extends SceneTree
## Track A: Zero-render combinatorial narrative explorer for AcademyStoryScript.gd.
## Runs in a single headless Godot process (~1 s, zero 3D scenes) using live-variable state
## signatures and discrete clock milestones to explore reachable narrative combinations, detect
## dead cues / unread variables / ON-after cycles, and emit minimal counterexample traces for
## narrative redlines.
##
## Usage:
##   godot --headless --audio-driver Dummy --path . -s res://tools/playtest/story_explorer.gd [-- --scene=public_hall --max-states=3000 --out=.runtime/story_explore.json]

const StoryScript := preload("res://gameplay/screenplay/AcademyStoryScript.gd")
const LevelAudit := preload("res://framework/level/AcademyLevelAudit.gd")

const CLOCK_MILESTONES := [218.0, 225.0, 230.0, 234.0, 240.0, 241.0] # 03:38, 03:45, 03:50, 03:54, 04:00, 04:01

func _initialize() -> void:
	var scene_id := "public_hall"
	var max_states := 2500
	var out_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			scene_id = arg.trim_prefix("--scene=")
		elif arg.begins_with("--max-states="):
			max_states = maxi(100, int(arg.trim_prefix("--max-states=")))
		elif arg.begins_with("--out="):
			out_path = arg.trim_prefix("--out=")

	var t0 := Time.get_ticks_msec()
	var eng := StoryScript.engine()
	if not eng.book.errors.is_empty():
		printerr("STORY_EXPLORER COMPILE ERRORS: ", eng.book.errors)
		quit(1)
		return

	var static_info := _static_audit(eng.book, scene_id)
	var explore := _explore_bfs(eng.book, scene_id, static_info, max_states)
	var wall_ms := Time.get_ticks_msec() - t0

	var report := {
		"scene": scene_id,
		"wall_ms": wall_ms,
		"static": static_info,
		"explored_states": explore.states,
		"explored_edges": explore.edges,
		"truncated": explore.truncated,
		"reachable_cues": explore.cue_hits.keys(),
		"unreachable_cues": explore.unreachable_cues,
		"cue_hit_counts": explore.cue_hits,
		"door_open_states": explore.door_open_count,
		"redlines": explore.redlines,
	}

	print("STORY_EXPLORER scene=%s wall_ms=%d states=%d edges=%d truncated=%s" % [
		scene_id, wall_ms, explore.states, explore.edges, str(explore.truncated)])
	print("  cues: %d/%d reachable (%d unreachable)" % [
		explore.cue_hits.size(), static_info.scene_cue_count, explore.unreachable_cues.size()])
	if not explore.unreachable_cues.is_empty():
		print("  unreachable_cues: %s" % str(explore.unreachable_cues))
	if not static_info.unread_vars.is_empty():
		print("  unread_vars: %s" % str(static_info.unread_vars))
	if not static_info.after_cycles.is_empty():
		print("  after_cycles: %s" % str(static_info.after_cycles))
	if not static_info.firewall_issues.is_empty():
		print("  firewall_issues: %s" % str(static_info.firewall_issues))
	print("  door_open_paths=%d redlines=%d" % [explore.door_open_count, explore.redlines.size()])
	for r in explore.redlines:
		print("  REDLINE [%s] %s | trace=%s" % [r.rule, r.detail, " -> ".join(r.trace)])

	if out_path != "":
		var abs_out := ProjectSettings.globalize_path(out_path) if out_path.begins_with("res://") else out_path
		var dir_path := abs_out.get_base_dir()
		if dir_path != "":
			DirAccess.make_dir_recursive_absolute(dir_path)
		var f := FileAccess.open(abs_out, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(report, "\t"))
			f.close()
			print("  wrote: %s" % abs_out)

	quit(0 if static_info.after_cycles.is_empty() and static_info.firewall_issues.is_empty() else 1)


func _static_audit(book: StoryBook, scene_id: String) -> Dictionary:
	var read_vars := {}
	var seen_refs := {}
	var after_edges := {}
	var scene_cues: Array = []
	var texts: PackedStringArray = PackedStringArray()

	for sp_id in book.speakers:
		var alias: Dictionary = book.speakers[sp_id].get("alias", {})
		if not alias.is_empty() and alias.has("until"):
			read_vars[str(alias.until)] = true

	for c in book.cues:
		if c.scene == "" or c.scene == scene_id:
			scene_cues.append(c.id)
			if c.text_zh != "":
				texts.append(c.text_zh)
			if c.text_en != "":
				texts.append(c.text_en)
		for t in c.when_all:
			_collect_term_reads(t, read_vars, seen_refs)
		for trig_raw in c.on:
			var trig := str(trig_raw)
			if trig.begins_with("after "):
				var parent_id: String = trig.trim_prefix("after ").strip_edges()
				if not after_edges.has(parent_id):
					after_edges[parent_id] = []
				after_edges[parent_id].append(c.id)

	var unread_vars: Array = []
	for key in book.vars:
		if key.begins_with("story."):
			continue
		if not read_vars.has(key):
			unread_vars.append(key)
	unread_vars.sort()

	var live_vars: Array = []
	for key in read_vars:
		if key in ["story.scene_s", "story.quiet_s", "player.awake_s", "player.walk_s"]:
			continue
		if book.vars.has(key):
			live_vars.append(key)
	live_vars.sort()

	var seen_list: Array = seen_refs.keys()
	seen_list.sort()

	var cycles := _find_cycles(after_edges)
	var fw := LevelAudit.validate_manifest({"level_id": scene_id, "player_texts": texts})
	return {
		"total_cues": book.cues.size(),
		"scene_cue_count": scene_cues.size(),
		"scene_cues": scene_cues,
		"live_vars": live_vars,
		"seen_refs": seen_list,
		"unread_vars": unread_vars,
		"after_cycles": cycles,
		"firewall_issues": fw.get("issues", []),
	}


func _collect_term_reads(t: StoryTerm, read_vars: Dictionary, seen_refs: Dictionary) -> void:
	match t.kind:
		"var", "cmp":
			read_vars[t.key] = true
		"seen":
			seen_refs[t.key] = true
		"any":
			for sub in t.children:
				_collect_term_reads(sub, read_vars, seen_refs)


func _find_cycles(edges: Dictionary) -> Array:
	var color := {} # 0=white, 1=gray, 2=black
	var cycles: Array = []
	for start in edges:
		if int(color.get(start, 0)) != 0:
			continue
		_dfs_cycle(start, edges, color, [], cycles)
	return cycles


func _dfs_cycle(u: String, edges: Dictionary, color: Dictionary, stack: Array, cycles: Array) -> void:
	color[u] = 1
	stack.append(u)
	for v in edges.get(u, []):
		var c := int(color.get(v, 0))
		if c == 1:
			var idx := stack.find(v)
			if idx >= 0:
				cycles.append(" -> ".join(stack.slice(idx) + [v]))
		elif c == 0:
			_dfs_cycle(v, edges, color, stack, cycles)
	stack.pop_back()
	color[u] = 2


func _state_sig(eng: StoryEngine, live_vars: Array, seen_refs: Array, time_idx: int) -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append(str(time_idx))
	for k in live_vars:
		parts.append(str(eng.state.get_var(k)))
	for sid in seen_refs:
		parts.append("1" if eng.state.fired.has(sid) else "0")
	return "|".join(parts)


func _available_actions(eng: StoryEngine, time_idx: int) -> Array:
	var actions: Array = []
	# Discrete host-state milestones matching real player movement & time thresholds
	if not eng.state.fired.has("wake_where"):
		actions.append({"label": "event:wake", "kind": "event", "target": "wake"})
	if float(eng.get_var("player.awake_s")) < 5.0:
		actions.append({"label": "wait:awake_5s", "kind": "host", "target": "awake_5s"})
	if float(eng.get_var("player.walk_s")) < 8.0:
		actions.append({"label": "walk:8s", "kind": "host", "target": "walk_8s"})
	if not bool(eng.get_var("player.left_wing")):
		actions.append({"label": "enter:left_wing", "kind": "enter", "target": "left_wing"})
	elif not bool(eng.get_var("player.in_nave")):
		actions.append({"label": "enter:nave", "kind": "enter", "target": "nave"})

	# Collect only triggers that currently have at least one playable cue (reduces branching!)
	var seen_trig := {}
	for c in eng.book.cues:
		if c.scene != "" and c.scene != eng.state.scene:
			continue
		if not (c.repeat or not eng.state.fired.has(c.id)) or not c.holds(eng.state):
			continue
		for trig_raw in c.on:
			var trig := str(trig_raw)
			if trig == "tick" or trig.begins_with("after "):
				continue
			if seen_trig.has(trig):
				continue
			seen_trig[trig] = true
			var sp: int = trig.find(" ")
			var kind: String = trig if sp < 0 else trig.substr(0, sp)
			var target: String = "" if sp < 0 else trig.substr(sp + 1)
			if kind == "choice":
				actions.append({"label": "choice:" + c.id, "kind": "choice", "target": c.id})
				seen_trig.erase(trig) # allow each distinct choice cue
			elif kind in ["gaze", "interact", "event"]:
				if kind == "event" and target in ["scene_loaded", "wake"]:
					continue
				if kind == "event" and target in ["timing_success", "timing_fail"] and not bool(eng.get_var("pendulum.timing")):
					continue
				actions.append({"label": kind + ":" + target, "kind": kind, "target": target})

	if time_idx + 1 < CLOCK_MILESTONES.size():
		actions.append({"label": "clock:" + StoryTerm.minutes_to_hhmm(CLOCK_MILESTONES[time_idx + 1]), "kind": "clock", "target": str(time_idx + 1)})
	return actions


func _apply_action(eng: StoryEngine, act: Dictionary, time_idx: int) -> Dictionary:
	var hooks: Array = []
	var cb := func(h: String, _cid: String) -> void: hooks.append(h)
	eng.hook.connect(cb)
	var posts: Array = []
	var new_time_idx := time_idx
	eng.set_var("story.quiet_s", 10.0)
	match act.kind:
		"host":
			if act.target == "awake_5s":
				eng.set_var("story.scene_s", maxf(float(eng.get_var("story.scene_s")), 5.0))
				eng.set_var("player.awake_s", 5.0)
				posts = eng.fire("tick", "", false)
			elif act.target == "walk_8s":
				eng.set_var("player.walk_s", 8.0)
				posts = eng.fire("tick", "", false)
		"enter":
			if act.target == "left_wing":
				eng.set_var("player.left_wing", true)
			elif act.target == "nave":
				eng.set_var("player.in_nave", true)
			posts = eng.fire("enter", act.target, false)
		"clock":
			new_time_idx = int(act.target)
			eng.set_clock(CLOCK_MILESTONES[new_time_idx])
			posts = eng.fire("tick", "", false)
		"choice":
			posts = eng.choose(act.target)
		_:
			posts = eng.fire(act.kind, act.target, false)
			if act.kind == "interact" and act.target == "pendulum" and "start_timing" in hooks:
				eng.set_var("pendulum.timing", true)
			if act.kind == "event" and act.target == "timing_success":
				eng.set_var("pendulum.timing", false)
	eng.hook.disconnect(cb)
	return {"posts": posts, "hooks": hooks, "time_idx": new_time_idx}


func _explore_bfs(book: StoryBook, scene_id: String, static_info: Dictionary, max_states: int) -> Dictionary:
	var live_vars: Array = static_info.live_vars
	var seen_refs: Array = static_info.seen_refs

	var root_eng := StoryScript.engine()
	root_eng.load_scene(scene_id, true)
	root_eng.fire("event", "scene_loaded", false)

	var cue_hits := {}
	for cid in root_eng.state.fired:
		cue_hits[cid] = 1

	var root_sig := _state_sig(root_eng, live_vars, seen_refs, 0)
	var visited := {root_sig: true}
	var queue: Array = [{
		"vars": root_eng.state.vars.duplicate(true),
		"fired": root_eng.state.fired.duplicate(true),
		"clock": root_eng.state.clock_minutes,
		"time_idx": 0,
		"trace": [],
	}]

	var redlines: Array = []
	var redline_seen := {}
	var edges := 0
	var door_open_count := 0
	var head := 0
	var work_eng := StoryScript.engine()

	while head < queue.size() and visited.size() < max_states:
		var node: Dictionary = queue[head]
		head += 1

		work_eng.state.scene = scene_id
		work_eng.state.vars = node.vars.duplicate(true)
		work_eng.state.fired = node.fired.duplicate(true)
		work_eng.state.clock_minutes = float(node.clock)

		var actions := _available_actions(work_eng, int(node.time_idx))
		for act in actions:
			work_eng.state.scene = scene_id
			work_eng.state.vars = node.vars.duplicate(true)
			work_eng.state.fired = node.fired.duplicate(true)
			work_eng.state.clock_minutes = float(node.clock)

			var res := _apply_action(work_eng, act, int(node.time_idx))
			edges += 1
			var new_trace: Array = node.trace + [act.label]

			for p in res.posts:
				var pid := str(p.get("id", ""))
				cue_hits[pid] = int(cue_hits.get(pid, 0)) + 1

				# Redline 1: Sea-salt smell referenced in tell_mist without any sea-salt cue firing first
				var heard_salt := (work_eng.state.fired.has("gate_first")
					or work_eng.state.fired.has("gate_rule")
					or work_eng.state.fired.has("gate_only_exit")
					or work_eng.state.fired.has("door_brief")
					or work_eng.state.fired.has("door_brief_named"))
				if pid == "tell_mist" and not heard_salt and not redline_seen.has("sea_salt_precondition"):
					redline_seen["sea_salt_precondition"] = true
					redlines.append({
						"rule": "epistemic_precondition",
						"detail": "tell_mist mentions sea-salt smell without any sea-salt cue firing",
						"trace": new_trace,
					})
				# Redline 2: Duplicate door urge after timed Hale urge
				if pid in ["door_urge", "door_urge_wary"] and (work_eng.state.fired.has("t0354_hale") or work_eng.state.fired.has("t0401_hale")) and not redline_seen.has("duplicate_urge"):
					redline_seen["duplicate_urge"] = true
					redlines.append({
						"rule": "duplicate_reveal",
						"detail": "%s repeated north-door urge after timed Hale urge" % pid,
						"trace": new_trace,
					})
				# Redline 3: tell_woozy answered gravity drop without setting knows_gravity
				if pid in ["tell_woozy_plain", "tell_woozy_wary"] and not bool(work_eng.get_var("player.knows_gravity")) and not redline_seen.has("woozy_gravity_desync"):
					redline_seen["woozy_gravity_desync"] = true
					redlines.append({
						"rule": "cognitive_regression",
						"detail": "%s explained gravity drop without setting player.knows_gravity" % pid,
						"trace": new_trace,
					})

			if "open_north_door" in res.hooks:
				door_open_count += 1
				var missing: Array = []
				for req in ["player.amnesia", "player.knows_gravity", "north_gate.seen", "hale.named", "lamp.held"]:
					if not bool(work_eng.get_var(req)):
						missing.append(req)
				if not missing.is_empty() and not redline_seen.has("door_missing_" + ",".join(missing)):
					redline_seen["door_missing_" + ",".join(missing)] = true
					redlines.append({
						"rule": "core_fact_closure",
						"detail": "open_north_door reached missing facts: %s" % str(missing),
						"trace": new_trace,
					})

			var sig := _state_sig(work_eng, live_vars, seen_refs, int(res.time_idx))
			if not visited.has(sig):
				visited[sig] = true
				queue.append({
					"vars": work_eng.state.vars.duplicate(true),
					"fired": work_eng.state.fired.duplicate(true),
					"clock": work_eng.state.clock_minutes,
					"time_idx": int(res.time_idx),
					"trace": new_trace,
				})
				if visited.size() >= max_states:
					break

	var unreachable: Array = []
	for cid in static_info.scene_cues:
		var c := book.cue(cid)
		if c != null and not c.silent() and not cue_hits.has(cid):
			unreachable.append(cid)
	unreachable.sort()

	return {
		"states": visited.size(),
		"edges": edges,
		"truncated": head < queue.size(),
		"cue_hits": cue_hits,
		"unreachable_cues": unreachable,
		"door_open_count": door_open_count,
		"redlines": redlines,
	}
