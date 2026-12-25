# CAGE 05 — AAA TECHNICAL & VISUAL AUDIT

**Project:** THE CAGE (Godot 4.7.2 Forward+)  
**Scope:** `Game/Cage05/` (`23` files, `0` local GLB/GLTF models; reuses `Assets/Models/Tools/spear.tscn` and `PlayerController.tscn`)  
**Mode:** Stage 1 Read-Only Audit

---

## 1. Existing Scene Architecture
- `Game/Cage05/Main.tscn` + `Cage05.gd`: Orchestrates two regions (`ForestRegion.gd` for exploration + bow shop, and Boss Arena for `Cage05Dragon`), `SpearPickup.gd`, `Spear.gd`, `ArrowProjectile.gd`, `BowShopDashboard.gd`, `GateMechanism.gd`, `TeleportTarget.gd`.
- `ForestMaterials.gd` (`906` lines): Generates procedural `FastNoiseLite` / FBM bark, terrain, rock, and foliage textures/materials.
- `ForestVisuals.gd` (`624` lines): Builds procedural curved tree trunks (`_append_curved_tube`), leaf sprays (`_append_curved_leaf_spray`), and forest lighting (`apply_visual_forest_lighting`).
- `Dragon.gd` (`807` lines): Procedural articulated `Cage05Dragon` (`FLYING` / `HOVERING` / `DEAD`, `MAX_HP = 300`, `FIREBALL_COOLDOWN = 5.5s`).

## 2. Existing Gameplay Mechanics
- Explore forest clearing (`PLAYABLE_RADIUS = 24.5`), collect `SpearPickup`, optionally purchase `bow_10` in `BowShopDashboard` (`spend_coins`), teleport to Boss Arena, defeat `Cage05Dragon` (bow arrows + thrown spear), open `GateMechanism`, exit to Cage 06.

## 3. Weaknesses Identified
- **Visual / Placeholder Assets:** Forest trees, rocks, shop booth, and `Cage05Dragon` are 100% procedural meshes (`SurfaceTool` + primitives). No external GLB props (ancient stone ruins, lanterns, weathered crates, cave outcrops) exist in `Game/Cage05/`.
- **Lighting & Atmosphere:** Forest clearing feels uniformly lit once `ForestVisuals.apply_visual_forest_lighting()` activates; lacks localized ground-level mist, ancient shrine/ruin rim lights, and cave-mouth contrast.
- **Equipment & Props:** Spear pickup and bow shop presentation lack grounded environmental storytelling (weapons/arrows sit in minimal holders without surrounding camp/research relics).
- **Dragon Presentation:** `Cage05Dragon` uses procedural joints and basic scale materials (`_scale_mats`); roar/fireball anticipation, hit-impact sparks, and death dissolution/collapse effects are minimal.
- **Audio:** Relies solely on `ProceduralAudio.gd` wind/chirps (`_wind_player`, `_bird_player`). Lacks deep forest creaks, wing-beat whooshes, roar sub-bass, and tension shifts.
- **Performance:** `ForestMaterials.gd` generates multiple `FastNoiseLite` images at runtime (`_get_noise_maps`), which risks startup stutter on Android; `ForestRegion.gd` uses `PLAYABLE_RADIUS = 24.5` with dense procedural foliage.

## 4. Baseline Quality Scorecard (1–10)
| Category | Score | Evidence |
|---|---|---|
| Environment design | 5.5 | `ForestRegion.gd` terrain undulation + clearing, but single-biome feel |
| Interior design | N/A (4.0) | Minimal shop booth; no true cave interior |
| Exterior design | 6.0 | Curved procedural trees/branches (`ForestVisuals.gd`) |
| Graphics and materials | 6.0 | Procedural FBM/FastNoise PBR maps (`ForestMaterials.gd`) |
| Lighting | 5.5 | Basic directional + shop lantern |
| Equipment and props | 5.0 | Functional spear/bow, minimal prop dressing |
| Character quality | 5.0 | Protagonist good; `Cage05Dragon` is procedural primitives |
| Animation | 5.5 | Procedural wing/neck/tail oscillation in `Dragon.gd` |
| Gameplay | 6.5 | Working bow/spear + boss cycle |
| Enemy AI | 5.5 | Deterministic `FLYING` → `HOVERING` + fireball timer |
| Audio | 3.5 | Procedural wind/chirps only |
| Horror atmosphere | 4.5 | Feels more fantasy/action than survival horror |
| Performance | 6.5 | PC smooth; runtime noise generation risky on Android |

## 5. Exact Files Requiring Modification (Stage 2–3)
- `Game/Cage05/ForestVisuals.gd` (moonlight, mist, ancient ruin landmarks, cave-mouth rocks, mobile-aware particle/light limits)
- `Game/Cage05/ForestRegion.gd` (distinct forest zones: shrine/ruin landmark, fallen logs, lantern posts, environmental storytelling clues)
- `Game/Cage05/Dragon.gd` (roar/fireball anticipation glow, wing-dust/ember bursts, hit-spark feedback, dramatic defeat collapse—preserving `MAX_HP = 300`, `FIREBALL_DAMAGE = 14`, and completion signals)
- `Game/Cage05/Cage05.gd` & `Game/Cage05/SpearPickup.gd` (environmental audio hooks, pickup pedestal lighting/presentation)
