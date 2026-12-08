extends WorldRuleSystem
class_name BalanceRule
## Resident rule B-01 (Meta-Balance — Brass Ledger & Hubris Liquidation).
## Wakes wherever any `balance_scale` or `balance_tray` stands in the level.
## Runs at priority 85 (after PHASE_SENSOR=10, PHASE_WORLD=50, PHASE_META=80) so it
## aggregates every upstream `debt_*` fact (debt_c01, debt_p03, debt_m01, debt_s05...)
## in the exact same physics frame with zero cross-rule coupling.

signal balance_changed(net_debt: int, state: String)
signal liquidation_changed(active: bool)
signal tribute_paid(tray_id: String, amount: int)

const RULE_ID := "B-01"
const TITLE_ZH := "因果天平 · 傲慢清算"
const TITLE_EN := "Brass Ledger · Hubris Liquidation"
const TAGS := ["balance_scale", "balance_tray"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")

var scales: Array[BrassBalanceScale3D] = []
var trays: Array[LedgerTributeTray3D] = []

## Explicit manual/narrative debts (key -> int chips)
var manual_debts: Dictionary = {}
var net_debt: int = 0
var paid_tribute: int = 0
var debt_limit: int = 6
var warning_margin: int = 1
var state: String = "balanced"
var sounds := true

var _last_net := -1
var _last_liq := false
var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return 85

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	scales.clear()
	trays.clear()
	manual_debts.clear()
	net_debt = 0
	paid_tribute = 0
	state = "balanced"
	_last_net = -1
	_last_liq = false

	for n in nodes:
		if n is BrassBalanceScale3D:
			scales.append(n)
		elif n is LedgerTributeTray3D:
			trays.append(n)

	if not scales.is_empty():
		debt_limit = maxi(1, scales[0].debt_limit)
		warning_margin = maxi(1, scales[0].warning_margin)
	else:
		debt_limit = 6
		warning_margin = 1

func reset_all() -> void:
	manual_debts.clear()
	for t in trays:
		t.reset_deposits()
	_last_net = -1
	_last_liq = false
	_recompute()

func tray_by_id(tid: String) -> LedgerTributeTray3D:
	for t in trays:
		if t.fact_id() == tid:
			return t
	return null

func step(_delta: float) -> void:
	if suspended:
		return
	_recompute()

func _recompute() -> void:
	var raw_debt := 0
	if not scales.is_empty():
		debt_limit = maxi(1, scales[0].debt_limit)
		warning_margin = maxi(1, scales[0].warning_margin)
		raw_debt += scales[0].initial_debt

	# Aggregate all upstream `debt_*` integer facts on the shared blackboard
	if host != null:
		for k in host.facts.keys():
			var ks := str(k)
			if ks.begins_with("debt_") and ks != "debt_total" and ks != "debt_limit":
				raw_debt += maxi(0, int(host.facts[k]))

	# Add manual/narrative debt entries
	for k in manual_debts.keys():
		raw_debt += maxi(0, int(manual_debts[k]))

	# Sum paid tribute across all trays
	paid_tribute = 0
	for t in trays:
		paid_tribute += t.paid_total()

	net_debt = maxi(0, raw_debt - paid_tribute)
	if net_debt <= 0:
		state = "balanced"
	elif net_debt >= debt_limit:
		state = "liquidation"
	elif net_debt >= maxi(1, debt_limit - warning_margin):
		state = "critical"
	else:
		state = "tilted"

	var liq := net_debt >= debt_limit
	for sc in scales:
		sc.set_balance_visual(net_debt, debt_limit, state)

	if net_debt != _last_net:
		var pos := scales[0].global_position if not scales.is_empty() and scales[0].is_inside_tree() else Vector3.ZERO
		if _last_net >= 0:
			_play(Sound.chain_drop() if net_debt > _last_net else Sound.lamp_click(), pos, -7.0)
		_last_net = net_debt
		balance_changed.emit(net_debt, state)
	if liq != _last_liq:
		var pos := scales[0].global_position if not scales.is_empty() and scales[0].is_inside_tree() else Vector3.ZERO
		if liq:
			_play(Sound.thud(), pos, -4.0)
		else:
			_play(Sound.latch(), pos, -6.0)
		_last_liq = liq
		liquidation_changed.emit(liq)

func handle_action(action_id: String) -> bool:
	if action_id.begins_with("pay_tribute:"):
		return _act_pay_tribute(action_id.substr(12))
	if action_id.begins_with("b01_record_debt:"):
		# Format: b01_record_debt:<key>:<amount>
		var parts := action_id.substr(16).split(":")
		if parts.size() >= 2:
			var k := parts[0].strip_edges()
			var amt := maxi(0, int(parts[1]))
			manual_debts[k] = int(manual_debts.get(k, 0)) + amt
			_recompute()
			return true
	if action_id.begins_with("b01_clear_debt:"):
		var k := action_id.substr(15).strip_edges()
		if manual_debts.has(k):
			manual_debts.erase(k)
			_recompute()
			return true
	return false

func _act_pay_tribute(tid: String) -> bool:
	var t := tray_by_id(tid)
	if t == null:
		return false
	if not t.deposit_one():
		return true
	_recompute()
	_play(Sound.lamp_click(), t.global_position if t.is_inside_tree() else Vector3.ZERO, -6.0)
	tribute_paid.emit(tid, t.tribute_value)
	return true

func facts() -> Dictionary:
	_recompute()
	var liq := net_debt >= debt_limit
	var warn := net_debt >= maxi(1, debt_limit - warning_margin)
	var out := {
		"balance_debt": net_debt,
		"balance_limit": debt_limit,
		"balance_paid": paid_tribute,
		"balance_state": state,
		"balance_warning": warn,
		"balance_liquidation": liq,
		"causal_deficit_high": liq,
	}
	for sc in scales:
		var sid := sc.fact_id()
		out["balance_debt_" + sid] = net_debt
		out["balance_liquidation_" + sid] = liq
	return out

func capture() -> Dictionary:
	var tray_deps := {}
	for t in trays:
		tray_deps[t.fact_id()] = t.deposits
	return {"manual_debts": manual_debts.duplicate(true), "trays": tray_deps}

func restore(snap: Dictionary) -> void:
	manual_debts = (snap.get("manual_debts", {}) as Dictionary).duplicate(true)
	var td: Dictionary = snap.get("trays", {})
	for t in trays:
		if td.has(t.fact_id()):
			t.deposits = int(td[t.fact_id()])
	_recompute()

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	for sc in scales:
		out.append_array(sc.rule_warnings())
	for t in trays:
		out.append_array(t.rule_warnings())

	# Anti-softlock: must have at least one LedgerTributeTray3D or an upstream cancellable rule (e.g. C-01)
	var has_upstream_cancel := host != null and (host.is_awake("C-01") or host.is_awake("M-01"))
	if not scales.is_empty() and trays.is_empty() and not has_upstream_cancel:
		out.append("B-01: BrassBalanceScale3D has no LedgerTributeTray3D and no cancellable upstream rule (player cannot clear debt).")

	# Check tribute capacity if initial_debt >= debt_limit
	if not scales.is_empty() and scales[0].initial_debt >= scales[0].debt_limit:
		var cap := 0
		for t in trays:
			cap += t.max_payable()
		if scales[0].initial_debt - cap >= scales[0].debt_limit:
			out.append("B-01: initial_debt (%d) cannot be reduced below debt_limit (%d) by available trays (max payable %d)." % [
				scales[0].initial_debt, scales[0].debt_limit, cap
			])

	# Liquidation feedback check: at least one fact_reader reads balance_liquidation / balance_warning
	var has_reader := false
	if host != null:
		for r in host.readers:
			if r is LiquidationBeacon3D:
				has_reader = true
				break
			var expr_str := str(r.get("expression")) if r.get("expression") != null else ""
			if expr_str.contains("balance_liquidation") or expr_str.contains("balance_warning") or expr_str.contains("causal_deficit_high"):
				has_reader = true
				break
	if not scales.is_empty() and not has_reader:
		out.append("B-01: no fact_reader (LiquidationBeacon3D / PortalPort3D / FactSwitch3D) responds to balance_liquidation or balance_warning.")
	return out

func describe() -> String:
	return "debt %d/%d [%s] (paid %d)" % [net_debt, debt_limit, state, paid_tribute]

func _play(stream: AudioStream, at: Vector3, volume_db: float) -> void:
	if not sounds or not is_inside_tree():
		return
	if _voice == null:
		_voice = AudioStreamPlayer3D.new()
		_voice.unit_size = 5.0
		_voice.max_distance = 35.0
		add_child(_voice)
	_voice.stream = stream
	_voice.volume_db = volume_db
	_voice.global_position = at
	_voice.play()
