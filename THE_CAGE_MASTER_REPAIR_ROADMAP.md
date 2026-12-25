# THE CAGE — MASTER REPAIR ROADMAP

**Overall Project Health Score:** **74 / 100** (Core progression, save/reward economy, Cage 04→05 transition, and Cage 05 Dragon/Bow combat are solid; deducted for pause/restart/ESC input bugs, Cage 06 retry/modal/animation defects, double-boot `open_dashboard()`, and sub-60 FPS GPU bottlenecks in Dashboard/Cage 01/Cage 06).

---

## Phase 1 — Critical (Broken Logic, Progression/Retry State, Invalid Transitions)

1. **Missing Restart Confirmation Dialog (`UI/MobileControls.gd` → `_on_restart_cage_pressed()`, L704–710)**
   - **Severity:** Critical | **Status:** FAIL (`task-6757`) | **Complexity:** Low
   - **Issue:** Clicking `RESTART THIS CAGE` immediately unpauses and reloads the scene with no confirmation dialog.
   - **Fix:** Add `_restart_confirm: ConfirmationDialog` (mirroring `_dashboard_confirm`) and wire `_handle_back_navigation()`.
   - **Regression Test:** Verify Cancel keeps game paused; Confirm restarts once cleanly.

2. **Cage 06 Retry Without Checkpoint Leaves Mid-Run State Dirty (`Game/Cage06/LockdownEpisodeController.gd` → `_on_retry_pressed()`, L487–501)**
   - **Severity:** Critical | **Status:** FAIL (`task-6875`) | **Complexity:** Medium
   - **Issue:** Dying before a checkpoint resets player/creature position but preserves `fuse_inserted`, `breakers_routed`, `generator_started`, `exit_unlocked`, and `inventory`.
   - **Fix:** Reset all episode flags, inventory, doors, LEDs, and meshes when `not SaveService.has_checkpoint()` (or reload scene cleanly).
   - **Regression Test:** Re-run `EDGE_C06_RETRY_NO_CHK` and verify `fuse_inserted == false`.

3. **`CompletionRewardOverlay` Cancel Kicks Player to Dashboard (`UI/CompletionRewardOverlay.gd` → `_on_cancel_pressed()`, L181–193)**
   - **Severity:** Critical | **Status:** FAIL (`task-6875`) | **Complexity:** Low
   - **Issue:** Calls `_restore_scene_after_cancel()` and then immediately calls `GameState.open_dashboard()` (bypassing `is_transitioning`).
   - **Fix:** Remove `GameState.open_dashboard()` from `_on_cancel_pressed()` if Cancel is meant to close the overlay and stay in the episode, OR remove the dead `_restore_scene_after_cancel()` if Dashboard return is intended.
   - **Regression Test:** Verify Cancel behavior matches specification across Cages 01–07.

---

## Phase 2 — High (Input Conflicts, Double-Boot, Camera & Modal Handling)

4. **Duplicate `KEY_ESCAPE` Handler (`Scripts/Core/PlayerController.gd` L402–407 vs `UI/MobileControls.gd` L880–884)**
   - **Severity:** High | **Status:** FAIL | **Complexity:** Low
   - **Issue:** `PlayerController._unhandled_input()` toggles `mouse_mode` on `KEY_ESCAPE` without `set_input_as_handled()`, firing before `MobileControls` and `Cage07` modal ESC handlers.
   - **Fix:** Remove lines 402–407 from `PlayerController.gd` so `MobileControls` / episode modals own `KEY_ESCAPE`.

5. **Double-Boot & `--scene` Hijack (`Scripts/Core/GameState.gd` → `_ready()` L148 `call_deferred("open_dashboard")`)**
   - **Severity:** High | **Status:** FAIL | **Complexity:** Low
   - **Issue:** `project.godot` already sets `run/main_scene="res://UI/MainDashboard.tscn"`, so `open_dashboard()` reloads MainDashboard twice on launch and overrides direct `--scene` launches.
   - **Fix:** Remove `call_deferred("open_dashboard")` from `GameState._ready()`.

