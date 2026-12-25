extends Node3D

const WorldBuilder = preload("res://Game/Cage06/Environment/FacilityWorldBuilder.gd")
const CreatureScript = preload("res://Game/Cage06/AI/LockdownCreatureAI.gd")
const LockdownAudio = preload("res://Game/Cage06/Core/LockdownAudio.gd")
const LockdownMaterials = preload("res://Game/Cage06/Core/LockdownMaterials.gd")
const LockdownInventory = preload("res://Game/Cage06/Core/LockdownInventory.gd")
const SaveService = preload("res://Game/Cage06/Core/EpisodeSaveService.gd")
const LockdownHUD = preload("res://Game/Cage06/UI/LockdownHUD.gd")
const LockdownClueUI = preload("res://Game/Cage06/UI/LockdownClueUI.gd")
const BreakerPanelUI = preload("res://Game/Cage06/Systems/BreakerPanelUI.gd")
const GeneratorTaskUI = preload("res://Game/Cage06/Systems/GeneratorTaskUI.gd")
const Subject006Reveal = preload("res://Game/Cage06/Systems/Subject006Reveal.gd")

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var dir_light: DirectionalLight3D = $DirectionalLight3D
@onready var player: CharacterBody3D = $Player
@onready var completion_overlay: Control = $UI/Completion_Overlay

var hud: LockdownHUD
var clue_ui: LockdownClueUI
var breaker_ui: BreakerPanelUI
var gen_ui: GeneratorTaskUI
var subject_reveal: Subject006Reveal
var creature: CreatureScript
var inventory: LockdownInventory = LockdownInventory.new()
var _fac: Dictionary = {}

# State Flags
var lockdown_triggered: bool = false
var fuse_box_opened: bool = false
var fuse_inserted: bool = false
var breakers_routed: bool = false
var generator_started: bool = false
var exit_unlocked: bool = false
var reveal_shown: bool = false
var cage_completed: bool = false
var is_dead: bool = false
var is_hiding: bool = false
var _locker_id: String = ""
var _locker_exit: Vector3 = Vector3.ZERO
var _hovered: StaticBody3D = null

var _held_mount: Node3D = null
var _held_fuse_vis: Node3D = null
var _held_card_vis: Node3D = null
var _amb_player: AudioStreamPlayer
var _alarm_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _noise_step_timer: float = 0.0
var _pulse_t: float = 0.0


func _ready() -> void:
	GameState.ensure_input_actions()
	GameState.is_transitioning = false
	GameState.current_cage = 6

	if completion_overlay:
		completion_overlay.visible = false
		completion_overlay.modulate.a = 0.0

	_fac = WorldBuilder.build(self)
	_setup_player()
	_setup_creature()
	_setup_ui()
	_setup_audio()
	_setup_mobile()
	apply_graphics_preset("MEDIUM")

	inventory.inventory_changed.connect(func() -> void:
		hud.update_inventory(inventory)
		_update_held_prop()
	)

	var resumed := false
	if not GameState.TEMPORARY_SESSION_ONLY_RESET_ON_LAUNCH and SaveService.has_checkpoint():
		var chk := SaveService.load_checkpoint()
		if chk.get("ok", false):
			_apply_checkpoint(chk.get("payload", {}) as Dictionary)
			resumed = true

	if player and player.camera:
		player.camera.current = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)
	if not GameState.mobile_action_triggered.is_connected(_on_mobile_action):
		GameState.mobile_action_triggered.connect(_on_mobile_action)

	_refresh_hud()
	if not resumed:
		_run_awakening_lockdown_sequence()


