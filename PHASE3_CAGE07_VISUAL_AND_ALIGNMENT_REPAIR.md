# PHASE 3 — CAGE07 INTERIOR, VISUAL AND ALIGNMENT REPAIR

**Project:** `C:/Users/EDUKULLA DEEKSHITH/AntigravityProjects/hi`  
**Phase Verdict:** **PASS**

## 1. Changes Made
- **Modified Files:**
  - `Game/Cage07/Cage07.gd` (`apply_graphics_preset`): Restored `vp.positional_shadow_atlas_size` (`512` LOW / `1024` MEDIUM / `2048` HIGH) instead of `0`.
  - `Game/Cage07/CopyFacilityBuilder.gd`:
    1. **Door/Glass Overlap:** Adjusted `ObsDoor` and `LabDoor` from `Z = 5.5, span = 9.0` (`Z = 1..10`) to `Z = 6.5, span = 7.0` (`Z = 3..10`), eliminating the `2.0m` overlap with `ObsCorridorGlass` / `LabCorridorGlass` (`Z = -2..+3`).
    2. **Corridor Ribs:** Relocated `CorridorRib_W`, `CorridorRib_E`, and `CeilingBeam` to solid wall piers (`rz = -10.4, -1.7, 2.8, 9.6`), clearing all doorways.
    3. **Signs & Z-Fighting:** Made `_sign()` backing plate matte dark slate (`roughness = 0.92, metallic = 0.05`) with `Label3D` at `Z = 0.02` + outline; raised doorway signs to `Y = 3.42` clear of doorframes; added vertical support posts (`PodStandA`, `PodStandB`) under `POD A // ORIGINAL?` and `POD B // COPY?`.
    4. **Overhead Pipes & Cable Tray:** Trimmed length from `24.0` to `21.1` centered at `Z = -0.75` (`Z = -11.3..+9.8`) so pipes terminate cleanly before `EntAirlock` and `ExitBulkhead`.
    5. **Mirror Viewport:** Upgraded `MirrorViewport` from `192×192` to `384×384` (still throttled `_mirror_tick % 3 == 0`).
    6. **Props:** Dressed `ExitDoor7` with matte blast-door material, 3 horizontal ribs, and center seam; upgraded `ShutdownLever` console with a top bezel and scaled `monitor_rig.glb`.
    7. **Lighting:** Enabled `shadow = true` on the main corridor `OmniLight3D` (`(0.0, 3.96, 4.0)`).

## 2. Verification (`task-7259`, `task-7270`)
- `C07_RENDER_CFG={ "msaa_3d": 0, "shadow_atlas": 1024, "scaling_3d": 0.78 }` (**PASS**)
- Before/after screenshots (`c07_shots/` vs `c07_after/`): Confirmed crisp `PROJECT MIRROR // DUPLICATION RESEARCH` sign, zero `ObsDoor`/`CorridorGlass` overlap, ribs clear of doorways, grounded pod signs, blast-ribbed `ExitDoor7`, and upgraded `ShutdownLever` console.
