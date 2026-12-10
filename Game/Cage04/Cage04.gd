extends Node3D

const ProceduralMaterials = preload("res://Scripts/ProceduralMaterials.gd")
const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

const LIGHT_COUNT: int = 30
const PAIR_SWAP_INTERVAL: float = 3.2
const PAIR_STAGGER: float = 0.21

enum ActiveEnv { MAIN_CHAMBER, ZOMBIE_ARENA, ELECTRICAL_ROOM }

var active_env: ActiveEnv = ActiveEnv.MAIN_CHAMBER
var _light_mats: Array[StandardMaterial3D] = []
var _light_is_on: Array[bool] = []
var _light_blend: Array[float] = []
var _pair_flipped: Array[bool] = []
var _cycle_time: float = 0.0
var _is_teleporting: bool = false
var _is_smashing: bool = false
var _hammer_rest_rot: Vector3 = Vector3.ZERO
var _damage_flash_alpha: float = 0.0

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var player: CharacterBody3D = $Player
@onready var combat_rig: Node3D = $Player/FP_Camera/CombatRig
@onready var hammer_viewmodel: Node3D = $Player/FP_Camera/HammerViewmodel
@onready var zombie_arena: Node3D = $ZombieArena
@onready var electrical_room: Node3D = $ElectricalRoom
@onready var wire_panel_ui: CanvasLayer = $WirePanelUI
@onready var keypad_ui: Control = $UI/KeypadUI
@onready var completion_overlay: Control = $UI/CompletionOverlay
@onready var hidden_clue: StaticBody3D = $HiddenClue
@onready var destructible_box: Node3D = $DestructibleBox
@onready var keypad_unit: StaticBody3D = $KeypadUnit
@onready var exit_zone: Area3D = $ExitZone
@onready var ceiling_lights_root: Node3D = $CeilingLights
@onready var marker_zombie: Area3D = $Marker_ZombieArena
@onready var marker_electrical: Area3D = $Marker_ElectricalRoom
@onready var ambient_audio: AudioStreamPlayer = $Ambient_Audio
@onready var teleport_sound: AudioStreamPlayer = $Teleport_Sound

@onready var status_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/Status_Label
@onready var hp_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/StatsRow/HP_Label
@onready var hp_bar: ProgressBar = $UI/HUD/HeaderPanel/HeaderVBox/StatsRow/HP_Bar
@onready var zombies_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/StatsRow/Zombies_Label
@onready var hammer_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/StatsRow/Hammer_Label
@onready var flashlight_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/StatsRow/Flashlight_Label
@onready var controls_hint: Label = $UI/HUD/Controls_Hint
@onready var interact_prompt: Control = $UI/HUD/Interact_Prompt
@onready var prompt_label: Label = $UI/HUD/Interact_Prompt/Prompt_Label
@onready var reticle: Control = $UI/HUD/Reticle
@onready var welcome_banner: Control = $UI/HUD/WelcomeBanner
@onready var damage_vignette: ColorRect = $UI/HUD/DamageVignette
@onready var low_health_label: Label = $UI/HUD/LowHealthLabel
@onready var status_notice: PanelContainer = $UI/HUD/StatusNotice
@onready var notice_title: Label = $UI/HUD/StatusNotice/VBox/Title
@onready var notice_sub: Label = $UI/HUD/StatusNotice/VBox/Sub
@onready var fail_overlay: Control = $UI/HUD/ChallengeFailOverlay
@onready var retry_button: Button = $UI/HUD/ChallengeFailOverlay/Box/RetryButton
@onready var teleport_veil: ColorRect = $UI/HUD/TeleportVeil
@onready var note_overlay: PanelContainer = $UI/HUD/NoteOverlay
@onready var note_title: Label = $UI/HUD/NoteOverlay/VBox/Title
@onready var note_body: Label = $UI/HUD/NoteOverlay/VBox/Body
@onready var note_close_btn: Button = $UI/HUD/NoteOverlay/VBox/CloseBtn
@onready var sfx_player: AudioStreamPlayer = $Teleport_Sound


