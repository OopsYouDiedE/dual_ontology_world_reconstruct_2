extends RefCounted
## Four fixed-view hair cards for the orthographic portrait proof only.
## Each contour runs around the hair, excluding facial features in the drawing.
## Coordinates are pixels on the 1254 square sheets, measured from top left.
const DETECTIVE := [
	[324.5,254.5,356,360,0.768,0.0795,
	[86,2,548,2,548,420,411,420,425,326,461,313,466,244,452,253,433,303,423,249,402,208,378,184,338,190,327,245,304,252,290,222,240,225,224,245,232,312,201,290,186,322,86,322]],
	[803,232,251,364,0.82,0,
	[666,0,1195,0,1195,439,1060,414,1011,362,995,312,985,292,1000,251,983,212,960,216,938,246,918,292,897,260,868,230,852,210,834,179,780,180,759,280,670,277]],
	[305,865,360,370,0.80,0,
	[70,606,570,606,570,894,477,915,444,944,409,1070,217,1070,198,946,159,896,70,897]],
	[868,944,287,409,0.755,0,
	[640,600,1180,600,1180,1044,1057,1030,1039,969,1073,933,1079,887,1048,906,1010,973,983,943,947,909,845,913,822,940,785,917,768,932,739,992,640,990]]
]
const QUER := [
	[292.5,254,355,360,0.86,0.0396,
	[73,0,606,0,606,563,455,563,431,505,403,482,370,377,379,317,419,274,416,240,402,247,382,304,372,225,351,203,298,201,289,237,270,217,252,214,244,241,233,245,240,214,229,211,217,242,201,256,218,300,198,290,173,260,205,309,213,327,211,418,198,479,93,479]],
	[802,241,149,365,0.86,0,
	[641,1,1248,1,1248,579,1043,579,1036,424,930,307,958,259,945,221,920,230,902,267,876,321,850,249,832,190,776,176,759,274,732,330,642,329]],
	[325,886,360,371,0.86,0,
	[42,584,566,584,566,1090,426,1090,423,955,410,939,359,1021,233,1026,245,1210,42,1210]],
	[812,919,164,412,0.85,0,
	[625,582,1249,582,1249,1180,1059,1180,980,1044,977,961,1007,922,997,885,972,895,944,962,912,940,898,888,835,886,802,904,771,882,762,917,769,944,761,969,750,991,789,1047,759,1085,625,1085]]
]


static func build(actor: String, pivot: float) -> Node3D:
	var root := Node3D.new()
	var sheet := Image.load_from_file("res://docs/rendering/stepped_alley/" + actor + "_head_hair.png")
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
void fragment() {
	vec3 c = texture(sheet, UV).rgb;
	ALBEDO = c;
	// Key out warm paper and skin inside the contour, preserving dark wisps.
	ALPHA = 1.0-smoothstep(0.20,0.49,c.g);
}
"""
	mat.set_shader_parameter("sheet", ImageTexture.create_from_image(sheet))
	var views := QUER if actor == "quer" else DETECTIVE
	for i in 4:
		var row: Array = views[i]
		var points := PackedVector2Array()
		for j in range(0,row[6].size(),2):
			points.append(Vector2(row[6][j],row[6][j+1]))
		var indices := Geometry2D.triangulate_polygon(points)
		assert(not indices.is_empty())
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for idx in indices:
			var point := points[idx]
			var offset := (point-Vector2(row[0],row[1])).rotated(row[5])*float(row[4])
			offset += Vector2(row[2]-360,row[3]-360)
			surface.set_uv(point / Vector2(sheet.get_size()))
			surface.add_vertex(Vector3(offset.x,-offset.y,0.0)*0.46/720.0)
		var card := MeshInstance3D.new()
		card.mesh = surface.commit()
		card.material_override = mat
		card.position = Vector3((i-1.5)*0.46,pivot,0.18)
		root.add_child(card)
	return root