func _setup_player() -> void:
	if not player: return
	player.global_position = _fac["spawn"]
	player.rotation_degrees = Vector3.ZERO
	player.allow_flashlight = true
	player.allow_crouch = true
	player.allow_jump = false
	player.set_flashlight_active(true, true)
	player.apply_camera_mode(GameState.get_camera_mode(), true)

	if player.protagonist_rig and "_right_hand_attach" in player.protagonist_rig:
		var rh := player.protagonist_rig.get("_right_hand_attach") as Node3D
		if rh:
			_held_mount = Node3D.new(); _held_mount.position = Vector3(-0.35, 4.2, 1.4); _held_mount.rotation_degrees = Vector3(10.0, 0.0, -15.0); rh.add_child(_held_mount)
			_held_fuse_vis = Node3D.new()
			var fm := MeshInstance3D.new(); var fc := CylinderMesh.new(); fc.top_radius = 2.6; fc.bottom_radius = 2.6; fc.height = 14.0
			fm.mesh = fc; fm.material_override = LockdownMaterials.make_emissive(Color(0.98, 0.80, 0.24), 1.6); _held_fuse_vis.add_child(fm)
			_held_fuse_vis.visible = false; _held_mount.add_child(_held_fuse_vis)

			_held_card_vis = Node3D.new()
			var cm := MeshInstance3D.new(); var cb := BoxMesh.new(); cb.size = Vector3(8.5, 0.8, 5.5)
			cm.mesh = cb; cm.material_override = LockdownMaterials.make_emissive(Color(0.24, 0.88, 1.0), 1.6); _held_card_vis.add_child(cm)
			_held_card_vis.visible = false; _held_mount.add_child(_held_card_vis)


func _setup_creature() -> void:
	creature = CreatureScript.new(); creature.name = "EscapedCreature"; add_child(creature)
	var bwps: Array[Vector3] = []; for v in _fac["breakout_waypoints"]: bwps.append(v as Vector3)
	var pwps: Array[Vector3] = []; for v in _fac["patrol_waypoints"]: pwps.append(v as Vector3)
	creature.setup_contained(_fac["creature_chamber_pos"], bwps, pwps, player)
	creature.player_caught.connect(_on_player_caught)
	creature.locker_banged.connect(_on_locker_banged)


func _setup_ui() -> void:
	hud = LockdownHUD.new(); add_child(hud)
	hud.retry_requested.connect(_on_retry_pressed)
	hud.graphics_preset_requested.connect(apply_graphics_preset)
	hud.update_inventory(inventory)

	clue_ui = LockdownClueUI.new(); add_child(clue_ui)
	clue_ui.clue_selected.connect(func(_id: String) -> void: _refresh_hud())
	clue_ui.closed.connect(_restore_gameplay_input)

	breaker_ui = BreakerPanelUI.new(); add_child(breaker_ui)
	breaker_ui.routing_succeeded.connect(_on_breakers_routed)
	breaker_ui.bus_changed.connect(_animate_breaker_lever)
	breaker_ui.routing_failed_noise.connect(func() -> void:
		_play_sfx(LockdownAudio.create_breaker_clunk())
		if creature: creature.hear_noise(player.global_position, 18.0)
	)
	breaker_ui.closed.connect(_restore_gameplay_input)

	gen_ui = GeneratorTaskUI.new(); add_child(gen_ui)
	gen_ui.generator_started.connect(_on_generator_started)
	gen_ui.closed.connect(_restore_gameplay_input)

	subject_reveal = Subject006Reveal.new(); add_child(subject_reveal)
	subject_reveal.reveal_completed.connect(_on_reveal_completed)

	(_fac["exit_zone"] as Area3D).body_entered.connect(_on_exit_zone_entered)


func _setup_audio() -> void:
	_amb_player = AudioStreamPlayer.new(); _amb_player.stream = LockdownAudio.create_calm_hum(); _amb_player.volume_db = -14.0; _amb_player.autoplay = true; add_child(_amb_player)
	_alarm_player = AudioStreamPlayer.new(); _alarm_player.stream = LockdownAudio.create_lockdown_alarm(); _alarm_player.volume_db = -18.0; add_child(_alarm_player)
	_sfx_player = AudioStreamPlayer.new(); _sfx_player.volume_db = -5.0; add_child(_sfx_player)


func _setup_mobile() -> void:
	GameState.configure_mobile_controls({
		"cage": 6, "gameplay_active": true, "interact_visible": true, "interact_label": "USE",
		"flashlight_visible": true, "flashlight_on": true, "combat_visible": false,
		"custom_actions": [
			{"id": "toggle_crouch", "label": "CROUCH", "hold": false},
			{"id": "sprint", "label": "SPRINT", "hold": true},
			{"id": "clue", "label": "CLUES", "hold": false},
		],
	})


