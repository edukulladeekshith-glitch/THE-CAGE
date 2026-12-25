extends Node3D

const ProceduralMaterials = preload("res://Scripts/ProceduralMaterials.gd")
const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")
const ArrowScript = preload("res://Game/Cage05/ArrowProjectile.gd")

enum SequenceState {
	CHAMBER_EXPLORE,
	SPEAR_EQUIPPED,
	TELEPORTING_TO_FOREST,
	FOREST_SHOP,
	FOREST_COMBAT,
	DRAGON_DEFEATED,
	RETURN_TELEPORT,
	BASE_ARRIVAL,
	DOOR_OPEN,
	OBSERVATORY_PASSAGE,
	PLAYER_EXIT,
	CAGE_COMPLETED,
}

const ARROW_MIN_SPEED: float = 26.0
const ARROW_MAX_SPEED: float = 56.0
const ARROW_MIN_DAMAGE: int = 45
const ARROW_MAX_DAMAGE: int = 90
const DRAW_TIME_SEC: float = 0.65

var current_state: SequenceState = SequenceState.CHAMBER_EXPLORE
var cage_completed: bool = false

var _player_hp: int = 100
var _dragon_active: bool = false
var _dragon_fly_phase: String = "FLYING"

# Bow & Arrow state
var _has_bow: bool = false
var _arrow_nocked: bool = false
var _is_aiming: bool = false
var _mobile_aim_toggled: bool = false
var _is_drawing: bool = false
var _draw_amount: float = 0.0
var _prepare_cooldown: float = 0.0
var _prev_mobile_draw_held: bool = false
var _prev_ctrl_rt_held: bool = false
var _ctrl_move_active: bool = false
var _active_arrows: Array[Node] = []

# Audio
var _bow_draw_audio: AudioStreamPlayer
var _bow_release_audio: AudioStreamPlayer
var _bow_nock_audio: AudioStreamPlayer
var _teleport_audio: AudioStreamPlayer
var _hurt_audio: AudioStreamPlayer

# Node references
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var dir_light: DirectionalLight3D = $Directional_Light
@onready var ambient_fill: OmniLight3D = $Ambient_Fill
@onready var target_spotlight: SpotLight3D = $Gate_Spotlight
@onready var chamber_root: Node3D = $Chamber
@onready var forest_region: Node3D = $ForestRegion
@onready var player: CharacterBody3D = $Player
@onready var spear_pickup: Node = $Spear_Pickup
@onready var teleport_target: Node = $Chamber/TeleportTarget
@onready var gate_mechanism: Node = $Chamber/Mechanism/GateMechanism
@onready var passage_discovery_zone: Area3D = $Chamber/PassageDiscoveryZone
@onready var alcove_back: StaticBody3D = $Chamber/ExitAlcove/AlcoveBack
@onready var exit_zone: Area3D = $Chamber/ExitZone
@onready var dragon: Node = $Dragon
@onready var completion_overlay: Control = $UI/CompletionOverlay
@onready var shop_dashboard: Control = $UI/BowShopDashboard
@onready var teleport_flash: ColorRect = $UI/TeleportFlash

@onready var ambient_audio: AudioStreamPlayer = $Ambient_Audio
@onready var complete_sound: AudioStreamPlayer = $Completion_Sound

@onready var status_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/Status_Label
@onready var hp_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/StatsRow/HP_Label
@onready var hp_bar: ProgressBar = $UI/HUD/HeaderPanel/HeaderVBox/StatsRow/HP_Bar
@onready var spear_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/StatsRow/Spear_Label
@onready var gate_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/StatsRow/Gate_Label
@onready var boss_hp_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/StatsRow/Boss_HP_Label
@onready var boss_hp_bar: ProgressBar = $UI/HUD/HeaderPanel/HeaderVBox/StatsRow/Boss_HP_Bar
@onready var phase_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/StatsRow/Phase_Label
@onready var flashlight_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/StatsRow/Flashlight_Label
@onready var interact_prompt: Control = $UI/HUD/Interact_Prompt
@onready var prompt_label: Label = $UI/HUD/Interact_Prompt/Prompt_Label
@onready var reticle: Control = $UI/HUD/Reticle
@onready var controls_hint: Label = $UI/HUD/Controls_Hint
@onready var welcome_banner: Control = $UI/HUD/WelcomeBanner
@onready var notice_panel: Control = $UI/HUD/NoticePanel
@onready var notice_title: Label = $UI/HUD/NoticePanel/VBox/Title
@onready var notice_sub: Label = $UI/HUD/NoticePanel/VBox/Sub
@onready var objective_panel: Control = $UI/HUD/Objective_Panel
@onready var objective_label: Label = $UI/HUD/Objective_Panel/Objective_Label
@onready var draw_bar_panel: Control = $UI/HUD/DrawMeterPanel
@onready var draw_bar: ProgressBar = $UI/HUD/DrawMeterPanel/DrawBar
@onready var ammo_hud_label: Label = $UI/HUD/DrawMeterPanel/AmmoCountLabel

var _chamber_env_backup: Environment
var _forest_env: Environment
var _notice_tween: Tween
var _observatory_passage: Node3D = null
var _passage_revealed: bool = false


func _ready() -> void:
	GameState.ensure_input_actions()
	GameState.is_transitioning = false
	GameState.current_cage = 5
	var vp := get_viewport()
	if vp:
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 512
		vp.scaling_3d_scale = 0.72
	if dir_light:
		# Enclosed chamber uses Gate_Spotlight for shadows; ForestVisuals enables directional shadows outdoors
		dir_light.shadow_enabled = false
		dir_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		dir_light.directional_shadow_max_distance = 28.0

	if world_env and world_env.environment:
		_chamber_env_backup = world_env.environment
	_forest_env = _create_forest_environment()

	_apply_chamber_materials()
	_setup_audio()
	_connect_signals()

	if dragon:
		dragon.visible = false
		dragon.process_mode = Node.PROCESS_MODE_DISABLED
	if forest_region and forest_region.has_method("set_active_region"):
		forest_region.set_active_region(false)
	if completion_overlay:
		completion_overlay.visible = false
	if exit_zone:
		exit_zone.monitoring = false
	if passage_discovery_zone:
		passage_discovery_zone.monitoring = false
	_build_observatory_passage()
	if gate_mechanism and gate_mechanism.has_method("set_closed_locked"):
		gate_mechanism.set_closed_locked()

	_configure_player_for_chamber()
	_restore_saved_stage_if_any()
	_refresh_mobile_controls()
	_update_objective_ui()
	_refresh_hud()

	if ambient_audio:
		ambient_audio.play()
	_show_welcome_banner()


