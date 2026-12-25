extends Node3D

const Builder = preload("res://Game/Cage07/CopyFacilityBuilder.gd")
const CopyAIScript = preload("res://Game/Cage07/CopyAI.gd")
const CopyAudio = preload("res://Game/Cage07/CopyAudio.gd")
const CopyHUD = preload("res://Game/Cage07/CopyHUD.gd")
const CopyClueUI = preload("res://Game/Cage07/CopyClueUI.gd")
const CamEnding = preload("res://Game/Cage07/SecurityCamEnding.gd")
const SaveMgr = preload("res://Game/Cage07/CopySaveService.gd")
const Mats = preload("res://Game/Cage07/CopyMaterials.gd")

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var dir_light: DirectionalLight3D = $DirectionalLight3D
@onready var player: CharacterBody3D = $Player
@onready var completion_overlay: Control = $UI/Completion_Overlay

var hud: CopyHUD
var clue_ui: CopyClueUI
var cam_ending: CamEnding
var copy_ai: CopyAIScript
var _facility: Dictionary = {}

const RECORD_DATA := {
	"record_1": {"title": "EXPERIMENT RECORD I — PROJECT MIRROR", "body": "Neural duplication achieved 99.8% memory parity.\nThe copy shares all motor reflexes and survival instincts of the original subject."},
	"record_2": {"title": "EXPERIMENT RECORD II — SUBJECT DIVERGENCE", "body": "The duplicate is no longer confined to Chamber B.\nSecurity logs show it anticipating the original's movement through the corridors."},
	"record_3": {"title": "EXPERIMENT RECORD III — ANOMALY LOG", "body": "Two identical subjects entered the facility sector.\nBiometric scanners can no longer distinguish the original from the copy."},
}
var records_collected: Dictionary = {"record_1": false, "record_2": false, "record_3": false}
var shutdown_activated: bool = false
var exit_unlocked: bool = false
var cage_completed: bool = false
var is_hiding: bool = false
var _locker_exit_pos: Vector3 = Vector3.ZERO
var _hovered: StaticBody3D = null

# Held record mesh on Right Hand bone
var _held_record_vis: Node3D = null

# Encounter triggers
var _enc_mirror_triggered: bool = false
var _enc_glass_triggered: bool = false
var _enc_mimic_triggered: bool = false
var _enc_pursuit_triggered: bool = false
var is_caught: bool = false
var _flicker_t: float = 0.0
var _mirror_tick: int = 0
var _amb_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer


func _ready() -> void:
	GameState.ensure_input_actions()
	GameState.is_transitioning = false
	GameState.current_cage = 7

	if completion_overlay:
		completion_overlay.visible = false
		completion_overlay.modulate.a = 0.0

	_facility = Builder.build(self)
	_setup_player()
	_setup_copy()
	_setup_ui()
	_setup_audio()
	_setup_mobile_controls()
	apply_graphics_preset("MEDIUM")

	if not GameState.TEMPORARY_SESSION_ONLY_RESET_ON_LAUNCH and SaveMgr.has_checkpoint():
		var chk: Dictionary = SaveMgr.load_checkpoint()
		if chk.get("ok", false):
			_apply_checkpoint(chk.get("payload", {}) as Dictionary)

	if player and player.camera:
		player.camera.current = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)

	_refresh_hud()
	hud.show_notice("PROJECT MIRROR // CAGE 07", "Find the 3 Experiment Records, uncover what happened, and activate Emergency Shutdown.", 5.0)
	if not GameState.mobile_action_triggered.is_connected(_on_mobile_action):
		GameState.mobile_action_triggered.connect(_on_mobile_action)


func _setup_player() -> void:
	if not player:
		return
	player.global_position = _facility["spawn"]
	player.rotation_degrees = Vector3.ZERO
	player.allow_flashlight = true
	player.allow_crouch = true
	player.allow_jump = false
	player.set_flashlight_active(true, true)
	player.apply_camera_mode(GameState.get_camera_mode(), true)

	if player.protagonist_rig and "_right_hand_attach" in player.protagonist_rig:
		var r_hand: Node3D = player.protagonist_rig.get("_right_hand_attach") as Node3D
		if r_hand:
			_held_record_vis = Node3D.new()
			_held_record_vis.position = Vector3(-0.35, 4.2, 1.4)
			_held_record_vis.rotation_degrees = Vector3(10.0, 0.0, -12.0)
			var rm := MeshInstance3D.new()
			var rb := BoxMesh.new(); rb.size = Vector3(11.0, 1.4, 8.5)
			rm.mesh = rb; rm.material_override = Mats.make_paper(Color(0.92, 0.94, 0.98))
			_held_record_vis.add_child(rm)
			_held_record_vis.visible = false
			r_hand.add_child(_held_record_vis)


