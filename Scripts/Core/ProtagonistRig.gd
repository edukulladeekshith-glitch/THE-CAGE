extends Node3D

const SURVIVOR_GLB: PackedScene = preload("res://Assets/Models/Protagonist/survivor_protagonist.glb")
const HAMMER_GLB: PackedScene = preload("res://Assets/Models/Tools/claw_hammer.glb")
const FLASHLIGHT_GLB: PackedScene = preload("res://Assets/Models/Tools/camping_flashlight.glb")
const SURVIVOR_ANIMS_OVERHAUL: AnimationLibrary = preload("res://Assets/Models/Protagonist/survivor_anims_overhaul.tres")
const SURVIVOR_ANIMS_FALLBACK: AnimationLibrary = preload("res://Assets/Models/Protagonist/survivor_anims.tres")

const LEFT_ARM_MASK_BONES := [
	"Armature/Skeleton3D:LeftShoulder",
	"Armature/Skeleton3D:LeftArm",
	"Armature/Skeleton3D:LeftForeArm",
	"Armature/Skeleton3D:LeftHand",
]

var _model_root: Node3D
var _char_mesh: MeshInstance3D
var _contact_shadow: MeshInstance3D
var _skeleton: Skeleton3D
var _anim_player: AnimationPlayer
var _anim_tree: AnimationTree
var _state_machine: AnimationNodeStateMachinePlayback
var _blend_tree: AnimationNodeBlendTree

var _is_fpp: bool = false
var _right_hand_attach: BoneAttachment3D
var _left_hand_attach: BoneAttachment3D
var _hammer_pivot: Node3D
var _flashlight_pivot: Node3D
var _flashlight_spot: SpotLight3D
var _flashlight_lens_mat: StandardMaterial3D

var _has_hammer: bool = false
var _flashlight_on: bool = false
var _is_action_locked: bool = false
var _is_dead: bool = false
var _action_timer: float = 0.0
var _idle_flavor_timer: float = 6.5
var _look_pitch_rad: float = 0.0
var _look_yaw_offset_rad: float = 0.0
var _fl_arm_blend: float = 0.0
var _smoothed_move_blend: Vector2 = Vector2.ZERO
var _last_sm_state: String = "Exploration"
var _last_clip_name: String = "Idle"

var _head_bone_idx: int = -1
var _neck_bone_idx: int = -1
var _left_arm_idx: int = -1
var _left_forearm_idx: int = -1
var _flashlight_neutral_basis: Basis = Basis.IDENTITY


func _ready() -> void:
	_build_rig()


func _build_rig() -> void:
	_model_root = SURVIVOR_GLB.instantiate() as Node3D
	# Imported GLB faces +Z; rotate PI so character faces Godot local forward (-Z)
	_model_root.rotation.y = PI
	add_child(_model_root)

	_apply_survivalist_materials()

	_skeleton = _model_root.find_child("*Skeleton3D*", true, false) as Skeleton3D
	var old_ap := _model_root.find_child("*AnimationPlayer*", true, false)
	if old_ap:
		old_ap.free()

	_anim_player = AnimationPlayer.new()
	_anim_player.name = "AnimPlayer"
	_model_root.add_child(_anim_player)
	_anim_player.root_node = _anim_player.get_path_to(_model_root)

	var lib := SURVIVOR_ANIMS_OVERHAUL if SURVIVOR_ANIMS_OVERHAUL != null else SURVIVOR_ANIMS_FALLBACK
	_anim_player.add_animation_library("", lib)

	if _skeleton:
		_head_bone_idx = _skeleton.find_bone("Head")
		_neck_bone_idx = _skeleton.find_bone("neck")
		_left_arm_idx = _skeleton.find_bone("LeftArm")
		_left_forearm_idx = _skeleton.find_bone("LeftForeArm")
		_mount_hand_equipment()

	_build_animation_tree()
	_create_contact_shadow()
	play_clip("Idle", true, 0.0)