func _connect_signals() -> void:
	if spear_pickup:
		spear_pickup.picked_up.connect(_on_spear_picked_up)
	if teleport_target:
		teleport_target.activated_by_spear.connect(_on_teleport_target_hit)
	if forest_region and forest_region.has_signal("shop_interacted"):
		forest_region.shop_interacted.connect(_on_shop_booth_entered)
	if shop_dashboard:
		shop_dashboard.package_purchased.connect(_on_bow_package_purchased)
		shop_dashboard.dashboard_closed.connect(_on_shop_dashboard_closed)
	if dragon:
		dragon.died.connect(_on_dragon_died)
		dragon.hp_changed.connect(_on_dragon_hp_changed)
		dragon.cycle_phase_changed.connect(_on_dragon_cycle_changed)
		dragon.player_hit.connect(_on_player_damaged)
	if gate_mechanism and gate_mechanism.has_signal("door_opened"):
		gate_mechanism.door_opened.connect(_on_exit_door_opened)
	if passage_discovery_zone:
		passage_discovery_zone.body_entered.connect(_on_passage_discovery_entered)
	if exit_zone:
		exit_zone.body_entered.connect(_on_exit_zone_body_entered)
	if player:
		player.flashlight_toggled.connect(_on_flashlight_toggled)
		if player.has_signal("spear_thrown"):
			player.spear_thrown.connect(_on_player_spear_thrown)
	if not GameState.mobile_action_triggered.is_connected(_on_mobile_action_triggered):
		GameState.mobile_action_triggered.connect(_on_mobile_action_triggered)


func _configure_player_for_chamber() -> void:
	if not player:
		return
	player.global_position = Vector3(0.0, 0.0, 5.0)
	player.rotation = Vector3.ZERO
	player.combat_override_asd = false
	player.set_input_locked(false)
	player.allow_flashlight = true
	player.set_flashlight_active(false, true)
	_apply_cage05_flashlight_tuning()
	_on_flashlight_toggled(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if (GameState.is_mobile_controls_active() or (shop_dashboard and shop_dashboard.visible)) else Input.MOUSE_MODE_CAPTURED)


func _restore_saved_stage_if_any() -> void:
	if GameState.cage05_completed:
		GameState.reset_cage5_for_replay(false)
		if spear_pickup and spear_pickup.has_method("_set_available"):
			spear_pickup._set_available(true)
		return
	if GameState.cage05_dragon_defeated and not GameState.cage05_completed:
		_enter_base_and_open_door_immediate()
		return
	if GameState.cage05_bow_purchased:
		_teleport_into_forest_immediate(true)
		return
	if GameState.cage05_spear_obtained:
		current_state = SequenceState.SPEAR_EQUIPPED
		if player and player.has_method("equip_spear") and spear_pickup:
			player.equip_spear(spear_pickup.spear_scene)


func _apply_chamber_materials() -> void:
	var floor_mat = ProceduralMaterials.create_floor_surface(Color("#2B2028"), 0.12, 0.80)
	var wall_mat = ProceduralMaterials.create_concrete_wall(Color("#271A24"), 0.04, 0.86)
	var pillar_mat = ProceduralMaterials.create_brushed_metal(Color("#2A1E28"), 0.58, 0.48)
	var rubble_mat = ProceduralMaterials.create_concrete_wall(Color("#1E141A"), 0.06, 0.84)

	$Chamber/Floor/FloorMesh.material_override = floor_mat
	$Chamber/Ceiling.material_override = wall_mat
	for wname in ["NorthWall", "WestWall", "EastWall", "SouthWall_Left", "SouthWall_Right", "ExitAlcove/AlcoveFloor/Mesh", "ExitAlcove/AlcoveBack/Mesh", "ExitAlcove/AlcoveLeft/Mesh", "ExitAlcove/AlcoveRight/Mesh", "ExitAlcove/AlcoveCeiling"]:
		var wn := get_node_or_null("Chamber/%s" % wname) as MeshInstance3D
		if not wn:
			wn = get_node_or_null("Chamber/%s/Mesh" % wname) as MeshInstance3D
		if wn:
			wn.material_override = wall_mat
	for pillar in $Chamber/Pillars.get_children():
		if pillar is MeshInstance3D:
			pillar.material_override = pillar_mat
	for rubble in $Chamber/Rubble.get_children():
		if rubble is MeshInstance3D:
			rubble.material_override = rubble_mat
	$Chamber/Gate_Frame/Left_Post.material_override = pillar_mat
	$Chamber/Gate_Frame/Right_Post.material_override = pillar_mat
	$Chamber/Gate_Frame/Top_Beam.material_override = pillar_mat


func _create_forest_environment() -> Environment:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.28, 0.52, 0.72)
	sky_mat.sky_horizon_color = Color(0.62, 0.74, 0.58)
	sky_mat.ground_bottom_color = Color(0.10, 0.16, 0.08)
	sky_mat.ground_horizon_color = Color(0.32, 0.42, 0.24)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color(0.56, 0.68, 0.52)
	env.fog_density = 0.0085
	return env


func _setup_audio() -> void:
	if ambient_audio:
		ambient_audio.stream = ProceduralAudio.create_horror_ambience()
	if complete_sound:
		complete_sound.stream = ProceduralAudio.create_completion_chord()

	_bow_draw_audio = AudioStreamPlayer.new()
	_bow_draw_audio.stream = ProceduralAudio.create_wire_snap()
	_bow_draw_audio.pitch_scale = 0.52
	_bow_draw_audio.volume_db = -10.0
	add_child(_bow_draw_audio)

	_bow_release_audio = AudioStreamPlayer.new()
	_bow_release_audio.stream = ProceduralAudio.create_dodge_whoosh()
	_bow_release_audio.pitch_scale = 1.45
	_bow_release_audio.volume_db = -4.0
	add_child(_bow_release_audio)

	_bow_nock_audio = AudioStreamPlayer.new()
	_bow_nock_audio.stream = ProceduralAudio.create_item_pickup()
	_bow_nock_audio.pitch_scale = 1.28
	_bow_nock_audio.volume_db = -8.0
	add_child(_bow_nock_audio)

	_teleport_audio = AudioStreamPlayer.new()
	_teleport_audio.stream = ProceduralAudio.create_power_restore()
	_teleport_audio.pitch_scale = 1.15
	_teleport_audio.volume_db = -2.0
	add_child(_teleport_audio)

	_hurt_audio = AudioStreamPlayer.new()
	_hurt_audio.stream = ProceduralAudio.create_melee_hit(true)
	_hurt_audio.volume_db = -4.0
	add_child(_hurt_audio)


func _show_welcome_banner() -> void:
	if not welcome_banner:
		return
	if current_state != SequenceState.CHAMBER_EXPLORE:
		welcome_banner.visible = false
		return
	welcome_banner.visible = true
	welcome_banner.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.8)
	tw.tween_property(welcome_banner, "modulate:a", 0.0, 0.7)
	tw.finished.connect(func():
		if is_instance_valid(welcome_banner):
			welcome_banner.visible = false
	)


func _show_notice(t_text: String, s_text: String, duration: float = 3.2) -> void:
	if welcome_banner:
		welcome_banner.visible = false
	if not notice_panel:
		return
	if _notice_tween and _notice_tween.is_valid():
		_notice_tween.kill()
	notice_title.text = t_text
	notice_sub.text = s_text
	notice_panel.visible = true
	notice_panel.modulate.a = 1.0
	_notice_tween = create_tween()
	_notice_tween.tween_interval(duration)
	_notice_tween.tween_property(notice_panel, "modulate:a", 0.0, 0.5)
	_notice_tween.finished.connect(func():
		if is_instance_valid(notice_panel):
			notice_panel.visible = false
	)


