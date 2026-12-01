extends SceneTree
## Fast headless architecture gate for pre-commit (tools/repo/hooks/pre-commit):
## AcademyArchitectureAudit.scan() (single-pipeline + layer regex rules) and
## scan_layout() (repo-root layout.toml directory contract). Exit 0 = PASS.
##
## & .runtime/godot/4.7.2/Godot_v4.7.2-stable_mono_win64_console.exe --headless --path . -s res://tools/repo/architecture_audit.gd

const Audit := preload("res://framework/level/AcademyArchitectureAudit.gd")

func _initialize() -> void:
	var code := Audit.scan()
	print(Audit.format_report(code))
	var layout := Audit.scan_layout()
	print(Audit.format_report(layout, "Layout contract (%s)" % layout.source))
	quit(0 if code.ok and layout.ok else 1)
