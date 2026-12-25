# CAGE 05 & CAGE 07 — UPGRADE PLAN

**Authorized Scope:** `Game/Cage05/**` and `Game/Cage07/**` ONLY.  
**Protected (Untouched):** `Game/Cage01..04`, `Game/Cage06`, `GameState.gd`, `PlayerController.gd`, `MobileControls.gd`, `project.godot`, `user://the_cage_save.json`.

---

## Stage 1 — Audit & Backups (COMPLETE)
- Backed up `Game/Cage05/` and `Game/Cage07/` to `scratch/backup_c05_c07_20261222/`.
- Recorded `CAGE05_AAA_AUDIT.md`, `CAGE07_AAA_AUDIT.md`, and this plan.

## Stage 2 — Cage 05 Environment Upgrade
- **Files:** `Game/Cage05/ForestRegion.gd`, `Game/Cage05/ForestVisuals.gd`
- **Upgrades:**
  1. Add **Ancient Ruin Landmarks & Stone Pillars** (weathered moss-stained stone arches/monoliths along the pathway and clearing perimeter) + **Cave-Mouth Rock Outcrop** near the Boss Arena transition.
  2. Add **Fallen Mossy Logs, Exposed Roots & Lantern Waypoints** guiding the player naturally from spawn → `SpearPickup` → `BowShop` → Arena Gate.
  3. Upgrade **Moonlight & Ground Mist** (`DirectionalLight3D` cool moonlight + warm amber lantern contrast + lightweight ground-mist `CPUParticles3D` capped for mobile).

## Stage 3 — Cage 05 Dragon & Equipment Presentation
- **Files:** `Game/Cage05/Dragon.gd`, `Game/Cage05/SpearPickup.gd`, `Game/Cage05/Cage05.gd`
- **Upgrades:**
  1. Add **Spear Pedestal / Ruin Shrine** framing around `SpearPickup` so the weapon feels like a deliberate discovery.
  2. Enhance **`Cage05Dragon`** with glowing ember/mouth anticipation before fireballs, wing-gust dust/spark bursts, visceral hit-flash + stagger recoil, and a dramatic ground-collapse defeat sequence—preserving `MAX_HP = 300`, `FIREBALL_DAMAGE = 14`, and completion signals.
  3. Add subtle spatial forest/dragon audio cues via `ProceduralAudio.gd` / `AudioStreamPlayer3D` without touching protected files.

## Stage 4 — Cage 07 Facility Environment Upgrade
- **Files:** `Game/Cage07/CopyFacilityBuilder.gd`, `Game/Cage07/CopyMaterials.gd`
- **Upgrades:**
  1. Dress corridors with **Architectural Wall Ribs, Overhead Coolant Pipes & Cable Trays, Floor Hazard Strips, and Emergency Lighting** so rooms feel like an active subterranean cloning lab.
  2. Upgrade **Duplication Chamber & Observation Windows** with illuminated cryo-pod base rings and clinical-red emergency accents near the Shutdown Room.
  3. **Performance Fix:** Return `MirrorViewport` in the builder dict so `Cage07.gd` pauses `MirrorViewport` (`UPDATE_DISABLED`) whenever the player is out of the South Corridor (`z < 2.0`), saving a full 3D render pass!

## Stage 5 — Cage 07 Psychological CopyAI & Audio
- **Files:** `Game/Cage07/CopyAI.gd`, `Game/Cage07/CopyAudio.gd`, `Game/Cage07/Cage07.gd`
- **Upgrades:**
  1. **Flashlight Mimicry:** Safely read `_player.get("is_flashlight_on")` (no `PlayerController.gd` edits!) in `_history` and drive a `SpotLight3D` attached to the Copy after `DELAY_SAMPLES`!
  2. **Contextual Psychological Audio:** Distant footsteps, subtle radio static, and glass/electrical hum cues on Copy state transitions, plus strategic silence.

## Stage 6–7 — Isolated Validation, Benchmarks & Acceptance
- Run Godot `4.7.2` with `--user-data-dir` (never touching real `user://the_cage_save.json`).
- Verify Cage 05 & Cage 07 gameplay objectives, CopyAI mimicry, `1920×1080` PC FPS, `183` protected-file hashes, and generate `CAGE05_FINAL_ACCEPTANCE.md`, `CAGE07_FINAL_ACCEPTANCE.md`, `CAGE05_CAGE07_CHANGELOG.md`, `CAGE05_ASSET_MANIFEST.md`, and `CAGE07_ASSET_MANIFEST.md`.