func _process(delta: float) -> void:
	if cage_completed:
		return

	if _prepare_cooldown > 0.0:
		_prepare_cooldown = maxf(0.0, _prepare_cooldown - delta)

	_poll_controller_and_mobile_bow(delta)
	_update_bow_mechanics(delta)
	_update_interact_prompt()


func _poll_controller_and_mobile_bow(delta: float) -> void:
	# Game Controller Left/Right sticks & LT/RT
	var connected_pads := Input.get_connected_joypads()
	if not connected_pads.is_empty() and player and not player.input_locked and not (shop_dashboard and shop_dashboard.visible):
		var joy_id: int = connected_pads[0]
		var lx := Input.get_joy_axis(joy_id, JOY_AXIS_LEFT_X)
		var ly := Input.get_joy_axis(joy_id, JOY_AXIS_LEFT_Y)
		var lvec := Vector2(lx, ly)
		if lvec.length() > 0.18:
			_ctrl_move_active = true
			GameState.set_virtual_move(lvec.limit_length(1.0))
		elif _ctrl_move_active:
			_ctrl_move_active = false
			GameState.set_virtual_move(Vector2.ZERO)

		var rx := Input.get_joy_axis(joy_id, JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(joy_id, JOY_AXIS_RIGHT_Y)
		if absf(rx) > 0.16:
			player.rotate_y(-rx * 2.4 * delta)
		if absf(ry) > 0.16:
			player.camera_pitch = clampf(player.camera_pitch - ry * 1.9 * delta, deg_to_rad(-65.0), deg_to_rad(65.0))
			if player.has_method("_sync_camera_pitch"):
				player._sync_camera_pitch()

		if current_state == SequenceState.FOREST_COMBAT and _has_bow:
			var lt := Input.get_joy_axis(joy_id, JOY_AXIS_TRIGGER_LEFT)
			if lt > 0.35:
				_set_aiming(true)
			elif not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not _mobile_aim_toggled:
				_set_aiming(false)

			var rt_held := Input.get_joy_axis(joy_id, JOY_AXIS_TRIGGER_RIGHT) > 0.35
			if rt_held and not _prev_ctrl_rt_held:
				_begin_bow_draw()
			elif not rt_held and _prev_ctrl_rt_held:
				_release_bow_draw()
			_prev_ctrl_rt_held = rt_held

	# Mobile HOLD draw/release tracking
	if current_state == SequenceState.FOREST_COMBAT and _has_bow:
		var m_held := GameState.is_mobile_action_held("bow_draw")
		if m_held and not _prev_mobile_draw_held:
			_set_aiming(true)
			_begin_bow_draw()
		elif not m_held and _prev_mobile_draw_held:
			_release_bow_draw()
			if not _mobile_aim_toggled:
				_set_aiming(false)
		_prev_mobile_draw_held = m_held


func _update_bow_mechanics(delta: float) -> void:
	if current_state != SequenceState.FOREST_COMBAT or not _has_bow:
		return

	if _is_drawing and _arrow_nocked and GameState.cage05_arrows_remaining > 0:
		_draw_amount = clampf(_draw_amount + delta / DRAW_TIME_SEC, 0.0, 1.0)
	elif not _is_drawing:
		_draw_amount = move_toward(_draw_amount, 0.0, delta * 6.0)

	if draw_bar:
		draw_bar.value = _draw_amount * 100.0
	if reticle:
		var s := lerpf(1.0, 0.65, _draw_amount) if _is_aiming else 1.0
		reticle.scale = Vector2(s, s)
		reticle.modulate = Color(1.0, 0.35, 0.25) if _draw_amount >= 0.85 else (Color(0.55, 1.0, 0.65) if _is_aiming else Color.WHITE)

	if player and player.has_method("get_protagonist_rig"):
		var rig: Node3D = player.call("get_protagonist_rig") as Node3D
		if rig and rig.has_method("set_bow_state"):
			rig.set_bow_state(true, _is_aiming, _draw_amount, _arrow_nocked)


func _update_interact_prompt() -> void:
	if not interact_prompt or not prompt_label or not player:
		return
	if shop_dashboard and shop_dashboard.visible:
		interact_prompt.visible = false
		return

	var text_out := ""
	if current_state == SequenceState.CHAMBER_EXPLORE and spear_pickup:
		if spear_pickup.get("_player_near") and spear_pickup.get("_is_available"):
			text_out = "PRESS E TO PICK UP SPEAR"
	elif current_state == SequenceState.FOREST_SHOP and forest_region and forest_region.has_method("is_player_near_shop") and forest_region.is_player_near_shop():
		text_out = "PRESS E TO OPEN WEAPON SHOP"
	elif current_state == SequenceState.FOREST_COMBAT:
		if _find_nearest_retrievable_arrow() != null:
			text_out = "PRESS E TO RETRIEVE ARROW"
		elif not _arrow_nocked and GameState.cage05_arrows_remaining > 0 and _prepare_cooldown <= 0.0:
			text_out = "PRESS R TO PREPARE NEXT ARROW"

	interact_prompt.visible = not text_out.is_empty()
	if not text_out.is_empty():
		prompt_label.text = text_out


func _unhandled_input(event: InputEvent) -> void:
	if cage_completed:
		return

	if shop_dashboard and shop_dashboard.visible:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			shop_dashboard.close_dashboard()
			get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("interact"):
			if _try_interact():
				get_viewport().set_input_as_handled()
				return
		elif event.is_action_pressed("throw_spear") or event.keycode == KEY_Q:
			if current_state == SequenceState.SPEAR_EQUIPPED and player and player.has_method("throw_spear"):
				player.throw_spear()
				get_viewport().set_input_as_handled()
				return
		elif event.keycode == KEY_R:
			if current_state == SequenceState.FOREST_COMBAT and _has_bow:
				_prepare_next_arrow()
				get_viewport().set_input_as_handled()
				return

	# Game Controller buttons (X = prepare, B = cancel aim)
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_X and current_state == SequenceState.FOREST_COMBAT and _has_bow:
			_prepare_next_arrow()
			get_viewport().set_input_as_handled()
			return
		elif event.button_index == JOY_BUTTON_B and current_state == SequenceState.FOREST_COMBAT and _has_bow:
			_is_drawing = false
			_draw_amount = 0.0
			_set_aiming(false)
			get_viewport().set_input_as_handled()
			return

	# PC Mouse aiming & shooting
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if current_state == SequenceState.SPEAR_EQUIPPED and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			if player and player.has_method("throw_spear"):
				player.throw_spear()
				get_viewport().set_input_as_handled()
				return

		if current_state == SequenceState.FOREST_COMBAT and _has_bow:
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				_set_aiming(mb.pressed)
				get_viewport().set_input_as_handled()
				return
			elif mb.button_index == MOUSE_BUTTON_LEFT and not GameState.is_mobile_controls_active() and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
				if mb.pressed:
					_begin_bow_draw()
				else:
					_release_bow_draw()
				get_viewport().set_input_as_handled()
				return


func _on_mobile_action_triggered(action_name: String) -> void:
	if cage_completed:
		return
	if action_name == "interact":
		_try_interact()
	elif action_name == "throw_spear":
		if current_state == SequenceState.SPEAR_EQUIPPED and player and player.has_method("throw_spear"):
			player.throw_spear()
	elif action_name == "bow_prepare":
		if current_state == SequenceState.FOREST_COMBAT and _has_bow:
			_prepare_next_arrow()
	elif action_name == "bow_aim":
		if current_state == SequenceState.FOREST_COMBAT and _has_bow:
			_mobile_aim_toggled = not _mobile_aim_toggled
			_set_aiming(_mobile_aim_toggled)
	elif action_name == "open_shop":
		if current_state == SequenceState.FOREST_SHOP and shop_dashboard:
			shop_dashboard.open_dashboard()


func _try_interact() -> bool:
	if (current_state == SequenceState.CHAMBER_EXPLORE or (current_state == SequenceState.SPEAR_EQUIPPED and player and not bool(player.get("_has_spear")))) and spear_pickup:
		if spear_pickup.has_method("try_pickup") and spear_pickup.try_pickup(player):
			current_state = SequenceState.SPEAR_EQUIPPED
			_update_objective_ui()
			_refresh_hud()
			_refresh_mobile_controls()
			return true
	elif current_state == SequenceState.FOREST_SHOP and forest_region:
		if forest_region.has_method("is_player_near_shop") and forest_region.is_player_near_shop() and shop_dashboard:
			shop_dashboard.open_dashboard()
			return true
	elif current_state == SequenceState.FOREST_COMBAT:
		var fallen := _find_nearest_retrievable_arrow()
		if fallen and fallen.has_method("collect_arrow"):
			fallen.collect_arrow()
			GameState.retrieve_cage05_arrow()
			if not _arrow_nocked:
				_arrow_nocked = true
			_refresh_hud()
			_show_notice("ARROW RETRIEVED", "ARROWS REMAINING: %d" % GameState.cage05_arrows_remaining, 1.8)
			return true
	return false


func _find_nearest_retrievable_arrow() -> Node:
	if not player:
		return null
	var best: Node = null
	var best_d := 2.4
	for arr in _active_arrows:
		if arr and is_instance_valid(arr) and arr.has_method("is_retrievable") and arr.is_retrievable():
			var d := player.global_position.distance_to(arr.global_position)
			if d < best_d:
				best_d = d
				best = arr
	return best


# --- Stage Transitions ---

func _on_spear_picked_up(_player_node: Node) -> void:
	if current_state != SequenceState.CHAMBER_EXPLORE:
		return
	current_state = SequenceState.SPEAR_EQUIPPED
	GameState.cage05_spear_obtained = true
	GameState.save_progress()
	_refresh_mobile_controls()
	_update_objective_ui()
	_refresh_hud()
	_show_notice("SPEAR ACQUIRED", "THROW AT THE GLOWING NORTH TARGET PLATE [Q / LMB]")


func _on_player_spear_thrown(spear_node: Node) -> void:
	_refresh_hud()
	if spear_node and spear_node.has_signal("hit_target"):
		spear_node.hit_target.connect(func(_target: Node, _pos: Vector3, is_mech: bool):
			if not is_mech and current_state == SequenceState.SPEAR_EQUIPPED:
				if spear_pickup and spear_pickup.has_method("respawn"):
					spear_pickup.respawn()
				_show_notice("TARGET MISSED", "RETRIEVE THE SPEAR AND STRIKE THE TARGET PLATE", 2.4)
				# Allow re-equipping cleanly once spear respawns
				current_state = SequenceState.CHAMBER_EXPLORE
				_update_objective_ui()
				_refresh_hud()
				_refresh_mobile_controls()
		)
	else:
		if spear_pickup and spear_pickup.has_method("respawn"):
			spear_pickup.respawn()
		current_state = SequenceState.CHAMBER_EXPLORE
		_update_objective_ui()
		_refresh_hud()


func _on_teleport_target_hit(_impact_pos: Vector3) -> void:
	if current_state != SequenceState.SPEAR_EQUIPPED and current_state != SequenceState.CHAMBER_EXPLORE:
		return
	current_state = SequenceState.TELEPORTING_TO_FOREST
	if _teleport_audio and is_inside_tree():
		_teleport_audio.play()
	if player:
		player.set_input_locked(true)
	_show_notice("PORTAL ACTIVATED", "ENTERING THE FOREST REALM...", 1.5)

	if teleport_flash:
		teleport_flash.visible = true
		teleport_flash.color = Color(0.18, 0.85, 0.62, 0.0)
		var tw := create_tween()
		tw.tween_property(teleport_flash, "color:a", 0.92, 0.55)
		tw.tween_callback(_teleport_into_forest_immediate.bind(false))
		tw.tween_property(teleport_flash, "color:a", 0.0, 0.65)
		tw.tween_callback(func():
			if is_instance_valid(teleport_flash):
				teleport_flash.visible = false
		)
	else:
		_teleport_into_forest_immediate(false)


func _teleport_into_forest_immediate(skip_shop_if_bought: bool = false) -> void:
	if chamber_root:
		chamber_root.visible = false
		chamber_root.process_mode = Node.PROCESS_MODE_DISABLED
	if spear_pickup:
		spear_pickup.visible = false
		spear_pickup.process_mode = Node.PROCESS_MODE_DISABLED
	if forest_region and forest_region.has_method("set_active_region"):
		forest_region.set_active_region(true)

	# Switch environment & sunlight to natural green forest daylight
	if world_env and _forest_env:
		world_env.environment = _forest_env
	if dir_light:
		dir_light.light_color = Color(1.0, 0.95, 0.82)
		dir_light.light_energy = 2.05
		dir_light.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	if ambient_fill:
		ambient_fill.visible = false
	if target_spotlight:
		target_spotlight.visible = false
	if ambient_audio and ambient_audio.playing:
		ambient_audio.stop()

	# Spawn player safely inside forest clearing
	if player:
		player.set("_has_spear", false)
		var rig: Node3D = player.call("get_protagonist_rig") as Node3D if player.has_method("get_protagonist_rig") else null
		if rig and rig.has_method("set_spear_equipped"):
			rig.set_spear_equipped(false)
		if forest_region and forest_region.has_method("get_spawn_world_position"):
			player.global_position = forest_region.get_spawn_world_position()
		player.rotation = Vector3(0.0, 0.0, 0.0)
		player.camera_pitch = 0.0
		if player.has_method("_sync_camera_pitch"):
			player._sync_camera_pitch()
		player.set_input_locked(false)

	if skip_shop_if_bought and GameState.cage05_bow_purchased:
		_spawn_dragon_in_forest()
		_activate_bow_loadout()
		current_state = SequenceState.FOREST_COMBAT
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)
	else:
		current_state = SequenceState.FOREST_SHOP
		if shop_dashboard and shop_dashboard.has_method("open_dashboard"):
			shop_dashboard.open_dashboard()

	_refresh_mobile_controls()
	_update_objective_ui()
	_refresh_hud()


