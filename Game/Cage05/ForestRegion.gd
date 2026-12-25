extends Node3D
class_name Cage05ForestRegion

signal shop_interacted

const ForestMaterials = preload("res://Game/Cage05/ForestMaterials.gd")
const ForestVisuals = preload("res://Game/Cage05/ForestVisuals.gd")
const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

const FOREST_SIZE: float = 84.0
const PLAYABLE_RADIUS: float = 24.5
const PLAYER_SPAWN_LOCAL: Vector3 = Vector3(0.0, 0.0, 14.5)
const SHOP_LOCAL_POS: Vector3 = Vector3(-6.2, 0.0, 10.2)

var _built: bool = false
var _ground_body: StaticBody3D
var _shop_area: Area3D
var _player_near_shop: bool = false
var _wind_player: AudioStreamPlayer
var _bird_player: AudioStreamPlayer3D
var _bird_timer: float = 2.5
var _shop_lantern: OmniLight3D


func _ready() -> void:
	build_forest()


func get_height_at(lx: float, lz: float) -> float:
	var r := Vector2(lx, lz).length()
	var undulate := sin(lx * 0.14) * cos(lz * 0.13) * 0.22 + sin((lx + lz) * 0.09) * 0.14
	# Keep clearing & spawn pad smooth and gentle
	var clearing_t := smoothstep(13.0, 23.0, r)
	var ridge := smoothstep(21.0, 39.0, r) * 3.1
	# Slight flatten right at player spawn and shop booth
	var spawn_flat := 1.0 - smoothstep(2.5, 6.5, Vector2(lx - PLAYER_SPAWN_LOCAL.x, lz - PLAYER_SPAWN_LOCAL.z).length())
	var shop_flat := 1.0 - smoothstep(2.0, 5.5, Vector2(lx - SHOP_LOCAL_POS.x, lz - SHOP_LOCAL_POS.z).length())
	var base_h := undulate * (0.28 + 0.72 * clearing_t) + ridge
	return base_h * (1.0 - clampf(spawn_flat + shop_flat, 0.0, 0.92))


func get_spawn_world_position() -> Vector3:
	return global_position + Vector3(PLAYER_SPAWN_LOCAL.x, get_height_at(PLAYER_SPAWN_LOCAL.x, PLAYER_SPAWN_LOCAL.z) + 0.18, PLAYER_SPAWN_LOCAL.z)


func get_dragon_center_world() -> Vector3:
	return global_position + Vector3(0.0, 6.2, -3.5)


func is_player_near_shop() -> bool:
	return _player_near_shop


func set_active_region(active_now: bool) -> void:
	visible = active_now
	process_mode = Node.PROCESS_MODE_INHERIT if active_now else Node.PROCESS_MODE_DISABLED
	if _wind_player:
		if active_now and not _wind_player.playing:
			_wind_player.play()
		elif not active_now and _wind_player.playing:
			_wind_player.stop()
	if active_now:
		call_deferred("_on_forest_activated_visuals")


func _on_forest_activated_visuals() -> void:
	if visible and is_inside_tree():
		ForestVisuals.apply_visual_forest_lighting(self)


func build_forest() -> void:
	if _built:
		return
	_built = true
	_build_terrain()
	_build_boundaries()
	_build_trees_and_foliage()
	_build_rocks_and_branches()
	_build_spawn_pad_and_path()
	_build_shop_booth()
	ForestVisuals.build_ruin_landmarks_and_mist(self)
	ForestVisuals.add_forest_atmosphere_particles(self)
	_setup_audio()


func _build_terrain_mesh(grid_n: int) -> ArrayMesh:
	var half := FOREST_SIZE * 0.5
	var step := FOREST_SIZE / float(grid_n)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var heights: Array = []
	for iz in range(grid_n + 1):
		var row: Array[float] = []
		var z := -half + float(iz) * step
		for ix in range(grid_n + 1):
			var x := -half + float(ix) * step
			row.append(get_height_at(x, z))
		heights.append(row)

	for iz in range(grid_n):
		for ix in range(grid_n):
			var x0 := -half + float(ix) * step
			var x1 := x0 + step
			var z0 := -half + float(iz) * step
			var z1 := z0 + step
			var h00: float = heights[iz][ix]
			var h10: float = heights[iz][ix + 1]
			var h01: float = heights[iz + 1][ix]
			var h11: float = heights[iz + 1][ix + 1]

			var u0 := float(ix) / float(grid_n)
			var u1 := float(ix + 1) / float(grid_n)
			var v0 := float(iz) / float(grid_n)
			var v1 := float(iz + 1) / float(grid_n)

			var p00 := Vector3(x0, h00, z0)
			var p10 := Vector3(x1, h10, z0)
			var p01 := Vector3(x0, h01, z1)
			var p11 := Vector3(x1, h11, z1)

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p01)

	st.generate_normals()
	return st.commit()


