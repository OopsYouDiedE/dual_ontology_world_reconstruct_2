extends RefCounted
## Swap meshes on the live controller without replacing its animation or IK.
const Paint := preload("res://tools/character_fit/PortraitMaterials.gd")
const Cast := preload("res://gameplay/crossing/ProductionCast.gd")
const MODES := ["场景光照 · 原画投影", "场景光照 · UV 图集", "原画平涂", "演示厅服装"]
var mode := 0
var actors := {}
var player: ShoulderPlayer3D
var rig: Skeleton3D


func setup(owner_player: ShoulderPlayer3D) -> void:
	player = owner_player
	rig = player.visual.get_meta("skeleton", null) as Skeleton3D
	if rig and player.visual.has_meta("scholar_layers"):
		player.visual.set_meta("gallery_pair",true)
		refresh()


func _load(id: String, kind: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(Paint.DIR + id + "_gallery_" + kind + ".glb",state) != OK:
		return null
	return doc.generate_scene(state) as Node3D


func _build(id: String) -> bool:
	var body := _load(id,"sculpt")
	var locks := _load(id,"locks")
	if not body or not locks:
		if body:
			body.free()
		if locks:
			locks.free()
		return false
	var holder := Node3D.new()
	rig.add_child(holder)
	holder.add_child(body)
	var paint := Paint.new()
	var image := Image.load_from_file("res://docs/rendering/stepped_alley/" + id +
			("_body.png" if id == "quer" else "_body_v2.png"))
	if image == null or image.is_empty():
		holder.free()
		return false
	image.generate_mipmaps()
	paint.body_sheet = ImageTexture.create_from_image(image)
	paint.direct = paint.direct_material(id)
	paint.shade(holder,1.0)
	holder.add_child(locks)
	paint.paint_locks(locks,id)
	var variants := {}
	var slots := []
	for part: MeshInstance3D in holder.find_children("*","MeshInstance3D",true,false):
		var donor := part.get_node_or_null(part.skeleton) as Skeleton3D
		if not donor or not part.skin:
			holder.free()
			return false
		var skin := part.skin.duplicate() as Skin
		for i in skin.get_bind_count():
			var bone := skin.get_bind_name(i)
			if bone == &"":
				bone = donor.get_bone_name(skin.get_bind_bone(i))
			var index := rig.find_bone(bone)
			if index < 0:
				holder.free()
				return false
			skin.set_bind_name(i,bone)
			skin.set_bind_bone(i,index)
		part.skin = skin
		part.skeleton = part.get_path_to(rig)
		var layers: Array = player.visual.get_meta("scholar_layers", [])
	if layers.is_empty() or not (layers[0] is MeshInstance3D):
		holder.free()
		return false
	var reference: MeshInstance3D = layers[0]
		part.cast_shadow = reference.cast_shadow
		part.transparency = reference.transparency
		part.extra_cull_margin = 1.0
		part.set_meta("whitebox_preserve",true)
		for surface in part.mesh.get_surface_count():
			var mat := part.get_surface_override_material(surface) as ShaderMaterial
			if not mat:
				continue
			if body.is_ancestor_of(part):
				mat.set_shader_parameter("gallery_skin",true)
				if mat.next_pass is ShaderMaterial:
					(mat.next_pass as ShaderMaterial).set_shader_parameter("gallery_skin",true)
			var source := mat.shader
			if not variants.has(source):
				var flat := Shader.new()
				flat.code = source.code.replace("render_mode ", "render_mode unshaded, ")
				variants[source] = flat
			var flat_mat := ShaderMaterial.new()
			flat_mat.shader = variants[source]
			for param in source.get_shader_uniform_list():
				var value: Variant = mat.get_shader_parameter(param.name)
				if value != null:
					flat_mat.set_shader_parameter(param.name,value)
			flat_mat.next_pass = mat.next_pass
			slots.append([part,surface,mat,flat_mat])
	actors[id] = {"root":holder,"body":paint.body_materials,"slots":slots}
	player._collect_geoms()
	return true


func refresh() -> String:
	if not rig or not player.visual.has_meta("gallery_pair"):
		return ""
	var id := "quer" if player.hero_id == "quer" else "detective"
	if mode != 3 and not actors.has(id) and not _build(id):
		mode = 3
		push_warning("Gallery skin unavailable: " + id)
	for key in actors:
		actors[key].root.visible = mode != 3 and key == id
	if mode == 3:
		Cast.set_outfit(player.visual,player.outfit)
	else:
		for part in player.visual.get_meta("scholar_layers"):
			part.hide()
		var data: Dictionary = actors[id]
		for slot in data.slots:
			slot[0].set_surface_override_material(slot[1],slot[3] if mode == 2 else slot[2])
		for mat in data.body:
			mat.set_shader_parameter("use_sheet",mode != 1)
	return ("雀儿" if id == "quer" else "侦探") + " · " + MODES[mode]


func switch_role() -> String:
	var id := Cast.cycle_actor(player.visual)
	if not id.is_empty():
		player.hero_id = id
	return refresh()
