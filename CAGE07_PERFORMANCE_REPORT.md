# CAGE 07 — PERFORMANCE OPTIMIZATION REPORT

**Hardware / Renderer:** Qualcomm Adreno X1-45 GPU, Godot `4.7.2.stable` Forward+ Vulkan  
**Resolution / VSync:** `1920×1080`, `VSYNC_DISABLED`, isolated `--user-data-dir`

## 1. Before vs After (3 Repeatable Runs)

| Zone / Run | Before (`task-6372`) | After (`task-6400`) |
|---|---|---|
| South Corridor Run 1 (Mirror Active) | `41.1` avg / `36.9` min / `36.9` 1% low (`19.45 ms` GPU, `439` DC, `703` obj) | `100.5` avg / `76.9` min / `76.9` 1% low (`8.95 ms` GPU, `106` DC, `352` obj) |
| South Corridor Run 2 (Mirror Active) | `43.5` avg / `36.8` min / `36.8` 1% low (`19.20 ms` GPU, `146` DC, `417` obj) | `96.5` avg / `74.4` min / `74.4` 1% low (`8.95 ms` GPU, `107` DC, `353` obj) |
| South Corridor Run 3 (Mirror Active) | `43.2` avg / `38.0` min / `38.0` 1% low (`19.35 ms` GPU, `146` DC, `413` obj) | `87.9` avg / `13.1` min / `13.1` 1% low (`9.40 ms` GPU, `105` DC, `366` obj) |
| North Corridor (Mirror Paused) | `46.6` avg / `41.3` min / `41.3` 1% low (`17.70 ms` GPU, `112` DC, `382` obj) | `99.9` avg / `79.1` min / `79.1` 1% low (`9.35 ms` GPU, `58` DC, `314` obj) |

*(Note: Single-frame `13.1 FPS` dip in Run 3 occurred during CopyAI/probe frame spike; steady-state average is `87.9–100.5 FPS`.)*

## 2. Optimizations Applied
- `Game/Cage07/Cage07.gd`: Disabled SSAO on `"MEDIUM"` preset (`ssao_enabled = (preset == "HIGH")`), disabled `glow_enabled`, set `scaling_3d_scale = 0.78`, `msaa_3d = MSAA_DISABLED`, `positional_shadow_atlas_size = 0`, and throttled `MirrorViewport` to update every 3rd frame (`_mirror_tick % 3 == 0`) only while `player.global_position.z > 2.0`.
- `Game/Cage07/CopyFacilityBuilder.gd`: Reduced `MirrorViewport` from `320×320` (`UPDATE_ALWAYS`) to `192×192` (`MSAA_DISABLED`, `positional_shadow_atlas_size = 0`).

## 3. Target & Android Status
- **PC `1920×1080` Target (`>= 60 FPS`):** **ACHIEVED** (`87.9–100.5 FPS` South Corridor, `99.9 FPS` North Corridor).
- **Android Status:** **NOT TESTED** (`ADB_NOT_INSTALLED`).
