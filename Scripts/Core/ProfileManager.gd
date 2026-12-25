class_name ProfileManager
extends RefCounted

const PROFILES_ROOT_DEFAULT := "user://profiles"
const LEGACY_BACKUP_DIR_DEFAULT := "user://legacy_backup"
const LEGACY_GLOBAL_SAVE := "user://the_cage_save.json"
const LEGACY_CAGE06_SAVE := "user://the_cage06_checkpoint.json"
const LEGACY_CAGE07_SAVE := "user://the_cage07_checkpoint.json"

static var _root_override: String = ""


static func set_profiles_root_override(path: String) -> void:
	_root_override = path


static func get_profiles_root() -> String:
	if not _root_override.is_empty():
		return _root_override
	var env_dir := OS.get_environment("THE_CAGE_PROFILES_DIR").strip_edges()
	if not env_dir.is_empty():
		return env_dir
	return PROFILES_ROOT_DEFAULT


static func get_index_path() -> String:
	return get_profiles_root().path_join("profiles_index.json")


static func get_profile_dir(profile_id: String) -> String:
	return get_profiles_root().path_join(profile_id)


static func get_profile_meta_path(profile_id: String) -> String:
	return get_profile_dir(profile_id).path_join("profile.json")


static func get_progress_save_path(profile_id: String) -> String:
	return get_profile_dir(profile_id).path_join("progress.save")


static func get_inventory_save_path(profile_id: String) -> String:
	return get_profile_dir(profile_id).path_join("inventory.save")


static func get_cage06_save_path(profile_id: String) -> String:
	return get_profile_dir(profile_id).path_join("cage06_checkpoint.json")


static func get_cage07_save_path(profile_id: String) -> String:
	return get_profile_dir(profile_id).path_join("cage07_checkpoint.json")


static func _abs(p: String) -> String:
	if p.begins_with("user://") or p.begins_with("res://"):
		return ProjectSettings.globalize_path(p)
	return p


static func _ensure_dir(p: String) -> void:
	DirAccess.make_dir_recursive_absolute(_abs(p))


static func _parse_json_dict_file(abs_path: String) -> Dictionary:
	if not FileAccess.file_exists(abs_path):
		return {"ok": false, "exists": false, "data": {}}
	var f := FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return {"ok": false, "exists": true, "data": {}}
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return {"ok": true, "exists": true, "data": parsed as Dictionary}
	return {"ok": false, "exists": true, "data": {}}


static func read_json_dict_with_recovery(path: String) -> Dictionary:
	var abs_p := _abs(path)
	var bak_p := abs_p + ".bak"
	var prim := _parse_json_dict_file(abs_p)
	if bool(prim["ok"]):
		return {"ok": true, "data": prim["data"], "recovered_from_bak": false, "corrupted": false, "missing_both": false}

	var bak := _parse_json_dict_file(bak_p)
	if bool(bak["ok"]):
		# Restore valid backup to primary
		DirAccess.copy_absolute(bak_p, abs_p)
		return {"ok": true, "data": bak["data"], "recovered_from_bak": true, "corrupted": false, "missing_both": false}

	var any_exists := bool(prim["exists"]) or bool(bak["exists"])
	return {"ok": false, "data": {}, "recovered_from_bak": false, "corrupted": any_exists, "missing_both": not any_exists}


