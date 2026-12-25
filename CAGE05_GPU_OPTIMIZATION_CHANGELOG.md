# CAGE 05 — GPU OPTIMIZATION CHANGELOG

- **Backup Location:** `scratch/backup_c05_gpu_20261222/`
- **Modified File:** `Game/Cage05/ForestMaterials.gd`
  - `create_forest_ground_material()`: Switched terrain samplers from `filter_linear_mipmap_anisotropic` to `filter_linear_mipmap`; gated secondary micro-detail/dual-normal taps to `cam_dist < 14.0`.
  - `create_leaf_cluster_cutout_material()`: Replaced `render_mode blend_mix, depth_prepass_alpha` with `depth_draw_opaque` + `ALPHA_SCISSOR_THRESHOLD = 0.42` and `filter_linear_mipmap`.
  - `create_grass_fern_cutout_material()`: Replaced `render_mode blend_mix, depth_prepass_alpha` with `depth_draw_opaque` + `ALPHA_SCISSOR_THRESHOLD = 0.42` and `filter_linear_mipmap`.
- **Diagnostic Report:** `CAGE05_GPU_DIAGNOSTIC_REPORT.md`
- **Optimization Report:** `CAGE05_GPU_OPTIMIZATION_REPORT.md`