func _build_animation_tree() -> void:
	_anim_tree = AnimationTree.new()
	_anim_tree.name = "AnimTree"
	_model_root.add_child(_anim_tree)
	_anim_tree.anim_player = _anim_tree.get_path_to(_anim_player)
	# Manual advance inside update_state ensures AnimationTree writes once before post-tree aim adjustments
	_anim_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

	var bt := AnimationNodeBlendTree.new()
	_blend_tree = bt

	# 1. Primary StateMachine: Exploration <-> Combat <-> Block <-> HammerReady <-> Death
	var sm := AnimationNodeStateMachine.new()

	var bs_exp := AnimationNodeBlendSpace2D.new()
	bs_exp.min_space = Vector2(-1.0, -1.0)
	bs_exp.max_space = Vector2(1.0, 1.5)
	bs_exp.blend_mode = AnimationNodeBlendSpace2D.BLEND_MODE_INTERPOLATED
	_add_bs2_point(bs_exp, "Idle", Vector2(0.0, 0.0), &"idle")
	_add_bs2_point(bs_exp, "Walk_Fwd", Vector2(0.0, 0.45), &"walk_fwd")
	_add_bs2_point(bs_exp, "Jog_Fwd", Vector2(0.0, 0.90), &"jog_fwd")
	_add_bs2_point(bs_exp, "Sprint_Fwd", Vector2(0.0, 1.40), &"sprint_fwd")
	_add_bs2_point(bs_exp, "Walk_Back", Vector2(0.0, -0.60), &"walk_back")
	_add_bs2_point(bs_exp, "Strafe_Left", Vector2(-0.80, 0.0), &"strafe_l")
	_add_bs2_point(bs_exp, "Strafe_Right", Vector2(0.80, 0.0), &"strafe_r")
	_add_bs2_point(bs_exp, "Jog_Fwd", Vector2(-0.65, 0.75), &"diag_fl")
	_add_bs2_point(bs_exp, "Jog_Fwd", Vector2(0.65, 0.75), &"diag_fr")
	sm.add_node("Exploration", bs_exp, Vector2(120, 120))

	var bs_combat := AnimationNodeBlendSpace2D.new()
	bs_combat.min_space = Vector2(-1.0, -1.0)
	bs_combat.max_space = Vector2(1.0, 1.0)
	bs_combat.blend_mode = AnimationNodeBlendSpace2D.BLEND_MODE_INTERPOLATED
	_add_bs2_point(bs_combat, "Combat_Idle", Vector2(0.0, 0.0), &"c_idle")
	_add_bs2_point(bs_combat, "Combat_Walk_Fwd", Vector2(0.0, 0.70), &"c_walk_fwd")
	_add_bs2_point(bs_combat, "Combat_Walk_Back", Vector2(0.0, -0.70), &"c_walk_back")
	_add_bs2_point(bs_combat, "Combat_Strafe_Left", Vector2(-0.80, 0.0), &"c_strafe_l")
	_add_bs2_point(bs_combat, "Combat_Strafe_Right", Vector2(0.80, 0.0), &"c_strafe_r")
	sm.add_node("Combat", bs_combat, Vector2(120, 260))

	var block_node := AnimationNodeAnimation.new()
	block_node.animation = &"Block_Hold" if _anim_player.has_animation("Block_Hold") else &"Block"
	sm.add_node("Block", block_node, Vector2(360, 260))

	var hammer_node := AnimationNodeAnimation.new()
	hammer_node.animation = &"Hammer_Ready"
	sm.add_node("HammerReady", hammer_node, Vector2(360, 120))

	var death_node := AnimationNodeAnimation.new()
	death_node.animation = &"Death"
	sm.add_node("Death", death_node, Vector2(560, 200))

	_add_sm_xfade(sm, "Start", "Exploration", 0.0)
	_add_sm_xfade(sm, "Exploration", "Combat", 0.16)
	_add_sm_xfade(sm, "Combat", "Exploration", 0.18)
	_add_sm_xfade(sm, "Combat", "Block", 0.08)
	_add_sm_xfade(sm, "Block", "Combat", 0.12)
	_add_sm_xfade(sm, "Exploration", "HammerReady", 0.15)
	_add_sm_xfade(sm, "HammerReady", "Exploration", 0.15)
	_add_sm_xfade(sm, "Exploration", "Death", 0.12)
	_add_sm_xfade(sm, "Combat", "Death", 0.10)
	_add_sm_xfade(sm, "Block", "Death", 0.10)

	# 2. BlendTree wiring: StateMachine -> LocomotionScale -> FlashlightMask -> ActionOneShot -> Output
	bt.add_node("StateMachine", sm, Vector2(80, 120))

	var ts := AnimationNodeTimeScale.new()
	bt.add_node("LocomotionScale", ts, Vector2(300, 120))
	bt.connect_node("LocomotionScale", 0, "StateMachine")

	var fl_anim := AnimationNodeAnimation.new()
	fl_anim.animation = &"Flashlight_Aim" if _anim_player.has_animation("Flashlight_Aim") else &"Idle"
	bt.add_node("FlashlightPose", fl_anim, Vector2(300, 290))

	var fl_blend := AnimationNodeBlend2.new()
	fl_blend.filter_enabled = true
	for bone_path in LEFT_ARM_MASK_BONES:
		fl_blend.set_filter_path(NodePath(bone_path), true)
	bt.add_node("FlashlightMask", fl_blend, Vector2(520, 140))
	bt.connect_node("FlashlightMask", 0, "LocomotionScale")
	bt.connect_node("FlashlightMask", 1, "FlashlightPose")

	# Pre-bound AnimationNodeTransition avoids AnimationNodeStateMachine reset-to-Start on OneShot fire
	var action_tr := AnimationNodeTransition.new()
	action_tr.xfade_time = 0.04
	var action_clips := [
		"Punch_Jab", "Punch_Cross", "Punch_Hook", "Punch_Uppercut", "Double_Punch",
		"Kick_Front", "Kick_Roundhouse",
		"Dodge_Left", "Dodge_Right", "Dodge_Back",
		"Hammer_Swing", "Pick Up", "Hit Reaction", "Look Around",
	]
	action_tr.input_count = action_clips.size()
	bt.add_node("ActionPicker", action_tr, Vector2(540, 310))
	for idx in range(action_clips.size()):
		var cname: String = action_clips[idx]
		action_tr.set_input_name(idx, cname)
		var anode := AnimationNodeAnimation.new()
		anode.animation = StringName(cname) if _anim_player.has_animation(cname) else &"Idle"
		var nname := "Act_%d" % idx
		bt.add_node(nname, anode, Vector2(280, 320 + idx * 42))
		bt.connect_node("ActionPicker", idx, nname)

	var oneshot := AnimationNodeOneShot.new()
	oneshot.fadein_time = 0.05
	oneshot.fadeout_time = 0.14
	oneshot.autorestart = false
	oneshot.mix_mode = AnimationNodeOneShot.MIX_MODE_BLEND
	bt.add_node("ActionOneShot", oneshot, Vector2(760, 140))
	bt.connect_node("ActionOneShot", 0, "FlashlightMask")
	bt.connect_node("ActionOneShot", 1, "ActionPicker")

	bt.connect_node("output", 0, "ActionOneShot")

	_anim_tree.tree_root = bt
	_anim_tree.active = true
	_anim_tree.set("parameters/LocomotionScale/scale", 1.0)
	_anim_tree.set("parameters/FlashlightMask/blend_amount", 0.0)
	_anim_tree.set("parameters/ActionPicker/transition_request", "Punch_Jab")
	_state_machine = _anim_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	if _state_machine:
		_state_machine.start("Exploration")
	_anim_tree.advance(0.0)


