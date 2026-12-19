@tool
extends RefCounted
## Original street designs. Normalized local coordinates, +Y up, +Z street.
const BRASS := Color("d69744")
const IRON := Color("273545")
const WOOD := Color("71382b")
const CREAM := Color("ffe3a9")
const JADE := Color("206967")
const TILE := Color("34465b")
const RED := Color("ad3925")
const LIGHT := Color("ffbe61")
var st := SurfaceTool.new()
var cuts: Array[int] = []
var emitted := 0
var scale_size: Vector3
var rng := RandomNumberGenerator.new()
var bays: int
var rows: int
var tint: Color
var curve: float
var profile: PackedFloat32Array
var luminous: bool
static var _shared_mat: StandardMaterial3D
static var _bevel_ring := PackedVector2Array([Vector2(1,.86),Vector2(.86,1),Vector2(-.86,1),Vector2(-1,.86),Vector2(-1,-.86),Vector2(-.86,-1),Vector2(.86,-1),Vector2(1,-.86)])
static var _default_profile := PackedFloat32Array([.5,.6,.7,.6,.4])
static var _book_colors: Array[Color] = [RED, JADE, IRON, CREAM]
static var _unit_rings := {}
static var _signs_i: Array[int] = [-1, 1]
static var _sign_pos_i: Array[int] = [1]
static var _turned_vase: Array[float] = [0,.23,.06,.27,.19,.22,.42,.46,.59,.49,.72,.39,.82,.18,.95,.16,1,.23]
static var _turned_urn: Array[float] = [0,.29,.07,.32,.34,.46,.61,.49,.79,.44,.9,.31,.96,.34,1,.32]
static var _turned_kettle: Array[float] = [0,.23,.08,.29,.28,.34,.47,.3,.55,.2,.59,.23,.65,.07,.7,.045]
static var _turned_beacon: Array[float] = [0,.46,.08,.49,.16,.34,.64,.32,.7,.46,.79,.49,.94,.16,1,.06]
static var _turned_pendant: Array[float] = [0,.14,.06,.23,.15,.25,.28,.42,.47,.48,.68,.42,.81,.25,.89,.24,1,.07]
static var _turned_lamp: Array[float] = [0,.32,.04,.36,.12,.19,.18,.1,.68,.064,.7,.23,.73,.31,.91,.42,.92,.49,.98,.12,1,.05]
static var _turned_bollard: Array[float] = [0,.47,.08,.49,.13,.32,.74,.31,.79,.43,.88,.44,.98,.25,1,.08]
static var _turned_barrel: Array[float] = [0,.39,.11,.42,.35,.47,.53,.48,.76,.46,.93,.42,1,.39]

static func _get_shared_mat() -> StandardMaterial3D:
	if _shared_mat == null:
		_shared_mat = StandardMaterial3D.new()
		_shared_mat.resource_name = "StreetAlloys"
		_shared_mat.vertex_color_use_as_albedo = true
		_shared_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _shared_mat

func build(p) -> ArrayMesh:
	scale_size = Vector3(p.width,p.height,p.depth)
	rng.seed = p.design_seed
	bays = maxi(1, p.bays)
	rows = maxi(1, p.rows)
	tint = p.tint
	curve = p.curve
	profile = p.profile if p.profile.size() >= 5 else _default_profile
	luminous = p.luminous
	cuts.clear()
	emitted = 0
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_construct(p.pattern)
	_finish(p.pattern)
	st.index()
	var arrays := st.commit_to_arrays()
	_fit_envelope(arrays)
	var lods := {}
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in mini(2,cuts.size()):
		if cuts[i] > 0 and cuts[i] < indices.size():
			lods[scale_size[scale_size.max_axis_index()] * (.16 if i == 0 else .05)] = indices.slice(0,cuts[i])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
	var counts := {}
	for distance in lods: counts[distance] = lods[distance].size()
	mesh.set_meta("lod_counts",counts)
	mesh.set_meta("finish_indices",emitted-cuts[cuts.size()-1] if cuts.size()>=2 else 0)
	mesh.surface_set_material(0, _get_shared_mat())
	return mesh