func _spawn_dragon_in_forest() -> void:
	if not dragon:
		return
	_dragon_active = true
	var center := Vector3(0.0, 6.2, -243.5)
	var gy := 0.0
	if forest_region:
		if forest_region.has_method("get_dragon_center_world"):
			center = forest_region.get_dragon_center_world()
		if forest_region.has_method("get_height_at"):
			gy = forest_region.get_height_at(0.0, 0.0)
	dragon.start_forest_combat(center, gy, player)


func _on_shop_booth_entered() -> void:
	if current_state == SequenceState.FOREST_SHOP and not GameState.cage05_bow_purchased and shop_dashboard and not shop_dashboard.visible:
		shop_dashboard.open_dashboard()


func _on_shop_dashboard_closed() -> void:
	if current_state == SequenceState.FOREST_SHOP and not GameState.cage05_bow_purchased:
		if player:
			player.set_input_locked(false)
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)
		_show_notice("ARMORY CLOSED", "RETURN TO THE HUNTER BOOTH [E] TO PURCHASE YOUR BOW", 3.0)


func _on_bow_package_purchased(_pkg_id: String, arrows: int, price: int) -> void:
	_spawn_dragon_in_forest()
	_activate_bow_loadout()
	current_state = SequenceState.FOREST_COMBAT
	if player:
		player.set_input_locked(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)
	_refresh_mobile_controls()
	_update_objective_ui()
	_refresh_hud()
	_show_notice("BOW EQUIPPED", "PURCHASED %d ARROWS (-%d COINS)  ·  HUNT THE DRAGON!" % [arrows, price], 3.4)


