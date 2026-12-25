class_name LockdownSaveService
extends RefCounted

const SCHEMA_VERSION: int = 3
const EPISODE_TAG: String = "CAGE06_THE_LOCKDOWN_V2"


static func get_save_path() -> String:
	var env_p := OS.get_environment("THE_CAGE06_SAVE_PATH").strip_edges()
	if not env_p.is_empty():
		return env_p
	var ml := Engine.get_main_loop() as SceneTree
	if ml and ml.root:
		var gs := ml.root.get_node_or_null("GameState")
		if gs and gs.has_method("get_active_profile_cage06_save_path"):
			return str(gs.call("get_active_profile_cage06_save_path"))
	return "user://the_cage06_checkpoint.json"


static func _abs_path(p: String) -> String:
	if p.begins_with("user://") or p.begins_with("res://"):
		return ProjectSettings.globalize_path(p)
	return p


static func has_checkpoint() -> bool:
	var p := get_save_path()
	return FileAccess.file_exists(p) or FileAccess.file_exists(p + ".bak")


static func _canonical_json(v: Variant) -> String:
	if v is Dictionary:
		var d := v as Dictionary
		var keys: Array = d.keys()
		keys.sort_custom(func(a, b): return str(a) < str(b))
		var parts: Array[String] = []
		for k in keys:
			parts.append(JSON.stringify(str(k)) + ":" + _canonical_json(d[k]))
		return "{" + ",".join(parts) + "}"
	elif v is Array:
		var arr := v as Array
		var parts: Array[String] = []
		for item in arr:
			parts.append(_canonical_json(item))
		return "[" + ",".join(parts) + "]"
	elif v is float:
		var f := float(v)
		if is_finite(f) and absf(f - roundf(f)) < 0.0001:
			return str(int(roundf(f)))
		return "%.4f" % f
	return JSON.stringify(v)


static func save_checkpoint(checkpoint_id: String, payload: Dictionary) -> Dictionary:
	var abs_p := _abs_path(get_save_path())
	var tmp_abs := abs_p + ".tmp"
	var bak_abs := abs_p + ".bak"
	var parent_dir := abs_p.get_base_dir()
	if not parent_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(parent_dir)

	var clean := payload.duplicate(true)
	clean["checkpoint_id"] = checkpoint_id
	clean["episode_tag"] = EPISODE_TAG
	var env := {
		"schema_version": SCHEMA_VERSION,
		"checkpoint_id": checkpoint_id,
		"sha256": _canonical_json(clean).sha256_text(),
		"payload": clean,
	}
	var f := FileAccess.open(tmp_abs, FileAccess.WRITE)
	if not f:
		return {"ok": false}
	f.store_string(JSON.stringify(env, "\t", true))
	f.flush(); f.close()

	if FileAccess.file_exists(abs_p):
		var old_b := FileAccess.get_file_as_bytes(abs_p)
		if old_b.size() > 0:
			var bf := FileAccess.open(bak_abs, FileAccess.WRITE)
			if bf:
				bf.store_buffer(old_b); bf.flush(); bf.close()

	if DirAccess.rename_absolute(tmp_abs, abs_p) != OK:
		var wf := FileAccess.open(abs_p, FileAccess.WRITE)
		if not wf:
			return {"ok": false}
		wf.store_string(FileAccess.get_file_as_string(tmp_abs))
		wf.flush(); wf.close()
		DirAccess.remove_absolute(tmp_abs)
	return {"ok": true, "checkpoint_id": checkpoint_id}


static func _try_parse(abs_p: String) -> Dictionary:
	if not FileAccess.file_exists(abs_p):
		return {"ok": false}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(abs_p))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false}
	var d := parsed as Dictionary
	var payload := d.get("payload", {}) as Dictionary
	if payload.is_empty() or str(payload.get("episode_tag", "")) != EPISODE_TAG:
		return {"ok": false}
	if str(d.get("sha256", "")) != _canonical_json(payload).sha256_text():
		return {"ok": false}
	return {"ok": true, "payload": payload, "checkpoint_id": str(d.get("checkpoint_id", ""))}


static func load_checkpoint() -> Dictionary:
	var abs_p := _abs_path(get_save_path())
	var r := _try_parse(abs_p)
	if r.get("ok", false):
		return r
	var br := _try_parse(abs_p + ".bak")
	if br.get("ok", false):
		br["recovered_from_backup"] = true
		return br
	return {"ok": false}


static func clear_checkpoint() -> void:
	var abs_p := _abs_path(get_save_path())
	for p in [abs_p, abs_p + ".bak", abs_p + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