func _build_terrain() -> void:
	# Preserve exact 36x36 TerrainCollision geometry while rendering higher-density visual mesh
	var collision_mesh := _build_terrain_mesh(36)
	var visual_mesh := _build_terrain_mesh(72)

	_ground_body = StaticBody3D.new()
	_ground_body.name = "ForestGround"
	_ground_body.collision_layer = 1
	_ground_body.collision_mask = 1
	add_child(_ground_body)

	var mi := MeshInstance3D.new()
	mi.name = "TerrainMesh"
	mi.mesh = visual_mesh
	mi.material_override = ForestMaterials.create_forest_ground_material()
	_ground_body.add_child(mi)

	var col := CollisionShape3D.new()
	col.name = "TerrainCollision"
	col.shape = collision_mesh.create_trimesh_shape()
	_ground_body.add_child(col)


func _build_boundaries() -> void:
	var bound := StaticBody3D.new()
	bound.name = "ForestBoundary"
	bound.collision_layer = 1
	bound.collision_mask = 1
	add_child(bound)

	var seg_count := 24
	for i in range(seg_count):
		var a := float(i) * TAU / float(seg_count)
		var wall := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(7.4, 12.0, 1.2)
		wall.shape = b
		wall.position = Vector3(cos(a) * PLAYABLE_RADIUS, 4.5, sin(a) * PLAYABLE_RADIUS)
		wall.rotation.y = -a + PI * 0.5
		bound.add_child(wall)


