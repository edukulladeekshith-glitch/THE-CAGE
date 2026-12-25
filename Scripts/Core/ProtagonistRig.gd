extends Node3D

const SURVIVOR_GLB: PackedScene = preload("res://Assets/Models/Protagonist/survivor_protagonist.glb")
const HAMMER_GLB: PackedScene = preload("res://Assets/Models/Tools/claw_hammer.glb")
const FLASHLIGHT_GLB: PackedScene = preload("res://Assets/Models/Tools/camping_flashlight.glb")
# Lazy-loaded so the game still loads when spear.glb asset is not yet provided.
const SPEAR_PATH: String = "res://Assets/Models/Tools/spear.glb"
var _spear_glb: PackedScene = null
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
var _spear_pivot: Node3D
var _flashlight_pivot: Node3D
var _flashlight_spot: SpotLight3D
var _flashlight_lens_mat: StandardMaterial3D

var _has_hammer: bool = false
var _has_spear: bool = false
var _has_bow: bool = false
var _bow_aiming: bool = false
var _bow_draw: float = 0.0
var _bow_arrow_nocked: bool = false
var _bow_aim_blend: float = 0.0
var _bow_release_timer: float = 0.0
var _bow_prepare_timer: float = 0.0
var _spear_throw_timer: float = 0.0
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
var _spine02_idx: int = -1
var _left_arm_idx: int = -1
var _left_forearm_idx: int = -1
var _right_arm_idx: int = -1
var _right_forearm_idx: int = -1
var _flashlight_neutral_basis: Basis = Basis.IDENTITY
var _pre_override_pose_rotations: Dictionary = {}

var _bow_pivot: Node3D
var _bow_string_top: MeshInstance3D
var _bow_string_bot: MeshInstance3D
var _bow_nocked_arrow: Node3D
var _bow_nock_marker: Node3D

var _c6_weapon_pivot: Node3D
var _c6_baton_node: Node3D
var _c6_pistol_node: Node3D
var _c6_shotgun_node: Node3D
var _c6_weapon_id: String = "none"
var _c6_aiming: bool = false
var _c6_recoil: float = 0.0
var _crouch_factor: float = 0.0

static var _cached_fist_mesh: ArrayMesh = null


func _ready() -> void:
	_build_rig()


func _build_rig() -> void:
	_model_root = SURVIVOR_GLB.instantiate() as Node3D
	# Imported GLB faces +Z; rotate PI so character faces Godot local forward (-Z)
	_model_root.rotation.y = PI
	add_child(_model_root)

	_skeleton = _model_root.find_child("*Skeleton3D*", true, false) as Skeleton3D
	_apply_survivalist_materials()
	_install_fist_blend_shapes()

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
		_spine02_idx = _skeleton.find_bone("Spine02")
		_left_arm_idx = _skeleton.find_bone("LeftArm")
		_left_forearm_idx = _skeleton.find_bone("LeftForeArm")
		_right_arm_idx = _skeleton.find_bone("RightArm")
		_right_forearm_idx = _skeleton.find_bone("RightForeArm")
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
	hammer_node.animation = &"Hammer_Ready" if _anim_player.has_animation("Hammer_Ready") else &"Idle"
	sm.add_node("HammerReady", hammer_node, Vector2(360, 120))

	var spear_node := AnimationNodeAnimation.new()
	spear_node.animation = &"Spear_Hold" if _anim_player.has_animation("Spear_Hold") else &"Idle"
	sm.add_node("SpearReady", spear_node, Vector2(360, 0))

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
	_add_sm_xfade(sm, "Exploration", "SpearReady", 0.15)
	_add_sm_xfade(sm, "SpearReady", "Exploration", 0.15)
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
		"Punch_Jab", "Punch_Cross", "Punch_Combo_Cross", "Punch_Hook", "Punch_Uppercut", "Double_Punch",
		"Kick_Front", "Kick_Roundhouse",
		"Dodge_Left", "Dodge_Right", "Dodge_Back",
		"Hammer_Swing", "Pick Up", "Hit Reaction", "Look Around",
		"Spear_Throw",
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


func _create_fallback_spear_visual() -> Node3D:
	# Meter-scale shaft built in cm inside Skeleton3D/Armature (scale 100x visual -> 185cm length)
	var root := Node3D.new()
	root.name = "Spear"
	var shaft := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.6
	cyl.bottom_radius = 1.8
	cyl.height = 175.0
	cyl.radial_segments = 10
	shaft.mesh = cyl
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color("#3D2B1F")
	smat.roughness = 0.78
	shaft.material_override = smat
	root.add_child(shaft)

	var tip := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 3.2
	cone.height = 24.0
	cone.radial_segments = 12
	tip.mesh = cone
	tip.position = Vector3(0.0, 99.5, 0.0)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color("#8C969E")
	tmat.metallic = 0.85
	tmat.roughness = 0.36
	tip.material_override = tmat
	root.add_child(tip)
	return root


func _install_fist_blend_shapes() -> void:
	if not _char_mesh or not _skeleton:
		return
	if _cached_fist_mesh == null:
		var src := _char_mesh.mesh as ArrayMesh
		if src == null or src.get_surface_count() == 0:
			return
		_cached_fist_mesh = _build_fist_blend_shape_mesh(src, _skeleton)
	if _cached_fist_mesh:
		_char_mesh.mesh = _cached_fist_mesh
		_char_mesh.set("blend_shapes/LeftFist", 0.0)
		_char_mesh.set("blend_shapes/RightFist", 0.0)