func _setup_copy() -> void:
	copy_ai = CopyAIScript.new()
	copy_ai.name = "TheCopy"
	add_child(copy_ai)
	copy_ai.setup(player)
	copy_ai.player_caught.connect(_on_copy_caught)


func _setup_ui() -> void:
	hud = CopyHUD.new()
	add_child(hud)
	hud.graphics_preset_requested.connect(apply_graphics_preset)
	hud.retry_requested.connect(_on_retry_pressed)
	hud.log_closed.connect(func() -> void:
		if player: player.input_locked = false
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)
	)

	clue_ui = CopyClueUI.new()
	add_child(clue_ui)
	clue_ui.clue_selected.connect(func(_id: String) -> void: _refresh_hud())
	clue_ui.closed.connect(func() -> void:
		if player: player.input_locked = false
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)
	)

	cam_ending = CamEnding.new()
	add_child(cam_ending)
	cam_ending.finished.connect(_on_cam_ending_finished)

	var ez: Area3D = _facility["exit_zone"] as Area3D
	if ez:
		ez.body_entered.connect(_on_exit_zone_entered)


func _setup_audio() -> void:
	_amb_player = AudioStreamPlayer.new()
	_amb_player.stream = CopyAudio.create_lab_ambience()
	_amb_player.volume_db = -16.0
	_amb_player.autoplay = true
	add_child(_amb_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -6.0
	add_child(_sfx_player)


func _setup_mobile_controls() -> void:
	GameState.configure_mobile_controls({
		"cage": 7,
		"gameplay_active": true,
		"interact_visible": true,
		"interact_label": "USE",
		"flashlight_visible": true,
		"flashlight_on": player.is_flashlight_on if player else true,
		"combat_visible": false,
		"custom_actions": [
			{"id": "toggle_crouch", "label": "CROUCH", "hold": false},
			{"id": "sprint", "label": "SPRINT", "hold": true},
			{"id": "clue", "label": "CLUES", "hold": false},
			{"id": "log", "label": "LOG", "hold": false},
		],
	})


func _process(delta: float) -> void:
	if cage_completed or is_caught:
		return

	# Subtle unsettling fluorescent flicker in North Corridor
	_flicker_t += delta
	_mirror_tick += 1
	var mvp := _facility.get("mirror_vp") as SubViewport
	if mvp and player:
		if player.global_position.z > 2.0 and (_mirror_tick % 3 == 0):
			mvp.render_target_update_mode = SubViewport.UPDATE_ONCE
		else:
			mvp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var fl := _facility.get("flicker_lamp") as OmniLight3D
	if fl:
		fl.light_energy = 2.5 if sin(_flicker_t * 17.0) > -0.82 else 0.7

	# Scripted & Dynamic Copy encounters
	if player and copy_ai:
		if not _enc_mirror_triggered and player.global_position.z < 11.2:
			_enc_mirror_triggered = true
			copy_ai.trigger_appearance(CopyAIScript.CopyMode.MIRROR_MIMIC, Vector3(-4.6, 0.2, 9.2), 90.0)
		if not _enc_glass_triggered and player.global_position.z < 7.0:
			_enc_glass_triggered = true
			copy_ai.trigger_appearance(CopyAIScript.CopyMode.GLASS_STALK, Vector3(-5.8, 0.2, 0.5), -90.0)
		if not _enc_mimic_triggered and _record_count() >= 1:
			_enc_mimic_triggered = true
			copy_ai.trigger_appearance(CopyAIScript.CopyMode.MIMIC_DELAYED, Vector3(0.0, 0.2, 5.0), 0.0)
		if not _enc_pursuit_triggered and _record_count() >= 2:
			_enc_pursuit_triggered = true
			copy_ai.trigger_appearance(CopyAIScript.CopyMode.PURSUIT_STALK, Vector3(0.0, 0.2, 3.5), 0.0)
			hud.show_notice("SIGNAL ANOMALY", "The Copy is moving through the corridor! Crouch [CTRL] or hide in Lockers [E].", 4.0)

	if player and not player.input_locked and not is_hiding and copy_ai:
		var spd := Vector2(player.velocity.x, player.velocity.z).length()
		if spd > 4.2 and not player.is_crouching:
			copy_ai.hear_noise(player.global_position, 14.0)

	hud.hiding_banner.visible = is_hiding
	if not is_hiding:
		_update_interact_hover()


func _update_interact_hover() -> void:
	_hovered = null
	if not player or not player.interact_ray:
		hud.set_prompt("")
		return
	player.interact_ray.force_raycast_update()
	if player.interact_ray.is_colliding():
		var hit: Object = player.interact_ray.get_collider()
		if hit is StaticBody3D and hit.is_in_group("cage07_interactable"):
			_hovered = hit as StaticBody3D
	if _hovered == null:
		var fwd := -player.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length() > 0.01: fwd = fwd.normalized()
		var best_d := 2.35
		for n in get_tree().get_nodes_in_group("cage07_interactable"):
			var sb := n as StaticBody3D
			if not sb: continue
			var diff := Vector3(sb.global_position.x - player.global_position.x, 0.0, sb.global_position.z - player.global_position.z)
			var d := diff.length()
			if d < best_d and (d < 0.45 or fwd.dot(diff.normalized()) > 0.50):
				best_d = d; _hovered = sb
	if _hovered:
		hud.set_prompt(str(_hovered.get_meta("prompt", "INTERACT [E]")))
		GameState.set_mobile_interact_state(true, "USE", true)
		return
	hud.set_prompt("")
	GameState.set_mobile_interact_state(true, "USE", false)


func _unhandled_input(event: InputEvent) -> void:
	if cage_completed or is_caught:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_E:
			if hud.record_panel.visible:
				hud.close_record()
				player.input_locked = false
			elif is_hiding:
				_exit_hiding()
			elif _hovered:
				_handle_interact_id(str(_hovered.get_meta("interact_id", "")), _hovered)
		elif k == KEY_H:
			if clue_ui.visible:
				clue_ui.close_panel()
			else:
				player.input_locked = true
				clue_ui.open_panel()
		elif k == KEY_J:
			if hud.log_panel.visible:
				hud.log_panel.visible = false
				player.input_locked = false
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)
			else:
				player.input_locked = true
				hud.open_record_log(records_collected, RECORD_DATA)
		elif k == KEY_ESCAPE:
			if hud.record_panel.visible:
				hud.close_record(); player.input_locked = false; get_viewport().set_input_as_handled()
			elif hud.log_panel.visible:
				hud.log_panel.visible = false; player.input_locked = false
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)
				get_viewport().set_input_as_handled()
			elif clue_ui.visible:
				clue_ui.close_panel(); get_viewport().set_input_as_handled()
			elif hud.gfx_panel.visible:
				hud.gfx_panel.visible = false
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)
				get_viewport().set_input_as_handled()
		elif k == KEY_F10:
			hud.gfx_panel.visible = not hud.gfx_panel.visible
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if hud.gfx_panel.visible else Input.MOUSE_MODE_CAPTURED)


