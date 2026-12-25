# CAGE 05 — FINAL OPTIMIZATION REPORT

**Hardware / Renderer:** Qualcomm Adreno X1-45 GPU, Godot `4.7.2.stable` Forward+ Vulkan  
**Resolution / VSync:** `1920×1080` (`scaling_3d_scale = 0.72`, `MSAA_DISABLED`), `VSYNC_DISABLED`, isolated `--user-data-dir`

---

## 1. Implementation Summary
- **Backed up:** `Game/Cage05/ForestRegion.gd` → `scratch/backup_c05_batch_20261222/`.
- **Modified:** `Game/Cage05/ForestRegion.gd` ONLY.
  - Kept the 10 inner-glade trees (`idx < inner_count`) individually rendered with `StaticBody3D` colliders and trunk shadows.
  - Batched all **38 outer-ring trees** (`idx >= inner_count`) into `MultiMeshInstance3D` batches (`RingTreeTrunks_0..3` + `RingTreeCanopy_<v>_<m>`), preserving exact `Transform3D` (position, rotation, scale), exact `bark_mat` / `leaf_mats[idx % 3]`, and exact `StaticBody3D` + `CylinderShape3D` colliders.

---

## 2. Repeatable `1920×1080` Benchmark Results (Before vs After)

| Run | Before Batching (`task-6400`) | After `MultiMeshInstance3D` Batching (`task-6431`) |
|---|---|---|
| **Run 1** | `55.2` avg / `49.4` min / `49.4` 1% low (`1.80 ms` CPU, `17.05 ms` GPU, `298` DC, `625` obj) | `53.8` avg / `49.0` min / `49.0` 1% low (`1.85 ms` CPU, `17.45 ms` GPU, `298` DC, `609` obj) |
| **Run 2** | `54.4` avg / `43.9` min / `43.9` 1% low (`2.00 ms` CPU, `17.45 ms` GPU, `349` DC, `677` obj) | `53.4` avg / `40.8` min / `40.8` 1% low (`1.95 ms` CPU, `17.90 ms` GPU, `335` DC, `646` obj) |
| **Run 3** | `54.6` avg / `45.3` min / `45.3` 1% low (`2.00 ms` CPU, `17.55 ms` GPU, `328` DC, `655` obj) | `53.5` avg / `47.0` min / `47.0` 1% low (`1.95 ms` CPU, `17.90 ms` GPU, `322` DC, `632` obj) |

---

## 3. Target Assessment & Remaining Bottleneck
- **60 FPS Target (`1920×1080`):** **NOT REACHED** (`53.4–53.8 FPS`, `17.45–17.90 ms` GPU vs `16.67 ms` budget).
- **Root Cause:** Although `MultiMeshInstance3D` batching reduced scene objects (`625–677` → `609–646`), GPU frame time stayed at `~17.5–17.9 ms`. On Qualcomm Adreno X1-45, the remaining bottleneck is **pixel/fragment shader & overdraw cost** from the procedural `ShaderMaterial`s in `ForestMaterials.gd` (multi-octave ground shader, alpha-scissor grass/fern/leaf cutout overdraw, and fog/lighting pass) rather than outer-ring tree draw calls.
- Per project rules (`scaling_3d_scale` kept at `0.72`, no forest density reduction), we stopped without degrading visual quality.

---

## 4. Visual Comparison & Protection Verification
- **Before Batching:** `scratch/c05_c07_shots/cage05_upgraded.png`
- **After Batching:** `scratch/c05_c07_shots/cage05_after_batch.png` (visually identical horizon, ruin pillars, mist, and foliage).
- **Protected-File Hashes:** `PROTECTED_HASH_CHECK=PASS (141/141 non-C05/C07 protected files identical)`; real `user://the_cage_save.json` untouched.
- **Android Testing:** **NOT TESTED** (`ADB_NOT_INSTALLED`).