func _build_trees_and_foliage() -> void:
	var bark_mat := ForestMaterials.create_tree_bark_material()
	var leaf_mat_a := ForestMaterials.create_leaf_cluster_cutout_material(Color(0.11, 0.21, 0.08), "leaf_cutout_a")
	var leaf_mat_b := ForestMaterials.create_leaf_cluster_cutout_material(Color(0.16, 0.26, 0.095), "leaf_cutout_b")
	var leaf_mat_c := ForestMaterials.create_leaf_cluster_cutout_material(Color(0.19, 0.24, 0.085), "leaf_cutout_c")
	var bush_mat := ForestMaterials.create_leaf_cluster_cutout_material(Color(0.12, 0.22, 0.075), "bush_cutout")
	var vine_mat := ForestMaterials.create_climbing_vine_material()
	var grass_mat := ForestMaterials.create_grass_fern_cutout_material(false)
	var fern_mat := ForestMaterials.create_grass_fern_cutout_material(true)
	var litter_mat := ForestMaterials.create_fallen_leaf_litter_material()

	var trees_root := Node3D.new()
	trees_root.name = "ForestTrees"
	add_child(trees_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = 20260518

	# Prebuild 4 distinct organic gnarled woodland tree archetypes (bark + irregular canopy sprays)
	var tree_variants: Array[Dictionary] = []
	for vi in range(4):
		tree_variants.append(ForestVisuals.build_organic_tree_variant(vi))

	# Preserve the exact inner-glade & ring tree layout (with unchanged StaticBody3D colliders)
	var tree_positions: Array[Vector2] = []
	for i in range(10):
		var ang := float(i) * (TAU / 10.0) + rng.randf_range(-0.22, 0.22)
		var rad := rng.randf_range(17.2, 22.0)
		var p := Vector2(cos(ang) * rad, sin(ang) * rad)
		if p.distance_to(Vector2(PLAYER_SPAWN_LOCAL.x, PLAYER_SPAWN_LOCAL.z)) > 5.8 and p.distance_to(Vector2(SHOP_LOCAL_POS.x, SHOP_LOCAL_POS.z)) > 5.2:
			tree_positions.append(p)

	var inner_count := tree_positions.size()
	for i in range(38):
		var ang := float(i) * (TAU / 38.0) + rng.randf_range(-0.14, 0.14)
		var rad := rng.randf_range(24.5, 36.8)
		tree_positions.append(Vector2(cos(ang) * rad, sin(ang) * rad))

	var leaf_mats := [leaf_mat_a, leaf_mat_b, leaf_mat_c]
	var ring_trunk_buckets: Array[Array] = [[], [], [], []]
	var ring_canopy_buckets: Dictionary = {} # "v_m" -> Array[Transform3D]

	for idx in range(tree_positions.size()):
		var pt := tree_positions[idx]
		var ty := get_height_at(pt.x, pt.y)
		var tree_h := rng.randf_range(7.8, 14.5)
		var trunk_r := rng.randf_range(0.80, 1.38)
		var v_idx := idx % tree_variants.size()
		var variant: Dictionary = tree_variants[v_idx]
		var m_idx := idx % leaf_mats.size()

		var tnode := StaticBody3D.new()
		tnode.name = "Tree_%02d" % idx
		var t_pos := Vector3(pt.x, ty - 0.18, pt.y)
		var t_rot := Vector3(rng.randf_range(-0.045, 0.045), rng.randf_range(0.0, TAU), rng.randf_range(-0.045, 0.045))
		tnode.position = t_pos
		tnode.rotation = t_rot
		trees_root.add_child(tnode)

		var h_scale := tree_h / 9.2
		var t_scale := Vector3(trunk_r * 0.92, h_scale, trunk_r * 0.92)

		if idx < inner_count:
			var trunk := MeshInstance3D.new()
			trunk.mesh = variant["trunk"] as ArrayMesh
			trunk.scale = t_scale
			trunk.material_override = bark_mat
			trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			tnode.add_child(trunk)

			var canopy := MeshInstance3D.new()
			canopy.mesh = variant["canopy"] as ArrayMesh
			canopy.scale = t_scale
			canopy.material_override = leaf_mats[m_idx]
			canopy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tnode.add_child(canopy)
		else:
			var xform := Transform3D(Basis.from_euler(t_rot).scaled(t_scale), t_pos)
			ring_trunk_buckets[v_idx].append(xform)
			var c_key := "%d_%d" % [v_idx, m_idx]
			if not ring_canopy_buckets.has(c_key):
				ring_canopy_buckets[c_key] = {"v": v_idx, "m": m_idx, "xforms": []}
			(ring_canopy_buckets[c_key]["xforms"] as Array).append(xform)

		if idx % 2 == 0 and idx < 28:
			var vine := MeshInstance3D.new()
			vine.mesh = ForestVisuals.build_climbing_vine_mesh(4.8 * h_scale, 0.36 * trunk_r, 8100 + idx * 31)
			vine.material_override = vine_mat
			vine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			vine.visibility_range_end = 42.0
			tnode.add_child(vine)

		# Keep exact trunk collider radius & height
		var tcol := CollisionShape3D.new()
		var cc := CylinderShape3D.new()
		cc.radius = 0.35 * trunk_r
		cc.height = tree_h * 0.65
		tcol.shape = cc
		tcol.position = Vector3(0.0, tree_h * 0.32, 0.0)
		tnode.add_child(tcol)

	# Batched MultiMeshInstance3D for the 38 outer-ring trees (exact transforms, meshes, materials)
	for vi in range(4):
		var tb: Array = ring_trunk_buckets[vi]
		if tb.is_empty():
			continue
		var mm_rt := MultiMeshInstance3D.new()
		mm_rt.name = "RingTreeTrunks_%d" % vi
		mm_rt.material_override = bark_mat
		mm_rt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mmt := MultiMesh.new()
		mmt.transform_format = MultiMesh.TRANSFORM_3D
		mmt.mesh = tree_variants[vi]["trunk"] as ArrayMesh
		mmt.instance_count = tb.size()
		for bi in range(tb.size()):
			mmt.set_instance_transform(bi, tb[bi] as Transform3D)
		mm_rt.multimesh = mmt
		trees_root.add_child(mm_rt)

	for c_key in ring_canopy_buckets.keys():
		var info: Dictionary = ring_canopy_buckets[c_key]
		var vi: int = int(info["v"])
		var mi: int = int(info["m"])
		var xf_arr: Array = info["xforms"]
		if xf_arr.is_empty():
			continue
		var mm_rc := MultiMeshInstance3D.new()
		mm_rc.name = "RingTreeCanopy_%s" % c_key
		mm_rc.material_override = leaf_mats[mi]
		mm_rc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mmc := MultiMesh.new()
		mmc.transform_format = MultiMesh.TRANSFORM_3D
		mmc.mesh = tree_variants[vi]["canopy"] as ArrayMesh
		mmc.instance_count = xf_arr.size()
		for bi in range(xf_arr.size()):
			mmc.set_instance_transform(bi, xf_arr[bi] as Transform3D)
		mm_rc.multimesh = mmc
		trees_root.add_child(mm_rc)

	# Dense outer ancient forest wall (r = 25.8m..42.5m) outside PLAYABLE_RADIUS via batched MultiMesh
	# Seals horizon completely without altering playable area or adding extra draw calls
	var outer_rng := RandomNumberGenerator.new()
	outer_rng.seed = 99401
	var outer_buckets: Array[Array] = [[], [], [], []]
	for oi in range(110):
		var oa := float(oi) * (TAU / 110.0) + outer_rng.randf_range(-0.08, 0.08)
		var orad := outer_rng.randf_range(25.8, 42.5)
		var ox := cos(oa) * orad
		var oz := sin(oa) * orad
		var oy := get_height_at(ox, oz) - 0.28
		var oh := outer_rng.randf_range(6.8, 15.8) / 9.2
		var tr := outer_rng.randf_range(0.82, 1.48)
		var basis := Basis.from_euler(Vector3(outer_rng.randf_range(-0.05, 0.05), outer_rng.randf_range(0.0, TAU), outer_rng.randf_range(-0.05, 0.05)))
		basis = basis.scaled(Vector3(tr, oh, tr))
		outer_buckets[oi % 4].append(Transform3D(basis, Vector3(ox, oy, oz)))

	for vi in range(4):
		var bucket: Array = outer_buckets[vi]
		if bucket.is_empty():
			continue
		var variant: Dictionary = tree_variants[vi]

		var mm_trunks := MultiMeshInstance3D.new()
		mm_trunks.name = "OuterWoodTrunks_%d" % vi
		mm_trunks.material_override = bark_mat
		mm_trunks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mm_t := MultiMesh.new()
		mm_t.transform_format = MultiMesh.TRANSFORM_3D
		mm_t.mesh = variant["trunk"] as ArrayMesh
		mm_t.instance_count = bucket.size()
		for bi in range(bucket.size()):
			mm_t.set_instance_transform(bi, bucket[bi] as Transform3D)
		mm_trunks.multimesh = mm_t
		trees_root.add_child(mm_trunks)

		var mm_leaves := MultiMeshInstance3D.new()
		mm_leaves.name = "OuterWoodCanopy_%d" % vi
		mm_leaves.material_override = leaf_mats[vi % leaf_mats.size()]
		mm_leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mm_l := MultiMesh.new()
		mm_l.transform_format = MultiMesh.TRANSFORM_3D
		mm_l.mesh = variant["canopy"] as ArrayMesh
		mm_l.instance_count = bucket.size()
		for bi in range(bucket.size()):
			mm_l.set_instance_transform(bi, bucket[bi] as Transform3D)
		mm_leaves.multimesh = mm_l
		trees_root.add_child(mm_leaves)

	# Helper to scatter vegetation naturally while respecting spawn pad & shop booth clearance
	var grass_mesh := ForestVisuals.build_wild_grass_clump_mesh()
	var fern_mesh := ForestVisuals.build_fern_rosette_mesh()
	var bush_mesh := ForestVisuals.build_forest_bush_mesh()
	var litter_mesh := ForestVisuals.build_leaf_litter_patch_mesh()

	# 1. Dense Wild Forest Grass & Sedge Clumps (1,650 instances in natural patchy drift clusters)
	var grass_mm := MultiMeshInstance3D.new()
	grass_mm.name = "ForestGrass"
	grass_mm.material_override = grass_mat
	grass_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm_g := MultiMesh.new()
	mm_g.transform_format = MultiMesh.TRANSFORM_3D
	mm_g.mesh = grass_mesh
	mm_g.instance_count = 1650
	for i in range(1650):
		var gx := 0.0
		var gz := 0.0
		if i < 420 and not tree_positions.is_empty():
			# Cluster around tree root collars for realism
			var tp := tree_positions[i % tree_positions.size()]
			var ga := rng.randf_range(0.0, TAU)
			var gd := rng.randf_range(1.1, 3.6)
			gx = tp.x + cos(ga) * gd
			gz = tp.y + sin(ga) * gd
		else:
			var a := rng.randf_range(0.0, TAU)
			var d := rng.randf_range(2.2, 33.5)
			gx = cos(a) * d
			gz = sin(a) * d
		if Vector2(gx - PLAYER_SPAWN_LOCAL.x, gz - PLAYER_SPAWN_LOCAL.z).length() < 2.4 or Vector2(gx - SHOP_LOCAL_POS.x, gz - SHOP_LOCAL_POS.z).length() < 2.4:
			gx += 4.8
		var gy := get_height_at(gx, gz)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		var sc := rng.randf_range(0.68, 1.48)
		b = b.scaled(Vector3(sc, sc * rng.randf_range(0.75, 1.32), sc))
		mm_g.set_instance_transform(i, Transform3D(b, Vector3(gx, gy - 0.03, gz)))
	grass_mm.multimesh = mm_g
	add_child(grass_mm)

	# 2. Arching 3D Woodland Fern Rosettes (360 lush multi-frond rosettes)
	var fern_mm := MultiMeshInstance3D.new()
	fern_mm.name = "ForestFerns"
	fern_mm.material_override = fern_mat
	fern_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm_f := MultiMesh.new()
	mm_f.transform_format = MultiMesh.TRANSFORM_3D
	mm_f.mesh = fern_mesh
	mm_f.instance_count = 360
	for i in range(360):
		var fx := 0.0
		var fz := 0.0
		if i < 160 and not tree_positions.is_empty():
			var tp := tree_positions[i % tree_positions.size()]
			var fa := rng.randf_range(0.0, TAU)
			var fd := rng.randf_range(1.4, 4.4)
			fx = tp.x + cos(fa) * fd
			fz = tp.y + sin(fa) * fd
		else:
			var a := rng.randf_range(0.0, TAU)
			var d := rng.randf_range(5.8, 34.0)
			fx = cos(a) * d
			fz = sin(a) * d
		if Vector2(fx - PLAYER_SPAWN_LOCAL.x, fz - PLAYER_SPAWN_LOCAL.z).length() < 3.4 or Vector2(fx - SHOP_LOCAL_POS.x, fz - SHOP_LOCAL_POS.z).length() < 3.2:
			fx += 5.4
		var fy := get_height_at(fx, fz)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		var sc := rng.randf_range(0.85, 1.55)
		b = b.scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.25), sc))
		mm_f.set_instance_transform(i, Transform3D(b, Vector3(fx, fy - 0.03, fz)))
	fern_mm.multimesh = mm_f
	add_child(fern_mm)

	# 3. Woodland Shrubs & Forest Undergrowth Bushes (96 irregular bushy shrubs)
	var bush_mm := MultiMeshInstance3D.new()
	bush_mm.name = "ForestBushes"
	bush_mm.material_override = bush_mat
	bush_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm_b := MultiMesh.new()
	mm_b.transform_format = MultiMesh.TRANSFORM_3D
	mm_b.mesh = bush_mesh
	mm_b.instance_count = 96
	for i in range(96):
		var a := rng.randf_range(0.0, TAU)
		var d := rng.randf_range(11.5, 34.0)
		var bx := cos(a) * d
		var bz := sin(a) * d
		# Keep spawn camera corridor and shop frontage completely clear of tall shrubs
		if Vector2(bx - PLAYER_SPAWN_LOCAL.x, bz - PLAYER_SPAWN_LOCAL.z).length() < 6.8 or Vector2(bx - SHOP_LOCAL_POS.x, bz - SHOP_LOCAL_POS.z).length() < 5.0 or (absf(bx) < 5.2 and bz > 10.5):
			bz = -absf(bz) - 6.0
		var by := get_height_at(bx, bz)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		var sc := rng.randf_range(0.68, 1.18)
		b = b.scaled(Vector3(sc, sc * rng.randf_range(0.68, 0.96), sc))
		mm_b.set_instance_transform(i, Transform3D(b, Vector3(bx, by - 0.06, bz)))
	bush_mm.multimesh = mm_b
	add_child(bush_mm)

	# 3b. Outer Deep-Woodland Thicket Curtain (190 dense shrubs sealing lower horizon between trunks)
	var outer_bush_mm := MultiMeshInstance3D.new()
	outer_bush_mm.name = "ForestOuterThicket"
	outer_bush_mm.material_override = bush_mat
	outer_bush_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm_ob := MultiMesh.new()
	mm_ob.transform_format = MultiMesh.TRANSFORM_3D
	mm_ob.mesh = bush_mesh
	mm_ob.instance_count = 190
	for i in range(190):
		var oa := float(i) * (TAU / 190.0) + rng.randf_range(-0.12, 0.12)
		var od := rng.randf_range(24.8, 39.5)
		var obx := cos(oa) * od
		var obz := sin(oa) * od
		var oby := get_height_at(obx, obz)
		var ob_b := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		var obsc := rng.randf_range(1.65, 3.10)
		ob_b = ob_b.scaled(Vector3(obsc, obsc * rng.randf_range(0.95, 1.55), obsc))
		mm_ob.set_instance_transform(i, Transform3D(ob_b, Vector3(obx, oby - 0.10, obz)))
	outer_bush_mm.multimesh = mm_ob
	add_child(outer_bush_mm)

	# 4. 3D Fallen Leaf-Litter Clusters across woodland floor (480 patches)
	var litter_mm := MultiMeshInstance3D.new()
	litter_mm.name = "ForestLeafLitter"
	litter_mm.material_override = litter_mat
	litter_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm_lt := MultiMesh.new()
	mm_lt.transform_format = MultiMesh.TRANSFORM_3D
	mm_lt.mesh = litter_mesh
	mm_lt.instance_count = 480
	for i in range(480):
		var a := rng.randf_range(0.0, TAU)
		var d := rng.randf_range(1.5, 31.0)
		var lx := cos(a) * d
		var lz := sin(a) * d
		var ly := get_height_at(lx, lz)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		var sc := rng.randf_range(0.8, 1.85)
		b = b.scaled(Vector3(sc, 1.0, sc))
		mm_lt.set_instance_transform(i, Transform3D(b, Vector3(lx, ly + 0.015, lz)))
	litter_mm.multimesh = mm_lt
	add_child(litter_mm)