func _activate_bow_loadout() -> void:
	_has_bow = true
	_arrow_nocked = GameState.cage05_arrows_remaining > 0
	_is_aiming = false
	_is_drawing = false
	_draw_amount = 0.0
	if GameState.get_camera_mode() == "fpp":
		GameState.set_camera_mode("mode_a")
		if player and player.has_method("apply_camera_mode"):
			player.apply_camera_mode("mode_a", true)
	if player and player.has_method("get_protagonist_rig"):
		var rig := player.get_protagonist_rig() as Node3D
		if rig and rig.has_method("set_bow_state"):
			rig.set_bow_state(true, false, 0.0, _arrow_nocked)


# --- Bow Controls Implementation ---

func _set_aiming(aim_now: bool) -> void:
	if not _has_bow or current_state != SequenceState.FOREST_COMBAT:
		aim_now = false
	if _is_aiming == aim_now:
		return
	_is_aiming = aim_now
	if player:
		if _is_aiming:
			# Comfortable over-the-shoulder archery zoom camera
			player.set("_target_arm_offset", Vector3(0.44, 0.18, 0.0))
			player.set("_target_arm_dist", 1.45)
			player.set("_target_fov", 48.0)
		else:
			player.apply_camera_mode(GameState.get_camera_mode(), false)


func _begin_bow_draw() -> void:
	if current_state != SequenceState.FOREST_COMBAT or not _has_bow:
		return
	if GameState.cage05_arrows_remaining <= 0:
		_show_notice("OUT OF ARROWS", "RETRIEVE EMBEDDED ARROWS ON THE GROUND [E]", 2.0)
		return
	if not _arrow_nocked:
		_show_notice("NOT PREPARED", "PRESS R TO PREPARE NEXT ARROW", 1.6)
		return
	if _is_drawing:
		return
	_is_drawing = true
	_draw_amount = 0.12
	if _bow_draw_audio and is_inside_tree():
		_bow_draw_audio.play()


func _release_bow_draw() -> void:
	if not _is_drawing:
		return
	_is_drawing = false
	var strength := clampf(_draw_amount, 0.0, 1.0)
	_draw_amount = 0.0
	if current_state != SequenceState.FOREST_COMBAT or not _has_bow or not _arrow_nocked:
		return
	if strength < 0.15:
		return
	if not GameState.consume_cage05_arrow():
		_refresh_hud()
		return

	_arrow_nocked = false
	if _bow_release_audio and is_inside_tree():
		_bow_release_audio.play()
	if player and player.has_method("get_protagonist_rig"):
		var rig := player.get_protagonist_rig() as Node3D
		if rig and rig.has_method("play_bow_release"):
			rig.play_bow_release()

	_fire_arrow_projectile(strength)
	_refresh_hud()


func _prepare_next_arrow() -> void:
	if current_state != SequenceState.FOREST_COMBAT or not _has_bow:
		return
	if _arrow_nocked:
		return
	if GameState.cage05_arrows_remaining <= 0:
		_show_notice("OUT OF ARROWS", "RETRIEVE EMBEDDED ARROWS [E]", 2.0)
		return
	if _prepare_cooldown > 0.0:
		return
	_prepare_cooldown = 0.32
	_arrow_nocked = true
	if _bow_nock_audio and is_inside_tree():
		_bow_nock_audio.play()
	if player and player.has_method("get_protagonist_rig"):
		var rig := player.get_protagonist_rig() as Node3D
		if rig and rig.has_method("play_bow_prepare"):
			rig.play_bow_prepare()
	_refresh_hud()


func _fire_arrow_projectile(draw_strength: float) -> void:
	if not player:
		return
	var cam: Camera3D = player.call("get_camera") as Camera3D if player.has_method("get_camera") else get_viewport().get_camera_3d()
	if not cam:
		return

	var cam_pos: Vector3 = cam.global_position
	var cam_fwd: Vector3 = -cam.global_transform.basis.z
	var spawn_pos: Vector3 = player.global_position + Vector3(0.0, 1.48, 0.0) + cam_fwd * 0.65
	if player.has_method("get_protagonist_rig"):
		var rig: Node3D = player.call("get_protagonist_rig") as Node3D
		if rig and rig.has_method("get_bow_muzzle_global_transform"):
			var mtx: Transform3D = rig.call("get_bow_muzzle_global_transform") as Transform3D
			if mtx.origin.distance_to(player.global_position) < 2.2:
				spawn_pos = mtx.origin + cam_fwd * 0.35

	# Raycast from screen center reticle so arrow direction matches aiming reticle cleanly
	var aim_target: Vector3 = cam_pos + cam_fwd * 90.0
	if get_world_3d():
		var q := PhysicsRayQueryParameters3D.create(cam_pos + cam_fwd * 0.8, cam_pos + cam_fwd * 90.0)
		q.collide_with_bodies = true
		q.collide_with_areas = true
		q.collision_mask = 1 | 2 | 8
		q.exclude = [player.get_rid()]
		var res := get_world_3d().direct_space_state.intersect_ray(q)
		if res.has("position"):
			var hit_p: Vector3 = res["position"]
			if hit_p.distance_to(spawn_pos) > 1.5:
				aim_target = hit_p

	var fire_dir: Vector3 = (aim_target - spawn_pos).normalized()
	var spd := lerpf(ARROW_MIN_SPEED, ARROW_MAX_SPEED, draw_strength)
	var dmg := int(round(lerpf(float(ARROW_MIN_DAMAGE), float(ARROW_MAX_DAMAGE), draw_strength)))

	var arrow := ArrowScript.new()
	add_child(arrow)
	arrow.launch(spawn_pos, fire_dir, spd, dmg, player)
	_active_arrows.append(arrow)
	arrow.hit_dragon.connect(func(_d, hit_part: String, _p):
		_refresh_hud()
		if hit_part == "head":
			_show_notice("CRITICAL HIT", "DRAGON STRUCK IN THE HEAD!", 1.2)
	)


# --- Dragon Combat & Return Sequence ---