# Fit after detailing so the inspector size includes eaves, handles and feet.
func _fit_envelope(arrays: Array) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if vertices.is_empty():
		return
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bounds := AABB(vertices[0], Vector3.ZERO)
	for point in vertices:
		bounds = bounds.expand(point)
	var safe_size := Vector3(maxf(bounds.size.x, 1e-5), maxf(bounds.size.y, 1e-5), maxf(bounds.size.z, 1e-5))
	var safe_scale := Vector3(maxf(scale_size.x, 1e-4), maxf(scale_size.y, 1e-4), maxf(scale_size.z, 1e-4))
	var factor := safe_scale / safe_size
	var origin := Vector3(-safe_scale.x * .5, 0, -safe_scale.z * .5)
	for i in vertices.size():
		vertices[i] = (vertices[i] - bounds.position) * factor + origin
		normals[i] = (normals[i] / factor).normalized()
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals

func _construct(kind: String) -> void:
	match kind:
		"Canal", "Terrace", "Cliff": _land(kind)
		"Lotus", "Petal", "Willow", "Bamboo", "Grass", "Camellia", "Pine": _garden(kind)
		"TileRoof", "Canopy": _roof(kind == "TileRoof")
		"Warehouse", "Townhouse", "Arcade": _house(kind)
		"Viaduct", "Fence", "Pier", "Stair": _works(kind)
		"Window", "Screen", "Gate", "Lightbox", "Shutter": _frame(kind)
		"Cabinet", "Chest", "Settle", "Desk", "Bookcase", "Crate": _furniture(kind)
		"Flywheel", "CableDrum", "Valve": _machine(kind)
		"Vase", "Urn", "Kettle", "Barrel", "Beacon", "Pendant", "Bollard", "StreetLamp": _turned(kind)
		_: push_error("Unknown street pattern: "+kind)

func _finish(_kind: String) -> void:
	pass

func _cut() -> void:
	cuts.append(emitted)

func _tri(a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	var n := (b-a).cross(c-a)
	if n.length_squared() == 0:
		return
	st.set_normal(n.normalized())
	st.set_color(Color(color.srgb_to_linear(),0.0 if luminous and color == LIGHT else 1.0))
	st.set_uv2(Vector2(.78,.29) if (color == BRASS or color == IRON) else Vector2(.0,.32 if color == JADE else .71))
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)
	emitted += 3

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color) -> void:
	_tri(a,b,c,color)
	_tri(a,c,d,color)

# Cross-section axes: u cross v points along the sweep.
func _sweep(a: Vector3,b: Vector3,r: Vector2,s: Vector2,color: Color,count := 12,bevel := false, caps := 3) -> void:
	if (b - a).length_squared() < 1e-10:
		return
	var axis := (b-a).normalized()
	var u := Vector3.RIGHT if absf(axis.x)<.9 else Vector3.BACK
	u = (u-axis*u.dot(axis)).normalized()
	var v := axis.cross(u)
	var ring: PackedVector2Array
	if bevel:
		ring = _bevel_ring
	else:
		if not _unit_rings.has(count):
			var r_new := PackedVector2Array()
			r_new.resize(count)
			for i in count:
				r_new[i] = Vector2.from_angle(TAU*i/count)
			_unit_rings[count] = r_new
		ring = _unit_rings[count]
	for i in ring.size():
		var j := (i+1)%ring.size()
		var x := u*ring[i].x
		var y := v*ring[i].y
		var xx := u*ring[j].x
		var yy := v*ring[j].y
		var p := a+x*r.x+y*r.y
		var q := a+xx*r.x+yy*r.y
		var t := b+x*s.x+y*s.y
		var z := b+xx*s.x+yy*s.y
		_quad(p,q,z,t,color)
		if caps & 1: _tri(a,q,p,color)
		if caps & 2: _tri(b,t,z,color)

func _box(x: float,y: float,z: float,w: float,h: float,d: float,color: Color) -> void:
	var size := Vector2(w,d)*.5
	_sweep(Vector3(x,y-h*.5,z),Vector3(x,y+h*.5,z),size,size,color,8,true)

func _rod(a: Vector3,b: Vector3,r: float,color: Color,end := -1.0,segments := 8) -> void:
	_sweep(a,b,Vector2.ONE*r,Vector2.ONE*(r if end<0 else end),color,segments)