func _build_rocks_and_branches() -> void:
	var rock_mat := ForestMaterials.create_mossy_rock_material()
	var bark_mat := ForestMaterials.create_tree_bark_material()
	var fungi_mat := ForestMaterials.create_deadwood_fungi_material()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091

	var rock_meshes: Array[ArrayMesh] = [
		ForestVisuals.build_craggy_rock_mesh(0),
		ForestVisuals.build_craggy_rock_mesh(1),
		ForestVisuals.build_craggy_rock_mesh(2),
	]

	var rocks_root := Node3D.new()
	rocks_root.name = "ForestRocksAndBranches"
	add_child(rocks_root)

	# Preserve exact 26 StaticBody3D boulder colliders & placement, with angular fractured craggy meshes
	for i in range(26):
		var a := float(i) * 0.43 + rng.randf_range(-0.15, 0.15)
		var d := rng.randf_range(9.5, 26.0)
		var rx := cos(a) * d
		var rz := sin(a) * d
		if Vector2(rx - PLAYER_SPAWN_LOCAL.x, rz - PLAYER_SPAWN_LOCAL.z).length() < 4.5 or Vector2(rx - SHOP_LOCAL_POS.x, rz - SHOP_LOCAL_POS.z).length() < 4.5:
			continue
		var ry := get_height_at(rx, rz)
		var sc := Vector3(rng.randf_range(0.75, 1.95), rng.randf_range(0.50, 1.20), rng.randf_range(0.75, 1.85))

		var rb := StaticBody3D.new()
		rb.position = Vector3(rx, ry + sc.y * 0.22, rz)
		rb.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.0, TAU), rng.randf_range(-0.2, 0.2))
		var rmi := MeshInstance3D.new()
		rmi.mesh = rock_meshes[i % rock_meshes.size()]
		rmi.scale = sc
		rmi.material_override = rock_mat
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		rb.add_child(rmi)

		var rcol := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.72 * maxf(sc.x, sc.z) * 0.65
		rcol.shape = sph
		rb.add_child(rcol)
		rocks_root.add_child(rb)

	# Small scattered irregular forest stones & pebbles across soil and clearing edges (240 stones)
	var pebble_mm := MultiMeshInstance3D.new()
	pebble_mm.name = "ForestStonesAndPebbles"
	pebble_mm.material_override = rock_mat
	pebble_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var mm_p := MultiMesh.new()
	mm_p.transform_format = MultiMesh.TRANSFORM_3D
	mm_p.mesh = rock_meshes[0]
	mm_p.instance_count = 240
	for i in range(240):
		var a := rng.randf_range(0.0, TAU)
		var d := rng.randf_range(2.0, 29.0)
		var px := cos(a) * d
		var pz := sin(a) * d
		var py := get_height_at(px, pz)
		var sc := Vector3(rng.randf_range(0.12, 0.34), rng.randf_range(0.07, 0.22), rng.randf_range(0.11, 0.32))
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, TAU), rng.randf_range(-0.3, 0.3)))
		b = b.scaled(sc)
		mm_p.set_instance_transform(i, Transform3D(b, Vector3(px, py + sc.y * 0.12, pz)))
	pebble_mm.multimesh = mm_p
	rocks_root.add_child(pebble_mm)

	# Organic snapped/weathered fallen trunks with broken limb stubs & bracket fungi
	var log_meshes: Array[ArrayMesh] = [
		ForestVisuals.build_fallen_log_mesh(0),
		ForestVisuals.build_fallen_log_mesh(1),
		ForestVisuals.build_fallen_log_mesh(2),
	]
	var fungi_mesh := CylinderMesh.new()
	fungi_mesh.top_radius = 0.11
	fungi_mesh.bottom_radius = 0.06
	fungi_mesh.height = 0.03
	fungi_mesh.radial_segments = 7

	for i in range(18):
		var a := rng.randf_range(0.0, TAU)
		var d := rng.randf_range(8.5, 25.5)
		var lx := cos(a) * d
		var lz := sin(a) * d
		if Vector2(lx - PLAYER_SPAWN_LOCAL.x, lz - PLAYER_SPAWN_LOCAL.z).length() < 4.0 or Vector2(lx - SHOP_LOCAL_POS.x, lz - SHOP_LOCAL_POS.z).length() < 4.0:
			continue
		var ly := get_height_at(lx, lz)
		var br := MeshInstance3D.new()
		br.mesh = log_meshes[i % log_meshes.size()]
		br.material_override = bark_mat
		br.position = Vector3(lx, ly + 0.08, lz)
		br.rotation = Vector3(rng.randf_range(-0.07, 0.07), rng.randf_range(0.0, TAU), rng.randf_range(-0.07, 0.07))
		br.scale = Vector3.ONE * rng.randf_range(0.75, 1.32)
		br.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		rocks_root.add_child(br)

		# Cluster of pale shelf fungi on decayed logs
		if i % 2 == 0:
			for fi in range(3):
				var fg := MeshInstance3D.new()
				fg.mesh = fungi_mesh
				fg.material_override = fungi_mat
				fg.position = Vector3(rng.randf_range(-0.6, 0.6), 0.16, rng.randf_range(0.10, 0.18))
				fg.scale = Vector3(1.0, 1.0, 0.7) * rng.randf_range(0.6, 1.1)
				br.add_child(fg)

	# Decaying jagged mossy stumps scattered along glade margins (12 stumps)
	var stump_meshes: Array[ArrayMesh] = [
		ForestVisuals.build_decaying_stump_mesh(0),
		ForestVisuals.build_decaying_stump_mesh(1),
	]
	for i in range(12):
		var a := float(i) * (TAU / 12.0) + rng.randf_range(-0.22, 0.22)
		var d := rng.randf_range(13.5, 27.5)
		var sx := cos(a) * d
		var sz := sin(a) * d
		if Vector2(sx - PLAYER_SPAWN_LOCAL.x, sz - PLAYER_SPAWN_LOCAL.z).length() < 4.2 or Vector2(sx - SHOP_LOCAL_POS.x, sz - SHOP_LOCAL_POS.z).length() < 4.2:
			continue
		var sy := get_height_at(sx, sz)
		var st_mi := MeshInstance3D.new()
		st_mi.mesh = stump_meshes[i % stump_meshes.size()]
		st_mi.material_override = bark_mat
		st_mi.position = Vector3(sx, sy - 0.04, sz)
		st_mi.rotation.y = rng.randf_range(0.0, TAU)
		st_mi.scale = Vector3.ONE * rng.randf_range(0.82, 1.28)
		st_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		rocks_root.add_child(st_mi)