func _on_dragon_hp_changed(_new_hp: int, _max_hp: int) -> void:
	_refresh_hud()


func _on_dragon_cycle_changed(phase_name: String, _elapsed: float) -> void:
	_dragon_fly_phase = phase_name
	_refresh_hud()


func _on_player_damaged(damage: int, knockback: Vector3) -> void:
	if current_state != SequenceState.FOREST_COMBAT or cage_completed:
		return
	_player_hp = maxi(0, _player_hp - damage)
	if _hurt_audio and is_inside_tree():
		_hurt_audio.play()
	if player and knockback.length() > 0.1:
		player.velocity += knockback * 0.35
	_refresh_hud()
	if _player_hp <= 0:
		_on_player_fallen()


func _on_player_fallen() -> void:
	if not player:
		return
	player.set_input_locked(true)
	_is_drawing = false
	_draw_amount = 0.0
	_set_aiming(false)
	_show_notice("YOU WERE SCORCHED", "RECOVERING AT FOREST EDGE...", 1.8)
	var tw_scorch := create_tween()
	tw_scorch.tween_interval(1.8)
	tw_scorch.tween_callback(func():
		if current_state != SequenceState.FOREST_COMBAT:
			return
		_player_hp = 100
		if forest_region and forest_region.has_method("get_spawn_world_position"):
			player.global_position = forest_region.get_spawn_world_position()
		player.set_input_locked(false)
		_refresh_hud()
	)


func _on_dragon_died() -> void:
	if current_state != SequenceState.FOREST_COMBAT:
		return
	current_state = SequenceState.DRAGON_DEFEATED
	_dragon_active = false
	_is_drawing = false
	_draw_amount = 0.0
	_set_aiming(false)
	GameState.cage05_dragon_defeated = true
	GameState.save_progress()
	_refresh_hud()
	_update_objective_ui()
	_show_notice("DRAGON DEFEATED", "RETURNING TO CAGE 05 BASE...", 2.2)

	var tw_ret := create_tween()
	tw_ret.tween_interval(2.0)
	tw_ret.tween_callback(func():
		if current_state == SequenceState.DRAGON_DEFEATED:
			_begin_return_teleport()
	)


func _begin_return_teleport() -> void:
	current_state = SequenceState.RETURN_TELEPORT
	if _teleport_audio and is_inside_tree():
		_teleport_audio.play()
	if player:
		player.set_input_locked(true)

	if teleport_flash:
		teleport_flash.visible = true
		teleport_flash.color = Color(0.24, 0.90, 0.65, 0.0)
		var tw := create_tween()
		tw.tween_property(teleport_flash, "color:a", 0.92, 0.55)
		tw.tween_callback(_enter_base_and_open_door_immediate)
		tw.tween_property(teleport_flash, "color:a", 0.0, 0.65)
		tw.tween_callback(func():
			if is_instance_valid(teleport_flash):
				teleport_flash.visible = false
		)
	else:
		_enter_base_and_open_door_immediate()


func _enter_base_and_open_door_immediate() -> void:
	current_state = SequenceState.BASE_ARRIVAL
	_dragon_active = false
	_has_bow = false
	_arrow_nocked = false
	_is_aiming = false
	_is_drawing = false
	_draw_amount = 0.0

	if dragon and dragon.has_method("stop_and_deactivate"):
		dragon.stop_and_deactivate()
	if forest_region and forest_region.has_method("set_active_region"):
		forest_region.set_active_region(false)
	if chamber_root:
		chamber_root.visible = true
		chamber_root.process_mode = Node.PROCESS_MODE_INHERIT

	# Restore Chamber atmosphere & lighting
	if world_env and _chamber_env_backup:
		world_env.environment = _chamber_env_backup
	if dir_light:
		dir_light.light_color = Color(0.75, 0.65, 0.85)
		dir_light.light_energy = 0.55
		dir_light.rotation_degrees = Vector3(-30.0, 40.0, 0.0)
	if ambient_fill:
		ambient_fill.visible = true
	if target_spotlight:
		target_spotlight.visible = true
	if ambient_audio and not ambient_audio.playing:
		ambient_audio.play()

	if player:
		var rig: Node3D = player.call("get_protagonist_rig") as Node3D if player.has_method("get_protagonist_rig") else null
		if rig and rig.has_method("set_bow_state"):
			rig.set_bow_state(false, false, 0.0, false)
		player.apply_camera_mode(GameState.get_camera_mode(), true)
		player.global_position = Vector3(0.0, 0.0, 3.0)
		player.rotation = Vector3(0.0, PI, 0.0) # Face the South exit door directly
		player.camera_pitch = 0.0
		if player.has_method("_sync_camera_pitch"):
			player._sync_camera_pitch()
		player.set_input_locked(false)

	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)

	# Automatically open exit door & reveal hidden passage trigger
	current_state = SequenceState.DOOR_OPEN
	_passage_revealed = false
	if alcove_back:
		alcove_back.position = Vector3(0.0, 3.0, 2.85)
		var back_shape := alcove_back.get_node_or_null("Shape") as CollisionShape3D
		if back_shape:
			back_shape.set_deferred("disabled", false)
	if gate_mechanism and gate_mechanism.has_method("open_exit_door"):
		gate_mechanism.open_exit_door(false)
	if passage_discovery_zone:
		passage_discovery_zone.monitoring = true
	if exit_zone:
		exit_zone.monitoring = true

	_refresh_mobile_controls()
	_update_objective_ui()
	_refresh_hud()
	_show_notice("EXIT UNLOCKED", "EXIT THROUGH THE OPEN DOOR", 4.0)


func _on_exit_door_opened() -> void:
	_refresh_hud()


