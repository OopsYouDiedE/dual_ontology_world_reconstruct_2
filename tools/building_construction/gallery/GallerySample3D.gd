@tool
class_name GallerySample3D
extends "res://scenes/components/structure/StructurePiece3D.gd"
## A specimen for the demo gallery's render and UI halls: the same little set of shapes (or a
## character, or a floor marking) dressed by one of the project's renderers. `variant` picks
## the preset inside that renderer, so a GalleryDemo3D can cycle it like any other parameter.
## Everything is generated (rebuilt on change), so it shows in the editor exactly as in game.

enum Kind { HALL_FINISH, PAINTED, PBR_PRESET, KITCHEN, FURNITURE_PRESET, CHARACTER, PLAIN, RINGS, LEVER }

const RenderProfile := preload("res://scenes/components/rendering/AcademyRenderProfile.gd")
const Painted := preload("res://scenes/components/rendering/surfaces/PaintedSurface.gd")
const FurnitureCatalog := preload("res://scenes/components/shared/AcademyFurnitureCatalog.gd")
const Cast := preload("res://scenes/rogue_crossing/ProductionCast.gd")
const TILE := preload("res://scenes/components/rendering/surfaces/AcademyTile.gdshader")
const KITCHEN := preload("res://scenes/components/rendering/surfaces/KitchenFinish.gdshader")
const KitchenMasks := preload("res://scenes/rogue_view/render/KitchenSurfaceMasks.gd")

## Variant tables: [label, data] per kind.
const VARIANTS := {
	Kind.HALL_FINISH: [["石灰墙面", {"pigment": "b9b2a2"}], ["胡桃木（wood）", {"pigment": "6b4a33", "wood": true}], ["红毯（runner）", {"pigment": "7a2e28", "runner": true}], ["拱顶淡彩（pale_wash）", {"pigment": "8e9aa6", "pale_wash": 0.6}], ["关闭三渲二（toon_on = false）", {"pigment": "b9b2a2", "toon": false}]],
	Kind.PAINTED: [["walnut", "53616b"], ["oxblood", "687884"], ["dark", "303940"], ["paper", "d9d5bd"], ["ivory", "d3d0bf"], ["ink", "30333a"]],
	Kind.PBR_PRESET: [["brass 黄铜", ["brass", "b08d45"]], ["iron 铁", ["iron", "4a4a4c"]], ["glass 玻璃", ["glass", "9fc4d8"]], ["door_green 门漆", ["door_green", "2f5a45"]], ["brick 砖", ["brick", "8a4c3a"]], ["chalk 粉笔", ["chalk", "e8e4da"]], ["amber 琥珀灯", ["amber", "e0a040"]]],
	Kind.KITCHEN: [["AcademyTile 地砖", ["tile", false]], ["AcademyTile 墙砖", ["tile", true]], ["KitchenFinish 灰泥", ["kitchen", false]], ["KitchenFinish 木作", ["kitchen", true]]],
	Kind.FURNITURE_PRESET: [["walnut_varnish 胡桃木清漆", "walnut_varnish"], ["oak_aged 陈年橡木", "oak_aged"], ["brass_antique 拉丝黄铜", "brass_antique"], ["iron_wrought 锻铁", "iron_wrought"], ["linen_cream 亚麻", "linen_cream"], ["wool_baize 毛呢", "wool_baize"], ["leather_oxblood 牛血皮革", "leather_oxblood"], ["beeswax_candle 蜂蜡", "beeswax_candle"], ["slate_honed 磨光石板", "slate_honed"]],
	Kind.CHARACTER: [["霍铎 Hale", "hale"], ["侦探 Detective", "detective"], ["奎尔 Quer", "quer"], ["卢西安 Lucian", "lucian"]],
	Kind.PLAIN: [["StandardMaterial3D（对照）", "9a9a96"]],
	Kind.RINGS: [["交互三态距离", [2.85, 4.6, 9.5]]],
	Kind.LEVER: [["闸杆（抬起）", false], ["闸杆（拉下）", true]],
}

@export var kind: Kind = Kind.HALL_FINISH:
	set(v): kind = v; mesh_changed()
@export var variant := 0:
	set(v): variant = v; mesh_changed()
## Show the variant name under the specimen.
@export var show_label := true:
	set(v): show_label = v; mesh_changed()

func plan_kind() -> String:
	return "sample"

func plan_label() -> String:
	return variant_label()

func plan_outline() -> PackedVector2Array:
	var r := 9.5 if kind == Kind.RINGS else 0.5
	return PackedVector2Array([to_plan(Vector3(-r, 0, -r)), to_plan(Vector3(r, 0, -r)), to_plan(Vector3(r, 0, r)), to_plan(Vector3(-r, 0, r))])

func variants() -> Array:
	return VARIANTS[kind]

func variant_label() -> String:
	var list := variants()
	return str(list[posmod(variant, list.size())][0])

func _data() -> Variant:
	var list := variants()
	return list[posmod(variant, list.size())][1]

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()
	match kind:
		Kind.CHARACTER:
			var holder := Node3D.new()
			holder.name = "Figure"
			add_child(holder)
			Cast.attach_hero(holder, str(_data()))
			_plinth(Vector3(1.2, 0.08, 1.2), 0.0)
		Kind.RINGS:
			_rings(_data())
		Kind.LEVER:
			_lever(bool(_data()))
		_:
			_plinth(Vector3(1.5, 0.8, 1.0), 0.8)
			_specimens(_material())
	if show_label:
		var l := Label3D.new()
		l.name = "VariantLabel"
		l.text = variant_label()
		l.pixel_size = 0.0035
		l.font_size = 40
		l.outline_size = 8
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.modulate = Color(0.95, 0.93, 0.88)
		l.render_priority = 110
		l.position = Vector3(0, 2.2 if kind == Kind.CHARACTER else (0.25 if kind == Kind.RINGS else 1.75), 0)
		add_child(l)