func _build_spawn_pad_and_path() -> void:
	var stone_mat := ForestMaterials.create_mossy_rock_material()

	# Natural weathered flagstone clearing pad (smooth flat polygonal slate, zero concentric sphere ripples)
	var pad := MeshInstance3D.new()
	pad.name = "ForestSpawnPad"
	pad.mesh = ForestVisuals.build_flagstone_mesh(2.05, 1.95, 0.18, 9012)
	pad.material_override = stone_mat
	var py := get_height_at(PLAYER_SPAWN_LOCAL.x, PLAYER_SPAWN_LOCAL.z)
	pad.position = Vector3(PLAYER_SPAWN_LOCAL.x, py + 0.04, PLAYER_SPAWN_LOCAL.z)
	add_child(pad)

	# Natural craggy stepping stones toward shop booth and central glade
	var steps := [
		Vector2(-1.6, 13.0), Vector2(-3.2, 11.8), Vector2(-4.7, 10.9),
		Vector2(0.0, 11.2), Vector2(0.3, 8.4), Vector2(0.1, 5.4), Vector2(-0.2, 2.4)
	]
	for si in range(steps.size()):
		var sp: Vector2 = steps[si]
		var sm := MeshInstance3D.new()
		sm.mesh = ForestVisuals.build_flagstone_mesh(0.68, 0.62, 0.11, 9100 + si * 37)
		sm.rotation.y = float(si) * 0.95
		sm.material_override = stone_mat
		sm.position = Vector3(sp.x, get_height_at(sp.x, sp.y) + 0.015, sp.y)
		add_child(sm)


