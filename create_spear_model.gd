#!/usr/bin/env godot -s
# Run with: godot --headless --script create_spear_model.gd
# Generates spear.glb at Assets/Models/Tools/spear.glb

extends SceneTree

func _init() -> void:
	var spear_scene = _create_spear_scene()
	var path = "res://Assets/Models/Tools/spear.glb"

	# Ensure directory exists
	var dir = DirAccess.open("res://Assets/Models/Tools/")
	if not dir:
		DirAccess.make_dir_recursive_absolute("res://Assets/Models/Tools/")

	# Save as packed scene first
	ResourceSaver.save(spear_scene, path.replace(".glb", ".tscn"))

	# Export to GLB
	var exporter = GLTFDocument.new()
	var scene = load(path.replace(".glb", ".tscn")).instantiate()
	var err = exporter.append_scene(scene)
	if err == OK:
		err = exporter.save_to_filesystem(path)
		if err == OK:
			print("Spear model saved to: " + path)
		else:
			print("Failed to save GLB: " + str(err))
	else:
		print("Failed to append scene: " + str(err))

	quit()

func _create_spear_scene() -> PackedScene:
	var root = Node3D.new()
	root.name = "Spear"
	root.rotation_degrees = Vector3(90, 0, 0)  # Point along -Z when at 0 rotation

	# Spear shaft
	var shaft = MeshInstance3D.new()
	shaft.name = "Shaft"
	var cylinder = CylinderMesh.new()
	cylinder.height = 2.5
	cylinder.top_radius = 0.018
	cylinder.bottom_radius = 0.022
	cylinder.radial_segments = 12
	shaft.mesh = cylinder

	var shaft_mat = StandardMaterial3D.new()
	shaft_mat.albedo_color = Color("#3D2B1F")
	shaft_mat.roughness = 0.78
	shaft_mat.metallic = 0.15
	shaft_mat.uv1_scale = Vector3(0.15, 4.0, 0.15)
	shaft_mat.uv1_triplanar = true
	shaft.material_override = shaft_mat
	root.add_child(shaft)

	# Spearhead
	var head = MeshInstance3D.new()
	head.name = "Spearhead"
	var cone = ConeMesh.new()
	cone.height = 0.28
	cone.top_radius = 0.0
	cone.bottom_radius = 0.035
	cone.radial_segments = 16
	head.mesh = cone
	head.position = Vector3(0, -1.25 - 0.14, 0)

	var head_mat = StandardMaterial3D.new()
	head_mat.albedo_color = Color("#5A6268")
	head_mat.roughness = 0.42
	head_mat.metallic = 0.88
	head.material_override = head_mat
	root.add_child(head)

	# Add collision shape for physics (capsule along shaft)
	var collider = CollisionShape3D.new()
	var capsule = CapsuleShape3D.new()
	capsule.height = 2.35
	capsule.radius = 0.025
	collider.shape = capsule
	collider.rotation_degrees = Vector3(90, 0, 0)
	collider.position = Vector3(0, -1.175, 0)
	root.add_child(collider)

	# Create PackedScene
	var packed = PackedScene.new()
	packed.pack(root)
	return packed