func _on_mobile_action(action_name: String) -> void:
	if action_name == "pause_opened":
		if player:
			player.velocity = Vector3.ZERO
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		return
	elif action_name == "pause_resumed":
		if player and not is_hiding and not hud.record_panel.visible and not clue_ui.visible:
			player.input_locked = false
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)
		return
	if cage_completed:
		return
	if action_name == "interact":
		if hud.record_panel.visible:
			hud.close_record(); player.input_locked = false
		elif is_hiding:
			_exit_hiding()
		elif _hovered:
			_handle_interact_id(str(_hovered.get_meta("interact_id", "")), _hovered)
	elif action_name == "clue":
		if clue_ui.visible:
			clue_ui.close_panel()
		else:
			player.input_locked = true; clue_ui.open_panel()
	elif action_name == "log":
		if hud.log_panel.visible:
			hud.log_panel.visible = false; player.input_locked = false
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)
		else:
			player.input_locked = true; hud.open_record_log(records_collected, RECORD_DATA)


func _handle_interact_id(iid: String, node: StaticBody3D) -> void:
	if iid.begins_with("hide_") and node:
		_enter_hiding(node)
		return

	match iid:
		"record_1":
			_collect_record("record_1", "EXPERIMENT RECORD I — PROJECT MIRROR",
				"Neural duplication achieved 99.8% memory parity.\nThe copy shares all motor reflexes and survival instincts of the original subject.")
		"record_2":
			_collect_record("record_2", "EXPERIMENT RECORD II — SUBJECT DIVERGENCE",
				"The duplicate is no longer confined to Chamber B.\nSecurity logs show it anticipating the original's movement through the corridors.")
		"record_3":
			_collect_record("record_3", "EXPERIMENT RECORD III — ANOMALY LOG",
				"Two identical subjects entered the facility sector.\nBiometric scanners can no longer distinguish the original from the copy.")
		"shutdown_lever":
			if shutdown_activated:
				return
			if _record_count() < 3:
				hud.show_notice("SHUTDOWN LOCKED", "Recover all 3 Experiment Records first (%d/3)." % _record_count(), 3.2)
				return
			shutdown_activated = true
			exit_unlocked = true
			_set_led(_facility["sd_led"], Color(0.24, 0.96, 0.56), 2.6)
			_play_sfx(CopyAudio.create_shutdown_klaxon())
			var door := _facility["exit_door"] as Node3D
			var tw := create_tween()
			tw.tween_property(door, "position:y", 4.1, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			if copy_ai:
				copy_ai.trigger_appearance(CopyAIScript.CopyMode.MOTIONLESS_STARE, Vector3(0.0, 0.2, 1.5), 0.0)
			hud.show_notice("EMERGENCY SHUTDOWN ACTIVE", "Exit Corridor unsealed! Proceed north to escape the duplication facility.", 4.5)
			_save_checkpoint("SHUTDOWN_ACTIVE")

	_refresh_hud()


func _collect_record(rid: String, title_txt: String, body_txt: String) -> void:
	if bool(records_collected.get(rid, false)):
		return
	records_collected[rid] = true
	var rm: Node3D = (_facility["rec_meshes"] as Dictionary).get(rid) as Node3D
	if rm:
		rm.visible = false
	if _held_record_vis:
		_held_record_vis.visible = true
	if player.protagonist_rig:
		player.protagonist_rig.play_action("Pick Up", 0.45, 1.5)
	_play_sfx(CopyAudio.create_record_chime())
	player.input_locked = true
	hud.open_record(title_txt, body_txt)
	_save_checkpoint("RECORD_" + rid)


func _enter_hiding(locker: StaticBody3D) -> void:
	is_hiding = true
	_locker_exit_pos = locker.get_meta("exit_pos", player.global_position) as Vector3
	player.input_locked = true
	player.velocity = Vector3.ZERO
	player.global_position = locker.get_meta("hide_pos", player.global_position) as Vector3
	if copy_ai:
		copy_ai.set_player_hidden(true)
		copy_ai.trigger_appearance(CopyAIScript.CopyMode.INVESTIGATE_HIDE, locker.global_position + Vector3(0.0, 0.0, 2.5), 0.0)


func _exit_hiding() -> void:
	is_hiding = false
	player.global_position = _locker_exit_pos
	player.input_locked = false
	if copy_ai:
		copy_ai.set_player_hidden(false)
		if copy_ai.mode == CopyAIScript.CopyMode.INVESTIGATE_HIDE and copy_ai.visible:
			copy_ai.mode = CopyAIScript.CopyMode.PURSUIT_STALK


func _on_copy_caught() -> void:
	if is_caught or cage_completed:
		return
	is_caught = true
	if player: player.input_locked = true
	if copy_ai: copy_ai.set_frozen(true)
	_play_sfx(CopyAudio.create_shutdown_klaxon())
	if hud and hud.caught_panel:
		hud.caught_panel.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_retry_pressed() -> void:
	is_caught = false
	is_hiding = false
	if hud and hud.caught_panel: hud.caught_panel.visible = false
	if SaveMgr.has_checkpoint():
		var chk := SaveMgr.load_checkpoint()
		if chk.get("ok", false):
			_apply_checkpoint(chk.get("payload", {}) as Dictionary)
	elif player:
		player.global_position = _facility["spawn"]
	if copy_ai:
		copy_ai.setup(player)
	if player: player.input_locked = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)
	_refresh_hud()


