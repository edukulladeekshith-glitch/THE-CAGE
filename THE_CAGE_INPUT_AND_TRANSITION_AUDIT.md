# THE CAGE — ESCAPE KEY, PAUSE MENU, BUTTON ACTIVATION & EPISODE TRANSITION AUDIT

**Project:** THE CAGE (`C:\Users\EDUKULLA DEEKSHITH\AntigravityProjects\hi`)  
**Engine:** Godot `4.7.2.stable` Forward+ Vulkan (Qualcomm Adreno X1-45)  
**Test Mode:** Read-only audit (no project files modified), isolated `--user-data-dir` (`scratch/ud_esc_audit`, `scratch/ud_c04_05_audit`), `1280×720`.

---

## Executive Summary

- **ESC Pause/Unpause & Rapid ESC (Cages 01–07):** **PASS** — 1st ESC pauses once (`overlay_cnt = 1`), 2nd ESC resumes once, 5x rapid ESC toggles cleanly without duplicate overlays, and ESC works after Restart and Return to Dashboard.
- **Duplicate ESC Handler Conflict (`PlayerController.gd` + `MobileControls.gd`):** **FAIL (Latent Dual-Handler Bug)** — `PlayerController._unhandled_input()` handles `KEY_ESCAPE` (for `current_cage != 6`) **without** `set_input_as_handled()`, so both `PlayerController` and `MobileControls` process the same ESC event.
- **Pause-Menu `RESTART THIS CAGE` Button:** **FAIL** — Immediately restarts the episode with **no confirmation dialog** (`had_confirm_dialog = false`, `restarted_immediately = true`).
- **Pause-Menu `Resume`, `Settings`, `Return to Dashboard` (Cancel & Confirm):** **PASS** — Each performs exactly one intended action; `ConfirmReturnDashboard` Cancel preserves pause & episode, Confirm returns cleanly to `MainDashboard.tscn`.
- **Cage 04 → Cage 05 Transition (5/5 Repetitions + Direct Dashboard Launch):** **PASS** — All 5 repetitions transitioned cleanly to `res://Game/Cage05/Main.tscn` with Cage 04 freed, `+200` coin reward (`400 -> 600`), `paused = false`, `pause_open = false`, `cam_mode = "mode_a"`, `c5_input_locked = false`, and `mouse_mode = 2` (`CAPTURED`).
- **Android `NOTIFICATION_WM_GO_BACK_REQUEST`:** **NOT TESTED** (`ADB_NOT_INSTALLED`).

---

## 1. ESC Key Audit (`task-6757`)

| Location | 1st ESC | 2nd ESC | 5x Rapid ESC | Overlay Count | Mouse Mode After Unpause | Result |
|---|---|---|---|---:|---:|---|
| **Cage 01** (`Game/Cage01/Main.tscn`) | `paused=true`, `pause_open=true` | `paused=false`, `pause_open=false` | `paused=true`, `pause_open=true` | `1` | `2` (`CAPTURED`) | **PASS** |
| **Cage 02** (`Game/Cage02/Main.tscn`) | `paused=true`, `pause_open=true` | `paused=false`, `pause_open=false` | `paused=true`, `pause_open=true` | `1` | `2` (`CAPTURED`) | **PASS** |
| **Cage 03** (`Game/Cage03/Main.tscn`) | `paused=true`, `pause_open=true` | `paused=false`, `pause_open=false` | `paused=true`, `pause_open=true` | `1` | `2` (`CAPTURED`) | **PASS** |
| **Cage 04** (`Game/Cage04/Main.tscn`) | `paused=true`, `pause_open=true` | `paused=false`, `pause_open=false` | `paused=true`, `pause_open=true` | `1` | `2` (`CAPTURED`) | **PASS** |
| **Cage 05** (`Game/Cage05/Main.tscn`) | `paused=true`, `pause_open=true` | `paused=false`, `pause_open=false` | `paused=true`, `pause_open=true` | `1` | `2` (`CAPTURED`) | **PASS** |
| **Cage 06** (`Game/Cage06/Main.tscn`) | `paused=true`, `pause_open=true` | `paused=false`, `pause_open=false` | `paused=true`, `pause_open=true` | `1` | `2` (`CAPTURED`) | **PASS** |
| **Cage 07** (`Game/Cage07/Main.tscn`) | `paused=true`, `pause_open=true` | `paused=false`, `pause_open=false` | `paused=true`, `pause_open=true` | `1` | `2` (`CAPTURED`) | **PASS** |
| **Main Dashboard** (`UI/MainDashboard.tscn`) | `paused=false`, `pause_open=false`, scene unchanged | — | — | `0` | `0` (`VISIBLE`) | **PASS** |
| **Settings** (`UI/Settings.tscn`) | `paused=false`, `pause_open=false`, scene unchanged | — | — | `0` | `0` (`VISIBLE`) | **PASS** |
| **Confirmation Dialogs** (`ConfirmDialog.gd`, `MobileControls._dashboard_confirm`) | `ConfirmDialog._unhandled_input` cancels & calls `set_input_as_handled()`; `MobileControls._handle_back_navigation` hides `_dashboard_confirm` | — | — | `1` | `0` (`VISIBLE`) | **PASS** |

