# THE CAGE — PHASE 2: INPUT, PAUSE MENU & UI STABILITY REPORT

**Status:** **PASS** (`task-6945`, Android Back **NOT TESTED**)  
**Backup Location:** `scratch/backup_master_stab_20261225/`

---

## 1. Repairs Implemented

1. **ESC Single-Handler Architecture (`Scripts/Core/PlayerController.gd` L401–407):**
   - Removed the duplicate `KEY_ESCAPE` mouse-mode toggle from `PlayerController._unhandled_input()` so `MobileControls._unhandled_input()` and episode modal handlers are the single authoritative ESC path.
2. **Cage 06 Modal ESC Handling (`Game/Cage06/LockdownEpisodeController.gd` → `_unhandled_input()`):**
   - Added `KEY_ESCAPE` handling to close open `doc_panel`, `clue_ui`, `breaker_ui`, `gen_ui`, or `gfx_panel` modals with `get_viewport().set_input_as_handled()`, preventing `PauseOverlay` from stacking on top of open modals.
3. **Restart Cage Confirmation (`UI/MobileControls.gd`):**
   - Added `_restart_confirm: ConfirmationDialog` (`ConfirmRestartCage`) in `_build_pause_overlay()`.
   - `_on_restart_cage_pressed()` opens `_restart_confirm.popup_centered()`; Cancel keeps the episode paused; Confirm executes `_on_restart_cage_confirmed()` once (`is_transitioning` guarded).
   - Wired `_restart_confirm` into `_handle_back_navigation()` and added `is_transitioning` guard to `_on_return_dashboard_confirmed()`.

## 2. Phase 2 Regression Gate (`task-6945`, `--user-data-dir scratch/ud_phase2_gate`)
- **Cages 01–07 ESC (`CAGE_01..07_ESC`):** All 7 cages `p_0_1_2: [false, true, false]`, `po_0_1_2: [false, true, false]`, `overlay_cnt: [1, 1]`, `mouse_mode_after_unpause: 2` (`CAPTURED`), 5x rapid ESC stable — **PASS**
- **Dashboard & Settings ESC:** `pause_open: false` — **PASS**
- **Pause Buttons:**
  - `BTN_RESUME={ "paused": false, "pause_open": false }` — **PASS**
  - `BTN_SETTINGS={ "opened": true, "esc_back_to_pause": true }` — **PASS**
  - `BTN_DASHBOARD={ "confirm_opened": true, "cancel_kept_paused": true, "confirm_returned": true }` — **PASS**
  - `BTN_RESTART={ "had_confirm_dialog": true, "cancel_kept_paused": true, "restarted_on_confirm": true, "paused_after_restart": false, "esc_after_restart_ok": true }` — **PASS**
- **Cage 06 Modal ESC:** `C06_MODAL_ESC={ "doc_closed": true, "paused": false, "pause_open": false }` — **PASS**
- **Android Back (`NOTIFICATION_WM_GO_BACK_REQUEST`):** **NOT TESTED** (`ADB_NOT_INSTALLED`).
