extends RefCounted
class_name Cage05ForestVisuals

const ForestMaterials = preload("res://Game/Cage05/ForestMaterials.gd")


static func _append_curved_tube(
	st: SurfaceTool,
	points: Array[Vector3],
	radii: Array[float],
	sides: int,
	twist_rate: float,
	flute_amp: float,
	rng: RandomNumberGenerator,
	uv_v_scale: float = 1.0,
	cap_end_jagged: bool = false
) -> void:
	if points.size() < 2:
		return
	var rings: Array[Array] = []
	var accum_len := 0.0
	var prev_up := Vector3.UP
	for i in range(points.size()):
		var tangent: Vector3
		if i == 0:
			tangent = (points[1] - points[0]).normalized()
		elif i == points.size() - 1:
			tangent = (points[i] - points[i - 1]).normalized()
		else:
			tangent = (points[i + 1] - points[i - 1]).normalized()
		if tangent.length_squared() < 0.0001:
			tangent = Vector3.UP
		if i > 0:
			accum_len += points[i].distance_to(points[i - 1])

		var ref := Vector3.RIGHT if absf(tangent.dot(Vector3.UP)) > 0.92 else Vector3.UP
		var side_a := tangent.cross(ref).normalized()
		var side_b := tangent.cross(side_a).normalized()
		if i > 0 and prev_up.length_squared() > 0.1:
			side_a = (prev_up - tangent * prev_up.dot(tangent)).normalized()
			if side_a.length_squared() < 0.01:
				side_a = tangent.cross(ref).normalized()
			side_b = tangent.cross(side_a).normalized()
		prev_up = side_a

		var ring_pts: Array[Dictionary] = []
		var r_base := radii[i]
		for s in range(sides + 1):
			var u := float(s) / float(sides)
			var ang := u * TAU + accum_len * twist_rate
			var flute := 1.0 + sin(ang * 5.0 + float(i) * 0.7) * flute_amp + rng.randf_range(-0.04, 0.04) * flute_amp * 4.0
			var rr := maxf(0.012, r_base * flute)
			var radial := side_a * cos(ang) + side_b * sin(ang)
			var offset_y := 0.0
			if cap_end_jagged and i == points.size() - 1:
				offset_y = rng.randf_range(-0.08, 0.14)
			var pos := points[i] + radial * rr + tangent * offset_y
			ring_pts.append({"pos": pos, "uv": Vector2(u, accum_len * uv_v_scale)})
		rings.append(ring_pts)

	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for s in range(sides):
			var a: Dictionary = r0[s]
			var b: Dictionary = r0[s + 1]
			var c: Dictionary = r1[s + 1]
			var d: Dictionary = r1[s]
			st.set_uv(a["uv"]); st.add_vertex(a["pos"])
			st.set_uv(b["uv"]); st.add_vertex(b["pos"])
			st.set_uv(c["uv"]); st.add_vertex(c["pos"])
			st.set_uv(a["uv"]); st.add_vertex(a["pos"])
			st.set_uv(c["uv"]); st.add_vertex(c["pos"])
			st.set_uv(d["uv"]); st.add_vertex(d["pos"])


static func _append_curved_leaf_spray(st: SurfaceTool, center: Vector3, spray_scale: float, rng: RandomNumberGenerator) -> void:
	# Cluster of 4 curved/angled intersecting leaf-spray quads per canopy node (natural asymmetric depth)
	for qi in range(4):
		var yaw := rng.randf_range(0.0, TAU)
		var pitch := rng.randf_range(-0.52, 0.52)
		var roll := rng.randf_range(-0.42, 0.42)
		var basis := Basis.from_euler(Vector3(pitch, yaw, roll))
		var q_off := Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.28, 0.32), rng.randf_range(-0.35, 0.35)) * spray_scale
		var w := rng.randf_range(0.95, 1.48) * spray_scale
		var h := rng.randf_range(0.75, 1.22) * spray_scale
		var arch := rng.randf_range(0.14, 0.34) * spray_scale

		# 2x2 grid quad slightly cupped/curved in Z so canopy catches light non-uniformly
		var p00 := center + q_off + basis * Vector3(-w, -h * 0.6, arch)
		var p10 := center + q_off + basis * Vector3(0.0, -h * 0.65, -arch * 0.4)
		var p20 := center + q_off + basis * Vector3(w, -h * 0.6, arch)
		var p01 := center + q_off + basis * Vector3(-w, h * 0.6, arch * 0.7)
		var p11 := center + q_off + basis * Vector3(0.0, h * 0.72, -arch * 0.5)
		var p21 := center + q_off + basis * Vector3(w, h * 0.6, arch * 0.7)

		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p00)
		st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(p10)
		st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p11)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p00)
		st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p11)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p01)

		st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(p10)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p20)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p21)
		st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(p10)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p21)
		st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p11)