func _build_fist_blend_shape_mesh(src: ArrayMesh, skel: Skeleton3D) -> ArrayMesh:
	var arm_node := skel.get_parent() as Node3D
	var arm_scale: float = arm_node.scale.x if arm_node else 1.0
	var base_arrays := src.surface_get_arrays(0)
	var base_verts: PackedVector3Array = base_arrays[Mesh.ARRAY_VERTEX]
	var base_norms: PackedVector3Array = base_arrays[Mesh.ARRAY_NORMAL]
	var has_tangent: bool = base_arrays[Mesh.ARRAY_TANGENT] != null
	var base_tangents: PackedFloat32Array = base_arrays[Mesh.ARRAY_TANGENT] if has_tangent else PackedFloat32Array()

	var mdt := MeshDataTool.new()
	mdt.create_from_surface(src, 0)

	var bs_arrays_list: Array[Array] = []
	for side in ["LeftHand", "RightHand"]:
		var bidx := skel.find_bone(side)
		if bidx < 0:
			return src
		var g := skel.get_bone_global_rest(bidx)
		var xf := Transform3D(g.basis, g.origin * arm_scale)
		var xf_inv := xf.affine_inverse()
		var sgn := 1.0 if side == "LeftHand" else -1.0

		var palm_world := Vector3(-1.0, 0.0, 0.0) if side == "LeftHand" else Vector3(1.0, 0.0, 0.0)
		var palm_local := xf_inv.basis * palm_world
		palm_local.y = 0.0
		var palm_dir := palm_local.normalized()

		var fwd_local := xf_inv.basis * Vector3(0.0, 0.0, 1.0)
		fwd_local.y = 0.0
		var fwd_dir := fwd_local.normalized()

		var curl_axis := Vector3(0.0, 1.0, 0.0).cross(palm_dir).normalized()
		var sweep_axis := Vector3(0.0, 1.0, 0.0).cross(-fwd_dir).normalized()

		var u_sum := 0.0
		var u_cnt := 0
		var t_base_sum := Vector3.ZERO
		var t_base_cnt := 0
		for i in range(mdt.get_vertex_count()):
			var b_chk := mdt.get_vertex_bones(i)
			var w_chk := mdt.get_vertex_weights(i)
			var hw := 0.0
			for k in range(4):
				if b_chk[k] == bidx:
					hw += w_chk[k]
			if hw < 0.5:
				continue
			var p_chk: Vector3 = xf_inv * base_verts[i]
			if p_chk.y >= 0.11 and p_chk.y <= 0.135 and p_chk.x * sgn <= 0.025:
				u_sum += p_chk.dot(palm_dir)
				u_cnt += 1
			if p_chk.y >= 0.110 and p_chk.y <= 0.132 and p_chk.x * sgn >= 0.032:
				t_base_sum += p_chk
				t_base_cnt += 1
		var u_center := u_sum / maxf(float(u_cnt), 1.0)
		var thumb_mcp := t_base_sum / maxf(float(t_base_cnt), 1.0)

		var target_verts := base_verts.duplicate()
		var target_norms := base_norms.duplicate()
		var target_tangents := base_tangents.duplicate()

		for i in range(base_verts.size()):
			var b := mdt.get_vertex_bones(i)
			var w := mdt.get_vertex_weights(i)
			var hw := 0.0
			for k in range(4):
				if b[k] == bidx:
					hw += w[k]
			if hw < 0.05:
				continue

			var p: Vector3 = xf_inv * base_verts[i]
			if p.y < 0.075:
				continue
			var n: Vector3 = (xf_inv.basis * base_norms[i]).normalized()
			var p_new := p
			var n_new := n

			var thumb_w := 0.0
			if p.y >= 0.082:
				var x_thresh := 0.027 if p.y >= 0.120 else lerpf(0.040, 0.027, clampf((p.y - 0.082) / 0.038, 0.0, 1.0))
				thumb_w = smoothstep(x_thresh - 0.005, x_thresh + 0.006, p.x * sgn)
				if p.y < 0.120:
					thumb_w *= smoothstep(-0.010, 0.018, p.z)
			var finger_w := 1.0 - thumb_w

			# 4-finger kinematic 3-joint curl into palm
			if finger_w > 0.001 and p.y > 0.106:
				var v_across := p.dot(fwd_dir)
				var y_mcp := 0.124 + clampf((0.03 - absf(v_across - 0.025)) * 0.10, -0.005, 0.005)
				var y_pip := y_mcp + 0.041
				var y_dip := y_pip + 0.031

				var piv_mcp := Vector3(0.0, y_mcp, 0.0) + palm_dir * (u_center + 0.004) + fwd_dir * v_across
				var piv_pip := Vector3(0.0, y_pip, 0.0) + palm_dir * (u_center + 0.002) + fwd_dir * v_across
				var piv_dip := Vector3(0.0, y_dip, 0.0) + palm_dir * u_center + fwd_dir * v_across

				var pf := p
				var nf := n
				var w1 := smoothstep(y_mcp - 0.015, y_mcp + 0.014, p.y)
				if w1 > 0.0:
					var q1 := Quaternion(curl_axis, deg_to_rad(85.0) * w1)
					pf = piv_mcp + q1 * (pf - piv_mcp)
					piv_pip = piv_mcp + q1 * (piv_pip - piv_mcp)
					piv_dip = piv_mcp + q1 * (piv_dip - piv_mcp)
					nf = q1 * nf

				var w2 := smoothstep(y_pip - 0.012, y_pip + 0.011, p.y)
				if w2 > 0.0:
					var q2 := Quaternion(curl_axis, deg_to_rad(98.0) * w2)
					pf = piv_pip + q2 * (pf - piv_pip)
					piv_dip = piv_pip + q2 * (piv_dip - piv_pip)
					nf = q2 * nf

				var w3 := smoothstep(y_dip - 0.010, y_dip + 0.010, p.y)
				if w3 > 0.0:
					var q3 := Quaternion(curl_axis, deg_to_rad(56.0) * w3)
					pf = piv_dip + q3 * (pf - piv_dip)
					nf = q3 * nf

				var tip_tuck := smoothstep(0.185, 0.235, p.y)
				pf += palm_dir * (0.004 * tip_tuck) + Vector3(0.0, -0.005 * tip_tuck, 0.0)
				p_new = p_new.lerp(pf, finger_w)
				n_new = n_new.slerp(nf.normalized(), finger_w)

			# Thumb folds cleanly outside curled index and middle fingers
			if thumb_w > 0.001 and p.y > 0.082:
				var pt := p
				var nt := n
				var piv_t1 := thumb_mcp - Vector3(0.0, 0.012, 0.0)
				var piv_t2 := thumb_mcp + Vector3(0.0, 0.030, 0.0)

				var wt1 := smoothstep(piv_t1.y - 0.020, piv_t1.y + 0.016, p.y)
				if wt1 > 0.0:
					var q_across := Quaternion(sweep_axis, deg_to_rad(78.0) * wt1)
					var q_fwd := Quaternion(curl_axis, deg_to_rad(16.0) * wt1)
					var q_t1 := (q_across * q_fwd).normalized()
					pt = piv_t1 + q_t1 * (pt - piv_t1)
					piv_t2 = piv_t1 + q_t1 * (piv_t2 - piv_t1)
					nt = q_t1 * nt
					pt += palm_dir * (0.010 * wt1)

				var wt2 := smoothstep(0.136, 0.166, p.y)
				if wt2 > 0.0:
					var q_t2 := (Quaternion(sweep_axis, deg_to_rad(24.0) * wt2) * Quaternion(curl_axis, deg_to_rad(-24.0) * wt2)).normalized()
					pt = piv_t2 + q_t2 * (pt - piv_t2)
					nt = q_t2 * nt

				p_new = p_new.lerp(pt, thumb_w)
				n_new = n_new.slerp(nt.normalized(), thumb_w)

			var v_world_new := base_verts[i].lerp(xf * p_new, hw)
			var n_world_new := base_norms[i].slerp((xf.basis * n_new.normalized()).normalized(), hw).normalized()
			target_verts[i] = v_world_new
			target_norms[i] = n_world_new
			if has_tangent:
				var n0 := base_norms[i].normalized()
				var rot_n := Quaternion(n0, n_world_new)
				var t0 := Vector3(base_tangents[i * 4], base_tangents[i * 4 + 1], base_tangents[i * 4 + 2])
				var t1 := (rot_n * t0).normalized()
				target_tangents[i * 4] = t1.x
				target_tangents[i * 4 + 1] = t1.y
				target_tangents[i * 4 + 2] = t1.z

		var shape_arr := []
		shape_arr.resize(Mesh.ARRAY_MAX)
		shape_arr[Mesh.ARRAY_VERTEX] = target_verts
		shape_arr[Mesh.ARRAY_NORMAL] = target_norms
		if has_tangent:
			shape_arr[Mesh.ARRAY_TANGENT] = target_tangents
		bs_arrays_list.append(shape_arr)

	var out_mesh := ArrayMesh.new()
	out_mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	out_mesh.add_blend_shape("LeftFist")
	out_mesh.add_blend_shape("RightFist")
	out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, base_arrays, bs_arrays_list)
	out_mesh.surface_set_material(0, src.surface_get_material(0))
	return out_mesh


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

	_spear_pivot = Node3D.new()
	_spear_pivot.name = "SpearMount"
	# Seated in RightHand palm, aligned for throwing grip
	_spear_pivot.position = Vector3(-1.2, 9.0, 2.0)
	_spear_pivot.rotation_degrees = Vector3(-80.0, 175.0, 10.0)
	_right_hand_attach.add_child(_spear_pivot)

	if ResourceLoader.exists(SPEAR_PATH):
		_spear_glb = load(SPEAR_PATH) as PackedScene
	if _spear_glb:
		var spear_model := _spear_glb.instantiate() as Node3D
		spear_model.name = "Spear"
		spear_model.scale = Vector3(12.0, 12.0, 12.0)
		spear_model.position = Vector3(0.0, 5.0, 0.0)
		_spear_pivot.add_child(spear_model)
	else:
		_spear_pivot.add_child(_create_fallback_spear_visual())
	_spear_pivot.visible = _has_spear

	_left_hand_attach = BoneAttachment3D.new()
	_left_hand_attach.name = "LeftHandAttachment"
	_left_hand_attach.bone_name = "LeftHand"
	_skeleton.add_child(_left_hand_attach)

	_mount_cage06_weapons()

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

	_mount_bow_visual()


