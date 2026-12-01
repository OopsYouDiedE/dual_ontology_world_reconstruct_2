extends RefCounted
class_name StoryDslCompiler
## Story script → StoryBook (the story twin of RuleDslCompiler). The whole game reads its lines
## from ONE script; every word in a cue must be declared in that script, so a typo is a compile
## error, never a silently dead line. One clause per line, `#` starts a comment.
##
## Declarations (top level):
##   SCENE public_hall 公共大厅 | Public Hall     a loadable scene
##   CLOCK 03:38 10                               start time and real seconds per game minute (last SCENE)
##   OBJECT watch 机械怀表 | Pocket watch          an object whose variables cues read and write
##   VAR watch.held bool false 拿在手里            bool / num variable: default, optional range lo..hi, note
##   VAR hale.trust num 0 -1..1 关系
##   TRIGGER gaze vault 拱顶                       a trigger target the host can report
##   HOOK block_door 霍铎拦在门框前                 a host action a cue may CALL
##   SPEAKER hale 霍铎 | Hale                     a speaking role (thought / player are built in)
##   ALIAS hale hale.named 那人 | The man          what the role is called until that variable is true
##   IN public_hall                               the cues that follow belong to this scene (IN any = all)
##
## Cues:
##   CUE wake_where                               starts a cue
##   ON event wake | gaze vault                   trigger alternatives; `ON time 03:45` = tick + time >= 03:45
##   WHEN not hale.met AND any(watch.held | rules.held) AND time >= 03:50 AND hale.trust < 0 AND seen.x
##   BY thought | player | hale
##   CHOICE 你是谁？ | Who are you?                  menu label (ON choice only)
##   DO hale.met = 1, hale.trust += 1
##   CALL hale_stand, block_door
##   PRIORITY 10 · REPEAT · NOTE dev comment
##   ZH 中文台词（可用 {clock_zh}）
##   EN English line (may use {clock_en})

const Term := preload("res://framework/story/StoryTerm.gd")
const Cue := preload("res://framework/story/StoryCue.gd")
const Book := preload("res://framework/story/StoryBook.gd")

const TRIGGER_KINDS := ["tick", "event", "gaze", "interact", "enter", "choice", "after"]
const OPS := ["<", "<=", ">", ">=", "==", "!="]
const BUILTIN_SPEAKERS := ["thought", "player"]
## Maintained by StoryEngine itself.
const BUILTIN_VARS := {
	"story.scene_s": {"type": "num", "default": 0.0, "zh": "载入当前场景后经过的秒数（引擎维护）"},
	"story.quiet_s": {"type": "num", "default": 99.0, "zh": "距上一句有声台词的秒数（引擎维护）"},
}

