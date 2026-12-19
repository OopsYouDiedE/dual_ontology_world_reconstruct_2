extends RefCounted
## Physical cores, not the full crowns, handles and chains. Dimensions in local
## metres, with asymmetric offsets for the cart shafts and the stool group.
const CORES := {
	"HuanggeTree_PlazaCanopy": [0.42, 0.42, 2.6],
	"CastIronGasLamp_1900": [0.15, 0.15, 3.6],
	"WoodenTelegraphPole_1900": [0.12, 0.12, 5.8],
	"StoneBollard_Chain": [0.15, 0.15, 0.94],
	"BambooTeaStool_Table": [0.60, 0.60, 0.9, 0.18, 0.18],
	"EnamelStreetSign_Post": [0.12, 0.12, 2.4],
	"CoalBrazier_Stove": [0.18, 0.18, 0.66],
	"StoneDrainGrate_Curb": [0.43, 0.21, 0.16],
	"HangingClothSign_Banner": [0.12, 0.12, 3.2],
	"WoodenHandcart_RickshawWheel": [0.5, 0.95, 0.82, 0.0, -0.32],
}

static func core(key: String) -> AABB:
	if not CORES.has(key):
		return AABB()
	var spec: Array = CORES[key]
	var base := Vector3(spec[3], 0, spec[4]) if spec.size() > 3 else Vector3.ZERO
	var lower := base - Vector3(spec[0], 0, spec[1])
	return AABB(lower, Vector3(spec[0] * 2, spec[2], spec[1] * 2))


static func add_colliders(parent: Node3D, recipe: Dictionary) -> void:
	if parent == null:
		return
	var body := StaticBody3D.new()
	body.name = "StreetFurniture"
	body.collision_layer = 4 # Props, never the layer-1 support surface
	body.collision_mask = 0
	for key in CORES:
		if key == "StoneDrainGrate_Curb":
			continue
		var raw_items: Variant = recipe.get(key, [])
		if not (raw_items is Array):
			continue
		var items: Array = raw_items
		if items.is_empty():
			continue
		var box := core(key)
		var shape := BoxShape3D.new()
		shape.size = box.size
		for i in items.size():
			var node := CollisionShape3D.new()
			node.name = "%s_%d" % [key, i]
			node.shape = shape
			node.transform = items[i] * Transform3D(Basis.IDENTITY, box.get_center())
			body.add_child(node)
	if body.get_child_count() == 0:
		body.free()
		return
	parent.add_child(body)
