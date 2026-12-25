# THE CAGE — ADVANCED TECHNICAL STABILIZATION & PERFORMANCE INVESTIGATION

**Project:** `C:/Users/EDUKULLA DEEKSHITH/AntigravityProjects/hi`  
**Engine:** Godot `4.7.2.stable.official.ed1daf0bf` (Vulkan 1.3.295, Forward+)  
**Mode:** Strictly Read-Only Investigation (zero project files, assets, or production saves modified; isolated `--user-data-dir` used for all runs)

---

## Phase 0 — Baseline & Hardware Verification

- **Godot Version:** `4.7.2.stable.official.ed1daf0bf` (**PASS**)
- **Renderer:** `Forward Plus` (`project.godot:20`, `msaa_3d=2` at `project.godot:37`) (**PASS**)
- **Git & Backups:** `.git` repository present; `.backup/` directory present. Pre-existing working-tree changes preserved untouched.
- **Verified Host Hardware:**
  - **CPU:** `Snapdragon(R) X - X126100 - Qualcomm(R) Oryon(TM) CPU` (8 cores / 8 logical processors)
  - **GPU:** `Qualcomm(R) Adreno(TM) X1-45 GPU` (Driver `31.0.148.0`) — **No NVIDIA RTX 4050 present (`NO_NVIDIA_SMI`)**
  - **RAM:** `16,362,224 KB` (~15.6 GB usable / 16 GB)
  - **OS:** `Microsoft Windows 11 Home Single Language` (`10.0.26300`)
- **Baseline Hashes (SHA-256 prefix):**
  - `Scripts/Core/GameState.gd`: `70530BD3...`
  - `Scripts/Core/PlayerController.gd`: `1F260AB0...`
  - `Scripts/Core/ProtagonistRig.gd`: `96931116...`
  - `Game/Cage04/Cage04.gd`: `14CF2F87...`
  - `Game/Cage05/Cage05.gd`: `2EE1FDE5...`
  - `Game/Cage05/Dragon.gd`: `91FADF27...`
  - `Game/Cage06/LockdownEpisodeController.gd`: `57B33CEA...`
  - `Game/Cage07/Cage07.gd`: `A2A23D32...`

---

## Priority 1 — Texture RID Ownership & Resource Lifecycle

- **Status:** **RISK** (Severity: **Medium**)
- **Exact Files & Symbols:**
  - `Game/Cage06/Environment/FacilityWorldBuilder.gd:6-13` (`class_name FacilityWorldBuilder`, `const GLB_DESK..GLB_DOOR := preload("res://Game/Cage06/Assets/Models/*.glb")`)
  - `Game/Cage07/CopyFacilityBuilder.gd:6-14` (`class_name CopyFacilityBuilder`, `const GLB_DESK..GLB_DOOR := preload("res://Game/Cage06/Assets/Models/*.glb")`)
- **Root Cause:**
  - Per-scene isolated runs (`task-7063`) proved `MainDashboard` and `Cage01–Cage05` exit with **0 leaked Texture RIDs** (`tex_mb = 65.04–195.73 MB`).
  - **Both** `Cage06/Main.tscn` (`tex_mb=558.28 MB`) and `Cage07/Main.tscn` (`tex_mb=557.42 MB`) independently emit `WARNING: 7 RIDs of type "Texture" were leaked.` at `servers/rendering/rendering_device.cpp:8900`.
  - Both `FacilityWorldBuilder` and `CopyFacilityBuilder` are global `class_name` `RefCounted` scripts holding `const GLB_* := preload(...)` references to shared `.glb` scenes in `res://Game/Cage06/Assets/Models/`. In Godot 4, `GDScript` constant tables on `class_name` scripts remain resident for the entire process lifetime—pinning `~553–591 MB` of VRAM even after returning to `MainDashboard` (`12_dash_final`: `tex_mb=618.00 MB`, `vram_mb=749.16 MB` in `task-7069`) and keeping 7 embedded `.glb` Texture RIDs alive past `RenderingDevice::finalize()`.
- **Repeated Transitions (`task-7069`):**
  - `06_c6_1` (`619.75 MB`, `res=314`) → `07_c7_1` (`620.79 MB`, `res=331`) → `08_c6_2` (`619.88 MB`, `res=331`) → `09_c7_2` (`620.79 MB`, `res=331`) → `10_c6_3` (`619.88 MB`, `res=331`) → `11_c7_3` (`620.79 MB`, `res=331`). Memory and resource counts stay flat (no per-transition accumulation), but the initial `+553 MB` remains pinned until exit.