static func build_organic_tree_variant(variant_idx: int) -> Dictionary:
	# Normalized ~10m base-height ancient woodland tree: gnarled crooked trunk, flared exposed roots,
	# forked crown limbs, snapped deadwood stubs, and multi-layered canopy spray clusters.
	var rng := RandomNumberGenerator.new()
	rng.seed = 31000 + variant_idx * 1777

	var trunk_st := SurfaceTool.new()
	trunk_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var canopy_st := SurfaceTool.new()
	canopy_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var lean_x := rng.randf_range(-0.65, 0.65)
	var lean_z := rng.randf_range(-0.65, 0.65)
	var mid_bow_x := rng.randf_range(-0.45, 0.45)
	var mid_bow_z := rng.randf_range(-0.45, 0.45)

	var trunk_pts: Array[Vector3] = [
		Vector3(0.0, -0.35, 0.0),
		Vector3(mid_bow_x * 0.25, 1.1, mid_bow_z * 0.25),
		Vector3(mid_bow_x * 0.72, 2.9, mid_bow_z * 0.72),
		Vector3(mid_bow_x * 0.95 + lean_x * 0.28, 4.8, mid_bow_z * 0.95 + lean_z * 0.28),
		Vector3(mid_bow_x * 0.75 + lean_x * 0.62, 6.6, mid_bow_z * 0.75 + lean_z * 0.62),
		Vector3(lean_x * 0.92, 8.3, lean_z * 0.92),
	]
	var trunk_radii: Array[float] = [0.62, 0.42, 0.34, 0.29, 0.23, 0.14]
	_append_curved_tube(trunk_st, trunk_pts, trunk_radii, 12, 0.28, 0.14, rng, 0.42, false)

	# 5-6 gnarled surface buttress roots tucked smoothly out of the lower trunk collar
	var root_count := 5 + (variant_idx % 2)
	for ri in range(root_count):
		var ra := float(ri) * (TAU / float(root_count)) + rng.randf_range(-0.26, 0.26)
		var rdir := Vector3(cos(ra), 0.0, sin(ra))
		var side := Vector3(-rdir.z, 0.0, rdir.x)
		var rlen := rng.randf_range(1.45, 2.35)
		var bend := rng.randf_range(-0.32, 0.32)
		var r_pts: Array[Vector3] = [
			Vector3(0.0, 0.72, 0.0) + rdir * 0.06,
			rdir * (rlen * 0.26) + side * (bend * 0.2) + Vector3(0.0, 0.34, 0.0),
			rdir * (rlen * 0.56) + side * (bend * 0.55) + Vector3(0.0, 0.12, 0.0),
			rdir * (rlen * 0.82) + side * (bend * 0.85) + Vector3(0.0, 0.01, 0.0),
			rdir * rlen + side * bend + Vector3(0.0, -0.26, 0.0),
		]
		var r_rad: Array[float] = [0.24, 0.17, 0.115, 0.068, 0.025]
		_append_curved_tube(trunk_st, r_pts, r_rad, 9, 0.12, 0.08, rng, 0.55, false)

	# Crown fork boughs + asymmetric horizontal limbs + jagged broken deadwood stubs
	var limb_count := rng.randi_range(6, 8)
	for li in range(limb_count):
		var t_h := rng.randf_range(0.50, 0.96)
		var idx_f := clampf(t_h * 4.5, 1.0, 4.9)
		var i0 := int(floor(idx_f))
		var i1 := mini(i0 + 1, trunk_pts.size() - 1)
		var origin := trunk_pts[i0].lerp(trunk_pts[i1], idx_f - float(i0))
		var ang := float(li) * (TAU / float(limb_count)) + rng.randf_range(-0.42, 0.42)
		var hdir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-hdir.z, 0.0, hdir.x)
		var reach := rng.randf_range(2.2, 3.8) * (1.15 - t_h * 0.42)
		var rise := rng.randf_range(0.95, 2.35)
		var is_dead_stub := (li == limb_count - 1)

		if is_dead_stub:
			var stub_pts: Array[Vector3] = [
				origin,
				origin + hdir * (reach * 0.35) + Vector3(0.0, -0.18, 0.0),
				origin + hdir * (reach * 0.62) + Vector3(0.0, 0.12, 0.0),
			]
			_append_curved_tube(trunk_st, stub_pts, [0.13, 0.085, 0.048], 6, 0.22, 0.10, rng, 0.55, true)
			continue

		var mid_p := origin + hdir * (reach * 0.48) + side * rng.randf_range(-0.4, 0.4) + Vector3(0.0, rise * 0.55, 0.0)
		var tip_p := origin + hdir * reach + side * rng.randf_range(-0.6, 0.6) + Vector3(0.0, rise, 0.0)
		var b_pts: Array[Vector3] = [origin, mid_p, tip_p]
		var b_r0 := clampf(0.18 * (1.2 - t_h * 0.45), 0.09, 0.18)
		_append_curved_tube(trunk_st, b_pts, [b_r0, b_r0 * 0.62, b_r0 * 0.24], 7, 0.2, 0.08, rng, 0.5, false)

		# Secondary sub-twigs + layered leaf clusters along mid and outer limbs
		var twig_ang := ang + rng.randf_range(-0.9, 0.9)
		var twig_dir := Vector3(cos(twig_ang), rng.randf_range(0.15, 0.45), sin(twig_ang)).normalized()
		var sub_tip := mid_p + twig_dir * rng.randf_range(1.1, 1.75)
		_append_curved_tube(trunk_st, [mid_p, sub_tip], [b_r0 * 0.5, b_r0 * 0.16], 5, 0.1, 0.05, rng, 0.6, false)

		_append_curved_leaf_spray(canopy_st, tip_p, rng.randf_range(1.35, 1.95), rng)
		_append_curved_leaf_spray(canopy_st, sub_tip, rng.randf_range(1.05, 1.55), rng)
		_append_curved_leaf_spray(canopy_st, mid_p.lerp(tip_p, 0.55) + Vector3(0.0, 0.35, 0.0), rng.randf_range(1.1, 1.65), rng)

	# Upper crown canopy cap
	var apex := trunk_pts[trunk_pts.size() - 1]
	_append_curved_leaf_spray(canopy_st, apex + Vector3(0.0, 0.95, 0.0), 1.85, rng)
	_append_curved_leaf_spray(canopy_st, apex + Vector3(0.55, 0.45, -0.45), 1.45, rng)

	trunk_st.generate_normals()
	canopy_st.generate_normals()
	return {
		"trunk": trunk_st.commit(),
		"canopy": canopy_st.commit(),
	}


