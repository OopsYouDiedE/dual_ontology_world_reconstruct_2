@tool
extends RefCounted
## X along the frontage, +Z toward the street. Metres, base centre at origin.
## Adapted generic W22 frame/panel, paired-leaf and roof-seam techniques; see
## tools/prologue_modeling/w22/LICENSE. No world transforms or mesh assets imported.
const BRASS := Color("d49a50")
const IRON := Color("29354a")
var surface := SurfaceTool.new()
var cube := BoxMesh.new().get_mesh_arrays()
var cores: Array[Transform3D] = [] # scaled unit boxes, including oriented roof leaves
var wood: Color
var accent: Color
var w: float
var h: float
var d: float
var t: float
var cols: int
var rows: int
var opening: float
static var _shared_mat: StandardMaterial3D

static func _get_shared_mat() -> StandardMaterial3D:
	if _shared_mat == null:
		_shared_mat = StandardMaterial3D.new()
		_shared_mat.resource_name = "StreetAlloys"
		_shared_mat.vertex_color_use_as_albedo = true
	return _shared_mat

func build(piece) -> ArrayMesh:
	w = piece.width
	h = piece.height
	d = piece.depth
	cols = maxi(1, piece.bays)
	rows = maxi(1, piece.rows)
	var divisions := 1 if piece.recipe == "Colonnade" else rows
	t = minf(piece.section, minf(w/(cols+1),h/(divisions+1))*.42)
	wood = piece.timber
	accent = piece.infill
	opening = piece.opening
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match piece.recipe:
		"Lattice": _panel(0,w)
		"SlidingDoor": _door()
		"Colonnade": _colonnade()
		"GableRoof": _roof(true)
		"Awning": _roof(false)
		"Balustrade": _balustrade()
		"Shelves":
			_shelves(false)
			_stock(piece.stock_density,piece.stock_seed)
		"Counter": _shelves(true)
		"Bench": _bench()
		"PackingCase": _case()
		"Signboard": _sign()
		"Shutters": _shutters()
	if cores.is_empty():
		_core(Vector3(0,h*.5,0), Vector3(w,h,d))
	surface.index()
	surface.set_material(_get_shared_mat())
	return surface.commit()

func _core(p: Vector3, size: Vector3, frame := Basis.IDENTITY) -> void:
	cores.append(Transform3D(frame * Basis.from_scale(size),p))

func _box(p: Vector3, size: Vector3, tint: Color, frame := Basis.IDENTITY, ridge_side := 0) -> void:
	surface.set_color(Color(tint.srgb_to_linear(),1))
	surface.set_uv2(Vector2(.75,.32) if tint == BRASS or tint == IRON else Vector2(0,.71))
	for i in cube[Mesh.ARRAY_INDEX]:
		var v: Vector3 = size * cube[Mesh.ARRAY_VERTEX][i]
		var normal: Vector3 = cube[Mesh.ARRAY_NORMAL][i]
		var point := p + frame * v
		if ridge_side * v.z < 0:
			# Mitre both pitched panels at the same vertical ridge plane.
			point.z = 0.0
			if normal.z != 0 and absf(frame.determinant()) >= 1e-6:
				normal = frame.inverse() * Vector3.BACK * normal.z
		surface.set_normal(frame * normal)
		surface.add_vertex(point)

func _panel(x: float, span: float) -> void:
	var rim := minf(t, span/(cols+1)*.4)
	var clear := span-2*rim
	for sign_x in [-1,1]:
		_box(Vector3(x+sign_x*(span-rim)*.5,h*.5,0),Vector3(rim,h,d),wood)
	for y in [rim*.5,h-rim*.5]:
		_box(Vector3(x,y,0),Vector3(clear,rim,d),wood)
	_box(Vector3(x,h*.5,-d*.21),Vector3(clear,h-2*rim,d*.41),accent)
	for i in range(1,cols):
		_box(Vector3(x+clear*(float(i)/cols-.5),h*.5,d*.11),Vector3(rim*.37,h-2*rim,d*.23),wood)
	for j in range(1,rows):
		_box(Vector3(x,rim+(h-2*rim)*j/rows,d*.31),Vector3(clear,rim*.38,d*.2),wood)
	_core(Vector3(x,h*.5,0),Vector3(span,h,d))

