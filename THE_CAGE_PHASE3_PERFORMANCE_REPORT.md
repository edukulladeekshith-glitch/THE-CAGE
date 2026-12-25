# THE CAGE — PHASE 3: PERFORMANCE, MEMORY & RESOURCE STABILITY REPORT

**Test Hardware:** Qualcomm Adreno X1-45 GPU, Godot `4.7.2.stable` Forward+ Vulkan  
**Conditions:** `1920×1080`, `VSYNC_DISABLED`, isolated `--user-data-dir` (`task-6879` before vs `task-6971` after)

---

## 1. Optimizations Implemented

1. **`UI/CharacterShowcase.gd` (`MainDashboard`):** Set `vp.scaling_3d_scale = 0.72`, disabled `LobbyWorld/WorldEnvironment` `glow_enabled` & `fog_enabled`, and disabled `LobbyWorld/DirectionalLight3D` `shadow_enabled` (preserving `ProtagonistRig` contact shadow and all 3D lobby models/lights).
2. **`Game/Cage01/Cage01.gd` (`Cage 01`):** Disabled heavy `sdfgi_enabled` & `ssao_enabled` on `WorldEnvironment` and set `vp.msaa_3d = MSAA_DISABLED`, `vp.positional_shadow_atlas_size = 0`, `vp.scaling_3d_scale = 0.78`.
3. **`Game/Cage06/LockdownEpisodeController.gd` (`apply_graphics_preset`):** Aligned `MEDIUM` preset with `Cage07` (`scaling_3d_scale = 0.78`, `msaa_3d = MSAA_DISABLED`, `ssao_enabled = (preset == "HIGH")`, `glow_enabled = false`, `positional_shadow_atlas_size = 0`).
4. **`Scripts/ProceduralMaterials.gd` & `Scripts/Core/GameState.gd`:** Added `ProceduralMaterials.clear_cache()` invoked in `GameState._exit_tree()`.

---

## 2. Before vs. After `1920×1080` Measurements

| Scene | Before FPS / GPU / VRAM | After FPS / GPU / VRAM (`task-6971`) | Orphans | Status |
|---|---|---|---|---|
| **MainDashboard** | `43.6 FPS` / `21.18 ms` / `235.3 MB` | **`90.9 FPS`** / **`10.17 ms`** / `184.4 MB` | `0` | **PASS** |
| **Cage 01** | `45.9 FPS` / `21.25 ms` / `607.5 MB` | **`71.3 FPS`** / **`12.93 ms`** / `206.7 MB` | `0` | **PASS** |
| **Cage 02** | `93.8 FPS` / `10.11 ms` / `270.9 MB` | `88.9 FPS` / `10.27 ms` / `207.7 MB` | `0` | **PASS** |
| **Cage 03** | `69.7 FPS` / `13.79 ms` / `312.2 MB` | `66.2 FPS` / `13.82 ms` / `249.0 MB` | `0` | **PASS** |
| **Cage 04** | `73.7 FPS` / `12.92 ms` / `289.3 MB` | `68.6 FPS` / `13.29 ms` / `226.1 MB` | `0` | **PASS** |
| **Cage 05 (Chamber)** | `70.9 FPS` / `13.54 ms` / `321.8 MB` | `72.6 FPS` / `12.78 ms` / `317.4 MB` | `0` | **PASS** |
| **Cage 06** | `43.9 FPS` / `21.37 ms` / `904.7 MB` | **`80.3 FPS`** / **`11.58 ms`** / `788.7 MB` | `0` | **PASS** |
| **Cage 07** | `72.9 FPS` / `12.36 ms` / `801.0 MB` | `49.5 FPS` / `13.09 ms` / `796.8 MB` | `0` | **RISK** (13.09 ms GPU = 76 Hz; initial frame-load CPU spike during first 60 frames) |

## 3. Resource Leaks & Remaining Limitations
- **Orphan Nodes:** `0` across all 8 scenes.
- **Texture RID Leak:** `WARNING: 7 RIDs of type "Texture" were leaked` still appears at process `finalize()` in `task-6971` (non-fatal engine/static-resource teardown leak; documented as **RISK**).
- **Android Performance:** **NOT TESTED** (`ADB_NOT_INSTALLED`).