static func build_flagstone_mesh(radius_x: float, radius_z: float, thickness: float, seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var sides := 14
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top_pts: Array[Vector3] = []
	var bot_pts: Array[Vector3] = []
	for i in range(sides):
		var a := float(i) * TAU / float(sides)
		var r_jitter := rng.randf_range(0.84, 1.12)
		var px := cos(a) * radius_x * r_jitter
		var pz := sin(a) * radius_z * r_jitter
		var h_jit := rng.randf_range(-0.015, 0.015)
		top_pts.append(Vector3(px, thickness * 0.5 + h_jit, pz))
		bot_pts.append(Vector3(px * 1.06, -thickness * 0.5, pz * 1.06))
	var center_top := Vector3(0.0, thickness * 0.5 + 0.012, 0.0)
	for i in range(sides):
		var ni := (i + 1) % sides
		var t0 := top_pts[i]
		var t1 := top_pts[ni]
		var b0 := bot_pts[i]
		var b1 := bot_pts[ni]
		# Top uneven cap
		st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(center_top)
		st.set_uv(Vector2(t0.x, t0.z)); st.add_vertex(t0)
		st.set_uv(Vector2(t1.x, t1.z)); st.add_vertex(t1)
		# Bevel rim
		st.set_uv(Vector2(t0.x, 0.5)); st.add_vertex(t0)
		st.set_uv(Vector2(b0.x, 0.0)); st.add_vertex(b0)
		st.set_uv(Vector2(b1.x, 0.0)); st.add_vertex(b1)
		st.set_uv(Vector2(t0.x, 0.5)); st.add_vertex(t0)
		st.set_uv(Vector2(b1.x, 0.0)); st.add_vertex(b1)
		st.set_uv(Vector2(t1.x, 0.5)); st.add_vertex(t1)
	st.generate_normals()
	return st.commit()


static func build_craggy_rock_mesh(variant_idx: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 44100 + variant_idx * 919
	var sphere := SphereMesh.new()
	sphere.radius = 0.88
	sphere.height = 1.24 if variant_idx != 1 else 0.86
	sphere.radial_segments = 16
	sphere.rings = 10

	var base_arr := sphere.surface_get_arrays(0)
	var verts: PackedVector3Array = base_arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = base_arr[Mesh.ARRAY_INDEX]

	var fnl := FastNoiseLite.new()
	fnl.seed = 9800 + variant_idx * 131
	fnl.noise_type = FastNoiseLite.TYPE_CELLULAR
	fnl.frequency = 1.15 if variant_idx == 0 else 1.48
	fnl.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB

	var fnl2 := FastNoiseLite.new()
	fnl2.seed = 12300 + variant_idx * 257
	fnl2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fnl2.frequency = 1.9

	var displaced := PackedVector3Array()
	displaced.resize(verts.size())
	var scale_bias := Vector3(1.15, 0.85, 1.05)
	if variant_idx == 1:
		scale_bias = Vector3(1.38, 0.58, 1.18)
	elif variant_idx == 2:
		scale_bias = Vector3(0.95, 1.18, 0.92)

	for i in range(verts.size()):
		var p := verts[i]
		var dir := p.normalized()
		var n1 := fnl.get_noise_3dv(dir * 1.4)
		var n2 := fnl2.get_noise_3dv(dir * 2.2)
		# Stratified angular planes: flatten top slightly, sharpen ridges
		var stratum := floorf((p.y + 1.0) * 5.0) * 0.035
		var disp := 0.82 + absf(n1) * 0.42 + n2 * 0.16 + stratum
		var q := p * disp * scale_bias
		if q.y < -0.18:
			q.y *= 0.65
		displaced[i] = q

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ti in range(0, idx.size(), 3):
		var v0 := displaced[idx[ti]]
		var v1 := displaced[idx[ti + 1]]
		var v2 := displaced[idx[ti + 2]]
		st.set_uv(Vector2(v0.x + v0.z, v0.y)); st.add_vertex(v0)
		st.set_uv(Vector2(v1.x + v1.z, v1.y)); st.add_vertex(v1)
		st.set_uv(Vector2(v2.x + v2.z, v2.y)); st.add_vertex(v2)
	st.generate_normals()
	return st.commit()


static func build_fern_rosette_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7731

	# 10 outer arching fronds + 5 younger steeper inner fronds forming a real 3D rosette
	for ring in range(2):
		var count := 10 if ring == 0 else 5
		for fi in range(count):
			var ang := float(fi) * (TAU / float(count)) + (0.31 if ring == 1 else 0.0) + rng.randf_range(-0.18, 0.18)
			var fdir := Vector3(cos(ang), 0.0, sin(ang))
			var side := Vector3(-fdir.z, 0.0, fdir.x)
			var length := rng.randf_range(0.68, 1.02) if ring == 0 else rng.randf_range(0.46, 0.68)
			var width := rng.randf_range(0.18, 0.25)
			var arch_h := rng.randf_range(0.28, 0.42) if ring == 0 else rng.randf_range(0.40, 0.56)
			var droop := 0.14 if ring == 0 else 0.28

			# 4-segment curved frond ribbon from crown (v=1) to arched tip (v=0)
			var segs := 4
			for si in range(segs):
				var t0 := float(si) / float(segs)
				var t1 := float(si + 1) / float(segs)
				var p0 := fdir * (t0 * length) + Vector3(0.0, sin(t0 * PI * 0.72) * arch_h + (t0 * droop if ring == 1 else -pow(t0, 2.2) * 0.16), 0.0)
				var p1 := fdir * (t1 * length) + Vector3(0.0, sin(t1 * PI * 0.72) * arch_h + (t1 * droop if ring == 1 else -pow(t1, 2.2) * 0.16), 0.0)
				var w0 := width * (1.0 - t0 * 0.18)
				var w1 := width * (1.0 - t1 * 0.18)
				var cup0 := Vector3(0.0, 0.03 * (1.0 - t0), 0.0)
				var cup1 := Vector3(0.0, 0.03 * (1.0 - t1), 0.0)

				var a := p0 - side * w0 + cup0
				var b := p0 + side * w0 + cup0
				var c := p1 + side * w1 + cup1
				var d := p1 - side * w1 + cup1
				var uv_v0 := 1.0 - t0
				var uv_v1 := 1.0 - t1
				st.set_uv(Vector2(0.0, uv_v0)); st.add_vertex(a)
				st.set_uv(Vector2(1.0, uv_v0)); st.add_vertex(b)
				st.set_uv(Vector2(1.0, uv_v1)); st.add_vertex(c)
				st.set_uv(Vector2(0.0, uv_v0)); st.add_vertex(a)
				st.set_uv(Vector2(1.0, uv_v1)); st.add_vertex(c)
				st.set_uv(Vector2(0.0, uv_v1)); st.add_vertex(d)

	st.generate_normals()
	return st.commit()


static func build_wild_grass_clump_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8841
	# 4 outward-tilted, lightly arched intersecting grass strips so tuft looks organic from all angles
	for ci in range(4):
		var ang := float(ci) * (PI / 4.0) + rng.randf_range(-0.18, 0.18)
		var fdir := Vector3(cos(ang), 0.0, sin(ang))
		var perp := Vector3(-fdir.z, 0.0, fdir.x)
		var off := perp * rng.randf_range(-0.14, 0.14)
		var half_w := rng.randf_range(0.32, 0.44)
		var h := rng.randf_range(0.46, 0.68)
		var bend := perp * rng.randf_range(0.08, 0.18)

		var p0 := off - fdir * half_w
		var p1 := off + fdir * half_w
		var pm0 := off - fdir * (half_w * 0.92) + Vector3(0.0, h * 0.55, 0.0) + bend * 0.35
		var pm1 := off + fdir * (half_w * 0.92) + Vector3(0.0, h * 0.55, 0.0) + bend * 0.35
		var pt0 := off - fdir * (half_w * 0.85) + Vector3(0.0, h, 0.0) + bend
		var pt1 := off + fdir * (half_w * 0.85) + Vector3(0.0, h, 0.0) + bend

		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p1)
		st.set_uv(Vector2(1.0, 0.45)); st.add_vertex(pm1)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 0.45)); st.add_vertex(pm1)
		st.set_uv(Vector2(0.0, 0.45)); st.add_vertex(pm0)

		st.set_uv(Vector2(0.0, 0.45)); st.add_vertex(pm0)
		st.set_uv(Vector2(1.0, 0.45)); st.add_vertex(pm1)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(pt1)
		st.set_uv(Vector2(0.0, 0.45)); st.add_vertex(pm0)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(pt1)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(pt0)

	st.generate_normals()
	return st.commit()