func _door() -> void:
	for side in [-1,1]:
		var x: float = side*w*(.25+.5*opening)
		_panel(x,w*.5)
		_box(Vector3(x-side*(w*.25-t*.5),h*.44,d*.54), Vector3(t*.58,h*.082,d*.1),BRASS)

func _colonnade() -> void:
	var beam := minf(t*1.8,h*.22)
	for i in cols+1:
		var x := (w-t)*(float(i)/cols-.5)
		var p := Vector3(x,(h-beam)*.5,0)
		var size := Vector3(t,h-beam,d*.76)
		_box(p,size,wood)
		_core(p,size)
		for y in [beam*.46,h-beam*1.53]:
			_box(Vector3(x,y,0),Vector3(t*1.33,beam*.88,d*.94),accent)
			_box(Vector3(x,y+beam*.36,0),Vector3(t*1.39,beam*.08,d),BRASS)
	var top := Vector3(0,h-beam*.5,0)
	_box(top,Vector3(w,beam,d),wood)
	_core(top,Vector3(w,beam,d))
	_box(top+Vector3.BACK*d*.51,Vector3(w*.94,beam*.19,d*.05),BRASS)

func _roof(paired: bool) -> void:
	var run := d*.5 if paired else d
	var length := Vector2(run,h).length()
	var gauge := minf(minf(t,.12),run*.25)
	for side in ([-1,1] if paired else [1]):
		var frame := Basis(Vector3.RIGHT,side*atan2(h,run))
		var p := Vector3(0,h*.5,side*d*.25 if paired else 0.0)
		var size := Vector3(w,gauge,length)
		_box(p,size,accent,frame,side if paired else 0)
		_core(p,size,frame)
		for i in cols+1:
			var x := (w-gauge*.65)*(float(i)/cols-.5)
			_box(p+frame*Vector3(x,gauge*.69,0),Vector3(gauge*.44,gauge*.46,length-gauge*.42),wood,frame)
		for j in rows:
			var z: float = side*length*((j+.5)/rows-.5)
			_box(p+frame*Vector3(0,-gauge*.81,z),Vector3(w*.97,gauge*.7,minf(gauge,length/rows*.75)),wood,frame)
		_box(Vector3(0,gauge*.75,side*d*.5), Vector3(w+gauge*.36,gauge*1.5,gauge*1.27),wood)
	if paired:
		_box(Vector3(0,h+gauge*.45,0), Vector3(w+gauge*.57,gauge*1.44,gauge*2.15),BRASS)

func _balustrade() -> void:
	for i in cols+1:
		var x := (w-t)*(float(i)/cols-.5)
		_box(Vector3(x,(h-t*.46)*.5,0),Vector3(t,h-t*.46,d*.72),wood)
		_box(Vector3(x,h-t*.45,0),Vector3(t*1.23,t*.77,d),BRASS)
	for i in rows:
		var y := h*(i+1)/(rows+1)
		_box(Vector3(0,y,0),Vector3(w-t,t*.6,d*.53),accent)
	_box(Vector3(0,h-t*.23,0),Vector3(w+t*.4,t*.46,d*.89),wood)

func _shelves(counter: bool) -> void:
	var gauge := minf(t, d*.22)
	for i in cols+1:
		var x := (w-gauge)*(float(i)/cols-.5)
		_box(Vector3(x,h*.5,0),Vector3(gauge,h-gauge*2,d*.88),wood)
	for j in rows+1:
		var y := gauge*.5+(h-gauge)*j/rows
		var depth := d if j == 0 or j == rows else d*.83
		_box(Vector3(0,y,0),Vector3(w if j in [0,rows] else w-gauge,gauge,depth),wood)
	if not counter:
		_box(Vector3(0,h*.5,-d*.46),Vector3(w-2*gauge,h-2*gauge,d*.04),accent)
		return
	for i in cols:
		for j in rows:
			var pos := Vector3((w-gauge)*((i+.5)/cols-.5),gauge*.5+(h-gauge)*(j+.5)/rows,d*.452)
			_box(pos,Vector3((w-gauge)/cols-gauge*1.04,(h-gauge)/rows-gauge*1.04,d*.068),accent)
			_box(pos+Vector3.BACK*d*.05,Vector3(w/cols*.24,gauge*.52,d*.045),BRASS)