static func compile(source: String) -> StoryBook:
	var book := Book.new()
	book.source = source
	for k in BUILTIN_VARS:
		book.vars[k] = BUILTIN_VARS[k].duplicate()
	book.objects["story"] = {"zh": "剧情引擎", "en": "Story engine"}
	var cue: StoryCue = null
	var cue_lines := PackedStringArray()
	var scope := ""
	var last_scene := ""
	var line_no := 0
	var pending_after: Array = []
	for raw in source.split("\n"):
		line_no += 1
		var line := raw.strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		var head := line.get_slice(" ", 0).to_upper()
		var rest := line.substr(line.get_slice(" ", 0).length()).strip_edges()
		var where := "line %d" % line_no
		if head in ["SCENE", "CLOCK", "OBJECT", "VAR", "TRIGGER", "HOOK", "SPEAKER", "ALIAS", "IN", "CUE"]:
			if cue != null:
				_finish(book, cue, cue_lines)
				cue = null
		match head:
			"SCENE":
				var id := rest.get_slice(" ", 0)
				var names := _pair(rest.substr(id.length()))
				book.scenes[id] = {"zh": names[0], "en": names[1], "start": 0.0, "spm": 10.0}
				last_scene = id
			"CLOCK":
				var parts := rest.split(" ", false)
				if last_scene.is_empty() or parts.size() != 2 or Term.hhmm_to_minutes(parts[0]) < 0.0 or not parts[1].is_valid_float():
					book.errors.append("%s: CLOCK needs a SCENE before it and reads 'CLOCK HH:MM <seconds per minute>'" % where)
				else:
					book.scenes[last_scene].start = Term.hhmm_to_minutes(parts[0])
					book.scenes[last_scene].spm = parts[1].to_float()
			"OBJECT":
				var id := rest.get_slice(" ", 0)
				var names := _pair(rest.substr(id.length()))
				book.objects[id] = {"zh": names[0], "en": names[1]}
			"VAR":
				_var(book, rest, where)
			"TRIGGER":
				var parts := rest.split(" ", false, 2)
				if parts.size() < 2 or not parts[0] in TRIGGER_KINDS:
					book.errors.append("%s: TRIGGER reads 'TRIGGER <kind> <target> <note>'" % where)
				else:
					if not book.triggers.has(parts[0]):
						book.triggers[parts[0]] = {}
					book.triggers[parts[0]][parts[1]] = parts[2] if parts.size() > 2 else ""
			"HOOK":
				var id := rest.get_slice(" ", 0)
				book.hooks[id] = rest.substr(id.length()).strip_edges()
			"SPEAKER":
				var id := rest.get_slice(" ", 0)
				var names := _pair(rest.substr(id.length()))
				book.speakers[id] = {"zh": names[0], "en": names[1]}
			"ALIAS":
				var parts := rest.split(" ", false, 2)
				if parts.size() < 3 or not book.speakers.has(parts[0]) or not book.vars.has(parts[1]):
					book.errors.append("%s: ALIAS reads 'ALIAS <speaker> <object>.<var> 称呼 | Name' (declared speaker and variable)" % where)
				else:
					var names := _pair(parts[2])
					book.speakers[parts[0]].alias = {"until": parts[1], "zh": names[0], "en": names[1]}
			"IN":
				scope = "" if rest == "any" else rest
				if scope != "" and not book.scenes.has(scope):
					book.errors.append("%s: unknown scene '%s'" % [where, rest])
			"CUE":
				cue = Cue.new()
				cue.id = rest
				cue.scene = scope
				cue.order = book.cues.size()
				cue_lines = PackedStringArray([line])
				if rest.is_empty() or book.cue_by_id.has(rest):
					book.errors.append("%s: CUE needs a unique id ('%s')" % [where, rest])
			_:
				if cue == null:
					book.errors.append("%s: '%s' outside a CUE" % [where, head])
					continue
				cue_lines.append(line)
				_clause(book, cue, head, rest, where, pending_after)
	if cue != null:
		_finish(book, cue, cue_lines)
	var after_edges := {}
	for c in book.cues:
		for trig_raw in c.on:
			var trig := str(trig_raw)
			if trig.begins_with("after "):
				var parent_id: String = trig.trim_prefix("after ").strip_edges()
				if not after_edges.has(parent_id):
					after_edges[parent_id] = []
				after_edges[parent_id].append(c.id)
	for p in pending_after:
		if not book.cue_by_id.has(p[1]):
			book.errors.append("%s: ON after '%s' names no cue" % [p[0], p[1]])
	_check_after_cycles(book, after_edges)
	for p in book.seen_refs:
		if not book.cue_by_id.has(p[1]):
			book.errors.append("%s: seen.%s names no cue" % [p[0], p[1]])
	for c in book.cues:
		if c.on.is_empty():
			book.errors.append("cue %s: missing ON" % c.id)
		if c.silent() and c.effects.is_empty() and c.calls.is_empty():
			book.errors.append("cue %s: says nothing and changes nothing" % c.id)
		if not c.silent() and (c.text_zh.is_empty() or c.text_en.is_empty()):
			book.errors.append("cue %s: needs both ZH and EN" % c.id)
		if not c.silent() and c.by == "none":
			book.errors.append("cue %s: has a line but no BY" % c.id)
		if c.listens_kind("choice") and c.choice_zh.is_empty():
			book.errors.append("cue %s: ON choice needs a CHOICE label" % c.id)
	return book

static func _finish(book: StoryBook, cue: StoryCue, lines: PackedStringArray) -> void:
	cue.source = "\n".join(lines)
	book.cues.append(cue)
	book.cue_by_id[cue.id] = cue