func _ready() -> void:
	GameState.ensure_input_actions()
	GameState.prepare_cage_entry(4)
	GameState.is_transitioning = false

	_apply_crimson_materials()
	_setup_ceiling_lights()
	_setup_audio()

	combat_rig.bind_player(player)
	combat_rig.set_enemies(zombie_arena.get_zombies())
	combat_rig.attack_landed.connect(_on_combat_attack_landed)
	combat_rig.set_combat_enabled(false)

	zombie_arena.challenge_completed.connect(_on_zombie_challenge_completed)
	zombie_arena.remaining_changed.connect(func(_rem): _refresh_hud())
	zombie_arena.player_damaged.connect(_on_player_damaged_in_arena)
	zombie_arena.deactivate_arena()

	wire_panel_ui.power_restored.connect(_on_wire_power_restored)
	wire_panel_ui.closed.connect(_on_wire_panel_closed)
	electrical_room.hammer_collected.connect(_on_electrical_hammer_collected)
	electrical_room.set_active(false)

	destructible_box.sync_state(GameState.cage04_box_strikes, GameState.cage04_box_destroyed)
	destructible_box.box_struck.connect(_on_box_struck)
	destructible_box.box_destroyed.connect(_on_box_destroyed)

	keypad_ui.terminal_title = "CAGE 04 EXIT KEYPAD"
	keypad_ui.target_code = GameState.cage04_password
	keypad_ui.code_accepted.connect(_on_keypad_accepted)
	keypad_ui.code_rejected.connect(_on_keypad_rejected)
	keypad_ui.closed.connect(_on_keypad_closed)

	note_close_btn.pressed.connect(_close_note_overlay)
	exit_zone.body_entered.connect(_on_exit_zone_entered)
	_hammer_rest_rot = hammer_viewmodel.rotation
	hammer_viewmodel.visible = GameState.cage04_has_hammer

	if GameState.cage04_exit_unlocked:
		_unlock_exit_door(true)

	if GameState.cage04_has_return_transform:
		player.global_position = GameState.cage04_return_position
		player.rotation = Vector3(0.0, GameState.cage04_return_rotation_y, 0.0)
	else:
		player.global_position = Vector3(0.0, 0.0, 3.0)
		player.rotation = Vector3.ZERO

	player.allow_flashlight = true
	player.combat_override_asd = false
	player.set_input_locked(false)
	player.set_flashlight_active(false, true)
	player.flashlight_toggled.connect(_on_flashlight_toggled)

	marker_zombie.set_locked(GameState.cage04_zombie_completed, GameState.cage04_zombie_completed)
	marker_electrical.set_locked(not GameState.cage04_zombie_completed, false)
	marker_zombie.marker_activated.connect(_on_marker_activated)
	marker_electrical.marker_activated.connect(_on_marker_activated)
	retry_button.pressed.connect(_on_retry_zombie_pressed)

	_set_environment_for(ActiveEnv.MAIN_CHAMBER)
	_set_main_chamber_active(true)
	_refresh_hud()
	_show_welcome_banner()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _apply_crimson_materials() -> void:
	var floor_mat := ProceduralMaterials.create_floor_surface(Color("#242126"), 0.16, 0.78)
	var wall_mat := ProceduralMaterials.create_concrete_wall(Color("#24002E"), 0.06, 0.84)
	var ceiling_mat := ProceduralMaterials.create_concrete_wall(Color("#080609"), 0.05, 0.88)
	var pillar_mat := ProceduralMaterials.create_brushed_metal(Color("#38203F"), 0.52, 0.48)
	var furniture_mat := ProceduralMaterials.create_brushed_metal(Color("#242126"), 0.42, 0.56)
	var wood_mat := ProceduralMaterials.create_cardboard_material(Color("#3D2B24"), 0.04, 0.82)
	var wet_mat := ProceduralMaterials.create_wet_concrete_material(Color("#1A131E"), 0.12, 0.35)
	var door_mat := ProceduralMaterials.create_brushed_metal(Color("#2A182E"), 0.72, 0.38)
	var door_trim_mat := ProceduralMaterials.create_emissive_trim(Color("#8B0015"), 1.8)

	$Chamber/Floor/FloorMesh.material_override = floor_mat
	$Chamber/Ceiling.material_override = ceiling_mat
	for wall_name in ["NorthWall", "WestWall", "EastWall", "SouthWall_Left", "SouthWall_Right", "SouthWall_Top"]:
		(get_node("Chamber/%s/Mesh" % wall_name) as MeshInstance3D).material_override = wall_mat

	for child in $Chamber/Pillars.get_children():
		if child is MeshInstance3D:
			if child.name.begins_with("Strip_"):
				child.material_override = door_trim_mat
			else:
				child.material_override = pillar_mat

	for child in $Chamber/DamagePatches.get_children():
		if child is MeshInstance3D:
			child.material_override = wet_mat

	for item in $Furniture.get_children():
		var is_wood := item.name.contains("Crate") or item.name.contains("Bench") or item.name.contains("Table")
		for sub in item.get_children():
			if sub is MeshInstance3D:
				sub.material_override = wood_mat if is_wood else furniture_mat

	$Chamber/DoorFrame/Jamb_Left.material_override = pillar_mat
	$Chamber/DoorFrame/Jamb_Right.material_override = pillar_mat
	$Chamber/DoorFrame/Header.material_override = pillar_mat
	$Chamber/DoorFrame/Door_Status_Bar.material_override = door_trim_mat
	$Chamber/AirlockCorridor/Airlock_Left/Mesh.material_override = wall_mat
	$Chamber/AirlockCorridor/Airlock_Right/Mesh.material_override = wall_mat
	$Chamber/AirlockCorridor/Airlock_Back/Mesh.material_override = wall_mat
	$Chamber/AirlockCorridor/Airlock_Ceiling.material_override = ceiling_mat

	$Door/LeftDoor.material_override = door_mat
	$Door/RightDoor.material_override = door_mat
	$Door/LeftDoor/LeftDoor_Strip.material_override = door_trim_mat
	$Door/RightDoor/RightDoor_Strip.material_override = door_trim_mat

	var clue_mat := ProceduralMaterials.create_paper_surface(Color(0.9, 0.85, 0.78))
	clue_mat.emission_enabled = true
	clue_mat.emission = Color(0.55, 0.14, 0.22)
	clue_mat.emission_energy_multiplier = 0.22
	$HiddenClue/Mesh.material_override = clue_mat

	$KeypadUnit/BodyMesh.material_override = door_mat
	$KeypadUnit/ScreenMesh.material_override = door_trim_mat
	$KeypadUnit/KeysMesh.material_override = pillar_mat

	var hm_wood := ProceduralMaterials.create_cardboard_material(Color("#5A3622"), 0.04, 0.80)
	var hm_head := ProceduralMaterials.create_brushed_metal(Color(0.72, 0.74, 0.80), 0.82, 0.30)
	var hm_sleeve := ProceduralMaterials.create_dark_surface(Color("#26222C"), 0.25, 0.72)
	var hm_glove := ProceduralMaterials.create_brushed_metal(Color("#482442"), 0.38, 0.52)
	$Player/FP_Camera/HammerViewmodel/Forearm.material_override = hm_sleeve
	$Player/FP_Camera/HammerViewmodel/HandGrip.material_override = hm_glove
	$Player/FP_Camera/HammerViewmodel/Handle.material_override = hm_wood
	$Player/FP_Camera/HammerViewmodel/Head.material_override = hm_head