func _mount_bow_visual() -> void:
	if not _left_hand_attach:
		return
	_bow_pivot = Node3D.new()
	_bow_pivot.name = "BowMount"
	# Bow held vertically in LeftHand palm (Skeleton3D uses cm scale)
	_bow_pivot.position = Vector3(-1.8, 10.5, 2.2)
	_bow_pivot.rotation_degrees = Vector3(12.0, 6.0, 86.0)
	_left_hand_attach.add_child(_bow_pivot)

	var limb_mat := StandardMaterial3D.new()
	limb_mat.albedo_color = Color(0.29, 0.19, 0.11)
	limb_mat.roughness = 0.72
	limb_mat.metallic = 0.08

	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.14, 0.10, 0.08)
	grip_mat.roughness = 0.85

	var grip := MeshInstance3D.new()
	var grip_cyl := CylinderMesh.new()
	grip_cyl.top_radius = 1.9
	grip_cyl.bottom_radius = 1.9
	grip_cyl.height = 18.0
	grip_cyl.radial_segments = 10
	grip.mesh = grip_cyl
	grip.material_override = grip_mat
	_bow_pivot.add_child(grip)

	# Upper and lower recurve bow limbs curving continuously backward toward -Z in BowMount space
	# (Grip spans y = -8.5..+8.5; +X rotation tilts +Y toward +Z, so upper limb needs negative X rot)
	for sgn in [-1.0, 1.0]:
		var a1 := deg_to_rad(18.0)
		var l1 := 26.0
		var p0 := Vector3(0.0, sgn * 8.5, 0.0)
		var p1 := p0 + Vector3(0.0, sgn * cos(a1), -sin(a1)) * l1
		var seg1 := MeshInstance3D.new()
		var c1 := CylinderMesh.new()
		c1.top_radius = 1.15 if sgn > 0.0 else 1.6
		c1.bottom_radius = 1.6 if sgn > 0.0 else 1.15
		c1.height = l1
		c1.radial_segments = 10
		seg1.mesh = c1
		seg1.position = (p0 + p1) * 0.5
		seg1.rotation_degrees = Vector3(-sgn * 18.0, 0.0, 0.0)
		seg1.material_override = limb_mat
		_bow_pivot.add_child(seg1)

		var a2 := deg_to_rad(32.0)
		var l2 := 22.0
		var p2 := p1 + Vector3(0.0, sgn * cos(a2), -sin(a2)) * l2
		var seg2 := MeshInstance3D.new()
		var c2 := CylinderMesh.new()
		c2.top_radius = 0.75 if sgn > 0.0 else 1.15
		c2.bottom_radius = 1.15 if sgn > 0.0 else 0.75
		c2.height = l2
		c2.radial_segments = 8
		seg2.mesh = c2
		seg2.position = (p1 + p2) * 0.5
		seg2.rotation_degrees = Vector3(-sgn * 32.0, 0.0, 0.0)
		seg2.material_override = limb_mat
		_bow_pivot.add_child(seg2)

	var str_mat := StandardMaterial3D.new()
	str_mat.albedo_color = Color(0.84, 0.80, 0.72)
	str_mat.roughness = 0.55

	_bow_string_top = MeshInstance3D.new()
	var st_mesh := CylinderMesh.new()
	st_mesh.top_radius = 0.3
	st_mesh.bottom_radius = 0.3
	st_mesh.height = 1.0
	st_mesh.radial_segments = 6
	_bow_string_top.mesh = st_mesh
	_bow_string_top.material_override = str_mat
	_bow_pivot.add_child(_bow_string_top)

	_bow_string_bot = MeshInstance3D.new()
	_bow_string_bot.mesh = st_mesh.duplicate()
	_bow_string_bot.material_override = str_mat
	_bow_pivot.add_child(_bow_string_bot)

	_bow_nock_marker = Node3D.new()
	_bow_nock_marker.name = "ArrowNockMarker"
	_bow_nock_marker.position = Vector3(-2.2, 3.5, -19.69)
	_bow_pivot.add_child(_bow_nock_marker)

	_bow_nocked_arrow = Node3D.new()
	_bow_nocked_arrow.name = "KnockedArrow"
	var ash := MeshInstance3D.new()
	var ac := CylinderMesh.new()
	ac.top_radius = 0.55
	ac.bottom_radius = 0.55
	ac.height = 74.0
	ac.radial_segments = 8
	ash.mesh = ac
	ash.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	ash.position = Vector3(0.0, 0.0, 37.0)
	ash.material_override = limb_mat
	_bow_nocked_arrow.add_child(ash)

	var ahead := MeshInstance3D.new()
	var ah := CylinderMesh.new()
	ah.top_radius = 0.0
	ah.bottom_radius = 1.4
	ah.height = 8.0
	ah.radial_segments = 8
	ahead.mesh = ah
	ahead.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	ahead.position = Vector3(0.0, 0.0, 77.0)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.68, 0.72, 0.76)
	hmat.metallic = 0.85
	hmat.roughness = 0.32
	ahead.material_override = hmat
	_bow_nocked_arrow.add_child(ahead)

	var fletch := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(3.2, 0.25, 10.0)
	fletch.mesh = fm
	fletch.position = Vector3(0.0, 0.0, 5.5)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.75, 0.22, 0.18)
	fmat.roughness = 0.65
	fletch.material_override = fmat
	_bow_nocked_arrow.add_child(fletch)

	_bow_nock_marker.add_child(_bow_nocked_arrow)
	_bow_pivot.visible = false
	_update_bow_visual_pose()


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
	if _spear_pivot:
		_spear_pivot.visible = _has_spear and not is_fpp
	if _bow_pivot:
		_bow_pivot.visible = _has_bow and not is_fpp
	if _flashlight_pivot:
		_flashlight_pivot.visible = _flashlight_on and not is_fpp
	if _flashlight_spot:
		_flashlight_spot.visible = _flashlight_on and not is_fpp
	if _c6_weapon_pivot:
		_c6_weapon_pivot.visible = _c6_weapon_id != "none" and not is_fpp


