# CAGE 07 — VISUAL, ALIGNMENT AND GAMEPLAY QUALITY AUDIT

**Project:** `C:/Users/EDUKULLA DEEKSHITH/AntigravityProjects/hi`  
**Engine:** Godot `4.7.2.stable.official.ed1daf0bf` (Forward+)  
**Mode:** Strictly Read-Only Investigation (zero project files, story, CopyAI, or assets modified)

---

## 1. Visual Quality Findings

### Finding C07-V01 — Positional Shadows Completely Disabled (`shadow_atlas = 0`)
- **Severity:** **High**
- **Exact Scene & Script Paths:** `Game/Cage07/Cage07.gd:516` (`vp.positional_shadow_atlas_size = 0`), `Game/Cage07/CopyFacilityBuilder.gd:254-261` (6 of 7 `OmniLight3D`s have `shadow = false`; the 1 lamp with `shadow = true` at line 259 is neutralized by `shadow_atlas = 0`), `Game/Cage07/Main.tscn:31` (`DirectionalLight3D.shadow_enabled = false`).
- **Evidence:** `task-7203` (`C07_RENDER_CFG={ "msaa_3d": 0, "shadow_atlas": 0, "scaling_3d": 0.78 }`) + `c07_01_entrance.png`–`c07_05_shutdown_1080p.png`.
- **Actual vs Expected:** Desks, monitors, cryo pods, and the player cast zero shadows, making props look flat and disconnected from the floor.
- **Recommended Minimal Fix:** Set `vp.positional_shadow_atlas_size = 1024` (or `2048` on HIGH) and enable shadows on 2–3 key corridor/chamber `OmniLight3D`s.
- **Files Needing Modification:** `Game/Cage07/Cage07.gd`, `Game/Cage07/CopyFacilityBuilder.gd`.

### Finding C07-V02 — Low-Resolution Pixelated Mirror Viewport (`192 × 192`) & Distance Freeze
- **Severity:** **Medium**
- **Exact Scene & Script Paths:** `Game/Cage07/CopyFacilityBuilder.gd:143-153`, `Game/Cage07/Cage07.gd:180-185`.
- **Evidence:** `c07_02_corridor_mirror.png`, `c07_03_corridor_overlap.png`.
- **Actual vs Expected:** A `192×192` `SubViewport` texture stretched across a `1.8m × 1.9m` mirror quad looks noticeably pixelated, and updates stop completely when `player.global_position.z <= 2.0` (`Cage07.gd:182`).
- **Recommended Minimal Fix:** Increase `MirrorViewport.size` to `384×384` (or `512×512` on HIGH) while keeping `_mirror_tick % 3 == 0`.
- **Files Needing Modification:** `Game/Cage07/CopyFacilityBuilder.gd`.

### Finding C07-V03 — Primitive Placeholder Meshes on Key Interactive Props (`ExitDoor7`, `ShutdownLever`)
- **Severity:** **Medium**
- **Exact Scene & Script Paths:** `Game/Cage07/CopyFacilityBuilder.gd:175` (`ExitDoor7`), `CopyFacilityBuilder.gd:242-246` (`ShutdownLever`).
- **Evidence:** `c07_05_shutdown_1080p.png` — `ExitDoor7` is a single `BoxMesh(3.1, 2.75, 0.22)` with glossy world-triplanar `make_metal()` creating harsh horizontal streaks; `ShutdownLever` is 3 raw `BoxMesh`es (`Console`, `LeverArm`, `ShutdownLED`).
- **Recommended Minimal Fix:** Dress `ExitDoor7` with recessed horizontal blast-door ribs/warning stripes and replace `ShutdownLever` with a proper console/monitor prop + lever mesh.
- **Files Needing Modification:** `Game/Cage07/CopyFacilityBuilder.gd`.

---

## 2. Alignment & Positioning Findings

### Finding C07-A01 — 2-Meter Wall/Glass Overlap (`ObsDoor` & `LabDoor` vs `CorridorGlass`)
- **Severity:** **High**
- **Exact Scene & Script Paths:** `Game/Cage07/CopyFacilityBuilder.gd:156-159`
  - `ObsDoor` at `(-4.5, 0, 5.5)` with `span = 9.0` spans `Z = 1.0 .. 10.0`.
  - `ObsCorridorGlass` at `(-4.5, 0, 0.5)` with `len_z = 5.0` spans `Z = -2.0 .. +3.0`.
  - Identical overlap on East side (`LabDoor` vs `LabCorridorGlass` at `X = +4.5`).
- **Evidence:** `c07_03_corridor_overlap.png` shows visible Z-fighting/seam overlap between `Z = 1.0` and `Z = 3.0`.
- **Recommended Minimal Fix:** Adjust `ObsDoor`/`LabDoor` `span` to `7.0` (centered at `Z = 6.5`, spanning `Z = 3.0 .. 10.0`) so it meets `CorridorGlass` cleanly at `Z = 3.0` without overlap.
- **Files Needing Modification:** `Game/Cage07/CopyFacilityBuilder.gd`.

