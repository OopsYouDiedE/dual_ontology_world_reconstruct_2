@tool
class_name F34Structure3D
extends LiminalStructure3D
## F34 · 地下盐矿大教堂与木构排架（S08-07，28×44×20m）主装配脚本。

const CavernShellScript := preload("res://levels/liminal_64/batch_05/f34/F34SaltCavernAndCribbingTowersComposite3D.gd")
const AltarChandelierScript := preload("res://levels/liminal_64/batch_05/f34/F34SaltAltarChandelierAndBridgesComposite3D.gd")
const TimberLiftScript := preload("res://levels/liminal_64/batch_05/f34/F34TimberLiftAndSkybridgeComposite3D.gd")
const SaltRampsScript := preload("res://levels/liminal_64/batch_05/f34/F34ZeroSoftLockSaltRampsComposite3D.gd")
const WayfindingMMScript := preload("res://levels/liminal_64/batch_05/f34/F34WayfindingAndMultiMeshComposite3D.gd")
const LightingScript := preload("res://levels/liminal_64/batch_05/f34/F34LightingAndAtmosphereComposite3D.gd")
const AcousticsPortsScript := preload("res://levels/liminal_64/batch_05/f34/F34AcousticsAndPortsComposite3D.gd")


@export_enum("A_CanonicalSaltCathedral", "B_OpticPressureLiftS3", "C_ClockCounterStepCLK4") var variant_mode: int = 0:
	set(value):
		var clamped := clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		_apply_variant_to_children()

var _cavern_shell: Node3D = null
var _altar_chandelier: Node3D = null
var _timber_lift: Node3D = null
var _salt_ramps: Node3D = null
var _wayfinding_mm: Node3D = null
var _lighting: Node3D = null
var _acoustics_ports: Node3D = null


func _ready() -> void:
	if has_node("TimberLiftSkybridge"):
		_rebind_children()
		_connect_child_signals()
	else:
		rebuild()


func build_structure() -> void:
	rebuild()


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_cavern_shell = _spawn_piece(CavernShellScript, "CavernShell")
	_altar_chandelier = _spawn_piece(AltarChandelierScript, "AltarChandelier")
	_timber_lift = _spawn_piece(TimberLiftScript, "TimberLiftSkybridge")
	_salt_ramps = _spawn_piece(SaltRampsScript, "SaltRamps")
	_wayfinding_mm = _spawn_piece(WayfindingMMScript, "WayfindingMM")
	_lighting = _spawn_piece(LightingScript, "LightingAtmosphere")
	_acoustics_ports = _spawn_piece(AcousticsPortsScript, "AcousticsAndPorts")

	_connect_child_signals()


func _spawn_piece(script_res: Script, node_name: String) -> Node3D:
	var inst: Node3D = script_res.new() as Node3D
	inst.name = node_name
	inst.set("variant_mode", variant_mode)
	add_child(inst)
	if inst.has_method("rebuild"):
		inst.call("rebuild")
	return inst


func _rebind_children() -> void:
	_cavern_shell = get_node_or_null("CavernShell") as Node3D
	_altar_chandelier = get_node_or_null("AltarChandelier") as Node3D
	_timber_lift = get_node_or_null("TimberLiftSkybridge") as Node3D
	_salt_ramps = get_node_or_null("SaltRamps") as Node3D
	_wayfinding_mm = get_node_or_null("WayfindingMM") as Node3D
	_lighting = get_node_or_null("LightingAtmosphere") as Node3D
	_acoustics_ports = get_node_or_null("AcousticsAndPorts") as Node3D


func _apply_variant_to_children() -> void:
	for n in [_cavern_shell, _altar_chandelier, _timber_lift, _salt_ramps, _wayfinding_mm, _lighting, _acoustics_ports]:
		if n != null:
			n.set("variant_mode", variant_mode)


func _connect_child_signals() -> void:
	if _timber_lift != null:
		if _timber_lift.has_signal("trestle_phase_changed") and not _timber_lift.is_connected("trestle_phase_changed", Callable(self, "_on_trestle_phase_changed")):
			_timber_lift.connect("trestle_phase_changed", Callable(self, "_on_trestle_phase_changed"))
		if _timber_lift.has_signal("bus_output_emitted") and not _timber_lift.is_connected("bus_output_emitted", Callable(self, "_on_bus_output_emitted")):
			_timber_lift.connect("bus_output_emitted", Callable(self, "_on_bus_output_emitted"))
		if _timber_lift.has_signal("safety_pocket_entered") and not _timber_lift.is_connected("safety_pocket_entered", Callable(self, "_on_safety_pocket_entered")):
			_timber_lift.connect("safety_pocket_entered", Callable(self, "_on_safety_pocket_entered"))
	if _acoustics_ports != null:
		if _acoustics_ports.has_signal("port_conductance_changed") and not _acoustics_ports.is_connected("port_conductance_changed", Callable(self, "_on_port_conductance_changed")):
			_acoustics_ports.connect("port_conductance_changed", Callable(self, "_on_port_conductance_changed"))


func apply_pressure_bus(tier: int) -> void:
	if _timber_lift == null:
		_rebind_children()
	if _timber_lift != null and _timber_lift.has_method("apply_pressure_bus"):
		_timber_lift.call("apply_pressure_bus", tier)


func apply_optic_pulse(state: String) -> void:
	if _timber_lift == null:
		_rebind_children()
	if _timber_lift != null and _timber_lift.has_method("apply_optic_pulse"):
		_timber_lift.call("apply_optic_pulse", state)


func apply_clock_pulse(state: String) -> void:
	if _timber_lift == null:
		_rebind_children()
	if _timber_lift != null and _timber_lift.has_method("apply_clock_pulse"):
		_timber_lift.call("apply_clock_pulse", state)


func _on_trestle_phase_changed(phase: String, lift_slot: int, bridge_extended: bool) -> void:
	mechanical_state_changed.emit(phase, lift_slot, bridge_extended)
	if _acoustics_ports != null and _acoustics_ports.has_method("set_trestle_state"):
		_acoustics_ports.call("set_trestle_state", lift_slot)


func _on_bus_output_emitted(bus_name: String, state_value: Variant, target_hint: String) -> void:
	bus_output_emitted.emit(bus_name, state_value, target_hint)


func _on_port_conductance_changed(port_id: String, conductance: Array) -> void:
	port_conductance_changed.emit(port_id, conductance)


func _on_safety_pocket_entered(body: Node3D) -> void:
	safety_pocket_triggered.emit(str(body))