func _mount_cage06_weapons() -> void:
	if not _right_hand_attach:
		return
	_c6_weapon_pivot = Node3D.new()
	_c6_weapon_pivot.name = "Cage06WeaponMount"
	_c6_weapon_pivot.position = Vector3(-1.2, 9.6, 2.0)
	_c6_weapon_pivot.rotation_degrees = Vector3(-86.0, 180.0, 0.0)
	_right_hand_attach.add_child(_c6_weapon_pivot)

	var metal_dark := StandardMaterial3D.new()
	metal_dark.albedo_color = Color(0.16, 0.18, 0.21)
	metal_dark.metallic = 0.85
	metal_dark.roughness = 0.34

	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.10, 0.10, 0.12)
	grip_mat.roughness = 0.82

	var shock_mat := StandardMaterial3D.new()
	shock_mat.albedo_color = Color(0.28, 0.78, 0.96)
	shock_mat.emission_enabled = true
	shock_mat.emission = Color(0.22, 0.80, 1.0)
	shock_mat.emission_energy_multiplier = 2.0

	# 1. Tactical Shock Baton
	_c6_baton_node = Node3D.new()
	var b_shaft := MeshInstance3D.new()
	var bc := CylinderMesh.new(); bc.top_radius = 1.4; bc.bottom_radius = 1.6; bc.height = 54.0; bc.radial_segments = 10
	b_shaft.mesh = bc; b_shaft.position = Vector3(0.0, 22.0, 0.0); b_shaft.material_override = metal_dark
	_c6_baton_node.add_child(b_shaft)
	var b_tip := MeshInstance3D.new()
	var btc := CylinderMesh.new(); btc.top_radius = 1.9; btc.bottom_radius = 1.7; btc.height = 9.0; btc.radial_segments = 10
	b_tip.mesh = btc; b_tip.position = Vector3(0.0, 48.0, 0.0); b_tip.material_override = shock_mat
	_c6_baton_node.add_child(b_tip)
	_c6_weapon_pivot.add_child(_c6_baton_node)

	# 2. Security 9mm Pistol
	_c6_pistol_node = Node3D.new()
	var p_grip := MeshInstance3D.new()
	var pgm := BoxMesh.new(); pgm.size = Vector3(2.8, 10.5, 4.2)
	p_grip.mesh = pgm; p_grip.position = Vector3(0.0, 2.0, 0.0); p_grip.material_override = grip_mat
	_c6_pistol_node.add_child(p_grip)
	var p_slide := MeshInstance3D.new()
	var psm := BoxMesh.new(); psm.size = Vector3(3.0, 3.6, 20.0)
	p_slide.mesh = psm; p_slide.position = Vector3(0.0, 7.6, -7.2); p_slide.material_override = metal_dark
	_c6_pistol_node.add_child(p_slide)
	_c6_pistol_node.rotation_degrees = Vector3(86.0, 0.0, 0.0)
	_c6_weapon_pivot.add_child(_c6_pistol_node)

	# 3. Containment Combat Shotgun
	_c6_shotgun_node = Node3D.new()
	var s_recv := MeshInstance3D.new()
	var srm := BoxMesh.new(); srm.size = Vector3(3.8, 5.2, 24.0)
	s_recv.mesh = srm; s_recv.position = Vector3(0.0, 5.0, -4.0); s_recv.material_override = metal_dark
	_c6_shotgun_node.add_child(s_recv)
	var s_brl := MeshInstance3D.new()
	var sbm := CylinderMesh.new(); sbm.top_radius = 1.3; sbm.bottom_radius = 1.3; sbm.height = 46.0; sbm.radial_segments = 10
	s_brl.mesh = sbm; s_brl.rotation_degrees = Vector3(90.0, 0.0, 0.0); s_brl.position = Vector3(0.0, 6.2, -34.0); s_brl.material_override = metal_dark
	_c6_shotgun_node.add_child(s_brl)
	var s_pump := MeshInstance3D.new()
	var spm := BoxMesh.new(); spm.size = Vector3(4.2, 4.2, 16.0)
	s_pump.mesh = spm; s_pump.position = Vector3(0.0, 3.6, -28.0); s_pump.material_override = grip_mat
	_c6_shotgun_node.add_child(s_pump)
	_c6_shotgun_node.rotation_degrees = Vector3(86.0, 0.0, 0.0)
	_c6_weapon_pivot.add_child(_c6_shotgun_node)

	_c6_weapon_pivot.visible = false


