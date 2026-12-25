# THE CAGE — FINAL STABILIZATION CHANGELOG

**Backup Location:** `C:\Users\EDUKULLA DEEKSHITH\.gemini\antigravity\brain\de15cc35-dc8c-4f09-93e4-8bfed10babab\scratch\backup_master_stab_20261225\`

## Modified Files

1. **`Scripts/Core/GameState.gd`**
   - Removed duplicate `call_deferred("open_dashboard")` from `_ready()` so `MainDashboard` loads once and `--scene` launches work cleanly.
   - Added `is_transitioning` guard + `_deferred_change_scene()` in `open_dashboard()`.
   - Added `_exit_tree()` hook calling `ProceduralMaterials.clear_cache()`.

2. **`UI/CompletionRewardOverlay.gd`**
   - Removed conflicting `GameState.open_dashboard()` call from `_on_cancel_pressed()` so `CANCEL` closes the overlay and restores the episode cleanly.

3. **`Scripts/Core/PlayerController.gd`**
   - Removed duplicate `KEY_ESCAPE` handler (L402–407) so `MobileControls` and episode modals own ESC exclusively.

4. **`UI/MobileControls.gd`**
   - Added `_restart_confirm: ConfirmationDialog` (`ConfirmRestartCage`) for `RESTART THIS CAGE` with Cancel/Confirm and `_handle_back_navigation()` support.
   - Added `is_transitioning` guard to `_on_restart_cage_confirmed()` and `_on_return_dashboard_confirmed()`.

5. **`UI/CharacterShowcase.gd`**
   - Tuned `LobbyWorld` viewport (`scaling_3d_scale = 0.72`, `glow_enabled = false`, `fog_enabled = false`, `DirectionalLight3D.shadow_enabled = false`) — `MainDashboard` improved `43.6 -> 90.9 FPS`.

6. **`Game/Cage01/Cage01.gd`**
   - Disabled `sdfgi_enabled` & `ssao_enabled` and set `msaa_3d = MSAA_DISABLED`, `positional_shadow_atlas_size = 0`, `scaling_3d_scale = 0.78` — `Cage 01` improved `45.9 -> 71.3 FPS`, VRAM `607.5 -> 206.7 MB`.

7. **`Game/Cage06/LockdownEpisodeController.gd`**
   - Fixed `_on_retry_pressed()` without checkpoint to reset inventory, puzzle flags, props, doors, and LEDs cleanly.
   - Added `KEY_ESCAPE` modal closing in `_unhandled_input()`.
   - Aligned `apply_graphics_preset("MEDIUM")` with Cage 07 (`scaling_3d_scale = 0.78`, `msaa_3d = MSAA_DISABLED`, `ssao_enabled = (preset == "HIGH")`, `glow_enabled = false`) — `Cage 06` improved `43.9 -> 80.3 FPS`.
   - Fixed broken clip names (`"CrouchIdle"` -> `"Idle"` + `set_crouch_factor(0.85)`, `"Pickup"` -> `"Pick Up"`).

8. **`Game/Cage07/Cage07.gd`**
   - Fixed broken clip name `"Pickup"` -> `"Pick Up"` in `_collect_record()`.

9. **`Scripts/ProceduralMaterials.gd`**
   - Added `static func clear_cache() -> void`.
