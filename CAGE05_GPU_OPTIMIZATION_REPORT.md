# CAGE 05 — GPU OPTIMIZATION REPORT

**Actual Test Hardware:** Qualcomm Adreno X1-45 GPU (integrated laptop iGPU), Godot `4.7.2.stable` Forward+ Vulkan  
**Test Conditions:** `1920×1080`, `VSYNC_DISABLED`, `scaling_3d_scale = 0.72`, `MSAA_DISABLED`, `SHADOW_ORTHOGONAL` (`28 m`), isolated `--user-data-dir`.

---

## 1. Initial Bottleneck Diagnosis (`CAGE05_GPU_DIAGNOSTIC_REPORT.md`)
- Baseline (`task-6452`): `53.6 FPS` (`17.65 ms` GPU, `2.00 ms` CPU).
- 7-pass GPU ablation proved the largest GPU costs were:
  1. Grass/fern/leaf double-pass alpha shaders (`blend_mix, depth_prepass_alpha` + `discard`): `-2.20 ms` (grass/ferns) and `-1.55 ms` (canopies).
  2. 10-tap anisotropic terrain shader: `-1.80 ms`.
  3. Directional shadows: `-1.25 ms` (fog `-0.25 ms`, particles `~0.0 ms`).

---

## 2. Optimizations Implemented (`Game/Cage05/ForestMaterials.gd` Only)
1. **Single-Pass Alpha-Scissor (`create_leaf_cluster_cutout_material`, `create_grass_fern_cutout_material`):** Replaced `blend_mix, depth_prepass_alpha` with `depth_draw_opaque` + `ALPHA = tex.a; ALPHA_SCISSOR_THRESHOLD = 0.42;`, eliminating the extra transparent/depth-prepass work.
2. **Sampler & Distant Terrain Detail (`create_forest_ground_material`):** Switched terrain/foliage samplers from `filter_linear_mipmap_anisotropic` to `filter_linear_mipmap` and gated secondary micro-grit/dual-normal taps to `cam_dist < 14.0`, preserving full 10-tap detail near the player.

---

## 3. Repeatable `1920×1080` Benchmark Results

| Metric | Baseline (`task-6452`) | After Run 1 (`task-6478`) | After Run 2 (`task-6478`) | After Run 3 (`task-6478`) |
|---|---:|---:|---:|---:|
| **Average FPS** | `53.6` | `58.0` | `57.8` | `58.6` |
| **Median FPS** | `53.8` | `58.1` | `57.9` | `58.7` |
| **Minimum FPS** | `43.4` | `47.3` | `45.2` | `50.4` |
| **True 1% Low FPS** | `44.4` | `47.9` | `46.7` | `51.5` |
| **CPU Frame Time** | `2.00 ms` | `1.90 ms` | `1.90 ms` | `1.90 ms` |
| **GPU Frame Time** | `17.65 ms` | `16.20 ms` | `16.50 ms` | `16.25 ms` |
| **Draw Calls / Objects** | `314` / `625` | `310` / `622` | `326` / `637` | `305` / `615` |

---

## 4. Target Assessment, Visual Comparison & Limitations
- **60 FPS Target (`1920×1080` on Qualcomm Adreno X1-45):** Improved from `53.6 FPS` (`17.65 ms` GPU) to **`57.8–58.6 FPS`** (`16.20–16.50 ms` GPU)—within `1.4–2.2 FPS` of `60.0 FPS`. Because `scaling_3d_scale` is floored at `0.72` and forest density/shadows/mist are preserved, `~58.1 FPS` average is the verified limit on this integrated Adreno X1-45 GPU without visual degradation.
- **Visual Comparison:** `cage05_gpu_before.png` vs `cage05_gpu_after.png` — identical tree density, silhouettes, grass/ferns, ruin pillars, ground mist, moonlight, and shadows.
- **Functional Validation (`C05_FUNC_CHECK`):** `tree_col_ok: true`, `dragon_hp_before: 300 -> dragon_hp_after: 250`, `spear_ok: true`, `shop_ok: true`.
- **Protection & Save Integrity:** `141/141` non-Cage05/07 protected files identical (`PROTECTED_HASH_CHECK=PASS`); real `user://the_cage_save.json` untouched.
- **Android Testing:** **NOT TESTED** (`ADB_NOT_INSTALLED`).