func set_cage06_weapon(w_id: String, aiming: bool = false, recoil: float = 0.0) -> void:
	_c6_weapon_id = w_id
	_c6_aiming = aiming
	_c6_recoil = clampf(recoil, 0.0, 1.0)
	if _c6_weapon_pivot:
		_c6_weapon_pivot.visible = w_id != "none" and not _is_fpp
	if _c6_baton_node:
		_c6_baton_node.visible = (w_id == "baton")
	if _c6_pistol_node:
		_c6_pistol_node.visible = (w_id == "pistol")
	if _c6_shotgun_node:
		_c6_shotgun_node.visible = (w_id == "shotgun")


func set_crouch_factor(c: float) -> void:
	_crouch_factor = clampf(c, 0.0, 1.0)
	if _model_root:
		_model_root.position.y = lerpf(0.0, -0.34, _crouch_factor)


func set_hammer_equipped(equipped: bool) -> void:
	_has_hammer = equipped
	if _hammer_pivot:
		_hammer_pivot.visible = equipped and not _is_fpp


func is_hammer_equipped() -> bool:
	return _has_hammer


func set_spear_equipped(equipped: bool) -> void:
	_has_spear = equipped
	if _spear_pivot:
		_spear_pivot.visible = equipped and not _is_fpp


func is_spear_equipped() -> bool:
	return _has_spear


func set_bow_state(equipped: bool, aiming: bool = false, draw_amount: float = 0.0, arrow_nocked: bool = false) -> void:
	_has_bow = equipped
	_bow_aiming = equipped and aiming
	_bow_draw = clampf(draw_amount, 0.0, 1.0) if equipped else 0.0
	_bow_arrow_nocked = equipped and arrow_nocked
	if _bow_pivot:
		_bow_pivot.visible = equipped and not _is_fpp
	_update_bow_visual_pose()


func play_bow_release() -> void:
	_bow_release_timer = 0.28


func play_bow_prepare() -> void:
	_bow_prepare_timer = 0.34


func get_bow_muzzle_global_transform() -> Transform3D:
	if _bow_nocked_arrow and is_instance_valid(_bow_nocked_arrow):
		return _bow_nocked_arrow.global_transform
	if _bow_pivot and is_instance_valid(_bow_pivot):
		return _bow_pivot.global_transform
	return global_transform