### Finding C07-A02 — Corridor Steel Ribs Intersect Doorframes (`CorridorRib_W` / `CorridorRib_E`)
- **Severity:** **High**
- **Exact Scene & Script Paths:** `Game/Cage07/CopyFacilityBuilder.gd:211-214` (`rz = -9.0, -4.0, 1.0, 6.0` at `X = ±4.24`).
- **Evidence:** `c07_02_corridor_mirror.png` & `c07_03_corridor_overlap.png` — `CorridorRib` at `Z = 6.0` passes **directly through the middle of `ObsDoor` and `LabDoor`**, and `Z = 1.0` embeds into the doorframe edge.
- **Recommended Minimal Fix:** Move corridor ribs to solid wall piers (`rz = -10.5, -1.5, 2.5, 9.5`) outside doorway openings.
- **Files Needing Modification:** `Game/Cage07/CopyFacilityBuilder.gd`.

### Finding C07-A03 — Signs Clipping Doorframes & Floating Above Cryo Pods + Text Occlusion
- **Severity:** **High**
- **Exact Scene & Script Paths:**
  - `CopyFacilityBuilder.gd:134` (`PROJECT MIRROR // DUPLICATION RESEARCH` at `Y = 3.15` clips `EntAirlock_Frame`).
  - `CopyFacilityBuilder.gd:139-141` (`OBSERVATION | EXPERIMENT LAB`, `EMERGENCY SHUTDOWN // NORTH EXIT` at `Y = 3.2` clip `ExitBulkhead_Frame` and occlude letters into `Plate`).
  - `CopyFacilityBuilder.gd:233-234` (`POD A // ORIGINAL?`, `POD B // COPY?` float in mid-air at `Y = 2.95` with `Label3D` Z-fighting against `Plate`).
- **Evidence:** `c07_01_entrance.png`, `c07_02_corridor_mirror.png`, `c07_04_duplication_pods.png`, `c07_05_shutdown_1080p.png`.
- **Recommended Minimal Fix:** Offset `Label3D` to `Z = +0.01` in front of `Plate` (`Z = -0.02`), raise doorway signs to `Y = 3.45` (clear of the `2.8m` frame), and mount pod labels onto stands or the back wall.
- **Files Needing Modification:** `Game/Cage07/CopyFacilityBuilder.gd`.

### Finding C07-A04 — Overhead Pipes & Cable Tray Pierce Solid Bulkhead Walls
- **Severity:** **Medium**
- **Exact Scene & Script Paths:** `CopyFacilityBuilder.gd:216-222` (`pipe.height = 24.0` at `Y = 3.68`, `CorridorCableTray` at `Y = 3.74` spanning `Z = -13..+11`).
- **Evidence:** `c07_01_entrance.png`, `c07_05_shutdown_1080p.png` — pipes clip straight into the solid upper walls (`Y = 2.75..4.0`) of `EntAirlock` (`Z = 10.0`) and `ExitBulkhead` (`Z = -11.5`) without collars/brackets.
- **Recommended Minimal Fix:** Trim pipe length to `21.0` (`Z = -11.3..+9.7`) and add wall mounting flanges at both ends.
- **Files Needing Modification:** `Game/Cage07/CopyFacilityBuilder.gd`.

---

## 3. Gameplay & UI Experience Findings

### Finding C07-G01 — Top HUD Banner Overlap & Low-Position Interaction Prompt
- **Severity:** **Low**
- **Exact Scene & Script Paths:** `Game/Cage07/CopyHUD.gd` (top `Objective_Panel`, top-center `NoticePanel`, top-right `CoinHUD`; bottom `Interact_Prompt`).
- **Evidence:** `c07_04_duplication_pods.png` — `COLLECT RECORD III [E]` overlaps the player character's legs, and three wide top panels crowd the upper viewport at `1280×720`.
- **Recommended Minimal Fix:** Center `Interact_Prompt` slightly higher above the reticle or below waist with a dark pill backdrop, and auto-fade `NoticePanel` cleanly.
- **Files Needing Modification:** `Game/Cage07/CopyHUD.gd`.

---

## 4. Performance & Technical Quality Findings

### Finding C07-T01 — `557.4 MB` Texture Memory & 7 Leaked Texture RIDs
- **Severity:** **Medium**
- **Exact Scene & Script Paths:** `Game/Cage07/CopyFacilityBuilder.gd:6-14` (`const GLB_* := preload("res://Game/Cage06/Assets/Models/*.glb")`).
- **Evidence:** `task-7203` (`tex_mb = 557.4`, `WARNING: 7 RIDs of type "Texture" were leaked.`), `task-7130` (`draws = 227`, `objs = 513`, `vram = 793.7 MB`, `avg_fps = 77.2`, `1% low = 65.0–67.8`).
- **Recommended Minimal Fix:** Replace `const GLB_* := preload(...)` with scene-scoped `load()` + cleanup in `Cage07._exit_tree()`.
- **Files Needing Modification:** `Game/Cage07/CopyFacilityBuilder.gd`, `Game/Cage07/Cage07.gd`.