func _drum(y: float, top: float, radius: float, segments: int, color: Color) -> void:
	_rod(Vector3.UP*y, Vector3.UP*top, radius, color, -1, segments)

func _turn(y: float,top: float,r: float,s: float,color: Color,caps := 3) -> void:
	_sweep(Vector3.UP*y,Vector3.UP*top,Vector2.ONE*r,Vector2.ONE*s,color,24,false,caps)

func _turned(kind: String) -> void:
	var points: Array
	var glaze := tint
	match kind:
		"Vase": points = _turned_vase
		"Urn": points = _turned_urn
		"Kettle": points = _turned_kettle
		"Beacon": points = _turned_beacon
		"Pendant": points = _turned_pendant
		"StreetLamp": points = _turned_lamp
		"Bollard": points = _turned_bollard
		_: points = _turned_barrel
	if kind in ["Bollard","StreetLamp","Beacon"]: glaze = IRON
	if kind == "Barrel": glaze = WOOD
	for i in range(0,points.size()-2,2):
		var y: float = points[i]
		var pigment := glaze
		if (kind == "StreetLamp" and i == 12) or (kind == "Beacon" and i == 4) or (kind == "Pendant" and i >= 4 and i <= 10 and i % 2 == 0):
			pigment = LIGHT
		var caps := (1 if i == 0 else 0) + (2 if i == points.size()-4 else 0)
		_turn(y,points[i+2],points[i+1],points[i+3],pigment,caps)
	if kind == "Kettle":
		for i in 16:
			var a := PI*i/16
			var b := PI*(i+1)/16
			_rod(Vector3(.28*cos(a),.42+.55*sin(a),0),Vector3(.28*cos(b),.42+.55*sin(b),0),.028,WOOD)
		_rod(Vector3(.23,.25,0),Vector3(.46,.56,0),.1,glaze,.045)
	_cut()
	for i in range(2,points.size()-2,4):
		var y: float = points[i]
		var r: float = points[i+1]+.012
		_turn(y-.012,y+.012,r,r,IRON if kind == "Barrel" else BRASS)
	_cut()
	var ribs := bays*2+4
	for j in ribs:
		var dir := Vector3(cos(TAU*j/ribs),0,sin(TAU*j/ribs))
		if kind in ["StreetLamp","Beacon","Pendant","Barrel"]:
			for i in range(2,points.size()-4,2):
				_rod(dir*points[i+1]+Vector3.UP*points[i],dir*points[i+3]+Vector3.UP*points[i+2],.009,IRON if kind!="Barrel" else CREAM.darkened(.45),-1,5)
		else:
			var p := dir*float(points[5])+Vector3.UP*float(points[4])
			_rod(p-dir*.025,p+dir*.02,.024,BRASS,.014)

func _frame(kind: String) -> void:
	var pane := LIGHT if kind == "Lightbox" else tint
	if kind != "Gate":
		_box(0,.5,-.12,.91,.91,.37,pane)
	for side in _signs_i:
		_box(side*.465,.5,0,.07,1,.91,WOOD)
		_box(0,.5+side*.458,0,.86,.084,.93,WOOD)
	if kind == "Gate":
		for x in [-.21,.21]:
			_box(x,.5,-.1,.415,.82,.46,tint)
	_cut()
	if kind == "Shutter":
		for i in rows*2:
			var y := .1+.8*(i+.5)/(2*rows)
			_box(0,y,.22,.85,.29/rows,.48,WOOD)
	else:
		for i in range(1,bays):
			_box(.86*(float(i)/bays-.5),.5,.17,.028,.832,.21,WOOD)
		for j in range(1,rows):
			_box(0,.084+.832*j/rows,.29,.86,.026,.18,WOOD)
	_cut()
	for x in [-.465,.465]:
		for y in [.1,.9]:
			_rod(Vector3(x,y,.45),Vector3(x,y,.51),.027,BRASS,.017)
	if kind == "Screen":
		for i in bays:
			for j in rows:
				var center := Vector3(.86*((i+.5)/bays-.5),.084+.832*(j+.5)/rows,.39)
				for a in _signs_i:
					for b in _signs_i:
						_rod(center+Vector3(a*.43/bays,0,0),center+Vector3(0,b*.416/rows,0),.008,BRASS)
	if kind == "Gate":
		for x in [-.085,.085]:
			_box(x,.48,.35,.12,.17,.11,IRON)
			_rod(Vector3(x,.5,.38),Vector3(x,.5,.49),.046,BRASS,.029)