# Per-cell random streams keep neighbouring stacks stable when density changes.
func _stock(density: float, seed_value: int) -> void:
	var gauge := minf(t, d*.22)
	var cell := Vector2((w-gauge)/cols,(h-gauge)/rows)
	if density <= 0 or minf(cell.x,cell.y)-gauge < .075:
		return
	var rng := RandomNumberGenerator.new()
	var palette := [Color("296463"),Color("b64932"),Color("cc9446"),Color("454565"),Color("856153")]
	for i in cols:
		for j in rows:
			rng.seed = hash([seed_value,i,j])
			if rng.randf() > density:
				continue
			var count := rng.randi_range(2,5)
			var pitch := (cell.x-gauge)*.91/count
			for k in count:
				var tall := (cell.y-gauge)*rng.randf_range(.47,.94)
				var x := cell.x*(i+.5-cols*.5)+pitch*(k+.5-count*.5)
				var base := Vector3(x,gauge+cell.y*j,d*.06)
				var tint: Color = palette[rng.randi_range(0,palette.size()-1)]
				_box(base+Vector3.UP*tall*.5,Vector3(pitch*.92,tall,d*.59),tint)
				_box(base+Vector3(0,tall*.69,d*.299),Vector3(pitch*.55,tall*.39,d*.01),Color("f6dcaa"))
				_box(base+Vector3(0,tall*.14,d*.3),Vector3(pitch*.86,tall*.047,d*.012),BRASS)

func _bench() -> void:
	var seat := h*.5
	var gauge := minf(t,minf(d/cols,h*.5/rows)*.42)
	for i in cols:
		_box(Vector3(0,seat-gauge*.5,d*((i+.5)/cols-.5)),Vector3(w,gauge,d/cols*.9),wood)
	for side in [-1,1]:
		var x: float = side*w*.4
		_box(Vector3(x,seat-gauge*1.48,0),Vector3(t,gauge,d*.96),IRON)
		for z in [-d*.39,d*.39]:
			_box(Vector3(x,(seat-2*gauge)*.5,z),Vector3(t,seat-2*gauge,t),IRON)
		_box(Vector3(x,h*.73,-d*.47),Vector3(t*.91,h*.54,t),IRON)
	for i in rows:
		_box(Vector3(0,seat+h*(.08+.42*(i+.5)/rows),-d*.47+gauge*.5+t*.49),Vector3(w,h*.36/rows,gauge),accent)

func _case() -> void:
	for i in cols:
		_box(Vector3(w*((i+.5)/cols-.5),h*.5,0),Vector3(w/cols*.986,h,d),wood)
	for i in rows:
		var x := w*((i+.5)/rows-.5)
		for side in [-1,1]:
			_box(Vector3(x,h*.5,side*d*.51),Vector3(minf(t,w/rows*.72),h*.998,d*.022),IRON)
		_box(Vector3(x,h+t*.1,0),Vector3(minf(t*.98,w/rows*.7),t*.21,d*1.05),accent)

func _sign() -> void:
	_box(Vector3(0,h*.5,0),Vector3(w,h,d*.78),wood)
	for i in rows:
		var inset := (i+.5)*minf(t*.55,minf(w,h)*.22/rows)
		for y in [inset,h-inset]:
			_box(Vector3(0,y,d*.44),Vector3(w-2*inset,minf(t*.25,h*.1/rows),d*.11),BRASS)
	for i in cols:
		_box(Vector3(w*((i+.5)/cols-.5),h*.5,d*.43),Vector3(w/cols*.73,h*.44,d*.09),accent)
		var radius := minf(w/cols*.31,h*.22)
		var centre := Vector3(w*((i+.5)/cols-.5),h*.5,d*.48)
		_box(centre,Vector3(radius,radius,d*.04),wood,Basis(Vector3.BACK,PI*.25))
		_box(centre+Vector3.BACK*d*.029,Vector3(radius*.45,radius*.45,d*.023),BRASS)

func _shutters() -> void:
	var pitch := (h-2*t)/rows
	for i in cols+1:
		_box(Vector3((w-t)*(float(i)/cols-.5),h*.5,0),Vector3(t,h-2*t,d),wood)
	for y in [t*.5,h-t*.5]:
		_box(Vector3(0,y,0),Vector3(w,t,d*.98),wood)
	for i in cols:
		for j in rows:
			var p := Vector3((w-t)*((i+.5)/cols-.5),t+pitch*(j+.5),0)
			_box(p,Vector3((w-t)/cols-t,pitch*.87,minf(d*.18,pitch*.22)),accent,Basis(Vector3.RIGHT,opening*1.32))
