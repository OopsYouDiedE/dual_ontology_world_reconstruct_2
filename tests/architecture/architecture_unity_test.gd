extends SceneTree
## Core architecture and layout contract check.

const Audit := preload("res://framework/level/AcademyArchitectureAudit.gd")
const Factory := preload("res://world/building/recipes/Shared/ComponentFactory.gd")

func _initialize() -> void:
	var code := Audit.scan()
	var layout := Audit.scan_layout()
	var items := Factory.load_catalog()
	var ok := bool(code.ok) and bool(layout.ok) and items.size() > 0
	print("PASS" if ok else "FAIL", " architecture_unity_test catalog_items=", items.size())
	quit(0 if ok else 1)