func _furniture(kind: String) -> void:
	var top := .46 if kind == "Settle" else 1.0
	var bottom := .03 if kind in ["Crate","Chest"] else .15
	var cabinet := kind in ["Bookcase","Cabinet","Chest","Crate"]
	for x in [-.435,.435]:
		for z in [-.4,.4]:
			_rod(Vector3(x,0,z),Vector3(x,top-.05,z),.041,WOOD,.062)
	_box(0,top-.036,0,1,.072,1,WOOD)
	if cabinet:
		_box(0,bottom,0,.96,.059,.9,WOOD)
		_box(0,(top+bottom)*.5,-.403,.81,top-bottom-.074,.065,tint)
		for x in [-.43,.43]:
			_box(x,(top+bottom)*.5,0,.065,top-bottom-.074,.75,WOOD)
	elif kind == "Settle":
		for x in [-.435,.435]:
			_rod(Vector3(x,top,-.4),Vector3(x,.98,-.47),.04,WOOD)
		_box(0,.91,-.45,.87,.15,.08,tint)
	else:
		_box(0,.83,0,.87,.18,.81,tint)
	_cut()
	var levels := 1 if kind in ["Desk","Crate"] else rows
	for i in levels:
		var step := (top-bottom-.11)/levels
		var y := bottom+.03+step*(i+.5)
		if kind == "Bookcase":
			_box(0,y-step*.47,0,.807,.05,.77,WOOD)
		elif cabinet:
			for j in bays:
				var x := .806*((j+.5)/bays-.5)
				_box(x,y,.41,.79/bays,step*.95,.072,tint.lightened(.04*(j%2)))
		elif kind == "Settle":
			_box(0,.49+.34*(i+.5)/levels,-.42,.84,.27/levels,.054,tint)
		else:
			_box(0,.83,.42,.78,.14,.043,WOOD)
	_cut()
	if kind in ["Cabinet","Chest","Desk"]:
		for i in levels:
			for j in (1 if kind=="Desk" else bays):
				var x := 0.0 if kind=="Desk" else .806*((j+.5)/bays-.5)
				var y := .83 if kind=="Desk" else bottom+.03+(top-bottom-.11)*(i+.5)/levels
				_box(x,y,.46,.12,.047,.032,IRON)
				_rod(Vector3(x,y,.47),Vector3(x,y,.512),.024,BRASS,.034)
	elif kind == "Bookcase":
		for i in levels:
			var step := (top-bottom-.11)/levels
			for j in bays*2:
				var x := .77*((j+.5)/(bays*2)-.5)
				var h := (step-.05)*rng.randf_range(.52,.91)
				var y := bottom+.062+step*i
				_box(x,y+h*.5,.14,.35/bays,h,.44,_book_colors[rng.randi()%4])
				_box(x,y+h*.68,.37,.27/bays,h*.075,.025,BRASS)
	else:
		for x in [-.33,.33]:
			_box(x,top+.006,0,.035,.016,.91,BRASS)
			if kind=="Crate": _box(x,.48,.46,.055,.92,.045,IRON)