func _on_exit_zone_entered(body: Node3D) -> void:
	if body != player or cage_completed or not exit_unlocked:
		return
	cage_completed = true
	player.input_locked = true
	if copy_ai: copy_ai.set_frozen(true)
	GameState.set_mobile_gameplay_active(false)
	SaveMgr.clear_checkpoint()
	cam_ending.play_ending()


func _on_cam_ending_finished() -> void:
	if completion_overlay:
		completion_overlay.show_completion(7, GameState.CAGE07_SCENE, "", "TWO IDENTICAL PEOPLE ENTERED THE FACILITY. ONLY ONE CAME OUT.")


func _record_count() -> int:
	var c := 0
	for v in records_collected.values():
		if bool(v): c += 1
	return c


func _refresh_hud() -> void:
	var rc := _record_count()
	var obj := "Recover 3 Experiment Records (%d/3)" % rc
	var missing: Array[String] = []
	if not bool(records_collected.get("record_1", false)): missing.append("EAST Lab")
	if not bool(records_collected.get("record_2", false)): missing.append("NW Archive")
	if not bool(records_collected.get("record_3", false)): missing.append("NE Duplication")
	var nxt := "Collect remaining records: " + ", ".join(missing) + "."
	if rc == 3 and not shutdown_activated:
		obj = "Activate Emergency Shutdown"
		nxt = "Go to NORTH Shutdown Console & pull lever [E] to unseal Exit."
	elif exit_unlocked:
		obj = "Escape the Duplication Facility"
		nxt = "Walk through the open NORTH Exit Corridor to escape!"
	hud.update_objective(obj, nxt, rc, shutdown_activated, GameState.is_episode_clue_used(7))