static func atomic_write_json(path: String, data: Dictionary, indent: String = "") -> bool:
	var abs_p := _abs(path)
	var tmp_p := abs_p + ".tmp"
	var bak_p := abs_p + ".bak"
	_ensure_dir(abs_p.get_base_dir())

	# 1-2. Write to .tmp, flush and close
	var payload := JSON.stringify(data, indent)
	var f := FileAccess.open(tmp_p, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(payload)
	f.flush()
	f.close()

	# 3. Validate .tmp can be read and parsed
	var tmp_check := _parse_json_dict_file(tmp_p)
	if not bool(tmp_check["ok"]):
		if FileAccess.file_exists(tmp_p):
			DirAccess.remove_absolute(tmp_p)
		return false

	# 4. Preserve previous valid primary as .bak (never overwrite a good .bak with a corrupted primary)
	if FileAccess.file_exists(abs_p):
		var prim_check := _parse_json_dict_file(abs_p)
		if bool(prim_check["ok"]):
			DirAccess.copy_absolute(abs_p, bak_p)
		DirAccess.remove_absolute(abs_p)

	# 5. Replace primary with validated .tmp
	var err := DirAccess.rename_absolute(tmp_p, abs_p)
	if err != OK:
		err = DirAccess.copy_absolute(tmp_p, abs_p)
		if FileAccess.file_exists(tmp_p):
			DirAccess.remove_absolute(tmp_p)
		if err != OK:
			if FileAccess.file_exists(bak_p):
				DirAccess.copy_absolute(bak_p, abs_p)
			return false

	# 6. Verify resulting primary save
	var final_check := _parse_json_dict_file(abs_p)
	if not bool(final_check["ok"]):
		if FileAccess.file_exists(bak_p):
			DirAccess.copy_absolute(bak_p, abs_p)
		return false
	return true


static func _read_json_dict(path: String) -> Dictionary:
	var res := read_json_dict_with_recovery(path)
	if bool(res.get("ok", false)):
		return res["data"] as Dictionary
	return {}


static func _write_json_dict(path: String, data: Dictionary) -> bool:
	return atomic_write_json(path, data, "\t")


static func _load_index() -> Dictionary:
	_ensure_dir(get_profiles_root())
	var idx := _read_json_dict(get_index_path())
	if idx.is_empty():
		idx = {
			"version": 1,
			"next_id": 1,
			"last_active_id": "",
			"profiles": [],
			"legacy_checked": false,
			"legacy_available": false,
			"legacy_imported": false,
		}
	if not (idx.get("profiles", null) is Array):
		idx["profiles"] = []
	return idx


static func _save_index(idx: Dictionary) -> bool:
	return _write_json_dict(get_index_path(), idx)


static func check_and_backup_legacy_saves() -> Dictionary:
	var idx := _load_index()
	if not bool(idx.get("legacy_checked", false)):
		var has_legacy := FileAccess.file_exists(LEGACY_GLOBAL_SAVE) or FileAccess.file_exists(LEGACY_CAGE06_SAVE) or FileAccess.file_exists(LEGACY_CAGE07_SAVE)
		idx["legacy_checked"] = true
		if has_legacy:
			_ensure_dir(LEGACY_BACKUP_DIR_DEFAULT)
			for src in [LEGACY_GLOBAL_SAVE, LEGACY_CAGE06_SAVE, LEGACY_CAGE07_SAVE]:
				if FileAccess.file_exists(src):
					var dst := LEGACY_BACKUP_DIR_DEFAULT.path_join(src.get_file())
					if not FileAccess.file_exists(dst):
						var rf := FileAccess.open(src, FileAccess.READ)
						if rf:
							var bytes := rf.get_buffer(rf.get_length())
							rf.close()
							var wf := FileAccess.open(dst, FileAccess.WRITE)
							if wf:
								wf.store_buffer(bytes)
								wf.close()
			idx["legacy_available"] = true
		_save_index(idx)
	return {
		"legacy_available": bool(idx.get("legacy_available", false)),
		"legacy_imported": bool(idx.get("legacy_imported", false)),
	}


static func list_profiles() -> Array[Dictionary]:
	check_and_backup_legacy_saves()
	var idx := _load_index()
	var out: Array[Dictionary] = []
	var ids: Array = idx.get("profiles", [])
	var dirty := false
	var valid_ids: Array = []
	for pid_v in ids:
		var pid := str(pid_v)
		if pid.is_empty():
			continue
		var meta := _read_json_dict(get_profile_meta_path(pid))
		if meta.is_empty() or str(meta.get("id", "")) != pid:
			# Corrupted or missing profile.json: expose safe fallback entry flagged corrupted
			if DirAccess.dir_exists_absolute(_abs(get_profile_dir(pid))):
				out.append({
					"id": pid,
					"username": pid + " (Recovered)",
					"current_episode": 1,
					"progress_pct": 0,
					"coins": 100,
					"last_played_at": "",
					"corrupted": true,
				})
				valid_ids.append(pid)
			else:
				dirty = true
			continue
		meta["corrupted"] = false
		out.append(meta)
		valid_ids.append(pid)
	if dirty:
		idx["profiles"] = valid_ids
		_save_index(idx)
	return out


static func get_last_active_profile_id() -> String:
	var idx := _load_index()
	return str(idx.get("last_active_id", ""))


static func set_last_active_profile_id(profile_id: String) -> void:
	var idx := _load_index()
	idx["last_active_id"] = profile_id
	_save_index(idx)


static func is_username_taken(username: String, exclude_profile_id: String = "") -> bool:
	var needle := username.strip_edges().to_lower()
	for p in list_profiles():
		if str(p.get("id", "")) == exclude_profile_id:
			continue
		if str(p.get("username", "")).strip_edges().to_lower() == needle:
			return true
	return false


static func validate_username(username: String, exclude_profile_id: String = "") -> Dictionary:
	var clean := username.strip_edges()
	if clean.is_empty():
		return {"ok": false, "error": "Username cannot be empty."}
	if clean.length() > 24:
		return {"ok": false, "error": "Username must be 24 characters or fewer."}
	if is_username_taken(clean, exclude_profile_id):
		return {"ok": false, "error": "That username is already taken."}
	return {"ok": true, "username": clean}


static func create_profile(username: String) -> Dictionary:
	var val := validate_username(username)
	if not bool(val.get("ok", false)):
		return val
	var clean_name := str(val["username"])
	var idx := _load_index()
	var next_num := int(idx.get("next_id", 1))
	var pid := "profile_%03d" % next_num
	while DirAccess.dir_exists_absolute(_abs(get_profile_dir(pid))):
		next_num += 1
		pid = "profile_%03d" % next_num
	idx["next_id"] = next_num + 1
	var profiles_arr: Array = idx.get("profiles", [])
	profiles_arr.append(pid)
	idx["profiles"] = profiles_arr
	idx["last_active_id"] = pid
	_save_index(idx)

	var now_str := Time.get_datetime_string_from_system(false, true)
	var meta := {
		"id": pid,
		"username": clean_name,
		"created_at": now_str,
		"last_played_at": now_str,
		"current_episode": 1,
		"progress_pct": 0,
		"coins": 100,
	}
	_ensure_dir(get_profile_dir(pid))
	_write_json_dict(get_profile_meta_path(pid), meta)
	_write_json_dict(get_inventory_save_path(pid), {
		"owned_cosmetics": ["default"],
		"equipped_cosmetic": "default",
		"cage05_bow_purchased": false,
		"cage05_bow_package": "",
		"cage05_arrows_remaining": 0,
		"cage05_spear_obtained": false,
		"cage04_has_hammer": false,
	})
	return {"ok": true, "profile_id": pid, "profile": meta}


static func rename_profile(profile_id: String, new_username: String) -> Dictionary:
	var val := validate_username(new_username, profile_id)
	if not bool(val.get("ok", false)):
		return val
	var meta := _read_json_dict(get_profile_meta_path(profile_id))
	if meta.is_empty():
		return {"ok": false, "error": "Profile metadata not found."}
	meta["username"] = str(val["username"])
	_write_json_dict(get_profile_meta_path(profile_id), meta)
	return {"ok": true, "profile": meta}


static func delete_profile(profile_id: String) -> bool:
	var idx := _load_index()
	var profiles_arr: Array = idx.get("profiles", [])
	profiles_arr.erase(profile_id)
	idx["profiles"] = profiles_arr
	if str(idx.get("last_active_id", "")) == profile_id:
		idx["last_active_id"] = ""
	_save_index(idx)
	_remove_dir_recursive(_abs(get_profile_dir(profile_id)))
	return true


static func _remove_dir_recursive(abs_dir: String) -> void:
	var da := DirAccess.open(abs_dir)
	if da == null:
		return
	da.list_dir_begin()
	var item := da.get_next()
	while not item.is_empty():
		if item != "." and item != "..":
			var full := abs_dir.path_join(item)
			if da.current_is_dir():
				_remove_dir_recursive(full)
			else:
				DirAccess.remove_absolute(full)
		item = da.get_next()
	da.list_dir_end()
	DirAccess.remove_absolute(abs_dir)


static func sync_profile_snapshot(profile_id: String, gs: Node) -> void:
	if profile_id.is_empty() or gs == null:
		return
	var meta := _read_json_dict(get_profile_meta_path(profile_id))
	if meta.is_empty():
		meta = {"id": profile_id, "username": profile_id, "created_at": Time.get_datetime_string_from_system(false, true)}
	var completed_count := 0
	for c in range(1, 8):
		if bool(gs.call("is_cage_completed", c)):
			completed_count += 1
	var pct := int(round((float(completed_count) / 7.0) * 100.0))
	meta["coins"] = int(gs.get("credits"))
	meta["current_episode"] = clampi(int(gs.get("current_cage")), 1, 7)
	meta["progress_pct"] = pct
	meta["last_played_at"] = Time.get_datetime_string_from_system(false, true)
	_write_json_dict(get_profile_meta_path(profile_id), meta)

	_write_json_dict(get_inventory_save_path(profile_id), {
		"owned_cosmetics": gs.get("owned_cosmetics"),
		"equipped_cosmetic": gs.get("equipped_cosmetic"),
		"cage05_bow_purchased": gs.get("cage05_bow_purchased"),
		"cage05_bow_package": gs.get("cage05_bow_package"),
		"cage05_arrows_remaining": gs.get("cage05_arrows_remaining"),
		"cage05_spear_obtained": gs.get("cage05_spear_obtained"),
		"cage04_has_hammer": gs.get("cage04_has_hammer"),
	})


static func import_legacy_save_to_new_profile(username: String) -> Dictionary:
	var created := create_profile(username)
	if not bool(created.get("ok", false)):
		return created
	var pid := str(created["profile_id"])
	var legacy_main := LEGACY_BACKUP_DIR_DEFAULT.path_join("the_cage_save.json")
	if not FileAccess.file_exists(legacy_main):
		legacy_main = LEGACY_GLOBAL_SAVE
	if FileAccess.file_exists(legacy_main):
		var rf := FileAccess.open(legacy_main, FileAccess.READ)
		if rf:
			var raw := rf.get_as_text()
			rf.close()
			var wf := FileAccess.open(get_progress_save_path(pid), FileAccess.WRITE)
			if wf:
				wf.store_string(raw)
				wf.close()
	for pair in [[LEGACY_BACKUP_DIR_DEFAULT.path_join("the_cage06_checkpoint.json"), get_cage06_save_path(pid)], [LEGACY_BACKUP_DIR_DEFAULT.path_join("the_cage07_checkpoint.json"), get_cage07_save_path(pid)]]:
		if FileAccess.file_exists(pair[0]):
			var rf2 := FileAccess.open(pair[0], FileAccess.READ)
			if rf2:
				var bytes := rf2.get_buffer(rf2.get_length())
				rf2.close()
				var wf2 := FileAccess.open(pair[1], FileAccess.WRITE)
				if wf2:
					wf2.store_buffer(bytes)
					wf2.close()
	var idx := _load_index()
	idx["legacy_imported"] = true
	_save_index(idx)
	return created
