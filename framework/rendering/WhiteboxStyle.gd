@tool
extends Resource
## Shared palette for the procedural parts. Materials belong to one prop so highlights never bleed.
@export_group("Body")
@export var porcelain := Color("e4dfd4")
@export var timber := Color("9a7958")
@export var frame := Color("614c3e")
@export var board := Color("c2a886")
@export var hide_color := Color("744b37")
@export var cord := Color("b7a589")
@export_group("Hardware")
@export var iron := Color("41464a")
@export var steel := Color("686d70")
@export var rubber := Color("282b2e")
@export var brass := Color("c5a260")
@export var antique := Color("896b42")
@export_group("Feedback")
@export var focus := Color("e9bc68")
@export var valid := Color("83b9a2")
@export var blocked := Color("d77b68")
@export_range(0.0, 1.0, 0.01) var brass_roughness := 0.31
@export_range(0.0, 1.0, 0.01) var wood_roughness := 0.68

func finish(color: Color, metal: float, rough: float, highlight := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = rough
	if highlight:
		mat.set_meta("focus_trim", true)
	return mat

func hardware() -> StandardMaterial3D:
	return finish(brass, 0.76, brass_roughness, true)

func wood(tone: Color) -> StandardMaterial3D:
	return finish(tone, 0.025, wood_roughness)
