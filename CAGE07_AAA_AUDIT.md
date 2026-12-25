# CAGE 07 — AAA TECHNICAL & VISUAL AUDIT

**Project:** THE CAGE (Godot 4.7.2 Forward+)  
**Scope:** `Game/Cage07/` (`19` files; reuses `9` GLB props from `Game/Cage06/Assets/Models/`)  
**Mode:** Stage 1 Read-Only Audit

---

## 1. Existing Scene Architecture
- `Game/Cage07/Main.tscn` + `Cage07.gd` (`520` lines): Orchestrates 8 areas (Facility Entrance, Main Research Corridor, Observation Room, Experiment Laboratory, Records Archive, Duplication Chamber, Emergency Shutdown Room, Exit Corridor), `CopyHUD.gd`, `CopyClueUI.gd`, `CopySaveService.gd`, `SecurityCamEnding.gd`.
- `CopyFacilityBuilder.gd` (`255` lines): Builds 36m × 36m clinical facility, `CorridorMirror` (`320×320` `SubViewport`), `GLB_CRYO`, `GLB_DESK`, `GLB_MON`, `GLB_CHAIR`, `GLB_BED`, `GLB_LOCKER`, `GLB_GEN`, `GLB_ANALYZER`, `GLB_DOOR`.
- `CopyAI.gd` (`234` lines): 6-mode psychological state machine (`HIDDEN_STANDBY`, `GLASS_STALK`, `MIRROR_MIMIC`, `MIMIC_DELAYED`, `PURSUIT_STALK`, `MOTIONLESS_STARE`, `INVESTIGATE_HIDE`), recording `{"pos", "yaw", "crouch"}` history.
- `CopyMaterials.gd` & `CopyAudio.gd`: Isolated materials and procedural audio.

## 2. Existing Gameplay Mechanics
- Explore clinical duplication facility, hide in `GLB_LOCKER`s, collect 3 experiment records, evade `CopyAI`, activate Emergency Shutdown, reach North Exit → `SecurityCamEnding.gd` (*"TWO IDENTICAL PEOPLE ENTERED THE FACILITY. ONLY ONE CAME OUT."*).

## 3. Weaknesses Identified
- **Visual / Corridor Repetition:** Long corridors (`Main Research Corridor`, `Exit Corridor`) rely on plain `BoxMesh` slabs (`LabFloor`, `Outer_W/E/S/N`, `Wing_*`) without overhead cable trays, pipes, wall bulkhead ribs, floor hazard markings, or wear.
- **Cloning Equipment Presentation:** Duplication Chamber & Observation areas need stronger clinical-horror staging (pulsing specimen pod fluids, warning beacons, terminal status screens, glass partition framing).
- **Lighting:** Uniform clinical lighting lacks localized flickering lamps, emergency red lockdown accents in the Shutdown Wing, and dark observation blind spots.
- **CopyAI Presentation:** `CopyAI.gd` records `pos`, `yaw`, and `crouch`, but does **not** record/mimic `_player.is_flashlight_on`, nor does it emit spatial footsteps/breathing cues when stalking behind the player.
- **Performance:** `MirrorViewport` (`SubViewport.UPDATE_ALWAYS`, `320×320`) renders every frame even when the player is far away in the North wings! Distance-gating `MirrorViewport` (`UPDATE_WHEN_VISIBLE` / disabling when `player.z < 2.0`) saves an entire extra 3D render pass for free!
- **Audio:** `CopyAudio.gd` uses basic procedural cues; lacks distant footsteps, glass taps, radio static, and strategic silence around Copy appearances.

## 4. Baseline Quality Scorecard (1–10)
| Category | Score | Evidence |
|---|---|---|
| Environment design | 6.0 | Clean 8-room layout (`CopyFacilityBuilder.gd`), sparse corridors |
| Interior design | 6.0 | Reuses 9 Cage 06 GLBs, lacks ceiling pipes/cables/wall ribs |
| Exterior design | N/A | Fully indoor facility |
| Graphics and materials | 6.0 | Clinical concrete/metal/glass (`CopyMaterials.gd`) |
| Lighting | 5.5 | Functional lamps (`_lamp`), lacks contrast & flicker drama |
| Equipment and props | 6.5 | Cryo pods, monitors, beds, lockers, analyzers |
| Character quality | 7.0 | Uses `ProtagonistRig` for both Player and Copy |
| Animation | 6.0 | `CopyAI` mirrors crouch/walk/idle |
| Gameplay | 6.5 | Locker stealth + 3 records + shutdown |
| Enemy AI | 7.0 | Unique 6-mode delayed mimicry (`CopyAI.gd`) |
| Audio | 4.0 | Minimal procedural cues (`CopyAudio.gd`) |
| Horror atmosphere | 6.5 | Strong mirror & ending concept, muted by flat corridors |
| Performance | 6.5 | `MirrorViewport` renders unconditionally every frame |

## 5. Exact Files Requiring Modification (Stage 4–5)
- `Game/Cage07/CopyFacilityBuilder.gd` (wall ribs, ceiling pipes/cable trays, floor hazard strips, cloning pod accent lights, emergency shutdown lighting, distance-gated `MirrorViewport` reference)
- `Game/Cage07/CopyAI.gd` (record & mimic `flashlight_on` from `PlayerController.is_flashlight_on` with safe `SpotLight3D` on Copy, subtle contextual audio cues)
- `Game/Cage07/CopyAudio.gd` & `Game/Cage07/Cage07.gd` (distance-gate `MirrorViewport` when player is away from South Corridor, add psychological audio cues & flicker tension)