static func _pair(text: String) -> Array:
	var parts := text.split("|", true, 1)
	var zh := parts[0].strip_edges()
	var en := parts[1].strip_edges() if parts.size() > 1 else zh
	return [zh, en]

static func _var(book: StoryBook, rest: String, where: String) -> void:
	var persist := false
	var body := rest
	if body.begins_with("PERSIST "):
		persist = true
		body = body.trim_prefix("PERSIST ").strip_edges()
	var parts := body.split(" ", false, 3)
	if parts.size() < 3 or not parts[1] in ["bool", "num"] or not "." in parts[0]:
		book.errors.append("%s: VAR reads 'VAR <object>.<var> bool|num <default> [lo..hi] <note>'" % where)
		return
	var key := parts[0]
	var obj := key.get_slice(".", 0)
	if not book.objects.has(obj):
		book.errors.append("%s: VAR %s belongs to undeclared OBJECT '%s'" % [where, key, obj])
	var info := {"type": parts[1], "zh": "", "persist": persist}
	info.default = _value(parts[2], parts[1])
	var tail := parts[3] if parts.size() > 3 else ""
	var first := tail.get_slice(" ", 0)
	if ".." in first:
		var lo := first.get_slice("..", 0)
		var hi := first.get_slice("..", 1)
		if lo.is_valid_float() and hi.is_valid_float():
			info.min = lo.to_float()
			info.max = hi.to_float()
			tail = tail.substr(first.length()).strip_edges()
	info.zh = tail
	book.vars[key] = info

static func _value(text: String, type: String):
	if type == "bool":
		return text in ["true", "1", "yes"]
	return text.to_float()

static func _clause(book: StoryBook, cue: StoryCue, head: String, rest: String, where: String, pending_after: Array) -> void:
	match head:
		"ON":
			for alt in rest.split("|", false):
				var a := alt.strip_edges()
				var kind := a.get_slice(" ", 0)
				var target := a.substr(kind.length()).strip_edges()
				if kind == "time":
					var m := Term.hhmm_to_minutes(target)
					if m < 0.0:
						book.errors.append("%s: ON time reads 'ON time HH:MM'" % where)
						continue
					var t := Term.new()
					t.kind = "time"
					t.op = ">="
					t.value = m
					cue.when_all.append(t)
					cue.on.append("tick")
					continue
				if not kind in TRIGGER_KINDS:
					book.errors.append("%s: unknown trigger '%s'" % [where, kind])
					continue
				if kind == "after":
					pending_after.append([where, target])
				elif kind != "tick" and not book.triggers.get(kind, {}).has(target):
					book.errors.append("%s: trigger '%s %s' is not declared (TRIGGER)" % [where, kind, target])
				cue.on.append(a if not target.is_empty() else kind)
		"WHEN":
			for term in _split_top(rest, " AND "):
				var t := _term(book, term.strip_edges(), where)
				if t != null:
					cue.when_all.append(t)
		"BY":
			if rest in BUILTIN_SPEAKERS or book.speakers.has(rest):
				cue.by = rest
			else:
				book.errors.append("%s: unknown speaker '%s'" % [where, rest])
		"CHOICE":
			var names := _pair(rest)
			cue.choice_zh = names[0]
			cue.choice_en = names[1]
		"DO":
			for eff in rest.split(",", false):
				var e := eff.strip_edges()
				var op := "+=" if " += " in e else ("-=" if " -= " in e else "=")
				var lhs := e.get_slice(" " + op + " ", 0).strip_edges()
				var rhs := e.get_slice(" " + op + " ", 1).strip_edges()
				if not book.vars.has(lhs) or lhs.begins_with("story."):
					book.errors.append("%s: DO writes undeclared or engine-owned '%s'" % [where, lhs])
					continue
				if not (rhs.is_valid_float() or rhs in ["true", "false"]):
					book.errors.append("%s: DO value must be a number or true/false: '%s'" % [where, e])
					continue
				if book.vars[lhs].type == "bool" and op != "=":
					book.errors.append("%s: DO cannot use '%s' on bool variable '%s'" % [where, op, lhs])
					continue
				cue.effects.append({"key": lhs, "op": op, "value": _value(rhs, book.vars[lhs].type)})
		"CALL":
			for h in rest.split(",", false):
				var name := h.strip_edges()
				if not book.hooks.has(name):
					book.errors.append("%s: unknown hook '%s'" % [where, name])
				cue.calls.append(name)
		"PRIORITY":
			cue.priority = int(rest)
		"REPEAT":
			cue.repeat = true
		"COOLDOWN":
			if not rest.is_valid_float() or rest.to_float() < 0.0:
				book.errors.append("%s: COOLDOWN reads 'COOLDOWN <seconds>'" % where)
			else:
				cue.cooldown_s = rest.to_float()
		"STOP":
			cue.stop_chain = true
		"NOTE":
			cue.note = rest
		"ZH":
			cue.text_zh = rest
		"EN":
			cue.text_en = rest
		_:
			book.errors.append("%s: unknown clause '%s'" % [where, head])

