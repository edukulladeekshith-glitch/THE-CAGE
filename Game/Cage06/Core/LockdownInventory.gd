class_name LockdownInventory
extends RefCounted

signal inventory_changed()

var has_fuse: bool = false
var fuse_used: bool = false
var has_card: bool = false
var card_used: bool = false


func give_fuse() -> void:
	has_fuse = true
	inventory_changed.emit()


func consume_fuse() -> bool:
	if not has_fuse:
		return false
	has_fuse = false
	fuse_used = true
	inventory_changed.emit()
	return true


func give_card() -> void:
	has_card = true
	inventory_changed.emit()


func consume_card() -> bool:
	if not has_card:
		return false
	card_used = true
	inventory_changed.emit()
	return true


func serialize() -> Dictionary:
	return {
		"has_fuse": has_fuse,
		"fuse_used": fuse_used,
		"has_card": has_card,
		"card_used": card_used,
	}


func deserialize(d: Dictionary) -> void:
	has_fuse = bool(d.get("has_fuse", false))
	fuse_used = bool(d.get("fuse_used", false))
	has_card = bool(d.get("has_card", false))
	card_used = bool(d.get("card_used", false))
	inventory_changed.emit()