func _set_environment_for(env_mode: ActiveEnv) -> void:
	if not world_env or not world_env.environment:
		return
	var env := world_env.environment
	if env_mode == ActiveEnv.ZOMBIE_ARENA:
		env.background_color = Color(0.11, 0.12, 0.17)
		env.ambient_light_color = Color(0.78, 0.76, 0.90)
		env.ambient_light_energy = 0.85
		env.fog_density = 0.0045
	elif env_mode == ActiveEnv.ELECTRICAL_ROOM:
		env.background_color = Color(0.031, 0.024, 0.035)
		env.ambient_light_color = Color(0.48, 0.30, 0.60)
		env.ambient_light_energy = 0.32
		env.fog_density = 0.008
	else:
		env.background_color = Color(0.0313726, 0.0235294, 0.0352941)
		env.ambient_light_color = Color(0.45, 0.28, 0.56)
		env.ambient_light_energy = 0.24
		env.fog_density = 0.016


func _setup_ceiling_lights() -> void:
	_light_mats.clear()
	_light_is_on.clear()
	_light_blend.clear()
	_pair_flipped.clear()

	var housing_mat := ProceduralMaterials.create_brushed_metal(Color("#1A161E"), 0.65, 0.42)
	var fixtures := ceiling_lights_root.get_children()
	for i in range(fixtures.size()):
		var fix := fixtures[i]
		var housing := fix.get_node_or_null("Housing") as MeshInstance3D
		if housing:
			housing.material_override = housing_mat

		var bulb := fix.get_node_or_null("Bulb") as MeshInstance3D
		var mat := StandardMaterial3D.new()
		var starts_on := (i % 2 == 0)
		mat.albedo_color = Color(0.88, 0.78, 1.0) if starts_on else Color(0.08, 0.06, 0.1)
		mat.roughness = 0.25
		mat.emission_enabled = true
		mat.emission = Color(0.86, 0.72, 1.0)
		mat.emission_energy_multiplier = 2.4 if starts_on else 0.0
		if bulb:
			bulb.material_override = mat

		_light_mats.append(mat)
		_light_is_on.append(starts_on)
		_light_blend.append(1.0 if starts_on else 0.0)

	var pair_count := fixtures.size() / 2
	for _k in range(pair_count):
		_pair_flipped.append(false)


func _setup_audio() -> void:
	ambient_audio.stream = ProceduralAudio.create_horror_ambience()
	ambient_audio.play()
	teleport_sound.stream = ProceduralAudio.create_teleport_whoosh()