func _machine(kind: String) -> void:
	var gear := kind == "Flywheel"
	var drum := kind == "CableDrum"
	var radius := .45 if gear else .47
	_rod(Vector3(0,.5,-.5),Vector3(0,.5,.5),.19 if drum else .105,IRON,-1,24)
	if drum:
		for z in [-.38,.38]:
			_rod(Vector3(0,.5,z-.055),Vector3(0,.5,z+.055),.49,WOOD,-1,32)
	elif not gear:
		_rod(Vector3(-.5,.5,-.21),Vector3(.5,.5,-.21),.16,JADE,-1,20)
		for x in [-.45,.45]:
			_rod(Vector3(x-.04,.5,-.21),Vector3(x+.04,.5,-.21),.235,BRASS,-1,20)
	var center := Vector3(0,.5,.31 if not gear else 0)
	for i in 32:
		var a := TAU*i/32
		var b := TAU*(i+1)/32
		if not drum:
			_rod(center+Vector3(cos(a),sin(a),0)*radius,center+Vector3(cos(b),sin(b),0)*radius,.049,IRON if gear else RED)
	for i in bays+3:
		var a := TAU*i/(bays+3)
		_rod(center,center+Vector3(cos(a),sin(a),0)*radius,.045,BRASS,.021)
	_cut()
	if drum:
		for i in rows*3:
			_rod(Vector3(0,.5,-.32+.64*i/(rows*3)),Vector3(0,.5,-.32+.64*(i+.93)/(rows*3)),.36,tint,-1,24)
	else:
		_rod(center-Vector3.BACK*.08,center+Vector3.BACK*.09,.15,BRASS,-1,16)
	_cut()
	for i in 24:
		var a := TAU*i/24
		var p := center+Vector3(cos(a),sin(a),0)*.44
		if gear: _rod(p,p+(p-center)*.18,.043,tint,-1,6)
		else: _rod(p,p+Vector3.BACK*.136,.023,BRASS,-1,6)

func _roof_point(x: float,f: float,side: float,paired: bool) -> Vector3:
	var lift := curve*pow(absf(x*2),4)*f
	return Vector3(x,.91-.83*f+lift-.31*curve*sin(PI*f),side*f*.5 if paired else f-.5)

func _roof(paired: bool) -> void:
	var sides: Array[int] = _signs_i if paired else _sign_pos_i
	for side in sides:
		for i in bays:
			for j in rows:
				var x := float(i)/bays-.5
				var f := float(j)/rows
				var a := _roof_point(x,f,side,paired)
				var b := _roof_point(x+1.0/bays,f,side,paired)
				var c := _roof_point(x+1.0/bays,f+1.0/rows,side,paired)
				var d := _roof_point(x,f+1.0/rows,side,paired)
				var color := tint.lightened(.065*((i+j)%2))
				if side == 1: _quad(a,d,c,b,color)
				else: _quad(a,b,c,d,color)
				_rod(a-Vector3.UP*.041,d-Vector3.UP*.041,.022,WOOD)
				if j == rows-1: _rod(c,d,.041,WOOD)
	if paired: _rod(Vector3(-.5,.94,0),Vector3(.5,.94,0),.052,BRASS,-1,16)
	_cut()
	for side in sides:
		for i in bays*2+1:
			var x := float(i)/(bays*2)-.5
			for j in rows:
				var a := _roof_point(x,float(j)/rows,side,paired)
				var b := _roof_point(x,float(j+1)/rows,side,paired)
				_rod(a,b,.019,TILE if paired else CREAM,.023)
	_cut()
	for side in sides:
		for i in bays*2+1:
			var p := _roof_point(float(i)/(bays*2)-.5,1,side,paired)
			_rod(p,p+Vector3.BACK*side*.036,.027,BRASS,.018,12)
		for j in range(1,rows):
			for i in bays:
				var f := float(j)/rows
				_rod(_roof_point(float(i)/bays-.5,f,side,paired),_roof_point(float(i+1)/bays-.5,f,side,paired),.009,TILE)

