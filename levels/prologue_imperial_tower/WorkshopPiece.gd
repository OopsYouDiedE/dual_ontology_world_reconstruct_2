@tool
extends "res://levels/prologue_imperial_tower/CityPiece.gd"
## A proposed original design, editable independently of the survey.
const Workshop := preload("res://world/structure/WorkshopFinish.gd")
@export_enum("Canal", "Terrace", "Cliff", "Lotus", "Petal", "Willow", "Bamboo", "Grass", "Camellia", "Pine", "TileRoof", "Canopy", "Warehouse", "Townhouse", "Arcade", "Viaduct", "Fence", "Pier", "Stair", "Window", "Screen", "Gate", "Lightbox", "Shutter", "Cabinet", "Chest", "Settle", "Desk", "Bookcase", "Crate", "Flywheel", "CableDrum", "Valve", "Vase", "Urn", "Kettle", "Barrel", "Beacon", "Pendant", "Bollard", "StreetLamp",
	"RoundColumn", "StonePedestal", "CornerPost", "IronCapital", "StiltBent", "BundledPier", "FootCollar", "LintelGate",
	"Dougong", "RainbowBeam", "KingTruss", "PurlinRack", "Cantilever", "CeilingGrid", "FloorJoist", "CarvedBeam",
	"HipRoof", "GableInfill", "EaveTile", "DoubleEave", "FlyingCorner", "TileField", "RidgeCrest", "RidgeStack",
	"EarthWall", "TimberBay", "SkirtWall", "HangingWall", "FireWall", "StoneRevetment", "BrickArch", "Fanlight",
	"BayWindow", "DiamondTransom", "PaperSlider", "PanelSlider", "StudDoor", "SixLight", "Dormer", "SillFrame",
	"SpiralStair", "CurvedFlight", "StairCabinet", "Landing", "ServiceLadder", "StairWell", "StoneFlight", "BalconyRail",
	"BridgeAbutment", "PileDock", "CoveredWalk", "ArchedSpan", "BambooHedge", "WovenFence", "PagodaDrum", "GateCanopy",
	"RainHopper", "RoofVent", "HangingLamp", "StoneLight", "WallSconce", "BambooShade", "RainAwning", "DoorPull",
	"Cedar", "Maple", "Oak", "ReedBamboo", "MossRock", "GardenStone", "Chrysanthemum", "Yew",
	"WellHouse", "WaterWheel", "Cistern", "Sluice", "Chimney", "Cookstove", "Lookout", "BambooBlind",
	"ToolRack", "WallCupboard", "WindowBench", "CashDesk", "ScrollStand", "Parasol", "MedicineSet", "HangingScroll") var pattern := "Townhouse":
	set(value):
		pattern = value
		shape_changed()
@export_range(.001,50000,.001,"or_greater") var width := 1.0:
	set(value):
		width = maxf(.001,value)
		shape_changed()
@export_range(.001,50000,.001,"or_greater") var height := 1.0:
	set(value):
		height = maxf(.001,value)
		shape_changed()
@export_range(.001,50000,.001,"or_greater") var depth := 1.0:
	set(value):
		depth = maxf(.001,value)
		shape_changed()
@export_range(1,10) var bays := 5:
	set(value):
		bays = clampi(value,1,10)
		shape_changed()
@export_range(1,8) var rows := 3:
	set(value):
		rows = clampi(value,1,8)
		shape_changed()
@export_range(0,.38,.01) var curve := .16:
	set(value):
		curve = clampf(value,0,.38)
		shape_changed()
@export_color_no_alpha var tint := Color("c98f5c"):
	set(value):
		tint = value
		mesh_changed()
@export var luminous := false:
	set(value):
		luminous = value
		mesh_changed()
@export var design_seed := 1900:
	set(value):
		design_seed = value
		mesh_changed()
@export var profile := PackedFloat32Array([.5,.6,.7,.6,.4]):
	set(value):
		profile = value if value.size()==5 else profile
		shape_changed()
@export var solid := false:
	set(value):
		solid = value
		mesh_changed()
var _body: StaticBody3D
var _gen_cache := {}

func plan_kind() -> String:
	return "workshop_piece"

func shape_key() -> Array:
	return [pattern,width,height,depth,bays,rows,curve,profile]