func _add_bs2_point(bs: AnimationNodeBlendSpace2D, anim_name: String, pos: Vector2, point_name: StringName = &"") -> void:
	var n := AnimationNodeAnimation.new()
	n.animation = StringName(anim_name) if _anim_player.has_animation(anim_name) else &"Idle"
	var pt_name := point_name if not point_name.is_empty() else StringName(anim_name)
	bs.add_blend_point(n, pos, -1, pt_name)


func _add_sm_xfade(sm: AnimationNodeStateMachine, from_st: String, to_st: String, xfade: float) -> void:
	var tr := AnimationNodeStateMachineTransition.new()
	tr.xfade_time = xfade
	sm.add_transition(from_st, to_st, tr)


func _apply_survivalist_materials() -> void:
	var mesh_inst := _model_root.find_child("*char1*", true, false) as MeshInstance3D
	if not mesh_inst:
		return
	_char_mesh = mesh_inst
	var mat := StandardMaterial3D.new()
	var tex_alb := load("res://Assets/Models/Protagonist/survivor_albedo.png") as Texture2D
	var tex_nrm := load("res://Assets/Models/Protagonist/survivor_normal.png") as Texture2D
	var tex_orm := load("res://Assets/Models/Protagonist/survivor_orm.png") as Texture2D
	if tex_alb:
		mat.albedo_texture = tex_alb
	if tex_nrm:
		mat.normal_enabled = true
		mat.normal_texture = tex_nrm
	if tex_orm:
		mat.roughness_texture = tex_orm
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.metallic_texture = tex_orm
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	mat.roughness = 0.92
	mat.metallic = 0.85
	mesh_inst.set_surface_override_material(0, mat)
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _mount_hand_equipment() -> void:
	# Note: Skeleton3D lives inside Armature (0.01 scale), so bone attachment offsets use cm units
	_right_hand_attach = BoneAttachment3D.new()
	_right_hand_attach.name = "RightHandAttachment"
	_right_hand_attach.bone_name = "RightHand"
	_skeleton.add_child(_right_hand_attach)

	_hammer_pivot = Node3D.new()
	_hammer_pivot.name = "HammerMount"
	# Seated inside RightHand palm hollow; -86 deg aims claw & face upward-forward past thumb/knuckles
	_hammer_pivot.position = Vector3(-1.4, 9.6, 1.8)
	_hammer_pivot.rotation_degrees = Vector3(-86.0, 180.0, 0.0)
	_right_hand_attach.add_child(_hammer_pivot)

	var hammer_model := HAMMER_GLB.instantiate() as Node3D
	hammer_model.name = "ClawHammer"
	hammer_model.scale = Vector3(16.0, 16.0, 16.0)
	hammer_model.position = Vector3(0.0, 6.2, 0.0)
	_hammer_pivot.add_child(hammer_model)
	_hammer_pivot.visible = _has_hammer

	# Future Cage 5 weapon anchor kept modular on same hand bone
	var spear_slot := Node3D.new()
	spear_slot.name = "SpearSlot"
	spear_slot.visible = false
	_right_hand_attach.add_child(spear_slot)

	_left_hand_attach = BoneAttachment3D.new()
	_left_hand_attach.name = "LeftHandAttachment"
	_left_hand_attach.bone_name = "LeftHand"
	_skeleton.add_child(_left_hand_attach)

	_flashlight_pivot = Node3D.new()
	_flashlight_pivot.name = "FlashlightMount"
	# Seated snugly across LeftHand palm hollow; camping_flashlight.glb wide reflector lens points along local +Y
	_flashlight_pivot.position = Vector3(-0.6, 8.2, 2.2)
	_flashlight_pivot.rotation_degrees = Vector3(88.0, 4.0, -6.0)
	_left_hand_attach.add_child(_flashlight_pivot)
	_flashlight_neutral_basis = _flashlight_pivot.transform.basis

	var fl_model := FLASHLIGHT_GLB.instantiate() as Node3D
	fl_model.name = "CampingFlashlight"
	fl_model.scale = Vector3(8.2, 8.2, 8.2)
	fl_model.position = Vector3(0.0, 1.0, 0.0)
	_flashlight_pivot.add_child(fl_model)

	var lens_sphere := MeshInstance3D.new()
	var lens_mesh := SphereMesh.new()
	lens_mesh.radius = 1.65
	lens_mesh.height = 0.9
	lens_sphere.mesh = lens_mesh
	lens_sphere.position = Vector3(0.0, 10.2, 0.0)
	_flashlight_lens_mat = StandardMaterial3D.new()
	_flashlight_lens_mat.albedo_color = Color(0.22, 0.25, 0.28)
	_flashlight_lens_mat.emission_enabled = true
	_flashlight_lens_mat.emission = Color(0.88, 0.94, 1.0)
	_flashlight_lens_mat.emission_energy_multiplier = 0.0
	lens_sphere.material_override = _flashlight_lens_mat
	_flashlight_pivot.add_child(lens_sphere)

	_flashlight_spot = SpotLight3D.new()
	_flashlight_spot.name = "HandFlashlightSpot"
	# SpotLight3D projects along local -Z; rotate +90 deg X so beam is locked coaxially to flashlight +Y lens
	_flashlight_spot.position = Vector3(0.0, 12.8, 0.0)
	_flashlight_spot.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_flashlight_spot.light_color = Color(0.95, 0.97, 1.0)
	_flashlight_spot.light_energy = 4.2
	_flashlight_spot.shadow_enabled = false
	_flashlight_spot.spot_range = 18.0
	_flashlight_spot.spot_attenuation = 1.05
	_flashlight_spot.spot_angle = 36.0
	_flashlight_spot.visible = false
	_flashlight_pivot.add_child(_flashlight_spot)
	_flashlight_pivot.visible = _flashlight_on