func _house(kind: String) -> void:
	var arcade := kind == "Arcade"
	var floors := 1 if kind=="Warehouse" else rows
	var base := .34 if arcade else .02
	_box(0,(.75+base)*.5,-.032,.88,.75-base,.77,tint)
	for side in _signs_i:
		var a := Vector3(-.5,.74,side*.5)
		var b := Vector3(.5,.74,side*.5)
		var c := Vector3(.5,.99,0)
		var d := Vector3(-.5,.99,0)
		if side == 1: _quad(a,b,c,d,TILE)
		else: _quad(a,d,c,b,TILE)
		_tri(Vector3(side*.438,.74,-.48),Vector3(side*.438,.74,.48),Vector3(side*.438,.99,0),WOOD)
		_rod(a,b,.023,WOOD)
	for i in bays+1:
		var x := .86*(float(i)/bays-.5)
		_rod(Vector3(x,.002,.39),Vector3(x,.73,.39),.021,WOOD)
		_box(x,.04,.39,.066,.08,.11,IRON)
	_cut()
	for j in floors:
		var step := (.74-base)/floors
		_box(0,base+step*j,.39,.93,.022,.17,WOOD)
		for i in bays:
			var x := .86*((i+.5)/bays-.5)
			var y := base+step*(j+.48)
			_box(x,y,.362,.72/bays,.76*step,.046,LIGHT if luminous else JADE)
			_box(x,y,.395,.014,.78*step,.027,WOOD)
			_box(x,y+.1*step,.397,.72/bays,.016,.026,WOOD)
	_cut()
	for i in bays*3+1:
		var x := float(i)/(bays*3)-.5
		for side in _signs_i:
			_rod(Vector3(x,.99,0),Vector3(x,.74,side*.5),.009,IRON)
	for i in bays+1:
		var x := .86*(float(i)/bays-.5)
		for k in 3:
			_box(x,.664+k*.03,.41,.055+.041*k,.026,.085+.039*k,BRASS if k==1 else RED)
	_rod(Vector3(-.52,.99,0),Vector3(.52,.99,0),.025,IRON)
	for side in _signs_i:
		for j in floors:
			var step := (.74-base)/floors
			var y := base+step*(j+.51)
			_box(side*.448,base+step*j,-.032,.030,.021,.82,WOOD)
			for k in 3:
				var z := (k-1)*.236-.032
				_box(side*.446,y,z,.025,step*.64,.169,JADE)
				for edge in _signs_i:
					_box(side*.467,y,z+edge*.088,.023,step*.72,.017,WOOD)
					_box(side*.463,y+edge*step*.34,z,.036,.016,.17,WOOD)
				_box(side*.461,y,z,.017,.014,.17,BRASS)
				_box(side*.462,y,z,.017,step*.67,.013,WOOD)
		for z in [-.406,.331]:
			_box(side*.441,(base+.74)*.5,z,.037,.74-base,.028,RED)
		for k in range(1,5):
			_rod(Vector3(-.5,.99-.05*k,side*.1*k),Vector3(.5,.99-.05*k,side*.1*k),.006,TILE.lightened(.23))
	if arcade:
		_box(0,.31,.394,.96,.052,.17,RED)
		_box(0,.09,-.31,.88,.18,.2,IRON)
		for i in bays:
			var x := .86*((i+.5)/bays-.5)
			_rod(Vector3(x,.25,.405),Vector3(x,.29,.405),.022,BRASS)
			_rod(Vector3(x,.18,.405),Vector3(x,.254,.405),.037,RED,.03,12)
	else:
		var x := .86*((floori(bays*.5)+.5)/bays-.5)
		var step := (.74-base)/floors
		_box(x,base+.43*step,.403,.75/bays,.852*step,.037,WOOD)
		for side in _signs_i:
			_box(x+side*.168/bays,base+.46*step,.427,.293/bays,.74*step,.021,RED)
			_box(x+side*.053/bays,base+.42*step,.445,.012,.022,.014,BRASS)
		_box(x,.023,.434,.85/bays,.038,.14,IRON)
	if kind!="Warehouse":
		_box(0,.75,.4,.99,.031,.2,WOOD)
		_box(0,.733,.4,.98,.012,.195,BRASS)

func _works(kind: String) -> void:
	if kind == "Stair":
		for i in rows:
			var h := float(i+1)/rows
			_box(0,h*.5,.5-(i+.5)/rows,.97,h,.996/rows,tint)
	elif kind == "Pier":
		for x in [-.33,.33]:
			for z in [-.32,.32]:
				_rod(Vector3(x,0,z),Vector3(x,.88,z),.087,IRON,.066)
		for j in rows:
			_box(0,.9,(j+.5)/rows-.5,1,.12,.97/rows,WOOD)
	else:
		for i in bays+1:
			var x := .92*(float(i)/bays-.5)
			_box(x,.471,0,.071,.938,.84,tint)
			_box(x,.07,0,.111,.14,.98,IRON)
		_box(0,.91,0,1,.095,.99,WOOD)
	_cut()
	if kind=="Viaduct":
		for i in bays:
			var cx := .92*((i+.5)/bays-.5)
			for k in 12:
				var a := PI*k/12
				var b := PI*(k+1)/12
				var x := cx+.46*cos(a)/bays
				var xx := cx+.46*cos(b)/bays
				for side in _signs_i:
					var z: float = .43*side
					_quad(Vector3(x,.27+.51*sin(a),z),Vector3(x,.87,z),Vector3(xx,.87,z),Vector3(xx,.27+.51*sin(b),z),tint.lightened(.07*(k%2)))
	elif kind=="Fence":
		for i in rows: _box(0,.18+.63*(i+.5)/rows,0,.93,.068,.47,WOOD)
	else:
		for x in [-.42,.42]:
			for i in rows:
				_box(x,.98 if kind=="Pier" else float(i+1)/rows,.5-(i+.5)/rows,.074,.04,.92/rows,BRASS)
	_cut()
	for i in bays+1:
		var x := .92*(float(i)/bays-.5)
		_rod(Vector3(x,.95,-.4),Vector3(x,1.002,-.4),.026,BRASS,.017)