static func build_forest_bush_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 55391
	for i in range(6):
		var a := float(i) * (TAU / 6.0) + rng.randf_range(-0.3, 0.3)
		var r := rng.randf_range(0.22, 0.55)
		var c := Vector3(cos(a) * r, rng.randf_range(0.32, 0.72), sin(a) * r)
		_append_curved_leaf_spray(st, c, rng.randf_range(0.45, 0.72), rng)
	_append_curved_leaf_spray(st, Vector3(0.0, 0.78, 0.0), 0.65, rng)
	st.generate_normals()
	return st.commit()


static func build_fallen_log_mesh(variant_idx: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 61900 + variant_idx * 409
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var length := rng.randf_range(3.2, 4.8)
	var r0 := rng.randf_range(0.18, 0.28)
	var pts: Array[Vector3] = [
		Vector3(-length * 0.5, 0.02, 0.0),
		Vector3(-length * 0.15, 0.06, rng.randf_range(-0.14, 0.14)),
		Vector3(length * 0.20, 0.04, rng.randf_range(-0.16, 0.16)),
		Vector3(length * 0.5, 0.01, rng.randf_range(-0.1, 0.1)),
	]
	_append_curved_tube(st, pts, [r0, r0 * 0.88, r0 * 0.72, r0 * 0.45], 9, 0.25, 0.11, rng, 0.65, true)

	# Add 2 broken short branch stubs jutting from fallen trunk
	for bi in range(2):
		var bp := pts[1 + bi]
		var bdir := Vector3(rng.randf_range(0.2, 0.6), rng.randf_range(0.55, 0.9), rng.randf_range(-0.6, 0.6)).normalized()
		_append_curved_tube(st, [bp, bp + bdir * 0.55], [r0 * 0.42, r0 * 0.14], 5, 0.1, 0.08, rng, 0.6, true)

	st.generate_normals()
	return st.commit()


static func build_decaying_stump_mesh(variant_idx: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 71400 + variant_idx * 503
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := rng.randf_range(0.85, 1.45)
	var r := rng.randf_range(0.32, 0.48)
	_append_curved_tube(
		st,
		[Vector3(0.0, -0.22, 0.0), Vector3(0.02, h * 0.38, -0.02), Vector3(-0.03, h, 0.03)],
		[r * 1.45, r * 0.95, r * 0.78],
		10,
		0.3,
		0.15,
		rng,
		0.5,
		true
	)
	for ri in range(4):
		var ra := float(ri) * (TAU / 4.0) + rng.randf_range(-0.35, 0.35)
		var rdir := Vector3(cos(ra), 0.0, sin(ra))
		_append_curved_tube(
			st,
			[rdir * 0.18 + Vector3(0.0, 0.42, 0.0), rdir * 0.75 + Vector3(0.0, 0.10, 0.0), rdir * 1.35 + Vector3(0.0, -0.18, 0.0)],
			[r * 0.42, r * 0.24, r * 0.08],
			6,
			0.12,
			0.10,
			rng,
			0.6,
			false
		)
	st.generate_normals()
	return st.commit()


static func build_leaf_litter_patch_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 0.95
	# Subtle cupped uneven quad sitting close to soil
	var p0 := Vector3(-half, 0.025, -half)
	var p1 := Vector3(half, 0.015, -half)
	var p2 := Vector3(half, 0.032, half)
	var p3 := Vector3(-half, 0.018, half)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p1)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p2)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p2)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p3)
	st.generate_normals()
	return st.commit()