func _run_awakening_lockdown_sequence() -> void:
	# Scene 1: Start seated/lying on cot in calm clinical light, then rise to standing
	player.input_locked = true
	player.global_position = Vector3(-2.05, 0.92, 13.8)
	player.rotation_degrees = Vector3(0.0, -35.0, 0.0)
	player.camera_pitch = deg_to_rad(26.0)
	if player.has_method("_sync_camera_pitch"): player._sync_camera_pitch()
	if player.protagonist_rig:
		player.protagonist_rig.play_clip("Idle", true, 0.05)
		player.protagonist_rig.set_crouch_factor(0.85)
	hud.show_notice("UNIT 06 // AWAKENING", "Calm clinical ambience... Wait.", 2.2)

	await get_tree().create_timer(1.1).timeout
	if not is_inside_tree(): return

	var stand_tw := create_tween().set_parallel(true)
	stand_tw.tween_property(player, "global_position", Vector3(-1.0, 0.25, 13.8), 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	stand_tw.tween_property(player, "rotation_degrees:y", 0.0, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	stand_tw.tween_property(player, "camera_pitch", deg_to_rad(-2.0), 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if player.protagonist_rig:
		player.protagonist_rig.play_clip("Idle", true, 0.35)
		player.protagonist_rig.set_crouch_factor(0.0)
	await stand_tw.finished
	if not is_inside_tree(): return
	if player.has_method("_sync_camera_pitch"): player._sync_camera_pitch()

	# Lockdown activates: klaxon, emergency red lights, Pod Glass Shatters, Awakening Door unseals, Containment Breakout!
	lockdown_triggered = true
	if _alarm_player: _alarm_player.play()
	_set_facility_emergency_red(true)
	_play_sfx(LockdownAudio.create_breach_crash())
	_trigger_pod_glass_break()
	var sp := _fac.get("breach_spark") as CPUParticles3D
	if sp: sp.restart(); sp.emitting = true
	if creature: creature.trigger_breakout()

	var tw := create_tween()
	tw.tween_property(_fac["awake_door"] as Node3D, "position:y", 4.1, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_play_sfx(LockdownAudio.create_door_hydraulic())
	player.input_locked = false
	hud.show_notice("LOCKDOWN INITIATED — CONTAINMENT BREACH!", "Restore power (3 tasks), grab the Security Card in the East Office, and escape!", 5.0)
	_refresh_hud()


func _trigger_pod_glass_break() -> void:
	var intact := _fac.get("pod_glass_intact") as Node3D
	if intact: intact.visible = false
	var shards := _fac.get("pod_glass_shards", []) as Array
	for i in range(shards.size()):
		var sh := shards[i] as Node3D
		if not sh: continue
		sh.visible = true
		var ang := -1.1 + float(i) * 0.36
		var dest := Vector3(13.6 + sin(ang) * (1.2 + float(i % 3) * 0.35), 0.04, -8.3 + cos(ang) * (0.9 + float(i % 2) * 0.4))
		var tw := create_tween().set_parallel(true)
		tw.tween_property(sh, "position", dest, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(sh, "rotation_degrees", Vector3(82.0, float(i * 47), 18.0), 0.55)


func _set_facility_emergency_red(emergency: bool) -> void:
	var col := Color(0.94, 0.26, 0.22) if emergency else Color(0.84, 0.92, 1.0)
	for ld in _fac["lamps"]:
		var ol := ld["light"] as OmniLight3D
		if ol: ol.light_color = col
		_set_box_emissive(ld["emit"], col, 2.0)


func _process(delta: float) -> void:
	if cage_completed or is_dead:
		return

	if lockdown_triggered and not generator_started:
		_pulse_t += delta
		var k := 0.82 + 0.18 * sin(_pulse_t * 3.6)
		for ld in _fac["lamps"]:
			var ol := ld["light"] as OmniLight3D
			if ol: ol.light_energy = 2.2 * k

	if generator_started and _fac.get("gen_rotor"):
		(_fac["gen_rotor"] as Node3D).rotate_x(delta * 12.0)

	if is_hiding and creature:
		hud.update_hiding(true, creature.get_suspicion())
		return
	hud.update_hiding(false, 0.0)

	if player and not player.input_locked:
		var spd := Vector2(player.velocity.x, player.velocity.z).length()
		if spd > 1.2:
			_noise_step_timer -= delta
			if _noise_step_timer <= 0.0:
				var spr := Input.is_key_pressed(KEY_SHIFT) or GameState.is_mobile_action_held("sprint")
				_noise_step_timer = 0.34 if spr else 0.55
				if not player.is_crouching and creature:
					creature.hear_noise(player.global_position, 14.5 if spr else 6.5)

	_update_interact_hover()


func _update_interact_hover() -> void:
	_hovered = null
	if not player or not player.interact_ray: hud.set_prompt(""); return
	player.interact_ray.force_raycast_update()
	if player.interact_ray.is_colliding():
		var hit: Object = player.interact_ray.get_collider()
		if hit is StaticBody3D and hit.is_in_group("lockdown_interactable"):
			_hovered = hit as StaticBody3D
	if _hovered == null:
		var fwd := -player.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length() > 0.01: fwd = fwd.normalized()
		var best_d := 2.35
		for n in get_tree().get_nodes_in_group("lockdown_interactable"):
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
	if cage_completed or is_dead or subject_reveal.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_E:
			if hud.doc_panel.visible: hud.close_doc(); _restore_gameplay_input()
			elif is_hiding: _exit_hiding()
			elif _hovered: _handle_interact_id(str(_hovered.get_meta("interact_id", "")), _hovered)
		elif k == KEY_H:
			if clue_ui.visible: clue_ui.close_panel()
			else: player.input_locked = true; clue_ui.open_panel()
		elif k == KEY_F10:
			hud.gfx_panel.visible = not hud.gfx_panel.visible
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if hud.gfx_panel.visible else Input.MOUSE_MODE_CAPTURED)
		elif k == KEY_ESCAPE:
			if hud.doc_panel.visible:
				hud.close_doc(); _restore_gameplay_input(); get_viewport().set_input_as_handled()
			elif clue_ui.visible:
				clue_ui.close_panel(); get_viewport().set_input_as_handled()
			elif breaker_ui.visible:
				breaker_ui.visible = false; _restore_gameplay_input(); get_viewport().set_input_as_handled()
			elif gen_ui.visible:
				gen_ui.visible = false; _restore_gameplay_input(); get_viewport().set_input_as_handled()
			elif hud.gfx_panel.visible:
				hud.gfx_panel.visible = false; _restore_gameplay_input(); get_viewport().set_input_as_handled()


func _on_mobile_action(action_name: String) -> void:
	if action_name == "pause_opened":
		if player: player.velocity = Vector3.ZERO
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE); return
	elif action_name == "pause_resumed":
		_restore_gameplay_input(); return
	if cage_completed or is_dead: return
	if action_name == "interact":
		if hud.doc_panel.visible: hud.close_doc(); _restore_gameplay_input()
		elif is_hiding: _exit_hiding()
		elif _hovered: _handle_interact_id(str(_hovered.get_meta("interact_id", "")), _hovered)
	elif action_name == "clue":
		if clue_ui.visible: clue_ui.close_panel()
		else: player.input_locked = true; clue_ui.open_panel()


func _restore_gameplay_input() -> void:
	if player and not is_hiding and not is_dead and not hud.doc_panel.visible and not clue_ui.visible and not breaker_ui.visible and not gen_ui.visible and not subject_reveal.visible:
		player.input_locked = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)


func _handle_interact_id(iid: String, node: StaticBody3D) -> void:
	if iid.begins_with("hide_") and node:
		_enter_hiding(node); return

	match iid:
		"pickup_fuse":
			if inventory.has_fuse or inventory.fuse_used: return
			inventory.give_fuse()
			(_fac["fuse_mesh"] as Node3D).visible = false
			if player.protagonist_rig: player.protagonist_rig.play_action("Pick Up", 0.45, 1.5)
			_play_sfx(LockdownAudio.create_fuse_snap())
			hud.show_notice("FUSE COLLECTED", "Install the High-Voltage Fuse in Electrical Maintenance (West Wing).", 3.5)
			_save_checkpoint("FUSE_COLLECTED")

		"task_fuse_box":
			if fuse_inserted: hud.show_notice("FUSE BOX ACTIVE", "Fuse installed and conduit energized.", 2.2); return
			if not fuse_box_opened:
				fuse_box_opened = true
				var tw := create_tween()
				tw.tween_property(_fac["fuse_door"] as Node3D, "rotation_degrees:y", -105.0, 0.45)
				_play_sfx(LockdownAudio.create_breaker_clunk())
				if not inventory.has_fuse:
					hud.show_notice("FUSE SLOT EMPTY", "Find the High-Voltage Fuse in the East Security Office.", 3.2)
					return
			if not inventory.consume_fuse():
				hud.show_notice("MISSING FUSE", "Locate the High-Voltage Fuse in the East Security Office.", 3.2); return
			fuse_inserted = true
			(_fac["fuse_slot"] as Node3D).visible = true
			var fsp := _fac.get("fuse_sparks") as CPUParticles3D
			if fsp: fsp.restart(); fsp.emitting = true
			_set_box_emissive(_fac["fuse_led"], Color(0.24, 0.96, 0.52), 2.5)
			_set_box_emissive(_fac["fuse_conduit"], Color(0.24, 0.96, 0.52), 1.8)
			_play_sfx(LockdownAudio.create_fuse_snap())
			if creature: creature.hear_noise(node.global_position, 13.0)
			hud.show_notice("TASK 1/3: FUSE INSTALLED", "Fuse box energized! Now balance the Circuit Breaker Panel to 240V.", 4.0)
			_save_checkpoint("FUSE_INSERTED")

		"task_breakers":
			if breakers_routed: hud.show_notice("BREAKERS BALANCED", "240V circuit routing already locked.", 2.0); return
			player.input_locked = true
			breaker_ui.open_panel()

		"task_generator":
			if generator_started: hud.show_notice("GENERATOR ONLINE", "Main power already restored.", 2.0); return
			if not fuse_inserted or not breakers_routed:
				hud.show_notice("GENERATOR LOCKED", "Complete Fuse Replacement and 240V Breaker Routing first.", 3.5); return
			player.input_locked = true
			gen_ui.open_panel()

		"pickup_card":
			if inventory.has_card: return
			inventory.give_card()
			(_fac["card_mesh"] as Node3D).visible = false
			if player.protagonist_rig: player.protagonist_rig.play_action("Pick Up", 0.45, 1.5)
			_play_sfx(LockdownAudio.create_card_swipe())
			hud.show_notice("SECURITY ACCESS CARD ACQUIRED", "Added to Inventory. Swipe at the North Exit Blast Door once Power is 3/3.", 4.0)
			_save_checkpoint("CARD_COLLECTED")

		"read_sec_note":
			player.input_locked = true
			hud.open_doc("SECURITY OFFICE MEMO", "LOCKDOWN PROTOCOL:\n1. Spare High-Voltage Fuse stored in the supply cabinet.\n2. Balance Maintenance Breakers to 240V.\n3. Crank Backup Generator in NW bay.\n4. Use Level-4 Access Card at North Exit.")

		"read_obs_terminal":
			player.input_locked = true
			hud.open_doc("CONTAINMENT BAY LOG", "BREACH DETECTED IN UNIT 06.\nAutomated lockdown sealed all bulkheads.\nEmergency record transfer queued for Exit Airlock terminal.")

		"use_exit_reader":
			if exit_unlocked: return
			if _power_count() < 3 or not inventory.has_card:
				hud.show_notice("ACCESS DENIED", "Requires Power 3/3 (%d/3) and Security Access Card." % _power_count(), 3.2); return
			inventory.consume_card()
			exit_unlocked = true
			_set_box_emissive(_fac["reader_led"], Color(0.24, 0.96, 0.52), 2.6)
			_set_box_emissive(_fac["exit_strip"], Color(0.24, 0.96, 0.52), 2.6)
			_play_sfx(LockdownAudio.create_card_swipe())
			var tw := create_tween()
			tw.tween_property(_fac["exit_door"] as Node3D, "position:y", 4.1, 1.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_play_sfx(LockdownAudio.create_door_hydraulic())
			hud.show_notice("EXIT UNLOCKED", "Walk through the North Blast Door to escape!", 4.0)
			_save_checkpoint("EXIT_UNLOCKED")

	_refresh_hud()


func _on_breakers_routed() -> void:
	breakers_routed = true
	for i in range(3):
		_animate_breaker_lever(i, 2)
	_set_box_emissive(_fac["breaker_led"], Color(0.24, 0.96, 0.52), 2.5)
	_play_sfx(LockdownAudio.create_breaker_clunk())
	_restore_gameplay_input()
	hud.show_notice("TASK 2/3: 240V ROUTED", "Circuit balanced! Proceed to the NW Backup Generator Room.", 4.0)
	_save_checkpoint("BREAKERS_ROUTED")
	_refresh_hud()


func _animate_breaker_lever(bus_idx: int, level_idx: int) -> void:
	var levers := _fac.get("breaker_levers", []) as Array
	if bus_idx < 0 or bus_idx >= levers.size():
		return
	var lv := levers[bus_idx] as Node3D
	if not lv:
		return
	var target_deg := -38.0 + float(level_idx) * 38.0
	var tw := create_tween()
	tw.tween_property(lv, "rotation_degrees:x", target_deg, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_play_sfx(LockdownAudio.create_breaker_clunk())


func _on_generator_started() -> void:
	generator_started = true
	_set_box_emissive(_fac["gen_led"], Color(0.24, 0.96, 0.52), 2.6)
	_play_sfx(LockdownAudio.create_generator_startup())
	if _alarm_player: _alarm_player.volume_db = -28.0
	_set_facility_emergency_red(false)
	if creature: creature.hear_noise((_fac["gen_led"] as Node3D).global_position, 26.0)
	_restore_gameplay_input()
	hud.show_notice("TASK 3/3: POWER RESTORED!", "Main lighting online! Head to the North Exit with the Security Access Card.", 4.5)
	_save_checkpoint("POWER_RESTORED")
	_refresh_hud()


func _enter_hiding(locker: StaticBody3D) -> void:
	is_hiding = true
	_locker_id = str(locker.get_meta("locker_id", ""))
	_locker_exit = locker.get_meta("exit_pos", player.global_position) as Vector3
	player.input_locked = true; player.velocity = Vector3.ZERO
	player.global_position = locker.get_meta("hide_pos", player.global_position) as Vector3
	_play_sfx(LockdownAudio.create_breaker_clunk())
	if creature: creature.set_player_hidden(true, _locker_id, locker.global_position)


func _exit_hiding() -> void:
	is_hiding = false; player.global_position = _locker_exit; player.input_locked = false
	if creature: creature.set_player_hidden(false)
	_play_sfx(LockdownAudio.create_breaker_clunk())


func _on_locker_banged(_lid: String) -> void:
	if not is_hiding: return
	_play_sfx(LockdownAudio.create_metal_bang())
	_exit_hiding()
	hud.show_notice("LOCKER COMPROMISED!", "The creature tore the locker open! RUN!", 2.5)


func _on_player_caught() -> void:
	if is_dead or cage_completed: return
	is_dead = true; player.input_locked = true; hud.death_panel.visible = true; Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_retry_pressed() -> void:
	is_dead = false; is_hiding = false; hud.death_panel.visible = false; player.input_locked = false
	if SaveService.has_checkpoint():
		var chk := SaveService.load_checkpoint()
		if chk.get("ok", false): _apply_checkpoint(chk.get("payload", {}) as Dictionary)
	else:
		inventory.deserialize({})
		fuse_box_opened = false
		fuse_inserted = false
		breakers_routed = false
		generator_started = false
		exit_unlocked = false
		reveal_shown = false
		if _fac.get("fuse_mesh"): (_fac["fuse_mesh"] as Node3D).visible = true
		if _fac.get("card_mesh"): (_fac["card_mesh"] as Node3D).visible = true
		if _fac.get("fuse_slot"): (_fac["fuse_slot"] as Node3D).visible = false
		if _fac.get("fuse_door"): (_fac["fuse_door"] as Node3D).rotation_degrees.y = 0.0
		if _fac.get("exit_door"): (_fac["exit_door"] as Node3D).position.y = 1.4
		_set_box_emissive(_fac.get("fuse_led"), Color(0.94, 0.26, 0.22), 1.8)
		_set_box_emissive(_fac.get("breaker_led"), Color(0.94, 0.26, 0.22), 1.8)
		_set_box_emissive(_fac.get("gen_led"), Color(0.94, 0.26, 0.22), 1.8)
		_set_box_emissive(_fac.get("reader_led"), Color(0.94, 0.26, 0.22), 1.8)
		_set_facility_emergency_red(true)
		_update_held_prop()
		player.global_position = _fac["spawn"]
	if creature:
		var bwps: Array[Vector3] = []; for v in _fac["breakout_waypoints"]: bwps.append(v as Vector3)
		var pwps: Array[Vector3] = []; for v in _fac["patrol_waypoints"]: pwps.append(v as Vector3)
		creature.setup_contained(_fac["creature_chamber_pos"], bwps, pwps, player)
		creature.trigger_breakout()
		creature.set_player_hidden(false)
	_restore_gameplay_input()
	_refresh_hud()


func _on_exit_zone_entered(body: Node3D) -> void:
	if body != player or cage_completed or not exit_unlocked:
		return
	cage_completed = true
	player.input_locked = true
	if creature:
		creature.set_frozen(true)
	GameState.set_mobile_gameplay_active(false)
	SaveService.clear_checkpoint()
	# Mandatory Subject 006 Reveal BEFORE CompletionRewardOverlay!
	reveal_shown = true
	subject_reveal.show_reveal()


func _on_reveal_completed() -> void:
	if completion_overlay:
		completion_overlay.show_completion(6, GameState.CAGE06_SCENE, GameState.CAGE07_SCENE)


func _power_count() -> int:
	return int(fuse_inserted) + int(breakers_routed) + int(generator_started)


func _update_held_prop() -> void:
	if _held_fuse_vis: _held_fuse_vis.visible = inventory.has_fuse
	if _held_card_vis: _held_card_vis.visible = inventory.has_card and not inventory.card_used and not inventory.has_fuse


func _refresh_hud() -> void:
	var pc := _power_count()
	var obj := "Restore Facility Power (%d/3)" % pc
	var nxt := "EAST Security Office: Pick up glowing High-Voltage Fuse on cabinet."
	if inventory.has_fuse and not fuse_inserted:
		nxt = "WEST Electrical Maintenance: Install Fuse into wall Fuse Box."
	elif fuse_inserted and not breakers_routed:
		nxt = "WEST Electrical Maintenance: Activate Breaker Panel (balance to 240V)."
	elif breakers_routed and not generator_started:
		nxt = "NW Backup Generator Room: Start Generator (Prime + Hold Crank)."
	elif pc == 3 and not inventory.has_card:
		obj = "Collect Security Access Card"
		nxt = "EAST Security Office: Collect glowing cyan Access Card on the desk."
	elif pc == 3 and inventory.has_card and not exit_unlocked:
		obj = "Unlock North Emergency Exit"
		nxt = "NORTH Exit Blast Door: Use Access Card at the Exit Card Reader."
	elif exit_unlocked:
		obj = "Escape the Lockdown"
		nxt = "Walk through the open North Exit Blast Door!"
	hud.update_objective(obj, nxt, pc, GameState.is_episode_clue_used(6))


func _save_checkpoint(cid: String) -> void:
	var p_pos: Vector3 = player.global_position if player else _fac["spawn"] as Vector3
	SaveService.save_checkpoint(cid, {
		"inventory": inventory.serialize(),
		"fuse_box_opened": fuse_box_opened,
		"fuse_inserted": fuse_inserted,
		"breakers_routed": breakers_routed,
		"generator_started": generator_started,
		"exit_unlocked": exit_unlocked,
		"clue_used": GameState.is_episode_clue_used(6),
		"player_pos": [p_pos.x, p_pos.y, p_pos.z],
	})


func _apply_checkpoint(d: Dictionary) -> void:
	inventory.deserialize(d.get("inventory", {}) as Dictionary)
	fuse_box_opened = bool(d.get("fuse_box_opened", false))
	fuse_inserted = bool(d.get("fuse_inserted", false))
	breakers_routed = bool(d.get("breakers_routed", false))
	generator_started = bool(d.get("generator_started", false))
	exit_unlocked = bool(d.get("exit_unlocked", false))
	if bool(d.get("clue_used", false)): GameState.mark_episode_clue_used(6)
	var pa: Variant = d.get("player_pos", null)
	if pa is Array and (pa as Array).size() == 3 and player:
		var arr := pa as Array
		player.global_position = Vector3(clampf(float(arr[0]), -15.5, 15.5), 0.25, clampf(float(arr[2]), -16.5, 15.5))
	if inventory.has_fuse or fuse_inserted: (_fac["fuse_mesh"] as Node3D).visible = false
	if fuse_box_opened: (_fac["fuse_door"] as Node3D).rotation_degrees.y = -105.0
	if fuse_inserted:
		(_fac["fuse_slot"] as Node3D).visible = true
		_set_box_emissive(_fac["fuse_led"], Color(0.24, 0.96, 0.52), 2.5)
		_set_box_emissive(_fac["fuse_conduit"], Color(0.24, 0.96, 0.52), 1.8)
	if breakers_routed:
		_set_box_emissive(_fac["breaker_led"], Color(0.24, 0.96, 0.52), 2.5)
		for i in range(3): _animate_breaker_lever(i, 2)
	if generator_started:
		_set_box_emissive(_fac["gen_led"], Color(0.24, 0.96, 0.52), 2.6)
		_set_facility_emergency_red(false)
	if inventory.has_card or inventory.card_used: (_fac["card_mesh"] as Node3D).visible = false
	if exit_unlocked:
		(_fac["exit_door"] as Node3D).position.y = 4.1
		_set_box_emissive(_fac["reader_led"], Color(0.24, 0.96, 0.52), 2.6)
		_set_box_emissive(_fac["exit_strip"], Color(0.24, 0.96, 0.52), 2.6)
	_update_held_prop()


func _set_box_emissive(node: Variant, col: Color, energy: float) -> void:
	if node is Node3D and (node as Node3D).get_child_count() > 0:
		var mi := (node as Node3D).get_child(0) as MeshInstance3D
		if mi: mi.material_override = LockdownMaterials.make_emissive(col, energy)


func _play_sfx(s: AudioStream) -> void:
	if _sfx_player and s: _sfx_player.stream = s; _sfx_player.play()


func apply_graphics_preset(preset: String) -> void:
	var vp := get_viewport()
	if vp:
		vp.positional_shadow_atlas_size = 0
		match preset:
			"LOW": vp.scaling_3d_scale = 0.70; vp.msaa_3d = Viewport.MSAA_DISABLED
			"HIGH": vp.scaling_3d_scale = 1.0; vp.msaa_3d = Viewport.MSAA_2X
			_: vp.scaling_3d_scale = 0.78; vp.msaa_3d = Viewport.MSAA_DISABLED
	if world_env and world_env.environment:
		world_env.environment.ssao_enabled = (preset == "HIGH")
		world_env.environment.glow_enabled = false
	if dir_light:
		dir_light.shadow_enabled = false
		dir_light.light_energy = 0.08


func _exit_tree() -> void:
	LockdownMaterials.clear_cache()
	FacilityWorldBuilder.clear_cache()