func _land(kind: String) -> void:
	var n := 5+bays
	var grid := PackedVector3Array()
	for j in n+1:
		for i in n+1:
			var x := float(i)/n
			var z := float(j)/n
			var f := profile[mini(4,int(z*5))]
			var y := .13+.72*z+.08*sin(8*x+z*5)+.12*(f-.5)+rng.randf_range(-.036,.036)
			if kind == "Cliff": y = .1+.77*smoothstep(.38,.66,z)+rng.randf_range(-.06,.06)
			if kind == "Canal": y = .5+.17*sin(x*9+z*4)+.05*sin(x*18-z*17)
			grid.append(Vector3(x-.5,y,z-.5))
			if i*j == 0: continue
			var k := grid.size()-1
			var color := tint.lightened(.14*grid[k].y)
			_quad(grid[k-n-2],grid[k-1],grid[k],grid[k-n-1],color)
	_cut()
	for i in rows:
		var k := rng.randi_range(n+2,grid.size()-n-3)
		if k%(n+1) == n: k -= 1
		var p := grid[k]
		if kind == "Canal":
			_rod(p,grid[k+1],.005,CREAM,.002)
		else:
			_rod(p-Vector3.UP*.06,p+Vector3.UP*.048,.07,tint.darkened(.2),.041,6)
	_cut()
	for i in bays:
		var p := grid[rng.randi_range(0,grid.size()-1)]
		_rod(p,p+Vector3.UP*.032,.012,CREAM if kind=="Canal" else JADE,.002,5)

# Curved strip adapted from W22 w22_grove.leaf, Chaotic Pendulum (2026).
# MIT license in tools/prologue_modeling/w22/LICENSE. Keep thin needles cheap.
func _leaf(a: Vector3,b: Vector3,side: Vector3,color: Color) -> void:
	var width := side.length()
	if width < .05:
		var mid := a.lerp(b,.51)
		var n := (b - a).cross(side)
		var lift := n.normalized() if n.length_squared() > 1e-10 and absf(Vector3.UP.dot(n.normalized())) < 0.25 else Vector3.UP
		var ridge := mid+lift*width*.4
		_quad(a,mid+side,b,ridge,color)
		_quad(a,ridge,b,mid-side,color.lightened(.14))
		return
	var angle := atan2(b.z-a.z,b.x-a.x)
	var left := a
	var center := a
	var right := a
	for j in range(1,7):
		var t := j/6.0
		var w := (.032+.968*pow(maxf(0,sin(PI*t)),.81))*(.85+.25*t)
		var curl := curve*sin(6*t+angle)+.084*sin(20*t)
		var q := a.lerp(b,t)+Vector3.UP*(4*t*(1-t)*width*.32)
		var l := q-side*w+Vector3.UP*width*w*(.18-curl)
		var r := q+side*w+Vector3.UP*width*w*(.18+curl)
		_quad(left,l,q,center,color.lightened(.10))
		_quad(center,q,r,right,color)
		left = l
		right = r
		center = q