func _build_observatory_passage() -> void:
	if _observatory_passage or not chamber_root:
		return
	var passage := Node3D.new()
	passage.name = "ObservatoryPassage"
	passage.position = Vector3(0.0, 0.0, 22.5)
	passage.visible = false
	chamber_root.add_child(passage)
	_observatory_passage = passage

	var floor_mat := ProceduralMaterials.create_floor_surface(Color("#1A1510"), 0.22, 0.58)
	var wall_mat := ProceduralMaterials.create_concrete_wall(Color("#1E1610"), 0.08, 0.78)
	var metal_mat := ProceduralMaterials.create_brushed_metal(Color("#3D2E1A"), 0.85, 0.34)
	var amber_mat := StandardMaterial3D.new()
	amber_mat.albedo_color = Color("#F59E0B") * 0.4
	amber_mat.metallic = 0.35
	amber_mat.roughness = 0.25
	amber_mat.emission_enabled = true
	amber_mat.emission = Color("#F59E0B")
	amber_mat.emission_energy_multiplier = 2.2

	# Passage Floor (z = 15.5..29.5)
	_add_passage_box(passage, "PassageFloor", Vector3(0.0, -0.15, 0.0), Vector3(6.4, 0.3, 14.0), floor_mat, true)
	# Passage Ceiling
	_add_passage_box(passage, "PassageCeiling", Vector3(0.0, 5.15, 0.0), Vector3(6.4, 0.3, 14.0), wall_mat, false)
	# Left & Right Passage Walls
	_add_passage_box(passage, "PassageWallLeft", Vector3(-3.15, 2.5, 0.0), Vector3(0.3, 5.2, 14.0), wall_mat, true)
	_add_passage_box(passage, "PassageWallRight", Vector3(3.15, 2.5, 0.0), Vector3(0.3, 5.2, 14.0), wall_mat, true)
	# End Seal behind Observatory Entrance Portal
	_add_passage_box(passage, "PassageEndWall", Vector3(0.0, 2.5, 6.85), Vector3(6.4, 5.2, 0.3), wall_mat, true)

	# Glowing amber guidance rails leading toward the Observatory
	_add_passage_box(passage, "AmberRailLeft", Vector3(-2.95, 1.35, 0.0), Vector3(0.06, 0.08, 12.5), amber_mat, false)
	_add_passage_box(passage, "AmberRailRight", Vector3(2.95, 1.35, 0.0), Vector3(0.06, 0.08, 12.5), amber_mat, false)

	# Observatory Entrance Frame & Threshold at z = 28.6 (local z = 6.1)
	_add_passage_box(passage, "ObservatoryPostLeft", Vector3(-2.1, 2.3, 6.1), Vector3(0.45, 4.6, 0.45), metal_mat, true)
	_add_passage_box(passage, "ObservatoryPostRight", Vector3(2.1, 2.3, 6.1), Vector3(0.45, 4.6, 0.45), metal_mat, true)
	_add_passage_box(passage, "ObservatoryBeamTop", Vector3(0.0, 4.45, 6.1), Vector3(4.65, 0.45, 0.45), metal_mat, true)
	_add_passage_box(passage, "ObservatoryPortal", Vector3(0.0, 2.2, 6.35), Vector3(3.8, 4.2, 0.08), amber_mat, false)

	for lz in [-3.5, 1.5, 5.4]:
		var lgt := OmniLight3D.new()
		lgt.position = Vector3(0.0, 4.2, lz)
		lgt.light_color = Color("#F59E0B")
		lgt.light_energy = 2.0
		lgt.omni_range = 9.0
		passage.add_child(lgt)


func _add_passage_box(parent_node: Node3D, node_name: String, pos: Vector3, box_size: Vector3, mat: Material, with_collision: bool) -> void:
	var holder: Node3D
	if with_collision:
		holder = StaticBody3D.new()
	else:
		holder = Node3D.new()
	holder.name = node_name
	holder.position = pos
	parent_node.add_child(holder)

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = box_size
	mi.mesh = bm
	mi.material_override = mat
	holder.add_child(mi)

	if with_collision:
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		var bs := BoxShape3D.new()
		bs.size = box_size
		cs.shape = bs
		holder.add_child(cs)