func _set_main_chamber_active(enabled: bool) -> void:
	var mode := Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED
	for node_name in ["Chamber", "CeilingLights", "Furniture", "Marker_ZombieArena", "Marker_ElectricalRoom", "Door", "MissionPoster", "Chamber_Dust", "Overhead_Main_Spot", "ZoneLight_NW", "ZoneLight_NE", "ZoneLight_South", "HiddenClue", "DestructibleBox", "KeypadUnit", "ExitZone"]:
		var n := get_node_or_null(node_name)
		if n:
			if "visible" in n:
				n.visible = enabled
			n.process_mode = mode


func _process(delta: float) -> void:
	if active_env == ActiveEnv.MAIN_CHAMBER:
		_update_ceiling_lights(delta)
		_update_interaction_prompt()
	elif active_env == ActiveEnv.ELECTRICAL_ROOM:
		_update_electrical_prompt()
	else:
		interact_prompt.visible = false

	_update_damage_vignette(delta)


func _update_ceiling_lights(delta: float) -> void:
	_cycle_time += delta
	var pair_count := _pair_flipped.size()
	for k in range(pair_count):
		var staggered_t := _cycle_time + float(k) * PAIR_STAGGER
		var should_flip := int(floor(staggered_t / PAIR_SWAP_INTERVAL)) % 2 == 1
		_pair_flipped[k] = should_flip

		var idx_a := k * 2
		var idx_b := k * 2 + 1
		_light_is_on[idx_a] = not should_flip
		_light_is_on[idx_b] = should_flip

	for i in range(_light_mats.size()):
		var target := 1.0 if _light_is_on[i] else 0.0
		_light_blend[i] = move_toward(_light_blend[i], target, delta * 3.2)
		var b := _light_blend[i]

		var flicker := 1.0
		if _light_is_on[i] and (i % 3 == 0):
			var wave := sin(_cycle_time * 17.3 + float(i) * 2.1) * cos(_cycle_time * 9.7 + float(i))
			if wave > 0.78:
				flicker = 0.72

		var mat := _light_mats[i]
		mat.albedo_color = Color(0.08, 0.06, 0.1).lerp(Color(0.9, 0.82, 1.0), b)
		mat.emission_energy_multiplier = b * 2.4 * flicker


func _update_damage_vignette(delta: float) -> void:
	var low_hp_floor := 0.35 if GameState.cage04_health <= 35 and GameState.cage04_health > 0 else 0.0
	_damage_flash_alpha = move_toward(_damage_flash_alpha, low_hp_floor, delta * 1.4)
	damage_vignette.visible = _damage_flash_alpha > 0.01
	damage_vignette.modulate.a = _damage_flash_alpha
	low_health_label.visible = (GameState.cage04_health <= 35 and GameState.cage04_health > 0)


func get_ceiling_light_count() -> int:
	return ceiling_lights_root.get_child_count()


func get_on_light_count() -> int:
	var c := 0
	for v in _light_is_on:
		if v:
			c += 1
	return c


func get_off_light_count() -> int:
	var c := 0
	for v in _light_is_on:
		if not v:
			c += 1
	return c


func _update_interaction_prompt() -> void:
	if _is_teleporting or wire_panel_ui.visible or keypad_ui.visible or note_overlay.visible:
		interact_prompt.visible = false
		return

	var col: Object = player.get_raycast_collider()
	if col == hidden_clue:
		interact_prompt.visible = true
		prompt_label.text = "PRESS E TO INSPECT NOTE"
		reticle.modulate = Color(0.95, 0.85, 0.55, 1.0)
		return
	elif col == destructible_box.box_body and not destructible_box.is_destroyed:
		interact_prompt.visible = true
		if GameState.cage04_has_hammer:
			prompt_label.text = "PRESS E TO SMASH BOX (%d/3)" % destructible_box.strikes
			reticle.modulate = Color(0.96, 0.65, 0.25, 1.0)
		else:
			prompt_label.text = "SEALED WOODEN BOX — REQUIRES HAMMER"
			reticle.modulate = Color(0.9, 0.3, 0.35, 1.0)
		return
	elif col == destructible_box.password_paper and destructible_box.is_destroyed:
		interact_prompt.visible = true
		prompt_label.text = "PRESS E TO READ PASSWORD"
		reticle.modulate = Color(0.95, 0.28, 0.38, 1.0)
		return
	elif col == keypad_unit:
		interact_prompt.visible = true
		prompt_label.text = "EXIT DOOR UNLOCKED — STEP INTO AIRLOCK" if GameState.cage04_exit_unlocked else "PRESS E TO USE EXIT KEYPAD"
		reticle.modulate = Color(0.32, 0.96, 0.55, 1.0) if GameState.cage04_exit_unlocked else Color(0.92, 0.22, 0.32, 1.0)
		return

	var active_marker := _get_nearest_marker()
	if active_marker:
		interact_prompt.visible = true
		prompt_label.text = active_marker.get_prompt_text()
		reticle.modulate = Color(0.25, 0.95, 0.5, 1.0) if not active_marker.is_locked else Color(0.9, 0.3, 0.35, 1.0)
	else:
		interact_prompt.visible = false
		reticle.modulate = Color(0.85, 0.72, 0.95, 0.65)


