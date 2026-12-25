class_name CopySaveService
extends RefCounted

const ProfileManager = preload("res://Scripts/Core/ProfileManager.gd")

const DEFAULT_PATH := "user://the_cage07_checkpoint.json"
const SCHEMA_VERSION := 1


static func _save_path() -> String:
	var env := OS.get_environment("THE_CAGE07_SAVE_PATH")
	if not env.is_empty():
		return env
	var ml := Engine.get_main_loop() as SceneTree
	if ml and ml.root:
		var gs := ml.root.get_node_or_null("GameState")
		if gs and gs.has_method("get_active_profile_cage07_save_path"):
			return str(gs.call("get_active_profile_cage07_save_path"))
	return DEFAULT_PATH


static func save_checkpoint(checkpoint_id: String, payload: Dictionary) -> bool:
	return ProfileManager.atomic_write_json(_save_path(), {
		"schema": SCHEMA_VERSION,
		"episode": "CAGE07_THE_COPY",
		"checkpoint_id": checkpoint_id,
		"payload": payload,
	})


static func load_checkpoint() -> Dictionary:
	var res := ProfileManager.read_json_dict_with_recovery(_save_path())
	if not bool(res.get("ok", false)):
		return {"ok": false}
	var d := res["data"] as Dictionary
	if int(d.get("schema", 0)) != SCHEMA_VERSION or str(d.get("episode", "")) != "CAGE07_THE_COPY":
		return {"ok": false}
	return {"ok": true, "checkpoint_id": str(d.get("checkpoint_id", "")), "payload": d.get("payload", {})}


static func has_checkpoint() -> bool:
	return bool(load_checkpoint().get("ok", false))


static func clear_checkpoint() -> void:
	var p := _save_path()
	for fp in [p, p + ".bak", p + ".tmp"]:
		if FileAccess.file_exists(fp):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(fp))
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