func _material() -> Material:
	var d = _data()
	match kind:
		Kind.HALL_FINISH:
			var m := RenderProfile.make_hall_finish(Color(d.pigment), 0.84, 0.075, d.get("wood", false), d.get("runner", false), 0.0, d.get("pale_wash", 0.0))
			m.set_shader_parameter("toon_on", d.get("toon", true))
			return m
		Kind.PAINTED:
			return Painted.make(Color(d))
		Kind.PBR_PRESET:
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(d[1])
			RenderProfile.apply_material_preset(s, d[0])
			return s
		Kind.KITCHEN:
			var k := ShaderMaterial.new()
			if d[0] == "tile":
				k.shader = TILE
				k.set_shader_parameter("wall", d[1])
			else:
				k.shader = KITCHEN
				k.set_shader_parameter("wear_masks", KitchenMasks.kitchen_texture())
				k.set_shader_parameter("base", Color("c9c0ad"))
				k.set_shader_parameter("timber", d[1])
			return k
		Kind.FURNITURE_PRESET:
			return FurnitureCatalog.material(str(d))
	var plain := StandardMaterial3D.new()
	plain.albedo_color = Color(str(d))
	return plain

## A pedestal; `top` = height of its top face.
func _plinth(size: Vector3, top: float) -> void:
	var p := MeshInstance3D.new()
	p.name = "Plinth"
	var b := BoxMesh.new()
	b.size = Vector3(size.x, maxf(top, size.y), size.z)
	p.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.21, 0.23)
	m.roughness = 0.8
	p.material_override = m
	p.position.y = b.size.y * 0.5
	add_child(p)

## Sphere, box and a fluted drum: curved, flat and grooved surfaces under one material.
func _specimens(m: Material) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.24
	sphere.height = 0.48
	var box := BoxMesh.new()
	box.size = Vector3(0.36, 0.36, 0.36)
	var drum := CylinderMesh.new()
	drum.top_radius = 0.16
	drum.bottom_radius = 0.2
	drum.height = 0.6
	drum.radial_segments = 12
	for spec in [["Sphere", sphere, Vector3(-0.45, 1.04, 0)], ["Box", box, Vector3(0.05, 0.98, 0.05)], ["Drum", drum, Vector3(0.5, 1.1, -0.05)]]:
		var mi := MeshInstance3D.new()
		mi.name = spec[0]
		mi.mesh = spec[1]
		mi.material_override = m
		mi.position = spec[2]
		if spec[0] == "Box":
			mi.rotation.y = 0.6
		add_child(mi)

## Flat rings on the floor at the interaction HUD's three distances.
func _rings(radii: Array) -> void:
	var colors := [Color(0.35, 0.9, 0.55), Color(0.95, 0.8, 0.3), Color(0.55, 0.7, 0.95)]
	var names := ["SELECTED 选中 2.85 m", "ACTIVATABLE 可触发 4.6 m", "POTENTIAL 可见 9.5 m"]
	for i in radii.size():
		var r: float = radii[i]
		var ring := MeshInstance3D.new()
		ring.name = "Ring%d" % i
		var t := TorusMesh.new()
		t.inner_radius = r - 0.04
		t.outer_radius = r + 0.04
		t.rings = 64
		ring.mesh = t
		ring.scale = Vector3(1, 0.15, 1)
		ring.position.y = 0.06
		var m := StandardMaterial3D.new()
		m.albedo_color = colors[i]
		m.emission_enabled = true
		m.emission = colors[i]
		m.emission_energy_multiplier = 0.6
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override = m
		add_child(ring)
		var tag := Label3D.new()
		tag.name = "RingTag%d" % i
		tag.text = names[i]
		tag.pixel_size = 0.004
		tag.font_size = 36
		tag.outline_size = 8
		tag.modulate = colors[i]
		tag.render_priority = 110
		tag.rotation.x = -PI * 0.5
		tag.position = Vector3(0, 0.08, r + 0.3)
		add_child(tag)

## A floor lever: post, pivot and handle (pulled = tipped forward towards +Z).
func _lever(pulled: bool) -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.2, 0.19, 0.18)
	iron.metallic = 0.7
	iron.roughness = 0.45
	var base := MeshInstance3D.new()
	base.name = "Base"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.5, 0.4)
	base.mesh = bm
	base.material_override = iron
	base.position.y = 0.25
	add_child(base)
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	pivot.position.y = 0.5
	pivot.rotation.x = 0.9 if pulled else -0.5
	add_child(pivot)
	var handle := MeshInstance3D.new()
	handle.name = "Handle"
	var hm := CylinderMesh.new()
	hm.top_radius = 0.035
	hm.bottom_radius = 0.035
	hm.height = 0.9
	handle.mesh = hm
	handle.material_override = iron
	handle.position.y = 0.45
	pivot.add_child(handle)
	var knob := MeshInstance3D.new()
	knob.name = "Knob"
	var km := SphereMesh.new()
	km.radius = 0.08
	km.height = 0.16
	knob.mesh = km
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.75, 0.18, 0.12)
	knob.material_override = red
	knob.position.y = 0.92
	pivot.add_child(knob)