func _get_nearest_marker() -> Area3D:
	var best: Area3D = null
	var best_dist := 1.85
	for m in [marker_zombie, marker_electrical]:
		var d := player.global_position.distance_to(m.global_position)
		if d <= best_dist:
			best_dist = d
			best = m
	return best


func _update_electrical_prompt() -> void:
	if _is_teleporting or wire_panel_ui.visible:
		interact_prompt.visible = false
		return
	var col: Object = player.get_raycast_collider()
	if col == electrical_room.panel_body:
		interact_prompt.visible = true
		prompt_label.text = "POWER RESTORED — CHECK METAL CABINET" if electrical_room.power_restored else "PRESS E TO INTERACT"
		reticle.modulate = Color(0.32, 0.96, 0.55, 1.0)
	elif col == electrical_room.hammer_pickup and electrical_room.power_restored and not electrical_room.hammer_taken:
		interact_prompt.visible = true
		prompt_label.text = "PRESS E TO COLLECT HAMMER"
		reticle.modulate = Color(0.98, 0.85, 0.35, 1.0)
	else:
		interact_prompt.visible = false
		reticle.modulate = Color(0.85, 0.72, 0.95, 0.65)


func _unhandled_input(event: InputEvent) -> void:
	if _is_teleporting or wire_panel_ui.visible or keypad_ui.visible:
		return
	if note_overlay.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
				_close_note_overlay()
				get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("interact"):
			if active_env == ActiveEnv.MAIN_CHAMBER:
				if _handle_main_chamber_interact():
					get_viewport().set_input_as_handled()
					return
				var marker := _get_nearest_marker()
				if marker and marker.trigger_enter():
					get_viewport().set_input_as_handled()
			elif active_env == ActiveEnv.ELECTRICAL_ROOM:
				_handle_electrical_interact()
				get_viewport().set_input_as_handled()


func _handle_main_chamber_interact() -> bool:
	var col: Object = player.get_raycast_collider()
	if col == hidden_clue:
		GameState.cage04_clue_found = true
		GameState.save_progress()
		_open_note_overlay(
			"SCRAPED NOTE",
			"Tucked behind the eastern racks where shadows pool darkest...\nthree blows of steel will splinter the sealed crate."
		)
		return true
	elif col == destructible_box.box_body and not destructible_box.is_destroyed:
		if not GameState.cage04_has_hammer:
			_show_notice("WOODEN BOX LOCKED", "YOU NEED A HAMMER TO SMASH THIS BOX")
			return true
		if _is_smashing:
			return true
		smash_box_with_hammer()
		return true
	elif col == destructible_box.password_paper and destructible_box.is_destroyed:
		GameState.cage04_password_discovered = true
		GameState.save_progress()
		_refresh_hud()
		_open_note_overlay(
			"FOUR-DIGIT PASSWORD DISCOVERED",
			"SCRAPED EXIT KEYPAD CODE:\n\n[  %s  ]" % GameState.cage04_password
		)
		return true
	elif col == keypad_unit:
		if GameState.cage04_exit_unlocked:
			_show_notice("EXIT UNLOCKED", "STEP INTO THE EXIT AIRLOCK")
		else:
			player.set_input_locked(true)
			keypad_ui.target_code = GameState.cage04_password
			keypad_ui.open_keypad()
		return true
	return false


