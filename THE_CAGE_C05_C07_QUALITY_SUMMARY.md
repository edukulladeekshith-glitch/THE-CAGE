# THE CAGE — CAGE 05 & CAGE 07 QUALITY INVESTIGATION SUMMARY

**Mode:** Read-Only Investigation (no files modified)  
**Detailed Reports:**
- [CAGE05_GAMEPLAY_FEATURE_INVESTIGATION.md](file:///C:/Users/EDUKULLA%20DEEKSHITH/AntigravityProjects/hi/CAGE05_GAMEPLAY_FEATURE_INVESTIGATION.md)
- [CAGE07_VISUAL_ALIGNMENT_AND_GAMEPLAY_AUDIT.md](file:///C:/Users/EDUKULLA%20DEEKSHITH/AntigravityProjects/hi/CAGE07_VISUAL_ALIGNMENT_AND_GAMEPLAY_AUDIT.md)

---

## Key Conclusions

1. **Cage 05 Missing Features Root Cause:**
   - The Spear Pickup, Spear Throwing, Teleport Target, and Bow-and-Arrow Purchase Dashboard **are all present and functional** on a fresh Cage 05 state (`task-7189`: `c05_01_chamber_spear.png` → `c05_02_target.png` → `c05_03_bow_shop.png`).
   - However, when launching Cage 05 against a saved game where `cage05_bow_purchased = true` (`task-7178`), `Cage05.gd:194-200` (`_restore_saved_stage_if_any()`) **bypasses the entire Chamber, hides the Spear, skips the Target, and skips the Bow Shop Dashboard**, teleporting directly into `FOREST_COMBAT` (`state = 4`).
2. **Cage 07 Visual & Alignment Root Causes:**
   - `vp.positional_shadow_atlas_size = 0` (`Cage07.gd:516`) disables all positional shadows, making interiors look flat.
   - `ObsDoor`/`LabDoor` overlap `ObsCorridorGlass`/`LabCorridorGlass` by `2.0m` (`Z = 1.0..3.0`), and `CorridorRib` pillars (`Z = 6.0, 1.0`) cut straight through doorways (`CopyFacilityBuilder.gd:156-159, 211-214`).
   - Overhead `Label3D` signs clip into doorframes (`Y = 3.15–3.2`), float above cryo pods (`Y = 2.95`), and Z-fight with their own backing plates.
   - `MirrorViewport` is `192×192`, `ExitDoor7` and `ShutdownLever` use raw `BoxMesh`es, and `const GLB_* := preload(...)` pins `~557 MB` of textures + leaks 7 Texture RIDs.

---

## Prioritized Repair Roadmap (Awaiting Approval)

| Priority | Target | Fix Summary | Risk |
|---|---|---|---|
| **P0 (Critical)** | `Cage05.gd` | In `_restore_saved_stage_if_any()`, reset completed Cage 05 replay flags (`reset_cage5_for_replay(false)`) instead of fast-forwarding to `FOREST_COMBAT` when `cage05_completed == true`. | Low (preserves mid-run resume & Dragon combat) |
| **P1 (High)** | `CopyFacilityBuilder.gd` | Fix `ObsDoor`/`LabDoor` span (`Z = 3..10`), relocate `CorridorRib`s to solid piers, raise/offset signs out of doorframes & plates, and ground pod signs. | Low (geometry-only) |
| **P2 (High)** | `Cage07.gd`, `CopyFacilityBuilder.gd` | Enable `positional_shadow_atlas_size = 1024` and key corridor shadows; upgrade `MirrorViewport` to `384×384`; dress `ExitDoor7` & `ShutdownLever`. | Low–Medium (benchmark FPS after) |
| **P3 (Medium)** | `CopyFacilityBuilder.gd`, `Cage07.gd` | Replace `const GLB_* := preload(...)` with scene-scoped `load()` + `_exit_tree()` cleanup to eliminate `~557 MB` VRAM pin & 7 Texture RID leak. | Low |
| **P4 (Low)** | `Cage05.gd`, `Dragon.gd`, `CopyHUD.gd` | Keep Dragon non-hostile while `BowShopDashboard` is open (`FOREST_SHOP`); refine Cage 07 `Interact_Prompt` placement. | Low |
