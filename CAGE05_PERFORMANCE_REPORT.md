# CAGE 05 — PERFORMANCE OPTIMIZATION REPORT

**Hardware / Renderer:** Qualcomm Adreno X1-45 GPU, Godot `4.7.2.stable` Forward+ Vulkan  
**Resolution / VSync:** `1920×1080`, `VSYNC_DISABLED`, isolated `--user-data-dir`

## 1. Before vs After (3 Repeatable Runs)

| Run | Before (`task-6372`) | After (`task-6400`) |
|---|---|---|
| Run 1 | `23.4` avg / `20.2` min / `20.2` 1% low (`41.75 ms` GPU, `408` DC, `766` obj) | `55.2` avg / `49.4` min / `49.4` 1% low (`17.05 ms` GPU, `298` DC, `625` obj) |
| Run 2 | `23.3` avg / `21.4` min / `21.4` 1% low (`41.85 ms` GPU, `415` DC, `771` obj) | `54.4` avg / `43.9` min / `43.9` 1% low (`17.45 ms` GPU, `349` DC, `677` obj) |
| Run 3 | `23.3` avg / `21.1` min / `21.1` 1% low (`42.15 ms` GPU, `415` DC, `773` obj) | `54.6` avg / `45.3` min / `45.3` 1% low (`17.55 ms` GPU, `328` DC, `655` obj) |

## 2. Optimizations Applied
- `Game/Cage05/Cage05.gd`: Disabled 4x MSAA (`MSAA_DISABLED`), `positional_shadow_atlas_size = 0`, set `scaling_3d_scale = 0.72` (keeping 2D HUD native 1080p).
- `Game/Cage05/ForestVisuals.gd`: Switched `Directional_Light` from `SHADOW_PARALLEL_2_SPLITS` (`62.0 m`) to `SHADOW_ORTHOGONAL` (`28.0 m`), disabled `glow_enabled`, capped `GroundMist` (`6` mobile / `10` PC).
- `Game/Cage05/ForestRegion.gd`: Disabled `cast_shadow` on outer-ring trunks (`idx >= 10`) and all alpha-cutout leaf canopies; added `visibility_range_end = 42.0` on vines.

## 3. Target & Remaining Bottlenecks
- **Target Status:** **54.4–55.2 FPS** (2.35x speedup over 23.3 FPS, ~0.4–0.9 ms short of `60.0 FPS` at `1920×1080` on Adreno X1-45).
- **Remaining Bottleneck:** `298–349` draw calls / `625–677` objects from individual procedural `Tree_*` trunks/canopies + `GroundMist` alpha overdraw.
- **Android Status:** **NOT TESTED** (`ADB_NOT_INSTALLED`).