func _build_shop_booth() -> void:
	var bark_mat := ForestMaterials.create_tree_bark_material()
	var sy := get_height_at(SHOP_LOCAL_POS.x, SHOP_LOCAL_POS.z)
	var booth := StaticBody3D.new()
	booth.name = "HunterShopBooth"
	booth.position = Vector3(SHOP_LOCAL_POS.x, sy, SHOP_LOCAL_POS.z)
	booth.rotation.y = deg_to_rad(32.0)
	add_child(booth)

	var wood_mat := ForestMaterials.create_timber_wood_material()
	var moss_stone_mat := ForestMaterials.create_mossy_rock_material()

	var counter := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(2.4, 0.95, 0.85)
	counter.mesh = cm
	counter.position = Vector3(0.0, 0.48, 0.0)
	counter.material_override = wood_mat
	counter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	booth.add_child(counter)

	# Stone corner plinths anchoring booth into soil
	for cx in [-1.12, 1.12]:
		var plinth := MeshInstance3D.new()
		var pm_stone := BoxMesh.new()
		pm_stone.size = Vector3(0.32, 0.18, 0.95)
		plinth.mesh = pm_stone
		plinth.position = Vector3(cx, 0.06, 0.0)
		plinth.material_override = moss_stone_mat
		booth.add_child(plinth)

	# Preserve exact HunterShopBooth collider & ShopInteractArea
	var col := CollisionShape3D.new()
	var cb := BoxShape3D.new()
	cb.size = Vector3(2.4, 1.8, 0.9)
	col.shape = cb
	col.position = Vector3(0.0, 0.9, 0.0)
	booth.add_child(col)

	for sx in [-1.1, 1.1]:
		var post := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.08
		pm.bottom_radius = 0.10
		pm.height = 2.45
		post.mesh = pm
		post.position = Vector3(sx, 1.22, -0.3)
		post.material_override = bark_mat
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		booth.add_child(post)

		# Front support posts & diagonal timber braces
		var brace := MeshInstance3D.new()
		var brm := CylinderMesh.new()
		brm.top_radius = 0.04
		brm.bottom_radius = 0.05
		brm.height = 0.85
		brace.mesh = brm
		brace.position = Vector3(sx, 2.15, 0.0)
		brace.rotation_degrees = Vector3(48.0, 0.0, 0.0)
		brace.material_override = wood_mat
		booth.add_child(brace)

	# Layered weathered plank roof instead of flat box slab
	for pi in range(5):
		var slat := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(2.88, 0.06, 0.36)
		slat.mesh = rm
		var tz := -0.62 + float(pi) * 0.32
		slat.position = Vector3(0.0, 2.52 - float(pi) * 0.055, tz)
		slat.rotation_degrees = Vector3(13.0, 0.0, 0.0)
		slat.material_override = wood_mat if (pi % 2 == 0) else bark_mat
		slat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		booth.add_child(slat)

	# Displayed decorative bow + arrow barrel prop on booth
	var bow_disp := MeshInstance3D.new()
	var bm := TorusMesh.new()
	bm.inner_radius = 0.36
	bm.outer_radius = 0.40
	bow_disp.mesh = bm
	bow_disp.position = Vector3(0.0, 1.02, 0.0)
	bow_disp.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	bow_disp.material_override = wood_mat
	booth.add_child(bow_disp)

	# Hanging iron lantern housing
	var lantern_body := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.08
	lm.bottom_radius = 0.11
	lm.height = 0.24
	lantern_body.mesh = lm
	lantern_body.position = Vector3(0.85, 2.05, 0.45)
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.95, 0.72, 0.35)
	lmat.emission_enabled = true
	lmat.emission = Color(1.0, 0.68, 0.25)
	lmat.emission_energy_multiplier = 2.4
	lantern_body.material_override = lmat
	booth.add_child(lantern_body)

	_shop_lantern = OmniLight3D.new()
	_shop_lantern.position = Vector3(0.85, 2.02, 0.45)
	_shop_lantern.light_color = Color(1.0, 0.78, 0.42)
	_shop_lantern.light_energy = 1.95
	_shop_lantern.omni_range = 7.2
	booth.add_child(_shop_lantern)

	_shop_area = Area3D.new()
	_shop_area.name = "ShopInteractArea"
	var scol := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.7
	scol.shape = sph
	scol.position = Vector3(0.0, 1.0, 0.6)
	_shop_area.add_child(scol)
	booth.add_child(_shop_area)
	_shop_area.body_entered.connect(_on_shop_body_entered)
	_shop_area.body_exited.connect(_on_shop_body_exited)