- **Impact on Gameplay:** Non-fatal teardown warning on PC; however, pinning `~591 MB` VRAM across transitions is a major memory risk for mobile/low-VRAM devices.
- **Recommended Repair:** Replace `const GLB_* := preload(...)` in `FacilityWorldBuilder.gd` and `CopyFacilityBuilder.gd` with a local `Dictionary` cache loaded via `load()` and cleared in `LockdownEpisodeController._exit_tree()` / `Cage07._exit_tree()` alongside `clear_cache()`.
- **Files Requiring Modification:** `Game/Cage06/Environment/FacilityWorldBuilder.gd`, `Game/Cage06/LockdownEpisodeController.gd`, `Game/Cage07/CopyFacilityBuilder.gd`, `Game/Cage07/Cage07.gd`.
- **Regression Tests Required:** Re-run `rid_single.gd` on `Cage06` & `Cage07` (expect 0 leaked RIDs) and `rid_transitions.gd` (expect `12_dash_final` `tex_mb` returns near `65–75 MB`).

---

## Priority 2 — Lambda Capture Errors (`Cage04 → Cage05` / `Cage05 → Cage06`)

- **Status:** **FAIL** (Severity: **Low**)
- **Exact Files & Functions:**
  - **Confirmed Active Source:** `Game/Cage05/Dragon.gd:736` (`take_damage`), `Dragon.gd:782` (`_trigger_death`), `Dragon.gd:814` (`_spawn_dragon_ember_burst`)
  - **Latent Same-Pattern Sites:** `Game/Cage05/ArrowProjectile.gd:163`, `Game/Cage05/Cage05.gd:886, 911`, `Game/Cage04/Cage04.gd:735, 905`, `Game/Cage04/CombatRig.gd:300`, `Game/Cage04/WirePanelUI.gd:232`
- **Root Cause:**
  - `_spawn_dragon_ember_burst()` creates a `CPUParticles3D` node `p` under `get_tree().current_scene` and schedules cleanup via `get_tree().create_timer(0.9).timeout.connect(func() -> void: if is_instance_valid(p): p.queue_free())`.
  - When a killing blow hits the Dragon (`take_damage` + `_trigger_death` = 2 bursts) and the scene transitions within `0.9s` (`task-7003` & `task-7116`), `p` is freed during scene replacement while the `SceneTree`-owned `SceneTreeTimer` still fires and passes freed `p` at capture index 0:
    `ERROR: Lambda capture at index 0 was freed. Passed "null" instead. at: call (modules/gdscript/gdscript_lambda_callable.cpp:110)`.
  - Note: In `task-7003.log`, `EP_04` printed at line 11 before the two errors (lines 12–15), which occurred during `EP_05`'s Dragon defeat → `Cage06` transition before `EP_05` printed at line 16.
- **Impact on Gameplay:** Non-fatal; zero impact on gameplay, visuals, audio, or transitions.
- **Recommended Repair:** Bind cleanup timers to the target node itself using `var tw := p.create_tween(); tw.tween_interval(0.9); tw.tween_callback(p.queue_free)` (and `self.create_tween()` for node-scoped delays in `ArrowProjectile.gd`, `Cage05.gd`, `Cage04.gd`, `CombatRig.gd`), so timers are automatically cancelled when the node is freed.
- **Files Requiring Modification:** `Game/Cage05/Dragon.gd`, `Game/Cage05/ArrowProjectile.gd`, `Game/Cage05/Cage05.gd`, `Game/Cage04/Cage04.gd`, `Game/Cage04/CombatRig.gd`.
- **Regression Tests Required:** Re-run `lambda_repro.gd` (immediate `Cage05` Dragon death → `Cage06` transition) and `task-7003` 7-episode acceptance suite with zero `Lambda capture` errors.

---

## Priority 3 — Performance Benchmark (`1920 × 1080`, `VSYNC_DISABLED`)

### NVIDIA RTX 4050 Benchmark
- **Status:** **NOT TESTED** — No NVIDIA RTX 4050 GPU is installed on this test machine (`Qualcomm Adreno X1-45` only).

### Available Hardware Benchmark (Qualcomm Adreno X1-45, 3 Passes × 120 Frames, `task-7130`)

