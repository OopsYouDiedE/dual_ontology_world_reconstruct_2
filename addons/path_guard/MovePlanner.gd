@tool
extends RefCounted
## path_guard move planner: turns user move requests into the complete file move list and
## reports what an automatic rewrite cannot guarantee.
##
##   expand()   (src, dst) pairs -> every file to move: directory contents (tracked or not),
##              .uid / .import sidecars, and for .glb / .gltf the textures Godot extracted from
##              the model (plus their .import), so the import settings travel with the model.
##   analyze()  risks: string prefixes that code concatenates names onto, Python __file__
##              arithmetic, C# files leaving the compiled tree.
##   execute()  performs the moves (git mv for tracked files, rename otherwise), handles chains
##              and swaps, and removes directories the move left empty.

const Rewriter := preload("PathRewriter.gd")
const SIDECARS := [".uid", ".import"]
const IMAGE_EXTS := ["png", "jpg", "jpeg", "webp"]
## Files whose string prefixes may be completed at runtime ("dir/" + name).
const CODE_EXTS := ["gd", "cs", "py", "gdshader", "gdshaderinc", "json", "tscn", "tres", "cfg", "godot"]


## pairs: [[src, dst], ...] repo-relative or res:// paths; a dst ending in "/" (or an existing
## directory) means "into that directory". Returns
## {ok, errors, warnings, notes, file_moves: {old: new}, dir_moves: [{from, to}], map}
static func expand(root: String, pairs: Array) -> Dictionary:
	var errors: PackedStringArray = []
	var warnings: PackedStringArray = []
	var notes: PackedStringArray = []
	var file_moves := {}
	var dir_moves: Array = []
	var explicit_files: Array = []
	for pair in pairs:
		var src_raw := str(pair[0])
		var dst_raw := str(pair[1])
		var src := Rewriter.normalize(src_raw)
		var dst := Rewriter.normalize(dst_raw)
		if src.is_empty() or src == Rewriter.INVALID or dst == Rewriter.INVALID:
			errors.append("bad move '%s' -> '%s'" % [src_raw, dst_raw])
			continue
		if Rewriter.is_excluded_dir(src.get_slice("/", 0)) or Rewriter.is_excluded_dir(dst.get_slice("/", 0)):
			errors.append("'%s' -> '%s': generated / excluded directories are not moved" % [src, dst])
			continue
		var src_abs := Rewriter.abs_path(root, src)
		var is_dir := DirAccess.dir_exists_absolute(src_abs)
		if not is_dir and not FileAccess.file_exists(src_abs):
			errors.append("source does not exist: %s" % src)
			continue
		var into := dst_raw.ends_with("/") or dst_raw.ends_with("\\") or dst.is_empty()
		if not into and dst != src and DirAccess.dir_exists_absolute(Rewriter.abs_path(root, dst)) \
				and not dst.to_lower() == src.to_lower():
			into = true
		if into:
			dst = Rewriter.join(dst, src.get_file())
		if dst == src:
			warnings.append("'%s' is already there; skipped" % src)
			continue
		if is_dir:
			if dst.begins_with(src + "/"):
				errors.append("cannot move directory %s into itself (%s)" % [src, dst])
				continue
			dir_moves.append({"from": src, "to": dst})
			for f in Rewriter.list_files(root, src):
				file_moves[f] = dst + f.substr(src.length())
		else:
			file_moves[src] = dst
			explicit_files.append(src)
	# Sidecars and model extraction products follow explicitly moved files.
	for src: String in explicit_files:
		var dst: String = file_moves[src]
		_add_sidecars(root, src, dst, file_moves)
		var ext := src.get_extension().to_lower()
		if ext in ["glb", "gltf"]:
			for product in extracted_products(root, src):
				if file_moves.has(product):
					continue
				var pdst := _product_destination(src, dst, product)
				if pdst.is_empty():
					notes.append("%s: extraction product %s lives outside the model's folder; left in place" % [src, product])
					continue
				file_moves[product] = pdst
				_add_sidecars(root, product, pdst, file_moves)
				notes.append("%s: moving extracted %s -> %s with its import settings" % [src, product, pdst])
	_check_conflicts(root, file_moves, errors)
	var map := Rewriter.make_map(file_moves, dir_moves)
	return {"ok": errors.is_empty(), "errors": errors, "warnings": warnings, "notes": notes,
		"file_moves": file_moves, "dir_moves": dir_moves, "map": map}


