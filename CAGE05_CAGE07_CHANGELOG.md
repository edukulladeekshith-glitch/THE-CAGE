# CAGE 05 & CAGE 07 — CHANGELOG

## Cage 05 (`Game/Cage05/`)
- `ForestVisuals.gd`: Added `build_ruin_landmarks_and_mist()` (4 mossy ruin pillars + `GroundMist` `CPUParticles3D`); updated `apply_visual_forest_lighting()` to moonlit dusk grading with mobile-safe glow toggle.
- `ForestRegion.gd`: Invoked `ForestVisuals.build_ruin_landmarks_and_mist(self)` in `build_forest()`.
- `Dragon.gd`: Added `_spawn_dragon_ember_burst()` triggered on arrow/spear hits and `_trigger_death()` without altering `MAX_HP` or damage values.

## Cage 07 (`Game/Cage07/`)
- `CopyFacilityBuilder.gd`: Added `CorridorRib_*`, `CeilingBeam_*`, overhead coolant pipes, `CorridorCableTray`, `HazardStrip_N`, twin cloning-pod illuminated rings, and returned `"mirror_vp"`.
- `CopyAI.gd`: Added `CopyFlashlight` (`SpotLight3D`, `shadow_enabled = false`), recorded `"flashlight_on"` in `_history`, and mirrored flashlight state in `MIRROR_MIMIC` and `MIMIC_DELAYED`.
- `Cage07.gd`: Distance-gated `MirrorViewport` (`UPDATE_ALWAYS` only when `player.global_position.z > 2.0`).
