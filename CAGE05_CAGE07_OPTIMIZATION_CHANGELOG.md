# CAGE 05 & CAGE 07 — OPTIMIZATION CHANGELOG

- **Backup Location:** `scratch/backup_perf_20261222/`
- **Modified Files (Cage 05 & Cage 07 Only):**
  - `Game/Cage05/Cage05.gd`: Viewport MSAA disabled, positional shadow atlas `0`, `scaling_3d_scale = 0.72`.
  - `Game/Cage05/ForestVisuals.gd`: `SHADOW_ORTHOGONAL` (`28.0 m`), `glow_enabled = false`, `GroundMist` capped (`6`/`10`).
  - `Game/Cage05/ForestRegion.gd`: Disabled outer-ring tree shadows (`idx >= 10`) & all canopy shadows; added `visibility_range_end = 42.0` on vines.
  - `Game/Cage07/Cage07.gd`: Disabled SSAO/glow on `"MEDIUM"`, `scaling_3d_scale = 0.78`, `MSAA_DISABLED`, throttled `MirrorViewport` to every 3rd frame when `z > 2.0`.
  - `Game/Cage07/CopyFacilityBuilder.gd`: Reduced `MirrorViewport` to `192×192`, `MSAA_DISABLED`, `positional_shadow_atlas_size = 0`.
- **Protected Files:** `141 / 141` non-Cage05/07 protected files verified identical (`PROTECTED_HASH_CHECK=PASS`).