func smash_box_with_hammer() -> void:
	if _is_smashing or not hammer_viewmodel.visible:
		return
	_is_smashing = true
	var rest_pos := Vector3(-0.28, -0.24, -0.44)
	hammer_viewmodel.position = rest_pos

	var tw := create_tween()
	# 1. Windup raise
	tw.tween_property(hammer_viewmodel, "rotation", _hammer_rest_rot + Vector3(deg_to_rad(36.0), deg_to_rad(-10.0), deg_to_rad(-12.0)), 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(hammer_viewmodel, "position", Vector3(-0.24, -0.14, -0.34), 0.11)
	# 2. Fast down-swing to impact point
	tw.tween_property(hammer_viewmodel, "rotation", _hammer_rest_rot + Vector3(deg_to_rad(-54.0), deg_to_rad(6.0), deg_to_rad(10.0)), 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(hammer_viewmodel, "position", Vector3(-0.18, -0.28, -0.62), 0.10)
	# 3. Impact occurs strictly at apex of swing
	tw.tween_callback(func():
		combat_rig.trigger_camera_shake(0.032)
		destructible_box.apply_hammer_strike()
	)
	# 4. Recovery back to ready hold
	tw.tween_property(hammer_viewmodel, "rotation", _hammer_rest_rot, 0.17).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(hammer_viewmodel, "position", rest_pos, 0.17)
	tw.finished.connect(func():
		_is_smashing = false
	)


func swing_hammer_viewmodel() -> void:
	smash_box_with_hammer()


func _on_box_struck(strikes: int) -> void:
	GameState.cage04_box_strikes = strikes
	GameState.save_progress()
	if strikes == 1:
		_show_notice("STRIKE 1 / 3", "THE WOODEN CRATE CRACKS")
	elif strikes == 2:
		_show_notice("STRIKE 2 / 3", "DEEP SPLINTERS — ONE MORE BLOW")


func _on_box_destroyed() -> void:
	GameState.cage04_box_destroyed = true
	GameState.save_progress()
	_show_notice("WOODEN BOX DESTROYED", "INSPECT THE PAPER REVEALED INSIDE")


func _open_note_overlay(title_str: String, body_str: String) -> void:
	note_title.text = title_str
	note_body.text = body_str
	note_overlay.visible = true
	player.set_input_locked(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	note_close_btn.grab_focus()


func _close_note_overlay() -> void:
	note_overlay.visible = false
	if active_env == ActiveEnv.MAIN_CHAMBER and not _is_teleporting:
		player.set_input_locked(false)
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _on_keypad_accepted() -> void:
	GameState.cage04_exit_unlocked = true
	GameState.save_progress()
	_unlock_exit_door(false)
	_refresh_hud()
	_show_notice("ACCESS GRANTED", "THE EXIT DOOR IS NOW OPEN")


func _on_keypad_rejected(_entered_code: String = "") -> void:
	sfx_player.stream = ProceduralAudio.create_spark_error()
	sfx_player.play()
	_show_notice("ACCESS DENIED", "INCORRECT FOUR-DIGIT PASSCODE")


func _on_keypad_closed() -> void:
	if active_env == ActiveEnv.MAIN_CHAMBER and not _is_teleporting:
		player.set_input_locked(false)
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _unlock_exit_door(instant: bool) -> void:
	$Door/LeftDoor/LeftDoorBody/LeftDoorShape.disabled = true
	$Door/RightDoor/RightDoorBody/RightDoorShape.disabled = true
	exit_zone.monitoring = true

	var ok_mat := ProceduralMaterials.create_emissive_trim(Color(0.22, 0.95, 0.45), 2.0)
	$Chamber/DoorFrame/Door_Status_Bar.material_override = ok_mat
	$KeypadUnit/ScreenMesh.material_override = ok_mat
	$KeypadUnit/KeypadGlow.light_color = Color(0.22, 0.95, 0.45)

	if instant:
		$Door/LeftDoor.position.x = -1.75
		$Door/RightDoor.position.x = 1.75
	else:
		sfx_player.stream = ProceduralAudio.create_power_restore()
		sfx_player.play()
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property($Door/LeftDoor, "position:x", -1.75, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property($Door/RightDoor, "position:x", 1.75, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _on_exit_zone_entered(body: Node) -> void:
	if body != player or not GameState.cage04_exit_unlocked:
		return
	if completion_overlay.visible:
		return
	player.set_input_locked(true)
	exit_zone.set_deferred("monitoring", false)
	completion_overlay.show_completion(4, GameState.CAGE04_SCENE, "", "THE CRIMSON NIGHTMARE ESCAPED")


func _handle_electrical_interact() -> void:
	var col: Object = player.get_raycast_collider()
	if col == electrical_room.panel_body:
		if not electrical_room.power_restored:
			player.set_input_locked(true)
			wire_panel_ui.open_panel()
	elif col == electrical_room.hammer_pickup:
		if electrical_room.power_restored and not electrical_room.hammer_taken:
			var cam := player.camera as Camera3D
			var hand_world: Vector3 = cam.global_position + (-cam.global_transform.basis.z * 0.42) + (-cam.global_transform.basis.x * 0.25) + (-cam.global_transform.basis.y * 0.18)
			if electrical_room.collect_hammer(hand_world):
				player.set_input_locked(true)


func _on_electrical_hammer_collected() -> void:
	GameState.cage04_has_hammer = true
	GameState.cage04_hammer_equipped = true
	GameState.save_progress()
	hammer_viewmodel.visible = true
	hammer_viewmodel.position = Vector3(-0.28, -0.45, -0.28)
	var eq_tw := create_tween()
	eq_tw.tween_property(hammer_viewmodel, "position", Vector3(-0.28, -0.24, -0.44), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_refresh_hud()
	_show_notice("HAMMER ACQUIRED", "USE THE HAMMER TO SMASH THE CONCEALED WOODEN BOX")
	get_tree().create_timer(0.95).timeout.connect(func():
		return_from_electrical_room()
	)


func _on_wire_power_restored() -> void:
	GameState.cage04_electrical_completed = true
	GameState.save_progress()
	electrical_room.restore_power()
	_refresh_hud()
	_show_notice("POWER RESTORED", "COLLECT THE HAMMER FROM THE UNLOCKED CABINET")


func _on_wire_panel_closed() -> void:
	if active_env == ActiveEnv.ELECTRICAL_ROOM and not _is_teleporting:
		player.set_input_locked(false)
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _on_marker_activated(marker_id: String) -> void:
	if _is_teleporting:
		return
	if marker_id == "zombie_arena" and not GameState.cage04_zombie_completed:
		enter_zombie_arena()
	elif marker_id == "zombie_arena" and GameState.cage04_zombie_completed:
		_show_notice("ZOMBIE ARENA CLEARED", "PROCEED TO THE SECOND GREEN MARKER")
	elif marker_id == "electrical_room":
		if not GameState.cage04_zombie_completed:
			_show_notice("CHALLENGE LOCKED", "COMPLETE THE ZOMBIE ARENA FIRST")
			return
		if not GameState.cage04_has_hammer:
			enter_electrical_room()
		else:
			_show_notice("HAMMER ALREADY ACQUIRED", "FIND THE CONCEALED WOODEN BOX IN CAGE 4")


func enter_electrical_room() -> void:
	if _is_teleporting or not GameState.cage04_zombie_completed:
		return
	_is_teleporting = true
	player.set_input_locked(true)
	GameState.save_cage4_return_transform(player.global_position, player.rotation.y)

	_play_teleport_flash(func():
		active_env = ActiveEnv.ELECTRICAL_ROOM
		_set_environment_for(ActiveEnv.ELECTRICAL_ROOM)
		_set_main_chamber_active(false)
		ambient_audio.stop()
		electrical_room.set_active(true)
		var spawn_tf: Transform3D = electrical_room.get_spawn_transform()
		player.global_position = spawn_tf.origin
		player.rotation = Vector3.ZERO
		player.combat_override_asd = false
		controls_hint.text = "WASD Move · Mouse Look · F Flashlight · E Interact with Panel/Hammer"
		_refresh_hud()
		_is_teleporting = false
		player.set_input_locked(false)
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	)


func return_from_electrical_room() -> void:
	if _is_teleporting:
		return
	_is_teleporting = true
	player.set_input_locked(true)
	_play_teleport_flash(func():
		electrical_room.set_active(false)
		active_env = ActiveEnv.MAIN_CHAMBER
		_set_environment_for(ActiveEnv.MAIN_CHAMBER)
		_set_main_chamber_active(true)
		ambient_audio.play()
		player.global_position = GameState.cage04_return_position
		player.rotation = Vector3(0.0, GameState.cage04_return_rotation_y, 0.0)
		player.combat_override_asd = false
		hammer_viewmodel.visible = GameState.cage04_has_hammer
		controls_hint.text = "WASD Move · Mouse Look · F Flashlight · E Interact · Esc Cursor"
		_refresh_hud()
		_is_teleporting = false
		player.set_input_locked(false)
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	)


func enter_zombie_arena() -> void:
	if _is_teleporting:
		return
	_is_teleporting = true
	player.set_input_locked(true)
	GameState.save_cage4_return_transform(player.global_position, player.rotation.y)

	_play_teleport_flash(func():
		active_env = ActiveEnv.ZOMBIE_ARENA
		_set_environment_for(ActiveEnv.ZOMBIE_ARENA)
		_set_main_chamber_active(false)
		ambient_audio.stop()
		zombie_arena.activate_arena(player)
		player.combat_override_asd = true
		combat_rig.set_combat_enabled(true)
		zombies_label.visible = true
		controls_hint.text = "W / Arrows Move · A Punch (20) · S Kick (30) · D Double Punch (20x2) · Space Dodge · Shift Block · F Flashlight"
		_refresh_hud()
		_is_teleporting = false
		player.set_input_locked(false)
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	)


func _on_combat_attack_landed(_target: Node, _dmg: int, _attack_type: String) -> void:
	_refresh_hud()


func _on_player_damaged_in_arena(dmg: int, is_heavy: bool) -> void:
	if combat_rig.is_dodging:
		return
	var actual_dmg := dmg
	if combat_rig.is_blocking:
		actual_dmg = maxi(1, int(round(float(dmg) * 0.3)))

	GameState.cage04_health = maxi(0, GameState.cage04_health - actual_dmg)
	_damage_flash_alpha = 0.72 if is_heavy else 0.48
	combat_rig.trigger_camera_shake(0.055 if is_heavy else 0.03)
	_refresh_hud()

	if GameState.cage04_health <= 0:
		_on_zombie_challenge_failed()


func _on_zombie_challenge_failed() -> void:
	player.set_input_locked(true)
	combat_rig.set_combat_enabled(false)
	fail_overlay.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	retry_button.grab_focus()


func _on_retry_zombie_pressed() -> void:
	fail_overlay.visible = false
	GameState.cage04_health = GameState.cage04_max_health
	_damage_flash_alpha = 0.0
	zombie_arena.reset_arena()
	combat_rig.set_combat_enabled(true)
	player.set_input_locked(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_refresh_hud()


func _on_zombie_challenge_completed() -> void:
	GameState.cage04_zombie_completed = true
	GameState.save_progress()
	combat_rig.set_combat_enabled(false)
	player.set_input_locked(true)
	_refresh_hud()
	_show_notice("ZOMBIE CHALLENGE COMPLETED", "NEW CHALLENGE UNLOCKED: RESTORE THE ELECTRICAL CONNECTION")

	get_tree().create_timer(1.4).timeout.connect(func():
		_return_from_zombie_arena()
	)


func _return_from_zombie_arena() -> void:
	_is_teleporting = true
	_play_teleport_flash(func():
		zombie_arena.deactivate_arena()
		active_env = ActiveEnv.MAIN_CHAMBER
		_set_environment_for(ActiveEnv.MAIN_CHAMBER)
		_set_main_chamber_active(true)
		ambient_audio.play()
		player.global_position = GameState.cage04_return_position
		player.rotation = Vector3(0.0, GameState.cage04_return_rotation_y, 0.0)
		player.combat_override_asd = false
		marker_zombie.set_locked(true, true)
		marker_electrical.set_locked(false, false)
		zombies_label.visible = false
		controls_hint.text = "WASD Move · Mouse Look · F Flashlight · E Interact · Esc Cursor"
		_refresh_hud()
		_is_teleporting = false
		player.set_input_locked(false)
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	)


func _play_teleport_flash(mid_callback: Callable) -> void:
	teleport_sound.play()
	teleport_veil.visible = true
	teleport_veil.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(teleport_veil, "modulate:a", 0.95, 0.28)
	tw.tween_callback(mid_callback)
	tw.tween_property(teleport_veil, "modulate:a", 0.0, 0.32)
	tw.finished.connect(func():
		teleport_veil.visible = false
	)


func _show_notice(title_text: String, sub_text: String) -> void:
	if welcome_banner.visible:
		welcome_banner.visible = false
	notice_title.text = title_text
	notice_sub.text = sub_text
	status_notice.visible = true
	status_notice.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(status_notice, "modulate:a", 0.0, 0.6)
	tw.finished.connect(func(): status_notice.visible = false)


func _on_flashlight_toggled(is_active: bool) -> void:
	if flashlight_label:
		flashlight_label.text = "FLASHLIGHT: ON [F]" if is_active else "FLASHLIGHT: IN BAG [F]"


func _refresh_hud() -> void:
	hp_label.text = "PLAYER HP: %d/%d" % [GameState.cage04_health, GameState.cage04_max_health]
	hp_bar.value = float(GameState.cage04_health)
	zombies_label.text = "ZOMBIES REMAINING: %d/3" % zombie_arena.get_remaining_count()
	hammer_label.text = "HAMMER: EQUIPPED" if GameState.cage04_has_hammer else "HAMMER: EMPTY"

	if active_env == ActiveEnv.ZOMBIE_ARENA:
		status_label.text = "OBJECTIVE: DEFEAT ALL THREE ZOMBIES"
	elif GameState.cage04_password_discovered:
		status_label.text = "OBJECTIVE: UNLOCK THE EXIT KEYPAD"
	elif GameState.cage04_electrical_completed:
		status_label.text = "OBJECTIVE: FIND THE WOODEN BOX & PASSWORD"
	elif GameState.cage04_zombie_completed:
		status_label.text = "OBJECTIVE: ENTER SECOND GREEN MARKER"
	else:
		status_label.text = "OBJECTIVE: ENTER FIRST GREEN MARKER"


func _show_welcome_banner() -> void:
	welcome_banner.visible = true
	welcome_banner.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.8)
	tw.tween_property(welcome_banner, "modulate:a", 0.0, 0.8)
	tw.finished.connect(func(): welcome_banner.visible = false)