func _create_contact_shadow() -> void:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for py in range(64):
		for px in range(64):
			var d := Vector2((float(px) - 31.5) / 30.0, (float(py) - 31.5) / 30.0).length()
			var alpha := clampf(1.0 - d, 0.0, 1.0)
			alpha = alpha * alpha * 0.48
			img.set_pixel(px, py, Color(0.02, 0.02, 0.03, alpha))
	var tex := ImageTexture.create_from_image(img)
	var disc := MeshInstance3D.new()
	_contact_shadow = disc
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.76, 0.76)
	disc.mesh = quad
	disc.position = Vector3(0.0, 0.014, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_texture = tex
	disc.material_override = smat
	add_child(disc)


func set_first_person_mode(is_fpp: bool) -> void:
	_is_fpp = is_fpp
	if _char_mesh:
		_char_mesh.visible = not is_fpp
	if _contact_shadow:
		_contact_shadow.visible = not is_fpp
	if _hammer_pivot:
		_hammer_pivot.visible = _has_hammer and not is_fpp
	if _flashlight_pivot:
		_flashlight_pivot.visible = _flashlight_on and not is_fpp
	if _flashlight_spot:
		_flashlight_spot.visible = _flashlight_on and not is_fpp


func set_hammer_equipped(equipped: bool) -> void:
	_has_hammer = equipped
	if _hammer_pivot:
		_hammer_pivot.visible = equipped and not _is_fpp


func is_hammer_equipped() -> bool:
	return _has_hammer


func set_flashlight_active(active: bool) -> void:
	_flashlight_on = active
	if _flashlight_pivot:
		_flashlight_pivot.visible = active and not _is_fpp
	if _flashlight_spot:
		_flashlight_spot.visible = active and not _is_fpp
	if _flashlight_lens_mat:
		_flashlight_lens_mat.emission_energy_multiplier = 2.6 if active else 0.0


func get_flashlight_spot() -> SpotLight3D:
	return _flashlight_spot


func aim_flashlight_toward(world_target_dir: Vector3, pitch_rad: float) -> void:
	_look_pitch_rad = clampf(pitch_rad, deg_to_rad(-48.0), deg_to_rad(48.0))
	if not _flashlight_pivot or not _left_hand_attach or not _flashlight_on or _is_fpp:
		return
	if world_target_dir.length() < 0.01:
		return
	# Keep SpotLight3D strictly coaxial with the 3D flashlight lens (+Y of _flashlight_pivot),
	# and smoothly articulate the wrist gimbal within a believable ergonomic cone toward camera aim.
	var target_world := world_target_dir.normalized()
	var local_dir := (_left_hand_attach.global_transform.basis.inverse() * target_world).normalized()
	# In _flashlight_pivot, beam axis is +Y; construct desired basis whose +Y aligns with local_dir
	var neutral_y := _flashlight_neutral_basis.y.normalized()
	var clamped_dir := neutral_y.slerp(local_dir, 0.85)
	var max_angle := deg_to_rad(28.0)
	var ang := neutral_y.angle_to(clamped_dir)
	if ang > max_angle and ang > 0.001:
		clamped_dir = neutral_y.slerp(clamped_dir, max_angle / ang).normalized()
	var up_ref := _flashlight_neutral_basis.z.normalized()
	if absf(clamped_dir.dot(up_ref)) > 0.96:
		up_ref = _flashlight_neutral_basis.x.normalized()
	var right_ax := clamped_dir.cross(up_ref).normalized()
	var fwd_z := right_ax.cross(clamped_dir).normalized()
	_flashlight_pivot.transform.basis = Basis(right_ax, clamped_dir, fwd_z).orthonormalized()
	if _flashlight_spot:
		_flashlight_spot.position = Vector3(0.0, 12.8, 0.0)
		_flashlight_spot.rotation_degrees = Vector3(90.0, 0.0, 0.0)


func set_look_offsets(pitch_rad: float, yaw_offset_rad: float) -> void:
	_look_pitch_rad = clampf(pitch_rad, deg_to_rad(-45.0), deg_to_rad(45.0))
	_look_yaw_offset_rad = clampf(yaw_offset_rad, deg_to_rad(-36.0), deg_to_rad(36.0))


func play_clip(clip_name: String, force_restart: bool = false, _blend: float = 0.14, speed: float = 1.0) -> bool:
	var mapped := _resolve_clip_name(clip_name)
	if not _anim_player or not _anim_player.has_animation(mapped):
		return false
	_last_clip_name = mapped
	if _state_machine:
		if mapped == "Death":
			_travel_state("Death")
		elif mapped == "Block_Hold" or mapped == "Block":
			_travel_state("Block")
		elif mapped == "Hammer_Ready":
			_travel_state("HammerReady")
		elif mapped.begins_with("Combat_") or mapped == "Fight Idle":
			_travel_state("Combat")
		else:
			_travel_state("Exploration")
	if _anim_tree:
		_anim_tree.set("parameters/LocomotionScale/scale", speed)
		if force_restart:
			_anim_tree.advance(0.0)
	return true


func play_action(clip_name: String, duration_override: float = -1.0, speed: float = 1.0) -> void:
	if _is_dead:
		return
	var mapped := _resolve_clip_name(clip_name)
	if not _anim_player or not _anim_player.has_animation(mapped):
		return
	_last_clip_name = mapped
	if _anim_tree:
		_anim_tree.set("parameters/ActionPicker/transition_request", mapped)
		_anim_tree.advance(0.0)
		_anim_tree.set("parameters/ActionOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		_anim_tree.advance(0.0)
	var clip_len := _anim_player.get_animation(mapped).length / maxf(speed, 0.1)
	_is_action_locked = true
	_action_timer = duration_override if duration_override > 0.0 else clip_len


func play_hit_reaction() -> void:
	play_action("Hit Reaction", 0.36, 1.8)


func play_death() -> void:
	_is_dead = true
	_is_action_locked = true
	if _anim_tree:
		_anim_tree.set("parameters/ActionOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_travel_state("Death")
	if _anim_tree:
		_anim_tree.advance(0.016)


func revive() -> void:
	_is_dead = false
	_is_action_locked = false
	_action_timer = 0.0
	if _anim_tree:
		_anim_tree.set("parameters/ActionOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_travel_state("Combat")
	if _anim_tree:
		_anim_tree.advance(0.016)


func get_available_animations() -> PackedStringArray:
	if _anim_player:
		return _anim_player.get_animation_list()
	return PackedStringArray()


func get_current_state_info() -> Dictionary:
	return {
		"state": _last_sm_state,
		"clip": _last_clip_name,
		"action_locked": _is_action_locked,
		"blend": _smoothed_move_blend,
		"flashlight_blend": _fl_arm_blend,
		"is_dead": _is_dead,
	}


func update_state(local_move: Vector2, is_combat: bool, is_blocking: bool, delta: float, ground_speed_norm: float = -1.0) -> void:
	if _is_dead:
		if _anim_tree:
			_anim_tree.advance(delta)
		return

	var target_fl_blend := 1.0 if (_flashlight_on and not _is_action_locked and not is_combat and not _is_fpp) else 0.0
	_fl_arm_blend = lerpf(_fl_arm_blend, target_fl_blend, clampf(delta * 9.0, 0.0, 1.0))

	if _is_action_locked:
		_action_timer -= delta
		if _action_timer <= 0.0:
			_is_action_locked = false
	else:
		if is_blocking and is_combat:
			_travel_state("Block")
			_last_clip_name = "Block_Hold"
		elif is_combat:
			_travel_state("Combat")
			var target_c := Vector2(clampf(local_move.x, -1.0, 1.0), clampf(-local_move.y, -1.0, 1.0))
			_smoothed_move_blend = _smoothed_move_blend.lerp(target_c, clampf(delta * 11.0, 0.0, 1.0))
			_anim_tree.set("parameters/StateMachine/Combat/blend_position", _smoothed_move_blend)
			_last_clip_name = "Combat_Idle" if target_c.length() < 0.1 else "Combat_Move"
		elif _has_hammer and local_move.length() <= 0.12:
			_travel_state("HammerReady")
			_last_clip_name = "Hammer_Ready"
		else:
			_travel_state("Exploration")
			# Note: PlayerController passes local_move.y < 0 for forward, > 0 for backward.
			# BlendSpace2D uses +Y forward (Walk=0.45, Jog=0.90, Sprint=1.40) and -Y backward (-0.60).
			var target_e := Vector2(clampf(local_move.x, -1.0, 1.0), clampf(-local_move.y, -1.0, 1.5))
			_smoothed_move_blend = _smoothed_move_blend.lerp(target_e, clampf(delta * 10.5, 0.0, 1.0))
			_anim_tree.set("parameters/StateMachine/Exploration/blend_position", _smoothed_move_blend)

			var b_len := _smoothed_move_blend.length()
			if b_len < 0.08:
				_last_clip_name = "Idle"
			elif _smoothed_move_blend.y < -0.25:
				_last_clip_name = "Walk_Back"
			elif absf(_smoothed_move_blend.x) > absf(_smoothed_move_blend.y) * 1.15:
				_last_clip_name = "Strafe_Left" if _smoothed_move_blend.x < 0.0 else "Strafe_Right"
			elif _smoothed_move_blend.y > 1.12:
				_last_clip_name = "Sprint_Fwd"
			elif _smoothed_move_blend.y > 0.64:
				_last_clip_name = "Jog_Fwd"
			else:
				_last_clip_name = "Walk_Fwd"

		# Match cycle cadence smoothly to actual ground speed to prevent foot sliding
		var ts_val := 1.0
		if ground_speed_norm >= 0.0 and local_move.length() > 0.08:
			ts_val = clampf(0.84 + ground_speed_norm * 0.24, 0.78, 1.24)
		_anim_tree.set("parameters/LocomotionScale/scale", ts_val)

	_anim_tree.set("parameters/FlashlightMask/blend_amount", _fl_arm_blend)
	_anim_tree.advance(delta)
	_apply_post_tree_aim_layers()


func _travel_state(state_name: String) -> void:
	if not _state_machine:
		return
	if _last_sm_state != state_name:
		_last_sm_state = state_name
		_state_machine.travel(state_name)


func _resolve_clip_name(clip_name: String) -> String:
	match clip_name:
		"Walk":
			return "Walk_Fwd" if _anim_player.has_animation("Walk_Fwd") else "Walk"
		"Run":
			return "Jog_Fwd" if _anim_player.has_animation("Jog_Fwd") else "Run"
		"Walk Backward":
			return "Walk_Back" if _anim_player.has_animation("Walk_Back") else "Walk Backward"
		"Fight Idle":
			return "Combat_Idle" if _anim_player.has_animation("Combat_Idle") else "Fight Idle"
		"Punch":
			return "Punch_Cross" if _anim_player.has_animation("Punch_Cross") else "Punch"
		"Punch_Left":
			return "Punch_Jab" if _anim_player.has_animation("Punch_Jab") else "Punch_Left"
		"Kick":
			return "Kick_Front" if _anim_player.has_animation("Kick_Front") else "Kick"
		"Block":
			return "Block_Hold" if _anim_player.has_animation("Block_Hold") else "Block"
	return clip_name


func _apply_post_tree_aim_layers() -> void:
	if not _skeleton:
		return
	# 1. Natural damped head look-tracking toward camera pitch & yaw offset
	if _head_bone_idx >= 0 and not _is_action_locked:
		var base_hq := _skeleton.get_bone_pose_rotation(_head_bone_idx)
		var look_q := Quaternion.from_euler(Vector3(-_look_pitch_rad * 0.42, _look_yaw_offset_rad * 0.48, 0.0))
		_skeleton.set_bone_pose_rotation(_head_bone_idx, (base_hq * look_q).normalized())

	# 2. Pitch-tracked LeftArm elevation when aiming lit flashlight cleanly on top of AnimationTree upper-body mask
	if _fl_arm_blend > 0.02 and _left_arm_idx >= 0:
		var la_q := _skeleton.get_bone_pose_rotation(_left_arm_idx)
		var pitch_offset := clampf(_look_pitch_rad * 0.68, deg_to_rad(-34.0), deg_to_rad(34.0))
		var yaw_offset := clampf(_look_yaw_offset_rad * 0.40, deg_to_rad(-18.0), deg_to_rad(18.0))
		var aim_q := (la_q * Quaternion.from_euler(Vector3(pitch_offset, yaw_offset, 0.0))).normalized()
		_skeleton.set_bone_pose_rotation(_left_arm_idx, la_q.slerp(aim_q, _fl_arm_blend))
