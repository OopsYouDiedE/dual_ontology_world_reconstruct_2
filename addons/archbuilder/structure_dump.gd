extends RefCounted
## The level plan as data: the same pieces the 2D tab (plan_view.gd) draws, plus the environment
## fields, instruments, actor routes, triggers, anchors and interactables around them, as a
## JSON-able Dictionary and as an SVG plan. Made for scripts and AI: it needs no editor and
## runs headless on an instantiated scene that is inside the tree.
## Collection rules mirror plan_view.gd `_collect()` (authored nodes only, generated helpers
## skipped, generic nodes by visual bounds); keep the two in step when that function changes.
## Plan space: metres, X right, Z down, relative to the LevelStructure3D.

const Piece := preload("res://world/structure/StructurePiece3D.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const Hotspot := preload("res://framework/interaction/AcademyHotspot.gd")
const Queue := preload("res://world/structure/StructureRebuildQueue.gd")
const PlanView := preload("res://addons/archbuilder/plan_view.gd")

## Audit floor for a rule-blind mistake's visible wind-up (AGENTS.md: AI 前摇 >= 3.0 s).
const MIN_TELEGRAPH := 3.0
const ENV_DIRS := []
const SVG_DRAW_ORDER := ["floor", "generic", "env", "piece", "envelope_piece", "hillside_piece", "period_piece", "workshop_piece", "tea_piece", "station", "stair", "assembly", "arch", "wall", "column", "mover", "trigger", "route", "beat", "sample", "note", "demo", "anchor"]

## Let @tool pieces finish building (they rebuild on queued frames) before reading outlines.
static func settle(tree: SceneTree, frames := 4) -> void:
	for i in frames:
		await tree.process_frame
		Queue.flush()

static func find_structure(root: Node) -> Node3D:
	if root is LevelStructure3D:
		return root
	for n in root.find_children("*", "Node3D", true, true):
		if n is LevelStructure3D:
			return n
	return null

# ── dump ──────────────────────────────────────────────────────────────────────

static func dump(root: Node, scene_path := "") -> Dictionary:
	var structure := find_structure(root)
	if structure == null or not structure.is_inside_tree():
		return {}
	var pieces := _collect_pieces(root, structure)
	var routes := _routes(root, structure, pieces)
	var problems: Array = []
	for r in routes:
		for p in r.problems:
			problems.append(p)
	var data := {
		"scene": scene_path if scene_path != "" else str(root.scene_file_path),
		"structure": {
			"name": str(structure.name),
			"path": str(root.get_path_to(structure)),
			"editor_grid": float(structure.editor_grid),
			"bounds": _bounds(pieces),
		},
		"pieces": pieces,
		"environment": _environment(root, structure),
		"routes": routes,
		"triggers": _triggers(root, structure),
		"anchors": _anchors(root, structure),
		"interactables": _interactables(root, structure),
		"problems": problems,
	}
	return data

static func _authored(n: Node, root: Node, structure: Node) -> bool:
	if not is_instance_valid(n) or n.owner == null or n.has_meta(Piece.GENERATED_META):
		return false
	return n.owner == root or root.is_editable_instance(n.owner) or n.owner == structure

static func _has_authored_children(n: Node, root: Node, structure: Node) -> bool:
	for c in n.get_children():
		if c is Node3D and _authored(c, root, structure):
			return true
	return false

static func _rel(structure: Node3D, n: Node3D) -> Transform3D:
	if absf(structure.global_transform.basis.determinant()) < 1e-6:
		return Transform3D.IDENTITY
	return structure.global_transform.affine_inverse() * n.global_transform

static func _plan_of(structure: Node3D, n: Node3D) -> Vector2:
	var o := _rel(structure, n).origin
	return Vector2(o.x, o.z)

static func _generic_outline(structure: Node3D, n: Node3D) -> PackedVector2Array:
	if absf(structure.global_transform.basis.determinant()) < 1e-6:
		return PackedVector2Array()
	var inv := structure.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	var list: Array = [n] + n.find_children("*", "VisualInstance3D", true, false)
	for vi in list:
		if not (vi is VisualInstance3D) or not vi.is_inside_tree():
			continue
		var a: AABB = vi.get_aabb()
		if a.size == Vector3.ZERO:
			continue
		var t: Transform3D = inv * vi.global_transform
		for k in 8:
			var p: Vector3 = t * a.get_endpoint(k)
			if first:
				box = AABB(p, Vector3.ZERO)
				first = false
			else:
				box = box.expand(p)
	if first:
		var c := _plan_of(structure, n)
		return PackedVector2Array([c + Vector2(-0.2, -0.2), c + Vector2(0.2, -0.2), c + Vector2(0.2, 0.2), c + Vector2(-0.2, 0.2)])
	return PackedVector2Array([Vector2(box.position.x, box.position.z), Vector2(box.end.x, box.position.z), Vector2(box.end.x, box.end.z), Vector2(box.position.x, box.end.z)])

static func _collect_pieces(root: Node, structure: Node3D) -> Array:
	var out: Array = []
	for n in structure.find_children("*", "Node3D", true, false):
		if not _authored(n, root, structure):
			continue
		var kind := ""
		var outline := PackedVector2Array()
		var handles: Array = []
		var label := ""
		var open := false
		var color = null
		if n is LevelAnchor3D:
			var p := _plan_of(structure, n)
			var r := 0.22
			kind = "anchor"
			outline = PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
			label = n.anchor_id if n.anchor_id != "" else n.role
		elif n.has_method("plan_outline") and n.has_method("plan_kind"):
			if n.scope() != structure:
				continue
			kind = n.plan_kind()
			outline = n.plan_outline()
			handles = n.plan_handles()
			if kind == "trigger":
				label = n.resolved_id()
			elif n.has_method("plan_label"):
				label = n.plan_label()
			open = n.has_method("plan_open_path") and n.plan_open_path()
			if n.has_method("env_color"):
				color = (n.env_color() as Color).to_html(false)
		elif n is DirectionalLight3D or n is WorldEnvironment:
			continue
		elif (n.get_script() != null or n is VisualInstance3D) and not _has_authored_children(n, root, structure):
			kind = "generic"
			outline = _generic_outline(structure, n)
			label = str(n.name)
		else:
			continue
		if not PlanView.COLORS.has(kind) and kind != "anchor":
			kind = "piece"
		var rel := _rel(structure, n)
		# Pieces without an outline (lights, glows) are invisible in the editor plan; here they
		# get a small square so they show up, flagged `point`.
		var point := outline.is_empty()
		if point:
			var c := Vector2(rel.origin.x, rel.origin.z)
			outline = PackedVector2Array([c + Vector2(-0.15, -0.15), c + Vector2(0.15, -0.15), c + Vector2(0.15, 0.15), c + Vector2(-0.15, 0.15)])
		var item := {
			"path": str(root.get_path_to(n)),
			"class": _class_of(n),
			"kind": kind,
			"point": point,
			"label": label,
			"open": open,
			"plan": _v2(Vector2(rel.origin.x, rel.origin.z)),
			"outline": _poly(outline),
			"handles": handles.map(func(h): return {"id": str(h.id), "plan": _v2(h.position)}),
			"y": _r(rel.origin.y),
			"heights": _heights(n),
		}
		if color != null:
			item["color"] = color
		out.append(item)
	return out

## Vertical numbers a reader needs to place the piece in 3D: names with height / thickness /
## elevation, and the Y of the wall and stair end points.
static func _heights(n: Node) -> Dictionary:
	var out := {}
	for p in n.get_property_list():
		if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var pname: String = p.name
		if not (pname.contains("height") or pname.contains("thickness") or pname.contains("elevation") or pname in ["y", "rise"]):
			continue
		var v = n.get(pname)
		if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT:
			out[pname] = _r(float(v))
	if "start_point" in n and "end_point" in n:
		out["start_y"] = _r(float(n.start_point.y))
		out["end_y"] = _r(float(n.end_point.y))
	return out

static func _bounds(pieces: Array) -> Dictionary:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for it in pieces:
		var pts: Array = it.outline if not it.outline.is_empty() else [it.plan]
		for p in pts:
			lo = Vector2(minf(lo.x, p[0]), minf(lo.y, p[1]))
			hi = Vector2(maxf(hi.x, p[0]), maxf(hi.y, p[1]))
	if lo.x > hi.x:
		return {"min": [0.0, 0.0], "max": [0.0, 0.0], "size": [0.0, 0.0]}
	return {"min": _v2(lo), "max": _v2(hi), "size": _v2(hi - lo)}

# ── environment, routes, triggers, anchors, interactables ─────────────────────

static func _is_env(n: Node) -> bool:
	var s: Script = n.get_script()
	if s == null:
		return false
	while s != null:
		for d in ENV_DIRS:
			if s.resource_path.begins_with(d):
				return true
		s = s.get_base_script()
	return false

static func _environment(root: Node, structure: Node3D) -> Array:
	var out: Array = []
	for n in root.find_children("*", "Node3D", true, false):
		if not _authored(n, root, structure) or not _is_env(n):
			continue
		var rel := _rel(structure, n)
		var item := {
			"path": str(root.get_path_to(n)),
			"class": _class_of(n),
			"group": "instrument" if n.get_script().resource_path.begins_with("res://world/structure/") or n.is_in_group(&"env_sensor") else "field",
			"position": _v3(rel.origin),
			"plan": _v2(Vector2(rel.origin.x, rel.origin.z)),
			"params": _script_params(n),
		}
		if n.has_method("env_kind"):
			item["env_kind"] = n.env_kind()
		if n.has_method("plan_label"):
			item["label"] = n.plan_label()
		if n.has_method("env_color"):
			item["color"] = (n.env_color() as Color).to_html(false)
		if n.has_method("plan_outline"):
			item["outline"] = _poly(n.plan_outline())
		out.append(item)
	return out

static func _routes(root: Node, structure: Node3D, pieces: Array) -> Array:
	var floors: Array = pieces.filter(func(p): return p.kind == "floor" and p.outline.size() >= 3)
	var out: Array = []
	for r in root.find_children("*", "Node3D", true, false):
		if not r.has_method("beats") or not _authored(r, root, structure):
			continue
		var route_path := str(root.get_path_to(r))
		var beats: Array = []
		var problems: Array = []
		var i := 0
		for b in r.beats():
			i += 1
			var rel := _rel(structure, b)
			var plan := Vector2(rel.origin.x, rel.origin.z)
			var beat := {
				"index": i,
				"path": str(root.get_path_to(b)),
				"position": _v3(rel.origin),
				"plan": _v2(plan),
				"action": b.action,
				"rule_tag": b.rule_tag,
				"is_rule_mistake": b.is_rule_mistake,
				"foreshadow_sec": _r(b.foreshadow_sec),
				"hold_sec": _r(b.hold_sec),
				"dialogue_id": b.dialogue_id,
				"line_zh": b.line_zh,
				"line_en": b.line_en,
			}
			beats.append(beat)
			var where := "%s#%d" % [route_path, i]
			if b.is_rule_mistake and b.foreshadow_sec < MIN_TELEGRAPH:
				problems.append(_problem("error", where, "rule mistake wind-up %.1f s is below the %.1f s floor" % [b.foreshadow_sec, MIN_TELEGRAPH]))
			if b.is_rule_mistake and b.line_zh == "" and b.line_en == "" and b.dialogue_id == "":
				problems.append(_problem("warn", where, "rule mistake has no wind-up line or dialogue_id"))
			if b.is_rule_mistake and b.rule_tag == "":
				problems.append(_problem("warn", where, "rule mistake has no rule_tag"))
			if b.action == "":
				problems.append(_problem("warn", where, "beat has no action"))
			if not floors.is_empty() and not floors.any(func(f): return Geometry2D.is_point_in_polygon(plan, _unpoly(f.outline))):
				problems.append(_problem("warn", where, "beat is not inside any floor outline"))
		if beats.size() < 2:
			problems.append(_problem("warn", route_path, "route has fewer than 2 beats"))
		out.append({
			"path": route_path,
			"actor_id": r.actor_id,
			"actor_name": r.actor_name,
			"role": r.role,
			"beats": beats,
			"problems": problems,
		})
	return out

static func _problem(severity: String, where: String, message: String) -> Dictionary:
	return {"severity": severity, "where": where, "message": message}

static func _triggers(root: Node, structure: Node3D) -> Array:
	var out: Array = []
	for n in root.find_children("*", "Node3D", true, false):
		if not (n is LevelTrigger3D) or not _authored(n, root, structure):
			continue
		var rel := _rel(structure, n)
		var item: Dictionary = _json(n.manifest_entry())
		item["path"] = str(root.get_path_to(n))
		item["position"] = _v3(rel.origin)
		item["size"] = _v3(n.size)
		item["once"] = n.once
		item["enabled"] = n.enabled
		item["outline"] = _poly(n.plan_outline())
		out.append(item)
	return out

static func _anchors(root: Node, structure: Node3D) -> Array:
	var out: Array = []
	for n in root.find_children("*", "Node3D", true, false):
		if not (n is LevelAnchor3D) or not _authored(n, root, structure):
			continue
		var rel := _rel(structure, n)
		out.append({
			"path": str(root.get_path_to(n)),
			"id": n.anchor_id,
			"role": n.role,
			"label": n.label,
			"model": n.model,
			"position": _v3(rel.origin),
			"plan": _v2(Vector2(rel.origin.x, rel.origin.z)),
			"yaw_deg": _r(rad_to_deg(n.rotation.y)),
		})
	return out

static func _interactables(root: Node, structure: Node3D) -> Array:
	var out: Array = []
	for n in root.find_children("*", "Node3D", true, false):
		if not (n is Interactable):
			continue
		var gid: String = n.resolved_id()
		var commands: Array = []
		for c in n.get_children():
			if c is Hotspot:
				commands.append({
					"id": c.resolved_id(gid),
					"part": c.part_en if c.part_en != "" else c.part_zh,
					"verb_en": c.verb_en, "verb_zh": c.verb_zh,
					"action_id": c.action_id, "dialogue_id": c.dialogue_id,
					"unlock_flag": c.unlock_flag, "enabled": c.enabled,
				})
		if commands.is_empty():
			commands.append({"id": gid, "part": "", "verb_en": n.verb_en, "verb_zh": n.verb_zh,
				"action_id": n.action_id, "dialogue_id": n.dialogue_id, "unlock_flag": n.unlock_flag, "enabled": n.enabled})
		var world: Vector3 = n.anchor_world()
		var rel := structure.global_transform.affine_inverse() * world if absf(structure.global_transform.basis.determinant()) >= 1e-6 else world - structure.global_transform.origin
		out.append({
			"path": str(root.get_path_to(n)),
			"id": gid,
			"type": "object",
			"title_en": n.title_en,
			"title_zh": n.title_zh,
			"enabled": n.enabled,
			"unlock_flag": n.unlock_flag,
			"position": _v3(rel),
			"plan": _v2(Vector2(rel.x, rel.z)),
			"dist_selected": _r(n.dist_selected),
			"commands": commands,
		})
	return out

# ── value helpers ─────────────────────────────────────────────────────────────

static func _class_of(n: Object) -> String:
	var s: Script = n.get_script()
	if s != null:
		var g := s.get_global_name()
		if g != &"":
			return str(g)
		return s.resource_path.get_file().get_basename()
	return n.get_class()

static func _r(v: float) -> float:
	return snappedf(v, 0.001) if is_finite(v) else 0.0

static func _v2(v: Vector2) -> Array:
	return [_r(v.x), _r(v.y)]

static func _v3(v: Vector3) -> Array:
	return [_r(v.x), _r(v.y), _r(v.z)]

static func _poly(poly: PackedVector2Array) -> Array:
	var out: Array = []
	for p in poly:
		out.append(_v2(p))
	return out

static func _unpoly(poly: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		out.append(Vector2(p[0], p[1]))
	return out

## Exported script variables of a node, made JSON-able.
static func _script_params(n: Object) -> Dictionary:
	var out := {}
	for p in n.get_property_list():
		if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) or not (int(p.usage) & PROPERTY_USAGE_EDITOR):
			continue
		out[str(p.name)] = _json(n.get(p.name))
	return out

static func _json(v):
	match typeof(v):
		TYPE_NIL, TYPE_BOOL, TYPE_STRING:
			return v
		TYPE_INT:
			return v
		TYPE_FLOAT:
			return _r(v)
		TYPE_STRING_NAME, TYPE_NODE_PATH:
			return str(v)
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return _v2(Vector2(v))
		TYPE_VECTOR3, TYPE_VECTOR3I:
			return _v3(Vector3(v))
		TYPE_COLOR:
			return (v as Color).to_html(true)
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[str(k)] = _json(v[k])
			return d
		TYPE_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_STRING_ARRAY:
			var a: Array = []
			for e in v:
				a.append(_json(e))
			return a
		TYPE_OBJECT:
			if v == null:
				return null
			return (v as Object).get_class()
		_:
			return str(v)

# ── summary ───────────────────────────────────────────────────────────────────

static func summary(data: Dictionary) -> String:
	if data.is_empty():
		return "no LevelStructure3D"
	var by_kind := {}
	for p in data.pieces:
		by_kind[p.kind] = int(by_kind.get(p.kind, 0)) + 1
	var kinds: Array = []
	for k in by_kind:
		kinds.append("%s %d" % [k, by_kind[k]])
	var beats := 0
	for r in data.routes:
		beats += r.beats.size()
	var size: Array = data.structure.bounds.size
	var lines: Array = [
		"scene        %s" % data.scene,
		"structure    %s  grid %.2f m  plan %.1f x %.1f m" % [data.structure.name, data.structure.editor_grid, size[0], size[1]],
		"pieces       %d  (%s)" % [data.pieces.size(), ", ".join(kinds)],
		"environment  %d  (fields %d, instruments %d)" % [data.environment.size(),
			data.environment.filter(func(e): return e.group == "field").size(),
			data.environment.filter(func(e): return e.group == "instrument").size()],
		"routes       %d  beats %d" % [data.routes.size(), beats],
		"triggers %d  anchors %d  interactables %d" % [data.triggers.size(), data.anchors.size(), data.interactables.size()],
		"problems     %d" % data.problems.size(),
	]
	for p in data.problems:
		lines.append("  [%s] %s: %s" % [p.severity, p.where, p.message])
	return "\n".join(lines)

# ── SVG ───────────────────────────────────────────────────────────────────────

static func to_svg(data: Dictionary) -> String:
	if data.is_empty():
		return ""
	var st = data.get("structure")
	if not (st is Dictionary):
		return ""
	var bounds = st.get("bounds")
	if not (bounds is Dictionary):
		return ""
	var bmin = bounds.get("min")
	var bsize = bounds.get("size")
	if not (bmin is Array) or bmin.size() < 2 or not (bsize is Array) or bsize.size() < 2:
		return ""
	var lo := Vector2(float(bmin[0]), float(bmin[1]))
	var size := Vector2(float(bsize[0]), float(bsize[1]))
	if not lo.is_finite() or not size.is_finite():
		return ""
	size = Vector2(maxf(size.x, 0.0), maxf(size.y, 0.0))
	var pad := 2.0
	var s := clampf(1600.0 / maxf(maxf(size.x, size.y), 1.0), 6.0, 40.0)
	var w := (size.x + pad * 2.0) * s
	var h := (size.y + pad * 2.0) * s
	var origin := lo - Vector2(pad, pad)
	var tf := func(p) -> String:
		return "%.1f,%.1f" % [(float(p[0]) - origin.x) * s, (float(p[1]) - origin.y) * s]
	var o: PackedStringArray = []
	o.append('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %.1f %.1f" font-family="sans-serif">' % [ceili(w), ceili(h), w, h])
	o.append('<rect width="100%%" height="100%%" fill="#%s"/>' % PlanView.BACKDROP.to_html(false))
	# grid: 1 m, stronger every 5 m, labels on the 5 m lines (metres, plan coordinates)
	var x := ceilf(origin.x)
	while x <= origin.x + size.x + pad * 2.0:
		var five := int(x) % 5 == 0
		var px := (x - origin.x) * s
		o.append('<line class="grid" x1="%.1f" y1="0" x2="%.1f" y2="%.1f" stroke="#fff" stroke-opacity="%s" stroke-width="1"/>' % [px, px, h, "0.16" if five else "0.06"])
		if five:
			o.append('<text x="%.1f" y="12" font-size="10" fill="#9aa3b0">%d</text>' % [px + 2.0, int(x)])
		x += 1.0
	var z := ceilf(origin.y)
	while z <= origin.y + size.y + pad * 2.0:
		var five := int(z) % 5 == 0
		var py := (z - origin.y) * s
		o.append('<line class="grid" x1="0" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#fff" stroke-opacity="%s" stroke-width="1"/>' % [py, w, py, "0.16" if five else "0.06"])
		if five:
			o.append('<text x="2" y="%.1f" font-size="10" fill="#9aa3b0">%d</text>' % [py - 2.0, int(z)])
		z += 1.0
	var by_kind := {}
	for p in data.get("pieces", []):
		by_kind.get_or_add(p.kind, []).append(p)
	for kind in SVG_DRAW_ORDER:
		for p in by_kind.get(kind, []):
			o.append(_svg_piece(p, tf, s))
	for kind in by_kind:
		if kind not in SVG_DRAW_ORDER:
			for p in by_kind[kind]:
				o.append(_svg_piece(p, tf, s))
	for r in data.get("routes", []):
		for b in r.beats:
			var c: String = tf.call(b.plan)
			var col := "#f08a4b" if b.is_rule_mistake else "#5ec8e8"
			o.append('<g class="beat-no"><circle cx="%s" cy="%s" r="8" fill="#101216" stroke="%s" stroke-width="1.5"/><text x="%s" y="%s" font-size="10" text-anchor="middle" fill="%s">%d</text></g>' % [
				c.get_slice(",", 0), c.get_slice(",", 1), col, c.get_slice(",", 0), float(c.get_slice(",", 1)) + 3.5, col, b.index])
	# scale bar: 5 m (1 m on tiny plans)
	var bar := 5.0 if maxf(size.x, size.y) > 8.0 else 1.0
	o.append('<g class="scale"><line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#fff" stroke-width="3"/><text x="%.1f" y="%.1f" font-size="11" fill="#fff">%d m</text></g>' % [
		16.0, h - 18.0, 16.0 + bar * s, h - 18.0, 16.0, h - 24.0, int(bar)])
	o.append('<text x="%.1f" y="%.1f" font-size="11" fill="#9aa3b0" text-anchor="end">%s · X right, Z down · grid 1 m</text>' % [w - 8.0, h - 8.0, _esc(str(data.get("scene", "")))])
	o.append("</svg>")
	return "\n".join(o)

static func _svg_piece(p: Dictionary, tf: Callable, s: float) -> String:
	var col: Array = PlanView.COLORS.get(p.kind, PlanView.COLORS.piece) if p.kind != "anchor" else [Color(1.0, 0.85, 0.3), Color(1.0, 0.9, 0.55)]
	var fill: Color = col[0]
	var stroke: Color = col[1]
	if p.has("color") and Color.html_is_valid(str(p.color)):
		stroke = Color.html(str(p.color))
		fill = Color(stroke.r, stroke.g, stroke.b, 0.09)
	var pts: PackedStringArray = []
	for q in p.outline:
		pts.append(tf.call(q))
	var attrs := 'class="piece k-%s" data-kind="%s" data-path="%s"' % [p.kind, p.kind, _esc(p.path)]
	var title := "<title>%s</title>" % _esc("%s [%s] %s" % [p.path, p.kind, p.label])
	var out := ""
	if pts.is_empty():
		var c: String = tf.call(p.plan)
		out = '<circle %s cx="%s" cy="%s" r="3" fill="#%s">%s</circle>' % [attrs, c.get_slice(",", 0), c.get_slice(",", 1), stroke.to_html(false), title]
	elif p.open or pts.size() < 3:
		out = '<polyline %s points="%s" fill="none" stroke="#%s" stroke-width="2">%s</polyline>' % [attrs, " ".join(pts), stroke.to_html(false), title]
	else:
		var dash := ' stroke-dasharray="6 4"' if p.kind in ["trigger", "mover", "assembly", "env", "envelope_piece"] else ""
		out = '<polygon %s points="%s" fill="#%s" fill-opacity="%.2f" stroke="#%s" stroke-width="1.2"%s>%s</polygon>' % [
			attrs, " ".join(pts), fill.to_html(false), fill.a, stroke.darkened(0.1).to_html(false), dash, title]
	if p.label != "" and p.kind != "route":
		var c := _centre(p)
		var cs: String = tf.call(c)
		out += '\n<text class="label" x="%.1f" y="%.1f" font-size="10" fill="#fff" fill-opacity="0.8" text-anchor="middle">%s</text>' % [float(cs.get_slice(",", 0)), float(cs.get_slice(",", 1)) + (-8.0 if p.kind == "anchor" else 3.0), _esc(p.label)]
	return out

static func _centre(p: Dictionary) -> Array:
	if p.outline.is_empty():
		return p.plan
	var c := Vector2.ZERO
	for q in p.outline:
		c += Vector2(q[0], q[1])
	c /= float(p.outline.size())
	return [c.x, c.y]

static func _esc(t: String) -> String:
	return t.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace('"', "&quot;")