func _save_checkpoint(cid: String) -> void:
	var p_pos: Vector3 = player.global_position if player else _facility["spawn"] as Vector3
	SaveMgr.save_checkpoint(cid, {
		"records": records_collected.duplicate(true),
		"shutdown_activated": shutdown_activated,
		"exit_unlocked": exit_unlocked,
		"clue_used": GameState.is_episode_clue_used(7),
		"player_pos": [p_pos.x, p_pos.y, p_pos.z],
	})


func _apply_checkpoint(d: Dictionary) -> void:
	var recs: Variant = d.get("records", {})
	if recs is Dictionary:
		for k in records_collected.keys():
			records_collected[k] = bool((recs as Dictionary).get(k, false))
			if records_collected[k]:
				var rm := (_facility["rec_meshes"] as Dictionary).get(k) as Node3D
				if rm: rm.visible = false
	shutdown_activated = bool(d.get("shutdown_activated", false))
	exit_unlocked = bool(d.get("exit_unlocked", false))
	if bool(d.get("clue_used", false)):
		GameState.mark_episode_clue_used(7)
	var pa: Variant = d.get("player_pos", null)
	if pa is Array and (pa as Array).size() == 3 and player:
		var arr := pa as Array
		var px := clampf(float(arr[0]), -16.5, 16.5)
		var pz := clampf(float(arr[2]), -16.5, 16.5)
		player.global_position = Vector3(px, 0.25, pz)
	if exit_unlocked:
		(_facility["exit_door"] as Node3D).position.y = 4.1
		_set_led(_facility["sd_led"], Color(0.24, 0.96, 0.56), 2.6)


func _set_led(node: Variant, col: Color, energy: float) -> void:
	if node is Node3D and (node as Node3D).get_child_count() > 0:
		var mi := (node as Node3D).get_child(0) as MeshInstance3D
		if mi: mi.material_override = Mats.make_emissive(col, energy)


func _play_sfx(stream: AudioStream) -> void:
	if _sfx_player and stream:
		_sfx_player.stream = stream
		_sfx_player.play()


func apply_graphics_preset(preset: String) -> void:
	var vp := get_viewport()
	if vp:
		match preset:
			"LOW":
				vp.positional_shadow_atlas_size = 512
				vp.scaling_3d_scale = 0.70; vp.msaa_3d = Viewport.MSAA_DISABLED
			"HIGH":
				vp.positional_shadow_atlas_size = 2048
				vp.scaling_3d_scale = 1.0; vp.msaa_3d = Viewport.MSAA_2X
			_:
				vp.positional_shadow_atlas_size = 1024
				vp.scaling_3d_scale = 0.78; vp.msaa_3d = Viewport.MSAA_DISABLED
	if world_env and world_env.environment:
		world_env.environment.ssao_enabled = (preset == "HIGH")
		world_env.environment.glow_enabled = false
	if dir_light:
		dir_light.shadow_enabled = false
		dir_light.light_energy = 0.08


func _exit_tree() -> void:
	Mats.clear_cache()
	CopyFacilityBuilder.clear_cache()