6. **Cage 06 Modals Ignore `KEY_ESCAPE` (`Game/Cage06/LockdownEpisodeController.gd` → `_unhandled_input()`, L298–313)**
   - **Severity:** High | **Status:** FAIL | **Complexity:** Low
   - **Issue:** Pressing ESC while `doc_panel`, `clue_ui`, `breaker_ui`, `gen_ui`, or `gfx_panel` is open opens `PauseOverlay` on top of the modal instead of closing the modal.
   - **Fix:** Handle `KEY_ESCAPE` in `LockdownEpisodeController._unhandled_input()` for open modals with `set_input_as_handled()`.

---

## Phase 3 — Medium (Performance Bottlenecks, Resource Leaks, Unused Scripts)

7. **Sub-60 FPS at `1920×1080` in `MainDashboard` (`43.6 FPS`), `Cage01` (`45.9 FPS`), `Cage06` (`43.9 FPS`) (`task-6879`)**
   - **Severity:** Medium | **Status:** FAIL | **Complexity:** Medium
   - **Files:** `UI/MainDashboard.tscn` / `CharacterShowcase.gd`, `Game/Cage01/Cage01.gd`, `Game/Cage06/LockdownEpisodeController.gd` (`apply_graphics_preset("MEDIUM")` SSAO + MSAA_2X + `904.7 MB` VRAM).
   - **Fix:** Default Cage 06 MEDIUM preset to `ssao_enabled = false`, `msaa_3d = MSAA_DISABLED`, `scaling_3d_scale = 0.78` (matching Cage 07's `72.9 FPS`), apply `scaling_3d_scale = 0.78` / `MSAA_DISABLED` to Cage 01, and optimize `CharacterShowcase` SubViewport resolution/update rate.

8. **7 Leaked Texture RIDs & 1 ObjectDB Leak on Exit (`task-6875`, `task-6879`)**
   - **Severity:** Medium | **Status:** FAIL | **Complexity:** Medium
   - **Fix:** Audit `ProceduralMaterials` / `ForestMaterials` / `CopyMaterials` static caches and `SceneTree` exit cleanup.

9. **Orphaned / Unused Scripts (`HorrorAudioManager.gd`, `HorrorVisualLibrary.gd`, `NewGameButton.gd`)**
   - **Severity:** Medium | **Status:** RISK | **Complexity:** Low
   - **Fix:** Either integrate or archive unused helper scripts.

---

## Phase 4 — Polish (Broken Animation Clip Names & Minor Cleanup)

10. **Broken Animation Clip Names in Cage 06 & Cage 07 (`LockdownEpisodeController.gd:182,346,390`, `Cage07.gd:370`)**
    - **Severity:** Low | **Status:** FAIL | **Complexity:** Low
    - **Issue:** Calls `play_clip("CrouchIdle")` and `play_clip("Pickup")` which do not exist in `survivor_anims_overhaul.tres` (actual clip is `"Pick Up"`).
    - **Fix:** Replace `"Pickup"` with `"Pick Up"` and `"CrouchIdle"` with `"Idle"` + `player.set_crouching(true)`.

11. **Duplicate `_ensure_key_action()` in `Game/Cage01/Cage01.gd`**
    - **Severity:** Low | **Status:** RISK | **Complexity:** Low
    - **Fix:** Call `GameState.ensure_input_actions()` instead.

---

## Recommended Repair Order & Regression Suite
1. **Order:** Phase 1 (Items 1–3) → Phase 2 (Items 4–6) → Phase 4 (Items 10–11) → Phase 3 (Items 7–9).
2. **Required Regression Tests After Repairs:** Re-run `_audit_esc_and_transitions.gd`, `_audit_full_project_1.gd` (5x transitions, reward progression, Cage 06 no-checkpoint retry, CompletionOverlay cancel), `_audit_full_project_2.gd` (1080p FPS & RID leaks), and `_test_c05_dragon_restore.gd`.