static func _add_sidecars(root: String, src: String, dst: String, file_moves: Dictionary) -> void:
	for s in SIDECARS:
		if not file_moves.has(src + s) and FileAccess.file_exists(Rewriter.abs_path(root, src + s)):
			file_moves[src + s] = dst + s


## Same folder offset as the model; a "<model>_" name prefix follows a renamed model so Godot's
## re-import finds the texture it extracted instead of extracting a new copy.
static func _product_destination(model_src: String, model_dst: String, product: String) -> String:
	var src_dir := Rewriter.parent_dir(model_src)
	if not (src_dir.is_empty() or product.begins_with(src_dir + "/")):
		return ""
	var rel := product.substr(src_dir.length() + (1 if not src_dir.is_empty() else 0))
	var name := rel.get_file()
	var old_base := model_src.get_file().get_basename()
	var new_base := model_dst.get_file().get_basename()
	if name.begins_with(old_base + "_"):
		name = new_base + name.substr(old_base.length())
	var rel_dir := rel.get_base_dir()
	var dst_dir := Rewriter.parent_dir(model_dst)
	var out := rel_dir.path_join(name) if not rel_dir.is_empty() else name
	return Rewriter.join(dst_dir, out)


## Files Godot generated from a model that must move with it: embedded images extracted as
## "<model>_<image name>.<ext>" next to the model, and res:// paths declared in the model's
## .import `_subresources` (external materials / meshes / animations).
static func extracted_products(root: String, model: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var dir := Rewriter.parent_dir(model)
	var base := model.get_file().get_basename()
	for name in embedded_image_names(Rewriter.abs_path(root, model)):
		for ext in IMAGE_EXTS:
			var p := Rewriter.join(dir, "%s_%s.%s" % [base, name, ext])
			if FileAccess.file_exists(Rewriter.abs_path(root, p)) and not p in out:
				out.append(p)
	var imp := Rewriter.abs_path(root, model + ".import")
	if FileAccess.file_exists(imp):
		var cfg := ConfigFile.new()
		if cfg.load(imp) == OK:
			var found: PackedStringArray = []
			_collect_res_strings(cfg.get_value("params", "_subresources", {}), found)
			for r in found:
				var p := Rewriter.normalize(r)
				if p != Rewriter.INVALID and FileAccess.file_exists(Rewriter.abs_path(root, p)) and not p in out:
					out.append(p)
	return out


static func _collect_res_strings(v: Variant, out: PackedStringArray) -> void:
	match typeof(v):
		TYPE_STRING, TYPE_STRING_NAME:
			if str(v).begins_with("res://"):
				out.append(str(v))
		TYPE_DICTIONARY:
			for k in v:
				_collect_res_strings(v[k], out)
		TYPE_ARRAY:
			for x in v:
				_collect_res_strings(x, out)


## Names Godot gives embedded (bufferView / data: URI) images of a .glb / .gltf when extracting.
static func embedded_image_names(abs_file: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var json_text := ""
	if abs_file.get_extension().to_lower() == "glb":
		var f := FileAccess.open(abs_file, FileAccess.READ)
		if f == null or f.get_length() < 20:
			return out
		if f.get_32() != 0x46546C67:  # "glTF"
			return out
		f.get_32()  # version
		f.get_32()  # total length
		var chunk_len := f.get_32()
		if f.get_32() != 0x4E4F534A:  # "JSON"
			return out
		json_text = f.get_buffer(chunk_len).get_string_from_utf8()
	else:
		json_text = FileAccess.get_file_as_string(abs_file)
	var data: Variant = JSON.parse_string(json_text)
	if typeof(data) != TYPE_DICTIONARY:
		return out
	var images: Array = data.get("images", [])
	for i in images.size():
		var img: Dictionary = images[i]
		var embedded: bool = img.has("bufferView") or str(img.get("uri", "")).begins_with("data:")
		if not embedded:
			continue
		var name := str(img.get("name", ""))
		for candidate in [name, name.get_basename(), name.validate_filename(), str(i)]:
			var c := str(candidate)
			if not c.is_empty() and not c in out:
				out.append(c)
	return out


static func _check_conflicts(root: String, file_moves: Dictionary, errors: PackedStringArray) -> void:
	var seen := {}
	for src in file_moves:
		var dst: String = file_moves[src]
		if seen.has(dst):
			errors.append("both %s and %s would move to %s" % [seen[dst], src, dst])
			continue
		seen[dst] = src
		if Rewriter.is_excluded_dir(dst.get_slice("/", 0)):
			errors.append("%s -> %s: destination is inside an excluded directory" % [src, dst])
		var dst_abs := Rewriter.abs_path(root, dst)
		# Never detach resource identity or let Godot inherit stale destination metadata.
		if str(src).get_extension() in ["uid", "import"]:
			var suffix := "." + str(src).get_extension()
			var owner := str(src).trim_suffix(suffix)
			if not file_moves.has(owner) or dst != str(file_moves[owner]) + suffix:
				errors.append("move %s together with its resource %s" % [src, owner])
		elif dst.to_lower() != str(src).to_lower():
			for suffix in SIDECARS:
				if not file_moves.has(dst + suffix) and FileAccess.file_exists(dst_abs + suffix):
					errors.append("destination metadata already exists: %s%s" % [dst, suffix])
		var occupied := FileAccess.file_exists(dst_abs) or DirAccess.dir_exists_absolute(dst_abs)
		if occupied and not file_moves.has(dst) and dst.to_lower() != str(src).to_lower():
			errors.append("destination already exists: %s (moving %s)" % [dst, src])


# ---------------------------------------------------------------- risk analysis

## Warnings the rewrite cannot fix by itself. Returns PackedStringArray of "file:line: ..." lines.
static func analyze(root: String, map: Dictionary) -> PackedStringArray:
	var warnings: PackedStringArray = []
	var sources: Array = map.files.keys()
	var top := Rewriter.top_level_entries(root)
	for rel in Rewriter.list_files(root):
		if not Rewriter.is_text_file(rel):
			continue
		var loaded: Variant = Rewriter.read_text(Rewriter.abs_path(root, rel))
		if loaded == null:
			continue
		var text: String = loaded
		var code_file := rel.get_extension().to_lower() in CODE_EXTS
		for ref in Rewriter.scan_refs(rel, text, top):
			if not ref.prefix or not (str(ref.raw).begins_with("res://") or (code_file and ref.quoted)):
				continue
			var c: Variant = Rewriter.resolve_ref(root, map, ref)
			if c == null:
				c = ref.cands[0]
			var pfx: String = c.path
			if str(ref.raw).ends_with("/"):
				pfx += "/"
			var mapped := Rewriter.map_path(map, str(c.path))
			if str(ref.raw).ends_with("/"):
				mapped += "/"
			for s in sources:
				var src: String = s
				if not src.begins_with(pfx) or src == pfx.trim_suffix("/") or src.ends_with(".import") or src.ends_with(".uid"):
					continue
				var expect: String = map.files[src]
				if mapped + src.substr(pfx.length()) != expect:
					warnings.append("%s:%d: dynamic path prefix '%s' + name: %s moves to %s, outside '%s'; code that builds paths from this prefix will break" \
						% [rel, ref.line, ref.raw, src, expect, mapped])
					break
	for src in sources:
		var s: String = src
		var dst: String = map.files[s]
		if Rewriter.parent_dir(s) == Rewriter.parent_dir(dst):
			continue
		var ext := s.get_extension().to_lower()
		if ext == "py":
			var text := FileAccess.get_file_as_string(Rewriter.abs_path(root, s))
			var lines := text.split("\n")
			for i in lines.size():
				var l := lines[i]
				if l.contains("__file__") and not Rewriter._py_has_parents(l):
					warnings.append("%s:%d: uses __file__ relative to its folder (%s); the folder changes to %s - check sibling imports / paths" \
						% [s, i + 1, l.strip_edges(), Rewriter.parent_dir(dst)])
		elif ext == "cs":
			warnings.append("%s -> %s: C# file moved; make sure the .csproj still compiles it" % [s, dst])
	return warnings


# ---------------------------------------------------------------- execution

## Moves every file (git mv when tracked and `use_git`), creating folders, resolving chains and
## swaps, then removes folders left empty. Returns {ok, errors, moved: int, git: int}.
static func execute(root: String, file_moves: Dictionary, use_git := true) -> Dictionary:
	var errors: PackedStringArray = []
	var tracked := git_tracked(root) if use_git else {}
	var pending: Array = []
	for s in file_moves:
		pending.append([str(s), str(file_moves[s])])
	var moved := 0
	var via_git := 0
	var tmp_index := 0
	while not pending.is_empty():
		var srcs := {}
		for m in pending:
			srcs[m[0]] = true
		var pick := -1
		for i in pending.size():
			if not srcs.has(pending[i][1]) or str(pending[i][1]).to_lower() == str(pending[i][0]).to_lower():
				pick = i
				break
		if pick < 0:
			# A swap / cycle: park one source under a temporary name first.
			var m0: Array = pending[0]
			tmp_index += 1
			var tmp := "%s.path_guard_tmp%d" % [m0[0], tmp_index]
			var err0 := _move_one(root, m0[0], tmp, tracked)
			if not err0.is_empty():
				errors.append(err0)
				break
			if tracked.has(m0[0]):
				tracked[tmp] = true
			m0[0] = tmp
			continue
		var m: Array = pending[pick]
		pending.remove_at(pick)
		var err := _move_one(root, m[0], m[1], tracked)
		if not err.is_empty():
			errors.append(err)
			break
		moved += 1
		if tracked.has(m[0]):
			via_git += 1
	if errors.is_empty():
		var dirs := {}
		for s in file_moves:
			var d := Rewriter.parent_dir(str(s))
			while not d.is_empty():
				dirs[d] = true
				d = Rewriter.parent_dir(d)
		var ordered: Array = dirs.keys()
		ordered.sort_custom(func(a, b): return str(a).count("/") > str(b).count("/"))
		for d in ordered:
			_remove_if_empty(Rewriter.abs_path(root, d))
	return {"ok": errors.is_empty(), "errors": errors, "moved": moved, "git": via_git}


static func _move_one(root: String, src: String, dst: String, tracked: Dictionary) -> String:
	var dst_abs := Rewriter.abs_path(root, dst)
	DirAccess.make_dir_recursive_absolute(dst_abs.get_base_dir())
	if tracked.has(src):
		var out: Array = []
		var code := OS.execute("git", ["-C", root, "mv", "--", src, dst], out, true)
		if code != 0:
			return "git mv %s %s failed: %s" % [src, dst, "".join(out).strip_edges()]
		return ""
	var err := DirAccess.rename_absolute(Rewriter.abs_path(root, src), dst_abs)
	if err != OK:
		return "rename %s -> %s failed (%s)" % [src, dst, error_string(err)]
	return ""


static func _remove_if_empty(abs_dir: String) -> void:
	var d := DirAccess.open(abs_dir)
	if d == null:
		return
	d.include_hidden = true
	if d.get_files().is_empty() and d.get_directories().is_empty():
		DirAccess.remove_absolute(abs_dir)


## Tracked files of the git work tree at `root` (repo-relative to root), or {} outside git.
static func git_tracked(root: String) -> Dictionary:
	var out: Array = []
	var code := OS.execute("git", ["-C", root, "-c", "core.quotepath=off", "ls-files", "--full-name", "--", "."], out, true)
	var tracked := {}
	if code != 0 or out.is_empty():
		return tracked
	var prefix_out: Array = []
	OS.execute("git", ["-C", root, "rev-parse", "--show-prefix"], prefix_out, true)
	var prefix := "".join(prefix_out).strip_edges()
	for line in str(out[0]).split("\n", false):
		var p := line.strip_edges()
		if p.is_empty():
			continue
		if not prefix.is_empty():
			if not p.begins_with(prefix):
				continue
			p = p.substr(prefix.length())
		tracked[p] = true
	return tracked
