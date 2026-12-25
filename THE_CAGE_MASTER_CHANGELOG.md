# THE CAGE — MASTER CHANGELOG

**Project:** `C:/Users/EDUKULLA DEEKSHITH/AntigravityProjects/hi`  
**Backup Recovery Point:** `C:\Users\EDUKULLA DEEKSHITH\AntigravityProjects\hi_backup_20261225` (`531/531` files verified)

## Modified & Created Files

1. **`Game/Cage05/Cage05.gd`**
   - *Why:* Completed-save replay skipped Chamber/Spear/Target/BowShop; `Directional_Light` outdoor shadow cascades ran in enclosed chamber; `SceneTreeTimer` lambdas risked freed-self errors.
   - *Change:* Reset completed replay state in `_restore_saved_stage_if_any()`; spawn Dragon on `FOREST_COMBAT` entry; disable `dir_light.shadow_enabled` in chamber; use `create_tween()`.
   - *Impact:* Spear → Target → BowShop → Dragon (`300→0` in 4–5 arrows) restored on replay; FPS jumped `49.6 → 89.1 FPS`.

2. **`Game/Cage05/Dragon.gd` & `Game/Cage05/ArrowProjectile.gd`**
   - *Why:* `get_tree().create_timer(...).timeout.connect(func()...)` caused `Lambda capture at index 0 was freed` on fast scene transitions.
   - *Change:* Replaced with node-bound `p.create_tween()` / `create_tween()` callbacks (`0` Lambda errors in `task-7302` & `task-7345`).

3. **`Game/Cage04/Cage04.gd`, `Game/Cage04/CombatRig.gd`, `Game/Cage04/WirePanelUI.gd`**
   - *Why:* Eliminate latent `SceneTreeTimer` freed-capture lambdas and inherited 4x MSAA overhead (`Cage04.gd`).
   - *Change:* Switched timers to `create_tween()`; set `MSAA_DISABLED` + `scaling_3d_scale = 0.85` in `Cage04.gd` (`63.8 FPS` avg, `0` spikes).

4. **`Game/Cage03/Cage03.gd`**
   - *Why:* Inherited 4x MSAA caused `20.44 ms` GPU frame spikes.
   - *Change:* Set `MSAA_DISABLED` + `scaling_3d_scale = 0.85` (`60.3 FPS` avg, `0` >20ms spikes).

5. **`Game/Cage07/Cage07.gd` & `Game/Cage07/CopyFacilityBuilder.gd`**
   - *Why:* `shadow_atlas = 0`, 2m door/glass overlap, ribs intersecting doorframes, clipping/floating/Z-fighting signs, pipes piercing walls, `192×192` mirror, primitive `ExitDoor7`/`ShutdownLever`, and global `const GLB_* := preload(...)`.
   - *Change:* Enabled `shadow_atlas = 1024` with single-face `CorridorShadowSpot`; fixed door/glass spans, rib piers, pipe lengths, matte sign plates & pod stands; upgraded mirror to `384×384`; dressed `ExitDoor7` & `ShutdownLever`; replaced `const preload` with `_glb_cache` + `clear_cache()`. (`64.1 FPS` avg with shadows, `0` spikes).

6. **`Game/Cage06/Environment/FacilityWorldBuilder.gd` & `Game/Cage06/LockdownEpisodeController.gd`**
   - *Why:* Global `const GLB_* := preload(...)` pinned script-level resources across transitions.
   - *Change:* Switched to `_glb_cache` + `clear_cache()` in `_exit_tree()` (`res` on return reduced `322 → 289`).

7. **`export_presets.cfg` (Created)**
   - *Why:* Prepare valid Android export preset (`com.thecage.game`, `min_sdk=24`, `target_sdk=34`, `arm64-v8a`) without altering PC `project.godot` settings.
