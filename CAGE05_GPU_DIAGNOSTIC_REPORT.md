# CAGE 05 — GPU DIAGNOSTIC REPORT

**Hardware / Renderer:** Qualcomm Adreno X1-45 GPU, Godot `4.7.2.stable` Forward+ Vulkan  
**Test Conditions:** `1920×1080`, `VSYNC_DISABLED`, `scaling_3d_scale = 0.72`, `MSAA_DISABLED`, isolated `--user-data-dir`, fixed player camera (`task-6452`).

---

## 1. Measured 7-Pass GPU Ablation Results

| Pass | Avg FPS | Median FPS | Min FPS | 1% Low FPS | CPU (ms) | GPU (ms) | Draw Calls | Objects | GPU Delta vs Baseline |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `1_baseline` | `53.6` | `53.8` | `43.4` | `44.4` | `2.00` | `17.65` | `314` | `625` | `0.00 ms` |
| `2_no_terrain` | `59.8` | `60.2` | `45.0` | `48.0` | `2.00` | `15.85` | `322` | `633` | **`-1.80 ms`** |
| `3_no_grass_ferns` | `61.6` | `61.5` | `55.4` | `55.7` | `1.90` | `15.45` | `301` | `611` | **`-2.20 ms`** |
| `4_no_canopies` | `59.3` | `59.4` | `49.8` | `50.2` | `2.00` | `16.10` | `325` | `636` | **`-1.55 ms`** |
| `5_no_particles` | `53.4` | `53.6` | `45.8` | `47.2` | `2.05` | `17.85` | `338` | `649` | `+0.20 ms` (noise) |
| `6_no_fog` | `54.9` | `55.1` | `44.2` | `45.5` | `2.15` | `17.40` | `342` | `652` | `-0.25 ms` |
| `7_no_dir_shadows` | `58.0` | `58.3` | `50.5` | `51.5` | `1.70` | `16.40` | `198` | `493` | **`-1.25 ms`** |

---

## 2. Confirmed Root Causes (Evidence-Backed)
1. **Double-Pass Alpha Shaders (`-2.20 ms` grass/ferns + `-1.55 ms` canopies):**
   - `ForestMaterials.gd` `create_grass_fern_cutout_material()` (L615) and `create_leaf_cluster_cutout_material()` (L498) both declare `render_mode blend_mix, depth_prepass_alpha, cull_disabled...` while also calling `discard;` at `tex.a < 0.42`.
   - In Godot Forward+, `blend_mix, depth_prepass_alpha` forces a separate depth-prepass + transparent-pipeline pass, disabling single-pass opaque alpha-scissor Early-Z.
2. **10-Tap Anisotropic Terrain Shader (`-1.80 ms`):**
   - `ForestMaterials.gd` `create_forest_ground_material()` (L119–L160) executes 10 `filter_linear_mipmap_anisotropic` texture fetches per terrain pixel (`macro_a`, `macro_b`, `sh_a`, `sh_b`, `micro_grit`, `lit_h`, `lit_fine`, `sn_a`, `sn_b`, `ln_a`).
3. **Fog & Particles:**
   - Fog (`-0.25 ms`) and `GroundMist`/`FallingLeaves` (`~0.0 ms`) are **not** primary bottlenecks and can be preserved intact.
4. **MultiMesh Evaluation:**
   - Batching the 38 outer-ring trees reduced `objects` (`625–677` → `609–646`) with neutral GPU time (~`0.0–0.4 ms` variance) because the scene is fragment-bound, not vertex/draw-call bound. Keeping `MultiMeshInstance3D` preserves lower scene-tree & CPU overhead (`~1.9 ms` CPU).

---

## 3. Proposed Controlled Optimizations (Stage 2)
1. **Grass, Fern & Canopy Alpha-Scissor Single-Pass (`ForestMaterials.gd`):** Replace `blend_mix, depth_prepass_alpha` with `depth_draw_opaque` + `ALPHA = tex.a; ALPHA_SCISSOR_THRESHOLD = 0.42;` and `filter_linear_mipmap` (preserving exact cutout silhouettes and wind sway).
2. **Terrain Sampler Optimization (`ForestMaterials.gd`):** Switch terrain samplers from `filter_linear_mipmap_anisotropic` to `filter_linear_mipmap` (preserving all 10-layer close-up blending and normals).