static func build_climbing_vine_mesh(height: float, radius: float, seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	var rads: Array[float] = []
	var steps := 10
	var start_a := rng.randf_range(0.0, TAU)
	for i in range(steps):
		var t := float(i) / float(steps - 1)
		var a := start_a + t * TAU * 1.15 + sin(t * 7.0) * 0.35
		var rr := radius * lerpf(1.12, 0.94, t)
		pts.append(Vector3(cos(a) * rr, t * height, sin(a) * rr))
		rads.append(lerpf(0.036, 0.016, t))
	_append_curved_tube(st, pts, rads, 5, 0.0, 0.08, rng, 0.8, false)
	st.generate_normals()
	return st.commit()


static func add_forest_atmosphere_particles(parent_node: Node3D) -> void:
	# 1. Sunlit drifting forest pollen & dust motes
	var motes := GPUParticles3D.new()
	motes.name = "ForestSunlitMotes"
	motes.amount = 110
	motes.lifetime = 6.5
	motes.preprocess = 2.0
	motes.visibility_aabb = AABB(Vector3(-28.0, -1.0, -28.0), Vector3(56.0, 14.0, 56.0))
	var mote_pm := ParticleProcessMaterial.new()
	mote_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mote_pm.emission_box_extents = Vector3(22.0, 4.5, 22.0)
	mote_pm.gravity = Vector3(0.04, 0.02, -0.02)
	mote_pm.initial_velocity_min = 0.06
	mote_pm.initial_velocity_max = 0.22
	mote_pm.direction = Vector3(0.7, 0.3, 0.4)
	mote_pm.spread = 180.0
	mote_pm.scale_min = 0.55
	mote_pm.scale_max = 1.25
	motes.process_material = mote_pm
	motes.position = Vector3(0.0, 3.6, 0.0)

	var mote_mesh := QuadMesh.new()
	mote_mesh.size = Vector2(0.045, 0.045)
	var mote_mat := StandardMaterial3D.new()
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.albedo_color = Color(0.95, 0.88, 0.62, 0.38)
	mote_mat.no_depth_test = false
	mote_mesh.material = mote_mat
	motes.draw_pass_1 = mote_mesh
	parent_node.add_child(motes)

	# 2. Gentle falling woodland leaves drifting from upper canopy
	var leaves := GPUParticles3D.new()
	leaves.name = "ForestFallingLeaves"
	leaves.amount = 48
	leaves.lifetime = 8.5
	leaves.preprocess = 3.0
	leaves.visibility_aabb = AABB(Vector3(-30.0, -1.0, -30.0), Vector3(60.0, 16.0, 60.0))
	var leaf_pm := ParticleProcessMaterial.new()
	leaf_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	leaf_pm.emission_box_extents = Vector3(22.0, 1.5, 22.0)
	leaf_pm.gravity = Vector3(0.18, -0.58, 0.08)
	leaf_pm.initial_velocity_min = 0.15
	leaf_pm.initial_velocity_max = 0.48
	leaf_pm.direction = Vector3(0.6, -1.0, 0.3)
	leaf_pm.spread = 45.0
	leaf_pm.angular_velocity_min = -1.8
	leaf_pm.angular_velocity_max = 1.8
	leaf_pm.scale_min = 0.75
	leaf_pm.scale_max = 1.35
	leaves.process_material = leaf_pm
	leaves.position = Vector3(0.0, 9.8, 0.0)

	var leaf_mesh := QuadMesh.new()
	leaf_mesh.size = Vector2(0.16, 0.11)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf_mat.roughness = 0.85
	leaf_mat.albedo_color = Color(0.32, 0.22, 0.09, 1.0)
	leaf_mesh.material = leaf_mat
	leaves.draw_pass_1 = leaf_mesh
	parent_node.add_child(leaves)


static func apply_visual_forest_lighting(forest_node: Node3D) -> void:
	if not forest_node or not forest_node.is_inside_tree():
		return
	var scene_root := forest_node.get_tree().current_scene
	if not scene_root:
		return

	var world_env := scene_root.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env and world_env.environment:
		var env := world_env.environment
		# Upgrade forest sky & fog for natural atmospheric woodland depth (zero neon wash)
		if env.background_mode == Environment.BG_SKY and env.sky and env.sky.sky_material is ProceduralSkyMaterial:
			var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
			sky_mat.sky_top_color = Color(0.11, 0.18, 0.28)
			sky_mat.sky_horizon_color = Color(0.24, 0.30, 0.28)
			sky_mat.ground_bottom_color = Color(0.03, 0.05, 0.04)
			sky_mat.ground_horizon_color = Color(0.14, 0.18, 0.13)
			sky_mat.sun_angle_max = 10.0
			sky_mat.sun_curve = 0.14

		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.32, 0.38, 0.36)
		env.ambient_light_energy = 1.18
		env.ambient_light_sky_contribution = 0.72
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		# Cavity/root AO is built into terrain, bark, rock & grass shaders to preserve 50+ FPS on Adreno X1-45
		env.ssao_enabled = false
		env.glow_enabled = false
		env.glow_intensity = 0.22
		env.glow_bloom = 0.03
		env.glow_hdr_threshold = 1.2
		env.fog_enabled = true
		env.fog_light_color = Color(0.22, 0.29, 0.27)
		env.fog_density = 0.0155
		env.fog_sky_affect = 0.45
		env.fog_aerial_perspective = 0.62
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.02
		env.adjustment_contrast = 1.05
		env.adjustment_saturation = 0.88

	var dir_light := scene_root.get_node_or_null("Directional_Light") as DirectionalLight3D
	if dir_light:
		dir_light.light_color = Color(1.0, 0.92, 0.77)
		dir_light.light_energy = 1.95
		dir_light.rotation_degrees = Vector3(-42.0, -58.0, 0.0)
		dir_light.shadow_enabled = true
		dir_light.shadow_blur = 1.4
		dir_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		dir_light.directional_shadow_max_distance = 28.0


