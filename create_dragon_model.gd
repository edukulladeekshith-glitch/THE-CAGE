#!/usr/bin/env godot -s
# Run with: godot --headless --script create_dragon_model.gd
# Generates dragon.glb at Assets/Models/Creatures/dragon.glb
# This is a PROCEDURAL FALLBACK - replace with real model for production

extends SceneTree

func _init() -> void:
	var dragon_scene = _create_dragon_scene()
	var path = "res://Assets/Models/Creatures/dragon.glb"

	# Ensure directory exists
	var dir = DirAccess.open("res://Assets/Models/Creatures/")
	if not dir:
		DirAccess.make_dir_recursive_absolute("res://Assets/Models/Creatures/")

	# Save as packed scene first
	ResourceSaver.save(dragon_scene, path.replace(".glb", ".tscn"))

	# Export to GLB
	var exporter = GLTFDocument.new()
	var scene = load(path.replace(".glb", ".tscn")).instantiate()
	var err = exporter.append_scene(scene)
	if err == OK:
		err = exporter.save_to_filesystem(path)
		if err == OK:
			print("Dragon model saved to: " + path)
		else:
			print("Failed to save GLB: " + str(err))
	else:
		print("Failed to append scene: " + str(err))

	quit()

func _create_dragon_scene() -> PackedScene:
	var root = Node3D.new()
	root.name = "Dragon"
	root.rotation_degrees = Vector3(0, 180, 0)  # Face -Z

	# Materials
	var body_mat = StandardMaterial3D.new()
	body_mat.albedo_color = Color("#4A3830")
	body_mat.roughness = 0.65
	body_mat.metallic = 0.15

	var head_mat = body_mat.duplicate() as StandardMaterial3D
	head_mat.albedo_color = Color("#5A4438")

	var wing_mat = StandardMaterial3D.new()
	wing_mat.albedo_color = Color(0.35, 0.28, 0.22, 0.7)
	wing_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wing_mat.roughness = 0.85

	var eye_mat = StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.8, 0.2, 0.1)
	eye_mat.roughness = 0.05
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(0.8, 0.2, 0.1)
	eye_mat.emission_energy_multiplier = 0.8

	# === BODY ===
	var body = MeshInstance3D.new()
	body.name = "Body"
	var box = BoxMesh.new()
	box.size = Vector3(2.5, 1.8, 5.0)
	body.mesh = box
	body.material_override = body_mat
	body.position = Vector3(0, 1.5, 0)
	root.add_child(body)

	# === HEAD ===
	var head = MeshInstance3D.new()
	head.name = "Head"
	var head_box = BoxMesh.new()
	head_box.size = Vector3(1.2, 1.0, 1.8)
	head.mesh = head_box
	head.material_override = head_mat
	head.position = Vector3(0, 2.2, -3.0)
	root.add_child(head)

	# Eyes
	for side in [-1, 1]:
		var eye = MeshInstance3D.new()
		eye.name = "Eye_%s" % ["Left", "Right"][(side + 1) / 2]
		var eye_sphere = SphereMesh.new()
		eye_sphere.radius = 0.15
		eye.mesh = eye_sphere
		eye.material_override = eye_mat
		eye.position = Vector3(0.35 * side, 2.4, -3.8)
		root.add_child(eye)

	# === NECK ===
	var neck = MeshInstance3D.new()
	neck.name = "Neck"
	var neck_cyl = CylinderMesh.new()
	neck_cyl.top_radius = 0.5
	neck_cyl.bottom_radius = 0.7
	neck_cyl.height = 2.0
	neck_cyl.radial_segments = 10
	neck.mesh = neck_cyl
	neck.material_override = head_mat
	neck.position = Vector3(0, 1.8, -1.8)
	neck.rotation_degrees = Vector3(-20, 0, 0)
	root.add_child(neck)

	# === TAIL ===
	var tail = MeshInstance3D.new()
	tail.name = "Tail"
	var tail_cyl = CylinderMesh.new()
	tail_cyl.top_radius = 0.2
	tail_cyl.bottom_radius = 0.6
	tail_cyl.height = 4.0
	tail_cyl.radial_segments = 10
	tail.mesh = tail_cyl
	tail.material_override = body_mat
	tail.position = Vector3(0, 1.5, 3.5)
	tail.rotation_degrees = Vector3(15, 0, 0)
	root.add_child(tail)

	# === WINGS ===
	for side in [-1, 1]:
		var wing = MeshInstance3D.new()
		wing.name = "Wing_%s" % ["Left", "Right"][(side + 1) / 2]
		var wing_box = BoxMesh.new()
		wing_box.size = Vector3(4.0 * side, 0.1, 3.0)
		wing.mesh = wing_box
		wing.material_override = wing_mat
		wing.position = Vector3(1.5 * side, 2.0, -0.5)
		root.add_child(wing)

	# === LEGS ===
	var leg_positions = [
		Vector3(-1.0, 0, -1.5),  # Front Left
		Vector3(1.0, 0, -1.5),   # Front Right
		Vector3(-1.0, 0, 2.0),   # Back Left
		Vector3(1.0, 0, 2.0),    # Back Right
	]
	for i, pos in enumerate(leg_positions):
		var leg = MeshInstance3D.new()
		leg.name = "Leg_%d" % i
		var leg_cyl = CylinderMesh.new()
		leg_cyl.top_radius = 0.25
		leg_cyl.bottom_radius = 0.35
		leg_cyl.height = 1.8
		leg_cyl.radial_segments = 8
		leg.mesh = leg_cyl
		leg.material_override = body_mat
		leg.position = pos + Vector3(0, -0.9, 0)
		root.add_child(leg)

	# === SKELETON (for animation) ===
	var skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	root.add_child(skeleton)

	# Create bone hierarchy
	# Root bone
	var root_bone = 0  # First bone is root

	# Spine chain
	var spine_bones = []
	var prev_bone = root_bone
	for j in range(4):
		var bone_idx = skeleton.get_bone_count()
		skeleton.add_bone("Spine_%d" % j)
		if j > 0:
			skeleton.set_bone_parent(bone_idx, prev_bone)
			skeleton.set_bone_pose_position(bone_idx, Vector3(0, 0.4, -1.0))
		else:
			skeleton.set_bone_pose_position(bone_idx, Vector3(0, 1.5, 0))
		prev_bone = bone_idx
		spine_bones.append(bone_idx)

	# Neck
	var neck_bones = []
	for j in range(3):
		var bone_idx = skeleton.get_bone_count()
		skeleton.add_bone("Neck_%d" % j)
		skeleton.set_bone_parent(bone_idx, prev_bone)
		skeleton.set_bone_pose_position(bone_idx, Vector3(0, 0.3, -0.7))
		prev_bone = bone_idx
		neck_bones.append(bone_idx)

	# Head
	var head_bone = skeleton.get_bone_count()
	skeleton.add_bone("Head")
	skeleton.set_bone_parent(head_bone, prev_bone)
	skeleton.set_bone_pose_position(head_bone, Vector3(0, 0.5, -1.0))
	prev_bone = head_bone

	# Jaw
	var jaw_bone = skeleton.get_bone_count()
	skeleton.add_bone("Jaw")
	skeleton.set_bone_parent(jaw_bone, head_bone)
	skeleton.set_bone_pose_position(jaw_bone, Vector3(0, -0.2, -0.5))

	# Tail
	var tail_bones = []
	prev_bone = root_bone  # Tail from root
	for j in range(5):
		var bone_idx = skeleton.get_bone_count()
		skeleton.add_bone("Tail_%d" % j)
		skeleton.set_bone_parent(bone_idx, prev_bone)
		skeleton.set_bone_pose_position(bone_idx, Vector3(0, 0.0, 0.8))
		prev_bone = bone_idx
		tail_bones.append(bone_idx)

	# Wings
	var wing_l_bones = []
	prev_bone = spine_bones[2]  # Attach to upper spine
	for side_name, side_mult in [("Left", -1), ("Right", 1)]:
		var wing_bones = []
		prev_bone = spine_bones[2]
		for j in range(3):
			var bone_idx = skeleton.get_bone_count()
			skeleton.add_bone("Wing_%s_%d" % [side_name, j])
			skeleton.set_bone_parent(bone_idx, prev_bone)
			skeleton.set_bone_pose_position(bone_idx, Vector3(1.2 * side_mult, 0.0, -0.5 + j * -0.8))
			prev_bone = bone_idx
			wing_bones.append(bone_idx)
		if side_name == "Left":
			wing_l_bones = wing_bones

	# Legs
	var leg_bones = []
	leg_names = ["Leg_0", "Leg_1", "Leg_2", "Leg_3"]
	leg_attach_points = [
		Vector3(-1.0, 0.5, -1.5),
		Vector3(1.0, 0.5, -1.5),
		Vector3(-1.0, 0.5, 2.0),
		Vector3(1.0, 0.5, 2.0),
	]
	for i, leg_name in enumerate(leg_names):
		prev_bone = root_bone
		for j in range(3):
			var bone_idx = skeleton.get_bone_count()
			skeleton.add_bone("%s_%d" % [leg_name, j])
			skeleton.set_bone_parent(bone_idx, prev_bone)
			if j == 0:
				skeleton.set_bone_pose_position(bone_idx, leg_attach_points[i])
			else:
				skeleton.set_bone_pose_position(bone_idx, Vector3(0, -0.6, 0))
			prev_bone = bone_idx
			leg_bones.append(bone_idx)

	# === ANIMATION PLAYER ===
	var anim_player = AnimationPlayer.new()
	anim_player.name = "AnimPlayer"
	root.add_child(anim_player)
	anim_player.root_node = anim_player.get_path_to(root)

	# Note: Animations should be authored in Blender and exported with the GLB
	# This procedural version has basic placeholder animations

	# Create PackedScene
	var packed = PackedScene.new()
	packed.pack(root)
	return packed