static func _split_top(text: String, sep: String) -> PackedStringArray:
	var out := PackedStringArray()
	var depth := 0
	var start := 0
	var i := 0
	while i < text.length():
		var ch := text[i]
		if ch == "(":
			depth += 1
		elif ch == ")":
			depth -= 1
		elif depth == 0 and text.substr(i, sep.length()) == sep:
			out.append(text.substr(start, i - start))
			i += sep.length()
			start = i
			continue
		i += 1
	out.append(text.substr(start))
	return out

static func _term(book: StoryBook, text: String, where: String) -> StoryTerm:
	if text.begins_with("not "):
		var inner := _term(book, text.substr(4).strip_edges(), where)
		if inner != null:
			inner.negate = not inner.negate
		return inner
	var t := Term.new()
	if text == "always":
		t.kind = "always"
		return t
	if text.begins_with("any(") and text.ends_with(")"):
		t.kind = "any"
		for part in _split_top(text.substr(4, text.length() - 5), "|"):
			var c := _term(book, part.strip_edges(), where)
			if c != null:
				t.children.append(c)
		if t.children.size() < 2:
			book.errors.append("%s: any(…) needs two terms: '%s'" % [where, text])
		return t
	if text.begins_with("seen."):
		t.kind = "seen"
		t.key = text.substr(5)
		book.seen_refs.append([where, t.key])
		return t
	if text.begins_with("scene."):
		t.kind = "scene"
		t.key = text.substr(6)
		if not book.scenes.has(t.key):
			book.errors.append("%s: unknown scene '%s'" % [where, t.key])
		return t
	var tokens := text.split(" ", false)
	if tokens.size() == 3 and tokens[1] in OPS:
		t.op = tokens[1]
		if tokens[0] == "time":
			t.kind = "time"
			t.value = Term.hhmm_to_minutes(tokens[2])
			if t.value < 0.0:
				book.errors.append("%s: time needs HH:MM: '%s'" % [where, text])
			return t
		t.kind = "cmp"
		t.key = tokens[0]
		if not tokens[2].is_valid_float():
			book.errors.append("%s: compare with a number: '%s'" % [where, text])
		t.value = tokens[2].to_float()
		if not book.vars.has(t.key):
			book.errors.append("%s: unknown variable '%s'" % [where, t.key])
		return t
	if tokens.size() == 1 and "." in text:
		t.kind = "var"
		t.key = text
		if not book.vars.has(text):
			book.errors.append("%s: unknown variable '%s'" % [where, text])
		return t
	book.errors.append("%s: cannot read term '%s'" % [where, text])
	return null


static func _check_after_cycles(book: StoryBook, edges: Dictionary) -> void:
	var color := {}
	for start in edges:
		if int(color.get(start, 0)) == 0:
			_dfs_after(book, str(start), edges, color, [])

static func _dfs_after(book: StoryBook, u: String, edges: Dictionary, color: Dictionary, stack: Array) -> void:
	color[u] = 1
	stack.append(u)
	for v_raw in edges.get(u, []):
		var v := str(v_raw)
		var c := int(color.get(v, 0))
		if c == 1:
			var idx := stack.find(v)
			if idx >= 0:
				book.errors.append("ON after cycle: %s" % " -> ".join(stack.slice(idx) + [v]))
		elif c == 0:
			_dfs_after(book, v, edges, color, stack)
	stack.pop_back()
	color[u] = 2