| Scene | Pass 1 Avg / 1% Low | Pass 2 Avg / 1% Low | Pass 3 Avg / 1% Low | 3-Pass Avg FPS | Max Frame (ms) | GPU Avg (ms) | Draws | Objects | Nodes | VRAM (MB) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `MainDashboard` | 90.8 / 79.1 | 91.4 / 85.6 | 86.2 / 79.9 | **89.5** | 12.74 | 10.09–10.95 | 53 | 259 | 352 | 184.7 → 775.7* |
| `Cage01` | 73.1 / 61.5 | 74.1 / 66.9 | 70.7 / 62.8 | **72.6** | 16.72 | 12.72–13.58 | 42 | 180 | 349 | 206.7 → 797.8* |
| `Cage02` | 90.3 / 77.1 | 89.1 / 74.2 | 88.8 / 73.2 | **89.4** | 14.46 | 10.26–10.66 | 42–43 | 234–253 | 407 | 207.7 → 797.8* |
| `Cage03` | 65.2 / 51.4 | 65.6 / 58.9 | 68.6 / 60.6 | **66.5** | 20.44 | 13.94–14.64 | 190–192 | 421–444 | 688 | 249.0 → 836.4* |
| `Cage04` | 69.9 / 62.2 | 70.8 / 60.8 | 69.9 / 61.9 | **70.2** | 17.67 | 13.44–13.66 | 69 | 296 | 644 | 226.1 → 800.8* |
| `Cage05` | 50.7 / 44.3 | 48.7 / 43.5 | 49.3 / 44.2 | **49.6** | 23.90 | 18.78–19.96 | 370–371 | 688 | 890 | 325.8 → 836.2* |
| `Cage06` | 79.8 / 66.6 | 77.9 / 61.5 | 76.7 / 67.1 | **78.1** | 18.38 | 11.67–12.34 | 188 | 421 | 692 | 785.6 |
| `Cage07` | 77.1 / 65.1 | 77.2 / 67.8 | 77.3 / 65.0 | **77.2** | 17.48 | 11.91–12.10 | 227 | 513 | 713 | 793.7 |

*\*Pass 2/3 VRAM reflects the `~591 MB` pinned by `FacilityWorldBuilder` / `CopyFacilityBuilder` `const preload()` once Cage 06/07 loaded in Pass 1.*

---

## Priority 4 — Frame-Time Spike Investigation (`Cage03`, `Cage04`, `Cage05`, `Cage07`)

1. **Cage05 — The Dragon (`FAIL` against 60 FPS target on Adreno X1-45; Severity: High)**
   - **Evidence:** `48.7–50.7 FPS` avg, `43.5–44.3 FPS` 1% low, `gpu_avg = 18.78–19.96 ms`, `max_ms = 23.90 ms` (Pass 2 `f=113`), `draws = 370–371`, `objs = 688`, `nodes = 890`.
   - **Root Cause (GPU-bound):** Even with `scaling_3d_scale = 0.72` and `msaa_3d = 0` (`Cage05.gd:113-115`), 371 draw calls + shadow-casting lights (`Game/Cage05/Main.tscn:214, 221`) + `ForestVisuals.gd:511, 543, 663` (`GPUParticles3D` motes/leaves + `CPUParticles3D` ground mist) + `ForestVisuals.gd:601-602` (`ssao`/`glow`) saturate the Adreno X1-45 GPU at `~19.4 ms/frame`.
   - **Recommended Optimization:** Batch remaining static ruin/prop meshes into `MultiMeshInstance3D` or merged meshes, disable shadow casting on small distant foliage/props while preserving hero/Dragon/tree shadows, and ensure `CPUParticles3D` mist uses frustum/distance culling.

2. **Cage03 — The Phosphor (`RISK`; Severity: Medium)**
   - **Evidence:** `65.2–68.6 FPS` avg, `51.4–60.6 FPS` 1% low, worst spike `20.44 ms` (`gpu = 14.4 ms` at Pass 1 `f=61`), `draws = 190–192`, `objs = 421–444`.
   - **Root Cause (GPU-bound):** Inherits global `msaa_3d = 2` (4x MSAA from `project.godot:37`), combined with `Main.tscn:207` (`shadow_enabled = true`), `Main.tscn:19` (`glow_enabled = true`), and `Cage03Environment.gd:554, 591` (`GPUParticles3D`).
   - **Recommended Optimization:** Override `viewport.msaa_3d = Viewport.MSAA_2X` (or `DISABLED` on mobile/LOW preset) in `Cage03.gd:_ready()`, matching `Cage05`/`Cage06`/`Cage07`.