static func build_ruin_landmarks_and_mist(forest_node: Node3D) -> void:
	if not forest_node or forest_node.get_node_or_null("ForestRuinLandmarks") != null:
		return
	var root := Node3D.new()
	root.name = "ForestRuinLandmarks"
	forest_node.add_child(root)

	var stone_mat := ForestMaterials.create_mossy_rock_material()
	var pillar_spots := [
		{"pos": Vector3(-3.2, 0.0, 4.5), "h": 3.4, "tilt": Vector3(4.0, 12.0, -3.0)},
		{"pos": Vector3(3.4, 0.0, 4.2), "h": 2.9, "tilt": Vector3(-3.0, -18.0, 5.0)},
		{"pos": Vector3(-9.5, 0.0, -4.5), "h": 4.2, "tilt": Vector3(2.0, 35.0, -6.0)},
		{"pos": Vector3(9.8, 0.0, -5.2), "h": 3.8, "tilt": Vector3(-4.0, -25.0, 3.0)},
	]
	for idx in range(pillar_spots.size()):
		var cfg: Dictionary = pillar_spots[idx]
		var p: Vector3 = cfg["pos"]
		var y: float = float(forest_node.call("get_height_at", p.x, p.z)) if forest_node.has_method("get_height_at") else 0.0
		var body := StaticBody3D.new()
		body.name = "RuinPillar_%d" % idx
		body.position = Vector3(p.x, y + float(cfg["h"]) * 0.45, p.z)
		body.rotation_degrees = cfg["tilt"]
		root.add_child(body)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.85, float(cfg["h"]), 0.85)
		mi.mesh = bm
		mi.material_override = stone_mat
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = bm.size
		cs.shape = bs
		body.add_child(cs)

	# Lightweight ground-level mist
	var mist := CPUParticles3D.new()
	mist.name = "GroundMist"
	mist.amount = 6 if OS.has_feature("mobile") else 10
	mist.lifetime = 6.0
	mist.position = Vector3(0.0, 0.55, 2.0)
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(16.0, 0.25, 16.0)
	mist.gravity = Vector3(0.0, 0.01, 0.0)
	mist.initial_velocity_min = 0.06
	mist.initial_velocity_max = 0.16
	var qm := QuadMesh.new()
	qm.size = Vector2(2.6, 1.1)
	var mmat := StandardMaterial3D.new()
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mmat.albedo_color = Color(0.55, 0.65, 0.62, 0.09)
	qm.material = mmat
	mist.mesh = qm
	root.add_child(mist)