func _update_bow_visual_pose() -> void:
	if not _bow_pivot:
		return
	# Adjust arrow nock orientation: in BowMount local space, +Z points forward out of bow, -Z draws back
	var pull_cm: float = _bow_draw * 34.0
	var limb_flex_cm: float = _bow_draw * 2.2
	var nock_local := Vector3(-2.2, 3.5, -19.69 - pull_cm)
	if _bow_nock_marker:
		_bow_nock_marker.position = nock_local
	if _bow_nocked_arrow:
		var prep_show := (_bow_prepare_timer <= 0.0) or (_bow_prepare_timer < 0.20)
		_bow_nocked_arrow.visible = _has_bow and ((_bow_arrow_nocked and prep_show) or _bow_draw > 0.01)
	var top_tip := Vector3(0.0, 51.89 - limb_flex_cm * 0.4, -19.69 - limb_flex_cm)
	var bot_tip := Vector3(0.0, -51.89 + limb_flex_cm * 0.4, -19.69 - limb_flex_cm)
	_place_bowstring_seg(_bow_string_top, top_tip, nock_local)
	_place_bowstring_seg(_bow_string_bot, bot_tip, nock_local)

	# Keep bow strictly upright and pointed along character aim direction when raised or preparing
	if _has_bow and _bow_pivot.is_inside_tree() and _left_hand_attach:
		if _bow_aiming or _bow_draw > 0.01 or _bow_release_timer > 0.0 or _bow_prepare_timer > 0.0:
			var char_fwd := -global_transform.basis.z
			var pitch_q := Quaternion(global_transform.basis.x.normalized(), clampf(_look_pitch_rad, deg_to_rad(-42.0), deg_to_rad(42.0)))
			var aim_world := (pitch_q * char_fwd).normalized()
			var up_world := Vector3.UP
			var right_world := up_world.cross(aim_world)
			if right_world.length_squared() > 0.001:
				right_world = right_world.normalized()
				var ortho_up := aim_world.cross(right_world).normalized()
				var target_g_basis := Basis(right_world, ortho_up, aim_world).orthonormalized()
				var parent_g_basis := _left_hand_attach.global_basis.orthonormalized()
				_bow_pivot.transform.basis = (parent_g_basis.inverse() * target_g_basis).orthonormalized()
		else:
			# Relaxed upright-forward carry at left side so bow & arrow never point into ground
			var char_fwd := -global_transform.basis.z
			var carry_aim := (char_fwd + Vector3(0.0, 0.22, 0.0)).normalized()
			var right_world := Vector3.UP.cross(carry_aim).normalized()
			var ortho_up := carry_aim.cross(right_world).normalized()
			var target_g_basis := Basis(right_world, ortho_up, carry_aim).orthonormalized()
			var parent_g_basis := _left_hand_attach.global_basis.orthonormalized()
			_bow_pivot.transform.basis = (parent_g_basis.inverse() * target_g_basis).orthonormalized()


