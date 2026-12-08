@tool
extends Node3D
class_name PinSocket3D
## A place a holed copper coin or a wedge can sit (rule S-02). A socket inside an ObservedSector3D
## variant (a door sill, a skirting) pins that sector for as long as it is occupied, in the dark,
## through walls, with nobody looking; a `storage_only` socket (a desk tray) just keeps the pin.
## The pin never exists outside a socket or the player's pocket, so it can always be taken back.
## Authored children: `Coin` and `Wedge` (shown by what sits here) and an `Interactable`.

signal changed(socket: Node)

@export var socket_id := ""
@export var storage_only := false
## The sector this socket pins when it is not inside one of the sector's variants.
@export var sector_path := NodePath()
## What sits here: "" (empty), "coin" or "wedge".
@export var pin_kind := "":
	set(v):
		if pin_kind == v:
			return
		pin_kind = v
		_apply()
		changed.emit(self)
@export var interactable_path := NodePath("Interactable")

## Set by the sector that owns this socket (its variants leave the tree while they are not there).
var owner_sector: Node

func observation_kind() -> String:
	return "socket"

func resolved_id() -> String:
	return socket_id if socket_id != "" else str(name)

func _ready() -> void:
	_apply()

func occupied() -> bool:
	return pin_kind != ""

func sector() -> Node:
	if storage_only:
		return null
	if is_instance_valid(owner_sector):
		return owner_sector
	if not sector_path.is_empty():
		return get_node_or_null(sector_path)
	return null

func holds_sector() -> bool:
	return occupied() and is_inside_tree() and sector() != null

func take() -> String:
	var kind := pin_kind
	pin_kind = ""
	return kind

func place(kind: String) -> bool:
	if occupied() or kind == "":
		return false
	pin_kind = kind
	return true

func _apply() -> void:
	for kind: String in ["coin", "wedge"]:
		var n := get_node_or_null(kind.capitalize()) as Node3D
		var want: bool = pin_kind == kind
		if n != null and n.visible != want:
			n.visible = want

## What the player can do here right now, given the pins in their pocket.
func prompt(carried: Array) -> void:
	var it := get_node_or_null(interactable_path)
	if it == null:
		return
	if occupied():
		it.set("enabled", true)
		it.set("verb_zh", "取走铜元" if pin_kind == "coin" else "拔出木楔")
		it.set("verb_en", "Take the coin" if pin_kind == "coin" else "Pull the wedge out")
	elif not carried.is_empty():
		var kind := str(carried.back())
		it.set("enabled", true)
		it.set("verb_zh", "压上铜元" if kind == "coin" else "楔入木楔")
		it.set("verb_en", "Set the coin here" if kind == "coin" else "Drive the wedge in")
	else:
		it.set("enabled", false)