func generator() -> RefCounted:
	var key: StringName
	match pattern:
		"RoundColumn", "StonePedestal", "CornerPost", "IronCapital", "StiltBent", "BundledPier", "FootCollar", "LintelGate":
			key = &"columns"
		"Dougong", "RainbowBeam", "KingTruss", "PurlinRack", "Cantilever", "CeilingGrid", "FloorJoist", "CarvedBeam":
			key = &"framing"
		"HipRoof", "GableInfill", "EaveTile", "DoubleEave", "FlyingCorner", "TileField", "RidgeCrest", "RidgeStack":
			key = &"roofs"
		"EarthWall", "TimberBay", "SkirtWall", "HangingWall", "FireWall", "StoneRevetment", "BrickArch", "Fanlight":
			key = &"walls"
		"BayWindow", "DiamondTransom", "PaperSlider", "PanelSlider", "StudDoor", "SixLight", "Dormer", "SillFrame":
			key = &"openings"
		"SpiralStair", "CurvedFlight", "StairCabinet", "Landing", "ServiceLadder", "StairWell", "StoneFlight", "BalconyRail":
			key = &"stairs"
		"BridgeAbutment", "PileDock", "CoveredWalk", "ArchedSpan", "BambooHedge", "WovenFence", "PagodaDrum", "GateCanopy":
			key = &"spans"
		"RainHopper", "RoofVent", "HangingLamp", "StoneLight", "WallSconce", "BambooShade", "RainAwning", "DoorPull":
			key = &"fixtures"
		"Cedar", "Maple", "Oak", "ReedBamboo", "MossRock", "GardenStone", "Chrysanthemum", "Yew":
			key = &"garden"
		"WellHouse", "WaterWheel", "Cistern", "Sluice", "Chimney", "Cookstove", "Lookout", "BambooBlind":
			key = &"utilities"
		"ToolRack", "WallCupboard", "WindowBench", "CashDesk", "ScrollStand", "Parasol", "MedicineSet", "HangingScroll":
			key = &"interior"
		_:
			key = &"workshop"
	if not _gen_cache.has(key):
		match key:
			&"columns": _gen_cache[key] = preload("res://world/structure/StreetColumnsKit.gd").new()
			&"framing": _gen_cache[key] = preload("res://world/structure/StreetFramingKit.gd").new()
			&"roofs": _gen_cache[key] = preload("res://world/structure/StreetRoofsKit.gd").new()
			&"walls": _gen_cache[key] = preload("res://world/structure/StreetWallsKit.gd").new()
			&"openings": _gen_cache[key] = preload("res://world/structure/StreetOpeningsKit.gd").new()
			&"stairs": _gen_cache[key] = preload("res://world/structure/StreetStairsKit.gd").new()
			&"spans": _gen_cache[key] = preload("res://world/structure/StreetSpansKit.gd").new()
			&"fixtures": _gen_cache[key] = preload("res://world/structure/StreetFixturesKit.gd").new()
			&"garden": _gen_cache[key] = preload("res://world/structure/StreetGardenKit.gd").new()
			&"utilities": _gen_cache[key] = preload("res://world/structure/StreetUtilitiesKit.gd").new()
			&"interior": _gen_cache[key] = preload("res://world/structure/StreetInteriorKit.gd").new()
			_: _gen_cache[key] = Workshop.new()
	return _gen_cache[key]

func rebuild() -> void:
	if not is_inside_tree(): return
	if is_instance_valid(_body): _body.free()
	var mesh: ArrayMesh = generator().build(self)
	show_mesh(mesh)
	if mesh == null:
		_bounds = AABB(Vector3(-0.3, 0, -0.3), Vector3(0.6, 0.6, 0.6))
		return
	_bounds = mesh.get_aabb()
	if solid and not Engine.is_editor_hint() and is_visible_in_tree():
		_body = StaticBody3D.new()
		_body.name = "WorkshopCore"
		_body.set_meta(GENERATED_META, true)
		_body.collision_layer = 4
		_body.collision_mask = 0
		var trimesh: Shape3D = mesh.create_trimesh_shape()
		if trimesh == null:
			_body.free()
			_body = null
			return
		var collider := CollisionShape3D.new()
		collider.shape = trimesh
		_body.add_child(collider)
		add_child(_body)

func batch_hillside(target: SurfaceTool, inverse: Transform3D) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_preview) or _preview.mesh == null: return
	preload("res://world/structure/TeaForms.gd").append(target,_preview.mesh,inverse*global_transform)
	_preview.free()


func plan_handles() -> Array:
	return [{"id": &"size", "position": to_plan(Vector3(width*.5,0,depth*.5))},
		{"id": &"move", "position": to_plan(Vector3.ZERO)}]

func handle_height(id: StringName) -> float:
	return height + 0.05 if id == &"size" else height

func set_plan_handle(id: StringName, point: Vector2) -> void:
	if not point.is_finite() or absf(to_scope().basis.determinant()) < 1e-6:
		return
	var local := from_plan(point)
	if id == &"size":
		width = maxf(0.05, absf(local.x)*2.0)
		depth = maxf(0.05, absf(local.z)*2.0)
	else:
		var delta := point - to_plan(Vector3.ZERO)
		if absf(basis.determinant()) < 1e-6:
			return
		var parent_basis := to_scope().basis * basis.inverse()
		if absf(parent_basis.determinant()) < 1e-6:
			return
		position += parent_basis.inverse() * Vector3(delta.x, 0, delta.y)