- **ESC after Restart Cage:** **PASS** (`esc_after_restart_ok = true`).
- **ESC after Return to Dashboard → Re-launch:** **PASS**.

---

## 2. Pause-Menu Button Audit (`task-6757`)

| Button | Expected Behavior | Observed Behavior (`BTN_*`) | Result |
|---|---|---|---|
| **Resume** (`ResumeButton`) | Closes pause menu and resumes gameplay | `BTN_RESUME={ "paused": false, "pause_open": false }` | **PASS** |
| **Settings** (`SettingsButton`) | Opens Settings exactly once; ESC returns to pause menu | `BTN_SETTINGS={ "opened": true, "esc_back_to_pause": true }` | **PASS** |
| **Restart Cage** (`RestartCageButton`) | Opens confirmation dialog; Cancel stays paused, Confirm restarts once | `BTN_RESTART={ "had_confirm_dialog": false, "restarted_immediately": true, "paused_after_restart": false, "esc_after_restart_ok": true }` | **FAIL** |
| **Return to Dashboard** (`ReturnDashboardButton`) | Opens confirmation dialog; Cancel stays paused, Confirm returns to Dashboard once | `BTN_DASHBOARD={ "confirm_opened": true, "cancel_kept_paused": true, "confirm_returned": true }` | **PASS** |

---

## 3. Cage 04 → Cage 05 Transition Audit (`task-6758`, 5 Repetitions)

Flow traced: `Cage04._on_exit_zone_entered()` → `CompletionRewardOverlay.show_completion(4, CAGE04_SCENE, CAGE05_SCENE, ...)` → `Claim_Button` (`GameState.claim_cage_reward(4)`) → `Continue_Button` (`GameState.prepare_cage_entry(5)` → `GameState.transition_to_scene(CAGE05_SCENE)` → `_deferred_change_scene()`).

| Repetition | Credits (`before -> after`) | Cage 05 Unlocked | Destination Scene | Cage 04 Freed | Paused / Pause Open | Cam Mode | Input Locked / Mouse Mode | Result |
|---:|---|---:|---|---:|---|---|---:|---|
| **1** | `400 -> 600` (`+200`) | `true` | `res://Game/Cage05/Main.tscn` | `true` | `false / false` | `mode_a` | `false / 2` | **PASS** |
| **2** | `400 -> 600` (`+200`) | `true` | `res://Game/Cage05/Main.tscn` | `true` | `false / false` | `mode_a` | `false / 2` | **PASS** |
| **3** | `400 -> 600` (`+200`) | `true` | `res://Game/Cage05/Main.tscn` | `true` | `false / false` | `mode_a` | `false / 2` | **PASS** |
| **4** | `400 -> 600` (`+200`) | `true` | `res://Game/Cage05/Main.tscn` | `true` | `false / false` | `mode_a` | `false / 2` | **PASS** |
| **5** | `400 -> 600` (`+200`) | `true` | `res://Game/Cage05/Main.tscn` | `true` | `false / false` | `mode_a` | `false / 2` | **PASS** |

- **Direct Launch from Main Dashboard (`_launch_cage(5)`):** `DASH_DIRECT_C05={ "scene": "res://Game/Cage05/Main.tscn", "paused": false, "pause_open": false }` — **PASS**.

---

## 4. Confirmed Root Causes & Exact Code References

1. **Missing Restart Confirmation Dialog (`UI/MobileControls.gd` lines 704–710):**
   - `_on_restart_cage_pressed()` immediately calls `set_paused(false)` and `get_tree().change_scene_to_file(scene_path)` without a `ConfirmationDialog`, unlike `_on_return_dashboard_pressed()` (lines 713–715) which opens `_dashboard_confirm`.
2. **Duplicate Unhandled ESC Handler (`Scripts/Core/PlayerController.gd` lines 402–407 vs `UI/MobileControls.gd` lines 880–884):**
   - `PlayerController._unhandled_input()` handles `KEY_ESCAPE` for `GameState.current_cage != 6` by toggling `Input.set_mouse_mode(...)` and returning **without** `get_viewport().set_input_as_handled()`. Because `current_scene` precedes the `GameState` autoload in reverse-tree `_unhandled_input` order, both `PlayerController` and `MobileControls` execute on the same `KEY_ESCAPE` press.
3. **Duplicate Signal Connections / Focus Activation:**
   - **PASS:** No duplicate Inspector + code `pressed` connections found; pause-menu buttons in `MobileControls.gd` use `focus_mode = Control.FOCUS_NONE`, preventing accidental Space/Enter activation.

---

## 5. Minimal Repair Plan (Awaiting Approval — Not Implemented)

1. **`UI/MobileControls.gd`:** Add `_restart_confirm: ConfirmationDialog` alongside `_dashboard_confirm`, show it in `_on_restart_cage_pressed()`, handle it in `_handle_back_navigation()`, and execute `set_paused(false)` + `get_tree().change_scene_to_file(scene_path)` only inside `_on_restart_cage_confirmed()`.
2. **`Scripts/Core/PlayerController.gd`:** Remove the redundant `KEY_ESCAPE` mouse-mode toggle at lines 402–407 (or gate it out whenever `GameState.mobile_controls_node` handles pause ESC), so `MobileControls._unhandled_input()` is the single authoritative ESC pause handler across all cages.