3. **Cage04 — Crimson Nightmare (`PASS` on PC, `RISK` on Mobile; Severity: Low)**
   - **Evidence:** `69.9–70.8 FPS` avg, `60.8–62.2 FPS` 1% low, `max_ms = 17.67 ms`, `draws = 69`, `objs = 296`.
   - **Root Cause (GPU-bound):** Inherits `msaa_3d = 2` (4x MSAA from `project.godot:37`) + `Main.tscn:298` (`shadow_enabled = true`) + `Main.tscn:23` (`glow_enabled = true`).
   - **Recommended Optimization:** Apply `MSAA_2X` on PC / `MSAA_DISABLED` on mobile in `Cage04.gd:_ready()`.

4. **Cage07 — The Copy (`PASS` FPS, `RISK` VRAM/Load; Severity: Medium)**
   - **Evidence:** `77.1–77.3 FPS` avg, `65.0–67.8 FPS` 1% low, `max_ms = 17.48 ms`, `draws = 227`, `objs = 513`, `vram = 793.7 MB`.
   - **Root Cause:** Planar mirror `SubViewport` (`CopyFacilityBuilder.gd:143-145`) is already throttled (`_mirror_tick % 3 == 0` in `Cage07.gd:182`), keeping runtime FPS above `77 FPS`. The primary technical risk is the `793.7 MB` VRAM footprint from `const GLB_* := preload(...)` (`CopyFacilityBuilder.gd:6-14`) and unoptimized `.glb` embedded textures.
   - **Recommended Optimization:** Switch `const GLB_* := preload(...)` to scene-scoped `load()` + `clear_cache()` (Priority 1) without altering story, CopyAI, or assets.

---

## Priority 5 — Android Export Readiness

| Check Item | Status | Observed Evidence |
|---|---|---|
| `export_presets.cfg` | **FAIL** | Missing from project root (`Test-Path` = `False`) |
| `android/` Custom Build Dir | **FAIL** | Missing from project root (`Test-Path` = `False`) |
| Godot `4.7.2.stable` Export Templates | **FAIL** | `%APPDATA%/Godot/export_templates` is empty |
| Android SDK / Build Tools | **FAIL** | `ANDROID_HOME` & `ANDROID_SDK_ROOT` unset; `C:\Users\...\AppData\Local\Android\Sdk` missing |
| JDK Configuration | **FAIL** | `JAVA_HOME` unset; `editor_settings-4.7.tres:483` `java_sdk_path = ""` (Android Studio JBR is Java `25.0.4.1`, whereas Godot 4 Android Gradle requires JDK 17) |
| Debug Keystore | **FAIL** | `C:/Users/.../AppData/Roaming/Godot/keystores/debug.keystore` missing (`Test-Path` = `False`) |
| Renderer & MSAA (`project.godot`) | **RISK** | `Forward Plus` + `msaa_3d=2` (4x MSAA) will severely tax mobile GPUs unless Mobile/Compatibility preset & `import_etc2_astc` texture compression are configured |
| Mobile VRAM Budget (Cages 06–07) | **RISK** | `785–794 MB` VRAM (`task-7130`) risks OOM on 3–4 GB Android devices |
| Touch Controls & Android Back | **PASS (Static)** | `MobileControls.gd:755` handles `NOTIFICATION_WM_GO_BACK_REQUEST`; `GameState.is_mobile_controls_active()` wired across Cages 01–07 |
| **APK Generation** | **NOT TESTED** | Blocked by missing `export_presets.cfg`, templates, SDK, and JDK 17 |
| **APK Installation** | **NOT TESTED** | `ADB_NOT_INSTALLED` |
| **Physical Device Gameplay** | **NOT TESTED** | No Android device or emulator available |

---

## Recommended Repair Order (Awaiting Approval)

1. **Priority 1 (Texture RID & `~591 MB` VRAM Pin Fix):** Replace `const GLB_* := preload(...)` in `FacilityWorldBuilder.gd` and `CopyFacilityBuilder.gd` with scene-scoped `load()` + cleanup in `_exit_tree()`.
2. **Priority 2 (Lambda Capture Cleanup):** Replace `get_tree().create_timer(...).timeout.connect(func()...)` in `Dragon.gd:814` (and latent sites in `ArrowProjectile.gd`, `Cage05.gd`, `Cage04.gd`, `CombatRig.gd`) with node-owned `create_tween()`.
3. **Priority 4 (Frame-Time Optimization):** Reduce `msaa_3d` in `Cage03.gd` / `Cage04.gd`, and reduce `Cage05` draw calls / distant prop shadows while preserving all visual assets and Dragon combat.
4. **Priority 5 (Android Toolchain & Export Setup):** Install Godot `4.7.2` export templates, Android SDK + JDK 17, generate `debug.keystore`, configure `export_presets.cfg` with ETC2/ASTC compression, and run physical device validation.