func _reveal_observatory_passage() -> void:
	if _passage_revealed:
		return
	_passage_revealed = true
	if _observatory_passage:
		_observatory_passage.visible = true
	if alcove_back:
		var back_shape := alcove_back.get_node_or_null("Shape") as CollisionShape3D
		if back_shape:
			back_shape.set_deferred("disabled", true)
		var tw := create_tween()
		tw.tween_property(alcove_back, "position:y", -6.2, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if _teleport_audio and is_inside_tree():
		_teleport_audio.play()
	current_state = SequenceState.OBSERVATORY_PASSAGE
	_update_objective_ui()
	_refresh_hud()
	_refresh_mobile_controls()
	_show_notice("HIDDEN PASSAGE DISCOVERED", "FOLLOW THE CORRIDOR TO THE OBSERVATORY ENTRANCE", 4.0)


func _on_passage_discovery_entered(body: Node3D) -> void:
	if cage_completed or current_state != SequenceState.DOOR_OPEN:
		return
	if body != player and not body.has_method("get_protagonist_rig"):
		return
	if gate_mechanism and gate_mechanism.has_method("is_door_open") and not gate_mechanism.is_door_open():
		return
	_reveal_observatory_passage()


func _on_exit_zone_body_entered(body: Node3D) -> void:
	if cage_completed:
		return
	if current_state != SequenceState.DOOR_OPEN and current_state != SequenceState.OBSERVATORY_PASSAGE:
		return
	if body != player and not body.has_method("get_protagonist_rig"):
		return
	if gate_mechanism and gate_mechanism.has_method("is_door_open") and not gate_mechanism.is_door_open():
		return
	if not _passage_revealed:
		_reveal_observatory_passage()

	current_state = SequenceState.PLAYER_EXIT
	_complete_cage()


func _complete_cage() -> void:
	if cage_completed:
		return
	cage_completed = true
	current_state = SequenceState.CAGE_COMPLETED
	GameState.cage05_completed = true
	GameState.mark_cage_completed(5)
	GameState.save_progress()

	if player:
		player.set_input_locked(true)
	GameState.set_mobile_gameplay_active(false)
	if interact_prompt:
		interact_prompt.visible = false
	if notice_panel:
		notice_panel.visible = false
	if welcome_banner:
		welcome_banner.visible = false
	$UI/HUD/HeaderPanel.visible = false
	if controls_hint:
		controls_hint.visible = false
	$UI/HUD/Objective_Panel.visible = false
	if draw_bar_panel:
		draw_bar_panel.visible = false
	if reticle:
		reticle.visible = false

	if complete_sound:
		complete_sound.play()

	var cine_tween := create_tween()
	cine_tween.tween_property(ambient_audio, "volume_db", -24.0, 1.0)

	if completion_overlay:
		completion_overlay.show_completion(5, GameState.CAGE05_SCENE, GameState.CAGE06_SCENE, "THE DRAGON SLAIN  ·  OBSERVATORY REACHED")


# --- UI & Helper APIs ---

func _update_objective_ui() -> void:
	if not status_label or not objective_label:
		return
	match current_state:
		SequenceState.CHAMBER_EXPLORE:
			status_label.text = "OBJECTIVE: FIND AND PICK UP THE SPEAR"
			objective_label.text = "EXPLORE THE CHAMBER AND PICK UP THE SPEAR [E]"
		SequenceState.SPEAR_EQUIPPED, SequenceState.TELEPORTING_TO_FOREST:
			status_label.text = "OBJECTIVE: THROW SPEAR AT TELEPORT TARGET"
			objective_label.text = "AIM AT THE GLOWING NORTH TARGET AND THROW THE SPEAR [Q / LMB]"
		SequenceState.FOREST_SHOP:
			status_label.text = "OBJECTIVE: PURCHASE BOW PACKAGE"
			objective_label.text = "CHOOSE YOUR BOW & ARROW PACKAGE TO HUNT THE DRAGON"
		SequenceState.FOREST_COMBAT:
			status_label.text = "OBJECTIVE: HUNT AND DEFEAT THE DRAGON"
			objective_label.text = "RMB AIM · HOLD LMB DRAW · RELEASE FIRE · R PREPARE ARROW"
		SequenceState.DRAGON_DEFEATED, SequenceState.RETURN_TELEPORT:
			status_label.text = "DRAGON DEFEATED"
			objective_label.text = "DRAGON DEFEATED — RETURNING TO BASE"
		SequenceState.BASE_ARRIVAL, SequenceState.DOOR_OPEN:
			status_label.text = "OBJECTIVE: EXIT THROUGH THE OPEN DOOR"
			objective_label.text = "EXIT THROUGH THE OPEN DOOR"
		SequenceState.OBSERVATORY_PASSAGE, SequenceState.PLAYER_EXIT:
			status_label.text = "OBJECTIVE: REACH THE OBSERVATORY ENTRANCE"
			objective_label.text = "FOLLOW THE HIDDEN PASSAGE TO THE OBSERVATORY ENTRANCE"
		SequenceState.CAGE_COMPLETED:
			status_label.text = "CAGE 05 COMPLETED"
			objective_label.text = "ESCAPED CAGE 05"
	if objective_panel:
		objective_panel.visible = current_state != SequenceState.CAGE_COMPLETED


func _refresh_hud() -> void:
	if hp_label:
		hp_label.text = "PLAYER HP: %d/100" % _player_hp
	if hp_bar:
		hp_bar.value = float(_player_hp)

	if spear_label:
		if _has_bow:
			spear_label.text = "ARROWS: %d" % GameState.cage05_arrows_remaining
			spear_label.add_theme_color_override("font_color", Color(0.55, 0.94, 0.62) if GameState.cage05_arrows_remaining > 0 else Color(0.96, 0.34, 0.34))
		elif current_state == SequenceState.SPEAR_EQUIPPED:
			spear_label.text = "SPEAR: EQUIPPED"
			spear_label.add_theme_color_override("font_color", Color(0.48, 0.92, 0.68))
		else:
			spear_label.text = "SPEAR: IN CHAMBER"
			spear_label.add_theme_color_override("font_color", Color(0.88, 0.72, 0.95))

	if gate_label:
		var is_open: bool = (gate_mechanism and gate_mechanism.has_method("is_door_open") and gate_mechanism.is_door_open())
		gate_label.text = "EXIT: OPEN" if is_open else "EXIT: LOCKED"
		gate_label.add_theme_color_override("font_color", Color(0.42, 0.95, 0.56) if is_open else Color(0.95, 0.45, 0.32))

	if draw_bar_panel:
		draw_bar_panel.visible = (current_state == SequenceState.FOREST_COMBAT and _has_bow)
	if ammo_hud_label:
		ammo_hud_label.text = "ARROWS: %d  %s" % [GameState.cage05_arrows_remaining, "(READY)" if _arrow_nocked else "(PRESS R)"]

	if _dragon_active and dragon and is_instance_valid(dragon):
		boss_hp_label.visible = true
		boss_hp_bar.visible = true
		phase_label.visible = true
		boss_hp_label.text = "DRAGON HP: %d/%d" % [dragon.get_hp(), dragon.get_max_hp()]
		boss_hp_bar.value = float(dragon.get_hp()) / float(dragon.get_max_hp()) * 100.0
		phase_label.text = _dragon_fly_phase
	else:
		boss_hp_label.visible = false
		boss_hp_bar.visible = false
		phase_label.visible = false

	if controls_hint:
		if current_state == SequenceState.FOREST_COMBAT:
			controls_hint.text = "WASD Move · Mouse Aim · RMB Aim · Hold LMB Draw / Release Fire · R Prepare Arrow · F Torch · Esc Cursor"
		elif current_state == SequenceState.DOOR_OPEN:
			controls_hint.text = "WASD Move · Walk through the open South Exit Door"
		elif current_state == SequenceState.OBSERVATORY_PASSAGE:
			controls_hint.text = "WASD Move · Follow the hidden Observatory passage to the entrance"
		else:
			controls_hint.text = "WASD Move · Mouse Look · E Interact · Q/LMB Throw Spear · F Torch · C Camera · Esc Cursor"


func _refresh_mobile_controls() -> void:
	var custom: Array[Dictionary] = []
	var fl_on: bool = bool(player.get("is_flashlight_on")) if player else false
	match current_state:
		SequenceState.CHAMBER_EXPLORE:
			custom = []
			GameState.configure_mobile_controls({
				"cage": 5, "gameplay_active": true, "interact_visible": true, "interact_label": "TAKE",
				"flashlight_visible": true, "flashlight_on": fl_on, "combat_visible": false, "custom_actions": custom,
			})
		SequenceState.SPEAR_EQUIPPED:
			custom = [{"id": "throw_spear", "label": "THROW\nSPEAR", "color": Color(0.32, 0.90, 0.72, 0.95)}]
			GameState.configure_mobile_controls({
				"cage": 5, "gameplay_active": true, "interact_visible": false,
				"flashlight_visible": true, "flashlight_on": fl_on, "combat_visible": false, "custom_actions": custom,
			})
		SequenceState.FOREST_SHOP:
			custom = [{"id": "open_shop", "label": "WEAPON\nSHOP", "color": Color(0.95, 0.78, 0.30, 0.95)}]
			GameState.configure_mobile_controls({
				"cage": 5, "gameplay_active": true, "interact_visible": true, "interact_label": "SHOP",
				"flashlight_visible": true, "flashlight_on": fl_on, "combat_visible": false, "custom_actions": custom,
			})
		SequenceState.FOREST_COMBAT:
			# Dedicated Mobile Archery Layout: Multitouch Draw/Release + Prepare + Aim Zoom
			custom = [
				{"id": "bow_aim", "label": "AIM\nZOOM", "color": Color(0.35, 0.78, 0.98, 0.95)},
				{"id": "bow_prepare", "label": "PREPARE\nARROW", "color": Color(0.45, 0.88, 0.52, 0.95)},
				{"id": "bow_draw", "label": "DRAW /\nRELEASE", "hold": true, "color": Color(0.95, 0.44, 0.24, 0.98)},
			]
			GameState.configure_mobile_controls({
				"cage": 5, "gameplay_active": true, "interact_visible": true, "interact_label": "PICK",
				"flashlight_visible": true, "flashlight_on": fl_on, "combat_visible": false, "custom_actions": custom,
			})
		_:
			GameState.configure_mobile_controls({
				"cage": 5, "gameplay_active": (current_state == SequenceState.DOOR_OPEN or current_state == SequenceState.OBSERVATORY_PASSAGE),
				"interact_visible": false, "flashlight_visible": true, "flashlight_on": fl_on,
				"combat_visible": false, "custom_actions": [],
			})


func _on_flashlight_toggled(is_active: bool) -> void:
	if flashlight_label:
		flashlight_label.text = "FLASHLIGHT: ON [F]" if is_active else "FLASHLIGHT: IN BAG [F]"
	GameState.set_mobile_flashlight_state(is_active)


func _apply_cage05_flashlight_tuning() -> void:
	if not is_instance_valid(player):
		return
	var rig: Node3D = player.get_protagonist_rig() if player.has_method("get_protagonist_rig") else null
	if rig and rig.has_method("get_flashlight_spot"):
		var hand_spot := rig.get_flashlight_spot() as SpotLight3D
		if hand_spot:
			hand_spot.light_energy = 5.6
			hand_spot.spot_range = 21.0
			hand_spot.spot_angle = 42.0
			hand_spot.spot_attenuation = 0.85
	var fpp_spot := player.get("_fpp_spot") as SpotLight3D
	if fpp_spot:
		fpp_spot.light_energy = 5.8
		fpp_spot.spot_range = 21.0
		fpp_spot.spot_angle = 42.0
		fpp_spot.spot_attenuation = 0.85