func _garden(kind: String) -> void:
	var flower := kind in ["Lotus","Petal","Camellia"]
	var tree := kind in ["Willow","Pine","Bamboo"]
	var base := Vector3.UP*.58
	if kind == "Petal":
		_leaf(Vector3(0,0,-.48),Vector3(0,.94,.49),Vector3(.48,0,0),tint)
		_cut()
		_leaf(Vector3(0,0,-.48),Vector3(.1,.85,.43),Vector3(.26,0,0),tint.lightened(.19))
		_cut()
		_rod(Vector3(0,0,-.48),Vector3(0,.65,.22),.014,CREAM,.006,12)
		return
	if kind!="Grass":
		_rod(Vector3.ZERO,Vector3.UP*(.96 if tree else .59),.064 if tree else .012,WOOD if tree else JADE,.012,10)
	if kind == "Camellia":
		for j in 9:
			var dir := Vector3(cos(j*2.4),0,sin(j*2.4))
			_leaf(Vector3.UP*(j*.045),dir*.41+Vector3.UP*(.24+j*.042),dir.cross(Vector3.UP)*.12,JADE)
	for i in bays+4:
		var a := i*2.39996
		var dir := Vector3(cos(a),0,sin(a))
		var side := dir.cross(Vector3.UP)
		var f := float(i)/(bays+4)
		var p := Vector3.UP*(.22+.65*f)
		var tip := p+dir*(.46-.15*f)+Vector3.UP*.085
		if kind=="Pine": tip = p+dir*(.49-.34*f)+Vector3.UP*.085
		if flower:
			_leaf(base,base+dir*.48+Vector3.UP*(.26+.13*f),side*.14,tint)
		elif tree:
			_rod(p,tip,.023,JADE if kind=="Bamboo" else WOOD,.009)
			_leaf(p,tip,side*(.19 if kind=="Pine" else .066),tint)
			if kind=="Willow":
				_rod(tip,tip-Vector3.UP*(.29+float(i%2)*.004),.009,tint,.003)
			if kind=="Pine":
				for k in 8:
					var angle := TAU*k/8
					_leaf(p+Vector3.UP*.22,p+Vector3(cos(angle),-.08,sin(angle))*(.48-.36*f),Vector3(-sin(angle),0,cos(angle))*(.23-.15*f),tint.lightened(.14*f))
		else:
			_leaf(Vector3.ZERO,dir*.46+Vector3.UP*(.58+.42*f),side*.056,tint)
	_cut()
	for i in rows*3:
		var a := i*2.39996
		var dir := Vector3(cos(a),0,sin(a))
		var f := float(i)/(rows*3)
		var p := Vector3.UP*(.24+.65*f)
		if kind=="Grass": p = Vector3.ZERO
		if flower:
			_leaf(base,base+dir*.29+Vector3.UP*.39,dir.cross(Vector3.UP)*.085,tint.lightened(.22))
		else:
			_leaf(p,p+dir*profile[mini(4,int(f*5))]*.62+Vector3.UP*.093,dir.cross(Vector3.UP)*.09,tint.darkened(.19))
	_cut()
	for i in bays+2:
		var a := i*2.39996
		var dir := Vector3(cos(a),0,sin(a))
		if flower: _rod(base,Vector3.UP*.96+dir*.108,.018,BRASS,.031)
		elif kind=="Bamboo": _turn(.1+i*.8/(bays+2),.12+i*.8/(bays+2),.068,.066,JADE)
		else:
			var f := float(i)/(bays+4)
			var p := Vector3.UP*(.22+.65*f)
			if kind=="Grass":
				var end := dir*.36+Vector3.UP*(.6+.4*f)
				_rod(Vector3.ZERO,end,.008,JADE,.004)
				_rod(end,end+Vector3.UP*.096,.021,CREAM,.006)
			elif kind=="Willow":
				var tip := p+dir*(.46-.15*f)+Vector3.UP*.085
				for j in 7:
					var start := p.lerp(tip,.47+j*.087)
					for k in 6:
						var v := start-Vector3.UP*((.032+.015*sin(j*4.0)) * k)
						var lv := v + dir * (float(k) * 0.0018 + float(j) * 0.0008)
						_leaf(lv,lv-Vector3.UP*.13+dir*.046,dir.cross(Vector3.UP)*.032,tint.lightened(.028*k))
						_rod(v,v-Vector3.UP*(.032+.015*sin(j*4.0)),.005,JADE,.004,4)
			else:
				for j in 9:
					var start := p+(dir*(.49-.34*f)+Vector3.UP*.085)*(j*.11)
					_leaf(start,start+Vector3.UP*.09+dir*.069,dir.cross(Vector3.UP)*.041,tint.lightened(.24))
