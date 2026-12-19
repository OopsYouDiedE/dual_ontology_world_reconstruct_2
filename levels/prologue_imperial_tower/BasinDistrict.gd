@tool
extends RefCounted
## The city ends at the west bridgehead. Leave the mist sea, tower axis and
## airship approach open. Scenery has no physics and never supplies route floor.
const Builder := preload("res://world/structure/TerraceMesh.gd")
const DISTRICT := preload("res://framework/rendering/surfaces/BasinDistrict.gdshader")
const ROCK := Color("615765")
const STONE := Color("a79686")
## Flanking newsprint-sketch memory boundary silhouettes outside the 10-segment Chongqing spine.
const MEMORY_FADE_SILHOUETTES: Array[Dictionary] = [
	{"name": "MemoryFade_ValleyWest_01", "pos": Vector3(-34.0, 4.0, -16.0), "size": Vector3(12.0, 20.0, 18.0)},
	{"name": "MemoryFade_ValleyEast_01", "pos": Vector3(36.0, 4.0, -6.0), "size": Vector3(14.0, 20.0, 14.0)},
	{"name": "MemoryFade_AvenueNorth_01", "pos": Vector3(96.0, 22.0, -64.0), "size": Vector3(20.0, 22.0, 12.0)},
	{"name": "MemoryFade_AvenueSouth_01", "pos": Vector3(104.0, 22.0, -4.8), "size": Vector3(20.0, 22.0, 12.0)},
]

var batch := Builder.new()
var rng := RandomNumberGenerator.new()
var lots: Array[Rect2] = []

# Each plot descends into mist. The lower walls flare out below the cornice.
func _pier(x: float, z: float, w: float, d: float, y: float) -> void:
	var section := Vector2(w,d)
	var base := Vector3(x,-16.5,z)
	batch.volume(base,section*1.04,y+15.9,0,ROCK,Vector2.ONE/1.04)
	batch.volume(Vector3(x,y-0.6,z),section+Vector2.ONE*0.36,0.6,2,STONE)


func _row(start: float, end: float, z: float, h: float, depth: float, side := false) -> void:
	var cursor := start
	while cursor < end-7.0:
		var w := minf(rng.randf_range(8.0,15.0),end-cursor)
		var d := depth * rng.randf_range(0.75,1.0)
		var y := h + rng.randf_range(-2.0,1.0)
		var p := Vector3(cursor+w*0.5,y,z+rng.randf_range(-0.8,0.8))
		if side:
			p = Vector3(p.z,y,p.x)
		var size := Vector2(d,w) if side else Vector2(w,d)
		var floors := rng.randi_range(2,5)
		var style := rng.randi_range(0,3)
		cursor += w + rng.randf_range(0.5,2.4)
		var parcel := Rect2(Vector2(p.x,p.z)-size*0.5,size).grow(0.21)
		var overlaps := false
		for other in lots:
			if parcel.intersects(other):
				overlaps = true
				break
		if overlaps:
			continue
		lots.append(parcel)
		_pier(p.x,p.z,size.x,size.y,y)
		batch.house(p,size - Vector2.ONE*1.1,floors,style)


func build(node: MeshInstance3D, night: bool, city_seed: int) -> void:
	if node == null:
		return
	lots.clear()
	batch = Builder.new()
	rng.seed = city_seed
	for item in MEMORY_FADE_SILHOUETTES:
		var corner: Vector3 = item.pos - item.size * 0.5
		lots.append(Rect2(corner.x,corner.z,item.size.x,item.size.z))
	# Plinths to the actual undersides of the context buildings, bridge
	# abutments and suspended streets, not a continuous flat ground plane.
	for p in [
		[-12.8,-0.5,9,8.6,-3.55], [8.4,-17.5,9,13,-3.12], [-21.5,-17.5,9,9,1.25],
		[-8,-35.5,9,13,0.46], [26,-54.2,9,13,8.88], [68,-65.5,9,9,13.68],
		[0,-10,6,29,-0.51], [-8,-26,17,4,0.06], [-14,-14.5,4,18.2,0.05],
		[19,-26,8.6,36,-4.39], [24,-44,16,6.55,0.08], [38,-34.6,11.7,25,0.08],
		[45.75,-21.9,19.7,4.3,9.9], [54,-40,5.8,5.4,0.1], [53.8,-56,3.1,4.8,16.53],
		[84,-56,11.8,9.7,15.05], [80,-42.9,4.6,13,15.86], [76,-42.5,3.1,12.8,17.74], [79.75,-32.4,4.25,7,17.72],
		[101,-36,37.7,25,15.67], [101,-18,20,11,17.68],
	]:
		_pier(p[0],p[1],p[2],p[3],p[4])
		lots.append(Rect2(p[0]-p[2]*0.5,p[1]-p[3]*0.5,p[2],p[3]))
	for x in [57.0,63.0,69.0,75.0]:
		_pier(x,-55.64,5.95,4.0,14.02+(x-54)*0.6/28.0)
		lots.append(Rect2(x-2.975,-57.64,5.95,4.0))
	# Lower water-front and the terraces visible between the two bridges.
	_row(24,53,-16.0,-3,5)
	_row(58,73,-46,-3,10)
	_row(58,73,-33,2,11)
	_row(58,88,-19,4,11)
	_row(33,52,-55,2,11)
	_row(-25,15,-51.8,0,15)
	_row(-25,57,-66.7,7,9)
	_row(107,120,-60,10,15)
	_row(-60,-29,-34,2,13,true)
	_row(-60,5,-49,10,13,true)
	for i in 3:
		_row(-41,119,-80-i*16,11+i*9,13)
		_row(-40,119.5,19+i*16,5+i*9,13)
		_row(-111,58,-65-i*16,9+i*7,13,true)
	# Uneven descending skirts around the ridge instead of a rectangular
	# skyline cut-off. Keep the entire x >= 120 tower vista unobstructed.
	for i in 4:
		_row(-44+i*9,108-i*18,-129-i*15,23-i*9,12)
		_row(-79+i*19,117-i*22,68+i*16,18-i*7,13)
		_row(-116+i*16,60-i*10,-113-i*15,15-i*7,12,true)
	node.mesh = batch.mesh()
	node.set_meta(&"houses",batch.houses)
	var mat := ShaderMaterial.new()
	mat.shader = DISTRICT
	mat.resource_name = "BasinDistrict"
	mat.set_shader_parameter(&"night", night)
	if node.mesh != null and node.mesh.get_surface_count() > 0:
		node.mesh.surface_set_material(0, mat)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func boundary(size: Vector3, elevation: float, variant: int) -> ArrayMesh:
	var block := Builder.new()
	var floors := maxi(2, floori((size.y-2) / 3.1))
	var base := size.y*0.5 - 2.23 - floors*3.1
	var foot := -16.0 - elevation
	var plan := Vector2(size.x,size.z)
	block.volume(Vector3.UP*foot,plan,base-foot,0,ROCK)
	block.house(Vector3.UP*base,plan-Vector2.ONE,floors,variant%4)
	return block.mesh()