func _on_shop_body_entered(body: Node3D) -> void:
	if body and (body.has_method("get_protagonist_rig") or body.name == "Player"):
		_player_near_shop = true
		shop_interacted.emit()


func _on_shop_body_exited(body: Node3D) -> void:
	if body and (body.has_method("get_protagonist_rig") or body.name == "Player"):
		_player_near_shop = false


func _setup_audio() -> void:
	_wind_player = AudioStreamPlayer.new()
	_wind_player.name = "ForestWindAudio"
	_wind_player.stream = _create_forest_wind_stream()
	_wind_player.volume_db = -14.0
	add_child(_wind_player)

	_bird_player = AudioStreamPlayer3D.new()
	_bird_player.name = "ForestBirdAudio"
	_bird_player.stream = _create_bird_chirp_stream()
	_bird_player.volume_db = -10.0
	add_child(_bird_player)


func _process(delta: float) -> void:
	if not visible:
		return
	_bird_timer -= delta
	if _bird_timer <= 0.0:
		_bird_timer = randf_range(4.2, 8.8)
		if _bird_player and is_inside_tree():
			var ang := randf_range(0.0, TAU)
			_bird_player.position = Vector3(cos(ang) * 14.0, 6.0, sin(ang) * 14.0)
			_bird_player.pitch_scale = randf_range(0.92, 1.15)
			_bird_player.play()