func _place_bowstring_seg(seg: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	if not seg:
		return
	var mid := (a + b) * 0.5
	var diff := b - a
	var length := maxf(diff.length(), 0.5)
	seg.position = mid
	seg.scale = Vector3(1.0, length, 1.0)
	var dir := diff / length
	var up := Vector3.UP
	var q := Quaternion(up, dir)
	seg.transform.basis = Basis(q) * Basis.from_scale(Vector3(1.0, length, 1.0))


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
		_restore_pre_override_poses()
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
		_restore_pre_override_poses()
		_anim_tree.set("parameters/ActionPicker/transition_request", mapped)
		_anim_tree.advance(0.0)
		_anim_tree.set("parameters/ActionOneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		_anim_tree.advance(0.0)
	var clip_len := _anim_player.get_animation(mapped).length / maxf(speed, 0.1)
	_is_action_locked = true
	_action_timer = duration_override if duration_override > 0.0 else clip_len


func play_spear_throw() -> void:
	if _anim_player and _anim_player.has_animation("Spear_Throw"):
		play_action("Spear_Throw", 0.6, 1.0)
	else:
		_spear_throw_timer = 0.42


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
	_restore_pre_override_poses()
	if _bow_release_timer > 0.0:
		_bow_release_timer = maxf(0.0, _bow_release_timer - delta)
	if _bow_prepare_timer > 0.0:
		_bow_prepare_timer = maxf(0.0, _bow_prepare_timer - delta)
	if _spear_throw_timer > 0.0:
		_spear_throw_timer = maxf(0.0, _spear_throw_timer - delta)
	var target_bow_blend := 1.0 if (_has_bow and (_bow_aiming or _bow_draw > 0.01 or _bow_release_timer > 0.0 or _bow_prepare_timer > 0.0)) else (0.35 if _has_bow else 0.0)
	_bow_aim_blend = lerpf(_bow_aim_blend, target_bow_blend, clampf(delta * 12.0, 0.0, 1.0))

	if _is_dead:
		if _anim_tree:
			_anim_tree.advance(delta)
		return

	var target_fl_blend := 1.0 if (_flashlight_on and not _is_action_locked and not is_combat and not _is_fpp and not _has_bow) else 0.0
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
		elif _has_spear and local_move.length() <= 0.12:
			_travel_state("SpearReady")
			_last_clip_name = "Spear_Hold"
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


func _restore_pre_override_poses() -> void:
	if not _skeleton or _pre_override_pose_rotations.is_empty():
		return
	for b_idx in _pre_override_pose_rotations.keys():
		_skeleton.set_bone_pose_rotation(int(b_idx), _pre_override_pose_rotations[b_idx])
	_pre_override_pose_rotations.clear()


func _set_bone_pose_tracked(bone_idx: int, new_rot: Quaternion) -> void:
	if not _skeleton or bone_idx < 0:
		return
	if not _pre_override_pose_rotations.has(bone_idx):
		_pre_override_pose_rotations[bone_idx] = _skeleton.get_bone_pose_rotation(bone_idx)
	_skeleton.set_bone_pose_rotation(bone_idx, new_rot.normalized())


func _aim_bone_plus_y_toward(bone_idx: int, desired_skel_dir: Vector3, blend_w: float) -> void:
	if not _skeleton or bone_idx < 0 or blend_w <= 0.001:
		return
	var target_dir := desired_skel_dir.normalized()
	if target_dir.length_squared() < 0.0001:
		return
	var base_local_q := _skeleton.get_bone_pose_rotation(bone_idx)
	var parent_idx := _skeleton.get_bone_parent(bone_idx)
	var cur_g_q := _skeleton.get_bone_global_pose(bone_idx).basis.get_rotation_quaternion().normalized()
	var parent_g_q := _skeleton.get_bone_global_pose(parent_idx).basis.get_rotation_quaternion().normalized() if parent_idx >= 0 else Quaternion.IDENTITY
	var cur_y := (cur_g_q * Vector3.UP).normalized()
	var rot_delta := Quaternion(cur_y, target_dir)
	var aimed_g_q := (rot_delta * cur_g_q).normalized()
	var aimed_local_q := (parent_g_q.inverse() * aimed_g_q).normalized()
	_set_bone_pose_tracked(bone_idx, base_local_q.slerp(aimed_local_q, clampf(blend_w, 0.0, 1.0)))


func _aim_two_bone_ik_plus_y(upper_idx: int, fore_idx: int, target_skel_pos: Vector3, pole_skel_dir: Vector3, blend_w: float) -> void:
	if not _skeleton or upper_idx < 0 or fore_idx < 0 or blend_w <= 0.001:
		return
	var shoulder_pos := _skeleton.get_bone_global_pose(upper_idx).origin
	var elbow_pos := _skeleton.get_bone_global_pose(fore_idx).origin
	var hand_idx := _skeleton.find_bone("RightHand") if fore_idx == _right_forearm_idx else _skeleton.find_bone("LeftHand")
	var hand_pos := _skeleton.get_bone_global_pose(hand_idx).origin if hand_idx >= 0 else (elbow_pos + Vector3(0.0, 26.0, 0.0))
	var l1 := maxf(shoulder_pos.distance_to(elbow_pos), 12.0)
	var l2 := maxf(elbow_pos.distance_to(hand_pos), 12.0)
	var to_target := target_skel_pos - shoulder_pos
	var d := to_target.length()
	if d < 0.001:
		return
	var dir := to_target / d
	var d_clamped := clampf(d, absf(l1 - l2) + 1.0, l1 + l2 - 0.5)
	var cos_a := clampf((l1 * l1 + d_clamped * d_clamped - l2 * l2) / (2.0 * l1 * d_clamped), -1.0, 1.0)
	var sin_a := sqrt(maxf(0.0, 1.0 - cos_a * cos_a))
	var bend_axis := (pole_skel_dir - dir * pole_skel_dir.dot(dir))
	if bend_axis.length_squared() < 0.0001:
		bend_axis = Vector3.UP.cross(dir)
	bend_axis = bend_axis.normalized()
	var target_elbow := shoulder_pos + dir * (l1 * cos_a) + bend_axis * (l1 * sin_a)
	var upper_dir := (target_elbow - shoulder_pos).normalized()
	var fore_dir := (target_skel_pos - target_elbow).normalized()
	_aim_bone_plus_y_toward(upper_idx, upper_dir, blend_w)
	_aim_bone_plus_y_toward(fore_idx, fore_dir, blend_w)


func _apply_post_tree_aim_layers() -> void:
	if not _skeleton:
		return
	# 1. Natural damped head look-tracking toward camera pitch & yaw offset (idempotent per frame)
	if _head_bone_idx >= 0 and not _is_action_locked:
		var base_hq := _skeleton.get_bone_pose_rotation(_head_bone_idx)
		var yaw_weight := 0.25 if (_has_spear or _has_bow) else 0.48
		var pitch_weight := 0.35 if _has_bow else 0.42
		var look_q := Quaternion.from_euler(Vector3(-_look_pitch_rad * pitch_weight, _look_yaw_offset_rad * yaw_weight, 0.0))
		_set_bone_pose_tracked(_head_bone_idx, (base_hq * look_q).normalized())

	# 2. Natural upper-body bow stance & draw (Cage 05 only when _has_bow is active)
	if _has_bow and _bow_aim_blend > 0.02 and not _is_fpp:
		var pitch_sin := sin(clampf(_look_pitch_rad, deg_to_rad(-42.0), deg_to_rad(42.0)))
		var aim_fwd := Vector3(0.0, pitch_sin, 1.0).normalized() # +Z in skeleton space = world -Z forward
		if _bow_aiming or _bow_draw > 0.01 or _bow_release_timer > 0.0:
			var aim_w := clampf((_bow_aim_blend - 0.25) / 0.75, 0.0, 1.0)
			if _spine02_idx >= 0:
				var sp_q := _skeleton.get_bone_pose_rotation(_spine02_idx)
				_set_bone_pose_tracked(_spine02_idx, sp_q.slerp(sp_q * Quaternion.from_euler(Vector3(0.0, deg_to_rad(20.0), 0.0)), aim_w))
			# Left arm extends smoothly forward-left to hold the vertical bow riser
			_aim_bone_plus_y_toward(_left_arm_idx, Vector3(0.16, 0.06 + pitch_sin * 0.65, 0.96).normalized(), aim_w * 0.92)
			_aim_bone_plus_y_toward(_left_forearm_idx, aim_fwd, aim_w * 0.95)
			# Update bow pivot & nock world transform BEFORE solving right-hand-to-nock IK
			_update_bow_visual_pose()
			if _bow_nock_marker and _bow_nock_marker.is_inside_tree():
				var nock_skel := _skeleton.to_local(_bow_nock_marker.global_position)
				var ik_target := nock_skel
				if _bow_release_timer > 0.0:
					# Smooth follow-through: right hand releases slightly backward-right from cheek anchor (no backpack clip)
					var rel_p := 1.0 - clampf(_bow_release_timer / 0.28, 0.0, 1.0)
					var cheek_anchor := nock_skel + Vector3(-4.0, 0.0, -28.0)
					var recoil_offset := Vector3(-10.0, 2.0, -6.0) * sin(rel_p * PI * 0.75)
					ik_target = cheek_anchor + recoil_offset
				_aim_two_bone_ik_plus_y(_right_arm_idx, _right_forearm_idx, ik_target, Vector3(-0.92, 0.22, -0.18).normalized(), aim_w * 0.95)
		elif _bow_prepare_timer > 0.0:
			var prep_t := 1.0 - clampf(_bow_prepare_timer / 0.34, 0.0, 1.0)
			var prep_w := sin(prep_t * PI)
			_aim_bone_plus_y_toward(_left_arm_idx, Vector3(0.22, -0.12, 0.92).normalized(), prep_w * 0.85)
			_aim_bone_plus_y_toward(_left_forearm_idx, Vector3(0.04, 0.05, 0.98).normalized(), prep_w * 0.85)
			_update_bow_visual_pose()
			if _bow_nock_marker and _bow_nock_marker.is_inside_tree():
				var nock_skel := _skeleton.to_local(_bow_nock_marker.global_position)
				var hip_skel := _skeleton.get_bone_global_pose(_right_arm_idx).origin + Vector3(-8.0, -34.0, 4.0)
				var reach_pos := hip_skel.lerp(nock_skel, smoothstep(0.0, 0.75, prep_t))
				_aim_two_bone_ik_plus_y(_right_arm_idx, _right_forearm_idx, reach_pos, Vector3(-0.85, 0.15, 0.25).normalized(), clampf(prep_w * 1.15, 0.0, 0.92))
		else:
			# Relaxed bow carry at left side
			var carry_w := clampf(_bow_aim_blend / 0.35, 0.0, 1.0)
			_aim_bone_plus_y_toward(_left_arm_idx, Vector3(0.28, -0.62, 0.62).normalized(), carry_w * 0.58)
			_aim_bone_plus_y_toward(_left_forearm_idx, Vector3(0.06, -0.18, 0.94).normalized(), carry_w * 0.68)
			_update_bow_visual_pose()
		if _char_mesh:
			_char_mesh.set("blend_shapes/LeftFist", clampf(_bow_aim_blend, 0.0, 1.0))
			var rf_w := _bow_draw * 0.95 + (0.55 if _bow_aiming else 0.0)
			if _bow_release_timer > 0.0:
				rf_w = lerpf(0.75, 0.12, 1.0 - clampf(_bow_release_timer / 0.28, 0.0, 1.0))
			_char_mesh.set("blend_shapes/RightFist", clampf(rf_w, 0.0, 1.0))

	# 3. Clean over-shoulder spear ready / throw pose without affecting Head bone
	elif (_has_spear or _spear_throw_timer > 0.0) and not _is_fpp:
		if _spear_throw_timer > 0.0:
			var p := 1.0 - clampf(_spear_throw_timer / 0.42, 0.0, 1.0)
			var throw_arm := Vector3(-0.20, 0.75, -0.55).lerp(Vector3(-0.08, -0.05, 0.98), clampf(p * 1.8, 0.0, 1.0))
			_aim_bone_plus_y_toward(_right_arm_idx, throw_arm.normalized(), 0.95)
			_aim_bone_plus_y_toward(_right_forearm_idx, Vector3(-0.04, 0.15, 0.98).normalized(), 0.92)
		else:
			_aim_bone_plus_y_toward(_right_arm_idx, Vector3(-0.35, -0.20, 0.72).normalized(), 0.75)
			_aim_bone_plus_y_toward(_right_forearm_idx, Vector3(-0.10, 0.35, 0.92).normalized(), 0.82)
		if _char_mesh:
			_char_mesh.set("blend_shapes/RightFist", 0.85 if _has_spear else 0.0)

	# 4. Cage 06 Weapon Aiming / Baton Ready + Stealth Crouch torso posture
	elif _c6_weapon_id != "none" and not _is_fpp and not _is_action_locked:
		var pitch_sin := sin(clampf(_look_pitch_rad, deg_to_rad(-42.0), deg_to_rad(42.0)))
		if _c6_weapon_id == "pistol" or _c6_weapon_id == "shotgun":
			var aim_w := 0.92 if _c6_aiming else 0.62
			var recoil_lift := _c6_recoil * 0.28
			var r_arm_dir := Vector3(-0.08, 0.06 + pitch_sin * 0.65 + recoil_lift, 0.94).normalized()
			var r_fore_dir := Vector3(0.04, 0.08 + pitch_sin * 0.72 + recoil_lift, 0.96).normalized()
			_aim_bone_plus_y_toward(_right_arm_idx, r_arm_dir, aim_w)
			_aim_bone_plus_y_toward(_right_forearm_idx, r_fore_dir, aim_w)
			if _c6_aiming and not _flashlight_on and _c6_weapon_id == "shotgun":
				_aim_bone_plus_y_toward(_left_arm_idx, Vector3(0.18, -0.02 + pitch_sin * 0.5, 0.92).normalized(), 0.78)
				_aim_bone_plus_y_toward(_left_forearm_idx, Vector3(-0.14, 0.08 + pitch_sin * 0.6, 0.94).normalized(), 0.85)
		elif _c6_weapon_id == "baton":
			_aim_bone_plus_y_toward(_right_arm_idx, Vector3(-0.22, -0.25, 0.82).normalized(), 0.68)
			_aim_bone_plus_y_toward(_right_forearm_idx, Vector3(0.05, 0.30, 0.92).normalized(), 0.76)
		if _char_mesh:
			_char_mesh.set("blend_shapes/RightFist", 0.92)

	if _crouch_factor > 0.02 and _spine02_idx >= 0:
		var sp_q := _skeleton.get_bone_pose_rotation(_spine02_idx)
		_set_bone_pose_tracked(_spine02_idx, sp_q.slerp(sp_q * Quaternion.from_euler(Vector3(deg_to_rad(14.0), 0.0, 0.0)), _crouch_factor))

	# 5. Pitch-tracked LeftArm elevation when aiming lit flashlight cleanly on top of AnimationTree upper-body mask
	if _fl_arm_blend > 0.02 and _left_arm_idx >= 0 and not _has_bow:
		var la_q := _skeleton.get_bone_pose_rotation(_left_arm_idx)
		var pitch_offset := clampf(_look_pitch_rad * 0.68, deg_to_rad(-34.0), deg_to_rad(34.0))
		var yaw_offset := clampf(_look_yaw_offset_rad * 0.40, deg_to_rad(-18.0), deg_to_rad(18.0))
		var aim_q := (la_q * Quaternion.from_euler(Vector3(pitch_offset, yaw_offset, 0.0))).normalized()
		_set_bone_pose_tracked(_left_arm_idx, la_q.slerp(aim_q, _fl_arm_blend))