func _create_forest_wind_stream() -> AudioStreamWAV:
	var rate := 22050
	var secs := 3.0
	var samples := int(rate * secs)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var prev := 0.0
	var prev2 := 0.0
	for i in range(samples):
		var t := float(i) / float(rate)
		var env := 0.72 + 0.28 * sin(t * TAU / secs)
		var white := (randf() * 2.0 - 1.0)
		prev = prev * 0.94 + white * 0.06
		prev2 = prev2 * 0.86 + prev * 0.14
		var v := int(clampf(prev2 * env * 2.2, -0.95, 0.95) * 32767.0)
		data[i * 2] = v & 0xff
		data[i * 2 + 1] = (v >> 8) & 0xff
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = samples
	wav.data = data
	return wav


func _create_bird_chirp_stream() -> AudioStreamWAV:
	var rate := 22050
	var secs := 0.65
	var samples := int(rate * secs)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var phase := 0.0
	for i in range(samples):
		var t := float(i) / float(rate)
		var chirp1 := exp(-pow((t - 0.11) * 24.0, 2.0))
		var chirp2 := exp(-pow((t - 0.34) * 22.0, 2.0))
		var freq := 2450.0 + sin(t * 52.0) * 520.0 + t * 480.0
		phase += TAU * freq / float(rate)
		var s := sin(phase) * (chirp1 + chirp2 * 0.85) * 0.38
		var v := int(clampf(s, -0.95, 0.95) * 32767.0)
		data[i * 2] = v & 0xff
		data[i * 2 + 1] = (v >> 8) & 0xff
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav
